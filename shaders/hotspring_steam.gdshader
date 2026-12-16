shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Volumetric Ghibli hotspring steam shader:
//   - surface_veil = false: rising, spiraling, expanding camera-facing FBM steam wisps (MultiMeshInstance3D)
//   - surface_veil = true:  gentle water-hugging gossamer veil (+0.14m over each thermal pool)
// Uses scene depth soft-blending and near-camera lens fade so steam never cuts hard lines
// against water/rocks/tubs/postman and never blurs the viewport up close.

uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;

uniform vec3 steam_tint : source_color = vec3(0.96, 0.97, 1.0);
uniform float night_warmth : hint_range(0.0, 1.0) = 0.0;
uniform bool surface_veil = false;
uniform float density : hint_range(0.0, 1.5) = 0.42;
uniform float rise_height = 4.2;
uniform float soft_depth_range = 1.15;
uniform float drift_speed = 1.0;

varying float v_life;
varying float v_seed;
varying float v_cam_dist;
varying float v_frag_depth;
varying vec2 v_world_xz;
varying float v_view_ndotv;

float hash21(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += amp * vnoise(p);
		p = rot * p * 2.06 + vec2(1.7, 3.1);
		amp *= 0.50;
	}
	return v;
}

void vertex() {
	if (!surface_veil) {
		// INSTANCE_CUSTOM: x = phase [0..1], y = rise speed, z = base radius, w = seed [0..1]
		vec4 custom = INSTANCE_CUSTOM;
		float phase = custom.x;
		float speed = max(custom.y, 0.04) * drift_speed;
		float base_r = max(custom.z, 0.8);
		float seed = custom.w;

		float life = fract(phase + TIME * speed);
		float climb = mix(life, life * life, 0.22) * rise_height;

		// Soft thermal updraft spiral + light valley breeze drift
		float swirl_a = seed * 6.2831853 + TIME * (0.28 + seed * 0.18) + life * 2.35;
		float swirl_r = (0.18 + 0.72 * life) * (0.65 + 0.55 * sin(seed * 19.3));
		vec3 breeze = vec3(0.45, 0.0, 0.25) * (life * life);
		vec3 base_world = MODEL_MATRIX[3].xyz;
		vec3 world_center = base_world + vec3(cos(swirl_a) * swirl_r, climb, sin(swirl_a) * swirl_r) + breeze;

		// Gentle per-wisp expansion & rotation
		float puff_r = base_r * mix(0.62, 1.68, smoothstep(0.0, 1.0, life));
		float spin_dir = seed > 0.5 ? 1.0 : -1.0;
		float spin = seed * 6.2831853 + spin_dir * (life * 0.95 + TIME * 0.08);
		float cs = cos(spin);
		float sn = sin(spin);
		vec2 qv = VERTEX.xy * puff_r;
		vec2 rot_v = vec2(qv.x * cs - qv.y * sn, qv.x * sn + qv.y * cs);

		// Camera-facing view-space billboard so 360-degree yaw & pitch stay volumetric
		vec3 view_center = (VIEW_MATRIX * vec4(world_center, 1.0)).xyz;
		vec3 view_pos = view_center + vec3(rot_v.x, rot_v.y, 0.0);
		POSITION = PROJECTION_MATRIX * vec4(view_pos, 1.0);

		v_life = life;
		v_seed = seed;
		v_cam_dist = length(view_center);
		v_frag_depth = -view_pos.z;
		v_world_xz = world_center.xz;
		v_view_ndotv = 1.0;
	} else {
		// Horizontal water-hugging veil (+0.14m over thermal pool surface)
		vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		// Subtle slow breathing undulation so the veil feels alive rather than rigid
		world_pos.y += sin(world_pos.x * 0.75 + TIME * 0.65) * 0.035 + cos(world_pos.z * 0.85 - TIME * 0.52) * 0.035;
		vec3 view_pos = (VIEW_MATRIX * vec4(world_pos, 1.0)).xyz;
		POSITION = PROJECTION_MATRIX * vec4(view_pos, 1.0);

		vec3 world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 to_cam = normalize(CAMERA_POSITION_WORLD - world_pos);

		v_life = 0.0;
		v_seed = fract(MODEL_MATRIX[3].x * 0.17 + MODEL_MATRIX[3].z * 0.23);
		v_cam_dist = length(view_pos);
		v_frag_depth = -view_pos.z;
		v_world_xz = world_pos.xz;
		v_view_ndotv = abs(dot(world_n, to_cam));
	}
}

void fragment() {
	// Soft depth-buffer blending (Forward Plus / Vulkan reverse-Z compatible via INV_PROJECTION_MATRIX)
	float raw_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 upos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
	float scene_depth = -(upos.z / max(abs(upos.w), 0.00001));
	float depth_diff = scene_depth - v_frag_depth;
	float soft_depth = smoothstep(0.0, max(soft_depth_range, 0.05), depth_diff);

	// Far-distance gentle fade before DetailRoot LOD swap (155m)
	float far_fade = 1.0 - smoothstep(105.0, 148.0, v_cam_dist);

	vec3 day_lit = steam_tint * vec3(1.0, 0.995, 0.985);
	vec3 day_shade = steam_tint * vec3(0.76, 0.86, 0.96);
	vec3 night_warm = vec3(1.0, 0.78, 0.56);
	vec3 night_cool = vec3(0.56, 0.66, 0.84);

	if (!surface_veil) {
		// Near-camera lens dissolve so walking inside steam never clouds the viewport
		float near_fade = smoothstep(1.30, 3.65, v_cam_dist);
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r >= 0.99) {
			discard;
		}

		// Domain-warped swirling FBM cloud wisp
		float t = TIME * 0.22 * drift_speed;
		vec2 q = p * 1.55 + vec2(v_seed * 11.3, v_seed * 7.1);
		vec2 warp = vec2(
			fbm(q + vec2(t * 0.7, -t * 0.45)),
			fbm(q + vec2(-t * 0.55 + 4.2, t * 0.62 + 1.9))
		);
		float billow = fbm(q * 1.25 + (warp - 0.5) * 1.35 + vec2(0.0, -t * 0.85));

		// Soft organic feathered silhouette — zero quad corners or circular outlines
		float radial = 1.0 - smoothstep(0.18, 0.96, r + (0.48 - billow) * 0.42);
		float wispy = smoothstep(0.24, 0.78, billow) * radial;

		// Smooth birth at pool surface and wispy dissipation aloft
		float birth = smoothstep(0.0, 0.18, v_life);
		float decay = 1.0 - smoothstep(0.42, 1.0, v_life);
		float life_env = birth * decay;

		float alpha = wispy * life_env * soft_depth * near_fade * far_fade * density;
		if (alpha < 0.008) {
			discard;
		}

		// Painterly vertical + density shading; warmer near lanterns/pool water at night
		float top_light = smoothstep(-0.65, 0.75, -p.y * 0.55 + (billow - 0.45) * 0.75);
		vec3 day_col = mix(day_shade, day_lit, top_light);
		float warm_height = (1.0 - smoothstep(0.0, 0.78, v_life)) * (0.65 + 0.35 * top_light);
		vec3 night_col = mix(night_cool, night_warm, warm_height);
		ALBEDO = mix(day_col, night_col, night_warmth);
		ALPHA = clamp(alpha, 0.0, 0.58);
	} else {
		// Surface-hugging gossamer mist veil: drifting pockets revealing clear turquoise pool water
		float near_fade = smoothstep(0.90, 2.40, v_cam_dist);
		// Soft grazing fade so edge-on angles never look like a flat razor sheet
		float graze_fade = smoothstep(0.06, 0.32, v_view_ndotv);
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r >= 0.99) {
			discard;
		}

		float t = TIME * 0.14 * drift_speed;
		vec2 uv_w = v_world_xz * 0.28;
		vec2 drift_a = uv_w + vec2(t * 0.65 + v_seed * 5.0, -t * 0.42);
		vec2 drift_b = uv_w * 1.75 + vec2(-t * 0.48, t * 0.55 + v_seed * 3.0);
		float n1 = fbm(drift_a);
		float n2 = fbm(drift_b + (n1 - 0.5) * 0.9);
		float veil_tex = smoothstep(0.30, 0.80, n1 * 0.58 + n2 * 0.42);

		float radial = 1.0 - smoothstep(0.36, 0.96, r + (0.46 - n1) * 0.36);
		float alpha = veil_tex * radial * soft_depth * near_fade * graze_fade * far_fade * density;
		if (alpha < 0.008) {
			discard;
		}

		vec3 day_col = mix(day_shade, day_lit, 0.55 + 0.45 * n2);
		vec3 night_col = mix(night_cool * 0.95, night_warm, 0.72 * (0.45 + 0.55 * n2));
		ALBEDO = mix(day_col, night_col, night_warmth);
		ALPHA = clamp(alpha, 0.0, 0.34);
	}
}

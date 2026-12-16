shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Lightweight GPU seasonal atmosphere particles (0=spring petals, 1=autumn leaves, 2=winter snow).
uniform int particle_mode = 0;
uniform float opacity : hint_range(0.0, 1.0) = 0.0;
uniform vec3 box_center = vec3(2.0, 4.5, -2.0);
uniform vec3 box_size = vec3(28.0, 9.0, 26.0);

varying vec3 v_tint;
varying float v_fade;

void vertex() {
	// Per-instance deterministic seed packed into INSTANCE_CUSTOM:
	// x = phase [0..1], y = fall_speed_scale [0.7..1.3], z = color_seed [0..1], w = size
	vec4 custom = INSTANCE_CUSTOM;
	float phase = custom.x;
	float speed_mul = max(custom.y, 0.4);
	float col_seed = custom.z;
	float size = max(custom.w, 0.02);

	vec3 base_pos = MODEL_MATRIX[3].xyz;
	float fall_speed = (particle_mode == 2) ? 0.85 : ((particle_mode == 1) ? 0.62 : 0.44);
	float drift_x = (particle_mode == 2) ? 0.36 : ((particle_mode == 1) ? 0.82 : 0.95);
	float drift_z = (particle_mode == 2) ? -0.18 : -0.32;

	float t = TIME * speed_mul;
	vec3 rel = base_pos - (box_center - box_size * 0.5);
	rel.x = mod(rel.x + t * drift_x, box_size.x);
	rel.z = mod(rel.z + t * drift_z, box_size.z);
	rel.y = mod(rel.y - t * fall_speed, box_size.y);

	vec3 world_pos = (box_center - box_size * 0.5) + rel;
	// Gentle fluttering / swirling breeze motion
	float flutter_amp = (particle_mode == 2) ? 0.24 : 0.42;
	world_pos.x += sin(t * 1.45 + phase * TAU) * flutter_amp;
	world_pos.z += cos(t * 1.15 + phase * TAU * 1.7) * flutter_amp * 0.8;
	world_pos.y += sin(t * 2.1 + phase * TAU * 0.9) * (flutter_amp * 0.28);

	// Soft vertical fade near top spawn & ground landing so particles never pop in/out.
	float y_norm = rel.y / max(box_size.y, 0.01);
	v_fade = smoothstep(0.0, 0.14, y_norm) * (1.0 - smoothstep(0.84, 1.0, y_norm));

	// Palette per seasonal mode
	if (particle_mode == 0) {
		// Spring sakura / apple-blossom petals (warm blush pink to sunlit cream)
		v_tint = mix(vec3(0.99, 0.72, 0.82), vec3(1.00, 0.95, 0.92), col_seed);
	} else if (particle_mode == 1) {
		// Autumn maple & golden birch leaves
		vec3 gold = vec3(0.96, 0.72, 0.16);
		vec3 maple = vec3(0.88, 0.30, 0.10);
		v_tint = mix(maple, gold, col_seed);
	} else {
		// Winter fine crisp snowflakes
		v_tint = mix(vec3(0.88, 0.94, 1.00), vec3(1.00, 1.00, 1.00), col_seed);
	}

	if (particle_mode == 2) {
		// Camera-facing soft round snowflake billboard
		vec4 view_center = VIEW_MATRIX * vec4(world_pos, 1.0);
		view_center.xy += VERTEX.xy * size;
		POSITION = PROJECTION_MATRIX * view_center;
	} else {
		// Tumbling 3D petal / maple leaf in world space
		float a = t * 2.4 + phase * TAU;
		float b = t * 1.7 + phase * TAU * 1.3;
		float ca = cos(a); float sa = sin(a);
		float cb = cos(b); float sb = sin(b);
		vec3 local = VERTEX * size;
		// Slightly elongated leaf/petal silhouette
		local.x *= 1.35;
		local.y *= 0.82;
		vec3 r1 = vec3(local.x * ca - local.y * sa, local.x * sa + local.y * ca, local.z);
		vec3 r2 = vec3(r1.x, r1.y * cb - r1.z * sb, r1.y * sb + r1.z * cb);
		POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world_pos + r2, 1.0));
	}
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float shape = 0.0;
	if (particle_mode == 2) {
		// Soft circular fine snowflake
		float d = length(q);
		shape = 1.0 - smoothstep(0.25, 0.95, d);
	} else if (particle_mode == 0) {
		// Delicate oval notched blossom petal
		float d = length(vec2(q.x * 0.85, q.y * 1.15));
		shape = 1.0 - smoothstep(0.55, 0.95, d);
	} else {
		// Tapered autumn leaf silhouette
		float d = length(vec2(q.x * 0.78, q.y * (1.15 + 0.35 * abs(q.x))));
		shape = 1.0 - smoothstep(0.58, 0.96, d);
	}
	float a = shape * v_fade * opacity;
	if (a < 0.02) {
		discard;
	}
	ALBEDO = v_tint;
	ALPHA = a;
}

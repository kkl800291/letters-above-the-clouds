shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#include "camera_clearance.gdshaderinc"

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, hint_default_white;
uniform vec4 shadow_tint : source_color = vec4(0.46, 0.68, 0.84, 1.0);
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.46;
uniform float shade_threshold = 0.05;
uniform float shade_softness = 0.16;
uniform float rim_amount = 0.24;
uniform float breeze : hint_range(0.0, 1.5) = 0.35;
uniform float model_min_y = 0.0;
uniform float model_height = 1.0;
// Seasonal blend weights: x = Spring, y = Autumn, z = Winter. vec3(0.0) = Summer.
uniform vec3 season_weights = vec3(0.0);
// 0 = static stone/rock, 1 = green foliage/tree/bush, 2 = evergreen/maple (soft winter frost only)
uniform int nature_role = 1;

varying vec3 v_world_pos;

float _hash(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float _noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(_hash(i), _hash(i + vec2(1.0, 0.0)), f.x),
		mix(_hash(i + vec2(0.0, 1.0)), _hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	float h_norm = clamp((VERTEX.y - model_min_y) / max(model_height, 0.001), 0.0, 1.0);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Anchor seasonal colour to the undeformed mesh, including on windy days.
	v_world_pos = wp;
	if (breeze > 0.001 && !IN_SHADOW_PASS) {
		float sway_w = smoothstep(0.22, 0.95, h_norm);
		float wave = sin(dot(wp.xz, vec2(0.32, 0.24)) - TIME * 0.92
				+ 0.55 * sin(wp.z * 0.38 - TIME * 0.43));
		float near_detail = 1.0 - smoothstep(10.0, 32.0, distance(wp, CAMERA_POSITION_WORLD));
		float flutter = sin(dot(wp, vec3(1.9, 1.1, 2.4)) - TIME * 2.1) * 0.09 * near_detail;
		VERTEX += vec3(0.024, -0.005, -0.012) * (wave + flutter) * breeze * sway_w * model_height;
	}
}

void fragment() {
	if (reveal_player && !IN_SHADOW_PASS) {
		vec3 focus = (VIEW_MATRIX * vec4(postman_focus, 1.0)).xyz;
		if (clears_sightline(VERTEX, focus, FRAGCOORD.xy)) { discard; }
	}
	vec3 texel = texture(albedo_tex, UV).rgb * albedo_color.rgb;
	float s_sum = season_weights.x + season_weights.y + season_weights.z;
	if (nature_role > 0 && s_sum > 0.001) {
		float is_leaf = smoothstep(0.02, 0.11, texel.g - max(texel.r * 0.88, texel.b));
		float luma = dot(texel, vec3(0.299, 0.587, 0.114));
		float sun_exp = smoothstep(0.12, 0.72, luma);
		float clump = _noise(v_world_pos.xz * 0.7 + vec2(v_world_pos.y * 0.45, -v_world_pos.y * 0.35));
		if (nature_role == 1) {
			if (season_weights.x > 0.001) {
				vec3 sp = mix(vec3(0.18, 0.52, 0.18), vec3(0.68, 0.90, 0.30), sun_exp);
				float blossom = smoothstep(0.62, 0.85, clump) * smoothstep(0.45, 0.85, sun_exp);
				sp = mix(sp, vec3(1.0, 0.80, 0.86), blossom * 0.58);
				texel = mix(texel, sp, is_leaf * season_weights.x * 0.72);
			}
			if (season_weights.y > 0.001) {
				vec3 au = mix(vec3(0.46, 0.18, 0.08), vec3(0.95, 0.62, 0.16), sun_exp);
				texel = mix(texel, au, is_leaf * season_weights.y * 0.84);
			}
		}
		if (season_weights.z > 0.001) {
			float frost_mask = smoothstep(0.36, 0.78, sun_exp * 0.65 + clump * 0.40);
			vec3 wi_col = mix(texel * vec3(0.76, 0.86, 0.94), vec3(0.92, 0.96, 1.0), frost_mask * 0.76);
			float w_factor = (nature_role == 1) ? max(is_leaf, frost_mask * 0.45) : (frost_mask * 0.55);
			texel = mix(texel, wi_col, w_factor * season_weights.z * 0.82);
		}
	}
	ALBEDO = texel;
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		float wrap = clamp(dot(NORMAL, LIGHT) * 0.65 + 0.35, 0.0, 1.0);
		DIFFUSE_LIGHT += (LIGHT_COLOR / PI) * ATTENUATION * wrap;
	} else {
		// Soft lifted anime shading for undergrowth bushes, wildflowers, bamboo & mossy boulders
		// so small organic meshes stay luminous and never form muddy dark creases.
		float facing = dot(NORMAL, LIGHT);
		float light_band = smoothstep(shade_threshold - shade_softness * 1.4, shade_threshold + shade_softness * 1.2, facing + 0.16);
		float bright = clamp((light_band * 0.72 + 0.28 * max(facing, 0.0)) * mix(0.45, 1.0, ATTENUATION), 0.0, 1.0);
		vec3 bounce = mix(vec3(0.86, 0.92, 1.0), shadow_tint.rgb, shadow_strength * 0.85) * vec3(0.86, 0.92, 0.99);
		vec3 sunlight = (LIGHT_COLOR / PI) * vec3(1.10, 1.07, 1.02);
		float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.2);
		DIFFUSE_LIGHT += mix(bounce * (LIGHT_COLOR / PI), sunlight, bright);
		SPECULAR_LIGHT += vec3(1.0, 0.96, 0.78) * rim * rim_amount * bright * 0.45 * (LIGHT_COLOR / PI);
	}
}

shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "camera_clearance.gdshaderinc"

// Vertex colors carry the curved crown's sun exposure and individual leaf accents.
uniform float breeze = 0.0;
uniform float shadow_mix = 1.0;
// Seasonal blend weights: x = Spring, y = Autumn, z = Winter. vec3(0.0) = exact default Summer.
uniform vec3 season_weights = vec3(0.0);
// 0 = non-seasonal props/woodwork/birds, 1 = tree canopy, 2 = meadow flowers/herbs, 3 = turf/stone rim.
uniform int season_role = 0;

varying vec3 v_world_pos;

float season_hash(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float season_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = season_hash(i);
	float b = season_hash(i + vec2(1.0, 0.0));
	float c = season_hash(i + vec2(0.0, 1.0));
	float d = season_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	v_world_pos = p;
	// OrchardShade shares the leaf material. Keep its silhouette at rest.
	if (breeze > 0.001 && !IN_SHADOW_PASS) {
		float wind = sin(dot(p.xz, vec2(0.32, 0.24)) - TIME * 0.92
				+ 0.55 * sin(p.z * 0.38 - TIME * 0.43));
		float near_detail = 1.0 - smoothstep(10.0, 32.0, distance(p, CAMERA_POSITION_WORLD));
		float rustle = sin(dot(p, vec3(1.9, 1.1, 2.4)) - TIME * 2.1);
		// Unit-height instanced trees scale by several metres. Bound the
		// displacement in world space and keep neighbouring crowns in phase.
		vec3 bend = vec3(0.065, -0.014, -0.033) * (wind + rustle * 0.09 * near_detail) * breeze;
		vec3 scale_sq = vec3(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz),
				dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz));
		VERTEX += (transpose(mat3(MODEL_MATRIX)) * bend) / max(scale_sq, vec3(0.001));
	}
}

void fragment() {
	if (reveal_player && !IN_SHADOW_PASS) {
		vec3 focus = (VIEW_MATRIX * vec4(postman_focus, 1.0)).xyz;
		if (clears_sightline(VERTEX, focus, FRAGCOORD.xy)) { discard; }
	}
	vec3 col = COLOR.rgb;
	float season_sum = season_weights.x + season_weights.y + season_weights.z;
	if (season_role > 0 && season_sum > 0.0001) {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		float tree_var = season_noise(v_world_pos.xz * 0.18 + vec2(2.1, -1.3));
		float clump_var = season_noise(v_world_pos.xz * 0.85 + vec2(v_world_pos.y * 0.65, -v_world_pos.y * 0.42));

		if (season_role == 1) {
			// Tree canopies: preserve crown sun/shade depth via luma while shifting seasonal palette.
			float sun_exp = smoothstep(0.10, 0.68, luma);
			if (season_weights.x > 0.0001) {
				vec3 sp_dark = vec3(0.11, 0.36, 0.16);
				vec3 sp_mid = vec3(0.32, 0.72, 0.18);
				vec3 sp_hi = vec3(0.76, 0.93, 0.30);
				vec3 sp_leaf = mix(mix(sp_dark, sp_mid, smoothstep(0.0, 0.55, sun_exp)), sp_hi, smoothstep(0.45, 1.0, sun_exp));
				// Delicate pink/cream spring blossom clusters on sunlit crown tips.
				float blossom = smoothstep(0.58, 0.82, clump_var) * smoothstep(0.42, 0.82, sun_exp);
				vec3 petal_col = mix(vec3(0.98, 0.74, 0.82), vec3(1.00, 0.95, 0.92), tree_var);
				sp_leaf = mix(sp_leaf, petal_col, blossom * 0.68);
				col = mix(col, sp_leaf, season_weights.x * 0.88);
			}
			if (season_weights.y > 0.0001) {
				// Golden honey to burnt maple orange & warm crimson across trees and branch tiers.
				vec3 au_dark = mix(vec3(0.28, 0.11, 0.09), vec3(0.36, 0.18, 0.06), tree_var);
				vec3 au_mid = mix(vec3(0.78, 0.25, 0.08), vec3(0.86, 0.48, 0.10), clamp(tree_var * 0.7 + clump_var * 0.3, 0.0, 1.0));
				vec3 au_hi = mix(vec3(0.96, 0.58, 0.14), vec3(0.98, 0.80, 0.24), tree_var);
				vec3 au_leaf = mix(mix(au_dark, au_mid, smoothstep(0.0, 0.54, sun_exp)), au_hi, smoothstep(0.48, 1.0, sun_exp));
				col = mix(col, au_leaf, season_weights.y * 0.94);
			}
			if (season_weights.z > 0.0001) {
				// Low-saturation frosted sage-pine foliage topped with soft sunlit snow caps.
				vec3 wi_dark = vec3(0.16, 0.24, 0.27);
				vec3 wi_mid = vec3(0.34, 0.43, 0.45);
				vec3 wi_leaf = mix(wi_dark, wi_mid, sun_exp);
				float snow_cap = smoothstep(0.44, 0.82, sun_exp * 0.72 + clump_var * 0.36);
				vec3 snow_col = mix(vec3(0.80, 0.88, 0.96), vec3(0.96, 0.98, 1.00), clump_var);
				wi_leaf = mix(wi_leaf, snow_col, snow_cap * 0.88);
				col = mix(col, wi_leaf, season_weights.z * 0.94);
			}
		} else if (season_role == 2) {
			// Meadow wildflowers & creek irises: separate green foliage from bright petals.
			float is_green = smoothstep(0.02, 0.12, col.g - max(col.r, col.b));
			if (season_weights.x > 0.0001) {
				vec3 sp_green = mix(vec3(0.18, 0.56, 0.15), vec3(0.64, 0.88, 0.24), smoothstep(0.12, 0.55, luma));
				vec3 sp_petal = mix(col, mix(vec3(1.0, 0.78, 0.84), vec3(1.0, 0.94, 0.62), clump_var), 0.38);
				col = mix(col, mix(sp_petal, sp_green, is_green), season_weights.x * 0.85);
			}
			if (season_weights.y > 0.0001) {
				vec3 au_reed = mix(vec3(0.46, 0.32, 0.11), vec3(0.82, 0.58, 0.18), smoothstep(0.10, 0.55, luma));
				vec3 au_petal = mix(vec3(0.92, 0.56, 0.16), vec3(0.96, 0.84, 0.58), clump_var);
				col = mix(col, mix(au_petal, au_reed, is_green), season_weights.y * 0.90);
			}
			if (season_weights.z > 0.0001) {
				vec3 wi_stem = mix(vec3(0.32, 0.40, 0.42), vec3(0.70, 0.78, 0.86), clump_var);
				vec3 wi_frost = mix(vec3(0.80, 0.88, 0.95), vec3(0.95, 0.98, 1.00), clump_var);
				col = mix(col, mix(wi_frost, wi_stem, is_green), season_weights.z * 0.92);
			}
		} else if (season_role == 3) {
			// Island rim grass lip & distant windmill pasture: recolor ONLY green grass vertices, keep stone intact.
			float is_turf = smoothstep(0.025, 0.13, col.g - max(col.r, col.b));
			if (season_weights.x > 0.0001) {
				vec3 sp_turf = mix(vec3(0.28, 0.68, 0.14), vec3(0.62, 0.88, 0.22), clump_var);
				col = mix(col, sp_turf, is_turf * season_weights.x * 0.78);
			}
			if (season_weights.y > 0.0001) {
				vec3 au_turf = mix(vec3(0.62, 0.40, 0.12), vec3(0.86, 0.60, 0.16), clump_var);
				col = mix(col, au_turf, is_turf * season_weights.y * 0.90);
			}
			if (season_weights.z > 0.0001) {
				vec3 snow_turf = mix(vec3(0.78, 0.86, 0.95), vec3(0.94, 0.97, 1.00), clump_var);
				col = mix(col, snow_turf, is_turf * 0.92 * season_weights.z);
			}
		}
	}
	ALBEDO = col;
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += (LIGHT_COLOR / PI) * ATTENUATION * 0.85;
	} else {
		vec3 light_scale = LIGHT_COLOR / PI;
		float lightness = (1.0 - ATTENUATION) * shadow_mix;
		DIFFUSE_LIGHT += mix(vec3(1.0),vec3(0.42,0.66,0.91),lightness) * light_scale;
		SPECULAR_LIGHT += vec3(0.004,0.016,0.026) * lightness * light_scale;
	}
}

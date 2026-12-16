shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "meadow.gdshaderinc"

uniform vec3 player_pos;
uniform vec4 base_color : source_color = vec4(1.0);
uniform vec4 tip_color : source_color = vec4(1.0);
uniform bool layered_field = false;
uniform bool broad_strokes = false;
// Seasonal blend weights: x = Spring, y = Autumn, z = Winter. vec3(0.0) = exact default Summer.
uniform vec3 season_weights = vec3(0.0);
varying vec3 blade_color;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 p = root.xz;
	float t = 1.0-UV.y;
	float wave = gust(p,TIME);
	float seed = fract(dot(p,vec2(7.38,49.62)));
	float camera_dist = distance(root, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	float near_detail = 1.0 - smoothstep(8.0, 26.0, camera_dist);
	// Retain the terrain's shared gust, fading just the fine tip movement.
	float sweep = 0.52 + 0.28*wave + sin(p.y*1.8 - TIME*2.1)*0.045*near_detail;
	vec2 diff = p-player_pos.xz;
	float press = (1.0-smoothstep(0.14,0.99,length(diff)))*t*t;
	// The broad strokes stay rooted at all distances. Fine blades taper out
	// per tuft long before their island-wide detail batch is culled.
	if (layered_field) {
		float distance_fade = smoothstep(32.0, 79.0, camera_dist);
		if (broad_strokes) {
			VERTEX.xz *= mix(0.54, 1.18, distance_fade);
		} else {
			VERTEX *= 1.0 - distance_fade;
			t *= 1.0 - distance_fade;
		}
	}
	// Winter grass hunkers softly lower beneath snow drifts while preserving full wind & trample response.
	VERTEX.y *= mix(1.0, 0.62, season_weights.z);
	vec3 bend = vec3(1.0,-0.16,-0.45)*sweep*0.32*t*t;
	bend.xz += diff*press*0.74;
	bend.y -= press*0.23;
	// Account for each instance's rotation so the whole meadow leans with the wind.
	if (layered_field) {
		// Avoid amplifying the bend twice on tall wheat instances.
		vec3 scale_squared = vec3(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz),
			dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz));
		VERTEX += (transpose(mat3(MODEL_MATRIX)) * bend) / max(scale_squared, vec3(0.001));
	} else {
		VERTEX += transpose(mat3(MODEL_MATRIX)) * bend;
	}
	NORMAL = vec3(0.0,1.0,0.0);
	float glint = (0.25 + 0.50*seed + 0.25*wave)*t;
	if (layered_field) {
		float sun = clamp(0.08 + 0.19 * seed + t * 0.52 + glint * 0.30 + 0.09 * wave, 0.0, 1.0);
		blade_color = mix(base_color.rgb, tip_color.rgb, sun);
	} else {
		vec3 base = meadow_paint(p,TIME);
		blade_color = mix(base*(0.78+seed*0.18),vec3(0.76,0.90,0.25),clamp(glint*0.73,0.0,1.0));
	}

	float season_sum = season_weights.x + season_weights.y + season_weights.z;
	if (season_sum > 0.0001) {
		if (season_weights.x > 0.0001) {
			vec3 sp_base = mix(vec3(0.24, 0.68, 0.12), vec3(0.68, 0.90, 0.22), 0.35 + 0.45 * seed + 0.20 * wave);
			vec3 sp_tip = vec3(0.86, 0.95, 0.36);
			vec3 spring_col = mix(sp_base, sp_tip, clamp(glint * 0.80, 0.0, 1.0));
			blade_color = mix(blade_color, spring_col, season_weights.x * 0.82);
		}
		if (season_weights.y > 0.0001) {
			vec3 au_low = mix(vec3(0.54, 0.33, 0.08), vec3(0.76, 0.48, 0.12), seed);
			vec3 au_tip = mix(vec3(0.92, 0.69, 0.20), vec3(0.84, 0.36, 0.11), smoothstep(0.62, 0.95, seed));
			vec3 autumn_col = mix(au_low, au_tip, clamp(0.22 + glint * 0.82, 0.0, 1.0));
			blade_color = mix(blade_color, autumn_col, season_weights.y * 0.94);
		}
		if (season_weights.z > 0.0001) {
			vec3 wi_low = mix(vec3(0.42, 0.52, 0.54), vec3(0.64, 0.74, 0.82), seed);
			vec3 wi_tip = vec3(0.90, 0.95, 1.00);
			vec3 winter_col = mix(wi_low, wi_tip, clamp(0.32 + t * 0.62 + 0.12 * seed, 0.0, 1.0));
			blade_color = mix(blade_color, winter_col, season_weights.z * 0.92);
		}
	}
}

void fragment() {
	ALBEDO = blade_color;
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += (LIGHT_COLOR / PI) * ATTENUATION * 0.85;
	} else {
		vec3 light_scale = LIGHT_COLOR / PI;
		vec3 lit = meadow_light(ATTENUATION);
		lit = mix(lit, mix(vec3(0.48, 0.65, 0.90), vec3(1.0), smoothstep(0.04, 0.97, ATTENUATION)), season_weights.z * 0.65);
		DIFFUSE_LIGHT += lit * light_scale;
		SPECULAR_LIGHT += vec3(0.004,0.04,0.069)*(1.0-ATTENUATION) * light_scale;
	}
}

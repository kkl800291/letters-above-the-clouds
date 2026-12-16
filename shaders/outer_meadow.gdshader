shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "meadow.gdshaderinc"

// Seasonal blend weights: x = Spring, y = Autumn, z = Winter. vec3(0.0) = Summer.
uniform vec3 season_weights = vec3(0.0);

varying vec3 world_pos;
varying vec3 local_pos;
varying vec3 slope;
varying float pasture;

void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slope = NORMAL;
}

void fragment() {
	vec2 p = world_pos.xz;
	float patchiness = wash(p * 0.62);
	float mid_wash = wash(p * 1.48);
	float fleck = wash(p * 8.6);
	float crumb = wash(p * 21.0);
	float wind = gust(p, TIME);

	// Semantic channels from OuterIslandBuilder:
	//   COLOR.rgb = biome-curated ground / wheat / slate / marble tint
	//   COLOR.a   = meadow grass coverage mask
	//   UV.x      = scenic winding path weight (from ArchipelagoData.outer_path_weight)
	//   UV.y      = island rim cliff weight
	vec3 ground_tint = COLOR.rgb;
	float cover = COLOR.a;
	float path_mask = UV.x;
	float cliff_raw = max(UV.y, smoothstep(0.32, 0.76, 1.0 - slope.y));
	float cliff = smoothstep(0.16, 0.70, cliff_raw);

	// Feathered painterly trail mask matching Windbell Meadow's ghibli_terrain.gdshader
	float trail = smoothstep(0.36, 0.58, path_mask + 0.19 * (mid_wash - 0.5) + 0.21 * (fleck - 0.5) + 0.08 * (crumb - 0.5));
	trail *= (1.0 - cliff);
	pasture = (1.0 - cliff) * (1.0 - trail) * clamp(cover, 0.0, 1.0);

	// 1. Lush Miyazaki meadow paint (blends biome identity with Windbell Meadow wind-swept brush strokes)
	float grain = wash(vec2(p.x * 1.8 + p.y, p.y * 4.1 - p.x) + patchiness * 1.7);
	float blade_fleck = smoothstep(0.62, 0.90, grain);
	float wheat = smoothstep(0.015, 0.22, ground_tint.r - ground_tint.g);
	vec3 paint = meadow_paint(p, TIME);
	vec3 grass = ground_tint * (0.84 + 0.28 * patchiness + 0.13 * grain + 0.08 * wind);
	grass = mix(grass, paint, 0.36 * (1.0 - wheat));
	grass *= 0.95 + 0.10 * fleck + 0.055 * (crumb - 0.5);
	grass += mix(vec3(0.075, 0.092, 0.024), vec3(0.15, 0.11, 0.022), wheat) * blade_fleck;

	// 2. Warm pebbled dirt / pale stone paths (matching Windbell Meadow's sandy village lane)
	float pale_stone = smoothstep(0.66, 0.86, min(ground_tint.r, min(ground_tint.g, ground_tint.b)));
	vec3 warm_sand = mix(vec3(0.755, 0.535, 0.305), vec3(0.985, 0.875, 0.675), 0.52 * mid_wash + 0.35 * fleck + 0.13 * crumb);
	warm_sand *= 1.0 - 0.10 * smoothstep(0.72, 0.86, crumb);
	vec3 flagstone = mix(vec3(0.74, 0.74, 0.72), vec3(0.94, 0.92, 0.86), 0.50 * mid_wash + 0.36 * fleck + 0.14 * crumb);
	flagstone *= 1.0 - 0.08 * smoothstep(0.74, 0.88, crumb);
	vec3 trail_col = mix(warm_sand, flagstone, pale_stone * 0.78);

	// 3. Textured non-grass plazas / volcanic slate / marble platforms (no flat vertex colors!)
	vec3 plaza_col = ground_tint * (0.91 + 0.12 * mid_wash + 0.09 * fleck - 0.06 * smoothstep(0.74, 0.88, crumb));

	// 4. Stratified Miyazaki limestone cliffs with blue-slate depth falloff (matching Windbell Meadow)
	float stone = wash(vec2(dot(p, vec2(0.82, 0.54)), local_pos.y * 0.52) + 0.36 * mid_wash);
	vec3 limestone = mix(vec3(0.29, 0.44, 0.57), vec3(0.88, 0.84, 0.70), 0.30 + 0.64 * smoothstep(0.30, 0.78, stone));
	limestone = mix(limestone, vec3(0.39, 0.62, 0.80), smoothstep(1.0, 12.0, -local_pos.y) * 0.74);

	// 5. Full 4-season painterly harmony across grass, paths, plazas, and cliff ledges
	float season_sum = season_weights.x + season_weights.y + season_weights.z;
	if (season_sum > 0.0001) {
		float drift_var = wash(p * 0.24 + vec2(4.2, -2.7));
		if (season_weights.x > 0.0001) {
			float sp = season_weights.x;
			vec3 spring_grass = mix(vec3(0.24, 0.64, 0.12), vec3(0.62, 0.88, 0.21), clamp(0.35 + 0.48 * drift_var + 0.18 * fleck, 0.0, 1.0));
			float blossom = smoothstep(0.74, 0.92, fleck * 0.6 + crumb * 0.4) * smoothstep(0.35, 0.75, mid_wash);
			spring_grass = mix(spring_grass, vec3(0.96, 0.78, 0.84), blossom * 0.24);
			grass = mix(grass, spring_grass, sp * 0.72 * (1.0 - wheat * 0.55));
			trail_col = mix(trail_col, trail_col * vec3(1.03, 1.00, 0.96), sp * 0.45);
		}
		if (season_weights.y > 0.0001) {
			float au = season_weights.y;
			vec3 gold_grass = mix(vec3(0.56, 0.35, 0.09), vec3(0.86, 0.61, 0.15), clamp(0.28 + 0.54 * drift_var + 0.20 * mid_wash, 0.0, 1.0));
			float maple_patch = smoothstep(0.56, 0.86, wash(p * 0.38 - vec2(1.9, 3.3)));
			gold_grass = mix(gold_grass, vec3(0.74, 0.30, 0.09), maple_patch * 0.38);
			grass = mix(grass, gold_grass, au * 0.86);
			float leaf_dust = smoothstep(0.68, 0.88, crumb) * (1.0 - smoothstep(0.45, 0.80, path_mask));
			trail_col = mix(trail_col, mix(trail_col * vec3(0.96, 0.86, 0.74), vec3(0.72, 0.34, 0.12), leaf_dust * 0.52), au * 0.72);
		}
		if (season_weights.z > 0.0001) {
			float wi = season_weights.z;
			float flat_top = smoothstep(0.46, 0.84, slope.y);
			vec3 snow = mix(vec3(0.77, 0.85, 0.94), vec3(0.94, 0.97, 1.00), 0.42 + 0.42 * drift_var + 0.16 * fleck);
			vec3 frozen_turf = mix(vec3(0.32, 0.42, 0.40), vec3(0.54, 0.62, 0.58), mid_wash);
			grass = mix(grass, mix(frozen_turf, snow, clamp(flat_top * (0.86 + 0.14 * mid_wash), 0.0, 1.0)), wi);
			plaza_col = mix(plaza_col, mix(plaza_col * vec3(0.88, 0.92, 0.98), snow, flat_top * 0.52), wi * 0.80);
			float path_snow = smoothstep(0.20, 0.72, 1.0 - path_mask) * 0.65 + 0.22 * mid_wash;
			trail_col = mix(trail_col, mix(trail_col * vec3(0.85, 0.88, 0.93), snow, clamp(path_snow, 0.0, 0.80)), wi);
			float ledge_snow = smoothstep(0.66, 0.90, slope.y) * smoothstep(0.28, 0.72, stone);
			limestone = mix(limestone, mix(limestone * vec3(0.88, 0.93, 1.02), snow, ledge_snow * 0.75), wi * 0.82);
		}
	}

	vec3 base = mix(plaza_col, grass, clamp(cover, 0.0, 1.0));
	base = mix(base, trail_col, trail);
	ALBEDO = mix(base, limestone, cliff);
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		float wrap = clamp(dot(NORMAL, LIGHT) * 0.60 + 0.40, 0.0, 1.0);
		DIFFUSE_LIGHT += (LIGHT_COLOR / PI) * ATTENUATION * wrap;
	} else {
		vec3 light_scale = LIGHT_COLOR / PI;
		// Rich 3D hillside & cliff directional relief matching Windbell Meadow's ghibli_terrain.gdshader
		float slope_light = clamp(dot(NORMAL, LIGHT) * 0.52 + 0.65, 0.57, 1.12);
		vec3 cool = mix(vec3(0.55, 0.67, 0.91), vec3(0.22, 0.55, 0.95), pasture);
		cool = mix(cool, vec3(0.46, 0.63, 0.90), season_weights.z * 0.65 * pasture);
		DIFFUSE_LIGHT += mix(cool, vec3(slope_light), smoothstep(0.04, 0.96, ATTENUATION)) * light_scale;
		SPECULAR_LIGHT += vec3(0.004, 0.036, 0.062) * (1.0 - ATTENUATION) * pasture * light_scale;
	}
}

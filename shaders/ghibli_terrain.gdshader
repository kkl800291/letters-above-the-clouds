shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#include "meadow.gdshaderinc"

// Seasonal blend weights: x = Spring, y = Autumn, z = Winter. vec3(0.0) = exact default Summer.
uniform vec3 season_weights = vec3(0.0);

varying vec3 pos;
varying vec3 slope;
varying float pasture;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	slope = NORMAL;
}

void fragment() {
	vec2 p = pos.xz;
	float patchiness = wash(p*1.46);
	float fleck = wash(p*9.0);
	float crumb = wash(p*22.0);
	float stone = wash(vec2(dot(p,vec2(1.12,0.63)),pos.y*0.61) + 0.38*patchiness);
	float cliff = smoothstep(0.18,0.72,max(COLOR.g, 1.0-slope.y));
	float trail = smoothstep(0.38,0.57,COLOR.r + 0.21*(patchiness-0.5)+0.23*(fleck-0.5)+0.08*(crumb-0.5));
	float bank = smoothstep(0.12,0.84,COLOR.b + (fleck-0.5)*0.19);
	pasture = (1.0-cliff)*(1.0-trail);
	vec3 grass = meadow_paint(p,TIME);
	grass *= 0.95 + 0.1*fleck + 0.055*(crumb-0.5);
	vec3 sand = mix(vec3(0.755,0.53,0.297),vec3(0.99,0.871,0.669),0.55*patchiness + 0.34*fleck + 0.11*crumb);
	sand *= 1.0 - 0.11*smoothstep(0.72,0.85,crumb);
	vec3 limestone = mix(vec3(0.257,0.41,0.54),vec3(0.88,0.845,0.694),0.32 + 0.63*smoothstep(0.32,0.79,stone));
	limestone = mix(limestone,vec3(0.37,0.62,0.80),smoothstep(1.0,9.0,-pos.y)*0.79);
	vec3 creek_bank = mix(vec3(0.098,0.31,0.224),vec3(0.41,0.55,0.36),patchiness);

	float season_sum = season_weights.x + season_weights.y + season_weights.z;
	if (season_sum > 0.0001) {
		float drift_var = wash(p * 0.28 + vec2(4.2, -2.7));
		// Spring: luminous tender chartreuse-green meadow with subtle blossom dappling.
		if (season_weights.x > 0.0001) {
			float sp = season_weights.x;
			vec3 spring_grass = mix(vec3(0.24, 0.65, 0.11), vec3(0.62, 0.88, 0.21), clamp(0.35 + 0.50 * drift_var + 0.18 * fleck, 0.0, 1.0));
			float blossom_fleck = smoothstep(0.74, 0.92, fleck * 0.6 + crumb * 0.4) * smoothstep(0.35, 0.75, patchiness);
			spring_grass = mix(spring_grass, vec3(0.96, 0.78, 0.84), blossom_fleck * 0.26);
			grass = mix(grass, spring_grass, sp * 0.78);
			sand = mix(sand, sand * vec3(1.03, 1.00, 0.95), sp * 0.5);
		}
		// Autumn: warm golden-wheat & amber-ochre pasture with dappled maple-russet patches.
		if (season_weights.y > 0.0001) {
			float au = season_weights.y;
			vec3 gold_grass = mix(vec3(0.58, 0.36, 0.09), vec3(0.86, 0.61, 0.15), clamp(0.28 + 0.55 * drift_var + 0.22 * patchiness, 0.0, 1.0));
			float maple_patch = smoothstep(0.56, 0.86, wash(p * 0.42 - vec2(1.9, 3.3)));
			gold_grass = mix(gold_grass, vec3(0.74, 0.30, 0.09), maple_patch * 0.42);
			grass = mix(grass, gold_grass, au * 0.92);
			creek_bank = mix(creek_bank, mix(vec3(0.34, 0.28, 0.12), vec3(0.56, 0.42, 0.18), patchiness), au * 0.82);
			float leaf_dust = smoothstep(0.68, 0.88, crumb) * (1.0 - smoothstep(0.45, 0.80, COLOR.r));
			sand = mix(sand, mix(sand * vec3(0.96, 0.86, 0.74), vec3(0.72, 0.34, 0.12), leaf_dust * 0.55), au * 0.75);
		}
		// Winter: crisp painterly snow blanket on flats, dusted path shoulders & frosted cliff ledges.
		if (season_weights.z > 0.0001) {
			float wi = season_weights.z;
			float flat_top = smoothstep(0.46, 0.84, slope.y);
			vec3 snow = mix(vec3(0.77, 0.85, 0.94), vec3(0.94, 0.97, 1.00), 0.42 + 0.42 * drift_var + 0.16 * fleck);
			vec3 frozen_turf = mix(vec3(0.30, 0.40, 0.38), vec3(0.52, 0.60, 0.56), patchiness);
			float snow_cover = clamp(flat_top * (0.86 + 0.14 * patchiness), 0.0, 1.0);
			grass = mix(grass, mix(frozen_turf, snow, snow_cover), wi);
			creek_bank = mix(creek_bank, mix(vec3(0.24, 0.34, 0.40), snow, 0.42 * flat_top), wi * 0.85);
			// Keep the middle of the path gently readable while dusting its edges with snow.
			float path_snow = smoothstep(0.20, 0.72, 1.0 - COLOR.r) * 0.68 + 0.22 * patchiness;
			sand = mix(sand, mix(sand * vec3(0.84, 0.87, 0.92), snow, clamp(path_snow, 0.0, 0.82)), wi);
			float ledge_snow = smoothstep(0.66, 0.90, slope.y) * smoothstep(0.28, 0.72, stone);
			limestone = mix(limestone, mix(limestone * vec3(0.88, 0.93, 1.02), snow, ledge_snow * 0.75), wi * 0.82);
		}
	}

	vec3 base = mix(grass,sand,trail);
	base = mix(base, creek_bank, bank);
	ALBEDO = mix(base,limestone,cliff);
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		float wrap = clamp(dot(NORMAL, LIGHT) * 0.60 + 0.40, 0.0, 1.0);
		DIFFUSE_LIGHT += (LIGHT_COLOR / PI) * ATTENUATION * wrap;
	} else {
		vec3 light_scale = LIGHT_COLOR / PI;
		float slope_light = clamp(dot(NORMAL,LIGHT)*0.52+0.65,0.57,1.12);
		vec3 cool = mix(vec3(0.55,0.67,0.91),vec3(0.20,0.54,0.97),pasture);
		// Soften snow shadow tint from emerald-cyan toward crisp winter sky blue.
		cool = mix(cool, vec3(0.46, 0.63, 0.90), season_weights.z * 0.65 * pasture);
		DIFFUSE_LIGHT += mix(cool,vec3(slope_light),smoothstep(0.04,0.96,ATTENUATION)) * light_scale;
		SPECULAR_LIGHT += vec3(0.004,0.040,0.069) * (1.0-ATTENUATION)*pasture * light_scale;
	}
}

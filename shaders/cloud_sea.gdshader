shader_type sky;
render_mode disable_fog;

uniform sampler2D sky_painting : source_color, filter_linear_mipmap, repeat_disable;
uniform float orbit_blend : hint_range(0.0, 1.0) = 1.0;
uniform float orbit_yaw_offset : hint_range(-3.14159, 3.14159) = 0.0;
uniform float orbit_drift_speed : hint_range(-0.05, 0.05) = 0.0022;
uniform float orbit_parallax : hint_range(0.0, 0.02) = 0.0036;

// Zero weights leave the sorting-room panorama untouched.
uniform vec3 day_cycle = vec3(0.0);
uniform vec3 sky_light_dir = vec3(0.0);

// Four distinct crops of summer_clouds.png around 360 deg (90 deg apart):
// vec4(u_center, u_scale, v_offset, v_scale). Sector 2 (+Z) is flipped against
// non-matching neighbor U/V ranges to vary cloud slant without mirror seams.
vec4 sector_params(int idx) {
	if (idx == 0) {
		return vec4(0.50, 0.46, 0.00, 0.98);
	} else if (idx == 1) {
		return vec4(0.42, 0.40, 0.09, 0.88);
	} else if (idx == 2) {
		return vec4(0.52, -0.42, 0.01, 0.94);
	}
	return vec4(0.62, 0.38, 0.06, 0.91);
}

vec2 rot2d(vec2 p, float c, float s) {
	return vec2(p.x * c - p.y * s, p.x * s + p.y * c);
}

// Separates painted cumulus clouds from pure summer blue sky in linear space.
float cloud_height(vec3 rgb) {
	return clamp((rgb.r * 1.15 + rgb.g * 0.25 - rgb.b * 0.18) * 1.35, 0.0, 1.0);
}

vec3 sample_panorama_ring(vec3 dir, float elev, vec3 upper_sky) {
	float az = atan(dir.x, -dir.z);
	float s = fract(az / TAU) * 4.0;
	int i0 = int(floor(s)) % 4;
	int i1 = (i0 + 1) % 4;
	float f = fract(s);

	// Maps +17 deg -> v=0.0, -22 deg (fixed-camera center) -> v=0.50, -61 deg -> v=1.0.
	float v_base = (0.30 - elev) / 1.36;

	vec4 p0 = sector_params(i0);
	vec4 p1 = sector_params(i1);

	vec2 uv0 = vec2(p0.x + p0.y * f, (v_base - 0.5) * p0.w + 0.5 + p0.z);
	vec2 uv1 = vec2(p1.x + p1.y * (f - 1.0), (v_base - 0.5) * p1.w + 0.5 + p1.z);

	// Explicit LOD 0 avoids 1px mip-derivative seams across sector wrap boundaries.
	vec3 c0 = textureLod(sky_painting, uv0, 0.0).rgb;
	vec3 c1 = textureLod(sky_painting, uv1, 0.0).rgb;

	// Dissolve top-border clouds into clear summer sky before v reaches 0.
	c0 = mix(upper_sky, c0, smoothstep(0.015, 0.11, uv0.y));
	c1 = mix(upper_sky, c1, smoothstep(0.015, 0.11, uv1.y));

	// Wide, gentle diagonal + cloud-aware feathering across f in [0.06, 0.94].
	float t = smoothstep(0.06, 0.94, f);
	float edge_win = 4.0 * t * (1.0 - t);
	float h0 = cloud_height(c0);
	float h1 = cloud_height(c1);
	float tilt = (v_base - 0.5) * 0.12 + sin(v_base * 3.8 + float(i0) * 1.7) * 0.05;
	float w = clamp(t + ((h1 - h0) * 0.14 + tilt) * edge_win, 0.0, 1.0);

	vec3 col = mix(c0, c1, w);
	return mix(col, upper_sky, smoothstep(0.20, 0.42, elev));
}

vec3 sample_nadir_sea(vec3 dir) {
	// Conformal stereographic projection below the island: zero polar pinch at -90 deg
	// and strictly bounded |sea_p| <= 0.49 for elev <= -38 deg (no edge clamping).
	vec2 sea_p = dir.xz / (1.0 + max(-dir.y, 0.0));

	// Two gently rotated upright cumulus patches (1672/941 = 1.777 aspect -> 0.36 : 0.64).
	vec2 pa = rot2d(sea_p, 0.9492, 0.3146);
	vec2 pb = rot2d(sea_p, 0.9135, -0.4067);

	vec2 uv_a = vec2(0.66, 0.62) + pa * vec2(0.36, 0.64);
	vec2 uv_b = vec2(0.34, 0.63) + pb * vec2(0.36, 0.64);

	vec3 col_a = textureLod(sky_painting, uv_a, 0.0).rgb;
	vec3 col_b = textureLod(sky_painting, uv_b, 0.0).rgb;

	float t_ab = smoothstep(-0.34, 0.34, sea_p.x * 0.85 - sea_p.y * 0.45);
	float win_ab = 4.0 * t_ab * (1.0 - t_ab);
	float w_ab = clamp(t_ab + (cloud_height(col_b) - cloud_height(col_a)) * 0.16 * win_ab, 0.0, 1.0);
	vec3 col = mix(col_a, col_b, w_ab);

	// Subtle atmospheric depth bloom toward straight-down nadir.
	float depth_haze = smoothstep(0.66, 0.98, -dir.y) * 0.15;
	return mix(col, vec3(0.38, 0.68, 0.95), depth_haze);
}

// Map a hemisphere to a disk. The stars stay fixed to world directions while
// the painted cloud belt drifts, with no longitude seam at the back of the sky.
float star_field(vec3 ray) {
	vec2 grid = ray.xz / (1.0 + max(ray.y, -0.2)) * 115.0;
	vec2 cell = floor(grid);
	vec3 h = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	vec3 seed = fract((h.xxy + h.yzz) * h.zyx);
	vec2 offset = fract(grid) - mix(vec2(0.2), vec2(0.8), seed.xy);
	float radius = mix(0.052, 0.145, seed.x);
	return smoothstep(0.963, 0.997, seed.z) * (1.0 - smoothstep(0.01, radius, length(offset)));
}

vec3 outdoor_sky(vec3 painted, vec3 ray) {
	float dawn = day_cycle.x;
	float dusk = day_cycle.y;
	float night = day_cycle.z;
	float cloud = cloud_height(painted);
	float up = smoothstep(-0.14, 0.45, ray.y);
	float horizon = 1.0 - smoothstep(0.01, 0.53, abs(ray.y));
	vec3 sunrise = mix(vec3(0.18, 0.45, 0.83), vec3(0.96, 0.66, 0.41), horizon);
	sunrise = mix(sunrise, painted * vec3(1.0, 0.93, 0.84), cloud);
	vec3 sky_color = mix(painted, sunrise, dawn * 0.72);
	vec3 apricot = mix(vec3(0.24, 0.20, 0.52), vec3(1.0, 0.36, 0.13), horizon);
	vec3 sunset = mix(apricot, painted * vec3(1.00, 0.65, 0.64), cloud);
	sky_color = mix(sky_color, sunset, dusk);
	if (night > 0.001) {
		vec3 indigo = mix(vec3(0.043, 0.082, 0.21), vec3(0.006, 0.013, 0.061), up);
		vec3 moonlit = mix(indigo, painted * vec3(0.12, 0.20, 0.38), cloud);
		float stars = star_field(ray) * (1.0 - cloud) * smoothstep(-0.065, 0.065, ray.y);
		sky_color = mix(sky_color, moonlit + stars * vec3(0.81, 0.92, 1.0), night);
	}
	float alignment = max(0.0, dot(ray, sky_light_dir));
	float disc = smoothstep(0.99973, 0.99987, alignment);
	float haze = pow(alignment, 32.0) * 0.17 + pow(alignment, 460.0) * 0.29;
	vec3 light = mix(vec3(1.0, 0.79, 0.46), vec3(0.66, 0.80, 1.0), night);
	return sky_color + (disc + haze) * light * (1.0 - 0.83 * cloud);
}

void sky() {
	if (AT_CUBEMAP_PASS) {
		COLOR = mix(vec3(0.45, 0.70, 0.93), vec3(0.04, 0.08, 0.19), day_cycle.z);
	} else {
		vec3 panorama = vec3(0.0);
		if (orbit_blend > 0.0) {
			// World-space distant dome parallax + unified slow sky rotation.
			vec3 dir = normalize(EYEDIR + vec3(POSITION.x, POSITION.y * 0.35, POSITION.z) * orbit_parallax);
			float spin = orbit_yaw_offset + mod(TIME * orbit_drift_speed, TAU);
			dir.xz = rot2d(dir.xz, cos(spin), sin(spin));

			float elev = asin(clamp(dir.y, -1.0, 1.0));
			vec3 upper_sky = mix(
				vec3(0.068, 0.385, 0.965),
				vec3(0.036, 0.235, 0.905),
				smoothstep(0.14, 0.85, elev)
			);

			if (elev >= 0.43) {
				// Pure zenith sky above +25 deg (0 taps, avoids atan(0, 0)).
				panorama = upper_sky;
			} else if (dir.y >= -0.61) {
				// 360 deg horizon & mid-downward panorama band (2 taps).
				panorama = sample_panorama_ring(dir, elev, upper_sky);
			} else if (dir.y <= -0.86) {
				// Deep downward cloud sea cap (2 taps, avoids atan(0, 0)).
				panorama = sample_nadir_sea(dir);
			} else {
				// Smooth cloud-aware transition band between -38 deg and -59 deg (4 taps).
				vec3 pano_col = sample_panorama_ring(dir, elev, upper_sky);
				vec3 nadir_col = sample_nadir_sea(dir);
				float n_t = smoothstep(0.61, 0.86, -dir.y);
				float n_win = 4.0 * n_t * (1.0 - n_t);
				float n_w = clamp(n_t + (cloud_height(nadir_col) - cloud_height(pano_col)) * 0.16 * n_win, 0.0, 1.0);
				panorama = mix(pano_col, nadir_col, n_w);
			}
		}
		if (orbit_blend < 1.0) {
			// Preserve the original framing at the end of the overview transition.
			vec2 shift = POSITION.xz * vec2(0.0022, 0.0026);
			shift.x -= 0.026 * sin(TIME * 0.023);
			vec2 uv = (SCREEN_UV - 0.5) * vec2(0.79, 0.80) + vec2(0.505, 0.46) + shift;
			panorama = mix(texture(sky_painting, uv).rgb, panorama, orbit_blend);
		}
		if (sky_light_dir.y > 0.0) {
			panorama = outdoor_sky(panorama, EYEDIR);
		}
		COLOR = panorama;
	}
}

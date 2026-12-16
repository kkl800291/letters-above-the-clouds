shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

// Ghibli cel-shading parameters (compatible with ModelStyleHelper / ghibli_toon.gdshader)
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, hint_default_white;
uniform vec4 shadow_tint : source_color = vec4(0.50, 0.72, 0.88, 1.0);
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.44;
uniform float shade_threshold = 0.05;
uniform float shade_softness = 0.16;
uniform float rim_amount = 0.28;
uniform float self_shadow_soften : hint_range(0.0, 1.0) = 0.38;

// Measured local axes of assets/models/animals/seagull.glb:
//   wingtip-to-wingtip XZ dir = (0.6082, 0.7938) (52.54 deg, maps to +X after rot_y = +52.6 deg)
//   tail-to-beak XZ dir       = (0.7938, -0.6082) (maps to -Z after rot_y = +52.6 deg)
//   body spine midline w_center = -0.045, shoulder_y = 0.39, half_span = 0.455
uniform vec2 wing_axis = vec2(0.6082, 0.7938);
uniform vec2 fwd_axis = vec2(0.7938, -0.6082);
uniform float body_w_center = -0.045;
uniform float shoulder_y = 0.39;
uniform float half_span = 0.455;

// Per-instance dynamic flight parameters driven by SkyBirds & Archipelago
uniform float flap_phase = 0.0;
uniform float flap_amp : hint_range(0.0, 1.5) = 0.0;
// wing_dihedral: 0.0 = natural gentle soaring dihedral (~+9 deg),
//                +0.35 = thermal V-wing, -0.35 = sleek swoop/dive
uniform float wing_dihedral : hint_range(-1.2, 1.2) = 0.0;
// wing_sweep: backward wing sweep during fast dives & skims
uniform float wing_sweep : hint_range(-0.4, 0.8) = 0.0;
// wing_fold: 0.0 = spread in flight, 1.0 = neatly folded against flanks when perched
uniform float wing_fold : hint_range(0.0, 1.0) = 0.0;
// body_bob: vertical torso heave coupled with wingbeat downstrokes
uniform float body_bob = 0.0;

void vertex() {
	vec3 p = VERTEX;
	vec3 n = NORMAL;

	vec2 w_dir = normalize(wing_axis);
	vec2 f_dir = normalize(fwd_axis);

	// Decompose local XZ into wing-span coordinate (w) and tail-to-beak coordinate (f)
	float w = dot(p.xz, w_dir) - body_w_center;
	float f = dot(p.xz, f_dir);
	float side = (w >= 0.0) ? 1.0 : -1.0;
	float d_span = abs(w);

	// Isolate wings cleanly from torso, head/beak (f > 0.25), and tail/feet (y < 0.285)
	float wing_lat = smoothstep(0.055, 0.145, d_span);
	float wing_vert = smoothstep(0.285, 0.395, p.y);
	float wing_fwd = 1.0 - smoothstep(0.255, 0.345, f);
	float wing_mask = wing_lat * wing_vert * wing_fwd;

	if (wing_mask > 0.0005) {
		float span_len = max(half_span - 0.055, 0.1);
		float u = clamp((d_span - 0.055) / span_len, 0.0, 1.0);

		// Sculpted seagull.glb rest pose is a steep ~+47 deg V-upstroke;
		// level it down by -0.66 rad (~-38 deg) so wing_dihedral = 0 gives a natural soaring glide.
		float base_angle = -0.66 + wing_dihedral * 0.52;

		// Realistic avian wingbeat: outer primaries lag behind shoulder/elbow with asymmetric downstroke
		float phase_lag = u * 1.15;
		float raw_stroke = sin(flap_phase - phase_lag);
		float shaped_stroke = raw_stroke - 0.14 * sin(2.0 * (flap_phase - phase_lag));
		float flex_curve = mix(0.66, 1.18, smoothstep(0.0, 1.0, u));
		float flap_angle = shaped_stroke * flap_amp * 0.62 * flex_curve;

		// Blend flight angle toward tucked folded angle when perched
		float fold_t = smoothstep(0.0, 1.0, wing_fold);
		float flight_angle = base_angle + flap_angle;
		float theta = mix(flight_angle, -1.12, fold_t) * wing_mask;

		// True 2D arc rotation around shoulder hinge (r0 = 0.062, shoulder_y) in (radial, Y) plane
		float r0 = 0.062;
		float rx = max(d_span - r0, 0.0);
		float ry = p.y - shoulder_y;

		float c = cos(theta);
		float s = sin(theta);
		float rx_rot = rx * c - ry * s;
		float ry_rot = rx * s + ry * c;

		// When perched (fold_t -> 1), tuck span snugly against body flanks and lower gently over tail
		float tuck_radial = mix(1.0, mix(0.55, 0.22, u), fold_t * wing_mask);
		float tuck_y = mix(1.0, 0.66, fold_t * wing_mask);
		float new_d_span = r0 + rx_rot * tuck_radial;
		float new_y = shoulder_y + ry_rot * tuck_y - 0.035 * u * fold_t * wing_mask;

		// Subtle aero feather rowing during beats + backward sweep during dives & perched tuck
		float row_fwd = cos(flap_phase - phase_lag) * flap_amp * 0.042 * u * (1.0 - fold_t);
		float dive_back = -wing_sweep * 0.17 * u * (1.0 - fold_t);
		float fold_back = -0.21 * u * fold_t;
		float delta_f = (row_fwd + dive_back + fold_back) * wing_mask;

		float new_w = side * new_d_span;
		float delta_w = (new_w - w) * wing_mask;

		p.xz += w_dir * delta_w + f_dir * delta_f;
		p.y = mix(p.y, new_y, wing_mask);

		// Rotate vertex normal in the same (side * wing_axis, UP) plane so cel-shading tracks wingbeats
		float nw = dot(n.xz, w_dir) * side;
		float nf = dot(n.xz, f_dir);
		float ny = n.y;
		float nw_rot = nw * c - ny * s;
		float ny_rot = nw * s + ny * c;
		n.xz = w_dir * (nw_rot * side) + f_dir * nf;
		n.y = ny_rot;
		n = normalize(n);
	}

	// Coupled vertical body heave during wingbeats (opposite to wing downstroke)
	p.y += body_bob;

	VERTEX = p;
	NORMAL = n;
}

void fragment() {
	vec3 texel = texture(albedo_tex, UV).rgb;
	ALBEDO = albedo_color.rgb * texel;
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		float wrap = clamp(dot(NORMAL, LIGHT) * 0.65 + 0.35, 0.0, 1.0);
		DIFFUSE_LIGHT += (LIGHT_COLOR / PI) * ATTENUATION * wrap;
	} else {
		float atten = mix(ATTENUATION, 1.0, self_shadow_soften);
		float facing = dot(NORMAL, LIGHT);
		float light_band = smoothstep(shade_threshold - shade_softness, shade_threshold + shade_softness, facing + 0.06);
		float bright = clamp((light_band * 0.70 + 0.30 * max(facing, 0.0)) * atten, 0.0, 1.0);
		vec3 bounce = mix(vec3(0.84, 0.90, 1.0), shadow_tint.rgb, shadow_strength) * vec3(0.84, 0.90, 0.99);
		vec3 sunlight = (LIGHT_COLOR / PI) * vec3(1.08, 1.05, 1.00);
		float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.2);
		DIFFUSE_LIGHT += mix(bounce * (LIGHT_COLOR / PI), sunlight, bright);
		SPECULAR_LIGHT += vec3(1.0, 0.95, 0.78) * rim * rim_amount * bright * 0.48 * (LIGHT_COLOR / PI);
	}
}

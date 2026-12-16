shader_type spatial;
render_mode cull_disabled, blend_mix;

uniform vec4 cloth_color : source_color = vec4(0.98, 0.95, 0.89, 0.72);
uniform vec3 backlight_tint : source_color = vec3(1.0, 0.94, 0.80);
uniform vec3 shadow_tint : source_color = vec3(0.76, 0.80, 0.90);
uniform float breeze_strength : hint_range(0.0, 1.5) = 1.0;
uniform float breeze_speed = 1.25;
uniform float phase_offset = 0.0;
uniform float side_sign = -1.0; // -1 left curtain, +1 right curtain

varying vec2 v_uv;
varying vec4 v_col;
varying float v_billow;

void vertex() {
	v_uv = UV;
	v_col = COLOR;

	// Pin both top rod rings (v -> 0) and the brass tieback waist (v ~ 0.64) so cloth never clips hardware.
	float top_pin = smoothstep(0.03, 0.24, UV.y);
	float waist_dist = (UV.y - 0.64) / 0.135;
	float waist_pin = 1.0 - exp(-waist_dist * waist_dist);
	float upper_bell = smoothstep(0.08, 0.36, UV.y) * (1.0 - smoothstep(0.42, 0.62, UV.y));
	float lower_hem = smoothstep(0.68, 0.96, UV.y);
	float flex = top_pin * waist_pin * (0.45 * upper_bell + 1.0 * lower_hem);

	float t = TIME * breeze_speed + phase_offset;
	float wave1 = sin(t * 1.15 - UV.y * 4.2 + UV.x * 3.1);
	float wave2 = sin(t * 2.05 - UV.y * 7.5 - UV.x * 4.8) * 0.35;
	float gust = 0.55 + 0.45 * sin(t * 0.62 + 0.8);

	// Strictly billow INWARD (+Z toward the room) so curtain never clips the wall, pillar, or sill behind it.
	float billow = clamp(0.42 + 0.44 * wave1 + 0.18 * wave2, 0.0, 1.15) * gust;
	float dz = billow * 0.068 * flex * breeze_strength;
	float dx = (wave1 * 0.016 + wave2 * 0.008) * flex * breeze_strength - side_sign * dz * 0.18;

	VERTEX.z += dz;
	VERTEX.x += dx;
	v_billow = billow * flex;
}

void fragment() {
	// Subtle hand-woven linen cross-thread texture.
	float warp = sin(v_uv.x * 190.0) * 0.5 + 0.5;
	float weft = sin(v_uv.y * 260.0) * 0.5 + 0.5;
	float weave = mix(0.955, 1.035, (warp + weft) * 0.5);

	// Soft pleat luminance from vertex shading + sunlit translucency.
	float pleat = clamp(v_col.r, 0.72, 1.0);
	vec3 col = mix(cloth_color.rgb * shadow_tint, cloth_color.rgb * weave, smoothstep(0.76, 1.0, pleat));

	// Warm morning sun glowing through the sheer fabric near the window opening.
	float inner_edge = (side_sign < 0.0) ? smoothstep(0.15, 0.95, v_uv.x) : smoothstep(0.85, 0.05, v_uv.x);
	float glow_band = inner_edge * (0.55 + 0.45 * (1.0 - abs(v_uv.y - 0.48) * 1.4));
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.8);

	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.05;
	EMISSION = backlight_tint * (0.20 + 0.24 * glow_band + 0.14 * rim + 0.08 * v_billow);
	// Slightly denser at folded peaks, airier along translucent inner edge.
	ALPHA = clamp(cloth_color.a * mix(1.08, 0.76, inner_edge * 0.65), 0.35, 0.88);
}

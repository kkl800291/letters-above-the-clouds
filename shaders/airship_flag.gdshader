shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_disabled;

uniform vec4 flag_color : source_color = vec4(0.88, 0.28, 0.24, 1.0);
uniform vec4 stripe_color : source_color = vec4(0.98, 0.94, 0.82, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.36, 0.44, 1.0);
uniform float wind_speed : hint_range(0.5, 16.0) = 4.2;
uniform float wave_amp : hint_range(0.02, 0.45) = 0.14;
uniform float steer_bend : hint_range(-0.6, 0.6) = 0.0;

void vertex() {
	// UV.x = 0 at mast edge (pinned), UV.x = 1 at fluttering pennant tail
	float pin = clamp(UV.x, 0.0, 1.0);
	float phase = TIME * wind_speed - pin * 7.5;
	float sway = (sin(phase) * 0.72 + sin(phase * 1.9 + UV.y * 2.2) * 0.28) * wave_amp * pin * pin;
	VERTEX.x += sway + steer_bend * pin * pin * 0.45;
	VERTEX.y += cos(phase * 0.85) * wave_amp * 0.22 * pin;
}

void fragment() {
	// Crisp postal crimson pennant with a cream-gold horizontal stripe & envelope chevron
	float band = step(0.40, UV.y) * step(UV.y, 0.60);
	vec3 col = mix(flag_color.rgb, stripe_color.rgb, band * 0.92);
	ALBEDO = col;
	ROUGHNESS = 0.82;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(-0.15, 0.22, ndl);
	vec3 tone = mix(shadow_tint.rgb, vec3(1.0), lit);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * tone * 0.92;
}

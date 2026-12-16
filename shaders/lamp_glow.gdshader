shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

// Feather-soft radial Gaussian lamp bloom billboard (zero hard circular boundary).
uniform vec3 glow_color : source_color = vec3(1.0, 0.72, 0.30);
uniform vec3 core_color : source_color = vec3(1.0, 0.96, 0.80);
uniform float intensity : hint_range(0.0, 2.0) = 0.0;

void vertex() {
	vec3 center = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	float sc = length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * vec4(center + VERTEX * sc, 1.0);
}

void fragment() {
	if (intensity < 0.004) {
		discard;
	}
	float r = length(UV - 0.5) * 2.0;
	if (r >= 1.0) {
		discard;
	}
	float core = exp(-r * r * 42.0);
	float inner = exp(-r * r * 11.5);
	float mist = pow(max(0.0, 1.0 - r), 3.6);
	float a = clamp((core * 0.65 + inner * 0.28 + mist * 0.18) * intensity, 0.0, 1.0);
	if (a < 0.005) {
		discard;
	}
	ALBEDO = mix(glow_color, core_color, clamp(core * 1.35, 0.0, 1.0));
	ALPHA = a;
}

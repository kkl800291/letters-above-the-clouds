shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

void vertex() {
	// Each insect keeps its world-space size and tests against opaque scenery.
	vec3 center = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	POSITION = PROJECTION_MATRIX * vec4(center + VERTEX * length(MODEL_MATRIX[0].xyz), 1.0);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float core = 1.0 - smoothstep(0.06, 0.22, r);
	float halo = pow(max(0.0, 1.0 - r), 2.5);
	ALBEDO = mix(vec3(0.53, 0.96, 0.15), vec3(1.0, 0.97, 0.55), core);
	ALPHA = min(1.0, core + halo * 0.74);
}

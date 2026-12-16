shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;

// Painterly Ghibli cloud wake puff shader driven per-instance via INSTANCE_CUSTOM:
//   x = alpha [0..1], y = soft cool-warm variation [0..1]
uniform vec3 sun_tint : source_color = vec3(1.0, 0.99, 0.96);
uniform vec3 shadow_tint : source_color = vec3(0.76, 0.87, 0.96);
uniform vec3 light_dir = vec3(0.45, 0.78, 0.42);

varying float v_alpha;
varying float v_seed;
varying vec3 v_world_n;

void vertex() {
	v_alpha = INSTANCE_CUSTOM.x;
	v_seed = INSTANCE_CUSTOM.y;
	v_world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (v_alpha < 0.01) {
		discard;
	}
	float ndl = dot(normalize(v_world_n), normalize(light_dir)) * 0.5 + 0.5;
	float soft_shade = smoothstep(0.22, 0.82, ndl);
	// Soft billowing edge feather via fresnel so puffs blend into clouds without hard sphere edges
	float fres = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float edge_soft = smoothstep(0.08, 0.68, fres);
	vec3 col = mix(shadow_tint, sun_tint, clamp(soft_shade + (v_seed - 0.5) * 0.14, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = v_alpha * edge_soft;
}

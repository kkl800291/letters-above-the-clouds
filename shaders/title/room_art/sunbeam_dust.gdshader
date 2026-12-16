shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.93, 0.76, 0.14);
uniform bool is_dust_mote = false;
uniform float drift_speed = 0.28;

varying float v_phase;

void vertex() {
	if (is_dust_mote) {
		// Use instance origin as deterministic phase and softly drift inside the sunbeam.
		vec3 origin = MODEL_MATRIX[3].xyz;
		float phase = dot(origin, vec3(11.3, 17.7, 7.9));
		v_phase = phase;
		vec3 sway = vec3(
			sin(TIME * drift_speed + phase) * 0.055,
			sin(TIME * drift_speed * 0.72 + phase * 1.37) * 0.075,
			cos(TIME * drift_speed * 0.85 + phase * 0.63) * 0.045
		);
		// Camera-facing billboard quad around shifted world origin.
		vec3 world_center = origin + sway;
		vec4 view_center = VIEW_MATRIX * vec4(world_center, 1.0);
		float s = length(MODEL_MATRIX[0].xyz);
		view_center.xy += VERTEX.xy * s;
		POSITION = PROJECTION_MATRIX * view_center;
	} else {
		v_phase = 0.0;
	}
}

void fragment() {
	if (is_dust_mote) {
		float d = length(UV * 2.0 - 1.0);
		float glow = 1.0 - smoothstep(0.05, 1.0, d);
		glow *= glow;
		float twinkle = 0.58 + 0.42 * sin(TIME * 1.15 + v_phase * 2.1);
		float a = glow * twinkle * tint.a;
		ALBEDO = tint.rgb;
		ALPHA = a;
	} else {
		// Soft diagonal sunbeam sheet: fade all 4 edges + subtle animated dust streaks.
		float horiz = smoothstep(0.0, 0.28, UV.x) * (1.0 - smoothstep(0.72, 1.0, UV.x));
		float vert = smoothstep(0.0, 0.16, UV.y) * (1.0 - smoothstep(0.12, 1.0, UV.y));
		float streak = 0.82 + 0.18 * sin(UV.x * 18.0 + TIME * 0.18);
		float fresnel = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.65);
		float a = horiz * vert * streak * fresnel * tint.a;
		ALBEDO = tint.rgb;
		ALPHA = a;
	}
}

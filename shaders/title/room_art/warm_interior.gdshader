shader_type spatial;
render_mode cull_back;

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform float use_vertex_color : hint_range(0.0, 1.0) = 1.0;

// Procedural hand-painted surface character (fine organic woodgrain or warm plaster brushwork).
uniform float wood_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 wood_dark_tint : source_color = vec3(0.76, 0.62, 0.49);
uniform float grain_scale = 7.0;
uniform int grain_axis = 0; // 0 = X, 1 = Y, 2 = Z
uniform float plaster_strength : hint_range(0.0, 1.0) = 0.0;

// Stylized anime interior shading controls.
uniform float shade_threshold : hint_range(-0.5, 0.5) = 0.04;
uniform float shade_softness : hint_range(0.02, 0.6) = 0.24;
uniform float rim_amount : hint_range(0.0, 1.0) = 0.18;
uniform float sheen_strength : hint_range(0.0, 0.6) = 0.06;
uniform float sheen_power : hint_range(4.0, 64.0) = 22.0;
uniform float ao_light_affect : hint_range(0.0, 1.0) = 0.32;
uniform vec3 emission_color : source_color = vec3(1.0, 0.88, 0.66);
// Soft reflected daylight. Only the selected interior materials receive it.
uniform float front_bounce = 0.0;
uniform float wall_bounce = 0.0;
uniform float emission_energy : hint_range(0.0, 4.0) = 0.0;

varying vec3 v_world_pos;
varying vec4 v_col;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_col = COLOR;
}

void fragment() {
	vec3 base = albedo_color.rgb * texture(albedo_tex, UV).rgb;
	base *= mix(vec3(1.0), v_col.rgb, use_vertex_color);

	if (wood_strength > 0.001) {
		// Organic elongated wood fibers without uniform zebra striping.
		vec2 wp;
		if (grain_axis == 0) {
			wp = vec2(v_world_pos.x, v_world_pos.y * 0.78 + v_world_pos.z);
		} else if (grain_axis == 1) {
			wp = vec2(v_world_pos.y, v_world_pos.x + v_world_pos.z * 0.78);
		} else {
			wp = vec2(v_world_pos.z, v_world_pos.x + v_world_pos.y * 0.78);
		}
		float warp = value_noise(wp * vec2(grain_scale * 0.16, grain_scale * 0.75)) * 1.45;
		float broad = value_noise(vec2(wp.x * grain_scale * 0.18 + warp * 0.35, wp.y * grain_scale * 1.15 + warp));
		float fine = value_noise(vec2(wp.x * grain_scale * 0.36, wp.y * grain_scale * 3.8 + warp * 1.7));
		float pores = value_noise(vec2(wp.x * grain_scale * 0.85, wp.y * grain_scale * 9.5 + fine * 0.8));
		float ring_hint = smoothstep(0.22, 0.82, sin((wp.y * grain_scale * 1.35 + warp * 2.4) * 3.14159) * 0.5 + 0.5);
		float fiber = broad * 0.44 + fine * 0.32 + pores * 0.14 + ring_hint * 0.10;
		vec3 grained = mix(base * wood_dark_tint, base * vec3(1.04, 1.03, 1.00), fiber);
		base = mix(base, grained, wood_strength);
	}

	if (plaster_strength > 0.001) {
		// Soft hand-troweled lime plaster with gentle warm/cool watercolor variation.
		vec2 pp = (v_world_pos.xy + vec2(v_world_pos.z * 0.73, -v_world_pos.z * 0.41)) * 1.65;
		float broad = value_noise(pp);
		float stroke = value_noise(pp * vec2(2.8, 1.9) + vec2(broad * 1.1, -broad * 0.7));
		float fine = value_noise(pp * 6.5 + vec2(2.3, 4.1));
		float mottling = (broad * 0.52 + stroke * 0.34 + fine * 0.14) - 0.5;
		vec3 warm_wash = mix(vec3(0.96, 0.96, 0.99), vec3(1.04, 1.01, 0.96), broad);
		base *= mix(vec3(1.0), warm_wash * (1.0 + mottling * 0.18), plaster_strength);
	}

	ALBEDO = base;
	AO = clamp(mix(1.0, v_col.a, use_vertex_color), 0.28, 1.0);
	AO_LIGHT_AFFECT = ao_light_affect;
	EMISSION = emission_color * emission_energy;
	if (wall_bounce > 0.0) {
		float corner = smoothstep(1.45, 3.3, abs(v_world_pos.x)) * smoothstep(1.65, 2.72, -v_world_pos.z);
		float wash = smoothstep(0.15, 1.8, v_world_pos.y);
		vec3 reflected = mix(vec3(1.0, 0.87, 0.69), vec3(0.59, 0.62, 0.71), corner * 0.74);
		EMISSION += base * reflected * wall_bounce * (0.64 + 0.36 * wash) * AO;
	}
	if (front_bounce > 0.0) {
		vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
		float wrap = smoothstep(-0.6, 0.84, dot(n, vec3(-0.53, 0.44, 0.72)));
		vec3 reflected = mix(vec3(0.29, 0.37, 0.56), vec3(1.08, 0.94, 0.82), wrap);
		EMISSION += base * reflected * front_bounce;
	}
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(shade_threshold - shade_softness, shade_threshold + shade_softness, ndl);
	float diffuse = (band * 0.64 + 0.36 * max(ndl, 0.0)) * ATTENUATION;
	vec3 light_term = LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += light_term * diffuse;

	// Subtle painterly satin sheen & warm morning rim light.
	vec3 h_vec = normalize(LIGHT + VIEW);
	float spec = pow(max(dot(NORMAL, h_vec), 0.0), sheen_power) * sheen_strength * diffuse;
	float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.4) * rim_amount * diffuse;
	SPECULAR_LIGHT += light_term * (spec + rim * 0.45) * vec3(1.03, 0.96, 0.82);
}

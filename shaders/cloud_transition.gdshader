shader_type canvas_item;

// Sky-inspired (光·遇) morning cloud-gate transition shader.
// Smoothly fills with luminous flowing clouds on enter (COLOR.a 0 -> 1),
// breathes continuously at 60fps during async world construction,
// and parts radially like morning wind sweeping clouds apart on reveal (u_reveal 0 -> 1).

uniform float u_time = 0.0;
uniform float u_reveal : hint_range(0.0, 1.0) = 0.0;
uniform float u_load_ratio : hint_range(0.0, 1.0) = 0.0;
uniform vec2 u_aspect = vec2(1.7777, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.54;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += a * noise(p);
		p = rot * p * 2.04 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

float fbm2(vec2 p) {
	float v = 0.58 * noise(p);
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	v += 0.32 * noise(rot * p * 2.04 + vec2(1.7, 9.2));
	return v;
}

void fragment() {
	if (COLOR.a <= 0.001) {
		discard;
	}
	vec2 uv = UV;
	vec2 centered = (uv - vec2(0.5, 0.48)) * u_aspect;
	float dist = length(centered);

	// Two counter-drifting soft cloud layers (5 total octaves: silkier & ~40% lighter on Retina GPUs)
	vec2 drift1 = vec2(u_time * 0.065, -u_time * 0.014);
	vec2 drift2 = vec2(-u_time * 0.038, -u_time * 0.022);
	float c1 = fbm3(uv * vec2(3.6, 2.5) + drift1);
	float c2 = fbm2(uv * vec2(6.0, 4.2) + drift2 + vec2(c1 * 0.42, -c1 * 0.24));
	float clouds = clamp(c1 * 0.64 + c2 * 0.46, 0.0, 1.0);

	// Morning sunlit palette: warm ivory core, soft sky-azure periphery, golden breath
	vec3 sky_pale = vec3(0.84, 0.93, 0.99);
	vec3 cloud_cream = vec3(0.995, 0.978, 0.925);
	vec3 sun_gold = vec3(1.0, 0.935, 0.78);

	float radial_glow = exp(-dist * dist * (2.6 - 0.5 * u_load_ratio));
	float breath = 0.5 + 0.5 * sin(u_time * 2.1);

	vec3 col = mix(sky_pale, cloud_cream, smoothstep(0.24, 0.78, clouds));
	col = mix(col, sun_gold, radial_glow * (0.34 + 0.12 * breath + 0.14 * u_load_ratio));

	// Soft drifting sunlit motes
	vec2 mote_uv = uv * vec2(18.0, 10.0) + vec2(-u_time * 0.32, u_time * 0.55);
	vec2 cell = floor(mote_uv);
	vec2 f = fract(mote_uv) - 0.5;
	float rnd = hash21(cell);
	vec2 offset = vec2(hash21(cell + 13.7) - 0.5, hash21(cell + 29.3) - 0.5) * 0.55;
	float mote = smoothstep(0.11, 0.015, length(f - offset)) * step(0.82, rnd);
	float twinkle = 0.45 + 0.55 * sin(u_time * (2.2 + rnd * 3.0) + rnd * 6.28);
	col += vec3(1.0, 0.97, 0.85) * mote * twinkle * 0.42;

	// Enter alpha comes from ColorRect.color.a (compatible with existing tests).
	float base_alpha = COLOR.a;

	// Cloud parting wipe on reveal: center opens outward with soft billowy cloud rim.
	float alpha = base_alpha;
	if (u_reveal > 0.001) {
		float max_r = length(vec2(0.55, 0.55) * u_aspect) + 0.35;
		float open_radius = u_reveal * max_r;
		float edge_field = dist + (clouds - 0.5) * 0.42;
		float veil = smoothstep(open_radius - 0.24, open_radius + 0.14, edge_field);
		// Warm sunlight rim along the parting cloud border
		float rim = smoothstep(0.28, 0.0, abs(edge_field - open_radius)) * (1.0 - u_reveal);
		col = mix(col, vec3(1.0, 0.96, 0.84), rim * 0.55);
		alpha = min(base_alpha, veil);
		// Guarantee complete clarity at the end of reveal
		alpha *= (1.0 - smoothstep(0.88, 1.0, u_reveal));
	}

	COLOR = vec4(col, clamp(alpha, 0.0, 1.0));
}

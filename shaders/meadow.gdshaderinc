// Shared world-space paint and moving light for the ground and individual blades.
float hash_cell(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float wash(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash_cell(i), hash_cell(i+vec2(1,0)), f.x),
		mix(hash_cell(i+vec2(0,1)), hash_cell(i+vec2(1)), f.x), f.y);
}

float gust(vec2 p, float time) {
	return sin(p.x*0.76 + p.y*0.57 - time*1.57 + 1.25*sin(p.y*0.95 - time*0.6));
}

vec3 meadow_paint(vec2 p, float time) {
	float hills = wash(p*0.32+5.17);
	float cloud = smoothstep(0.38,0.83,wash(p*0.102+vec2(-time*0.031,0.16)));
	float stroke = wash(vec2(p.x*0.95 + p.y*1.1, p.y*4.6+p.x*1.9) + hills*2.2);
	float warm = clamp(0.11 + 0.56*hills + 0.23*stroke + 0.14*gust(p,time),0.0,1.0);
	vec3 grass = mix(vec3(0.168,0.54,0.076),vec3(0.533,0.792,0.139),warm);
	return mix(grass,vec3(0.097,0.414,0.145),cloud*0.46);
}

vec3 meadow_light(float shadow) {
	return mix(vec3(0.22,0.58,0.96), vec3(1.0,1.0,1.0), smoothstep(0.04,0.97,shadow));
}

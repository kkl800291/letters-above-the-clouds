shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "meadow.gdshaderinc"

varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	// UV.y measures distance downstream, continuing over the lip of the falls.
	float t = TIME;
	float fall = smoothstep(20.30,21.72,UV.y);
	float u = UV.x;
	float v = UV.y - t*(0.70+0.18*sin(u*3.14159));
	float vein = wash(vec2(u*13.0,v*0.82));
	float eddy = wash(vec2(u*7.0 + 0.47*vein,v*3.6));
	float edge = abs(u-0.5)*2.0 + (eddy-0.5)*0.09;
	vec3 deep = vec3(0.026,0.392,0.470);
	vec3 pool = mix(deep, vec3(0.058,0.618,0.689), 0.18+0.62*vein+0.18*eddy);
	pool = mix(pool,vec3(0.27,0.768,0.640),smoothstep(0.33,0.95,edge));
	// Soft reflections broken into short, hand-drawn ripples.
	vec2 shimmer = vec2(world.x*2.1 + 0.6*eddy, world.z*13.0 + 2.6*vein-t*2.4);
	float wave = wash(shimmer);
	float ribbon = abs(sin(world.z*17.0 + 12.0*vein - t*4.3 + eddy*3.1));
	float ripples = smoothstep(0.62,0.84,wave) * (1.0-smoothstep(0.05,0.36,ribbon));
	float sparkle = smoothstep(0.76,0.91,wave) * smoothstep(0.54,0.81,eddy);
	float streaks = wash(vec2(u*27.0,UV.y*0.59 - t*4.8));
	float foam = smoothstep(0.80,0.99,edge + 0.08*vein);
	foam = max(foam, max(ripples, sparkle) * (1.0-fall));
	float lace = smoothstep(0.52,0.78,streaks) + 0.22*vein;
	pool = mix(pool,vec3(0.193,0.71,0.91),fall);
	foam = max(foam,fall*lace);
	foam += 0.35*smoothstep(20.05,20.82,UV.y)*smoothstep(0.62,0.88,eddy);
	ALBEDO = mix(pool,vec3(0.91,1.0,1.0),clamp(foam,0.0,1.0));
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += (LIGHT_COLOR / PI) * ATTENUATION * 0.80;
	} else {
		DIFFUSE_LIGHT += mix(vec3(0.35,0.68,0.86),vec3(1.0),ATTENUATION) * (LIGHT_COLOR / PI);
	}
}

shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, fog_disabled;
#include "meadow.gdshaderinc"
uniform vec3 mist_tint : source_color = vec3(1.0);
uniform float mist_strength = 0.90;
uniform float offset = 0.0;

void fragment() {
	vec2 p = UV*2.0-1.0;
	vec2 q = vec2(p.x*3.7, p.y*1.5) - vec2(TIME*0.051+offset,0.0);
	float clouds = 0.53*wash(q) + 0.28*wash(q*2.15) + 0.13*wash(q*4.8) + 0.06*wash(q*11.5);
	float border = length(p*vec2(1.03,1.20)) + 0.46 - clouds;
	float a = 1.0-smoothstep(0.51,0.91,border);
	float shade = smoothstep(-0.87,0.74,p.y + (0.48-clouds)*0.67);
	ALBEDO = mist_tint * mix(vec3(1.0,0.999,0.98),vec3(0.36,0.66,0.98),shade);
	ALPHA = a * mist_strength * (1.0-smoothstep(0.47,0.98,abs(p.x)));
}

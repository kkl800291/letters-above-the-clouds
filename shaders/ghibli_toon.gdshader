shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, hint_default_white;
uniform vec4 shadow_tint : source_color = vec4(0.44, 0.66, 0.82, 1.0);
uniform float shadow_strength : hint_range(0.0,1.0) = 0.55;
uniform float shade_threshold = 0.08;
uniform float shade_softness = 0.14;
uniform float rim_amount = 0.22;
uniform float self_shadow_soften : hint_range(0.0, 1.0) = 0.0;
uniform float face_fill : hint_range(0.0, 1.0) = 0.0;

// Optional per-instance dye for the red clay tiles on the village house mesh.
uniform vec4 roof_pigment : source_color = vec4(1.0,1.0,1.0,0.0);

uniform float lamp_energy = 0.0;
uniform vec3 porch_lamp = vec3(0.0);
uniform float lamp_radius = 1.32;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 texel = texture(albedo_tex, UV).rgb;
	float red = (texel.r - max(texel.g,texel.b)) / max(texel.r,0.01);
	float tiles = smoothstep(0.58,0.84,red) * roof_pigment.a;
	ALBEDO = albedo_color.rgb * mix(texel,roof_pigment.rgb * (texel.r*1.35+0.07),tiles);
	if (lamp_energy > 0.0) {
		float d = distance(world_position, porch_lamp);
		float glass = (1.0 - smoothstep(0.08, 0.27, d)) * smoothstep(0.2, 0.7, texel.r);
		float spill = 1.0 - smoothstep(0.08, max(lamp_radius, 0.35), d);
		EMISSION = lamp_energy * vec3(1.0, 0.58, 0.18) * (glass * 1.35 + spill * ALBEDO * 0.42);
	}
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		float wrap = clamp(dot(NORMAL, LIGHT) * 0.65 + 0.35, 0.0, 1.0);
		DIFFUSE_LIGHT += (LIGHT_COLOR / PI) * ATTENUATION * wrap;
	} else {
		// Godot multiplies diffuse light by albedo. Keep the texture out of this pass.
		float atten = mix(ATTENUATION, 1.0, self_shadow_soften);
		float facing = dot(NORMAL, LIGHT);
		float wrapped_facing = mix(facing, facing * 0.55 + 0.45, face_fill);
		float light_band = smoothstep(shade_threshold - shade_softness, shade_threshold + shade_softness, wrapped_facing);
		float view_fill = max(dot(NORMAL, VIEW), 0.0) * 0.42 * face_fill;
		float bright = clamp((light_band * 0.68 + 0.32 * max(wrapped_facing, 0.0)) * atten + view_fill, 0.0, 1.0);
		vec3 bounce = mix(vec3(0.82, 0.88, 1.0), shadow_tint.rgb, shadow_strength) * vec3(0.79, 0.86, 0.97);
		vec3 final_bounce = mix(bounce, vec3(0.88, 0.84, 0.89), face_fill * 0.78);
		vec3 sunlight = LIGHT_COLOR / PI * vec3(1.05, 1.03, 1.0);
		float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.5);
		DIFFUSE_LIGHT += mix(final_bounce * (LIGHT_COLOR / PI), sunlight, bright);
		SPECULAR_LIGHT += vec3(1.0, 0.94, 0.72) * rim * rim_amount * bright * 0.44 * (LIGHT_COLOR / PI);
	}
}

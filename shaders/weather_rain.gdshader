shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Fine, natural Miyazaki early-summer drizzle rain streaks (single MultiMesh draw call).
// Camera-aligned around each streak's natural slanted fall vector with soft top/bottom feathering.
uniform float opacity : hint_range(0.0, 1.0) = 0.0;
uniform vec3 box_center = vec3(0.0, 6.0, 0.0);
uniform vec3 box_size = vec3(28.0, 22.0, 28.0);
uniform vec3 rain_tint : source_color = vec3(0.88, 0.95, 1.0);
uniform float wind_x = 1.25;
uniform float wind_z = -0.35;

varying float v_fade;
varying float v_seed;

void vertex() {
	// INSTANCE_CUSTOM: x = phase [0..1], y = speed_mul [0.85..1.20], z = length [0.70..1.15], w = width [0.008..0.014]
	vec4 custom = INSTANCE_CUSTOM;
	float phase = custom.x;
	float speed_mul = max(custom.y, 0.5);
	float streak_len = max(custom.z, 0.40);
	float streak_w = max(custom.w, 0.006);

	float fall_speed = 17.5 * speed_mul;
	float t = TIME + phase * 23.0;

	vec3 base_pos = MODEL_MATRIX[3].xyz;
	vec3 box_min = box_center - box_size * 0.5;
	vec3 rel = base_pos - box_min;
	rel.x = mod(rel.x + t * wind_x, box_size.x);
	rel.z = mod(rel.z + t * wind_z, box_size.z);
	rel.y = mod(rel.y - t * fall_speed, box_size.y);

	vec3 world_pos = box_min + rel;
	float y_norm = rel.y / max(box_size.y, 0.01);
	// Span deep below downhill terrain (-7.8m) so scene depth buffer naturally terminates streaks
	// right on ground/roofs/water instead of vanishing in midair above slopes!
	float vertical_fade = smoothstep(0.0, 0.08, y_norm) * (1.0 - smoothstep(0.84, 1.0, y_norm));
	// Softly fade ultra-close drops right in front of the camera lens (< 2.0m) so they never flash giant lines
	float cam_dist = distance(CAMERA_POSITION_WORLD, world_pos);
	float near_fade = smoothstep(1.8, 3.6, cam_dist);
	float far_fade = 1.0 - smoothstep(14.5, 22.5, cam_dist);
	v_fade = vertical_fade * near_fade * far_fade;
	v_seed = phase;

	vec3 fall_axis = normalize(vec3(wind_x, -fall_speed, wind_z));
	vec3 to_cam = CAMERA_POSITION_WORLD - world_pos;
	vec3 side = normalize(cross(fall_axis, to_cam));
	if (length(side) < 0.001) {
		side = vec3(1.0, 0.0, 0.0);
	}

	vec3 offset = side * (VERTEX.x * streak_w) + fall_axis * (VERTEX.y * streak_len);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world_pos + offset, 1.0));
}

void fragment() {
	float dx = abs(UV.x * 2.0 - 1.0);
	float dy = abs(UV.y * 2.0 - 1.0);
	float core_x = 1.0 - smoothstep(0.05, 0.92, dx);
	// Tail tapers softly at top, slightly crisper head at bottom of falling raindrop
	float taper_y = smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y));
	float shimmer = 0.88 + 0.12 * sin(v_seed * 28.0 + TIME * 5.0);
	float a = core_x * taper_y * v_fade * opacity * 0.48 * shimmer;
	if (a < 0.012) {
		discard;
	}
	ALBEDO = rain_tint;
	ALPHA = a;
}

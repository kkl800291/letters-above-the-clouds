// Only the scenery between the lens and the postman yields. Keep the shadow pass intact.
global uniform vec3 postman_focus;
uniform bool reveal_player = false;

bool clears_sightline(vec3 point, vec3 focus, vec2 pixel) {
	if (point.z <= focus.z + 0.12 || focus.z >= 0.0) { return false; }
	float noise = fract(52.982 * fract(dot(pixel, vec2(0.06711, 0.00584))));
	// Leaves very near the lens otherwise fill the entire frame when orbiting.
	float depth = -point.z;
	if (depth < 1.8 + noise * 1.2) { return true; }
	float projected = length(point.xy * (focus.z / point.z) - focus.xy);
	float close = 1.0 - smoothstep(1.5, 6.0, depth);
	float clearance = 1.05 + noise * 0.65 + close * (3.0 + 1.8 * noise);
	return projected < clearance;
}

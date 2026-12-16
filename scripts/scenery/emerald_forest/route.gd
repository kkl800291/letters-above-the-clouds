extends RefCounted
## Shared deterministic coordinates and elevation math for Emerald Forest.
## Valley coordinates (FORK, TURN, START, END, CENTER) are in Windbell Meadow XZ.
## Island features (LANE, JETTY_LANE, TREEHOUSE, etc.) are in Emerald Forest local XZ.

const CENTER := Vector2(43.5, -2.5)
const RADII := Vector2(15.0, 12.8)
const BASE := 2.95

const FORK := Vector2(15.20, 5.55)
const TURN := Vector2(17.15, 5.45)
const START := Vector2(18.15, 5.05)
const END := Vector2(30.40, 1.35)
const ENTRY_Y := 2.46
const HALF_WIDTH := 1.32

const BRIDGE_LANDING := END - CENTER
const GLADE_WEST := Vector2(-8.6, 3.0)
const BROOK_CROSS_Z := 2.2
const STEPS_BOTTOM := Vector2(0.8, 1.4)
const STEPS_TOP := Vector2(3.9, -1.6)
const PORCH_SPOT := Vector2(4.75, -2.55)
const TREEHOUSE := Vector2(7.2, -5.2)
const JETTY_ROOT := Vector2(13.4, 2.0)

const LANE := [
	BRIDGE_LANDING,
	GLADE_WEST,
	Vector2(-5.2, 2.45),
	Vector2(-2.69, BROOK_CROSS_Z),
	STEPS_BOTTOM,
	STEPS_TOP,
	PORCH_SPOT,
]

const JETTY_LANE := [
	STEPS_TOP,
	Vector2(6.9, -0.35),
	Vector2(10.3, 1.25),
	JETTY_ROOT,
]

static func rim(angle: float) -> float:
	return 1.0 + 0.036 * sin(angle * 3.0 - 0.4) + 0.026 * cos(angle * 5.0 + 0.8)

static func norm_distance(v: Vector2) -> float:
	var u := v / RADII
	return u.length() / rim(u.angle())

static func contains(pos: Vector3) -> bool:
	var local := Vector2(pos.x, pos.z) - CENTER
	if pos.y <= BASE - 1.5:
		return false
	if norm_distance(local) <= 1.03:
		return true
	# Include the east forest jetty extension so standing on the pier stays in Emerald Forest.
	return local.x >= 12.4 and local.x <= 18.2 and absf(local.y - JETTY_ROOT.y) <= 1.75

static func brook_center_x(z: float) -> float:
	return -2.2 - 0.52 * sin((z + 1.5) * 0.34) + smoothstep(4.0, 12.0, z) * 0.55

static func brook_half_width(z: float) -> float:
	return 1.05 + 0.45 * smoothstep(-5.5, -8.2, z) + 0.14 * sin(z * 0.65)

static func brook_depth(v: Vector2) -> float:
	if v.y < -9.2 or v.y > 12.8:
		return 0.0
	var d := (v.x - brook_center_x(v.y)) / brook_half_width(v.y)
	var end_fade := smoothstep(-9.2, -8.0, v.y)
	return maxf(0.0, 1.0 - d * d) * 0.54 * end_fade

static func terrace_height(v: Vector2) -> float:
	var tier_coord := (v.x - 1.2) * 0.66 + (-v.y - 0.2) * 0.75
	var terrace := smoothstep(-1.4, 3.4, tier_coord) * 1.42
	var undul := 0.18 * sin(v.x * 0.28 + 0.4) * cos(v.y * 0.31) + 0.10 * sin(v.y * 0.48 - v.x * 0.22)
	var landing_fade := smoothstep(0.8, 4.2, v.distance_to(BRIDGE_LANDING))
	var y := terrace + undul * landing_fade
	# Keep the treehouse porch clearing gently level.
	var porch_weight := 1.0 - smoothstep(1.2, 3.6, v.distance_to(PORCH_SPOT))
	y = lerpf(y, 1.46, porch_weight * 0.75)
	# Level out the east forest jetty abutment.
	var jetty_weight := 1.0 - smoothstep(1.2, 3.6, v.distance_to(JETTY_ROOT))
	y = lerpf(y, 0.62, jetty_weight)
	return y

static func surface(v: Vector2) -> Vector3:
	return Vector3(v.x, terrace_height(v) - brook_depth(v), v.y)

static func path_weight(v: Vector2) -> float:
	var min_d := 20.0
	for i in range(LANE.size() - 1):
		var a: Vector2 = LANE[i]
		var b: Vector2 = LANE[i + 1]
		min_d = minf(min_d, v.distance_to(Geometry2D.get_closest_point_to_segment(v, a, b)))
	for i in range(JETTY_LANE.size() - 1):
		var a: Vector2 = JETTY_LANE[i]
		var b: Vector2 = JETTY_LANE[i + 1]
		min_d = minf(min_d, v.distance_to(Geometry2D.get_closest_point_to_segment(v, a, b)) * 1.12)
	# Small clearing in front of the treehouse table.
	min_d = minf(min_d, maxf(0.0, v.distance_to(PORCH_SPOT) - 1.35))
	min_d += sin(v.x * 1.3 + v.y * 0.9) * 0.055 + cos(v.y * 1.7 - v.x * 0.7) * 0.045
	return 1.0 - smoothstep(0.45, 1.25, min_d)

static func approach(p: Vector2) -> float:
	return minf(
		p.distance_to(Geometry2D.get_closest_point_to_segment(p, FORK, TURN)),
		p.distance_to(Geometry2D.get_closest_point_to_segment(p, TURN, START))
	)

static func bank(p: Vector2, y: float) -> float:
	var axis := (END - START).normalized()
	var d := (p - START).dot(axis)
	var lateral := absf((p - START).cross(axis))
	var weight := smoothstep(-2.0, -0.22, d) * (1.0 - smoothstep(2.6, 4.0, d))
	weight *= 1.0 - smoothstep(HALF_WIDTH, HALF_WIDTH + 0.72, lateral)
	var deck := lerpf(ENTRY_Y, BASE, d / START.distance_to(END))
	return lerpf(y, deck - 0.014 - maxf(d, 0.0) * 0.06, weight)

static func box(body: StaticBody3D, p: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = Transform3D(basis, p)
	body.add_child(col)

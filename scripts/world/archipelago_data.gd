extends RefCounted
class_name ArchipelagoData

## Master spatial layout of the 680m+ Cloud Mail Archipelago.
## Home trio (Windbell Meadow, Farwind Windmill, Emerald Forest) keep their exact original coordinates
## so every existing route, resident schedule, and regression test stays 100% intact.

const OUTER_ISLANDS := [
	{
		"id": &"lighthouse",
		"key": "lighthouse",
		"center": Vector3(-148.0, 12.0, 118.0),
		"radius_x": 34.0,
		"radius_z": 31.0,
		"hill_height": 15.5,
		"dock_local": Vector3(26.5, 1.4, -18.5),
		"dock_yaw_deg": 54.0, # Points outward from island toward Windbell Meadow
		"moored_offset": Vector3(0.0, 3.45, 10.6),
		"color": Color("e2664a"),
		"theme": "lighthouse",
	},
	{
		"id": &"terraces",
		"key": "terraces",
		"center": Vector3(-56.0, 18.0, -182.0),
		"radius_x": 40.0,
		"radius_z": 35.0,
		"hill_height": 14.0,
		"dock_local": Vector3(10.0, 1.2, 31.5),
		"dock_yaw_deg": 18.0,
		"moored_offset": Vector3(0.0, 3.45, 10.6),
		"color": Color("eab34b"),
		"theme": "terraces",
	},
	{
		"id": &"hotspring",
		"key": "hotspring",
		"center": Vector3(168.0, 8.0, 132.0),
		"radius_x": 36.0,
		"radius_z": 33.0,
		"hill_height": 12.5,
		"dock_local": Vector3(-26.5, 1.4, -20.5),
		"dock_yaw_deg": -128.0,
		"moored_offset": Vector3(0.0, 3.45, 10.6),
		"color": Color("4eb8a6"),
		"theme": "hotspring",
	},
	{
		"id": &"observatory",
		"key": "observatory",
		"center": Vector3(196.0, 36.0, -158.0),
		"radius_x": 37.0,
		"radius_z": 35.0,
		"hill_height": 15.0,
		"dock_local": Vector3(-28.0, 1.6, 22.0),
		"dock_yaw_deg": -52.0,
		"moored_offset": Vector3(0.0, 3.45, 10.6),
		"color": Color("7d9ee8"),
		"theme": "observatory",
	},
]

# Decorative floating stone outcrops framing the home trio so the valley feels part of a vast archipelago
# (kept strictly outside all existing island/bridge footprints and tests).
const HOME_OUTCROPS := [
	{"pos": Vector3(-54.0, -4.5, 22.0), "rx": 9.5, "rz": 8.0, "h": 5.0, "trees": 8, "waterfall": false, "landmark": "wind_post"},
	{"pos": Vector3(24.0, -2.0, 44.0), "rx": 11.5, "rz": 9.0, "h": 6.5, "trees": 9, "waterfall": true, "landmark": "cascade_lantern"},
	{"pos": Vector3(-66.0, 7.0, -58.0), "rx": 12.0, "rz": 9.5, "h": 7.5, "trees": 10, "waterfall": false, "landmark": "stone_arch"},
	{"pos": Vector3(88.0, 10.5, -52.0), "rx": 13.5, "rz": 11.0, "h": 8.2, "trees": 11, "waterfall": true, "landmark": "pigeon_perch"},
	{"pos": Vector3(92.0, 0.5, 54.0), "rx": 10.0, "rz": 8.5, "h": 5.5, "trees": 8, "waterfall": false, "landmark": "standing_stones"},
	{"pos": Vector3(-96.0, 6.0, 52.0), "rx": 11.0, "rz": 9.2, "h": 6.8, "trees": 9, "waterfall": false, "landmark": "mariner_cairn"},
]

static func outcrop_rim_factor(angle: float, idx: int) -> float:
	return 1.0 + 0.14 * sin(angle * 3.0 + float(idx)) + 0.08 * cos(angle * 5.0 - float(idx))

static func outcrop_top_y(local_x: float, local_z: float, rx: float, rz: float, h: float, idx: int) -> float:
	var nx := local_x / maxf(rx, 0.001)
	var nz := local_z / maxf(rz, 0.001)
	var ang := atan2(nz, nx)
	var wob := outcrop_rim_factor(ang, idx)
	var r := sqrt(nx * nx + nz * nz) / maxf(wob * 0.92, 0.1)
	var rc := clampf(r, 0.0, 1.0)
	var rim_y := h * 0.18 + sin(ang * 2.0 + float(idx) * 0.5) * 0.36
	var dome := cos(rc * PI * 0.5)
	var hill_undul := (1.0 - rc * rc) * (0.14 * sin(local_x * 0.45 + float(idx)) + 0.10 * cos(local_z * 0.48 - float(idx)))
	return lerpf(rim_y, h * 0.42, dome) + hill_undul

static func _flatten_pad(y: float, lx: float, lz: float, center: Vector2, flat_r: float, blend_r: float, target_y: float) -> float:
	var d := Vector2(lx, lz).distance_to(center)
	if d >= blend_r:
		return y
	var w := 1.0 - smoothstep(flat_r, blend_r, d)
	return lerpf(y, target_y, w)

# Gently graded 3D roadbeds (Vector3 = local_x, ideal_y, local_z) ensuring every scenic trail
# climbs smoothly at <= 28 deg with flat walkable cross-sections and zero vertical dirt cliffs.
const GRADED_TRAILS := {
	"lighthouse": [
		Vector3(26.5, 1.4, -18.5), Vector3(21.2, 3.2, -14.2), Vector3(15.4, 6.2, -9.2),
		Vector3(10.2, 9.2, -3.6), Vector3(5.4, 12.1, 0.8), Vector3(2.0, 14.0, 3.6), Vector3(-3.0, 14.8, 3.5),
	],
	"terraces": [
		Vector3(10.0, 1.2, 31.5), Vector3(10.0, 2.8, 22.0), Vector3(9.2, 4.6, 13.5),
		Vector3(7.0, 5.6, 10.6), Vector3(3.6, 6.8, 8.0), Vector3(1.4, 8.3, 2.8),
		Vector3(-1.8, 9.6, -1.6), Vector3(-4.8, 10.6, -4.6), Vector3(-7.8, 11.2, -6.2),
	],
	"hotspring": [
		Vector3(-26.5, 1.4, -20.5), Vector3(-19.8, 2.4, -14.6), Vector3(-14.2, 3.5, -9.2),
		Vector3(-11.4, 4.6, -3.4), Vector3(-9.6, 5.7, 2.0), Vector3(-7.0, 6.8, 5.2), Vector3(-4.2, 7.4, 7.2),
	],
	"observatory": [
		Vector3(-28.0, 1.6, 22.0), Vector3(-21.8, 3.9, 17.2), Vector3(-15.6, 6.6, 12.2),
		Vector3(-10.4, 9.2, 8.2), Vector3(-6.0, 11.4, 5.0), Vector3(-6.0, 11.4, 0.0),
	],
}

static func _grade_trail(y: float, lx: float, lz: float, trail: Array, half_w: float, blend_w: float) -> float:
	if trail.size() < 2:
		return y
	var p := Vector2(lx, lz)
	var best_d := 999.0
	var best_y := y
	for i in range(trail.size() - 1):
		var a3: Vector3 = trail[i]
		var b3: Vector3 = trail[i + 1]
		var a2 := Vector2(a3.x, a3.z)
		var b2 := Vector2(b3.x, b3.z)
		var ab := b2 - a2
		var denom := ab.length_squared()
		var t := clampf((p - a2).dot(ab) / denom, 0.0, 1.0) if denom > 0.0001 else 0.0
		var closest := a2 + ab * t
		var d := p.distance_to(closest)
		if d < best_d:
			best_d = d
			best_y = lerpf(a3.y, b3.y, t)
	if best_d >= half_w + blend_w:
		return y
	var w := 1.0 - smoothstep(half_w, half_w + blend_w, best_d)
	return lerpf(y, best_y, w)

static func outer_surface_y(spec: Dictionary, local_x: float, local_z: float) -> float:
	var rx: float = spec["radius_x"]
	var rz: float = spec["radius_z"]
	var hill_h: float = spec["hill_height"]
	var theme: String = spec["theme"]
	var nx := local_x / rx
	var nz := local_z / rz
	var ang := atan2(nz, nx)
	var rim := 1.0 + 0.06 * sin(ang * 3.0 + 0.5) + 0.04 * cos(ang * 5.0 - 0.8)
	var r := sqrt(nx * nx + nz * nz) / rim
	var y := 0.0

	if theme == "lighthouse":
		# Dramatic coastal headland rising toward the southwest peak where the lighthouse stands
		var peak := Vector2(-8.0, 7.0)
		var d_peak := Vector2(local_x, local_z).distance_to(peak)
		y = 1.6 + hill_h * exp(-d_peak * d_peak / 420.0)
		y += sin(local_x * 0.14) * 0.55 + cos(local_z * 0.13) * 0.45
		# Dedicated flat coastal terraces for Keeper Cottage, Lighthouse summit, lookout bench & dock cargo pad
		y = _flatten_pad(y, local_x, local_z, Vector2(1.4, 11.2), 4.6, 8.2, 14.55)
		y = _flatten_pad(y, local_x, local_z, peak, 5.4, 9.2, 14.9)
		y = _flatten_pad(y, local_x, local_z, Vector2(11.6, -2.8), 1.6, 3.8, 9.0)
		y = _flatten_pad(y, local_x, local_z, Vector2(20.6, -13.6), 1.9, 4.2, 3.2)
	elif theme == "terraces":
		# 4 sculpted stepped agricultural terraces climbing northwards
		var slope_u := clampf((-local_z + 26.0) / 52.0, 0.0, 1.0)
		var steps := 4.0
		var stepped: float = (floorf(slope_u * steps) + smoothstep(0.18, 0.82, fract_f(slope_u * steps))) / steps
		y = 1.2 + stepped * hill_h + sin(local_x * 0.11 + local_z * 0.08) * 0.38
		# Gentle stream groove down the eastern side
		var canal_d := absf(local_x - (8.0 + sin(local_z * 0.12) * 3.0))
		y -= (1.0 - smoothstep(1.2, 3.6, canal_d)) * 0.42
		# Unified flat upper farmyard terrace covering Barn, StampSign & HarvestWagon
		y = _flatten_pad(y, local_x, local_z, Vector2(-8.0, -6.1), 2.6, 6.2, 11.2)
		y = _flatten_pad(y, local_x, local_z, Vector2(-2.8, -8.6), 2.6, 6.2, 11.2)
		y = _flatten_pad(y, local_x, local_z, Vector2(-9.5, -10.5), 5.2, 10.2, 11.4)
	elif theme == "hotspring":
		# Terraced volcanic hot-spring amphitheater with 3 sunken turquoise pools
		var bowl_r := Vector2(local_x - 3.0, local_z - 2.0).length()
		var back_ridge := smoothstep(-10.0, 22.0, local_z + local_x * 0.5) * hill_h * 0.82
		y = 1.6 + back_ridge + sin(local_x * 0.15) * 0.42 + cos(local_z * 0.14) * 0.36
		# Carve 3 stepped thermal pools
		for pool in [Vector3(-4.0, -5.0, 5.2), Vector3(5.5, 1.5, 6.2), Vector3(10.0, 10.0, 5.0)]:
			var pd := Vector2(local_x - pool.x, local_z - pool.y).length()
			var carve := 1.0 - smoothstep(pool.z * 0.62, pool.z, pd)
			y -= carve * 0.85
		y += smoothstep(12.0, 28.0, bowl_r) * 0.65
		# Flat terraced courtyard under Bathhouse, StampSign, OnsenBench (aligned with road!) & dry slate tub decks
		y = _flatten_pad(y, local_x, local_z, Vector2(-4.0, 7.3), 2.4, 5.8, 7.3)
		y = _flatten_pad(y, local_x, local_z, Vector2(-8.0, 11.5), 5.2, 9.8, 7.5)
		y = _flatten_pad(y, local_x, local_z, Vector2(-11.4, 3.0), 1.6, 3.8, 5.3)
		y = _flatten_pad(y, local_x, local_z, Vector2(-10.1, -2.1), 1.3, 2.8, 4.0)
		y = _flatten_pad(y, local_x, local_z, Vector2(-1.6, 2.6), 1.3, 2.8, 5.4)
		y = _flatten_pad(y, local_x, local_z, Vector2(3.6, 13.6), 1.3, 2.8, 10.8)
	else: # observatory
		# Elevated marble acropolis with two concentric stepped rings and a flat star-plaza summit
		var d_center := Vector2(local_x, local_z).length()
		var ring1 := (1.0 - smoothstep(10.5, 18.5, d_center)) * 5.2
		var ring2 := (1.0 - smoothstep(19.0, 28.5, d_center)) * 4.8
		y = 1.5 + ring1 + ring2 + sin(local_x * 0.12) * 0.35 + cos(local_z * 0.12) * 0.35
		# Flat summit plaza for the astrolabe, circular colonnade & all 8 marble balustrade pedestals
		y = _flatten_pad(y, local_x, local_z, Vector2.ZERO, 12.0, 17.5, 11.4)

	# Level landing pad near the island's dock so stepping off the jetty is always gentle
	var dock_p: Vector3 = spec["dock_local"]
	var d_dock := Vector2(local_x - dock_p.x, local_z - dock_p.z).length()
	var dock_w := 1.0 - smoothstep(3.5, 9.5, d_dock)
	y = lerpf(y, dock_p.y, dock_w)

	# Steep dramatic floating-island cliff drop at the rim (keep the dock landing apron intact!)
	if r > 0.88:
		var drop := clampf((r - 0.88) / 0.24, 0.0, 1.0)
		var rim_keep := 1.0 - smoothstep(4.8, 9.2, d_dock)
		y -= drop * drop * 24.0 * (1.0 - rim_keep)

	# Final pass: carve a smooth, guaranteed-walkable (<= 28 deg) graded roadbed along the main trail
	# while keeping every hero building's terrace footprint dead-flat (0.00m corner spread).
	if GRADED_TRAILS.has(theme):
		y = _grade_trail(y, local_x, local_z, GRADED_TRAILS[theme], 1.60, 2.05)
		if theme == "lighthouse":
			y = _flatten_pad(y, local_x, local_z, Vector2(1.4, 11.2), 3.6, 5.0, 14.55)
			y = _flatten_pad(y, local_x, local_z, Vector2(-8.0, 7.0), 4.2, 5.6, 14.9)
		elif theme == "terraces":
			y = _flatten_pad(y, local_x, local_z, Vector2(-9.5, -10.5), 4.2, 5.6, 11.4)
		elif theme == "hotspring":
			y = _flatten_pad(y, local_x, local_z, Vector2(-8.0, 11.5), 3.7, 6.2, 7.5)
	return y

static func fract_f(v: float) -> float:
	return v - floorf(v)

# Handcrafted multi-segment scenic walking trails winding from each outer island's jetty
# up to its hero landmark, keeper plaza, and commemorative stamp signpost.
const ISLAND_PATHS := {
	"lighthouse": [
		[
			Vector2(26.5, -18.5), Vector2(21.2, -14.2), Vector2(15.4, -9.2),
			Vector2(10.2, -3.6), Vector2(5.4, 0.8), Vector2(2.0, 3.6), Vector2(-3.0, 3.5),
		],
		[
			Vector2(2.0, 3.6), Vector2(2.4, 7.2), Vector2(1.8, 9.6),
		],
	],
	"terraces": [
		[
			Vector2(10.0, 31.5), Vector2(10.0, 22.0), Vector2(9.2, 13.5),
			Vector2(7.0, 10.6), Vector2(3.6, 8.0), Vector2(1.4, 2.8),
			Vector2(-1.8, -1.6), Vector2(-4.8, -4.6), Vector2(-7.8, -6.2),
		],
		[
			Vector2(3.6, 8.0), Vector2(5.6, 4.4), Vector2(6.8, 2.2),
		],
	],
	"hotspring": [
		[
			Vector2(-26.5, -20.5), Vector2(-19.8, -14.6), Vector2(-14.2, -9.2),
			Vector2(-11.4, -3.4), Vector2(-9.6, 2.0), Vector2(-7.0, 5.2), Vector2(-4.2, 7.2),
		],
		[
			Vector2(-7.0, 5.2), Vector2(-7.6, 8.2),
		],
	],
	"observatory": [
		[
			Vector2(-28.0, 22.0), Vector2(-21.8, 17.2), Vector2(-15.6, 12.2),
			Vector2(-10.4, 8.2), Vector2(-6.0, 5.0), Vector2(-6.0, 0.0),
		],
	],
}

static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var denom := ab.length_squared()
	if denom < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / denom, 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func outer_path_weight(spec: Dictionary, x: float, z: float) -> float:
	var theme: String = spec["theme"]
	var p := Vector2(x, z)
	var min_d := 99.0
	var dock_p: Vector3 = spec["dock_local"]
	min_d = minf(min_d, p.distance_to(Vector2(dock_p.x, dock_p.z)) * 0.42)
	var chains: Array = ISLAND_PATHS.get(theme, [])
	for chain in chains:
		for i in range(chain.size() - 1):
			min_d = minf(min_d, _dist_to_segment(p, chain[i], chain[i + 1]))
	# Same subtle painterly wobble as Windbell Meadow's _path_weight
	min_d += sin(x * 1.27 + z) * 0.055 + sin(z * 1.8 - x * 0.6) * 0.055
	var inner_r := 0.88 if theme == "observatory" else 0.72
	var outer_r := 2.05 if theme == "observatory" else 1.78
	return 1.0 - smoothstep(inner_r, outer_r, min_d)

static func outer_contains(spec: Dictionary, world_pos: Vector3) -> bool:
	var center: Vector3 = spec["center"]
	var local := world_pos - center
	if local.y < -12.0 or local.y > 45.0:
		return false
	var rx: float = spec["radius_x"] + 9.0
	var rz: float = spec["radius_z"] + 9.0
	return (local.x * local.x) / (rx * rx) + (local.z * local.z) / (rz * rz) <= 1.0

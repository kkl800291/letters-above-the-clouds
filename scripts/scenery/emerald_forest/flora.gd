extends RefCounted
## Towering emerald ancient trees (with dappled shadows & sightline reveal) plus woodland ferns & wildflowers.

const Route := preload("res://scripts/scenery/emerald_forest/route.gd")
const Batch := preload("res://scripts/scenery/paint_batch.gd")
const ViewObstacle := preload("res://scripts/scenery/view_obstacle.gd")

const SUN := Vector3(-0.56, 0.72, 0.41)
const FLOWER_PALETTE := [Color("fffaf0"), Color("9cd8ff"), Color("ffe06b"), Color("f5bfd2")]

var rng := RandomNumberGenerator.new()
var shade := Batch.new()

func build(island: Node3D, timber_mat: Material, canopy_mat: Material, flora_mat: Material, shade_mat: Material) -> Array[ViewObstacle]:
	var obstacles: Array[ViewObstacle] = []
	rng.seed = 62033

	# (local_x, scale, local_z) — carefully kept clear of trails, brook bridge, steps, porch, and jetty.
	var trees := [
		Vector3(-10.4, 1.24, -1.6),
		Vector3(-9.2, 1.12, 7.2),
		Vector3(-6.2, 1.38, -4.8),
		Vector3(-5.8, 1.16, 6.8),
		Vector3(-3.8, 1.32, -9.6),
		Vector3(1.2, 1.42, -8.8),
		Vector3(2.4, 1.20, 6.2),
		Vector3(5.6, 1.18, 7.6),
		Vector3(8.6, 1.28, 5.2),
		Vector3(11.4, 1.22, -3.4),
		Vector3(10.6, 1.14, -7.8),
		Vector3(1.6, 1.08, -4.6),
		Vector3(-10.8, 1.05, -6.4),
	]

	for i in trees.size():
		var spec: Vector3 = trees[i]
		var pos := Route.surface(Vector2(spec.x, spec.z)) - Vector3.UP * 0.10
		var tree := Node3D.new()
		tree.name = "EmeraldTree%d" % i
		island.add_child(tree)
		var wood := Batch.new()
		var canopy := Batch.new()
		_build_ancient_tree(tree, wood, canopy, pos, spec.y, i == 2 or i == 5)
		canopy.finish(tree, "EmeraldCanopy", canopy_mat, false)
		wood.finish(tree, "Branches", timber_mat)
		obstacles.append(ViewObstacle.new(tree, pos + Vector3.UP * 2.15 * spec.y, Vector3(1.15, 2.35, 1.15) * spec.y))

	var shadow := shade.finish(island, "ForestShade", shade_mat)
	if shadow:
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

	_build_ferns_and_flowers(island, flora_mat)
	_build_forest_styled_undergrowth(island, trees)
	return obstacles

func _add_trunk_collider(parent: Node3D, root: Vector3, sc: float) -> void:
	var body := StaticBody3D.new()
	body.name = "TrunkBody"
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.34 * sc
	cs.height = 2.6 * sc
	col.shape = cs
	col.position.y = cs.height * 0.5
	body.add_child(col)
	body.position = root
	parent.add_child(body)

func _build_forest_styled_undergrowth(island: Node3D, trees: Array) -> void:
	var u_rng := RandomNumberGenerator.new()
	u_rng.seed = 62088
	var bushes: Array[Dictionary] = []
	var boulders: Array[Dictionary] = []
	var flowers: Array[Dictionary] = []
	var grass_xforms: Array[Transform3D] = []

	for _i in range(115):
		var v := Vector2(u_rng.randf_range(-13.2, 13.0), u_rng.randf_range(-10.8, 10.6))
		if Route.norm_distance(v) > 0.86 or Route.path_weight(v) > 0.20 or Route.brook_depth(v) > 0.04:
			continue
		if v.distance_to(Route.TREEHOUSE) < 4.2 or v.distance_to(Route.PORCH_SPOT) < 3.0 or v.distance_to(Route.JETTY_ROOT) < 3.0:
			continue
		if v.distance_to(Geometry2D.get_closest_point_to_segment(v, Route.STEPS_BOTTOM, Route.STEPS_TOP)) < 2.2:
			continue
		var near_tree := false
		for tspec in trees:
			if v.distance_to(Vector2(tspec.x, tspec.z)) < 1.65:
				near_tree = true
				break
		if near_tree:
			continue
		var p := Route.surface(v)
		if bushes.size() < 22 and u_rng.randf() < 0.42:
			bushes.append({"pos": p - Vector3.UP * 0.06, "h": u_rng.randf_range(0.60, 1.02), "yaw": u_rng.randf_range(0.0, TAU), "xz_scale": u_rng.randf_range(0.92, 1.14)})
		elif boulders.size() < 16 and u_rng.randf() < 0.38:
			boulders.append({"pos": p - Vector3.UP * 0.10, "h": u_rng.randf_range(0.68, 1.24), "yaw": u_rng.randf_range(0.0, TAU), "xz_scale": u_rng.randf_range(0.95, 1.24)})
		elif flowers.size() < 30:
			flowers.append({"pos": p - Vector3.UP * 0.03, "h": u_rng.randf_range(0.28, 0.48), "yaw": u_rng.randf_range(0.0, TAU), "xz_scale": u_rng.randf_range(0.95, 1.18)})

	for _i in range(3800):
		var v := Vector2(u_rng.randf_range(-13.8, 13.8), u_rng.randf_range(-11.4, 11.2))
		if Route.norm_distance(v) > 0.89 or Route.path_weight(v) > 0.34 or Route.brook_depth(v) > 0.05:
			continue
		if v.distance_to(Route.TREEHOUSE) < 2.4 or v.distance_to(Route.PORCH_SPOT) < 2.2:
			continue
		var p := Route.surface(v)
		var sc := u_rng.randf_range(0.65, 1.28)
		var b := Basis(Vector3.UP, u_rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc))
		grass_xforms.append(Transform3D(b, p - Vector3.UP * 0.03))

	NatureBatchHelper.build_multimesh_batch(island, "ForestStyledBushes", "res://assets/models/nature/flowering_bush.glb", bushes, 0.28, 1, false, false)
	NatureBatchHelper.build_multimesh_batch(island, "ForestStyledBoulders", "res://assets/models/nature/mossy_boulder_cluster.glb", boulders, 0.0, 0, false, false)
	NatureBatchHelper.build_multimesh_batch(island, "ForestStyledWildflowers", "res://assets/models/nature/wildflower_patch.glb", flowers, 0.34, 1, false, false)
	NatureBatchHelper.build_grass_carpet(island, "ForestWindGrass", grass_xforms, Color(0.18, 0.56, 0.30), Color(0.56, 0.86, 0.38))

func _build_ancient_tree(parent: Node3D, wood: Batch, canopy: Batch, root: Vector3, sc: float, hero: bool) -> void:
	# Solid trunk collision so the postman walks around giant trunks naturally.
	var body := StaticBody3D.new()
	body.name = "TrunkBody"
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.34 * sc
	cs.height = 2.6 * sc
	col.shape = cs
	col.position.y = cs.height * 0.5
	body.add_child(col)
	body.position = root
	parent.add_child(body)

	var bark := Color("6c5040").lerp(Color("524455"), rng.randf() * 0.55)
	var moss_bark := bark.lerp(Color("4f7848"), 0.32)
	var lean := Vector3(rng.randf_range(-0.36, 0.36), 0.0, rng.randf_range(-0.28, 0.28))
	var knee := root + (Vector3.UP * 0.95 + lean * 0.22) * sc
	var fork := root + (Vector3.UP * 2.35 + lean) * sc
	var tip := fork + Vector3(rng.randf_range(-0.18, 0.18), 1.65, rng.randf_range(-0.14, 0.14)) * sc

	wood.pole(root, knee, 0.40 * sc, 0.26 * sc, moss_bark, 9)
	wood.pole(knee, fork, 0.27 * sc, 0.20 * sc, bark, 8)
	wood.pole(fork, tip, 0.20 * sc, 0.08 * sc, bark, 7)

	# Sweeping mossy buttress roots anchoring the giant tree to the forest floor.
	for j in range(6):
		var a := float(j) * TAU / 6.0 + rng.randf_range(-0.22, 0.22)
		var dir := Vector3(cos(a), -0.14, sin(a))
		wood.pole(root + dir * 0.78 * sc, knee - dir * 0.03, 0.05 * sc, 0.16 * sc, moss_bark, 5)

	var phase := rng.randf() * TAU
	var warmth := rng.randf_range(0.18, 0.78)
	var boughs := 9 if hero else 7
	for i in range(boughs):
		var angle := phase + float(i) * 2.39996
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var h := 3.15 + 0.16 * float(i) + rng.randf_range(-0.18, 0.22)
		var reach := rng.randf_range(1.65, 2.35) * (1.0 - 0.48 * pow(float(i) / float(boughs), 2.0))
		if hero:
			h += 0.38
			reach *= 1.15
		var end := root + (dir * reach + Vector3.UP * h + lean) * sc
		var start := knee.lerp(fork, 0.62 + float(i) * 0.05) if i < 4 else fork.lerp(tip, float(i - 3) * 0.16)
		var elbow := start.lerp(end, 0.54) + (Vector3.DOWN * 0.12 + dir * 0.16) * sc
		wood.pole(start, elbow, 0.11 * sc, 0.068 * sc, bark, 6)
		wood.pole(elbow, end, 0.070 * sc, 0.026 * sc, bark, 5)
		var r := rng.randf_range(0.95, 1.32) * sc
		_leaf_spray(canopy, end, r, warmth, (h - 3.4) * 0.22, hero)

	_leaf_spray(canopy, tip + Vector3.UP * 0.78 * sc, 1.32 * sc, warmth, 0.30, hero)

func _leaf_spray(canopy: Batch, center: Vector3, radius: float, warmth: float, tier: float, hero: bool) -> void:
	# Deep jade-emerald shadows, vibrant emerald midtones, and warm sunlit chartreuse tips.
	var dark := Color("124e56").lerp(Color("1c6143"), warmth)
	var mid := Color("248263").lerp(Color("4ea945"), warmth)
	var light := Color("88cf57").lerp(Color("d3ea61"), warmth)
	var patches := 72 if hero else 54
	var shapes := Vector3(1.04, rng.randf_range(0.45, 0.60), 0.96)
	var offset := rng.randf_range(-1.0, 1.0)
	for j in range(patches):
		var up := (float(j) + 0.5) * 2.0 / float(patches) - 1.0
		var angle := float(j) * 2.39996 + offset
		var radial := sqrt(maxf(0.0, 1.0 - up * up))
		var n := Vector3(cos(angle) * radial, up, sin(angle) * radial)
		var v := n * shapes * radius * rng.randf_range(0.74, 1.06)
		var p := center + v
		var exposure := clampf(0.36 + n.dot(SUN) * 0.44 + up * 0.24 + tier + rng.randf_range(-0.08, 0.08), 0.0, 1.0)
		var tint := dark.lerp(mid, smoothstep(-0.08, 0.56, exposure)).lerp(light, smoothstep(0.48, 1.02, exposure))
		var scale := radius * rng.randf_range(0.20, 0.33)
		var base := p - n * scale * 0.52
		for k in range(4):
			var a := float(k) * 1.5708 + angle
			var tangent := Vector3(cos(a), sin(a) * 0.62, sin(a) * 0.48)
			var axis := (tangent + n * 0.62 + Vector3.UP * 0.16).normalized()
			var side := Vector3(-sin(a), cos(a) * 0.68, cos(a) * 0.40) * scale * 0.44
			var col := tint.lerp(Color("f9f59d"), maxf(0.0, exposure - 0.72) * rng.randf() * 0.85)
			canopy.leaf(base, base + axis * scale * rng.randf_range(0.86, 1.28), side, col)
			if k == 0:
				var width := side * 1.85
				var start := base - axis * scale * 0.32
				var end := base + axis * scale * 1.10
				shade.quad(start - width, start + width, end + width, end - width, col)

func _build_ferns_and_flowers(island: Node3D, flora_mat: Material) -> void:
	var b := Batch.new()
	# Lush woodland fern rosettes and small flowering clusters across the glades.
	for i in range(1100):
		var v := Vector2(rng.randf_range(-13.8, 13.8), rng.randf_range(-11.6, 11.4))
		if Route.norm_distance(v) > 0.90:
			continue
		if Route.path_weight(v) > 0.38:
			continue
		if Route.brook_depth(v) > 0.06:
			continue
		if v.distance_to(Route.TREEHOUSE) < 2.2 or v.distance_to(Route.PORCH_SPOT) < 2.2:
			continue

		var p := Route.surface(v) - Vector3.UP * 0.03
		if i % 3 == 0:
			# Woodland fern rosette (5 arching fronds)
			var fern_col := Color("2e7e46").lerp(Color("66b850"), rng.randf())
			var frond_len := rng.randf_range(0.32, 0.58)
			var base_a := rng.randf() * TAU
			for f in range(5):
				var a := base_a + float(f) * TAU / 5.0 + rng.randf_range(-0.18, 0.18)
				var dir := Vector3(cos(a), 0.0, sin(a))
				var tip := p + dir * frond_len + Vector3.UP * rng.randf_range(0.18, 0.34)
				var side := Vector3(-dir.z, 0.06, dir.x) * (frond_len * 0.24)
				b.leaf(p + Vector3.UP * 0.04, tip, side, fern_col.lightened(float(f % 2) * 0.06))
		else:
			# Soft tall emerald grass tuft & occasional woodland wildflower
			var h := rng.randf_range(0.18, 0.36)
			var top := p + Vector3(rng.randf_range(-0.07, 0.07), h, rng.randf_range(-0.07, 0.07))
			var stem_col := Color("439448").lerp(Color("87c956"), rng.randf())
			var side := Vector3(0.028, 0.0, 0.022)
			b.triangle(p - side, p + side, top, stem_col)
			b.triangle(p - Vector3(-side.z, 0.0, side.x), p + Vector3(-side.z, 0.0, side.x), top + Vector3(0.05, 0.0, -0.03), stem_col.lightened(0.08))
			if sin(v.x * 1.4 + 0.5) + cos(v.y * 1.6) > 0.72:
				var fcol: Color = FLOWER_PALETTE[posmod(floori(v.x * 0.7) + floori(v.y * 0.6), FLOWER_PALETTE.size())]
				for k in range(5):
					var ray := Vector3.RIGHT.rotated(Vector3.UP, float(k) * TAU / 5.0)
					b.leaf(top, top + ray * 0.088 + Vector3.UP * 0.032, ray.cross(Vector3.UP) * 0.036, fcol)

	b.finish(island, "ForestFlowersAndFerns", flora_mat, false)

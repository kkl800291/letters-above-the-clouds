extends RefCounted
## Monumental Mother Emerald Oak, Ranger's Treehouse lookout cabin, and approachable porch letter table.

const Route := preload("res://scripts/scenery/emerald_forest/route.gd")
const Batch := preload("res://scripts/scenery/paint_batch.gd")
const ViewObstacle := preload("res://scripts/scenery/view_obstacle.gd")

const SUN := Vector3(-0.56, 0.72, 0.41)
const BARK := Color("694937")
const MOSS_BARK := Color("566e46")
const CEDAR := Color("8b5a3c")
const TIMBER := Color("be895a")
const DECK_PLANK := Color("d6a976")
const WALL_CREAM := Color("f7efda")
const ROOF_A := Color("cb6f3a")
const ROOF_B := Color("a8532a")
const DOOR_TEAL := Color("336f67")
const WINDOW_GLOW := Color("f7d47c")
const LANTERN_GLASS := Color("c6f2d0")
const BASKET := Color("c9995b")

var treehouse_spot: InteractableSpot

func build(island: Node3D, timber_mat: Material, canopy_mat: Material, wood_mat: Material) -> Array[ViewObstacle]:
	var obstacles: Array[ViewObstacle] = []
	var root := Node3D.new()
	root.name = "RangerTreehouse"
	var base := Route.surface(Route.TREEHOUSE)
	root.position = base
	# Face the porch & trail opening toward the southwest steps/clearing.
	root.rotation.y = deg_to_rad(-38.0)
	island.add_child(root)

	var rng := RandomNumberGenerator.new()
	rng.seed = 62044
	var canopy := Batch.new()
	var treehouse_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/buildings/ranger_treehouse.glb", 8.25, Color(0.46, 0.70, 0.80))

	if treehouse_glb:
		treehouse_glb.name = "RangerTreehouseModel"
		treehouse_glb.position = Vector3(0.0, -0.22, -0.82)
		treehouse_glb.rotation_degrees.y = -90.0 # Face deck opening & ladder toward +Z clearing
		root.add_child(treehouse_glb)
	else:
		var trunk := Batch.new()
		var cabin := Batch.new()

		# 1. Colossal Mother Oak trunk & sweeping roots
		trunk.pole(Vector3.DOWN * 0.25, Vector3.UP * 1.4, 1.15, 0.88, MOSS_BARK, 12)
		trunk.pole(Vector3.UP * 1.35, Vector3.UP * 4.4, 0.90, 0.70, BARK, 12)
		trunk.pole(Vector3.UP * 4.3, Vector3.UP * 6.5, 0.72, 0.36, BARK, 10)
		for j in range(8):
			var a := float(j) * TAU / 8.0 + 0.15
			var dir := Vector3(cos(a), -0.12, sin(a))
			trunk.pole(dir * 1.75, Vector3.UP * 1.25 - dir * 0.12, 0.14, 0.34, MOSS_BARK, 6)

		# Heavy upper boughs supporting a grand emerald umbrella crown high above the cabin.
		for i in range(9):
			var a := float(i) * 2.39996 + 0.4
			var dir := Vector3(cos(a), 0.0, sin(a))
			var h := 5.75 + 0.24 * float(i)
			var reach := rng.randf_range(2.6, 3.6) * (1.0 - 0.35 * pow(float(i) / 9.0, 2.0))
			var start := Vector3.UP * (4.1 + float(i) * 0.22)
			var end := dir * reach + Vector3.UP * h
			trunk.pole(start, end, 0.22, 0.09, BARK, 6)
			_mother_spray(canopy, end, rng.randf_range(1.45, 1.95), rng)
		_mother_spray(canopy, Vector3.UP * 7.6, 2.25, rng)

		trunk.finish(root, "MotherOakBranches", timber_mat)
		canopy.finish(root, "MotherOakCanopy", canopy_mat, false)

		# 2. Raised Timber Lookout Deck & Cozy Ranger Treehouse Cabin
		var deck_y := 2.45
		for i in range(11):
			var z := -1.35 + float(i) * 0.39
			cabin.box(Vector3(0.0, deck_y, z), Vector3(4.15, 0.14, 0.35), DECK_PLANK if i % 2 == 0 else TIMBER)
		for sx: float in [-1.55, 1.55]:
			for sz: float in [-0.75, 1.85]:
				cabin.pole(Vector3(sx * 0.35, deck_y - 1.65, sz * 0.2), Vector3(sx, deck_y - 0.08, sz), 0.10, 0.11, CEDAR, 6)
		var posts := [
			Vector3(-1.98, deck_y, 2.55), Vector3(-0.78, deck_y, 2.55),
			Vector3(0.78, deck_y, 2.55), Vector3(1.98, deck_y, 2.55),
			Vector3(-1.98, deck_y, -1.25), Vector3(1.98, deck_y, -1.25),
		]
		for p in posts:
			cabin.box(p + Vector3.UP * 0.48, Vector3(0.13, 0.96, 0.13), CEDAR)
		cabin.box(Vector3(-1.38, deck_y + 0.88, 2.55), Vector3(1.25, 0.09, 0.10), TIMBER)
		cabin.box(Vector3(1.38, deck_y + 0.88, 2.55), Vector3(1.25, 0.09, 0.10), TIMBER)
		cabin.box(Vector3(-1.98, deck_y + 0.88, 0.65), Vector3(0.10, 0.09, 3.85), TIMBER)
		cabin.box(Vector3(1.98, deck_y + 0.88, 0.65), Vector3(0.10, 0.09, 3.85), TIMBER)

		var hut_z := 0.45
		cabin.box(Vector3(0.0, deck_y + 1.02, hut_z), Vector3(2.85, 1.92, 2.30), WALL_CREAM)
		for sx: float in [-1.42, 1.42]:
			for sz: float in [-1.14, 1.14]:
				cabin.box(Vector3(sx, deck_y + 1.02, hut_z + sz), Vector3(0.14, 1.96, 0.14), CEDAR)
		cabin.box(Vector3(-0.58, deck_y + 0.72, hut_z + 1.18), Vector3(0.70, 1.32, 0.10), DOOR_TEAL)
		cabin.box(Vector3(0.62, deck_y + 1.08, hut_z + 1.18), Vector3(0.68, 0.58, 0.10), WINDOW_GLOW)
		cabin.box(Vector3(0.62, deck_y + 1.08, hut_z + 1.24), Vector3(0.74, 0.06, 0.05), CEDAR)
		cabin.box(Vector3(0.62, deck_y + 1.08, hut_z + 1.24), Vector3(0.06, 0.64, 0.05), CEDAR)
		var ridge_y := deck_y + 2.74
		var eave_y := deck_y + 1.88
		var left_slope := Vector3(-1.82, eave_y, hut_z)
		var right_slope := Vector3(1.82, eave_y, hut_z)
		var ridge := Vector3(0.0, ridge_y, hut_z)
		for side_dir: float in [-1.0, 1.0]:
			var eave := left_slope if side_dir < 0.0 else right_slope
			var mid := ridge.lerp(eave, 0.5)
			var seg := eave - ridge
			var rot := Basis(Vector3.BACK, atan2(seg.y, seg.x))
			cabin.box(mid, Vector3(seg.length() + 0.20, 0.16, 2.86), ROOF_A if side_dir < 0.0 else ROOF_B, rot)
		cabin.box(ridge + Vector3.UP * 0.05, Vector3(0.18, 0.18, 2.94), CEDAR)
		for gz: float in [-1.14, 1.14]:
			cabin.triangle(Vector3(-1.42, deck_y + 1.96, hut_z + gz), Vector3(1.42, deck_y + 1.96, hut_z + gz), Vector3(0.0, ridge_y - 0.05, hut_z + gz), WALL_CREAM)

		var ladder_top := Vector3(0.0, deck_y + 0.08, 2.58)
		var ladder_bot := Vector3(0.0, 0.02, 3.25)
		for lx: float in [-0.28, 0.28]:
			cabin.pole(ladder_bot + Vector3(lx, 0.0, 0.0), ladder_top + Vector3(lx, 0.0, 0.0), 0.046, 0.046, CEDAR, 6)
		for r in range(1, 8):
			var t := float(r) / 8.0
			var rp := ladder_bot.lerp(ladder_top, t)
			cabin.pole(rp - Vector3(0.28, 0.0, 0.0), rp + Vector3(0.28, 0.0, 0.0), 0.032, 0.032, DECK_PLANK, 5)

		var hang := Vector3(1.58, eave_y - 0.02, hut_z + 1.32)
		cabin.pole(hang, hang - Vector3.UP * 0.34, 0.014, 0.014, Color("49392f"), 5)
		cabin.box(hang - Vector3.UP * 0.48, Vector3(0.20, 0.26, 0.20), LANTERN_GLASS)
		cabin.box(hang - Vector3.UP * 0.33, Vector3(0.26, 0.06, 0.26), Color("366a55"))
		cabin.finish(root, "TreehouseTimber", wood_mat)

	# Solid Mother Oak trunk collider
	var tree_body := StaticBody3D.new()
	tree_body.name = "MotherOakBody"
	var trunk_col := CollisionShape3D.new()
	var trunk_cyl := CylinderShape3D.new()
	trunk_cyl.radius = 1.12
	trunk_cyl.height = 5.4
	trunk_col.shape = trunk_cyl
	trunk_col.position = Vector3(0.0, 2.6, 0.0)
	tree_body.add_child(trunk_col)
	root.add_child(tree_body)

	obstacles.append(ViewObstacle.new(root, Vector3(0.0, 3.8, 0.4), Vector3(3.6, 4.4, 3.4)))

	# 3. Approachable Ground-Level Ranger Porch Table (holds berry/pinecone basket, unlit lantern, & letter)
	_build_porch_table(island, wood_mat)
	return obstacles

func _build_porch_table(island: Node3D, wood_mat: Material) -> void:
	var table_2d := Vector2(5.12, -3.18)
	var table_pos := Route.surface(table_2d)
	var table := StaticBody3D.new()
	table.name = "RangerPorchTable"
	table.position = table_pos
	table.rotation.y = deg_to_rad(-36.0)
	table.collision_layer = 3
	island.add_child(table)

	var letter_p := Vector3(0.04, 0.768, 0.08)
	var table_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/forest_porch_table.glb", 1.14, Color(0.46, 0.70, 0.80))
	if table_glb:
		table_glb.name = "PorchTableModel"
		table_glb.position = Vector3(-0.14, -0.02, 0.04)
		table_glb.rotation_degrees.y = -90.0
		table.add_child(table_glb)
	else:
		var b := Batch.new()
		for sx: float in [-0.62, 0.62]:
			for sz: float in [-0.30, 0.30]:
				b.box(Vector3(sx, 0.34, sz), Vector3(0.11, 0.72, 0.11), CEDAR)
		for i in range(4):
			var pz := -0.27 + float(i) * 0.18
			b.box(Vector3(0.0, 0.72, pz), Vector3(1.62, 0.075, 0.165), DECK_PLANK if i % 2 == 0 else TIMBER)
		b.pole(Vector3(-1.12, -0.05, 0.26), Vector3(-1.12, 0.42, 0.26), 0.24, 0.22, BARK, 9)
		b.pole(Vector3(-1.12, 0.42, 0.26), Vector3(-1.12, 0.43, 0.26), 0.20, 0.20, DECK_PLANK, 9)
		var bk := Vector3(-0.46, 0.76, -0.04)
		b.pole(bk, bk + Vector3.UP * 0.22, 0.16, 0.21, BASKET, 10)
		b.pole(bk + Vector3.UP * 0.20, bk + Vector3.UP * 0.23, 0.22, 0.22, CEDAR, 10)
		for item in [
			[Vector3(-0.07, 0.24, 0.04), Color("7b5034"), 0.07],
			[Vector3(0.06, 0.25, -0.05), Color("6d442b"), 0.075],
			[Vector3(0.02, 0.26, 0.06), Color("c94646"), 0.055],
			[Vector3(-0.05, 0.25, -0.06), Color("4f589c"), 0.05],
			[Vector3(0.09, 0.23, 0.04), Color("d65a47"), 0.048],
		]:
			var off: Vector3 = item[0]
			var col: Color = item[1]
			var r: float = item[2]
			b.box(bk + off, Vector3(r * 1.4, r * 1.5, r * 1.4), col)
		var lp := Vector3(0.52, 0.76, -0.08)
		b.pole(lp, lp + Vector3.UP * 0.06, 0.11, 0.10, Color("3c5e50"), 8)
		b.box(lp + Vector3.UP * 0.17, Vector3(0.15, 0.20, 0.15), Color("a7d6bc"))
		b.pole(lp + Vector3.UP * 0.27, lp + Vector3.UP * 0.34, 0.12, 0.04, Color("355749"), 8)
		b.box(letter_p, Vector3(0.32, 0.02, 0.22), Color("fff4d6"))
		b.pole(letter_p, letter_p + Vector3.UP * 0.024, 0.042, 0.042, Color("3d8b62"), 8)
		b.finish(table, "PorchTableAndProps", wood_mat)

	Route.box(table, Vector3(0.0, 0.38, 0.0), Vector3(1.66, 0.78, 0.78))
	Route.box(table, Vector3(-1.12, 0.22, 0.26), Vector3(0.48, 0.46, 0.48))

	treehouse_spot = InteractableSpot.new()
	treehouse_spot.name = "TreehouseLetter"
	treehouse_spot.position = letter_p
	treehouse_spot.interact_radius = 2.25
	treehouse_spot.bind_letter("treehouse", Vector3(0.0, 1.06, 0.0))
	table.add_child(treehouse_spot)

func _mother_spray(canopy: Batch, center: Vector3, radius: float, rng: RandomNumberGenerator) -> void:
	var dark := Color("125157")
	var mid := Color("2e8d5c")
	var light := Color("a2dc5a")
	const PATCHES := 66
	var shapes := Vector3(1.08, 0.52, 1.02)
	var offset := rng.randf_range(-1.0, 1.0)
	for j in range(PATCHES):
		var up := (float(j) + 0.5) * 2.0 / float(PATCHES) - 1.0
		var angle := float(j) * 2.39996 + offset
		var radial := sqrt(maxf(0.0, 1.0 - up * up))
		var n := Vector3(cos(angle) * radial, up, sin(angle) * radial)
		var p := center + n * shapes * radius * rng.randf_range(0.76, 1.05)
		var exposure := clampf(0.40 + n.dot(SUN) * 0.42 + up * 0.24 + rng.randf_range(-0.07, 0.07), 0.0, 1.0)
		var tint := dark.lerp(mid, smoothstep(-0.08, 0.54, exposure)).lerp(light, smoothstep(0.48, 1.0, exposure))
		var scale := radius * rng.randf_range(0.19, 0.30)
		var base := p - n * scale * 0.50
		for k in range(4):
			var a := float(k) * 1.5708 + angle
			var tangent := Vector3(cos(a), sin(a) * 0.60, sin(a) * 0.48)
			var axis := (tangent + n * 0.62 + Vector3.UP * 0.16).normalized()
			var side := Vector3(-sin(a), cos(a) * 0.66, cos(a) * 0.42) * scale * 0.44
			var col := tint.lerp(Color("f8f39a"), maxf(0.0, exposure - 0.72) * rng.randf() * 0.85)
			canopy.leaf(base, base + axis * scale * rng.randf_range(0.86, 1.26), side, col)

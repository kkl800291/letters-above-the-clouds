extends RefCounted
## Emerald Forest double-tiered island terrain, sculpted limestone cliffs, mossy stone steps, and east jetty.

const Route := preload("res://scripts/scenery/emerald_forest/route.gd")
const Batch := preload("res://scripts/scenery/paint_batch.gd")

const CEDAR := Color("7a533c")
const PLANK_A := Color("c49466")
const PLANK_B := Color("ddb281")
const ROPE := Color("e6cfa0")
const STONE_HI := Color("ebe1cb")
const STONE_LO := Color("9fb4bd")
const MOSS_EDGE := Color("62a651")

var rng := RandomNumberGenerator.new()

func build(island: Node3D, turf_mat: Material, stone_mat: Material) -> void:
	rng.seed = 62011
	_build_ground(island, turf_mat)
	_build_cliffs(island, stone_mat)
	_build_mossy_steps(island, stone_mat)
	_build_east_jetty(island, stone_mat)

func _build_ground(island: Node3D, turf_mat: Material) -> void:
	const NX := 96
	const NZ := 84
	const MIN_X := -16.8
	const MAX_X := 16.8
	const MIN_Z := -14.4
	const MAX_Z := 14.4

	var verts: Array[Vector3] = []
	var cols: Array[Color] = []
	var inside: PackedByteArray = PackedByteArray()
	var count := (NX + 1) * (NZ + 1)
	verts.resize(count)
	cols.resize(count)
	inside.resize(count)

	for iz in range(NZ + 1):
		var z := lerpf(MIN_Z, MAX_Z, float(iz) / float(NZ))
		for ix in range(NX + 1):
			var x := lerpf(MIN_X, MAX_X, float(ix) / float(NX))
			var v := Vector2(x, z)
			var idx := iz * (NX + 1) + ix
			var nd := Route.norm_distance(v)
			var p := Route.surface(v)
			if nd > 0.96:
				var drop := clampf((nd - 0.96) / 0.16, 0.0, 1.0)
				p.y -= drop * drop * 4.2
			verts[idx] = p
			inside[idx] = 1 if nd <= 1.08 else 0

			# Forest emerald turf with dappled variation, warm soil trail, and cool pebbled brook bed.
			var moss_t := clampf(0.45 + 0.28 * sin(x * 0.37 + z * 0.29) + 0.22 * cos(z * 0.54 - x * 0.21), 0.0, 1.0)
			var deep_shade := Color("3b844e")
			var lush_mid := Color("59a850")
			var sunlit := Color("94cf5c")
			var turf := deep_shade.lerp(lush_mid, smoothstep(0.0, 0.58, moss_t)).lerp(sunlit, smoothstep(0.55, 1.0, moss_t))
			# Slightly richer sunlit emerald on the upper terrace.
			var upper_tint := smoothstep(0.3, 1.3, p.y)
			turf = turf.lerp(Color("68b552"), upper_tint * 0.25)

			var pw := Route.path_weight(v)
			var trail_col := Color("bfa178").lerp(Color("d9c095"), 0.5 + 0.4 * sin(x * 1.1 + z * 0.9))
			var col := turf.lerp(trail_col, pw * 0.88)

			var bed := clampf(Route.brook_depth(v) * 2.2, 0.0, 1.0)
			var bed_col := Color("6f8d8c").lerp(Color("9ab0aa"), 0.5 + 0.35 * cos(x * 2.1 + z * 1.4))
			col = col.lerp(bed_col, bed)

			var cliff_w := smoothstep(0.955, 1.045, nd)
			col = col.lerp(Color("9fb4bf"), cliff_w)
			cols[idx] = col.srgb_to_linear()

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in range(NZ):
		for ix in range(NX):
			var i00 := iz * (NX + 1) + ix
			var i10 := i00 + 1
			var i01 := (iz + 1) * (NX + 1) + ix
			var i11 := i01 + 1
			if inside[i00] == 0 and inside[i10] == 0 and inside[i01] == 0 and inside[i11] == 0:
				continue
			st.set_color(cols[i00]); st.add_vertex(verts[i00])
			st.set_color(cols[i10]); st.add_vertex(verts[i10])
			st.set_color(cols[i11]); st.add_vertex(verts[i11])
			st.set_color(cols[i00]); st.add_vertex(verts[i00])
			st.set_color(cols[i11]); st.add_vertex(verts[i11])
			st.set_color(cols[i01]); st.add_vertex(verts[i01])

	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "ForestTurf"
	mi.mesh = mesh
	mi.material_override = turf_mat
	island.add_child(mi)

	var body := StaticBody3D.new()
	body.name = "ForestGroundBody"
	body.collision_layer = 3
	var col_shape := CollisionShape3D.new()
	col_shape.shape = mesh.create_trimesh_shape()
	body.add_child(col_shape)
	mi.add_child(body)

func _build_cliffs(island: Node3D, stone_mat: Material) -> void:
	var rock := Batch.new()
	const SECTORS := 84
	var last := Vector3.ZERO
	var last_toe := Vector3.ZERO
	var spire_tip := Vector3(0.4, -10.8, -0.3)

	for i in range(SECTORS + 1):
		var angle := TAU * float(i % SECTORS) / float(SECTORS)
		var edge_2d := Vector2.from_angle(angle) * Route.RADII * Route.rim(angle) * 0.995
		var top := Route.surface(edge_2d) - Vector3.UP * 0.12
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var bulge := top + outward * rng.randf_range(0.35, 0.72) - Vector3.UP * rng.randf_range(0.55, 1.05)
		var toe := Vector3(edge_2d.x * 0.74, -4.4 - rng.randf_range(0.2, 1.3), edge_2d.y * 0.74)

		if i > 0:
			var stone := STONE_LO.lerp(STONE_HI, rng.randf() * 0.85)
			rock.quad(last, top, bulge, last + outward * 0.35 - Vector3.UP * 0.75, stone.lightened(0.05))
			rock.quad(last + outward * 0.35 - Vector3.UP * 0.75, bulge, toe, last_toe, stone)
			rock.triangle(last_toe, toe, spire_tip, Color("7f9eb6").lerp(stone, 0.25))
			if i % 3 == 0:
				rock.pole(toe - Vector3.UP * rng.randf_range(0.3, 1.6), top - Vector3.UP * 0.32, 0.56, 0.82, stone, 6)
		last = top
		last_toe = toe

	rock.finish(island, "ForestLimestone", stone_mat, false)

func _build_mossy_steps(island: Node3D, stone_mat: Material) -> void:
	# 10 broad sculpted mossy stone slabs climbing gently from the lower glade to the upper grove terrace.
	var a2 := Route.STEPS_BOTTOM
	var b2 := Route.STEPS_TOP
	var a := Route.surface(a2)
	var b := Route.surface(b2)
	var axis := (b - a).slide(Vector3.UP).normalized()
	var side := axis.cross(Vector3.UP).normalized()
	var span := a.distance_to(b)
	var along := a.direction_to(b)
	var up := side.cross(along).normalized()
	var ramp_basis := Basis(side, up, -along)

	var steps := Batch.new()
	const STEP_COUNT := 10
	for i in STEP_COUNT:
		var t := (float(i) + 0.5) / float(STEP_COUNT)
		var p2 := a2.lerp(b2, t)
		var p := Route.surface(p2)
		var yaw := atan2(axis.x, axis.z)
		var step_basis := Basis(Vector3.UP, yaw)
		var w := 2.38 + 0.16 * sin(float(i) * 1.7)
		var d := (span / float(STEP_COUNT)) * 1.16
		var slab_col := STONE_HI.lerp(STONE_LO, 0.25 + 0.3 * sin(float(i) * 2.1))
		steps.box(p + Vector3.UP * 0.035, Vector3(w, 0.16, d), slab_col, step_basis)
		# Small mossy curb stones flanking each alternate step.
		if i % 2 == 0:
			for sx: float in [-1.0, 1.0]:
				var curb := p + side * sx * (w * 0.52) + Vector3.UP * 0.11
				steps.box(curb, Vector3(0.32, 0.24, 0.36), STONE_LO.lerp(MOSS_EDGE, 0.35), step_basis)
				steps.box(curb + Vector3.UP * 0.12, Vector3(0.28, 0.06, 0.30), MOSS_EDGE, step_basis)

	steps.finish(island, "MossyStoneSteps", stone_mat)

	# Continuous smooth ramp collider over the mossy steps so walking/sprinting stays 100% grounded.
	var ramp_body := StaticBody3D.new()
	ramp_body.name = "MossyStepsRamp"
	ramp_body.collision_layer = 3
	island.add_child(ramp_body)
	var mid := a.lerp(b, 0.5)
	Route.box(ramp_body, mid + Vector3.UP * 0.02 - up * 0.09, Vector3(2.55, 0.20, span + 0.55), ramp_basis)

func _build_east_jetty(island: Node3D, stone_mat: Material) -> void:
	# East mooring. Keep the boarding lane and ramp collider independent of trim.
	var root_y := Route.terrace_height(Route.JETTY_ROOT) - 0.02
	var jetty := Node3D.new()
	jetty.name = "ForestJetty"
	jetty.position = Vector3(Route.JETTY_ROOT.x + 2.15, root_y, Route.JETTY_ROOT.y)
	island.add_child(jetty)

	build_jetty_deck(jetty, stone_mat, true)
	var b := Batch.new()
	var apron_rot := Basis(Vector3.BACK, deg_to_rad(10.0))

	for sz: float in [-1.0, 1.0]:
		var z := sz * 1.12
		b.box(Vector3(0.0, -0.16, z), Vector3(4.56, 0.20, 0.20), CEDAR)
		for px: float in [-1.8, 0.0, 1.8]:
			var p := Vector3(px, 0.0, z)
			b.pole(p - Vector3.UP * 2.1, p + Vector3.UP * 0.50, 0.11, 0.115, CEDAR, 8)
			b.pole(p + Vector3.UP * 0.48, p + Vector3.UP * 0.55, 0.14, 0.125, PLANK_B, 8)
			if px < 1.0:
				var prev := p + Vector3.UP * 0.36
				for k in range(1, 7):
					var t := float(k) / 6.0
					var next := p + Vector3(1.8 * t, 0.36 - 0.14 * sin(PI * t), 0.0)
					b.pole(prev, next, 0.025, 0.025, ROPE, 5)
					prev = next

	# Emerald mooring pennant at the jetty corner.
	var pole := Vector3(1.8, 0.46, -1.12)
	b.pole(pole, pole + Vector3.UP * 1.65, 0.048, 0.036, CEDAR, 7)
	var flag := pole + Vector3.UP * 1.54
	b.triangle(flag, flag + Vector3(0.68, -0.09, 0.06), flag - Vector3.UP * 0.40, Color("389867"))
	b.triangle(flag + Vector3(0.0, -0.06, 0.01), flag + Vector3(0.42, -0.12, 0.06), flag - Vector3.UP * 0.30 + Vector3.BACK * 0.01, Color("f6f0c6"))

	b.finish(jetty, "ForestJettyWood", stone_mat)

	var body := StaticBody3D.new()
	body.name = "ForestJettyDeck"
	body.collision_layer = 3
	jetty.add_child(body)
	Route.box(body, Vector3(-0.05, -0.05, 0.0), Vector3(4.85, 0.22, 2.58))
	Route.box(body, Vector3(-2.60, -0.09, 0.0), Vector3(0.75, 0.20, 2.52), apron_rot)
	# Gentle side rails so the player doesn't accidentally slip off the pier sides.
	Route.box(body, Vector3(0.0, 0.48, -1.24), Vector3(4.65, 0.96, 0.16))
	Route.box(body, Vector3(0.0, 0.48, 1.24), Vector3(4.65, 0.96, 0.16))
	Route.box(body, Vector3(2.36, 0.48, 0.0), Vector3(0.16, 0.96, 2.60))

# Both home ports use the same joinery. Only the heavy timbers cast shadows.
const BRASS := Color("d79a43")
const BRASS_EDGE := Color("ffda83")
const IRON := Color("40505a")

static func build_jetty_deck(parent: Node3D, mat: Material, forest: bool) -> void:
	var wood := Batch.new()
	var trim := Batch.new()
	var outward := 1.0 if forest else -1.0
	var accent := Color("398774") if forest else Color("c94f39")
	var count := 11 if forest else 12
	var pitch := 0.42 if forest else 0.41
	var half_span := 1.26 if forest else 1.325
	for i in count:
		var x := -2.1 + i * pitch
		var tone := PLANK_A.lerp(PLANK_B, 0.5 + 0.34 * sin(i * 2.32) + 0.15 * cos(i * 0.8))
		if forest:
			tone = tone.lerp(CEDAR, 0.16)
		_jetty_plank(wood, x, pitch * 0.5 - 0.008, half_span, tone, i)
		for side: float in [-1.0, 1.0]:
			var nail := Vector3(x, 0.07, side * (half_span - 0.24))
			trim.pole(nail, nail + Vector3.UP * 0.006, 0.024, 0.019, IRON, 6)

	# Shallow nosed treads follow the existing smooth approach, without a new lip.
	var shore := -2.30 if forest else 2.615
	for i in 2:
		var top := (0.058 - i * 0.026) if forest else (0.038 - i * 0.044)
		var step := Vector3(shore - outward * (0.145 + i * 0.29), top, 0.0)
		wood.box(step - Vector3.UP * 0.065, Vector3(0.28, 0.13, 2.46), PLANK_A.lerp(CEDAR, i * 0.22))
		trim.box(step - Vector3(outward * 0.13, 0.018, 0), Vector3(0.038, 0.044, 2.48), PLANK_B)

	wood.box(Vector3(outward * 2.18, -0.17, 0), Vector3(0.22, 0.23, 2.54), CEDAR)
	for side: float in [-1.0, 1.0]:
		var pile := Vector3(outward * 2.30, 0, side * 0.93)
		wood.pole(pile - Vector3.UP * 1.65, pile + Vector3.UP * 0.31, 0.135, 0.15, CEDAR, 10)
		wood.pole(pile - Vector3.UP * 1.28, pile - Vector3(outward * 0.96, 0.22, -side * 0.19), 0.075, 0.09, PLANK_A)
		for h: float in [-0.84, -0.23, 0.19]:
			var band := pile + Vector3.UP * h
			trim.pole(band, band + Vector3.UP * 0.075, 0.157, 0.158, IRON, 10)
			trim.pole(band + Vector3.UP * 0.06, band + Vector3.UP * 0.082, 0.16, 0.16, BRASS, 10)
		trim.pole(pile + Vector3.UP * 0.09, pile + Vector3.UP * 0.18, 0.153, 0.153, accent, 10)
		# Flared bronze mooring head with a pale, worn upper rim.
		trim.pole(pile + Vector3.UP * 0.30, pile + Vector3.UP * 0.36, 0.165, 0.095, BRASS, 10)
		trim.pole(pile + Vector3.UP * 0.36, pile + Vector3.UP * 0.49, 0.085, 0.092, BRASS, 10)
		trim.pole(pile + Vector3.UP * 0.49, pile + Vector3.UP * 0.55, 0.14, 0.135, BRASS_EDGE, 10)

	# One continuous three-turn hawser, stowed beside the rail.
	var hub := Vector3(outward * 1.24, 0.098, 0.79)
	var prev := hub + Vector3.RIGHT * (outward * 0.061)
	for k in range(1, 49):
		var angle := TAU * k / 16.0
		var radius := 0.061 + k * 0.0035
		var tip := hub + Vector3(outward * cos(angle), 0, sin(angle)) * radius
		trim.pole(prev, tip, 0.027, 0.027, ROPE.lerp(PLANK_A, 0.14 * (k % 2)), 6)
		prev = tip
	trim.pole(prev, Vector3(outward * 2.25, 0.39, 0.83), 0.027, 0.027, ROPE, 6)
	var hitch := Vector3(outward * 2.30, 0.38, 0.93)
	trim.pole(hitch, hitch + Vector3.UP * 0.052, 0.113, 0.113, ROPE, 10)

	# Match NightLights' existing post and bulb in dock-local coordinates.
	var base := Vector3(1.30, 0.68 - parent.position.y, -1.15) if forest else Vector3(-2.15, 0.06, -1.20)
	var arm := Vector3.BACK if forest else Vector3(-0.3, 0.0, 1.0).normalized()
	var lamp_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/harbor_lantern_post.glb", 2.55, Color(0.54, 0.74, 0.88))
	if lamp_glb:
		lamp_glb.name = "StyledHarborLamp"
		lamp_glb.position = base + Vector3(0.0, 0.01, 0.0)
		lamp_glb.rotation_degrees.y = 0.0 if forest else -16.0
		parent.add_child(lamp_glb)
	else:
		_jetty_lamp_trim(trim, base, arm, accent)

	# Styled mooring bollard & pier supply cluster tucked neatly on deck flanks (boarding aisle stays wide open!)
	var bol_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/mooring_bollard_set.glb", 0.66, Color(0.54, 0.74, 0.88))
	if bol_glb:
		bol_glb.name = "StyledMooringBollard"
		bol_glb.position = Vector3(outward * 1.65, 0.07, 0.92)
		bol_glb.rotation_degrees.y = 32.0 if forest else -142.0
		parent.add_child(bol_glb)
	var sup_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/pier_supply_rack.glb", 0.98, Color(0.54, 0.74, 0.88))
	if sup_glb:
		sup_glb.name = "StyledPierSupplies"
		sup_glb.position = Vector3(-outward * 1.55, 0.07, 0.84)
		sup_glb.rotation_degrees.y = -25.0 if forest else 155.0
		parent.add_child(sup_glb)

	wood.finish(parent, "JettyDeck", mat)
	trim.finish(parent, "JettyFittings", mat, false)

static func _jetty_plank(b: Batch, x: float, half_width: float, span: float, tint: Color, index: int) -> void:
	# The grain ribbons tile the top face, so none of the painted lines fight
	# with an underlying plane at grazing camera angles.
	b.box(Vector3(x, -0.011, 0), Vector3(half_width * 2, 0.118, span * 2), tint.darkened(0.22))
	var w := half_width - 0.014
	var end := span - 0.018
	for s: float in [-1.0, 1.0]:
		b.quad(Vector3(x + s * half_width, 0.048, -span), Vector3(x + s * w, 0.07, -end),
			Vector3(x + s * w, 0.07, end), Vector3(x + s * half_width, 0.048, span),
			tint.lightened(0.22) if s < 0.0 else tint.darkened(0.13))
		b.quad(Vector3(x - half_width, 0.048, s * span), Vector3(x - w, 0.07, s * end),
			Vector3(x + w, 0.07, s * end), Vector3(x + half_width, 0.048, s * span), tint.lightened(0.09))
	var previous := PackedVector3Array()
	var tones := [tint, tint.darkened(0.105), tint.lightened(0.045), tint.lightened(0.15), tint]
	for k in 7:
		var z := lerpf(-end, end, k / 6.0)
		var curl := 0.026 * sin(index * 2.1 + z * 2.4)
		var row := PackedVector3Array()
		for offset: float in [-w, -0.09 + curl, -0.073 + curl * 0.8, 0.057 - curl, 0.088 - curl * 0.6, w]:
			row.append(Vector3(x + offset, 0.07, z))
		if k > 0:
			for j in tones.size():
				b.quad(previous[j], previous[j + 1], row[j + 1], row[j], tones[j])
		previous = row

static func _jetty_lamp_trim(b: Batch, base: Vector3, arm: Vector3, accent: Color) -> void:
	b.pole(base, base + Vector3.UP * 0.34, 0.106, 0.092, IRON, 8)
	b.pole(base + Vector3.UP * 0.34, base + Vector3.UP * 0.45, 0.088, 0.086, accent, 8)
	for h: float in [0.45, 1.98, 2.43]:
		b.pole(base + Vector3.UP * h, base + Vector3.UP * (h + 0.05), 0.081, 0.081, BRASS_EDGE, 8)
	b.pole(base + Vector3.UP * 2.02, base + arm * 0.30 + Vector3.UP * 2.45, 0.031, 0.032, BRASS)
	var bulb := base + Vector3.UP * 2.21 + arm * 0.43
	b.pole(bulb + Vector3.UP * 0.19, bulb + Vector3.UP * 0.32, 0.217, 0.052, accent, 8)
	b.pole(bulb + Vector3.UP * 0.32, bulb + Vector3.UP * 0.38, 0.053, 0.027, BRASS_EDGE, 8)
	for x: float in [-0.094, 0.094]:
		for z: float in [-0.094, 0.094]:
			b.pole(bulb + Vector3(x, -0.14, z), bulb + Vector3(x, 0.13, z), 0.013, 0.013, BRASS, 5)

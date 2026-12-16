extends RefCounted
## Stepped turquoise forest brook, mossy spring rocks, and south cliff waterfall.

const Route := preload("res://scripts/scenery/emerald_forest/route.gd")
const Batch := preload("res://scripts/scenery/paint_batch.gd")
const SkyDetails := preload("res://scripts/scenery/sky_details.gd")

const STONE_A := Color("94aab4")
const STONE_B := Color("c8d4cf")
const MOSS := Color("5ea64f")

func build(island: Node3D, water_shader: Shader, stone_mat: Material) -> void:
	_build_water_ribbon(island, water_shader)
	_build_spring_and_cascade_rocks(island, stone_mat)

func _build_water_ribbon(island: Node3D, water_shader: Shader) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := PackedVector3Array()

	const START_Z := -8.45
	const MOUTH_Z := 11.45
	const SECTIONS := 112
	const TAIL := 22
	const ACROSS := 7
	var prev_v := 0.0

	for i in range(SECTIONS + TAIL + 1):
		var s := minf(1.0, float(i) / float(SECTIONS))
		var z := lerpf(START_Z, MOUTH_Z, s)
		var x := Route.brook_center_x(z)
		var t := maxf(0.0, float(i - SECTIONS) / float(TAIL))
		var lip := smoothstep(9.8, MOUTH_Z, z)
		var width := Route.brook_half_width(z) * 0.88

		# Three subtle natural terrace steps along the upper-to-mid brook.
		var base_y := Route.terrace_height(Vector2(x, z)) - 0.22
		var step_drop := 0.0
		step_drop += smoothstep(-5.6, -4.7, z) * 0.06
		step_drop += smoothstep(-1.4, -0.5, z) * 0.06
		step_drop += smoothstep(3.8, 4.8, z) * 0.05

		var row := PackedVector3Array()
		for k in range(ACROSS + 1):
			var u := (float(k) * 2.0 / float(ACROSS) - 1.0)
			var px := x + u * width * (1.0 - lip * 0.35)
			var pz := z + lip * 0.42 + t * 2.15 + u * width * lip * 0.12
			var py := base_y - step_drop - 0.16 * lip - 9.8 * t * t
			row.append(Vector3(px, py, pz))

		# Map UV.y so upstream stays in [0, 19.6] and the cliff lip crosses 20.3..27.5
		# to trigger ghibli_water.gdshader's animated waterfall foam seamlessly.
		var next_v := s * 19.6 + lip * 0.85 + t * (1.4 + 7.2 * t)
		if not last.is_empty():
			for k in range(ACROSS):
				var ul := float(k) / float(ACROSS)
				var ur := float(k + 1) / float(ACROSS)
				_vert(st, last[k], ul, prev_v)
				_vert(st, last[k + 1], ur, prev_v)
				_vert(st, row[k + 1], ur, next_v)
				_vert(st, last[k], ul, prev_v)
				_vert(st, row[k + 1], ur, next_v)
				_vert(st, row[k], ul, next_v)
		last = row
		prev_v = next_v

	st.generate_normals()
	var stream := MeshInstance3D.new()
	stream.name = "ForestBrook"
	stream.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = water_shader
	stream.material_override = mat
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	island.add_child(stream)

	# Mist clouds at the waterfall base and hovering beneath the emerald island rim.
	var mouth := Vector3(Route.brook_center_x(MOUTH_Z), Route.terrace_height(Vector2(Route.brook_center_x(MOUTH_Z), MOUTH_Z)) - 0.45, MOUTH_Z + 0.55)
	SkyDetails.mist(island, mouth + Vector3(0.2, -4.6, 2.3), Vector2(6.4, 4.0), 0.58, 3.1)
	SkyDetails.mist(island, Vector3(-5.2, -3.5, 9.6), Vector2(15.2, 5.4), 0.72, 1.9)
	SkyDetails.mist(island, Vector3(8.4, -3.7, 7.8), Vector2(16.4, 5.8), 0.76, 6.2)
	SkyDetails.mist(island, Vector3(-11.4, -3.1, -6.2), Vector2(14.0, 4.8), 0.68, 9.4)

func _vert(st: SurfaceTool, point: Vector3, u: float, v: float) -> void:
	st.set_uv(Vector2(u, v))
	st.add_vertex(point)

func _build_spring_and_cascade_rocks(island: Node3D, stone_mat: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 62022
	var b := Batch.new()

	# Mossy spring grotto stones around the north headwaters.
	var spring_z := -8.55
	var spring_x := Route.brook_center_x(spring_z)
	for i in range(9):
		var a := lerpf(-2.55, -0.58, float(i) / 8.0)
		var r := rng.randf_range(1.45, 2.05)
		var p2 := Vector2(spring_x + cos(a) * r, spring_z + sin(a) * r * 0.85)
		var p := Route.surface(p2)
		var sz := Vector3(rng.randf_range(0.65, 1.25), rng.randf_range(0.45, 0.92), rng.randf_range(0.60, 1.10))
		var rot := Basis(Vector3.UP, rng.randf() * TAU)
		var col := STONE_A.lerp(STONE_B, rng.randf())
		b.box(p + Vector3.UP * (sz.y * 0.35), sz, col, rot)
		b.box(p + Vector3.UP * (sz.y * 0.84), Vector3(sz.x * 0.88, 0.08, sz.z * 0.88), MOSS, rot)

	# Stepping stones & mossy banks along the brook edges (staying clear of the brook bridge).
	for z_sample in [-6.4, -5.0, -3.5, -1.2, 0.0, 4.4, 6.2, 8.2, 9.9]:
		var cx := Route.brook_center_x(z_sample)
		var hw := Route.brook_half_width(z_sample)
		for side: float in [-1.0, 1.0]:
			var p2 := Vector2(cx + side * (hw + rng.randf_range(0.15, 0.52)), z_sample + rng.randf_range(-0.35, 0.35))
			var p := Route.surface(p2)
			var sz := Vector3(rng.randf_range(0.45, 0.88), rng.randf_range(0.28, 0.56), rng.randf_range(0.42, 0.82))
			var rot := Basis(Vector3.UP, rng.randf() * TAU)
			b.box(p + Vector3.UP * (sz.y * 0.3), sz, STONE_A.lerp(STONE_B, rng.randf()), rot)
			if rng.randf() > 0.35:
				b.box(p + Vector3.UP * (sz.y * 0.72), Vector3(sz.x * 0.84, 0.06, sz.z * 0.84), MOSS, rot)

	b.finish(island, "ForestBrookStones", stone_mat)

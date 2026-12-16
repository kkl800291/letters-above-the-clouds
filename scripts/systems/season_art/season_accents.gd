extends RefCounted

## Builds lightweight, batched seasonal ground accents and single-draw-call GPU particles
## (spring blossoms + petals, autumn fallen leaves + tumbling leaves, winter snow mounds + fine snow).
## All visuals stay hidden (0 draw calls) during default Summer.

const Batch := preload("res://scripts/scenery/paint_batch.gd")
const FOLIAGE_SHADER_PATH := "res://shaders/ghibli_foliage.gdshader"
const PARTICLE_SHADER_PATH := "res://shaders/season_art/season_particles.gdshader"

var root: Node3D
var _spring_props: MeshInstance3D
var _autumn_props: MeshInstance3D
var _winter_props: MeshInstance3D
var _spring_particles: MultiMeshInstance3D
var _autumn_particles: MultiMeshInstance3D
var _winter_particles: MultiMeshInstance3D
var _spring_pmat: ShaderMaterial
var _autumn_pmat: ShaderMaterial
var _winter_pmat: ShaderMaterial

func build(island: Node3D) -> Node3D:
	root = Node3D.new()
	root.name = "SeasonVisuals"
	island.add_child(root)

	var rng := RandomNumberGenerator.new()
	rng.seed = 202604

	var foliage_shader := load(FOLIAGE_SHADER_PATH) as Shader
	var prop_mat := ShaderMaterial.new()
	if foliage_shader:
		prop_mat.shader = foliage_shader
		prop_mat.set_shader_parameter("breeze", 0.14)
		prop_mat.set_shader_parameter("shadow_mix", 0.72)
		prop_mat.set_shader_parameter("season_role", 0)

	var static_mat := ShaderMaterial.new()
	if foliage_shader:
		static_mat.shader = foliage_shader
		static_mat.set_shader_parameter("breeze", 0.0)
		static_mat.set_shader_parameter("shadow_mix", 0.62)
		static_mat.set_shader_parameter("season_role", 0)

	_spring_props = _build_spring_blossoms(island, rng, prop_mat)
	_autumn_props = _build_autumn_leaf_scatter(island, rng, static_mat)
	_winter_props = _build_winter_snow_drifts(island, rng, static_mat)

	var p_shader := load(PARTICLE_SHADER_PATH) as Shader
	var sp_pair := _build_particle_field("SpringPetals", p_shader, 0, 68, rng)
	_spring_particles = sp_pair[0] as MultiMeshInstance3D
	_spring_pmat = sp_pair[1] as ShaderMaterial

	var au_pair := _build_particle_field("AutumnLeaves", p_shader, 1, 74, rng)
	_autumn_particles = au_pair[0] as MultiMeshInstance3D
	_autumn_pmat = au_pair[1] as ShaderMaterial

	var wi_pair := _build_particle_field("WinterSnowfall", p_shader, 2, 132, rng)
	_winter_particles = wi_pair[0] as MultiMeshInstance3D
	_winter_pmat = wi_pair[1] as ShaderMaterial

	apply_weights(Vector3.ZERO)
	return root

func apply_weights(weights: Vector3) -> void:
	var sp := clampf(weights.x, 0.0, 1.0)
	var au := clampf(weights.y, 0.0, 1.0)
	var wi := clampf(weights.z, 0.0, 1.0)

	_apply_prop(_spring_props, sp, 0.15)
	_apply_prop(_autumn_props, au, 0.25)
	_apply_prop(_winter_props, wi, 0.12)

	_apply_particles(_spring_particles, _spring_pmat, sp * 0.88)
	_apply_particles(_autumn_particles, _autumn_pmat, au * 0.92)
	_apply_particles(_winter_particles, _winter_pmat, wi * 0.85)

func cleanup() -> void:
	if is_instance_valid(root):
		if root.get_parent():
			root.get_parent().remove_child(root)
		root.queue_free()
	root = null
	_spring_props = null
	_autumn_props = null
	_winter_props = null
	_spring_particles = null
	_autumn_particles = null
	_winter_particles = null
	_spring_pmat = null
	_autumn_pmat = null
	_winter_pmat = null

func set_focus(world_pos: Vector3) -> void:
	var center := Vector3(world_pos.x, world_pos.y + 3.4, world_pos.z)
	for mat in [_spring_pmat, _autumn_pmat, _winter_pmat]:
		if is_instance_valid(mat):
			mat.set_shader_parameter("box_center", center)

func _apply_prop(node: MeshInstance3D, w: float, min_scale_y: float) -> void:
	if not is_instance_valid(node):
		return
	var active := w > 0.004
	node.visible = active
	if active:
		var s := w * w * (3.0 - 2.0 * w)
		node.scale = Vector3(1.0, lerpf(min_scale_y, 1.0, s), 1.0)

func _apply_particles(node: MultiMeshInstance3D, mat: ShaderMaterial, alpha: float) -> void:
	if not is_instance_valid(node):
		return
	var active := alpha > 0.004
	node.visible = active
	if mat:
		mat.set_shader_parameter("opacity", alpha if active else 0.0)

func _sample_ground(island: Node3D, x: float, z: float, allow_path: bool) -> Dictionary:
	if island.has_method("_island_sdf"):
		var sdf: float = float(island.call("_island_sdf", x, z))
		if sdf > -0.18:
			return {"ok": false, "pos": Vector3.ZERO}
	if island.has_method("_stream_depth"):
		var depth: float = float(island.call("_stream_depth", x, z))
		if depth > 0.08:
			return {"ok": false, "pos": Vector3.ZERO}
	if not allow_path and island.has_method("_path_weight"):
		var pw: float = float(island.call("_path_weight", x, z))
		if pw > 0.42:
			return {"ok": false, "pos": Vector3.ZERO}
	var y := 0.0
	if island.has_method("get_surface_height"):
		y = float(island.call("get_surface_height", x, z))
	return {"ok": true, "pos": Vector3(x, y, z)}

func _build_spring_blossoms(island: Node3D, rng: RandomNumberGenerator, mat: Material) -> MeshInstance3D:
	# Warm-spring sakura pink, peach-cream & buttercup blossom tufts across the meadow & orchard.
	var batch := Batch.new()
	var palette := [Color("ffbfd1"), Color("fff0e0"), Color("ffd4dc"), Color("ffe57a")]
	var placed := 0
	for _attempt in range(180):
		if placed >= 48:
			break
		var x := rng.randf_range(-11.0, 17.0)
		var z := rng.randf_range(-13.5, 11.0)
		var hit := _sample_ground(island, x, z, false)
		if not bool(hit["ok"]):
			continue
		var center: Vector3 = hit["pos"]
		var tint: Color = palette[placed % palette.size()]
		for j in range(5):
			var off := Vector3(rng.randf_range(-0.42, 0.42), 0.0, rng.randf_range(-0.42, 0.42))
			var base := center + off
			var h := rng.randf_range(0.16, 0.30)
			var head := base + Vector3(rng.randf_range(-0.04, 0.04), h, rng.randf_range(-0.04, 0.04))
			batch.triangle(base - Vector3.RIGHT * 0.012, head, base + Vector3.RIGHT * 0.012, Color("57a64a"))
			for p in range(4):
				var a := TAU * float(p) / 4.0 + float(j) * 0.7
				var dir := Vector3(cos(a), 0.25, sin(a)).normalized()
				var side := Vector3(-dir.z, 0.08, dir.x) * 0.042
				batch.leaf(head, head + dir * 0.095, side, tint)
		placed += 1
	return batch.finish(root, "SpringBlossoms", mat, false)

func _build_autumn_leaf_scatter(island: Node3D, rng: RandomNumberGenerator, mat: Material) -> MeshInstance3D:
	# Golden, amber & maple-crimson fallen leaves scattered naturally near orchard trees and paths.
	var batch := Batch.new()
	var palette := [Color("e89a2c"), Color("d95926"), Color("f0bd3c"), Color("b83c24")]
	var placed := 0
	for _attempt in range(220):
		if placed >= 62:
			break
		var x := rng.randf_range(-11.5, 17.5)
		var z := rng.randf_range(-14.0, 11.5)
		var hit := _sample_ground(island, x, z, true)
		if not bool(hit["ok"]):
			continue
		var center: Vector3 = hit["pos"]
		for j in range(7):
			var ox := rng.randf_range(-0.65, 0.65)
			var oz := rng.randf_range(-0.65, 0.65)
			var p := center + Vector3(ox, 0.028, oz)
			var a := rng.randf() * TAU
			var dir := Vector3(cos(a), 0.06, sin(a)).normalized()
			var side := Vector3(-dir.z, 0.02, dir.x) * rng.randf_range(0.055, 0.095)
			var col: Color = palette[(placed + j) % palette.size()]
			batch.leaf(p - dir * 0.05, p + dir * rng.randf_range(0.10, 0.16), side, col)
		placed += 1
	return batch.finish(root, "AutumnLeafScatter", mat, false)

func _build_winter_snow_drifts(island: Node3D, rng: RandomNumberGenerator, mat: Material) -> MeshInstance3D:
	# Soft low sculpted snow cushions nestled around orchard borders, rocks & meadow edges.
	var batch := Batch.new()
	var snow_hi := Color("f2f7ff")
	var snow_lo := Color("cfe0f5")
	var placed := 0
	for _attempt in range(160):
		if placed >= 34:
			break
		var x := rng.randf_range(-11.0, 17.5)
		var z := rng.randf_range(-13.5, 10.5)
		var hit := _sample_ground(island, x, z, false)
		if not bool(hit["ok"]):
			continue
		var center: Vector3 = hit["pos"]
		var rx := rng.randf_range(0.55, 1.15)
		var rz := rng.randf_range(0.45, 0.95)
		var h := rng.randf_range(0.11, 0.22)
		var tip := center + Vector3(0.0, h, 0.0)
		var sides := 7
		var phase := rng.randf() * TAU
		for i in range(sides):
			var a0 := phase + TAU * float(i) / float(sides)
			var a1 := phase + TAU * float(i + 1) / float(sides)
			var p0 := center + Vector3(cos(a0) * rx, -0.04, sin(a0) * rz)
			var p1 := center + Vector3(cos(a1) * rx, -0.04, sin(a1) * rz)
			var col := snow_lo.lerp(snow_hi, 0.55 + 0.35 * sin(a0 + 0.6))
			batch.triangle(p0, p1, tip, col)
		placed += 1
	return batch.finish(root, "WinterSnowDrifts", mat, false)

func _build_particle_field(node_name: String, shader: Shader, mode: int, count: int, rng: RandomNumberGenerator) -> Array:
	var mat := ShaderMaterial.new()
	if shader:
		mat.shader = shader
		mat.set_shader_parameter("particle_mode", mode)
		mat.set_shader_parameter("opacity", 0.0)
		mat.set_shader_parameter("box_center", Vector3(2.5, 4.6, -2.0))
		mat.set_shader_parameter("box_size", Vector3(28.0, 9.2, 26.0))

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = count

	for i in range(count):
		var pos := Vector3(
			rng.randf_range(-11.5, 16.5),
			rng.randf_range(0.2, 9.2),
			rng.randf_range(-15.0, 11.0)
		)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))
		var sz := rng.randf_range(0.075, 0.135) if mode == 2 else rng.randf_range(0.11, 0.19)
		mm.set_instance_custom_data(i, Color(
			rng.randf(),
			rng.randf_range(0.72, 1.28),
			rng.randf(),
			sz
		))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-120.0, -40.0, -120.0), Vector3(240.0, 120.0, 240.0))
	mmi.extra_cull_margin = 16.0
	mmi.visible = false
	root.add_child(mmi)
	return [mmi, mat]

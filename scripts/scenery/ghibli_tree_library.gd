extends RefCounted
class_name GhibliTreeLibrary

## High-performance GPU MultiMesh painterly Ghibli foliage tree library.
## Replaces opaque blobby AI-sculpted tree meshes with luminous, airy, sunlit
## hand-painted leaf-card canopies + graceful branching trunks.
## Supports 4 distinct biome species:
##   - "oak":     broad sunlit umbrella summer oak (Meadow, Windmill, Terraces, Lighthouse)
##   - "pine":    layered windswept coastal / alpine cloud-pine (Lighthouse, Windmill, Observatory)
##   - "maple":   layered vermilion & amber Japanese onsen maple (Hotspring)
##   - "ancient": towering mossy-buttress emerald canopy giant (Observatory, Forest)

const Batch := preload("res://scripts/scenery/paint_batch.gd")
const FOLIAGE_SHADER_PATH := "res://shaders/ghibli_foliage.gdshader"
const SUN := Vector3(-0.56, 0.72, 0.41)

static var _species_cache: Dictionary = {}
static var _bush_mesh: ArrayMesh
static var _far_bush_mesh: ArrayMesh
static var _far_bamboo_mesh: ArrayMesh
static var _wildflower_mesh: ArrayMesh

static func clear_caches() -> void:
	_species_cache.clear()
	_bush_mesh = null
	_far_bush_mesh = null
	_far_bamboo_mesh = null
	_wildflower_mesh = null

# Keep the branch tips, crown lobes and palette of the close tree. Baking both
# resolutions together must not consume extra random numbers in the species RNG.
class BranchBatch extends Batch:
	var distant := Batch.new()

	func pole(a: Vector3, b: Vector3, r0: float, r1: float, tint: Color, sides := 7) -> void:
		super.pole(a, b, r0, r1, tint, sides)
		if r0 > 0.05: # Omit fine roots.
			distant.pole(a, b, r0, r1, tint, 3)

class CrownBatch extends Batch:
	var distant := Batch.new()

static func _crown_lobe(batch: Batch, center: Vector3, radii: Vector3, dark: Color, mid: Color, light: Color, tier: float) -> void:
	# Irregular rim with a sunlit shoulder over a darker, narrower underside.
	var top := center + Vector3.UP * radii.y
	var bottom := center - Vector3.UP * radii.y
	var rim := PackedVector3Array()
	var shoulder := PackedVector3Array()
	for i in 6:
		var angle := float(i) * TAU / 6.0 + center.x
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		rim.append(center + radii * (direction * (1.0 + 0.09 * sin(3.0 * angle)) + Vector3.UP * (0.19 * cos(3.0 * angle) - 0.12)))
		shoulder.append(center + radii * (direction * 0.72 + Vector3.UP * (0.60 + 0.10 * cos(2.0 * angle))))
	for i in 6:
		var j := (i + 1) % 6
		var exposure := clampf(0.45 + tier + (rim[i] - center).normalized().dot(SUN) * 0.42, 0.0, 1.0)
		var tint := dark.lerp(mid, smoothstep(0.0, 0.54, exposure)).lerp(light, smoothstep(0.46, 1.0, exposure))
		batch.triangle(bottom, rim[i], rim[j], dark.lerp(tint, 0.44))
		batch.quad(rim[i], shoulder[i], shoulder[j], rim[j], tint)
		batch.triangle(shoulder[i], top, shoulder[j], tint.lerp(light, 0.68))
		if i % 2 == 0:
			var tuft := rim[i] - center
			batch.triangle(rim[i].lerp(shoulder[i], 0.42), center + tuft * 1.23 + Vector3.UP * radii.y * 0.33,
				rim[i].lerp(rim[j], 0.48), tint.lerp(light, 0.35))

static func build_tree_batch(
	parent: Node3D,
	base_name: String,
	species: String,
	placements: Array[Dictionary],
	breeze: float = 0.72,
	reveal_player: bool = true,
	cast_shadows: bool = true,
	seasonal_canopy: bool = true,
	distant_parent: Node3D = null
) -> Array[MultiMeshInstance3D]:
	var created: Array[MultiMeshInstance3D] = []
	if placements.is_empty():
		return created
	var meshes := _get_species_meshes(species)
	if meshes.is_empty():
		return created

	var shader := load(FOLIAGE_SHADER_PATH) as Shader
	var wood_mat := ShaderMaterial.new()
	wood_mat.shader = shader
	wood_mat.set_shader_parameter("breeze", 0.0)
	wood_mat.set_shader_parameter("shadow_mix", 0.92)
	wood_mat.set_shader_parameter("reveal_player", reveal_player)

	var canopy_mat := ShaderMaterial.new()
	canopy_mat.shader = shader
	canopy_mat.set_shader_parameter("breeze", breeze)
	canopy_mat.set_shader_parameter("shadow_mix", 0.44)
	canopy_mat.set_shader_parameter("reveal_player", reveal_player)

	var transforms: Array[Transform3D] = []
	for pl in placements:
		transforms.append(_placement_transform(pl))

	var leaves_name := base_name + ("Canopy" if seasonal_canopy else "Leaves")
	created.append(_instances(parent, base_name + "Branches", meshes.wood, transforms, wood_mat, cast_shadows))
	created.append(_instances(parent, leaves_name, meshes.canopy, transforms, canopy_mat))
	if distant_parent:
		_instances(distant_parent, base_name + "Branches", meshes.far_wood, transforms, wood_mat)
		_instances(distant_parent, leaves_name, meshes.far_canopy, transforms, canopy_mat)
	return created

static func _placement_transform(pl: Dictionary, default_height := 5.0) -> Transform3D:
	var h := float(pl.get("h", default_height))
	var width := h * float(pl.get("xz_scale", 1.0))
	var angles := Vector3(pl.get("tilt_x", 0.0), pl.get("yaw", 0.0), pl.get("tilt_z", 0.0))
	return Transform3D(Basis.from_euler(angles).scaled(Vector3(width, h, width)), pl.pos)

static func _instances(parent: Node3D, node_name: String, mesh: Mesh, transforms: Array[Transform3D], mat: Material, shadows := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.material_override = mat
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

# Bamboo and flowering bushes have shorter, camera-based cutoffs than trees.
# Match the two bounds so both ranges measure from exactly the same point.
static func add_understory_lod(close: MultiMeshInstance3D, placements: Array[Dictionary], bamboo := false) -> void:
	if not close or placements.is_empty():
		return
	var mat := close.material_override as ShaderMaterial
	if bamboo:
		if not _far_bamboo_mesh:
			_far_bamboo_mesh = _bake_distant_bamboo()
		mat = ShaderMaterial.new()
		mat.shader = load(FOLIAGE_SHADER_PATH)
		mat.set_shader_parameter("shadow_mix", 0.5)
	var mesh := _far_bamboo_mesh if bamboo else _far_bush_mesh
	var transforms: Array[Transform3D] = []
	var bounds := AABB(placements[0].pos, Vector3.ZERO)
	for pl in placements:
		var xf := _placement_transform(pl, 1.0 if bamboo else 0.78)
		transforms.append(xf)
		# Both prototypes are normalized about their bottom center.
		bounds = bounds.merge(xf * AABB(Vector3(-0.75, -0.15, -0.75), Vector3(1.5, 1.35, 1.5)))
	var far := _instances(close.get_parent(), str(close.name) + "Far", mesh, transforms, mat)
	close.custom_aabb = bounds
	far.custom_aabb = bounds
	far.visibility_range_begin = close.visibility_range_end

static func _bake_distant_bamboo() -> ArrayMesh:
	var batch := Batch.new()
	for i in 6:
		var a := float(i) * 2.39996
		var axis := Vector3(cos(a), 0.0, sin(a))
		var height := 1.0 - 0.055 * i
		var tip := axis * (0.04 + i * 0.038) + Vector3.UP * height
		batch.pole(axis * 0.10, tip, 0.014, 0.006, Color("658749"), 3)
		_crown_lobe(batch, tip - Vector3.UP * 0.16, Vector3(0.19, 0.18, 0.17),
			Color("296147"), Color("62a23c"), Color("b2da64"), 0.12 - i * 0.04)
	return batch.surface.commit()

static func build_bush_batch(
	parent: Node3D,
	node_name: String,
	placements: Array[Dictionary],
	breeze: float = 0.34
) -> MultiMeshInstance3D:
	if placements.is_empty():
		return null
	if not _bush_mesh:
		_bush_mesh = _bake_flowering_bush()
	var mat := ShaderMaterial.new()
	mat.shader = load(FOLIAGE_SHADER_PATH) as Shader
	mat.set_shader_parameter("breeze", breeze)
	mat.set_shader_parameter("shadow_mix", 0.56)
	var transforms: Array[Transform3D] = []
	for pl in placements:
		transforms.append(_placement_transform(pl, 0.78))
	# The flower role preserves blossoms while recoloring the green leaves.
	var label := node_name if node_name.to_lower().contains("flower") else (node_name + "Flower")
	var mmi := _instances(parent, label, _bush_mesh, transforms, mat)
	mmi.visibility_range_end = 85.0
	return mmi

static func build_wildflower_batch(
	parent: Node3D,
	node_name: String,
	placements: Array[Dictionary],
	breeze: float = 0.42
) -> MultiMeshInstance3D:
	if placements.is_empty():
		return null
	if not _wildflower_mesh:
		_wildflower_mesh = _bake_wildflower_patch()
	var mat := ShaderMaterial.new()
	mat.shader = load(FOLIAGE_SHADER_PATH) as Shader
	mat.set_shader_parameter("breeze", breeze)
	mat.set_shader_parameter("shadow_mix", 0.48)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _wildflower_mesh
	mm.instance_count = placements.size()
	for i in range(placements.size()):
		var pl: Dictionary = placements[i]
		var pos: Vector3 = pl["pos"]
		var h: float = float(pl.get("h", 0.38))
		var yaw: float = float(pl.get("yaw", 0.0))
		var xz: float = float(pl.get("xz_scale", 1.0))
		var b := Basis(Vector3.UP, yaw).scaled(Vector3(h * xz, h, h * xz))
		mm.set_instance_transform(i, Transform3D(b, pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name if node_name.to_lower().contains("flower") else (node_name + "Flower")
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 48.0
	parent.add_child(mmi)
	return mmi

static func _bake_flowering_bush() -> ArrayMesh:
	# Airy Ghibli hydrangea-and-meadow-leaf shrub: crisp hand-painted leaf cards + dainty sky-blue & cream blossoms!
	var rng := RandomNumberGenerator.new()
	rng.seed = 41009
	var b := Batch.new()
	var far := Batch.new()
	var dark := Color("1d6652")
	var mid := Color("4ea843")
	var light := Color("b4df56")
	var hi := Color("f5f696")

	# 3 lush overlapping cushion mounds of crisp hand-painted leaves (compact, rounded, zero stray flat leaves)
	var mounds := [
		{"c": Vector3(0.0, 0.36, 0.0), "r": Vector3(0.56, 0.42, 0.54), "n": 54},
		{"c": Vector3(0.24, 0.27, 0.14), "r": Vector3(0.36, 0.28, 0.35), "n": 26},
		{"c": Vector3(-0.22, 0.26, -0.12), "r": Vector3(0.35, 0.28, 0.36), "n": 26},
	]
	for m in mounds:
		var mc: Vector3 = m["c"]
		var mr: Vector3 = m["r"]
		_crown_lobe(far, mc, mr, dark, mid, light, 0.0)
		var cnt: int = int(m["n"])
		for j in range(cnt):
			var up := lerpf(0.08, 0.98, (float(j) + 0.5) / float(cnt))
			var ang := float(j) * 2.39996 + rng.randf_range(-0.12, 0.12)
			var rad := sqrt(maxf(0.0, 1.0 - up * up))
			var n := Vector3(cos(ang) * rad, up, sin(ang) * rad)
			var base := mc + n * mr * rng.randf_range(0.45, 0.78)
			base.y = maxf(base.y, 0.06)
			var exp_val := clampf(0.35 + n.dot(SUN) * 0.42 + up * 0.32 + rng.randf_range(-0.07, 0.07), 0.0, 1.0)
			var col := dark.lerp(mid, smoothstep(0.0, 0.52, exp_val)).lerp(light, smoothstep(0.48, 1.0, exp_val))
			col = col.lerp(hi, maxf(0.0, exp_val - 0.72) * 0.85)
			var leaf_len := rng.randf_range(0.18, 0.27)
			var axis := (n + Vector3.UP * 0.24).normalized()
			var side := Vector3(-sin(ang), 0.16, cos(ang)).normalized() * (leaf_len * 0.36)
			b.leaf(base, base + axis * leaf_len, side, col)

	# 8 dainty hydrangea & cream blossom clusters nestled neatly around the rounded crown
	var flower_spots := [
		[Vector3(0.16, 0.68, 0.24), Color("6cb8f7"), Color("b7e4ff")],
		[Vector3(-0.28, 0.56, 0.22), Color("fff9dc"), Color("ffe58f")],
		[Vector3(0.38, 0.44, -0.05), Color("7ec4fa"), Color("cdeaff")],
		[Vector3(-0.12, 0.72, -0.18), Color("fff6d2"), Color("ffdf7e")],
		[Vector3(-0.36, 0.42, -0.18), Color("69b5f5"), Color("bde6ff")],
		[Vector3(0.08, 0.50, 0.46), Color("fff8de"), Color("ffe89a")],
		[Vector3(0.28, 0.60, -0.28), Color("79c0f8"), Color("c8e7ff")],
		[Vector3(-0.02, 0.76, 0.04), Color("7ec4fa"), Color("d6f0ff")],
	]
	for fs in flower_spots:
		var fc: Vector3 = fs[0]
		var fcol: Color = fs[1]
		var fhi: Color = fs[2]
		far.triangle(fc - Vector3.RIGHT * 0.12, fc + Vector3.UP * 0.10, fc + Vector3.FORWARD * 0.12, fcol)
		# 5 delicate miniature florets forming a crisp airy hydrangea pompom
		for k in range(5):
			var ka := float(k) * TAU / 5.0 + rng.randf_range(-0.2, 0.2)
			var floret := fc + Vector3(cos(ka) * 0.075, sin(float(k) * 1.9) * 0.045, sin(ka) * 0.075)
			for p in range(4):
				var pa := float(p) * PI * 0.5 + ka
				var dir := Vector3(cos(pa), 0.35, sin(pa)).normalized()
				var side := Vector3(-sin(pa), 0.0, cos(pa)) * 0.036
				b.leaf(floret, floret + dir * 0.088, side, fcol if p % 2 == 0 else fhi)

	_far_bush_mesh = far.surface.commit()
	return b.surface.commit()

static func _bake_wildflower_patch() -> ArrayMesh:
	# Light, airy painterly wildflower bouquet (slender green stems + crisp 5-petal daisies & bluebells)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41011
	var b := Batch.new()
	var palette := [
		[Color("fffdf2"), Color("ffd95e")], # White daisy + warm yellow center
		[Color("84c8ff"), Color("fff8cf")], # Sky bluebell
		[Color("ffe378"), Color("f4a63b")], # Buttercup gold
		[Color("fffaf0"), Color("ffc8d8")], # Cream-pink blossom
	]
	# Graceful low grass-leaf blades anchoring the flower patch
	for i in range(10):
		var a := float(i) * TAU / 10.0 + rng.randf_range(-0.18, 0.18)
		var r := rng.randf_range(0.08, 0.52)
		var root := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var tip := root + Vector3(cos(a) * 0.26, rng.randf_range(0.34, 0.56), sin(a) * 0.26)
		var side := Vector3(-sin(a), 0.0, cos(a)) * 0.055
		b.leaf(root, tip, side, Color("4da842").lerp(Color("9ed954"), rng.randf()))

	# 8 slender flower stems topped with crisp star-like blossoms
	for i in range(8):
		var a := float(i) * 2.39996 + 0.4
		var r := rng.randf_range(0.10, 0.62)
		var root := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var h := rng.randf_range(0.58, 0.98)
		var lean := Vector3(cos(a) * 0.14, h, sin(a) * 0.14)
		var head := root + lean
		var stem_side := Vector3(-sin(a), 0.0, cos(a)) * 0.018
		b.quad(root - stem_side, root + stem_side, head + stem_side * 0.6, head - stem_side * 0.6, Color("469c40"))

		var colors: Array = palette[i % palette.size()]
		var petal_col: Color = colors[0]
		var center_col: Color = colors[1]
		var petal_len := rng.randf_range(0.13, 0.18)
		for p in range(5):
			var pa := float(p) * TAU / 5.0 + a
			var dir := Vector3(cos(pa), 0.24, sin(pa)).normalized()
			var side := Vector3(-sin(pa), 0.0, cos(pa)) * (petal_len * 0.36)
			b.leaf(head, head + dir * petal_len, side, petal_col)
		# Bright warm pollen center dot
		b.box(head + Vector3.UP * 0.025, Vector3(0.06, 0.035, 0.06), center_col)

	return b.surface.commit()

static func _get_species_meshes(species: String) -> Dictionary:
	if _species_cache.has(species):
		return _species_cache[species]
	var data: Dictionary
	if species == "pine":
		data = _bake_pine()
	elif species == "maple":
		data = _bake_maple()
	elif species == "ancient":
		data = _bake_ancient()
	else:
		data = _bake_oak()
	_species_cache[species] = data
	return data

static func _commit_unit(wood: BranchBatch, canopy: CrownBatch, ref_height: float) -> Dictionary:
	# Normalize so every prototype tree is exactly 1.0m tall with base at y = 0.
	var inv := 1.0 / maxf(ref_height, 0.01)
	var wood_mesh := _scale_mesh(wood.surface.commit(), inv)
	var canopy_mesh := _scale_mesh(canopy.surface.commit(), inv)
	return {
		"wood": wood_mesh, "canopy": canopy_mesh,
		"far_wood": _scale_mesh(wood.distant.surface.commit(), inv),
		"far_canopy": _scale_mesh(canopy.distant.surface.commit(), inv),
	}

static func _scale_mesh(mesh: ArrayMesh, factor: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		for i in range(verts.size()):
			if i < norms.size():
				st.set_normal(norms[i])
			if i < cols.size():
				st.set_color(cols[i])
			st.add_vertex(verts[i] * factor)
	return st.commit()

static func _add_leaf_spray(
	canopy: CrownBatch,
	rng: RandomNumberGenerator,
	center: Vector3,
	radius: float,
	patches: int,
	shapes: Vector3,
	dark: Color,
	mid: Color,
	light: Color,
	tip_hi: Color,
	tier: float
) -> void:
	_crown_lobe(canopy.distant, center, shapes * radius, dark, mid, light, tier)
	var offset := rng.randf_range(-1.0, 1.0)
	for j in range(patches):
		var up := (float(j) + 0.5) * 2.0 / float(patches) - 1.0
		var angle := float(j) * 2.39996 + offset
		var radial := sqrt(maxf(0.0, 1.0 - up * up))
		var n := Vector3(cos(angle) * radial, up, sin(angle) * radial)
		var v := n * shapes * radius * rng.randf_range(0.74, 1.06)
		var p := center + v
		var exposure := clampf(0.40 + n.dot(SUN) * 0.44 + up * 0.25 + tier + rng.randf_range(-0.08, 0.08), 0.0, 1.0)
		var tint := dark.lerp(mid, smoothstep(-0.08, 0.54, exposure)).lerp(light, smoothstep(0.46, 1.0, exposure))
		var sc := radius * rng.randf_range(0.18, 0.30)
		var base := p - n * sc * 0.55
		for k in range(4):
			var a := float(k) * 1.5708 + angle
			var tangent := Vector3(cos(a), sin(a) * 0.62, sin(a) * 0.52)
			var axis := (tangent + n * 0.65 + Vector3.UP * 0.16).normalized()
			var side := Vector3(-sin(a), cos(a) * 0.70, cos(a) * 0.42) * sc * 0.42
			var col := tint.lerp(tip_hi, maxf(0.0, exposure - 0.68) * rng.randf() * 0.92)
			canopy.leaf(base, base + axis * sc * rng.randf_range(0.84, 1.28), side, col)

static func _bake_oak() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41001
	var wood := BranchBatch.new()
	var canopy := CrownBatch.new()
	var bark := Color("765848")
	var lean := Vector3(0.24, 0.0, 0.08)
	var knee := Vector3.UP * 0.72 + lean * 0.20
	var fork := Vector3.UP * 1.65 + lean
	var tip := fork + Vector3(-0.08, 1.25, 0.04)

	wood.pole(Vector3.DOWN * 0.15, knee, 0.28, 0.18, bark, 9)
	wood.pole(knee, fork, 0.19, 0.15, bark, 8)
	wood.pole(fork, tip, 0.15, 0.065, bark, 7)
	for j in range(6):
		var dir := Vector3(cos(float(j) * TAU / 6.0), -0.14, sin(float(j) * TAU / 6.0))
		wood.pole(dir * 0.55, knee - dir * 0.02, 0.035, 0.125, bark, 5)

	var dark := Color("1f6458")
	var mid := Color("58a83e")
	var light := Color("c6e454")
	var hi := Color("fff49c")
	for i in range(8):
		var angle := float(i) * 2.39996 + 0.35
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var h := 2.45 + 0.12 * float(i) + rng.randf_range(-0.12, 0.14)
		var reach := rng.randf_range(1.38, 1.88) * (1.0 - 0.44 * pow(float(i) / 8.0, 2.0))
		var end := dir * reach + Vector3.UP * h + lean
		var start := knee.lerp(fork, 0.70 + float(i) * 0.05) if i < 4 else fork.lerp(tip, float(i - 3) * 0.18)
		var elbow := start.lerp(end, 0.55) + Vector3.DOWN * 0.08 + dir * 0.10
		wood.pole(start, elbow, 0.082, 0.052, bark, 6)
		wood.pole(elbow, end, 0.052, 0.022, bark, 5)
		_add_leaf_spray(canopy, rng, end, rng.randf_range(0.88, 1.16), 44, Vector3(1.0, 0.54, 0.92), dark, mid, light, hi, (h - 2.7) * 0.22)
	_add_leaf_spray(canopy, rng, tip + Vector3.UP * 0.65, 1.15, 56, Vector3(1.05, 0.52, 0.96), dark, mid, light, hi, 0.28)
	return _commit_unit(wood, canopy, 4.75)

static func _bake_pine() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41002
	var wood := BranchBatch.new()
	var canopy := CrownBatch.new()
	var bark := Color("6e4e3d")
	# Graceful gently curved coastal sky-pine with 3 tiered cloud-like needle pads
	var p0 := Vector3.DOWN * 0.15
	var p1 := Vector3(0.12, 1.35, 0.06)
	var p2 := Vector3(-0.08, 2.95, 0.10)
	var p3 := Vector3(0.06, 4.55, -0.04)
	wood.pole(p0, p1, 0.23, 0.16, bark, 8)
	wood.pole(p1, p2, 0.16, 0.11, bark, 7)
	wood.pole(p2, p3, 0.11, 0.045, bark, 6)
	for j in range(5):
		var a := float(j) * TAU / 5.0
		wood.pole(Vector3(cos(a) * 0.45, -0.10, sin(a) * 0.45), p1 * 0.45, 0.03, 0.10, bark, 5)

	var dark := Color("19525e")
	var mid := Color("2e8368")
	var light := Color("76c774")
	var hi := Color("ccf29c")

	# 3 windswept horizontal tiers of airy painterly pine needle clusters
	var tiers := [
		{"y": 2.15, "r": 1.65, "count": 5, "pad": 0.86, "tier_lit": -0.04},
		{"y": 3.35, "r": 1.25, "count": 4, "pad": 0.78, "tier_lit": 0.12},
		{"y": 4.35, "r": 0.72, "count": 3, "pad": 0.68, "tier_lit": 0.24},
	]
	for t_idx in range(tiers.size()):
		var t: Dictionary = tiers[t_idx]
		var cnt: int = int(t["count"])
		for i in range(cnt):
			var a := float(i) * TAU / float(cnt) + float(t_idx) * 0.65
			var start := Vector3(0.0, float(t["y"]) - 0.35, 0.0)
			var end := Vector3(cos(a) * float(t["r"]), float(t["y"]) + rng.randf_range(-0.10, 0.14), sin(a) * float(t["r"]))
			wood.pole(start, end, 0.065, 0.025, bark, 5)
			_add_leaf_spray(canopy, rng, end, float(t["pad"]), 34, Vector3(1.15, 0.42, 1.05), dark, mid, light, hi, float(t["tier_lit"]))
	_add_leaf_spray(canopy, rng, p3 + Vector3.UP * 0.32, 0.86, 42, Vector3(1.08, 0.50, 1.02), dark, mid, light, hi, 0.32)
	return _commit_unit(wood, canopy, 5.45)

static func _bake_maple() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41003
	var wood := BranchBatch.new()
	var canopy := CrownBatch.new()
	var bark := Color("59423a")
	# Poetic curving Japanese onsen red maple with horizontal fan-like crimson-gold foliage layers
	var knee := Vector3(0.28, 0.88, -0.06)
	var fork := Vector3(0.45, 1.80, 0.05)
	var tip := Vector3(0.18, 2.95, 0.10)
	wood.pole(Vector3.DOWN * 0.15, knee, 0.22, 0.15, bark, 8)
	wood.pole(knee, fork, 0.15, 0.11, bark, 7)
	wood.pole(fork, tip, 0.11, 0.05, bark, 6)

	var dark := Color("7d2424")
	var mid := Color("d94f2b")
	var light := Color("f79a3e")
	var hi := Color("ffe382")
	for i in range(7):
		var a := float(i) * 2.39996 + 0.5
		var dir := Vector3(cos(a), 0.0, sin(a))
		var h := 2.25 + float(i) * 0.22
		var reach := rng.randf_range(1.25, 1.85) * (1.0 - 0.32 * float(i) / 7.0)
		var start := knee.lerp(tip, clampf(float(i) / 6.5, 0.25, 0.95))
		var end := Vector3(fork.x, 0.0, fork.z) + dir * reach + Vector3.UP * h
		wood.pole(start, end, 0.068, 0.022, bark, 5)
		_add_leaf_spray(canopy, rng, end, rng.randf_range(0.84, 1.12), 40, Vector3(1.18, 0.38, 1.08), dark, mid, light, hi, (h - 2.4) * 0.20)
	_add_leaf_spray(canopy, rng, tip + Vector3.UP * 0.55, 1.02, 46, Vector3(1.12, 0.42, 1.04), dark, mid, light, hi, 0.26)
	return _commit_unit(wood, canopy, 4.45)

static func _bake_ancient() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41004
	var wood := BranchBatch.new()
	var canopy := CrownBatch.new()
	var bark := Color("63483b")
	var moss_bark := Color("506b48")
	var lean := Vector3(0.18, 0.0, -0.10)
	var knee := Vector3.UP * 1.15 + lean * 0.25
	var fork := Vector3.UP * 2.55 + lean
	var tip := fork + Vector3(-0.08, 1.70, 0.06)

	wood.pole(Vector3.DOWN * 0.20, knee, 0.42, 0.28, moss_bark, 10)
	wood.pole(knee, fork, 0.29, 0.22, bark, 9)
	wood.pole(fork, tip, 0.22, 0.09, bark, 7)
	for j in range(7):
		var a := float(j) * TAU / 7.0
		var dir := Vector3(cos(a), -0.15, sin(a))
		wood.pole(dir * 0.85, knee - dir * 0.04, 0.05, 0.18, moss_bark, 5)

	var dark := Color("165558")
	var mid := Color("339459")
	var light := Color("8bd662")
	var hi := Color("e6f48e")
	for i in range(9):
		var a := float(i) * 2.39996 + 0.15
		var dir := Vector3(cos(a), 0.0, sin(a))
		var h := 3.45 + 0.18 * float(i)
		var reach := rng.randf_range(1.65, 2.25) * (1.0 - 0.40 * pow(float(i) / 9.0, 2.0))
		var start := knee.lerp(fork, 0.65 + float(i) * 0.06) if i < 5 else fork.lerp(tip, float(i - 4) * 0.20)
		var end := dir * reach + Vector3.UP * h + lean
		wood.pole(start, end, 0.10, 0.032, bark, 6)
		_add_leaf_spray(canopy, rng, end, rng.randf_range(1.05, 1.38), 46, Vector3(1.05, 0.52, 0.98), dark, mid, light, hi, (h - 3.6) * 0.18)
	_add_leaf_spray(canopy, rng, tip + Vector3.UP * 0.78, 1.38, 56, Vector3(1.08, 0.50, 1.00), dark, mid, light, hi, 0.28)
	return _commit_unit(wood, canopy, 6.25)

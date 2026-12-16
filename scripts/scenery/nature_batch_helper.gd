extends RefCounted
class_name NatureBatchHelper

## High-performance GPU MultiMesh instancer for styled nature GLB assets
## (trees, flowering bushes, bamboo groves, mossy boulders, wildflower patches).
## Renders dozens of detailed 2K-textured Ghibli nature assets per island in ONE draw call
## with gentle wind sway, automatic seasonal tinting, and bottom-center grounding.

const NATURE_SHADER_PATH := "res://shaders/ghibli_toon_nature.gdshader"
const GRASS_SHADER_PATH := "res://shaders/ghibli_grass.gdshader"

static var _mesh_cache: Dictionary = {} # res_path -> Dictionary {mesh, albedo_tex, albedo_color, base_xform, bounds}
static var _grass_tuft_mesh: Mesh
static var _field_meshes: Dictionary = {}

static func clear_caches() -> void:
	_mesh_cache.clear()
	_grass_tuft_mesh = null
	_field_meshes.clear()

static func get_unit_mesh_info(res_path: String, breeze: float = 0.0, nature_role: int = 0) -> Dictionary:
	var info := _load_asset_info(res_path)
	if info.is_empty():
		return {}
	return {
		"mesh": info["mesh"],
		"norm_xform": info["norm_xform"],
		"material": make_nature_material(res_path, breeze, nature_role, false),
	}

static func _load_asset_info(res_path: String) -> Dictionary:
	if _mesh_cache.has(res_path):
		return _mesh_cache[res_path]
	if not ResourceLoader.exists(res_path):
		return {}
	var packed := ResourceLoader.load(res_path) as PackedScene
	if not packed:
		return {}
	var inst := packed.instantiate() as Node3D
	if not inst:
		return {}

	var mi: MeshInstance3D = null
	var mi_xform := Transform3D.IDENTITY
	var stack: Array = [[inst, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var entry: Array = stack.pop_back()
		var n: Node = entry[0]
		var xf: Transform3D = entry[1]
		if n is Node3D and n != inst:
			xf = xf * (n as Node3D).transform
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			mi = n as MeshInstance3D
			mi_xform = xf
			break
		for c in n.get_children():
			stack.append([c, xf])

	if not mi or not mi.mesh:
		inst.free()
		return {}

	var mesh := mi.mesh
	var aabb := mi_xform * mesh.get_aabb()
	var orig_mat := mi.get_active_material(0)
	var albedo_tex: Texture2D = null
	var albedo_col := Color.WHITE
	if orig_mat is BaseMaterial3D:
		var bm := orig_mat as BaseMaterial3D
		albedo_tex = bm.albedo_texture
		albedo_col = bm.albedo_color

	var raw_h := maxf(aabb.size.y, 0.001)
	var cx := (aabb.position.x + aabb.end.x) * 0.5
	var cz := (aabb.position.z + aabb.end.z) * 0.5
	# Normalized unit-height (1.0m tall, bottom-center at origin) local transform for MultiMesh instances
	var inv_h := 1.0 / raw_h
	var norm_xform := Transform3D(
		Basis.from_scale(Vector3.ONE * inv_h),
		Vector3(-cx * inv_h, -aabb.position.y * inv_h, -cz * inv_h)
	) * mi_xform

	var info := {
		"mesh": mesh,
		"albedo_tex": albedo_tex,
		"albedo_color": albedo_col,
		"norm_xform": norm_xform,
		"raw_min_y": mesh.get_aabb().position.y,
		"raw_height": maxf(mesh.get_aabb().size.y, 0.001),
	}
	inst.free()
	_mesh_cache[res_path] = info
	return info

static func build_multimesh_batch(
	parent: Node3D,
	node_name: String,
	res_path: String,
	placements: Array[Dictionary],
	breeze: float = 0.35,
	nature_role: int = 1,
	reveal_player: bool = false,
	cast_shadows: bool = true,
	shadow_tint: Color = Color(0.46, 0.68, 0.84)
) -> MultiMeshInstance3D:
	if placements.is_empty():
		return null
	# Replace opaque AI-sculpted bush & wildflower blobs globally with crisp, airy painterly foliage!
	if res_path.contains("flowering_bush"):
		return preload("res://scripts/scenery/ghibli_tree_library.gd").build_bush_batch(parent, node_name, placements, maxf(breeze, 0.34))
	if res_path.contains("wildflower_patch"):
		return preload("res://scripts/scenery/ghibli_tree_library.gd").build_wildflower_batch(parent, node_name, placements, maxf(breeze, 0.42))
	var info := _load_asset_info(res_path)
	if info.is_empty():
		return null

	var shader := load(NATURE_SHADER_PATH) as Shader
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("albedo_color", info["albedo_color"])
	if info["albedo_tex"]:
		mat.set_shader_parameter("albedo_tex", info["albedo_tex"])
	mat.set_shader_parameter("shadow_tint", shadow_tint)
	mat.set_shader_parameter("shadow_strength", 0.45)
	mat.set_shader_parameter("breeze", breeze)
	mat.set_shader_parameter("model_min_y", info["raw_min_y"])
	mat.set_shader_parameter("model_height", info["raw_height"])
	mat.set_shader_parameter("nature_role", nature_role)
	mat.set_shader_parameter("reveal_player", reveal_player)

	var norm_xform: Transform3D = info["norm_xform"]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = info["mesh"]
	mm.instance_count = placements.size()
	for i in range(placements.size()):
		var pl: Dictionary = placements[i]
		var pos: Vector3 = pl["pos"]
		var h: float = float(pl.get("h", 1.0))
		var yaw: float = float(pl.get("yaw", 0.0))
		var tilt_x: float = float(pl.get("tilt_x", 0.0))
		var tilt_z: float = float(pl.get("tilt_z", 0.0))
		var xz_scale: float = float(pl.get("xz_scale", 1.0))
		var b := Basis.from_euler(Vector3(tilt_x, yaw, tilt_z)).scaled(Vector3(h * xz_scale, h, h * xz_scale))
		mm.set_instance_transform(i, Transform3D(b, pos) * norm_xform)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Hardware GPU distance culling for small high-count nature clusters
	if res_path.contains("wildflower"):
		mmi.visibility_range_end = 48.0
	elif res_path.contains("flowering_bush"):
		mmi.visibility_range_end = 85.0
	elif res_path.contains("boulder"):
		mmi.visibility_range_end = 105.0
	elif res_path.contains("bamboo"):
		mmi.visibility_range_end = 145.0
	parent.add_child(mmi)
	return mmi

static func make_nature_material(
	res_path: String,
	breeze: float = 0.35,
	nature_role: int = 1,
	reveal_player: bool = false,
	shadow_tint: Color = Color(0.46, 0.68, 0.84)
) -> ShaderMaterial:
	var info := _load_asset_info(res_path)
	if info.is_empty():
		return null
	var mat := ShaderMaterial.new()
	mat.shader = load(NATURE_SHADER_PATH) as Shader
	mat.set_shader_parameter("albedo_color", info["albedo_color"])
	if info["albedo_tex"]:
		mat.set_shader_parameter("albedo_tex", info["albedo_tex"])
	mat.set_shader_parameter("shadow_tint", shadow_tint)
	mat.set_shader_parameter("shadow_strength", 0.45)
	mat.set_shader_parameter("breeze", breeze)
	mat.set_shader_parameter("model_min_y", info["raw_min_y"])
	mat.set_shader_parameter("model_height", info["raw_height"])
	mat.set_shader_parameter("nature_role", nature_role)
	mat.set_shader_parameter("reveal_player", reveal_player)
	return mat

static func instantiate_nature_mesh(
	res_path: String,
	target_height: float,
	shared_mat: ShaderMaterial = null,
	xz_scale: float = 1.0
) -> MeshInstance3D:
	var info := _load_asset_info(res_path)
	if info.is_empty():
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = info["mesh"]
	mi.material_override = shared_mat if shared_mat else make_nature_material(res_path)
	var norm_xform: Transform3D = info["norm_xform"]
	var scale_b := Basis.from_scale(Vector3(target_height * xz_scale, target_height, target_height * xz_scale))
	mi.transform = Transform3D(scale_b, Vector3.ZERO) * norm_xform
	return mi

static func get_grass_tuft_mesh() -> Mesh:
	if _grass_tuft_mesh:
		return _grass_tuft_mesh
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade_defs := [
		{"ox": 0.14, "oz": 0.13, "ang": 14.0, "w": 0.044, "h": 0.30},
		{"ox": -0.15, "oz": -0.10, "ang": 170.0, "w": 0.046, "h": 0.25},
		{"ox": -0.09, "oz": 0.04, "ang": 10.0, "w": 0.070, "h": 0.36},
		{"ox": 0.08, "oz": -0.05, "ang": 68.0, "w": 0.064, "h": 0.32},
		{"ox": 0.01, "oz": 0.08, "ang": 130.0, "w": 0.058, "h": 0.28},
	]
	for bd in blade_defs:
		var rad := deg_to_rad(float(bd["ang"]))
		var bw := float(bd["w"])
		var dx := cos(rad) * bw
		var dz := sin(rad) * bw
		var ox := float(bd["ox"])
		var oz := float(bd["oz"])
		var h := float(bd["h"])
		gst.set_uv(Vector2(0.0, 1.0)); gst.add_vertex(Vector3(ox - dx, 0.0, oz - dz))
		gst.set_uv(Vector2(1.0, 1.0)); gst.add_vertex(Vector3(ox + dx, 0.0, oz + dz))
		gst.set_uv(Vector2(0.5, 0.0)); gst.add_vertex(Vector3(ox + 0.04, h, oz + 0.02))
	_grass_tuft_mesh = gst.commit()
	return _grass_tuft_mesh

# The outer meadows share one planting layout. Three wide brush strokes carry
# the skyline, with fine, differently angled blades filling in around the player.
static func _field_mesh(broad: bool) -> Mesh:
	if _field_meshes.has(broad):
		return _field_meshes[broad]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 3 if broad else 16
	for i in count:
		var angle := i * 2.39996
		var axis := Vector3(cos(angle), 0.0, sin(angle))
		var radius := 0.095 if broad else 0.38 * sqrt((i + 0.5) / count)
		var root := axis * radius - Vector3.UP * (0.07 if broad else 0.09)
		var width := 0.18 if broad else 0.036 + 0.015 * sin(i * 1.7)
		var side := Vector3(-axis.z, 0.0, axis.x) * width
		var tip := axis * (radius + 0.065) + Vector3.UP * (0.29 + 0.085 * cos(i * 1.92))
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(root - side)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(root + side)
		st.set_uv(Vector2(0.5, 0.0))
		st.add_vertex(tip)
	_field_meshes[broad] = st.commit()
	return _field_meshes[broad]

static func build_grass_carpet(
	parent: Node3D,
	node_name: String,
	transforms: Array[Transform3D],
	base_color: Color = Color(0.28, 0.64, 0.26),
	tip_color: Color = Color(0.68, 0.90, 0.36),
	cover_parent: Node3D = null
) -> MultiMeshInstance3D:
	if transforms.is_empty():
		return null
	var mat := ShaderMaterial.new()
	mat.shader = load(GRASS_SHADER_PATH) as Shader
	mat.set_shader_parameter("base_color", base_color)
	mat.set_shader_parameter("tip_color", tip_color)
	var mesh := get_grass_tuft_mesh() if not cover_parent else _field_mesh(false)
	if cover_parent:
		mat.set_shader_parameter("layered_field", true)
		var cover_mat := mat.duplicate() as ShaderMaterial
		cover_mat.set_shader_parameter("broad_strokes", true)
		_grass_instances(cover_parent, node_name + "Cover", transforms, _field_mesh(true), cover_mat)
	var fine := _grass_instances(parent, node_name, transforms, mesh, mat)
	# Allow for the full field radius beyond the per-tuft fade in the shader.
	fine.visibility_range_end = 130.0 if cover_parent else 62.0
	return fine

static func _grass_instances(parent: Node3D, node_name: String, transforms: Array[Transform3D], mesh: Mesh, mat: ShaderMaterial) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi

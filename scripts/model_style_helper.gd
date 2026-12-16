extends RefCounted
class_name ModelStyleHelper

const TOON_SHADER_PATH := "res://shaders/ghibli_toon.gdshader"

static var _bounds_cache: Dictionary[String, AABB] = {}
static var _material_cache: Dictionary = {}

static func clear_caches() -> void:
	_bounds_cache.clear()
	_material_cache.clear()

static func apply_distance_cull(node: Node, range_end: float, cast_shadow: bool = true) -> void:
	if node is GeometryInstance3D:
		var geometry := node as GeometryInstance3D
		geometry.visibility_range_end = range_end
		if not cast_shadow:
			geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		apply_distance_cull(child, range_end, cast_shadow)

static func instantiate_styled_glb(
	res_path: String, target_height: float,
	shadow_tint: Color = Color(0.46, 0.68, 0.84), unique_material: bool = false
) -> Node3D:
	if not ResourceLoader.exists(res_path):
		return null
	var packed := ResourceLoader.load(res_path) as PackedScene
	if not packed:
		return null
	var instance := packed.instantiate() as Node3D
	if not instance:
		return null

	var toon_shader := load(TOON_SHADER_PATH) as Shader
	if toon_shader:
		# Buildings receive per-door lights and pigments. Characters and residents
		# also retune their own shading after instantiation.
		var materials: Array[ShaderMaterial] = []
		if not unique_material and res_path.get_base_dir() in [
			"res://assets/models/props", "res://assets/models/animals", "res://assets/models/nature"
		]:
			var key := [res_path, shadow_tint]
			materials = _material_cache.get_or_add(key, materials)
		_apply_surfaces(instance, toon_shader, shadow_tint, materials, 0)

	# Wrap in a normalized pivot so bottom sits cleanly at y = 0 and total height matches target_height
	var wrapper := Node3D.new()
	wrapper.add_child(instance)
	if not _bounds_cache.has(res_path):
		_bounds_cache[res_path] = _compute_local_aabb(instance)
	var bounds := _bounds_cache[res_path]
	if bounds.size.y > 0.001:
		var scale_factor := target_height / bounds.size.y
		instance.scale = Vector3.ONE * scale_factor
		var center_x := (bounds.position.x + bounds.end.x) * 0.5
		var center_z := (bounds.position.z + bounds.end.z) * 0.5
		instance.position = Vector3(-center_x * scale_factor, -bounds.position.y * scale_factor, -center_z * scale_factor)

	return wrapper

static func apply_ghibli_toon(root: Node, toon_shader: Shader, shadow_tint: Color = Color(0.46, 0.68, 0.84)) -> void:
	_apply_surfaces(root, toon_shader, shadow_tint, [], 0)

# Flatten the packed scene in child order so two meshes with surface 0 never
# share a texture accidentally. Each scene and exact tint has its own array.
static func _apply_surfaces(
	root: Node, toon_shader: Shader, shadow_tint: Color,
	materials: Array[ShaderMaterial], slot: int
) -> int:
	if root is MeshInstance3D and root.mesh:
		var mi := root as MeshInstance3D
		for surf_idx in mi.mesh.get_surface_count():
			if slot == materials.size():
				var orig_mat := mi.get_active_material(surf_idx)
				var sm := ShaderMaterial.new()
				sm.shader = toon_shader
				sm.set_shader_parameter("shadow_tint", shadow_tint)
				sm.set_shader_parameter("shadow_strength", 0.48)
				sm.set_shader_parameter("shade_threshold", 0.05)
				sm.set_shader_parameter("shade_softness", 0.16)
				sm.set_shader_parameter("rim_amount", 0.24)
				if orig_mat is BaseMaterial3D:
					var bm := orig_mat as BaseMaterial3D
					sm.set_shader_parameter("albedo_color", bm.albedo_color)
					if bm.albedo_texture:
						sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
				materials.append(sm)
			mi.set_surface_override_material(surf_idx, materials[slot])
			slot += 1
	for child in root.get_children():
		slot = _apply_surfaces(child, toon_shader, shadow_tint, materials, slot)
	return slot

static func find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in root.get_children():
		var found := find_animation_player(child)
		if found:
			return found
	return null

static func _compute_local_aabb(root: Node3D) -> AABB:
	var has_bounds := false
	var acc := AABB()
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while stack.size() > 0:
		var entry: Array = stack.pop_back()
		var node: Node = entry[0]
		var xform: Transform3D = entry[1]
		if node is Node3D and node != root:
			xform = xform * (node as Node3D).transform
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.mesh:
				var maabb := xform * mi.mesh.get_aabb()
				if not has_bounds:
					acc = maabb
					has_bounds = true
				else:
					acc = acc.merge(maabb)
		for child in node.get_children():
			stack.append([child, xform])
	return acc

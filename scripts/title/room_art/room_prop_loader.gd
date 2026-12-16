extends RefCounted

## Safe, grounded loader for GLB interior props (cabinet, chair, lemon tree).
## Aligns model front (+X in source GLBs -> +Z via front_yaw_deg = -90), normalizes bottom
## strictly to y = 0, centers XZ, clamps post-rotation footprint to prevent wall/neighbor
## clipping, and preserves original albedo textures under the room's multi-light interior shader.

static func instantiate_prop(
	res_path: String,
	target_height: float,
	max_width: float,
	max_depth: float,
	interior_shader: Shader,
	front_yaw_deg: float = -90.0,
	rim_amount: float = 0.22,
	sheen_strength: float = 0.06,
	stretch_xz: Vector2 = Vector2.ONE,
	front_bounce: float = 0.38
) -> Node3D:
	if not ResourceLoader.exists(res_path):
		return null
	var packed := ResourceLoader.load(res_path) as PackedScene
	if not packed:
		return null
	var instance := packed.instantiate() as Node3D
	if not instance:
		return null

	if interior_shader:
		_apply_interior_shader(instance, interior_shader, rim_amount, sheen_strength, front_bounce)

	# First normalize raw instance bottom=0 and XZ-centered inside a front-aligned inner pivot,
	# then rotate inner pivot by front_yaw_deg (-90 deg turns source +X front to +Z).
	var inner := Node3D.new()
	inner.add_child(instance)
	var wrapper := Node3D.new()
	wrapper.add_child(inner)

	var bounds := _compute_local_aabb(instance)
	if bounds.size.y > 0.001:
		var swap_xz := absf(fmod(absf(front_yaw_deg), 180.0) - 90.0) < 20.0
		var post_w := bounds.size.z if swap_xz else bounds.size.x
		var post_d := bounds.size.x if swap_xz else bounds.size.z
		var scale_factor := target_height / bounds.size.y
		if max_width > 0.0 and post_w * scale_factor > max_width:
			scale_factor = minf(scale_factor, max_width / post_w)
		if max_depth > 0.0 and post_d * scale_factor > max_depth:
			scale_factor = minf(scale_factor, max_depth / post_d)
		instance.scale = Vector3.ONE * scale_factor
		var cx := (bounds.position.x + bounds.end.x) * 0.5
		var cz := (bounds.position.z + bounds.end.z) * 0.5
		instance.position = Vector3(-cx * scale_factor, -bounds.position.y * scale_factor, -cz * scale_factor)

	inner.rotation_degrees.y = front_yaw_deg
	if stretch_xz != Vector2.ONE:
		wrapper.scale = Vector3(stretch_xz.x, 1.0, stretch_xz.y)
	return wrapper

static func _apply_interior_shader(
	node: Node,
	shader: Shader,
	rim_amount: float,
	sheen_strength: float,
	front_bounce: float = 0.38
) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for surf_idx in range(mi.mesh.get_surface_count()):
				var orig := mi.get_active_material(surf_idx)
				var sm := ShaderMaterial.new()
				sm.shader = shader
				sm.set_shader_parameter("use_vertex_color", 0.0)
				sm.set_shader_parameter("wood_strength", 0.0)
				sm.set_shader_parameter("plaster_strength", 0.0)
				sm.set_shader_parameter("shade_threshold", 0.04)
				sm.set_shader_parameter("shade_softness", 0.22)
				sm.set_shader_parameter("rim_amount", rim_amount)
				sm.set_shader_parameter("front_bounce", front_bounce)
				sm.set_shader_parameter("sheen_strength", sheen_strength)
				sm.set_shader_parameter("ao_light_affect", 0.28)
				if orig is BaseMaterial3D:
					var bm := orig as BaseMaterial3D
					sm.set_shader_parameter("albedo_color", bm.albedo_color)
					if bm.albedo_texture:
						sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
				elif orig is ShaderMaterial:
					var pm := orig as ShaderMaterial
					var col = pm.get_shader_parameter("albedo_color")
					if col is Color:
						sm.set_shader_parameter("albedo_color", col)
					var tex = pm.get_shader_parameter("albedo_tex")
					if tex is Texture2D:
						sm.set_shader_parameter("albedo_tex", tex)
				mi.set_surface_override_material(surf_idx, sm)
	for child in node.get_children():
		_apply_interior_shader(child, shader, rim_amount, sheen_strength, front_bounce)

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

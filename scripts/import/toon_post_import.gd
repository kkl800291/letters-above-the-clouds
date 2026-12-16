@tool
extends EditorScenePostImport

const TOON_SHADER_PATH := "res://shaders/ghibli_toon.gdshader"

func _post_import(scene: Node) -> Object:
	var toon_shader := load(TOON_SHADER_PATH) as Shader
	if toon_shader:
		_apply_toon_recursive(scene, toon_shader)
	return scene

func _apply_toon_recursive(node: Node, toon_shader: Shader) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for surf_idx in range(mi.mesh.get_surface_count()):
				var orig_mat := mi.get_active_material(surf_idx)
				var sm := ShaderMaterial.new()
				sm.shader = toon_shader
				sm.set_shader_parameter("shadow_tint", Color(0.46, 0.68, 0.84, 1.0))
				sm.set_shader_parameter("shadow_strength", 0.50)
				sm.set_shader_parameter("rim_amount", 0.24)
				if orig_mat is BaseMaterial3D:
					var bm := orig_mat as BaseMaterial3D
					sm.set_shader_parameter("albedo_color", bm.albedo_color)
					if bm.albedo_texture:
						sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
				mi.set_surface_override_material(surf_idx, sm)
	for child in node.get_children():
		_apply_toon_recursive(child, toon_shader)

extends RefCounted
const Batch := preload("res://scripts/scenery/paint_batch.gd")
const BIRD_FLAP_SHADER := preload("res://shaders/bird_wing_flap.gdshader")
const SEAGULL_BEAK_YAW_DEG := 52.6 # Measured wingtip axis 52.54 deg -> aligns beak strictly to local -Z

static func mist(parent: Node3D, pos: Vector3, size: Vector2, strength: float, offset: float) -> void:
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/mist.gdshader")
	mat.set_shader_parameter("mist_strength",strength)
	mat.set_shader_parameter("offset",offset)
	sheet.mesh = quad
	sheet.position = pos
	sheet.rotation_degrees.x = -18.0
	sheet.material_override = mat
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sheet)

static func spray(land: Node3D, lip: Vector3) -> void:
	var spray := GPUParticles3D.new()
	spray.name = "WaterfallSpray"
	spray.position = lip
	spray.amount = 220
	spray.lifetime = 1.34
	spray.preprocess = 1.36
	spray.visibility_aabb = AABB(Vector3(-5,-11,-2.5),Vector3(6,13,6))
	var jets := ParticleProcessMaterial.new()
	jets.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	jets.emission_box_extents = Vector3(0.15,0.16,0.88)
	jets.direction = Vector3(-1,0.09,0.54)
	jets.spread = 16.0
	jets.gravity = Vector3(0,-12.0,0)
	jets.initial_velocity_min = 1.92
	jets.initial_velocity_max = 3.84
	jets.scale_min = 0.23
	jets.scale_max = 1.0
	spray.process_material = jets
	var sparkle := QuadMesh.new()
	sparkle.size = Vector2(0.042,0.065)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color("ecffff")
	sparkle.material = mat
	spray.draw_pass_1 = sparkle
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	land.add_child(spray)

static func apply_bird_flap_shader(node: Node, shadow_tint: Color = Color(0.50, 0.72, 0.88)) -> Array[ShaderMaterial]:
	var mats: Array[ShaderMaterial] = []
	if not node:
		return mats
	_collect_and_apply_flap(node, shadow_tint, mats)
	node.set_meta("bird_flap_mats", mats)
	return mats

static func _collect_and_apply_flap(node: Node, shadow_tint: Color, out_mats: Array[ShaderMaterial]) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for surf_idx in range(mi.mesh.get_surface_count()):
				var orig_mat := mi.get_active_material(surf_idx)
				var sm := ShaderMaterial.new()
				sm.shader = BIRD_FLAP_SHADER
				sm.set_shader_parameter("shadow_tint", shadow_tint)
				sm.set_shader_parameter("shadow_strength", 0.44)
				sm.set_shader_parameter("shade_threshold", 0.05)
				sm.set_shader_parameter("shade_softness", 0.16)
				sm.set_shader_parameter("rim_amount", 0.28)
				sm.set_shader_parameter("self_shadow_soften", 0.38)
				if orig_mat is ShaderMaterial:
					var orig_sm := orig_mat as ShaderMaterial
					var ac: Variant = orig_sm.get_shader_parameter("albedo_color")
					if ac is Color:
						sm.set_shader_parameter("albedo_color", ac)
					var at: Variant = orig_sm.get_shader_parameter("albedo_tex")
					if at is Texture2D:
						sm.set_shader_parameter("albedo_tex", at)
				elif orig_mat is BaseMaterial3D:
					var bm := orig_mat as BaseMaterial3D
					sm.set_shader_parameter("albedo_color", bm.albedo_color)
					if bm.albedo_texture:
						sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
				sm.set_shader_parameter("flap_phase", 0.0)
				sm.set_shader_parameter("flap_amp", 0.0)
				sm.set_shader_parameter("wing_dihedral", 0.0)
				sm.set_shader_parameter("wing_sweep", 0.0)
				sm.set_shader_parameter("wing_fold", 0.0)
				sm.set_shader_parameter("body_bob", 0.0)
				mi.set_surface_override_material(surf_idx, sm)
				out_mats.append(sm)
	for child in node.get_children():
		_collect_and_apply_flap(child, shadow_tint, out_mats)

static func set_bird_wing_state(node: Node, flap_phase: float, flap_amp: float, wing_dihedral: float = 0.0, body_bob: float = 0.0, wing_sweep: float = 0.0, wing_fold: float = 0.0) -> void:
	if not node:
		return
	var mats: Array = node.get_meta("bird_flap_mats", [])
	if not mats.is_empty():
		for item in mats:
			var sm := item as ShaderMaterial
			if sm:
				sm.set_shader_parameter("flap_phase", flap_phase)
				sm.set_shader_parameter("flap_amp", flap_amp)
				sm.set_shader_parameter("wing_dihedral", wing_dihedral)
				sm.set_shader_parameter("body_bob", body_bob)
				sm.set_shader_parameter("wing_sweep", wing_sweep)
				sm.set_shader_parameter("wing_fold", wing_fold)
		return
	# Fallback procedural wing animation when seagull.glb is unavailable
	var wl := node.get_node_or_null("WingL") as Node3D
	var wr := node.get_node_or_null("WingR") as Node3D
	if wl and wr:
		var ang := lerpf(wing_dihedral * 0.32 + sin(flap_phase) * flap_amp * 0.52, -0.78, wing_fold)
		wl.rotation.z = ang
		wr.rotation.z = -ang

static func bird(material: Material = null, target_height: float = 0.78) -> Node3D:
	var gull := Node3D.new()
	var glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/animals/seagull.glb", target_height, Color(0.54, 0.74, 0.90))
	if glb:
		glb.name = "StyledSeagull"
		glb.position = Vector3(0.0, -target_height * 0.36, 0.0)
		glb.rotation_degrees.y = SEAGULL_BEAK_YAW_DEG # Align soaring beak cleanly toward local -Z (look_at forward)
		gull.add_child(glb)
		gull.set_meta("styled_gull", true)
		gull.set_meta("flight_offset_y", glb.position.y)
		apply_bird_flap_shader(gull, Color(0.50, 0.72, 0.88))
		return gull
	var white := Color("fffef6")
	var body := Batch.new()
	body.pole(Vector3(0,0,-0.19),Vector3(0,0,0.21),0.066,0.024,white,6)
	body.pole(Vector3(0,0,-0.18),Vector3(0,0,-0.29),0.05,0.005,Color("f7bb57"),5)
	body.triangle(Vector3(0,0,0.06),Vector3(-0.105,0.046,0.28),Vector3(0.105,0.046,0.28),white)
	body.finish(gull,"Body",material,false)
	for side in [-1.0,1.0]:
		var wing := Batch.new()
		var base := Vector3(0,0.013,-0.105)
		var joint := Vector3(side*0.29,0.14,-0.097)
		var trailing := Vector3(side*0.32,0.11,0.092)
		wing.quad(base,joint,trailing,Vector3(0,0,0.13),white)
		var tip := Vector3(side*0.70,0.078,0.162)
		wing.triangle(joint,tip,trailing,white)
		wing.triangle(joint.lerp(tip,0.79),tip,trailing.lerp(tip,0.73),Color("b0c5d0"))
		wing.finish(gull,"WingL" if side<0.0 else "WingR",material,false)
	return gull

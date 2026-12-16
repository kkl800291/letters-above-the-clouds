extends RefCounted

## Original articulated stylized cartoon character builder & animator for the 3 island residents.
## Used cleanly whenever a character GLB is absent or blocked — each resident has an unmistakable
## silhouette, palette, height, clothing details, facial features, and full limb articulation.
## Local orientation: faces +Z, feet planted strictly at y = 0.0, zero collision shapes.

const TOON_SHADER_PATH := "res://shaders/ghibli_toon.gdshader"

class ArticulatedRig:
	var root: Node3D
	var hips: Node3D
	var torso: Node3D
	var head: Node3D
	var l_arm: Node3D
	var l_forearm: Node3D
	var r_arm: Node3D
	var r_forearm: Node3D
	var l_leg: Node3D
	var l_shin: Node3D
	var r_leg: Node3D
	var r_shin: Node3D
	var base_hip_y: float = 0.62
	var resident_id: String = "granny"
	var walk_phase: float = 0.0
	var base_stride_len: float = 0.44

static func build(id: String, target_height: float) -> ArticulatedRig:
	var toon := load(TOON_SHADER_PATH) as Shader
	var rig := ArticulatedRig.new()
	rig.resident_id = id
	rig.root = Node3D.new()
	rig.root.name = "CraftResident_" + id

	var builder := Node3D.new()
	builder.name = "NormalizedPivot"
	rig.root.add_child(builder)

	match id:
		"granny":
			_build_granny(rig, builder, toon)
		"wright":
			_build_wright(rig, builder, toon)
		_:
			_build_keeper(rig, builder, toon)

	# Normalize total height strictly to target_height and plant lowest sole at exact y = 0.0
	var bounds := _compute_aabb(builder)
	if bounds.size.y > 0.001:
		var scale_f := target_height / bounds.size.y
		builder.scale = Vector3.ONE * scale_f
		builder.position = Vector3(0.0, -bounds.position.y * scale_f, 0.0)
	rig.base_hip_y = rig.hips.position.y
	return rig

static func animate(
	rig: ArticulatedRig,
	delta: float,
	anim_time: float,
	walk_w: float,
	talk_w: float,
	att_w: float,
	period: int,
	walk_speed: float
) -> void:
	if not rig or not is_instance_valid(rig.hips):
		return
	var calm := 0.72 if period == 3 else (0.90 if period == 2 else 1.0)
	var stand_w := 1.0 - clampf(walk_w, 0.0, 1.0)

	# Advance stepping cycle proportional to real walk speed to avoid foot sliding
	if walk_w > 0.01:
		var cadence := (walk_speed / maxf(rig.base_stride_len, 0.25)) * PI
		rig.walk_phase = fmod(rig.walk_phase + delta * cadence * maxf(walk_w, 0.35), TAU)
	else:
		# Smoothly return phase toward neutral stance when stopping
		var nearest := roundf(rig.walk_phase / PI) * PI
		rig.walk_phase = lerpf(rig.walk_phase, nearest, minf(1.0, delta * 6.5))

	var stride := sin(rig.walk_phase) * walk_w
	var lift_l := maxf(0.0, cos(rig.walk_phase)) * walk_w
	var lift_r := maxf(0.0, -cos(rig.walk_phase)) * walk_w
	var step_bob := absf(sin(rig.walk_phase)) * 0.024 * walk_w
	var breath := sin(anim_time * (1.6 if rig.resident_id == "granny" else 1.8)) * calm

	# Hips: keep grounded (never sink below y=0; subtle step bounce + weight shift)
	rig.hips.position.y = rig.base_hip_y + step_bob + breath * 0.006 * stand_w
	rig.hips.rotation = Vector3(
		0.03 * walk_w,
		sin(rig.walk_phase) * 0.07 * walk_w,
		cos(rig.walk_phase) * 0.03 * walk_w + sin(anim_time * 0.7) * 0.018 * stand_w * calm
	)

	# Legs & knees (planted cleanly in idle, natural knee bend on swing)
	var leg_amp := 0.42 if rig.resident_id == "granny" else (0.50 if rig.resident_id == "wright" else 0.46)
	rig.l_leg.rotation = Vector3(-stride * leg_amp, 0.0, 0.0)
	rig.r_leg.rotation = Vector3(stride * leg_amp, 0.0, 0.0)
	rig.l_shin.rotation = Vector3(lift_l * 0.56, 0.0, 0.0)
	rig.r_shin.rotation = Vector3(lift_r * 0.56, 0.0, 0.0)

	# Torso posture
	var base_stoop := 0.06 if rig.resident_id == "granny" else (0.04 if rig.resident_id == "keeper" else 0.0)
	var talk_sway := sin(anim_time * 2.1) * 0.05 * talk_w
	rig.torso.rotation = Vector3(
		base_stoop + breath * 0.022 * stand_w + walk_w * 0.05 + talk_w * 0.04,
		-stride * 0.09 + talk_sway,
		sin(anim_time * 0.65) * 0.025 * stand_w * calm
	)

	# Head: attentive tilt, conversational nods, calm ambient glance
	var idle_yaw := sin(anim_time * 0.55) * 0.16 * stand_w * (1.0 - att_w * 0.85) * (1.0 - talk_w * 0.85) * calm
	var talk_nod := sin(anim_time * (3.5 if rig.resident_id == "granny" else 2.9)) * 0.13 * talk_w
	var att_tilt := (0.08 if rig.resident_id == "granny" else (-0.07 if rig.resident_id == "keeper" else 0.05)) * att_w
	rig.head.rotation = Vector3(
		-0.03 * stand_w + talk_nod - 0.04 * att_w,
		idle_yaw + sin(anim_time * 1.7) * 0.08 * talk_w,
		att_tilt + sin(anim_time * 1.3) * 0.05 * talk_w
	)

	# Arms: relaxed natural hang in idle (never T/A-pose), counter-swing in walk, expressive gestures in talk
	var arm_swing := stride * (0.44 if rig.resident_id == "wright" else 0.36)
	var g_w := sin(anim_time * 2.9)
	var g_c := cos(anim_time * 2.3)

	var l_arm_x := arm_swing + 0.04 * stand_w
	var r_arm_x := -arm_swing + 0.04 * stand_w
	var l_arm_z := 0.10 + breath * 0.015
	var r_arm_z := -0.10 - breath * 0.015
	var l_fore_x := -0.16 - maxf(0.0, -arm_swing) * 0.35
	var r_fore_x := -0.16 - maxf(0.0, arm_swing) * 0.35

	if talk_w > 0.01 or att_w > 0.01:
		var tw := talk_w * stand_w
		var aw := att_w * stand_w
		if rig.resident_id == "granny":
			l_arm_x -= (0.46 + 0.12 * g_w) * tw + 0.16 * aw
			r_arm_x -= (0.50 - 0.12 * g_w) * tw + 0.16 * aw
			l_fore_x -= (0.62 + 0.16 * g_c) * tw + 0.22 * aw
			r_fore_x -= (0.62 - 0.16 * g_c) * tw + 0.22 * aw
		elif rig.resident_id == "wright":
			r_arm_x -= (0.62 + 0.20 * g_w) * tw + 0.14 * aw
			r_fore_x -= (0.68 + 0.24 * g_c) * tw + 0.18 * aw
			l_arm_x -= 0.12 * tw
			l_fore_x -= 0.34 * (tw + aw * 0.4)
		else:
			l_arm_x -= (0.48 + 0.16 * g_c) * tw + 0.18 * aw
			l_fore_x -= (0.56 + 0.18 * g_w) * tw + 0.20 * aw
			r_arm_x -= 0.18 * tw
			r_fore_x -= 0.38 * tw

	rig.l_arm.rotation = Vector3(l_arm_x, 0.0, l_arm_z)
	rig.r_arm.rotation = Vector3(r_arm_x, 0.0, r_arm_z)
	rig.l_forearm.rotation = Vector3(l_fore_x, 0.0, 0.0)
	rig.r_forearm.rotation = Vector3(r_fore_x, 0.0, 0.0)

static func _toon_mat(toon: Shader, col: Color, shadow: Color = Color(0.54, 0.68, 0.84)) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = toon
	sm.set_shader_parameter("albedo_color", col)
	sm.set_shader_parameter("shadow_tint", shadow)
	sm.set_shader_parameter("shadow_strength", 0.44)
	sm.set_shader_parameter("shade_threshold", 0.04)
	sm.set_shader_parameter("shade_softness", 0.20)
	sm.set_shader_parameter("rim_amount", 0.26)
	return sm

static func _mesh(parent: Node3D, m: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi

static func _cyl(top_r: float, bot_r: float, h: float, segs: int = 14) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = h
	c.radial_segments = segs
	return c

static func _cap(r: float, h: float, segs: int = 12) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = segs
	return c

static func _sph(r: float, h: float = -1.0, segs: int = 16) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h if h > 0.0 else r * 2.0
	s.radial_segments = segs
	s.rings = 10
	return s

static func _box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b

static func _add_face(head: Node3D, head_r: float, toon: Shader, eye_col: Color, cheek_col: Color, brow_col: Color) -> void:
	var eye_m := _toon_mat(toon, eye_col)
	var shine_m := _toon_mat(toon, Color("fffdf8"))
	var cheek_m := _toon_mat(toon, cheek_col)
	var brow_m := _toon_mat(toon, brow_col)
	for s in [-1.0, 1.0]:
		_mesh(head, _sph(0.022, 0.048, 10), eye_m, Vector3(s * 0.068, 0.015, head_r * 0.90))
		_mesh(head, _sph(0.008, 0.016, 8), shine_m, Vector3(s * 0.064, 0.024, head_r * 0.98))
		_mesh(head, _sph(0.026, 0.032, 10), cheek_m, Vector3(s * 0.095, -0.024, head_r * 0.84), Vector3.ZERO, Vector3(1.1, 0.72, 0.45))
		_mesh(head, _box(Vector3(0.048, 0.014, 0.014)), brow_m, Vector3(s * 0.068, 0.062, head_r * 0.88), Vector3(0.0, 0.0, -s * 6.0))
	# Warm little nose
	var nose_m := _toon_mat(toon, Color("f3be9e"))
	_mesh(head, _sph(0.022, 0.040, 10), nose_m, Vector3(0.0, -0.008, head_r * 0.96))

static func _build_limbs(
	rig: ArticulatedRig,
	hip_w: float,
	leg_len: float,
	leg_r: float,
	shoulder_w: float,
	shoulder_y: float,
	arm_len: float,
	arm_r: float,
	trouser_mat: Material,
	shoe_mat: Material,
	sleeve_mat: Material,
	forearm_mat: Material,
	skin_mat: Material
) -> void:
	var thigh_h := leg_len * 0.50
	var shin_h := leg_len * 0.42
	for idx in 2:
		var s := -1.0 if idx == 0 else 1.0
		var leg := Node3D.new()
		leg.position = Vector3(s * hip_w, 0.0, 0.0)
		rig.hips.add_child(leg)
		_mesh(leg, _cap(leg_r, thigh_h), trouser_mat, Vector3(0.0, -thigh_h * 0.48, 0.0))

		var shin := Node3D.new()
		shin.position = Vector3(0.0, -thigh_h * 0.88, 0.0)
		leg.add_child(shin)
		_mesh(shin, _cap(leg_r * 0.88, shin_h), trouser_mat, Vector3(0.0, -shin_h * 0.45, 0.0))
		# Shoe planted cleanly at bottom
		_mesh(shin, _box(Vector3(leg_r * 2.1, 0.095, leg_r * 3.1)), shoe_mat, Vector3(0.0, -shin_h * 0.92, 0.035))
		if idx == 0:
			rig.l_leg = leg
			rig.l_shin = shin
		else:
			rig.r_leg = leg
			rig.r_shin = shin

	var upper_h := arm_len * 0.52
	var fore_h := arm_len * 0.46
	for idx in 2:
		var s := -1.0 if idx == 0 else 1.0
		var arm := Node3D.new()
		arm.position = Vector3(s * shoulder_w, shoulder_y, 0.0)
		rig.torso.add_child(arm)
		_mesh(arm, _cap(arm_r, upper_h), sleeve_mat, Vector3(0.0, -upper_h * 0.45, 0.0))

		var fore := Node3D.new()
		fore.position = Vector3(0.0, -upper_h * 0.86, 0.0)
		arm.add_child(fore)
		_mesh(fore, _cap(arm_r * 0.86, fore_h), forearm_mat, Vector3(0.0, -fore_h * 0.45, 0.0))
		_mesh(fore, _sph(arm_r * 0.95), skin_mat, Vector3(0.0, -fore_h * 0.92, 0.0))
		if idx == 0:
			rig.l_arm = arm
			rig.l_forearm = fore
		else:
			rig.r_arm = arm
			rig.r_forearm = fore

static func _build_granny(rig: ArticulatedRig, root: Node3D, toon: Shader) -> void:
	# 灰发橙头巾绿上衣砖色围裙的阿婆 (petite warm elder, 1.44m)
	rig.base_stride_len = 0.38
	var skin := _toon_mat(toon, Color("f7d4bc"))
	var hair := _toon_mat(toon, Color("cfd3d8"))
	var scarf := _toon_mat(toon, Color("e17936"))
	var blouse := _toon_mat(toon, Color("5a8d68"))
	var apron := _toon_mat(toon, Color("b9523c"))
	var skirt := _toon_mat(toon, Color("485c52"))
	var cream := _toon_mat(toon, Color("f6eed8"))
	var shoe := _toon_mat(toon, Color("5d3d2e"))

	rig.hips = Node3D.new()
	rig.hips.position = Vector3(0.0, 0.56, 0.0)
	root.add_child(rig.hips)

	rig.torso = Node3D.new()
	rig.torso.position = Vector3(0.0, 0.04, 0.0)
	rig.hips.add_child(rig.torso)

	_build_limbs(rig, 0.095, 0.52, 0.056, 0.21, 0.40, 0.44, 0.052, skirt, shoe, blouse, blouse, skin)

	# Full flared long skirt + soft apron front panel + waist tie
	_mesh(rig.hips, _cyl(0.18, 0.28, 0.42, 16), skirt, Vector3(0.0, -0.14, 0.0))
	_mesh(rig.hips, _cyl(0.185, 0.26, 0.36, 14), apron, Vector3(0.0, -0.11, 0.035), Vector3.ZERO, Vector3(0.84, 1.0, 0.86))
	# Green blouse bodice + apron bib + cream shawl collar
	_mesh(rig.torso, _cyl(0.155, 0.195, 0.44, 16), blouse, Vector3(0.0, 0.22, 0.0))
	_mesh(rig.torso, _box(Vector3(0.19, 0.24, 0.05)), apron, Vector3(0.0, 0.17, 0.145))
	_mesh(rig.torso, _cyl(0.15, 0.185, 0.075, 14), cream, Vector3(0.0, 0.42, 0.01))
	# Apron pocket
	_mesh(rig.hips, _box(Vector3(0.13, 0.10, 0.03)), _toon_mat(toon, Color("9e412e")), Vector3(0.0, -0.10, 0.23))

	# Head + silver-grey bun + orange kerchief headscarf
	rig.head = Node3D.new()
	rig.head.position = Vector3(0.0, 0.57, 0.02)
	rig.torso.add_child(rig.head)
	_mesh(rig.head, _sph(0.185, 0.35), skin, Vector3.ZERO)
	_add_face(rig.head, 0.185, toon, Color("2e2826"), Color("ef9d8c"), Color("aeb4bc"))
	# Grey hair framing temples + back bun
	_mesh(rig.head, _sph(0.192, 0.31), hair, Vector3(0.0, 0.035, -0.025))
	_mesh(rig.head, _sph(0.088, 0.16), hair, Vector3(0.0, 0.04, -0.20))
	# Orange headscarf wrap + cute rear knot tails
	_mesh(rig.head, _sph(0.205, 0.24), scarf, Vector3(0.0, 0.085, -0.01), Vector3(-12.0, 0.0, 0.0))
	_mesh(rig.head, _box(Vector3(0.05, 0.13, 0.035)), scarf, Vector3(-0.045, -0.05, -0.18), Vector3(18.0, 0.0, 14.0))
	_mesh(rig.head, _box(Vector3(0.05, 0.12, 0.035)), scarf, Vector3(0.045, -0.05, -0.18), Vector3(18.0, 0.0, -16.0))

static func _build_wright(rig: ArticulatedRig, root: Node3D, toon: Shader) -> void:
	# 蓝绿帽条纹衣棕围裙中年船匠 (broad-shouldered craftsman, 1.72m)
	rig.base_stride_len = 0.50
	var skin := _toon_mat(toon, Color("eab896"))
	var hair := _toon_mat(toon, Color("483830"))
	var cap_col := _toon_mat(toon, Color("2f7f8c"))
	var cream := _toon_mat(toon, Color("f4ecd8"))
	var navy := _toon_mat(toon, Color("2a4d6e"))
	var apron := _toon_mat(toon, Color("7b4d31"))
	var pants := _toon_mat(toon, Color("3c4957"))
	var boot := _toon_mat(toon, Color("4b3122"))

	rig.hips = Node3D.new()
	rig.hips.position = Vector3(0.0, 0.69, 0.0)
	root.add_child(rig.hips)

	rig.torso = Node3D.new()
	rig.torso.position = Vector3(0.0, 0.04, 0.0)
	rig.hips.add_child(rig.torso)

	_build_limbs(rig, 0.115, 0.65, 0.068, 0.255, 0.49, 0.54, 0.062, pants, boot, cream, skin, skin)

	# Broad craftsman torso with cream/navy sailor stripes
	_mesh(rig.torso, _cyl(0.215, 0.195, 0.54, 16), cream, Vector3(0.0, 0.27, 0.0))
	for sy in [0.13, 0.25, 0.37, 0.47]:
		_mesh(rig.torso, _cyl(0.218, 0.205, 0.042, 16), navy, Vector3(0.0, sy, 0.0))
	# Brown leather shipwright apron (chest bib + skirt flap + straps + tool pocket)
	_mesh(rig.torso, _box(Vector3(0.24, 0.34, 0.055)), apron, Vector3(0.0, 0.21, 0.185))
	_mesh(rig.hips, _box(Vector3(0.32, 0.30, 0.06)), apron, Vector3(0.0, -0.10, 0.155))
	_mesh(rig.torso, _box(Vector3(0.16, 0.10, 0.035)), _toon_mat(toon, Color("5f3923")), Vector3(0.0, 0.13, 0.215))
	for s in [-1.0, 1.0]:
		_mesh(rig.torso, _box(Vector3(0.036, 0.22, 0.03)), apron, Vector3(s * 0.095, 0.43, 0.165), Vector3(-16.0, 0.0, 0.0))

	# Head + dark sideburns + teal-blue work cap with brim
	rig.head = Node3D.new()
	rig.head.position = Vector3(0.0, 0.69, 0.01)
	rig.torso.add_child(rig.head)
	_mesh(rig.head, _sph(0.195, 0.38), skin, Vector3.ZERO)
	_add_face(rig.head, 0.195, toon, Color("242224"), Color("de977b"), Color("3e2f28"))
	_mesh(rig.head, _sph(0.198, 0.29), hair, Vector3(0.0, 0.03, -0.045))
	# Short trimmed moustache
	_mesh(rig.head, _box(Vector3(0.11, 0.026, 0.03)), hair, Vector3(0.0, -0.052, 0.185))
	# Teal-blue cap crown + flat front brim
	_mesh(rig.head, _sph(0.215, 0.21), cap_col, Vector3(0.0, 0.125, -0.01), Vector3(-6.0, 0.0, 0.0))
	_mesh(rig.head, _cyl(0.155, 0.165, 0.032, 14), _toon_mat(toon, Color("236570")), Vector3(0.0, 0.095, 0.125), Vector3(10.0, 0.0, 0.0))

static func _build_keeper(rig: ArticulatedRig, root: Node3D, toon: Shader) -> void:
	# 麦色帽白胡须绿马甲守风老人 (lean breezy elder, 1.64m)
	rig.base_stride_len = 0.44
	var skin := _toon_mat(toon, Color("efc4a4"))
	var beard := _toon_mat(toon, Color("f4f0e4"))
	var hat := _toon_mat(toon, Color("e0ba6c"))
	var hat_band := _toon_mat(toon, Color("3c5c4a"))
	var vest := _toon_mat(toon, Color("3b6f4d"))
	var shirt := _toon_mat(toon, Color("f6eed8"))
	var pants := _toon_mat(toon, Color("8a765c"))
	var boot := _toon_mat(toon, Color("5a3b28"))

	rig.hips = Node3D.new()
	rig.hips.position = Vector3(0.0, 0.65, 0.0)
	root.add_child(rig.hips)

	rig.torso = Node3D.new()
	rig.torso.position = Vector3(0.0, 0.04, 0.0)
	rig.hips.add_child(rig.torso)

	_build_limbs(rig, 0.105, 0.61, 0.060, 0.225, 0.46, 0.51, 0.054, pants, boot, shirt, shirt, skin)

	# Cream shirt + forest-green buttoned vest + dark belt
	_mesh(rig.torso, _cyl(0.175, 0.185, 0.51, 16), shirt, Vector3(0.0, 0.25, 0.0))
	_mesh(rig.torso, _cyl(0.185, 0.198, 0.42, 16), vest, Vector3(0.0, 0.23, 0.0))
	# Cream shirt V-opening at chest front
	_mesh(rig.torso, _box(Vector3(0.08, 0.16, 0.04)), shirt, Vector3(0.0, 0.37, 0.17))
	_mesh(rig.torso, _cyl(0.20, 0.20, 0.05, 16), boot, Vector3(0.0, 0.04, 0.0))

	# Head + full flowing white beard & bushy white eyebrows + wide wheat-straw hat
	rig.head = Node3D.new()
	rig.head.position = Vector3(0.0, 0.65, 0.01)
	rig.torso.add_child(rig.head)
	_mesh(rig.head, _sph(0.188, 0.36), skin, Vector3.ZERO)
	_add_face(rig.head, 0.188, toon, Color("262728"), Color("e8a186"), Color("eef0ec"))
	# White hair at back + full warm white beard
	_mesh(rig.head, _sph(0.192, 0.28), beard, Vector3(0.0, 0.01, -0.04))
	_mesh(rig.head, _sph(0.145, 0.24), beard, Vector3(0.0, -0.115, 0.105), Vector3(12.0, 0.0, 0.0))
	_mesh(rig.head, _cyl(0.10, 0.03, 0.16, 12), beard, Vector3(0.0, -0.22, 0.12), Vector3(12.0, 0.0, 0.0))
	# Wide wheat-straw sun hat + green ribbon band
	_mesh(rig.head, _cyl(0.32, 0.34, 0.028, 18), hat, Vector3(0.0, 0.115, 0.0), Vector3(-6.0, 0.0, 0.0))
	_mesh(rig.head, _cyl(0.165, 0.195, 0.135, 16), hat, Vector3(0.0, 0.185, -0.01), Vector3(-6.0, 0.0, 0.0))
	_mesh(rig.head, _cyl(0.198, 0.202, 0.032, 16), hat_band, Vector3(0.0, 0.135, -0.005), Vector3(-6.0, 0.0, 0.0))

static func _compute_aabb(root: Node3D) -> AABB:
	var has_b := false
	var acc := AABB()
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var xf: Transform3D = item[1]
		if n is Node3D and n != root:
			xf = xf * (n as Node3D).transform
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh:
				var b := xf * mi.mesh.get_aabb()
				acc = b if not has_b else acc.merge(b)
				has_b = true
		for c in n.get_children():
			stack.append([c, xf])
	return acc

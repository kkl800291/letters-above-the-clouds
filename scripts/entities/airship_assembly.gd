extends RefCounted
class_name AirshipAssembly

## Modular hero assembly for the upgraded "Cloud White" (白云号) postal airship.
## Combines two dedicated high-detail 3D models (canvas envelope + wooden gondola with built-in
## stern railing & side brass engine pods), tensioned rigging cables, counter-rotating wooden
## propellers with cruise blur discs, warm brass cabin lanterns, turning stern helm wheel,
## and a speed-reactive fluttering postal pennant flag.

const ENVELOPE_PATH := "res://assets/models/vehicles/airship_envelope.glb"
const GONDOLA_PATH := "res://assets/models/vehicles/airship_gondola.glb"
const LEGACY_PATH := "res://assets/models/vehicles/airship.glb"
const FLAG_SHADER_PATH := "res://shaders/airship_flag.gdshader"
const LAMP_GLOW_SHADER := preload("res://shaders/lamp_glow.gdshader")
const AirshipKeepsakesScript := preload("res://scripts/entities/airship_keepsakes.gd")

# Carefully calibrated hero dimensions (postman height = 1.41m):
# - Gondola H = 7.4m -> open stern deck top y_local = -3.00, railing height = 0.57m, doorway ~1.4m
# - Envelope H = 10.6m -> length = 21.7m, width = 9.8m, ventral rigging frame sits cleanly above cabin
const GONDOLA_HEIGHT := 7.4
const GONDOLA_Y_OFFSET := -5.82
const ENVELOPE_HEIGHT := 9.0
# Shift envelope -0.78m along Z so its ventral latticed rigging frame centers dead-above the gondola (z=0.0)
const ENVELOPE_POS := Vector3(0.0, 1.05, -0.78)

# Postman standing spot centered on the built-in open wooden stern deck behind the helm wheel
const RIDER_DECK_OFFSET := Vector3(0.0, -3.00, -1.55)

static func build(parent: Node3D, make_toon: Callable) -> Dictionary:
	var handles := {
		"modular": false,
		"propellers": [] as Array[Node3D],
		"prop_blur_mats": [] as Array[StandardMaterial3D],
		"helm_wheel": null,
		"flag_mat": null,
		"lantern_mats": [] as Array[StandardMaterial3D],
		"lantern_halos": [] as Array[ShaderMaterial],
		"lantern_lights": [] as Array[OmniLight3D],
		"keepsakes": null,
	}

	var envelope := ModelStyleHelper.instantiate_styled_glb(ENVELOPE_PATH, ENVELOPE_HEIGHT, Color(0.56, 0.78, 0.94))
	var gondola := ModelStyleHelper.instantiate_styled_glb(GONDOLA_PATH, GONDOLA_HEIGHT, Color(0.58, 0.78, 0.92))
	if not envelope or not gondola:
		if envelope:
			envelope.queue_free()
		if gondola:
			gondola.queue_free()
		var legacy := ModelStyleHelper.instantiate_styled_glb(LEGACY_PATH, 15.2, Color(0.60, 0.80, 0.94))
		if legacy:
			legacy.position = Vector3(0.0, -5.60, 0.0)
			parent.add_child(legacy)
		return handles

	handles["modular"] = true

	var model_root := Node3D.new()
	model_root.name = "HeroAirshipModel"
	parent.add_child(model_root)

	envelope.name = "BalloonEnvelope"
	envelope.position = ENVELOPE_POS
	envelope.rotation_degrees.y = 0.0
	model_root.add_child(envelope)

	# Rotate gondola +90 deg around Y so original +X (wide open railed stern deck + arched cabin door)
	# faces -Z (stern), original -X (curved wooden prow) faces +Z (bow), and side pods sit at +/-X.
	gondola.name = "WoodenGondola"
	gondola.position = Vector3(0.0, GONDOLA_Y_OFFSET, 0.0)
	gondola.rotation_degrees.y = 90.0
	model_root.add_child(gondola)

	var wood_mat: Material = make_toon.call(Color("915d37"))
	var light_wood_mat: Material = make_toon.call(Color("c18854"))
	var rope_mat: Material = make_toon.call(Color("624631"))
	var brass_mat: Material = make_toon.call(Color("d8b158"))
	var dark_iron_mat: Material = make_toon.call(Color("4c5560"))

	_build_rigging_cables(model_root, rope_mat, brass_mat)
	handles["helm_wheel"] = _build_stern_helm(model_root, wood_mat, light_wood_mat, brass_mat)
	_build_twin_propellers(model_root, light_wood_mat, brass_mat, dark_iron_mat, handles)
	_build_warm_lanterns(model_root, brass_mat, dark_iron_mat, handles)
	handles["flag_mat"] = _build_postal_flag(model_root, brass_mat)

	var keepsakes := AirshipKeepsakesScript.new()
	model_root.add_child(keepsakes)
	keepsakes.setup()
	handles["keepsakes"] = keepsakes

	return handles

static func _add_strut(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var span := b - a
	var length := span.length()
	if length < 0.01:
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 6
	mi.mesh = cm
	mi.material_override = mat
	mi.position = (a + b) * 0.5
	mi.basis = Basis(Quaternion(Vector3.UP, span / length))
	parent.add_child(mi)

static func _build_rigging_cables(parent: Node3D, rope_mat: Material, brass_mat: Material) -> void:
	var rig_root := Node3D.new()
	rig_root.name = "SuspensionRigging"
	parent.add_child(rig_root)

	# Envelope ventral latticed rigging frame after ENVELOPE_POS=(0, 1.05, -0.78) centers cleanly above z=0.0.
	var pairs := [
		# Front-left & front-right main suspension cables (frame front beam -> forward deck gunwale)
		[Vector3(-1.52, 1.22, 2.05), Vector3(-1.68, -2.55, 1.48)],
		[Vector3(1.52, 1.22, 2.05), Vector3(1.68, -2.55, 1.48)],
		# Mid-left & mid-right inner load struts (frame mid beam -> cabin roof eaves)
		[Vector3(-1.38, 1.22, 0.15), Vector3(-1.14, -0.45, 0.25)],
		[Vector3(1.38, 1.22, 0.15), Vector3(1.14, -0.45, 0.25)],
		# Rear-left & rear-right suspension cables (frame aft beam -> stern deck side railing posts)
		[Vector3(-1.52, 1.22, -1.95), Vector3(-1.62, -2.62, -1.45)],
		[Vector3(1.52, 1.22, -1.95), Vector3(1.62, -2.62, -1.45)],
		# Bow & stern stabilizing stay ropes embedded cleanly into the lower hull belly
		[Vector3(0.0, 3.05, 5.10), Vector3(0.0, -2.42, 2.38)],
		[Vector3(0.0, 2.95, -4.75), Vector3(0.0, -2.56, -2.26)],
	]
	for pair in pairs:
		var top_p: Vector3 = pair[0]
		var bot_p: Vector3 = pair[1]
		_add_strut(rig_root, top_p, bot_p, 0.036, rope_mat)
		# Brass turnbuckle sleeve near the lower third of each main line
		var tb := MeshInstance3D.new()
		var tbm := CylinderMesh.new()
		tbm.top_radius = 0.056
		tbm.bottom_radius = 0.056
		tbm.height = 0.24
		tbm.radial_segments = 8
		tb.mesh = tbm
		tb.material_override = brass_mat
		tb.position = bot_p.lerp(top_p, 0.24)
		tb.basis = Basis(Quaternion(Vector3.UP, (top_p - bot_p).normalized()))
		rig_root.add_child(tb)

static func _build_stern_helm(parent: Node3D, wood_mat: Material, light_wood_mat: Material, brass_mat: Material) -> Node3D:
	# Compact oak binnacle pedestal & turning brass-rimmed ship's wheel right ahead of the pilot
	# on the built-in railed stern deck (deck y = -3.00, pilot stands at z = -1.55).
	var helm_root := Node3D.new()
	helm_root.name = "SternHelmDeck"
	parent.add_child(helm_root)

	var deck_y := -3.00
	var ped_z := -1.14

	var base_ring := MeshInstance3D.new()
	var brm := CylinderMesh.new()
	brm.top_radius = 0.18
	brm.bottom_radius = 0.22
	brm.height = 0.14
	base_ring.mesh = brm
	base_ring.material_override = brass_mat
	base_ring.position = Vector3(0.0, deck_y + 0.04, ped_z)
	helm_root.add_child(base_ring)

	var ped := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.11
	pm.bottom_radius = 0.15
	pm.height = 0.86
	ped.mesh = pm
	ped.material_override = wood_mat
	ped.position = Vector3(0.0, deck_y + 0.44, ped_z)
	helm_root.add_child(ped)

	var dome := MeshInstance3D.new()
	var dm := SphereMesh.new()
	dm.radius = 0.095
	dm.height = 0.19
	dome.mesh = dm
	dome.material_override = brass_mat
	dome.position = Vector3(0.0, deck_y + 0.90, ped_z)
	helm_root.add_child(dome)

	var wheel_pivot := Node3D.new()
	wheel_pivot.name = "HelmWheel"
	wheel_pivot.position = Vector3(0.0, deck_y + 0.78, ped_z - 0.12)
	helm_root.add_child(wheel_pivot)

	var hub := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.052
	hm.bottom_radius = 0.052
	hm.height = 0.10
	hub.mesh = hm
	hub.rotation_degrees.x = 90.0
	hub.material_override = brass_mat
	wheel_pivot.add_child(hub)

	var rim := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.21
	rm.outer_radius = 0.268
	rm.rings = 16
	rm.ring_segments = 10
	rim.mesh = rm
	rim.rotation_degrees.x = 90.0
	rim.material_override = light_wood_mat
	wheel_pivot.add_child(rim)

	for i in range(6):
		var spoke := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.017
		sm.bottom_radius = 0.017
		sm.height = 0.64
		spoke.mesh = sm
		spoke.rotation.z = float(i) * PI / 3.0
		spoke.material_override = wood_mat
		wheel_pivot.add_child(spoke)

	return wheel_pivot

static func _build_twin_propellers(
	parent: Node3D,
	blade_mat: Material,
	brass_mat: Material,
	iron_mat: Material,
	handles: Dictionary
) -> void:
	# Mount twin counter-rotating wooden pusher propellers on sleek brass outrigger gearboxes
	# clear behind and outboard of the side brass pods (pods end at z=-0.512, hull max |x|=2.174 at z=-0.76).
	# Hub at |x|=3.16, z=-0.76 with blade radius 0.78m guarantees >=0.20m 360-degree clearance from hull & pods.
	var prop_root := Node3D.new()
	prop_root.name = "TwinPropellers"
	parent.add_child(prop_root)

	for side_idx in range(2):
		var sx := -1.0 if side_idx == 0 else 1.0
		var gearbox_pos := Vector3(sx * 3.16, -3.54, -0.52)
		var mount_pos := Vector3(sx * 3.16, -3.54, -0.76)

		# Sturdy brass/iron outrigger pylon from side engine pod + lower hull diagonal brace -> gearbox
		_add_strut(prop_root, Vector3(sx * 2.55, -3.56, -0.22), gearbox_pos, 0.068, brass_mat)
		_add_strut(prop_root, Vector3(sx * 2.06, -3.96, -0.58), gearbox_pos, 0.046, iron_mat)

		# Compact brass gearbox housing
		var box_pod := MeshInstance3D.new()
		var bpm := CylinderMesh.new()
		bpm.top_radius = 0.14
		bpm.bottom_radius = 0.16
		bpm.height = 0.34
		bpm.radial_segments = 12
		box_pod.mesh = bpm
		box_pod.rotation_degrees.x = 90.0
		box_pod.position = gearbox_pos
		box_pod.material_override = brass_mat
		prop_root.add_child(box_pod)

		# Short drive shaft from gearbox to propeller hub
		_add_strut(prop_root, gearbox_pos, mount_pos, 0.055, iron_mat)

		var hub_pivot := Node3D.new()
		hub_pivot.name = "PropellerLeft" if side_idx == 0 else "PropellerRight"
		hub_pivot.position = mount_pos
		prop_root.add_child(hub_pivot)

		# Brass spinner cone
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.02
		cm.bottom_radius = 0.12
		cm.height = 0.22
		cone.mesh = cm
		cone.rotation_degrees.x = -90.0
		cone.position = Vector3(0.0, 0.0, -0.09)
		cone.material_override = brass_mat
		hub_pivot.add_child(cone)

		# 3 sculpted wooden blades (max radius = 0.78m) with aerodynamic pitch twist
		for b_i in range(3):
			var blade_arm := Node3D.new()
			blade_arm.rotation.z = float(b_i) * TAU / 3.0
			hub_pivot.add_child(blade_arm)

			var blade := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.15, 0.68, 0.032)
			blade.mesh = bm
			blade.position = Vector3(0.0, 0.39, 0.0)
			blade.rotation_degrees.y = 18.0 * sx
			blade.material_override = blade_mat
			blade_arm.add_child(blade)

			var tip := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(0.13, 0.11, 0.036)
			tip.mesh = tm
			tip.position = Vector3(0.0, 0.725, 0.0)
			tip.rotation_degrees.y = 18.0 * sx
			tip.material_override = brass_mat
			blade_arm.add_child(tip)

		# Soft translucent spinning blur disc (radius 0.78m) that fades in smoothly at cruise speed
		var disc := MeshInstance3D.new()
		var dm := CylinderMesh.new()
		dm.top_radius = 0.78
		dm.bottom_radius = 0.78
		dm.height = 0.012
		dm.radial_segments = 24
		disc.mesh = dm
		disc.rotation_degrees.x = 90.0
		var blur_mat := StandardMaterial3D.new()
		blur_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		blur_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		blur_mat.albedo_color = Color(0.95, 0.90, 0.78, 0.0)
		blur_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		disc.material_override = blur_mat
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hub_pivot.add_child(disc)

		handles["propellers"].append(hub_pivot)
		handles["prop_blur_mats"].append(blur_mat)

static func _build_warm_lanterns(
	parent: Node3D,
	brass_mat: Material,
	iron_mat: Material,
	handles: Dictionary
) -> void:
	# 3 warm brass ship lanterns: port & starboard cabin sides + welcoming stern doorway lamp
	var lantern_root := Node3D.new()
	lantern_root.name = "WarmLanterns"
	parent.add_child(lantern_root)

	var specs := [
		{"pos": Vector3(-1.55, -1.62, 0.25), "bracket": Vector3(-1.18, -1.48, 0.25), "col": Color("ffd986")},
		{"pos": Vector3(1.55, -1.62, 0.25), "bracket": Vector3(1.18, -1.48, 0.25), "col": Color("ffd986")},
		{"pos": Vector3(0.0, -1.35, -0.82), "bracket": Vector3(0.0, -1.24, -0.58), "col": Color("ffe39c")},
	]

	for i in range(specs.size()):
		var sp: Dictionary = specs[i]
		var lp: Vector3 = sp["pos"]
		var bp: Vector3 = sp["bracket"]
		_add_strut(lantern_root, bp, lp + Vector3(0.0, 0.14, 0.0), 0.025, iron_mat)

		# Brass cap & base
		var cap := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.14
		cm.height = 0.11
		cap.mesh = cm
		cap.material_override = brass_mat
		cap.position = lp + Vector3(0.0, 0.14, 0.0)
		lantern_root.add_child(cap)

		var base := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.11
		bm.bottom_radius = 0.07
		bm.height = 0.06
		base.mesh = bm
		base.material_override = brass_mat
		base.position = lp + Vector3(0.0, -0.14, 0.0)
		lantern_root.add_child(base)

		# Glowing warm amber lantern glass core + soft unshaded halo (no OmniLight3D: outdoor
		# custom toon shaders expect a single DirectionalLight3D and Forward+ omni clusters tile them).
		var glass := MeshInstance3D.new()
		var gm := SphereMesh.new()
		gm.radius = 0.115
		gm.height = 0.24
		glass.mesh = gm
		glass.position = lp
		var gmat := StandardMaterial3D.new()
		gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gmat.albedo_color = sp["col"]
		glass.material_override = gmat
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lantern_root.add_child(glass)
		handles["lantern_mats"].append(gmat)

		var halo := MeshInstance3D.new()
		halo.name = "LanternGlow%d" % i
		var hq := QuadMesh.new()
		hq.size = Vector2(1.0, 1.0)
		halo.mesh = hq
		halo.position = lp
		halo.scale = Vector3.ONE * 1.15
		var hmat := ShaderMaterial.new()
		hmat.shader = LAMP_GLOW_SHADER
		hmat.set_shader_parameter("glow_color", Color(1.0, 0.72, 0.30))
		hmat.set_shader_parameter("core_color", Color(1.0, 0.96, 0.82))
		hmat.set_shader_parameter("intensity", 0.0)
		halo.material_override = hmat
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lantern_root.add_child(halo)
		handles["lantern_halos"].append(hmat)

	# Single real warm deck OmniLight3D illuminating the gondola helm, keepsakes & postman at night
	var deck_light := OmniLight3D.new()
	deck_light.name = "GondolaDeckLight"
	deck_light.position = Vector3(0.0, -1.55, -1.15)
	deck_light.light_color = Color("ffc874")
	deck_light.light_energy = 0.0
	deck_light.omni_range = 9.5
	deck_light.omni_attenuation = 1.65
	deck_light.shadow_enabled = false
	deck_light.visible = false
	lantern_root.add_child(deck_light)
	handles["lantern_lights"].append(deck_light)

static func _build_postal_flag(parent: Node3D, brass_mat: Material) -> ShaderMaterial:
	# Sleek brass flagpole rising behind the stern deck railing with a fluttering red-and-cream postal pennant
	var flag_root := Node3D.new()
	flag_root.name = "PostalFlag"
	parent.add_child(flag_root)

	var mast_base := Vector3(0.0, -2.72, -2.30)
	var mast_tip := Vector3(0.0, -0.78, -2.86)
	_add_strut(flag_root, mast_base, mast_tip, 0.032, brass_mat)

	var finial := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.068
	fm.height = 0.136
	finial.mesh = fm
	finial.material_override = brass_mat
	finial.position = mast_tip
	flag_root.add_child(finial)

	# Subdivided tapered pennant mesh extending backwards along -Z (UV.x = 0 at mast, 1 at tail)
	var segs_x := 14
	var segs_y := 3
	var flag_len := 2.35
	var base_h := 0.72
	var tip_h := 0.24
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ix in range(segs_x):
		var u0 := float(ix) / float(segs_x)
		var u1 := float(ix + 1) / float(segs_x)
		var z0 := -u0 * flag_len
		var z1 := -u1 * flag_len
		var h0 := lerpf(base_h, tip_h, u0)
		var h1 := lerpf(base_h, tip_h, u1)
		for iy in range(segs_y):
			var v0 := float(iy) / float(segs_y)
			var v1 := float(iy + 1) / float(segs_y)
			var p00 := Vector3(0.0, (v0 - 0.5) * h0, z0)
			var p10 := Vector3(0.0, (v0 - 0.5) * h1, z1)
			var p01 := Vector3(0.0, (v1 - 0.5) * h0, z0)
			var p11 := Vector3(0.0, (v1 - 0.5) * h1, z1)
			st.set_normal(Vector3.RIGHT); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(Vector3.RIGHT); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_normal(Vector3.RIGHT); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_normal(Vector3.RIGHT); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(Vector3.RIGHT); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_normal(Vector3.RIGHT); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	var flag_mesh := st.commit()

	var flag_mi := MeshInstance3D.new()
	flag_mi.name = "PostalPennant"
	flag_mi.mesh = flag_mesh
	flag_mi.position = mast_tip + Vector3(0.0, -base_h * 0.52, -0.02)
	var fmat := ShaderMaterial.new()
	fmat.shader = load(FLAG_SHADER_PATH)
	flag_mi.material_override = fmat
	flag_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flag_root.add_child(flag_mi)
	return fmat

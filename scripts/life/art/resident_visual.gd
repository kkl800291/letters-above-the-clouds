extends Node3D

## Visual & animation controller for the 3 island residents ("granny", "wright", "keeper").
## Contract:
##   - ResidentVisual.new() -> Node3D, add to tree, then call setup(id: String)
##   - Faces local +Z, both feet planted cleanly at y = 0.0
##   - Parent controls world position and facing yaw; zero physics/camera collision
##   - tick(delta: float, walking: bool, talking: bool, attentive: bool, period: int) -> void

const RigModifierScript := preload("res://scripts/life/art/resident_rig_modifier.gd")
const CraftScript := preload("res://scripts/life/art/resident_craft.gd")
const TOON_SHADER_PATH := "res://shaders/ghibli_toon.gdshader"

const VALID_IDS: Array[String] = ["granny", "wright", "keeper"]

# Distinct stature vs ~1.35m postman, personality-matched walk speeds (m/s),
# and per-GLB yaw calibration to normalize forward facing onto local +Z.
const PROFILES := {
	"granny": {
		"height": 1.44,
		"walk_speed": 0.72,
		"glb": "res://assets/models/residents/granny.glb",
		"glb_yaw_deg": -90.0,
		"shadow_radius": 0.34,
		"phase": 0.0,
	},
	"wright": {
		"height": 1.72,
		"walk_speed": 0.84,
		"glb": "res://assets/models/residents/wright.glb",
		"glb_yaw_deg": -90.0,
		"shadow_radius": 0.40,
		"phase": 1.9,
	},
	"keeper": {
		"height": 1.64,
		"walk_speed": 0.66,
		"glb": "res://assets/models/residents/keeper.glb",
		"glb_yaw_deg": -90.0,
		"shadow_radius": 0.37,
		"phase": 3.7,
	},
}

var _id: String = ""
var _profile: Dictionary = PROFILES["granny"]
var _using_glb: bool = false

var _model_root: Node3D
var _shadow_mesh: MeshInstance3D
var _shadow_mat: StandardMaterial3D

# Rigged GLB animation state
var _anim_player: AnimationPlayer
var _rig: Skeleton3D
var _rig_modifier: RigModifierScript
var _anim_idle: String = ""
var _anim_walk: String = ""
var _clip_walk_speed: float = 0.0
var _active_clip: String = ""

# Articulated procedural fallback state
var _craft_rig: CraftScript.ArticulatedRig

# Smooth state weights
var _anim_time: float = 0.0
var _walk_weight: float = 0.0
var _talk_weight: float = 0.0
var _att_weight: float = 0.0
var _last_period: int = 1

func setup(id: String) -> void:
	_clear_visual()
	var resolved := id if PROFILES.has(id) else "granny"
	if resolved != id:
		push_warning("ResidentVisual.setup(): unknown id '%s', defaulting to 'granny'" % id)
	_id = resolved
	_profile = PROFILES[_id]
	_anim_time = float(_profile["phase"])
	_walk_weight = 0.0
	_talk_weight = 0.0
	_att_weight = 0.0
	_last_period = 1

	_build_contact_shadow(float(_profile["shadow_radius"]))

	_model_root = Node3D.new()
	_model_root.name = "ModelRoot"
	add_child(_model_root)

	if not _try_setup_glb():
		_using_glb = false
		_craft_rig = CraftScript.build(_id, float(_profile["height"]))
		_model_root.add_child(_craft_rig.root)
		CraftScript.animate(_craft_rig, 0.0, _anim_time, 0.0, 0.0, 0.0, 1, get_default_walk_speed())

func tick(delta: float, walking: bool, talking: bool, attentive: bool, period: int) -> void:
	var dt := clampf(delta, 0.0, 0.1)
	_anim_time += dt
	_last_period = clampi(period, 0, 3)

	var target_walk := 1.0 if walking else 0.0
	var target_talk := 1.0 if (talking and not walking) else 0.0
	var target_att := 1.0 if ((attentive or talking) and not walking) else 0.0

	_walk_weight = lerpf(_walk_weight, target_walk, minf(1.0, dt * 8.5))
	_talk_weight = lerpf(_talk_weight, target_talk, minf(1.0, dt * 7.5))
	_att_weight = lerpf(_att_weight, target_att, minf(1.0, dt * 7.0))

	if _shadow_mesh:
		# Residents stay grounded and already cast real DirectionalLight3D shadows; keep blob hidden to avoid double shadows.
		_shadow_mesh.visible = false

	if _using_glb:
		_tick_glb(walking)
	elif _craft_rig:
		CraftScript.animate(
			_craft_rig,
			dt,
			_anim_time,
			_walk_weight,
			_talk_weight,
			_att_weight,
			_last_period,
			get_default_walk_speed()
		)

func get_resident_id() -> String:
	return _id

func get_default_walk_speed() -> float:
	return float(_profile["walk_speed"])

func get_target_height() -> float:
	return float(_profile["height"])

func is_using_glb() -> bool:
	return _using_glb

func get_visual_bounds() -> AABB:
	if not is_instance_valid(_model_root):
		return AABB()
	return _compute_local_aabb(_model_root)

func _exit_tree() -> void:
	if is_instance_valid(_model_root):
		_detach_override_materials(_model_root)

func _detach_override_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for si in mi.mesh.get_surface_count():
				mi.set_surface_override_material(si, null)
	for child in node.get_children():
		_detach_override_materials(child)

func _clear_visual() -> void:
	_using_glb = false
	_anim_player = null
	_rig = null
	_rig_modifier = null
	_anim_idle = ""
	_anim_walk = ""
	_clip_walk_speed = 0.0
	_active_clip = ""
	_craft_rig = null
	if is_instance_valid(_model_root):
		_detach_override_materials(_model_root)
		if _model_root.get_parent():
			_model_root.get_parent().remove_child(_model_root)
		_model_root.queue_free()
	_model_root = null
	if is_instance_valid(_shadow_mesh):
		if _shadow_mesh.get_parent():
			_shadow_mesh.get_parent().remove_child(_shadow_mesh)
		_shadow_mesh.queue_free()
	_shadow_mesh = null
	_shadow_mat = null

func _build_contact_shadow(radius: float) -> void:
	_shadow_mesh = MeshInstance3D.new()
	_shadow_mesh.name = "ContactShadow"
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.012
	disc.radial_segments = 16
	_shadow_mesh.mesh = disc
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.albedo_color = Color(0.14, 0.28, 0.30, 0.24)
	_shadow_mesh.material_override = _shadow_mat
	_shadow_mesh.position = Vector3(0.0, 0.008, 0.0)
	_shadow_mesh.visible = false
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_mesh)

func _try_setup_glb() -> bool:
	var path: String = str(_profile["glb"])
	if not ResourceLoader.exists(path):
		return false
	var target_h := float(_profile["height"])
	var styled := ModelStyleHelper.instantiate_styled_glb(path, target_h, Color(0.54, 0.68, 0.84))
	if not styled:
		return false

	_apply_resident_toon_tuning(styled)
	styled.rotation_degrees.y = float(_profile["glb_yaw_deg"])
	_model_root.add_child(styled)
	_using_glb = true
	_setup_glb_animations(styled)
	return true

func _apply_resident_toon_tuning(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for surf_idx in range(mi.mesh.get_surface_count()):
				var sm := mi.get_active_material(surf_idx) as ShaderMaterial
				if sm:
					sm.set_shader_parameter("shadow_tint", Color(0.56, 0.70, 0.84, 1.0))
					sm.set_shader_parameter("shadow_strength", 0.44)
					sm.set_shader_parameter("shade_threshold", 0.04)
					sm.set_shader_parameter("shade_softness", 0.20)
					sm.set_shader_parameter("rim_amount", 0.26)
	for child in node.get_children():
		_apply_resident_toon_tuning(child)

func _setup_glb_animations(root: Node3D) -> void:
	_anim_player = ModelStyleHelper.find_animation_player(root)
	var skeletons := root.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		_rig = skeletons[0] as Skeleton3D

	if _anim_player:
		# Duplicate animation libraries per instance so modifying tracks never mutates the shared GLB
		for lib_name in _anim_player.get_animation_library_list():
			var src := _anim_player.get_animation_library(lib_name)
			var local := src.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as AnimationLibrary
			_anim_player.remove_animation_library(lib_name)
			_anim_player.add_animation_library(lib_name, local)

		var anims := _anim_player.get_animation_list()
		for anim_name in anims:
			var name_str := String(anim_name)
			var low := name_str.to_lower()
			var anim := _anim_player.get_animation(anim_name)
			if anim:
				anim.loop_mode = Animation.LOOP_LINEAR
			if low.contains("idle") or low.contains("stand") or low.contains("breathe") or low.contains("relax"):
				_anim_idle = name_str
			elif low.contains("walk"):
				_anim_walk = name_str
		if _anim_idle.is_empty() and anims.size() >= 1:
			_anim_idle = String(anims[0])
		if _anim_walk.is_empty() and anims.size() >= 2:
			_anim_walk = String(anims[1])

		if _rig:
			var model_scale := _rig.global_basis.get_scale().x
			var rest_toe_y := _measure_rest_min_foot_y()
			var idle_toe_y := _measure_clip_min_toe_y(_anim_idle)
			if not _anim_idle.is_empty():
				_close_loop_seam(_anim_idle, 0.14)
			if not _anim_walk.is_empty() and _anim_walk != _anim_idle:
				_clip_walk_speed = _make_in_place(_anim_walk, model_scale)
				_close_loop_seam(_anim_walk, 0.16)
				_align_ground_baseline(_anim_walk, idle_toe_y, model_scale)

			# Start immediately on idle and evaluate pose at t=0 so frame 0 never flashes T/A-pose
			if not _anim_idle.is_empty():
				_anim_player.play(_anim_idle)
				_anim_player.advance(0.0)
				_active_clip = _anim_idle
				_snap_grounded_feet(root, rest_toe_y, idle_toe_y)
		elif not _anim_idle.is_empty():
			_anim_player.play(_anim_idle)
			_anim_player.advance(0.0)
			_active_clip = _anim_idle

	if _rig:
		_rig_modifier = RigModifierScript.new()
		_rig_modifier.name = "ResidentRigModifier"
		_rig_modifier.visual_root = _model_root
		_rig_modifier.resident_id = _id
		_rig_modifier.phase_offset = float(_profile["phase"])
		_rig_modifier.relax_t_pose = 1.0 if _anim_idle.is_empty() else 0.0
		_rig.add_child(_rig_modifier)

func _tick_glb(walking: bool) -> void:
	if _anim_player:
		var want_walk := walking and not _anim_walk.is_empty()
		var desired := _anim_walk if want_walk else _anim_idle
		if not desired.is_empty() and _active_clip != desired:
			_anim_player.play(desired, 0.22)
			_active_clip = desired
		if want_walk and _clip_walk_speed > 0.08:
			_anim_player.speed_scale = clampf(get_default_walk_speed() / _clip_walk_speed, 0.55, 1.45)
		else:
			_anim_player.speed_scale = 0.85 if _last_period == 3 else 1.0

	if _rig_modifier:
		_rig_modifier.walk_weight = _walk_weight
		_rig_modifier.talk_weight = _talk_weight
		_rig_modifier.attentive_weight = _att_weight
		_rig_modifier.period = _last_period
		_rig_modifier.anim_time = _anim_time

func _snap_grounded_feet(styled_wrapper: Node3D, rest_toe_y: float, idle_toe_y: float) -> void:
	# ModelStyleHelper aligns the rest mesh sole to exact y = 0.0.
	# Compensate only for any vertical offset introduced by the idle animation relative to rest pose.
	if not _rig or rest_toe_y >= 900.0 or idle_toe_y >= 900.0:
		return
	var offset := rest_toe_y - idle_toe_y
	if absf(offset) > 0.008 and absf(offset) < 0.25:
		styled_wrapper.position.y += offset

func _measure_rest_min_foot_y() -> float:
	if not _rig:
		return 999.0
	var candidates := ["L_ToeBase", "R_ToeBase", "L_Foot", "R_Foot", "LeftToeBase", "RightToeBase", "LeftFoot", "RightFoot"]
	var min_y := 999.0
	var inv := _model_root.global_transform.affine_inverse()
	for bname in candidates:
		var idx := _rig.find_bone(bname)
		if idx >= 0:
			var p := inv * (_rig.global_transform * _rig.get_bone_global_rest(idx).origin)
			min_y = minf(min_y, p.y)
	return min_y

func _measure_current_min_foot_y() -> float:
	if not _rig:
		return 999.0
	var candidates := ["L_ToeBase", "R_ToeBase", "L_Foot", "R_Foot", "LeftToeBase", "RightToeBase", "LeftFoot", "RightFoot"]
	var min_y := 999.0
	var inv := _model_root.global_transform.affine_inverse()
	for bname in candidates:
		var idx := _rig.find_bone(bname)
		if idx >= 0:
			var p := inv * (_rig.global_transform * _rig.get_bone_global_pose(idx).origin)
			min_y = minf(min_y, p.y)
	return min_y

func _measure_clip_min_toe_y(clip: String) -> float:
	if not _rig or not _anim_player or clip.is_empty():
		return 0.0
	var anim := _anim_player.get_animation(clip)
	if not anim or anim.length <= 0.0:
		return 0.0
	_anim_player.play(clip)
	var min_y := 999.0
	for i in 17:
		_anim_player.seek(anim.length * float(i) / 16.0, true)
		min_y = minf(min_y, _measure_current_min_foot_y())
	return min_y if min_y < 900.0 else 0.0

func _make_in_place(clip: String, model_scale: float) -> float:
	var anim := _anim_player.get_animation(clip)
	if not anim or anim.length <= 0.0:
		return 0.0
	for track in anim.get_track_count():
		if anim.track_get_type(track) != Animation.TYPE_POSITION_3D:
			continue
		var tpath := String(anim.track_get_path(track))
		if not (tpath.ends_with(":Hip") or tpath.ends_with(":Hips") or tpath.ends_with(":mixamorig:Hips")):
			continue
		var count := anim.track_get_key_count(track)
		if count < 2:
			continue
		var bone_suffix := tpath.substr(tpath.rfind(":"))
		var prefix := tpath.trim_suffix(bone_suffix)
		var parent := anim.find_track(NodePath(prefix + ":BoneRoot"), Animation.TYPE_ROTATION_3D)
		var first: Vector3 = anim.track_get_key_value(track, 0)
		var last: Vector3 = anim.track_get_key_value(track, count - 1)
		if parent >= 0:
			first = anim.rotation_track_interpolate(parent, 0.0) * first
			last = anim.rotation_track_interpolate(parent, anim.length) * last
		var travel := last - first
		if travel.length() * model_scale < 0.08:
			return 0.0
		var speed := travel.length() * model_scale / anim.length
		var start_offset := first.project(travel)
		for key in count:
			var t := anim.track_get_key_time(track, key)
			var offset := start_offset + travel * (t / anim.length)
			if parent >= 0:
				offset = anim.rotation_track_interpolate(parent, t).inverse() * offset
			var pose: Vector3 = anim.track_get_key_value(track, key)
			anim.track_set_key_value(track, key, pose - offset)
		return speed
	return 0.0

func _close_loop_seam(clip: String, blend_fraction: float) -> void:
	var anim := _anim_player.get_animation(clip)
	if not anim or anim.length <= 0.0:
		return
	var window := anim.length * clampf(blend_fraction, 0.05, 0.30)
	for track in anim.get_track_count():
		var count := anim.track_get_key_count(track)
		if count < 3:
			continue
		var ttype := anim.track_get_type(track)
		if ttype == Animation.TYPE_ROTATION_3D:
			var q0: Quaternion = (anim.track_get_key_value(track, 0) as Quaternion).normalized()
			var q1: Quaternion = (anim.track_get_key_value(track, count - 1) as Quaternion).normalized()
			if q0.dot(q1) < 0.0:
				q1 = -q1
			if q0.angle_to(q1) < 0.0005:
				continue
			var q_mid := q0.slerp(q1, 0.5).normalized()
			var d_start := (q_mid * q0.inverse()).normalized()
			var d_end := (q_mid * q1.inverse()).normalized()
			for key in count:
				var t := anim.track_get_key_time(track, key)
				var q: Quaternion = (anim.track_get_key_value(track, key) as Quaternion).normalized()
				if t < window:
					var w := smoothstep(window, 0.0, t)
					anim.track_set_key_value(track, key, (Quaternion.IDENTITY.slerp(d_start, w) * q).normalized())
				elif t > anim.length - window:
					var w := smoothstep(anim.length - window, anim.length, t)
					anim.track_set_key_value(track, key, (Quaternion.IDENTITY.slerp(d_end, w) * q).normalized())
		elif ttype == Animation.TYPE_POSITION_3D:
			var p0: Vector3 = anim.track_get_key_value(track, 0)
			var p1: Vector3 = anim.track_get_key_value(track, count - 1)
			if p0.distance_to(p1) < 0.0002:
				continue
			var p_mid := (p0 + p1) * 0.5
			var dp_start := p_mid - p0
			var dp_end := p_mid - p1
			for key in count:
				var t := anim.track_get_key_time(track, key)
				var p: Vector3 = anim.track_get_key_value(track, key)
				if t < window:
					var w := smoothstep(window, 0.0, t)
					anim.track_set_key_value(track, key, p + dp_start * w)
				elif t > anim.length - window:
					var w := smoothstep(anim.length - window, anim.length, t)
					anim.track_set_key_value(track, key, p + dp_end * w)

func _align_ground_baseline(clip: String, reference_toe_y: float, model_scale: float) -> void:
	if not _rig or model_scale <= 0.001:
		return
	var clip_toe_y := _measure_clip_min_toe_y(clip)
	var dip := reference_toe_y - clip_toe_y
	if dip < 0.004:
		return
	var lift_world := minf(dip, 0.03)
	var anim := _anim_player.get_animation(clip)
	for track in anim.get_track_count():
		if anim.track_get_type(track) != Animation.TYPE_POSITION_3D:
			continue
		var tpath := String(anim.track_get_path(track))
		if not (tpath.ends_with(":Hip") or tpath.ends_with(":Hips")):
			continue
		var suffix := tpath.substr(tpath.rfind(":"))
		var prefix := tpath.trim_suffix(suffix)
		var parent := anim.find_track(NodePath(prefix + ":BoneRoot"), Animation.TYPE_ROTATION_3D)
		var up_skel := Vector3.UP * (lift_world / model_scale)
		for key in anim.track_get_key_count(track):
			var t := anim.track_get_key_time(track, key)
			var delta_hip := up_skel
			if parent >= 0:
				delta_hip = anim.rotation_track_interpolate(parent, t).inverse() * up_skel
			var pose: Vector3 = anim.track_get_key_value(track, key)
			anim.track_set_key_value(track, key, pose + delta_hip)
		break

func _compute_local_aabb(root: Node3D) -> AABB:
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

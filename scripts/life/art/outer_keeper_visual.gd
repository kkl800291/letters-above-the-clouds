extends Node3D
class_name OuterKeeperVisual

## Hand-crafted articulated Miyazaki visuals for the 4 outer island keepers:
##   - "lighthouse": 老守塔人 (navy oilskin coat, yellow scarf, captain's cap, salt-and-pepper beard, brass lantern accent)
##   - "terraces":   农家阿叔 (wide golden straw hat, red neck-towel, cream rolled-sleeve shirt, indigo work overalls)
##   - "hotspring":  温泉老板娘 (warm plum-coral yukata, cream obi sash, wooden hairpin bun, folded white bath towel)
##   - "observatory":观星学者 (midnight-indigo scholar capelet, golden star brooch, round wire glasses, cream turtleneck)
## Local orientation: faces +Z, soles planted strictly at y = 0.0, zero collision shapes, no blob double-shadow.

const RigModifierScript := preload("res://scripts/life/art/resident_rig_modifier.gd")
const TOON_SHADER_PATH := "res://shaders/ghibli_toon.gdshader"

const PROFILES := {
	"lighthouse": {
		"height": 1.58,
		"walk_speed": 0.68,
		"phase": 0.5,
		"glb": "res://assets/models/residents/lighthouse_keeper.glb",
		"glb_yaw_deg": -90.0,
		"rig_style": "keeper",
	},
	"terraces": {
		"height": 1.60,
		"walk_speed": 0.80,
		"phase": 1.7,
		"glb": "res://assets/models/residents/terrace_farmer.glb",
		"glb_yaw_deg": -90.0,
		"rig_style": "wright",
	},
	"hotspring": {
		"height": 1.44,
		"walk_speed": 0.66,
		"phase": 2.9,
		"glb": "res://assets/models/residents/innkeeper.glb",
		"glb_yaw_deg": -90.0,
		"rig_style": "granny",
	},
	"observatory": {
		"height": 1.54,
		"walk_speed": 0.72,
		"phase": 4.1,
		"glb": "res://assets/models/residents/astronomer.glb",
		"glb_yaw_deg": -90.0,
		"rig_style": "keeper",
	},
}

var keeper_id: String = "lighthouse"
var _profile: Dictionary = PROFILES["lighthouse"]
var _using_glb: bool = false
var _model_root: Node3D
var _anim_player: AnimationPlayer
var _rig: Skeleton3D
var _rig_modifier: RigModifierScript
var _anim_idle: String = ""
var _anim_walk: String = ""
var _clip_walk_speed: float = 0.0
var _active_clip: String = ""
var _last_period: int = 1
var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _l_arm: Node3D
var _l_fore: Node3D
var _r_arm: Node3D
var _r_fore: Node3D
var _l_leg: Node3D
var _l_shin: Node3D
var _r_leg: Node3D
var _r_shin: Node3D
var _base_hip_y: float = 0.62
var _walk_phase: float = 0.0
var _anim_time: float = 0.0
var _walk_w: float = 0.0
var _talk_w: float = 0.0
var _att_w: float = 0.0

func setup(id: String) -> void:
	_clear_visual()
	keeper_id = id if PROFILES.has(id) else "lighthouse"
	_profile = PROFILES[keeper_id]
	_anim_time = float(_profile["phase"])
	_walk_w = 0.0
	_talk_w = 0.0
	_att_w = 0.0
	_last_period = 1

	_model_root = Node3D.new()
	_model_root.name = "OuterKeeperModel_" + keeper_id
	add_child(_model_root)

	if _try_setup_glb():
		return

	var toon := load(TOON_SHADER_PATH) as Shader
	var builder := Node3D.new()
	builder.name = "NormalizedPivot"
	_model_root.add_child(builder)

	match keeper_id:
		"lighthouse":
			_build_lighthouse_keeper(builder, toon)
		"terraces":
			_build_terrace_farmer(builder, toon)
		"hotspring":
			_build_innkeeper(builder, toon)
		_:
			_build_astronomer(builder, toon)

	var bounds := _compute_aabb(builder)
	var target_h := float(_profile["height"])
	if bounds.size.y > 0.001:
		var sc := target_h / bounds.size.y
		builder.scale = Vector3.ONE * sc
		builder.position = Vector3(0.0, -bounds.position.y * sc, 0.0)
	_base_hip_y = _hips.position.y

func is_using_glb() -> bool:
	return _using_glb

func get_default_walk_speed() -> float:
	return float(_profile["walk_speed"])

func get_target_height() -> float:
	return float(_profile["height"])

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
	_hips = null
	if is_instance_valid(_model_root):
		_detach_override_materials(_model_root)
		if _model_root.get_parent():
			_model_root.get_parent().remove_child(_model_root)
		_model_root.queue_free()
	_model_root = null

func _try_setup_glb() -> bool:
	var path: String = str(_profile.get("glb", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return false
	var target_h := float(_profile["height"])
	var styled := ModelStyleHelper.instantiate_styled_glb(path, target_h, Color(0.54, 0.68, 0.84))
	if not styled:
		return false
	_apply_keeper_toon_tuning(styled)
	styled.rotation_degrees.y = float(_profile.get("glb_yaw_deg", -90.0))
	_model_root.add_child(styled)
	_using_glb = true
	_setup_glb_animations(styled)
	return true

func _apply_keeper_toon_tuning(node: Node) -> void:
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
		_apply_keeper_toon_tuning(child)

func _setup_glb_animations(root: Node3D) -> void:
	_anim_player = ModelStyleHelper.find_animation_player(root)
	var skeletons := root.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		_rig = skeletons[0] as Skeleton3D

	if _anim_player:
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
			if low.contains("wait") or low.contains("idle") or low.contains("stand") or low.contains("breathe") or low.contains("relax"):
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
		_rig_modifier.name = "OuterKeeperRigModifier"
		_rig_modifier.visual_root = _model_root
		_rig_modifier.resident_id = str(_profile.get("rig_style", "keeper"))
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
		_rig_modifier.walk_weight = _walk_w
		_rig_modifier.talk_weight = _talk_w
		_rig_modifier.attentive_weight = _att_w
		_rig_modifier.period = _last_period
		_rig_modifier.anim_time = _anim_time

func _snap_grounded_feet(styled_wrapper: Node3D, rest_toe_y: float, idle_toe_y: float) -> void:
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

func tick(delta: float, walking: bool, talking: bool, attentive: bool, period: int) -> void:
	var dt := clampf(delta, 0.0, 0.1)
	_anim_time += dt
	_last_period = clampi(period, 0, 3)
	var calm := 0.74 if _last_period == 3 else (0.90 if _last_period == 2 else 1.0)
	_walk_w = lerpf(_walk_w, 1.0 if walking else 0.0, minf(1.0, dt * 8.5))
	_talk_w = lerpf(_talk_w, 1.0 if (talking and not walking) else 0.0, minf(1.0, dt * 7.5))
	_att_w = lerpf(_att_w, 1.0 if ((attentive or talking) and not walking) else 0.0, minf(1.0, dt * 7.0))

	if _using_glb:
		_tick_glb(walking)
		return
	if not is_instance_valid(_hips):
		return

	var stand_w := 1.0 - clampf(_walk_w, 0.0, 1.0)
	if _walk_w > 0.01:
		var cadence := (get_default_walk_speed() / 0.44) * PI
		_walk_phase = fmod(_walk_phase + dt * cadence * maxf(_walk_w, 0.35), TAU)
	else:
		var nearest := roundf(_walk_phase / PI) * PI
		_walk_phase = lerpf(_walk_phase, nearest, minf(1.0, dt * 6.5))

	var stride := sin(_walk_phase) * _walk_w
	var lift_l := maxf(0.0, cos(_walk_phase)) * _walk_w
	var lift_r := maxf(0.0, -cos(_walk_phase)) * _walk_w
	var step_bob := absf(sin(_walk_phase)) * 0.024 * _walk_w
	var breath := sin(_anim_time * 1.75) * calm

	_hips.position.y = _base_hip_y + step_bob + breath * 0.006 * stand_w
	_hips.rotation = Vector3(
		0.03 * _walk_w,
		sin(_walk_phase) * 0.065 * _walk_w,
		cos(_walk_phase) * 0.028 * _walk_w + sin(_anim_time * 0.68) * 0.016 * stand_w * calm
	)

	var leg_amp := 0.40 if keeper_id == "hotspring" else 0.47
	_l_leg.rotation = Vector3(-stride * leg_amp, 0.0, 0.0)
	_r_leg.rotation = Vector3(stride * leg_amp, 0.0, 0.0)
	_l_shin.rotation = Vector3(lift_l * 0.52, 0.0, 0.0)
	_r_shin.rotation = Vector3(lift_r * 0.52, 0.0, 0.0)

	var stoop := 0.04 if keeper_id == "lighthouse" else 0.0
	var talk_sway := sin(_anim_time * 2.0) * 0.048 * _talk_w
	_torso.rotation = Vector3(
		stoop + breath * 0.02 * stand_w + _walk_w * 0.045 + _talk_w * 0.035,
		-stride * 0.08 + talk_sway,
		sin(_anim_time * 0.62) * 0.022 * stand_w * calm
	)

	var idle_yaw := sin(_anim_time * 0.52) * 0.16 * stand_w * (1.0 - _att_w * 0.85) * calm
	var talk_nod := sin(_anim_time * 3.1) * 0.12 * _talk_w
	var att_tilt := (0.06 if keeper_id == "hotspring" else -0.05) * _att_w
	_head.rotation = Vector3(
		-0.02 * stand_w + talk_nod - 0.035 * _att_w,
		idle_yaw + sin(_anim_time * 1.6) * 0.07 * _talk_w,
		att_tilt + sin(_anim_time * 1.25) * 0.04 * _talk_w
	)

	var arm_swing := stride * 0.38
	var gw := sin(_anim_time * 2.8)
	var gc := cos(_anim_time * 2.2)
	var l_arm_x := arm_swing + 0.04 * stand_w
	var r_arm_x := -arm_swing + 0.04 * stand_w
	var l_arm_z := 0.11 + breath * 0.014
	var r_arm_z := -0.11 - breath * 0.014
	var l_fore_x := -0.16 - maxf(0.0, -arm_swing) * 0.32
	var r_fore_x := -0.16 - maxf(0.0, arm_swing) * 0.32

	if _talk_w > 0.01 or _att_w > 0.01:
		var tw := _talk_w * stand_w
		var aw := _att_w * stand_w
		# Warm welcoming gesture when talking or noticing the postman arrive
		r_arm_x -= (0.56 + 0.18 * gw) * tw + (0.28 + 0.08 * sin(_anim_time * 3.4)) * aw
		r_fore_x -= (0.64 + 0.18 * gc) * tw + 0.32 * aw
		l_arm_x -= (0.34 + 0.10 * gc) * tw + 0.12 * aw
		l_fore_x -= 0.44 * tw + 0.16 * aw

	_l_arm.rotation = Vector3(l_arm_x, 0.0, l_arm_z)
	_r_arm.rotation = Vector3(r_arm_x, 0.0, r_arm_z)
	_l_fore.rotation = Vector3(l_fore_x, 0.0, 0.0)
	_r_fore.rotation = Vector3(r_fore_x, 0.0, 0.0)

# --- 4 Distinct Outer Island Keepers ---

func _build_lighthouse_keeper(parent: Node3D, toon: Shader) -> void:
	var skin := _toon(toon, Color("f0c3a4"))
	var coat := _toon(toon, Color("294766"))
	var sweater := _toon(toon, Color("f2ebd9"))
	var scarf := _toon(toon, Color("e6b84c"))
	var brass := _toon(toon, Color("e4ba58"))
	var pants := _toon(toon, Color("34404d"))
	var boots := _toon(toon, Color("473124"))
	var hair := _toon(toon, Color("cfd6dc"))

	_init_skeleton(parent, 0.62, 0.46)
	_build_limbs(0.115, 0.58, 0.072, 0.215, 0.39, 0.44, 0.056, pants, boots, coat, coat, skin)

	# Peacoat torso & flaring hem
	_mesh(_torso, _cyl(0.185, 0.215, 0.44), coat, Vector3(0.0, 0.22, 0.0))
	_mesh(_torso, _cyl(0.215, 0.245, 0.20), coat, Vector3(0.0, -0.05, 0.0))
	# Cream knit collar & warm golden oilskin scarf
	_mesh(_torso, _cyl(0.105, 0.125, 0.09), sweater, Vector3(0.0, 0.44, 0.01))
	_mesh(_torso, _cyl(0.138, 0.155, 0.075), scarf, Vector3(0.0, 0.41, 0.01))
	_mesh(_torso, _box(Vector3(0.085, 0.21, 0.04)), scarf, Vector3(0.06, 0.27, 0.19), Vector3(-6.0, 0.0, -7.0))
	# Double-breasted brass buttons
	for by in [0.16, 0.28]:
		for bx in [-0.058, 0.058]:
			_mesh(_torso, _sph(0.018, 0.030, 8), brass, Vector3(bx, by, 0.195))

	# Head, full sea-salt beard & captain's cap
	var hr := 0.188
	_mesh(_head, _sph(hr), skin, Vector3(0.0, hr * 0.92, 0.0))
	_add_face(_head, hr, toon, Color("242b38"), Color("e29886"), Color("bac3cc"))
	# White-silver beard & bushy mustache
	_mesh(_head, _sph(0.135, 0.175, 14), hair, Vector3(0.0, hr * 0.42, 0.085), Vector3(10.0, 0.0, 0.0))
	_mesh(_head, _box(Vector3(0.15, 0.045, 0.06)), hair, Vector3(0.0, hr * 0.72, 0.165))
	# Side hair curls
	for sx in [-1.0, 1.0]:
		_mesh(_head, _sph(0.068, 0.12, 10), hair, Vector3(sx * 0.155, hr * 0.95, -0.03))
	# Navy captain's cap + gold trim & visor
	_mesh(_head, _cyl(0.175, 0.192, 0.09), coat, Vector3(0.0, hr * 1.62, 0.0))
	_mesh(_head, _cyl(0.195, 0.195, 0.028), brass, Vector3(0.0, hr * 1.46, 0.0))
	_mesh(_head, _box(Vector3(0.24, 0.026, 0.15)), pants, Vector3(0.0, hr * 1.41, 0.14), Vector3(14.0, 0.0, 0.0))
	_mesh(_head, _sph(0.025, 0.035, 8), brass, Vector3(0.0, hr * 1.62, 0.178))

	# Small brass storm lantern hanging softly at left hand
	var lantern := Node3D.new()
	lantern.position = Vector3(0.0, -0.21, 0.06)
	_l_fore.add_child(lantern)
	_mesh(lantern, _cyl(0.055, 0.055, 0.12, 8), brass, Vector3(0.0, -0.06, 0.0))
	var glow_m := StandardMaterial3D.new()
	glow_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_m.albedo_color = Color("ffe9a4")
	var glass := _mesh(lantern, _cyl(0.042, 0.042, 0.08, 8), glow_m, Vector3(0.0, -0.06, 0.0))
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_terrace_farmer(parent: Node3D, toon: Shader) -> void:
	var skin := _toon(toon, Color("eab48a"))
	var shirt := _toon(toon, Color("f6efe0"))
	var overalls := _toon(toon, Color("3b5d82"))
	var towel := _toon(toon, Color("d45342"))
	var straw := _toon(toon, Color("eac261"))
	var hat_band := _toon(toon, Color("487d52"))
	var boots := _toon(toon, Color("5c3d28"))
	var hair := _toon(toon, Color("46372c"))

	_init_skeleton(parent, 0.62, 0.45)
	_build_limbs(0.12, 0.58, 0.075, 0.22, 0.39, 0.44, 0.058, overalls, boots, shirt, skin, skin)

	# Cream shirt + sturdy indigo overalls & shoulder straps
	_mesh(_torso, _cyl(0.185, 0.205, 0.43), shirt, Vector3(0.0, 0.22, 0.0))
	_mesh(_torso, _cyl(0.195, 0.215, 0.28), overalls, Vector3(0.0, 0.11, 0.0))
	for sx in [-0.095, 0.095]:
		_mesh(_torso, _box(Vector3(0.046, 0.24, 0.20)), overalls, Vector3(sx, 0.32, 0.0))
	# Red cotton farm towel draped around neck
	_mesh(_torso, _cyl(0.135, 0.15, 0.068), towel, Vector3(0.0, 0.42, 0.0))
	_mesh(_torso, _box(Vector3(0.075, 0.19, 0.036)), towel, Vector3(-0.07, 0.28, 0.185), Vector3(-5.0, 0.0, 8.0))
	_mesh(_torso, _box(Vector3(0.075, 0.16, 0.036)), towel, Vector3(0.08, 0.29, 0.182), Vector3(-5.0, 0.0, -10.0))

	# Warm smiling head + wide golden straw sunhat
	var hr := 0.190
	_mesh(_head, _sph(hr), skin, Vector3(0.0, hr * 0.92, 0.0))
	_add_face(_head, hr, toon, Color("26201c"), Color("df8f78"), Color("46372c"))
	_mesh(_head, _sph(hr * 1.02, hr * 1.65, 14), hair, Vector3(0.0, hr * 1.05, -0.055))
	# Wide straw brim + dome crown + green ribbon
	_mesh(_head, _cyl(0.36, 0.39, 0.034, 18), straw, Vector3(0.0, hr * 1.48, -0.01), Vector3(-5.0, 0.0, 0.0))
	_mesh(_head, _cyl(0.165, 0.205, 0.135, 16), straw, Vector3(0.0, hr * 1.68, -0.01), Vector3(-5.0, 0.0, 0.0))
	_mesh(_head, _cyl(0.206, 0.210, 0.038, 16), hat_band, Vector3(0.0, hr * 1.54, -0.01), Vector3(-5.0, 0.0, 0.0))

func _build_innkeeper(parent: Node3D, toon: Shader) -> void:
	var skin := _toon(toon, Color("fae0cd"))
	var kimono := _toon(toon, Color("c45e66"))
	var kimono_collar := _toon(toon, Color("fff6ea"))
	var obi := _toon(toon, Color("ecc67c"))
	var obi_tie := _toon(toon, Color("488a7d"))
	var hair := _toon(toon, Color("31282e"))
	var hairpin := _toon(toon, Color("e38e54"))
	var geta := _toon(toon, Color("8a5c3d"))

	_init_skeleton(parent, 0.56, 0.42)
	_build_limbs(0.095, 0.52, 0.062, 0.19, 0.36, 0.40, 0.054, kimono, geta, kimono, kimono, skin)

	# Graceful yukata robe + white layered inner collar + cream obi sash
	_mesh(_torso, _cyl(0.162, 0.195, 0.42), kimono, Vector3(0.0, 0.21, 0.0))
	_mesh(_torso, _cyl(0.195, 0.238, 0.48), kimono, Vector3(0.0, -0.20, 0.0))
	_mesh(_torso, _cyl(0.115, 0.135, 0.075), kimono_collar, Vector3(0.0, 0.41, 0.01))
	_mesh(_torso, _cyl(0.194, 0.198, 0.145), obi, Vector3(0.0, 0.10, 0.0))
	_mesh(_torso, _box(Vector3(0.16, 0.15, 0.085)), obi, Vector3(0.0, 0.11, -0.20))
	_mesh(_torso, _cyl(0.200, 0.200, 0.026), obi_tie, Vector3(0.0, 0.10, 0.0))
	# Folded crisp white bath towel draped neatly over left forearm
	_mesh(_l_fore, _box(Vector3(0.11, 0.14, 0.14)), kimono_collar, Vector3(0.0, -0.09, 0.02))

	# Gentle face, neat chignon bun & warm wooden hairpin
	var hr := 0.184
	_mesh(_head, _sph(hr), skin, Vector3(0.0, hr * 0.92, 0.0))
	_add_face(_head, hr, toon, Color("261e26"), Color("f1a4a0"), Color("3c3038"))
	_mesh(_head, _sph(hr * 1.04, hr * 1.80, 16), hair, Vector3(0.0, hr * 1.06, -0.045))
	_mesh(_head, _sph(0.095, 0.18, 12), hair, Vector3(0.0, hr * 1.28, -0.185))
	_mesh(_head, _cyl(0.012, 0.012, 0.24, 8), hairpin, Vector3(0.02, hr * 1.32, -0.19), Vector3(0.0, 0.0, 62.0))
	_mesh(_head, _sph(0.026, 0.052, 10), obi, Vector3(0.12, hr * 1.38, -0.19))

func _build_astronomer(parent: Node3D, toon: Shader) -> void:
	var skin := _toon(toon, Color("f6d4bc"))
	var cloak := _toon(toon, Color("314674"))
	var trim := _toon(toon, Color("e6c268"))
	var knit := _toon(toon, Color("f4ecd8"))
	var trousers := _toon(toon, Color("2c3648"))
	var boots := _toon(toon, Color("4a382c"))
	var hair := _toon(toon, Color("5a4638"))
	var strap := _toon(toon, Color("8e5b38"))

	_init_skeleton(parent, 0.60, 0.44)
	_build_limbs(0.11, 0.56, 0.068, 0.205, 0.38, 0.42, 0.054, trousers, boots, cloak, cloak, skin)

	# Scholar tunic, shoulder capelet & golden star brooch
	_mesh(_torso, _cyl(0.175, 0.208, 0.44), cloak, Vector3(0.0, 0.22, 0.0))
	_mesh(_torso, _cyl(0.208, 0.255, 0.24), cloak, Vector3(0.0, -0.07, 0.0))
	_mesh(_torso, _cyl(0.165, 0.255, 0.19), cloak, Vector3(0.0, 0.34, 0.0))
	_mesh(_torso, _cyl(0.254, 0.258, 0.026), trim, Vector3(0.0, 0.25, 0.0))
	_mesh(_torso, _cyl(0.105, 0.118, 0.095), knit, Vector3(0.0, 0.44, 0.0))
	_mesh(_torso, _sph(0.028, 0.050, 8), trim, Vector3(0.0, 0.38, 0.195))
	# Crossbody star-chart leather satchel strap
	_mesh(_torso, _box(Vector3(0.04, 0.44, 0.34)), strap, Vector3(0.02, 0.21, 0.01), Vector3(0.0, 0.0, -30.0))

	# Head, tousled warm brown hair, round brass spectacles & midnight beret
	var hr := 0.186
	_mesh(_head, _sph(hr), skin, Vector3(0.0, hr * 0.92, 0.0))
	_add_face(_head, hr, toon, Color("232a3e"), Color("e89e92"), Color("5a4638"))
	_mesh(_head, _sph(hr * 1.05, hr * 1.78, 16), hair, Vector3(0.0, hr * 1.06, -0.05))
	# Round brass spectacles
	for sx in [-0.068, 0.068]:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.034
		ring.outer_radius = 0.044
		ring.rings = 14
		ring.ring_segments = 8
		_mesh(_head, ring, trim, Vector3(sx, 0.016, hr * 0.94), Vector3(90.0, 0.0, 0.0))
	_mesh(_head, _box(Vector3(0.045, 0.012, 0.012)), trim, Vector3(0.0, 0.018, hr * 0.95))
	# Soft scholar beret tilted slightly back
	_mesh(_head, _sph(0.205, 0.125, 16), cloak, Vector3(0.02, hr * 1.56, -0.03), Vector3(-12.0, 0.0, -10.0))
	_mesh(_head, _sph(0.024, 0.044, 8), trim, Vector3(0.04, hr * 1.88, -0.04))

# --- Shared Rig & Geometry Helpers ---

func _init_skeleton(parent: Node3D, hip_y: float, torso_h: float) -> void:
	_hips = Node3D.new()
	_hips.position = Vector3(0.0, hip_y, 0.0)
	parent.add_child(_hips)
	_torso = Node3D.new()
	_hips.add_child(_torso)
	_head = Node3D.new()
	_head.position = Vector3(0.0, torso_h, 0.0)
	_torso.add_child(_head)

func _build_limbs(
	hip_w: float, leg_len: float, leg_r: float,
	shoulder_w: float, shoulder_y: float, arm_len: float, arm_r: float,
	trouser_mat: Material, shoe_mat: Material, sleeve_mat: Material, forearm_mat: Material, skin_mat: Material
) -> void:
	var thigh_h := leg_len * 0.50
	var shin_h := leg_len * 0.42
	for idx in 2:
		var s := -1.0 if idx == 0 else 1.0
		var leg := Node3D.new()
		leg.position = Vector3(s * hip_w, 0.0, 0.0)
		_hips.add_child(leg)
		_mesh(leg, _cap(leg_r, thigh_h), trouser_mat, Vector3(0.0, -thigh_h * 0.48, 0.0))
		var shin := Node3D.new()
		shin.position = Vector3(0.0, -thigh_h * 0.88, 0.0)
		leg.add_child(shin)
		_mesh(shin, _cap(leg_r * 0.88, shin_h), trouser_mat, Vector3(0.0, -shin_h * 0.45, 0.0))
		_mesh(shin, _box(Vector3(leg_r * 2.1, 0.092, leg_r * 3.0)), shoe_mat, Vector3(0.0, -shin_h * 0.92, 0.032))
		if idx == 0:
			_l_leg = leg; _l_shin = shin
		else:
			_r_leg = leg; _r_shin = shin

	var upper_h := arm_len * 0.52
	var fore_h := arm_len * 0.46
	for idx in 2:
		var s := -1.0 if idx == 0 else 1.0
		var arm := Node3D.new()
		arm.position = Vector3(s * shoulder_w, shoulder_y, 0.0)
		_torso.add_child(arm)
		_mesh(arm, _cap(arm_r, upper_h), sleeve_mat, Vector3(0.0, -upper_h * 0.48, 0.0))
		var fore := Node3D.new()
		fore.position = Vector3(0.0, -upper_h * 0.90, 0.0)
		arm.add_child(fore)
		_mesh(fore, _cap(arm_r * 0.86, fore_h), forearm_mat, Vector3(0.0, -fore_h * 0.44, 0.0))
		_mesh(fore, _sph(arm_r * 0.88, arm_r * 1.7, 10), skin_mat, Vector3(0.0, -fore_h * 0.92, 0.01))
		if idx == 0:
			_l_arm = arm; _l_fore = fore
		else:
			_r_arm = arm; _r_fore = fore

func _add_face(head: Node3D, hr: float, toon: Shader, eye_col: Color, cheek_col: Color, brow_col: Color) -> void:
	var eye_m := _toon(toon, eye_col)
	var shine_m := _toon(toon, Color("fffdf8"))
	var cheek_m := _toon(toon, cheek_col)
	var brow_m := _toon(toon, brow_col)
	for s in [-1.0, 1.0]:
		_mesh(head, _sph(0.022, 0.048, 10), eye_m, Vector3(s * 0.068, hr * 0.94, hr * 0.89))
		_mesh(head, _sph(0.008, 0.016, 8), shine_m, Vector3(s * 0.064, hr * 0.98, hr * 0.97))
		_mesh(head, _sph(0.026, 0.032, 10), cheek_m, Vector3(s * 0.095, hr * 0.78, hr * 0.83), Vector3.ZERO, Vector3(1.1, 0.72, 0.45))
		_mesh(head, _box(Vector3(0.048, 0.014, 0.014)), brow_m, Vector3(s * 0.068, hr * 1.18, hr * 0.87), Vector3(0.0, 0.0, -s * 6.0))
	_mesh(head, _sph(0.022, 0.038, 10), _toon(toon, Color("eeb896")), Vector3(0.0, hr * 0.85, hr * 0.95))

static func _toon(toon: Shader, col: Color, shadow: Color = Color(0.54, 0.68, 0.84)) -> ShaderMaterial:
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

static func _sph(r: float, h: float = -1.0, segs: int = 14) -> SphereMesh:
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

static func _compute_aabb(node: Node3D) -> AABB:
	var first := true
	var out := AABB()
	var stack: Array[Array] = [[node, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var cur: Node = item[0]
		var xf: Transform3D = item[1]
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh:
			var aabb := xf * (cur as MeshInstance3D).mesh.get_aabb()
			if first:
				out = aabb; first = false
			else:
				out = out.merge(aabb)
		for child in cur.get_children():
			if child is Node3D:
				stack.append([child, xf * (child as Node3D).transform])
	return out

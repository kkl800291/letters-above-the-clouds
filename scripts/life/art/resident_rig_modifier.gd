extends SkeletonModifier3D

## Lightweight procedural overlay for rigged biped resident skeletons.
## Adds natural breathing, attentive head/torso poise, conversational gestures/nods,
## and period-aware cadence on top of baked idle/walk clips without root jumps or T/A-pose.

var visual_root: Node3D
var resident_id: String = "granny"

var walk_weight: float = 0.0
var talk_weight: float = 0.0
var attentive_weight: float = 0.0
var period: int = 1
var anim_time: float = 0.0
var phase_offset: float = 0.0

# Optional posture guard if a GLB lacks an idle clip and only supplies rest/A-pose.
var relax_t_pose: float = 0.0

var _rig: Skeleton3D
var _bones_ready: bool = false
var _b_waist: int = -1
var _b_spine1: int = -1
var _b_spine2: int = -1
var _b_neck: int = -1
var _b_head: int = -1
var _b_l_upperarm: int = -1
var _b_r_upperarm: int = -1
var _b_l_forearm: int = -1
var _b_r_forearm: int = -1

func _bind_skeleton() -> bool:
	if _bones_ready and is_instance_valid(_rig):
		return true
	_rig = get_skeleton()
	if not _rig:
		return false
	_b_waist = _find_first(["Waist", "Spine", "mixamorig:Spine"])
	_b_spine1 = _find_first(["Spine01", "Spine1", "mixamorig:Spine1"])
	_b_spine2 = _find_first(["Spine02", "Spine2", "Chest", "mixamorig:Spine2"])
	_b_neck = _find_first(["NeckTwist01", "Neck", "mixamorig:Neck"])
	_b_head = _find_first(["Head", "mixamorig:Head"])
	_b_l_upperarm = _find_first(["L_Upperarm", "LeftArm", "UpperArm_L", "mixamorig:LeftArm"])
	_b_r_upperarm = _find_first(["R_Upperarm", "RightArm", "UpperArm_R", "mixamorig:RightArm"])
	_b_l_forearm = _find_first(["L_Forearm", "LeftForeArm", "LowerArm_L", "mixamorig:LeftForeArm"])
	_b_r_forearm = _find_first(["R_Forearm", "RightForeArm", "LowerArm_R", "mixamorig:RightForeArm"])
	_bones_ready = true
	return true

func _find_first(names: Array[String]) -> int:
	if not _rig:
		return -1
	for n in names:
		var idx := _rig.find_bone(n)
		if idx >= 0:
			return idx
	return -1

func _process_modification_with_delta(_delta: float) -> void:
	if not _bind_skeleton() or not is_instance_valid(visual_root):
		return

	var skel_basis := _rig.global_basis.orthonormalized()
	var char_basis := visual_root.global_basis.orthonormalized()
	var char_to_skel := skel_basis.inverse() * char_basis

	var t := anim_time + phase_offset
	var calm := 0.72 if period == 3 else (0.90 if period == 2 else 1.0)
	var stand_w := 1.0 - clampf(walk_weight, 0.0, 1.0)
	var talk_w := clampf(talk_weight, 0.0, 1.0) * (1.0 - walk_weight * 0.75)
	var att_w := clampf(attentive_weight, 0.0, 1.0) * (1.0 - walk_weight * 0.65)

	# 1. Optional arm relaxation guard so a skeleton without idle clip never stays in T/A-pose
	if relax_t_pose > 0.01:
		var r := relax_t_pose * stand_w
		_apply_char_rot(_b_l_upperarm, char_to_skel, 0.05 * r, 0.0, -0.78 * r)
		_apply_char_rot(_b_r_upperarm, char_to_skel, 0.05 * r, 0.0, 0.78 * r)
		_apply_char_rot(_b_l_forearm, char_to_skel, -0.22 * r, 0.14 * r, 0.0)
		_apply_char_rot(_b_r_forearm, char_to_skel, -0.22 * r, -0.14 * r, 0.0)

	# 2. Gentle living idle breath & personality posture
	var breath := sin(t * (1.55 if resident_id == "granny" else (1.85 if resident_id == "wright" else 1.45))) * calm
	var sway := sin(t * 0.68) * calm * stand_w
	var base_stoop := 0.06 if resident_id == "granny" else (0.04 if resident_id == "keeper" else -0.02)
	var waist_pitch := (base_stoop + breath * 0.022) * stand_w + walk_weight * 0.04
	var spine_pitch := (breath * 0.028 + talk_w * 0.045) * stand_w
	var spine_roll := sway * 0.035 + sin(t * 2.1) * 0.03 * talk_w
	var spine_yaw := sin(t * 0.48) * 0.045 * stand_w * (1.0 - att_w * 0.6) + sin(t * 1.9) * 0.06 * talk_w

	_apply_char_rot(_b_waist, char_to_skel, waist_pitch, spine_yaw * 0.35, spine_roll * 0.45)
	_apply_char_rot(_b_spine1, char_to_skel, spine_pitch * 0.55, spine_yaw * 0.35, spine_roll * 0.35)
	_apply_char_rot(_b_spine2, char_to_skel, spine_pitch * 0.45, spine_yaw * 0.30, spine_roll * 0.20)

	# 3. Head life: ambient curiosity, attentive acknowledgment, and conversational nodding
	var idle_look_yaw := sin(t * 0.52) * 0.14 * stand_w * (1.0 - att_w * 0.85) * (1.0 - talk_w * 0.85) * calm
	var idle_look_pitch := (-0.03 + sin(t * 0.77) * 0.04) * stand_w * calm
	var att_nod := -0.05 * att_w + sin(t * 1.4) * 0.03 * att_w
	var att_tilt := (0.07 if resident_id == "granny" else (-0.06 if resident_id == "keeper" else 0.04)) * att_w
	var talk_nod := sin(t * (3.6 if resident_id == "granny" else (3.1 if resident_id == "wright" else 2.7))) * 0.11 * talk_w
	var talk_yaw := sin(t * 1.75) * 0.09 * talk_w

	var head_pitch := idle_look_pitch + att_nod + talk_nod
	var head_yaw := idle_look_yaw + talk_yaw
	var head_roll := att_tilt + sin(t * 1.35) * 0.05 * talk_w

	_apply_char_rot(_b_neck, char_to_skel, head_pitch * 0.36, head_yaw * 0.36, head_roll * 0.30)
	_apply_char_rot(_b_head, char_to_skel, head_pitch * 0.64, head_yaw * 0.64, head_roll * 0.70)

	# 4. Expressive talking / attentive hand gestures tailored per resident
	if talk_w > 0.01 or att_w > 0.01:
		var g_wave := sin(t * 2.9)
		var g_alt := cos(t * 2.2)
		if resident_id == "granny":
			# Warm clasped-to-open storyteller gesture
			var lift := talk_w * (0.48 + 0.14 * g_wave) + att_w * 0.16
			_apply_char_rot(_b_l_upperarm, char_to_skel, -lift * 0.68, 0.0, -0.14 * talk_w)
			_apply_char_rot(_b_r_upperarm, char_to_skel, -lift * 0.74, 0.0, 0.14 * talk_w)
			_apply_char_rot(_b_l_forearm, char_to_skel, -(0.62 + 0.18 * g_alt) * talk_w - 0.18 * att_w, -0.24 * talk_w, 0.0)
			_apply_char_rot(_b_r_forearm, char_to_skel, -(0.66 - 0.18 * g_alt) * talk_w - 0.18 * att_w, 0.24 * talk_w, 0.0)
		elif resident_id == "wright":
			# Hearty craftsman gesture: right hand emphasizes while left rests near waist/apron
			var r_lift := talk_w * (0.58 + 0.20 * g_wave) + att_w * 0.14
			_apply_char_rot(_b_r_upperarm, char_to_skel, -r_lift * 0.78, 0.0, -0.18 * talk_w)
			_apply_char_rot(_b_r_forearm, char_to_skel, -(0.72 + 0.24 * g_alt) * talk_w - 0.16 * att_w, 0.22 * talk_w, 0.0)
			_apply_char_rot(_b_l_upperarm, char_to_skel, -0.14 * talk_w, 0.0, 0.16 * (talk_w + att_w * 0.5))
			_apply_char_rot(_b_l_forearm, char_to_skel, -0.36 * (talk_w + att_w * 0.4), -0.18 * talk_w, 0.0)
		else:
			# Keeper: measured island-elder hand motion + thoughtful pause
			var k_lift := talk_w * (0.44 + 0.16 * g_alt) + att_w * 0.18
			_apply_char_rot(_b_l_upperarm, char_to_skel, -k_lift * 0.62, 0.0, -0.10 * talk_w)
			_apply_char_rot(_b_l_forearm, char_to_skel, -(0.58 + 0.18 * g_wave) * talk_w - 0.20 * att_w, -0.20 * talk_w, 0.0)
			_apply_char_rot(_b_r_upperarm, char_to_skel, -0.22 * talk_w, 0.0, 0.12 * talk_w)
			_apply_char_rot(_b_r_forearm, char_to_skel, -0.44 * talk_w - 0.14 * att_w, 0.18 * talk_w, 0.0)

func _apply_char_rot(bone_idx: int, char_to_skel: Basis, pitch_x: float, yaw_y: float, roll_z: float) -> void:
	if bone_idx < 0:
		return
	if absf(pitch_x) < 0.0005 and absf(yaw_y) < 0.0005 and absf(roll_z) < 0.0005:
		return
	var parent_idx := _rig.get_bone_parent(bone_idx)
	var parent_g := _rig.get_bone_global_pose(parent_idx).basis.orthonormalized() if parent_idx >= 0 else Basis.IDENTITY
	var to_parent := parent_g.inverse() * char_to_skel
	var delta_q := Quaternion.IDENTITY
	if absf(yaw_y) > 0.0005:
		delta_q = Quaternion((to_parent * Vector3.UP).normalized(), yaw_y) * delta_q
	if absf(pitch_x) > 0.0005:
		delta_q = Quaternion((to_parent * Vector3.RIGHT).normalized(), pitch_x) * delta_q
	if absf(roll_z) > 0.0005:
		delta_q = Quaternion((to_parent * Vector3.BACK).normalized(), roll_z) * delta_q
	_rig.set_bone_pose_rotation(bone_idx, (delta_q * _rig.get_bone_pose_rotation(bone_idx)).normalized())

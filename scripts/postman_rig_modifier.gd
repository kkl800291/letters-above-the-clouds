extends SkeletonModifier3D
class_name PostmanRigModifier

## Lightweight, natural secondary dynamics layered softly after AnimationPlayer.
## Core locomotion (idle / walk / run / jump / look_around / sit / emotes) is driven
## by real baked animation clips. This modifier layers on:
##   1. Gentle turn banking & slope/acceleration lean
##   2. Natural head + neck look-at toward nearby residents & letters
##   3. Soft landing knee cushion & subtle sprint-stop brace
##   4. Gentle reading gaze & cliff-edge balance sway
##   5. Arm clearance for the wide coat and left satchel
##   6. Contralateral running swing driven by the animated legs

enum Emote { NONE, WAVE, CAP_TIP, TWIRL, SIT }
enum IdleQuirk { NONE, LOOK_AROUND, ADJUST_CAP, STRETCH, SWAY_HUM }

var visual_root: Node3D

# Gait style weights driven smoothly by PlayerPostman (0..1)
var idle_weight: float = 1.0
var walk_weight: float = 0.0
var run_weight: float = 0.0

# Airborne & locomotion dynamics
var air_blend: float = 0.0         # 0 = grounded, 1 = airborne (fallback pose only when no baked jump)
var air_vertical: float = 0.0      # +1 = rising fast, 0 = apex, -1 = falling fast
var leap_style: float = 0.0
var lead_left_leg: bool = true
var land_recoil: float = 0.0       # 0..1 brief soft knee/torso cushion right after touchdown
var skid_blend: float = 0.0        # 0..1 subtle sprint brake lean
var teeter_blend: float = 0.0      # 0..1 subtle cliff-edge balance sway
var teeter_phase: float = 0.0

var turn_bank: float = 0.0         # Signed rad: + = banking right, - = banking left
var forward_pitch: float = 0.0     # Signed rad: + = leaning forward, - = leaning back
var head_yaw: float = 0.0          # Signed rad: + = look left, - = look right
var head_pitch: float = 0.0        # Signed rad: + = nod down, - = look up
var head_roll: float = 0.0         # Signed rad: + = tilt right, - = tilt left
var reading_blend: float = 0.0     # 0..1 gentle letter reading posture
var nod_amount: float = 0.0        # 0..1 brief warm nod after finishing a letter
var arm_clearance: float = 1.0     # 0..1 postman arm retargeting

# State mirrors for compatibility / secondary-layer attenuation during baked full-body clips
var emote_id: int = Emote.NONE
var emote_blend: float = 0.0
var emote_phase: float = 0.0
var baked_action_active: bool = false

var quirk_id: int = IdleQuirk.NONE
var quirk_blend: float = 0.0
var quirk_phase: float = 0.0

var _rig: Skeleton3D
var _bones_ready: bool = false
var _b_hip: int = -1
var _b_waist: int = -1
var _b_spine1: int = -1
var _b_spine2: int = -1
var _b_neck: int = -1
var _b_head: int = -1
var _b_l_thigh: int = -1
var _b_r_thigh: int = -1
var _b_l_calf: int = -1
var _b_r_calf: int = -1
var _b_l_foot: int = -1
var _b_r_foot: int = -1
var _b_l_toe: int = -1
var _b_r_toe: int = -1
var _b_l_clavicle: int = -1
var _b_r_clavicle: int = -1
var _b_l_upperarm: int = -1
var _b_r_upperarm: int = -1
var _b_l_forearm: int = -1
var _b_r_forearm: int = -1
var _b_l_hand: int = -1
var _b_r_hand: int = -1
var _hand_pose := preload("res://scripts/postman_hand_pose.gd").new()
var _left_palm: Basis
var _right_palm: Basis
var _satchel_wrist: Vector3
var _satchel_local_center: Vector3
var _head_local_center: Vector3
var _thigh_bind_inverse: Basis
var _m_to_skel: float = 1.0 / 1.38
var _floor_y_skel: float = 0.0
var _stride := 0.0
var _arm_bones := PackedInt32Array()
var _jump_pose: Array[Quaternion] = []
var _active_emote: int = Emote.NONE
var _last_emote_phase: float = 0.0
var _emote_prev_pose: Array[Quaternion] = []
var _emote_switch_t: float = 1.0

func _bind_skeleton() -> bool:
	if _bones_ready and is_instance_valid(_rig):
		return true
	_rig = get_skeleton()
	if not _rig:
		return false
	_b_hip = _rig.find_bone("Hip")
	_b_waist = _rig.find_bone("Waist")
	_b_spine1 = _rig.find_bone("Spine01")
	_b_spine2 = _rig.find_bone("Spine02")
	_b_neck = _rig.find_bone("NeckTwist01")
	_b_head = _rig.find_bone("Head")
	_b_l_thigh = _rig.find_bone("L_Thigh")
	_b_r_thigh = _rig.find_bone("R_Thigh")
	_b_l_calf = _rig.find_bone("L_Calf")
	_b_r_calf = _rig.find_bone("R_Calf")
	_b_l_foot = _rig.find_bone("L_Foot")
	_b_r_foot = _rig.find_bone("R_Foot")
	_b_l_toe = _rig.find_bone("L_ToeBase")
	_b_r_toe = _rig.find_bone("R_ToeBase")
	_b_l_clavicle = _rig.find_bone("L_Clavicle")
	_b_r_clavicle = _rig.find_bone("R_Clavicle")
	_b_l_upperarm = _rig.find_bone("L_Upperarm")
	_b_r_upperarm = _rig.find_bone("R_Upperarm")
	_b_l_forearm = _rig.find_bone("L_Forearm")
	_b_r_forearm = _rig.find_bone("R_Forearm")
	_b_l_hand = _rig.find_bone("L_Hand")
	_b_r_hand = _rig.find_bone("R_Hand")
	_arm_bones = PackedInt32Array([_b_l_upperarm, _b_l_forearm, _b_l_hand, _b_r_upperarm, _b_r_forearm, _b_r_hand])
	_hand_pose.bind(_rig)
	_left_palm = _palm_frame("L_", _b_l_hand)
	_right_palm = _palm_frame("R_", _b_r_hand)
	if _b_l_upperarm >= 0 and _b_l_forearm >= 0:
		var upper_rest_len := _rig.get_bone_global_rest(_b_l_upperarm).origin.distance_to(_rig.get_bone_global_rest(_b_l_forearm).origin)
		if upper_rest_len > 0.001:
			_m_to_skel = upper_rest_len / 0.1476
	if _b_head >= 0 and _b_hip >= 0:
		# Head+Cap spans Y[0.86..1.41], X[-0.30..+0.29], Z[-0.31..+0.31] with back hair/cap bulge.
		# Skeleton +X is body +Z (forward), skeleton +Y is body +Y (up).
		var head_center_skel := _rig.get_bone_global_rest(_b_head).origin + Vector3(-0.030, 0.195, 0.0) * _m_to_skel
		_head_local_center = _rig.get_bone_global_rest(_b_head).affine_inverse() * head_center_skel
	if _b_hip >= 0 and _b_l_thigh >= 0:
		# postman.glb's bag follows the left thigh. Store the wrist point
		# above the clasp in bind space so it follows every weight shift.
		var thigh_rest := _rig.get_bone_global_rest(_b_l_thigh).affine_inverse()
		var flap := _rig.get_bone_global_rest(_b_hip).origin + Vector3(0.02681, 0.08841, -0.17971)
		_satchel_wrist = thigh_rest * flap
		# Bind-space center of the protruding left satchel volume (X=+0.213, Y=0.536, Z=+0.018 body m).
		_satchel_local_center = thigh_rest * (_rig.get_bone_global_rest(_b_hip).origin + Vector3(0.026, -0.018, -0.211) * _m_to_skel)
		_thigh_bind_inverse = thigh_rest.basis
	if _b_l_toe >= 0:
		# In bind pose, L_ToeBase sits 0.074m above ground (sole vertices sit 0.045m below toe bone).
		_floor_y_skel = _rig.get_bone_global_rest(_b_l_toe).origin.y - 0.074 * _m_to_skel
	_bones_ready = true
	return true

# Recover handedness from the mesh's own knuckles. The two wrists have
# different local axes, so a shared Euler offset would flip one palm.
func _palm_frame(prefix: String, hand: int) -> Basis:
	var middle := _rig.find_bone(prefix + "Mid3")
	var thumb := _rig.find_bone(prefix + "Thumb3")
	var pinky := _rig.find_bone(prefix + "Pinky3")
	if hand < 0 or middle < 0 or thumb < 0 or pinky < 0:
		return Basis.IDENTITY
	var fingers := _rig.get_bone_global_rest(middle).origin - _rig.get_bone_global_rest(hand).origin
	var across := _rig.get_bone_global_rest(thumb).origin - _rig.get_bone_global_rest(pinky).origin
	return Basis.looking_at(fingers, across).inverse()

func _process_modification_with_delta(delta: float) -> void:
	if not _bind_skeleton() or not is_instance_valid(visual_root):
		return

	_hand_pose.apply(_rig)

	var skel_basis := _rig.global_basis.orthonormalized()
	var char_basis := visual_root.global_basis.orthonormalized()
	var char_to_skel := skel_basis.inverse() * char_basis
	var action_fade := 0.25 if baked_action_active else 1.0

	# Track the active emote across blend-out and direct emote-to-emote switches.
	if emote_id != Emote.NONE:
		if _active_emote != Emote.NONE and _active_emote != emote_id and not _arm_bones.has(-1):
			_emote_prev_pose.resize(_arm_bones.size())
			for i in _arm_bones.size():
				_emote_prev_pose[i] = _rig.get_bone_pose_rotation(_arm_bones[i]).normalized()
			_emote_switch_t = 0.0
		_active_emote = emote_id
		_last_emote_phase = emote_phase
	elif emote_blend <= 0.002:
		_active_emote = Emote.NONE
		_emote_prev_pose.clear()
		_emote_switch_t = 1.0
	if _emote_switch_t < 1.0:
		_emote_switch_t = minf(1.0, _emote_switch_t + maxf(delta, 1.0 / 60.0) * 7.5)
	var emote_w := clampf(emote_blend, 0.0, 1.0) if _active_emote != Emote.NONE else 0.0
	var ground_blend := (1.0 - clampf(air_blend, 0.0, 1.0)) * (1.0 - emote_w)

	# Keep boots cleanly above the ground plane during sit and sit crossfades.
	if _active_emote == Emote.SIT and emote_w > 0.002:
		_ground_sit_hip(char_to_skel)

	# 1. Gentle torso dynamics (turn banking, slope/accel lean, soft landing cushion, subtle brake)
	var dyn_pitch := (forward_pitch + land_recoil * 0.11 - skid_blend * 0.10 + teeter_blend * 0.11) * ground_blend + reading_blend * 0.06
	var dyn_roll := (turn_bank + sin(teeter_phase * 4.4) * 0.07 * teeter_blend) * ground_blend
	if absf(dyn_pitch) > 0.001 or absf(dyn_roll) > 0.001:
		_apply_char_rot(_b_waist, char_to_skel, dyn_pitch * 0.34, 0.0, dyn_roll * 0.34)
		_apply_char_rot(_b_spine1, char_to_skel, dyn_pitch * 0.34, 0.0, dyn_roll * 0.38)
		_apply_char_rot(_b_spine2, char_to_skel, dyn_pitch * 0.32, 0.0, dyn_roll * 0.28)

	# Blend from the carry pose while accelerating, then solve directly from the legs.
	var base_clearance := clampf(arm_clearance, 0.0, 1.0) * (1.0 - clampf(air_blend, 0.0, 1.0)) * (1.0 - clampf(reading_blend, 0.0, 1.0))
	if base_clearance > 0.001 and _b_spine2 >= 0 and _b_waist >= 0 and _b_hip >= 0:
		var pelvis := _rig.get_bone_global_pose(_b_hip)
		var hip_motion := pelvis.basis * _rig.get_bone_global_rest(_b_hip).basis.inverse()
		var forward := (hip_motion * char_to_skel.z).slide(char_to_skel.y)
		var body := Basis.looking_at(-forward, char_to_skel.y) if not forward.is_zero_approx() else char_to_skel

		if emote_w > 0.002:
			# During manual emotes (1 Wave / 2 Greet / 3 Cheer / 4 Sit), never let the
			# locomotion _gait_arm fight the gesture; route arms through the dedicated
			# emote envelope clearance solver instead.
			var move_blend := clampf(walk_weight + run_weight, 0.0, 1.0)
			if move_blend > 0.001 and emote_w < 0.998:
				var loco_w := base_clearance * move_blend * (1.0 - emote_w)
				var sprint_w := smoothstep(0.0, 0.89, run_weight)
				if sprint_w < 1.0:
					_clear_lowered_arm(true, body, char_to_skel, 1.0, loco_w * (1.0 - sprint_w))
					_clear_lowered_arm(false, body, char_to_skel, 1.0, loco_w * (1.0 - sprint_w))
				if sprint_w > 0.0:
					_run_arms(char_to_skel, loco_w * sprint_w)
			var emote_ik_w := base_clearance * (1.0 - move_blend * (1.0 - emote_w))
			_solve_emote_arms(body, char_to_skel, _active_emote, emote_w, emote_ik_w)
			if _emote_switch_t < 1.0 and _emote_prev_pose.size() == _arm_bones.size():
				var sw := smoothstep(0.0, 1.0, _emote_switch_t)
				for i in _arm_bones.size():
					var bone := _arm_bones[i]
					_rig.set_bone_pose_rotation(bone, _emote_prev_pose[i].slerp(_rig.get_bone_pose_rotation(bone).normalized(), sw))
		else:
			var clearance := base_clearance * ground_blend
			if clearance > 0.001:
				# In the air the ground weights decay together. Fade the last running
				# swing out at takeoff, and resume from the actual jump pose on landing.
				var grounded := idle_weight + walk_weight + run_weight
				var jumping := baked_action_active and grounded < 0.999
				var sprint := smoothstep(0.0, 0.89, run_weight) if not baked_action_active or jumping else 0.0
				# Blend toward either the carry pose or the running pose. The gait
				# weights approach zero asymptotically, so expire the cache by the
				# combined ground influence, including a midair release of Shift.
				var landing := not jumping and not _jump_pose.is_empty()
				if landing and grounded >= 0.89:
					_jump_pose.clear()
					landing = false
				if landing:
					sprint = smoothstep(0.0, 0.67, 1.0 - sqrt(1.0 - run_weight))
				var carry := smoothstep(0.0, 0.86, idle_weight + walk_weight) if landing else 1.0
				if sprint < 1.0 and carry > 0.001:
					var spine := _rig.get_bone_global_pose(_b_spine2).origin - _rig.get_bone_global_pose(_b_waist).origin
					var upright := 1.0 - smoothstep(0.17, 0.45, spine.normalized().dot(char_to_skel.z))
					_clear_lowered_arm(true, body, char_to_skel, upright, clearance)
					_clear_lowered_arm(false, body, char_to_skel, upright, clearance)
				if landing:
					for i in _arm_bones.size():
						var bone := _arm_bones[i]
						_rig.set_bone_pose_rotation(bone, _jump_pose[i].slerp(_rig.get_bone_pose_rotation(bone), carry))
				if jumping and (run_weight > 0.02 or not _jump_pose.is_empty()) and not _arm_bones.has(-1):
					_jump_pose.resize(_arm_bones.size())
					for i in _arm_bones.size():
						_jump_pose[i] = _rig.get_bone_pose_rotation(_arm_bones[i])
				if sprint > 0.0:
					_run_arms(char_to_skel, clearance * sprint)

	# 2. Natural head + neck look-at, turn-lead, reading gaze, and warm nod
	var look_scale := action_fade * (1.0 - quirk_blend * 0.85)
	var final_head_yaw := head_yaw * look_scale
	var final_head_pitch := head_pitch * look_scale + reading_blend * 0.20 + nod_amount * 0.18 - land_recoil * 0.04 + teeter_blend * 0.12
	var final_head_roll := head_roll * look_scale
	if absf(final_head_yaw) > 0.001 or absf(final_head_pitch) > 0.001 or absf(final_head_roll) > 0.001:
		_apply_char_rot(_b_neck, char_to_skel, final_head_pitch * 0.38, final_head_yaw * 0.38, final_head_roll * 0.30)
		_apply_char_rot(_b_head, char_to_skel, final_head_pitch * 0.62, final_head_yaw * 0.62, final_head_roll * 0.70)

	# 3. Subtle cliff-edge balance sway (toned-down, natural)
	if teeter_blend > 0.01 and not baked_action_active:
		var tb := teeter_blend * ground_blend
		var sway := sin(teeter_phase * 4.4)
		_apply_char_rot(_b_l_upperarm, char_to_skel, -0.06 * tb, 0.0, (0.42 + sway * 0.12) * tb)
		_apply_char_rot(_b_r_upperarm, char_to_skel, -0.06 * tb, 0.0, (-0.42 + sway * 0.12) * tb)

	# 4. Gentle two-handed letter reading posture (soft, non-clipping)
	if reading_blend > 0.01:
		var rb := reading_blend
		_apply_char_rot(_b_l_upperarm, char_to_skel, -0.44 * rb, 0.0, -0.08 * rb)
		_apply_char_rot(_b_r_upperarm, char_to_skel, -0.44 * rb, 0.0, 0.08 * rb)
		_apply_char_rot(_b_l_forearm, char_to_skel, -0.68 * rb, -0.22 * rb, 0.0)
		_apply_char_rot(_b_r_forearm, char_to_skel, -0.68 * rb, 0.22 * rb, 0.0)

	# 5. Soft landing knee cushion on touchdown
	if land_recoil > 0.005 and not baked_action_active:
		var knee := land_recoil * 0.16
		_apply_char_rot(_b_l_thigh, char_to_skel, -knee * 0.55, 0.0, 0.0)
		_apply_char_rot(_b_r_thigh, char_to_skel, -knee * 0.55, 0.0, 0.0)
		_apply_char_rot(_b_l_calf, char_to_skel, knee, 0.0, 0.0)
		_apply_char_rot(_b_r_calf, char_to_skel, knee, 0.0, 0.0)

	# 6. Fallback airborne pose ONLY if a GLB lacks baked jump clips
	if air_blend > 0.001:
		var rise := clampf(air_vertical * 0.5 + 0.5, 0.0, 1.0)
		var thigh_p := lerpf(-0.22, -0.42, rise) * air_blend
		var calf_p := lerpf(0.38, 0.68, rise) * air_blend
		_apply_char_rot(_b_l_thigh, char_to_skel, thigh_p, 0.0, 0.0)
		_apply_char_rot(_b_r_thigh, char_to_skel, thigh_p * 0.75, 0.0, 0.0)
		_apply_char_rot(_b_l_calf, char_to_skel, calf_p, 0.0, 0.0)
		_apply_char_rot(_b_r_calf, char_to_skel, calf_p * 0.85, 0.0, 0.0)
		var arm_out := lerpf(0.34, 0.24, rise) * air_blend
		_apply_char_rot(_b_l_upperarm, char_to_skel, -0.14 * air_blend, 0.0, arm_out)
		_apply_char_rot(_b_r_upperarm, char_to_skel, -0.14 * air_blend, 0.0, -arm_out)

	_limit_wrist(_b_l_hand)
	_limit_wrist(_b_r_hand)

func _ground_sit_hip(char_to_skel: Basis) -> void:
	if _b_hip < 0 or _b_l_toe < 0 or _b_r_toe < 0:
		return
	var min_toe_y := minf(
		_rig.get_bone_global_pose(_b_l_toe).origin.dot(char_to_skel.y),
		_rig.get_bone_global_pose(_b_r_toe).origin.dot(char_to_skel.y)
	)
	var min_foot_y := minf(
		_rig.get_bone_global_pose(_b_l_foot).origin.dot(char_to_skel.y),
		_rig.get_bone_global_pose(_b_r_foot).origin.dot(char_to_skel.y)
	) if (_b_l_foot >= 0 and _b_r_foot >= 0) else min_toe_y
	# Boot sole vertices sit ~0.045m below the toe bone and ~0.095m below the foot bone.
	var target_toe_y := _floor_y_skel + 0.050 * _m_to_skel
	var target_foot_y := _floor_y_skel + 0.100 * _m_to_skel
	var lift := maxf(0.0, maxf(target_toe_y - min_toe_y, target_foot_y - min_foot_y))
	if lift <= 0.0005:
		return
	lift = minf(lift, 0.060 * _m_to_skel)
	var parent_idx := _rig.get_bone_parent(_b_hip)
	var parent_basis := _rig.get_bone_global_pose(parent_idx).basis.orthonormalized() if parent_idx >= 0 else Basis.IDENTITY
	var delta_local := parent_basis.inverse() * (char_to_skel.y * lift)
	_rig.set_bone_pose_position(_b_hip, _rig.get_bone_pose_position(_b_hip) + delta_local)

func _solve_emote_arms(body: Basis, char_to_skel: Basis, kind: int, emote_w: float, weight: float) -> void:
	if weight <= 0.001:
		return
	var u := smoothstep(0.0, 1.0, emote_w)
	var hip := _rig.get_bone_global_pose(_b_hip).origin
	var s := _m_to_skel
	var phase := _last_emote_phase

	match kind:
		Emote.WAVE:
			# Relax the shrugged right clavicle slightly so the shoulder stays below the chibi head & hair bob.
			if _b_r_clavicle >= 0:
				_blend_pose(_b_r_clavicle, _rig.get_bone_rest(_b_r_clavicle).basis, 0.70 * u * weight)
			# Left hand rests cleanly on the satchel flap throughout the wave.
			_solve_satchel_rest_arm(body, char_to_skel, u, weight)
			# Right arm sweeps cleanly along an outward arc into a high cheerful wave beside the head.
			_solve_emote_arm_single(false, body, char_to_skel, hip, kind, u, phase, weight)
		Emote.CAP_TIP:
			# Left hand rests cleanly on the satchel flap during the polite nod/greeting.
			_solve_satchel_rest_arm(body, char_to_skel, u, weight)
			# Right arm preserves the polite welcoming gesture while staying outside torso & thigh.
			_solve_emote_arm_single(false, body, char_to_skel, hip, kind, u, phase, weight)
		Emote.TWIRL:
			if _b_l_clavicle >= 0:
				_blend_pose(_b_l_clavicle, _rig.get_bone_rest(_b_l_clavicle).basis, 0.85 * u * weight)
			if _b_r_clavicle >= 0:
				_blend_pose(_b_r_clavicle, _rig.get_bone_rest(_b_r_clavicle).basis, 0.85 * u * weight)
			# Align raised cheer arms to the character/head facing so hip twist never pulls an elbow behind the ear.
			var cheer_basis := char_to_skel
			if _b_head >= 0:
				var head_motion := _rig.get_bone_global_pose(_b_head).basis * _rig.get_bone_global_rest(_b_head).basis.inverse()
				var head_fwd := (head_motion * char_to_skel.z).slide(char_to_skel.y)
				if not head_fwd.is_zero_approx():
					cheer_basis = Basis.looking_at(-head_fwd, char_to_skel.y)
			_solve_emote_arm_single(true, cheer_basis, char_to_skel, hip, kind, u, phase, weight)
			_solve_emote_arm_single(false, cheer_basis, char_to_skel, hip, kind, u, phase, weight)
		Emote.SIT:
			# Seated pose: both hands rest comfortably outside the thighs/satchel and clear of head/torso.
			_solve_emote_arm_single(true, body, char_to_skel, hip, kind, u, phase, weight)
			_solve_emote_arm_single(false, body, char_to_skel, hip, kind, u, phase, weight)

func _solve_satchel_rest_arm(body: Basis, char_to_skel: Basis, u: float, weight: float) -> void:
	if _b_l_upperarm < 0 or _b_l_forearm < 0 or _b_l_hand < 0 or _b_l_thigh < 0:
		return
	var shoulder := _rig.get_bone_global_pose(_b_l_upperarm).origin
	var elbow := _rig.get_bone_global_pose(_b_l_forearm).origin
	var wrist := _rig.get_bone_global_pose(_b_l_hand).origin
	var upper_len := shoulder.distance_to(elbow)
	var fore_len := elbow.distance_to(wrist)
	var thigh := _rig.get_bone_global_pose(_b_l_thigh)
	var bag_basis := (thigh.basis * _thigh_bind_inverse * char_to_skel).orthonormalized()
	# Hover slightly outside/above the satchel flap during active emotes so torso tilt never dips elbow/palm into the bag.
	var flap_lift := bag_basis * (Vector3(0.022, 0.016, 0.014) * _m_to_skel * u)
	var target_wrist := shoulder + (thigh * _satchel_wrist + flap_lift - shoulder).limit_length((upper_len + fore_len) * 0.993)
	var pole := body * Vector3(0.53, -0.78, -1.0).lerp(Vector3(0.85, -0.20, -0.75), u)
	var palm_dir := bag_basis * Vector3(0.12, -0.65, 0.75).lerp(Vector3(0.24, -0.52, 0.82), u)
	var thumb := bag_basis * Vector3(-0.25, 0.35, 1.0)
	_apply_arm_ik(true, target_wrist, pole, palm_dir, thumb, weight, 0.55)

func _idle_arm_rest_pose(left: bool, body: Basis, char_to_skel: Basis, hip: Vector3, shoulder: Vector3, upper_len: float, fore_len: float) -> Dictionary:
	if left and _b_l_thigh >= 0:
		var thigh := _rig.get_bone_global_pose(_b_l_thigh)
		var wpos := shoulder + (thigh * _satchel_wrist - shoulder).limit_length((upper_len + fore_len) * 0.993)
		var bag_basis := (thigh.basis * _thigh_bind_inverse * char_to_skel).orthonormalized()
		return {
			"wrist": wpos,
			"pole": body * Vector3(0.53, -0.78, -1.0),
			"palm_dir": (bag_basis * Vector3(0.12, -0.65, 0.75)).normalized(),
			"thumb": (bag_basis * Vector3(-0.25, 0.35, 1.0)).normalized(),
		}
	var side := 1.0 if left else -1.0
	var horizontal := body * Vector3(side * 0.157, 0.0, 0.021) - (shoulder - hip).slide(body.y)
	var reach_limit := (upper_len + fore_len) * 0.983
	horizontal = horizontal.limit_length(reach_limit * 0.775)
	var aim := horizontal - body.y * sqrt(maxf(0.0, reach_limit * reach_limit - horizontal.length_squared()))
	var fore_guess := aim.normalized()
	return {
		"wrist": shoulder + aim,
		"pole": body * Vector3(side * 0.95, 0.0, -1.0),
		"palm_dir": (-body.y).lerp(fore_guess, 0.43).normalized(),
		"thumb": body.z.normalized(),
	}

func _solve_emote_arm_single(left: bool, body: Basis, char_to_skel: Basis, hip: Vector3, kind: int, u: float, phase: float, weight: float) -> void:
	var upper := _b_l_upperarm if left else _b_r_upperarm
	var forearm := _b_l_forearm if left else _b_r_forearm
	var hand := _b_l_hand if left else _b_r_hand
	if upper < 0 or forearm < 0 or hand < 0:
		return
	var shoulder := _rig.get_bone_global_pose(upper).origin
	var elbow := _rig.get_bone_global_pose(forearm).origin
	var raw_wrist := _rig.get_bone_global_pose(hand).origin
	var upper_len := shoulder.distance_to(elbow)
	var fore_len := elbow.distance_to(raw_wrist)
	if upper_len < 0.0001 or fore_len < 0.0001:
		return

	var s := _m_to_skel
	var side := 1.0 if left else -1.0
	var idle_pose := _idle_arm_rest_pose(left, body, char_to_skel, hip, shoulder, upper_len, fore_len)

	var target_wrist: Vector3
	var pole: Vector3
	var palm_dir: Vector3
	var thumb: Vector3
	var arc_out := 0.0

	var raw_rel_hip_m := (body.inverse() * (raw_wrist - hip)) / s
	var raw_rel_sh_m := (body.inverse() * (raw_wrist - shoulder)) / s
	var sh_rel_hip_m := (body.inverse() * (shoulder - hip)) / s

	match kind:
		Emote.WAVE:
			# Place the raised wave forward-outward beside the head's narrower front cheek zone
			# with a natural slight elbow bend tucked below the head (Y<0.85) and wide hand clearance.
			var sway := clampf((raw_rel_hip_m.x + 0.05) * 0.30, -0.022, 0.022) + sin(phase * TAU * 2.6) * 0.026
			var target_sh_m := Vector3(
				-0.218 + sway * 0.45,
				0.105 + absf(sway) * 0.15,
				0.130
			)
			target_wrist = shoulder + body * (target_sh_m * s)
			pole = body * Vector3(-0.72, -1.0, 0.42)
			palm_dir = (body * Vector3(-0.58 + sway * 3.5, 0.78, 0.24)).normalized()
			thumb = (body * Vector3(0.82, 0.52, 0.20)).normalized()
			arc_out = 0.085
		Emote.CAP_TIP:
			# Polite welcoming/nodding right-hand gesture: follow mocap height & forward motion,
			# cleared cleanly outside torso, coat hem, and right thigh.
			var lift := clampf((raw_rel_hip_m.y + 0.03) / 0.24, 0.0, 1.0)
			var lift_u := smoothstep(0.10, 0.85, lift)
			var target_hip_m := Vector3(
				minf(raw_rel_hip_m.x, lerpf(-0.285, -0.255, lift_u)),
				clampf(raw_rel_hip_m.y, 0.03, 0.22),
				maxf(raw_rel_hip_m.z, lerpf(0.085, 0.220, lift_u))
			)
			target_wrist = hip + body * (target_hip_m * s)
			pole = body * Vector3(-0.98, -0.22, -0.40)
			var idle_palm := Vector3(-0.26, -0.90, 0.35).normalized()
			var greet_palm := Vector3(-0.28, 0.30, 0.91).normalized()
			palm_dir = (body * _slerp_dir(idle_palm, greet_palm, Vector3(-1.0, 0.0, 0.0), lift_u)).normalized()
			thumb = (body * _slerp_dir(Vector3(0.25, 0.88, 0.40).normalized(), Vector3(0.18, 0.92, -0.35).normalized(), Vector3(0.0, 1.0, 0.0), lift_u)).normalized()
			arc_out = 0.050
		Emote.TWIRL:
			# Joyful double-arm chibi V-cheer positioned forward-outward of the giant Head+Cap.
			# Keep reach ~0.248m (< 0.282m max) so the elbow bends cleanly DOWN below the hair bob (Y<0.80).
			var pump := clampf((raw_rel_sh_m.y - 0.30) * 0.22, -0.015, 0.022) + sin(phase * TAU * 3.0 + (0.0 if left else 0.7)) * 0.018
			var lat_nudge := clampf(side * raw_rel_sh_m.x * 0.08, -0.006, 0.012)
			var target_sh_m := Vector3(
				side * (0.198 + lat_nudge),
				0.075 + pump,
				0.142 + maxf(0.0, raw_rel_sh_m.z * 0.06)
			)
			target_wrist = shoulder + body * (target_sh_m * s)
			pole = body * Vector3(side * 0.65, -1.0, 0.65)
			palm_dir = (body * Vector3(side * 0.58, 0.77, 0.26)).normalized()
			thumb = (body * Vector3(-side * 0.80, 0.54, 0.24)).normalized()
			arc_out = 0.085
		Emote.SIT:
			# Cozy seated rest: hands placed comfortably outside the satchel (left) & right thigh (right),
			# gently following the torso's breathing/leaning sway while never touching head, torso, bag, or thighs.
			var sit_x := 0.320 if left else -0.275
			var sit_y := sh_rel_hip_m.y - (0.145 if left else 0.165)
			var sit_z := sh_rel_hip_m.z + (0.075 if left else 0.095)
			target_wrist = hip + body * (Vector3(sit_x, sit_y, sit_z) * s)
			pole = body * Vector3(side * 0.96, -0.22, -0.60)
			palm_dir = (body * Vector3(side * 0.28, -0.50, 0.82)).normalized()
			thumb = (body * Vector3(-side * 0.72, 0.65, 0.24)).normalized()
			arc_out = 0.060
		_:
			return

	# Interpolate smoothly from/to the idle carry pose along an outward clearance arc.
	var blended_wrist := (idle_pose.wrist as Vector3).lerp(target_wrist, u)
	if arc_out > 0.0:
		var arc := 4.0 * u * (1.0 - u)
		blended_wrist += body.x * (side * arc_out * s * arc)
	var out_fallback := (body.x * side + body.z * 0.25).normalized()
	var blended_pole := _slerp_dir((idle_pose.pole as Vector3).normalized(), pole.normalized(), out_fallback, u)
	var blended_palm := _slerp_dir((idle_pose.palm_dir as Vector3).normalized(), palm_dir.normalized(), out_fallback, u)
	var blended_thumb := _slerp_dir((idle_pose.thumb as Vector3).normalized(), thumb.normalized(), body.y, u)

	# Enforce all real-time anatomical safety envelopes (Head+Cap, Torso, Satchel, Thighs, Ground).
	var cleared_wrist := _enforce_arm_clearance(left, blended_wrist, body, char_to_skel, hip, shoulder, upper_len + fore_len)

	# Also verify both elbow and forearm midpoint clear Head, Torso, and Satchel; bias pole outward if needed.
	var aim := (cleared_wrist - shoulder).limit_length((upper_len + fore_len) * 0.988)
	var length := aim.length()
	if length > 0.0001:
		var dir := aim / length
		var along := (length * length + upper_len * upper_len - fore_len * fore_len) / (2.0 * length)
		var bend := sqrt(maxf(0.0, upper_len * upper_len - along * along))
		var perp := blended_pole.slide(dir)
		if perp.length_squared() < 0.0001:
			perp = (body.x * side - body.y).slide(dir)
		var elbow_pos := shoulder + dir * along + perp.normalized() * bend
		var pushed_elbow := _enforce_arm_clearance(left, elbow_pos, body, char_to_skel, hip, shoulder, upper_len * 1.15)
		if pushed_elbow.distance_squared_to(elbow_pos) > 0.000001:
			var push_dir := (pushed_elbow - shoulder).slide(dir)
			if push_dir.length_squared() > 0.0001:
				blended_pole = blended_pole.lerp(push_dir.normalized(), 0.60).normalized()

	_apply_arm_ik(left, cleared_wrist, blended_pole, blended_palm, blended_thumb, weight, 0.50)

func _slerp_dir(from_dir: Vector3, to_dir: Vector3, fallback_mid: Vector3, t: float) -> Vector3:
	var a := from_dir.normalized()
	var b := to_dir.normalized()
	var d := clampf(a.dot(b), -1.0, 1.0)
	if d > 0.9995:
		return a.lerp(b, t).normalized()
	var axis := a.cross(b)
	if axis.length_squared() < 0.002:
		# Near-opposite directions: rotate smoothly through fallback_mid (outward horizontal)
		# so the wrist never whips 180 degrees through zero at t=0.5.
		var mid := fallback_mid.slide(a)
		if mid.length_squared() < 0.0001:
			mid = Vector3.UP.cross(a)
		mid = mid.normalized()
		if t < 0.5:
			return _slerp_dir(a, mid, fallback_mid, t * 2.0)
		return _slerp_dir(mid, b, fallback_mid, (t - 0.5) * 2.0)
	var angle := acos(d)
	return (Quaternion(axis.normalized(), angle * t) * a).normalized()

func _enforce_arm_clearance(left: bool, point: Vector3, body: Basis, char_to_skel: Basis, hip: Vector3, shoulder: Vector3, max_reach: float) -> Vector3:
	var p := point
	var s := _m_to_skel
	var side := 1.0 if left else -1.0

	# 1. Head + Red Cap ellipsoid (tracks live Head bone pose)
	if _b_head >= 0:
		var head_xf := _rig.get_bone_global_pose(_b_head)
		var head_center := head_xf * _head_local_center
		var rel_head := body.inverse() * (p - head_center)
		var rx := 0.395 * s
		var ry := 0.295 * s
		var rz := 0.370 * s
		var q := Vector3(rel_head.x / rx, rel_head.y / ry, rel_head.z / rz)
		var q_len := q.length()
		if q_len < 1.0:
			var pen := clampf(1.0 - q_len, 0.0, 1.0)
			var bias := smoothstep(0.0, 0.35, pen)
			var raw_dir := (q / q_len) if q_len > 0.01 else Vector3(side, -0.25, 0.30).normalized()
			var biased_dir := Vector3(raw_dir.x + side * 0.55, raw_dir.y, maxf(raw_dir.z, 0.20)).normalized()
			var out_dir := raw_dir.lerp(biased_dir, bias).normalized()
			var pushed := Vector3(out_dir.x * rx, out_dir.y * ry, out_dir.z * rz)
			p = head_center + body * pushed

	# 2. Torso + Coat capsule (Hip -> Spine02)
	if _b_spine2 >= 0:
		var a := hip - body.y * (0.04 * s)
		var b := _rig.get_bone_global_pose(_b_spine2).origin + body.y * (0.04 * s)
		var ab := b - a
		var ab_len2 := ab.length_squared()
		if ab_len2 > 0.00001:
			var t := clampf((p - a).dot(ab) / ab_len2, 0.0, 1.0)
			var closest := a + ab * t
			var diff := p - closest
			var diff_xz := diff.slide(body.y)
			var min_r := 0.215 * s
			var dist := diff_xz.length()
			if dist < min_r:
				var pen := clampf(1.0 - dist / min_r, 0.0, 1.0)
				var raw_xz := (diff_xz / dist) if dist > 0.0005 else (body.x * side)
				var biased_xz := (raw_xz + body.x * (side * 0.65)).normalized() if raw_xz.dot(body.x * side) < 0.25 else raw_xz
				var out_xz := raw_xz.lerp(biased_xz, smoothstep(0.0, 0.30, pen)).normalized()
				p = closest + body.y * diff.dot(body.y) + out_xz * min_r

	# 3. Left Satchel ellipsoid (tracks live L_Thigh bone pose)
	if _b_l_thigh >= 0:
		var thigh_xf := _rig.get_bone_global_pose(_b_l_thigh)
		var bag_center := thigh_xf * _satchel_local_center
		var rel_bag := body.inverse() * (p - bag_center)
		var bx := 0.125 * s
		var by := 0.175 * s
		var bz := 0.175 * s
		var qb := Vector3(rel_bag.x / bx, rel_bag.y / by, rel_bag.z / bz)
		var qb_len := qb.length()
		if qb_len < 1.0:
			var pen := clampf(1.0 - qb_len, 0.0, 1.0)
			var raw_b := (qb / qb_len) if qb_len > 0.01 else Vector3(side, 0.2, 0.2).normalized()
			var biased_b := Vector3(maxf(raw_b.x, 0.65) if left else minf(raw_b.x, -0.65), maxf(raw_b.y, 0.15), raw_b.z).normalized()
			var out_b := raw_b.lerp(biased_b, smoothstep(0.0, 0.30, pen)).normalized()
			p = bag_center + body * Vector3(out_b.x * bx, out_b.y * by, out_b.z * bz)

	# 4. Left & Right Thigh capsules (especially critical when seated)
	for th_pair in [[_b_l_thigh, _b_l_calf, 1.0], [_b_r_thigh, _b_r_calf, -1.0]]:
		var th_b: int = th_pair[0]
		var ca_b: int = th_pair[1]
		if th_b < 0 or ca_b < 0:
			continue
		var a := _rig.get_bone_global_pose(th_b).origin
		var b := _rig.get_bone_global_pose(ca_b).origin
		var ab := b - a
		var ab_len2 := ab.length_squared()
		if ab_len2 > 0.00001:
			var t := clampf((p - a).dot(ab) / ab_len2, 0.0, 1.0)
			var closest := a + ab * t
			var diff := p - closest
			var min_r := 0.165 * s
			var d := diff.length()
			if d < min_r:
				var pen := clampf(1.0 - d / min_r, 0.0, 1.0)
				var raw_d := (diff / d) if d > 0.0005 else (body.x * side + body.y * 0.4).normalized()
				var biased_d := (raw_d + body.x * (side * 0.60) + body.y * 0.25).normalized() if raw_d.dot(body.x * side) < 0.35 else raw_d
				var push_dir := raw_d.lerp(biased_d, smoothstep(0.0, 0.30, pen)).normalized()
				p = closest + push_dir * min_r

	# 5. Ground plane clearance
	var min_y := _floor_y_skel + 0.08 * s
	var py := p.dot(char_to_skel.y)
	if py < min_y:
		p += char_to_skel.y * (min_y - py)

	# Respect physical arm reach from shoulder
	return shoulder + (p - shoulder).limit_length(max_reach * 0.988)

func _apply_arm_ik(left: bool, target_wrist: Vector3, pole: Vector3, palm_dir: Vector3, thumb: Vector3, weight: float, shoulder_align_mix: float = 0.55) -> void:
	var upper := _b_l_upperarm if left else _b_r_upperarm
	var forearm := _b_l_forearm if left else _b_r_forearm
	var hand := _b_l_hand if left else _b_r_hand
	if upper < 0 or forearm < 0 or hand < 0:
		return
	var shoulder := _rig.get_bone_global_pose(upper).origin
	var elbow := _rig.get_bone_global_pose(forearm).origin
	var wrist := _rig.get_bone_global_pose(hand).origin
	var upper_len := shoulder.distance_to(elbow)
	var fore_len := elbow.distance_to(wrist)
	if upper_len < 0.0001 or fore_len < 0.0001:
		return
	var aim := (target_wrist - shoulder).limit_length((upper_len + fore_len) * 0.990)
	var length := aim.length()
	if length < 0.0001:
		return
	var dir := aim / length
	var along := (length * length + upper_len * upper_len - fore_len * fore_len) / (2.0 * length)
	var bend := sqrt(maxf(0.0, upper_len * upper_len - along * along))
	var pole_perp := pole.slide(dir)
	if pole_perp.length_squared() < 0.0001:
		pole_perp = Vector3.UP.cross(dir)
		if pole_perp.length_squared() < 0.0001:
			pole_perp = Vector3.RIGHT.cross(dir)
	var upper_dir := dir * along + pole_perp.normalized() * bend
	var fore_dir := (aim - upper_dir).normalized()

	var safe_palm := palm_dir.normalized() if not palm_dir.is_zero_approx() else fore_dir
	var safe_thumb := thumb.slide(safe_palm)
	if safe_thumb.length_squared() < 0.0001:
		safe_thumb = Vector3.UP.slide(safe_palm)
		if safe_thumb.length_squared() < 0.0001:
			safe_thumb = Vector3.RIGHT.slide(safe_palm)
	var hand_delta := Basis.looking_at(safe_palm, safe_thumb.normalized()) * (_left_palm if left else _right_palm)
	var fore_rest := _rig.get_bone_global_rest(forearm)
	var hand_rest := _rig.get_bone_global_rest(hand)
	var upper_rest := _rig.get_bone_global_rest(upper)
	var delta_upper := hand_delta * (fore_rest.origin - upper_rest.origin).normalized()
	var natural_upper := Basis(Quaternion(delta_upper, upper_dir.normalized())) * hand_delta * upper_rest.basis
	var reach_rest := hand_delta * (hand_rest.origin - fore_rest.origin).normalized()
	var natural_forearm := Basis(Quaternion(reach_rest, fore_dir)) * hand_delta * fore_rest.basis
	var parent := _rig.get_bone_global_pose(_rig.get_bone_parent(upper)).basis.orthonormalized()
	var neutral := parent * _rig.get_bone_rest(upper).basis
	var aligned := Basis(Quaternion(neutral.y.normalized(), upper_dir.normalized())) * neutral
	natural_upper = natural_upper.slerp(aligned, shoulder_align_mix)
	_blend_pose(upper, parent.inverse() * natural_upper, weight)
	_blend_pose(forearm, natural_upper.inverse() * natural_forearm, weight)
	_blend_pose(hand, natural_forearm.inverse() * hand_delta * hand_rest.basis, weight)

func _run_arms(axes: Basis, weight: float) -> void:
	if _b_l_foot < 0 or _b_r_foot < 0 or _b_l_calf < 0 or _b_r_calf < 0:
		return
	# Use the actual knees and ankles rather than a second gait timer. The
	# knee leads the ankle, so their blend keeps the hand swing continuous.
	# Keep the last footfall while the run fades into the baked jump.
	if not baked_action_active:
		var knees := _rig.get_bone_global_pose(_b_r_calf).origin - _rig.get_bone_global_pose(_b_l_calf).origin
		var feet := _rig.get_bone_global_pose(_b_r_foot).origin - _rig.get_bone_global_pose(_b_l_foot).origin
		# Peak combined separation along +Z in the imported rig's units.
		_stride = clampf((knees + feet).dot(axes.z) / 0.43, -1.0, 1.0)
	_run_arm(true, axes, _stride, weight)
	_run_arm(false, axes, -_stride, weight)

func _run_arm(left: bool, axes: Basis, swing: float, weight: float) -> void:
	var upper := _b_l_upperarm if left else _b_r_upperarm
	var fore := _b_l_forearm if left else _b_r_forearm
	var hand := _b_l_hand if left else _b_r_hand
	if upper < 0 or fore < 0 or hand < 0:
		return
	var side := 1.0 if left else -1.0
	var shoulder := _rig.get_bone_global_pose(upper).origin
	var hip := _rig.get_bone_global_pose(_b_hip).origin
	# +X is the bag side. Compensate for chest swivel relative to the hip
	# using the upper arm length in skeleton space (0.107 for this rig).
	var shoulder_x := side * (shoulder - hip).dot(axes.x)
	var upper_dir: Vector3
	var fore_dir: Vector3
	var hand_dir: Vector3
	var thumb: Vector3
	if left:
		# Match the right arm's natural pendulum swing, routing the forearm
		# cleanly outside the left satchel only on the back half of the stride.
		var back := (1.0 - swing) * 0.5
		var bag_pass := smoothstep(0.18, 0.90, back)
		var target_elbow_x := 0.155 + 0.044 * bag_pass
		var lat_x := clampf((target_elbow_x - shoulder_x) / 0.107, 0.05, 0.92)
		var sag := sqrt(maxf(0.05, 1.0 - lat_x * lat_x))
		var pitch := deg_to_rad(-47.0 + 58.0 * swing)
		var fore_pitch := pitch + deg_to_rad(88.0 + 5.0 * swing)
		var elbow_x := shoulder_x + lat_x * 0.107
		var wrist_clear := maxf(0.0, (0.204 - elbow_x) / 0.097) * bag_pass
		var fore_x := lerpf(-0.08, 0.22, back) + wrist_clear * 0.65
		upper_dir = (axes * Vector3(lat_x, -cos(pitch) * sag, sin(pitch) * sag)).normalized()
		fore_dir = (axes * Vector3(fore_x, -cos(fore_pitch), sin(fore_pitch))).normalized()
		hand_dir = (fore_dir - axes.y * 0.10 - axes.x * (0.04 + 0.12 * bag_pass)).normalized()
		thumb = axes * Vector3(0.0, sin(fore_pitch), cos(fore_pitch))
	else:
		var lateral := (0.151 - shoulder_x) / 0.107
		var pitch := deg_to_rad(-38.0 + 49.0 * swing)
		var fore_pitch := pitch + deg_to_rad(83.0 + 8.0 * swing)
		upper_dir = (axes * Vector3(side * lateral, -cos(pitch), sin(pitch))).normalized()
		fore_dir = (axes * Vector3(-0.07 + 0.20 * swing, -cos(fore_pitch), sin(fore_pitch))).normalized()
		hand_dir = (fore_dir - axes.y * 0.10).normalized()
		thumb = axes * Vector3(0.0, sin(fore_pitch), cos(fore_pitch))
	# Align each segment's rest axis, preserving its length and palm twist.
	var palm := Basis.looking_at(hand_dir, thumb) * (_left_palm if left else _right_palm)
	var upper_rest := _rig.get_bone_global_rest(upper).basis
	var fore_rest := _rig.get_bone_global_rest(fore).basis
	var upper_pose := Basis(Quaternion((palm * upper_rest.y).normalized(), upper_dir)) * palm * upper_rest
	var fore_pose := Basis(Quaternion((palm * fore_rest.y).normalized(), fore_dir)) * palm * fore_rest
	var parent := _rig.get_bone_global_pose(_rig.get_bone_parent(upper)).basis.orthonormalized()
	_blend_pose(upper, parent.inverse() * upper_pose, weight)
	_blend_pose(fore, upper_pose.inverse() * fore_pose, weight)
	_blend_pose(hand, fore_pose.inverse() * palm * _rig.get_bone_global_rest(hand).basis, weight)

func _limit_wrist(hand: int) -> void:
	if hand < 0:
		return
	var rest := _rig.get_bone_rest(hand).basis.get_rotation_quaternion().normalized()
	var current := _rig.get_bone_pose_rotation(hand).normalized()
	var angle := rest.angle_to(current)
	# Fade toward neutral before a 180-degree flip can reverse the twist axis.
	var limit := deg_to_rad(38.0) * (1.0 - smoothstep(deg_to_rad(115.0), PI, angle))
	if angle > limit:
		_rig.set_bone_pose_rotation(hand, rest.slerp(current, limit / angle))

func _clear_lowered_arm(left: bool, body: Basis, char_to_skel: Basis, upright: float, weight: float) -> void:
	var upper := _b_l_upperarm if left else _b_r_upperarm
	var forearm := _b_l_forearm if left else _b_r_forearm
	var hand := _b_l_hand if left else _b_r_hand
	if upper < 0 or forearm < 0 or hand < 0:
		return

	var hip := _rig.get_bone_global_pose(_b_hip).origin
	var shoulder := _rig.get_bone_global_pose(upper).origin
	var elbow := _rig.get_bone_global_pose(forearm).origin
	var wrist := _rig.get_bone_global_pose(hand).origin
	var reach := wrist - shoulder
	var lowered := smoothstep(0.105, 0.158, -reach.dot(body.y)) * upright

	# Keep the carry pose stable during walk/run blends.
	var ik := lerpf(lowered, 1.0, smoothstep(0.0, 0.10, run_weight)) if not baked_action_active else lowered
	if ik < 1.0:
		_gait_arm(left, upper, forearm, hand, body, lowered, weight)
	if ik <= 0.001:
		return

	# Keep the left hand resting on the flap through the walk cycle. The
	# free hand follows the original swing with a relaxed elbow bend.
	var upper_len := shoulder.distance_to(elbow)
	var fore_len := elbow.distance_to(wrist)
	if upper_len < 0.0001 or fore_len < 0.0001:
		return
	var on_bag := left and _b_l_thigh >= 0
	var aim: Vector3
	var pole: Vector3
	var bag_basis := Basis.IDENTITY
	if on_bag:
		var thigh := _rig.get_bone_global_pose(_b_l_thigh)
		aim = (thigh * _satchel_wrist - shoulder).limit_length((upper_len + fore_len) * 0.993)
		pole = body * Vector3(0.53, -0.78, -1.0)
		bag_basis = (thigh.basis * _thigh_bind_inverse * char_to_skel).orthonormalized()
	else:
		var side := 1.0 if left else -1.0
		var stride := clampf((wrist - hip).dot(body.z) - 0.022, -0.075, 0.075)
		var z := 0.021 + stride * lerpf(0.22, 0.87, walk_weight)
		var horizontal := body * Vector3(side * 0.157, 0.0, z) - (shoulder - hip).slide(body.y)
		var reach_limit := (upper_len + fore_len) * 0.983
		horizontal = horizontal.limit_length(reach_limit * 0.775)
		aim = horizontal - body.y * sqrt(reach_limit * reach_limit - horizontal.length_squared())
		pole = body * Vector3(side * 0.95, 0.0, -1.0)

	# Solve the elbow triangle with the existing segment lengths.
	var length := aim.length()
	if length < 0.0001:
		return
	var dir := aim / length
	var along := (length * length + upper_len * upper_len - fore_len * fore_len) / (2.0 * length)
	var bend := sqrt(maxf(0.0, upper_len * upper_len - along * along))
	var upper_dir := dir * along + pole.slide(dir).normalized() * bend
	var fore_dir := (aim - upper_dir).normalized()

	# Follow the flap's slope with the fingers. Share twist between the
	# palm and shoulder so neither the cuff nor the shoulder bulges.
	var palm_dir := bag_basis * Vector3(0.12, -0.65, 0.75) if on_bag else (-body.y).lerp(fore_dir, 0.43)
	var thumb := bag_basis * Vector3(-0.25, 0.35, 1.0) if on_bag else body.z
	var hand_delta := Basis.looking_at(palm_dir, thumb) * (_left_palm if left else _right_palm)
	var fore_rest := _rig.get_bone_global_rest(forearm)
	var hand_rest := _rig.get_bone_global_rest(hand)
	var upper_rest := _rig.get_bone_global_rest(upper)
	var delta_upper := hand_delta * (fore_rest.origin - upper_rest.origin).normalized()
	var natural_upper := Basis(Quaternion(delta_upper, upper_dir.normalized())) * hand_delta * upper_rest.basis
	var reach_rest := hand_delta * (hand_rest.origin - fore_rest.origin).normalized()
	var natural_forearm := Basis(Quaternion(reach_rest, fore_dir)) * hand_delta * fore_rest.basis
	var parent := _rig.get_bone_global_pose(_rig.get_bone_parent(upper)).basis.orthonormalized()
	var neutral := parent * _rig.get_bone_rest(upper).basis
	var aligned := Basis(Quaternion(neutral.y.normalized(), upper_dir.normalized())) * neutral
	natural_upper = natural_upper.slerp(aligned, 0.55)
	var amount := weight * ik
	_blend_pose(upper, parent.inverse() * natural_upper, amount)
	_blend_pose(forearm, natural_upper.inverse() * natural_forearm, amount)
	_blend_pose(hand, natural_forearm.inverse() * hand_delta * hand_rest.basis, amount)
	if left:
		# Clear the flap as a raised arm returns to the carry pose.
		var transition := 4.0 * ik * (1.0 - ik)
		_apply_char_rot(upper, body, 0.0, 0.0, deg_to_rad(18.0) * transition * weight)

func _blend_pose(bone: int, target: Basis, weight: float) -> void:
	var goal := target.orthonormalized().get_rotation_quaternion().normalized()
	_rig.set_bone_pose_rotation(bone, _rig.get_bone_pose_rotation(bone).normalized().slerp(goal, weight))

func _gait_arm(left: bool, upper: int, forearm: int, hand: int, char_to_skel: Basis, lowered: float, weight: float) -> void:
	var rest_weight := weight * (lerpf(0.15, 1.0, lowered) if baked_action_active else 1.0)
	_blend_pose(upper, _rig.get_bone_rest(upper).basis, (0.77 if left else 0.54) * rest_weight)
	_blend_pose(forearm, _rig.get_bone_rest(forearm).basis, (0.35 if left else 0.25) * rest_weight)
	var amount := lowered * weight
	var pitch := deg_to_rad(16.0 if left else 0.0) * amount
	var yaw := deg_to_rad(23.0 if left else 0.0) * amount
	var roll := deg_to_rad(-2.0 if left else -16.0) * amount
	var bend := deg_to_rad(-11.0 if left else 26.0) * amount
	_apply_char_rot(upper, char_to_skel, pitch, yaw, roll)
	_apply_char_rot(forearm, char_to_skel, 0.0, 0.0, bend)
	_apply_char_rot(hand, char_to_skel, -pitch * 0.35, 0.0, -(roll + bend) * 0.35)

func _apply_char_rot(bone_idx: int, char_to_skel: Basis, pitch_x: float, yaw_y: float, roll_z: float) -> void:
	if bone_idx < 0:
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

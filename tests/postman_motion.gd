extends SceneTree
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tests/postman_motion.gd -- /tmp/postman_motion.json

var world: Node3D
var player: PlayerPostman
var checks: Array[Dictionary] = []
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(label: String, ok: bool, detail: String = "") -> void:
	var row := {"name": label, "status": "passed" if ok else "failed"}
	if not detail.is_empty():
		row["message"] = detail
	checks.append(row)
	print("[%s] %s%s" % ["PASS" if ok else "FAIL", label, "" if detail.is_empty() else " (" + detail + ")"])
	if not ok:
		failures += 1
		push_error(label + ("" if detail.is_empty() else " — " + detail))

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _max_seam(anim: Animation) -> Vector2:
	var max_rot := 0.0
	var max_pos := 0.0
	for tr in anim.get_track_count():
		var cnt := anim.track_get_key_count(tr)
		if cnt < 2:
			continue
		var tt := anim.track_get_type(tr)
		if tt == Animation.TYPE_ROTATION_3D:
			var q0: Quaternion = (anim.track_get_key_value(tr, 0) as Quaternion).normalized()
			var q1: Quaternion = (anim.track_get_key_value(tr, cnt - 1) as Quaternion).normalized()
			if q0.dot(q1) < 0.0:
				q1 = -q1
			max_rot = maxf(max_rot, rad_to_deg(q0.angle_to(q1)))
		elif tt == Animation.TYPE_POSITION_3D:
			var p0: Vector3 = anim.track_get_key_value(tr, 0)
			var p1: Vector3 = anim.track_get_key_value(tr, cnt - 1)
			max_pos = maxf(max_pos, p0.distance_to(p1))
	return Vector2(max_rot, max_pos)

# Sample the final pose, including the idle / look-around / walk crossfades.
# Measure the left hand in the flap's moving frame and the relaxed right arm
# relative to the hips, including when the upper body turns to look around.
func _check_arm_clearance() -> void:
	var model := PlayerPostman.new()
	root.add_child(model)
	model.set_physics_process(false)
	var rig := model._rig
	var anim := model._anim_player
	var modifier := model._rig_modifier
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var to_body := model._body_pivot.global_basis.inverse() * rig.global_basis
	var hip := rig.find_bone("Hip")
	var hands := [rig.find_bone("L_Hand"), rig.find_bone("R_Hand")]
	var elbows := [rig.find_bone("L_Forearm"), rig.find_bone("R_Forearm")]
	var tips := [rig.find_bone("L_Mid3"), rig.find_bone("R_Mid3")]
	var thigh := rig.find_bone("L_Thigh")
	var bind_hip := rig.get_bone_global_rest(hip).origin
	var thigh_rest := rig.get_bone_global_rest(thigh)
	var fingers := PackedInt32Array()
	for side in ["L_", "R_"]:
		for digit in ["Thumb", "Index", "Mid", "Ring", "Pinky"]:
			for joint in range(1, 4):
				fingers.append(rig.find_bone(side + digit + str(joint)))
	var max_curl := 0.0
	var max_offset := 0.0
	var max_wrist := 0.0
	var max_step := 0.0
	for clip: String in [model._anim_idle, model._anim_look, model._anim_walk, model._anim_run, model._anim_sit]:
		modifier.baked_action_active = clip == model._anim_look or clip == model._anim_sit
		modifier.emote_id = PostmanRigModifier.Emote.SIT if clip == model._anim_sit else 0
		modifier.emote_blend = 1.0 if clip == model._anim_sit else 0.0
		anim.play(clip, 0.28)
		var flap_error := 0.0
		var elbow_height := -INF
		var free_drop := INF
		var free_radius := Vector2(INF, 0.0)
		var swing_min := Vector2(INF, INF)
		var swing_max := -swing_min
		var previous := [Quaternion.IDENTITY, Quaternion.IDENTITY]
		var fps := 60.0 if clip == model._anim_sit else 15.0
		for frame in ceili(anim.get_animation(clip).length * fps):
			await process_frame
			modifier.walk_weight = move_toward(modifier.walk_weight, 1.0 if clip == model._anim_walk else 0.0, 0.25)
			modifier.run_weight = move_toward(modifier.run_weight, 1.0 if clip == model._anim_run else 0.0, 0.25)
			anim.advance(1.0 / fps)
			await rig.skeleton_updated
			for bone in fingers:
				var rest := rig.get_bone_rest(bone)
				max_offset = maxf(max_offset, rig.get_bone_pose_position(bone).distance_to(rest.origin))
				max_curl = maxf(max_curl, rig.get_bone_pose_rotation(bone).angle_to(rest.basis.get_rotation_quaternion()))
			var center := rig.get_bone_global_pose(hip).origin
			for side in 2:
				var hand: int = hands[side]
				var wrist := rig.get_bone_pose_rotation(hand)
				max_wrist = maxf(max_wrist, wrist.angle_to(rig.get_bone_rest(hand).basis.get_rotation_quaternion()))
				if frame > 0 and clip == model._anim_sit:
					max_step = maxf(max_step, wrist.angle_to(previous[side]))
				previous[side] = wrist
				var pos := to_body * (rig.get_bone_global_pose(hand).origin - center)
				var tip := rig.get_bone_global_pose(tips[side]).origin
				elbow_height = maxf(elbow_height, (to_body * (rig.get_bone_global_pose(elbows[side]).origin - center)).y)
				if side == 0:
					# In bind space the middle fingertip lies by the clasp, on
					# the upper outside face of the flap. Allow 15 mm of drift.
					var bind_tip := thigh_rest * (rig.get_bone_global_pose(thigh).affine_inverse() * tip)
					var flap_tip := to_body * (bind_tip - bind_hip)
					flap_error = maxf(flap_error, flap_tip.distance_to(Vector3(0.256, 0.044, 0.125)))
				else:
					var radius := Vector2(pos.x, pos.z).length()
					free_radius.x = minf(free_radius.x, radius)
					free_radius.y = maxf(free_radius.y, radius)
					free_drop = minf(free_drop, pos.y - (to_body * (tip - center)).y)
				if frame > 4:
					swing_min[side] = minf(swing_min[side], pos.z)
					swing_max[side] = maxf(swing_max[side], pos.z)
		var swing := swing_max - swing_min
		if clip == model._anim_run:
			_check("奔跑保留双臂前后摆动", swing.x > 0.18 and swing.y > 0.18, "swing=%s m" % swing)
		elif clip != model._anim_sit:
			_check("%s 左手轻扶包盖，双肘放低，右手自然垂在髋侧" % clip,
				flap_error < 0.015 and elbow_height < 0.19 and free_drop > 0.095
				and free_radius.x > 0.19 and free_radius.y < 0.265
				and (clip != model._anim_walk or swing.y > 0.10),
				"flap error=%.4f, elbow y=%.3f, free hand drop=%.3f, swing=%s m" % [flap_error, elbow_height, free_drop, swing])
	_check("手指保持原骨长和轻弯，手腕旋转受限且坐姿无翻转",
		max_offset < 0.0001 and max_curl < deg_to_rad(9.0) and max_wrist < deg_to_rad(39.0) and max_step < deg_to_rad(18.0),
		"offset=%.6f, curl=%.1f°, wrist=%.1f°, step=%.1f°" % [max_offset, rad_to_deg(max_curl), rad_to_deg(max_wrist), rad_to_deg(max_step)])
	model.queue_free()

# Sample the final modified skeleton on flat ground at the gameplay tick rate.
# Visual-root coordinates are metres relative to Hip, +X bag side, +Z forward.
func _check_run_swing() -> void:
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 0.2, 80)
	col.shape = box
	floor_body.position.y = -0.1
	floor_body.add_child(col)
	root.add_child(floor_body)
	var runner := PlayerPostman.new()
	root.add_child(runner)
	var rig := runner._rig
	var hip := rig.find_bone("Hip")
	var left_upper := rig.find_bone("L_Upperarm")
	var left_fore := rig.find_bone("L_Forearm")
	var left := rig.find_bone("L_Hand")
	var right := rig.find_bone("R_Hand")
	var left_foot := rig.find_bone("L_Foot")
	var right_foot := rig.find_bone("R_Foot")
	var left_tip := rig.find_bone("L_Mid3")
	var right_tip := rig.find_bone("R_Mid3")
	var prev := [Vector3.ZERO, Vector3.ZERO]
	var was_air := false
	var jump_edges := 0
	var edge_step := 0.0
	var pace_step := 0.0
	var max_span := 0.0
	var opposed := 0
	var samples := 0
	var min_z := Vector2(INF, INF)
	var max_z := -min_z
	var min_left_y := INF
	var max_left_bend := 0.0
	for frame in 290:
		match frame:
			15: Input.action_press("move_down")
			43: Input.action_press("sprint")
			130: Input.action_press("jump")
			149: Input.action_release("jump")
			194: Input.action_release("sprint")
			218: Input.action_release("move_down")
		await physics_frame
		await rig.skeleton_updated
		var axes := runner._visual_root.global_basis.inverse() * rig.global_basis
		var center := rig.get_bone_global_pose(hip).origin
		var l := axes * (rig.get_bone_global_pose(left).origin - center)
		var r := axes * (rig.get_bone_global_pose(right).origin - center)
		var step := maxf(l.distance_to(prev[0]), r.distance_to(prev[1]))
		var air := not runner.is_on_floor()
		if frame >= 43 and air != was_air:
			jump_edges += 1
			edge_step = maxf(edge_step, step)
		if frame >= 43 and not air and not was_air:
			pace_step = maxf(pace_step, step)
		was_air = air
		prev[0] = l
		prev[1] = r
		if frame >= 70 and frame < 130:
			var feet := axes * (rig.get_bone_global_pose(right_foot).origin - rig.get_bone_global_pose(left_foot).origin)
			var tips := axes * (rig.get_bone_global_pose(left_tip).origin - rig.get_bone_global_pose(right_tip).origin)
			var lu := axes * (rig.get_bone_global_pose(left_fore).origin - rig.get_bone_global_pose(left_upper).origin)
			var lf := axes * (rig.get_bone_global_pose(left).origin - rig.get_bone_global_pose(left_fore).origin)
			max_left_bend = maxf(max_left_bend, rad_to_deg(lu.angle_to(lf)))
			min_left_y = minf(min_left_y, l.y)
			max_span = maxf(max_span, absf(tips.x))
			min_z = min_z.min(Vector2(l.z, r.z))
			max_z = max_z.max(Vector2(l.z, r.z))
			if absf(feet.z) > 0.14:
				samples += 1
				if (l.z - r.z) * feet.z > 0.0:
					opposed += 1
	var swing := max_z - min_z
	_check("小跑时指尖收拢，双臂仍有前后摆幅", max_span < 0.50 and swing.x > 0.18 and swing.y > 0.24, "span=%.3f swing=%s" % [max_span, swing])
	_check("小跑时左臂自然摆回髋侧且不蜷缩悬停", swing.x > 0.24 and min_z.x < 0.08 and min_left_y < 0.10 and max_left_bend < 105.0,
		"l_swing=%.3f l_min_z=%.3f l_min_y=%.3f max_bend=%.1f°" % [swing.x, min_z.x, min_left_y, max_left_bend])
	_check("双臂随对侧脚交替前摆", samples >= 32 and opposed >= samples * 0.85, "%d/%d" % [opposed, samples])
	_check("跑跳起落和走跑切换无单帧甩腕", jump_edges == 2 and edge_step < 0.09 and pace_step < 0.115, "jump=%.3f pace=%.3f" % [edge_step, pace_step])
	# A second jump ends with both movement keys released in midair.
	Input.action_press("move_down")
	Input.action_press("sprint")
	await _frames(65)
	Input.action_press("jump")
	await _frames(14)
	var released_in_air := not runner.is_on_floor()
	Input.action_release("move_down")
	Input.action_release("sprint")
	Input.action_release("jump")
	await _frames(130)
	await rig.skeleton_updated
	var hand := rig.get_bone_global_pose(left).origin
	var flap := rig.get_bone_global_pose(rig.find_bone("L_Thigh")) * runner._rig_modifier._satchel_wrist
	var error := (rig.global_basis * (hand - flap)).length()
	_check("跑跳中松开移动，落地后恢复待机扶包", released_in_air and runner.is_on_floor() and runner._anim_player.current_animation == runner._anim_idle and error < 0.015, "flap error=%.4f" % error)
	runner.queue_free()
	floor_body.queue_free()
	await process_frame

func _run() -> void:
	await _check_arm_clearance()
	await _check_run_swing()
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	player = world._player
	await _frames(20)

	# 1. Full baked animation roster present on upgraded protagonist
	var has_roster := not player._anim_idle.is_empty() and not player._anim_walk.is_empty() \
		and not player._anim_run.is_empty() and player.has_baked_jump() \
		and not player._anim_look.is_empty() and not player._anim_sit.is_empty() \
		and not player._anim_wave.is_empty() and not player._anim_greet.is_empty() \
		and not player._anim_cheer.is_empty()
	_check("升级主角全套真实烘焙动作完整就位", has_roster,
		"idle=%s walk=%s run=%s jump=%s look=%s sit=%s wave=%s greet=%s cheer=%s" % [
			player._anim_idle, player._anim_walk, player._anim_run, player._anim_jump,
			player._anim_look, player._anim_sit, player._anim_wave, player._anim_greet, player._anim_cheer
		])

	# 2. Loop seam closure on walk & run
	var walk_seam := _max_seam(player._anim_player.get_animation(player._anim_walk))
	var run_seam := _max_seam(player._anim_player.get_animation(player._anim_run))
	_check("walk 与 run 循环首尾闭合无跳变",
		walk_seam.x < 0.5 and walk_seam.y < 0.002 and run_seam.x < 0.5 and run_seam.y < 0.002,
		"walk=(%.2f deg, %.4fm) run=(%.2f deg, %.4fm)" % [walk_seam.x, walk_seam.y, run_seam.x, run_seam.y])

	# 3. Ground baseline alignment between idle, walk, and run
	var idle_toe := player._measure_clip_min_toe_y(player._anim_idle)
	var walk_toe := player._measure_clip_min_toe_y(player._anim_walk)
	var run_toe := player._measure_clip_min_toe_y(player._anim_run)
	player._anim_player.play(player._anim_idle)
	await _frames(4)
	_check("idle / walk / run 脚尖基线对齐不嵌地",
		absf(run_toe - idle_toe) < 0.008 and absf(walk_toe - idle_toe) < 0.008 and idle_toe > 0.02,
		"idle=%.4f walk=%.4f run=%.4f" % [idle_toe, walk_toe, run_toe])

	# 4. Real baked jump arc driven by physics velocity, grounded shadow, and soft landing cushion
	var rig: Skeleton3D = player._rig
	var l_hand := rig.find_bone("L_Hand")
	var r_hand := rig.find_bone("R_Hand")
	var hip := rig.find_bone("Hip")
	await rig.skeleton_updated
	var ground_y := player.global_position.y
	var inv0 := player._visual_root.global_transform.affine_inverse()
	var grounded_hip_y := (inv0 * (rig.global_transform * rig.get_bone_global_pose(hip).origin)).y

	_key(KEY_SPACE, true)
	await _frames(14)
	await rig.skeleton_updated
	var peak_y := player.global_position.y
	var air_height := peak_y - ground_y
	var jump_clip_active := player._anim_player.current_animation == player._anim_jump
	var jump_arc_progress := player._jump_arc_u
	var shadow_y := player._shadow_mesh.global_position.y
	var shadow_alpha := player._shadow_mat.albedo_color.a
	_key(KEY_SPACE, false)

	_check("起跳切入真实烘焙跳跃弧并随腾空速度推进",
		air_height > 0.55 and jump_clip_active and jump_arc_progress > 0.15 and jump_arc_progress < 0.90 and player._rig_modifier.air_blend < 0.05,
		"height=%.2fm clip=%s u=%.2f air_blend=%.2f" % [air_height, player._anim_player.current_animation, jump_arc_progress, player._rig_modifier.air_blend])
	_check("滞空时脚底阴影贴地并随高度淡出", player._shadow_mesh.visible and absf(shadow_y - ground_y) < 0.12 and shadow_alpha < 0.24,
		"shadow_y=%.3f vs ground_y=%.3f, alpha=%.2f" % [shadow_y, ground_y, shadow_alpha])

	var peak_recoil := 0.0
	var min_scale_y := 1.0
	for i in 60:
		await physics_frame
		peak_recoil = maxf(peak_recoil, player._land_recoil)
		min_scale_y = minf(min_scale_y, player._body_pivot.scale.y)
		if player.is_on_floor() and i > 10 and peak_recoil > 0.0:
			break
	await _frames(25)
	_check("落地触发柔和缓冲并平滑回正", peak_recoil > 0.25 and min_scale_y < 0.98 and absf(player._body_pivot.scale.y - 1.0) < 0.03,
		"peak_recoil=%.2f, min_scale_y=%.3f, settled=%.3f" % [peak_recoil, min_scale_y, player._body_pivot.scale.y])

	# 5. Jump buffer right before landing triggers a follow-up hop
	_key(KEY_SPACE, true)
	await _frames(2)
	_key(KEY_SPACE, false)
	var descended := false
	var buffered_fired := false
	for i in 55:
		await physics_frame
		if not player.is_on_floor() and player.velocity.y < -1.0 and player.global_position.y - ground_y < 0.35 and not descended:
			descended = true
			_key(KEY_SPACE, true)
			await _frames(1)
			_key(KEY_SPACE, false)
		elif descended and player.velocity.y > 4.0:
			buffered_fired = true
			break
	for i in 60:
		await physics_frame
		if player.is_on_floor():
			break
	await _frames(10)
	_check("落地前预输入跳跃自动衔接起跳", buffered_fired)

	# 6. Phase-matched walk -> run + natural un-forced pivot + gentle turn banking & head lead
	_key(KEY_W, true)
	await _frames(20)
	var walk_anim_active := player._anim_player.current_animation == player._anim_walk
	var walk_scale := player._anim_player.speed_scale
	_key(KEY_SHIFT, true)
	await _frames(30)
	var run_anim_active := player._anim_player.current_animation == player._anim_run
	var run_scale := player._anim_player.speed_scale
	var pivot_y_during_run := absf(player._body_pivot.position.y)
	_check("慢走与奔跑采用自然倍速且无人工上下抖动",
		walk_anim_active and run_anim_active and walk_scale <= 1.50 and run_scale <= 1.40 and pivot_y_during_run < 0.005,
		"walk_scale=%.2f run_scale=%.2f pivot_y=%.4f" % [walk_scale, run_scale, pivot_y_during_run])

	_key(KEY_W, false)
	_key(KEY_A, true)
	var min_bank := 0.0
	var max_head_yaw := 0.0
	for i in 16:
		await physics_frame
		min_bank = minf(min_bank, player._rig_modifier.turn_bank)
		max_head_yaw = maxf(max_head_yaw, player._rig_modifier.head_yaw)
	_key(KEY_A, false)
	_key(KEY_SHIFT, false)
	await _frames(24)
	_check("奔跑转弯触发克制内倾与头部先导",
		min_bank < -0.02 and min_bank > -0.15 and max_head_yaw > 0.02,
		"min_bank=%.3f max_head_yaw=%.3f" % [min_bank, max_head_yaw])

	# 7. Interactable head look-at + gentle hands-up reading + warm post-letter nod
	var spot: InteractableSpot = world._island.post_office_spot
	var offset_from_spot := Vector3(1.4, 0.0, 1.4)
	var spot_pos := spot.global_position
	var stand_pos := Vector3(spot_pos.x + offset_from_spot.x, world._island.get_surface_height(spot_pos.x + offset_from_spot.x, spot_pos.z + offset_from_spot.z) + 0.05, spot_pos.z + offset_from_spot.z)
	player.global_position = stand_pos
	player.velocity = Vector3.ZERO
	var dir_to_spot := (spot_pos - stand_pos)
	dir_to_spot.y = 0.0
	player._visual_root.rotation.y = atan2(dir_to_spot.x, dir_to_spot.z) + 0.65
	await _frames(24)
	var glance_yaw := player._rig_modifier.head_yaw
	player.set_reading(true)
	await _frames(24)
	await rig.skeleton_updated
	var read_blend := player._rig_modifier.reading_blend
	var inv_read := player._visual_root.global_transform.affine_inverse()
	var read_lh := inv_read * (rig.global_transform * rig.get_bone_global_pose(l_hand).origin)
	var read_rh := inv_read * (rig.global_transform * rig.get_bone_global_pose(r_hand).origin)
	player.set_reading(false)
	await _frames(4)
	var nod_active := player._nod_timer > 0.2
	_check("靠近互动点自然偏头注视、轻捧读信与合信点头",
		glance_yaw < -0.20 and read_blend > 0.65 and read_lh.z > 0.06 and read_rh.z > 0.06 and nod_active,
		"glance_yaw=%.3f, read_blend=%.2f, hands_z=(%.2f,%.2f), nod=%s" % [glance_yaw, read_blend, read_lh.z, read_rh.z, nod_active])

	# 8. Sprint skid on abrupt stop
	_key(KEY_W, true)
	_key(KEY_SHIFT, true)
	await _frames(28)
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	var peak_skid := 0.0
	for i in 16:
		await physics_frame
		peak_skid = maxf(peak_skid, player._skid_blend)
	await _frames(20)
	_check("奔跑急停触发柔和刹车缓冲", peak_skid > 0.35, "peak_skid=%.2f" % peak_skid)

	# 9. Real baked emotes: 1 Wave, 2 Greet, 3 Cheer, 4 Sit & instant stand-up
	_key(KEY_1, true)
	await _frames(1)
	_key(KEY_1, false)
	await _frames(24)
	await rig.skeleton_updated
	var wave_clip_ok := player._anim_player.current_animation == player._anim_wave
	var inv_wave := player._body_pivot.global_transform.affine_inverse()
	var wave_rh := inv_wave * (rig.global_transform * rig.get_bone_global_pose(r_hand).origin)
	_check("1 键播放真实烘焙挥手动画（高举挥动）", wave_clip_ok and wave_rh.y > 0.90,
		"clip=%s R_Hand=(%.2f,%.2f,%.2f)" % [player._anim_player.current_animation, wave_rh.x, wave_rh.y, wave_rh.z])

	_key(KEY_2, true)
	await _frames(1)
	_key(KEY_2, false)
	await _frames(20)
	_check("2 键播放真实烘焙致意点头动画", player._anim_player.current_animation == player._anim_greet,
		"clip=%s" % player._anim_player.current_animation)

	_key(KEY_3, true)
	await _frames(1)
	_key(KEY_3, false)
	await _frames(20)
	_check("3 键播放真实烘焙开心欢呼动画", player._anim_player.current_animation == player._anim_cheer,
		"clip=%s" % player._anim_player.current_animation)

	_key(KEY_4, true)
	await _frames(1)
	_key(KEY_4, false)
	await _frames(26)
	await rig.skeleton_updated
	var sit_clip_ok := player._anim_player.current_animation == player._anim_sit
	var inv_sit := player._body_pivot.global_transform.affine_inverse()
	var sit_hip_y := (inv_sit * (rig.global_transform * rig.get_bone_global_pose(hip).origin)).y
	_key(KEY_W, true)
	await _frames(18)
	_key(KEY_W, false)
	await _frames(18)
	await rig.skeleton_updated
	var stood_hip_y := (player._body_pivot.global_transform.affine_inverse() * (rig.global_transform * rig.get_bone_global_pose(hip).origin)).y
	_check("4 键播放真实贴地坐姿并在移动时丝滑起身",
		sit_clip_ok and sit_hip_y < grounded_hip_y - 0.10 and stood_hip_y > sit_hip_y + 0.10,
		"clip=%s hip_y: stand=%.2f sit=%.2f stood=%.2f" % [player._anim_player.current_animation, grounded_hip_y, sit_hip_y, stood_hip_y])

	# 10. Calm quiet-idle baked look_around and instant cancel on movement
	player._idle_quiet_time = player.IDLE_QUIRK_INTERVAL - 0.05
	await _frames(24)
	var look_started := player._anim_player.current_animation == player._anim_look
	_key(KEY_W, true)
	await _frames(10)
	_key(KEY_W, false)
	var look_cancelled := player._quirk_id == 0 and player._anim_player.current_animation != player._anim_look
	_check("静立自动切入真实张望动画且移动即打断", look_started and look_cancelled,
		"started=%s cancelled=%s" % [look_started, look_cancelled])

	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var f := FileAccess.open(args[0], FileAccess.WRITE)
		f.store_string(JSON.stringify(checks, "  "))
		f.close()
	print("Postman motion checks: %d total, %d failures" % [checks.size(), failures])
	quit(1 if failures else 0)

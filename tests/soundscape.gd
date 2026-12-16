extends SceneTree
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tests/soundscape.gd -- /tmp/soundscape.json

var world: Node3D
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
	for _i in count:
		await physics_frame

func _tap(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		await _frames(2)

func _run() -> void:
	world = preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(6)
	world._island.ensure_archipelago_ready()
	await _frames(4)

	var snd = world._soundscape
	var music := root.get_node("MusicManager")
	var expected_keys := [
		&"wind_bed", &"stream_bed", &"propeller_bed",
		&"step_grass", &"step_dirt", &"step_wood", &"step_stone", &"jump",
		&"paper_open", &"paper_close", &"postmark",
		&"book_open", &"page_flip", &"mail_pickup", &"ui_tick",
		&"dialogue_open", &"airship_board", &"airship_dock",
		&"seagull", &"bird", &"cricket",
	]
	var all_streams_ok := snd != null and music.get_child_count() == 2
	for k in expected_keys:
		if not snd._streams.has(k) or (snd._streams[k] as AudioStreamWAV).data.is_empty():
			all_streams_ok = false
	var banks_ok := true
	for surf in [&"grass", &"dirt", &"wood", &"stone"]:
		if not snd._step_banks.has(surf) or (snd._step_banks[surf] as Array).size() != 4:
			banks_ok = false
	var beds_looping: bool = (
		(snd._streams[&"wind_bed"] as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD
		and (snd._streams[&"stream_bed"] as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD
		and (snd._streams[&"propeller_bed"] as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD
	)
	_check("环境音与 4 材质×4 变体脚步拟音完成合成且独立于 MusicManager", all_streams_ok and banks_ok and beds_looping,
		"streams=%d banks=%d music_voices=%d" % [snd._streams.size(), snd._step_banks.size(), music.get_child_count()])

	# 2. Verify surface classification across grass, dirt road, wood pier/bridge, and stone observatory/doorstep
	var s_grass: StringName = snd.detect_surface(Vector3(3.0, 2.0, -4.5), &"meadow")
	var s_dirt: StringName = snd.detect_surface(Vector3(4.7, 1.5, 1.78), &"meadow")
	var s_wood_pier: StringName = snd.detect_surface(Vector3(-12.5, 0.2, 0.2), &"meadow")
	var s_stone_obs: StringName = snd.detect_surface(Vector3(196.0, 47.0, -158.0), &"observatory")
	var s_stone_step: StringName = snd.detect_surface(world._island.doorstep, &"meadow")
	_check("脚步材质自动识别草地、土路、木栈桥与石板路面",
		s_grass == &"grass" and s_dirt == &"dirt" and s_wood_pier == &"wood" and s_stone_obs == &"stone" and s_stone_step == &"stone",
		"grass=%s dirt=%s pier=%s obs=%s step=%s" % [s_grass, s_dirt, s_wood_pier, s_stone_obs, s_stone_step])

	# 3. Verify brook/waterfall proximity swells stream bed while observatory summit stays silent on stream
	var waterfall_pos := Vector3(world._island._stream_center_x(6.5), 1.0, 6.5)
	for _i in 45:
		snd.update_world(0.05, waterfall_pos, false, &"meadow", false)
	var levels_fall: Dictionary = snd.get_ambient_levels()
	for _i in 60:
		snd.update_world(0.05, Vector3(196.0, 48.0, -158.0), false, &"observatory", false)
	var levels_obs: Dictionary = snd.get_ambient_levels()
	_check("环境溪流瀑布随距离动态渐强，高空天文台只留云风",
		float(levels_fall["stream"]) > 0.55 and float(levels_obs["stream"]) < 0.05 and float(levels_obs["wind"]) > 0.22,
		"fall_stream=%.2f obs_stream=%.2f obs_wind=%.2f" % [levels_fall["stream"], levels_obs["stream"], levels_obs["wind"]])

	# 4. Verify airship boarding bell, flying propeller hum, and docking mooring bell
	var airship_ctrl = world._airship_ctrl
	airship_ctrl.board()
	await _frames(2)
	for _i in 40:
		snd.update_world(0.05, airship_ctrl.get_airship_position(), true, &"meadow", false)
	var fly_levels: Dictionary = snd.get_ambient_levels()
	var dock: Dictionary = world._island.archipelago.get_dock_by_id(&"meadow")
	airship_ctrl.begin_docking(dock)
	airship_ctrl._finish_docking()
	for _i in 50:
		snd.update_world(0.05, world._player.global_position, false, &"meadow", false)
	var landed_levels: Dictionary = snd.get_ambient_levels()
	_check("登船铜铃、飞行螺旋桨嗡鸣与靠岸系缆声联动正常",
		int(snd.played_counts.get(&"airship_board", 0)) >= 1
		and int(snd.played_counts.get(&"airship_dock", 0)) >= 1
		and float(fly_levels["propeller"]) > 0.30
		and float(landed_levels["propeller"]) < 0.05,
		"board=%d dock=%d fly_prop=%.2f land_prop=%.2f" % [
			snd.played_counts.get(&"airship_board", 0),
			snd.played_counts.get(&"airship_dock", 0),
			fly_levels["propeller"],
			landed_levels["propeller"],
		])

	# 5. Verify jump, landing, footsteps, album open/flip/close, pickup, letter & postmark SFX triggers
	var player: PlayerPostman = world._player
	player._trigger_jump_feedback()
	player._trigger_land_feedback(-4.2)
	snd.play_footstep(&"wood", false)
	world.mail.pickup_next_wave(world.clock, "meadow")
	await _tap(KEY_TAB)
	await _frames(3)
	await _tap(KEY_2)
	await _frames(3)
	await _tap(KEY_ESCAPE)
	await _frames(3)
	var bench_spot: InteractableSpot = null
	for n in get_nodes_in_group("interactables"):
		if n is InteractableSpot and n.story_id == "bench":
			bench_spot = n
			break
	if bench_spot:
		world._open_letter(bench_spot)
		await _frames(3)
		world._close_letter()
	var sfx_ok := (
		int(snd.played_counts.get(&"jump", 0)) >= 1
		and int(snd.played_counts.get(&"step_wood", 0)) >= 1
		and int(snd.played_counts.get(&"mail_pickup", 0)) >= 1
		and int(snd.played_counts.get(&"book_open", 0)) >= 1
		and int(snd.played_counts.get(&"page_flip", 0)) >= 1
		and int(snd.played_counts.get(&"paper_open", 0)) >= 1
		and int(snd.played_counts.get(&"paper_close", 0)) >= 1
		and int(snd.played_counts.get(&"postmark", 0)) >= 1
	)
	_check("跳跃、脚步、领信、翻页、拆信与盖邮戳音效全部精准触发", sfx_ok, str(snd.played_counts))

	# 6. Verify anti-repeat footstep variation cycling never repeats the exact same index twice
	var no_repeat := true
	var prev_idx := -1
	for _i in 12:
		snd.play_footstep(&"grass", false)
		var cur_idx := int(snd._last_step_var.get(&"grass", -1))
		if cur_idx == prev_idx or cur_idx < 0:
			no_repeat = false
		prev_idx = cur_idx
	_check("连续脚步自动防重复轮换 4 组变体", no_repeat)

	# 6. Verify window unfocus pauses ambient beds and focus resumes cleanly
	world._set_focus(false)
	var paused_ok: bool = snd._wind_player.stream_paused and snd._stream_player.stream_paused and snd._prop_player.stream_paused
	world._set_focus(true)
	var resumed_ok: bool = not snd._wind_player.stream_paused and not snd._stream_player.stream_paused and not snd._prop_player.stream_paused
	_check("失焦暂停环境音轨，回焦顺畅续播", paused_ok and resumed_ok)

	var out_args := OS.get_cmdline_user_args()
	if not out_args.is_empty():
		var f := FileAccess.open(out_args[0], FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(checks, "\t"))
			f.close()
	print("%d soundscape checks, %d failures" % [checks.size(), failures])
	quit(1 if failures > 0 else 0)

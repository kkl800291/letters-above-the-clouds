extends SceneTree
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tests/music.gd -- /tmp/music.json
const AudioSettingsScript := preload("res://scripts/systems/audio_settings.gd")

var checks: Array[Dictionary] = []
var failures := 0
var music: Node

func _initialize() -> void:
	call_deferred("_run")

func _check(label: String, ok: bool, detail: String = "") -> void:
	var row := {"name": label, "status": "passed" if ok else "failed"}
	if not detail.is_empty():
		row["message"] = detail
	checks.append(row)
	if not ok:
		failures += 1
		push_error(label + ("" if detail.is_empty() else " — " + detail))

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _tap(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await _frames(2)

func _playing() -> Array[AudioStreamPlayer]:
	var voices: Array[AudioStreamPlayer] = []
	for child in music.get_children():
		if child is AudioStreamPlayer and child.playing:
			voices.append(child)
	return voices

func _dsp_clean() -> bool:
	for i in 2:
		var lpf := AudioSettingsScript.get_music_voice_lpf(i)
		var rev := AudioSettingsScript.get_music_voice_reverb(i)
		if lpf == null or rev == null:
			return false
		if not is_equal_approx(lpf.cutoff_hz, AudioSettingsScript.LPF_OPEN_HZ):
			return false
		if not is_equal_approx(rev.wet, 0.0):
			return false
	return true

func _stable(suffix: String) -> bool:
	var voices := _playing()
	return voices.size() == 1 and voices[0].stream.resource_path.ends_with("_" + suffix + ".ogg") and is_equal_approx(voices[0].volume_db, -12.0) and _dsp_clean()

func _run() -> void:
	if DisplayServer.get_name() != "headless" or AudioServer.get_driver_name() != "Dummy":
		quit(2)
		return
	music = root.get_node("MusicManager")
	var tracks: Array = [music.MENU] + music.PERIODS
	for i in tracks.size():
		var track := tracks[i] as AudioStreamOggVorbis
		var offset := 1.0 if i == 0 else (1.1 if i == 3 else 0.0)
		_check("原曲导入、循环及起点 " + track.resource_path.get_file(), track.get_length() > 120 and track.loop and is_equal_approx(track.loop_offset, offset))

	# Verify dedicated MusicVoice0/1 sub-buses send to Music and host LPF + Reverb
	var buses_ok := true
	for i in 2:
		var vbus := AudioSettingsScript.BUS_MUSIC_VOICES[i]
		var idx := AudioServer.get_bus_index(vbus)
		var lpf := AudioSettingsScript.get_music_voice_lpf(i)
		var rev := AudioSettingsScript.get_music_voice_reverb(i)
		if idx < 0 or AudioServer.get_bus_send(idx) != AudioSettingsScript.BUS_MUSIC or lpf == null or rev == null:
			buses_ok = false
		if music._voices[i].bus != vbus:
			buses_ok = false
	_check("双声部专属子总线挂载低通与云海混响并汇总至 Music 总线", buses_ok)

	var title := preload("res://scenes/title_room.tscn").instantiate()
	root.add_child(title)
	current_scene = title
	await _frames(65)
	_check("分信室稳定播放主菜单曲且稳态滤镜/混响完全归零", _stable("main_menu"))
	var voice := _playing()[0]
	# The Dummy mixer advances in real time, independently of --fixed-fps.
	OS.delay_msec(125)
	_check("菜单从一秒处起播并实际解码", voice.get_playback_position() >= 1.0)
	var original := voice.get_stream_playback()
	await _tap(KEY_ENTER)
	await _frames(72)
	_check("出门交叉淡化保留菜单解码器", _playing().size() == 2 and voice.get_stream_playback() == original and voice.volume_db < -12.0)
	await _frames(360)
	_check("房间释放后只留晨曲并恢复全频透明", not is_instance_valid(title) and _stable("morning"))
	var world := current_scene
	voice = _playing()[0]
	original = voice.get_stream_playback()
	await _tap(KEY_Y)
	await _tap(KEY_E)
	_check("换季、读信不中断音乐", world._letter_panel.visible and voice.get_stream_playback() == original and _stable("morning"))
	await _tap(KEY_ESCAPE)

	# Natural cross-period transition (5.2s slow breath): morning -> daytime
	var signal_events: Array[Array] = []
	var on_sig := func(from_id: StringName, to_id: StringName): signal_events.append([from_id, to_id])
	music.transition_started.connect(on_sig)
	var bridge_before := int(world._soundscape.played_counts.get(&"music_bridge", 0))
	world.clock.hour = 10.9999
	await _frames(100) # ~1.67s / 5.2s (~32% progress, heart of breath valley!)
	var out_idx := 0 if music._voices[0].stream == music.PERIODS[0] else 1
	var in_idx := 1 - out_idx
	var out_dsp: Dictionary = music.get_voice_dsp_state(out_idx)
	var in_dsp: Dictionary = music.get_voice_dsp_state(in_idx)
	var steady_lin := db_to_linear(-12.0)
	var rms_lin := sqrt(pow(music._voices[0].volume_linear, 2) + pow(music._voices[1].volume_linear, 2))
	var valley_db := linear_to_db(maxf(rms_lin / steady_lin, 0.0001))
	_check("自然跨时段非对称呼吸谷防撞调（-2.5~-6.5dB）",
		_playing().size() == 2 and valley_db <= -2.5 and valley_db >= -6.5,
		"valley=%.2fdB out=%.3f in=%.3f" % [valley_db, music._voices[out_idx].volume_linear / steady_lin, music._voices[in_idx].volume_linear / steady_lin])
	_check("自然跨时段动态低通柔雾与云海混响尾音启用",
		float(out_dsp["cutoff_hz"]) < 12000.0 and float(in_dsp["cutoff_hz"]) < 12000.0
		and float(out_dsp["reverb_wet"]) > 0.14 and float(in_dsp["reverb_wet"]) > 0.12,
		"out_cut=%.0f in_cut=%.0f out_wet=%.2f in_wet=%.2f" % [out_dsp["cutoff_hz"], in_dsp["cutoff_hz"], out_dsp["reverb_wet"], in_dsp["reverb_wet"]])
	var bridge_after := int(world._soundscape.played_counts.get(&"music_bridge", 0))
	_check("转场信号触发空灵云铃桥接泛音",
		signal_events.size() == 1 and signal_events[0] == [&"morning", &"daytime"] and bridge_after == bridge_before + 1,
		"events=%s bridge=%d->%d" % [str(signal_events), bridge_before, bridge_after])

	root.focus_exited.emit()
	var angle: float = music._angle
	await _frames(30)
	_check("失焦暂停两轨与淡化", music._voices[0].stream_paused and music._voices[1].stream_paused and music._angle == angle)
	root.focus_entered.emit()
	await _frames(4)
	_check("回焦沿用原解码器续播", voice.get_stream_playback() == original and not voice.stream_paused and music._angle != angle)

	# Advance to ~75% of 5.2s (~130 more frames): outgoing dry settled to 0 while reverb tail still breathes!
	await _frames(130)
	var tail_out_dsp: Dictionary = music.get_voice_dsp_state(out_idx)
	_check("旧轨干声先柔和退场并保留湿润云海残响尾音",
		_playing().size() == 2 and music._voices[out_idx].volume_linear < 0.002 and float(tail_out_dsp["reverb_wet"]) > 0.25,
		"out_lin=%.4f out_wet=%.2f" % [music._voices[out_idx].volume_linear, tail_out_dsp["reverb_wet"]])

	await _frames(110)
	_check("白昼曲接管、释放旧轨并令双总线 DSP 归零", _stable("daytime"))

	# Manual T transitions (3.6s compact smooth breath -> ~216 frames)
	await _tap(KEY_T)
	await _frames(235)
	_check("T 快进黄昏（紧凑呼吸 3.6s）并保留起音", _stable("dusk") and _playing()[0].get_playback_position() >= 1.09)
	await _tap(KEY_T)
	await _frames(235)
	_check("T 快进星夜并维持零混响底噪", _stable("night"))

	# Rapid 12x T presses: bounded to 2 voices, original night decoder preserved, bridge shimmer cooldown respected!
	voice = _playing()[0]
	original = voice.get_stream_playback()
	var bridge_before_spam := int(world._soundscape.played_counts.get(&"music_bridge", 0))
	var bounded := true
	for i in 12:
		await _tap(KEY_T)
		bounded = bounded and _playing().size() <= 2 and music.get_child_count() == 2
	await _frames(260)
	var bridge_after_spam := int(world._soundscape.played_counts.get(&"music_bridge", 0))
	_check("连续快进不堆叠，回到夜曲不重启且云铃桥接防刷屏冷却生效",
		bounded and _stable("night") and voice.get_stream_playback() == original and (bridge_after_spam - bridge_before_spam) <= 1,
		"bridge_delta=%d" % (bridge_after_spam - bridge_before_spam))

	music.transition_started.disconnect(on_sig)
	original = null
	voice.seek(voice.stream.get_length() - 0.055)
	OS.delay_msec(300)
	await _frames(2)
	_check("夜曲实际跨尾循环", voice.playing and voice.get_playback_position() < 1.0)
	world.free()
	var direct := preload("res://scenes/main.tscn").instantiate()
	root.add_child(direct)
	current_scene = direct
	await _frames(335)
	_check("直开原野匹配初始时段", direct.clock.period == 0 and _stable("morning"))
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(checks))
	print(checks.size(), " music checks, ", failures, " failures")
	quit(1 if failures else 0)

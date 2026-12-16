extends SceneTree
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tests/p1_atmosphere.gd -- /tmp/p1_atmosphere.json

const MailManagerScript := preload("res://scripts/systems/mail_manager.gd")
const AudioSettingsScript := preload("res://scripts/systems/audio_settings.gd")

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

	var tmp_save := "/tmp/cloud_mail_p1_atmos_%d.json" % Time.get_ticks_usec()
	MailManagerScript.clear_save(tmp_save)
	world.mail.setup(tmp_save, true)
	world._airship_ctrl.sync_keepsakes(world.mail.collected_stamps)
	await _frames(4)

	# --- 1. Airship Travel Keepsakes (7 Islands) ---
	var ks = world._airship_ctrl.keepsakes
	var omni_in_ks: Array = ks.find_children("*", "OmniLight3D", true, false) if ks else []
	_check("白云号船舱纪念装饰系统初始化干净（0 枚邮戳初始隐藏，零室外 OmniLight3D）",
		ks != null and ks.get_unlocked_keepsakes().is_empty() and omni_in_ks.is_empty(),
		"unlocked=%d omni=%d" % [ks.get_unlocked_keepsakes().size() if ks else -1, omni_in_ks.size()])

	# Earning stamps unlocks corresponding keepsakes live on the airship
	world.mail.record_free_stamp("meadow", world.clock, "meadow")
	world.mail.record_free_stamp("windmill", world.clock, "meadow")
	world.mail.record_free_stamp("observatory", world.clock, "meadow")
	await _frames(4)
	var unlocked_3: Array = ks.get_unlocked_keepsakes()
	_check("收集岛屿邮戳即时解锁对应船舱纪念装饰（风铃/迷你风车/浑天星仪）",
		unlocked_3.size() == 3 and ("meadow" in unlocked_3) and ("windmill" in unlocked_3) and ("observatory" in unlocked_3),
		"unlocked=%s" % str(unlocked_3))

	# Full 7-stamp sync unlocks all 7 keepsakes cleanly
	world._airship_ctrl.sync_keepsakes(["meadow", "windmill", "forest", "lighthouse", "terraces", "hotspring", "observatory"])
	await _frames(4)
	_check("七岛邮戳全收录时 7 件船舱纪念物全部点亮挂载",
		ks.get_unlocked_keepsakes().size() == 7,
		"count=%d" % ks.get_unlocked_keepsakes().size())

	# --- 2. Early Summer Drizzle Weather (Visual + Daylight + Ripples + Rain Audio Bed) ---
	var weather = world._weather
	var clear_sun_e: float = world._daylight._sun.light_energy
	var clear_fog_begin: float = world._daylight._env.fog_depth_begin
	_check("默认初夏晴空入场无细雨（零多余粒子绘制，零雨声底噪）",
		weather != null and not weather.is_raining() and weather.get_streak_count() == 0
		and world._soundscape.get_ambient_levels().get("rain", 1.0) < 0.01,
		"intensity=%.3f streaks=%d" % [weather.intensity if weather else -1.0, weather.get_streak_count() if weather else -1])

	# Press U to toggle early-summer drizzle ON
	await _tap(KEY_U)
	await _frames(90) # ~1.5s ramp
	var rain_sun_e: float = world._daylight._sun.light_energy
	var rain_fog_begin: float = world._daylight._env.fog_depth_begin
	var rain_audio: float = float(world._soundscape.get_ambient_levels().get("rain", 0.0))
	var valid_normals := true
	var valid_coplanar := true
	var active_r := 0
	for ri in range(weather._ripples.size()):
		var r: Dictionary = weather._ripples[ri]
		if bool(r["alive"]):
			active_r += 1
			var rn: Vector3 = r["normal"]
			if rn.y < 0.76 or (r["pos"] as Vector3).y < -5.0:
				valid_normals = false
			var rb: Basis = r.get("last_basis", Basis.IDENTITY)
			var lx := rb.x.length()
			var ly := rb.y.length()
			# Must be an unsheared circle strictly coplanar with the real surface normal (no global-scale tilt!)
			if absf(lx - ly) > 0.002 or lx > 0.30 or absf(rb.x.normalized().dot(rn)) > 0.002 or absf(rb.y.normalized().dot(rn)) > 0.002:
				valid_coplanar = false
	_check("按 U 开启初夏细雨：680 条细密雨丝与物理贴法线地面/水面涟漪显现，光照与雾气柔和过渡，雨声环境层平滑起音",
		weather.target_drizzle and weather.intensity > 0.45 and weather.get_streak_count() >= 600
		and active_r >= 16 and valid_normals and valid_coplanar
		and rain_sun_e < clear_sun_e - 0.06 and rain_fog_begin < clear_fog_begin - 12.0
		and rain_audio > 0.25,
		"int=%.2f streaks=%d ripples=%d normals_ok=%s coplanar_ok=%s sun=%.2f->%.2f fog_begin=%.1f->%.1f rain_aud=%.2f" % [
			weather.intensity, weather.get_streak_count(), active_r, valid_normals, valid_coplanar,
			clear_sun_e, rain_sun_e, clear_fog_begin, rain_fog_begin, rain_audio])

	# Switching to Winter clears drizzle cleanly so snow & rain never clash
	world.clock.next_season() # Autumn
	world.clock.next_season() # Winter
	await _frames(15)
	_check("切入冬季自动停雨，避免细雨与冬雪重叠",
		world.clock.season == 3 and not weather.target_drizzle,
		"season=%d target_drizzle=%s" % [world.clock.season, weather.target_drizzle])

	# Switch back to Summer and clear immediately for contrail flight test
	world.clock.next_season() # Spring
	world.clock.next_season() # Summer
	weather.set_drizzle(false, true)
	await _frames(4)

	# --- 3. Cloud Airship Flight Contrails & Slipstream Ribbons ---
	var ctrl = world._airship_ctrl
	var contrail = ctrl.contrail
	_check("停泊状态下白云号尾迹云与气流丝带保持收拢静默",
		contrail != null and contrail.active_puff_count == 0 and not contrail.ribbon_visible,
		"puffs=%d ribbon=%s" % [contrail.active_puff_count if contrail else -1, contrail.ribbon_visible if contrail else false])

	# Board & cruise forward at speed
	var boarded: bool = ctrl.board()
	Input.action_press("move_up")
	await _frames(70)
	Input.action_release("move_up")
	var mid_puffs: int = contrail.active_puff_count
	var mid_ribbon: bool = contrail.ribbon_visible
	_check("白云号起飞巡航时双桨生成蓬松尾迹云团与弯曲气流丝带",
		boarded and ctrl.speed > 6.0 and mid_puffs >= 12 and mid_ribbon,
		"speed=%.1f puffs=%d ribbon=%s" % [ctrl.speed, mid_puffs, mid_ribbon])

	# Mid-flight Tab opens Stamp Album and freezes airship position cleanly!
	await _tap(KEY_TAB)
	var pos_after_open: Vector3 = ctrl.get_airship_position()
	await _frames(20)
	var pos_during_album: Vector3 = ctrl.get_airship_position()
	_check("飞行中打开集邮册时白云号原地暂停不漂移",
		world._stamp_album.visible and ctrl.paused and pos_after_open.distance_to(pos_during_album) < 0.001,
		"paused=%s drift=%.4f" % [ctrl.paused, pos_after_open.distance_to(pos_during_album)])
	await _tap(KEY_ESCAPE)
	await _frames(6)

	# Return to moored and let wake puffs dissolve cleanly
	ctrl.begin_docking(world._island.archipelago.get_dock_by_id(&"meadow"))
	ctrl._finish_docking()
	await _frames(185)
	_check("白云号停泊后尾迹云与丝带自然消散归零",
		contrail.active_puff_count == 0 and not contrail.ribbon_visible,
		"puffs=%d ribbon=%s" % [contrail.active_puff_count, contrail.ribbon_visible])

	# --- 4. All 7 Islands Real Point-Light Night Illumination (Soft Gaussian Glow + OmniLight3D) ---
	world.clock.hour = 12.0
	world._daylight._apply(12.0)
	world._island.archipelago.update_world(0.05, Vector3.ZERO, 12.0, 0.0)
	var nl = world._daylight.night_lights
	var day_lights_off := true
	for f in nl.fixtures:
		var hnode: Node3D = f["halo_node"]
		var omni: OmniLight3D = f["light_node"]
		if (hnode != null and hnode.visible) or (omni != null and omni.visible):
			day_lights_off = false
	var day_lamp_off := true
	for m in nl.building_mats:
		if float(m.get_shader_parameter("lamp_energy")) > 0.02:
			day_lamp_off = false
	_check("正午白昼全岛夜灯点光源与柔光光晕保持熄灭",
		nl != null and day_lights_off and day_lamp_off,
		"fixtures=%d bldg_mats=%d" % [nl.fixtures.size() if nl else 0, nl.building_mats.size() if nl else 0])

	# Switch to starry night (22:00) -> all 7 islands light up real warm OmniLight3D + soft Gaussian glow!
	world.clock.hour = 22.0
	world._daylight._apply(22.0)
	world._island.archipelago.update_world(0.05, Vector3.ZERO, 22.0, 0.0)
	var home_lit: bool = nl.island_counts["meadow"] >= 8 and nl.island_counts["windmill"] >= 4 and nl.island_counts["forest"] >= 6
	var home_all_on := true
	for f in nl.fixtures:
		var omni: OmniLight3D = f["light_node"]
		var glow_node: MeshInstance3D = f["halo_node"]
		if (glow_node != null and not glow_node.visible) or not omni.visible or omni.light_energy < 1.0:
			home_all_on = false
	var home_porch_on: bool = nl.building_mats.size() >= 5 and float(nl.building_mats[0].get_shader_parameter("lamp_energy")) > 0.9
	var outer_lit_islands := 0
	var outer_total_fixtures := 0
	for isl in world._island.archipelago.get_outer_islands():
		var anim: Dictionary = isl["anim"]
		var fs: Array = anim.get("night_fixtures", [])
		var all_on := fs.size() >= 5
		for f in fs:
			var omni: OmniLight3D = f["light_node"]
			var gnode: Node3D = f["halo_node"]
			if (gnode != null and not gnode.visible) or not omni.visible or omni.light_energy < 1.0:
				all_on = false
		if all_on:
			outer_lit_islands += 1
		outer_total_fixtures += fs.size()
	_check("星夜降临时全七座浮岛真实暖光点光源、窗畔柔光与羽化灯晕全部亮灯",
		home_lit and home_all_on and home_porch_on and outer_lit_islands == 4,
		"home=%s outer_islands=%d/4 outer_lamps=%d bldg_mats=%d" % [
			str(nl.island_counts), outer_lit_islands, outer_total_fixtures, nl.building_mats.size()])

	# --- 5. Esc Pause Menu, Unified Audio Bus Settings, Photo Mode (P), Clean Screenshots & Outer ViewObstacles ---
	await _tap(KEY_ESCAPE)
	await _frames(4)
	var pause_opened: bool = world._pause_menu != null and world._pause_menu.visible and world.clock.paused and world._player.controls_locked
	var tmp_cfg := "/tmp/cloud_mail_cfg_%d.json" % Time.get_ticks_usec()
	AudioSettingsScript.set_music_volume(0.45, true, tmp_cfg)
	AudioSettingsScript.set_sfx_volume(0.60, true, tmp_cfg)
	var music_bus := AudioServer.get_bus_index(AudioSettingsScript.BUS_MUSIC)
	var sfx_bus := AudioServer.get_bus_index(AudioSettingsScript.BUS_SFX)
	AudioSettingsScript.set_music_volume(0.85, false)
	AudioSettingsScript.load_settings(tmp_cfg, true)
	var audio_ok: bool = music_bus >= 0 and sfx_bus >= 0 and is_equal_approx(AudioSettingsScript.music_volume, 0.45) and is_equal_approx(AudioSettingsScript.sfx_volume, 0.60)
	if FileAccess.file_exists(tmp_cfg):
		DirAccess.remove_absolute(tmp_cfg)
	await _tap(KEY_ESCAPE)
	await _frames(4)
	_check("Esc 暂停设置菜单正常启闭，Music/SFX 统一音频总线与偏好持久化生效",
		pause_opened and not world._pause_menu.visible and not world.clock.paused and audio_ok,
		"opened=%s audio_ok=%s m=%.2f s=%.2f" % [pause_opened, audio_ok, AudioSettingsScript.music_volume, AudioSettingsScript.sfx_volume])

	await _tap(KEY_P)
	await _frames(3)
	var photo_on: bool = world.is_photo_mode() and not world._hud.visible
	await _tap(KEY_P)
	await _frames(3)
	var photo_off: bool = not world.is_photo_mode() and world._hud.visible
	var shot_dir := "/tmp/cloud_mail_shots_%d" % Time.get_ticks_usec()
	var shot_file: String = world.save_screenshot(shot_dir)
	var shot_ok: bool = not shot_file.is_empty() and shot_file.begins_with(shot_dir) and not shot_file.contains("res://")
	if FileAccess.file_exists(shot_file):
		DirAccess.remove_absolute(shot_file)
	if DirAccess.dir_exists_absolute(shot_dir):
		DirAccess.remove_absolute(shot_dir)
	_check("P 键纯净拍照模式隐藏/恢复全部 HUD，F12 截屏落盘至独立相册目录",
		photo_on and photo_off and shot_ok,
		"on=%s off=%s shot=%s" % [photo_on, photo_off, shot_file])

	# Verify outer 4 islands' 5 hero buildings registered ViewObstacles for camera clearance
	var outer_obs := 0
	for isl in world._island.archipelago.get_outer_islands():
		outer_obs += (isl.get("obstacles", []) as Array).size()
	_check("外四岛 5 座主体地标建筑已全部注册镜头视线避让（ViewObstacle）",
		outer_obs == 5 and world._island._obstacles.size() >= 15,
		"outer_obs=%d total_obs=%d" % [outer_obs, world._island._obstacles.size()])

	# Verify real save-load continuity does not write read-only clock.season and restores day/hour/season cleanly
	world.clock.day = 10
	world.clock.hour = 21.5
	world.mail.save_now(world.clock, "lighthouse")
	var reload_mail := MailManagerScript.new()
	reload_mail.setup(tmp_save, true)
	world.clock.day = maxi(1, reload_mail.saved_day)
	world.clock.hour = clampf(reload_mail.saved_hour, 0.0, 23.99)
	_check("本地存档读档安全恢复天数、钟点与只读季节属性（无报错）",
		reload_mail.loaded_from_save and world.clock.day == 10 and is_equal_approx(world.clock.hour, 21.5) and world.clock.season == 2,
		"day=%d hour=%.1f season=%d" % [world.clock.day, world.clock.hour, world.clock.season])

	MailManagerScript.clear_save(tmp_save)

	var out_args := OS.get_cmdline_user_args()
	if not out_args.is_empty():
		var f := FileAccess.open(out_args[0], FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(checks, "\t"))
			f.close()
	print("%d P1 atmosphere & keepsake checks, %d failures" % [checks.size(), failures])
	quit(1 if failures > 0 else 0)

extends SceneTree
## godot --headless --fixed-fps 60 --script res://tests/world_clock.gd -- /tmp/clock.json
const Clock := preload("res://scripts/systems/world_clock.gd")
const Route := preload("res://scripts/scenery/windmill_island/route.gd")
var checks: Array[Dictionary] = []
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(label: String, ok: bool) -> void:
	checks.append({"name": label, "status": "passed" if ok else "failed"})
	if not ok:
		failures += 1
		push_error(label)

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _key(key: Key, down: bool, echo := false, modifier := "") -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	event.echo = echo
	event.meta_pressed = modifier == "Cmd"
	event.ctrl_pressed = modifier == "Ctrl"
	event.alt_pressed = modifier == "Option"
	event.shift_pressed = modifier == "Shift"
	Input.parse_input_event(event)
	await _frames(2)

func _tap(key: Key, modifier := "") -> void:
	await _key(key, true, false, modifier)
	await _key(key, false, false, modifier)

func _calendar() -> void:
	var c := Clock.new()
	_check("初夏第一天 08:00", c.day == 1 and c.hour == 8 and c.period == 0 and c.season == 1)
	c.advance(1200)
	_check("20 分钟推进一天", c.day == 2 and c.hour == 8)
	c.advance(1200 * 5 + 800)
	_check("第七天午夜切入秋季", c.day == 8 and c.hour == 0 and c.season == 2)
	c.next_period()
	_check("凌晨快进不多算一天", c.hour == 6.0 and c.day == 8)
	c.advance(1200 * 21)
	_check("28 天回到夏季", c.day == 29 and c.season == 1)
	c.advance(1200 * 6 + 700)
	c.next_period()
	_check("星夜快进跨日换季", c.day == 36 and c.hour == 6 and c.season == 2)
	c.next_season()
	_check("换季保留钟点", c.season == 3 and c.hour == 6 and c.day == 43)
	c.paused = true
	c.advance(1000)
	c.next_period()
	c.next_season()
	_check("暂停屏蔽自然时间及快进", c.hour == 6 and c.day == 43)
	c = Clock.new()
	for i in 72000:
		c.advance(1.0 / 60.0)
	_check("72000 个固定步长无跨日误差", c.day == 2 and is_equal_approx(c.hour, 8.0))

func _run() -> void:
	_calendar()
	var title := preload("res://scenes/title_room.tscn").instantiate()
	root.add_child(title)
	current_scene = title
	await _frames(4)
	_check("分信室未启动室外时钟", not root.has_node("Main") and title.has_node("Room/RoomCamera"))
	await _tap(KEY_ENTER)
	var paused_at_door := false
	for i in 240:
		var scene := root.get_node_or_null("Main")
		if scene and scene.entering_from_post_office:
			if not paused_at_door:
				await _tap(KEY_T)
				await _tap(KEY_Y)
				paused_at_door = scene.clock.paused and scene.clock.hour == 8 and scene.clock.day == 1
		if scene and current_scene == scene:
			break
		await process_frame
	var w := root.get_node("Main")
	var c: Clock = w.clock
	var sky: ShaderMaterial = w._island.sky_material
	var sun: DirectionalLight3D = w._daylight._sun
	var env: Environment = w._daylight._env
	_check("出门期间暂停，交接后自然计时", paused_at_door and not c.paused and c.hour >= 8.0 and c.hour < 8.1)
	await _frames(10)
	_check("夏季材质已绑定", w._seasons.get_season() == 1 and w._seasons.get_tracked_material_count() >= 3)
	_check("室外初始化晨光", c.hour > 8.0 and sky.get_shader_parameter("day_cycle").x > 0.25 and sun.shadow_enabled)
	var morning := sun.rotation
	await _tap(KEY_E)
	var held := c.hour
	await _tap(KEY_T)
	await _tap(KEY_Y)
	_check("读信时暂停时钟和快捷键", w._letter_panel.visible and c.hour == held and c.season == 1)
	await _tap(KEY_ESCAPE)
	_check("InputMap 使用物理 T 和 Y", InputMap.action_get_events("next_period")[0].physical_keycode == KEY_T and InputMap.action_get_events("next_season")[0].physical_keycode == KEY_Y)
	await _tap(KEY_F2)
	await _tap(KEY_F3)
	_check("旧 F2、F3 无效", c.period == 0 and c.day == 1)
	for modifier in ["Cmd", "Ctrl", "Option", "Shift"]:
		await _tap(KEY_T, modifier)
		await _tap(KEY_Y, modifier)
		_check(modifier + " 组合键不快进或换季", c.period == 0 and c.day == 1)
	await _key(KEY_T, false)
	await _key(KEY_Y, false)
	_check("单独松开不快进或换季", c.period == 0 and c.day == 1)
	await _key(KEY_T, true)
	await _key(KEY_T, true, true)
	await _key(KEY_T, false)
	_check("按住 T 只推进一次", c.period == 1 and c.day == 1)
	_check("T 切白昼且光照渐变", c.period == 1 and w._daylight.visual_hour < 9.0 and w._notice.visible)
	await _frames(90)
	_check("太阳方向随时间推进", sun.rotation.distance_to(morning) > 0.3 and sun.light_energy > 0.95)
	await _tap(KEY_T)
	await _frames(90)
	_check("黄昏云海与暖光同步", sky.get_shader_parameter("day_cycle").y > 0.55 and sun.light_color.b < 0.8)
	await _tap(KEY_T)
	await _frames(95)
	_check("星夜天空和远景雾同步变暗", sky.get_shader_parameter("day_cycle").z > 0.8 and env.fog_light_color.b < 0.65 and sun.light_energy < 0.5)
	_check("月光保留照度，门灯开启", sun.light_energy > 0.25 and w._daylight._office.size() > 0 and w._daylight._office[0].get_shader_parameter("lamp_energy") > 0.8)
	_check("远景雾片随夜色变化", w._daylight._mist.size() >= 3 and w._daylight._mist[0].get_shader_parameter("mist_tint").r < 0.6)
	await _tap(KEY_V)
	await _frames(32)
	_check("固定镜头保留星夜", not w._camera.free_view and is_zero_approx(sky.get_shader_parameter("orbit_blend")) and sky.get_shader_parameter("day_cycle").z > 0.8)
	await _tap(KEY_T)
	await _frames(95)
	_check("跨午夜回到次日清晨", c.day == 2 and c.period == 0 and w._daylight.visual_hour < 6.1)
	await _key(KEY_Y, true)
	await _key(KEY_Y, true, true)
	await _key(KEY_Y, false)
	_check("按住 Y 只换季一次", c.day == 8 and c.season == 2)
	_check("Y 驱动唯一季节控制器", c.season == 2 and w._seasons.get_season() == 2 and w._seasons.is_blending())
	root.focus_exited.emit()
	held = c.hour
	var weights: Vector3 = w._seasons.get_season_weights()
	await _tap(KEY_T)
	await _tap(KEY_Y)
	await _frames(10)
	_check("失焦冻结时钟、换季渐变和输入", c.hour == held and w._seasons.get_season_weights() == weights and c.season == 2)
	root.focus_entered.emit()
	await _frames(100)
	_check("恢复后秋季渐变完成", c.hour > held and w._seasons.get_season_weights().is_equal_approx(Vector3(0,1,0)))
	await _tap(KEY_F1)
	w._player.position = Vector3(Route.CENTER.x + 2.0, Route.BASE + 0.7, Route.CENTER.y + 2.0)
	await _frames(4)
	_check("风车岛 F1 与到达提示", w._guide_title.text.contains("远风风车岛") and w._notice.text == "远风风车岛")
	w._player.position = w._player.spawn_position
	await _frames(4)
	_check("返回原野更新地点", w._guide_title.text.contains("风铃原野") and w._notice.text == "风铃原野")
	await _frames(160)
	_check("短提示自动隐藏", not w._notice.visible)
	c.hour = 23.9999
	c.day = 14
	await _frames(3)
	_check("自然跨季触发冬季", c.day == 15 and c.season == 3 and w._seasons.get_season() == 3)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(checks))
	print(checks.size(), " world checks, ", failures, " failures")
	quit(1 if failures else 0)

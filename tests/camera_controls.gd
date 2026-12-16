extends SceneTree
## godot --headless --fixed-fps 60 --script res://tests/camera_controls.gd
## An optional output path after -- receives the check results as JSON.

var world: Node3D
var player: PlayerPostman
var camera: FollowCamera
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
		await physics_frame

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await _frames(2)

func _tap(code: Key) -> void:
	await _key(code, true)
	await _key(code, false)

func _mouse(button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = Vector2(720, 400)
	Input.parse_input_event(event)
	await _frames(2)

func _run() -> void:
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	player = world._player
	camera = world._camera
	await _frames(30)
	var home := camera.global_transform
	_check("默认自由视角", camera.free_view and is_equal_approx(camera.fov, 42.0))
	await _key(KEY_L, true)
	await _frames(41)
	await _key(KEY_L, false)
	await _frames(20)
	var heading := -camera.global_basis.z
	_check("键盘右转约 90 度", Vector2(heading.x, heading.z).normalized().x > 0.98)
	var start := player.position
	await _key(KEY_W, true)
	await _frames(28)
	await _key(KEY_W, false)
	await _frames(12)
	var moved := player.position - start
	_check("转身后 W 沿画面前方慢走", moved.x > 0.45 and moved.x < 0.7 and absf(moved.z) < 0.12)
	await _mouse(MOUSE_BUTTON_RIGHT, true)
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(-100, 75)
	Input.parse_input_event(motion)
	await _frames(4)
	await _mouse(MOUSE_BUTTON_RIGHT, false)
	await _frames(18)
	_check("拖动可环视和俯仰，松手释放鼠标", camera._yaw > -1.2 and camera._pitch > 0.5 and camera._drag_button == MOUSE_BUTTON_NONE)
	var saved := camera._desired_yaw
	await _mouse(MOUSE_BUTTON_WHEEL_UP, true)
	await _mouse(MOUSE_BUTTON_WHEEL_UP, false)
	_check("滚轮拉近", camera._desired_distance < camera.HOME_DISTANCE)
	var zoom := camera._desired_distance
	await _tap(KEY_V)
	await _frames(28)
	_check("V 切换原全景并同步云海", not camera.free_view and is_equal_approx(camera.fov, 31.0) and is_zero_approx(world._island.sky_material.get_shader_parameter("orbit_blend")))
	await _key(KEY_J, true)
	await _frames(9)
	await _key(KEY_J, false)
	await _mouse(MOUSE_BUTTON_WHEEL_DOWN, true)
	await _mouse(MOUSE_BUTTON_WHEEL_DOWN, false)
	_check("固定全景锁定方向，独立记忆缩放", is_equal_approx(camera._desired_yaw, saved) and camera._desired_fixed_zoom > 1.0)
	await _tap(KEY_V)
	await _frames(30)
	_check("切回自由视角保留环视方向和距离", camera.free_view and is_equal_approx(camera._desired_yaw, saved) and is_equal_approx(camera._desired_distance, zoom))
	var pan := InputEventPanGesture.new()
	pan.position = Vector2(720, 400)
	pan.delta = Vector2(6.0, -3.0)
	Input.parse_input_event(pan)
	var pinch := InputEventMagnifyGesture.new()
	pinch.position = pan.position
	pinch.factor = 1.3
	Input.parse_input_event(pinch)
	await _frames(4)
	_check("双指滑动转向与捏合缩放", camera._desired_yaw < saved - 0.1 and camera._desired_distance < zoom)
	camera._orbit(Vector2(TAU * 4.0, 100.0))
	camera._zoom_by(1000.0)
	_check("俯角和最远距离有限制", camera._desired_pitch == camera.MAX_PITCH and camera._desired_distance == camera.MAX_DISTANCE)
	camera._orbit(Vector2(0, -100.0))
	camera._zoom_by(0.001)
	_check("近景不会倒转或穿过角色", camera._desired_pitch == camera.MIN_PITCH and camera._desired_distance == camera.MIN_DISTANCE)
	await _tap(KEY_R)
	await _frames(60)
	_check("R 恢复初始朝向和距离", camera.global_basis.is_equal_approx(home.basis) and absf(camera._distance - camera.HOME_DISTANCE) < 0.01)
	await _key(KEY_W, true)
	await _key(KEY_J, true)
	var follows := true
	for i in 64:
		await physics_frame
		if i < 12:
			continue
		var facing := -camera.global_basis.z
		var travel := Vector2(player.velocity.x, player.velocity.z)
		follows = follows and travel.normalized().dot(Vector2(facing.x, facing.z).normalized()) > 0.98
		follows = follows and travel.length() <= player.walk_speed + 0.01
	await _key(KEY_W, false)
	await _key(KEY_J, false)
	_check("边走边转时保持画面前进方向和步速", follows)
	await _tap(KEY_R)
	await _frames(32)
	await _mouse(MOUSE_BUTTON_LEFT, true)
	root.focus_exited.emit()
	_check("窗口失焦释放拖动", camera._drag_button == MOUSE_BUTTON_NONE)
	await _mouse(MOUSE_BUTTON_LEFT, false)
	player.position = Vector3(7.1, 2.15, 2.25)
	player.velocity = Vector3.ZERO
	await _frames(40)
	await _tap(KEY_E)
	_check("失焦时在邮筒旁按 E 不读信", world._active_spot != null and world._active_spot.story_id == "mailbox" and not world._letter_panel.visible and not player.controls_locked)
	root.focus_entered.emit()
	await _frames(2)
	await _mouse(MOUSE_BUTTON_RIGHT, true)
	await _tap(KEY_E)
	var reading: bool = world._letter_panel.visible and camera.controls_locked and player.controls_locked and camera._drag_button == MOUSE_BUTTON_NONE
	await _mouse(MOUSE_BUTTON_RIGHT, false)
	await _tap(KEY_V)
	await _mouse(MOUSE_BUTTON_WHEEL_UP, true)
	await _mouse(MOUSE_BUTTON_WHEEL_UP, false)
	await _key(KEY_I, true)
	await _frames(8)
	await _key(KEY_I, false)
	_check("读信期间屏蔽镜头输入", reading and camera.free_view and camera._desired_distance == camera.HOME_DISTANCE and is_equal_approx(camera._desired_pitch, camera.HOME_PITCH))
	await _tap(KEY_ESCAPE)
	_check("关闭信纸恢复操作", not camera.controls_locked and not player.controls_locked and not world._letter_panel.visible)
	player.position.y = -11.0
	await _frames(2)
	_check("坠落重生后镜头立即跟上", camera._focus.distance_to(player.position) < 0.35 and player.position.distance_to(player.spawn_position) < 0.35)
	await _check_slope()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(checks))
		file.close()
	print(checks.size(), " camera checks, ", failures, " failures")
	quit(1 if failures else 0)

func _check_slope() -> void:
	player.position = Vector3(-6.8, 0.6, 0.6)
	player.velocity = Vector3.ZERO
	camera._desired_pitch = camera.MIN_PITCH
	camera.snap_to_target()
	await _frames(40)
	var clear := true
	var steady := true
	for step in 180:
		camera._orbit(Vector2(-TAU / 180.0, 0))
		await physics_frame
		var at := camera.global_position
		clear = clear and at.y > world._island.get_surface_height(at.x, at.z)
		var radius := at.distance_to(camera._focus + Vector3.UP * camera.AIM_HEIGHT)
		steady = steady and absf(radius - camera.HOME_DISTANCE) < 0.01
	_check("桥侧低角度环视不穿地", clear)
	_check("环绕一周不突然缩进", steady)

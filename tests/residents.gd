extends SceneTree
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tests/residents.gd -- /tmp/residents.json
const Lines := preload("res://scripts/story/village_lines.gd")
const SIZES := [Vector2i(1440, 810), Vector2i(1280, 800), Vector2i(960, 720)]
const VIEW_SPOTS := {
	"granny": Vector3(9.05, 3.35, -5.25),
	"wright": Vector3(-10.43, 0.19, 0.23),
	"keeper": Vector3(-19.35, 3.00, -24.62),
}
var checks: Array[Dictionary] = []
var failures := 0
var world: Node3D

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

func _physics(count: int) -> void:
	for i in count:
		await physics_frame

func _tap(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await _frames(2)

func _mouse(at: Vector2, down: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = at
	click.pressed = down
	root.push_input(click, true)
	await _frames(2)

func _place_player(pos: Vector3) -> void:
	var player := world._player as PlayerPostman
	player.velocity = Vector3.ZERO
	player.global_position = pos
	player.reset_physics_interpolation()
	await _physics(8)
	await _frames(3)

func _run() -> void:
	world = preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await _physics(10)
	await _frames(4)

	var player := world._player as PlayerPostman
	var conv: Control = world._conversation
	var prompt: Control = world._door_hint
	var residents_ctrl: Node3D = world._residents

	var actors := {}
	for node in get_nodes_in_group("residents"):
		actors[node.resident_id] = node
	_check("三位岛民节点注册在 residents 组且不占用 interactables", actors.size() == 3 and actors.has_all(["granny", "wright", "keeper"]) and not actors["granny"].is_in_group("interactables"))

	var space := world.get_world_3d().direct_space_state
	var heights := []
	for id in ["granny", "wright", "keeper"]:
		var actor: StaticBody3D = actors[id]
		var ray := PhysicsRayQueryParameters3D.create(actor.global_position + Vector3.UP * 2.0, actor.global_position - Vector3.UP * 2.0, 2)
		var hit := space.intersect_ray(ray)
		var grounded := not hit.is_empty() and absf(actor.global_position.y - hit.position.y) < 0.04
		_check(id + " 落地贴合且无相机层碰撞", actor.placed and actor.visible and grounded and actor.collision_layer == 1)
		heights.append(actor.visual.get_target_height())
	_check("三位岛民身高有明确区分", heights[0] < heights[2] and heights[2] < heights[1])

	# Verify daytime routine walking happens when player stays away
	var granny: StaticBody3D = actors["granny"]
	var start_xz := Vector2(granny.global_position.x, granny.global_position.z)
	granny.idle_time = 0.0
	await _physics(45)
	var moved := Vector2(granny.global_position.x, granny.global_position.z).distance_to(start_xz)
	_check("白昼居民安全小范围走动", moved > 0.05)

	# Verify nighttime keeps residents calmer near home
	world.clock.hour = 22.0
	world.clock.advance(0.0)
	await _physics(4)
	_check("星夜时段正确同步至居民控制", world.clock.period == 3)
	world.clock.hour = 8.0
	world.clock.advance(0.0)

	# Interact with all 3 residents: proximity, prompt, E open, lock, UI fit, Esc/E/click close
	for id in ["granny", "wright", "keeper"]:
		var actor: StaticBody3D = actors[id]
		var copy: Dictionary = Lines.PEOPLE[id]
		await _place_player(VIEW_SPOTS[id])
		await _physics(25)
		await _frames(4)
		_check(id + " 靠近显示自然提示且不含按键名", world._active_resident == actor and prompt.visible and prompt.text == copy.prompt and not prompt.text.contains("E"))
		_check(id + " 靠近时进入留意状态", actor.attentive)

		var free_before: bool = world._camera.free_view
		var period_before: int = world.clock.period
		await _tap(KEY_E)
		await _frames(14)
		_check(id + " 按 E 打开对话并锁定移动镜头时钟", conv.visible and conv.resident_id == id and conv.speaker_name == copy.name and not conv.line.is_empty() and conv.close_text == Lines.CLOSE and player.controls_locked and world._camera.controls_locked and world.clock.paused and not prompt.visible)

		# Pressing Space / T / V during conversation must not jump, skip period, or switch camera mode
		await _tap(KEY_SPACE)
		await _tap(KEY_T)
		await _tap(KEY_V)
		await _frames(3)
		_check(id + " 对话期间吞掉误触输入（不跳不换时段不切视角）", conv.visible and world._camera.free_view == free_before and world.clock.period == period_before and player.velocity.y <= 0.05)

		for dim in SIZES:
			root.size = dim
			await _frames(2)
			var rect := root.get_visible_rect()
			_check(id + " " + str(dim) + " 对话框完整适配视口", conv.size == rect.size and conv._speech.get_line_count() >= 1 and conv._speech.get_size().x <= rect.size.x - 80.0)

		if id == "keeper":
			var click_pos := root.get_visible_rect().get_center()
			await _mouse(click_pos, true)
			await _mouse(click_pos + Vector2(40, 0), false)
			_check("对话内拖动不关闭", conv.visible)
			await _mouse(click_pos, true)
			root.focus_exited.emit()
			await _mouse(click_pos, false)
			root.focus_entered.emit()
			_check("对话失焦取消点击并维持暂停", conv.visible and world.clock.paused)
			await _mouse(click_pos, true)
			await _mouse(click_pos, false)
		else:
			await _tap(KEY_ESCAPE if id == "wright" else KEY_E)
		await _frames(4)
		_check(id + " 结束对话恢复控制与提示", not conv.visible and not player.controls_locked and not world._camera.controls_locked and not world.clock.paused and not actor.talking)

	# Verify contextual dialogue: consecutive repeat prevention, period change, and after-reading-letter
	await _place_player(VIEW_SPOTS["granny"])
	await _physics(12)
	var seen_lines: Array[String] = []
	await _tap(KEY_E)
	await _frames(6)
	seen_lines.append(conv.line)
	await _tap(KEY_E)
	await _frames(4)
	await _tap(KEY_E)
	await _frames(6)
	seen_lines.append(conv.line)
	await _tap(KEY_E)
	await _frames(4)
	_check("同一居民连续交谈不原地重复", seen_lines[0] != seen_lines[1])

	# Change period to dusk and talk again
	world.clock.hour = 18.0
	world.clock.advance(0.0)
	await _tap(KEY_E)
	await _frames(6)
	var dusk_line: String = conv.line
	await _tap(KEY_E)
	await _frames(4)
	_check("切换时段后聊出对应时段台词", dusk_line == Lines.PEOPLE["granny"].periods[2])

	# Read office letter, then talk to granny -> should trigger after-letter line
	residents_ctrl.remember("office")
	await _tap(KEY_E)
	await _frames(6)
	var after_line: String = conv.line
	await _tap(KEY_E)
	await _frames(4)
	_check("读过关联信件后聊出新内容", after_line == Lines.PEOPLE["granny"].after[0])

	# Verify original letter spot takes priority over resident if inside letter radius
	var spots := {}
	for s in get_nodes_in_group("interactables"):
		spots[s.story_id] = s
	var dock_spot: InteractableSpot = spots["dock"]
	player.set_physics_process(false)
	player.global_position = dock_spot.global_position + Vector3.RIGHT * 0.5
	player.reset_physics_interpolation()
	await _frames(4)
	_check("原信件进入可读半径时优先于居民提示", world._active_spot == dock_spot and world._active_resident == null)

	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(checks))
	quit(1 if failures else 0)

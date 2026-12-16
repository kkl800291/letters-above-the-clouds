extends SceneTree
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tests/letter_ui.gd -- /tmp/letter_ui.json
const Copy := preload("res://scripts/story/postal_copy.gd")
const SIZES := [Vector2i(1440, 810), Vector2i(1280, 800), Vector2i(960, 720)]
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

func _fits(reader: Control, viewport: Rect2) -> bool:
	if not viewport.encloses(reader.paper_rect) or not viewport.encloses(reader.close_rect):
		return false
	if reader.body_bottom > reader.body_limit or reader._paragraphs.is_empty():
		return false
	var parts: PackedStringArray = reader.letter_body.split("\n\n", false)
	if parts.size() != reader._paragraphs.size():
		return false
	for i in parts.size():
		var para := reader._paragraphs[i] as TextParagraph
		if para.get_line_count() < 1 or para.get_line_range(para.get_line_count() - 1).y != parts[i].length():
			return false
		for j in para.get_line_count():
			if para.get_line_size(j).x > 641 or para.get_line_size(j).y > reader.body_px * 1.72:
				return false
	var title_size: Vector2 = reader.style.headline.get_string_size(reader.letter_title, HORIZONTAL_ALIGNMENT_LEFT, -1, reader._title_px)
	return title_size.x <= 415 and reader._sign_width < 420

func _run() -> void:
	world = preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(5)
	var reader: Control = world._letter_panel
	var prompt: Control = world._door_hint
	var player := world._player as PlayerPostman
	var spots := {}
	for point in get_nodes_in_group("interactables"):
		spots[point.story_id] = point
	_check("五处真实交互点与文案绑定", spots.size() == 5 and spots.has_all(["office", "mailbox", "dock", "bench", "treehouse"]))
	# Keep the real spot trigger under the test camera even on the moving dock.
	player.set_physics_process(false)
	for id in ["office", "mailbox", "dock", "bench", "treehouse"]:
		var spot: InteractableSpot = spots[id]
		var copy: Dictionary = Copy.LETTERS[id]
		player.global_position = spot.global_position + Vector3.BACK * 0.6
		player.reset_physics_interpolation()
		await _frames(3)
		_check(id + " 靠近只显示一处原文提示", world._active_spot == spot and prompt.visible and prompt.text == copy.prompt and not prompt.text.is_empty() and not prompt.text.contains("按 E"))
		await _tap(KEY_E)
		await _frames(20)
		_check(id + " 标题、正文、署名、收起文案完整", reader.visible and reader.letter_title == copy.title and reader.letter_body == copy.body and not reader.letter_body.is_empty() and reader.signature == copy.signature and reader.close_text == Copy.UI.close and reader.modulate.a == 1.0)
		var expected := "stamp_windmill.png" if id == "bench" else ("stamp_forest.png" if id == "treehouse" else "stamp_office.png")
		_check(id + " 使用对应透明邮票", reader.stamp != null and reader.stamp.resource_path.ends_with(expected))
		_check(id + " 读信锁定并隐藏世界提示", player.controls_locked and world._camera.controls_locked and world.clock.paused and not prompt.visible and not world._notice.visible and not spot.get_node("Envelope").visible)
		for dim in SIZES:
			root.size = dim
			await _frames(3)
			_check(id + " " + str(dim) + " 信纸及正文完整可见", root.size == dim and reader.size == root.get_visible_rect().size and _fits(reader, root.get_visible_rect()))
			print(id, " ", dim, " px=", reader.body_px, " bottom=", reader.body_bottom, " limit=", reader.body_limit, " paper=", reader.paper_rect)
		if id == "bench":
			var pos: Vector2 = reader.close_rect.get_center()
			await _mouse(pos, true)
			await _mouse(pos + Vector2(50, 0), false)
			_check("拖动不合信也不穿透镜头", reader.visible and world._camera._drag_button == MOUSE_BUTTON_NONE)
			await _mouse(pos, true)
			root.focus_exited.emit()
			await _mouse(pos, false)
			root.focus_entered.emit()
			_check("失焦取消未完成点击", reader.visible and world.clock.paused)
			await _mouse(pos, true)
			await _mouse(pos, false)
		else:
			await _tap(KEY_ESCAPE if id == "dock" else KEY_E)
		await _frames(3)
		_check(id + " 合信解除锁定并恢复提示", not reader.visible and not player.controls_locked and not world._camera.controls_locked and not world.clock.paused and prompt.visible)
	var at := prompt.get_global_rect().get_center()
	await _mouse(at, true)
	await _mouse(at, false)
	_check("点击邮戳打开且镜头未拖动", reader.visible and world._camera._drag_button == MOUSE_BUTTON_NONE)
	await _tap(KEY_ESCAPE)
	player.global_position = player.spawn_position
	await _frames(4)
	_check("离开交互区提示退场", not prompt.visible and not reader.visible)
	await _tap(KEY_Y)
	_check("换季提示匹配游戏时钟", world._notice.visible and world._notice.caption == world.clock.caption())
	await _frames(155)
	_check("到达、帮助与时节提示均已退场", not world._notice.visible and not world._guide.visible and not world._help_hint.visible)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(checks))
	print(checks.size(), " letter checks, ", failures, " failures")
	quit(1 if failures else 0)

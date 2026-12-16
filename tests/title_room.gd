extends SceneTree
## godot --fixed-fps 60 --script res://tests/title_room.gd -- /tmp
## Headless runs skip PNGs. Pass an existing output directory for JSON and images.

var checks: Array[Dictionary] = []
var failures := 0
var output := ""
var menu: Control

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output = args[0]
	call_deferred("_run")

func _check(label: String, ok: bool) -> void:
	checks.append({"name": label, "status": "passed" if ok else "failed"})
	if not ok:
		failures += 1
		push_error(label)

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _capture(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(label + " 截图", image.save_png(output.path_join(label + ".png")) == OK)

func _sample_room() -> void:
	await _frames(60)
	var begin := Time.get_ticks_usec()
	await _frames(300)
	var fps := 300000000.0 / (Time.get_ticks_usec() - begin)
	print("Room: ", root.size, " / 300 frames / ", snappedf(fps, 0.1), " FPS")
	var file := FileAccess.open(output.path_join("fps.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify([{"name": "分信室", "metrics": {"FPS": snappedf(fps, 0.01)}, "status": "passed", "context": str(root.size) + " · 300 帧 · 独立采样"}]))

func _check_transition(title: Node) -> void:
	var light := title.get_node("Overlay/Daylight") as ColorRect
	var captured := false
	var dark := false
	var graphical := DisplayServer.get_name() != "headless"
	for i in 240:
		if not is_instance_valid(title) or current_scene != title:
			break
		if graphical:
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			if not captured and menu.modulate.a < 0.01 and light.color.a > 0.08 and light.color.a < 0.6:
				if not output.is_empty():
					_check("出发半程截图", image.save_png(output.path_join("title-departure.png")) == OK)
				captured = true
			image.resize(16, 9, Image.INTERPOLATE_NEAREST)
			var brightest := 0.0
			for x in 16:
				for y in 9:
					brightest = maxf(brightest, image.get_pixel(x, y).get_luminance())
			dark = dark or brightest < 0.04
		await process_frame
	if graphical:
		_check("转场逐帧无黑屏", captured and not dark)

func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	await _frames(2)

func _tap(code: Key) -> void:
	await _key(code, true)
	await _key(code, false)

func _point(i: int, click: bool) -> void:
	var pos: Vector2 = menu._row(i).get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.relative = Vector2(4, 1)
	root.push_input(motion, true)
	await _frames(2)
	if click:
		await _click_at(pos)

func _click_at(pos: Vector2, double_click := false) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pos
		event.pressed = down
		event.double_click = double_click
		root.push_input(event, true)
		await _frames(2)

func _movie(title: Node) -> void:
	# Fixed-step, game viewport only. No readbacks during the independent FPS run.
	var dir := output.path_join("frames")
	DirAccess.make_dir_recursive_absolute(dir)
	var log := FileAccess.open(output.path_join("door.csv"), FileAccess.WRITE)
	log.store_line("frame,opacity,x,y,z,floor,animation,sample,foot_l,foot_r,camera_y,controlled")
	var after := 0
	var first := true
	var grounded := true
	var animated := true
	var stable := true
	var last_y := 0.0
	var last_camera := 0.0
	var visible_frames := 0
	var light := title.get_node("Overlay/Daylight") as ColorRect
	for i in 320:
		if i == 60 or i == 61:
			var event := InputEventMouseButton.new()
			event.position = menu.size * Vector2(0.6, 0.43)
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = i == 60
			root.push_input(event, true)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var saved := image.save_jpg(dir.path_join("%04d.jpg" % i), 0.97)
		if saved != OK:
			push_error("Frame capture failed")
			quit(1)
			return
		var world := root.get_node_or_null("Main")
		var opacity := light.color.a if is_instance_valid(light) else 0.0
		if world and opacity < 1.0:
			var player := world.get_node("Postman") as PlayerPostman
			var rig := player.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
			var anim := player._anim_player
			var left := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("L_Foot")).origin
			var right := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("R_Foot")).origin
			var pos := player.position
			var cam_y := root.get_camera_3d().position.y
			log.store_line("%d,%f,%f,%f,%f,%s,%s,%f,%f,%f,%f,%s" % [i,opacity,pos.x,pos.y,pos.z,player.is_on_floor(),anim.current_animation,anim.current_animation_position,left.y,right.y,cam_y,not player.controls_locked])
			grounded = grounded and player.is_on_floor()
			animated = animated and anim.is_playing() and not anim.current_animation.is_empty()
			if visible_frames > 0:
				stable = stable and absf(last_y - pos.y) < 0.045 and absf(last_camera - cam_y) < 0.04
			visible_frames += 1
			last_y = pos.y
			last_camera = cam_y
			if first and opacity < 0.22:
				image.save_png(output.path_join("door-first.png"))
				first = false
			if not player.controls_locked:
				after += 1
				if after == 18:
					image.save_png(output.path_join("door-play.png"))
				if after >= 60:
					break
		await process_frame
	log.close()
	_check("点击主画面启程并完成交接", after == 60 and not first)
	_check("室外可见帧持续着地", grounded and visible_frames > 60)
	_check("室外可见帧已采样动画", animated and visible_frames > 60)
	_check("角色与相机高度连续", stable and visible_frames > 60)
	var file := FileAccess.open(output.path_join("frames.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(checks))
	print(visible_frames, " visible outdoor frames, ", failures, " failures")
	quit(1 if failures else 0)

func _run() -> void:
	var title := load("res://scenes/title_room.tscn").instantiate() as Node
	root.add_child(title)
	current_scene = title
	menu = title.get_node("Overlay/Menu")
	# Sample the default before macOS delivers the existing pointer location.
	var default_start: bool = menu.selected == 0 and menu.page == 0
	# macOS can briefly resign key status while opening the Metal window.
	await _frames(12)
	if DisplayServer.get_name() != "headless":
		for i in 180:
			if root.has_focus() and menu._active:
				break
			await process_frame
		print("Window focus ", root.has_focus(), ", input active ", menu._active)
	var camera := root.get_camera_3d()
	_check("入口为分信室", ProjectSettings.get_setting("application/run/main_scene") == title.scene_file_path)
	_check("室内相机生效", camera != null and camera.name == "RoomCamera")
	_check("默认开始，无岛上角色和 HUD", default_start and menu.page == 0 and get_nodes_in_group("postman").is_empty() and not root.has_node("Main"))
	_check("中文字体", menu.display.has_char("云".unicode_at(0)) and menu.body.has_char("操".unicode_at(0)))
	# Place the test pointer on the main action, independent of desktop cursor position.
	await _point(0, false)
	if "--movie" in OS.get_cmdline_user_args():
		await _movie(title)
		return
	if "--sample-room" in OS.get_cmdline_user_args():
		await _sample_room()
		quit()
		return
	await _capture("title-room")
	root.focus_exited.emit()
	await _tap(KEY_ENTER)
	_check("失焦确认无效", not menu.leaving)
	root.focus_entered.emit()
	await _tap(KEY_S)
	_check("键盘焦点移到书本", menu.selected == 1)
	await _tap(KEY_ENTER)
	_check("S 与回车打开说明", menu.page == 1)
	await _capture("title-controls")
	await _tap(KEY_ESCAPE)
	_check("Esc 回到原选项", menu.page == 0 and menu.selected == 1)
	await _tap(KEY_W)
	_check("W 上移", menu.selected == 0)
	await _point(1, false)
	_check("悬停选中说明", menu.selected == 1)
	await _point(1, true)
	_check("点击打开说明", menu.page == 1)
	var back_pos: Vector2 = menu._row(0).get_center()
	await _point(0, true)
	await _click_at(back_pos, true)
	_check("返回后双击不会启程", not menu.leaving)
	_check("点击返回", menu.page == 0)
	await _point(2, true)
	_check("点击退出图标默认取消", menu.page == 2 and menu.selected == 0)
	await _point(0, true)
	_check("点击取消退出", menu.page == 0 and menu.selected == 2)
	await _tap(KEY_UP)
	await _tap(KEY_DOWN)
	await _tap(KEY_SPACE)
	_check("退出默认取消", menu.page == 2 and menu.selected == 0)
	await _tap(KEY_ENTER)
	_check("取消退出", menu.page == 0 and menu.selected == 2)
	await _tap(KEY_ESCAPE)
	await _tap(KEY_DOWN)
	_check("Esc 打开退出确认，可选确认退出", menu.page == 2 and menu.selected == 1)
	if "--confirm-quit" in OS.get_cmdline_user_args():
		print("Confirming exit")
		await _tap(KEY_ENTER)
		push_error("确认后未退出")
		quit(1)
		return
	await _tap(KEY_ESCAPE)
	_check("退出确认可返回", menu.page == 0 and menu.selected == 2)
	await _tap(KEY_UP)
	await _tap(KEY_UP)
	await _key(KEY_SPACE, true)
	await _tap(KEY_ENTER)
	await _point(0, true)
	_check("连按锁定", menu.leaving and menu.page == 0)
	await _check_transition(title)
	await _frames(18)
	_check("房间释放，进入真实原野", not is_instance_valid(title) and current_scene.scene_file_path == "res://scenes/main.tscn" and get_nodes_in_group("postman").size() == 1)
	if current_scene.scene_file_path == "res://scenes/main.tscn":
		var player := current_scene.get_node("Postman") as CharacterBody3D
		_check("按住确认未跳跃，镜头已切换", player.is_on_floor() and root.get_camera_3d() == current_scene.get_node("FollowCamera"))
		_check("出门后默认收起长帮助，显示门口轻提示", not current_scene._guide.visible and current_scene._door_hint.is_visible_in_tree())
		var stride: Vector3 = player.position - current_scene._island.doorstep
		_check("沿门外法线小步走出", stride.dot(IslandBuilder.DOOR_OUT) > 0.7 and stride.dot(IslandBuilder.DOOR_OUT) < 1.04 and absf(stride.dot(IslandBuilder.DOOR_OUT.cross(Vector3.UP))) < 0.03)
		await _capture("door-play")
		await _tap(KEY_F1)
		_check("F1 展开帮助", current_scene._guide.visible)
		await _tap(KEY_F1)
		_check("F1 收起帮助", not current_scene._guide.visible)
		await _tap(KEY_E)
		_check("门口可读信", current_scene._letter_panel.visible and player.controls_locked)
		await _tap(KEY_ESCAPE)
		_check("合信后恢复控制", not current_scene._letter_panel.visible and not player.controls_locked)
		await _key(KEY_SPACE, false)
		var start := player.position
		await _key(KEY_W, true)
		await _frames(15)
		await _key(KEY_W, false)
		var heading := -root.get_camera_3d().global_basis.z
		heading.y = 0.0
		_check("岛上正常移动，W 沿画面前方", (player.position - start).dot(heading.normalized()) > 0.1)
		await _tap(KEY_SPACE)
		_check("松开后可正常跳跃", player.velocity.y > 0.0)
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("tests.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(checks))
	print(checks.size(), " title checks, ", failures, " failures")
	quit(1 if failures else 0)

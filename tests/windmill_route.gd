extends SceneTree
## godot --headless --fixed-fps 60 --script res://tests/windmill_route.gd -- /tmp/windmill.json
const Route := preload("res://scripts/scenery/windmill_island/route.gd")
const ACTIONS := ["move_left","move_right","move_up","move_down"]
var world: Node3D
var player: PlayerPostman
var camera: FollowCamera
var checks: Array[Dictionary] = []
var failed := false
var resets := 0
var distance := 0.0
var airborne := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(label: String, ok: bool) -> void:
	checks.append({"name":label,"status":"passed" if ok else "failed"})
	print(label," ",ok," at ",player.position)
	failed = failed or not ok

func _xz() -> Vector2:
	return Vector2(player.position.x,player.position.z)

func _drive(dir: Vector2) -> void:
	var right := Vector2(camera.global_basis.x.x,camera.global_basis.x.z).normalized()
	var down := Vector2(camera.global_basis.z.x,camera.global_basis.z.z).normalized()
	var v := Vector2(dir.dot(right),dir.dot(down))
	for i in 4:
		var strength: float = [-v.x,v.x,-v.y,v.y][i]
		if strength > 0.0001:
			Input.action_press(ACTIONS[i],strength)
		else:
			Input.action_release(ACTIONS[i])

func _walk(goal: Vector2) -> bool:
	for i in 650:
		var start := _xz()
		if start.distance_to(goal) < 0.22:
			print("reached ",goal," at ",player.position)
			return true
		_drive(start.direction_to(goal))
		await physics_frame
		distance += start.distance_to(_xz())
		if not player.is_on_floor():
			airborne += 1
		if resets or _xz().distance_to(start) > 0.10:
			break
	print("blocked at ",player.position," toward ",goal)
	return false

func _stop() -> void:
	_drive(Vector2.ZERO)
	for i in 18:
		await physics_frame

func _interact() -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_E
		event.physical_keycode = KEY_E
		event.pressed = pressed
		Input.parse_input_event(event)
		await physics_frame
		await physics_frame

func _probe_edges(outbound: Array) -> void:
	# A separate trip at walking speed. Lean into each rail and the tower,
	# then deliberately leave the unguarded west rim to exercise normal recovery.
	Input.action_release("sprint")
	for p: Vector2 in outbound.slice(0,10):
		if not await _walk(p):
			_check("步行复测",false)
			return
		if p == outbound[6]:
			await _stop()
			var side := Route.START.direction_to(Route.END).orthogonal()
			for polarity: float in [-1.0,1.0]:
				_drive(side*polarity)
				for i in 108:
					await physics_frame
				var offset := (_xz()-p).dot(side)*polarity
				_check("桥侧护栏 %d" % int(polarity),offset>0.67 and offset<0.87 and player.is_on_floor())
			if not await _walk(p):
				_check("回到桥面中心",false)
				return
	await _stop()
	_drive(_xz().direction_to(Route.CENTER))
	for i in 80:
		await physics_frame
	var radius := _xz().distance_to(Route.CENTER)
	_check("塔身阻挡",radius>1.42 and radius<1.55 and player.is_on_floor())
	for p in [Route.CENTER+Vector2(-2.5,2.45),Route.CENTER+Vector2(-8.2,2.45)]:
		if not await _walk(p):
			_check("沿麦田抵达西侧悬崖",false)
			return
	_drive(Vector2.LEFT)
	for i in 300:
		await physics_frame
		if resets:
			break
	await _stop()
	_check("落云后重生于原野安全地面",resets==1 and player.is_on_floor() and _xz().distance_to(outbound[0])<0.3)

func _run() -> void:
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	player = world._player
	camera = world._camera
	player.respawned.connect(func(): resets += 1)
	await _stop()
	var home := _xz()
	var land: IslandBuilder = world._island
	var angle := land.windmill_blades.rotation.z
	var route := [home,Vector2(-1.43,0.56),Vector2(-5.88,0.05),Route.FORK,Route.TURN,Route.START,
		Route.START.lerp(Route.END,0.5),Route.END,Route.CENTER+Vector2(2,3),
		Route.CENTER+Vector2(0,1.8),Route.CENTER+Vector2(-2.5,2.45),Route.CENTER+Route.BENCH+Vector2(0,0.91)]
	Input.action_press("sprint")
	for p in route:
		if not await _walk(p):
			_check("连续步行到风车岛",false)
			_finish()
			return
	await _stop()
	_check("自由镜头从原野进入风车岛",camera.free_view and land.is_on_windmill_island(player.position))
	_check("风车持续转动",not is_equal_approx(angle,land.windmill_blades.rotation.z))
	_check("长椅回信进入互动范围",world._active_spot != null and world._active_spot.name == "BenchLetter")
	await _interact()
	_check("E 展开回信",world._letter_panel.visible and player.controls_locked)
	await _interact()
	_check("E 合上回信",not world._letter_panel.visible and not player.controls_locked)
	camera.set_free_view(false)
	for i in 60:
		await physics_frame
	route.reverse()
	for p in route:
		if not await _walk(p):
			_check("原路返回",false)
			_finish()
			return
	await _stop()
	_check("固定全景原路返回原野",not camera.free_view and not land.is_on_windmill_island(player.position) and _xz().distance_to(home)<0.6)
	_check("无跳跃、坠落或传送",airborne == 0 and resets == 0 and distance>65)
	print("travelled ",distance," airborne frames ",airborne," resets ",resets)
	route.reverse()
	await _probe_edges(route)
	_finish()

func _finish() -> void:
	Input.action_release("sprint")
	_drive(Vector2.ZERO)
	if OS.get_cmdline_user_args().size():
		var file := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
		file.store_string(JSON.stringify(checks,"  "))
		file.close()
	quit(1 if failed else 0)

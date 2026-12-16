extends SceneTree
## Headless regression suite for Emerald Forest (Island 02):
## east approach -> cloud bridge -> mossy brook bridge -> mossy stone steps -> ranger treehouse letter ->
## east forest jetty -> return trip in fixed camera -> bridge rails & Mother Oak collision & seasonal materials.
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tests/emerald_forest_route.gd -- /tmp/emerald_forest.json

const Route := preload("res://scripts/scenery/emerald_forest/route.gd")
const ACTIONS := ["move_left", "move_right", "move_up", "move_down"]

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
	checks.append({"name": label, "status": "passed" if ok else "failed"})
	print(label, " ", ok, " at ", player.position)
	failed = failed or not ok

func _xz() -> Vector2:
	return Vector2(player.position.x, player.position.z)

func _drive(dir: Vector2) -> void:
	var right := Vector2(camera.global_basis.x.x, camera.global_basis.x.z).normalized()
	var down := Vector2(camera.global_basis.z.x, camera.global_basis.z.z).normalized()
	var v := Vector2(dir.dot(right), dir.dot(down))
	for i in 4:
		var strength: float = [-v.x, v.x, -v.y, v.y][i]
		if strength > 0.0001:
			Input.action_press(ACTIONS[i], strength)
		else:
			Input.action_release(ACTIONS[i])

func _walk(goal: Vector2) -> bool:
	for i in 720:
		var start := _xz()
		if start.distance_to(goal) < 0.28:
			print("reached ", goal, " at ", player.position)
			return true
		_drive(start.direction_to(goal))
		await physics_frame
		distance += start.distance_to(_xz())
		if not player.is_on_floor():
			airborne += 1
		if resets or _xz().distance_to(start) > 0.12:
			break
	print("blocked at ", player.position, " toward ", goal)
	return false

func _stop() -> void:
	_drive(Vector2.ZERO)
	for i in 18:
		await physics_frame

func _tap(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await physics_frame
		await physics_frame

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

	# 1. Sprint from Windbell Meadow east along the main road, across the cloud bridge,
	#    over the mossy brook bridge, up the mossy stone steps, to the Ranger's Treehouse porch table.
	var outbound: Array[Vector2] = [
		home,
		Vector2(4.7, 1.78),
		Vector2(7.0, 2.46),
		Vector2(9.8, 3.96),
		Vector2(12.4, 5.08),
		Route.FORK,
		Route.TURN,
		Route.START,
		Route.START.lerp(Route.END, 0.5),
		Route.END,
		Route.CENTER + Route.GLADE_WEST,
		Route.CENTER + Vector2(-5.2, 2.45),
		Route.CENTER + Vector2(Route.brook_center_x(Route.BROOK_CROSS_Z), Route.BROOK_CROSS_Z),
		Route.CENTER + Route.STEPS_BOTTOM,
		Route.CENTER + Route.STEPS_BOTTOM.lerp(Route.STEPS_TOP, 0.5),
		Route.CENTER + Route.STEPS_TOP,
		Route.CENTER + Route.PORCH_SPOT,
	]

	Input.action_press("sprint")
	for p in outbound:
		if not await _walk(p):
			_check("连续奔跑抵达翡翠森林树屋平台", false)
			_finish()
			return
	await _stop()

	_check("自由镜头进入翡翠森林并切换地点提示", camera.free_view and land.is_on_emerald_forest(player.position) and world._location_id == &"forest")
	_check("苔藓石阶登高至上层台地", player.position.y > Route.BASE + 1.20)
	_check("树屋木桌留信进入互动范围", world._active_spot != null and world._active_spot.name == "TreehouseLetter")

	await _tap(KEY_E)
	for i in 12:
		await process_frame
	_check("E 展开翡翠森林留信并使用森林邮票", world._letter_panel.visible and player.controls_locked and world._letter_panel.stamp != null and world._letter_panel.stamp.resource_path.ends_with("stamp_forest.png"))
	await _tap(KEY_E)
	for i in 6:
		await process_frame
	_check("E 合上翡翠森林留信并解除锁定", not world._letter_panel.visible and not player.controls_locked)

	# 2. Verify seasonal classification on Emerald Forest foliage & turf, plus particle focus tracking.
	var forest_node := land.get_node_or_null("EmeraldForestIsland") as Node3D
	var turf := forest_node.get_node_or_null("ForestTurf") as MeshInstance3D if forest_node else null
	var canopy := forest_node.get_node_or_null("EmeraldTree0/EmeraldCanopy") as MeshInstance3D if forest_node else null
	var flora := forest_node.get_node_or_null("ForestFlowersAndFerns") as MeshInstance3D if forest_node else null
	var turf_role := int((turf.material_override as ShaderMaterial).get_shader_parameter("season_role")) if turf and turf.material_override is ShaderMaterial else -1
	var canopy_role := int((canopy.material_override as ShaderMaterial).get_shader_parameter("season_role")) if canopy and canopy.material_override is ShaderMaterial else -1
	var flora_role := int((flora.material_override as ShaderMaterial).get_shader_parameter("season_role")) if flora and flora.material_override is ShaderMaterial else -1
	_check("翡翠森林草地/树冠/蕨类均接入四季着色器", turf_role == 3 and canopy_role == 1 and flora_role == 2)

	# 2b. Verify Emerald Forest Sika Deer trio spawn grounded & can be petted smoothly without locking controls.
	var deer_mgr = world._deer
	var doe = deer_mgr.get_deer("doe")
	var fawn = deer_mgr.get_deer("fawn")
	var stag = deer_mgr.get_deer("stag")
	_check("三只翡翠森林梅花鹿均已落地就位", doe != null and doe.placed and fawn != null and fawn.placed and stag != null and stag.placed)

	# 3. Walk out to the east forest small jetty and verify location stays in Emerald Forest.
	var to_jetty: Array[Vector2] = [
		Route.CENTER + Route.STEPS_TOP,
		Route.CENTER + Vector2(6.9, -0.35),
		Route.CENTER + Vector2(10.3, 1.25),
		Route.CENTER + Route.JETTY_ROOT,
		Route.CENTER + Route.JETTY_ROOT + Vector2(2.6, 0.0),
	]
	for p in to_jetty:
		if not await _walk(p):
			_check("步行抵达翡翠森林东侧小码头", false)
			_finish()
			return
	await _stop()
	_check("东侧森林小码头可站立且归属翡翠森林", player.is_on_floor() and land.is_on_emerald_forest(player.position))

	# Return from jetty back to steps top, then pet a deer in the west glade on the way back!
	var back_to_steps := to_jetty.duplicate()
	back_to_steps.reverse()
	for p in back_to_steps:
		if not await _walk(p):
			_check("从森林小码头返回主路", false)
			_finish()
			return

	# Approach the stag in the sunlit southeast glade to test live petting feedback.
	var stag_approach := Vector2(stag.global_position.x, stag.global_position.z) + Vector2(-1.25, -0.55)
	for p in [Route.CENTER + Vector2(5.2, 0.2), stag_approach]:
		if not await _walk(p):
			_check("走向林间公鹿附近", false)
			_finish()
			return
	await _stop()
	for i in 4:
		await process_frame
	_check("靠近梅花鹿显示自然轻抚提示", world._active_deer == stag and world._door_hint.visible and world._door_hint.text == "摸摸公鹿")
	await _tap(KEY_E)
	for i in 6:
		await physics_frame
		await process_frame
	var heart_sprite := stag.visual.get_node_or_null("JoyParticle0") as Sprite3D
	_check("E 轻抚梅花鹿触发开心跳跃、爱心粒子且不锁移动", stag.pet_count == 1 and stag.visual.is_happy() and heart_sprite != null and heart_sprite.visible and not player.controls_locked and not world.clock.paused)
	for p in [Route.CENTER + Vector2(5.2, 0.2), Route.CENTER + Route.STEPS_TOP]:
		if not await _walk(p):
			_check("轻抚后顺利回到上层石阶口", false)
			_finish()
			return

	camera.set_free_view(false)
	for i in 45:
		await physics_frame

	var inbound := outbound.slice(0, outbound.size() - 1)
	inbound.reverse()
	for p in inbound:
		if not await _walk(p):
			_check("固定全景原路返回风铃原野", false)
			_finish()
			return
	await _stop()
	_check("固定全景顺利返回风铃原野", not camera.free_view and world._location_id == &"meadow" and _xz().distance_to(home) < 0.7)
	_check("往返全程无跳跃、坠落或异常传送", airborne == 0 and resets == 0 and distance > 110.0)

	# 4. Walk back onto the cloud bridge midpoint and verify both guard rails prevent falling off.
	Input.action_release("sprint")
	for p in outbound.slice(0, 9):
		if not await _walk(p):
			_check("步行上桥复测护栏", false)
			_finish()
			return
	await _stop()
	var mid := outbound[8]
	var side := Route.START.direction_to(Route.END).orthogonal()
	for polarity: float in [-1.0, 1.0]:
		_drive(side * polarity)
		for i in 108:
			await physics_frame
		var offset := (_xz() - mid).dot(side) * polarity
		_check("森林木桥护栏阻挡 %d" % int(polarity), offset > 0.65 and offset < 0.96 and player.is_on_floor())
		if not await _walk(mid):
			_check("回到森林木桥中心", false)
			_finish()
			return

	_finish()

func _finish() -> void:
	Input.action_release("sprint")
	_drive(Vector2.ZERO)
	if OS.get_cmdline_user_args().size():
		var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(checks, "  "))
		file.close()
	quit(1 if failed else 0)

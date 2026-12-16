extends SceneTree
## godot --headless --fixed-fps 60 --script res://tests/arrival_fallback.gd -- /tmp/arrival.json
var checks: Array[Dictionary] = []
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func _check(label: String, ok: bool) -> void:
	checks.append({"name": label, "status": "passed" if ok else "failed"})
	if not ok:
		failed = true
		push_error(label)

func _run() -> void:
	var world := preload("res://scenes/main.tscn").instantiate()
	world.entering_from_post_office = true
	root.add_child(world)
	current_scene = world
	var player: PlayerPostman = world._player
	# Force a missed landing. Recovery must use the terrain in front of the door.
	player.position.y += 5.0
	var begin := Engine.get_physics_frames()
	await world.walk_from_post_office()
	_check("未贴地时在门前校正", player.is_on_floor() and player.position.distance_to(world._island.doorstep) < 1.1 and Engine.get_physics_frames() - begin < 22)
	var start := player.position
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2, 2, 0.1)
	col.shape = shape
	wall.add_child(col)
	wall.position = start + IslandBuilder.DOOR_OUT * 0.5 + Vector3.UP
	wall.rotation.y = IslandBuilder.DOOR_YAW
	world.add_child(wall)
	player.step_out(0.83)
	begin = Engine.get_physics_frames()
	await world.finish_arrival()
	_check("实体阻挡时停在原侧并限时解锁", player.position.distance_to(start) < 0.3 and player.finished_step() and not player.controls_locked and not world._camera.controls_locked and Engine.get_physics_frames() - begin < 80)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(checks))
	print("Arrival fallback: ", checks)
	quit(1 if failed else 0)

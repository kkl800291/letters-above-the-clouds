extends SceneTree
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tests/encounters.gd -- /tmp/encounters.json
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

func _place_player(pos: Vector3) -> void:
	var player := world._player as PlayerPostman
	player.set_physics_process(false)
	player.global_position = pos
	player.reset_physics_interpolation()

func _count(enc: Node3D, id: String) -> int:
	return (enc._batches[id] as MultiMesh).visible_instance_count

func _run() -> void:
	world = preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(6)

	var enc: Node3D = world._encounters
	_check("场景偶遇控制器已静态挂载为 world._encounters", enc != null and is_instance_valid(enc) and enc.get_parent() == world)

	# Determinism and real variation across seeds
	enc.reseed(731)
	var sig_a := []
	for s in enc._sites:
		sig_a.append([s.kind, snappedf(s.at.x, 0.01), snappedf(s.at.z, 0.01), s.count])
	enc.reseed(731)
	var sig_a2 := []
	for s in enc._sites:
		sig_a2.append([s.kind, snappedf(s.at.x, 0.01), snappedf(s.at.z, 0.01), s.count])
	enc.reseed(919)
	var sig_b := []
	for s in enc._sites:
		sig_b.append([s.kind, snappedf(s.at.x, 0.01), snappedf(s.at.z, 0.01), s.count])
	_check("固定种子可稳定复现", sig_a == sig_a2 and sig_a.size() >= 10)
	_check("不同随机种子产生实际分布变化", sig_a != sig_b)

	# Verify batches respect caps
	var caps_ok := true
	for id in enc.LIMITS:
		if not enc._batches.has(id) or (enc._batches[id] as MultiMesh).instance_count != enc.LIMITS[id]:
			caps_ok = false
	_check("MultiMesh 批次与上限配置完整", caps_ok)

	# Switch back to reproducible seed 731, daytime summer
	enc.reseed(731)
	world.clock.paused = false
	world.clock.hour = 12.0
	world.clock.day = 1
	world.clock.advance(0.0)

	# 1. Sparrows near doorway/orchard slope: appear when near, startle & take flight when close
	var flock_site = null
	for s in enc._sites:
		if s.kind == "flock" and s.at.z > -10.0:
			flock_site = s
			break
	_check("门前下坡存在麻雀群落脚点", flock_site != null)
	_place_player(flock_site.at + Vector3(0, 0, 3.2))
	await _frames(36)
	var perched_birds := _count(enc, "Sparrows")
	var perched_wings := _count(enc, "Wings")
	_check("麻雀群在视野靠近时落地可见且翅膀匹配", perched_birds >= 2 and perched_wings == perched_birds * 2 and not flock_site.triggered)

	_place_player(flock_site.at + Vector3(0, 0, 1.1))
	await _frames(20)
	_check("玩家贴近后麻雀受惊起飞", flock_site.triggered and flock_site.age > 0.05)

	# 2. Butterflies in meadow: active in daytime, drift away on approach, hidden in winter
	var pair_site = null
	for s in enc._sites:
		if s.kind == "pair" and s.at.z > -10.0:
			pair_site = s
			break
	_check("花间存在双蝶偶遇点", pair_site != null)
	_place_player(pair_site.at + Vector3(0, 0, 3.2))
	await _frames(36)
	var bugs_day := _count(enc, "Butterflies")
	_place_player(pair_site.at + Vector3(0, 0, 0.9))
	await _frames(24)
	var drift_len: float = pair_site.drift.length()
	_check("花间蝴蝶白昼可见且靠近时让开", bugs_day >= 4 and drift_len > 0.15)

	world.clock.day = 15
	await _frames(80)
	_check("冬季蝴蝶平滑退场", world.clock.season == 3 and _count(enc, "Butterflies") == 0)
	world.clock.day = 1
	await _frames(50)

	# 3. Stream trout leap + ripples + spray
	var pool_site = null
	for s in enc._sites:
		if s.kind == "pool":
			pool_site = s
			break
	_check("溪水存在跃鱼偶遇点", pool_site != null)
	_place_player(pool_site.at + Vector3(2.2, 0.6, 0))
	var saw_trout := false
	var saw_ripples := false
	var saw_spray := false
	for step in 90:
		await _frames(2)
		if _count(enc, "Trout") > 0:
			saw_trout = true
		if _count(enc, "Ripples") > 0:
			saw_ripples = true
		if _count(enc, "Spray") > 0:
			saw_spray = true
		if saw_trout and saw_ripples and saw_spray:
			break
	_check("靠近溪水触发小鱼跃出并带水纹与水花", saw_trout and saw_ripples and saw_spray)

	# 4. Jetty crabs react on approach
	var jetty_site = null
	for s in enc._sites:
		if s.kind == "jetty":
			jetty_site = s
			break
	_check("码头存在横行小蟹偶遇点", jetty_site != null)
	_place_player(jetty_site.at + Vector3(4.0, 0, 0))
	await _frames(36)
	var crabs_seen := _count(enc, "Crabs")
	_place_player(jetty_site.at + Vector3(1.2, 0, 0))
	await _frames(24)
	_check("码头小蟹可见且靠近时受惊避让", crabs_seen >= 2 and jetty_site.triggered and jetty_site.reaction > 0.25)

	# 5. Night fireflies appear at night while daytime creatures fade out
	var light_site = null
	for s in enc._sites:
		if s.kind == "lights":
			light_site = s
			break
	_check("林荫与桥头存在夜间萤火虫点位", light_site != null)
	_place_player(light_site.at + Vector3(0, 0, 2.5))
	await _frames(30)
	var fireflies_day := _count(enc, "Fireflies")
	world.clock.hour = 22.0
	world.clock.advance(0.0)
	await _frames(72)
	var fireflies_night := _count(enc, "Fireflies")
	var day_birds_night := _count(enc, "Sparrows")
	_check("白昼无萤火虫、星夜萤火虫亮起且日间雀群退场", fireflies_day == 0 and fireflies_night >= 5 and day_birds_night == 0)

	# 6. Pause freeze when clock.paused is true
	var frozen_t: float = enc._time
	world.clock.paused = true
	await _frames(20)
	_check("clock.paused 期间偶遇时钟完全冻结", enc._time == frozen_t)
	world.clock.paused = false

	# 7. Distance culling: far away yields 0 visible instances
	_place_player(Vector3(120.0, 10.0, 120.0))
	await _frames(15)
	var total_far := 0
	for id in enc._batches:
		total_far += _count(enc, id)
	_check("远离岛屿时所有偶遇实例完成视距裁剪", total_far == 0)

	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(checks))
	quit(1 if failures else 0)

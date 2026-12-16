extends SceneTree
## Headless verification for seasonal resident events, cross-island gatherings,
## multi-waypoint daily walks, exploration/deer reactions, and 3-stage neighbor errand.
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tests/resident_events.gd -- /tmp/resident_events.json

const Lines := preload("res://scripts/story/village_lines.gd")
const ForestRoute := preload("res://scripts/scenery/emerald_forest/route.gd")

var checks: Array[Dictionary] = []
var failures := 0
var world: Node3D

func _initialize() -> void:
	call_deferred("_run")

func _check(label: String, ok: bool) -> void:
	checks.append({"name": label, "status": "passed" if ok else "failed"})
	print(label, " ", ok)
	if not ok:
		failures += 1
		push_error(label)

func _physics(count: int) -> void:
	for i in count:
		await physics_frame

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _grounded(actor: StaticBody3D) -> bool:
	var space := world.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(actor.global_position + Vector3.UP * 2.5, actor.global_position - Vector3.UP * 2.5, 2)
	var hit := space.intersect_ray(q)
	return not hit.is_empty() and absf(actor.global_position.y - hit.position.y) < 0.06 and hit.normal.y >= 0.86

func _run() -> void:
	world = preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await _physics(10)
	await _frames(4)

	var residents: Node3D = world._residents
	var land: IslandBuilder = world._island
	var actors := {}
	for node in get_nodes_in_group("residents"):
		actors[node.resident_id] = node
	var granny: StaticBody3D = actors["granny"]
	var wright: StaticBody3D = actors["wright"]
	var keeper: StaticBody3D = actors["keeper"]

	# 1. Verify Summer multi-waypoint routes cover meaningful ground (not stuck in 0.5m)
	_check("夏季日间路线含多个漫步路点", granny.waypoints.size() >= 4 and wright.waypoints.size() >= 3 and keeper.waypoints.size() >= 3)
	var g_start := Vector2(granny.global_position.x, granny.global_position.z)
	granny.idle_time = 0.0
	await _physics(140)
	var g_moved := Vector2(granny.global_position.x, granny.global_position.z).distance_to(g_start)
	_check("夏季白昼居民可沿村路长距离走动", g_moved > 1.2)

	# 2. Switch to Autumn (season 2 via real next_season()): Granny visits Emerald Forest, Wright helps Keeper on Windmill Island
	world.clock.next_season()
	await _physics(8)
	var aut_pair_dist: float = wright.global_position.distance_to(keeper.global_position)
	_check("秋季事件：东屋阿婆走过新木桥到翡翠森林散步",
		world.clock.season == 2 and _grounded(granny) and land.is_on_emerald_forest(granny.global_position))
	_check("秋季事件：船匠跨长桥去远风风车岛帮老人修木轮",
		_grounded(wright) and _grounded(keeper)
		and land.is_on_windmill_island(wright.global_position)
		and aut_pair_dist < 2.2)
	var aut_line: String = residents.begin(granny)["line"]
	residents.finish()
	_check("秋季交谈触发阿婆在翡翠森林的季节事件台词", aut_line in Lines.SEASON_EVENTS["granny"][2])

	# 3. Switch to Winter (season 3): All 3 neighbors gather warmly at White Sail Post Office courtyard
	world.clock.next_season()
	await _physics(8)
	var win_gw: float = granny.global_position.distance_to(wright.global_position)
	var win_gk: float = granny.global_position.distance_to(keeper.global_position)
	_check("冬季事件：三位岛民全员齐聚邮局门灯前小院暖聊",
		world.clock.season == 3 and _grounded(granny) and _grounded(wright) and _grounded(keeper)
		and win_gw < 2.5 and win_gk < 2.5
		and land.get_location_id(keeper.global_position) == &"meadow")
	var win_line: String = residents.begin(keeper)["line"]
	residents.finish()
	_check("冬季交谈触发守风老人雪天聚会台词", win_line in Lines.SEASON_EVENTS["keeper"][3])

	# 4. Switch to Spring (season 0): Granny & Keeper gather by creek bridge, Wright visits Emerald Forest
	world.clock.next_season()
	await _physics(8)
	var spr_pair_dist: float = granny.global_position.distance_to(keeper.global_position)
	_check("春季事件：阿婆与守风老人在原野溪桥旁结伴赏花",
		world.clock.season == 0 and _grounded(granny) and _grounded(keeper) and spr_pair_dist < 2.2
		and not land.is_on_windmill_island(keeper.global_position))
	_check("春季事件：西屋船匠过东桥前往翡翠森林踏青",
		_grounded(wright) and land.is_on_emerald_forest(wright.global_position))
	var spr_line: String = residents.begin(wright)["line"]
	residents.finish()
	_check("春季交谈触发船匠在翡翠森林的季节事件台词", spr_line in Lines.SEASON_EVENTS["wright"][0])

	# 5. Return to Summer (season 1) & verify exploration & deer petting reactions
	world.clock.next_season()
	await _physics(8)
	residents.mark_forest_visited()
	residents.mark_deer_petted()
	# First talk in Summer clears period greeting if not yet greeted, then reacts to deer & forest.
	var r1: String = residents.begin(wright)["line"]
	residents.finish()
	var r2: String = residents.begin(wright)["line"]
	residents.finish()
	var r3: String = residents.begin(wright)["line"]
	residents.finish()
	var saw_deer: bool = Lines.REACTIONS["wright"]["deer"] in [r1, r2, r3]
	var saw_forest: bool = Lines.REACTIONS["wright"]["forest"] in [r1, r2, r3]
	_check("踏足翡翠森林与摸过梅花鹿后触发居民专属回应", saw_deer and saw_forest)

	# 6. 3-stage neighbor word-passing mini-episode ("带口信": granny -> keeper -> granny)
	var ask_hit := false
	for i in 5:
		var l: String = residents.begin(granny)["line"]
		residents.finish()
		if l == Lines.ERRAND["ask"]:
			ask_hit = true
			break
	_check("邻里小情节阶段 1：阿婆托邮差带话给守风老人", ask_hit and residents.errand_stage == 1)

	var reply_hit := false
	for i in 5:
		var l: String = residents.begin(keeper)["line"]
		residents.finish()
		if l == Lines.ERRAND["reply"]:
			reply_hit = true
			break
	_check("邻里小情节阶段 2：守风老人听见口信后托邮差回话", reply_hit and residents.errand_stage == 2)

	var done_hit := false
	for i in 4:
		var l: String = residents.begin(granny)["line"]
		residents.finish()
		if l == Lines.ERRAND["done"]:
			done_hit = true
			break
	_check("邻里小情节阶段 3：阿婆收到回话笑谈收尾", done_hit and residents.errand_stage == 3)

	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(checks, "  "))
		file.close()
	quit(1 if failures else 0)

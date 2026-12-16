extends SceneTree
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tests/outer_life.gd -- /tmp/outer_life.json

const OuterLifeCopy := preload("res://scripts/story/outer_life_copy.gd")
const MailManagerScript := preload("res://scripts/systems/mail_manager.gd")

var world: Node3D
var checks: Array[Dictionary] = []
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(label: String, ok: bool, detail: String = "") -> void:
	var row := {"name": label, "status": "passed" if ok else "failed"}
	if not detail.is_empty():
		row["message"] = detail
	checks.append(row)
	print("[%s] %s%s" % ["PASS" if ok else "FAIL", label, "" if detail.is_empty() else " (" + detail + ")"])
	if not ok:
		failures += 1
		push_error(label + ("" if detail.is_empty() else " — " + detail))

func _frames(count: int) -> void:
	for _i in count:
		await physics_frame

func _tap(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		await _frames(2)

func _place_player(pos: Vector3) -> void:
	var player: PlayerPostman = world._player
	player.velocity = Vector3.ZERO
	player.global_position = pos
	player.reset_physics_interpolation()
	await _frames(6)

func _run() -> void:
	# 1. Verify narrative copy contract (4 keepers + 2 animal types, zero dashes, zero key names)
	var keepers_ok := OuterLifeCopy.KEEPERS.has_all(["lighthouse", "terraces", "hotspring", "observatory"])
	var animals_ok := OuterLifeCopy.ANIMALS.has_all(["post_cat", "sheep"])
	var clean_text := true
	for k in ["lighthouse", "terraces", "hotspring", "observatory"]:
		var d: Dictionary = OuterLifeCopy.KEEPERS.get(k, {})
		var arrs: Array = [d.get("periods", []), d.get("casual", []), d.get("after_delivery", [])]
		if (arrs[0] as Array).size() != 4 or (arrs[1] as Array).size() < 3 or (arrs[2] as Array).size() < 2:
			keepers_ok = false
		var strings: Array[String] = [str(d.get("name", "")), str(d.get("prompt", "")), str(d.get("after_all_stamps", ""))]
		for a in arrs:
			for s in a:
				strings.append(str(s))
		for s in strings:
			if s.is_empty() or s.contains("——") or s.contains("—") or s.contains("--") or s.contains("按 E") or s.contains("Tab") or s.contains("Esc"):
				clean_text = false
	for ak in ["post_cat", "sheep"]:
		var ad: Dictionary = OuterLifeCopy.ANIMALS.get(ak, {})
		var reacts: Array = ad.get("reactions", [])
		if reacts.size() < 3 or str(ad.get("prompt", "")).is_empty():
			animals_ok = false
		for s in [str(ad.get("prompt", ""))] + reacts:
			var t := str(s)
			if t.is_empty() or t.contains("——") or t.contains("—") or t.contains("--") or t.contains("按 E"):
				clean_text = false
	_check("远岛守岛人与小动物文案完整且符合 WRITING 规范", keepers_ok and animals_ok and clean_text,
		"keepers=%s animals=%s clean=%s" % [keepers_ok, animals_ok, clean_text])

	# 2. Boot main world & ensure all 4 outer islands are synchronously ready
	world = preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(6)
	world._island.ensure_archipelago_ready()
	await _frames(4)

	var tmp_save := "/tmp/cloud_mail_outer_life_%d.json" % Time.get_ticks_usec()
	MailManagerScript.clear_save(tmp_save)
	world.mail.setup(tmp_save, true)

	# 3. Verify 4 outer keepers registered cleanly without polluting "residents" or "interactables"
	var ok_nodes := get_nodes_in_group("outer_keepers")
	var home_res := get_nodes_in_group("residents")
	var base_inter := get_nodes_in_group("interactables")
	_check("4 位远岛守岛人注册在 outer_keepers 组且不干扰既有组计数",
		ok_nodes.size() == 4 and home_res.size() == 3 and base_inter.size() == 5,
		"outer=%d home=%d inter=%d" % [ok_nodes.size(), home_res.size(), base_inter.size()])

	# 4. Verify all 4 outer keepers ground cleanly on their islands
	var space := world.get_world_3d().direct_space_state
	var all_grounded := true
	var ground_detail := []
	for kid in ["lighthouse", "terraces", "hotspring", "observatory"]:
		var k = world._outer_keepers.get_keeper(kid)
		# Refresh raycast snap now that outer island colliders exist
		world._outer_keepers._place_local(k, k.home_local)
		var ray := PhysicsRayQueryParameters3D.create(k.global_position + Vector3.UP * 3.0, k.global_position - Vector3.UP * 3.0, 2)
		var hit := space.intersect_ray(ray)
		var ok: bool = k != null and k.placed and k.visual != null and k.visual.is_using_glb() and not hit.is_empty() and absf(k.global_position.y - hit.position.y) < 0.08 and k.collision_layer == 1
		if not ok:
			all_grounded = false
		ground_detail.append("%s=%.3f(glb=%s)" % [kid, absf(k.global_position.y - hit.position.y) if not hit.is_empty() else -1.0, k.visual.is_using_glb() if k and k.visual else false])
	_check("4 座远岛守岛人均加载绑骨 3D 模型、贴地站稳且不占用镜头层碰撞", all_grounded, " ".join(ground_detail))

	# 4b. Verify styled hero props instantiated cleanly across home & outer islands
	var board_ok := world._island.mail_board_node.get_node_or_null("StyledMailDispatchBoard") != null
	var cat_node = world._animals.get_animal("post_cat")
	var cat_glb_ok: bool = cat_node != null and cat_node.cat_visual != null and cat_node.cat_visual.is_using_glb()
	var torii_ok := false
	var brazier_ok := false
	var cargo_ok := false
	for isl in world._island.archipelago.get_outer_islands():
		if isl.key == "hotspring" and isl.silhouette.get_node_or_null("OnsenToriiGate") != null:
			torii_ok = true
		elif isl.key == "observatory" and isl.silhouette.get_node_or_null("StarlightBrazier_0") != null:
			brazier_ok = true
		elif isl.key == "lighthouse" and isl.detail.get_node_or_null("HarborCargoCluster") != null:
			cargo_ok = true
	_check("邮局派信木牌、小橘猫、温泉鸟居、星火铜盆与码头货堆均已接入高精 3D 模型",
		board_ok and cat_glb_ok and torii_ok and brazier_ok and cargo_ok,
		"board=%s cat=%s torii=%s brazier=%s cargo=%s" % [board_ok, cat_glb_ok, torii_ok, brazier_ok, cargo_ok])

	# 5. Chat with an outer keeper (observatory astronomer) -> opens conversation panel & closes cleanly
	var astro = world._outer_keepers.get_keeper("observatory")
	var astro_stand: Vector3 = astro.global_position + Vector3(0.0, 0.05, 1.35)
	var a_ray := PhysicsRayQueryParameters3D.create(astro_stand + Vector3.UP * 2.0, astro_stand - Vector3.UP * 2.0, 2)
	var a_hit := space.intersect_ray(a_ray)
	if not a_hit.is_empty():
		astro_stand.y = a_hit.position.y + 0.02
	await _place_player(astro_stand)
	_check("靠近远岛守岛人显示交谈提示",
		world._active_outer_keeper == astro and world._door_hint.visible and world._door_hint.text == OuterLifeCopy.KEEPERS["observatory"]["prompt"],
		"prompt=%s" % world._door_hint.text)

	await _tap(KEY_E)
	await _frames(5)
	_check("按 E 与远岛守岛人展开对话并锁定操控，按 Esc 顺畅关闭",
		world._conversation.visible and world._conversation.speaker_name == "观星学者" and world._player.controls_locked,
		"speaker=%s line=%s" % [world._conversation.speaker_name, world._conversation.line])
	await _tap(KEY_ESCAPE)
	await _frames(4)

	# 6. Direct mail handoff to Lighthouse Keeper when holding Wave 1 order_lighthouse!
	world.mail.pickup_next_wave(world.clock, "meadow")
	var lh = world._outer_keepers.get_keeper("lighthouse")
	var lh_stand: Vector3 = lh.global_position + Vector3(0.0, 0.05, 1.35)
	var l_ray := PhysicsRayQueryParameters3D.create(lh_stand + Vector3.UP * 2.0, lh_stand - Vector3.UP * 2.0, 2)
	var l_hit := space.intersect_ray(l_ray)
	if not l_hit.is_empty():
		lh_stand.y = l_hit.position.y + 0.02
	await _place_player(lh_stand)
	_check("携带对应岛屿信件靠近守岛人切换为「递交信件」提示",
		world._active_outer_keeper == lh and world._door_hint.text.contains("老守塔人") and world._door_hint.text.contains("递交"),
		"prompt=%s" % world._door_hint.text)

	await _tap(KEY_E)
	await _frames(8)
	var handoff_ok: bool = world._letter_panel.visible and world._postmark_toast.visible and ("lighthouse" in world.mail.collected_stamps) and ("order_lighthouse" in world.mail.delivered_orders)
	_check("向守岛人当面递交信件展开回信、盖戳并归档", handoff_ok,
		"title=%s stamps=%s" % [world._letter_panel.letter_title, str(world.mail.collected_stamps)])
	await _tap(KEY_ESCAPE)
	await _frames(4)

	# Chat again after delivery -> triggers heartfelt post-delivery line!
	await _tap(KEY_E)
	await _frames(5)
	var after_lines: Array = OuterLifeCopy.KEEPERS["lighthouse"]["after_delivery"]
	_check("送信后与守岛人交谈触发专属收信后感怀台词",
		world._conversation.visible and (world._conversation.line in after_lines),
		"line=%s" % world._conversation.line)
	await _tap(KEY_ESCAPE)
	await _frames(4)

	# 7. Pet the Post Office Ginger Cat ("post_cat")
	var cat = world._animals.get_animal("post_cat")
	var cat_pos: Vector3 = world._animals.get_world_position(cat)
	var cat_stand := cat_pos + Vector3(0.0, 0.05, 1.1)
	var c_ray := PhysicsRayQueryParameters3D.create(cat_stand + Vector3.UP * 2.0, cat_stand - Vector3.UP * 2.0, 2)
	var c_hit := space.intersect_ray(c_ray)
	if not c_hit.is_empty():
		cat_stand.y = c_hit.position.y + 0.02
	await _place_player(cat_stand)
	_check("靠近白帆邮局小橘猫触发轻抚提示且不与邮局信件/阿婆冲突",
		world._active_spot == null and world._active_resident == null and world._active_animal == cat and world._door_hint.text == OuterLifeCopy.ANIMALS["post_cat"]["prompt"],
		"prompt=%s" % world._door_hint.text)

	await _tap(KEY_E)
	await _frames(5)
	_check("按 E 轻抚邮局小橘猫触发眯眼欢跳与爱心特效且不锁定移动",
		cat.pet_count == 1 and cat.cat_visual.is_happy() and not world._player.controls_locked,
		"pet_count=%d happy=%s" % [cat.pet_count, cat.cat_visual.is_happy()])

	# 8. Pet a Windmill Island Fluffy Sheep ("sheep_0")
	var sheep = world._animals.get_animal("sheep_0")
	var sheep_pos: Vector3 = world._animals.get_world_position(sheep)
	var sheep_stand := sheep_pos + Vector3(0.0, 0.05, 1.25)
	var s_ray := PhysicsRayQueryParameters3D.create(sheep_stand + Vector3.UP * 2.0, sheep_stand - Vector3.UP * 2.0, 2)
	var s_hit := space.intersect_ray(s_ray)
	if not s_hit.is_empty():
		sheep_stand.y = s_hit.position.y + 0.02
	await _place_player(sheep_stand)
	_check("远风风车岛 4 只绵羊均已接入互动且靠近触发轻抚提示",
		get_nodes_in_group("friendly_animals").size() == 5 and world._active_animal == sheep and world._door_hint.text == OuterLifeCopy.ANIMALS["sheep"]["prompt"],
		"animals=%d prompt=%s" % [get_nodes_in_group("friendly_animals").size(), world._door_hint.text])

	await _tap(KEY_E)
	await _frames(5)
	_check("按 E 轻抚风车小绵羊触发欢跳抖毛与爱心特效",
		sheep.pet_count == 1 and sheep.happy_timer > 0.0 and not world._player.controls_locked,
		"pet_count=%d happy_timer=%.2f" % [sheep.pet_count, sheep.happy_timer])

	MailManagerScript.clear_save(tmp_save)

	var out_args := OS.get_cmdline_user_args()
	if not out_args.is_empty():
		var f := FileAccess.open(out_args[0], FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(checks, "\t"))
			f.close()
	print("%d outer life & animals checks, %d failures" % [checks.size(), failures])
	quit(1 if failures > 0 else 0)

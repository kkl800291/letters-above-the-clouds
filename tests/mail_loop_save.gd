extends SceneTree
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tests/mail_loop_save.gd -- /tmp/mail_loop_save.json

const MailOrdersCopy := preload("res://scripts/story/mail_orders_copy.gd")
const MailManagerScript := preload("res://scripts/systems/mail_manager.gd")
const StampAlbumScript := preload("res://scripts/ui/stamp_album.gd")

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

func _run() -> void:
	# 1. Verify narrative copy contract (7 orders, 7 stamps, no em-dashes, no key names in UI prompts)
	var copy_ok := MailOrdersCopy.ORDERS.size() == 7 and MailOrdersCopy.STAMPS.size() == 7
	var no_dash := true
	for o in MailOrdersCopy.ORDERS:
		for k in ["title", "clue", "brief", "reply_title", "reply_body", "reply_signature"]:
			var s := str(o.get(k, ""))
			if s.is_empty() or s.contains("——") or s.contains("--"):
				no_dash = false
	var no_key_ui := true
	for k in MailOrdersCopy.UI:
		var s := str(MailOrdersCopy.UI[k])
		if s.contains("按 E") or s.contains("Tab") or s.contains("Esc") or s.contains("——"):
			no_key_ui = false
	_check("送信委托、回信与邮票文案完整且符合 WRITING 规范", copy_ok and no_dash and no_key_ui,
		"orders=%d stamps=%d no_dash=%s no_key_ui=%s" % [MailOrdersCopy.ORDERS.size(), MailOrdersCopy.STAMPS.size(), no_dash, no_key_ui])

	# 2. Boot main world with isolated temporary save file
	var tmp_save := "/tmp/cloud_mail_test_save_%d.json" % Time.get_ticks_usec()
	MailManagerScript.clear_save(tmp_save)

	world = preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(6)
	world._island.ensure_archipelago_ready()
	await _frames(4)

	var mail: MailManagerScript = world.mail
	mail.setup(tmp_save, true)
	world._sync_mail_board_marker()

	var player: PlayerPostman = world._player
	var album: StampAlbumScript = world._stamp_album
	var board: Node3D = world._island.mail_board_node
	_check("白帆邮局派信木牌就位且首批待接信徽章亮起",
		board != null and world._island.mail_board_marker != null and world._island.mail_board_marker.visible and mail.has_pickup_available())

	# 3. Walk to MailDispatchBoard & press E to pick up Wave 1 -> opens StampAlbum
	player.set_physics_process(false)
	player.global_position = board.global_position + Vector3(0.0, 0.05, 1.0)
	player.reset_physics_interpolation()
	await _frames(4)
	_check("靠近派信木牌触发接信提示且不与原五处信件冲突",
		world._active_spot == null and world._active_mail_board and world._door_hint.visible,
		"prompt=%s" % world._door_hint.text)

	await _tap(KEY_E)
	await _frames(6)
	_check("按 E 领取首批 3 封跨岛信件并自动打开邮包手账",
		album.visible and mail.get_active_orders().size() == 3 and world.clock.paused and player.controls_locked,
		"active=%d tab=%d" % [mail.get_active_orders().size(), album.active_tab])

	# 4. Verify album tab switching & compass tracking
	await _tap(KEY_2)
	await _frames(3)
	var on_stamps := album.active_tab == StampAlbumScript.Tab.STAMPS
	await _tap(KEY_3)
	await _frames(3)
	var on_replies := album.active_tab == StampAlbumScript.Tab.REPLIES
	await _tap(KEY_1)
	await _frames(3)
	mail.set_tracked_order("order_lighthouse", world.clock, "meadow")
	var tracked_lh := mail.get_tracked_island_id() == "lighthouse"
	await _tap(KEY_ESCAPE)
	await _frames(4)
	_check("集邮册三栏切换、罗盘追踪与 Esc 收起恢复控制正常",
		on_stamps and on_replies and tracked_lh and not album.visible and not world.clock.paused and not player.controls_locked)

	# 5. Open & close album via Tab shortcut
	await _tap(KEY_TAB)
	await _frames(4)
	var opened_tab := album.visible
	await _tap(KEY_TAB)
	await _frames(4)
	_check("按 Tab 可随时开合邮包与集邮册", opened_tab and not album.visible)

	# 6. Build lookup of all interactable spots across home + outer islands
	var all_spots := {}
	for gname in ["interactables", "archipelago_interactables"]:
		for n in get_nodes_in_group(gname):
			all_spots[n.story_id] = n

	# Deliver Wave 1 (windmill -> bench, forest -> treehouse, lighthouse -> lighthouse)
	var expected_reply_title := str(mail.get_order_by_id("order_windmill").get("reply_title", ""))
	var bench_spot: InteractableSpot = all_spots["bench"]
	player.global_position = bench_spot.global_position + Vector3(0.0, 0.05, 0.6)
	player.reset_physics_interpolation()
	await _frames(5)
	_check("携带待送信件靠近收件点显示「递交信件」提示",
		world._active_spot == bench_spot and world._door_hint.text.contains("守风老人"),
		"prompt=%s" % world._door_hint.text)

	await _tap(KEY_E)
	await _frames(10)
	_check("按 E 递交信件后展开回信、触发盖戳动效并收录邮票与回信",
		world._letter_panel.visible
		and world._letter_panel.letter_title == expected_reply_title
		and world._postmark_toast.visible
		and "windmill" in mail.collected_stamps
		and mail.reply_archive.size() == 1,
		"title=%s stamps=%s replies=%d" % [world._letter_panel.letter_title, str(mail.collected_stamps), mail.reply_archive.size()])
	await _tap(KEY_ESCAPE)
	await _frames(4)

	# Deliver remaining Wave 1 orders (forest & lighthouse)
	for sid in ["treehouse", "lighthouse"]:
		var sp: InteractableSpot = all_spots[sid]
		player.global_position = sp.global_position + Vector3(0.0, 0.05, 0.6)
		player.reset_physics_interpolation()
		world._island.archipelago.update_world(0.5, player.global_position, world.clock.hour)
		await _frames(5)
		await _tap(KEY_E)
		await _frames(6)
		await _tap(KEY_ESCAPE)
		await _frames(4)
	_check("首批 3 封全部送达后自动解锁第 2 批外岛委托",
		mail.delivered_orders.size() == 3 and mail.next_available_wave() == 2 and world._island.mail_board_marker.visible,
		"delivered=%d next_wave=%d" % [mail.delivered_orders.size(), mail.next_available_wave()])

	# Pick up & deliver Wave 2 (terraces, hotspring, observatory) -> unlocks Wave 3 (meadow finale)
	mail.pickup_next_wave(world.clock, "lighthouse")
	for sid in ["terraces", "hotspring", "observatory"]:
		var sp: InteractableSpot = all_spots[sid]
		player.global_position = sp.global_position + Vector3(0.0, 0.05, 0.6)
		player.reset_physics_interpolation()
		world._island.archipelago.update_world(0.5, player.global_position, world.clock.hour)
		await _frames(5)
		await _tap(KEY_E)
		await _frames(6)
		await _tap(KEY_ESCAPE)
		await _frames(4)
	_check("第 2 批 3 座远岛送达后自动解锁收官返程信（第 3 批）",
		mail.delivered_orders.size() == 6 and mail.next_available_wave() == 3)

	# Pick up & deliver Wave 3 finale at RedPostbox -> completes 7/7 stamps & replies
	mail.pickup_next_wave(world.clock, "meadow")
	var mbox: InteractableSpot = all_spots["mailbox"]
	player.global_position = mbox.global_position + Vector3(0.0, 0.05, 0.6)
	player.reset_physics_interpolation()
	await _frames(4)
	await _tap(KEY_E)
	await _frames(8)
	await _tap(KEY_ESCAPE)
	await _frames(4)
	_check("返航红邮筒交付收官信集齐 7/7 纪念邮票与 7 封珍藏回信",
		mail.collected_stamps.size() == 7 and mail.delivered_orders.size() == 7 and mail.reply_archive.size() == 7 and not mail.has_pickup_available(),
		"stamps=%d delivered=%d replies=%d" % [mail.collected_stamps.size(), mail.delivered_orders.size(), mail.reply_archive.size()])

	# 7. Verify JSON save file persisted & reloads cleanly into a fresh MailManager
	var summary := MailManagerScript.load_summary(tmp_save)
	var reloaded := MailManagerScript.new()
	reloaded.setup(tmp_save, true)
	_check("本地 JSON 存档完整落盘且重启后准确恢复邮票、进度与回信夹",
		summary.get("has_save", false)
		and int(summary.get("stamps_count", 0)) == 7
		and reloaded.loaded_from_save
		and reloaded.collected_stamps.size() == 7
		and reloaded.delivered_orders.size() == 7
		and reloaded.reply_archive.size() == 7
		and reloaded.stamp_records.size() == 7,
		"summary=%s" % str(summary))

	MailManagerScript.clear_save(tmp_save)

	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(checks))
	print(checks.size(), " mail loop & save checks, ", failures, " failures")
	quit(1 if failures else 0)

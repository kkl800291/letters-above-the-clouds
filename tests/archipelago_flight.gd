extends SceneTree
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tests/archipelago_flight.gd -- /tmp/archipelago_flight.json

const ArchipelagoData := preload("res://scripts/world/archipelago_data.gd")
const ArchipelagoScript := preload("res://scripts/world/archipelago.gd")
const AirshipControllerScript := preload("res://scripts/entities/airship_controller.gd")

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
	for i in count:
		await physics_frame

func _tap(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		await _frames(2)

func _check_meadow(isl: Dictionary) -> void:
	var terrain := isl.silhouette.get_node("Terrain") as MeshInstance3D
	var colors: PackedColorArray = terrain.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var meadow := 0
	var stone := 0
	for color in colors:
		if color.a > 0.8:
			meadow += 1
		elif color.a < 0.1:
			stone += 1
	var ground := terrain.material_override as ShaderMaterial
	_check("%s草地有独立的四季草纹，石面和步道保留原色" % isl.name,
		ground.shader.resource_path == "res://shaders/outer_meadow.gdshader" and meadow > 0 and stone > 0
		and ground.get_shader_parameter("season_weights") != null)
	var fields := ["IslandGrassField"]
	if isl.id == &"terraces":
		fields.append("IslandWheatField")
	for field in fields:
		var close := isl.detail.get_node_or_null(field) as MultiMeshInstance3D
		var cover := isl.silhouette.get_node_or_null(field + "Cover") as MultiMeshInstance3D
		var valid := close != null and cover != null
		if valid:
			var mat := cover.material_override as ShaderMaterial
			var fine_mat := close.material_override as ShaderMaterial
			var base: Color = mat.get_shader_parameter("base_color")
			valid = cover.is_visible_in_tree() and cover.visibility_range_end == 0.0 and not close.is_visible_in_tree()
			valid = valid and mat.get_shader_parameter("broad_strokes") and mat.get_shader_parameter("layered_field")
			valid = valid and fine_mat.get_shader_parameter("layered_field") and not fine_mat.get_shader_parameter("broad_strokes")
			valid = valid and close.multimesh.instance_count == cover.multimesh.instance_count and cover.multimesh.instance_count > 500
			valid = valid and cover.multimesh.mesh.surface_get_array_len(0) < close.multimesh.mesh.surface_get_array_len(0)
			valid = valid and (base.r > base.g if field == "IslandWheatField" else base.g > base.r)
		_check("%s远景保留%s，近景叠加同位置的细叶" % [isl.name, "金色麦田" if field == "IslandWheatField" else "草簇"], valid)

func _check_grove_lod(arch: ArchipelagoScript, isl: Dictionary) -> void:
	var far: Node3D = isl.distant_grove
	var detail: Node3D = isl.detail
	var matched := far.is_visible_in_tree() and not detail.is_visible_in_tree()
	var trees := 0
	var near_faces := 0
	var far_faces := 0
	for batch: MultiMeshInstance3D in far.get_children():
		var close := detail.get_node_or_null(NodePath(batch.name)) as MultiMeshInstance3D
		if not close or not batch.is_visible_in_tree() or batch.visibility_range_end != 0.0:
			matched = false
			continue
		var count := batch.multimesh.instance_count
		matched = matched and count == close.multimesh.instance_count and batch.material_override == close.material_override
		matched = matched and batch.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if str(batch.name).ends_with("Branches"):
			trees += count
		near_faces += close.multimesh.mesh.surface_get_array_len(0) * count / 3
		far_faces += batch.multimesh.mesh.surface_get_array_len(0) * count / 3
	_check("%s出生点远眺时保留两种树的枝叶与季节材质" % isl.name,
		matched and far.get_child_count() == 4 and trees > 0 and far_faces > 0 and far_faces * 10 < near_faces,
		"trees=%d triangles=%d/%d" % [trees, far_faces, near_faces])

	var groups := ["IslandFloweringBushes"]
	if isl.id == &"hotspring":
		groups.append_array(["IslandBambooGroves", "PoolsideBamboo"])
	var continuous := true
	for group in groups:
		var close := isl.silhouette.get_node_or_null(group) as MultiMeshInstance3D
		var proxy := isl.silhouette.get_node_or_null(group + "Far") as MultiMeshInstance3D
		if not close or not proxy:
			continuous = false
			continue
		continuous = continuous and proxy.visibility_range_begin == close.visibility_range_end and proxy.visibility_range_begin > 0.0
		continuous = continuous and proxy.custom_aabb == close.custom_aabb and proxy.visibility_range_end == 0.0
		continuous = continuous and proxy.multimesh.instance_count == close.multimesh.instance_count and proxy.multimesh.mesh.get_aabb().size.y > 0.65
	_check("%s林下植被的远近批次共用切换距离和范围" % isl.name, continuous)

	# Visit the hysteresis band from both directions without advancing a frame.
	var swap_ok := true
	var center: Vector3 = isl.center
	for sample in [[165.0, false], [154.0, true], [165.0, true], [176.0, false]]:
		arch.update_world(ArchipelagoScript.LOD_CHECK_INTERVAL, center - center.normalized() * float(sample[0]), 12.0)
		swap_ok = swap_ok and detail.is_visible_in_tree() == sample[1] and far.is_visible_in_tree() != sample[1]
	_check("%s靠近和飞离时始终只显示一层树林" % isl.name, swap_ok)

func _run() -> void:
	# 1. Verify Sky-inspired staged loading builds smoothly across frames
	world = preload("res://scenes/main.tscn").instantiate()
	world.entering_from_post_office = true
	world.staged_loading = true
	root.add_child(world)
	current_scene = world
	var progress_steps: Array[float] = []
	await world.build_staged(func(r: float): progress_steps.append(r))
	await world.walk_from_post_office()
	await world.finish_arrival()
	_check("光遇式分帧建图多步推进无卡死",
		progress_steps.size() >= 8 and progress_steps[-1] >= 0.99 and world._world_built and not world._player.controls_locked,
		"steps=%d last=%.2f" % [progress_steps.size(), progress_steps[-1] if not progress_steps.is_empty() else 0.0])

	# Wait for async outer archipelago streaming to finish
	for _i in 60:
		if world._island.archipelago and world._island.archipelago.is_streaming_done():
			break
		await process_frame
	world._island.ensure_archipelago_ready()

	var arch: ArchipelagoScript = world._island.archipelago
	var outer := arch.get_outer_islands()
	_check("4 座远方主题浮岛全部流式挂载就位", outer.size() == 4, "count=%d" % outer.size())

	# Check world span > 340m east-west & > 300m north-south
	var min_x := 9999.0; var max_x := -9999.0; var min_z := 9999.0; var max_z := -9999.0
	for isl in outer:
		var c: Vector3 = isl["center"]
		min_x = minf(min_x, c.x); max_x = maxf(max_x, c.x)
		min_z = minf(min_z, c.z); max_z = maxf(max_z, c.z)
	_check("群岛开放世界跨度大幅扩张（>340m × 300m）",
		(max_x - min_x) > 340.0 and (max_z - min_z) > 300.0,
		"span=%.0fm x %.0fm" % [max_x - min_x, max_z - min_z])

	# Check distance LOD culls distant outer island details while keeping silhouettes
	await _frames(20)
	var detail_near_home := arch.get_active_detail_count()
	_check("远距 LOD 自动裁剪远方岛细节保帧率", detail_near_home < outer.size(), "active_details_at_home=%d/%d" % [detail_near_home, outer.size()])

	for isl in outer:
		_check_meadow(isl)
		_check_grove_lod(arch, isl)
	arch.update_world(ArchipelagoScript.LOD_CHECK_INTERVAL, world._player.global_position, 12.0)

	# Check clean open sky (no intrusive wind-ring clutter)
	_check("云海天际保持干净视野（无多余风环干扰）", arch.get_node_or_null("SkyCurrents") == null)

	# Check all 7 docks registered
	var docks := arch.get_docks()
	_check("全群岛 7 座浮岛泊船码头全部注册", docks.size() == 7, "docks=%d" % docks.size())

	# Check Seasons registered outer island materials too
	var mat_count: int = world._seasons.get_tracked_material_count()
	_check("远方主题浮岛自动接入四季材质系统", mat_count > 10, "tracked_mats=%d" % mat_count)

	# 2. Board Cloud Airship at Windbell Meadow outer pier (verify both mid-outer & tip trigger boarding, never blocked by dock letter)
	var player: PlayerPostman = world._player
	var ctrl: AirshipControllerScript = world._airship_ctrl
	var meadow_dock := arch.get_dock_by_id(&"meadow")
	player.global_position = meadow_dock["pier_pos"] + Vector3(1.15, 0.0, 0.0) # mid-outer pier where player naturally stops
	player.velocity = Vector3.ZERO
	await _frames(6)
	_check("西码头外半段即可直接触发「登上白云号」（不被码头信件遮挡）",
		world._active_spot == null and world._active_airship_action.get("action") == &"board" and world._door_hint.visible,
		"prompt=%s" % world._door_hint.text)
	player.global_position = meadow_dock["pier_pos"]
	player.velocity = Vector3.ZERO
	await _frames(6)
	_check("西码头尽头触发「登上白云号」提示（不与船匠留言冲突）",
		world._active_spot == null and world._active_airship_action.get("action") == &"board" and world._door_hint.visible,
		"prompt=%s" % world._door_hint.text)

	await _tap(KEY_E)
	await _frames(6)
	var ship_node: Node3D = world._island.airship_node
	var rider_local: Vector3 = ship_node.to_local(player.global_position)
	_check("按 E 顺利登艇起飞并切入飞艇镜头与顶部罗盘",
		ctrl.is_controlling_airship() and world._camera._flight_mode and world._compass.visible)
	var prop_l := ship_node.get_node_or_null("HeroAirshipModel/TwinPropellers/PropellerLeft") as Node3D
	var prop_r := ship_node.get_node_or_null("HeroAirshipModel/TwinPropellers/PropellerRight") as Node3D
	var prop_l_rot0 := prop_l.rotation.z if prop_l else 0.0
	var deck_light := ship_node.get_node_or_null("HeroAirshipModel/WarmLanterns/GondolaDeckLight") as OmniLight3D
	_check("白云号分体 4K 气囊与吊舱装配完整且主角稳立尾舵甲板",
		ship_node.get_node_or_null("HeroAirshipModel/BalloonEnvelope") != null
		and ship_node.get_node_or_null("HeroAirshipModel/WoodenGondola") != null
		and ship_node.get_node_or_null("HeroAirshipModel/SternHelmDeck/HelmWheel") != null
		and ship_node.get_node_or_null("HeroAirshipModel/WarmLanterns/LanternGlow0") != null
		and deck_light != null and not deck_light.shadow_enabled and not deck_light.visible
		and ship_node.get_node_or_null("HeroAirshipModel/PostalFlag/PostalPennant") != null
		and prop_l != null and prop_r != null
		and rider_local.distance_to(AirshipControllerScript.RIDER_DECK_OFFSET) < 0.05
		and not player._shadow_mesh.visible,
		"rider_local=%s shadow=%s" % [rider_local, player._shadow_mesh.visible])

	# Fly forward & climb briefly
	var start_air := ctrl.get_airship_position()
	var ev_w := InputEventKey.new(); ev_w.keycode = KEY_W; ev_w.physical_keycode = KEY_W; ev_w.pressed = true
	var ev_sp := InputEventKey.new(); ev_sp.keycode = KEY_SPACE; ev_sp.physical_keycode = KEY_SPACE; ev_sp.pressed = true
	Input.parse_input_event(ev_w)
	Input.parse_input_event(ev_sp)
	await _frames(45)
	ev_w.pressed = false; ev_sp.pressed = false
	Input.parse_input_event(ev_w)
	Input.parse_input_event(ev_sp)
	var after_air := ctrl.get_airship_position()
	var prop_spun := prop_l != null and absf(angle_difference(prop_l_rot0, prop_l.rotation.z)) > 0.2
	_check("飞艇响应 W 巡航前进与空格爬升，且螺旋桨实时旋转",
		start_air.distance_to(after_air) > 3.0 and after_air.y > start_air.y + 1.2 and prop_spun,
		"dist=%.2fm dy=%.2fm prop_spun=%s" % [start_air.distance_to(after_air), after_air.y - start_air.y, prop_spun])

	# 3. Verify calm, scenic Miyazaki cruise speed (not overly twitchy/fast)
	var ev_w2 := InputEventKey.new(); ev_w2.keycode = KEY_W; ev_w2.physical_keycode = KEY_W; ev_w2.pressed = true
	Input.parse_input_event(ev_w2)
	await _frames(110)
	ev_w2.pressed = false
	Input.parse_input_event(ev_w2)
	_check("白云号自由巡航平滑加速至从容航速（不过快）",
		ctrl.speed >= 11.0 and ctrl.speed <= 15.5,
		"spd=%.1f" % ctrl.speed)

	# 4. Approach Lighthouse Island dock -> auto-dock guidance + natural multi-phase landing
	var lh_dock := arch.get_dock_by_id(&"lighthouse")
	world._island.airship_node.global_position = lh_dock["moored_pos"] + Vector3(8.0, 5.0, -6.0)
	await _frames(20)
	_check("飞近晴汐灯塔岛触发远方细节 LOD 与泊船引导",
		not ctrl.nearby_dock.is_empty() and ctrl.nearby_dock["id"] == &"lighthouse" and world._door_hint.visible,
		"prompt=%s" % world._door_hint.text)

	await _tap(KEY_E)
	var dock_frames := 0
	var dock_peak_spd := 0.0
	var dock_max_yaw_step := 0.0
	var tail_speeds: Array[float] = []
	var prev_dock_pos := ctrl.get_airship_position()
	var prev_dock_yaw := ship_node.rotation.y
	for _t in 460:
		if not ctrl.is_flying():
			break
		await physics_frame
		dock_frames += 1
		var cur_p := ctrl.get_airship_position()
		var inst_spd := cur_p.distance_to(prev_dock_pos) * 60.0
		dock_peak_spd = maxf(dock_peak_spd, inst_spd)
		dock_max_yaw_step = maxf(dock_max_yaw_step, absf(rad_to_deg(angle_difference(prev_dock_yaw, ship_node.rotation.y))))
		tail_speeds.append(inst_spd)
		prev_dock_pos = cur_p
		prev_dock_yaw = ship_node.rotation.y
	var dock_sec := float(dock_frames) / 60.0
	var tail_count := mini(36, tail_speeds.size())
	var tail_avg := 0.0
	for k in range(tail_speeds.size() - tail_count, tail_speeds.size()):
		tail_avg += tail_speeds[k]
	tail_avg = tail_avg / float(maxi(1, tail_count))
	_check("按 E 多阶段从容自动泊船并安全下艇登上晴汐灯塔岛",
		not ctrl.is_flying()
		and ctrl.current_dock_id == &"lighthouse"
		and world._location_id == &"lighthouse"
		and not player.controls_locked
		and dock_sec >= 2.4
		and dock_peak_spd <= 10.5
		and tail_avg <= 1.8
		and dock_max_yaw_step <= 2.5,
		"dock=%s dur=%.2fs peak=%.1fm/s tail=%.2fm/s max_yaw=%.2f°" % [ctrl.current_dock_id, dock_sec, dock_peak_spd, tail_avg, dock_max_yaw_step])

	# 5. Read Lighthouse Island letter & collect commemorative stamp
	var lh_spot: InteractableSpot = null
	for n in get_nodes_in_group("archipelago_interactables"):
		if n.story_id == "lighthouse":
			lh_spot = n
			break
	_check("远方岛信件点独立分组（不影响既有 5 处基础信件测试）", lh_spot != null and get_nodes_in_group("interactables").size() == 5)
	if lh_spot:
		player.global_position = lh_spot.global_position + Vector3(0.0, 0.2, 0.8)
		player.velocity = Vector3.ZERO
		await _frames(6)
		await _tap(KEY_E)
		await _frames(8)
		_check("远方岛可正常读信并收录群岛纪念邮票",
			world._letter_panel.visible and "lighthouse" in world._collected_stamps,
			"stamps=%s" % str(world._collected_stamps))
		await _tap(KEY_ESCAPE)
		await _frames(4)

	# 6. Toggle compass on foot with M
	var before_m: bool = world._compass_toggled
	await _tap(KEY_M)
	_check("步行时按 M 可开关顶部群岛航图罗盘", world._compass_toggled != before_m)

	# 7. Verify all 4 outer islands built Windbell-Meadow-grade handcrafted woodwork, bridges, stairways & winding trails
	var craft_names := {
		"lighthouse": "LighthouseCoastalCraft",
		"terraces": "TerracesTimberCraft",
		"hotspring": "HotspringOnsenCraft",
		"observatory": "ObservatoryMarbleCraft",
	}
	var craft_ok := true
	var craft_summary := []
	for isl in world._island.archipelago.get_outer_islands():
		var k: String = isl["key"]
		var sil: Node3D = isl["silhouette"]
		var has_craft := sil.get_node_or_null(craft_names[k]) != null
		var chain: Array = ArchipelagoData.ISLAND_PATHS[k][0]
		var mid_pt: Vector2 = chain[chain.size() / 2]
		var pw := ArchipelagoData.outer_path_weight(isl["spec"], mid_pt.x, mid_pt.y)
		if not has_craft or pw < 0.75:
			craft_ok = false
		craft_summary.append("%s(craft=%s,path=%.2f)" % [k, has_craft, pw])
	_check("4 座外岛手工木作/桥阶/围栏与蜿蜒主路全部落位", craft_ok, " ".join(craft_summary))

	# 8. Verify every outer-island hero building sits on a flat terrace pad with zero corner hovering
	var hero_pads := {
		"lighthouse": [Vector2(-8.0, 7.0), Vector2(1.4, 11.2)],
		"terraces": [Vector2(-9.5, -10.5)],
		"hotspring": [Vector2(-8.0, 11.5)],
		"observatory": [Vector2(0.0, 0.0)],
	}
	var pads_ok := true
	var pad_report := []
	for isl in world._island.archipelago.get_outer_islands():
		var k: String = isl["key"]
		for hp: Vector2 in hero_pads[k]:
			var min_y := 999.0
			var max_y := -999.0
			for dx in [-2.6, 0.0, 2.6]:
				for dz in [-2.2, 0.0, 2.2]:
					var gy := ArchipelagoData.outer_surface_y(isl["spec"], hp.x + dx, hp.y + dz)
					min_y = minf(min_y, gy)
					max_y = maxf(max_y, gy)
			var span := max_y - min_y
			if span > 0.25:
				pads_ok = false
			pad_report.append("%s(%.2fm)" % [k, span])
	_check("4 座外岛全部主体建筑台基平整无悬空", pads_ok, " ".join(pad_report))

	# 9. Verify every scenic walking trail across all 4 outer islands stays comfortably walkable (<= 30 deg normal)
	var slope_ok := true
	var slope_detail: Array[String] = []
	for spec in ArchipelagoData.OUTER_ISLANDS:
		var key: String = spec["key"]
		var dock_xz := Vector2((spec["dock_local"] as Vector3).x, (spec["dock_local"] as Vector3).z)
		var worst_deg := 0.0
		for chain in ArchipelagoData.ISLAND_PATHS.get(key, []):
			for si in range(chain.size() - 1):
				var a: Vector2 = chain[si]
				var b: Vector2 = chain[si + 1]
				var steps := maxi(4, ceili(a.distance_to(b) / 0.45))
				for k in range(steps + 1):
					var p := a.lerp(b, float(k) / float(steps))
					if p.distance_to(dock_xz) <= 3.2:
						continue
					var eps := 0.25
					var gx := (ArchipelagoData.outer_surface_y(spec, p.x + eps, p.y) - ArchipelagoData.outer_surface_y(spec, p.x - eps, p.y)) / (2.0 * eps)
					var gz := (ArchipelagoData.outer_surface_y(spec, p.x, p.y + eps) - ArchipelagoData.outer_surface_y(spec, p.x, p.y - eps)) / (2.0 * eps)
					worst_deg = maxf(worst_deg, rad_to_deg(atan(sqrt(gx * gx + gz * gz))))
		if worst_deg > 30.0:
			slope_ok = false
		slope_detail.append("%s(max=%.1f°)" % [key, worst_deg])
	_check("4 座外岛全部主路与支路坡度平缓可步行（法线坡角 ≤ 30°）", slope_ok, " ".join(slope_detail))

	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(checks))
	print(checks.size(), " archipelago flight checks, ", failures, " failures")
	quit(1 if failures else 0)

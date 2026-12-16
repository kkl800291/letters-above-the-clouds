extends Node3D
class_name Archipelago

## Manages the 680m+ expanded Cloud Mail Archipelago:
##   1. Streams the 4 outer theme islands + framing outcrops across frames (zero stutter on startup).
##   2. Applies distance-based DetailRoot LOD culling for crisp 60fps performance across vast open sky.
##   3. Registers all 7 island airship docks (home trio + 4 outer theme islands) for seamless mooring.
##   4. Animates iconic landmarks (lighthouse beams, waterwheel, observatory astrolabe) and syncs night glow.

const WindRoute := preload("res://scripts/scenery/windmill_island/route.gd")
const ForestRoute := preload("res://scripts/scenery/emerald_forest/route.gd")
const ArchipelagoData := preload("res://scripts/world/archipelago_data.gd")
const OuterIslandBuilder := preload("res://scripts/world/outer_island_builder.gd")
const WorldPreloader := preload("res://scripts/systems/world_preloader.gd")
const NightLightsScript := preload("res://scripts/world/night_lights.gd")
const SkyDetails := preload("res://scripts/scenery/sky_details.gd")

signal island_streamed(island_node: Node3D)

const LOD_HIDE_DIST := 175.0
const LOD_SHOW_DIST := 155.0
const LOD_CHECK_INTERVAL := 0.25

var _island_builder: Node3D
var _shared_mats: Dictionary = {}
var _water_shader: Shader
var _outer_islands: Array[Dictionary] = []
var _docks: Array[Dictionary] = []
var _outcrops: Node3D
var _streaming_done := false
var _streaming_started := false
var _lod_timer := 0.0
var _time := 0.0
var _compass_markers_cache: Array[Dictionary] = []

func setup(island_builder: Node3D, water_shader: Shader) -> void:
	name = "Archipelago"
	_island_builder = island_builder
	_water_shader = water_shader
	var turf := ShaderMaterial.new()
	turf.shader = preload("res://shaders/outer_meadow.gdshader")
	_shared_mats = {
		"turf": turf,
		"stone": island_builder._paint(0.0, 1.0),
		"canopy": island_builder._paint(0.68, 0.48),
	}
	_register_home_docks()

func _register_home_docks() -> void:
	# 1. Windbell Meadow main West Dock (original airship home mooring)
	var meadow_dock := _island_builder.get_node_or_null("AirshipDock") as Node3D
	var dock_y: float = meadow_dock.position.y if meadow_dock else 0.72
	_docks.append({
		"id": &"meadow",
		"name": "风铃原野",
		"pier_pos": Vector3(-15.75, dock_y + 0.1, 0.2),
		"moored_pos": Vector3(-21.2, dock_y + 3.45, 0.05),
		"moored_yaw": deg_to_rad(12.0),
		"disembark_pos": Vector3(-14.85, dock_y + 0.22, 0.2),
		"outward": Vector3(-1.0, 0.0, 0.0),
		"approach_dir": Vector3(1.0, 0.0, 0.0),
	})
	# 2. Farwind Windmill Island west sky-mooring point
	var wm_center := Vector3(WindRoute.CENTER.x, WindRoute.BASE, WindRoute.CENTER.y)
	_docks.append({
		"id": &"windmill",
		"name": "远风风车岛",
		"pier_pos": wm_center + Vector3(-8.8, 0.35, 3.8),
		"moored_pos": wm_center + Vector3(-15.8, 3.80, 6.6),
		"moored_yaw": deg_to_rad(-24.0),
		"disembark_pos": wm_center + Vector3(-7.4, 0.55, 3.6),
		"outward": Vector3(-0.85, 0.0, 0.52).normalized(),
		"approach_dir": Vector3(0.85, 0.0, -0.52).normalized(),
	})
	# 3. Emerald Forest east jetty
	var ef_center := Vector3(ForestRoute.CENTER.x, ForestRoute.BASE, ForestRoute.CENTER.y)
	var jetty_root := Vector3(ForestRoute.JETTY_ROOT.x, 0.65, ForestRoute.JETTY_ROOT.y)
	_docks.append({
		"id": &"forest",
		"name": "翡翠森林",
		"pier_pos": ef_center + jetty_root + Vector3(3.0, 0.1, 0.0),
		"moored_pos": ef_center + jetty_root + Vector3(10.2, 3.45, 0.0),
		"moored_yaw": deg_to_rad(180.0),
		"disembark_pos": ef_center + jetty_root + Vector3(2.4, 0.25, 0.0),
		"outward": Vector3(1.0, 0.0, 0.0),
		"approach_dir": Vector3(-1.0, 0.0, 0.0),
	})

func begin_background_streaming() -> void:
	if _streaming_done or _streaming_started:
		return
	_streaming_started = true
	call_deferred("stream_async")

func _drain_world_preloader() -> void:
	for path in WorldPreloader.OUTER_ASSETS:
		if not WorldPreloader._requested.has(path):
			continue
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS or st == ResourceLoader.THREAD_LOAD_LOADED:
			var _res := ResourceLoader.load_threaded_get(path)
	WorldPreloader.release_cache()

func build_all_sync() -> void:
	if _streaming_done:
		return
	_streaming_started = true
	if not _outcrops:
		_outcrops = OuterIslandBuilder.build_outcrops(self, _shared_mats, _water_shader)
		island_streamed.emit(_outcrops)
	for spec in ArchipelagoData.OUTER_ISLANDS:
		_spawn_outer_if_missing(spec)
	_streaming_done = true
	_drain_world_preloader()

func stream_async() -> void:
	if _streaming_done:
		return
	_streaming_started = true
	var tree := get_tree()
	if not tree:
		build_all_sync()
		return
	# Let the player settle smoothly out of the Post Office doorway before starting outer-island slices.
	for _lead in range(10):
		if not is_inside_tree() or _streaming_done:
			return
		await tree.process_frame
	if not _outcrops:
		_outcrops = OuterIslandBuilder.build_outcrops(self, _shared_mats, _water_shader)
		island_streamed.emit(_outcrops)
		await tree.process_frame

	for spec in ArchipelagoData.OUTER_ISLANDS:
		if not is_inside_tree() or _streaming_done:
			return
		await _spawn_outer_staged_if_missing(spec, tree)
		for _gap in range(6):
			if not is_inside_tree() or _streaming_done:
				return
			await tree.process_frame
	_streaming_done = true
	_drain_world_preloader()

func _spawn_outer_if_missing(spec: Dictionary) -> void:
	var id: StringName = spec["id"]
	for existing in _outer_islands:
		if existing["id"] == id:
			return
	var info := OuterIslandBuilder.build_outer_island(self, spec, _shared_mats, _water_shader)
	_finalize_outer_island(info, spec)

func _spawn_outer_staged_if_missing(spec: Dictionary, tree: SceneTree) -> void:
	var id: StringName = spec["id"]
	for existing in _outer_islands:
		if existing["id"] == id:
			return
	var info: Dictionary = await OuterIslandBuilder.build_outer_island_staged(self, spec, _shared_mats, _water_shader, tree)
	if info.is_empty() or not is_inside_tree():
		return
	# Guard against sync build_all_sync() completing while we yielded across frames.
	for existing in _outer_islands:
		if existing["id"] == id:
			var dup_root := info.get("root") as Node
			if is_instance_valid(dup_root):
				dup_root.queue_free()
			return
	_finalize_outer_island(info, spec)

func _finalize_outer_island(info: Dictionary, spec: Dictionary) -> void:
	_upgrade_outer_seagulls(info, spec)
	_outer_islands.append(info)
	_docks.append(info["dock"])
	if _island_builder and _island_builder.has_method("add_view_obstacles"):
		_island_builder.add_view_obstacles(info.get("obstacles", []))
	island_streamed.emit(info["root"])

func _upgrade_outer_seagulls(info: Dictionary, spec: Dictionary) -> void:
	var anim: Dictionary = info["anim"]
	var gulls: Array = anim.get("seagulls", [])
	var theme: String = spec["theme"]
	var rx: float = float(spec["radius_x"])
	var rz: float = float(spec["radius_z"])
	var hill_h: float = float(spec["hill_height"])

	# Also populate hotspring (steam-thermal glides) and observatory (high astrolabe arcs)
	if gulls.is_empty():
		var sil := info["silhouette"] as Node3D
		if sil:
			for i in range(3):
				var holder := SkyDetails.bird(null, 0.58)
				holder.name = "IslandSeagull_%d" % i
				sil.add_child(holder)
				gulls.append({
					"node": holder,
					"radius": rx * (0.52 + float(i) * 0.14),
					"height": hill_h + (6.8 if theme == "hotspring" else 9.2) + float(i) * 2.4,
					"speed": (0.23 if theme == "hotspring" else 0.19) + float(i) * 0.038,
					"phase": float(i) * 2.18 + (0.7 if theme == "observatory" else 0.2),
				})
			anim["seagulls"] = gulls

	for i in range(gulls.size()):
		var g_info: Dictionary = gulls[i]
		var g_node := g_info.get("node") as Node3D
		if not is_instance_valid(g_node):
			continue
		# Ensure beak aligns strictly to local -Z (fixes -90 deg orientation from OuterIslandBuilder)
		if g_node.get_child_count() > 0:
			var child := g_node.get_child(0) as Node3D
			if child:
				child.rotation_degrees.y = SkyDetails.SEAGULL_BEAK_YAW_DEG
				child.position.y = -0.22
		if not g_node.has_meta("bird_flap_mats"):
			SkyDetails.apply_bird_flap_shader(g_node, Color(0.50, 0.72, 0.88))
		g_info["theme"] = theme
		g_info["index"] = i
		g_info["rx"] = rx
		g_info["rz"] = rz
		g_info["base_h"] = float(g_info.get("height", hill_h + 8.0))
		g_info["flap_phase"] = float(g_info.get("phase", 0.0)) * 2.4
		g_info["flap_amp"] = 0.55
		g_info["wing_dihedral"] = 0.08
		g_info["wing_sweep"] = 0.0
		g_info["burst_flapping"] = (i % 2 == 0)
		g_info["burst_timer"] = 1.8 + float(i) * 0.9
		g_info["bank"] = 0.0
		g_info["initialized"] = false
		g_node.visible = bool(info.get("detail_visible", false))

func _set_outer_seagulls_visible(isl: Dictionary, visible_state: bool) -> void:
	var anim: Dictionary = isl["anim"]
	for g_info in anim.get("seagulls", []):
		var g_node := g_info.get("node") as Node3D
		if is_instance_valid(g_node):
			g_node.visible = visible_state

func _eval_outer_gull_pos(g_info: Dictionary, t: float) -> Vector3:
	var theme: String = g_info.get("theme", "lighthouse")
	var idx: int = int(g_info.get("index", 0))
	var phase: float = float(g_info.get("phase", 0.0))
	var spd: float = float(g_info.get("speed", 0.24))
	var rx: float = float(g_info.get("rx", 34.0))
	var rz: float = float(g_info.get("rz", 31.0))
	var base_h: float = float(g_info.get("base_h", 22.0))
	var u := t * spd + phase
	var scale_r := 0.58 + float(idx) * 0.13

	if theme == "lighthouse":
		# Figure-8 weaving around the coastal lighthouse tower & dipping over cliffside updrafts
		var lx := sin(u) * rx * scale_r * 0.92 - 4.5 + cos(u * 0.5 + idx) * 2.6
		var lz := sin(u * 2.0) * rz * scale_r * 0.52 + 4.5 + sin(u * 0.5) * 3.0
		var ly := base_h + cos(u) * 3.1 + sin(u * 2.0 + 0.6) * 1.4
		return Vector3(lx, ly, lz)
	elif theme == "terraces":
		# Swooping golden ribbon skimming across stepped wheat terraces & waterwheel ravine
		var tx := cos(u) * rx * scale_r * 0.95 + sin(u * 2.0) * 4.2
		var tz := sin(u) * rz * scale_r * 0.68 - cos(u * 2.0) * 5.4
		var ty := base_h - 1.4 + sin(u * 2.0 - 0.5) * 3.4 + cos(u) * 1.6
		return Vector3(tx, ty, tz)
	elif theme == "hotspring":
		# Buoyant thermal figure-8 & spiral rising through onsen steam plumes, diving across bamboo canyon
		var breathe := 1.0 + 0.24 * sin(u * 1.5 + idx)
		var hx := sin(u) * rx * scale_r * 0.78 * breathe - 2.0
		var hz := sin(u * 2.0 + 0.4) * rz * scale_r * 0.54 + cos(u) * 4.0 + 2.0
		var hy := base_h - 0.8 + sin(u * 1.5) * 3.6 + cos(u * 2.0) * 1.3
		return Vector3(hx, hy, hz)
	else:
		# Observatory: serene wide-wing figure-8 & sweeping arcs around the spinning brass astrolabe
		var ox := cos(u) * rx * scale_r * 0.90 + sin(u * 2.0) * 3.2
		var oz := sin(u) * rz * scale_r * 0.74 + cos(u * 2.0) * 4.5
		var oy := base_h + 1.2 + sin(u + 0.9) * 2.6 + cos(u * 2.0) * 1.1
		return Vector3(ox, oy, oz)

func _update_outer_seagulls(delta: float, isl: Dictionary) -> void:
	var dt := clampf(delta, 0.0001, 0.05)
	var anim: Dictionary = isl["anim"]
	var h_eps := 0.06
	for g_info in anim.get("seagulls", []):
		var g_node := g_info.get("node") as Node3D
		if not is_instance_valid(g_node):
			continue
		var p := _eval_outer_gull_pos(g_info, _time)
		var p1 := _eval_outer_gull_pos(g_info, _time + h_eps)
		var p2 := _eval_outer_gull_pos(g_info, _time + h_eps * 2.0)
		var vel := (p1 - p) / h_eps
		var acc := (p2 - 2.0 * p1 + p) / (h_eps * h_eps)

		var spd := vel.length()
		var fwd := vel / spd if spd > 0.001 else Vector3.FORWARD
		fwd.y = clampf(fwd.y, -0.76, 0.76)
		fwd = fwd.normalized()

		var right := fwd.cross(Vector3.UP)
		if right.length_squared() < 1e-5:
			right = Vector3.RIGHT
		else:
			right = right.normalized()
		var up := right.cross(fwd).normalized()

		# Real aerodynamic banking into turns based on lateral centripetal acceleration
		var lat_accel := acc.dot(right)
		var target_bank := clampf(lat_accel * 0.24, -0.68, 0.68)
		var bank: float = target_bank if not bool(g_info.get("initialized", false)) else lerpf(float(g_info.get("bank", 0.0)), target_bank, 1.0 - exp(-dt * 4.8))
		g_info["bank"] = bank
		g_info["initialized"] = true

		var cb := cos(bank)
		var sb := sin(bank)
		var rolled_up := (up * cb + right * sb).normalized()
		var rolled_right := (right * cb - up * sb).normalized()
		g_node.position = p
		g_node.basis = Basis(rolled_right, rolled_up, -fwd).orthonormalized()

		# Alternating flap bursts & gliding phases coupled to climb/dive slope
		var climbing := vel.y > 0.42
		var diving := vel.y < -0.48
		var burst_timer := float(g_info.get("burst_timer", 2.0)) - dt
		var flapping := bool(g_info.get("burst_flapping", false))
		if climbing:
			flapping = true
			burst_timer = maxf(burst_timer, 0.45)
		elif burst_timer <= 0.0:
			flapping = not flapping
			if diving:
				flapping = false
			var idx_seed := float(int(g_info.get("index", 0))) * 0.37
			burst_timer = (1.6 + idx_seed) if flapping else (3.1 + idx_seed * 1.4)
		g_info["burst_flapping"] = flapping
		g_info["burst_timer"] = burst_timer

		var freq := (12.2 if climbing else 10.6) if flapping else 2.0
		var flap_phase := float(g_info.get("flap_phase", 0.0)) + dt * freq
		var target_amp := (0.88 if climbing else 0.68) if flapping else 0.05
		var flap_amp := lerpf(float(g_info.get("flap_amp", 0.5)), target_amp, 1.0 - exp(-dt * (6.8 if flapping else 3.2)))
		var theme_v: String = g_info.get("theme", "lighthouse")
		var thermal_v := 0.30 if theme_v == "hotspring" else (0.24 if theme_v == "observatory" else 0.16)
		var target_dihedral := 0.04 if flapping else (-0.18 if diving else thermal_v)
		var target_sweep := 0.0 if flapping else (0.38 if diving else 0.0)
		var wing_dihedral := lerpf(float(g_info.get("wing_dihedral", 0.0)), target_dihedral, 1.0 - exp(-dt * 3.4))
		var wing_sweep := lerpf(float(g_info.get("wing_sweep", 0.0)), target_sweep, 1.0 - exp(-dt * 3.4))
		var body_bob := -sin(flap_phase) * flap_amp * 0.032

		g_info["flap_phase"] = flap_phase
		g_info["flap_amp"] = flap_amp
		g_info["wing_dihedral"] = wing_dihedral
		g_info["wing_sweep"] = wing_sweep
		SkyDetails.set_bird_wing_state(g_node, flap_phase, flap_amp, wing_dihedral, body_bob, wing_sweep, 0.0)

func _exit_tree() -> void:
	_drain_world_preloader()
	_compass_markers_cache.clear()

func is_streaming_done() -> bool:
	return _streaming_done

func get_docks() -> Array[Dictionary]:
	return _docks

func get_dock_by_id(id: StringName) -> Dictionary:
	for d in _docks:
		if d["id"] == id:
			return d
	return _docks[0] if not _docks.is_empty() else {}

func get_outer_islands() -> Array[Dictionary]:
	return _outer_islands

func get_all_compass_markers() -> Array[Dictionary]:
	if not _compass_markers_cache.is_empty():
		return _compass_markers_cache
	_compass_markers_cache = [
		{"id": &"meadow", "name": "风铃原野", "pos": Vector3(4.0, 4.0, -2.0), "color": Color("e05844")},
		{"id": &"windmill", "name": "远风风车岛", "pos": Vector3(WindRoute.CENTER.x, WindRoute.BASE + 5.0, WindRoute.CENTER.y), "color": Color("f0d47c")},
		{"id": &"forest", "name": "翡翠森林", "pos": Vector3(ForestRoute.CENTER.x, ForestRoute.BASE + 4.0, ForestRoute.CENTER.y), "color": Color("5ec776")},
	]
	for spec in ArchipelagoData.OUTER_ISLANDS:
		var key: String = spec["key"]
		_compass_markers_cache.append({
			"id": spec["id"],
			"name": OuterIslandBuilder.ArchipelagoCopy.ISLANDS[key]["place"],
			"pos": spec["center"] + Vector3.UP * float(spec["hill_height"]) * 0.6,
			"color": spec["color"],
		})
	return _compass_markers_cache

func get_location_id(world_pos: Vector3) -> StringName:
	for spec in ArchipelagoData.OUTER_ISLANDS:
		if ArchipelagoData.outer_contains(spec, world_pos):
			return spec["id"]
	return &""

func get_surface_height_if_outer(world_pos: Vector3) -> float:
	for spec in ArchipelagoData.OUTER_ISLANDS:
		if ArchipelagoData.outer_contains(spec, world_pos):
			var c: Vector3 = spec["center"]
			return c.y + ArchipelagoData.outer_surface_y(spec, world_pos.x - c.x, world_pos.z - c.z)
	return -9999.0

func get_active_detail_count() -> int:
	var n := 0
	for isl in _outer_islands:
		if isl["detail_visible"]:
			n += 1
	return n

func update_world(delta: float, focus_pos: Vector3, hour: float, rain_weight: float = 0.0) -> void:
	_time += delta
	# Animate signature landmarks smoothly across the horizon
	var night_factor := clampf(1.0 - smoothstep(4.8, 7.0, hour) + smoothstep(17.2, 19.6, hour), 0.0, 1.0)
	var lamp_drive := clampf(maxf(night_factor, rain_weight * 0.45), 0.0, 1.0)
	var lamp_e := smoothstep(0.0, 0.85, lamp_drive)
	var win_e := smoothstep(0.04, 0.88, lamp_drive) * 1.15
	var dusk_w := clampf(smoothstep(15.5, 18.2, hour) * (1.0 - smoothstep(18.5, 20.6, hour)), 0.0, 1.0)
	var steam_tint := Color(0.96, 0.98, 1.0).lerp(Color(1.0, 0.90, 0.80), dusk_w * 0.65).lerp(Color(0.84, 0.90, 1.0), night_factor * 0.55)
	for isl in _outer_islands:
		var anim: Dictionary = isl["anim"]
		if anim["beacon_beam"]:
			(anim["beacon_beam"] as Node3D).rotation.y += delta * 0.58
		if anim["waterwheel"]:
			(anim["waterwheel"] as Node3D).rotation.x += delta * 0.72
		if anim["astrolabe_outer"]:
			(anim["astrolabe_outer"] as Node3D).rotation.y += delta * 0.24
		if anim["astrolabe_inner"]:
			(anim["astrolabe_inner"] as Node3D).rotation.y -= delta * 0.46
			(anim["astrolabe_inner"] as Node3D).rotation.z = sin(_time * 0.55) * 0.34
		var lamp_dirty := absf(lamp_drive - float(isl.get("_last_lamp_drive", -1.0))) >= 0.002
		if lamp_dirty:
			isl["_last_lamp_drive"] = lamp_drive
			for mat in anim["night_glow_mats"]:
				var sm := mat as StandardMaterial3D
				if sm and sm.blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
					sm.albedo_color.a = lerpf(0.03, 0.32, lamp_drive)
			if anim.has("night_buildings"):
				NightLightsScript.apply_building_mats(anim["night_buildings"], lamp_e, win_e)
		if anim.has("night_fixtures"):
			# Outer OmniLight3D nodes live under DetailRoot/OuterOmniLights so they are strictly culled
			# from the rendering tree when detail_visible == false, while distant halo glows stay visible.
			NightLightsScript.apply_fixture_list(anim["night_fixtures"], lamp_drive, true)
		if not bool(isl["detail_visible"]):
			continue
		var steam_mats: Array = anim.get("hotspring_steam_mats", [])
		if not steam_mats.is_empty():
			for smat in steam_mats:
				var shm := smat as ShaderMaterial
				if shm:
					shm.set_shader_parameter("steam_tint", steam_tint)
					shm.set_shader_parameter("night_warmth", lamp_e * 0.85)
		for critter in anim.get("ambient_critters", []):
			var c_node := critter.get("node") as Node3D
			if not is_instance_valid(c_node):
				continue
			var c_ph: float = float(critter.get("phase", 0.0))
			var c_kind: String = str(critter.get("kind", "monkey"))
			var c_base: Vector3 = critter.get("base_pos", c_node.position)
			var c_yaw: float = float(critter.get("base_yaw", c_node.rotation.y))
			if c_kind == "monkey":
				# Relaxed onsen macaque breathing, cozy sway & subtle sleepy nod in the warm steam
				c_node.position = c_base + Vector3(0.0, sin(_time * 1.45 + c_ph) * 0.012, 0.0)
				c_node.rotation.x = sin(_time * 0.9 + c_ph) * 0.045
				c_node.rotation.y = c_yaw + sin(_time * 0.55 + c_ph * 1.7) * 0.16
			else:
				# Meadow rabbit pause -> nose sniff -> cute gentle hop cycle
				var cyc := fposmod(_time * 0.42 + c_ph, 1.0)
				var hop := sin(((cyc - 0.72) / 0.28) * PI) if cyc > 0.72 else 0.0
				var hop_y := maxf(0.0, hop) * 0.14
				var hop_fwd := sin(cyc * TAU) * 0.22
				c_node.position = c_base + Vector3(sin(c_yaw) * hop_fwd, hop_y, cos(c_yaw) * hop_fwd)
				c_node.rotation.x = -hop * 0.16 + sin(_time * 4.2 + c_ph) * 0.03
				c_node.rotation.y = c_yaw + sin(_time * 0.65 + c_ph) * 0.24
		_update_outer_seagulls(delta, isl)

	# Distance-based LOD streaming: keep iconic SilhouetteRoot across 600m+, cull fine DetailRoot afar
	_lod_timer += delta
	if _lod_timer >= LOD_CHECK_INTERVAL:
		_lod_timer = 0.0
		var cam := get_viewport().get_camera_3d()
		var cam_pos := cam.global_position if cam else focus_pos
		for isl in _outer_islands:
			var dist := minf(focus_pos.distance_to(isl["center"]), cam_pos.distance_to(isl["center"]))
			# Hysteresis keeps both layers stable while circling the swap distance.
			var near := dist <= LOD_HIDE_DIST if isl.detail_visible else dist < LOD_SHOW_DIST
			if near != isl.detail_visible:
				isl.detail.visible = near
				isl.distant_grove.visible = not near
				isl.detail_visible = near
				_set_outer_seagulls_visible(isl, near)
				if near:
					var anim: Dictionary = isl["anim"]
					if anim.has("night_fixtures"):
						NightLightsScript.apply_fixture_list(anim["night_fixtures"], lamp_drive, true, true)
					if anim.has("night_buildings"):
						NightLightsScript.apply_building_mats(anim["night_buildings"], lamp_e, win_e)
					for smat in anim.get("hotspring_steam_mats", []):
						var shm := smat as ShaderMaterial
						if shm:
							shm.set_shader_parameter("steam_tint", steam_tint)
							shm.set_shader_parameter("night_warmth", lamp_e * 0.85)
					_update_outer_seagulls(0.016, isl)

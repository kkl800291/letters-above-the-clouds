extends RefCounted
class_name NightLights

## Unified Miyazaki night illumination across all 7 islands:
##   1. Real warm OmniLight3D point lights (shadow-free, distance-faded, paired with the
##      !LIGHT_IS_DIRECTIONAL branch in all 7 outdoor shaders so there are ZERO cluster mosaics)
##      casting genuine warm light pools onto grass, paths, bridges, cottage walls, docks & postman.
##   2. Feather-soft Gaussian radial glow billboards (shaders/lamp_glow.gdshader, zero hard circle).
##   3. Subtle doorway porch-lamp shader spill (ghibli_toon.gdshader `lamp_energy`).

const Batch := preload("res://scripts/scenery/paint_batch.gd")
const WindRoute := preload("res://scripts/scenery/windmill_island/route.gd")
const ForestRoute := preload("res://scripts/scenery/emerald_forest/route.gd")
const LAMP_GLOW_SHADER := preload("res://shaders/lamp_glow.gdshader")

const POST_WOOD := Color("7a4e32")
const CAP_IRON := Color("3e4852")
const BEACON_WOOD := Color("8d5c3a")

static var _quad_mesh: QuadMesh

static func clear_caches() -> void:
	_quad_mesh = null

var building_mats: Array[ShaderMaterial] = []
var fixtures: Array[Dictionary] = []
var island_counts: Dictionary = {
	"meadow": 0,
	"windmill": 0,
	"forest": 0,
}
var last_night_weight: float = 0.0

static func _shared_quad() -> QuadMesh:
	if not _quad_mesh:
		_quad_mesh = QuadMesh.new()
		_quad_mesh.size = Vector2(1.0, 1.0)
	return _quad_mesh

static func bind_building_glow(
	building_root: Node,
	lamp_world_pos: Vector3,
	lamp_radius: float,
	out_mats: Array[ShaderMaterial]
) -> int:
	if not is_instance_valid(building_root):
		return 0
	var added := 0
	for mesh: MeshInstance3D in building_root.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_parent() is InteractableSpot or not mesh.mesh:
			continue
		for i in range(mesh.mesh.get_surface_count()):
			var mat := mesh.get_active_material(i) as ShaderMaterial
			if mat and mat.shader and mat.shader.resource_path.ends_with("ghibli_toon.gdshader"):
				mat.set_shader_parameter("porch_lamp", lamp_world_pos)
				mat.set_shader_parameter("lamp_radius", lamp_radius)
				if not (mat in out_mats):
					out_mats.append(mat)
					added += 1
	return added

## Adds a real warm point-light lantern: compact glass bulb + feather-soft Gaussian billboard + real OmniLight3D.
static func add_glow_fixture(
	parent: Node3D,
	pos: Vector3,
	core_radius: float,
	halo_radius: float,
	day_col: Color,
	night_col: Color,
	halo_col: Color,
	max_glow: float,
	out_fixtures: Array[Dictionary],
	node_prefix: String = "NightLamp",
	light_range: float = 9.5,
	light_energy: float = 1.65
) -> void:
	# 1. Compact incandescent bulb core
	var core := MeshInstance3D.new()
	core.name = node_prefix + "Core"
	var sm := SphereMesh.new()
	sm.radius = core_radius
	sm.height = core_radius * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	core.mesh = sm
	core.position = pos
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.albedo_color = day_col
	core.material_override = cmat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(core)

	# 2. Ultra-soft Gaussian billboard haze (fades exponentially to 0 well before quad rim — zero circle!)
	var halo := MeshInstance3D.new()
	halo.name = node_prefix + "Glow"
	halo.mesh = _shared_quad()
	halo.position = pos
	halo.scale = Vector3.ONE * (halo_radius * 2.2)
	var hmat := ShaderMaterial.new()
	hmat.shader = LAMP_GLOW_SHADER
	hmat.set_shader_parameter("glow_color", Color(halo_col.r, halo_col.g, halo_col.b))
	hmat.set_shader_parameter("core_color", Color(1.0, 0.96, 0.84))
	hmat.set_shader_parameter("intensity", 0.0)
	halo.material_override = hmat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.visible = false
	parent.add_child(halo)

	# 3. Real physical warm OmniLight3D illuminating surrounding grass, lanes, walls & postman
	var light := OmniLight3D.new()
	light.name = node_prefix + "Omni"
	light.position = pos
	light.light_color = Color(halo_col.r, halo_col.g, halo_col.b).lerp(Color("ffd082"), 0.35)
	light.light_energy = 0.0
	light.omni_range = light_range
	light.omni_attenuation = 1.65
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 42.0
	light.distance_fade_length = 18.0
	light.visible = false
	parent.add_child(light)

	out_fixtures.append({
		"core_mat": cmat,
		"halo_mat": hmat,
		"halo_node": halo,
		"light_node": light,
		"day_col": day_col,
		"night_col": night_col,
		"max_glow": max_glow,
		"max_energy": light_energy,
	})

	# Gentle warm interior window spill light (no visible sphere bulb — softly illuminates window sashes, flower boxes & yard)
static func add_window_spill(
	parent: Node3D,
	pos: Vector3,
	out_fixtures: Array[Dictionary],
	node_prefix: String = "WindowSpill",
	light_range: float = 7.2,
	light_energy: float = 1.25
) -> void:
	var light := OmniLight3D.new()
	light.name = node_prefix + "Omni"
	light.position = pos
	light.light_color = Color("ffc66a")
	light.light_energy = 0.0
	light.omni_range = light_range
	light.omni_attenuation = 1.75
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 42.0
	light.distance_fade_length = 18.0
	light.visible = false
	parent.add_child(light)

	out_fixtures.append({
		"core_mat": null,
		"halo_mat": null,
		"halo_node": null,
		"light_node": light,
		"day_col": Color.WHITE,
		"night_col": Color.WHITE,
		"max_glow": 0.0,
		"max_energy": light_energy,
	})

static func apply_fixture_list(fixture_list: Array[Dictionary], night_w: float, allow_omni: bool = true, force: bool = false) -> void:
	if fixture_list.is_empty():
		return
	var w := clampf(night_w, 0.0, 1.0)
	var head: Dictionary = fixture_list[0]
	if not force and head.has("_last_w") and absf(w - float(head["_last_w"])) < 0.002 and bool(head.get("_last_allow_omni", true)) == allow_omni:
		return
	head["_last_w"] = w
	head["_last_allow_omni"] = allow_omni
	var glow_curve := smoothstep(0.05, 0.92, w)
	for f in fixture_list:
		var cmat: StandardMaterial3D = f["core_mat"]
		var hmat: ShaderMaterial = f["halo_mat"]
		var hnode: MeshInstance3D = f["halo_node"]
		var light: OmniLight3D = f.get("light_node")
		if is_instance_valid(cmat):
			cmat.albedo_color = (f["day_col"] as Color).lerp(f["night_col"] as Color, w)
		if is_instance_valid(hmat) and is_instance_valid(hnode):
			var gi := float(f["max_glow"]) * glow_curve
			hnode.visible = gi > 0.005
			if hnode.visible:
				hmat.set_shader_parameter("intensity", gi)
		if is_instance_valid(light):
			var e := float(f["max_energy"]) * glow_curve
			light.visible = allow_omni and (e > 0.01)
			light.light_energy = e if allow_omni else 0.0

static func apply_building_mats(mats: Array[ShaderMaterial], lamp_e: float, _unused: float = 0.0) -> void:
	for mat in mats:
		if is_instance_valid(mat):
			mat.set_shader_parameter("lamp_energy", lamp_e)

func build_home_trio(island: Node3D) -> void:
	building_mats.clear()
	fixtures.clear()
	island_counts = {"meadow": 0, "windmill": 0, "forest": 0}
	if not is_instance_valid(island):
		return

	var paint_mat: Material = island._paint(0.0, 1.0) if island.has_method("_paint") else null
	_build_meadow_lights(island, paint_mat)
	_build_windmill_lights(island, paint_mat)
	_build_forest_lights(island, paint_mat)

func apply_night(night_weight: float) -> void:
	last_night_weight = clampf(night_weight, 0.0, 1.0)
	var lamp_e := smoothstep(0.0, 0.85, last_night_weight)
	apply_building_mats(building_mats, lamp_e)
	apply_fixture_list(fixtures, last_night_weight)

func _add_wooden_lantern_post(
	batch: Batch,
	parent: Node3D,
	base: Vector3,
	arm_dir: Vector3,
	height: float,
	post_col: Color,
	cap_col: Color,
	island_key: String,
	halo_r: float = 0.82,
	light_range: float = 10.5,
	light_energy: float = 1.85
) -> void:
	var dir := Vector3(arm_dir.x, 0.0, arm_dir.z)
	dir = dir.normalized() if dir.length_squared() > 0.01 else Vector3.RIGHT
	batch.pole(base - Vector3.UP * 0.35, base + Vector3.UP * height, 0.072, 0.056, post_col, 7)
	batch.pole(base + Vector3.UP * (height - 0.14), base + Vector3.UP * (height - 0.06) + dir * 0.48, 0.042, 0.036, cap_col, 6)
	var tip := base + Vector3.UP * (height - 0.12) + dir * 0.43
	batch.box(tip - Vector3.UP * 0.06, Vector3(0.28, 0.08, 0.28), cap_col)
	batch.box(tip - Vector3.UP * 0.38, Vector3(0.20, 0.05, 0.20), cap_col)
	add_glow_fixture(
		parent,
		tip - Vector3.UP * 0.22,
		0.105,
		halo_r,
		Color("d8d5c8"),
		Color("fff0b4") * 1.35,
		Color(1.0, 0.72, 0.30, 1.0),
		0.92,
		fixtures,
		"VillageLamp",
		light_range,
		light_energy
	)
	island_counts[island_key] = int(island_counts.get(island_key, 0)) + 1

func _build_meadow_lights(island: Node3D, paint_mat: Material) -> void:
	var root := Node3D.new()
	root.name = "MeadowNightLights"
	island.add_child(root)
	var b := Batch.new()

	# 1. Warm doorway porch lights on all 3 village buildings (real soft light washing doorway, eaves & yard)
	var office_step := island.get_node_or_null("PostOfficeStep") as Node3D
	if office_step and island.get("post_office_spot") != null:
		var po_lamp := office_step.to_global(Vector3(-1.03, 1.32, -0.09))
		var po_building: Node = island.post_office_spot.get_parent()
		bind_building_glow(po_building, po_lamp, 1.45, building_mats)
		add_glow_fixture(root, po_lamp, 0.075, 0.68, Color("e8dfc8"), Color("ffea9e") * 1.35, Color(1.0, 0.72, 0.30, 1.0), 0.85, fixtures, "PostOfficePorch", 9.0, 1.75)
		add_window_spill(root, (po_building as Node3D).to_global(Vector3(1.55, 1.55, 1.35)), fixtures, "PostOfficeWindow", 7.8, 1.30)
		island_counts["meadow"] += 1

	for cname in ["WestCottage", "EastCottage"]:
		var cot := island.get_node_or_null(cname) as Node3D
		if cot:
			var door_lamp := cot.to_global(Vector3(-0.92, 1.42, 1.42))
			bind_building_glow(cot, door_lamp, 1.55, building_mats)
			add_glow_fixture(root, door_lamp, 0.075, 0.70, Color("dfd8c6"), Color("ffea9e") * 1.35, Color(1.0, 0.72, 0.30, 1.0), 0.85, fixtures, cname + "Lamp", 9.5, 1.75)
			add_window_spill(root, cot.to_global(Vector3(1.45, 1.45, 1.45)), fixtures, cname + "Window", 7.6, 1.25)
			island_counts["meadow"] += 1

	# 2. Harbor mooring lantern post on the West Airship Dock pier corner
	var dock := island.get_node_or_null("AirshipDock") as Node3D
	if dock:
		var pier_base := Vector3(dock.position.x - 2.15, dock.position.y + 0.06, dock.position.z - 1.20)
		_add_wooden_lantern_post(b, root, pier_base, Vector3(-0.3, 0.0, 1.0), 2.55, BEACON_WOOD, CAP_IRON, "meadow", 1.05, 12.5, 2.25)

	# 3. 6 warm village wooden lantern posts along roads, stream bridge & bridge approaches
	var meadow_posts := [
		[Vector2(8.55, -5.75), Vector3(-0.5, 0.0, 0.85)],
		[Vector2(1.45, -2.35), Vector3(0.3, 0.0, 0.95)],
		[Vector2(-0.55, 2.25), Vector3(-0.9, 0.0, -0.35)],
		[Vector2(-6.35, 1.85), Vector3(-0.4, 0.0, -0.9)],
		[Vector2(-6.05, -5.85), Vector3(-0.85, 0.0, -0.5)],
		[Vector2(16.65, 3.65), Vector3(0.85, 0.0, 0.5)],
	]
	for item in meadow_posts:
		var p2: Vector2 = item[0]
		var py: float = float(island.call("get_surface_height", p2.x, p2.y))
		_add_wooden_lantern_post(b, root, Vector3(p2.x, py, p2.y), item[1], 2.28, POST_WOOD, CAP_IRON, "meadow", 0.84, 10.5, 1.85)

	if paint_mat:
		b.finish(root, "MeadowLanternPosts", paint_mat)

func _build_windmill_lights(island: Node3D, paint_mat: Material) -> void:
	var wm := island.get_node_or_null("DistantWindmillIsland") as Node3D
	if not wm:
		return
	var root := Node3D.new()
	root.name = "WindmillNightLights"
	wm.add_child(root)
	var b := Batch.new()

	var tower := wm.get_node_or_null("Tower") as Node3D
	if tower:
		var door_lamp := tower.to_global(Vector3(0.0, 1.95, 1.32))
		bind_building_glow(tower, door_lamp, 1.65, building_mats)
		add_glow_fixture(root, tower.position + Vector3(0.0, 1.95, 1.35), 0.085, 0.76, Color("e4dcc6"), Color("ffea9e") * 1.35, Color(1.0, 0.72, 0.30, 1.0), 0.88, fixtures, "WindmillDoorLamp", 10.5, 1.95)
		island_counts["windmill"] += 1

	var wm_posts := [
		[Vector2(2.65, 5.25), Vector3(-0.7, 0.0, -0.7)],
		[Vector2(2.40, 1.65), Vector3(-0.9, 0.0, 0.3)],
		[Vector2(-2.25, 2.10), Vector3(0.8, 0.0, 0.5)],
		[Vector2(-4.45, 3.85), Vector3(-0.6, 0.0, 0.8)],
	]
	for item in wm_posts:
		var p2: Vector2 = item[0]
		var surf := WindRoute.surface(p2)
		_add_wooden_lantern_post(b, root, surf, item[1], 2.25, POST_WOOD, CAP_IRON, "windmill", 0.84, 10.5, 1.85)

	if paint_mat:
		b.finish(root, "WindmillLanternPosts", paint_mat)

func _build_forest_lights(island: Node3D, paint_mat: Material) -> void:
	var ef := island.get_node_or_null("EmeraldForestIsland") as Node3D
	if not ef:
		return
	var root := Node3D.new()
	root.name = "ForestNightLights"
	ef.add_child(root)
	var b := Batch.new()

	var th := ef.get_node_or_null("RangerTreehouse") as Node3D
	if th:
		var cabin_lamp := th.to_global(Vector3(0.0, 4.1, 1.65))
		bind_building_glow(th, cabin_lamp, 2.1, building_mats)
		add_glow_fixture(root, th.position + (th.basis * Vector3(0.0, 4.15, 1.72)), 0.11, 0.95, Color("dfd8c4"), Color("ffea9e") * 1.35, Color(1.0, 0.72, 0.30, 1.0), 0.92, fixtures, "TreehouseCabinGlow", 12.0, 2.15)
		island_counts["forest"] += 1

	var table := ef.get_node_or_null("RangerPorchTable") as Node3D
	if table:
		var t_lamp_local := table.position + (table.basis * Vector3(0.36, 0.92, -0.05))
		add_glow_fixture(root, t_lamp_local, 0.075, 0.62, Color("c4d8cc"), Color("ffec9c") * 1.4, Color(1.0, 0.76, 0.34, 1.0), 0.85, fixtures, "PorchTableLantern", 7.5, 1.45)
		island_counts["forest"] += 1

	var ef_posts := [
		[Vector2(-11.4, 4.75), Vector3(0.8, 0.0, -0.5)],
		[Vector2(-1.45, 3.35), Vector3(-0.7, 0.0, -0.7)],
		[Vector2(2.15, 2.05), Vector3(-0.6, 0.0, -0.8)],
		[Vector2(3.35, -3.25), Vector3(0.7, 0.0, 0.7)],
	]
	for item in ef_posts:
		var p2: Vector2 = item[0]
		var surf := ForestRoute.surface(p2)
		_add_wooden_lantern_post(b, root, surf, item[1], 2.22, POST_WOOD, CAP_IRON, "forest", 0.82, 10.0, 1.80)

	var jetty_base := Vector3(ForestRoute.JETTY_ROOT.x + 3.45, 0.68, ForestRoute.JETTY_ROOT.y - 1.15)
	_add_wooden_lantern_post(b, root, jetty_base, Vector3(0.0, 0.0, 1.0), 2.55, BEACON_WOOD, CAP_IRON, "forest", 1.05, 12.5, 2.25)

	if paint_mat:
		b.finish(root, "ForestLanternPosts", paint_mat)

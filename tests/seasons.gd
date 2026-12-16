extends SceneTree

## Standalone headless verification suite for res://scripts/systems/seasons.gd.
## Run strictly via: godot --headless --quit-after 30 --path . --script res://tests/seasons.gd

const SEASONS_SCRIPT := "res://scripts/systems/seasons.gd"
const ISLAND_SCRIPT := "res://scripts/island_builder.gd"
const SHADERS := [
	"res://shaders/ghibli_terrain.gdshader",
	"res://shaders/ghibli_grass.gdshader",
	"res://shaders/ghibli_foliage.gdshader",
	"res://shaders/season_art/season_particles.gdshader",
]
const LIT_SHADERS := [
	"res://shaders/ghibli_terrain.gdshader",
	"res://shaders/ghibli_grass.gdshader",
	"res://shaders/ghibli_foliage.gdshader",
]

var _passed := 0
var _failed := 0
var _ran := false
var _frames := 0
var _host: Node3D
var _island: Node3D
var _extra_terrain_mat: ShaderMaterial
var _extra_canopy_mat: ShaderMaterial

func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		push_error("[FAIL] %s" % msg)
		print("[FAIL] %s" % msg)

func _approx_vec3(a: Vector3, b: Vector3, eps: float = 0.001) -> bool:
	return a.distance_to(b) <= eps

func _initialize() -> void:
	print("=== Seasons Headless Verification Start ===")
	for spath in SHADERS:
		var sh := load(spath) as Shader
		_assert(sh != null, "Loaded shader: %s" % spath)

	_host = Node3D.new()
	_host.name = "TestHost"
	root.add_child(_host)

	var island_script := load(ISLAND_SCRIPT) as Script
	_island = island_script.new() as Node3D
	_island.name = "TestIsland"
	_host.add_child(_island)

	# Add a second terrain + canopy sharing the same shaders (simulates Windmill Island).
	var extra := Node3D.new()
	extra.name = "ExtraIslandProxy"
	_island.add_child(extra)
	_extra_terrain_mat = ShaderMaterial.new()
	_extra_terrain_mat.shader = load("res://shaders/ghibli_terrain.gdshader")
	var extra_terrain := MeshInstance3D.new()
	extra_terrain.name = "WindmillTerrain"
	extra_terrain.mesh = BoxMesh.new()
	extra_terrain.material_override = _extra_terrain_mat
	extra.add_child(extra_terrain)

	_extra_canopy_mat = ShaderMaterial.new()
	_extra_canopy_mat.shader = load("res://shaders/ghibli_foliage.gdshader")
	_extra_canopy_mat.set_shader_parameter("breeze", 0.72)
	var extra_canopy := MeshInstance3D.new()
	extra_canopy.name = "WindmillCanopy"
	extra_canopy.mesh = BoxMesh.new()
	extra_canopy.material_override = _extra_canopy_mat
	extra.add_child(extra_canopy)

func _process(_delta: float) -> bool:
	if _ran:
		return true
	_frames += 1
	# Wait until root and island _ready() have completed before inspecting children.
	if (not is_instance_valid(_island) or not _island.is_node_ready()) and _frames < 10:
		return false
	_ran = true
	_verify_lit_shaders()
	_run_suite()
	print("=== Seasons Headless Verification Done: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
	return true

func _verify_lit_shaders() -> void:
	for spath in LIT_SHADERS:
		var sh := load(spath) as Shader
		var code := sh.code if sh else ""
		var light_idx := code.find("void light()")
		_assert(light_idx >= 0, "Shader has void light(): %s" % spath)
		var light_body := code.substr(light_idx) if light_idx >= 0 else ""
		var uses_lc := light_body.contains("LIGHT_COLOR / PI")
		var scales_diff := false
		var scales_spec := false
		for line in light_body.split("\n"):
			if line.contains("DIFFUSE_LIGHT +=") and line.contains("light_scale"):
				scales_diff = true
			if line.contains("SPECULAR_LIGHT +=") and line.contains("light_scale"):
				scales_spec = true
		_assert(uses_lc and scales_diff and scales_spec, "Shader light() scales DIFFUSE_LIGHT & SPECULAR_LIGHT by LIGHT_COLOR / PI: %s" % spath)

func _run_suite() -> void:
	var seasons_script := load(SEASONS_SCRIPT) as Script
	_assert(seasons_script != null, "Loaded res://scripts/systems/seasons.gd")
	var seasons: Node = seasons_script.new() as Node
	seasons.name = "SeasonsSystem"
	_host.add_child(seasons)

	seasons.call("setup", _island)
	var tracked_count: int = int(seasons.call("get_tracked_material_count"))
	_assert(tracked_count >= 7, "Tracked multiple seasonal materials across island & proxy (count=%d)" % tracked_count)

	# Default Summer state
	_assert(int(seasons.call("get_season")) == 1, "Default season is 1 (Summer)")
	_assert(_approx_vec3(seasons.call("get_season_weights"), Vector3.ZERO), "Default weights are exact Vector3.ZERO")

	var visuals := _island.get_node_or_null("SeasonVisuals") as Node3D
	_assert(visuals != null, "SeasonVisuals node created under island")
	if visuals:
		for child in visuals.get_children():
			_assert(not (child as Node3D).visible, "Summer hides seasonal accent: %s" % child.name)

	# Verify non-seasonal _paint() props were NOT recolored
	var fence_node := _island.get_node_or_null("OrchardFences") as MeshInstance3D
	_assert(fence_node != null, "Found non-seasonal OrchardFences mesh")
	if fence_node and fence_node.material_override is ShaderMaterial:
		var fm := fence_node.material_override as ShaderMaterial
		var role_val = fm.get_shader_parameter("season_role")
		_assert(role_val == null or int(role_val) == 0, "OrchardFences keeps season_role == 0 (untouched)")

	var tree0_branch := _island.get_node_or_null("OrchardTree0/Branches") as MeshInstance3D
	_assert(tree0_branch != null, "Found OrchardTree0/Branches")
	if tree0_branch and tree0_branch.material_override is ShaderMaterial:
		var bm := tree0_branch.material_override as ShaderMaterial
		var brole = bm.get_shader_parameter("season_role")
		_assert(brole == null or int(brole) == 0, "Tree trunks (Branches) keep season_role == 0 (untouched)")

	var tree0_canopy := _island.get_node_or_null("OrchardTree0/SummerCanopy") as MeshInstance3D
	_assert(tree0_canopy != null, "Found OrchardTree0/SummerCanopy")
	var canopy_mat: ShaderMaterial = tree0_canopy.material_override as ShaderMaterial if tree0_canopy else null
	_assert(canopy_mat != null and int(canopy_mat.get_shader_parameter("season_role")) == 1, "SummerCanopy classified as season_role == 1")

	var flower_node := _island.get_node_or_null("CreekFlowersAndIrises") as MeshInstance3D
	_assert(flower_node != null, "Found CreekFlowersAndIrises")
	var flower_mat: ShaderMaterial = flower_node.material_override as ShaderMaterial if flower_node else null
	_assert(flower_mat != null and int(flower_mat.get_shader_parameter("season_role")) == 2, "CreekFlowersAndIrises classified as season_role == 2")

	var rim_node := _island.get_node_or_null("RiverStonesAndCliffs") as MeshInstance3D
	var rim_mat: ShaderMaterial = rim_node.material_override as ShaderMaterial if rim_node else null
	_assert(rim_mat != null and int(rim_mat.get_shader_parameter("season_role")) == 3, "RiverStonesAndCliffs classified as season_role == 3")

	var terrain_node := _island.get_node_or_null("IslandTerrain") as MeshInstance3D
	var terrain_mat: ShaderMaterial = terrain_node.material_override as ShaderMaterial if terrain_node else null
	var grass_node := _island.get_node_or_null("WindGrassField") as MultiMeshInstance3D
	var grass_mat: ShaderMaterial = grass_node.material_override as ShaderMaterial if grass_node else null
	_assert(terrain_mat != null and grass_mat != null, "Found IslandTerrain and WindGrassField ShaderMaterials")

	if not (terrain_mat and grass_mat and canopy_mat and flower_mat and visuals):
		return

	# Instant cut (blend_seconds = 0.0) across all 4 seasons + exact Summer restore
	var expected := [
		[0, Vector3(1, 0, 0), "SpringBlossoms", "SpringPetals"],
		[2, Vector3(0, 1, 0), "AutumnLeafScatter", "AutumnLeaves"],
		[3, Vector3(0, 0, 1), "WinterSnowDrifts", "WinterSnowfall"],
		[1, Vector3(0, 0, 0), "", ""],
	]
	for spec in expected:
		var idx: int = spec[0]
		var target_w: Vector3 = spec[1]
		var prop_name: String = spec[2]
		var part_name: String = spec[3]
		seasons.call("set_season", idx, 0.0)
		_assert(not bool(seasons.call("is_blending")), "Instant cut season %d not blending" % idx)
		_assert(_approx_vec3(terrain_mat.get_shader_parameter("season_weights"), target_w), "Terrain matches season %d" % idx)
		_assert(_approx_vec3(grass_mat.get_shader_parameter("season_weights"), target_w), "Grass matches season %d" % idx)
		_assert(_approx_vec3(canopy_mat.get_shader_parameter("season_weights"), target_w), "Canopy matches season %d" % idx)
		_assert(_approx_vec3(flower_mat.get_shader_parameter("season_weights"), target_w), "Flowers match season %d" % idx)
		_assert(_approx_vec3(_extra_terrain_mat.get_shader_parameter("season_weights"), target_w), "Proxy terrain matches season %d" % idx)
		_assert(_approx_vec3(_extra_canopy_mat.get_shader_parameter("season_weights"), target_w), "Proxy canopy matches season %d" % idx)
		for child in visuals.get_children():
			var should_vis := (child.name == prop_name or child.name == part_name)
			_assert((child as Node3D).visible == should_vis, "Season %d visibility of %s == %s" % [idx, child.name, str(should_vis)])

	# Smooth blend Summer -> Autumn (1.5s)
	seasons.call("set_season", 2, 1.5)
	_assert(bool(seasons.call("is_blending")), "Smooth blend 1->2 enters blending state")
	var prev_au := 0.0
	for step in range(10):
		seasons._process(0.15)
		var w: Vector3 = seasons.call("get_season_weights")
		_assert(w.y >= prev_au - 0.0001 and w.y <= 1.0001, "Monotonic autumn weight step %d: %.3f" % [step, w.y])
		_assert(absf(w.x) < 0.0001 and absf(w.z) < 0.0001, "No spring/winter leak during 1->2 step %d" % step)
		prev_au = w.y
	_assert(not bool(seasons.call("is_blending")), "Blend 1->2 completes cleanly at 1.5s")
	_assert(_approx_vec3(seasons.call("get_season_weights"), Vector3(0, 1, 0)), "Blend 1->2 ends at exact Autumn")

	# Rapid chained switches mid-blend: 2 -> 3 -> 0 -> 1 — verify ZERO jump!
	seasons.call("set_season", 3, 1.2)
	seasons._process(0.4)
	var before_chain1: Vector3 = seasons.call("get_season_weights")
	seasons.call("set_season", 0, 1.0)
	var after_chain1: Vector3 = seasons.call("get_season_weights")
	_assert(before_chain1.distance_to(after_chain1) < 0.0001, "Zero jump on mid-blend chain 3->0")

	seasons._process(0.35)
	var before_chain2: Vector3 = seasons.call("get_season_weights")
	seasons.call("set_season", 1, 0.8)
	var after_chain2: Vector3 = seasons.call("get_season_weights")
	_assert(before_chain2.distance_to(after_chain2) < 0.0001, "Zero jump on mid-blend chain 0->1")

	for _k in range(10):
		seasons._process(0.1)
	_assert(_approx_vec3(seasons.call("get_season_weights"), Vector3.ZERO), "Chained blend returns cleanly to exact Summer")
	for child in visuals.get_children():
		_assert(not (child as Node3D).visible, "All seasonal accents hidden after Summer restore: %s" % child.name)

	# Out-of-range clamp + repeated setup() idempotency + teardown leak check
	seasons.call("set_season", 99, 0.0)
	_assert(int(seasons.call("get_season")) == 3, "Out-of-range high season clamps to 3 (Winter)")
	seasons.call("set_season", -4, 0.0)
	_assert(int(seasons.call("get_season")) == 0, "Out-of-range low season clamps to 0 (Spring)")

	seasons.call("setup", _island)
	var visuals_count := 0
	for c in _island.get_children():
		if c.name == "SeasonVisuals":
			visuals_count += 1
	_assert(visuals_count == 1, "Repeated setup() creates no duplicate SeasonVisuals (count=%d)" % visuals_count)
	_assert(_approx_vec3(terrain_mat.get_shader_parameter("season_weights"), Vector3(1, 0, 0)), "Repeated setup() preserves active Spring weights")

	# Teardown leak check
	_host.remove_child(seasons)
	seasons.free()
	var after_exit := _island.get_node_or_null("SeasonVisuals")
	_assert(after_exit == null, "SeasonVisuals cleanly removed from island on _exit_tree()")

	_host.free()

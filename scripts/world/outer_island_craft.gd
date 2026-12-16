extends RefCounted
class_name OuterIslandCraft

## Handcrafted Ghibli village woodwork, footbridges, staircases, coastal fences,
## warm lantern posts, wind pennants, and lived-in island storytelling props for
## the 4 outer archipelago islands — bringing every outer island up to Windbell
## Meadow's handcrafted polish while staying ultra-light on draw calls.

const Batch := preload("res://scripts/scenery/paint_batch.gd")
const ArchipelagoDataScript := preload("res://scripts/world/archipelago_data.gd")
const NightLightsScript := preload("res://scripts/world/night_lights.gd")

const OAK := Color("8f5e42")
const PINE := Color("d6a273")
const BEAM := Color("784d34")
const ROPE := Color("dcc194")
const IRON := Color("435059")
const WHITEWASH := Color("f2ede1")
const RED_LACQUER := Color("c8493b")
const MARBLE := Color("eae5d9")
const MARBLE_SHADE := Color("cbd1dc")
const BRASS := Color("e2b859")
const BAMBOO := Color("8ab365")
const BAMBOO_DRY := Color("b69c65")
const SLATE := Color("8d969f")

static func build_island_craft(
	silhouette: Node3D,
	detail: Node3D,
	spec: Dictionary,
	stone_mat: Material,
	anim_handles: Dictionary
) -> void:
	var theme: String = spec["theme"]
	var night_fixtures: Array[Dictionary] = anim_handles["night_fixtures"]
	match theme:
		"lighthouse":
			_craft_lighthouse(silhouette, detail, spec, stone_mat, night_fixtures)
		"terraces":
			_craft_terraces(silhouette, detail, spec, stone_mat, night_fixtures)
		"hotspring":
			_craft_hotspring(silhouette, detail, spec, stone_mat, night_fixtures)
		_:
			_craft_observatory(silhouette, detail, spec, stone_mat, night_fixtures)

# ==============================================================================
# 1. Sunlit Tide Lighthouse Island (晴汐灯塔岛)
# ==============================================================================
static func _craft_lighthouse(
	silhouette: Node3D,
	detail: Node3D,
	spec: Dictionary,
	mat: Material,
	night_fixtures: Array[Dictionary]
) -> void:
	var b_sil := Batch.new()
	var b_det := Batch.new()
	var col_body := StaticBody3D.new()
	col_body.name = "LighthouseCraftColliders"
	silhouette.add_child(col_body)

	# Whitewashed coastal rope-rail guard fences curving along the open headland path
	# (strictly clear of Keeper Cottage's terrace & foundations!)
	var fence_runs := [
		[Vector2(22.2, -11.6), Vector2(16.6, -6.8), Vector2(12.8, -1.6)],
		[Vector2(18.5, -16.8), Vector2(13.2, -12.4), Vector2(8.0, -7.2)],
	]
	for run in fence_runs:
		_add_rope_fence(b_sil, spec, run, WHITEWASH, ROPE, col_body)

	# Embedded flat coastal stepping-stone slabs climbing the headland path
	var step_chain: Array = ArchipelagoDataScript.ISLAND_PATHS["lighthouse"][0]
	_add_stepping_stones(b_det, spec, step_chain, Color("d8d4c8"), Color("c4c8ce"), 1.35)

	# Harbor cargo barrels & tied mail crates placed strictly on leveled dock & cottage terrace pads!
	_add_cargo_cluster(b_det, detail, spec, Vector2(20.6, -13.6), 0.45)
	_add_cargo_cluster(b_det, detail, spec, Vector2(4.4, 9.6), -1.1)

	# Warm harbor lantern posts guiding the dusk/night walk from jetty to lighthouse door
	var lantern_pts := [
		Vector2(22.6, -13.0),
		Vector2(14.0, -6.2),
		Vector2(6.8, -0.4),
		Vector2(2.6, 1.8),
		Vector2(-1.8, 5.8),
	]
	_add_lantern_posts(b_sil, silhouette, spec, lantern_pts, night_fixtures, WHITEWASH, IRON)

	# Cheerful maritime wind-pennant poles matching Windbell Meadow's dock craft
	var pennant_pts := [
		{"pos": Vector2(23.8, -16.2), "yaw": 0.6, "col": Color("de5440")},
		{"pos": Vector2(8.6, -2.0), "yaw": 0.4, "col": Color("3f89b0")},
		{"pos": Vector2(-0.8, 2.0), "yaw": 0.7, "col": Color("de5440")},
	]
	_add_wind_pennants(b_det, spec, pennant_pts)

	# Cliffside timber lookout deck + guardrail perched on the east-northeast headland rim (18.5, 6.0)
	_add_coastal_overlook_deck(b_sil, b_det, col_body, spec, Vector2(18.5, 6.0), 0.34)

	# Sun-drying fishing net wooden rack & buoys beside the coastal harbor bench (21.5, -7.8)
	_add_fishing_net_rack(b_det, spec, Vector2(21.5, -7.8), -0.58)

	# Low weathered dry-stone flower walls framing the coastal headland slopes
	_add_dry_stone_wall(b_det, spec, [Vector2(13.0, -15.8), Vector2(14.5, -14.8), Vector2(16.2, -13.6)])
	_add_dry_stone_wall(b_det, spec, [Vector2(-15.2, -7.2), Vector2(-13.8, -8.5), Vector2(-12.2, -9.8)])

	b_sil.finish(silhouette, "LighthouseCoastalCraft", mat)
	b_det.finish(detail, "LighthouseHarborDetails", mat)

# ==============================================================================
# 2. Golden Terraces Island (金穗梯田岛)
# ==============================================================================
static func _craft_terraces(
	silhouette: Node3D,
	detail: Node3D,
	spec: Dictionary,
	mat: Material,
	night_fixtures: Array[Dictionary]
) -> void:
	var b_sil := Batch.new()
	var b_det := Batch.new()
	var col_body := StaticBody3D.new()
	col_body.name = "TerracesCraftColliders"
	col_body.set_collision_layer_value(2, true)
	silhouette.add_child(col_body)

	# 1. Iconic Arched Steam-Bent Timber Footbridge spanning the irrigation canal at z = 11.4!
	var bz := 11.4
	var canal_x := 8.0 + sin(bz * 0.12) * 3.0
	var p_east := Vector2(canal_x + 2.4, bz + 0.8)
	var p_west := Vector2(canal_x - 2.4, bz - 0.8)
	_add_arched_footbridge(b_sil, col_body, spec, p_east, p_west, 2.25, 0.56, OAK, PINE, BEAM)

	# 2. Rustic orchard/terrace wooden fences framing the barn yard, road & waterwheel overlook
	var fence_runs := [
		[Vector2(6.6, 25.0), Vector2(6.8, 17.6), Vector2(5.4, 14.2)],
		[Vector2(-0.2, 6.2), Vector2(-3.2, 1.4), Vector2(-6.2, -1.8)],
		[Vector2(-13.6, -6.2), Vector2(-13.8, -12.6), Vector2(-8.6, -15.4)],
	]
	for run in fence_runs:
		_add_timber_fence(b_sil, spec, run, OAK, PINE, col_body)

	# 3. Overhead wooden water flume chute feeding the spinning waterwheel (x = 9.8, z = 2.0)
	var ww_x := 9.8
	var ww_z := 2.0
	var chute_start := Vector3(ww_x - 0.4, ArchipelagoDataScript.outer_surface_y(spec, ww_x - 0.4, ww_z - 5.2) + 2.9, ww_z - 5.2)
	var chute_end := Vector3(ww_x, ArchipelagoDataScript.outer_surface_y(spec, ww_x, ww_z) + 5.15, ww_z - 0.25)
	b_sil.pole(Vector3(chute_start.x, chute_start.y - 3.6, chute_start.z), chute_start, 0.14, 0.12, BEAM, 6)
	var mid_chute := chute_start.lerp(chute_end, 0.5)
	var c_dir := (chute_end - chute_start).normalized()
	var c_side := c_dir.cross(Vector3.UP).normalized()
	var c_basis := Basis(c_side, c_side.cross(c_dir).normalized(), c_dir)
	var c_len := chute_start.distance_to(chute_end)
	b_sil.box(mid_chute, Vector3(0.58, 0.12, c_len), OAK, c_basis)
	for sx in [-0.26, 0.26]:
		b_sil.box(mid_chute + c_side * sx + Vector3.UP * 0.14, Vector3(0.08, 0.24, c_len), PINE, c_basis)

	# 4. Harvest cargo crates, grain sacks, farm pennants & warm lantern posts (strictly on flat pads!)
	_add_cargo_cluster(b_det, detail, spec, Vector2(-11.6, -8.2), 0.35)
	_add_cargo_cluster(b_det, detail, spec, Vector2(6.2, 27.6), -0.45)

	var lantern_pts := [
		Vector2(11.6, 24.4),
		Vector2(5.4, 9.2),
		Vector2(2.8, 1.4),
		Vector2(-3.2, -2.4),
		Vector2(-9.6, -5.6),
	]
	_add_lantern_posts(b_sil, silhouette, spec, lantern_pts, night_fixtures, BEAM, IRON)

	var pennant_pts := [
		{"pos": Vector2(11.6, 28.4), "yaw": 0.2, "col": Color("e8b243")},
		{"pos": Vector2(4.2, 10.6), "yaw": -0.3, "col": Color("58a862")},
		{"pos": Vector2(-6.4, -7.4), "yaw": 0.5, "col": Color("e05842")},
	]
	_add_wind_pennants(b_det, spec, pennant_pts)

	b_sil.finish(silhouette, "TerracesTimberCraft", mat)
	b_det.finish(detail, "TerracesHarvestDetails", mat)

# ==============================================================================
# 3. Cloud Hotspring Island (云泉温泉岛)
# ==============================================================================
static func _craft_hotspring(
	silhouette: Node3D,
	detail: Node3D,
	spec: Dictionary,
	mat: Material,
	night_fixtures: Array[Dictionary]
) -> void:
	var b_sil := Batch.new()
	var b_det := Batch.new()
	var col_body := StaticBody3D.new()
	col_body.name = "HotspringCraftColliders"
	silhouette.add_child(col_body)

	# 1. Traditional Japanese curved slate stepping-stones (飞石) lining the entire path from dock to bathhouse
	var step_chain: Array = ArchipelagoDataScript.ISLAND_PATHS["hotspring"][0]
	_add_stepping_stones(b_det, spec, step_chain, Color("9ba3ab"), Color("7f8892"), 1.25)

	# 2. Warm woven bamboo privacy fences (竹篱笆) framing the vermilion bathhouse & upper pools
	var bamboo_runs := [
		[Vector2(-15.0, 9.6), Vector2(-13.8, 14.6), Vector2(-9.4, 17.2)],
		[Vector2(-2.2, 14.6), Vector2(1.2, 14.4), Vector2(4.4, 10.6)],
		[Vector2(-15.2, -3.0), Vector2(-14.6, 2.2)],
	]
	for run in bamboo_runs:
		_add_bamboo_screen(b_sil, spec, run, col_body)

	# 3. Traditional bamboo thermal spring water spouts (引泉竹槽) seated on each pool's true uphill bank
	var pools: Array[Vector3] = [Vector3(-4.0, -5.0, 5.2), Vector3(5.5, 1.5, 6.2), Vector3(10.0, 10.0, 5.0)]
	var water_offsets: Array[float] = [0.48, 0.38, 0.38]
	var spout_angs: Array[float] = [0.78, 0.72, 1.00]
	for idx in range(pools.size()):
		var p: Vector3 = pools[idx]
		var water_y := ArchipelagoDataScript.outer_surface_y(spec, p.x, p.y) + water_offsets[idx]
		var ang: float = spout_angs[idx]
		# March outward along uphill bank to find exact waterline shelf where terrain rises above water_y
		var bank_r := p.z * 0.84
		for step_k in range(14):
			var test_r := lerpf(p.z * 0.35, p.z * 0.92, float(step_k) / 13.0)
			var tx := p.x + cos(ang) * test_r
			var tz := p.y + sin(ang) * test_r
			if ArchipelagoDataScript.outer_surface_y(spec, tx, tz) >= water_y + 0.28:
				bank_r = test_r
				break
		var rim_x := p.x + cos(ang) * bank_r
		var rim_z := p.y + sin(ang) * bank_r
		var ry := ArchipelagoDataScript.outer_surface_y(spec, rim_x, rim_z)
		var inward := Vector3(-cos(ang), 0.0, -sin(ang))
		var side_v := Vector3(-inward.z, 0.0, inward.x)
		var base_anchor_y := maxf(ry, water_y + 0.25)
		var spout_base := Vector3(rim_x, base_anchor_y + 0.56, rim_z) - inward * 0.68
		var spout_tip := Vector3(rim_x, water_y + 0.54, rim_z) + inward * 0.72
		var stake_center := Vector3(rim_x, base_anchor_y, rim_z) + inward * 0.05
		# Twin bamboo cross-stakes anchored deep into the uphill volcanic rock bank
		b_sil.pole(stake_center - Vector3.UP * 0.55 + side_v * 0.24,
			stake_center + Vector3.UP * 0.68 - side_v * 0.08, 0.058, 0.048, BAMBOO, 6)
		b_sil.pole(stake_center - Vector3.UP * 0.55 - side_v * 0.24,
			stake_center + Vector3.UP * 0.68 + side_v * 0.08, 0.058, 0.048, BAMBOO, 6)
		# Slanted bamboo spring-water trough & soft falling stream into pool water
		b_sil.pole(spout_base, spout_tip, 0.092, 0.074, BAMBOO_DRY, 8)
		b_det.pole(spout_tip - Vector3.UP * 0.03, Vector3(spout_tip.x, water_y - 0.04, spout_tip.z) + inward * 0.08, 0.032, 0.045, Color("b8f0ec"), 6)

	# 4. Vermilion timber torii-inspired entrance arch centered squarely on the flat graded trail!
	var trail_a := Vector2(-19.8, -14.6)
	var trail_b := Vector2(-14.2, -9.2)
	var trail_dir := (trail_b - trail_a).normalized()
	var gate_p := trail_a.lerp(trail_b, 0.35) # (-17.84, -12.71): left/right pillar terrain spread = 0.00m
	var gy := ArchipelagoDataScript.outer_surface_y(spec, gate_p.x, gate_p.y)
	var gate_yaw := atan2(trail_dir.x, trail_dir.y)
	var torii_rot_y := gate_yaw - PI * 0.5
	var pillar_axis := Basis(Vector3.UP, torii_rot_y).z # Wide axis of onsen_torii_gate.glb
	# Sculpted dark basalt pillar footings (根巻石) locking both torii columns seamlessly into terrain
	for psign: float in [-1.0, 1.0]:
		var pp := Vector3(gate_p.x, gy, gate_p.y) + pillar_axis * (psign * 1.44)
		var p_ty := ArchipelagoDataScript.outer_surface_y(spec, pp.x, pp.z)
		b_sil.pole(Vector3(pp.x, minf(gy, p_ty) - 0.55, pp.z), Vector3(pp.x, gy + 0.24, pp.z), 0.33, 0.27, Color("444b52"), 8)
	var torii_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/onsen_torii_gate.glb", 3.90, Color(0.50, 0.68, 0.84))
	if torii_glb:
		torii_glb.name = "OnsenToriiGate"
		torii_glb.position = Vector3(gate_p.x, gy - 0.04, gate_p.y)
		torii_glb.rotation.y = torii_rot_y
		silhouette.add_child(torii_glb)
	else:
		var g_basis := Basis(Vector3.UP, gate_yaw)
		var g_origin := Vector3(gate_p.x, gy - 0.04, gate_p.y)
		for sx: float in [-1.44, 1.44]:
			var off := g_basis * Vector3(sx, 0.0, 0.0)
			b_sil.pole(g_origin + off, g_origin + off + Vector3.UP * 3.55, 0.16, 0.14, RED_LACQUER, 8)
			b_sil.pole(g_origin + off, g_origin + off + Vector3.UP * 0.55, 0.22, 0.20, Color("444b52"), 8)
		b_sil.box(g_origin + Vector3.UP * 3.55, Vector3(4.5, 0.26, 0.36), RED_LACQUER, g_basis)
		b_sil.box(g_origin + Vector3.UP * 3.74, Vector3(4.8, 0.14, 0.44), Color("363f4c"), g_basis)
		b_sil.box(g_origin + Vector3.UP * 2.95, Vector3(3.7, 0.18, 0.24), RED_LACQUER, g_basis)

	# 5. Warm wooden lantern posts lining the road shoulders cleanly off the walking center
	var lantern_pts := [
		Vector2(-21.0, -18.0),
		Vector2(-15.0, -7.0),
		Vector2(-4.4, 4.5),
	]
	_add_lantern_posts(b_sil, silhouette, spec, lantern_pts, night_fixtures, RED_LACQUER, Color("3c444f"))

	b_sil.finish(silhouette, "HotspringOnsenCraft", mat)
	b_det.finish(detail, "HotspringStoneDetails", mat)

# ==============================================================================
# 4. Starlight Observatory Ruins Island (星穹天文台)
# ==============================================================================
static func _craft_observatory(
	silhouette: Node3D,
	detail: Node3D,
	spec: Dictionary,
	mat: Material,
	night_fixtures: Array[Dictionary]
) -> void:
	var b_sil := Batch.new()
	var b_det := Batch.new()
	var col_body := StaticBody3D.new()
	col_body.name = "ObservatoryCraftColliders"
	col_body.set_collision_layer_value(2, true)
	silhouette.add_child(col_body)

	# 1. Two Grand Pale-Marble Stepped Staircases bridging the outer & inner acropolis rings!
	_add_marble_stairway(b_sil, col_body, spec, Vector2(-22.2, 17.5), Vector2(-16.0, 12.6), 3.1, 8)
	_add_marble_stairway(b_sil, col_body, spec, Vector2(-13.2, 10.4), Vector2(-8.4, 6.6), 3.1, 7)

	# 2. Inlaid Golden Brass Celestial Compass Rose flush on the marble summit plaza beneath the astrolabe
	var summit_y := ArchipelagoDataScript.outer_surface_y(spec, 0.0, 0.0)
	for r_spec in [[6.4, 0.14], [10.4, 0.18]]:
		var rad: float = r_spec[0]
		var thick: float = r_spec[1]
		for i in range(28):
			var a1 := float(i) * TAU / 28.0
			var a2 := float(i + 1) * TAU / 28.0
			var p1 := Vector3(cos(a1) * rad, summit_y + 0.06, sin(a1) * rad)
			var p2 := Vector3(cos(a2) * rad, summit_y + 0.06, sin(a2) * rad)
			b_det.pole(p1, p2, thick * 0.5, thick * 0.5, BRASS, 4)
	for ray_i in range(8):
		var a := float(ray_i) * TAU / 8.0
		var r_in := 3.4
		var r_out := 10.4 if ray_i % 2 == 0 else 6.4
		var p1 := Vector3(cos(a) * r_in, summit_y + 0.06, sin(a) * r_in)
		var p2 := Vector3(cos(a) * r_out, summit_y + 0.06, sin(a) * r_out)
		b_det.pole(p1, p2, 0.075, 0.075, BRASS, 4)

	# 3. 8 Ancient Fluted Marble Balustrade Pedestals + Glowing Starlight Brass Braziers ringing the plaza
	for i in range(8):
		var a := float(i) * TAU / 8.0 + 0.39
		# Leave a wide open entrance gap along the southwest stairway approach (around 140 deg / 2.44 rad)
		if absf(angle_difference(a, 2.44)) < 0.42:
			continue
		var px := cos(a) * 11.4
		var pz := sin(a) * 11.4
		var py := ArchipelagoDataScript.outer_surface_y(spec, px, pz)
		var base := Vector3(px, py - 0.10, pz)
		var brazier_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/starlight_brazier.glb", 2.48, Color(0.52, 0.68, 0.88))
		if brazier_glb:
			brazier_glb.name = "StarlightBrazier_%d" % i
			brazier_glb.position = base
			brazier_glb.rotation.y = -a
			ModelStyleHelper.apply_distance_cull(brazier_glb, 95.0)
			silhouette.add_child(brazier_glb)
		else:
			b_sil.box(base + Vector3.UP * 0.22, Vector3(0.92, 0.44, 0.92), MARBLE_SHADE)
			b_sil.pole(base + Vector3.UP * 0.42, base + Vector3.UP * 1.95, 0.26, 0.22, MARBLE, 10)
			b_sil.box(base + Vector3.UP * 2.04, Vector3(0.76, 0.18, 0.76), MARBLE)
			# Brass celestial brazier bowl
			b_sil.pole(base + Vector3.UP * 2.12, base + Vector3.UP * 2.42, 0.16, 0.30, BRASS, 10)
		NightLightsScript.add_glow_fixture(
			silhouette,
			base + Vector3.UP * (2.46 if brazier_glb else 2.58),
			0.17 if brazier_glb else 0.19,
			1.02,
			Color("d6d8ce"),
			Color("fff0b4") * 1.45,
			Color(1.0, 0.82, 0.42, 1.0),
			1.00,
			night_fixtures,
			"BrazierFlame_%d" % i,
			12.5,
			2.10
		)

	# 4. Classical stone scholar benches resting on the outer ring terrace overlooking the cloud sea
	for b_ang in [0.95, -0.75]:
		var bx := cos(b_ang) * 18.8
		var bz := sin(b_ang) * 18.8
		var by := ArchipelagoDataScript.outer_surface_y(spec, bx, bz)
		var bb := Basis(Vector3.UP, -b_ang + PI * 0.5)
		var bo := Vector3(bx, by, bz)
		b_det.box(bo + Vector3.UP * 0.48, Vector3(2.2, 0.16, 0.62), MARBLE, bb)
		for sx in [-0.82, 0.82]:
			b_det.box(bo + bb * Vector3(sx, 0.22, 0.0), Vector3(0.24, 0.44, 0.54), MARBLE_SHADE, bb)

	# 5. Fallen ancient fluted marble columns & mossy ruin fragments dotting the outer acropolis terraces
	var fallen_cols := [
		{"pos": Vector2(-14.5, -13.5), "yaw": 0.65, "len": 3.4},
		{"pos": Vector2(15.5, 12.0), "yaw": -0.82, "len": 3.1},
		{"pos": Vector2(13.8, -14.8), "yaw": 1.15, "len": 2.9},
		{"pos": Vector2(-19.5, 4.5), "yaw": -0.35, "len": 3.2},
	]
	for fc in fallen_cols:
		_add_fallen_column(b_det, spec, fc["pos"], float(fc["yaw"]), float(fc["len"]))

	# 6. Low curved star-carved marble terrace walls with inlaid brass trim overlooking the cloud sea
	for arc_range in [[-0.82, -0.26], [-2.52, -1.96], [0.22, 0.78]]:
		_add_star_terrace_wall(b_sil, spec, 21.0, float(arc_range[0]), float(arc_range[1]))

	# 7. Raised pale-marble starlight planter beds with softly luminous celestial blossoms
	var star_glow := Batch.new()
	for pp: Vector2 in [Vector2(17.2, 6.2), Vector2(6.5, 18.2), Vector2(-16.2, -9.8), Vector2(9.2, -16.8)]:
		_add_starlight_planter(b_det, star_glow, spec, pp)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.vertex_color_use_as_albedo = true
	star_glow.finish(detail, "ObservatoryStarBlossoms", glow_mat, false)

	b_sil.finish(silhouette, "ObservatoryMarbleCraft", mat)
	b_det.finish(detail, "ObservatoryPlazaInlays", mat)

# ==============================================================================
# Shared Craft Building Blocks
# ==============================================================================

static func _make_glow_mat(col: Color, anim_handles: Dictionary) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	if anim_handles.has("night_glow_mats"):
		anim_handles["night_glow_mats"].append(m)
	return m

static func _add_arched_footbridge(
	b: Batch,
	col_body: StaticBody3D,
	spec: Dictionary,
	start_xz: Vector2,
	end_xz: Vector2,
	width: float,
	rise: float,
	post_col: Color,
	rail_col: Color,
	beam_col: Color
) -> void:
	var y0 := ArchipelagoDataScript.outer_surface_y(spec, start_xz.x, start_xz.y) + 0.08
	var y1 := ArchipelagoDataScript.outer_surface_y(spec, end_xz.x, end_xz.y) + 0.08
	var p0 := Vector3(start_xz.x, y0, start_xz.y)
	var p1 := Vector3(end_xz.x, y1, end_xz.y)
	var span_v := p1 - p0
	var length := span_v.length()
	var fwd := Vector3(span_v.x, 0.0, span_v.z).normalized()
	var side := fwd.cross(Vector3.UP).normalized()

	# Curved plank deck (14 segments) + walkable trimesh-free segmented box colliders
	var segs := 14
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var arch := sin(t * PI) * rise
		var c := p0.lerp(p1, t) + Vector3.UP * arch
		var pl := c - side * (width * 0.5)
		var pr := c + side * (width * 0.5)
		if i > 0:
			var mid := prev_l.lerp(pr, 0.5)
			var seg_fwd := (c - prev_l.lerp(prev_r, 0.5)).normalized()
			var seg_up := side.cross(seg_fwd).normalized()
			var seg_basis := Basis(side, seg_up, seg_fwd)
			var seg_len := length / float(segs) + 0.06
			b.box(mid - seg_up * 0.07, Vector3(width, 0.14, seg_len), rail_col if i % 2 == 0 else post_col, seg_basis)
			# Walkable deck collider segment
			var col := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(width + 0.1, 0.24, seg_len + 0.08)
			col.shape = shape
			col.transform = Transform3D(seg_basis, mid - seg_up * 0.10)
			col_body.add_child(col)
			# Steam-bent rails on both sides
			for s_sign in [-1.0, 1.0]:
				var rail_a := (prev_l if s_sign < 0.0 else prev_r) + Vector3.UP * 0.72
				var rail_b := (pl if s_sign < 0.0 else pr) + Vector3.UP * 0.72
				b.pole(rail_a, rail_b, 0.055, 0.055, rail_col, 6)
				var beam_a := (prev_l if s_sign < 0.0 else prev_r) - Vector3.UP * 0.10
				var beam_b := (pl if s_sign < 0.0 else pr) - Vector3.UP * 0.10
				b.pole(beam_a, beam_b, 0.095, 0.095, beam_col, 6)
		if i % 3 == 0 or i == segs:
			for s_sign in [-1.0, 1.0]:
				var post_p := pl if s_sign < 0.0 else pr
				b.pole(post_p - Vector3.UP * 0.35, post_p + Vector3.UP * 0.84, 0.085, 0.078, beam_col, 7)
				b.pole(post_p + Vector3.UP * 0.80, post_p + Vector3.UP * 0.89, 0.105, 0.095, rail_col, 7)
		prev_l = pl
		prev_r = pr

static func _add_marble_stairway(
	b: Batch,
	col_body: StaticBody3D,
	spec: Dictionary,
	start_xz: Vector2,
	end_xz: Vector2,
	width: float,
	steps: int
) -> void:
	var y0 := ArchipelagoDataScript.outer_surface_y(spec, start_xz.x, start_xz.y) - 0.08
	var y1 := ArchipelagoDataScript.outer_surface_y(spec, end_xz.x, end_xz.y) + 0.06
	var p0 := Vector3(start_xz.x, y0, start_xz.y)
	var p1 := Vector3(end_xz.x, y1, end_xz.y)
	var span := p1 - p0
	var horiz := Vector3(span.x, 0.0, span.z)
	var fwd := horiz.normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	var step_depth := horiz.length() / float(steps)
	var step_rise := (y1 - y0) / float(steps)
	var flat_basis := Basis(side, Vector3.UP, fwd)

	for i in range(steps):
		var t := (float(i) + 0.5) / float(steps)
		var sc := p0.lerp(p1, t)
		b.box(sc - Vector3.UP * (step_rise * 0.4), Vector3(width, step_rise + 0.55, step_depth + 0.08), MARBLE if i % 2 == 0 else MARBLE_SHADE, flat_basis)

	# Low flanking marble balustrade curbs along both edges of the stairway
	var slope_fwd := span.normalized()
	var slope_up := side.cross(slope_fwd).normalized()
	var slope_basis := Basis(side, slope_up, slope_fwd)
	var mid := p0.lerp(p1, 0.5)
	for s_sign: float in [-1.0, 1.0]:
		var off := side * (s_sign * (width * 0.5 + 0.22))
		b.box(mid + off + Vector3.UP * 0.42, Vector3(0.36, 0.82, span.length() + 0.4), MARBLE, slope_basis)
		for ep in [p0, p1]:
			b.box(ep + off + Vector3.UP * 0.55, Vector3(0.54, 1.10, 0.54), MARBLE_SHADE, flat_basis)

	# Smooth walkable ramp collider so the postman glides smoothly up the marble steps!
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 0.35, span.length() + 0.4)
	col.shape = shape
	col.transform = Transform3D(slope_basis, mid - slope_up * 0.14)
	col_body.add_child(col)

static func _add_timber_fence(
	b: Batch,
	spec: Dictionary,
	pts: Array,
	post_col: Color,
	rail_col: Color,
	col_body: StaticBody3D
) -> void:
	for seg_i in range(pts.size() - 1):
		var a: Vector2 = pts[seg_i]
		var c: Vector2 = pts[seg_i + 1]
		var count := maxi(2, ceili(a.distance_to(c) / 1.45))
		var prev := Vector3.ZERO
		for i in range(count + 1):
			var xy := a.lerp(c, float(i) / float(count))
			var p := Vector3(xy.x, ArchipelagoDataScript.outer_surface_y(spec, xy.x, xy.y), xy.y)
			b.pole(p - Vector3.UP * 0.45, p + Vector3.UP * 0.88, 0.075, 0.068, post_col, 6)
			if i > 0:
				for h in [0.30, 0.64]:
					b.pole(prev + Vector3.UP * h, p + Vector3.UP * h, 0.048, 0.048, rail_col, 5)
			prev = p
		var mid_xy := a.lerp(c, 0.5)
		var mid_y := ArchipelagoDataScript.outer_surface_y(spec, mid_xy.x, mid_xy.y)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.22, 0.90, a.distance_to(c))
		col.shape = shape
		var dir2 := (c - a).normalized()
		col.transform = Transform3D(Basis(Vector3.UP, atan2(dir2.x, dir2.y)), Vector3(mid_xy.x, mid_y + 0.45, mid_xy.y))
		col_body.add_child(col)

static func _add_rope_fence(
	b: Batch,
	spec: Dictionary,
	pts: Array,
	post_col: Color,
	rope_col: Color,
	col_body: StaticBody3D
) -> void:
	for seg_i in range(pts.size() - 1):
		var a: Vector2 = pts[seg_i]
		var c: Vector2 = pts[seg_i + 1]
		var count := maxi(2, ceili(a.distance_to(c) / 2.2))
		var prev := Vector3.ZERO
		for i in range(count + 1):
			var xy := a.lerp(c, float(i) / float(count))
			var p := Vector3(xy.x, ArchipelagoDataScript.outer_surface_y(spec, xy.x, xy.y), xy.y)
			b.pole(p - Vector3.UP * 0.45, p + Vector3.UP * 0.96, 0.095, 0.085, post_col, 7)
			b.pole(p + Vector3.UP * 0.92, p + Vector3.UP * 1.00, 0.11, 0.09, RED_LACQUER, 7)
			if i > 0:
				var last_r := prev + Vector3.UP * 0.72
				for s in range(1, 7):
					var t := float(s) / 6.0
					var next_r := prev.lerp(p, t) + Vector3.UP * (0.72 - 0.18 * sin(t * PI))
					b.pole(last_r, next_r, 0.032, 0.032, rope_col, 5)
					last_r = next_r
			prev = p
		var mid_xy := a.lerp(c, 0.5)
		var mid_y := ArchipelagoDataScript.outer_surface_y(spec, mid_xy.x, mid_xy.y)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.24, 0.95, a.distance_to(c))
		col.shape = shape
		var dir2 := (c - a).normalized()
		col.transform = Transform3D(Basis(Vector3.UP, atan2(dir2.x, dir2.y)), Vector3(mid_xy.x, mid_y + 0.48, mid_xy.y))
		col_body.add_child(col)

static func _add_bamboo_screen(
	b: Batch,
	spec: Dictionary,
	pts: Array,
	col_body: StaticBody3D
) -> void:
	for seg_i in range(pts.size() - 1):
		var a: Vector2 = pts[seg_i]
		var c: Vector2 = pts[seg_i + 1]
		var dist := a.distance_to(c)
		var poles := maxi(6, ceili(dist / 0.34))
		for i in range(poles + 1):
			var t := float(i) / float(poles)
			var xy := a.lerp(c, t)
			var py := ArchipelagoDataScript.outer_surface_y(spec, xy.x, xy.y)
			var h := 1.48 if i % 4 == 0 else 1.38
			var col := BAMBOO if i % 3 != 0 else BAMBOO_DRY
			b.pole(Vector3(xy.x, py - 0.55, xy.y), Vector3(xy.x, py + h, xy.y), 0.055, 0.050, col, 6)
		# Segment horizontal bamboo cross-rails along terrain contour so rails never detach on curved slopes
		var rail_steps := maxi(3, ceili(dist / 1.15))
		var prev_rail := Vector3(a.x, ArchipelagoDataScript.outer_surface_y(spec, a.x, a.y), a.y)
		for rs in range(1, rail_steps + 1):
			var rxy := a.lerp(c, float(rs) / float(rail_steps))
			var next_rail := Vector3(rxy.x, ArchipelagoDataScript.outer_surface_y(spec, rxy.x, rxy.y), rxy.y)
			for rh in [0.42, 1.16]:
				b.pole(prev_rail + Vector3.UP * rh, next_rail + Vector3.UP * rh, 0.06, 0.06, OAK, 6)
			prev_rail = next_rail
		var mid_xy := a.lerp(c, 0.5)
		var mid_y := ArchipelagoDataScript.outer_surface_y(spec, mid_xy.x, mid_xy.y)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.24, 1.45, dist)
		col.shape = shape
		var dir2 := (c - a).normalized()
		col.transform = Transform3D(Basis(Vector3.UP, atan2(dir2.x, dir2.y)), Vector3(mid_xy.x, mid_y + 0.72, mid_xy.y))
		col_body.add_child(col)

static func _add_stepping_stones(
	b: Batch,
	spec: Dictionary,
	chain: Array,
	col_a: Color,
	col_b: Color,
	spacing: float
) -> void:
	var step_idx := 0
	var eps := 0.28
	for seg_i in range(chain.size() - 1):
		var a: Vector2 = chain[seg_i]
		var c: Vector2 = chain[seg_i + 1]
		var count := maxi(1, floori(a.distance_to(c) / spacing))
		var axis := (c - a).normalized()
		var perp := axis.orthogonal()
		for j in range(count):
			var xy := a.lerp(c, (float(j) + 0.5) / float(count)) + perp * ((0.22 if step_idx % 2 == 0 else -0.22))
			var py := ArchipelagoDataScript.outer_surface_y(spec, xy.x, xy.y)
			# Align each flat stepping stone cleanly to local terrain slope normal so corners never hover
			var gx := (ArchipelagoDataScript.outer_surface_y(spec, xy.x + eps, xy.y) - ArchipelagoDataScript.outer_surface_y(spec, xy.x - eps, xy.y)) / (2.0 * eps)
			var gz := (ArchipelagoDataScript.outer_surface_y(spec, xy.x, xy.y + eps) - ArchipelagoDataScript.outer_surface_y(spec, xy.x, xy.y - eps)) / (2.0 * eps)
			var up_n := Vector3(-gx, 1.0, -gz).normalized()
			var yaw := atan2(axis.x, axis.y) + (0.18 if step_idx % 2 == 0 else -0.15)
			var raw_fwd := Vector3(sin(yaw), 0.0, cos(yaw))
			var right_v := up_n.cross(raw_fwd).normalized()
			var fwd_v := right_v.cross(up_n).normalized()
			var stone_basis := Basis(right_v, up_n, fwd_v)
			var sz := Vector3(0.76 + 0.14 * float(step_idx % 3), 0.32, 0.58 + 0.10 * float((step_idx + 1) % 2))
			b.box(Vector3(xy.x, py, xy.y) - up_n * 0.12, sz, col_a if step_idx % 2 == 0 else col_b, stone_basis)
			step_idx += 1

static func _add_lantern_posts(
	b: Batch,
	parent: Node3D,
	spec: Dictionary,
	pts: Array,
	night_fixtures: Array[Dictionary],
	post_col: Color,
	cap_col: Color
) -> void:
	for i in range(pts.size()):
		var xy: Vector2 = pts[i]
		var py := ArchipelagoDataScript.outer_surface_y(spec, xy.x, xy.y)
		var base := Vector3(xy.x, py, xy.y)
		var arm_dir := Vector3(cos(float(i) * 1.3), 0.0, sin(float(i) * 1.3)).normalized()
		b.pole(base - Vector3.UP * 0.45, base + Vector3.UP * 2.55, 0.085, 0.068, post_col, 7)
		b.pole(base + Vector3.UP * 2.42, base + Vector3.UP * 2.48 + arm_dir * 0.58, 0.048, 0.042, cap_col, 6)
		var tip := base + Vector3.UP * 2.42 + arm_dir * 0.52
		b.box(tip - Vector3.UP * 0.08, Vector3(0.32, 0.09, 0.32), cap_col)
		b.box(tip - Vector3.UP * 0.44, Vector3(0.24, 0.06, 0.24), cap_col)
		NightLightsScript.add_glow_fixture(
			parent,
			tip - Vector3.UP * 0.26,
			0.11,
			0.88,
			Color("d6d2c4"),
			Color("ffec9e") * 1.42,
			Color(1.0, 0.74, 0.30, 1.0),
			0.92,
			night_fixtures,
			"OuterLamp_%d" % i,
			11.5,
			1.95
		)

static func _add_wind_pennants(b: Batch, spec: Dictionary, items: Array) -> void:
	for item in items:
		var xy: Vector2 = item["pos"]
		var yaw: float = float(item["yaw"])
		var flag_col: Color = item["col"]
		var py := ArchipelagoDataScript.outer_surface_y(spec, xy.x, xy.y)
		var base := Vector3(xy.x, py, xy.y)
		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		b.pole(base - Vector3.UP * 0.45, base + Vector3.UP * 2.35, 0.055, 0.042, BEAM, 6)
		b.pole(base + Vector3.UP * 2.34, base + Vector3.UP * 2.46, 0.082, 0.062, PINE, 6)
		var top := base + Vector3.UP * 2.24
		b.triangle(top, top + dir * 0.96 - Vector3.UP * 0.14, top - Vector3.UP * 0.46, flag_col)
		b.triangle(top - Vector3.UP * 0.08, top + dir * 0.62 - Vector3.UP * 0.18, top - Vector3.UP * 0.34, Color("fff4d4"))

static func _add_cargo_cluster(b: Batch, detail: Node3D, spec: Dictionary, xy: Vector2, yaw: float) -> void:
	var cargo_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/harbor_cargo_cluster.glb", 0.92, Color(0.52, 0.68, 0.84))
	if cargo_glb:
		var cy := ArchipelagoDataScript.outer_surface_y(spec, xy.x, xy.y) - 0.06
		cargo_glb.name = "HarborCargoCluster"
		cargo_glb.position = Vector3(xy.x, cy, xy.y)
		cargo_glb.rotation.y = yaw
		ModelStyleHelper.apply_distance_cull(cargo_glb, 95.0)
		detail.add_child(cargo_glb)
		return

	var rot := Basis(Vector3.UP, yaw)
	# Independently ground every crate, barrel, and sack against local terrain height & embed base cleanly
	var c1_off := rot * Vector3(-0.42, 0.0, 0.0)
	var c1_y := ArchipelagoDataScript.outer_surface_y(spec, xy.x + c1_off.x, xy.y + c1_off.z) - 0.08
	var c1_p := Vector3(xy.x + c1_off.x, c1_y, xy.y + c1_off.z)
	b.box(c1_p + Vector3.UP * 0.34, Vector3(0.74, 0.72, 0.64), PINE, rot)
	b.box(c1_p + Vector3.UP * 0.88 + rot * Vector3(0.04, 0.0, 0.04), Vector3(0.48, 0.42, 0.48), OAK, Basis(Vector3.UP, yaw + 0.25))

	var bar_off := rot * Vector3(0.44, 0.0, 0.12)
	var bar_y := ArchipelagoDataScript.outer_surface_y(spec, xy.x + bar_off.x, xy.y + bar_off.z) - 0.10
	var bar_p := Vector3(xy.x + bar_off.x, bar_y, xy.y + bar_off.z)
	b.pole(bar_p - Vector3.UP * 0.08, bar_p + Vector3.UP * 0.82, 0.30, 0.28, OAK, 10)
	for bh in [0.18, 0.62]:
		b.pole(bar_p + Vector3.UP * bh, bar_p + Vector3.UP * (bh + 0.05), 0.31, 0.31, IRON, 10)

	var sack_off := rot * Vector3(0.10, 0.0, -0.52)
	var sack_y := ArchipelagoDataScript.outer_surface_y(spec, xy.x + sack_off.x, xy.y + sack_off.z) - 0.08
	var sack_p := Vector3(xy.x + sack_off.x, sack_y + 0.24, xy.y + sack_off.z)
	b.box(sack_p, Vector3(0.56, 0.52, 0.44), Color("ede2c8"), Basis(Vector3.UP, yaw - 0.3))

static func _add_coastal_overlook_deck(
	b_sil: Batch,
	b_det: Batch,
	col_body: StaticBody3D,
	spec: Dictionary,
	center: Vector2,
	yaw: float
) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var y_c := ArchipelagoDataScript.outer_surface_y(spec, center.x, center.y)
	# Seat deck level with uphill side so entry is flush while downhill side rests on sturdy cliff pilings
	var max_y := y_c
	for dx in [-1.5, 1.5]:
		for dz in [-1.2, 1.2]:
			var wp := rot * Vector3(dx, 0.0, dz)
			max_y = maxf(max_y, ArchipelagoDataScript.outer_surface_y(spec, center.x + wp.x, center.y + wp.z))
	var deck_y := max_y + 0.14
	var origin := Vector3(center.x, deck_y, center.y)
	var w := 3.4
	var d := 2.6

	# Timber plank deck & cross joists
	for i in range(9):
		var tz := lerpf(-d * 0.46, d * 0.46, float(i) / 8.0)
		var pcol := PINE.lerp(OAK, 0.16 + 0.10 * float(i % 2))
		b_sil.box(origin + rot * Vector3(0.0, -0.06, tz), Vector3(w, 0.11, 0.27), pcol, rot)
	for sx in [-w * 0.42, w * 0.42]:
		b_sil.box(origin + rot * Vector3(sx, -0.17, 0.0), Vector3(0.14, 0.14, d), BEAM, rot)

	# 4 sturdy timber pilings anchored deep below the sloped coastal hillside
	for sx in [-w * 0.44, w * 0.44]:
		for sz in [-d * 0.42, d * 0.42]:
			var off := rot * Vector3(sx, 0.0, sz)
			var gx := center.x + off.x
			var gz := center.y + off.z
			var gy := ArchipelagoDataScript.outer_surface_y(spec, gx, gz)
			b_sil.pole(Vector3(gx, gy - 1.25, gz), Vector3(gx, deck_y - 0.08, gz), 0.12, 0.105, OAK, 7)

	# Whitewashed maritime railings around 3 seaward edges (leave uphill -X entry open)
	var rail_pts: Array[Vector3] = [
		Vector3(-w * 0.46, 0.0, -d * 0.46),
		Vector3(w * 0.46, 0.0, -d * 0.46),
		Vector3(w * 0.46, 0.0, d * 0.46),
		Vector3(-w * 0.46, 0.0, d * 0.46),
	]
	for i in range(rail_pts.size()):
		var p: Vector3 = origin + rot * rail_pts[i]
		b_sil.pole(p - Vector3.UP * 0.12, p + Vector3.UP * 0.94, 0.075, 0.068, WHITEWASH, 7)
		b_sil.pole(p + Vector3.UP * 0.91, p + Vector3.UP * 0.99, 0.09, 0.072, RED_LACQUER, 7)
		if i < rail_pts.size() - 1:
			var np: Vector3 = origin + rot * rail_pts[i + 1]
			b_sil.pole(p + Vector3.UP * 0.84, np + Vector3.UP * 0.84, 0.048, 0.048, WHITEWASH, 6)
			b_det.pole(p + Vector3.UP * 0.46, np + Vector3.UP * 0.46, 0.028, 0.028, ROPE, 5)

	# Brass coastal spyglass stand on the seaward edge
	var sp := origin + rot * Vector3(w * 0.30, 0.0, 0.0)
	b_det.pole(sp, sp + Vector3.UP * 1.18, 0.075, 0.055, BEAM, 7)
	b_det.pole(sp + Vector3.UP * 1.18 + rot * Vector3(-0.22, -0.04, 0.0), sp + Vector3.UP * 1.26 + rot * Vector3(0.46, 0.08, 0.0), 0.055, 0.085, BRASS, 8)

	# Walkable deck collider
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w, 0.24, d)
	col.shape = shape
	col.transform = Transform3D(rot, origin - Vector3.UP * 0.12)
	col_body.add_child(col)

static func _add_fishing_net_rack(b: Batch, spec: Dictionary, center: Vector2, yaw: float) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var span := 1.45
	var p_l := center + Vector2((rot * Vector3(-span, 0, 0)).x, (rot * Vector3(-span, 0, 0)).z)
	var p_r := center + Vector2((rot * Vector3(span, 0, 0)).x, (rot * Vector3(span, 0, 0)).z)
	var yl := ArchipelagoDataScript.outer_surface_y(spec, p_l.x, p_l.y)
	var yr := ArchipelagoDataScript.outer_surface_y(spec, p_r.x, p_r.y)
	var top_y := maxf(yl, yr) + 2.05
	var top_l := Vector3(p_l.x, top_y, p_l.y)
	var top_r := Vector3(p_r.x, top_y, p_r.y)
	# Twin weathered oak A-frames embedded cleanly into coastal turf
	for side_end in [[p_l, yl, top_l], [p_r, yr, top_r]]:
		var ep: Vector2 = side_end[0]
		var ey: float = side_end[1]
		var etop: Vector3 = side_end[2]
		for fz in [-0.52, 0.52]:
			var off := rot * Vector3(0.0, 0.0, fz)
			var fy := ArchipelagoDataScript.outer_surface_y(spec, ep.x + off.x, ep.y + off.z)
			b.pole(Vector3(ep.x + off.x, fy - 0.35, ep.y + off.z), etop, 0.072, 0.058, OAK, 6)
	b.pole(top_l - (top_r - top_l).normalized() * 0.22, top_r + (top_r - top_l).normalized() * 0.22, 0.068, 0.068, PINE, 6)
	# Draped sunlit coastal fishing net panels + cork/terracotta buoys
	var net_col := Color("4e8fa6")
	var net_hi := Color("76b2c2")
	for k in range(5):
		var t0 := lerpf(0.08, 0.92, float(k) / 5.0)
		var t1 := lerpf(0.08, 0.92, float(k + 1) / 5.0)
		var a := top_l.lerp(top_r, t0)
		var c := top_l.lerp(top_r, t1)
		var drop := 1.12 + 0.16 * sin(float(k) * 1.4)
		var sway := rot * Vector3(0.0, 0.0, 0.28 + 0.08 * sin(float(k) * 2.1))
		b.quad(a, c, c - Vector3.UP * drop + sway, a - Vector3.UP * drop + sway, net_col if k % 2 == 0 else net_hi)
		b.quad(a, c, c - Vector3.UP * (drop * 0.82) - sway * 0.7, a - Vector3.UP * (drop * 0.82) - sway * 0.7, net_hi)
		b.pole(a - Vector3.UP * 0.06, a + Vector3.UP * 0.06, 0.09, 0.09, RED_LACQUER if k % 2 == 0 else ROPE, 6)

static func _add_dry_stone_wall(b: Batch, spec: Dictionary, pts: Array) -> void:
	for seg_i in range(pts.size() - 1):
		var a: Vector2 = pts[seg_i]
		var c: Vector2 = pts[seg_i + 1]
		var steps := maxi(3, ceili(a.distance_to(c) / 0.85))
		var axis := (c - a).normalized()
		var yaw := atan2(axis.x, axis.y)
		var rot := Basis(Vector3.UP, yaw)
		for i in range(steps):
			var xy := a.lerp(c, (float(i) + 0.5) / float(steps))
			var py := ArchipelagoDataScript.outer_surface_y(spec, xy.x, xy.y)
			var wall_col := Color("cdd3d9") if i % 2 == 0 else Color("b6c0ca")
			b.box(Vector3(xy.x, py + 0.12, xy.y), Vector3(0.46, 1.18, 0.88), wall_col, rot)
			b.box(Vector3(xy.x, py + 0.74, xy.y), Vector3(0.54, 0.12, 0.92), Color("e4ddd0") if i % 2 == 0 else Color("6ea962"), rot)

static func _add_fallen_column(b: Batch, spec: Dictionary, center: Vector2, yaw: float, length: float) -> void:
	var dir := Vector2(cos(yaw), sin(yaw))
	var p0 := center - dir * (length * 0.45)
	var p1 := center + dir * (length * 0.45)
	var y0 := ArchipelagoDataScript.outer_surface_y(spec, p0.x, p0.y)
	var y1 := ArchipelagoDataScript.outer_surface_y(spec, p1.x, p1.y)
	# Standing broken pedestal stump + fallen fluted marble shaft resting flush along hillside slope
	var stump_p := center - dir * (length * 0.78)
	var sy := ArchipelagoDataScript.outer_surface_y(spec, stump_p.x, stump_p.y)
	var rot := Basis(Vector3.UP, -yaw)
	b.box(Vector3(stump_p.x, sy + 0.12, stump_p.y), Vector3(1.18, 0.82, 1.18), MARBLE_SHADE, rot)
	b.pole(Vector3(stump_p.x, sy + 0.45, stump_p.y), Vector3(stump_p.x, sy + 1.48, stump_p.y), 0.42, 0.39, MARBLE, 10)
	b.pole(Vector3(p0.x, y0 + 0.24, p0.y), Vector3(p1.x, y1 + 0.24, p1.y), 0.40, 0.37, MARBLE, 10)
	# Separate rolled marble drum beside the shaft
	var drum_p := center + Vector2(-dir.y, dir.x) * 0.95
	var dy := ArchipelagoDataScript.outer_surface_y(spec, drum_p.x, drum_p.y)
	b.pole(Vector3(drum_p.x, dy - 0.12, drum_p.y), Vector3(drum_p.x, dy + 0.62, drum_p.y), 0.40, 0.38, MARBLE_SHADE, 10)

static func _add_star_terrace_wall(b: Batch, spec: Dictionary, radius: float, ang_start: float, ang_end: float) -> void:
	var segs := 6
	for i in range(segs):
		var a0 := lerpf(ang_start, ang_end, float(i) / float(segs))
		var a1 := lerpf(ang_start, ang_end, float(i + 1) / float(segs))
		var am := (a0 + a1) * 0.5
		var p0 := Vector2(cos(a0) * radius, sin(a0) * radius)
		var p1 := Vector2(cos(a1) * radius, sin(a1) * radius)
		var pm := Vector2(cos(am) * radius, sin(am) * radius)
		var ym := ArchipelagoDataScript.outer_surface_y(spec, pm.x, pm.y)
		var seg_len := p0.distance_to(p1) + 0.12
		var tan2 := (p1 - p0).normalized()
		var rot := Basis(Vector3.UP, atan2(tan2.x, tan2.y))
		var wall_h := 0.82 if i % 2 == 0 else 0.64
		b.box(Vector3(pm.x, ym + wall_h * 0.5 - 0.30, pm.y), Vector3(0.44, wall_h + 0.62, seg_len), MARBLE if i % 2 == 0 else MARBLE_SHADE, rot)
		# Brass starlight inlaid cornice strip along top of low ruin wall
		b.box(Vector3(pm.x, ym + wall_h + 0.03, pm.y), Vector3(0.50, 0.08, seg_len * 0.96), BRASS if i % 3 == 0 else MARBLE, rot)
		if i == 0 or i == segs - 1:
			var ep := p0 if i == 0 else p1
			var ey := ArchipelagoDataScript.outer_surface_y(spec, ep.x, ep.y)
			b.box(Vector3(ep.x, ey + 0.38, ep.y), Vector3(0.66, 1.42, 0.66), MARBLE_SHADE, rot)

static func _add_starlight_planter(b_stone: Batch, b_glow: Batch, spec: Dictionary, center: Vector2) -> void:
	var py := ArchipelagoDataScript.outer_surface_y(spec, center.x, center.y)
	var origin := Vector3(center.x, py, center.y)
	# Octagonal pale-marble raised planter curb + mossy soil bed embedded cleanly below terrain
	b_stone.pole(origin - Vector3.UP * 0.45, origin + Vector3.UP * 0.44, 1.24, 1.18, MARBLE, 8)
	b_stone.pole(origin + Vector3.UP * 0.36, origin + Vector3.UP * 0.48, 1.02, 0.98, Color("3f6e59"), 8)
	b_stone.pole(origin + Vector3.UP * 0.42, origin + Vector3.UP * 0.49, 1.28, 1.26, BRASS, 8)
	# Softly luminous sky-cyan star-blossom buds nestled in the planter
	for k in range(6):
		var a := float(k) * TAU / 6.0
		var r := 0.56 if k % 2 == 0 else 0.34
		var bp := origin + Vector3(cos(a) * r, 0.48, sin(a) * r)
		b_stone.pole(bp, bp + Vector3.UP * 0.36, 0.035, 0.022, Color("5ea88a"), 5)
		b_glow.pole(bp + Vector3.UP * 0.32, bp + Vector3.UP * 0.50, 0.095, 0.045, Color("b8f0ff") if k % 2 == 0 else Color("fff2b8"), 6)

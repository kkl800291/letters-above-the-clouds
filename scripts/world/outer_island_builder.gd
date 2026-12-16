extends RefCounted
class_name OuterIslandBuilder

## Builds high-craft, low-draw-call Ghibli-styled theme islands and framing floating outcrops
## for the expanded 680m+ Cloud Mail Archipelago.
## Every outer island splits geometry into:
##   - SilhouetteRoot: terrain + collider + underside spire + landmark + jetty + beacon (always visible for open-world skyline)
##   - DistantGrove: low-poly branches and crowns when DetailRoot is hidden
##   - DetailRoot: multi-layered groves, flowers, props, mist, interactable letter spot (distance-streamed LOD)

const Batch := preload("res://scripts/scenery/paint_batch.gd")
const SkyDetails := preload("res://scripts/scenery/sky_details.gd")
const ArchipelagoCopy := preload("res://scripts/story/archipelago_copy.gd")
const ArchipelagoData := preload("res://scripts/world/archipelago_data.gd")
const OuterIslandCraftScript := preload("res://scripts/world/outer_island_craft.gd")
const DockCraft := preload("res://scripts/world/dock_craft.gd")
const NightLightsScript := preload("res://scripts/world/night_lights.gd")
const ViewObstacle := preload("res://scripts/scenery/view_obstacle.gd")
const HOTSPRING_STEAM_SHADER := preload("res://shaders/hotspring_steam.gdshader")

const HOTSPRING_POOLS: Array[Vector3] = [
	Vector3(-4.0, -5.0, 5.2),
	Vector3(5.5, 1.5, 6.2),
	Vector3(10.0, 10.0, 5.0),
]
const HOTSPRING_POOL_WATER_OFFSETS: Array[float] = [0.48, 0.38, 0.38]
const HOTSPRING_POOL_WATER_RAD_SCALE: Array[float] = [0.80, 0.78, 0.80]

static func hotspring_pool_water_y(spec: Dictionary, idx: int) -> float:
	var p: Vector3 = HOTSPRING_POOLS[idx]
	return ArchipelagoData.outer_surface_y(spec, p.x, p.y) + HOTSPRING_POOL_WATER_OFFSETS[idx]

static func build_outer_island(
	parent: Node3D,
	spec: Dictionary,
	shared_mats: Dictionary,
	water_shader: Shader
) -> Dictionary:
	var id: StringName = spec["id"]
	var key: String = spec["key"]
	var center: Vector3 = spec["center"]
	var theme: String = spec["theme"]

	var root := Node3D.new()
	root.name = "OuterIsland_" + key.capitalize()
	root.position = center
	parent.add_child(root)

	var silhouette := Node3D.new()
	silhouette.name = "SilhouetteRoot"
	root.add_child(silhouette)

	var detail := Node3D.new()
	detail.name = "DetailRoot"
	detail.visible = false
	root.add_child(detail)
	var distant_grove := Node3D.new()
	distant_grove.name = "DistantGrove"
	silhouette.add_child(distant_grove)

	# 1. One planting layout drives both tree resolutions and the ground beneath them.
	var roots := _build_island_flora(detail, distant_grove, silhouette, spec)
	_build_terrain(silhouette, detail, spec, shared_mats["turf"], roots)

	# 2. Floating rock spire underside + soft cloud skirt beneath island
	_build_underside(silhouette, spec, shared_mats["stone"])

	# 3. Theme-specific grand landmark, animated parts, night lamps, and walkable spot
	var anim_handles := {
		"beacon_beam": null,
		"waterwheel": null,
		"astrolabe_outer": null,
		"astrolabe_inner": null,
		"night_glow_mats": [] as Array[StandardMaterial3D],
		"night_fixtures": [] as Array[Dictionary],
		"night_buildings": [] as Array[ShaderMaterial],
		"hotspring_steam_mats": [] as Array[ShaderMaterial],
		"ambient_critters": [] as Array[Dictionary],
		"obstacles": [] as Array[ViewObstacle],
		"seagulls": [] as Array[Dictionary],
	}
	var letter_local := Vector3.ZERO
	if theme == "lighthouse":
		letter_local = _build_lighthouse_theme(silhouette, detail, spec, shared_mats, anim_handles)
	elif theme == "terraces":
		letter_local = _build_terraces_theme(silhouette, detail, spec, shared_mats, water_shader, anim_handles)
	elif theme == "hotspring":
		letter_local = _build_hotspring_theme(silhouette, detail, spec, shared_mats, water_shader, anim_handles)
	else:
		letter_local = _build_observatory_theme(silhouette, detail, spec, shared_mats, anim_handles)

	# 3b. Handcrafted village woodwork, bridges, stairways, coastal fences, lanterns & living sky gulls
	OuterIslandCraftScript.build_island_craft(silhouette, detail, spec, shared_mats["stone"], anim_handles)
	if theme in ["lighthouse", "terraces"]:
		_build_island_seagulls(silhouette, spec, anim_handles)

	# 4. Walkable Airship Jetty + warm mooring beacon
	var dock_info := _build_jetty(silhouette, spec, shared_mats, anim_handles)

	# 4b. Move all outer island OmniLight3D nodes into DetailRoot so distant islands cull
	#     34 far point lights cleanly while preserving distant halo glow billboards on SilhouetteRoot.
	_reparent_outer_omnis_to_detail(root, detail, anim_handles["night_fixtures"])

	# 5. Archipelago interactable letter + commemorative stamp point (uses archipelago_interactables group)
	var spot := _build_letter_spot(detail, key, letter_local, shared_mats["stone"])

	return {
		"id": id,
		"key": key,
		"name": ArchipelagoCopy.ISLANDS[key]["place"],
		"root": root,
		"silhouette": silhouette,
		"detail": detail,
		"distant_grove": distant_grove,
		"center": center,
		"spec": spec,
		"dock": dock_info,
		"spot": spot,
		"anim": anim_handles,
		"obstacles": anim_handles["obstacles"],
		"detail_visible": false,
	}

static func build_outer_island_staged(
	parent: Node3D,
	spec: Dictionary,
	shared_mats: Dictionary,
	water_shader: Shader,
	tree: SceneTree
) -> Dictionary:
	var id: StringName = spec["id"]
	var key: String = spec["key"]
	var center: Vector3 = spec["center"]
	var theme: String = spec["theme"]

	var root := Node3D.new()
	root.name = "OuterIsland_" + key.capitalize()
	root.position = center
	parent.add_child(root)

	var silhouette := Node3D.new()
	silhouette.name = "SilhouetteRoot"
	root.add_child(silhouette)

	var detail := Node3D.new()
	detail.name = "DetailRoot"
	detail.visible = false
	root.add_child(detail)
	var distant_grove := Node3D.new()
	distant_grove.name = "DistantGrove"
	silhouette.add_child(distant_grove)

	var roots := _build_island_flora(detail, distant_grove, silhouette, spec)
	if tree:
		await tree.process_frame
		if not is_instance_valid(root):
			return {}

	await _build_terrain_staged(silhouette, detail, spec, shared_mats["turf"], roots, tree)
	if not is_instance_valid(root):
		return {}

	_build_underside(silhouette, spec, shared_mats["stone"])
	if tree:
		await tree.process_frame
		if not is_instance_valid(root):
			return {}

	var anim_handles := {
		"beacon_beam": null,
		"waterwheel": null,
		"astrolabe_outer": null,
		"astrolabe_inner": null,
		"night_glow_mats": [] as Array[StandardMaterial3D],
		"night_fixtures": [] as Array[Dictionary],
		"night_buildings": [] as Array[ShaderMaterial],
		"hotspring_steam_mats": [] as Array[ShaderMaterial],
		"ambient_critters": [] as Array[Dictionary],
		"obstacles": [] as Array[ViewObstacle],
		"seagulls": [] as Array[Dictionary],
	}
	var letter_local := Vector3.ZERO
	if theme == "lighthouse":
		letter_local = _build_lighthouse_theme(silhouette, detail, spec, shared_mats, anim_handles)
	elif theme == "terraces":
		letter_local = _build_terraces_theme(silhouette, detail, spec, shared_mats, water_shader, anim_handles)
	elif theme == "hotspring":
		letter_local = _build_hotspring_theme(silhouette, detail, spec, shared_mats, water_shader, anim_handles)
	else:
		letter_local = _build_observatory_theme(silhouette, detail, spec, shared_mats, anim_handles)
	if tree:
		await tree.process_frame
		if not is_instance_valid(root):
			return {}

	OuterIslandCraftScript.build_island_craft(silhouette, detail, spec, shared_mats["stone"], anim_handles)
	if theme in ["lighthouse", "terraces"]:
		_build_island_seagulls(silhouette, spec, anim_handles)
	var dock_info := _build_jetty(silhouette, spec, shared_mats, anim_handles)
	_reparent_outer_omnis_to_detail(root, detail, anim_handles["night_fixtures"])
	var spot := _build_letter_spot(detail, key, letter_local, shared_mats["stone"])

	return {
		"id": id,
		"key": key,
		"name": ArchipelagoCopy.ISLANDS[key]["place"],
		"root": root,
		"silhouette": silhouette,
		"detail": detail,
		"distant_grove": distant_grove,
		"center": center,
		"spec": spec,
		"dock": dock_info,
		"spot": spot,
		"anim": anim_handles,
		"obstacles": anim_handles["obstacles"],
		"detail_visible": false,
	}

static func _add_outcrop_landmark(b: Batch, rock: Node3D, o: Dictionary, idx: int, water_shader: Shader) -> Vector2:
	var rx: float = o["rx"]
	var rz: float = o["rz"]
	var h: float = o["h"]
	var lm: String = str(o.get("landmark", ""))
	var oak := Color("8d5c3e")
	var pine := Color("d9a675")
	var stone_l := Color("dce1e6")
	var stone_d := Color("9aa6b2")
	var moss := Color("63a95f")
	var red := Color("d94e3d")
	var white := Color("faf4e6")
	var brass := Color("e2b859")
	var center := Vector2.ZERO

	if lm == "wind_post":
		# Wind-watcher timber signal post with fluttering red-and-white maritime flag + stone cairn facing Meadow dock
		center = Vector2(rx * 0.24, -rz * 0.08)
		var py := ArchipelagoData.outcrop_top_y(center.x, center.y, rx, rz, h, idx)
		var base := Vector3(center.x, py, center.y)
		b.pole(base - Vector3.UP * 0.45, base + Vector3.UP * 3.85, 0.13, 0.09, oak, 7)
		b.pole(base + Vector3.UP * 3.82, base + Vector3.UP * 4.02, 0.13, 0.05, brass, 7)
		# Crossarm + crisp red & white pennant streaming toward the valley
		b.pole(base + Vector3.UP * 3.15 - Vector3(0.55, 0, 0), base + Vector3.UP * 3.15 + Vector3(0.55, 0, 0), 0.055, 0.055, pine, 6)
		var ftop := base + Vector3.UP * 3.72
		b.quad(ftop, ftop + Vector3(1.55, -0.14, 0.28), ftop + Vector3(1.42, -0.78, 0.26), ftop + Vector3(0.0, -0.68, 0.0), red)
		b.quad(ftop + Vector3(0.0, -0.22, 0.01), ftop + Vector3(1.48, -0.34, 0.28), ftop + Vector3(1.45, -0.56, 0.28), ftop + Vector3(0.0, -0.46, 0.01), white)
		# Stacked coastal stone cairn & wooden bollard beside the post
		for ci in range(3):
			var cpos := Vector2(center.x - 1.05 + float(ci) * 0.24, center.y + 0.65 - float(ci) * 0.16)
			var cy := ArchipelagoData.outcrop_top_y(cpos.x, cpos.y, rx, rz, h, idx)
			var rad := 0.48 - float(ci) * 0.10
			b.pole(Vector3(cpos.x, cy - 0.30, cpos.y), Vector3(cpos.x, cy + 0.42 + float(ci) * 0.26, cpos.y), rad, rad * 0.78, stone_l if ci % 2 == 0 else stone_d, 7)
	elif lm == "cascade_lantern":
		# Shimmering turquoise cascade spring pool feeding the waterfall + weathered mossy stone lantern
		center = Vector2(0.0, rz * 0.34)
		var py := ArchipelagoData.outcrop_top_y(center.x, center.y, rx, rz, h, idx)
		var pool_r := minf(rx, rz) * 0.24
		var water_y := py + 0.06
		for s in range(12):
			var a := float(s) * TAU / 12.0
			var sx := center.x + cos(a) * pool_r * 1.12
			var sz := center.y + sin(a) * pool_r * 1.12
			var sy := ArchipelagoData.outcrop_top_y(sx, sz, rx, rz, h, idx)
			b.pole(Vector3(sx, sy - 0.35, sz), Vector3(sx, maxf(sy, water_y) + 0.22, sz), 0.44, 0.32, stone_d if s % 2 == 0 else stone_l, 6)
		var disc := MeshInstance3D.new()
		disc.name = "OutcropSpringPool"
		var cm := CylinderMesh.new()
		cm.top_radius = pool_r
		cm.bottom_radius = pool_r
		cm.height = 0.06
		cm.radial_segments = 16
		disc.mesh = cm
		disc.position = Vector3(center.x, water_y, center.y)
		var wm := ShaderMaterial.new()
		wm.shader = water_shader
		disc.material_override = wm
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rock.add_child(disc)
		# Weathered stone lantern guarding the cascade pool
		var lx := center.x - pool_r - 0.85
		var lz := center.y - 0.55
		var ly := ArchipelagoData.outcrop_top_y(lx, lz, rx, rz, h, idx)
		var lb := Vector3(lx, ly, lz)
		b.box(lb - Vector3.UP * 0.05, Vector3(0.86, 0.56, 0.86), stone_d)
		b.pole(lb + Vector3.UP * 0.18, lb + Vector3.UP * 1.55, 0.24, 0.18, stone_l, 7)
		b.box(lb + Vector3.UP * 1.72, Vector3(0.54, 0.34, 0.54), Color("ffe69e"))
		b.box(lb + Vector3.UP * 2.02, Vector3(0.92, 0.22, 0.92), stone_d)
		b.pole(lb + Vector3.UP * 2.10, lb + Vector3.UP * 2.38, 0.20, 0.04, moss, 6)
	elif lm == "stone_arch":
		# Ancient mossy Laputa stone arch + miniature roadside stone shrine with warm vermilion roof
		center = Vector2(0.4, -0.3)
		var yaw := 0.52
		var axis := Vector2(cos(yaw), sin(yaw))
		var perp := Vector2(-axis.y, axis.x)
		var p_l := center - axis * 1.55
		var p_r := center + axis * 1.55
		var yl := ArchipelagoData.outcrop_top_y(p_l.x, p_l.y, rx, rz, h, idx)
		var yr := ArchipelagoData.outcrop_top_y(p_r.x, p_r.y, rx, rz, h, idx)
		var top_y := maxf(yl, yr) + 3.15
		var basis_arch := Basis(Vector3.UP, -yaw)
		b.box(Vector3(p_l.x, (yl - 0.45 + top_y) * 0.5, p_l.y), Vector3(0.68, top_y - yl + 0.45, 0.72), stone_l, basis_arch)
		b.box(Vector3(p_r.x, (yr - 0.45 + top_y) * 0.5, p_r.y), Vector3(0.68, top_y - yr + 0.45, 0.72), stone_l, basis_arch)
		b.box(Vector3(center.x, top_y + 0.22, center.y), Vector3(4.15, 0.56, 0.86), stone_d, basis_arch)
		b.box(Vector3(center.x, top_y + 0.54, center.y), Vector3(3.45, 0.16, 0.68), moss, basis_arch)
		# Tiny mossy shrine nestled beside the arch
		var sp := center + perp * 1.25
		var sy := ArchipelagoData.outcrop_top_y(sp.x, sp.y, rx, rz, h, idx)
		b.box(Vector3(sp.x, sy + 0.18, sp.y), Vector3(0.95, 0.88, 0.82), stone_d, basis_arch)
		b.box(Vector3(sp.x, sy + 0.92, sp.y), Vector3(0.76, 0.72, 0.68), white, basis_arch)
		b.box(Vector3(sp.x, sy + 1.38, sp.y), Vector3(1.18, 0.24, 1.05), red, basis_arch)
	elif lm == "pigeon_perch":
		# Sky-postman carrier pigeon timber roost & flutter ribbons + cascade spring pool
		center = Vector2(-0.5, rz * 0.22)
		var py := ArchipelagoData.outcrop_top_y(center.x, center.y, rx, rz, h, idx)
		var pb := Vector3(center.x, py, center.y)
		b.pole(pb - Vector3.UP * 0.45, pb + Vector3.UP * 3.45, 0.14, 0.10, oak, 7)
		b.box(pb + Vector3.UP * 3.10, Vector3(1.15, 0.82, 0.92), white)
		b.box(pb + Vector3.UP * 3.62, Vector3(1.48, 0.28, 1.22), Color("3c82a8"))
		b.pole(pb + Vector3(-1.05, 2.55, 0), pb + Vector3(1.05, 2.55, 0), 0.055, 0.055, pine, 6)
		b.triangle(pb + Vector3(0.95, 2.55, 0), pb + Vector3(1.85, 2.32, 0.22), pb + Vector3(0.95, 2.02, 0), Color("58b3d8"))
		# Crest pool feeding the south waterfall
		var pool_p := Vector2(0.2, rz * 0.44)
		var wpy := ArchipelagoData.outcrop_top_y(pool_p.x, pool_p.y, rx, rz, h, idx) + 0.06
		var pr := minf(rx, rz) * 0.20
		for s in range(10):
			var a := float(s) * TAU / 10.0
			var sx := pool_p.x + cos(a) * pr * 1.12
			var sz := pool_p.y + sin(a) * pr * 1.12
			var sy := ArchipelagoData.outcrop_top_y(sx, sz, rx, rz, h, idx)
			b.pole(Vector3(sx, sy - 0.35, sz), Vector3(sx, maxf(sy, wpy) + 0.20, sz), 0.40, 0.30, stone_d, 6)
		var disc := MeshInstance3D.new()
		disc.name = "OutcropSpringPool"
		var cm := CylinderMesh.new()
		cm.top_radius = pr
		cm.bottom_radius = pr
		cm.height = 0.06
		cm.radial_segments = 16
		disc.mesh = cm
		disc.position = Vector3(pool_p.x, wpy, pool_p.y)
		var wm := ShaderMaterial.new()
		wm.shader = water_shader
		disc.material_override = wm
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rock.add_child(disc)
	elif lm == "standing_stones":
		# Sunlit wind-carved standing monolith trio + slender brass wind-vane
		center = Vector2(-0.3, 0.2)
		var stones := [
			[Vector2(-1.15, -0.55), 2.85, 0.44, 0.14],
			[Vector2(1.05, -0.35), 2.35, 0.38, -0.18],
			[Vector2(0.05, 1.10), 1.95, 0.36, 0.10],
		]
		for st_s in stones:
			var sp: Vector2 = center + st_s[0]
			var sy := ArchipelagoData.outcrop_top_y(sp.x, sp.y, rx, rz, h, idx)
			var sh: float = st_s[1]
			var sr: float = st_s[2]
			var lean: float = st_s[3]
			b.pole(Vector3(sp.x, sy - 0.45, sp.y), Vector3(sp.x + lean, sy + sh, sp.y - lean * 0.5), sr, sr * 0.56, stone_l, 7)
		var cy := ArchipelagoData.outcrop_top_y(center.x, center.y, rx, rz, h, idx)
		var vb := Vector3(center.x, cy, center.y)
		b.pole(vb - Vector3.UP * 0.35, vb + Vector3.UP * 2.55, 0.06, 0.045, oak, 6)
		b.pole(vb + Vector3(-0.62, 2.48, 0), vb + Vector3(0.68, 2.48, 0), 0.032, 0.032, brass, 5)
		b.triangle(vb + Vector3(-0.62, 2.48, 0), vb + Vector3(-0.98, 2.66, 0), vb + Vector3(-0.98, 2.30, 0), brass)
	else: # mariner_cairn
		# Coastal limestone sky-mariner beacon cairn + bright terracotta flight-lane flag
		center = Vector2(rx * 0.16, -rz * 0.12)
		var cy := ArchipelagoData.outcrop_top_y(center.x, center.y, rx, rz, h, idx)
		var cb := Vector3(center.x, cy, center.y)
		b.pole(cb - Vector3.UP * 0.45, cb + Vector3.UP * 0.85, 1.15, 0.92, stone_d, 8)
		b.pole(cb + Vector3.UP * 0.80, cb + Vector3.UP * 1.85, 0.88, 0.62, stone_l, 8)
		b.pole(cb + Vector3.UP * 1.80, cb + Vector3.UP * 2.45, 0.58, 0.30, stone_d, 8)
		b.pole(cb + Vector3.UP * 2.25, cb + Vector3.UP * 4.35, 0.08, 0.055, white, 6)
		var ft := cb + Vector3.UP * 4.25
		b.triangle(ft, ft + Vector3(1.55, -0.22, -0.35), ft + Vector3(0.0, -0.78, 0.0), red)
		b.triangle(ft + Vector3(0.0, -0.18, 0.01), ft + Vector3(1.05, -0.30, -0.22), ft + Vector3(0.0, -0.58, 0.01), Color("fff2cc"))
	return center

static func build_outcrops(parent: Node3D, shared_mats: Dictionary, water_shader: Shader) -> Node3D:
	var group := Node3D.new()
	group.name = "HomeArchipelagoOutcrops"
	parent.add_child(group)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261288

	var oak_outcrops: Array[Dictionary] = []
	var pine_outcrops: Array[Dictionary] = []
	var maple_outcrops: Array[Dictionary] = []
	var bush_outcrops: Array[Dictionary] = []
	var rock_outcrops: Array[Dictionary] = []
	var flower_outcrops: Array[Dictionary] = []
	var grass_outcrops: Array[Transform3D] = []

	for i in range(ArchipelagoData.HOME_OUTCROPS.size()):
		var o: Dictionary = ArchipelagoData.HOME_OUTCROPS[i]
		var pos: Vector3 = o["pos"]
		var rx: float = o["rx"]
		var rz: float = o["rz"]
		var h: float = o["h"]

		var rock := Node3D.new()
		rock.name = "Outcrop_%d" % i
		rock.position = pos
		group.add_child(rock)

		# Sculpted multi-ring grassy dome cap + turf lip + limestone cliff spire + micro-landmark (1 draw call!)
		var b := Batch.new()
		var segs := 28
		var ring_fracs := [0.16, 0.32, 0.48, 0.64, 0.78, 0.90, 1.00]
		var rings: Array = []
		var rim_collar: Array[Vector3] = []
		var rim_mid: Array[Vector3] = []
		var top_center := Vector3(0.0, ArchipelagoData.outcrop_top_y(0.0, 0.0, rx, rz, h, i), 0.0)
		var bot_tip := Vector3(0.0, -h * 1.98, 0.0)
		for rf in ring_fracs:
			var ring_pts: Array[Vector3] = []
			for s in range(segs):
				var a := float(s) * TAU / float(segs)
				var wob := ArchipelagoData.outcrop_rim_factor(a, i)
				var lx := cos(a) * rx * wob * 0.92 * float(rf)
				var lz := sin(a) * rz * wob * 0.92 * float(rf)
				var ly := ArchipelagoData.outcrop_top_y(lx, lz, rx, rz, h, i)
				ring_pts.append(Vector3(lx, ly, lz))
			rings.append(ring_pts)
		var rim_top: Array[Vector3] = rings[rings.size() - 1]
		for s in range(segs):
			var a := float(s) * TAU / float(segs)
			var wob := ArchipelagoData.outcrop_rim_factor(a, i)
			var x := cos(a) * rx * wob
			var z := sin(a) * rz * wob
			rim_collar.append(Vector3(x * 0.97, rim_top[s].y - 0.34, z * 0.97))
			rim_mid.append(Vector3(x, -h * 0.28 + sin(a * 4.0) * 0.28, z))

		var grass_hi := Color("8cd968") if i % 2 == 0 else Color("94dd70")
		var grass_lo := Color("62bf65") if i % 2 == 0 else Color("6bc66c")
		var lip_col := Color("5ba85a")
		var cliff_warm := Color("cfd7de")
		var cliff_cool := Color("b4c4d0")
		var deep_col := Color("8ca5b8")
		for s in range(segs):
			var ns := (s + 1) % segs
			var sun_w := 0.5 + 0.35 * sin(float(s) * 0.72 + float(i))
			var c_center := grass_lo.lerp(grass_hi, clampf(0.72 + 0.20 * sun_w, 0.0, 1.0))
			b.triangle(top_center, rings[0][s], rings[0][ns], c_center)
			for r_i in range(rings.size() - 1):
				var blend := clampf(lerpf(0.68, 0.16, float(r_i) / float(rings.size() - 2)) + 0.24 * sun_w, 0.0, 1.0)
				b.quad(rings[r_i][s], rings[r_i + 1][s], rings[r_i + 1][ns], rings[r_i][ns], grass_lo.lerp(grass_hi, blend))
			# Soft turf overhang lip + sculpted limestone cliff + spire
			b.quad(rim_top[s], rim_collar[s], rim_collar[ns], rim_top[ns], lip_col)
			var cliff_c := cliff_cool.lerp(cliff_warm, 0.35 + 0.50 * (0.5 + 0.5 * sin(float(s) * 1.4 + float(i))))
			b.quad(rim_collar[s], rim_mid[s], rim_mid[ns], rim_collar[ns], cliff_c)
			b.triangle(rim_mid[s], bot_tip, rim_mid[ns], deep_col)
			if s % 3 == 0:
				b.pole(rim_mid[s] * 0.94 - Vector3.UP * (h * 0.42), rim_collar[s] * 0.97 + Vector3.UP * 0.12, 0.52, 0.74, cliff_c, 6)

		# Unique Ghibli micro-landmark baked into the outcrop batch (zero extra draw calls!)
		var lm_center := _add_outcrop_landmark(b, rock, o, i, water_shader)
		b.finish(rock, "OutcropBody", shared_mats["stone"], false)

		# Stratified multi-layer tree grove: every angular sector gets lush canopies with exact dome grounding!
		var tree_count := int(o["trees"])
		var placed_trees: Array[Vector2] = []
		var sector_base := rng.randf_range(0.0, TAU)
		for t_i in range(tree_count):
			var chosen := Vector2.ZERO
			var found := false
			for _try in range(18):
				var ta := sector_base + (float(t_i) + rng.randf_range(0.14, 0.86)) * (TAU / float(tree_count))
				var wob := ArchipelagoData.outcrop_rim_factor(ta, i)
				var rad_frac := rng.randf_range(0.32, 0.74) if t_i % 2 == 0 else rng.randf_range(0.46, 0.80)
				var tx := cos(ta) * rx * wob * 0.84 * rad_frac
				var tz := sin(ta) * rz * wob * 0.84 * rad_frac
				var cand := Vector2(tx, tz)
				if cand.distance_to(lm_center) < 2.25:
					continue
				if o["waterfall"] and cand.distance_to(Vector2(0.0, rz * 0.44)) < 2.3:
					continue
				var spaced := true
				for pt in placed_trees:
					if pt.distance_to(cand) < 2.35:
						spaced = false
						break
				if spaced:
					chosen = cand
					found = true
					break
			if not found:
				var fa := sector_base + float(t_i) * (TAU / float(tree_count))
				var fwob := ArchipelagoData.outcrop_rim_factor(fa, i)
				chosen = Vector2(cos(fa) * rx * fwob * 0.62, sin(fa) * rz * fwob * 0.62)
			placed_trees.append(chosen)
			var ty := ArchipelagoData.outcrop_top_y(chosen.x, chosen.y, rx, rz, h, i)
			var height_tier := rng.randf_range(5.0, 6.8) if t_i % 3 == 0 else rng.randf_range(3.6, 5.1)
			var entry := {
				"pos": pos + Vector3(chosen.x, ty - 0.10, chosen.y),
				"h": height_tier,
				"yaw": rng.randf_range(0.0, TAU),
				"tilt_x": rng.randf_range(-0.04, 0.04),
				"tilt_z": rng.randf_range(-0.04, 0.04),
				"xz_scale": rng.randf_range(0.94, 1.14),
			}
			# Add 1-2 sunlit vermilion/amber maple accents on scenic outcrops for vivid Ghibli contrast
			if (i % 2 == 1 and t_i == 1) or (i == 2 and t_i == 3):
				entry["h"] = rng.randf_range(4.2, 5.4)
				maple_outcrops.append(entry)
			elif (i + t_i) % 2 == 0:
				oak_outcrops.append(entry)
			else:
				pine_outcrops.append(entry)

		# Lush flowering bushes & ivy clusters hugging the dome and rim (exact outcrop_top_y grounding!)
		var bush_count := 8 if rx >= 11.0 else 7
		for b_i in range(bush_count):
			var ba := float(b_i) * (TAU / float(bush_count)) + rng.randf_range(-0.28, 0.28)
			var bwob := ArchipelagoData.outcrop_rim_factor(ba, i)
			var bfrac := rng.randf_range(0.28, 0.80)
			var bx := cos(ba) * rx * bwob * 0.84 * bfrac
			var bz := sin(ba) * rz * bwob * 0.84 * bfrac
			if Vector2(bx, bz).distance_to(lm_center) < 1.55:
				continue
			var by := ArchipelagoData.outcrop_top_y(bx, bz, rx, rz, h, i)
			bush_outcrops.append({
				"pos": pos + Vector3(bx, by - 0.07, bz),
				"h": rng.randf_range(0.76, 1.24),
				"yaw": rng.randf_range(0.0, TAU),
				"xz_scale": rng.randf_range(0.95, 1.18),
			})

		# Mossy limestone boulder clusters anchoring cliff edges & tree roots
		var rock_count := 4 if rx >= 11.5 else 3
		for r_i in range(rock_count):
			var ra := float(r_i) * (TAU / float(rock_count)) + 0.45 + rng.randf_range(-0.30, 0.30)
			var rwob := ArchipelagoData.outcrop_rim_factor(ra, i)
			var rfrac := rng.randf_range(0.45, 0.82)
			var rlx := cos(ra) * rx * rwob * 0.84 * rfrac
			var rlz := sin(ra) * rz * rwob * 0.84 * rfrac
			if Vector2(rlx, rlz).distance_to(lm_center) < 1.80:
				continue
			var rly := ArchipelagoData.outcrop_top_y(rlx, rlz, rx, rz, h, i)
			rock_outcrops.append({
				"pos": pos + Vector3(rlx, rly - 0.12, rlz),
				"h": rng.randf_range(0.95, 1.62),
				"yaw": rng.randf_range(0.0, TAU),
				"xz_scale": rng.randf_range(0.95, 1.22),
			})

		# Vibrant wildflower patches dotting the sunny grassy crown
		var flower_count := 18
		for f_i in range(flower_count):
			var fa := rng.randf_range(0.0, TAU)
			var fwob := ArchipelagoData.outcrop_rim_factor(fa, i)
			var ffrac := sqrt(rng.randf_range(0.06, 0.78))
			var fx := cos(fa) * rx * fwob * 0.86 * ffrac
			var fz := sin(fa) * rz * fwob * 0.86 * ffrac
			if Vector2(fx, fz).distance_to(lm_center) < 1.35:
				continue
			var fy := ArchipelagoData.outcrop_top_y(fx, fz, rx, rz, h, i)
			flower_outcrops.append({
				"pos": pos + Vector3(fx, fy - 0.04, fz),
				"h": rng.randf_range(0.36, 0.62),
				"yaw": rng.randf_range(0.0, TAU),
				"xz_scale": rng.randf_range(1.00, 1.28),
			})

		# Wind-swept Ghibli grass carpet blanketing every outcrop dome (~1,440 tufts total in 1 draw call!)
		var grass_count := 240 if rx < 11.5 else 270
		for g_i in range(grass_count):
			var ga := rng.randf_range(0.0, TAU)
			var gwob := ArchipelagoData.outcrop_rim_factor(ga, i)
			var gfrac := sqrt(rng.randf_range(0.02, 0.88))
			var gx := cos(ga) * rx * gwob * 0.88 * gfrac
			var gz := sin(ga) * rz * gwob * 0.88 * gfrac
			if o["waterfall"] and Vector2(gx, gz).distance_to(Vector2(0.0, rz * (0.34 if i == 1 else 0.44))) < minf(rx, rz) * 0.25:
				continue
			var gy := ArchipelagoData.outcrop_top_y(gx, gz, rx, rz, h, i)
			var sc := rng.randf_range(0.88, 1.56)
			var gb := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.95, 1.30), sc))
			grass_outcrops.append(Transform3D(gb, pos + Vector3(gx, gy - 0.05, gz)))

		if o["waterfall"]:
			var wf := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(2.0, 14.5)
			plane.orientation = PlaneMesh.FACE_Z
			wf.mesh = plane
			var lip_z := rz * ArchipelagoData.outcrop_rim_factor(PI * 0.5, i) * 0.92
			var lip_y := ArchipelagoData.outcrop_top_y(0.0, lip_z, rx, rz, h, i)
			wf.position = Vector3(0.0, lip_y - 7.1, lip_z + 0.12)
			var wm := ShaderMaterial.new()
			wm.shader = water_shader
			wf.material_override = wm
			wf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rock.add_child(wf)

		SkyDetails.mist(rock, Vector3(0.0, -h * 1.15, 0.0), Vector2(rx * 2.1, rz * 1.6), 0.42, float(i) * 1.9)

	var TreeLib := preload("res://scripts/scenery/ghibli_tree_library.gd")
	TreeLib.build_tree_batch(group, "OutcropOak", "oak", oak_outcrops, 0.62, false, false, true)
	TreeLib.build_tree_batch(group, "OutcropPine", "pine", pine_outcrops, 0.56, false, false, true)
	if not maple_outcrops.is_empty():
		TreeLib.build_tree_batch(group, "OutcropMaple", "maple", maple_outcrops, 0.60, false, false, false)
	var out_bushes := TreeLib.build_bush_batch(group, "OutcropBushes", bush_outcrops, 0.34)
	if out_bushes:
		out_bushes.visibility_range_end = 195.0
		TreeLib.add_understory_lod(out_bushes, bush_outcrops)
	var out_rocks := NatureBatchHelper.build_multimesh_batch(group, "OutcropBoulders", "res://assets/models/nature/mossy_boulder_cluster.glb", rock_outcrops, 0.0, 0, false, false)
	if out_rocks:
		out_rocks.visibility_range_end = 195.0
	var out_flowers := TreeLib.build_wildflower_batch(group, "OutcropWildflowers", flower_outcrops, 0.42)
	if out_flowers:
		out_flowers.visibility_range_end = 165.0
	var out_grass := NatureBatchHelper.build_grass_carpet(group, "OutcropGrassField", grass_outcrops, Color(0.28, 0.64, 0.28), Color(0.74, 0.92, 0.40))
	if out_grass:
		out_grass.visibility_range_end = 195.0

	return group

static func _build_terrain(parent: Node3D, detail: Node3D, spec: Dictionary, turf_mat: Material, roots: Array[Vector2]) -> void:
	var rx: float = spec["radius_x"]
	var rz: float = spec["radius_z"]
	var theme: String = spec["theme"]
	var nx := 104
	var nz := 96
	var pad := 6.0
	var min_x := -rx - pad
	var max_x := rx + pad
	var min_z := -rz - pad
	var max_z := rz + pad

	var verts: Array[Vector3] = []
	var cols: Array[Color] = []
	var uvs: Array[Vector2] = []
	verts.resize((nx + 1) * (nz + 1))
	cols.resize((nx + 1) * (nz + 1))
	uvs.resize((nx + 1) * (nz + 1))

	for iz in range(nz + 1):
		var z := lerpf(min_z, max_z, float(iz) / float(nz))
		for ix in range(nx + 1):
			var x := lerpf(min_x, max_x, float(ix) / float(nx))
			var y := ArchipelagoData.outer_surface_y(spec, x, z)
			var idx := iz * (nx + 1) + ix
			verts[idx] = Vector3(x, y, z)
			var r := Vector2(x / rx, z / rz).length()
			var cliff := smoothstep(0.84, 0.96, r)
			var path_w := ArchipelagoData.outer_path_weight(spec, x, z)
			uvs[idx] = Vector2(path_w, cliff)
			cols[idx] = _terrain_color(spec, x, y, z, theme, path_w, cliff)

	# Bake soft contact shade into nearby grid vertices under every tree crown.
	for tree in roots:
		var gx := roundi(inverse_lerp(min_x, max_x, tree.x) * nx)
		var gz := roundi(inverse_lerp(min_z, max_z, tree.y) * nz)
		for iz in range(maxi(0, gz - 4), mini(nz, gz + 4) + 1):
			for ix in range(maxi(0, gx - 4), mini(nx, gx + 4) + 1):
				var idx := iz * (nx + 1) + ix
				var offset := Vector2(verts[idx].x, verts[idx].z) - tree
				var shade := 1.0 - smoothstep(0.30, 3.2, offset.length())
				shade *= smoothstep(-0.5, 1.0, verts[idx].y) # Fade before the cliff face.
				cols[idx] *= Color.WHITE.lerp(Color(0.48, 0.68, 0.74), shade)

	_plant_meadow(parent, detail, spec, verts, cols, nx, nz)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in range(nz):
		for ix in range(nx):
			var i00 := iz * (nx + 1) + ix
			var i10 := i00 + 1
			var i01 := (iz + 1) * (nx + 1) + ix
			var i11 := i01 + 1
			if verts[i00].y < -20.5 and verts[i10].y < -20.5 and verts[i01].y < -20.5 and verts[i11].y < -20.5:
				continue
			var v00 := verts[i00]; var v10 := verts[i10]; var v01 := verts[i01]; var v11 := verts[i11]
			st.set_uv(uvs[i00]); st.set_color(cols[i00]); st.add_vertex(v00)
			st.set_uv(uvs[i10]); st.set_color(cols[i10]); st.add_vertex(v10)
			st.set_uv(uvs[i11]); st.set_color(cols[i11]); st.add_vertex(v11)
			st.set_uv(uvs[i00]); st.set_color(cols[i00]); st.add_vertex(v00)
			st.set_uv(uvs[i11]); st.set_color(cols[i11]); st.add_vertex(v11)
			st.set_uv(uvs[i01]); st.set_color(cols[i01]); st.add_vertex(v01)
	st.index()
	st.generate_normals()
	var mesh := st.commit()

	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.material_override = turf_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	var body := StaticBody3D.new()
	body.set_collision_layer_value(2, true)
	var col := CollisionShape3D.new()
	col.shape = _build_terrain_collision_shape(spec, min_x, max_x, min_z, max_z)
	body.add_child(col)
	mi.add_child(body)

static func _build_terrain_staged(parent: Node3D, detail: Node3D, spec: Dictionary, turf_mat: Material, roots: Array[Vector2], tree: SceneTree) -> void:
	var rx: float = spec["radius_x"]
	var rz: float = spec["radius_z"]
	var theme: String = spec["theme"]
	var nx := 104
	var nz := 96
	var pad := 6.0
	var min_x := -rx - pad
	var max_x := rx + pad
	var min_z := -rz - pad
	var max_z := rz + pad

	var verts: Array[Vector3] = []
	var cols: Array[Color] = []
	var uvs: Array[Vector2] = []
	verts.resize((nx + 1) * (nz + 1))
	cols.resize((nx + 1) * (nz + 1))
	uvs.resize((nx + 1) * (nz + 1))

	for iz in range(nz + 1):
		var z := lerpf(min_z, max_z, float(iz) / float(nz))
		for ix in range(nx + 1):
			var x := lerpf(min_x, max_x, float(ix) / float(nx))
			var y := ArchipelagoData.outer_surface_y(spec, x, z)
			var idx := iz * (nx + 1) + ix
			verts[idx] = Vector3(x, y, z)
			var r := Vector2(x / rx, z / rz).length()
			var cliff := smoothstep(0.84, 0.96, r)
			var path_w := ArchipelagoData.outer_path_weight(spec, x, z)
			uvs[idx] = Vector2(path_w, cliff)
			cols[idx] = _terrain_color(spec, x, y, z, theme, path_w, cliff)
		if tree and iz > 0 and iz % 24 == 0:
			await tree.process_frame
			if not is_instance_valid(parent):
				return

	for tree_pos in roots:
		var gx := roundi(inverse_lerp(min_x, max_x, tree_pos.x) * nx)
		var gz := roundi(inverse_lerp(min_z, max_z, tree_pos.y) * nz)
		for iz in range(maxi(0, gz - 4), mini(nz, gz + 4) + 1):
			for ix in range(maxi(0, gx - 4), mini(nx, gx + 4) + 1):
				var idx := iz * (nx + 1) + ix
				var offset := Vector2(verts[idx].x, verts[idx].z) - tree_pos
				var shade := 1.0 - smoothstep(0.30, 3.2, offset.length())
				shade *= smoothstep(-0.5, 1.0, verts[idx].y)
				cols[idx] *= Color.WHITE.lerp(Color(0.48, 0.68, 0.74), shade)

	_plant_meadow(parent, detail, spec, verts, cols, nx, nz)
	if tree:
		await tree.process_frame
		if not is_instance_valid(parent):
			return

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in range(nz):
		for ix in range(nx):
			var i00 := iz * (nx + 1) + ix
			var i10 := i00 + 1
			var i01 := (iz + 1) * (nx + 1) + ix
			var i11 := i01 + 1
			if verts[i00].y < -20.5 and verts[i10].y < -20.5 and verts[i01].y < -20.5 and verts[i11].y < -20.5:
				continue
			var v00 := verts[i00]; var v10 := verts[i10]; var v01 := verts[i01]; var v11 := verts[i11]
			st.set_uv(uvs[i00]); st.set_color(cols[i00]); st.add_vertex(v00)
			st.set_uv(uvs[i10]); st.set_color(cols[i10]); st.add_vertex(v10)
			st.set_uv(uvs[i11]); st.set_color(cols[i11]); st.add_vertex(v11)
			st.set_uv(uvs[i00]); st.set_color(cols[i00]); st.add_vertex(v00)
			st.set_uv(uvs[i11]); st.set_color(cols[i11]); st.add_vertex(v11)
			st.set_uv(uvs[i01]); st.set_color(cols[i01]); st.add_vertex(v01)
		if tree and iz == 48:
			await tree.process_frame
			if not is_instance_valid(parent):
				return
	st.index()
	st.generate_normals()
	var mesh := st.commit()

	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.material_override = turf_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if tree:
		await tree.process_frame
		if not is_instance_valid(mi):
			return

	var body := StaticBody3D.new()
	body.set_collision_layer_value(2, true)
	var col := CollisionShape3D.new()
	col.shape = _build_terrain_collision_shape(spec, min_x, max_x, min_z, max_z)
	body.add_child(col)
	mi.add_child(body)

static func _build_terrain_collision_shape(
	spec: Dictionary,
	min_x: float,
	max_x: float,
	min_z: float,
	max_z: float
) -> ConcavePolygonShape3D:
	# Lower-density physics Trimesh (~5.5K tris/island vs ~16.2K visual tris) for fast raycasts & physics broadphase.
	var nx_col := 60
	var nz_col := 56
	var stride := nx_col + 1
	var cverts := PackedVector3Array()
	cverts.resize(stride * (nz_col + 1))
	for iz in range(nz_col + 1):
		var z := lerpf(min_z, max_z, float(iz) / float(nz_col))
		var row_off := iz * stride
		for ix in range(nx_col + 1):
			var x := lerpf(min_x, max_x, float(ix) / float(nx_col))
			cverts[row_off + ix] = Vector3(x, ArchipelagoData.outer_surface_y(spec, x, z), z)

	var faces := PackedVector3Array()
	for iz in range(nz_col):
		var row0 := iz * stride
		var row1 := row0 + stride
		for ix in range(nx_col):
			var v00 := cverts[row0 + ix]
			var v10 := cverts[row0 + ix + 1]
			var v01 := cverts[row1 + ix]
			var v11 := cverts[row1 + ix + 1]
			if v00.y < -20.5 and v10.y < -20.5 and v01.y < -20.5 and v11.y < -20.5:
				continue
			faces.append(v00)
			faces.append(v10)
			faces.append(v11)
			faces.append(v00)
			faces.append(v11)
			faces.append(v01)

	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	return shape

static func _local_pos_in_ancestor(node: Node3D, ancestor: Node3D) -> Vector3:
	var p := node.position
	var cur := node.get_parent() as Node3D
	while cur and cur != ancestor:
		p = cur.transform * p
		cur = cur.get_parent() as Node3D
	return p

static func _reparent_outer_omnis_to_detail(root: Node3D, detail: Node3D, fixtures: Array[Dictionary]) -> void:
	var omni_root := Node3D.new()
	omni_root.name = "OuterOmniLights"
	detail.add_child(omni_root)
	for f in fixtures:
		var light := f.get("light_node") as OmniLight3D
		if not is_instance_valid(light):
			continue
		var in_detail := false
		var cur := light.get_parent()
		while cur and cur != root:
			if cur == detail:
				in_detail = true
				break
			cur = cur.get_parent()
		if in_detail:
			continue
		var pos_in_root := _local_pos_in_ancestor(light, root)
		var old_parent := light.get_parent()
		if old_parent:
			old_parent.remove_child(light)
		light.position = pos_in_root
		omni_root.add_child(light)

# Encode grass coverage separately from the painted RGB. Blend into the stone
# before the rim, and leave the winding trails, landing pads, hot pools and marble paths bare.
static func _field_color(base: Color, rock: Color, cliff: float, mask: float, x: float, z: float) -> Color:
	var cover := clampf(mask * (1.0 - cliff), 0.0, 1.0)
	var wash := 0.5 + 0.25 * sin(x * 0.58 + sin(z * 0.72)) + 0.25 * cos(z * 0.93 + x * 0.31)
	var pigment := base.srgb_to_linear() * lerpf(0.84, 1.12, wash)
	var color := base.lerp(rock, cliff).lerp(pigment, cover)
	color.a = cover
	return color

static func _terrain_color(spec: Dictionary, x: float, y: float, z: float, theme: String, path_w: float, cliff: float) -> Color:
	var base := Color("76ce6c")

	if theme == "lighthouse":
		var ridge_mix := smoothstep(4.0, 14.0, y)
		base = Color("70cc72").lerp(Color("9ad974"), ridge_mix)
		var peak_d := Vector2(x + 8.0, z - 7.0).length()
		var summit_stone := 1.0 - smoothstep(5.0, 9.0, peak_d)
		base = base.lerp(Color("e8dec6"), maxf(path_w * 0.78, summit_stone * 0.85))
		return _field_color(base, Color("cfd7de"), cliff, 1.0 - maxf(path_w, summit_stone), x, z)
	elif theme == "terraces":
		var slope_u := clampf((-z + 26.0) / 52.0, 0.0, 1.0)
		var band := ArchipelagoData.fract_f(slope_u * 4.0)
		var wheat := smoothstep(0.18, 0.34, band) * (1.0 - smoothstep(0.76, 0.92, band))
		base = Color("67bf5f").lerp(Color("ecc453"), wheat * 0.92)
		var canal_d := absf(x - (8.0 + sin(z * 0.12) * 3.0))
		var canal := 1.0 - smoothstep(1.0, 2.8, canal_d)
		base = base.lerp(Color("99c8c9"), canal * 0.65)
		base = base.lerp(Color("e3cfa6"), path_w * 0.75)
		return _field_color(base, Color("c6bdb1"), cliff, 1.0 - maxf(path_w, canal), x, z)
	elif theme == "hotspring":
		base = Color("5db373").lerp(Color("7ec26f"), smoothstep(2.0, 11.0, y))
		var slate := 0.0
		for pool: Vector3 in [Vector3(-4.0, -5.0, 5.2), Vector3(5.5, 1.5, 6.2), Vector3(10.0, 10.0, 5.0)]:
			var pd := Vector2(x - pool.x, z - pool.y).length()
			slate = maxf(slate, 1.0 - smoothstep(pool.z * 0.8, pool.z * 1.38, pd))
		base = base.lerp(Color("979da3"), slate * 0.88)
		base = base.lerp(Color("decbb1"), path_w * 0.72)
		return _field_color(base, Color("8a939e"), cliff, 1.0 - maxf(path_w, slate), x, z)
	else: # observatory
		var dc := Vector2(x, z).length()
		base = Color("6bbca0").lerp(Color("8fd1b5"), smoothstep(2.0, 10.0, y))
		var marble := 1.0 - smoothstep(9.0, 13.5, dc)
		var ring_path := 1.0 - smoothstep(1.2, 3.0, absf(dc - 19.0))
		base = base.lerp(Color("ece8dc"), maxf(marble * 0.95, maxf(ring_path * 0.65, path_w * 0.75)))
		return _field_color(base, Color("cad2de"), cliff, 1.0 - maxf(path_w, maxf(marble, ring_path)), x, z)

static func _build_underside(parent: Node3D, spec: Dictionary, stone_mat: Material) -> void:
	var rx: float = spec["radius_x"]
	var rz: float = spec["radius_z"]
	var theme: String = spec["theme"]
	var spire := Batch.new()
	var segs := 36
	var rim_lip: Array[Vector3] = []
	var collar_ring: Array[Vector3] = []
	var top_ring: Array[Vector3] = []
	var mid_ring: Array[Vector3] = []
	var tip := Vector3(0.0, -39.5, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(theme) ^ 7711
	var lip_col := Color("69a652") if theme != "observatory" else Color("6ea894")
	if theme == "hotspring":
		lip_col = Color("5a9464")
	for i in range(segs):
		var a := float(i) * TAU / float(segs)
		var rim := 1.0 + 0.06 * sin(a * 3.0 + 0.5) + 0.04 * cos(a * 5.0 - 0.8)
		var facet := 1.0 + 0.032 * sin(a * 9.0 + 1.2)
		var sx := cos(a) * rx * rim
		var sz := sin(a) * rz * rim
		rim_lip.append(Vector3(sx * 0.96, 0.05, sz * 0.96))
		collar_ring.append(Vector3(sx * 1.02 * facet, -2.2 + sin(a * 7.0) * 0.45, sz * 1.02 * facet))
		top_ring.append(Vector3(sx * 0.92 * facet, -12.8 + cos(a * 6.0) * 0.9, sz * 0.92 * facet))
		mid_ring.append(Vector3(sx * 0.52, -25.0 + sin(a * 5.0) * 1.1, sz * 0.52))
	for i in range(segs):
		var ni := (i + 1) % segs
		var stone_warm := Color("b4c4d0").lerp(Color("f0dfc3"), 0.35 + 0.45 * sin(float(i) * 1.7) * 0.5 + 0.25)
		var stone_mid := Color("9bb3c7").lerp(Color("d5ccb9"), 0.30 + 0.35 * cos(float(i) * 1.3) * 0.5 + 0.20)
		var stone_deep := Color("7d9bb5")
		# Soft turf overhang lip hugging the cliff rim (Windmill Island craftsmanship)
		spire.quad(rim_lip[i], collar_ring[i], collar_ring[ni], rim_lip[ni], lip_col)
		spire.quad(collar_ring[i], top_ring[i], top_ring[ni], collar_ring[ni], stone_warm)
		spire.quad(top_ring[i], mid_ring[i], mid_ring[ni], top_ring[ni], stone_mid)
		spire.triangle(mid_ring[i], tip, mid_ring[ni], stone_deep)
		# Sculpted vertical limestone cliff buttress ribs around the floating perimeter
		if i % 2 == 0:
			var rib_top := collar_ring[i] * 0.97 + Vector3.UP * 0.4
			var rib_bot := top_ring[i] * 0.94 - Vector3.UP * rng.randf_range(2.0, 5.5)
			spire.pole(rib_bot, rib_top, rng.randf_range(1.1, 1.7), rng.randf_range(1.4, 2.2), stone_warm, 6)
	spire.finish(parent, "RockySpire", stone_mat, false)

	SkyDetails.mist(parent, Vector3(-rx * 0.35, -14.5, rz * 0.25), Vector2(rx * 1.65, rz * 1.35), 0.72, rx * 0.13)
	SkyDetails.mist(parent, Vector3(rx * 0.30, -18.0, -rz * 0.28), Vector2(rx * 1.35, rz * 1.15), 0.58, rz * 0.21)

static func _build_island_seagulls(parent: Node3D, spec: Dictionary, anim_handles: Dictionary) -> void:
	var rx: float = spec["radius_x"]
	var hill_h: float = spec["hill_height"]
	for i in range(3):
		var gull := ModelStyleHelper.instantiate_styled_glb("res://assets/models/animals/seagull.glb", 0.56, Color(0.56, 0.76, 0.90))
		if not gull:
			continue
		var holder := Node3D.new()
		holder.name = "IslandSeagull_%d" % i
		gull.rotation_degrees.y = -90.0
		holder.add_child(gull)
		parent.add_child(holder)
		anim_handles["seagulls"].append({
			"node": holder,
			"radius": rx * (0.58 + float(i) * 0.16),
			"height": hill_h + 7.5 + float(i) * 2.6,
			"speed": 0.24 + float(i) * 0.045,
			"phase": float(i) * 2.1,
		})

static func _build_jetty(parent: Node3D, spec: Dictionary, shared_mats: Dictionary, anim_handles: Dictionary) -> Dictionary:
	return DockCraft.build_jetty(parent, spec, shared_mats, anim_handles)

# --- Theme 1: Sunlit Tide Lighthouse Island ---
static func _build_lighthouse_theme(
	silhouette: Node3D,
	detail: Node3D,
	spec: Dictionary,
	shared_mats: Dictionary,
	anim_handles: Dictionary
) -> Vector3:
	var peak := Vector2(-8.0, 7.0)
	var py := ArchipelagoData.outer_surface_y(spec, peak.x, peak.y)

	# 23.5m tall iconic red-and-white striped Ghibli lighthouse tower
	var tower_root := Node3D.new()
	tower_root.name = "CloudLighthouse"
	tower_root.position = Vector3(peak.x, py - 0.35, peak.y)
	silhouette.add_child(tower_root)

	var lh_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/buildings/lighthouse.glb", 23.5, Color(0.54, 0.74, 0.88))
	if lh_glb:
		lh_glb.rotation_degrees.y = 42.0 # Face the blue stone-arched door & lantern toward the northeast jetty path
		tower_root.add_child(lh_glb)
	else:
		var b := Batch.new()
		b.pole(Vector3(0, -1.0, 0), Vector3(0, 2.8, 0), 3.6, 3.2, Color("d4d8dc"), 12)
		b.pole(Vector3(0, 2.8, 0), Vector3(0, 16.4, 0), 3.1, 1.85, Color("d94c3d"), 16)
		b.pole(Vector3(0, 16.4, 0), Vector3(0, 22.3, 0), 2.15, 0.14, Color("c74234"), 14)
		b.finish(tower_root, "LighthouseTower", shared_mats["stone"])

	# Solid cylinder collider for lighthouse tower
	var col_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 3.5
	cyl.height = 19.0
	col.shape = cyl
	col.position = Vector3(0.0, 9.5, 0.0)
	col_body.add_child(col)
	tower_root.add_child(col_body)
	anim_handles["obstacles"].append(ViewObstacle.new(tower_root, Vector3(0.0, 9.5, 0.0), Vector3(4.2, 11.0, 4.2)))

	# Rotating soft golden light beams (narrow at lantern glass, widening softly outward)
	var beam_pivot := Node3D.new()
	beam_pivot.name = "LightBeamPivot"
	beam_pivot.position = Vector3(0.0, 18.8, 0.0)
	tower_root.add_child(beam_pivot)
	# Luminous lighthouse lantern-room core + golden beacon halo visible across the night archipelago
	NightLightsScript.add_glow_fixture(
		tower_root,
		Vector3(0.0, 18.8, 0.0),
		0.68,
		2.85,
		Color("e4e2d6"),
		Color("fff4bc") * 1.55,
		Color(1.0, 0.80, 0.38, 1.0),
		1.20,
		anim_handles["night_fixtures"],
		"LighthouseLanternRoom",
		22.0,
		3.20
	)
	var lh_door_world: Vector3 = (spec["center"] as Vector3) + tower_root.position + Vector3(1.9, 2.2, -1.6)
	NightLightsScript.bind_building_glow(tower_root, lh_door_world, 3.4, anim_handles["night_buildings"])
	var beam_mat := StandardMaterial3D.new()
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.albedo_color = Color(1.0, 0.94, 0.72, 0.14)
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	anim_handles["night_glow_mats"].append(beam_mat)
	for dir_sign in [-1.0, 1.0]:
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		# top (+Y) becomes the far outward end when rotated +90 deg around X; bottom (-Y) sits at lantern room.
		cm.top_radius = 4.2
		cm.bottom_radius = 0.55
		cm.height = 36.0
		cm.radial_segments = 16
		cone.mesh = cm
		cone.material_override = beam_mat
		cone.position = Vector3(0.0, -0.6, dir_sign * 18.6)
		cone.rotation_degrees = Vector3(90.0 * dir_sign, 0.0, 0.0)
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam_pivot.add_child(cone)
	anim_handles["beacon_beam"] = beam_pivot

	# Cozy keeper's coastal stone cottage on its leveled terrace pad + stone plinth skirt
	var cot_p := Vector2(1.4, 11.2)
	var cot_y := ArchipelagoData.outer_surface_y(spec, cot_p.x, cot_p.y)
	var cot_node := Node3D.new()
	cot_node.position = Vector3(cot_p.x, cot_y - 0.12, cot_p.y)
	cot_node.rotation_degrees.y = 148.0
	silhouette.add_child(cot_node)
	var cot_plinth := Batch.new()
	cot_plinth.box(Vector3(0.0, -0.45, 0.0), Vector3(5.4, 1.15, 4.4), Color("b8bfc7"))
	cot_plinth.finish(cot_node, "KeeperCottageFoundation", shared_mats["stone"])
	var cot_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/buildings/keeper_cottage.glb", 6.2, Color(0.56, 0.76, 0.90))
	if cot_glb:
		cot_node.add_child(cot_glb)
	else:
		var cot := Batch.new()
		cot.box(Vector3(0, 1.6, 0), Vector3(5.2, 3.2, 4.2), Color("fcf7eb"))
		cot.box(Vector3(0, 3.6, 0), Vector3(5.8, 1.4, 4.8), Color("467fa1"))
		cot.finish(cot_node, "KeeperCottage", shared_mats["stone"])
	var cot_lamp_world: Vector3 = (spec["center"] as Vector3) + cot_node.position + (cot_node.basis * Vector3(0.0, 2.1, 2.2))
	NightLightsScript.bind_building_glow(cot_node, cot_lamp_world, 3.8, anim_handles["night_buildings"])
	NightLightsScript.add_glow_fixture(cot_node, Vector3(0.0, 2.25, 2.15), 0.12, 0.92, Color("dfd8c6"), Color("ffec9e") * 1.4, Color(1.0, 0.74, 0.32, 1.0), 0.90, anim_handles["night_fixtures"], "KeeperCottagePorch", 11.5, 2.10)
	var cot_body := StaticBody3D.new()
	var cot_col := CollisionShape3D.new()
	var cot_shape := BoxShape3D.new()
	cot_shape.size = Vector3(5.2, 4.6, 4.2)
	cot_col.shape = cot_shape
	cot_col.position = Vector3(0.0, 2.3, 0.0)
	cot_body.add_child(cot_col)
	cot_node.add_child(cot_body)
	anim_handles["obstacles"].append(ViewObstacle.new(cot_node, Vector3(0.0, 2.4, 0.0), Vector3(3.4, 3.2, 2.9)))

	# Coastal wind flagposts & scenic cliffside lookout bench in DetailRoot
	var flag_points := [
		{"pos": Vector2(10.0, -6.0), "yaw": 24.0},
		{"pos": Vector2(16.0, -12.0), "yaw": 12.0},
		{"pos": Vector2(-16.0, -4.0), "yaw": -28.0},
	]
	var flag_fallback := Batch.new()
	var any_flag_fallback := false
	for i in range(flag_points.size()):
		var fp: Vector2 = flag_points[i]["pos"]
		var fy := ArchipelagoData.outer_surface_y(spec, fp.x, fp.y)
		var flag_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/coastal_flagpost.glb", 4.65, Color(0.54, 0.74, 0.88))
		if flag_glb:
			flag_glb.name = "CoastalFlagpost_%d" % i
			flag_glb.position = Vector3(fp.x, fy - 0.12, fp.y)
			flag_glb.rotation_degrees.y = float(flag_points[i]["yaw"])
			detail.add_child(flag_glb)
		else:
			any_flag_fallback = true
			flag_fallback.pole(Vector3(fp.x, fy, fp.y), Vector3(fp.x, fy + 4.4, fp.y), 0.09, 0.06, Color("f2efe6"), 6)
			flag_fallback.quad(Vector3(fp.x, fy + 4.2, fp.y), Vector3(fp.x + 1.5, fy + 3.9, fp.y + 0.4), Vector3(fp.x + 1.4, fy + 3.1, fp.y + 0.4), Vector3(fp.x, fy + 3.3, fp.y), Color("e05442"))
	if any_flag_fallback:
		flag_fallback.finish(detail, "CoastalFlags", shared_mats["stone"], false)

	var lh_bench := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/scenic_bench.glb", 1.15, Color(0.54, 0.74, 0.88))
	if lh_bench:
		lh_bench.name = "HeadlandBench"
		var bp := Vector2(11.6, -2.8)
		lh_bench.position = Vector3(bp.x, ArchipelagoData.outer_surface_y(spec, bp.x, bp.y) - 0.06, bp.y)
		lh_bench.rotation_degrees.y = 42.0
		lh_bench.scale = Vector3(1.20, 1.0, 1.0)
		detail.add_child(lh_bench)

	var letter_x := peak.x + 4.4
	var letter_z := peak.y - 3.6
	return Vector3(letter_x, ArchipelagoData.outer_surface_y(spec, letter_x, letter_z), letter_z)

# --- Theme 2: Golden Terraces Island ---
static func _build_terraces_theme(
	silhouette: Node3D,
	detail: Node3D,
	spec: Dictionary,
	shared_mats: Dictionary,
	water_shader: Shader,
	anim_handles: Dictionary
) -> Vector3:
	# Red-roofed hillside barn & silo on its leveled upper-west terrace pad + stone foundation plinth
	var barn_p := Vector2(-9.5, -10.5)
	var barn_y := ArchipelagoData.outer_surface_y(spec, barn_p.x, barn_p.y)
	var barn_root := Node3D.new()
	barn_root.position = Vector3(barn_p.x, barn_y - 0.14, barn_p.y)
	barn_root.rotation_degrees.y = 22.0
	silhouette.add_child(barn_root)
	var barn_plinth := Batch.new()
	barn_plinth.box(Vector3(0.0, -0.50, 0.0), Vector3(7.4, 1.25, 5.6), Color("b9b3a6"))
	barn_plinth.finish(barn_root, "TerraceBarnFoundation", shared_mats["stone"])

	var barn_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/buildings/terrace_barn.glb", 8.8, Color(0.58, 0.74, 0.86))
	if barn_glb:
		barn_root.add_child(barn_glb)
	else:
		var b := Batch.new()
		b.box(Vector3(0, 2.2, 0), Vector3(7.2, 4.4, 5.4), Color("f7efde"))
		b.box(Vector3(0, 5.0, 0), Vector3(8.0, 1.9, 6.2), Color("c95439"))
		b.finish(barn_root, "TerraceBarn", shared_mats["stone"])
	var barn_lamp_world: Vector3 = (spec["center"] as Vector3) + barn_root.position + (barn_root.basis * Vector3(0.0, 2.6, 2.8))
	NightLightsScript.bind_building_glow(barn_root, barn_lamp_world, 4.4, anim_handles["night_buildings"])
	NightLightsScript.add_glow_fixture(barn_root, Vector3(0.0, 3.1, 2.85), 0.14, 1.05, Color("e2dbc8"), Color("ffec9e") * 1.4, Color(1.0, 0.74, 0.32, 1.0), 0.92, anim_handles["night_fixtures"], "BarnPorchLamp", 13.0, 2.25)

	var barn_body := StaticBody3D.new()
	var barn_col := CollisionShape3D.new()
	var barn_shape := BoxShape3D.new()
	barn_shape.size = Vector3(7.4, 5.2, 5.6)
	barn_col.shape = barn_shape
	barn_col.position = Vector3(0, 2.6, 0)
	barn_body.add_child(barn_col)
	barn_root.add_child(barn_body)
	anim_handles["obstacles"].append(ViewObstacle.new(barn_root, Vector3(0.0, 3.6, 0.0), Vector3(4.6, 4.4, 3.8)))

	# Stepped irrigation canal water ribbon down the east terraces
	var canal_st := SurfaceTool.new()
	canal_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	for i in range(28):
		var z := lerpf(-22.0, 22.0, float(i) / 27.0)
		var cx := 8.0 + sin(z * 0.12) * 3.0
		var cy := ArchipelagoData.outer_surface_y(spec, cx, z) + 0.18
		var pl := Vector3(cx - 1.25, cy, z)
		var pr := Vector3(cx + 1.25, cy, z)
		if i > 0:
			canal_st.set_uv(Vector2(0, i - 1)); canal_st.add_vertex(prev_l)
			canal_st.set_uv(Vector2(1, i - 1)); canal_st.add_vertex(prev_r)
			canal_st.set_uv(Vector2(1, i)); canal_st.add_vertex(pr)
			canal_st.set_uv(Vector2(0, i - 1)); canal_st.add_vertex(prev_l)
			canal_st.set_uv(Vector2(1, i)); canal_st.add_vertex(pr)
			canal_st.set_uv(Vector2(0, i)); canal_st.add_vertex(pl)
		prev_l = pl
		prev_r = pr
	canal_st.generate_normals()
	var canal_mi := MeshInstance3D.new()
	canal_mi.name = "TerraceCanal"
	canal_mi.mesh = canal_st.commit()
	var wmat := ShaderMaterial.new()
	wmat.shader = water_shader
	canal_mi.material_override = wmat
	canal_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	silhouette.add_child(canal_mi)

	# Turning giant wooden waterwheel beside the canal (pure 360-symmetrical 3D wheel + stationary timber axle cradle)
	var ww_x := 9.8
	var ww_z := 2.0
	var ww_ground := ArchipelagoData.outer_surface_y(spec, ww_x, ww_z)
	var ww_y := ww_ground + 2.65
	var cradle := Batch.new()
	# Stationary timber A-frame axle support anchored on the east bank (x = ww_x + 1.15) so spinning wheel clears plinth by ~0.20m
	var bx := ww_x + 1.15
	cradle.pole(Vector3(bx, ww_ground - 0.4, ww_z - 1.45), Vector3(bx, ww_y + 0.12, ww_z), 0.18, 0.14, Color("7d5232"), 8)
	cradle.pole(Vector3(bx, ww_ground - 0.4, ww_z + 1.45), Vector3(bx, ww_y + 0.12, ww_z), 0.18, 0.14, Color("7d5232"), 8)
	cradle.pole(Vector3(bx + 0.22, ww_y, ww_z), Vector3(ww_x - 0.22, ww_y, ww_z), 0.16, 0.16, Color("5a3b24"), 10)
	cradle.box(Vector3(bx, ww_ground + 0.05, ww_z), Vector3(0.75, 0.55, 3.25), Color("b8b2a4"))
	cradle.finish(silhouette, "WaterwheelCradle", shared_mats["stone"])

	var ww_pivot := Node3D.new()
	ww_pivot.name = "Waterwheel"
	ww_pivot.position = Vector3(ww_x, ww_y, ww_z)
	silhouette.add_child(ww_pivot)
	var ww_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/waterwheel.glb", 5.6, Color(0.56, 0.72, 0.84))
	if ww_glb:
		ww_glb.name = "WaterwheelModel"
		ww_glb.position = Vector3(0.0, -2.8, 0.0) # Shift bottom-center pivot so hub aligns with ww_pivot origin
		ww_pivot.add_child(ww_glb)
	else:
		var wb := Batch.new()
		for i in range(10):
			var a := float(i) * TAU / 10.0
			var p1 := Vector3(0.0, cos(a) * 2.8, sin(a) * 2.8)
			var p2 := Vector3(0.0, cos(a + TAU / 10.0) * 2.8, sin(a + TAU / 10.0) * 2.8)
			wb.pole(Vector3.ZERO, p1, 0.11, 0.09, Color("9a653c"), 6)
			wb.pole(p1, p2, 0.14, 0.14, Color("7e4d2b"), 6)
			wb.box(p1, Vector3(0.85, 0.16, 0.55), Color("b8804e"), Basis(Vector3.RIGHT, a))
		wb.finish(ww_pivot, "WaterwheelMesh", shared_mats["stone"])
	anim_handles["waterwheel"] = ww_pivot

	# Golden tied wheat haystacks & harvest farm wagon positioned strictly on flat terrace centers
	var hay_spots := [
		{"pos": Vector2(-15.0, 2.0), "h": 2.30, "yaw": 15.0},
		{"pos": Vector2(-12.0, 12.2), "h": 2.15, "yaw": 74.0},
		{"pos": Vector2(-3.0, 14.0), "h": 2.35, "yaw": -38.0},
		{"pos": Vector2(16.0, -10.8), "h": 2.20, "yaw": 122.0},
		{"pos": Vector2(-18.0, -14.0), "h": 2.40, "yaw": -85.0},
		{"pos": Vector2(2.0, -13.2), "h": 2.10, "yaw": 48.0},
	]
	var hay_fallback := Batch.new()
	var any_hay_fallback := false
	for i in range(hay_spots.size()):
		var hp: Vector2 = hay_spots[i]["pos"]
		var hy := _min_footprint_y(spec, hp, 1.05, 1.05) - 0.06
		var hay_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/golden_haystack.glb", float(hay_spots[i]["h"]), Color(0.58, 0.74, 0.84))
		if hay_glb:
			hay_glb.name = "Haystack_%d" % i
			hay_glb.position = Vector3(hp.x, hy, hp.y)
			hay_glb.rotation_degrees.y = float(hay_spots[i]["yaw"])
			detail.add_child(hay_glb)
		else:
			any_hay_fallback = true
			hay_fallback.pole(Vector3(hp.x, hy, hp.y), Vector3(hp.x, hy + 1.4, hp.y), 1.35, 1.1, Color("e6bd4e"), 10)
			hay_fallback.pole(Vector3(hp.x, hy + 1.4, hp.y), Vector3(hp.x, hy + 2.3, hp.y), 1.12, 0.18, Color("d9aa3c"), 10)
	if any_hay_fallback:
		hay_fallback.finish(detail, "Haystacks", shared_mats["stone"], false)

	var barn_wagon := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/windmill_wagon.glb", 1.72, Color(0.58, 0.74, 0.86))
	if barn_wagon:
		barn_wagon.name = "TerraceHarvestWagon"
		var wp := Vector2(-2.8, -8.6)
		barn_wagon.position = Vector3(wp.x, ArchipelagoData.outer_surface_y(spec, wp.x, wp.y) - 0.06, wp.y)
		barn_wagon.rotation_degrees.y = -24.0
		detail.add_child(barn_wagon)

	# Pair of wild meadow rabbits nibbling along the sunlit wheat-terrace verge
	var rab_spots := [
		{"pos": Vector2(4.6, 5.4), "yaw": -125.0, "phase": 0.15},
		{"pos": Vector2(-5.2, 2.4), "yaw": 48.0, "phase": 0.62},
	]
	for ri in range(rab_spots.size()):
		var rp: Vector2 = rab_spots[ri]["pos"]
		var ry := ArchipelagoData.outer_surface_y(spec, rp.x, rp.y)
		var rab_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/animals/meadow_rabbit.glb", 0.40, Color(0.56, 0.74, 0.86))
		if rab_glb:
			rab_glb.name = "TerraceRabbit_%d" % ri
			var base_p := Vector3(rp.x, ry - 0.01, rp.y)
			rab_glb.position = base_p
			rab_glb.rotation_degrees.y = float(rab_spots[ri]["yaw"])
			ModelStyleHelper.apply_distance_cull(rab_glb, 55.0)
			detail.add_child(rab_glb)
			anim_handles["ambient_critters"].append({
				"node": rab_glb,
				"kind": "rabbit",
				"base_pos": base_p,
				"base_yaw": rab_glb.rotation.y,
				"phase": float(rab_spots[ri]["phase"]),
			})

	var lx := barn_p.x + 1.5
	var lz := barn_p.y + 4.4
	return Vector3(lx, ArchipelagoData.outer_surface_y(spec, lx, lz), lz)

# --- Theme 3: Cloud Hotspring Island ---
static func _build_hotspring_theme(
	silhouette: Node3D,
	detail: Node3D,
	spec: Dictionary,
	shared_mats: Dictionary,
	water_shader: Shader,
	anim_handles: Dictionary
) -> Vector3:
	# 1. 3 terraced volcanic-stone thermal pools (battered stone retaining walls on downhill arcs,
	#    submerged dark-slate basin floor, crystal turquoise water tucked strictly inside stone coping)
	var wmat := ShaderMaterial.new()
	wmat.shader = water_shader
	var basin_batch := Batch.new()
	var basin_col_body := StaticBody3D.new()
	basin_col_body.name = "ThermalPoolRetainingColliders"
	basin_col_body.set_collision_layer_value(2, true)
	silhouette.add_child(basin_col_body)

	var pool_water_ys: Array[float] = []
	var pool_water_rs: Array[float] = []
	for idx in range(HOTSPRING_POOLS.size()):
		var p: Vector3 = HOTSPRING_POOLS[idx]
		var water_y := hotspring_pool_water_y(spec, idx)
		var r_water := p.z * HOTSPRING_POOL_WATER_RAD_SCALE[idx]
		pool_water_ys.append(water_y)
		pool_water_rs.append(r_water)

		var disc := MeshInstance3D.new()
		disc.name = "ThermalPoolWater_%d" % idx
		var cm := CylinderMesh.new()
		cm.top_radius = r_water
		cm.bottom_radius = r_water
		cm.height = 0.06
		cm.radial_segments = 24
		disc.mesh = cm
		disc.position = Vector3(p.x, water_y, p.y)
		disc.material_override = wmat
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		silhouette.add_child(disc)

		# Sculpted dark volcanic-stone terraced basin, submerged floor & downhill battered Ishigaki wall
		var segs := 24
		var r_in := r_water - 0.14
		var r_out := p.z * 0.94
		var r_bot := p.z * 1.07
		var floor_y := water_y - 0.36
		var floor_col := Color("43555f")
		var wall_dark := Color("59636c")
		var wall_mid := Color("737d87")
		var coping_light := Color("8d969f")
		var floor_center := Vector3(p.x, floor_y, p.y)

		var in_top: Array[Vector3] = []
		var in_bot: Array[Vector3] = []
		var out_top: Array[Vector3] = []
		var out_bot: Array[Vector3] = []
		var needs_wall: Array[bool] = []
		for s in range(segs):
			var a := float(s) * TAU / float(segs)
			var ca := cos(a)
			var sa := sin(a)
			var ox := p.x + ca * r_out
			var oz := p.y + sa * r_out
			var bx := p.x + ca * r_bot
			var bz := p.y + sa * r_bot
			var ix := p.x + ca * r_in
			var iz := p.y + sa * r_in
			var ty_out := ArchipelagoData.outer_surface_y(spec, ox, oz)
			var ty_bot := ArchipelagoData.outer_surface_y(spec, bx, bz)
			var ty_in := ArchipelagoData.outer_surface_y(spec, ix, iz)
			var rock_wob := 0.05 * sin(float(s) * 2.3 + float(idx) * 1.7)
			var is_downhill := minf(ty_out, ty_in) < water_y + 0.24
			needs_wall.append(is_downhill)
			var rim_y := water_y + 0.26 + rock_wob if is_downhill else maxf(water_y + 0.22, ty_out + 0.05)
			var skirt_y := minf(ty_out, ty_bot) - 0.95
			in_top.append(Vector3(ix, rim_y, iz))
			in_bot.append(Vector3(ix, floor_y - 0.18, iz))
			out_top.append(Vector3(ox, rim_y - 0.03, oz))
			out_bot.append(Vector3(bx, minf(skirt_y, floor_y - 0.28), bz))

		for s in range(segs):
			var ns := (s + 1) % segs
			# Submerged rock basin floor prevents any hollow underside on downhill slopes
			basin_batch.triangle(floor_center, in_bot[ns], in_bot[s], floor_col)
			var shade := 0.5 + 0.45 * sin(float(s) * 1.9 + float(idx))
			var c_top := wall_mid.lerp(coping_light, shade)
			var c_wall := wall_dark.lerp(wall_mid, shade * 0.85)
			# Coping stone crown & inner basin lip
			basin_batch.quad(in_top[s], in_top[ns], out_top[ns], out_top[s], c_top)
			basin_batch.quad(in_bot[s], in_bot[ns], in_top[ns], in_top[s], wall_dark)
			# Battered outer volcanic stone retaining wall descending deep into hillside
			basin_batch.quad(out_top[s], out_top[ns], out_bot[ns], out_bot[s], c_wall)
			# Add solid perimeter collider along downhill retaining arcs so players cannot walk under water
			if needs_wall[s] or needs_wall[ns]:
				var mid_top := out_top[s].lerp(out_top[ns], 0.5)
				var mid_in := in_top[s].lerp(in_top[ns], 0.5)
				var seg_c := mid_top.lerp(mid_in, 0.45)
				var mid_bot_y := minf(out_bot[s].y, out_bot[ns].y)
				var wall_h := maxf(0.65, seg_c.y - mid_bot_y)
				var seg_dir := (out_top[ns] - out_top[s])
				var seg_len := Vector2(seg_dir.x, seg_dir.z).length() + 0.18
				var col_s := CollisionShape3D.new()
				var box_s := BoxShape3D.new()
				box_s.size = Vector3(seg_len, wall_h, maxf(0.55, r_out - r_in + 0.15))
				col_s.shape = box_s
				var yaw_s := atan2(-seg_dir.z, seg_dir.x)
				col_s.transform = Transform3D(Basis(Vector3.UP, yaw_s), Vector3(seg_c.x, seg_c.y - wall_h * 0.5, seg_c.z))
				basin_col_body.add_child(col_s)
	basin_batch.finish(silhouette, "ThermalPoolBasins", shared_mats["stone"])

	# 2. Volumetric Ghibli hotspring steam:
	#    a) ~72 rising, spiraling, expanding camera-facing FBM steam wisps (24 per pool, 1 MultiMesh draw call)
	#    b) 3 water-hugging gossamer mist veils (+0.14m above each pool surface)
	#    Both materials expose steam_tint & night_warmth and are registered in anim_handles["hotspring_steam_mats"].
	var plume_mat := ShaderMaterial.new()
	plume_mat.shader = HOTSPRING_STEAM_SHADER
	plume_mat.set_shader_parameter("surface_veil", false)
	plume_mat.set_shader_parameter("steam_tint", Color(0.96, 0.97, 1.0))
	plume_mat.set_shader_parameter("night_warmth", 0.0)
	plume_mat.set_shader_parameter("density", 0.44)
	plume_mat.set_shader_parameter("rise_height", 4.35)
	plume_mat.set_shader_parameter("soft_depth_range", 1.15)
	plume_mat.set_shader_parameter("drift_speed", 1.0)

	var veil_mat := ShaderMaterial.new()
	veil_mat.shader = HOTSPRING_STEAM_SHADER
	veil_mat.set_shader_parameter("surface_veil", true)
	veil_mat.set_shader_parameter("steam_tint", Color(0.96, 0.97, 1.0))
	veil_mat.set_shader_parameter("night_warmth", 0.0)
	veil_mat.set_shader_parameter("density", 0.34)
	veil_mat.set_shader_parameter("soft_depth_range", 0.65)
	veil_mat.set_shader_parameter("drift_speed", 0.85)

	anim_handles["hotspring_steam_mats"].append(plume_mat)
	anim_handles["hotspring_steam_mats"].append(veil_mat)

	var steam_rng := RandomNumberGenerator.new()
	steam_rng.seed = 20260731
	var wisps_per_pool := 24
	var total_wisps := HOTSPRING_POOLS.size() * wisps_per_pool
	var steam_mm := MultiMesh.new()
	steam_mm.transform_format = MultiMesh.TRANSFORM_3D
	steam_mm.use_custom_data = true
	var wisp_quad := QuadMesh.new()
	wisp_quad.size = Vector2(1.0, 1.0)
	steam_mm.mesh = wisp_quad
	steam_mm.instance_count = total_wisps

	var wisp_idx := 0
	for idx in range(HOTSPRING_POOLS.size()):
		var p: Vector3 = HOTSPRING_POOLS[idx]
		var water_y: float = pool_water_ys[idx]
		var r_water: float = pool_water_rs[idx]

		# Surface-hugging gossamer veil (+0.14m above pool water)
		var veil_mi := MeshInstance3D.new()
		veil_mi.name = "HotspringWaterVeil_%d" % idx
		var veil_mesh := PlaneMesh.new()
		veil_mesh.size = Vector2(r_water * 1.92, r_water * 1.92)
		veil_mesh.subdivide_width = 6
		veil_mesh.subdivide_depth = 6
		veil_mi.mesh = veil_mesh
		veil_mi.position = Vector3(p.x, water_y + 0.14, p.y)
		veil_mi.material_override = veil_mat
		veil_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		detail.add_child(veil_mi)

		# Distribute 24 rising soft wisps over the genuine open-water surface of this pool
		for k in range(wisps_per_pool):
			var wx := p.x
			var wz := p.y
			for _try in range(18):
				var ang := steam_rng.randf_range(0.0, TAU)
				var rr := sqrt(steam_rng.randf_range(0.02, 0.72)) * r_water
				var cx := p.x + cos(ang) * rr
				var cz := p.y + sin(ang) * rr
				if ArchipelagoData.outer_surface_y(spec, cx, cz) <= water_y + 0.08:
					wx = cx
					wz = cz
					break
			var base_y := water_y + steam_rng.randf_range(0.05, 0.22)
			steam_mm.set_instance_transform(wisp_idx, Transform3D(Basis.IDENTITY, Vector3(wx, base_y, wz)))
			var phase := fposmod((float(k) + steam_rng.randf_range(-0.32, 0.32)) / float(wisps_per_pool), 1.0)
			var speed := steam_rng.randf_range(0.068, 0.108)
			var base_r := steam_rng.randf_range(2.35, 3.65)
			var seed_v := steam_rng.randf()
			steam_mm.set_instance_custom_data(wisp_idx, Color(phase, speed, base_r, seed_v))
			wisp_idx += 1

	var steam_mmi := MultiMeshInstance3D.new()
	steam_mmi.name = "HotspringSteamPlumes"
	steam_mmi.multimesh = steam_mm
	steam_mmi.material_override = plume_mat
	steam_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	steam_mmi.custom_aabb = AABB(Vector3(-14.0, -1.0, -15.0), Vector3(34.0, 22.0, 35.0))
	detail.add_child(steam_mmi)

	# 3. Spirited-Away inspired vermilion timber bathhouse on its leveled courtyard pad + stepped stone foundation plinth
	var house_p := Vector2(-8.0, 11.5)
	var hy := ArchipelagoData.outer_surface_y(spec, house_p.x, house_p.y)
	var house := Node3D.new()
	house.position = Vector3(house_p.x, hy - 0.14, house_p.y)
	house.rotation_degrees.y = 54.0 # Face the indigo noren entrance & hanging lanterns toward the steaming thermal pools
	silhouette.add_child(house)
	var bath_plinth := Batch.new()
	# Primary masonry plinth + stepped downhill under-veranda skirt (stays strictly clear of KeeperHome at local (+3.6, -2.4))
	bath_plinth.box(Vector3(-0.05, -0.56, 0.0), Vector3(7.5, 1.38, 6.0), Color("7d868f"))
	bath_plinth.box(Vector3(-0.45, -0.60, 0.15), Vector3(6.6, 1.46, 7.6), Color("6b747e"))
	bath_plinth.finish(house, "BathhouseFoundation", shared_mats["stone"])
	var bath_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/buildings/bathhouse.glb", 8.6, Color(0.56, 0.72, 0.86))
	if bath_glb:
		house.add_child(bath_glb)
	else:
		var b := Batch.new()
		b.box(Vector3(0, 2.3, 0), Vector3(7.4, 3.2, 5.4), Color("f7ecd9"))
		b.box(Vector3(0, 4.35, 0), Vector3(9.4, 0.55, 7.4), Color("3c4857"))
		b.finish(house, "Bathhouse", shared_mats["stone"])
	var bath_lamp_world: Vector3 = (spec["center"] as Vector3) + house.position + (house.basis * Vector3(0.0, 2.4, 2.9))
	NightLightsScript.bind_building_glow(house, bath_lamp_world, 4.8, anim_handles["night_buildings"])
	for sx in [-1.55, 1.55]:
		NightLightsScript.add_glow_fixture(house, Vector3(sx, 2.75, 2.85), 0.14, 0.98, Color("ebd5be"), Color("ffae62") * 1.4, Color(1.0, 0.64, 0.26, 1.0), 0.92, anim_handles["night_fixtures"], "BathhouseNorenLamp", 12.5, 2.10)

	var hbody := StaticBody3D.new()
	var hcol := CollisionShape3D.new()
	var hshape := BoxShape3D.new()
	hshape.size = Vector3(7.6, 4.6, 5.6)
	hcol.shape = hshape
	hcol.position = Vector3(0, 2.3, 0)
	hbody.add_child(hcol)
	house.add_child(hbody)
	anim_handles["obstacles"].append(ViewObstacle.new(house, Vector3(0.0, 3.4, 0.0), Vector3(4.8, 4.2, 3.8)))

	# 4. Mossy Japanese stone lanterns on gentle, pool-clear dry spots with solid basalt foundation stones
	var prop_plinths := Batch.new()
	var lantern_fallback := Batch.new()
	var any_lantern_fallback := false
	var lantern_pts: Array[Vector2] = [
		Vector2(-8.8, -9.8),  # Lower pool west garden terrace (slope 1.4°, off-path)
		Vector2(0.4, -10.2),  # Lower pool south-east rim (slope 4.6°, off-path)
		Vector2(-1.4, 6.2),   # Mid courtyard terrace overlooking Pool 1 (slope 9.6°, off-path)
		Vector2(15.8, 7.4),   # Upper pool east overlook (off-path, seated on basalt plinth)
		Vector2(-20.4, -12.0), # Welcoming lantern beside Torii entrance (slope 14.6°, off-path)
	]
	for i in range(lantern_pts.size()):
		var lp: Vector2 = lantern_pts[i]
		var ly := ArchipelagoData.outer_surface_y(spec, lp.x, lp.y)
		var min_ly := _min_footprint_y(spec, lp, 0.44, 0.44)
		var plinth_h := maxf(0.42, (ly + 0.04) - (min_ly - 0.38))
		prop_plinths.box(Vector3(lp.x, ly + 0.04 - plinth_h * 0.5, lp.y), Vector3(0.92, plinth_h, 0.92), Color("707982"), Basis(Vector3.UP, deg_to_rad(float(i) * 48.0 - 30.0)))
		var lan_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/stone_lantern.glb", 2.15, Color(0.54, 0.72, 0.84))
		if lan_glb:
			lan_glb.name = "StoneLantern_%d" % i
			lan_glb.position = Vector3(lp.x, ly + 0.02, lp.y)
			lan_glb.rotation_degrees.y = float(i) * 48.0 - 30.0
			detail.add_child(lan_glb)
			NightLightsScript.add_glow_fixture(detail, Vector3(lp.x, ly + 1.42, lp.y), 0.12, 0.88, Color("ccc7b8"), Color("ffd478") * 1.45, Color(1.0, 0.70, 0.28, 1.0), 0.92, anim_handles["night_fixtures"], "StoneLanternGlow", 10.5, 1.95)
		else:
			any_lantern_fallback = true
			lantern_fallback.pole(Vector3(lp.x, ly, lp.y), Vector3(lp.x, ly + 1.45, lp.y), 0.24, 0.18, Color("9fa6ad"), 6)
			lantern_fallback.box(Vector3(lp.x, ly + 2.0, lp.y), Vector3(0.75, 0.22, 0.75), Color("889099"))
			NightLightsScript.add_glow_fixture(detail, Vector3(lp.x, ly + 1.68, lp.y), 0.15, 0.88, Color("ccc7b8"), Color("ffd478") * 1.45, Color(1.0, 0.70, 0.28, 1.0), 0.92, anim_handles["night_fixtures"], "StoneLanternGlow", 10.5, 1.95)
	if any_lantern_fallback:
		lantern_fallback.finish(detail, "StoneLanterns", shared_mats["stone"], false)

	# 5. Hinoki bathside tub clusters strictly on flat, dry off-path slate decks outside all 3 pool basins
	var tub_spots := [
		{"pos": Vector2(-6.2, -11.0), "yaw": 26.0},
		{"pos": Vector2(-1.6, 2.6), "yaw": -46.0},
		{"pos": Vector2(3.6, 13.6), "yaw": 124.0},
	]
	for i in range(tub_spots.size()):
		var tp: Vector2 = tub_spots[i]["pos"]
		var ty := ArchipelagoData.outer_surface_y(spec, tp.x, tp.y)
		var min_ty := _min_footprint_y(spec, tp, 0.56, 0.68)
		var deck_h := maxf(0.24, (ty + 0.03) - (min_ty - 0.22))
		var t_rot := Basis(Vector3.UP, deg_to_rad(float(tub_spots[i]["yaw"])))
		prop_plinths.box(Vector3(tp.x, ty + 0.03 - deck_h * 0.5, tp.y), Vector3(1.16, deck_h, 1.44), Color("7d868f"), t_rot)
		var tub_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/hotspring_tub_set.glb", 0.44, Color(0.56, 0.72, 0.84))
		if tub_glb:
			tub_glb.name = "OnsenTubSet_%d" % i
			tub_glb.position = Vector3(tp.x, ty + 0.01, tp.y)
			tub_glb.rotation_degrees.y = float(tub_spots[i]["yaw"])
			detail.add_child(tub_glb)

	# 6. Resting bench seated flush on a level dark-slate & cedar viewing platform (zero leg hover)
	var bp := Vector2(-11.4, 3.0)
	var by := ArchipelagoData.outer_surface_y(spec, bp.x, bp.y)
	var min_by := _min_footprint_y(spec, bp, 0.75, 0.88)
	var bench_plinth_h := maxf(0.36, (by + 0.04) - (min_by - 0.32))
	var b_rot := Basis(Vector3.UP, deg_to_rad(18.0))
	prop_plinths.box(Vector3(bp.x, by + 0.04 - bench_plinth_h * 0.5, bp.y), Vector3(1.15, bench_plinth_h, 1.78), Color("767f88"), b_rot)
	prop_plinths.box(Vector3(bp.x, by + 0.055, bp.y), Vector3(1.06, 0.04, 1.68), Color("966847"), b_rot)
	var onsen_bench := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/scenic_bench.glb", 1.12, Color(0.54, 0.72, 0.84))
	if onsen_bench:
		onsen_bench.name = "OnsenBench"
		onsen_bench.position = Vector3(bp.x, by + 0.06, bp.y)
		onsen_bench.rotation_degrees.y = 18.0
		onsen_bench.scale = Vector3(1.18, 1.0, 1.0)
		detail.add_child(onsen_bench)

	# 7. Pair of Spirited-Away inspired hot-spring macaques (with tiny folded bath towels on their heads!)
	#    seated calmly right on the dry volcanic stone coping of Pool 0 and Pool 1 facing the rising warm steam
	var monkey_specs := [
		{"pool_idx": 0, "ang": -2.15, "phase": 0.4},
		{"pool_idx": 1, "ang": 0.65, "phase": 2.7},
	]
	for mi in range(monkey_specs.size()):
		var pidx: int = int(monkey_specs[mi]["pool_idx"])
		var mp: Vector3 = HOTSPRING_POOLS[pidx]
		var ang: float = float(monkey_specs[mi]["ang"])
		var coping_r := mp.z * 0.90
		var mx := mp.x + cos(ang) * coping_r
		var mz := mp.y + sin(ang) * coping_r
		var my := maxf(pool_water_ys[pidx] + 0.14, ArchipelagoData.outer_surface_y(spec, mx, mz) + 0.02)
		var mon_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/animals/onsen_monkey.glb", 0.62, Color(0.56, 0.74, 0.86))
		if mon_glb:
			mon_glb.name = "OnsenMonkey_%d" % mi
			var base_p := Vector3(mx, my, mz)
			mon_glb.position = base_p
			var face_pool := atan2(mp.x - mx, mp.y - mz)
			mon_glb.rotation.y = face_pool
			ModelStyleHelper.apply_distance_cull(mon_glb, 55.0)
			detail.add_child(mon_glb)
			anim_handles["ambient_critters"].append({
				"node": mon_glb,
				"kind": "monkey",
				"base_pos": base_p,
				"base_yaw": face_pool,
				"phase": float(monkey_specs[mi]["phase"]),
			})

	prop_plinths.finish(detail, "OnsenPropPlinths", shared_mats["stone"])

	var lx := house_p.x + 4.0
	var lz := house_p.y - 4.2
	return Vector3(lx, ArchipelagoData.outer_surface_y(spec, lx, lz), lz)

# --- Theme 4: Starlight Observatory Ruins Island ---
static func _build_observatory_theme(
	silhouette: Node3D,
	detail: Node3D,
	spec: Dictionary,
	shared_mats: Dictionary,
	anim_handles: Dictionary
) -> Vector3:
	var summit_y := ArchipelagoData.outer_surface_y(spec, 0.0, 0.0)
	var plaza := Node3D.new()
	plaza.name = "StarlightPlaza"
	plaza.position = Vector3(0.0, summit_y, 0.0)
	silhouette.add_child(plaza)

	# Laputa-inspired ancient pale-marble circular colonnade ruins (hollow center for astrolabe!)
	var ruins_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/buildings/observatory_ruins.glb", 13.8, Color(0.58, 0.72, 0.90))
	if ruins_glb:
		# Sink the sculpted cloud-cradle rim smoothly into the summit plateau so stone steps meet the path cleanly.
		ruins_glb.position = Vector3(0.0, -3.2, 0.0)
		ruins_glb.rotation_degrees.y = -32.0
		plaza.add_child(ruins_glb)
		anim_handles["obstacles"].append(ViewObstacle.new(ruins_glb, Vector3(0.0, 4.6, 0.0), Vector3(9.8, 5.8, 9.8)))
	else:
		var b := Batch.new()
		b.pole(Vector3(0, -0.3, 0), Vector3(0, 0.55, 0), 9.2, 8.8, Color("ebe7dc"), 20)
		b.finish(plaza, "AncientColonnade", shared_mats["stone"])

	# Giant slowly turning brass Astrolabe floating proudly above the ancient marble colonnade
	var astro_outer := Node3D.new()
	astro_outer.name = "AstrolabeOuter"
	astro_outer.position = Vector3(0.0, 9.6, 0.0)
	plaza.add_child(astro_outer)
	var ring_b := Batch.new()
	for ring_idx in range(2):
		var rot := Basis(Vector3.RIGHT, 0.45) if ring_idx == 0 else Basis(Vector3.FORWARD, 0.78)
		var r := 4.4 if ring_idx == 0 else 3.55
		for s in range(20):
			var a1 := float(s) * TAU / 20.0
			var a2 := float(s + 1) * TAU / 20.0
			var p1 := rot * Vector3(cos(a1) * r, sin(a1) * r, 0.0)
			var p2 := rot * Vector3(cos(a2) * r, sin(a2) * r, 0.0)
			ring_b.pole(p1, p2, 0.16, 0.16, Color("dfb458"), 6)
	ring_b.finish(astro_outer, "BrassRingsOuter", shared_mats["stone"])
	anim_handles["astrolabe_outer"] = astro_outer

	var astro_inner := Node3D.new()
	astro_inner.name = "AstrolabeInner"
	astro_outer.add_child(astro_inner)
	var inner_b := Batch.new()
	for s in range(16):
		var a1 := float(s) * TAU / 16.0
		var a2 := float(s + 1) * TAU / 16.0
		inner_b.pole(Vector3(cos(a1) * 2.35, 0.0, sin(a1) * 2.35), Vector3(cos(a2) * 2.35, 0.0, sin(a2) * 2.35), 0.14, 0.14, Color("f5cf74"), 6)
	inner_b.finish(astro_inner, "BrassRingInner", shared_mats["stone"])
	anim_handles["astrolabe_inner"] = astro_inner

	# Luminous star core + ethereal night starlight halo & perimeter crystal clusters
	NightLightsScript.add_glow_fixture(
		astro_inner,
		Vector3.ZERO,
		0.80,
		2.65,
		Color("b2d9f5"),
		Color("e0f6ff") * 1.45,
		Color(0.54, 0.84, 1.0, 1.0),
		1.15,
		anim_handles["night_fixtures"],
		"AstrolabeStarCore",
		18.0,
		2.60
	)
	var star_mat := StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.albedo_color = Color("bfe3ff")
	anim_handles["night_glow_mats"].append(star_mat)

	# Luminous ancient marble-pedestal starlight crystal clusters in DetailRoot
	for i in range(6):
		var a := float(i) * TAU / 6.0 + 0.3
		var cx := cos(a) * 17.0
		var cz := sin(a) * 17.0
		var cy := ArchipelagoData.outer_surface_y(spec, cx, cz)
		var crys_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/starlight_crystal.glb", 3.25, Color(0.56, 0.74, 0.94))
		if crys_glb:
			crys_glb.name = "StarlightCrystal_%d" % i
			crys_glb.position = Vector3(cx, cy - 0.14, cz)
			crys_glb.rotation_degrees.y = float(i) * 58.0
			detail.add_child(crys_glb)
		else:
			var crys := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(1.1, 2.8, 1.1)
			crys.mesh = pm
			crys.position = Vector3(cx, cy + 1.2, cz)
			crys.rotation_degrees = Vector3(10.0, float(i) * 58.0, -8.0)
			crys.material_override = star_mat
			crys.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			detail.add_child(crys)

	return Vector3(-5.8, summit_y + 0.55, 5.2)

static func _min_footprint_y(spec: Dictionary, p: Vector2, rx: float, rz: float) -> float:
	var best := ArchipelagoData.outer_surface_y(spec, p.x, p.y)
	for dx in [-1.0, 1.0]:
		for dz in [-1.0, 1.0]:
			best = minf(best, ArchipelagoData.outer_surface_y(spec, p.x + dx * rx, p.y + dz * rz))
	return best

static func _is_flora_clear(spec: Dictionary, x: float, z: float, min_landmark_pad: float = 0.0) -> bool:
	var theme: String = spec["theme"]
	var v := Vector2(x, z)
	var dock_p: Vector3 = spec["dock_local"]
	if v.distance_to(Vector2(dock_p.x, dock_p.z)) < 6.5 + min_landmark_pad:
		return false
	# Keep every island's handcrafted scenic winding path clear of trees, bushes & boulders
	if min_landmark_pad >= 0.0 and ArchipelagoData.outer_path_weight(spec, x, z) > 0.26:
		return false
	if theme == "lighthouse":
		if v.distance_to(Vector2(-8.0, 7.0)) < 8.0 + min_landmark_pad:
			return false
		if v.distance_to(Vector2(1.4, 11.2)) < 5.2 + min_landmark_pad * 0.5:
			return false
		if v.distance_to(Vector2(18.5, 6.0)) < 3.4 + min_landmark_pad * 0.45: # Cliffside overlook deck
			return false
		if v.distance_to(Vector2(21.5, -7.8)) < 2.8 + min_landmark_pad * 0.45: # Fishing net drying rack
			return false
		for fp in [
			Vector2(10.0, -6.0), Vector2(16.0, -12.0), Vector2(-16.0, -4.0),
			Vector2(11.6, -2.8), Vector2(-3.6, 3.4), Vector2(0.8, 4.6), Vector2(2.6, 3.2),
			Vector2(14.5, -14.8), Vector2(-13.8, -8.5),
		]:
			if v.distance_to(fp) < 2.2 + min_landmark_pad * 0.4:
				return false
	elif theme == "terraces":
		if absf(x - (8.0 + sin(z * 0.12) * 3.0)) < 3.4 + min_landmark_pad * 0.5:
			return false
		if v.distance_to(Vector2(-9.5, -10.5)) < 7.8 + min_landmark_pad:
			return false
		if v.distance_to(Vector2(10.4, 2.0)) < 4.4 + min_landmark_pad * 0.5:
			return false
		for tp in [Vector2(-15.0, 2.0), Vector2(-12.0, 12.2), Vector2(-3.0, 14.0), Vector2(16.0, -10.8), Vector2(-18.0, -14.0), Vector2(2.0, -13.2), Vector2(-2.8, -8.6), Vector2(-8.0, -6.1), Vector2(-4.4, -4.4), Vector2(-2.4, -4.0)]:
			if v.distance_to(tp) < 2.5 + min_landmark_pad * 0.4:
				return false
	elif theme == "hotspring":
		if v.distance_to(Vector2(-8.0, 11.5)) < 6.6 + min_landmark_pad * 0.5:
			return false
		for pool: Vector3 in HOTSPRING_POOLS:
			if v.distance_to(Vector2(pool.x, pool.y)) < pool.z + 1.15 + min_landmark_pad * 0.4:
				return false
		for hp in [
			Vector2(-8.8, -9.8), Vector2(0.4, -10.2), Vector2(-1.4, 6.2), Vector2(15.8, 7.4), Vector2(-20.4, -12.0),
			Vector2(-6.2, -11.0), Vector2(-1.6, 2.6), Vector2(3.6, 13.6), Vector2(-11.4, 3.0), Vector2(-4.0, 7.3),
			Vector2(-17.84, -12.71), Vector2(-21.0, -18.0), Vector2(-15.0, -7.0), Vector2(-4.4, 4.5),
			Vector2(-7.8, 7.2), Vector2(-6.8, 5.8),
		]:
			if v.distance_to(hp) < 2.25 + min_landmark_pad * 0.4:
				return false
	elif theme == "observatory":
		if v.length() < 12.6 + min_landmark_pad:
			return false
		if v.distance_to(Vector2(-5.8, 5.2)) < 2.6 + min_landmark_pad * 0.4:
			return false
		for ci in range(6):
			var ca := float(ci) * TAU / 6.0 + 0.3
			if v.distance_to(Vector2(cos(ca) * 17.0, sin(ca) * 17.0)) < 2.8 + min_landmark_pad * 0.4:
				return false
		# Keep fallen marble columns, outer-ring benches & raised starlight planters free of colliding trees/boulders
		for op in [
			Vector2(-14.5, -13.5), Vector2(15.5, 12.0), Vector2(13.8, -14.8), Vector2(-19.5, 4.5),
			Vector2(17.2, 6.2), Vector2(6.5, 18.2), Vector2(-16.2, -9.8), Vector2(9.2, -16.8),
		]:
			if v.distance_to(op) < 2.35 + min_landmark_pad * 0.4:
				return false
	return true

static func _build_island_flora(detail: Node3D, distant_grove: Node3D, silhouette: Node3D, spec: Dictionary) -> Array[Vector2]:
	var theme: String = spec["theme"]
	var rx: float = spec["radius_x"]
	var rz: float = spec["radius_z"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(spec["key"]) ^ 9127

	# 1. Biome-specific groves with matching near and distant trees.
	var primary_trees: Array[Dictionary] = []
	var secondary_trees: Array[Dictionary] = []
	var bamboo_groves: Array[Dictionary] = []
	var tree_target := 56
	if theme == "lighthouse":
		tree_target = 66
	elif theme == "terraces":
		tree_target = 64
	elif theme == "observatory":
		tree_target = 58
	var placed := 0
	var attempts := 0
	var tree_positions: Array[Vector2] = []
	var min_tree_sep := 3.35 if theme != "hotspring" else 3.6

	# On Observatory, seed a lush ring of starlight ancient trees & pines framing the ruins and SW arrival slope first!
	if theme == "observatory":
		var ring_angles := [-2.85, -2.35, -1.75, -1.15, -0.55, 0.08, 0.65, 1.28, 1.88, 2.92]
		for ra_i in range(ring_angles.size()):
			var ra := float(ring_angles[ra_i]) + rng.randf_range(-0.08, 0.08)
			var rrad := rng.randf_range(0.62, 0.80) if ra_i % 2 == 0 else rng.randf_range(0.50, 0.68)
			var tx := cos(ra) * rx * rrad
			var tz := sin(ra) * rz * rrad
			if not _is_flora_clear(spec, tx, tz, 2.0):
				continue
			var ty := ArchipelagoData.outer_surface_y(spec, tx, tz)
			if ty < 0.2:
				continue
			tree_positions.append(Vector2(tx, tz))
			var entry := {
				"pos": Vector3(tx, ty - 0.18, tz),
				"h": rng.randf_range(5.4, 8.2),
				"yaw": rng.randf_range(0.0, TAU),
				"tilt_x": rng.randf_range(-0.035, 0.035),
				"tilt_z": rng.randf_range(-0.035, 0.035),
				"xz_scale": rng.randf_range(0.95, 1.15),
			}
			if ra_i % 3 != 0:
				primary_trees.append(entry)
			else:
				secondary_trees.append(entry)
			placed += 1

	while placed < tree_target and attempts < 960:
		attempts += 1
		var ang := rng.randf_range(0.0, TAU)
		var rad := sqrt(rng.randf_range(0.16, 0.85))
		var x := cos(ang) * rx * rad
		var z := sin(ang) * rz * rad
		if not _is_flora_clear(spec, x, z, 2.0 if theme != "hotspring" else 2.2):
			continue
		var y := ArchipelagoData.outer_surface_y(spec, x, z)
		if y < 0.0:
			continue
		var too_close := false
		for tp in tree_positions:
			if tp.distance_to(Vector2(x, z)) < min_tree_sep:
				too_close = true
				break
		if too_close:
			continue
		tree_positions.append(Vector2(x, z))
		var entry := {
			"pos": Vector3(x, y - 0.18, z),
			"h": rng.randf_range(4.8, 7.8),
			"yaw": rng.randf_range(0.0, TAU),
			"tilt_x": rng.randf_range(-0.04, 0.04),
			"tilt_z": rng.randf_range(-0.04, 0.04),
			"xz_scale": rng.randf_range(0.92, 1.12),
		}
		if theme == "hotspring" and rng.randf() < 0.36:
			entry["h"] = rng.randf_range(4.2, 6.2)
			bamboo_groves.append(entry)
		elif rng.randf() < 0.64:
			primary_trees.append(entry)
		else:
			secondary_trees.append(entry)
		placed += 1

	var TreeLib := preload("res://scripts/scenery/ghibli_tree_library.gd")
	if theme == "lighthouse":
		TreeLib.build_tree_batch(detail, "IslandCoastalPine", "pine", primary_trees, 0.78, true, true, true, distant_grove)
		TreeLib.build_tree_batch(detail, "IslandMeadowOak", "oak", secondary_trees, 0.74, true, true, true, distant_grove)
	elif theme == "terraces":
		TreeLib.build_tree_batch(detail, "IslandTerraceOak", "oak", primary_trees, 0.76, true, true, true, distant_grove)
		TreeLib.build_tree_batch(detail, "IslandTerracePine", "pine", secondary_trees, 0.68, true, true, true, distant_grove)
	elif theme == "hotspring":
		TreeLib.build_tree_batch(detail, "IslandOnsenMaple", "maple", primary_trees, 0.76, true, true, false, distant_grove)
		TreeLib.build_tree_batch(detail, "IslandOnsenPine", "pine", secondary_trees, 0.64, true, true, true, distant_grove)
		var bamboo := NatureBatchHelper.build_multimesh_batch(silhouette, "IslandBambooGroves", "res://assets/models/nature/bamboo_grove.glb", bamboo_groves, 0.46, 2, true, false)
		TreeLib.add_understory_lod(bamboo, bamboo_groves, true)
	else: # observatory
		TreeLib.build_tree_batch(detail, "IslandAncient", "ancient", primary_trees, 0.68, true, true, true, distant_grove)
		TreeLib.build_tree_batch(detail, "IslandStarlightPine", "pine", secondary_trees, 0.72, true, true, true, distant_grove)

	# 2. Rich 3D undergrowth: flowering shrubs, mossy limestone boulders & vibrant wildflower clumps
	var bushes: Array[Dictionary] = []
	var boulders: Array[Dictionary] = []
	var flowers: Array[Dictionary] = []

	# On Hotspring Island, frame all 3 turquoise thermal pools with mossy volcanic boulder clusters + bamboo!
	if theme == "hotspring":
		var pool_bamboos: Array[Dictionary] = []
		var onsen_props: Array[Vector2] = [
			Vector2(-8.8, -9.8), Vector2(0.4, -10.2), Vector2(-1.4, 6.2), Vector2(15.8, 7.4), Vector2(-20.4, -12.0),
			Vector2(-6.2, -11.0), Vector2(-1.6, 2.6), Vector2(3.6, 13.6), Vector2(-11.4, 3.0), Vector2(-4.0, 7.3),
			Vector2(-17.84, -12.71), Vector2(-21.0, -18.0), Vector2(-15.0, -7.0), Vector2(-4.4, 4.5),
			Vector2(-7.8, 7.2), Vector2(-8.0, 11.5),
		]
		var spout_angs: Array[float] = [0.78, 0.72, 1.00]
		for p_idx in range(HOTSPRING_POOLS.size()):
			var pool: Vector3 = HOTSPRING_POOLS[p_idx]
			var water_y := hotspring_pool_water_y(spec, p_idx)
			for k in range(7):
				var a := float(k) * TAU / 7.0 + rng.randf_range(-0.18, 0.18)
				# Keep bamboo water spout sector clean
				if absf(angle_difference(a, spout_angs[p_idx])) < 0.34:
					continue
				# Seat poolside boulders directly on the volcanic-stone coping rim so they never float below water!
				var bx := pool.x + cos(a) * (pool.z * 0.90)
				var bz := pool.y + sin(a) * (pool.z * 0.90)
				var b_clear := ArchipelagoData.outer_path_weight(spec, bx, bz) < 0.30
				if b_clear:
					for op in onsen_props:
						if Vector2(bx, bz).distance_to(op) < 2.2:
							b_clear = false
							break
				if b_clear:
					for o_idx in range(HOTSPRING_POOLS.size()):
						if o_idx == p_idx:
							continue
						var opool: Vector3 = HOTSPRING_POOLS[o_idx]
						if Vector2(bx, bz).distance_to(Vector2(opool.x, opool.y)) < opool.z * 0.96:
							b_clear = false
							break
				if b_clear:
					var by := ArchipelagoData.outer_surface_y(spec, bx, bz)
					var rim_seat := maxf(by, water_y + 0.24) - 0.26
					boulders.append({
						"pos": Vector3(bx, rim_seat, bz),
						"h": rng.randf_range(0.76, 1.24),
						"yaw": rng.randf_range(0.0, TAU),
						"xz_scale": rng.randf_range(1.00, 1.24),
					})
				if k % 2 == 0:
					var bmx := pool.x + cos(a + 0.28) * (pool.z * 1.18 + 0.65)
					var bmz := pool.y + sin(a + 0.28) * (pool.z * 1.18 + 0.65)
					var bm_clear := ArchipelagoData.outer_path_weight(spec, bmx, bmz) < 0.28
					if bm_clear:
						for op in onsen_props:
							if Vector2(bmx, bmz).distance_to(op) < 2.6:
								bm_clear = false
								break
					if bm_clear:
						for opool in HOTSPRING_POOLS:
							if Vector2(bmx, bmz).distance_to(Vector2(opool.x, opool.y)) < opool.z * 1.12:
								bm_clear = false
								break
					var bmy := ArchipelagoData.outer_surface_y(spec, bmx, bmz)
					if bm_clear and bmy > 0.35:
						pool_bamboos.append({
							"pos": Vector3(bmx, bmy - 0.16, bmz),
							"h": rng.randf_range(3.6, 5.2),
							"yaw": rng.randf_range(0.0, TAU),
						})
		if not pool_bamboos.is_empty():
			var pool_bamboo := NatureBatchHelper.build_multimesh_batch(silhouette, "PoolsideBamboo", "res://assets/models/nature/bamboo_grove.glb", pool_bamboos, 0.44, 2, true, false)
			TreeLib.add_understory_lod(pool_bamboo, pool_bamboos, true)

	var bush_attempts := 78 if theme == "observatory" else (70 if theme == "lighthouse" else (64 if theme == "terraces" else 52))
	for _i in range(bush_attempts):
		var ang := rng.randf_range(0.0, TAU)
		var rad := sqrt(rng.randf_range(0.10, 0.85))
		var x := cos(ang) * rx * rad
		var z := sin(ang) * rz * rad
		if not _is_flora_clear(spec, x, z, 0.4):
			continue
		var y := ArchipelagoData.outer_surface_y(spec, x, z)
		if y < 0.0:
			continue
		bushes.append({
			"pos": Vector3(x, y - 0.06, z),
			"h": rng.randf_range(0.72, 1.28),
			"yaw": rng.randf_range(0.0, TAU),
			"xz_scale": rng.randf_range(0.92, 1.18),
		})

	# Curated flowering shrub accents hugging Observatory's outer acropolis terrace ring
	if theme == "observatory":
		for k in range(14):
			var oa := float(k) * TAU / 14.0 + 0.22
			var orad := 15.2 if k % 2 == 0 else 22.8
			var ox := cos(oa) * orad
			var oz := sin(oa) * orad
			if not _is_flora_clear(spec, ox, oz, 0.4):
				continue
			var oy := ArchipelagoData.outer_surface_y(spec, ox, oz)
			if oy > 0.3:
				bushes.append({
					"pos": Vector3(ox, oy - 0.06, oz),
					"h": rng.randf_range(0.84, 1.32),
					"yaw": rng.randf_range(0.0, TAU),
					"xz_scale": rng.randf_range(0.96, 1.20),
				})

	for _i in range(34):
		var ang := rng.randf_range(0.0, TAU)
		var rad := sqrt(rng.randf_range(0.14, 0.86))
		var x := cos(ang) * rx * rad
		var z := sin(ang) * rz * rad
		if not _is_flora_clear(spec, x, z, 0.5):
			continue
		var y := ArchipelagoData.outer_surface_y(spec, x, z)
		if y < -0.2:
			continue
		boulders.append({
			"pos": Vector3(x, y - 0.14, z),
			"h": rng.randf_range(0.90, 1.95),
			"yaw": rng.randf_range(0.0, TAU),
			"xz_scale": rng.randf_range(0.95, 1.30),
		})

	var flower_attempts := 172 if theme == "observatory" else (160 if theme == "lighthouse" else (146 if theme == "terraces" else 116))
	for _i in range(flower_attempts):
		var ang := rng.randf_range(0.0, TAU)
		var rad := sqrt(rng.randf_range(0.08, 0.85))
		var x := cos(ang) * rx * rad
		var z := sin(ang) * rz * rad
		if not _is_flora_clear(spec, x, z, -0.4):
			continue
		if ArchipelagoData.outer_path_weight(spec, x, z) > 0.55:
			continue
		var y := ArchipelagoData.outer_surface_y(spec, x, z)
		if y < 0.1:
			continue
		flowers.append({
			"pos": Vector3(x, y - 0.04, z),
			"h": rng.randf_range(0.32, 0.58),
			"yaw": rng.randf_range(0.0, TAU),
			"xz_scale": rng.randf_range(0.95, 1.25),
		})

	# Sweeping coastal wildflower bands along Lighthouse's windy cliff slopes
	if theme == "lighthouse":
		for k in range(34):
			var ca := rng.randf_range(0.0, TAU)
			var crad := rng.randf_range(0.56, 0.84)
			var fx := cos(ca) * rx * crad
			var fz := sin(ca) * rz * crad
			if not _is_flora_clear(spec, fx, fz, -0.5) or ArchipelagoData.outer_path_weight(spec, fx, fz) > 0.45:
				continue
			var fy := ArchipelagoData.outer_surface_y(spec, fx, fz)
			if fy > 0.35:
				flowers.append({
					"pos": Vector3(fx, fy - 0.04, fz),
					"h": rng.randf_range(0.36, 0.62),
					"yaw": rng.randf_range(0.0, TAU),
					"xz_scale": rng.randf_range(1.00, 1.30),
				})
	elif theme == "observatory":
		# Lush wildflower halos tucked inside & around the 4 raised marble starlight planters
		for pp: Vector2 in [Vector2(17.2, 6.2), Vector2(6.5, 18.2), Vector2(-16.2, -9.8), Vector2(9.2, -16.8)]:
			var py := ArchipelagoData.outer_surface_y(spec, pp.x, pp.y)
			for j in range(5):
				var fa := float(j) * TAU / 5.0
				var fx := pp.x + cos(fa) * 0.65
				var fz := pp.y + sin(fa) * 0.65
				flowers.append({
					"pos": Vector3(fx, py + 0.34, fz),
					"h": rng.randf_range(0.42, 0.64),
					"yaw": rng.randf_range(0.0, TAU),
					"xz_scale": rng.randf_range(1.05, 1.30),
				})

	# Warm roadside wildflower borders hugging the shoulders of each island's winding path
	var path_chains: Array = ArchipelagoData.ISLAND_PATHS.get(theme, [])
	for chain in path_chains:
		for seg_i in range(chain.size() - 1):
			var a: Vector2 = chain[seg_i]
			var b: Vector2 = chain[seg_i + 1]
			var perp := (b - a).normalized().orthogonal()
			for k in range(2):
				var side_s := -1.0 if ((seg_i + k) % 2 == 0) else 1.0
				var fp := a.lerp(b, rng.randf_range(0.18, 0.82)) + perp * (side_s * rng.randf_range(1.65, 2.55))
				var fy := ArchipelagoData.outer_surface_y(spec, fp.x, fp.y)
				if fy > 0.25 and _is_flora_clear(spec, fp.x, fp.y, -0.8):
					flowers.append({
						"pos": Vector3(fp.x, fy - 0.04, fp.y),
						"h": rng.randf_range(0.30, 0.52),
						"yaw": rng.randf_range(0.0, TAU),
						"xz_scale": rng.randf_range(0.95, 1.20),
					})

	# Small satellites break up the regular spacing without moving the main groves
	# or advancing the seed used by flowers, rocks and wheat.
	for i in range(0, bushes.size(), 2):
		var anchor: Vector3 = bushes[i].pos
		var angle := float(bushes[i].yaw)
		var x := anchor.x + 0.81 * cos(angle)
		var z := anchor.z + 0.81 * sin(angle)
		var y := ArchipelagoData.outer_surface_y(spec, x, z)
		if y > 0.1 and absf(y - anchor.y) < 0.55 and _is_flora_clear(spec, x, z, 0.4):
			bushes.append({"pos": Vector3(x, y - 0.05, z), "h": bushes[i].h * 0.68, "yaw": -angle})
	var shrubs := TreeLib.build_bush_batch(silhouette, "IslandFloweringBushes", bushes)
	TreeLib.add_understory_lod(shrubs, bushes)
	NatureBatchHelper.build_multimesh_batch(detail, "IslandMossyBoulders", "res://assets/models/nature/mossy_boulder_cluster.glb", boulders, 0.0, 0, false, false)
	NatureBatchHelper.build_multimesh_batch(detail, "IslandWildflowers", "res://assets/models/nature/wildflower_patch.glb", flowers, 0.36, 1, false, false)

	return tree_positions

static func _plant_meadow(silhouette: Node3D, detail: Node3D, spec: Dictionary, verts: Array[Vector3], cols: Array[Color], nx: int, nz: int) -> void:
	var theme: String = spec.theme
	var rx: float = spec.radius_x
	var rz: float = spec.radius_z
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(spec.key) ^ 30173
	var grid := Vector2(nx / (verts[-1].x - verts[0].x), nz / (verts[-1].z - verts[0].z))
	var grass_xforms: Array[Transform3D] = []
	var wheat_xforms: Array[Transform3D] = []
	var grass_attempts := 10800 if theme == "observatory" else 9400
	for _i in range(grass_attempts):
		var ang := rng.randf_range(0.0, TAU)
		var rad := sqrt(rng.randf_range(0.0, 0.88 if theme == "observatory" else 0.86))
		var x := cos(ang) * rx * rad
		var z := sin(ang) * rz * rad
		if not _is_flora_clear(spec, x, z, -1.2):
			continue
		# Sample the same diagonal and vertices as the visible terrain, including
		# the stepped fields. Analytic heights alone can leave floating tufts.
		var cell := Vector2(x - verts[0].x, z - verts[0].z) * grid
		var i00 := floori(cell.y) * (nx + 1) + floori(cell.x)
		var i11 := i00 + nx + 2
		var f := cell - cell.floor()
		var side := i00 + 1 if f.x > f.y else i00 + nx + 1
		var a := 1.0 - maxf(f.x, f.y)
		var b := minf(f.x, f.y)
		var c := absf(f.x - f.y)
		var y := verts[i00].y * a + verts[i11].y * b + verts[side].y * c
		var cover := cols[i00].a * a + cols[i11].a * b + cols[side].a * c
		if y < 0.15 or cover < 0.60:
			continue
		var sc := rng.randf_range(0.75, 1.48)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.95, 1.25), sc))
		if theme == "terraces":
			var slope_u := clampf((-z + 26.0) / 52.0, 0.0, 1.0)
			var band := ArchipelagoData.fract_f(slope_u * 4.0)
			if band > 0.22 and band < 0.84:
				var wb := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc * 1.1, sc * rng.randf_range(1.45, 2.05), sc * 1.1))
				wheat_xforms.append(Transform3D(wb, Vector3(x, y - 0.04, z)))
				continue
		grass_xforms.append(Transform3D(basis, Vector3(x, y - 0.04, z)))

	if theme == "lighthouse":
		NatureBatchHelper.build_grass_carpet(detail, "IslandGrassField", grass_xforms, Color(0.28, 0.64, 0.28), Color(0.72, 0.90, 0.42), silhouette)
	elif theme == "terraces":
		NatureBatchHelper.build_grass_carpet(detail, "IslandGrassField", grass_xforms, Color(0.26, 0.60, 0.24), Color(0.66, 0.86, 0.34), silhouette)
		NatureBatchHelper.build_grass_carpet(detail, "IslandWheatField", wheat_xforms, Color(0.74, 0.56, 0.16), Color(0.98, 0.84, 0.36), silhouette)
	elif theme == "hotspring":
		NatureBatchHelper.build_grass_carpet(detail, "IslandGrassField", grass_xforms, Color(0.20, 0.52, 0.32), Color(0.56, 0.82, 0.44), silhouette)
	else: # observatory
		NatureBatchHelper.build_grass_carpet(detail, "IslandGrassField", grass_xforms, Color(0.24, 0.58, 0.48), Color(0.66, 0.88, 0.72), silhouette)

static func _add_ball(batch: Batch, center: Vector3, radii: Vector3, tint: Color, segs := 8, rings := 5) -> void:
	for r_i in range(rings):
		var phi0 := lerpf(-PI * 0.5, PI * 0.5, float(r_i) / float(rings))
		var phi1 := lerpf(-PI * 0.5, PI * 0.5, float(r_i + 1) / float(rings))
		var y0 := sin(phi0)
		var y1 := sin(phi1)
		var c0 := cos(phi0)
		var c1 := cos(phi1)
		var shade := tint * lerpf(0.80, 1.12, clampf((y0 + y1) * 0.35 + 0.55, 0.0, 1.0))
		for s in range(segs):
			var th0 := float(s) * TAU / float(segs)
			var th1 := float(s + 1) * TAU / float(segs)
			var p00 := center + Vector3(c0 * cos(th0) * radii.x, y0 * radii.y, c0 * sin(th0) * radii.z)
			var p10 := center + Vector3(c0 * cos(th1) * radii.x, y0 * radii.y, c0 * sin(th1) * radii.z)
			var p01 := center + Vector3(c1 * cos(th0) * radii.x, y1 * radii.y, c1 * sin(th0) * radii.z)
			var p11 := center + Vector3(c1 * cos(th1) * radii.x, y1 * radii.y, c1 * sin(th1) * radii.z)
			if r_i == 0:
				batch.triangle(p00, p01, p11, shade)
			elif r_i == rings - 1:
				batch.triangle(p00, p01, p10, shade)
			else:
				batch.quad(p00, p10, p11, p01, shade)

static func _build_letter_spot(detail: Node3D, key: String, local_pos: Vector3, stone_mat: Material) -> InteractableSpot:
	var copy: Dictionary = ArchipelagoCopy.ISLANDS[key]
	# Styled wooden postal signboard + commemorative stamp stone pedestal
	var sign_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/stamp_signpost.glb", 1.95, Color(0.54, 0.74, 0.88))
	if sign_glb:
		sign_glb.name = "StampPost_" + key
		sign_glb.position = local_pos - Vector3.UP * 0.04
		sign_glb.rotation_degrees.y = -90.0
		detail.add_child(sign_glb)
	else:
		var stand := Batch.new()
		stand.pole(local_pos + Vector3(0, -0.1, 0), local_pos + Vector3(0, 1.15, 0), 0.16, 0.14, Color("a06f48"), 8)
		stand.box(local_pos + Vector3(0, 1.24, 0), Vector3(0.72, 0.44, 0.14), Color("fff4d6"))
		stand.box(local_pos + Vector3(0, 1.52, 0), Vector3(0.84, 0.10, 0.34), Color("c94e3b"))
		stand.finish(detail, "StampPost_" + key, stone_mat, false)

	var spot := InteractableSpot.new()
	spot.name = "LetterSpot_" + key
	spot.group_name = &"archipelago_interactables"
	spot.position = local_pos
	spot.story_id = key
	spot.prompt_label = copy["prompt"]
	spot.letter_title = copy["title"]
	spot.letter_body = copy["body"]
	spot.letter_signature = copy["signature"]
	spot.interact_radius = 3.4
	spot._anchor = Vector3.UP * 2.15
	detail.add_child(spot)
	return spot

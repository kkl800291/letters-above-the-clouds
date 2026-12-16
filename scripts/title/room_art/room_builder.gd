extends RefCounted

## Builds the complete panoramic "风铃原野 · 白帆邮局" morning sorting room.
## Designed for a wide corner-elevated 3-layer cinema frame across 16:9, 16:10, and 4:3,
## integrating GLB interior assets (cabinet, chair, lemon tree) with +X->+Z alignment,
## bottom-grounded normalization, watertight arched window & exterior-matched blue arched door,
## soft feathered contact shadows, and matching high-craft procedural fallbacks.

const CraftMesh := preload("res://scripts/title/room_art/craft_mesh.gd")
const PaintedTextures := preload("res://scripts/title/room_art/painted_textures.gd")
const RoomPropLoader := preload("res://scripts/title/room_art/room_prop_loader.gd")
const INTERIOR_SHADER_PATH := "res://shaders/title/room_art/warm_interior.gdshader"
const SUNBEAM_SHADER_PATH := "res://shaders/title/room_art/sunbeam_dust.gdshader"
const CURTAIN_SHADER_PATH := "res://shaders/title/room_art/sheer_curtain.gdshader"

# Interior GLB asset paths & independent slot transforms (source GLBs face +X -> front_yaw = -90 deg).
const CABINET_GLB_PATH := "res://assets/models/interior/cabinet.glb"
const CABINET_POS := Vector3(-1.12, 0.0, -2.20)
const CABINET_YAW_DEG := 4.0
const CABINET_HEIGHT := 1.84

const HAMPER_GLB_PATH := "res://assets/models/interior/hamper.glb"
const HAMPER_POS := Vector3(-1.98, 0.0, -1.36)
const HAMPER_YAW_DEG := 24.0
const HAMPER_HEIGHT := 0.58

const CHAIR_GLB_PATH := "res://assets/models/interior/chair.glb"
const CHAIR_POS := Vector3(2.24, 0.0, -0.34)
const CHAIR_YAW_DEG := -46.0
const CHAIR_HEIGHT := 1.02

const LEMON_GLB_PATH := "res://assets/models/interior/lemon.glb"
const LEMON_POS := Vector3(2.58, 0.0, -1.62)
const LEMON_YAW_DEG := -32.0
const LEMON_HEIGHT := 1.28

const SORTING_TABLE_GLB_PATH := "res://assets/models/interior/sorting_table.glb"
const SORTING_TABLE_POS := Vector3(-0.12, 0.0, -0.92)
const SORTING_TABLE_HEIGHT := 0.76
const SORTING_TABLE_STRETCH := Vector2(1.42, 1.18)

const WOODEN_STOOL_GLB_PATH := "res://assets/models/interior/wooden_stool.glb"
const WOODEN_STOOL_POS := Vector3(-1.10, 0.0, -0.76)
const WOODEN_STOOL_YAW_DEG := 18.0
const WOODEN_STOOL_HEIGHT := 0.48

const DESK_LAMP_GLB_PATH := "res://assets/models/interior/desk_lamp.glb"
const DESK_LAMP_POS := Vector3(-0.50, 0.754, -1.04)
const DESK_LAMP_YAW_DEG := -22.0
const DESK_LAMP_HEIGHT := 0.43

const WILDFLOWER_VASE_GLB_PATH := "res://assets/models/interior/wildflower_vase.glb"
const WILDFLOWER_VASE_POS := Vector3(0.28, 0.754, -1.05)
const WILDFLOWER_VASE_YAW_DEG := -18.0
const WILDFLOWER_VASE_HEIGHT := 0.36

const POSTAL_SCALE_GLB_PATH := "res://assets/models/interior/postal_scale.glb"
const POSTAL_SCALE_POS := Vector3(-0.48, 0.754, -0.73)
const POSTAL_SCALE_YAW_DEG := 26.0
const POSTAL_SCALE_HEIGHT := 0.24

const PENDANT_LAMP_GLB_PATH := "res://assets/models/interior/pendant_lamp.glb"
const PENDANT_LAMP_POS := Vector3(-0.08, 2.26, -0.92)
const PENDANT_LAMP_YAW_DEG := -16.0
const PENDANT_LAMP_HEIGHT := 0.78

const WINDOW_FLOWERBOX_GLB_PATH := "res://assets/models/interior/window_flowerbox.glb"
const WINDOW_FLOWERBOX_POS := Vector3(0.56, 0.68, -3.08)
const WINDOW_FLOWERBOX_HEIGHT := 0.58
const WINDOW_FLOWERBOX_STRETCH := Vector2(1.26, 1.0)

const SIDE_TABLE_TEA_GLB_PATH := "res://assets/models/interior/side_table_tea.glb"
const SIDE_TABLE_TEA_POS := Vector3(2.60, 0.0, 0.74)
const SIDE_TABLE_TEA_YAW_DEG := -34.0
const SIDE_TABLE_TEA_HEIGHT := 0.68

# Storybook palette: honey oak, warm cream lime plaster, exterior-matched cerulean blue door, teal, terracotta.
const COL_WALNUT := Color("6a4b38")
const COL_WALNUT_DEEP := Color("533829")
const COL_HONEY := Color("c68e59")
const COL_HONEY_LIGHT := Color("d59e6a")
const COL_FLOOR_A := Color("b07a4d")
const COL_FLOOR_B := Color("a26d42")
const COL_FLOOR_C := Color("ba8558")
const COL_PLASTER := Color("f4e4c6")
const COL_CREAM_WOOD := Color("f1e6cf")
const COL_DOOR_BLUE := Color("4684c2")
const COL_DOOR_BLUE_DEEP := Color("34669c")
const COL_TEAL := Color("4f8482")
const COL_TEAL_SOFT := Color("629794")
const COL_TERRACOTTA := Color("be6d4c")
const COL_BRASS := Color("cfa152")
const COL_MINT := Color("5ca68c")
const COL_WAX_RED := Color("c23b32")
const COL_LEATHER := Color("755139")
const COL_PAPER := Color("f0e5ce")
const COL_KRAFT := Color("c4a278")
const COL_CANVAS := Color("d6c3a1")
const COL_TWINE := Color("c9ae84")
const COL_BOOK_SAGE := Color("5a725d")
const COL_BOOK_WINE := Color("7d4641")
const COL_BOOK_NAVY := Color("42566e")
const COL_STEM := Color("538047")
const COL_LEAF := Color("659a50")
const COL_LEAF_DARK := Color("46723f")
const COL_LEMON := Color("f2cb4d")
const COL_CORNFLOWER := Color("5c95dc")
const COL_BUTTERCUP := Color("f2c852")
const COL_DAISY := Color("f8f2e4")
const COL_GERANIUM := Color("e26e5c")

static func make_interior_material(
	shader: Shader,
	color: Color,
	wood_strength: float = 0.0,
	grain_scale: float = 7.0,
	grain_axis: int = 0,
	plaster_strength: float = 0.0,
	sheen: float = 0.06,
	sheen_power: float = 22.0,
	rim: float = 0.16,
	tex: Texture2D = null,
	use_vcol: float = 1.0,
	emission_col: Color = Color(1.0, 0.88, 0.66),
	emission_energy: float = 0.0
) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("albedo_color", color)
	if tex:
		m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("use_vertex_color", use_vcol)
	m.set_shader_parameter("wood_strength", wood_strength)
	m.set_shader_parameter("grain_scale", grain_scale)
	m.set_shader_parameter("grain_axis", grain_axis)
	m.set_shader_parameter("plaster_strength", plaster_strength)
	m.set_shader_parameter("sheen_strength", sheen)
	m.set_shader_parameter("sheen_power", sheen_power)
	m.set_shader_parameter("rim_amount", rim)
	m.set_shader_parameter("emission_color", emission_col)
	m.set_shader_parameter("emission_energy", emission_energy)
	return m

static func build(root: Node3D) -> Dictionary:
	var interior_shader := load(INTERIOR_SHADER_PATH) as Shader
	var sunbeam_shader := load(SUNBEAM_SHADER_PATH) as Shader

	var mat_plaster := make_interior_material(interior_shader, Color.WHITE, 0.0, 6.0, 0, 0.88, 0.02, 12.0, 0.10)
	mat_plaster.set_shader_parameter("wall_bounce", 0.58)
	var mat_floor := make_interior_material(interior_shader, Color.WHITE, 0.44, 6.5, 2, 0.0, 0.07, 22.0, 0.11)
	var mat_honey := make_interior_material(interior_shader, Color.WHITE, 0.42, 7.2, 0, 0.0, 0.07, 24.0, 0.15)
	mat_honey.set_shader_parameter("wood_dark_tint", Color("825e42"))
	var mat_walnut := make_interior_material(interior_shader, Color.WHITE, 0.36, 7.0, 1, 0.0, 0.05, 20.0, 0.12)
	mat_walnut.set_shader_parameter("wood_dark_tint", Color("70523f"))
	var mat_cream_trim := make_interior_material(interior_shader, Color.WHITE, 0.14, 8.0, 1, 0.20, 0.05, 20.0, 0.14)
	var mat_accent := make_interior_material(interior_shader, Color.WHITE, 0.0, 6.0, 0, 0.16, 0.14, 26.0, 0.20)
	var mat_foliage := make_interior_material(interior_shader, Color.WHITE, 0.0, 6.0, 0, 0.12, 0.06, 16.0, 0.26)
	var mat_lamp_glow := make_interior_material(
		interior_shader, Color("ffeec9"), 0.0, 6.0, 0, 0.0, 0.0, 12.0, 0.0,
		null, 1.0, Color("ffd996"), 0.82
	)
	var mat_door_glass := make_interior_material(
		interior_shader, Color("d4eaf8"), 0.0, 6.0, 0, 0.10, 0.10, 22.0, 0.08,
		null, 1.0, Color("e6f3fc"), 0.32
	)

	var airmail_tex := PaintedTextures.create_airmail_texture()
	var route_map_tex := PaintedTextures.create_route_map_texture()
	var rug_tex := PaintedTextures.create_woven_rug_texture()
	var mat_airmail := make_interior_material(interior_shader, Color("efe4cd"), 0.0, 6.0, 0, 0.0, 0.02, 14.0, 0.08, airmail_tex, 1.0)
	var mat_route_map := make_interior_material(interior_shader, Color("f6ebd6"), 0.0, 6.0, 0, 0.0, 0.03, 16.0, 0.10, route_map_tex, 1.0)
	var mat_rug := make_interior_material(interior_shader, Color("f0e6d5"), 0.0, 6.0, 0, 0.18, 0.02, 12.0, 0.06, rug_tex, 1.0)

	var mat_glass := StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.84, 0.95, 0.96, 0.34)
	mat_glass.roughness = 0.08
	mat_glass.metallic = 0.05
	mat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glass.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mat_curtain := StandardMaterial3D.new()
	mat_curtain.albedo_color = Color(0.97, 0.93, 0.85, 0.58)
	mat_curtain.roughness = 0.94
	mat_curtain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_curtain.cull_mode = BaseMaterial3D.CULL_DISABLED

	var curtain_shader := load(CURTAIN_SHADER_PATH) as Shader

	# Static room batches
	var b_plaster := CraftMesh.new()
	var b_floor := CraftMesh.new()
	var b_honey := CraftMesh.new()
	var b_walnut := CraftMesh.new()
	var b_trim := CraftMesh.new()
	var b_accent := CraftMesh.new()
	var b_airmail := CraftMesh.new()
	var b_foliage := CraftMesh.new()
	var b_glow := CraftMesh.new()
	var b_door_glass := CraftMesh.new()

	var model_status := {}
	model_status["window_flowerbox"] = _mount_window_flowerbox_slot(root, interior_shader)
	_build_shell_window_and_door(b_plaster, b_floor, b_walnut, b_honey, b_trim, b_accent, b_foliage, b_door_glass, not model_status["window_flowerbox"])

	model_status["sorting_table"] = _mount_sorting_table_slot(root, interior_shader, b_honey, b_accent)
	model_status["wooden_stool"] = _mount_wooden_stool_slot(root, interior_shader, b_walnut)
	model_status["desk_lamp"] = _mount_desk_lamp_slot(root, interior_shader)
	model_status["postal_scale"] = _mount_postal_scale_slot(root, interior_shader)
	_build_desk_props(b_honey, b_walnut, b_accent, b_airmail, b_glow, not model_status["desk_lamp"], not model_status["postal_scale"])

	model_status["pendant_lamp"] = _mount_pendant_lamp_slot(root, interior_shader, b_accent, b_glow)
	model_status["side_table_tea"] = _mount_side_table_tea_slot(root, interior_shader, b_honey, b_accent, b_airmail)
	_build_story_details_left_and_right(root, interior_shader, b_walnut, b_honey, b_accent, b_foliage)
	_build_route_map(root, mat_route_map, b_accent)
	_build_woven_rug(root, mat_rug)

	# Hero GLB props with verified +X -> +Z alignment and matching fallbacks.
	model_status["cabinet"] = _mount_cabinet_slot(root, interior_shader, b_honey, b_accent, b_airmail)
	model_status["hamper"] = _mount_hamper_slot(root, interior_shader, b_honey, b_accent, b_airmail)
	model_status["chair"] = _mount_chair_slot(root, interior_shader, b_honey, b_accent)
	model_status["lemon"] = _mount_lemon_slot(root, interior_shader, b_walnut, b_accent, b_foliage)

	b_plaster.commit(root, "RoomPlasterShell", mat_plaster, true)
	b_floor.commit(root, "FloorPlanks", mat_floor, true)
	b_walnut.commit(root, "TimberBeamsAndWainscot", mat_walnut, true)
	b_honey.commit(root, "HoneyOakFurniture", mat_honey, true)
	b_trim.commit(root, "WindowTrimAndBalcony", mat_cream_trim, true)
	b_accent.commit(root, "BlueDoorBrassFabricAccents", mat_accent, true)
	b_airmail.commit(root, "AirmailLetters", mat_airmail, true)
	b_foliage.commit(root, "RoomAndWindowFoliage", mat_foliage, true)
	b_glow.commit(root, "LampWarmDiffusers", mat_lamp_glow, false)
	b_door_glass.commit(root, "DoorFrostedPanes", mat_door_glass, false)

	var flower_sway := _mount_wildflower_vase_slot(root, interior_shader, mat_glass, mat_foliage)
	model_status["wildflower_vase"] = flower_sway.get_meta("model_loaded", false)
	var wind_chime := _build_wind_chime(root, mat_glass, mat_accent)
	var pennant := _build_outdoor_pennant(root, mat_accent)
	var curtain_left := _build_sheer_curtains(root, curtain_shader, mat_curtain, mat_accent)
	_build_feathered_contact_shadows(root)
	_build_sunbeams_and_dust(root, sunbeam_shader)

	return {
		"wind_chime": wind_chime,
		"flower_sway": flower_sway,
		"pennant": pennant,
		"curtain_left": curtain_left,
		"model_loaded": model_status,
	}

static func _emit_arch_spandrel(
	b_plaster: CraftMesh,
	cx: float,
	cy: float,
	radius: float,
	z_in: float,
	z_out: float,
	half_segs: int
) -> void:
	# Watertight corner-anchored triangle fans for any semicircular opening (window or arched door).
	var total_segs := half_segs * 2
	var c_front := COL_PLASTER.srgb_to_linear()
	c_front.a = 0.94
	var c_back := COL_PLASTER.srgb_to_linear()
	c_back.a = 0.92
	var corner_r_in := Vector3(cx + radius, cy + radius, z_in)
	var corner_r_out := Vector3(cx + radius, cy + radius, z_out)
	var corner_l_in := Vector3(cx - radius, cy + radius, z_in)
	var corner_l_out := Vector3(cx - radius, cy + radius, z_out)
	var uv_c := Vector2(1.0, 0.0)
	var uv_a := Vector2(0.0, 1.0)
	var uv_b := Vector2(0.5, 0.5)

	for i in range(total_segs):
		var a0 := PI * float(i) / float(total_segs)
		var a1 := PI * float(i + 1) / float(total_segs)
		var c0 := cos(a0)
		var s0 := sin(a0)
		var c1 := cos(a1)
		var s1 := sin(a1)

		var p0f := Vector3(cx + c0 * radius, cy + s0 * radius, z_in)
		var p1f := Vector3(cx + c1 * radius, cy + s1 * radius, z_in)
		var p0b := Vector3(cx + c0 * radius, cy + s0 * radius, z_out)
		var p1b := Vector3(cx + c1 * radius, cy + s1 * radius, z_out)

		var is_right := i < half_segs
		var cf := corner_r_in if is_right else corner_l_in
		var cb := corner_r_out if is_right else corner_l_out

		b_plaster.tri_oriented(cf, p0f, p1f, Vector3.BACK, uv_c, uv_a, uv_b, c_front, c_front, c_front)
		b_plaster.tri_oriented(cb, p1b, p0b, Vector3.FORWARD, uv_c, uv_b, uv_a, c_back, c_back, c_back)
		var n_in := Vector3(-(c0 + c1) * 0.5, -(s0 + s1) * 0.5, 0.0).normalized()
		b_plaster.quad(p0b, p0f, p1f, p1b, n_in, COL_PLASTER.lightened(0.03), 0.96, 0.92)

static func _build_shell_window_and_door(
	b_plaster: CraftMesh,
	b_floor: CraftMesh,
	b_walnut: CraftMesh,
	b_honey: CraftMesh,
	b_trim: CraftMesh,
	b_accent: CraftMesh,
	b_foliage: CraftMesh,
	b_door_glass: CraftMesh,
	build_procedural_flowerbox: bool = true
) -> void:
	# Room interior: x in [-3.15, +3.25], y in [0.0, 3.55], z in [-2.55, +3.85].
	# 1. Airtight solid subfloor underneath ALL planks (eliminates any sky leak through floor seams!)
	b_walnut.box(Vector3(0.05, -0.068, 0.65), Vector3(7.40, 0.12, 7.40), COL_WALNUT_DEEP, 0.45, 0.55)

	# Wide chamfered honey-pine floorboards with natural plank grooves showing dark subfloor below.
	var plank_cols := [COL_FLOOR_A, COL_FLOOR_B, COL_FLOOR_C, COL_FLOOR_A.lightened(0.03)]
	var plank_w := 0.24
	for ix in range(28):
		var px := -3.14 + float(ix) * plank_w
		var col: Color = plank_cols[(ix * 3 + 1) % plank_cols.size()]
		var split_z := -0.35 + float((ix * 7) % 5) * 0.44
		var len_a := split_z - (-2.64)
		var len_b := 3.92 - split_z
		b_floor.bevel_box(
			Vector3(px, -0.024, -2.64 + len_a * 0.5),
			Vector3(plank_w - 0.005, 0.048, len_a - 0.005),
			0.004, col, 0.72, 0.98
		)
		b_floor.bevel_box(
			Vector3(px, -0.024, split_z + len_b * 0.5),
			Vector3(plank_w - 0.005, 0.048, len_b - 0.005),
			0.004, col.darkened(0.025), 0.72, 0.98
		)

	# 2. Solid 30 cm back wall (z_in = -2.55, z_out = -2.85, wall_h = 3.55):
	# - Center arched window: x in [-0.22, +1.34] (cx=0.56, r=0.78), y in [0.88, 1.70] + arch top 2.48
	# - Wide exterior-matched blue arched door: x in [1.78, 2.94] (cx=2.36, r=0.58), y in [0.0, 1.84] + arch top 2.42
	var z_in := -2.55
	var z_out := -2.85
	var z_mid := -2.70
	var wall_d := 0.30
	var wall_h := 3.55

	# Continuous wall segments left to right (zero gaps!)
	b_plaster.box(Vector3(-1.735, wall_h * 0.5, z_mid), Vector3(3.03, wall_h, wall_d), COL_PLASTER, 0.64, 0.92)
	b_plaster.box(Vector3(1.56, wall_h * 0.5, z_mid), Vector3(0.44, wall_h, wall_d), COL_PLASTER, 0.68, 0.94)
	b_plaster.box(Vector3(3.145, wall_h * 0.5, z_mid), Vector3(0.41, wall_h, wall_d), COL_PLASTER, 0.70, 0.94)
	# Under-window & over-window
	b_plaster.box(Vector3(0.56, 0.44, z_mid), Vector3(1.56, 0.88, wall_d), COL_PLASTER, 0.66, 0.94)
	b_plaster.box(Vector3(0.56, 3.015, z_mid), Vector3(1.56, 1.07, wall_d), COL_PLASTER, 0.94, 0.84)
	# Over-door lintel (y = 2.42..3.55)
	b_plaster.box(Vector3(2.36, 2.985, z_mid), Vector3(1.16, 1.13, wall_d), COL_PLASTER, 0.94, 0.84)

	# Watertight arch spandrels for BOTH the window (24 segs) AND the blue arched front door (20 segs)!
	_emit_arch_spandrel(b_plaster, 0.56, 1.70, 0.78, z_in, z_out, 12)
	_emit_arch_spandrel(b_plaster, 2.36, 1.84, 0.58, z_in, z_out, 10)

	# Side, rear (behind camera), and ceiling walls (deeper lower corner AO for painterly richness!)
	b_plaster.box(Vector3(-3.27, wall_h * 0.5, 0.65), Vector3(0.24, wall_h, 6.80), COL_PLASTER, 0.60, 0.86)
	b_plaster.box(Vector3(3.37, wall_h * 0.5, 0.65), Vector3(0.24, wall_h, 6.80), COL_PLASTER, 0.72, 0.96)
	b_plaster.box(Vector3(0.05, wall_h * 0.5, 3.97), Vector3(7.00, wall_h, 0.24), COL_PLASTER, 0.68, 0.88)
	b_plaster.box(Vector3(0.05, wall_h + 0.08, 0.65), Vector3(7.00, 0.16, 6.80), COL_CREAM_WOOD, 0.76, 0.88)

	# 3. Chestnut Timber-Frame Beams, Posts, Knee Braces & Wainscot Dado
	b_walnut.bevel_box(Vector3(-1.72, 0.07, -2.53), Vector3(2.98, 0.14, 0.05), 0.008, COL_WALNUT_DEEP, 0.58, 0.86)
	b_walnut.bevel_box(Vector3(0.56, 0.07, -2.53), Vector3(1.56, 0.14, 0.05), 0.008, COL_WALNUT, 0.62, 0.90)
	b_walnut.bevel_box(Vector3(1.56, 0.07, -2.53), Vector3(0.44, 0.14, 0.05), 0.008, COL_WALNUT, 0.62, 0.90)
	b_walnut.bevel_box(Vector3(-3.13, 0.46, 0.60), Vector3(0.04, 0.92, 6.30), 0.008, COL_WALNUT_DEEP, 0.58, 0.84)
	b_walnut.bevel_box(Vector3(-3.11, 0.93, 0.60), Vector3(0.07, 0.055, 6.30), 0.010, COL_WALNUT, 0.72, 0.90)
	b_walnut.bevel_box(Vector3(3.23, 0.46, 0.60), Vector3(0.04, 0.92, 6.30), 0.008, COL_WALNUT, 0.64, 0.90)
	b_walnut.bevel_box(Vector3(3.21, 0.93, 0.60), Vector3(0.07, 0.055, 6.30), 0.010, COL_HONEY, 0.80, 0.96)

	b_walnut.bevel_box(Vector3(0.05, 3.40, -2.46), Vector3(6.50, 0.20, 0.18), 0.014, COL_WALNUT_DEEP, 0.68, 0.86)
	b_walnut.bevel_box(Vector3(-3.06, 3.40, 0.65), Vector3(0.18, 0.20, 6.40), 0.014, COL_WALNUT_DEEP, 0.66, 0.84)
	b_walnut.bevel_box(Vector3(3.16, 3.40, 0.65), Vector3(0.18, 0.20, 6.40), 0.014, COL_WALNUT, 0.72, 0.88)
	for bz in [-1.52, -0.52, 0.62, 1.76]:
		b_walnut.bevel_box(Vector3(0.05, 3.41, bz), Vector3(6.40, 0.18, 0.16), 0.014, COL_WALNUT, 0.70, 0.86)
	# Vertical structural posts + knee braces
	b_walnut.bevel_box(Vector3(-3.06, 1.72, -2.46), Vector3(0.18, 3.44, 0.18), 0.012, COL_WALNUT_DEEP, 0.60, 0.84)
	b_walnut.bevel_box(Vector3(3.16, 1.72, -2.46), Vector3(0.18, 3.44, 0.18), 0.012, COL_WALNUT, 0.70, 0.90)
	b_walnut.bevel_box(Vector3(-0.36, 1.72, -2.49), Vector3(0.11, 3.44, 0.10), 0.010, COL_WALNUT, 0.68, 0.88)
	b_walnut.bevel_box(Vector3(1.56, 1.72, -2.49), Vector3(0.11, 3.44, 0.10), 0.010, COL_WALNUT, 0.72, 0.90)
	b_walnut.bevel_box(Vector3(-2.72, 3.04, -2.46), Vector3(0.76, 0.13, 0.12), 0.010, COL_WALNUT_DEEP, 0.66, 0.84, Basis(Vector3.BACK, deg_to_rad(45.0)))
	b_walnut.bevel_box(Vector3(2.82, 3.04, -2.46), Vector3(0.76, 0.13, 0.12), 0.010, COL_WALNUT, 0.70, 0.90, Basis(Vector3.BACK, deg_to_rad(-45.0)))

	# 4. Grand Arched Mullioned Window (cx=0.56, cy=1.70, r=0.78, sill y=0.88)
	b_honey.bevel_box(Vector3(0.56, 0.865, -2.62), Vector3(1.74, 0.055, 0.44), 0.012, COL_HONEY_LIGHT, 0.82, 1.0)
	b_honey.bevel_box(Vector3(0.56, 0.825, -2.46), Vector3(1.66, 0.036, 0.08), 0.008, COL_HONEY, 0.72, 0.92)

	b_trim.bevel_box(Vector3(-0.19, 1.30, -2.68), Vector3(0.06, 0.84, 0.12), 0.008, COL_CREAM_WOOD, 0.86, 0.98)
	b_trim.bevel_box(Vector3(1.31, 1.30, -2.68), Vector3(0.06, 0.84, 0.12), 0.008, COL_CREAM_WOOD, 0.86, 0.98)
	b_trim.bevel_box(Vector3(0.56, 1.70, -2.68), Vector3(1.54, 0.055, 0.12), 0.008, COL_CREAM_WOOD, 0.84, 0.98)
	b_trim.arch_band(Vector3(0.56, 1.70, -2.68), 0.72, 0.785, 0.12, 24, COL_CREAM_WOOD, 0.84, 0.98)
	b_trim.arch_band(Vector3(0.56, 1.70, -2.54), 0.775, 0.85, 0.032, 24, COL_CREAM_WOOD, 0.84, 0.98)
	b_trim.bevel_box(Vector3(-0.25, 1.30, -2.54), Vector3(0.075, 0.84, 0.032), 0.008, COL_CREAM_WOOD, 0.84, 0.98)
	b_trim.bevel_box(Vector3(1.37, 1.30, -2.54), Vector3(0.075, 0.84, 0.032), 0.008, COL_CREAM_WOOD, 0.84, 0.98)

	b_trim.arch_band(Vector3(0.56, 1.70, -2.68), 0.26, 0.295, 0.042, 16, COL_CREAM_WOOD, 0.88, 0.98)
	for deg in [45.0, 90.0, 135.0]:
		var rad := deg_to_rad(deg)
		var p_in := Vector3(0.56 + cos(rad) * 0.27, 1.70 + sin(rad) * 0.27, -2.68)
		var p_out := Vector3(0.56 + cos(rad) * 0.74, 1.70 + sin(rad) * 0.74, -2.68)
		b_trim.rod(p_in, p_out, 0.015, 0.015, COL_CREAM_WOOD, 8, 0.88, 0.98)

	# Right casement sash (closed)
	b_trim.bevel_box(Vector3(0.575, 1.29, -2.67), Vector3(0.036, 0.79, 0.048), 0.006, COL_CREAM_WOOD, 0.88, 0.98)
	b_trim.bevel_box(Vector3(1.275, 1.29, -2.67), Vector3(0.036, 0.79, 0.048), 0.006, COL_CREAM_WOOD, 0.88, 0.98)
	b_trim.bevel_box(Vector3(0.925, 0.91, -2.67), Vector3(0.72, 0.036, 0.048), 0.006, COL_CREAM_WOOD, 0.86, 0.98)
	b_trim.bevel_box(Vector3(0.925, 1.67, -2.67), Vector3(0.72, 0.036, 0.048), 0.006, COL_CREAM_WOOD, 0.88, 0.98)
	b_trim.bevel_box(Vector3(0.925, 1.29, -2.67), Vector3(0.68, 0.022, 0.032), 0.004, COL_CREAM_WOOD, 0.88, 0.98)

	# Left casement sash pushed gently OUTWARD (+22 deg toward balcony) so it never clips the sheer left curtain!
	var hinge := Vector3(-0.16, 1.29, -2.68)
	var open_basis := Basis(Vector3.UP, deg_to_rad(22.0))
	var sash_w := 0.71
	var sash_h := 0.78
	b_trim.bevel_box(hinge + open_basis * Vector3(0.018, 0.0, 0.0), Vector3(0.036, sash_h, 0.044), 0.006, COL_CREAM_WOOD, 0.88, 0.98, open_basis)
	b_trim.bevel_box(hinge + open_basis * Vector3(sash_w - 0.018, 0.0, 0.0), Vector3(0.036, sash_h, 0.044), 0.006, COL_CREAM_WOOD, 0.88, 0.98, open_basis)
	b_trim.bevel_box(hinge + open_basis * Vector3(sash_w * 0.5, -sash_h * 0.5 + 0.018, 0.0), Vector3(sash_w, 0.036, 0.044), 0.006, COL_CREAM_WOOD, 0.86, 0.98, open_basis)
	b_trim.bevel_box(hinge + open_basis * Vector3(sash_w * 0.5, sash_h * 0.5 - 0.018, 0.0), Vector3(sash_w, 0.036, 0.044), 0.006, COL_CREAM_WOOD, 0.88, 0.98, open_basis)
	b_trim.bevel_box(hinge + open_basis * Vector3(sash_w * 0.5, 0.0, 0.0), Vector3(sash_w - 0.04, 0.020, 0.028), 0.004, COL_CREAM_WOOD, 0.88, 0.98, open_basis)
	b_accent.bevel_box(hinge + open_basis * Vector3(sash_w - 0.016, -0.02, 0.030), Vector3(0.022, 0.075, 0.018), 0.004, COL_BRASS, 0.85, 1.0, open_basis)

	# Outdoor balcony railing & flowerbox shelf
	b_honey.bevel_box(Vector3(0.56, 0.65, -3.08), Vector3(1.52, 0.055, 0.36), 0.008, COL_HONEY, 0.78, 0.98)
	b_trim.bevel_box(Vector3(0.70, 0.98, -3.46), Vector3(1.92, 0.055, 0.075), 0.008, COL_CREAM_WOOD, 0.88, 1.0)
	b_trim.bevel_box(Vector3(1.38, 1.00, -3.46), Vector3(0.09, 1.02, 0.09), 0.010, COL_CREAM_WOOD, 0.86, 1.0)
	for bx in [-0.12, 0.18, 0.48, 0.78, 1.08]:
		b_trim.bevel_box(Vector3(bx, 0.65, -3.46), Vector3(0.04, 0.64, 0.04), 0.006, COL_CREAM_WOOD, 0.84, 0.98)

	if build_procedural_flowerbox:
		b_honey.bevel_box(Vector3(0.56, 0.74, -3.02), Vector3(1.46, 0.18, 0.22), 0.010, COL_HONEY, 0.78, 0.98)
		var bush_cols := [COL_LEAF_DARK, COL_STEM, COL_LEAF, COL_LEAF.lightened(0.05)]
		var bloom_cols := [COL_DAISY, COL_GERANIUM, COL_CORNFLOWER, COL_BUTTERCUP]
		for k in range(12):
			var fx := -0.08 + float(k) * 0.118 + sin(float(k) * 2.3) * 0.018
			var fz := -3.00 + cos(float(k) * 1.9) * 0.045
			var base := Vector3(fx, 0.835, fz)
			var tuft_h := 0.088 + float((k * 3) % 4) * 0.022
			for li in range(5):
				var ang := TAU * float(li) / 5.0 + float(k) * 0.7
				var rad := 0.068 + float(li % 2) * 0.022
				var arch_y := tuft_h * (0.72 + 0.25 * sin(float(li) * 1.5))
				var tip := base + Vector3(cos(ang) * rad, arch_y, sin(ang) * rad * 0.75)
				var side := Vector3(-sin(ang), 0.15, cos(ang)).normalized() * 0.024
				var lcol: Color = bush_cols[(k + li) % bush_cols.size()]
				b_foliage.petal(base + Vector3(0.0, 0.01, 0.0), tip, side, lcol, 0.76)
			if k % 2 == 0:
				var bloom_c := base + Vector3(sin(float(k) * 1.7) * 0.022, tuft_h + 0.025, cos(float(k) * 2.1) * 0.020)
				var bcol: Color = bloom_cols[floori(float(k) / 2.0) % bloom_cols.size()]
				for pi in range(5):
					var pa := TAU * float(pi) / 5.0 + float(k)
					var pdir := Vector3(cos(pa) * 0.025, 0.008, sin(pa) * 0.021)
					var pside := Vector3(-sin(pa), 0.1, cos(pa)).normalized() * 0.011
					b_foliage.petal(bloom_c, bloom_c + pdir, pside, bcol, 0.90)
				b_foliage.bevel_box(bloom_c + Vector3(0.0, 0.004, 0.0), Vector3(0.012, 0.008, 0.012), 0.003, COL_BUTTERCUP, 0.92, 1.0)

	# 5. Exterior-Matched Cerulean-Blue Arched Cottage Front Door (1.16m wide x 2.42m tall, cx=2.36)!
	# Generously wider & taller than the 1.46m postman, echoing the exterior post office's blue arched door!
	var d_cx := 2.36
	var d_arch_y := 1.84
	var d_r := 0.58
	var d_z := -2.71

	# Chamfered honey-oak arched doorframe & threshold
	b_honey.bevel_box(Vector3(d_cx - d_r, d_arch_y * 0.5, -2.62), Vector3(0.085, d_arch_y, 0.24), 0.010, COL_HONEY, 0.68, 0.94)
	b_honey.bevel_box(Vector3(d_cx + d_r, d_arch_y * 0.5, -2.62), Vector3(0.085, d_arch_y, 0.24), 0.010, COL_HONEY, 0.68, 0.94)
	b_honey.arch_band(Vector3(d_cx, d_arch_y, -2.62), d_r - 0.045, d_r + 0.045, 0.24, 20, COL_HONEY, 0.78, 0.96)
	b_honey.arch_band(Vector3(d_cx, d_arch_y, -2.54), d_r - 0.005, d_r + 0.068, 0.032, 20, COL_HONEY_LIGHT, 0.80, 0.98)
	b_honey.bevel_box(Vector3(d_cx, 0.02, -2.58), Vector3(1.12, 0.04, 0.26), 0.008, COL_WALNUT, 0.64, 0.88)

	# Cerulean-blue door leaf: lower recessed wooden panels + arched upper sunlit frosted-glass window!
	b_accent.bevel_box(Vector3(d_cx, 0.58, d_z), Vector3(1.08, 1.12, 0.056), 0.007, COL_DOOR_BLUE, 0.68, 0.92)
	for sx in [-0.25, 0.25]:
		b_accent.bevel_box(Vector3(d_cx + sx, 0.56, d_z + 0.024), Vector3(0.38, 0.78, 0.018), 0.007, COL_DOOR_BLUE_DEEP, 0.62, 0.86)
	# Upper blue door stiles + arched blue top rail
	b_accent.bevel_box(Vector3(d_cx - 0.47, 1.49, d_z), Vector3(0.13, 0.74, 0.056), 0.006, COL_DOOR_BLUE, 0.74, 0.94)
	b_accent.bevel_box(Vector3(d_cx + 0.47, 1.49, d_z), Vector3(0.13, 0.74, 0.056), 0.006, COL_DOOR_BLUE, 0.74, 0.94)
	b_accent.arch_band(Vector3(d_cx, d_arch_y, d_z), 0.41, 0.54, 0.056, 20, COL_DOOR_BLUE, 0.76, 0.96)
	# Delicate cream muntins across the arched door window (vertical + transom bar + radial fanlight)
	b_trim.bevel_box(Vector3(d_cx, 1.56, d_z + 0.005), Vector3(0.026, 0.86, 0.032), 0.004, COL_CREAM_WOOD, 0.86, 0.98)
	b_trim.bevel_box(Vector3(d_cx, 1.48, d_z + 0.005), Vector3(0.84, 0.024, 0.032), 0.004, COL_CREAM_WOOD, 0.86, 0.98)
	b_trim.bevel_box(Vector3(d_cx, d_arch_y, d_z + 0.005), Vector3(0.84, 0.028, 0.034), 0.004, COL_CREAM_WOOD, 0.86, 0.98)
	for d_deg in [45.0, 90.0, 135.0]:
		var dr := deg_to_rad(d_deg)
		b_trim.rod(
			Vector3(d_cx, d_arch_y, d_z + 0.005),
			Vector3(d_cx + cos(dr) * 0.43, d_arch_y + sin(dr) * 0.43, d_z + 0.005),
			0.012, 0.012, COL_CREAM_WOOD, 6, 0.88, 0.98
		)
	# Sunlit frosted-glass backing behind the arched door window (rectangular lower + arched semicircle upper!)
	b_door_glass.box(Vector3(d_cx, 1.49, d_z - 0.008), Vector3(0.84, 0.72, 0.014), Color("dff0fa"), 0.92, 1.0)
	var dg_col := Color("e6f4fc").srgb_to_linear()
	dg_col.a = 0.98
	var dg_center := Vector3(d_cx, d_arch_y, d_z - 0.002)
	for gi in range(16):
		var a0 := PI * float(gi) / 16.0
		var a1 := PI * float(gi + 1) / 16.0
		var p0 := dg_center + Vector3(cos(a0) * 0.43, sin(a0) * 0.43, 0.0)
		var p1 := dg_center + Vector3(cos(a1) * 0.43, sin(a1) * 0.43, 0.0)
		b_door_glass.tri_oriented(dg_center, p0, p1, Vector3.BACK, Vector2(0.5, 0.5), Vector2(0, 1), Vector2(1, 1), dg_col, dg_col, dg_col)

	# Antique brass strap hinges, lever handle, mail slot & hanging cream-wood plaque!
	for hy in [0.46, 1.56]:
		b_accent.bevel_box(Vector3(d_cx + 0.40, hy, d_z + 0.032), Vector3(0.24, 0.036, 0.010), 0.003, COL_BRASS.darkened(0.08), 0.78, 0.96)
	b_accent.bevel_box(Vector3(d_cx - 0.45, 1.04, d_z + 0.034), Vector3(0.044, 0.15, 0.012), 0.004, COL_BRASS, 0.82, 1.0)
	b_accent.rod(Vector3(d_cx - 0.45, 1.04, d_z + 0.042), Vector3(d_cx - 0.45, 1.04, d_z + 0.090), 0.011, 0.011, COL_BRASS, 8)
	b_accent.rod(Vector3(d_cx - 0.45, 1.04, d_z + 0.088), Vector3(d_cx - 0.34, 1.04, d_z + 0.088), 0.011, 0.010, COL_BRASS, 8)
	b_accent.bevel_box(Vector3(d_cx, 0.94, d_z + 0.032), Vector3(0.22, 0.055, 0.014), 0.004, COL_BRASS.darkened(0.08), 0.80, 0.98)
	b_honey.bevel_box(Vector3(d_cx, 1.58, d_z + 0.034), Vector3(0.25, 0.11, 0.014), 0.004, COL_CREAM_WOOD, 0.86, 0.98)
	b_accent.rod(Vector3(d_cx - 0.08, 1.63, d_z + 0.034), Vector3(d_cx, 1.74, d_z + 0.034), 0.0025, 0.0025, COL_TWINE, 5)
	b_accent.rod(Vector3(d_cx + 0.08, 1.63, d_z + 0.034), Vector3(d_cx, 1.74, d_z + 0.034), 0.0025, 0.0025, COL_TWINE, 5)
	# Woven coir doormat inside threshold
	b_accent.bevel_box(Vector3(d_cx, 0.008, -2.20), Vector3(0.84, 0.016, 0.46), 0.005, COL_KRAFT.darkened(0.14), 0.70, 0.88)

static func _mount_cabinet_slot(
	root: Node3D,
	interior_shader: Shader,
	b_honey: CraftMesh,
	b_accent: CraftMesh,
	b_airmail: CraftMesh
) -> bool:
	var slot := Node3D.new()
	slot.name = "CabinetModelSlot"
	slot.position = CABINET_POS
	slot.rotation_degrees.y = CABINET_YAW_DEG
	root.add_child(slot)

	var model := RoomPropLoader.instantiate_prop(CABINET_GLB_PATH, CABINET_HEIGHT, 1.08, 0.64, interior_shader, -90.0, 0.20, 0.06)
	if model:
		slot.add_child(model)
		return true

	# Fallback: arched honey-wood upper sorting hutch + turquoise lower drawer chest
	var cx := CABINET_POS.x
	var z_back := CABINET_POS.z - 0.30
	var z_front := CABINET_POS.z + 0.26
	var depth := z_front - z_back
	var cab_w := 1.12
	b_honey.bevel_box(Vector3(cx, 0.045, CABINET_POS.z - 0.02), Vector3(cab_w - 0.04, 0.09, depth - 0.04), 0.006, COL_WALNUT_DEEP, 0.58, 0.80)
	b_honey.box(Vector3(cx, 0.42, CABINET_POS.z - 0.02), Vector3(cab_w - 0.04, 0.66, depth - 0.02), COL_HONEY, 0.66, 0.88)
	b_accent.bevel_box(Vector3(cx, 0.82, CABINET_POS.z - 0.02), Vector3(cab_w - 0.04, 0.20, depth), 0.006, COL_TEAL_SOFT, 0.70, 0.92)
	b_honey.bevel_box(Vector3(cx, 0.94, CABINET_POS.z), Vector3(cab_w + 0.06, 0.048, depth + 0.06), 0.010, COL_HONEY_LIGHT, 0.76, 0.96)
	b_accent.box(Vector3(cx, 1.48, z_back + 0.02), Vector3(cab_w - 0.06, 1.06, 0.03), COL_DOOR_BLUE, 0.54, 0.74)
	b_honey.bevel_box(Vector3(cx - cab_w * 0.5 + 0.03, 1.48, CABINET_POS.z - 0.03), Vector3(0.06, 1.08, depth - 0.06), 0.008, COL_HONEY, 0.70, 0.92)
	b_honey.bevel_box(Vector3(cx + cab_w * 0.5 - 0.03, 1.48, CABINET_POS.z - 0.03), Vector3(0.06, 1.08, depth - 0.06), 0.008, COL_HONEY, 0.72, 0.94)
	for r in range(4):
		var sy := 0.98 + float(r) * 0.34
		b_honey.bevel_box(Vector3(cx, sy, CABINET_POS.z - 0.03), Vector3(cab_w - 0.08, 0.022, depth - 0.08), 0.004, COL_HONEY, 0.70, 0.90)
	b_honey.bevel_box(Vector3(cx, 2.04, CABINET_POS.z - 0.01), Vector3(cab_w + 0.08, 0.06, depth + 0.04), 0.010, COL_HONEY_LIGHT, 0.78, 0.96)
	b_airmail.bevel_box(Vector3(cx, 1.36, CABINET_POS.z - 0.02), Vector3(0.22, 0.14, 0.14), 0.003, COL_PAPER, 0.72, 0.90)
	return false

static func _mount_hamper_slot(
	root: Node3D,
	interior_shader: Shader,
	b_honey: CraftMesh,
	b_accent: CraftMesh,
	b_airmail: CraftMesh
) -> bool:
	var slot := Node3D.new()
	slot.name = "HamperModelSlot"
	slot.position = HAMPER_POS
	slot.rotation_degrees.y = HAMPER_YAW_DEG
	root.add_child(slot)

	var model := RoomPropLoader.instantiate_prop(HAMPER_GLB_PATH, HAMPER_HEIGHT, 0.88, 0.78, interior_shader, -90.0, 0.22, 0.06)
	if model:
		slot.add_child(model)
		return true

	# Fallback: woven wicker mail basket with blue cloth liner & parcels
	var p := HAMPER_POS
	var basket_prof: Array[Vector2] = [Vector2(0.22, 0.0), Vector2(0.27, 0.18), Vector2(0.30, 0.36), Vector2(0.31, 0.39), Vector2(0.27, 0.39)]
	b_honey.lathe(p, basket_prof, 18, COL_KRAFT.darkened(0.05), Basis.IDENTITY, 0.68, 0.94, false)
	b_accent.bevel_box(p + Vector3(0.0, 0.34, 0.26), Vector3(0.30, 0.22, 0.05), 0.014, COL_DOOR_BLUE, 0.78, 0.96)
	b_accent.bevel_box(p + Vector3(-0.04, 0.38, -0.02), Vector3(0.24, 0.24, 0.20), 0.008, COL_KRAFT, 0.72, 0.92)
	b_airmail.bevel_box(p + Vector3(0.09, 0.44, -0.04), Vector3(0.18, 0.16, 0.05), 0.003, COL_PAPER, 0.78, 0.96)
	return false

static func _mount_chair_slot(root: Node3D, interior_shader: Shader, b_honey: CraftMesh, b_accent: CraftMesh) -> bool:
	var slot := Node3D.new()
	slot.name = "ChairModelSlot"
	slot.position = CHAIR_POS
	slot.rotation_degrees.y = CHAIR_YAW_DEG
	root.add_child(slot)

	var model := RoomPropLoader.instantiate_prop(CHAIR_GLB_PATH, CHAIR_HEIGHT, 1.06, 0.88, interior_shader, -90.0, 0.22, 0.05)
	if model:
		slot.add_child(model)
		return true

	# Fallback: scalloped turquoise fabric armchair with oak frame & cream pillow
	var p := CHAIR_POS
	var b := Basis(Vector3.UP, deg_to_rad(CHAIR_YAW_DEG))
	for lx in [-0.28, 0.28]:
		for lz in [-0.26, 0.26]:
			var top_pt: Vector3 = p + b * Vector3(lx, 0.30, lz)
			var bot_pt: Vector3 = p + b * Vector3(lx * 1.14, 0.0, lz * 1.14)
			b_honey.rod(bot_pt, top_pt, 0.020, 0.028, COL_HONEY.darkened(0.06), 10, 0.64, 0.90)
	b_honey.bevel_box(p + b * Vector3(0.0, 0.30, 0.0), Vector3(0.68, 0.07, 0.66), 0.012, COL_HONEY, 0.72, 0.92, b)
	b_accent.bevel_box(p + b * Vector3(0.0, 0.40, 0.02), Vector3(0.64, 0.14, 0.60), 0.036, COL_TEAL_SOFT, 0.78, 0.98, b)
	var back_b := b * Basis(Vector3.RIGHT, deg_to_rad(-11.0))
	b_accent.bevel_box(p + b * Vector3(0.0, 0.68, -0.26), Vector3(0.66, 0.48, 0.14), 0.038, COL_TEAL, 0.76, 0.98, back_b)
	for sx in [-0.33, 0.33]:
		b_accent.bevel_box(p + b * Vector3(sx, 0.52, -0.02), Vector3(0.11, 0.24, 0.64), 0.030, COL_TEAL.darkened(0.04), 0.74, 0.96, b)
	var pil_b := b * Basis(Vector3.UP, deg_to_rad(14.0)) * Basis(Vector3.RIGHT, deg_to_rad(-22.0))
	b_accent.bevel_box(p + b * Vector3(-0.08, 0.54, -0.14), Vector3(0.32, 0.26, 0.095), 0.032, COL_CREAM_WOOD, 0.84, 1.0, pil_b)
	return false

static func _mount_lemon_slot(
	root: Node3D,
	interior_shader: Shader,
	b_walnut: CraftMesh,
	b_accent: CraftMesh,
	b_foliage: CraftMesh
) -> bool:
	var slot := Node3D.new()
	slot.name = "LemonModelSlot"
	slot.position = LEMON_POS
	slot.rotation_degrees.y = LEMON_YAW_DEG
	root.add_child(slot)

	var model := RoomPropLoader.instantiate_prop(LEMON_GLB_PATH, LEMON_HEIGHT, 0.96, 0.90, interior_shader, -90.0, 0.24, 0.06)
	if model:
		slot.add_child(model)
		return true

	# Fallback: terracotta potted lemon tree
	var p := LEMON_POS
	var pot_prof: Array[Vector2] = [Vector2(0.135, 0.0), Vector2(0.175, 0.25), Vector2(0.198, 0.315), Vector2(0.198, 0.355), Vector2(0.172, 0.355)]
	b_accent.lathe(p, pot_prof, 18, COL_TERRACOTTA, Basis.IDENTITY, 0.72, 0.98)
	var soil_prof: Array[Vector2] = [Vector2(0.168, 0.31), Vector2(0.168, 0.335), Vector2(0.0, 0.34)]
	b_walnut.lathe(p, soil_prof, 14, COL_WALNUT_DEEP, Basis.IDENTITY, 0.65, 0.80)
	b_walnut.rod(p + Vector3(0.0, 0.32, 0.0), p + Vector3(0.0, 0.94, 0.0), 0.030, 0.018, COL_WALNUT, 8, 0.72, 0.92)
	var lcols := [COL_LEAF_DARK, COL_STEM, COL_LEAF]
	for li in range(18):
		var a := TAU * float(li) / 18.0
		var y := 0.86 + float(li % 3) * 0.12
		var lb := p + Vector3(cos(a) * 0.06, y, sin(a) * 0.06)
		b_foliage.petal(lb, lb + Vector3(cos(a) * 0.22, 0.08, sin(a) * 0.22), Vector3(-sin(a), 0.2, cos(a)).normalized() * 0.048, lcols[li % 3], 0.80)
	return false

static func _mount_window_flowerbox_slot(root: Node3D, interior_shader: Shader) -> bool:
	var slot := Node3D.new()
	slot.name = "WindowFlowerboxModelSlot"
	slot.position = WINDOW_FLOWERBOX_POS
	root.add_child(slot)
	var model := RoomPropLoader.instantiate_prop(
		WINDOW_FLOWERBOX_GLB_PATH, WINDOW_FLOWERBOX_HEIGHT, 1.38, 0.85,
		interior_shader, -90.0, 0.28, 0.05, WINDOW_FLOWERBOX_STRETCH, 0.44
	)
	if model:
		slot.add_child(model)
		return true
	return false

static func _mount_sorting_table_slot(
	root: Node3D,
	interior_shader: Shader,
	b_honey: CraftMesh,
	b_accent: CraftMesh
) -> bool:
	var slot := Node3D.new()
	slot.name = "SortingTableModelSlot"
	slot.position = SORTING_TABLE_POS
	root.add_child(slot)

	var model := RoomPropLoader.instantiate_prop(
		SORTING_TABLE_GLB_PATH, SORTING_TABLE_HEIGHT, 1.48, 0.80,
		interior_shader, -90.0, 0.20, 0.07, SORTING_TABLE_STRETCH, 0.40
	)
	if model:
		slot.add_child(model)
		return true

	# Fallback procedural table if GLB is unavailable
	var cx := SORTING_TABLE_POS.x
	var cz := SORTING_TABLE_POS.z
	var table_w := 1.48
	var table_d := 0.74
	var top_y := 0.76
	var plank_count := 6
	var pd := table_d / float(plank_count)
	var plank_tints := [
		COL_HONEY_LIGHT, COL_HONEY, COL_HONEY_LIGHT.darkened(0.03),
		COL_HONEY.lightened(0.03), COL_HONEY_LIGHT, COL_HONEY.darkened(0.02),
	]
	for i in range(plank_count):
		var pz := cz - table_d * 0.5 + (float(i) + 0.5) * pd
		b_honey.bevel_box(Vector3(cx, top_y - 0.021, pz), Vector3(table_w, 0.042, pd - 0.004), 0.008, plank_tints[i], 0.76, 1.0)
	b_honey.bevel_box(Vector3(cx, 0.65, cz), Vector3(table_w - 0.14, 0.13, table_d - 0.12), 0.008, COL_HONEY.darkened(0.08), 0.64, 0.86)
	for di in range(2):
		var dx := cx - 0.32 + float(di) * 0.64
		b_honey.bevel_box(Vector3(dx, 0.65, cz + (table_d - 0.12) * 0.5 + 0.012), Vector3(0.54, 0.095, 0.024), 0.006, COL_HONEY, 0.72, 0.94)
		b_accent.bevel_box(Vector3(dx, 0.655, cz + (table_d - 0.12) * 0.5 + 0.028), Vector3(0.082, 0.024, 0.020), 0.006, COL_BRASS, 0.80, 1.0)
	var leg_prof: Array[Vector2] = [
		Vector2(0.024, 0.0), Vector2(0.027, 0.06), Vector2(0.033, 0.42),
		Vector2(0.040, 0.52), Vector2(0.035, 0.56), Vector2(0.041, 0.62),
	]
	for lx in [cx - 0.64, cx + 0.64]:
		for lz in [cz - 0.28, cz + 0.28]:
			b_honey.lathe(Vector3(lx, 0.0, lz), leg_prof, 12, COL_HONEY.darkened(0.05), Basis.IDENTITY, 0.62, 0.90)
	return false

static func _mount_wooden_stool_slot(root: Node3D, interior_shader: Shader, b_walnut: CraftMesh) -> bool:
	var slot := Node3D.new()
	slot.name = "WoodenStoolModelSlot"
	slot.position = WOODEN_STOOL_POS
	slot.rotation_degrees.y = WOODEN_STOOL_YAW_DEG
	root.add_child(slot)

	var model := RoomPropLoader.instantiate_prop(
		WOODEN_STOOL_GLB_PATH, WOODEN_STOOL_HEIGHT, 0.54, 0.54,
		interior_shader, -90.0, 0.20, 0.06, Vector2.ONE, 0.36
	)
	if model:
		slot.add_child(model)
		return true

	var st_p := WOODEN_STOOL_POS
	var seat_prof: Array[Vector2] = [Vector2(0.15, 0.43), Vector2(0.17, 0.445), Vector2(0.17, 0.47), Vector2(0.155, 0.482)]
	b_walnut.lathe(st_p, seat_prof, 16, COL_HONEY.darkened(0.12), Basis.IDENTITY, 0.72, 0.94)
	for li in range(3):
		var a := TAU * float(li) / 3.0 + 0.35
		b_walnut.rod(st_p + Vector3(cos(a) * 0.15, 0.0, sin(a) * 0.15), st_p + Vector3(cos(a) * 0.10, 0.44, sin(a) * 0.10), 0.017, 0.022, COL_WALNUT, 8, 0.60, 0.84)
	return false

static func _mount_desk_lamp_slot(root: Node3D, interior_shader: Shader) -> bool:
	var slot := Node3D.new()
	slot.name = "DeskLampModelSlot"
	slot.position = DESK_LAMP_POS
	slot.rotation_degrees.y = DESK_LAMP_YAW_DEG
	root.add_child(slot)
	var model := RoomPropLoader.instantiate_prop(
		DESK_LAMP_GLB_PATH, DESK_LAMP_HEIGHT, 0.48, 0.30,
		interior_shader, -90.0, 0.26, 0.12, Vector2.ONE, 0.46
	)
	if model:
		slot.add_child(model)
		return true
	return false

static func _mount_postal_scale_slot(root: Node3D, interior_shader: Shader) -> bool:
	var slot := Node3D.new()
	slot.name = "PostalScaleModelSlot"
	slot.position = POSTAL_SCALE_POS
	slot.rotation_degrees.y = POSTAL_SCALE_YAW_DEG
	root.add_child(slot)
	var model := RoomPropLoader.instantiate_prop(
		POSTAL_SCALE_GLB_PATH, POSTAL_SCALE_HEIGHT, 0.24, 0.20,
		interior_shader, -90.0, 0.24, 0.14, Vector2.ONE, 0.44
	)
	if model:
		slot.add_child(model)
		return true
	return false

static func _build_desk_props(
	b_honey: CraftMesh,
	b_walnut: CraftMesh,
	b_accent: CraftMesh,
	b_airmail: CraftMesh,
	b_glow: CraftMesh,
	build_procedural_lamp: bool = true,
	build_procedural_tray: bool = true
) -> void:
	var ty := 0.758
	var dz := -0.38 # matches sorting table center cz = -0.92
	var dx := -0.02

	# 1. Saddle-leather desk blotter mat centered cleanly on the oak worktable
	b_accent.bevel_box(Vector3(0.02 + dx, ty + 0.004, -0.50 + dz), Vector3(0.56, 0.008, 0.38), 0.003, COL_LEATHER, 0.72, 0.96, Basis(Vector3.UP, deg_to_rad(-2.5)))

	# 2. Cream airmail envelopes with crimson wax seals + twine-tied bundle
	_add_textured_envelope(b_airmail, b_accent, Vector3(-0.02 + dx, ty + 0.011, -0.49 + dz), Vector2(0.19, 0.125), 10.0, true, Vector2(0.0, 0.016))
	_add_textured_envelope(b_airmail, b_accent, Vector3(0.14 + dx, ty + 0.014, -0.57 + dz), Vector2(0.18, 0.12), -15.0, false, Vector2.ZERO)
	_add_textured_envelope(b_airmail, b_accent, Vector3(-0.15 + dx, ty + 0.010, -0.41 + dz), Vector2(0.175, 0.115), 18.0, true, Vector2(-0.018, -0.008))

	var stack_pos := Vector3(0.22 + dx, ty + 0.008, -0.40 + dz)
	var stack_basis := Basis(Vector3.UP, deg_to_rad(-18.0))
	for k in range(5):
		var jitter := Basis(Vector3.UP, deg_to_rad(-18.0 + sin(float(k) * 2.4) * 3.5))
		var ey := stack_pos.y + float(k) * 0.0085 + 0.004
		if k == 4:
			_add_textured_envelope(b_airmail, b_accent, Vector3(stack_pos.x, ey, stack_pos.z), Vector2(0.18, 0.12), -17.0, true, Vector2.ZERO)
		else:
			b_accent.bevel_box(Vector3(stack_pos.x, ey, stack_pos.z), Vector3(0.18, 0.0075, 0.12), 0.002, COL_PAPER.darkened(float(4 - k) * 0.018), 0.78, 0.98, jitter)
	b_accent.bevel_box(Vector3(stack_pos.x, stack_pos.y + 0.022, stack_pos.z), Vector3(0.188, 0.046, 0.009), 0.002, COL_TWINE, 0.80, 1.0, stack_basis)
	b_accent.bevel_box(Vector3(stack_pos.x, stack_pos.y + 0.022, stack_pos.z), Vector3(0.009, 0.046, 0.128), 0.002, COL_TWINE, 0.80, 1.0, stack_basis)

	# 3. Turned wooden postmark stamp + brass ferrule + navy ink pad
	var stamp_p := Vector3(-0.20 + dx, ty, -0.60 + dz)
	var stamp_prof: Array[Vector2] = [
		Vector2(0.023, 0.006), Vector2(0.024, 0.016), Vector2(0.011, 0.024),
		Vector2(0.009, 0.056), Vector2(0.019, 0.082), Vector2(0.020, 0.098),
		Vector2(0.008, 0.112), Vector2(0.0, 0.115),
	]
	b_walnut.lathe(stamp_p, stamp_prof, 14, COL_WALNUT.lightened(0.06), Basis.IDENTITY, 0.78, 1.0)
	var ferrule_prof: Array[Vector2] = [Vector2(0.024, 0.008), Vector2(0.025, 0.018)]
	b_accent.lathe(stamp_p, ferrule_prof, 14, COL_BRASS, Basis.IDENTITY, 0.84, 1.0)
	var ink_b := Basis(Vector3.UP, deg_to_rad(14.0))
	b_accent.bevel_box(Vector3(-0.30 + dx, ty + 0.009, -0.52 + dz), Vector3(0.092, 0.018, 0.066), 0.004, COL_BRASS.darkened(0.16), 0.76, 0.96, ink_b)
	b_accent.bevel_box(Vector3(-0.30 + dx, ty + 0.018, -0.52 + dz), Vector3(0.078, 0.007, 0.052), 0.002, Color("384f6e"), 0.72, 0.90, ink_b)

	# 4. Fallback Mint-Green Enamel Desk Lamp (used only if desk_lamp.glb missing)
	if build_procedural_lamp:
		var lp := Vector3(-0.56, ty, -1.04)
		var base_prof: Array[Vector2] = [
			Vector2(0.086, 0.0), Vector2(0.088, 0.014), Vector2(0.068, 0.028),
			Vector2(0.034, 0.044), Vector2(0.017, 0.056),
		]
		b_accent.lathe(lp, base_prof, 18, COL_BRASS, Basis.IDENTITY, 0.76, 1.0)
		var stem_pts := [
			lp + Vector3(0.0, 0.054, 0.0),
			lp + Vector3(-0.010, 0.17, -0.008),
			lp + Vector3(-0.004, 0.28, -0.004),
			lp + Vector3(0.032, 0.34, 0.014),
			lp + Vector3(0.068, 0.32, 0.028),
		]
		for si in range(stem_pts.size() - 1):
			b_accent.rod(stem_pts[si], stem_pts[si + 1], 0.009, 0.0085, COL_BRASS, 10, 0.84, 1.0)
		var shade_origin: Vector3 = stem_pts[stem_pts.size() - 1]
		var shade_basis := Basis(Vector3.UP, deg_to_rad(22.0)) * Basis(Vector3.BACK, deg_to_rad(-24.0))
		var shade_prof: Array[Vector2] = [
			Vector2(0.112, -0.088), Vector2(0.100, -0.058), Vector2(0.074, -0.020),
			Vector2(0.034, 0.008), Vector2(0.017, 0.020),
		]
		b_accent.lathe(shade_origin, shade_prof, 24, COL_MINT, shade_basis, 0.82, 1.0, false)
		var finial_prof: Array[Vector2] = [Vector2(0.022, 0.015), Vector2(0.018, 0.030), Vector2(0.0, 0.038)]
		b_accent.lathe(shade_origin, finial_prof, 14, COL_BRASS, shade_basis, 0.86, 1.0)
		var bulb_prof: Array[Vector2] = [Vector2(0.0, -0.084), Vector2(0.032, -0.070), Vector2(0.034, -0.046), Vector2(0.015, -0.018)]
		b_glow.lathe(shade_origin, bulb_prof, 14, Color("ffefd0"), shade_basis, 1.0, 1.0)

	# 5. Small wooden letter tray at back-center-left of desk when postal scale is absent
	if build_procedural_tray:
		var tray_p := Vector3(-0.34 + dx, ty, -0.78 + dz)
		var tray_b := Basis(Vector3.UP, deg_to_rad(10.0))
		b_honey.bevel_box(tray_p + Vector3(0.0, 0.010, 0.0), Vector3(0.22, 0.020, 0.13), 0.004, COL_HONEY.darkened(0.05), 0.74, 0.94, tray_b)
		b_honey.bevel_box(tray_p + tray_b * Vector3(0.0, 0.050, -0.058), Vector3(0.22, 0.080, 0.016), 0.004, COL_HONEY, 0.78, 0.96, tray_b)
		b_honey.bevel_box(tray_p + tray_b * Vector3(-0.102, 0.040, 0.0), Vector3(0.016, 0.060, 0.13), 0.004, COL_HONEY, 0.76, 0.96, tray_b)
		b_honey.bevel_box(tray_p + tray_b * Vector3(0.102, 0.040, 0.0), Vector3(0.016, 0.060, 0.13), 0.004, COL_HONEY, 0.76, 0.96, tray_b)
		b_airmail.bevel_box(tray_p + tray_b * Vector3(-0.01, 0.068, -0.012), Vector3(0.17, 0.108, 0.008), 0.002, Color("dfd1b6"), 0.80, 0.94, tray_b * Basis(Vector3.RIGHT, deg_to_rad(-20.0)))

static func _mount_pendant_lamp_slot(
	root: Node3D,
	interior_shader: Shader,
	b_accent: CraftMesh,
	b_glow: CraftMesh
) -> bool:
	var anchor := Vector3(PENDANT_LAMP_POS.x, 3.36, PENDANT_LAMP_POS.z)
	var can_prof: Array[Vector2] = [Vector2(0.068, 0.0), Vector2(0.062, -0.022), Vector2(0.022, -0.044)]
	b_accent.lathe(anchor, can_prof, 16, COL_BRASS, Basis.IDENTITY, 0.78, 0.96)

	var slot := Node3D.new()
	slot.name = "PendantLampModelSlot"
	slot.position = PENDANT_LAMP_POS
	slot.rotation_degrees.y = PENDANT_LAMP_YAW_DEG
	root.add_child(slot)

	var model := RoomPropLoader.instantiate_prop(
		PENDANT_LAMP_GLB_PATH, PENDANT_LAMP_HEIGHT, 0.64, 0.64,
		interior_shader, -90.0, 0.24, 0.10, Vector2.ONE, 0.50
	)
	if model:
		slot.add_child(model)
		# Extend slim braided cord seamlessly from top of GLB loop up to ceiling brass canopy
		b_accent.rod(anchor - Vector3(0.0, 0.035, 0.0), Vector3(PENDANT_LAMP_POS.x, PENDANT_LAMP_POS.y + PENDANT_LAMP_HEIGHT - 0.04, PENDANT_LAMP_POS.z), 0.006, 0.006, COL_WALNUT_DEEP, 6)
		# Subtle warm glowing bulb filament core inside the scalloped enamel shade
		var pbulb_prof: Array[Vector2] = [Vector2(0.0, 0.02), Vector2(0.042, 0.045), Vector2(0.040, 0.088), Vector2(0.015, 0.115)]
		b_glow.lathe(PENDANT_LAMP_POS, pbulb_prof, 14, Color("fff1d0"), Basis.IDENTITY, 1.0, 1.0)
		return true

	# Fallback procedural pendant lamp
	var shade_top := Vector3(-0.08, 2.34, -0.92)
	b_accent.rod(anchor - Vector3(0.0, 0.04, 0.0), shade_top + Vector3(0.0, 0.06, 0.0), 0.0055, 0.0055, COL_WALNUT_DEEP, 6)
	var sock_prof: Array[Vector2] = [Vector2(0.022, 0.068), Vector2(0.036, 0.036), Vector2(0.046, 0.006)]
	b_accent.lathe(shade_top, sock_prof, 16, COL_BRASS, Basis.IDENTITY, 0.84, 1.0)
	var dome_prof: Array[Vector2] = [
		Vector2(0.195, -0.135), Vector2(0.175, -0.095), Vector2(0.125, -0.040),
		Vector2(0.062, -0.005), Vector2(0.038, 0.012),
	]
	b_accent.lathe(shade_top, dome_prof, 24, COL_CREAM_WOOD, Basis.IDENTITY, 0.88, 1.0, false)
	var rim_prof: Array[Vector2] = [Vector2(0.198, -0.140), Vector2(0.198, -0.128), Vector2(0.188, -0.128)]
	b_accent.lathe(shade_top, rim_prof, 24, COL_BRASS, Basis.IDENTITY, 0.86, 1.0, false)
	var fb_bulb: Array[Vector2] = [Vector2(0.0, -0.138), Vector2(0.044, -0.118), Vector2(0.046, -0.082), Vector2(0.020, -0.035)]
	b_glow.lathe(shade_top, fb_bulb, 14, Color("fff1d0"), Basis.IDENTITY, 1.0, 1.0)
	return false

static func _mount_side_table_tea_slot(
	root: Node3D,
	interior_shader: Shader,
	b_honey: CraftMesh,
	b_accent: CraftMesh,
	b_airmail: CraftMesh
) -> bool:
	var slot := Node3D.new()
	slot.name = "SideTableTeaModelSlot"
	slot.position = SIDE_TABLE_TEA_POS
	slot.rotation_degrees.y = SIDE_TABLE_TEA_YAW_DEG
	root.add_child(slot)

	var model := RoomPropLoader.instantiate_prop(
		SIDE_TABLE_TEA_GLB_PATH, SIDE_TABLE_TEA_HEIGHT, 0.62, 0.62,
		interior_shader, -90.0, 0.22, 0.08, Vector2.ONE, 0.42
	)
	if model:
		slot.add_child(model)
		return true

	# Fallback procedural round side table + mug
	var p := SIDE_TABLE_TEA_POS
	var top_prof: Array[Vector2] = [Vector2(0.20, 0.485), Vector2(0.225, 0.498), Vector2(0.225, 0.520), Vector2(0.205, 0.530)]
	b_honey.lathe(p, top_prof, 20, COL_HONEY_LIGHT, Basis.IDENTITY, 0.78, 1.0)
	for li in range(3):
		var a := TAU * float(li) / 3.0 + 0.55
		b_honey.rod(p + Vector3(cos(a) * 0.17, 0.0, sin(a) * 0.17), p + Vector3(cos(a) * 0.11, 0.49, sin(a) * 0.11), 0.016, 0.021, COL_HONEY.darkened(0.06), 8, 0.64, 0.88)
	var mp := p + Vector3(0.05, 0.53, -0.04)
	var mug_prof: Array[Vector2] = [Vector2(0.034, 0.0), Vector2(0.038, 0.02), Vector2(0.040, 0.082), Vector2(0.035, 0.086)]
	b_accent.lathe(mp, mug_prof, 14, COL_TERRACOTTA.lightened(0.14), Basis.IDENTITY, 0.84, 1.0)
	_add_textured_envelope(b_airmail, b_accent, p + Vector3(-0.04, 0.535, 0.05), Vector2(0.16, 0.105), -28.0, false, Vector2.ZERO)
	return false

static func _build_story_details_left_and_right(
	root: Node3D,
	interior_shader: Shader,
	b_walnut: CraftMesh,
	b_honey: CraftMesh,
	b_accent: CraftMesh,
	b_foliage: CraftMesh
) -> void:
	# 1. Left wall quiet details beside CabinetModelSlot & HamperModelSlot (procedural sacks/parcels removed to avoid clutter!)
	# Low wall peg rail on back-left wall (y = 1.18, safely below the upper-left title) + hanging brass post bell
	b_walnut.bevel_box(Vector3(-2.36, 1.18, -2.52), Vector3(0.92, 0.075, 0.032), 0.006, COL_WALNUT, 0.68, 0.88)
	for px in [-2.68, -2.44, -2.20, -1.96]:
		b_walnut.rod(Vector3(px, 1.18, -2.51), Vector3(px, 1.195, -2.44), 0.011, 0.014, COL_HONEY.darkened(0.08), 8)
	var bell_prof: Array[Vector2] = [Vector2(0.048, -0.10), Vector2(0.042, -0.065), Vector2(0.024, -0.03), Vector2(0.010, 0.0)]
	b_accent.lathe(Vector3(-2.20, 1.17, -2.45), bell_prof, 14, COL_BRASS, Basis.IDENTITY, 0.78, 0.98)

	# 2. Right wall beside the Sky-Route Map: 3 curated framed early-summer island photos + slender shelf!
	var wall_x := 3.226
	var photo_specs := [
		[Vector3(wall_x, 1.76, -1.24), Vector2(0.27, 0.21), -2.5, 0],
		[Vector3(wall_x, 1.54, -0.96), Vector2(0.25, 0.19), 2.2, 1],
		[Vector3(wall_x, 1.80, -0.90), Vector2(0.24, 0.18), -1.8, 2],
	]
	for ps in photo_specs:
		var pc: Vector3 = ps[0]
		var psz: Vector2 = ps[1]
		var tilt_deg: float = ps[2]
		var variant: int = ps[3]
		var ptex := PaintedTextures.create_scenic_photo_texture(variant)
		var pmat := make_interior_material(interior_shader, Color("f6eedc"), 0.0, 6.0, 0, 0.0, 0.04, 16.0, 0.10, ptex, 1.0)
		var pb := Basis(Vector3.RIGHT, deg_to_rad(tilt_deg))
		var hz := pb.z * (psz.x * 0.5)
		var hy := pb.y * (psz.y * 0.5)
		var bm := CraftMesh.new()
		var col_p := Color(1.0, 1.0, 1.0, 0.98)
		bm.quad_oriented(
			pc - hz - hy, pc + hz - hy, pc + hz + hy, pc - hz + hy,
			Vector3.LEFT, Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0),
			col_p, col_p, col_p, col_p
		)
		bm.commit(root, "ScenicPostcard_%d" % variant, pmat, false)
		# Tiny brass pin at top center of each scenic photo
		b_accent.bevel_box(pc + hy * 0.94 + Vector3(-0.005, 0.0, 0.0), Vector3(0.008, 0.014, 0.014), 0.003, COL_BRASS, 0.86, 1.0)

	# Slender floating honey-oak wall shelf below the right-wall photos with 2 tiny ceramic jars & ivy sprig
	var sh_p := Vector3(3.15, 1.22, -1.06)
	b_honey.bevel_box(sh_p, Vector3(0.16, 0.028, 0.64), 0.005, COL_HONEY, 0.72, 0.96)
	b_honey.bevel_box(sh_p + Vector3(0.04, -0.055, -0.22), Vector3(0.09, 0.085, 0.024), 0.004, COL_HONEY.darkened(0.06), 0.68, 0.90)
	b_honey.bevel_box(sh_p + Vector3(0.04, -0.055, 0.22), Vector3(0.09, 0.085, 0.024), 0.004, COL_HONEY.darkened(0.06), 0.68, 0.90)
	var jar1_prof: Array[Vector2] = [Vector2(0.032, 0.0), Vector2(0.042, 0.04), Vector2(0.038, 0.09), Vector2(0.024, 0.115), Vector2(0.028, 0.125)]
	b_accent.lathe(sh_p + Vector3(-0.01, 0.014, -0.14), jar1_prof, 14, COL_CREAM_WOOD, Basis.IDENTITY, 0.82, 1.0)
	var jar2_prof: Array[Vector2] = [Vector2(0.028, 0.0), Vector2(0.036, 0.03), Vector2(0.034, 0.068), Vector2(0.026, 0.082)]
	b_accent.lathe(sh_p + Vector3(-0.01, 0.014, 0.02), jar2_prof, 14, COL_TEAL_SOFT, Basis.IDENTITY, 0.80, 0.98)
	# Small terracotta planter with trailing ivy leaves on the far edge of the shelf
	var mini_p := sh_p + Vector3(-0.01, 0.014, 0.20)
	var mpot_prof: Array[Vector2] = [Vector2(0.030, 0.0), Vector2(0.040, 0.065), Vector2(0.044, 0.078)]
	b_accent.lathe(mini_p, mpot_prof, 12, COL_TERRACOTTA, Basis.IDENTITY, 0.78, 0.96)
	for iv in range(5):
		var a := -1.2 + float(iv) * 0.55
		b_foliage.petal(mini_p + Vector3(0.0, 0.075, 0.0), mini_p + Vector3(-0.085, 0.065 - float(iv % 2) * 0.07, sin(a) * 0.085), Vector3(0.0, 0.018, 0.014), COL_LEAF if iv % 2 == 0 else COL_STEM)

static func _add_textured_envelope(
	b_airmail: CraftMesh,
	b_accent: CraftMesh,
	center: Vector3,
	dims: Vector2,
	yaw_deg: float,
	has_wax: bool,
	wax_offset: Vector2
) -> void:
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var hx := basis.x * (dims.x * 0.5)
	var hz := basis.z * (dims.y * 0.5)
	var h := 0.0065
	var top_c := center + Vector3(0.0, h * 0.5, 0.0)
	var bot_c := center - Vector3(0.0, h * 0.5, 0.0)

	var ct := Color.WHITE
	ct.a = 0.98
	b_airmail.quad_oriented(
		top_c - hx + hz, top_c + hx + hz, top_c + hx - hz, top_c - hx - hz,
		Vector3.UP,
		Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0),
		ct, ct, ct, ct
	)
	var edge_col := COL_PAPER.darkened(0.10)
	b_accent.quad(bot_c - hx + hz, bot_c + hx + hz, top_c + hx + hz, top_c - hx + hz, basis.z, edge_col, 0.76, 0.94)
	b_accent.quad(bot_c + hx - hz, bot_c - hx - hz, top_c - hx - hz, top_c + hx - hz, -basis.z, edge_col, 0.76, 0.94)
	b_accent.quad(bot_c + hx + hz, bot_c + hx - hz, top_c + hx - hz, top_c + hx + hz, basis.x, edge_col, 0.76, 0.94)
	b_accent.quad(bot_c - hx - hz, bot_c - hx + hz, top_c - hx + hz, top_c - hx - hz, -basis.x, edge_col, 0.76, 0.94)

	if has_wax:
		var wp := top_c + basis.x * wax_offset.x + basis.z * wax_offset.y
		var wax_prof: Array[Vector2] = [
			Vector2(0.017, 0.0), Vector2(0.0185, 0.003), Vector2(0.0155, 0.006),
			Vector2(0.0115, 0.0045), Vector2(0.0, 0.0052),
		]
		b_accent.lathe(wp, wax_prof, 14, COL_WAX_RED, basis, 0.80, 1.0)

static func _build_woven_rug(root: Node3D, mat_rug: Material) -> void:
	# 9mm thick beveled artisan oval rug centered cleanly under "轻触启程"!
	var center := Vector3(-0.08, 0.0, 0.60)
	var rx := 1.26
	var rz := 0.96
	var thick := 0.009
	var segs := 36

	var b := CraftMesh.new()
	var c_top := Color(1.0, 1.0, 1.0, 0.96)
	var c_edge := Color(0.92, 0.90, 0.88, 0.80)
	var top_c := center + Vector3(0.0, thick, 0.0)
	var uv_mid := Vector2(0.5, 0.5)

	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var ca0 := cos(a0)
		var sa0 := sin(a0)
		var ca1 := cos(a1)
		var sa1 := sin(a1)

		var p0 := top_c + Vector3(ca0 * rx, 0.0, sa0 * rz)
		var p1 := top_c + Vector3(ca1 * rx, 0.0, sa1 * rz)
		var b0 := center + Vector3(ca0 * (rx + 0.014), 0.0, sa0 * (rz + 0.014))
		var b1 := center + Vector3(ca1 * (rx + 0.014), 0.0, sa1 * (rz + 0.014))

		var uv0 := Vector2(0.5 + 0.47 * ca0, 0.5 + 0.47 * sa0)
		var uv1 := Vector2(0.5 + 0.47 * ca1, 0.5 + 0.47 * sa1)
		b.tri_oriented(top_c, p1, p0, Vector3.UP, uv_mid, uv1, uv0, c_top, c_top, c_top)

		var n_rim := Vector3((ca0 + ca1) * 0.5, 0.55, (sa0 + sa1) * 0.5).normalized()
		b.quad_oriented(b0, b1, p1, p0, n_rim, uv0, uv1, uv1, uv0, c_edge, c_edge, c_top, c_top)

	b.commit(root, "WovenArtisanRug", mat_rug, false)

static func _build_sheer_curtains(root: Node3D, curtain_shader: Shader, mat_fallback: Material, mat_accent: Material) -> Node3D:
	# Slender brass rod projected cleanly forward of the sill (-2.40) & timber posts (-2.44) so cloth never clips.
	var b_rod := CraftMesh.new()
	var rod_y := 2.55
	var rod_z := -2.37
	b_rod.rod(Vector3(-0.46, rod_y, rod_z), Vector3(1.58, rod_y, rod_z), 0.011, 0.011, COL_BRASS, 10, 0.84, 1.0)
	for ex in [-0.47, 1.59]:
		b_rod.bevel_box(Vector3(ex, rod_y, rod_z), Vector3(0.034, 0.034, 0.034), 0.010, COL_BRASS, 0.86, 1.0)
	# Wall-mounted brass rod brackets anchoring the rod cleanly to the back plaster wall (z = -2.55)
	for bx in [-0.40, 0.56, 1.52]:
		b_rod.rod(Vector3(bx, rod_y, -2.55), Vector3(bx, rod_y, rod_z), 0.008, 0.008, COL_BRASS.darkened(0.06), 8, 0.82, 1.0)
		b_rod.bevel_box(Vector3(bx, rod_y, -2.54), Vector3(0.036, 0.042, 0.016), 0.005, COL_BRASS, 0.80, 0.98)
	# Brass tieback rings & short wall hooks cradling the pinched waist at v = 0.64 (y = 1.436)
	var tie_y := rod_y - 0.64 * 1.74
	b_rod.bevel_box(Vector3(-0.375, tie_y, rod_z + 0.062), Vector3(0.165, 0.024, 0.092), 0.008, COL_BRASS, 0.82, 1.0)
	b_rod.bevel_box(Vector3(1.495, tie_y, rod_z + 0.062), Vector3(0.165, 0.024, 0.092), 0.008, COL_BRASS, 0.82, 1.0)
	b_rod.rod(Vector3(-0.375, tie_y, -2.55), Vector3(-0.375, tie_y, rod_z + 0.02), 0.006, 0.006, COL_BRASS.darkened(0.08), 6)
	b_rod.rod(Vector3(1.495, tie_y, -2.55), Vector3(1.495, tie_y, rod_z + 0.02), 0.006, 0.006, COL_BRASS.darkened(0.08), 6)
	b_rod.commit(root, "CurtainBrassHardware", mat_accent, false)

	var mat_left: Material = mat_fallback
	var mat_right: Material = mat_fallback
	if curtain_shader:
		var ml := ShaderMaterial.new()
		ml.shader = curtain_shader
		ml.set_shader_parameter("side_sign", -1.0)
		ml.set_shader_parameter("breeze_strength", 1.0)
		ml.set_shader_parameter("breeze_speed", 1.28)
		ml.set_shader_parameter("phase_offset", 0.0)
		mat_left = ml

		var mr := ShaderMaterial.new()
		mr.shader = curtain_shader
		mr.set_shader_parameter("side_sign", 1.0)
		mr.set_shader_parameter("breeze_strength", 0.42)
		mr.set_shader_parameter("breeze_speed", 1.08)
		mr.set_shader_parameter("phase_offset", 1.9)
		mat_right = mr

	var b_right := CraftMesh.new()
	_emit_curtain_panel(b_right, Vector3(1.40, rod_y, rod_z + 0.022), 0.42, 1.74, 1.0)
	b_right.commit(root, "SheerCurtainRight", mat_right, false)

	var left_pivot := Node3D.new()
	left_pivot.name = "SheerCurtainLeft"
	left_pivot.position = Vector3(-0.28, rod_y, rod_z + 0.022)
	root.add_child(left_pivot)
	var b_left := CraftMesh.new()
	_emit_curtain_panel(b_left, Vector3.ZERO, 0.42, 1.74, -1.0)
	b_left.commit(left_pivot, "CurtainClothLeft", mat_left, false)
	return left_pivot

static func _emit_curtain_panel(b: CraftMesh, top_center: Vector3, width: float, length: float, side_sign: float) -> void:
	var cols := 20
	var rows := 20
	for r in range(rows):
		var v0 := float(r) / float(rows)
		var v1 := float(r + 1) / float(rows)
		for i in range(cols):
			var u0 := float(i) / float(cols)
			var u1 := float(i + 1) / float(cols)
			var p00 := _curtain_pt(top_center, u0, v0, width, length, side_sign)
			var p10 := _curtain_pt(top_center, u1, v0, width, length, side_sign)
			var p11 := _curtain_pt(top_center, u1, v1, width, length, side_sign)
			var p01 := _curtain_pt(top_center, u0, v1, width, length, side_sign)
			# True folded normal from local quad edges so light models the soft linen pleats!
			var n := (p01 - p00).cross(p10 - p00)
			if n.length_squared() < 1e-8:
				n = Vector3.BACK
			else:
				n = n.normalized()
				if n.z < 0.0:
					n = -n
			var shade0 := 0.88 + 0.12 * sin(u0 * PI * 7.0)
			var shade1 := 0.88 + 0.12 * sin(u1 * PI * 7.0)
			var c0 := Color(shade0, shade0 * 0.98, shade0 * 0.94, 0.95)
			var c1 := Color(shade1, shade1 * 0.98, shade1 * 0.94, 0.95)
			b.quad_oriented(p00, p10, p11, p01, n, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1), c0, c1, c1, c0)

static func _curtain_pt(origin: Vector3, u: float, v: float, width: float, length: float, side_sign: float) -> Vector3:
	# Pinched waist around v = 0.64 (tieback) curving gracefully outward toward the jamb, then flaring softly below!
	var pinch := exp(-pow((v - 0.64) / 0.24, 2.0))
	var local_w := width * (1.0 - 0.62 * pinch + 0.12 * v * v)
	var sway_x := side_sign * (0.095 * pinch - 0.035 * pow(maxf(v - 0.64, 0.0), 1.4))
	var x := (u - 0.5) * local_w + sway_x
	var y := -v * length
	var pleat_amp := 0.034 * (1.0 - 0.45 * pinch)
	var z := (sin(u * PI * 7.0) * 0.5 + 0.5) * pleat_amp + 0.036 * sin(v * PI * 0.85)
	return origin + Vector3(x, y, z)

static func _mount_wildflower_vase_slot(root: Node3D, interior_shader: Shader, mat_glass: Material, mat_foliage: Material) -> Node3D:
	var slot := Node3D.new()
	slot.name = "WildflowerVaseModelSlot"
	slot.position = WILDFLOWER_VASE_POS
	slot.rotation_degrees.y = WILDFLOWER_VASE_YAW_DEG
	root.add_child(slot)

	var model := RoomPropLoader.instantiate_prop(
		WILDFLOWER_VASE_GLB_PATH, WILDFLOWER_VASE_HEIGHT, 0.36, 0.36,
		interior_shader, -90.0, 0.26, 0.08, Vector2.ONE, 0.46
	)
	if model:
		slot.add_child(model)
		slot.set_meta("model_loaded", true)
		return slot

	slot.free()
	var fallback := _build_wildflower_bottle(root, mat_glass, mat_foliage)
	fallback.set_meta("model_loaded", false)
	return fallback

static func _build_wildflower_bottle(root: Node3D, mat_glass: Material, mat_foliage: Material) -> Node3D:
	var pos := Vector3(0.41, 0.76, -1.02)
	var b_bottle := CraftMesh.new()
	var bottle_prof: Array[Vector2] = [
		Vector2(0.044, 0.0), Vector2(0.052, 0.018), Vector2(0.054, 0.095),
		Vector2(0.046, 0.128), Vector2(0.022, 0.152), Vector2(0.020, 0.186),
		Vector2(0.026, 0.194), Vector2(0.021, 0.198),
	]
	b_bottle.lathe(pos, bottle_prof, 18, Color(0.86, 0.97, 0.98), Basis.IDENTITY, 0.86, 1.0, false)
	b_bottle.commit(root, "WildflowerGlassBottle", mat_glass, false)

	var bouquet := Node3D.new()
	bouquet.name = "WildflowerBouquet"
	bouquet.position = pos + Vector3(0.0, 0.185, 0.0)
	root.add_child(bouquet)

	var b_fl := CraftMesh.new()
	var stems := [
		[Vector3(0.0, 0.145, 0.01), "daisy", 0.030],
		[Vector3(-0.058, 0.122, 0.032), "cornflower", 0.026],
		[Vector3(0.062, 0.132, -0.018), "daisy", 0.027],
		[Vector3(0.028, 0.168, -0.042), "buttercup", 0.022],
		[Vector3(-0.034, 0.105, -0.045), "buttercup", 0.020],
	]
	for st in stems:
		var tip: Vector3 = st[0]
		var kind: String = st[1]
		var rad: float = st[2]
		var mid := Vector3(tip.x * 0.42, tip.y * 0.52, tip.z * 0.42)
		b_fl.rod(Vector3(0.0, -0.14, 0.0), mid, 0.0032, 0.0028, COL_STEM, 5, 0.72, 0.92)
		b_fl.rod(mid, tip, 0.0028, 0.0022, COL_STEM.lightened(0.06), 5, 0.86, 1.0)
		var leaf_dir := Vector3(tip.x, 0.03, tip.z).normalized()
		b_fl.petal(mid, mid + leaf_dir * 0.058 + Vector3(0.0, 0.015, 0.0), Vector3(-leaf_dir.z, 0.005, leaf_dir.x) * 0.014, COL_LEAF)

		var flower_up := tip.normalized()
		var side_x := flower_up.cross(Vector3.RIGHT if absf(flower_up.x) < 0.8 else Vector3.FORWARD).normalized()
		var side_z := side_x.cross(flower_up).normalized()
		if kind == "daisy":
			for pi in range(7):
				var a := TAU * float(pi) / 7.0
				b_fl.petal(tip, tip + (side_x * cos(a) + side_z * sin(a)) * rad + flower_up * 0.006, (-side_x * sin(a) + side_z * cos(a)) * (rad * 0.28), COL_DAISY, 0.90)
			b_fl.bevel_box(tip + flower_up * 0.005, Vector3(0.016, 0.010, 0.016), 0.004, COL_BUTTERCUP, 0.92, 1.0)
		elif kind == "cornflower":
			for pi in range(6):
				var a := TAU * float(pi) / 6.0
				b_fl.petal(tip, tip + (side_x * cos(a) + side_z * sin(a)) * rad + flower_up * 0.011, (-side_x * sin(a) + side_z * cos(a)) * (rad * 0.34), COL_CORNFLOWER, 0.88)
			b_fl.bevel_box(tip + flower_up * 0.006, Vector3(0.013, 0.010, 0.013), 0.004, Color("3c5d99"), 0.88, 1.0)
		else:
			for pi in range(5):
				var a := TAU * float(pi) / 5.0
				b_fl.petal(tip, tip + (side_x * cos(a) + side_z * sin(a)) * rad + flower_up * 0.010, (-side_x * sin(a) + side_z * cos(a)) * (rad * 0.38), COL_BUTTERCUP, 0.92)

	b_fl.commit(bouquet, "WildflowerStemsAndBlossoms", mat_foliage, true)
	return bouquet

static func _build_wind_chime(root: Node3D, mat_glass: Material, mat_accent: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = "WindowWindChime"
	pivot.position = Vector3(0.94, 2.22, -2.42)
	root.add_child(pivot)

	var b_glass := CraftMesh.new()
	var bell_prof: Array[Vector2] = [
		Vector2(0.044, -0.145), Vector2(0.047, -0.118), Vector2(0.043, -0.090),
		Vector2(0.028, -0.068), Vector2(0.010, -0.056), Vector2(0.0, -0.053),
	]
	b_glass.lathe(Vector3.ZERO, bell_prof, 16, Color(0.84, 0.96, 1.0), Basis.IDENTITY, 0.90, 1.0, false)
	b_glass.commit(pivot, "WindChimeBell", mat_glass, false)

	var b_parts := CraftMesh.new()
	b_parts.rod(Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.055, 0.0), 0.0022, 0.0022, COL_TWINE, 5)
	b_parts.rod(Vector3(0.0, -0.10, 0.0), Vector3(0.0, -0.21, 0.0), 0.0018, 0.0018, COL_TWINE, 5)
	b_parts.bevel_box(Vector3(0.0, -0.125, 0.0), Vector3(0.015, 0.015, 0.015), 0.004, COL_BRASS, 0.88, 1.0)
	b_parts.bevel_box(Vector3(0.0, -0.295, 0.0), Vector3(0.044, 0.165, 0.003), 0.001, COL_PAPER, 0.92, 1.0)
	b_parts.bevel_box(Vector3(0.0, -0.352, 0.0), Vector3(0.044, 0.022, 0.004), 0.001, COL_WAX_RED, 0.92, 1.0)
	b_parts.commit(pivot, "WindChimeStripAndHardware", mat_accent, false)
	return pivot

static func _build_outdoor_pennant(root: Node3D, mat_accent: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = "BalconyPennant"
	pivot.position = Vector3(1.38, 1.48, -3.46)
	root.add_child(pivot)

	var b := CraftMesh.new()
	b.rod(Vector3(0.0, -0.08, 0.0), Vector3(0.0, 0.16, 0.0), 0.012, 0.010, COL_HONEY, 8)
	var a0 := Vector3(0.0, 0.13, 0.0)
	var b0 := Vector3(0.0, -0.045, 0.0)
	var a1 := Vector3(-0.15, 0.098, 0.026)
	var b1 := Vector3(-0.15, -0.005, 0.022)
	var tip := Vector3(-0.33, 0.042, -0.018)
	var col_red := COL_WAX_RED.lightened(0.08).srgb_to_linear()
	col_red.a = 0.96
	var col_cream := COL_PAPER.srgb_to_linear()
	col_cream.a = 0.98
	b.quad_oriented(a0, a1, b1, b0, Vector3.BACK, Vector2(0, 0), Vector2(0.5, 0), Vector2(0.5, 1), Vector2(0, 1), col_red, col_red, col_red, col_red)
	b.quad_oriented(a0, b0, b1, a1, Vector3.FORWARD, Vector2(0, 0), Vector2(0, 1), Vector2(0.5, 1), Vector2(0.5, 0), col_red, col_red, col_red, col_red)
	b.tri_oriented(a1, tip, b1, Vector3.BACK, Vector2(0.5, 0), Vector2(1, 0.5), Vector2(0.5, 1), col_red, col_red, col_red)
	b.tri_oriented(a1, b1, tip, Vector3.FORWARD, Vector2(0.5, 0), Vector2(0.5, 1), Vector2(1, 0.5), col_red, col_red, col_red)
	b.quad_oriented(Vector3(-0.02, 0.12, 0.006), Vector3(-0.055, 0.114, 0.012), Vector3(-0.055, -0.032, 0.010), Vector3(-0.02, -0.040, 0.005), Vector3.BACK, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), col_cream, col_cream, col_cream, col_cream)
	b.commit(pivot, "PennantCloth", mat_accent, false)
	return pivot

static func _build_route_map(root: Node3D, mat_route_map: Material, b_accent: CraftMesh) -> void:
	var center := Vector3(3.226, 1.62, -0.16)
	var basis := Basis(Vector3.RIGHT, deg_to_rad(1.0))
	var map_w := 0.84
	var map_h := 0.66
	var hz := basis.z * (map_w * 0.5)
	var hy := basis.y * (map_h * 0.5)

	var b_map := CraftMesh.new()
	var c_lit := Color(1.0, 1.0, 1.0, 0.98)
	var c_edge := Color(0.95, 0.94, 0.92, 0.88)
	b_map.quad_oriented(
		center - hz - hy, center + hz - hy, center + hz + hy, center - hz + hy,
		Vector3.LEFT,
		Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0),
		c_edge, c_edge, c_lit, c_lit
	)
	b_map.commit(root, "SkyRouteMap", mat_route_map, false)

	var dowel_off := Vector3(-0.009, 0.0, 0.0)
	var top_a: Vector3 = center - hz * 1.04 + hy * 1.01 + dowel_off
	var top_b: Vector3 = center + hz * 1.04 + hy * 1.01 + dowel_off
	var bot_a: Vector3 = center - hz * 1.04 - hy * 1.01 + dowel_off
	var bot_b: Vector3 = center + hz * 1.04 - hy * 1.01 + dowel_off
	b_accent.rod(top_a, top_b, 0.012, 0.012, COL_WALNUT.lightened(0.04), 8, 0.76, 0.96)
	b_accent.rod(bot_a, bot_b, 0.011, 0.011, COL_WALNUT.lightened(0.04), 8, 0.76, 0.96)
	var pin_pt: Vector3 = center + hy * 1.24 + Vector3(-0.005, 0.0, 0.0)
	b_accent.rod(center - hz * 0.64 + hy * 1.01 + dowel_off, pin_pt, 0.0024, 0.0024, COL_TWINE, 5)
	b_accent.rod(center + hz * 0.64 + hy * 1.01 + dowel_off, pin_pt, 0.0024, 0.0024, COL_TWINE, 5)
	b_accent.bevel_box(pin_pt + Vector3(-0.004, 0.0, 0.0), Vector3(0.010, 0.018, 0.018), 0.004, COL_BRASS, 0.86, 1.0)
	for sz in [-1.0, 1.0]:
		var tack: Vector3 = center + hz * (sz * 1.04) + hy * 1.01 + dowel_off
		b_accent.bevel_box(tack, Vector3(0.015, 0.019, 0.019), 0.004, COL_BRASS, 0.84, 1.0)

static func _build_feathered_contact_shadows(root: Node3D) -> void:
	# Tight, soft radially feathered ground contact shadows (zero hard-edged oval blobs!).
	var shadow_tex := PaintedTextures.create_soft_shadow_texture()
	var s_mat := StandardMaterial3D.new()
	s_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s_mat.albedo_texture = shadow_tex
	s_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.42)
	s_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	# Tightly fitted to actual feet/bases in a single batched horizontal mesh!
	# (Postman contact shadow is mounted directly under TitlePostman so it always tracks character placement.)
	var b := CraftMesh.new()
	var specs := [
		# Sorting table 4 individual leg foot shadows + soft under-table pool
		[Vector3(-0.62, 0.003, -1.16), 0.24, 0.24],
		[Vector3(0.38, 0.003, -1.16), 0.24, 0.24],
		[Vector3(-0.62, 0.003, -0.68), 0.24, 0.24],
		[Vector3(0.38, 0.003, -0.68), 0.24, 0.24],
		[Vector3(SORTING_TABLE_POS.x, 0.002, SORTING_TABLE_POS.z), 1.24, 0.66],
		# GLB Cabinet, Hamper, Chair, Lemon, SideTable, Stool
		[Vector3(CABINET_POS.x, 0.003, CABINET_POS.z), 1.06, 0.68],
		[Vector3(HAMPER_POS.x, 0.003, HAMPER_POS.z), 0.86, 0.76],
		[Vector3(CHAIR_POS.x, 0.003, CHAIR_POS.z), 0.96, 0.92],
		[Vector3(LEMON_POS.x, 0.003, LEMON_POS.z), 0.48, 0.48],
		[Vector3(SIDE_TABLE_TEA_POS.x, 0.003, SIDE_TABLE_TEA_POS.z), 0.50, 0.50],
		[Vector3(WOODEN_STOOL_POS.x, 0.004, WOODEN_STOOL_POS.z), 0.44, 0.44],
	]
	var col_w := Color.WHITE
	for sp in specs:
		var c: Vector3 = sp[0]
		var wx: float = sp[1] * 0.5
		var wz: float = sp[2] * 0.5
		b.quad_oriented(
			c + Vector3(-wx, 0.0, wz), c + Vector3(wx, 0.0, wz),
			c + Vector3(wx, 0.0, -wz), c + Vector3(-wx, 0.0, -wz),
			Vector3.UP, Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0),
			col_w, col_w, col_w, col_w
		)
	b.commit(root, "FeatheredContactShadows", s_mat, false)

static func _build_sunbeams_and_dust(root: Node3D, sunbeam_shader: Shader) -> void:
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = sunbeam_shader
	beam_mat.set_shader_parameter("is_dust_mote", false)
	beam_mat.set_shader_parameter("tint", Color(1.0, 0.94, 0.78, 0.052))

	var beam_specs := [
		[Vector3(0.42, 1.42, -1.52), Vector3(0.96, 2.65, 1.0), Vector3(-25.0, -24.0, 14.0)],
		[Vector3(0.18, 1.18, -0.96), Vector3(0.86, 2.35, 1.0), Vector3(-26.0, 22.0, 12.0)],
		[Vector3(0.68, 1.48, -1.68), Vector3(0.68, 2.10, 1.0), Vector3(-23.0, -6.0, 16.0)],
	]
	for idx in range(beam_specs.size()):
		var spec: Array = beam_specs[idx]
		var mi := MeshInstance3D.new()
		mi.name = "MorningSunbeam_%d" % idx
		var q := QuadMesh.new()
		var sz: Vector3 = spec[1]
		q.size = Vector2(sz.x, sz.y)
		mi.mesh = q
		mi.material_override = beam_mat
		mi.position = spec[0]
		mi.rotation_degrees = spec[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)

	var dust_mat := ShaderMaterial.new()
	dust_mat.shader = sunbeam_shader
	dust_mat.set_shader_parameter("is_dust_mote", true)
	dust_mat.set_shader_parameter("tint", Color(1.0, 0.95, 0.78, 0.48))
	dust_mat.set_shader_parameter("drift_speed", 0.30)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	mm.mesh = quad
	var mote_count := 40
	mm.instance_count = mote_count

	var rng := RandomNumberGenerator.new()
	rng.seed = 4072026
	for i in range(mote_count):
		var t := rng.randf()
		var base_p := Vector3(0.56, 1.82, -2.30).lerp(Vector3(-0.08, 0.72, 0.45), t)
		var jitter := Vector3(rng.randf_range(-0.62, 0.62), rng.randf_range(-0.36, 0.42), rng.randf_range(-0.30, 0.30))
		var sc := rng.randf_range(0.012, 0.025)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), base_p + jitter))

	var dust_mmi := MultiMeshInstance3D.new()
	dust_mmi.name = "MorningDustMotes"
	dust_mmi.multimesh = mm
	dust_mmi.material_override = dust_mat
	dust_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(dust_mmi)

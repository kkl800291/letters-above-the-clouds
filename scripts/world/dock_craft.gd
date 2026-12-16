extends RefCounted
class_name DockCraft

## High-craft reusable sky-harbor jetty builder for the 4 outer archipelago islands:
##   - Procedural weathered timber plank & carved marble flagstone textures (ghibli_toon.gdshader)
##   - Multi-plank beveled deck with longitudinal stringers, joists, diagonal X-bracing & deep pilings
##   - Cast-brass mooring bollards, dark-iron/brass reinforcement hoops & coiled 3D hemp ropes
##   - Timber/marble guardrails with draped rope garlands & lashed twin bumper fender pilings
##   - Dual warm harbor lanterns (outer beacon + onshore hanging bracket) registered to night_fixtures
##   - Adaptive onshore stone landing stairs sculpted to real outer_surface_y terrain (zero grass clipping)

const Batch := preload("res://scripts/scenery/paint_batch.gd")
const ArchipelagoCopy := preload("res://scripts/story/archipelago_copy.gd")
const ArchipelagoData := preload("res://scripts/world/archipelago_data.gd")
const NightLightsScript := preload("res://scripts/world/night_lights.gd")
const TOON_SHADER := preload("res://shaders/ghibli_toon.gdshader")

const IRON := Color("3e4852")
const BRASS := Color("dfba62")
const BRASS_DARK := Color("b48c3e")
const ROPE := Color("d9be92")
const ROPE_SHADE := Color("bea071")

static func _theme_palette(theme: String) -> Dictionary:
	match theme:
		"lighthouse":
			return {
				"is_stone": false,
				"plank_base": Color("cfa67c"),
				"plank_alt": Color("c2966b"),
				"beam": Color("7d5539"),
				"post": Color("e9e3d5"), # Crisp maritime whitewashed posts
				"rail": Color("b8865c"),
				"cap": Color("c84d3b"), # Red lighthouse cap trim
				"stone_a": Color("d5d0c4"),
				"stone_b": Color("bec4cb"),
				"pennant_a": Color("df5340"),
				"pennant_b": Color("fff4d6"),
				"lamp_halo": Color(1.0, 0.74, 0.30, 1.0),
			}
		"terraces":
			return {
				"is_stone": false,
				"plank_base": Color("d3a26e"),
				"plank_alt": Color("c18e5b"),
				"beam": Color("794f31"),
				"post": Color("8e5e3c"),
				"rail": Color("be8c5c"),
				"cap": Color("d9a84f"),
				"stone_a": Color("cec2ac"),
				"stone_b": Color("b8ab95"),
				"pennant_a": Color("e8b243"),
				"pennant_b": Color("fff3d0"),
				"lamp_halo": Color(1.0, 0.76, 0.34, 1.0),
			}
		"hotspring":
			return {
				"is_stone": false,
				"plank_base": Color("a77a58"), # Warm smoked hinoki cedar
				"plank_alt": Color("966a4a"),
				"beam": Color("5e3e2a"),
				"post": Color("734b34"),
				"rail": Color("b8493c"), # Vermilion onsen lacquer rail accent
				"cap": Color("3b444e"),
				"stone_a": Color("8d959e"), # Volcanic slate landing steps
				"stone_b": Color("747d87"),
				"pennant_a": Color("47afa0"),
				"pennant_b": Color("f8e9d2"),
				"lamp_halo": Color(1.0, 0.68, 0.28, 1.0),
			}
		_: # observatory
			return {
				"is_stone": true,
				"plank_base": Color("ebe7dc"),
				"plank_alt": Color("ddd9cd"),
				"beam": Color("b2b8c4"),
				"post": Color("e6e2d8"),
				"rail": Color("d4d8e0"),
				"cap": Color("dfb458"), # Celestial brass cap finials
				"stone_a": Color("e6e2d6"),
				"stone_b": Color("c8ceda"),
				"pennant_a": Color("5c86d6"),
				"pennant_b": Color("f6df98"),
				"lamp_halo": Color(0.96, 0.84, 0.48, 1.0),
			}

static func _hash2(x: int, y: int, seed_v: int) -> float:
	var n := (x * 374761393 + y * 668265263 + seed_v * 1442695041) & 0x7fffffff
	n = ((n >> 13) ^ n) * 1274126177
	return float((n ^ (n >> 16)) & 0x7fffffff) / 2147483647.0

static func _val_noise(fx: float, fy: float, seed_v: int) -> float:
	var ix := int(floorf(fx))
	var iy := int(floorf(fy))
	var tx := fx - float(ix)
	var ty := fy - float(iy)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a := _hash2(ix, iy, seed_v)
	var b := _hash2(ix + 1, iy, seed_v)
	var c := _hash2(ix, iy + 1, seed_v)
	var d := _hash2(ix + 1, iy + 1, seed_v)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)

static func _make_deck_material(theme: String, pal: Dictionary) -> ShaderMaterial:
	var baked_path := "res://assets/textures/docks/dock_%s.png" % theme
	var tex: Texture2D = null
	if ResourceLoader.exists(baked_path):
		tex = ResourceLoader.load(baked_path) as Texture2D
	if not tex:
		tex = _generate_deck_texture(theme, pal)
	var mat := ShaderMaterial.new()
	mat.shader = TOON_SHADER
	mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("albedo_color", Color.WHITE)
	mat.set_shader_parameter("shadow_tint", Color(0.46, 0.66, 0.84, 1.0))
	mat.set_shader_parameter("shadow_strength", 0.48)
	mat.set_shader_parameter("shade_threshold", 0.06)
	mat.set_shader_parameter("shade_softness", 0.16)
	mat.set_shader_parameter("rim_amount", 0.18)
	return mat

static func _generate_deck_texture(theme: String, pal: Dictionary) -> Texture2D:
	var w := 256
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var is_stone: bool = pal["is_stone"]
	var base_c: Color = pal["plank_base"]
	var alt_c: Color = pal["plank_alt"]
	var seed_v: int = absi(hash(theme)) % 997

	if not is_stone:
		# Weathered painterly multi-plank cedar/oak wood-grain texture
		for py in range(h):
			var v := float(py) / float(h)
			var plank_id := int(floorf(v * 4.0))
			var local_v := fmod(v * 4.0, 1.0)
			var plank_tint := base_c.lerp(alt_c, 0.35 + 0.65 * _hash2(plank_id, 3, seed_v))
			var edge_seam := smoothstep(0.0, 0.065, local_v) * (1.0 - smoothstep(0.935, 1.0, local_v))
			for px in range(w):
				var u := float(px) / float(w)
				var grain_wob := _val_noise(u * 4.5 + float(plank_id) * 3.1, local_v * 3.2, seed_v + 11) * 1.4
				var ring := sin((local_v * 18.0 + grain_wob * 5.2 + float(plank_id) * 1.7) * PI) * 0.5 + 0.5
				var fine := _val_noise(u * 26.0, local_v * 6.0 + float(plank_id) * 5.0, seed_v + 29)
				var weather := _val_noise(u * 7.0 + float(plank_id), v * 7.0, seed_v + 53)
				var shade := 0.86 + 0.14 * ring + 0.08 * (fine - 0.5) + 0.08 * (weather - 0.5)
				# Subtle sun-bleached edge highlight just inside each plank chamfer
				var bevel := 1.0 + 0.055 * (1.0 - smoothstep(0.06, 0.16, local_v))
				var col := plank_tint * shade * bevel
				# Plank end butt-joint & recessed dark seam
				var butt_u := fmod(u + float(plank_id) * 0.37, 1.0)
				var butt_seam := smoothstep(0.0, 0.014, butt_u) * (1.0 - smoothstep(0.986, 1.0, butt_u))
				var seam := minf(edge_seam, butt_seam)
				col = col.darkened((1.0 - seam) * 0.42)
				# Small dark iron nail heads near plank joints
				for nu in [0.045, 0.955]:
					for nv in [0.24, 0.76]:
						var nd := Vector2((butt_u - nu) * 3.2, local_v - nv).length()
						if nd < 0.055:
							col = col.lerp(IRON, (1.0 - nd / 0.055) * 0.72)
				img.set_pixel(px, py, col.clamp())
	else:
		# Carved pale celestial marble ashlar flagstone texture with subtle mineral veining
		for py in range(h):
			var v := float(py) / float(h)
			var row := int(floorf(v * 4.0))
			var lv := fmod(v * 4.0, 1.0)
			for px in range(w):
				var u := float(px) / float(w)
				var su := fmod(u * 2.0 + (0.5 if row % 2 == 1 else 0.0), 1.0)
				var tile_id := int(floorf(u * 2.0)) + row * 7
				var tile_c := base_c.lerp(alt_c, 0.25 + 0.55 * _hash2(tile_id, row, seed_v))
				var vein_n := _val_noise(u * 6.0 + _val_noise(u * 12.0, v * 12.0, seed_v) * 1.6, v * 6.0, seed_v + 17)
				var vein := smoothstep(0.46, 0.52, vein_n) * (1.0 - smoothstep(0.52, 0.58, vein_n))
				var mottle := _val_noise(u * 10.0, v * 10.0, seed_v + 41)
				var seam_x := smoothstep(0.0, 0.032, su) * (1.0 - smoothstep(0.968, 1.0, su))
				var seam_y := smoothstep(0.0, 0.050, lv) * (1.0 - smoothstep(0.950, 1.0, lv))
				var seam := minf(seam_x, seam_y)
				var col := tile_c * (0.93 + 0.10 * mottle)
				col = col.lerp(Color("a9b2c4"), vein * 0.32)
				col = col.darkened((1.0 - seam) * 0.24)
				img.set_pixel(px, py, col.clamp())

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _add_uv_box(st: SurfaceTool, center: Vector3, size: Vector3, uv_scale: Vector2, uv_offset: Vector2) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var faces := [
		# Top (+Y)
		[Vector3.UP, Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz),
			Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, size.z), Vector2(0, size.z)],
		# Bottom (-Y)
		[Vector3.DOWN, Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz),
			Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, size.z), Vector2(0, size.z)],
		# Front (+Z)
		[Vector3.BACK, Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz),
			Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(0, size.y)],
		# Back (-Z)
		[Vector3.FORWARD, Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz),
			Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(0, size.y)],
		# Right (+X)
		[Vector3.RIGHT, Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz),
			Vector2(0, 0), Vector2(size.z, 0), Vector2(size.z, size.y), Vector2(0, size.y)],
		# Left (-X)
		[Vector3.LEFT, Vector3(-hx, -hy, -hz), Vector3(-hx, -hy, hz), Vector3(-hx, hy, hz), Vector3(-hx, hy, -hz),
			Vector2(0, 0), Vector2(size.z, 0), Vector2(size.z, size.y), Vector2(0, size.y)],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var v0: Vector3 = center + f[1]
		var v1: Vector3 = center + f[2]
		var v2: Vector3 = center + f[3]
		var v3: Vector3 = center + f[4]
		var u0: Vector2 = uv_offset + f[5] * uv_scale
		var u1: Vector2 = uv_offset + f[6] * uv_scale
		var u2: Vector2 = uv_offset + f[7] * uv_scale
		var u3: Vector2 = uv_offset + f[8] * uv_scale
		st.set_normal(n); st.set_uv(u0); st.add_vertex(v0)
		st.set_normal(n); st.set_uv(u1); st.add_vertex(v1)
		st.set_normal(n); st.set_uv(u2); st.add_vertex(v2)
		st.set_normal(n); st.set_uv(u0); st.add_vertex(v0)
		st.set_normal(n); st.set_uv(u2); st.add_vertex(v2)
		st.set_normal(n); st.set_uv(u3); st.add_vertex(v3)

static func _add_brass_bollard(b: Batch, pos: Vector3) -> void:
	# Heavy iron deck mounting flange + cast-brass waist + domed head + twin cross-horns
	b.box(pos + Vector3.UP * 0.025, Vector3(0.42, 0.05, 0.42), IRON)
	for bx in [-0.15, 0.15]:
		for bz in [-0.15, 0.15]:
			b.pole(pos + Vector3(bx, 0.04, bz), pos + Vector3(bx, 0.075, bz), 0.026, 0.022, BRASS_DARK, 5)
	b.pole(pos + Vector3.UP * 0.04, pos + Vector3.UP * 0.14, 0.145, 0.115, BRASS_DARK, 10)
	b.pole(pos + Vector3.UP * 0.13, pos + Vector3.UP * 0.40, 0.102, 0.112, BRASS, 10)
	b.pole(pos + Vector3.UP * 0.38, pos + Vector3.UP * 0.46, 0.145, 0.132, BRASS, 10)
	b.pole(pos + Vector3.UP * 0.46, pos + Vector3.UP * 0.51, 0.125, 0.045, BRASS.lightened(0.14), 10)
	# Twin horizontal mooring horns
	b.pole(pos + Vector3(-0.22, 0.34, 0.0), pos + Vector3(0.22, 0.34, 0.0), 0.042, 0.042, BRASS_DARK, 8)
	# Single hemp loop around bollard waist
	for band in range(2):
		var by := 0.18 + float(band) * 0.044
		b.pole(pos + Vector3.UP * by, pos + Vector3.UP * (by + 0.036), 0.128, 0.128, ROPE if band == 0 else ROPE_SHADE, 10)

static func _add_rope_coil(b: Batch, center: Vector3, outer_r: float, layers: int, toward_bollard: Vector3) -> void:
	var segs := 14
	for layer in range(layers):
		var y := center.y + 0.028 + float(layer) * 0.046
		var turns := 3 if layer == 0 else 2
		for t_i in range(turns):
			var r := outer_r - float(t_i) * 0.068 - float(layer) * 0.035
			if r < 0.07:
				continue
			var col := ROPE if (layer + t_i) % 2 == 0 else ROPE_SHADE
			for s in range(segs):
				var a1 := float(s) * TAU / float(segs)
				var a2 := float(s + 1) * TAU / float(segs)
				var p1 := Vector3(center.x + cos(a1) * r, y, center.z + sin(a1) * r)
				var p2 := Vector3(center.x + cos(a2) * r, y, center.z + sin(a2) * r)
				b.pole(p1, p2, 0.029, 0.029, col, 6)
	# Trailing hemp lead running from coil toward the nearest bollard base
	var lead_start := center + Vector3(0.0, 0.03, 0.0) + (toward_bollard - center).normalized() * (outer_r * 0.72)
	var lead_mid := lead_start.lerp(toward_bollard, 0.5) + Vector3(0.04, 0.05, 0.02)
	b.pole(lead_start, lead_mid, 0.028, 0.028, ROPE, 6)
	b.pole(lead_mid, toward_bollard + Vector3.UP * 0.18, 0.028, 0.028, ROPE_SHADE, 6)

static func _add_fender_cluster(b: Batch, base_pos: Vector3, pal: Dictionary) -> void:
	var beam_col: Color = pal["beam"]
	var cap_col: Color = pal["cap"]
	# Twin heavy weathered bumper pilings lashed tightly together with iron bands & hemp rope
	var offsets := [Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, -0.34)]
	for i in range(offsets.size()):
		var p: Vector3 = base_pos + offsets[i]
		var top_y := 0.66 if i == 0 else 0.52
		b.pole(p - Vector3.UP * 3.35, p + Vector3.UP * top_y, 0.155, 0.142, beam_col.darkened(0.08 * float(i)), 9)
		b.pole(p + Vector3.UP * top_y, p + Vector3.UP * (top_y + 0.06), 0.148, 0.095, cap_col, 9)
		# Iron & brass reinforcement hoops
		b.pole(p + Vector3.UP * (top_y - 0.14), p + Vector3.UP * (top_y - 0.06), 0.154, 0.154, IRON, 9)
		b.pole(p + Vector3.UP * 0.06, p + Vector3.UP * 0.14, 0.158, 0.158, BRASS_DARK, 9)
	# Triple hemp lashing bands binding the twin bumper posts together
	for band in range(3):
		var by := 0.22 + float(band) * 0.055
		var c := base_pos + Vector3(0.0, by, -0.17)
		b.box(c, Vector3(0.32, 0.042, 0.62), ROPE if band != 1 else ROPE_SHADE)

static func build_jetty(
	parent: Node3D,
	spec: Dictionary,
	shared_mats: Dictionary,
	anim_handles: Dictionary
) -> Dictionary:
	var dock_p: Vector3 = spec["dock_local"]
	var yaw_rad := deg_to_rad(float(spec["dock_yaw_deg"]))
	var theme: String = spec["theme"]
	var pal := _theme_palette(theme)
	var is_stone: bool = pal["is_stone"]

	var jetty := Node3D.new()
	jetty.name = "AirshipJetty"
	jetty.position = dock_p
	jetty.rotation.y = yaw_rad
	parent.add_child(jetty)

	var basis := Basis(Vector3.UP, yaw_rad)
	var deck_top := 0.08 # Compatible with disembark_pos (+0.25) and pier_pos (+0.10)

	# 1. Textured multi-plank wooden deck (or carved marble flagstone deck for Observatory)
	#    Spans z = -0.35 (onshore abutment) to z = +4.45 (over cloud edge), width 3.48m
	var deck_st := SurfaceTool.new()
	deck_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plank_count := 16 if not is_stone else 8
	var z_start := -0.35
	var z_end := 4.45
	var pitch := (z_end - z_start) / float(plank_count)
	var gap := 0.022 if not is_stone else 0.016
	for i in range(plank_count):
		var pz := z_start + (float(i) + 0.5) * pitch
		var wob_y := (0.004 if i % 2 == 0 else -0.004) if not is_stone else 0.0
		var plank_w := 3.46 - (0.02 if i % 3 == 0 else 0.0)
		var plank_d := pitch - gap
		var uv_off := Vector2(fmod(float(i) * 0.23, 1.0), float(i % 4) * 0.25)
		var uv_sc := Vector2(0.38, 0.72) if not is_stone else Vector2(0.32, 0.36)
		_add_uv_box(deck_st, Vector3(0.0, deck_top - 0.065 + wob_y, pz), Vector3(plank_w, 0.13, plank_d), uv_sc, uv_off)

	var deck_mi := MeshInstance3D.new()
	deck_mi.name = "JettyDeck"
	deck_mi.mesh = deck_st.commit()
	deck_mi.material_override = _make_deck_material(theme, pal)
	jetty.add_child(deck_mi)

	# 2. Structural substructure, guardrails, bollards, coiled ropes, fender pilings & onshore stone steps
	var b := Batch.new()
	var beam_col: Color = pal["beam"]
	var post_col: Color = pal["post"]
	var rail_col: Color = pal["rail"]
	var cap_col: Color = pal["cap"]
	var stone_a: Color = pal["stone_a"]
	var stone_b: Color = pal["stone_b"]

	# Longitudinal main stringers, center keel beam & outer deck edge curbs
	for sx in [-1.42, 0.0, 1.42]:
		var bw := 0.24 if sx != 0.0 else 0.20
		b.box(Vector3(sx, -0.14, 2.02), Vector3(bw, 0.24, 4.96), beam_col)
	# Transverse cross-joists under the planks
	for jz in [-0.25, 0.70, 1.65, 2.60, 3.55, 4.32]:
		b.box(Vector3(0.0, -0.09, jz), Vector3(3.48, 0.12, 0.16), beam_col.darkened(0.06))
	# Chamfered outer wheel-guard curbs along left & right deck edges (+ brass inlay on Observatory)
	for sx in [-1.66, 1.66]:
		b.box(Vector3(sx, deck_top + 0.045, 2.05), Vector3(0.16, 0.11, 4.82), beam_col if not is_stone else post_col)
		if is_stone:
			b.box(Vector3(sx * 0.92, deck_top + 0.012, 2.05), Vector3(0.055, 0.025, 4.76), BRASS)
	# Front boarding lip timber & brass threshold plate at z = 4.45
	b.box(Vector3(0.0, deck_top - 0.01, 4.46), Vector3(3.48, 0.15, 0.14), beam_col)
	b.box(Vector3(0.0, deck_top + 0.008, 4.40), Vector3(2.85, 0.025, 0.09), BRASS_DARK)

	# Deep support pilings + diagonal under-pier timber X-bracing
	var piling_zs := [0.25, 2.25, 4.15]
	for pi in range(piling_zs.size()):
		var pz: float = piling_zs[pi]
		for sx in [-1.46, 1.46]:
			var p_top := Vector3(sx, -0.02, pz)
			var p_bot := Vector3(sx, -3.55, pz)
			b.pole(p_bot, p_top, 0.145, 0.135, beam_col, 8)
			b.pole(Vector3(sx, -0.45, pz), Vector3(sx, -0.35, pz), 0.154, 0.154, IRON, 8)
		# Cross X-bracing between left & right pilings underneath the deck
		b.pole(Vector3(-1.44, -0.28, pz), Vector3(1.44, -2.05, pz), 0.072, 0.072, beam_col.darkened(0.10), 6)
		b.pole(Vector3(1.44, -0.28, pz), Vector3(-1.44, -2.05, pz), 0.072, 0.072, beam_col.darkened(0.10), 6)
		# Longitudinal diagonal struts between consecutive bays
		if pi < piling_zs.size() - 1:
			var next_z: float = piling_zs[pi + 1]
			for sx in [-1.46, 1.46]:
				b.pole(Vector3(sx, -1.75, pz), Vector3(sx, -0.25, next_z), 0.075, 0.075, beam_col.darkened(0.08), 6)
				b.pole(Vector3(sx, -0.25, pz), Vector3(sx, -1.75, next_z), 0.068, 0.068, beam_col.darkened(0.12), 6)

	# 3. Side guardrails (left & right), iron/brass collars, intermediate balusters & catenary ropes
	var rail_zs := [-0.30, 1.20, 2.68, 4.15]
	for sx in [-1.56, 1.56]:
		for i in range(rail_zs.size()):
			var pz: float = rail_zs[i]
			var post_h := 1.02 if (i == 0 or i == rail_zs.size() - 1) else 0.92
			var rad := 0.112 if (i == 0 or i == rail_zs.size() - 1) else 0.092
			b.pole(Vector3(sx, -0.24, pz), Vector3(sx, post_h, pz), rad, rad * 0.92, post_col, 8)
			# Metal collar & decorative cap finial
			b.pole(Vector3(sx, post_h - 0.16, pz), Vector3(sx, post_h - 0.08, pz), rad * 1.12, rad * 1.12, IRON if not is_stone else BRASS, 8)
			b.pole(Vector3(sx, post_h, pz), Vector3(sx, post_h + 0.09, pz), rad * 1.24, rad * 0.65, cap_col, 8)
			if i == rail_zs.size() - 1:
				# Hemp rope lashing near outer corner mooring posts
				for band in range(3):
					var ry := 0.42 + float(band) * 0.042
					b.pole(Vector3(sx, ry, pz), Vector3(sx, ry + 0.032, pz), rad * 1.20, rad * 1.20, ROPE if band != 1 else ROPE_SHADE, 9)
			if i > 0:
				var prev_z: float = rail_zs[i - 1]
				var mid_z := (prev_z + pz) * 0.5
				var bay_len := pz - prev_z
				# Top handrail & mid rail
				b.box(Vector3(sx, 0.84, mid_z), Vector3(0.11, 0.085, bay_len + 0.04), rail_col)
				b.box(Vector3(sx, 0.44, mid_z), Vector3(0.08, 0.065, bay_len + 0.02), beam_col if not is_stone else post_col)
				# Center baluster spindle
				b.pole(Vector3(sx, deck_top, mid_z), Vector3(sx, 0.82, mid_z), 0.042, 0.038, post_col, 6)
				# Graceful draped hemp rope garland along outside of guardrail
				var last_r := Vector3(sx * 1.05, 0.72, prev_z)
				for s in range(1, 7):
					var t := float(s) / 6.0
					var next_r := Vector3(sx * 1.05, 0.72 - 0.16 * sin(t * PI), lerpf(prev_z, pz, t))
					b.pole(last_r, next_r, 0.024, 0.024, ROPE, 5)
					last_r = next_r

	# 4. Styled Sky-Harbor Mooring Bollards + Coiled Hemp Ropes (with procedural fallback)
	var bol_l1 := Vector3(-1.26, deck_top, 2.38)
	var bol_l2 := Vector3(-1.24, deck_top, 3.88)
	var bol_r1 := Vector3(1.26, deck_top, 1.92)
	var bollard_glb_ok := false
	for b_spec in [
		{"pos": bol_l2, "yaw": 24.0, "h": 0.72},
		{"pos": bol_r1, "yaw": -145.0, "h": 0.68},
	]:
		var bm := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/mooring_bollard_set.glb", float(b_spec["h"]), Color(0.54, 0.74, 0.88))
		if bm:
			bm.position = b_spec["pos"]
			bm.rotation_degrees.y = float(b_spec["yaw"])
			ModelStyleHelper.apply_distance_cull(bm, 95.0)
			jetty.add_child(bm)
			bollard_glb_ok = true
	if not bollard_glb_ok:
		_add_brass_bollard(b, bol_l2)
		_add_brass_bollard(b, bol_r1)
		_add_rope_coil(b, Vector3(-0.92, deck_top, 3.60), 0.25, 2, bol_l2)
		_add_rope_coil(b, Vector3(0.95, deck_top, 1.72), 0.22, 2, bol_r1)
	_add_brass_bollard(b, bol_l1)

	# Styled Pier Supply Cluster (crate + vintage lifebuoy + coiled rope + harbor bell) on right onshore corner
	var supply_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/pier_supply_rack.glb", 1.06, Color(0.54, 0.74, 0.88))
	if supply_glb:
		supply_glb.name = "JettySupplyCluster"
		supply_glb.position = Vector3(1.10, deck_top, 0.42)
		supply_glb.rotation_degrees.y = -32.0
		ModelStyleHelper.apply_distance_cull(supply_glb, 95.0)
		jetty.add_child(supply_glb)

	# 5. Lashed twin bumper fender pilings protecting front pier corners & mid-flanks
	_add_fender_cluster(b, Vector3(-1.82, 0.0, 4.30), pal)
	_add_fender_cluster(b, Vector3(1.82, 0.0, 4.30), pal)
	for sx in [-1.78, 1.78]:
		var fp := Vector3(sx, 0.0, 1.55)
		b.pole(fp - Vector3.UP * 3.15, fp + Vector3.UP * 0.56, 0.138, 0.128, beam_col, 8)
		b.pole(fp + Vector3.UP * 0.56, fp + Vector3.UP * 0.61, 0.142, 0.09, cap_col, 8)
		b.pole(fp + Vector3.UP * 0.38, fp + Vector3.UP * 0.45, 0.148, 0.148, IRON, 8)

	# 6. Theme-colored harbor wind pennant mast on the left outer tip post
	var pen_base := Vector3(-1.56, 1.02, 4.15)
	b.pole(pen_base, pen_base + Vector3.UP * 1.65, 0.048, 0.036, beam_col if not is_stone else BRASS, 7)
	b.pole(pen_base + Vector3.UP * 1.64, pen_base + Vector3.UP * 1.74, 0.072, 0.032, BRASS, 7)
	var flag_top := pen_base + Vector3.UP * 1.56
	b.triangle(flag_top, flag_top + Vector3(-0.78, -0.10, 0.16), flag_top - Vector3.UP * 0.44, pal["pennant_a"])
	b.triangle(flag_top - Vector3(0.0, 0.07, -0.01), flag_top + Vector3(-0.50, -0.12, 0.12), flag_top - Vector3.UP * 0.34, pal["pennant_b"])

	# 7. Onshore entry warm hanging harbor lantern (styled harbor lantern post + real OmniLight3D)
	var lp_base := Vector3(-1.54, deck_top, -0.28)
	var lamp_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/harbor_lantern_post.glb", 2.72, Color(0.54, 0.74, 0.88))
	var lamp_bulb_pos := lp_base + Vector3(0.46, 2.16, 0.0)
	if lamp_glb:
		lamp_glb.name = "JettyEntryLanternPost"
		lamp_glb.position = lp_base
		lamp_glb.rotation_degrees.y = 90.0
		ModelStyleHelper.apply_distance_cull(lamp_glb, 95.0)
		jetty.add_child(lamp_glb)
	else:
		var arm_base := Vector3(-1.56, 1.00, -0.30)
		b.pole(arm_base, arm_base + Vector3.UP * 1.85, 0.088, 0.068, post_col, 8)
		b.pole(arm_base + Vector3.UP * 1.76, arm_base + Vector3.UP * 1.88, 0.098, 0.055, cap_col, 8)
		var arm_root := arm_base + Vector3.UP * 1.64
		var arm_tip := arm_root + Vector3(0.56, 0.06, 0.0)
		b.pole(arm_root, arm_tip, 0.040, 0.034, IRON, 6)
		b.pole(arm_root - Vector3.UP * 0.34, arm_root + Vector3(0.32, 0.02, 0.0), 0.026, 0.026, IRON, 5)
		b.box(arm_tip - Vector3.UP * 0.08, Vector3(0.32, 0.08, 0.32), IRON)
		b.box(arm_tip - Vector3.UP * 0.42, Vector3(0.22, 0.05, 0.22), BRASS_DARK)
		lamp_bulb_pos = arm_tip - Vector3.UP * 0.25
	NightLightsScript.add_glow_fixture(
		jetty,
		lamp_bulb_pos,
		0.105,
		0.86,
		Color("ded9ca"),
		Color("ffec9e") * 1.42,
		pal["lamp_halo"],
		0.92,
		anim_handles["night_fixtures"],
		"JettyEntryLantern",
		11.5,
		1.95
	)

	# 8. Adaptive Onshore Stone Landing Steps (登岸石阶) smoothly matching real terrain height!
	#    Eliminates grass/dirt poking through onshore pier planks on all 4 islands.
	var step_z_start := -0.36
	var step_z_end := -2.86
	var step_count := 6
	var end_world_p := dock_p + basis * Vector3(0.0, 0.0, step_z_end)
	var end_ty_local := ArchipelagoData.outer_surface_y(spec, end_world_p.x, end_world_p.z) - dock_p.y
	var end_top := maxf(deck_top + 0.04, end_ty_local + 0.05)
	var step_depth := (step_z_start - step_z_end) / float(step_count)
	var prev_top := deck_top
	for s_i in range(step_count):
		var t := float(s_i + 1) / float(step_count)
		var sz := lerpf(step_z_start, step_z_end, (float(s_i) + 0.5) / float(step_count))
		# Sample terrain along walkable stair center so steps follow the trail cleanly
		var center_wp := dock_p + basis * Vector3(0.0, 0.0, sz)
		var center_ty := ArchipelagoData.outer_surface_y(spec, center_wp.x, center_wp.z) - dock_p.y
		var target_top := maxf(lerpf(deck_top, end_top, t), center_ty + 0.03)
		target_top = maxf(target_top, prev_top)
		prev_top = target_top
		var skirt_bot := minf(-0.55, center_ty - 0.65)
		var block_h := maxf(0.28, target_top - skirt_bot)
		var block_c := Vector3(0.0, target_top - block_h * 0.5, sz)
		var col := stone_a if s_i % 2 == 0 else stone_b
		b.box(block_c, Vector3(3.24, block_h, step_depth + 0.08), col)
		# Crisp low stone cheek walls flanking the landing staircase (retaining side banks cleanly)
		for side_x in [-1.72, 1.72]:
			var side_wp := dock_p + basis * Vector3(side_x, 0.0, sz)
			var side_ty := ArchipelagoData.outer_surface_y(spec, side_wp.x, side_wp.z) - dock_p.y
			var cheek_top := maxf(target_top + 0.24, side_ty + 0.10)
			var cheek_bot := minf(skirt_bot, side_ty - 0.55)
			var cheek_h := maxf(0.45, cheek_top - cheek_bot)
			b.box(Vector3(side_x, cheek_top - cheek_h * 0.5, sz), Vector3(0.26, cheek_h, step_depth + 0.06), stone_b.darkened(0.06))
			if s_i == step_count - 1:
				# Low stone entry bollard cap framing the top of the landing stairs
				b.box(Vector3(side_x, cheek_top + 0.14, sz - step_depth * 0.25), Vector3(0.36, 0.28, 0.36), stone_a.lightened(0.06))

	# 9. Right-tip Harbor Mooring Beacon (styled 3D model on crafted stone/timber pad + warm OmniLight3D)
	var beacon_pos := Vector3(1.18, deck_top - 0.02, 3.65)
	b.box(Vector3(1.18, deck_top + 0.02, 3.65), Vector3(0.76, 0.09, 0.76), stone_b if is_stone else IRON)
	var beacon_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/jetty_beacon.glb", 4.20, Color(0.54, 0.74, 0.88))
	if beacon_glb:
		beacon_glb.name = "JettyBeaconModel"
		beacon_glb.position = beacon_pos
		beacon_glb.rotation_degrees.y = 0.0
		jetty.add_child(beacon_glb)
	else:
		b.pole(Vector3(1.18, deck_top, 3.65), Vector3(1.18, 4.6, 3.65), 0.12, 0.08, IRON, 8)
		b.box(Vector3(1.18, 4.72, 3.65), Vector3(0.55, 0.16, 0.55), cap_col)

	b.finish(jetty, "JettyCraftJoinery", shared_mats["stone"])

	NightLightsScript.add_glow_fixture(
		jetty,
		Vector3(1.18, (3.49 + deck_top) if beacon_glb else 4.35, 3.65),
		0.18 if beacon_glb else 0.28,
		1.35,
		Color("d8d5c8"),
		Color("fff0b4") * 1.45,
		pal["lamp_halo"],
		1.05,
		anim_handles["night_fixtures"],
		"JettyBeacon",
		14.0,
		2.55
	)

	# 10. Walkable Collision (Layer 2 enabled!): flat pier deck + smooth sloped landing stair ramp
	var body := StaticBody3D.new()
	body.name = "JettyWalkCollider"
	body.set_collision_layer_value(2, true)
	var deck_col := CollisionShape3D.new()
	var deck_shape := BoxShape3D.new()
	deck_shape.size = Vector3(3.52, 0.30, 4.86)
	deck_col.shape = deck_shape
	deck_col.position = Vector3(0.0, deck_top - 0.15, 2.05)
	body.add_child(deck_col)

	var p_ramp0 := Vector3(0.0, deck_top, step_z_start)
	var p_ramp1 := Vector3(0.0, prev_top, step_z_end)
	var r_span := p_ramp1 - p_ramp0
	var r_fwd := r_span.normalized()
	var r_side := Vector3.RIGHT
	var r_up := r_side.cross(r_fwd).normalized()
	var r_basis := Basis(r_side, r_up, -r_fwd)
	var ramp_col := CollisionShape3D.new()
	var ramp_shape := BoxShape3D.new()
	ramp_shape.size = Vector3(3.26, 0.30, r_span.length() + 0.18)
	ramp_col.shape = ramp_shape
	ramp_col.transform = Transform3D(r_basis, p_ramp0.lerp(p_ramp1, 0.5) - r_up * 0.15)
	body.add_child(ramp_col)
	jetty.add_child(body)

	# Preserve exact compatible dock_info contract
	var center: Vector3 = spec["center"]
	var pier_world := center + dock_p + basis * Vector3(0.0, 0.1, 2.2)
	var moored_offset: Vector3 = spec["moored_offset"]
	var moored_world := center + dock_p + basis * moored_offset
	var disembark_world := center + dock_p + basis * Vector3(0.0, 0.25, 1.4)
	var outward_dir := (basis * Vector3(0.0, 0.0, 1.0)).normalized()
	var approach_dir := -outward_dir
	return {
		"id": spec["id"],
		"name": ArchipelagoCopy.ISLANDS[spec["key"]]["place"],
		"pier_pos": pier_world,
		"moored_pos": moored_world,
		"moored_yaw": yaw_rad + PI * 0.5,
		"disembark_pos": disembark_world,
		"outward": outward_dir,
		"approach_dir": approach_dir,
	}

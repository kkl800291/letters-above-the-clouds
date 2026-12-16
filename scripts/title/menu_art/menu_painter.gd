extends RefCounted

## Painterly 2D artwork renderer for the "风寄来的信" opening title screen.
## Draws directly over the live 3D SortingRoom without any opaque backdrop.

const SEA_INK := Color("1b3e5a")
const SEA_SOFT := Color("2d5673")
const CREAM_INK := Color("fff9e8")
const CREAM_MUTED := Color("e4dac6")
const GOLD_BRIGHT := Color("f8d984")
const GOLD_TRAIL := Color("e2b14e")
const RED_SEAL := Color("c14835")
const RED_WAVE := Color("ba4c37")
const PAPER_TOP := Color("fbf2dd")
const PAPER_BOT := Color("f3e5c7")
const PAPER_UNDER := Color("dcc192")
const PAPER_EDGE := Color("c8b08a")
const KEY_FILL := Color("eee0bc")
const KEY_TEXT := Color("6a4424")
const FLOOR_SHADOW := Color("21151058")

var _glow: GradientTexture2D

func _init() -> void:
	_glow = GradientTexture2D.new()
	_glow.gradient = Gradient.new()
	_glow.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 256
	_glow.height = 256

func viewport_scale(viewport_size: Vector2) -> float:
	return clampf(viewport_size.y / 810.0, 0.55, 2.2)

func masthead_scale(viewport_size: Vector2) -> float:
	var aspect := clampf(viewport_size.x / maxf(viewport_size.y, 1.0), 1.33, 16.0 / 9.0)
	var narrow := remap(aspect, 1.33, 16.0 / 9.0, 0.78, 1.0)
	return viewport_scale(viewport_size) * narrow

func modal_scale(viewport_size: Vector2) -> float:
	return clampf(minf(viewport_size.x / 1280.0, viewport_size.y / 810.0), 0.62, 1.65)

func wash(canvas: CanvasItem, center: Vector2, radius: Vector2, tint: Color) -> void:
	canvas.draw_texture_rect(_glow, Rect2(center - radius, radius * 2.0), false, tint)

func draw_text_centered(
	canvas: CanvasItem,
	font: Font,
	center: Vector2,
	text: String,
	px: int,
	tint: Color,
	shadow_tint: Color = Color(0, 0, 0, 0),
	outline_px: int = 0,
	outline_tint: Color = Color(0, 0, 0, 0)
) -> void:
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var at := Vector2(center.x - sz.x * 0.5, center.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5)
	at = at.round()
	if outline_px > 0 and outline_tint.a > 0.001:
		canvas.draw_string_outline(font, at + Vector2(0, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, outline_px, outline_tint)
	if shadow_tint.a > 0.001:
		canvas.draw_string(font, at + Vector2(0, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, shadow_tint)
	canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)

func draw_spark(canvas: CanvasItem, at: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var unit := Vector2.RIGHT.rotated(i * PI / 4.0)
		pts.append(at + unit * Vector2(0.76, 1.0) * r * (1.0 if i % 2 == 0 else 0.24))
	canvas.draw_colored_polygon(pts, color)

func draw_masthead(canvas: CanvasItem, viewport_size: Vector2, brush_font: Font, display_font: Font, time: float) -> void:
	var s := masthead_scale(viewport_size)
	var origin := Vector2(30.0 * s, 14.0 * s)
	canvas.draw_set_transform(origin, 0.0, Vector2.ONE * s)

	# 1. Swirling cloud loop + golden wind trail + flying sealed envelope above title
	var drift := sin(time * 1.7) * 1.8
	var cloud_origin := Vector2(56.0, 26.0 + drift * 0.35)
	_draw_cloud_swirl(canvas, cloud_origin)

	# Flowing golden breeze ribbon from cloud swirl to flying envelope
	var env_pos := Vector2(282.0, 20.0 + drift)
	var p0 := cloud_origin + Vector2(24.0, 4.0)
	var p1 := Vector2(134.0, 24.0 + drift * 0.25)
	var p2 := Vector2(204.0, 45.0 - drift * 0.2)
	var p3 := env_pos + Vector2(-20.0, 4.0)
	_draw_tapered_bezier(canvas, p0, p1, p2, p3, 2.2, 1.5, Color(GOLD_TRAIL, 0.85), Color(GOLD_BRIGHT, 0.28), 28)

	# Tilted flying cream envelope with crimson wax seal + 3 tiny speed ticks
	var env_tilt := -0.24 + sin(time * 1.35) * 0.035
	_draw_masthead_envelope(canvas, origin, s, env_pos, env_tilt)

	# Restore masthead transform after envelope
	canvas.draw_set_transform(origin, 0.0, Vector2.ONE * s)

	# 2. Deep sea-blue calligraphic "云上来信" (live Ma Shan Zheng SystemFont + vector brush wind-tail)
	_draw_calligraphy_tail(canvas)
	var glyphs := [
		["云", Vector2(76.0, 88.0), 82],
		["上", Vector2(148.0, 85.0), 76],
		["来", Vector2(220.0, 81.0), 78],
		["信", Vector2(292.0, 78.0), 76],
	]
	for g in glyphs:
		draw_text_centered(
			canvas,
			brush_font,
			g[1],
			g[0],
			g[2],
			SEA_INK,
			Color("faf4e640"),
			4,
			Color("faf4e652")
		)

	# 3. Subtitle: triple red waves + "C L O U D   M A I L" + circular red postmark + triple red waves
	var sub_y := 142.0
	_draw_postal_waves(canvas, Vector2(42.0, sub_y), 34.0, 3, Color(RED_WAVE, 0.82))
	_draw_spaced_latin(canvas, display_font, Vector2(166.0, sub_y), "CLOUD MAIL", 14, 4.2, SEA_INK)
	_draw_red_postmark(canvas, Vector2(264.0, sub_y), 12.0, Color(RED_SEAL, 0.84))
	_draw_postal_waves(canvas, Vector2(286.0, sub_y), 34.0, 3, Color(RED_WAVE, 0.82))

	canvas.draw_set_transform(Vector2.ZERO)

func _draw_calligraphy_tail(canvas: CanvasItem) -> void:
	# Tapered wind-swept brush flourish feeding gracefully into the left stroke of "云"
	var top_pts := PackedVector2Array()
	var bot_pts := PackedVector2Array()
	var p0 := Vector2(8.0, 84.0)
	var p1 := Vector2(22.0, 96.0)
	var p2 := Vector2(40.0, 95.0)
	var p3 := Vector2(58.0, 85.0)
	const STEPS := 20
	for i in STEPS + 1:
		var t := float(i) / float(STEPS)
		var pt := p0.bezier_interpolate(p1, p2, p3, t)
		var hw := (0.35 + 2.8 * pow(t, 1.35)) * (1.0 - 0.12 * t)
		top_pts.append(pt + Vector2(0.0, -hw * 0.85))
		bot_pts.append(pt + Vector2(0.0, hw * 0.72))
	var poly := PackedVector2Array()
	for pt in top_pts:
		poly.append(pt)
	for i in range(bot_pts.size() - 1, -1, -1):
		poly.append(bot_pts[i])
	canvas.draw_colored_polygon(poly, Color(SEA_INK, 0.94))

func _draw_cloud_swirl(canvas: CanvasItem, center: Vector2) -> void:
	# Soft cream cloud fill behind ink swirl
	canvas.draw_circle(center + Vector2(-8.0, 3.0), 8.2, Color(1.0, 0.98, 0.93, 0.72), true, -1, true)
	canvas.draw_circle(center + Vector2(1.0, -2.0), 10.2, Color(1.0, 0.98, 0.93, 0.78), true, -1, true)
	canvas.draw_circle(center + Vector2(11.0, 3.0), 7.8, Color(1.0, 0.98, 0.93, 0.72), true, -1, true)

	# Clean sea-blue hand-drawn cloud contour
	var outer := PackedVector2Array()
	var segs := [
		[Vector2(-19, 9), Vector2(-23, 0), Vector2(-14, -7), Vector2(-7, -5)],
		[Vector2(-7, -5), Vector2(-4, -15), Vector2(11, -15), Vector2(14, -4)],
		[Vector2(14, -4), Vector2(23, -4), Vector2(26, 6), Vector2(17, 10)],
		[Vector2(17, 10), Vector2(6, 12), Vector2(-8, 12), Vector2(-19, 9)],
	]
	for seg in segs:
		for i in 10:
			var t := float(i) / 10.0
			outer.append(center + seg[0].bezier_interpolate(seg[1], seg[2], seg[3], t))
	outer.append(center + Vector2(-19, 9))
	canvas.draw_polyline(outer, SEA_INK, 1.85, true)

	# Inner decorative cloud curl spiral
	var spiral := PackedVector2Array()
	for i in 18:
		var t := float(i) / 17.0
		var ang := -0.4 + t * 5.2
		var rad := lerpf(6.5, 1.4, t)
		spiral.append(center + Vector2(1.0, 2.0) + Vector2(cos(ang), sin(ang) * 0.78) * rad)
	canvas.draw_polyline(spiral, Color(SEA_INK, 0.85), 1.45, true)

func _draw_masthead_envelope(canvas: CanvasItem, origin: Vector2, s: float, local_pos: Vector2, rot: float) -> void:
	canvas.draw_set_transform(origin + local_pos * s, rot, Vector2.ONE * s)
	var rect := Rect2(-18.0, -11.5, 36.0, 23.0)
	canvas.draw_rect(rect, Color("fbf4e2"), true)
	canvas.draw_rect(rect, Color("483731"), false, 1.55, true)
	# Lower fold diagonals (subtle)
	canvas.draw_line(Vector2(-17.0, 10.5), Vector2(-4.0, 1.5), Color("48373155"), 1.0, true)
	canvas.draw_line(Vector2(17.0, 10.5), Vector2(4.0, 1.5), Color("48373155"), 1.0, true)
	# Top V-flap
	canvas.draw_polyline(PackedVector2Array([Vector2(-17.2, -10.8), Vector2(0.0, 2.5), Vector2(17.2, -10.8)]), Color("483731"), 1.45, true)
	# Crimson wax seal dot
	canvas.draw_circle(Vector2(0.0, 2.4), 3.1, RED_SEAL, true, -1, true)
	canvas.draw_circle(Vector2(-0.7, 1.7), 0.9, Color("f7b59e"), true, -1, true)
	# Three tiny cheerful motion ticks to upper-right
	canvas.draw_line(Vector2(22.0, -8.5), Vector2(27.5, -13.0), Color(RED_SEAL, 0.85), 1.45, true)
	canvas.draw_line(Vector2(24.0, -1.5), Vector2(30.5, -2.5), Color(GOLD_TRAIL, 0.9), 1.45, true)
	canvas.draw_line(Vector2(22.5, 5.2), Vector2(28.0, 7.5), Color(RED_SEAL, 0.78), 1.35, true)

func _draw_postal_waves(canvas: CanvasItem, start: Vector2, width: float, count: int, color: Color) -> void:
	for row in count:
		var y_off := (float(row) - float(count - 1) * 0.5) * 4.2
		var pts := PackedVector2Array()
		for i in 17:
			var t := float(i) / 16.0
			var x := start.x + t * width
			var y := start.y + y_off + sin(t * TAU * 1.5) * 1.45
			pts.append(Vector2(x, y))
		canvas.draw_polyline(pts, color, 1.2, true)

func _draw_red_postmark(canvas: CanvasItem, center: Vector2, r: float, color: Color) -> void:
	canvas.draw_arc(center, r, 0.0, TAU, 36, color, 1.35, true)
	canvas.draw_arc(center, r - 3.0, 0.0, TAU, 32, Color(color, color.a * 0.72), 0.9, true)
	# Inner mini cancellation waves
	for row in [-1, 0, 1]:
		var pts := PackedVector2Array()
		for i in 9:
			var t := float(i) / 8.0
			var x := center.x - 5.2 + t * 10.4
			var y := center.y + float(row) * 2.7 + sin(t * TAU) * 0.75
			pts.append(Vector2(x, y))
		canvas.draw_polyline(pts, Color(color, color.a * 0.82), 0.95, true)

func _draw_spaced_latin(canvas: CanvasItem, font: Font, center: Vector2, text: String, px: int, tracking: float, tint: Color) -> void:
	var total := 0.0
	var widths: Array[float] = []
	for i in text.length():
		var w := font.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		widths.append(w)
		total += w + (tracking if i < text.length() - 1 else 0.0)
	var cursor := center.x - total * 0.5
	var baseline := roundf(center.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5)
	for i in text.length():
		canvas.draw_string(font, Vector2(roundf(cursor), baseline), text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
		cursor += widths[i] + tracking

func draw_departure_prompt(
	canvas: CanvasItem,
	center: Vector2,
	vh: float,
	label: String,
	brush_font: Font,
	body_font: Font,
	time: float,
	is_selected: bool,
	is_keyboard: bool
) -> void:
	var pulse := 0.5 + 0.5 * sin(time * 2.0)
	var bob := sin(time * 2.15) * 1.8 * vh

	# Soft warm ground shadow wash behind prompt so cream ink reads effortlessly on wood/rug
	wash(canvas, center + Vector2(4.0, 4.0) * vh, Vector2(154.0, 42.0) * vh, Color("1f151060"))
	if is_selected:
		wash(canvas, center + Vector2(2.0, 2.0) * vh, Vector2(118.0, 32.0) * vh, Color(1.0, 0.82, 0.45, 0.08 + 0.07 * pulse))

	# Single graceful golden guiding arc sweeping from under winged letter up-right toward postman
	var p0 := center + Vector2(-84.0, 14.0) * vh
	var p1 := center + Vector2(-14.0, 34.0) * vh
	var p2 := center + Vector2(96.0, 22.0) * vh
	var p3 := center + Vector2(92.0, -48.0) * vh
	var arc_alpha := (0.86 if is_selected else 0.56) * (0.88 + 0.12 * pulse)
	_draw_guiding_arc(canvas, p0, p1, p2, p3, vh, arc_alpha)

	# Two restrained golden star glints along the guiding trajectory (bottom-left bend & upper tip)
	var gl_low := p0.bezier_interpolate(p1, p2, p3, 0.24)
	var gl_high := p0.bezier_interpolate(p1, p2, p3, 0.96)
	draw_spark(canvas, gl_low, (4.8 + 0.9 * pulse) * vh, Color(CREAM_INK, 0.88 * arc_alpha))
	draw_spark(canvas, gl_high, (3.6 + 0.6 * pulse) * vh, Color(GOLD_BRIGHT, 0.72 * arc_alpha))

	# Measure dynamic label (from postal_copy.gd UI["start"]) and center [winged letter + text] cleanly
	var px := int(round(36.0 * vh))
	var text_w := brush_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var env_block_w := 54.0 * vh
	var gap := 12.0 * vh
	var total_w := env_block_w + gap + text_w
	var env_center := Vector2(center.x - total_w * 0.5 + env_block_w * 0.5, center.y - 1.0 * vh + bob)
	var text_center := Vector2(center.x - total_w * 0.5 + env_block_w + gap + text_w * 0.5, center.y)

	# Winged flying envelope (scaled ~1/3 smaller than concept)
	var wing_tint := CREAM_INK if is_selected else CREAM_MUTED
	_draw_winged_envelope(canvas, env_center, vh, time, wing_tint)

	# Calligraphic "启程" (or Copy.UI.start)
	var text_tint := CREAM_INK if is_selected else CREAM_MUTED
	draw_text_centered(
		canvas,
		brush_font,
		text_center,
		label,
		px,
		text_tint,
		Color("24171288"),
		int(maxf(2.0, round(3.0 * vh))),
		Color("24171238")
	)

	# Subtle keyboard focus cue only when navigating via keyboard
	if is_keyboard and is_selected:
		var k_px := int(maxf(11.0, round(12.0 * vh)))
		draw_text_centered(canvas, body_font, center + Vector2(0.0, 31.0 * vh), "Enter / Space", k_px, Color(GOLD_BRIGHT, 0.85), Color("1f151080"))

func _draw_guiding_arc(canvas: CanvasItem, p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, vh: float, alpha: float) -> void:
	const STEPS := 32
	var pts := PackedVector2Array()
	for i in STEPS + 1:
		pts.append(p0.bezier_interpolate(p1, p2, p3, float(i) / float(STEPS)))
	for i in STEPS:
		var t := (float(i) + 0.5) / float(STEPS)
		# Taper softly at both endpoints, peaking cleanly beneath "启程"
		var env := sin(t * PI)
		var peak := pow(env, 0.72)
		var glow_w := (1.4 + 4.8 * peak) * vh
		var core_w := (0.7 + 1.8 * peak) * vh
		var seg_a := alpha * env
		canvas.draw_line(pts[i], pts[i + 1], Color(GOLD_TRAIL, seg_a * 0.28), glow_w, true)
		canvas.draw_line(pts[i], pts[i + 1], Color(GOLD_BRIGHT, seg_a * 0.92), core_w, true)

func _draw_tapered_bezier(
	canvas: CanvasItem,
	p0: Vector2,
	p1: Vector2,
	p2: Vector2,
	p3: Vector2,
	w_start: float,
	w_end: float,
	core_col: Color,
	glow_col: Color,
	steps: int
) -> void:
	var prev := p0
	for i in range(1, steps + 1):
		var t := float(i) / float(steps)
		var cur := p0.bezier_interpolate(p1, p2, p3, t)
		var w := lerpf(w_start, w_end, t)
		canvas.draw_line(prev, cur, glow_col, w * 2.2, true)
		canvas.draw_line(prev, cur, core_col, w, true)
		prev = cur

func _draw_winged_envelope(canvas: CanvasItem, at: Vector2, vh: float, time: float, tint: Color) -> void:
	var flap := sin(time * 2.4) * 0.065
	# Draw left & right delicate double-feathered wings
	for side in [-1.0, 1.0]:
		canvas.draw_set_transform(at + Vector2(side * 12.5 * vh, -1.0 * vh), side * (-0.08 + flap), Vector2(side * vh, vh))
		# Upper primary feather wing arc
		var top_wing := PackedVector2Array([
			Vector2(0.0, -3.5),
			Vector2(7.0, -7.8),
			Vector2(14.5, -10.2),
			Vector2(11.8, -3.6),
			Vector2(15.2, -1.5),
			Vector2(9.2, 2.2),
			Vector2(11.6, 4.8),
			Vector2(5.2, 5.4),
			Vector2(0.0, 3.6),
		])
		canvas.draw_colored_polygon(top_wing, Color("2a1d1745"))
		canvas.draw_polyline(top_wing, tint, 1.45, true)
		# Inner feather vein lines
		canvas.draw_line(Vector2(2.0, -1.5), Vector2(10.5, -5.0), Color(tint, 0.72), 1.0, true)
		canvas.draw_line(Vector2(2.2, 1.2), Vector2(9.4, 0.6), Color(tint, 0.68), 1.0, true)

	# Envelope body centered between wings (gently tilted)
	canvas.draw_set_transform(at, -0.09, Vector2.ONE * vh)
	var body_rect := Rect2(-12.5, -8.2, 25.0, 16.4)
	canvas.draw_rect(body_rect, Color("2e1e1868"), true)
	canvas.draw_rect(body_rect, tint, false, 1.55, true)
	canvas.draw_line(Vector2(-11.8, 7.6), Vector2(-3.0, 1.2), Color(tint, 0.45), 1.0, true)
	canvas.draw_line(Vector2(11.8, 7.6), Vector2(3.0, 1.2), Color(tint, 0.45), 1.0, true)
	canvas.draw_polyline(PackedVector2Array([Vector2(-12.0, -7.7), Vector2(0.0, 1.6), Vector2(12.0, -7.7)]), tint, 1.45, true)
	# Crimson wax seal
	canvas.draw_circle(Vector2(0.0, 1.8), 2.5, RED_SEAL, true, -1, true)
	canvas.draw_circle(Vector2(-0.5, 1.2), 0.7, Color("f9bea8"), true, -1, true)
	canvas.draw_set_transform(Vector2.ZERO)

func draw_corner_icon(
	canvas: CanvasItem,
	at: Vector2,
	vh: float,
	kind: int,
	is_selected: bool,
	tooltip: String,
	body_font: Font
) -> void:
	var tint := GOLD_BRIGHT if is_selected else CREAM_INK
	wash(canvas, at, Vector2(34.0, 32.0) * vh, FLOOR_SHADOW)
	if is_selected:
		wash(canvas, at, Vector2(28.0, 28.0) * vh, Color("f6c86842"))
		var tip_px := int(maxf(13.0, round(15.5 * vh)))
		draw_text_centered(canvas, body_font, at + Vector2(0.0, -34.0 * vh), tooltip, tip_px, CREAM_INK, Color("21151090"), 3, Color("21151038"))
		draw_spark(canvas, at + Vector2(0.0, 22.0 * vh), 3.4 * vh, GOLD_BRIGHT)

	canvas.draw_set_transform(at, 0.0, Vector2.ONE * vh)
	if kind == 1:
		# Spiral field notebook (matching title-concept.png bottom-right)
		var nb := Rect2(-10.0, -12.5, 21.0, 25.0)
		canvas.draw_rect(nb, Color("261b1548"), true)
		# Rounded corners approximated crisply via polyline
		var outline := PackedVector2Array([
			Vector2(-8.0, -12.5), Vector2(9.0, -12.5), Vector2(11.0, -10.5),
			Vector2(11.0, 10.5), Vector2(9.0, 12.5), Vector2(-8.0, 12.5),
			Vector2(-10.0, 10.5), Vector2(-10.0, -10.5), Vector2(-8.0, -12.5),
		])
		canvas.draw_polyline(outline, tint, 1.7, true)
		# Three spiral binder rings on the left spine
		for ry in [-6.5, 0.0, 6.5]:
			canvas.draw_line(Vector2(-13.0, ry), Vector2(-7.2, ry), tint, 1.7, true)
		# Interior note lines
		canvas.draw_line(Vector2(-3.5, -5.0), Vector2(6.5, -5.0), Color(tint, 0.86), 1.4, true)
		canvas.draw_line(Vector2(-3.5, 0.5), Vector2(6.5, 0.5), Color(tint, 0.86), 1.4, true)
		canvas.draw_line(Vector2(-3.5, 6.0), Vector2(3.5, 6.0), Color(tint, 0.72), 1.4, true)
	else:
		# Minimalist slightly-ajar doorway (matching title-concept.png bottom-right)
		# Outer frame
		canvas.draw_polyline(PackedVector2Array([
			Vector2(-10.5, 12.5), Vector2(-10.5, -12.5), Vector2(9.5, -12.5), Vector2(9.5, 12.5),
		]), tint, 1.7, true)
		canvas.draw_line(Vector2(-12.5, 12.5), Vector2(11.5, 12.5), Color(tint, 0.85), 1.5, true)
		# Ajar door leaf opening inward
		var leaf := PackedVector2Array([
			Vector2(-10.2, -12.0), Vector2(2.6, -9.2), Vector2(2.6, 15.0), Vector2(-10.2, 12.2), Vector2(-10.2, -12.0),
		])
		canvas.draw_colored_polygon(leaf, Color("261b1558"))
		canvas.draw_polyline(leaf, tint, 1.7, true)
		# Tiny doorknob dot
		canvas.draw_circle(Vector2(-0.6, 2.2), 1.45, tint, true, -1, true)
	canvas.draw_set_transform(Vector2.ZERO)

func draw_stationery_modal(
	canvas: CanvasItem,
	viewport_size: Vector2,
	card_rect: Rect2,
	s: float,
	title_text: String,
	display_font: Font
) -> void:
	# Soft translucent veil preserving warm room ambiance behind
	canvas.draw_rect(Rect2(Vector2.ZERO, viewport_size), Color("161d2872"), true)

	var center := card_rect.get_center()
	var half := card_rect.size * 0.5

	# Soft ambient shadow beneath stationery stack
	canvas.draw_rect(Rect2(card_rect.position + Vector2(6.0, 10.0) * s, card_rect.size), Color("11151d48"), true)

	# Slightly rotated back envelope sheet (echoing letter.png)
	canvas.draw_set_transform(center, -0.022, Vector2.ONE)
	canvas.draw_rect(Rect2(-half, card_rect.size), PAPER_UNDER, true)
	canvas.draw_rect(Rect2(-half, card_rect.size), Color("b89d7490"), false, 1.0 * s, true)
	canvas.draw_set_transform(Vector2.ZERO)

	# Main cream letter paper
	canvas.draw_rect(card_rect, PAPER_TOP, true)
	# Subtle bottom warmth tint band
	canvas.draw_rect(Rect2(card_rect.position + Vector2(0.0, card_rect.size.y * 0.52), Vector2(card_rect.size.x, card_rect.size.y * 0.48)), Color(PAPER_BOT, 0.55), true)
	# Delicate paper fold crease down the center
	canvas.draw_line(
		Vector2(center.x, card_rect.position.y + 8.0 * s),
		Vector2(center.x, card_rect.end.y - 8.0 * s),
		Color("cdb68f48"),
		1.2 * s,
		true
	)
	# Crisp stationery border + inner hairline
	canvas.draw_rect(card_rect, PAPER_EDGE, false, 1.3 * s, true)
	canvas.draw_rect(card_rect.grow(-7.0 * s), Color("34668028"), false, 1.0 * s, true)

	# Restrained terracotta postal wave ornament in top-right corner of the letter card
	canvas.draw_set_transform(Vector2(card_rect.end.x - 42.0 * s, card_rect.position.y + 34.0 * s), -0.08, Vector2.ONE * s)
	_draw_red_postmark(canvas, Vector2.ZERO, 14.0, Color(RED_SEAL, 0.42))
	_draw_postal_waves(canvas, Vector2(-56.0, 0.0), 36.0, 3, Color(RED_WAVE, 0.36))
	canvas.draw_set_transform(Vector2.ZERO)

	# Modal Title in deep sea-blue ink with delicate golden rule
	var title_y := card_rect.position.y + 44.0 * s
	var title_px := int(maxf(20.0, round(28.0 * s)))
	draw_text_centered(canvas, display_font, Vector2(center.x, title_y), title_text, title_px, SEA_INK)

	var rule_y := title_y + 24.0 * s
	var rule_hw := minf(card_rect.size.x * 0.34, 156.0 * s)
	canvas.draw_line(Vector2(center.x - rule_hw, rule_y), Vector2(center.x + rule_hw, rule_y), Color(GOLD_TRAIL, 0.72), 1.2 * s, true)
	draw_spark(canvas, Vector2(center.x - rule_hw, rule_y), 3.2 * s, GOLD_TRAIL)
	draw_spark(canvas, Vector2(center.x + rule_hw, rule_y), 3.2 * s, GOLD_TRAIL)

func draw_guide_rows(
	canvas: CanvasItem,
	card_rect: Rect2,
	s: float,
	guide: Array,
	body_font: Font
) -> void:
	var start_y := card_rect.position.y + 104.0 * s
	var row_h := 38.0 * s
	var left_x := card_rect.position.x + 48.0 * s
	var right_x := card_rect.end.x - 48.0 * s
	var px_key := int(maxf(13.0, round(17.5 * s)))
	var px_desc := int(maxf(14.0, round(18.5 * s)))

	for i in guide.size():
		var cy := start_y + float(i) * row_h
		var row_rect := Rect2(left_x - 10.0 * s, cy - row_h * 0.44, (right_x - left_x) + 20.0 * s, row_h * 0.88)
		if i % 2 == 0:
			canvas.draw_rect(row_rect, Color("e6d4ad42"), true)

		var key_str: String = str(guide[i][0])
		var desc_str: String = str(guide[i][1])

		# Soft keycap pill behind the key binding
		var key_sz := body_font.get_string_size(key_str, HORIZONTAL_ALIGNMENT_LEFT, -1, px_key)
		var pill_w := key_sz.x + 22.0 * s
		var pill_h := 26.0 * s
		var pill_rect := Rect2(left_x, cy - pill_h * 0.5, pill_w, pill_h)
		canvas.draw_rect(pill_rect, KEY_FILL, true)
		canvas.draw_rect(pill_rect, Color("c2a67890"), false, 1.0 * s, true)

		var key_pos := Vector2(left_x + 11.0 * s, cy + (body_font.get_ascent(px_key) - body_font.get_descent(px_key)) * 0.5).round()
		canvas.draw_string(body_font, key_pos, key_str, HORIZONTAL_ALIGNMENT_LEFT, -1, px_key, KEY_TEXT)

		# Right-aligned crisp sea-blue action description
		var desc_sz := body_font.get_string_size(desc_str, HORIZONTAL_ALIGNMENT_LEFT, -1, px_desc)
		var desc_pos := Vector2(right_x - desc_sz.x, cy + (body_font.get_ascent(px_desc) - body_font.get_descent(px_desc)) * 0.5).round()
		canvas.draw_string(body_font, desc_pos, desc_str, HORIZONTAL_ALIGNMENT_LEFT, -1, px_desc, SEA_INK)

func draw_stationery_action(
	canvas: CanvasItem,
	rect: Rect2,
	s: float,
	label: String,
	display_font: Font,
	body_font: Font,
	is_selected: bool,
	is_danger: bool = false,
	key_prefix: String = ""
) -> void:
	var center := rect.get_center()
	var px := int(maxf(16.0, round(22.0 * s)))
	var ink := Color(SEA_SOFT, 0.60)
	var accent := GOLD_TRAIL
	if is_selected:
		ink = RED_SEAL if is_danger else SEA_INK
		accent = Color(RED_SEAL, 0.78) if is_danger else GOLD_TRAIL

	var label_w := display_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var total_w := label_w

	if key_prefix.is_empty():
		draw_text_centered(canvas, display_font, center, label, px, ink)
	else:
		var k_px := int(maxf(12.0, round(15.0 * s)))
		var k_w := body_font.get_string_size(key_prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, k_px).x
		var gap := 10.0 * s
		total_w = k_w + gap + label_w
		var left_x := center.x - total_w * 0.5
		var k_base := roundf(center.y + (body_font.get_ascent(k_px) - body_font.get_descent(k_px)) * 0.5)
		var l_base := roundf(center.y + (display_font.get_ascent(px) - display_font.get_descent(px)) * 0.5)
		var k_col := Color(KEY_TEXT, 0.78 if is_selected else 0.52)
		canvas.draw_string(body_font, Vector2(roundf(left_x), k_base), key_prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, k_px, k_col)
		canvas.draw_string(display_font, Vector2(roundf(left_x + k_w + gap), l_base), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)

	if is_selected:
		# Light golden/terracotta editorial underline + subtle flanking short rules & focus mark
		var half_w := total_w * 0.5
		var dash_gap := 11.0 * s
		var dash_len := 10.0 * s
		canvas.draw_line(
			Vector2(center.x - half_w - dash_gap - dash_len, center.y),
			Vector2(center.x - half_w - dash_gap, center.y),
			Color(accent, 0.78),
			1.2 * s,
			true
		)
		canvas.draw_line(
			Vector2(center.x + half_w + dash_gap, center.y),
			Vector2(center.x + half_w + dash_gap + dash_len, center.y),
			Color(accent, 0.78),
			1.2 * s,
			true
		)
		var line_y := center.y + 16.5 * s
		var line_hw := half_w + 6.0 * s
		canvas.draw_line(
			Vector2(center.x - line_hw, line_y),
			Vector2(center.x + line_hw, line_y),
			Color(accent, 0.85),
			1.35 * s,
			true
		)
		draw_spark(canvas, Vector2(center.x, line_y + 1.0 * s), 3.4 * s, accent)

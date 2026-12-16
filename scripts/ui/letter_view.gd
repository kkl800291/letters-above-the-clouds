extends Control
## A fixed paper coordinate space keeps the type, postmark and illustration
## together when canvas_items expands the viewport vertically.
signal dismissed
const PAPER := Vector2(800, 606)
const RUST := Color("ac503ac7")
const HUSK := Color("b68432")
var style: RefCounted
var stamp: Texture2D
var letter_title := ""
var letter_body := ""
var signature := ""
var story_id := ""
var close_text := ""
var _place := ""
var _season := ""
var _script_font := SystemFont.new()
var _paragraphs: Array[TextParagraph] = []
var _texture: ImageTexture
var _shadow := StyleBoxFlat.new()
var _fade: Tween
var _press := false
var _origin := Vector2.ZERO
var _sign_width := 0.0
var _title_px := 35
var body_px := 23
var body_bottom := 0.0
var body_limit := 0.0
var paper_rect := Rect2()
var close_rect := Rect2()

func _init(theme_data: RefCounted) -> void:
	style = theme_data
	_script_font.font_names = PackedStringArray(["LXGW WenKai", "Ma Shan Zheng", "Kaiti SC", "STKaiti", "KaiTi"])
	_script_font.fallbacks = [style.serif]
	mouse_filter = Control.MOUSE_FILTER_STOP
	_shadow.bg_color = Color("e4cea1")
	_shadow.shadow_color = Color("0a1e3780")
	_shadow.shadow_size = 32
	_shadow.shadow_offset = Vector2(0, 13)
	resized.connect(_layout)
	hide()

func _paper_grain() -> ImageTexture:
	var image := Image.create(160, 160, false, Image.FORMAT_L8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4201
	for y in 160:
		for x in 160:
			var value := rng.randf_range(0.52, 1.0)
			image.set_pixel(x, y, Color(value, value, value))
	return ImageTexture.create_from_image(image)

func present(spot: InteractableSpot, place: String, season: String, art: Texture2D, close: String) -> void:
	present_custom(spot.letter_title, spot.letter_body, spot.letter_signature, spot.story_id, place, season, art, close)

func present_custom(
	title: String,
	body: String,
	sig: String,
	sid: String,
	place: String,
	season: String,
	art: Texture2D,
	close: String
) -> void:
	letter_title = title
	letter_body = body
	signature = sig
	story_id = sid
	_place = place
	_season = season
	stamp = art
	close_text = close
	if not _texture:
		_texture = _paper_grain()
	_typeset()
	_layout()
	_press = false
	show()
	modulate.a = 0
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.set_trans(Tween.TRANS_SINE)
	_fade.tween_property(self, "modulate:a", 1.0, 0.18)

func cancel_press() -> void:
	_press = false

func dismiss() -> void:
	if _fade:
		_fade.kill()
	_press = false
	hide()

func _layout() -> void:
	var width := minf(minf(size.x * 0.62, size.y * 0.98), 970.0)
	var center := Vector2(minf(size.x * 0.656, size.x - width * 0.56), size.y * 0.48)
	var sheet := PAPER * (width / PAPER.x)
	paper_rect = Rect2((center - sheet * 0.5).round(), sheet)
	close_rect = Rect2(Vector2(center.x - 138, paper_rect.end.y + 15), Vector2(276, 64))
	queue_redraw()

func _typeset() -> void:
	_title_px = 36
	while _title_px > 22 and style.headline.get_string_size(letter_title, HORIZONTAL_ALIGNMENT_LEFT, -1, _title_px).x > 415:
		_title_px -= 1
	_sign_width = _script_font.get_string_size(signature, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	body_limit = 508.0 if not signature.is_empty() else 541.0
	for px in range(24, 13, -1):
		body_px = px
		_paragraphs.clear()
		body_bottom = 175.0
		for paragraph in letter_body.split("\n\n", false):
			var block := TextParagraph.new()
			block.width = 640
			block.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
			block.add_string(paragraph, style.serif, px, "zh")
			_paragraphs.append(block)
			body_bottom += block.get_line_count() * px * 1.72 + px * 0.70
		body_bottom -= px * 0.70
		if body_bottom <= body_limit:
			break

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_origin = event.position
			_press = not event.double_click
		else:
			var click := _press and _origin.distance_to(event.position) < 9.0
			_press = false
			if click:
				dismissed.emit()
	elif event is InputEventMouseMotion:
		if event.position.distance_to(_origin) >= 9:
			_press = false
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if close_rect.has_point(event.position) else CURSOR_ARROW

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("10263f89"))
	var s := paper_rect.size.x / PAPER.x
	var origin := paper_rect.position
	draw_set_transform(origin + Vector2(17, -14) * s, 0.042, Vector2.ONE * s)
	draw_style_box(_shadow, Rect2(Vector2.ZERO, PAPER - Vector2(13, 8)))
	draw_set_transform(origin, -0.009, Vector2.ONE * s)
	draw_rect(Rect2(Vector2.ZERO, PAPER), Color("fff8e6"))
	draw_texture_rect(_texture, Rect2(Vector2.ZERO, PAPER), true, Color(1, 0.94, 0.84, 0.105))
	for i in range(1, 24):
		var tint := Color(0.53, 0.33, 0.09, 0.047 * (1.0 - float(i)/24))
		draw_line(Vector2(400-i, 0), Vector2(400-i, 606), tint)
		draw_line(Vector2(0, 303-i), Vector2(800, 300-i), tint)
	draw_line(Vector2(0, 303), Vector2(800, 300), Color("ffffffcc"), 1.6, true)
	draw_line(Vector2(400, 0), Vector2(400, 606), Color("ffffffbf"), 1.5, true)
	draw_string(style.headline, Vector2(80, 110), letter_title, HORIZONTAL_ALIGNMENT_LEFT, -1, _title_px, style.INK)
	draw_line(Vector2(83, 140), Vector2(168, 140), Color("bd9654b5"), 1.3, true)
	draw_circle(Vector2(83, 140), 2.4, HUSK, true, -1, true)
	var y := 175.0
	for block in _paragraphs:
		for line in block.get_line_count():
			block.draw_line(get_canvas_item(), Vector2(80, y), line, style.INK)
			y += body_px * 1.72
		y += body_px * 0.70
	if not signature.is_empty():
		draw_string(_script_font, Vector2(714 - _sign_width, 544), signature, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, style.INK)
		draw_line(Vector2(640 - _sign_width, 534), Vector2(698 - _sign_width, 534), style.INK, 1.25, true)
		if story_id == "bench":
			for i in 3:
				_grain(Vector2(593 - _sign_width + 13*i, 533 + sin(i*2.6)*8), -0.62 + 0.7*i, 0.76)
	if story_id == "bench":
		_wheat(Vector2(-34, 650), Vector2(149, 523), 1.02)
		_wheat(Vector2(-26, 650), Vector2(147, 564), 0.82)
	draw_set_transform(origin + Vector2(649, 28) * s, 0.071, Vector2.ONE * s)
	if stamp:
		draw_texture_rect(stamp, Rect2(0, 0, 106, 129), false)
	draw_set_transform(origin + Vector2(649, 100) * s, -0.19, Vector2.ONE * s)
	_postmark()
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(style.shade, close_rect.grow(14), false, Color(1,1,1,0.5))
	var baseline := Vector2(close_rect.position.x, close_rect.get_center().y + 7)
	draw_string(style.serif, baseline, "E   /   Esc    " + close_text, HORIZONTAL_ALIGNMENT_CENTER, close_rect.size.x, 20, style.IVORY)

func _postmark() -> void:
	for i in 3:
		var wave := PackedVector2Array()
		for j in 75:
			wave.append(Vector2(-201 + j*2, i*12 - 12 + sin(j*0.17)*4))
		draw_polyline(wave, RUST, 1.6, true)
	draw_arc(Vector2.ZERO, 52, 0, TAU, 90, RUST, 2.1, true)
	draw_arc(Vector2.ZERO, 48, 0.11, TAU, 90, RUST, 0.9, true)
	for i in [-1, 1]:
		draw_line(Vector2(-46, i*15), Vector2(46, i*15), RUST, 1.5, true)
	draw_string(style.headline, Vector2(-45, 6), _place, HORIZONTAL_ALIGNMENT_CENTER, 90, 14, RUST)
	draw_string(style.serif, Vector2(-34,-22), _season, HORIZONTAL_ALIGNMENT_CENTER, 68, 13, RUST)
	for i in 3:
		draw_circle(Vector2((i-1)*11, 29), 1.7 if i == 1 else 1.05, RUST, true, -1, true)

func _grain(at: Vector2, angle: float, weight: float) -> void:
	var v := Vector2.UP.rotated(angle) * weight
	var side := v.orthogonal()
	var points := PackedVector2Array()
	for i in 14:
		var t := i * TAU / 14.0
		points.append(at + v * (8 * (1.0 + cos(t))) + side * (sin(t) * 4.1))
	draw_colored_polygon(points, Color("ddb051"))
	draw_line(at, at + v * 15, HUSK, 1, true)
	draw_line(at + side * 1.7 + v*3, at + v*13, Color("ffe5a3"), 1.1, true)

func _wheat(base: Vector2, tip: Vector2, weight: float) -> void:
	var axis := base.direction_to(tip)
	var side := axis.orthogonal()
	draw_line(base, tip, HUSK, 1.9, true)
	draw_colored_polygon(PackedVector2Array([base + axis*33, base + axis*77 + side*12, base + axis*121 + side*10, base + axis*72 + side*6]), Color("d7a744"))
	for i in 9:
		for sign_x in [-1, 1]:
			var p: Vector2 = tip - axis * (10 + i*8 + sign_x*2) * weight
			var a: float = axis.angle() + PI * 0.5 + sign_x*0.45
			draw_line(p, p + Vector2.UP.rotated(a) * (33 + (8-i)*1.4) * weight, Color("bf8c39bb"), 0.95, true)
			_grain(p, a, weight)

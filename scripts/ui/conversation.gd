extends Control
## A feathered lower-third, with the world and both faces left unobscured.
signal dismissed
var style: RefCounted
var resident_id := ""
var speaker_name := ""
var line := ""
var close_text := ""
var _speech := TextParagraph.new()
var _fade: Tween
var _pressed := false
var _start := Vector2.ZERO

func _init(theme_data: RefCounted) -> void:
	style = theme_data
	mouse_filter = MOUSE_FILTER_STOP
	resized.connect(_relayout)
	hide()

func _relayout() -> void:
	if line.is_empty():
		return
	var target_width := minf(760.0, maxf(320.0, size.x - 160.0))
	_speech.clear()
	_speech.width = target_width
	_speech.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speech.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	_speech.add_string(line, style.serif, 26, "zh")
	queue_redraw()

func present(id: String, copy: Dictionary) -> void:
	resident_id = id
	speaker_name = copy.name
	line = copy.line
	close_text = str(copy.get("close", ""))
	_relayout()
	_pressed = false
	modulate.a = 0.0
	show()
	queue_redraw()
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE)

func dismiss() -> void:
	if _fade:
		_fade.kill()
	_pressed = false
	hide()

func cancel_press() -> void:
	_pressed = false

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_start = event.position
			_pressed = not event.double_click
		else:
			var click := _pressed and _start.distance_to(event.position) < 9
			_pressed = false
			if click:
				dismissed.emit()
	elif event is InputEventMouseMotion and _start.distance_to(event.position) >= 9:
		_pressed = false

func _draw() -> void:
	var x := size.x * 0.5
	var top := size.y - 73.0 - _speech.get_size().y
	var area := Rect2(x - 805, top - 152, 1610, 340 + _speech.get_size().y)
	draw_texture_rect(style.shade, area, false)
	draw_texture_rect(style.shade, area, false, Color(1, 1, 1, 0.55))
	var width: float = style.headline.get_string_size(speaker_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	for side in [-1, 1]:
		var at := Vector2(x + side * (width * 0.5 + 20), top - 26)
		draw_circle(at, 2.3, style.GOLD, true, -1, true)
		draw_line(at + Vector2(side * 8, 0), at + Vector2(side * 65, 0), Color(style.GOLD, 0.68), 1.0, true)
	draw_string(style.headline, Vector2(x - 250, top - 18), speaker_name, HORIZONTAL_ALIGNMENT_CENTER, 500, 24, style.GOLD)
	var speech_left := x - _speech.width * 0.5
	_speech.draw(get_canvas_item(), Vector2(speech_left, top + 2), Color("102237cc"))
	_speech.draw(get_canvas_item(), Vector2(speech_left, top), style.IVORY)
	var hint := "E   /   Esc" if close_text.is_empty() else "E   /   Esc    " + close_text
	draw_string(style.serif, Vector2(x - 180, size.y - 31), hint, HORIZONTAL_ALIGNMENT_CENTER, 360, 17, Color(style.IVORY, 0.82))

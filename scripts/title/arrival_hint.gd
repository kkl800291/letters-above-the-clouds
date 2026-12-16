extends Control
## A single prompt follows the nearest actionable letter. Only its text area
## consumes a click, leaving the rest of the screen to the orbit controller.
signal requested
var style: RefCounted
var text := ""
var _width := 0.0
var _pressed := false
var _start := Vector2.ZERO

func _init(theme_data: RefCounted) -> void:
	style = theme_data
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	hide()

func present(action: String) -> void:
	if text != action:
		text = action
		_width = style.headline.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 76
		anchor_left = 0.5
		anchor_right = 0.5
		anchor_top = 1.0
		anchor_bottom = 1.0
		offset_left = -_width * 0.5
		offset_right = _width * 0.5
		offset_top = -114
		offset_bottom = -42
		queue_redraw()
	show()

func cancel_press() -> void:
	_pressed = false

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed = not event.double_click
			_start = event.position
		else:
			var activate := _pressed and Rect2(Vector2.ZERO, size).has_point(event.position) and _start.distance_to(event.position) < 9
			_pressed = false
			if activate:
				requested.emit()
		accept_event()

func _draw() -> void:
	draw_texture_rect(style.shade, Rect2(-165, -65, _width + 330, 218), false)
	var center := Vector2(30, 36)
	draw_arc(center, 26.5, -1.49, 1.49, 45, style.IVORY, 1.65, true)
	draw_arc(center, 26.5, 1.65, 4.63, 45, style.IVORY, 1.65, true)
	for i in 32:
		draw_circle(center + Vector2.RIGHT.rotated(i * TAU / 32) * 22.4, 0.9, style.GOLD, true, -1, true)
	for side in [-1, 1]:
		var p := center + Vector2(0, side * 26)
		draw_colored_polygon(PackedVector2Array([p + Vector2.UP * 4, p + Vector2.RIGHT * 3, p + Vector2.DOWN * 4, p + Vector2.LEFT * 3]), style.GOLD)
	draw_string(style.serif, Vector2(0, 46), "E", HORIZONTAL_ALIGNMENT_CENTER, 60, 29, style.IVORY)
	draw_string(style.headline, Vector2(76, 48), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color("122637ad"))
	draw_string(style.headline, Vector2(76, 46), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, style.IVORY)

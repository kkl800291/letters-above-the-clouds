extends Control
## Drawn only on arrival and at time/season boundaries.
var style: RefCounted
var text := ""
var caption := ""
var hour := 0.0
var _fade: Tween

func _init(theme_data: RefCounted) -> void:
	style = theme_data
	mouse_filter = MOUSE_FILTER_IGNORE
	position = Vector2(64, 48)
	size = Vector2(430, 100)
	hide()

func announce(place: String, clock: RefCounted) -> void:
	text = place
	caption = clock.caption()
	hour = clock.hour
	if _fade:
		_fade.kill()
	show()
	queue_redraw()
	modulate.a = 0.0
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 1.0, 0.18)
	_fade.tween_interval(1.8)
	_fade.tween_property(self, "modulate:a", 0.0, 0.44)
	_fade.tween_callback(hide)

func refresh(clock: RefCounted) -> void:
	if floori(clock.hour * 60.0) != floori(hour * 60.0):
		caption = clock.caption()
		hour = clock.hour
		queue_redraw()

func _draw() -> void:
	draw_texture_rect(style.shade, Rect2(-590, -248, 1170, 536), false)
	var origin := Vector2(46, 56)
	for i in 27:
		draw_circle(origin + Vector2.LEFT.rotated(i * PI / 26) * 42, 1, style.IVORY, true, -1, true)
	var night := hour < 6.0 or hour >= 20.0
	var progress := fposmod(hour - 20.0, 24.0) / 10.0 if night else (hour - 6.0) / 14.0
	draw_arc(origin, 42, PI, PI + PI * progress, 40, style.GOLD, 1.5, true)
	draw_circle(origin + Vector2.LEFT.rotated(PI * progress) * 42, 3.3, style.GOLD, true, -1, true)
	if night:
		var moon := origin + Vector2(0, -20)
		draw_arc(moon, 13, -1.28, 3.84, 36, style.IVORY, 2, true)
		var arc := PackedVector2Array()
		for i in 21:
			arc.append((moon + Vector2.RIGHT.rotated(-1.28)*13).bezier_interpolate(
				moon + Vector2(-5,-8), moon + Vector2(-7,5), moon + Vector2.RIGHT.rotated(3.84)*13, i/20.0))
		draw_polyline(arc, style.IVORY, 1.6, true)
	else:
		draw_arc(origin, 15, PI, TAU, 30, style.GOLD, 1.7, true)
		for i in 7:
			var direction := Vector2.LEFT.rotated((i + 1) * PI / 8)
			draw_line(origin + direction * 21, origin + direction * 27, style.GOLD, 1.5, true)
	for i in 3:
		var left := Vector2(2 + 15*i, 56 + 6*i)
		draw_line(left, left + Vector2(88 - 30*i, 0), style.IVORY, 1.4, true)
	draw_string(style.headline, Vector2(112, 39), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, style.IVORY)
	draw_string(style.serif, Vector2(113, 73), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, style.IVORY)
	var end: float = 127 + style.serif.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	draw_line(Vector2(end, 66), Vector2(end + 61, 66), style.GOLD, 1.1, true)

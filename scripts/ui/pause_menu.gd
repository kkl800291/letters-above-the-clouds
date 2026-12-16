extends Control
class_name PauseMenu

## Hand-crafted Miyazaki parchment & brass pause/settings journal panel (opened via Esc).
## Controls:
##   0. 继续旅程 (Resume)
##   1. 背景音乐音量滑块 (Music Volume 0-100%)
##   2. 环境与音效音量滑块 (SFX & Ambient Volume 0-100%)
##   3. 天气切换：初夏细雨 / 晴朗 (Drizzle Toggle)
##   4. 纯净拍照模式 (Photo Mode, P)
##   5. 返回分信室 (Return to Title Room)
##   6. 离开云岛 (Quit Game)

const AudioSettingsScript := preload("res://scripts/systems/audio_settings.gd")

signal resumed
signal drizzle_toggled
signal photo_mode_requested
signal return_to_title_requested
signal quit_requested
signal ui_tick

const CARD_BASE := Vector2(520.0, 524.0)
const PAPER := Color("fff8e8")
const PAPER_EDGE := Color("c9b18a")
const LEATHER := Color("6c4330")
const INK := Color("263f50")
const MUTED := Color("657784")
const GOLD := Color("d6a447")
const RUST := Color("b84c37")
const TRACK_BG := Color("e6dac0")

var style: RefCounted
var selected := 0
var drizzle_active := false
var winter_locked := false

var _card_rect := Rect2()
var _row_rects: Array[Rect2] = []
var _slider_rects: Dictionary = {} # row_idx -> Rect2
var _dragging_row := -1
var _scale := 1.0
var _fade: Tween

func _init(theme_data: RefCounted) -> void:
	style = theme_data
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_layout)
	hide()

func open(is_raining: bool, is_winter: bool) -> void:
	drizzle_active = is_raining
	winter_locked = is_winter
	selected = 0
	_dragging_row = -1
	_layout()
	show()
	modulate.a = 0.0
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.set_trans(Tween.TRANS_SINE)
	_fade.tween_property(self, "modulate:a", 1.0, 0.14)
	queue_redraw()

func close(emit_resume: bool = true) -> void:
	if _fade:
		_fade.kill()
	_dragging_row = -1
	hide()
	if emit_resume:
		resumed.emit()

func set_weather_state(is_raining: bool, is_winter: bool) -> void:
	drizzle_active = is_raining
	winter_locked = is_winter
	if visible:
		queue_redraw()

func _layout() -> void:
	var avail_w := maxf(320.0, size.x - 48.0)
	var avail_h := maxf(320.0, size.y - 48.0)
	_scale = clampf(minf(avail_w / CARD_BASE.x, avail_h / CARD_BASE.y), 0.62, 1.18)
	var cs := CARD_BASE * _scale
	var tl := ((size - cs) * 0.5).round()
	_card_rect = Rect2(tl, cs.round())

	_row_rects.clear()
	_slider_rects.clear()
	var pad_x := 40.0 * _scale
	var row_w := _card_rect.size.x - pad_x * 2.0
	var y := _card_rect.position.y + 102.0 * _scale
	var row_h := 48.0 * _scale
	var gap := 10.0 * _scale
	for i in range(7):
		var r := Rect2(Vector2(_card_rect.position.x + pad_x, y), Vector2(row_w, row_h))
		_row_rects.append(r)
		if i == 1 or i == 2:
			var sw := row_w * 0.48
			_slider_rects[i] = Rect2(Vector2(r.end.x - sw - 48.0 * _scale, r.position.y + r.size.y * 0.5 - 10.0 * _scale), Vector2(sw, 20.0 * _scale))
		y += row_h + gap

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: Key = event.keycode
		if kc == KEY_ESCAPE:
			close(true)
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_UP or kc == KEY_W:
			selected = (selected + 6) % 7
			ui_tick.emit()
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_DOWN or kc == KEY_S:
			selected = (selected + 1) % 7
			ui_tick.emit()
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if (kc == KEY_LEFT or kc == KEY_A or kc == KEY_RIGHT or kc == KEY_D) and (selected == 1 or selected == 2):
			var step := -0.05 if (kc == KEY_LEFT or kc == KEY_A) else 0.05
			if selected == 1:
				AudioSettingsScript.set_music_volume(AudioSettingsScript.music_volume + step)
			else:
				AudioSettingsScript.set_sfx_volume(AudioSettingsScript.sfx_volume + step)
			ui_tick.emit()
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_SPACE:
			_activate_row(selected)
			get_viewport().set_input_as_handled()
			return
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion:
		var pos: Vector2 = event.position
		if _dragging_row == 1 or _dragging_row == 2:
			_apply_slider_pos(_dragging_row, pos.x)
			get_viewport().set_input_as_handled()
			return
		for i in range(_row_rects.size()):
			if _row_rects[i].has_point(pos):
				if selected != i:
					selected = i
					queue_redraw()
				break

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position
		if event.pressed:
			if not _card_rect.has_point(pos):
				close(true)
				get_viewport().set_input_as_handled()
				return
			for i in range(_row_rects.size()):
				if _row_rects[i].has_point(pos):
					selected = i
					if i == 1 or i == 2:
						_dragging_row = i
						_apply_slider_pos(i, pos.x)
						ui_tick.emit()
					else:
						_activate_row(i)
					get_viewport().set_input_as_handled()
					return
		else:
			if _dragging_row >= 0:
				_dragging_row = -1
				get_viewport().set_input_as_handled()

func _apply_slider_pos(row_idx: int, mouse_x: float) -> void:
	var sr: Rect2 = _slider_rects.get(row_idx, Rect2())
	if sr.size.x <= 1.0:
		return
	var v := clampf((mouse_x - sr.position.x) / sr.size.x, 0.0, 1.0)
	if row_idx == 1:
		AudioSettingsScript.set_music_volume(v)
	elif row_idx == 2:
		AudioSettingsScript.set_sfx_volume(v)
	queue_redraw()

func _activate_row(row_idx: int) -> void:
	ui_tick.emit()
	match row_idx:
		0:
			close(true)
		1:
			var next_m := 0.0 if AudioSettingsScript.music_volume > 0.05 else 0.85
			AudioSettingsScript.set_music_volume(next_m)
			queue_redraw()
		2:
			var next_s := 0.0 if AudioSettingsScript.sfx_volume > 0.05 else 0.90
			AudioSettingsScript.set_sfx_volume(next_s)
			queue_redraw()
		3:
			if not winter_locked:
				drizzle_toggled.emit()
				queue_redraw()
		4:
			close(false)
			photo_mode_requested.emit()
		5:
			close(false)
			return_to_title_requested.emit()
		6:
			close(false)
			quit_requested.emit()

func _draw() -> void:
	# Soft dusk-blue translucent backdrop veil
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.14, 0.22, 0.46), true)

	# Outer leather drop shadow + warm stationery parchment card
	var shadow_r := Rect2(_card_rect.position + Vector2(0, 10.0 * _scale), _card_rect.size)
	_draw_rounded(shadow_r, 18.0 * _scale, Color(0.08, 0.06, 0.05, 0.34))
	_draw_rounded(_card_rect, 16.0 * _scale, PAPER)
	_draw_rounded_outline(_card_rect, 16.0 * _scale, PAPER_EDGE, 2.2 * _scale)
	var inner := _card_rect.grow(-8.0 * _scale)
	_draw_rounded_outline(inner, 11.0 * _scale, Color(GOLD, 0.52), 1.2 * _scale)

	# Header title & subtle divider
	var cx := _card_rect.get_center().x
	var title_y := _card_rect.position.y + 54.0 * _scale
	_draw_centered(style.headline, Vector2(cx, title_y), "邮差小憩  ·  设置", int(round(28.0 * _scale)), INK)
	draw_line(
		Vector2(_card_rect.position.x + 48.0 * _scale, _card_rect.position.y + 82.0 * _scale),
		Vector2(_card_rect.end.x - 48.0 * _scale, _card_rect.position.y + 82.0 * _scale),
		Color(GOLD, 0.55), 1.4 * _scale, true
	)

	var weather_label := "初夏细雨：冬季落雪中" if winter_locked else ("天气切换：当前细雨（点击放晴）" if drizzle_active else "天气切换：当前晴空（点击起雨）")
	var labels := [
		"继续旅程",
		"背景音乐",
		"环境与音效",
		weather_label,
		"纯净拍照模式  （P）",
		"返回分信室",
		"离开云岛",
	]

	var font_px := int(round(19.0 * _scale))
	for i in range(_row_rects.size()):
		var r: Rect2 = _row_rects[i]
		var is_sel := i == selected
		var fill := Color("f5e9ce") if is_sel else Color("fbf3df")
		if i == 0 and is_sel:
			fill = Color("f6e3ba")
		elif i == 6 and is_sel:
			fill = Color("f5ded6")
		_draw_rounded(r, 10.0 * _scale, fill)
		var border_col := GOLD if is_sel else Color(PAPER_EDGE, 0.55)
		if i == 6 and is_sel:
			border_col = RUST
		_draw_rounded_outline(r, 10.0 * _scale, border_col, (2.0 if is_sel else 1.0) * _scale)

		var text_col := MUTED if (i == 3 and winter_locked) else (RUST if i == 6 else INK)
		if i == 1 or i == 2:
			var ly := r.position.y + r.size.y * 0.5 + 6.0 * _scale
			draw_string(style.serif, Vector2(r.position.x + 18.0 * _scale, ly), labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, text_col)
			var val := AudioSettingsScript.music_volume if i == 1 else AudioSettingsScript.sfx_volume
			var sr: Rect2 = _slider_rects[i]
			var cy := sr.get_center().y
			# Track background & filled warm golden progress bar
			draw_line(Vector2(sr.position.x, cy), Vector2(sr.end.x, cy), TRACK_BG, 6.0 * _scale, true)
			draw_line(Vector2(sr.position.x, cy), Vector2(sr.position.x + sr.size.x * val, cy), GOLD if is_sel else LEATHER, 6.0 * _scale, true)
			draw_circle(Vector2(sr.position.x + sr.size.x * val, cy), 8.5 * _scale, RUST if is_sel else LEATHER)
			draw_circle(Vector2(sr.position.x + sr.size.x * val, cy), 4.2 * _scale, PAPER)
			var pct := "%d%%" % int(round(val * 100.0))
			draw_string(style.serif, Vector2(r.end.x - 42.0 * _scale, ly), pct, HORIZONTAL_ALIGNMENT_RIGHT, 34.0 * _scale, int(round(16.0 * _scale)), MUTED)
		else:
			_draw_centered(style.serif, r.get_center() + Vector2(0, 1.0 * _scale), labels[i], font_px, text_col)

	# Bottom subtle hint
	var foot_y := _card_rect.end.y - 18.0 * _scale
	_draw_centered(style.serif, Vector2(cx, foot_y), "Esc 返回   ·   方向键 / 鼠标调节   ·   F12 截屏", int(round(14.0 * _scale)), MUTED)

func _draw_centered(font: Font, center: Vector2, text: String, px: int, col: Color) -> void:
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var at := Vector2(center.x - sz.x * 0.5, center.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5)
	draw_string(font, at.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)

func _draw_rounded(rect: Rect2, radius: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(round(radius)))
	draw_style_box(sb, rect)

func _draw_rounded_outline(rect: Rect2, radius: float, col: Color, width: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = col
	sb.set_border_width_all(maxi(1, int(round(width))))
	sb.set_corner_radius_all(int(round(radius)))
	draw_style_box(sb, rect)

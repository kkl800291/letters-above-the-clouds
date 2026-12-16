extends Control

signal depart

const MenuPainter := preload("res://scripts/title/menu_art/menu_painter.gd")
const PostalCopy := preload("res://scripts/story/postal_copy.gd")
const MailManagerScript := preload("res://scripts/systems/mail_manager.gd")
const MailOrdersCopy := preload("res://scripts/story/mail_orders_copy.gd")

enum Page { HOME, HELP, QUIT }

const GUIDE := [
	["W A S D   /   方向键", "移动"],
	["Shift   /   空格", "奔跑   /   跳跃"],
	["E   /   Esc", "互动登艇   /   暂停设置"],
	["Tab   /   B", "打开邮包与集邮册"],
	["M   /   U", "航图罗盘   /   初夏细雨"],
	["拖动鼠标   /   I J K L", "环视"],
	["滚轮   /   V   /   R", "缩放   /   切换视角   /   复位"],
	["T   /   Y", "下一时段   /   换季"],
	["P   /   F12   /   F1", "纯净拍照   /   截屏   /   帮助"],
]

var page := Page.HOME
var selected := 0
var leaving := false
var display := SystemFont.new()
var body := SystemFont.new()
var _brush := SystemFont.new()
var _painter: MenuPainter
var _time := 0.0
var _pressed := -1
var _active := true
var _keyboard := false
var _save_summary: Dictionary = {}

func _ready() -> void:
	body.font_names = PackedStringArray(["LXGW WenKai", "Heiti SC", "Noto Serif SC", "Microsoft YaHei", "Noto Sans CJK SC", "WenQuanYi Zen Hei"])
	body.font_weight = 500
	display.font_names = PackedStringArray(["Songti SC", "STSong", "Noto Serif SC", "LXGW WenKai", "SimSun", "Noto Serif CJK SC"])
	display.font_weight = 700
	display.fallbacks = [body]
	_brush.font_names = PackedStringArray(["Ma Shan Zheng", "Xingkai SC", "Kaiti SC", "LXGW WenKai", "Noto Serif SC", "Songti SC"])
	_brush.font_weight = 400
	_brush.fallbacks = [display, body]
	_painter = MenuPainter.new()
	if not MailManagerScript.is_headless_runtime():
		_save_summary = MailManagerScript.load_summary()
	get_window().focus_exited.connect(_blur)
	get_window().focus_entered.connect(func(): _active = true)

func _blur() -> void:
	_active = false
	_pressed = -1
	selected = 0
	mouse_default_cursor_shape = CURSOR_ARROW

func _process(delta: float) -> void:
	if not leaving:
		_time += delta
		queue_redraw()

func _count() -> int:
	return [3, 1, 2][page]

func _help_card_rect() -> Rect2:
	var s := _painter.modal_scale(size) if _painter else 1.0
	var card_size := Vector2(616.0, 504.0) * s
	return Rect2(size * 0.5 - card_size * 0.5, card_size)

func _quit_card_rect() -> Rect2:
	var s := _painter.modal_scale(size) if _painter else 1.0
	var card_size := Vector2(468.0, 236.0) * s
	return Rect2(size * 0.5 - card_size * 0.5, card_size)

func _row(index: int) -> Rect2:
	var vh := _painter.viewport_scale(size) if _painter else 1.0
	var s := _painter.modal_scale(size) if _painter else 1.0
	if page == Page.HOME:
		if index == 0:
			var w := 248.0 * vh
			var h := 74.0 * vh
			return Rect2(Vector2(size.x * 0.5 - w * 0.5, size.y - 104.0 * vh), Vector2(w, h))
		var btn := Vector2(56.0, 56.0) * vh
		var x_off := (162.0 if index == 1 else 98.0) * vh
		return Rect2(Vector2(size.x - x_off, size.y - 86.0 * vh), btn)
	if page == Page.HELP:
		var card := _help_card_rect()
		var bw := 178.0 * s
		var bh := 56.0 * s
		return Rect2(Vector2(card.get_center().x - bw * 0.5, card.end.y - 76.0 * s), Vector2(bw, bh))
	var qcard := _quit_card_rect()
	var qw := 174.0 * s
	var qh := 56.0 * s
	var gap := 24.0 * s
	var left_x := qcard.get_center().x - qw - gap * 0.5
	return Rect2(Vector2(left_x + float(index) * (qw + gap), qcard.end.y - 84.0 * s), Vector2(qw, qh))

func _hit(pos: Vector2) -> int:
	for i in _count():
		if _row(i).has_point(pos):
			return i
	return 0 if page == Page.HOME else -1

func _open(next: Page, index := 0) -> void:
	page = next
	selected = index
	_pressed = -1
	mouse_default_cursor_shape = CURSOR_ARROW
	queue_redraw()

func _back() -> void:
	if page == Page.HOME:
		_open(Page.QUIT)
	else:
		_open(Page.HOME, 1 if page == Page.HELP else 2)

func _accept() -> void:
	if page == Page.HOME:
		if selected == 0:
			leaving = true
			mouse_default_cursor_shape = CURSOR_ARROW
			depart.emit()
		else:
			_open(Page.HELP if selected == 1 else Page.QUIT)
	elif page == Page.QUIT and selected == 1:
		get_tree().quit()
	else:
		_back()

func _input(event: InputEvent) -> void:
	if leaving or not _active:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.alt_pressed or event.meta_pressed or event.ctrl_pressed:
			return
		_pressed = -1
		_keyboard = true
		mouse_default_cursor_shape = CURSOR_ARROW
		if event.is_action_pressed("move_up") or event.keycode in [KEY_UP, KEY_LEFT] or (event.keycode == KEY_TAB and event.shift_pressed):
			selected = wrapi(selected - 1, 0, _count())
		elif event.is_action_pressed("move_down") or event.keycode in [KEY_DOWN, KEY_RIGHT, KEY_TAB]:
			selected = wrapi(selected + 1, 0, _count())
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_accept()
		elif event.keycode in [KEY_ESCAPE, KEY_BACKSPACE]:
			_back()
		else:
			return
		get_viewport().set_input_as_handled()

func _gui_input(event: InputEvent) -> void:
	if leaving or not _active or not event is InputEventMouse:
		return
	var hit := _hit(event.position)
	if event is InputEventMouseMotion:
		if event.relative.is_zero_approx() or (_keyboard and event.relative.length() < 2.0):
			return
		_keyboard = false
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if hit >= 0 else CURSOR_ARROW
		if hit >= 0:
			selected = hit
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and page != Page.HOME:
			_back()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pressed = -1 if event.double_click else hit
			elif hit >= 0 and hit == _pressed:
				_pressed = -1
				selected = hit
				_accept()
			else:
				_pressed = -1

func _draw() -> void:
	if _painter == null:
		return
	var vh := _painter.viewport_scale(size)
	if page == Page.HOME:
		_painter.draw_masthead(self, size, _brush, display, _time)
		_painter.draw_departure_prompt(
			self,
			_row(0).get_center(),
			vh,
			PostalCopy.UI["start"],
			_brush,
			body,
			_time,
			selected == 0,
			_keyboard
		)
		if _save_summary.get("has_save", false):
			var st_cnt := int(_save_summary.get("stamps_count", 0))
			var st_tot := int(_save_summary.get("total_stamps", 7))
			var prog := "★ 七岛邮戳全收录 · 首席云邮差 ★" if (st_cnt >= st_tot and st_tot > 0) else (str(MailOrdersCopy.UI.get("continue_progress_fmt", "已收 %d/%d 枚纪念邮票")) % [st_cnt, st_tot])
			var pill_c := Vector2(_row(0).get_center().x, _row(0).position.y - 20.0 * vh)
			var txt_col := MenuPainter.GOLD_BRIGHT if (st_cnt >= st_tot and st_tot > 0) else MenuPainter.CREAM_INK
			_painter.draw_text_centered(self, body, pill_c, prog, maxi(13, int(roundf(16.0 * vh))), txt_col, Color("10243499"), 2, Color("10243466"))
		_painter.draw_corner_icon(self, _row(1).get_center(), vh, 1, selected == 1, PostalCopy.UI["help"], body)
		_painter.draw_corner_icon(self, _row(2).get_center(), vh, 2, selected == 2, PostalCopy.UI["exit"], body)
		return

	var s := _painter.modal_scale(size)
	if page == Page.HELP:
		var card := _help_card_rect()
		_painter.draw_stationery_modal(self, size, card, s, PostalCopy.UI["help"], display)
		_painter.draw_guide_rows(self, card, s, GUIDE, body)
		_painter.draw_stationery_action(self, _row(0), s, PostalCopy.UI["back"], display, body, selected == 0, false, "Esc")
		return

	var qcard := _quit_card_rect()
	_painter.draw_stationery_modal(self, size, qcard, s, PostalCopy.UI["quit_question"], display)
	_painter.draw_stationery_action(self, _row(0), s, PostalCopy.UI["cancel"], display, body, selected == 0, false)
	_painter.draw_stationery_action(self, _row(1), s, PostalCopy.UI["confirm_quit"], display, body, selected == 1, true)

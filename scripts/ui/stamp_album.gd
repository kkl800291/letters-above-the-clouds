extends Control
class_name StampAlbum

## Hand-crafted Miyazaki leather-bound postman's journal & commemorative stamp album.
## Features 3 interactive tabs:
##   0. Today's Satchel (pending letters, clues, one-click compass tracking & next-batch pickup)
##   1. Commemorative Stamp Album (all 7 perforated island stamps with postmark dates & captions)
##   2. Reply Archive (re-read every warm reply letter collected from across the archipelago)

const Copy := preload("res://scripts/story/mail_orders_copy.gd")
const MailManagerScript := preload("res://scripts/systems/mail_manager.gd")

signal dismissed
signal track_requested(order_id: String)
signal pickup_requested
signal page_turned

enum Tab { BAG, STAMPS, REPLIES }

const BOOK := Vector2(960.0, 600.0)
const LEATHER := Color("6c4330")
const LEATHER_DARK := Color("4f2f20")
const PAPER := Color("fff8e8")
const PAPER_DIM := Color("f5ebd4")
const INK := Color("263f50")
const MUTED := Color("637480")
const RUST := Color("b04b36")
const GOLD := Color("d6a447")
const SAGE := Color("4c8c64")

var style: RefCounted
var mail: MailManagerScript
var stamp_textures: Dictionary = {} # stamp_id -> Texture2D

var active_tab: int = Tab.BAG
var selected_order_idx := 0
var selected_stamp_idx := 0
var selected_reply_idx := 0

var _script_font := SystemFont.new()
var _book_rect := Rect2()
var _tab_rects: Array[Rect2] = []
var _close_rect := Rect2()
var _pickup_rect := Rect2()
var _order_card_rects: Array[Rect2] = []
var _track_btn_rects: Array[Rect2] = []
var _stamp_slot_rects: Array[Rect2] = []
var _reply_row_rects: Array[Rect2] = []
var _fade: Tween
var _scale := 1.0

func _init(theme_data: RefCounted, mail_mgr: MailManagerScript, textures: Dictionary = {}) -> void:
	style = theme_data
	mail = mail_mgr
	stamp_textures = textures
	_script_font.font_names = PackedStringArray(["LXGW WenKai", "Ma Shan Zheng", "Kaiti SC", "STKaiti", "KaiTi"])
	_script_font.fallbacks = [style.serif]
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_layout)
	hide()

func open(initial_tab: int = -1) -> void:
	if initial_tab >= 0 and initial_tab <= Tab.REPLIES:
		active_tab = initial_tab
	elif mail and mail.get_active_orders().is_empty() and not mail.has_pickup_available():
		active_tab = Tab.STAMPS
	else:
		active_tab = Tab.BAG
	selected_order_idx = 0
	selected_reply_idx = 0
	_layout()
	show()
	modulate.a = 0.0
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.set_trans(Tween.TRANS_SINE)
	_fade.tween_property(self, "modulate:a", 1.0, 0.16)
	queue_redraw()

func close() -> void:
	if _fade:
		_fade.kill()
	hide()
	dismissed.emit()

func refresh() -> void:
	if visible:
		_layout()
		queue_redraw()

func _layout() -> void:
	var avail_w := maxf(320.0, size.x - 48.0)
	var avail_h := maxf(240.0, size.y - 96.0)
	_scale = minf(minf(avail_w / BOOK.x, avail_h / BOOK.y), 1.18)
	var bsize := BOOK * _scale
	var top_left := (size - bsize) * 0.5 - Vector2(0.0, 12.0 * _scale)
	_book_rect = Rect2(top_left.round(), bsize.round())
	_close_rect = Rect2(
		Vector2(_book_rect.get_center().x - 124.0 * _scale, _book_rect.end.y + 14.0 * _scale),
		Vector2(248.0 * _scale, 44.0 * _scale)
	)
	_tab_rects.clear()
	var tab_w := 146.0 * _scale
	var tab_h := 38.0 * _scale
	var tab_y := _book_rect.position.y - tab_h + 4.0 * _scale
	var tab_x0 := _book_rect.position.x + 34.0 * _scale
	for i in 3:
		_tab_rects.append(Rect2(Vector2(tab_x0 + float(i) * (tab_w + 10.0 * _scale), tab_y), Vector2(tab_w, tab_h)))
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_TAB, KEY_B]:
			get_viewport().set_input_as_handled()
			close()
		elif event.keycode == KEY_1:
			if active_tab != Tab.BAG:
				active_tab = Tab.BAG
				page_turned.emit()
			get_viewport().set_input_as_handled()
			queue_redraw()
		elif event.keycode == KEY_2:
			if active_tab != Tab.STAMPS:
				active_tab = Tab.STAMPS
				page_turned.emit()
			get_viewport().set_input_as_handled()
			queue_redraw()
		elif event.keycode == KEY_3:
			if active_tab != Tab.REPLIES:
				active_tab = Tab.REPLIES
				page_turned.emit()
			get_viewport().set_input_as_handled()
			queue_redraw()
		elif event.keycode in [KEY_LEFT, KEY_A]:
			active_tab = wrapi(active_tab - 1, 0, 3)
			page_turned.emit()
			get_viewport().set_input_as_handled()
			queue_redraw()
		elif event.keycode in [KEY_RIGHT, KEY_D]:
			active_tab = wrapi(active_tab + 1, 0, 3)
			page_turned.emit()
			get_viewport().set_input_as_handled()
			queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		var p: Vector2 = event.position
		if _close_rect.has_point(p):
			close()
			return
		for i in _tab_rects.size():
			if _tab_rects[i].has_point(p):
				if active_tab != i:
					active_tab = i
					page_turned.emit()
				queue_redraw()
				return
		if not _book_rect.has_point(p):
			close()
			return
		if active_tab == Tab.BAG:
			if _pickup_rect.has_point(p) and mail and mail.has_pickup_available():
				pickup_requested.emit()
				queue_redraw()
				return
			var orders := mail.get_active_orders() if mail else []
			for i in mini(_track_btn_rects.size(), orders.size()):
				if _track_btn_rects[i].has_point(p):
					selected_order_idx = i
					track_requested.emit(str(orders[i].get("id", "")))
					queue_redraw()
					return
			for i in mini(_order_card_rects.size(), orders.size()):
				if _order_card_rects[i].has_point(p):
					selected_order_idx = i
					queue_redraw()
					return
		elif active_tab == Tab.STAMPS:
			for i in _stamp_slot_rects.size():
				if _stamp_slot_rects[i].has_point(p):
					if selected_stamp_idx != i:
						selected_stamp_idx = i
						page_turned.emit()
					queue_redraw()
					return
		elif active_tab == Tab.REPLIES:
			for i in _reply_row_rects.size():
				if _reply_row_rects[i].has_point(p):
					if selected_reply_idx != i:
						selected_reply_idx = i
						page_turned.emit()
					queue_redraw()
					return
	elif event is InputEventMouseMotion:
		var p: Vector2 = event.position
		var over := _close_rect.has_point(p) or (_pickup_rect.has_point(p) and active_tab == Tab.BAG and mail != null and mail.has_pickup_available())
		if not over:
			for r in _tab_rects:
				if r.has_point(p):
					over = true
					break
		if not over and active_tab == Tab.BAG:
			for r in _order_card_rects:
				if r.has_point(p):
					over = true
					break
		elif not over and active_tab == Tab.STAMPS:
			for r in _stamp_slot_rects:
				if r.has_point(p):
					over = true
					break
		elif not over and active_tab == Tab.REPLIES:
			for r in _reply_row_rects:
				if r.has_point(p):
					over = true
					break
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if over else CURSOR_ARROW

func _draw() -> void:
	if not mail:
		return
	var ui := Copy.UI
	# Dim sky backdrop
	draw_rect(Rect2(Vector2.ZERO, size), Color("0e22369c"))

	# Draw ribbon tabs behind the leather cover
	var tab_labels := [
		str(ui.get("tab_bag", "今日邮包")),
		str(ui.get("tab_stamps", "纪念邮票")),
		str(ui.get("tab_replies", "珍藏回信")),
	]
	for i in 3:
		var tr := _tab_rects[i]
		var is_sel := i == active_tab
		var tbg := PAPER if is_sel else Color("d9c7a4")
		var tcol := INK if is_sel else Color("5c4a38")
		draw_rect(tr, tbg)
		draw_rect(tr, LEATHER if is_sel else LEATHER_DARK, false, 1.8 * _scale, true)
		var fsize := maxi(13, int(roundf(16.0 * _scale)))
		draw_string(style.headline if is_sel else style.serif, Vector2(tr.position.x, tr.get_center().y + 5.0 * _scale), tab_labels[i], HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, fsize, tcol)

	# Leather cover & twin cream parchment pages
	var cover := _book_rect.grow(10.0 * _scale)
	draw_rect(cover.grow(4.0 * _scale), Color("08152466"))
	draw_rect(cover, LEATHER)
	draw_rect(cover, LEATHER_DARK, false, 2.5 * _scale, true)
	draw_rect(_book_rect, PAPER)
	draw_rect(_book_rect, Color("cbb48a"), false, 1.6 * _scale, true)

	# Center book spine crease
	var mid_x := _book_rect.get_center().x
	for k in range(1, 14):
		var a := 0.055 * (1.0 - float(k) / 14.0)
		draw_line(Vector2(mid_x - float(k) * _scale, _book_rect.position.y), Vector2(mid_x - float(k) * _scale, _book_rect.end.y), Color(0.32, 0.20, 0.08, a), 1.0)
		draw_line(Vector2(mid_x + float(k) * _scale, _book_rect.position.y), Vector2(mid_x + float(k) * _scale, _book_rect.end.y), Color(0.32, 0.20, 0.08, a), 1.0)
	draw_line(Vector2(mid_x, _book_rect.position.y), Vector2(mid_x, _book_rect.end.y), Color("b79d72"), 1.4)

	# Header band across left page
	var pad := 28.0 * _scale
	var header_y := _book_rect.position.y + 42.0 * _scale
	draw_string(style.headline, Vector2(_book_rect.position.x + pad, header_y), str(ui.get("album_title", "云岛邮包与集邮册")), HORIZONTAL_ALIGNMENT_LEFT, 420.0 * _scale, maxi(16, int(roundf(23.0 * _scale))), INK)
	var prog_txt := "%d / %d" % [mail.collected_stamps.size(), MailManagerScript.STAMP_ORDER.size()]
	draw_string(style.serif, Vector2(_book_rect.end.x - 190.0 * _scale, header_y - 2.0 * _scale), str(ui.get("tab_stamps", "纪念邮票")) + "  " + prog_txt, HORIZONTAL_ALIGNMENT_RIGHT, 162.0 * _scale, maxi(13, int(roundf(15.0 * _scale))), RUST)
	if mail.is_all_stamps_collected():
		# Gilded wax completion emblem honoring full 7-island collection
		var badge_r := Rect2(Vector2(mid_x + 18.0 * _scale, header_y - 22.0 * _scale), Vector2(216.0 * _scale, 28.0 * _scale))
		draw_rect(badge_r, Color("f6e4b4"))
		draw_rect(badge_r, GOLD, false, 1.6 * _scale, true)
		draw_circle(Vector2(badge_r.position.x + 15.0 * _scale, badge_r.get_center().y), 7.5 * _scale, GOLD)
		draw_circle(Vector2(badge_r.position.x + 15.0 * _scale, badge_r.get_center().y), 4.2 * _scale, RUST)
		draw_string(style.headline, Vector2(badge_r.position.x + 28.0 * _scale, badge_r.get_center().y + 5.0 * _scale), "七岛全邮 · 首席云邮差", HORIZONTAL_ALIGNMENT_LEFT, 184.0 * _scale, maxi(12, int(roundf(13.5 * _scale))), Color("7c4a16"))
	draw_line(Vector2(_book_rect.position.x + pad, header_y + 12.0 * _scale), Vector2(_book_rect.end.x - pad, header_y + 12.0 * _scale), Color("d5be94"), 1.3)

	_pickup_rect = Rect2()
	_order_card_rects.clear()
	_track_btn_rects.clear()
	_stamp_slot_rects.clear()
	_reply_row_rects.clear()

	if active_tab == Tab.BAG:
		_draw_bag_tab(pad, header_y + 26.0 * _scale, mid_x)
	elif active_tab == Tab.STAMPS:
		_draw_stamps_tab(pad, header_y + 24.0 * _scale)
	else:
		_draw_replies_tab(pad, header_y + 26.0 * _scale, mid_x)

	# Bottom close button
	draw_texture_rect(style.shade, _close_rect.grow(10.0 * _scale), false, Color(1, 1, 1, 0.55))
	draw_string(style.serif, Vector2(_close_rect.position.x, _close_rect.get_center().y + 6.0 * _scale), "Tab / Esc   " + str(ui.get("close_album", "收起手账")), HORIZONTAL_ALIGNMENT_CENTER, _close_rect.size.x, maxi(13, int(roundf(17.0 * _scale))), style.IVORY)

func _draw_bag_tab(pad: float, top_y: float, mid_x: float) -> void:
	var ui := Copy.UI
	var left_w := (mid_x - _book_rect.position.x) - pad * 1.6
	var right_x := mid_x + pad * 0.9
	var right_w := (_book_rect.end.x - right_x) - pad
	var active := mail.get_active_orders()
	var tracked_id := mail.tracked_order_id

	var y := top_y
	if mail.has_pickup_available():
		var btn_h := 46.0 * _scale
		_pickup_rect = Rect2(Vector2(_book_rect.position.x + pad, y), Vector2(left_w, btn_h))
		draw_rect(_pickup_rect, RUST)
		draw_rect(_pickup_rect, GOLD, false, 1.8 * _scale, true)
		draw_string(style.headline, Vector2(_pickup_rect.position.x, _pickup_rect.get_center().y + 6.0 * _scale), str(ui.get("pickup_prompt", "整理新一批待送信件")), HORIZONTAL_ALIGNMENT_CENTER, left_w, maxi(14, int(roundf(17.0 * _scale))), style.IVORY)
		y += btn_h + 14.0 * _scale

	if active.is_empty():
		_draw_wrapped(str(ui.get("empty_bag", "这一程的信件都已妥妥送到啦。")), Vector2(_book_rect.position.x + pad, y + 18.0 * _scale), left_w, maxi(13, int(roundf(16.0 * _scale))), MUTED)
	else:
		selected_order_idx = clampi(selected_order_idx, 0, active.size() - 1)
		var card_h := 112.0 * _scale
		for i in active.size():
			var o: Dictionary = active[i]
			var oid := str(o.get("id", ""))
			var is_sel := i == selected_order_idx
			var is_tracked := oid == tracked_id
			var card := Rect2(Vector2(_book_rect.position.x + pad, y), Vector2(left_w, card_h))
			_order_card_rects.append(card)
			draw_rect(card, Color("fff3d4") if is_sel else PAPER_DIM)
			draw_rect(card, RUST if is_sel else Color("d5be94"), false, (2.0 if is_sel else 1.2) * _scale, true)

			var stamp_info := mail.get_stamp_info(str(o.get("stamp_id", "")))
			var place := str(stamp_info.get("place", ""))
			var col := Color(str(stamp_info.get("color", "d95b43")))
			draw_rect(Rect2(card.position, Vector2(6.0 * _scale, card_h)), col)

			var tx := card.position.x + 16.0 * _scale
			draw_string(style.headline, Vector2(tx, card.position.y + 28.0 * _scale), str(o.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, left_w - 118.0 * _scale, maxi(14, int(roundf(17.0 * _scale))), INK)
			var route_line := "%s  →  %s · %s" % [str(o.get("sender", "")), place, str(o.get("recipient", ""))]
			draw_string(style.serif, Vector2(tx, card.position.y + 52.0 * _scale), route_line, HORIZONTAL_ALIGNMENT_LEFT, left_w - 28.0 * _scale, maxi(12, int(roundf(14.0 * _scale))), RUST)
			_draw_wrapped(str(o.get("clue", "")), Vector2(tx, card.position.y + 72.0 * _scale), left_w - 28.0 * _scale, maxi(11, int(roundf(13.0 * _scale))), MUTED, 2)

			# Compass track toggle button in top-right of card
			var tb_w := 88.0 * _scale
			var tb_h := 28.0 * _scale
			var tb := Rect2(Vector2(card.end.x - tb_w - 10.0 * _scale, card.position.y + 10.0 * _scale), Vector2(tb_w, tb_h))
			_track_btn_rects.append(tb)
			draw_rect(tb, SAGE if is_tracked else Color("e5d5b5"))
			draw_rect(tb, SAGE if is_tracked else Color("b99f72"), false, 1.2 * _scale, true)
			var tb_lbl := str(ui.get("tracking_tag", "指引中")) if is_tracked else str(ui.get("track_btn", "罗盘指引"))
			draw_string(style.serif, Vector2(tb.position.x, tb.get_center().y + 5.0 * _scale), tb_lbl, HORIZONTAL_ALIGNMENT_CENTER, tb_w, maxi(11, int(roundf(13.0 * _scale))), style.IVORY if is_tracked else INK)
			y += card_h + 12.0 * _scale

	# Right page: selected letter brief & overall voyage progress
	var ry := top_y
	if not active.is_empty():
		var sel: Dictionary = active[selected_order_idx]
		var sinfo := mail.get_stamp_info(str(sel.get("stamp_id", "")))
		draw_string(style.headline, Vector2(right_x, ry + 22.0 * _scale), str(sel.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, right_w, maxi(16, int(roundf(21.0 * _scale))), INK)
		draw_string(style.serif, Vector2(right_x, ry + 50.0 * _scale), "%s 托付  ·  送往 %s" % [str(sel.get("sender", "")), str(sinfo.get("place", ""))], HORIZONTAL_ALIGNMENT_LEFT, right_w, maxi(13, int(roundf(15.0 * _scale))), RUST)
		draw_line(Vector2(right_x, ry + 64.0 * _scale), Vector2(right_x + right_w, ry + 64.0 * _scale), Color("dec99e"), 1.2)
		var brief_end_y := _draw_wrapped(str(sel.get("brief", "")), Vector2(right_x, ry + 84.0 * _scale), right_w, maxi(14, int(roundf(17.0 * _scale))), INK)
		var clue_box := Rect2(Vector2(right_x, maxf(brief_end_y + 18.0 * _scale, ry + 210.0 * _scale)), Vector2(right_w, 82.0 * _scale))
		draw_rect(clue_box, PAPER_DIM)
		draw_rect(clue_box, Color("d5be94"), false, 1.2 * _scale, true)
		_draw_wrapped(str(sel.get("clue", "")), clue_box.position + Vector2(14.0, 16.0) * _scale, right_w - 28.0 * _scale, maxi(12, int(roundf(15.0 * _scale))), MUTED)
	else:
		draw_string(style.headline, Vector2(right_x, ry + 24.0 * _scale), str(ui.get("album_subtitle", "云海送信手账")), HORIZONTAL_ALIGNMENT_LEFT, right_w, maxi(16, int(roundf(20.0 * _scale))), INK)
		_draw_wrapped(str(ui.get("all_stamps_notice", "七座浮岛的纪念邮票都已收齐。")) if mail.collected_stamps.size() >= MailManagerScript.STAMP_ORDER.size() else str(ui.get("empty_bag", "")), Vector2(right_x, ry + 62.0 * _scale), right_w, maxi(13, int(roundf(16.0 * _scale))), MUTED)

	# Bottom progress bar on right page
	var prog_y := _book_rect.end.y - 78.0 * _scale
	var total_orders := mail.get_all_orders().size()
	var done_orders := mail.delivered_orders.size()
	draw_string(style.serif, Vector2(right_x, prog_y), "%s  %d / %d" % [str(ui.get("delivered_tag", "已送达")), done_orders, total_orders], HORIZONTAL_ALIGNMENT_LEFT, right_w, maxi(12, int(roundf(15.0 * _scale))), INK)
	var bar_bg := Rect2(Vector2(right_x, prog_y + 12.0 * _scale), Vector2(right_w, 12.0 * _scale))
	draw_rect(bar_bg, Color("e3d4b5"))
	var ratio := float(done_orders) / float(maxi(1, total_orders))
	if ratio > 0.0:
		draw_rect(Rect2(bar_bg.position, Vector2(bar_bg.size.x * ratio, bar_bg.size.y)), SAGE)
	draw_rect(bar_bg, Color("bda67b"), false, 1.0)
	if mail.persistence_enabled:
		draw_string(style.serif, Vector2(right_x, prog_y + 44.0 * _scale), str(ui.get("save_badge", "旅途已自动记入邮册")), HORIZONTAL_ALIGNMENT_LEFT, right_w, maxi(11, int(roundf(13.0 * _scale))), MUTED)

func _draw_stamps_tab(pad: float, top_y: float) -> void:
	var ids := MailManagerScript.STAMP_ORDER
	selected_stamp_idx = clampi(selected_stamp_idx, 0, ids.size() - 1)
	var inner_w := _book_rect.size.x - pad * 2.0
	var card_w := 178.0 * _scale
	var card_h := 162.0 * _scale
	var gap_x := (inner_w - card_w * 4.0) / 3.0
	var gap_y := 18.0 * _scale

	for idx in ids.size():
		var sid := ids[idx]
		var info := mail.get_stamp_info(sid)
		var owned := sid in mail.collected_stamps
		var row := 0 if idx < 4 else 1
		var col_i := idx if idx < 4 else (idx - 4)
		var row_count := 4 if row == 0 else 3
		var row_w := card_w * float(row_count) + gap_x * float(row_count - 1)
		var start_x := _book_rect.get_center().x - row_w * 0.5
		var rect := Rect2(Vector2(start_x + float(col_i) * (card_w + gap_x), top_y + float(row) * (card_h + gap_y)), Vector2(card_w, card_h))
		_stamp_slot_rects.append(rect)
		var is_sel := idx == selected_stamp_idx

		# Stamp mount backing
		draw_rect(rect, Color("fff4d6") if is_sel else PAPER_DIM)
		draw_rect(rect, RUST if is_sel else Color("d5be94"), false, (2.2 if is_sel else 1.2) * _scale, true)

		var art_rect := Rect2(rect.position + Vector2(30.0, 12.0) * _scale, Vector2(card_w - 60.0 * _scale, 102.0 * _scale))
		if owned:
			_draw_stamp_art(art_rect, sid, info)
		else:
			draw_rect(art_rect, Color("ece0c6"))
			draw_rect(art_rect, Color("bfa982"), false, 1.4 * _scale, true)
			draw_string(style.headline, Vector2(art_rect.position.x, art_rect.get_center().y + 10.0 * _scale), "?", HORIZONTAL_ALIGNMENT_CENTER, art_rect.size.x, maxi(20, int(roundf(28.0 * _scale))), Color("b59f79"))

		var lbl := str(info.get("title", sid)) if owned else "未收录"
		var sub := str(info.get("place", ""))
		draw_string(style.headline if owned else style.serif, Vector2(rect.position.x, rect.end.y - 26.0 * _scale), lbl, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, maxi(12, int(roundf(15.0 * _scale))), INK if owned else MUTED)
		draw_string(style.serif, Vector2(rect.position.x, rect.end.y - 8.0 * _scale), sub, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, maxi(10, int(roundf(12.0 * _scale))), RUST if owned else MUTED)

	# Bottom collector caption plaque for the selected stamp
	var sel_id := ids[selected_stamp_idx]
	var sel_info := mail.get_stamp_info(sel_id)
	var sel_owned := sel_id in mail.collected_stamps
	var plaque := Rect2(Vector2(_book_rect.position.x + pad, _book_rect.end.y - 116.0 * _scale), Vector2(inner_w, 92.0 * _scale))
	draw_rect(plaque, PAPER_DIM)
	draw_rect(plaque, Color("cdb68b"), false, 1.4 * _scale, true)
	var title_str := "%s  ·  %s" % [str(sel_info.get("title", "")), str(sel_info.get("place", ""))]
	if sel_owned and mail.stamp_records.has(sel_id):
		var rec: Dictionary = mail.stamp_records[sel_id]
		title_str += "   （第 %d 天 · %s）" % [int(rec.get("day", 1)), str(rec.get("season", "初夏"))]
	draw_string(style.headline, plaque.position + Vector2(18.0, 28.0) * _scale, title_str, HORIZONTAL_ALIGNMENT_LEFT, inner_w - 36.0 * _scale, maxi(13, int(roundf(16.0 * _scale))), INK if sel_owned else MUTED)
	var desc := str(sel_info.get("caption", "")) if sel_owned else str(sel_info.get("hint", ""))
	_draw_wrapped(desc, plaque.position + Vector2(18.0, 44.0) * _scale, inner_w - 36.0 * _scale, maxi(12, int(roundf(14.5 * _scale))), INK if sel_owned else MUTED, 2)

func _draw_stamp_art(rect: Rect2, stamp_id: String, info: Dictionary) -> void:
	# White perforated postage border
	draw_rect(rect, Color("fffdf5"))
	var perf_r := 2.6 * _scale
	for i in range(1, 7):
		var t := float(i) / 7.0
		draw_circle(Vector2(lerpf(rect.position.x, rect.end.x, t), rect.position.y), perf_r, PAPER_DIM)
		draw_circle(Vector2(lerpf(rect.position.x, rect.end.x, t), rect.end.y), perf_r, PAPER_DIM)
	for i in range(1, 6):
		var t := float(i) / 6.0
		draw_circle(Vector2(rect.position.x, lerpf(rect.position.y, rect.end.y, t)), perf_r, PAPER_DIM)
		draw_circle(Vector2(rect.end.x, lerpf(rect.position.y, rect.end.y, t)), perf_r, PAPER_DIM)

	var inner := rect.grow(-6.0 * _scale)
	if stamp_textures.has(stamp_id) and stamp_textures[stamp_id] is Texture2D:
		draw_texture_rect(stamp_textures[stamp_id], inner, false)
	else:
		var accent := Color(str(info.get("color", "d95b43")))
		var sky := accent.lerp(Color("eef6ff"), 0.55)
		draw_rect(inner, sky)
		var motif := str(info.get("motif", ""))
		var c := inner.get_center()
		var s := inner.size.y / 88.0
		if motif == "lighthouse":
			draw_rect(Rect2(inner.position.x, inner.end.y - 22.0 * s, inner.size.x, 22.0 * s), Color("67b5d8"))
			draw_colored_polygon(PackedVector2Array([
				Vector2(c.x - 10 * s, inner.end.y - 16 * s), Vector2(c.x + 10 * s, inner.end.y - 16 * s),
				Vector2(c.x + 6 * s, inner.position.y + 18 * s), Vector2(c.x - 6 * s, inner.position.y + 18 * s)
			]), Color("fff7ea"))
			draw_rect(Rect2(c.x - 8 * s, inner.position.y + 34 * s, 16 * s, 11 * s), accent)
			draw_rect(Rect2(c.x - 9 * s, inner.position.y + 56 * s, 18 * s, 11 * s), accent)
			draw_circle(Vector2(c.x, inner.position.y + 16 * s), 7.5 * s, Color("ffe58a"))
		elif motif == "terrace":
			for tier in 3:
				var ty := inner.end.y - (14.0 + float(tier) * 14.0) * s
				var col_t := Color("d99e36").lerp(Color("f4d168"), float(tier) * 0.35)
				draw_rect(Rect2(inner.position.x, ty, inner.size.x, 16.0 * s), col_t)
			draw_arc(Vector2(c.x + 14 * s, inner.end.y - 28 * s), 16.0 * s, 0.0, TAU, 18, Color("7e4f2c"), 2.4 * s, true)
			for sp in 4:
				var a := float(sp) * PI * 0.25
				var v := Vector2(cos(a), sin(a)) * 16.0 * s
				draw_line(Vector2(c.x + 14 * s, inner.end.y - 28 * s) - v, Vector2(c.x + 14 * s, inner.end.y - 28 * s) + v, Color("7e4f2c"), 1.6 * s)
		elif motif == "spring":
			draw_rect(Rect2(inner.position.x, inner.end.y - 28.0 * s, inner.size.x, 28.0 * s), Color("5abfb4"))
			draw_arc(Vector2(c.x, inner.end.y - 14 * s), 28.0 * s, PI, TAU, 24, Color("7b8089"), 6.0 * s, true)
			for w_i in 3:
				var wx := c.x + (float(w_i) - 1.0) * 14.0 * s
				draw_arc(Vector2(wx, c.y - 6 * s), 8.0 * s, -PI * 0.6, PI * 0.4, 12, Color(1, 1, 1, 0.78), 2.2 * s, true)
		else:
			draw_rect(inner, Color("29416e"))
			draw_arc(c, 24.0 * s, 0.0, TAU, 28, Color("f0cb6e"), 2.0 * s, true)
			draw_arc(c, 16.0 * s, 0.0, TAU, 24, Color("d8a94c"), 1.5 * s, true)
			draw_line(c + Vector2(-26 * s, -8 * s), c + Vector2(26 * s, 8 * s), Color("ffe6a1"), 1.6 * s, true)
			draw_circle(c + Vector2(-18 * s, -22 * s), 2.2 * s, Color("fff7d6"))
			draw_circle(c + Vector2(20 * s, -18 * s), 1.8 * s, Color("fff7d6"))
		draw_rect(inner, accent, false, 1.4 * _scale, true)

	# Small rust-red postmark cancellation arc on top-right corner
	draw_arc(Vector2(rect.end.x - 12.0 * _scale, rect.position.y + 14.0 * _scale), 14.0 * _scale, PI * 0.4, PI * 1.45, 18, Color(RUST.r, RUST.g, RUST.b, 0.55), 1.3 * _scale, true)

func _draw_replies_tab(pad: float, top_y: float, mid_x: float) -> void:
	var ui := Copy.UI
	var left_w := (mid_x - _book_rect.position.x) - pad * 1.6
	var right_x := mid_x + pad * 0.9
	var right_w := (_book_rect.end.x - right_x) - pad
	var replies := mail.reply_archive
	if replies.is_empty():
		_draw_wrapped(str(ui.get("empty_replies", "送出第一封信后，收到的回信都会珍藏在这里。")), Vector2(_book_rect.position.x + pad, top_y + 18.0 * _scale), left_w, maxi(13, int(roundf(16.0 * _scale))), MUTED)
		return

	selected_reply_idx = clampi(selected_reply_idx, 0, replies.size() - 1)
	var row_h := 58.0 * _scale
	var y := top_y
	for i in mini(replies.size(), 7):
		var rep: Dictionary = replies[i]
		var is_sel := i == selected_reply_idx
		var r := Rect2(Vector2(_book_rect.position.x + pad, y), Vector2(left_w, row_h))
		_reply_row_rects.append(r)
		draw_rect(r, Color("fff3d4") if is_sel else PAPER_DIM)
		draw_rect(r, RUST if is_sel else Color("d5be94"), false, (1.8 if is_sel else 1.1) * _scale, true)
		draw_string(style.headline, r.position + Vector2(14.0, 24.0) * _scale, str(rep.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, left_w - 28.0 * _scale, maxi(13, int(roundf(16.0 * _scale))), INK)
		var meta := "%s  ·  %s  ·  第 %d 天" % [str(rep.get("signature", "")), str(rep.get("place", "")), int(rep.get("day", 1))]
		draw_string(style.serif, r.position + Vector2(14.0, 46.0) * _scale, meta, HORIZONTAL_ALIGNMENT_LEFT, left_w - 28.0 * _scale, maxi(11, int(roundf(13.0 * _scale))), MUTED)
		y += row_h + 8.0 * _scale

	# Right page: full letter reading view
	var cur: Dictionary = replies[selected_reply_idx]
	draw_string(style.headline, Vector2(right_x, top_y + 24.0 * _scale), str(cur.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, right_w, maxi(16, int(roundf(22.0 * _scale))), INK)
	draw_string(style.serif, Vector2(right_x, top_y + 48.0 * _scale), "%s  ·  %s · 第 %d 天" % [str(cur.get("place", "")), str(cur.get("season", "初夏")), int(cur.get("day", 1))], HORIZONTAL_ALIGNMENT_LEFT, right_w, maxi(12, int(roundf(14.0 * _scale))), RUST)
	draw_line(Vector2(right_x, top_y + 60.0 * _scale), Vector2(right_x + right_w, top_y + 60.0 * _scale), Color("dec99e"), 1.2)
	_draw_wrapped(str(cur.get("body", "")), Vector2(right_x, top_y + 80.0 * _scale), right_w, maxi(13, int(roundf(16.0 * _scale))), INK)
	var sig := str(cur.get("signature", ""))
	if not sig.is_empty():
		draw_string(_script_font, Vector2(right_x, _book_rect.end.y - 42.0 * _scale), sig, HORIZONTAL_ALIGNMENT_RIGHT, right_w - 10.0 * _scale, maxi(16, int(roundf(22.0 * _scale))), INK)

func _draw_wrapped(text: String, pos: Vector2, max_w: float, px: int, color: Color, max_lines: int = 24) -> float:
	var y := pos.y
	var drawn_lines := 0
	for para in text.split("\n\n", false):
		var block := TextParagraph.new()
		block.width = max_w
		block.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		block.add_string(para, style.serif, px, "zh")
		for line_i in block.get_line_count():
			if drawn_lines >= max_lines:
				return y
			block.draw_line(get_canvas_item(), Vector2(pos.x, y), line_i, color)
			y += float(px) * 1.58
			drawn_lines += 1
		y += float(px) * 0.45
	return y

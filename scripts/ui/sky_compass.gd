extends Control
class_name SkyCompass

## Minimalist Ghibli/Sky-inspired horizontal sky-compass & commemorative stamp counter.
## Appears automatically during airship flight (or toggled on foot with M), staying completely
## unobtrusive during ordinary meadow strolls.

var style: RefCounted
var markers: Array[Dictionary] = []
var focus_pos := Vector3.ZERO
var heading_yaw := 0.0
var collected_stamps: Array[String] = []
var total_stamps := 7
var tracked_island_id := ""
var pending_islands: Array[String] = []
var pending_order_count := 0
var _banner_text := ""
var _banner_alpha := 0.0
var _banner_tween: Tween
var _flight_hint := ""
var _show_flight_hint := false

func _init(theme_data: RefCounted) -> void:
	style = theme_data
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func set_flight_hint(hint: String, active: bool) -> void:
	_flight_hint = hint
	_show_flight_hint = active
	queue_redraw()

func show_stamp_banner(text: String) -> void:
	_banner_text = text
	if _banner_tween:
		_banner_tween.kill()
	_banner_alpha = 0.0
	show()
	_banner_tween = create_tween()
	_banner_tween.tween_method(func(a: float): _banner_alpha = a; queue_redraw(), 0.0, 1.0, 0.25)
	_banner_tween.tween_interval(2.4)
	_banner_tween.tween_method(func(a: float): _banner_alpha = a; queue_redraw(), 1.0, 0.0, 0.55)

func update_state(
	pos: Vector3,
	yaw: float,
	all_markers: Array[Dictionary],
	stamps: Array[String],
	visible_compass: bool,
	tracked_id: String = "",
	pending_ids: Array[String] = [],
	active_count: int = 0
) -> void:
	focus_pos = pos
	heading_yaw = yaw
	markers = all_markers
	collected_stamps = stamps
	tracked_island_id = tracked_id
	pending_islands = pending_ids
	pending_order_count = active_count
	var should_show := visible_compass or _banner_alpha > 0.005
	visible = should_show
	if should_show:
		queue_redraw()

func _draw() -> void:
	var cx := size.x * 0.5
	var bar_w := minf(size.x * 0.44, 520.0)
	var bar_y := 38.0

	if _show_flight_hint or _banner_alpha <= 0.005:
		# Subtle dark-sky backing veil for legibility against bright morning clouds
		draw_texture_rect(style.shade, Rect2(cx - bar_w * 0.65, -45.0, bar_w * 1.3, 148.0), false, Color(1, 1, 1, 0.58))
		# Thin golden horizon rail + center diamond tick
		draw_line(Vector2(cx - bar_w * 0.5, bar_y), Vector2(cx + bar_w * 0.5, bar_y), Color(1.0, 0.96, 0.85, 0.55), 1.3, true)
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx, bar_y - 5.5), Vector2(cx + 4.0, bar_y), Vector2(cx, bar_y + 5.5), Vector2(cx - 4.0, bar_y)
		]), style.GOLD)

		# Cardinal labels (N/E/S/W)
		var cardinals := [["北", PI], ["东", -PI * 0.5], ["南", 0.0], ["西", PI * 0.5]]
		for c in cardinals:
			var diff := angle_difference(heading_yaw, float(c[1]))
			if absf(diff) <= PI * 0.48:
				var px := cx - (diff / (PI * 0.48)) * (bar_w * 0.48)
				draw_string(style.serif, Vector2(px - 10, bar_y - 11), str(c[0]), HORIZONTAL_ALIGNMENT_CENTER, 20, 13, Color(1, 0.97, 0.9, 0.62))

		# Island directional diamond pips with name & distance for the most centered islands
		var nearest_ahead: Dictionary = {}
		var best_angle := 0.42
		for m in markers:
			var delta_v: Vector3 = m["pos"] - focus_pos
			var dist := Vector2(delta_v.x, delta_v.z).length()
			var target_yaw := atan2(delta_v.x, delta_v.z)
			var diff := angle_difference(heading_yaw, target_yaw)
			if absf(diff) > PI * 0.52:
				continue
			var px := cx - (diff / (PI * 0.52)) * (bar_w * 0.48)
			var col: Color = m["color"]
			var mid := str(m["id"])
			var collected := mid in collected_stamps
			var is_pending := mid in pending_islands
			var is_tracked := mid == tracked_island_id and not tracked_island_id.is_empty()
			var r := 6.6 if is_tracked else (5.6 if dist < 60.0 else 4.6)
			draw_colored_polygon(PackedVector2Array([
				Vector2(px, bar_y - r), Vector2(px + r * 0.8, bar_y), Vector2(px, bar_y + r), Vector2(px - r * 0.8, bar_y)
			]), col)
			if is_tracked:
				draw_arc(Vector2(px, bar_y), r + 4.2, 0.0, TAU, 20, style.GOLD, 1.8, true)
			elif collected:
				draw_arc(Vector2(px, bar_y), r + 3.2, 0.0, TAU, 18, style.GOLD, 1.2, true)
			if is_pending:
				# Crisp mini envelope icon perched cleanly above pending delivery islands
				var er := Rect2(Vector2(px - 6.5, bar_y - 23.0), Vector2(13.0, 9.0))
				draw_rect(er, Color("fff8e6"))
				draw_rect(er, Color("d4503c") if is_tracked else Color("9e5438"), false, 1.3, true)
				draw_polyline(PackedVector2Array([er.position, Vector2(px, er.position.y + 5.2), Vector2(er.end.x, er.position.y)]), Color("d4503c"), 1.2, true)
			if absf(diff) < best_angle:
				best_angle = absf(diff)
				nearest_ahead = {"name": m["name"], "dist": int(roundf(dist)), "px": px, "pending": is_pending}

		if not nearest_ahead.is_empty():
			var prefix := "✉ " if bool(nearest_ahead.get("pending", false)) else ""
			var label := "%s%s  ·  %dm" % [prefix, nearest_ahead["name"], nearest_ahead["dist"]]
			draw_string(style.serif, Vector2(cx - 160, bar_y + 24), label, HORIZONTAL_ALIGNMENT_CENTER, 320, 16, style.GOLD if bool(nearest_ahead.get("pending", false)) else style.IVORY)

		# Commemorative stamp count & satchel cue tucked cleanly below the top-right F1 hint area
		var badge_txt := "群岛邮票  %d / %d" % [collected_stamps.size(), total_stamps]
		draw_string(style.serif, Vector2(size.x - 224, 86), badge_txt, HORIZONTAL_ALIGNMENT_RIGHT, 172, 17, style.IVORY)
		var bag_txt := "Tab 邮包 (%d 封待送)" % pending_order_count if pending_order_count > 0 else "Tab 集邮册"
		draw_string(style.serif, Vector2(size.x - 224, 108), bag_txt, HORIZONTAL_ALIGNMENT_RIGHT, 172, 14, style.GOLD)

		# Subtle flight control line along bottom when piloting
		if _show_flight_hint and not _flight_hint.is_empty():
			draw_string(style.serif, Vector2(0, size.y - 24), _flight_hint, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color(1, 0.98, 0.92, 0.72))

	# Stamp collected golden toast banner
	if _banner_alpha > 0.005 and not _banner_text.is_empty():
		var by := 98.0
		var bw := 360.0
		draw_texture_rect(style.shade, Rect2(cx - bw * 0.65, by - 36, bw * 1.3, 84), false, Color(1, 1, 1, _banner_alpha * 0.68))
		draw_string(style.headline, Vector2(cx - bw * 0.5, by + 6), _banner_text, HORIZONTAL_ALIGNMENT_CENTER, bw, 22, Color(style.GOLD.r, style.GOLD.g, style.GOLD.b, _banner_alpha))

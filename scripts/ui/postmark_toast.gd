extends Control
class_name PostmarkToast

## Tactile Miyazaki-inspired postmark stamping ceremony overlay.
## Drops a warm rust-red postal ink seal onto a parchment card with a gentle bounce,
## expanding ink ring, and commemorative stamp caption before fading softly away.

const RUST := Color("b04b36")
const GOLD := Color("e6b95c")
const PAPER := Color("fff8e8")
const INK := Color("263f50")

var style: RefCounted
var _title := ""
var _subtitle := ""
var _place := ""
var _color := Color("d95b43")
var _alpha := 0.0
var _stamp_scale := 1.0
var _ring_progress := 0.0
var _tween: Tween

func _init(theme_data: RefCounted) -> void:
	style = theme_data
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func celebrate(stamp_title: String, subtitle: String, place_name: String, accent_hex: String = "d95b43") -> void:
	_title = stamp_title
	_subtitle = subtitle
	_place = place_name
	_color = Color(accent_hex)
	if _tween:
		_tween.kill()
	_alpha = 0.0
	_stamp_scale = 1.95
	_ring_progress = 0.0
	show()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_method(func(a: float): _alpha = a; queue_redraw(), 0.0, 1.0, 0.22)
	_tween.tween_method(func(sc: float): _stamp_scale = sc; queue_redraw(), 1.95, 1.0, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_method(func(rp: float): _ring_progress = rp; queue_redraw(), 0.0, 1.0, 0.55).set_delay(0.16)
	_tween.chain().tween_interval(2.5)
	_tween.chain().tween_method(func(a: float): _alpha = a; queue_redraw(), 1.0, 0.0, 0.50)
	_tween.chain().tween_callback(hide)

func _draw() -> void:
	if _alpha <= 0.005:
		return
	var cx := size.x * 0.5
	var cy := 136.0
	var card_w := 396.0
	var card_h := 94.0
	var card := Rect2(cx - card_w * 0.5, cy - card_h * 0.5, card_w, card_h)

	# Soft backdrop shadow & parchment slip
	draw_texture_rect(style.shade, card.grow(28), false, Color(1, 1, 1, _alpha * 0.58))
	var bg := Color(PAPER.r, PAPER.g, PAPER.b, _alpha * 0.96)
	var border := Color(GOLD.r, GOLD.g, GOLD.b, _alpha * 0.88)
	draw_rect(card, bg)
	draw_rect(card, border, false, 2.0, true)
	draw_rect(card.grow(-5.0), Color(_color.r, _color.g, _color.b, _alpha * 0.38), false, 1.2, true)

	# Left stamped circular postmark seal with punch-in scale & expanding ink ripple
	var seal_c := Vector2(card.position.x + 56.0, cy)
	if _ring_progress > 0.01 and _ring_progress < 0.99:
		var rr := lerpf(24.0, 48.0, _ring_progress)
		var ra := (1.0 - _ring_progress) * _alpha * 0.52
		draw_arc(seal_c, rr, 0.0, TAU, 36, Color(RUST.r, RUST.g, RUST.b, ra), 1.8, true)

	draw_set_transform(seal_c, -0.18, Vector2.ONE * _stamp_scale)
	var rust_a := Color(RUST.r, RUST.g, RUST.b, _alpha * 0.94)
	draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 42, rust_a, 2.4, true)
	draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 42, Color(RUST.r, RUST.g, RUST.b, _alpha * 0.55), 1.0, true)
	draw_line(Vector2(-25, -9), Vector2(25, -9), rust_a, 1.3, true)
	draw_line(Vector2(-25, 9), Vector2(25, 9), rust_a, 1.3, true)
	draw_string(style.headline, Vector2(-28, 5), _title.left(4), HORIZONTAL_ALIGNMENT_CENTER, 56, 12, rust_a)
	draw_string(style.serif, Vector2(-24, -12), _place.left(4), HORIZONTAL_ALIGNMENT_CENTER, 48, 9, rust_a)
	draw_set_transform(Vector2.ZERO)

	# Right side text: title & subtitle
	var tx := card.position.x + 106.0
	var tw := card_w - 122.0
	draw_string(style.headline, Vector2(tx, cy - 6.0), _title, HORIZONTAL_ALIGNMENT_LEFT, tw, 23, Color(INK.r, INK.g, INK.b, _alpha))
	draw_string(style.serif, Vector2(tx, cy + 22.0), _subtitle, HORIZONTAL_ALIGNMENT_LEFT, tw, 15, Color(RUST.r, RUST.g, RUST.b, _alpha * 0.92))

extends ColorRect
class_name CloudGateTransition

## Sky-inspired (光·遇) luminous cloud-gate transition overlay.
## Attached directly to Overlay/Daylight so existing tests inspecting `color.a`
## continue to work seamlessly while players experience a smooth, 60fps
## flowing cloud veil with a breathing diamond wing-mail emblem and radial cloud parting.

const SHADER := preload("res://shaders/cloud_transition.gdshader")
const FALLBACK_WHISPERS := [
	"晨风正穿过云海",
	"白帆起风，信纸微暖",
	"群岛在晨光里醒来",
]

var _mat: ShaderMaterial
var _emblem: Control
var _time := 0.0
var _load_ratio := 0.0
var _display_ratio := 0.0
var _reveal := 0.0
var _emblem_alpha := 0.0
var _active := false
var _whisper := ""
var _font := SystemFont.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font.font_names = PackedStringArray(["LXGW WenKai", "Songti SC", "STSong", "Noto Serif SC", "Heiti SC"])
	_font.font_weight = 500
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	material = _mat

	_emblem = _EmblemLayer.new(self)
	_emblem.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_emblem)
	_pick_whisper()
	_sync_shader()
	visible = color.a > 0.001

func _pick_whisper() -> void:
	var pool: Array = FALLBACK_WHISPERS
	if ResourceLoader.exists("res://scripts/story/archipelago_copy.gd"):
		var copy = load("res://scripts/story/archipelago_copy.gd")
		if copy and "TRANSITION_WHISPERS" in copy and not copy.TRANSITION_WHISPERS.is_empty():
			pool = copy.TRANSITION_WHISPERS
	var idx := Time.get_ticks_msec() % pool.size()
	_whisper = str(pool[idx])

func begin_cloud_gate() -> void:
	_active = true
	visible = true
	_reveal = 0.0
	_load_ratio = 0.05
	_display_ratio = 0.05
	_pick_whisper()
	_sync_shader()

func set_load_progress(ratio: float) -> void:
	_load_ratio = clampf(ratio, _load_ratio, 1.0)

func set_reveal(value: float) -> void:
	_reveal = clampf(value, 0.0, 1.0)
	_sync_shader()

func set_emblem_alpha(value: float) -> void:
	_emblem_alpha = clampf(value, 0.0, 1.0)
	if _emblem:
		_emblem.queue_redraw()

func _process(delta: float) -> void:
	if not _active and color.a <= 0.001:
		if visible:
			visible = false
		return
	if not visible:
		visible = true
	_time += minf(delta, 0.05)
	_display_ratio = lerpf(_display_ratio, _load_ratio, 1.0 - exp(-6.5 * delta))
	_sync_shader()
	if _emblem and _reveal < 0.46 and (_emblem_alpha > 0.002 or color.a > 0.35):
		_emblem.queue_redraw()

func _sync_shader() -> void:
	if not _mat:
		return
	var aspect := Vector2(maxf(size.x / maxf(size.y, 1.0), 0.5), 1.0)
	_mat.set_shader_parameter("u_time", _time)
	_mat.set_shader_parameter("u_reveal", _reveal)
	_mat.set_shader_parameter("u_load_ratio", _display_ratio)
	_mat.set_shader_parameter("u_aspect", aspect)


class _EmblemLayer extends Control:
	var host: CloudGateTransition

	func _init(owner_gate: CloudGateTransition) -> void:
		host = owner_gate

	func _draw() -> void:
		var a := host._emblem_alpha * clampf(host.color.a * 1.15, 0.0, 1.0) * (1.0 - smoothstep(0.0, 0.45, host._reveal))
		if a <= 0.005:
			return
		var center := size * Vector2(0.5, 0.475)
		var sc := clampf(minf(size.x / 1280.0, size.y / 720.0), 0.72, 1.35)
		var t := host._time
		var p := host._display_ratio
		var breath := 0.5 + 0.5 * sin(t * 2.6)
		var gold := Color(0.76, 0.58, 0.27, a)
		var gold_soft := Color(0.84, 0.69, 0.40, a * 0.46)
		var ink := Color(0.24, 0.32, 0.43, a * 0.82)
		var glow_col := Color(1.0, 0.96, 0.80, a * (0.28 + 0.14 * breath))

		# Soft luminous aura behind emblem (Sky-style diamond star glow)
		for k in range(3):
			var r := (48.0 + k * 24.0 + breath * 8.0) * sc
			draw_circle(center, r, Color(glow_col.r, glow_col.g, glow_col.b, glow_col.a * (0.48 - k * 0.14)))

		# Outer rotating postal orbit ring (dashed + progress arc)
		var ring_r := 56.0 * sc
		var rot := t * 0.32
		for i in 36:
			var ang := rot + float(i) * TAU / 36.0
			var dot_r := (1.45 if i % 3 == 0 else 0.9) * sc
			draw_circle(center + Vector2.RIGHT.rotated(ang) * ring_r, dot_r, gold_soft, true, -1, true)
		draw_arc(center, ring_r + 7.5 * sc, -PI * 0.5, -PI * 0.5 + TAU * clampf(p, 0.08, 1.0), 56, Color(gold.r, gold.g, gold.b, a * 0.72), 1.6 * sc, true)

		# 4 Sky-style cardinal diamond stars lighting up as world slices complete
		for idx in 4:
			var ang := -PI * 0.5 + float(idx) * PI * 0.5 + rot * 0.35
			var lit := smoothstep(float(idx) * 0.22, float(idx) * 0.22 + 0.22, p)
			var pos := center + Vector2.RIGHT.rotated(ang) * (ring_r + 7.5 * sc)
			var d := (4.8 + 2.4 * lit + 0.9 * breath * lit) * sc
			var col := Color(0.88, 0.68, 0.30, a * (0.28 + 0.72 * lit))
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(0, -d),
				pos + Vector2(d * 0.72, 0),
				pos + Vector2(0, d),
				pos + Vector2(-d * 0.72, 0),
			]), col)

		# Central luminous diamond + flying winged letter silhouette
		var dia := (21.0 + 1.8 * breath) * sc
		draw_polyline(PackedVector2Array([
			center + Vector2(0, -dia * 1.32),
			center + Vector2(dia, 0),
			center + Vector2(0, dia * 1.32),
			center + Vector2(-dia, 0),
			center + Vector2(0, -dia * 1.32),
		]), Color(gold.r, gold.g, gold.b, a * 0.85), 1.6 * sc, true)

		# Delicate soaring paper-plane / wing-mail silhouette gliding inside diamond
		var bob := sin(t * 3.1) * 2.6 * sc
		var tilt := sin(t * 2.2) * 0.06
		var wing_c := center + Vector2(0, bob)
		var flap := sin(t * 4.4) * 3.2 * sc
		var nose := wing_c + Vector2(18.0 * sc, -3.0 * sc).rotated(tilt)
		var tail := wing_c + Vector2(-13.0 * sc, 5.0 * sc).rotated(tilt)
		var top_wing := wing_c + Vector2(-8.0 * sc, -13.0 * sc - flap).rotated(tilt)
		var bot_wing := wing_c + Vector2(-3.0 * sc, 11.0 * sc + flap * 0.4).rotated(tilt)
		var fold_mid := wing_c + Vector2(-2.0 * sc, 1.5 * sc).rotated(tilt)
		draw_colored_polygon(PackedVector2Array([nose, top_wing, fold_mid]), Color(1.0, 0.99, 0.95, a * 0.96))
		draw_colored_polygon(PackedVector2Array([nose, fold_mid, bot_wing]), Color(0.95, 0.88, 0.73, a * 0.92))
		draw_polyline(PackedVector2Array([nose, top_wing, tail, fold_mid, nose, bot_wing, tail]), Color(gold.r, gold.g, gold.b, a * 0.95), 1.5 * sc, true)

		# Whisper line softly floating below the emblem
		if not host._whisper.is_empty():
			var font_px := int(roundf(18.0 * sc))
			var text_pos := Vector2(0.0, center.y + 104.0 * sc)
			draw_string(host._font, text_pos, host._whisper, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_px, ink)

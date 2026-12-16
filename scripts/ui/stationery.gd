extends RefCounted
## Shared type and feathered ink for the exploration HUD and reading view.
const IVORY := Color("fff9e9")
const GOLD := Color("ffe2a1")
const INK := Color("263f50")
var serif := SystemFont.new()
var headline := SystemFont.new()
var shade := GradientTexture2D.new()

func _init() -> void:
	var fallback := SystemFont.new()
	fallback.font_names = PackedStringArray(["Heiti SC", "Microsoft YaHei", "Noto Sans CJK SC", "WenQuanYi Zen Hei"])
	for font in [serif, headline]:
		font.font_names = PackedStringArray(["Noto Serif SC", "Songti SC", "STSong", "SimSun", "Noto Serif CJK SC"])
		font.fallbacks = [fallback]
	headline.font_weight = 700
	shade.gradient = Gradient.new()
	shade.gradient.offsets = PackedFloat32Array([0, 0.42, 1])
	shade.gradient.colors = PackedColorArray([Color("102536c9"), Color("172b3c92"), Color("172b3c00")])
	shade.fill = GradientTexture2D.FILL_RADIAL
	shade.fill_from = Vector2(0.5, 0.5)
	shade.fill_to = Vector2(1.0, 0.5)
	shade.width = 256
	shade.height = 128

func label(px: int, bold := false) -> Label:
	var node := Label.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_override("font", headline if bold else serif)
	node.add_theme_font_size_override("font_size", px)
	node.add_theme_color_override("font_color", IVORY)
	node.add_theme_color_override("font_shadow_color", Color("102434ab"))
	node.add_theme_constant_override("shadow_offset_y", 2)
	node.add_theme_constant_override("shadow_outline_size", 3)
	return node

extends Node3D
class_name AirshipKeepsakes

## 7 handcrafted Miyazaki travel keepsakes mounted around the Cloud White (白云号) gondola.
## Each memento unlocks automatically as the postman collects its island's commemorative stamp
## (loaded from save on boot and revealed live upon stamp earning), animating with flight wind
## and glowing warmly at dusk/night without any OmniLight3D.

const TOON_SHADER_PATH := "res://shaders/ghibli_toon.gdshader"

const ISLAND_ORDER: Array[String] = [
	"meadow",
	"windmill",
	"forest",
	"lighthouse",
	"terraces",
	"hotspring",
	"observatory",
]

var _nodes: Dictionary = {} # island_id -> Node3D
var _unlocked: Dictionary = {} # island_id -> bool

# Animated sub-parts
var _windbell_swing: Node3D
var _pinwheel_rotor: Node3D
var _onsen_swing: Node3D
var _astrolabe_outer: Node3D
var _astrolabe_inner: Node3D
var _glow_mats: Array[Dictionary] = [] # {mat: StandardMaterial3D, day: Color, night: Color}
var _time: float = 0.0

func setup() -> void:
	name = "AirshipKeepsakes"
	var toon := load(TOON_SHADER_PATH) as Shader
	_build_meadow_windbell(toon)
	_build_windmill_pinwheel(toon)
	_build_forest_garland(toon)
	_build_lighthouse_charm(toon)
	_build_terraces_wheat(toon)
	_build_hotspring_lantern(toon)
	_build_observatory_astrolabe(toon)
	sync_stamps([])

func sync_stamps(collected_stamps: Array) -> void:
	var lookup := {}
	for s in collected_stamps:
		lookup[str(s)] = true
	for id in ISLAND_ORDER:
		var has_it: bool = lookup.has(id)
		_unlocked[id] = has_it
		if _nodes.has(id):
			var n: Node3D = _nodes[id]
			n.visible = has_it

func unlock_keepsake(island_id: String) -> bool:
	if not _nodes.has(island_id):
		return false
	var was_unlocked: bool = bool(_unlocked.get(island_id, false))
	_unlocked[island_id] = true
	var n: Node3D = _nodes[island_id]
	n.visible = true
	if not was_unlocked and is_inside_tree():
		n.scale = Vector3.ONE * 0.01
		var tw := create_tween()
		tw.tween_property(n, "scale", Vector3.ONE * 1.12, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(n, "scale", Vector3.ONE, 0.16)
	return not was_unlocked

func get_unlocked_keepsakes() -> Array[String]:
	var out: Array[String] = []
	for id in ISLAND_ORDER:
		if bool(_unlocked.get(id, false)):
			out.append(id)
	return out

func tick(delta: float, airspeed: float, hour: float) -> void:
	var dt := clampf(delta, 0.0, 0.1)
	_time += dt
	var spd_ratio := clampf(absf(airspeed) / 14.5, 0.0, 1.2)

	if is_instance_valid(_windbell_swing):
		var sway_amp := lerpf(0.09, 0.34, spd_ratio)
		var trail_back := lerpf(0.04, 0.42, spd_ratio)
		_windbell_swing.rotation.x = trail_back + sin(_time * (2.6 + spd_ratio * 2.4)) * sway_amp
		_windbell_swing.rotation.z = cos(_time * (2.1 + spd_ratio * 1.8)) * (sway_amp * 0.72)

	if is_instance_valid(_pinwheel_rotor):
		var spin := lerpf(1.8, 12.5, spd_ratio)
		_pinwheel_rotor.rotation.z = wrapf(_pinwheel_rotor.rotation.z - spin * dt, -PI, PI)

	if is_instance_valid(_onsen_swing):
		var sway_l := lerpf(0.07, 0.26, spd_ratio)
		var trail_l := lerpf(0.03, 0.32, spd_ratio)
		_onsen_swing.rotation.x = trail_l + sin(_time * (2.2 + spd_ratio * 2.0) + 1.1) * sway_l
		_onsen_swing.rotation.z = cos(_time * 1.9 + 0.7) * (sway_l * 0.65)

	if is_instance_valid(_astrolabe_outer):
		_astrolabe_outer.rotation.y = wrapf(_astrolabe_outer.rotation.y + dt * 0.75, -PI, PI)
	if is_instance_valid(_astrolabe_inner):
		_astrolabe_inner.rotation.x = wrapf(_astrolabe_inner.rotation.x + dt * 1.15, -PI, PI)
		_astrolabe_inner.rotation.z = wrapf(_astrolabe_inner.rotation.z - dt * 0.55, -PI, PI)

	# Warm night glow on lighthouse bead, onsen paper lantern, and starlight crystal
	var dusk := smoothstep(16.6, 19.4, hour)
	var pre_dawn := 1.0 - smoothstep(5.4, 7.2, hour)
	var night := maxf(dusk, pre_dawn)
	for g in _glow_mats:
		var m: StandardMaterial3D = g["mat"]
		var day_c: Color = g["day"]
		var night_c: Color = g["night"]
		m.albedo_color = day_c.lerp(night_c, night)

# --- 7 Individual Island Travel Keepsakes ---

func _build_meadow_windbell(toon: Shader) -> void:
	# 1. Windbell Meadow: Celadon glass furin windbell + red-and-cream wish strip on starboard stern eave
	var root := _make_root("meadow", "Keepsake_MeadowWindbell", Vector3(0.84, -1.42, -0.78))
	var cord := _toon(toon, Color("d8b25a"))
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.68, 0.92, 0.98, 0.72)
	glass.roughness = 0.15
	var strip_col := _toon(toon, Color("fff3dc"))
	var strip_accent := _toon(toon, Color("df5847"))

	_windbell_swing = Node3D.new()
	_windbell_swing.name = "WindbellSwing"
	root.add_child(_windbell_swing)

	_mesh(_windbell_swing, _cyl(0.010, 0.010, 0.14, 6), cord, Vector3(0.0, -0.07, 0.0))
	_mesh(_windbell_swing, _sph(0.092, 0.16, 14), glass, Vector3(0.0, -0.18, 0.0))
	_mesh(_windbell_swing, _cyl(0.095, 0.095, 0.022, 14), strip_accent, Vector3(0.0, -0.23, 0.0))
	_mesh(_windbell_swing, _sph(0.024, 0.048, 8), cord, Vector3(0.0, -0.25, 0.0))
	_mesh(_windbell_swing, _cyl(0.008, 0.008, 0.14, 6), cord, Vector3(0.0, -0.32, 0.0))
	_mesh(_windbell_swing, _box(Vector3(0.088, 0.24, 0.010)), strip_col, Vector3(0.0, -0.49, 0.0))
	_mesh(_windbell_swing, _box(Vector3(0.090, 0.042, 0.012)), strip_accent, Vector3(0.0, -0.58, 0.0))

func _build_windmill_pinwheel(toon: Shader) -> void:
	# 2. Farwind Windmill: Spinning 4-blade wooden pinwheel weathervane on starboard stern railing
	var root := _make_root("windmill", "Keepsake_WindmillPinwheel", Vector3(1.24, -2.52, -1.78))
	var wood := _toon(toon, Color("8f5d38"))
	var brass := _toon(toon, Color("e2b959"))
	var sail_cream := _toon(toon, Color("fff3db"))
	var sail_red := _toon(toon, Color("d85340"))

	_mesh(root, _cyl(0.024, 0.030, 0.42, 8), wood, Vector3(0.0, 0.21, 0.0))
	_mesh(root, _sph(0.042, 0.084, 8), brass, Vector3(0.0, 0.43, 0.0))
	_mesh(root, _cyl(0.020, 0.020, 0.16, 8), brass, Vector3(0.0, 0.43, -0.06), Vector3(90.0, 0.0, 0.0))

	_pinwheel_rotor = Node3D.new()
	_pinwheel_rotor.name = "PinwheelRotor"
	_pinwheel_rotor.position = Vector3(0.0, 0.43, 0.06)
	root.add_child(_pinwheel_rotor)
	_mesh(_pinwheel_rotor, _sph(0.036, 0.072, 8), sail_red, Vector3.ZERO)
	for i in range(4):
		var arm := Node3D.new()
		arm.rotation.z = float(i) * PI * 0.5
		_pinwheel_rotor.add_child(arm)
		_mesh(arm, _box(Vector3(0.022, 0.25, 0.014)), wood, Vector3(0.0, 0.13, 0.0))
		_mesh(arm, _box(Vector3(0.095, 0.18, 0.010)), sail_cream if i % 2 == 0 else sail_red, Vector3(0.042, 0.16, 0.008), Vector3(0.0, 14.0, 0.0))

func _build_forest_garland(toon: Shader) -> void:
	# 3. Emerald Forest: Evergreen fern & pinecone garland arching gently above the cabin doorway
	var root := _make_root("forest", "Keepsake_ForestGarland", Vector3(0.0, -1.02, -0.70))
	var pine_dark := _toon(toon, Color("3c7848"))
	var pine_light := _toon(toon, Color("66a856"))
	var cone := _toon(toon, Color("8a5532"))
	var blossom := _toon(toon, Color("fff3d4"))
	var ribbon := _toon(toon, Color("d85340"))

	for i in range(9):
		var u := (float(i) / 8.0) * 2.0 - 1.0 # -1 .. +1
		var x := u * 0.58
		var y := -u * u * 0.18
		var ang := -u * 26.0
		_mesh(root, _sph(0.092, 0.13, 10), pine_dark if i % 2 == 0 else pine_light, Vector3(x, y, 0.0), Vector3(0.0, 0.0, ang))
		if i == 1 or i == 4 or i == 7:
			_mesh(root, _cyl(0.026, 0.044, 0.10, 8), cone, Vector3(x, y - 0.04, -0.05), Vector3(18.0, 0.0, ang))
		if i == 2 or i == 6:
			_mesh(root, _sph(0.034, 0.048, 8), blossom, Vector3(x, y + 0.02, -0.06))
	# Small crimson ribbon bow at crown of garland
	_mesh(root, _box(Vector3(0.14, 0.055, 0.045)), ribbon, Vector3(0.0, 0.04, -0.06))

func _build_lighthouse_charm(toon: Shader) -> void:
	# 4. Sunlit Tide Lighthouse: Miniature red-and-white beacon + glass fishing float on port stern rail
	var root := _make_root("lighthouse", "Keepsake_LighthouseCharm", Vector3(-1.24, -2.54, -1.72))
	var white := _toon(toon, Color("f6f1e4"))
	var red := _toon(toon, Color("d8523e"))
	var brass := _toon(toon, Color("e2b959"))
	var float_glass := _toon(toon, Color("5ebad0"))
	var rope := _toon(toon, Color("caa974"))

	# Small wooden rail shelf bracket
	_mesh(root, _box(Vector3(0.32, 0.045, 0.24)), _toon(toon, Color("8a5937")), Vector3(0.0, 0.0, 0.0))
	# Miniature striped lighthouse beacon
	_mesh(root, _cyl(0.052, 0.072, 0.12, 10), white, Vector3(-0.05, 0.08, 0.0))
	_mesh(root, _cyl(0.044, 0.052, 0.11, 10), red, Vector3(-0.05, 0.19, 0.0))
	_mesh(root, _cyl(0.038, 0.044, 0.08, 10), white, Vector3(-0.05, 0.28, 0.0))
	var beacon_mat := _make_glow(Color("fff0b4"), Color("ffdb72") * 1.45)
	var bead := _mesh(root, _sph(0.038, 0.074, 10), beacon_mat, Vector3(-0.05, 0.35, 0.0))
	bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh(root, _cyl(0.012, 0.056, 0.07, 10), red, Vector3(-0.05, 0.41, 0.0))
	# Sea-blue glass fishing float tucked beside it
	_mesh(root, _sph(0.072, 0.144, 12), float_glass, Vector3(0.08, 0.09, 0.02))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.064
	ring.outer_radius = 0.078
	ring.rings = 12
	ring.ring_segments = 6
	_mesh(root, ring, rope, Vector3(0.08, 0.09, 0.02), Vector3(32.0, 20.0, 0.0))
	_mesh(root, _cyl(0.018, 0.022, 0.05, 8), brass, Vector3(-0.05, 0.45, 0.0))

func _build_terraces_wheat(toon: Shader) -> void:
	# 5. Golden Terraces: Tied golden wheat harvest sheaf resting beside the port cabin bulkhead
	var root := _make_root("terraces", "Keepsake_TerracesWheat", Vector3(-0.92, -2.96, -1.04))
	var stalk := _toon(toon, Color("dca845"))
	var ear := _toon(toon, Color("f4cc62"))
	var ribbon := _toon(toon, Color("d4493b"))

	root.rotation_degrees = Vector3(-8.0, 16.0, 10.0)
	for i in range(9):
		var a := float(i) * TAU / 9.0
		var r := 0.045 if i > 0 else 0.0
		var bx := cos(a) * r
		var bz := sin(a) * r
		var tilt_x := sin(a) * 9.0
		var tilt_z := -cos(a) * 9.0
		_mesh(root, _cyl(0.018, 0.022, 0.56, 6), stalk, Vector3(bx, 0.28, bz), Vector3(tilt_x, 0.0, tilt_z))
		_mesh(root, _sph(0.036, 0.14, 8), ear, Vector3(bx * 1.9, 0.58, bz * 1.9), Vector3(tilt_x * 1.2, 0.0, tilt_z * 1.2))
	# Tied crimson ribbon cinch around waist of the wheat sheaf
	_mesh(root, _cyl(0.082, 0.084, 0.062, 12), ribbon, Vector3(0.0, 0.26, 0.0))
	_mesh(root, _box(Vector3(0.11, 0.045, 0.04)), ribbon, Vector3(0.0, 0.26, -0.09))

func _build_hotspring_lantern(toon: Shader) -> void:
	# 6. Cloud Hotspring: Warm vermilion Japanese paper lantern hanging from port stern eave
	var root := _make_root("hotspring", "Keepsake_HotspringLantern", Vector3(-0.84, -1.42, -0.78))
	var wood := _toon(toon, Color("3c3330"))
	var gold := _toon(toon, Color("e6bc5a"))
	var red_band := _toon(toon, Color("c84336"))

	_onsen_swing = Node3D.new()
	_onsen_swing.name = "OnsenLanternSwing"
	root.add_child(_onsen_swing)

	_mesh(_onsen_swing, _cyl(0.010, 0.010, 0.12, 6), gold, Vector3(0.0, -0.06, 0.0))
	_mesh(_onsen_swing, _cyl(0.068, 0.078, 0.036, 12), wood, Vector3(0.0, -0.14, 0.0))
	var body_mat := _make_glow(Color("f46a52"), Color("ff9e66") * 1.38)
	var body := _mesh(_onsen_swing, _sph(0.115, 0.28, 14), body_mat, Vector3(0.0, -0.28, 0.0))
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Cream center sash & lacquer caps
	var belly_mat := _make_glow(Color("fff0d4"), Color("ffe5a8") * 1.42)
	var belly := _mesh(_onsen_swing, _cyl(0.116, 0.116, 0.085, 14), belly_mat, Vector3(0.0, -0.28, 0.0))
	belly.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh(_onsen_swing, _cyl(0.072, 0.062, 0.036, 12), wood, Vector3(0.0, -0.42, 0.0))
	_mesh(_onsen_swing, _cyl(0.014, 0.024, 0.14, 8), red_band, Vector3(0.0, -0.50, 0.0))

func _build_observatory_astrolabe(toon: Shader) -> void:
	# 7. Starlight Observatory: Miniature spinning brass armillary sphere mounted on cabin roof ridge
	var root := _make_root("observatory", "Keepsake_ObservatoryAstrolabe", Vector3(0.0, -0.24, 0.22))
	var brass := _toon(toon, Color("e6bf5e"))
	var marble := _toon(toon, Color("eae5d8"))

	_mesh(root, _cyl(0.10, 0.14, 0.10, 10), marble, Vector3(0.0, 0.05, 0.0))
	_mesh(root, _cyl(0.034, 0.048, 0.22, 8), brass, Vector3(0.0, 0.20, 0.0))

	_astrolabe_outer = Node3D.new()
	_astrolabe_outer.name = "MiniAstrolabeOuter"
	_astrolabe_outer.position = Vector3(0.0, 0.56, 0.0)
	root.add_child(_astrolabe_outer)

	var ring1 := TorusMesh.new()
	ring1.inner_radius = 0.25
	ring1.outer_radius = 0.29
	ring1.rings = 20
	ring1.ring_segments = 8
	_mesh(_astrolabe_outer, ring1, brass, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
	_mesh(_astrolabe_outer, ring1, brass, Vector3.ZERO, Vector3(0.0, 0.0, 24.0))

	_astrolabe_inner = Node3D.new()
	_astrolabe_inner.name = "MiniAstrolabeInner"
	_astrolabe_outer.add_child(_astrolabe_inner)
	var ring2 := TorusMesh.new()
	ring2.inner_radius = 0.16
	ring2.outer_radius = 0.195
	ring2.rings = 16
	ring2.ring_segments = 8
	_mesh(_astrolabe_inner, ring2, brass, Vector3.ZERO, Vector3(45.0, 30.0, 0.0))

	var crystal_mat := _make_glow(Color("a8e2ff"), Color("c6f0ff") * 1.45)
	var core := _mesh(_astrolabe_inner, _sph(0.072, 0.15, 10), crystal_mat, Vector3.ZERO)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# --- Helpers ---

func _make_root(id: String, node_name: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	n.visible = false
	add_child(n)
	_nodes[id] = n
	return n

func _make_glow(day_col: Color, night_col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = day_col
	_glow_mats.append({"mat": m, "day": day_col, "night": night_col})
	return m

static func _toon(toon: Shader, col: Color) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = toon
	sm.set_shader_parameter("albedo_color", col)
	sm.set_shader_parameter("shadow_tint", Color(0.56, 0.72, 0.88))
	sm.set_shader_parameter("shadow_strength", 0.42)
	sm.set_shader_parameter("shade_threshold", 0.04)
	sm.set_shader_parameter("shade_softness", 0.20)
	sm.set_shader_parameter("rim_amount", 0.28)
	return sm

static func _mesh(parent: Node3D, m: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

static func _cyl(top_r: float, bot_r: float, h: float, segs: int = 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = h
	c.radial_segments = segs
	return c

static func _sph(r: float, h: float = -1.0, segs: int = 12) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h if h > 0.0 else r * 2.0
	s.radial_segments = segs
	s.rings = 8
	return s

static func _box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b

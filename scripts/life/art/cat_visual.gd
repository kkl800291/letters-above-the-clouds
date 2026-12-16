extends Node3D
class_name CatVisual

## Hand-crafted Miyazaki ginger tabby post-office cat ("小橘") with red postal-ribbon
## collar & brass bell, twitching ears, curling tail, curious head-tracking, happy ^ ^
## squint eyes, joyful stretch/hop on pet, and floating heart/sparkle particles.
## Local orientation: faces +Z, paws planted cleanly at y = 0.0, no blob double-shadow.

const TOON_SHADER_PATH := "res://shaders/ghibli_toon.gdshader"
const CAT_GLB_PATH := "res://assets/models/animals/ginger_cat.glb"
const CAT_GLB_HEIGHT := 0.44
const CAT_GLB_YAW_DEG := -90.0

const HEART_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
<path d="M32 54 C28 50 10 38 10 23 C10 14 17 8 24 8 C28.5 8 31 10.8 32 13.2 C33 10.8 35.5 8 40 8 C47 8 54 14 54 23 C54 38 36 50 32 54 Z" fill="#ff7a8a" stroke="#fff6ea" stroke-width="3.5" stroke-linejoin="round"/>
<ellipse cx="22" cy="20" rx="4.2" ry="2.6" transform="rotate(-28 22 20)" fill="#ffd8de" opacity="0.88"/>
</svg>"""

const SPARK_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
<path d="M32 6 L37 25 L56 32 L37 39 L32 58 L27 39 L8 32 L27 25 Z" fill="#ffe16d" stroke="#fff9e2" stroke-width="2.5" stroke-linejoin="round"/>
</svg>"""

static var _heart_tex: ImageTexture
static var _spark_tex: ImageTexture

var _using_glb: bool = false
var _glb_model: Node3D
var _body_pivot := Node3D.new()
var _head_pivot: Node3D
var _ear_l: Node3D
var _ear_r: Node3D
var _tail_base: Node3D
var _tail_tip: Node3D
var _open_eyes: Node3D
var _happy_eyes: Node3D
var _legs: Array[Node3D] = []

var _walk_phase: float = 0.0
var _pet_timer: float = 0.0
var _pet_duration: float = 1.65
var _ear_flick: float = 0.0
var _ear_timer: float = 2.0
var _head_yaw: float = 0.0
var _head_pitch: float = 0.0
var _particles: Array[Dictionary] = []

static func ensure_particle_textures() -> void:
	if not _heart_tex:
		var hi := Image.new()
		hi.load_svg_from_string(HEART_SVG)
		hi.generate_mipmaps()
		_heart_tex = ImageTexture.create_from_image(hi)
	if not _spark_tex:
		var si := Image.new()
		si.load_svg_from_string(SPARK_SVG)
		si.generate_mipmaps()
		_spark_tex = ImageTexture.create_from_image(si)

static func spawn_affection_burst(parent: Node3D, particles: Array[Dictionary], origin: Vector3) -> void:
	ensure_particle_textures()
	for i in range(6):
		var sp := Sprite3D.new()
		var is_heart := i % 2 == 0
		sp.texture = _heart_tex if is_heart else _spark_tex
		sp.pixel_size = 0.0046 if is_heart else 0.0038
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.no_depth_test = false
		sp.shaded = false
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang := float(i) * TAU / 6.0 + 0.3
		sp.position = origin + Vector3(cos(ang) * 0.14, 0.04 * float(i % 2), sin(ang) * 0.14)
		parent.add_child(sp)
		particles.append({
			"node": sp,
			"vel": Vector3(cos(ang) * 0.24, 0.72 + float(i % 3) * 0.15, sin(ang) * 0.24),
			"age": 0.0,
			"life": 1.15 + float(i % 2) * 0.22,
			"base_scale": 0.92 if is_heart else 0.84,
		})

static func tick_particles(particles: Array[Dictionary], delta: float) -> void:
	var idx := particles.size() - 1
	while idx >= 0:
		var p: Dictionary = particles[idx]
		p["age"] = float(p["age"]) + delta
		var sp: Sprite3D = p["node"]
		var life := float(p["life"])
		if not is_instance_valid(sp) or float(p["age"]) >= life:
			if is_instance_valid(sp):
				sp.queue_free()
			particles.remove_at(idx)
		else:
			var t := float(p["age"]) / life
			var vel: Vector3 = p["vel"]
			sp.position += vel * delta
			p["vel"] = vel * (1.0 - minf(1.0, delta * 1.4)) + Vector3(0.0, 0.16 * delta, 0.0)
			var sc := float(p["base_scale"]) * smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.68, 1.0, t))
			sp.scale = Vector3.ONE * maxf(0.01, sc)
			sp.modulate.a = 1.0 - smoothstep(0.65, 1.0, t)
		idx -= 1

func setup() -> void:
	ensure_particle_textures()
	_body_pivot.name = "CatBodyPivot"
	add_child(_body_pivot)

	if ResourceLoader.exists(CAT_GLB_PATH):
		var glb := ModelStyleHelper.instantiate_styled_glb(CAT_GLB_PATH, CAT_GLB_HEIGHT, Color(0.54, 0.68, 0.84))
		if glb:
			_using_glb = true
			glb.name = "GingerCatModel"
			glb.rotation_degrees.y = CAT_GLB_YAW_DEG
			_body_pivot.position = Vector3.ZERO
			_body_pivot.add_child(glb)
			_glb_model = glb
			return

	_using_glb = false
	_head_pivot = Node3D.new()
	_ear_l = Node3D.new()
	_ear_r = Node3D.new()
	_tail_base = Node3D.new()
	_tail_tip = Node3D.new()
	var toon := load(TOON_SHADER_PATH) as Shader
	var ginger := _toon(toon, Color("e68c44"))
	var stripe := _toon(toon, Color("ba5f26"))
	var cream := _toon(toon, Color("fff3dc"))
	var pink := _toon(toon, Color("f39ba0"))
	var eye_m := _toon(toon, Color("262020"))
	var shine_m := _toon(toon, Color("fffdf8"))
	var collar_m := _toon(toon, Color("d4493b"))
	var bell_m := _toon(toon, Color("f0c659"))

	_body_pivot.position = Vector3(0.0, 0.19, 0.0)

	# Plump warm ginger torso + cream chest/belly + caramel tabby back stripes
	_mesh(_body_pivot, _sph(0.145, 0.36, 16), ginger, Vector3(0.0, 0.03, 0.0), Vector3(90.0, 0.0, 0.0))
	_mesh(_body_pivot, _sph(0.115, 0.26, 14), cream, Vector3(0.0, -0.015, 0.07), Vector3(84.0, 0.0, 0.0))
	for sz in [-0.06, 0.01, 0.07]:
		_mesh(_body_pivot, _box(Vector3(0.19, 0.025, 0.035)), stripe, Vector3(0.0, 0.155, sz))

	# Red postal ribbon collar & little brass bell
	_mesh(_body_pivot, _cyl(0.095, 0.105, 0.032, 14), collar_m, Vector3(0.0, 0.08, 0.16), Vector3(26.0, 0.0, 0.0))
	_mesh(_body_pivot, _sph(0.024, 0.048, 10), bell_m, Vector3(0.0, 0.032, 0.228))

	# 4 paws planted cleanly at y = 0.0 (relative to _body_pivot at y = 0.19)
	var leg_offsets := [
		Vector3(-0.075, -0.04, 0.11),
		Vector3(0.075, -0.04, 0.11),
		Vector3(-0.082, -0.04, -0.10),
		Vector3(0.082, -0.04, -0.10),
	]
	for lo in leg_offsets:
		var leg := Node3D.new()
		leg.position = lo
		_body_pivot.add_child(leg)
		_mesh(leg, _cyl(0.034, 0.028, 0.14, 10), ginger, Vector3(0.0, -0.065, 0.0))
		_mesh(leg, _sph(0.033, 0.045, 10), cream, Vector3(0.0, -0.132, 0.015))
		_legs.append(leg)

	# Expressive head, ears, tabby forehead stripes, pink nose, whiskers & open/happy eyes
	_head_pivot.position = Vector3(0.0, 0.14, 0.175)
	_body_pivot.add_child(_head_pivot)
	_mesh(_head_pivot, _sph(0.118, 0.22, 16), ginger, Vector3(0.0, 0.04, 0.02))
	_mesh(_head_pivot, _sph(0.062, 0.085, 12), cream, Vector3(0.0, 0.006, 0.102))
	_mesh(_head_pivot, _sph(0.018, 0.024, 10), pink, Vector3(0.0, 0.028, 0.138))
	for sx in [-0.028, 0.0, 0.028]:
		_mesh(_head_pivot, _box(Vector3(0.014, 0.046, 0.014)), stripe, Vector3(sx, 0.12, 0.092), Vector3(-16.0, 0.0, 0.0))

	# Triangular ears with soft pink inner ear
	for idx in 2:
		var s := -1.0 if idx == 0 else 1.0
		var ear := _ear_l if idx == 0 else _ear_r
		ear.position = Vector3(s * 0.072, 0.13, 0.01)
		ear.rotation_degrees = Vector3(6.0, 0.0, -s * 16.0)
		_head_pivot.add_child(ear)
		var em := PrismMesh.new()
		em.size = Vector3(0.068, 0.088, 0.042)
		_mesh(ear, em, ginger, Vector3(0.0, 0.036, 0.0))
		var im := PrismMesh.new()
		im.size = Vector3(0.042, 0.056, 0.018)
		_mesh(ear, im, pink, Vector3(0.0, 0.030, 0.018))

	# Open eyes vs happy ^ ^ squint eyes
	_open_eyes = Node3D.new()
	_head_pivot.add_child(_open_eyes)
	_happy_eyes = Node3D.new()
	_happy_eyes.visible = false
	_head_pivot.add_child(_happy_eyes)
	for s in [-1.0, 1.0]:
		_mesh(_open_eyes, _sph(0.021, 0.042, 10), eye_m, Vector3(s * 0.052, 0.054, 0.114))
		_mesh(_open_eyes, _sph(0.008, 0.014, 8), shine_m, Vector3(s * 0.048, 0.062, 0.128))
		# Happy arched ^ ^ crescent pair
		_mesh(_happy_eyes, _box(Vector3(0.030, 0.010, 0.012)), eye_m, Vector3(s * 0.044, 0.058, 0.122), Vector3(0.0, 0.0, 24.0))
		_mesh(_happy_eyes, _box(Vector3(0.030, 0.010, 0.012)), eye_m, Vector3(s * 0.062, 0.058, 0.122), Vector3(0.0, 0.0, -24.0))

	# Articulated curling striped tail
	_tail_base.position = Vector3(0.0, 0.08, -0.165)
	_body_pivot.add_child(_tail_base)
	_mesh(_tail_base, _cyl(0.026, 0.032, 0.18, 10), ginger, Vector3(0.0, 0.08, -0.02), Vector3(-24.0, 0.0, 0.0))
	_mesh(_tail_base, _cyl(0.029, 0.029, 0.032, 10), stripe, Vector3(0.0, 0.11, -0.035), Vector3(-24.0, 0.0, 0.0))
	_tail_tip.position = Vector3(0.0, 0.16, -0.055)
	_tail_base.add_child(_tail_tip)
	_mesh(_tail_tip, _cyl(0.022, 0.026, 0.15, 10), ginger, Vector3(0.0, 0.07, 0.01), Vector3(20.0, 0.0, 0.0))
	_mesh(_tail_tip, _sph(0.026, 0.052, 10), cream, Vector3(0.0, 0.145, 0.035))

func is_using_glb() -> bool:
	return _using_glb

func _exit_tree() -> void:
	if is_instance_valid(_glb_model):
		_detach_override_materials(_glb_model)

func _detach_override_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for si in mi.mesh.get_surface_count():
				mi.set_surface_override_material(si, null)
	for child in node.get_children():
		_detach_override_materials(child)

func is_happy() -> bool:
	return _pet_timer > 0.0

func trigger_pet() -> void:
	_pet_timer = _pet_duration
	spawn_affection_burst(self, _particles, Vector3(0.0, 0.50 if _using_glb else 0.44, 0.08))

func tick(delta: float, walking: bool, attentive: bool, look_local: Vector3, time: float) -> void:
	var dt := clampf(delta, 0.0, 0.1)
	tick_particles(_particles, dt)

	if _pet_timer > 0.0:
		_pet_timer = maxf(0.0, _pet_timer - dt)
	var happy := _pet_timer > 0.0

	if walking:
		_walk_phase = fmod(_walk_phase + dt * 9.5, TAU)
	else:
		_walk_phase = lerpf(_walk_phase, 0.0, minf(1.0, dt * 7.0))

	var hop := 0.0
	var stretch_pitch := 0.0
	var pet_w := 0.0
	if happy:
		var p := 1.0 - (_pet_timer / _pet_duration)
		pet_w = sin(clampf(p, 0.0, 1.0) * PI)
		hop = sin(minf(1.0, p * 2.4) * PI) * 0.13 if p < 0.42 else 0.0
		stretch_pitch = -sin(p * PI) * 0.14

	if _using_glb:
		var breath := sin(time * 2.3) * 0.018
		var sq := sin(clampf((1.0 - (_pet_timer / _pet_duration)) * 2.4, 0.0, 1.0) * PI) * 0.075 if happy and (1.0 - (_pet_timer / _pet_duration)) < 0.42 else 0.0
		var walk_bob := absf(sin(_walk_phase)) * 0.036 if walking else 0.0
		_body_pivot.position.y = hop + walk_bob
		_body_pivot.scale = Vector3(1.0 - sq * 0.55 + breath * 0.7, 1.0 + sq - breath * 0.45, 1.0 - sq * 0.55 + breath * 0.7)
		var target_yaw := clampf(atan2(look_local.x, maxf(0.25, look_local.z)), -0.45, 0.45) * 0.42 if (attentive or happy) else sin(time * 0.55) * 0.08
		_head_yaw = lerpf(_head_yaw, target_yaw, minf(1.0, dt * 6.5))
		var purr_roll := sin(time * 7.2) * 0.08 * pet_w + (sin(_walk_phase) * 0.065 if walking else 0.0)
		_body_pivot.rotation = Vector3(stretch_pitch + (sin(_walk_phase * 2.0) * 0.03 if walking else 0.0), _head_yaw + sin(time * 9.0) * 0.08 * pet_w, purr_roll)
		return

	if _open_eyes and _happy_eyes:
		_open_eyes.visible = not happy
		_happy_eyes.visible = happy

	var breath := sin(time * 2.4) * 0.006
	_body_pivot.position.y = 0.19 + hop + breath + (absf(sin(_walk_phase)) * 0.018 if walking else 0.0)
	_body_pivot.rotation = Vector3(stretch_pitch, 0.0, sin(_walk_phase) * 0.04 if walking else 0.0)

	# Leg walk cycle
	for i in range(_legs.size()):
		var phase := _walk_phase + (0.0 if (i == 0 or i == 3) else PI)
		_legs[i].rotation.x = sin(phase) * (0.42 if walking else 0.0)

	# Curious head look + affectionate purr tilt
	var target_yaw := clampf(atan2(look_local.x, maxf(0.25, look_local.z)), -0.65, 0.65) if (attentive or happy) else sin(time * 0.55) * 0.18
	var target_pitch := clampf(-atan2(look_local.y - 0.32, maxf(0.5, Vector2(look_local.x, look_local.z).length())), -0.42, 0.25) if (attentive or happy) else 0.04
	_head_yaw = lerpf(_head_yaw, target_yaw, minf(1.0, dt * 6.5))
	_head_pitch = lerpf(_head_pitch, target_pitch, minf(1.0, dt * 6.5))
	var purr_tilt := sin(time * 5.2) * 0.12 if happy else (0.07 if attentive else 0.0)
	_head_pivot.rotation = Vector3(_head_pitch, _head_yaw, purr_tilt)

	# Ear flicks & expressive curled tail swish
	_ear_timer -= dt
	if _ear_timer <= 0.0:
		_ear_timer = 2.6 + fmod(time * 1.7, 2.2)
		_ear_flick = 0.22
	_ear_flick = maxf(0.0, _ear_flick - dt)
	var flick := sin(_ear_flick * 32.0) * 0.28 if _ear_flick > 0.0 else 0.0
	_ear_r.rotation.z = deg_to_rad(-16.0) + flick
	var tail_speed := 6.8 if happy else (2.6 if attentive else 1.5)
	_tail_base.rotation = Vector3(0.22 if happy else 0.0, 0.0, sin(time * tail_speed) * (0.34 if happy else 0.18))
	_tail_tip.rotation = Vector3(0.18 if happy else 0.0, 0.0, sin(time * tail_speed - 0.8) * (0.28 if happy else 0.14))

static func _toon(toon: Shader, col: Color, shadow: Color = Color(0.54, 0.68, 0.84)) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = toon
	sm.set_shader_parameter("albedo_color", col)
	sm.set_shader_parameter("shadow_tint", shadow)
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

static func _cyl(top_r: float, bot_r: float, h: float, segs: int = 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = h
	c.radial_segments = segs
	return c

static func _sph(r: float, h: float = -1.0, segs: int = 14) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h if h > 0.0 else r * 2.0
	s.radial_segments = segs
	s.rings = 10
	return s

static func _box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b

extends Node3D
## Expressive Ghibli-style articulated Sika Deer (doe, fawn, stag) with grazing,
## walking, curious head-tracking, joyful pet hop/tail-wag, happy squint eyes,
## and rising heart/sparkle particles.

const Batch := preload("res://scripts/scenery/paint_batch.gd")

const COAT_DOE := Color("cb7f46")
const COAT_FAWN := Color("d99154")
const COAT_STAG := Color("b46b3b")
const CREAM := Color("faeed4")
const SPOT := Color("fff7e3")
const NOSE := Color("332422")
const HOOF := Color("3d2d27")
const INNER_EAR := Color("f2c6ae")
const ANTLER := Color("eadbc0")
const ANTLER_BASE := Color("9c7c5c")
const EYE_INK := Color("221e28")

const HEART_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
<path d="M32 54 C28 50 10 38 10 23 C10 14 17 8 24 8 C28.5 8 31 10.8 32 13.2 C33 10.8 35.5 8 40 8 C47 8 54 14 54 23 C54 38 36 50 32 54 Z" fill="#ff7a8a" stroke="#fff6ea" stroke-width="3.5" stroke-linejoin="round"/>
<ellipse cx="22" cy="20" rx="4.2" ry="2.6" transform="rotate(-28 22 20)" fill="#ffd8de" opacity="0.88"/>
</svg>"""

const SPARK_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
<path d="M32 6 L37 25 L56 32 L37 39 L32 58 L27 39 L8 32 L27 25 Z" fill="#ffe16d" stroke="#fff9e2" stroke-width="2.5" stroke-linejoin="round"/>
</svg>"""

static var _heart_tex: ImageTexture
static var _spark_tex: ImageTexture

const DEER_GLBS := {
	"stag": {"path": "res://assets/models/animals/sika_deer_stag.glb", "h": 1.64, "yaw": -90.0},
	"doe": {"path": "res://assets/models/animals/sika_deer_doe.glb", "h": 1.24, "yaw": -9.0},
	"fawn": {"path": "res://assets/models/animals/sika_deer_fawn.glb", "h": 0.88, "yaw": -142.0},
}

var deer_kind: String = "doe"
var model_scale: float = 1.0
var _using_glb: bool = false
var _glb_model: Node3D
var _smooth_body_pitch: float = 0.0
var _smooth_body_yaw: float = 0.0

var _body_pivot := Node3D.new()
var _neck_pivot: Node3D
var _head_pivot: Node3D
var _ear_l: Node3D
var _ear_r: Node3D
var _tail_pivot: Node3D
var _open_eyes: MeshInstance3D
var _happy_eyes: MeshInstance3D
var _legs: Array[Node3D] = []
var _shadow: MeshInstance3D

var _walk_phase: float = 0.0
var _ear_flick: float = 0.0
var _ear_timer: float = 1.8
var _smooth_neck_pitch: float = 0.0
var _smooth_head_yaw: float = 0.0
var _smooth_head_pitch: float = 0.0
var _pet_timer: float = 0.0
var _pet_duration: float = 1.65

var _particles: Array[Dictionary] = []

static func _ensure_textures() -> void:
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

func setup(kind: String, paint_mat: Material) -> void:
	_ensure_textures()
	deer_kind = kind
	match kind:
		"fawn":
			model_scale = 0.72
		"stag":
			model_scale = 1.12
		_:
			model_scale = 1.0

	var coat := COAT_FAWN if kind == "fawn" else (COAT_STAG if kind == "stag" else COAT_DOE)
	_build_shadow()

	_body_pivot.name = "DeerBodyPivot"
	add_child(_body_pivot)

	var spec: Dictionary = DEER_GLBS.get(kind, DEER_GLBS["doe"])
	var glb := ModelStyleHelper.instantiate_styled_glb(String(spec["path"]), float(spec["h"]), Color(0.50, 0.70, 0.84))
	if glb:
		_using_glb = true
		glb.name = "DeerModel"
		glb.rotation_degrees.y = float(spec["yaw"])
		_body_pivot.add_child(glb)
		_glb_model = glb
	else:
		_using_glb = false
		_neck_pivot = Node3D.new()
		_head_pivot = Node3D.new()
		_ear_l = Node3D.new()
		_ear_r = Node3D.new()
		_tail_pivot = Node3D.new()
		_body_pivot.scale = Vector3.ONE * model_scale
		_build_torso(coat, paint_mat)
		_build_legs(coat, paint_mat)
		_build_tail(coat, paint_mat)
		_build_neck_and_head(coat, paint_mat, kind == "stag")
	_build_particle_pool()

func trigger_pet() -> void:
	_pet_timer = _pet_duration
	_spawn_joy_burst()

func is_happy() -> bool:
	return _pet_timer > 0.0

func tick(dt: float, walking: bool, grazing: bool, attentive: bool, look_local: Vector3, time_s: float, seed_phase: float) -> void:
	if _pet_timer > 0.0:
		_pet_timer = maxf(0.0, _pet_timer - dt)

	var pet_u := 1.0 - (_pet_timer / _pet_duration) if _pet_timer > 0.0 else 0.0
	var pet_active := _pet_timer > 0.0
	var pet_weight := sin(clampf(pet_u, 0.0, 1.0) * PI) if pet_active else 0.0

	# Joyful double-hop & subtle squash-and-stretch during petting.
	var hop_y := 0.0
	var squash := Vector3.ONE
	if pet_active:
		if pet_u < 0.34:
			var h_u := pet_u / 0.34
			hop_y = sin(h_u * PI) * (0.24 if deer_kind == "fawn" else 0.16)
			var st := sin(h_u * PI) * 0.07
			squash = Vector3(1.0 - st * 0.6, 1.0 + st, 1.0 - st * 0.6)
		elif pet_u < 0.62 and deer_kind == "fawn":
			var h_u2 := (pet_u - 0.34) / 0.28
			hop_y = sin(h_u2 * PI) * 0.14
			var st2 := sin(h_u2 * PI) * 0.05
			squash = Vector3(1.0 - st2 * 0.5, 1.0 + st2, 1.0 - st2 * 0.5)

	# Gentle breathing & walking bob.
	if walking:
		_walk_phase += dt * (7.2 if deer_kind == "fawn" else 5.8)
	else:
		_walk_phase = move_toward(_walk_phase, roundf(_walk_phase / PI) * PI, dt * 4.0)

	var walk_amp := 1.0 if walking else 0.0
	var breath := sin(time_s * 2.2 + seed_phase) * 0.015
	_body_pivot.position.y = hop_y + absf(sin(_walk_phase)) * (0.045 if _using_glb else 0.035) * walk_amp
	var base_sc := 1.0 if _using_glb else model_scale
	_body_pivot.scale = Vector3(
		base_sc * squash.x * (1.0 + breath * 0.6),
		base_sc * squash.y * (1.0 - breath * 0.4),
		base_sc * squash.z
	)
	_body_pivot.rotation.z = sin(_walk_phase) * (0.055 if _using_glb else 0.032) * walk_amp + (sin(time_s * 8.0) * 0.055 * pet_weight)

	if _using_glb:
		var target_pitch := 0.0
		var target_yaw := 0.0
		if pet_active:
			target_pitch = -0.06 + sin(time_s * 7.5) * 0.07
			target_yaw = sin(time_s * 9.5) * 0.14 * pet_weight
		elif grazing and not walking and not attentive:
			target_pitch = 0.09 + sin(time_s * 3.8 + seed_phase) * 0.025
		elif attentive:
			target_pitch = -0.025
			target_yaw = clampf(atan2(look_local.x, maxf(look_local.z, 0.35)), -0.32, 0.32) * 0.45
		elif walking:
			target_pitch = sin(_walk_phase * 2.0) * 0.028
		var blend_g := clampf(dt * 6.5, 0.0, 1.0)
		_smooth_body_pitch = lerpf(_smooth_body_pitch, target_pitch, blend_g)
		_smooth_body_yaw = lerpf(_smooth_body_yaw, target_yaw, blend_g)
		_body_pivot.rotation.x = _smooth_body_pitch
		_body_pivot.rotation.y = _smooth_body_yaw
		# Lift pivot slightly when pitched forward so front hooves never sink below terrain.
		_body_pivot.position.y += maxf(0.0, sin(_smooth_body_pitch)) * 0.55 * model_scale
		if _shadow:
			var sg := maxf(0.68, 1.0 - hop_y * 1.4) * model_scale
			_shadow.scale = Vector3(sg, 1.0, sg)
		_update_particles(dt)
		return

	# 4-beat quadruped leg animation (or playful tucked hooves mid-hop).
	var leg_offsets := [0.0, PI, PI + 0.55, 0.55]
	for i in _legs.size():
		var target_x := sin(_walk_phase + leg_offsets[i]) * 0.36 * walk_amp
		if hop_y > 0.03:
			target_x = (-0.34 if i < 2 else 0.30) * clampf(hop_y * 6.0, 0.0, 1.0)
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, target_x, clampf(dt * 12.0, 0.0, 1.0))

	# Neck & head posture: grazing low, alert curious tracking, or leaning warmly into a pet.
	var target_neck_pitch := 0.0
	var target_head_yaw := 0.0
	var target_head_pitch := 0.0

	if pet_active:
		target_neck_pitch = 0.22 + sin(time_s * 6.5) * 0.07
		target_head_pitch = -0.10 + sin(time_s * 6.5 + 0.6) * 0.12
		target_head_yaw = clampf(atan2(look_local.x, maxf(look_local.z, 0.25)), -0.55, 0.55) * 0.7
	elif grazing and not walking and not attentive:
		target_neck_pitch = 0.96 + sin(time_s * 3.8 + seed_phase) * 0.08
		target_head_pitch = -0.32 + sin(time_s * 5.2 + seed_phase) * 0.06
	elif attentive:
		target_neck_pitch = -0.06
		target_head_yaw = clampf(atan2(look_local.x, maxf(look_local.z, 0.25)), -0.78, 0.78)
		target_head_pitch = clampf(-atan2(look_local.y - 1.05 * model_scale, maxf(Vector2(look_local.x, look_local.z).length(), 0.5)), -0.34, 0.36)
	else:
		target_neck_pitch = 0.06 + sin(time_s * 1.1 + seed_phase) * 0.05
		target_head_yaw = sin(time_s * 0.75 + seed_phase) * 0.18

	var blend := clampf(dt * 6.5, 0.0, 1.0)
	_smooth_neck_pitch = lerpf(_smooth_neck_pitch, target_neck_pitch, blend)
	_smooth_head_yaw = lerpf(_smooth_head_yaw, target_head_yaw, blend)
	_smooth_head_pitch = lerpf(_smooth_head_pitch, target_head_pitch, blend)

	_neck_pivot.rotation.x = _smooth_neck_pitch
	_head_pivot.rotation.y = _smooth_head_yaw
	_head_pivot.rotation.x = _smooth_head_pitch

	# Toggle happy smiling eyes when petted!
	if _open_eyes and _happy_eyes:
		_open_eyes.visible = not pet_active
		_happy_eyes.visible = pet_active

	# Expressive ears: occasional cute flick, perked when attentive, relaxed when petted.
	_ear_timer -= dt
	if _ear_timer <= 0.0:
		_ear_flick = 0.28
		_ear_timer = 2.2 + fmod(absf(sin(time_s * 13.7 + seed_phase)) * 3.8, 3.6)
	_ear_flick = maxf(0.0, _ear_flick - dt)
	var flick := sin(_ear_flick * 26.0) * 0.28 if _ear_flick > 0.0 else 0.0
	var ear_happy := -0.34 * pet_weight
	var ear_alert := 0.14 if attentive else 0.0
	_ear_l.rotation = Vector3(ear_happy + ear_alert, 0.0, 0.42 + flick)
	_ear_r.rotation = Vector3(ear_happy + ear_alert, 0.0, -0.42 - flick * 0.6)

	# Fluffy tail wags enthusiastically when petted or gently while strolling.
	var tail_wag := sin(time_s * 22.0) * 0.58 * pet_weight + sin(time_s * 4.5 + seed_phase) * (0.14 if walking else 0.05)
	_tail_pivot.rotation.y = tail_wag
	_tail_pivot.rotation.x = -0.30 - 0.35 * pet_weight

	# Show soft ground shadow only during hops (grounded deer already cast real sun shadows).
	if _shadow:
		_shadow.visible = hop_y > 0.03
		var s := maxf(0.68, 1.0 - hop_y * 1.4) * model_scale
		_shadow.scale = Vector3(s, 1.0, s)

	_update_particles(dt)

func _build_shadow() -> void:
	_shadow = MeshInstance3D.new()
	_shadow.name = "DeerShadow"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.82, 1.24)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var dx := (float(x) + 0.5) / 16.0 - 1.0
			var dy := (float(y) + 0.5) / 16.0 - 1.0
			var d := sqrt(dx * dx + dy * dy)
			var a := (1.0 - smoothstep(0.28, 0.96, d)) * 0.28
			img.set_pixel(x, y, Color(0.16, 0.30, 0.38, a))
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_shadow.mesh = quad
	_shadow.material_override = mat
	_shadow.rotation.x = -PI * 0.5
	_shadow.position.y = 0.016
	_shadow.visible = false
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)

func _oval(b: Batch, p: Vector3, r: Vector3, col: Color, sides := 10) -> void:
	for j in 5:
		var lat := PI * (float(j) / 5.0 - 0.5)
		var next := lat + PI / 5.0
		var tint := col.darkened(0.18 - float(j) * 0.048)
		for i in sides:
			var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / float(sides))
			var b_dir := a.rotated(Vector3.UP, TAU / float(sides))
			var shade := tint.lightened(0.06 * (1.0 + a.x))
			b.quad(
				p + r * (a * cos(lat) + Vector3.UP * sin(lat)),
				p + r * (b_dir * cos(lat) + Vector3.UP * sin(lat)),
				p + r * (b_dir * cos(next) + Vector3.UP * sin(next)),
				p + r * (a * cos(next) + Vector3.UP * sin(next)),
				shade
			)

func _build_torso(coat: Color, paint_mat: Material) -> void:
	var b := Batch.new()
	# Main warm rounded torso, chest & haunch
	_oval(b, Vector3(0.0, 0.72, 0.0), Vector3(0.22, 0.21, 0.48), coat, 12)
	_oval(b, Vector3(0.0, 0.74, 0.28), Vector3(0.19, 0.20, 0.22), coat.lightened(0.03), 10)
	_oval(b, Vector3(0.0, 0.74, -0.28), Vector3(0.20, 0.20, 0.23), coat, 10)
	# Soft cream underbelly & chest bib
	_oval(b, Vector3(0.0, 0.61, 0.02), Vector3(0.16, 0.12, 0.38), CREAM, 10)
	_oval(b, Vector3(0.0, 0.70, 0.40), Vector3(0.13, 0.14, 0.12), CREAM, 8)
	# Crisp iconic white sika rump patch
	_oval(b, Vector3(0.0, 0.72, -0.45), Vector3(0.15, 0.15, 0.09), SPOT, 8)

	# Charming ivory Sika Deer dorsal spots along both flanks
	var spots := [
		Vector3(0.18, 0.82, 0.14), Vector3(0.20, 0.78, -0.02), Vector3(0.18, 0.84, -0.14),
		Vector3(0.19, 0.75, -0.24), Vector3(0.14, 0.88, 0.04), Vector3(0.15, 0.87, -0.26),
		Vector3(0.17, 0.79, 0.26),
	]
	var spot_scale := 1.18 if deer_kind == "fawn" else 1.0
	for s_pos in spots:
		for sx: float in [-1.0, 1.0]:
			var sp := Vector3(s_pos.x * sx, s_pos.y, s_pos.z)
			_oval(b, sp, Vector3(0.034, 0.028, 0.042) * spot_scale, SPOT, 6)

	b.finish(_body_pivot, "DeerTorso", paint_mat)

func _build_legs(coat: Color, paint_mat: Material) -> void:
	var mounts := [
		["DeerLegFL", Vector3(-0.135, 0.62, 0.30)],
		["DeerLegFR", Vector3(0.135, 0.62, 0.30)],
		["DeerLegBL", Vector3(-0.135, 0.62, -0.30)],
		["DeerLegBR", Vector3(0.135, 0.62, -0.30)],
	]
	for spec in mounts:
		var pivot := Node3D.new()
		pivot.name = spec[0]
		pivot.position = spec[1]
		_body_pivot.add_child(pivot)
		var b := Batch.new()
		b.pole(Vector3(0.0, 0.04, 0.0), Vector3(0.0, -0.28, 0.0), 0.068, 0.044, coat, 7)
		b.pole(Vector3(0.0, -0.26, 0.0), Vector3(0.0, -0.56, 0.0), 0.043, 0.032, coat.lerp(CREAM, 0.28), 7)
		b.pole(Vector3(0.0, -0.55, 0.0), Vector3(0.0, -0.62, 0.01), 0.035, 0.038, HOOF, 6)
		b.finish(pivot, "Limb", paint_mat)
		_legs.append(pivot)

func _build_tail(coat: Color, paint_mat: Material) -> void:
	_tail_pivot.name = "DeerTail"
	_tail_pivot.position = Vector3(0.0, 0.80, -0.47)
	_body_pivot.add_child(_tail_pivot)
	var b := Batch.new()
	_oval(b, Vector3(0.0, -0.04, -0.07), Vector3(0.058, 0.085, 0.068), SPOT, 7)
	_oval(b, Vector3(0.0, 0.0, -0.05), Vector3(0.044, 0.055, 0.052), coat, 6)
	b.finish(_tail_pivot, "TailTuft", paint_mat)

func _build_neck_and_head(coat: Color, paint_mat: Material, with_antlers: bool) -> void:
	_neck_pivot.name = "DeerNeck"
	_neck_pivot.position = Vector3(0.0, 0.80, 0.36)
	_body_pivot.add_child(_neck_pivot)

	var nb := Batch.new()
	nb.pole(Vector3(0.0, -0.04, -0.02), Vector3(0.0, 0.35, 0.14), 0.118, 0.086, coat, 9)
	nb.pole(Vector3(0.0, -0.02, 0.05), Vector3(0.0, 0.31, 0.17), 0.078, 0.056, CREAM, 7)
	nb.finish(_neck_pivot, "NeckMesh", paint_mat)

	_head_pivot.name = "DeerHead"
	_head_pivot.position = Vector3(0.0, 0.36, 0.15)
	_neck_pivot.add_child(_head_pivot)

	var hb := Batch.new()
	# Rounded Ghibli deer head + gentle snout + cream chin + wet dark nose
	_oval(hb, Vector3(0.0, 0.05, 0.04), Vector3(0.115, 0.112, 0.145), coat, 10)
	_oval(hb, Vector3(0.0, 0.01, 0.18), Vector3(0.074, 0.068, 0.125), coat.lightened(0.06), 8)
	_oval(hb, Vector3(0.0, -0.025, 0.17), Vector3(0.062, 0.042, 0.10), CREAM, 7)
	_oval(hb, Vector3(0.0, 0.02, 0.285), Vector3(0.038, 0.030, 0.026), NOSE, 6)
	# Soft cream forehead accents
	_oval(hb, Vector3(0.0, 0.09, 0.13), Vector3(0.052, 0.030, 0.052), coat.lerp(CREAM, 0.22), 6)

	if with_antlers:
		for sx: float in [-1.0, 1.0]:
			var base := Vector3(0.055 * sx, 0.13, 0.02)
			var mid := Vector3(0.14 * sx, 0.32, -0.01)
			var tip := Vector3(0.20 * sx, 0.50, 0.04)
			var brow := Vector3(0.12 * sx, 0.27, 0.11)
			var back_tine := Vector3(0.26 * sx, 0.42, -0.06)
			hb.pole(base, base + Vector3(0.01 * sx, 0.035, 0.0), 0.028, 0.024, ANTLER_BASE, 6)
			hb.pole(base, mid, 0.022, 0.016, ANTLER, 6)
			hb.pole(mid, tip, 0.016, 0.007, ANTLER, 6)
			hb.pole(base.lerp(mid, 0.48), brow, 0.014, 0.006, ANTLER, 5)
			hb.pole(mid.lerp(tip, 0.35), back_tine, 0.013, 0.006, ANTLER, 5)

	hb.finish(_head_pivot, "HeadMesh", paint_mat)

	# Normal expressive bright eyes
	var eb := Batch.new()
	for sx: float in [-1.0, 1.0]:
		_oval(eb, Vector3(0.094 * sx, 0.062, 0.105), Vector3(0.026, 0.032, 0.028), EYE_INK, 7)
		_oval(eb, Vector3(0.108 * sx, 0.072, 0.118), Vector3(0.010, 0.011, 0.010), Color.WHITE, 5)
	_open_eyes = eb.finish(_head_pivot, "DeerOpenEyes", paint_mat, false)

	# Happy curved smiling eyes (shown when petted)
	var sb := Batch.new()
	for sx: float in [-1.0, 1.0]:
		var e_center := Vector3(0.102 * sx, 0.064, 0.110)
		sb.pole(e_center + Vector3(0.0, -0.012, -0.022), e_center + Vector3(0.004 * sx, 0.012, 0.0), 0.009, 0.009, EYE_INK, 5)
		sb.pole(e_center + Vector3(0.004 * sx, 0.012, 0.0), e_center + Vector3(0.0, -0.012, 0.022), 0.009, 0.009, EYE_INK, 5)
		# Soft warm rosy cheek blush when petted
		_oval(sb, Vector3(0.095 * sx, 0.026, 0.140), Vector3(0.022, 0.016, 0.028), Color("f59595"), 6)
	_happy_eyes = sb.finish(_head_pivot, "DeerHappyEyes", paint_mat, false)
	if _happy_eyes:
		_happy_eyes.visible = false

	# Independent articulated ears
	for idx in 2:
		var sx: float = -1.0 if idx == 0 else 1.0
		var ear := _ear_l if idx == 0 else _ear_r
		ear.name = "DeerEarL" if idx == 0 else "DeerEarR"
		ear.position = Vector3(0.078 * sx, 0.125, -0.015)
		_head_pivot.add_child(ear)
		var ear_b := Batch.new()
		ear_b.leaf(Vector3.ZERO, Vector3(0.04 * sx, 0.19, 0.01), Vector3(0.048 * sx, 0.0, 0.018), coat)
		ear_b.leaf(Vector3(0.004 * sx, 0.025, 0.012), Vector3(0.032 * sx, 0.155, 0.022), Vector3(0.030 * sx, 0.0, 0.010), INNER_EAR)
		ear_b.finish(ear, "EarMesh", paint_mat, false)

func _build_particle_pool() -> void:
	for i in 8:
		var sp := Sprite3D.new()
		sp.name = "JoyParticle%d" % i
		sp.texture = _heart_tex if i % 2 == 0 else _spark_tex
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.pixel_size = 0.0052
		sp.visible = false
		add_child(sp)
		_particles.append({
			"node": sp,
			"age": 99.0,
			"life": 1.35,
			"vel": Vector3.ZERO,
			"sway": float(i) * 1.3,
		})

func _spawn_joy_burst() -> void:
	var origin := Vector3(0.0, 1.18 * model_scale, 0.25 * model_scale)
	for i in _particles.size():
		var item: Dictionary = _particles[i]
		var sp: Sprite3D = item["node"]
		var ang := TAU * float(i) / float(_particles.size()) + 0.3
		var r := 0.16 + 0.08 * float(i % 2)
		sp.position = origin + Vector3(cos(ang) * r, 0.06 * float(i % 3), sin(ang) * r)
		sp.scale = Vector3.ONE * (0.95 if i % 2 == 0 else 0.72)
		sp.modulate.a = 1.0
		sp.visible = true
		item["age"] = -0.05 * float(i)
		item["life"] = 1.25 + 0.12 * float(i % 3)
		item["vel"] = Vector3(cos(ang) * 0.28, 0.58 + 0.12 * float(i % 2), sin(ang) * 0.28)

func _update_particles(dt: float) -> void:
	for item in _particles:
		var age: float = item["age"]
		var life: float = item["life"]
		if age >= life:
			continue
		age += dt
		item["age"] = age
		var sp: Sprite3D = item["node"]
		if age < 0.0:
			sp.visible = false
			continue
		if age >= life:
			sp.visible = false
			continue
		sp.visible = true
		var u := age / life
		var vel: Vector3 = item["vel"]
		sp.position += vel * dt
		sp.position.x += sin(age * 5.0 + float(item["sway"])) * 0.12 * dt
		var pop := smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.68, 1.0, u))
		sp.modulate.a = pop
		sp.scale = Vector3.ONE * lerpf(0.65, 1.15, smoothstep(0.0, 0.25, u))

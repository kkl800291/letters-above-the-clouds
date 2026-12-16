extends Node3D
class_name AirshipContrail

## Miyazaki-style cloud wake & twin slipstream contrails trailing behind the Cloud White (白云号).
## Renders in just 2 draw calls total:
##   1. Single MultiMeshInstance3D pool of 96 softly shaded painterly cloud puffs emitted from the
##      twin propeller hubs + stern keel whenever the airship moves at speed.
##   2. Single dynamic ArrayMesh holding twin silky wind-ribbons that curl behind turns and dissolve
##      gracefully as the airship slows to moor.

const PUFF_SHADER := preload("res://shaders/airship_contrail.gdshader")
const PUFF_POOL_SIZE := 96
const RIBBON_POINTS := 22

# Local attachment points matching AirshipAssembly twin propeller hubs & stern slipstream
const LEFT_EMITTER := Vector3(-3.16, -3.54, -1.10)
const RIGHT_EMITTER := Vector3(3.16, -3.54, -1.10)
const KEEL_EMITTER := Vector3(0.0, -3.72, -2.55)

var _airship: Node3D
var _puff_mmi: MultiMeshInstance3D
var _puff_mm: MultiMesh
var _puff_mat: ShaderMaterial
var _puffs: Array[Dictionary] = []
var _puff_cursor := 0
var _emit_accum := 0.0
var _keel_accum := 0.0

var _ribbon_mi: MeshInstance3D
var _ribbon_mesh: ArrayMesh
var _ribbon_mat: StandardMaterial3D
var _left_trail: Array[Dictionary] = [] # {pos: Vector3, right: Vector3, age: float, strength: float}
var _right_trail: Array[Dictionary] = []
var _ribbon_accum := 0.0

var _rng := RandomNumberGenerator.new()
var _sun_tint := Color(1.0, 0.99, 0.96)
var _shadow_tint := Color(0.76, 0.87, 0.96)
var _ribbon_col := Color(0.98, 0.99, 1.0, 0.34)

var active_puff_count: int = 0
var ribbon_visible: bool = false

func setup(airship: Node3D) -> void:
	name = "AirshipContrail"
	_airship = airship
	_rng.seed = 20261216
	_build_puff_pool()
	_build_ribbon_mesh()

func _build_puff_pool() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.50
	sphere.height = 0.92
	sphere.radial_segments = 10
	sphere.rings = 6

	_puff_mat = ShaderMaterial.new()
	_puff_mat.shader = PUFF_SHADER
	_puff_mat.set_shader_parameter("sun_tint", _sun_tint)
	_puff_mat.set_shader_parameter("shadow_tint", _shadow_tint)

	_puff_mm = MultiMesh.new()
	_puff_mm.transform_format = MultiMesh.TRANSFORM_3D
	_puff_mm.use_custom_data = true
	_puff_mm.mesh = sphere
	_puff_mm.instance_count = PUFF_POOL_SIZE

	var hidden_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3(0.0, -500.0, 0.0))
	_puffs.clear()
	for i in range(PUFF_POOL_SIZE):
		_puff_mm.set_instance_transform(i, hidden_xf)
		_puff_mm.set_instance_custom_data(i, Color(0.0, 0.5, 0.0, 0.0))
		_puffs.append({
			"alive": false,
			"pos": Vector3(0.0, -500.0, 0.0),
			"vel": Vector3.ZERO,
			"age": 0.0,
			"life": 2.0,
			"s0": 0.35,
			"s1": 1.35,
			"max_alpha": 0.55,
			"seed": _rng.randf(),
			"rot": Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU),
		})

	_puff_mmi = MultiMeshInstance3D.new()
	_puff_mmi.name = "ContrailCloudPuffs"
	_puff_mmi.multimesh = _puff_mm
	_puff_mmi.material_override = _puff_mat
	_puff_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_puff_mmi.extra_cull_margin = 120.0
	add_child(_puff_mmi)

func _build_ribbon_mesh() -> void:
	_ribbon_mesh = ArrayMesh.new()
	_ribbon_mat = StandardMaterial3D.new()
	_ribbon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ribbon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ribbon_mat.vertex_color_use_as_albedo = true
	_ribbon_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ribbon_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_ribbon_mi = MeshInstance3D.new()
	_ribbon_mi.name = "WingtipSlipstreamRibbons"
	_ribbon_mi.mesh = _ribbon_mesh
	_ribbon_mi.material_override = _ribbon_mat
	_ribbon_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ribbon_mi.extra_cull_margin = 120.0
	_ribbon_mi.visible = false
	add_child(_ribbon_mi)

func update_atmosphere(hour: float, rain_weight: float = 0.0) -> void:
	var dawn := smoothstep(4.3, 6.25, hour) * (1.0 - smoothstep(6.25, 9.75, hour))
	var dusk := smoothstep(15.5, 18.0, hour) * (1.0 - smoothstep(18.0, 20.5, hour))
	var night := 1.0 - smoothstep(4.5, 6.7, hour) + smoothstep(18.1, 20.5, hour)
	var warmth := clampf(dawn * 0.55 + dusk, 0.0, 1.0)

	var sun_col := Color(1.0, 0.99, 0.96).lerp(Color(1.0, 0.85, 0.72), warmth).lerp(Color(0.76, 0.85, 0.98), night)
	var shd_col := Color(0.76, 0.87, 0.96).lerp(Color(0.84, 0.68, 0.76), warmth).lerp(Color(0.42, 0.52, 0.74), night)
	if rain_weight > 0.001:
		sun_col = sun_col.lerp(Color(0.85, 0.91, 0.96), rain_weight * 0.55)
		shd_col = shd_col.lerp(Color(0.62, 0.73, 0.84), rain_weight * 0.55)
	_sun_tint = sun_col
	_shadow_tint = shd_col
	_ribbon_col = Color(sun_col.r, sun_col.g, sun_col.b, lerpf(0.38, 0.28, rain_weight))
	if _puff_mat:
		_puff_mat.set_shader_parameter("sun_tint", _sun_tint)
		_puff_mat.set_shader_parameter("shadow_tint", _shadow_tint)

func step(delta: float, speed: float, is_active_flight: bool) -> void:
	if not is_instance_valid(_airship) or not _puff_mm:
		return
	var dt := clampf(delta, 0.0, 0.1)
	var spd := absf(speed)
	var spd_ratio := clampf((spd - 1.8) / 12.5, 0.0, 1.0)

	# 1. Spawn soft billowing cloud puffs behind twin propellers & keel during flight
	if is_active_flight and spd > 2.0:
		var emit_rate := lerpf(6.5, 18.0, spd_ratio)
		_emit_accum += dt * emit_rate
		var xform := _airship.global_transform
		var ship_back := -xform.basis.z.normalized()
		var ship_right := xform.basis.x.normalized()
		var ship_up := xform.basis.y.normalized()

		while _emit_accum >= 1.0:
			_emit_accum -= 1.0
			for side_idx in range(2):
				var sx := -1.0 if side_idx == 0 else 1.0
				var local_emit := LEFT_EMITTER if side_idx == 0 else RIGHT_EMITTER
				var jitter := Vector3(_rng.randf_range(-0.18, 0.18), _rng.randf_range(-0.16, 0.16), _rng.randf_range(-0.12, 0.12))
				var spawn_pos := xform * (local_emit + jitter)
				var vel := ship_back * lerpf(1.4, 3.2, spd_ratio) \
					+ ship_right * (sx * _rng.randf_range(0.18, 0.58)) \
					+ ship_up * _rng.randf_range(0.15, 0.55)
				var life := lerpf(1.45, 2.55, spd_ratio) * _rng.randf_range(0.85, 1.15)
				var s0 := lerpf(0.28, 0.44, spd_ratio)
				var s1 := lerpf(1.10, 1.95, spd_ratio)
				var max_a := lerpf(0.28, 0.56, spd_ratio)
				_spawn_puff(spawn_pos, vel, life, s0, s1, max_a)

		_keel_accum += dt * lerpf(3.0, 7.5, spd_ratio)
		while _keel_accum >= 1.0:
			_keel_accum -= 1.0
			var k_pos := xform * (KEEL_EMITTER + Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf_range(-0.15, 0.15), 0.0))
			var k_vel := ship_back * lerpf(1.1, 2.4, spd_ratio) + ship_up * _rng.randf_range(0.20, 0.45)
			_spawn_puff(k_pos, k_vel, lerpf(1.3, 2.1, spd_ratio), 0.34, 1.45, lerpf(0.20, 0.38, spd_ratio))
	else:
		_emit_accum = 0.0
		_keel_accum = 0.0

	# 2. Integrate live cloud puffs and upload transforms/alphas to MultiMesh
	var alive_n := 0
	var hidden_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3(0.0, -500.0, 0.0))
	for i in range(PUFF_POOL_SIZE):
		var p: Dictionary = _puffs[i]
		if not bool(p["alive"]):
			continue
		var age := float(p["age"]) + dt
		var life := float(p["life"])
		if age >= life:
			p["alive"] = false
			_puff_mm.set_instance_transform(i, hidden_xf)
			_puff_mm.set_instance_custom_data(i, Color(0.0, float(p["seed"]), 0.0, 0.0))
			continue
		p["age"] = age
		var vel: Vector3 = p["vel"]
		var pos: Vector3 = p["pos"] + vel * dt
		# Gentle atmospheric drag + buoyant lift
		vel *= maxf(0.0, 1.0 - dt * 1.15)
		vel.y += 0.22 * dt
		p["pos"] = pos
		p["vel"] = vel

		var u := clampf(age / life, 0.0, 1.0)
		var sc := lerpf(float(p["s0"]), float(p["s1"]), 1.0 - pow(1.0 - u, 1.8))
		var fade_in := smoothstep(0.0, 0.12, u)
		var fade_out := 1.0 - smoothstep(0.32, 1.0, u)
		var alpha := float(p["max_alpha"]) * fade_in * fade_out
		var rot_v: Vector3 = p["rot"]
		var b := Basis.from_euler(rot_v + Vector3(0.0, age * 0.35, 0.0)).scaled(Vector3(sc, sc * 0.86, sc))
		_puff_mm.set_instance_transform(i, Transform3D(b, pos))
		_puff_mm.set_instance_custom_data(i, Color(alpha, float(p["seed"]), 0.0, 0.0))
		alive_n += 1
	active_puff_count = alive_n

	# 3. Update silky wingtip slipstream ribbons
	_update_ribbons(dt, spd_ratio, is_active_flight and spd > 3.2)

func _spawn_puff(pos: Vector3, vel: Vector3, life: float, s0: float, s1: float, max_alpha: float) -> void:
	var idx := _puff_cursor % PUFF_POOL_SIZE
	_puff_cursor += 1
	var p: Dictionary = _puffs[idx]
	p["alive"] = true
	p["pos"] = pos
	p["vel"] = vel
	p["age"] = 0.0
	p["life"] = life
	p["s0"] = s0
	p["s1"] = s1
	p["max_alpha"] = max_alpha
	p["seed"] = _rng.randf()

func _update_ribbons(dt: float, spd_ratio: float, emitting: bool) -> void:
	# Age & prune existing points
	for trail: Array in [_left_trail, _right_trail]:
		var i: int = trail.size() - 1
		while i >= 0:
			var pt: Dictionary = trail[i]
			pt["age"] = float(pt["age"]) + dt
			pt["pos"] = (pt["pos"] as Vector3) + Vector3(0.0, 0.16 * dt, 0.0)
			if float(pt["age"]) > 1.35:
				trail.remove_at(i)
			i -= 1

	if emitting:
		_ribbon_accum += dt
		if _ribbon_accum >= 0.055 or _left_trail.is_empty():
			_ribbon_accum = 0.0
			var xform := _airship.global_transform
			var r_vec := xform.basis.x.normalized()
			_left_trail.push_front({
				"pos": xform * (LEFT_EMITTER + Vector3(-0.35, 0.0, -0.15)),
				"right": r_vec,
				"age": 0.0,
				"strength": clampf(spd_ratio * 1.15, 0.2, 1.0),
			})
			_right_trail.push_front({
				"pos": xform * (RIGHT_EMITTER + Vector3(0.35, 0.0, -0.15)),
				"right": r_vec,
				"age": 0.0,
				"strength": clampf(spd_ratio * 1.15, 0.2, 1.0),
			})
			while _left_trail.size() > RIBBON_POINTS:
				_left_trail.pop_back()
			while _right_trail.size() > RIBBON_POINTS:
				_right_trail.pop_back()
	else:
		_ribbon_accum = 0.0

	if _left_trail.size() < 2 and _right_trail.size() < 2:
		_ribbon_mi.visible = false
		ribbon_visible = false
		return

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_verts := false
	for trail: Array in [_left_trail, _right_trail]:
		if trail.size() < 2:
			continue
		has_verts = true
		var count: int = trail.size()
		for k in range(count - 1):
			var a: Dictionary = trail[k]
			var b: Dictionary = trail[k + 1]
			var ua := float(k) / float(count - 1)
			var ub := float(k + 1) / float(count - 1)
			var fa := (1.0 - smoothstep(0.0, 1.0, float(a["age"]) / 1.35)) * (1.0 - ua) * smoothstep(0.0, 0.15, ua + 0.08) * float(a["strength"])
			var fb := (1.0 - smoothstep(0.0, 1.0, float(b["age"]) / 1.35)) * (1.0 - ub) * smoothstep(0.0, 0.15, ub + 0.08) * float(b["strength"])
			var wa := lerpf(0.14, 0.62, ua)
			var wb := lerpf(0.14, 0.62, ub)
			var pa: Vector3 = a["pos"]
			var pb: Vector3 = b["pos"]
			var ra: Vector3 = a["right"] * wa
			var rb: Vector3 = b["right"] * wb
			var ca := Color(_ribbon_col.r, _ribbon_col.g, _ribbon_col.b, _ribbon_col.a * fa)
			var cb := Color(_ribbon_col.r, _ribbon_col.g, _ribbon_col.b, _ribbon_col.a * fb)
			st.set_color(ca); st.add_vertex(pa - ra)
			st.set_color(ca); st.add_vertex(pa + ra)
			st.set_color(cb); st.add_vertex(pb + rb)
			st.set_color(ca); st.add_vertex(pa - ra)
			st.set_color(cb); st.add_vertex(pb + rb)
			st.set_color(cb); st.add_vertex(pb - rb)

	_ribbon_mesh.clear_surfaces()
	if has_verts:
		st.commit(_ribbon_mesh)
		_ribbon_mi.visible = true
		ribbon_visible = true
	else:
		_ribbon_mi.visible = false
		ribbon_visible = false

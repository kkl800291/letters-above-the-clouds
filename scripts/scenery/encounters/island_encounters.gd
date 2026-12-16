extends Node3D
## All moving parts are instances, with a single paused simulation clock.
const Animals := preload("res://scripts/scenery/encounters/animals.gd")
const Route := preload("res://scripts/scenery/windmill_island/route.gd")
const Clock := preload("res://scripts/systems/world_clock.gd")
const STEP := 1.0 / 30.0
const LIMITS := {
	"Sparrows": 8, "Wings": 16, "Butterflies": 16, "Trout": 2, "Ripples": 8,
	"Spray": 16, "Crabs": 3, "Fireflies": 64, "Dragonflies": 4, "DragonflyWings": 8,
	"DragonflyTaps": 8, "CreekFish": 14, "CreekFishTails": 14,
}
const BUTTERFLY_CYCLE := 7.6
const DRAGONFLY_CYCLE := 7.9

class Site:
	var kind: String
	var at: Vector3
	var count: int
	var phase: float
	var age := 0.0
	var wait := 0.0
	var reaction := 0.0
	var fade := 0.0
	var visiting := false
	var triggered := false
	var drift := Vector3.ZERO
	var direction := 1.0
	var perches: Array[Vector3] = []

var seed_override := 0
var _rng := RandomNumberGenerator.new()
var _land: IslandBuilder
var _player: Node3D
var _clock: Clock
var _sites: Array[Site] = []
var _batches := {}
var _batch_xforms := {} # id -> local calibration Transform3D for GLB MultiMesh pools
var _using_glb := {}
var _used := {}
var _elapsed := 0.0
var _time := 0.0
var _camera: Camera3D
var _eye: Vector3
var _focus: Vector3
var _day := 0.0
var _bugs := 0.0
var _night := 0.0

func setup(island: IslandBuilder, player: Node3D, clock: Clock) -> void:
	_land = island
	_player = player
	_clock = clock
	if _batches.is_empty():
		var mat := island._paint()
		_batch_glb_or_fallback("Sparrows", "res://assets/models/animals/sparrow.glb", 0.28, -52.0, 0.0, Animals.new().sparrow(), mat)
		_batch("Wings", Animals.new().feather(), mat)
		_batch("Butterflies", Animals.new().butterfly(), mat)
		_batch_glb_or_fallback("Trout", "res://assets/models/animals/river_trout.glb", 0.36, 90.0, -0.18, Animals.new().trout(), mat)
		_batch("Ripples", Animals.new().ripple(), mat)
		_batch("Spray", Animals.new().drop(), mat)
		_batch_glb_or_fallback("Crabs", "res://assets/models/animals/jetty_crab.glb", 0.26, -90.0, 0.0, Animals.new().crab(), mat)
		var halo := QuadMesh.new()
		halo.size = Vector2.ONE*0.48
		var light := ShaderMaterial.new()
		light.shader = preload("res://shaders/encounters/firefly.gdshader")
		_batch("Fireflies", halo, light)
		_batch("Dragonflies", Animals.new().dragonfly(), mat)
		_batch("DragonflyWings", Animals.new().dragonfly_wing(), mat)
		_batch("DragonflyTaps", Animals.new().ripple(), mat)
		var fish_mat := _fish_material()
		_batch("CreekFish", Animals.new().creek_fish(), fish_mat, true)
		_batch("CreekFishTails", Animals.new().creek_fish_tail(), fish_mat, true)
	reseed(seed_override)

func _batch_glb_or_fallback(
	id: String,
	res_path: String,
	unit_height: float,
	yaw_deg: float,
	y_offset: float,
	fallback_mesh: Mesh,
	fallback_mat: Material
) -> void:
	var info := NatureBatchHelper.get_unit_mesh_info(res_path, 0.0, 0)
	if not info.is_empty() and info["mesh"] and info["material"]:
		var norm_xf: Transform3D = info["norm_xform"]
		var cal := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)).scaled(Vector3.ONE * unit_height), Vector3(0.0, y_offset, 0.0)) * norm_xf
		_batch_xforms[id] = cal
		_using_glb[id] = true
		_batch(id, info["mesh"], info["material"])
	else:
		_batch(id, fallback_mesh, fallback_mat)

func _batch(id: String, mesh: Mesh, material: Material, custom := false) -> void:
	var pool := MultiMesh.new()
	pool.transform_format = MultiMesh.TRANSFORM_3D
	pool.use_custom_data = custom
	pool.mesh = mesh
	pool.instance_count = LIMITS[id]
	pool.visible_instance_count = 0
	var batch := MultiMeshInstance3D.new()
	batch.name = id
	batch.multimesh = pool
	batch.material_override = material
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(batch)
	_batches[id] = pool

func _ground(x: float, z: float) -> Vector3:
	if z < -17.5:
		return Route.surface(Vector2(x,z)-Route.CENTER)+Vector3(Route.CENTER.x,Route.BASE,Route.CENTER.y)
	return Vector3(x,_land.get_surface_height(x,z),z)

func _site(kind: String, at: Vector3, count: int) -> Site:
	var site := Site.new()
	site.kind = kind
	site.at = at
	site.count = count
	site.phase = _rng.randf_range(0,TAU)
	site.direction = -1.0 if _rng.randf()<0.5 else 1.0
	_sites.append(site)
	return site

## A nonzero value reproduces the same places, flock sizes and schedules.
func reseed(value: int) -> void:
	if value:
		_rng.seed = value
	else:
		_rng.randomize()
	_sites.clear()
	_time = 0.0
	_elapsed = 0.0
	_day = 0.0
	_bugs = 0.0
	_night = 0.0
	for pool: MultiMesh in _batches.values():
		pool.visible_instance_count = 0
	var t := _rng.randf_range(-0.34,0.34)
	_site("flock",_ground(8.76+t,-5.72-t),_rng.randi_range(3,4))
	_site("flock",_ground(-23.96+t,-24.47),_rng.randi_range(3,4))
	for v: Vector2 in [Vector2(5.87,0.6),Vector2(-7.84,2.48),Vector2(-18.07,-23.56),
			Vector2(10.16,4.33) if _rng.randf()<0.5 else Vector2(-5.1,-5.1)]:
		var pair := _site("pair", _ground(v.x + _rng.randf_range(-0.24, 0.24), v.y), 2)
		_set_flower_perches(pair)
	for z: float in [-2.06,2.46]:
		var fish := _site("pool",_water(z+_rng.randf_range(-0.22,0.22),0),1)
		fish.wait = _rng.randf_range(2.8,7.0)
	var dock := _land.get_node("AirshipDock") as Node3D
	_site("jetty",dock.position+Vector3(-0.18,0.07,0),_rng.randi_range(2,3))
	for v: Vector2 in [Vector2(7.25,-4.75),Vector2(-5.88,-0.85),Vector2(-8.22,-7.2),
			Vector2(-17.35,-21.5),Vector2(-25.55,-23.75),Vector2(8.6,1.1)]:
		_site("lights",_ground(v.x,v.y),_rng.randi_range(7,10))
	for z: float in [-2.55, 2.64]:
		_site("dragonflies", _water(z, 0), 2)
		_site("shoal", _water(z, 0), _rng.randi_range(5, 7))

func _process(delta: float) -> void:
	if not _clock or _clock.paused:
		return
	_elapsed += delta
	if _elapsed < STEP:
		return
	var dt := minf(_elapsed,0.12)
	_elapsed = 0.0
	_time += dt
	_focus = _player.global_position
	_camera = get_viewport().get_camera_3d()
	if _camera:
		_eye = _camera.global_position
	var period := _clock.period
	var winter := _clock.season == 3
	_day = move_toward(_day,0.0 if period==3 else 1.0,dt*1.4)
	_bugs = move_toward(_bugs,1.0 if period<2 and not winter else 0.0,dt)
	_night = move_toward(_night,1.0 if period==3 else (0.4 if period==2 else 0.0),dt)
	for id in _batches:
		_used[id] = 0
	for site in _sites:
		var d := site.at.distance_to(_focus)
		var range_fade := 1.0-smoothstep(12.0,18.0,d)
		if _camera:
			range_fade *= 1.0-smoothstep(44.0,55.0,site.at.distance_to(_eye))
		if range_fade <= 0:
			site.fade = 0.0
			site.visiting = false
			site.wait = maxf(0,site.wait-dt)
			continue
		site.fade = minf(range_fade,site.fade+dt*2.0)
		match site.kind:
			"flock": _flock(site,d,dt)
			"pool": _pool(site,d,dt)
			"jetty": _jetty(site,d,dt)
			"pair", "lights":
				_swarm(site, d, dt)
			"dragonflies":
				_dragonflies(site)
			"shoal":
				_shoal(site)
	for id in _batches:
		var pool: MultiMesh = _batches[id]
		pool.visible_instance_count = _used[id]

func _put(id: String, p: Vector3, basis: Basis, size: float, custom := Color()) -> void:
	if _camera:
		size *= smoothstep(1.1,2.7,p.distance_to(_eye))
	if size < 0.012:
		return
	var index: int = _used[id]
	var pool: MultiMesh = _batches[id]
	if index >= pool.instance_count:
		return
	var xf := Transform3D(basis.scaled(Vector3.ONE * size), p)
	if _batch_xforms.has(id):
		xf = xf * (_batch_xforms[id] as Transform3D)
	pool.set_instance_transform(index, xf)
	if pool.use_custom_data:
		pool.set_instance_custom_data(index, custom)
	_used[id] = index+1

func _flock(s: Site, d: float, dt: float) -> void:
	if s.wait>0:
		s.wait = maxf(0,s.wait-dt)
		s.fade = 0
		return
	if _day<=0:
		return
	# A returning flock lands only after the path clears.
	if not s.visiting:
		if d<2.4:
			s.fade = 0
			return
		s.visiting = true
		s.triggered = false
		s.age = 0
	if d<1.98:
		s.triggered = true
	if s.triggered:
		s.age += dt
	if s.age>3.1:
		s.wait = _rng.randf_range(24,47)
		s.phase = _rng.randf_range(0,TAU)
		s.count = _rng.randi_range(2,4)
		s.visiting = false
		return
	for i in s.count:
		var phase := s.phase+i*2.36
		var t := maxf(0,s.age-i*0.115)
		var scale_factor := s.fade*_day*(1.0-smoothstep(1.72,2.65,t))*0.56
		var takeoff := smoothstep(0,0.18,t)
		var glb_bird: bool = _using_glb.get("Sparrows", false)
		var p := _ground(s.at.x+cos(phase)*0.58,s.at.z+sin(phase)*0.39)
		var hop := maxf(0,sin(_time*2.7+phase)*4.0-3.0)
		p.y += (0.0 if glb_bird else 0.085) + 0.075*hop*(1.0-takeoff)
		var dir := Vector3(-0.85+0.23*sin(phase),0,0.76+0.39*cos(phase)).normalized()
		p += dir*(t*3.0)+Vector3.UP*(t*1.65+0.38*sin(t*1.56))
		var yaw := lerp_angle(phase+0.35*sin(phase+_time),atan2(dir.x,dir.z),takeoff)
		var nod := maxf(0,sin(_time*4.8+phase))*0.54
		var bank := sin(phase + _time * 16.0) * 0.24 * takeoff if glb_bird else 0.0
		var frame := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,lerpf(nod,-0.43,takeoff))*Basis(Vector3.BACK,bank)
		_put("Sparrows",p,frame,scale_factor)
		for side: float in [-1,1]:
			var hinge := lerpf(-0.28,0.24+0.98*sin(phase+_time*31.0),takeoff)
			var wing := Basis(Vector3.UP,1.28*(1.0-takeoff))*Basis(Vector3.BACK,hinge)
			# Keep procedural flat-triangle wings tucked inside the detailed 3D sparrow torso (preserves Wings count invariant without clipping!)
			var wing_vis := 0.015 if glb_bird else 1.0
			wing = wing.scaled(Vector3(side * wing_vis, wing_vis, wing_vis))
			_put("Wings",p+frame*Vector3(0.064*side,0.033 if not glb_bird else 0.07,0)*scale_factor,frame*wing,scale_factor)

func _set_flower_perches(s: Site) -> void:
	var flowers := _land.get_node_or_null("MeadowStyledWildflowers") as MultiMeshInstance3D
	for i in 3:
		var offset := Vector2.from_angle(s.phase + float(i) * TAU / 3.0) * (0.60 + 0.15 * i)
		var perch := _ground(s.at.x + offset.x, s.at.z + offset.y) + Vector3.UP * 0.34
		var anchor := perch
		var nearest := 1.3
		if flowers and s.at.z > -17.5:
			for index in flowers.multimesh.instance_count:
				var bloom := flowers.to_global(flowers.multimesh.get_instance_transform(index).origin)
				var d := (bloom + Vector3.UP * 0.39).distance_to(anchor)
				if d < nearest and bloom.distance_to(s.at) < 1.85 and not s.perches.has(bloom + Vector3.UP * 0.39):
					nearest = d
					perch = bloom + Vector3.UP * 0.39
		s.perches.append(perch)

func _swarm(s: Site, d: float, dt: float) -> void:
	var glow := s.kind == "lights"
	var weight := _night if glow else _bugs
	if weight <= 0.0:
		return
	var away := (s.at - _focus).slide(Vector3.UP)
	var response := 1.0 - smoothstep(0.35, 2.45, d)
	s.drift = s.drift.lerp(away.normalized() * response, 1.0 - exp(-dt * 3.6))
	if glow:
		_fireflies(s, weight)
	else:
		_butterflies(s, weight)

func _butterflies(s: Site, weight: float) -> void:
	var drift := s.drift.length()
	for i in s.count:
		var t := _time + s.phase + float(i) * 0.39
		var u := fposmod(t, BUTTERFLY_CYCLE)
		var stop := posmod(floori(t / BUTTERFLY_CYCLE) * int(s.direction), s.perches.size())
		var atom := _butterfly_path(s, stop, u, i)
		var tangent := _butterfly_path(s, stop, minf(u + 0.045, BUTTERFLY_CYCLE), i) - atom
		var onward: Vector3 = s.perches[posmod(stop + int(s.direction), s.perches.size())] - s.perches[stop]
		var airborne := smoothstep(1.30, 1.72, u) * (1.0 - smoothstep(6.34, 7.4, u))
		var escape := maxf(airborne, drift)
		var bearing := onward if tangent.length_squared() < 0.00003 else tangent
		var turn := Basis(Vector3.UP, atan2(bearing.x, bearing.z))
		var flutter := sin(_time * (29.5 + float(i) * 2.2) + s.phase) * 0.86
		var beat := lerpf(1.03 + sin(t * 2.4) * 0.13, 0.38 + flutter, escape)
		atom += s.drift * 0.84 + Vector3.UP * drift * 0.61
		for side: float in [-1, 1]:
			var wing := Basis(Vector3.BACK, beat).scaled(Vector3(side, 1, 1))
			_put("Butterflies", atom, turn * wing, s.fade * weight * (0.72 - 0.10 * i))

func _butterfly_path(s: Site, stop: int, u: float, follower: int) -> Vector3:
	var from := s.perches[stop]
	var to := s.perches[posmod(stop + int(s.direction), s.perches.size())]
	var travel := smoothstep(1.5, 7.2, u)
	var arc := sin(travel * PI)
	var beat := u * 3.4 + s.phase - float(follower) * 0.90
	var side := (to - from).cross(Vector3.UP).normalized()
	var chase := side * (sin(beat) * 0.62 + sin(beat * 0.47) * 0.23) * arc
	var height := arc * (0.91 + sin(beat * 1.18) * 0.28)
	var near_perch := side * float(follower) * 0.18
	return from.lerp(to, travel) + chase + Vector3.UP * height + near_perch

func _fireflies(s: Site, weight: float) -> void:
	var count := s.count
	if _clock.season != 1:
		count = 3 if _clock.season == 3 else 5
	var dance := _time * 0.64 + s.phase
	for i in count:
		var phase := float(i) * 2.39996
		var group := float(i % 2) * PI
		var a := dance * s.direction + phase
		var radius := 0.23 + sqrt(float(i + 1)) * 0.19
		var cluster := Vector3(cos(dance + group), 0.31 * sin(dance * 1.4 + group), sin(dance + group)) * 0.60
		var trace := Vector3(cos(a) * radius, 0.91 + 0.31 * sin(a * 1.65 + group), sin(a * 0.86) * radius)
		var lift := sin(_time * 1.48 + phase) * 0.12
		var p := s.at + cluster + trace + s.drift * 0.84 + Vector3.UP * (lift + s.drift.length() * 0.43)
		var pulse := pow(0.5 + 0.5 * sin(_time * (1.65 + i * 0.07) + phase + s.phase), 1.8)
		var reply := 0.83 + 0.17 * sin(dance * 2.1 + group)
		_put("Fireflies", p, Basis.IDENTITY, weight * s.fade * (0.28 + 0.72 * pulse) * reply)

func _dragonflies(s: Site) -> void:
	var weight := s.fade * _bugs
	if weight <= 0.0:
		return
	for i in s.count:
		var t := fposmod(_time + s.phase + i * 2.57, DRAGONFLY_CYCLE)
		var p := _dragonfly_path(s, t, i)
		var tangent := _dragonfly_path(s, fposmod(t + 0.035, DRAGONFLY_CYCLE), i) - p
		var turn := Basis(Vector3.UP, atan2(tangent.x, tangent.z))
		var bank := sin(t * 2.2 + i) * 0.18 * smoothstep(0.006, 0.060, tangent.length())
		var frame := turn * Basis(Vector3.BACK, bank)
		var size := weight * (0.94 - 0.13 * i)
		_put("Dragonflies", p, frame, size)
		var beat := sin(_time * 46.0 + i) * 0.64
		for side: float in [-1, 1]:
			var wing := Basis(Vector3.BACK, beat).scaled(Vector3(side, 1, 1))
			_put("DragonflyWings", p, frame * wing, size)
		var age := t - 5.83
		if age >= 0.0 and age < 0.61:
			var dip := _dragonfly_path(s, 5.83, i)
			var origin := _water(dip.z, dip.x - _land._stream_center_x(dip.z)) + Vector3.UP * 0.024
			var radius := (0.030 + age * 0.32) * (1.0 - smoothstep(0.37, 0.61, age))
			_put("DragonflyTaps", origin, Basis.IDENTITY, weight * radius)

func _dragonfly_path(s: Site, t: float, i: int) -> Vector3:
	# A slow turn while hovering, then a fast low pass before climbing again.
	var progress := 0.49 * smoothstep(0.0, 2.65, t)
	progress += 0.08 * smoothstep(2.65, 4.72, t)
	progress += 0.25 * smoothstep(4.72, 6.30, t)
	progress += 0.18 * smoothstep(6.30, DRAGONFLY_CYCLE, t)
	var angle := progress * TAU
	var z := s.at.z + cos(angle) * (0.97 - 0.12 * i) + (i - 0.5) * 0.25
	var offset := _land._stream_width(z) * (sin(angle) * 0.36 + (i - 0.5) * 0.26)
	var hover := 0.69 + 0.17 * sin(angle) + 0.035 * sin(t * TAU * 9.0 / DRAGONFLY_CYCLE + i)
	var dip := smoothstep(4.8, 5.82, t) * (1.0 - smoothstep(5.84, 6.64, t))
	var p := _water(z, offset)
	p.y += lerpf(hover, 0.023, dip)
	return p

func _shoal(s: Site) -> void:
	var weight := s.fade * _day
	if weight <= 0.0:
		return
	for i in s.count:
		var a := _time * 0.56 + s.phase - float(i) * 0.215
		var p := _fish_path(s, a, i)
		var tangent := _fish_path(s, a + 0.037, i) - p
		var stroke := sin(_time * 13.4 + i * 0.85)
		var yaw := atan2(tangent.x, tangent.z) + stroke * 0.095
		var frame := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -atan2(tangent.y, Vector2(tangent.x, tangent.z).length()) * 0.5)
		var size := (0.77 - float(i % 3) * 0.10) * weight
		var offset := p.x - _land._stream_center_x(p.z)
		var surface := _water(p.z, offset).y
		var dx := 0.073 / (_land._stream_width(p.z) * 0.89)
		var dz := (_water(p.z + 0.04, p.x - _land._stream_center_x(p.z + 0.04)).y - surface) / 0.04
		# Store the surface plane and the actual depth together for both fish parts.
		var water := Color(surface - dx * p.x - dz * p.z, dx, dz, surface - p.y)
		_put("CreekFish", p, frame, size, water)
		var tail := frame * Basis(Vector3.UP, stroke * 0.62)
		_put("CreekFishTails", p - frame.z * 0.115 * size, tail, size, water)

func _fish_path(s: Site, a: float, i: int) -> Vector3:
	var z := s.at.z + cos(a) * (1.14 - 0.03 * i)
	var side := sin(a) * 0.29 + sin(a * 2.0 + i * 0.84) * 0.085 + float(i % 3 - 1) * 0.10
	var p := _water(z, side * _land._stream_width(z))
	var clearance := p.y - _land.get_surface_height(p.x, p.z)
	var depth := 0.125 + 0.040 * sin(a * 2.0 + float(i))
	p.y -= minf(depth, clearance * 0.64)
	return p

func _fish_material() -> ShaderMaterial:
	# The stylized brook surface is opaque. Project the underwater silhouettes
	# onto it with refracted parallax and normal depth testing against scenery.
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
varying float depth_tint;
void vertex() {
	vec4 water = INSTANCE_CUSTOM;
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 eye_ray = CAMERA_POSITION_WORLD - p;
	p.xz += clamp(eye_ray.xz / max(0.55, eye_ray.y) * water.a * 0.58, vec2(-0.18), vec2(0.18));
	p.y = water.r + water.g * p.x + water.b * p.z + 0.011 + VERTEX.y * 0.055;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	depth_tint = 1.0 - smoothstep(0.06, 0.25, water.a);
}
void fragment() {
	ALBEDO = mix(vec3(0.10, 0.46, 0.47), COLOR.rgb, 0.73);
	ALPHA = 0.30 + 0.29 * depth_tint;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat

func _jetty(s: Site, d: float, dt: float) -> void:
	if d<2.65 and s.wait<=0:
		s.triggered = true
		s.wait = _rng.randf_range(8,14)
	s.wait = maxf(0,s.wait-dt)
	if d>3.35:
		s.triggered = false
	s.reaction = move_toward(s.reaction,1.0 if s.triggered else 0.0,dt*(1.9 if s.triggered else 0.42))
	var glb_crab: bool = _using_glb.get("Crabs", false)
	for i in s.count:
		var side := s.direction if i%2==0 else -s.direction
		var stride := sin(_time*1.47+s.phase+2.5*i)
		var p := s.at+Vector3(-0.68+i*0.67+stride*0.19,0.0 if glb_crab else 0.082,side*(0.22+0.69*s.reaction))
		p.y += absf(sin(_time*17.0+i))*(0.012 if glb_crab else 0.016)
		var frame := Basis(Vector3.UP,side*PI*0.5+stride*0.26)*Basis(Vector3.BACK,sin(_time*17+i)*0.1)
		_put("Crabs",p,frame,s.fade*(1.0-0.42*s.reaction)*(1.0 if _clock.season!=3 else 0.73)*0.72)

# Sample the same slanted ribbon as IslandBuilder, away from the falls and bridge.
func _water(z: float, offset: float) -> Vector3:
	var x := _land._stream_center_x(z)
	var y := _land._meadow_height(x,z)-0.264+offset*0.073/(_land._stream_width(z)*0.89)
	return Vector3(x+offset,y,z)

func _pool(s: Site, d: float, dt: float) -> void:
	if _day<=0:
		return
	if d>5.6:
		s.visiting = false
	if d<3.85 and not s.visiting:
		s.visiting = true
		if not s.triggered and s.age<=0:
			s.wait = minf(s.wait,0.48)
	if not s.triggered:
		s.wait -= dt
		s.age = maxf(0,s.age-dt)
		if s.wait>0:
			return
		s.triggered = true
		s.age = 0
		s.direction *= -1.0
		s.phase = _rng.randf_range(0.66,0.91)
	s.age += dt
	var t := s.age/s.phase
	var size := s.fade*_day
	if t<1:
		var p := _water(s.at.z,lerpf(-0.53,0.53,t)*s.direction)
		p.y += 3.52*t*(1.0-t)-0.086
		var tilt := atan2(3.52*(1.0-2.0*t),1.06)
		var frame := Basis(Vector3.UP,PI if s.direction<0 else 0.0)*Basis(Vector3.BACK,tilt)
		_put("Trout",p,frame,size)
	for end in 2:
		var age := s.age-s.phase*end
		if age<0 or age>=1.02:
			continue
		var offset := (end*2-1)*0.53*s.direction
		var origin := _water(s.at.z,offset)
		var slope := (_water(s.at.z+0.05,offset).y-_water(s.at.z-0.05,offset).y)*10.0
		var frame := Basis(Vector3.RIGHT,-atan(slope))*Basis(Vector3.BACK,0.052)
		for j in 2:
			var radius := (age-0.14*j)*0.63
			if radius>0:
				_put("Ripples",origin+Vector3.UP*0.021,frame,size*radius*(1.0-smoothstep(0.86,1.02,age)))
		if age<0.46:
			for j in 7:
				var ray := Vector3.RIGHT.rotated(Vector3.UP,TAU*j/7.0)
				var drop := origin+ray*age*0.88+Vector3.UP*age*(2.3-5.0*age)
				_put("Spray",drop,Basis.IDENTITY,size*(1.0-age/0.46))
	if s.age>s.phase+1.05:
		s.triggered = false
		s.wait = _rng.randf_range(7.0,16.0)*(1.6 if _clock.season==3 else 1.0)
		s.age = 5.0

extends RefCounted
## One shadow caster for the sun and moon. Only outdoor material instances
## receive these uniforms. The title's sky shares the shader, not the settings.
const MIST := preload("res://shaders/mist.gdshader")
const NightLightsScript := preload("res://scripts/world/night_lights.gd")
const SKIP_DURATION := 1.35
const ATMOSPHERE_INTERVAL := 0.10
var _sun: DirectionalLight3D
var _env: Environment
var _sky: ShaderMaterial
var _mist: Array[ShaderMaterial] = []
var _office: Array[ShaderMaterial] = []
var night_lights: NightLightsScript
var _spray: StandardMaterial3D
var _elapsed := 0.0
var _skip_from := 0.0
var _skip_time := SKIP_DURATION
var visual_hour := 8.0
var rain_intensity := 0.0
var _base_fog_density := 0.72
var _base_fog_begin := 92.0
var _base_fog_end := 560.0

func setup(island: Node3D) -> void:
	_sun = island.find_children("*", "DirectionalLight3D", false, false)[0]
	_env = island.find_children("*", "WorldEnvironment", false, false)[0].environment
	_base_fog_density = _env.fog_density
	_base_fog_begin = _env.fog_depth_begin
	_base_fog_end = _env.fog_depth_end
	_sky = _env.sky.sky_material
	for mesh: MeshInstance3D in island.find_children("*","MeshInstance3D",true,false):
		var mat := mesh.material_override as ShaderMaterial
		if mat and mat.shader == MIST:
			_mist.append(mat)
	var spray := island.get_node_or_null("WaterfallSpray") as GPUParticles3D
	if spray and spray.draw_pass_1:
		_spray = spray.draw_pass_1.material as StandardMaterial3D
	var office := island.get_node("PostOfficeStep") as Node3D
	# Location of the lantern mounted left of the blue door, in the tread's frame.
	var lamp := office.to_global(Vector3(-1.03, 1.32, -0.09))
	var building: Node = island.post_office_spot.get_parent()
	for mesh: MeshInstance3D in building.find_children("*","MeshInstance3D",true,false):
		if mesh.get_parent() is InteractableSpot:
			continue
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i) as ShaderMaterial
			if mat:
				mat.set_shader_parameter("porch_lamp", lamp)
				_office.append(mat)
	night_lights = NightLightsScript.new()
	night_lights.build_home_trio(island)
	_apply(visual_hour)

func skip() -> void:
	_skip_from = visual_hour
	_skip_time = 0.0

func set_rain_intensity(value: float) -> void:
	var clamped := clampf(value, 0.0, 1.0)
	if absf(clamped - rain_intensity) > 0.0015:
		rain_intensity = clamped
		if _sun and _env and _sky:
			_apply(visual_hour)

func update(delta: float, hour: float) -> void:
	_elapsed += delta
	if _skip_time < SKIP_DURATION:
		_skip_time = minf(SKIP_DURATION, _skip_time + delta)
		var span := fposmod(hour - _skip_from, 24.0)
		visual_hour = fposmod(_skip_from + span * smoothstep(0.0, SKIP_DURATION, _skip_time), 24.0)
	else:
		visual_hour = hour
		# The shadow map and sky disk follow the render clock, even between
		# the more expensive fog, colour and lantern updates.
		if _elapsed < ATMOSPHERE_INTERVAL:
			_apply_direction(visual_hour)
			return
	_elapsed = 0.0
	_apply(visual_hour)

func _apply_direction(hour: float) -> void:
	var arc := (hour - 6.0) * PI / 12.0
	var altitude := 15.0 + 53.0 * maxf(0.0, sin(arc)) + 23.0 * maxf(0.0, -sin(arc))
	_sun.rotation_degrees = Vector3(-altitude, hour * 15.0 - 172.0, 0.0)
	_sky.set_shader_parameter("sky_light_dir", _sun.global_basis.z)

func _apply(hour: float) -> void:
	_apply_direction(hour)
	var dawn := smoothstep(4.3, 6.25, hour) * (1.0 - smoothstep(6.25, 9.75, hour))
	var dusk := smoothstep(15.5, 18.0, hour) * (1.0 - smoothstep(18.0, 20.5, hour))
	var night := 1.0 - smoothstep(4.5, 6.7, hour) + smoothstep(18.1, 20.5, hour)
	var warmth := dawn * 0.55 + dusk
	var r := rain_intensity
	var sun_col := Color("fff9ec").lerp(Color("ffb17a"), warmth).lerp(Color("9fbbff"), night)
	var sun_energy := lerpf(1.0 - 0.12 * warmth, 0.37, night)
	var amb_col := Color("bedefa").lerp(Color("eebeda"), warmth).lerp(Color("8b9edb"), night)
	var amb_energy := lerpf(0.46, 0.29, night)
	var fog := Color("a0d8fd").lerp(Color("f9b790"), warmth).lerp(Color("394f82"), night)
	var fog_energy := lerpf(1.0, 0.72, night)
	var silver := Color.WHITE.lerp(Color("ffc599"), warmth).lerp(Color("647fb7"), night)

	if r > 0.0005:
		# Luminous Miyazaki early-summer sunshower softness (cool silver-celadon mist, never dark muddy gray)
		sun_col = sun_col.lerp(Color("d6eaf8"), r * 0.34)
		sun_energy *= lerpf(1.0, 0.78, r)
		amb_col = amb_col.lerp(Color("b6d8ea"), r * 0.38)
		amb_energy += 0.07 * r
		fog = fog.lerp(Color("9dc6df").lerp(Color("3b5179"), night), r * 0.44)
		silver = silver.lerp(Color("c4dceb"), r * 0.35)
		_env.fog_density = clampf(lerpf(_base_fog_density, minf(_base_fog_density + 0.14, 0.88), r), 0.0, 1.0)
		_env.fog_depth_begin = lerpf(_base_fog_begin, _base_fog_begin * 0.60, r)
		_env.fog_depth_end = lerpf(_base_fog_end, _base_fog_end * 0.68, r)
	else:
		_env.fog_density = _base_fog_density
		_env.fog_depth_begin = _base_fog_begin
		_env.fog_depth_end = _base_fog_end

	_sun.light_color = sun_col
	_sun.light_energy = sun_energy
	_env.ambient_light_color = amb_col
	_env.ambient_light_energy = amb_energy
	_env.fog_light_color = fog
	_env.fog_light_energy = fog_energy
	_sky.set_shader_parameter("day_cycle", Vector3(dawn, dusk, night))
	for mat in _mist:
		mat.set_shader_parameter("mist_tint", silver)
	if _spray:
		_spray.albedo_color = Color("ecffff") * silver
	var lamp_drive := clampf(maxf(night + dusk * 0.42, r * 0.48), 0.0, 1.0)
	for mat in _office:
		mat.set_shader_parameter("lamp_energy", smoothstep(0.0, 0.8, lamp_drive))
	if night_lights:
		night_lights.apply_night(lamp_drive)

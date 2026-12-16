extends Node3D
## Gentle Sika Deer trio roaming Emerald Forest's sunlit glades.
## Supports curious head-tracking, grazing, brief affectionate following, and
## tactile world-space petting with joyful hop, tail wag, heart/sparkle burst,
## and a soft woodland chime.

const Animals := preload("res://scripts/scenery/encounters/animals.gd")
const DeerVisual := preload("res://scripts/life/art/deer_visual.gd")
const ForestRoute := preload("res://scripts/scenery/emerald_forest/route.gd")
const PostalCopy := preload("res://scripts/story/postal_copy.gd")
const PostmanRigModifierScript := preload("res://scripts/postman_rig_modifier.gd")

const GLANCE_DISTANCE := 4.4
const PET_DISTANCE := 2.25
const FOLLOW_MIN := 1.85
const FOLLOW_MAX := 4.6
const ROAM_RADIUS := 2.7
const RETREAT_DISTANCE := 2.9

enum State { GRAZE_FERNS, ALERT_LISTEN, GLADE_STROLL, DRINK_CREEK }

# Each herd member has its own dry approach to the brook. The last point is
# computed from the bank so the hooves stay on land even when the nose dips.
const HERD := [
	{"id": "doe", "home": Vector2(-7.2, 0.1), "roam": Vector2(-5.5, -1.4),
		"bank_z": -1.8, "bank_side": -1.0, "yaw": 0.45, "kind": "doe"},
	{"id": "fawn", "home": Vector2(-5.6, 0.3), "roam": Vector2(-7.8, -1.2),
		"bank_z": 0.5, "bank_side": -1.0, "yaw": -0.65, "kind": "fawn"},
	{"id": "stag", "home": Vector2(4.4, 3.2), "roam": Vector2(6.2, 2.5),
		"bank_z": 4.25, "bank_side": 1.0, "yaw": -1.25, "kind": "stag"},
]

class Deer extends StaticBody3D:
	var deer_id: String
	var deer_kind: String
	var visual: DeerVisual
	var home: Vector2
	var roam: Vector2
	var rest_yaw: float
	var state := State.GRAZE_FERNS
	var stops: Array[Vector2] = []
	var stop := 1
	var stopped_at := 0
	var route_direction := 1
	var retreat_goal := Vector2.ZERO
	var retreat_time := 0.0
	var retreat_cooldown := 0.0
	var water_v := Vector2.ZERO
	var drink_pose := 0.0
	var alert_pose := 0.0
	var gait := 0.0
	var animated_meshes: Array[MeshInstance3D] = []
	var walking := false
	var grazing := true
	var attentive := false
	var placed := false
	var state_timer := 3.5
	var pet_cooldown := 0.0
	var affection_timer := 0.0
	var pet_count := 0
	var seed_phase := 0.0

var focused := true
var _player: PlayerPostman
var _clock: RefCounted
var _herd: Array[Deer] = []
var _time: float = 0.0
var _chime_player: AudioStreamPlayer
var _chime_stream: AudioStreamWAV
var _ground_ray := PhysicsRayQueryParameters3D.new()
var _clearance := PhysicsShapeQueryParameters3D.new()
var _ripples: MultiMesh
var _ripple_count := 0

func setup(island: IslandBuilder, player: PlayerPostman, clock: RefCounted) -> void:
	_player = player
	_clock = clock
	_build_chime_audio()
	_build_ripples()
	_ground_ray.collision_mask = 2
	_clearance.collision_mask = 1
	_clearance.shape = SphereShape3D.new()

	# Dedicated non-seasonal paint material (season_role = 0) so deer coats stay warm year-round.
	var deer_mat: ShaderMaterial = island._paint(0.0, 0.90)

	for i in HERD.size():
		var spec: Dictionary = HERD[i]
		var deer := Deer.new()
		deer.name = "ForestDeer_" + String(spec["id"])
		deer.deer_id = String(spec["id"])
		deer.deer_kind = String(spec["kind"])
		deer.home = ForestRoute.CENTER + (spec["home"] as Vector2)
		deer.roam = ForestRoute.CENTER + (spec["roam"] as Vector2)
		var bank_z := float(spec["bank_z"])
		var bank_side := float(spec["bank_side"])
		var brook_x := ForestRoute.brook_center_x(bank_z)
		var half_width := ForestRoute.brook_half_width(bank_z)
		var bank := Vector2(brook_x + bank_side * half_width * 1.10, bank_z)
		deer.water_v = Vector2(brook_x + bank_side * half_width * 0.51, bank_z)
		deer.stops.assign([deer.home, deer.roam, ForestRoute.CENTER + bank])
		if deer.deer_kind == "stag":
			deer.stops.insert(2, ForestRoute.CENTER + Vector2(1.0, 4.25))
		elif deer.deer_kind == "fawn":
			deer.stops.insert(2, ForestRoute.CENTER + Vector2(-5.1, 0.5))
		deer.rest_yaw = float(spec["yaw"])
		deer.seed_phase = float(i) * 2.17 + 0.4
		deer.state_timer = 2.8 + float(i) * 1.4
		deer.rotation.y = deer.rest_yaw
		deer.position = Vector3(deer.home.x, ForestRoute.BASE, deer.home.y)
		deer.collision_layer = 0
		deer.collision_mask = 0
		deer.hide()
		add_child(deer)
		deer.add_to_group("forest_deer")

		var shape := CapsuleShape3D.new()
		var sc := 0.72 if deer.deer_kind == "fawn" else (1.12 if deer.deer_kind == "stag" else 1.0)
		shape.radius = 0.30 * sc
		shape.height = 1.05 * sc
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position.y = shape.height * 0.5
		deer.add_child(col)

		deer.visual = DeerVisual.new()
		deer.add_child(deer.visual)
		deer.visual.setup(deer.deer_kind, deer_mat)
		if deer.visual._using_glb:
			var ear_line := 0.68 if deer.deer_kind == "stag" else 0.78
			deer.animated_meshes = Animals.attach_pose(deer.visual._body_pivot, deer.visual._glb_model,
				Vector4(0.53, 0.49, 0.20, ear_line))
		_herd.append(deer)

func _place(deer: Deer, point: Vector2) -> bool:
	var p := Vector3(point.x, ForestRoute.BASE, point.y)
	_ground_ray.from = p + Vector3.UP * 8.0
	_ground_ray.to = p - Vector3.UP * 4.0
	var hit := get_world_3d().direct_space_state.intersect_ray(_ground_ray)
	if hit.is_empty() or hit.normal.y < 0.86:
		return false
	deer.global_position = hit.position
	deer.placed = true
	deer.collision_layer = 1
	deer.reset_physics_interpolation()
	deer.show()
	return true

func _physics_process(delta: float) -> void:
	if not _player or not _clock:
		return
	var paused: bool = _clock.paused or not focused
	if not paused:
		_time += delta
		_ripple_count = 0

	for deer in _herd:
		if not deer.placed and not _place(deer, deer.home):
			continue
		if not paused:
			_tick_deer(deer, delta)

	if not paused:
		_ripples.visible_instance_count = _ripple_count

func _tick_deer(deer: Deer, dt: float) -> void:
	deer.pet_cooldown = maxf(0.0, deer.pet_cooldown - dt)
	deer.affection_timer = maxf(0.0, deer.affection_timer - dt)
	deer.retreat_cooldown = maxf(0.0, deer.retreat_cooldown - dt)
	var rel := _player.global_position - deer.global_position
	var dist := rel.length()
	var nearby := dist < GLANCE_DISTANCE and absf(rel.y) < 1.5
	var speed := _player.velocity.slide(Vector3.UP).length()
	var happy := deer.visual.is_happy()
	var facing := deer.rotation.y
	var walk_speed := 0.94 if deer.deer_kind == "fawn" else 0.80
	deer.attentive = nearby or happy
	deer.walking = false

	if happy:
		facing = atan2(rel.x, rel.z)
	elif nearby or deer.retreat_time > 0.0:
		if deer.state != State.ALERT_LISTEN:
			deer.state = State.ALERT_LISTEN
			deer.state_timer = 1.25
		var sprinting := speed > lerpf(_player.walk_speed, _player.sprint_speed, 0.42)
		var closing := _player.velocity.dot(-rel.normalized()) > 0.6
		if sprinting and closing and dist < RETREAT_DISTANCE and nearby and deer.retreat_cooldown <= 0.0:
			_begin_retreat(deer, rel)
		facing = atan2(rel.x, rel.z) - 0.19 * sin(_time * 1.8 + deer.seed_phase)
		if deer.retreat_time > 0.0:
			deer.retreat_time -= dt
			facing = _yaw_to(deer, deer.retreat_goal)
			_go(deer, deer.retreat_goal, facing, dt * 1.82)
			if _xz(deer.global_position).distance_to(deer.retreat_goal) < 0.12:
				deer.retreat_time = 0.0
		elif deer.affection_timer > 0.0 and not sprinting and dist > FOLLOW_MIN and dist < FOLLOW_MAX:
			var start := _xz(deer.global_position)
			var toward := _xz(_player.global_position)
			var goal := toward.move_toward(start, FOLLOW_MIN)
			if _in_glade(deer, goal):
				facing = _yaw_to(deer, goal)
				_go(deer, goal, facing, dt * walk_speed * 0.76)
	else:
		deer.state_timer -= dt
		match deer.state:
			State.ALERT_LISTEN:
				if deer.state_timer <= 0.0:
					deer.state = State.GRAZE_FERNS
					deer.state_timer = 3.0 + deer.seed_phase * 0.35
			State.GRAZE_FERNS:
				if deer.state_timer <= 0.0:
					deer.state = State.GLADE_STROLL
					deer.state_timer = 14.0
			State.GLADE_STROLL:
				var target := deer.stops[deer.stop]
				facing = _yaw_to(deer, target)
				_go(deer, target, facing, dt * walk_speed)
				if _xz(deer.global_position).distance_to(target) < 0.11:
					_arrive(deer)
				elif deer.state_timer <= 0.0:
					# An obstruction may temporarily close the trail. Rejoin it at the last safe stop.
					deer.stop = deer.stopped_at
					deer.route_direction *= -1
					deer.state = State.GRAZE_FERNS
					deer.state_timer = 3.0
			State.DRINK_CREEK:
				facing = _yaw_to(deer, ForestRoute.CENTER + deer.water_v)
				if deer.state_timer <= 0.0:
					deer.state = State.GLADE_STROLL
					deer.state_timer = 14.0

	deer.grazing = not happy and deer.state == State.GRAZE_FERNS
	deer.rotation.y = rotate_toward(deer.rotation.y, facing, dt * (5.0 if deer.retreat_time > 0.0 else 3.4))
	var look_local := deer.to_local(_player.global_position + Vector3.UP * 1.0)
	var drinking := not happy and deer.state == State.DRINK_CREEK
	deer.visual.tick(dt, deer.walking, deer.grazing or drinking, deer.attentive and not deer.walking, look_local, _time, deer.seed_phase)
	_pose(deer, dt, drinking, happy)

func _arrive(deer: Deer) -> void:
	deer.stopped_at = deer.stop
	if deer.stop == 0 or deer.stop == deer.stops.size() - 1:
		deer.route_direction = 1 if deer.stop == 0 else -1
	deer.stop += deer.route_direction
	if deer.stopped_at == deer.stops.size() - 1:
		deer.state = State.DRINK_CREEK
		deer.state_timer = 4.2
	else:
		deer.state = State.GRAZE_FERNS
		deer.state_timer = (6.0 if _clock.period == 3 else 3.8) + fmod(deer.seed_phase, 2.3)

func _begin_retreat(deer: Deer, rel: Vector3) -> void:
	var start := _xz(deer.global_position)
	var away := -Vector2(rel.x, rel.z).normalized()
	if away.is_zero_approx():
		away = Vector2(sin(deer.rotation.y), cos(deer.rotation.y))
	deer.retreat_cooldown = 4.0
	for length: float in [1.85, 0.90]:
		for offset: float in [0.0, 0.61, -0.61, 1.1, -1.1]:
			var axis := away.rotated(offset)
			var goal := start + axis * length
			if not _in_glade(deer, goal):
				continue
			if _step_ground(deer, start + axis * 0.34).is_finite() and _step_ground(deer, goal).is_finite():
				deer.retreat_goal = goal
				deer.retreat_time = 1.75
				return

func _in_glade(deer: Deer, point: Vector2) -> bool:
	var start := deer.stops[deer.stopped_at]
	var end := deer.stops[deer.stop]
	var near := start if start == end else Geometry2D.get_closest_point_to_segment(point, start, end)
	return point.distance_to(near) < ROAM_RADIUS

func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)

func _yaw_to(deer: Deer, goal: Vector2) -> float:
	var offset := goal - _xz(deer.global_position)
	return atan2(offset.x, offset.y)

func _go(deer: Deer, target: Vector2, facing: float, step: float) -> void:
	if absf(angle_difference(deer.rotation.y, facing)) > 0.72:
		return
	var start := _xz(deer.global_position)
	var next := start.move_toward(target, step)
	if start.distance_squared_to(next) < 0.000001:
		return
	var ground := _step_ground(deer, next)
	if ground.is_finite() and absf(ground.y - deer.global_position.y) < 0.14:
		deer.global_position = ground
		deer.walking = true

func _step_ground(deer: Deer, point: Vector2) -> Vector3:
	var local := point - ForestRoute.CENTER
	if ForestRoute.norm_distance(local) > 0.86 or ForestRoute.brook_depth(local) > 0.025:
		return Vector3.INF
	var y := ForestRoute.BASE + ForestRoute.surface(local).y
	_ground_ray.from = Vector3(point.x, y + 0.65, point.y)
	_ground_ray.to = _ground_ray.from - Vector3.UP * 1.18
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(_ground_ray)
	if hit.is_empty() or hit.normal.y < 0.86 or absf(hit.position.y - y) > 0.25:
		return Vector3.INF
	var ground: Vector3 = hit.position
	var r := 0.34 * deer.visual.model_scale
	(_clearance.shape as SphereShape3D).radius = r
	_clearance.exclude = [deer.get_rid(), _player.get_rid()]
	_clearance.transform = Transform3D(Basis.IDENTITY, ground + Vector3.UP * (r + 0.16))
	if not space.intersect_shape(_clearance, 1).is_empty():
		return Vector3.INF
	return ground

func _pose(deer: Deer, dt: float, drinking: bool, happy: bool) -> void:
	var visual := deer.visual
	var blend := 1.0 - exp(-dt * 6.0)
	deer.drink_pose = lerpf(deer.drink_pose, 1.0 if drinking else 0.0, blend)
	var alert := deer.state == State.ALERT_LISTEN and not deer.walking and not happy
	deer.alert_pose = lerpf(deer.alert_pose, 1.0 if alert else 0.0, blend)
	var lap := sin(_time * 7.0 + deer.seed_phase) * 0.025
	if visual._using_glb:
		var dip := (0.23 + lap) * deer.drink_pose
		visual._body_pivot.rotation.x += dip - deer.alert_pose * 0.075
		visual._body_pivot.position.y += dip * 0.35
		deer.gait = move_toward(deer.gait, 1.0 if deer.walking else 0.0, dt * 7.0)
		var graze := 0.57 + sin(_time * 5.2 + deer.seed_phase) * 0.055 if deer.grazing else 0.0
		var head_pitch := graze + deer.drink_pose * (0.85 + lap) - deer.alert_pose * 0.18
		var head_yaw := deer.alert_pose * 0.21 * sin(_time * 1.5 + deer.seed_phase)
		var tail := sin(_time * (7.2 if deer.grazing else 4.5) + deer.seed_phase) * (0.20 if deer.grazing else 0.07)
		var ears := deer.alert_pose * 0.20 + 0.14 * pow(maxf(0.0, sin(_time * 1.6 + deer.seed_phase)), 12.0)
		Animals.set_pose(deer.animated_meshes, Vector4(head_pitch, head_yaw, tail, ears), Vector2(visual._walk_phase, deer.gait))
	else:
		visual._neck_pivot.rotation.x += deer.drink_pose * (0.30 + lap)
		visual._ear_l.rotation.x += deer.alert_pose * 0.15
		visual._ear_r.rotation.x += deer.alert_pose * 0.15
		if deer.grazing:
			visual._tail_pivot.rotation.y += sin(_time * 9.5 + deer.seed_phase) * 0.11
	if drinking and deer.drink_pose > 0.70 and deer.global_position.distance_to(_player.global_position) < 18.0:
		_put_ripples(deer)

func _build_ripples() -> void:
	_ripples = MultiMesh.new()
	_ripples.transform_format = MultiMesh.TRANSFORM_3D
	_ripples.mesh = Animals.new().ripple()
	_ripples.instance_count = HERD.size() * 2
	_ripples.visible_instance_count = 0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.81, 1.0, 0.93, 0.40)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var batch := MultiMeshInstance3D.new()
	batch.name = "DeerDrinkRipples"
	batch.multimesh = _ripples
	batch.material_override = mat
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(batch)

func _put_ripples(deer: Deer) -> void:
	var z := deer.water_v.y
	var center := Vector2(ForestRoute.brook_center_x(z), z)
	# Match the stepped water ribbon in the range of the three drinking spots.
	var y := ForestRoute.BASE + ForestRoute.terrace_height(center) - 0.28
	y -= 0.06 * smoothstep(-1.4, -0.5, z) + 0.05 * smoothstep(3.8, 4.8, z)
	var p := ForestRoute.CENTER + deer.water_v
	for i in 2:
		var age := fposmod(4.2 - deer.state_timer - float(i) * 0.23, 1.08)
		var radius := (0.035 + age * 0.22) * (1.0 - smoothstep(0.65, 1.08, age))
		if radius > 0.015:
			var xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * radius), to_local(Vector3(p.x, y + 0.019, p.y)))
			_ripples.set_instance_transform(_ripple_count, xf)
			_ripple_count += 1

func nearest() -> Deer:
	var closest: Deer
	var limit := GLANCE_DISTANCE
	for deer in _herd:
		if not deer.placed:
			continue
		var diff := _player.global_position - deer.global_position
		var dist := diff.length()
		if dist < limit and absf(diff.y) < 1.35:
			closest = deer
			limit = dist
	return closest

func in_reach(deer: Deer) -> bool:
	if not deer or not deer.placed or not _player or not _player.is_on_floor():
		return false
	if deer.pet_cooldown > 0.0:
		return false
	var diff := _player.global_position - deer.global_position
	return diff.length() <= PET_DISTANCE and absf(diff.y) < 1.35

func prompt(deer: Deer) -> String:
	if not deer:
		return ""
	return String(PostalCopy.DEER_PROMPTS.get(deer.deer_kind, PostalCopy.DEER_PROMPTS["doe"]))

func pet(deer: Deer) -> bool:
	if not in_reach(deer):
		return false
	deer.pet_count += 1
	deer.pet_cooldown = 1.65
	deer.affection_timer = 14.0
	deer.grazing = false
	deer.visual.trigger_pet()

	# Turn the postman's visual root gently toward the deer and perform a friendly wave/pet gesture.
	var toward := deer.global_position - _player.global_position
	if _player._visual_root and Vector2(toward.x, toward.z).length_squared() > 0.001:
		_player._visual_root.rotation.y = atan2(toward.x, toward.z)
	_player.trigger_emote(PostmanRigModifierScript.Emote.WAVE)
	_play_chime(deer.deer_kind)
	return true

func get_deer(id: String) -> Deer:
	for deer in _herd:
		if deer.deer_id == id:
			return deer
	return null

func _build_chime_audio() -> void:
	# Synthesize a delicate, warm two-note woodland chime (zero external file dependency).
	const RATE := 22050
	const DURATION := 0.55
	var samples := int(RATE * DURATION)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var t := float(i) / float(RATE)
		# Soft pentatonic bell pair (E5 -> B5) with warm exponential decay.
		var env1 := exp(-t * 7.5) * smoothstep(0.0, 0.012, t)
		var note1 := sin(TAU * 659.25 * t) * 0.55 + sin(TAU * 1318.5 * t) * 0.16
		var t2 := maxf(0.0, t - 0.095)
		var env2 := exp(-t2 * 6.8) * smoothstep(0.0, 0.014, t2) if t >= 0.095 else 0.0
		var note2 := sin(TAU * 987.77 * t2) * 0.50 + sin(TAU * 1975.53 * t2) * 0.14
		var sample := clampf((note1 * env1 + note2 * env2) * 0.34, -1.0, 1.0)
		var v := int(round(sample * 32767.0))
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF

	_chime_stream = AudioStreamWAV.new()
	_chime_stream.format = AudioStreamWAV.FORMAT_16_BITS
	_chime_stream.mix_rate = RATE
	_chime_stream.stereo = false
	_chime_stream.data = data

	_chime_player = AudioStreamPlayer.new()
	_chime_player.name = "DeerChime"
	_chime_player.stream = _chime_stream
	_chime_player.volume_db = -10.5
	add_child(_chime_player)

func _play_chime(kind: String) -> void:
	if not _chime_player:
		return
	match kind:
		"fawn":
			_chime_player.pitch_scale = 1.18
		"stag":
			_chime_player.pitch_scale = 0.88
		_:
			_chime_player.pitch_scale = 1.0
	_chime_player.play()

extends Node3D
class_name FriendlyAnimals

## Brings cozy small animals to life across Windbell Meadow & Farwind Windmill:
##   1. 白帆邮局小橘猫 ("post_cat") strolling & sunning beside the Post Office garden lane
##   2. 远风风车岛绵羊群 ("sheep") bound dynamically to the 4 fluffy pasture sheep on Windmill Island
## Supports curious look/turning, tactile E-key petting with joyful bounce, heart/sparkle
## particles, soft synthesized purr/bell chimes, and warm non-blocking reaction banners.

const AnimalMeshes := preload("res://scripts/scenery/encounters/animals.gd")
const CatVisualScript := preload("res://scripts/life/art/cat_visual.gd")
const WindRoute := preload("res://scripts/scenery/windmill_island/route.gd")
const Copy := preload("res://scripts/story/outer_life_copy.gd")
const PostmanRigModifierScript := preload("res://scripts/postman_rig_modifier.gd")
const AudioSettingsScript := preload("res://scripts/systems/audio_settings.gd")

signal animal_petted(animal_kind: String, reaction_text: String)

const GLANCE_DISTANCE := 3.9
const PET_DISTANCE := 2.15

enum CatState { SUNBATHE_NAP, STRETCH_GROOM, PATROL_STROLL, CURIOUS_GREET }
enum SheepState { GRAZE, WANDER_PASTURE, REST_BLEAT, CURIOUS_APPROACH }

const CAT_HOME := Vector2(5.15, -0.55)
# The first stop is resolved from the physical post office step at setup.
# The route follows the garden lane down to the postbox and the east lookout.
const CAT_WALK := [
	Vector2(10.75, -8.50), Vector2(10.1, -8.4), Vector2(9.0, -5.9),
	Vector2(7.72, -4.15), Vector2(5.8, -3.9), CAT_HOME, Vector2(6.4, 1.4),
	Vector2(7.65, 2.23), Vector2(9.8, 3.96), Vector2(12.4, 5.08), Vector2(14.85, 5.43),
]
const CAT_HOME_STOP := 6
const CAT_POSTBOX_STOP := 8
const SHEEP_ROAM_RADIUS := 1.2

class PetAnimal extends Node3D:
	var animal_id: String = ""
	var animal_kind: String = "" # "post_cat" or "sheep"
	var target_node: Node3D # Cat body or PastureSheep holder
	var cat_visual: CatVisualScript
	var base_yaw := 0.0
	var home_xz := Vector2.ZERO
	var ground := Vector3.ZERO
	var goal := Vector2.ZERO
	var detour := Vector2.INF
	var state := 0
	var state_timer := 3.2
	var state_age := 0.0
	var attention := 0.0
	var greet_cooldown := 0.0
	var pose := Vector3.ZERO
	var gait := 0.0
	var animated_meshes: Array[MeshInstance3D] = []
	var flock_index := 0
	var stop := CAT_HOME_STOP
	var route_direction := -1
	var porch_at_night := false
	var pet_cooldown := 0.0
	var happy_timer := 0.0
	var affection_timer := 0.0
	var pet_count := 0
	var seed_phase := 0.0
	var particles: Array[Dictionary] = []

var focused := true
var _player: PlayerPostman
var _clock: RefCounted
var _island: IslandBuilder
var _animals: Array[PetAnimal] = []
var _by_id: Dictionary = {}
var _time: float = 0.0
var _reaction_idx := {"post_cat": 0, "sheep": 0}
var _purr_player: AudioStreamPlayer
var _bell_player: AudioStreamPlayer
var _purr: AudioStreamWAV
var _meow: AudioStreamWAV
var _bleat: AudioStreamWAV
var _step: Node3D
var _cat_route: Array[Vector2] = []
var _ground_ray := PhysicsRayQueryParameters3D.new()
var _clearance := PhysicsShapeQueryParameters3D.new()

func setup(island: IslandBuilder, player: PlayerPostman, clock: RefCounted) -> void:
	_island = island
	_player = player
	_clock = clock
	_step = island.get_node_or_null("PostOfficeStep") as Node3D
	var porch := _step.to_global(Vector3(-0.35, 0.09, 0.11)) if _step else Vector3(11.2, 0.0, -9.0)
	_cat_route.append(Vector2(porch.x, porch.z))
	_cat_route.append_array(CAT_WALK)
	_ground_ray.collision_mask = 2
	_clearance.collision_mask = 1
	_clearance.exclude = [player.get_rid()]
	_clearance.shape = SphereShape3D.new()
	_build_audio()
	_spawn_post_cat()
	_bind_windmill_sheep()

func _spawn_post_cat() -> void:
	var cat := PetAnimal.new()
	cat.name = "PostOfficeCat"
	cat.animal_id = "post_cat"
	cat.animal_kind = "post_cat"
	cat.home_xz = CAT_HOME
	cat.base_yaw = -2.2
	cat.seed_phase = 0.7
	cat.state_timer = 4.2
	var cy := _island.get_surface_height(CAT_HOME.x, CAT_HOME.y)
	cat.position = Vector3(CAT_HOME.x, cy, CAT_HOME.y)
	cat.ground = cat.position
	cat.rotation.y = cat.base_yaw
	add_child(cat)
	cat.add_to_group("friendly_animals")

	cat.cat_visual = CatVisualScript.new()
	cat.add_child(cat.cat_visual)
	cat.cat_visual.setup()
	if cat.cat_visual.is_using_glb():
		cat.animated_meshes = AnimalMeshes.attach_pose(cat.cat_visual._body_pivot, cat.cat_visual._glb_model,
			Vector4(0.56, 0.52, 0.31, 0.79))
	cat.target_node = cat

	_animals.append(cat)
	_by_id[cat.animal_id] = cat

func _bind_windmill_sheep() -> void:
	if not is_inside_tree():
		return
	var sheep_nodes := get_tree().get_nodes_in_group("pasture_sheep")
	for i in range(sheep_nodes.size()):
		var holder := sheep_nodes[i] as Node3D
		if not holder:
			continue
		var animal := PetAnimal.new()
		animal.name = "WindmillSheepCtrl_%d" % i
		animal.animal_id = "sheep_%d" % i
		animal.animal_kind = "sheep"
		animal.target_node = holder
		holder.set_meta("ai_driven", true)
		animal.ground = holder.global_position
		animal.home_xz = Vector2(animal.ground.x, animal.ground.z)
		animal.base_yaw = holder.rotation.y
		if holder.get_child_count() > 0 and holder.get_child(0) is Node3D:
			animal.animated_meshes = AnimalMeshes.attach_pose(holder, holder.get_child(0), Vector4(0.65, 0.64, 0.17, 0.70))
		animal.flock_index = i
		animal.state_timer = 5.0 + 0.6 * float(i % 2)
		animal.seed_phase = float(holder.get_meta("phase", float(i) * 1.5))
		add_child(animal)
		animal.add_to_group("friendly_animals")
		_animals.append(animal)
		_by_id[animal.animal_id] = animal

func _animal_world_pos(a: PetAnimal) -> Vector3:
	if is_instance_valid(a.target_node):
		return a.target_node.global_position
	return a.global_position

func _physics_process(delta: float) -> void:
	if not _player or not _clock:
		return
	var paused: bool = _clock.paused or not focused
	if not paused:
		_time += delta

	for a in _animals:
		if not is_instance_valid(a.target_node):
			continue
		if paused:
			continue
		a.pet_cooldown = maxf(0.0, a.pet_cooldown - delta)
		a.happy_timer = maxf(0.0, a.happy_timer - delta)
		a.affection_timer = maxf(0.0, a.affection_timer - delta)
		a.greet_cooldown = maxf(0.0, a.greet_cooldown - delta)
		a.state_age += delta

		var rel := _player.global_position - _animal_world_pos(a)
		var dist := rel.length()
		var attentive := dist < GLANCE_DISTANCE and absf(rel.y) < 1.6
		var calm := attentive and _player.velocity.slide(Vector3.UP).length() < 0.65
		a.attention = move_toward(a.attention, 1.0 if calm else 0.0, delta * 2.4)
		if a.animal_kind == "post_cat":
			_tick_cat(a, delta, rel, dist, attentive)
		else:
			_tick_sheep(a, delta, rel, dist, attentive)

func _set_state(a: PetAnimal, state: int, duration: float) -> void:
	a.state = state
	a.state_timer = duration
	a.state_age = 0.0
	a.detour = Vector2.INF

func _tick_cat(cat: PetAnimal, dt: float, rel: Vector3, dist: float, attentive: bool) -> void:
	var night: bool = _clock.period == 3
	var happy := cat.cat_visual.is_happy()
	var walking := false
	var facing := cat.rotation.y
	if happy:
		facing = atan2(rel.x, rel.z)
	elif cat.state != CatState.CURIOUS_GREET and cat.greet_cooldown <= 0.0 and attentive:
		var following := cat.affection_timer > 0.0 and dist > 1.48 and dist < 3.7
		if cat.attention >= 0.9 or following:
			_set_state(cat, CatState.CURIOUS_GREET, 2.35)
			cat.greet_cooldown = 3.0 if following else 11.0
			cat.goal = _approach_goal(cat, 0.76, 1.48)
			if not following:
				_play_sound(true, true)
	if not happy and cat.state != CatState.CURIOUS_GREET and night != cat.porch_at_night:
		cat.porch_at_night = night
		cat.route_direction = -1 if night else 1
		_set_state(cat, CatState.PATROL_STROLL, 0.0)

	if not happy:
		cat.state_timer -= dt
		match cat.state:
			CatState.SUNBATHE_NAP:
				if cat.state_timer <= 0.0:
					_set_state(cat, CatState.STRETCH_GROOM, 2.7)
			CatState.STRETCH_GROOM:
				if cat.state_timer <= 0.0:
					if night and cat.stop == 0:
						_set_state(cat, CatState.SUNBATHE_NAP, 13.0)
					else:
						_set_state(cat, CatState.PATROL_STROLL, 0.0)
			CatState.PATROL_STROLL:
				var target := _cat_route[cat.stop]
				if _xz(cat.ground).distance_to(target) < 0.10:
					if cat.stop == 0 or cat.stop == _cat_route.size() - 1:
						cat.route_direction = 1 if cat.stop == 0 and not night else -1
						if cat.stop != 0 or not night:
							cat.stop += cat.route_direction
						_set_state(cat, CatState.SUNBATHE_NAP, 13.0 if night else 5.0)
					else:
						if cat.stop == CAT_POSTBOX_STOP and not night:
							_set_state(cat, CatState.STRETCH_GROOM, 2.6)
						cat.stop += cat.route_direction
				else:
					if _xz(cat.ground).distance_to(cat.detour) < 0.085:
						cat.detour = Vector2.INF
					var next_stop := cat.detour if cat.detour.is_finite() else target
					facing = _yaw_to(cat.ground, next_stop)
					walking = _walk(cat, next_stop, facing, dt * (1.16 if night else 1.03), true)
					if not walking and absf(angle_difference(cat.rotation.y, facing)) < 0.55 and cat.state_timer <= 0.0:
						cat.detour = _cat_detour(cat, target)
						cat.state_timer = 0.36
			CatState.CURIOUS_GREET:
				facing = atan2(rel.x, rel.z)
				if attentive and dist > 1.42 and cat.state_age < 1.15:
					walking = _walk(cat, cat.goal, facing, dt * 1.38, true)
				if not attentive or cat.state_timer <= 0.0:
					_set_state(cat, CatState.STRETCH_GROOM, 1.25)

	cat.rotation.y = rotate_toward(cat.rotation.y, facing, dt * 5.0)
	var greeting := cat.state == CatState.CURIOUS_GREET
	var look := cat.to_local(_player.global_position + Vector3.UP * 0.85)
	cat.cat_visual.tick(dt, walking, greeting, look, _time)
	cat.gait = move_toward(cat.gait, 1.0 if walking else 0.0, dt * 7.0)
	_pose_cat(cat, dt, happy)

func _pose_cat(cat: PetAnimal, dt: float, happy: bool) -> void:
	var visual := cat.cat_visual
	var nap := 1.0 if not happy and cat.state == CatState.SUNBATHE_NAP else 0.0
	var stretch := 0.0
	if not happy and cat.state == CatState.STRETCH_GROOM:
		stretch = sin(clampf(cat.state_age / 1.35, 0.0, 1.0) * PI)
	var greet := 1.0 if cat.state == CatState.CURIOUS_GREET else 0.0
	cat.pose = cat.pose.lerp(Vector3(nap, stretch, greet), 1.0 - exp(-dt * 7.0))
	var body := visual._body_pivot
	var breathing := 0.015 * sin(_time * 2.2)
	var base_scale := body.scale if visual._using_glb else Vector3.ONE
	body.scale = base_scale * Vector3(1.0 + cat.pose.y * 0.07 + cat.pose.x * 0.08,
		1.0 + cat.pose.x * (-0.34 + breathing) - cat.pose.y * 0.06, 1.0 + cat.pose.y * 0.21 - cat.pose.x * 0.13)
	body.rotation.x += cat.pose.x * 0.045 + cat.pose.y * 0.14
	body.rotation.z += cat.pose.x * 0.10 + cat.pose.z * sin(_time * 7.0) * 0.04
	if visual._tail_base:
		visual._tail_base.rotation.x += cat.pose.x * 0.48
		visual._tail_base.rotation.z += cat.pose.x * 0.72 + cat.pose.z * sin(_time * 8.5) * 0.27
		visual._head_pivot.rotation.x += cat.pose.x * 0.36 + cat.pose.y * 0.23
		visual._head_pivot.rotation.y += cat.pose.y * sin(_time * 4.0) * 0.30
		body.position.y -= cat.pose.x * 0.064
		if cat.pose.x > 0.72:
			visual._open_eyes.hide()
			visual._happy_eyes.show()
	if not cat.animated_meshes.is_empty():
		var head := cat.pose.x * 0.34 + cat.pose.y * 0.44 * sin(_time * 4.0)
		var gaze := cat.pose.y * sin(_time * 4.0) * 0.29 - cat.pose.z * sin(_time * 3.6) * 0.13
		var swish := cat.pose.x * 0.24 + sin(_time * (5.0 if happy else 2.2)) * (0.10 + cat.pose.z * 0.27)
		AnimalMeshes.set_pose(cat.animated_meshes, Vector4(head, gaze, swish, cat.pose.z * sin(_time * 9.0) * 0.12),
			Vector2(visual._walk_phase, cat.gait))

func _tick_sheep(a: PetAnimal, dt: float, rel: Vector3, dist: float, attentive: bool) -> void:
	CatVisualScript.tick_particles(a.particles, dt)
	var holder := a.target_node
	var happy := a.happy_timer > 0.0
	var facing := holder.rotation.y
	var walking := false
	if happy:
		facing = atan2(rel.x, rel.z)
	else:
		if attentive and a.greet_cooldown <= 0.0 and a.attention >= 0.8:
			a.greet_cooldown = 12.0 + a.seed_phase
			_set_state(a, SheepState.CURIOUS_APPROACH, 2.2)
			a.goal = _approach_goal(a, 0.62 if a.flock_index % 2 == 0 or a.affection_timer > 0.0 else 0.0, 1.58)
		a.state_timer -= dt
		match a.state:
			SheepState.GRAZE:
				if a.state_timer <= 0.0:
					var angle := floorf(_time / 9.0) * 2.4 + floorf(float(a.flock_index) * 0.5) * 1.45
					a.goal = a.home_xz + Vector2.from_angle(angle) * 0.88
					_set_state(a, SheepState.WANDER_PASTURE, 4.4)
			SheepState.WANDER_PASTURE:
				facing = _yaw_to(a.ground, a.goal)
				walking = _walk(a, a.goal, facing, dt * 0.52, false)
				if _xz(a.ground).distance_to(a.goal) < 0.10 or a.state_timer <= 0.0:
					_set_state(a, SheepState.REST_BLEAT, 3.3 + 0.15 * a.seed_phase)
					if dist > PET_DISTANCE and dist < 6.0 and a.flock_index % 2 == 0 and sin(_time + a.seed_phase) > 0.5:
						_play_sound(false, true)
			SheepState.REST_BLEAT:
				if a.state_timer <= 0.0:
					_set_state(a, SheepState.GRAZE, 5.2 + 0.25 * a.seed_phase)
			SheepState.CURIOUS_APPROACH:
				facing = atan2(rel.x, rel.z)
				if attentive and dist > 1.56:
					walking = _walk(a, a.goal, facing, dt * 0.60, false)
				if not attentive or a.state_timer <= 0.0:
					_set_state(a, SheepState.GRAZE, 4.3)
		if attentive and not walking:
			facing = atan2(rel.x, rel.z)

	holder.rotation.y = rotate_toward(holder.rotation.y, facing, dt * (3.6 if happy else 2.25))
	_pose_sheep(a, dt, walking, happy, attentive)

func _pose_sheep(a: PetAnimal, dt: float, walking: bool, happy: bool, attentive: bool) -> void:
	var holder := a.target_node
	var beat := _time + a.seed_phase
	a.gait = move_toward(a.gait, 1.0 if walking else 0.0, dt * 6.0)
	var hop := absf(sin(beat * 7.8)) * 0.040 * a.gait
	var roll := sin(beat * 7.8) * 0.055 * a.gait
	var pitch := sin(beat * 1.3) * 0.024
	if a.state == SheepState.GRAZE and not attentive:
		pitch = 0.14 + 0.07 * pow(maxf(0.0, sin(beat * 3.2)), 2.0)
		roll += sin(beat * 5.8) * 0.023
	elif a.state == SheepState.REST_BLEAT:
		pitch = -0.035 + sin(beat * 6.3) * 0.019
		roll += sin(beat * 16.0) * 0.045 * pow(maxf(0.0, sin(beat * 1.12)), 10.0)
	elif attentive:
		pitch = -0.055
	if happy:
		var p := 1.0 - a.happy_timer / 1.55
		hop = absf(sin(p * TAU)) * 0.14 * (1.0 - p * 0.45)
		roll = sin(p * TAU * 3.0) * 0.11
		pitch = -0.10 * sin(p * PI)
	holder.rotation.z = lerpf(holder.rotation.z, roll, minf(1.0, dt * 10.0))
	holder.rotation.x = lerpf(holder.rotation.x, pitch, minf(1.0, dt * 8.0))
	holder.global_position = a.ground + Vector3.UP * (hop + absf(holder.rotation.x) * 0.25)
	var head_pitch := 0.0
	var chew := 0.0
	if a.state == SheepState.GRAZE and not attentive and not happy:
		head_pitch = 0.38 + sin(beat * 3.2) * 0.09
		chew = sin(beat * 6.1) * 0.065
	elif a.state == SheepState.REST_BLEAT:
		chew = sin(beat * 6.6) * 0.10
	elif attentive:
		head_pitch = -0.15
	var head_pose := Vector3(head_pitch, chew, sin(beat * 17.0) * 0.22 * pow(maxf(0.0, sin(beat * 1.5)), 8.0))
	a.pose = a.pose.lerp(head_pose, 1.0 - exp(-dt * 6.0))
	AnimalMeshes.set_pose(a.animated_meshes, Vector4(a.pose.x, a.pose.y, 0.0, a.pose.z), Vector2(beat * 7.8, a.gait))

func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)

func _yaw_to(from: Vector3, to: Vector2) -> float:
	var offset := to - _xz(from)
	return atan2(offset.x, offset.y)

func _approach_goal(a: PetAnimal, travel: float, distance: float) -> Vector2:
	var start := _xz(a.ground)
	var toward := _xz(_player.global_position) - start
	return start + toward.normalized() * minf(maxf(0.0, toward.length() - distance), travel)

func _walk(a: PetAnimal, target: Vector2, facing: float, step: float, cat: bool) -> bool:
	if absf(angle_difference(a.target_node.rotation.y, facing)) > 0.66:
		return false
	var start := _xz(a.ground)
	var next := start.move_toward(target, step)
	if start.distance_squared_to(next) < 0.000001:
		return false
	var ground := _ground_candidate(a, next, cat)
	if not ground.is_finite():
		return false
	a.ground = ground
	if cat:
		a.global_position = ground
	return true

func _cat_detour(cat: PetAnimal, target: Vector2) -> Vector2:
	# A resident can occupy an otherwise clear trail. Probe a short lateral
	# step first; keep the original route stop so the cat rejoins the lane.
	var start := _xz(cat.ground)
	var along := start.direction_to(target)
	var across := along.orthogonal()
	for side: float in [-1.0, 1.0]:
		var offset := across * side * 0.86 - along * 0.11
		var clear := true
		for i in range(1, 7):
			var candidate := start + offset * (float(i) / 6.0)
			if not _ground_candidate(cat, candidate, true).is_finite():
				clear = false
				break
		if clear:
			return start + offset
	return Vector2.INF

func _ground_candidate(a: PetAnimal, next: Vector2, cat: bool) -> Vector3:
	if cat:
		if _island._island_sdf(next.x, next.y) > -0.09 or _island._stream_depth(next.x, next.y) > 0.10:
			return Vector3.INF
	else:
		var pasture := (next - WindRoute.CENTER) / WindRoute.RADII
		if pasture.length() > WindRoute.rim(pasture.angle()) - 0.12 or next.distance_to(a.home_xz) > SHEEP_ROAM_RADIUS:
			return Vector3.INF
		for other in _animals:
			if other != a and other.animal_kind == "sheep" and next.distance_to(_xz(other.ground)) < 0.68:
				return Vector3.INF

	var from := a.ground
	_ground_ray.from = Vector3(next.x, from.y + 0.50, next.y)
	_ground_ray.to = _ground_ray.from - Vector3.UP * 1.08
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(_ground_ray)
	if hit.is_empty() or hit.normal.y < 0.84:
		return Vector3.INF
	var ground: Vector3 = hit.position
	if cat and _step:
		var step_local := _step.to_local(ground)
		if absf(step_local.x) < 0.59 and absf(step_local.z) < 0.29:
			ground.y = maxf(ground.y, _step.global_position.y + 0.09)
	if absf(ground.y - from.y) > (0.24 if cat else 0.12):
		return Vector3.INF

	var radius := 0.17 if cat else 0.27
	(_clearance.shape as SphereShape3D).radius = radius
	_clearance.transform = Transform3D(Basis.IDENTITY, ground + Vector3.UP * (radius + 0.06))
	if not space.intersect_shape(_clearance, 1).is_empty():
		return Vector3.INF
	return ground

func nearest() -> PetAnimal:
	var best: PetAnimal = null
	var limit := GLANCE_DISTANCE
	for a in _animals:
		if not is_instance_valid(a.target_node):
			continue
		var diff := _player.global_position - _animal_world_pos(a)
		var d := diff.length()
		if d < limit and absf(diff.y) < 1.5:
			best = a
			limit = d
	return best

func in_reach(a: PetAnimal) -> bool:
	if not a or not is_instance_valid(a.target_node) or not _player or not _player.is_on_floor():
		return false
	if a.pet_cooldown > 0.0:
		return false
	var diff := _player.global_position - _animal_world_pos(a)
	return diff.length() <= PET_DISTANCE and absf(diff.y) < 1.4

func prompt(a: PetAnimal) -> String:
	if not a or not Copy.ANIMALS.has(a.animal_kind):
		return ""
	return str(Copy.ANIMALS[a.animal_kind].get("prompt", ""))

func pet(a: PetAnimal) -> bool:
	if not in_reach(a):
		return false
	a.pet_count += 1
	a.pet_cooldown = 1.60
	a.happy_timer = 1.55
	a.affection_timer = 12.0

	if a.animal_kind == "post_cat" and a.cat_visual:
		a.cat_visual.trigger_pet()
		a.greet_cooldown = minf(a.greet_cooldown, 1.8)
		_play_sound(true)
	elif is_instance_valid(a.target_node):
		CatVisualScript.spawn_affection_burst(a.target_node, a.particles, Vector3(0.0, 0.85, 0.10))
		_play_sound(false)

	var toward := _animal_world_pos(a) - _player.global_position
	if _player._visual_root and Vector2(toward.x, toward.z).length_squared() > 0.001:
		_player._visual_root.rotation.y = atan2(toward.x, toward.z)
	_player.trigger_emote(PostmanRigModifierScript.Emote.WAVE)

	var reaction := ""
	if Copy.ANIMALS.has(a.animal_kind):
		var list: Array = Copy.ANIMALS[a.animal_kind].get("reactions", [])
		if not list.is_empty():
			var idx := int(_reaction_idx.get(a.animal_kind, 0))
			reaction = str(list[idx % list.size()])
			_reaction_idx[a.animal_kind] = idx + 1
	animal_petted.emit(a.animal_kind, reaction)
	return true

func get_animal(id: String) -> PetAnimal:
	return _by_id.get(id, null)

func get_world_position(a: PetAnimal) -> Vector3:
	return _animal_world_pos(a)

func _play_sound(is_cat: bool, greeting := false) -> void:
	var player := _purr_player if is_cat else _bell_player
	if not player or (greeting and player.playing):
		return
	player.stream = _meow if is_cat and greeting else (_bleat if not is_cat else _purr)
	player.volume_db = -17.0 if greeting else -11.0
	player.pitch_scale = randf_range(0.95, 1.07)
	player.play()

func _build_audio() -> void:
	AudioSettingsScript.ensure_buses()
	# Soft warm cat purr-chirp (gentle rising harmonic interval) & soft sheep pasture bell chime
	_purr_player = AudioStreamPlayer.new()
	_purr_player.name = "CatPurrChime"
	_purr_player.bus = AudioSettingsScript.BUS_SFX
	_purr = _synth_chime(523.25, 659.25, 0.42, true)
	_meow = _synth_call(true)
	add_child(_purr_player)

	_bell_player = AudioStreamPlayer.new()
	_bell_player.name = "SheepBellChime"
	_bell_player.bus = AudioSettingsScript.BUS_SFX
	_bleat = _synth_call(false)
	add_child(_bell_player)

func _synth_chime(f1: float, f2: float, dur: float, warm_trill: bool) -> AudioStreamWAV:
	const RATE := 22050
	var samples := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var t := float(i) / float(RATE)
		var env1 := exp(-t * 8.0) * smoothstep(0.0, 0.015, t)
		var trill := (1.0 + 0.14 * sin(TAU * 24.0 * t)) if warm_trill else 1.0
		var s1 := (sin(TAU * f1 * t) * 0.56 + sin(TAU * f1 * 2.0 * t) * 0.14) * env1 * trill
		var t2 := maxf(0.0, t - 0.085)
		var env2 := exp(-t2 * 7.2) * smoothstep(0.0, 0.015, t2) if t >= 0.085 else 0.0
		var s2 := (sin(TAU * f2 * t2) * 0.48 + sin(TAU * f2 * 2.0 * t2) * 0.12) * env2
		var v := int(round(clampf((s1 + s2) * 0.34, -1.0, 1.0) * 32767.0))
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav

func _synth_call(cat: bool) -> AudioStreamWAV:
	const RATE := 22050
	var duration := 0.35 if cat else 0.48
	var samples := int(RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var phase := 0.0
	for i in samples:
		var u := float(i) / float(samples)
		var t := u * duration
		var hz := 560.0 + 185.0 * sin(u * PI) - 280.0 * u if cat else 247.0 + 42.0 * sin(u * PI) - 51.0 * u
		phase += TAU * hz / float(RATE)
		var envelope := smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.30, 1.0, u))
		var vibrato := phase + 0.25 * sin(t * TAU * (7.0 if cat else 12.0))
		var timbre := sin(vibrato) * 0.62 + sin(vibrato * 2.0) * 0.18 + sin(vibrato * 3.0) * 0.10
		var pulse := 0.84 + 0.16 * sin(t * TAU * 17.0) if not cat else 1.0
		var value := int(timbre * envelope * pulse * 7900.0)
		data[i * 2] = value & 0xFF
		data[i * 2 + 1] = (value >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav

extends Node3D
## Island residents with seasonal cross-island events, multi-waypoint daily walks,
## pair-chatting gatherings, exploration/deer reactions, and a 3-act neighbor errand.
## Y comes from the same walkable collision layer the camera uses.

const Visual := preload("res://scripts/life/art/resident_visual.gd")
const VillageLines := preload("res://scripts/story/village_lines.gd")
const ForestRoute := preload("res://scripts/scenery/emerald_forest/route.gd")

const TALK_DISTANCE := 2.05
const GLANCE_DISTANCE := 3.55

# Classic Summer morning anchor points (also used as baseline by tests/residents.gd).
const HOME_SPECS := {
	"granny": {"home": Vector2(10.24, -4.84), "yaw": -1.75, "letter": "office"},
	"wright": {"home": Vector2(-11.50, -0.48), "yaw": -1.35, "letter": "dock"},
	"keeper": {"home": Vector2(-18.74, -25.90), "yaw": 0.75, "letter": "bench"},
}

var _player: PlayerPostman
var _clock: RefCounted
var _people := {}
var _read := {}
var _actors: Array[Resident] = []
var _last_season := -1
var _last_period := -1
var _time := 0.0
var speaker: Resident
var focused := true

# Living world flags & 3-stage neighbor word-passing mini-episode ("带口信"):
# 0 = idle, 1 = granny asked to pass word to keeper, 2 = keeper replied for granny, 3 = finished
var errand_stage := 0
var forest_visited := false
var deer_petted := false

class Resident extends StaticBody3D:
	var resident_id: String
	var visual: Visual
	var home: Vector2
	var rest_yaw: float
	var waypoints: Array[Vector2] = []
	var wp_index := 0
	var wp_dir := 1
	var partner_id := ""
	var event_tag := ""
	var duration := 4.5
	var idle_time := 4.5
	var walking := false
	var attentive := false
	var talking := false
	var visual_time := 0.0
	var last_period := -1
	var last_season_talk := -1
	var season_index := 0
	var casual_index := 0
	var after_index := 0
	var talk_count := 0
	var reacted_forest := false
	var reacted_deer := false
	var last_line := ""
	var related_letter: String
	var placed := false

	func next_line(copy: Dictionary, season: int, period: int, read: bool, mgr: Node3D) -> String:
		talk_count += 1
		var line := ""

		# 1. Reading the resident's signature letter always unlocks their immediate follow-up.
		if read and after_index == 0:
			line = copy.after[0]
			after_index += 1
			last_period = period
			last_line = line
			return line

		# 2. In Summer (season 1), period transitions always surface their time-of-day greeting first.
		if season == 1 and last_period != period:
			line = copy.periods[period]
			last_period = period
			last_line = line
			return line

		# 3. Outside Summer (Spring / Autumn / Winter), showcase their current seasonal event first!
		if season != 1 and VillageLines.SEASON_EVENTS.has(resident_id):
			var by_season: Dictionary = VillageLines.SEASON_EVENTS[resident_id]
			if by_season.has(season):
				var slines: Array = by_season[season]
				if not slines.is_empty() and (last_season_talk != season or season_index == 0):
					if last_season_talk != season:
						season_index = 0
						last_season_talk = season
					line = slines[season_index % slines.size()]
					season_index += 1
					last_period = period
					last_line = line
					return line

		# 4. Live reactions when the postman has petted Emerald Forest deer or visited Emerald Forest.
		if VillageLines.REACTIONS.has(resident_id):
			var reacts: Dictionary = VillageLines.REACTIONS[resident_id]
			if mgr.deer_petted and not reacted_deer and reacts.has("deer"):
				reacted_deer = true
				line = reacts["deer"]
				last_period = period
				last_line = line
				return line
			if mgr.forest_visited and not reacted_forest and reacts.has("forest"):
				reacted_forest = true
				line = reacts["forest"]
				last_period = period
				last_line = line
				return line

		# 5. 3-stage neighbor word-passing mini-episode (granny -> keeper -> granny).
		if not VillageLines.ERRAND.is_empty():
			if resident_id == "granny" and mgr.errand_stage == 0 and talk_count >= 3:
				mgr.errand_stage = 1
				line = VillageLines.ERRAND["ask"]
				last_period = period
				last_line = line
				return line
			if resident_id == "keeper" and mgr.errand_stage == 1:
				mgr.errand_stage = 2
				line = VillageLines.ERRAND["reply"]
				last_period = period
				last_line = line
				return line
			if resident_id == "granny" and mgr.errand_stage == 2:
				mgr.errand_stage = 3
				line = VillageLines.ERRAND["done"]
				last_period = period
				last_line = line
				return line

		# 6. Additional seasonal event line if in a non-summer season, or after-letter / casual rotation.
		if season != 1 and VillageLines.SEASON_EVENTS.has(resident_id):
			var by_season: Dictionary = VillageLines.SEASON_EVENTS[resident_id]
			if by_season.has(season):
				var slines: Array = by_season[season]
				if season_index < slines.size():
					line = slines[season_index]
					season_index += 1
					last_period = period
					last_line = line
					return line

		if last_period != period:
			line = copy.periods[period]
		elif read and after_index < copy.after.size():
			line = copy.after[after_index]
			after_index += 1
		else:
			line = copy.casual[casual_index % copy.casual.size()]
			casual_index += 1

		if line == last_line:
			line = copy.casual[casual_index % copy.casual.size()]
			casual_index += 1
		last_period = period
		last_line = line
		return line

func setup(player: PlayerPostman, clock: RefCounted) -> void:
	_player = player
	_clock = clock
	_people = VillageLines.PEOPLE
	_last_season = clock.season
	_last_period = clock.period

	for id in HOME_SPECS:
		var spec: Dictionary = HOME_SPECS[id]
		var actor := Resident.new()
		actor.name = id
		actor.resident_id = id
		actor.home = spec["home"]
		actor.rest_yaw = spec["yaw"]
		actor.related_letter = spec["letter"]
		actor.duration = 4.6 + 1.5 * _actors.size()
		actor.idle_time = actor.duration
		actor.rotation.y = actor.rest_yaw
		actor.position = Vector3(actor.home.x, 0.0, actor.home.y)
		actor.collision_layer = 0
		actor.collision_mask = 0
		actor.hide()
		add_child(actor)
		actor.add_to_group("residents")

		var shape := CapsuleShape3D.new()
		shape.radius = 0.32
		shape.height = 1.46
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position.y = shape.height * 0.5
		actor.add_child(col)

		actor.visual = Visual.new()
		actor.add_child(actor.visual)
		actor.visual.setup(id)
		_actors.append(actor)
		_apply_schedule(actor, clock.season, clock.period, false)

func _schedule_for(id: String, season: int, period: int) -> Dictionary:
	# Spring (0): Granny & Keeper gather by the blooming creek bridge; Wright visits Emerald Forest!
	if season == 0:
		match id:
			"granny":
				return {"tag": "spring_tea", "partner": "keeper", "yaw": 1.45,
					"points": [Vector2(0.45, 2.35), Vector2(0.65, 2.55)]}
			"keeper":
				return {"tag": "spring_tea", "partner": "granny", "yaw": -1.45,
					"points": [Vector2(1.65, 2.10), Vector2(1.45, 2.30)]}
			"wright":
				return {"tag": "spring_forest", "partner": "", "yaw": 0.35,
					"points": [ForestRoute.CENTER + Vector2(-8.4, 1.6), ForestRoute.CENTER + Vector2(-6.6, 1.8)]}

	# Autumn (2): Granny strolls Emerald Forest's golden terrace; Wright crosses to Windmill Island to help Keeper!
	if season == 2:
		match id:
			"granny":
				return {"tag": "autumn_forest", "partner": "", "yaw": 0.95,
					"points": [ForestRoute.CENTER + Vector2(2.4, -2.3), ForestRoute.CENTER + Vector2(3.6, -1.65)]}
			"keeper":
				return {"tag": "autumn_mill", "partner": "wright", "yaw": 0.72,
					"points": [Vector2(-19.1, -25.2), Vector2(-19.5, -24.7)]}
			"wright":
				return {"tag": "autumn_mill", "partner": "keeper", "yaw": -2.35,
					"points": [Vector2(-18.1, -24.3), Vector2(-18.5, -23.7)]}

	# Winter (3): All three neighbors gather warmly under White Sail Post Office's porch lantern!
	if season == 3:
		match id:
			"granny":
				return {"tag": "winter_hearth", "partner": "keeper", "yaw": 0.25,
					"points": [Vector2(9.85, -6.55), Vector2(9.65, -6.30)]}
			"wright":
				return {"tag": "winter_hearth", "partner": "granny", "yaw": 1.15,
					"points": [Vector2(9.00, -6.30), Vector2(9.20, -5.95)]}
			"keeper":
				return {"tag": "winter_hearth", "partner": "granny", "yaw": -0.70,
					"points": [Vector2(10.50, -5.70), Vector2(10.20, -5.55)]}

	# Summer (1): Full multi-waypoint daily routines across each home island!
	match id:
		"granny":
			if period == 0:
				return {"tag": "summer_morning", "partner": "", "yaw": -1.75,
					"points": [Vector2(10.24, -4.84), Vector2(9.00, -5.60), Vector2(7.55, -4.45), Vector2(6.75, -3.75), Vector2(5.80, -3.90)]}
			if period == 3:
				return {"tag": "summer_night", "partner": "", "yaw": 0.15,
					"points": [Vector2(9.85, -6.55), Vector2(9.40, -5.90)]}
			return {"tag": "summer_stroll", "partner": "", "yaw": 0.40,
				"points": [Vector2(7.55, -4.45), Vector2(6.75, -3.75), Vector2(5.80, -3.90), Vector2(3.70, -2.60), Vector2(2.50, -0.45),
					Vector2(1.40, 1.15), Vector2(4.70, 1.78), Vector2(7.00, 2.46), Vector2(9.80, 3.96),
					Vector2(12.40, 5.08), Vector2(14.10, 5.20)]}
		"wright":
			if period == 0:
				return {"tag": "summer_morning", "partner": "", "yaw": -1.35,
					"points": [Vector2(-11.50, -0.48), Vector2(-9.60, 0.05), Vector2(-7.80, 0.18)]}
			if period == 3:
				return {"tag": "summer_night", "partner": "", "yaw": -1.35,
					"points": [Vector2(-11.50, -0.48), Vector2(-11.85, -0.47)]}
			return {"tag": "summer_stroll", "partner": "", "yaw": 1.25,
				"points": [Vector2(-11.50, -0.48), Vector2(-8.40, 0.12), Vector2(-6.60, -0.06),
					Vector2(-5.88, -0.04), Vector2(-3.70, 0.26), Vector2(-1.52, 0.54),
					Vector2(0.80, 1.16), Vector2(2.40, 1.90)]}
		_: # keeper
			if period == 0:
				return {"tag": "summer_morning", "partner": "", "yaw": 0.75,
					"points": [Vector2(-18.74, -25.90), Vector2(-20.60, -24.90), Vector2(-23.20, -23.75)]}
			if period == 3:
				return {"tag": "summer_night", "partner": "", "yaw": 0.75,
					"points": [Vector2(-18.74, -25.90), Vector2(-19.20, -25.25)]}
			return {"tag": "summer_stroll", "partner": "", "yaw": -0.35,
				"points": [Vector2(-18.74, -25.90), Vector2(-20.75, -24.80), Vector2(-23.25, -23.75), Vector2(-24.20, -23.05)]}

func _apply_schedule(actor: Resident, season: int, period: int, allow_relocate: bool) -> void:
	var sched := _schedule_for(actor.resident_id, season, period)
	var pts: Array[Vector2] = []
	for p in sched["points"]:
		pts.append(p as Vector2)
	actor.waypoints = pts
	actor.partner_id = String(sched["partner"])
	actor.event_tag = String(sched["tag"])
	actor.rest_yaw = float(sched["yaw"])
	actor.wp_dir = 1

	if not actor.placed:
		actor.wp_index = 0
		return

	var cur_xz := Vector2(actor.global_position.x, actor.global_position.z)
	if allow_relocate:
		actor.wp_index = 0
		actor.idle_time = 2.6 + fmod(actor.duration, 2.4)
		_place(actor, pts[0], true)
		actor.rotation.y = actor.rest_yaw
		return

	# Same-island daily shift: pick the closest waypoint along the new route so the resident walks smoothly.
	var best_i := 0
	var best_d := 999.0
	for i in pts.size():
		var d := cur_xz.distance_to(pts[i])
		if d < best_d:
			best_d = d
			best_i = i
	actor.wp_index = best_i
	# If the player is far away when time jumps (e.g. T key on another island), snap cleanly to destination.
	var dist_to_player := actor.global_position.distance_to(_player.global_position)
	if dist_to_player > 16.0:
		var anchor_idx := pts.size() - 1 if period == 1 or period == 2 else 0
		actor.wp_index = anchor_idx
		_place(actor, pts[anchor_idx], true)
		actor.rotation.y = actor.rest_yaw

var _probe_shape: CapsuleShape3D

func _is_step_clear(actor: Resident, ground_pos: Vector3) -> bool:
	if not is_inside_tree() or not get_world_3d():
		return true
	if _probe_shape == null:
		_probe_shape = CapsuleShape3D.new()
		_probe_shape.radius = 0.28
		_probe_shape.height = 1.05
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _probe_shape
	params.transform = Transform3D(Basis.IDENTITY, ground_pos + Vector3.UP * 0.90)
	params.collision_mask = 1
	var exclude: Array[RID] = [actor.get_rid()]
	if _player:
		exclude.append(_player.get_rid())
	for other in _actors:
		if other != actor and other.placed:
			exclude.append(other.get_rid())
	params.exclude = exclude
	return get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()

func _sample_ground(point: Vector2, current_y: float, check_step: bool) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var p := Vector3(point.x, 0.0, point.y)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 14.0, p - Vector3.UP * 4.0, 2))
	if not hit.is_empty() and hit.normal.y >= 0.86:
		if not check_step or absf(hit.position.y - current_y) <= 0.42:
			return hit
	# If the center ray grazed a tiny plank seam (e.g. arched creek bridge), probe micro-offsets
	# around the foot center so residents cross wooden bridges smoothly without climbing cliffs.
	if check_step:
		var sum_y := 0.0
		var valid := 0
		var best_hit := {}
		for off: Vector2 in [Vector2(0.08, 0.0), Vector2(-0.08, 0.0), Vector2(0.0, 0.08), Vector2(0.0, -0.08)]:
			var q := Vector3(point.x + off.x, 0.0, point.y + off.y)
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * 14.0, q - Vector3.UP * 4.0, 2))
			if not h.is_empty() and h.normal.y >= 0.86 and absf(h.position.y - current_y) <= 0.30:
				sum_y += h.position.y
				valid += 1
				best_hit = h
		if valid >= 2:
			best_hit["position"] = Vector3(point.x, sum_y / float(valid), point.y)
			return best_hit
	return {}

func _place(actor: Resident, point: Vector2, snap_interp := false) -> bool:
	var hit := _sample_ground(point, actor.global_position.y, actor.placed and not snap_interp)
	if hit.is_empty():
		return false
	if actor.placed and not snap_interp and not _is_step_clear(actor, hit.position):
		return false
	actor.global_position = hit.position
	if not actor.placed:
		actor.placed = true
		actor.collision_layer = 1
		actor.reset_physics_interpolation()
		actor.show()
	elif snap_interp:
		actor.reset_physics_interpolation()
	return true

func _find_actor(id: String) -> Resident:
	if id.is_empty():
		return null
	for a in _actors:
		if a.resident_id == id:
			return a
	return null

func _physics_process(delta: float) -> void:
	if not _clock or not _player:
		return

	if not _clock.paused and focused:
		_time += delta

	# Sync seasonal events (cross-island relocation) and time-of-day route updates.
	if _clock.season != _last_season:
		_last_season = _clock.season
		_last_period = _clock.period
		for actor in _actors:
			_apply_schedule(actor, _last_season, _last_period, true)
	elif _clock.period != _last_period:
		_last_period = _clock.period
		for actor in _actors:
			_apply_schedule(actor, _last_season, _last_period, false)

	for actor in _actors:
		if not actor.placed:
			var initial := actor.waypoints[0] if not actor.waypoints.is_empty() else actor.home
			if not _place(actor, initial, true):
				continue
		if not focused:
			continue

		var relative := _player.global_position - actor.global_position
		var distance := relative.length()
		var nearby := distance < GLANCE_DISTANCE and absf(relative.y) < 1.25
		actor.attentive = actor.talking or (nearby and not _clock.paused)
		actor.walking = false
		var partner_chat := false
		var facing := actor.rest_yaw

		if actor.attentive:
			facing = atan2(relative.x, relative.z)
			if actor.talking:
				# The player rig only looks ahead. Turn the visual pivot, leaving
				# the physics body and the player's camera transform untouched.
				var pivot := _player._visual_root
				pivot.rotation.y = rotate_toward(pivot.rotation.y, facing + PI, delta * 4.6)
			# Yield gently aside if the postman walks very close (without backing into walls or the player).
			if distance < 0.78 and not actor.talking:
				var away := Vector2(-relative.x, -relative.z)
				if away.length_squared() < 0.0001:
					away = Vector2.RIGHT
				away = away.normalized()
				var cur_xz := Vector2(actor.global_position.x, actor.global_position.z)
				if not _move(actor, cur_xz + away * 0.45, delta * 0.56):
					var side_a := cur_xz + away.orthogonal() * 0.45
					if not _move(actor, side_a, delta * 0.56):
						_move(actor, cur_xz - away.orthogonal() * 0.45, delta * 0.56)
			actor.idle_time = maxf(actor.idle_time, 2.2)
		elif not _clock.paused:
			actor.idle_time -= delta
			var night: bool = _clock.period == 3
			if actor.idle_time <= 0.0 and actor.waypoints.size() >= 2:
				var goal: Vector2 = actor.waypoints[actor.wp_index]
				var direction := goal - Vector2(actor.position.x, actor.position.z)
				if direction.length() < 0.14:
					# Advance along the multi-waypoint route, pausing longer at endpoints.
					var next_idx := actor.wp_index + actor.wp_dir
					if next_idx < 0 or next_idx >= actor.waypoints.size():
						actor.wp_dir = -actor.wp_dir
						next_idx = clampi(actor.wp_index + actor.wp_dir, 0, actor.waypoints.size() - 1)
						actor.idle_time = actor.duration * (1.8 if night else 1.15)
					else:
						# Brief scenic glance or keep walking smoothly along intermediate road nodes.
						actor.idle_time = 0.0 if actor.waypoints.size() > 3 else actor.duration * 0.85
					actor.wp_index = next_idx
				else:
					facing = atan2(direction.x, direction.y)
					if absf(angle_difference(actor.rotation.y, facing)) < 0.65:
						_move(actor, goal, delta * actor.visual.get_default_walk_speed() * (0.68 if night else 1.0))
			else:
				# When resting beside a seasonal gathering partner, face them and alternate friendly nods!
				var partner := _find_actor(actor.partner_id)
				if partner and partner.placed and actor.global_position.distance_to(partner.global_position) < 3.6:
					var to_p := partner.global_position - actor.global_position
					facing = atan2(to_p.x, to_p.z)
					var turn_wave := sin(_time * 0.9 + (0.0 if actor.resident_id == "granny" else (2.1 if actor.resident_id == "wright" else 4.2)))
					partner_chat = turn_wave > 0.25

		if not _clock.paused or actor.talking:
			actor.rotation.y = rotate_toward(actor.rotation.y, facing, delta * 3.6)

		actor.visual_time += delta
		if distance < 18.0 or actor.visual_time >= 0.09:
			actor.visual.tick(actor.visual_time, actor.walking, actor.talking or partner_chat, actor.attentive, _clock.period)
			actor.visual_time = 0.0

func _has_personal_clearance(actor: Resident, xz: Vector2) -> bool:
	var ay := actor.global_position.y
	if _player and absf(_player.global_position.y - ay) < 1.35:
		var p_xz := Vector2(_player.global_position.x, _player.global_position.z)
		var cur_xz := Vector2(actor.global_position.x, actor.global_position.z)
		var next_d := xz.distance_to(p_xz)
		var cur_d := cur_xz.distance_to(p_xz)
		if next_d < 0.72 and next_d < cur_d:
			return false
	for other in _actors:
		if other == actor or not other.placed:
			continue
		if absf(other.global_position.y - ay) >= 1.35:
			continue
		var o_xz := Vector2(other.global_position.x, other.global_position.z)
		var cur_xz := Vector2(actor.global_position.x, actor.global_position.z)
		var next_d := xz.distance_to(o_xz)
		var cur_d := cur_xz.distance_to(o_xz)
		if next_d < 0.68 and next_d < cur_d:
			return false
	return true

func _move(actor: Resident, target: Vector2, step: float) -> bool:
	var start := Vector2(actor.position.x, actor.position.z)
	var next := start.move_toward(target, step)
	if start.is_equal_approx(next):
		return false
	if _has_personal_clearance(actor, next) and _place(actor, next):
		actor.walking = true
		return true
	# Try gentle tangential sidestep if another person or obstacle is right ahead
	var dir := start.direction_to(target)
	var perp := dir.orthogonal()
	for s: float in [1.0, -1.0]:
		var sidestep := start + (dir * 0.35 + perp * s * 0.94).normalized() * step
		if _has_personal_clearance(actor, sidestep) and _place(actor, sidestep):
			actor.walking = true
			return true
	return false

func nearest() -> Resident:
	var closest: Resident
	var limit := GLANCE_DISTANCE
	for actor in _actors:
		if not actor.placed:
			continue
		var diff := _player.global_position - actor.global_position
		var distance := diff.length()
		if distance < limit and absf(diff.y) < 1.25:
			closest = actor
			limit = distance
	return closest

func in_reach(actor: Resident) -> bool:
	return actor != null and _people.has(actor.resident_id) and _player.is_on_floor() and _player.global_position.distance_to(actor.global_position) <= TALK_DISTANCE

func prompt(actor: Resident) -> String:
	return _people[actor.resident_id].prompt

func remember(story_id: String) -> void:
	_read[story_id] = true

func mark_forest_visited() -> void:
	forest_visited = true

func mark_deer_petted() -> void:
	deer_petted = true

func begin(actor: Resident) -> Dictionary:
	speaker = actor
	speaker.talking = true
	speaker.attentive = true
	speaker.walking = false
	var copy: Dictionary = _people[actor.resident_id]
	return {
		"name": copy.name,
		"line": actor.next_line(copy, _clock.season, _clock.period, _read.has(actor.related_letter), self),
		"close": VillageLines.CLOSE,
	}

func finish() -> void:
	if speaker:
		speaker.talking = false
		speaker = null

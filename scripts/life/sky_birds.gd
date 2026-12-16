extends Node3D
class_name SkyBirds

## Multi-act living sky bird choreography for Windbell Meadow, Farwind Windmill Island,
## and Emerald Forest. Replaces static circling gulls with 6 distinct birds driven by a
## 6-state aerodynamic behavior machine:
##   PERCHED -> STARTLE_TAKEOFF -> WINDMILL_PLAY / STREAM_SKIM / PAIR_SOAR -> APPROACH_PERCH

const SkyDetails := preload("res://scripts/scenery/sky_details.gd")
const WindRoute := preload("res://scripts/scenery/windmill_island/route.gd")
const ForestRoute := preload("res://scripts/scenery/emerald_forest/route.gd")

enum State {
	PERCHED,
	STARTLE_TAKEOFF,
	WINDMILL_PLAY,
	STREAM_SKIM,
	PAIR_SOAR,
	APPROACH_PERCH,
}

const STATE_NAMES := {
	State.PERCHED: "PERCHED",
	State.STARTLE_TAKEOFF: "STARTLE_TAKEOFF",
	State.WINDMILL_PLAY: "WINDMILL_PLAY",
	State.STREAM_SKIM: "STREAM_SKIM",
	State.PAIR_SOAR: "PAIR_SOAR",
	State.APPROACH_PERCH: "APPROACH_PERCH",
}

const STARTLE_RADIUS := 4.5
const PERCH_CAPTURE_DIST := 0.24

var _island: Node3D
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _perches: Array[Dictionary] = []
var _birds: Array[Dictionary] = []

var _wm_tower_pos := Vector3.ZERO
var _wm_rotor_pos := Vector3.ZERO
var _stream_skim_pts: Array[Vector3] = []
var _pair_soar_pts: Array[Vector3] = []

func setup(island: Node3D) -> void:
	name = "SkyBirds"
	_island = island
	_rng.seed = 20260718
	_time = 0.0

	for b in _birds:
		var node := b.get("node") as Node3D
		if is_instance_valid(node):
			node.queue_free()
	_birds.clear()
	_perches.clear()

	var wm_hub := WindRoute.surface(Vector2.ZERO)
	_wm_tower_pos = Vector3(WindRoute.CENTER.x, WindRoute.BASE + wm_hub.y, WindRoute.CENTER.y)
	_wm_rotor_pos = _wm_tower_pos + Vector3(0.0, 4.92, 2.56)

	_build_perches()
	_build_story_routes()
	_spawn_flock()

func _surface_y(x: float, z: float) -> float:
	if _island and _island.has_method("get_surface_height"):
		return float(_island.get_surface_height(x, z))
	return 1.2

func _wm_surface(local_xz: Vector2) -> Vector3:
	var s := WindRoute.surface(local_xz)
	return Vector3(WindRoute.CENTER.x + s.x, WindRoute.BASE + s.y, WindRoute.CENTER.y + s.z)

func _build_perches() -> void:
	var dock_y := _surface_y(-11.4, 0.2) + 0.06
	# Windmill Island wooden pasture fence posts (top = surface + 0.85m)
	_add_perch("wm_fence_west", _wm_surface(Vector2(-7.7, 1.0)) + Vector3.UP * 0.85, Vector3(0.6, 0.0, 0.8), &"windmill")
	_add_perch("wm_fence_east", _wm_surface(Vector2(7.0, 1.45)) + Vector3.UP * 0.85, Vector3(-0.3, 0.0, 0.95), &"windmill")
	_add_perch("wm_fence_cliff", _wm_surface(Vector2(-4.6, 6.48)) + Vector3.UP * 0.85, Vector3(0.55, 0.0, 0.84), &"windmill")
	# Windbell Meadow West Airship Dock bollards (top = dock_y + 0.52m)
	_add_perch("dock_bollard_north", Vector3(-15.5, dock_y + 0.52, -0.95), Vector3(0.45, 0.0, -0.89), &"dock")
	_add_perch("dock_bollard_south", Vector3(-13.7, dock_y + 0.52, 1.35), Vector3(0.75, 0.0, 0.66), &"dock")
	# Windbell Meadow orchard & post-office fence posts (top = surface + 0.72m)
	_add_perch("orchard_fence", Vector3(5.21, _surface_y(5.21, -6.48) + 0.72, -6.48), Vector3(-0.65, 0.0, 0.76), &"meadow")
	_add_perch("office_fence_west", Vector3(10.36, _surface_y(10.36, -5.7) + 0.72, -5.7), Vector3(-0.4, 0.0, 0.92), &"meadow")
	_add_perch("office_fence_east", Vector3(16.71, _surface_y(16.71, -10.75) + 0.72, -10.75), Vector3(0.85, 0.0, 0.52), &"meadow")

func _add_perch(id: String, pos: Vector3, look_dir: Vector3, zone: StringName) -> void:
	var dir := Vector3(look_dir.x, 0.0, look_dir.z)
	if dir.length_squared() < 0.001:
		dir = Vector3.FORWARD
	else:
		dir = dir.normalized()
	_perches.append({
		"id": id,
		"pos": pos,
		"look_dir": dir,
		"zone": zone,
		"occupant": -1,
	})

func _build_story_routes() -> void:
	# Scenic swoop: Windmill ridge -> suspension bridge -> turquoise ValleyStream -> waterfall mist -> Post Office roof climb
	var br_y := _surface_y(-3.7, 0.25)
	var lip_y := _surface_y(-9.6, 5.8)
	var office_y := _surface_y(12.2, -11.4)
	_stream_skim_pts = [
		Vector3(-18.0, 10.6, -18.5),   # Departure over Windmill south cliff
		Vector3(-12.6, 5.4, -13.4),    # Swoop above suspension bridge
		Vector3(-5.8, 3.8, -6.2),      # Descend along upper creek bend
		Vector3(-3.6, br_y + 2.4, 0.3),# Skim gracefully over arched bridge & turquoise water
		Vector3(-7.6, lip_y + 2.3, 4.4),# Low glide toward cliff waterfall
		Vector3(-11.2, lip_y + 2.6, 7.2),# Bank through waterfall mist updraft
		Vector3(-5.5, 6.2, 8.8),       # Pull up & bank east over front meadow
		Vector3(6.2, 9.4, 2.2),        # Rising climb past village lane
		Vector3(11.4, office_y + 7.2, -9.2), # Sail above Post Office red tile roof
		Vector3(2.8, 12.2, -16.8),     # High sky bridge back toward Windmill Island
	]

	# Grand cross-island soaring ribbon linking Windbell Meadow, Emerald Forest, and Farwind Windmill
	var ef := Vector3(ForestRoute.CENTER.x, ForestRoute.BASE, ForestRoute.CENTER.y)
	_pair_soar_pts = [
		Vector3(-4.0, 13.8, -11.0),
		Vector3(-16.5, 13.2, -19.5),
		Vector3(-29.5, 14.4, -27.5),
		Vector3(-20.0, 15.2, -35.0),
		Vector3(-3.5, 14.8, -22.5),
		Vector3(12.5, 14.2, -12.5),
		Vector3(25.5, 12.4, 2.8),                 # Swoop across Emerald Forest bridge gap
		ef + Vector3(-2.0, 14.0, -5.5),           # Over Emerald Forest sunlit glade
		ef + Vector3(8.5, 15.6, 5.2),             # Bank wide around the treehouse & east jetty
		ef + Vector3(-6.0, 14.5, 10.5),
		Vector3(16.0, 12.8, 10.2),                # Sweeping return over south meadow
		Vector3(-8.5, 11.4, 6.8),                 # Gliding past the waterfall cliff
	]

func _spawn_flock() -> void:
	var specs := [
		{
			"name": "Gull_WindmillThermal",
			"height": 0.82,
			"init_state": State.WINDMILL_PLAY,
			"perch_idx": -1,
			"partner": -1,
			"role": &"windmill",
			"orbit_dir": 1.0,
			"speed": 6.4,
			"flap_freq": 11.4,
			"phase_seed": 0.4,
		},
		{
			"name": "Gull_DockSkimmer",
			"height": 0.76,
			"init_state": State.PERCHED,
			"perch_idx": 3, # dock_bollard_north
			"partner": -1,
			"role": &"stream",
			"orbit_dir": -1.0,
			"speed": 6.8,
			"flap_freq": 12.2,
			"phase_seed": 1.7,
		},
		{
			"name": "Gull_PairLeader",
			"height": 0.86,
			"init_state": State.PAIR_SOAR,
			"perch_idx": -1,
			"partner": 3,
			"is_leader": true,
			"role": &"pair",
			"orbit_dir": 1.0,
			"speed": 7.1,
			"flap_freq": 10.6,
			"phase_seed": 2.9,
		},
		{
			"name": "Gull_PairMate",
			"height": 0.74,
			"init_state": State.PAIR_SOAR,
			"perch_idx": -1,
			"partner": 2,
			"is_leader": false,
			"role": &"pair",
			"orbit_dir": 1.0,
			"speed": 7.2,
			"flap_freq": 11.2,
			"phase_seed": 4.1,
		},
		{
			"name": "Gull_WindmillLookout",
			"height": 0.78,
			"init_state": State.PERCHED,
			"perch_idx": 2, # wm_fence_cliff
			"partner": -1,
			"role": &"windmill",
			"orbit_dir": -1.0,
			"speed": 6.2,
			"flap_freq": 11.8,
			"phase_seed": 5.0,
		},
		{
			"name": "Gull_OrchardCourier",
			"height": 0.72,
			"init_state": State.PERCHED,
			"perch_idx": 5, # orchard_fence
			"partner": -1,
			"role": &"stream",
			"orbit_dir": 1.0,
			"speed": 6.6,
			"flap_freq": 12.6,
			"phase_seed": 0.9,
		},
	]

	for i in range(specs.size()):
		var s: Dictionary = specs[i]
		var gull := SkyDetails.bird(null, float(s["height"]))
		gull.name = s["name"]
		add_child(gull)

		var init_state: int = int(s["init_state"])
		var perch_idx: int = int(s["perch_idx"])
		var pos := Vector3(0.0, 11.0, -8.0)
		var fwd := Vector3.FORWARD
		var vel := Vector3.FORWARD * float(s["speed"])

		if init_state == State.PERCHED and perch_idx >= 0 and perch_idx < _perches.size():
			_perches[perch_idx]["occupant"] = i
			pos = _perches[perch_idx]["pos"]
			fwd = _perches[perch_idx]["look_dir"]
			vel = Vector3.ZERO
		elif init_state == State.WINDMILL_PLAY:
			pos = _wm_tower_pos + Vector3(8.5, 6.4, 4.2)
			fwd = Vector3(-0.6, 0.05, 0.8).normalized()
			vel = fwd * float(s["speed"])
		elif init_state == State.PAIR_SOAR:
			var t0 := 0.08 if s.get("is_leader", true) else 0.045
			pos = _sample_closed_spline(_pair_soar_pts, t0)
			if not s.get("is_leader", true):
				pos += Vector3(1.6, 0.55, -1.2)
			var next_p := _sample_closed_spline(_pair_soar_pts, t0 + 0.02)
			fwd = _safe_dir(next_p - pos, Vector3.FORWARD)
			vel = fwd * float(s["speed"])

		gull.position = pos
		var bird := {
			"index": i,
			"node": gull,
			"model": gull.get_node_or_null("StyledSeagull") as Node3D,
			"flight_offset_y": float(gull.get_meta("flight_offset_y", -0.28)),
			"state": init_state,
			"role": s["role"],
			"partner": int(s["partner"]),
			"is_leader": bool(s.get("is_leader", true)),
			"perch_idx": perch_idx,
			"pos": pos,
			"vel": vel,
			"fwd": fwd,
			"prev_horiz_fwd": _safe_horiz(fwd),
			"bank": 0.0,
			"flare_pitch": 0.0,
			"cruise_speed": float(s["speed"]),
			"orbit_dir": float(s["orbit_dir"]),
			"orbit_angle": float(s["phase_seed"]),
			"route_t": 0.08 if s.get("is_leader", true) else 0.045,
			"state_timer": 0.0,
			"state_duration": _rng.randf_range(10.0, 17.0),
			"takeoff_dir": fwd,
			"takeoff_next_state": State.WINDMILL_PLAY if s["role"] == &"windmill" else State.STREAM_SKIM,
			"flap_phase": float(s["phase_seed"]) * 2.1,
			"flap_amp": 0.0 if init_state == State.PERCHED else 0.65,
			"flap_freq": float(s["flap_freq"]),
			"burst_flapping": init_state != State.PERCHED,
			"burst_timer": _rng.randf_range(1.6, 3.6),
			"wing_dihedral": 0.0,
			"wing_sweep": 0.0,
			"wing_fold": 1.0 if init_state == State.PERCHED else 0.0,
			"body_bob": 0.0,
			"perch_yaw_offset": 0.0,
			"perch_look_target": 0.0,
			"perch_look_timer": _rng.randf_range(1.5, 3.8),
			"preen_timer": _rng.randf_range(3.0, 6.5),
			"preen_active": 0.0,
			"seed": float(s["phase_seed"]),
		}
		_birds.append(bird)
		_apply_bird_visuals(bird, 0.016, null)

func update_birds(delta: float, player_pos: Vector3, camera: Camera3D = null) -> void:
	var dt := clampf(delta, 0.0001, 0.05)
	_time += dt

	for b in _birds:
		b["state_timer"] = float(b["state_timer"]) + dt
		match int(b["state"]):
			State.PERCHED:
				_step_perched(b, dt, player_pos)
			State.STARTLE_TAKEOFF:
				_step_startle_takeoff(b, dt)
			State.WINDMILL_PLAY:
				_step_windmill_play(b, dt)
			State.STREAM_SKIM:
				_step_stream_skim(b, dt)
			State.PAIR_SOAR:
				_step_pair_soar(b, dt)
			State.APPROACH_PERCH:
				_step_approach_perch(b, dt, player_pos)
		_apply_bird_visuals(b, dt, camera)

func _step_perched(b: Dictionary, dt: float, player_pos: Vector3) -> void:
	var p_idx: int = int(b["perch_idx"])
	var perch_pos: Vector3 = _perches[p_idx]["pos"] if (p_idx >= 0 and p_idx < _perches.size()) else b["pos"]
	var base_look: Vector3 = _perches[p_idx]["look_dir"] if (p_idx >= 0 and p_idx < _perches.size()) else Vector3.FORWARD

	b["pos"] = perch_pos
	b["vel"] = Vector3.ZERO
	b["bank"] = lerpf(float(b["bank"]), 0.0, 1.0 - exp(-dt * 6.0))
	b["flare_pitch"] = lerpf(float(b["flare_pitch"]), 0.0, 1.0 - exp(-dt * 6.0))
	b["wing_fold"] = lerpf(float(b["wing_fold"]), 1.0, 1.0 - exp(-dt * 5.2))
	b["flap_amp"] = lerpf(float(b["flap_amp"]), 0.0, 1.0 - exp(-dt * 7.0))
	b["wing_dihedral"] = lerpf(float(b["wing_dihedral"]), 0.0, 1.0 - exp(-dt * 4.0))
	b["wing_sweep"] = lerpf(float(b["wing_sweep"]), 0.0, 1.0 - exp(-dt * 4.0))

	# Gentle alert head/body glances & occasional feather preen
	b["perch_look_timer"] = float(b["perch_look_timer"]) - dt
	if float(b["perch_look_timer"]) <= 0.0:
		b["perch_look_timer"] = _rng.randf_range(1.8, 4.4)
		b["perch_look_target"] = _rng.randf_range(-0.68, 0.68)
	var dist_player := perch_pos.distance_to(player_pos)
	var target_yaw_off: float = float(b["perch_look_target"])
	if dist_player < 9.0:
		# Notice approaching postman curiously before startling
		var to_player := _safe_horiz(player_pos - perch_pos)
		var base_h := _safe_horiz(base_look)
		var rel_ang := atan2(base_h.cross(to_player).y, base_h.dot(to_player))
		target_yaw_off = clampf(rel_ang, -0.85, 0.85)
	b["perch_yaw_offset"] = lerpf(float(b["perch_yaw_offset"]), target_yaw_off, 1.0 - exp(-dt * 3.8))
	b["fwd"] = base_look.rotated(Vector3.UP, float(b["perch_yaw_offset"])).normalized()
	b["prev_horiz_fwd"] = _safe_horiz(b["fwd"])

	# Subtle preening ruffle / breathing bob
	b["preen_timer"] = float(b["preen_timer"]) - dt
	if float(b["preen_timer"]) <= 0.0:
		b["preen_active"] = 0.75
		b["preen_timer"] = _rng.randf_range(3.5, 7.5)
	var preen_left: float = maxf(0.0, float(b["preen_active"]) - dt)
	b["preen_active"] = preen_left
	if preen_left > 0.0:
		b["body_bob"] = sin(preen_left * 22.0) * 0.014
		b["flare_pitch"] = -0.18 * sin(preen_left * PI / 0.75)
	else:
		b["body_bob"] = sin(_time * 2.1 + float(b["seed"])) * 0.005

	# Trigger 1: Startled by approaching postman (< 4.5m)
	if dist_player < STARTLE_RADIUS and float(b["state_timer"]) > 0.55:
		_trigger_startle_takeoff(b, player_pos, true)
		return

	# Trigger 2: Voluntary takeoff after resting a while
	if float(b["state_timer"]) >= float(b["state_duration"]):
		_trigger_startle_takeoff(b, perch_pos - base_look * 3.0, false)

func _trigger_startle_takeoff(b: Dictionary, away_from: Vector3, startled: bool) -> void:
	var p_idx: int = int(b["perch_idx"])
	var perch_zone: StringName = &"meadow"
	if p_idx >= 0 and p_idx < _perches.size():
		perch_zone = _perches[p_idx]["zone"]
		if int(_perches[p_idx]["occupant"]) == int(b["index"]):
			_perches[p_idx]["occupant"] = -1
	b["perch_idx"] = -1

	var away := Vector3(b["pos"].x - away_from.x, 0.0, b["pos"].z - away_from.z)
	if away.length_squared() < 0.04:
		away = _safe_horiz(b["fwd"])
	else:
		away = away.normalized()
	# Slight organic deflection so startled birds burst outward gracefully
	away = away.rotated(Vector3.UP, _rng.randf_range(-0.35, 0.35)).normalized()
	var climb := (away + Vector3.UP * (0.72 if startled else 0.52)).normalized()

	b["state"] = State.STARTLE_TAKEOFF
	b["state_timer"] = 0.0
	b["state_duration"] = _rng.randf_range(1.65, 2.35) if startled else _rng.randf_range(1.4, 2.0)
	b["takeoff_dir"] = climb
	b["vel"] = climb * (5.4 if startled else 4.2)
	b["fwd"] = climb
	b["prev_horiz_fwd"] = _safe_horiz(climb)
	b["burst_flapping"] = true
	b["burst_timer"] = 2.6
	b["takeoff_next_state"] = _choose_next_flight_state(b, perch_zone)

	# If partner is perched nearby, rouse it too so pairs take off together
	var p_mate: int = int(b["partner"])
	if startled and p_mate >= 0 and p_mate < _birds.size():
		var mate: Dictionary = _birds[p_mate]
		if int(mate["state"]) == State.PERCHED and (mate["pos"] as Vector3).distance_to(b["pos"]) < 14.0:
			_trigger_startle_takeoff(mate, away_from, true)

func _choose_next_flight_state(b: Dictionary, from_zone: StringName) -> int:
	if int(b["partner"]) >= 0:
		return State.PAIR_SOAR
	var roll := _rng.randf()
	if from_zone == &"windmill" or b["role"] == &"windmill":
		return State.WINDMILL_PLAY if roll < 0.68 else State.STREAM_SKIM
	if from_zone == &"dock" or b["role"] == &"stream":
		return State.STREAM_SKIM if roll < 0.65 else State.WINDMILL_PLAY
	return State.STREAM_SKIM if roll < 0.5 else State.PAIR_SOAR

func _step_startle_takeoff(b: Dictionary, dt: float) -> void:
	var t_norm := clampf(float(b["state_timer"]) / maxf(float(b["state_duration"]), 0.5), 0.0, 1.0)
	var takeoff_dir: Vector3 = b["takeoff_dir"]
	# Arc from steep energetic climb into smooth level acceleration
	var desired_dir := takeoff_dir.lerp(_safe_horiz(takeoff_dir) + Vector3.UP * 0.22, smoothstep(0.25, 1.0, t_norm)).normalized()
	var target_spd := lerpf(5.8, float(b["cruise_speed"]) * 1.12, t_norm)
	var desired_vel := _apply_obstacle_avoidance(b["pos"], desired_dir * target_spd, false)
	_steer_bird(b, desired_vel, dt, 3.8)

	# Vigorous rapid wingbeats lifting clear of the post
	var beat_rate := lerpf(18.5, 13.5, t_norm)
	b["flap_phase"] = float(b["flap_phase"]) + dt * beat_rate
	b["flap_amp"] = lerpf(float(b["flap_amp"]), lerpf(1.18, 0.85, t_norm), 1.0 - exp(-dt * 12.0))
	b["wing_fold"] = lerpf(float(b["wing_fold"]), 0.0, 1.0 - exp(-dt * 10.5))
	b["wing_dihedral"] = lerpf(float(b["wing_dihedral"]), 0.08, 1.0 - exp(-dt * 5.0))
	b["wing_sweep"] = lerpf(float(b["wing_sweep"]), 0.0, 1.0 - exp(-dt * 6.0))
	b["flare_pitch"] = lerpf(float(b["flare_pitch"]), 0.0, 1.0 - exp(-dt * 5.0))
	b["body_bob"] = -sin(float(b["flap_phase"])) * float(b["flap_amp"]) * 0.045

	if t_norm >= 1.0:
		var next_st: int = int(b["takeoff_next_state"])
		_enter_flight_state(b, next_st)

func _enter_flight_state(b: Dictionary, next_state: int) -> void:
	b["state"] = next_state
	b["state_timer"] = 0.0
	if next_state == State.WINDMILL_PLAY:
		b["state_duration"] = _rng.randf_range(14.0, 22.0)
		var rel: Vector3 = (b["pos"] as Vector3) - _wm_tower_pos
		b["orbit_angle"] = atan2(rel.z, rel.x)
		b["orbit_dir"] = 1.0 if _rng.randf() < 0.5 else -1.0
	elif next_state == State.STREAM_SKIM:
		b["state_duration"] = _rng.randf_range(16.0, 24.0)
		b["route_t"] = _nearest_spline_t(_stream_skim_pts, b["pos"])
	elif next_state == State.PAIR_SOAR:
		b["state_duration"] = _rng.randf_range(20.0, 32.0)
		b["route_t"] = _nearest_spline_t(_pair_soar_pts, b["pos"])
	b["burst_flapping"] = true
	b["burst_timer"] = _rng.randf_range(1.4, 2.6)

func _step_windmill_play(b: Dictionary, dt: float) -> void:
	# Organic thermal figure-play around the outside of the spinning windmill sails (never a fixed circle!)
	var dir: float = float(b["orbit_dir"])
	var seed_v: float = float(b["seed"])
	var speed_mod := 1.0 + 0.22 * sin(_time * 0.42 + seed_v)
	b["orbit_angle"] = float(b["orbit_angle"]) + dt * dir * 0.46 * speed_mod
	var ang: float = float(b["orbit_angle"])

	# Asymmetric pear/thermal loop: swings wider on the sunny south/west sail-windward side,
	# tightens gently behind the wheat meadow, and rides rising thermals up and down.
	var rad_x := 10.6 + 2.8 * sin(ang * 2.0 + seed_v) + 1.4 * cos(_time * 0.31 + seed_v)
	var rad_z := 9.2 + 2.5 * cos(ang * 1.5 - seed_v * 0.7)
	# Keep rotor front offset generous so birds play outside the 2.75m sail tips
	var target := Vector3(
		_wm_tower_pos.x + cos(ang) * rad_x + 1.2 * sin(_time * 0.27 + seed_v),
		_wm_tower_pos.y + 6.4 + 2.4 * sin(ang + 0.65) + 1.1 * cos(_time * 0.55 + seed_v),
		_wm_tower_pos.z + sin(ang) * rad_z + 1.6
	)
	var to_target := target - (b["pos"] as Vector3)
	var target_spd := float(b["cruise_speed"]) * lerpf(0.92, 1.16, 0.5 - 0.5 * clampf((b["vel"] as Vector3).y * 0.3, -1.0, 1.0))
	var desired_vel := _apply_obstacle_avoidance(b["pos"], _safe_dir(to_target, b["fwd"]) * target_spd, true)
	_steer_bird(b, desired_vel, dt, 2.45)
	_update_flap_glide_cycle(b, dt, 0.14)

	if float(b["state_timer"]) >= float(b["state_duration"]):
		var r := _rng.randf()
		if r < 0.46 and _try_begin_approach_perch(b, [&"windmill", &"dock", &"meadow"]):
			return
		elif r < 0.80:
			_enter_flight_state(b, State.STREAM_SKIM)
		else:
			b["state_timer"] = 0.0
			b["state_duration"] = _rng.randf_range(12.0, 18.0)
			b["orbit_dir"] = -dir

func _step_stream_skim(b: Dictionary, dt: float) -> void:
	# Multi-waypoint skim over suspension bridge -> ValleyStream -> waterfall spray -> Post Office roof climb
	var spd := float(b["cruise_speed"]) * 1.08
	var route_len := 102.0
	b["route_t"] = fposmod(float(b["route_t"]) + dt * (spd / route_len), 1.0)
	var look_t := fposmod(float(b["route_t"]) + 0.055, 1.0)
	var target := _sample_closed_spline(_stream_skim_pts, look_t)
	# Organic lateral & thermal drift so repeated passes never trace identical rails
	var seed_v: float = float(b["seed"])
	target += Vector3(
		sin(_time * 0.62 + seed_v) * 0.95,
		cos(_time * 0.48 + seed_v * 1.3) * 0.45,
		cos(_time * 0.54 + seed_v) * 0.95
	)

	var desired_dir := _safe_dir(target - (b["pos"] as Vector3), b["fwd"])
	# Swoop slightly faster when skimming low over creek (route_t in 0.18..0.55)
	var is_skimming: bool = float(b["route_t"]) > 0.18 and float(b["route_t"]) < 0.56
	var cur_spd := spd * (1.16 if is_skimming else 0.96)
	var desired_vel := _apply_obstacle_avoidance(b["pos"], desired_dir * cur_spd, true)
	_steer_bird(b, desired_vel, dt, 3.0)

	# During the low stream skim, glide smoothly with swept wings; flap strongly on pull-up climb!
	if is_skimming and desired_vel.y < 0.45:
		b["burst_flapping"] = false
		b["burst_timer"] = maxf(float(b["burst_timer"]), 0.6)
	_update_flap_glide_cycle(b, dt, -0.14 if is_skimming else 0.06, 0.42 if is_skimming else 0.0)

	if float(b["state_timer"]) >= float(b["state_duration"]):
		var r := _rng.randf()
		if r < 0.52 and _try_begin_approach_perch(b, [&"dock", &"meadow", &"windmill"]):
			return
		elif r < 0.85:
			_enter_flight_state(b, State.WINDMILL_PLAY)
		else:
			_enter_flight_state(b, State.PAIR_SOAR)

func _step_pair_soar(b: Dictionary, dt: float) -> void:
	var partner_idx: int = int(b["partner"])
	var is_follower: bool = (not bool(b["is_leader"])) and partner_idx >= 0 and partner_idx < _birds.size()
	var seed_v: float = float(b["seed"])

	if is_follower:
		var leader: Dictionary = _birds[partner_idx]
		var l_state: int = int(leader["state"])
		if l_state == State.APPROACH_PERCH or l_state == State.PERCHED:
			# Mate seeks a nearby free perch to rest beside its leader!
			if _try_begin_approach_perch(b, [&"windmill", &"meadow", &"dock"]):
				return
		# Staggered companion formation: trail ~2.5m behind, weave laterally & slightly above/below
		var l_fwd := _safe_dir(leader["fwd"], Vector3.FORWARD)
		var l_right := _safe_horiz(l_fwd.cross(Vector3.UP))
		if l_right.length_squared() < 0.01:
			l_right = Vector3.RIGHT
		var lat_side := 1.85 + 0.65 * sin(_time * 0.55 + seed_v)
		var v_off := 0.55 + 0.42 * cos(_time * 0.72 + seed_v)
		var target: Vector3 = (leader["pos"] as Vector3) - l_fwd * 2.65 + l_right * lat_side + Vector3.UP * v_off
		var dist := (b["pos"] as Vector3).distance_to(target)
		var catch_spd := clampf(float(b["cruise_speed"]) + (dist - 1.4) * 0.9, 4.8, 10.2)
		var desired_vel := _apply_obstacle_avoidance(b["pos"], _safe_dir(target - (b["pos"] as Vector3), l_fwd) * catch_spd, true)
		_steer_bird(b, desired_vel, dt, 3.2)
		_update_flap_glide_cycle(b, dt, 0.22)
		return

	# Leader or solo grand cross-island tour (Windbell Meadow <-> Windmill Island <-> Emerald Forest)
	var spd := float(b["cruise_speed"])
	var route_len := 215.0
	b["route_t"] = fposmod(float(b["route_t"]) + dt * (spd / route_len), 1.0)
	var look_t := fposmod(float(b["route_t"]) + 0.045, 1.0)
	var target := _sample_closed_spline(_pair_soar_pts, look_t)
	target += Vector3(
		cos(_time * 0.35 + seed_v) * 2.2,
		sin(_time * 0.48 + seed_v) * 1.25,
		sin(_time * 0.29 + seed_v) * 2.2
	)
	var desired_vel := _apply_obstacle_avoidance(b["pos"], _safe_dir(target - (b["pos"] as Vector3), b["fwd"]) * spd, true)
	_steer_bird(b, desired_vel, dt, 2.2)
	_update_flap_glide_cycle(b, dt, 0.24)

	if float(b["state_timer"]) >= float(b["state_duration"]):
		var r := _rng.randf()
		if r < 0.38 and _try_begin_approach_perch(b, [&"meadow", &"windmill", &"dock"]):
			return
		elif r < 0.68 and partner_idx < 0:
			_enter_flight_state(b, State.STREAM_SKIM)
		else:
			b["state_timer"] = 0.0
			b["state_duration"] = _rng.randf_range(18.0, 28.0)

func _try_begin_approach_perch(b: Dictionary, preferred_zones: Array) -> bool:
	var best_idx := -1
	var best_score := 1e9
	var cur_pos: Vector3 = b["pos"]
	for i in range(_perches.size()):
		var p: Dictionary = _perches[i]
		if int(p["occupant"]) != -1:
			continue
		var d := cur_pos.distance_to(p["pos"])
		var zone_bonus := 0.0
		var z_idx := preferred_zones.find(p["zone"])
		if z_idx >= 0:
			zone_bonus = -14.0 + float(z_idx) * 4.0
		var score := d + zone_bonus + _rng.randf_range(-4.0, 4.0)
		if score < best_score:
			best_score = score
			best_idx = i
	if best_idx < 0:
		return false

	_perches[best_idx]["occupant"] = int(b["index"])
	b["perch_idx"] = best_idx
	b["state"] = State.APPROACH_PERCH
	b["state_timer"] = 0.0
	b["state_duration"] = 14.0
	b["burst_flapping"] = true
	return true

func _step_approach_perch(b: Dictionary, dt: float, player_pos: Vector3) -> void:
	var p_idx: int = int(b["perch_idx"])
	if p_idx < 0 or p_idx >= _perches.size():
		_enter_flight_state(b, State.WINDMILL_PLAY)
		return
	var perch_pos: Vector3 = _perches[p_idx]["pos"]
	var perch_look: Vector3 = _perches[p_idx]["look_dir"]

	# Abort landing gracefully if postman is standing right next to the chosen perch!
	if perch_pos.distance_to(player_pos) < STARTLE_RADIUS + 1.0:
		_trigger_startle_takeoff(b, player_pos, true)
		return

	var pos: Vector3 = b["pos"]
	var dist := pos.distance_to(perch_pos)
	# Curved final glide-in: first aim for an entry gate 2.6m in front & 1.3m above the post,
	# then descend and flare cleanly onto the post cap.
	var gate := perch_pos + perch_look * 2.6 + Vector3.UP * 1.35
	var target := gate if dist > 3.6 else perch_pos
	var desired_dir := _safe_dir(target - pos, perch_look)
	var approach_spd := clampf(dist * 1.35 + 1.2, 1.4, float(b["cruise_speed"]) * 0.92)
	var desired_vel := desired_dir * approach_spd
	if dist > 4.2:
		desired_vel = _apply_obstacle_avoidance(pos, desired_vel, false)

	_steer_bird(b, desired_vel, dt, 4.4 if dist < 4.0 else 2.8)

	# Landing flare in final 4.2m: nose pitches up, rapid braking wingbeats slow descent!
	var flare_w := 1.0 - smoothstep(0.4, 4.2, dist)
	b["flare_pitch"] = lerpf(float(b["flare_pitch"]), flare_w * 0.44, 1.0 - exp(-dt * 6.5))
	var brake_freq := lerpf(11.5, 16.8, flare_w)
	b["flap_phase"] = float(b["flap_phase"]) + dt * brake_freq
	b["flap_amp"] = lerpf(float(b["flap_amp"]), lerpf(0.65, 1.08, flare_w), 1.0 - exp(-dt * 9.0))
	b["wing_dihedral"] = lerpf(float(b["wing_dihedral"]), 0.18 * flare_w, 1.0 - exp(-dt * 5.0))
	b["wing_sweep"] = lerpf(float(b["wing_sweep"]), -0.15 * flare_w, 1.0 - exp(-dt * 5.0))
	b["wing_fold"] = lerpf(float(b["wing_fold"]), 0.0, 1.0 - exp(-dt * 6.0))
	b["body_bob"] = -sin(float(b["flap_phase"])) * float(b["flap_amp"]) * 0.036

	# Touchdown!
	if dist <= PERCH_CAPTURE_DIST or (dist < 0.48 and float(b["state_timer"]) > 2.5):
		b["state"] = State.PERCHED
		b["state_timer"] = 0.0
		b["state_duration"] = _rng.randf_range(9.0, 17.5)
		b["pos"] = perch_pos
		b["vel"] = Vector3.ZERO
		b["fwd"] = perch_look
		b["perch_yaw_offset"] = 0.0
		b["perch_look_target"] = 0.0
		b["perch_look_timer"] = _rng.randf_range(1.4, 3.2)
		return

	# Timeout fallback if blocked
	if float(b["state_timer"]) >= float(b["state_duration"]):
		if int(_perches[p_idx]["occupant"]) == int(b["index"]):
			_perches[p_idx]["occupant"] = -1
		b["perch_idx"] = -1
		_enter_flight_state(b, State.WINDMILL_PLAY)

func _update_flap_glide_cycle(b: Dictionary, dt: float, glide_dihedral: float, glide_sweep: float = 0.0) -> void:
	var vel: Vector3 = b["vel"]
	var climbing := vel.y > 0.48
	var diving := vel.y < -0.55

	b["burst_timer"] = float(b["burst_timer"]) - dt
	if climbing:
		# Climbing always invokes rhythmic wingbeats
		b["burst_flapping"] = true
		b["burst_timer"] = maxf(float(b["burst_timer"]), 0.45)
	elif float(b["burst_timer"]) <= 0.0:
		var now_flapping := not bool(b["burst_flapping"])
		if diving:
			now_flapping = false
		b["burst_flapping"] = now_flapping
		b["burst_timer"] = _rng.randf_range(1.4, 2.7) if now_flapping else _rng.randf_range(2.6, 5.2)

	var flapping := bool(b["burst_flapping"])
	var target_amp := (0.86 if climbing else 0.72) if flapping else 0.055
	var freq := float(b["flap_freq"]) * (1.14 if climbing else 1.0) if flapping else 2.2
	b["flap_phase"] = float(b["flap_phase"]) + dt * freq
	b["flap_amp"] = lerpf(float(b["flap_amp"]), target_amp, 1.0 - exp(-dt * (7.0 if flapping else 3.4)))

	var target_dihedral := 0.04 if flapping else (glide_dihedral - (0.22 if diving else 0.0))
	var target_sweep := 0.0 if flapping else maxf(glide_sweep, 0.36 if diving else 0.0)
	b["wing_dihedral"] = lerpf(float(b["wing_dihedral"]), target_dihedral, 1.0 - exp(-dt * 3.5))
	b["wing_sweep"] = lerpf(float(b["wing_sweep"]), target_sweep, 1.0 - exp(-dt * 3.5))
	b["wing_fold"] = lerpf(float(b["wing_fold"]), 0.0, 1.0 - exp(-dt * 6.5))
	b["flare_pitch"] = lerpf(float(b["flare_pitch"]), 0.0, 1.0 - exp(-dt * 5.0))
	b["body_bob"] = -sin(float(b["flap_phase"])) * float(b["flap_amp"]) * 0.034

func _steer_bird(b: Dictionary, desired_vel: Vector3, dt: float, turn_responsiveness: float) -> void:
	var vel: Vector3 = b["vel"]
	if vel.length_squared() < 0.01:
		vel = desired_vel
	else:
		var blend := 1.0 - exp(-dt * turn_responsiveness)
		vel = vel.lerp(desired_vel, blend)

	var spd := vel.length()
	if spd < 0.001:
		vel = (b["fwd"] as Vector3) * 2.0
		spd = 2.0

	var new_pos: Vector3 = (b["pos"] as Vector3) + vel * dt
	b["pos"] = new_pos
	b["vel"] = vel

	var fwd := vel / spd
	fwd.y = clampf(fwd.y, -0.78, 0.78)
	fwd = _safe_dir(fwd, b["fwd"])
	b["fwd"] = fwd

	# Real aerodynamic bank angle computed from signed horizontal yaw rate * airspeed
	var horiz_fwd := _safe_horiz(fwd)
	var prev_horiz: Vector3 = b["prev_horiz_fwd"]
	var turn_sin := prev_horiz.cross(horiz_fwd).y
	var turn_cos := clampf(prev_horiz.dot(horiz_fwd), -1.0, 1.0)
	# Positive yaw_delta means turning left (CCW around +Y), negative means turning right (CW)
	var yaw_rate := atan2(turn_sin, turn_cos) / maxf(dt, 0.001)
	# Bank positive = right wing drops (right turn when yaw_rate < 0)
	var target_bank := clampf(-yaw_rate * spd * 0.088, -0.72, 0.72)
	b["bank"] = lerpf(float(b["bank"]), target_bank, 1.0 - exp(-dt * 5.2))
	b["prev_horiz_fwd"] = horiz_fwd

func _apply_obstacle_avoidance(pos: Vector3, desired_vel: Vector3, enforce_ground: bool) -> Vector3:
	var vel := desired_vel
	var spd := maxf(vel.length(), 2.0)

	# 1. Keep clear of Farwind Windmill Tower cylinder
	var to_tower := Vector2(pos.x - _wm_tower_pos.x, pos.z - _wm_tower_pos.z)
	if pos.y < _wm_tower_pos.y + 10.8 and to_tower.length() < 4.4:
		var push := to_tower.normalized() if to_tower.length_squared() > 0.001 else Vector2(1.0, 0.0)
		var strength := (4.4 - to_tower.length()) / 4.4
		vel += Vector3(push.x, 0.35, push.y) * (spd * strength * 1.45)

	# 2. Keep strictly outside the spinning windmill rotor disc (2.75m sail radius + safety margin)
	var rel_rotor := pos - _wm_rotor_pos
	var disc_r := Vector2(rel_rotor.x, rel_rotor.y).length()
	if absf(rel_rotor.z) < 2.4 and disc_r < 4.2:
		var push_r := _safe_dir(rel_rotor, Vector3(0.0, 0.6, 0.8))
		var strength := (4.2 - disc_r) / 4.2
		vel += push_r * (spd * strength * 1.8)

	# 3. Minimum ground clearance above Windbell Meadow / Windmill Island terrain
	if enforce_ground:
		var min_y := 2.4
		if WindRoute.contains(Vector3(pos.x, WindRoute.BASE + 0.5, pos.z)):
			var wm_s := _wm_surface(Vector2(pos.x - WindRoute.CENTER.x, pos.z - WindRoute.CENTER.y))
			min_y = wm_s.y + 2.2
		elif ForestRoute.contains(Vector3(pos.x, ForestRoute.BASE + 0.5, pos.z)):
			min_y = ForestRoute.BASE + 9.5
		else:
			var d_meadow := Vector2(pos.x - 3.0, pos.z + 1.5).length()
			if d_meadow < 20.0:
				min_y = _surface_y(pos.x, pos.z) + 1.9
		if pos.y < min_y:
			vel.y = maxf(vel.y, (min_y - pos.y) * 3.2 + 1.2)

	return _safe_dir(vel, desired_vel) * spd

func _apply_bird_visuals(b: Dictionary, _dt: float, camera: Camera3D) -> void:
	var gull: Node3D = b["node"]
	if not is_instance_valid(gull):
		return

	var pos: Vector3 = b["pos"]
	var fwd := _safe_dir(b["fwd"], Vector3.FORWARD)
	var flare: float = float(b["flare_pitch"])
	var bank: float = float(b["bank"])

	# Construct orthonormal flight basis without look_at singularity
	var safe_fwd := Vector3(fwd.x, clampf(fwd.y, -0.82, 0.82), fwd.z).normalized()
	var right := safe_fwd.cross(Vector3.UP)
	if right.length_squared() < 1e-5:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var up := right.cross(safe_fwd).normalized()

	# Apply landing flare / preening pitch around local right axis
	if absf(flare) > 0.0005:
		var pitch_b := Basis(right, flare)
		safe_fwd = (pitch_b * safe_fwd).normalized()
		up = (pitch_b * up).normalized()

	# Apply aerodynamic turn bank around forward axis (-Z): positive bank drops right wing
	var cb := cos(bank)
	var sb := sin(bank)
	var rolled_up := (up * cb + right * sb).normalized()
	var rolled_right := (right * cb - up * sb).normalized()
	var basis := Basis(rolled_right, rolled_up, -safe_fwd).orthonormalized()

	gull.position = pos
	gull.basis = basis

	# Smoothly shift StyledSeagull pivot so feet sit right on perch cap when perched
	# and body stays centered on flight trajectory when airborne
	var gull_model: Node3D = b["model"]
	var fold_w: float = float(b["wing_fold"])
	if is_instance_valid(gull_model):
		gull_model.position.y = lerpf(float(b["flight_offset_y"]), -0.012, fold_w)

	# Keep camera lens clear without singular scale
	var size := 1.0
	if camera and is_instance_valid(camera):
		size = smoothstep(2.2, 4.2, gull.global_position.distance_to(camera.global_position))
	gull.visible = size > 0.01
	gull.scale = Vector3.ONE * maxf(size, 0.01)

	SkyDetails.set_bird_wing_state(
		gull,
		float(b["flap_phase"]),
		float(b["flap_amp"]),
		float(b["wing_dihedral"]),
		float(b["body_bob"]),
		float(b["wing_sweep"]),
		fold_w
	)

func _sample_closed_spline(pts: Array[Vector3], t: float) -> Vector3:
	var n := pts.size()
	if n == 0:
		return Vector3.ZERO
	if n == 1:
		return pts[0]
	var scaled := fposmod(t, 1.0) * float(n)
	var i1 := floori(scaled) % n
	var u: float = scaled - floorf(scaled)
	var i0 := (i1 - 1 + n) % n
	var i2 := (i1 + 1) % n
	var i3 := (i1 + 2) % n
	return _catmull_rom(pts[i0], pts[i1], pts[i2], pts[i3], u)

func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)

func _nearest_spline_t(pts: Array[Vector3], pos: Vector3) -> float:
	if pts.is_empty():
		return 0.0
	var best_i := 0
	var best_d := 1e9
	for i in range(pts.size()):
		var d := pos.distance_squared_to(pts[i])
		if d < best_d:
			best_d = d
			best_i = i
	return float(best_i) / float(pts.size())

func _safe_dir(v: Vector3, fallback: Vector3) -> Vector3:
	if v.length_squared() > 1e-6 and v.is_finite():
		return v.normalized()
	if fallback.length_squared() > 1e-6 and fallback.is_finite():
		return fallback.normalized()
	return Vector3.FORWARD

func _safe_horiz(v: Vector3) -> Vector3:
	var h := Vector3(v.x, 0.0, v.z)
	if h.length_squared() > 1e-6 and h.is_finite():
		return h.normalized()
	return Vector3.FORWARD

# --- Inspection helpers for diagnostics & headless regression tests ---

func get_bird_count() -> int:
	return _birds.size()

func get_perches() -> Array[Dictionary]:
	return _perches

func get_bird_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in _birds:
		out.append({
			"name": (b["node"] as Node3D).name if is_instance_valid(b["node"]) else "",
			"state": int(b["state"]),
			"state_name": STATE_NAMES.get(int(b["state"]), "UNKNOWN"),
			"pos": b["pos"],
			"vel": b["vel"],
			"flap_amp": float(b["flap_amp"]),
			"wing_fold": float(b["wing_fold"]),
			"bank": float(b["bank"]),
			"perch_idx": int(b["perch_idx"]),
		})
	return out

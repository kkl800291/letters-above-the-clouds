extends Node
class_name AirshipController

## Free-flight controller & multi-phase auto-mooring autopilot for the "Cloud White" (白云号) airship.
## Seamlessly takes over IslandBuilder.airship_node when boarding, keeps the postman visibly standing
## at the stern helm deck with realistic proportions, provides buoyant Ghibli-paced flight handling,
## and executes a slow, curved, bow-aligned approach and soft berth settle at any of the 7 island jetties.

const ArchipelagoScript := preload("res://scripts/world/archipelago.gd")
const AirshipAssemblyScript := preload("res://scripts/entities/airship_assembly.gd")
const AirshipContrailScript := preload("res://scripts/entities/airship_contrail.gd")
const AirshipKeepsakesScript := preload("res://scripts/entities/airship_keepsakes.gd")

signal boarded(dock_id: StringName)
signal docked(dock_id: StringName, dock_name: String)
signal wind_boost_changed(boost_ratio: float)

enum State { MOORED, FLYING, DOCKING, RECALLING }

const CRUISE_SPEED := 14.5
const REVERSE_SPEED := 4.5
const TURN_SPEED := 0.88
const CLIMB_SPEED := 6.2
const MIN_ALTITUDE := 7.0
const TERRAIN_CLEARANCE := 7.0
const MAX_ALTITUDE := 96.0
const BOARD_RADIUS := 5.2
const BOARD_SHIP_RADIUS := 8.8
const DOCK_GUIDANCE_RADIUS := 32.0
const RECALL_RADIUS := 4.4
const WORLD_LIMIT := 360.0

# Postman standing spot on the modular 4K wooden gondola's open stern deck behind the helm wheel
const RIDER_DECK_OFFSET := AirshipAssemblyScript.RIDER_DECK_OFFSET

var state: int = State.MOORED
var paused := false
var current_dock_id: StringName = &"meadow"
var speed := 0.0
var vertical_speed := 0.0

var _airship: Node3D
var _mesh_child: Node3D
var _helm_wheel: Node3D
var _propellers: Array[Node3D] = []
var _prop_blur_mats: Array[StandardMaterial3D] = []
var _flag_mat: ShaderMaterial
var _lantern_mats: Array[StandardMaterial3D] = []
var _lantern_halos: Array[ShaderMaterial] = []
var _lantern_lights: Array[OmniLight3D] = []
var contrail: AirshipContrailScript
var keepsakes: AirshipKeepsakesScript
var _last_hour := 8.0
var _prop_spin_rate := 2.4
var _flag_steer := 0.0
var _player: PlayerPostman
var _camera: FollowCamera
var _archipelago: ArchipelagoScript
var _island: IslandBuilder
var _yaw := 0.0
var _yaw_rate := 0.0
var _bank := 0.0
var _pitch := 0.0
var _wheel_angle := 0.0
var _time := 0.0
var _bob_time := 0.0
var _aligned_mesh := false

# Multi-phase auto-docking state (Approach -> Berth Settle -> Mooring Hold)
var _dock_target: Dictionary = {}
var _dock_start_pos := Vector3.ZERO
var _dock_start_vel := Vector3.ZERO
var _dock_approach_pos := Vector3.ZERO
var _dock_mid_vel := Vector3.ZERO
var _dock_elapsed := 0.0
var _dock_approach_dur := 2.0
var _dock_settle_dur := 2.0
var _dock_hold_dur := 0.30

# Recalling interpolation state
var _recall_start_pos := Vector3.ZERO
var _recall_start_yaw := 0.0
var _recall_target_dock: Dictionary = {}
var _recall_elapsed := 0.0
var _recall_duration := 2.6

# Nearby dock candidate while flying (for UI prompt)
var nearby_dock: Dictionary = {}

func setup(
	airship_node: Node3D,
	player: PlayerPostman,
	camera: FollowCamera,
	archipelago: ArchipelagoScript,
	island: IslandBuilder
) -> void:
	name = "AirshipController"
	_airship = airship_node
	_player = player
	_camera = camera
	_archipelago = archipelago
	_island = island
	if _airship and _airship.get_child_count() > 0:
		_mesh_child = _airship.get_child(0) as Node3D
		_helm_wheel = _airship.get_node_or_null("HeroAirshipModel/SternHelmDeck/HelmWheel") as Node3D
		if not _helm_wheel:
			_helm_wheel = _airship.get_node_or_null("SternHelmDeck/HelmWheel") as Node3D
	if _island and not _island.airship_handles.is_empty():
		var h: Dictionary = _island.airship_handles
		if h.get("helm_wheel") is Node3D:
			_helm_wheel = h["helm_wheel"]
		if h.get("flag_mat") is ShaderMaterial:
			_flag_mat = h["flag_mat"]
		for p in h.get("propellers", []):
			if p is Node3D:
				_propellers.append(p)
		for bm in h.get("prop_blur_mats", []):
			if bm is StandardMaterial3D:
				_prop_blur_mats.append(bm)
		for lm in h.get("lantern_mats", []):
			if lm is StandardMaterial3D:
				_lantern_mats.append(lm)
		for lh in h.get("lantern_halos", []):
			if lh is ShaderMaterial:
				_lantern_halos.append(lh)
		for ll in h.get("lantern_lights", []):
			if ll is OmniLight3D:
				_lantern_lights.append(ll)
		if h.get("keepsakes") is AirshipKeepsakesScript:
			keepsakes = h["keepsakes"]
	if _airship:
		contrail = AirshipContrailScript.new()
		var trail_parent: Node = _airship.get_parent() if _airship.get_parent() else self
		trail_parent.add_child(contrail)
		contrail.setup(_airship)
	_yaw = _airship.rotation.y if _airship else 0.0

func is_flying() -> bool:
	return state == State.FLYING or state == State.DOCKING

func is_controlling_airship() -> bool:
	return state == State.FLYING

func get_airship_position() -> Vector3:
	return _airship.global_position if _airship else Vector3.ZERO

func _ensure_mesh_forward_aligned() -> void:
	if _aligned_mesh or not _airship:
		return
	_aligned_mesh = true
	if _mesh_child:
		var offset_yaw := _mesh_child.rotation.y
		_mesh_child.rotation.y = 0.0
		_yaw = wrapf(_airship.rotation.y + offset_yaw, -PI, PI)
		_airship.rotation.y = _yaw

func can_board_at_player() -> Dictionary:
	if state != State.MOORED or not _airship or not _player or not _archipelago:
		return {}
	var cur_dock := _archipelago.get_dock_by_id(current_dock_id)
	if not cur_dock.is_empty():
		var d_pier := _player.global_position.distance_to(cur_dock["pier_pos"])
		var d_ship := _player.global_position.distance_to(_airship.global_position)
		if d_pier <= BOARD_RADIUS or d_ship <= BOARD_SHIP_RADIUS:
			return {"action": &"board", "dock": cur_dock}
	for dock in _archipelago.get_docks():
		if dock["id"] == current_dock_id:
			continue
		if _player.global_position.distance_to(dock["pier_pos"]) <= RECALL_RADIUS:
			return {"action": &"recall", "dock": dock}
	return {}

func board() -> bool:
	if state != State.MOORED or not _airship or not _player or not _camera:
		return false
	_ensure_mesh_forward_aligned()
	state = State.FLYING
	# Gentle cast-off drift instead of an abrupt forward/upward lurch
	speed = 1.8
	vertical_speed = 0.85
	_yaw_rate = 0.0
	nearby_dock = {}

	_player.begin_airship_ride()
	_sync_rider_pose()

	_camera.set_flight_mode(true, _airship)
	boarded.emit(current_dock_id)
	return true

func recall_to_dock(dock: Dictionary) -> bool:
	if state != State.MOORED or dock.is_empty() or not _airship:
		return false
	_ensure_mesh_forward_aligned()
	state = State.RECALLING
	_recall_start_pos = _airship.global_position
	_recall_start_yaw = _yaw
	_recall_target_dock = dock
	_recall_elapsed = 0.0
	_recall_duration = clampf(_recall_start_pos.distance_to(dock["moored_pos"]) / 16.0, 2.2, 6.5)
	return true

func begin_docking(dock: Dictionary) -> bool:
	if state != State.FLYING or dock.is_empty() or not _airship:
		return false
	state = State.DOCKING
	wind_boost_changed.emit(0.0)
	_dock_target = dock
	_dock_start_pos = _airship.global_position

	# Carry existing momentum smoothly into the curved approach (no abrupt stop or sideways snap)
	var cur_fwd := Vector3(sin(_yaw), 0.0, cos(_yaw))
	var entry_vel := cur_fwd * speed + Vector3.UP * vertical_speed
	var horiz_entry := Vector2(entry_vel.x, entry_vel.z)
	if horiz_entry.length() > 9.5:
		horiz_entry = horiz_entry.normalized() * 9.5
		entry_vel.x = horiz_entry.x
		entry_vel.z = horiz_entry.y
	entry_vel.y = clampf(entry_vel.y, -4.5, 4.5)
	_dock_start_vel = entry_vel

	var moored_pos: Vector3 = dock["moored_pos"]
	var moored_yaw: float = dock["moored_yaw"]
	var moored_fwd := Vector3(sin(moored_yaw), 0.0, cos(moored_yaw))
	var outward: Vector3 = dock.get("outward", Vector3(-1.0, 0.0, 0.0))
	outward = Vector3(outward.x, 0.0, outward.z)
	if outward.length_squared() < 0.01:
		outward = Vector3(-1.0, 0.0, 0.0)
	else:
		outward = outward.normalized()

	var dist := _dock_start_pos.distance_to(moored_pos)
	var far_factor := clampf((dist - 4.0) / 14.0, 0.0, 1.0)

	# Stage the approach slightly upstream along -moored_fwd and outward over open sky so the ship
	# arcs around the jetty rather than cutting across the island, then glides bow-first into berth.
	var rel := _dock_start_pos - moored_pos
	var on_inland_side := (rel.x * outward.x + rel.z * outward.z) < 0.5
	var lead_back := lerpf(2.2, 7.2, far_factor)
	var lead_out := lerpf(1.0, 4.2, far_factor) + (2.8 if on_inland_side else 0.0)
	var lead_up := lerpf(0.75, 2.1, far_factor)
	_dock_approach_pos = moored_pos - moored_fwd * lead_back + outward * lead_out + Vector3.UP * lead_up
	_dock_approach_pos.y = maxf(_dock_approach_pos.y, _min_terrain_y(_dock_approach_pos))

	# Calm entry velocity from staging point into the berth
	var settle_vec := moored_pos - _dock_approach_pos
	var settle_dist := settle_vec.length()
	var settle_dir := settle_vec / settle_dist if settle_dist > 0.05 else moored_fwd
	var mid_speed := lerpf(2.2, 3.6, far_factor)
	_dock_mid_vel = settle_dir * mid_speed

	var approach_dist := _dock_start_pos.distance_to(_dock_approach_pos)
	_dock_approach_dur = clampf(approach_dist / 5.8, 1.25, 3.4)
	_dock_settle_dur = clampf(settle_dist / 2.6, 1.45, 2.4)
	_dock_hold_dur = 0.30
	_dock_elapsed = 0.0
	return true

func _finish_docking() -> void:
	var dock := _dock_target
	current_dock_id = dock["id"]
	_airship.global_position = dock["moored_pos"]
	_yaw = dock["moored_yaw"]
	_yaw_rate = 0.0
	_bank = 0.0
	_pitch = 0.0
	speed = 0.0
	vertical_speed = 0.0
	_bob_time = 0.0
	_airship.rotation = Vector3(0.0, _yaw, 0.0)
	state = State.MOORED
	nearby_dock = {}

	if _player:
		var drop: Vector3 = dock["disembark_pos"]
		var inland: Vector3 = dock.get("approach_dir", -dock.get("outward", Vector3(-1.0, 0.0, 0.0)))
		inland.y = 0.0
		if inland.length_squared() < 0.01:
			inland = Vector3.FORWARD
		_player.end_airship_ride(drop, inland.normalized())
	if _camera:
		_camera.set_flight_mode(false, _player)
	docked.emit(current_dock_id, dock["name"])

func _min_terrain_y(pos: Vector3) -> float:
	var min_y := MIN_ALTITUDE
	if _island:
		var home_h := _island.get_surface_height(pos.x, pos.z)
		if home_h > -3.0:
			min_y = maxf(min_y, home_h + TERRAIN_CLEARANCE)
	if _archipelago:
		var outer_h := _archipelago.get_surface_height_if_outer(pos)
		if outer_h > -900.0:
			min_y = maxf(min_y, outer_h + TERRAIN_CLEARANCE)
	return min_y

static func _hermite_pos(p0: Vector3, v0: Vector3, p1: Vector3, v1: Vector3, u: float, dur: float) -> Vector3:
	var u2 := u * u
	var u3 := u2 * u
	var m0 := v0 * dur
	var m1 := v1 * dur
	return (2.0 * u3 - 3.0 * u2 + 1.0) * p0 \
		+ (u3 - 2.0 * u2 + u) * m0 \
		+ (-2.0 * u3 + 3.0 * u2) * p1 \
		+ (u3 - u2) * m1

static func _hermite_vel(p0: Vector3, v0: Vector3, p1: Vector3, v1: Vector3, u: float, dur: float) -> Vector3:
	if dur <= 0.0001:
		return Vector3.ZERO
	var u2 := u * u
	var m0 := v0 * dur
	var m1 := v1 * dur
	return ((6.0 * u2 - 6.0 * u) * p0 \
		+ (3.0 * u2 - 4.0 * u + 1.0) * m0 \
		+ (-6.0 * u2 + 6.0 * u) * p1 \
		+ (3.0 * u2 - 2.0 * u) * m1) / dur

func _step_docking(delta: float) -> void:
	_dock_elapsed += delta
	var moored_pos: Vector3 = _dock_target["moored_pos"]
	var moored_yaw: float = _dock_target["moored_yaw"]
	var total_move_dur := _dock_approach_dur + _dock_settle_dur
	var prev_yaw := _yaw

	if _dock_elapsed < _dock_approach_dur:
		# Phase 1: Curved open-sky approach following the bow along the travel path
		var u := clampf(_dock_elapsed / _dock_approach_dur, 0.0, 1.0)
		var pos := _hermite_pos(_dock_start_pos, _dock_start_vel, _dock_approach_pos, _dock_mid_vel, u, _dock_approach_dur)
		var vel := _hermite_vel(_dock_start_pos, _dock_start_vel, _dock_approach_pos, _dock_mid_vel, u, _dock_approach_dur)
		pos.y = maxf(pos.y, _min_terrain_y(pos))
		_airship.global_position = pos

		var horiz_spd := Vector2(vel.x, vel.z).length()
		speed = horiz_spd
		vertical_speed = vel.y
		var desired_yaw := _yaw
		if horiz_spd > 0.7:
			var travel_yaw := atan2(vel.x, vel.z)
			var berth_blend := smoothstep(0.65, 1.0, u)
			desired_yaw = lerp_angle(travel_yaw, moored_yaw, berth_blend)
		else:
			desired_yaw = moored_yaw
		var max_step := TURN_SPEED * 1.25 * delta
		var yaw_err := angle_difference(_yaw, desired_yaw)
		var yaw_step := clampf(yaw_err * (1.0 - exp(-3.8 * delta)), -max_step, max_step)
		_yaw = wrapf(_yaw + yaw_step, -PI, PI)
		var yaw_vel := angle_difference(prev_yaw, _yaw) / maxf(delta, 0.001)
		var target_bank := clampf(-yaw_vel * 0.20, -0.17, 0.17)
		var target_pitch := clampf(-vel.y * 0.022, -0.12, 0.12)
		_bank = lerpf(_bank, target_bank, 1.0 - exp(-4.5 * delta))
		_pitch = lerpf(_pitch, target_pitch, 1.0 - exp(-4.5 * delta))
		_update_helm_wheel(clampf(yaw_vel / TURN_SPEED, -1.0, 1.0), delta)
	elif _dock_elapsed < total_move_dur:
		# Phase 2: Slow, bow-aligned final glide into the mooring berth with soft braking flare
		var t2 := _dock_elapsed - _dock_approach_dur
		var u := clampf(t2 / _dock_settle_dur, 0.0, 1.0)
		var pos := _hermite_pos(_dock_approach_pos, _dock_mid_vel, moored_pos, Vector3.ZERO, u, _dock_settle_dur)
		var vel := _hermite_vel(_dock_approach_pos, _dock_mid_vel, moored_pos, Vector3.ZERO, u, _dock_settle_dur)
		_airship.global_position = pos

		speed = Vector2(vel.x, vel.z).length()
		vertical_speed = vel.y
		var max_step := TURN_SPEED * 1.15 * delta
		var yaw_err := angle_difference(_yaw, moored_yaw)
		var yaw_step := clampf(yaw_err * (1.0 - exp(-3.6 * delta)), -max_step, max_step)
		_yaw = wrapf(_yaw + yaw_step, -PI, PI)
		var yaw_vel := angle_difference(prev_yaw, _yaw) / maxf(delta, 0.001)
		var brake_flare := sin(u * PI) * 0.042 # Subtle ~2.4 deg nose-up cushion while braking
		_bank = lerpf(_bank, clampf(-yaw_vel * 0.14, -0.10, 0.10) * (1.0 - u), 1.0 - exp(-5.0 * delta))
		_pitch = lerpf(_pitch, clampf(-vel.y * 0.018, -0.07, 0.07) + brake_flare, 1.0 - exp(-4.8 * delta))
		_update_helm_wheel(clampf(yaw_vel / TURN_SPEED, -1.0, 1.0) * (1.0 - u), delta)
	else:
		# Phase 3: Brief serene hover stabilization at moored_pos before disembarking
		var u_hold := clampf((_dock_elapsed - total_move_dur) / maxf(_dock_hold_dur, 0.05), 0.0, 1.0)
		_airship.global_position = _airship.global_position.lerp(moored_pos, 1.0 - exp(-10.0 * delta))
		_yaw = lerp_angle(_yaw, moored_yaw, 1.0 - exp(-10.0 * delta))
		_bank = lerpf(_bank, 0.0, 1.0 - exp(-10.0 * delta))
		_pitch = lerpf(_pitch, 0.0, 1.0 - exp(-10.0 * delta))
		speed = 0.0
		vertical_speed = 0.0
		_update_helm_wheel(0.0, delta)
		if u_hold >= 1.0:
			_finish_docking()
			return

	_airship.rotation = Vector3(_pitch, _yaw, _bank)
	_sync_rider_pose()

func _update_helm_wheel(steer_norm: float, delta: float) -> void:
	if not _helm_wheel:
		return
	var target_ang := -steer_norm * deg_to_rad(52.0)
	_wheel_angle = lerpf(_wheel_angle, target_ang, 1.0 - exp(-6.5 * delta))
	_helm_wheel.rotation.z = _wheel_angle

func _update_airship_effects(delta: float, active_speed: float, steer_norm: float) -> void:
	# Spin twin counter-rotating wooden propellers & fade in translucent motion-blur disc
	var target_spin := 2.4 if state == State.MOORED else (6.5 + absf(active_speed) * 1.55)
	_prop_spin_rate = lerpf(_prop_spin_rate, target_spin, 1.0 - exp(-4.0 * delta))
	for i in range(_propellers.size()):
		var dir := 1.0 if i % 2 == 0 else -1.0
		_propellers[i].rotation.z = wrapf(_propellers[i].rotation.z + dir * _prop_spin_rate * delta, -PI, PI)
	var blur_alpha := clampf((_prop_spin_rate - 10.5) / 16.0, 0.0, 0.32)
	for bm in _prop_blur_mats:
		bm.albedo_color = Color(0.95, 0.89, 0.76, blur_alpha)

	# Drive fluttering postal pennant shader with live airspeed & turn wind bend
	if _flag_mat:
		var spd_ratio := clampf(absf(active_speed) / CRUISE_SPEED, 0.0, 1.2)
		_flag_steer = lerpf(_flag_steer, clampf(-steer_norm, -1.0, 1.0), 1.0 - exp(-3.5 * delta))
		_flag_mat.set_shader_parameter("wind_speed", lerpf(3.8, 11.2, spd_ratio))
		_flag_mat.set_shader_parameter("wave_amp", lerpf(0.11, 0.25, spd_ratio))
		_flag_mat.set_shader_parameter("steer_bend", _flag_steer * 0.45)

	if contrail:
		contrail.step(delta, active_speed, state != State.MOORED)
	if keepsakes:
		keepsakes.tick(delta, active_speed, _last_hour)

func sync_keepsakes(stamps: Array) -> void:
	if keepsakes:
		keepsakes.sync_stamps(stamps)

func unlock_keepsake(island_id: String) -> bool:
	return keepsakes.unlock_keepsake(island_id) if keepsakes else false

func update_daylight(hour: float, rain_weight: float = 0.0) -> void:
	_last_hour = hour
	# Smooth warm cabin lantern glow: gentle amber in daylight, bright welcoming gold at dusk & night (plus cozy glow in drizzle!)
	var dusk := smoothstep(16.6, 19.4, hour)
	var pre_dawn := 1.0 - smoothstep(5.4, 7.2, hour)
	var night := maxf(maxf(dusk, pre_dawn), rain_weight * 0.45)
	var glass_col := Color("d8d0bc").lerp(Color("ffea9e") * 1.38, night)
	for lm in _lantern_mats:
		lm.albedo_color = glass_col
	var halo_i := smoothstep(0.05, 0.92, night) * 0.88
	for lh in _lantern_halos:
		lh.set_shader_parameter("intensity", halo_i)
	var deck_e := smoothstep(0.05, 0.92, night) * 1.95
	for ll in _lantern_lights:
		ll.visible = deck_e > 0.01
		ll.light_energy = deck_e
	if contrail:
		contrail.update_atmosphere(hour, rain_weight)

func _physics_process(delta: float) -> void:
	if not _airship or paused:
		return
	_time += delta

	if state == State.MOORED:
		_bob_time += delta
		var cur_dock := _archipelago.get_dock_by_id(current_dock_id) if _archipelago else {}
		if not cur_dock.is_empty():
			var base_p: Vector3 = cur_dock["moored_pos"]
			_airship.global_position = base_p + Vector3(0.0, sin(_bob_time * 1.15) * 0.28, 0.0)
			if _aligned_mesh:
				_airship.rotation = Vector3(0.0, _yaw, sin(_bob_time * 0.85) * deg_to_rad(1.8))
			else:
				_airship.rotation_degrees.z = sin(_bob_time * 0.85) * 1.8
		_update_airship_effects(delta, 0.0, 0.0)
		return

	if state == State.RECALLING:
		_recall_elapsed = minf(_recall_elapsed + delta, _recall_duration)
		var u := smoothstep(0.0, 1.0, _recall_elapsed / _recall_duration)
		var target_pos: Vector3 = _recall_target_dock["moored_pos"]
		var target_yaw: float = _recall_target_dock["moored_yaw"]
		var arc_lift := sin(u * PI) * 7.5
		var pos := _recall_start_pos.lerp(target_pos, u) + Vector3.UP * arc_lift
		_airship.global_position = pos
		var travel := target_pos - _recall_start_pos
		var transit_yaw := atan2(travel.x, travel.z) if Vector2(travel.x, travel.z).length() > 1.0 else target_yaw
		var desired_yaw := lerp_angle(transit_yaw, target_yaw, smoothstep(0.68, 1.0, u))
		_yaw = lerp_angle(_yaw, desired_yaw, 1.0 - exp(-3.5 * delta))
		_bank = lerpf(_bank, 0.0, 1.0 - exp(-4.0 * delta))
		_pitch = lerpf(_pitch, -cos(u * PI) * 0.06, 1.0 - exp(-4.0 * delta))
		_airship.rotation = Vector3(_pitch, _yaw, _bank)
		_update_airship_effects(delta, 10.0 * sin(u * PI), 0.0)
		if _recall_elapsed >= _recall_duration - 0.001:
			current_dock_id = _recall_target_dock["id"]
			_yaw = target_yaw
			_bank = 0.0
			_pitch = 0.0
			_bob_time = 0.0
			_airship.global_position = target_pos
			_airship.rotation = Vector3(0.0, _yaw, 0.0)
			state = State.MOORED
		return

	if state == State.DOCKING:
		_step_docking(delta)
		_update_airship_effects(delta, speed, _yaw_rate / TURN_SPEED)
		return

	# --- State.FLYING ---
	var throttle := Input.get_axis("move_down", "move_up") # W = +1, S = -1
	var steer := Input.get_axis("move_right", "move_left") # A = +1 (turn left), D = -1 (turn right)
	var climb := 0.0
	if Input.is_action_pressed("jump") or Input.is_key_pressed(KEY_Q):
		climb += 1.0
	if Input.is_action_pressed("sprint") or Input.is_key_pressed(KEY_C):
		climb -= 1.0

	var max_spd := CRUISE_SPEED
	var target_speed := throttle * max_spd if throttle >= 0.0 else throttle * REVERSE_SPEED
	var accel := 6.4 if absf(target_speed) > absf(speed) else 3.9
	speed = move_toward(speed, target_speed, accel * delta)
	wind_boost_changed.emit(clampf((speed - 8.5) / 8.0, 0.0, 0.25))

	# Smooth rudder inertia so turning feels weighty and graceful
	var target_yaw_rate := steer * TURN_SPEED
	_yaw_rate = lerpf(_yaw_rate, target_yaw_rate, 1.0 - exp(-4.2 * delta))
	_yaw = wrapf(_yaw + _yaw_rate * delta, -PI, PI)

	var target_vy := climb * CLIMB_SPEED
	var v_accel := 7.8 if absf(target_vy) > absf(vertical_speed) else 5.6
	vertical_speed = move_toward(vertical_speed, target_vy, v_accel * delta)

	var forward := Vector3(sin(_yaw), 0.0, cos(_yaw))
	var next_pos := _airship.global_position + forward * speed * delta + Vector3.UP * vertical_speed * delta

	var radial := Vector2(next_pos.x, next_pos.z)
	if radial.length() > WORLD_LIMIT:
		radial = radial.normalized() * WORLD_LIMIT
		next_pos.x = radial.x
		next_pos.z = radial.y

	var min_y := _min_terrain_y(next_pos)
	next_pos.y = clampf(next_pos.y, min_y, MAX_ALTITUDE)
	_airship.global_position = next_pos

	# Calm, buoyant Miyazaki airship attitude
	var sway_roll := sin(_time * 0.95) * deg_to_rad(1.1)
	var target_bank := clampf(-_yaw_rate * 0.20 * clampf(absf(speed) / 8.0 + 0.45, 0.45, 1.0), -0.18, 0.18) + sway_roll
	var target_pitch := clampf(-vertical_speed * 0.020 + (speed / max_spd) * 0.025, -0.14, 0.14)
	_bank = lerpf(_bank, target_bank, 1.0 - exp(-4.0 * delta))
	_pitch = lerpf(_pitch, target_pitch, 1.0 - exp(-4.0 * delta))
	_airship.rotation = Vector3(_pitch, _yaw, _bank)

	_update_helm_wheel(steer, delta)
	_update_airship_effects(delta, speed, _yaw_rate / TURN_SPEED)
	_sync_rider_pose()
	_update_nearby_dock()

func _sync_rider_pose() -> void:
	if not _player or not _airship:
		return
	var deck_offset := _airship.global_basis * RIDER_DECK_OFFSET
	_player.global_basis = _airship.global_basis
	_player.global_position = _airship.global_position + deck_offset
	if _player._visual_root:
		_player._visual_root.rotation = Vector3.ZERO
	_player.reset_physics_interpolation()

func _update_nearby_dock() -> void:
	nearby_dock = {}
	if not _archipelago or not _airship:
		return
	var best_d := DOCK_GUIDANCE_RADIUS
	for dock in _archipelago.get_docks():
		var d := _airship.global_position.distance_to(dock["moored_pos"])
		if d < best_d:
			best_d = d
			nearby_dock = dock

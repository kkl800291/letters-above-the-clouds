extends Camera3D
class_name FollowCamera

signal view_changed(free: bool)
signal view_blended(weight: float)

const HOME_YAW := 4.0 * PI / 180.0
const HOME_PITCH := 16.0 * PI / 180.0
const HOME_DISTANCE := 12.8
const MIN_PITCH := 8.0 * PI / 180.0
const MAX_PITCH := 60.0 * PI / 180.0
const MIN_DISTANCE := 4.6
const MAX_DISTANCE := 21.0
const FLIGHT_DEFAULT_DISTANCE := 31.0
const FLIGHT_MIN_DISTANCE := 15.0
const FLIGHT_MAX_DISTANCE := 46.0
const AIM_HEIGHT := 0.80
const TELEPORT_DISTANCE := 6.0
const FIXED_OFFSET := Vector3(-2.6, 15.8, 34.5)
const FIXED_AHEAD := Vector3(-4.0, 0.8, -2.8)

@export var mouse_sensitivity := 0.0042
@export var key_turn_speed := 2.15

var free_view := true
var controls_locked := false:
	set(value):
		controls_locked = value
		if value:
			_end_drag()

var _target: Node3D
var _focus: Vector3
var _yaw := HOME_YAW
var _pitch := HOME_PITCH
var _desired_yaw := HOME_YAW
var _desired_pitch := HOME_PITCH
var _distance := HOME_DISTANCE
var _desired_distance := HOME_DISTANCE
var _fixed_zoom := 1.0
var _desired_fixed_zoom := 1.0
var _blend := 1.0
var _last_weight := -1.0
var _probe := PhysicsShapeQueryParameters3D.new()
var _headroom := PhysicsRayQueryParameters3D.new()
var _terrain_pitch := 0.0
var _transition_yaw := HOME_YAW
var _return_from: Vector2
var _return_progress := 1.0
var _drag_button := MOUSE_BUTTON_NONE
var _cursor_origin: Vector2
var _previous_mouse_mode := Input.MOUSE_MODE_VISIBLE
var _flight_mode := false
var _flight_blend := 0.0
var _speed_fov_boost := 0.0
var _saved_foot_distance := HOME_DISTANCE
var _saved_foot_pitch := HOME_PITCH

func _ready() -> void:
	projection = Camera3D.PROJECTION_PERSPECTIVE
	near = 0.08
	far = 960.0
	var sphere := SphereShape3D.new()
	sphere.radius = 0.41
	_probe.shape = sphere
	_probe.collision_mask = 2
	_headroom.collision_mask = _probe.collision_mask
	get_window().focus_exited.connect(_end_drag)

func frame_doorway(yaw: float) -> void:
	controls_locked = true
	_desired_yaw = yaw
	_desired_distance = 6.35
	_desired_pitch = deg_to_rad(18.0)

func set_target(node: Node3D) -> void:
	_target = node
	snap_to_target()

func set_flight_mode(enabled: bool, target_node: Node3D) -> void:
	if _flight_mode == enabled and _target == target_node:
		return
	if enabled and not _flight_mode:
		_saved_foot_distance = _desired_distance
		_saved_foot_pitch = _desired_pitch
		_desired_distance = FLIGHT_DEFAULT_DISTANCE
		_desired_pitch = deg_to_rad(15.5)
	elif not enabled and _flight_mode:
		_desired_distance = _saved_foot_distance
		_desired_pitch = _saved_foot_pitch
		_speed_fov_boost = 0.0
	_flight_mode = enabled
	_target = target_node
	if target_node:
		_focus = target_node.global_position

func set_speed_fov_boost(amount: float) -> void:
	_speed_fov_boost = clampf(amount, 0.0, 1.0)

func snap_to_target() -> void:
	if not _target:
		return
	_focus = _target.global_position
	_blend = 1.0 if free_view else 0.0
	_yaw = _desired_yaw
	_pitch = _desired_pitch
	_distance = _desired_distance
	_fixed_zoom = _desired_fixed_zoom
	_terrain_pitch = 0.0
	_return_progress = 1.0
	_place_camera(0.0)
	reset_physics_interpolation()

func set_free_view(enabled: bool) -> void:
	if free_view == enabled:
		return
	_end_drag()
	free_view = enabled
	view_changed.emit(free_view)

func reset_view() -> void:
	if free_view:
		_return_from = Vector2(_yaw, _pitch)
		_return_progress = 0.0
		_desired_yaw = HOME_YAW
		_desired_pitch = HOME_PITCH
		_desired_distance = HOME_DISTANCE
	else:
		_desired_fixed_zoom = 1.0

func _orbit(amount: Vector2) -> void:
	if amount.is_zero_approx():
		return
	if _return_progress < 1.0:
		_return_progress = 1.0
		_desired_yaw = _yaw
		_desired_pitch = _pitch
	_desired_yaw = wrapf(_desired_yaw - amount.x, -PI, PI)
	_desired_pitch = clampf(_desired_pitch + amount.y, MIN_PITCH, MAX_PITCH)

func _zoom_by(factor: float) -> void:
	if free_view:
		var min_d := FLIGHT_MIN_DISTANCE if _flight_mode else MIN_DISTANCE
		var max_d := FLIGHT_MAX_DISTANCE if _flight_mode else MAX_DISTANCE
		_desired_distance = clampf(_desired_distance * factor, min_d, max_d)
	else:
		_desired_fixed_zoom = clampf(_desired_fixed_zoom * factor, 0.62, 1.45)

func _end_drag() -> void:
	if _drag_button == MOUSE_BUTTON_NONE:
		return
	_drag_button = MOUSE_BUTTON_NONE
	Input.mouse_mode = _previous_mouse_mode
	if get_window().has_focus() and _previous_mouse_mode == Input.MOUSE_MODE_VISIBLE:
		get_viewport().warp_mouse(_cursor_origin)

func _exit_tree() -> void:
	_end_drag()

# Receive releases even over UI. Start a drag only if no UI consumed the press.
func _input(event: InputEvent) -> void:
	if _drag_button == MOUSE_BUTTON_NONE:
		return
	if event is InputEventMouseMotion:
		_orbit(event.screen_relative * mouse_sensitivity)
	elif (event is InputEventMouseButton and event.button_index == _drag_button and not event.pressed) \
			or event.is_action_pressed("ui_cancel"):
		_end_drag()
	else:
		return
	get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if controls_locked:
		return
	if event is InputEventKey and (event.meta_pressed or event.ctrl_pressed or event.alt_pressed):
		return
	if event.is_action_pressed("camera_toggle"):
		set_free_view(not free_view)
	elif event.is_action_pressed("camera_reset"):
		reset_view()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var steps := -1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
			_zoom_by(exp(steps * 0.095 * (event.factor if event.factor > 0.0 else 1.0)))
		elif free_view and _drag_button == MOUSE_BUTTON_NONE and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_drag_button = event.button_index
			_cursor_origin = event.position
			_previous_mouse_mode = Input.mouse_mode
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			return
	elif event is InputEventMagnifyGesture and event.factor > 0.0:
		_zoom_by(1.0 / event.factor)
	elif event is InputEventPanGesture:
		if free_view:
			_orbit(event.delta * 0.032)
		else:
			_zoom_by(exp(event.delta.y * 0.025))
	else:
		return
	get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	if not _target:
		return
	var pos := _target.global_position
	if pos.distance_squared_to(_focus) > TELEPORT_DISTANCE * TELEPORT_DISTANCE:
		snap_to_target()
		return
	if not controls_locked:
		if free_view:
			var turn := Input.get_vector("camera_left", "camera_right", "camera_up", "camera_down")
			_orbit(turn * Vector2(1.0, 0.68) * key_turn_speed * delta)
		var zoom := Input.get_axis("camera_closer", "camera_farther")
		if zoom != 0.0:
			_zoom_by(exp(zoom * delta * 1.4))

	if _return_progress < 1.0:
		_return_progress = minf(1.0, _return_progress + delta / 0.48)
		var ease := smoothstep(0.0, 1.0, _return_progress)
		_yaw = lerp_angle(_return_from.x, _desired_yaw, ease)
		_pitch = lerpf(_return_from.y, _desired_pitch, ease)
	else:
		var angle_weight := 1.0 - exp(-24.0 * delta)
		_yaw = lerp_angle(_yaw, _desired_yaw, angle_weight)
		_pitch = lerpf(_pitch, _desired_pitch, angle_weight)
	_distance = lerpf(_distance, _desired_distance, 1.0 - exp(-11.0 * delta))
	_fixed_zoom = lerpf(_fixed_zoom, _desired_fixed_zoom, 1.0 - exp(-7.0 * delta))
	_blend = move_toward(_blend, 1.0 if free_view else 0.0, 2.35 * delta)
	_flight_blend = move_toward(_flight_blend, 1.0 if _flight_mode else 0.0, 1.8 * delta)
	if _flight_mode and _target and _drag_button == MOUSE_BUTTON_NONE:
		# Gently trail behind the airship bow while still letting the player freely orbit anytime
		var behind_yaw := wrapf(_target.rotation.y + PI, -PI, PI)
		_desired_yaw = lerp_angle(_desired_yaw, behind_yaw, 1.0 - exp(-1.15 * delta))
	var follow := lerpf(4.4, 13.0, _blend)
	_focus.x = lerpf(_focus.x, pos.x, 1.0 - exp(-follow * delta))
	_focus.z = lerpf(_focus.z, pos.z, 1.0 - exp(-follow * delta))
	_focus.y = clampf(lerpf(_focus.y, pos.y, 1.0 - exp(-6.0 * delta)), pos.y - 0.55, pos.y + 0.32)
	_place_camera(delta)

func _place_camera(delta: float) -> void:
	# Interpolate around the player, never through them when views face opposite ways.
	var weight := smoothstep(0.0, 1.0, _blend)
	var center := _focus + Vector3.UP * lerpf(AIM_HEIGHT, 1.5, _flight_blend)
	var yaw := _yaw
	var pitch := _pitch
	var radius := _distance
	if weight < 1.0:
		var dock := clampf((-_focus.x - 4.0) / 10.0, 0.0, 1.0)
		var ahead := FIXED_AHEAD + Vector3(-dock * 2.2, 0.0, -dock * 0.6)
		var fixed_center := Vector3(clampf(_focus.x, -12.5, 16.0), _focus.y, clampf(_focus.z, -14.0, 9.5))
		var arm := FIXED_OFFSET * _fixed_zoom * (1.0 + dock * 0.14) - ahead
		center = (fixed_center + ahead).lerp(center, weight)
		var fixed_yaw := atan2(arm.x, arm.z)
		# Stay on one arc even if input crosses the +/- PI seam while switching.
		if _last_weight <= 0.0 or _last_weight >= 1.0:
			_transition_yaw = fixed_yaw
		_transition_yaw += angle_difference(_transition_yaw, yaw)
		yaw = lerpf(fixed_yaw, _transition_yaw, weight)
		pitch = lerpf(asin(arm.y / arm.length()), pitch, weight)
		radius = lerpf(arm.length(), radius, weight)
	if weight != _last_weight:
		_last_weight = weight
		view_blended.emit(weight)
	var outward := Vector3(sin(yaw), 0.0, cos(yaw))
	if weight > 0.0 and Engine.is_in_physics_frame():
		var minimum := _ground_pitch(outward, pitch)
		# Keep the zoom level stable at river banks. Ease back to the user's
		# angle once clear, without letting a receding slope pull the lens down.
		if minimum > pitch:
			_terrain_pitch = lerpf(maxf(_terrain_pitch, pitch), minimum, 1.0 - exp(-16.0 * delta))
			if (minimum - _terrain_pitch) * _distance > 0.2:
				# A quick turn can outrun the damping. Guard the near plane without
				# snapping all the way up for an obstacle halfway along the arm.
				var base := center + outward * (radius * cos(_terrain_pitch))
				_headroom.from = base + Vector3.UP * (radius + 0.5)
				_headroom.to = base + Vector3.UP * (radius * sin(_terrain_pitch) - 0.25)
				var ground := get_world_3d().direct_space_state.intersect_ray(_headroom)
				if not ground.is_empty():
					var lift: float = (ground.position.y + 0.25 - center.y) / radius
					_terrain_pitch = maxf(_terrain_pitch, asin(clampf(lift, 0.0, sin(MAX_PITCH))))
		else:
			_terrain_pitch = move_toward(_terrain_pitch, 0.0, delta * 0.88)
		pitch = lerpf(pitch, maxf(pitch, _terrain_pitch), weight)
	else:
		_terrain_pitch = 0.0
	global_position = center + (outward * cos(pitch) + Vector3.UP * sin(pitch)) * radius
	# Aim slightly above the pivot to leave room to see the path ahead.
	global_rotation = Vector3(-pitch + deg_to_rad(4.0) * weight, yaw, 0.0)
	fov = lerpf(31.0, 42.0, weight) + _flight_blend * (3.5 + _speed_fov_boost * 7.5)

# Only terrain and walkable decks are in this mask. Most frames need one sweep.
# Search for the lowest clear angle only if a hillside actually crosses the arm.
func _ground_pitch(outward: Vector3, requested: float) -> float:
	_probe.transform = Transform3D(Basis.IDENTITY, _focus + Vector3.UP * AIM_HEIGHT)
	var space := get_world_3d().direct_space_state
	var lower := requested
	var upper := deg_to_rad(46.0)
	if requested >= upper:
		return requested
	var angle := requested
	for attempt in 7:
		_probe.motion = (outward * cos(angle) + Vector3.UP * sin(angle)) * _distance
		var hit := space.cast_motion(_probe)[0] < 1.0
		if not hit:
			if attempt == 0:
				return requested
			upper = angle
		else:
			lower = angle
		angle = (lower + upper) * 0.5
	return upper

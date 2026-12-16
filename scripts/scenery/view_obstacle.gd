extends RefCounted
## Fade a whole landmark instead of cutting a circular hole through its walls.
## Work in its local frame so the same test follows a moving or scaled ship.

var _root: Node3D
var _center: Vector3
var _radii: Vector3
var _parts: Array[MeshInstance3D] = []
var _last_fade := 0.0

func _init(model: Node3D, center: Vector3, radii: Vector3) -> void:
	_root = model
	_center = center
	_radii = radii
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.get_parent() is InteractableSpot:
			_parts.append(mesh)

func matches(node: Node3D) -> bool:
	return _root == node

func reset() -> void:
	if is_zero_approx(_last_fade):
		return
	_last_fade = 0.0
	for mesh in _parts:
		mesh.transparency = 0.0

func update(focus: Vector3, camera: Vector3) -> void:
	if not is_instance_valid(_root) or _root.global_position.distance_squared_to(focus) > 2500.0:
		reset()
		return
	var local := _root.global_transform.affine_inverse()
	var start := (local * focus - _center) / _radii
	var end := (local * camera - _center) / _radii
	var closest := Geometry3D.get_closest_point_to_segment(Vector3.ZERO, start, end)
	# Keep scenery just behind the player visible, even when standing at a door.
	var depth := (closest - start).length()
	var fade := (1.0 - smoothstep(0.84, 1.19, closest.length())) * smoothstep(0.0, 0.42, depth)
	if is_equal_approx(fade, _last_fade):
		return
	_last_fade = fade
	for mesh in _parts:
		mesh.transparency = fade

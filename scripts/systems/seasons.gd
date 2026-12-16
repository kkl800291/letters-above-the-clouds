extends Node

## Outdoor Four-Season Visual Controller (0=Spring, 1=Summer, 2=Autumn, 3=Winter).
## Drives terrain, grass, canopy, meadow flower, and rim-pasture shader uniforms plus
## lightweight seasonal ground accents & GPU particles without touching lighting, sky, UI, or input.

const SeasonAccents := preload("res://scripts/systems/season_art/season_accents.gd")

const SPRING := 0
const SUMMER := 1
const AUTUMN := 2
const WINTER := 3

const SHADER_TERRAIN := "res://shaders/ghibli_terrain.gdshader"
const SHADER_OUTER_MEADOW := "res://shaders/outer_meadow.gdshader"
const SHADER_GRASS := "res://shaders/ghibli_grass.gdshader"
const SHADER_FOLIAGE := "res://shaders/ghibli_foliage.gdshader"
const SHADER_TOON_NATURE := "res://shaders/ghibli_toon_nature.gdshader"

# Weights encoding: x=Spring, y=Autumn, z=Winter. Summer is Vector3.ZERO (exact original look).
const SEASON_WEIGHT_TABLE: Array[Vector3] = [
	Vector3(1.0, 0.0, 0.0),
	Vector3(0.0, 0.0, 0.0),
	Vector3(0.0, 1.0, 0.0),
	Vector3(0.0, 0.0, 1.0),
]

var _island: Node3D
var _accents: SeasonAccents
var _tracked_materials: Array[ShaderMaterial] = []
var _foliage_roles: Dictionary = {} # instance_id -> int (1=canopy, 2=flowers, 3=turf/stone rim)

var _target_season: int = SUMMER
var _current_weights: Vector3 = Vector3.ZERO
var _start_weights: Vector3 = Vector3.ZERO
var _target_weights: Vector3 = Vector3.ZERO
var _blend_elapsed: float = 0.0
var _blend_duration: float = 0.0
var _blending: bool = false

func setup(island: Node3D) -> void:
	_clear_visuals()
	_island = island
	_tracked_materials.clear()
	_foliage_roles.clear()

	if not is_instance_valid(_island):
		return

	var seen: Dictionary = {}
	_collect_materials(_island, seen)

	_accents = SeasonAccents.new()
	_accents.build(_island)

	# Apply current weights immediately (defaults to exact Summer = Vector3.ZERO,
	# or honors a set_season() call made before setup()).
	_apply_current_weights()

func register_subtree(subtree: Node) -> void:
	if not is_instance_valid(subtree):
		return
	var seen: Dictionary = {}
	for mat in _tracked_materials:
		seen[mat.get_instance_id()] = true
	_collect_materials(subtree, seen)
	_apply_current_weights()

func set_season(index: int, blend_seconds: float = 1.5) -> void:
	var clamped := clampi(index, SPRING, WINTER)
	_target_season = clamped
	_target_weights = SEASON_WEIGHT_TABLE[clamped]

	if blend_seconds <= 0.0:
		_blending = false
		_blend_elapsed = 0.0
		_blend_duration = 0.0
		_start_weights = _target_weights
		_current_weights = _target_weights
		_apply_current_weights()
		return

	_start_weights = _current_weights
	_blend_elapsed = 0.0
	_blend_duration = blend_seconds
	_blending = true
	if _start_weights.is_equal_approx(_target_weights):
		_blending = false
		_current_weights = _target_weights
		_apply_current_weights()

func get_season() -> int:
	return _target_season

func get_season_weights() -> Vector3:
	return _current_weights

func is_blending() -> bool:
	return _blending

func get_tracked_material_count() -> int:
	return _tracked_materials.size()

func set_focus(world_pos: Vector3) -> void:
	if _accents:
		_accents.set_focus(world_pos)

func _process(delta: float) -> void:
	if not _blending:
		return
	_blend_elapsed = minf(_blend_elapsed + maxf(delta, 0.0), _blend_duration)
	var u := clampf(_blend_elapsed / maxf(_blend_duration, 0.0001), 0.0, 1.0)
	var smooth := u * u * (3.0 - 2.0 * u)
	_current_weights = _start_weights.lerp(_target_weights, smooth)
	if _blend_elapsed >= _blend_duration - 0.00001:
		_current_weights = _target_weights
		_blending = false
	_apply_current_weights()

func _exit_tree() -> void:
	_clear_visuals()
	_tracked_materials.clear()
	_foliage_roles.clear()
	_island = null

func _clear_visuals() -> void:
	if _accents:
		_accents.cleanup()
		_accents = null

func _apply_current_weights() -> void:
	for mat in _tracked_materials:
		if is_instance_valid(mat):
			mat.set_shader_parameter("season_weights", _current_weights)
	if _accents:
		_accents.apply_weights(_current_weights)

func _collect_materials(node: Node, seen: Dictionary) -> void:
	if node.name == "SeasonVisuals":
		return
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		if gi.material_override is ShaderMaterial:
			_register_material(gi.material_override as ShaderMaterial, gi.name, seen)
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for surf_idx in range(mi.mesh.get_surface_count()):
				var surf_mat := mi.get_surface_override_material(surf_idx)
				if surf_mat == null:
					surf_mat = mi.mesh.surface_get_material(surf_idx)
				if surf_mat is ShaderMaterial:
					_register_material(surf_mat as ShaderMaterial, mi.name, seen)
	for child in node.get_children():
		_collect_materials(child, seen)

func _register_material(mat: ShaderMaterial, node_name: String, seen: Dictionary) -> void:
	if not mat or not mat.shader:
		return
	var shader_path := mat.shader.resource_path
	if shader_path not in [SHADER_TERRAIN, SHADER_OUTER_MEADOW, SHADER_GRASS, SHADER_FOLIAGE, SHADER_TOON_NATURE]:
		return

	var id := mat.get_instance_id()
	if shader_path == SHADER_FOLIAGE:
		var role := _classify_foliage_role(mat, node_name)
		if role == 0:
			return
		var prev_role: int = int(_foliage_roles.get(id, 0))
		# Higher specificity (1=canopy, 2=flowers) takes precedence over 3=turf rim.
		if prev_role == 0 or role < prev_role:
			_foliage_roles[id] = role
			mat.set_shader_parameter("season_role", role)
		if not seen.has(id):
			seen[id] = true
			_tracked_materials.append(mat)
		return

	if not seen.has(id):
		seen[id] = true
		_tracked_materials.append(mat)

func _classify_foliage_role(mat: ShaderMaterial, node_name: String) -> int:
	var low := node_name.to_lower()
	# Explicit skip for shadows-only dummy meshes, wood structures, birds, windmills, buildings.
	if low.contains("shade") or low.contains("branch") or low.contains("rail") or low.contains("jetty") \
			or low.contains("fence") or low.contains("bench") or low.contains("enamel") \
			or low.contains("gull") or low.contains("bird") or low.contains("sail") or low.contains("tower"):
		return 0
	if low.contains("canopy") or low.contains("foliage") or low.contains("crown"):
		return 1
	if low.contains("flower") or low.contains("iris") or low.contains("herb") or low.contains("flora") or low.contains("blossom"):
		return 2
	if low.contains("pasture") or low.contains("riverstones") or low.contains("turf"):
		return 3

	# Fallback by breeze parameter for additional islands/trees built with _paint(breeze, shade).
	var breeze_val = mat.get_shader_parameter("breeze")
	if breeze_val is float:
		var b: float = breeze_val
		if b >= 0.50:
			return 1
		if b > 0.05:
			return 2
	return 0

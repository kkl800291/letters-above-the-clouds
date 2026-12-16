extends CharacterBody3D
class_name PlayerPostman

signal respawned
signal stepped(running: bool)
signal jumped
signal landed(impact: float)

const PostmanRigModifierScript := preload("res://scripts/postman_rig_modifier.gd")

const COYOTE_TIME := 0.10
const JUMP_BUFFER_TIME := 0.10
const FALL_GRAVITY_MULT := 1.28
const RELEASE_GRAVITY_MULT := 1.55
const RUN_PHASE_OFFSET := -0.18
const DUST_POOL_SIZE := 16
const RUN_STRIKE_PHASES := [0.17, 0.42, 0.67, 0.92]
const WALK_STRIKE_PHASES := [0.10, 0.35, 0.60, 0.85]
const IDLE_QUIRK_INTERVAL := 8.0

enum LocoState { IDLE, WALK, RUN, AIR }

@export var walk_speed: float = 1.2
@export var sprint_speed: float = 3.8
@export var jump_velocity: float = 6.2
@export var turn_speed: float = 10.5

var camera_ref: Camera3D
var grass_material: ShaderMaterial
var spawn_position: Vector3 = Vector3(1.8, 1.6, 1.8)
var controls_locked := false:
	set(value):
		controls_locked = value
		if value:
			velocity.x = 0.0
			velocity.z = 0.0
			_jump_buffer = 0.0

var _door_direction := Vector3.ZERO
var _door_remaining := 0.0

var _visual_root: Node3D
var _body_pivot: Node3D
var _shadow_mesh: MeshInstance3D
var _shadow_mat: StandardMaterial3D
var _shadow_ray: RayCast3D
var _ledge_ray: RayCast3D
var _left_leg: Node3D
var _right_leg: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _satchel: Node3D

var _rig: Skeleton3D
var _rig_modifier: PostmanRigModifierScript
var _l_foot_bone: int = -1
var _r_foot_bone: int = -1
var _anim_player: AnimationPlayer
var _anim_idle: String = ""
var _anim_walk: String = ""
var _anim_run: String = ""
var _anim_jump: String = ""
var _anim_look: String = ""
var _anim_sit: String = ""
var _anim_wave: String = ""
var _anim_greet: String = ""
var _anim_cheer: String = ""
var _clip_speeds: Dictionary[String, float] = {}
var _using_glb_model: bool = false
var _jump_arc_u: float = 0.0

var _loco_state: int = LocoState.IDLE
var _walk_phase: float = 0.0
var _prev_run_phase: float = 0.0
var _prev_step_phase: float = -1.0
var _prev_step_clip: String = ""
var _step_cooldown: float = 0.0
var _gravity: float = 18.0
var _toon_shader: Shader

var _coyote_timer: float = 0.0
var _jump_buffer: float = 0.0
var _air_blend: float = 0.0
var _leap_style: float = 0.0
var _land_recoil: float = 0.0
var _skid_timer: float = 0.0
var _skid_blend: float = 0.0
var _skid_cooldown: float = 0.0
var _teeter_blend: float = 0.0
var _teeter_phase: float = 0.0
var _squash_scale: Vector3 = Vector3.ONE
var _lead_left_leg: bool = true

var _smooth_yaw_rate: float = 0.0
var _smooth_bank: float = 0.0
var _smooth_pitch: float = 0.0
var _smooth_head_yaw: float = 0.0
var _smooth_head_pitch: float = 0.0
var _idle_weight: float = 1.0
var _walk_weight: float = 0.0
var _run_weight: float = 0.0
var _prev_horiz_speed: float = 0.0
var _prev_horiz_vel: Vector2 = Vector2.ZERO
var _reading_blend: float = 0.0
var _is_reading: bool = false
var _nod_timer: float = 0.0
var _look_target_world: Vector3 = Vector3.ZERO
var _look_target_active: bool = false

# Active emotes & automatic idle quirks
var _emote_id: int = PostmanRigModifierScript.Emote.NONE
var _emote_elapsed: float = 0.0
var _emote_duration: float = 0.0
var _emote_blend: float = 0.0
var _twirl_spin: float = 0.0

var _idle_quiet_time: float = 0.0
var _quirk_id: int = PostmanRigModifierScript.IdleQuirk.NONE
var _quirk_elapsed: float = 0.0
var _quirk_duration: float = 0.0
var _quirk_blend: float = 0.0
var _quirk_index: int = 0

var _dust_nodes: Array[MeshInstance3D] = []
var _dust_mats: Array[StandardMaterial3D] = []
var _dust_vels: Array[Vector3] = []
var _dust_ages: PackedFloat32Array = PackedFloat32Array()
var _dust_lifetimes: PackedFloat32Array = PackedFloat32Array()
var _dust_cursor: int = 0

# The rig keeps animating while the controller carries this body. Clear the
# last ground frame explicitly, including sprint dust and the terrain shadow.
func begin_airship_ride() -> void:
	controls_locked = true
	set_physics_process(false)
	velocity = Vector3.ZERO
	_cancel_emote(true)
	_cancel_quirk()
	_quirk_blend = 0.0
	_is_reading = false
	_reading_blend = 0.0
	_nod_timer = 0.0
	_look_target_active = false
	_loco_state = LocoState.IDLE
	_idle_weight = 1.0
	_walk_weight = 0.0
	_run_weight = 0.0
	_air_blend = 0.0
	_land_recoil = 0.0
	_skid_timer = 0.0
	_skid_blend = 0.0
	_skid_cooldown = 0.0
	_teeter_blend = 0.0
	_smooth_bank = 0.0
	_smooth_pitch = 0.0
	_smooth_yaw_rate = 0.0
	_smooth_head_yaw = 0.0
	_smooth_head_pitch = 0.0
	_prev_horiz_speed = 0.0
	_prev_horiz_vel = Vector2.ZERO
	_squash_scale = Vector3.ONE
	_visual_root.transform = Transform3D.IDENTITY
	_body_pivot.transform = Transform3D.IDENTITY
	_shadow_mesh.hide()
	for i in _dust_nodes.size():
		_dust_nodes[i].hide()
		_dust_lifetimes[i] = 0.0
	if _anim_player and not _anim_idle.is_empty():
		_anim_player.stop()
		_anim_player.speed_scale = 1.0
		_anim_player.play(_anim_idle, 0.0)
		_anim_player.advance(0.0)
		_update_rig_modifier(0.0, true, 0.0)
		# Account for the small clearance built into the idle boot soles.
		_body_pivot.position.y = -0.01

func end_airship_ride(drop: Vector3, facing: Vector3) -> void:
	global_transform = Transform3D(Basis.IDENTITY, drop)
	_visual_root.rotation.y = atan2(facing.x, facing.z)
	_body_pivot.position.y = 0.0
	spawn_position = drop + Vector3.UP * 0.45
	velocity = Vector3.ZERO
	controls_locked = false
	set_physics_process(true)
	apply_floor_snap()
	_update_contact_shadow()
	reset_physics_interpolation()

func prepare_doorway(direction: Vector3) -> void:
	controls_locked = true
	_door_direction = direction
	_visual_root.rotation.y = atan2(direction.x, direction.z)
	if _anim_player:
		_anim_player.advance(0.0)
	reset_physics_interpolation()

func step_out(distance: float) -> void:
	_door_remaining = distance

func finished_step() -> bool:
	return _door_remaining <= 0.0 and Vector2(velocity.x, velocity.z).is_zero_approx()

func set_look_target(world_pos: Vector3, active: bool) -> void:
	_look_target_world = world_pos
	_look_target_active = active

func set_reading(reading: bool) -> void:
	if _is_reading and not reading:
		_nod_timer = 0.46
	if reading:
		_cancel_emote(true)
		_cancel_quirk()
	_is_reading = reading

func trigger_emote(emote_id: int) -> void:
	if controls_locked or _door_remaining > 0.0 or not is_on_floor():
		return
	_cancel_quirk()
	if emote_id == PostmanRigModifierScript.Emote.SIT:
		if _emote_id == PostmanRigModifierScript.Emote.SIT:
			_cancel_emote()
			return
		_emote_id = PostmanRigModifierScript.Emote.SIT
		_emote_elapsed = 0.0
		_emote_duration = 0.0
		return
	_emote_id = emote_id
	_emote_elapsed = 0.0
	_twirl_spin = 0.0
	match emote_id:
		PostmanRigModifierScript.Emote.WAVE:
			_emote_duration = 2.2
		PostmanRigModifierScript.Emote.CAP_TIP:
			_emote_duration = 2.2
		PostmanRigModifierScript.Emote.TWIRL:
			_emote_duration = 2.2
			_squash_scale = Vector3(0.95, 1.06, 0.95)
			for i in 5:
				var ang := TAU * float(i) / 5.0
				var vel := Vector3(cos(ang) * 0.72, 0.38, sin(ang) * 0.72)
				_spawn_dust(global_position + Vector3(cos(ang) * 0.20, 0.12, sin(ang) * 0.20), vel, 0.58, 0.42, Color(1.0, 0.94, 0.68, 0.46))
		_:
			_emote_duration = 1.8

func _cancel_emote(instant: bool = false) -> void:
	_emote_id = PostmanRigModifierScript.Emote.NONE
	_emote_elapsed = 0.0
	_emote_duration = 0.0
	_twirl_spin = 0.0
	if instant:
		_emote_blend = 0.0

func _cancel_quirk() -> void:
	_quirk_id = PostmanRigModifierScript.IdleQuirk.NONE
	_quirk_elapsed = 0.0
	_quirk_duration = 0.0
	_idle_quiet_time = 0.0

func _unhandled_input(event: InputEvent) -> void:
	if controls_locked or _door_remaining > 0.0:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.get_modifiers_mask() == 0:
		match event.physical_keycode:
			KEY_1:
				trigger_emote(PostmanRigModifierScript.Emote.WAVE)
				get_viewport().set_input_as_handled()
			KEY_2:
				trigger_emote(PostmanRigModifierScript.Emote.CAP_TIP)
				get_viewport().set_input_as_handled()
			KEY_3:
				trigger_emote(PostmanRigModifierScript.Emote.TWIRL)
				get_viewport().set_input_as_handled()
			KEY_4:
				trigger_emote(PostmanRigModifierScript.Emote.SIT)
				get_viewport().set_input_as_handled()

func has_baked_jump() -> bool:
	return not _anim_jump.is_empty()

func _ready() -> void:
	_toon_shader = load("res://shaders/ghibli_toon.gdshader")
	_build_collision()
	_build_shadow_ray()
	_build_postman_visual()
	_build_dust_pool()
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.35
	floor_stop_on_slope = true
	floor_block_on_wall = true
	wall_min_slide_angle = deg_to_rad(12.0)
	max_slides = 6
	safe_margin = 0.001

func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.34
	col.shape = capsule
	col.position = Vector3(0.0, 0.67, 0.0)
	add_child(col)

func _build_shadow_ray() -> void:
	_shadow_ray = RayCast3D.new()
	_shadow_ray.position = Vector3(0.0, 0.25, 0.0)
	_shadow_ray.target_position = Vector3(0.0, -5.25, 0.0)
	_shadow_ray.collision_mask = 3
	_shadow_ray.exclude_parent = true
	_shadow_ray.enabled = true
	add_child(_shadow_ray)

func _make_toon(color: Color, shadow_tint: Color = Color(0.45, 0.68, 0.85)) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _toon_shader
	mat.set_shader_parameter("albedo_color", color)
	mat.set_shader_parameter("shadow_tint", shadow_tint)
	mat.set_shader_parameter("shadow_strength", 0.42)
	mat.set_shader_parameter("rim_amount", 0.32)
	return mat

func _build_postman_visual() -> void:
	_visual_root = Node3D.new()
	add_child(_visual_root)

	_ledge_ray = RayCast3D.new()
	_ledge_ray.position = Vector3(0.0, 0.35, 0.52)
	_ledge_ray.target_position = Vector3(0.0, -1.65, 0.0)
	_ledge_ray.collision_mask = 3
	_ledge_ray.add_exception(self)
	_ledge_ray.enabled = true
	_visual_root.add_child(_ledge_ray)

	_body_pivot = Node3D.new()
	_visual_root.add_child(_body_pivot)

	# Grounded characters already cast real 4K DirectionalLight3D shadows; keep the soft radial
	# blob shadow ONLY as a gentle landing marker while airborne so there is never a double shadow.
	_shadow_mesh = MeshInstance3D.new()
	var shadow_quad := QuadMesh.new()
	shadow_quad.size = Vector2(0.76, 0.76)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for sy in 32:
		for sx in 32:
			var dx := (float(sx) + 0.5) / 16.0 - 1.0
			var dy := (float(sy) + 0.5) / 16.0 - 1.0
			var r := sqrt(dx * dx + dy * dy)
			var a := (1.0 - smoothstep(0.22, 0.96, r))
			img.set_pixel(sx, sy, Color(1.0, 1.0, 1.0, a))
	_shadow_mesh.mesh = shadow_quad
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.albedo_texture = ImageTexture.create_from_image(img)
	_shadow_mat.albedo_color = Color(0.16, 0.34, 0.42, 0.0)
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_shadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shadow_mesh.material_override = _shadow_mat
	_shadow_mesh.position = Vector3(0.0, 0.03, 0.0)
	_shadow_mesh.visible = false
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(_shadow_mesh)

	var model_node := ModelStyleHelper.instantiate_styled_glb("res://assets/models/characters/postman.glb", 1.38)
	if model_node:
		_using_glb_model = true
		model_node.rotation_degrees.y = -90.0
		_apply_character_face_lighting(model_node)
		_body_pivot.add_child(model_node)
		_setup_glb_animations(model_node)
		return

	var navy_mat := _make_toon(Color(0.14, 0.22, 0.38))
	var red_mat := _make_toon(Color(0.88, 0.24, 0.20))
	var skin_mat := _make_toon(Color(0.99, 0.86, 0.76))
	var hair_mat := _make_toon(Color(0.18, 0.14, 0.14))
	var bag_mat := _make_toon(Color(0.84, 0.68, 0.46))
	var boot_mat := _make_toon(Color(0.42, 0.24, 0.16))
	var cream_mat := _make_toon(Color(0.98, 0.96, 0.89))

	# Legs
	_left_leg = _make_limb(Vector3(-0.12, 0.44, 0.0), 0.08, 0.42, skin_mat, boot_mat)
	_right_leg = _make_limb(Vector3(0.12, 0.44, 0.0), 0.08, 0.42, skin_mat, boot_mat)
	_body_pivot.add_child(_left_leg)
	_body_pivot.add_child(_right_leg)

	# Navy postman coat (slightly flared cone-like cylinder)
	var coat := MeshInstance3D.new()
	var coat_mesh := CylinderMesh.new()
	coat_mesh.top_radius = 0.18
	coat_mesh.bottom_radius = 0.30
	coat_mesh.height = 0.56
	coat.mesh = coat_mesh
	coat.material_override = navy_mat
	coat.position = Vector3(0.0, 0.66, 0.0)
	_body_pivot.add_child(coat)

	# White/cream collar accent
	var collar := MeshInstance3D.new()
	var collar_mesh := TorusMesh.new()
	collar_mesh.inner_radius = 0.12
	collar_mesh.outer_radius = 0.20
	collar.mesh = collar_mesh
	collar.material_override = cream_mat
	collar.position = Vector3(0.0, 0.92, 0.0)
	collar.scale = Vector3(1.0, 0.45, 1.0)
	_body_pivot.add_child(collar)

	# Arms
	_left_arm = _make_arm(Vector3(-0.24, 0.86, 0.0), navy_mat, skin_mat)
	_right_arm = _make_arm(Vector3(0.24, 0.86, 0.0), navy_mat, skin_mat)
	_body_pivot.add_child(_left_arm)
	_body_pivot.add_child(_right_arm)

	# Mail satchel on the side
	_satchel = Node3D.new()
	_satchel.position = Vector3(0.22, 0.56, 0.04)
	_body_pivot.add_child(_satchel)
	var bag := MeshInstance3D.new()
	var bag_mesh := BoxMesh.new()
	bag_mesh.size = Vector3(0.14, 0.24, 0.28)
	bag.mesh = bag_mesh
	bag.material_override = bag_mat
	_satchel.add_child(bag)

	var letter := MeshInstance3D.new()
	var letter_mesh := BoxMesh.new()
	letter_mesh.size = Vector3(0.05, 0.12, 0.18)
	letter.mesh = letter_mesh
	letter.material_override = cream_mat
	letter.position = Vector3(0.01, 0.12, 0.0)
	letter.rotation_degrees = Vector3(0.0, 0.0, -12.0)
	_satchel.add_child(letter)

	# Head
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.22
	head_mesh.height = 0.42
	head.mesh = head_mesh
	head.material_override = skin_mat
	head.position = Vector3(0.0, 1.13, 0.0)
	_body_pivot.add_child(head)

	# Hair bob at back
	var hair := MeshInstance3D.new()
	var hair_mesh := SphereMesh.new()
	hair_mesh.radius = 0.225
	hair_mesh.height = 0.36
	hair.mesh = hair_mesh
	hair.material_override = hair_mat
	hair.position = Vector3(0.0, 1.14, -0.05)
	_body_pivot.add_child(hair)

	# Iconic red postman cap + visor brim
	var cap := MeshInstance3D.new()
	var cap_mesh := SphereMesh.new()
	cap_mesh.radius = 0.245
	cap_mesh.height = 0.22
	cap.mesh = cap_mesh
	cap.material_override = red_mat
	cap.position = Vector3(0.0, 1.29, -0.01)
	cap.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
	_body_pivot.add_child(cap)

	var brim := MeshInstance3D.new()
	var brim_mesh := CylinderMesh.new()
	brim_mesh.top_radius = 0.18
	brim_mesh.bottom_radius = 0.19
	brim_mesh.height = 0.035
	brim.mesh = brim_mesh
	brim.material_override = red_mat
	brim.position = Vector3(0.0, 1.25, 0.13)
	brim.rotation_degrees = Vector3(12.0, 0.0, 0.0)
	_body_pivot.add_child(brim)

func _build_dust_pool() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.075
	sphere.height = 0.15
	sphere.radial_segments = 8
	sphere.rings = 4
	_dust_ages.resize(DUST_POOL_SIZE)
	_dust_lifetimes.resize(DUST_POOL_SIZE)
	for i in DUST_POOL_SIZE:
		var puff := MeshInstance3D.new()
		puff.mesh = sphere
		puff.top_level = true
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.visible = false
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.96, 0.94, 0.85, 0.0)
		puff.material_override = mat
		add_child(puff)
		_dust_nodes.append(puff)
		_dust_mats.append(mat)
		_dust_vels.append(Vector3.ZERO)
		_dust_ages[i] = 1.0
		_dust_lifetimes[i] = 0.0

func _spawn_dust(world_pos: Vector3, vel: Vector3, start_scale: float = 0.75, lifetime: float = 0.36, tint: Color = Color(0.96, 0.94, 0.85, 0.38)) -> void:
	if _dust_nodes.is_empty():
		return
	var idx := _dust_cursor
	_dust_cursor = (_dust_cursor + 1) % DUST_POOL_SIZE
	var puff := _dust_nodes[idx]
	puff.global_position = world_pos
	puff.scale = Vector3.ONE * start_scale
	puff.visible = true
	_dust_mats[idx].albedo_color = tint
	_dust_vels[idx] = vel
	_dust_ages[idx] = 0.0
	_dust_lifetimes[idx] = lifetime

func _update_dust(delta: float) -> void:
	for i in _dust_nodes.size():
		var life := _dust_lifetimes[i]
		if life <= 0.0:
			continue
		var age := _dust_ages[i] + delta
		_dust_ages[i] = age
		if age >= life:
			_dust_lifetimes[i] = 0.0
			_dust_nodes[i].visible = false
			continue
		var t := age / life
		_dust_nodes[i].global_position += _dust_vels[i] * delta
		_dust_vels[i] *= maxf(0.0, 1.0 - delta * 4.5)
		var grow := lerpf(0.7, 1.55, t)
		_dust_nodes[i].scale = Vector3.ONE * grow
		_dust_mats[i].albedo_color.a = 0.38 * (1.0 - t) * (1.0 - t)

func _setup_glb_animations(root: Node) -> void:
	_anim_player = ModelStyleHelper.find_animation_player(root)
	if not _anim_player:
		return
	# Work on private clips so instantiating another postman never edits the GLB.
	var primary_lib: AnimationLibrary = null
	for lib_name in _anim_player.get_animation_library_list():
		var source := _anim_player.get_animation_library(lib_name)
		var local := source.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as AnimationLibrary
		_anim_player.remove_animation_library(lib_name)
		_anim_player.add_animation_library(lib_name, local)
		if primary_lib == null:
			primary_lib = local

	var raw_jump := ""
	var raw_cheer := ""
	var raw_agree := ""
	var anims := _anim_player.get_animation_list()
	for anim_name in anims:
		var anim := _anim_player.get_animation(anim_name)
		var name_str := String(anim_name)
		var low := name_str.to_lower()
		var loops := false
		if low == "idle" or (low.contains("idle") and _anim_idle.is_empty()):
			_anim_idle = name_str
			loops = true
		elif (low.contains("stand") or low.contains("relax")) and _anim_idle.is_empty():
			_anim_idle = name_str
			loops = true
		elif low == "walk" or (low.contains("walk") and _anim_walk.is_empty()):
			_anim_walk = name_str
			loops = true
		elif low == "run" or (low.contains("run") and _anim_run.is_empty()):
			_anim_run = name_str
			loops = true
		elif low == "jump":
			raw_jump = name_str
		elif low.contains("look_around"):
			_anim_look = name_str
			loops = true
		elif low == "sit":
			_anim_sit = name_str
			loops = true
		elif low.contains("cheer"):
			raw_cheer = name_str
		elif low.contains("agree"):
			raw_agree = name_str
		if anim:
			anim.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE

	# Order fallback for minimal 3-clip models
	if _anim_idle.is_empty() and anims.size() >= 1:
		_anim_idle = String(anims[0])
	if _anim_walk.is_empty() and anims.size() >= 2:
		_anim_walk = String(anims[1])
	elif _anim_walk.is_empty() and anims.size() == 1:
		_anim_walk = String(anims[0])
	if _anim_run.is_empty() and anims.size() >= 3:
		_anim_run = String(anims[2])
	elif _anim_run.is_empty():
		_anim_run = _anim_walk

	var skeletons := root.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		_rig = skeletons[0] as Skeleton3D
		_l_foot_bone = _rig.find_bone("L_Foot")
		_r_foot_bone = _rig.find_bone("R_Foot")
		var model_scale := _rig.global_basis.get_scale().x
		var l_toe := _rig.find_bone("L_ToeBase")
		var bind_toe_y := 0.0
		if l_toe >= 0:
			bind_toe_y = (_visual_root.global_transform.affine_inverse() * (_rig.global_transform * _rig.get_bone_global_rest(l_toe).origin)).y
		var idle_toe_y := _measure_clip_min_toe_y(_anim_idle)
		# Ground the skinned boot soles cleanly at y = 0.0
		if bind_toe_y > 0.005 and idle_toe_y > 0.001:
			var sole_lift := clampf(bind_toe_y - idle_toe_y, -0.05, 0.06)
			if root is Node3D:
				(root as Node3D).position.y += sole_lift
				idle_toe_y += sole_lift

		if not _anim_idle.is_empty():
			_close_loop_seam(_anim_idle, 0.08)
		for clip in [_anim_walk, _anim_run]:
			if clip != "" and clip != _anim_idle and not _clip_speeds.has(clip):
				_make_in_place(clip, model_scale)
				_close_loop_seam(clip, 0.14)
				_align_ground_baseline(clip, idle_toe_y, model_scale)
		if not _anim_sit.is_empty():
			_close_loop_seam(_anim_sit, 0.12)
			_align_ground_baseline(_anim_sit, idle_toe_y, model_scale, 0.045)
		if not _anim_look.is_empty():
			_close_loop_seam(_anim_look, 0.08)

		# Extract single clean sub-clips so jump/wave/greet/cheer never loop awkwardly or bounce mid-air
		if primary_lib:
			if not raw_jump.is_empty():
				var jump_src := _anim_player.get_animation(raw_jump)
				if jump_src and jump_src.length >= 0.90:
					var arc := _extract_subclip(jump_src, 0.46, 0.88, Animation.LOOP_NONE)
					_strip_hip_translation_offset(arc)
					primary_lib.add_animation(&"jump_arc", arc)
					_anim_jump = "jump_arc"
			if not raw_cheer.is_empty():
				var cheer_src := _anim_player.get_animation(raw_cheer)
				if cheer_src and cheer_src.length >= 4.4:
					if cheer_src.length >= 12.05:
						primary_lib.add_animation(&"wave_clip", _extract_subclip(cheer_src, 10.45, 12.05, Animation.LOOP_PINGPONG))
					else:
						primary_lib.add_animation(&"wave_clip", _extract_subclip(cheer_src, 0.0, 1.10, Animation.LOOP_PINGPONG))
					primary_lib.add_animation(&"cheer_clip", _extract_subclip(cheer_src, 1.70, 4.10, Animation.LOOP_NONE))
					_anim_wave = "wave_clip"
					_anim_cheer = "cheer_clip"
			if not raw_agree.is_empty():
				var agree_src := _anim_player.get_animation(raw_agree)
				if agree_src and agree_src.length >= 3.7:
					primary_lib.add_animation(&"greet_clip", _extract_subclip(agree_src, 1.30, 3.65, Animation.LOOP_NONE))
					_anim_greet = "greet_clip"

		_rig_modifier = PostmanRigModifierScript.new()
		_rig_modifier.name = "PostmanRigModifier"
		_rig_modifier.visual_root = _body_pivot
		_rig.add_child(_rig_modifier)

	if not _anim_idle.is_empty():
		_anim_player.play(_anim_idle)
		_anim_player.advance(0.0)

func _extract_subclip(src: Animation, t_start: float, t_end: float, loop_mode: Animation.LoopMode) -> Animation:
	var out := Animation.new()
	var dur := maxf(0.05, t_end - t_start)
	out.length = dur
	out.loop_mode = loop_mode
	for track in src.get_track_count():
		var ttype := src.track_get_type(track)
		var dst := out.add_track(ttype)
		out.track_set_path(dst, src.track_get_path(track))
		out.track_set_interpolation_type(dst, src.track_get_interpolation_type(track))
		var count := src.track_get_key_count(track)
		if count == 0:
			continue
		if ttype == Animation.TYPE_ROTATION_3D:
			out.rotation_track_insert_key(dst, 0.0, src.rotation_track_interpolate(track, t_start))
			for k in count:
				var kt := src.track_get_key_time(track, k)
				if kt > t_start + 0.002 and kt < t_end - 0.002:
					out.rotation_track_insert_key(dst, kt - t_start, src.track_get_key_value(track, k))
			out.rotation_track_insert_key(dst, dur, src.rotation_track_interpolate(track, t_end))
		elif ttype == Animation.TYPE_POSITION_3D:
			out.position_track_insert_key(dst, 0.0, src.position_track_interpolate(track, t_start))
			for k in count:
				var kt := src.track_get_key_time(track, k)
				if kt > t_start + 0.002 and kt < t_end - 0.002:
					out.position_track_insert_key(dst, kt - t_start, src.track_get_key_value(track, k))
			out.position_track_insert_key(dst, dur, src.position_track_interpolate(track, t_end))
		elif ttype == Animation.TYPE_SCALE_3D:
			out.scale_track_insert_key(dst, 0.0, src.scale_track_interpolate(track, t_start))
			for k in count:
				var kt := src.track_get_key_time(track, k)
				if kt > t_start + 0.002 and kt < t_end - 0.002:
					out.scale_track_insert_key(dst, kt - t_start, src.track_get_key_value(track, k))
			out.scale_track_insert_key(dst, dur, src.scale_track_interpolate(track, t_end))
	return out

func _strip_hip_translation_offset(anim: Animation) -> void:
	# Keep the organic limb/torso jump motion while letting CharacterBody3D physics control vertical height.
	for track in anim.get_track_count():
		if anim.track_get_type(track) != Animation.TYPE_POSITION_3D:
			continue
		if not String(anim.track_get_path(track)).ends_with(":Hip"):
			continue
		var count := anim.track_get_key_count(track)
		if count < 2:
			continue
		var base: Vector3 = anim.track_get_key_value(track, 0)
		for k in count:
			var p: Vector3 = anim.track_get_key_value(track, k)
			# Retain gentle 25% crouch/lift nuance, remove 75% of the baked vertical leap so physics drives air height cleanly
			anim.track_set_key_value(track, k, base.lerp(p, 0.25))
		break

func _make_in_place(clip: String, model_scale: float) -> void:
	# The rigged GLB stores travel on Hip in the tilted parent bone's coordinates.
	# Remove only the forward drift, retaining the bounce and lateral weight shift.
	var anim := _anim_player.get_animation(clip)
	for track in anim.get_track_count():
		if anim.track_get_type(track) != Animation.TYPE_POSITION_3D:
			continue
		if not String(anim.track_get_path(track)).ends_with(":Hip"):
			continue
		var count := anim.track_get_key_count(track)
		if count < 2 or anim.length <= 0.0:
			continue
		# BoneRoot turns during the walk. Measure travel in a fixed frame to
		# avoid turning the removed forward motion into a sideways wobble.
		var path := String(anim.track_get_path(track)).trim_suffix(":Hip")
		var parent := anim.find_track(NodePath(path + ":BoneRoot"), Animation.TYPE_ROTATION_3D)
		var first: Vector3 = anim.track_get_key_value(track, 0)
		var last: Vector3 = anim.track_get_key_value(track, count - 1)
		if parent >= 0:
			first = anim.rotation_track_interpolate(parent, 0.0) * first
			last = anim.rotation_track_interpolate(parent, anim.length) * last
		var travel := last - first
		if travel.length() * model_scale < 0.1:
			continue
		_clip_speeds[clip] = travel.length() * model_scale / anim.length
		var start_offset := first.project(travel)
		for key in count:
			var time := anim.track_get_key_time(track, key)
			var offset := start_offset + travel * (time / anim.length)
			if parent >= 0:
				offset = anim.rotation_track_interpolate(parent, time).inverse() * offset
			var pose: Vector3 = anim.track_get_key_value(track, key)
			anim.track_set_key_value(track, key, pose - offset)
		break

func _apply_character_face_lighting(root: Node) -> void:
	# Prevent the red cap visor from casting dark self-shadow across the face and
	# replace red-crushing cyan bounce with a soft Ghibli warm fill readable from every angle.
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		if mi.mesh:
			for surf_idx in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(surf_idx) as ShaderMaterial
				if mat:
					mat.set_shader_parameter("shadow_tint", Color(0.76, 0.74, 0.84, 1.0))
					mat.set_shader_parameter("shadow_strength", 0.40)
					mat.set_shader_parameter("shade_threshold", 0.02)
					mat.set_shader_parameter("shade_softness", 0.22)
					mat.set_shader_parameter("rim_amount", 0.30)
					mat.set_shader_parameter("self_shadow_soften", 0.84)
					mat.set_shader_parameter("face_fill", 0.76)
	for child in root.get_children():
		_apply_character_face_lighting(child)

func _close_loop_seam(clip: String, blend_fraction: float) -> void:
	# The retargeted run cycle does not close cleanly at t=0 / t=length (up to ~19.5 deg pop).
	# Symmetrically blend start and end keys toward their midpoint with C1 smoothstep so loop
	# error becomes 0.0 deg without introducing a visible kink.
	var anim := _anim_player.get_animation(clip)
	if not anim or anim.length <= 0.0:
		return
	var window := anim.length * clampf(blend_fraction, 0.05, 0.30)
	for track in anim.get_track_count():
		var count := anim.track_get_key_count(track)
		if count < 3:
			continue
		var ttype := anim.track_get_type(track)
		if ttype == Animation.TYPE_ROTATION_3D:
			var q0: Quaternion = (anim.track_get_key_value(track, 0) as Quaternion).normalized()
			var q1: Quaternion = (anim.track_get_key_value(track, count - 1) as Quaternion).normalized()
			if q0.dot(q1) < 0.0:
				q1 = -q1
			if q0.angle_to(q1) < 0.0005:
				continue
			var q_mid := q0.slerp(q1, 0.5).normalized()
			var d_start := (q_mid * q0.inverse()).normalized()
			var d_end := (q_mid * q1.inverse()).normalized()
			for key in count:
				var t := anim.track_get_key_time(track, key)
				var q: Quaternion = (anim.track_get_key_value(track, key) as Quaternion).normalized()
				if t < window:
					var w := smoothstep(window, 0.0, t)
					q = (Quaternion.IDENTITY.slerp(d_start, w) * q).normalized()
					anim.track_set_key_value(track, key, q)
				elif t > anim.length - window:
					var w := smoothstep(anim.length - window, anim.length, t)
					q = (Quaternion.IDENTITY.slerp(d_end, w) * q).normalized()
					anim.track_set_key_value(track, key, q)
		elif ttype == Animation.TYPE_POSITION_3D:
			var p0: Vector3 = anim.track_get_key_value(track, 0)
			var p1: Vector3 = anim.track_get_key_value(track, count - 1)
			if p0.distance_to(p1) < 0.0002:
				continue
			var p_mid := (p0 + p1) * 0.5
			var dp_start := p_mid - p0
			var dp_end := p_mid - p1
			for key in count:
				var t := anim.track_get_key_time(track, key)
				var p: Vector3 = anim.track_get_key_value(track, key)
				if t < window:
					var w := smoothstep(window, 0.0, t)
					anim.track_set_key_value(track, key, p + dp_start * w)
				elif t > anim.length - window:
					var w := smoothstep(anim.length - window, anim.length, t)
					anim.track_set_key_value(track, key, p + dp_end * w)

func _measure_clip_min_toe_y(clip: String) -> float:
	if not _rig or clip.is_empty():
		return 0.0
	var anim := _anim_player.get_animation(clip)
	if not anim or anim.length <= 0.0:
		return 0.0
	var l_toe := _rig.find_bone("L_ToeBase")
	var r_toe := _rig.find_bone("R_ToeBase")
	if l_toe < 0 or r_toe < 0:
		return 0.0
	_anim_player.play(clip)
	var min_y := 999.0
	var samples := 20
	for i in range(samples + 1):
		_anim_player.seek(anim.length * float(i) / float(samples), true)
		var ly := (_visual_root.global_transform.affine_inverse() * (_rig.global_transform * _rig.get_bone_global_pose(l_toe).origin)).y
		var ry := (_visual_root.global_transform.affine_inverse() * (_rig.global_transform * _rig.get_bone_global_pose(r_toe).origin)).y
		min_y = minf(min_y, minf(ly, ry))
	return min_y

func _align_ground_baseline(clip: String, reference_toe_y: float, model_scale: float, max_lift: float = 0.025) -> void:
	if not _rig or model_scale <= 0.001:
		return
	var clip_toe_y := _measure_clip_min_toe_y(clip)
	var dip := reference_toe_y - clip_toe_y
	if dip < 0.004:
		return
	var lift_world := minf(dip, max_lift)
	var anim := _anim_player.get_animation(clip)
	for track in anim.get_track_count():
		if anim.track_get_type(track) != Animation.TYPE_POSITION_3D:
			continue
		if not String(anim.track_get_path(track)).ends_with(":Hip"):
			continue
		var path := String(anim.track_get_path(track)).trim_suffix(":Hip")
		var parent := anim.find_track(NodePath(path + ":BoneRoot"), Animation.TYPE_ROTATION_3D)
		var up_skel := Vector3.UP * (lift_world / model_scale)
		for key in anim.track_get_key_count(track):
			var t := anim.track_get_key_time(track, key)
			var delta_hip := up_skel
			if parent >= 0:
				delta_hip = anim.rotation_track_interpolate(parent, t).inverse() * up_skel
			var pose: Vector3 = anim.track_get_key_value(track, key)
			anim.track_set_key_value(track, key, pose + delta_hip)
		break

func _make_limb(pos: Vector3, radius: float, length: float, leg_mat: Material, boot_mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	var leg := MeshInstance3D.new()
	var leg_mesh := CapsuleMesh.new()
	leg_mesh.radius = radius
	leg_mesh.height = length
	leg.mesh = leg_mesh
	leg.material_override = leg_mat
	leg.position = Vector3(0.0, -length * 0.42, 0.0)
	pivot.add_child(leg)

	var boot := MeshInstance3D.new()
	var boot_mesh := BoxMesh.new()
	boot_mesh.size = Vector3(radius * 2.1, 0.14, radius * 2.8)
	boot.mesh = boot_mesh
	boot.material_override = boot_mat
	boot.position = Vector3(0.0, -length * 0.85, 0.04)
	pivot.add_child(boot)
	return pivot

func _make_arm(pos: Vector3, sleeve_mat: Material, hand_mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	var sleeve := MeshInstance3D.new()
	var s_mesh := CapsuleMesh.new()
	s_mesh.radius = 0.068
	s_mesh.height = 0.34
	sleeve.mesh = s_mesh
	sleeve.material_override = sleeve_mat
	sleeve.position = Vector3(0.0, -0.15, 0.0)
	pivot.add_child(sleeve)

	var hand := MeshInstance3D.new()
	var h_mesh := SphereMesh.new()
	h_mesh.radius = 0.065
	h_mesh.height = 0.13
	hand.mesh = h_mesh
	hand.material_override = hand_mat
	hand.position = Vector3(0.0, -0.33, 0.0)
	pivot.add_child(hand)
	return pivot

func _physics_process(delta: float) -> void:
	var was_on_floor := is_on_floor()
	var prev_vy := velocity.y

	if was_on_floor:
		_coyote_timer = COYOTE_TIME
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		var g_mult := 1.0
		if velocity.y < 0.0:
			g_mult = FALL_GRAVITY_MULT
		elif not controls_locked and not Input.is_action_pressed("jump"):
			g_mult = RELEASE_GRAVITY_MULT
		velocity.y -= _gravity * g_mult * delta

	var input_vec := Vector2.ZERO
	if not controls_locked:
		input_vec = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if Input.is_action_just_pressed("jump"):
			_jump_buffer = JUMP_BUFFER_TIME
		else:
			_jump_buffer = maxf(0.0, _jump_buffer - delta)
	else:
		_jump_buffer = 0.0

	var move_dir := Vector3.ZERO
	if input_vec.length() > 0.05:
		if camera_ref:
			var cam_fwd := -camera_ref.global_basis.z
			cam_fwd.y = 0.0
			cam_fwd = cam_fwd.normalized()
			var cam_right := camera_ref.global_basis.x
			cam_right.y = 0.0
			cam_right = cam_right.normalized()
			move_dir = (cam_right * input_vec.x - cam_fwd * input_vec.y).normalized()
		else:
			move_dir = Vector3(input_vec.x, 0.0, input_vec.y).normalized()

	if _door_remaining > 0.0:
		move_dir = _door_direction
	var wants_move := move_dir.length() > 0.05
	if wants_move or _jump_buffer > 0.0 or not was_on_floor:
		if _emote_id != PostmanRigModifierScript.Emote.NONE:
			_cancel_emote()
		if _quirk_id != PostmanRigModifierScript.IdleQuirk.NONE or _idle_quiet_time > 0.0:
			_cancel_quirk()

	var is_sprinting := not controls_locked and Input.is_action_pressed("sprint")
	var target_speed := sprint_speed if is_sprinting else walk_speed

	var horizontal := Vector2(velocity.x, velocity.z)
	var desired := Vector2(move_dir.x, move_dir.z) * target_speed

	# Detect sprint skid (abrupt stop from full sprint) or sharp 180-deg pivot reversal
	_skid_cooldown = maxf(0.0, _skid_cooldown - delta)
	if was_on_floor and _skid_cooldown <= 0.0 and _prev_horiz_speed > 2.25:
		var reversing := wants_move and _prev_horiz_vel.length() > 2.1 and _prev_horiz_vel.normalized().dot(Vector2(move_dir.x, move_dir.z)) < -0.45
		var abrupt_stop := not wants_move and _door_remaining <= 0.0
		if reversing or abrupt_stop:
			_skid_timer = 0.28
			_skid_cooldown = 0.45
			for i in 3:
				var spread := (float(i) - 1.0) * 0.14
				var side := _visual_root.global_basis.x * spread
				var fwd := _visual_root.global_basis.z * 0.18
				_spawn_dust(global_position + side + fwd + Vector3.UP * 0.05, Vector3(side.x * 1.4, 0.35, side.z * 1.4) + fwd * 1.2, 0.72, 0.36)

	var rate: float
	if was_on_floor:
		var acceleration := 15.0 if is_sprinting or horizontal.length() > walk_speed else 8.0
		rate = acceleration if not desired.is_zero_approx() else 18.0
	else:
		var air_accel := 10.5 if is_sprinting else 6.5
		rate = air_accel if not desired.is_zero_approx() else 4.5
	horizontal = horizontal.move_toward(desired, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.y

	var prev_yaw := _visual_root.rotation.y
	if wants_move:
		var target_yaw := atan2(move_dir.x, move_dir.z)
		var eff_turn := turn_speed * (1.15 if is_sprinting else 1.0) * (1.0 if was_on_floor else 0.58)
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, clampf(delta * eff_turn, 0.0, 1.0))
	var yaw_rate := angle_difference(prev_yaw, _visual_root.rotation.y) / maxf(delta, 0.0001)
	_smooth_yaw_rate = lerpf(_smooth_yaw_rate, clampf(yaw_rate, -7.5, 7.5), clampf(delta * 10.0, 0.0, 1.0))

	if not controls_locked and _jump_buffer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		_jump_buffer = 0.0
		_coyote_timer = 0.0
		_leap_style = clampf((horizontal.length() - walk_speed * 0.8) / maxf(0.1, sprint_speed - walk_speed * 0.8), 0.0, 1.0)
		_trigger_jump_feedback()

	move_and_slide()
	if _door_remaining > 0.0:
		_door_remaining = maxf(0.0, _door_remaining - get_position_delta().dot(_door_direction))

	if not was_on_floor and is_on_floor() and prev_vy < -1.8:
		_trigger_land_feedback(prev_vy)

	# Safety respawn if player falls off the floating island cliff into the clouds
	if global_position.y < -9.5:
		global_position = spawn_position
		reset_physics_interpolation()
		velocity = Vector3.ZERO
		_coyote_timer = 0.0
		_jump_buffer = 0.0
		_air_blend = 0.0
		_land_recoil = 0.0
		_skid_timer = 0.0
		_skid_blend = 0.0
		_teeter_blend = 0.0
		_squash_scale = Vector3.ONE
		_cancel_emote(true)
		_cancel_quirk()
		respawned.emit()

	# Update grass bend shader with player world position
	if grass_material:
		grass_material.set_shader_parameter("player_pos", global_position)

	_update_contact_shadow()
	_animate_postman(delta, is_sprinting)
	_update_dust(delta)

func _trigger_jump_feedback() -> void:
	# Pick whichever leg is currently further forward as the takeoff lead leg
	if _rig and _l_foot_bone >= 0 and _r_foot_bone >= 0:
		var inv := _visual_root.global_transform.affine_inverse()
		var lz := (inv * (_rig.global_transform * _rig.get_bone_global_pose(_l_foot_bone).origin)).z
		var rz := (inv * (_rig.global_transform * _rig.get_bone_global_pose(_r_foot_bone).origin)).z
		if absf(lz - rz) > 0.04:
			_lead_left_leg = lz >= rz
		else:
			_lead_left_leg = not _lead_left_leg
	else:
		_lead_left_leg = not _lead_left_leg
	_squash_scale = Vector3(0.95, 1.06, 0.95)
	_jump_arc_u = 0.0
	for i in 3:
		var ang := TAU * float(i) / 3.0 + _visual_root.rotation.y
		var dir := Vector3(cos(ang), 0.35, sin(ang))
		_spawn_dust(global_position + Vector3(cos(ang) * 0.14, 0.05, sin(ang) * 0.14), dir * 0.55, 0.7, 0.34)
	jumped.emit()

func _trigger_land_feedback(impact_vy: float) -> void:
	var impact := clampf(-impact_vy / 8.5, 0.25, 1.0)
	_squash_scale = Vector3(1.0 + 0.07 * impact, 1.0 - 0.08 * impact, 1.0 + 0.07 * impact)
	_land_recoil = maxf(_land_recoil, impact)
	var puffs := 3 + int(round(impact * 2.0))
	for i in puffs:
		var ang := TAU * float(i) / float(puffs) + _visual_root.rotation.y
		var dir := Vector3(cos(ang) * 0.9, 0.28, sin(ang) * 0.9)
		_spawn_dust(global_position + Vector3(cos(ang) * 0.16, 0.05, sin(ang) * 0.16), dir * (0.55 + impact * 0.45), 0.75 + impact * 0.2, 0.38)
	landed.emit(impact)

func _update_contact_shadow() -> void:
	if not _shadow_mesh or not _shadow_ray:
		return
	_shadow_ray.force_raycast_update()
	if not is_on_floor() and _shadow_ray.is_colliding():
		var hit_pos := _shadow_ray.get_collision_point()
		var hit_normal := _shadow_ray.get_collision_normal().normalized()
		var height := maxf(0.0, global_position.y - hit_pos.y)
		if height < 0.08:
			_shadow_mesh.visible = false
			return
		_shadow_mesh.visible = true
		_shadow_mesh.global_position = hit_pos + hit_normal * 0.025
		var ref_fwd := Vector3.FORWARD if absf(hit_normal.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
		var x_axis := hit_normal.cross(ref_fwd).normalized()
		var z_axis := x_axis.cross(hit_normal).normalized()
		var radius_scale := lerpf(1.0, 0.56, clampf(height / 2.2, 0.0, 1.0))
		# Right-handed basis with QuadMesh local +Z aligned to hit_normal (facing upward).
		_shadow_mesh.global_basis = Basis(x_axis * radius_scale, -z_axis * radius_scale, hit_normal)
		_shadow_mat.albedo_color.a = lerpf(0.22, 0.04, clampf(height / 2.5, 0.0, 1.0))
	else:
		_shadow_mesh.visible = false

func _play_loco_clip(target_anim: String, blend: float, phase_from: String = "") -> void:
	if target_anim.is_empty() or _anim_player.current_animation == target_anim:
		return
	var target_seek := -1.0
	if phase_from != "" and _anim_player.current_animation == phase_from:
		var from_anim := _anim_player.get_animation(phase_from)
		var to_anim := _anim_player.get_animation(target_anim)
		if from_anim and to_anim and from_anim.length > 0.0 and to_anim.length > 0.0:
			var frac := _anim_player.current_animation_position / from_anim.length
			var offset := RUN_PHASE_OFFSET if target_anim == _anim_run else -RUN_PHASE_OFFSET
			target_seek = fposmod(frac + offset, 1.0) * to_anim.length
	_anim_player.play(target_anim, blend)
	if target_seek >= 0.0:
		_anim_player.seek(target_seek, false)

func _animate_postman(delta: float, is_sprinting: bool) -> void:
	var actual := get_real_velocity()
	var horiz_speed := Vector2(actual.x, actual.z).length()
	var grounded := is_on_floor()

	# Smoothly settle squash-and-stretch and landing recoil
	_squash_scale = _squash_scale.lerp(Vector3.ONE, clampf(delta * 13.0, 0.0, 1.0))
	_body_pivot.scale = _squash_scale
	_land_recoil = move_toward(_land_recoil, 0.0, delta * 5.6)

	if _using_glb_model:
		if _anim_player:
			var prev_state := _loco_state
			var target_anim := _anim_idle
			var blend := 0.16
			var phase_from := ""

			if not grounded:
				_loco_state = LocoState.AIR
				if has_baked_jump():
					target_anim = _anim_jump
					blend = 0.09
					_anim_player.speed_scale = 0.0
					var target_u := 0.50
					if velocity.y > 0.25:
						target_u = clampf(1.0 - velocity.y / maxf(jump_velocity, 0.1), 0.0, 1.0) * 0.50
					else:
						target_u = 0.50 + clampf(-velocity.y / maxf(jump_velocity * 1.15, 0.1), 0.0, 1.0) * 0.44
					_jump_arc_u = lerpf(_jump_arc_u, target_u, clampf(delta * 16.0, 0.0, 1.0))
					_play_loco_clip(target_anim, blend)
					var jump_anim := _anim_player.get_animation(_anim_jump)
					if jump_anim and jump_anim.length > 0.0:
						_anim_player.seek(_jump_arc_u * jump_anim.length, false)
					_emit_sprint_footstep_dust(grounded, horiz_speed)
					_update_rig_modifier(delta, grounded, horiz_speed)
					_prev_horiz_speed = horiz_speed
					_prev_horiz_vel = Vector2(actual.x, actual.z)
					return
				else:
					target_anim = _anim_idle
					blend = 0.14
					_anim_player.speed_scale = 0.25
			else:
				if prev_state == LocoState.RUN:
					if horiz_speed < 0.06:
						_loco_state = LocoState.IDLE
					elif horiz_speed < 1.42:
						_loco_state = LocoState.WALK
					else:
						_loco_state = LocoState.RUN
				elif prev_state == LocoState.WALK:
					if horiz_speed < 0.06:
						_loco_state = LocoState.IDLE
					elif (is_sprinting and horiz_speed > 1.38) or horiz_speed > 1.72:
						_loco_state = LocoState.RUN
					else:
						_loco_state = LocoState.WALK
				else:
					if horiz_speed > 1.55:
						_loco_state = LocoState.RUN
					elif horiz_speed > 0.08:
						_loco_state = LocoState.WALK
					else:
						_loco_state = LocoState.IDLE

				match _loco_state:
					LocoState.RUN:
						target_anim = _anim_run
						blend = 0.22 if prev_state == LocoState.WALK else 0.14
						if prev_state == LocoState.WALK:
							phase_from = _anim_walk
					LocoState.WALK:
						target_anim = _anim_walk
						blend = 0.22 if prev_state == LocoState.RUN else 0.16
						if prev_state == LocoState.RUN:
							phase_from = _anim_run
					_:
						var action_clip := _active_idle_action_clip()
						if not action_clip.is_empty():
							target_anim = action_clip
							blend = 0.28 if action_clip == _anim_sit or action_clip == _anim_look else 0.20
						else:
							target_anim = _anim_idle
							blend = 0.26 if prev_state == LocoState.RUN else 0.22

				var native_speed: float = _clip_speeds.get(target_anim, 0.0)
				if target_anim == _anim_walk and native_speed > 0.0:
					_anim_player.speed_scale = clampf(horiz_speed / native_speed, 0.70, 1.48)
				elif target_anim == _anim_run and native_speed > 0.0:
					_anim_player.speed_scale = clampf(horiz_speed / native_speed, 0.78, 1.38)
				else:
					_anim_player.speed_scale = 1.0

			_play_loco_clip(target_anim, blend, phase_from)
			_emit_sprint_footstep_dust(grounded, horiz_speed)
			_emit_loco_footsteps(delta, grounded, horiz_speed)
		elif horiz_speed > 0.25 and grounded:
			_walk_phase += delta * 11.0
			_body_pivot.position.y = abs(sin(_walk_phase)) * 0.06
		else:
			_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.0, delta * 10.0)

		_update_rig_modifier(delta, grounded, horiz_speed)
		_prev_horiz_speed = horiz_speed
		_prev_horiz_vel = Vector2(actual.x, actual.z)
		return

	if horiz_speed > 0.25 and grounded:
		var freq := 8.5 + horiz_speed * 0.9
		_walk_phase += delta * freq
		var swing := clampf(horiz_speed / sprint_speed, 0.35, 1.0) * 0.72
		_left_leg.rotation.x = sin(_walk_phase) * swing
		_right_leg.rotation.x = -sin(_walk_phase) * swing
		_left_arm.rotation.x = -sin(_walk_phase) * swing * 0.85
		_right_arm.rotation.x = sin(_walk_phase) * swing * 0.85
		_body_pivot.position.y = abs(sin(_walk_phase)) * 0.075
		_body_pivot.rotation.z = sin(_walk_phase) * 0.045
		_satchel.rotation.z = sin(_walk_phase - 0.5) * 0.14
	else:
		_left_leg.rotation.x = lerpf(_left_leg.rotation.x, 0.0, delta * 10.0)
		_right_leg.rotation.x = lerpf(_right_leg.rotation.x, 0.0, delta * 10.0)
		_left_arm.rotation.x = lerpf(_left_arm.rotation.x, 0.0, delta * 10.0)
		_right_arm.rotation.x = lerpf(_right_arm.rotation.x, 0.0, delta * 10.0)
		_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.0, delta * 10.0)
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, delta * 10.0)
		_satchel.rotation.z = lerpf(_satchel.rotation.z, 0.0, delta * 10.0)
	_prev_horiz_speed = horiz_speed

func _emit_sprint_footstep_dust(grounded: bool, horiz_speed: float) -> void:
	if not grounded or _loco_state != LocoState.RUN or horiz_speed < 2.2 or not _anim_player:
		_prev_run_phase = -1.0
		return
	var anim := _anim_player.get_animation(_anim_run)
	if not anim or anim.length <= 0.0:
		return
	var phase := fposmod(_anim_player.current_animation_position / anim.length, 1.0)
	if _prev_run_phase >= 0.0:
		for i in RUN_STRIKE_PHASES.size():
			var strike: float = RUN_STRIKE_PHASES[i]
			var crossed := (_prev_run_phase < strike and phase >= strike) or (_prev_run_phase > phase and (strike > _prev_run_phase or strike <= phase))
			if crossed:
				var foot_pos := global_position + Vector3(0.0, 0.04, 0.0)
				if _rig:
					var bidx := _l_foot_bone if (i == 0 or i == 2) else _r_foot_bone
					if bidx >= 0:
						foot_pos = _rig.global_transform * _rig.get_bone_global_pose(bidx).origin
						foot_pos.y = global_position.y + 0.04
				var back := -_visual_root.global_basis.z
				_spawn_dust(foot_pos, back * 0.55 + Vector3.UP * 0.25, 0.55, 0.30)
				break
	_prev_run_phase = phase

func _emit_loco_footsteps(delta: float, grounded: bool, horiz_speed: float) -> void:
	_step_cooldown = maxf(0.0, _step_cooldown - delta)
	if not grounded or not _anim_player or horiz_speed < 0.28 or (_loco_state != LocoState.WALK and _loco_state != LocoState.RUN):
		_prev_step_phase = -1.0
		_prev_step_clip = ""
		return
	var running := _loco_state == LocoState.RUN
	var clip := _anim_run if running else _anim_walk
	if clip.is_empty():
		return
	var anim := _anim_player.get_animation(clip)
	if not anim or anim.length <= 0.0:
		return
	var phase := fposmod(_anim_player.current_animation_position / anim.length, 1.0)
	if _prev_step_clip == clip and _prev_step_phase >= 0.0 and _step_cooldown <= 0.0:
		var strikes: Array = RUN_STRIKE_PHASES if running else WALK_STRIKE_PHASES
		for strike: float in strikes:
			var crossed := (_prev_step_phase < strike and phase >= strike) or (_prev_step_phase > phase and (strike > _prev_step_phase or strike <= phase))
			if crossed:
				_step_cooldown = 0.18 if running else 0.24
				stepped.emit(running)
				break
	_prev_step_phase = phase
	_prev_step_clip = clip

func _active_idle_action_clip() -> String:
	match _emote_id:
		PostmanRigModifierScript.Emote.WAVE:
			return _anim_wave
		PostmanRigModifierScript.Emote.CAP_TIP:
			return _anim_greet
		PostmanRigModifierScript.Emote.TWIRL:
			return _anim_cheer
		PostmanRigModifierScript.Emote.SIT:
			return _anim_sit
	if _quirk_id == PostmanRigModifierScript.IdleQuirk.LOOK_AROUND and not _anim_look.is_empty():
		return _anim_look
	return ""

func _update_rig_modifier(delta: float, grounded: bool, horiz_speed: float) -> void:
	if not _rig_modifier:
		return
	var target_air := 0.0 if (grounded or has_baked_jump()) else 1.0
	var air_rate := 16.0 if target_air > _air_blend else 12.0
	_air_blend = lerpf(_air_blend, target_air, clampf(delta * air_rate, 0.0, 1.0))

	var w_rate := clampf(delta * 10.0, 0.0, 1.0)
	_idle_weight = lerpf(_idle_weight, 1.0 if _loco_state == LocoState.IDLE else 0.0, w_rate)
	_walk_weight = lerpf(_walk_weight, 1.0 if _loco_state == LocoState.WALK else 0.0, w_rate)
	_run_weight = lerpf(_run_weight, 1.0 if _loco_state == LocoState.RUN else 0.0, w_rate)

	# Skid / brake envelope
	_skid_timer = maxf(0.0, _skid_timer - delta)
	_skid_blend = lerpf(_skid_blend, 1.0 if _skid_timer > 0.0 else 0.0, clampf(delta * (18.0 if _skid_timer > 0.0 else 9.0), 0.0, 1.0))

	# Warm nod after closing a letter
	_nod_timer = maxf(0.0, _nod_timer - delta)
	var nod_amount := sin((_nod_timer / 0.46) * PI) if _nod_timer > 0.0 else 0.0

	# Cliff-edge balance teeter check
	var at_ledge := false
	if grounded and horiz_speed < 0.45 and _emote_id == PostmanRigModifierScript.Emote.NONE and not _is_reading and _door_remaining <= 0.0 and _ledge_ray:
		_ledge_ray.force_raycast_update()
		at_ledge = not _ledge_ray.is_colliding()
	_teeter_blend = lerpf(_teeter_blend, 1.0 if at_ledge else 0.0, clampf(delta * 7.5, 0.0, 1.0))
	if _teeter_blend > 0.01:
		_teeter_phase += delta
	else:
		_teeter_phase = 0.0

	# Active emotes (driven by real baked clips: 1 Wave, 2 Greet/Nod, 3 Cheer, 4 Sit)
	var emote_phase := 0.0
	if _emote_id != PostmanRigModifierScript.Emote.NONE:
		_emote_elapsed += delta
		_emote_blend = move_toward(_emote_blend, 1.0, delta * 4.2)
		if _emote_id == PostmanRigModifierScript.Emote.SIT:
			emote_phase = _emote_elapsed
		else:
			emote_phase = clampf(_emote_elapsed / maxf(_emote_duration, 0.01), 0.0, 1.0)
			if _emote_elapsed >= _emote_duration:
				_cancel_emote()
	else:
		_emote_blend = move_toward(_emote_blend, 0.0, delta * 4.2)

	# Calm natural quiet-idle variety (real baked look_around after 8s stillness)
	var quirk_phase := 0.0
	var can_quirk := grounded and _loco_state == LocoState.IDLE and horiz_speed < 0.05 \
		and _emote_id == PostmanRigModifierScript.Emote.NONE and not _is_reading \
		and not controls_locked and _door_remaining <= 0.0 and not at_ledge and not _anim_look.is_empty()
	if can_quirk:
		if _quirk_id == PostmanRigModifierScript.IdleQuirk.NONE:
			_idle_quiet_time += delta
			if _idle_quiet_time >= IDLE_QUIRK_INTERVAL:
				_idle_quiet_time = 0.0
				_quirk_id = PostmanRigModifierScript.IdleQuirk.LOOK_AROUND
				_quirk_elapsed = 0.0
				_quirk_duration = 4.6
		else:
			_quirk_elapsed += delta
			quirk_phase = clampf(_quirk_elapsed / maxf(_quirk_duration, 0.01), 0.0, 1.0)
			_quirk_blend = lerpf(_quirk_blend, 1.0, clampf(delta * 7.0, 0.0, 1.0))
			if _quirk_elapsed >= _quirk_duration:
				_quirk_id = PostmanRigModifierScript.IdleQuirk.NONE
				_quirk_elapsed = 0.0
	else:
		_quirk_blend = lerpf(_quirk_blend, 0.0, clampf(delta * 11.0, 0.0, 1.0))

	# Zero artificial sine bounce — real mocap clips own vertical hip motion.
	_body_pivot.position.y = lerpf(_body_pivot.position.y, -0.02 * _skid_blend, clampf(delta * 14.0, 0.0, 1.0))
	_body_pivot.rotation.y = 0.0

	var speed_ratio := clampf(horiz_speed / sprint_speed, 0.0, 1.0)
	var target_bank := clampf(-_smooth_yaw_rate * speed_ratio * 0.036, -0.11, 0.11) if grounded else 0.0
	_smooth_bank = lerpf(_smooth_bank, target_bank, clampf(delta * 9.0, 0.0, 1.0))

	var accel_scalar := clampf((horiz_speed - _prev_horiz_speed) / maxf(delta, 0.0001), -8.0, 8.0)
	var slope_pitch := 0.0
	if grounded:
		var facing := _visual_root.global_basis.z.normalized()
		slope_pitch = clampf(-get_floor_normal().dot(facing) * 0.18, -0.05, 0.06)
	var target_pitch := clampf(accel_scalar * 0.006 + slope_pitch, -0.06, 0.07) if grounded else 0.0
	_smooth_pitch = lerpf(_smooth_pitch, target_pitch, clampf(delta * 8.0, 0.0, 1.0))

	var target_head_yaw := clampf(_smooth_yaw_rate * 0.065, -0.22, 0.22)
	var target_head_pitch := 0.0
	if _look_target_active and not _is_reading and _door_remaining <= 0.0:
		var rel := _visual_root.global_transform.affine_inverse() * _look_target_world - Vector3(0.0, 1.08, 0.0)
		if rel.z > -0.20:
			var horiz_dist := maxf(0.35, Vector2(rel.x, rel.z).length())
			var glance_yaw := clampf(atan2(rel.x, maxf(0.25, rel.z)), -0.52, 0.52)
			var glance_pitch := clampf(-atan2(rel.y, horiz_dist), -0.22, 0.24)
			var weight := clampf((rel.z + 0.20) / 0.55, 0.0, 1.0)
			target_head_yaw = lerpf(target_head_yaw, glance_yaw, weight)
			target_head_pitch = lerpf(target_head_pitch, glance_pitch, weight)

	_smooth_head_yaw = lerpf(_smooth_head_yaw, target_head_yaw, clampf(delta * 7.5, 0.0, 1.0))
	_smooth_head_pitch = lerpf(_smooth_head_pitch, target_head_pitch, clampf(delta * 7.5, 0.0, 1.0))
	_reading_blend = lerpf(_reading_blend, 1.0 if _is_reading else 0.0, clampf(delta * 8.0, 0.0, 1.0))

	_rig_modifier.idle_weight = _idle_weight
	_rig_modifier.walk_weight = _walk_weight
	_rig_modifier.run_weight = _run_weight
	_rig_modifier.air_blend = _air_blend
	_rig_modifier.air_vertical = clampf(velocity.y / maxf(jump_velocity, 0.1), -1.0, 1.0)
	_rig_modifier.leap_style = _leap_style
	_rig_modifier.lead_left_leg = _lead_left_leg
	_rig_modifier.land_recoil = _land_recoil
	_rig_modifier.skid_blend = _skid_blend
	_rig_modifier.teeter_blend = _teeter_blend
	_rig_modifier.teeter_phase = _teeter_phase
	_rig_modifier.turn_bank = _smooth_bank
	_rig_modifier.forward_pitch = _smooth_pitch
	_rig_modifier.head_yaw = _smooth_head_yaw
	_rig_modifier.head_pitch = _smooth_head_pitch
	_rig_modifier.head_roll = clampf(-_smooth_bank * 0.30, -0.06, 0.06)
	_rig_modifier.reading_blend = _reading_blend
	_rig_modifier.nod_amount = nod_amount
	_rig_modifier.emote_id = _emote_id
	_rig_modifier.emote_blend = _emote_blend
	_rig_modifier.emote_phase = emote_phase
	_rig_modifier.baked_action_active = not _active_idle_action_clip().is_empty() or (not grounded and has_baked_jump())
	_rig_modifier.quirk_id = _quirk_id
	_rig_modifier.quirk_blend = _quirk_blend
	_rig_modifier.quirk_phase = quirk_phase

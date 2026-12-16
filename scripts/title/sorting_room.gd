extends Node3D

## "风铃原野 · 白帆邮局" — Panoramic real-time 3D title screen room for Cloud Mail.
## Pure 3D scene/art module: no UI, no input handling, no scene transitions.
## Direct child `RoomCamera` is the sole active Camera3D (`current = true`).

const RoomBuilder := preload("res://scripts/title/room_art/room_builder.gd")
const PaintedTextures := preload("res://scripts/title/room_art/painted_textures.gd")
const PostmanRigModifierScript := preload("res://scripts/postman_rig_modifier.gd")
const INTERIOR_SHADER_PATH := "res://shaders/title/room_art/warm_interior.gdshader"
const CLOUD_SHADER_PATH := "res://shaders/cloud_sea.gdshader"
const CLOUD_TEX_PATH := "res://assets/sky/summer_clouds.png"
const POSTMAN_GLB_PATH := "res://assets/models/characters/postman.glb"

# Elevated corner panoramic camera (natural 38.5 deg lens showing complete table legs + calm foreground rug).
const IDLE_CAM_POS := Vector3(-2.28, 2.04, 3.28)
const IDLE_CAM_TARGET := Vector3(0.38, 1.00, -0.96)
const IDLE_CAM_FOV := 38.5

# Smooth departure glide past the sorting table & postman toward the sunlit blue arched front door.
const DEPART_CAM_POS := Vector3(1.24, 1.44, 0.16)
const DEPART_CAM_TARGET := Vector3(2.32, 1.24, -2.55)
const DEPART_CAM_FOV := 34.0

var _camera: Camera3D
var _postman_pivot: Node3D
# Postman stands naturally right beside the sorting table's right edge, facing 3/4 toward the letters & camera.
var _turn_from := 0.0
var _turn_to := 0.0
var _postman_base_yaw: float = deg_to_rad(-44.0)
var _anim_player: AnimationPlayer
var _rig_modifier: PostmanRigModifierScript
var _wind_chime: Node3D
var _flower_sway: Node3D
var _pennant: Node3D
var _curtain_left: Node3D

var _time: float = 0.0
var _departing: bool = false
var _depart_elapsed: float = 0.0
var _depart_duration: float = 1.2
var _depart_start_pos: Vector3 = IDLE_CAM_POS
var _depart_start_target: Vector3 = IDLE_CAM_TARGET
var _depart_start_fov: float = IDLE_CAM_FOV
var _current_look_target: Vector3 = IDLE_CAM_TARGET

func _ready() -> void:
	_build_environment()
	_build_lights()
	var handles := RoomBuilder.build(self)
	_wind_chime = handles.get("wind_chime") as Node3D
	_flower_sway = handles.get("flower_sway") as Node3D
	_pennant = handles.get("pennant") as Node3D
	_curtain_left = handles.get("curtain_left") as Node3D
	_build_postman()
	_build_camera()

## Smoothly glides RoomCamera toward the red-hat postman and sunlit post-office front door.
func begin_departure(duration: float) -> void:
	if not _camera:
		return
	_depart_start_pos = _camera.position
	_depart_start_target = _current_look_target
	_depart_start_fov = _camera.fov
	_depart_elapsed = 0.0
	_depart_duration = maxf(duration, 0.01)
	if _postman_pivot:
		_turn_from = _postman_pivot.rotation.y
		var toward_door := Vector3(2.36, 0.0, -2.58) - _postman_pivot.position
		_turn_to = atan2(toward_door.x, toward_door.z)
	_departing = true
	if duration <= 0.01:
		_apply_camera_pose(DEPART_CAM_POS, DEPART_CAM_TARGET, DEPART_CAM_FOV)

func _process(delta: float) -> void:
	_time += delta

	# Gentle morning breeze through the open arched casement.
	if _wind_chime:
		_wind_chime.rotation.z = sin(_time * 1.35) * 0.065 + sin(_time * 2.45 + 0.8) * 0.022
		_wind_chime.rotation.x = cos(_time * 1.05 + 0.4) * 0.035
	if _flower_sway and not _flower_sway.get_meta("model_loaded", false):
		_flower_sway.rotation.z = sin(_time * 1.15 + 0.9) * 0.018
		_flower_sway.rotation.x = cos(_time * 0.90) * 0.012
	if _pennant:
		_pennant.rotation.y = sin(_time * 2.6) * 0.14 + sin(_time * 4.3 + 0.5) * 0.05
	# Sheer curtain breeze is now driven purely by sheer_curtain.gdshader (pinning rod & tieback, billowing inward).

	if not _camera:
		return

	if _departing:
		_depart_elapsed = minf(_depart_elapsed + delta, _depart_duration)
		var u := clampf(_depart_elapsed / _depart_duration, 0.0, 1.0)
		var e := u * u * (3.0 - 2.0 * u)
		# Gentle right-hand arc through the open floor corridor between table & reading armchair.
		var mid_pos := Vector3(-0.22, 1.66, 1.48)
		var pos := _depart_start_pos.lerp(mid_pos, e).lerp(mid_pos.lerp(DEPART_CAM_POS, e), e)
		var target := _depart_start_target.lerp(DEPART_CAM_TARGET, e)
		var fov := lerpf(_depart_start_fov, DEPART_CAM_FOV, e)
		_apply_camera_pose(pos, target, fov)
		if _postman_pivot:
			# Postman turns naturally toward the sunlit front door in anticipation of stepping outside.
			_postman_pivot.rotation.y = lerp_angle(_turn_from, _turn_to, smoothstep(0.0, 0.65, u))
		if _rig_modifier:
			var fade := 1.0 - smoothstep(0.0, 0.5, u)
			_rig_modifier.head_yaw = 0.14 * fade
			_rig_modifier.head_pitch = 0.08 * fade
	else:
		var idle_pos := _current_idle_pos()
		var idle_target := _current_idle_target()
		_apply_camera_pose(idle_pos, idle_target, IDLE_CAM_FOV)
		if _postman_pivot:
			_postman_pivot.rotation.y = _postman_base_yaw + sin(_time * 0.36) * 0.022
		if _rig_modifier:
			# Gentle glance toward the letters on the sorting table & sunlit room.
			_rig_modifier.head_yaw = 0.14 + sin(_time * 0.55) * 0.05
			_rig_modifier.head_pitch = 0.08 + cos(_time * 0.42) * 0.025

func _current_idle_pos() -> Vector3:
	return IDLE_CAM_POS + Vector3(
		sin(_time * 0.30) * 0.028,
		sin(_time * 0.46 + 0.7) * 0.014,
		cos(_time * 0.25) * 0.018
	)

func _current_idle_target() -> Vector3:
	return IDLE_CAM_TARGET + Vector3(
		sin(_time * 0.30 + 0.4) * 0.012,
		cos(_time * 0.42) * 0.008,
		0.0
	)

func _apply_camera_pose(pos: Vector3, target: Vector3, fov_deg: float) -> void:
	_current_look_target = target
	var dir := (target - pos).normalized()
	_camera.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), pos)
	_camera.fov = fov_deg

func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "RoomCamera"
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.near = 0.08
	_camera.far = 120.0
	_apply_camera_pose(IDLE_CAM_POS, IDLE_CAM_TARGET, IDLE_CAM_FOV)
	_camera.current = true
	add_child(_camera)

func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	world_env.name = "RoomEnvironment"
	var env := Environment.new()

	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	var cloud_shader := load(CLOUD_SHADER_PATH) as Shader
	if cloud_shader:
		sky_mat.shader = cloud_shader
		sky_mat.set_shader_parameter("sky_painting", load(CLOUD_TEX_PATH))
		sky_mat.set_shader_parameter("orbit_blend", 1.0)
		sky_mat.set_shader_parameter("orbit_yaw_offset", -0.22)
		sky_mat.set_shader_parameter("orbit_drift_speed", 0.0040)
		sky_mat.set_shader_parameter("orbit_parallax", 0.0018)
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Cooler picture-book lavender-blue ambient deepens shaded wall corners & furniture shadows cleanly.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b6c4e2")
	env.ambient_light_energy = 0.44
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ssao_enabled = true
	env.ssao_radius = 0.52
	env.ssao_intensity = 1.45
	env.ssao_light_affect = 0.46
	env.glow_enabled = true
	env.glow_intensity = 0.14
	env.glow_strength = 0.44
	env.glow_bloom = 0.07
	env.glow_hdr_threshold = 1.22
	env.fog_enabled = false

	world_env.environment = env
	add_child(world_env)

func _build_lights() -> void:
	# 1. Bold diagonal morning sunlight streaming through the arched window across postman, desk & rug.
	var sun := DirectionalLight3D.new()
	sun.name = "MorningSun"
	var sun_dir := (Vector3(-0.18, 0.42, 0.48) - Vector3(0.56, 1.85, -2.55)).normalized()
	sun.transform = Transform3D(Basis.looking_at(sun_dir, Vector3.UP), Vector3(0.56, 1.85, -2.55))
	sun.light_color = Color("ffebc4")
	sun.light_energy = 1.48
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 0.82
	sun.shadow_blur = 1.45
	sun.light_angular_distance = 0.14
	sun.directional_shadow_max_distance = 10.0
	add_child(sun)

	# 2. Restrained local warm pool around ceiling pendant & sorting desk (preserves room shadow contrast).
	var warm_lamp := OmniLight3D.new()
	warm_lamp.name = "PendantDeskGlow"
	warm_lamp.position = Vector3(-0.08, 2.04, -0.92)
	warm_lamp.light_color = Color("ffda9e")
	warm_lamp.light_energy = 0.34
	warm_lamp.omni_range = 2.7
	warm_lamp.omni_attenuation = 1.42
	warm_lamp.shadow_enabled = false
	add_child(warm_lamp)

	# 2b. Soft warm pool from the mint-green vintage desk lamp over the letters & brass postal scale.
	var desk_lamp_glow := OmniLight3D.new()
	desk_lamp_glow.name = "DeskLampGlow"
	desk_lamp_glow.position = Vector3(-0.44, 1.04, -0.96)
	desk_lamp_glow.light_color = Color("ffdfaa")
	desk_lamp_glow.light_energy = 0.24
	desk_lamp_glow.omni_range = 1.35
	desk_lamp_glow.omni_attenuation = 1.6
	desk_lamp_glow.shadow_enabled = false
	add_child(desk_lamp_glow)

	# 3. Localized cool-ivory sky bounce near the arched window (keeps far corners softly shaded).
	var sky_fill := OmniLight3D.new()
	sky_fill.name = "WindowSkyBounce"
	sky_fill.position = Vector3(0.66, 1.66, -1.86)
	sky_fill.light_color = Color("dcebf8")
	sky_fill.light_energy = 0.26
	sky_fill.omni_range = 3.8
	sky_fill.omni_attenuation = 1.55
	sky_fill.shadow_enabled = false
	add_child(sky_fill)

func _build_postman() -> void:
	_postman_pivot = Node3D.new()
	_postman_pivot.name = "TitlePostman"
	_postman_pivot.position = Vector3(0.92, 0.0, -0.68)
	_postman_pivot.rotation.y = _postman_base_yaw
	add_child(_postman_pivot)

	# Soft grounded contact shadow bound directly under the postman's boots so it always aligns cleanly.
	var foot_shadow := MeshInstance3D.new()
	foot_shadow.name = "PostmanContactShadow"
	var sq := QuadMesh.new()
	sq.size = Vector2(0.56, 0.48)
	foot_shadow.mesh = sq
	foot_shadow.rotation_degrees.x = -90.0
	foot_shadow.position = Vector3(0.0, 0.004, 0.0)
	foot_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_texture = PaintedTextures.create_soft_shadow_texture()
	smat.albedo_color = Color(1.0, 1.0, 1.0, 0.44)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	foot_shadow.material_override = smat
	_postman_pivot.add_child(foot_shadow)

	var model_node := ModelStyleHelper.instantiate_styled_glb(POSTMAN_GLB_PATH, 1.48)
	if not model_node:
		return

	# Match PlayerPostman facing (+Z forward) and swap shader to interior-safe multi-light toon.
	model_node.rotation_degrees.y = -90.0
	var interior_shader := load(INTERIOR_SHADER_PATH) as Shader
	if interior_shader:
		_restyle_postman_for_interior(model_node, interior_shader)
	_postman_pivot.add_child(model_node)

	# Attach shared PostmanRigModifier so arms & hands naturally clear the coat hem and satchel (no clipping).
	var skeletons := model_node.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		var skel := skeletons[0] as Skeleton3D
		_rig_modifier = PostmanRigModifierScript.new()
		_rig_modifier.visual_root = _postman_pivot
		_rig_modifier.arm_clearance = 1.0
		_rig_modifier.head_yaw = 0.14
		_rig_modifier.head_pitch = 0.08
		skel.add_child(_rig_modifier)

	_anim_player = ModelStyleHelper.find_animation_player(model_node)
	if not _anim_player:
		return

	# Duplicate animation libraries deeply so looping never mutates the shared GLB resource.
	for lib_name in _anim_player.get_animation_library_list():
		var src := _anim_player.get_animation_library(lib_name)
		var local := src.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as AnimationLibrary
		_anim_player.remove_animation_library(lib_name)
		_anim_player.add_animation_library(lib_name, local)

	var idle_clip := ""
	var anims := _anim_player.get_animation_list()
	for anim_name in anims:
		var anim := _anim_player.get_animation(anim_name)
		if anim:
			anim.loop_mode = Animation.LOOP_LINEAR
		var low := String(anim_name).to_lower()
		if low.contains("idle") or low.contains("stand") or low.contains("relax"):
			idle_clip = String(anim_name)
	if idle_clip.is_empty() and anims.size() >= 1:
		idle_clip = String(anims[0])
	if not idle_clip.is_empty():
		_anim_player.play(idle_clip)
		# Evaluate synchronously so frame 0 is posed naturally (never T-pose).
		_anim_player.advance(0.15)

func _restyle_postman_for_interior(node: Node, interior_shader: Shader) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for surf_idx in range(mi.mesh.get_surface_count()):
				var prev := mi.get_active_material(surf_idx)
				var sm := ShaderMaterial.new()
				sm.shader = interior_shader
				sm.set_shader_parameter("use_vertex_color", 0.0)
				sm.set_shader_parameter("wood_strength", 0.0)
				sm.set_shader_parameter("plaster_strength", 0.0)
				sm.set_shader_parameter("shade_threshold", 0.04)
				sm.set_shader_parameter("shade_softness", 0.18)
				sm.set_shader_parameter("rim_amount", 0.34)
				sm.set_shader_parameter("front_bounce", 0.59)
				sm.set_shader_parameter("sheen_strength", 0.05)
				sm.set_shader_parameter("ao_light_affect", 0.25)
				if prev is ShaderMaterial:
					var pm := prev as ShaderMaterial
					var col = pm.get_shader_parameter("albedo_color")
					if col is Color:
						sm.set_shader_parameter("albedo_color", col)
					var tex = pm.get_shader_parameter("albedo_tex")
					if tex is Texture2D:
						sm.set_shader_parameter("albedo_tex", tex)
				elif prev is BaseMaterial3D:
					var bm := prev as BaseMaterial3D
					sm.set_shader_parameter("albedo_color", bm.albedo_color)
					if bm.albedo_texture:
						sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
				mi.set_surface_override_material(surf_idx, sm)
	for child in node.get_children():
		_restyle_postman_for_interior(child, interior_shader)

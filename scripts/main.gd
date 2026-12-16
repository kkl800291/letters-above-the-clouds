extends Node3D

const PostalCopy := preload("res://scripts/story/postal_copy.gd")
const ArchipelagoCopy := preload("res://scripts/story/archipelago_copy.gd")
const MailOrdersCopy := preload("res://scripts/story/mail_orders_copy.gd")

const WorldClock := preload("res://scripts/systems/world_clock.gd")
const Daylight := preload("res://scripts/systems/daylight.gd")
const Seasons := preload("res://scripts/systems/seasons.gd")
const WeatherSystemScript := preload("res://scripts/systems/weather_system.gd")
const MailManagerScript := preload("res://scripts/systems/mail_manager.gd")
const SoundscapeScript := preload("res://scripts/systems/soundscape.gd")
const WorldPreloader := preload("res://scripts/systems/world_preloader.gd")
const NightLightsScript := preload("res://scripts/world/night_lights.gd")
const GhibliTreeLibraryScript := preload("res://scripts/scenery/ghibli_tree_library.gd")
const INTERACTABLES_REFRESH_INTERVAL := 0.25
const Residents := preload("res://scripts/life/residents.gd")
const OuterKeepersScript := preload("res://scripts/life/outer_keepers.gd")
const ForestDeer := preload("res://scripts/life/forest_deer.gd")
const FriendlyAnimalsScript := preload("res://scripts/life/friendly_animals.gd")
const IslandEncounters := preload("res://scripts/scenery/encounters/island_encounters.gd")
const AirshipControllerScript := preload("res://scripts/entities/airship_controller.gd")
const SkyCompassScript := preload("res://scripts/ui/sky_compass.gd")
const StampAlbumScript := preload("res://scripts/ui/stamp_album.gd")
const PostmarkToastScript := preload("res://scripts/ui/postmark_toast.gd")
const PauseMenuScript := preload("res://scripts/ui/pause_menu.gd")
const AudioSettingsScript := preload("res://scripts/systems/audio_settings.gd")
const Conversation := preload("res://scripts/ui/conversation.gd")
const Stationery := preload("res://scripts/ui/stationery.gd")
const SkyNotice := preload("res://scripts/ui/sky_notice.gd")
const ArrivalHint := preload("res://scripts/title/arrival_hint.gd")
const LetterView := preload("res://scripts/ui/letter_view.gd")
const OFFICE_STAMP := preload("res://assets/ui/stamp_office.png")
const WINDMILL_STAMP := preload("res://assets/ui/stamp_windmill.png")
const FOREST_STAMP := preload("res://assets/ui/stamp_forest.png")
const LOCATIONS := {
	&"meadow": {"guide": "风铃原野  ·  白帆邮局", "notice": "风铃原野", "stamp": OFFICE_STAMP, "stamp_title": "白帆邮局"},
	&"windmill": {"guide": "远风风车岛", "notice": "远风风车岛", "stamp": WINDMILL_STAMP, "stamp_title": "远风风车"},
	&"forest": {"guide": "翡翠森林", "notice": "翡翠森林", "stamp": FOREST_STAMP, "stamp_title": "翡翠林语"},
	&"lighthouse": {"guide": "晴汐灯塔岛", "notice": "晴汐灯塔岛", "stamp": OFFICE_STAMP, "stamp_title": "晴汐航灯"},
	&"terraces": {"guide": "金穗梯田岛", "notice": "金穗梯田岛", "stamp": WINDMILL_STAMP, "stamp_title": "金穗水车"},
	&"hotspring": {"guide": "云雾温泉岛", "notice": "云雾温泉岛", "stamp": FOREST_STAMP, "stamp_title": "云泉暖雾"},
	&"observatory": {"guide": "星穹遗迹岛", "notice": "星穹遗迹岛", "stamp": OFFICE_STAMP, "stamp_title": "星穹铜仪"},
}
const STORY_LOCATION := {
	"bench": &"windmill",
	"treehouse": &"forest",
	"lighthouse": &"lighthouse",
	"terraces": &"terraces",
	"hotspring": &"hotspring",
	"observatory": &"observatory",
}

var clock := WorldClock.new()
var _daylight := Daylight.new()
var _seasons := Seasons.new()
var _weather: WeatherSystemScript
var _focused := true
var _location_id := &"meadow"
var _on_windmill := false
var _style := Stationery.new()
var _residents := Residents.new()
var _outer_keepers := OuterKeepersScript.new()
var _deer := ForestDeer.new()
var _animals := FriendlyAnimalsScript.new()
var _encounters: Node3D
var _conversation := Conversation.new(_style)
var _active_resident: Residents.Resident
var _active_outer_keeper: OuterKeepersScript.Keeper
var _active_deer: ForestDeer.Deer
var _active_animal: FriendlyAnimalsScript.PetAnimal
var _notice := SkyNotice.new(_style)
var _door_hint := ArrivalHint.new(_style)
var _letter_panel := LetterView.new(_style)
var _compass: SkyCompassScript
var _stamp_album: StampAlbumScript
var _postmark_toast: PostmarkToastScript
var _pause_menu: PauseMenuScript
var _pause_layer := CanvasLayer.new()
var mail := MailManagerScript.new()
var _soundscape: SoundscapeScript
var _hud := CanvasLayer.new()
var _photo_mode := false
var entering_from_post_office := false
var staged_loading := false
var _island: IslandBuilder
var _player: PlayerPostman
var _camera: FollowCamera
var _airship_ctrl: AirshipControllerScript
var _active_airship_action: Dictionary = {}
var _active_mail_board := false
var _collected_stamps: Array[String] = []
var _compass_toggled := false
var _world_built := false

var _guide := VBoxContainer.new()
var _guide_title := _style.label(25, true)
var _camera_help := _style.label(18)
var _help_hint := _style.label(17)
var _active_spot: InteractableSpot
var _cached_interactables: Array[InteractableSpot] = []
var _interactables_refresh_timer: float = 0.0
var _interactables_dirty: bool = true

var _capture_path: String = ""
var _capture_frames_left: int = -1

func _exit_tree() -> void:
	_cached_interactables.clear()
	var music_mgr := get_node_or_null("/root/MusicManager")
	if music_mgr and is_instance_valid(_soundscape) and music_mgr.has_signal("transition_started") and music_mgr.transition_started.is_connected(_soundscape.on_music_transition):
		music_mgr.transition_started.disconnect(_soundscape.on_music_transition)
	if is_instance_valid(_soundscape):
		for child in _soundscape.get_children():
			if child is AudioStreamPlayer:
				var asp := child as AudioStreamPlayer
				asp.stop()
				asp.stream = null
	NatureBatchHelper.clear_caches()
	GhibliTreeLibraryScript.clear_caches()
	NightLightsScript.clear_caches()
	ModelStyleHelper.clear_caches()
	SoundscapeScript.clear_caches()
	for list in [WorldPreloader.HOME_ASSETS, WorldPreloader.OUTER_ASSETS]:
		for path in list:
			if not WorldPreloader._requested.has(path):
				continue
			var st := ResourceLoader.load_threaded_get_status(path)
			if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS or st == ResourceLoader.THREAD_LOAD_LOADED:
				var _r := ResourceLoader.load_threaded_get(path)
	WorldPreloader.release_cache()

func _ready() -> void:
	_parse_cli_args()
	get_node("/root/MusicManager").play_period(clock.period)
	if staged_loading:
		return
	_build_world_sync()

func _build_world_sync() -> void:
	if _world_built:
		return
	_island = IslandBuilder.new()
	_island.name = "CloudIslandValley"
	add_child(_island)
	_setup_player_and_camera()
	_setup_life_and_systems()
	_world_built = true

func build_staged(on_progress: Callable = Callable()) -> void:
	if _world_built:
		return
	var tree := get_tree()
	_island = IslandBuilder.new()
	_island.name = "CloudIslandValley"
	_island.staged_build = true
	_island.defer_archipelago_streaming = entering_from_post_office
	add_child(_island)
	await _island.build_staged(func(r: float) -> void:
		if on_progress.is_valid():
			on_progress.call(r * 0.66))

	_setup_player_and_camera()
	if on_progress.is_valid():
		on_progress.call(0.74)
	if tree:
		await tree.process_frame

	_setup_core_systems_and_hud()
	if on_progress.is_valid():
		on_progress.call(0.80)
	if tree:
		await tree.process_frame

	_setup_residents()
	if on_progress.is_valid():
		on_progress.call(0.87)
	if tree:
		await tree.process_frame

	_setup_deer()
	if on_progress.is_valid():
		on_progress.call(0.94)
	if tree:
		await tree.process_frame

	_setup_encounters()
	if on_progress.is_valid():
		on_progress.call(1.0)
	_world_built = true
	if tree:
		await tree.process_frame

func _setup_player_and_camera() -> void:
	_player = PlayerPostman.new()
	_player.name = "Postman"
	_player.add_to_group("postman")
	var sx := 2.2
	var sz := 1.45
	var sy := _island.get_surface_height(sx, sz) + 0.15
	_player.spawn_position = Vector3(sx, sy + 0.5, sz)
	_player.position = Vector3(sx, sy, sz)
	if entering_from_post_office:
		_player.position = _island.doorstep + Vector3.UP * 0.012
	add_child(_player)
	if entering_from_post_office:
		_player.prepare_doorway(IslandBuilder.DOOR_OUT)

	_camera = FollowCamera.new()
	_camera.name = "FollowCamera"
	add_child(_camera)
	_camera.make_current()
	_camera.view_blended.connect(func(weight: float):
		_island.sky_material.set_shader_parameter("orbit_blend", weight))
	if entering_from_post_office:
		_camera.frame_doorway(IslandBuilder.DOOR_YAW - deg_to_rad(20.0))
	_camera.set_target(_player)

	_player.respawned.connect(_camera.snap_to_target)
	_player.camera_ref = _camera
	_player.grass_material = _island.grass_material

func _setup_life_and_systems() -> void:
	_setup_core_systems_and_hud()
	_setup_residents()
	_setup_deer()
	_setup_encounters()

func _setup_core_systems_and_hud() -> void:
	AudioSettingsScript.load_settings()
	mail.setup()
	_collected_stamps = mail.collected_stamps.duplicate()
	if mail.loaded_from_save:
		clock.day = maxi(1, mail.saved_day)
		clock.hour = clampf(mail.saved_hour, 0.0, 23.99)
	mail.stamp_earned.connect(_on_stamp_earned)
	mail.wave_picked_up.connect(_on_wave_picked_up)
	mail.state_changed.connect(_on_mail_state_changed)

	_daylight.setup(_island)
	_seasons.name = "Seasons"
	add_child(_seasons)
	_seasons.setup(_island)
	_seasons.set_season(clock.season, 0.0)
	if mail.loaded_from_save:
		_daylight.visual_hour = clock.hour
		_daylight._apply(clock.hour)
		get_node("/root/MusicManager").play_period(clock.period)
	if _island.archipelago:
		_island.archipelago.island_streamed.connect(_on_archipelago_island_streamed)

	_weather = WeatherSystemScript.new()
	add_child(_weather)
	_weather.setup(_island)
	_weather.weather_changed.connect(_on_weather_changed)

	_airship_ctrl = AirshipControllerScript.new()
	add_child(_airship_ctrl)
	_airship_ctrl.setup(_island.airship_node, _player, _camera, _island.archipelago, _island)
	_airship_ctrl.sync_keepsakes(mail.collected_stamps)
	_island.airship_driven_externally = true
	_airship_ctrl.boarded.connect(_on_airship_boarded)
	_airship_ctrl.docked.connect(_on_airship_docked)
	_airship_ctrl.wind_boost_changed.connect(_camera.set_speed_fov_boost)

	_build_hud()
	_soundscape = SoundscapeScript.new()
	_soundscape.name = "Soundscape"
	add_child(_soundscape)
	_soundscape.setup(_island, _player, clock, _airship_ctrl)
	var music_mgr := get_node_or_null("/root/MusicManager")
	if music_mgr and music_mgr.has_signal("transition_started"):
		music_mgr.transition_started.connect(_soundscape.on_music_transition)
	_player.stepped.connect(func(running: bool): _soundscape.play_footstep(_soundscape.detect_surface(_player.global_position, _location_id), running))
	_player.jumped.connect(_soundscape.play_jump)
	_player.landed.connect(func(impact: float): _soundscape.play_land(_soundscape.detect_surface(_player.global_position, _location_id), impact))
	if _stamp_album:
		_stamp_album.page_turned.connect(_soundscape.play_page_flip)
	_sync_mail_board_marker()
	_set_focus(DisplayServer.get_name() == "headless" or get_window().has_focus())
	get_window().focus_exited.connect(_set_focus.bind(false))
	get_window().focus_entered.connect(_set_focus.bind(true))
	_sync_clock_pause()
	_camera.view_changed.connect(_update_camera_help)

	if entering_from_post_office:
		_hud.hide()
	else:
		_arrival()

func _setup_residents() -> void:
	_residents.name = "Residents"
	add_child(_residents)
	_residents.setup(_player, clock)
	_residents.focused = _focused

	_outer_keepers.name = "OuterKeepers"
	add_child(_outer_keepers)
	_outer_keepers.setup(_player, clock)
	_outer_keepers.focused = _focused

func _setup_deer() -> void:
	_deer.name = "ForestDeer"
	add_child(_deer)
	_deer.setup(_island, _player, clock)
	_deer.focused = _focused

	_animals.name = "FriendlyAnimals"
	add_child(_animals)
	_animals.setup(_island, _player, clock)
	_animals.focused = _focused
	_animals.animal_petted.connect(_on_animal_petted)

func _setup_encounters() -> void:
	_encounters = IslandEncounters.new()
	_encounters.name = "IslandEncounters"
	add_child(_encounters)
	_encounters.setup(_island, _player, clock)

func walk_from_post_office() -> void:
	# Actual collision contact, not a timer, gates the first visible frame.
	for tick in 15:
		if _player.is_on_floor():
			break
		await get_tree().physics_frame
	var on_step := _player.is_on_floor()
	if not on_step:
		# Only correct a missing tread under opaque daylight. Use the walkable
		# terrain mask, so neither the roof nor the wall can become the floor.
		var safe := _island.doorstep + IslandBuilder.DOOR_OUT * 0.86
		var ray := PhysicsRayQueryParameters3D.create(safe + Vector3.UP, safe - Vector3.UP * 2.0, 2)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		safe.y = _island.get_surface_height(safe.x, safe.z)
		_player.global_position = hit.get("position", safe) + Vector3.UP * 0.02
		_player.velocity = Vector3.ZERO
		_player.apply_floor_snap()
		await get_tree().physics_frame
	_player.reset_physics_interpolation()
	_camera.snap_to_target()
	if on_step:
		_player.step_out(0.83)

func finish_arrival() -> void:
	# A blocked path must never keep the title input lock alive. Stop trying
	# at the current position, leaving time for normal walking deceleration.
	for tick in Engine.physics_ticks_per_second:
		if _player.finished_step():
			break
		if tick == Engine.physics_ticks_per_second - 8:
			_player.step_out(0.0)
		await get_tree().physics_frame
	_player.step_out(0.0)
	# Complete the walk-to-idle blend and consume any final confirmation edge.
	for tick in ceili(0.12 * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
	await get_tree().process_frame
	entering_from_post_office = false
	_sync_clock_pause()
	_camera.controls_locked = false
	_player.controls_locked = false
	_hud.show()
	_arrival()
	# Only start background outer-island streaming AFTER stepping out the door finishes cleanly,
	# so the radial cloud-parting reveal & doorway walk stay 100% hitch-free.
	if _island and _island.archipelago:
		_island.archipelago.begin_background_streaming()

func _parse_cli_args() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--capture" and i + 1 < args.size():
			_capture_path = args[i + 1]
			_capture_frames_left = 14

func _build_hud() -> void:
	_hud.name = "ExplorationHUD"
	add_child(_hud)
	_hud.add_child(_notice)
	_hud.add_child(_door_hint)
	_door_hint.requested.connect(_read_nearest)
	_guide.position = Vector2(57, 45)
	_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guide.add_theme_constant_override("separation", 9)
	_guide.draw.connect(func():
		_guide.draw_texture_rect(_style.shade, Rect2(-500, -215, 1240, 610), false))
	_hud.add_child(_guide)
	_guide.add_child(_guide_title)
	_guide.add_child(_camera_help)
	for line in ["WASD 漫步   ·   Shift 奔跑   ·   空格 跳跃   ·   E 互动 / 登艇", "Tab / B 邮包集邮册   ·   M 航图罗盘   ·   T 下一时段   ·   Y 换季   ·   U 细雨", "P 纯净拍照   ·   F12 截屏   ·   Esc 暂停设置   ·   F1 帮助"]:
		var label := _style.label(18)
		label.text = line
		_guide.add_child(label)
	_update_camera_help(_camera.free_view)
	_guide.hide()
	_help_hint.text = "F1   " + PostalCopy.UI.help + "   ·   Tab 邮包集邮册"
	_hud.add_child(_help_hint)
	_help_hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_help_hint.position += Vector2(-52, 46)
	_help_hint.hide()
	_compass = SkyCompassScript.new(_style)
	_hud.add_child(_compass)
	_postmark_toast = PostmarkToastScript.new(_style)
	_hud.add_child(_postmark_toast)
	_stamp_album = StampAlbumScript.new(_style, mail, {
		"meadow": OFFICE_STAMP,
		"windmill": WINDMILL_STAMP,
		"forest": FOREST_STAMP,
	})
	_hud.add_child(_stamp_album)
	_stamp_album.dismissed.connect(_on_album_closed)
	_stamp_album.track_requested.connect(_on_track_requested)
	_stamp_album.pickup_requested.connect(_on_pickup_requested)
	_hud.add_child(_letter_panel)
	_letter_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_letter_panel.dismissed.connect(_close_letter)
	_hud.add_child(_conversation)
	_conversation.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_conversation.dismissed.connect(_end_conversation)

	_pause_layer.name = "PauseOverlay"
	_pause_layer.layer = 12
	add_child(_pause_layer)
	_pause_menu = PauseMenuScript.new(_style)
	_pause_layer.add_child(_pause_menu)
	_pause_menu.resumed.connect(_on_pause_closed)
	_pause_menu.drizzle_toggled.connect(_on_pause_drizzle_toggle)
	_pause_menu.photo_mode_requested.connect(func(): set_photo_mode(true))
	_pause_menu.return_to_title_requested.connect(_return_to_title)
	_pause_menu.quit_requested.connect(_quit_game)
	_pause_menu.ui_tick.connect(func():
		if _soundscape:
			_soundscape.play_ui_tick())

func _arrival() -> void:
	_announce()
	_help_hint.show()
	var fade := create_tween()
	fade.tween_interval(3.5)
	fade.tween_property(_help_hint, "modulate:a", 0.0, 0.5)
	fade.tween_callback(_help_hint.hide)

func _update_camera_help(free: bool) -> void:
	_update_location(free)
	var zoom := "滚轮或捏合缩放   ·   R 复位"
	_camera_help.text = "拖动鼠标或 IJKL 环视   ·   " + zoom + "   ·   V 全景" if free else zoom + "   ·   V 自由视角"
	_guide.reset_size()

func _update_location(free: bool) -> void:
	var place: String = LOCATIONS[_location_id]["guide"]
	_guide_title.text = place + "     /     " + ("自由视角" if free else "固定全景")

func _announce() -> void:
	if not _letter_panel.visible and not _conversation.visible and not (_stamp_album and _stamp_album.visible):
		_notice.announce(LOCATIONS[_location_id]["notice"], clock)
		_notice.position.y = 215 if _guide.visible else 48

func _set_focus(active: bool) -> void:
	_focused = active
	_residents.focused = active
	_outer_keepers.focused = active
	_deer.focused = active
	_animals.focused = active
	if _soundscape:
		_soundscape.set_focused(active)
	if not active:
		_door_hint.cancel_press()
		_letter_panel.cancel_press()
		_conversation.cancel_press()
	_sync_clock_pause()

func _sync_clock_pause() -> void:
	var album_open := _stamp_album != null and _stamp_album.visible
	var pause_open := _pause_menu != null and _pause_menu.visible
	clock.paused = entering_from_post_office or not _focused or _letter_panel.visible or _conversation.visible or album_open or pause_open
	_seasons.set_process(not clock.paused)
	if _airship_ctrl:
		_airship_ctrl.paused = clock.paused

func is_photo_mode() -> bool:
	return _photo_mode

func set_photo_mode(enabled: bool) -> void:
	if _photo_mode == enabled:
		return
	_photo_mode = enabled
	if _hud:
		_hud.visible = not enabled and not entering_from_post_office
	if enabled:
		_door_hint.hide()
		_guide.hide()
		_help_hint.hide()
		_notice.hide()

func _open_pause_menu() -> void:
	if not _pause_menu or _pause_menu.visible:
		return
	if _photo_mode:
		set_photo_mode(false)
	_door_hint.hide()
	_guide.hide()
	_help_hint.hide()
	_notice.hide()
	_player.controls_locked = true
	_camera.controls_locked = true
	_pause_menu.open(_weather != null and _weather.target_drizzle, clock.season == 3)
	if _soundscape:
		_soundscape.play_ui_tick()
	_sync_clock_pause()

func _on_pause_closed() -> void:
	if _soundscape:
		_soundscape.play_ui_tick()
	_sync_clock_pause()
	if not (_airship_ctrl and _airship_ctrl.is_flying()):
		_player.controls_locked = false
	_camera.controls_locked = false

func _on_pause_drizzle_toggle() -> void:
	if _weather and clock.season != 3:
		var raining := _weather.toggle_drizzle()
		if _pause_menu:
			_pause_menu.set_weather_state(raining, clock.season == 3)

func _return_to_title() -> void:
	mail.save_now(clock, str(_airship_ctrl.current_dock_id) if _airship_ctrl else "meadow")
	AudioSettingsScript.save_settings()
	get_tree().change_scene_to_file("res://scenes/title_room.tscn")

func _quit_game() -> void:
	mail.save_now(clock, str(_airship_ctrl.current_dock_id) if _airship_ctrl else "meadow")
	AudioSettingsScript.save_settings()
	get_tree().quit()

func save_screenshot(dir_path: String = "user://screenshots") -> String:
	var abs_dir := ProjectSettings.globalize_path(dir_path)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var dt := Time.get_datetime_dict_from_system()
	var fname := "cloud_mail_%04d%02d%02d_%02d%02d%02d.png" % [
		int(dt["year"]), int(dt["month"]), int(dt["day"]),
		int(dt["hour"]), int(dt["minute"]), int(dt["second"])
	]
	var out := abs_dir.path_join(fname)
	if DisplayServer.get_name() != "headless":
		var tex := get_viewport().get_texture()
		if tex:
			var img := tex.get_image()
			if img:
				img.save_png(out)
	return out

func _advance_world(delta: float, shortcut: StringName = &"") -> void:
	if clock.paused:
		return
	var old_period := clock.period
	var old_season := clock.season
	if shortcut == &"next_period":
		clock.next_period()
		_daylight.skip()
	elif shortcut == &"next_season":
		clock.next_season()
	else:
		clock.advance(delta)
	if clock.period != old_period:
		get_node("/root/MusicManager").play_period(clock.period)
	if clock.season != old_season:
		_seasons.set_season(clock.season)
	if clock.period != old_period or clock.season != old_season:
		_announce()
	_daylight.update(delta, clock.hour)
	if _notice.visible:
		_notice.refresh(clock)

func _process(delta: float) -> void:
	if not _world_built:
		return
	_advance_world(delta)
	var flying := _airship_ctrl != null and _airship_ctrl.is_flying()
	var focus_pos := _airship_ctrl.get_airship_position() if flying else _player.global_position
	var arrived := _island.get_location_id(focus_pos)
	if arrived != _location_id and not entering_from_post_office and not flying:
		_location_id = arrived
		_on_windmill = arrived == &"windmill"
		if arrived == &"forest":
			_residents.mark_forest_visited()
		_update_location(_camera.free_view)
		_announce()

	var rain_w := 0.0
	if _weather:
		_weather.update_weather(delta, focus_pos, clock.hour, clock.season, flying, clock.paused)
		rain_w = _weather.intensity
		_daylight.set_rain_intensity(rain_w)
	if _island.archipelago:
		_island.archipelago.update_world(delta, focus_pos, clock.hour, rain_w)
	if _airship_ctrl:
		_airship_ctrl.update_daylight(clock.hour, rain_w)

	_seasons.set_focus(focus_pos)
	var sight_focus := focus_pos + Vector3.UP * (0.2 if flying else 0.76)
	_island.update_sightline(sight_focus, _camera.get_global_transform_interpolated().origin, flying)
	_update_interactables(delta)
	_update_compass(focus_pos, flying)
	if _soundscape:
		var ui_open := _letter_panel.visible or _conversation.visible or (_stamp_album != null and _stamp_album.visible) or (_pause_menu != null and _pause_menu.visible)
		_soundscape.update_world(delta, focus_pos, flying, _location_id, ui_open, rain_w)

	if _capture_frames_left > 0:
		_capture_frames_left -= 1
		if _capture_frames_left == 0 and not _capture_path.is_empty():
			var img := get_viewport().get_texture().get_image()
			img.save_png(_capture_path)
			print("CAPTURED_SCREENSHOT:", _capture_path)
			get_tree().quit()

func _update_compass(focus_pos: Vector3, flying: bool) -> void:
	if not _compass or not _island.archipelago:
		return
	var album_open := _stamp_album != null and _stamp_album.visible
	var show_nav := (flying or _compass_toggled) and not entering_from_post_office and not _letter_panel.visible and not _conversation.visible and not album_open
	var cam_fwd := -_camera.global_basis.z
	var heading_yaw := atan2(cam_fwd.x, cam_fwd.z)
	_compass.set_flight_hint(ArchipelagoCopy.UI["airship_help"], flying)
	_compass.update_state(
		focus_pos,
		heading_yaw,
		_island.archipelago.get_all_compass_markers(),
		_collected_stamps,
		show_nav,
		mail.get_tracked_island_id(),
		mail.get_pending_island_ids(),
		mail.get_active_orders().size()
	)

func _sync_mail_board_marker() -> void:
	if _island and _island.mail_board_marker:
		_island.mail_board_marker.visible = mail.has_pickup_available()

func _on_mail_state_changed() -> void:
	_collected_stamps = mail.collected_stamps.duplicate()
	_sync_mail_board_marker()
	if _airship_ctrl:
		_airship_ctrl.sync_keepsakes(_collected_stamps)
	if _stamp_album:
		_stamp_album.refresh()

func _on_stamp_earned(stamp_id: String, stamp_info: Dictionary, all_complete: bool) -> void:
	_collected_stamps = mail.collected_stamps.duplicate()
	if _airship_ctrl:
		_airship_ctrl.unlock_keepsake(stamp_id)
	var title := str(stamp_info.get("title", stamp_id))
	var place := str(stamp_info.get("place", ""))
	var accent := str(stamp_info.get("color", "d95b43"))
	var sub := str(MailOrdersCopy.UI.get("all_stamps_notice", "七岛邮票已全收录")) if all_complete else (str(MailOrdersCopy.UI.get("postmark_subtitle_fmt", "%s 纪念邮戳已收录")) % place)
	if _postmark_toast:
		_postmark_toast.celebrate(title, sub, place, accent)
	elif _compass:
		_compass.show_stamp_banner(ArchipelagoCopy.UI["stamp_collected_fmt"] % title)
	if _soundscape:
		_soundscape.play_postmark_stamp()

func _on_wave_picked_up(_wave: int, _orders: Array[Dictionary]) -> void:
	_sync_mail_board_marker()
	if _compass:
		_compass.show_stamp_banner(str(MailOrdersCopy.UI.get("new_batch_notice", "新一批待送信件已装进邮包")))
	if _soundscape:
		_soundscape.play_mail_pickup()

func _on_animal_petted(_kind: String, reaction_text: String) -> void:
	if _compass and not reaction_text.is_empty():
		_compass.show_stamp_banner(reaction_text)

func _on_weather_changed(raining: bool) -> void:
	if _compass and not entering_from_post_office:
		_compass.show_stamp_banner("初夏细雨渐起" if raining else "云开见晴")

func _open_album(initial_tab: int = -1) -> void:
	if not _stamp_album or _stamp_album.visible:
		return
	_door_hint.hide()
	_guide.hide()
	_help_hint.hide()
	_notice.hide()
	_player.controls_locked = true
	_camera.controls_locked = true
	_stamp_album.open(initial_tab)
	if _soundscape:
		_soundscape.play_book_open()
	_sync_clock_pause()

func _on_album_closed() -> void:
	if _soundscape:
		_soundscape.play_book_close()
	_sync_clock_pause()
	if not (_airship_ctrl and _airship_ctrl.is_flying()):
		_player.controls_locked = false
	_camera.controls_locked = false

func _on_track_requested(order_id: String) -> void:
	if _soundscape:
		_soundscape.play_ui_tick()
	mail.set_tracked_order(order_id, clock, str(_airship_ctrl.current_dock_id) if _airship_ctrl else "meadow")

func _on_pickup_requested() -> void:
	mail.pickup_next_wave(clock, str(_airship_ctrl.current_dock_id) if _airship_ctrl else "meadow")

func _on_airship_boarded(_dock_id: StringName) -> void:
	_door_hint.hide()
	_notice.announce(ArchipelagoCopy.UI["takeoff_notice"], clock)
	if _soundscape:
		_soundscape.play_airship_board()

func _on_airship_docked(dock_id: StringName, _dock_name: String) -> void:
	_door_hint.hide()
	if _soundscape:
		_soundscape.play_airship_dock()
	if dock_id in LOCATIONS:
		_location_id = dock_id
		_on_windmill = dock_id == &"windmill"
		if dock_id == &"forest":
			_residents.mark_forest_visited()
		_update_location(_camera.free_view)
		_announce()
	mail.save_now(clock, str(dock_id))

func _on_archipelago_island_streamed(island_node: Node3D) -> void:
	_seasons.register_subtree(island_node)
	_interactables_dirty = true

func _refresh_interactables_cache() -> void:
	_cached_interactables.clear()
	var tree := get_tree()
	if not tree:
		return
	for group_name in ["interactables", "archipelago_interactables"]:
		for node in tree.get_nodes_in_group(group_name):
			var spot := node as InteractableSpot
			if spot:
				_cached_interactables.append(spot)
	_interactables_dirty = false
	_interactables_refresh_timer = 0.0

func _update_interactables(delta: float = 0.0) -> void:
	if entering_from_post_office:
		return
	if _letter_panel.visible or _conversation.visible or (_stamp_album and _stamp_album.visible):
		return

	# While piloting the Cloud Airship, surface auto-docking guidance near any island jetty.
	if _airship_ctrl and _airship_ctrl.is_flying():
		_active_spot = null
		_active_resident = null
		_active_outer_keeper = null
		_active_deer = null
		_active_animal = null
		if _airship_ctrl.is_controlling_airship() and not _airship_ctrl.nearby_dock.is_empty():
			var dock: Dictionary = _airship_ctrl.nearby_dock
			_active_airship_action = {"action": &"dock", "dock": dock}
			var prompt: String = ArchipelagoCopy.UI["dock_at_fmt"] % dock["name"]
			if not _door_hint.visible or _door_hint.text != prompt:
				_door_hint.present(prompt)
		else:
			_active_airship_action = {}
			_door_hint.hide()
		return

	_interactables_refresh_timer += delta
	if _interactables_dirty or _interactables_refresh_timer >= INTERACTABLES_REFRESH_INTERVAL:
		_refresh_interactables_cache()

	var nearest: InteractableSpot = null
	var best_d := 999.0
	var glance: InteractableSpot = null
	var best_glance_d := 999.0
	for spot in _cached_interactables:
		if is_instance_valid(spot) and spot.is_visible_in_tree():
			var d := _player.global_position.distance_to(spot.global_position)
			if d <= spot.interact_radius and d < best_d:
				best_d = d
				nearest = spot
			if d <= spot.interact_radius + 1.8 and d < best_glance_d:
				best_glance_d = d
				glance = spot

	# A letter inside its original radius always wins; on the outer pier or right in front of
	# the Post Office dispatch board, fixed facilities beat wandering NPCs.
	var resident := _residents.nearest()
	var outer_keeper := _outer_keepers.nearest()
	var deer := _deer.nearest()
	var animal := _animals.nearest()
	var ship_candidate := _airship_ctrl.can_board_at_player() if (_airship_ctrl and not nearest) else {}
	var pier_priority := false
	if not ship_candidate.is_empty():
		var cand_dock: Dictionary = ship_candidate.get("dock", {})
		if cand_dock.has("pier_pos"):
			pier_priority = _player.global_position.distance_to(cand_dock["pier_pos"]) <= 2.6
	var near_board := false
	if not nearest and not pier_priority and _island and _island.mail_board_node:
		near_board = _player.global_position.distance_to(_island.mail_board_node.global_position) <= 1.85
	var talk_to := resident if not nearest and not pier_priority and not near_board and _residents.in_reach(resident) else null
	var talk_outer := outer_keeper if not nearest and not pier_priority and not near_board and not talk_to and _outer_keepers.in_reach(outer_keeper) else null
	var pet_target := deer if not nearest and not pier_priority and not near_board and not talk_to and not talk_outer and _deer.in_reach(deer) else null
	var pet_animal := animal if not nearest and not pier_priority and not near_board and not talk_to and not talk_outer and not pet_target and _animals.in_reach(animal) else null
	var ship_action := ship_candidate if (not nearest and not near_board and not talk_to and not talk_outer and not pet_target and not pet_animal) else {}
	if resident and not nearest:
		_player.set_look_target(resident.global_position + Vector3.UP * 1.16, true)
	elif outer_keeper and not nearest:
		_player.set_look_target(outer_keeper.global_position + Vector3.UP * 1.16, true)
	elif deer and not nearest and not talk_to:
		_player.set_look_target(deer.global_position + Vector3.UP * (0.98 * deer.visual.model_scale), true)
	elif animal and not nearest and not talk_to and not talk_outer:
		var a_h := 0.36 if animal.animal_kind == "post_cat" else 0.72
		_player.set_look_target(_animals.get_world_position(animal) + Vector3.UP * a_h, true)
	elif glance:
		_player.set_look_target(glance.global_position + Vector3.UP * 0.95, true)
	else:
		_player.set_look_target(Vector3.ZERO, false)

	if nearest != _active_spot or talk_to != _active_resident or talk_outer != _active_outer_keeper or pet_target != _active_deer or pet_animal != _active_animal or ship_action.get("action") != _active_airship_action.get("action") or near_board != _active_mail_board:
		_door_hint.cancel_press()
		_active_spot = nearest
		_active_resident = talk_to
		_active_outer_keeper = talk_outer
		_active_deer = pet_target
		_active_animal = pet_animal
		_active_airship_action = ship_action
		_active_mail_board = near_board
	if _player.controls_locked or not (_active_spot or _active_resident or _active_outer_keeper or _active_deer or _active_animal or not _active_airship_action.is_empty() or _active_mail_board):
		_door_hint.hide()
		return
	var prompt := ""
	if _active_spot:
		var active_order := mail.get_active_order_for_spot(_active_spot.story_id)
		if not active_order.is_empty():
			prompt = str(MailOrdersCopy.UI.get("deliver_prompt_fmt", "递交信件 · %s")) % str(active_order.get("recipient", ""))
		else:
			prompt = _active_spot.prompt_label
	elif _active_resident:
		prompt = _residents.prompt(_active_resident)
	elif _active_outer_keeper:
		prompt = _outer_keepers.prompt(_active_outer_keeper, mail)
	elif _active_deer:
		prompt = _deer.prompt(_active_deer)
	elif _active_animal:
		prompt = _animals.prompt(_active_animal)
	elif _active_airship_action.get("action") == &"board":
		prompt = ArchipelagoCopy.UI["board_airship"]
	elif _active_airship_action.get("action") == &"recall":
		prompt = ArchipelagoCopy.UI["call_airship"]
	elif _active_mail_board:
		prompt = str(MailOrdersCopy.UI.get("pickup_prompt", "整理新一批待送信件")) if mail.has_pickup_available() else str(MailOrdersCopy.UI.get("album_title", "云岛邮包与集邮册"))
	if not _door_hint.visible or _door_hint.text != prompt:
		_door_hint.present(prompt)

func _read_nearest() -> void:
	if not _focused or entering_from_post_office:
		return
	if _airship_ctrl and _airship_ctrl.is_controlling_airship():
		if _active_airship_action.get("action") == &"dock":
			_airship_ctrl.begin_docking(_active_airship_action["dock"])
			_door_hint.hide()
		return
	if _player.controls_locked:
		return
	if _active_spot:
		_open_letter(_active_spot)
	elif _residents.in_reach(_active_resident):
		_begin_conversation(_active_resident)
	elif _outer_keepers.in_reach(_active_outer_keeper):
		_interact_outer_keeper(_active_outer_keeper)
	elif _deer.in_reach(_active_deer):
		if _deer.pet(_active_deer):
			_residents.mark_deer_petted()
			_door_hint.hide()
	elif _animals.in_reach(_active_animal):
		if _animals.pet(_active_animal):
			_door_hint.hide()
	elif _active_airship_action.get("action") == &"board":
		_airship_ctrl.board()
	elif _active_airship_action.get("action") == &"recall":
		_airship_ctrl.recall_to_dock(_active_airship_action["dock"])
		_door_hint.hide()
	elif _active_mail_board:
		if mail.has_pickup_available():
			mail.pickup_next_wave(clock, str(_airship_ctrl.current_dock_id) if _airship_ctrl else "meadow")
		_open_album(StampAlbumScript.Tab.BAG)

func _begin_conversation(actor: Residents.Resident) -> void:
	_door_hint.hide()
	_guide.hide()
	_help_hint.hide()
	_notice.hide()
	_player.controls_locked = true
	_camera.controls_locked = true
	_player._cancel_emote()
	_player._cancel_quirk()
	_player.set_look_target(actor.global_position + Vector3.UP * 1.16, true)
	_conversation.present(actor.resident_id, _residents.begin(actor))
	if _soundscape:
		_soundscape.play_dialogue_open()
	_sync_clock_pause()

func _interact_outer_keeper(actor: OuterKeepersScript.Keeper) -> void:
	var pending := _outer_keepers.get_pending_order(actor, mail)
	if not pending.is_empty():
		var dock_str := str(_airship_ctrl.current_dock_id) if _airship_ctrl else actor.island_id
		var result := mail.deliver_order(str(pending.get("id", "")), clock, dock_str)
		var reply: Dictionary = result.get("reply", {})
		var loc_id := StringName(actor.island_id)
		var loc: Dictionary = LOCATIONS.get(loc_id, LOCATIONS[&"meadow"])
		_door_hint.hide()
		_guide.hide()
		_help_hint.hide()
		_notice.hide()
		_letter_panel.present_custom(
			str(reply.get("title", "")),
			str(reply.get("body", "")),
			str(reply.get("signature", "")),
			actor.island_id,
			loc["notice"],
			clock.SEASONS[clock.season] + "季",
			loc["stamp"],
			PostalCopy.UI.close
		)
		_sync_clock_pause()
		_player.controls_locked = true
		_player.set_reading(true)
		_camera.controls_locked = true
		if _soundscape:
			_soundscape.play_paper_open()
		return
	_door_hint.hide()
	_guide.hide()
	_help_hint.hide()
	_notice.hide()
	_player.controls_locked = true
	_camera.controls_locked = true
	_player._cancel_emote()
	_player._cancel_quirk()
	_player.set_look_target(actor.global_position + Vector3.UP * 1.16, true)
	_conversation.present("outer_" + actor.island_id, _outer_keepers.begin(actor, mail))
	if _soundscape:
		_soundscape.play_dialogue_open()
	_sync_clock_pause()

func _end_conversation() -> void:
	if not _focused or not _conversation.visible:
		return
	_conversation.dismiss()
	_residents.finish()
	_outer_keepers.finish()
	if _soundscape:
		_soundscape.play_dialogue_close()
	_sync_clock_pause()
	_camera.controls_locked = false
	_player.controls_locked = false

func _unhandled_input(event: InputEvent) -> void:
	if entering_from_post_office or not _focused:
		return
	if _stamp_album and _stamp_album.visible:
		return
	if _pause_menu and _pause_menu.visible:
		return
	if _conversation.visible:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
			_end_conversation()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if not clock.paused and event.get_modifiers_mask() == 0:
			for action in [&"next_period", &"next_season"]:
				if event.is_action_pressed(action, false, true):
					_advance_world(0.0, action)
					get_viewport().set_input_as_handled()
					return
		if (event.keycode == KEY_TAB or event.keycode == KEY_B) and not _letter_panel.visible and not _conversation.visible:
			if _photo_mode:
				set_photo_mode(false)
			_open_album()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_P and event.get_modifiers_mask() == 0 and not _letter_panel.visible and not _conversation.visible:
			set_photo_mode(not _photo_mode)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_M and not _letter_panel.visible and not _conversation.visible:
			if _photo_mode:
				set_photo_mode(false)
			_compass_toggled = not _compass_toggled
			return
		if event.keycode == KEY_U and not clock.paused and event.get_modifiers_mask() == 0 and not _letter_panel.visible and not _conversation.visible:
			if _weather:
				if clock.season == 3:
					if _compass and not _photo_mode:
						_compass.show_stamp_banner("冬日落雪中 · 按 Y 换季可赏细雨")
				else:
					_weather.toggle_drizzle()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_F1 and not _letter_panel.visible:
			if _photo_mode:
				set_photo_mode(false)
			_help_hint.hide()
			_guide.visible = not _guide.visible
			_notice.position.y = 215 if _guide.visible else 48
			return
		if event.keycode == KEY_F12:
			var out := save_screenshot()
			if _compass and not _photo_mode and not out.is_empty():
				_compass.show_stamp_banner("截图已保存至本地相册")
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_ESCAPE:
			if _letter_panel.visible:
				_close_letter()
			elif _photo_mode:
				set_photo_mode(false)
			else:
				_open_pause_menu()
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("interact"):
		if _letter_panel.visible:
			_close_letter()
		else:
			_read_nearest()

func _open_letter(spot: InteractableSpot) -> void:
	_residents.remember(spot.story_id)
	_door_hint.hide()
	_guide.hide()
	_help_hint.hide()
	var loc_id: StringName = STORY_LOCATION.get(spot.story_id, &"meadow")
	var loc: Dictionary = LOCATIONS[loc_id]
	var loc_key := str(loc_id)
	var dock_str := str(_airship_ctrl.current_dock_id) if _airship_ctrl else "meadow"
	var active_order := mail.get_active_order_for_spot(spot.story_id)
	if not active_order.is_empty():
		var result := mail.deliver_order(str(active_order.get("id", "")), clock, dock_str)
		var reply: Dictionary = result.get("reply", {})
		_letter_panel.present_custom(
			str(reply.get("title", spot.letter_title)),
			str(reply.get("body", spot.letter_body)),
			str(reply.get("signature", spot.letter_signature)),
			spot.story_id,
			loc["notice"],
			clock.SEASONS[clock.season] + "季",
			loc["stamp"],
			PostalCopy.UI.close
		)
	else:
		mail.record_free_stamp(loc_key, clock, dock_str)
		if not (loc_key in _collected_stamps):
			_collected_stamps.append(loc_key)
		_letter_panel.present(spot, loc["notice"], clock.SEASONS[clock.season] + "季", loc["stamp"], PostalCopy.UI.close)
	_sync_clock_pause()
	_notice.hide()
	_player.controls_locked = true
	_player.set_reading(true)
	_camera.controls_locked = true
	if _soundscape:
		_soundscape.play_paper_open()

func _close_letter() -> void:
	if not _focused:
		return
	_letter_panel.dismiss()
	if _soundscape:
		_soundscape.play_paper_close()
	_sync_clock_pause()
	_player.controls_locked = false
	_player.set_reading(false)
	_camera.controls_locked = false

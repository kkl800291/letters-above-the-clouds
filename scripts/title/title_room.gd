extends Node

const ISLAND := preload("res://scenes/main.tscn")
const CloudGate := preload("res://scripts/title/cloud_transition.gd")
const WorldPreloader := preload("res://scripts/systems/world_preloader.gd")
const SoundscapeScript := preload("res://scripts/systems/soundscape.gd")
const PUSH_TIME := 0.94
const MIN_CLOUD_HOLD := 0.42
const REVEAL_TIME := 0.72
var _handed_off := false

func _ready() -> void:
	$Overlay/Menu.depart.connect(_depart, CONNECT_ONE_SHOT)
	var args := OS.get_cmdline_user_args()
	# Preserve the island's existing unattended screenshot command.
	if "--capture" in args:
		get_tree().change_scene_to_packed.call_deferred(ISLAND)
	else:
		get_node("/root/MusicManager").play_menu()
		if not ("--sample-room" in args):
			_kick_background_preload()

func _kick_background_preload() -> void:
	var tree := get_tree()
	if not tree:
		return
	# Let the cozy title room settle for 2 frames first, then decode home-island GLBs
	# and synthesize Soundscape Foley streams on background worker threads.
	await tree.process_frame
	await tree.process_frame
	if is_inside_tree():
		WorldPreloader.start_home_preload()
		SoundscapeScript.start_prewarm_async()

func _depart() -> void:
	WorldPreloader.start_home_preload()
	SoundscapeScript.start_prewarm_async()
	var menu := $Overlay/Menu
	var light := $Overlay/Daylight as CloudGate
	if light:
		light.begin_cloud_gate()
	if $Room.has_method("begin_departure"):
		$Room.begin_departure(PUSH_TIME)
	var push := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	push.tween_property(menu, "modulate:a", 0.0, 0.32)
	push.tween_property(light, "color:a", 1.0, 0.62).set_delay(PUSH_TIME - 0.62)
	if light:
		push.tween_method(light.set_emblem_alpha, 0.0, 1.0, 0.38).set_delay(PUSH_TIME - 0.24)
	await push.finished

	# Keep the luminous cloud-gate alive at 60fps while worker threads finish decoding GLBs
	# and the main thread assembles the world in lightweight frame slices.
	var tree := get_tree()
	var hold_elapsed := 0.0
	await tree.process_frame
	$Room.free()
	if light:
		light.set_load_progress(0.08)
	await tree.process_frame
	hold_elapsed += get_process_delta_time()

	# Mount Main early (staged_loading=true) so morning music begins crossfading right as the cloud veil closes.
	var island := ISLAND.instantiate()
	island.entering_from_post_office = true
	island.staged_loading = true
	tree.root.add_child(island)

	# Drain background threaded GLB decodes & audio synthesis while keeping the cloud veil smooth at 60fps.
	for _poll_i in range(36):
		var ready_ratio := WorldPreloader.poll_home(2)
		var audio_ready := SoundscapeScript.is_prewarm_ready()
		if light:
			light.set_load_progress(0.08 + ready_ratio * 0.26 + (0.02 if audio_ready else 0.0))
		if ready_ratio >= 0.999 and audio_ready:
			break
		await tree.process_frame
		hold_elapsed += get_process_delta_time()

	await island.build_staged(func(ratio: float) -> void:
		if light:
			light.set_load_progress(0.36 + ratio * 0.60))
	WorldPreloader.release_home_cache()

	if light:
		light.set_load_progress(0.98)

	# Kick off background worker decoding of the 4 distant outer islands now,
	# while Metal warms up home-island shaders & buffers behind the opaque cloud veil.
	WorldPreloader.start_outer_preload()

	# Warm up Metal shaders, VRAM textures, shadows & SSAO behind the 100% opaque cloud veil
	# and give the wing-mail emblem its gentle breath BEFORE stepping out and parting the clouds.
	var warmup_frames := 0
	while warmup_frames < 6 or (hold_elapsed < MIN_CLOUD_HOLD and warmup_frames < 26):
		await tree.process_frame
		hold_elapsed += get_process_delta_time()
		warmup_frames += 1

	await island.walk_from_post_office()
	if light:
		light.set_load_progress(1.0)
	await tree.process_frame

	# Part the morning clouds radially outward from the postman's doorstep.
	var reveal := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	reveal.tween_property(light, "color:a", 0.0, REVEAL_TIME)
	if light:
		reveal.tween_method(light.set_reveal, 0.0, 1.0, REVEAL_TIME)
		reveal.tween_method(light.set_emblem_alpha, 1.0, 0.0, REVEAL_TIME * 0.45)
	await reveal.finished
	await island.finish_arrival()
	_handed_off = true
	tree.current_scene = island
	queue_free()

func _exit_tree() -> void:
	WorldPreloader.release_home_cache()
	if not _handed_off:
		SoundscapeScript.clear_caches()

extends Node
class_name Soundscape

## Warm Miyazaki-inspired ambient soundscape & organic Foley/UI SFX engine for Cloud Mail.
## Uses 2nd-order RBJ biquad filters, multi-layer granular Foley, and 4 anti-repeat variations
## per footstep surface (grass, dirt lane, wooden bridge/pier, stone steps/plaza) with zero
## artificial sine boops on footsteps. Keeps MusicManager completely separate.

const AudioSettingsScript := preload("res://scripts/systems/audio_settings.gd")
const SAMPLE_RATE := 22050
const VOICE_POOL_SIZE := 8
const STEP_VARIATIONS := 4
const MUSIC_BRIDGE_COOLDOWN_MSEC := 2400

var focused := true
var _island: IslandBuilder
var _player: PlayerPostman
var _clock: RefCounted
var _airship_ctrl: Node

var _streams: Dictionary = {} # StringName -> AudioStreamWAV
var _step_banks: Dictionary = {} # StringName -> Array[AudioStreamWAV]
var _last_step_var: Dictionary = {} # StringName -> int

var _wind_player: AudioStreamPlayer
var _stream_player: AudioStreamPlayer
var _prop_player: AudioStreamPlayer
var _rain_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _voice_cursor := 0

var _wind_lin := 0.0
var _stream_lin := 0.0
var _prop_lin := 0.0
var _rain_lin := 0.0
var _prop_pitch := 0.90
var _wildlife_timer := 6.5
var _last_bridge_msec: int = -10000
var _rng := RandomNumberGenerator.new()

# Counters for deterministic automated verification
var played_counts: Dictionary = {}

# --- Lightweight 2nd-Order RBJ Biquad Filter ---
class Biquad:
	var b0 := 1.0
	var b1 := 0.0
	var b2 := 0.0
	var a1 := 0.0
	var a2 := 0.0
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0

	static func lowpass(fc: float, q: float = 0.707) -> Biquad:
		var f := Biquad.new()
		var w0 := TAU * clampf(fc, 25.0, float(SAMPLE_RATE) * 0.45) / float(SAMPLE_RATE)
		var cos_w := cos(w0)
		var alpha := sin(w0) / (2.0 * maxf(0.15, q))
		var a0 := 1.0 + alpha
		f.b0 = ((1.0 - cos_w) * 0.5) / a0
		f.b1 = (1.0 - cos_w) / a0
		f.b2 = f.b0
		f.a1 = (-2.0 * cos_w) / a0
		f.a2 = (1.0 - alpha) / a0
		return f

	static func bandpass(fc: float, q: float = 1.2) -> Biquad:
		var f := Biquad.new()
		var w0 := TAU * clampf(fc, 30.0, float(SAMPLE_RATE) * 0.45) / float(SAMPLE_RATE)
		var cos_w := cos(w0)
		var alpha := sin(w0) / (2.0 * maxf(0.15, q))
		var a0 := 1.0 + alpha
		f.b0 = alpha / a0
		f.b1 = 0.0
		f.b2 = -alpha / a0
		f.a1 = (-2.0 * cos_w) / a0
		f.a2 = (1.0 - alpha) / a0
		return f

	func tick(x: float) -> float:
		var y := b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		return y

# Cross-scene prewarmed procedural Foley cache (synthesized on a background Thread during TitleRoom)
static var _cached_streams: Dictionary = {}
static var _cached_step_banks: Dictionary = {}
static var _prewarm_thread: Thread = null
static var _prewarm_worker_node: Soundscape = null
static var _prewarm_done: bool = false

static func start_prewarm_async() -> void:
	if _prewarm_done or not _cached_streams.is_empty():
		_prewarm_done = true
		return
	if _prewarm_thread != null:
		return
	_prewarm_worker_node = Soundscape.new()
	_prewarm_worker_node._rng.seed = 20261215
	_prewarm_thread = Thread.new()
	var err := _prewarm_thread.start(_prewarm_worker_node._thread_build_cache)
	if err != OK:
		_prewarm_worker_node.free()
		_prewarm_worker_node = null
		_prewarm_thread = null

static func is_prewarm_ready() -> bool:
	if _prewarm_done or not _cached_streams.is_empty():
		return true
	if _prewarm_thread != null and not _prewarm_thread.is_alive():
		finish_prewarm_if_running()
		return true
	return false

static func finish_prewarm_if_running() -> void:
	if _prewarm_thread != null:
		_prewarm_thread.wait_to_finish()
		_prewarm_thread = null
	if _prewarm_worker_node != null:
		_cached_streams = _prewarm_worker_node._streams.duplicate()
		_cached_step_banks = _prewarm_worker_node._step_banks.duplicate()
		_prewarm_worker_node._streams.clear()
		_prewarm_worker_node._step_banks.clear()
		_prewarm_worker_node.free()
		_prewarm_worker_node = null
		_prewarm_done = true

static func clear_caches() -> void:
	finish_prewarm_if_running()
	_cached_streams.clear()
	_cached_step_banks.clear()
	_prewarm_done = false

func _thread_build_cache() -> void:
	_build_all_streams()

func setup(island: IslandBuilder, player: PlayerPostman, clock: RefCounted, airship_ctrl: Node) -> void:
	_island = island
	_player = player
	_clock = clock
	_airship_ctrl = airship_ctrl
	_rng.seed = 20261215
	finish_prewarm_if_running()
	if not _cached_streams.is_empty():
		_streams = _cached_streams.duplicate()
		_step_banks = _cached_step_banks.duplicate()
	else:
		_build_all_streams()
		_cached_streams = _streams.duplicate()
		_cached_step_banks = _step_banks.duplicate()
		_prewarm_done = true
	_build_players()

func set_focused(active: bool) -> void:
	focused = active
	for bed in [_wind_player, _stream_player, _prop_player, _rain_player]:
		if bed:
			bed.stream_paused = not active
	for v in _sfx_pool:
		if v and v.playing:
			v.stream_paused = not active

func _exit_tree() -> void:
	for bed in [_wind_player, _stream_player, _prop_player, _rain_player]:
		if is_instance_valid(bed):
			bed.stop()
	for v in _sfx_pool:
		if is_instance_valid(v):
			v.stop()

func update_world(delta: float, focus_pos: Vector3, flying: bool, location_id: StringName, ui_open: bool, rain_intensity: float = 0.0) -> void:
	if not focused or not _wind_player:
		return
	var dt := clampf(delta, 0.0, 0.1)
	var duck := 0.62 if ui_open else 1.0

	# 1. Sky breeze: gentle on sheltered islands, fuller on Windmill/Observatory and while flying fast
	var base_wind := 0.14
	if location_id in [&"windmill", &"lighthouse", &"observatory"]:
		base_wind = 0.22
	elif location_id == &"forest":
		base_wind = 0.11
	var flight_spd := absf(float(_airship_ctrl.speed)) if (flying and _airship_ctrl) else 0.0
	var alt_boost := clampf((focus_pos.y - 4.0) / 36.0, 0.0, 0.16)
	var target_wind := (base_wind + alt_boost + (clampf(flight_spd / 14.5, 0.0, 1.0) * 0.24 if flying else 0.0)) * duck
	_wind_lin = lerpf(_wind_lin, target_wind, minf(1.0, dt * 2.5))
	_wind_player.volume_linear = _wind_lin * db_to_linear(-10.5)
	_wind_player.pitch_scale = lerpf(0.92, 1.14, clampf(flight_spd / 15.0 + alt_boost * 2.0, 0.0, 1.0))

	# 2. Brook / waterfall / thermal springs proximity (with organic pitch warmth per water type)
	var water_info := _compute_water_proximity(focus_pos, location_id)
	var water_prox := float(water_info.x)
	var water_pitch := float(water_info.y)
	var target_stream := water_prox * (0.40 if flying else 1.0) * duck
	_stream_lin = lerpf(_stream_lin, target_stream, minf(1.0, dt * 3.0))
	_stream_player.volume_linear = _stream_lin * db_to_linear(-14.2)
	_stream_player.pitch_scale = lerpf(_stream_player.pitch_scale, water_pitch, minf(1.0, dt * 2.5))

	# 3. Cloud Airship warm twin-propeller hum (active while flying / docking)
	var target_prop := 0.0
	var target_pitch := 0.86
	if flying and _airship_ctrl:
		var spd_ratio := clampf(flight_spd / 14.5, 0.0, 1.0)
		var docking: bool = not _airship_ctrl.is_controlling_airship()
		target_prop = (0.28 if docking else lerpf(0.42, 0.78, spd_ratio)) * duck
		target_pitch = 0.84 if docking else lerpf(0.88, 1.18, spd_ratio)
	_prop_lin = lerpf(_prop_lin, target_prop, minf(1.0, dt * 3.2))
	_prop_pitch = lerpf(_prop_pitch, target_pitch, minf(1.0, dt * 3.5))
	_prop_player.volume_linear = _prop_lin * db_to_linear(-13.0)
	_prop_player.pitch_scale = _prop_pitch

	# 3b. Gentle early-summer drizzle rain patter bed
	if _rain_player:
		var target_rain := clampf(rain_intensity, 0.0, 1.0) * (0.68 if flying else 1.0) * duck
		_rain_lin = lerpf(_rain_lin, target_rain, minf(1.0, dt * 2.8))
		_rain_player.volume_linear = _rain_lin * db_to_linear(-12.2)
		_rain_player.pitch_scale = 1.04 if flying else 0.98

	# 4. Sparse, soothing period-aware wildlife accents (seagulls / songbirds / night crickets)
	if not ui_open and _clock and not _clock.paused:
		_wildlife_timer -= dt
		if _wildlife_timer <= 0.0:
			_wildlife_timer = _rng.randf_range(9.5, 17.5)
			var period := int(_clock.period)
			if period >= 2:
				if not flying:
					play_sfx(&"cricket", -23.0, _rng.randf_range(0.96, 1.04))
			elif location_id in [&"forest", &"terraces"] and not flying:
				play_sfx(&"bird", -19.0, _rng.randf_range(0.92, 1.12))
			else:
				play_sfx(&"seagull", -19.5, _rng.randf_range(0.90, 1.08))

func detect_surface(pos: Vector3, location_id: StringName) -> StringName:
	if _island:
		# Check West Pier & outer island jetties first (wooden planks)
		if _island.archipelago:
			for d in _island.archipelago.get_docks():
				var pier_p: Vector3 = d.get("pier_pos", Vector3.ZERO)
				if pos.distance_to(pier_p) <= 4.3:
					return &"wood"
		if location_id == &"meadow":
			if pos.x < -10.5 and absf(pos.z - 0.2) < 2.3:
				return &"wood"
			var stream_x := _island._stream_center_x(pos.z)
			if absf(pos.x - stream_x) < 2.3 and absf(pos.z - 0.3) < 1.8:
				return &"wood"
			if pos.distance_to(_island.doorstep) <= 1.5:
				return &"stone"
			if _island._path_weight(pos.x, pos.z) > 0.42:
				return &"dirt"
		if pos.x < -5.8 and pos.z < -2.2 and pos.z > -18.5:
			return &"wood"
		if pos.x > 13.8 and pos.x < 23.5 and pos.z > 2.0 and pos.z < 9.0:
			return &"wood"
	if location_id == &"forest" and pos.y > 4.2:
		return &"wood"
	if location_id in [&"observatory", &"hotspring"]:
		return &"stone"
	if location_id in [&"lighthouse", &"terraces"] and _island and _island.archipelago:
		var ArchData := preload("res://scripts/world/archipelago_data.gd")
		for spec in ArchData.OUTER_ISLANDS:
			if spec["id"] == location_id:
				var local := pos - (spec["center"] as Vector3)
				if location_id == &"terraces" and absf(local.z - 11.4) < 2.2 and absf(local.x - 10.9) < 3.6:
					return &"wood"
				if ArchData.outer_path_weight(spec, local.x, local.z) > 0.42:
					return &"dirt"
				break
	return &"grass"

# --- Public Interactive SFX Triggers ---

func play_footstep(surface: StringName, running: bool = false) -> void:
	if not focused or _sfx_pool.is_empty():
		return
	var surf := surface if _step_banks.has(surface) else &"grass"
	var bank: Array = _step_banks[surf]
	if bank.is_empty():
		return
	# Anti-repeat variation cycling so back-to-back footsteps never sound mechanical
	var prev := int(_last_step_var.get(surf, -1))
	var idx := _rng.randi_range(0, bank.size() - 1)
	if bank.size() > 1 and idx == prev:
		idx = (idx + 1 + _rng.randi_range(0, bank.size() - 2)) % bank.size()
	_last_step_var[surf] = idx

	var base_db := -18.8 if running else -23.0
	if surf == &"wood":
		base_db += 0.8
	elif surf == &"stone":
		base_db -= 0.4
	var db := base_db + _rng.randf_range(-1.2, 1.0)
	var pitch := _rng.randf_range(0.95, 1.06) * (1.04 if running else 0.98)

	var voice := _sfx_pool[_voice_cursor % _sfx_pool.size()]
	_voice_cursor += 1
	voice.stop()
	voice.stream = bank[idx]
	voice.volume_db = db
	voice.pitch_scale = pitch
	voice.stream_paused = false
	voice.play()

	var stat_key := StringName("step_" + String(surf))
	played_counts[stat_key] = int(played_counts.get(stat_key, 0)) + 1

func play_jump() -> void:
	play_sfx(&"jump", -19.0, _rng.randf_range(0.96, 1.05))

func play_land(surface: StringName, impact: float = 0.6) -> void:
	var surf := surface if _step_banks.has(surface) else &"grass"
	var bank: Array = _step_banks[surf]
	if not focused or bank.is_empty() or _sfx_pool.is_empty():
		return
	var idx := _rng.randi_range(0, bank.size() - 1)
	var db := lerpf(-20.0, -15.5, clampf(impact, 0.0, 1.0))
	var voice := _sfx_pool[_voice_cursor % _sfx_pool.size()]
	_voice_cursor += 1
	voice.stop()
	voice.stream = bank[idx]
	voice.volume_db = db
	voice.pitch_scale = _rng.randf_range(0.80, 0.88)
	voice.stream_paused = false
	voice.play()
	var stat_key := StringName("step_" + String(surf))
	played_counts[stat_key] = int(played_counts.get(stat_key, 0)) + 1

func play_paper_open() -> void:
	play_sfx(&"paper_open", -11.5, _rng.randf_range(0.97, 1.03))

func play_paper_close() -> void:
	play_sfx(&"paper_close", -13.0, _rng.randf_range(0.97, 1.03))

func play_postmark_stamp() -> void:
	play_sfx(&"postmark", -9.5, 1.0)

func play_book_open() -> void:
	play_sfx(&"book_open", -12.0, 1.0)

func play_page_flip() -> void:
	play_sfx(&"page_flip", -13.5, _rng.randf_range(0.95, 1.06))

func play_book_close() -> void:
	play_sfx(&"paper_close", -13.5, 0.90)

func play_mail_pickup() -> void:
	play_sfx(&"mail_pickup", -10.5, 1.0)

func play_ui_tick() -> void:
	play_sfx(&"ui_tick", -15.0, _rng.randf_range(0.98, 1.04))

func play_dialogue_open() -> void:
	play_sfx(&"dialogue_open", -13.0, _rng.randf_range(0.96, 1.04))

func play_dialogue_close() -> void:
	play_sfx(&"ui_tick", -16.5, 0.88)

func play_airship_board() -> void:
	play_sfx(&"airship_board", -10.5, 1.0)

func play_airship_dock() -> void:
	play_sfx(&"airship_dock", -10.5, 1.0)

func on_music_transition(from_track: StringName, to_track: StringName) -> void:
	if not focused or from_track == &"" or to_track == &"" or from_track == to_track:
		return
	if AudioSettingsScript.music_volume <= 0.005 or AudioSettingsScript.sfx_volume <= 0.005:
		return
	var now := Time.get_ticks_msec()
	if now - _last_bridge_msec < MUSIC_BRIDGE_COOLDOWN_MSEC:
		return
	_last_bridge_msec = now
	var pitch := 1.0
	match to_track:
		&"morning":
			pitch = 1.00
		&"daytime":
			pitch = 1.06
		&"dusk":
			pitch = 0.94
		&"night":
			pitch = 0.89
	play_sfx(&"music_bridge", -20.5, pitch)

func play_sfx(key: StringName, volume_db: float = -12.0, pitch: float = 1.0) -> bool:
	if not focused or not _streams.has(key) or _sfx_pool.is_empty():
		return false
	var voice := _sfx_pool[_voice_cursor % _sfx_pool.size()]
	_voice_cursor += 1
	voice.stop()
	voice.stream = _streams[key]
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	voice.stream_paused = false
	voice.play()
	played_counts[key] = int(played_counts.get(key, 0)) + 1
	return true

func get_ambient_levels() -> Dictionary:
	return {
		"wind": _wind_lin,
		"stream": _stream_lin,
		"propeller": _prop_lin,
		"rain": _rain_lin,
	}

# --- Ambient Proximity Math ---

func _compute_water_proximity(pos: Vector3, location_id: StringName) -> Vector2:
	# Returns Vector2(proximity [0..1], pitch_scale) for natural spatial falloff & water character
	if location_id == &"meadow" and _island:
		var zc := clampf(pos.z, -14.6, 6.4)
		var sx := _island._stream_center_x(zc)
		var d_stream := Vector2(pos.x - sx, pos.z - zc).length()
		var mouth_x := _island._stream_center_x(6.24) - 0.55
		var d_fall := Vector2(pos.x - mouth_x, pos.z - 6.55).length()
		var p_stream := 1.0 - smoothstep(1.8, 12.2, d_stream)
		var p_fall := (1.0 - smoothstep(2.6, 15.5, d_fall)) * 1.08
		var prox := clampf(maxf(p_stream * 0.76, p_fall), 0.0, 1.0)
		var fall_share := clampf(p_fall / maxf(p_stream * 0.76 + p_fall, 0.001), 0.0, 1.0)
		var pitch := lerpf(1.01, 0.91, fall_share)
		return Vector2(prox, pitch)
	if location_id == &"hotspring":
		var hs_local := Vector2(pos.x - 168.0, pos.z - 132.0)
		var min_d := 99.0
		for pool: Vector3 in [Vector3(-4.0, -5.0, 4.5), Vector3(5.5, 1.5, 5.3), Vector3(10.0, 10.0, 4.3)]:
			min_d = minf(min_d, maxf(0.0, hs_local.distance_to(Vector2(pool.x, pool.y)) - pool.z))
		var prox := lerpf(0.12, 0.68, 1.0 - smoothstep(1.2, 17.0, min_d))
		return Vector2(prox, 0.85)
	if location_id == &"terraces":
		var tr_local := Vector2(pos.x + 56.0, pos.z + 182.0)
		var d_wheel := tr_local.distance_to(Vector2(-12.0, 2.0))
		var d_sluice := tr_local.distance_to(Vector2(10.5, 11.2))
		var d_water := minf(d_wheel, d_sluice)
		var prox := lerpf(0.08, 0.56, 1.0 - smoothstep(2.0, 19.0, d_water))
		return Vector2(prox, 0.95)
	if location_id == &"forest":
		return Vector2(0.14, 0.92)
	return Vector2(0.0, 1.0)

# --- Player Setup & High-Craft Procedural Foley Synthesis ---

func _build_players() -> void:
	AudioSettingsScript.ensure_buses()
	_wind_player = _make_bed_player("WindBed", _streams[&"wind_bed"])
	_stream_player = _make_bed_player("StreamBed", _streams[&"stream_bed"])
	_prop_player = _make_bed_player("PropellerBed", _streams[&"propeller_bed"])
	_rain_player = _make_bed_player("RainBed", _streams[&"rain_bed"])
	for i in VOICE_POOL_SIZE:
		var v := AudioStreamPlayer.new()
		v.name = "SfxVoice%d" % i
		v.bus = AudioSettingsScript.BUS_SFX
		add_child(v)
		_sfx_pool.append(v)

func _make_bed_player(node_name: String, wav: AudioStreamWAV) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = AudioSettingsScript.BUS_SFX
	p.stream = wav
	p.volume_linear = 0.0
	add_child(p)
	p.play()
	p.stream_paused = not focused
	return p

func _build_all_streams() -> void:
	_streams[&"wind_bed"] = _synth_wind_loop(3.2)
	_streams[&"stream_bed"] = _synth_stream_loop(5.4)
	_streams[&"propeller_bed"] = _synth_propeller_loop(1.6)
	_streams[&"rain_bed"] = _synth_rain_loop(3.0)

	# 4 distinct organic Foley variations per surface (zero artificial sine boops!)
	var grass_bank: Array[AudioStreamWAV] = []
	var dirt_bank: Array[AudioStreamWAV] = []
	var wood_bank: Array[AudioStreamWAV] = []
	var stone_bank: Array[AudioStreamWAV] = []
	for v in STEP_VARIATIONS:
		grass_bank.append(_synth_footstep_grass(v))
		dirt_bank.append(_synth_footstep_dirt(v))
		wood_bank.append(_synth_footstep_wood(v))
		stone_bank.append(_synth_footstep_stone(v))
	_step_banks[&"grass"] = grass_bank
	_step_banks[&"dirt"] = dirt_bank
	_step_banks[&"wood"] = wood_bank
	_step_banks[&"stone"] = stone_bank
	_streams[&"step_grass"] = grass_bank[0]
	_streams[&"step_dirt"] = dirt_bank[0]
	_streams[&"step_wood"] = wood_bank[0]
	_streams[&"step_stone"] = stone_bank[0]

	_streams[&"jump"] = _synth_jump()
	_streams[&"paper_open"] = _synth_paper(true)
	_streams[&"paper_close"] = _synth_paper(false)
	_streams[&"postmark"] = _synth_postmark()
	_streams[&"book_open"] = _synth_book_open()
	_streams[&"page_flip"] = _synth_page_flip()
	_streams[&"mail_pickup"] = _synth_mail_pickup()
	_streams[&"ui_tick"] = _synth_ui_tick()
	_streams[&"dialogue_open"] = _synth_dialogue_open()
	_streams[&"airship_board"] = _synth_airship_board()
	_streams[&"airship_dock"] = _synth_airship_dock()
	_streams[&"seagull"] = _synth_seagull()
	_streams[&"bird"] = _synth_bird()
	_streams[&"cricket"] = _synth_cricket()
	_streams[&"music_bridge"] = _synth_music_bridge()

func _normalize_and_fade(samples: PackedFloat32Array, target_peak: float = 0.65) -> PackedFloat32Array:
	var n := samples.size()
	if n == 0:
		return samples
	# Remove any DC offset, apply click-free 3ms fade-in/fade-out, and normalize cleanly
	var mean := 0.0
	for i in n:
		mean += samples[i]
	mean /= float(n)
	var peak := 0.0001
	for i in n:
		samples[i] -= mean
		peak = maxf(peak, absf(samples[i]))
	var gain := target_peak / peak
	var edge := mini(66, n / 4)
	for i in n:
		var env := 1.0
		if i < edge:
			env = float(i) / float(edge)
		elif i >= n - edge:
			env = float(n - 1 - i) / float(edge)
		samples[i] *= gain * env
	return samples

func _pack_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n := samples.size()
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v := int(round(clampf(samples[i], -0.98, 0.98) * 32767.0))
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav

func _pack_stereo_wav(left: PackedFloat32Array, right: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n := mini(left.size(), right.size())
	var data := PackedByteArray()
	data.resize(n * 4)
	for i in n:
		var vl := int(round(clampf(left[i], -0.98, 0.98) * 32767.0))
		var vr := int(round(clampf(right[i], -0.98, 0.98) * 32767.0))
		data[i * 4] = vl & 0xFF
		data[i * 4 + 1] = (vl >> 8) & 0xFF
		data[i * 4 + 2] = vr & 0xFF
		data[i * 4 + 3] = (vr >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = true
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav

func _make_seamless_loop(raw: PackedFloat32Array, xfade_samples: int) -> PackedFloat32Array:
	var n := raw.size() - xfade_samples
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = raw[i]
	for i in xfade_samples:
		var u := float(i) / float(xfade_samples)
		out[i] = raw[i] * sin(u * PI * 0.5) + raw[n + i] * cos(u * PI * 0.5)
	return out

func _synth_rain_loop(dur: float) -> AudioStreamWAV:
	# Soft soothing early-summer drizzle on leaves & eaves: warm pink-like low/mid wash + gentle random water droplets
	var xfade := int(SAMPLE_RATE * 0.40)
	var n := int(SAMPLE_RATE * dur) + xfade
	var raw := PackedFloat32Array()
	raw.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091

	var foliage_lp := Biquad.lowpass(1250.0, 0.65)
	var warm_bp := Biquad.bandpass(620.0, 0.85)
	var mist_bp := Biquad.bandpass(2850.0, 1.05)

	# Pre-scatter delicate organic raindrop plinks on leaves/puddles
	var drops: Array[Vector3] = [] # x = sample_idx, y = freq_hz, z = amp
	var drop_count := int(dur * 28.0)
	for _d in drop_count:
		drops.append(Vector3(
			float(rng.randi_range(0, n - 1)),
			rng.randf_range(950.0, 2350.0),
			rng.randf_range(0.035, 0.085)
		))

	var b0 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	for i in n:
		var white := rng.randf_range(-1.0, 1.0)
		b0 = 0.992 * b0 + white * 0.085
		b1 = 0.960 * b1 + white * 0.195
		b2 = 0.820 * b2 + white * 0.340
		var pink := (b0 + b1 + b2) * 0.55
		var t := float(i) / float(SAMPLE_RATE)
		var gust := 0.88 + 0.12 * sin(TAU * t / dur)
		var wash := foliage_lp.tick(pink) * 0.42 + warm_bp.tick(pink) * 0.34 + mist_bp.tick(white) * 0.14
		raw[i] = wash * gust

	# Add soft damped raindrop ticks onto the loop
	var drop_len := int(SAMPLE_RATE * 0.018)
	for d in drops:
		var start_i := int(d.x)
		var freq := d.y
		var amp := d.z
		for k in drop_len:
			var idx := start_i + k
			if idx >= n:
				break
			var kt := float(k) / float(SAMPLE_RATE)
			var env := exp(-kt * 210.0) * sin(minf(1.0, kt * 650.0) * PI * 0.5)
			raw[idx] += sin(TAU * freq * kt * (1.0 + kt * 18.0)) * env * amp

	return _pack_wav(_make_seamless_loop(raw, xfade), true)

# --- Organic Multi-Layer Foley Footsteps (Zero Pure Sine Tones!) ---

func _synth_footstep_grass(variant: int) -> AudioStreamWAV:
	# Soft leather boot sinking into lush grass: warm pillowy turf cushion + delicate grass-blade whisper
	var dur := 0.145
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4101 + variant * 137

	var earth_lp := Biquad.lowpass(135.0 + float(variant) * 10.0, 0.68)
	var turf_lp := Biquad.lowpass(330.0 + float(variant) * 18.0, 0.72)
	var blade_bp := Biquad.bandpass(3500.0 + float(variant) * 260.0, 1.15)
	var soft_bp := Biquad.bandpass(1850.0 + float(variant) * 130.0, 1.30)

	var grains: Array[Vector2] = []
	for _g in 6:
		grains.append(Vector2(rng.randf_range(0.010, 0.088), rng.randf_range(0.015, 0.030)))

	var toe_offset := rng.randf_range(0.056, 0.068)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var w1 := rng.randf_range(-1.0, 1.0)
		var w2 := rng.randf_range(-1.0, 1.0)

		var heel_env := exp(-t * 34.0) * smoothstep(0.0, 0.012, t)
		var toe_t := t - toe_offset
		var toe_env := exp(-toe_t * 42.0) * smoothstep(0.0, 0.010, toe_t) * 0.42 if toe_t > 0.0 else 0.0
		var earth := earth_lp.tick(w1) * (heel_env + toe_env) * 14.0 + turf_lp.tick(w2) * heel_env * 2.8

		var rustle_env := 0.22 * sin(minf(1.0, t / 0.115) * PI)
		for g in grains:
			var dt := t - g.x
			if dt > 0.0 and dt < g.y:
				rustle_env += sin((dt / g.y) * PI) * 0.36
		if toe_t > 0.0 and toe_t < 0.060:
			rustle_env += sin((toe_t / 0.060) * PI) * 0.30

		var blades := (blade_bp.tick(w2) * 0.68 + soft_bp.tick(w1) * 0.32) * rustle_env * 0.28
		out[i] = earth + blades
	return _pack_wav(_normalize_and_fade(out, 0.62))

func _synth_footstep_dirt(variant: int) -> AudioStreamWAV:
	# Warm country dirt lane: compacted earth settle + delicate sandy grain crunch
	var dur := 0.140
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4201 + variant * 173

	var earth_lp := Biquad.lowpass(160.0 + float(variant) * 12.0, 0.70)
	var dirt_bp := Biquad.bandpass(370.0 + float(variant) * 26.0, 1.1)
	var sand_lo := Biquad.bandpass(1700.0 + float(variant) * 120.0, 1.7)
	var sand_hi := Biquad.bandpass(3100.0 + float(variant) * 200.0, 1.9)

	var grains: Array[Vector3] = []
	for _g in 10:
		grains.append(Vector3(
			rng.randf_range(0.008, 0.095),
			rng.randf_range(0.006, 0.014),
			rng.randf_range(0.45, 1.0)
		))

	var toe_offset := rng.randf_range(0.050, 0.062)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var w1 := rng.randf_range(-1.0, 1.0)
		var w2 := rng.randf_range(-1.0, 1.0)

		var heel_env := exp(-t * 40.0) * smoothstep(0.0, 0.008, t)
		var toe_t := t - toe_offset
		var toe_env := exp(-toe_t * 46.0) * smoothstep(0.0, 0.009, toe_t) * 0.45 if toe_t > 0.0 else 0.0
		var earth := earth_lp.tick(w1) * (heel_env + toe_env) * 12.5 + dirt_bp.tick(w2) * heel_env * 2.2

		var grit_env := 0.14 * exp(-t * 22.0) * smoothstep(0.0, 0.010, t)
		for g in grains:
			var dt := t - g.x
			if dt > 0.0 and dt < g.y:
				grit_env += sin((dt / g.y) * PI) * g.z * 0.42
		var grit := (sand_lo.tick(w2) * 0.55 + sand_hi.tick(w1) * 0.45) * grit_env * 0.44
		out[i] = earth + grit
	return _pack_wav(_normalize_and_fade(out, 0.62))

func _synth_footstep_wood(variant: int) -> AudioStreamWAV:
	# Rustic timber bridge/pier plank: heavily damped noise-excited board cavity (NO xylophone sine ring!)
	var dur := 0.130
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4301 + variant * 199

	var board_freqs := [126.0, 144.0, 134.0, 156.0]
	var f1: float = board_freqs[variant % board_freqs.size()]
	var mode1 := Biquad.bandpass(f1, 3.2)
	var mode2 := Biquad.bandpass(f1 * 2.18, 2.8)
	var sole_bp := Biquad.bandpass(1350.0 + float(variant) * 140.0, 1.4)

	var toe_offset := rng.randf_range(0.044, 0.056)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var w1 := rng.randf_range(-1.0, 1.0)
		var w2 := rng.randf_range(-1.0, 1.0)

		var heel_imp := exp(-t * 92.0) * smoothstep(0.0, 0.003, t)
		var toe_t := t - toe_offset
		var toe_imp := exp(-toe_t * 100.0) * smoothstep(0.0, 0.004, toe_t) * 0.45 if toe_t > 0.0 else 0.0
		var excite := w1 * (heel_imp + toe_imp)

		var cavity := mode1.tick(excite) * 10.5 + mode2.tick(excite) * 3.2
		var scuff_env := exp(-t * 50.0) * smoothstep(0.0, 0.005, t) * 0.35 + (exp(-toe_t * 55.0) * 0.22 if toe_t > 0.0 else 0.0)
		var sole := sole_bp.tick(w2) * scuff_env * 0.28
		out[i] = cavity + sole
	return _pack_wav(_normalize_and_fade(out, 0.64))

func _synth_footstep_stone(variant: int) -> AudioStreamWAV:
	# Soft-soled boot on smooth cobblestone/marble: crisp short leather tap + warm stone body (NO high ping!)
	var dur := 0.115
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401 + variant * 211

	var body_bp := Biquad.bandpass(215.0 + float(variant) * 22.0, 1.9)
	var heel_bp := Biquad.bandpass(980.0 + float(variant) * 95.0, 1.5)
	var grit_bp := Biquad.bandpass(2500.0 + float(variant) * 180.0, 1.5)

	var toe_offset := rng.randf_range(0.042, 0.052)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var w1 := rng.randf_range(-1.0, 1.0)
		var w2 := rng.randf_range(-1.0, 1.0)

		var heel_imp := exp(-t * 120.0) * smoothstep(0.0, 0.0025, t)
		var toe_t := t - toe_offset
		var toe_imp := exp(-toe_t * 108.0) * smoothstep(0.0, 0.0035, toe_t) * 0.48 if toe_t > 0.0 else 0.0
		var imp := heel_imp + toe_imp

		var stone_body := body_bp.tick(w1 * imp) * 8.5
		var leather_tap := heel_bp.tick(w2 * imp) * 1.35
		var micro_grit := grit_bp.tick(w1) * (exp(-t * 70.0) * 0.22 + (exp(-toe_t * 72.0) * 0.14 if toe_t > 0.0 else 0.0))
		out[i] = stone_body + leather_tap + micro_grit
	return _pack_wav(_normalize_and_fade(out, 0.60))

func _synth_jump() -> AudioStreamWAV:
	# Soft coat/satchel cloth whoosh + subtle sole spring (no synth pitch-zap!)
	var dur := 0.17
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var cloth_bp := Biquad.bandpass(950.0, 0.9)
	var low_lp := Biquad.lowpass(160.0, 0.7)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var w := rng.randf_range(-1.0, 1.0)
		var cloth := cloth_bp.tick(w) * sin(u * PI) * (1.0 - u * 0.3)
		var push := low_lp.tick(w) * exp(-t * 32.0) * smoothstep(0.0, 0.010, t) * 1.8
		out[i] = cloth * 0.75 + push
	return _pack_wav(_normalize_and_fade(out, 0.58))

# --- Ambient Beds & Ceremonial / UI SFX ---

func _synth_wind_loop(dur: float) -> AudioStreamWAV:
	var xfade := int(SAMPLE_RATE * 0.45)
	var total := int(SAMPLE_RATE * dur) + xfade
	var raw := PackedFloat32Array()
	raw.resize(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = 101
	var lp1 := 0.0
	var lp2 := 0.0
	var lp3 := 0.0
	for i in total:
		var t := float(i) / float(SAMPLE_RATE)
		var n := rng.randf_range(-1.0, 1.0)
		var gust := 0.045 + 0.028 * sin(TAU * t / dur) + 0.014 * sin(TAU * 2.0 * t / dur + 0.9)
		lp1 += (n - lp1) * gust
		lp2 += (lp1 - lp2) * 0.08
		lp3 += (lp2 - lp3) * 0.14
		var swell := 0.78 + 0.22 * sin(TAU * t / dur + 0.4)
		raw[i] = lp3 * 2.6 * swell
	return _pack_wav(_make_seamless_loop(raw, xfade), true)

func _synth_stream_loop(dur: float) -> AudioStreamWAV:
	# Physically-inspired natural stereo mountain brook (zero FM sine warble, zero periodic LFO pumping).
	# Blends:
	#   1. Warm riverbed flow body (pink-brown lowpass 240 Hz)
	#   2. Decorrelated stone-tumbling mid-currents (520 Hz & 1050 Hz biquads modulated by organic noise envelopes)
	#   3. Restrained sunlit surface lap (2150 Hz soft shimmer, never harsh TV-static hiss)
	#   4. Physically modeled Minnaert micro-bubbles (short rising-pitch damped resonances, soft-lowpassed into the stream)
	var xfade := int(SAMPLE_RATE * 0.55)
	var loop_n := int(SAMPLE_RATE * dur)
	var total := loop_n + xfade
	var raw_l := PackedFloat32Array()
	var raw_r := PackedFloat32Array()
	raw_l.resize(total)
	raw_r.resize(total)

	var rng := RandomNumberGenerator.new()
	rng.seed = 20260719

	# Decorrelated stereo biquad filter banks (bandpassed from ~140 Hz upward so zero muddy sub-bass rumble)
	var body_bp_l := Biquad.bandpass(265.0, 0.62)
	var body_bp_r := Biquad.bandpass(285.0, 0.62)
	var mid1_bp_l := Biquad.bandpass(610.0, 0.68)
	var mid1_bp_r := Biquad.bandpass(660.0, 0.68)
	var mid2_bp_l := Biquad.bandpass(1320.0, 0.72)
	var mid2_bp_r := Biquad.bandpass(1430.0, 0.72)
	var lap_bp_l := Biquad.bandpass(2820.0, 0.76)
	var lap_bp_r := Biquad.bandpass(3040.0, 0.76)
	var air_bp_l := Biquad.bandpass(4650.0, 0.85)
	var air_bp_r := Biquad.bandpass(4950.0, 0.85)
	var master_lp_l := Biquad.lowpass(6200.0, 0.64)
	var master_lp_r := Biquad.lowpass(6200.0, 0.64)

	# 3-stage pink noise states per channel + slow aperiodic turbulence envelopes
	var p0_l := 0.0; var p1_l := 0.0; var p2_l := 0.0
	var p0_r := 0.0; var p1_r := 0.0; var p2_r := 0.0
	var env_a_l := 0.0; var env_b_l := 0.0
	var env_a_r := 0.0; var env_b_r := 0.0

	for i in total:
		var wl := rng.randf_range(-1.0, 1.0)
		var wr := rng.randf_range(-1.0, 1.0)

		p0_l = 0.992 * p0_l + wl * 0.080
		p1_l = 0.955 * p1_l + wl * 0.200
		p2_l = 0.800 * p2_l + wl * 0.360
		var pink_l := (p0_l + p1_l + p2_l) * 0.56

		p0_r = 0.992 * p0_r + wr * 0.080
		p1_r = 0.955 * p1_r + wr * 0.200
		p2_r = 0.800 * p2_r + wr * 0.360
		var pink_r := (p0_r + p1_r + p2_r) * 0.56

		# Slow organic noise-driven turbulence (completely aperiodic, no washing-machine rhythm)
		env_a_l += (wl - env_a_l) * 0.00045
		env_b_l += (wr - env_b_l) * 0.00125
		env_a_r += (wr - env_a_r) * 0.00045
		env_b_r += (wl - env_b_r) * 0.00125

		var swell_l := clampf(1.0 + env_a_l * 3.6, 0.84, 1.18)
		var ripple_l := clampf(1.0 + env_b_l * 5.2, 0.72, 1.30)
		var swell_r := clampf(1.0 + env_a_r * 3.6, 0.84, 1.18)
		var ripple_r := clampf(1.0 + env_b_r * 5.2, 0.72, 1.30)

		var flow_l := body_bp_l.tick(pink_l) * 0.28 * swell_l \
			+ mid1_bp_l.tick(pink_l) * 0.60 * swell_l \
			+ mid2_bp_l.tick(pink_l) * 0.72 * ripple_l \
			+ lap_bp_l.tick(wl) * 0.34 * (2.0 - ripple_l) \
			+ air_bp_l.tick(wl) * 0.12 * ripple_l
		var flow_r := body_bp_r.tick(pink_r) * 0.28 * swell_r \
			+ mid1_bp_r.tick(pink_r) * 0.60 * swell_r \
			+ mid2_bp_r.tick(pink_r) * 0.72 * ripple_r \
			+ lap_bp_r.tick(wr) * 0.34 * (2.0 - ripple_r) \
			+ air_bp_r.tick(wr) * 0.12 * ripple_r

		raw_l[i] = flow_l
		raw_r[i] = flow_r

	# Equal-power seamless loop wrap on continuous flow layers first
	var loop_l := _make_seamless_loop(raw_l, xfade)
	var loop_r := _make_seamless_loop(raw_r, xfade)

	# Physically modeled Minnaert micro-bubbles (circularly wrapped into loop_l / loop_r so zero seam)
	var bub_l := PackedFloat32Array()
	var bub_r := PackedFloat32Array()
	bub_l.resize(loop_n)
	bub_r.resize(loop_n)
	var bubble_count := int(dur * 42.0)
	for _b in bubble_count:
		var start_i := rng.randi_range(0, loop_n - 1)
		# Natural brook bubble band (560..2450 Hz) with gentle upward Minnaert chirp
		var u_freq := rng.randf()
		var f0 := lerpf(560.0, 2450.0, u_freq * u_freq)
		var damp := 48.0 + 0.058 * f0
		var chirp := rng.randf_range(0.08, 0.14)
		var amp := rng.randf_range(0.016, 0.048) * lerpf(1.12, 0.72, u_freq)
		var pan := rng.randf_range(0.10, 0.90)
		var gl := cos(pan * PI * 0.5) * amp
		var gr := sin(pan * PI * 0.5) * amp
		var blen := mini(int(SAMPLE_RATE * (4.4 / damp)), int(SAMPLE_RATE * 0.048))
		var phase := 0.0
		for k in blen:
			var kt := float(k) / float(SAMPLE_RATE)
			var inst_f := f0 * (1.0 + chirp * damp * kt)
			phase += TAU * inst_f / float(SAMPLE_RATE)
			var attack := smoothstep(0.0, 0.0025, kt)
			var env := attack * exp(-damp * kt)
			var s := sin(phase) * env
			var idx := (start_i + k) % loop_n
			bub_l[idx] += s * gl
			bub_r[idx] += s * gr

	# Softly filter & blend bubbles into the water body with natural open stereo width (82% own + 18% cross)
	var bub_lp_l := Biquad.lowpass(3400.0, 0.70)
	var bub_lp_r := Biquad.lowpass(3400.0, 0.70)
	for k in range(maxi(0, loop_n - 512), loop_n):
		var wb_l := bub_lp_l.tick(bub_l[k])
		var wb_r := bub_lp_r.tick(bub_r[k])
		master_lp_l.tick(loop_l[k] + wb_l * 0.68)
		master_lp_r.tick(loop_r[k] + wb_r * 0.68)

	var out_l := PackedFloat32Array()
	var out_r := PackedFloat32Array()
	out_l.resize(loop_n)
	out_r.resize(loop_n)
	var mean_l := 0.0
	var mean_r := 0.0
	for i in loop_n:
		var bl := bub_lp_l.tick(bub_l[i])
		var br := bub_lp_r.tick(bub_r[i])
		var ml := master_lp_l.tick(loop_l[i] + bl * 0.68)
		var mr := master_lp_r.tick(loop_r[i] + br * 0.68)
		var sl := ml * 0.82 + mr * 0.18
		var sr := mr * 0.82 + ml * 0.18
		out_l[i] = sl
		out_r[i] = sr
		mean_l += sl
		mean_r += sr
	mean_l /= float(loop_n)
	mean_r /= float(loop_n)

	var peak := 0.0001
	for i in loop_n:
		out_l[i] -= mean_l
		out_r[i] -= mean_r
		peak = maxf(peak, maxf(absf(out_l[i]), absf(out_r[i])))

	var gain := 0.56 / peak
	for i in loop_n:
		out_l[i] *= gain
		out_r[i] *= gain
	return _pack_stereo_wav(out_l, out_r, true)

func _synth_propeller_loop(dur: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	var lp := 0.0
	var blade_hz := roundf(18.0 * dur) / dur
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var pulse := 0.55 + 0.45 * sin(TAU * blade_hz * t)
		var body := sin(TAU * blade_hz * 2.0 * t) * 0.24 + sin(TAU * blade_hz * 3.0 * t) * 0.12 + sin(TAU * blade_hz * 4.0 * t) * 0.06
		var air := rng.randf_range(-1.0, 1.0)
		lp += (air - lp) * 0.075
		out[i] = (body * (0.75 + 0.25 * pulse) + lp * 0.85 * pulse) * 0.58
	return _pack_wav(out, true)

func _synth_paper(opening: bool) -> AudioStreamWAV:
	var dur := 0.24 if opening else 0.19
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 501 if opening else 502
	var bp := Biquad.bandpass(2800.0 if opening else 2100.0, 0.95)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var env := sin(u * PI) * (1.0 - u * 0.35)
		var rustle := bp.tick(rng.randf_range(-1.0, 1.0)) * env
		out[i] = rustle
	return _pack_wav(_normalize_and_fade(out, 0.58))

func _synth_postmark() -> AudioStreamWAV:
	var dur := 0.72
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 503
	var desk_bp := Biquad.bandpass(115.0, 2.2)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var thump_env := exp(-t * 36.0) * smoothstep(0.0, 0.004, t)
		var thump := desk_bp.tick(rng.randf_range(-1.0, 1.0) * thump_env) * 2.6 + sin(TAU * 86.0 * t) * exp(-t * 32.0) * 0.45
		var notes := [523.25, 659.25, 783.99]
		var chime := 0.0
		for ni in 3:
			var t0 := 0.095 + float(ni) * 0.085
			if t >= t0:
				var dt: float = t - t0
				var e := exp(-dt * 5.8) * smoothstep(0.0, 0.008, dt)
				var f: float = notes[ni]
				chime += (sin(TAU * f * dt) * 0.42 + sin(TAU * f * 2.0 * dt) * 0.10) * e
		out[i] = thump * 0.56 + chime * 0.44
	return _pack_wav(out)

func _synth_book_open() -> AudioStreamWAV:
	var dur := 0.25
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 504
	var leather_bp := Biquad.bandpass(1250.0, 0.85)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		out[i] = leather_bp.tick(rng.randf_range(-1.0, 1.0)) * sin(u * PI)
	return _pack_wav(_normalize_and_fade(out, 0.54))

func _synth_page_flip() -> AudioStreamWAV:
	var dur := 0.14
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	var paper_bp := Biquad.bandpass(3200.0, 1.0)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		out[i] = paper_bp.tick(rng.randf_range(-1.0, 1.0)) * sin(u * PI)
	return _pack_wav(_normalize_and_fade(out, 0.52))

func _synth_mail_pickup() -> AudioStreamWAV:
	var dur := 0.50
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 506
	var paper_bp := Biquad.bandpass(2400.0, 1.0)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var shuffle := paper_bp.tick(rng.randf_range(-1.0, 1.0)) * exp(-t * 16.0) * smoothstep(0.0, 0.015, t) * 0.55
		var e1 := exp(-t * 8.5) * smoothstep(0.0, 0.008, t)
		var b1 := (sin(TAU * 392.0 * t) * 0.45 + sin(TAU * 784.0 * t) * 0.12) * e1
		var t2 := maxf(0.0, t - 0.10)
		var e2 := exp(-t2 * 6.5) * smoothstep(0.0, 0.008, t2) if t >= 0.10 else 0.0
		var b2 := (sin(TAU * 587.33 * t2) * 0.45 + sin(TAU * 1174.66 * t2) * 0.12) * e2
		out[i] = shuffle + (b1 + b2) * 0.48
	return _pack_wav(out)

func _synth_ui_tick() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.065)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 58.0) * smoothstep(0.0, 0.002, t)
		out[i] = (sin(TAU * 620.0 * t) * 0.45 + sin(TAU * 1240.0 * t) * 0.14) * env
	return _pack_wav(out)

func _synth_dialogue_open() -> AudioStreamWAV:
	var dur := 0.24
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 13.0) * smoothstep(0.0, 0.005, t)
		out[i] = (sin(TAU * 587.33 * t) * 0.48 + sin(TAU * 1174.66 * t) * 0.08 * exp(-t * 28.0)) * env * 0.65
	return _pack_wav(out)

func _synth_airship_board() -> AudioStreamWAV:
	var dur := 0.64
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var bell := 0.0
		for b_t: float in [0.02, 0.18]:
			if t >= b_t:
				var dt: float = t - b_t
				var e := exp(-dt * 7.2) * smoothstep(0.0, 0.004, dt)
				bell += (sin(TAU * 880.0 * dt) * 0.44 + sin(TAU * 1760.0 * dt) * 0.14 + sin(TAU * 2640.0 * dt) * 0.05) * e
		var hull := sin(TAU * 110.0 * t) * exp(-t * 14.0) * 0.22
		out[i] = bell * 0.46 + hull
	return _pack_wav(out)

func _synth_airship_dock() -> AudioStreamWAV:
	var dur := 0.56
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 507
	var rope_bp := Biquad.bandpass(620.0, 1.2)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var bump := sin(TAU * 92.0 * t) * exp(-t * 24.0) * smoothstep(0.0, 0.005, t) * 0.52
		var rope := rope_bp.tick(rng.randf_range(-1.0, 1.0)) * exp(-absf(t - 0.12) * 24.0) * 0.55
		var dt := maxf(0.0, t - 0.14)
		var bell_e := exp(-dt * 6.0) * smoothstep(0.0, 0.006, dt) if t >= 0.14 else 0.0
		var bell := (sin(TAU * 659.25 * dt) * 0.38 + sin(TAU * 1318.5 * dt) * 0.10) * bell_e
		out[i] = bump + rope + bell * 0.48
	return _pack_wav(out)

func _synth_seagull() -> AudioStreamWAV:
	var dur := 0.72
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var env := sin(u * PI) * (1.0 - u * 0.35)
		var freq := 1380.0 + 260.0 * sin(u * PI) - 420.0 * u
		phase += TAU * freq / float(SAMPLE_RATE)
		out[i] = (sin(phase) * 0.42 + sin(phase * 2.0) * 0.10) * env * 0.45
	return _pack_wav(out)

func _synth_bird() -> AudioStreamWAV:
	var dur := 0.42
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var s := 0.0
		if t < 0.16:
			var u := t / 0.16
			var freq := lerpf(1850.0, 2480.0, u)
			phase += TAU * freq / float(SAMPLE_RATE)
			s = sin(phase) * sin(u * PI) * 0.42
		elif t >= 0.20 and t < 0.40:
			var u := (t - 0.20) / 0.20
			var freq := lerpf(2320.0, 2760.0, sin(u * PI))
			phase += TAU * freq / float(SAMPLE_RATE)
			s = sin(phase) * sin(u * PI) * 0.38
		out[i] = s
	return _pack_wav(out)

func _synth_cricket() -> AudioStreamWAV:
	var dur := 0.56
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var pulse := maxf(0.0, sin(TAU * 16.0 * t))
		var env := sin((t / dur) * PI) * pulse
		out[i] = sin(TAU * 3680.0 * t) * env * 0.26
	return _pack_wav(out)

func _synth_music_bridge() -> AudioStreamWAV:
	# Whisper-soft Sky-inspired cloud breath + rising open-fifth pentatonic glass harmonics
	# (C5 -> G5 -> D6: zero third interval so it harmonizes gently with any track's key).
	var dur := 2.60
	var n := int(SAMPLE_RATE * dur)
	var left := PackedFloat32Array()
	var right := PackedFloat32Array()
	left.resize(n)
	right.resize(n)

	var rng := RandomNumberGenerator.new()
	rng.seed = 7718
	var air_lo_l := Biquad.bandpass(520.0, 0.95)
	var air_lo_r := Biquad.bandpass(555.0, 0.95)
	var air_hi_l := Biquad.bandpass(1220.0, 1.15)
	var air_hi_r := Biquad.bandpass(1310.0, 1.15)
	var master_lp_l := Biquad.lowpass(3100.0, 0.68)
	var master_lp_r := Biquad.lowpass(3100.0, 0.68)

	var notes: Array[Vector3] = [
		Vector3(0.10, 523.25, 0.34),   # C5
		Vector3(0.36, 783.99, 0.30),   # G5
		Vector3(0.66, 1174.66, 0.24),  # D6
	]
	var p_l := 0.0
	var p_r := 0.0
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var wl := rng.randf_range(-1.0, 1.0)
		var wr := rng.randf_range(-1.0, 1.0)
		p_l = 0.94 * p_l + wl * 0.22
		p_r = 0.94 * p_r + wr * 0.22

		var air_env := pow(sin(clampf(u, 0.0, 1.0) * PI), 1.55)
		var breeze_l := (air_lo_l.tick(p_l) * 0.62 + air_hi_l.tick(p_l) * 0.38) * air_env * 0.42
		var breeze_r := (air_lo_r.tick(p_r) * 0.62 + air_hi_r.tick(p_r) * 0.38) * air_env * 0.42

		var chime_l := 0.0
		var chime_r := 0.0
		for note in notes:
			var t0 := note.x
			if t >= t0:
				var dt := t - t0
				var freq := note.y
				var amp := note.z
				var attack := smoothstep(0.0, 0.075, dt)
				var tail := exp(-dt * 1.95)
				var env := attack * tail * amp
				# Subtle stereo shimmer detune (+/- 0.35%) for airy cloud halo
				var f_l := freq * 0.9965
				var f_r := freq * 1.0035
				chime_l += (sin(TAU * f_l * dt) * 0.86 + sin(TAU * f_l * 2.0 * dt) * 0.14 * exp(-dt * 3.0)) * env
				chime_r += (sin(TAU * f_r * dt) * 0.86 + sin(TAU * f_r * 2.0 * dt) * 0.14 * exp(-dt * 3.0)) * env

		left[i] = master_lp_l.tick(breeze_l + chime_l * 0.72)
		right[i] = master_lp_r.tick(breeze_r + chime_r * 0.72)

	var peak := 0.0001
	for i in n:
		peak = maxf(peak, maxf(absf(left[i]), absf(right[i])))
	var gain := 0.56 / peak
	var edge := mini(110, n / 8)
	for i in n:
		var env := 1.0
		if i < edge:
			env = float(i) / float(edge)
		elif i >= n - edge:
			env = float(n - 1 - i) / float(edge)
		left[i] *= gain * env
		right[i] *= gain * env
	return _pack_stereo_wav(left, right, false)

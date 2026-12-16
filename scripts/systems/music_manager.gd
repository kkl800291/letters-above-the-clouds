extends Node
## One mixer for both scenes, shaped around Sky: Children of the Light inspired
## slow-breath transitions: asymmetric S-curve with a gentle anti-key-clash
## breath valley, per-voice dynamic low-pass cloud veil, and ethereal reverb tail.
## Each stream's import settings specify its loop point, also used for the first
## play so the pickups are identical on repeat.

signal transition_started(from_track: StringName, to_track: StringName)

const AudioSettingsScript := preload("res://scripts/systems/audio_settings.gd")
const MENU := preload("res://assets/audio/music/letters_above_the_clouds_main_menu.ogg")
const PERIODS: Array[AudioStreamOggVorbis] = [
	preload("res://assets/audio/music/letters_above_the_clouds_morning.ogg"),
	preload("res://assets/audio/music/letters_above_the_clouds_daytime.ogg"),
	preload("res://assets/audio/music/letters_above_the_clouds_dusk.ogg"),
	preload("res://assets/audio/music/letters_above_the_clouds_night.ogg"),
]
const LEVEL_DB := -12.0

# Sky-style organic transition timings (seconds)
const CROSSFADE := 5.2            # Default / natural cross-period drift
const CROSSFADE_NATURAL := 5.2    # Natural period change (morning -> daytime -> dusk -> night)
const CROSSFADE_DOORWAY := 5.4    # Title room doorway into the world (or returning to title)
const CROSSFADE_MANUAL := 3.6     # Manual T-key skip: responsive yet warm and unhurried
const INITIAL_FADE := 0.85        # Soft airy bloom from silence on initial launch
const RELEASE := 0.24             # Click-free retreat of quieter voice on 3rd-track request
const SNAP_BLEND_TIME := 0.22     # Smooth continuity slew if fade reverses mid-flight

# Asymmetric S-Curve & breath valley geometry
const OUT_END := 0.72             # Outgoing dry settles to 0 by 72%, letting cloud reverb ring out
const BREATH_NATURAL := 0.65      # Quiet breath lead-in before incoming track emerges (natural)
const BREATH_DOORWAY := 0.68      # Quiet breath lead-in on doorway transition
const BREATH_MANUAL := 0.52       # Quiet breath lead-in on manual T skip

# Per-voice dynamic LPF & ethereal cloud-sea reverb parameters
const LPF_OPEN_HZ := AudioSettingsScript.LPF_OPEN_HZ
const LPF_OUT_HZ := 750.0         # Outgoing melts into misty distance
const LPF_IN_HZ := 1100.0         # Incoming opens out of warm cloud veil
const LPF_INIT_HZ := 2400.0       # Gentle startup bloom cutoff
const REVERB_OUT_WET := 0.38      # Outgoing cloud-sea tail wetness
const REVERB_IN_WET := 0.28       # Incoming ethereal mist wetness (clears to 0.0 at rest)
const REVERB_INIT_WET := 0.16     # Gentle startup halo wetness
const QUARTER := PI * 0.5

var _voices: Array[AudioStreamPlayer] = []
var _lpf_fx: Array[AudioEffectLowPassFilter] = []
var _reverb_fx: Array[AudioEffectReverb] = []
var _requested: AudioStreamOggVorbis
var _angle := 0.0
var _gain := 0.0
var _focused := true

var _fade_duration := CROSSFADE_NATURAL
var _breath_seconds := BREATH_NATURAL
var _last_dir_target := -1
var _voice_env: Array[float] = [0.0, 0.0]
var _voice_cutoff: Array[float] = [LPF_OPEN_HZ, LPF_OPEN_HZ]
var _voice_wet: Array[float] = [0.0, 0.0]

var _snap_env: Array[float] = [0.0, 0.0]
var _snap_cutoff: Array[float] = [LPF_OPEN_HZ, LPF_OPEN_HZ]
var _snap_wet: Array[float] = [0.0, 0.0]
var _snap_t := 1.0

func _ready() -> void:
	AudioSettingsScript.load_settings()
	for i in 2:
		var voice := AudioStreamPlayer.new()
		voice.name = "Music%d" % i
		voice.bus = AudioSettingsScript.get_music_voice_bus(i)
		voice.volume_linear = 0.0
		add_child(voice)
		_voices.append(voice)
		_lpf_fx.append(AudioSettingsScript.get_music_voice_lpf(i))
		_reverb_fx.append(AudioSettingsScript.get_music_voice_reverb(i))
		AudioSettingsScript.reset_music_voice_fx(i)
	get_window().focus_exited.connect(_focus.bind(false))
	get_window().focus_entered.connect(_focus.bind(true))
	_focused = DisplayServer.get_name() == "headless" or get_window().has_focus()
	set_process(false)

func _focus(active: bool) -> void:
	_focused = active
	for voice in _voices:
		if voice.stream:
			voice.stream_paused = not active
	set_process(active and _requested != null)

func play_menu() -> void:
	_request(MENU, CROSSFADE_DOORWAY, BREATH_DOORWAY)

func play_period(period: int, manual: bool = false) -> void:
	var track := PERIODS[clampi(period, 0, PERIODS.size() - 1)]
	var is_doorway := _requested == MENU
	var is_manual := manual or Input.is_action_pressed(&"next_period")
	if is_doorway:
		_request(track, CROSSFADE_DOORWAY, BREATH_DOORWAY)
	elif is_manual:
		_request(track, CROSSFADE_MANUAL, BREATH_MANUAL)
	else:
		_request(track, CROSSFADE_NATURAL, BREATH_NATURAL)

func is_transitioning() -> bool:
	return is_processing() and _voices.size() == 2 and _voices[0].stream != null and _voices[1].stream != null

func get_voice_dsp_state(voice_idx: int) -> Dictionary:
	var i := clampi(voice_idx, 0, 1)
	var lpf := _lpf_fx[i] if i < _lpf_fx.size() else null
	var rev := _reverb_fx[i] if i < _reverb_fx.size() else null
	return {
		"env": _voice_env[i],
		"cutoff_hz": lpf.cutoff_hz if lpf else _voice_cutoff[i],
		"reverb_wet": rev.wet if rev else _voice_wet[i],
	}

func _track_id(track: AudioStreamOggVorbis) -> StringName:
	if track == null:
		return &""
	if track == MENU:
		return &"main_menu"
	match PERIODS.find(track):
		0:
			return &"morning"
		1:
			return &"daytime"
		2:
			return &"dusk"
		3:
			return &"night"
	return &""

func _request(track: AudioStreamOggVorbis, duration: float, breath: float) -> void:
	if track == _requested:
		return
	var prev_id := _track_id(_requested)
	var next_id := _track_id(track)
	_requested = track
	_fade_duration = duration
	_breath_seconds = breath
	set_process(_focused)
	if prev_id != &"" and next_id != &"" and prev_id != next_id:
		transition_started.emit(prev_id, next_id)

func _exp_lerp(a: float, b: float, t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	return exp(lerpf(log(maxf(a, 20.0)), log(maxf(b, 20.0)), u))

func _apply_voice_dsp(i: int) -> void:
	if i < _lpf_fx.size() and _lpf_fx[i]:
		_lpf_fx[i].cutoff_hz = clampf(_voice_cutoff[i], 200.0, LPF_OPEN_HZ)
	if i < _reverb_fx.size() and _reverb_fx[i]:
		_reverb_fx[i].dry = 1.0
		_reverb_fx[i].wet = clampf(_voice_wet[i], 0.0, 0.6)

func _process(delta: float) -> void:
	# Reversing a fade reuses the live decoder. For a third request, taper the
	# quieter voice first and resolve only the most recent request after that.
	var target := -1
	for i in 2:
		if _voices[i].stream == _requested:
			target = i
			break
	if target < 0:
		for i in 2:
			if not _voices[i].stream:
				target = i
				var has_existing := _voices[1 - i].stream != null
				_voices[i].stream = _requested
				_voices[i].volume_linear = 0.0
				_voices[i].play(_requested.loop_offset)
				_voice_env[i] = 0.0
				_voice_cutoff[i] = LPF_IN_HZ if has_existing else LPF_INIT_HZ
				_voice_wet[i] = REVERB_IN_WET if has_existing else REVERB_INIT_WET
				_apply_voice_dsp(i)
				break

	var releasing := target < 0
	if releasing:
		target = 0 if _angle < QUARTER * 0.5 else 1

	var other := 1 - target
	var has_other := _voices[other].stream != null

	# Smooth continuity slew if direction flips while both voices are audibly active.
	if _last_dir_target != -1 and _last_dir_target != target and has_other \
			and _angle > 0.0001 and _angle < QUARTER - 0.0001 \
			and (_voice_env[other] > 0.01 or _voice_env[target] < 0.96):
		for i in 2:
			_snap_env[i] = _voice_env[i]
			_snap_cutoff[i] = _voice_cutoff[i]
			_snap_wet[i] = _voice_wet[i]
		_snap_t = 0.0
	_last_dir_target = target

	var end := QUARTER * float(target)
	var step_dur := RELEASE if releasing else _fade_duration
	_angle = move_toward(_angle, end, QUARTER * delta / maxf(step_dur, 0.05))
	_gain = move_toward(_gain, 1.0, delta / INITIAL_FADE)
	if _snap_t < 1.0:
		_snap_t = move_toward(_snap_t, 1.0, delta / SNAP_BLEND_TIME)

	var base_level := db_to_linear(LEVEL_DB)
	var gain_curve := smoothstep(0.0, 1.0, _gain)
	var level := base_level * gain_curve

	if not has_other:
		# Single-voice startup bloom from silence
		_voice_env[target] = 1.0
		_voice_cutoff[target] = _exp_lerp(LPF_INIT_HZ, LPF_OPEN_HZ, gain_curve)
		_voice_wet[target] = REVERB_INIT_WET * (1.0 - gain_curve)
		_voice_env[other] = 0.0
		_voice_cutoff[other] = LPF_OPEN_HZ
		_voice_wet[other] = 0.0
	else:
		# Directional progress p in [0.0, 1.0]: 0.0 = outgoing full, 1.0 = incoming full
		var u := clampf(_angle / QUARTER, 0.0, 1.0)
		var p := u if target == 1 else (1.0 - u)
		var in_start := clampf(_breath_seconds / maxf(_fade_duration, 0.5), 0.08, 0.20)

		var target_out_env: float
		var target_in_env: float
		var target_out_cut: float
		var target_in_cut: float
		var target_out_wet: float
		var target_in_wet: float

		if releasing:
			target_in_env = 1.0
			target_in_cut = LPF_OPEN_HZ
			target_in_wet = 0.0
			var rem := clampf(1.0 - p, 0.0, 1.0)
			target_out_env = rem * rem
			target_out_cut = _exp_lerp(LPF_OPEN_HZ, LPF_OUT_HZ, 1.0 - rem)
			target_out_wet = REVERB_OUT_WET * rem
		else:
			# Asymmetric S-Curve: outgoing yields by 72% while dipping into a ~-4.6~-5.0dB
			# breath valley around 25-35%, then incoming blooms cleanly after the breath window.
			var t_out := clampf(p / OUT_END, 0.0, 1.0)
			if p >= OUT_END:
				target_out_env = 0.0
			else:
				target_out_env = pow(cos(smoothstep(0.0, 1.0, pow(t_out, 0.72)) * QUARTER), 1.60)

			var t_in := clampf((p - in_start) / maxf(1.0 - in_start, 0.001), 0.0, 1.0)
			target_in_env = pow(sin(smoothstep(0.0, 1.0, pow(t_in, 0.76)) * QUARTER), 1.05)

			# Dynamic spatial LPF: outgoing wraps in distant cloud mist, incoming opens to clarity
			target_out_cut = _exp_lerp(LPF_OPEN_HZ, LPF_OUT_HZ, smoothstep(0.0, 1.0, t_out))
			target_in_cut = _exp_lerp(LPF_IN_HZ, LPF_OPEN_HZ, smoothstep(0.0, 1.0, t_in))

			# Ethereal reverb tail: outgoing swells wet and lingers over silent dry tail (0.72..0.78),
			# then tapers smoothly to 0.0; incoming sheds mist from 0.28 down to 0.0 at rest.
			if p <= 0.55:
				target_out_wet = REVERB_OUT_WET * smoothstep(0.0, 1.0, p / 0.55)
			elif p <= 0.78:
				target_out_wet = REVERB_OUT_WET
			else:
				target_out_wet = REVERB_OUT_WET * (1.0 - smoothstep(0.0, 1.0, (p - 0.78) / 0.22))
			target_in_wet = REVERB_IN_WET * (1.0 - smoothstep(0.0, 1.0, t_in))

		if _snap_t < 1.0:
			var sb := smoothstep(0.0, 1.0, _snap_t)
			_voice_env[target] = lerpf(_snap_env[target], target_in_env, sb)
			_voice_cutoff[target] = _exp_lerp(_snap_cutoff[target], target_in_cut, sb)
			_voice_wet[target] = lerpf(_snap_wet[target], target_in_wet, sb)
			_voice_env[other] = lerpf(_snap_env[other], target_out_env, sb)
			_voice_cutoff[other] = _exp_lerp(_snap_cutoff[other], target_out_cut, sb)
			_voice_wet[other] = lerpf(_snap_wet[other], target_out_wet, sb)
		else:
			_voice_env[target] = target_in_env
			_voice_cutoff[target] = target_in_cut
			_voice_wet[target] = target_in_wet
			_voice_env[other] = target_out_env
			_voice_cutoff[other] = target_out_cut
			_voice_wet[other] = target_out_wet

	for i in 2:
		_voices[i].volume_linear = level * _voice_env[i]
		_apply_voice_dsp(i)

	if _angle == end and _snap_t >= 1.0:
		var old := _voices[other]
		if old.stream:
			old.stop()
			old.stream = null
		_voice_env[other] = 0.0
		_voice_cutoff[other] = LPF_OPEN_HZ
		_voice_wet[other] = 0.0
		_apply_voice_dsp(other)
		if not releasing and _gain == 1.0:
			_voice_env[target] = 1.0
			_voice_cutoff[target] = LPF_OPEN_HZ
			_voice_wet[target] = 0.0
			_voices[target].volume_linear = base_level
			_apply_voice_dsp(target)
			_last_dir_target = target
			set_process(false)

func _exit_tree() -> void:
	# AudioServer releases Vorbis decoders asynchronously. Only wait on exit
	# when playback is still owned by the mixer, never during a scene change.
	var pending: Array[WeakRef] = []
	for i in _voices.size():
		var voice := _voices[i]
		if voice.has_stream_playback():
			pending.append(weakref(voice.get_stream_playback()))
		voice.stop()
		voice.stream = null
		AudioSettingsScript.reset_music_voice_fx(i)
	_lpf_fx.clear()
	_reverb_fx.clear()
	var deadline := Time.get_ticks_msec() + 200
	while Time.get_ticks_msec() < deadline and pending.any(func(ref: WeakRef): return ref.get_ref() != null):
		OS.delay_msec(3)

extends RefCounted
class_name AudioSettings

## Unified AudioServer bus setup (Master / Music / SFX) and lightweight JSON settings persistence
## for Cloud Mail (《云上来信》). Keeps MusicManager, Soundscape, and FriendlyAnimals aligned.

const DEFAULT_PATH := "user://cloud_mail_settings.json"
const BUS_MUSIC := &"Music"
const BUS_SFX := &"SFX"
const BUS_MUSIC_VOICES: Array[StringName] = [&"MusicVoice0", &"MusicVoice1"]
const VOICE_FX_LPF := 0
const VOICE_FX_REVERB := 1
const LPF_OPEN_HZ := 20500.0

static var music_volume: float = 0.85
static var sfx_volume: float = 0.90
static var _loaded: bool = false

static func is_headless_runtime() -> bool:
	return DisplayServer.get_name() == "headless"

static func ensure_buses() -> void:
	for bus_name in [BUS_MUSIC, BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) < 0:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")
	for voice_bus in BUS_MUSIC_VOICES:
		var idx := AudioServer.get_bus_index(voice_bus)
		if idx < 0:
			idx = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, voice_bus)
		AudioServer.set_bus_send(idx, BUS_MUSIC)
		_ensure_voice_effects(idx)

static func _ensure_voice_effects(bus_idx: int) -> void:
	if bus_idx < 0:
		return
	var has_lpf := AudioServer.get_bus_effect_count(bus_idx) > VOICE_FX_LPF \
		and AudioServer.get_bus_effect(bus_idx, VOICE_FX_LPF) is AudioEffectLowPassFilter
	var has_reverb := AudioServer.get_bus_effect_count(bus_idx) > VOICE_FX_REVERB \
		and AudioServer.get_bus_effect(bus_idx, VOICE_FX_REVERB) is AudioEffectReverb
	if has_lpf and has_reverb:
		return
	while AudioServer.get_bus_effect_count(bus_idx) > 0:
		AudioServer.remove_bus_effect(bus_idx, 0)
	var lpf := AudioEffectLowPassFilter.new()
	lpf.cutoff_hz = LPF_OPEN_HZ
	lpf.resonance = 0.5
	lpf.db = AudioEffectFilter.FILTER_12DB
	AudioServer.add_bus_effect(bus_idx, lpf, VOICE_FX_LPF)

	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.74
	reverb.damping = 0.42
	reverb.spread = 0.86
	reverb.hipass = 0.16
	reverb.dry = 1.0
	reverb.wet = 0.0
	AudioServer.add_bus_effect(bus_idx, reverb, VOICE_FX_REVERB)

static func get_music_voice_bus(voice_idx: int) -> StringName:
	ensure_buses()
	return BUS_MUSIC_VOICES[clampi(voice_idx, 0, BUS_MUSIC_VOICES.size() - 1)]

static func get_music_voice_lpf(voice_idx: int) -> AudioEffectLowPassFilter:
	ensure_buses()
	var idx := AudioServer.get_bus_index(BUS_MUSIC_VOICES[clampi(voice_idx, 0, BUS_MUSIC_VOICES.size() - 1)])
	if idx < 0 or AudioServer.get_bus_effect_count(idx) <= VOICE_FX_LPF:
		return null
	return AudioServer.get_bus_effect(idx, VOICE_FX_LPF) as AudioEffectLowPassFilter

static func get_music_voice_reverb(voice_idx: int) -> AudioEffectReverb:
	ensure_buses()
	var idx := AudioServer.get_bus_index(BUS_MUSIC_VOICES[clampi(voice_idx, 0, BUS_MUSIC_VOICES.size() - 1)])
	if idx < 0 or AudioServer.get_bus_effect_count(idx) <= VOICE_FX_REVERB:
		return null
	return AudioServer.get_bus_effect(idx, VOICE_FX_REVERB) as AudioEffectReverb

static func reset_music_voice_fx(voice_idx: int) -> void:
	var lpf := get_music_voice_lpf(voice_idx)
	if lpf:
		lpf.cutoff_hz = LPF_OPEN_HZ
	var reverb := get_music_voice_reverb(voice_idx)
	if reverb:
		reverb.dry = 1.0
		reverb.wet = 0.0

static func load_settings(path: String = DEFAULT_PATH, force: bool = false) -> void:
	ensure_buses()
	if _loaded and not force:
		apply_volumes()
		return
	_loaded = true
	if not is_headless_runtime() or path != DEFAULT_PATH:
		if FileAccess.file_exists(path):
			var f := FileAccess.open(path, FileAccess.READ)
			if f:
				var parsed: Variant = JSON.parse_string(f.get_as_text())
				f.close()
				if parsed is Dictionary:
					music_volume = clampf(float(parsed.get("music_volume", 0.85)), 0.0, 1.0)
					sfx_volume = clampf(float(parsed.get("sfx_volume", 0.90)), 0.0, 1.0)
	apply_volumes()

static func save_settings(path: String = DEFAULT_PATH) -> void:
	if is_headless_runtime() and path == DEFAULT_PATH:
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if not f:
		return
	f.store_string(JSON.stringify({
		"music_volume": snappedf(music_volume, 0.01),
		"sfx_volume": snappedf(sfx_volume, 0.01),
	}, "\t"))
	f.close()

static func set_music_volume(v: float, persist: bool = true, path: String = DEFAULT_PATH) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	apply_volumes()
	if persist:
		save_settings(path)

static func set_sfx_volume(v: float, persist: bool = true, path: String = DEFAULT_PATH) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	apply_volumes()
	if persist:
		save_settings(path)

static func apply_volumes() -> void:
	ensure_buses()
	_apply_bus(BUS_MUSIC, music_volume)
	_apply_bus(BUS_SFX, sfx_volume)

static func _apply_bus(bus_name: StringName, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var muted := linear <= 0.005
	AudioServer.set_bus_mute(idx, muted)
	AudioServer.set_bus_volume_db(idx, -60.0 if muted else linear_to_db(clampf(linear, 0.01, 1.0)))

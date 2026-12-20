class_name RRSfxEngine
extends Node

const DOPPLER_PITCH_START := 1.35
const DOPPLER_PITCH_END := 0.72

var muted: bool = false
var haptics_enabled: bool = true
var last_doppler_pitch_start: float = 1.0
var last_doppler_pitch_end: float = 1.0
var last_tire_slip_intensity: float = 0.0
var doppler_count: int = 0
var tire_slip_count: int = 0
var _player: AudioStreamPlayer = null
var _playback: AudioStreamGeneratorPlayback = null
var _engine_player: AudioStreamPlayer = null
var _engine_playback: AudioStreamGeneratorPlayback = null
var _engine_phase: float = 0.0
var _last_rpm_hz: float = 0.0
var _noise_filter_state: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.25
	_player = AudioStreamPlayer.new()
	_player.stream = gen
	_player.volume_db = -12.0
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

	var eng := AudioStreamGenerator.new()
	eng.mix_rate = 22050.0
	eng.buffer_length = 0.18
	_engine_player = AudioStreamPlayer.new()
	_engine_player.stream = eng
	_engine_player.volume_db = -21.0
	add_child(_engine_player)
	_engine_player.play()
	_engine_playback = _engine_player.get_stream_playback() as AudioStreamGeneratorPlayback


func trigger_event(event_kind: String) -> void:
	if haptics_enabled and DisplayServer.get_name() != "headless":
		if event_kind == "crash":
			Input.vibrate_handheld(180)
		elif event_kind == "shield" or event_kind == "near_miss":
			Input.vibrate_handheld(45)

	if muted or _playback == null:
		return

	if event_kind == "pickup":
		_emit_tone(780.0, 980.0, 0.08, 0.22)
	elif event_kind == "near_miss":
		_emit_tone(420.0, 620.0, 0.11, 0.28)
	elif event_kind == "shield":
		_emit_tone(260.0, 140.0, 0.18, 0.35)
	elif event_kind == "crash":
		_emit_tone(140.0, 48.0, 0.24, 0.45)


func get_last_rpm_hz() -> float:
	return _last_rpm_hz


func trigger_doppler_passby(relative_velocity_mps: float) -> void:
	var norm := clampf(absf(relative_velocity_mps) / 55.0, 0.25, 1.0)
	last_doppler_pitch_start = lerpf(1.0, DOPPLER_PITCH_START, norm)
	last_doppler_pitch_end = lerpf(1.0, DOPPLER_PITCH_END, norm)
	doppler_count += 1
	if muted or _playback == null:
		return
	var base_hz := 320.0
	_emit_tone(
		base_hz * last_doppler_pitch_start,
		base_hz * last_doppler_pitch_end,
		0.16,
		0.24 * norm
	)


func trigger_tire_slip(lateral_speed_mps: float) -> void:
	var intensity := clampf(absf(lateral_speed_mps) / 14.0, 0.0, 1.0)
	if intensity < 0.08:
		return
	last_tire_slip_intensity = intensity
	tire_slip_count += 1
	if muted or _playback == null:
		return
	var rate := 22050.0
	var count := mini(_playback.get_frames_available(), int(rate * 0.09))
	for i in range(count):
		var t := float(i) / maxf(1.0, float(count))
		var white := _rng.randf_range(-1.0, 1.0)
		# One-pole low-pass filtered white noise emulating tire-slip chirp.
		_noise_filter_state = lerpf(_noise_filter_state, white, 0.28)
		var sample := _noise_filter_state * (1.0 - t) * 0.26 * intensity
		_playback.push_frame(Vector2(sample, sample))


func update_engine_rpm(speed_kmh: float, is_playing: bool, dt: float) -> void:
	var norm := clampf((speed_kmh - 60.0) / 140.0, 0.0, 1.0)
	_last_rpm_hz = lerpf(56.0, 168.0, norm) if is_playing else 42.0
	if muted or not is_playing or _engine_playback == null:
		return
	var rate := 22050.0
	var want := mini(_engine_playback.get_frames_available(), int(rate * clampf(dt, 0.004, 0.05)))
	for _i in range(want):
		_engine_phase = fmod(_engine_phase + (_last_rpm_hz / rate), 1.0)
		var saw := _engine_phase * 2.0 - 1.0
		var sub := sin(_engine_phase * TAU * 0.5)
		var sample := (saw * 0.45 + sub * 0.55) * 0.16
		_engine_playback.push_frame(Vector2(sample, sample))


func _emit_tone(freq_start: float, freq_end: float, dur_s: float, amp: float) -> void:
	if _playback == null:
		return
	var rate := 22050.0
	var count := mini(_playback.get_frames_available(), int(rate * dur_s))
	var phase := 0.0
	for i in range(count):
		var t := float(i) / maxf(1.0, float(count))
		var freq := lerpf(freq_start, freq_end, t)
		phase += (freq * TAU) / rate
		var env := (1.0 - t) * amp
		var sample := sin(phase) * env
		_playback.push_frame(Vector2(sample, sample))

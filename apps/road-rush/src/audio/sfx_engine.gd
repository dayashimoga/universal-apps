class_name RRSfxEngine
extends Node

var muted: bool = false
var haptics_enabled: bool = true
var _player: AudioStreamPlayer = null
var _playback: AudioStreamGeneratorPlayback = null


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

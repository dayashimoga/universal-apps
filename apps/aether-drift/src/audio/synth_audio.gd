class_name ADSynthAudio
extends Node
## Procedural synth beat pulse and harmonic latch chimes via AudioStreamGenerator.

const SAMPLE_RATE: float = 22050.0

var muted: bool = false

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _active_notes: Array[Dictionary] = []


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	var gen: AudioStreamGenerator = AudioStreamGenerator.new()
	gen.mix_rate = SAMPLE_RATE
	gen.buffer_length = 0.1
	_player.stream = gen
	add_child(_player)
	if DisplayServer.get_name() != "headless":
		_player.play()
		_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback


func play_beat_tick(accent: bool = false, bpm: float = 120.0) -> void:
	if muted:
		return
	var energy: float = clampf(bpm / 145.0, 0.78, 1.0)
	if accent:
		_queue_tone(142.0, 0.12, 0.34 * energy, -820.0)
		_queue_tone(110.0, 0.11, 0.18 * energy, 0.0)
	else:
		_queue_tone(96.0, 0.09, 0.25 * energy, -580.0)


func play_phase_dash_sfx() -> void:
	if muted:
		return
	_queue_tone(740.0, 0.11, 0.20, -4400.0)


func play_loss_sfx() -> void:
	if muted:
		return
	_queue_tone(220.0, 0.26, 0.24, -620.0)


func play_latch_chime(grade: String, multiplier: float = 1.0) -> void:
	if muted:
		return
	var mult_shift: float = clampf((multiplier - 1.0) * 45.0, 0.0, 140.0)
	if grade == "PERFECT":
		_queue_tone(523.25 + mult_shift, 0.16, 0.26, 0.0)
		_queue_tone(783.99 + mult_shift, 0.19, 0.20, 0.0)
		_queue_tone(1174.66 + mult_shift, 0.22, 0.14, 0.0)
	elif grade == "GOOD":
		_queue_tone(440.0 + mult_shift, 0.12, 0.22, 0.0)
		_queue_tone(659.25 + mult_shift, 0.14, 0.14, 0.0)
	else:
		_queue_tone(185.0, 0.14, 0.20, -180.0)


func pending_note_count() -> int:
	return _active_notes.size()


func _queue_tone(freq: float, dur_s: float, amp: float, pitch_sweep: float) -> void:
	_active_notes.append({
		"freq": freq,
		"elapsed": 0.0,
		"dur": dur_s,
		"amp": amp,
		"sweep": pitch_sweep,
		"phase": 0.0,
	})


func _process(_delta: float) -> void:
	if _playback == null or muted:
		return
	var frames: int = _playback.get_frames_available()
	if frames <= 0:
		return
	var inv_sr: float = 1.0 / SAMPLE_RATE
	for _i in range(frames):
		var sample: float = 0.0
		var idx: int = _active_notes.size() - 1
		while idx >= 0:
			var n: Dictionary = _active_notes[idx]
			var el: float = float(n["elapsed"])
			var dur: float = float(n["dur"])
			if el >= dur:
				_active_notes.remove_at(idx)
				idx -= 1
				continue
			var cur_freq: float = maxf(40.0, float(n["freq"]) + float(n["sweep"]) * el)
			var ph: float = float(n["phase"]) + cur_freq * inv_sr * TAU
			var env: float = maxf(0.0, 1.0 - (el / dur))
			sample += sin(ph) * float(n["amp"]) * env
			n["phase"] = fmod(ph, TAU)
			n["elapsed"] = el + inv_sr
			idx -= 1
		var clamped: float = clampf(sample, -0.9, 0.9)
		_playback.push_frame(Vector2(clamped, clamped))

class_name OFFoundrySfx
extends Node
## Procedural magnetic-hum, harmonic snap-click, and kiln-chime SFX synthesizer.

const MIX_RATE: float = 22050.0

var muted: bool = false
var last_event: String = ""
var last_frequency_hz: float = 0.0
var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.25
	_player.stream = gen
	add_child(_player)


func play_magnetic_hum() -> void:
	last_event = "magnetic_hum"
	last_frequency_hz = 110.0
	_push_tone(110.0, 0.14, 0.22)


func play_snap_click(harmonic_step: int = 1) -> void:
	var freq: float = 330.0 * pow(1.12246, clampf(float(harmonic_step - 1), 0.0, 8.0))
	last_event = "snap_click"
	last_frequency_hz = freq
	_push_tone(freq, 0.06, 0.3)


func play_kiln_chime() -> void:
	last_event = "kiln_chime"
	last_frequency_hz = 659.25
	_push_tone(659.25, 0.18, 0.32)


func _push_tone(freq_hz: float, duration_sec: float, amp: float) -> void:
	if muted or _player == null or not _player.is_inside_tree():
		return
	if not _player.playing:
		_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
	if _playback == null:
		return
	var frames: int = mini(_playback.get_frames_available(), int(MIX_RATE * duration_sec))
	for i in range(frames):
		var t: float = float(i) / MIX_RATE
		var env: float = exp(-t * 14.0)
		var sample: float = sin(TAU * freq_hz * t) * amp * env
		_playback.push_frame(Vector2(sample, sample))

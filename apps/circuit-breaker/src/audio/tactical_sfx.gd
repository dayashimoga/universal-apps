class_name CBTacticalSfx
extends Node
## Procedural mechanical-relay click and arc-zap synth audio via AudioStreamGenerator.

const SAMPLE_RATE: float = 22050.0

var muted: bool = false

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _queue: Array[Dictionary] = []


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	var gen: AudioStreamGenerator = AudioStreamGenerator.new()
	gen.mix_rate = SAMPLE_RATE
	gen.buffer_length = 0.08
	_player.stream = gen
	add_child(_player)
	if DisplayServer.get_name() != "headless":
		_player.play()
		_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback


func play_relay_click() -> void:
	if muted:
		return
	_queue.append({"kind": "click", "freq": 620.0, "el": 0.0, "dur": 0.035, "ph": 0.0})


func play_arc_zap(overclocked: bool = false) -> void:
	if muted:
		return
	var base: float = 980.0 if overclocked else 680.0
	_queue.append({"kind": "zap", "freq": base, "el": 0.0, "dur": 0.14, "ph": 0.0})


func queued_count() -> int:
	return _queue.size()


func _process(_delta: float) -> void:
	if _playback == null or muted:
		return
	var avail: int = _playback.get_frames_available()
	if avail <= 0:
		return
	var inv_sr: float = 1.0 / SAMPLE_RATE
	for _i in range(avail):
		var s: float = 0.0
		var idx: int = _queue.size() - 1
		while idx >= 0:
			var n: Dictionary = _queue[idx]
			var el: float = float(n["el"])
			var dur: float = float(n["dur"])
			if el >= dur:
				_queue.remove_at(idx)
				idx -= 1
				continue
			var env: float = maxf(0.0, 1.0 - (el / dur))
			var ph: float = float(n["ph"]) + float(n["freq"]) * inv_sr * TAU
			if str(n["kind"]) == "click":
				s += signf(sin(ph)) * 0.22 * env
			else:
				s += sin(ph + sin(ph * 3.0) * 1.4) * 0.26 * env
			n["ph"] = fmod(ph, TAU)
			n["el"] = el + inv_sr
			idx -= 1
		var c: float = clampf(s, -0.9, 0.9)
		_playback.push_frame(Vector2(c, c))

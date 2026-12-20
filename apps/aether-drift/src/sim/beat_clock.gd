class_name ADBeatClock
extends RefCounted
## Deterministic BPM clock grading rhythm inputs and scaling momentum multiplier.

enum Grade { PERFECT, GOOD, MISS }

const MIN_BPM: float = 120.0
const MAX_BPM: float = 160.0
const PERFECT_WINDOW_S: float = 0.045
const GOOD_WINDOW_S: float = 0.090
const MIN_MULTIPLIER: float = 1.0
const MAX_MULTIPLIER: float = 4.0
const PERFECT_STEP: float = 0.25
const GOOD_STEP: float = 0.10

var bpm: float = 132.0
var elapsed_s: float = 0.0
var beat_index: int = 0
var beat_phase: float = 0.0
var multiplier: float = MIN_MULTIPLIER
var streak: int = 0
var perfect_count: int = 0
var good_count: int = 0
var miss_count: int = 0
var last_timing_hint: String = ""


func _init(initial_bpm: float = 132.0) -> void:
	set_bpm(initial_bpm)


func reset(initial_bpm: float = -1.0) -> void:
	if initial_bpm > 0.0:
		set_bpm(initial_bpm)
	elapsed_s = 0.0
	beat_index = 0
	beat_phase = 0.0
	multiplier = MIN_MULTIPLIER
	streak = 0
	perfect_count = 0
	good_count = 0
	miss_count = 0
	last_timing_hint = ""


func set_bpm(target_bpm: float) -> void:
	bpm = clampf(target_bpm, MIN_BPM, MAX_BPM)


func beat_interval_s() -> float:
	return 60.0 / bpm


func step(dt: float) -> Dictionary:
	var safe_dt: float = maxf(0.0, dt)
	elapsed_s += safe_dt
	var interval: float = beat_interval_s()
	var total_beats: float = elapsed_s / interval
	var new_index: int = int(floor(total_beats))
	var crossed: bool = new_index > beat_index
	beat_index = new_index
	beat_phase = clampf(total_beats - float(beat_index), 0.0, 1.0)
	return {
		"ok": true,
		"crossed_beat": crossed,
		"beat_index": beat_index,
		"beat_phase": beat_phase,
	}


func signed_offset_s() -> float:
	var interval: float = beat_interval_s()
	var from_prev: float = beat_phase * interval
	var to_next: float = (1.0 - beat_phase) * interval
	if from_prev <= to_next:
		return from_prev
	return -to_next


func is_perfect_window() -> bool:
	return absf(signed_offset_s()) <= PERFECT_WINDOW_S


func grade_input() -> Dictionary:
	var signed_s: float = signed_offset_s()
	var delta_s: float = absf(signed_s)
	var grade: Grade = Grade.MISS
	var label: String = "MISS"
	if delta_s <= PERFECT_WINDOW_S:
		grade = Grade.PERFECT
		label = "PERFECT"
		last_timing_hint = "PERFECT"
		perfect_count += 1
		streak += 1
		multiplier = minf(MAX_MULTIPLIER, multiplier + PERFECT_STEP)
	elif delta_s <= GOOD_WINDOW_S:
		grade = Grade.GOOD
		label = "GOOD"
		last_timing_hint = "GOOD"
		good_count += 1
		streak += 1
		multiplier = minf(MAX_MULTIPLIER, multiplier + GOOD_STEP)
	else:
		last_timing_hint = "EARLY" if signed_s < 0.0 else "LATE"
		miss_count += 1
		streak = 0
		multiplier = maxf(MIN_MULTIPLIER, multiplier * 0.65)
	return {
		"ok": true,
		"grade": grade,
		"label": label,
		"timing_hint": last_timing_hint,
		"offset_ms": delta_s * 1000.0,
		"multiplier": multiplier,
		"streak": streak,
	}

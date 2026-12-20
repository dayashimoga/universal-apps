class_name ADLevelGen
extends RefCounted
## Seeded anchor-node generator enforcing the 0.85 * max_swing_arc reachability invariant.

const MAX_SWING_ARC: float = 340.0
const MAX_REACH_RATIO: float = 0.85
const MAX_ANCHOR_GAP: float = MAX_SWING_ARC * MAX_REACH_RATIO
const MIN_Y: float = 96.0
const MAX_Y: float = 420.0
const BARRIER_FIRST_X: float = 820.0
const BARRIER_MIN_SPACING: float = 520.0
const BARRIER_MAX_SPACING: float = 780.0
const BARRIER_WIDTH: float = 28.0
const BARRIER_HEIGHT: float = 210.0

var rng: ADSeededRng = ADSeededRng.new(1337)
var anchors: Array[Dictionary] = []
var barriers: Array[Dictionary] = []
var _next_id: int = 0
var _last_pos: Vector2 = Vector2(180.0, 200.0)
var _next_barrier_id: int = 0
var _next_barrier_x: float = BARRIER_FIRST_X


func reset(seed_value: int, start_pos: Vector2 = Vector2(180.0, 200.0)) -> void:
	rng.reseed(seed_value)
	anchors.clear()
	barriers.clear()
	_next_id = 0
	_next_barrier_id = 0
	_last_pos = start_pos
	_next_barrier_x = start_pos.x + BARRIER_FIRST_X
	anchors.append({
		"id": _next_id,
		"pos": start_pos,
		"radius": 24.0,
		"beat_offset": 0,
	})
	_next_id += 1


func generate_ahead(target_x: float) -> Array[Dictionary]:
	while _last_pos.x < target_x:
		var dx: float = rng.next_range(160.0, MAX_ANCHOR_GAP - 22.0)
		var max_dy: float = sqrt(maxf(0.0, MAX_ANCHOR_GAP * MAX_ANCHOR_GAP - dx * dx))
		var safe_dy: float = minf(max_dy, 125.0)
		var next_y: float = clampf(_last_pos.y + rng.next_range(-safe_dy, safe_dy), MIN_Y, MAX_Y)
		var next_pos: Vector2 = Vector2(_last_pos.x + dx, next_y)
		var actual_dist: float = _last_pos.distance_to(next_pos)
		if actual_dist > MAX_ANCHOR_GAP:
			var clamped_dir: Vector2 = (next_pos - _last_pos).normalized()
			next_pos = _last_pos + clamped_dir * MAX_ANCHOR_GAP
		_last_pos = next_pos
		anchors.append({
			"id": _next_id,
			"pos": next_pos,
			"radius": rng.next_range(20.0, 28.0),
			"beat_offset": _next_id % 4,
		})
		_next_id += 1
	_generate_barriers_ahead(target_x)
	return anchors


func _generate_barriers_ahead(target_x: float) -> void:
	while _next_barrier_x < target_x:
		var bx: float = _next_barrier_x
		for i in range(anchors.size()):
			var a_pos: Vector2 = anchors[i]["pos"]
			if absf(bx - a_pos.x) < 56.0:
				bx += 92.0
		var y_top: float = rng.next_range(MIN_Y + 34.0, MAX_Y - 120.0)
		barriers.append({
			"id": _next_barrier_id,
			"x": bx,
			"y_top": y_top,
			"y_bottom": y_top + BARRIER_HEIGHT,
			"width": BARRIER_WIDTH,
			"sliced": false,
		})
		_next_barrier_id += 1
		_next_barrier_x = bx + rng.next_range(BARRIER_MIN_SPACING, BARRIER_MAX_SPACING)


func verify_reachability() -> Dictionary:
	var violations: int = 0
	var max_seen_dist: float = 0.0
	for i in range(1, anchors.size()):
		var prev_pos: Vector2 = anchors[i - 1]["pos"]
		var cur_pos: Vector2 = anchors[i]["pos"]
		var d: float = prev_pos.distance_to(cur_pos)
		if d > max_seen_dist:
			max_seen_dist = d
		if d > MAX_ANCHOR_GAP + 0.001:
			violations += 1
	return {
		"ok": violations == 0,
		"violations": violations,
		"anchor_count": anchors.size(),
		"max_gap": max_seen_dist,
		"limit": MAX_ANCHOR_GAP,
	}


func find_nearest_anchor(from_pos: Vector2, max_range: float = MAX_SWING_ARC) -> Dictionary:
	var best_idx: int = -1
	var best_dist: float = max_range
	for i in range(anchors.size()):
		var a_pos: Vector2 = anchors[i]["pos"]
		var d: float = from_pos.distance_to(a_pos)
		if d <= best_dist:
			best_dist = d
			best_idx = i
	if best_idx < 0:
		return {"ok": false, "error": "no_anchor_in_range"}
	return {"ok": true, "anchor": anchors[best_idx], "distance": best_dist}

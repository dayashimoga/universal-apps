class_name RRFairTrafficGen
extends RefCounted

const KINDS: Array[String] = ["sedan", "coupe", "truck", "bus", "moto"]

var _next_id: int = 1
var _last_open_lane: int = 1
var _distance_to_next_wave_m: float = 24.0


func reset(start_open_lane: int = 1) -> void:
	_next_id = 1
	_last_open_lane = clampi(start_open_lane, 0, RRConfig.LANE_COUNT - 1)
	_distance_to_next_wave_m = 22.0


static func compute_passable_lanes(
	traffic: Array[RRVehicleState],
	window_start_z: float,
	window_end_z: float
) -> Array[int]:
	var blocked: Dictionary = {}
	for v in traffic:
		var half_l := v.length_m * 0.5
		var v_min := v.z_m - half_l
		var v_max := v.z_m + half_l
		if v_max >= window_start_z and v_min <= window_end_z:
			blocked[v.lane] = true
	var open: Array[int] = []
	for lane_idx in range(RRConfig.LANE_COUNT):
		if not blocked.has(lane_idx):
			open.append(lane_idx)
	return open


func advance_and_spawn(
	step_distance_m: float,
	difficulty: float,
	player_speed_mps: float,
	traffic: Array[RRVehicleState],
	rng: RRSeededRng
) -> Array[RRVehicleState]:
	_distance_to_next_wave_m -= step_distance_m
	if _distance_to_next_wave_m > 0.0:
		return []

	var spacing := lerpf(34.0, 21.0, clampf(difficulty, 0.0, 1.0))
	_distance_to_next_wave_m = spacing + rng.next_range_f(0.0, 7.0)
	return spawn_fair_wave(difficulty, player_speed_mps, traffic, rng)


func spawn_fair_wave(
	difficulty: float,
	player_speed_mps: float,
	traffic: Array[RRVehicleState],
	rng: RRSeededRng
) -> Array[RRVehicleState]:
	var spawn_z := RRConfig.SPAWN_AHEAD_M
	var half_win := RRConfig.SAFE_CORRIDOR_WINDOW_M
	var open_now := compute_passable_lanes(traffic, spawn_z - half_win, spawn_z + half_win)
	if open_now.is_empty():
		return []

	# Keep at least one passable lane reachable within 1 lane hop from the previous wave.
	var reachable: Array[int] = []
	for lane_idx in open_now:
		if abs(lane_idx - _last_open_lane) <= 1:
			reachable.append(lane_idx)
	var candidate_open := reachable if not reachable.is_empty() else open_now
	var chosen_open := candidate_open[rng.pick_index(candidate_open.size())]
	_last_open_lane = chosen_open

	var max_blockers := mini(RRConfig.LANE_COUNT - 1, 1 + int(floor(difficulty * 2.4)))
	var blocker_count := clampi(rng.next_int_range(1, max_blockers), 1, RRConfig.LANE_COUNT - 1)

	var pool: Array[int] = []
	for lane_idx in open_now:
		if lane_idx != chosen_open:
			pool.append(lane_idx)

	var spawned: Array[RRVehicleState] = []
	while spawned.size() < blocker_count and not pool.is_empty():
		var idx := rng.pick_index(pool.size())
		var lane_idx: int = pool[idx]
		pool.remove_at(idx)

		var kind := KINDS[rng.pick_index(KINDS.size())]
		var spec := RRConfig.get_archetype(kind)
		var spd := maxf(8.5, player_speed_mps * float(spec["speed_ratio"]))
		var z_jitter := rng.next_range_f(-3.5, 4.5)
		var v := RRVehicleState.create(_next_id, kind, lane_idx, spawn_z + z_jitter, spd)
		_next_id += 1
		traffic.append(v)
		spawned.append(v)

	return spawned

class_name RRSimulation
extends RefCounted

enum PlayState { READY, PLAYING, PAUSED, CRASHED }

var state: PlayState = PlayState.READY
var player: RRVehicleState = null
var traffic: Array[RRVehicleState] = []
var rng: RRSeededRng = RRSeededRng.new()
var traffic_gen: RRFairTrafficGen = RRFairTrafficGen.new()

var distance_m: float = 0.0
var road_scroll_m: float = 0.0
var score: int = 0
var best_score: int = 0
var combo: int = 1
var near_misses: int = 0
var elapsed_s: float = 0.0
var speed_mps: float = RRConfig.BASE_CRUISE_SPEED_MPS
var boost_meter: float = 1.0
var camera_trauma: float = 0.0
var difficulty: float = 0.0
var _accumulator_s: float = 0.0
var _combo_timer_s: float = 0.0


func _init(initial_seed: int = 1337) -> void:
	reset(initial_seed)


func reset(initial_seed: int = 1337) -> void:
	state = PlayState.READY
	rng.reseed(initial_seed)
	traffic_gen.reset(1)
	player = RRVehicleState.create(0, "hero", 1, 0.0, RRConfig.BASE_CRUISE_SPEED_MPS)
	traffic.clear()
	distance_m = 0.0
	road_scroll_m = 0.0
	score = 0
	combo = 1
	near_misses = 0
	elapsed_s = 0.0
	speed_mps = RRConfig.BASE_CRUISE_SPEED_MPS
	boost_meter = 1.0
	camera_trauma = 0.0
	difficulty = 0.0
	_accumulator_s = 0.0
	_combo_timer_s = 0.0


func start_run(run_seed: int = 1337) -> void:
	reset(run_seed)
	state = PlayState.PLAYING


func toggle_pause() -> void:
	if state == PlayState.PLAYING:
		state = PlayState.PAUSED
	elif state == PlayState.PAUSED:
		state = PlayState.PLAYING


func step(dt: float, input_dict: Dictionary) -> void:
	if state != PlayState.PLAYING:
		return
	var safe_dt := clampf(dt, 0.0, 0.25)
	_accumulator_s += safe_dt
	while _accumulator_s >= RRConfig.FIXED_DT:
		_step_fixed(RRConfig.FIXED_DT, input_dict)
		_accumulator_s -= RRConfig.FIXED_DT
		if state != PlayState.PLAYING:
			break


func _step_fixed(dt: float, input_dict: Dictionary) -> void:
	elapsed_s += dt
	difficulty = clampf(distance_m / 2400.0, 0.0, 1.0)
	camera_trauma = maxf(0.0, camera_trauma - 2.2 * dt)

	if _combo_timer_s > 0.0:
		_combo_timer_s = maxf(0.0, _combo_timer_s - dt)
		if _combo_timer_s <= 0.0:
			combo = 1

	var steer := float(input_dict.get("steer", 0.0))
	var want_boost := bool(input_dict.get("boost", false))
	var want_brake := bool(input_dict.get("brake", false))

	var base_target := lerpf(RRConfig.BASE_CRUISE_SPEED_MPS, RRConfig.MAX_CRUISE_SPEED_MPS, difficulty)
	if want_boost and boost_meter > 0.05:
		base_target += RRConfig.BOOST_BONUS_MPS
		boost_meter = maxf(0.0, boost_meter - 0.38 * dt)
	else:
		boost_meter = minf(1.0, boost_meter + 0.14 * dt)
		if want_brake:
			base_target = maxf(RRConfig.BASE_MIN_SPEED_MPS, base_target - RRConfig.BRAKE_PENALTY_MPS)

	speed_mps = lerpf(speed_mps, base_target, clampf(4.2 * dt, 0.0, 1.0))
	player.speed_mps = speed_mps

	var prev_px := player.x_m
	var prev_pz := player.z_m
	player.step_lateral(steer, 1.0, dt)

	var dz := speed_mps * dt
	distance_m += dz
	road_scroll_m += dz
	score += int(round(dz * 2.0 * float(combo)))
	if score > best_score:
		best_score = score

	for obs in traffic:
		var prev_oz := obs.z_m
		obs.z_m -= (speed_mps - obs.speed_mps) * dt
		if RRCollision.check_swept_aabb(prev_px, prev_pz, player, obs, prev_oz):
			state = PlayState.CRASHED
			camera_trauma = 1.0
			return
		if RRCollision.check_near_miss(player, obs):
			obs.near_missed = true
			near_misses += 1
			combo = mini(10, combo + 1)
			_combo_timer_s = 3.2
			score += 120 * combo
			if score > best_score:
				best_score = score
			boost_meter = minf(1.0, boost_meter + 0.16)
			camera_trauma = maxf(camera_trauma, 0.28)

	for i in range(traffic.size() - 1, -1, -1):
		if traffic[i].z_m < RRConfig.DESPAWN_BEHIND_M:
			traffic.remove_at(i)

	traffic_gen.advance_and_spawn(dz, difficulty, speed_mps, traffic, rng)


func to_snapshot() -> Dictionary:
	var obs_list: Array[Dictionary] = []
	for obs in traffic:
		obs_list.append(obs.to_dict())
	return {
		"state": state,
		"distance_m": distance_m,
		"road_scroll_m": road_scroll_m,
		"score": score,
		"best_score": best_score,
		"combo": combo,
		"near_misses": near_misses,
		"speed_kmh": int(round(speed_mps * 3.6)),
		"boost_meter": boost_meter,
		"camera_trauma": camera_trauma,
		"difficulty": difficulty,
		"player": player.to_dict(),
		"traffic": obs_list,
	}

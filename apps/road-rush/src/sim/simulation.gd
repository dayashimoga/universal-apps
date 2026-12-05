class_name RRSimulation
extends RefCounted

enum PlayState { READY, PLAYING, PAUSED, CRASHED, COMPLETED }

var state: PlayState = PlayState.READY
var mode_id: String = "endless"
var weather: String = "clear"
var player: RRVehicleState = null
var traffic: Array[RRVehicleState] = []
var pickups: Array[Dictionary] = []
var rng: RRSeededRng = RRSeededRng.new()
var traffic_gen: RRFairTrafficGen = RRFairTrafficGen.new()

var distance_m: float = 0.0
var road_scroll_m: float = 0.0
var target_distance_m: float = 0.0
var time_remaining_s: float = 0.0
var score: int = 0
var best_score: int = 0
var run_credits: int = 0
var combo: int = 1
var near_misses: int = 0
var elapsed_s: float = 0.0
var speed_mps: float = RRConfig.BASE_CRUISE_SPEED_MPS
var boost_meter: float = 1.0
var shield_charges: int = 0
var invuln_s: float = 0.0
var camera_trauma: float = 0.0
var difficulty: float = 0.0

var boss_enabled: bool = false
var boss_phase: String = "idle"
var boss_timer_s: float = 4.0
var boss_lanes: Array[int] = []

var sector_index: int = 1
var sector_title: String = "Endless Highway"
var forced_biome: String = ""
var mission_variant: String = "boss_escape"
var dual_control_active: bool = false
var slalom_enabled: bool = false
var escort: RRVehicleState = null
var slalom_gates: Array[Dictionary] = []

var pending_events: Array[String] = []
var replay_recorder: RRReplay = null
var ghost_trace: Array[Dictionary] = []
var ghost_tick: int = 0

var _stats: Dictionary = {}
var _accumulator_s: float = 0.0
var _combo_timer_s: float = 0.0
var _pickup_dist_m: float = 28.0
var _gate_dist_m: float = 42.0


func _init(initial_seed: int = 1337) -> void:
	reset(initial_seed)


func reset(
	initial_seed: int = 1337,
	selected_mode: String = "endless",
	effective_stats: Dictionary = {},
	variant_param: Variant = null,
) -> void:
	state = PlayState.READY
	mode_id = selected_mode
	var spec := RRModes.get_spec(mode_id)
	weather = str(spec.get("weather", "clear"))
	target_distance_m = float(spec.get("target_distance_m", 0.0))
	time_remaining_s = float(spec.get("time_limit_s", 0.0))
	boss_enabled = bool(spec.get("boss_enabled", false))
	forced_biome = ""
	sector_title = str(spec.get("title", "Endless Highway"))
	dual_control_active = false
	slalom_enabled = false

	if mode_id == RRModes.MODE_LEVELS:
		var req_sector := int(variant_param) if variant_param != null else sector_index
		sector_index = clampi(req_sector, 1, RRModes.get_sector_count())
		var sec := RRModes.get_sector_spec(sector_index)
		sector_title = str(sec["title"])
		forced_biome = str(sec["biome"])
		weather = str(sec["weather"])
		target_distance_m = float(sec["target_distance_m"])
		boss_enabled = bool(sec["boss_enabled"])
		slalom_enabled = bool(sec["slalom_enabled"])
	elif mode_id == RRModes.MODE_MISSIONS:
		var m_id := str(variant_param) if variant_param != null else mission_variant
		mission_variant = m_id if RRModes.MISSION_CATALOG.has(m_id) else "boss_escape"
		var mspec := RRModes.get_mission_spec(mission_variant)
		sector_title = str(mspec["title"])
		forced_biome = str(mspec["biome"])
		weather = str(mspec["weather"])
		target_distance_m = float(mspec["target_distance_m"])
		boss_enabled = bool(mspec["boss_enabled"])
		dual_control_active = bool(mspec["dual_control"])
		slalom_enabled = bool(mspec["slalom_enabled"])

	_stats = effective_stats if not effective_stats.is_empty() else {
		"color": "#FF3B30",
		"accel": 1.0,
		"handling": 1.0,
		"boost_drain_scale": 1.0,
		"boost_mult": 1.0,
		"shields": 0,
		"magnet_radius_m": 1.6,
	}

	rng.reseed(initial_seed)
	traffic_gen.reset(1)
	player = RRVehicleState.create(0, "hero", 1, 0.0, RRConfig.BASE_CRUISE_SPEED_MPS)
	player.color_hex = str(_stats.get("color", "#FF3B30"))
	escort = (
		RRVehicleState.create(99, "coupe", 2, 1.5, RRConfig.BASE_CRUISE_SPEED_MPS)
		if dual_control_active
		else null
	)
	if escort != null:
		escort.x_m = -player.x_m
		escort.color_hex = "#22D3EE"
	traffic.clear()
	pickups.clear()
	slalom_gates.clear()
	pending_events.clear()

	distance_m = 0.0
	road_scroll_m = 0.0
	score = 0
	run_credits = 0
	combo = 1
	near_misses = 0
	elapsed_s = 0.0
	speed_mps = RRConfig.BASE_CRUISE_SPEED_MPS
	boost_meter = 1.0
	shield_charges = int(_stats.get("shields", 0))
	invuln_s = 0.0
	camera_trauma = 0.0
	difficulty = 0.0
	boss_phase = "idle"
	boss_timer_s = 4.2
	boss_lanes.clear()
	ghost_tick = 0
	_accumulator_s = 0.0
	_combo_timer_s = 0.0
	_pickup_dist_m = 26.0
	_gate_dist_m = 42.0


func start_run(
	run_seed: int = 1337,
	selected_mode: String = "endless",
	effective_stats: Dictionary = {},
	record_replay: bool = true,
	variant_param: Variant = null,
) -> void:
	reset(run_seed, selected_mode, effective_stats, variant_param)
	state = PlayState.PLAYING
	if record_replay:
		replay_recorder = RRReplay.new()
		replay_recorder.begin_record(run_seed, selected_mode, _stats)
	else:
		replay_recorder = null


func set_ghost_trace(trace: Array[Dictionary]) -> void:
	ghost_trace = trace
	ghost_tick = 0


func pop_events() -> Array[String]:
	var copy := pending_events.duplicate()
	pending_events.clear()
	return copy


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
	ghost_tick += 1
	difficulty = clampf(distance_m / 2400.0, 0.0, 1.0)
	camera_trauma = maxf(0.0, camera_trauma - 2.2 * dt)
	invuln_s = maxf(0.0, invuln_s - dt)

	if _combo_timer_s > 0.0:
		_combo_timer_s = maxf(0.0, _combo_timer_s - dt)
		if _combo_timer_s <= 0.0:
			combo = 1

	var steer := float(input_dict.get("steer", 0.0))
	var want_boost := bool(input_dict.get("boost", false))
	var want_brake := bool(input_dict.get("brake", false))
	if replay_recorder != null:
		replay_recorder.record_tick(steer, want_boost, want_brake)

	_update_speed(dt, want_boost, want_brake)
	var prev_px := player.x_m
	var prev_pz := player.z_m
	player.step_lateral(steer, float(_stats.get("handling", 1.0)), dt)
	if escort != null:
		escort.step_lateral(-steer, float(_stats.get("handling", 1.0)), dt)
		escort.z_m = 1.6

	var dz := speed_mps * dt
	distance_m += dz
	road_scroll_m += dz
	score += int(round(dz * 2.0 * float(combo)))
	if score > best_score:
		best_score = score

	if not _step_traffic_and_hits(dt, prev_px, prev_pz):
		return
	_step_pickups(dt, dz)
	_step_slalom_gates(dz)
	_step_boss(dt)

	for i in range(traffic.size() - 1, -1, -1):
		if traffic[i].z_m < RRConfig.DESPAWN_BEHIND_M:
			traffic.remove_at(i)
	traffic_gen.advance_and_spawn(dz, difficulty, speed_mps, traffic, rng)
	_check_mode_goals(dt)


func _update_speed(dt: float, want_boost: bool, want_brake: bool) -> void:
	var accel := float(_stats.get("accel", 1.0))
	var boost_mult := float(_stats.get("boost_mult", 1.0))
	var drain := float(_stats.get("boost_drain_scale", 1.0))
	var base_target := lerpf(RRConfig.BASE_CRUISE_SPEED_MPS, RRConfig.MAX_CRUISE_SPEED_MPS, difficulty)
	base_target *= (0.95 + 0.05 * accel)
	if want_boost and boost_meter > 0.05:
		base_target += RRConfig.BOOST_BONUS_MPS * boost_mult
		boost_meter = maxf(0.0, boost_meter - 0.38 * drain * dt)
	else:
		boost_meter = minf(1.0, boost_meter + 0.14 * dt)
		if want_brake:
			base_target = maxf(RRConfig.BASE_MIN_SPEED_MPS, base_target - RRConfig.BRAKE_PENALTY_MPS)
	speed_mps = lerpf(speed_mps, base_target, clampf(4.2 * accel * dt, 0.0, 1.0))
	player.speed_mps = speed_mps


func _step_traffic_and_hits(dt: float, prev_px: float, prev_pz: float) -> bool:
	for obs in traffic:
		var prev_oz := obs.z_m
		obs.z_m -= (speed_mps - obs.speed_mps) * dt
		if invuln_s <= 0.0 and RRCollision.check_swept_aabb(prev_px, prev_pz, player, obs, prev_oz):
			return _handle_impact()
		if RRCollision.check_near_miss(player, obs):
			obs.near_missed = true
			near_misses += 1
			combo = mini(10, combo + 1)
			_combo_timer_s = 3.2
			score += 120 * combo
			run_credits += 5
			if score > best_score:
				best_score = score
			boost_meter = minf(1.0, boost_meter + 0.16)
			camera_trauma = maxf(camera_trauma, 0.28)
			pending_events.append("near_miss")
	return true


func _handle_impact() -> bool:
	if shield_charges > 0:
		shield_charges -= 1
		invuln_s = 1.6
		camera_trauma = 0.55
		pending_events.append("shield")
		return true
	state = PlayState.CRASHED
	camera_trauma = 1.0
	pending_events.append("crash")
	return false


func _step_pickups(dt: float, dz: float) -> void:
	var magnet_r := float(_stats.get("magnet_radius_m", 1.6))
	for i in range(pickups.size() - 1, -1, -1):
		var p: Dictionary = pickups[i]
		p["z_m"] = float(p["z_m"]) - dz
		var dx := player.x_m - float(p["x_m"])
		var d_z := player.z_m - float(p["z_m"])
		var dist := sqrt(dx * dx + d_z * d_z)
		if dist < magnet_r and dist > 0.05:
			p["x_m"] = float(p["x_m"]) + (dx / dist) * 14.0 * dt
			p["z_m"] = float(p["z_m"]) + (d_z / dist) * 14.0 * dt
		if absf(player.x_m - float(p["x_m"])) < 1.35 and absf(player.z_m - float(p["z_m"])) < 2.2:
			_collect_pickup(p)
			pickups.remove_at(i)
		elif (
			escort != null
			and absf(escort.x_m - float(p["x_m"])) < 1.45
			and absf(escort.z_m - float(p["z_m"])) < 2.4
		):
			_collect_pickup(p)
			pickups.remove_at(i)
		elif float(p["z_m"]) < RRConfig.DESPAWN_BEHIND_M:
			pickups.remove_at(i)

	_pickup_dist_m -= dz
	if _pickup_dist_m <= 0.0:
		_pickup_dist_m = rng.next_range_f(24.0, 40.0)
		var open := RRFairTrafficGen.compute_passable_lanes(
			traffic,
			RRConfig.SPAWN_AHEAD_M - 12.0,
			RRConfig.SPAWN_AHEAD_M + 12.0
		)
		var lane := open[rng.pick_index(open.size())] if not open.is_empty() else 1
		pickups.append({
			"kind": "coin" if rng.next_float() < 0.78 else "boost",
			"x_m": RRConfig.lane_center_m(lane),
			"z_m": RRConfig.SPAWN_AHEAD_M,
		})


func _collect_pickup(p: Dictionary) -> void:
	if str(p["kind"]) == "coin":
		run_credits += 25
		score += 50 * combo
	else:
		boost_meter = minf(1.0, boost_meter + 0.30)
	if score > best_score:
		best_score = score
	pending_events.append("pickup")


func _step_slalom_gates(dz: float) -> void:
	if not slalom_enabled:
		return
	for i in range(slalom_gates.size() - 1, -1, -1):
		var g: Dictionary = slalom_gates[i]
		g["z_m"] = float(g["z_m"]) - dz
		if not bool(g["passed"]) and absf(float(g["z_m"]) - player.z_m) < 2.2:
			if absf(player.x_m - float(g["x_m"])) <= float(g["width_m"]) * 0.52:
				g["passed"] = true
				combo = mini(10, combo + 1)
				_combo_timer_s = 3.8
				score += 250 * combo
				run_credits += 15
				if score > best_score:
					best_score = score
				pending_events.append("pickup")
		if float(g["z_m"]) < RRConfig.DESPAWN_BEHIND_M:
			slalom_gates.remove_at(i)

	_gate_dist_m -= dz
	if _gate_dist_m <= 0.0:
		_gate_dist_m = 62.0
		var open := RRFairTrafficGen.compute_passable_lanes(
			traffic,
			RRConfig.SPAWN_AHEAD_M - 10.0,
			RRConfig.SPAWN_AHEAD_M + 10.0
		)
		var lane := (
			open[rng.pick_index(open.size())]
			if not open.is_empty()
			else rng.pick_index(RRConfig.LANE_COUNT)
		)
		slalom_gates.append({
			"x_m": RRConfig.lane_center_m(lane),
			"z_m": RRConfig.SPAWN_AHEAD_M,
			"width_m": 3.4,
			"passed": false,
		})


func _step_boss(dt: float) -> void:
	if not boss_enabled:
		return
	boss_timer_s -= dt
	if boss_phase == "idle" and boss_timer_s <= 0.0:
		boss_phase = "warn"
		boss_timer_s = 1.6
		boss_lanes.clear()
		var first_lane := rng.pick_index(RRConfig.LANE_COUNT)
		boss_lanes.append(first_lane)
		if RRConfig.LANE_COUNT >= 4 and rng.next_float() < 0.45:
			boss_lanes.append((first_lane + 2) % RRConfig.LANE_COUNT)
	elif boss_phase == "warn" and boss_timer_s <= 0.0:
		boss_phase = "strike"
		boss_timer_s = 0.65
		if invuln_s <= 0.0 and boss_lanes.has(player.lane):
			_handle_impact()
	elif boss_phase == "strike" and boss_timer_s <= 0.0:
		boss_phase = "idle"
		boss_timer_s = 3.8
		boss_lanes.clear()


func _check_mode_goals(dt: float) -> void:
	if mode_id == RRModes.MODE_TIME_TRIAL:
		time_remaining_s = maxf(0.0, time_remaining_s - dt)
		if time_remaining_s <= 0.0:
			state = PlayState.COMPLETED
			run_credits += 150
			pending_events.append("victory")
	elif target_distance_m > 0.0 and distance_m >= target_distance_m:
		state = PlayState.COMPLETED
		run_credits += 250
		if mode_id == RRModes.MODE_LEVELS and sector_index < RRModes.get_sector_count():
			sector_index += 1
		pending_events.append("victory")


func to_snapshot() -> Dictionary:
	var obs_list: Array[Dictionary] = []
	for obs in traffic:
		obs_list.append(obs.to_dict())
	var ghost_data := {}
	if ghost_tick > 0 and ghost_tick <= ghost_trace.size():
		var g: Dictionary = ghost_trace[ghost_tick - 1]
		ghost_data = {
			"x_m": float(g.get("x_m", 0.0)),
			"z_m": float(g.get("dist_m", 0.0)) - distance_m,
			"heading_rad": float(g.get("heading_rad", 0.0)),
		}
	return {
		"state": state,
		"mode_id": mode_id,
		"weather": weather,
		"biome": forced_biome,
		"sector_index": sector_index,
		"sector_title": sector_title,
		"mission_variant": mission_variant,
		"dual_control_active": dual_control_active,
		"slalom_enabled": slalom_enabled,
		"distance_m": distance_m,
		"target_distance_m": target_distance_m,
		"time_remaining_s": time_remaining_s,
		"road_scroll_m": road_scroll_m,
		"score": score,
		"best_score": best_score,
		"run_credits": run_credits,
		"combo": combo,
		"near_misses": near_misses,
		"speed_kmh": int(round(speed_mps * 3.6)),
		"boost_meter": boost_meter,
		"shield_charges": shield_charges,
		"invuln_s": invuln_s,
		"camera_trauma": camera_trauma,
		"difficulty": difficulty,
		"boss_enabled": boss_enabled,
		"boss_phase": boss_phase,
		"boss_lanes": boss_lanes.duplicate(),
		"player": player.to_dict(),
		"escort": escort.to_dict() if escort != null else {},
		"traffic": obs_list,
		"pickups": pickups.duplicate(true),
		"slalom_gates": slalom_gates.duplicate(true),
		"ghost": ghost_data,
	}

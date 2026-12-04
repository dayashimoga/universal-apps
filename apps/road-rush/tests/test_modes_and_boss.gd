extends GutTest


func test_all_five_modes_listed_and_daily_seed_deterministic() -> void:
	var ids := RRModes.list_ids()
	assert_eq(ids.size(), 5, "Expected 5 playable modes")
	assert_has(ids, RRModes.MODE_ENDLESS)
	assert_has(ids, RRModes.MODE_LEVELS)
	assert_has(ids, RRModes.MODE_MISSIONS)
	assert_has(ids, RRModes.MODE_TIME_TRIAL)
	assert_has(ids, RRModes.MODE_DAILY)

	var s1 := RRModes.compute_daily_seed("2026-12-04")
	var s2 := RRModes.compute_daily_seed("2026-12-04")
	var s3 := RRModes.compute_daily_seed("2026-12-05")
	assert_eq(s1, s2, "Daily seed deterministic for identical ISO date")
	assert_ne(s1, s3, "Daily seed changes across dates")


func test_time_trial_completes_at_timer_expiry() -> void:
	var sim := RRSimulation.new(909)
	sim.start_run(909, RRModes.MODE_TIME_TRIAL)
	sim.time_remaining_s = 0.05
	for _i in range(10):
		sim.step(RRConfig.FIXED_DT, {"steer": 0.0, "boost": false, "brake": false})
	assert_eq(sim.state, RRSimulation.PlayState.COMPLETED)
	assert_gt(float(sim.run_credits), 100.0, "Completion awards bonus credits")


func test_boss_escape_warns_before_striking_and_leaves_safe_lanes() -> void:
	var sim := RRSimulation.new(404)
	sim.start_run(404, RRModes.MODE_MISSIONS)
	assert_true(sim.boss_enabled, "Missions enable Boss Escape Juggernaut")
	sim.boss_timer_s = 0.02
	sim.step(RRConfig.FIXED_DT * 2.0, {"steer": 0.0, "boost": false, "brake": false})
	assert_eq(sim.boss_phase, "warn", "Boss telegraphs warn phase before strike")
	assert_lt(float(sim.boss_lanes.size()), float(RRConfig.LANE_COUNT - 1))

extends GutTest


func test_ready_playing_pause_crash_and_restart_lifecycle() -> void:
	var sim := RRSimulation.new(42)
	assert_eq(sim.state, RRSimulation.PlayState.READY)
	sim.step(0.1, {"steer": 0.0, "boost": false, "brake": false})
	assert_eq(sim.distance_m, 0.0, "READY state does not advance")

	sim.start_run(42)
	assert_eq(sim.state, RRSimulation.PlayState.PLAYING)
	for _i in range(30):
		sim.step(RRConfig.FIXED_DT, {"steer": 0.0, "boost": false, "brake": false})
	assert_gt(sim.distance_m, 10.0, "PLAYING advances distance")

	sim.toggle_pause()
	var paused_dist := sim.distance_m
	sim.step(0.5, {"steer": 0.0, "boost": false, "brake": false})
	assert_eq(sim.distance_m, paused_dist, "PAUSED freezes simulation")
	sim.toggle_pause()

	# Force a direct crash by placing an obstacle overlapping hero.
	var blocker := RRVehicleState.create(99, "truck", sim.player.lane, 0.0, 10.0)
	blocker.x_m = sim.player.x_m
	sim.traffic.append(blocker)
	sim.step(RRConfig.FIXED_DT, {"steer": 0.0, "boost": false, "brake": false})
	assert_eq(sim.state, RRSimulation.PlayState.CRASHED, "Direct hit transitions to CRASHED")

	var snap := sim.to_snapshot()
	assert_has(snap, "speed_kmh")
	assert_has(snap, "player")
	assert_has(snap, "traffic")

	sim.start_run(43)
	assert_eq(sim.state, RRSimulation.PlayState.PLAYING)
	assert_eq(sim.distance_m, 0.0, "Restart resets distance cleanly")


func test_boost_and_brake_affect_speed_and_boost_meter() -> void:
	var sim := RRSimulation.new(55)
	sim.start_run(55)
	for _i in range(40):
		sim.step(RRConfig.FIXED_DT, {"steer": 0.0, "boost": true, "brake": false})
	var boosted_speed := sim.speed_mps
	assert_gt(boosted_speed, RRConfig.BASE_CRUISE_SPEED_MPS + 3.0)
	assert_lt(sim.boost_meter, 1.0)

	for _i in range(60):
		sim.step(RRConfig.FIXED_DT, {"steer": 0.0, "boost": false, "brake": true})
	assert_lt(sim.speed_mps, boosted_speed, "Braking slows down relative to boost")
	assert_gt(sim.boost_meter, 0.75, "Boost meter recharges while not boosting")


func test_near_miss_increases_combo_and_best_score() -> void:
	var sim := RRSimulation.new(88)
	sim.start_run(88)
	var obs := RRVehicleState.create(5, "coupe", 2, 0.2, 20.0)
	var hit_hw := (sim.player.width_m + obs.width_m) * 0.5 * RRConfig.HITBOX_FORGIVENESS
	obs.x_m = sim.player.x_m + hit_hw + 0.35
	sim.traffic.append(obs)
	sim.step(RRConfig.FIXED_DT, {"steer": 0.0, "boost": false, "brake": false})
	assert_eq(sim.near_misses, 1, "Near miss increments counter")
	assert_eq(sim.combo, 2, "Near miss increments combo multiplier")
	assert_gt(float(sim.best_score), 200.0, "Best score reflects near-miss bonus")


func test_sixty_fps_simulation_frame_budget() -> void:
	var sim := RRSimulation.new(1234)
	sim.start_run(1234, RRModes.MODE_MISSIONS)
	var t0_usec := Time.get_ticks_usec()
	for i in range(600):
		sim.step(RRConfig.FIXED_DT, {"steer": sin(float(i) * 0.05), "boost": true, "brake": false})
	var elapsed_ms := float(Time.get_ticks_usec() - t0_usec) / 1000.0
	# 600 ticks (10 simulated seconds at 60 FPS) must execute well under 500 ms (~0.8 ms/frame).
	assert_lt(elapsed_ms, 500.0, "600 simulation ticks exceeded 500ms budget")

extends GutTest


func test_ten_thousand_ticks_always_preserve_passable_corridor() -> void:
	for run_seed in [101, 2026, 9001]:
		var gen := RRFairTrafficGen.new()
		var rng := RRSeededRng.new(run_seed)
		var traffic: Array[RRVehicleState] = []
		var dist_m := 0.0
		var speed := RRConfig.BASE_CRUISE_SPEED_MPS

		for tick in range(3400):
			var diff := clampf(dist_m / 2400.0, 0.0, 1.0)
			var dz := speed * RRConfig.FIXED_DT
			dist_m += dz
			for obs in traffic:
				obs.z_m -= (speed - obs.speed_mps) * RRConfig.FIXED_DT
			for i in range(traffic.size() - 1, -1, -1):
				if traffic[i].z_m < RRConfig.DESPAWN_BEHIND_M:
					traffic.remove_at(i)

			var spawned := gen.advance_and_spawn(dz, diff, speed, traffic, rng)
			if not spawned.is_empty():
				var spawn_z := RRConfig.SPAWN_AHEAD_M
				var half_w := RRConfig.SAFE_CORRIDOR_WINDOW_M
				var open := RRFairTrafficGen.compute_passable_lanes(
					traffic,
					spawn_z - half_w,
					spawn_z + half_w
				)
				assert_gt(
					float(open.size()),
					0.0,
					"Seed %d tick %d produced zero open lanes" % [run_seed, tick]
				)


func test_identical_seeds_produce_deterministic_snapshots() -> void:
	var a := RRSimulation.new(777)
	var b := RRSimulation.new(777)
	a.start_run(777)
	b.start_run(777)

	for tick in range(300):
		var steer_val := 0.6 if (tick % 90) < 30 else -0.4
		var inp := {"steer": steer_val, "boost": tick > 150, "brake": false}
		a.step(RRConfig.FIXED_DT, inp)
		b.step(RRConfig.FIXED_DT, inp)

	assert_eq(a.distance_m, b.distance_m, "Distances must match for identical seed")
	assert_eq(a.score, b.score, "Scores must match for identical seed")
	assert_eq(a.traffic.size(), b.traffic.size(), "Traffic counts must match")

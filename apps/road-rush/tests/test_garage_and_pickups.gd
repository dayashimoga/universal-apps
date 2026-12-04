extends GutTest


func test_vehicle_unlock_selection_and_stat_upgrades_affect_stats() -> void:
	var g := RRGarage.new()
	assert_eq(g.selected_vehicle, "crimson_viper")
	assert_false(g.unlock_or_select("cyan_phantom"), "Insufficient credits blocked")

	g.credits = 2000
	assert_true(g.unlock_or_select("cyan_phantom"), "Unlocks when credits suffice")
	assert_eq(g.selected_vehicle, "cyan_phantom")
	assert_eq(g.credits, 1550)

	var before := g.compute_effective_stats()
	assert_true(g.buy_upgrade("handling"), "Buys handling Lv1")
	assert_true(g.buy_upgrade("shield"), "Buys shield Lv1")
	var after := g.compute_effective_stats()
	assert_gt(float(after["handling"]), float(before["handling"]))
	assert_eq(int(after["shields"]), 1)


func test_shield_absorbs_crash_with_invulnerability_window() -> void:
	var sim := RRSimulation.new(212)
	sim.start_run(212, RRModes.MODE_ENDLESS, {"shields": 1, "handling": 1.0, "accel": 1.0})
	var blocker := RRVehicleState.create(77, "truck", sim.player.lane, 0.0, 10.0)
	blocker.x_m = sim.player.x_m
	sim.traffic.append(blocker)

	sim.step(RRConfig.FIXED_DT, {"steer": 0.0, "boost": false, "brake": false})
	assert_eq(sim.state, RRSimulation.PlayState.PLAYING, "Shield prevents immediate crash")
	assert_eq(sim.shield_charges, 0, "Consumes 1 shield")
	assert_gt(sim.invuln_s, 1.0, "Grants brief invulnerability")
	var evs := sim.pop_events()
	assert_has(evs, "shield")


func test_magnet_pulls_pickups_and_grants_credits_and_boost() -> void:
	var sim := RRSimulation.new(313)
	sim.start_run(313, RRModes.MODE_ENDLESS, {"magnet_radius_m": 4.0})
	sim.pickups.append({"kind": "coin", "x_m": sim.player.x_m + 1.1, "z_m": 0.3})
	sim.pickups.append({"kind": "boost", "x_m": sim.player.x_m, "z_m": 0.2})
	sim.boost_meter = 0.5
	sim.step(RRConfig.FIXED_DT, {"steer": 0.0, "boost": false, "brake": false})
	assert_gt(float(sim.run_credits), 20.0, "Coin pickup credits added")
	assert_gt(sim.boost_meter, 0.70, "Boost cell refills boost meter")

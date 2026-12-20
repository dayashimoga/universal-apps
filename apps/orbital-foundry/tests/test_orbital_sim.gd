extends GutTest
## Tests 60 Hz Velocity-Verlet physics, symplectic energy stability, and trajectory prediction.


func test_symplectic_orbit_energy_stability_and_zero_drift() -> void:
	var puzzle := {
		"id": "ORBIT-CHECK",
		"emitter": {"x": 0.0, "y": 5.0, "vx": 2.4, "vy": 0.0, "count": 1, "interval_ticks": 1},
		"wells": [{"id": "w0", "x": 0.0, "y": 0.0, "mu": 28.0, "radius": 0.5, "softening": 0.1}],
		"kilns": [{"id": "k0", "x": 50.0, "y": 50.0, "radius": 0.5, "required": 1}],
	}
	var sim_a := OFOrbitalSim.new()
	sim_a.load_puzzle(puzzle)
	sim_a.step_tick()
	var e0: float = sim_a.total_energy_joules()
	for _i in range(300):
		sim_a.step_tick()
	var e1: float = sim_a.total_energy_joules()
	var drift: float = absf(e1 - e0) / maxf(absf(e0), 1.0)
	assert_true(drift < 0.02, "Velocity-Verlet orbit energy drift < 2%% (got %.4f)" % drift)
	assert_eq(sim_a.collision_events.size(), 0, "Orbit stays clear of asteroid core")

	var sim_b := OFOrbitalSim.new()
	sim_b.load_puzzle(puzzle)
	for _i in range(301):
		sim_b.step_tick()
	assert_eq(sim_a.state_hash(), sim_b.state_hash(), "Zero floating-point drift across replays")


func test_trajectory_predictor_matches_full_sim_and_warns_collision() -> void:
	var safe_puzzle := OFPuzzlePack.get_puzzle_by_id("OF-02")
	var pred: Dictionary = OFTrajectoryPredictor.predict(
		safe_puzzle, safe_puzzle["reference_blueprint"], 180
	)
	assert_true(bool(pred["ok"]), "Predictor returned ok")
	assert_true(bool(pred["predicted_solved"]), "Predictor forecasts OF-02 solve")
	assert_false(bool(pred["collision_warning"]), "No collision warning on safe OF-02")
	assert_gt((pred["paths"] as Array).size(), 0, "Recorded trajectory path points")

	var sim := OFOrbitalSim.new()
	sim.load_puzzle(safe_puzzle, safe_puzzle["reference_blueprint"])
	for _t in range(180):
		sim.step_tick()
	assert_eq(str(pred["end_hash"]), sim.state_hash(), "Predictor end hash matches live simulation")

	var crash_puzzle := {
		"id": "CRASH-CHECK",
		"emitter": {"x": -6.0, "y": 0.0, "vx": 6.0, "vy": 0.0, "count": 1, "interval_ticks": 1},
		"obstacles": [{"id": "o1", "x": 0.0, "y": 0.0, "radius": 1.0}],
		"kilns": [{"id": "k1", "x": 8.0, "y": 0.0, "radius": 1.0, "required": 1}],
	}
	var cpred: Dictionary = OFTrajectoryPredictor.predict(crash_puzzle, [], 180)
	assert_true(bool(cpred["collision_warning"]), "Predictor flags hull collision")
	assert_eq(str(cpred["first_collision"]["reason"]), "hull_impact", "Reason is hull_impact")


func test_splitter_reheats_cooling_ore_and_rejects_bad_blueprint() -> void:
	var puzzle := {
		"id": "SPLIT-CHECK",
		"emitter": {"x": -8.0, "y": 0.0, "vx": 4.0, "vy": 0.0, "count": 1, "interval_ticks": 1},
		"kilns": [{"id": "k1", "x": 20.0, "y": 20.0, "radius": 1.0, "required": 1}],
	}
	var sim := OFOrbitalSim.new()
	var bad: Dictionary = sim.load_puzzle(puzzle, [{"type": "laser_catapult"}])
	assert_false(bool(bad["ok"]), "Rejects unknown contraption type")

	sim.load_puzzle(
		puzzle,
		[{"type": "splitter", "x": -1.0, "y": 0.0, "radius": 0.85, "split_angle_deg": 20.0}],
	)
	var pre_split_temp := 1.0
	for _t in range(180):
		sim.step_tick()
		if sim.ores.size() == 1:
			pre_split_temp = float(sim.ores[0]["temp"])
		elif sim.ores.size() >= 2:
			break
	assert_eq(sim.ores.size(), 2, "Splitter produced two daughter ore packets")
	assert_true(
		float(sim.ores[0]["temp"]) > pre_split_temp,
		"Splitter reheated cooled ore packet"
	)

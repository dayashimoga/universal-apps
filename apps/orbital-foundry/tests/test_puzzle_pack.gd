extends GutTest
## Proves all 15 handcrafted puzzles + endless sectors solve cleanly with zero replay drift.


func test_all_fifteen_handcrafted_puzzles_solve_and_replay_deterministically() -> void:
	var puzzles: Array[Dictionary] = OFPuzzlePack.get_puzzles()
	assert_eq(puzzles.size(), 15, "Puzzle pack contains exactly 15 handcrafted sectors")

	for p in puzzles:
		var pid: String = str(p["id"])
		var bp: Array = p["reference_blueprint"]
		var max_ticks: int = int(p["max_ticks"])

		var sim_a := OFOrbitalSim.new()
		var ok_a: Dictionary = sim_a.load_puzzle(p, bp)
		assert_true(bool(ok_a["ok"]), "%s blueprint loads cleanly" % pid)
		sim_a.run_ticks(max_ticks)
		assert_true(sim_a.is_solved(), "%s solves with reference blueprint (cap=%d/%d, lost=%d)" % [
			pid, sim_a.captured_total(), sim_a.required_total(), sim_a.lost_count
		])
		assert_true(sim_a.cycle_time <= max_ticks, "%s completes within max_ticks" % pid)

		var sim_b := OFOrbitalSim.new()
		sim_b.load_puzzle(p, bp)
		sim_b.run_ticks(max_ticks)
		assert_eq(sim_a.state_hash(), sim_b.state_hash(), "%s replay hash identical" % pid)


func test_endless_sectors_are_deterministic_and_solvable() -> void:
	for seed_val in [42, 1337, 9001, 20260]:
		var sec_a: Dictionary = OFPuzzlePack.generate_endless_sector(seed_val)
		var sec_b: Dictionary = OFPuzzlePack.generate_endless_sector(seed_val)
		assert_eq(
			sec_a["kilns"][0]["x"], sec_b["kilns"][0]["x"],
			"Endless seed %d deterministic" % seed_val
		)
		var sim := OFOrbitalSim.new()
		sim.load_puzzle(sec_a, sec_a["reference_blueprint"])
		sim.run_ticks(int(sec_a["max_ticks"]))
		assert_true(sim.is_solved(), "Endless seed %d solves cleanly" % seed_val)

extends GutTest
## Tests S3-P3.2-SP1 launcher recoil, collision X marker, kiln iris & 3-Star Victory Modal.


func test_recoil_collision_marker_and_victory_modal_stars() -> void:
	var renderer := OFOrbitalRenderer3D.new()
	renderer.ensure_initialized()
	renderer.trigger_launch_recoil()
	assert_almost_eq(renderer.launch_recoil, 1.0, 0.001, "Launcher recoil triggered")

	renderer.trigger_collision_marker(Vector2(1.5, -0.5))
	assert_gt(renderer.collision_marker_timer, 0.5, "Crimson X collision marker active")
	renderer.sync_state(0.2, OFOrbitalSim.new(), {})
	assert_lt(renderer.launch_recoil, 1.0, "Recoil decays smoothly")
	renderer.free()

	var hud := OFFoundryHud.new()
	var p: Dictionary = OFPuzzlePack.get_puzzle_by_id("OF-01")
	var sim := OFOrbitalSim.new()
	sim.load_puzzle(p, p["reference_blueprint"])
	sim.run_ticks(int(p["max_ticks"]))
	var stars: int = hud.show_victory_modal(p, sim.get_metrics())
	assert_true(stars >= 2, "OF-01 reference earns at least 2/3 stars (got %d)" % stars)
	hud.free()


func test_first_five_progressive_sectors_solve_and_of01_hint() -> void:
	var renderer := OFOrbitalRenderer3D.new()
	renderer.ensure_initialized()
	for pid in ["OF-01", "OF-02", "OF-03", "OF-04", "OF-05"]:
		var p: Dictionary = OFPuzzlePack.get_puzzle_by_id(pid)
		var sim := OFOrbitalSim.new()
		sim.load_puzzle(p, p["reference_blueprint"])
		renderer.sync_state(0.016, sim, {})
		if pid == "OF-01":
			assert_true(renderer.is_of01_hint_visible(), "OF-01 shows diegetic hint")
		sim.run_ticks(int(p["max_ticks"]))
		assert_true(sim.is_solved(), "%s solves cleanly" % pid)
	renderer.free()

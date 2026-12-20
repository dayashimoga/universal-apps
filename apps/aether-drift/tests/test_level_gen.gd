extends GutTest


func test_solvable_reachability_invariant_across_three_seeds_ten_thousand_ticks() -> void:
	var seeds: Array[int] = [42, 1337, 9001]
	for seed_val in seeds:
		var gen: ADLevelGen = ADLevelGen.new()
		gen.reset(seed_val, Vector2(180.0, 220.0))
		var sim: ADGrappleSim = ADGrappleSim.new()
		sim.reset(Vector2(120.0, 300.0), 138.0)

		for _tick in range(10000):
			gen.generate_ahead(sim.pos.x + 1200.0)
			if not sim.latched:
				var nearest: Dictionary = gen.find_nearest_anchor(sim.pos, ADLevelGen.MAX_SWING_ARC)
				if bool(nearest["ok"]):
					var anc: Dictionary = nearest["anchor"]
					sim.try_latch(anc["pos"], int(anc["id"]))
			sim.step({"move_x": 1.0, "use_floor_plane": true, "floor_y": 540.0})
			if sim.latched and sim.pos.x > sim.anchor_pos.x + 120.0:
				sim.release_grapple()

		var report: Dictionary = gen.verify_reachability()
		assert_true(bool(report["ok"]), "Seed %d had unreachable gap" % seed_val)
		assert_eq(int(report["violations"]), 0)
		assert_true(float(report["max_gap"]) <= ADLevelGen.MAX_ANCHOR_GAP + 0.001, "Gap within 0.85x")


func test_generator_is_deterministic_for_identical_seeds() -> void:
	var g1: ADLevelGen = ADLevelGen.new()
	var g2: ADLevelGen = ADLevelGen.new()
	g1.reset(2026)
	g2.reset(2026)
	g1.generate_ahead(4000.0)
	g2.generate_ahead(4000.0)
	assert_eq(g1.anchors.size(), g2.anchors.size())
	for i in range(g1.anchors.size()):
		assert_eq(g1.anchors[i]["pos"], g2.anchors[i]["pos"])
		assert_eq(g1.anchors[i]["beat_offset"], g2.anchors[i]["beat_offset"])

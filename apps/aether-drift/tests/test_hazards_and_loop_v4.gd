extends GutTest


func test_barriers_generated_deterministically_with_clearance() -> void:
	var g1: ADLevelGen = ADLevelGen.new()
	var g2: ADLevelGen = ADLevelGen.new()
	g1.reset(1337, Vector2(220.0, 180.0))
	g2.reset(1337, Vector2(220.0, 180.0))
	g1.generate_ahead(4500.0)
	g2.generate_ahead(4500.0)

	assert_gt(g1.barriers.size(), 3)
	assert_eq(g1.barriers.size(), g2.barriers.size())
	for i in range(g1.barriers.size()):
		assert_eq(float(g1.barriers[i]["x"]), float(g2.barriers[i]["x"]))
		assert_eq(float(g1.barriers[i]["y_top"]), float(g2.barriers[i]["y_top"]))
		for a in g1.anchors:
			var a_pos: Vector2 = a["pos"]
			assert_true(absf(float(g1.barriers[i]["x"]) - a_pos.x) >= 56.0, "Barrier clears anchor")


func test_void_abyss_loss_and_instant_reset() -> void:
	var sim: ADGrappleSim = ADGrappleSim.new()
	sim.reset(Vector2(140.0, 480.0), ADGrappleSim.SECTOR_BPMS[0])
	assert_eq(sim.run_state, "playing")

	for _i in range(40):
		sim.step({"use_floor_plane": false, "check_hazards": true, "floor_y": 540.0})
		if sim.run_state == "lost":
			break

	assert_eq(sim.run_state, "lost")
	assert_eq(sim.loss_reason, "abyss")
	var frozen_pos: Vector2 = sim.pos
	sim.step({"move_x": 1.0, "check_hazards": true})
	assert_eq(sim.pos, frozen_pos)

	sim.reset(Vector2(140.0, 260.0), ADGrappleSim.SECTOR_BPMS[0])
	assert_eq(sim.run_state, "playing")
	assert_eq(sim.loss_reason, "")
	assert_eq(sim.dash_cooldown_s, 0.0)


func test_barrier_collision_loss_vs_phase_dash_slice_and_cooldown() -> void:
	var sim: ADGrappleSim = ADGrappleSim.new()
	sim.reset(Vector2(500.0, 260.0), 120.0)
	var barriers: Array[Dictionary] = [{
		"id": 0,
		"x": 500.0,
		"y_top": 180.0,
		"y_bottom": 360.0,
		"width": 28.0,
		"sliced": false,
	}]

	var hit: Dictionary = sim.check_barrier_collisions(barriers)
	assert_true(bool(hit["hit_barrier"]))
	assert_eq(sim.run_state, "lost")
	assert_eq(sim.loss_reason, "barrier")

	# Now reset and slice through with Phase-Dash
	sim.reset(Vector2(500.0, 260.0), 120.0)
	barriers[0]["sliced"] = false
	var dash_ok: Dictionary = sim.trigger_phase_dash(1.0)
	assert_true(bool(dash_ok["ok"]))
	var dash_blocked: Dictionary = sim.trigger_phase_dash(1.0)
	assert_false(bool(dash_blocked["ok"]))

	var slice: Dictionary = sim.check_barrier_collisions(barriers)
	assert_true(bool(slice["sliced_barrier"]))
	assert_false(bool(slice["hit_barrier"]))
	assert_eq(sim.run_state, "playing")
	assert_eq(sim.barriers_sliced, 1)
	assert_gt(sim.score, 0)
	assert_gt(sim.beat_clock.multiplier, 1.0)
	assert_true(bool(barriers[0]["sliced"]))

	# Cooldown expires after 0.650s (40 ticks at 60Hz)
	for _t in range(40):
		sim.step({"use_floor_plane": true, "floor_y": 540.0})
	assert_almost_eq(sim.dash_cooldown_s, 0.0, 0.001)
	var dash_again: Dictionary = sim.trigger_phase_dash(1.0)
	assert_true(bool(dash_again["ok"]))


func test_bpm_sector_escalation_and_run_summary() -> void:
	var sim: ADGrappleSim = ADGrappleSim.new()
	sim.reset(Vector2(0.0, 260.0), ADGrappleSim.SECTOR_BPMS[0])
	assert_eq(sim.beat_clock.bpm, 120.0)

	sim.pos = Vector2(1010.0 * ADGrappleSim.PX_PER_METER, 260.0)
	sim.prev_pos = sim.pos
	sim.step({"use_floor_plane": true, "floor_y": 540.0})
	assert_eq(sim.sector_index, 1)
	assert_eq(sim.beat_clock.bpm, 132.0)

	sim.pos = Vector2(2020.0 * ADGrappleSim.PX_PER_METER, 260.0)
	sim.prev_pos = sim.pos
	sim.step({"use_floor_plane": true, "floor_y": 540.0})
	assert_eq(sim.sector_index, 2)
	assert_eq(sim.beat_clock.bpm, 145.0)

	sim.score = 900
	var summary: Dictionary = sim.get_run_summary(500)
	assert_true(bool(summary["new_best"]))
	assert_eq(int(summary["personal_best"]), 900)
	assert_eq(int(summary["sector"]), 3)
	assert_eq(float(summary["bpm"]), 145.0)
	assert_true(summary.has("beat_accuracy_pct"))
	assert_true(summary.has("max_multiplier"))
	assert_true(summary.has("distance_m"))

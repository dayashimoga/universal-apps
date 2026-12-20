extends GutTest
## Tests S3-P3.1-SP2 contraption gizmo drag/ring, 3-color trajectory arc & live parity.


func test_gizmo_drag_and_outer_ring_snap() -> void:
	var parts: Array = [
		{"type": "well", "x": 0.0, "y": -2.0, "mu": 24.0, "radius": 0.8},
	]
	var hit_core: Dictionary = OFContraptionGizmo.hit_test(parts, Vector2(0.1, -2.1))
	assert_eq(int(hit_core["index"]), 0)
	assert_eq(str(hit_core["mode"]), "move")

	var hit_ring: Dictionary = OFContraptionGizmo.hit_test(parts, Vector2(1.5, -2.0))
	assert_eq(str(hit_ring["mode"]), "ring")

	var mv: Dictionary = OFContraptionGizmo.apply_drag(parts, 0, "move", Vector2(1.48, -1.52))
	assert_true(bool(mv["ok"]))
	assert_almost_eq(float(parts[0]["x"]), 1.5, 0.001)
	assert_almost_eq(float(parts[0]["y"]), -1.5, 0.001)

	var rng_res: Dictionary = OFContraptionGizmo.apply_drag(parts, 0, "ring", Vector2(4.0, -1.5))
	assert_true(bool(rng_res["ok"]))
	assert_gt(float(parts[0]["mu"]), 24.0, "Outer ring drag scales gravity well strength")


func test_three_color_arc_and_deterministic_ghost_launch_parity() -> void:
	var renderer := OFOrbitalRenderer3D.new()
	renderer.ensure_initialized()

	# 1. Kiln-locked (#22C55E) on OF-02 reference blueprint
	var p_ok: Dictionary = OFPuzzlePack.get_puzzle_by_id("OF-02")
	var sim_ok := OFOrbitalSim.new()
	sim_ok.load_puzzle(p_ok, p_ok["reference_blueprint"])
	var pred_ok: Dictionary = OFTrajectoryPredictor.predict(
		p_ok, p_ok["reference_blueprint"], 180
	)
	assert_true(bool(pred_ok["predicted_solved"]))
	renderer.sync_state(0.016, sim_ok, pred_ok)
	assert_eq(renderer.last_arc_color, OFOrbitalRenderer3D.LOCKED_ARC_COLOR)

	# Verify exact hash parity between ghost predictor and live 60 Hz simulation.
	for _t in range(180):
		sim_ok.step_tick()
	assert_eq(str(pred_ok["end_hash"]), sim_ok.state_hash(), "Ghost == live 60 Hz state hash")

	# 2. Clear un-locked (#38BDF8)
	var p_clear := {
		"id": "CLEAR",
		"emitter": {"x": -8.0, "y": 4.0, "vx": 5.0, "vy": 0.0, "count": 1, "interval_ticks": 1},
		"kilns": [{"id": "k1", "x": 0.0, "y": -5.0, "radius": 1.0, "required": 1}],
	}
	var pred_clear: Dictionary = OFTrajectoryPredictor.predict(p_clear, [], 120)
	renderer.sync_state(0.016, sim_ok, pred_clear)
	assert_eq(renderer.last_arc_color, OFOrbitalRenderer3D.SAFE_ARC_COLOR)

	# 3. Collision (#F43F5E)
	var p_warn := {
		"id": "WARN",
		"emitter": {"x": -6.0, "y": 0.0, "vx": 6.0, "vy": 0.0, "count": 1, "interval_ticks": 1},
		"obstacles": [{"id": "o1", "x": 0.0, "y": 0.0, "radius": 1.0}],
		"kilns": [{"id": "k1", "x": 8.0, "y": 0.0, "radius": 1.0, "required": 1}],
	}
	var pred_warn: Dictionary = OFTrajectoryPredictor.predict(p_warn, [], 120)
	renderer.sync_state(0.016, sim_ok, pred_warn)
	assert_eq(renderer.last_arc_color, OFOrbitalRenderer3D.WARN_ARC_COLOR)
	assert_true(renderer.has_warning_diamond)
	renderer.free()

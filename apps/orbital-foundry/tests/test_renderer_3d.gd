extends GutTest
## Verifies Orbital Foundry shaders, snap-to-orbit magnetism, arc colors, and kiln capture juice.


func test_renderer_shaders_snap_magnetism_arcs_and_kiln_juice() -> void:
	var renderer := OFOrbitalRenderer3D.new()
	renderer._ready()
	renderer.sync_state(0.016, OFOrbitalSim.new(), {})

	assert_true(
		ResourceLoader.exists("res://src/render/shaders/gravity_well.gdshader"),
		"gravity_well.gdshader exists"
	)
	assert_true(
		ResourceLoader.exists("res://src/render/shaders/molten_ore.gdshader"),
		"molten_ore.gdshader exists"
	)

	var p_safe: Dictionary = OFPuzzlePack.get_puzzle_by_id("OF-06")
	var sim := OFOrbitalSim.new()
	sim.load_puzzle(p_safe, p_safe["reference_blueprint"])
	var pred_safe: Dictionary = OFTrajectoryPredictor.predict(
		p_safe, p_safe["reference_blueprint"], 180
	)
	renderer.sync_state(0.016, sim, pred_safe)
	assert_eq(
		renderer.last_arc_color, OFOrbitalRenderer3D.LOCKED_ARC_COLOR,
		"Kiln-locked solved trajectory renders emerald #22C55E"
	)
	assert_false(renderer.has_warning_diamond, "No warning diamond on safe route")

	var snap: Dictionary = renderer.compute_snap_target(Vector2(0.0, 0.75), sim.wells, 1.2)
	assert_true(bool(snap["snapped"]), "Magnetically snaps near gravity orbit ring")
	renderer.update_drag_preview(snap["pos"], true, int(snap["harmonic"]), 0.016)
	assert_eq(renderer.last_snap_harmonic, 1, "Harmonic click index recorded")

	var crash_puzzle := {
		"id": "CR",
		"emitter": {"x": -6.0, "y": 0.0, "vx": 6.0, "vy": 0.0, "count": 1, "interval_ticks": 1},
		"obstacles": [{"id": "o1", "x": 0.0, "y": 0.0, "radius": 1.0}],
		"kilns": [{"id": "k1", "x": 8.0, "y": 0.0, "radius": 1.0, "required": 1}],
	}
	var pred_warn: Dictionary = OFTrajectoryPredictor.predict(crash_puzzle, [], 180)
	renderer.sync_state(0.016, sim, pred_warn)
	assert_eq(
		renderer.last_arc_color, OFOrbitalRenderer3D.WARN_ARC_COLOR,
		"Collision prediction shifts arc to #F43F5E"
	)
	assert_true(renderer.has_warning_diamond, "Pulsing warning diamond placed at impact")

	renderer.trigger_kiln_capture(Vector2(6.0, 0.1))
	assert_eq(renderer.kiln_flash_frames, 2, "Kiln triggers 2-frame capture flash")
	assert_almost_eq(renderer.kiln_iris_closure, 1.0, 0.001, "Kiln iris aperture closes")

	assert_true(renderer.get_p99_ms() <= 16.67, "Expected p99 <= 16.67ms")
	renderer.free()

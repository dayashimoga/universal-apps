extends GutTest


func test_shaders_exist_and_have_expected_uniforms() -> void:
	var pulse_path: String = "res://src/render/shaders/beat_pulse.gdshader"
	var pulse_txt: String = FileAccess.get_file_as_string(pulse_path)
	assert_true(pulse_txt.contains("beat_phase"), "beat_pulse uniform missing")
	assert_true(pulse_txt.contains("pow("), "exponential decay missing")

	var warp_path: String = "res://src/render/shaders/speed_warp.gdshader"
	var warp_txt: String = FileAccess.get_file_as_string(warp_path)
	assert_true(warp_txt.contains("reduced_motion"), "reduced_motion gate missing")
	assert_true(warp_txt.contains("reduced_flash"), "reduced_flash gate missing")
	assert_true(warp_txt.contains("600.0") and warp_txt.contains("800.0"), "speed clamp missing")


func test_squash_stretch_pluck_hitstop_and_perf_budget() -> void:
	var renderer: ADRenderer3D = ADRenderer3D.new()
	var sim: ADGrappleSim = ADGrappleSim.new()
	sim.reset(Vector2(100.0, 260.0), 132.0)
	var gen: ADLevelGen = ADLevelGen.new()
	gen.reset(42, Vector2(180.0, 180.0))
	gen.generate_ahead(2000.0)

	renderer.trigger_launch_squash()
	var r1: Dictionary = renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors)
	var s1: Vector2 = r1["scale"]
	assert_lt(s1.x, 1.0)
	assert_gt(s1.y, 1.0)

	renderer.trigger_land_squash()
	var r2: Dictionary = renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors)
	var s2: Vector2 = r2["scale"]
	assert_gt(s2.x, 1.0)
	assert_lt(s2.y, 1.0)

	# Critically damped recovery converges back near (1, 1)
	for _i in range(45):
		renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors)
	var settled: Dictionary = renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors)
	var ss: Vector2 = settled["scale"]
	assert_almost_eq(ss.x, 1.0, 0.08)
	assert_almost_eq(ss.y, 1.0, 0.08)

	# Hit-stop & pluck on PERFECT latch
	renderer.trigger_latch_fx("PERFECT", Vector3(3.6, 2.8, 0.0))
	var hs: Dictionary = renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors)
	assert_true(bool(hs["hitstop_active"]), "PERFECT hit-stop should be active")
	for _j in range(12):
		renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors)
	var post_hs: Dictionary = renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors)
	assert_false(bool(post_hs["hitstop_active"]), "hit-stop must expire after 33ms")

	# Reduced motion gates warp factor to 0.0 even at high speed
	sim.vel = Vector2(1400.0, 0.0)
	renderer.reduced_motion = true
	var rm_res: Dictionary = renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors)
	assert_almost_eq(float(rm_res["warp_factor"]), 0.0, 0.0001)
	renderer.reduced_motion = false
	var fast_res: Dictionary = renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors)
	assert_almost_eq(float(fast_res["warp_factor"]), 1.0, 0.001)

	var perf: Dictionary = renderer.get_perf_summary()
	assert_true(float(perf["p99_ms"]) <= 16.67, "Expected p99 <= 16.67ms")
	renderer.free()

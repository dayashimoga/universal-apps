extends GutTest


func test_beat_clock_perfect_window_and_timing_hints() -> void:
	var clock: ADBeatClock = ADBeatClock.new(120.0)
	assert_true(clock.is_perfect_window())

	clock.step(0.020)
	var p: Dictionary = clock.grade_input()
	assert_eq(str(p["timing_hint"]), "PERFECT")
	assert_eq(clock.last_timing_hint, "PERFECT")

	# 70ms after beat: GOOD
	clock.step(0.050)
	assert_false(clock.is_perfect_window())
	var g: Dictionary = clock.grade_input()
	assert_eq(str(g["timing_hint"]), "GOOD")

	# 160ms after beat: LATE
	clock.step(0.090)
	var late_res: Dictionary = clock.grade_input()
	assert_eq(str(late_res["label"]), "MISS")
	assert_eq(str(late_res["timing_hint"]), "LATE")

	# 380ms after beat (120ms before next 500ms beat): EARLY
	clock.step(0.220)
	var early_res: Dictionary = clock.grade_input()
	assert_eq(str(early_res["label"]), "MISS")
	assert_eq(str(early_res["timing_hint"]), "EARLY")


func test_hud_grade_popups_and_momentum_dock() -> void:
	var hud: ADAetherHud = ADAetherHud.new()
	hud._ready()
	hud.update_hud(250, 2.5, "NONE", 0.1, Vector2(400.0, 320.0))
	assert_ne(hud._streak_label.text, "NONE")
	assert_true(hud._momentum_readout.text.contains("2.50x"))
	assert_almost_eq(
		hud._momentum_fill.size.x,
		ADAetherHud.MOMENTUM_BAR_W * (2.5 / ADBeatClock.MAX_MULTIPLIER),
		0.5,
	)

	hud.show_grade_popup("PERFECT", "PERFECT", 0.25, Vector2(500.0, 300.0))
	assert_true(hud._popup_labels[0].visible)
	assert_eq(hud._popup_labels[0].text, "PERFECT! +0.25x")
	var start_y: float = hud._popup_labels[0].position.y

	hud.tick_popups(0.25)
	assert_lt(hud._popup_labels[0].position.y, start_y)
	assert_lt(hud._popup_labels[0].modulate.a, 1.0)

	hud.tick_popups(0.50)
	assert_false(hud._popup_labels[0].visible)

	hud.show_grade_popup("MISS", "EARLY", 0.0, Vector2(500.0, 300.0))
	assert_eq(hud._popup_labels[1].text, "EARLY")
	hud.free()


func test_renderer_beat_ring_flash_and_onboarding_keycap() -> void:
	var renderer: ADRenderer3D = ADRenderer3D.new()
	renderer._ready()
	var sim: ADGrappleSim = ADGrappleSim.new()
	sim.reset(Vector2(140.0, 260.0), 120.0)
	var gen: ADLevelGen = ADLevelGen.new()
	gen.reset(1337, Vector2(220.0, 180.0))
	gen.generate_ahead(2000.0)

	# t = 0 is inside PERFECT window -> ring + core gold
	renderer.reduced_flash = false
	renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors, gen.barriers)
	assert_true(renderer._next_anchor_ring.visible)
	assert_true(renderer._next_anchor_core.visible)
	assert_gt(renderer._next_ring_mat.albedo_color.r, 0.9)

	# Reduced flash suppresses gold strobe
	renderer.reduced_flash = true
	renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors, gen.barriers)
	assert_lt(renderer._next_ring_mat.albedo_color.r, 0.3)

	# Anchor #1 onboarding keycap toggles cleanly
	renderer.set_onboarding_visible(true, Vector2(220.0, 180.0))
	assert_true(renderer._onboarding_root.visible)
	assert_eq(renderer._onboarding_label.text, "[HOLD SPACE TO SWING]")
	renderer.set_onboarding_visible(false)
	assert_false(renderer._onboarding_root.visible)
	renderer.free()

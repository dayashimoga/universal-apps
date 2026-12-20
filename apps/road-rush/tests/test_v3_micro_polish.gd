extends GutTest
## Tests SP19.1.1 hit-stop ramp, critically damped springs, Doppler pass-by, and tire-slip audio.


func test_hitstop_on_shield_shatter_and_crash_resets_timescale() -> void:
	var fx := RRFxDirector3D.new()
	fx.trigger_event("shield", Vector3.ZERO, "high", false)
	assert_true(fx.is_hitstop_active(), "Shield shatter activates 50ms hit-stop")
	assert_almost_eq(Engine.time_scale, RRFxDirector3D.HITSTOP_TIME_SCALE, 0.01)
	assert_almost_eq(fx.get_hitstop_remaining_s(), 0.05, 0.005)
	assert_eq(fx.get_trigger_count("hitstop"), 1)

	fx.step_hitstop(0.06)
	assert_false(fx.is_hitstop_active(), "Hit-stop completes after 50ms")
	assert_almost_eq(Engine.time_scale, 1.0, 0.01)

	fx.trigger_event("crash", Vector3.ZERO, "high", false)
	assert_true(fx.is_hitstop_active(), "Crash activates hit-stop")
	fx.reset_hitstop()
	assert_almost_eq(Engine.time_scale, 1.0, 0.01)
	fx.free()


func test_critically_damped_spring_drives_roll_and_boost_pitch() -> void:
	var bridge := RRRendererBridge.new()
	var r3d := bridge.get_renderer_3d()
	for _i in range(45):
		bridge.render_snapshot({
			"road_scroll_m": float(_i) * 1.2,
			"speed_kmh": 150.0,
			"boosting": true,
			"dt": 1.0 / 60.0,
			"player": {"x_m": 0.0, "heading_rad": 0.4, "color": "#FF3B30"},
			"traffic": [],
		})
	var roll_deg: float = r3d.get_hero_roll_deg()
	var pitch_deg: float = r3d.get_hero_pitch_deg()
	assert_true(roll_deg <= -10.0 and roll_deg >= -14.05, "Chassis roll tracks toward -14 deg")
	assert_true(pitch_deg <= -3.0 and pitch_deg >= -4.55, "Boost pitch tracks toward -4.5 deg")
	bridge.reset_fx()
	assert_almost_eq(r3d.get_hero_roll_deg(), 0.0, 0.01)
	assert_almost_eq(r3d.get_hero_pitch_deg(), 0.0, 0.01)
	bridge.free()


func test_doppler_passby_and_tire_slip_audio_layers() -> void:
	var sfx := RRSfxEngine.new()
	sfx.trigger_doppler_passby(55.0)
	assert_eq(sfx.doppler_count, 1)
	assert_almost_eq(sfx.last_doppler_pitch_start, 1.35, 0.01)
	assert_almost_eq(sfx.last_doppler_pitch_end, 0.72, 0.01)

	sfx.trigger_tire_slip(12.0)
	assert_eq(sfx.tire_slip_count, 1)
	assert_gt(sfx.last_tire_slip_intensity, 0.5)
	sfx.free()

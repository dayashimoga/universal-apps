extends GutTest


func test_bpm_clamping_and_interval() -> void:
	var clock: ADBeatClock = ADBeatClock.new(90.0)
	assert_eq(clock.bpm, ADBeatClock.MIN_BPM)
	clock.set_bpm(220.0)
	assert_eq(clock.bpm, ADBeatClock.MAX_BPM)
	clock.set_bpm(120.0)
	assert_almost_eq(clock.beat_interval_s(), 0.5, 0.0001)


func test_grade_windows_and_multiplier_scaling() -> void:
	var clock: ADBeatClock = ADBeatClock.new(120.0)
	# At t=0.02s (20ms after beat): PERFECT
	clock.step(0.02)
	var perfect_res: Dictionary = clock.grade_input()
	assert_eq(perfect_res["label"], "PERFECT")
	assert_almost_eq(float(perfect_res["multiplier"]), 1.25, 0.001)

	# Push to 0.07s (70ms after beat): GOOD
	clock.step(0.05)
	var good_res: Dictionary = clock.grade_input()
	assert_eq(good_res["label"], "GOOD")
	assert_almost_eq(float(good_res["multiplier"]), 1.35, 0.001)

	# Push to 0.25s (half-beat): MISS
	clock.step(0.18)
	var miss_res: Dictionary = clock.grade_input()
	assert_eq(miss_res["label"], "MISS")
	assert_lt(float(miss_res["multiplier"]), 1.35)
	assert_eq(int(miss_res["streak"]), 0)

	# Cap multiplier at 4.0x
	clock.reset(120.0)
	for _i in range(20):
		var cap_res: Dictionary = clock.grade_input()
		assert_true(float(cap_res["multiplier"]) <= ADBeatClock.MAX_MULTIPLIER, "Multiplier capped")
	assert_almost_eq(clock.multiplier, ADBeatClock.MAX_MULTIPLIER, 0.001)

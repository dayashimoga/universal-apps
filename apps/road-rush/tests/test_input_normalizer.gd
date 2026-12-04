extends GutTest


func test_deadzone_rescaling_and_sensitivity() -> void:
	var norm := RRInputNormalizer.new()
	norm.deadzone = 0.2
	norm.sensitivity = 1.0
	assert_eq(norm.apply_deadzone(0.15), 0.0, "Values inside deadzone clamp to 0")
	assert_almost_eq(norm.apply_deadzone(1.0), 1.0, 0.001, "Full deflection stays 1.0")
	assert_almost_eq(norm.apply_deadzone(0.6), 0.5, 0.001, "Midrange rescales linearly")


func test_touch_keyboard_and_invert_clamping() -> void:
	var norm := RRInputNormalizer.new()
	norm.touch_left_active = true
	var out := norm.normalize_actions(-1.0, -0.9, true, false)
	assert_eq(out["steer"], -1.0, "Combined steering clamps to -1.0")
	assert_true(out["boost"], "Boost passes through")

	norm.invert_steering = true
	var inv := norm.normalize_actions(0.0, 0.0, false, true)
	assert_eq(inv["steer"], 1.0, "Invert steering flips left touch to +1.0")
	assert_true(inv["brake"], "Brake passes through")


func test_swipe_decay_reduces_toward_zero() -> void:
	var norm := RRInputNormalizer.new()
	norm.swipe_steer = 0.8
	norm.decay_swipe(0.1)
	assert_lt(norm.swipe_steer, 0.8, "Swipe decays toward 0 over time")

class_name RRInputNormalizer
extends RefCounted

var deadzone: float = 0.18
var sensitivity: float = 1.0
var touch_left_active: bool = false
var touch_right_active: bool = false
var swipe_steer: float = 0.0
var invert_steering: bool = false


func apply_deadzone(raw_value: float) -> float:
	var mag := absf(raw_value)
	if mag <= deadzone:
		return 0.0
	var scaled := (mag - deadzone) / maxf(0.001, 1.0 - deadzone)
	return clampf(signf(raw_value) * scaled * sensitivity, -1.0, 1.0)


func decay_swipe(dt: float) -> void:
	swipe_steer = move_toward(swipe_steer, 0.0, 4.5 * dt)


func normalize_actions(
	keyboard_steer: float,
	joy_axis: float,
	want_boost: bool,
	want_brake: bool
) -> Dictionary:
	var touch_dir := 0.0
	if touch_left_active:
		touch_dir -= 1.0
	if touch_right_active:
		touch_dir += 1.0

	var filtered_joy := apply_deadzone(joy_axis)
	var raw_sum := keyboard_steer * sensitivity + filtered_joy + touch_dir + swipe_steer
	var combined := clampf(raw_sum, -1.0, 1.0)
	if invert_steering:
		combined = -combined

	return {
		"steer": combined,
		"boost": want_boost,
		"brake": want_brake,
	}

class_name GutTest
extends RefCounted

var _assertions: int = 0
var _failures: Array[String] = []


func before_all() -> void:
	pass


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func after_all() -> void:
	pass


func reset_counters() -> void:
	_assertions = 0
	_failures.clear()


func get_assertion_count() -> int:
	return _assertions


func get_failures() -> Array[String]:
	return _failures.duplicate()


func _record(ok: bool, msg: String) -> void:
	_assertions += 1
	if not ok:
		_failures.append(msg)


func assert_true(cond: bool, msg: String = "Expected true") -> void:
	_record(cond, msg)


func assert_false(cond: bool, msg: String = "Expected false") -> void:
	_record(not cond, msg)


func assert_eq(got: Variant, expected: Variant, msg: String = "") -> void:
	var ok: bool = (got == expected)
	var detail := "%s (got=%s, expected=%s)" % [msg, str(got), str(expected)]
	_record(ok, detail if msg != "" else "Expected %s == %s" % [str(got), str(expected)])


func assert_ne(got: Variant, unexpected: Variant, msg: String = "") -> void:
	var ok: bool = (got != unexpected)
	var detail := "%s (got=%s, unexpected=%s)" % [msg, str(got), str(unexpected)]
	_record(ok, detail if msg != "" else "Expected %s != %s" % [str(got), str(unexpected)])


func assert_gt(got: float, threshold: float, msg: String = "") -> void:
	var ok := got > threshold
	_record(ok, msg if msg != "" else "Expected %s > %s" % [str(got), str(threshold)])


func assert_lt(got: float, threshold: float, msg: String = "") -> void:
	var ok := got < threshold
	_record(ok, msg if msg != "" else "Expected %s < %s" % [str(got), str(threshold)])


func assert_almost_eq(got: float, expected: float, eps: float, msg: String = "") -> void:
	var ok := absf(got - expected) <= eps
	_record(
		ok,
		msg if msg != "" else "Expected %s within %s of %s" % [str(got), str(eps), str(expected)]
	)


func assert_between(got: float, low: float, high: float, msg: String = "") -> void:
	var ok := got >= low and got <= high
	_record(ok, msg if msg != "" else "Expected %s in [%s, %s]" % [str(got), str(low), str(high)])


func assert_has(container: Variant, item: Variant, msg: String = "") -> void:
	var ok: bool = (item in container)
	_record(ok, msg if msg != "" else "Expected container to contain %s" % str(item))


func pass_test(_msg: String = "") -> void:
	_assertions += 1


func fail_test(msg: String = "Explicit test failure") -> void:
	_record(false, msg)

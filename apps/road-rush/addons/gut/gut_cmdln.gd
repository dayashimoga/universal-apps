extends SceneTree

const GutTestScript := preload("res://addons/gut/test.gd")
const TEST_DIR := "res://tests"


func _initialize() -> void:
	var code := _run_all_tests()
	quit(code)


func _collect_test_files(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		var full := dir_path.path_join(entry)
		if dir.current_is_dir() and not entry.begins_with("."):
			out.append_array(_collect_test_files(full))
		elif entry.begins_with("test_") and entry.ends_with(".gd"):
			out.append(full)
		entry = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


func _run_all_tests() -> int:
	var files := _collect_test_files(TEST_DIR)
	if files.is_empty():
		printerr("GUT ERROR: No test files found under ", TEST_DIR)
		return 1

	var total_tests := 0
	var passed_tests := 0
	var failed_tests := 0
	var total_assertions := 0

	for path in files:
		var script := load(path) as GDScript
		if script == null:
			printerr("FAIL load: ", path)
			failed_tests += 1
			continue
		var suite: Variant = script.new()
		if not is_instance_of(suite, GutTestScript):
			printerr("FAIL suite does not extend GutTest: ", path)
			failed_tests += 1
			continue
		var gut_suite: Object = suite
		print("\n=== Suite: ", path, " ===")
		gut_suite.call("before_all")
		for method_info in gut_suite.get_method_list():
			var mname: String = method_info["name"]
			if not mname.begins_with("test_"):
				continue
			total_tests += 1
			gut_suite.call("reset_counters")
			gut_suite.call("before_each")
			gut_suite.call(mname)
			gut_suite.call("after_each")
			var asserts_n: int = int(gut_suite.call("get_assertion_count"))
			total_assertions += asserts_n
			var errs: Array = gut_suite.call("get_failures")
			if errs.is_empty():
				passed_tests += 1
				print("  [PASS] ", mname, " (", asserts_n, " asserts)")
			else:
				failed_tests += 1
				printerr("  [FAIL] ", mname)
				for err in errs:
					printerr("    - ", err)
		gut_suite.call("after_all")

	print("\n----------------------------------------")
	print(
		"Suites: %d | Tests: %d | Passed: %d | Failed: %d | Assertions: %d"
		% [files.size(), total_tests, passed_tests, failed_tests, total_assertions]
	)
	return 0 if (failed_tests == 0 and total_tests > 0) else 1

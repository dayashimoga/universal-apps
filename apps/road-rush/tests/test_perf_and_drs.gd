extends GutTest
## Tests SP19.1.2 rolling 300-frame profiler, DRS step-down, and 3-biome benchmark report.


func test_profiler_percentiles_and_drs_step_down() -> void:
	var bridge := RRRendererBridge.new()
	var r3d := bridge.get_renderer_3d()
	for i in range(320):
		r3d.perf_profiler.record_sample(10.0 + float(i % 5), 12)
	var stats: Dictionary = r3d.perf_profiler.get_percentiles()
	assert_eq(int(stats["sample_count"]), 300, "Rolling window caps at 300 frames")
	assert_almost_eq(float(stats["p50_ms"]), 12.0, 0.5)
	assert_eq(int(stats["max_draw_calls"]), 12)

	# Simulate frame pressure > 15.0ms p95 -> DRS steps 1.0 -> 0.85 -> 0.75 and halves particles.
	r3d.perf_profiler.reset()
	for _i in range(100):
		r3d.perf_profiler.record_sample(16.2, 40)
	var s1: Dictionary = r3d.evaluate_drs()
	assert_almost_eq(float(s1["scale"]), 0.85, 0.001)
	assert_almost_eq(float(s1["particle_ratio"]), 0.5, 0.001)

	var s2: Dictionary = r3d.evaluate_drs()
	assert_almost_eq(float(s2["scale"]), 0.75, 0.001)
	assert_almost_eq(float(s2["particle_ratio"]), 0.25, 0.001)

	r3d.reset_drs()
	assert_almost_eq(r3d.drs_scale, 1.0, 0.001)
	bridge.free()


func test_benchmark_runs_all_three_biomes_and_emits_perf_report() -> void:
	var bridge := RRRendererBridge.new()
	var r3d := bridge.get_renderer_3d()
	var out_path := "res://perf_report.json"
	var report: Dictionary = RRPerfProfiler.run_benchmark(r3d, out_path, 1.0)
	assert_eq((report["biomes"] as Array).size(), 3, "Profiles all 3 biomes")
	assert_true(bool(report["within_budget"]), "Benchmark p99 <= 16.67ms")
	assert_true(FileAccess.file_exists(out_path), "perf_report.json emitted")
	bridge.free()

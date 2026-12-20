class_name RRPerfProfiler
extends RefCounted
## Rolling 300-frame latency & draw-call profiler with deterministic 3-biome --benchmark runner.

const WINDOW_SIZE := 300
const FRAME_BUDGET_P99_MS := 16.67
const BIOME_SPECS := [
	{"name": "Synthwave Canyon", "key": "canyon", "scroll_base": 0.0, "seed": 1001},
	{"name": "Cyber Metropolis", "key": "metropolis", "scroll_base": 600.0, "seed": 2002},
	{"name": "Storm Overpass", "key": "storm", "scroll_base": 1200.0, "seed": 3003},
]

var _frame_ms: PackedFloat32Array = PackedFloat32Array()
var _draw_calls: PackedInt32Array = PackedInt32Array()
var _write_idx: int = 0


func reset() -> void:
	_frame_ms.clear()
	_draw_calls.clear()
	_write_idx = 0


func record_sample(ms: float, draw_calls: int = -1) -> void:
	var dc: int = draw_calls
	if dc < 0:
		dc = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if _frame_ms.size() < WINDOW_SIZE:
		_frame_ms.append(ms)
		_draw_calls.append(dc)
	else:
		_frame_ms[_write_idx] = ms
		_draw_calls[_write_idx] = dc
		_write_idx = (_write_idx + 1) % WINDOW_SIZE


func get_percentiles() -> Dictionary:
	var n: int = _frame_ms.size()
	if n == 0:
		return {
			"sample_count": 0,
			"p50_ms": 0.0,
			"p95_ms": 0.0,
			"p99_ms": 0.0,
			"avg_draw_calls": 0.0,
			"max_draw_calls": 0,
		}
	var sorted_ms: Array[float] = []
	for v in _frame_ms:
		sorted_ms.append(v)
	sorted_ms.sort()

	var sum_dc: int = 0
	var max_dc: int = 0
	for dc in _draw_calls:
		sum_dc += dc
		if dc > max_dc:
			max_dc = dc

	var i50: int = mini(n - 1, int(floor(float(n - 1) * 0.50)))
	var i95: int = mini(n - 1, int(floor(float(n - 1) * 0.95)))
	var i99: int = mini(n - 1, int(floor(float(n - 1) * 0.99)))
	return {
		"sample_count": n,
		"p50_ms": snappedf(sorted_ms[i50], 0.001),
		"p95_ms": snappedf(sorted_ms[i95], 0.001),
		"p99_ms": snappedf(sorted_ms[i99], 0.001),
		"avg_draw_calls": snappedf(float(sum_dc) / float(n), 0.1),
		"max_draw_calls": max_dc,
	}


static func run_benchmark(
	renderer: RRRendererBridge3D,
	out_path: String = "perf_report.json",
	sim_seconds_per_biome: float = 10.0,
) -> Dictionary:
	var ticks: int = maxi(60, int(round(sim_seconds_per_biome * 60.0)))
	var biome_reports: Array[Dictionary] = []
	var max_p99: float = 0.0

	for spec in BIOME_SPECS:
		var prof := RRPerfProfiler.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = int(spec["seed"])
		var scroll: float = float(spec["scroll_base"])
		var biome_key: String = str(spec["key"])

		for t in range(ticks):
			scroll += 0.72
			var hx: float = sin(float(t) * 0.04) * 3.2
			var snap := {
				"road_scroll_m": scroll,
				"biome": biome_key,
				"speed_kmh": 140.0 + sin(float(t) * 0.03) * 20.0,
				"weather": "neon_rain" if biome_key == "storm" else "clear",
				"dt": 1.0 / 60.0,
				"player": {"x_m": hx, "heading_rad": cos(float(t) * 0.04) * 0.18, "color": "#FF3B30"},
				"traffic": [
					{
						"x_m": float((rng.randi() % 4) - 1) * 2.8,
						"z_m": 25.0 + float((t * 3) % 85),
						"heading_rad": 0.0,
						"archetype": "sedan",
						"color": "#38BDF8",
					},
				],
			}
			var t0: int = Time.get_ticks_usec()
			renderer.render_snapshot(snap)
			var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
			prof.record_sample(elapsed_ms)

		var pct: Dictionary = prof.get_percentiles()
		pct["biome"] = str(spec["name"])
		pct["biome_key"] = biome_key
		pct["ticks"] = ticks
		biome_reports.append(pct)
		if float(pct["p99_ms"]) > max_p99:
			max_p99 = float(pct["p99_ms"])

	var report := {
		"schema": "road-rush-perf-v1",
		"biomes": biome_reports,
		"overall_p99_ms": snappedf(max_p99, 0.001),
		"budget_p99_ms": FRAME_BUDGET_P99_MS,
		"within_budget": max_p99 <= FRAME_BUDGET_P99_MS,
		"drs_state": renderer.get_drs_state(),
	}
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	return report

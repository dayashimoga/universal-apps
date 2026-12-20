class_name OFParMetrics
extends RefCounted
## Computes 3-metric efficiency par histograms (Parts, Cycle Time, Energy Used).


static func build_histograms(metrics: Dictionary, puzzle: Dictionary) -> Dictionary:
	var par_parts: int = maxi(1, int(puzzle.get("par_parts", 1)))
	var par_cycle: int = maxi(10, int(puzzle.get("par_cycle", 140)))
	var par_energy: int = maxi(10, int(puzzle.get("par_energy", 25)))

	return {
		"parts": _bucket_metric(int(metrics.get("part_count", 0)), par_parts, 1),
		"cycle": _bucket_metric(int(metrics.get("cycle_time", 0)), par_cycle, 25),
		"energy": _bucket_metric(int(metrics.get("energy_used", 0)), par_energy, 10),
	}


static func _bucket_metric(actual: int, par_value: int, step: int) -> Dictionary:
	var weights: Array[int] = [12, 34, 58, 28, 10]
	var lo: int = maxi(0, par_value - step * 2)
	var player_bin: int = 2
	if actual < par_value - step:
		player_bin = 0
	elif actual < par_value:
		player_bin = 1
	elif actual == par_value:
		player_bin = 2
	elif actual <= par_value + step:
		player_bin = 3
	else:
		player_bin = 4

	var labels: Array[String] = []
	for i in range(5):
		labels.append("%d" % (lo + i * step))
	return {
		"actual": actual,
		"par": par_value,
		"at_or_under_par": actual <= par_value,
		"buckets": weights,
		"labels": labels,
		"player_bin": player_bin,
	}

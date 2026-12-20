class_name OFTrajectoryPredictor
extends RefCounted
## Fast-forward 180-tick ghost simulator for real-time orbital arc previews.


static func predict(
	puzzle: Dictionary,
	placed_parts: Array = [],
	horizon_ticks: int = 180
) -> Dictionary:
	var sim := OFOrbitalSim.new()
	var load_res: Dictionary = sim.load_puzzle(puzzle, placed_parts)
	if not bool(load_res.get("ok", false)):
		return {
			"ok": false,
			"error": str(load_res.get("error", "load_failed")),
			"paths": [],
			"collision_warning": false,
			"first_collision": {},
			"predicted_captured": 0,
			"predicted_solved": false,
			"end_hash": "",
		}

	var track_map: Dictionary = {}
	for _t in range(horizon_ticks):
		sim.step_tick()
		for ore in sim.ores:
			var oid: int = int(ore["id"])
			if not track_map.has(oid):
				track_map[oid] = {
					"ore_id": oid,
					"points": PackedVector2Array(),
					"temps": PackedFloat32Array(),
					"status": str(ore["status"]),
				}
			var entry: Dictionary = track_map[oid]
			var pts: PackedVector2Array = entry["points"]
			var tmps: PackedFloat32Array = entry["temps"]
			var pos := Vector2(float(ore["x"]), float(ore["y"]))
			if bool(ore["active"]) or pts.is_empty() or pts[pts.size() - 1].distance_to(pos) > 0.01:
				pts.append(pos)
				tmps.append(float(ore["temp"]))
				entry["points"] = pts
				entry["temps"] = tmps
			entry["status"] = str(ore["status"])

	var paths: Array[Dictionary] = []
	var ids: Array = track_map.keys()
	ids.sort()
	for oid in ids:
		paths.append(track_map[oid])

	var first_col: Dictionary = {}
	if not sim.collision_events.is_empty():
		first_col = sim.collision_events[0].duplicate(true)

	return {
		"ok": true,
		"error": "",
		"paths": paths,
		"collision_warning": not sim.collision_events.is_empty(),
		"first_collision": first_col,
		"predicted_captured": sim.captured_total(),
		"predicted_solved": sim.is_solved(),
		"end_hash": sim.state_hash(),
		"metrics": sim.get_metrics(),
	}

class_name RRReplay
extends RefCounted

var seed_value: int = 1337
var mode_id: String = "endless"
var stats: Dictionary = {}
var frames: Array[Dictionary] = []


func begin_record(run_seed: int, run_mode: String, effective_stats: Dictionary) -> void:
	seed_value = run_seed
	mode_id = run_mode
	stats = effective_stats.duplicate()
	frames.clear()


func record_tick(steer: float, boost: bool, brake: bool) -> void:
	frames.append({
		"s": snappedf(steer, 0.001),
		"b": boost,
		"k": brake,
	})


func to_dict() -> Dictionary:
	return {
		"seed": seed_value,
		"mode": mode_id,
		"stats": stats.duplicate(),
		"frames": frames.duplicate(),
	}


static func from_dict(data: Dictionary) -> RRReplay:
	var r := RRReplay.new()
	r.seed_value = int(data.get("seed", 1337))
	r.mode_id = str(data.get("mode", "endless"))
	var st: Variant = data.get("stats", {})
	if st is Dictionary:
		r.stats = (st as Dictionary).duplicate()
	var fr: Variant = data.get("frames", [])
	if fr is Array:
		for item in fr:
			if item is Dictionary:
				r.frames.append((item as Dictionary).duplicate())
	return r


func build_ghost_player_positions() -> Array[Dictionary]:
	# Deterministic playback generating ghost checkpoints (x_m, z_m) per tick.
	var replay_sim := RRSimulation.new(seed_value)
	replay_sim.start_run(seed_value, mode_id, stats)
	var trace: Array[Dictionary] = []
	for f in frames:
		if replay_sim.state != RRSimulation.PlayState.PLAYING:
			break
		replay_sim.step(
			RRConfig.FIXED_DT,
			{
				"steer": float(f.get("s", 0.0)),
				"boost": bool(f.get("b", false)),
				"brake": bool(f.get("k", false)),
			}
		)
		trace.append({
			"x_m": replay_sim.player.x_m,
			"dist_m": replay_sim.distance_m,
			"heading_rad": replay_sim.player.heading_rad,
		})
	return trace

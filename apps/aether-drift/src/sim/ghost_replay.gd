class_name ADGhostReplay
extends RefCounted
## Deterministic tick-indexed ghost replay recorder and serializer.

var seed_value: int = 1337
var frames: Array[Dictionary] = []


func reset(run_seed: int = 1337) -> void:
	seed_value = run_seed
	frames.clear()


func record_frame(tick: int, pos: Vector2, grade: String = "NONE") -> void:
	frames.append({
		"t": tick,
		"x": snappedf(pos.x, 0.01),
		"y": snappedf(pos.y, 0.01),
		"g": grade,
	})


func sample_at_tick(target_tick: int) -> Dictionary:
	if frames.is_empty():
		return {"ok": false, "error": "empty_replay"}
	for frame in frames:
		if int(frame["t"]) >= target_tick:
			return {
				"ok": true,
				"pos": Vector2(float(frame["x"]), float(frame["y"])),
				"grade": str(frame["g"]),
			}
	var last: Dictionary = frames[frames.size() - 1]
	return {
		"ok": true,
		"pos": Vector2(float(last["x"]), float(last["y"])),
		"grade": str(last["g"]),
	}


func to_dict() -> Dictionary:
	return {"seed": seed_value, "frames": frames.duplicate(true)}


static func from_dict(raw: Dictionary) -> ADGhostReplay:
	var replay: ADGhostReplay = ADGhostReplay.new()
	replay.seed_value = int(raw.get("seed", 1337))
	var list_var: Variant = raw.get("frames", [])
	if list_var is Array:
		for item in list_var:
			if item is Dictionary:
				replay.frames.append(item.duplicate(true))
	return replay


func digest() -> String:
	return ADSaveStore.compute_sha256(JSON.stringify(to_dict(), "", true))

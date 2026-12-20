class_name OFContraptionGizmo
extends RefCounted
## Pure headless drag-and-drop & outer-ring radius/angle gizmo math with magnetic grid snapping.

const GRID_STEP: float = 0.5
const CORE_HIT_RADIUS: float = 1.05
const RING_INNER_RADIUS: float = 1.05
const RING_OUTER_RADIUS: float = 2.05


static func snap_to_grid(pos: Vector2, step: float = GRID_STEP) -> Vector2:
	return Vector2(snappedf(pos.x, step), snappedf(pos.y, step))


static func hit_test(parts: Array, world_pos: Vector2) -> Dictionary:
	for i in range(parts.size() - 1, -1, -1):
		var p: Dictionary = parts[i]
		var center := Vector2(float(p.get("x", 0.0)), float(p.get("y", 0.0)))
		var dist: float = world_pos.distance_to(center)
		if dist <= CORE_HIT_RADIUS:
			return {"index": i, "mode": "move", "dist": dist}
		if dist > RING_INNER_RADIUS and dist <= RING_OUTER_RADIUS:
			return {"index": i, "mode": "ring", "dist": dist}
	return {"index": -1, "mode": "none", "dist": -1.0}


static func apply_drag(
	parts: Array,
	index: int,
	mode: String,
	world_pos: Vector2,
) -> Dictionary:
	if index < 0 or index >= parts.size():
		return {"ok": false, "snapped": false, "harmonic": 0}
	var part: Dictionary = parts[index]
	var snapped_flag := false
	var harmonic := 1
	if mode == "move":
		var grid_pos: Vector2 = snap_to_grid(world_pos)
		snapped_flag = grid_pos.distance_to(world_pos) < 0.35
		part["x"] = clampf(grid_pos.x, -11.0, 11.0)
		part["y"] = clampf(grid_pos.y, -6.5, 6.5)
		harmonic = 1 + (int(absf(grid_pos.x) + absf(grid_pos.y)) % 6)
	elif mode == "ring":
		var center := Vector2(float(part.get("x", 0.0)), float(part.get("y", 0.0)))
		var rel: Vector2 = world_pos - center
		var r: float = clampf(rel.length(), 1.0, 4.0)
		var dir: Vector2 = rel.normalized() if rel.length() > 0.01 else Vector2.RIGHT
		var ptype: String = str(part.get("type", ""))
		match ptype:
			"well":
				part["mu"] = snappedf(lerpf(12.0, 48.0, (r - 1.0) / 3.0), 2.0)
			"rail":
				part["dir_x"] = dir.x
				part["dir_y"] = dir.y
				part["accel"] = snappedf(lerpf(10.0, 32.0, (r - 1.0) / 3.0), 2.0)
			"deflector":
				part["nx"] = dir.x
				part["ny"] = dir.y
			"splitter":
				part["split_angle_deg"] = snappedf(lerpf(12.0, 42.0, (r - 1.0) / 3.0), 2.0)
		snapped_flag = true
		harmonic = 1 + (int(round(r * 2.0)) % 6)
	return {"ok": true, "snapped": snapped_flag, "harmonic": harmonic}

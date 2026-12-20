class_name OFOrbitalSim
extends RefCounted
## Fixed 60 Hz symplectic Velocity-Verlet orbital logistics simulation.

const DT: float = 1.0 / 60.0
const ORE_RADIUS: float = 0.28
const COOL_RATE: float = 0.14
const BOUNDS_RADIUS: float = 22.0
const MAX_ORES: int = 24
const RAIL_DEFAULT_ENERGY: int = 15
const DEFLECTOR_DEFAULT_ENERGY: int = 10
const SPLITTER_DEFAULT_ENERGY: int = 20
const WELL_DEFAULT_ENERGY: int = 25

var tick: int = 0
var emitter: Dictionary = {}
var wells: Array[Dictionary] = []
var rails: Array[Dictionary] = []
var deflectors: Array[Dictionary] = []
var splitters: Array[Dictionary] = []
var obstacles: Array[Dictionary] = []
var kilns: Array[Dictionary] = []
var ores: Array[Dictionary] = []
var collision_events: Array[Dictionary] = []
var capture_events: Array[Dictionary] = []
var part_count: int = 0
var energy_used: int = 0
var lost_count: int = 0
var cycle_time: int = -1
var _next_ore_id: int = 1
var _spawned_count: int = 0
var _puzzle_id: String = ""
var _max_ticks: int = 600


func load_puzzle(puzzle: Dictionary, placed_parts: Array = []) -> Dictionary:
	if not puzzle.has("emitter") or not puzzle.has("kilns"):
		return {"ok": false, "error": "invalid_puzzle_schema"}
	reset_state()
	_puzzle_id = str(puzzle.get("id", "unknown"))
	_max_ticks = int(puzzle.get("max_ticks", 600))
	emitter = puzzle["emitter"].duplicate(true)
	for w in puzzle.get("wells", []):
		wells.append(_normalize_well(w))
	for r in puzzle.get("rails", []):
		rails.append(_normalize_rail(r))
	for d in puzzle.get("deflectors", []):
		deflectors.append(_normalize_deflector(d))
	for s in puzzle.get("splitters", []):
		splitters.append(_normalize_splitter(s))
	for o in puzzle.get("obstacles", []):
		obstacles.append(o.duplicate(true))
	for k in puzzle.get("kilns", []):
		var kd: Dictionary = k.duplicate(true)
		kd["captured"] = 0
		kd["required"] = int(kd.get("required", 1))
		kilns.append(kd)
	return apply_blueprint(placed_parts)


func reset_state() -> void:
	tick = 0
	emitter = {}
	wells.clear()
	rails.clear()
	deflectors.clear()
	splitters.clear()
	obstacles.clear()
	kilns.clear()
	ores.clear()
	collision_events.clear()
	capture_events.clear()
	part_count = 0
	energy_used = 0
	lost_count = 0
	cycle_time = -1
	_next_ore_id = 1
	_spawned_count = 0


func apply_blueprint(placed_parts: Array) -> Dictionary:
	for raw in placed_parts:
		if not (raw is Dictionary):
			return {"ok": false, "error": "part_must_be_dictionary"}
		var part: Dictionary = raw
		var ptype: String = str(part.get("type", ""))
		match ptype:
			"rail":
				rails.append(_normalize_rail(part))
				energy_used += int(part.get("energy_cost", RAIL_DEFAULT_ENERGY))
			"deflector":
				deflectors.append(_normalize_deflector(part))
				energy_used += int(part.get("energy_cost", DEFLECTOR_DEFAULT_ENERGY))
			"splitter":
				splitters.append(_normalize_splitter(part))
				energy_used += int(part.get("energy_cost", SPLITTER_DEFAULT_ENERGY))
			"well":
				wells.append(_normalize_well(part))
				energy_used += int(part.get("energy_cost", WELL_DEFAULT_ENERGY))
			_:
				return {"ok": false, "error": "unknown_part_type:%s" % ptype}
		part_count += 1
	return {"ok": true, "error": ""}


func _normalize_well(w: Dictionary) -> Dictionary:
	return {
		"id": str(w.get("id", "w%d" % wells.size())),
		"x": float(w.get("x", 0.0)),
		"y": float(w.get("y", 0.0)),
		"mu": float(w.get("mu", 18.0)),
		"radius": float(w.get("radius", 0.85)),
		"softening": float(w.get("softening", 0.65)),
	}


func _normalize_rail(r: Dictionary) -> Dictionary:
	var dir := Vector2(float(r.get("dir_x", 1.0)), float(r.get("dir_y", 0.0)))
	if dir.length_squared() < 1e-8:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	return {
		"id": str(r.get("id", "r%d" % rails.size())),
		"x": float(r.get("x", 0.0)),
		"y": float(r.get("y", 0.0)),
		"dir_x": dir.x,
		"dir_y": dir.y,
		"length": float(r.get("length", 3.0)),
		"half_width": float(r.get("half_width", 0.9)),
		"accel": float(r.get("accel", 14.0)),
	}


func _normalize_deflector(d: Dictionary) -> Dictionary:
	var n := Vector2(float(d.get("nx", 0.0)), float(d.get("ny", 1.0)))
	if n.length_squared() < 1e-8:
		n = Vector2.UP
	n = n.normalized()
	return {
		"id": str(d.get("id", "d%d" % deflectors.size())),
		"x": float(d.get("x", 0.0)),
		"y": float(d.get("y", 0.0)),
		"nx": n.x,
		"ny": n.y,
		"half_len": float(d.get("half_len", 1.6)),
		"restitution": float(d.get("restitution", 1.0)),
	}


func _normalize_splitter(s: Dictionary) -> Dictionary:
	return {
		"id": str(s.get("id", "s%d" % splitters.size())),
		"x": float(s.get("x", 0.0)),
		"y": float(s.get("y", 0.0)),
		"radius": float(s.get("radius", 0.75)),
		"split_angle_deg": float(s.get("split_angle_deg", 22.0)),
		"reheat_temp": float(s.get("reheat_temp", 1.0)),
	}


func _compute_gravity_accel(pos: Vector2) -> Vector2:
	var acc := Vector2.ZERO
	for w in wells:
		var delta := Vector2(float(w["x"]) - pos.x, float(w["y"]) - pos.y)
		var eps: float = float(w["softening"])
		var d2: float = delta.length_squared() + eps * eps
		var inv_d: float = 1.0 / sqrt(d2)
		var inv_d3: float = inv_d * inv_d * inv_d
		acc += delta * (float(w["mu"]) * inv_d3)
	return acc


func _compute_rail_accel(pos: Vector2) -> Vector2:
	var acc := Vector2.ZERO
	for r in rails:
		var center := Vector2(float(r["x"]), float(r["y"]))
		var dir := Vector2(float(r["dir_x"]), float(r["dir_y"]))
		var perp := Vector2(-dir.y, dir.x)
		var rel := pos - center
		var along: float = rel.dot(dir)
		var across: float = absf(rel.dot(perp))
		if absf(along) <= float(r["length"]) * 0.5 and across <= float(r["half_width"]):
			acc += dir * float(r["accel"])
	return acc


func step_tick() -> void:
	_maybe_spawn_ore()
	var new_daughters: Array[Dictionary] = []
	for i in range(ores.size()):
		var ore: Dictionary = ores[i]
		if not bool(ore["active"]):
			continue
		var p0 := Vector2(float(ore["x"]), float(ore["y"]))
		var v0 := Vector2(float(ore["vx"]), float(ore["vy"]))
		# Velocity-Verlet symplectic step for gravity + magnetic rail force.
		var a0: Vector2 = _compute_gravity_accel(p0) + _compute_rail_accel(p0)
		var p1: Vector2 = p0 + v0 * DT + a0 * (0.5 * DT * DT)
		var a1: Vector2 = _compute_gravity_accel(p1) + _compute_rail_accel(p1)
		var v1: Vector2 = v0 + (a0 + a1) * (0.5 * DT)

		var cd: int = int(ore["split_cooldown"])
		if cd > 0:
			ore["split_cooldown"] = cd - 1
		var temp: float = maxf(0.0, float(ore["temp"]) - COOL_RATE * DT)

		# Deflector reflection with normal push-out to prevent tunneling.
		for d in deflectors:
			var dc := Vector2(float(d["x"]), float(d["y"]))
			var n := Vector2(float(d["nx"]), float(d["ny"]))
			var t := Vector2(-n.y, n.x)
			var rel0: Vector2 = p0 - dc
			var rel1: Vector2 = p1 - dc
			var side0: float = rel0.dot(n)
			var side1: float = rel1.dot(n)
			var along: float = rel1.dot(t)
			if absf(along) <= float(d["half_len"]) + ORE_RADIUS:
				var crossed: bool = (side0 * side1 < 0.0)
				var touched: bool = absf(side1) <= ORE_RADIUS and v1.dot(n) * signf(side0) < 0.0
				if crossed or touched:
					var sgn: float = 1.0 if side0 >= 0.0 else -1.0
					var vn: float = v1.dot(n)
					var rest: float = float(d["restitution"])
					v1 = v1 - n * ((1.0 + rest) * vn)
					p1 = p1 + n * (sgn * (ORE_RADIUS + 0.04) - side1)

		ore["x"] = p1.x
		ore["y"] = p1.y
		ore["vx"] = v1.x
		ore["vy"] = v1.y
		ore["temp"] = temp

		# Laser beam splitter check.
		if int(ore["split_cooldown"]) == 0 and int(ore["split_gen"]) < 2:
			for s in splitters:
				var sc := Vector2(float(s["x"]), float(s["y"]))
				if p1.distance_to(sc) <= float(s["radius"]):
					if ores.size() + new_daughters.size() < MAX_ORES:
						var rad: float = deg_to_rad(float(s["split_angle_deg"]))
						var v_a: Vector2 = v1.rotated(rad)
						var v_b: Vector2 = v1.rotated(-rad)
						var reheat: float = float(s["reheat_temp"])
						ore["vx"] = v_a.x
						ore["vy"] = v_a.y
						ore["temp"] = reheat
						ore["split_cooldown"] = 18
						ore["split_gen"] = int(ore["split_gen"]) + 1
						new_daughters.append({
							"id": _next_ore_id,
							"x": p1.x,
							"y": p1.y,
							"vx": v_b.x,
							"vy": v_b.y,
							"temp": reheat,
							"active": true,
							"status": "flight",
							"split_cooldown": 18,
							"split_gen": int(ore["split_gen"]),
						})
						_next_ore_id += 1
					break

	for d_ore in new_daughters:
		ores.append(d_ore)

	_resolve_collisions_and_captures()
	tick += 1


func _maybe_spawn_ore() -> void:
	var count: int = int(emitter.get("count", 1))
	if _spawned_count >= count:
		return
	var interval: int = maxi(1, int(emitter.get("interval_ticks", 24)))
	if tick % interval != 0:
		return
	ores.append({
		"id": _next_ore_id,
		"x": float(emitter.get("x", -8.0)),
		"y": float(emitter.get("y", 0.0)),
		"vx": float(emitter.get("vx", 5.0)),
		"vy": float(emitter.get("vy", 0.0)),
		"temp": 1.0,
		"active": true,
		"status": "flight",
		"split_cooldown": 0,
		"split_gen": 0,
	})
	_next_ore_id += 1
	_spawned_count += 1


func _resolve_collisions_and_captures() -> void:
	for i in range(ores.size()):
		var ore: Dictionary = ores[i]
		if not bool(ore["active"]):
			continue
		var p := Vector2(float(ore["x"]), float(ore["y"]))

		# Kiln capture check first so edge grazing scores cleanly.
		var captured := false
		for k in kilns:
			var kc := Vector2(float(k["x"]), float(k["y"]))
			if p.distance_to(kc) <= float(k.get("radius", 1.1)):
				ore["active"] = false
				ore["status"] = "captured"
				k["captured"] = int(k["captured"]) + 1
				capture_events.append({
					"tick": tick,
					"kiln_id": str(k.get("id", "")),
					"ore_id": int(ore["id"]),
					"temp": float(ore["temp"]),
					"x": p.x,
					"y": p.y,
				})
				if is_solved() and cycle_time < 0:
					cycle_time = tick
				captured = true
				break
		if captured:
			continue

		# Gravity well asteroid surface impact.
		var destroyed := false
		for w in wells:
			var wc := Vector2(float(w["x"]), float(w["y"]))
			if p.distance_to(wc) <= float(w["radius"]):
				_mark_collision(ore, p, "asteroid_impact")
				destroyed = true
				break
		if destroyed:
			continue

		# Hull obstacle impact.
		for o in obstacles:
			var oc := Vector2(float(o["x"]), float(o["y"]))
			if p.distance_to(oc) <= float(o.get("radius", 0.9)):
				_mark_collision(ore, p, "hull_impact")
				destroyed = true
				break
		if destroyed:
			continue

		# Vacuum bounds cull.
		if p.length() > BOUNDS_RADIUS:
			ore["active"] = false
			ore["status"] = "lost"
			lost_count += 1

	# Mid-air ore-ore collision detection (only when two distinct packets collide).
	for i in range(ores.size()):
		if not bool(ores[i]["active"]):
			continue
		var pi := Vector2(float(ores[i]["x"]), float(ores[i]["y"]))
		for j in range(i + 1, ores.size()):
			if not bool(ores[j]["active"]):
				continue
			if int(ores[i]["split_cooldown"]) > 0 or int(ores[j]["split_cooldown"]) > 0:
				continue
			var pj := Vector2(float(ores[j]["x"]), float(ores[j]["y"]))
			if pi.distance_to(pj) <= ORE_RADIUS * 1.4:
				var mid: Vector2 = (pi + pj) * 0.5
				_mark_collision(ores[i], mid, "mid_air_collision")
				_mark_collision(ores[j], mid, "mid_air_collision")
				break


func _mark_collision(ore: Dictionary, pos: Vector2, reason: String) -> void:
	ore["active"] = false
	ore["status"] = reason
	lost_count += 1
	collision_events.append({
		"tick": tick,
		"ore_id": int(ore["id"]),
		"x": pos.x,
		"y": pos.y,
		"reason": reason,
	})


func run_ticks(count: int) -> void:
	for _i in range(count):
		step_tick()
		if is_solved():
			break


func captured_total() -> int:
	var total := 0
	for k in kilns:
		total += int(k["captured"])
	return total


func required_total() -> int:
	var total := 0
	for k in kilns:
		total += int(k["required"])
	return total


func is_solved() -> bool:
	if kilns.is_empty():
		return false
	for k in kilns:
		if int(k["captured"]) < int(k["required"]):
			return false
	return true


func total_energy_joules() -> float:
	# Kinetic + Newtonian gravitational potential diagnostic for symplectic checks.
	var energy := 0.0
	for ore in ores:
		if not bool(ore["active"]):
			continue
		var p := Vector2(float(ore["x"]), float(ore["y"]))
		var v := Vector2(float(ore["vx"]), float(ore["vy"]))
		energy += 0.5 * v.length_squared()
		for w in wells:
			var delta := Vector2(float(w["x"]) - p.x, float(w["y"]) - p.y)
			var eps: float = float(w["softening"])
			energy -= float(w["mu"]) / sqrt(delta.length_squared() + eps * eps)
	return energy


func get_metrics() -> Dictionary:
	return {
		"puzzle_id": _puzzle_id,
		"solved": is_solved(),
		"part_count": part_count,
		"cycle_time": cycle_time if cycle_time >= 0 else tick,
		"energy_used": energy_used,
		"captured": captured_total(),
		"required": required_total(),
		"lost": lost_count,
		"collisions": collision_events.size(),
		"max_ticks": _max_ticks,
	}


func state_hash() -> String:
	var payload := {
		"tick": tick,
		"ores": ores,
		"kilns": kilns,
		"lost": lost_count,
		"collisions": collision_events,
		"captures": capture_events,
	}
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(var_to_bytes(payload))
	return ctx.finish().hex_encode()

class_name CBBoardSim
extends RefCounted
## Deterministic 8x8 tactical grid with knockback chain collisions and void kills.

enum Tile {
	PCB_FLOOR,
	CONDUIT,
	VOID,
	OVERCLOCK_NODE,
	DESTRUCTIBLE_CAPACITOR,
}

const SIZE: int = 8

var tiles: Array[int] = []
var reactors: Array[Vector2i] = []
var units: Array[Dictionary] = []
var turn: int = 1
var events: Array[Dictionary] = []


func _init() -> void:
	reset_board()


func reset_board(default_tile: int = Tile.PCB_FLOOR) -> void:
	tiles.clear()
	reactors.clear()
	units.clear()
	events.clear()
	turn = 1
	for _i in range(SIZE * SIZE):
		tiles.append(default_tile)


static func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < SIZE and cell.y >= 0 and cell.y < SIZE


func idx(cell: Vector2i) -> int:
	return cell.y * SIZE + cell.x


func get_tile(cell: Vector2i) -> int:
	if not in_bounds(cell):
		return Tile.VOID
	return tiles[idx(cell)]


func set_tile(cell: Vector2i, tile_type: int) -> Dictionary:
	if not in_bounds(cell):
		return {"ok": false, "error": "out_of_bounds"}
	tiles[idx(cell)] = tile_type
	return {"ok": true, "cell": cell, "tile": tile_type}


func add_reactor(cell: Vector2i) -> Dictionary:
	if not in_bounds(cell):
		return {"ok": false, "error": "out_of_bounds"}
	if not reactors.has(cell):
		reactors.append(cell)
	tiles[idx(cell)] = Tile.CONDUIT
	return {"ok": true, "cell": cell}


func add_unit(
	unit_id: String,
	team: String,
	cell: Vector2i,
	hp: int = 3,
	shield: int = 0,
) -> Dictionary:
	if not in_bounds(cell):
		return {"ok": false, "error": "out_of_bounds"}
	if get_unit_at(cell) != -1:
		return {"ok": false, "error": "cell_occupied"}
	units.append({
		"id": unit_id,
		"team": team,
		"pos": cell,
		"hp": max(1, hp),
		"max_hp": max(1, hp),
		"shield": max(0, shield),
		"alive": true,
	})
	return {"ok": true, "id": unit_id, "pos": cell}


func get_unit_at(cell: Vector2i) -> int:
	for i in range(units.size()):
		if bool(units[i]["alive"]) and units[i]["pos"] == cell:
			return i
	return -1


func get_unit_by_id(unit_id: String) -> int:
	for i in range(units.size()):
		if str(units[i]["id"]) == unit_id:
			return i
	return -1


func apply_damage(unit_idx: int, amount: int, reason: String = "hit") -> Dictionary:
	if unit_idx < 0 or unit_idx >= units.size() or not bool(units[unit_idx]["alive"]):
		return {"ok": false, "error": "invalid_unit"}
	var dmg: int = max(0, amount)
	var sh: int = int(units[unit_idx]["shield"])
	var absorbed: int = min(sh, dmg)
	sh -= absorbed
	dmg -= absorbed
	var hp: int = max(0, int(units[unit_idx]["hp"]) - dmg)
	units[unit_idx]["shield"] = sh
	units[unit_idx]["hp"] = hp
	if hp == 0:
		units[unit_idx]["alive"] = false
	events.append({
		"kind": "damage",
		"unit": str(units[unit_idx]["id"]),
		"amount": amount,
		"absorbed": absorbed,
		"killed": hp == 0,
		"reason": reason,
	})
	return {"ok": true, "hp": hp, "shield": sh, "killed": hp == 0}


func apply_attack(
	target_cell: Vector2i,
	base_damage: int,
	knock_dir: Vector2i = Vector2i.ZERO,
	conduit_bonus: int = 0,
) -> Dictionary:
	if not in_bounds(target_cell):
		return {"ok": false, "error": "out_of_bounds"}
	var u_idx: int = get_unit_at(target_cell)
	if u_idx == -1:
		if get_tile(target_cell) == Tile.DESTRUCTIBLE_CAPACITOR:
			_detonate_capacitor(target_cell)
			return {"ok": true, "hit_capacitor": true}
		return {"ok": true, "hit_unit": false}

	var total_dmg: int = max(0, base_damage + conduit_bonus)
	var dmg_res: Dictionary = apply_damage(u_idx, total_dmg, "attack")
	var chain_steps: int = 0
	if knock_dir != Vector2i.ZERO and bool(units[u_idx]["alive"]):
		chain_steps = _push_chain(u_idx, knock_dir)
	return {
		"ok": true,
		"hit_unit": true,
		"damage": total_dmg,
		"killed": bool(dmg_res["killed"]),
		"chain_steps": chain_steps,
	}


func _push_chain(u_idx: int, dir: Vector2i) -> int:
	var cur_pos: Vector2i = units[u_idx]["pos"]
	var next_pos: Vector2i = cur_pos + dir
	if not in_bounds(next_pos):
		apply_damage(u_idx, 1, "edge_bump")
		return 1
	var next_tile: int = get_tile(next_pos)
	if next_tile == Tile.VOID:
		units[u_idx]["pos"] = next_pos
		apply_damage(u_idx, 999, "void_drop")
		return 1
	if next_tile == Tile.DESTRUCTIBLE_CAPACITOR:
		apply_damage(u_idx, 2, "capacitor_bump")
		_detonate_capacitor(next_pos)
		return 1
	var blocker: int = get_unit_at(next_pos)
	if blocker != -1:
		apply_damage(u_idx, 1, "chain_bump")
		apply_damage(blocker, 1, "chain_bump")
		return 1 + _push_chain(blocker, dir)
	units[u_idx]["pos"] = next_pos
	events.append({"kind": "push", "unit": str(units[u_idx]["id"]), "to": next_pos})
	return 1


func _detonate_capacitor(cell: Vector2i) -> void:
	tiles[idx(cell)] = Tile.PCB_FLOOR
	events.append({"kind": "capacitor_detonate", "cell": cell})
	var dirs: Array[Vector2i] = [
		Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN,
	]
	for d in dirs:
		var n: Vector2i = cell + d
		var adj: int = get_unit_at(n)
		if adj != -1:
			apply_damage(adj, 1, "capacitor_blast")


func living_count(team: String) -> int:
	var count: int = 0
	for u in units:
		if bool(u["alive"]) and str(u["team"]) == team:
			count += 1
	return count


func state_hash() -> String:
	var parts: Array[String] = [str(turn)]
	for t in tiles:
		parts.append(str(t))
	for u in units:
		var p: Vector2i = u["pos"]
		parts.append("%s:%d:%d:%d:%d:%d" % [
			str(u["id"]), p.x, p.y, int(u["hp"]), int(u["shield"]), 1 if bool(u["alive"]) else 0,
		])
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update("|".join(parts).to_utf8_buffer())
	return ctx.finish().hex_encode()

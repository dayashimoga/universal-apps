class_name CBPowerGraph
extends RefCounted
## BFS power-conduit router computing powered tiles, lightning bonuses, and shields.

const DIRS: Array[Vector2i] = [
	Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN,
]
const MAX_LIGHTNING_BONUS: int = 3


static func compute_power_map(board: CBBoardSim) -> Dictionary:
	var powered: Dictionary = {}
	var queue: Array[Vector2i] = []
	var dist_map: Dictionary = {}
	var overclock_hits: int = 0

	for r in board.reactors:
		if CBBoardSim.in_bounds(r) and not powered.has(r):
			powered[r] = true
			dist_map[r] = 0
			queue.append(r)

	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		var cur_d: int = int(dist_map[cur])
		for d in DIRS:
			var nxt: Vector2i = cur + d
			if not CBBoardSim.in_bounds(nxt) or powered.has(nxt):
				continue
			var tile: int = board.get_tile(nxt)
			var conducts: bool = (
				tile == CBBoardSim.Tile.CONDUIT
				or tile == CBBoardSim.Tile.OVERCLOCK_NODE
			)
			if conducts:
				powered[nxt] = true
				dist_map[nxt] = cur_d + 1
				queue.append(nxt)
				if tile == CBBoardSim.Tile.OVERCLOCK_NODE:
					overclock_hits += 1

	var powered_cells: Array[Vector2i] = []
	for key in powered.keys():
		powered_cells.append(key)

	return {
		"ok": true,
		"powered": powered,
		"powered_cells": powered_cells,
		"overclock_count": overclock_hits,
		"distances": dist_map,
	}


static func lightning_bonus_at(board: CBBoardSim, cell: Vector2i) -> int:
	var pm: Dictionary = compute_power_map(board)
	var powered: Dictionary = pm["powered"]
	if not powered.has(cell):
		return 0
	var oc: int = int(pm["overclock_count"])
	return min(MAX_LIGHTNING_BONUS, 1 + oc)


static func apply_turn_shield_overcharges(board: CBBoardSim) -> int:
	var pm: Dictionary = compute_power_map(board)
	var powered: Dictionary = pm["powered"]
	var granted: int = 0
	for i in range(board.units.size()):
		if not bool(board.units[i]["alive"]):
			continue
		if str(board.units[i]["team"]) != "player":
			continue
		var pos: Vector2i = board.units[i]["pos"]
		if powered.has(pos):
			board.units[i]["shield"] = min(3, int(board.units[i]["shield"]) + 1)
			granted += 1
	return granted

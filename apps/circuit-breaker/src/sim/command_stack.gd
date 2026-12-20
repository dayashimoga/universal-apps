class_name CBCommandStack
extends RefCounted
## Snapshot-based undo stack restoring exact 8x8 board state and locked AI intents.

var max_depth: int = 16
var _history: Array[Dictionary] = []


func push_snapshot(board: CBBoardSim, ai: CBEnemyAI) -> void:
	_history.append({
		"tiles": board.tiles.duplicate(),
		"reactors": board.reactors.duplicate(),
		"units": board.units.duplicate(true),
		"turn": board.turn,
		"intents": ai.locked_intents.duplicate(true),
	})
	if _history.size() > max_depth:
		_history.pop_front()


func can_undo() -> bool:
	return not _history.is_empty()


func depth() -> int:
	return _history.size()


func undo(board: CBBoardSim, ai: CBEnemyAI) -> Dictionary:
	if _history.is_empty():
		return {"ok": false, "error": "nothing_to_undo"}
	var snap: Dictionary = _history.pop_back()
	var snap_tiles: Array = snap["tiles"]
	board.tiles.clear()
	for t in snap_tiles:
		board.tiles.append(int(t))
	var snap_reactors: Array = snap["reactors"]
	board.reactors.clear()
	for r in snap_reactors:
		board.reactors.append(r)
	var snap_units: Array = snap["units"]
	board.units.clear()
	for u in snap_units:
		board.units.append((u as Dictionary).duplicate(true))
	board.turn = int(snap["turn"])
	var snap_intents: Array = snap["intents"]
	ai.locked_intents.clear()
	for intent in snap_intents:
		ai.locked_intents.append((intent as Dictionary).duplicate(true))
	return {"ok": true, "turn": board.turn, "remaining_undo": _history.size()}


func clear() -> void:
	_history.clear()

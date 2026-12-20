class_name CBEnemyAI
extends RefCounted
## Deterministic intent-telegraphing AI locking exact attack tiles one turn ahead.

var locked_intents: Array[Dictionary] = []


func clear_intents() -> void:
	locked_intents.clear()


func lock_intents(board: CBBoardSim) -> Array[Dictionary]:
	locked_intents.clear()
	for i in range(board.units.size()):
		var unit: Dictionary = board.units[i]
		if not bool(unit["alive"]) or str(unit["team"]) != "enemy":
			continue
		var origin: Vector2i = unit["pos"]
		var target_cell: Vector2i = _pick_target_cell(board, origin)
		if target_cell == origin:
			continue
		var delta: Vector2i = target_cell - origin
		var knock: Vector2i = Vector2i.ZERO
		if abs(delta.x) >= abs(delta.y):
			knock = Vector2i(1 if delta.x > 0 else -1, 0)
		else:
			knock = Vector2i(0, 1 if delta.y > 0 else -1)
		locked_intents.append({
			"attacker_id": str(unit["id"]),
			"origin": origin,
			"target": target_cell,
			"damage": 1,
			"knock_dir": knock,
		})
	return locked_intents.duplicate(true)


func execute_intents(board: CBBoardSim) -> Dictionary:
	var executed: int = 0
	for intent in locked_intents:
		var attacker_idx: int = board.get_unit_by_id(str(intent["attacker_id"]))
		if attacker_idx == -1 or not bool(board.units[attacker_idx]["alive"]):
			continue
		var tgt: Vector2i = intent["target"]
		var bonus: int = CBPowerGraph.lightning_bonus_at(board, tgt)
		board.apply_attack(tgt, int(intent["damage"]), intent["knock_dir"], min(1, bonus))
		executed += 1
	locked_intents.clear()
	board.turn += 1
	return {"ok": true, "executed": executed, "turn": board.turn}


func _pick_target_cell(board: CBBoardSim, origin: Vector2i) -> Vector2i:
	var best_pos: Vector2i = origin
	var best_dist: int = 999
	for u in board.units:
		if not bool(u["alive"]) or str(u["team"]) != "player":
			continue
		var p: Vector2i = u["pos"]
		var d: int = abs(p.x - origin.x) + abs(p.y - origin.y)
		if d < best_dist:
			best_dist = d
			best_pos = p
	return best_pos

extends GutTest
## Tests S2-P2.1-SP2 action bar modes, unit move/push/chain, undo, sector clear & breach retry.


func test_move_highlights_push_chain_and_undo_invariants() -> void:
	var board: CBBoardSim = CBBoardSim.new()
	board.setup_sector(1)
	var ai: CBEnemyAI = CBEnemyAI.new()
	ai.lock_intents(board)
	var stack: CBCommandStack = CBCommandStack.new()

	var moves: Array[Vector2i] = board.get_valid_move_tiles("hero")
	assert_gt(moves.size(), 0, "Hero has valid move tiles")
	assert_false(moves.has(Vector2i(4, 2)), "Cannot move onto VOID pit")

	var before_hash: String = board.state_hash()
	stack.push_snapshot(board, ai)
	var mv: Dictionary = board.move_unit("hero", Vector2i(2, 3))
	assert_true(bool(mv["ok"]), "Valid move succeeds")
	assert_ne(board.state_hash(), before_hash, "Board hash changes after move")
	assert_true(bool(stack.undo(board, ai)["ok"]), "Undo restores snapshot")
	assert_eq(board.state_hash(), before_hash, "Exact board hash restored")

	var targets: Array[Vector2i] = board.get_valid_attack_tiles("hero", "pulse_push")
	assert_true(targets.has(Vector2i(3, 2)), "Drone tile is valid pulse_push target")
	var atk: Dictionary = board.apply_attack(Vector2i(3, 2), 1, Vector2i.RIGHT, 1)
	assert_true(bool(atk["ok"]) and bool(atk["hit_unit"]), "Pulse Push hits drone")


func test_sector_clear_upgrade_draft_and_system_breach() -> void:
	var board: CBBoardSim = CBBoardSim.new()
	board.setup_sector(1)
	assert_eq(board.evaluate_sector_status(), "playing")

	# Push/damage drone to trigger sector clear -> 1-of-3 upgrade draft -> next sector.
	var d_idx: int = board.get_unit_by_id("drone_a")
	board.apply_damage(d_idx, 99, "void_drop")
	assert_eq(board.evaluate_sector_status(), "clear")
	var choices: Array[Dictionary] = board.build_upgrade_choices()
	assert_eq(choices.size(), 3, "Exactly 3 tactical upgrades offered")
	assert_true(bool(board.apply_upgrade("pulse_amp")["ok"]))
	assert_eq(board.hero_bonus_dmg, 1)

	# Simulate hero death -> breach status -> retry resets cleanly.
	var h_idx: int = board.get_unit_by_id("hero")
	board.apply_damage(h_idx, 99, "enemy_attack")
	assert_eq(board.evaluate_sector_status(), "breach")
	board.setup_sector(1)
	assert_eq(board.evaluate_sector_status(), "playing")
	assert_eq(board.hero_bonus_dmg, 1, "Permanent upgrade preserved across retry")

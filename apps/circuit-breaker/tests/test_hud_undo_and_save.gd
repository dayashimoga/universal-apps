extends GutTest


func test_undo_stack_restores_exact_board_hash_and_intents() -> void:
	var board: CBBoardSim = CBBoardSim.new()
	board.add_reactor(Vector2i(0, 0))
	board.add_unit("hero", "player", Vector2i(1, 0), 4, 0)
	board.add_unit("enemy", "enemy", Vector2i(3, 0), 3, 0)
	var ai: CBEnemyAI = CBEnemyAI.new()
	ai.lock_intents(board)

	var stack: CBCommandStack = CBCommandStack.new()
	var before_hash: String = board.state_hash()
	stack.push_snapshot(board, ai)

	board.apply_attack(Vector2i(3, 0), 2, Vector2i.RIGHT, 0)
	ai.execute_intents(board)
	assert_ne(board.state_hash(), before_hash)

	var undo_res: Dictionary = stack.undo(board, ai)
	assert_true(bool(undo_res["ok"]))
	assert_eq(board.state_hash(), before_hash)
	assert_eq(ai.locked_intents.size(), 1)
	assert_false(bool(stack.undo(board, ai)["ok"]))


func test_save_store_roundtrip_and_tamper_rejection() -> void:
	var path: String = "user://test_cb_save_tmp.json"
	assert_true(bool(CBSaveStore.save_data({"sector": 4}, path)["ok"]))
	var loaded: Dictionary = CBSaveStore.load_data(path)
	assert_true(bool(loaded["ok"]))
	var data: Dictionary = loaded["data"]
	assert_eq(int(data["sector"]), 4)

	var raw: String = FileAccess.get_file_as_string(path).replace("4", "9")
	var wf: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	wf.store_string(raw)
	wf.close()
	assert_eq(str(CBSaveStore.load_data(path)["error"]), "checksum_mismatch")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_tactical_hud_badges_pips_shatter_and_sfx() -> void:
	assert_eq(CBTacticalHud.build_hp_pips(2, 4), "■■□□")
	assert_true(CBTacticalHud.format_intent_badge("push", 1).contains("PUSH"))

	var board: CBBoardSim = CBBoardSim.new()
	board.add_unit("hero", "player", Vector2i(0, 0), 4, 0)
	var hud: CBTacticalHud = CBTacticalHud.new()
	hud.refresh(board, false, [])
	board.apply_damage(0, 2, "test")
	hud.refresh(board, true, [])
	assert_eq(hud.get_shatter_count(), 2)
	hud.free()

	var sfx: CBTacticalSfx = CBTacticalSfx.new()
	sfx.play_relay_click()
	sfx.play_arc_zap(true)
	assert_eq(sfx.queued_count(), 2)
	sfx.free()

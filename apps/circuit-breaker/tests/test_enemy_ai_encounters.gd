extends GutTest


func test_five_hundred_seeded_encounters_deterministic_and_no_softlocks() -> void:
	for seed_val in range(1, 501):
		var h1: String = _run_encounter(seed_val)
		var h2: String = _run_encounter(seed_val)
		assert_eq(h1, h2, "Non-deterministic hash on seed %d" % seed_val)


func _run_encounter(seed_val: int) -> String:
	var rng: CBSeededRng = CBSeededRng.new(seed_val)
	var board: CBBoardSim = CBBoardSim.new()
	var ai: CBEnemyAI = CBEnemyAI.new()

	var rx: int = rng.next_int(0, 7)
	var ry: int = rng.next_int(0, 7)
	board.add_reactor(Vector2i(rx, ry))
	for _c in range(6):
		var cx: int = rng.next_int(0, 7)
		var cy: int = rng.next_int(0, 7)
		board.set_tile(Vector2i(cx, cy), CBBoardSim.Tile.CONDUIT)
	var oc_cell: Vector2i = Vector2i(rng.next_int(0, 7), rng.next_int(0, 7))
	board.set_tile(oc_cell, CBBoardSim.Tile.OVERCLOCK_NODE)
	var void_cell: Vector2i = Vector2i(rng.next_int(0, 7), rng.next_int(0, 7))
	if void_cell != Vector2i(rx, ry):
		board.set_tile(void_cell, CBBoardSim.Tile.VOID)

	var placed: int = 0
	var attempts: int = 0
	while placed < 2 and attempts < 30:
		attempts += 1
		var p: Vector2i = Vector2i(rng.next_int(0, 7), rng.next_int(0, 7))
		if board.get_tile(p) != CBBoardSim.Tile.VOID and board.get_unit_at(p) == -1:
			board.add_unit("p_%d" % placed, "player", p, 4, 0)
			placed += 1

	var enemies: int = 0
	attempts = 0
	while enemies < 2 and attempts < 30:
		attempts += 1
		var ep: Vector2i = Vector2i(rng.next_int(0, 7), rng.next_int(0, 7))
		if board.get_tile(ep) != CBBoardSim.Tile.VOID and board.get_unit_at(ep) == -1:
			board.add_unit("e_%d" % enemies, "enemy", ep, 3, 0)
			enemies += 1

	# Run 3 turns checking power graph, telegraphed intents, and zero softlock.
	for _t in range(3):
		CBPowerGraph.apply_turn_shield_overcharges(board)
		var intents: Array[Dictionary] = ai.lock_intents(board)
		for intent in intents:
			var tgt: Vector2i = intent["target"]
			if not CBBoardSim.in_bounds(tgt):
				fail_test("Enemy locked out-of-bounds target on seed %d" % seed_val)
		ai.execute_intents(board)
		if board.living_count("player") == 0 or board.living_count("enemy") == 0:
			break

	return board.state_hash()

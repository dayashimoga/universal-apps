extends GutTest


func test_knockback_chain_capacitor_and_void_drop() -> void:
	var board: CBBoardSim = CBBoardSim.new()
	board.set_tile(Vector2i(5, 2), CBBoardSim.Tile.VOID)
	board.set_tile(Vector2i(1, 2), CBBoardSim.Tile.DESTRUCTIBLE_CAPACITOR)
	board.add_unit("a", "enemy", Vector2i(2, 2), 3)
	board.add_unit("b", "enemy", Vector2i(3, 2), 3)
	board.add_unit("c", "enemy", Vector2i(4, 2), 3)

	var atk: Dictionary = board.apply_attack(Vector2i(2, 2), 1, Vector2i.RIGHT, 0)
	assert_true(bool(atk["ok"]))
	assert_eq(int(atk["chain_steps"]), 3)
	# Unit c pushed into VOID at (5,2) dies immediately.
	assert_false(bool(board.units[board.get_unit_by_id("c")]["alive"]))
	# Unit a took 1 attack + 1 chain bump (hp=1); b bumped both ways (hp=1).
	assert_eq(int(board.units[board.get_unit_by_id("a")]["hp"]), 1)
	assert_eq(int(board.units[board.get_unit_by_id("b")]["hp"]), 1)

	# Pushing unit a left into capacitor at (1,2) detonates it.
	board.apply_attack(Vector2i(2, 2), 0, Vector2i.LEFT, 0)
	assert_eq(board.get_tile(Vector2i(1, 2)), CBBoardSim.Tile.PCB_FLOOR)


func test_bfs_conduit_routing_overclock_and_shield_overcharge() -> void:
	var board: CBBoardSim = CBBoardSim.new()
	board.add_reactor(Vector2i(0, 0))
	board.set_tile(Vector2i(1, 0), CBBoardSim.Tile.CONDUIT)
	board.set_tile(Vector2i(2, 0), CBBoardSim.Tile.OVERCLOCK_NODE)
	board.set_tile(Vector2i(3, 0), CBBoardSim.Tile.CONDUIT)
	# Disconnected island must remain unpowered.
	board.set_tile(Vector2i(7, 7), CBBoardSim.Tile.CONDUIT)

	var pm: Dictionary = CBPowerGraph.compute_power_map(board)
	var powered: Dictionary = pm["powered"]
	assert_true(powered.has(Vector2i(3, 0)), "Connected conduit should be powered")
	assert_false(powered.has(Vector2i(7, 7)), "Disconnected conduit must not be powered")
	assert_eq(CBPowerGraph.lightning_bonus_at(board, Vector2i(3, 0)), 2)
	assert_eq(CBPowerGraph.lightning_bonus_at(board, Vector2i(7, 7)), 0)

	board.add_unit("hero", "player", Vector2i(1, 0), 4, 0)
	var granted: int = CBPowerGraph.apply_turn_shield_overcharges(board)
	assert_eq(granted, 1)
	assert_eq(int(board.units[0]["shield"]), 1)

extends GutTest
## Tests S2-P2.2-SP1 procedural mech/drone silhouettes, Bezier intent arcs, and knockback preview.


func test_procedural_mech_and_drone_rigs_and_knockback_badges() -> void:
	var board: CBBoardSim = CBBoardSim.new()
	board.setup_sector(1)
	var ai: CBEnemyAI = CBEnemyAI.new()
	var intents: Array[Dictionary] = ai.lock_intents(board)

	# Drone at (3,2) pushed RIGHT lands in VOID at (4,2) -> VOID KILL!
	var pv_void: Dictionary = CBPowerGraph.preview_push_outcome(
		board, Vector2i(3, 2), Vector2i.RIGHT, 2
	)
	assert_true(bool(pv_void["valid"]))
	assert_eq(str(pv_void["badge"]), "VOID KILL!")

	# Drone pushed LEFT hits Hero at (2,2) -> +1 BUMP
	var pv_bump: Dictionary = CBPowerGraph.preview_push_outcome(
		board, Vector2i(3, 2), Vector2i.LEFT, 0
	)
	assert_eq(str(pv_bump["badge"]), "+1 BUMP")

	# Drone pushed DOWN onto energized conduit -> +1 CONDUIT
	var pv_cond: Dictionary = CBPowerGraph.preview_push_outcome(
		board, Vector2i(3, 2), Vector2i.DOWN, 1
	)
	assert_eq(str(pv_cond["badge"]), "+1 CONDUIT")

	var diorama: CBPcbDiorama3D = CBPcbDiorama3D.new()
	diorama._setup_env_and_camera()
	diorama._setup_board_tiles()
	diorama._setup_overlays_and_fx()
	diorama.sync_state(0.016, board, intents)

	assert_eq(diorama.get_unit_rig_kind("hero"), "hero_mech")
	assert_eq(diorama.get_unit_rig_kind("drone_a"), "virus_drone")
	diorama.set_knockback_preview(true, Vector2i(3, 2), Vector2i(4, 2), "VOID KILL!")
	diorama.set_knockback_preview(false)
	diorama.free()

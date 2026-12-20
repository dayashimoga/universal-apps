extends GutTest


func test_diorama_shaders_and_micro_details() -> void:
	var pcb_path: String = "res://src/render/shaders/pcb_conduit.gdshader"
	var pcb_txt: String = FileAccess.get_file_as_string(pcb_path)
	assert_true(
		pcb_txt.contains("powered") and pcb_txt.contains("is_reactor") and pcb_txt.contains("is_void"),
		"PCB shader exposes powered, reactor, and void uniforms"
	)
	assert_true(
		pcb_txt.contains("#F59E0B") and pcb_txt.contains("#473522") and pcb_txt.contains("#030712"),
		"PCB shader uses #F59E0B energized, #473522 dormant, #030712 void colors"
	)

	var dof_path: String = "res://src/render/shaders/tilt_shift_dof.gdshader"
	var dof_txt: String = FileAccess.get_file_as_string(dof_path)
	assert_true(
		dof_txt.contains("enabled") and dof_txt.contains("reduced_motion"),
		"DOF shader respects enabled and reduced_motion"
	)

	var board: CBBoardSim = CBBoardSim.new()
	board.add_reactor(Vector2i(1, 1))
	assert_eq(board.get_tile(Vector2i(1, 1)), CBBoardSim.Tile.REACTOR_NODE, "Reactor tile enum")
	board.set_tile(Vector2i(2, 1), CBBoardSim.Tile.CONDUIT)
	board.set_tile(Vector2i(3, 1), CBBoardSim.Tile.OVERCLOCK_NODE)
	board.set_tile(Vector2i(6, 6), CBBoardSim.Tile.VOID)
	board.add_unit("hero", "player", Vector2i(2, 1), 4, 0)
	board.add_unit("drone", "enemy", Vector2i(5, 4), 3, 0)

	var ai: CBEnemyAI = CBEnemyAI.new()
	var intents: Array[Dictionary] = ai.lock_intents(board)

	var diorama: CBPcbDiorama3D = CBPcbDiorama3D.new()
	diorama._setup_env_and_camera()
	diorama._setup_board_tiles()
	diorama._setup_overlays_and_fx()

	assert_almost_eq(diorama.camera.size, 11.5, 0.01)
	assert_true(diorama.dof_layer.layer <= 0, "DoF post-process layer must be <= 0 beneath HUD")
	diorama.trigger_impact(Vector2i(2, 1), true)
	var r1: Dictionary = diorama.sync_state(1.0 / 60.0, board, intents)
	assert_true(bool(r1["hitstop_active"]))
	assert_almost_eq(float(r1["camera_size"]), 11.5 * 0.94, 0.25)
	assert_true(diorama.is_onboarding_visible(), "Turn 1 onboarding callout visible")
	assert_eq(int(r1["intent_arc_count"]), 1)

	for _i in range(6):
		diorama.sync_state(1.0 / 60.0, board, intents)
	var r2: Dictionary = diorama.sync_state(1.0 / 60.0, board, intents)
	assert_false(bool(r2["hitstop_active"]))

	var perf: Dictionary = diorama.get_perf_summary()
	assert_true(float(perf["p99_ms"]) <= 16.67, "Expected p99 <= 16.67ms")
	diorama.free()

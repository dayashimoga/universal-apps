extends GutTest


func test_diorama_shaders_and_micro_details() -> void:
	var pcb_path: String = "res://src/render/shaders/pcb_conduit.gdshader"
	var pcb_txt: String = FileAccess.get_file_as_string(pcb_path)
	assert_true(pcb_txt.contains("powered") and pcb_txt.contains("METALLIC"), "PCB shader uniforms")

	var dof_path: String = "res://src/render/shaders/tilt_shift_dof.gdshader"
	var dof_txt: String = FileAccess.get_file_as_string(dof_path)
	assert_true(dof_txt.contains("enabled") and dof_txt.contains("blur_strength"), "DOF uniforms")

	var board: CBBoardSim = CBBoardSim.new()
	board.add_reactor(Vector2i(1, 1))
	board.set_tile(Vector2i(2, 1), CBBoardSim.Tile.CONDUIT)
	board.set_tile(Vector2i(3, 1), CBBoardSim.Tile.OVERCLOCK_NODE)
	board.add_unit("hero", "player", Vector2i(2, 1), 4, 0)
	board.add_unit("drone", "enemy", Vector2i(5, 4), 3, 0)

	var ai: CBEnemyAI = CBEnemyAI.new()
	var intents: Array[Dictionary] = ai.lock_intents(board)

	var diorama: CBPcbDiorama3D = CBPcbDiorama3D.new()
	diorama._setup_env_and_camera()
	diorama._setup_board_tiles()
	diorama._setup_overlays_and_fx()

	assert_almost_eq(diorama.camera.size, 11.5, 0.01)
	diorama.trigger_impact(Vector2i(2, 1), true)
	var r1: Dictionary = diorama.sync_state(1.0 / 60.0, board, intents)
	assert_true(bool(r1["hitstop_active"]))
	assert_lt(float(r1["camera_size"]), 11.5)
	assert_eq(int(r1["intent_arc_count"]), 1)

	for _i in range(6):
		diorama.sync_state(1.0 / 60.0, board, intents)
	var r2: Dictionary = diorama.sync_state(1.0 / 60.0, board, intents)
	assert_false(bool(r2["hitstop_active"]))

	var perf: Dictionary = diorama.get_perf_summary()
	assert_true(float(perf["p99_ms"]) <= 16.67, "Expected p99 <= 16.67ms")
	diorama.free()

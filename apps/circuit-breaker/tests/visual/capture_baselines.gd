extends SceneTree
## Captures deterministic 1280x720 golden PNGs for Circuit Breaker PCB diorama.

var _out_dir: String = "res://tests/visual/golden"
var _diorama: CBPcbDiorama3D
var _board: CBBoardSim
var _intents: Array[Dictionary]
var _phase: int = 0
var _wait_frames: int = 8


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--out":
			_out_dir = args[i + 1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))

	root.size = Vector2i(1280, 720)
	_board = CBBoardSim.new()
	_board.add_reactor(Vector2i(1, 1))
	_board.set_tile(Vector2i(2, 1), CBBoardSim.Tile.CONDUIT)
	_board.set_tile(Vector2i(3, 1), CBBoardSim.Tile.OVERCLOCK_NODE)
	_board.set_tile(Vector2i(3, 2), CBBoardSim.Tile.CONDUIT)
	_board.set_tile(Vector2i(6, 6), CBBoardSim.Tile.VOID)
	_board.add_unit("hero", "player", Vector2i(2, 1), 4, 1)
	_board.add_unit("drone", "enemy", Vector2i(5, 4), 3, 0)

	var ai: CBEnemyAI = CBEnemyAI.new()
	_intents = ai.lock_intents(_board)

	_diorama = CBPcbDiorama3D.new()
	root.add_child(_diorama)
	_apply_scene(0)


func _apply_scene(idx: int) -> void:
	if idx == 0:
		_diorama.tilt_shift_enabled = true
		_diorama.set_hovered_cell(Vector2i(3, 1))
		_diorama.sync_state(0.016, _board, _intents)
	else:
		_diorama.tilt_shift_enabled = false
		_diorama.trigger_impact(Vector2i(2, 1), true)
		_diorama.sync_state(0.016, _board, _intents)


func _process(_delta: float) -> bool:
	_wait_frames -= 1
	if _wait_frames > 0:
		return false
	var img: Image = root.get_texture().get_image()
	var names: Array[String] = ["01_pcb_diorama_intents.png", "02_crit_impact_no_dof.png"]
	var target: String = ProjectSettings.globalize_path(_out_dir).path_join(names[_phase])
	img.save_png(target)
	print("CAPTURED:", target)
	_phase += 1
	if _phase >= names.size():
		quit(0)
		return true
	_apply_scene(_phase)
	_wait_frames = 5
	return false

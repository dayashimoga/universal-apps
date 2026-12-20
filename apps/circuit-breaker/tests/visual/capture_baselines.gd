extends SceneTree
## Captures deterministic 1280x720 V4 golden PNGs for Circuit Breaker PCB diorama + crisp HUD.

var _out_dir: String = "res://tests/visual/golden"
var _diorama: CBPcbDiorama3D
var _hud: CBTacticalHud
var _board: CBBoardSim
var _intents: Array[Dictionary]
var _phase: int = 0
var _wait_frames: int = 10


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--out":
			_out_dir = args[i + 1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))

	root.size = Vector2i(1280, 720)
	_board = CBBoardSim.new()
	_board.setup_sector(1)
	var ai: CBEnemyAI = CBEnemyAI.new()
	_intents = ai.lock_intents(_board)

	_diorama = CBPcbDiorama3D.new()
	root.add_child(_diorama)
	_freeze_particles(_diorama)

	var hud_layer: CanvasLayer = CanvasLayer.new()
	hud_layer.layer = 10
	_hud = CBTacticalHud.new()
	hud_layer.add_child(_hud)
	root.add_child(hud_layer)
	_wait_frames = 10


func _freeze_particles(node: Node) -> void:
	if node is GPUParticles3D:
		var gp: GPUParticles3D = node as GPUParticles3D
		gp.fixed_fps = 60
		gp.randomness = 0.0
		gp.speed_scale = 0.0
		gp.preprocess = 0.25
	for ch in node.get_children():
		_freeze_particles(ch)


func _apply_scene(idx: int) -> void:
	if idx == 0:
		_diorama.tilt_shift_enabled = true
		_diorama.set_hovered_cell(Vector2i(3, 2))
		_diorama.highlight_cells([], [Vector2i(3, 2), Vector2i(4, 2)])
		_diorama.set_knockback_preview(true, Vector2i(3, 2), Vector2i(4, 2), "VOID KILL!")
		_hud.set_active_mode("pulse_push")
		_diorama.sync_state(0.016, _board, _intents)
	else:
		_diorama.tilt_shift_enabled = false
		_diorama.set_knockback_preview(false)
		_diorama.highlight_cells(_board.get_valid_move_tiles("hero"), [])
		_diorama.trigger_impact(Vector2i(3, 2), true)
		_hud.set_active_mode("move")
		_diorama.sync_state(0.016, _board, _intents)


func _process(_delta: float) -> bool:
	if _wait_frames == 9:
		_hud.refresh(_board, true, _intents)
		_apply_scene(_phase)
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
	_wait_frames = 8
	return false

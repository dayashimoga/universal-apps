extends Node
## Main Circuit Breaker scene wiring 8x8 simulation, PCB diorama, SFX, undo stack, and HUD.

var board: CBBoardSim = CBBoardSim.new()
var ai: CBEnemyAI = CBEnemyAI.new()
var cmd_stack: CBCommandStack = CBCommandStack.new()
var diorama: CBPcbDiorama3D
var sfx: CBTacticalSfx
var hud: CBTacticalHud


func _ready() -> void:
	board.add_reactor(Vector2i(1, 1))
	board.set_tile(Vector2i(2, 1), CBBoardSim.Tile.CONDUIT)
	board.set_tile(Vector2i(3, 1), CBBoardSim.Tile.OVERCLOCK_NODE)
	board.set_tile(Vector2i(6, 6), CBBoardSim.Tile.VOID)
	board.add_unit("hero", "player", Vector2i(2, 1), 4, 1)
	board.add_unit("drone", "enemy", Vector2i(5, 4), 3, 0)
	ai.lock_intents(board)

	diorama = CBPcbDiorama3D.new()
	add_child(diorama)
	sfx = CBTacticalSfx.new()
	add_child(sfx)

	var layer: CanvasLayer = CanvasLayer.new()
	hud = CBTacticalHud.new()
	hud.undo_requested.connect(_on_undo)
	hud.end_turn_requested.connect(_on_end_turn)
	layer.add_child(hud)
	add_child(layer)
	hud.refresh(board, cmd_stack.can_undo(), ai.locked_intents)


func _process(delta: float) -> void:
	diorama.sync_state(delta, board, ai.locked_intents)


func _on_undo() -> void:
	if cmd_stack.undo(board, ai)["ok"]:
		sfx.play_relay_click()
		hud.refresh(board, cmd_stack.can_undo(), ai.locked_intents)


func _on_end_turn() -> void:
	cmd_stack.push_snapshot(board, ai)
	CBPowerGraph.apply_turn_shield_overcharges(board)
	ai.execute_intents(board)
	sfx.play_arc_zap(true)
	ai.lock_intents(board)
	hud.refresh(board, cmd_stack.can_undo(), ai.locked_intents)

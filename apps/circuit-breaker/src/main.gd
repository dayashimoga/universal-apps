extends Node
## Main Circuit Breaker scene wiring 8x8 simulation, PCB diorama, SFX, undo stack, and Action Dock.

var board: CBBoardSim = CBBoardSim.new()
var ai: CBEnemyAI = CBEnemyAI.new()
var cmd_stack: CBCommandStack = CBCommandStack.new()
var diorama: CBPcbDiorama3D
var sfx: CBTacticalSfx
var hud: CBTacticalHud
var active_mode: String = "move"
var _sector_status: String = "playing"


func _ready() -> void:
	board.setup_sector(1)
	ai.lock_intents(board)

	diorama = CBPcbDiorama3D.new()
	add_child(diorama)
	sfx = CBTacticalSfx.new()
	add_child(sfx)

	var layer: CanvasLayer = CanvasLayer.new()
	# HUD MUST live on CanvasLayer >= 10, strictly above the layer 0 tilt-shift DoF shader.
	layer.layer = 10
	hud = CBTacticalHud.new()
	hud.action_selected.connect(_on_action_selected)
	hud.undo_requested.connect(_on_undo)
	hud.end_turn_requested.connect(_on_end_turn)
	hud.upgrade_chosen.connect(_on_upgrade_chosen)
	hud.retry_requested.connect(_on_retry)
	layer.add_child(hud)
	add_child(layer)
	_refresh_all()


func _process(delta: float) -> void:
	diorama.sync_state(delta, board, ai.locked_intents)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_M:
				_on_action_selected("move")
			KEY_1:
				_on_action_selected("pulse_push")
			KEY_2:
				_on_action_selected("arc_chain")
			KEY_3:
				_on_action_selected("shield")
			KEY_Z:
				_on_undo()
			KEY_E:
				_on_end_turn()
			KEY_R:
				if _sector_status == "breach":
					_on_retry()
	elif event is InputEventMouseMotion:
		var cell: Vector2i = diorama.screen_to_cell(event.position)
		diorama.set_hovered_cell(cell)
		_update_knockback_preview(cell)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell: Vector2i = diorama.screen_to_cell(event.position)
		if CBBoardSim.in_bounds(cell):
			_handle_cell_click(cell)


func _on_action_selected(mode_id: String) -> void:
	if _sector_status != "playing":
		return
	active_mode = mode_id
	if mode_id == "shield":
		cmd_stack.push_snapshot(board, ai)
		var h_idx: int = board.get_unit_by_id("hero")
		if h_idx != -1:
			board.units[h_idx]["shield"] = mini(3, int(board.units[h_idx]["shield"]) + 1)
			sfx.play_relay_click()
		active_mode = "move"
	_refresh_all()


func _handle_cell_click(cell: Vector2i) -> void:
	if _sector_status != "playing":
		return
	var h_idx: int = board.get_unit_by_id("hero")
	if h_idx == -1:
		return
	var hero_pos: Vector2i = board.units[h_idx]["pos"]
	if active_mode == "move":
		cmd_stack.push_snapshot(board, ai)
		var res: Dictionary = board.move_unit("hero", cell)
		if bool(res["ok"]):
			sfx.play_relay_click()
		else:
			cmd_stack.undo(board, ai)
	elif active_mode == "pulse_push":
		var valid: Array[Vector2i] = board.get_valid_attack_tiles("hero", "pulse_push")
		if valid.has(cell):
			cmd_stack.push_snapshot(board, ai)
			var delta: Vector2i = cell - hero_pos
			var dir: Vector2i = Vector2i(signi(delta.x), signi(delta.y))
			var bonus: int = CBPowerGraph.lightning_bonus_at(board, cell)
			board.apply_attack(cell, 1 + board.hero_bonus_dmg, dir, bonus)
			diorama.trigger_impact(cell, bonus > 0)
			sfx.play_arc_zap(bonus > 0)
	elif active_mode == "arc_chain":
		var valid: Array[Vector2i] = board.get_valid_attack_tiles("hero", "arc_chain")
		if valid.has(cell):
			cmd_stack.push_snapshot(board, ai)
			var bonus: int = CBPowerGraph.lightning_bonus_at(board, cell)
			board.apply_attack(cell, 1 + board.hero_bonus_dmg, Vector2i.ZERO, bonus)
			diorama.trigger_impact(cell, true)
			sfx.play_arc_zap(true)
	_check_sector_status()
	_refresh_all()


func _on_undo() -> void:
	if _sector_status != "playing":
		return
	if cmd_stack.undo(board, ai)["ok"]:
		sfx.play_relay_click()
		_refresh_all()


func _on_end_turn() -> void:
	if _sector_status != "playing":
		return
	cmd_stack.push_snapshot(board, ai)
	CBPowerGraph.apply_turn_shield_overcharges(board)
	ai.execute_intents(board)
	sfx.play_arc_zap(true)
	ai.lock_intents(board)
	_check_sector_status()
	_refresh_all()


func _check_sector_status() -> void:
	_sector_status = board.evaluate_sector_status()
	if _sector_status == "clear":
		hud.show_sector_clear(board.build_upgrade_choices())
	elif _sector_status == "breach":
		hud.show_system_breach()


func _on_upgrade_chosen(upgrade_id: String) -> void:
	board.apply_upgrade(upgrade_id)
	cmd_stack.clear()
	board.setup_sector(board.sector_index + 1)
	ai.lock_intents(board)
	_sector_status = "playing"
	active_mode = "move"
	hud.hide_overlay()
	_refresh_all()


func _on_retry() -> void:
	cmd_stack.clear()
	board.setup_sector(board.sector_index)
	ai.lock_intents(board)
	_sector_status = "playing"
	active_mode = "move"
	hud.hide_overlay()
	_refresh_all()


func _refresh_all() -> void:
	var moves: Array[Vector2i] = []
	var targets: Array[Vector2i] = []
	if _sector_status == "playing":
		if active_mode == "move":
			moves = board.get_valid_move_tiles("hero")
		else:
			targets = board.get_valid_attack_tiles("hero", active_mode)
	diorama.highlight_cells(moves, targets)
	hud.set_active_mode(active_mode)
	hud.refresh(board, cmd_stack.can_undo(), ai.locked_intents)


func _update_knockback_preview(cell: Vector2i) -> void:
	if _sector_status != "playing" or active_mode != "pulse_push":
		diorama.set_knockback_preview(false)
		return
	var h_idx: int = board.get_unit_by_id("hero")
	if h_idx == -1 or not CBBoardSim.in_bounds(cell):
		diorama.set_knockback_preview(false)
		return
	var valid: Array[Vector2i] = board.get_valid_attack_tiles("hero", "pulse_push")
	if not valid.has(cell):
		diorama.set_knockback_preview(false)
		return
	var hero_pos: Vector2i = board.units[h_idx]["pos"]
	var d: Vector2i = cell - hero_pos
	var dir: Vector2i = Vector2i(signi(d.x), signi(d.y))
	var bonus: int = CBPowerGraph.lightning_bonus_at(board, cell)
	var pv: Dictionary = CBPowerGraph.preview_push_outcome(board, cell, dir, bonus)
	diorama.set_knockback_preview(bool(pv["valid"]), pv["origin"], pv["dest"], str(pv["badge"]))

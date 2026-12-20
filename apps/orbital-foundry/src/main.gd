extends Node3D
## Orbital Foundry runtime coordinator tying sim, predictor, PBR renderer, HUD, SFX, and save.

var _puzzles: Array[Dictionary] = []
var _puzzle_idx: int = 0
var _placed_parts: Array = []
var _sim: OFOrbitalSim
var _prediction: Dictionary = {}
var _renderer: OFOrbitalRenderer3D
var _hud: OFFoundryHud
var _sfx: OFFoundrySfx
var _running: bool = false
var _last_captured: int = 0
var _save_data: Dictionary = {"completed": {}, "best_cycle": {}}
var _drag_idx: int = -1
var _drag_mode: String = "none"
var _trajectory_dirty: bool = false
var _prediction_recompute_count: int = 0


func _ready() -> void:
	_puzzles = OFPuzzlePack.get_puzzles()
	var loaded: Dictionary = OFSaveStore.load_state()
	if bool(loaded.get("ok", false)):
		_save_data = loaded["state"]

	_renderer = OFOrbitalRenderer3D.new()
	add_child(_renderer)
	_sfx = OFFoundrySfx.new()
	add_child(_sfx)
	_renderer.snap_clicked.connect(func(h: int) -> void: _sfx.play_snap_click(h))

	_hud = OFFoundryHud.new()
	add_child(_hud)
	_hud.run_pressed.connect(_start_run)
	_hud.reset_pressed.connect(_reset_sector)
	_hud.next_sector_pressed.connect(_next_sector)
	_hud.copy_blueprint_pressed.connect(_copy_blueprint)
	_hud.import_blueprint_requested.connect(_import_blueprint)
	_hud.part_selected.connect(_on_part_selected)

	_load_sector(0)


func _on_part_selected(part_type: String) -> void:
	_hud.set_selected_part(part_type)


func _import_blueprint(code: String) -> void:
	var decoded: Dictionary = OFBlueprintCodec.decode(code)
	if bool(decoded.get("ok", false)):
		_placed_parts = (decoded["parts"] as Array).duplicate(true)
		_reset_sector()


func _load_sector(idx: int) -> void:
	_puzzle_idx = posmod(idx, _puzzles.size())
	var puzzle: Dictionary = _puzzles[_puzzle_idx]
	_placed_parts = (puzzle["reference_blueprint"] as Array).duplicate(true)
	_reset_sector()


func _reset_sector() -> void:
	_running = false
	_last_captured = 0
	var puzzle: Dictionary = _puzzles[_puzzle_idx]
	_sim = OFOrbitalSim.new()
	_sim.load_puzzle(puzzle, _placed_parts)
	_recompute_trajectory()
	_refresh_hud()


func _recompute_trajectory() -> void:
	var puzzle: Dictionary = _puzzles[_puzzle_idx]
	_prediction = OFTrajectoryPredictor.predict(puzzle, _placed_parts, 180)
	_prediction_recompute_count += 1
	_trajectory_dirty = false


func _start_run() -> void:
	_reset_sector()
	_hud.hide_victory_modal()
	_running = true
	_renderer.trigger_launch_recoil()
	_sfx.play_magnetic_hum()


func _next_sector() -> void:
	_load_sector(_puzzle_idx + 1)


func _copy_blueprint() -> void:
	var puzzle: Dictionary = _puzzles[_puzzle_idx]
	var code: String = OFBlueprintCodec.encode(str(puzzle["id"]), _placed_parts)
	DisplayServer.clipboard_set(code)
	_refresh_hud()


func _process(delta: float) -> void:
	if _sim == null:
		return
	if _running:
		_sim.step_tick()
		var cap_now: int = _sim.captured_total()
		if cap_now > _last_captured:
			_last_captured = cap_now
			_sfx.play_kiln_chime()
			if not _sim.capture_events.is_empty():
				var ev: Dictionary = _sim.capture_events[_sim.capture_events.size() - 1]
				_renderer.trigger_kiln_capture(Vector2(float(ev["x"]), float(ev["y"])))
		if _sim.is_solved():
			_running = false
			var puzzle: Dictionary = _puzzles[_puzzle_idx]
			var pid: String = str(puzzle["id"])
			_save_data["completed"][pid] = true
			_save_data["best_cycle"][pid] = _sim.cycle_time
			OFSaveStore.save_state(_save_data)
			_hud.show_victory_modal(puzzle, _sim.get_metrics())
			_refresh_hud()
		elif not _sim.collision_events.is_empty():
			var fc: Dictionary = _sim.collision_events[_sim.collision_events.size() - 1]
			_renderer.trigger_collision_marker(Vector2(float(fc["x"]), float(fc["y"])))
			# Auto-return to Planning Mode preserving all placed parts.
			_reset_sector()
	_renderer.sync_state(delta, _sim, _prediction)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				_start_run()
			KEY_R:
				_reset_sector()
			KEY_1:
				_on_part_selected("well")
			KEY_2:
				_on_part_selected("deflector")
			KEY_3:
				_on_part_selected("rail")
			KEY_4:
				_on_part_selected("splitter")
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var world_xy: Vector2 = _renderer.screen_to_world_xy(event.position)
		if event.pressed:
			if not _running:
				var hit: Dictionary = OFContraptionGizmo.hit_test(_placed_parts, world_xy)
				_drag_idx = int(hit["index"])
				_drag_mode = str(hit["mode"])
		else:
			_drag_idx = -1
			_drag_mode = "none"
	elif event is InputEventMouseMotion and _drag_idx >= 0 and not _running:
		var world_xy: Vector2 = _renderer.screen_to_world_xy(event.position)
		var res: Dictionary = OFContraptionGizmo.apply_drag(
			_placed_parts, _drag_idx, _drag_mode, world_xy
		)
		if bool(res["ok"]):
			_renderer.update_drag_preview(world_xy, bool(res["snapped"]), int(res["harmonic"]), 0.016)
			_trajectory_dirty = true
			var puzzle: Dictionary = _puzzles[_puzzle_idx]
			_sim = OFOrbitalSim.new()
			_sim.load_puzzle(puzzle, _placed_parts)
			if _trajectory_dirty:
				_recompute_trajectory()
			_refresh_hud()


func _refresh_hud() -> void:
	var puzzle: Dictionary = _puzzles[_puzzle_idx]
	var code: String = OFBlueprintCodec.encode(str(puzzle["id"]), _placed_parts)
	_hud.update_sector(puzzle, _sim.get_metrics(), code)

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

	_load_sector(0)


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
	_prediction = OFTrajectoryPredictor.predict(puzzle, _placed_parts, 180)
	_refresh_hud()


func _start_run() -> void:
	_reset_sector()
	_running = true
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
			var pid: String = str(_puzzles[_puzzle_idx]["id"])
			_save_data["completed"][pid] = true
			_save_data["best_cycle"][pid] = _sim.cycle_time
			OFSaveStore.save_state(_save_data)
			_refresh_hud()
	_renderer.sync_state(delta, _sim, _prediction)


func _refresh_hud() -> void:
	var puzzle: Dictionary = _puzzles[_puzzle_idx]
	var code: String = OFBlueprintCodec.encode(str(puzzle["id"]), _placed_parts)
	_hud.update_sector(puzzle, _sim.get_metrics(), code)

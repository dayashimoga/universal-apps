extends Node2D

const SAVE_PATH := "user://road_rush_save.json"

var sim: RRSimulation = RRSimulation.new()
var input_norm: RRInputNormalizer = RRInputNormalizer.new()
var _renderer: RRRendererBridge
var _hud: RRHudController
var _run_counter: int = 1


func _ready() -> void:
	_renderer = RRRendererBridge.new()
	add_child(_renderer)

	_hud = RRHudController.new()
	add_child(_hud)
	_hud.start_requested.connect(_on_start_requested)
	_hud.pause_requested.connect(_on_pause_requested)
	_hud.touch_steer_changed.connect(_on_touch_changed)
	_hud.reduced_shake_toggled.connect(_on_reduced_shake_toggled)

	_load_save()
	var snap := sim.to_snapshot()
	_renderer.render_snapshot(snap)
	_hud.update_from_snapshot(snap)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_on_pause_requested()
	elif event.is_action_pressed("retry") and sim.state == RRSimulation.PlayState.CRASHED:
		_on_start_requested()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		input_norm.swipe_steer = clampf(drag.relative.x * 0.035, -1.0, 1.0)


func _process(delta: float) -> void:
	input_norm.decay_swipe(delta)
	var kb := Input.get_axis("steer_left", "steer_right")
	var joy := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var norm := input_norm.normalize_actions(
		kb,
		joy,
		Input.is_action_pressed("boost"),
		Input.is_action_pressed("brake")
	)

	var prev_state := sim.state
	sim.step(delta, norm)
	if prev_state == RRSimulation.PlayState.PLAYING and sim.state == RRSimulation.PlayState.CRASHED:
		_save_state()

	var snap := sim.to_snapshot()
	_renderer.render_snapshot(snap)
	_hud.update_from_snapshot(snap)


func _on_start_requested() -> void:
	_run_counter += 1
	sim.start_run(1337 + _run_counter)
	_renderer.render_snapshot(sim.to_snapshot())
	_hud.update_from_snapshot(sim.to_snapshot())


func _on_pause_requested() -> void:
	sim.toggle_pause()
	_hud.update_from_snapshot(sim.to_snapshot())


func _on_touch_changed(left_on: bool, right_on: bool) -> void:
	input_norm.touch_left_active = left_on
	input_norm.touch_right_active = right_on


func _on_reduced_shake_toggled(enabled: bool) -> void:
	_renderer.reduced_shake = enabled
	_save_state()


func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		var data := parsed as Dictionary
		sim.best_score = int(data.get("best_score", 0))
		var shake := bool(data.get("reduced_shake", false))
		_renderer.reduced_shake = shake
		_hud.set_reduced_shake_ui(shake)


func _save_state() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"best_score": sim.best_score,
		"reduced_shake": _renderer.reduced_shake,
	}))

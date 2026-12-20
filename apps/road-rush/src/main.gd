extends Node

const SAVE_PATH := "user://road_rush_save.json"

var sim: RRSimulation = RRSimulation.new()
var garage: RRGarage = RRGarage.new()
var input_norm: RRInputNormalizer = RRInputNormalizer.new()
var _renderer: RRRendererBridge
var _hud: RRHudController
var _sfx: RRSfxEngine
var _run_counter: int = 1
var _slowmo_timer: float = 0.0
var _garage_open: bool = false
var _best_replay_dict: Dictionary = {}
var _settings: Dictionary = {
	"graphics_quality": "high",
	"colorblind_palette": "default",
	"reduced_shake": false,
	"reduced_flash": false,
	"audio_muted": false,
	"haptics_enabled": true,
}


func _ready() -> void:
	_renderer = RRRendererBridge.new()
	add_child(_renderer)

	_sfx = RRSfxEngine.new()
	add_child(_sfx)

	_hud = RRHudController.new()
	add_child(_hud)
	_hud.start_requested.connect(_on_start_requested)
	_hud.pause_requested.connect(_on_pause_requested)
	_hud.touch_steer_changed.connect(_on_touch_changed)
	_hud.settings_changed.connect(_on_settings_changed)
	_hud.garage_buy_vehicle.connect(_on_buy_vehicle)
	_hud.garage_buy_upgrade.connect(_on_buy_upgrade)
	_hud.garage_panel_toggled.connect(_on_garage_toggled)

	_load_save()
	_apply_settings()
	_hud.refresh_garage_ui(garage)
	var snap := sim.to_snapshot()
	if _garage_open:
		snap["garage_preview"] = true
		snap["garage_color"] = str(garage.compute_effective_stats().get("color", "#FF3B30"))
	_renderer.render_snapshot(snap)
	_hud.update_from_snapshot(snap, garage.credits)

	if OS.get_cmdline_args().has("--benchmark") or OS.get_cmdline_user_args().has("--benchmark"):
		var report: Dictionary = RRPerfProfiler.run_benchmark(
			_renderer.get_renderer_3d(), "perf_report.json", 10.0
		)
		print("BENCHMARK_P99_MS:", report["overall_p99_ms"])
		print("BENCHMARK_WITHIN_BUDGET:", report["within_budget"])
		get_tree().quit(0 if bool(report["within_budget"]) else 1)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_on_pause_requested()
	elif event.is_action_pressed("retry") and sim.state == RRSimulation.PlayState.CRASHED:
		_on_start_requested(sim.mode_id, false)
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

	var step_dt := delta
	if _slowmo_timer > 0.0:
		_slowmo_timer = maxf(0.0, _slowmo_timer - delta)
		step_dt = delta * 0.35

	var prev_state := sim.state
	sim.step(step_dt, norm)
	for ev in sim.pop_events():
		_sfx.trigger_event(ev)
		_renderer.trigger_event(ev)
		if ev == "near_miss":
			_hud.trigger_popup("+%d NEAR MISS!" % (120 * sim.combo), Color("#FACC15"))
			if not _renderer.reduced_shake:
				_slowmo_timer = 0.16
		elif ev == "shield":
			_hud.trigger_popup("SHIELD ABSORBED!", Color("#22D3EE"))
		elif ev == "victory":
			_hud.trigger_popup("SECTOR CLEARED!", Color("#10B981"))

	_sfx.update_engine_rpm(
		sim.speed_mps * 3.6, sim.state == RRSimulation.PlayState.PLAYING, delta
	)

	if prev_state == RRSimulation.PlayState.PLAYING and (
		sim.state == RRSimulation.PlayState.CRASHED
		or sim.state == RRSimulation.PlayState.COMPLETED
	):
		garage.credits += sim.run_credits
		if sim.score >= sim.best_score and sim.replay_recorder != null:
			_best_replay_dict = sim.replay_recorder.to_dict()
		_hud.refresh_garage_ui(garage)
		_save_state()

	var snap := sim.to_snapshot()
	if _garage_open:
		snap["garage_preview"] = true
		snap["garage_color"] = str(garage.compute_effective_stats().get("color", "#FF3B30"))
	_renderer.render_snapshot(snap)
	_hud.update_from_snapshot(snap, garage.credits)


func _on_start_requested(mode_id: String, ghost_enabled: bool) -> void:
	_run_counter += 1
	var run_seed := (
		RRModes.compute_daily_seed(Time.get_date_string_from_system())
		if mode_id == RRModes.MODE_DAILY
		else 1337 + _run_counter
	)
	if ghost_enabled and not _best_replay_dict.is_empty():
		sim.set_ghost_trace(RRReplay.from_dict(_best_replay_dict).build_ghost_player_positions())
	else:
		sim.set_ghost_trace([])

	_slowmo_timer = 0.0
	_renderer.reset_fx()
	var variant_arg: Variant = _hud.get_selected_variant()
	sim.start_run(run_seed, mode_id, garage.compute_effective_stats(), true, variant_arg)
	var snap := sim.to_snapshot()
	if _garage_open:
		snap["garage_preview"] = true
		snap["garage_color"] = str(garage.compute_effective_stats().get("color", "#FF3B30"))
	_renderer.render_snapshot(snap)
	_hud.update_from_snapshot(snap, garage.credits)


func _on_pause_requested() -> void:
	sim.toggle_pause()
	_hud.update_from_snapshot(sim.to_snapshot(), garage.credits)


func _on_touch_changed(left_on: bool, right_on: bool) -> void:
	input_norm.touch_left_active = left_on
	input_norm.touch_right_active = right_on


func _on_settings_changed(new_cfg: Dictionary) -> void:
	_settings = new_cfg
	_apply_settings()
	_save_state()


func _on_garage_toggled(is_open: bool) -> void:
	_garage_open = is_open


func _on_buy_vehicle(vehicle_id: String) -> void:
	if garage.unlock_or_select(vehicle_id):
		var stats := garage.compute_effective_stats()
		sim.player.color_hex = str(stats.get("color", "#FF3B30"))
		_hud.refresh_garage_ui(garage)
		_hud.update_from_snapshot(sim.to_snapshot(), garage.credits)
		_save_state()


func _on_buy_upgrade(stat_key: String) -> void:
	if garage.buy_upgrade(stat_key):
		_hud.refresh_garage_ui(garage)
		_hud.update_from_snapshot(sim.to_snapshot(), garage.credits)
		_save_state()


func _apply_settings() -> void:
	_renderer.graphics_quality = str(_settings.get("graphics_quality", "high"))
	_renderer.colorblind_palette = str(_settings.get("colorblind_palette", "default"))
	_renderer.reduced_shake = bool(_settings.get("reduced_shake", false))
	_renderer.reduced_flash = bool(_settings.get("reduced_flash", false))
	_sfx.muted = bool(_settings.get("audio_muted", false))
	_sfx.haptics_enabled = bool(_settings.get("haptics_enabled", true))


func _load_save() -> void:
	var res := RRSaveStore.load_from_path(SAVE_PATH)
	if not bool(res.get("ok", false)):
		return
	var data: Dictionary = res["payload"]
	sim.best_score = int(data.get("best_score", 0))
	var g_data: Variant = data.get("garage", {})
	if g_data is Dictionary:
		garage.load_from_dict(g_data as Dictionary)
	var s_data: Variant = data.get("settings", {})
	if s_data is Dictionary:
		for k in _settings.keys():
			if (s_data as Dictionary).has(k):
				_settings[k] = (s_data as Dictionary)[k]
	var rep_data: Variant = data.get("best_replay", {})
	if rep_data is Dictionary:
		_best_replay_dict = rep_data as Dictionary
	_hud.apply_settings_ui(_settings)


func _save_state() -> void:
	RRSaveStore.save_to_path(SAVE_PATH, {
		"best_score": sim.best_score,
		"garage": garage.to_dict(),
		"settings": _settings,
		"best_replay": _best_replay_dict,
	})

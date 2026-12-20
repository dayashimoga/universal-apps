extends SceneTree
## Captures deterministic 1280x720 V4 golden PNGs for Orbital Foundry + crisp layer-10 HUD.

var _out_dir: String = "res://tests/visual/golden"
var _renderer: OFOrbitalRenderer3D
var _hud: OFFoundryHud
var _phase: int = 0
var _wait_frames: int = 12
var _frame_times_ms: Array[float] = []
var _warmup_done: bool = false


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--out":
			_out_dir = args[i + 1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))

	root.size = Vector2i(1280, 720)
	_renderer = OFOrbitalRenderer3D.new()
	root.add_child(_renderer)
	_hud = OFFoundryHud.new()
	root.add_child(_hud)


func _apply_scene(idx: int) -> void:
	var sim := OFOrbitalSim.new()
	if idx == 0:
		var p: Dictionary = OFPuzzlePack.get_puzzle_by_id("OF-01")
		sim.load_puzzle(p, p["reference_blueprint"])
		var pred: Dictionary = OFTrajectoryPredictor.predict(p, p["reference_blueprint"], 180)
		var code: String = OFBlueprintCodec.encode("OF-01", p["reference_blueprint"])
		_hud.update_sector(p, sim.get_metrics(), code)
		_renderer.sync_state(0.016, sim, pred)
	else:
		var crash := {
			"id": "CR-VIS",
			"name": "Collision Preview",
			"par_parts": 1,
			"par_cycle": 120,
			"par_energy": 25,
			"emitter": {"x": -7.5, "y": 0.0, "vx": 6.0, "vy": 0.0, "count": 1, "interval_ticks": 1},
			"wells": [{"id": "w1", "x": 3.8, "y": 3.2, "mu": 20.0, "radius": 0.85, "softening": 0.8}],
			"obstacles": [{"id": "o1", "x": 0.0, "y": 0.0, "radius": 1.0}],
			"kilns": [{"id": "k1", "x": 7.5, "y": 0.0, "radius": 1.25, "required": 1}],
		}
		sim.load_puzzle(crash, [])
		for _t in range(28):
			sim.step_tick()
		var pred: Dictionary = OFTrajectoryPredictor.predict(crash, [], 180)
		_hud.update_sector(crash, sim.get_metrics(), "OF1:")
		_renderer.trigger_kiln_capture(Vector2(7.5, 0.0))
		_renderer.trigger_collision_marker(Vector2(-1.0, 0.0))
		_renderer.sync_state(0.016, sim, pred)


func _process(delta: float) -> bool:
	if _wait_frames == 11:
		_apply_scene(_phase)
	if _warmup_done:
		_frame_times_ms.append(delta * 1000.0)
	_wait_frames -= 1
	if _wait_frames > 0:
		return false
	_warmup_done = true
	var img: Image = root.get_texture().get_image()
	var names: Array[String] = ["01_safe_orbital_arc.png", "02_collision_warning_and_kiln.png"]
	var target: String = ProjectSettings.globalize_path(_out_dir).path_join(names[_phase])
	img.save_png(target)
	print("CAPTURED:", target)
	_phase += 1
	if _phase >= names.size():
		_frame_times_ms.sort()
		if not _frame_times_ms.is_empty():
			var n: int = _frame_times_ms.size() - 1
			var idx: int = mini(n, int(float(n) * 0.99))
			print("PERF_P99_MS:", snappedf(_frame_times_ms[idx], 0.01))
		quit(0)
		return true
	_wait_frames = 12
	return false

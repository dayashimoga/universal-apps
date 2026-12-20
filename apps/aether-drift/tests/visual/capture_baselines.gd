extends SceneTree
## Captures deterministic 1280x720 golden PNGs for Aether Drift renderer visual regression.

const OUT_ARG := "--out"
var _out_dir: String = "res://tests/visual/golden"
var _renderer: ADRenderer3D
var _sim: ADGrappleSim
var _gen: ADLevelGen
var _phase: int = 0
var _wait_frames: int = 6


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == OUT_ARG:
			_out_dir = args[i + 1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))

	root.size = Vector2i(1280, 720)
	_sim = ADGrappleSim.new()
	_sim.reset(Vector2(140.0, 260.0), 132.0)
	_gen = ADLevelGen.new()
	_gen.reset(1337, Vector2(220.0, 180.0))
	_gen.generate_ahead(2400.0)

	_renderer = ADRenderer3D.new()
	root.add_child(_renderer)
	_apply_scene(0)


func _apply_scene(idx: int) -> void:
	if idx == 0:
		_sim.vel = Vector2(260.0, 0.0)
		_sim.beat_clock.beat_phase = 0.05
		_renderer.reduced_motion = false
		_renderer.trigger_launch_squash()
		_renderer.step_visual_state(1.0 / 60.0, _sim, _gen.anchors)
	elif idx == 1:
		var anc: Dictionary = _gen.anchors[1]
		_sim.try_latch(anc["pos"], int(anc["id"]))
		_sim.vel = Vector2(1280.0, -90.0)
		_sim.beat_clock.beat_phase = 0.12
		var anc_p: Vector2 = anc["pos"]
		_renderer.trigger_latch_fx("PERFECT", Vector3(anc_p.x * 0.02, (320.0 - anc_p.y) * 0.02, 0.0))
		_renderer.step_visual_state(1.0 / 60.0, _sim, _gen.anchors)
	else:
		_renderer.reduced_motion = true
		_renderer.step_visual_state(1.0 / 60.0, _sim, _gen.anchors)


func _process(_delta: float) -> bool:
	_wait_frames -= 1
	if _wait_frames > 0:
		return false
	var img: Image = root.get_texture().get_image()
	var names: Array[String] = [
		"01_launch_pulse.png",
		"02_perfect_latch_warp.png",
		"03_reduced_motion.png",
	]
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

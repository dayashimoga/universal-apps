extends SceneTree
## Captures deterministic 1280x720 golden PNGs for Aether Drift V4 visual regression.

const OUT_ARG := "--out"
var _out_dir: String = "res://tests/visual/golden"
var _renderer: ADRenderer3D
var _hud: ADAetherHud
var _sim: ADGrappleSim
var _gen: ADLevelGen
var _phase: int = 0
var _initialized_scene: bool = false
var _wait_frames: int = 6


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == OUT_ARG:
			_out_dir = args[i + 1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))

	root.size = Vector2i(1280, 720)
	_sim = ADGrappleSim.new()
	_sim.reset(Vector2(140.0, 260.0), 120.0)
	_gen = ADLevelGen.new()
	_gen.reset(1337, Vector2(220.0, 180.0))
	_gen.generate_ahead(2400.0)

	_renderer = ADRenderer3D.new()
	root.add_child(_renderer)

	var ui_layer: CanvasLayer = CanvasLayer.new()
	ui_layer.layer = 10
	_hud = ADAetherHud.new()
	ui_layer.add_child(_hud)
	root.add_child(ui_layer)


func _apply_scene(idx: int) -> void:
	_renderer.reset_trail()
	_hud.reset_popups()
	if idx == 0:
		_sim.reset(Vector2(140.0, 280.0), 120.0)
		_sim.vel = Vector2(360.0, -90.0)
		_sim.beat_clock.beat_phase = 0.04
		_sim.beat_clock.multiplier = 1.0
		_renderer.reduced_motion = false
		_renderer.reduced_flash = false
		_renderer.set_onboarding_visible(true, Vector2(220.0, 180.0))
		_renderer.trigger_launch_squash()
		for _t in range(12):
			_sim.pos = Vector2(140.0 - float(11 - _t) * 14.0, 280.0 + float(11 - _t) * 3.0)
			_renderer.step_visual_state(1.0 / 60.0, _sim, _gen.anchors, _gen.barriers)
		_hud.update_hud(0, 1.0, "NONE", 0.04, Vector2(460.0, 340.0))
		_hud.update_dash_and_sector(0.0, 120.0, 0, 0.0, ADGrappleSim.DASH_COOLDOWN_S)
	elif idx == 1:
		var anc: Dictionary = _gen.anchors[1]
		_sim.pos = Vector2(anc["pos"].x - 140.0, anc["pos"].y + 120.0)
		_sim.beat_clock.beat_phase = 0.03
		_sim.beat_clock.multiplier = 2.75
		_sim.score = 1850
		_sim.distance_m = 48.0
		_sim.try_latch(anc["pos"], int(anc["id"]))
		_sim.vel = Vector2(1280.0, -140.0)
		_renderer.reduced_motion = false
		_renderer.reduced_flash = false
		_renderer.set_onboarding_visible(false)
		var anc_p: Vector2 = anc["pos"]
		var anc_w: Vector3 = Vector3(anc_p.x * 0.02, (320.0 - anc_p.y) * 0.02, 0.0)
		_renderer.trigger_latch_fx("PERFECT", anc_w)
		for _s in range(14):
			_renderer.step_visual_state(1.0 / 60.0, _sim, _gen.anchors, _gen.barriers)
		_hud.update_hud(1850, 2.75, "PERFECT", 0.03, Vector2(520.0, 320.0))
		_hud.update_dash_and_sector(48.0, 120.0, 0, 0.0, ADGrappleSim.DASH_COOLDOWN_S)
		_hud.show_grade_popup("PERFECT", "PERFECT", 0.25, Vector2(620.0, 260.0))
	else:
		_sim.vel = Vector2(1100.0, 0.0)
		_sim.beat_clock.multiplier = 3.5
		_sim.beat_clock.beat_phase = 0.25
		_renderer.reduced_motion = true
		_renderer.reduced_flash = true
		_renderer.set_onboarding_visible(false)
		for _r in range(14):
			_renderer.step_visual_state(1.0 / 60.0, _sim, _gen.anchors, _gen.barriers)
		_hud.update_hud(3200, 3.5, "GOOD", 0.25, Vector2(460.0, 340.0))
		_hud.update_dash_and_sector(120.0, 120.0, 0, 0.28, ADGrappleSim.DASH_COOLDOWN_S)


func _process(_delta: float) -> bool:
	if not _initialized_scene:
		_initialized_scene = true
		_apply_scene(0)
		_wait_frames = 6
		return false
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
	_wait_frames = 6
	return false

extends SceneTree
## Captures 6 deterministic 1280x720 golden PNGs for Road Rush visual regression gating.

const SCENES := [
	"01_title.png",
	"02_biome_canyon.png",
	"03_biome_metropolis.png",
	"04_biome_storm.png",
	"05_turntable_garage.png",
	"06_colorblind_mode.png",
]

var _out_dir: String = "res://tests/visual/golden"
var _bridge: RRRendererBridge
var _phase: int = 0
var _wait_frames: int = 10


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--out":
			_out_dir = args[i + 1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))

	root.size = Vector2i(1280, 720)
	_bridge = RRRendererBridge.new()
	root.add_child(_bridge)
	_freeze_particle_seeds(_bridge)
	_apply_scene(0)


func _freeze_particle_seeds(node: Node) -> void:
	if node is GPUParticles3D:
		var gp := node as GPUParticles3D
		gp.fixed_fps = 60
		gp.randomness = 0.0
		gp.speed_scale = 0.0
		gp.preprocess = 0.4
	for child in node.get_children():
		_freeze_particle_seeds(child)


func _base_traffic() -> Array[Dictionary]:
	return [
		{
			"x_m": -2.4,
			"z_m": 28.0,
			"heading_rad": 0.0,
			"archetype": "sedan",
			"color": "#F8FAFC",
		},
		{
			"x_m": 3.2,
			"z_m": 54.0,
			"heading_rad": 0.0,
			"archetype": "truck",
			"color": "#FACC15",
		},
	]


func _apply_scene(idx: int) -> void:
	_bridge.graphics_quality = "high"
	_bridge.colorblind_palette = "default"
	_bridge.reset_fx()

	var snap: Dictionary = {
		"weather": "clear",
		"road_scroll_m": 0.0,
		"speed_kmh": 0.0,
		"camera_trauma": 0.0,
		"shield_charges": 0,
		"dt": 1.0 / 60.0,
		"player": {"x_m": 0.0, "heading_rad": 0.0, "color": "#FF3B30"},
		"traffic": [],
		"pickups": [],
	}

	match idx:
		0:
			snap["road_scroll_m"] = 0.0
			snap["speed_kmh"] = 85.0
		1:
			snap["biome"] = "canyon"
			snap["road_scroll_m"] = 40.0
			snap["speed_kmh"] = 148.0
			snap["shield_charges"] = 1
			snap["traffic"] = _base_traffic()
			snap["pickups"] = [{"x_m": 0.0, "z_m": 20.0, "kind": "coin"}]
		2:
			snap["biome"] = "metropolis"
			snap["road_scroll_m"] = 640.0
			snap["speed_kmh"] = 165.0
			snap["traffic"] = _base_traffic()
		3:
			snap["biome"] = "storm"
			snap["weather"] = "neon_rain"
			snap["road_scroll_m"] = 1240.0
			snap["speed_kmh"] = 172.0
			snap["traffic"] = _base_traffic()
		4:
			snap["garage_preview"] = true
			snap["garage_color"] = "#22D3EE"
			snap["road_scroll_m"] = 12.0
		5:
			_bridge.colorblind_palette = "deuteranopia"
			snap["biome"] = "canyon"
			snap["road_scroll_m"] = 88.0
			snap["speed_kmh"] = 152.0
			snap["shield_charges"] = 1
			snap["traffic"] = _base_traffic()

	_bridge.render_snapshot(snap)
	_restart_particles(_bridge)


func _restart_particles(node: Node) -> void:
	if node is GPUParticles3D:
		(node as GPUParticles3D).restart()
	for child in node.get_children():
		_restart_particles(child)


func _process(_delta: float) -> bool:
	_wait_frames -= 1
	if _wait_frames > 0:
		return false
	var img: Image = root.get_texture().get_image()
	var target: String = ProjectSettings.globalize_path(_out_dir).path_join(SCENES[_phase])
	img.save_png(target)
	print("CAPTURED:", target)
	_phase += 1
	if _phase >= SCENES.size():
		quit(0)
		return true
	_apply_scene(_phase)
	_wait_frames = 6
	return false

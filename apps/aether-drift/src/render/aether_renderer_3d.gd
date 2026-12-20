class_name ADRenderer3D
extends Node3D
## 3-layer MultiMesh parallax skyline with lit-window shaders, atmospheric depth fog,
## articulated cyber-glider silhouette, multiplier ribbon trail, and plucked plasma tether.

const PARALLAX_LAYERS: int = 3
const PARALLAX_SPEEDS: Array[float] = [0.14, 0.34, 0.62]
const LAUNCH_SCALE: Vector2 = Vector2(0.82, 1.24)
const LAND_SCALE: Vector2 = Vector2(1.22, 0.78)
const SPRING_STIFFNESS: float = 220.0
const SPRING_DAMPING: float = 18.0
const PLUCK_FREQ_HZ: float = 40.0
const PLUCK_DURATION_S: float = 0.160
const HITSTOP_PERFECT_S: float = 0.033
const WORLD_SCALE: float = 0.02
const BARRIER_POOL_SIZE: int = 8
const TRAIL_POINTS: int = 20
const CAMERA_BASE_FOV: float = 52.0
const CAMERA_MAX_FOV_BOOST: float = 11.0
const MAX_LEAD_AHEAD_PX: float = 140.0
const CAMERA_BASE_OFFSET_X: float = 1.8

var reduced_motion: bool = false
var reduced_flash: bool = false

var _parallax_roots: Array[Node3D] = []
var _runner_mesh: Node3D
var _runner_mat: StandardMaterial3D
var _runner_hull_mat: StandardMaterial3D
var _runner_accent_mat: StandardMaterial3D
var _trail_instance: MeshInstance3D
var _trail_mesh: ImmediateMesh
var _trail_mat: StandardMaterial3D
var _trail_points: PackedVector3Array = PackedVector3Array()
var _trail_count: int = 0
var _trail_head: int = 0
var _anchor_pool: Array[MeshInstance3D] = []
var _next_anchor_ring: MeshInstance3D
var _next_anchor_core: MeshInstance3D
var _next_ring_mat: StandardMaterial3D
var _next_core_mat: StandardMaterial3D
var _onboarding_root: Node3D
var _onboarding_label: Label3D
var _barrier_pool: Array[MeshInstance3D] = []
var _barrier_active_mat: StandardMaterial3D
var _barrier_sliced_mat: StandardMaterial3D
var _abyss_floor: MeshInstance3D
var _abyss_rail: MeshInstance3D
var _abyss_mat: StandardMaterial3D
var _tether_instance: MeshInstance3D
var _tether_mesh: ImmediateMesh
var _tether_mat: StandardMaterial3D
var _shockwave_ring: MeshInstance3D
var _speed_warp_rect: ColorRect
var _beat_mat: ShaderMaterial
var _speed_warp_mat: ShaderMaterial
var _camera: Camera3D

var _scale_state: Vector2 = Vector2.ONE
var _scale_vel: Vector2 = Vector2.ZERO
var _pluck_timer_s: float = 0.0
var _hitstop_timer_s: float = 0.0
var _shockwave_timer_s: float = 0.0
var _shockwave_origin: Vector3 = Vector3.ZERO
var _camera_lead_x: float = 0.0
var _frame_times_ms: Array[float] = []


func _ready() -> void:
	_setup_environment()
	_setup_shaders()
	_setup_parallax_layers()
	_setup_runner_and_fx()


func _setup_environment() -> void:
	var env_node: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.018, 0.045)
	env.fog_enabled = true
	env.fog_light_color = Color(0.012, 0.018, 0.045)
	env.fog_density = 0.020
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.18, 0.25, 0.44)
	env.ambient_light_energy = 0.78
	env.glow_enabled = true
	env.glow_intensity = 0.48
	env.glow_bloom = 0.16
	env_node.environment = env
	add_child(env_node)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35.0, 28.0, 0.0)
	sun.light_color = Color(0.75, 0.88, 1.0)
	sun.light_energy = 1.4
	add_child(sun)

	_camera = Camera3D.new()
	_camera.fov = 52.0
	_camera.position = Vector3(3.0, 2.0, 14.0)
	add_child(_camera)


func _setup_shaders() -> void:
	var beat_shader: Shader = load("res://src/render/shaders/beat_pulse.gdshader")
	_beat_mat = ShaderMaterial.new()
	_beat_mat.shader = beat_shader
	_beat_mat.set_shader_parameter("base_color", Color(0.05, 0.09, 0.18))
	_beat_mat.set_shader_parameter("rim_color", Color(0.13, 0.83, 0.93))
	_beat_mat.set_shader_parameter("beat_phase", 0.0)

	var warp_shader: Shader = load("res://src/render/shaders/speed_warp.gdshader")
	_speed_warp_mat = ShaderMaterial.new()
	_speed_warp_mat.shader = warp_shader
	_speed_warp_mat.set_shader_parameter("speed", 0.0)
	_speed_warp_mat.set_shader_parameter("reduced_motion", false)
	_speed_warp_mat.set_shader_parameter("reduced_flash", false)

	var overlay: CanvasLayer = CanvasLayer.new()
	overlay.layer = 0
	_speed_warp_rect = ColorRect.new()
	_speed_warp_rect.material = _speed_warp_mat
	_speed_warp_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_speed_warp_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(_speed_warp_rect)
	add_child(overlay)


func _setup_parallax_layers() -> void:
	var city_shader: Shader = load("res://src/render/shaders/city_windows.gdshader")
	var base_colors: Array[Color] = [
		Color(0.035, 0.055, 0.125),
		Color(0.045, 0.075, 0.165),
		Color(0.055, 0.095, 0.205),
	]
	var win_colors: Array[Color] = [
		Color(0.12, 0.55, 0.85),
		Color(0.16, 0.72, 0.94),
		Color(0.22, 0.86, 0.98),
	]
	var fog_mixes: Array[float] = [0.46, 0.28, 0.12]
	var densities: Array[float] = [0.38, 0.52, 0.62]
	for idx in range(PARALLAX_LAYERS):
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = city_shader
		mat.set_shader_parameter("building_color", base_colors[idx])
		mat.set_shader_parameter("window_color", win_colors[idx])
		mat.set_shader_parameter("accent_color", Color(0.98, 0.66, 0.18))
		mat.set_shader_parameter("fog_color", Color(0.035, 0.051, 0.118))
		mat.set_shader_parameter("layer_seed", float(idx + 1))
		mat.set_shader_parameter("fog_mix", fog_mixes[idx])
		mat.set_shader_parameter("lit_density", densities[idx])
		var layer_mmi: MultiMeshInstance3D = ADSkylineAndGliderFactory.build_skyline_layer(idx, mat)
		_parallax_roots.append(layer_mmi)
		add_child(layer_mmi)


func _setup_runner_and_fx() -> void:
	_runner_hull_mat = StandardMaterial3D.new()
	_runner_hull_mat.albedo_color = Color(0.12, 0.16, 0.26)
	_runner_hull_mat.metallic = 0.65
	_runner_hull_mat.roughness = 0.28

	_runner_accent_mat = StandardMaterial3D.new()
	_runner_accent_mat.albedo_color = Color(0.86, 0.92, 1.0)
	_runner_accent_mat.metallic = 0.35
	_runner_accent_mat.roughness = 0.22

	_runner_mat = StandardMaterial3D.new()
	_runner_mat.albedo_color = Color(0.95, 0.97, 1.0)
	_runner_mat.emission_enabled = true
	_runner_mat.emission = Color(0.22, 0.85, 0.98)
	_runner_mat.emission_energy_multiplier = 2.0

	_runner_mesh = ADSkylineAndGliderFactory.build_cyber_glider(
		_runner_hull_mat,
		_runner_accent_mat,
		_runner_mat,
	)
	add_child(_runner_mesh)

	_trail_points.resize(TRAIL_POINTS)
	_trail_count = 0
	_trail_head = 0
	_trail_mesh = ImmediateMesh.new()
	_trail_instance = MeshInstance3D.new()
	_trail_instance.mesh = _trail_mesh
	_trail_mat = StandardMaterial3D.new()
	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_mat.albedo_color = Color(0.13, 0.83, 0.93, 0.78)
	_trail_instance.material_override = _trail_mat
	add_child(_trail_instance)

	_setup_abyss_and_barriers()

	for _i in range(18):
		var node: MeshInstance3D = MeshInstance3D.new()
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = 0.24
		torus.outer_radius = 0.44
		node.mesh = torus
		node.rotation_degrees.x = 90.0
		node.material_override = _beat_mat
		node.visible = false
		_anchor_pool.append(node)
		add_child(node)

	_setup_beat_ring_and_onboarding()

	_tether_mesh = ImmediateMesh.new()
	_tether_instance = MeshInstance3D.new()
	_tether_instance.mesh = _tether_mesh
	_tether_mat = StandardMaterial3D.new()
	_tether_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tether_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tether_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tether_mat.albedo_color = Color(0.22, 0.94, 1.0, 0.95)
	_tether_instance.material_override = _tether_mat
	add_child(_tether_instance)

	_shockwave_ring = MeshInstance3D.new()
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.42
	ring.outer_radius = 0.50
	_shockwave_ring.mesh = ring
	_shockwave_ring.rotation_degrees.x = 90.0
	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1.0, 0.85, 0.25)
	_shockwave_ring.material_override = ring_mat
	_shockwave_ring.visible = false
	add_child(_shockwave_ring)


func _setup_abyss_and_barriers() -> void:
	var abyss_y: float = _to_world(Vector2(0.0, ADGrappleSim.FLOOR_ABYSS_Y)).y
	_abyss_mat = StandardMaterial3D.new()
	_abyss_mat.albedo_color = Color(0.055, 0.008, 0.018)
	_abyss_mat.emission_enabled = true
	_abyss_mat.emission = Color(0.45, 0.035, 0.095)
	_abyss_mat.emission_energy_multiplier = 0.35

	_abyss_floor = MeshInstance3D.new()
	var floor_box: BoxMesh = BoxMesh.new()
	floor_box.size = Vector3(64.0, 2.8, 4.5)
	_abyss_floor.mesh = floor_box
	_abyss_floor.material_override = _abyss_mat
	_abyss_floor.position = Vector3(0.0, abyss_y - 1.45, 0.0)
	add_child(_abyss_floor)

	_abyss_rail = MeshInstance3D.new()
	var rail_box: BoxMesh = BoxMesh.new()
	rail_box.size = Vector3(64.0, 0.12, 0.45)
	_abyss_rail.mesh = rail_box
	var rail_mat: StandardMaterial3D = StandardMaterial3D.new()
	rail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rail_mat.albedo_color = Color(0.957, 0.247, 0.369)
	_abyss_rail.material_override = rail_mat
	_abyss_rail.position = Vector3(0.0, abyss_y, 0.2)
	add_child(_abyss_rail)

	_barrier_active_mat = StandardMaterial3D.new()
	_barrier_active_mat.albedo_color = Color(0.957, 0.247, 0.369, 0.88)
	_barrier_active_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_barrier_active_mat.emission_enabled = true
	_barrier_active_mat.emission = Color(0.957, 0.247, 0.369)
	_barrier_active_mat.emission_energy_multiplier = 2.0

	_barrier_sliced_mat = StandardMaterial3D.new()
	_barrier_sliced_mat.albedo_color = Color(0.13, 0.83, 0.93, 0.25)
	_barrier_sliced_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_barrier_sliced_mat.emission_enabled = true
	_barrier_sliced_mat.emission = Color(0.13, 0.83, 0.93)
	_barrier_sliced_mat.emission_energy_multiplier = 0.65

	for _b in range(BARRIER_POOL_SIZE):
		var gate: MeshInstance3D = MeshInstance3D.new()
		var gate_box: BoxMesh = BoxMesh.new()
		gate_box.size = Vector3(ADLevelGen.BARRIER_WIDTH * WORLD_SCALE, 1.0, 0.5)
		gate.mesh = gate_box
		gate.material_override = _barrier_active_mat
		gate.visible = false
		_barrier_pool.append(gate)
		add_child(gate)


func _setup_beat_ring_and_onboarding() -> void:
	_next_ring_mat = StandardMaterial3D.new()
	_next_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_next_ring_mat.albedo_color = Color(0.13, 0.83, 0.93, 0.92)
	_next_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_next_anchor_ring = MeshInstance3D.new()
	var conv_torus: TorusMesh = TorusMesh.new()
	conv_torus.inner_radius = 0.48
	conv_torus.outer_radius = 0.56
	_next_anchor_ring.mesh = conv_torus
	_next_anchor_ring.rotation_degrees.x = 90.0
	_next_anchor_ring.material_override = _next_ring_mat
	_next_anchor_ring.visible = false
	add_child(_next_anchor_ring)

	_next_core_mat = StandardMaterial3D.new()
	_next_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_next_core_mat.albedo_color = Color(0.13, 0.83, 0.93, 0.95)
	_next_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_next_anchor_core = MeshInstance3D.new()
	var core_sphere: SphereMesh = SphereMesh.new()
	core_sphere.radius = 0.20
	core_sphere.height = 0.40
	_next_anchor_core.mesh = core_sphere
	_next_anchor_core.material_override = _next_core_mat
	_next_anchor_core.visible = false
	add_child(_next_anchor_core)

	_onboarding_root = Node3D.new()
	_onboarding_root.visible = false
	var stem: MeshInstance3D = MeshInstance3D.new()
	var stem_box: BoxMesh = BoxMesh.new()
	stem_box.size = Vector3(0.04, 0.95, 0.04)
	stem.mesh = stem_box
	var stem_mat: StandardMaterial3D = StandardMaterial3D.new()
	stem_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stem_mat.albedo_color = Color(0.96, 0.62, 0.04, 0.95)
	stem.material_override = stem_mat
	stem.position = Vector3(0.0, -0.68, 0.15)
	_onboarding_root.add_child(stem)

	_onboarding_label = Label3D.new()
	_onboarding_label.text = "[HOLD SPACE TO SWING]"
	_onboarding_label.pixel_size = 0.011
	_onboarding_label.font_size = 32
	_onboarding_label.outline_size = 8
	_onboarding_label.modulate = Color(0.98, 0.84, 0.24, 1.0)
	_onboarding_label.outline_modulate = Color(0.03, 0.05, 0.10, 1.0)
	_onboarding_label.position = Vector3(0.0, -1.35, 0.25)
	_onboarding_root.add_child(_onboarding_label)
	add_child(_onboarding_root)


func set_onboarding_visible(is_visible: bool, anchor_pos: Vector2 = Vector2.ZERO) -> void:
	if _onboarding_root == null:
		return
	_onboarding_root.visible = is_visible
	if is_visible:
		_onboarding_root.position = _to_world(anchor_pos)


func project_world_to_screen(world_pos: Vector3) -> Vector2:
	if _camera == null or not _camera.is_inside_tree():
		return Vector2(460.0, 340.0)
	return _camera.unproject_position(world_pos)


func reset_trail() -> void:
	_trail_count = 0
	_trail_head = 0
	if _trail_mesh != null:
		_trail_mesh.clear_surfaces()


func trigger_launch_squash() -> void:
	_scale_state = LAUNCH_SCALE
	_scale_vel = Vector2.ZERO


func trigger_land_squash() -> void:
	_scale_state = LAND_SCALE
	_scale_vel = Vector2.ZERO


func is_hitstop_active() -> bool:
	return _hitstop_timer_s > 0.0


func trigger_latch_fx(grade: String, anchor_world: Vector3) -> void:
	_pluck_timer_s = PLUCK_DURATION_S
	if grade == "PERFECT":
		_hitstop_timer_s = HITSTOP_PERFECT_S
		_shockwave_timer_s = 0.26
		_shockwave_origin = anchor_world


func step_visual_state(
	dt: float,
	sim: ADGrappleSim,
	anchors: Array[Dictionary],
	barriers: Array[Dictionary] = [],
) -> Dictionary:
	var t0_usec: int = Time.get_ticks_usec()
	var safe_dt: float = maxf(0.0, dt)
	if _hitstop_timer_s > 0.0:
		_hitstop_timer_s = maxf(0.0, _hitstop_timer_s - safe_dt)
	if _pluck_timer_s > 0.0:
		_pluck_timer_s = maxf(0.0, _pluck_timer_s - safe_dt)
	if _shockwave_timer_s > 0.0:
		_shockwave_timer_s = maxf(0.0, _shockwave_timer_s - safe_dt)

	# Critically damped spring toward (1, 1)
	var disp: Vector2 = _scale_state - Vector2.ONE
	var accel: Vector2 = -SPRING_STIFFNESS * disp - SPRING_DAMPING * _scale_vel
	_scale_vel += accel * safe_dt
	_scale_state += _scale_vel * safe_dt

	var runner_w: Vector3 = _to_world(sim.pos)
	if _runner_mesh != null:
		_runner_mesh.position = runner_w
		_runner_mesh.scale = Vector3(_scale_state.x, _scale_state.y, 1.0)
		var target_tilt: float = clampf(atan2(-sim.vel.y, maxf(absf(sim.vel.x), 180.0)), -0.58, 0.58)
		_runner_mesh.rotation.z = lerpf(_runner_mesh.rotation.z, target_tilt, 0.24)
	if _runner_mat != null:
		if sim.invulnerable:
			_runner_mat.emission = Color(0.98, 0.82, 0.20)
			_runner_mat.emission_energy_multiplier = 2.8
		else:
			_runner_mat.emission = _multiplier_color(sim.beat_clock.multiplier)
			_runner_mat.emission_energy_multiplier = 2.0

	if _abyss_floor != null:
		_abyss_floor.position.x = runner_w.x + 2.8
	if _abyss_rail != null:
		_abyss_rail.position.x = runner_w.x + 2.8
	if _abyss_mat != null:
		var abyss_pulse: float = pow(1.0 - sim.beat_clock.beat_phase, 2.2)
		if reduced_flash:
			_abyss_mat.emission_energy_multiplier = 0.28
		else:
			_abyss_mat.emission_energy_multiplier = 0.32 + abyss_pulse * 0.28

	var warp_f: float = _computed_warp_factor(sim.vel.length())
	if _camera != null:
		var vel_ratio: float = clampf(sim.vel.x / 1000.0, -0.25, 1.0)
		var target_lead: float = vel_ratio * MAX_LEAD_AHEAD_PX * WORLD_SCALE
		if reduced_motion:
			target_lead = 0.0
		_camera_lead_x = lerpf(_camera_lead_x, target_lead, 0.16)
		var cam_y: float = lerpf(_camera.position.y, runner_w.y + 0.8, 0.14)
		_camera.position = Vector3(runner_w.x + CAMERA_BASE_OFFSET_X + _camera_lead_x, cam_y, 13.5)
		var target_fov: float = CAMERA_BASE_FOV + warp_f * CAMERA_MAX_FOV_BOOST
		_camera.fov = lerpf(_camera.fov, target_fov, 0.18)

	for i in range(_parallax_roots.size()):
		var span_step: float = ADSkylineAndGliderFactory.TOWER_SPACING
		var shift: float = fposmod(runner_w.x * PARALLAX_SPEEDS[i], span_step)
		_parallax_roots[i].position.x = runner_w.x - shift

	if _beat_mat != null:
		_beat_mat.set_shader_parameter("beat_phase", sim.beat_clock.beat_phase)

	if _speed_warp_mat != null:
		var spd: float = sim.vel.length()
		_speed_warp_mat.set_shader_parameter("speed", spd)
		_speed_warp_mat.set_shader_parameter("reduced_motion", reduced_motion)
		_speed_warp_mat.set_shader_parameter("reduced_flash", reduced_flash)
		_speed_warp_mat.set_shader_parameter("time_s", sim.beat_clock.elapsed_s)

	_update_anchor_pool(anchors)
	_update_next_anchor_beat_ring(sim, anchors)
	_update_barrier_pool(barriers, sim.pos.x)
	_update_trail_ribbon(sim, runner_w)
	_update_tether_ribbon(sim, runner_w)
	_update_shockwave()

	var elapsed_ms: float = float(Time.get_ticks_usec() - t0_usec) / 1000.0
	_frame_times_ms.append(elapsed_ms)
	if _frame_times_ms.size() > 300:
		_frame_times_ms.pop_front()

	return {
		"ok": true,
		"hitstop_active": _hitstop_timer_s > 0.0,
		"scale": _scale_state,
		"pluck_amplitude": _current_pluck_amp(),
		"warp_factor": warp_f,
		"camera_lead_px": _camera_lead_x / WORLD_SCALE,
		"camera_fov": _camera.fov if _camera != null else CAMERA_BASE_FOV,
		"parallax_layers": _parallax_roots.size(),
		"frame_ms": elapsed_ms,
	}


func get_perf_summary() -> Dictionary:
	if _frame_times_ms.is_empty():
		return {"ok": true, "p50_ms": 0.0, "p95_ms": 0.0, "p99_ms": 0.0, "samples": 0}
	var sorted: Array[float] = _frame_times_ms.duplicate()
	sorted.sort()
	var n: int = sorted.size()
	return {
		"ok": true,
		"p50_ms": sorted[int(float(n - 1) * 0.50)],
		"p95_ms": sorted[int(float(n - 1) * 0.95)],
		"p99_ms": sorted[int(float(n - 1) * 0.99)],
		"samples": n,
	}


func _current_pluck_amp() -> float:
	if _pluck_timer_s <= 0.0:
		return 0.0
	var progress: float = 1.0 - (_pluck_timer_s / PLUCK_DURATION_S)
	var env: float = maxf(0.0, 1.0 - progress)
	return sin(progress * PLUCK_DURATION_S * PLUCK_FREQ_HZ * TAU) * env * 0.18


func _computed_warp_factor(speed: float) -> float:
	if reduced_motion or reduced_flash:
		return 0.0
	return clampf((speed - 600.0) / 800.0, 0.0, 1.0)


func _update_anchor_pool(anchors: Array[Dictionary]) -> void:
	for i in range(_anchor_pool.size()):
		if i < anchors.size():
			var a_pos: Vector2 = anchors[i]["pos"]
			_anchor_pool[i].position = _to_world(a_pos)
			_anchor_pool[i].visible = true
		else:
			_anchor_pool[i].visible = false


func _update_next_anchor_beat_ring(sim: ADGrappleSim, anchors: Array[Dictionary]) -> void:
	if _next_anchor_ring == null or _next_anchor_core == null:
		return
	var target_idx: int = -1
	var best_dx: float = 99999.0
	for i in range(anchors.size()):
		var a_pos: Vector2 = anchors[i]["pos"]
		var dx: float = a_pos.x - sim.pos.x
		if dx >= -60.0 and dx < best_dx and sim.pos.distance_to(a_pos) <= ADLevelGen.MAX_SWING_ARC:
			best_dx = dx
			target_idx = i
	if target_idx < 0:
		for i in range(anchors.size()):
			var a_pos: Vector2 = anchors[i]["pos"]
			var dx: float = a_pos.x - sim.pos.x
			if dx >= -20.0 and dx < best_dx:
				best_dx = dx
				target_idx = i
	if target_idx < 0:
		_next_anchor_ring.visible = false
		_next_anchor_core.visible = false
		return

	var anc_w: Vector3 = _to_world(anchors[target_idx]["pos"])
	var remaining: float = 1.0 - sim.beat_clock.beat_phase
	var ring_scale: float = 1.0 + remaining * 1.45
	var in_perfect: bool = sim.beat_clock.is_perfect_window()
	_next_anchor_ring.visible = true
	_next_anchor_ring.position = anc_w + Vector3(0.0, 0.0, 0.12)
	_next_anchor_ring.scale = Vector3(ring_scale, 1.0, ring_scale)
	_next_anchor_core.visible = true
	_next_anchor_core.position = anc_w + Vector3(0.0, 0.0, 0.08)

	if in_perfect and not reduced_flash:
		var gold: Color = Color(0.96, 0.62, 0.04, 1.0)
		_next_ring_mat.albedo_color = gold
		_next_core_mat.albedo_color = Color(1.0, 0.78, 0.18, 1.0)
		_next_anchor_core.scale = Vector3(1.30, 1.30, 1.30)
	else:
		_next_ring_mat.albedo_color = Color(0.13, 0.83, 0.93, 0.50 + (1.0 - remaining) * 0.45)
		_next_core_mat.albedo_color = Color(0.13, 0.83, 0.93, 0.72)
		_next_anchor_core.scale = Vector3.ONE


func _update_barrier_pool(barriers: Array[Dictionary], runner_x: float) -> void:
	var pool_idx: int = 0
	for i in range(barriers.size()):
		if pool_idx >= _barrier_pool.size():
			break
		var b: Dictionary = barriers[i]
		var bx: float = float(b["x"])
		if bx < runner_x - 420.0 or bx > runner_x + 1700.0:
			continue
		var y_top: float = float(b["y_top"])
		var y_bot: float = float(b["y_bottom"])
		var h_world: float = (y_bot - y_top) * WORLD_SCALE
		var mid_y: float = (y_top + y_bot) * 0.5
		var gate: MeshInstance3D = _barrier_pool[pool_idx]
		gate.position = _to_world(Vector2(bx, mid_y))
		gate.scale = Vector3(1.0, h_world, 1.0)
		var is_sliced: bool = bool(b.get("sliced", false))
		gate.material_override = _barrier_sliced_mat if is_sliced else _barrier_active_mat
		gate.visible = true
		pool_idx += 1
	for j in range(pool_idx, _barrier_pool.size()):
		_barrier_pool[j].visible = false


func _multiplier_color(mult: float) -> Color:
	if mult >= 3.25:
		return Color(0.98, 0.78, 0.12)
	if mult >= 2.0:
		return Color(0.92, 0.28, 0.60)
	return Color(0.13, 0.83, 0.93)


func _update_trail_ribbon(sim: ADGrappleSim, runner_w: Vector3) -> void:
	if _trail_mesh == null or _trail_points.size() < TRAIL_POINTS:
		return
	var tail_pos: Vector3 = runner_w + Vector3(-0.48, 0.0, -0.02)
	_trail_points[_trail_head] = tail_pos
	_trail_head = (_trail_head + 1) % TRAIL_POINTS
	if _trail_count < TRAIL_POINTS:
		_trail_count += 1
	_trail_mesh.clear_surfaces()
	if _trail_count < 2:
		return
	var c: Color = _multiplier_color(sim.beat_clock.multiplier)
	if sim.invulnerable:
		c = Color(0.98, 0.86, 0.24)
	_trail_mat.albedo_color = Color(c.r, c.g, c.b, 0.74)
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for s in range(_trail_count):
		var ring_idx: int = (_trail_head - 1 - s + TRAIL_POINTS) % TRAIL_POINTS
		var p: Vector3 = _trail_points[ring_idx]
		var taper: float = 1.0 - (float(s) / float(TRAIL_POINTS))
		var half_h: float = 0.18 * taper
		_trail_mesh.surface_add_vertex(p + Vector3(0.0, half_h, 0.0))
		_trail_mesh.surface_add_vertex(p + Vector3(0.0, -half_h, 0.0))
	_trail_mesh.surface_end()


func _update_tether_ribbon(sim: ADGrappleSim, runner_w: Vector3) -> void:
	if _tether_mesh == null:
		return
	_tether_mesh.clear_surfaces()
	if not sim.latched:
		return
	var anc_w: Vector3 = _to_world(sim.anchor_pos)
	var pluck: float = _current_pluck_amp()
	var dir: Vector3 = (anc_w - runner_w)
	var perp: Vector3 = Vector3(-dir.y, dir.x, 0.0).normalized()
	if perp.length_squared() < 0.01:
		perp = Vector3.UP
	var half_w: float = 0.065 + absf(pluck) * 0.14
	if _tether_mat != null:
		if _pluck_timer_s > 0.0 and not reduced_flash:
			_tether_mat.albedo_color = Color(0.98, 0.86, 0.28, 0.96)
		else:
			_tether_mat.albedo_color = Color(0.18, 0.92, 1.0, 0.94)
	_tether_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var segs: int = 18
	for s in range(segs + 1):
		var u: float = float(s) / float(segs)
		var p: Vector3 = runner_w.lerp(anc_w, u)
		var sag: float = -sin(u * PI) * 0.26
		var vib: float = sin(u * PI) * pluck
		var center: Vector3 = p + Vector3(0.0, sag + vib, 0.0)
		_tether_mesh.surface_add_vertex(center + perp * half_w)
		_tether_mesh.surface_add_vertex(center - perp * half_w)
	_tether_mesh.surface_end()


func _update_shockwave() -> void:
	if _shockwave_ring == null:
		return
	if _shockwave_timer_s <= 0.0 or reduced_flash:
		_shockwave_ring.visible = false
		return
	var p: float = 1.0 - (_shockwave_timer_s / 0.26)
	_shockwave_ring.visible = true
	_shockwave_ring.position = _shockwave_origin
	var s: float = 0.8 + p * 3.4
	_shockwave_ring.scale = Vector3(s, 1.0, s)


func _to_world(sim_pos: Vector2) -> Vector3:
	return Vector3(sim_pos.x * WORLD_SCALE, (320.0 - sim_pos.y) * WORLD_SCALE, 0.0)

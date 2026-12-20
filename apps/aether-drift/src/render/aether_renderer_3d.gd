class_name ADRenderer3D
extends Node3D
## 4-layer 2.5D parallax renderer with audio-reactive shaders, critically damped
## squash & stretch, catenary tether ribbon pluck, and PERFECT hit-stop shockwaves.

const PARALLAX_LAYERS: int = 4
const PARALLAX_SPEEDS: Array[float] = [0.12, 0.28, 0.52, 0.85]
const LAUNCH_SCALE: Vector2 = Vector2(0.82, 1.24)
const LAND_SCALE: Vector2 = Vector2(1.22, 0.78)
const SPRING_STIFFNESS: float = 220.0
const SPRING_DAMPING: float = 18.0
const PLUCK_FREQ_HZ: float = 40.0
const PLUCK_DURATION_S: float = 0.160
const HITSTOP_PERFECT_S: float = 0.033
const WORLD_SCALE: float = 0.02

var reduced_motion: bool = false
var reduced_flash: bool = false

var _parallax_roots: Array[Node3D] = []
var _runner_mesh: MeshInstance3D
var _anchor_pool: Array[MeshInstance3D] = []
var _tether_instance: MeshInstance3D
var _tether_mesh: ImmediateMesh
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
	env.background_color = Color(0.03, 0.04, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.18, 0.24, 0.42)
	env.ambient_light_energy = 0.75
	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_bloom = 0.25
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
	_speed_warp_rect = ColorRect.new()
	_speed_warp_rect.material = _speed_warp_mat
	_speed_warp_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_speed_warp_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(_speed_warp_rect)
	add_child(overlay)


func _setup_parallax_layers() -> void:
	var layer_colors: Array[Color] = [
		Color(0.06, 0.08, 0.16),
		Color(0.08, 0.12, 0.24),
		Color(0.10, 0.16, 0.30),
		Color(0.12, 0.22, 0.38),
	]
	for idx in range(PARALLAX_LAYERS):
		var root: Node3D = Node3D.new()
		root.name = "ParallaxLayer_%d" % idx
		root.position.z = -14.0 + float(idx) * 3.2
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = layer_colors[idx]
		mat.emission_enabled = idx >= 2
		mat.emission = Color(0.06, 0.42, 0.62)
		mat.emission_energy_multiplier = 0.22 * float(idx - 1)
		for seg in range(-4, 10):
			var pillar: MeshInstance3D = MeshInstance3D.new()
			var box: BoxMesh = BoxMesh.new()
			var h: float = 4.0 + float((seg * 3 + idx * 5) & 7) * 1.1
			box.size = Vector3(1.1 + float(idx) * 0.25, h, 0.8)
			pillar.mesh = box
			pillar.material_override = mat
			pillar.position = Vector3(float(seg) * 3.6, -4.5 + h * 0.5, 0.0)
			root.add_child(pillar)
		_parallax_roots.append(root)
		add_child(root)


func _setup_runner_and_fx() -> void:
	_runner_mesh = MeshInstance3D.new()
	var runner_box: CapsuleMesh = CapsuleMesh.new()
	runner_box.radius = 0.28
	runner_box.height = 0.92
	_runner_mesh.mesh = runner_box
	var runner_mat: StandardMaterial3D = StandardMaterial3D.new()
	runner_mat.albedo_color = Color(0.95, 0.97, 1.0)
	runner_mat.emission_enabled = true
	runner_mat.emission = Color(0.22, 0.85, 0.98)
	runner_mat.emission_energy_multiplier = 1.6
	_runner_mesh.material_override = runner_mat
	add_child(_runner_mesh)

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

	_tether_mesh = ImmediateMesh.new()
	_tether_instance = MeshInstance3D.new()
	_tether_instance.mesh = _tether_mesh
	var tether_mat: StandardMaterial3D = StandardMaterial3D.new()
	tether_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tether_mat.albedo_color = Color(0.22, 0.92, 1.0)
	_tether_instance.material_override = tether_mat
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


func trigger_launch_squash() -> void:
	_scale_state = LAUNCH_SCALE
	_scale_vel = Vector2.ZERO


func trigger_land_squash() -> void:
	_scale_state = LAND_SCALE
	_scale_vel = Vector2.ZERO


func trigger_latch_fx(grade: String, anchor_world: Vector3) -> void:
	_pluck_timer_s = PLUCK_DURATION_S
	if grade == "PERFECT":
		_hitstop_timer_s = HITSTOP_PERFECT_S
		_shockwave_timer_s = 0.26
		_shockwave_origin = anchor_world


func step_visual_state(dt: float, sim: ADGrappleSim, anchors: Array[Dictionary]) -> Dictionary:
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

	if _camera != null:
		var cam_y: float = lerpf(_camera.position.y, runner_w.y + 0.8, 0.14)
		_camera.position = Vector3(runner_w.x + 2.8, cam_y, 13.5)

	for i in range(_parallax_roots.size()):
		var span: float = 3.6 * 14.0
		var shift: float = fposmod(runner_w.x * PARALLAX_SPEEDS[i], 3.6)
		_parallax_roots[i].position.x = runner_w.x - shift - span * 0.15

	if _beat_mat != null:
		_beat_mat.set_shader_parameter("beat_phase", sim.beat_clock.beat_phase)

	if _speed_warp_mat != null:
		var spd: float = sim.vel.length()
		_speed_warp_mat.set_shader_parameter("speed", spd)
		_speed_warp_mat.set_shader_parameter("reduced_motion", reduced_motion)
		_speed_warp_mat.set_shader_parameter("reduced_flash", reduced_flash)
		_speed_warp_mat.set_shader_parameter("time_s", sim.beat_clock.elapsed_s)

	_update_anchor_pool(anchors)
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
		"warp_factor": _computed_warp_factor(sim.vel.length()),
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


func _update_tether_ribbon(sim: ADGrappleSim, runner_w: Vector3) -> void:
	if _tether_mesh == null:
		return
	_tether_mesh.clear_surfaces()
	if not sim.latched:
		return
	var anc_w: Vector3 = _to_world(sim.anchor_pos)
	var pluck: float = _current_pluck_amp()
	_tether_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var segs: int = 16
	for s in range(segs + 1):
		var u: float = float(s) / float(segs)
		var p: Vector3 = runner_w.lerp(anc_w, u)
		var sag: float = -sin(u * PI) * 0.28
		var vib: float = sin(u * PI) * pluck
		_tether_mesh.surface_add_vertex(p + Vector3(0.0, sag + vib, 0.0))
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
	_shockwave_ring.scale = Vector3(s, s, 1.0)


func _to_world(sim_pos: Vector2) -> Vector3:
	return Vector3(sim_pos.x * WORLD_SCALE, (320.0 - sim_pos.y) * WORLD_SCALE, 0.0)

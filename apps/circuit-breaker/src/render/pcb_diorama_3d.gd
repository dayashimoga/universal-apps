class_name CBPcbDiorama3D
extends Node3D
## Orthographic 3D PCB miniature diorama with animated BFS conduit shaders,
## tile hover lift, crit micro-zoom hit-stop, and dashed Bezier intent arcs.

const TILE_PITCH: float = 1.15
const BASE_CAM_SIZE: float = 11.5
const ISO_ROT_DEG: Vector3 = Vector3(-35.264, 45.0, 0.0)
const HOVER_LIFT_M: float = 0.08
const HOVER_LIFT_TIME_S: float = 0.090
const HITSTOP_CRIT_S: float = 0.050
const CRIT_ZOOM_FACTOR: float = 0.92
const IMPACT_DIP_M: float = -0.06

var tilt_shift_enabled: bool = true
var camera: Camera3D

var _tile_meshes: Array[MeshInstance3D] = []
var _tile_mats: Array[ShaderMaterial] = []
var _tile_y_offset: Array[float] = []
var _tile_y_vel: Array[float] = []
var _unit_meshes: Dictionary = {}
var _intent_mesh: ImmediateMesh
var _intent_node: MeshInstance3D
var _spark_particles: GPUParticles3D
var _tilt_mat: ShaderMaterial
var _hovered_cell: Vector2i = Vector2i(-1, -1)
var _hitstop_timer_s: float = 0.0
var _zoom_punch: float = 1.0
var _time_s: float = 0.0
var _frame_times_ms: Array[float] = []


func _ready() -> void:
	_setup_env_and_camera()
	_setup_board_tiles()
	_setup_overlays_and_fx()


func _setup_env_and_camera() -> void:
	var we: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.05, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.28, 0.36, 0.42)
	env.ambient_light_energy = 0.85
	env.glow_enabled = true
	env.glow_intensity = 0.55
	we.environment = env
	add_child(we)

	var key_light: DirectionalLight3D = DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-52.0, 22.0, 0.0)
	key_light.light_color = Color(1.0, 0.95, 0.86)
	key_light.light_energy = 1.5
	add_child(key_light)

	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = BASE_CAM_SIZE
	camera.rotation_degrees = ISO_ROT_DEG
	camera.position = Vector3(12.0, 12.0, 12.0)
	add_child(camera)


func _setup_board_tiles() -> void:
	var pcb_shader: Shader = load("res://src/render/shaders/pcb_conduit.gdshader")
	for y in range(CBBoardSim.SIZE):
		for x in range(CBBoardSim.SIZE):
			var mi: MeshInstance3D = MeshInstance3D.new()
			var box: BoxMesh = BoxMesh.new()
			box.size = Vector3(1.04, 0.28, 1.04)
			mi.mesh = box
			mi.position = _cell_to_world(Vector2i(x, y))
			var sm: ShaderMaterial = ShaderMaterial.new()
			sm.shader = pcb_shader
			sm.set_shader_parameter("powered", false)
			mi.material_override = sm
			_tile_meshes.append(mi)
			_tile_mats.append(sm)
			_tile_y_offset.append(0.0)
			_tile_y_vel.append(0.0)
			add_child(mi)


func _setup_overlays_and_fx() -> void:
	_intent_mesh = ImmediateMesh.new()
	_intent_node = MeshInstance3D.new()
	_intent_node.mesh = _intent_mesh
	var imat: StandardMaterial3D = StandardMaterial3D.new()
	imat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	imat.albedo_color = Color(0.96, 0.25, 0.37)
	_intent_node.material_override = imat
	add_child(_intent_node)

	_spark_particles = GPUParticles3D.new()
	_spark_particles.emitting = false
	_spark_particles.one_shot = true
	_spark_particles.amount = 24
	_spark_particles.lifetime = 0.35
	var pmat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pmat.initial_velocity_min = 2.0
	pmat.initial_velocity_max = 5.0
	pmat.spread = 65.0
	_spark_particles.process_material = pmat
	add_child(_spark_particles)

	var dof_shader: Shader = load("res://src/render/shaders/tilt_shift_dof.gdshader")
	_tilt_mat = ShaderMaterial.new()
	_tilt_mat.shader = dof_shader
	_tilt_mat.set_shader_parameter("enabled", tilt_shift_enabled)
	var layer: CanvasLayer = CanvasLayer.new()
	var rect: ColorRect = ColorRect.new()
	rect.material = _tilt_mat
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	add_child(layer)


func set_hovered_cell(cell: Vector2i) -> void:
	_hovered_cell = cell
	if CBBoardSim.in_bounds(cell) and cell.y * CBBoardSim.SIZE + cell.x < _tile_meshes.size():
		var mesh: MeshInstance3D = _tile_meshes[cell.y * CBBoardSim.SIZE + cell.x]
		var target_y: float = HOVER_LIFT_M
		if is_inside_tree():
			var tw: Tween = create_tween()
			tw.set_trans(Tween.TRANS_BACK)
			tw.set_ease(Tween.EASE_OUT)
			tw.tween_property(mesh, "position:y", target_y, HOVER_LIFT_TIME_S)
		else:
			mesh.position.y = target_y


func trigger_impact(cell: Vector2i, is_crit: bool = false) -> void:
	_hitstop_timer_s = HITSTOP_CRIT_S
	if is_crit:
		_zoom_punch = CRIT_ZOOM_FACTOR
	if CBBoardSim.in_bounds(cell):
		var ti: int = cell.y * CBBoardSim.SIZE + cell.x
		if ti < _tile_y_offset.size():
			_tile_y_offset[ti] = IMPACT_DIP_M
			_tile_y_vel[ti] = 0.0
	if _spark_particles != null:
		_spark_particles.position = _cell_to_world(cell) + Vector3(0.0, 0.35, 0.0)
		_spark_particles.restart()


func sync_state(
	dt: float,
	board: CBBoardSim,
	intents: Array[Dictionary],
) -> Dictionary:
	var t0: int = Time.get_ticks_usec()
	var safe_dt: float = maxf(0.0, dt)
	_time_s += safe_dt
	if _hitstop_timer_s > 0.0:
		_hitstop_timer_s = maxf(0.0, _hitstop_timer_s - safe_dt)
	_zoom_punch = lerpf(_zoom_punch, 1.0, clampf(safe_dt * 12.0, 0.0, 1.0))
	if camera != null:
		camera.size = BASE_CAM_SIZE * _zoom_punch
	if _tilt_mat != null:
		_tilt_mat.set_shader_parameter("enabled", tilt_shift_enabled)

	var pm: Dictionary = CBPowerGraph.compute_power_map(board)
	var powered: Dictionary = pm["powered"]

	for y in range(CBBoardSim.SIZE):
		for x in range(CBBoardSim.SIZE):
			var c: Vector2i = Vector2i(x, y)
			var ti: int = y * CBBoardSim.SIZE + x
			if ti >= _tile_meshes.size():
				continue
			var tile_type: int = board.get_tile(c)
			_tile_meshes[ti].visible = tile_type != CBBoardSim.Tile.VOID
			var is_pow: bool = powered.has(c)
			_tile_mats[ti].set_shader_parameter("powered", is_pow)
			_tile_mats[ti].set_shader_parameter("time_s", _time_s)
			if tile_type == CBBoardSim.Tile.OVERCLOCK_NODE:
				_tile_mats[ti].set_shader_parameter("pulse_color", Color(0.98, 0.80, 0.08))
			else:
				_tile_mats[ti].set_shader_parameter("pulse_color", Color(0.13, 0.92, 0.85))
			# Spring recovery for impact tile depression
			var acc: float = -220.0 * _tile_y_offset[ti] - 18.0 * _tile_y_vel[ti]
			_tile_y_vel[ti] += acc * safe_dt
			_tile_y_offset[ti] += _tile_y_vel[ti] * safe_dt
			var base_hover: float = HOVER_LIFT_M if c == _hovered_cell else 0.0
			_tile_meshes[ti].position.y = base_hover + _tile_y_offset[ti]

	_sync_units(board)
	_rebuild_intent_arcs(intents)

	var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	_frame_times_ms.append(elapsed_ms)
	if _frame_times_ms.size() > 300:
		_frame_times_ms.pop_front()
	return {
		"ok": true,
		"hitstop_active": _hitstop_timer_s > 0.0,
		"camera_size": camera.size if camera != null else BASE_CAM_SIZE,
		"intent_arc_count": intents.size(),
		"frame_ms": elapsed_ms,
	}


func get_perf_summary() -> Dictionary:
	if _frame_times_ms.is_empty():
		return {"ok": true, "p99_ms": 0.0, "samples": 0}
	var sorted: Array[float] = _frame_times_ms.duplicate()
	sorted.sort()
	var idx: int = int(float(sorted.size() - 1) * 0.99)
	return {"ok": true, "p99_ms": sorted[idx], "samples": sorted.size()}


func _sync_units(board: CBBoardSim) -> void:
	for u in board.units:
		var uid: String = str(u["id"])
		if not _unit_meshes.has(uid):
			var mesh: MeshInstance3D = MeshInstance3D.new()
			var cyl: CylinderMesh = CylinderMesh.new()
			cyl.top_radius = 0.28
			cyl.bottom_radius = 0.36
			cyl.height = 0.85
			mesh.mesh = cyl
			var umat: StandardMaterial3D = StandardMaterial3D.new()
			var is_player: bool = str(u["team"]) == "player"
			umat.albedo_color = Color(0.13, 0.83, 0.93) if is_player else Color(0.96, 0.25, 0.37)
			umat.emission_enabled = true
			umat.emission = umat.albedo_color
			umat.emission_energy_multiplier = 0.9
			mesh.material_override = umat
			_unit_meshes[uid] = mesh
			add_child(mesh)
		var um: MeshInstance3D = _unit_meshes[uid]
		um.visible = bool(u["alive"])
		um.position = _cell_to_world(u["pos"]) + Vector3(0.0, 0.56, 0.0)


func _rebuild_intent_arcs(intents: Array[Dictionary]) -> void:
	if _intent_mesh == null:
		return
	_intent_mesh.clear_surfaces()
	if intents.is_empty():
		return
	_intent_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for intent in intents:
		var p0: Vector3 = _cell_to_world(intent["origin"]) + Vector3(0.0, 0.72, 0.0)
		var p2: Vector3 = _cell_to_world(intent["target"]) + Vector3(0.0, 0.35, 0.0)
		var mid: Vector3 = (p0 + p2) * 0.5 + Vector3(0.0, 1.85, 0.0)
		var segs: int = 12
		for s in range(segs):
			if s % 2 == 1:
				continue
			var t0: float = float(s) / float(segs)
			var t1: float = float(s + 1) / float(segs)
			var a: Vector3 = _quad_bezier(p0, mid, p2, t0)
			var b: Vector3 = _quad_bezier(p0, mid, p2, t1)
			_intent_mesh.surface_add_vertex(a)
			_intent_mesh.surface_add_vertex(b)
	_intent_mesh.surface_end()


func _quad_bezier(a: Vector3, b: Vector3, c: Vector3, t: float) -> Vector3:
	var inv: float = 1.0 - t
	return a * (inv * inv) + b * (2.0 * inv * t) + c * (t * t)


func _cell_to_world(cell: Vector2i) -> Vector3:
	var half: float = float(CBBoardSim.SIZE - 1) * 0.5
	return Vector3((float(cell.x) - half) * TILE_PITCH, 0.0, (float(cell.y) - half) * TILE_PITCH)

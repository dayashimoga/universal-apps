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
const CRIT_ZOOM_FACTOR: float = 0.94
const IMPACT_DIP_M: float = -0.06

const POST_PROCESS_LAYER: int = 0
const VOID_DEPTH_M: float = -0.32

var tilt_shift_enabled: bool = true
var reduced_motion: bool = false
var reduced_flash: bool = false
var camera: Camera3D
var dof_layer: CanvasLayer

var _tile_meshes: Array[MeshInstance3D] = []
var _tile_mats: Array[ShaderMaterial] = []
var _highlight_meshes: Array[MeshInstance3D] = []
var _highlight_mats: Array[StandardMaterial3D] = []
var _reactor_cores: Array[MeshInstance3D] = []
var _tile_y_offset: Array[float] = []
var _tile_y_vel: Array[float] = []
var _unit_rigs: Dictionary = {}
var _intent_mesh: ImmediateMesh
var _intent_node: MeshInstance3D
var _preview_mesh: ImmediateMesh
var _preview_node: MeshInstance3D
var _preview_label: Label3D
var _spark_particles: GPUParticles3D
var _conduit_sparks: GPUParticles3D
var _onboarding_label: Label3D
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

			var core: MeshInstance3D = MeshInstance3D.new()
			var cyl: CylinderMesh = CylinderMesh.new()
			cyl.top_radius = 0.24
			cyl.bottom_radius = 0.30
			cyl.height = 0.38
			core.mesh = cyl
			var cmat: StandardMaterial3D = StandardMaterial3D.new()
			cmat.albedo_color = Color(0.961, 0.620, 0.043)
			cmat.emission_enabled = true
			cmat.emission = Color(0.961, 0.620, 0.043)
			cmat.emission_energy_multiplier = 2.2
			core.material_override = cmat
			core.position = _cell_to_world(Vector2i(x, y)) + Vector3(0.0, 0.30, 0.0)
			core.visible = false
			_reactor_cores.append(core)
			add_child(core)

			var hl: MeshInstance3D = MeshInstance3D.new()
			var hq: QuadMesh = QuadMesh.new()
			hq.size = Vector2(0.96, 0.96)
			hl.mesh = hq
			hl.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
			hl.position = _cell_to_world(Vector2i(x, y)) + Vector3(0.0, 0.16, 0.0)
			var hmat: StandardMaterial3D = StandardMaterial3D.new()
			hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			hmat.albedo_color = Color(0.22, 0.74, 0.97, 0.34)
			hl.material_override = hmat
			hl.visible = false
			_highlight_meshes.append(hl)
			_highlight_mats.append(hmat)
			add_child(hl)


func _setup_overlays_and_fx() -> void:
	_intent_mesh = ImmediateMesh.new()
	_intent_node = MeshInstance3D.new()
	_intent_node.mesh = _intent_mesh
	var imat: StandardMaterial3D = StandardMaterial3D.new()
	imat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	imat.albedo_color = Color(0.96, 0.25, 0.37)
	_intent_node.material_override = imat
	add_child(_intent_node)

	_preview_mesh = ImmediateMesh.new()
	_preview_node = MeshInstance3D.new()
	_preview_node.mesh = _preview_mesh
	var p_line_mat: StandardMaterial3D = StandardMaterial3D.new()
	p_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p_line_mat.albedo_color = Color(0.980, 0.800, 0.082)
	_preview_node.material_override = p_line_mat
	add_child(_preview_node)

	_preview_label = Label3D.new()
	_preview_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_preview_label.font_size = 42
	_preview_label.outline_size = 10
	_preview_label.modulate = Color(0.980, 0.800, 0.082)
	_preview_label.visible = false
	add_child(_preview_label)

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

	_conduit_sparks = GPUParticles3D.new()
	_conduit_sparks.emitting = true
	_conduit_sparks.amount = 18
	_conduit_sparks.lifetime = 0.65
	_conduit_sparks.fixed_fps = 60
	var cpmat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	cpmat.direction = Vector3(0.0, 1.0, 0.0)
	cpmat.spread = 35.0
	cpmat.initial_velocity_min = 0.8
	cpmat.initial_velocity_max = 1.9
	cpmat.gravity = Vector3(0.0, -2.5, 0.0)
	cpmat.color = Color(0.961, 0.620, 0.043)
	_conduit_sparks.process_material = cpmat
	var cbox: BoxMesh = BoxMesh.new()
	cbox.size = Vector3(0.06, 0.06, 0.06)
	var cmat: StandardMaterial3D = StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.albedo_color = Color(0.961, 0.620, 0.043)
	cbox.material = cmat
	_conduit_sparks.draw_pass_1 = cbox
	add_child(_conduit_sparks)

	_onboarding_label = Label3D.new()
	_onboarding_label.text = (
		"Enemy targets this tile next turn —\n"
		+ "use Pulse Push [1] to knock it into the Void Pit!"
	)
	_onboarding_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_onboarding_label.font_size = 24
	_onboarding_label.outline_size = 8
	_onboarding_label.modulate = Color(0.980, 0.850, 0.250)
	_onboarding_label.visible = false
	add_child(_onboarding_label)

	var dof_shader: Shader = load("res://src/render/shaders/tilt_shift_dof.gdshader")
	_tilt_mat = ShaderMaterial.new()
	_tilt_mat.shader = dof_shader
	_tilt_mat.set_shader_parameter("enabled", tilt_shift_enabled)
	_tilt_mat.set_shader_parameter("reduced_motion", reduced_motion)
	dof_layer = CanvasLayer.new()
	# Post-process layer MUST remain <= 0 so CanvasLayer >= 10 HUD text stays razor-sharp.
	dof_layer.layer = POST_PROCESS_LAYER
	var rect: ColorRect = ColorRect.new()
	rect.material = _tilt_mat
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dof_layer.add_child(rect)
	add_child(dof_layer)


func highlight_cells(
	move_cells: Array[Vector2i],
	target_cells: Array[Vector2i],
) -> void:
	var move_col: Color = Color(0.220, 0.741, 0.973, 0.36) # #38BDF8
	var atk_col: Color = Color(0.957, 0.247, 0.369, 0.44) # #F43F5E
	for i in range(_highlight_meshes.size()):
		var cx: int = i % CBBoardSim.SIZE
		var cy: int = i / CBBoardSim.SIZE
		var cell: Vector2i = Vector2i(cx, cy)
		if target_cells.has(cell):
			_highlight_meshes[i].visible = true
			_highlight_mats[i].albedo_color = atk_col
		elif move_cells.has(cell):
			_highlight_meshes[i].visible = true
			_highlight_mats[i].albedo_color = move_col
		else:
			_highlight_meshes[i].visible = false


func screen_to_cell(screen_pos: Vector2) -> Vector2i:
	if camera == null:
		return Vector2i(-1, -1)
	var ray_origin: Vector3 = camera.project_ray_origin(screen_pos)
	var ray_dir: Vector3 = camera.project_ray_normal(screen_pos)
	if absf(ray_dir.y) < 0.0001:
		return Vector2i(-1, -1)
	var t: float = -ray_origin.y / ray_dir.y
	if t < 0.0:
		return Vector2i(-1, -1)
	var hit: Vector3 = ray_origin + ray_dir * t
	var half: float = float(CBBoardSim.SIZE - 1) * 0.5
	var gx: int = int(round(hit.x / TILE_PITCH + half))
	var gy: int = int(round(hit.z / TILE_PITCH + half))
	var cell: Vector2i = Vector2i(gx, gy)
	return cell if CBBoardSim.in_bounds(cell) else Vector2i(-1, -1)


func set_knockback_preview(
	valid: bool,
	origin: Vector2i = Vector2i(-1, -1),
	dest: Vector2i = Vector2i(-1, -1),
	badge: String = "",
) -> void:
	if _preview_mesh == null:
		return
	_preview_mesh.clear_surfaces()
	if not valid:
		if _preview_label != null:
			_preview_label.visible = false
		return
	var p0: Vector3 = _cell_to_world(origin) + Vector3(0.0, 0.48, 0.0)
	var p1: Vector3 = _cell_to_world(dest) + Vector3(0.0, 0.48, 0.0)
	if origin == dest:
		p1 += Vector3(0.0, 0.35, 0.0)
	_preview_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	_preview_mesh.surface_add_vertex(p0)
	_preview_mesh.surface_add_vertex(p1)
	_preview_mesh.surface_add_vertex(p1)
	_preview_mesh.surface_add_vertex(p1 + Vector3(-0.18, 0.22, 0.0))
	_preview_mesh.surface_add_vertex(p1)
	_preview_mesh.surface_add_vertex(p1 + Vector3(0.18, 0.22, 0.0))
	_preview_mesh.surface_end()
	if _preview_label != null:
		_preview_label.text = badge
		_preview_label.position = p1 + Vector3(0.0, 0.78, 0.0)
		_preview_label.modulate = (
			Color(0.957, 0.247, 0.369) if badge == "VOID KILL!" else Color(0.980, 0.800, 0.082)
		)
		_preview_label.visible = true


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
	if not reduced_motion:
		_hitstop_timer_s = HITSTOP_CRIT_S
		if is_crit:
			_zoom_punch = CRIT_ZOOM_FACTOR
	if CBBoardSim.in_bounds(cell):
		var ti: int = cell.y * CBBoardSim.SIZE + cell.x
		if ti < _tile_y_offset.size():
			_tile_y_offset[ti] = IMPACT_DIP_M
			_tile_y_vel[ti] = 0.0
	if _spark_particles != null and not reduced_flash:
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
		_tilt_mat.set_shader_parameter("reduced_motion", reduced_motion)

	var pm: Dictionary = CBPowerGraph.compute_power_map(board)
	var powered: Dictionary = pm["powered"]

	for y in range(CBBoardSim.SIZE):
		for x in range(CBBoardSim.SIZE):
			var c: Vector2i = Vector2i(x, y)
			var ti: int = y * CBBoardSim.SIZE + x
			if ti >= _tile_meshes.size():
				continue
			var tile_type: int = board.get_tile(c)
			var is_void: bool = tile_type == CBBoardSim.Tile.VOID
			var is_reactor: bool = tile_type == CBBoardSim.Tile.REACTOR_NODE or board.reactors.has(c)
			var is_conduit: bool = tile_type == CBBoardSim.Tile.CONDUIT
			var is_overclock: bool = tile_type == CBBoardSim.Tile.OVERCLOCK_NODE
			var is_pow: bool = powered.has(c)

			_tile_meshes[ti].visible = true
			var mat: ShaderMaterial = _tile_mats[ti]
			mat.set_shader_parameter("powered", is_pow and not is_void)
			mat.set_shader_parameter("is_void", is_void)
			mat.set_shader_parameter("is_reactor", is_reactor)
			mat.set_shader_parameter("is_conduit", is_conduit)
			mat.set_shader_parameter("is_overclock", is_overclock)
			mat.set_shader_parameter("time_s", _time_s)

			if ti < _reactor_cores.size():
				_reactor_cores[ti].visible = is_reactor
				if is_reactor:
					_reactor_cores[ti].position.y = 0.30 + sin(_time_s * 3.5) * 0.04

			# Spring recovery for impact tile depression
			var acc: float = -220.0 * _tile_y_offset[ti] - 18.0 * _tile_y_vel[ti]
			_tile_y_vel[ti] += acc * safe_dt
			_tile_y_offset[ti] += _tile_y_vel[ti] * safe_dt
			if is_void:
				_tile_meshes[ti].position.y = VOID_DEPTH_M
			else:
				var base_hover: float = HOVER_LIFT_M if c == _hovered_cell else 0.0
				_tile_meshes[ti].position.y = base_hover + _tile_y_offset[ti]

	_sync_units(board)
	_rebuild_intent_arcs(intents)
	_sync_conduit_sparks_and_onboarding(board, pm, intents)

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
		if not _unit_rigs.has(uid):
			var is_player: bool = str(u["team"]) == "player"
			var rig: Dictionary = CBUnitMeshFactory3D.build_unit_rig(is_player)
			_unit_rigs[uid] = rig
			add_child(rig["root"])
		var active_rig: Dictionary = _unit_rigs[uid]
		var root_node: Node3D = active_rig["root"]
		root_node.visible = bool(u["alive"])
		var base_pos: Vector3 = _cell_to_world(u["pos"])
		var bob_y: float = 0.0 if bool(active_rig["is_player"]) else sin(_time_s * 3.8) * 0.06
		root_node.position = Vector3(base_pos.x, bob_y, base_pos.z)
		var spinner: Node3D = active_rig["spinner"]
		if spinner != null:
			spinner.rotation.y = _time_s * (1.8 if bool(active_rig["is_player"]) else 4.2)


func get_unit_rig_kind(uid: String) -> String:
	if not _unit_rigs.has(uid):
		return ""
	return str((_unit_rigs[uid] as Dictionary).get("kind", ""))


func _sync_conduit_sparks_and_onboarding(
	board: CBBoardSim,
	pm: Dictionary,
	intents: Array[Dictionary],
) -> void:
	if _conduit_sparks != null:
		var powered_cells: Array = pm["powered_cells"]
		_conduit_sparks.visible = (not powered_cells.is_empty()) and (not reduced_flash)
		if _conduit_sparks.visible:
			var idx: int = int(floor(_time_s * 1.5)) % powered_cells.size()
			var pcell: Vector2i = powered_cells[idx]
			_conduit_sparks.position = _cell_to_world(pcell) + Vector3(0.0, 0.24, 0.0)
	if _onboarding_label != null:
		var show_hint: bool = (
			board.turn == 1 and board.sector_index == 1 and not intents.is_empty()
		)
		_onboarding_label.visible = show_hint
		if show_hint:
			var tgt: Vector2i = intents[0]["target"]
			_onboarding_label.position = _cell_to_world(tgt) + Vector3(0.0, 1.55, 0.0)


func is_onboarding_visible() -> bool:
	return _onboarding_label != null and _onboarding_label.visible


func _rebuild_intent_arcs(intents: Array[Dictionary]) -> void:
	if _intent_mesh == null:
		return
	_intent_mesh.clear_surfaces()
	if intents.is_empty():
		return
	var phase: float = fmod(_time_s * 0.75, 1.0)
	_intent_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for intent in intents:
		var p0: Vector3 = _cell_to_world(intent["origin"]) + Vector3(0.0, 0.72, 0.0)
		var p2: Vector3 = _cell_to_world(intent["target"]) + Vector3(0.0, 0.35, 0.0)
		var mid: Vector3 = (p0 + p2) * 0.5 + Vector3(0.0, 1.85, 0.0)
		var segs: int = 16
		for s in range(segs):
			if s % 2 == 1:
				continue
			var t0: float = clampf(float(s) / float(segs) + phase * 0.06, 0.0, 1.0)
			var t1: float = clampf(float(s + 1) / float(segs) + phase * 0.06, 0.0, 1.0)
			_intent_mesh.surface_add_vertex(_quad_bezier(p0, mid, p2, t0))
			_intent_mesh.surface_add_vertex(_quad_bezier(p0, mid, p2, t1))
	_intent_mesh.surface_end()


func _quad_bezier(a: Vector3, b: Vector3, c: Vector3, t: float) -> Vector3:
	var inv: float = 1.0 - t
	return a * (inv * inv) + b * (2.0 * inv * t) + c * (t * t)


func _cell_to_world(cell: Vector2i) -> Vector3:
	var half: float = float(CBBoardSim.SIZE - 1) * 0.5
	return Vector3((float(cell.x) - half) * TILE_PITCH, 0.0, (float(cell.y) - half) * TILE_PITCH)

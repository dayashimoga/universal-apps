class_name RRFxDirector3D
extends Node3D

const TRAIL_POINTS := 22
const HITSTOP_DURATION_S := 0.05
const HITSTOP_TIME_SCALE := 0.35
const HITSTOP_RAMP_S := 0.18

var _trail_history: Array[Dictionary] = []
var _trail_mesh_res: ImmediateMesh
var _trail_node: MeshInstance3D
var _trail_mat: StandardMaterial3D

var _spark_particles: GPUParticles3D
var _shatter_particles: GPUParticles3D
var _debris_particles: GPUParticles3D
var _pickup_particles: GPUParticles3D
var _speed_lines: GPUParticles3D
var _speed_lines_r: GPUParticles3D
var _hitstop_remaining_s: float = 0.0
var _hitstop_tween: Tween = null
var _trigger_counts: Dictionary = {
	"near_miss": 0,
	"shield": 0,
	"crash": 0,
	"pickup": 0,
	"hitstop": 0,
}


func _init() -> void:
	_setup_ribbon_trails()
	_setup_burst_particles()


func _exit_tree() -> void:
	if _trail_node != null:
		_trail_node.mesh = null
	if _trail_mesh_res != null:
		_trail_mesh_res.clear_surfaces()
		_trail_mesh_res = null


func get_trigger_count(event_name: String) -> int:
	return int(_trigger_counts.get(event_name, 0))


func get_trail_point_count() -> int:
	return _trail_history.size()


func reset_trails() -> void:
	_trail_history.clear()
	reset_hitstop()
	if _trail_mesh_res != null:
		_trail_mesh_res.clear_surfaces()


func is_hitstop_active() -> bool:
	return _hitstop_remaining_s > 0.0


func get_hitstop_remaining_s() -> float:
	return _hitstop_remaining_s


func trigger_hitstop() -> void:
	_trigger_counts["hitstop"] = int(_trigger_counts.get("hitstop", 0)) + 1
	_hitstop_remaining_s = HITSTOP_DURATION_S
	Engine.time_scale = HITSTOP_TIME_SCALE
	if _hitstop_tween != null and _hitstop_tween.is_valid():
		_hitstop_tween.kill()
	if is_inside_tree():
		_hitstop_tween = create_tween()
		_hitstop_tween.set_ignore_time_scale(true)
		_hitstop_tween.tween_interval(HITSTOP_DURATION_S)
		_hitstop_tween.tween_property(
			Engine, "time_scale", 1.0, HITSTOP_RAMP_S
		).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


func step_hitstop(delta_real_s: float) -> void:
	if _hitstop_remaining_s <= 0.0:
		return
	_hitstop_remaining_s = maxf(0.0, _hitstop_remaining_s - delta_real_s)
	if _hitstop_remaining_s <= 0.0 and not is_inside_tree():
		Engine.time_scale = 1.0


func reset_hitstop() -> void:
	_hitstop_remaining_s = 0.0
	if _hitstop_tween != null and _hitstop_tween.is_valid():
		_hitstop_tween.kill()
		_hitstop_tween = null
	Engine.time_scale = 1.0


func update_trails(
	hero_x: float,
	scroll_m: float,
	speed_kmh: float,
	trail_col: Color,
	visible_fx: bool,
) -> void:
	_trail_node.visible = visible_fx
	var speed_active := visible_fx and speed_kmh > 132.0
	_speed_lines.visible = visible_fx
	_speed_lines.emitting = speed_active
	_speed_lines_r.visible = visible_fx
	_speed_lines_r.emitting = speed_active

	if not visible_fx:
		return

	if _trail_history.is_empty() or absf(scroll_m - float(_trail_history[0]["scroll"])) > 0.35:
		_trail_history.push_front({"x": hero_x, "scroll": scroll_m})
		if _trail_history.size() > TRAIL_POINTS:
			_trail_history.pop_back()

	_rebuild_ribbon_mesh(scroll_m, speed_kmh, trail_col)


func trigger_event(
	event_name: String,
	hero_pos: Vector3,
	graphics_quality: String,
	reduced_flash: bool,
) -> void:
	if graphics_quality == "low":
		return
	_trigger_counts[event_name] = int(_trigger_counts.get(event_name, 0)) + 1

	match event_name:
		"near_miss":
			_spark_particles.position = hero_pos + Vector3(0.0, 0.55, 0.2)
			_spark_particles.restart()
			_spark_particles.emitting = true
		"shield":
			trigger_hitstop()
			if not reduced_flash:
				_shatter_particles.position = hero_pos + Vector3(0.0, 0.75, 0.0)
				_shatter_particles.restart()
				_shatter_particles.emitting = true
		"crash":
			trigger_hitstop()
			_debris_particles.position = hero_pos + Vector3(0.0, 0.65, 0.0)
			_debris_particles.restart()
			_debris_particles.emitting = true
		"pickup":
			_pickup_particles.position = hero_pos + Vector3(0.0, 0.75, -0.4)
			_pickup_particles.restart()
			_pickup_particles.emitting = true


func _setup_ribbon_trails() -> void:
	_trail_mesh_res = ImmediateMesh.new()
	_trail_mat = StandardMaterial3D.new()
	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.vertex_color_use_as_albedo = true
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_trail_node = MeshInstance3D.new()
	_trail_node.name = "NeonRibbonTrails"
	_trail_node.mesh = _trail_mesh_res
	_trail_node.material_override = _trail_mat
	add_child(_trail_node)


func _rebuild_ribbon_mesh(scroll_m: float, speed_kmh: float, base_col: Color) -> void:
	_trail_mesh_res.clear_surfaces()
	if _trail_history.size() < 2:
		return

	var boost_ratio := clampf((speed_kmh - 95.0) / 80.0, 0.0, 1.0)
	var active_col := base_col.lerp(Color("#22D3EE"), boost_ratio * 0.75)
	var half_w := lerpf(0.09, 0.22, boost_ratio)

	for offset_v in [-0.66, 0.66]:
		var offset_x: float = float(offset_v)
		_trail_mesh_res.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _trail_mat)
		for i in range(_trail_history.size()):
			var pt: Dictionary = _trail_history[i]
			var px: float = float(pt["x"]) + offset_x
			var dz := maxf(0.0, scroll_m - float(pt["scroll"]))
			var wz := 1.85 + dz
			var fade := 1.0 - (float(i) / float(TRAIL_POINTS))
			var col := Color(active_col.r, active_col.g, active_col.b, fade * 0.85)
			var w := half_w * fade
			_trail_mesh_res.surface_set_color(col)
			_trail_mesh_res.surface_add_vertex(Vector3(px - w, 0.09, wz))
			_trail_mesh_res.surface_set_color(col)
			_trail_mesh_res.surface_add_vertex(Vector3(px + w, 0.09, wz))
		_trail_mesh_res.surface_end()


func _make_one_shot(
	node_name: String,
	amount: int,
	lifetime: float,
	dir: Vector3,
	spread: float,
	vel_min: float,
	vel_max: float,
	box_size: Vector3,
	col: Color,
) -> GPUParticles3D:
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pmat.emission_sphere_radius = 0.65
	pmat.direction = dir
	pmat.spread = spread
	pmat.initial_velocity_min = vel_min
	pmat.initial_velocity_max = vel_max
	pmat.gravity = Vector3(0.0, -14.0, 6.0)

	var mesh := BoxMesh.new()
	mesh.size = box_size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.5
	mesh.material = mat

	var gp := GPUParticles3D.new()
	gp.name = node_name
	gp.amount = amount
	gp.lifetime = lifetime
	gp.one_shot = true
	gp.explosiveness = 0.92
	gp.emitting = false
	gp.process_material = pmat
	gp.draw_pass_1 = mesh
	add_child(gp)
	return gp


func _setup_burst_particles() -> void:
	_spark_particles = _make_one_shot(
		"NearMissSparks", 28, 0.42, Vector3(0.0, 0.5, 1.0),
		45.0, 9.0, 18.0, Vector3(0.04, 0.04, 0.36), Color("#FACC15")
	)
	_shatter_particles = _make_one_shot(
		"ShieldShatter", 36, 0.55, Vector3(0.0, 0.6, 0.2),
		85.0, 7.0, 14.0, Vector3(0.26, 0.26, 0.04), Color("#22D3EE")
	)
	_debris_particles = _make_one_shot(
		"CrashDebris", 42, 0.75, Vector3(0.0, 1.0, 0.4),
		70.0, 8.0, 19.0, Vector3(0.22, 0.14, 0.26), Color("#FF3B30")
	)
	_pickup_particles = _make_one_shot(
		"PickupBurst", 20, 0.38, Vector3(0.0, 1.0, 0.0),
		60.0, 4.0, 9.0, Vector3(0.10, 0.10, 0.10), Color("#10B981")
	)

	var spd_pmat := ParticleProcessMaterial.new()
	spd_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spd_pmat.emission_box_extents = Vector3(1.8, 3.2, 10.0)
	spd_pmat.direction = Vector3(0.0, 0.0, 1.0)
	spd_pmat.spread = 2.0
	spd_pmat.initial_velocity_min = 38.0
	spd_pmat.initial_velocity_max = 55.0
	spd_pmat.gravity = Vector3.ZERO

	var line_mesh := BoxMesh.new()
	line_mesh.size = Vector3(0.016, 0.016, 1.7)
	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line_mat.albedo_color = Color(0.75, 0.94, 1.0, 0.35)
	line_mesh.material = line_mat

	_speed_lines = GPUParticles3D.new()
	_speed_lines.name = "SpeedLines3D"
	_speed_lines.amount = 24
	_speed_lines.lifetime = 0.42
	_speed_lines.process_material = spd_pmat
	_speed_lines.draw_pass_1 = line_mesh
	_speed_lines.position = Vector3(-7.4, 3.2, -14.0)
	_speed_lines.emitting = false
	add_child(_speed_lines)

	_speed_lines_r = _speed_lines.duplicate() as GPUParticles3D
	_speed_lines_r.name = "SpeedLines3DRight"
	_speed_lines_r.position = Vector3(7.4, 3.2, -14.0)
	add_child(_speed_lines_r)

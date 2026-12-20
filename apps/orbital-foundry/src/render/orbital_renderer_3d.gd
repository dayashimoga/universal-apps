class_name OFOrbitalRenderer3D
extends Node3D
## Deep-space PBR renderer with lensing rings, molten ore, holographic arcs, and kiln juice.

signal snap_clicked(harmonic_step: int)

const SAFE_ARC_COLOR := Color(0.22, 0.74, 0.97, 0.95) # #38BDF8
const LOCKED_ARC_COLOR := Color(0.133, 0.773, 0.369, 0.98) # #22C55E
const WARN_ARC_COLOR := Color(0.957, 0.247, 0.369, 0.98) # #F43F5E
const WELL_SHADER_PATH := "res://src/render/shaders/gravity_well.gdshader"
const ORE_SHADER_PATH := "res://src/render/shaders/molten_ore.gdshader"

var snap_spring_offset: Vector2 = Vector2.ZERO
var last_snap_harmonic: int = 0
var kiln_flash_frames: int = 0
var kiln_iris_closure: float = 0.0
var launch_recoil: float = 0.0
var collision_marker_timer: float = 0.0
var reduced_flash: bool = false
var reduced_motion: bool = false
var last_arc_color: Color = SAFE_ARC_COLOR
var has_warning_diamond: bool = false
var _snap_vel: Vector2 = Vector2.ZERO
var _was_snapped: bool = false
var _time_sec: float = 0.0
var _frame_ms_ring: PackedFloat32Array = PackedFloat32Array()
var _frame_ring_idx: int = 0

var _camera: Camera3D
var _stars_root: Node3D
var _entities_root: Node3D
var _ore_root: Node3D
var _emitter_node: Node3D
var _arc_mesh: ImmediateMesh
var _arc_instance: MeshInstance3D
var _arc_mat: StandardMaterial3D
var _reticle_mesh: ImmediateMesh
var _reticle_instance: MeshInstance3D
var _collision_x_mesh: ImmediateMesh
var _collision_x_instance: MeshInstance3D
var _hint_label: Label3D
var _spark_particles: GPUParticles3D
var _ore_trail_particles: GPUParticles3D
var _well_nodes: Array[Node3D] = []
var _well_mats: Array[ShaderMaterial] = []
var _kiln_nodes: Array[Dictionary] = []
var _ore_nodes: Dictionary = {}
var _well_shader: Shader
var _ore_shader: Shader
var _rng := OFSeededRng.new(7741)
var _entity_signature: String = ""


var _initialized: bool = false


func _ready() -> void:
	ensure_initialized()


func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_well_shader = load(WELL_SHADER_PATH) as Shader
	_ore_shader = load(ORE_SHADER_PATH) as Shader
	_build_environment_and_lights()
	_build_starfield_parallax()
	_entities_root = Node3D.new()
	add_child(_entities_root)
	_ore_root = Node3D.new()
	add_child(_ore_root)
	_build_overlay_meshes()
	_build_kiln_sparks()


func _build_environment_and_lights() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.027, 0.043, 0.098, 1.0) # #070B19 deep nebula space
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.28, 0.36, 0.56, 1.0)
	env.ambient_light_energy = 0.55
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.25
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 15.0
	_camera.look_at_from_position(Vector3(0.0, 0.0, 24.0), Vector3.ZERO, Vector3.UP)
	add_child(_camera)

	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.94, 0.86, 1.0)
	key.light_energy = 1.65
	key.rotation_degrees = Vector3(-28.0, 32.0, 0.0)
	add_child(key)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.32, 0.72, 1.0, 1.0)
	rim.light_energy = 0.8
	rim.rotation_degrees = Vector3(24.0, -145.0, 0.0)
	add_child(rim)


func _build_starfield_parallax() -> void:
	_stars_root = Node3D.new()
	add_child(_stars_root)
	var depths := [-14.0, -10.0, -6.5]
	var counts := [140, 80, 40]
	var sizes := [0.055, 0.08, 0.11]
	for layer in range(3):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var box := BoxMesh.new()
		var sz: float = sizes[layer]
		box.size = Vector3(sz, sz, sz)
		mm.mesh = box
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var bright: float = 0.45 + float(layer) * 0.22
		mat.albedo_color = Color(bright * 0.88, bright * 0.94, bright, 1.0)
		box.material = mat
		mm.instance_count = counts[layer]
		for i in range(counts[layer]):
			var x: float = _rng.range_float(-20.0, 20.0)
			var y: float = _rng.range_float(-12.0, 12.0)
			var z: float = depths[layer] + _rng.range_float(-0.4, 0.4)
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(x, y, z)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		_stars_root.add_child(mmi)


func _build_overlay_meshes() -> void:
	_arc_mesh = ImmediateMesh.new()
	_arc_instance = MeshInstance3D.new()
	_arc_instance.mesh = _arc_mesh
	_arc_mat = StandardMaterial3D.new()
	_arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arc_mat.vertex_color_use_as_albedo = true
	_arc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_arc_instance.material_override = _arc_mat
	add_child(_arc_instance)

	_reticle_mesh = ImmediateMesh.new()
	_reticle_instance = MeshInstance3D.new()
	_reticle_instance.mesh = _reticle_mesh
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.vertex_color_use_as_albedo = true
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_reticle_instance.material_override = rmat
	add_child(_reticle_instance)

	_collision_x_mesh = ImmediateMesh.new()
	_collision_x_instance = MeshInstance3D.new()
	_collision_x_instance.mesh = _collision_x_mesh
	var xmat := StandardMaterial3D.new()
	xmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	xmat.albedo_color = WARN_ARC_COLOR
	_collision_x_instance.material_override = xmat
	add_child(_collision_x_instance)

	_hint_label = Label3D.new()
	_hint_label.text = (
		"Drag the Gravity Well to bend the arc into the Kiln,\n"
		+ "then press SPACE to Launch."
	)
	_hint_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hint_label.pixel_size = 0.014
	_hint_label.font_size = 32
	_hint_label.outline_size = 8
	_hint_label.modulate = Color(0.68, 0.92, 1.0)
	_hint_label.visible = false
	add_child(_hint_label)


func _build_kiln_sparks() -> void:
	_spark_particles = GPUParticles3D.new()
	_spark_particles.emitting = false
	_spark_particles.one_shot = true
	_spark_particles.amount = 28
	_spark_particles.lifetime = 0.55
	_spark_particles.explosiveness = 0.92
	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3(0.0, 0.0, 1.0)
	proc.spread = 180.0
	proc.initial_velocity_min = 2.0
	proc.initial_velocity_max = 6.5
	proc.gravity = Vector3.ZERO
	proc.scale_min = 0.08
	proc.scale_max = 0.2
	proc.color = Color(1.0, 0.72, 0.16, 1.0)
	_spark_particles.process_material = proc
	var quad := BoxMesh.new()
	quad.size = Vector3(0.14, 0.14, 0.14)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(1.0, 0.82, 0.28, 1.0)
	quad.material = smat
	_spark_particles.draw_pass_1 = quad
	add_child(_spark_particles)

	_ore_trail_particles = GPUParticles3D.new()
	_ore_trail_particles.emitting = false
	_ore_trail_particles.amount = 22
	_ore_trail_particles.lifetime = 0.42
	_ore_trail_particles.fixed_fps = 60
	var tproc := ParticleProcessMaterial.new()
	tproc.spread = 45.0
	tproc.initial_velocity_min = 0.4
	tproc.initial_velocity_max = 1.6
	tproc.gravity = Vector3.ZERO
	tproc.color = Color(1.0, 0.45, 0.08, 1.0)
	_ore_trail_particles.process_material = tproc
	var tquad := BoxMesh.new()
	tquad.size = Vector3(0.09, 0.09, 0.09)
	tquad.material = smat
	_ore_trail_particles.draw_pass_1 = tquad
	add_child(_ore_trail_particles)


func trigger_launch_recoil() -> void:
	launch_recoil = 1.0
	if _spark_particles != null and _emitter_node != null and not reduced_flash:
		_spark_particles.position = _emitter_node.position + Vector3(0.55, 0.0, 0.3)
		_spark_particles.restart()
		_spark_particles.emitting = true


func trigger_collision_marker(world_pos: Vector2) -> void:
	collision_marker_timer = 1.1
	if _collision_x_mesh == null:
		return
	_collision_x_mesh.clear_surfaces()
	var s: float = 0.65
	var c := Vector3(world_pos.x, world_pos.y, 0.55)
	_collision_x_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	_collision_x_mesh.surface_add_vertex(c + Vector3(-s, -s, 0.0))
	_collision_x_mesh.surface_add_vertex(c + Vector3(s, s, 0.0))
	_collision_x_mesh.surface_add_vertex(c + Vector3(-s, s, 0.0))
	_collision_x_mesh.surface_add_vertex(c + Vector3(s, -s, 0.0))
	_collision_x_mesh.surface_end()


func trigger_kiln_capture(world_pos: Vector2) -> void:
	kiln_flash_frames = 2
	kiln_iris_closure = 1.0
	if _spark_particles:
		_spark_particles.position = Vector3(world_pos.x, world_pos.y, 0.4)
		_spark_particles.restart()
		_spark_particles.emitting = true


func screen_to_world_xy(screen_pos: Vector2) -> Vector2:
	if _camera == null:
		return Vector2.ZERO
	var orig: Vector3 = _camera.project_ray_origin(screen_pos)
	var dir: Vector3 = _camera.project_ray_normal(screen_pos)
	if absf(dir.z) < 0.0001:
		return Vector2(orig.x, orig.y)
	var t: float = -orig.z / dir.z
	var hit: Vector3 = orig + dir * t
	return Vector2(hit.x, hit.y)


func compute_snap_target(
	world_pos: Vector2, wells: Array, snap_radius: float = 1.15
) -> Dictionary:
	var best_pos: Vector2 = world_pos
	var snapped := false
	var best_dist: float = snap_radius
	var harmonic := 0
	for i in range(wells.size()):
		var w: Dictionary = wells[i]
		var center := Vector2(float(w["x"]), float(w["y"]))
		var ring_r: float = float(w.get("radius", 0.85)) + 2.1
		var rel: Vector2 = world_pos - center
		var dist_to_ring: float = absf(rel.length() - ring_r)
		if rel.length() > 0.01 and dist_to_ring < best_dist:
			best_dist = dist_to_ring
			best_pos = center + rel.normalized() * ring_r
			snapped = true
			harmonic = i + 1
	return {"pos": best_pos, "snapped": snapped, "harmonic": harmonic}


func update_drag_preview(
	target_pos: Vector2, is_snapped: bool, harmonic: int, delta: float
) -> void:
	if is_snapped and not _was_snapped:
		# 4px-equivalent world-space spring kick settled cleanly by damped spring.
		snap_spring_offset = Vector2(0.085, 0.085)
		last_snap_harmonic = harmonic
		emit_signal("snap_clicked", harmonic)
	_was_snapped = is_snapped

	var stiffness := 260.0
	var damping := 24.0
	var acc: Vector2 = -snap_spring_offset * stiffness - _snap_vel * damping
	_snap_vel += acc * delta
	snap_spring_offset += _snap_vel * delta

	_reticle_mesh.clear_surfaces()
	if not is_snapped:
		return
	var c := Vector3(
		target_pos.x + snap_spring_offset.x,
		target_pos.y + snap_spring_offset.y,
		0.5
	)
	_reticle_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	_reticle_mesh.surface_set_color(Color(0.38, 0.94, 0.78, 0.9))
	var segs := 24
	var rad := 0.72
	for s in range(segs):
		var a0: float = float(s) / float(segs) * TAU
		var a1: float = float(s + 1) / float(segs) * TAU
		_reticle_mesh.surface_add_vertex(c + Vector3(cos(a0) * rad, sin(a0) * rad, 0.0))
		_reticle_mesh.surface_add_vertex(c + Vector3(cos(a1) * rad, sin(a1) * rad, 0.0))
	_reticle_mesh.surface_end()


func sync_state(delta: float, sim: OFOrbitalSim, prediction: Dictionary) -> void:
	ensure_initialized()
	_time_sec += delta
	_record_frame_ms(delta * 1000.0)
	_ensure_scene_entities(sim)
	_update_parallax_and_rotations(delta, sim)
	_update_ores(sim)
	_update_kiln_juice(delta)
	_draw_trajectory_preview(prediction)
	_update_onboarding_hint(sim)


func _update_onboarding_hint(sim: OFOrbitalSim) -> void:
	if _hint_label == null:
		return
	var show_hint: bool = str(sim.get_metrics().get("puzzle_id", "")) == "OF-01"
	_hint_label.visible = show_hint
	if show_hint:
		_hint_label.position = Vector3(0.0, 2.2 + sin(_time_sec * 2.5) * 0.12, 0.6)


func is_of01_hint_visible() -> bool:
	return _hint_label != null and _hint_label.visible


func _record_frame_ms(ms: float) -> void:
	if _frame_ms_ring.size() < 300:
		_frame_ms_ring.append(ms)
	else:
		_frame_ms_ring[_frame_ring_idx] = ms
		_frame_ring_idx = (_frame_ring_idx + 1) % 300


func get_p99_ms() -> float:
	if _frame_ms_ring.is_empty():
		return 0.0
	var arr: Array[float] = []
	for v in _frame_ms_ring:
		arr.append(v)
	arr.sort()
	var idx: int = mini(arr.size() - 1, int(floor(float(arr.size() - 1) * 0.99)))
	return arr[idx]


func _ensure_scene_entities(sim: OFOrbitalSim) -> void:
	var parts_hash: int = 0
	for w in sim.wells:
		parts_hash = parts_hash * 31 + int(round(float(w["x"]) * 10.0 + float(w["y"]) * 7.0))
	for r in sim.rails:
		parts_hash = parts_hash * 31 + int(round(float(r["x"]) * 10.0 + float(r["dir_y"]) * 13.0))
	for d in sim.deflectors:
		parts_hash = parts_hash * 31 + int(round(float(d["x"]) * 10.0 + float(d["ny"]) * 13.0))
	for s in sim.splitters:
		parts_hash = parts_hash * 31 + int(round(float(s["x"]) * 10.0 + float(s["y"]) * 7.0))
	var sig := "%d|%d|%d|%d|%d|%d|%d" % [
		sim.wells.size(), sim.rails.size(), sim.deflectors.size(),
		sim.splitters.size(), sim.obstacles.size(), sim.kilns.size(), parts_hash
	]
	if sig == _entity_signature:
		return
	_entity_signature = sig
	for ch in _entities_root.get_children():
		ch.queue_free()
	_well_nodes.clear()
	_well_mats.clear()
	_kiln_nodes.clear()
	_emitter_node = null

	# Emitter nozzle.
	if not sim.emitter.is_empty():
		var em := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.28
		cyl.bottom_radius = 0.42
		cyl.height = 0.9
		em.mesh = cyl
		em.material_override = _make_pbr(Color(0.86, 0.56, 0.22), 0.78, 0.35, Color(0.9, 0.4, 0.1))
		em.position = Vector3(float(sim.emitter["x"]), float(sim.emitter["y"]), 0.0)
		em.rotation_degrees = Vector3(0.0, 0.0, -90.0)
		_emitter_node = em
		_entities_root.add_child(em)

	# Gravity wells: rotating PBR asteroid + lensing shader quad.
	for w in sim.wells:
		var holder := Node3D.new()
		holder.position = Vector3(float(w["x"]), float(w["y"]), 0.0)
		var rock := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = float(w["radius"]) * 0.92
		sph.height = sph.radius * 2.0
		sph.radial_segments = 16
		sph.rings = 12
		rock.mesh = sph
		rock.material_override = _make_pbr(Color(0.32, 0.35, 0.42), 0.35, 0.72, Color.BLACK)
		holder.add_child(rock)
		var lens := MeshInstance3D.new()
		var qm := QuadMesh.new()
		var lsz: float = float(w["radius"]) * 6.8
		qm.size = Vector2(lsz, lsz)
		lens.mesh = qm
		var sm := ShaderMaterial.new()
		sm.shader = _well_shader
		sm.set_shader_parameter("gravity_strength", clampf(float(w["mu"]) / 24.0, 0.2, 2.0))
		lens.material_override = sm
		lens.position = Vector3(0.0, 0.0, -0.3)
		holder.add_child(lens)
		_entities_root.add_child(holder)
		_well_nodes.append(rock)
		_well_mats.append(sm)

	# Magnetic launch rails.
	for r in sim.rails:
		var rail := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(float(r["length"]), 0.36, 0.34)
		rail.mesh = bm
		rail.material_override = _make_pbr(Color(0.18, 0.62, 0.85), 0.85, 0.28, Color(0.1, 0.45, 0.9))
		rail.position = Vector3(float(r["x"]), float(r["y"]), -0.1)
		rail.rotation.z = atan2(float(r["dir_y"]), float(r["dir_x"]))
		_entities_root.add_child(rail)

	# Deflector shields.
	for d in sim.deflectors:
		var defl := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(float(d["half_len"]) * 2.0, 0.16, 0.45)
		defl.mesh = dm
		defl.material_override = _make_pbr(Color(0.55, 0.9, 1.0), 0.6, 0.12, Color(0.22, 0.78, 1.0))
		defl.position = Vector3(float(d["x"]), float(d["y"]), 0.0)
		defl.rotation.z = atan2(float(d["ny"]), float(d["nx"])) + PI * 0.5
		_entities_root.add_child(defl)

	# Laser beam splitters.
	for s in sim.splitters:
		var sp := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = float(s["radius"]) * 0.55
		tm.outer_radius = float(s["radius"]) * 0.9
		sp.mesh = tm
		sp.material_override = _make_pbr(Color(1.0, 0.66, 0.15), 0.7, 0.2, Color(1.0, 0.52, 0.08))
		sp.position = Vector3(float(s["x"]), float(s["y"]), 0.0)
		sp.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_entities_root.add_child(sp)

	# Hull obstacles.
	for o in sim.obstacles:
		var obs := MeshInstance3D.new()
		var obm := CylinderMesh.new()
		obm.top_radius = float(o.get("radius", 0.9))
		obm.bottom_radius = float(o.get("radius", 0.9))
		obm.height = 0.75
		obs.mesh = obm
		obs.material_override = _make_pbr(Color(0.22, 0.16, 0.18), 0.55, 0.6, Color(0.32, 0.06, 0.08))
		obs.position = Vector3(float(o["x"]), float(o["y"]), 0.0)
		obs.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_entities_root.add_child(obs)

	# Orbital kilns with 6 animated iris-aperture blades.
	for k in sim.kilns:
		var kroot := Node3D.new()
		kroot.position = Vector3(float(k["x"]), float(k["y"]), 0.0)
		var ring := MeshInstance3D.new()
		var km := TorusMesh.new()
		var kr: float = float(k.get("radius", 1.25))
		km.inner_radius = kr * 0.72
		km.outer_radius = kr * 1.04
		ring.mesh = km
		var kmat := _make_pbr(Color(0.95, 0.65, 0.25), 0.85, 0.24, Color(0.85, 0.42, 0.08))
		ring.material_override = kmat
		ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		kroot.add_child(ring)
		var blades: Array[MeshInstance3D] = []
		for b in range(6):
			var bl := MeshInstance3D.new()
			var blm := BoxMesh.new()
			blm.size = Vector3(kr * 0.62, 0.14, 0.18)
			bl.mesh = blm
			bl.material_override = _make_pbr(Color(0.45, 0.48, 0.56), 0.82, 0.3, Color.BLACK)
			var ang: float = float(b) * TAU / 6.0
			bl.position = Vector3(cos(ang) * kr * 0.68, sin(ang) * kr * 0.68, 0.05)
			bl.rotation.z = ang + PI * 0.5
			kroot.add_child(bl)
			blades.append(bl)
		_entities_root.add_child(kroot)
		_kiln_nodes.append({"root": kroot, "mat": kmat, "blades": blades, "radius": kr})


func _update_parallax_and_rotations(delta: float, _sim: OFOrbitalSim) -> void:
	for i in range(_stars_root.get_child_count()):
		var layer_node := _stars_root.get_child(i) as Node3D
		layer_node.position.x = sin(_time_sec * 0.08) * (0.12 + float(i) * 0.18)
		layer_node.position.y = cos(_time_sec * 0.06) * (0.08 + float(i) * 0.1)
	for i in range(_well_nodes.size()):
		_well_nodes[i].rotate_y(delta * 0.45)
		_well_nodes[i].rotate_x(delta * 0.18)
		_well_mats[i].set_shader_parameter("time_sec", _time_sec)


func _update_ores(sim: OFOrbitalSim) -> void:
	var live_ids: Dictionary = {}
	var trail_anchor: Vector3 = Vector3.ZERO
	var trail_active: bool = false
	for ore in sim.ores:
		var oid: int = int(ore["id"])
		live_ids[oid] = true
		var node: MeshInstance3D
		if _ore_nodes.has(oid):
			node = _ore_nodes[oid]
		else:
			node = MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = OFOrbitalSim.ORE_RADIUS
			sm.height = OFOrbitalSim.ORE_RADIUS * 2.0
			node.mesh = sm
			var omat := ShaderMaterial.new()
			omat.shader = _ore_shader
			node.material_override = omat
			_ore_root.add_child(node)
			_ore_nodes[oid] = node
		node.visible = bool(ore["active"])
		node.position = Vector3(float(ore["x"]), float(ore["y"]), 0.15)
		if node.visible and not trail_active:
			trail_anchor = node.position
			trail_active = true
		var mat := node.material_override as ShaderMaterial
		mat.set_shader_parameter("temperature", float(ore["temp"]))
		mat.set_shader_parameter("pulse_time", _time_sec)
	if _ore_trail_particles != null:
		_ore_trail_particles.emitting = trail_active and (not reduced_flash)
		if trail_active:
			_ore_trail_particles.position = trail_anchor
	for oid in _ore_nodes.keys():
		if not live_ids.has(oid):
			(_ore_nodes[oid] as Node3D).queue_free()
			_ore_nodes.erase(oid)


func _update_kiln_juice(delta: float) -> void:
	var flashing: bool = kiln_flash_frames > 0
	if flashing:
		kiln_flash_frames -= 1
	kiln_iris_closure = maxf(0.0, kiln_iris_closure - delta * 2.4)
	launch_recoil = maxf(0.0, launch_recoil - delta * 4.5)
	if _emitter_node != null and not reduced_motion:
		_emitter_node.scale = Vector3(
			1.0 + launch_recoil * 0.25, 1.0 - launch_recoil * 0.22, 1.0
		)
	if collision_marker_timer > 0.0:
		collision_marker_timer = maxf(0.0, collision_marker_timer - delta)
		if collision_marker_timer <= 0.0 and _collision_x_mesh != null:
			_collision_x_mesh.clear_surfaces()
	for kd in _kiln_nodes:
		var kmat: StandardMaterial3D = kd["mat"]
		kmat.emission_energy_multiplier = 4.2 if flashing else 1.2
		var kr: float = float(kd["radius"])
		var blades: Array = kd["blades"]
		var r_now: float = lerpf(kr * 0.68, kr * 0.2, kiln_iris_closure)
		for b in range(blades.size()):
			var bl := blades[b] as Node3D
			var ang: float = float(b) * TAU / 6.0 + kiln_iris_closure * 0.45
			bl.position = Vector3(cos(ang) * r_now, sin(ang) * r_now, 0.05)
			bl.rotation.z = ang + PI * 0.5


func _draw_trajectory_preview(prediction: Dictionary) -> void:
	_arc_mesh.clear_surfaces()
	var warn: bool = bool(prediction.get("collision_warning", false))
	var locked: bool = bool(prediction.get("predicted_solved", false))
	var arc_col: Color = (
		WARN_ARC_COLOR if warn else (LOCKED_ARC_COLOR if locked else SAFE_ARC_COLOR)
	)
	last_arc_color = arc_col
	has_warning_diamond = warn and not (prediction.get("first_collision", {}) as Dictionary).is_empty()

	var paths: Array = prediction.get("paths", [])
	if paths.is_empty() and not has_warning_diamond:
		return

	_arc_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for pdict in paths:
		var pts: PackedVector2Array = pdict["points"]
		for i in range(0, pts.size() - 1, 3):
			_arc_mesh.surface_set_color(arc_col)
			_arc_mesh.surface_add_vertex(Vector3(pts[i].x, pts[i].y, 0.25))
			_arc_mesh.surface_add_vertex(Vector3(pts[i + 1].x, pts[i + 1].y, 0.25))

	if has_warning_diamond:
		var fc: Dictionary = prediction["first_collision"]
		var cx: float = float(fc["x"])
		var cy: float = float(fc["y"])
		var pulse: float = 0.55 + 0.16 * sin(_time_sec * 12.0)
		var top := Vector3(cx, cy + pulse, 0.45)
		var right := Vector3(cx + pulse, cy, 0.45)
		var bot := Vector3(cx, cy - pulse, 0.45)
		var left := Vector3(cx - pulse, cy, 0.45)
		_arc_mesh.surface_set_color(WARN_ARC_COLOR)
		for seg in [[top, right], [right, bot], [bot, left], [left, top]]:
			_arc_mesh.surface_add_vertex(seg[0])
			_arc_mesh.surface_add_vertex(seg[1])
	_arc_mesh.surface_end()


func _make_pbr(
	albedo: Color, metallic: float, roughness: float, emission: Color
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.metallic = metallic
	m.roughness = roughness
	if emission != Color.BLACK:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = 1.15
	return m

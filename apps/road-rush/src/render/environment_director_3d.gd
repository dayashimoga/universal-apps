class_name RREnvironmentDirector3D
extends Node3D

const BIOMES := ["canyon", "metropolis", "storm"]
const SPAN_LEN_M := 192.0

var _canyon_root: Node3D
var _metro_root: Node3D
var _storm_root: Node3D

var _canyon_props: Array[Node3D] = []
var _metro_props: Array[Node3D] = []
var _storm_props: Array[Node3D] = []

var _rain_particles: GPUParticles3D
var _spray_particles: GPUParticles3D
var _current_biome: String = "canyon"
var _lightning_intensity: float = 0.0
var _lightning_timer: float = 0.0


func _init() -> void:
	_canyon_root = Node3D.new()
	_canyon_root.name = "BiomeCanyon"
	add_child(_canyon_root)
	_build_canyon_props()

	_metro_root = Node3D.new()
	_metro_root.name = "BiomeMetropolis"
	_metro_root.visible = false
	add_child(_metro_root)
	_build_metropolis_props()

	_storm_root = Node3D.new()
	_storm_root.name = "BiomeStormOverpass"
	_storm_root.visible = false
	add_child(_storm_root)
	_build_storm_props()

	_setup_gpu_particles()


func get_current_biome() -> String:
	return _current_biome


func get_lightning_intensity() -> float:
	return _lightning_intensity


func update_environment(
	snapshot: Dictionary,
	sky_mat: ProceduralSkyMaterial,
	env: Environment,
	sun_light: DirectionalLight3D,
	graphics_quality: String,
	reduced_flash: bool,
) -> void:
	_current_biome = _resolve_biome(snapshot)
	var scroll := float(snapshot.get("road_scroll_m", 0.0))
	var weather := str(snapshot.get("weather", "clear"))
	var speed_kmh := float(snapshot.get("speed_kmh", 100.0))
	var high_fx := graphics_quality != "low"

	_canyon_root.visible = high_fx and _current_biome == "canyon"
	_metro_root.visible = high_fx and _current_biome == "metropolis"
	_storm_root.visible = high_fx and _current_biome == "storm"

	_scroll_ring(_canyon_props, scroll, 32.0)
	_scroll_ring(_metro_props, scroll, 32.0)
	_scroll_ring(_storm_props, scroll, 32.0)

	# Lightning pulse active during storm biome or neon_rain unless reduced_flash is on.
	if not reduced_flash and high_fx and (_current_biome == "storm" or weather == "neon_rain"):
		_lightning_timer += 0.016
		var cycle := fmod(_lightning_timer, 4.5)
		if cycle < 0.14 or (cycle > 0.24 and cycle < 0.34):
			_lightning_intensity = 1.0
		else:
			_lightning_intensity = maxf(0.0, _lightning_intensity * 0.82)
	else:
		_lightning_intensity = 0.0

	_apply_sky_and_fog(sky_mat, env, sun_light, weather, speed_kmh)
	_update_particles(snapshot, weather, speed_kmh, high_fx)


func _resolve_biome(snapshot: Dictionary) -> String:
	var forced := str(snapshot.get("biome", "")).strip_edges().to_lower()
	if BIOMES.has(forced):
		return forced
	var mode_id := str(snapshot.get("mode_id", "endless"))
	if mode_id == "missions":
		return "storm"
	var dist := float(snapshot.get("distance_m", 0.0))
	var idx := int(floor(dist / 550.0)) % BIOMES.size()
	return BIOMES[clampi(idx, 0, BIOMES.size() - 1)]


func _apply_sky_and_fog(
	sky_mat: ProceduralSkyMaterial,
	env: Environment,
	sun_light: DirectionalLight3D,
	weather: String,
	speed_kmh: float,
) -> void:
	var target_top := Color("#040212")
	var target_horizon := Color("#2C0F54")
	var target_fog := Color("#1A0A35")
	var base_fog_density := 0.0072

	if _current_biome == "metropolis":
		target_top = Color("#020817")
		target_horizon = Color("#0E3A5F")
		target_fog = Color("#0C1E3E")
		base_fog_density = 0.0082
	elif _current_biome == "storm":
		target_top = Color("#030712")
		target_horizon = Color("#1E293B")
		target_fog = Color("#0F172A")
		base_fog_density = 0.0105

	if weather == "cyber_fog":
		base_fog_density += 0.0055
		target_fog = target_fog.lerp(Color("#3B0764"), 0.35)
	elif weather == "neon_rain":
		base_fog_density += 0.0030

	var flash_boost := _lightning_intensity * 0.55
	sky_mat.sky_top_color = sky_mat.sky_top_color.lerp(target_top.lightened(flash_boost), 0.18)
	sky_mat.sky_horizon_color = sky_mat.sky_horizon_color.lerp(
		target_horizon.lightened(flash_boost), 0.18
	)
	env.fog_light_color = env.fog_light_color.lerp(target_fog.lightened(flash_boost * 0.5), 0.18)
	var speed_factor := clampf((speed_kmh - 90.0) / 140.0, 0.0, 0.0025)
	env.fog_density = lerpf(env.fog_density, base_fog_density + speed_factor, 0.18)
	sun_light.light_energy = 1.15 + _lightning_intensity * 2.4


func _update_particles(
	snapshot: Dictionary,
	weather: String,
	speed_kmh: float,
	high_fx: bool,
) -> void:
	var raining := weather == "neon_rain" or _current_biome == "storm"
	_rain_particles.visible = high_fx
	_rain_particles.emitting = high_fx and raining

	var player: Dictionary = snapshot.get("player", {})
	var px := float(player.get("x_m", 0.0))
	var spray_on := high_fx and not player.is_empty() and speed_kmh > 65.0
	_spray_particles.visible = high_fx
	_spray_particles.emitting = spray_on
	_spray_particles.position = Vector3(px, 0.25, 2.2)


func _scroll_ring(props: Array[Node3D], scroll_m: float, spacing: float) -> void:
	var offset := fmod(scroll_m, spacing)
	for i in range(props.size()):
		var world_z := 16.0 - (float(i) * spacing - offset)
		props[i].position.z = world_z


func _make_mat(
	col: Color,
	metallic: float = 0.3,
	roughness: float = 0.6,
	emission_col: Color = Color.BLACK,
	emission_strength: float = 0.0,
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.metallic = metallic
	mat.roughness = roughness
	if emission_strength > 0.0:
		mat.emission_enabled = true
		mat.emission = emission_col
		mat.emission_energy_multiplier = emission_strength
	return mat


func _add_mesh(
	parent: Node3D,
	mesh: Mesh,
	pos: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _build_canyon_props() -> void:
	var mtn_mat := _make_mat(Color("#1A0B3B"), 0.2, 0.72, Color("#6D28D9"), 0.35)
	var ridge_mat := _make_mat(Color("#E11D8F"), 0.4, 0.2, Color("#E11D8F"), 1.6)
	var trunk_mat := _make_mat(Color("#1E1B4B"), 0.5, 0.4)
	var palm_mat := _make_mat(Color("#22D3EE"), 0.2, 0.3, Color("#22D3EE"), 1.8)
	var arch_mat := _make_mat(Color("#0F172A"), 0.8, 0.3, Color("#A855F7"), 1.2)

	var mtn_mesh := CylinderMesh.new()
	mtn_mesh.top_radius = 0.4
	mtn_mesh.bottom_radius = 18.0
	mtn_mesh.height = 24.0
	mtn_mesh.radial_segments = 5

	var palm_trunk := CylinderMesh.new()
	palm_trunk.top_radius = 0.14
	palm_trunk.bottom_radius = 0.24
	palm_trunk.height = 5.4
	var frond_mesh := BoxMesh.new()
	frond_mesh.size = Vector3(2.8, 0.10, 0.42)
	var pillar_mesh := BoxMesh.new()
	pillar_mesh.size = Vector3(0.55, 7.2, 0.65)
	var top_arch := BoxMesh.new()
	top_arch.size = Vector3(RRConfig.ROAD_WIDTH_M + 4.4, 0.55, 0.85)

	for i in range(6):
		var slot := Node3D.new()
		for side in [-1.0, 1.0]:
			var m_pos := Vector3(side * (28.0 + float((i * 7) % 12)), 11.5, 0.0)
			_add_mesh(slot, mtn_mesh, m_pos, mtn_mat, Vector3(0.0, float(i * 23), 0.0))
			var p_pos := Vector3(side * 10.6, 2.7, -4.0)
			_add_mesh(slot, palm_trunk, p_pos, trunk_mat)
			for ang in [-28.0, 28.0]:
				_add_mesh(
					slot, frond_mesh, p_pos + Vector3(0.0, 2.6, 0.0),
					palm_mat, Vector3(0.0, ang, -side * 16.0)
				)
		if i % 3 == 0:
			for side in [-1.0, 1.0]:
				_add_mesh(slot, pillar_mesh, Vector3(side * 8.2, 3.6, 0.0), ridge_mat)
			_add_mesh(slot, top_arch, Vector3(0.0, 7.1, 0.0), arch_mat)
		_canyon_root.add_child(slot)
		_canyon_props.append(slot)


func _build_metropolis_props() -> void:
	var bldg_mat := _make_mat(Color("#090E1A"), 0.72, 0.28)
	var cyan_win := _make_mat(Color("#22D3EE"), 0.1, 0.2, Color("#22D3EE"), 2.1)
	var mag_win := _make_mat(Color("#E11D8F"), 0.1, 0.2, Color("#E11D8F"), 1.9)
	var beam_mat := _make_mat(Color("#334155"), 0.88, 0.25)

	var col_mesh := BoxMesh.new()
	col_mesh.size = Vector3(0.42, 7.6, 0.42)
	var cross_mesh := BoxMesh.new()
	cross_mesh.size = Vector3(RRConfig.ROAD_WIDTH_M + 4.8, 0.48, 0.55)
	var holo_mesh := BoxMesh.new()
	holo_mesh.size = Vector3(6.2, 1.35, 0.14)

	for i in range(6):
		var slot := Node3D.new()
		for side in [-1.0, 1.0]:
			var s: float = float(side)
			var h := 22.0 + float(((i * 11) + (1 if s > 0.0 else 0) * 7) % 24)
			var b_mesh := BoxMesh.new()
			b_mesh.size = Vector3(9.5, h, 11.0)
			var bx: float = s * 20.5
			_add_mesh(slot, b_mesh, Vector3(bx, h * 0.5 - 0.1, 0.0), bldg_mat)
			var win_mesh := BoxMesh.new()
			win_mesh.size = Vector3(0.18, h * 0.78, 8.6)
			var w_mat := cyan_win if (i % 2 == 0) else mag_win
			_add_mesh(slot, win_mesh, Vector3(bx - s * 4.82, h * 0.52, 0.0), w_mat)
		if i % 2 == 0:
			for side in [-1.0, 1.0]:
				_add_mesh(slot, col_mesh, Vector3(side * 8.4, 3.8, 0.0), beam_mat)
			_add_mesh(slot, cross_mesh, Vector3(0.0, 7.5, 0.0), beam_mat)
			_add_mesh(slot, holo_mesh, Vector3(0.0, 7.6, 0.35), cyan_win if i % 4 == 0 else mag_win)
		_metro_root.add_child(slot)
		_metro_props.append(slot)


func _build_storm_props() -> void:
	var conc_mat := _make_mat(Color("#1E293B"), 0.35, 0.65)
	var steel_mat := _make_mat(Color("#475569"), 0.85, 0.30)
	var amber_mat := _make_mat(Color("#FACC15"), 0.2, 0.2, Color("#F59E0B"), 2.4)

	var pier_mesh := BoxMesh.new()
	pier_mesh.size = Vector3(1.1, 14.0, 1.4)
	var truss_mesh := BoxMesh.new()
	truss_mesh.size = Vector3(0.26, 6.2, 0.26)
	var beacon_mesh := BoxMesh.new()
	beacon_mesh.size = Vector3(0.45, 0.22, 0.45)

	for i in range(6):
		var slot := Node3D.new()
		for side in [-1.0, 1.0]:
			_add_mesh(slot, pier_mesh, Vector3(side * 9.6, -6.4, 0.0), conc_mat)
			_add_mesh(
				slot, truss_mesh, Vector3(side * 8.5, 3.0, 0.0),
				steel_mat, Vector3(16.0, 0.0, 0.0)
			)
			_add_mesh(slot, beacon_mesh, Vector3(side * 8.4, 5.9, 0.0), amber_mat)
		_storm_root.add_child(slot)
		_storm_props.append(slot)


func _setup_gpu_particles() -> void:
	var rain_pmat := ParticleProcessMaterial.new()
	rain_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rain_pmat.emission_box_extents = Vector3(14.0, 1.5, 36.0)
	rain_pmat.direction = Vector3(-0.18, -1.0, 0.42)
	rain_pmat.spread = 4.0
	rain_pmat.initial_velocity_min = 32.0
	rain_pmat.initial_velocity_max = 42.0
	rain_pmat.gravity = Vector3(0.0, -9.8, 0.0)

	var streak_mesh := BoxMesh.new()
	streak_mesh.size = Vector3(0.03, 0.95, 0.03)
	streak_mesh.material = _make_mat(
		Color(0.55, 0.90, 1.0, 0.55), 0.1, 0.2, Color("#38BDF8"), 1.2
	)

	_rain_particles = GPUParticles3D.new()
	_rain_particles.name = "RainGPUParticles"
	_rain_particles.amount = 180
	_rain_particles.lifetime = 0.65
	_rain_particles.process_material = rain_pmat
	_rain_particles.draw_pass_1 = streak_mesh
	_rain_particles.position = Vector3(0.0, 11.5, -24.0)
	_rain_particles.emitting = false
	add_child(_rain_particles)

	var spray_pmat := ParticleProcessMaterial.new()
	spray_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spray_pmat.emission_box_extents = Vector3(0.95, 0.08, 0.25)
	spray_pmat.direction = Vector3(0.0, 0.35, 1.0)
	spray_pmat.spread = 22.0
	spray_pmat.initial_velocity_min = 6.0
	spray_pmat.initial_velocity_max = 12.0
	spray_pmat.gravity = Vector3(0.0, -5.0, 0.0)

	var drop_mesh := BoxMesh.new()
	drop_mesh.size = Vector3(0.035, 0.035, 0.12)
	drop_mesh.material = _make_mat(Color(0.75, 0.94, 1.0, 0.28), 0.1, 0.2, Color("#22D3EE"), 0.55)

	_spray_particles = GPUParticles3D.new()
	_spray_particles.name = "TireSprayGPUParticles"
	_spray_particles.amount = 64
	_spray_particles.lifetime = 0.35
	_spray_particles.process_material = spray_pmat
	_spray_particles.draw_pass_1 = drop_mesh
	_spray_particles.position = Vector3(0.0, 0.25, 2.2)
	_spray_particles.emitting = false
	add_child(_spray_particles)

class_name RRRendererBridge3D
extends Node3D

const WET_ASPHALT_SHADER := preload("res://src/render/shaders/wet_asphalt.gdshader")
const ROAD_LEN_M := 200.0
const LAMP_SPACING_M := 24.0
const LAMP_COUNT := 8
const SPRING_STIFFNESS := 180.0
const SPRING_DAMPING := 22.0
const MAX_ROLL_RAD := 0.244346 # 14.0 deg
const BOOST_PITCH_RAD := -0.0785398 # -4.5 deg
const DRS_SCALES := [1.0, 0.85, 0.75]
const DRS_TRIGGER_P95_MS := 15.0

var reduced_shake: bool = false
var reduced_flash: bool = false
var graphics_quality: String = "high"
var colorblind_palette: String = "default"
var drs_scale: float = 1.0
var drs_particle_ratio: float = 1.0
var drs_step_index: int = 0
var perf_profiler: RRPerfProfiler = RRPerfProfiler.new()

var _world_env: WorldEnvironment
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _camera: Camera3D
var _sun_light: DirectionalLight3D
var _road_mat: ShaderMaterial
var _horizon_sun: MeshInstance3D
var _hazard_lanes: Array[MeshInstance3D] = []
var _boss_beams: Array[MeshInstance3D] = []
var _boss_lock_reticle: Node3D
var _slalom_pool: Array[Dictionary] = []
var _escort_rig: Dictionary = {}
var _tether_beam: MeshInstance3D
var _turntable_disc: MeshInstance3D
var _garage_spin_rad: float = 0.45
var _env_director: RREnvironmentDirector3D
var _fx_director: RRFxDirector3D
var _hero_roll: float = 0.0
var _hero_roll_vel: float = 0.0
var _hero_pitch: float = 0.0
var _hero_pitch_vel: float = 0.0
var _prev_speed_kmh: float = 100.0

var _lamps: Array[Dictionary] = []
var _traffic_pools: Dictionary = {}
var _pickup_pool: Array[MeshInstance3D] = []
var _hero_rig: Dictionary = {}
var _boss_rig: Dictionary = {}
var _ghost_rig: Dictionary = {}
var _shield_ring: MeshInstance3D

var _pickup_mesh: SphereMesh
var _shake_phase: float = 0.0


func _init() -> void:
	_setup_environment()
	_setup_camera_and_lights()
	_setup_highway_geometry()
	_setup_hero_and_pools()
	_env_director = RREnvironmentDirector3D.new()
	_env_director.name = "EnvironmentDirector3D"
	add_child(_env_director)
	_fx_director = RRFxDirector3D.new()
	_fx_director.name = "FxDirector3D"
	add_child(_fx_director)


func trigger_event(event_name: String) -> void:
	var hero_root: Node3D = _hero_rig["root"]
	_fx_director.trigger_event(event_name, hero_root.position, graphics_quality, reduced_flash)


func reset_fx() -> void:
	_hero_roll = 0.0
	_hero_roll_vel = 0.0
	_hero_pitch = 0.0
	_hero_pitch_vel = 0.0
	_prev_speed_kmh = 100.0
	_fx_director.reset_trails()


func get_hero_roll_deg() -> float:
	return rad_to_deg(_hero_roll)


func get_hero_pitch_deg() -> float:
	return rad_to_deg(_hero_pitch)


func get_drs_state() -> Dictionary:
	return {
		"scale": drs_scale,
		"particle_ratio": drs_particle_ratio,
		"step_index": drs_step_index,
		"p95_ms": float(perf_profiler.get_percentiles()["p95_ms"]),
	}


func evaluate_drs(viewport: Viewport = null) -> Dictionary:
	var stats: Dictionary = perf_profiler.get_percentiles()
	if float(stats["p95_ms"]) > DRS_TRIGGER_P95_MS and drs_step_index < DRS_SCALES.size() - 1:
		drs_step_index += 1
		drs_scale = float(DRS_SCALES[drs_step_index])
		drs_particle_ratio = maxf(0.25, drs_particle_ratio * 0.5)
		if viewport != null:
			viewport.scaling_3d_scale = drs_scale
		_apply_particle_ratio(self, drs_particle_ratio)
	return get_drs_state()


func reset_drs(viewport: Viewport = null) -> void:
	drs_step_index = 0
	drs_scale = 1.0
	drs_particle_ratio = 1.0
	if viewport != null:
		viewport.scaling_3d_scale = 1.0
	_apply_particle_ratio(self, 1.0)


func _apply_particle_ratio(node: Node, ratio: float) -> void:
	if node is GPUParticles3D:
		(node as GPUParticles3D).amount_ratio = ratio
	for child in node.get_children():
		_apply_particle_ratio(child, ratio)
	_fx_director.reset_trails()


func render_snapshot(snapshot: Dictionary) -> void:
	_shake_phase += 0.41
	var pal := _palette_colors()
	_update_environment_and_shader(snapshot, pal)
	_update_camera(snapshot)
	_update_streetlamps(snapshot, pal)
	_update_boss_and_hazards(snapshot, pal)
	_update_slalom_gates(snapshot)
	_update_pickups(snapshot)
	_update_vehicles(snapshot, pal)


func _palette_colors() -> Dictionary:
	if colorblind_palette == "deuteranopia":
		return {
			"lane": Color("#38BDF8"),
			"edge": Color("#FACC15"),
			"hazard": Color("#F59E0B"),
			"hero": Color("#FACC15"),
		}
	if colorblind_palette == "high_contrast":
		return {
			"lane": Color("#FFFFFF"),
			"edge": Color("#00FFFF"),
			"hazard": Color("#FF00AA"),
			"hero": Color("#00FFFF"),
		}
	return {
		"lane": RRConfig.COL_MAGENTA,
		"edge": RRConfig.COL_CYAN,
		"hazard": Color("#FF3B30"),
		"hero": RRConfig.COL_HERO,
	}


func _setup_environment() -> void:
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color("#040212")
	_sky_mat.sky_horizon_color = Color("#2C0F54")
	_sky_mat.ground_bottom_color = Color("#090418")
	_sky_mat.ground_horizon_color = Color("#1B0A38")
	_sky_mat.sky_curve = 0.22
	_sky_mat.sun_angle_max = 8.0

	var sky := Sky.new()
	sky.sky_material = _sky_mat

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.55
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 1.15
	_env.glow_enabled = true
	_env.glow_intensity = 0.85
	_env.glow_bloom = 0.28
	_env.glow_hdr_threshold = 0.88
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.fog_light_color = Color("#1A0A35")
	_env.fog_density = 0.0085

	_world_env = WorldEnvironment.new()
	_world_env.name = "WorldEnvironment"
	_world_env.environment = _env
	add_child(_world_env)


func _setup_camera_and_lights() -> void:
	_camera = Camera3D.new()
	_camera.name = "ChaseCamera3D"
	_camera.fov = 72.0
	_camera.near = 0.2
	_camera.far = 360.0
	_camera.position = Vector3(0.0, 3.3, 6.8)
	add_child(_camera)
	_camera.look_at_from_position(_camera.position, Vector3(0.0, 1.1, -24.0), Vector3.UP)

	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "MoonHorizonLight"
	_sun_light.light_color = Color("#C4D7FF")
	_sun_light.light_energy = 1.15
	_sun_light.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	add_child(_sun_light)


func _setup_highway_geometry() -> void:
	_road_mat = ShaderMaterial.new()
	_road_mat.shader = WET_ASPHALT_SHADER
	_road_mat.set_shader_parameter("road_half_m", RRConfig.ROAD_HALF_M)
	_road_mat.set_shader_parameter("lane_width_m", RRConfig.LANE_WIDTH_M)

	var road_mesh := PlaneMesh.new()
	road_mesh.size = Vector2(RRConfig.ROAD_WIDTH_M + 0.6, ROAD_LEN_M)
	road_mesh.subdivide_depth = 24
	var road_node := MeshInstance3D.new()
	road_node.name = "WetAsphaltRoad"
	road_node.mesh = road_mesh
	road_node.material_override = _road_mat
	road_node.position = Vector3(0.0, 0.0, -76.0)
	add_child(road_node)

	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color("#0D0620")
	ground_mat.roughness = 0.88
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(260.0, 260.0)
	var ground_node := MeshInstance3D.new()
	ground_node.name = "ShoulderDeck"
	ground_node.mesh = ground_mesh
	ground_node.material_override = ground_mat
	ground_node.position = Vector3(0.0, -0.06, -90.0)
	add_child(ground_node)

	var curb_mat := StandardMaterial3D.new()
	curb_mat.albedo_color = Color("#1F2937")
	curb_mat.roughness = 0.78
	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color("#64748B")
	rail_mat.metallic = 0.88
	rail_mat.roughness = 0.24
	var neon_rail_mat := StandardMaterial3D.new()
	neon_rail_mat.albedo_color = Color("#22D3EE")
	neon_rail_mat.emission_enabled = true
	neon_rail_mat.emission = Color("#22D3EE")
	neon_rail_mat.emission_energy_multiplier = 1.6

	var curb_mesh := BoxMesh.new()
	curb_mesh.size = Vector3(0.46, 0.24, ROAD_LEN_M)
	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(0.14, 0.34, ROAD_LEN_M)
	var strip_mesh := BoxMesh.new()
	strip_mesh.size = Vector3(0.06, 0.07, ROAD_LEN_M)

	for side in [-1.0, 1.0]:
		var curb := MeshInstance3D.new()
		curb.mesh = curb_mesh
		curb.material_override = curb_mat
		curb.position = Vector3(side * (RRConfig.ROAD_HALF_M + 0.55), 0.12, -76.0)
		add_child(curb)

		var rail := MeshInstance3D.new()
		rail.mesh = rail_mesh
		rail.material_override = rail_mat
		rail.position = Vector3(side * (RRConfig.ROAD_HALF_M + 1.05), 0.62, -76.0)
		add_child(rail)

		var strip := MeshInstance3D.new()
		strip.mesh = strip_mesh
		strip.material_override = neon_rail_mat
		strip.position = Vector3(side * (RRConfig.ROAD_HALF_M + 0.96), 0.66, -76.0)
		add_child(strip)

	# Streetlamps + metallic guardrail posts spaced periodically.
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.07
	pole_mesh.bottom_radius = 0.11
	pole_mesh.height = 5.4
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(2.1, 0.10, 0.18)
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.85, 0.12, 0.26)
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color("#E0F2FE")
	head_mat.emission_enabled = true
	head_mat.emission = Color("#22D3EE")
	head_mat.emission_energy_multiplier = 2.8

	for i in range(LAMP_COUNT):
		var pair_root := Node3D.new()
		for side in [-1.0, 1.0]:
			var pole := MeshInstance3D.new()
			pole.mesh = pole_mesh
			pole.material_override = rail_mat
			pole.position = Vector3(side * (RRConfig.ROAD_HALF_M + 1.45), 2.7, 0.0)
			pair_root.add_child(pole)

			var arm := MeshInstance3D.new()
			arm.mesh = arm_mesh
			arm.material_override = rail_mat
			arm.position = Vector3(side * (RRConfig.ROAD_HALF_M + 0.52), 5.35, 0.0)
			pair_root.add_child(arm)

			var head := MeshInstance3D.new()
			head.mesh = head_mesh
			head.material_override = head_mat
			head.position = Vector3(side * (RRConfig.ROAD_HALF_M - 0.15), 5.28, 0.0)
			pair_root.add_child(head)

		var lamp_light: OmniLight3D = null
		if i < 4:
			lamp_light = OmniLight3D.new()
			lamp_light.light_color = Color("#38BDF8")
			lamp_light.light_energy = 2.2
			lamp_light.omni_range = 18.0
			lamp_light.position = Vector3(0.0, 4.9, 0.0)
			pair_root.add_child(lamp_light)

		add_child(pair_root)
		_lamps.append({"root": pair_root, "light": lamp_light, "index": i})

	# Distant glowing horizon synthwave sun disc.
	var sun_mesh := SphereMesh.new()
	sun_mesh.radius = 22.0
	sun_mesh.height = 44.0
	var sun_mat := StandardMaterial3D.new()
	sun_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sun_mat.albedo_color = Color("#FF2E97")
	_horizon_sun = MeshInstance3D.new()
	_horizon_sun.name = "HorizonSun"
	_horizon_sun.mesh = sun_mesh
	_horizon_sun.material_override = sun_mat
	_horizon_sun.position = Vector3(0.0, 11.0, -195.0)
	add_child(_horizon_sun)

	# Boss Juggernaut multi-part armored gunship + hazard lane ribbons.
	_boss_rig = RRVehicleFactory3D.build_vehicle("boss", Color("#6B21A8"))
	var boss_root: Node3D = _boss_rig["root"]
	boss_root.name = "BossJuggernaut"
	boss_root.position = Vector3(0.0, 3.85, -(RRConfig.SPAWN_AHEAD_M * 0.96))
	boss_root.visible = false
	add_child(boss_root)

	var h_mesh := PlaneMesh.new()
	h_mesh.size = Vector2(RRConfig.LANE_WIDTH_M * 0.78, ROAD_LEN_M)
	for _k in range(RRConfig.LANE_COUNT):
		var h_mat := StandardMaterial3D.new()
		h_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		h_mat.albedo_color = Color(1.0, 0.23, 0.19, 0.35)
		h_mat.emission_enabled = true
		h_mat.emission = Color("#FF3B30")
		h_mat.emission_energy_multiplier = 1.6
		var hl := MeshInstance3D.new()
		hl.mesh = h_mesh
		hl.material_override = h_mat
		hl.position = Vector3(0.0, 0.03, -72.0)
		hl.visible = false
		add_child(hl)
		_hazard_lanes.append(hl)

		var beam_mesh := CylinderMesh.new()
		beam_mesh.top_radius = 0.28
		beam_mesh.bottom_radius = 0.72
		beam_mesh.height = ROAD_LEN_M
		var beam := _make_emissive_node(beam_mesh, Color("#FF2266"), 4.2)
		beam.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		beam.position = Vector3(0.0, 1.4, -72.0)
		beam.visible = false
		add_child(beam)
		_boss_beams.append(beam)

	_boss_lock_reticle = Node3D.new()
	_boss_lock_reticle.name = "BossLockReticle"
	var ring := TorusMesh.new()
	ring.inner_radius = 1.45
	ring.outer_radius = 1.68
	_boss_lock_reticle.add_child(_make_emissive_node(ring, Color("#FF3B30"), 3.6))
	_boss_lock_reticle.visible = false
	add_child(_boss_lock_reticle)


func _setup_hero_and_pools() -> void:
	_pickup_mesh = SphereMesh.new()
	_pickup_mesh.radius = 0.55
	_pickup_mesh.height = 1.1

	_hero_rig = RRVehicleFactory3D.build_vehicle("hero", RRConfig.COL_HERO)
	var hero_root: Node3D = _hero_rig["root"]
	hero_root.name = "HeroVehicleRoot"
	add_child(hero_root)

	var torus := TorusMesh.new()
	torus.inner_radius = 2.05
	torus.outer_radius = 2.28
	_shield_ring = _make_emissive_node(torus, Color("#22D3EE"), 2.4)
	_shield_ring.visible = false
	add_child(_shield_ring)

	_ghost_rig = RRVehicleFactory3D.build_vehicle("hero", Color(0.13, 0.83, 0.93, 0.35))
	var ghost_paint: StandardMaterial3D = _ghost_rig["paint_mat"]
	ghost_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ghost_root: Node3D = _ghost_rig["root"]
	ghost_root.name = "GhostVehicleRoot"
	ghost_root.visible = false
	add_child(ghost_root)

	_escort_rig = RRVehicleFactory3D.build_vehicle("coupe", Color("#22D3EE"))
	var escort_root: Node3D = _escort_rig["root"]
	escort_root.name = "EscortWingmanRoot"
	escort_root.visible = false
	add_child(escort_root)

	var tether_mesh := BoxMesh.new()
	tether_mesh.size = Vector3(1.0, 0.08, 0.14)
	_tether_beam = _make_emissive_node(tether_mesh, Color("#22D3EE"), 2.6)
	_tether_beam.visible = false
	add_child(_tether_beam)

	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 2.95
	disc_mesh.bottom_radius = 3.15
	disc_mesh.height = 0.22
	disc_mesh.radial_segments = 28
	var disc_mat := StandardMaterial3D.new()
	disc_mat.albedo_color = Color("#0F172A")
	disc_mat.metallic = 0.88
	disc_mat.roughness = 0.18
	disc_mat.emission_enabled = true
	disc_mat.emission = Color("#22D3EE")
	disc_mat.emission_energy_multiplier = 0.9
	_turntable_disc = MeshInstance3D.new()
	_turntable_disc.name = "GarageTurntable"
	_turntable_disc.mesh = disc_mesh
	_turntable_disc.material_override = disc_mat
	_turntable_disc.position = Vector3(0.0, 0.08, 0.0)
	_turntable_disc.visible = false
	add_child(_turntable_disc)


func _make_emissive_node(mesh_res: Mesh, col: Color, strength: float) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = strength
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_res
	mi.material_override = mat
	return mi


func _update_environment_and_shader(snapshot: Dictionary, pal: Dictionary) -> void:
	var weather := str(snapshot.get("weather", "clear"))
	var scroll := float(snapshot.get("road_scroll_m", 0.0))
	var high_fx := graphics_quality != "low"

	_env.glow_enabled = high_fx
	_env_director.update_environment(
		snapshot, _sky_mat, _env, _sun_light, graphics_quality, reduced_flash
	)

	var is_storm := weather == "neon_rain" or _env_director.get_current_biome() == "storm"
	var wet_amt := 0.92 if is_storm else (0.64 if weather == "cyber_fog" else 0.48)
	_road_mat.set_shader_parameter("road_scroll_m", scroll)
	_road_mat.set_shader_parameter("wetness", wet_amt)
	_road_mat.set_shader_parameter("lane_color", pal["lane"])
	_road_mat.set_shader_parameter("edge_color", pal["edge"])

	var sun_mat := _horizon_sun.material_override as StandardMaterial3D
	sun_mat.albedo_color = Color(pal["lane"]).lightened(0.15)
	_horizon_sun.visible = _env_director.get_current_biome() != "storm"


func _update_camera(snapshot: Dictionary) -> void:
	if bool(snapshot.get("garage_preview", false)):
		_camera.fov = 52.0
		_camera.look_at_from_position(Vector3(3.8, 2.05, 4.35), Vector3(0.0, 0.72, 0.0), Vector3.UP)
		_camera.rotation.z = 0.0
		return
	var player: Dictionary = snapshot.get("player", {})
	var px := float(player.get("x_m", 0.0))
	var speed_kmh := float(snapshot.get("speed_kmh", 100.0))
	var target_fov := clampf(70.0 + (speed_kmh - 90.0) * 0.09, 68.0, 84.0)
	_camera.fov = target_fov

	var trauma := float(snapshot.get("camera_trauma", 0.0))
	var shake := Vector3.ZERO
	if not reduced_shake and trauma > 0.01:
		var amp := trauma * trauma * 0.42
		shake = Vector3(sin(_shake_phase * 7.3) * amp, cos(_shake_phase * 5.9) * amp * 0.7, 0.0)

	var cam_pos := Vector3(px * 0.52, 3.25, 6.75) + shake
	_camera.look_at_from_position(cam_pos, Vector3(px * 0.70, 1.05, -24.0), Vector3.UP)
	var heading := float(player.get("heading_rad", 0.0))
	_camera.rotation.z = 0.0 if reduced_shake else clampf(-heading * 0.18, -0.06, 0.06)


func _update_streetlamps(snapshot: Dictionary, pal: Dictionary) -> void:
	var visible_lamps := graphics_quality != "low"
	var scroll := fmod(float(snapshot.get("road_scroll_m", 0.0)), LAMP_SPACING_M)
	for item in _lamps:
		var root: Node3D = item["root"]
		var light_node: OmniLight3D = item["light"]
		var idx: int = int(item["index"])
		root.visible = visible_lamps
		if visible_lamps:
			var world_z := 12.0 - (float(idx) * LAMP_SPACING_M - scroll)
			root.position = Vector3(0.0, 0.0, world_z)
		if light_node != null:
			light_node.visible = graphics_quality == "high"
			light_node.light_color = Color(pal["edge"]).lerp(Color.WHITE, 0.45)


func _update_boss_and_hazards(snapshot: Dictionary, pal: Dictionary) -> void:
	var boss_on := bool(snapshot.get("boss_enabled", false))
	var boss_root: Node3D = _boss_rig["root"]
	boss_root.visible = boss_on
	for hl in _hazard_lanes:
		hl.visible = false
	for bm in _boss_beams:
		bm.visible = false
	_boss_lock_reticle.visible = false
	if not boss_on:
		return

	var rotors: Array[Node3D] = _boss_rig["rotors"]
	for rot_node in rotors:
		rot_node.rotation.y += 0.28

	var phase := str(snapshot.get("boss_phase", "idle"))
	if phase == "idle":
		return
	var lanes: Array = snapshot.get("boss_lanes", [])
	var haz_col: Color = pal["hazard"]
	var alpha := 0.22 if (phase == "warn" or reduced_flash) else 0.62
	for idx in range(mini(lanes.size(), _hazard_lanes.size())):
		var lane_idx := int(lanes[idx])
		var lane_x := RRConfig.lane_center_m(lane_idx)
		var hl := _hazard_lanes[idx]
		hl.visible = true
		hl.position = Vector3(lane_x, 0.04, -68.0)
		var mat := hl.material_override as StandardMaterial3D
		mat.albedo_color = Color(haz_col, alpha)
		mat.emission = haz_col
		if phase == "strike" and not reduced_flash:
			var bm := _boss_beams[idx]
			bm.visible = true
			bm.position = Vector3(lane_x, 1.35, -68.0)
			var bmat := bm.material_override as StandardMaterial3D
			bmat.albedo_color = haz_col
			bmat.emission = haz_col
	if phase == "warn" and not lanes.is_empty():
		var lock_x := RRConfig.lane_center_m(int(lanes[0]))
		_boss_lock_reticle.visible = true
		_boss_lock_reticle.position = Vector3(lock_x, 0.42, -8.0)
		_boss_lock_reticle.rotation.y += 0.14


func _acquire_slalom_gate() -> Dictionary:
	for entry in _slalom_pool:
		var root: Node3D = entry["root"]
		if not root.visible:
			return entry
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#22D3EE")
	mat.emission_enabled = true
	mat.emission = Color("#22D3EE")
	mat.emission_energy_multiplier = 2.6
	var pylon := CylinderMesh.new()
	pylon.top_radius = 0.12
	pylon.bottom_radius = 0.16
	pylon.height = 3.2
	for sx in [-1.7, 1.7]:
		var pm := MeshInstance3D.new()
		pm.mesh = pylon
		pm.material_override = mat
		pm.position = Vector3(float(sx), 1.6, 0.0)
		root.add_child(pm)
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(3.6, 0.22, 0.22)
	var bar := MeshInstance3D.new()
	bar.mesh = bar_mesh
	bar.material_override = mat
	bar.position = Vector3(0.0, 3.2, 0.0)
	root.add_child(bar)
	add_child(root)
	var gate := {"root": root, "mat": mat}
	_slalom_pool.append(gate)
	return gate


func _update_slalom_gates(snapshot: Dictionary) -> void:
	for g in _slalom_pool:
		(g["root"] as Node3D).visible = false
	var gates: Array = snapshot.get("slalom_gates", [])
	for g_data in gates:
		var z_m := float(g_data.get("z_m", 0.0))
		if z_m < -10.0 or z_m > RRConfig.SPAWN_AHEAD_M:
			continue
		var rig := _acquire_slalom_gate()
		var root: Node3D = rig["root"]
		root.visible = true
		root.position = Vector3(float(g_data.get("x_m", 0.0)), 0.0, -z_m)
		var passed := bool(g_data.get("passed", false))
		var col := RRConfig.COL_EMERALD if passed else RRConfig.COL_CYAN
		var gmat: StandardMaterial3D = rig["mat"]
		gmat.albedo_color = col
		gmat.emission = col


func _update_pickups(snapshot: Dictionary) -> void:
	var items: Array = snapshot.get("pickups", [])
	for mi in _pickup_pool:
		mi.visible = false

	var used := 0
	for p in items:
		var z_m := float(p.get("z_m", 0.0))
		if z_m < -8.0 or z_m > RRConfig.SPAWN_AHEAD_M:
			continue
		if used >= _pickup_pool.size():
			var node := _make_emissive_node(_pickup_mesh, RRConfig.COL_GOLD, 2.2)
			add_child(node)
			_pickup_pool.append(node)
		var mi := _pickup_pool[used]
		used += 1
		mi.visible = true
		mi.position = Vector3(float(p.get("x_m", 0.0)), 0.75 + sin(_shake_phase + z_m) * 0.14, -z_m)
		var is_coin := str(p.get("kind", "coin")) == "coin"
		var mat := mi.material_override as StandardMaterial3D
		var col := RRConfig.COL_GOLD if is_coin else RRConfig.COL_CYAN
		mat.albedo_color = col
		mat.emission = col


func _acquire_traffic_rig(archetype: String, color: Color) -> Dictionary:
	var key := archetype if archetype != "" else "sedan"
	if not _traffic_pools.has(key):
		_traffic_pools[key] = []
	var bucket: Array = _traffic_pools[key]
	for entry in bucket:
		var root: Node3D = entry["root"]
		if not root.visible:
			var pmat: StandardMaterial3D = entry["paint_mat"]
			pmat.albedo_color = color
			return entry
	var fresh := RRVehicleFactory3D.build_vehicle(key, color)
	add_child(fresh["root"])
	bucket.append(fresh)
	return fresh


func _apply_rig_fx(rig: Dictionary, scroll_m: float, wheel_scale: float, high_fx: bool) -> void:
	var wheels: Array[Node3D] = rig["wheels"]
	var spin := -(scroll_m * wheel_scale) / RRVehicleFactory3D.WHEEL_RADIUS_CAR
	for w in wheels:
		w.rotation.x = spin
	var cones: Array[MeshInstance3D] = rig["head_cones"]
	for c in cones:
		c.visible = high_fx
	var spot: SpotLight3D = rig.get("spotlight", null)
	if spot != null:
		spot.visible = graphics_quality == "high"
	var uglow: MeshInstance3D = rig.get("underglow", null)
	if uglow != null:
		uglow.visible = high_fx


func _update_vehicles(snapshot: Dictionary, pal: Dictionary) -> void:
	for key in _traffic_pools.keys():
		var bucket: Array = _traffic_pools[key]
		for entry in bucket:
			var node: Node3D = entry["root"]
			node.visible = false

	var scroll := float(snapshot.get("road_scroll_m", 0.0))
	var high_fx := graphics_quality != "low"

	var ghost: Dictionary = snapshot.get("ghost", {})
	var ghost_root: Node3D = _ghost_rig["root"]
	ghost_root.visible = false
	if not ghost.is_empty():
		var gz := float(ghost.get("z_m", 0.0))
		if gz > -12.0 and gz < RRConfig.SPAWN_AHEAD_M:
			ghost_root.visible = true
			ghost_root.position = Vector3(float(ghost.get("x_m", 0.0)), 0.0, -gz)
			ghost_root.rotation = Vector3(0.0, -float(ghost.get("heading_rad", 0.0)), 0.0)
			_apply_rig_fx(_ghost_rig, scroll, 1.0, false)

	var traffic: Array = snapshot.get("traffic", [])
	for obs in traffic:
		var z_m := float(obs.get("z_m", 0.0))
		if z_m > RRConfig.SPAWN_AHEAD_M or z_m < -14.0:
			continue
		var kind := str(obs.get("archetype", "sedan"))
		var col := Color(str(obs.get("color", "#F8FAFC")))
		var rig := _acquire_traffic_rig(kind, col)
		var root: Node3D = rig["root"]
		root.visible = true
		root.position = Vector3(float(obs.get("x_m", 0.0)), 0.0, -z_m)
		root.rotation = Vector3(0.0, -float(obs.get("heading_rad", 0.0)), 0.0)
		_apply_rig_fx(rig, scroll, 0.55, high_fx)

	var player: Dictionary = snapshot.get("player", {})
	var hero_root: Node3D = _hero_rig["root"]
	hero_root.visible = not player.is_empty()
	_shield_ring.visible = false
	var garage_on := bool(snapshot.get("garage_preview", false))
	_turntable_disc.visible = garage_on
	if garage_on:
		_garage_spin_rad += 0.035
		hero_root.visible = true
		hero_root.position = Vector3(0.0, 0.20, 0.0)
		hero_root.rotation = Vector3(0.0, _garage_spin_rad, 0.0)
		var gcol := Color(str(snapshot.get("garage_color", "#FF3B30")))
		(_hero_rig["paint_mat"] as StandardMaterial3D).albedo_color = gcol
		(_hero_rig["under_mat"] as StandardMaterial3D).emission = gcol.lerp(Color("#22D3EE"), 0.5)
		_apply_rig_fx(_hero_rig, 0.0, 0.0, true)
		_fx_director.update_trails(0.0, scroll, 0.0, pal["edge"], false)
		return

	if not player.is_empty():
		var px := float(player.get("x_m", 0.0))
		var escort_data: Dictionary = snapshot.get("escort", {})
		var escort_root: Node3D = _escort_rig["root"]
		escort_root.visible = not escort_data.is_empty()
		_tether_beam.visible = not escort_data.is_empty() and high_fx
		if escort_root.visible:
			var ex := float(escort_data.get("x_m", -px))
			var ez := float(escort_data.get("z_m", 1.6))
			escort_root.position = Vector3(ex, 0.0, -ez)
			escort_root.rotation = Vector3(0.0, -float(escort_data.get("heading_rad", 0.0)), 0.0)
			_apply_rig_fx(_escort_rig, scroll, 1.0, high_fx)
			_tether_beam.position = Vector3((px + ex) * 0.5, 0.45, -ez * 0.5)
			_tether_beam.scale = Vector3(maxf(0.4, absf(px - ex)), 1.0, 1.0)
		var heading := float(player.get("heading_rad", 0.0))
		var speed_kmh := float(snapshot.get("speed_kmh", 100.0))
		var boosting := bool(snapshot.get("boosting", false)) or (speed_kmh - _prev_speed_kmh) > 1.2
		var target_roll := clampf(-heading * 1.1, -MAX_ROLL_RAD, MAX_ROLL_RAD)
		var target_pitch := BOOST_PITCH_RAD if boosting else clampf(
			-(speed_kmh - _prev_speed_kmh) * 0.02, -0.04, 0.04
		)
		_prev_speed_kmh = speed_kmh

		var dt_spring := clampf(float(snapshot.get("dt", 1.0 / 60.0)), 0.004, 0.05)
		var roll_acc := (target_roll - _hero_roll) * SPRING_STIFFNESS - _hero_roll_vel * SPRING_DAMPING
		_hero_roll_vel += roll_acc * dt_spring
		_hero_roll = clampf(_hero_roll + _hero_roll_vel * dt_spring, -MAX_ROLL_RAD, MAX_ROLL_RAD)

		var pitch_acc := (
			(target_pitch - _hero_pitch) * SPRING_STIFFNESS - _hero_pitch_vel * SPRING_DAMPING
		)
		_hero_pitch_vel += pitch_acc * dt_spring
		_hero_pitch = clampf(
			_hero_pitch + _hero_pitch_vel * dt_spring, BOOST_PITCH_RAD, absf(BOOST_PITCH_RAD)
		)

		var hero_hex := str(player.get("color", "#FF3B30"))
		var hcol: Color = pal["hero"] if colorblind_palette != "default" else Color(hero_hex)
		hero_root.position = Vector3(px, 0.0, 0.0)
		hero_root.rotation = Vector3(_hero_pitch, -heading, _hero_roll)
		var pmat: StandardMaterial3D = _hero_rig["paint_mat"]
		pmat.albedo_color = hcol
		var bmat: StandardMaterial3D = _hero_rig["brake_mat"]
		bmat.emission_energy_multiplier = 4.5 if speed_kmh < 90.0 else 2.2
		_apply_rig_fx(_hero_rig, scroll, 1.0, high_fx)
		_fx_director.update_trails(px, scroll, speed_kmh, pal["edge"], high_fx)

		if int(snapshot.get("shield_charges", 0)) > 0:
			_shield_ring.visible = true
			_shield_ring.position = Vector3(px, 0.25, 0.0)
	else:
		_fx_director.update_trails(0.0, scroll, 0.0, pal["edge"], false)

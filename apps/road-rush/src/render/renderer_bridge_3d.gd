class_name RRRendererBridge3D
extends Node3D

const WET_ASPHALT_SHADER := preload("res://src/render/shaders/wet_asphalt.gdshader")
const ROAD_LEN_M := 200.0
const LAMP_SPACING_M := 24.0
const LAMP_COUNT := 8

var reduced_shake: bool = false
var reduced_flash: bool = false
var graphics_quality: String = "high"
var colorblind_palette: String = "default"

var _world_env: WorldEnvironment
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _camera: Camera3D
var _sun_light: DirectionalLight3D
var _road_mat: ShaderMaterial
var _horizon_sun: MeshInstance3D
var _boss_hull: MeshInstance3D
var _hazard_lanes: Array[MeshInstance3D] = []

var _lamps: Array[Dictionary] = []
var _vehicle_pool: Array[MeshInstance3D] = []
var _pickup_pool: Array[MeshInstance3D] = []
var _hero_root: Node3D
var _hero_node: MeshInstance3D
var _hero_cabin: MeshInstance3D
var _hero_tail_l: MeshInstance3D
var _hero_tail_r: MeshInstance3D
var _shield_ring: MeshInstance3D
var _ghost_node: MeshInstance3D

var _vehicle_box: BoxMesh
var _cabin_box: BoxMesh
var _pickup_mesh: SphereMesh
var _shake_phase: float = 0.0


func _init() -> void:
	_setup_environment()
	_setup_camera_and_lights()
	_setup_highway_geometry()
	_setup_hero_and_pools()


func render_snapshot(snapshot: Dictionary) -> void:
	_shake_phase += 0.41
	var pal := _palette_colors()
	_update_environment_and_shader(snapshot, pal)
	_update_camera(snapshot)
	_update_streetlamps(snapshot, pal)
	_update_boss_and_hazards(snapshot, pal)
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

	# Boss Juggernaut horizon hull + hazard lane ribbons.
	var boss_mesh := BoxMesh.new()
	boss_mesh.size = Vector3(11.5, 2.8, 5.2)
	var boss_mat := StandardMaterial3D.new()
	boss_mat.albedo_color = Color("#2E1065")
	boss_mat.metallic = 0.75
	boss_mat.roughness = 0.28
	boss_mat.emission_enabled = true
	boss_mat.emission = Color("#E11D8F")
	boss_mat.emission_energy_multiplier = 1.4
	_boss_hull = MeshInstance3D.new()
	_boss_hull.mesh = boss_mesh
	_boss_hull.material_override = boss_mat
	_boss_hull.position = Vector3(0.0, 3.6, -(RRConfig.SPAWN_AHEAD_M * 0.96))
	_boss_hull.visible = false
	add_child(_boss_hull)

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


func _setup_hero_and_pools() -> void:
	_vehicle_box = BoxMesh.new()
	_vehicle_box.size = Vector3(1.0, 1.0, 1.0)
	_cabin_box = BoxMesh.new()
	_cabin_box.size = Vector3(1.0, 1.0, 1.0)
	_pickup_mesh = SphereMesh.new()
	_pickup_mesh.radius = 0.55
	_pickup_mesh.height = 1.1

	_hero_root = Node3D.new()
	_hero_root.name = "HeroVehicleRoot"
	add_child(_hero_root)

	_hero_node = _make_box_node(Color("#FF3B30"), 0.72, 0.18, 0.5)
	_hero_node.position = Vector3(0.0, 0.44, 0.0)
	_hero_root.add_child(_hero_node)

	_hero_cabin = _make_box_node(Color("#0F172A"), 0.15, 0.08, 0.2)
	_hero_cabin.position = Vector3(0.0, 0.92, -0.15)
	_hero_cabin.scale = Vector3(1.26, 0.46, 1.95)
	_hero_root.add_child(_hero_cabin)

	var tail_mesh := BoxMesh.new()
	tail_mesh.size = Vector3(0.42, 0.12, 0.08)
	for idx in range(2):
		var tm := _make_emissive_node(tail_mesh, Color("#FF2A4B"), 3.2)
		tm.position = Vector3(-0.56 if idx == 0 else 0.56, 0.56, 2.06)
		_hero_root.add_child(tm)
		if idx == 0:
			_hero_tail_l = tm
		else:
			_hero_tail_r = tm

	var torus := TorusMesh.new()
	torus.inner_radius = 2.05
	torus.outer_radius = 2.28
	_shield_ring = _make_emissive_node(torus, Color("#22D3EE"), 2.4)
	_shield_ring.visible = false
	add_child(_shield_ring)

	_ghost_node = _make_box_node(Color(0.13, 0.83, 0.93, 0.35), 0.2, 0.3, 1.1)
	var ghost_mat := _ghost_node.material_override as StandardMaterial3D
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_node.visible = false
	add_child(_ghost_node)


func _make_box_node(
	col: Color,
	metallic: float,
	roughness: float,
	emission_strength: float,
) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.metallic = metallic
	mat.roughness = roughness
	mat.emission_enabled = emission_strength > 0.0
	mat.emission = col
	mat.emission_energy_multiplier = emission_strength
	var mi := MeshInstance3D.new()
	mi.mesh = _vehicle_box
	mi.material_override = mat
	return mi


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
	_env.fog_density = (
		0.015 if weather == "cyber_fog" else (0.011 if weather == "neon_rain" else 0.0072)
	)
	_env.fog_light_color = Color("#2C1154") if weather == "cyber_fog" else Color("#120A2A")

	var wet_amt := 0.88 if weather == "neon_rain" else (0.62 if weather == "cyber_fog" else 0.45)
	_road_mat.set_shader_parameter("road_scroll_m", scroll)
	_road_mat.set_shader_parameter("wetness", wet_amt)
	_road_mat.set_shader_parameter("lane_color", pal["lane"])
	_road_mat.set_shader_parameter("edge_color", pal["edge"])

	var sun_mat := _horizon_sun.material_override as StandardMaterial3D
	sun_mat.albedo_color = Color(pal["lane"]).lightened(0.15)


func _update_camera(snapshot: Dictionary) -> void:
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
	_boss_hull.visible = boss_on
	for hl in _hazard_lanes:
		hl.visible = false
	if not boss_on:
		return

	var phase := str(snapshot.get("boss_phase", "idle"))
	if phase == "idle":
		return
	var lanes: Array = snapshot.get("boss_lanes", [])
	var haz_col: Color = pal["hazard"]
	var alpha := 0.22 if (phase == "warn" or reduced_flash) else 0.58
	for idx in range(mini(lanes.size(), _hazard_lanes.size())):
		var lane_idx := int(lanes[idx])
		var hl := _hazard_lanes[idx]
		hl.visible = true
		hl.position = Vector3(RRConfig.lane_center_m(lane_idx), 0.04, -68.0)
		var mat := hl.material_override as StandardMaterial3D
		mat.albedo_color = Color(haz_col, alpha)
		mat.emission = haz_col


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


func _update_vehicles(snapshot: Dictionary, pal: Dictionary) -> void:
	for mi in _vehicle_pool:
		mi.visible = false

	var ghost: Dictionary = snapshot.get("ghost", {})
	_ghost_node.visible = false
	if not ghost.is_empty():
		var gz := float(ghost.get("z_m", 0.0))
		if gz > -12.0 and gz < RRConfig.SPAWN_AHEAD_M:
			_ghost_node.visible = true
			_ghost_node.position = Vector3(float(ghost.get("x_m", 0.0)), 0.55, -gz)
			_ghost_node.scale = Vector3(1.85, 0.85, 4.2)
			_ghost_node.rotation = Vector3(0.0, -float(ghost.get("heading_rad", 0.0)), 0.0)

	var traffic: Array = snapshot.get("traffic", [])
	var used := 0
	for obs in traffic:
		var z_m := float(obs.get("z_m", 0.0))
		if z_m > RRConfig.SPAWN_AHEAD_M or z_m < -14.0:
			continue
		if used >= _vehicle_pool.size():
			var box_node := _make_box_node(Color.WHITE, 0.65, 0.24, 0.35)
			add_child(box_node)
			_vehicle_pool.append(box_node)
		var mi := _vehicle_pool[used]
		used += 1
		var w_m := float(obs.get("width_m", 1.85))
		var l_m := float(obs.get("length_m", 4.2))
		var h_m := 2.4 if l_m > 7.0 else (1.15 if w_m < 1.2 else 1.28)
		var col := Color(str(obs.get("color", "#F8FAFC")))
		mi.visible = true
		mi.position = Vector3(float(obs.get("x_m", 0.0)), h_m * 0.5, -z_m)
		mi.scale = Vector3(w_m, h_m, l_m)
		mi.rotation = Vector3(0.0, -float(obs.get("heading_rad", 0.0)), 0.0)
		var mat := mi.material_override as StandardMaterial3D
		mat.albedo_color = col
		mat.emission = col

	var player: Dictionary = snapshot.get("player", {})
	_hero_root.visible = not player.is_empty()
	_shield_ring.visible = false
	if not player.is_empty():
		var px := float(player.get("x_m", 0.0))
		var hw := float(player.get("width_m", 1.85))
		var hl := float(player.get("length_m", 4.2))
		var hero_hex := str(player.get("color", "#FF3B30"))
		var hcol: Color = pal["hero"] if colorblind_palette != "default" else Color(hero_hex)
		_hero_root.position = Vector3(px, 0.0, 0.0)
		_hero_root.rotation = Vector3(0.0, -float(player.get("heading_rad", 0.0)), 0.0)
		_hero_node.scale = Vector3(hw, 0.68, hl)
		var hmat := _hero_node.material_override as StandardMaterial3D
		hmat.albedo_color = hcol
		hmat.emission = hcol
		_hero_tail_l.visible = graphics_quality != "low"
		_hero_tail_r.visible = graphics_quality != "low"

		if int(snapshot.get("shield_charges", 0)) > 0:
			_shield_ring.visible = true
			_shield_ring.position = Vector3(px, 0.25, 0.0)

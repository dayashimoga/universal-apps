class_name RRVehicleFactory3D
extends RefCounted

const WHEEL_RADIUS_CAR := 0.34
const WHEEL_RADIUS_MOTO := 0.36
const WHEEL_RADIUS_HEAVY := 0.44


static func build_vehicle(archetype: String, base_col: Color) -> Dictionary:
	var root := Node3D.new()
	root.name = "Veh_%s" % archetype

	var paint_mat := StandardMaterial3D.new()
	paint_mat.albedo_color = base_col
	paint_mat.metallic = 0.72
	paint_mat.roughness = 0.20

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color("#08101E")
	glass_mat.metallic = 0.92
	glass_mat.roughness = 0.08

	var dark_trim_mat := StandardMaterial3D.new()
	dark_trim_mat.albedo_color = Color("#161B26")
	dark_trim_mat.metallic = 0.45
	dark_trim_mat.roughness = 0.55

	var chrome_mat := StandardMaterial3D.new()
	chrome_mat.albedo_color = Color("#CBD5E1")
	chrome_mat.metallic = 0.90
	chrome_mat.roughness = 0.22

	var brake_mat := StandardMaterial3D.new()
	brake_mat.albedo_color = Color("#FF2244")
	brake_mat.emission_enabled = true
	brake_mat.emission = Color("#FF2244")
	brake_mat.emission_energy_multiplier = 2.6

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color("#E0F7FF")
	head_mat.emission_enabled = true
	head_mat.emission = Color("#BAE6FD")
	head_mat.emission_energy_multiplier = 3.0

	var cone_mat := StandardMaterial3D.new()
	cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cone_mat.no_depth_test = false
	cone_mat.albedo_color = Color(0.68, 0.92, 1.0, 0.14)

	var under_col := base_col.lerp(Color("#22D3EE"), 0.55)
	var under_mat := StandardMaterial3D.new()
	under_mat.albedo_color = under_col
	under_mat.emission_enabled = true
	under_mat.emission = under_col
	under_mat.emission_energy_multiplier = 2.1

	var mats := {
		"paint": paint_mat,
		"glass": glass_mat,
		"trim": dark_trim_mat,
		"chrome": chrome_mat,
		"brake": brake_mat,
		"head": head_mat,
		"cone": cone_mat,
		"under": under_mat,
	}

	var wheels: Array[Node3D] = []
	var head_cones: Array[MeshInstance3D] = []
	var spotlight: SpotLight3D = null
	var underglow: MeshInstance3D = null
	var rotors: Array[Node3D] = []

	match archetype:
		"hero":
			_assemble_hero_supercar(root, mats, wheels, head_cones)
			underglow = _add_underglow(root, under_mat, 1.48, 3.35)
			spotlight = _add_hero_spotlight(root)
		"coupe":
			_assemble_coupe(root, mats, wheels, head_cones)
		"truck":
			_assemble_semi_truck(root, mats, wheels, head_cones)
		"bus":
			_assemble_bus(root, mats, wheels, head_cones)
		"moto":
			_assemble_motorcycle(root, mats, wheels, head_cones)
			underglow = _add_underglow(root, under_mat, 0.44, 1.45)
		"boss":
			_assemble_boss_juggernaut(root, mats, rotors)
		_:
			_assemble_sedan(root, mats, wheels, head_cones)

	return {
		"root": root,
		"archetype": archetype,
		"paint_mat": paint_mat,
		"brake_mat": brake_mat,
		"under_mat": under_mat,
		"underglow": underglow,
		"head_cones": head_cones,
		"spotlight": spotlight,
		"wheels": wheels,
		"rotors": rotors,
	}


static func _box(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _add_wheel_axle(
	parent: Node3D,
	z_pos: float,
	half_track: float,
	radius: float,
	tire_width: float,
	mats: Dictionary,
	wheels: Array[Node3D],
) -> void:
	var tire_mesh := CylinderMesh.new()
	tire_mesh.top_radius = radius
	tire_mesh.bottom_radius = radius
	tire_mesh.height = tire_width
	tire_mesh.radial_segments = 14

	var rim_mesh := BoxMesh.new()
	rim_mesh.size = Vector3(tire_width + 0.02, radius * 1.15, radius * 0.28)
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = radius * 0.56
	hub_mesh.bottom_radius = radius * 0.56
	hub_mesh.height = tire_width + 0.015
	hub_mesh.radial_segments = 10

	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side * half_track, radius, z_pos)
		var tire := MeshInstance3D.new()
		tire.mesh = tire_mesh
		tire.material_override = mats["trim"]
		tire.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		pivot.add_child(tire)

		var hub := MeshInstance3D.new()
		hub.mesh = hub_mesh
		hub.material_override = mats["chrome"]
		hub.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		pivot.add_child(hub)

		var spoke := MeshInstance3D.new()
		spoke.mesh = rim_mesh
		spoke.material_override = mats["paint"]
		pivot.add_child(spoke)

		parent.add_child(pivot)
		wheels.append(pivot)


static func _add_headlights(
	parent: Node3D,
	half_x: float,
	y_pos: float,
	front_z: float,
	cone_len: float,
	mats: Dictionary,
	cones: Array[MeshInstance3D],
) -> void:
	var lens_size := Vector3(0.32, 0.12, 0.08)
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.09
	cone_mesh.bottom_radius = 0.65
	cone_mesh.height = cone_len
	cone_mesh.radial_segments = 10

	var offsets := [0.0] if half_x < 0.05 else [-half_x, half_x]
	for ox in offsets:
		_box(parent, lens_size, Vector3(ox, y_pos, front_z), mats["head"])
		var cone := MeshInstance3D.new()
		cone.mesh = cone_mesh
		cone.material_override = mats["cone"]
		cone.position = Vector3(ox, y_pos - 0.08, front_z - cone_len * 0.5)
		cone.rotation_degrees = Vector3(-92.0, 0.0, 0.0)
		parent.add_child(cone)
		cones.append(cone)


static func _add_underglow(
	parent: Node3D,
	mat: Material,
	width: float,
	length: float,
) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2(width, length)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.06, 0.0)
	parent.add_child(mi)
	return mi


static func _add_hero_spotlight(parent: Node3D) -> SpotLight3D:
	var spot := SpotLight3D.new()
	spot.name = "HeroHeadlightSpot"
	spot.light_color = Color("#E0F7FF")
	spot.light_energy = 4.2
	spot.spot_range = 38.0
	spot.spot_angle = 32.0
	spot.spot_attenuation = 1.2
	spot.position = Vector3(0.0, 0.58, -2.05)
	spot.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
	parent.add_child(spot)
	return spot


static func _assemble_hero_supercar(
	root: Node3D,
	mats: Dictionary,
	wheels: Array[Node3D],
	cones: Array[MeshInstance3D],
) -> void:
	# Lower aero chassis + front carbon splitter + wheel arch fenders.
	_box(root, Vector3(1.86, 0.14, 4.26), Vector3(0.0, 0.19, 0.02), mats["trim"])
	_box(root, Vector3(1.82, 0.36, 4.10), Vector3(0.0, 0.42, 0.0), mats["paint"])
	_box(
		root, Vector3(1.62, 0.22, 1.48), Vector3(0.0, 0.54, -1.25),
		mats["paint"], Vector3(7.0, 0.0, 0.0)
	)
	# Fastback cockpit + sloped windshield + louvers.
	_box(root, Vector3(1.36, 0.36, 1.85), Vector3(0.0, 0.78, 0.05), mats["glass"])
	_box(
		root, Vector3(1.24, 0.20, 0.88), Vector3(0.0, 0.72, -0.78),
		mats["glass"], Vector3(24.0, 0.0, 0.0)
	)
	_box(
		root, Vector3(1.32, 0.24, 1.05), Vector3(0.0, 0.68, 1.10),
		mats["paint"], Vector3(-11.0, 0.0, 0.0)
	)
	# Twin-pylon rear GT wing spoiler + diffuser + wrap taillight bar.
	_box(
		root, Vector3(1.78, 0.06, 0.34), Vector3(0.0, 1.02, 1.88),
		mats["paint"], Vector3(5.0, 0.0, 0.0)
	)
	_box(root, Vector3(0.08, 0.32, 0.16), Vector3(-0.58, 0.84, 1.86), mats["trim"])
	_box(root, Vector3(0.08, 0.32, 0.16), Vector3(0.58, 0.84, 1.86), mats["trim"])
	_box(root, Vector3(1.64, 0.11, 0.08), Vector3(0.0, 0.56, 2.08), mats["brake"])
	_add_wheel_axle(root, -1.32, 0.86, WHEEL_RADIUS_CAR, 0.28, mats, wheels)
	_add_wheel_axle(root, 1.32, 0.88, WHEEL_RADIUS_CAR, 0.32, mats, wheels)
	_add_headlights(root, 0.66, 0.44, -2.06, 7.5, mats, cones)


static func _assemble_coupe(
	root: Node3D,
	mats: Dictionary,
	wheels: Array[Node3D],
	cones: Array[MeshInstance3D],
) -> void:
	_box(root, Vector3(1.76, 0.42, 3.88), Vector3(0.0, 0.46, 0.0), mats["paint"])
	_box(
		root, Vector3(1.58, 0.18, 1.25), Vector3(0.0, 0.58, -1.20),
		mats["paint"], Vector3(6.0, 0.0, 0.0)
	)
	_box(root, Vector3(1.36, 0.42, 1.72), Vector3(0.0, 0.86, 0.10), mats["glass"])
	_box(root, Vector3(1.52, 0.12, 0.08), Vector3(0.0, 0.54, 1.94), mats["brake"])
	_add_wheel_axle(root, -1.18, 0.84, WHEEL_RADIUS_CAR, 0.25, mats, wheels)
	_add_wheel_axle(root, 1.18, 0.84, WHEEL_RADIUS_CAR, 0.25, mats, wheels)
	_add_headlights(root, 0.62, 0.48, -1.94, 5.2, mats, cones)


static func _assemble_sedan(
	root: Node3D,
	mats: Dictionary,
	wheels: Array[Node3D],
	cones: Array[MeshInstance3D],
) -> void:
	_box(root, Vector3(1.80, 0.48, 4.08), Vector3(0.0, 0.52, 0.0), mats["paint"])
	_box(root, Vector3(1.74, 0.14, 4.14), Vector3(0.0, 0.28, 0.0), mats["trim"])
	_box(root, Vector3(1.48, 0.50, 1.96), Vector3(0.0, 0.98, 0.06), mats["glass"])
	_box(root, Vector3(1.42, 0.08, 1.18), Vector3(0.0, 1.22, 0.12), mats["paint"])
	_box(root, Vector3(0.42, 0.14, 0.08), Vector3(-0.62, 0.58, 2.04), mats["brake"])
	_box(root, Vector3(0.42, 0.14, 0.08), Vector3(0.62, 0.58, 2.04), mats["brake"])
	_add_wheel_axle(root, -1.26, 0.85, WHEEL_RADIUS_CAR, 0.24, mats, wheels)
	_add_wheel_axle(root, 1.26, 0.85, WHEEL_RADIUS_CAR, 0.24, mats, wheels)
	_add_headlights(root, 0.64, 0.52, -2.04, 4.8, mats, cones)


static func _assemble_semi_truck(
	root: Node3D,
	mats: Dictionary,
	wheels: Array[Node3D],
	cones: Array[MeshInstance3D],
) -> void:
	# Front Tractor Cab + Sleeper + Chrome Grille + Exhaust Stacks.
	_box(root, Vector3(2.05, 1.48, 2.15), Vector3(0.0, 1.14, -2.85), mats["paint"])
	_box(root, Vector3(1.94, 0.62, 0.24), Vector3(0.0, 1.44, -3.86), mats["glass"])
	_box(root, Vector3(1.44, 0.72, 0.12), Vector3(0.0, 0.74, -3.94), mats["chrome"])
	_box(root, Vector3(0.12, 2.15, 0.12), Vector3(-0.92, 1.65, -1.92), mats["chrome"])
	_box(root, Vector3(0.12, 2.15, 0.12), Vector3(0.92, 1.65, -1.92), mats["chrome"])
	# Chassis frame rail connecting tractor & long articulated cargo box trailer.
	_box(root, Vector3(1.68, 0.34, 7.80), Vector3(0.0, 0.52, 0.05), mats["trim"])
	_box(root, Vector3(2.14, 2.08, 5.45), Vector3(0.0, 1.72, 1.32), mats["chrome"])
	_box(root, Vector3(2.18, 0.18, 5.50), Vector3(0.0, 2.66, 1.32), mats["paint"])
	_box(root, Vector3(0.46, 0.18, 0.10), Vector3(-0.74, 0.78, 4.05), mats["brake"])
	_box(root, Vector3(0.46, 0.18, 0.10), Vector3(0.74, 0.78, 4.05), mats["brake"])
	_add_wheel_axle(root, -3.15, 0.96, WHEEL_RADIUS_HEAVY, 0.34, mats, wheels)
	_add_wheel_axle(root, 1.95, 0.96, WHEEL_RADIUS_HEAVY, 0.36, mats, wheels)
	_add_wheel_axle(root, 3.25, 0.96, WHEEL_RADIUS_HEAVY, 0.36, mats, wheels)
	_add_headlights(root, 0.78, 0.64, -3.96, 6.2, mats, cones)


static func _assemble_bus(
	root: Node3D,
	mats: Dictionary,
	wheels: Array[Node3D],
	cones: Array[MeshInstance3D],
) -> void:
	_box(root, Vector3(2.18, 2.05, 8.92), Vector3(0.0, 1.44, 0.0), mats["paint"])
	_box(root, Vector3(2.22, 0.76, 7.60), Vector3(0.0, 1.78, -0.25), mats["glass"])
	_box(root, Vector3(1.48, 0.24, 1.35), Vector3(0.0, 2.58, -1.6), mats["chrome"])
	_box(root, Vector3(1.48, 0.24, 1.35), Vector3(0.0, 2.58, 1.8), mats["chrome"])
	_box(root, Vector3(2.16, 0.28, 8.96), Vector3(0.0, 0.42, 0.0), mats["trim"])
	_box(root, Vector3(0.56, 0.20, 0.08), Vector3(-0.76, 0.76, 4.46), mats["brake"])
	_box(root, Vector3(0.56, 0.20, 0.08), Vector3(0.76, 0.76, 4.46), mats["brake"])
	_add_wheel_axle(root, -2.85, 0.96, WHEEL_RADIUS_HEAVY, 0.34, mats, wheels)
	_add_wheel_axle(root, 2.85, 0.96, WHEEL_RADIUS_HEAVY, 0.34, mats, wheels)
	_add_headlights(root, 0.78, 0.68, -4.46, 6.0, mats, cones)


static func _assemble_motorcycle(
	root: Node3D,
	mats: Dictionary,
	wheels: Array[Node3D],
	cones: Array[MeshInstance3D],
) -> void:
	_box(root, Vector3(0.46, 0.48, 1.48), Vector3(0.0, 0.58, -0.05), mats["paint"])
	_box(
		root, Vector3(0.42, 0.34, 0.68), Vector3(0.0, 0.88, -0.42),
		mats["glass"], Vector3(28.0, 0.0, 0.0)
	)
	_box(root, Vector3(0.76, 0.08, 0.12), Vector3(0.0, 0.94, -0.52), mats["chrome"])
	_box(root, Vector3(0.24, 0.12, 0.08), Vector3(0.0, 0.72, 0.88), mats["brake"])
	# Inline centered front and rear superbike wheels.
	var tire_mesh := CylinderMesh.new()
	tire_mesh.top_radius = WHEEL_RADIUS_MOTO
	tire_mesh.bottom_radius = WHEEL_RADIUS_MOTO
	tire_mesh.height = 0.20
	tire_mesh.radial_segments = 14
	var spoke_mesh := BoxMesh.new()
	spoke_mesh.size = Vector3(0.22, WHEEL_RADIUS_MOTO * 1.1, 0.08)
	for wz in [-0.74, 0.74]:
		var wp := Node3D.new()
		wp.position = Vector3(0.0, WHEEL_RADIUS_MOTO, wz)
		var tire := MeshInstance3D.new()
		tire.mesh = tire_mesh
		tire.material_override = mats["trim"]
		tire.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		wp.add_child(tire)
		var sp := MeshInstance3D.new()
		sp.mesh = spoke_mesh
		sp.material_override = mats["paint"]
		wp.add_child(sp)
		root.add_child(wp)
		wheels.append(wp)
	_add_headlights(root, 0.0, 0.68, -0.96, 5.8, mats, cones)


static func _assemble_boss_juggernaut(
	root: Node3D,
	mats: Dictionary,
	rotors: Array[Node3D],
) -> void:
	# Armored twin-sponson Boss Juggernaut hover gunship with spinning VTOL rotors.
	_box(root, Vector3(4.20, 1.45, 5.20), Vector3(0.0, 0.0, 0.0), mats["trim"])
	_box(root, Vector3(11.4, 0.72, 2.85), Vector3(0.0, 0.12, 0.20), mats["paint"])
	_box(root, Vector3(2.85, 0.58, 1.85), Vector3(0.0, 0.62, -1.65), mats["glass"])
	_box(root, Vector3(0.75, 0.36, 0.30), Vector3(-2.45, -0.35, 2.35), mats["brake"])
	_box(root, Vector3(0.75, 0.36, 0.30), Vector3(2.45, -0.35, 2.35), mats["brake"])
	for sx in [-4.55, 4.55]:
		var pivot := Node3D.new()
		pivot.position = Vector3(sx, 0.65, 0.20)
		_box(pivot, Vector3(2.45, 0.08, 0.28), Vector3.ZERO, mats["head"])
		_box(pivot, Vector3(0.28, 0.08, 2.45), Vector3.ZERO, mats["head"])
		root.add_child(pivot)
		rotors.append(pivot)

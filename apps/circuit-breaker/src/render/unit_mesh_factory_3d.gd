class_name CBUnitMeshFactory3D
extends RefCounted
## Procedural multi-part cyber-mech (Hero) and tri-rotor Virus Drone silhouettes.


static func build_unit_rig(is_player: bool) -> Dictionary:
	var root: Node3D = Node3D.new()
	if is_player:
		return _build_hero_mech(root)
	return _build_virus_drone(root)


static func _build_hero_mech(root: Node3D) -> Dictionary:
	var armor_mat: StandardMaterial3D = _mat(Color(0.14, 0.22, 0.32), 0.78, 0.32, Color.BLACK, 0.0)
	var accent_mat: StandardMaterial3D = _mat(
		Color(0.024, 0.714, 0.831), 0.5, 0.18, Color(0.024, 0.714, 0.831), 2.4
	)
	var chassis_mat: StandardMaterial3D = _mat(Color(0.22, 0.36, 0.48), 0.82, 0.26, Color.BLACK, 0.0)

	# Armored torso block
	var torso: MeshInstance3D = MeshInstance3D.new()
	var t_box: BoxMesh = BoxMesh.new()
	t_box.size = Vector3(0.46, 0.44, 0.36)
	torso.mesh = t_box
	torso.material_override = armor_mat
	torso.position = Vector3(0.0, 0.48, 0.0)
	root.add_child(torso)

	# Dual armored legs
	for side in [-0.14, 0.14]:
		var leg: MeshInstance3D = MeshInstance3D.new()
		var l_box: BoxMesh = BoxMesh.new()
		l_box.size = Vector3(0.14, 0.30, 0.18)
		leg.mesh = l_box
		leg.material_override = chassis_mat
		leg.position = Vector3(float(side), 0.15, 0.0)
		root.add_child(leg)

	# Slanted pauldrons
	for side in [-0.30, 0.30]:
		var sh: MeshInstance3D = MeshInstance3D.new()
		var s_box: BoxMesh = BoxMesh.new()
		s_box.size = Vector3(0.16, 0.22, 0.28)
		sh.mesh = s_box
		sh.material_override = chassis_mat
		sh.position = Vector3(float(side), 0.58, 0.0)
		sh.rotation_degrees = Vector3(0.0, 0.0, -14.0 if side < 0.0 else 14.0)
		root.add_child(sh)

	# Glowing #06B6D4 visor slit
	var visor: MeshInstance3D = MeshInstance3D.new()
	var v_box: BoxMesh = BoxMesh.new()
	v_box.size = Vector3(0.32, 0.09, 0.06)
	visor.mesh = v_box
	visor.material_override = accent_mat
	visor.position = Vector3(0.0, 0.62, 0.19)
	root.add_child(visor)

	# Rotating cyan shield torus ring
	var shield_ring: MeshInstance3D = MeshInstance3D.new()
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.44
	ring_mesh.outer_radius = 0.50
	shield_ring.mesh = ring_mesh
	shield_ring.material_override = accent_mat
	shield_ring.position = Vector3(0.0, 0.38, 0.0)
	root.add_child(shield_ring)

	return {
		"root": root,
		"kind": "hero_mech",
		"spinner": shield_ring,
		"is_player": true,
	}


static func _build_virus_drone(root: Node3D) -> Dictionary:
	var hull_mat: StandardMaterial3D = _mat(Color(0.18, 0.08, 0.12), 0.72, 0.34, Color.BLACK, 0.0)
	var laser_mat: StandardMaterial3D = _mat(
		Color(0.957, 0.247, 0.369), 0.4, 0.16, Color(0.957, 0.247, 0.369), 2.8
	)

	# Hovering faceted core
	var core: MeshInstance3D = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 0.24
	sph.height = 0.40
	sph.radial_segments = 8
	sph.rings = 4
	core.mesh = sph
	core.material_override = hull_mat
	core.position = Vector3(0.0, 0.56, 0.0)
	root.add_child(core)

	# Glowing #F43F5E targeting laser lens
	var eye: MeshInstance3D = MeshInstance3D.new()
	var e_cyl: CylinderMesh = CylinderMesh.new()
	e_cyl.top_radius = 0.09
	e_cyl.bottom_radius = 0.09
	e_cyl.height = 0.12
	eye.mesh = e_cyl
	eye.material_override = laser_mat
	eye.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	eye.position = Vector3(0.0, 0.56, 0.20)
	root.add_child(eye)

	# Tri-rotor hovering frame
	var rotor_hub: Node3D = Node3D.new()
	rotor_hub.position = Vector3(0.0, 0.62, 0.0)
	for i in range(3):
		var ang: float = float(i) * TAU / 3.0
		var pod: MeshInstance3D = MeshInstance3D.new()
		var p_cyl: CylinderMesh = CylinderMesh.new()
		p_cyl.top_radius = 0.13
		p_cyl.bottom_radius = 0.13
		p_cyl.height = 0.05
		pod.mesh = p_cyl
		pod.material_override = laser_mat if i == 0 else hull_mat
		pod.position = Vector3(cos(ang) * 0.38, 0.0, sin(ang) * 0.38)
		rotor_hub.add_child(pod)
	root.add_child(rotor_hub)

	return {
		"root": root,
		"kind": "virus_drone",
		"spinner": rotor_hub,
		"is_player": false,
	}


static func _mat(
	albedo: Color,
	metallic: float,
	roughness: float,
	emission: Color,
	emission_energy: float,
) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = albedo
	m.metallic = metallic
	m.roughness = roughness
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m

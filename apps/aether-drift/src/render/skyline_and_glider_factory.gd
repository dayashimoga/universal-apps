class_name ADSkylineAndGliderFactory
extends RefCounted
## Procedural articulated cyber-glider silhouette and MultiMeshInstance3D
## lit-window parallax skyline builders (zero per-frame allocations).

const TOWERS_PER_LAYER: int = 28
const TOWER_SPACING: float = 3.2


static func build_cyber_glider(
	hull_mat: StandardMaterial3D,
	accent_mat: StandardMaterial3D,
	visor_mat: StandardMaterial3D,
) -> Node3D:
	var rig: Node3D = Node3D.new()
	rig.name = "CyberGliderRig"

	var fuselage: MeshInstance3D = MeshInstance3D.new()
	var fuse_box: BoxMesh = BoxMesh.new()
	fuse_box.size = Vector3(1.06, 0.28, 0.34)
	fuselage.mesh = fuse_box
	fuselage.material_override = hull_mat
	rig.add_child(fuselage)

	var nose: MeshInstance3D = MeshInstance3D.new()
	var nose_cone: CylinderMesh = CylinderMesh.new()
	nose_cone.top_radius = 0.02
	nose_cone.bottom_radius = 0.16
	nose_cone.height = 0.42
	nose.mesh = nose_cone
	nose.rotation_degrees.z = -90.0
	nose.position = Vector3(0.68, -0.01, 0.0)
	nose.material_override = accent_mat
	rig.add_child(nose)

	var canopy: MeshInstance3D = MeshInstance3D.new()
	var visor_sphere: SphereMesh = SphereMesh.new()
	visor_sphere.radius = 0.17
	visor_sphere.height = 0.34
	canopy.mesh = visor_sphere
	canopy.scale = Vector3(1.55, 0.65, 0.85)
	canopy.position = Vector3(0.16, 0.14, 0.0)
	canopy.material_override = visor_mat
	rig.add_child(canopy)

	var top_wing: MeshInstance3D = MeshInstance3D.new()
	var wing_box: BoxMesh = BoxMesh.new()
	wing_box.size = Vector3(0.62, 0.08, 0.88)
	top_wing.mesh = wing_box
	top_wing.position = Vector3(-0.18, 0.12, 0.0)
	top_wing.rotation_degrees.z = 12.0
	top_wing.material_override = accent_mat
	rig.add_child(top_wing)

	var lower_fin: MeshInstance3D = MeshInstance3D.new()
	var fin_box: BoxMesh = BoxMesh.new()
	fin_box.size = Vector3(0.42, 0.22, 0.08)
	lower_fin.mesh = fin_box
	lower_fin.position = Vector3(-0.28, -0.14, 0.0)
	lower_fin.rotation_degrees.z = -18.0
	lower_fin.material_override = hull_mat
	rig.add_child(lower_fin)

	var thruster: MeshInstance3D = MeshInstance3D.new()
	var thrust_cyl: CylinderMesh = CylinderMesh.new()
	thrust_cyl.top_radius = 0.11
	thrust_cyl.bottom_radius = 0.16
	thrust_cyl.height = 0.26
	thruster.mesh = thrust_cyl
	thruster.rotation_degrees.z = 90.0
	thruster.position = Vector3(-0.56, 0.0, 0.0)
	thruster.material_override = visor_mat
	rig.add_child(thruster)

	return rig


static func build_skyline_layer(layer_idx: int, mat: ShaderMaterial) -> MultiMeshInstance3D:
	var rng: ADSeededRng = ADSeededRng.new(700 + layer_idx * 97)
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "SkylineLayer_%d" % layer_idx

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.instance_count = TOWERS_PER_LAYER

	var unit_box: BoxMesh = BoxMesh.new()
	unit_box.size = Vector3(1.0, 1.0, 1.0)
	mm.mesh = unit_box

	var base_y: float = -6.2 - float(layer_idx) * 0.4
	var start_x: float = -float(TOWERS_PER_LAYER) * TOWER_SPACING * 0.4
	for i in range(TOWERS_PER_LAYER):
		var w: float = rng.next_range(1.6, 2.7) + float(layer_idx) * 0.25
		var h: float = rng.next_range(5.5, 13.5) + float(2 - layer_idx) * 2.2
		var d: float = rng.next_range(1.2, 2.0)
		var x: float = start_x + float(i) * TOWER_SPACING
		var y: float = base_y + h * 0.5
		var z_jitter: float = rng.next_range(-0.6, 0.6)
		var b: Basis = Basis.IDENTITY.scaled(Vector3(w, h, d))
		mm.set_instance_transform(i, Transform3D(b, Vector3(x, y, z_jitter)))
		mm.set_instance_custom_data(i, Color(float(i), float(layer_idx), 0.0, 1.0))

	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.position.z = -17.5 + float(layer_idx) * 4.5
	return mmi

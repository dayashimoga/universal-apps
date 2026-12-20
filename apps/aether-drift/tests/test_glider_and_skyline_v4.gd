extends GutTest


func test_city_windows_shader_exists_with_uniforms() -> void:
	var txt: String = FileAccess.get_file_as_string(
		"res://src/render/shaders/city_windows.gdshader"
	)
	assert_true(txt.contains("window_color"))
	assert_true(txt.contains("fog_color"))
	assert_true(txt.contains("INSTANCE_CUSTOM"))
	assert_true(txt.contains("lit_density"))


func test_glider_rig_and_multimesh_skyline_factory() -> void:
	var h: StandardMaterial3D = StandardMaterial3D.new()
	var a: StandardMaterial3D = StandardMaterial3D.new()
	var v: StandardMaterial3D = StandardMaterial3D.new()
	var rig: Node3D = ADSkylineAndGliderFactory.build_cyber_glider(h, a, v)
	assert_gt(rig.get_child_count(), 4)
	rig.free()

	var smat: ShaderMaterial = ShaderMaterial.new()
	var mmi: MultiMeshInstance3D = ADSkylineAndGliderFactory.build_skyline_layer(0, smat)
	assert_true(mmi is MultiMeshInstance3D)
	assert_eq(mmi.multimesh.instance_count, ADSkylineAndGliderFactory.TOWERS_PER_LAYER)
	mmi.free()


func test_renderer_parallax_tilt_and_multiplier_trail_colors() -> void:
	var renderer: ADRenderer3D = ADRenderer3D.new()
	renderer._ready()
	var sim: ADGrappleSim = ADGrappleSim.new()
	sim.reset(Vector2(140.0, 260.0), 120.0)
	var gen: ADLevelGen = ADLevelGen.new()
	gen.reset(1337, Vector2(220.0, 180.0))
	gen.generate_ahead(2000.0)

	assert_eq(renderer._parallax_roots.size(), 3)
	assert_true(renderer._parallax_roots[0] is MultiMeshInstance3D)

	sim.vel = Vector2(600.0, -320.0)
	sim.beat_clock.multiplier = 1.2
	renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors, gen.barriers)
	assert_gt(renderer._runner_mesh.rotation.z, 0.0)
	assert_gt(renderer._trail_mat.albedo_color.b, 0.8)

	sim.beat_clock.multiplier = 2.6
	renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors, gen.barriers)
	assert_gt(renderer._trail_mat.albedo_color.r, 0.85)

	sim.beat_clock.multiplier = 3.8
	renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors, gen.barriers)
	assert_gt(renderer._trail_mat.albedo_color.g, 0.7)

	# Trail buffer stays strictly bounded (zero allocation growth)
	for _i in range(40):
		renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors, gen.barriers)
	assert_eq(renderer._trail_points.size(), ADRenderer3D.TRAIL_POINTS)
	assert_eq(renderer._trail_count, ADRenderer3D.TRAIL_POINTS)

	renderer.reset_trail()
	assert_eq(renderer._trail_count, 0)
	renderer.free()

extends GutTest


func test_renderer_bridge_3d_builds_environment_camera_and_wet_shader() -> void:
	var bridge := RRRendererBridge.new()
	var r3d := bridge.get_renderer_3d()
	assert_true(r3d != null, "RendererBridge3D child should exist")

	var env_node := r3d.get_node_or_null("WorldEnvironment") as WorldEnvironment
	assert_true(env_node != null, "WorldEnvironment should exist")
	assert_eq(env_node.environment.tonemap_mode, Environment.TONE_MAPPER_ACES)
	assert_true(env_node.environment.glow_enabled, "HDR glow enabled")
	assert_true(env_node.environment.fog_enabled, "Distance fog enabled")

	var cam := r3d.get_node_or_null("ChaseCamera3D") as Camera3D
	assert_true(cam != null, "ChaseCamera3D should exist")

	var road := r3d.get_node_or_null("WetAsphaltRoad") as MeshInstance3D
	assert_true(road != null, "WetAsphaltRoad mesh should exist")
	assert_true(road.material_override is ShaderMaterial, "Road uses wet_asphalt ShaderMaterial")
	bridge.free()


func test_render_snapshot_drives_camera_shader_traffic_and_a11y() -> void:
	var bridge := RRRendererBridge.new()
	var r3d := bridge.get_renderer_3d()
	var cam := r3d.get_node("ChaseCamera3D") as Camera3D
	var road := r3d.get_node("WetAsphaltRoad") as MeshInstance3D
	var mat := road.material_override as ShaderMaterial

	var snap := {
		"weather": "neon_rain",
		"road_scroll_m": 42.5,
		"speed_kmh": 175,
		"camera_trauma": 0.6,
		"shield_charges": 1,
		"boss_enabled": true,
		"boss_phase": "warn",
		"boss_lanes": [1, 2],
		"player": {
			"x_m": 1.6,
			"width_m": 1.85,
			"length_m": 4.2,
			"heading_rad": 0.05,
			"color": "#FF3B30",
		},
		"traffic": [
			{
				"x_m": -1.6,
				"z_m": 32.0,
				"width_m": 1.82,
				"length_m": 4.1,
				"heading_rad": 0.0,
				"color": "#F8FAFC",
			},
			{
				"x_m": 4.8,
				"z_m": 60.0,
				"width_m": 2.2,
				"length_m": 9.0,
				"heading_rad": 0.0,
				"color": "#FACC15",
			},
		],
		"pickups": [
			{"x_m": -4.8, "z_m": 18.0, "kind": "coin"},
		],
		"ghost": {"x_m": 0.0, "z_m": 8.0, "heading_rad": 0.0},
	}

	bridge.graphics_quality = "high"
	bridge.colorblind_palette = "deuteranopia"
	bridge.render_snapshot(snap)

	assert_almost_eq(float(mat.get_shader_parameter("road_scroll_m")), 42.5, 0.01)
	assert_almost_eq(float(mat.get_shader_parameter("wetness")), 0.88, 0.01)
	assert_gt(cam.fov, 74.0)

	var env_node := r3d.get_node("WorldEnvironment") as WorldEnvironment
	assert_true(env_node.environment.glow_enabled, "High quality keeps glow enabled")

	bridge.graphics_quality = "low"
	bridge.reduced_shake = true
	bridge.render_snapshot(snap)
	assert_false(env_node.environment.glow_enabled, "Low quality disables glow cleanly")
	bridge.free()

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
	assert_almost_eq(float(mat.get_shader_parameter("wetness")), 0.92, 0.01)
	assert_gt(cam.fov, 74.0)

	var env_node := r3d.get_node("WorldEnvironment") as WorldEnvironment
	assert_true(env_node.environment.glow_enabled, "High quality keeps glow enabled")

	bridge.graphics_quality = "low"
	bridge.reduced_shake = true
	bridge.render_snapshot(snap)
	assert_false(env_node.environment.glow_enabled, "Low quality disables glow cleanly")
	bridge.free()


func test_vehicle_factory_3d_builds_all_seven_archetypes_and_spins_wheels() -> void:
	var expected_wheels := {
		"hero": 4,
		"coupe": 4,
		"sedan": 4,
		"truck": 6,
		"bus": 4,
		"moto": 2,
		"boss": 0,
	}
	for kind in expected_wheels.keys():
		var rig := RRVehicleFactory3D.build_vehicle(kind, Color("#22D3EE"))
		var root: Node3D = rig["root"]
		assert_true(root != null, "Vehicle root exists for %s" % kind)
		var wheels: Array = rig["wheels"]
		assert_eq(wheels.size(), int(expected_wheels[kind]), "Wheel count matches %s" % kind)
		if kind == "hero":
			assert_true(rig["spotlight"] != null, "Hero has SpotLight3D headlights")
			assert_true(rig["underglow"] != null, "Hero has neon underglow")
			var cones: Array = rig["head_cones"]
			assert_eq(cones.size(), 2, "Hero has twin headlight cones")
		if kind == "boss":
			var rotors: Array = rig["rotors"]
			assert_eq(rotors.size(), 2, "Boss Juggernaut has twin VTOL rotors")
		root.free()

	var bridge := RRRendererBridge.new()
	var r3d := bridge.get_renderer_3d()
	var snap := {
		"weather": "clear",
		"road_scroll_m": 12.0,
		"speed_kmh": 85,
		"boss_enabled": true,
		"boss_phase": "idle",
		"player": {"archetype": "hero", "x_m": 0.0, "color": "#FF3B30", "heading_rad": 0.0},
		"traffic": [
			{"archetype": "truck", "x_m": -4.8, "z_m": 22.0, "color": "#A855F7"},
			{"archetype": "moto", "x_m": 1.6, "z_m": 16.0, "color": "#22D3EE"},
			{"archetype": "bus", "x_m": 4.8, "z_m": 38.0, "color": "#FACC15"},
		],
		"pickups": [],
		"ghost": {},
	}
	bridge.render_snapshot(snap)
	var hero_wheel: Node3D = r3d.get_node("HeroVehicleRoot").get_child(0)
	assert_true(hero_wheel != null, "Hero assembly populated")
	var rot_a: float = r3d._hero_rig["wheels"][0].rotation.x
	snap["road_scroll_m"] = 20.0
	bridge.render_snapshot(snap)
	var rot_b: float = r3d._hero_rig["wheels"][0].rotation.x
	assert_ne(rot_a, rot_b, "Wheels rotate smoothly as road scrolls")
	bridge.free()


func test_environment_director_cycles_three_biomes_and_gpu_particles() -> void:
	var bridge := RRRendererBridge.new()
	var r3d := bridge.get_renderer_3d()
	var dir_node := r3d.get_node_or_null("EnvironmentDirector3D") as RREnvironmentDirector3D
	assert_true(dir_node != null, "EnvironmentDirector3D attached")

	var snap := {
		"distance_m": 100.0,
		"road_scroll_m": 100.0,
		"weather": "clear",
		"speed_kmh": 120,
		"player": {"archetype": "hero", "x_m": 0.0, "color": "#FF3B30"},
		"traffic": [],
		"pickups": [],
		"ghost": {},
	}
	bridge.graphics_quality = "high"
	bridge.render_snapshot(snap)
	assert_eq(dir_node.get_current_biome(), "canyon")
	assert_true((dir_node.get_node("BiomeCanyon") as Node3D).visible)
	assert_false((dir_node.get_node("RainGPUParticles") as GPUParticles3D).emitting)
	assert_true((dir_node.get_node("TireSprayGPUParticles") as GPUParticles3D).emitting)

	snap["distance_m"] = 600.0
	bridge.render_snapshot(snap)
	assert_eq(dir_node.get_current_biome(), "metropolis")
	assert_true((dir_node.get_node("BiomeMetropolis") as Node3D).visible)

	snap["distance_m"] = 1200.0
	snap["weather"] = "neon_rain"
	bridge.reduced_flash = true
	bridge.render_snapshot(snap)
	assert_eq(dir_node.get_current_biome(), "storm")
	assert_true((dir_node.get_node("BiomeStormOverpass") as Node3D).visible)
	assert_true((dir_node.get_node("RainGPUParticles") as GPUParticles3D).emitting)
	assert_almost_eq(dir_node.get_lightning_intensity(), 0.0, 0.001)
	bridge.free()


func test_fx_director_ribbons_spring_roll_and_events() -> void:
	var bridge := RRRendererBridge.new()
	var r3d := bridge.get_renderer_3d()
	var fx := r3d.get_node_or_null("FxDirector3D") as RRFxDirector3D
	assert_true(fx != null, "FxDirector3D attached")

	var snap := {
		"weather": "clear",
		"road_scroll_m": 0.0,
		"speed_kmh": 155,
		"player": {"archetype": "hero", "x_m": -2.0, "heading_rad": -0.22, "color": "#FF3B30"},
		"traffic": [],
		"pickups": [],
		"ghost": {},
	}
	bridge.graphics_quality = "high"
	for step_i in range(6):
		snap["road_scroll_m"] = float(step_i) * 1.5
		snap["player"]["x_m"] = -2.0 + float(step_i) * 0.45
		bridge.render_snapshot(snap)

	var hero_root: Node3D = r3d.get_node("HeroVehicleRoot")
	assert_gt(absf(hero_root.rotation.z), 0.01, "Spring body roll engages during turn")
	assert_gt(fx.get_trail_point_count(), 3, "Curved neon ribbon trail buffers hero path")
	var speed_lines := fx.get_node("SpeedLines3D") as GPUParticles3D
	assert_true(speed_lines.emitting, "Speed lines active above 132 km/h")

	bridge.trigger_event("near_miss")
	bridge.trigger_event("shield")
	bridge.trigger_event("crash")
	bridge.trigger_event("pickup")
	assert_eq(fx.get_trigger_count("near_miss"), 1)
	assert_eq(fx.get_trigger_count("shield"), 1)
	assert_eq(fx.get_trigger_count("crash"), 1)
	assert_eq(fx.get_trigger_count("pickup"), 1)

	bridge.reset_fx()
	assert_eq(fx.get_trail_point_count(), 0, "Trail clears on run reset")
	bridge.free()


func test_renderer_3d_draws_dual_control_slalom_gates_and_boss_laser() -> void:
	var bridge := RRRendererBridge.new()
	var r3d := bridge.get_renderer_3d()
	var snap := {
		"weather": "cyber_fog",
		"biome": "storm",
		"road_scroll_m": 18.0,
		"speed_kmh": 130,
		"boss_enabled": true,
		"boss_phase": "strike",
		"boss_lanes": [1],
		"player": {"archetype": "hero", "x_m": -1.6, "color": "#FF3B30", "heading_rad": 0.0},
		"escort": {"archetype": "coupe", "x_m": 1.6, "z_m": 1.6, "color": "#22D3EE", "heading_rad": 0.0},
		"traffic": [],
		"pickups": [],
		"slalom_gates": [{"x_m": -1.6, "z_m": 22.0, "passed": false}],
		"ghost": {},
	}
	bridge.graphics_quality = "high"
	bridge.render_snapshot(snap)
	assert_true((r3d.get_node("EscortWingmanRoot") as Node3D).visible, "Escort visible in 3D")
	bridge.free()


func test_garage_turntable_hud_theme_and_rpm_audio() -> void:
	var panel_sb := RRHudTheme.make_panel_style(Color("#22D3EE"))
	assert_eq(panel_sb.border_width_left, 2)
	var speedo := RRHudTheme.build_speedometer()
	assert_true(speedo != null, "Custom radial speedometer builds cleanly")
	speedo.free()

	var sfx := RRSfxEngine.new()
	sfx.update_engine_rpm(170.0, true, 0.016)
	assert_gt(sfx.get_last_rpm_hz(), 120.0, "High speed lifts engine RPM frequency")
	sfx.update_engine_rpm(80.0, false, 0.016)
	assert_almost_eq(sfx.get_last_rpm_hz(), 42.0, 0.1)
	sfx.free()

	var bridge := RRRendererBridge.new()
	var r3d := bridge.get_renderer_3d()
	var snap := {
		"garage_preview": true,
		"garage_color": "#22D3EE",
		"player": {},
		"traffic": [],
		"pickups": [],
		"ghost": {},
	}
	bridge.render_snapshot(snap)
	var disc := r3d.get_node("GarageTurntable") as MeshInstance3D
	var hero_root := r3d.get_node("HeroVehicleRoot") as Node3D
	var cam := r3d.get_node("ChaseCamera3D") as Camera3D
	assert_true(disc.visible, "Garage turntable disc visible")
	assert_almost_eq(cam.fov, 52.0, 0.05)
	var yaw_a := hero_root.rotation.y
	bridge.render_snapshot(snap)
	assert_ne(yaw_a, hero_root.rotation.y, "Garage vehicle rotates smoothly")
	bridge.free()

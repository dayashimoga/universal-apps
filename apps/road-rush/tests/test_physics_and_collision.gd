extends GutTest


func test_lateral_kinematics_and_road_clamping() -> void:
	var hero := RRVehicleState.create(0, "hero", 1, 0.0, 28.0)
	var start_x := hero.x_m
	for _i in range(30):
		hero.step_lateral(1.0, 1.0, RRConfig.FIXED_DT)
	assert_gt(hero.x_m, start_x, "Steering right should move hero +X")
	assert_gt(hero.heading_rad, 0.0, "Positive vx tilts heading clockwise")

	# Push hard past right border to verify clamp invariant.
	for _i in range(180):
		hero.step_lateral(1.0, 1.0, RRConfig.FIXED_DT)
	var max_bound := RRConfig.ROAD_HALF_M - (hero.width_m * 0.5) - 0.15
	assert_almost_eq(hero.x_m, max_bound, 0.01, "Hero clamped inside right border")

	# Release steering and confirm lateral damping brings vx near zero.
	for _i in range(45):
		hero.step_lateral(0.0, 1.0, RRConfig.FIXED_DT)
	assert_almost_eq(hero.vx_mps, 0.0, 0.1, "Lateral velocity damps to zero")


func test_swept_aabb_collision_prevents_tunneling() -> void:
	var hero := RRVehicleState.create(0, "hero", 1, 0.0, 40.0)
	var obs := RRVehicleState.create(1, "sedan", 1, 0.0, 12.0)
	assert_true(
		RRCollision.check_swept_aabb(hero.x_m, 0.0, hero, obs, 0.0),
		"Direct overlap in same lane collides"
	)

	# Swept-step tunneling check: player leaps from z=-10 to z=+12 past obs at z=0.
	hero.z_m = 12.0
	assert_true(
		RRCollision.check_swept_aabb(hero.x_m, -10.0, hero, obs, 0.5),
		"Fast swept step detects pass-through collision"
	)

	# Adjacent lane clear pass should not collide.
	hero.z_m = 0.0
	hero.x_m = RRConfig.lane_center_m(2)
	assert_false(
		RRCollision.check_swept_aabb(hero.x_m, 0.0, hero, obs, 0.0),
		"Adjacent lane does not collide"
	)


func test_near_miss_detection_triggers_once_inside_halo() -> void:
	var hero := RRVehicleState.create(0, "hero", 1, 0.0, 30.0)
	var obs := RRVehicleState.create(1, "sedan", 1, 0.0, 12.0)
	var hit_hw := (hero.width_m + obs.width_m) * 0.5 * RRConfig.HITBOX_FORGIVENESS
	hero.x_m = obs.x_m + hit_hw + 0.35
	assert_true(RRCollision.check_near_miss(hero, obs), "Grazing pass triggers near miss")

	obs.near_missed = true
	assert_false(RRCollision.check_near_miss(hero, obs), "Already near-missed vehicle skipped")

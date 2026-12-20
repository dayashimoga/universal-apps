extends GutTest


func test_wall_run_gravity_dampening_and_coyote_jump() -> void:
	var free_sim: ADGrappleSim = ADGrappleSim.new()
	free_sim.reset(Vector2(0.0, 200.0), 120.0)
	free_sim.step({"on_ground": false, "on_wall": false})
	var free_fall_dy: float = free_sim.pos.y - 200.0

	var wall_sim: ADGrappleSim = ADGrappleSim.new()
	wall_sim.reset(Vector2(0.0, 200.0), 120.0)
	wall_sim.step({"on_ground": false, "on_wall": true})
	var wall_fall_dy: float = wall_sim.pos.y - 200.0

	assert_almost_eq(wall_fall_dy / free_fall_dy, ADGrappleSim.WALL_RUN_GRAVITY_FACTOR, 0.05)

	# Coyote time: step off ground for 4 ticks (~66ms < 100ms) then jump.
	var coyote_sim: ADGrappleSim = ADGrappleSim.new()
	coyote_sim.reset(Vector2(0.0, 260.0), 120.0)
	for _i in range(4):
		coyote_sim.step({"on_ground": false})
	var jump_res: Dictionary = coyote_sim.step({"on_ground": false, "jump_pressed": true})
	assert_true(bool(jump_res["did_jump"]))
	assert_lt(coyote_sim.vel.y, -400.0)


func test_jump_buffer_and_phase_dash_invulnerability() -> void:
	var sim: ADGrappleSim = ADGrappleSim.new()
	sim.reset(Vector2(0.0, 260.0), 120.0)
	sim.coyote_timer_s = 0.0
	# Queue jump 5 ticks (~83ms < 120ms) before touching ground.
	sim.step({"on_ground": false, "jump_pressed": true})
	for _i in range(4):
		var air_res: Dictionary = sim.step({"on_ground": false})
		assert_false(bool(air_res["did_jump"]))
	var land_res: Dictionary = sim.step({"on_ground": true})
	assert_true(bool(land_res["did_jump"]))

	var dash_res: Dictionary = sim.trigger_phase_dash(1.0)
	assert_true(bool(dash_res["invulnerable"]))
	assert_almost_eq(float(dash_res["duration_s"]), 0.180, 0.001)
	for _t in range(10):
		sim.step({"on_ground": false})
		assert_true(sim.invulnerable)
	for _t in range(3):
		sim.step({"on_ground": false})
	assert_false(sim.invulnerable)


func test_pendulum_constraint_and_replay_hash_determinism() -> void:
	var hash_a: String = _run_scripted_replay()
	var hash_b: String = _run_scripted_replay()
	assert_eq(hash_a, hash_b)
	assert_eq(hash_a.length(), 64)


func _run_scripted_replay() -> String:
	var sim: ADGrappleSim = ADGrappleSim.new()
	sim.reset(Vector2(100.0, 320.0), 120.0)
	var anchor: Vector2 = Vector2(220.0, 140.0)
	var out_of_range: Dictionary = sim.try_latch(Vector2(900.0, 140.0), 99)
	assert_false(bool(out_of_range["ok"]))
	var latch_res: Dictionary = sim.try_latch(anchor, 1)
	assert_true(bool(latch_res["ok"]))
	var max_len: float = float(latch_res["tether_length"])
	for i in range(45):
		sim.step({"move_x": 1.0, "on_ground": false})
		if sim.latched:
			assert_true(sim.pos.distance_to(anchor) <= max_len + 0.05, "Tether constraint holds")
		if i == 30:
			sim.release_grapple()
	return sim.state_hash()

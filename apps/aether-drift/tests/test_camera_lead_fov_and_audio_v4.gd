extends GutTest


func test_velocity_camera_lead_ahead_and_fov_scaling() -> void:
	var renderer: ADRenderer3D = ADRenderer3D.new()
	renderer._ready()
	var sim: ADGrappleSim = ADGrappleSim.new()
	sim.reset(Vector2(140.0, 260.0), 120.0)
	var gen: ADLevelGen = ADLevelGen.new()
	gen.reset(1337, Vector2(220.0, 180.0))
	gen.generate_ahead(2000.0)

	sim.vel = Vector2(1200.0, 0.0)
	var fast: Dictionary = {}
	for _i in range(30):
		fast = renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors, gen.barriers)
	assert_gt(float(fast["camera_lead_px"]), 120.0)
	assert_gt(float(fast["camera_fov"]), ADRenderer3D.CAMERA_BASE_FOV + 6.0)

	renderer.reduced_motion = true
	var calm: Dictionary = {}
	for _j in range(45):
		calm = renderer.step_visual_state(1.0 / 60.0, sim, gen.anchors, gen.barriers)
	assert_almost_eq(float(calm["camera_lead_px"]), 0.0, 2.0)
	assert_almost_eq(float(calm["camera_fov"]), ADRenderer3D.CAMERA_BASE_FOV, 0.2)
	renderer.free()


func test_synth_audio_kick_chords_dash_and_loss() -> void:
	var audio: ADSynthAudio = ADSynthAudio.new()
	audio.play_beat_tick(true, 145.0)
	assert_eq(audio.pending_note_count(), 2)
	audio.play_latch_chime("PERFECT", 2.0)
	assert_eq(audio.pending_note_count(), 5)
	audio.play_phase_dash_sfx()
	assert_eq(audio.pending_note_count(), 6)
	audio.play_loss_sfx()
	assert_eq(audio.pending_note_count(), 7)
	audio.free()

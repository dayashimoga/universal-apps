extends GutTest


func test_replay_recording_produces_identical_ghost_trace() -> void:
	var sim := RRSimulation.new(515)
	sim.start_run(515, RRModes.MODE_ENDLESS, {}, true)
	for tick in range(90):
		var inp := {"steer": 0.5 if tick < 45 else -0.4, "boost": tick > 50, "brake": false}
		sim.step(RRConfig.FIXED_DT, inp)

	var saved_dict := sim.replay_recorder.to_dict()
	var loaded := RRReplay.from_dict(saved_dict)
	var trace := loaded.build_ghost_player_positions()
	assert_eq(trace.size(), 90, "Ghost trace matches recorded tick count")
	var last_pt: Dictionary = trace[trace.size() - 1]
	assert_almost_eq(float(last_pt["x_m"]), sim.player.x_m, 0.01)
	assert_almost_eq(float(last_pt["dist_m"]), sim.distance_m, 0.05)


func test_save_store_roundtrip_and_tamper_checksum_rejection() -> void:
	var payload := {"best_score": 4200, "garage": {"credits": 750}}
	var encoded := RRSaveStore.encode_envelope(payload)
	var decoded := RRSaveStore.decode_envelope(encoded)
	assert_true(bool(decoded["ok"]), "Valid SHA-256 envelope decodes cleanly")
	assert_eq(int(decoded["payload"]["best_score"]), 4200)

	# Mutate character inside JSON to simulate tampering/corruption.
	var tampered := encoded.replace("4200", "9999")
	var bad := RRSaveStore.decode_envelope(tampered)
	assert_false(bool(bad["ok"]), "Tampered save rejected via checksum")
	assert_eq(str(bad["reason"]), "checksum_mismatch")

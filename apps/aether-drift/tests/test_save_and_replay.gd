extends GutTest


func test_save_store_roundtrip_and_tamper_rejection() -> void:
	var path: String = "user://test_ad_save_tmp.json"
	var payload: Dictionary = {"best_score": 12500, "unlocks": ["prism_runner"]}
	var save_res: Dictionary = ADSaveStore.save_data(payload, path)
	assert_true(bool(save_res["ok"]))

	var load_res: Dictionary = ADSaveStore.load_data(path)
	assert_true(bool(load_res["ok"]))
	var loaded_data: Dictionary = load_res["data"]
	assert_eq(int(loaded_data["best_score"]), 12500)

	# Tamper with saved JSON file and verify checksum rejection.
	var raw: String = FileAccess.get_file_as_string(path)
	var tampered: String = raw.replace("12500", "99999")
	var wf: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	wf.store_string(tampered)
	wf.close()

	var bad_res: Dictionary = ADSaveStore.load_data(path)
	assert_false(bool(bad_res["ok"]))
	assert_eq(str(bad_res["error"]), "checksum_mismatch")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_ghost_replay_serialization_and_sampling() -> void:
	var r1: ADGhostReplay = ADGhostReplay.new()
	r1.reset(777)
	r1.record_frame(2, Vector2(100.0, 260.0), "NONE")
	r1.record_frame(4, Vector2(142.5, 224.25), "PERFECT")
	var r2: ADGhostReplay = ADGhostReplay.from_dict(r1.to_dict())
	assert_eq(r1.digest(), r2.digest())
	var s: Dictionary = r2.sample_at_tick(3)
	assert_true(bool(s["ok"]))
	assert_eq(str(s["grade"]), "PERFECT")


func test_synth_audio_queues_tones_and_hud_updates() -> void:
	var synth: ADSynthAudio = ADSynthAudio.new()
	synth.play_beat_tick(true)
	synth.play_latch_chime("PERFECT", 2.5)
	assert_eq(synth.pending_note_count(), 5)
	synth.free()

	var hud: ADAetherHud = ADAetherHud.new()
	hud.update_hud(4200, 2.75, "PERFECT", 0.25)
	hud.free()

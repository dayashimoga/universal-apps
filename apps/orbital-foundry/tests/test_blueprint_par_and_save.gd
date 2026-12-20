extends GutTest
## Tests Base64 blueprint sharing, 3-metric par histograms, SFX hooks, and SHA-256 save store.


func test_blueprint_codec_roundtrip_and_validation() -> void:
	var p: Dictionary = OFPuzzlePack.get_puzzle_by_id("OF-04")
	var bp: Array = p["reference_blueprint"]
	var code: String = OFBlueprintCodec.encode("OF-04", bp)
	assert_true(code.begins_with("OF1:"), "Encoded blueprint uses OF1 prefix")

	var decoded: Dictionary = OFBlueprintCodec.decode(code)
	assert_true(bool(decoded["ok"]), "Valid blueprint decodes cleanly")
	assert_eq(str(decoded["puzzle_id"]), "OF-04", "Puzzle id preserved")
	assert_eq((decoded["parts"] as Array).size(), 1, "Part count preserved")

	var bad_prefix: Dictionary = OFBlueprintCodec.decode("BAD:abc")
	assert_false(bool(bad_prefix["ok"]), "Rejects bad prefix")

	var bad_type_code: String = OFBlueprintCodec.encode("OF-04", [{"type": "warp_gate"}])
	var bad_type: Dictionary = OFBlueprintCodec.decode(bad_type_code)
	assert_false(bool(bad_type["ok"]), "Rejects unknown part type")


func test_par_histograms_hud_and_procedural_sfx() -> void:
	var p: Dictionary = OFPuzzlePack.get_puzzle_by_id("OF-02")
	var sim := OFOrbitalSim.new()
	sim.load_puzzle(p, p["reference_blueprint"])
	sim.run_ticks(int(p["max_ticks"]))
	var metrics: Dictionary = sim.get_metrics()
	var hists: Dictionary = OFParMetrics.build_histograms(metrics, p)

	assert_eq((hists["parts"]["buckets"] as Array).size(), 5, "Parts histogram has 5 bins")
	assert_eq((hists["cycle"]["buckets"] as Array).size(), 5, "Cycle histogram has 5 bins")
	assert_eq((hists["energy"]["buckets"] as Array).size(), 5, "Energy histogram has 5 bins")
	assert_true(bool(hists["parts"]["at_or_under_par"]), "Parts meets par")

	var hud := OFFoundryHud.new()
	var code: String = OFBlueprintCodec.encode("OF-02", p["reference_blueprint"])
	hud.update_sector(p, metrics, code)
	assert_eq(hud.last_blueprint_code, code, "HUD stores shared blueprint code")
	hud.free()

	var sfx := OFFoundrySfx.new()
	sfx.play_magnetic_hum()
	assert_eq(sfx.last_event, "magnetic_hum", "Magnetic hum triggered")
	sfx.play_snap_click(2)
	assert_gt(sfx.last_frequency_hz, 330.0, "Snap click pitch escalates by harmonic")
	sfx.play_kiln_chime()
	assert_eq(sfx.last_event, "kiln_chime", "Kiln chime triggered")
	sfx.free()


func test_save_store_roundtrip_and_tamper_rejection() -> void:
	var path := "user://test_of_save.json"
	var state := {"completed": {"OF-01": true, "OF-02": true}, "best_cycle": {"OF-01": 124}}
	var wr: Dictionary = OFSaveStore.save_state(state, path)
	assert_true(bool(wr["ok"]), "Save envelope written")

	var rd: Dictionary = OFSaveStore.load_state(path)
	assert_true(bool(rd["ok"]), "Save envelope verified")
	assert_eq(int(rd["state"]["best_cycle"]["OF-01"]), 124, "Saved best cycle matches")

	# Corrupt envelope payload to verify SHA-256 tamper rejection.
	var tampered: String = FileAccess.get_file_as_string(path).replace("124", "1")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(tampered)
	f.close()
	var bad: Dictionary = OFSaveStore.load_state(path)
	assert_false(bool(bad["ok"]), "Tampered save rejected")
	assert_eq(str(bad["error"]), "tamper_detected", "Error explicitly flags tamper_detected")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

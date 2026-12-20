extends GutTest
## Tests S3-P3.1-SP1 clean layer-10 HUD, Blueprint modal isolation, Par gauges & Part Dock.


func test_hud_layer_blueprint_modal_par_stars_and_part_dock() -> void:
	var hud := OFFoundryHud.new()
	assert_eq(hud.layer, 10, "Orbital Foundry HUD must reside on CanvasLayer >= 10")
	assert_false(hud.is_blueprint_modal_open(), "Blueprint modal starts closed")
	assert_eq(OFFoundryHud.PART_DEFS.size(), 4, "Part Dock provides all 4 contraptions")

	var p: Dictionary = OFPuzzlePack.get_puzzle_by_id("OF-02")
	var sim := OFOrbitalSim.new()
	sim.load_puzzle(p, p["reference_blueprint"])
	sim.run_ticks(int(p["max_ticks"]))
	var code: String = OFBlueprintCodec.encode("OF-02", p["reference_blueprint"])
	hud.update_sector(p, sim.get_metrics(), code)

	var stars: int = hud.compute_star_rating(hud.last_histograms)
	assert_eq(stars, 3, "Reference solution earns 3/3 Par stars")
	hud.free()

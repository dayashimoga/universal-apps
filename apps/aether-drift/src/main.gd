extends Node
## Main Aether Drift scene binding simulation, renderer, synth audio, HUD, replay, and saves.

const FIXED_DT: float = 1.0 / 60.0

var sim: ADGrappleSim = ADGrappleSim.new()
var gen: ADLevelGen = ADLevelGen.new()
var replay: ADGhostReplay = ADGhostReplay.new()
var renderer: ADRenderer3D
var audio: ADSynthAudio
var hud: ADAetherHud
var _accum_s: float = 0.0
var _best_score: int = 0
var _last_beat_idx: int = -1


func _ready() -> void:
	sim.reset(Vector2(140.0, 260.0), 132.0)
	gen.reset(1337, Vector2(220.0, 180.0))
	gen.generate_ahead(2400.0)
	replay.reset(1337)

	var loaded: Dictionary = ADSaveStore.load_data()
	if bool(loaded["ok"]):
		var saved_data: Dictionary = loaded["data"]
		_best_score = int(saved_data.get("best_score", 0))

	renderer = ADRenderer3D.new()
	add_child(renderer)
	audio = ADSynthAudio.new()
	add_child(audio)

	var ui_layer: CanvasLayer = CanvasLayer.new()
	hud = ADAetherHud.new()
	ui_layer.add_child(hud)
	add_child(ui_layer)


func _process(delta: float) -> void:
	_accum_s = minf(_accum_s + delta, 0.1)
	var move_x: float = 0.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move_x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move_x -= 1.0

	var latch_req: bool = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_E)
	var jump_req: bool = Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var dash_req: bool = Input.is_key_pressed(KEY_SHIFT)

	while _accum_s >= FIXED_DT:
		_accum_s -= FIXED_DT
		gen.generate_ahead(sim.pos.x + 1400.0)
		if latch_req and not sim.latched:
			var nearest: Dictionary = gen.find_nearest_anchor(sim.pos, ADLevelGen.MAX_SWING_ARC)
			if bool(nearest["ok"]):
				var anc: Dictionary = nearest["anchor"]
				var anc_p: Vector2 = anc["pos"]
				var lres: Dictionary = sim.try_latch(anc_p, int(anc["id"]))
				if bool(lres["ok"]):
					var g_str: String = str(lres["grade"])
					audio.play_latch_chime(g_str, sim.beat_clock.multiplier)
					var anc_w: Vector3 = Vector3(anc_p.x * 0.02, (320.0 - anc_p.y) * 0.02, 0.0)
					renderer.trigger_latch_fx(g_str, anc_w)
		elif not latch_req and sim.latched:
			sim.release_grapple()

		var step_res: Dictionary = sim.step({
			"move_x": move_x,
			"jump_pressed": jump_req,
			"dash_pressed": dash_req,
			"use_floor_plane": true,
			"floor_y": 540.0,
		}, FIXED_DT)
		if bool(step_res["did_jump"]):
			renderer.trigger_launch_squash()
		if sim.beat_clock.beat_index > _last_beat_idx:
			_last_beat_idx = sim.beat_clock.beat_index
			audio.play_beat_tick((_last_beat_idx % 4) == 0)
		if sim.tick % 2 == 0:
			replay.record_frame(sim.tick, sim.pos, sim.last_grade)
		if sim.score > _best_score:
			_best_score = sim.score

	renderer.step_visual_state(delta, sim, gen.anchors)
	hud.update_hud(sim.score, sim.beat_clock.multiplier, sim.last_grade, sim.beat_clock.beat_phase)


func persist_best() -> Dictionary:
	return ADSaveStore.save_data({
		"best_score": _best_score,
		"replay_digest": replay.digest(),
	})

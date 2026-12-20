extends Node
## Main Aether Drift scene binding simulation, renderer, synth audio, HUD, replay, and saves.

const FIXED_DT: float = 1.0 / 60.0
const START_POS: Vector2 = Vector2(140.0, 260.0)
const FIRST_ANCHOR_POS: Vector2 = Vector2(220.0, 180.0)
const RUN_SEED: int = 1337
const ONBOARDING_SLOWMO_SCALE: float = 0.2

var sim: ADGrappleSim = ADGrappleSim.new()
var gen: ADLevelGen = ADLevelGen.new()
var replay: ADGhostReplay = ADGhostReplay.new()
var renderer: ADRenderer3D
var audio: ADSynthAudio
var hud: ADAetherHud
var sim_time_scale: float = 1.0
var _accum_s: float = 0.0
var _best_score: int = 0
var _last_beat_idx: int = -1
var _loss_shown: bool = false
var _restart_space_armed: bool = false
var _onboarding_done: bool = false
var _onboarding_active: bool = false


func _ready() -> void:
	var loaded: Dictionary = ADSaveStore.load_data()
	if bool(loaded["ok"]):
		var saved_data: Dictionary = loaded["data"]
		_best_score = int(saved_data.get("best_score", 0))
		if _best_score > 0:
			_onboarding_done = true

	renderer = ADRenderer3D.new()
	add_child(renderer)
	audio = ADSynthAudio.new()
	add_child(audio)

	var ui_layer: CanvasLayer = CanvasLayer.new()
	ui_layer.layer = 10
	hud = ADAetherHud.new()
	hud.restart_requested.connect(restart_run)
	ui_layer.add_child(hud)
	add_child(ui_layer)

	restart_run()


func restart_run() -> void:
	sim.reset(START_POS, ADGrappleSim.SECTOR_BPMS[0])
	gen.reset(RUN_SEED, FIRST_ANCHOR_POS)
	gen.generate_ahead(2400.0)
	replay.reset(RUN_SEED)
	_accum_s = 0.0
	_last_beat_idx = -1
	_loss_shown = false
	_restart_space_armed = false
	_onboarding_active = false
	sim_time_scale = 1.0
	if renderer != null:
		renderer.set_onboarding_visible(false)
		renderer.reset_trail()
	if hud != null:
		hud.set_run_summary(false)


func _process(delta: float) -> void:
	if hud != null:
		hud.tick_popups(delta)
	if sim.run_state == "lost":
		_handle_loss_state(delta)
		return

	_update_onboarding_slowmo()
	_accum_s = minf(_accum_s + delta * sim_time_scale, 0.1)
	var move_x: float = 0.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move_x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move_x -= 1.0

	var latch_req: bool = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_E)
	var jump_req: bool = Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var dash_req: bool = (
		Input.is_key_pressed(KEY_SHIFT)
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	)

	while _accum_s >= FIXED_DT and sim.run_state == "playing":
		_accum_s -= FIXED_DT
		if renderer != null and renderer.is_hitstop_active():
			break
		gen.generate_ahead(sim.pos.x + 1400.0)
		if latch_req and not sim.latched:
			var nearest: Dictionary = gen.find_nearest_anchor(sim.pos, ADLevelGen.MAX_SWING_ARC)
			if bool(nearest["ok"]):
				var anc: Dictionary = nearest["anchor"]
				var anc_p: Vector2 = anc["pos"]
				var lres: Dictionary = sim.try_latch(anc_p, int(anc["id"]))
				if bool(lres["ok"]):
					_onboarding_done = true
					_onboarding_active = false
					sim_time_scale = 1.0
					renderer.set_onboarding_visible(false)
					var g_str: String = str(lres["grade"])
					var d_mult: float = 0.0
					if g_str == "PERFECT":
						d_mult = ADBeatClock.PERFECT_STEP
					elif g_str == "GOOD":
						d_mult = ADBeatClock.GOOD_STEP
					audio.play_latch_chime(g_str, sim.beat_clock.multiplier)
					var anc_w: Vector3 = Vector3(anc_p.x * 0.02, (320.0 - anc_p.y) * 0.02, 0.0)
					renderer.trigger_latch_fx(g_str, anc_w)
					var sp: Vector2 = renderer.project_world_to_screen(anc_w)
					hud.show_grade_popup(g_str, sim.beat_clock.last_timing_hint, d_mult, sp)
		elif not latch_req and sim.latched:
			sim.release_grapple()

		var step_res: Dictionary = sim.step({
			"move_x": move_x,
			"jump_pressed": jump_req,
			"dash_pressed": dash_req,
			"use_floor_plane": false,
			"check_hazards": true,
			"floor_y": ADGrappleSim.FLOOR_ABYSS_Y,
		}, FIXED_DT)
		if sim.run_state == "playing":
			var bres: Dictionary = sim.check_barrier_collisions(gen.barriers)
			if bool(bres["sliced_barrier"]):
				audio.play_latch_chime("PERFECT", sim.beat_clock.multiplier)
				var rw: Vector3 = Vector3(sim.pos.x * 0.02, (320.0 - sim.pos.y) * 0.02, 0.0)
				hud.show_grade_popup(
					"SLICE",
					"SLICE",
					ADGrappleSim.BARRIER_SLICE_MULT_BONUS,
					renderer.project_world_to_screen(rw),
				)
		if bool(step_res["did_jump"]):
			renderer.trigger_launch_squash()
		if dash_req and sim.invulnerable and sim.dash_timer_s >= ADGrappleSim.DASH_INVULN_S - FIXED_DT:
			audio.play_phase_dash_sfx()
		if sim.beat_clock.beat_index > _last_beat_idx:
			_last_beat_idx = sim.beat_clock.beat_index
			audio.play_beat_tick((_last_beat_idx % 4) == 0, sim.beat_clock.bpm)
		if sim.tick % 2 == 0:
			replay.record_frame(sim.tick, sim.pos, sim.last_grade)

	if sim.run_state == "lost" and not _loss_shown:
		_enter_loss_state()

	renderer.step_visual_state(delta, sim, gen.anchors, gen.barriers)
	var runner_screen: Vector2 = renderer.project_world_to_screen(
		Vector3(sim.pos.x * 0.02, (320.0 - sim.pos.y) * 0.02, 0.0)
	)
	hud.update_hud(
		sim.score,
		sim.beat_clock.multiplier,
		sim.last_grade,
		sim.beat_clock.beat_phase,
		runner_screen,
	)
	hud.update_dash_and_sector(
		sim.distance_m,
		sim.beat_clock.bpm,
		sim.sector_index,
		sim.dash_cooldown_s,
		ADGrappleSim.DASH_COOLDOWN_S,
	)


func _update_onboarding_slowmo() -> void:
	if _onboarding_done or sim.latched:
		if _onboarding_active:
			_onboarding_active = false
			sim_time_scale = 1.0
			renderer.set_onboarding_visible(false)
		return
	var dist_to_first: float = sim.pos.distance_to(FIRST_ANCHOR_POS)
	var near_first: bool = (
		dist_to_first <= ADLevelGen.MAX_SWING_ARC * 0.92
		and sim.pos.x <= FIRST_ANCHOR_POS.x + 120.0
	)
	if near_first:
		_onboarding_active = true
		sim_time_scale = ONBOARDING_SLOWMO_SCALE
		renderer.set_onboarding_visible(true, FIRST_ANCHOR_POS)
	elif _onboarding_active:
		_onboarding_active = false
		sim_time_scale = 1.0
		renderer.set_onboarding_visible(false)


func _enter_loss_state() -> void:
	_loss_shown = true
	audio.play_loss_sfx()
	var summary: Dictionary = sim.get_run_summary(_best_score)
	if sim.score > _best_score:
		_best_score = sim.score
	persist_best()
	_restart_space_armed = not Input.is_key_pressed(KEY_SPACE)
	hud.set_run_summary(true, summary)


func _handle_loss_state(delta: float) -> void:
	if not Input.is_key_pressed(KEY_SPACE):
		_restart_space_armed = true
	if Input.is_key_pressed(KEY_R) or (_restart_space_armed and Input.is_key_pressed(KEY_SPACE)):
		restart_run()
		return
	renderer.step_visual_state(delta, sim, gen.anchors, gen.barriers)


func persist_best() -> Dictionary:
	return ADSaveStore.save_data({
		"best_score": _best_score,
		"replay_digest": replay.digest(),
	})

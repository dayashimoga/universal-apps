class_name ADGrappleSim
extends RefCounted
## Fixed 60 Hz Verlet/pendulum tether simulation with wall-run, coyote time,
## jump buffering, phase-dash invulnerability, and deterministic SHA-256 hashing.

const FIXED_DT: float = 1.0 / 60.0
const GRAVITY: float = 1480.0
const WALL_RUN_GRAVITY_FACTOR: float = 0.35
const COYOTE_TIME_S: float = 0.100
const JUMP_BUFFER_S: float = 0.120
const DASH_INVULN_S: float = 0.180
const JUMP_SPEED: float = 590.0
const DASH_SPEED: float = 980.0
const MAX_TETHER_LENGTH: float = 340.0
const MIN_TETHER_LENGTH: float = 56.0
const AIR_ACCEL: float = 1350.0
const SWING_PUMP_ACCEL: float = 520.0
const MAX_SPEED: float = 1450.0

var tick: int = 0
var pos: Vector2 = Vector2.ZERO
var prev_pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var grounded: bool = false
var wall_running: bool = false
var coyote_timer_s: float = 0.0
var jump_buffer_timer_s: float = 0.0
var dash_timer_s: float = 0.0
var invulnerable: bool = false
var latched: bool = false
var anchor_pos: Vector2 = Vector2.ZERO
var tether_length: float = 0.0
var tether_anchor_id: int = -1
var last_grade: String = "NONE"
var score: int = 0
var beat_clock: ADBeatClock = ADBeatClock.new(132.0)


func reset(start_pos: Vector2 = Vector2(0.0, 260.0), bpm: float = 132.0) -> void:
	tick = 0
	pos = start_pos
	prev_pos = start_pos
	vel = Vector2.ZERO
	grounded = true
	wall_running = false
	coyote_timer_s = COYOTE_TIME_S
	jump_buffer_timer_s = 0.0
	dash_timer_s = 0.0
	invulnerable = false
	latched = false
	anchor_pos = Vector2.ZERO
	tether_length = 0.0
	tether_anchor_id = -1
	last_grade = "NONE"
	score = 0
	beat_clock.reset(bpm)


func queue_jump() -> void:
	jump_buffer_timer_s = JUMP_BUFFER_S


func trigger_phase_dash(dir_x: float = 1.0) -> Dictionary:
	var norm_x: float = 1.0 if dir_x >= 0.0 else -1.0
	dash_timer_s = DASH_INVULN_S
	invulnerable = true
	if latched:
		release_grapple()
	var dash_vel: Vector2 = Vector2(norm_x * DASH_SPEED, minf(vel.y * 0.25, -40.0))
	vel = dash_vel
	prev_pos = pos - dash_vel * FIXED_DT
	return {
		"ok": true,
		"invulnerable": true,
		"duration_s": DASH_INVULN_S,
		"velocity": dash_vel,
	}


func try_latch(target_anchor: Vector2, anchor_id: int = 0) -> Dictionary:
	var dist: float = pos.distance_to(target_anchor)
	if dist > MAX_TETHER_LENGTH:
		return {"ok": false, "error": "anchor_out_of_range", "distance": dist}
	latched = true
	grounded = false
	wall_running = false
	anchor_pos = target_anchor
	tether_anchor_id = anchor_id
	tether_length = clampf(dist, MIN_TETHER_LENGTH, MAX_TETHER_LENGTH)
	var grade_res: Dictionary = beat_clock.grade_input()
	last_grade = str(grade_res["label"])
	var boost: float = 0.0
	if last_grade == "PERFECT":
		boost = 180.0
		score += int(round(250.0 * beat_clock.multiplier))
	elif last_grade == "GOOD":
		boost = 90.0
		score += int(round(125.0 * beat_clock.multiplier))
	else:
		score += 40
	if boost > 0.0:
		var tangent: Vector2 = _tangent_dir(target_anchor - pos)
		var boosted_vel: Vector2 = vel + tangent * boost
		vel = boosted_vel.limit_length(MAX_SPEED)
		prev_pos = pos - vel * FIXED_DT
	return {
		"ok": true,
		"latched": true,
		"grade": last_grade,
		"multiplier": beat_clock.multiplier,
		"tether_length": tether_length,
	}


func release_grapple() -> void:
	latched = false
	tether_anchor_id = -1
	tether_length = 0.0


func step(inputs: Dictionary, dt: float = FIXED_DT) -> Dictionary:
	var safe_dt: float = dt if dt > 0.0 else FIXED_DT
	tick += 1
	beat_clock.step(safe_dt)

	var move_x: float = clampf(float(inputs.get("move_x", 0.0)), -1.0, 1.0)
	var on_ground: bool = bool(inputs.get("on_ground", false))
	var on_wall: bool = bool(inputs.get("on_wall", false)) and not on_ground
	var jump_pressed: bool = bool(inputs.get("jump_pressed", false))
	var dash_pressed: bool = bool(inputs.get("dash_pressed", false))
	var floor_y: float = float(inputs.get("floor_y", 560.0))

	if jump_pressed:
		queue_jump()
	if dash_pressed:
		trigger_phase_dash(move_x if absf(move_x) > 0.01 else 1.0)

	grounded = on_ground
	wall_running = on_wall and not latched

	if grounded or wall_running:
		coyote_timer_s = COYOTE_TIME_S
	else:
		coyote_timer_s = maxf(0.0, coyote_timer_s - safe_dt)

	if jump_buffer_timer_s > 0.0:
		jump_buffer_timer_s = maxf(0.0, jump_buffer_timer_s - safe_dt)

	if dash_timer_s > 0.0:
		dash_timer_s = maxf(0.0, dash_timer_s - safe_dt)
		invulnerable = dash_timer_s > 0.0
	else:
		invulnerable = false

	# Consume buffered jump when grounded, wall-running, or within coyote time.
	var did_jump: bool = false
	if jump_buffer_timer_s > 0.0 and (coyote_timer_s > 0.0 or latched):
		did_jump = true
		jump_buffer_timer_s = 0.0
		coyote_timer_s = 0.0
		if latched:
			release_grapple()
		grounded = false
		wall_running = false
		var cur_vx: float = (pos.x - prev_pos.x) / safe_dt
		var launch_vel: Vector2 = Vector2(cur_vx + move_x * 110.0, -JUMP_SPEED)
		prev_pos = pos - launch_vel * safe_dt

	# Verlet step
	var raw_disp: Vector2 = pos - prev_pos
	var eff_gravity: float = GRAVITY
	if dash_timer_s > 0.0:
		eff_gravity = 0.0
	elif wall_running:
		eff_gravity = GRAVITY * WALL_RUN_GRAVITY_FACTOR

	var accel: Vector2 = Vector2(0.0, eff_gravity)
	if latched:
		var tangent: Vector2 = _tangent_dir(anchor_pos - pos)
		accel += tangent * (move_x * SWING_PUMP_ACCEL)
	elif dash_timer_s <= 0.0:
		accel.x += move_x * AIR_ACCEL

	var next_pos: Vector2 = pos + raw_disp * 0.996 + accel * safe_dt * safe_dt
	prev_pos = pos
	pos = next_pos

	# Pendulum tether rope constraint
	if latched:
		var offset: Vector2 = pos - anchor_pos
		var dist: float = offset.length()
		if dist > tether_length and dist > 0.0001:
			pos = anchor_pos + offset.normalized() * tether_length

	if pos.y > floor_y and bool(inputs.get("use_floor_plane", false)):
		pos.y = floor_y
		grounded = true
		if prev_pos.y > floor_y:
			prev_pos.y = floor_y

	vel = ((pos - prev_pos) / safe_dt).limit_length(MAX_SPEED)
	prev_pos = pos - vel * safe_dt

	return {
		"ok": true,
		"tick": tick,
		"pos": pos,
		"vel": vel,
		"grounded": grounded,
		"wall_running": wall_running,
		"latched": latched,
		"invulnerable": invulnerable,
		"did_jump": did_jump,
		"multiplier": beat_clock.multiplier,
		"score": score,
	}


func state_hash() -> String:
	var payload: String = "%d|%d|%d|%d|%d|%d|%d|%d|%d|%s" % [
		tick,
		int(round(pos.x * 1000.0)),
		int(round(pos.y * 1000.0)),
		int(round(vel.x * 1000.0)),
		int(round(vel.y * 1000.0)),
		1 if latched else 0,
		1 if invulnerable else 0,
		int(round(beat_clock.multiplier * 1000.0)),
		score,
		last_grade,
	]
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(payload.to_utf8_buffer())
	return ctx.finish().hex_encode()


func _tangent_dir(to_anchor: Vector2) -> Vector2:
	if to_anchor.length_squared() < 0.0001:
		return Vector2.RIGHT
	var n: Vector2 = to_anchor.normalized()
	# Forward tangent pointing rightwards along swing arc
	var t: Vector2 = Vector2(n.y, -n.x)
	return t if t.x >= 0.0 else -t

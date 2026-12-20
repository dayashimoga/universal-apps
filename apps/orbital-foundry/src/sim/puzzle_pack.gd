class_name OFPuzzlePack
extends RefCounted
## 15 handcrafted sector puzzles plus deterministic solvable endless sector generator.


static func get_puzzles() -> Array[Dictionary]:
	return [
		{
			"id": "OF-01",
			"name": "Slingshot Ignition",
			"par_parts": 1,
			"par_cycle": 140,
			"par_energy": 25,
			"max_ticks": 360,
			"emitter": {"x": -8.0, "y": 1.0, "vx": 5.5, "vy": 0.0, "count": 1, "interval_ticks": 24},
			"wells": [],
			"obstacles": [],
			"kilns": [{"id": "k1", "x": 6.0, "y": -2.0, "radius": 1.25, "required": 1}],
			"reference_blueprint": [
				{"type": "well", "x": 0.0, "y": -2.0, "mu": 28.0, "radius": 0.8, "softening": 0.75},
			],
		},
		{
			"id": "OF-02",
			"name": "Rail Boost Transfer",
			"par_parts": 1,
			"par_cycle": 160,
			"par_energy": 15,
			"max_ticks": 300,
			"emitter": {"x": -9.0, "y": 0.0, "vx": 3.0, "vy": 0.0, "count": 1, "interval_ticks": 20},
			"wells": [],
			"obstacles": [],
			"kilns": [{"id": "k1", "x": 8.0, "y": 0.0, "radius": 1.25, "required": 1}],
			"reference_blueprint": [
				{"type": "rail", "x": -3.0, "y": 0.0, "dir_x": 1.0, "dir_y": 0.0, "length": 4.0, "accel": 22.0},
			],
		},
		{
			"id": "OF-03",
			"name": "Mirror Bank Shot",
			"par_parts": 1,
			"par_cycle": 140,
			"par_energy": 10,
			"max_ticks": 320,
			"emitter": {"x": -8.0, "y": -2.0, "vx": 6.0, "vy": 0.0, "count": 1, "interval_ticks": 20},
			"wells": [],
			"obstacles": [{"id": "o1", "x": 4.0, "y": -2.0, "radius": 1.0}],
			"kilns": [{"id": "k1", "x": 0.0, "y": 5.0, "radius": 1.25, "required": 1}],
			"reference_blueprint": [
				{"type": "deflector", "x": 0.0, "y": -2.0, "nx": -0.7071, "ny": 0.7071, "half_len": 1.8},
			],
		},
		{
			"id": "OF-04",
			"name": "Dual-Kiln Splitter",
			"par_parts": 1,
			"par_cycle": 140,
			"par_energy": 20,
			"max_ticks": 360,
			"emitter": {"x": -8.0, "y": 0.0, "vx": 5.5, "vy": 0.0, "count": 1, "interval_ticks": 20},
			"wells": [],
			"obstacles": [],
			"kilns": [
				{"id": "k1", "x": 6.0, "y": 2.4, "radius": 1.25, "required": 1},
				{"id": "k2", "x": 6.0, "y": -2.4, "radius": 1.25, "required": 1},
			],
			"reference_blueprint": [
				{
					"type": "splitter", "x": 0.0, "y": 0.0,
					"radius": 0.85, "split_angle_deg": 22.0, "reheat_temp": 1.0,
				},
			],
		},
		{
			"id": "OF-05",
			"name": "Gravity Whip",
			"par_parts": 1,
			"par_cycle": 160,
			"par_energy": 25,
			"max_ticks": 360,
			"emitter": {"x": -8.0, "y": 1.5, "vx": 5.2, "vy": -0.3, "count": 1, "interval_ticks": 20},
			"wells": [],
			"obstacles": [{"id": "o1", "x": 2.0, "y": 1.2, "radius": 1.0}],
			"kilns": [{"id": "k1", "x": 5.5, "y": -3.2, "radius": 1.3, "required": 1}],
			"reference_blueprint": [
				{"type": "well", "x": -1.5, "y": -1.8, "mu": 30.0, "radius": 0.8, "softening": 0.8},
			],
		},
		{
			"id": "OF-06",
			"name": "Rail Well Injection",
			"par_parts": 1,
			"par_cycle": 130,
			"par_energy": 15,
			"max_ticks": 360,
			"emitter": {"x": -9.0, "y": 1.0, "vx": 3.2, "vy": 0.0, "count": 1, "interval_ticks": 20},
			"wells": [{"id": "w_fixed", "x": 0.0, "y": -2.2, "mu": 24.0, "radius": 0.8, "softening": 0.8}],
			"obstacles": [],
			"kilns": [{"id": "k1", "x": 6.0, "y": 0.1, "radius": 1.3, "required": 1}],
			"reference_blueprint": [
				{"type": "rail", "x": -5.0, "y": 1.0, "dir_x": 1.0, "dir_y": 0.0, "length": 3.5, "accel": 14.0},
			],
		},
		{
			"id": "OF-07",
			"name": "Deflector Chicane",
			"par_parts": 2,
			"par_cycle": 180,
			"par_energy": 20,
			"max_ticks": 360,
			"emitter": {"x": -8.0, "y": -3.0, "vx": 6.0, "vy": 0.0, "count": 1, "interval_ticks": 20},
			"wells": [],
			"obstacles": [{"id": "o1", "x": 2.0, "y": -3.0, "radius": 0.9}],
			"kilns": [{"id": "k1", "x": 6.0, "y": 3.0, "radius": 1.3, "required": 1}],
			"reference_blueprint": [
				{"type": "deflector", "x": -1.5, "y": -3.0, "nx": -0.7071, "ny": 0.7071, "half_len": 1.8},
				{"type": "deflector", "x": -1.5, "y": 3.0, "nx": 0.7071, "ny": -0.7071, "half_len": 1.8},
			],
		},
		{
			"id": "OF-08",
			"name": "Reheat Splitter Relay",
			"par_parts": 1,
			"par_cycle": 160,
			"par_energy": 20,
			"max_ticks": 360,
			"emitter": {"x": -8.5, "y": 0.0, "vx": 6.2, "vy": 0.0, "count": 1, "interval_ticks": 20},
			"wells": [],
			"obstacles": [{"id": "o1", "x": 3.0, "y": 0.0, "radius": 0.9}],
			"kilns": [
				{"id": "k1", "x": 6.5, "y": 3.8, "radius": 1.3, "required": 1},
				{"id": "k2", "x": 6.5, "y": -3.8, "radius": 1.3, "required": 1},
			],
			"reference_blueprint": [
				{
					"type": "splitter", "x": -2.0, "y": 0.0,
					"radius": 0.65, "split_angle_deg": 24.0, "reheat_temp": 1.0,
				},
			],
		},
		{
			"id": "OF-09",
			"name": "Twin Asteroid Corridor",
			"par_parts": 1,
			"par_cycle": 150,
			"par_energy": 15,
			"max_ticks": 360,
			"emitter": {"x": -8.5, "y": 0.0, "vx": 3.5, "vy": 0.0, "count": 1, "interval_ticks": 20},
			"wells": [
				{"id": "w1", "x": 0.0, "y": 3.2, "mu": 18.0, "radius": 0.9, "softening": 0.7},
				{"id": "w2", "x": 0.0, "y": -3.2, "mu": 18.0, "radius": 0.9, "softening": 0.7},
			],
			"obstacles": [],
			"kilns": [{"id": "k1", "x": 8.0, "y": 0.0, "radius": 1.25, "required": 1}],
			"reference_blueprint": [
				{"type": "rail", "x": -4.0, "y": 0.0, "dir_x": 1.0, "dir_y": 0.0, "length": 3.6, "accel": 18.0},
			],
		},
		{
			"id": "OF-10",
			"name": "Prism Bank",
			"par_parts": 2,
			"par_cycle": 180,
			"par_energy": 30,
			"max_ticks": 380,
			"emitter": {"x": -8.0, "y": -3.0, "vx": 6.0, "vy": 0.0, "count": 1, "interval_ticks": 20},
			"wells": [],
			"obstacles": [],
			"kilns": [
				{"id": "k1", "x": -1.5, "y": 5.0, "radius": 1.3, "required": 1},
				{"id": "k2", "x": 1.8, "y": 5.0, "radius": 1.3, "required": 1},
			],
			"reference_blueprint": [
				{"type": "deflector", "x": 0.0, "y": -3.0, "nx": -0.7071, "ny": 0.7071, "half_len": 1.8},
				{
					"type": "splitter", "x": 0.0, "y": 1.0,
					"radius": 0.85, "split_angle_deg": 25.0, "reheat_temp": 1.0,
				},
			],
		},
		{
			"id": "OF-11",
			"name": "Curved Rail Injection",
			"par_parts": 2,
			"par_cycle": 170,
			"par_energy": 25,
			"max_ticks": 380,
			"emitter": {"x": -8.5, "y": -2.0, "vx": 4.0, "vy": 0.0, "count": 1, "interval_ticks": 20},
			"wells": [],
			"obstacles": [{"id": "o1", "x": 1.0, "y": -2.0, "radius": 0.9}],
			"kilns": [{"id": "k1", "x": 6.0, "y": 3.0, "radius": 1.3, "required": 1}],
			"reference_blueprint": [
				{"type": "deflector", "x": -2.5, "y": -2.0, "nx": -0.7071, "ny": 0.7071, "half_len": 1.8},
				{"type": "rail", "x": -2.5, "y": 1.2, "dir_x": 0.0, "dir_y": 1.0, "length": 3.0, "accel": 12.0},
				{"type": "deflector", "x": -2.5, "y": 3.0, "nx": 0.7071, "ny": -0.7071, "half_len": 1.8},
			],
		},
		{
			"id": "OF-12",
			"name": "Twin Kiln Rail Split",
			"par_parts": 2,
			"par_cycle": 160,
			"par_energy": 35,
			"max_ticks": 380,
			"emitter": {"x": -9.0, "y": 0.0, "vx": 3.0, "vy": 0.0, "count": 1, "interval_ticks": 20},
			"wells": [],
			"obstacles": [],
			"kilns": [
				{"id": "k1", "x": 6.5, "y": 2.4, "radius": 1.3, "required": 1},
				{"id": "k2", "x": 6.5, "y": -2.4, "radius": 1.3, "required": 1},
			],
			"reference_blueprint": [
				{"type": "rail", "x": -5.0, "y": 0.0, "dir_x": 1.0, "dir_y": 0.0, "length": 3.6, "accel": 20.0},
				{
					"type": "splitter", "x": 0.0, "y": 0.0,
					"radius": 0.85, "split_angle_deg": 20.0, "reheat_temp": 1.0,
				},
			],
		},
		{
			"id": "OF-13",
			"name": "Gravity S-Slalom",
			"par_parts": 2,
			"par_cycle": 190,
			"par_energy": 50,
			"max_ticks": 420,
			"emitter": {"x": -9.0, "y": 1.0, "vx": 5.2, "vy": 0.0, "count": 1, "interval_ticks": 20},
			"wells": [],
			"obstacles": [],
			"kilns": [{"id": "k1", "x": 6.4, "y": -1.0, "radius": 1.3, "required": 1}],
			"reference_blueprint": [
				{"type": "well", "x": -3.0, "y": -2.0, "mu": 20.0, "radius": 0.8, "softening": 0.8},
				{"type": "well", "x": 2.5, "y": 2.8, "mu": 20.0, "radius": 0.8, "softening": 0.8},
			],
		},
		{
			"id": "OF-14",
			"name": "Foundry Trio Relay",
			"par_parts": 2,
			"par_cycle": 200,
			"par_energy": 35,
			"max_ticks": 420,
			"emitter": {"x": -8.5, "y": 0.0, "vx": 5.2, "vy": 0.0, "count": 2, "interval_ticks": 30},
			"wells": [],
			"obstacles": [],
			"kilns": [{"id": "k1", "x": 6.0, "y": -2.0, "radius": 1.35, "required": 2}],
			"reference_blueprint": [
				{"type": "rail", "x": -4.0, "y": 0.0, "dir_x": 1.0, "dir_y": 0.0, "length": 3.0, "accel": 10.0},
				{"type": "well", "x": 1.0, "y": -2.4, "mu": 24.0, "radius": 0.8, "softening": 0.85},
			],
		},
		{
			"id": "OF-15",
			"name": "Grand Orbital Matrix",
			"par_parts": 3,
			"par_cycle": 220,
			"par_energy": 45,
			"max_ticks": 450,
			"emitter": {"x": -9.0, "y": 0.0, "vx": 4.2, "vy": 0.0, "count": 1, "interval_ticks": 20},
			"wells": [
				{"id": "w1", "x": 4.0, "y": 4.5, "mu": 12.0, "radius": 0.8, "softening": 0.9},
			],
			"obstacles": [{"id": "o1", "x": 2.5, "y": 0.0, "radius": 0.85}],
			"kilns": [
				{"id": "k1", "x": 6.5, "y": 2.6, "radius": 1.35, "required": 1},
				{"id": "k2", "x": 6.5, "y": -2.6, "radius": 1.35, "required": 1},
			],
			"reference_blueprint": [
				{
					"type": "rail", "x": -5.0, "y": 0.0,
					"dir_x": 1.0, "dir_y": 0.0, "length": 3.2, "accel": 16.0,
				},
				{
					"type": "splitter", "x": -1.2, "y": 0.0,
					"radius": 0.85, "split_angle_deg": 24.0, "reheat_temp": 1.0,
				},
			],
		},
	]


static func get_puzzle_by_id(puzzle_id: String) -> Dictionary:
	for p in get_puzzles():
		if str(p["id"]) == puzzle_id:
			return p
	return {}


static func generate_endless_sector(seed_val: int) -> Dictionary:
	var rng := OFSeededRng.new(seed_val)
	var em_y: float = rng.range_float(-2.5, 2.5)
	var em_vx: float = rng.range_float(4.4, 6.2)
	var well_x: float = rng.range_float(-1.5, 1.5)
	var sign_y: float = 1.0 if rng.next_int() % 2 == 0 else -1.0
	var well_y: float = em_y + sign_y * rng.range_float(2.3, 3.3)
	var well_mu: float = rng.range_float(18.0, 28.0)
	var blueprint: Array = [
		{"type": "well", "x": well_x, "y": well_y, "mu": well_mu, "radius": 0.8, "softening": 0.85},
	]
	var base_puzzle := {
		"id": "END-%d" % posmod(seed_val, 100000),
		"name": "Endless Sector %d" % posmod(seed_val, 100000),
		"par_parts": 1,
		"par_cycle": 180,
		"par_energy": 25,
		"max_ticks": 360,
		"emitter": {"x": -8.5, "y": em_y, "vx": em_vx, "vy": 0.0, "count": 1, "interval_ticks": 20},
		"wells": [],
		"obstacles": [],
		"kilns": [],
		"reference_blueprint": blueprint,
	}
	# Simulate forward to place the kiln strictly on the valid curved arc.
	var probe := OFOrbitalSim.new()
	probe.load_puzzle(base_puzzle, blueprint)
	var target_tick: int = rng.range_int(95, 150)
	var target_pos := Vector2(6.0, em_y)
	for _t in range(target_tick):
		probe.step_tick()
		if not probe.ores.is_empty() and bool(probe.ores[0]["active"]):
			target_pos = Vector2(float(probe.ores[0]["x"]), float(probe.ores[0]["y"]))
	base_puzzle["kilns"] = [
		{"id": "k1", "x": target_pos.x, "y": target_pos.y, "radius": 1.25, "required": 1},
	]
	base_puzzle["par_cycle"] = target_tick + 20
	return base_puzzle

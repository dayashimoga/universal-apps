class_name RRVehicleState
extends RefCounted

var id: int = 0
var archetype: String = "sedan"
var lane: int = 1
var x_m: float = 0.0
var z_m: float = 0.0
var speed_mps: float = 28.0
var vx_mps: float = 0.0
var width_m: float = 1.85
var length_m: float = 4.2
var heading_rad: float = 0.0
var color_hex: String = "#F8FAFC"
var near_missed: bool = false


static func create(
	entity_id: int,
	kind: String,
	lane_idx: int,
	initial_z_m: float,
	initial_speed_mps: float
) -> RRVehicleState:
	var v := RRVehicleState.new()
	var spec := RRConfig.get_archetype(kind)
	v.id = entity_id
	v.archetype = kind
	v.lane = clampi(lane_idx, 0, RRConfig.LANE_COUNT - 1)
	v.x_m = RRConfig.lane_center_m(v.lane)
	v.z_m = initial_z_m
	v.speed_mps = initial_speed_mps
	v.width_m = float(spec["width_m"])
	v.length_m = float(spec["length_m"])
	v.color_hex = str(spec["color"])
	return v


func step_lateral(steer_input: float, handling: float, dt: float) -> void:
	var clamped_steer := clampf(steer_input, -1.0, 1.0)
	var max_lat := RRConfig.LATERAL_MAX_MPS * handling
	if absf(clamped_steer) > 0.01:
		vx_mps += clamped_steer * RRConfig.LATERAL_ACCEL_MPS2 * handling * dt
		vx_mps = clampf(vx_mps, -max_lat, max_lat)
	else:
		var damp := maxf(0.0, 1.0 - RRConfig.LATERAL_DAMPING * dt)
		vx_mps *= damp
		if absf(vx_mps) < 0.04:
			vx_mps = 0.0

	x_m += vx_mps * dt
	var bound := RRConfig.ROAD_HALF_M - (width_m * 0.5) - 0.15
	if x_m < -bound:
		x_m = -bound
		vx_mps = maxf(0.0, vx_mps)
	elif x_m > bound:
		x_m = bound
		vx_mps = minf(0.0, vx_mps)

	heading_rad = clampf(vx_mps * 0.032, -0.34, 0.34)
	lane = clampi(
		int(floor((x_m + RRConfig.ROAD_HALF_M) / RRConfig.LANE_WIDTH_M)),
		0,
		RRConfig.LANE_COUNT - 1
	)


func to_dict() -> Dictionary:
	return {
		"id": id,
		"archetype": archetype,
		"lane": lane,
		"x_m": x_m,
		"z_m": z_m,
		"speed_mps": speed_mps,
		"width_m": width_m,
		"length_m": length_m,
		"heading_rad": heading_rad,
		"color": color_hex,
	}

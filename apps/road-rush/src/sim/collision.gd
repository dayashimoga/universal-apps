class_name RRCollision
extends RefCounted


static func check_swept_aabb(
	prev_px: float,
	prev_pz: float,
	player: RRVehicleState,
	obs: RRVehicleState,
	prev_oz: float,
	forgiveness: float = RRConfig.HITBOX_FORGIVENESS
) -> bool:
	var half_w := ((player.width_m + obs.width_m) * 0.5) * forgiveness
	var half_l := ((player.length_m + obs.length_m) * 0.5) * forgiveness

	var min_dx := minf(prev_px, player.x_m) - obs.x_m
	var max_dx := maxf(prev_px, player.x_m) - obs.x_m
	if max_dx < -half_w or min_dx > half_w:
		return false

	# Evaluate longitudinal overlap along the relative displacement step.
	var rel_prev_z := prev_pz - prev_oz
	var rel_curr_z := player.z_m - obs.z_m
	var min_dz := minf(rel_prev_z, rel_curr_z)
	var max_dz := maxf(rel_prev_z, rel_curr_z)
	return not (max_dz < -half_l or min_dz > half_l)


static func check_near_miss(
	player: RRVehicleState,
	obs: RRVehicleState,
	margin_m: float = RRConfig.NEAR_MISS_MARGIN_M
) -> bool:
	if obs.near_missed:
		return false
	var hit_hw := (player.width_m + obs.width_m) * 0.5 * RRConfig.HITBOX_FORGIVENESS
	var hit_hl := (player.length_m + obs.length_m) * 0.5 * RRConfig.HITBOX_FORGIVENESS
	var near_hw := hit_hw + margin_m
	var near_hl := hit_hl + 0.65
	var dx := absf(player.x_m - obs.x_m)
	var dz := absf(player.z_m - obs.z_m)
	return dx <= near_hw and dz <= near_hl and (dx > hit_hw or dz > hit_hl)

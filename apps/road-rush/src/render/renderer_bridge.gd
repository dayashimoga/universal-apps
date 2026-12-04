class_name RRRendererBridge
extends Node2D

var reduced_shake: bool = false
var reduced_flash: bool = false
var graphics_quality: String = "high"
var colorblind_palette: String = "default"
var _snapshot: Dictionary = {}
var _shake_phase: float = 0.0


func render_snapshot(snapshot: Dictionary) -> void:
	_snapshot = snapshot
	_shake_phase += 0.41
	queue_redraw()


func _palette_colors() -> Dictionary:
	if colorblind_palette == "deuteranopia":
		return {
			"lane": Color("#38BDF8"),
			"hazard": Color("#F59E0B"),
			"hero": Color("#FACC15"),
		}
	if colorblind_palette == "high_contrast":
		return {
			"lane": Color("#FFFFFF"),
			"hazard": Color("#FF00AA"),
			"hero": Color("#00FFFF"),
		}
	return {
		"lane": RRConfig.COL_MAGENTA,
		"hazard": Color("#FF3B30"),
		"hero": RRConfig.COL_HERO,
	}


func _project_point(x_m: float, z_m: float, view_size: Vector2) -> Dictionary:
	var horizon_y := view_size.y * 0.17
	var ground_y := view_size.y * 0.87
	var t := clampf(z_m / RRConfig.SPAWN_AHEAD_M, -0.15, 1.0)
	var depth := pow(clampf(t, 0.0, 1.0), 0.72)
	var sy := lerpf(ground_y, horizon_y, depth)
	if z_m < 0.0:
		sy = lerpf(ground_y, view_size.y * 1.05, clampf(-z_m / 20.0, 0.0, 1.0))
	var road_half_px := lerpf(view_size.x * 0.30, view_size.x * 0.065, depth)
	var sx := (view_size.x * 0.5) + (x_m / RRConfig.ROAD_HALF_M) * road_half_px
	var sc := lerpf(1.0, 0.22, depth)
	return {"pos": Vector2(sx, sy), "scale": sc, "road_half_px": road_half_px}


func _draw() -> void:
	var view := get_viewport_rect().size
	if view.x <= 0.0 or view.y <= 0.0:
		return

	var trauma := float(_snapshot.get("camera_trauma", 0.0))
	var shake := Vector2.ZERO
	if not reduced_shake and trauma > 0.01:
		var amp := trauma * trauma * 12.0
		shake = Vector2(sin(_shake_phase * 7.3) * amp, cos(_shake_phase * 5.9) * amp)

	var pal := _palette_colors()
	_draw_backdrop(view, pal)
	_draw_highway(view, shake, pal)
	_draw_boss_and_hazards(view, shake, pal)
	_draw_scenery(view, shake)
	_draw_pickups(view, shake)
	_draw_vehicles(view, shake, pal)
	_draw_weather(view)


func _draw_backdrop(view: Vector2, pal: Dictionary) -> void:
	draw_rect(Rect2(Vector2.ZERO, view), RRConfig.COL_SHOULDER)
	var horizon_y := view.y * 0.17
	draw_rect(Rect2(0.0, 0.0, view.x, horizon_y), Color("#07031F"))
	var sun_col: Color = pal["lane"]
	draw_circle(Vector2(view.x * 0.5, horizon_y - 12.0), 46.0, Color(sun_col, 0.32))
	draw_rect(Rect2(0.0, horizon_y, view.x, view.y - horizon_y), Color(sun_col, 0.20))


func _draw_highway(view: Vector2, shake: Vector2, pal: Dictionary) -> void:
	var near_pt := _project_point(0.0, 0.0, view)
	var far_pt := _project_point(0.0, RRConfig.SPAWN_AHEAD_M, view)
	var near_w: float = float(near_pt["road_half_px"]) * 1.15
	var far_w: float = float(far_pt["road_half_px"]) * 1.15
	var ny: float = near_pt["pos"].y + shake.y
	var fy: float = far_pt["pos"].y + shake.y
	var cx: float = view.x * 0.5 + shake.x
	var lane_col: Color = pal["lane"]

	var poly := PackedVector2Array([
		Vector2(cx - near_w, view.y),
		Vector2(cx + near_w, view.y),
		Vector2(cx + far_w, fy),
		Vector2(cx - far_w, fy),
	])
	draw_colored_polygon(poly, RRConfig.COL_ASPHALT)
	draw_line(Vector2(cx - near_w, ny + 80.0), Vector2(cx - far_w, fy), lane_col, 4.0)
	draw_line(Vector2(cx + near_w, ny + 80.0), Vector2(cx + far_w, fy), lane_col, 4.0)

	var scroll := fmod(float(_snapshot.get("road_scroll_m", 0.0)), 14.0)
	for lane_idx in range(1, RRConfig.LANE_COUNT):
		var lane_m := -RRConfig.ROAD_HALF_M + RRConfig.LANE_WIDTH_M * float(lane_idx)
		var seg_z := 14.0 - scroll
		while seg_z < RRConfig.SPAWN_AHEAD_M:
			var z0 := maxf(0.0, seg_z)
			var z1 := minf(RRConfig.SPAWN_AHEAD_M, seg_z + 6.5)
			if z1 > z0:
				var p0 := _project_point(lane_m, z0, view)
				var p1 := _project_point(lane_m, z1, view)
				var w := lerpf(4.0, 1.5, float(p0["pos"].y < view.y * 0.3))
				draw_line(p0["pos"] + shake, p1["pos"] + shake, lane_col, w)
			seg_z += 14.0


func _draw_boss_and_hazards(view: Vector2, shake: Vector2, pal: Dictionary) -> void:
	if not bool(_snapshot.get("boss_enabled", false)):
		return
	var hz := _project_point(0.0, RRConfig.SPAWN_AHEAD_M * 0.96, view)
	var bpos: Vector2 = hz["pos"] + shake
	draw_rect(Rect2(bpos.x - 54.0, bpos.y - 34.0, 108.0, 32.0), Color("#3B0764"))
	draw_rect(Rect2(bpos.x - 54.0, bpos.y - 34.0, 108.0, 32.0), RRConfig.COL_MAGENTA, false, 2.5)

	var phase := str(_snapshot.get("boss_phase", "idle"))
	if phase == "idle":
		return
	var lanes: Array = _snapshot.get("boss_lanes", [])
	var haz_col: Color = pal["hazard"]
	var alpha := 0.25 if (phase == "warn" or reduced_flash) else 0.55
	for l_idx in lanes:
		var cx_m := RRConfig.lane_center_m(int(l_idx))
		var p_near := _project_point(cx_m, 0.0, view)
		var p_far := _project_point(cx_m, RRConfig.SPAWN_AHEAD_M, view)
		var line_w := 48.0 if phase == "strike" else 16.0
		draw_line(p_near["pos"] + shake, p_far["pos"] + shake, Color(haz_col, alpha), line_w)


func _draw_scenery(view: Vector2, shake: Vector2) -> void:
	if graphics_quality == "low":
		return
	var scroll := fmod(float(_snapshot.get("road_scroll_m", 0.0)), 24.0)
	var pylon_z := 24.0 - scroll
	while pylon_z < RRConfig.SPAWN_AHEAD_M:
		if pylon_z > 1.0:
			for side in [-1.0, 1.0]:
				var pt := _project_point(side * (RRConfig.ROAD_HALF_M + 2.4), pylon_z, view)
				var pos: Vector2 = pt["pos"] + shake
				var sc: float = float(pt["scale"])
				var h := 38.0 * sc
				draw_rect(
					Rect2(pos.x - 4.0 * sc, pos.y - h, 8.0 * sc, h),
					Color(0.13, 0.83, 0.93, 0.7)
				)
		pylon_z += 24.0


func _draw_pickups(view: Vector2, shake: Vector2) -> void:
	var items: Array = _snapshot.get("pickups", [])
	for p in items:
		var z_m := float(p.get("z_m", 0.0))
		if z_m < -6.0 or z_m > RRConfig.SPAWN_AHEAD_M:
			continue
		var pt := _project_point(float(p.get("x_m", 0.0)), z_m, view)
		var pos: Vector2 = pt["pos"] + shake
		var r := maxf(4.0, 13.0 * float(pt["scale"]))
		var is_coin := str(p.get("kind", "coin")) == "coin"
		draw_circle(pos, r, RRConfig.COL_GOLD if is_coin else RRConfig.COL_CYAN)


func _draw_vehicles(view: Vector2, shake: Vector2, pal: Dictionary) -> void:
	var ghost: Dictionary = _snapshot.get("ghost", {})
	if not ghost.is_empty():
		var gz := float(ghost.get("z_m", 0.0))
		if gz > -12.0 and gz < RRConfig.SPAWN_AHEAD_M:
			var gcar := {
				"x_m": float(ghost.get("x_m", 0.0)),
				"z_m": gz,
				"width_m": 1.85,
				"length_m": 4.2,
				"heading_rad": float(ghost.get("heading_rad", 0.0)),
				"color": "#22D3EE",
			}
			_draw_car(gcar, view, shake, false, 0.35, pal)

	var traffic: Array = _snapshot.get("traffic", [])
	var sorted := traffic.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["z_m"]) > float(b["z_m"])
	)
	for obs in sorted:
		_draw_car(obs, view, shake, false, 1.0, pal)

	var player: Dictionary = _snapshot.get("player", {})
	if not player.is_empty():
		var shields := int(_snapshot.get("shield_charges", 0))
		if shields > 0:
			var ppt := _project_point(float(player.get("x_m", 0.0)), 0.0, view)
			draw_arc(ppt["pos"] + shake, 44.0, 0.0, TAU, 24, RRConfig.COL_CYAN, 2.5)
		_draw_car(player, view, shake, true, 1.0, pal)


func _draw_car(
	car: Dictionary,
	view: Vector2,
	shake: Vector2,
	is_hero: bool,
	alpha: float,
	pal: Dictionary
) -> void:
	var z_m := float(car.get("z_m", 0.0))
	if z_m > RRConfig.SPAWN_AHEAD_M or z_m < -14.0:
		return
	var pt := _project_point(float(car.get("x_m", 0.0)), z_m, view)
	var pos: Vector2 = pt["pos"] + shake
	var sc: float = float(pt["scale"])

	var w_px := float(car.get("width_m", 1.85)) * 34.0 * sc
	var h_px := float(car.get("length_m", 4.2)) * 22.0 * sc
	var base_col: Color = pal["hero"] if (is_hero and colorblind_palette != "default") else Color(
		str(car.get("color", "#F8FAFC"))
	)
	var col := Color(base_col, alpha)
	var rect := Rect2(Vector2(-w_px * 0.5, -h_px * 0.8), Vector2(w_px, h_px))

	draw_set_transform(pos, float(car.get("heading_rad", 0.0)), Vector2.ONE)
	if is_hero and graphics_quality != "low":
		draw_rect(
			Rect2(-w_px * 0.36, h_px * 0.18, w_px * 0.16, h_px * 0.55),
			Color(col.r, col.g, col.b, 0.45)
		)
		draw_rect(
			Rect2(w_px * 0.20, h_px * 0.18, w_px * 0.16, h_px * 0.55),
			Color(col.r, col.g, col.b, 0.45)
		)
	draw_rect(rect, Color(col.darkened(0.45), alpha))
	draw_rect(rect, col, false, maxf(1.5, 2.8 * sc))
	var cabin := Rect2(
		Vector2(-w_px * 0.32, -h_px * 0.45),
		Vector2(w_px * 0.64, h_px * 0.42)
	)
	draw_rect(cabin, Color(RRConfig.COL_WHITE if is_hero else col.lightened(0.35), alpha), false, 1.4)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_weather(view: Vector2) -> void:
	var weather := str(_snapshot.get("weather", "clear"))
	if weather == "cyber_fog":
		draw_rect(Rect2(0.0, view.y * 0.12, view.x, view.y * 0.25), Color(0.55, 0.25, 0.85, 0.16))
	elif weather == "neon_rain" and graphics_quality != "low":
		var drop_count := 28 if graphics_quality == "high" else 14
		var t := fmod(float(_snapshot.get("road_scroll_m", 0.0)) * 7.0, view.y)
		for i in range(drop_count):
			var rx := fmod(float(i * 97), view.x)
			var ry := fmod(t + float(i * 53), view.y)
			draw_line(
				Vector2(rx, ry),
				Vector2(rx - 6.0, ry + 20.0),
				Color(0.55, 0.90, 1.0, 0.35),
				1.3
			)

class_name RRRendererBridge
extends Node2D

var reduced_shake: bool = false
var _snapshot: Dictionary = {}
var _shake_phase: float = 0.0


func render_snapshot(snapshot: Dictionary) -> void:
	_snapshot = snapshot
	_shake_phase += 0.41
	queue_redraw()


func _project_point(x_m: float, z_m: float, view_size: Vector2) -> Dictionary:
	var horizon_y := view_size.y * 0.17
	var ground_y := view_size.y * 0.87
	var t := clampf(z_m / RRConfig.SPAWN_AHEAD_M, -0.15, 1.0)
	# Nonlinear depth foreshortening for authentic 2.5D highway perspective.
	var depth := pow(clampf(t, 0.0, 1.0), 0.72)
	var sy := lerpf(ground_y, horizon_y, depth)
	if z_m < 0.0:
		sy = lerpf(ground_y, view_size.y * 1.05, clampf(-z_m / 20.0, 0.0, 1.0))
	var road_half_px := lerpf(view_size.x * 0.30, view_size.x * 0.065, depth)
	var sx := (view_size.x * 0.5) + (x_m / RRConfig.ROAD_HALF_M) * road_half_px
	var scale := lerpf(1.0, 0.22, depth)
	return {"pos": Vector2(sx, sy), "scale": scale, "road_half_px": road_half_px}


func _draw() -> void:
	var view := get_viewport_rect().size
	if view.x <= 0.0 or view.y <= 0.0:
		return

	var trauma := float(_snapshot.get("camera_trauma", 0.0))
	var shake := Vector2.ZERO
	if not reduced_shake and trauma > 0.01:
		var amp := trauma * trauma * 12.0
		shake = Vector2(sin(_shake_phase * 7.3) * amp, cos(_shake_phase * 5.9) * amp)

	_draw_backdrop(view)
	_draw_highway(view, shake)
	_draw_scenery(view, shake)
	_draw_vehicles(view, shake)


func _draw_backdrop(view: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, view), RRConfig.COL_SHOULDER)
	var horizon_y := view.y * 0.17
	draw_rect(Rect2(0.0, 0.0, view.x, horizon_y), Color("#07031F"))
	# Neon synthwave horizon sun & magenta terrain band.
	draw_circle(Vector2(view.x * 0.5, horizon_y - 12.0), 46.0, Color(0.88, 0.11, 0.56, 0.35))
	draw_rect(
		Rect2(0.0, horizon_y, view.x, view.y - horizon_y),
		Color(0.88, 0.11, 0.56, 0.22)
	)


func _draw_highway(view: Vector2, shake: Vector2) -> void:
	var near_pt := _project_point(0.0, 0.0, view)
	var far_pt := _project_point(0.0, RRConfig.SPAWN_AHEAD_M, view)
	var near_w: float = float(near_pt["road_half_px"]) * 1.15
	var far_w: float = float(far_pt["road_half_px"]) * 1.15
	var ny: float = near_pt["pos"].y + shake.y
	var fy: float = far_pt["pos"].y + shake.y
	var cx: float = view.x * 0.5 + shake.x

	var poly := PackedVector2Array([
		Vector2(cx - near_w, view.y),
		Vector2(cx + near_w, view.y),
		Vector2(cx + far_w, fy),
		Vector2(cx - far_w, fy),
	])
	draw_colored_polygon(poly, RRConfig.COL_ASPHALT)

	# Glowing magenta shoulders.
	draw_line(Vector2(cx - near_w, ny + 80.0), Vector2(cx - far_w, fy), RRConfig.COL_MAGENTA, 4.0)
	draw_line(Vector2(cx + near_w, ny + 80.0), Vector2(cx + far_w, fy), RRConfig.COL_MAGENTA, 4.0)

	# Animated dashed lane dividers.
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
				draw_line(p0["pos"] + shake, p1["pos"] + shake, RRConfig.COL_MAGENTA, w)
			seg_z += 14.0


func _draw_scenery(view: Vector2, shake: Vector2) -> void:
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


func _draw_vehicles(view: Vector2, shake: Vector2) -> void:
	var traffic: Array = _snapshot.get("traffic", [])
	var sorted := traffic.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["z_m"]) > float(b["z_m"])
	)
	for obs in sorted:
		_draw_car(obs, view, shake, false)

	var player: Dictionary = _snapshot.get("player", {})
	if not player.is_empty():
		_draw_car(player, view, shake, true)


func _draw_car(car: Dictionary, view: Vector2, shake: Vector2, is_hero: bool) -> void:
	var z_m := float(car.get("z_m", 0.0))
	if z_m > RRConfig.SPAWN_AHEAD_M or z_m < -14.0:
		return
	var x_m := float(car.get("x_m", 0.0))
	var pt := _project_point(x_m, z_m, view)
	var pos: Vector2 = pt["pos"] + shake
	var sc: float = float(pt["scale"])

	var w_px := float(car.get("width_m", 1.85)) * 34.0 * sc
	var h_px := float(car.get("length_m", 4.2)) * 22.0 * sc
	var col := Color(str(car.get("color", "#F8FAFC")))
	var rect := Rect2(Vector2(-w_px * 0.5, -h_px * 0.8), Vector2(w_px, h_px))

	draw_set_transform(pos, float(car.get("heading_rad", 0.0)), Vector2.ONE)
	if is_hero:
		# Glowing trail streaks behind hero car.
		draw_rect(
			Rect2(-w_px * 0.36, h_px * 0.18, w_px * 0.16, h_px * 0.55),
			Color(1.0, 0.23, 0.19, 0.45)
		)
		draw_rect(
			Rect2(w_px * 0.20, h_px * 0.18, w_px * 0.16, h_px * 0.55),
			Color(1.0, 0.23, 0.19, 0.45)
		)
	draw_rect(rect, col.darkened(0.45))
	draw_rect(rect, col, false, maxf(1.5, 2.8 * sc))
	var cabin := Rect2(
		Vector2(-w_px * 0.32, -h_px * 0.45),
		Vector2(w_px * 0.64, h_px * 0.42)
	)
	draw_rect(cabin, RRConfig.COL_WHITE if is_hero else col.lightened(0.35), false, 1.4)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

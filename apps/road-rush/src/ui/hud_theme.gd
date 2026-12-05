class_name RRHudTheme
extends RefCounted


static func make_panel_style(border_col: Color, radius: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.055, 0.11, 0.90)
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	sb.shadow_color = Color(border_col.r, border_col.g, border_col.b, 0.25)
	sb.shadow_size = 10
	return sb


static func make_button_style(
	accent: Color,
	fill_alpha: float = 0.22,
	radius: int = 8,
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(accent.r * 0.25, accent.g * 0.25, accent.b * 0.3, fill_alpha)
	sb.border_color = accent
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


static func style_button(btn: Button, accent: Color = Color("#22D3EE"), radius: int = 8) -> void:
	btn.add_theme_stylebox_override("normal", make_button_style(accent, 0.20, radius))
	btn.add_theme_stylebox_override("hover", make_button_style(accent.lightened(0.25), 0.38, radius))
	btn.add_theme_stylebox_override("pressed", make_button_style(Color.WHITE, 0.50, radius))
	btn.add_theme_color_override("font_color", Color("#F8FAFC"))
	btn.add_theme_color_override("font_hover_color", accent.lightened(0.4))


static func style_boost_bar(bar: ProgressBar) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#0F172A")
	bg.border_color = Color("#334155")
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#E11D8F")
	fill.border_color = Color("#22D3EE")
	fill.set_border_width_all(1)
	fill.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)


static func build_speedometer() -> Control:
	return _SpeedometerWidget.new()


class _SpeedometerWidget:
	extends Control

	var speed_kmh: float = 100.0

	func _init() -> void:
		custom_minimum_size = Vector2(92, 62)

	func set_speed(kmh: float) -> void:
		speed_kmh = kmh
		queue_redraw()

	func _draw() -> void:
		var center := Vector2(size.x * 0.5, size.y * 0.68)
		var r := 28.0
		draw_arc(center, r, PI, TAU, 24, Color("#1E293B"), 6.0)
		var frac := clampf(speed_kmh / 220.0, 0.0, 1.0)
		var end_ang := PI + PI * frac
		var arc_col := Color("#22D3EE").lerp(Color("#FF3B30"), maxf(0.0, (frac - 0.55) * 2.2))
		draw_arc(center, r, PI, end_ang, 24, arc_col, 6.0)
		var needle := center + Vector2(cos(end_ang), sin(end_ang)) * (r - 5.0)
		draw_line(center, needle, Color("#FACC15"), 2.2)
		draw_circle(center, 3.2, Color("#F8FAFC"))

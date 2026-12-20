class_name ADAetherHud
extends Control
## Diegetic beat-ring, rolling-digit monospace score HUD, and press-squash buttons.

const PRESS_SQUASH_SCALE: float = 0.96
const PRESS_SQUASH_TIME_S: float = 0.060

var _score_label: Label
var _mult_label: Label
var _grade_label: Label
var _beat_ring_phase: float = 0.0
var _display_score: float = 0.0
var _target_score: float = 0.0
var _beat_ring_center: Vector2 = Vector2(360.0, 360.0)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hud()


func _build_hud() -> void:
	var panel: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.14, 0.86)
	sb.border_color = Color(0.13, 0.83, 0.93, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	panel.position = Vector2(20.0, 18.0)

	var vbox: VBoxContainer = VBoxContainer.new()
	_score_label = Label.new()
	_score_label.text = "000000"
	_score_label.add_theme_font_size_override("font_size", 26)
	_score_label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))

	_mult_label = Label.new()
	_mult_label.text = "1.00x MOMENTUM"
	_mult_label.add_theme_font_size_override("font_size", 13)
	_mult_label.add_theme_color_override("font_color", Color(0.13, 0.83, 0.93))

	_grade_label = Label.new()
	_grade_label.text = "READY"
	_grade_label.add_theme_font_size_override("font_size", 13)
	_grade_label.add_theme_color_override("font_color", Color(0.96, 0.62, 0.04))

	vbox.add_child(_score_label)
	vbox.add_child(_mult_label)
	vbox.add_child(_grade_label)
	panel.add_child(vbox)
	add_child(panel)


func apply_press_squash(btn: Control) -> void:
	if btn == null:
		return
	btn.pivot_offset = btn.size * 0.5
	var tween: Tween = create_tween()
	if tween == null:
		btn.scale = Vector2(PRESS_SQUASH_SCALE, PRESS_SQUASH_SCALE)
		return
	tween.tween_property(
		btn,
		"scale",
		Vector2(PRESS_SQUASH_SCALE, PRESS_SQUASH_SCALE),
		PRESS_SQUASH_TIME_S,
	)
	tween.tween_property(btn, "scale", Vector2.ONE, PRESS_SQUASH_TIME_S)


func update_hud(
	score: int,
	multiplier: float,
	grade: String,
	beat_phase: float,
	runner_screen_pos: Vector2 = Vector2(360.0, 360.0),
) -> void:
	_target_score = float(score)
	_display_score = lerpf(_display_score, _target_score, 0.25)
	_beat_ring_phase = clampf(beat_phase, 0.0, 1.0)
	_beat_ring_center = runner_screen_pos
	if _score_label != null:
		_score_label.text = "%06d" % int(round(_display_score))
	if _mult_label != null:
		_mult_label.text = "%.2fx MOMENTUM" % multiplier
	if _grade_label != null:
		_grade_label.text = grade
		if grade == "PERFECT":
			_grade_label.add_theme_color_override("font_color", Color(0.98, 0.80, 0.08))
		elif grade == "GOOD":
			_grade_label.add_theme_color_override("font_color", Color(0.06, 0.73, 0.51))
		elif grade == "MISS":
			_grade_label.add_theme_color_override("font_color", Color(0.96, 0.25, 0.37))
		else:
			_grade_label.add_theme_color_override("font_color", Color(0.58, 0.64, 0.72))
	queue_redraw()


func _draw() -> void:
	var decay: float = pow(1.0 - _beat_ring_phase, 2.4)
	var radius: float = 34.0 + _beat_ring_phase * 22.0
	var col: Color = Color(0.13, 0.83, 0.93, 0.18 + decay * 0.62)
	draw_arc(_beat_ring_center, radius, 0.0, TAU, 40, col, 2.0 + decay * 2.0)

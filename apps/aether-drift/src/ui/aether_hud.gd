class_name ADAetherHud
extends Control
## Monospace score HUD, bottom-center momentum + dash bar, pooled floating
## beat grade popups, diegetic beat ring, and Run Summary overlay.

signal restart_requested

const PRESS_SQUASH_SCALE: float = 0.96
const PRESS_SQUASH_TIME_S: float = 0.060
const POPUP_POOL_SIZE: int = 4
const POPUP_LIFETIME_S: float = 0.65
const MOMENTUM_BAR_W: float = 280.0
const DASH_BAR_W: float = 128.0

var _score_label: Label
var _mult_label: Label
var _streak_label: Label
var _sector_label: Label
var _momentum_fill: ColorRect
var _momentum_readout: Label
var _dash_label: Label
var _dash_fill: ColorRect
var _popup_labels: Array[Label] = []
var _popup_timers: Array[float] = []
var _popup_origins: Array[Vector2] = []
var _popup_cursor: int = 0
var _summary_panel: PanelContainer
var _summary_reason: Label
var _summary_stats: Label
var _summary_best: Label
var _restart_btn: Button
var _beat_ring_phase: float = 0.0
var _display_score: float = 0.0
var _target_score: float = 0.0
var _beat_ring_center: Vector2 = Vector2(360.0, 360.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sync_viewport_size()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_sync_viewport_size):
		get_viewport().size_changed.connect(_sync_viewport_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hud()
	_build_bottom_energy_dock()
	_build_popup_pool()
	_build_summary_overlay()


func _sync_viewport_size() -> void:
	if get_viewport() != null:
		size = get_viewport_rect().size


func _build_hud() -> void:
	var panel: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.14, 0.88)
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

	_streak_label = Label.new()
	_streak_label.text = "READY"
	_streak_label.add_theme_font_size_override("font_size", 12)
	_streak_label.add_theme_color_override("font_color", Color(0.96, 0.62, 0.04))

	_sector_label = Label.new()
	_sector_label.text = "S1 | 120 BPM | 0m"
	_sector_label.add_theme_font_size_override("font_size", 11)
	_sector_label.add_theme_color_override("font_color", Color(0.68, 0.76, 0.88))

	vbox.add_child(_score_label)
	vbox.add_child(_mult_label)
	vbox.add_child(_streak_label)
	vbox.add_child(_sector_label)
	panel.add_child(vbox)
	add_child(panel)


func _build_bottom_energy_dock() -> void:
	var dock: PanelContainer = PanelContainer.new()
	var dsb: StyleBoxFlat = StyleBoxFlat.new()
	dsb.bg_color = Color(0.05, 0.08, 0.14, 0.90)
	dsb.border_color = Color(0.22, 0.74, 0.97, 0.80)
	dsb.set_border_width_all(1)
	dsb.set_corner_radius_all(10)
	dsb.content_margin_left = 14
	dsb.content_margin_right = 14
	dsb.content_margin_top = 8
	dsb.content_margin_bottom = 8
	dock.add_theme_stylebox_override("panel", dsb)
	dock.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	dock.offset_left = -240.0
	dock.offset_right = 240.0
	dock.offset_top = -64.0
	dock.offset_bottom = -14.0

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)

	var mvbox: VBoxContainer = VBoxContainer.new()
	_momentum_readout = Label.new()
	_momentum_readout.text = "MOMENTUM 1.00x / 4.00x"
	_momentum_readout.add_theme_font_size_override("font_size", 10)
	_momentum_readout.add_theme_color_override("font_color", Color(0.22, 0.92, 1.0))
	mvbox.add_child(_momentum_readout)

	var m_bg: ColorRect = ColorRect.new()
	m_bg.color = Color(0.11, 0.16, 0.25, 0.95)
	m_bg.custom_minimum_size = Vector2(MOMENTUM_BAR_W, 10.0)
	_momentum_fill = ColorRect.new()
	_momentum_fill.color = Color(0.13, 0.83, 0.93, 1.0)
	_momentum_fill.size = Vector2(MOMENTUM_BAR_W * 0.25, 10.0)
	m_bg.add_child(_momentum_fill)
	mvbox.add_child(m_bg)
	hbox.add_child(mvbox)

	var dvbox: VBoxContainer = VBoxContainer.new()
	_dash_label = Label.new()
	_dash_label.text = "DASH READY [SHIFT]"
	_dash_label.add_theme_font_size_override("font_size", 10)
	_dash_label.add_theme_color_override("font_color", Color(0.22, 0.92, 1.0))
	dvbox.add_child(_dash_label)

	var d_bg: ColorRect = ColorRect.new()
	d_bg.color = Color(0.11, 0.16, 0.25, 0.95)
	d_bg.custom_minimum_size = Vector2(DASH_BAR_W, 10.0)
	_dash_fill = ColorRect.new()
	_dash_fill.color = Color(0.13, 0.83, 0.93, 1.0)
	_dash_fill.size = Vector2(DASH_BAR_W, 10.0)
	d_bg.add_child(_dash_fill)
	dvbox.add_child(d_bg)
	hbox.add_child(dvbox)

	dock.add_child(hbox)
	add_child(dock)


func _build_popup_pool() -> void:
	for _i in range(POPUP_POOL_SIZE):
		var lbl: Label = Label.new()
		lbl.visible = false
		lbl.add_theme_font_size_override("font_size", 22)
		lbl.add_theme_constant_override("outline_size", 6)
		lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.10, 0.95))
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_popup_labels.append(lbl)
		_popup_timers.append(0.0)
		_popup_origins.append(Vector2.ZERO)
		add_child(lbl)


func show_grade_popup(
	grade: String,
	timing_hint: String,
	delta_mult: float,
	screen_pos: Vector2,
) -> void:
	if _popup_labels.is_empty():
		return
	var idx: int = _popup_cursor
	_popup_cursor = (_popup_cursor + 1) % _popup_labels.size()
	var lbl: Label = _popup_labels[idx]
	var txt: String = timing_hint
	var col: Color = Color(0.95, 0.97, 1.0)
	if grade == "PERFECT":
		txt = "PERFECT! +%.2fx" % delta_mult
		col = Color(0.98, 0.78, 0.12)
	elif grade == "GOOD":
		txt = "GOOD +%.2fx" % delta_mult
		col = Color(0.06, 0.80, 0.56)
	elif grade == "SLICE":
		txt = "SLICE! +%.2fx" % delta_mult
		col = Color(0.22, 0.92, 1.0)
	else:
		txt = timing_hint if timing_hint != "" else "EARLY"
		col = Color(0.96, 0.25, 0.37)

	lbl.text = txt
	lbl.add_theme_color_override("font_color", col)
	var origin: Vector2 = screen_pos + Vector2(-60.0, -56.0)
	_popup_origins[idx] = origin
	_popup_timers[idx] = POPUP_LIFETIME_S
	lbl.position = origin
	lbl.modulate.a = 1.0
	lbl.visible = true


func reset_popups() -> void:
	for i in range(_popup_labels.size()):
		_popup_timers[i] = 0.0
		_popup_labels[i].visible = false


func tick_popups(dt: float) -> void:
	var safe_dt: float = maxf(0.0, dt)
	for i in range(_popup_labels.size()):
		if _popup_timers[i] <= 0.0:
			continue
		_popup_timers[i] = maxf(0.0, _popup_timers[i] - safe_dt)
		var progress: float = 1.0 - (_popup_timers[i] / POPUP_LIFETIME_S)
		var lbl: Label = _popup_labels[i]
		lbl.position = _popup_origins[i] + Vector2(0.0, -54.0 * progress)
		lbl.modulate.a = maxf(0.0, 1.0 - progress * progress)
		if _popup_timers[i] <= 0.0:
			lbl.visible = false


func _build_summary_overlay() -> void:
	_summary_panel = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.12, 0.96)
	sb.border_color = Color(0.957, 0.247, 0.369, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	_summary_panel.add_theme_stylebox_override("panel", sb)
	_summary_panel.set_anchors_preset(Control.PRESET_CENTER)
	_summary_panel.offset_left = -210.0
	_summary_panel.offset_right = 210.0
	_summary_panel.offset_top = -150.0
	_summary_panel.offset_bottom = 150.0
	_summary_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_summary_panel.visible = false

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER

	var title: Label = Label.new()
	title.text = "SIGNAL LOST"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.957, 0.247, 0.369))
	vbox.add_child(title)

	_summary_reason = Label.new()
	_summary_reason.text = "Void Abyss breach"
	_summary_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_reason.add_theme_font_size_override("font_size", 13)
	_summary_reason.add_theme_color_override("font_color", Color(0.75, 0.80, 0.90))
	vbox.add_child(_summary_reason)

	_summary_stats = Label.new()
	_summary_stats.text = ""
	_summary_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_stats.add_theme_font_size_override("font_size", 14)
	_summary_stats.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	vbox.add_child(_summary_stats)

	_summary_best = Label.new()
	_summary_best.text = ""
	_summary_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_best.add_theme_font_size_override("font_size", 14)
	_summary_best.add_theme_color_override("font_color", Color(0.98, 0.80, 0.08))
	vbox.add_child(_summary_best)

	_restart_btn = Button.new()
	_restart_btn.text = "RESTART [SPACE / R]"
	_restart_btn.custom_minimum_size = Vector2(220.0, 40.0)
	_restart_btn.pressed.connect(func() -> void:
		apply_press_squash(_restart_btn)
		restart_requested.emit()
	)
	vbox.add_child(_restart_btn)

	_summary_panel.add_child(vbox)
	add_child(_summary_panel)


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
	if _streak_label != null:
		if grade == "PERFECT":
			_streak_label.text = "SYNC: PERFECT"
			_streak_label.add_theme_color_override("font_color", Color(0.98, 0.80, 0.08))
		elif grade == "GOOD":
			_streak_label.text = "SYNC: GOOD"
			_streak_label.add_theme_color_override("font_color", Color(0.06, 0.73, 0.51))
		elif grade == "MISS":
			_streak_label.text = "SYNC: OFF-BEAT"
			_streak_label.add_theme_color_override("font_color", Color(0.96, 0.25, 0.37))
		else:
			_streak_label.text = "HOLD [SPACE] ON BEAT"
			_streak_label.add_theme_color_override("font_color", Color(0.68, 0.76, 0.88))

	var norm_m: float = clampf(multiplier / ADBeatClock.MAX_MULTIPLIER, 0.0, 1.0)
	if _momentum_fill != null:
		_momentum_fill.size = Vector2(MOMENTUM_BAR_W * norm_m, 10.0)
		if multiplier >= 3.25:
			_momentum_fill.color = Color(0.98, 0.78, 0.12, 1.0)
		elif multiplier >= 2.0:
			_momentum_fill.color = Color(0.92, 0.28, 0.60, 1.0)
		else:
			_momentum_fill.color = Color(0.13, 0.83, 0.93, 1.0)
	if _momentum_readout != null:
		_momentum_readout.text = "MOMENTUM %.2fx / %.2fx" % [multiplier, ADBeatClock.MAX_MULTIPLIER]
	queue_redraw()


func update_dash_and_sector(
	distance_m: float,
	bpm: float,
	sector_idx: int,
	dash_cooldown_s: float,
	dash_max_cooldown_s: float,
) -> void:
	if _sector_label != null:
		_sector_label.text = "S%d | %d BPM | %dm" % [
			sector_idx + 1,
			int(round(bpm)),
			int(round(distance_m)),
		]
	var ready_ratio: float = 1.0
	if dash_max_cooldown_s > 0.0:
		ready_ratio = clampf(1.0 - (dash_cooldown_s / dash_max_cooldown_s), 0.0, 1.0)
	if _dash_fill != null:
		_dash_fill.size = Vector2(DASH_BAR_W * ready_ratio, 10.0)
		if ready_ratio >= 0.999:
			_dash_fill.color = Color(0.13, 0.83, 0.93, 1.0)
		else:
			_dash_fill.color = Color(0.96, 0.62, 0.04, 0.95)
	if _dash_label != null:
		if ready_ratio >= 0.999:
			_dash_label.text = "DASH READY [SHIFT]"
			_dash_label.add_theme_color_override("font_color", Color(0.22, 0.92, 1.0))
		else:
			_dash_label.text = "DASH %.0f%%" % (ready_ratio * 100.0)
			_dash_label.add_theme_color_override("font_color", Color(0.96, 0.62, 0.04))


func set_run_summary(show_overlay: bool, summary: Dictionary = {}) -> void:
	if _summary_panel == null:
		return
	_summary_panel.visible = show_overlay
	if not show_overlay:
		return
	var reason: String = str(summary.get("loss_reason", ""))
	if _summary_reason != null:
		if reason == "barrier":
			_summary_reason.text = "Static Barrier collision — Phase-Dash [SHIFT/RMB] slices through"
		else:
			_summary_reason.text = "Void Abyss breach — Hold [SPACE] near anchors to swing"
	if _summary_stats != null:
		_summary_stats.text = (
			"Distance: %dm   |   Score: %d\n"
			+ "Max Multiplier: %.2fx   |   Beat Accuracy: %.1f%%\n"
			+ "Sector: %d (%d BPM)   |   Barriers Sliced: %d"
		) % [
			int(round(float(summary.get("distance_m", 0.0)))),
			int(summary.get("score", 0)),
			float(summary.get("max_multiplier", 1.0)),
			float(summary.get("beat_accuracy_pct", 100.0)),
			int(summary.get("sector", 1)),
			int(round(float(summary.get("bpm", 120.0)))),
			int(summary.get("barriers_sliced", 0)),
		]
	if _summary_best != null:
		var best_val: int = int(summary.get("personal_best", 0))
		if bool(summary.get("new_best", false)):
			_summary_best.text = "PERSONAL BEST: %d  (NEW BEST!)" % best_val
		else:
			_summary_best.text = "PERSONAL BEST: %d" % best_val


func _draw() -> void:
	var decay: float = pow(1.0 - _beat_ring_phase, 2.4)
	var radius: float = 34.0 + _beat_ring_phase * 22.0
	var col: Color = Color(0.13, 0.83, 0.93, 0.14 + decay * 0.45)
	draw_arc(_beat_ring_center, radius, 0.0, TAU, 40, col, 1.5 + decay * 1.5)

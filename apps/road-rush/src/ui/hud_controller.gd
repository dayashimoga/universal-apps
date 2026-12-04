class_name RRHudController
extends CanvasLayer

signal start_requested
signal pause_requested
signal touch_steer_changed(left_pressed: bool, right_pressed: bool)
signal reduced_shake_toggled(enabled: bool)

var _distance_lbl: Label
var _score_lbl: Label
var _speed_lbl: Label
var _boost_bar: ProgressBar
var _overlay: PanelContainer
var _overlay_title: Label
var _overlay_body: Label
var _start_btn: Button
var _shake_toggle: CheckButton
var _left_held: bool = false
var _right_held: bool = false


func _ready() -> void:
	_build_hud()


func _build_hud() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(root_vbox)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 14)
	root_vbox.add_child(top_bar)

	var pause_btn := Button.new()
	pause_btn.text = "II / Menu"
	pause_btn.pressed.connect(func() -> void: pause_requested.emit())
	top_bar.add_child(pause_btn)

	_distance_lbl = Label.new()
	_distance_lbl.text = "0 m"
	_distance_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(_distance_lbl)

	_score_lbl = Label.new()
	_score_lbl.text = "SCORE 0 | x1"
	_score_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(_score_lbl)

	_speed_lbl = Label.new()
	_speed_lbl.text = "100 KM/H"
	top_bar.add_child(_speed_lbl)

	_boost_bar = ProgressBar.new()
	_boost_bar.custom_minimum_size = Vector2(130, 18)
	_boost_bar.max_value = 100.0
	_boost_bar.value = 100.0
	_boost_bar.show_percentage = false
	top_bar.add_child(_boost_bar)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(center)

	_overlay = PanelContainer.new()
	_overlay.custom_minimum_size = Vector2(400, 220)
	center.add_child(_overlay)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_overlay.add_child(box)

	_overlay_title = Label.new()
	_overlay_title.text = "ROAD RUSH"
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_overlay_title)

	_overlay_body = Label.new()
	_overlay_body.text = "A/D or Left/Right to steer | W/Space Boost | S Brake"
	_overlay_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_overlay_body)

	_shake_toggle = CheckButton.new()
	_shake_toggle.text = "Reduced Camera Shake"
	_shake_toggle.toggled.connect(func(v: bool) -> void: reduced_shake_toggled.emit(v))
	box.add_child(_shake_toggle)

	_start_btn = Button.new()
	_start_btn.text = "START RUN"
	_start_btn.pressed.connect(func() -> void: start_requested.emit())
	box.add_child(_start_btn)

	var touch_row := HBoxContainer.new()
	touch_row.add_theme_constant_override("separation", 24)
	root_vbox.add_child(touch_row)

	var left_btn := Button.new()
	left_btn.text = "< STEER LEFT"
	left_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_btn.modulate = Color(1, 1, 1, 0.38)
	left_btn.button_down.connect(func() -> void: _set_touch(true, _right_held))
	left_btn.button_up.connect(func() -> void: _set_touch(false, _right_held))
	touch_row.add_child(left_btn)

	var right_btn := Button.new()
	right_btn.text = "STEER RIGHT >"
	right_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_btn.modulate = Color(1, 1, 1, 0.38)
	right_btn.button_down.connect(func() -> void: _set_touch(_left_held, true))
	right_btn.button_up.connect(func() -> void: _set_touch(_left_held, false))
	touch_row.add_child(right_btn)


func _set_touch(left_on: bool, right_on: bool) -> void:
	_left_held = left_on
	_right_held = right_on
	touch_steer_changed.emit(_left_held, _right_held)


func set_reduced_shake_ui(enabled: bool) -> void:
	if _shake_toggle != null:
		_shake_toggle.button_pressed = enabled


func update_from_snapshot(snap: Dictionary) -> void:
	_distance_lbl.text = "%d m" % int(round(float(snap.get("distance_m", 0.0))))
	_score_lbl.text = "SCORE %d | x%d (BEST %d)" % [
		int(snap.get("score", 0)),
		int(snap.get("combo", 1)),
		int(snap.get("best_score", 0)),
	]
	_speed_lbl.text = "%d KM/H" % int(snap.get("speed_kmh", 0))
	_boost_bar.value = float(snap.get("boost_meter", 1.0)) * 100.0

	var st: int = int(snap.get("state", RRSimulation.PlayState.READY))
	_overlay.visible = st != RRSimulation.PlayState.PLAYING
	if st == RRSimulation.PlayState.READY:
		_overlay_title.text = "ROAD RUSH"
		_start_btn.text = "START RUN"
	elif st == RRSimulation.PlayState.PAUSED:
		_overlay_title.text = "PAUSED"
		_overlay_body.text = "Best Score: %d | Press Resume or Esc" % int(snap.get("best_score", 0))
		_start_btn.text = "RESTART RUN"
	elif st == RRSimulation.PlayState.CRASHED:
		_overlay_title.text = "WIPEOUT!"
		_overlay_body.text = "Distance: %d m | Near Misses: %d | Best: %d" % [
			int(round(float(snap.get("distance_m", 0.0)))),
			int(snap.get("near_misses", 0)),
			int(snap.get("best_score", 0)),
		]
		_start_btn.text = "RETRY (R)"

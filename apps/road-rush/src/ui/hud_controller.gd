class_name RRHudController
extends CanvasLayer

signal start_requested(mode_id: String, ghost_enabled: bool)
signal pause_requested
signal touch_steer_changed(left_pressed: bool, right_pressed: bool)
signal settings_changed(new_settings: Dictionary)
signal garage_buy_vehicle(vehicle_id: String)
signal garage_buy_upgrade(stat_key: String)
signal garage_panel_toggled(is_open: bool)

var _distance_lbl: Label
var _score_lbl: Label
var _status_lbl: Label
var _mission_pill: Label
var _speed_lbl: Label
var _speedometer: Control
var _boost_bar: ProgressBar
var _popup_lbl: Label
var _popup_timer: float = 0.0

var _overlay: PanelContainer
var _overlay_title: Label
var _overlay_body: Label
var _mode_btn: Button
var _variant_btn: Button
var _ghost_toggle: CheckButton
var _start_btn: Button
var _tutorial_panel: PanelContainer
var _caution_lbl: Label

var _garage_panel: PanelContainer
var _garage_credits_lbl: Label
var _garage_vehicle_btns: Dictionary = {}
var _garage_upgrade_btns: Dictionary = {}

var _settings_panel: PanelContainer
var _quality_btn: Button
var _palette_btn: Button
var _shake_toggle: CheckButton
var _flash_toggle: CheckButton
var _mute_toggle: CheckButton
var _haptics_toggle: CheckButton

var _left_held: bool = false
var _right_held: bool = false
var _mode_idx: int = 0
var _sector_idx: int = 1
var _mission_idx: int = 0
var _quality_idx: int = 0
var _palette_idx: int = 0
var _settings: Dictionary = {
	"graphics_quality": "high",
	"colorblind_palette": "default",
	"reduced_shake": false,
	"reduced_flash": false,
	"audio_muted": false,
	"haptics_enabled": true,
	"onboarding_done": false,
}


func _ready() -> void:
	_build_hud()


func _process(delta: float) -> void:
	if _popup_timer > 0.0:
		_popup_timer = maxf(0.0, _popup_timer - delta)
		_popup_lbl.modulate.a = clampf(_popup_timer * 1.4, 0.0, 1.0)
		if _popup_timer <= 0.0:
			_popup_lbl.visible = false


func trigger_popup(msg: String, col: Color = Color("#FACC15")) -> void:
	if _popup_lbl == null:
		return
	_popup_lbl.text = msg
	_popup_lbl.add_theme_color_override("font_color", col)
	_popup_lbl.visible = true
	_popup_lbl.modulate.a = 1.0
	_popup_timer = 1.15


func _build_hud() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(root_vbox)

	_build_top_bar(root_vbox)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(center)

	var stack := VBoxContainer.new()
	center.add_child(stack)
	_build_main_overlay(stack)
	_build_tutorial_panel(stack)
	_build_garage_panel(stack)
	_build_settings_panel(stack)

	_popup_lbl = Label.new()
	_popup_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_popup_lbl.visible = false
	_popup_lbl.add_theme_font_size_override("font_size", 22)
	root_vbox.add_child(_popup_lbl)

	_caution_lbl = Label.new()
	_caution_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caution_lbl.visible = false
	_caution_lbl.add_theme_color_override("font_color", Color("#FF3B30"))
	_caution_lbl.add_theme_font_size_override("font_size", 18)
	root_vbox.add_child(_caution_lbl)
	_build_touch_row(root_vbox)


func _build_top_bar(parent: VBoxContainer) -> void:
	var bar_panel := PanelContainer.new()
	bar_panel.add_theme_stylebox_override("panel", RRHudTheme.make_panel_style(Color("#22D3EE"), 10))
	parent.add_child(bar_panel)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	bar_panel.add_child(top)

	var pause_btn := Button.new()
	pause_btn.text = "II / Menu"
	pause_btn.pressed.connect(func() -> void: pause_requested.emit())
	RRHudTheme.style_button(pause_btn, Color("#22D3EE"))
	top.add_child(pause_btn)

	_mission_pill = Label.new()
	_mission_pill.text = "ENDLESS"
	_mission_pill.add_theme_color_override("font_color", Color("#FACC15"))
	top.add_child(_mission_pill)

	_distance_lbl = Label.new()
	_distance_lbl.text = "0 m"
	_distance_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_distance_lbl)

	_score_lbl = Label.new()
	_score_lbl.text = "SCORE 0 | x1"
	_score_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_score_lbl.add_theme_color_override("font_color", Color("#E0F2FE"))
	top.add_child(_score_lbl)

	_status_lbl = Label.new()
	_status_lbl.text = "SHD 0 | 0 CR"
	_status_lbl.add_theme_color_override("font_color", Color("#10B981"))
	top.add_child(_status_lbl)

	_speedometer = RRHudTheme.build_speedometer()
	top.add_child(_speedometer)

	_speed_lbl = Label.new()
	_speed_lbl.text = "100 KM/H"
	_speed_lbl.add_theme_color_override("font_color", Color("#22D3EE"))
	top.add_child(_speed_lbl)

	_boost_bar = ProgressBar.new()
	_boost_bar.custom_minimum_size = Vector2(124, 18)
	_boost_bar.max_value = 100.0
	_boost_bar.value = 100.0
	_boost_bar.show_percentage = false
	RRHudTheme.style_boost_bar(_boost_bar)
	top.add_child(_boost_bar)


func _build_main_overlay(parent: VBoxContainer) -> void:
	_overlay = PanelContainer.new()
	_overlay.custom_minimum_size = Vector2(480, 270)
	_overlay.add_theme_stylebox_override("panel", RRHudTheme.make_panel_style(Color("#E11D8F"), 14))
	parent.add_child(_overlay)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_overlay.add_child(box)

	_overlay_title = Label.new()
	_overlay_title.text = "ROAD RUSH"
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_title.add_theme_font_size_override("font_size", 22)
	_overlay_title.add_theme_color_override("font_color", Color("#22D3EE"))
	box.add_child(_overlay_title)

	_overlay_body = Label.new()
	_overlay_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_overlay_body)

	_mode_btn = Button.new()
	_mode_btn.pressed.connect(_cycle_mode)
	RRHudTheme.style_button(_mode_btn, Color("#E11D8F"))
	box.add_child(_mode_btn)

	_variant_btn = Button.new()
	_variant_btn.pressed.connect(_cycle_variant)
	RRHudTheme.style_button(_variant_btn, Color("#FACC15"))
	box.add_child(_variant_btn)
	_refresh_mode_label()

	_ghost_toggle = CheckButton.new()
	_ghost_toggle.text = "Race Against Best Ghost"
	box.add_child(_ghost_toggle)

	var nav_row := HBoxContainer.new()
	nav_row.alignment = BoxContainer.ALIGNMENT_CENTER
	nav_row.add_theme_constant_override("separation", 10)
	box.add_child(nav_row)

	var garage_btn := Button.new()
	garage_btn.text = "Garage & Upgrades"
	garage_btn.pressed.connect(func() -> void: _show_subpanel("garage"))
	RRHudTheme.style_button(garage_btn, Color("#22D3EE"))
	nav_row.add_child(garage_btn)

	var cfg_btn := Button.new()
	cfg_btn.text = "Settings & A11y"
	cfg_btn.pressed.connect(func() -> void: _show_subpanel("settings"))
	RRHudTheme.style_button(cfg_btn, Color("#A855F7"))
	nav_row.add_child(cfg_btn)

	var tut_btn := Button.new()
	tut_btn.text = "Tutorial"
	tut_btn.pressed.connect(func() -> void: _show_subpanel("tutorial"))
	RRHudTheme.style_button(tut_btn, Color("#10B981"))
	nav_row.add_child(tut_btn)

	_start_btn = Button.new()
	_start_btn.text = "START RUN"
	_start_btn.pressed.connect(func() -> void:
		var ids := RRModes.list_ids()
		start_requested.emit(ids[_mode_idx], _ghost_toggle.button_pressed)
	)
	RRHudTheme.style_button(_start_btn, Color("#10B981"))
	box.add_child(_start_btn)


func _build_garage_panel(parent: VBoxContainer) -> void:
	_garage_panel = PanelContainer.new()
	_garage_panel.visible = false
	_garage_panel.custom_minimum_size = Vector2(520, 320)
	var gar_sb := RRHudTheme.make_panel_style(Color("#22D3EE"), 14)
	_garage_panel.add_theme_stylebox_override("panel", gar_sb)
	parent.add_child(_garage_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_garage_panel.add_child(box)

	_garage_credits_lbl = Label.new()
	_garage_credits_lbl.text = "GARAGE | 0 CR"
	_garage_credits_lbl.add_theme_color_override("font_color", Color("#FACC15"))
	box.add_child(_garage_credits_lbl)

	for vid in RRGarage.vehicle_ids():
		var btn := Button.new()
		btn.pressed.connect(func() -> void: garage_buy_vehicle.emit(vid))
		RRHudTheme.style_button(btn, Color("#22D3EE"))
		box.add_child(btn)
		_garage_vehicle_btns[vid] = btn

	for stat in ["accel", "handling", "boost", "shield", "magnet"]:
		var ubtn := Button.new()
		ubtn.pressed.connect(func() -> void: garage_buy_upgrade.emit(stat))
		RRHudTheme.style_button(ubtn, Color("#E11D8F"))
		box.add_child(ubtn)
		_garage_upgrade_btns[stat] = ubtn

	var close_btn := Button.new()
	close_btn.text = "Back"
	close_btn.pressed.connect(func() -> void: _show_subpanel("main"))
	RRHudTheme.style_button(close_btn, Color("#F8FAFC"))
	box.add_child(close_btn)


func _build_settings_panel(parent: VBoxContainer) -> void:
	_settings_panel = PanelContainer.new()
	_settings_panel.visible = false
	_settings_panel.custom_minimum_size = Vector2(460, 300)
	var set_sb := RRHudTheme.make_panel_style(Color("#A855F7"), 14)
	_settings_panel.add_theme_stylebox_override("panel", set_sb)
	parent.add_child(_settings_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_settings_panel.add_child(box)

	_quality_btn = Button.new()
	_quality_btn.pressed.connect(_cycle_quality)
	RRHudTheme.style_button(_quality_btn, Color("#22D3EE"))
	box.add_child(_quality_btn)

	_palette_btn = Button.new()
	_palette_btn.pressed.connect(_cycle_palette)
	RRHudTheme.style_button(_palette_btn, Color("#A855F7"))
	box.add_child(_palette_btn)

	_shake_toggle = CheckButton.new()
	_shake_toggle.text = "Reduced Camera Shake"
	_shake_toggle.toggled.connect(func(v: bool) -> void: _set_cfg("reduced_shake", v))
	box.add_child(_shake_toggle)

	_flash_toggle = CheckButton.new()
	_flash_toggle.text = "Reduced Hazard Flash"
	_flash_toggle.toggled.connect(func(v: bool) -> void: _set_cfg("reduced_flash", v))
	box.add_child(_flash_toggle)

	_mute_toggle = CheckButton.new()
	_mute_toggle.text = "Mute Synthesized Audio"
	_mute_toggle.toggled.connect(func(v: bool) -> void: _set_cfg("audio_muted", v))
	box.add_child(_mute_toggle)

	_haptics_toggle = CheckButton.new()
	_haptics_toggle.text = "Enable Haptics Vibration"
	_haptics_toggle.toggled.connect(func(v: bool) -> void: _set_cfg("haptics_enabled", v))
	box.add_child(_haptics_toggle)

	var back_btn := Button.new()
	back_btn.text = "Back"
	back_btn.pressed.connect(func() -> void: _show_subpanel("main"))
	RRHudTheme.style_button(back_btn, Color("#F8FAFC"))
	box.add_child(back_btn)
	apply_settings_ui(_settings)


func _build_tutorial_panel(parent: VBoxContainer) -> void:
	_tutorial_panel = PanelContainer.new()
	_tutorial_panel.visible = false
	_tutorial_panel.custom_minimum_size = Vector2(480, 260)
	var tut_sb := RRHudTheme.make_panel_style(Color("#10B981"), 14)
	_tutorial_panel.add_theme_stylebox_override("panel", tut_sb)
	parent.add_child(_tutorial_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_tutorial_panel.add_child(box)

	var title := Label.new()
	title.text = "HOW TO PLAY ROAD RUSH"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#10B981"))
	box.add_child(title)

	var guide := Label.new()
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide.text = (
		"1. STEER: A / D, Arrow Keys, or Left/Right touch pads.\n"
		+ "2. BOOST & BRAKE: W / Space for hyper-boost; S / Down to brake.\n"
		+ "3. NEAR-MISS COMBO: Skim traffic closely for x10 score + sparks.\n"
		+ "4. MODES: Beat 5 Sectors, Boss Escape lasers, Dual Control, & Slalom!"
	)
	box.add_child(guide)

	var ok_btn := Button.new()
	ok_btn.text = "GOT IT — READY TO RACE"
	ok_btn.pressed.connect(func() -> void:
		_set_cfg("onboarding_done", true)
		_show_subpanel("main")
	)
	RRHudTheme.style_button(ok_btn, Color("#10B981"))
	box.add_child(ok_btn)


func _build_touch_row(parent: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	parent.add_child(row)

	var left_btn := Button.new()
	left_btn.text = "<  STEER"
	left_btn.custom_minimum_size = Vector2(180, 44)
	left_btn.modulate = Color(1, 1, 1, 0.72)
	left_btn.button_down.connect(func() -> void: _set_touch(true, _right_held))
	left_btn.button_up.connect(func() -> void: _set_touch(false, _right_held))
	RRHudTheme.style_button(left_btn, Color("#22D3EE"), 22)
	row.add_child(left_btn)

	var right_btn := Button.new()
	right_btn.text = "STEER  >"
	right_btn.custom_minimum_size = Vector2(180, 44)
	right_btn.modulate = Color(1, 1, 1, 0.72)
	right_btn.button_down.connect(func() -> void: _set_touch(_left_held, true))
	right_btn.button_up.connect(func() -> void: _set_touch(_left_held, false))
	RRHudTheme.style_button(right_btn, Color("#E11D8F"), 22)
	row.add_child(right_btn)


func _show_subpanel(which: String) -> void:
	_overlay.visible = (which == "main")
	_tutorial_panel.visible = (which == "tutorial")
	_garage_panel.visible = (which == "garage")
	_settings_panel.visible = (which == "settings")
	garage_panel_toggled.emit(which == "garage")


func get_selected_variant() -> Variant:
	var ids := RRModes.list_ids()
	var m_id: String = ids[_mode_idx]
	if m_id == RRModes.MODE_LEVELS:
		return _sector_idx
	if m_id == RRModes.MODE_MISSIONS:
		var m_ids := RRModes.list_mission_ids()
		return m_ids[_mission_idx % m_ids.size()]
	return null


func _cycle_mode() -> void:
	var ids := RRModes.list_ids()
	_mode_idx = (_mode_idx + 1) % ids.size()
	_refresh_mode_label()


func _cycle_variant() -> void:
	var ids := RRModes.list_ids()
	var m_id: String = ids[_mode_idx]
	if m_id == RRModes.MODE_LEVELS:
		_sector_idx = (_sector_idx % RRModes.get_sector_count()) + 1
	elif m_id == RRModes.MODE_MISSIONS:
		var m_ids := RRModes.list_mission_ids()
		_mission_idx = (_mission_idx + 1) % m_ids.size()
	_refresh_mode_label()


func _refresh_mode_label() -> void:
	var ids := RRModes.list_ids()
	var m_id: String = ids[_mode_idx]
	var spec := RRModes.get_spec(m_id)
	_mode_btn.text = "Mode: %s (Tap to Switch)" % str(spec["title"])
	if m_id == RRModes.MODE_LEVELS:
		var sec := RRModes.get_sector_spec(_sector_idx)
		_variant_btn.visible = true
		_variant_btn.text = "Sector: %s (Tap to Change)" % str(sec["title"])
		if _overlay_title.text == "ROAD RUSH":
			_overlay_body.text = "%s · Biome: %s · Weather: %s" % [
				str(sec["title"]), str(sec["biome"]).capitalize(), str(sec["weather"])
			]
	elif m_id == RRModes.MODE_MISSIONS:
		var m_ids := RRModes.list_mission_ids()
		var mspec := RRModes.get_mission_spec(m_ids[_mission_idx % m_ids.size()])
		_variant_btn.visible = true
		_variant_btn.text = "%s (Tap to Switch Mission)" % str(mspec["title"])
		if _overlay_title.text == "ROAD RUSH":
			_overlay_body.text = str(mspec["description"])
	else:
		_variant_btn.visible = false
		if _overlay_title.text == "ROAD RUSH":
			_overlay_body.text = str(spec["description"])


func _cycle_quality() -> void:
	var opts := ["high", "medium", "low"]
	_quality_idx = (_quality_idx + 1) % opts.size()
	_set_cfg("graphics_quality", opts[_quality_idx])


func _cycle_palette() -> void:
	var opts := ["default", "deuteranopia", "high_contrast"]
	_palette_idx = (_palette_idx + 1) % opts.size()
	_set_cfg("colorblind_palette", opts[_palette_idx])


func _set_cfg(key: String, value: Variant) -> void:
	_settings[key] = value
	apply_settings_ui(_settings)
	settings_changed.emit(_settings.duplicate())


func apply_settings_ui(cfg: Dictionary) -> void:
	_settings = cfg.duplicate()
	var q := str(_settings.get("graphics_quality", "high"))
	var p := str(_settings.get("colorblind_palette", "default"))
	_quality_btn.text = "Graphics Quality: %s" % q.capitalize()
	_palette_btn.text = "Color Palette: %s" % p.capitalize()
	_shake_toggle.button_pressed = bool(_settings.get("reduced_shake", false))
	_flash_toggle.button_pressed = bool(_settings.get("reduced_flash", false))
	_mute_toggle.button_pressed = bool(_settings.get("audio_muted", false))
	_haptics_toggle.button_pressed = bool(_settings.get("haptics_enabled", true))


func refresh_garage_ui(garage: RRGarage) -> void:
	_garage_credits_lbl.text = "GARAGE & UPGRADES | Credits: %d CR" % garage.credits
	for vid in RRGarage.vehicle_ids():
		var spec: Dictionary = RRGarage.VEHICLES[vid]
		var btn: Button = _garage_vehicle_btns[vid]
		if garage.selected_vehicle == vid:
			btn.text = "%s [EQUIPPED]" % str(spec["name"])
		elif garage.is_unlocked(vid):
			btn.text = "%s [EQUIP]" % str(spec["name"])
		else:
			btn.text = "Unlock %s (%d CR)" % [str(spec["name"]), int(spec["cost"])]

	for stat in _garage_upgrade_btns.keys():
		var lvl := int(garage.upgrades.get(stat, 0))
		var cost := garage.upgrade_cost(stat)
		var ubtn: Button = _garage_upgrade_btns[stat]
		ubtn.text = (
			"%s Lv %d/%d (MAX)" % [stat.capitalize(), lvl, RRGarage.MAX_UPGRADE_LEVEL]
			if cost < 0
			else "Upgrade %s Lv %d->%d (%d CR)" % [stat.capitalize(), lvl, lvl + 1, cost]
		)


func _set_touch(left_on: bool, right_on: bool) -> void:
	_left_held = left_on
	_right_held = right_on
	touch_steer_changed.emit(_left_held, _right_held)


func update_from_snapshot(snap: Dictionary, total_credits: int) -> void:
	var dist := int(round(float(snap.get("distance_m", 0.0))))
	var target := int(round(float(snap.get("target_distance_m", 0.0))))
	var rem_t := float(snap.get("time_remaining_s", 0.0))
	if rem_t > 0.0:
		_distance_lbl.text = "%d m | %.1fs left" % [dist, rem_t]
	elif target > 0:
		_distance_lbl.text = "%d / %d m" % [dist, target]
	else:
		_distance_lbl.text = "%d m" % dist

	_score_lbl.text = "SCORE %d | x%d (BEST %d)" % [
		int(snap.get("score", 0)),
		int(snap.get("combo", 1)),
		int(snap.get("best_score", 0)),
	]
	_status_lbl.text = "SHD %d | %d CR" % [int(snap.get("shield_charges", 0)), total_credits]
	_mission_pill.text = str(snap.get("sector_title", str(snap.get("mode_id", "endless")))).to_upper()
	var kmh := float(snap.get("speed_kmh", 0))
	_speed_lbl.text = "%d KM/H" % int(kmh)
	_speedometer.set_speed(kmh)
	_boost_bar.value = float(snap.get("boost_meter", 1.0)) * 100.0

	var st: int = int(snap.get("state", RRSimulation.PlayState.READY))
	var boss_phase := str(snap.get("boss_phase", "idle"))
	_caution_lbl.visible = st == RRSimulation.PlayState.PLAYING and boss_phase != "idle"
	if _caution_lbl.visible:
		_caution_lbl.text = (
			"! LASER LOCK — CHANGE LANES !" if boss_phase == "warn" else "!! PLASMA BEAM STRIKE !!"
		)
	var active := st == RRSimulation.PlayState.PLAYING
	if active:
		_overlay.visible = false
		_tutorial_panel.visible = false
		_garage_panel.visible = false
		_settings_panel.visible = false
		return
	if not _garage_panel.visible and not _settings_panel.visible and not _tutorial_panel.visible:
		_overlay.visible = true

	if st == RRSimulation.PlayState.READY:
		_overlay_title.text = "ROAD RUSH"
		_start_btn.text = "START RUN"
	elif st == RRSimulation.PlayState.PAUSED:
		_overlay_title.text = "PAUSED"
		_overlay_body.text = "Best: %d | Credits: %d" % [int(snap.get("best_score", 0)), total_credits]
		_start_btn.text = "RESTART RUN"
	elif st == RRSimulation.PlayState.CRASHED:
		_overlay_title.text = "WIPEOUT!"
		_overlay_body.text = "%d m | Near Misses: %d | +%d CR" % [
			dist, int(snap.get("near_misses", 0)), int(snap.get("run_credits", 0))
		]
		_start_btn.text = "RETRY (R)"
	elif st == RRSimulation.PlayState.COMPLETED:
		_overlay_title.text = "SECTOR CLEARED!"
		_overlay_body.text = "Score: %d | Bonus Credits: +%d CR" % [
			int(snap.get("score", 0)), int(snap.get("run_credits", 0))
		]
		_start_btn.text = "RUN AGAIN"

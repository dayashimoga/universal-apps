class_name CBTacticalHud
extends Control
## Tactical HUD on CanvasLayer >= 10 with Action Dock, unit cards, and Win/Loss/Upgrade overlays.

signal action_selected(mode_id: String)
signal undo_requested
signal end_turn_requested
signal upgrade_chosen(upgrade_id: String)
signal retry_requested

const INTENT_ICONS: Dictionary = {
	"attack": "▲ ATK",
	"push": "⇢ PUSH",
	"shield": "◆ SHD",
	"conduit": "⚡ PWR",
}

const ACTION_DEFS: Array[Dictionary] = [
	{"id": "move", "label": "MOVE [M]", "tip": "Relocate Hero to highlighted blue tile"},
	{"id": "pulse_push", "label": "1: PULSE PUSH", "tip": "Hit + knock back enemy into Void or bump"},
	{"id": "arc_chain", "label": "2: ARC CHAIN", "tip": "Zap target with BFS conduit lightning bonus"},
	{"id": "shield", "label": "3: SHIELD", "tip": "Overcharge Hero shield (+1 SHD, max 3)"},
]

var active_mode: String = "move"
var _cards_box: HBoxContainer
var _turn_label: Label
var _sector_label: Label
var _undo_btn: Button
var _action_btns: Dictionary = {}
var _overlay: PanelContainer
var _overlay_title: Label
var _overlay_buttons: HBoxContainer
var _last_hp: Dictionary = {}
var _shatter_count: int = 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()


func _build_ui() -> void:
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.position = Vector2(20.0, 16.0)
	top_bar.add_theme_constant_override("separation", 14)

	_sector_label = Label.new()
	_sector_label.text = "SECTOR 1"
	_sector_label.add_theme_font_size_override("font_size", 18)
	_sector_label.add_theme_color_override("font_color", Color(0.96, 0.62, 0.04))
	top_bar.add_child(_sector_label)

	_turn_label = Label.new()
	_turn_label.text = "TURN 1  |  INTENTS: 0"
	_turn_label.add_theme_font_size_override("font_size", 18)
	top_bar.add_child(_turn_label)
	add_child(top_bar)

	# Bottom-center Tactical Action Dock
	var dock_panel: PanelContainer = PanelContainer.new()
	dock_panel.position = Vector2(290.0, 646.0)
	var dsb: StyleBoxFlat = StyleBoxFlat.new()
	dsb.bg_color = Color(0.04, 0.07, 0.13, 0.94)
	dsb.border_color = Color(0.22, 0.74, 0.97, 0.55)
	dsb.set_border_width_all(1)
	dsb.set_corner_radius_all(8)
	dsb.content_margin_left = 10
	dsb.content_margin_right = 10
	dsb.content_margin_top = 8
	dsb.content_margin_bottom = 8
	dock_panel.add_theme_stylebox_override("panel", dsb)

	var dock: HBoxContainer = HBoxContainer.new()
	dock.add_theme_constant_override("separation", 8)
	for def in ACTION_DEFS:
		var btn: Button = Button.new()
		var mode_id: String = str(def["id"])
		btn.text = str(def["label"])
		btn.tooltip_text = str(def["tip"])
		btn.pressed.connect(func() -> void: action_selected.emit(mode_id))
		_action_btns[mode_id] = btn
		dock.add_child(btn)

	_undo_btn = Button.new()
	_undo_btn.text = "Z: UNDO"
	_undo_btn.tooltip_text = "Revert last move/turn snapshot"
	_undo_btn.pressed.connect(func() -> void: undo_requested.emit())
	dock.add_child(_undo_btn)

	var end_btn: Button = Button.new()
	end_btn.text = "E: END TURN"
	end_btn.tooltip_text = "Resolve enemy intents & advance turn"
	end_btn.pressed.connect(func() -> void: end_turn_requested.emit())
	dock.add_child(end_btn)

	dock_panel.add_child(dock)
	add_child(dock_panel)

	_cards_box = HBoxContainer.new()
	_cards_box.position = Vector2(20.0, 588.0)
	_cards_box.add_theme_constant_override("separation", 8)
	add_child(_cards_box)

	_overlay = PanelContainer.new()
	_overlay.position = Vector2(360.0, 220.0)
	_overlay.custom_minimum_size = Vector2(560.0, 210.0)
	_overlay.visible = false
	var osb: StyleBoxFlat = StyleBoxFlat.new()
	osb.bg_color = Color(0.03, 0.06, 0.12, 0.96)
	osb.border_color = Color(0.96, 0.62, 0.04, 0.9)
	osb.set_border_width_all(2)
	osb.set_corner_radius_all(10)
	osb.content_margin_left = 20
	osb.content_margin_right = 20
	osb.content_margin_top = 18
	osb.content_margin_bottom = 18
	_overlay.add_theme_stylebox_override("panel", osb)

	var ov_col: VBoxContainer = VBoxContainer.new()
	ov_col.add_theme_constant_override("separation", 14)
	_overlay_title = Label.new()
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_title.add_theme_font_size_override("font_size", 24)
	ov_col.add_child(_overlay_title)
	_overlay_buttons = HBoxContainer.new()
	_overlay_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_overlay_buttons.add_theme_constant_override("separation", 10)
	ov_col.add_child(_overlay_buttons)
	_overlay.add_child(ov_col)
	add_child(_overlay)


static func format_intent_badge(intent_kind: String, damage: int = 0) -> String:
	var icon: String = str(INTENT_ICONS.get(intent_kind, "● ACT"))
	if damage > 0:
		return "%s %d" % [icon, damage]
	return icon


static func build_hp_pips(hp: int, max_hp: int) -> String:
	var out: String = ""
	for i in range(max(1, max_hp)):
		out += "■" if i < hp else "□"
	return out


func get_shatter_count() -> int:
	return _shatter_count


func set_active_mode(mode_id: String) -> void:
	active_mode = mode_id
	for k in _action_btns.keys():
		var b: Button = _action_btns[k]
		b.modulate = Color(0.35, 0.92, 1.0) if k == mode_id else Color(0.85, 0.88, 0.94)


func show_sector_clear(upgrades: Array[Dictionary]) -> void:
	if _overlay == null:
		return
	_overlay.visible = true
	_overlay_title.text = "SECTOR CLEAR — SELECT 1 UPGRADE"
	for ch in _overlay_buttons.get_children():
		ch.queue_free()
	for up in upgrades:
		var uid: String = str(up["id"])
		var btn: Button = Button.new()
		btn.text = str(up["title"])
		btn.tooltip_text = str(up["detail"])
		btn.pressed.connect(func() -> void: upgrade_chosen.emit(uid))
		_overlay_buttons.add_child(btn)


func show_system_breach() -> void:
	if _overlay == null:
		return
	_overlay.visible = true
	_overlay_title.text = "SYSTEM BREACH — HERO OFFLINE"
	for ch in _overlay_buttons.get_children():
		ch.queue_free()
	var btn: Button = Button.new()
	btn.text = "RETRY SECTOR [R]"
	btn.pressed.connect(func() -> void: retry_requested.emit())
	_overlay_buttons.add_child(btn)


func hide_overlay() -> void:
	if _overlay != null:
		_overlay.visible = false


func refresh(board: CBBoardSim, can_undo: bool, intents: Array[Dictionary]) -> void:
	if _sector_label != null:
		_sector_label.text = "SECTOR %d" % board.sector_index
	if _turn_label != null:
		_turn_label.text = "TURN %d  |  INTENTS: %d" % [board.turn, intents.size()]
	if _undo_btn != null:
		_undo_btn.disabled = not can_undo

	for u in board.units:
		var uid: String = str(u["id"])
		var cur_hp: int = int(u["hp"])
		if _last_hp.has(uid) and cur_hp < int(_last_hp[uid]):
			_shatter_count += int(_last_hp[uid]) - cur_hp
		_last_hp[uid] = cur_hp

	if _cards_box == null:
		return
	for child in _cards_box.get_children():
		child.queue_free()
	for u in board.units:
		var panel: PanelContainer = PanelContainer.new()
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.09, 0.14, 0.90)
		var is_player: bool = str(u["team"]) == "player"
		sb.border_color = Color(0.13, 0.83, 0.93) if is_player else Color(0.96, 0.25, 0.37)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		panel.add_theme_stylebox_override("panel", sb)

		var lbl: Label = Label.new()
		var pips: String = build_hp_pips(int(u["hp"]), int(u["max_hp"]))
		var sh: int = int(u["shield"])
		var badge: String = format_intent_badge("shield" if sh > 0 else "conduit", sh)
		lbl.text = "%s  %s  %s" % [str(u["id"]).to_upper(), pips, badge]
		panel.add_child(lbl)
		_cards_box.add_child(panel)

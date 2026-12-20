class_name CBTacticalHud
extends Control
## Tactical unit cards with HP pip-shatter tracking, undo/end-turn controls,
## and colorblind-safe intent badges.

signal undo_requested
signal end_turn_requested

const INTENT_ICONS: Dictionary = {
	"attack": "▲ ATK",
	"push": "⇢ PUSH",
	"shield": "◆ SHD",
	"conduit": "⚡ PWR",
}

var _cards_box: HBoxContainer
var _turn_label: Label
var _undo_btn: Button
var _last_hp: Dictionary = {}
var _shatter_count: int = 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()


func _build_ui() -> void:
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.position = Vector2(20.0, 16.0)
	_turn_label = Label.new()
	_turn_label.text = "TURN 1"
	_turn_label.add_theme_font_size_override("font_size", 20)
	top_bar.add_child(_turn_label)

	_undo_btn = Button.new()
	_undo_btn.text = "Undo Move"
	_undo_btn.pressed.connect(func() -> void: undo_requested.emit())
	top_bar.add_child(_undo_btn)

	var end_btn: Button = Button.new()
	end_btn.text = "End Turn"
	end_btn.pressed.connect(func() -> void: end_turn_requested.emit())
	top_bar.add_child(end_btn)
	add_child(top_bar)

	_cards_box = HBoxContainer.new()
	_cards_box.position = Vector2(20.0, 610.0)
	add_child(_cards_box)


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


func refresh(board: CBBoardSim, can_undo: bool, intents: Array[Dictionary]) -> void:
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

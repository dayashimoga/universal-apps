class_name OFFoundryHud
extends CanvasLayer
## Minimal dark orbital HUD with 3-metric par histograms and blueprint sharing controls.

signal run_pressed
signal reset_pressed
signal next_sector_pressed
signal copy_blueprint_pressed

var last_blueprint_code: String = ""
var last_histograms: Dictionary = {}
var _title_label: Label
var _status_label: Label
var _par_label: Label
var _code_box: LineEdit


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top_bar := HBoxContainer.new()
	top_bar.position = Vector2(18.0, 14.0)
	top_bar.add_theme_constant_override("separation", 16)
	root.add_child(top_bar)

	_title_label = Label.new()
	_title_label.text = "ORBITAL FOUNDRY"
	top_bar.add_child(_title_label)

	_status_label = Label.new()
	_status_label.text = "READY"
	top_bar.add_child(_status_label)

	var bottom := PanelContainer.new()
	bottom.position = Vector2(18.0, 616.0)
	bottom.custom_minimum_size = Vector2(1244.0, 86.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.16, 0.86)
	style.border_color = Color(0.22, 0.74, 0.97, 0.5)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	bottom.add_theme_stylebox_override("panel", style)
	root.add_child(bottom)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	bottom.add_child(hbox)

	for spec in [
		["Launch", "run_pressed"],
		["Reset", "reset_pressed"],
		["Next Sector", "next_sector_pressed"],
		["Share Blueprint", "copy_blueprint_pressed"],
	]:
		var btn := Button.new()
		btn.text = spec[0]
		var sig_name: String = spec[1]
		btn.pressed.connect(func() -> void: emit_signal(sig_name))
		hbox.add_child(btn)

	_code_box = LineEdit.new()
	_code_box.custom_minimum_size = Vector2(260.0, 34.0)
	_code_box.placeholder_text = "OF1:..."
	hbox.add_child(_code_box)

	_par_label = Label.new()
	_par_label.text = "Parts -- | Cycle -- | Energy --"
	hbox.add_child(_par_label)


func update_sector(puzzle: Dictionary, metrics: Dictionary, bp_code: String) -> void:
	last_blueprint_code = bp_code
	last_histograms = OFParMetrics.build_histograms(metrics, puzzle)
	if _title_label != null:
		_title_label.text = "%s — %s" % [str(puzzle.get("id", "")), str(puzzle.get("name", ""))]
	if _status_label != null:
		var state_txt: String = "SOLVED" if bool(metrics.get("solved", false)) else "PLANNING"
		_status_label.text = "%s | Captured %d/%d" % [
			state_txt, int(metrics.get("captured", 0)), int(metrics.get("required", 0))
		]
	if _code_box != null:
		_code_box.text = bp_code
	if _par_label != null:
		_par_label.text = "Parts %s | Cycle %s | Energy %s" % [
			_format_bar(last_histograms["parts"]),
			_format_bar(last_histograms["cycle"]),
			_format_bar(last_histograms["energy"]),
		]


func _format_bar(hist: Dictionary) -> String:
	var idx: int = int(hist["player_bin"])
	var bars := ""
	for i in range(5):
		bars += "#" if i == idx else "-"
	return "%d/%d [%s]" % [int(hist["actual"]), int(hist["par"]), bars]

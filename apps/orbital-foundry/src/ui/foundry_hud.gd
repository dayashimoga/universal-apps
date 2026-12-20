class_name OFFoundryHud
extends CanvasLayer
## Crisp layer-10 orbital HUD with segmented Par gauges, Part Dock, and Blueprint Modal.

signal run_pressed
signal reset_pressed
signal next_sector_pressed
signal copy_blueprint_pressed
signal import_blueprint_requested(code: String)
signal part_selected(part_type: String)

const PART_DEFS: Array[Dictionary] = [
	{"type": "well", "label": "1: Gravity Well", "tip": "Bend ore trajectories with gravity"},
	{"type": "deflector", "label": "2: Repulsor", "tip": "Reflect ore packets cleanly"},
	{"type": "rail", "label": "3: Booster Gate", "tip": "Accelerate ore along rail vector"},
	{"type": "splitter", "label": "4: Laser Splitter", "tip": "Split & reheat molten ore"},
]

var last_blueprint_code: String = ""
var last_histograms: Dictionary = {}
var selected_part_type: String = "well"
var part_inventory: Dictionary = {"well": 2, "deflector": 2, "rail": 2, "splitter": 1}
var _title_label: Label
var _status_label: Label
var _gauge_segments: Dictionary = {}
var _gauge_labels: Dictionary = {}
var _gauge_stars: Dictionary = {}
var _part_btns: Dictionary = {}
var _bp_modal: PanelContainer
var _victory_modal: PanelContainer
var _victory_stars: Label
var _victory_stats: Label
var _code_box: LineEdit
var _modal_feedback: Label


func _init() -> void:
	layer = 10


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top-left clean header pill
	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(18.0, 14.0)
	top_panel.add_theme_stylebox_override(
		"panel", _panel_style(Color(0.03, 0.06, 0.13, 0.86), Color(0.22, 0.74, 0.97, 0.45))
	)
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 16)
	_title_label = Label.new()
	_title_label.text = "ORBITAL FOUNDRY"
	_title_label.add_theme_font_size_override("font_size", 16)
	top_bar.add_child(_title_label)
	_status_label = Label.new()
	_status_label.text = "PLANNING"
	_status_label.add_theme_color_override("font_color", Color(0.22, 0.74, 0.97))
	top_bar.add_child(_status_label)
	top_panel.add_child(top_bar)
	root.add_child(top_panel)

	# Top-right segmented Par gauges (Parts / Cycles / Energy) with 3-Star Par markers
	var gauge_panel := PanelContainer.new()
	gauge_panel.position = Vector2(850.0, 14.0)
	gauge_panel.add_theme_stylebox_override(
		"panel", _panel_style(Color(0.03, 0.06, 0.13, 0.88), Color(0.96, 0.62, 0.04, 0.45))
	)
	var gcol := VBoxContainer.new()
	gcol.add_theme_constant_override("separation", 5)
	for metric in [["parts", "PARTS"], ["cycle", "CYCLES"], ["energy", "ENERGY"]]:
		gcol.add_child(_build_gauge_row(str(metric[0]), str(metric[1])))
	gauge_panel.add_child(gcol)
	root.add_child(gauge_panel)

	# Bottom-left sleek Part Dock
	var dock_panel := PanelContainer.new()
	dock_panel.position = Vector2(18.0, 646.0)
	dock_panel.add_theme_stylebox_override(
		"panel", _panel_style(Color(0.03, 0.06, 0.13, 0.92), Color(0.22, 0.74, 0.97, 0.52))
	)
	var dock := HBoxContainer.new()
	dock.add_theme_constant_override("separation", 8)
	for def in PART_DEFS:
		var ptype: String = str(def["type"])
		var btn := Button.new()
		btn.text = "%s (x%d)" % [str(def["label"]), int(part_inventory.get(ptype, 0))]
		btn.tooltip_text = str(def["tip"])
		btn.pressed.connect(func() -> void:
			set_selected_part(ptype)
			part_selected.emit(ptype)
		)
		_part_btns[ptype] = btn
		dock.add_child(btn)
	dock_panel.add_child(dock)
	root.add_child(dock_panel)

	# Bottom-right clean controls (NO raw Base64 string in the main bar!)
	var ctrl_panel := PanelContainer.new()
	ctrl_panel.position = Vector2(886.0, 646.0)
	ctrl_panel.add_theme_stylebox_override(
		"panel", _panel_style(Color(0.03, 0.06, 0.13, 0.92), Color(0.22, 0.74, 0.97, 0.52))
	)
	var ctrls := HBoxContainer.new()
	ctrls.add_theme_constant_override("separation", 8)
	for spec in [
		["Launch [SPACE]", "run_pressed"],
		["Reset [R]", "reset_pressed"],
		["Next", "next_sector_pressed"],
	]:
		var btn := Button.new()
		btn.text = str(spec[0])
		var sig_name: String = str(spec[1])
		btn.pressed.connect(func() -> void: emit_signal(sig_name))
		ctrls.add_child(btn)
	var bp_btn := Button.new()
	bp_btn.text = "BP"
	bp_btn.tooltip_text = "Share / Import Blueprint Code"
	bp_btn.pressed.connect(toggle_blueprint_modal)
	ctrls.add_child(bp_btn)
	ctrl_panel.add_child(ctrls)
	root.add_child(ctrl_panel)

	_build_blueprint_modal(root)
	_build_victory_modal(root)
	set_selected_part(selected_part_type)


func _build_gauge_row(key: String, label_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = label_text
	title.custom_minimum_size = Vector2(64.0, 0.0)
	title.add_theme_font_size_override("font_size", 12)
	row.add_child(title)

	var segs: Array[Panel] = []
	for _i in range(5):
		var seg := Panel.new()
		seg.custom_minimum_size = Vector2(36.0, 10.0)
		var ssb := StyleBoxFlat.new()
		ssb.bg_color = Color(0.14, 0.20, 0.30, 0.9)
		ssb.set_corner_radius_all(2)
		seg.add_theme_stylebox_override("panel", ssb)
		row.add_child(seg)
		segs.append(seg)
	_gauge_segments[key] = segs

	var val_lbl := Label.new()
	val_lbl.text = "--/--"
	val_lbl.custom_minimum_size = Vector2(68.0, 0.0)
	val_lbl.add_theme_font_size_override("font_size", 12)
	row.add_child(val_lbl)
	_gauge_labels[key] = val_lbl

	var star_lbl := Label.new()
	star_lbl.text = "★"
	star_lbl.add_theme_color_override("font_color", Color(0.98, 0.80, 0.08))
	star_lbl.add_theme_font_size_override("font_size", 12)
	row.add_child(star_lbl)
	_gauge_stars[key] = star_lbl
	return row


func _build_blueprint_modal(root: Control) -> void:
	_bp_modal = PanelContainer.new()
	_bp_modal.position = Vector2(390.0, 230.0)
	_bp_modal.custom_minimum_size = Vector2(500.0, 175.0)
	_bp_modal.visible = false
	_bp_modal.add_theme_stylebox_override(
		"panel", _panel_style(Color(0.03, 0.06, 0.13, 0.97), Color(0.22, 0.74, 0.97, 0.85))
	)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	var hdr := Label.new()
	hdr.text = "SHARE / IMPORT BLUEPRINT (OF1:)"
	hdr.add_theme_font_size_override("font_size", 16)
	col.add_child(hdr)

	_code_box = LineEdit.new()
	_code_box.custom_minimum_size = Vector2(460.0, 34.0)
	_code_box.placeholder_text = "Paste OF1:... code here"
	col.add_child(_code_box)

	_modal_feedback = Label.new()
	_modal_feedback.text = ""
	_modal_feedback.add_theme_font_size_override("font_size", 12)
	col.add_child(_modal_feedback)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	var copy_btn := Button.new()
	copy_btn.text = "Copy Code"
	copy_btn.pressed.connect(func() -> void:
		copy_blueprint_pressed.emit()
		_modal_feedback.text = "Copied blueprint to clipboard."
	)
	btns.add_child(copy_btn)
	var imp_btn := Button.new()
	imp_btn.text = "Import Code"
	imp_btn.pressed.connect(func() -> void:
		import_blueprint_requested.emit(_code_box.text.strip_edges())
	)
	btns.add_child(imp_btn)
	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.pressed.connect(toggle_blueprint_modal)
	btns.add_child(close_btn)
	col.add_child(btns)
	_bp_modal.add_child(col)
	root.add_child(_bp_modal)


func _build_victory_modal(root: Control) -> void:
	_victory_modal = PanelContainer.new()
	_victory_modal.position = Vector2(400.0, 200.0)
	_victory_modal.custom_minimum_size = Vector2(480.0, 240.0)
	_victory_modal.visible = false
	_victory_modal.add_theme_stylebox_override(
		"panel", _panel_style(Color(0.03, 0.06, 0.14, 0.97), Color(0.98, 0.80, 0.08, 0.9))
	)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	var title := Label.new()
	title.text = "SECTOR COMPLETE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	col.add_child(title)

	_victory_stars = Label.new()
	_victory_stars.text = "★ ★ ★"
	_victory_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_stars.add_theme_font_size_override("font_size", 28)
	_victory_stars.add_theme_color_override("font_color", Color(0.98, 0.80, 0.08))
	col.add_child(_victory_stars)

	_victory_stats = Label.new()
	_victory_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_victory_stats)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 14)
	var opt_btn := Button.new()
	opt_btn.text = "Optimize"
	opt_btn.pressed.connect(func() -> void:
		hide_victory_modal()
		reset_pressed.emit()
	)
	btns.add_child(opt_btn)
	var nxt_btn := Button.new()
	nxt_btn.text = "Next Sector"
	nxt_btn.pressed.connect(func() -> void:
		hide_victory_modal()
		next_sector_pressed.emit()
	)
	btns.add_child(nxt_btn)
	col.add_child(btns)
	_victory_modal.add_child(col)
	root.add_child(_victory_modal)


func show_victory_modal(puzzle: Dictionary, metrics: Dictionary) -> int:
	var hists: Dictionary = OFParMetrics.build_histograms(metrics, puzzle)
	var stars: int = compute_star_rating(hists)
	var star_txt: String = ""
	for i in range(3):
		star_txt += "★ " if i < stars else "☆ "
	if _victory_modal != null:
		_victory_modal.visible = true
		_victory_stars.text = star_txt.strip_edges()
		_victory_stats.text = "Parts %d/%d  •  Cycles %d/%d  •  Energy %d/%d" % [
			int(metrics.get("part_count", 0)), int(puzzle.get("par_parts", 1)),
			int(metrics.get("cycle_time", 0)), int(puzzle.get("par_cycle", 140)),
			int(metrics.get("energy_used", 0)), int(puzzle.get("par_energy", 25)),
		]
	return stars


func hide_victory_modal() -> void:
	if _victory_modal != null:
		_victory_modal.visible = false


func is_victory_modal_open() -> bool:
	return _victory_modal != null and _victory_modal.visible


func toggle_blueprint_modal() -> void:
	if _bp_modal != null:
		_bp_modal.visible = not _bp_modal.visible


func is_blueprint_modal_open() -> bool:
	return _bp_modal != null and _bp_modal.visible


func set_selected_part(part_type: String) -> void:
	selected_part_type = part_type
	for k in _part_btns.keys():
		var b: Button = _part_btns[k]
		b.modulate = Color(0.35, 0.92, 1.0) if k == part_type else Color(0.84, 0.88, 0.95)


func update_inventory(inv: Dictionary) -> void:
	part_inventory = inv.duplicate()
	for def in PART_DEFS:
		var ptype: String = str(def["type"])
		if _part_btns.has(ptype):
			var btn: Button = _part_btns[ptype]
			btn.text = "%s (x%d)" % [str(def["label"]), int(part_inventory.get(ptype, 0))]


func compute_star_rating(hists: Dictionary) -> int:
	var stars: int = 0
	for key in ["parts", "cycle", "energy"]:
		if hists.has(key) and bool((hists[key] as Dictionary).get("at_or_under_par", false)):
			stars += 1
	return stars


func update_sector(puzzle: Dictionary, metrics: Dictionary, bp_code: String) -> void:
	last_blueprint_code = bp_code
	last_histograms = OFParMetrics.build_histograms(metrics, puzzle)
	if _title_label != null:
		_title_label.text = "%s — %s" % [str(puzzle.get("id", "")), str(puzzle.get("name", ""))]
	if _status_label != null:
		var state_txt: String = "SOLVED" if bool(metrics.get("solved", false)) else "PLANNING"
		_status_label.text = "%s | %d/%d ORE" % [
			state_txt, int(metrics.get("captured", 0)), int(metrics.get("required", 0))
		]
	if _code_box != null:
		_code_box.text = bp_code
	for key in ["parts", "cycle", "energy"]:
		if last_histograms.has(key):
			_paint_gauge(key, last_histograms[key])


func _paint_gauge(key: String, hist: Dictionary) -> void:
	if not _gauge_segments.has(key):
		return
	var segs: Array = _gauge_segments[key]
	var actual: int = int(hist["actual"])
	var par_v: int = maxi(1, int(hist["par"]))
	var filled: int = clampi(int(round(float(actual) / float(par_v) * 4.0)), 0, 5)
	var under_par: bool = bool(hist["at_or_under_par"])
	var fill_col: Color = Color(0.133, 0.773, 0.369) if under_par else Color(0.957, 0.247, 0.369)
	for i in range(segs.size()):
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill_col if i < filled else Color(0.12, 0.17, 0.26, 0.85)
		sb.set_corner_radius_all(2)
		(segs[i] as Panel).add_theme_stylebox_override("panel", sb)
	(_gauge_labels[key] as Label).text = "%d/%d" % [actual, par_v]
	(_gauge_stars[key] as Label).modulate = (
		Color(0.98, 0.80, 0.08) if under_par else Color(0.35, 0.40, 0.48)
	)


func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

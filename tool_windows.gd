extends PanelContainer
## Small windows that stay open next to the page: rulers and guides, laser pointer, tape, graphs,
## calculator, timer and so on. Each is built the first time it is opened.

signal closed

const Tuning := preload("res://tuning.gd")
const FileBox := preload("res://file_box.gd")
const FineToggle := preload("res://fine_toggle.gd")
const NumPad := preload("res://num_pad.gd")
const Pages := preload("res://settings_pages.gd")
const SwatchRow := preload("res://swatch_row.gd")
const Aids := preload("res://page_aids.gd")
const Maths := preload("res://maths.gd")
const Graph := preload("res://graph.gd")
const PopupSheet := preload("res://popup_sheet.gd")
const TouchScroll := preload("res://touch_scroll.gd")

const ToolBox := preload("res://tool_box.gd")
const Elements := preload("res://elements.gd")
const ReferenceView := preload("res://reference_view.gd")
const LASER_COLORS := ["ff2d2d", "2dff5a", "3b82f6", "d946ef", "facc15", "ffffff"]
const TAPE_COLORS := ["f6b26b", "f9a8d4", "a7f3d0", "bfdbfe", "fde68a", "d6d3d1", "475569"]

var ws: Control
var kind := ""
var ui: Pages
var _box: VBoxContainer
var _drag := Vector2.INF
var _moved := false
var _scroller: ScrollContainer


func setup(workspace: Control, k: String) -> void:
	ws = workspace
	kind = k
	ui = Pages.new()
	ui.ws = ws
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size.x = 340
	add_theme_stylebox_override("panel", ws._make_hud_style(12, 12, 10))
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 7)
	add_child(_box)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.mouse_default_cursor_shape = Control.CURSOR_MOVE
	head.gui_input.connect(_on_head)
	_box.add_child(head)
	var l := Label.new()
	l.text = "Drawing Aids" if kind == "aids" else ToolBox.name_of(kind)
	l.add_theme_font_size_override("font_size", 16)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(l)
	var x := Button.new()
	UiIcons.apply_button_icon(x, "close", 16.0)
	x.flat = true
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(38, 34)
	x.tooltip_text = "Close"
	x.pressed.connect(close)
	head.add_child(x)
	# What does not fit on the screen can be scrolled.
	_scroller = ScrollContainer.new()
	_scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.add_child(_scroller)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 7)
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroller.add_child(_box)
	_box.minimum_size_changed.connect(func():
		if is_visible_in_tree() and not _fit_waits:
			_fit_waits = true
			(func():
				_fit_waits = false
				_refit()).call_deferred())
	call("_" + kind)
	TouchScroll.attach(_scroller)
	ui.sync()


func open() -> void:
	visible = true
	move_to_front()
	ui.sync()
	_refit()
	if not _moved:
		var area := get_parent_control().size
		position = Vector2(area.x - size.x - 14.0, minf(86.0, maxf(8.0, area.y - size.y - 8.0)))
	_keep_inside()
	_refit.call_deferred()


func close() -> void:
	visible = false
	closed.emit()


func _on_head(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_drag = get_global_mouse_position() - global_position if ev.pressed else Vector2.INF
	elif ev is InputEventMouseMotion and _drag != Vector2.INF:
		_moved = true
		global_position = get_global_mouse_position() - _drag
		_keep_inside()


func _keep_inside() -> void:
	var area := get_parent_control().size
	position = position.clamp(Vector2(6, 6), (area - size - Vector2(6, 6)).max(Vector2(6, 6)))


# After rows came or went.
var _fit_waits := false


func _refit() -> void:
	_scroller.custom_minimum_size.y = minf(_box.get_combined_minimum_size().y, get_parent_control().size.y - 96.0)
	reset_size()
	_keep_inside()


func _c() -> InkCanvas:
	return ws.get_active_canvas()


func _when(n: Control, cond: Callable) -> void:
	ui._sync.append(func():
		var on: bool = cond.call()
		if n.visible != on:
			n.visible = on
			_refit.call_deferred()
	)


# ---------------------------------------------------------------- Aids, laser, tape

func _snap() -> void:
	ui.snap_rows(_box)
	ui.hint(_box, "Hold Shift while drawing for fixed angles.")


func _set_aid(k: String, v: Variant) -> void:
	Aids.cfg[k] = v
	ws.workspace_settings["aids"] = Aids.cfg.duplicate()
	ws._save_aids_later()
	for cv in ws.canvases:
		if cv != null and cv.overlay != null:
			cv.overlay.queue_redraw()
	ws._sync_toolbar()


func _aid(k: String) -> Callable:
	return func() -> Variant: return Aids.value(k)


func _aid_slider(box: VBoxContainer, text: String, k: String, lo: float, hi: float, step: float, fmt: Callable) -> Control:
	var whole: bool = Aids.DEFAULTS[k] is int
	return ui.slider(box, text, lo, hi, step, _aid(k), func(v: float): _set_aid(k, int(v) if whole else v), fmt)["row"]


func _aid_toggle(box: VBoxContainer, text: String, k: String, tip := "") -> Control:
	return ui.toggle(box, text, _aid(k), func(on: bool): _set_aid(k, on), tip)


func _aids() -> void:
	var s := ui.card(_box, "Symmetry")
	_sym_rows(s, true)
	var r := ui.card(_box, "Rulers")
	for k: String in Aids.Instruments.LYING:
		ui.toggle(r, ToolBox.name_of(k), _aid(k), func(_on: bool): ws.toggle_tool_window(k), ToolBox.TOOLS[k][4])
	var g := ui.card(_box, "Guides")
	_guide_rows(g, true)
	_units(true)
	_to_middle()


func _to_middle() -> void:
	ui.button(_box, "Bring to the Middle", func():
		_c().aids.place(true)
		_c().overlay.queue_redraw()
	)


func _sym_rows(s: VBoxContainer, with_off: bool) -> void:
	ui.segment(s, "", ([[0, "Off"]] if with_off else []) + [[1, "Sides"], [2, "Up/Down"], [3, "Both"], [4, "Circle"]], _aid("sym"), func(v: int): _set_aid("sym", v))
	var ring := func() -> bool: return int(Aids.value("sym")) == 4
	_when(_aid_slider(s, "Parts", "sym_n", 2, 24, 1, Pages._num), ring)
	_when(_aid_toggle(s, "Mirrored", "sym_mirror", "Each part is mirrored as well"), ring)


func _sym() -> void:
	_sym_rows(_box, false)
	_to_middle()


func _guide_rows(r: VBoxContainer, with_off: bool) -> void:
	var names: Array = []
	for i in range(0 if with_off else 1, Aids.GUIDE_NAMES.size()):
		names.append([i, Aids.GUIDE_NAMES[i]])
	ui.choice(r, "Kind", names, _aid("guide"), func(v: int): _set_aid("guide", v))
	var kind_is := func(list: Array) -> Callable: return func() -> bool: return int(Aids.value("guide")) in list
	_when(_aid_toggle(r, "Snap to Guides", "guide_snap", "Lines follow the nearest direction"), kind_is.call([1, 2, 3, 4, 5, 6, 9]))
	_when(_aid_slider(r, "Strength", "guide_alpha", 0.1, 1.0, 0.05, Pages._pct), kind_is.call([1, 2, 3, 4, 5, 6, 7, 8, 9]))
	_when(_aid_slider(r, "Spacing", "guide_step", 12, 160, 2, Pages._px), kind_is.call([1, 2, 6, 9]))
	_when(_aid_slider(r, "Slant", "guide_slant", 30, 90, 1, func(v: float) -> String: return "%d°" % roundi(v)), kind_is.call([9]))


func _guide() -> void:
	_guide_rows(_box, false)
	_to_middle()


# What lengths are shown in. Shared by everything that measures.
func _units(titled := false) -> void:
	var m := ui.card(_box, "Lengths and Angles") if titled else ui.card(_box, "")
	_aid_toggle(m, "Show While Drawing", "measure", "Length and angle of every line you draw")
	var units: Array = []
	for i in Aids.UNITS.size():
		units.append([i, Aids.UNITS[i]])
	ui.choice(m, "Unit", units, _aid("unit"), func(v: int): _set_aid("unit", v))
	var h := ui.row(m, "One Unit Counts As")
	var sp := SpinBox.new()
	sp.min_value = 0.0001
	sp.max_value = 100000.0
	sp.step = 0.0001
	sp.custom_minimum_size.x = 110
	sp.tooltip_text = "For drawings to scale"
	NumPad.hook(sp.get_line_edit(), sp.min_value, sp.max_value, 1.0)
	sp.value_changed.connect(func(v: float):
		if not ui._busy:
			_set_aid("unit_size", v)
	)
	h.add_child(sp)
	ui._sync.append(func(): sp.set_value_no_signal(float(Aids.value("unit_size"))))


func _put_away() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	_box.add_child(h)
	ui.button(h, "To the Middle", func():
		_c().aids.tools.at.erase(kind)
		_c().aids.place()
		_c().overlay.queue_redraw()
	)
	ui.button(h, "Put Away", func():
		if Aids.value(kind):
			ws.toggle_tool_window(kind)
		else:
			close()
	)


func _turn_row() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	_box.add_child(h)
	for d: int in [0, 30, 45, 60, 90]:
		ui.button(h, "%d°" % d, func():
			_c().aids.tools.deg[kind] = fposmod(-float(d), 360.0)
			_c().overlay.queue_redraw()
		)


func _ruler() -> void:
	_aid_slider(_box, "Length", "ruler_len", 260, 1600, 20, Pages._px)
	_turn_row()
	_units()
	ui.hint(_box, "Two fingers turn it. The pen follows the nearer edge.")
	_put_away()


func _triangle() -> void:
	ui.segment(_box, "", [[0, Aids.Instruments.TRI_NAMES[0]], [1, Aids.Instruments.TRI_NAMES[1]]], _aid("tri_kind"), func(v: int): _set_aid("tri_kind", v))
	_aid_slider(_box, "Size", "tri_size", 240, 1100, 20, Pages._px)
	_turn_row()
	_units()
	_put_away()


func _protractor() -> void:
	ui.segment(_box, "", [[false, "Half"], [true, "Full Circle"]], _aid("prot_full"), func(v: bool): _set_aid("prot_full", v))
	_aid_slider(_box, "Size", "prot_size", 240, 1000, 20, Pages._px)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	_box.add_child(h)
	for d: int in [30, 45, 60, 90, 120]:
		ui.button(h, "%d°" % d, func():
			_c().aids.tools.arm = d
			_c().overlay.queue_redraw()
		)
	ui.hint(_box, "Move the colored arm to an angle, then draw along it.")
	_put_away()


func _compass() -> void:
	var h := ui.row(_box, "Radius")
	var e := _line_edit("", "2.5", func(_t: String): pass)
	e.custom_minimum_size.x = 120
	e.size_flags_horizontal = Control.SIZE_SHRINK_END
	e.text_submitted.connect(func(t: String):
		var v := _number(t, 0.0)
		if v > 0.0:
			var a: Aids = _c().aids
			a.tools.radius = v * float(a.scale_of_unit()[0]) / float(Aids.value("unit_size"))
			_c().overlay.queue_redraw()
	)
	h.add_child(e)
	ui._sync.append(func():
		if not e.has_focus():
			e.text = _c().aids.length_text(_c().aids.tools.radius).get_slice(" ", 0)
	)
	ui.button(_box, "Draw the Circle", func(): _c().aids.draw_whole("compass"), "shape_circle")
	_units()
	_put_away()


func _curve() -> void:
	var names: Array = []
	for i in 3:
		names.append([i, Aids.Instruments.CURVE_NAMES[i]])
	ui.segment(_box, "", names, _aid("curve_kind"), func(v: int): _set_aid("curve_kind", v))
	_when(_aid_slider(_box, "Size", "french_size", 160, 1200, 10, Pages._px), func() -> bool: return int(Aids.value("curve_kind")) == 2)
	ui.button(_box, "Draw All of It", func(): _c().aids.draw_whole("curve"), "pen")
	_put_away()


func _gauge() -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 18)
	_box.add_child(g)
	var labels: Array[Label] = []
	for i in 10:
		var l := Label.new()
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if i % 2 == 0:
			l.modulate.a = 0.7
		else:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		g.add_child(l)
		labels.append(l)
	ui._sync.append(func():
		var lines: Array = _c().aids.gauge_lines()
		for i in 5:
			for k in 2:
				labels[i * 2 + k].visible = i < lines.size()
				labels[i * 2 + k].text = lines[i][k] if i < lines.size() else ""
		_refit.call_deferred()
	)
	var none := Label.new()
	none.text = "Draw from one place to another, or tap a line."
	none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	none.custom_minimum_size.x = 316
	_box.add_child(none)
	_when(none, func() -> bool: return _c().aids.gauges.is_empty())
	var h := ui.row(_box, "This Length Is Really")
	var e := _line_edit("", "12", func(_t: String): pass)
	e.custom_minimum_size.x = 100
	e.size_flags_horizontal = Control.SIZE_SHRINK_END
	e.tooltip_text = "Sets the scale for everything you measure"
	e.text_submitted.connect(func(t: String):
		_c().aids.set_scale(_number(t, 0.0))
		e.text = ""
		ui.sync()
	)
	h.add_child(e)
	_when(h, func() -> bool: return not _c().aids.gauges.is_empty())
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", 6)
	_box.add_child(b)
	ui.button(b, "Put on Page", func():
		_c().aids.gauges_to_page()
		ui.sync()
	, "check")
	ui.button(b, "Clear", func():
		_c().aids.gauges = []
		_c().aids.gauge_text = ""
		_c().overlay.queue_redraw()
		ui.sync()
	)
	_when(b, func() -> bool: return not _c().aids.gauges.is_empty())
	_units()


func _spot() -> void:
	ui.segment(_box, "", [[0, "Circle"], [1, "Reading Line"]], _aid("spot_kind"), func(v: int): _set_aid("spot_kind", v))
	_aid_slider(_box, "Size", "spot_size", 40, 500, 10, Pages._px)
	_aid_slider(_box, "Darkness", "spot_dark", 0.2, 1.0, 0.02, Pages._pct)


func _swatches(k: String, colors: Array) -> void:
	var sw := SwatchRow.new()
	_box.add_child(sw)
	sw.picked.connect(func(hex: String):
		_set_aid(k, hex)
		ui.sync()
	)
	ui._sync.append(func():
		var pal: Dictionary = ws._get_active_theme_def()
		sw.setup(colors, str(Aids.value(k)), Color(pal["accent"], 1.0), pal["text"], 36.0)
	)


func _laser() -> void:
	_swatches("laser_color", LASER_COLORS)
	_aid_slider(_box, "Size", "laser_size", 2.0, 16.0, 0.5, func(v: float) -> String: return "%.1f" % v)
	_aid_slider(_box, "Stays For", "laser_secs", 0.3, 10.0, 0.1, func(v: float) -> String: return "%.1f s" % v)


func _tape() -> void:
	_swatches("tape_color", TAPE_COLORS)
	_aid_slider(_box, "Width", "tape_size", 8.0, 120.0, 2.0, Pages._num)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	_box.add_child(h)
	ui.button(h, "Cover All", func(): _c().aids.set_tapes(_c().aids.tapes(), true))
	ui.button(h, "Uncover All", func(): _c().aids.set_tapes(_c().aids.tapes(), false))
	ui.button(_box, "Practice", func(): ws.toggle_tool_window("practice"))
	ui.hint(_box, "Tap tape to look under it. Practice goes through it and asks again when it is time.")


# ---------------------------------------------------------------- Graph

var _g := {"data_mode": false, "x0": "-5", "x1": "5", "y0": "", "y1": "", "grid": true, "numbers": true, "special": false, "equal": false, "fit": 0, "size": 480.0, "data": "", "let_a": 1.0, "let_b": 1.0, "let_c": 1.0}
var _funcs: Array = ["x^2 - 3"]
var _rows: VBoxContainer
var _msg: Label
var _view: Control
var _made: Graph


func _line_edit(text: String, hint_text: String, cb: Callable) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = hint_text
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.custom_minimum_size.y = 36
	e.text_changed.connect(cb)
	return e


func _graph() -> void:
	var saved: Variant = ws.workspace_settings.get("graph")
	if saved is Dictionary:
		for k: String in _g:
			if typeof(saved.get(k)) == typeof(_g[k]):
				_g[k] = saved[k]
		if saved.get("funcs") is Array and not (saved["funcs"] as Array).is_empty():
			_funcs = (saved["funcs"] as Array).map(func(v: Variant) -> String: return str(v))
	_view = Control.new()
	_view.custom_minimum_size = Vector2(316, 212)
	_view.clip_contents = true
	_view.draw.connect(_draw_graph)
	_view.gui_input.connect(_on_graph_input)
	_view.tooltip_text = "Drag to move, pinch or scroll to zoom"
	_box.add_child(_view)
	ui.segment(_box, "", [[false, "Formulas"], [true, "Measured Points"]], func() -> bool: return _g["data_mode"], func(v: bool): _graph_set("data_mode", v))
	var fs := VBoxContainer.new()
	fs.add_theme_constant_override("separation", 5)
	_box.add_child(fs)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 5)
	fs.add_child(_rows)
	_fill_rows()
	ui.button(fs, "Add Formula", func():
		if _funcs.size() < 6:
			_funcs.append("")
			_fill_rows()
			_refit.call_deferred()
	, "plus")
	for k: String in ["a", "b", "c"]:
		_when(ui.slider(fs, k, -10.0, 10.0, 0.1, func() -> float: return float(_g["let_" + k]), func(v: float): _graph_set("let_" + k, snappedf(v, 0.1)), func(v: float) -> String: return "%.1f" % v)["row"], func() -> bool: return _funcs.any(func(t: String) -> bool: return _letter(k).search(t) != null))
	ui.hint(fs, "Also r = 1 + cos(t), or a x^2 + b with sliders")
	_when(fs, func() -> bool: return not _g["data_mode"])
	var ds := VBoxContainer.new()
	_box.add_child(ds)
	var te := TextEdit.new()
	te.placeholder_text = "1  2.1\n2  3.9\n3  6.2"
	te.text = _g["data"]
	te.custom_minimum_size.y = 110
	te.text_changed.connect(func(): _graph_set("data", te.text))
	ds.add_child(te)
	ui.segment(ds, "", [[0, "Points"], [1, "Line"], [2, "Parabola"], [3, "Exponential"]], func() -> int: return int(_g["fit"]), func(v: int): _graph_set("fit", v))
	_when(ds, func() -> bool: return _g["data_mode"])
	var rg := GridContainer.new()
	rg.columns = 4
	rg.add_theme_constant_override("h_separation", 6)
	_box.add_child(rg)
	for e in [["x from", "x0", "-5"], ["to", "x1", "5"], ["y from", "y0", "Auto"], ["to", "y1", "Auto"]]:
		var l := Label.new()
		l.text = e[0]
		rg.add_child(l)
		_ends[e[1]] = _line_edit(_g[e[1]], e[2], func(t: String): _graph_set(e[1], t))
		rg.add_child(_ends[e[1]])
		if (e[1] as String).begins_with("x"):
			for n in [l, rg.get_child(-1)]:
				_when(n, func() -> bool: return not _g["data_mode"])
	var ch := GridContainer.new()
	ch.columns = 2
	ch.add_theme_constant_override("h_separation", 18)
	_box.add_child(ch)
	for e in [["Grid", "grid"], ["Numbers", "numbers"], ["Zeros and Turns", "special"], ["Same Scale", "equal"]]:
		var b := FineToggle.new()
		b.text = e[0]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggled.connect(func(on: bool):
			if not ui._busy:
				_graph_set(e[1], on)
		)
		ch.add_child(b)
		ui._sync.append(func(): b.set_pressed_no_signal(_g[e[1]]))
	ui.slider(_box, "Width", 200, 1200, 20, func() -> float: return _g["size"], func(v: float): _graph_set("size", v), Pages._num)
	_msg = Label.new()
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.custom_minimum_size.x = 316
	_msg.add_theme_font_size_override("font_size", 13)
	_box.add_child(_msg)
	ui.button(_box, "Put on Page", _place_graph, "check")
	ui._sync.append(_plot)


func _graph_colors() -> Array:
	var out: Array = []
	for col: Color in ws.palette_colors:
		if col.get_luminance() > 0.03 and col.get_luminance() < 0.75:
			out.append(col)
	return out if not out.is_empty() else [Color("2563eb"), Color("dc2626"), Color("16a34a")]


func _fill_rows() -> void:
	for ch in _rows.get_children():
		_rows.remove_child(ch)
		ch.queue_free()
	for i in _funcs.size():
		var h := HBoxContainer.new()
		var dot := Control.new()
		dot.custom_minimum_size = Vector2(18, 0)
		dot.draw.connect(func():
			var cs := _graph_colors()
			dot.draw_circle(Vector2(8, dot.size.y * 0.5), 6.0, cs[i % cs.size()], true, -1.0, true)
		)
		h.add_child(dot)
		h.add_child(_line_edit(_funcs[i], "sin(x) / x", func(t: String):
			_funcs[i] = t
			_graph_set("", null)
			ui.sync()
		))
		var x := Button.new()
		UiIcons.apply_button_icon(x, "close", 12.0)
		x.flat = true
		x.focus_mode = Control.FOCUS_NONE
		x.custom_minimum_size.x = 32
		x.pressed.connect(func():
			_funcs.remove_at(i)
			if _funcs.is_empty():
				_funcs = [""]
			_fill_rows()
			_graph_set("", null)
			_refit.call_deferred()
		)
		h.add_child(x)
		_rows.add_child(h)


## Shows this function, next to those that are there unless none is used.
func take_formula(f: String) -> void:
	if not f in _funcs:
		var at := _funcs.find("")
		if at >= 0:
			_funcs[at] = f
		elif _funcs.size() < 6:
			_funcs.append(f)
		else:
			_funcs[5] = f
	_graph_set("data_mode", false)
	_fill_rows()
	_graph_set("", null)
	_refit.call_deferred()


func _graph_set(k: String, v: Variant) -> void:
	if k != "":
		_g[k] = v
	var keep := _g.duplicate()
	keep["funcs"] = _funcs.duplicate()
	ws.workspace_settings["graph"] = keep
	ws._save_aids_later()
	if k == "data_mode":
		ui.sync()
	else:
		_plot()


func _number(t: String, def: float) -> float:
	var m := Maths.new()
	return m.value() if t.strip_edges() != "" and m.parse(t) else def


func _plot() -> void:
	if _view == null:
		return
	var c := _c()
	var cs := _graph_colors()
	var funcs := []
	if not _g["data_mode"]:
		for i in _funcs.size():
			var t: String = _funcs[i]
			for k: String in ["a", "b", "c"]:
				t = _letter(k).sub(t, "(%s)" % str(_g["let_" + k]), true)
			funcs.append([t, cs[i % cs.size()]])
	var g := Graph.new()
	var wide := float(_g["size"])
	var ok := g.build({"size": Vector2(wide, roundf(wide * 0.66)), "x0": _number(_g["x0"], -5.0), "x1": _number(_g["x1"], 5.0), "y0": _number(_g["y0"], NAN), "y1": _number(_g["y1"], NAN),
		"funcs": funcs, "data": _g["data"] if _g["data_mode"] else "", "fit": _g["fit"], "grid": _g["grid"], "numbers": _g["numbers"], "special": _g["special"], "equal": _g["equal"],
		"ink": Color(0.12, 0.14, 0.18), "dot_color": cs[0], "fit_color": cs[mini(1, cs.size() - 1)], "width": clampf(wide / 220.0, 1.6, 3.2), "font": clampf(wide / 36.0, 10.0, 20.0)})
	_made = g if ok else null
	_msg.text = g.error if g.error != "" else g.fit_text
	_msg.visible = _msg.text != ""
	_view.queue_redraw()
	if c != null:
		_refit.call_deferred()


# A letter that stands for a number, not one inside a name.
static func _letter(k: String) -> RegEx:
	return RegEx.create_from_string("(?<![A-Za-z_])%s(?![A-Za-z_0-9(])" % k)


var _pinch := {}


func _on_graph_input(ev: InputEvent) -> void:
	if _made == null or _g["data_mode"]:
		return
	var span := Vector2(_made._x1 - _made._x0, _made._y1 - _made._y0)
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_pinch[ev.index] = ev.position
		else:
			_pinch.erase(ev.index)
	elif ev is InputEventScreenDrag and _pinch.size() == 2 and _pinch.has(ev.index):
		var ids: Array = _pinch.keys()
		var was: float = (_pinch[ids[0]] as Vector2).distance_to(_pinch[ids[1]])
		_pinch[ev.index] = ev.position
		_graph_zoom(was / maxf((_pinch[ids[0]] as Vector2).distance_to(_pinch[ids[1]]), 1.0), ((_pinch[ids[0]] as Vector2) + _pinch[ids[1]]) * 0.5)
	elif ev is InputEventMagnifyGesture:
		_graph_zoom(1.0 / ev.factor, ev.position)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_graph_zoom(0.85 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.85, ev.position)
	elif ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT and _pinch.size() < 2:
		var by: Vector2 = ev.relative / Vector2(_view.size.x - 34.0, _view.size.y - 30.0) * span
		_graph_area(_made._x0 - by.x, _made._x1 - by.x, _made._y0 + by.y, _made._y1 + by.y)
	else:
		return
	_view.accept_event()


func _graph_zoom(k: float, p: Vector2) -> void:
	var f := ((p - Vector2(17, 15)) / Vector2(_view.size.x - 34.0, _view.size.y - 30.0)).clamp(Vector2.ZERO, Vector2.ONE)
	var m := Vector2(lerpf(_made._x0, _made._x1, f.x), lerpf(_made._y1, _made._y0, f.y))
	_graph_area(m.x + (_made._x0 - m.x) * k, m.x + (_made._x1 - m.x) * k, m.y + (_made._y0 - m.y) * k, m.y + (_made._y1 - m.y) * k)


func _graph_area(x0: float, x1: float, y0: float, y1: float) -> void:
	if x1 - x0 < 1e-6 or x1 - x0 > 1e7:
		return
	var d := maxi(0, 3 - int(floorf(log(x1 - x0) / log(10.0))))
	for e: Array in [["x0", x0], ["x1", x1], ["y0", y0], ["y1", y1]]:
		_g[e[0]] = str(snappedf(e[1], pow(10.0, -d)))
		if _ends.has(e[0]):
			(_ends[e[0]] as LineEdit).text = _g[e[0]]
	_graph_set("", null)


var _ends := {}


func _draw_graph() -> void:
	var c := _c()
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.bg_color = ws._sample_paper(c)
	sb.set_corner_radius_all(UiIcons.soft(6))
	_view.draw_style_box(sb, Rect2(Vector2.ZERO, _view.size))
	if _made == null:
		return
	var wide := float(_g["size"])
	var k := minf((_view.size.x - 34.0) / wide, (_view.size.y - 30.0) / (wide * 0.66))
	var off := Vector2((_view.size.x - wide * k) * 0.5, 16.0)
	_view.draw_set_transform(off, 0.0, Vector2(k, k))
	for s in _made.strokes:
		var col := InkCanvas.dark_adapt_color(s.color) if c.dark_mode else s.color
		if s.points.size() > 1:
			if s.points[0].distance_to(s.points[-1]) < 0.1 and s.points.size() == 2:
				_view.draw_circle(s.points[0], s.widths[0] * 0.5, col, true, -1.0, true)
			else:
				_view.draw_polyline(s.points, Color(col, clampf(s.widths[0] * k / 0.9, 0.25, 1.0)), maxf(s.widths[0], 0.9 / k), true)
	_view.draw_set_transform(Vector2.ZERO)
	var f := get_theme_default_font() if get_theme_default_font() != null else ThemeDB.fallback_font
	for t: Array in _made.texts:
		var fs := maxi(8, roundi(float(t[2]) * k))
		var tw := f.get_string_size(t[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_view.draw_string(f, off + t[1] * k + Vector2(-tw * 0.5 * int(t[4]), fs), t[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, InkCanvas.dark_adapt_color(t[3]) if c.dark_mode else t[3])


func _place_graph() -> void:
	var c := _c()
	if _made == null or c == null:
		return
	var texts: Array[NoteText] = []
	for t: Array in _made.texts:
		var n := NoteText.create(t[1], t[0], t[2], t[3])
		n.position.x -= n.size.x * 0.5 * int(t[4])
		n.recalculate_size()
		texts.append(n)
	if _made.fit_text != "" and _g["data_mode"]:
		texts.append(NoteText.create(Vector2(float(_g["size"]) * 0.06, -6.0), _made.fit_text, clampf(float(_g["size"]) / 32.0, 11.0, 22.0), Color(0.12, 0.14, 0.18)))
	c.insert_items(_made.strokes, texts, c.to_world(Vector2(c.view_px.x * 0.4, c.view_px.y * 0.5)) - Vector2(float(_g["size"]), float(_g["size"]) * 0.66) * 0.5)
	_plot()


# ---------------------------------------------------------------- Calculator

var _entry: LineEdit
var _out: Label
var _past: VBoxContainer
var _scroll: ScrollContainer
var _vars := {"ans": 0.0}
var _maths := Maths.new()

const KEYS := [["2nd", "sin(", "cos(", "tan(", "ln(", "log("], ["7", "8", "9", "/", "(", ")"], ["4", "5", "6", "*", "^", "sqrt("], ["1", "2", "3", "-", "^2", "pi"], ["0", ".", "E", "+", "%", "!"], ["x", "=", "ans", "<", ">", "del"]]
const OTHER := {"sin(": "asin(", "cos(": "acos(", "tan(": "atan(", "ln(": "exp(", "log(": "10^(", "sqrt(": "cbrt(", "^2": "^(-1)", "pi": "e"}
const KEY_NAMES := {"*": "×", "/": "÷", "sqrt(": "√", "sin(": "sin", "cos(": "cos", "tan(": "tan", "ln(": "ln", "log(": "log", "E": "EE", "-": "−", "asin(": "sin⁻¹", "acos(": "cos⁻¹", "atan(": "tan⁻¹", "exp(": "eˣ", "10^(": "10ˣ", "cbrt(": "∛", "^2": "x²", "^(-1)": "x⁻¹", "pi": "π", "<": "◀", ">": "▶", "del": "⌫"}


func _calc() -> void:
	_maths.degrees = bool(ws.workspace_settings.get("calc_degrees", false))
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size.y = 108
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.add_child(_scroll)
	TouchScroll.attach(_scroll)
	_past = VBoxContainer.new()
	_past.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_past.alignment = BoxContainer.ALIGNMENT_END
	_past.add_theme_constant_override("separation", 0)
	_scroll.add_child(_past)
	_entry = _line_edit("", "2(3 + 4)^2 or 2x + 3 = 7", func(_t: String): _show_answer())
	_entry.add_theme_font_size_override("font_size", 18)
	_entry.keep_editing_on_text_submit = true
	_entry.text_submitted.connect(func(_t: String): _enter())
	_box.add_child(_entry)
	_out = Label.new()
	_out.add_theme_font_size_override("font_size", 22)
	_out.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_out.clip_text = true
	_out.custom_minimum_size.y = 32
	_box.add_child(_out)
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	_box.add_child(g)
	for line: Array in KEYS:
		for k: String in line:
			var b := ui.button(g, KEY_NAMES.get(k, k), func(): _key(OTHER.get(k, k) if _second else k))
			b.custom_minimum_size = Vector2(0, 44)
			b.add_theme_font_size_override("font_size", 16)
			b.set_meta("tile", true)
			if k in ["<", ">", "del"]:
				UiIcons.repeat_while_held(b, func(): _key(k))
			if OTHER.has(k):
				ui._sync.append(func(): b.text = KEY_NAMES.get(OTHER[k] if _second else k, OTHER[k] if _second else k))
			elif k == "2nd":
				b.tooltip_text = "Inverse functions"
				ui._sync.append(func(): ws._mark_choice(b, _second))
			elif k == "x":
				b.tooltip_text = "Unknown, as in 2x + 3 = 7"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	_box.add_child(h)
	var deg := ui.button(h, "", func():
		_maths.degrees = not _maths.degrees
		ws.workspace_settings["calc_degrees"] = _maths.degrees
		ws._save_aids_later()
		ui.sync()
		_show_answer()
	)
	deg.tooltip_text = "Degrees or radians"
	ui._sync.append(func(): deg.text = "Deg" if _maths.degrees else "Rad")
	var con := ui.button(h, "Constants", func(): pass)
	con.pressed.connect(func():
		var items: Array = []
		for k: String in Maths.CONSTANTS:
			if not k in ["tau", "phi"]:
				items.append([k, "", "%s   %s" % [k, Maths.CONSTANTS[k][1]]])
		var s := PopupSheet.open(ws.canvas_area, con.get_global_rect(), ws._get_active_theme_def(), items.slice(0, 13), [], "", "", self)
		s.chosen.connect(_type)
	)
	var cl := ui.button(h, "C", func():
		_entry.text = ""
		_show_answer()
	)
	cl.tooltip_text = "Clear"
	var eq := ui.button(h, "=", _enter)
	ui._sync.append(func(): ws._mark_choice(eq, true))
	for b in h.get_children():
		b.custom_minimum_size.y = 40
	_out.mouse_filter = Control.MOUSE_FILTER_STOP
	_out.gui_input.connect(func(ev: InputEvent):
		# As a fraction and back.
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_as_fraction = not _as_fraction
			_show_answer()
	)
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 6)
	_box.add_child(low)
	ui.button(low, "Copy", func():
		var t := _out.text if _out.text != "" else (str(_past.get_child(-1).get_meta("line")).get_slice(" = ", 1) if _past.get_child_count() > 0 else "")
		if t != "":
			DisplayServer.clipboard_set(t)
			ws._assist.notify_user("Copied")
	, "copy")
	ui.button(low, "Put on Page", func():
		var a := _solved(_entry.text)
		if a[0] == "" and _past.get_child_count() == 0:
			return
		var t := _written(_entry.text.strip_edges(), a) if a[0] != "" else str(_past.get_child(-1).get_meta("line"))
		var c := _c()
		var n := NoteText.create(Vector2.ZERO, t, c.text_size, c._safe_color(c.color_index))
		var list: Array[NoteText] = [n]
		c.insert_items([], list, c.to_world(Vector2(c.view_px.x * 0.4, c.view_px.y * 0.5)) - n.size * 0.5)
	, "text")
	visibility_changed.connect(func():
		if visible and not DisplayServer.is_touchscreen_available():
			_entry.grab_focus.call_deferred()
	)


var _second := false
var _as_fraction := false


func _key(k: String) -> void:
	match k:
		"2nd":
			_second = not _second
			ui.sync()
		"<": _entry.caret_column = maxi(0, _caret() - 1)
		">": _entry.caret_column = mini(_entry.text.length(), _caret() + 1)
		"del":
			var at := _caret()
			if at > 0:
				# A function goes with its bracket.
				var n := 1
				for f: String in Maths.FUNCS:
					if _entry.text.substr(0, at).ends_with(f + "("):
						n = maxi(n, f.length() + 1)
				_entry.text = _entry.text.erase(at - n, n)
				_entry.caret_column = at - n
				_at_caret = at - n
				_show_answer()
			return
		_: _type(k)
	if k in ["<", ">"]:
		_at_caret = _entry.caret_column


# Keys on the screen work without the text field being in use, so it has to be kept in mind.
var _at_caret := -1


func _caret() -> int:
	if _entry.has_focus():
		return _entry.caret_column
	return clampi(_at_caret, 0, _entry.text.length()) if _at_caret >= 0 else _entry.text.length()


# The line together with what came out.
func _written(t: String, a: Array) -> String:
	return "%s   %s" % [t, a[0]] if a.size() > 2 else "%s = %s" % [t, a[0]]


# The answer to a line, or what x has to be.
func _solved(t: String) -> Array:
	if t.count("=") == 1 and not t.strip_edges().ends_with("="):
		var r := _maths.solve(t, _vars)
		if r[0] != "":
			return [r[0], r[1], true]
		return ["", NAN]
	return _maths.answer(t, _vars)


func _type(k: String) -> void:
	var at := _caret()
	if _entry.text == "" and k in ["+", "*", "/", "^", "^2", "^(-1)", "!", "%"]:
		k = "ans " + k
		at = 0
	_entry.text = _entry.text.insert(at, k)
	_entry.caret_column = at + k.length()
	_at_caret = at + k.length()
	_show_answer()


# "a = 5" keeps a value under a name.
func _named(t: String) -> Array:
	var i := t.find("=")
	if i > 0:
		var n := t.substr(0, i).strip_edges()
		if n != "x" and n.is_valid_identifier() and not Maths.CONSTANTS.has(n) and not Maths.FUNCS.has(n.to_lower()) and t.substr(i + 1).strip_edges() != "":
			return [n, t.substr(i + 1)]
	return ["", t]


func _show_answer() -> void:
	var n := _named(_entry.text)
	var a := _solved(n[1])
	_out.text = str(a[0]) if a[0] != "" else ""
	if _as_fraction and a.size() == 2 and a[0] != "":
		var f := Maths.fraction(a[1])
		_out.text = f if f != "" else _out.text
	_out.tooltip_text = _maths.error if _maths.error != "" else "Tap for a fraction"


func _enter() -> void:
	var t := _entry.text.strip_edges()
	if t == "":
		return
	var n := _named(t)
	var a := _solved(n[1])
	if a[0] == "":
		_out.text = ""
		ws._assist.notify_user(_maths.error)
		return
	_vars["ans"] = a[1]
	if n[0] != "":
		_vars[n[0]] = a[1]
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.clip_text = true
	b.text = _written(t, a)
	b.set_meta("line", b.text)
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(func():
		_entry.text = t
		_entry.caret_column = t.length()
		_at_caret = -1
		_show_answer()
	)
	_past.add_child(b)
	if _past.get_child_count() > 60:
		_past.get_child(0).queue_free()
	_entry.text = ""
	_at_caret = -1
	_out.text = a[0]
	await get_tree().process_frame
	_scroll.scroll_vertical = 999999


# ---------------------------------------------------------------- Timer

var _mode := "focus"                     # "focus", "break", "down" or "watch"
var _run := false
var _left := 25.0 * 60.0                 # seconds to go, or gone by for the stopwatch
var _stamp := 0
var _rounds := 0
var _clock: Label
var _tick: Timer
var _go: Button


func _timer() -> void:
	_clock = Label.new()
	_clock.set_meta("big", true)
	_clock.add_theme_font_size_override("font_size", 44)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_clock)
	ui.segment(_box, "", [["focus", "Focus"], ["break", "Break"], ["down", "Countdown"], ["watch", "Stopwatch"]], func() -> String: return _mode, _set_mode)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	_box.add_child(h)
	_go = ui.button(h, "Start", func(): _set_running(not _run))
	ui.button(h, "Reset", func():
		_laps.clear()
		_set_mode(_mode)
	)
	var lap := ui.button(h, "Lap", func():
		if _run:
			_laps.append(_left)
			_show_laps()
	)
	_when(lap, func() -> bool: return _mode == "watch")
	_lap_box = Label.new()
	_lap_box.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_lap_box)
	_when(_lap_box, func() -> bool: return _mode == "watch" and not _laps.is_empty())
	var quick := HBoxContainer.new()
	Tuning.btn_row(quick)
	_box.add_child(quick)
	for m: int in [1, 3, 5, 10, 15, 30, 60]:
		var qb := ui.button(quick, str(m), func():
			ws.workspace_settings["down_min"] = m
			ws._save_aids_later()
			_set_mode("down")
			_set_running(true)
			ui.sync()
		)
		qb.tooltip_text = "%d minutes" % m
	_when(quick, func() -> bool: return _mode == "down")
	for e in [["Focus", "focus_min", 25, 120, ["focus", "break"]], ["Break", "break_min", 5, 30, ["focus", "break"]], ["Long Break", "long_min", 15, 60, ["focus", "break"]], ["Minutes", "down_min", 10, 180, ["down"]]]:
		_when(ui.slider(_box, e[0], 1, e[3], 1, func() -> float: return float(ws.workspace_settings.get(e[1], e[2])), func(v: float):
			ws.workspace_settings[e[1]] = int(v)
			ws._save_aids_later()
			if not _run:
				_set_mode(_mode)
		, func(v: float) -> String: return "%d min" % roundi(v))["row"], func() -> bool: return _mode in e[4])
	_when(ui.toggle(_box, "Sound", func() -> bool: return bool(ws.workspace_settings.get("timer_sound", true)), func(on: bool):
		ws.workspace_settings["timer_sound"] = on
		ws._save_aids_later()
	), func() -> bool: return _mode != "watch")
	var by_itself := ui.toggle(_box, "Next One Starts by Itself", func() -> bool: return bool(ws.workspace_settings.get("timer_goes_on", false)), func(on: bool):
		ws.workspace_settings["timer_goes_on"] = on
		ws._save_aids_later()
	, "Focus and breaks follow each other. Every fourth break is a long one")
	_when(by_itself, func() -> bool: return _mode in ["focus", "break"])
	var spots: Array = []
	for i in 3:
		spots.append([i, ["Never", "While It Runs", "Always"][i]])
	ui.segment(_box, "On the Page", spots, func() -> int: return roundi(Tuning.timer_shown), func(v: int):
		ws._need_settings()._set_tune("timer_shown", v)
		_sync_chip()
	)
	_when(ui.slider(_box, "Size on the Page", 0.7, 2.5, 0.05, func() -> float: return Tuning.timer_size, func(v: float):
		ws._need_settings()._set_tune("timer_size", v)
		_sync_chip()
	, func(v: float) -> String: return "%d%%" % roundi(v * 100.0))["row"], func() -> bool: return Tuning.timer_shown > 0.5)
	_study = VBoxContainer.new()
	_study.add_theme_constant_override("separation", 3)
	_box.add_child(_study)
	_when(_study, func() -> bool: return _mode in ["focus", "break"] and bool(ws.workspace_settings.get("time_log", true)))
	visibility_changed.connect(func():
		if visible:
			_show_study()
		_sync_chip()
	)
	_show_study()
	_tick = Timer.new()
	_tick.wait_time = 0.25
	_tick.timeout.connect(_on_tick)
	add_child(_tick)
	_set_mode("focus")


func _set_mode(m: String) -> void:
	_mode = m
	_set_running(false)
	_left = 0.0 if m == "watch" else 60.0 * float(ws.workspace_settings.get(m + "_min", {"focus": 25, "break": 5, "down": 10}[m]))
	_show_time()
	_show_laps()


# ---- What is left, small in the corner while the window is closed

const StudyLog := preload("res://study_log.gd")
var _chip: Button
var _study: VBoxContainer


func _sync_chip() -> void:
	var kind := roundi(Tuning.timer_shown)
	var on := kind == 2 or (kind == 1 and _run and not visible)
	if _chip == null:
		if not on:
			return
		_chip = Button.new()
		_chip.focus_mode = Control.FOCUS_NONE
		_chip.tooltip_text = "Tap to open the timer, drag to put it somewhere else"
		_chip.z_index = 2
		_chip.gui_input.connect(_on_chip)
		get_parent().add_child(_chip)
		get_parent_control().resized.connect(_place_chip)
	_chip.visible = on
	if not on:
		return
	var k := Tuning.timer_size
	UiIcons.apply_button_icon(_chip, "timer", 15.0 * k, _clock.text)
	_chip.add_theme_font_size_override("font_size", roundi(15.0 * k))
	_chip.modulate.a = 1.0 if _run else 0.6
	if _chip.get_meta("size", 0.0) != k:
		_chip.set_meta("size", k)
		var look: StyleBox = ws._make_hud_style(roundi(10 * k), roundi(6 * k), roundi(4 * k))
		for st: String in ["normal", "hover", "pressed"]:
			_chip.add_theme_stylebox_override(st, look)
	_chip.custom_minimum_size = Vector2(88, 36) * k
	_chip.reset_size()
	if _chip_from == Vector2.INF:
		_place_chip()


var _chip_from := Vector2.INF            # where it was taken hold of
var _chip_moved := false


# Its place is kept as a part of the free room, so it stays at its edge when the window changes.
func _place_chip() -> void:
	if _chip == null or _chip_from != Vector2.INF:
		return
	var free := (get_parent_control().size - _chip.size - Vector2(28, 28)).max(Vector2.ONE)
	_chip.position = (Vector2(14, 14) + free * Vector2(float(ws.workspace_settings.get("timer_x", 0.0)), float(ws.workspace_settings.get("timer_y", 1.0)))).round()


func _on_chip(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_chip_from = ev.position
			_chip_moved = false
			return
		_chip_from = Vector2.INF
		if not _chip_moved:
			ws._open_tool_window("timer")
			return
		var free := (get_parent_control().size - _chip.size - Vector2(28, 28)).max(Vector2.ONE)
		var at := ((_chip.position - Vector2(14, 14)) / free).clamp(Vector2.ZERO, Vector2.ONE)
		# Edges and the middle hold it.
		for i in 2:
			for to: float in [0.0, 0.5, 1.0]:
				if absf(at[i] - to) * free[i] < 18.0:
					at[i] = to
		ws.workspace_settings["timer_x"] = at.x
		ws.workspace_settings["timer_y"] = at.y
		ws._save_aids_later()
		_place_chip()
	elif ev is InputEventMouseMotion and _chip_from != Vector2.INF:
		if not _chip_moved and ev.position.distance_to(_chip_from) < 7.0:
			return
		_chip_moved = true
		_chip.position = (_chip.position + ev.position - _chip_from).clamp(Vector2.ZERO, get_parent_control().size - _chip.size)


# How long you worked today, the last seven days and on which notes
func _show_study() -> void:
	if _study == null:
		return
	for ch in _study.get_children():
		ch.queue_free()
	var l := Label.new()
	l.text = "Worked today: %s" % StudyLog.say(StudyLog.total(0)) + ("   ·   %d round%s" % [_rounds, "" if _rounds == 1 else "s"] if _rounds > 0 else "")
	_study.add_child(l)
	var bars := Control.new()
	bars.custom_minimum_size.y = 74
	bars.draw.connect(func():
		var pal: Dictionary = ws._get_active_theme_def()
		var most := 60.0 * 30.0
		for i in 7:
			most = maxf(most, StudyLog.total(i))
		var w := bars.size.x / 7.0
		var f := bars.get_theme_font("font", "Label")
		for i in 7:
			var back := 6 - i
			var h := 48.0 * StudyLog.total(back) / most
			var r := Rect2(w * i + w * 0.2, 52.0 - h, w * 0.6, maxf(h, 2.0))
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			sb.bg_color = Color(pal["accent"], 1.0 if back == 0 else 0.5)
			sb.set_corner_radius_all(mini(3, int(pal.get("btn_radius", 6))))
			bars.draw_style_box(sb, r)
			var d: int = Time.get_datetime_dict_from_datetime_string(StudyLog.today(back), true)["weekday"]
			bars.draw_string(f, Vector2(w * i, 68.0), ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][d], HORIZONTAL_ALIGNMENT_CENTER, w, 11, Color(pal["text"], 1.0 if back == 0 else 0.6))
	)
	_study.add_child(bars)
	for e: Array in StudyLog.notes(7).filter(func(x: Array) -> bool: return float(x[1]) >= 60.0).slice(0, 4):
		var h := HBoxContainer.new()
		var n := Label.new()
		n.text = str(e[0]).get_file()
		n.tooltip_text = str(e[0])
		n.mouse_filter = Control.MOUSE_FILTER_PASS
		n.clip_text = true
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.add_theme_font_size_override("font_size", 13)
		n.modulate.a = 0.8
		h.add_child(n)
		var t := Label.new()
		t.text = StudyLog.say(e[1])
		t.add_theme_font_size_override("font_size", 13)
		t.modulate.a = 0.8
		h.add_child(t)
		_study.add_child(h)


func _set_running(on: bool) -> void:
	_run = on
	_sync_chip.call_deferred()
	_go.text = "Pause" if on else "Start"
	_stamp = Time.get_ticks_msec()
	if _tick != null:
		if on:
			_tick.start()
		else:
			_tick.stop()


func _on_tick() -> void:
	# Counted by the clock, so it stays right when the app was in the background.
	var now := Time.get_ticks_msec()
	var gone := (now - _stamp) / 1000.0
	_stamp = now
	_left += gone if _mode == "watch" else -gone
	if _mode != "watch" and _left <= 0.0:
		var was := _mode
		if bool(ws.workspace_settings.get("timer_sound", true)):
			_ring()
		if was == "down":
			_set_mode("down")
			ws._assist.notify_user("Time is up")
			_show_time()
			return
		if was == "focus":
			_rounds += 1
		_set_mode("break" if was == "focus" else "focus")
		var long: bool = was == "focus" and _rounds % 4 == 0
		if long:
			_left = 60.0 * float(ws.workspace_settings.get("long_min", 15))
		var text := ("Time for a long break" if long else "Time for a break") if was == "focus" else "Back to work"
		if bool(ws.workspace_settings.get("timer_goes_on", false)):
			_set_running(true)
			ws._assist.notify_user(text, "Pause", func(): _set_running(false), false, 8.0)
		else:
			ws._assist.notify_user(text, "Start", func(): _set_running(true), true)
		_show_study()
	_show_time()


var _laps: Array[float] = []
var _lap_box: Label
var _bell: AudioStreamPlayer


func _show_laps() -> void:
	if _lap_box == null:
		return
	var lines := PackedStringArray()
	for i in range(maxi(0, _laps.size() - 6), _laps.size()):
		lines.append("%d    +%s    %s" % [i + 1, _lap_text(_laps[i] - (_laps[i - 1] if i > 0 else 0.0)), _lap_text(_laps[i])])
	_lap_box.text = "\n".join(lines)
	if not ui._busy:
		ui.sync()


static func _lap_text(t: float) -> String:
	return "%d:%04.1f" % [int(t) / 60, fmod(t, 60.0)]


# Three soft notes.
func _ring() -> void:
	if _bell == null:
		var rate := 22050
		var data := PackedByteArray()
		data.resize(rate * 2 * 2)
		for i in rate * 2:
			var t := float(i) / rate
			var v := 0.0
			for k in 3:
				var at := t - k * 0.28
				if at > 0.0:
					var f: float = [659.25, 783.99, 1046.5][k]
					v += (sin(TAU * f * at) + 0.3 * sin(TAU * f * 2.0 * at)) * exp(-at * 4.5) * minf(at * 200.0, 1.0)
			data.encode_s16(i * 2, int(clampf(v * 0.3, -1.0, 1.0) * 32000.0))
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = rate
		w.data = data
		_bell = AudioStreamPlayer.new()
		_bell.stream = w
		add_child(_bell)
	_bell.play()


func _show_time() -> void:
	var s := ceili(_left) if _mode != "watch" else int(_left)
	var t := "%02d:%02d" % [s / 60, s % 60] if s < 3600 else "%d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60]
	if _clock.text != t:
		_clock.text = t
		if _chip != null:
			_sync_chip()
	_clock.tooltip_text = "%d rounds done" % _rounds if _rounds > 0 else ""


# ---------------------------------------------------------------- Units

const KINDS := [["Length", 0, "cm", "in"], ["Area", 7, "m2", "ha"], ["Volume", 8, "l", "gal"], ["Weight", 1, "kg", "lb"], ["Temperature", 13, "°C", "°F"], ["Speed", 5, "km/h", "m/s"], ["Time", 2, "min", "h"],
	["Energy", 3, "kJ", "kcal"], ["Power", 6, "kW", "hp"], ["Pressure", 4, "bar", "psi"], ["Force", 10, "N", "lbf"], ["Angle", 9, "°", "rad"], ["Frequency", 12, "Hz", "rpm"], ["Data", 11, "MB", "MiB"]]
var _u := {"kind": 0, "from": "cm", "to": "in", "text": "1"}


func _convert() -> void:
	var saved: Variant = ws.workspace_settings.get("convert")
	if saved is Dictionary and int(saved.get("kind", 0)) in range(KINDS.size()) and Maths.UNITS.has(saved.get("from")) and Maths.UNITS.has(saved.get("to")):
		_u.merge(saved, true)
	var names: Array = []
	for i in KINDS.size():
		names.append([i, KINDS[i][0]])
	var res := Label.new()
	var pick := {}
	var fill := func() -> void:
		for k: String in ["from", "to"]:
			var o: OptionButton = pick[k]
			o.clear()
			for u: String in Maths.UNITS:
				if Maths.UNITS[u][0] == KINDS[int(_u["kind"])][1]:
					o.add_item(_unit_name(u))
					o.set_item_metadata(-1, u)
					if u == _u[k]:
						o.select(o.item_count - 1)
	var work := func() -> void:
		var a := _maths.answer("(%s) %s in %s" % [_u["text"] if str(_u["text"]).strip_edges() != "" else "0", _u["from"], _u["to"]])
		res.text = str(a[0]).trim_suffix(" " + str(_u["to"])) + " " + _unit_name(_u["to"]) if a[0] != "" else "–"
		ws.workspace_settings["convert"] = _u.duplicate()
		ws._save_aids_later()
	ui.choice(_box, "What", names, func() -> int: return int(_u["kind"]), func(v: int):
		_u["kind"] = v
		_u["from"] = KINDS[v][2]
		_u["to"] = KINDS[v][3]
		fill.call()
		work.call()
	)
	for k: String in ["from", "to"]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		if k == "from":
			var e := _line_edit(str(_u["text"]), "1", func(t: String):
				_u["text"] = t
				work.call()
			)
			e.add_theme_font_size_override("font_size", 20)
			e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
			NumPad.hook(e)
			h.add_child(e)
		else:
			res.add_theme_font_size_override("font_size", 20)
			res.set_meta("big", true)
			res.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			res.clip_text = true
			h.add_child(res)
		var o := OptionButton.new()
		o.focus_mode = Control.FOCUS_NONE
		o.custom_minimum_size.x = 96
		o.item_selected.connect(func(i: int):
			_u[k] = o.get_item_metadata(i)
			work.call()
		)
		pick[k] = o
		h.add_child(o)
		_box.add_child(h)
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", 6)
	_box.add_child(b)
	ui.button(b, "Swap", func():
		var f: String = _u["from"]
		_u["from"] = _u["to"]
		_u["to"] = f
		fill.call()
		work.call()
	, "sort")
	ui.button(b, "Copy", func():
		DisplayServer.clipboard_set(res.text)
		ws._assist.notify_user("Copied")
	, "copy")
	fill.call()
	work.call()


static func _unit_name(u: String) -> String:
	return u.replace("m2", "m²").replace("m3", "m³") if u != "um" else "µm"


# ---------------------------------------------------------------- Periodic table

func _elements() -> void:
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var t := Elements.new()
	var room: float = ws.canvas_area.size.x - 70.0
	t.side = clampf(floorf(room / 18.0), 24.0, 36.0)
	sc.custom_minimum_size.x = minf(t.side * 18.0, room)
	sc.add_child(t)
	_box.add_child(sc)
	ui._sync.append(func():
		t.ink = ws._get_active_theme_def()["text"]
		t.queue_redraw()
	)
	ui.button(_box, "Put on Page", func():
		var e := t.element(t.at)
		_text_to_page("%s  %s\n%d   %s u" % [e[0], e[1], t.at + 1, e[2]])
	, "text")


func _text_to_page(t: String) -> void:
	var c := _c()
	var n := NoteText.create(Vector2.ZERO, t, c.text_size, c._safe_color(c.color_index))
	var list: Array[NoteText] = [n]
	c.insert_items([], list, c.to_world(Vector2(c.view_px.x * 0.4, c.view_px.y * 0.5)) - n.size * 0.5)


# ---------------------------------------------------------------- Random

var _chance := {"what": 0, "dice": 1, "sides": 6, "lo": "1", "hi": "100", "names": ""}


func _dice() -> void:
	var saved: Variant = ws.workspace_settings.get("random")
	if saved is Dictionary:
		for k: String in _chance:
			if saved.has(k):
				_chance[k] = type_convert(saved[k], typeof(_chance[k]))
	var is_now := func(w: int) -> Callable: return func() -> bool: return int(_chance["what"]) == w
	var put := func(k: String, v: Variant) -> void:
		_chance[k] = v
		ws.workspace_settings["random"] = _chance.duplicate()
		ws._save_aids_later()
	var big := Label.new()
	big.set_meta("big", true)
	big.add_theme_font_size_override("font_size", 40)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	big.custom_minimum_size = Vector2(316, 60)
	big.text = "?"
	_box.add_child(big)
	var small := Label.new()
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	small.modulate.a = 0.7
	_box.add_child(small)
	ui.segment(_box, "", [[0, "Dice"], [1, "Coin"], [2, "Number"], [3, "Names"]], func() -> int: return int(_chance["what"]), func(v: int):
		put.call("what", v)
		big.text = "?"
		small.text = ""
	)
	_when(ui.slider(_box, "Dice", 1, 6, 1, func() -> float: return float(_chance["dice"]), func(v: float): put.call("dice", int(v)), Pages._num)["row"], is_now.call(0))
	var sides := ui.row(_box, "Sides")
	var so := OptionButton.new()
	so.focus_mode = Control.FOCUS_NONE
	for n: int in [4, 6, 8, 10, 12, 20, 100]:
		so.add_item(str(n))
		so.set_item_metadata(-1, n)
		if n == int(_chance["sides"]):
			so.select(so.item_count - 1)
	so.item_selected.connect(func(i: int): put.call("sides", so.get_item_metadata(i)))
	sides.add_child(so)
	_when(sides, is_now.call(0))
	var nums := HBoxContainer.new()
	for e: Array in [["From", "lo"], ["to", "hi"]]:
		var l := Label.new()
		l.text = e[0]
		nums.add_child(l)
		nums.add_child(_line_edit(str(_chance[e[1]]), "", func(t: String): put.call(e[1], t)))
	_box.add_child(nums)
	_when(nums, is_now.call(2))
	var te := TextEdit.new()
	te.placeholder_text = "One name per line"
	te.text = str(_chance["names"])
	te.custom_minimum_size.y = 110
	te.text_changed.connect(func(): put.call("names", te.text))
	_box.add_child(te)
	_when(te, is_now.call(3))
	var go := ui.button(_box, "Go", func():
		small.text = ""
		match int(_chance["what"]):
			0:
				var got := PackedStringArray()
				var sum := 0
				for i in int(_chance["dice"]):
					var v := randi_range(1, int(_chance["sides"]))
					got.append(str(v))
					sum += v
				big.text = "  ".join(got)
				small.text = "Together %d" % sum if got.size() > 1 else ""
			1: big.text = "Heads" if randi() % 2 == 0 else "Tails"
			2:
				var lo := int(_number(_chance["lo"], 1.0))
				var hi := int(_number(_chance["hi"], 100.0))
				big.text = str(randi_range(mini(lo, hi), maxi(lo, hi)))
			3:
				var names := PackedStringArray()
				for t in str(_chance["names"]).split("\n", false):
					if t.strip_edges() != "":
						names.append(t.strip_edges())
				big.text = names[randi() % names.size()] if not names.is_empty() else "?"
		_refit.call_deferred()
	, "dice")
	ui._sync.append(func(): ws._mark_choice(go, true))


# ---------------------------------------------------------------- Reference picture

const REF_FILE := "user://reference.png"
var _ref: ReferenceView
var _ref_dialog: FileDialog


func _reference() -> void:
	_ref = ReferenceView.new()
	_ref.custom_minimum_size = Vector2(316, float(ws.workspace_settings.get("reference_high", 260.0)))
	_box.add_child(_ref)
	_ref.color_tapped.connect(func(col: Color): ws._on_color_picked(col, _c()))
	if FileAccess.file_exists(REF_FILE):
		var i := Image.load_from_file(REF_FILE)
		if i != null and not i.is_empty():
			_ref.take(i)
	var none := Label.new()
	none.text = "Open a picture to draw from. Tap it to take a color."
	none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	none.custom_minimum_size.x = 316
	_box.add_child(none)
	_when(none, func() -> bool: return _ref.tex == null)
	_when(_ref, func() -> bool: return _ref.tex != null)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	_box.add_child(h)
	ui.button(h, "Open", _open_reference, "image")
	var there := func() -> bool: return _ref.tex != null
	for e: Array in [["Fit", func(): _ref.fit()], ["Mirror", func():
		_ref.flip = not _ref.flip
		_ref.renew()], ["Grid", func():
		_ref.grid = not _ref.grid
		_ref.renew()]]:
		_when(ui.button(h, e[0], e[1]), there)
	var looks := ui.segment(_box, "", [[0, "Color"], [1, "Gray"], [2, "4 Tones"]], func() -> int: return _ref.look, func(v: int): _ref.set_look(v))
	_when(looks, there)
	_when(ui.slider(_box, "Height", 140, 900, 10, func() -> float: return _ref.custom_minimum_size.y, func(v: float):
		_ref.custom_minimum_size.y = v
		ws.workspace_settings["reference_high"] = v
		ws._save_aids_later()
		_refit()
	, Pages._px)["row"], there)


func _open_reference() -> void:
	if IOSBridge.is_available():
		IOSBridge.open_photo_picker("reference")
		return
	if _ref_dialog == null:
		_ref_dialog = FileDialog.new()
		_ref_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_ref_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_ref_dialog.use_native_dialog = OS.get_name() in ["Android", "iOS"]
		_ref_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Image Files"])
		_ref_dialog.file_selected.connect(take_reference)
		add_child(_ref_dialog)
	FileBox.open(_ref_dialog, ws._get_active_theme_def())


func take_reference(path: String) -> void:
	var i := Image.load_from_file(path)
	if i == null or i.is_empty():
		ws._assist.notify_user("This picture can't be opened")
		return
	_ref.take(i)
	i.save_png(REF_FILE)
	ui.sync()
	_refit()

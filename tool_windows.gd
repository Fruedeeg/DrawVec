extends PanelContainer
## Small windows that stay open next to the page: drawing aids, laser pointer, tape, graphs,
## calculator and timer. Each is built the first time it is opened.

signal closed

const Pages := preload("res://settings_pages.gd")
const SwatchRow := preload("res://swatch_row.gd")
const Aids := preload("res://page_aids.gd")
const Maths := preload("res://maths.gd")
const Graph := preload("res://graph.gd")
const PopupSheet := preload("res://popup_sheet.gd")
const TouchScroll := preload("res://touch_scroll.gd")

const TITLES := {"aids": "Drawing Aids", "laser": "Laser Pointer", "tape": "Tape", "graph": "Graph", "calc": "Calculator", "timer": "Timer"}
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
	l.text = TITLES[kind]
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
	ui.segment(s, "", [[0, "Off"], [1, "Sides"], [2, "Up/Down"], [3, "Both"], [4, "Circle"]], _aid("sym"), func(v: int): _set_aid("sym", v))
	var ring := func() -> bool: return int(Aids.value("sym")) == 4
	_when(_aid_slider(s, "Parts", "sym_n", 2, 24, 1, Pages._num), ring)
	_when(_aid_toggle(s, "Mirrored", "sym_mirror", "Each part is mirrored as well"), ring)
	var r := ui.card(_box, "Ruler and Guides")
	_aid_toggle(r, "Ruler", "ruler", "Draw along its edge. Turn it with two fingers or at its end.")
	_when(_aid_slider(r, "Length", "ruler_len", 300, 1400, 20, Pages._px), func() -> bool: return Aids.value("ruler"))
	var names: Array = []
	for i in Aids.GUIDE_NAMES.size():
		names.append([i, Aids.GUIDE_NAMES[i]])
	ui.choice(r, "Guides", names, _aid("guide"), func(v: int): _set_aid("guide", v))
	var on := func() -> bool: return int(Aids.value("guide")) != 0
	_when(_aid_toggle(r, "Snap to Guides", "guide_snap", "Lines follow the nearest direction"), on)
	_when(_aid_slider(r, "Strength", "guide_alpha", 0.1, 1.0, 0.05, Pages._pct), on)
	_when(_aid_slider(r, "Spacing", "guide_step", 12, 160, 4, Pages._px), func() -> bool: return int(Aids.value("guide")) in [1, 2, 6])
	var m := ui.card(_box, "Lengths and Angles")
	_aid_toggle(m, "Show While Drawing", "measure")
	var units: Array = []
	for i in Aids.UNITS.size():
		units.append([i, Aids.UNITS[i]])
	ui.choice(m, "Unit", units, _aid("unit"), func(v: int): _set_aid("unit", v))
	var h := ui.row(m, "One Unit Counts As")
	var sp := SpinBox.new()
	sp.min_value = 0.001
	sp.max_value = 100000.0
	sp.step = 0.001
	sp.custom_minimum_size.x = 110
	sp.tooltip_text = "For drawings to scale"
	sp.value_changed.connect(func(v: float):
		if not ui._busy:
			_set_aid("unit_size", v)
	)
	h.add_child(sp)
	ui._sync.append(func(): sp.set_value_no_signal(float(Aids.value("unit_size"))))
	ui.button(_box, "Bring to the Middle", func():
		_c().aids.place(true)
		_c().overlay.queue_redraw()
	)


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
	ui.hint(_box, "Tap tape to look under it.")


# ---------------------------------------------------------------- Graph

var _g := {"data_mode": false, "x0": "-5", "x1": "5", "y0": "", "y1": "", "grid": true, "numbers": true, "special": false, "equal": false, "fit": 0, "size": 480.0, "data": ""}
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
	ui.hint(fs, "Also r = 1 + cos(t), or cos(t), sin(2t)")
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
		rg.add_child(_line_edit(_g[e[1]], e[2], func(t: String): _graph_set(e[1], t)))
		if (e[1] as String).begins_with("x"):
			for n in [l, rg.get_child(-1)]:
				_when(n, func() -> bool: return not _g["data_mode"])
	var ch := GridContainer.new()
	ch.columns = 2
	_box.add_child(ch)
	for e in [["Grid", "grid"], ["Numbers", "numbers"], ["Zeros and Turns", "special"], ["Same Scale", "equal"]]:
		var b := CheckBox.new()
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
			funcs.append([_funcs[i], cs[i % cs.size()]])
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


func _draw_graph() -> void:
	var c := _c()
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.bg_color = ws._sample_paper(c)
	sb.set_corner_radius_all(6)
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
	c.insert_items(_made.strokes, texts, c.to_world(Vector2(c.size.x * 0.4, c.size.y * 0.5)) - Vector2(float(_g["size"]), float(_g["size"]) * 0.66) * 0.5)
	_plot()


# ---------------------------------------------------------------- Calculator

var _entry: LineEdit
var _out: Label
var _past: VBoxContainer
var _scroll: ScrollContainer
var _vars := {"ans": 0.0}
var _maths := Maths.new()

const KEYS := [["7", "8", "9", "/", "(", ")"], ["4", "5", "6", "*", "^", "sqrt("], ["1", "2", "3", "-", "sin(", "ln("], ["0", ".", "E", "+", "cos(", "ans"]]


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
	_entry = _line_edit("", "2(3 + 4)^2 or 20 km/h in m/s", func(_t: String): _show_answer())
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
			var b := ui.button(g, str({"*": "×", "/": "÷", "sqrt(": "√", "sin(": "sin", "cos(": "cos", "ln(": "ln", "E": "EE", "-": "−"}.get(k, k)), _type.bind(k))
			b.custom_minimum_size = Vector2(0, 40)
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
	for e in [["C", "Clear", func(): _entry.text = ""; _show_answer()], ["⌫", "Delete", func():
		_entry.text = _entry.text.substr(0, _entry.text.length() - 1)
		_show_answer()]]:
		var b := ui.button(h, e[0], e[2])
		b.tooltip_text = e[1]
	var eq := ui.button(h, "=", _enter)
	ui._sync.append(func(): ws._mark_choice(eq, true))
	for b in h.get_children():
		b.custom_minimum_size.y = 40
	ui.button(_box, "Put on Page", func():
		var a := _maths.answer(_entry.text, _vars)
		if a[0] == "" and _past.get_child_count() == 0:
			return
		var t := "%s = %s" % [_entry.text.strip_edges(), a[0]] if a[0] != "" else str(_past.get_child(-1).get_meta("line"))
		var c := _c()
		var n := NoteText.create(Vector2.ZERO, t, c.text_size, c._safe_color(c.color_index))
		var list: Array[NoteText] = [n]
		c.insert_items([], list, c.to_world(Vector2(c.size.x * 0.4, c.size.y * 0.5)) - n.size * 0.5)
	, "text")
	visibility_changed.connect(func():
		if visible and not DisplayServer.is_touchscreen_available():
			_entry.grab_focus.call_deferred()
	)


func _type(k: String) -> void:
	var at := _entry.caret_column if _entry.has_focus() else _entry.text.length()
	if _entry.text == "" and k in ["+", "*", "/", "^"]:
		k = "ans " + k
		at = 0
	_entry.text = _entry.text.insert(at, k)
	_entry.caret_column = at + k.length()
	_show_answer()


# "a = 5" keeps a value under a name.
func _named(t: String) -> Array:
	var i := t.find("=")
	if i > 0:
		var n := t.substr(0, i).strip_edges()
		if n.is_valid_identifier() and not Maths.CONSTANTS.has(n) and not Maths.FUNCS.has(n.to_lower()) and t.substr(i + 1).strip_edges() != "":
			return [n, t.substr(i + 1)]
	return ["", t]


func _show_answer() -> void:
	var n := _named(_entry.text)
	var a := _maths.answer(n[1], _vars)
	_out.text = str(a[0]) if a[0] != "" else ""
	_out.tooltip_text = _maths.error


func _enter() -> void:
	var t := _entry.text.strip_edges()
	if t == "":
		return
	var n := _named(t)
	var a := _maths.answer(n[1], _vars)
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
	b.text = "%s = %s" % [t, a[0]]
	b.set_meta("line", b.text)
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(func():
		_entry.text = t
		_entry.caret_column = t.length()
		_show_answer()
	)
	_past.add_child(b)
	if _past.get_child_count() > 60:
		_past.get_child(0).queue_free()
	_entry.text = ""
	_out.text = a[0]
	await get_tree().process_frame
	_scroll.scroll_vertical = 999999


# ---------------------------------------------------------------- Timer

var _mode := "focus"                     # "focus", "break" or "watch"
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
	ui.segment(_box, "", [["focus", "Focus"], ["break", "Break"], ["watch", "Stopwatch"]], func() -> String: return _mode, _set_mode)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	_box.add_child(h)
	_go = ui.button(h, "Start", func(): _set_running(not _run))
	ui.button(h, "Reset", func(): _set_mode(_mode))
	for e in [["Focus", "focus_min", 25, 120], ["Break", "break_min", 5, 30]]:
		ui.slider(_box, e[0], 1, e[3], 1, func() -> float: return float(ws.workspace_settings.get(e[1], e[2])), func(v: float):
			ws.workspace_settings[e[1]] = int(v)
			ws._save_aids_later()
			if not _run:
				_set_mode(_mode)
		, func(v: float) -> String: return "%d min" % roundi(v))
	_tick = Timer.new()
	_tick.wait_time = 0.25
	_tick.timeout.connect(_on_tick)
	add_child(_tick)
	_set_mode("focus")


func _set_mode(m: String) -> void:
	_mode = m
	_set_running(false)
	_left = 0.0 if m == "watch" else 60.0 * float(ws.workspace_settings.get(m + "_min", 25 if m == "focus" else 5))
	_show_time()


func _set_running(on: bool) -> void:
	_run = on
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
		if was == "focus":
			_rounds += 1
		_set_mode("break" if was == "focus" else "focus")
		ws._assist.notify_user("Time for a break" if was == "focus" else "Back to work", "Start", func(): _set_running(true), true)
	_show_time()


func _show_time() -> void:
	var s := ceili(_left) if _mode != "watch" else int(_left)
	var t := "%02d:%02d" % [s / 60, s % 60] if s < 3600 else "%d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60]
	if _clock.text != t:
		_clock.text = t
	_clock.tooltip_text = "%d rounds done" % _rounds if _rounds > 0 else ""

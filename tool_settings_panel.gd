extends PanelContainer
## The settings of the tool in hand. One window for every tool: a live sample on top, the
## settings below, split into tabs where there are many. Pinned, it stays open while writing
## and follows the tool, so changes can be tried out right away.

signal changed(key: String, value: Variant)
signal action(id: String)
signal pin_changed(on: bool)
signal close_requested

const Motion := preload("res://motion.gd")
const TouchScroll := preload("res://touch_scroll.gd")
const InkSample := preload("res://ink_sample.gd")
const InkSheet := preload("res://ink_sheet.gd")
const PP := preload("res://tool_presets_panel.gd")
const SwatchRow := preload("res://swatch_row.gd")

const WIDTH := 356.0
const TABS := {
	"pen": [["pen", "Pen"], ["width", "Width"], ["tips", "Tips"], ["color", "Color"], ["line", "Line"]],
}

var pal: Dictionary = {}
var canvas: InkCanvas
var kind := ""
var preset_id := ""
var paper := Color(0.98, 0.97, 0.94)
var dark := false
var swatches: Array = []                 # the note's palette as hex values
var size_spec: Dictionary = {}
var size_value := 0.0
var mark := Callable()                   # (button, chosen): the app's look for a chosen option
var sample_of := Callable()              # returns the tool as a preset, for the sample
var shape_modes: Array = []              # [[mode, icon, name]]
var slot_count := 1
var separate := {}                       # which selection tools have their own button
var pinned := false
var group_row: HFlowContainer

var _title: Label
var _btn_pin: Button
var _btn_more: Button
var _sample: Control
var _ink: InkSample
var _tab_row: HBoxContainer
var _scroll: ScrollContainer
var _body: VBoxContainer
var _pad: MarginContainer
var _foot: HBoxContainer
var _tab := {}                           # last open tab per tool
var _sync_list: Array[Callable] = []
var _syncing := false
var _drag := Vector2.INF
static var _plain := StyleBoxEmpty.new()
var _picker: ColorPicker


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size.x = WIDTH
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.mouse_default_cursor_shape = Control.CURSOR_MOVE
	head.add_theme_constant_override("separation", 2)
	head.gui_input.connect(_on_head_input)
	v.add_child(head)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 16)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_title)
	_btn_more = _head_btn(head, "more_horizontal", "More", func(): action.emit("menu"))
	_btn_pin = _head_btn(head, "pin", "Keep open while writing", func(): set_pinned(not pinned))
	_head_btn(head, "close", "Close", func(): close_requested.emit())

	group_row = HFlowContainer.new()
	group_row.add_theme_constant_override("h_separation", 4)
	group_row.add_theme_constant_override("v_separation", 4)
	group_row.visible = false
	v.add_child(group_row)

	_sample = Control.new()
	_sample.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sample.draw.connect(func():
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		sb.bg_color = paper
		sb.set_corner_radius_all(int(pal.get("btn_radius", 6)))
		if int(pal.get("border_w", 1)) > 1:
			sb.border_color = pal["border"]
			sb.set_border_width_all(2)
		_sample.draw_style_box(sb, Rect2(Vector2.ZERO, _sample.size))
	)
	_ink = InkSample.new()
	_ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
	_sample.add_child(_ink)
	v.add_child(_sample)

	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 3)
	v.add_child(_tab_row)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_scroll)
	TouchScroll.attach(_scroll)
	_foot = HBoxContainer.new()
	_foot.add_theme_constant_override("separation", 6)
	v.add_child(_foot)


func _head_btn(box: Control, icon: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	UiIcons.apply_button_icon(b, icon, 17.0)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(38, 36)
	b.tooltip_text = tip
	b.pressed.connect(cb)
	box.add_child(b)
	return b


func set_pinned(on: bool) -> void:
	if pinned == on:
		return
	pinned = on
	_btn_pin.flat = not on
	if mark.is_valid():
		mark.call(_btn_pin, on)
	_btn_pin.tooltip_text = "Let it close by itself again" if on else "Keep open while writing"
	pin_changed.emit(on)


# Dragging the title moves the window, and a window placed by hand should stay.
func _on_head_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_drag = get_global_mouse_position() - global_position if ev.pressed else Vector2.INF
	elif ev is InputEventMouseMotion and _drag != Vector2.INF:
		var to := get_global_mouse_position() - _drag
		if not pinned:
			if to.distance_to(global_position) < 8.0:
				return
			set_pinned(true)
		global_position = to
		keep_inside()


func keep_inside() -> void:
	var area := get_parent_control().size
	position = position.clamp(Vector2(6, 6), (area - size - Vector2(6, 6)).max(Vector2(6, 6)))


# ---------------------------------------------------------------- Contents

func show_tool(p_kind: String, title: String) -> void:
	kind = p_kind
	_title.text = title
	_btn_more.visible = kind not in ["size", "group"]
	_tab_row.visible = TABS.has(kind)
	for ch in _tab_row.get_children():
		_tab_row.remove_child(ch)
		ch.queue_free()
	if TABS.has(kind):
		if not _tab.has(kind):
			_tab[kind] = TABS[kind][0][0]
		for t: Array in TABS[kind]:
			var b := Button.new()
			b.text = t[1]
			b.focus_mode = Control.FOCUS_NONE
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(0, 34)
			b.add_theme_font_size_override("font_size", 13)
			b.pressed.connect(func():
				_tab[kind] = t[0]
				_build()
				refit()
			)
			b.set_meta("tab", t[0])
			_tab_row.add_child(b)
	_build()


# Finished pages, the last used one at the end. Opening the window again or going back to a tab
# only has to show the current values.
var _pages := {}
var _foot_for := ""


# Everything a page is built from. The values its controls show are not part of it.
func _page_key() -> int:
	var c := canvas
	return hash([kind, preset_id, _tab.get(kind, ""), pal, paper, dark, swatches, size_spec, separate, shape_modes, get_theme_default_font(),
		c.line_shape_mode if kind == "shape" else "", UiIcons.current_icon_set, UiIcons.touch_ui(),
		[c._safe_color(c.color_index), c.nib_angle_deg, c.ink_color2, PP.min_pressure, PP.pressure_on, PP.dash_scale, PP.gap_scale] if kind == "pen" else []])


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for k in _pages:
			var p: Control = _pages[k]["pad"]
			if is_instance_valid(p) and p.get_parent() == null:
				p.free()


func _build() -> void:
	var key := _page_key()
	var known := _pages.has(key)
	var stays: bool = known and _pages[key]["pad"] == _pad
	if _pad != null and not stays:
		_scroll.remove_child(_pad)
	if known:
		var pg: Dictionary = _pages[key]
		_pages.erase(key)
		_pages[key] = pg
		_pad = pg["pad"]
		_body = pg["body"]
		_sync_list = pg["sync"]
		_picker = pg["picker"]
	else:
		_sync_list = []
		_picker = null
		_body = VBoxContainer.new()
		_body.add_theme_constant_override("separation", 7)
		_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Room for the scroll bar, so it never lies on the values.
		_pad = MarginContainer.new()
		_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pad.add_child(_body)
	if not stays:
		_scroll.add_child(_pad)
	_scroll.scroll_vertical = 0
	for b in _tab_row.get_children():
		mark.call(b, b.get_meta("tab") == _tab.get(kind, ""))
	if not known:
		_fill_page()
		_pages[key] = {"pad": _pad, "body": _body, "sync": _sync_list, "picker": _picker}
		if _pages.size() > 9:
			var oldest: int = _pages.keys()[0]
			(_pages[oldest]["pad"] as Control).queue_free()
			_pages.erase(oldest)
	var foot := "%s %d" % [kind, hash([pal, UiIcons.current_icon_set])]
	if foot != _foot_for:
		_foot_for = foot
		_fill_foot()
	_foot.visible = _foot.get_child_count() > 0
	_sample.visible = kind in ["pen", "highlighter", "hull_highlighter", "shape", "eraser", "text"]
	sync()


func _fill_page() -> void:
	match kind:
		"pen":
			match str(_tab["pen"]):
				"pen": _pen_main()
				"width": _pen_width()
				"tips": _pen_tips()
				"color": _pen_color()
				"line": _pen_line()
		"highlighter": _highlighter()
		"hull_highlighter": _area_highlighter()
		"shape": _shape()
		"eraser": _eraser()
		"lasso_eraser": _lasso_eraser()
		"select": _select()
		"text": _size_row()
		"size":
			_size_row()


func _fill_foot() -> void:
	for ch in _foot.get_children():
		_foot.remove_child(ch)
		ch.queue_free()
	if kind == "size":
		_foot_btn("trash", "Remove", "size_remove")
		_foot_btn("plus", "New", "size_add")
		_foot_btn("check", "Done", "size_done")
	if kind in ["pen", "highlighter", "hull_highlighter", "shape", "eraser", "text", "select"]:
		_foot_btn("star", "Save as Preset", "save_preset")
		_foot_btn("grid_large", "Presets", "presets")


func _foot_btn(icon: String, text: String, id: String) -> void:
	var b := Button.new()
	UiIcons.apply_centered(b, icon, 15.0, text, 13)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 38)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func(): action.emit(id))
	_foot.add_child(b)


## Fits the height to the content, up to what the screen has room for.
func refit() -> void:
	var area := get_parent_control().size
	var used := get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	var want := _body.get_combined_minimum_size().y if _body != null else 0.0
	_scroll.custom_minimum_size.y = minf(want, clampf(area.y - used - 40.0, 90.0, 380.0))
	_scroll.visible = want > 0.0
	_pad.add_theme_constant_override("margin_right", 12 if want > _scroll.custom_minimum_size.y + 1.0 else 0)
	reset_size()
	if visible:
		keep_inside()


## Shows the values the canvas has now.
func sync() -> void:
	if canvas == null or not is_instance_valid(canvas):
		return
	_syncing = true
	for f in _sync_list:
		f.call()
	_syncing = false
	refresh_sample()


func refresh_sample() -> void:
	if not _sample.visible or not sample_of.is_valid():
		return
	var p: Dictionary = sample_of.call()
	var h := 62.0
	if kind == "pen":
		h = 76.0
	elif kind == "hull_highlighter" or (kind == "shape" and canvas.line_shape_mode != "line"):
		h = 92.0
	if not is_equal_approx(_sample.custom_minimum_size.y, h):
		_sample.custom_minimum_size.y = h
	_sample.queue_redraw()
	var pp := paper
	var dk := dark
	_ink.show_with(func(ci: Control, r: Rect2):
		if r.size.x > 270.0:
			r = Rect2(r.get_center().x - 135.0, r.position.y, 270.0, r.size.y)
		PP.draw_sample(ci, r, p, dk, pp)
	)


func _emit(key: String, v: Variant) -> void:
	if not _syncing:
		changed.emit(key, v)


# ---------------------------------------------------------------- Building blocks

func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.modulate.a = 0.6
	_body.add_child(l)
	return l


func _hint(text_of: Callable) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = WIDTH - 52.0
	l.add_theme_font_size_override("font_size", 12)
	l.modulate.a = 0.65
	_body.add_child(l)
	_sync_list.append(func(): l.text = text_of.call())
	return l


func _when(c: Control, cond: Callable) -> void:
	_sync_list.append(func():
		var on: bool = cond.call()
		if c.visible != on:
			c.visible = on
			refit.call_deferred()
	)


static func _pct(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


func _slider(text: String, key: String, lo: float, hi: float, step: float, fmt := Callable(), parent: Control = null) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	(parent if parent != null else _body).add_child(row)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 92
	row.add_child(l)
	var s := HSlider.new()
	s.focus_mode = Control.FOCUS_NONE
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(80, 34)
	row.add_child(UiIcons.make_slider_step_button(s, -1.0))
	row.add_child(s)
	row.add_child(UiIcons.make_slider_step_button(s, 1.0))
	var val := Label.new()
	val.custom_minimum_size.x = 46
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val)
	var f := fmt if fmt.is_valid() else _pct
	s.value_changed.connect(func(v: float):
		val.text = f.call(v)
		_emit(key, v)
	)
	_sync_list.append(func():
		var v: float = size_value if key == "_size" else float(canvas.get(key))
		s.set_value_no_signal(v)
		val.text = f.call(v)
	)
	return row


static func _no_box(b: Control) -> void:
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, _plain)


func _toggle(text: String, key: String, parent: Control = null) -> CheckButton:
	var b := CheckButton.new()
	_no_box(b)
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 34
	(parent if parent != null else _body).add_child(b)
	b.toggled.connect(func(on: bool): _emit(key, on))
	_sync_list.append(func(): b.set_pressed_no_signal(bool(canvas.get(key))))
	return b


## options: [value, icon or "", text]
func _segment(text: String, options: Array, cur: Callable, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_body.add_child(row)
	if text != "":
		var l := Label.new()
		l.text = text
		l.custom_minimum_size.x = 92
		row.add_child(l)
	var btns: Array = []
	for o: Array in options:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 36)
		b.set_meta("_on_touch", true)
		if o[1] != "" and o[2] != "":
			UiIcons.apply_centered(b, o[1], 16.0, o[2], 13)
		elif o[1] != "":
			UiIcons.apply_button_icon(b, o[1], 18.0)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.tooltip_text = o[3] if o.size() > 3 else ""
		else:
			b.text = o[2]
			b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(func(): on_pick.call(o[0]))
		row.add_child(b)
		btns.append([b, o[0]])
	_sync_list.append(func():
		var now: Variant = cur.call()
		for e: Array in btns:
			mark.call(e[0], e[1] == now)
	)
	return row


func _segment_key(text: String, options: Array, key: String) -> HBoxContainer:
	return _segment(text, options, func() -> Variant: return canvas.get(key), func(v: Variant): _emit(key, v))


## A grid of choices that each show what they do. paint(ci, rect, value) draws one.
# paint draws a sample; preset_of, for tiles that show a pen, gives its settings instead.
func _tiles(options: Array, cur: Callable, on_pick: Callable, paint: Callable, preset_of := Callable(), cols := 3, h := 62.0) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	_body.add_child(g)
	var w := floorf((WIDTH - 46.0 - 6.0 * (cols - 1)) / cols)
	var txt: Color = pal.get("text", Color.WHITE)
	var acc := Color(pal.get("accent", Color(0.42, 0.68, 1.0)), 1.0)
	var rad := int(pal.get("btn_radius", 6))
	var tiles: Array = []
	var sheet := InkSheet.new()
	sheet.cell = Vector2(w - 14, h - 26)
	g.add_child(sheet)
	for o: Array in options:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(w, h)
		b.tooltip_text = o[2] if o.size() > 2 else ""
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.draw.connect(func():
			var on: bool = b.get_meta("on", false)
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			sb.bg_color = paper
			sb.set_corner_radius_all(rad)
			if int(pal.get("border_w", 1)) > 1:
				sb.border_color = Color(pal["border"], 0.9)
				sb.set_border_width_all(1)
			var pr := Rect2(2, 2, b.size.x - 4, b.size.y - 20)
			b.draw_style_box(sb, pr)
			if on or b.is_hovered():
				var ring := UiIcons.smooth_stylebox(StyleBoxFlat.new())
				ring.draw_center = false
				ring.border_color = acc if on else Color(acc, 0.4)
				ring.set_border_width_all(2)
				ring.set_corner_radius_all(rad + 2)
				b.draw_style_box(ring, pr.grow(2.0))
			var f := b.get_theme_font("font", "Label")
			var tw := f.get_string_size(o[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			b.draw_string(f, Vector2(maxf(0.0, (b.size.x - tw) * 0.5), b.size.y - 4.0), o[1], HORIZONTAL_ALIGNMENT_LEFT, b.size.x, 12, acc if on else Color(txt, 0.85))
		)
		var val: Variant = o[0]
		var ink: TextureRect
		if preset_of.is_valid():
			var p := _pen_preset(preset_of.call(val), sheet.cell.x)
			ink = sheet.add(PP.draw_sample.bind(p, dark, paper), PP.prepare.bind(sheet.cell, p, dark))
		else:
			ink = sheet.add(paint.bind(val))
		ink.position = Vector2(7, 5)
		b.add_child(ink)
		b.pressed.connect(func(): on_pick.call(val))
		g.add_child(b)
		tiles.append([b, val])
	sheet.start(get_viewport())
	_sync_list.append(func():
		var now: Variant = cur.call()
		for e: Array in tiles:
			if bool(e[0].get_meta("on", false)) != (e[1] == now):
				e[0].set_meta("on", e[1] == now)
				e[0].queue_redraw()
	)
	return g


# A pen with these settings in the color in use, thin enough for a tile.
func _pen_preset(st: Dictionary, width: float) -> Dictionary:
	var s := {"brush_size": 4.0, "width_dynamics_strength": 1.0, "nib_angle_deg": canvas.nib_angle_deg, "stroke_taper_strength": 1.0, "ink_length": width * 1.3}
	s.merge(st, true)
	s["brush_size"] = clampf(float(s["brush_size"]), 1.2, 5.0)
	return {"tool_kind": "pen", "color": canvas._safe_color(canvas.color_index).to_html(false), "settings": s}


func _size_row() -> void:
	_slider("Size", "_size", float(size_spec.get("min", 0.2)), float(size_spec.get("max", 25.0)), float(size_spec.get("step", 0.1)), func(v: float) -> String:
		return str(roundi(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v)


func _x(v: float) -> String:
	return "%.1fx" % v


func _int(v: float) -> String:
	return str(roundi(v))


# ---------------------------------------------------------------- Tools

func _pen_main() -> void:
	_size_row()
	_slider("Smoothing", "smoothing", 0.0, 1.0, 0.01)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_body.add_child(row)
	for t in [["Fill Inside", "pen_fill_enabled"], ["Dashed", "line_dashed"]]:
		_toggle(t[0], t[1], row).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_when(_slider("Fill Opacity", "fill_opacity", 0.05, 1.0, 0.05), func() -> bool: return canvas.pen_fill_enabled)
	_dash_sliders()
	_label("Pen styles")
	var opts: Array = []
	for i in PenDynamics.STYLES.size():
		opts.append([i, PenDynamics.STYLES[i]["name"], PenDynamics.STYLES[i]["tip"]])
	_tiles(opts, _current_style, func(i: int): _emit("_style", i), Callable(), func(i: int) -> Dictionary: return PenDynamics.STYLES[i])
	_hint(func() -> String:
		var i := _current_style()
		return PenDynamics.STYLES[i]["tip"] + "." if i >= 0 else "Your own mix of settings."
	)


func _current_style() -> int:
	return PenDynamics.style_of(canvas)


func _pen_width() -> void:
	_toggle("Use Pen Pressure", "use_pressure")
	_slider("Amount", "width_dynamics_strength", 0.0, 1.0, 0.05)
	var minr := _slider("Thinnest", "min_pressure_scale", 0.05, 0.9, 0.05)
	_when(minr, func() -> bool: return canvas.use_pressure)
	_slider("Response", "width_response", 0.0, 1.0, 0.05, func(v: float) -> String: return "Lazy" if v < 0.3 else ("Instant" if v > 0.75 else "Normal"))
	var nib := _slider("Nib Angle", "nib_angle_deg", 0.0, 180.0, 5.0, func(v: float) -> String: return "%d°" % roundi(v))
	_when(nib, func() -> bool: return canvas.width_dynamics_mode in [5, 7, 8, 15, 19, 23])
	for g: Array in PenDynamics.MODE_GROUPS:
		_label(g[0])
		var opts: Array = []
		for m: int in g[1]:
			opts.append([m, PenDynamics.MODE_SHORT[m], PenDynamics.MODE_DESCS[m]])
		_tiles(opts, func() -> int: return canvas.width_dynamics_mode, func(m: int): _emit("width_dynamics_mode", m), Callable(),
			func(m: int) -> Dictionary: return {"width_dynamics_mode": m})
	var l := _label("Pressure curve")
	var copts: Array = []
	for i in PenDynamics.PRESSURE_CURVE_NAMES.size():
		copts.append([i, PenDynamics.CURVE_SHORT[i], PenDynamics.PRESSURE_CURVE_DESCS[i]])
	var col := canvas._safe_color(canvas.color_index)
	var tiles := _tiles(copts, func() -> int: return canvas.pressure_curve_mode, func(i: int): _emit("pressure_curve_mode", i), func(ci: Control, r: Rect2, i: int):
		var pts := PackedVector2Array()
		var box := Rect2(r.get_center().x - 26.0, r.position.y + 1.0, 52.0, r.size.y - 2.0)
		for k in 33:
			var x := k / 32.0
			pts.append(Vector2(box.position.x + box.size.x * x, box.end.y - box.size.y * PenDynamics.map_pressure(maxf(x, 0.001), i)))
		ci.draw_line(Vector2(box.position.x, box.end.y), box.end, Color(0.5, 0.52, 0.56, 0.5), 1.0)
		ci.draw_line(box.position, Vector2(box.position.x, box.end.y), Color(0.5, 0.52, 0.56, 0.5), 1.0)
		ci.draw_polyline(pts, InkCanvas.dark_adapt_color(col) if dark else col, 2.0, true)
	)
	_when(l, func() -> bool: return canvas.use_pressure)
	_when(tiles, func() -> bool: return canvas.use_pressure)
	var h := _hint(func() -> String: return PenDynamics.get_pressure_curve_description(canvas.pressure_curve_mode))
	_when(h, func() -> bool: return canvas.use_pressure)


func _pen_tips() -> void:
	var opts: Array = []
	for i in PenDynamics.TAPER_MODE_NAMES.size():
		opts.append([i, PenDynamics.TAPER_SHORT[i], PenDynamics.TAPER_MODE_DESCS[i]])
	var a := _slider("Amount", "stroke_taper_strength", 0.0, 1.0, 0.05)
	var b := _slider("Length", "stroke_taper_length", 0.3, 3.0, 0.1, _x)
	for r in [a, b]:
		_when(r, func() -> bool: return canvas.stroke_taper_mode != 0)
	_tiles(opts, func() -> int: return canvas.stroke_taper_mode, func(m: int): _emit("stroke_taper_mode", m), Callable(), func(m: int) -> Dictionary:
		return {"width_dynamics_strength": 0.0, "stroke_taper_mode": m, "stroke_taper_length": 0.6})
	_hint(func() -> String: return PenDynamics.get_taper_description(canvas.stroke_taper_mode))


func _pen_color() -> void:
	var on := func() -> bool: return canvas.ink_effect != 0
	_when(_slider("Amount", "ink_strength", 0.05, 1.0, 0.05), on)
	_when(_slider("Length", "ink_length", 60.0, 1200.0, 20.0, _int), func() -> bool: return canvas.ink_effect in [3, 4, 5, 8])
	var two := func() -> bool: return canvas.ink_effect != 0 and canvas.ink_effect != PenDynamics.Ink.RAINBOW
	var which := func() -> String: return canvas.ink_color2 if canvas.ink_color2 in ["light", "dark"] else "color"
	_when(_segment("2nd Color", [["light", "", "Lighter"], ["dark", "", "Darker"], ["color", "", "Own"]], which, func(v: String):
		_emit("ink_color2", v if v != "color" else str(swatches[-1] if not swatches.is_empty() else "f97316"))), two)
	var own := func() -> bool: return two.call() and which.call() == "color"
	var sw := SwatchRow.new()
	sw.setup(swatches, "", Color(pal.get("accent", Color.SKY_BLUE), 1.0), pal.get("text", Color.WHITE), 36.0)
	sw.picked.connect(func(hex: String): _emit("ink_color2", hex))
	_body.add_child(sw)
	_sync_list.append(func(): sw.set_current(canvas.ink_color2))
	_when(sw, own)
	_picker = ColorPicker.new()
	UiIcons.configure_simple_color_picker(_picker, int(WIDTH) - 86, 110, 24)
	_picker.color_changed.connect(func(c: Color): _emit("ink_color2", c.to_html(false)))
	_body.add_child(_picker)
	_sync_list.append(func():
		if canvas.ink_color2 not in ["light", "dark"] and _picker.color.to_html(false) != canvas.ink_color2:
			_picker.color = Color.html(canvas.ink_color2)
	)
	_when(_picker, own)
	var opts: Array = []
	for i in PenDynamics.INK_NAMES.size():
		opts.append([i, PenDynamics.INK_NAMES[i], PenDynamics.INK_DESCS[i]])
	_tiles(opts, func() -> int: return canvas.ink_effect, func(m: int): _emit("ink_effect", m), Callable(), func(m: int) -> Dictionary:
		return {"brush_size": 5.0, "width_dynamics_strength": 0.4, "ink_effect": m, "ink_strength": 1.0, "ink_color2": canvas.ink_color2})
	_hint(func() -> String: return PenDynamics.INK_DESCS[clampi(canvas.ink_effect, 0, PenDynamics.INK_DESCS.size() - 1)])


func _pen_line() -> void:
	_slider("Smoothing", "smoothing", 0.0, 1.0, 0.01)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_body.add_child(row)
	var l := Label.new()
	l.text = "Method"
	l.custom_minimum_size.x = 92
	row.add_child(l)
	var opt := OptionButton.new()
	opt.focus_mode = Control.FOCUS_NONE
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.custom_minimum_size.y = 36
	opt.fit_to_longest_item = false
	opt.clip_text = true
	for n in StrokeSmoother.ALGO_NAMES:
		opt.add_item(n)
	opt.item_selected.connect(func(i: int): _emit("smoothing_algorithm", i))
	row.add_child(opt)
	_sync_list.append(func(): opt.select(clampi(canvas.smoothing_algorithm, 0, opt.item_count - 1)))
	_hint(func() -> String: return StrokeSmoother.get_description(canvas.smoothing_algorithm))
	_catch_up()
	_body.add_child(HSeparator.new())
	_toggle("Hold to Snap to a Shape", "hold_shape_enabled")
	_when(_slider("Hold for", "hold_shape_delay", 0.15, 1.2, 0.05, func(v: float) -> String: return "%.2fs" % v), func() -> bool: return canvas.hold_shape_enabled)


# Smoothing trails behind the pen; this is how much of the gap is closed at the end.
func _catch_up() -> void:
	var on := func() -> bool: return canvas.smoothing > 0.01 and not (canvas.smoothing_algorithm in [2, 12]) and not (canvas.smoothing_algorithm in [5, 9, 10, 14, 15, 16])
	_when(_slider("Catch-Up", "end_catchup_strength", 0.0, 1.0, 0.05, func(v: float) -> String: return "Off" if v < 0.01 else _pct(v)), on)
	_when(_hint(func() -> String: return "How far the end of a stroke reaches for the point where you lifted the pen."), on)


func _dashes(_for_kind: String) -> void:
	_toggle("Dashed", "line_dashed")
	_dash_sliders()


func _dash_sliders() -> void:
	var on := func() -> bool: return canvas.line_dashed
	_when(_slider("Dash Length", "dash_length_scale", 0.4, 3.0, 0.1, _x), on)
	_when(_slider("Gap", "dash_gap_scale", 0.4, 3.0, 0.1, _x), on)


func _highlighter() -> void:
	_size_row()
	_slider("Opacity", "highlighter_opacity", 0.05, 1.0, 0.01)
	_slider("Smoothing", "smoothing", 0.0, 1.0, 0.01)
	_catch_up()
	_toggle("Use Pen Pressure", "use_pressure")


func _area_highlighter() -> void:
	_segment_key("Shape", [[false, "lasso_highlighter", "Around Ink"], [true, "shape_rect", "Rectangle"]], "hull_highlighter_rect_mode")
	var rect := func() -> bool: return canvas.hull_highlighter_rect_mode
	_when(_slider("Distance", "hull_highlighter_radius", 0.0, 50.0, 0.5, _int), func() -> bool: return not canvas.hull_highlighter_rect_mode)
	_when(_slider("Corners", "rect_highlight_corner_radius", 0.0, 200.0, 1.0, _int), rect)
	_slider("Opacity", "hull_highlighter_opacity", 0.05, 1.0, 0.01)


func _shape() -> void:
	if not shape_modes.is_empty():
		var o: Array = []
		for m: Array in shape_modes:
			o.append([m[0], m[1], "", m[2]])
		_segment("", o, func() -> String: return canvas.line_shape_mode, func(m: String): action.emit("shape:" + m))
	_size_row()
	var is_mode := func(ms: Array) -> bool: return canvas.line_shape_mode in ms
	_when(_slider("Corners", "shape_corner_radius", 0.0, 200.0, 1.0, _int), is_mode.bind(["rect", "triangle"]))
	if canvas.line_shape_mode in ["arrow", "coords"]:
		_slider("Arrowhead", "arrow_head_scale", 0.4, 2.5, 0.1, _x)
		var heads: Array = []
		for st: int in InkCanvas.ARROW_STYLE_ORDER:
			heads.append([st, str(InkCanvas.ARROW_STYLE_ICONS[st]), "", str(InkCanvas.ARROW_STYLE_TOOLTIPS[st])])
		_segment_key("Style", heads, "arrow_head_style")
	if canvas.line_shape_mode == "coords":
		var ax: Array = []
		for i in 4:
			ax.append([i, InkCanvas.COORD_MODE_ICONS[i], "", InkCanvas.COORD_MODE_TOOLTIPS[i]])
		_segment_key("Axes", ax, "coord_axes_mode")
		_segment_key("Arrows", [[0, "", "None"], [1, "", "One End"], [2, "", "Both"]], "coord_arrows")
		_toggle("Ticks", "coord_ticks")
		_toggle("Grid", "coord_grid")
		_slider("Spacing", "coord_tick_step", 12.0, 120.0, 2.0, _int)
		var b := Button.new()
		b.text = "Match Paper Grid"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 34
		b.pressed.connect(func(): action.emit("match_grid"))
		_body.add_child(b)
	if canvas.line_shape_mode == "grid":
		_slider("Rows", "grid_shape_rows", 1.0, 24.0, 1.0, _int)
		_slider("Columns", "grid_shape_cols", 1.0, 24.0, 1.0, _int)
	if canvas.line_shape_mode not in ["line", "coords"]:
		_toggle("Fill", "shape_fill_enabled")
		_when(_slider("Fill Opacity", "fill_opacity", 0.05, 1.0, 0.05), func() -> bool: return canvas.shape_fill_enabled)
	_dashes("shape")
	if preset_id == "" and not shape_modes.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_body.add_child(row)
		var l := Label.new()
		l.text = "Shape buttons in toolbar"
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var less := _mini("minus", "slot_remove", row)
		var n := Label.new()
		n.custom_minimum_size.x = 24
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(n)
		_mini("plus", "slot_add", row)
		_sync_list.append(func():
			n.text = str(slot_count)
			less.disabled = slot_count <= 1
		)


func _mini(icon: String, id: String, row: Control) -> Button:
	var b := Button.new()
	UiIcons.apply_button_icon(b, icon, 14.0)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(36, 34)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(func(): action.emit(id))
	row.add_child(b)
	return b


func _eraser() -> void:
	_segment_key("Erases", [[true, "eraser", "What It Touches"], [false, "eraser_stroke", "Whole Strokes"]], "eraser_partial")
	_size_row()
	_toggle("Erase Highlights Too", "eraser_affects_highlighters")
	_toggle("Pen Tail Erases Whole Strokes", "pen_inverted_uses_whole_stroke")


func _lasso_eraser() -> void:
	_segment_key("Area", [[false, "lasso_eraser", "Lasso"], [true, "rect_eraser", "Rectangle"]], "lasso_eraser_rect_mode")
	_segment_key("Erases", [[true, "", "Inside Only"], [false, "", "Whole Strokes"]], "lasso_eraser_partial")
	_toggle("Erase Highlights Too", "eraser_affects_highlighters")


func _select() -> void:
	if group_row.visible == false:
		_segment("", [["lasso", "lasso", "Lasso"], ["rect", "select_square", "Rectangle"], ["vspace", "vertical_space", "Add Space"]], func() -> String:
			if canvas.current_tool == InkCanvas.Tool.VERTICAL_SPACE:
				return "vspace"
			return "rect" if canvas.selection_rect_mode else "lasso", func(m: String): action.emit("subtool:" + m))
	_label("Selects")
	for e in [["Ink", "select_strokes"], ["Highlights", "select_highlights"], ["Images", "select_images"], ["PDF Pages", "select_pdfs"]]:
		_toggle(e[0], e[1])
	if group_row.visible or preset_id != "":
		return
	_label("Own toolbar button")
	for e in [["Rectangle Selection", "rect"], ["Add Space", "vspace"]]:
		var b := CheckButton.new()
		b.text = e[0]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 34
		b.toggled.connect(func(_on: bool):
			if not _syncing:
				action.emit("separate:" + e[1])
		)
		_no_box(b)
		_body.add_child(b)
		_sync_list.append(func(): b.set_pressed_no_signal(bool(separate.get(e[1], false))))
	_label("With something selected")
	var places := [[0, "", "Off"], [1, "", "At It"], [2, "", "On Top"], [3, "", "Both"]]
	_segment_key("Size Slider", places, "selection_size_slider_mode")
	_segment_key("Opacity Slider", places, "selection_opacity_slider_mode")
	_toggle("Fill the Selection Box", "selection_fill_enabled")

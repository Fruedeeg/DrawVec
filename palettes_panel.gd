extends PanelContainer
## Color palettes: a list to pick from, and a second view to build or change one. Picking a
## palette leaves the window open, so palettes can be compared on the page.

signal close_requested
signal apply_requested(colors: Array)
signal custom_changed(list: Array)      # the user's own palettes: [{"name", "colors": [hex]}]

const Motion := preload("res://motion.gd")
const TouchScroll := preload("res://touch_scroll.gd")
const PopupSheet := preload("res://popup_sheet.gd")
const MAX_COLORS := 10
const CARD := Vector2(204, 66)

var pal: Dictionary = {}
var app_mode := "notes"
var assist: Control
var adapt := false                      # dark page: show colors the way they appear on it
var builtin: Array = []
var custom: Array = []
var current: Array = []                 # hex values in use now

var _title: Label
var _back: Button
var _list_view: VBoxContainer
var _edit_view: VBoxContainer
var _scroll: ScrollContainer
var _list: VBoxContainer
var _name: LineEdit
var _row: HBoxContainer
var _picker: ColorPicker
var _save: Button
var _remove: Button
var _edit_idx := -1                     # own palette being changed, or -1 for a new one
var _edit_cols: Array[Color] = []
var _sel := 0
var _syncing := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	v.add_child(head)
	_back = _icon_btn("arrow_left", "Back", show_list)
	head.add_child(_back)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 17)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	head.add_child(_icon_btn("close", "Close", func(): close_requested.emit()))

	_list_view = VBoxContainer.new()
	_list_view.add_theme_constant_override("separation", 8)
	v.add_child(_list_view)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list_view.add_child(_scroll)
	TouchScroll.attach(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	_list_view.add_child(foot)
	foot.add_child(_wide_btn("plus", "New Palette", func(): _open_editor(-1, "", [Color("111827"), Color("3b82f6"), Color("e11d48"), Color("10b981")])))
	foot.add_child(_wide_btn("star", "Save Current", _save_current))

	_edit_view = VBoxContainer.new()
	_edit_view.add_theme_constant_override("separation", 10)
	_edit_view.visible = false
	v.add_child(_edit_view)
	_name = LineEdit.new()
	_name.placeholder_text = "Name"
	_name.custom_minimum_size = Vector2(0, 38)
	_name.add_theme_font_size_override("font_size", 15)
	_edit_view.add_child(_name)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 4)
	_edit_view.add_child(_row)
	_picker = ColorPicker.new()
	UiIcons.configure_simple_color_picker(_picker, 300, 170, 26)
	_picker.color_changed.connect(func(c: Color):
		if _syncing:
			return
		_edit_cols[_sel] = InkCanvas.dark_unadapt_color(c) if adapt else c
		for b in _row.get_children():
			b.queue_redraw()
	)
	_edit_view.add_child(_picker)
	var ef := HBoxContainer.new()
	ef.add_theme_constant_override("separation", 6)
	_edit_view.add_child(ef)
	_remove = _wide_btn("trash", "Remove Color", _remove_color)
	ef.add_child(_remove)
	_save = _wide_btn("check", "Save", _save_edit)
	ef.add_child(_save)


func _icon_btn(icon: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	UiIcons.apply_button_icon(b, icon, 17.0)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(38, 38)
	b.tooltip_text = tip
	b.pressed.connect(cb)
	return b


func _wide_btn(icon: String, text: String, cb: Callable) -> Button:
	var b := Button.new()
	UiIcons.apply_centered(b, icon, 16.0, text, 14)
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 40)
	b.pressed.connect(cb)
	return b


# ---------------------------------------------------------------- List

func show_list() -> void:
	_edit_view.visible = false
	_list_view.visible = true
	_back.visible = false
	_title.text = "Color Palettes"
	rebuild()
	reset_size()


func rebuild() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var cols := 2 if get_parent_control() == null or get_parent_control().size.x > 480.0 else 1
	if not custom.is_empty():
		_section("My Palettes", custom, true, cols)
	if app_mode == "art":
		var studio: Array = []
		var other: Array = []
		for p in builtin:
			var pm := str(p.get("mode", ""))
			if pm == "art":
				studio.append(p)
			elif pm != "notes":
				other.append(p)
		if not studio.is_empty():
			_section("Studio Palettes", studio, false, cols)
		if not other.is_empty():
			_section("More Palettes", other, false, cols)
	elif app_mode == "notes":
		var filtered: Array = []
		for p in builtin:
			if str(p.get("mode", "")) != "art":
				filtered.append(p)
		_section("Built-in", filtered, false, cols)
	else:
		_section("Built-in", builtin, false, cols)
	var room := get_parent_control().size.y - 190.0 if get_parent_control() != null else 420.0
	_scroll.custom_minimum_size = Vector2(cols * (CARD.x + 8.0) + 6.0, clampf(_list.get_combined_minimum_size().y, 80.0, minf(room, 440.0)))


func _section(title: String, src: Array, own: bool, cols: int) -> void:
	var l := Label.new()
	l.text = title
	l.modulate.a = 0.6
	l.add_theme_font_size_override("font_size", 13)
	_list.add_child(l)
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	_list.add_child(g)
	for i in src.size():
		g.add_child(_card(src[i], i if own else -1))


static func _same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if str(a[i]).trim_prefix("#").to_lower() != str(b[i]).trim_prefix("#").to_lower():
			return false
	return true


func _shown(hex: String) -> Color:
	var c := Color.html(hex)
	return InkCanvas.dark_adapt_color(c) if adapt else c


func _card(p: Dictionary, own_idx: int) -> Button:
	var hexes: Array = p.get("colors", [])
	var on := _same(hexes, current)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = CARD
	var acc := Color(pal.get("accent", Color(0.42, 0.68, 1.0)), 1.0)
	var txt: Color = pal.get("text", Color.WHITE)
	var rad := int(pal.get("btn_radius", 6)) + 2
	for st in ["normal", "hover", "pressed"]:
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		sb.bg_color = Color(acc, 0.22) if on else Color(txt, 0.06 if st == "normal" else 0.12)
		var lined := int(pal.get("border_w", 1)) > 1
		sb.border_color = acc if on or not lined else Color(pal["border"], 0.45)
		sb.set_border_width_all(2 if on else int(lined))
		sb.set_corner_radius_all(rad)
		b.add_theme_stylebox_override(st, sb)
	b.draw.connect(func():
		# One band of color per entry: easier to judge together than separate dots.
		var r := Rect2(8, 8, b.size.x - 16, 24)
		var n := maxi(1, hexes.size())
		for i in hexes.size():
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			sb.bg_color = _shown(str(hexes[i]))
			if i == 0:
				sb.corner_radius_top_left = rad - 2
				sb.corner_radius_bottom_left = rad - 2
			if i == hexes.size() - 1:
				sb.corner_radius_top_right = rad - 2
				sb.corner_radius_bottom_right = rad - 2
			var x0 := roundf(r.position.x + r.size.x * i / n)
			var x1 := roundf(r.position.x + r.size.x * (i + 1) / n)
			b.draw_style_box(sb, Rect2(x0, r.position.y, x1 - x0, r.size.y))
		var f := b.get_theme_font("font", "Label")
		var tl := TextLine.new()
		tl.add_string(str(p.get("name", "Palette")), f, 14)
		tl.width = b.size.x - 52.0
		tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tl.draw(b.get_canvas_item(), Vector2(10, 49.0 - tl.get_size().y * 0.5).round(), txt)
	)
	b.pressed.connect(func():
		apply_requested.emit(hexes.map(func(h: Variant) -> Color: return Color.html(str(h))))
		current = hexes.duplicate()
		_keep_scroll(rebuild)
	)
	var m := _icon_btn("more_horizontal", "More", func(): pass)
	m.custom_minimum_size = Vector2(38, 32)
	m.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	m.offset_left = -41
	m.offset_right = -3
	m.offset_top = -34
	m.offset_bottom = -2
	m.modulate.a = 0.7
	m.pressed.connect(func(): _open_menu(p, own_idx, m.get_global_rect()))
	b.add_child(m)
	return b


func _keep_scroll(f: Callable) -> void:
	var y := _scroll.scroll_vertical
	f.call()
	await get_tree().process_frame
	_scroll.scroll_vertical = y


func _open_menu(p: Dictionary, own_idx: int, anchor: Rect2) -> void:
	var items: Array = []
	if own_idx >= 0:
		items = [["edit", "pen", "Edit"], ["dup", "drag_duplicate", "Duplicate"], [], ["!del", "trash", "Delete"]]
	else:
		items = [["dup", "pen", "Edit a Copy"]]
	var s := PopupSheet.open(get_parent_control(), anchor, pal, items, [], "", str(p.get("name", "")))
	s.chosen.connect(func(id: String):
		var cols: Array = (p.get("colors", []) as Array).map(func(h: Variant) -> Color: return Color.html(str(h)))
		match id:
			"edit": _open_editor(own_idx, str(p.get("name", "")), cols)
			"dup": _open_editor(-1, str(p.get("name", "")) + " Copy", cols)
			"del":
				var before := custom.duplicate(true)
				custom.remove_at(own_idx)
				custom_changed.emit(custom)
				_keep_scroll(rebuild)
				if assist != null:
					assist.notify_user("Deleted", "Undo", func():
						custom = before
						custom_changed.emit(custom)
						rebuild()
					)
	)


func _save_current() -> void:
	for p: Dictionary in custom:
		if _same(p["colors"], current):
			if assist != null:
				assist.notify_user("Already saved")
			return
	_open_editor(-1, "", current.map(func(h: Variant) -> Color: return Color.html(str(h))))


# ---------------------------------------------------------------- Editor

func _open_editor(idx: int, pname: String, cols: Array) -> void:
	_edit_idx = idx
	_edit_cols.assign(cols)
	_sel = 0
	_name.text = pname
	_title.text = "Edit Palette" if idx >= 0 else "New Palette"
	_list_view.visible = false
	_edit_view.visible = true
	_back.visible = true
	_rebuild_row()
	reset_size()
	Motion.slide_in_x(_edit_view, 24.0)


func _rebuild_row() -> void:
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	var acc := Color(pal.get("accent", Color(0.42, 0.68, 1.0)), 1.0)
	var txt: Color = pal.get("text", Color.WHITE)
	var n := _edit_cols.size() + (1 if _edit_cols.size() < MAX_COLORS else 0)
	for i in n:
		var add := i == _edit_cols.size()
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(26, 40)
		b.tooltip_text = "Add Color" if add else ""
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.draw.connect(func():
			var r := Rect2(Vector2(2, 5), b.size - Vector2(4, 10))
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			sb.set_corner_radius_all(UiIcons.soft(7))
			if add:
				sb.bg_color = Color(txt, 0.08)
				b.draw_style_box(sb, r)
				var c := r.get_center()
				b.draw_line(c - Vector2(6, 0), c + Vector2(6, 0), txt, 2.0, true)
				b.draw_line(c - Vector2(0, 6), c + Vector2(0, 6), txt, 2.0, true)
				return
			if i >= _edit_cols.size():
				return
			sb.bg_color = InkCanvas.dark_adapt_color(_edit_cols[i]) if adapt else _edit_cols[i]
			sb.border_color = acc if i == _sel else Color(txt, 0.2)
			sb.set_border_width_all(3 if i == _sel else 1)
			b.draw_style_box(sb, r.grow(2.0) if i == _sel else r)
		)
		b.pressed.connect(func():
			if add:
				_edit_cols.append(_edit_cols[_sel] if not _edit_cols.is_empty() else Color.BLACK)
				_sel = _edit_cols.size() - 1
				_rebuild_row()
			else:
				_sel = i
				_sync_picker()
				for o in _row.get_children():
					o.queue_redraw()
		)
		_row.add_child(b)
	_remove.disabled = _edit_cols.size() <= 1
	_remove.modulate.a = 0.5 if _remove.disabled else 1.0
	_sync_picker()


func _sync_picker() -> void:
	_syncing = true
	var c := _edit_cols[_sel]
	_picker.color = Color(InkCanvas.dark_adapt_color(c) if adapt else c, 1.0)
	_syncing = false


func _remove_color() -> void:
	if _edit_cols.size() <= 1:
		return
	_edit_cols.remove_at(_sel)
	_sel = clampi(_sel, 0, _edit_cols.size() - 1)
	_rebuild_row()


func _save_edit() -> void:
	var hexes := _edit_cols.map(func(c: Color) -> String: return c.to_html(false))
	var nm := _name.text.strip_edges()
	if nm == "":
		nm = "Palette %d" % (custom.size() + 1)
	var e := {"name": nm, "colors": hexes}
	if _edit_idx >= 0 and _edit_idx < custom.size():
		custom[_edit_idx] = e
	else:
		custom.append(e)
	custom_changed.emit(custom)
	apply_requested.emit(_edit_cols.duplicate())
	current = hexes
	show_list()

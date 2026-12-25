extends PanelContainer
## All saved tools at a glance, each shown the way it writes. Tap to use one, hold and drag to
## reorder, "..." for the rest.

signal close_requested
signal use_requested(id: String)
signal save_requested
signal action_requested(id: String, action: String, value: Variant)
signal order_changed(ids: Array)

const Motion := preload("res://motion.gd")
const TouchScroll := preload("res://touch_scroll.gd")
const PopupSheet := preload("res://popup_sheet.gd")
const TILE := Vector2(150, 98)
const COLS := 3

var pal: Dictionary = {}
var paper := Color(0.98, 0.97, 0.94)
var dark_paper := false
var active_id := ""
var in_toolbar: Array = []

var _grid: GridContainer
var _scroll: ScrollContainer
var _touch: Node
var _empty: Label
var _hint: Label
var _save: Button
var _save_sample: Control
var _save_label: Label
var _current: Dictionary = {}
var _hold: Timer
var _press_tile: Control = null
var _press_pos := Vector2.ZERO
var _drag := false
var _edit: LineEdit


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := Label.new()
	t.text = "Tool Presets"
	t.add_theme_font_size_override("font_size", 17)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var x := Button.new()
	UiIcons.apply_button_icon(x, "close", 17.0)
	x.flat = true
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(38, 38)
	x.pressed.connect(func(): close_requested.emit())
	head.add_child(x)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_scroll)
	_touch = TouchScroll.attach(_scroll, true)
	_grid = GridContainer.new()
	_grid.columns = COLS
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_scroll.add_child(_grid)

	_empty = Label.new()
	_empty.text = "Set up a tool the way you like it, with its color and size, and save it here. It also gets its own button in the toolbar."
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.custom_minimum_size = Vector2(290, 0)
	_empty.modulate.a = 0.65
	_empty.add_theme_font_size_override("font_size", 14)
	v.add_child(_empty)
	_hint = Label.new()
	_hint.text = "Hold and drag to reorder"
	_hint.modulate.a = 0.5
	_hint.add_theme_font_size_override("font_size", 12)
	v.add_child(_hint)

	_save = Button.new()
	_save.focus_mode = Control.FOCUS_NONE
	_save.custom_minimum_size = Vector2(0, 52)
	_save.pressed.connect(func(): save_requested.emit())
	v.add_child(_save)
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 6)
	_save.add_child(m)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 12)
	m.add_child(h)
	_save_sample = Control.new()
	_save_sample.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_save_sample.custom_minimum_size = Vector2(96, 40)
	_save_sample.draw.connect(func():
		_paper_box(_save_sample, Rect2(Vector2.ZERO, _save_sample.size))
		draw_sample(_save_sample, Rect2(Vector2.ZERO, _save_sample.size).grow(-6.0), _current, dark_paper)
	)
	h.add_child(_save_sample)
	_save_label = Label.new()
	_save_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_save_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_save_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_save_label.add_theme_font_size_override("font_size", 15)
	h.add_child(_save_label)

	_hold = Timer.new()
	_hold.one_shot = true
	_hold.wait_time = 0.3
	_hold.timeout.connect(_on_hold)
	add_child(_hold)


func fill(presets: Array, current: Dictionary) -> void:
	_end_edit(false)
	_current = current
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	for p: Dictionary in presets:
		_grid.add_child(_make_tile(p))
	var n := presets.size()
	_scroll.visible = n > 0
	_empty.visible = n == 0
	_hint.visible = n > 1
	var cols := COLS
	if get_parent_control() != null:
		cols = clampi(int((get_parent_control().size.x - 48.0) / (TILE.x + 8.0)), 1, COLS)
	_grid.columns = cols
	var rows := ceili(float(n) / cols)
	_scroll.custom_minimum_size = Vector2(cols * (TILE.x + 8.0) + 4.0, minf(rows * (TILE.y + 8.0) - 4.0, 3.4 * (TILE.y + 8.0)))
	_save.disabled = current.is_empty()
	_save.modulate.a = 0.5 if current.is_empty() else 1.0
	_save_label.text = "This tool cannot be saved" if current.is_empty() else "Save Current Tool"
	_save_sample.queue_redraw()


func _paper_box(c: Control, r: Rect2) -> void:
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.bg_color = paper
	sb.set_corner_radius_all(int(pal.get("btn_radius", 6)))
	c.draw_style_box(sb, r)


func _make_tile(p: Dictionary) -> Control:
	var t := Control.new()
	t.custom_minimum_size = TILE
	t.set_meta("preset", p)
	t.tooltip_text = str(p.get("name", ""))
	t.draw.connect(_draw_tile.bind(t))
	t.gui_input.connect(_on_tile_input.bind(t))
	return t


func _draw_tile(t: Control) -> void:
	var p: Dictionary = t.get_meta("preset")
	var id := str(p.get("id", ""))
	var acc := Color(pal.get("accent", Color(0.42, 0.68, 1.0)), 1.0)
	var txt: Color = pal.get("text", Color.WHITE)
	var on := id == active_id
	var box := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	box.bg_color = Color(acc, 0.22) if on else (Color(txt, 0.12) if t == _press_tile else Color(txt, 0.06))
	box.border_color = acc
	box.set_border_width_all(2 if on or (_drag and t == _press_tile) else 0)
	box.set_corner_radius_all(int(pal.get("hud_radius", 10)) - 1)
	t.draw_style_box(box, Rect2(Vector2.ZERO, t.size))
	var pr := Rect2(6, 6, t.size.x - 12, t.size.y - 38)
	_paper_box(t, pr)
	draw_sample(t, pr.grow(-7.0), p, dark_paper)
	var font := t.get_theme_font("font", "Label")
	var y := t.size.y - 16.0 + (font.get_ascent(13) - font.get_descent(13)) * 0.5
	var ic := UiIcons.get_icon(str(p.get("icon", "pen")), 15.0)
	if ic != null:
		t.draw_texture(ic, Vector2(8, t.size.y - 23.0).round(), Color(1, 1, 1, 0.8))
	var tl := TextLine.new()
	tl.add_string(str(p.get("name", "Preset")), font, 13)
	tl.width = t.size.x - 28.0 - 28.0
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tl.draw(t.get_canvas_item(), Vector2(28, t.size.y - 16.0 - tl.get_size().y * 0.5).round(), txt)
	var dots := UiIcons.get_icon("more_horizontal", 16.0)
	t.draw_texture(dots, Vector2(t.size.x - 23.0, t.size.y - 24.0).round(), Color(1, 1, 1, 0.6))
	if not in_toolbar.has("preset:" + id):
		# Not in the toolbar: say so quietly.
		t.draw_string(font, Vector2(12, 19), "not in toolbar", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.0, 0.0, 0.0, 0.45) if paper.get_luminance() > 0.5 else Color(1, 1, 1, 0.5))


# ---------------------------------------------------------------- Pointer

func _on_tile_input(ev: InputEvent, t: Control) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_down(t, ev.position)
		else:
			_up(t, ev.position)
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
		_open_menu(t, Rect2(t.global_position + ev.position, Vector2.ZERO))
	elif ev is InputEventMouseMotion and _press_tile == t:
		_move(t.global_position + ev.position)
	elif not Input.emulate_mouse_from_touch:
		if ev is InputEventScreenTouch and ev.index == 0:
			if ev.pressed:
				_down(t, ev.position)
			else:
				_up(t, ev.position)
		elif ev is InputEventScreenDrag and ev.index == 0 and _press_tile == t:
			_move(t.global_position + ev.position)


func _down(t: Control, p: Vector2) -> void:
	_end_edit(true)
	_press_tile = t
	_press_pos = t.global_position + p
	_drag = false
	_touch.track_begin(_press_pos)
	_hold.start()
	t.queue_redraw()


func _on_hold() -> void:
	if _press_tile == null or _touch.is_scrolling():
		return
	_drag = true
	Input.vibrate_handheld(12)
	_press_tile.z_index = 2
	Motion.press(_press_tile, true)
	_press_tile.queue_redraw()


func _move(g: Vector2) -> void:
	if _touch.is_scrolling():
		_touch.track(g)
		return
	if _drag:
		var over := -1
		for i in _grid.get_child_count():
			var c: Control = _grid.get_child(i)
			if Rect2(c.global_position, c.size).has_point(g):
				over = i
		if over >= 0 and over != _press_tile.get_index():
			_grid.move_child(_press_tile, over)
		return
	if g.distance_to(_press_pos) > 9.0:
		_hold.stop()
		_touch.track(g)


func _up(t: Control, p: Vector2) -> void:
	_hold.stop()
	if _press_tile == null:
		return
	var was_drag := _drag
	_press_tile = null
	_drag = false
	t.z_index = 0
	t.queue_redraw()
	if _touch.is_scrolling():
		_touch.release()
		return
	if was_drag:
		Motion.press(t, false)
		if (t.global_position + p).distance_to(_press_pos) < 9.0:
			_open_menu(t, Rect2(_press_pos, Vector2.ZERO))
			return
		var ids: Array = []
		for c in _grid.get_children():
			ids.append(str((c.get_meta("preset") as Dictionary)["id"]))
		order_changed.emit(ids)
	elif not Rect2(Vector2.ZERO, t.size).has_point(p):
		return
	elif p.x > t.size.x - 34.0 and p.y > t.size.y - 36.0:
		_open_menu(t, Rect2(t.global_position + Vector2(t.size.x - 34.0, t.size.y - 30.0), Vector2(34, 30)))
	else:
		use_requested.emit(str((t.get_meta("preset") as Dictionary)["id"]))


# ---------------------------------------------------------------- Menu and renaming

func _open_menu(t: Control, anchor: Rect2) -> void:
	open_preset_menu(get_parent_control(), anchor, t.get_meta("preset"))


## The same menu for a tile here and for a preset's button in the toolbar.
func open_preset_menu(host: Control, anchor: Rect2, p: Dictionary) -> void:
	var id := str(p["id"])
	var shown := in_toolbar.has("preset:" + id)
	var s := PopupSheet.open(host, anchor, pal, [
		["rename", "pen", "Rename"],
		["update", "check", "Update to Current Settings"],
		["dup", "copy", "Duplicate"],
		["bar", "minus" if shown else "plus", "Remove from Toolbar" if shown else "Add to Toolbar"],
		[], ["!del", "trash", "Delete"]
	], [], "", str(p.get("name", "")))
	s.chosen.connect(func(a: String):
		if a == "rename" and is_visible_in_tree():
			start_rename(id)
		else:
			action_requested.emit(id, a, null)
	)


func start_rename(id: String) -> void:
	for t: Control in _grid.get_children():
		if str((t.get_meta("preset") as Dictionary)["id"]) != id:
			continue
		_end_edit(true)
		_edit = LineEdit.new()
		_edit.text = str((t.get_meta("preset") as Dictionary).get("name", ""))
		_edit.add_theme_font_size_override("font_size", 14)
		_edit.position = Vector2(3, TILE.y - 33.0)
		_edit.size = Vector2(TILE.x - 6.0, 30)
		_edit.set_meta("id", id)
		_edit.text_submitted.connect(func(_x: String): _end_edit(true))
		_edit.focus_exited.connect(func(): _end_edit(true))
		t.add_child(_edit)
		_edit.grab_focus()
		_edit.select_all()
		_scroll.ensure_control_visible(t)
		return


func _end_edit(keep: bool) -> void:
	if _edit == null:
		return
	var e := _edit
	_edit = null
	var txt := e.text.strip_edges()
	e.queue_free()
	if keep and txt != "":
		action_requested.emit(str(e.get_meta("id")), "name", txt)


# ---------------------------------------------------------------- Samples

static func ink_of(p: Dictionary, dark: bool) -> Color:
	var hex := str(p.get("color", ""))
	if hex == "":
		return Color(0.9, 0.92, 0.95) if dark else Color(0.25, 0.28, 0.33)
	var c := Color.html(hex)
	if dark and not str(p.get("tool_kind", "")).contains("highlighter"):
		c = InkCanvas.dark_adapt_color(c)
	return c


static func _wave(r: Rect2, amp: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 37:
		var t := i / 36.0
		pts.append(Vector2(r.position.x + r.size.x * t, r.get_center().y + sin(t * TAU * 1.5 + 0.4) * amp * (1.0 - 0.25 * t)))
	return pts


## Draws what the preset puts on the page, in its color, width and opacity.
static func draw_sample(ci: Control, r: Rect2, p: Dictionary, dark := false) -> void:
	if p.is_empty() or r.size.x < 4.0:
		return
	var kind := str(p.get("tool_kind", "pen"))
	var st: Dictionary = p.get("settings", {})
	var col := ink_of(p, dark)
	var faint := Color(0.5, 0.52, 0.56, 0.75)
	match kind:
		"pen":
			var w := clampf(float(st.get("brush_size", 3.0)) * 1.15, 1.2, r.size.y * 0.5)
			var pts := _wave(r.grow_individual(-w * 0.5, 0, -w * 0.5, 0), maxf(2.0, (r.size.y - w) * 0.42))
			if bool(st.get("pen_fill_enabled", false)):
				var poly := pts.duplicate()
				ci.draw_colored_polygon(PackedVector2Array([pts[3], pts[8], pts[14], pts[17]]), Color(col, clampf(float(st.get("fill_opacity", 0.5)), 0.1, 1.0) * 0.6))
				poly.clear()
			_stroke(ci, pts, w, col, bool(st.get("line_dashed", false)), int(st.get("stroke_taper_mode", 0)) > 0)
		"highlighter":
			var w := clampf(float(st.get("highlighter_size", 16.0)) * 0.9, 5.0, r.size.y)
			_stroke(ci, _wave(r.grow_individual(-6, 0, -6, 0), r.size.y * 0.13), 1.6, faint, false, false)
			var y := r.get_center().y
			ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(col, clampf(float(p.get("opacity", 0.5)), 0.15, 1.0)), w)
		"hull_highlighter":
			var rr := r.grow_individual(-r.size.x * 0.12, 0, -r.size.x * 0.12, 0)
			_stroke(ci, _wave(rr.grow(-6.0), r.size.y * 0.13), 1.6, faint, false, false)
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			sb.bg_color = Color(col, clampf(float(p.get("opacity", 0.5)), 0.15, 1.0))
			sb.set_corner_radius_all(roundi(clampf(float(st.get("rect_highlight_corner_radius", 0.0)), 0.0, 14.0)) if bool(st.get("hull_highlighter_rect_mode", false)) else roundi(r.size.y * 0.5))
			ci.draw_style_box(sb, rr)
		"shape":
			_shape(ci, r, p, st, col)
		"text":
			var fs := roundi(clampf(float(st.get("text_size", 20.0)), 12.0, r.size.y * 0.95))
			var f := ci.get_theme_font("font", "Label")
			var tw := f.get_string_size("Text", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			ci.draw_string(f, Vector2(r.get_center().x - tw * 0.5, r.get_center().y + (f.get_ascent(fs) - f.get_descent(fs)) * 0.5).round(), "Text", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		"eraser":
			var pts := _wave(r, r.size.y * 0.2)
			_stroke(ci, pts, 2.4, faint, false, false)
			var er := clampf(float(st.get("eraser_radius_px", 14.0)) * 0.6, 4.0, r.size.y * 0.5)
			var c := r.get_center()
			if bool(st.get("eraser_partial", true)):
				ci.draw_circle(c, er, Color(0.12, 0.13, 0.16) if dark else Color(0.98, 0.97, 0.94), true, -1.0, true)
			ci.draw_arc(c, er, 0, TAU, 32, faint, 1.6, true)
		"select":
			_stroke(ci, _wave(r.grow(-9.0), r.size.y * 0.13), 1.8, faint, false, false)
			var c2 := Color(0.24, 0.5, 0.92)
			if bool(st.get("selection_rect_mode", false)):
				_dashes(ci, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]), 1.6, c2)
			else:
				var el := PackedVector2Array()
				for i in 41:
					el.append(r.get_center() + Vector2(cos(i / 40.0 * TAU) * r.size.x * 0.48, sin(i / 40.0 * TAU) * r.size.y * 0.48))
				_dashes(ci, el, 1.6, c2)


static func _shape(ci: Control, r: Rect2, p: Dictionary, st: Dictionary, col: Color) -> void:
	var w := clampf(float(st.get("brush_size", 3.0)), 1.2, 7.0)
	var mode := str(st.get("line_shape_mode", "line"))
	var b := r.grow(-w * 0.5)
	b = Rect2(Vector2(r.get_center().x - minf(b.size.x, b.size.y * 1.9) * 0.5, b.position.y), Vector2(minf(b.size.x, b.size.y * 1.9), b.size.y))
	var pts := PackedVector2Array()
	match mode:
		"line":
			pts = PackedVector2Array([Vector2(r.position.x + w, b.end.y), Vector2(r.end.x - w, b.position.y)])
		"arrow":
			var a := Vector2(r.position.x + w, b.end.y)
			var e := Vector2(r.end.x - w, b.position.y)
			var d := (e - a).normalized()
			_stroke(ci, PackedVector2Array([e - d.rotated(0.45) * 13.0, e, e - d.rotated(-0.45) * 13.0]), w, col, false, false)
			pts = PackedVector2Array([a, e])
		"rect":
			pts = PackedVector2Array([b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y), b.position])
		"triangle":
			pts = PackedVector2Array([Vector2(b.get_center().x, b.position.y), b.end, Vector2(b.position.x, b.end.y), Vector2(b.get_center().x, b.position.y)])
		"circle", "ellipse":
			for i in 41:
				pts.append(b.get_center() + Vector2(cos(i / 40.0 * TAU) * b.size.x * 0.5, sin(i / 40.0 * TAU) * b.size.y * 0.5))
		_:
			var ic := UiIcons.get_icon(str(p.get("icon", "shape_line")), minf(30.0, r.size.y))
			if ic != null:
				ci.draw_texture(ic, (r.get_center() - ic.get_size() * 0.5).round(), col if not UiIcons.light_ui_mode else Color.WHITE)
			return
	if bool(st.get("shape_fill_enabled", false)) and pts.size() > 3:
		ci.draw_colored_polygon(pts.slice(0, pts.size() - 1), Color(col, clampf(float(st.get("fill_opacity", 0.5)), 0.1, 1.0)))
	_stroke(ci, pts, w, col, bool(st.get("line_dashed", false)), false)


static func _stroke(ci: Control, pts: PackedVector2Array, w: float, col: Color, dashed: bool, taper: bool) -> void:
	if dashed:
		_dashes(ci, pts, w, col)
		return
	if taper:
		var n := pts.size() - 1
		for i in n:
			var k := sin(PI * (i + 0.5) / n)
			var ww := maxf(0.9, w * (0.25 + 0.75 * minf(1.0, k * 1.6)))
			ci.draw_line(pts[i], pts[i + 1], col, ww, true)
			ci.draw_circle(pts[i + 1], ww * 0.5, col, true, -1.0, true)
		return
	ci.draw_polyline(pts, col, w, true)
	if col.a > 0.99:
		ci.draw_circle(pts[0], w * 0.5, col, true, -1.0, true)
		ci.draw_circle(pts[pts.size() - 1], w * 0.5, col, true, -1.0, true)


static func _dashes(ci: Control, pts: PackedVector2Array, w: float, col: Color) -> void:
	var on := maxf(5.0, w * 2.2)
	var off := maxf(4.0, w * 1.6)
	var left := on
	var drawing := true
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		while a.distance_to(b) > 0.01:
			var step := minf(left, a.distance_to(b))
			var m := a.move_toward(b, step)
			if drawing:
				ci.draw_line(a, m, col, w, true)
			a = m
			left -= step
			if left <= 0.01:
				drawing = not drawing
				left = on if drawing else off

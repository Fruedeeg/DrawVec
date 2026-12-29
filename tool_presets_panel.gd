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
var _save_ink: InkSample
const InkSample := preload("res://ink_sample.gd")
const InkSheet := preload("res://ink_sheet.gd")
var _sheet: InkSheet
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
	_empty.text = "Save a tool with its color and size, then get it back with one tap."
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.custom_minimum_size = Vector2(290, 0)
	_empty.modulate.a = 0.65
	_empty.add_theme_font_size_override("font_size", 14)
	v.add_child(_empty)
	_hint = Label.new()
	_hint.text = "Pin to show in the toolbar. Hold and drag to reorder."
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size.x = 290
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
	)
	_save_ink = InkSample.new()
	_save_ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	_save_sample.add_child(_save_ink)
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
	if _sheet != null:
		_sheet.queue_free()
	_sheet = InkSheet.new()
	_sheet.cell = TILE - Vector2(24, 48)
	add_child(_sheet)
	for p: Dictionary in presets:
		_grid.add_child(_make_tile(p))
	if is_inside_tree():
		_sheet.start(get_viewport())
	var n := presets.size()
	_scroll.visible = n > 0
	_empty.visible = n == 0
	_hint.visible = n > 0
	var cols := COLS
	if get_parent_control() != null:
		cols = clampi(int((get_parent_control().size.x - 48.0) / (TILE.x + 8.0)), 1, COLS)
	_grid.columns = cols
	var rows := ceili(float(n) / cols)
	_scroll.custom_minimum_size = Vector2(cols * (TILE.x + 8.0) + 4.0, minf(rows * (TILE.y + 8.0) - 4.0, 3.4 * (TILE.y + 8.0)))
	_save.disabled = current.is_empty()
	_save.modulate.a = 0.5 if current.is_empty() else 1.0
	_save_label.text = "Can't Save This Tool" if current.is_empty() else "Save Current Tool"
	_save_sample.queue_redraw()
	_save_ink.show_with(func(ci: Control, r: Rect2): draw_sample(ci, r, _current, dark_paper, paper))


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
	var ink := _sheet.add(draw_sample.bind(p, dark_paper, paper), prepare.bind(_sheet.cell, p, dark_paper))
	ink.position = Vector2(12, 11)
	t.add_child(ink)
	return t


func _draw_tile(t: Control) -> void:
	var p: Dictionary = t.get_meta("preset")
	var id := str(p.get("id", ""))
	var acc := Color(pal.get("accent", Color(0.42, 0.68, 1.0)), 1.0)
	var txt: Color = pal.get("text", Color.WHITE)
	var on := id == active_id
	var box := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	box.bg_color = Color(acc, 0.22) if on else (Color(txt, 0.12) if t == _press_tile else Color(txt, 0.06))
	var lined := int(pal.get("border_w", 1)) > 1
	var ring := on or (_drag and t == _press_tile)
	box.border_color = acc if ring or not lined else Color(pal["border"], 0.45)
	box.set_border_width_all(2 if ring else int(lined))
	box.set_corner_radius_all(int(pal.get("hud_radius", 10)) - 1)
	t.draw_style_box(box, Rect2(Vector2.ZERO, t.size))
	var pr := Rect2(6, 6, t.size.x - 12, t.size.y - 38)
	_paper_box(t, pr)
	var font := t.get_theme_font("font", "Label")
	var y := t.size.y - 16.0 + (font.get_ascent(13) - font.get_descent(13)) * 0.5
	var ic := UiIcons.get_icon(str(p.get("icon", "pen")), 15.0)
	if ic != null:
		t.draw_texture(ic, Vector2(8, t.size.y - 23.0).round(), Color(1, 1, 1, 0.8))
	var tl := TextLine.new()
	tl.add_string(str(p.get("name", "Preset")), font, 13)
	tl.width = t.size.x - 28.0 - 54.0
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tl.draw(t.get_canvas_item(), Vector2(28, t.size.y - 16.0 - tl.get_size().y * 0.5).round(), txt)
	var pinned := in_toolbar.has("preset:" + id)
	var pin := UiIcons.get_icon("pin", 14.0)
	if pinned:
		t.draw_circle(Vector2(t.size.x - 39.0, t.size.y - 16.0), 10.0, Color(acc, 0.35), true, -1.0, true)
	t.draw_texture(pin, (Vector2(t.size.x - 39.0, t.size.y - 16.0) - pin.get_size() * 0.5).round(), Color(1, 1, 1, 1.0 if pinned else 0.4))
	var dots := UiIcons.get_icon("more_horizontal", 16.0)
	t.draw_texture(dots, Vector2(t.size.x - 23.0, t.size.y - 24.0).round(), Color(1, 1, 1, 0.6))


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
	Motion.buzz(12)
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
	elif p.x > t.size.x - 54.0 and p.x <= t.size.x - 27.0 and p.y > t.size.y - 36.0:
		action_requested.emit(str((t.get_meta("preset") as Dictionary)["id"]), "bar", null)
	elif p.x > t.size.x - 34.0 and p.y > t.size.y - 36.0:
		_open_menu(t, Rect2(t.global_position + Vector2(t.size.x - 34.0, t.size.y - 30.0), Vector2(34, 30)))
	else:
		use_requested.emit(str((t.get_meta("preset") as Dictionary)["id"]))


# ---------------------------------------------------------------- Menu and renaming

func _open_menu(t: Control, anchor: Rect2) -> void:
	open_preset_menu(get_parent_control(), anchor, t.get_meta("preset"))


## The same menu for a tile here and for a preset's button in the toolbar.
func open_preset_menu(host: Control, anchor: Rect2, p: Dictionary, beside: Control = null) -> void:
	var id := str(p["id"])
	var shown := in_toolbar.has("preset:" + id)
	var s := PopupSheet.open(host, anchor, pal, [
		["rename", "pen", "Rename"],
		["update", "check", "Use Current Settings"],
		["dup", "drag_duplicate", "Duplicate"],
		["bar", "minus" if shown else "plus", "Remove from Toolbar" if shown else "Add to Toolbar"],
		[], ["!del", "trash", "Delete"]
	], [], "", str(p.get("name", "")), beside)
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
	if dark and not p.has("exact") and not str(p.get("tool_kind", "")).contains("highlighter"):
		c = InkCanvas.dark_adapt_color(c)
	return c


static func _wave(r: Rect2, amp: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 37:
		var t := i / 36.0
		pts.append(Vector2(r.position.x + r.size.x * t, r.get_center().y + sin(t * TAU * 1.5 + 0.4) * amp * (1.0 - 0.25 * t)))
	return pts


# Settings that belong to the app and not to a preset; the workspace keeps them current.
static var min_pressure := 0.3
static var pressure_on := true
static var dash_scale := 1.0
static var gap_scale := 1.0


## Draws what the preset puts on the page at its real size: the same width rules, shape
## geometry and highlight blending the page uses.
static func draw_sample(ci: Control, r: Rect2, p: Dictionary, dark := false, paper := Color.TRANSPARENT) -> void:
	if p.is_empty() or r.size.x < 4.0:
		return
	if paper.a <= 0.0:
		paper = Color(0.12, 0.13, 0.16) if dark else Color(0.98, 0.97, 0.94)
	var kind := str(p.get("tool_kind", "pen"))
	var st: Dictionary = p.get("settings", {})
	var col := ink_of(p, dark)
	if kind == "pen":
		var rd := _rich_dark(p, st, dark)
		if not rd.is_empty():
			st = rd
			col = Color.html(str(p["color"]))
	var faint := Color(0.5, 0.52, 0.56, 0.75)
	match kind:
		"pen":
			_pen(ci, r, st, col)
		"highlighter" when not (st.get("hl_look", {}) as Dictionary).is_empty():
			var over := {"brush_size": minf(float(st.get("highlighter_size", 16.0)), r.size.y * 0.5), "width_dynamics_strength": 0.0, "pen_look": st["hl_look"]}
			_pen(ci, r, over, _marker(col, float(p.get("opacity", 0.5)), dark, paper))
		"highlighter":
			var w := clampf(float(st.get("highlighter_size", 16.0)), 2.0, r.size.y)
			var x := r.get_center().x
			var half := minf(r.size.x * 0.5, maxf(70.0, r.size.x * 0.42))
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			sb.bg_color = _marker(col, float(p.get("opacity", 0.5)), dark, paper)
			sb.set_corner_radius_all(ceili(w * 0.5))
			sb.corner_detail = 12
			ci.draw_style_box(sb, Rect2(x - half, r.get_center().y - w * 0.5, half * 2.0, w))
			_stroke(ci, _wave(Rect2(x - half, r.position.y, half * 2.0, r.size.y).grow_individual(-12, 0, -12, 0), minf(7.0, r.size.y * 0.13)), 1.6, faint, false)
		"hull_highlighter":
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			sb.bg_color = _marker(col, float(p.get("opacity", 0.5)), dark, paper)
			sb.corner_detail = 12
			var box := r.grow_individual(-r.size.x * 0.12, 0, -r.size.x * 0.12, 0)
			var ink := box.grow(-6.0)
			if bool(st.get("hull_highlighter_rect_mode", false)):
				sb.set_corner_radius_all(roundi(clampf(float(st.get("rect_highlight_corner_radius", 0.0)), 0.0, minf(box.size.x, box.size.y) * 0.5)))
			else:
				# The area follows what it surrounds, at the chosen distance.
				var pad := clampf(float(st.get("hull_highlighter_radius", 8.0)), 0.0, r.size.y * 0.5 - 7.0)
				ink = Rect2(box.position.x + 24.0, r.get_center().y - 7.0, box.size.x - 48.0, 14.0)
				box = ink.grow(pad)
				sb.set_corner_radius_all(roundi(pad))
			ci.draw_style_box(sb, box)
			_stroke(ci, _wave(ink, 6.0), 1.6, faint, false)
		"shape":
			_shape(ci, r, st, col)
		"text":
			var fs := roundi(clampf(float(st.get("text_size", 20.0)), 8.0, r.size.y * 0.95))
			var f := ci.get_theme_font("font", "Label")
			var tw := f.get_string_size("Text", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			ci.draw_string(f, Vector2(r.get_center().x - tw * 0.5, r.get_center().y + (f.get_ascent(fs) - f.get_descent(fs)) * 0.5).round(), "Text", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		"eraser":
			_stroke(ci, _wave(r, r.size.y * 0.2), 2.4, faint, false)
			var er := clampf(float(st.get("eraser_radius_px", 14.0)), 0.5, r.size.y * 0.5)
			var c := r.get_center()
			if bool(st.get("eraser_partial", true)):
				ci.draw_circle(c, er, paper, true, -1.0, true)
			ci.draw_arc(c, er, 0, TAU, 32, faint, 1.6, true)
		"select":
			_stroke(ci, _wave(r.grow(-9.0), r.size.y * 0.13), 1.8, faint, false)
			var c2 := Color(0.24, 0.5, 0.92)
			if bool(st.get("selection_rect_mode", false)):
				_dashes(ci, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]), 1.6, c2)
			else:
				var el := PackedVector2Array()
				for i in 41:
					el.append(r.get_center() + Vector2(cos(i / 40.0 * TAU) * r.size.x * 0.48, sin(i / 40.0 * TAU) * r.size.y * 0.48))
				_dashes(ci, el, 1.6, c2)


## A highlight as it ends up on this paper: multiplied on light pages, laid over on dark ones.
static func _marker(col: Color, op: float, dark: bool, paper: Color) -> Color:
	op = clampf(op, 0.05, 1.0)
	if not dark:
		return Color(paper * Color.WHITE.lerp(col, op), 1.0)
	var c := col.lerp(Color.WHITE, clampf((0.35 - col.get_luminance()) * 0.65, 0.0, 0.35))
	return Color(paper.lerp(c, clampf(op * 0.58, 0.0, 0.62)), 1.0)


## One stroke written the way a hand would: the pen presses down and lets go again, is quick
## on the straight parts and slow in the turns, and leans over more toward the end.
static var _geo := {}                    # what was worked out before, see _pen_geo()
static var _geo_lock := Mutex.new()


## Works out the stroke of a pen sample ahead of time. Safe on any thread.
static func prepare(size: Vector2, p: Dictionary, dark: bool) -> void:
	if str(p.get("tool_kind", "pen")) == "pen" and not p.is_empty():
		var st: Dictionary = p.get("settings", {})
		var rd := _rich_dark(p, st, dark)
		if rd.is_empty():
			_pen_geo(size, st, ink_of(p, dark))
		else:
			_pen_geo(size, rd, Color.html(str(p["color"])))


# Brushes with colors of their own turn them around for a dark page themselves.
static func _rich_dark(p: Dictionary, st: Dictionary, dark: bool) -> Dictionary:
	var look: Dictionary = st.get("pen_look", {})
	if not dark or p.has("exact") or str(p.get("color", "")) == "" or not (PenDynamics.Brush.is_rich(look) or look.has("more")):
		return {}
	var out := st.duplicate()
	out["_dark"] = true
	return out


## Strokes someone drew on the try-out pad, made with this pen.
static func draw_tracks(ci: Control, tracks: Array, p: Dictionary, dark: bool, paper: Color) -> void:
	var st: Dictionary = p.get("settings", {})
	var col := ink_of(p, dark)
	var size := float(st.get("brush_size", 3.0))
	if str(p.get("tool_kind", "")) == "highlighter":
		col = _marker(col, float(p.get("opacity", 0.5)), dark, paper)
		size = float(st.get("highlighter_size", 16.0))
		st = {"width_dynamics_strength": 0.0, "pen_look": st.get("hl_look", {})}
	else:
		var rd := _rich_dark(p, st, dark)
		if not rd.is_empty():
			st = rd
			col = Color.html(str(p["color"]))
	for t: Dictionary in tracks:
		var s := stroke_along(t["p"], t["raw"], t["v"], t["tilt"], size, st, col, t["seed"])
		if s.color == Color.BLACK or not s.has_look():
			s.color = col
		_ink(ci, s, col if not st.has("_dark") else InkCanvas.dark_adapt_color(col))


static func _pen(ci: Control, r: Rect2, st: Dictionary, col: Color) -> void:
	var g := _pen_geo(r.size, st, col)
	_ready_for(ci, g["bands"].any(func(e: Array) -> bool: return e[3] != null))
	ci.draw_set_transform(r.position)
	if g["fill"].size() >= 3:
		_tris(ci, g["fill"], Color(col, col.a * clampf(float(g["fill_a"]), 0.0, 1.0)))
	if g["tris"].size() >= 3:
		_soft_tris(ci, g["tris"], col, g["edges"])
		for e: Array in g["bands"]:
			if e[3] != null:
				_ink_tris(ci, e[1], e[3], e[4], e)
			else:
				_soft_tris(ci, e[1], e[0], e[2])
	ci.draw_set_transform(Vector2.ZERO)


static func _pen_geo(size: Vector2, st: Dictionary, col: Color) -> Dictionary:
	var toned: bool = int(st.get("ink_effect", 0)) != 0 or not (st.get("pen_look", {}) as Dictionary).is_empty()
	var key := hash([size, st, PenDynamics.own_points, min_pressure, pressure_on, dash_scale, gap_scale, col if toned else Color.BLACK])
	_geo_lock.lock()
	var g: Dictionary = _geo.get(key, {})
	_geo_lock.unlock()
	if g.is_empty():
		var s := _pen_stroke(Rect2(Vector2.ZERO, size), st, col)
		for i in s.widths.size():
			s.widths[i] = maxf(0.25, s.widths[i] - 0.5)
		s._stale = true
		g = {"tris": s.ensure_tris(), "edges": _edges(s.ensure_tris()) if s.ensure_tris().size() <= 9000 else PackedVector2Array(), "fill": s.ensure_fill_tris(), "fill_a": s.fill_alpha,
			"bands": s.cached_extra_color_tris.map(func(e: Dictionary) -> Array: return [e["color"], e["tris"], PackedVector2Array() if e.has("cols") else _edges(e["tris"]), e.get("cols"), e.get("grit", Vector2.ZERO), e if e.has("cust") else null])}
		_geo_lock.lock()
		if _geo.size() > 220:
			_geo.clear()
		_geo[key] = g
		_geo_lock.unlock()
	return g


static func _pen_stroke(r: Rect2, st: Dictionary, col: Color) -> Stroke:
	var size := clampf(float(st.get("brush_size", 3.0)), 0.4, r.size.y * 0.7)
	var amp := maxf(3.0, (r.size.y - size * 1.5) * 0.45)
	var pts := PackedVector2Array()
	var n := 110
	var body := int((st.get("pen_look", {}) as Dictionary).get("body", 0))
	var calm := (body == 2 or body == 3) and r.size.x < 200.0
	for i in n + 1:
		var t := i / float(n)
		# Loops lean over themselves a little, so every direction occurs.
		var a := t * TAU * 2.5
		if calm:
			# Shapes and patterns are easier to see on a quiet line.
			pts.append(Vector2(r.position.x + size * 0.5 + (r.size.x - size) * t, r.get_center().y - sin(t * TAU) * amp * 0.5))
			continue
		pts.append(Vector2(r.position.x + 8.0 + (r.size.x - 22.0) * t + sin(a) * 6.0, r.get_center().y - cos(a) * amp))
	var raws := PackedFloat32Array()
	var vs := PackedFloat32Array()
	var tilts := PackedVector2Array()
	for i in n + 1:
		var t := i / float(n)
		raws.append(0.06 + 0.94 * pow(sin(PI * t), 1.3))
		vs.append(150.0 + 1250.0 * pow(absf(sin(t * TAU * 2.5)), 1.5) * lerpf(0.5, 1.0, t))
		tilts.append(Vector2.from_angle(-0.9) * lerpf(0.0, 0.8, t))
	return stroke_along(pts, raws, vs, tilts, size, st, col)


## A stroke as this pen makes it, for a way with pressure, speed and tilt at each point.
static func stroke_along(pts: PackedVector2Array, raws: PackedFloat32Array, vs: PackedFloat32Array, tilts: PackedVector2Array, size: float, st: Dictionary, col: Color, seed_no := 77) -> Stroke:
	var n := pts.size() - 1
	var mode := int(st.get("width_dynamics_mode", 0))
	var strength := float(st.get("width_dynamics_strength", 1.0))
	var curve := int(st.get("pressure_curve_mode", 0))
	var ws := PackedFloat32Array()
	ws.resize(pts.size())
	var last_v := 300.0
	var run := 0.0
	var curv := 0.0
	var ang := (pts[mini(1, n)] - pts[0]).angle()
	var w := -1.0
	var min_p := float(st.get("min_pressure_scale", min_pressure))
	var use_p := bool(st.get("use_pressure", pressure_on))
	var slope := PenDynamics.width_slope_for_mode(mode) * pow(6.0, float(st.get("width_response", 0.5)) * 2.0 - 1.0) * size
	var fx := int(st.get("ink_effect", 0))
	var tones := PackedByteArray()
	var tone := -1.0
	var sense := {}
	var Brush := PenDynamics.Brush
	var full_look: Dictionary = Brush.tidy(st["pen_look"]) if st.get("pen_look") is Dictionary else {}
	var links: Dictionary = full_look.get("by", {})
	for k in Brush.channels(full_look):
		sense[k] = PackedByteArray()
	# What the inputs say right now, for settings of the pen that follow one.
	var says := {"pressure": 0.6, "speed": 0.4, "tilt": 0.3, "wide": 1.0, "at": pts[0]}
	var drive := func(what: String) -> float:
		return says[what] if says.has(what) else (Brush.outer_input(what, full_look, says.get("way", 0.0), says.get("ang", 0.0), says["at"], says["wide"], seed_no) if not Brush.INPUTS[what][2] else 0.5)
	var with := func(key: String, v: float) -> float:
		return Brush.pushed(key, v, links[key], drive) if links.has(key) else v
	var fixed := {}
	for i in pts.size():
		var t := i / float(maxi(1, n))
		var raw := raws[i]
		var d := pts[mini(i + 1, n)] - pts[clampi(i, 0, maxi(0, n - 1))]
		var na := d.angle()
		curv = lerpf(curv, clampf(absf(angle_difference(ang, na)) / maxf(d.length(), 1.0), 0.0, 0.25), 0.4)
		ang = na
		run += d.length()
		var v := vs[i]
		var tilt := tilts[i]
		var p := PenDynamics.shape_pressure(raw, curve)
		if not links.is_empty():
			says.merge({"pressure": p if use_p else 0.6, "speed": clampf(v / PenDynamics.Tuning.speed_full, 0.0, 1.0), "tilt": clampf(tilt.length(), 0.0, 1.0), "lean": fposmod(t * 0.5 + 0.1, 1.0), "roll": fposmod(t * 0.5 + 0.1, 1.0),
				"bend": clampf(curv / 0.06, 0.0, 1.0), "time": t, "way": run / maxf(size, 0.01), "ang": ang, "at": pts[i]}, true)
			if i == mini(5, n):
				for key: String in ["pen_taper", "pen_taper_len", "pen_fill", "pen_dash", "pen_gap"]:
					fixed[key] = with.call(key, 1.0)
				fixed["look"] = Brush.for_stroke(full_look, drive)
			slope = PenDynamics.width_slope_for_mode(mode) * pow(6.0, with.call("pen_react", float(st.get("width_response", 0.5))) * 2.0 - 1.0) * size
		var tw := PenDynamics.compute_width(size, mode, with.call("pen_press", strength), with.call("pen_least", min_p), use_p, p, true, v, ang, tilt, with.call("pen_nib", float(st.get("nib_angle_deg", 45.0))), curv, (v - last_v) * 60.0, run, 0.0, false, st.get("width_mix", {}))
		tw *= with.call("pen_size", 1.0)
		says["wide"] = tw / maxf(size, 0.01)
		last_v = v
		w = tw if w < 0.0 else clampf(tw, w - slope * d.length(), w + slope * d.length())
		ws[i] = w
		for k: String in sense:
			var x := 0.5
			match k:
				"pressure": x = p if use_p else 0.6
				"speed": x = v / PenDynamics.Tuning.speed_full
				"tilt": x = tilt.length()
				"lean", "roll": x = fposmod(t * 0.5 + 0.1, 1.0)
				"bend": x = curv / 0.06
				"time": x = t
				# Picks up some orange on the way.
				"mix_r": x = lerpf(col.r, 0.96, 0.75 * smoothstep(0.25, 0.8, t))
				"mix_g": x = lerpf(col.g, 0.55, 0.75 * smoothstep(0.25, 0.8, t))
				"mix_b": x = lerpf(col.b, 0.2, 0.75 * smoothstep(0.25, 0.8, t))
				# The other side of the brush gets less of it.
				"mix2_r": x = lerpf(col.r, 0.96, 0.4 * smoothstep(0.35, 0.95, t))
				"mix2_g": x = lerpf(col.g, 0.55, 0.4 * smoothstep(0.35, 0.95, t))
				"mix2_b": x = lerpf(col.b, 0.2, 0.4 * smoothstep(0.35, 0.95, t))
				"mix_a", "mix2_a": x = 1.0
			sense[k].append(clampi(roundi(x * 255.0), 0, 255))
		if fx != 0:
			var k := PenDynamics.ink_tone(fx, float(st.get("ink_strength", 1.0)), p if use_p else 0.6, v, ang, tilt, run, float(st.get("ink_length", 300.0)))
			tone = k if tone < 0.0 or fx in [3, 4, 5, 8] else lerpf(tone, k, 0.4)
			tones.append(clampi(roundi(tone * 255.0), 0, 255))
	ws = PenDynamics.apply_stroke_taper(pts, ws, int(st.get("stroke_taper_mode", 0)), float(st.get("stroke_taper_strength", 1.0)) * float(fixed.get("pen_taper", 1.0)), 1.0, float(st.get("stroke_taper_length", 1.0)) * float(fixed.get("pen_taper_len", 1.0)))
	var s := Stroke.new()
	s.points = pts
	s.widths = ws
	if fx != 0:
		s.tone_kind = Stroke.TONE_HUE if fx == PenDynamics.Ink.RAINBOW else Stroke.TONE_BLEND
		s.tones = tones
		s.color = col
		s.color2 = PenDynamics.second_color(col, str(st.get("ink_color2", "light")))
	var look: Variant = st.get("pen_look")
	if look is Dictionary and not look.is_empty():
		s.look = fixed.get("look", Brush.for_stroke(full_look, drive))
		s.look_seed = seed_no
		s.look_full = size
		s.sense = sense
		s.color = col
		s.color2 = PenDynamics.second_color(col, str(st.get("ink_color2", "light")))
		s.seal_look()
		s.on_dark = st.has("_dark")
	s.is_dashed = bool(st.get("line_dashed", false))
	s.dash_scale = dash_scale * float(fixed.get("pen_dash", 1.0))
	s.gap_scale = gap_scale * float(fixed.get("pen_gap", 1.0))
	s.fill_alpha = float(st.get("fill_opacity", 0.5)) * float(fixed.get("pen_fill", 1.0)) if bool(st.get("pen_fill_enabled", false)) else 0.0
	return s


static func _shape(ci: Control, r: Rect2, st: Dictionary, col: Color) -> void:
	var w := clampf(float(st.get("brush_size", 3.0)), 0.4, r.size.y * 0.4)
	var mode := str(st.get("line_shape_mode", "line"))
	var s := Stroke.new()
	s.shape_type = mode
	s.is_dashed = bool(st.get("line_dashed", false))
	s.dash_scale = dash_scale
	s.gap_scale = gap_scale
	var b := r.grow(-w * 0.5 - 1.0)
	b.size.x = minf(b.size.x, b.size.y * 2.2)
	b.position.x = r.get_center().x - b.size.x * 0.5
	var from := Vector2(maxf(r.position.x + w, r.get_center().x - 80.0), b.end.y)
	var to := Vector2(minf(r.end.x - w, r.get_center().x + 80.0), b.position.y)
	s.shape_center = b.get_center()
	s.shape_half_size = b.size * 0.5
	if bool(st.get("shape_fill_enabled", false)) and mode != "line" and mode != "coords":
		s.fill_alpha = float(st.get("fill_opacity", 0.5))
	match mode:
		"line":
			s.points = PackedVector2Array([from, to])
		"arrow":
			var dy := (from.y - to.y) * 0.25
			s.shape_control_points = PackedVector2Array([from - Vector2(0, dy), to + Vector2(0, dy)])
			s.arrow_head_scale = float(st.get("arrow_head_scale", 1.0))
			s.arrow_head_style = int(st.get("arrow_head_style", 0)) & 7
		"curve":
			s.shape_control_points = PackedVector2Array([Vector2(from.x, r.get_center().y + b.size.y * 0.3), Vector2(r.get_center().x, r.get_center().y - b.size.y * 0.5), Vector2(to.x, r.get_center().y + b.size.y * 0.3)])
		"triangle":
			s.shape_control_points = PackedVector2Array([Vector2(b.get_center().x, b.position.y), b.end, Vector2(b.position.x, b.end.y)])
		"coords":
			s.coord_axes_mode = clampi(int(st.get("coord_axes_mode", 0)), 0, 3)
			s.coord_arrows = clampi(int(st.get("coord_arrows", 1)), 0, 2)
			s.coord_ticks = bool(st.get("coord_ticks", false))
			s.coord_grid = bool(st.get("coord_grid", false))
			s.coord_tick_step = clampf(float(st.get("coord_tick_step", 24.0)), 8.0, 200.0)
			s.coord_origin_frac = Stroke.default_coord_origin_frac(s.coord_axes_mode)
			s.arrow_head_scale = float(st.get("arrow_head_scale", 1.0))
			s.arrow_head_style = int(st.get("arrow_head_style", 0)) & 7
		"grid":
			s.grid_rows = clampi(int(st.get("grid_shape_rows", 3)), 1, 24)
			s.grid_cols = clampi(int(st.get("grid_shape_cols", 3)), 1, 24)
	if mode == "rect" or mode == "triangle":
		s.shape_corner_radius = float(st.get("shape_corner_radius", 0.0))
	s.rebuild_shape_geometry(w, false)
	_ink(ci, s, col)


## Puts a real stroke on a control. Its triangles have hard edges here, so each one also gets a
## hairline in the same color that softens them.
static func _ink(ci: Control, s: Stroke, col: Color) -> void:
	for i in s.widths.size():
		s.widths[i] = maxf(0.25, s.widths[i] - 0.5)
	s._stale = true
	var tris := s.ensure_tris()
	var fill := s.ensure_fill_tris()
	if fill.size() >= 3:
		_tris(ci, fill, Color(col, col.a * clampf(s.fill_alpha, 0.0, 1.0)))
	if tris.size() < 3:
		return
	_ready_for(ci, ci.material != null or s.cached_extra_color_tris.any(func(e: Dictionary) -> bool: return e.has("cols")))
	_soft_tris(ci, tris, col)
	for e: Dictionary in s.cached_extra_color_tris:
		if e.has("cols"):
			_ink_tris(ci, e["tris"], e["cols"], e["grit"], [e])
		else:
			_soft_tris(ci, e["tris"], e["color"])


# Brushes with grain or paint need our shader, and with it only meshes can be drawn.
static func _ready_for(ci: Control, paint: bool) -> void:
	var m: Material = Stroke.Brush.Paint.material() if paint else null
	if ci.material != m:
		ci.material = m


static func _put_mesh(ci: Control, m: Mesh) -> void:
	# The control only remembers the number of a mesh, so somebody has to keep it alive.
	var kept: Array = ci.get_meta("meshes", [])
	ci.set_meta("meshes", kept.slice(-60) + [m])
	ci.draw_mesh(m, null)


static func _plain_mesh(v: PackedVector2Array, cols: PackedColorArray, uvs := PackedVector2Array()) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_COLOR] = cols
	if not uvs.is_empty():
		a[Mesh.ARRAY_TEX_UV] = uvs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


# Triangles that bring a color for each corner.
static func _ink_tris(ci: Control, v: PackedVector2Array, cols: PackedColorArray, grit := Vector2.ZERO, from := []) -> void:
	for x: Variant in from:
		if x is Dictionary and x.has("cust"):
			if not x.has("mesh"):
				x["mesh"] = Stroke.Brush.Paint.make_mesh([x["tris"], x["cols"], x["uvs"], x["cust"], x["idx"], x.get("own")])
			_put_mesh(ci, x["mesh"])
			return
	if v.size() >= 3:
		_put_mesh(ci, _plain_mesh(v, cols, PackedVector2Array() if grit == Vector2.ZERO else Stroke.PaperGrain.spread(grit, v.size())))


static func _soft_tris(ci: Control, tris: PackedVector2Array, col: Color, edges := PackedVector2Array()) -> void:
	_tris(ci, tris, col)
	if tris.size() > 9000 or ci.material != null:
		return
	ci.draw_multiline(edges if not edges.is_empty() else _edges(tris), col, 0.5, true)


static func _edges(tris: PackedVector2Array) -> PackedVector2Array:
	var edges := PackedVector2Array()
	edges.resize(tris.size() * 2)
	for i in range(0, tris.size() - 2, 3):
		edges[i * 2] = tris[i]
		edges[i * 2 + 1] = tris[i + 1]
		edges[i * 2 + 2] = tris[i + 1]
		edges[i * 2 + 3] = tris[i + 2]
		edges[i * 2 + 4] = tris[i + 2]
		edges[i * 2 + 5] = tris[i]
	return edges


static func _tris(ci: Control, v: PackedVector2Array, col: Color) -> void:
	if ci.material != null:
		var cols := PackedColorArray()
		cols.resize(v.size())
		cols.fill(col)
		_put_mesh(ci, _plain_mesh(v, cols))
		return
	var idx := PackedInt32Array(range(v.size() - v.size() % 3))
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, v, PackedColorArray([col]))


static func _stroke(ci: Control, pts: PackedVector2Array, w: float, col: Color, dashed: bool) -> void:
	if dashed:
		_dashes(ci, pts, w, col)
	else:
		ci.draw_polyline(pts, col, w, true)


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

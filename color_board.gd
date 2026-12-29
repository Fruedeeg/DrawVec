extends VBoxContainer
## Everything to choose a color with: a wheel, a hex field, matching colors, shades and the colors
## used before.

signal picked(c: Color)                  # while choosing
signal chosen(c: Color)                  # when the finger lets go

const SwatchRow := preload("res://swatch_row.gd")
const MATCHES := [["Opposite", [180]], ["Similar", [-40, -20, 20, 40]], ["Triad", [120, 240]], ["Split", [150, 210]], ["Square", [90, 180, 270]]]

var pal: Dictionary = {}
var color := Color.BLACK
var before := Color.BLACK
var _h := 0.0
var _s := 0.0
var _v := 0.0
var _wheel: Control
var _look: Control
var _look_hover := false
var _hex: LineEdit
var _bars: Array = []
var _bar_vals: Array = []
var _match := 0
var _rows := {}
var _held := ""
var _quiet := false


func setup(theme_def: Dictionary, wheel := 178.0) -> void:
	pal = theme_def
	add_theme_constant_override("separation", 6)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	add_child(top)
	_wheel = Control.new()
	_wheel.custom_minimum_size = Vector2(wheel, wheel)
	_wheel.mouse_filter = Control.MOUSE_FILTER_STOP
	_wheel.draw.connect(_draw_wheel)
	_wheel.gui_input.connect(_on_wheel)
	top.add_child(_wheel)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 5)
	top.add_child(side)
	_look = Control.new()
	_look.custom_minimum_size = Vector2(0, 38)
	_look.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_look.tooltip_text = "Tap the right half to go back"
	_look.mouse_entered.connect(func():
		_look_hover = true
		_look.queue_redraw()
	)
	_look.mouse_exited.connect(func():
		_look_hover = false
		_look.queue_redraw()
	)
	_look.draw.connect(func():
		var rad := mini(int(pal.get("btn_radius", 6)), 8)
		var half_w := _look.size.x * 0.5
		var sb_l := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		sb_l.bg_color = color
		sb_l.corner_radius_top_left = rad
		sb_l.corner_radius_bottom_left = rad
		_look.draw_style_box(sb_l, Rect2(Vector2.ZERO, Vector2(half_w, _look.size.y)))
		var sb_r := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		sb_r.bg_color = before
		sb_r.corner_radius_top_right = rad
		sb_r.corner_radius_bottom_right = rad
		_look.draw_style_box(sb_r, Rect2(Vector2(half_w, 0), Vector2(_look.size.x - half_w, _look.size.y)))
		var ring := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		ring.draw_center = false
		ring.border_color = Color(pal.get("text", Color.WHITE), 0.22)
		ring.set_border_width_all(1)
		ring.set_corner_radius_all(rad)
		_look.draw_style_box(ring, Rect2(Vector2.ZERO, _look.size))
		if _look_hover and color.to_html(false) != before.to_html(false):
			var f := _look.get_theme_font("font", "Label")
			var txt_col := Color(0.08, 0.08, 0.1, 0.9) if before.get_luminance() > 0.5 else Color(1, 1, 1, 0.9)
			var tw := f.get_string_size("Revert", HORIZONTAL_ALIGNMENT_LEFT, -1, UiIcons.whole_text(11)).x
			_look.draw_string(f, Vector2(half_w + maxf(2.0, (half_w - tw) * 0.5), _look.size.y * 0.5 + 4.0), "Revert", HORIZONTAL_ALIGNMENT_LEFT, -1, UiIcons.whole_text(11), txt_col)
	)
	_look.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and ev.position.x > _look.size.x * 0.5:
			_take(before, true)
	)
	side.add_child(_look)
	_hex = LineEdit.new()
	_hex.custom_minimum_size.y = 32
	_hex.max_length = 7
	_hex.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hex.text_submitted.connect(func(t: String):
		if Color.html_is_valid(t):
			_take(Color.html(t), true)
		_hex.release_focus()
	)
	_hex.text_changed.connect(func(t: String):
		if t.trim_prefix("#").length() == 6 and Color.html_is_valid(t):
			_take(Color.html(t), true, false)
	)
	side.add_child(_hex)
	for i in 3:
		side.add_child(_bar(i))
	_rows["match"] = _row("")
	_rows["shades"] = _row("Shades")
	_rows["note"] = _row("Palette")
	_rows["last"] = _row("Recent")
	var m := OptionButton.new()
	m.focus_mode = Control.FOCUS_NONE
	m.custom_minimum_size = Vector2(92, 30)
	m.add_theme_font_size_override("font_size", 12)
	m.fit_to_longest_item = false
	for e: Array in MATCHES:
		m.add_item(e[0])
	m.item_selected.connect(func(i: int):
		_match = i
		_fill()
	)
	var head: Control = _rows["match"].get_parent()
	head.get_child(0).queue_free()
	head.add_child(m)
	head.move_child(m, 0)


# A slider for hue, saturation or brightness that shows where it leads.
func _bar(which: int) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = ["H", "S", "B"][which]
	l.custom_minimum_size.x = 12
	l.add_theme_font_size_override("font_size", 12)
	h.add_child(l)
	var c := Control.new()
	c.custom_minimum_size = Vector2(60, 26)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.draw.connect(func():
		var r := Rect2(6, 7, c.size.x - 12, 12)
		var n := 18
		for i in n:
			var a := _with(which, float(i) / n)
			var b := _with(which, float(i + 1) / n)
			var x0 := r.position.x + r.size.x * i / n
			var x1 := r.position.x + r.size.x * (i + 1) / n
			c.draw_polygon(PackedVector2Array([Vector2(x0, r.position.y), Vector2(x1, r.position.y), Vector2(x1, r.end.y), Vector2(x0, r.end.y)]), PackedColorArray([a, b, b, a]))
		c.draw_rect(r, Color(pal.get("text", Color.WHITE), 0.22), false, 1.0)
		var x := r.position.x + r.size.x * float([_h, _s, _v][which])
		c.draw_circle(Vector2(x, 13), 9.0, Color(0, 0, 0, 0.35), true, -1.0, true)
		c.draw_circle(Vector2(x, 13), 8.0, Color.WHITE, true, -1.0, true)
		c.draw_circle(Vector2(x, 13), 5.5, color, true, -1.0, true)
	)
	c.gui_input.connect(func(ev: InputEvent):
		var down: bool = ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed
		if down or (ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT):
			var x := clampf((ev.position.x - 6.0) / (c.size.x - 12.0), 0.0, 1.0)
			match which:
				0: _h = minf(x, 0.9999)
				1: _s = x
				2: _v = x
			_from_hsv()
			c.accept_event()
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			_done()
	)
	h.add_child(c)
	_bars.append(c)
	var vlbl := Label.new()
	vlbl.custom_minimum_size.x = 34
	vlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vlbl.add_theme_font_size_override("font_size", 11)
	vlbl.modulate.a = 0.7
	h.add_child(vlbl)
	_bar_vals.append(vlbl)
	return h


func _with(which: int, x: float) -> Color:
	match which:
		0: return Color.from_hsv(minf(x, 0.9999), 0.85, 0.95)
		1: return Color.from_hsv(_h, x, maxf(_v, 0.25))
	return Color.from_hsv(_h, _s, x)


func _row(title: String) -> SwatchRow:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	add_child(h)
	var l := Label.new()
	l.text = title
	l.custom_minimum_size.x = 92
	l.modulate.a = 0.7
	l.add_theme_font_size_override("font_size", 12)
	h.add_child(l)
	var sw := SwatchRow.new()
	sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sw.picked.connect(func(hex: String): _take(Color.html(hex), true))
	h.add_child(sw)
	return sw


## Shows a color without telling anyone. palette and recent are lists of hex values.
func show_color(c: Color, palette: Array, recent: Array, fresh := false) -> void:
	c.a = 1.0
	if fresh:
		before = c
	var same := c.to_html(false) == color.to_html(false)
	if _held != "" and same:
		return
	color = c
	if not same or fresh:
		# Gray and black keep the hue one came from.
		if c.s > 0.004 and c.v > 0.004:
			_h = c.h
		if c.v > 0.004:
			_s = c.s
		_v = c.v
	_rows["note"].get_parent().visible = not palette.is_empty()
	_rows["last"].get_parent().visible = not recent.is_empty()
	_set_row("note", palette)
	_set_row("last", recent.slice(0, 9))
	_fill()


var _shown := {}


func _set_row(id: String, list: Array) -> void:
	var key := hash([list, pal.get("accent")])
	if _shown.get(id) != key:
		_shown[id] = key
		_rows[id].setup(list, "", Color(pal.get("accent", Color.SKY_BLUE), 1.0), pal.get("text", Color.WHITE), 28.0)


func _fill() -> void:
	if not _hex.has_focus():
		_hex.text = "#" + color.to_html(false)
	if _held == "":
		var m: Array = []
		for deg: int in MATCHES[_match][1]:
			m.append(Color.from_hsv(fposmod(_h + deg / 360.0, 1.0), _s, _v).to_html(false))
		_set_row("match", m)
		var sh: Array = []
		var B := PenDynamics.Brush
		var lab: Vector3 = B._lab(color)
		for i in 9:
			var l := lerpf(0.95, 0.18, i / 8.0)
			sh.append((B._from_lab(Vector3(l, lab.y * (1.0 - absf(l - 0.6) * 0.7), lab.z * (1.0 - absf(l - 0.6) * 0.7))) as Color).to_html(false))
		_set_row("shades", sh)
	_wheel.queue_redraw()
	_look.queue_redraw()
	if _bar_vals.size() == 3:
		(_bar_vals[0] as Label).text = "%d°" % roundi(_h * 360.0)
		(_bar_vals[1] as Label).text = "%d%%" % roundi(_s * 100.0)
		(_bar_vals[2] as Label).text = "%d%%" % roundi(_v * 100.0)
	for b: Control in _bars:
		b.queue_redraw()


func _take(c: Color, final: bool, set_text := true) -> void:
	if set_text:
		_hex.release_focus()
	show_color_values(c)
	picked.emit(color)
	if final:
		chosen.emit(color)


func show_color_values(c: Color) -> void:
	color = Color(c, 1.0)
	if c.s > 0.004 and c.v > 0.004:
		_h = c.h
	_s = c.s
	_v = c.v
	_fill()


func _from_hsv() -> void:
	color = Color.from_hsv(_h, _s, _v)
	_held = _held if _held != "" else "bar"
	_fill()
	picked.emit(color)


func _done() -> void:
	_held = ""
	_fill()
	chosen.emit(color)


func _square() -> Rect2:
	var r := _wheel.size.x * 0.5
	var h := (r - 20.0) * 0.7
	return Rect2(Vector2(r - h, r - h), Vector2(h, h) * 2.0)


func _draw_wheel() -> void:
	var m := _wheel.size * 0.5
	var r1 := m.x - 1.0
	var r0 := r1 - 16.0
	var n := 72
	for i in n:
		var a := Vector2.from_angle(TAU * i / n)
		var b := Vector2.from_angle(TAU * (i + 1) / n)
		var ca := Color.from_hsv(float(i) / n, 0.9, 0.98)
		var cb := Color.from_hsv(fposmod(float(i + 1) / n, 1.0), 0.9, 0.98)
		_wheel.draw_polygon(PackedVector2Array([m + a * r0, m + a * r1, m + b * r1, m + b * r0]), PackedColorArray([ca, ca, cb, cb]))
	_wheel.draw_arc(m, r1, 0, TAU, 96, Color(pal.get("text", Color.WHITE), 0.18), 1.0, true)
	_wheel.draw_arc(m, r0, 0, TAU, 96, Color(pal.get("text", Color.WHITE), 0.18), 1.0, true)
	var q := _square()
	var full := Color.from_hsv(_h, 1.0, 1.0)
	var box := PackedVector2Array([q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)])
	_wheel.draw_polygon(box, PackedColorArray([Color.WHITE, full, full, Color.WHITE]))
	_wheel.draw_polygon(box, PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color.BLACK, Color.BLACK]))
	_wheel.draw_rect(q, Color(pal.get("text", Color.WHITE), 0.22), false, 1.0)
	var at := q.position + Vector2(_s, 1.0 - _v) * q.size
	var on := m + Vector2.from_angle(_h * TAU) * (r0 + 8.0)
	for e: Array in [[at, color], [on, full]]:
		_wheel.draw_circle(e[0], 9.0, Color(0, 0, 0, 0.35), true, -1.0, true)
		_wheel.draw_circle(e[0], 8.0, Color.WHITE, true, -1.0, true)
		_wheel.draw_circle(e[0], 5.5, e[1], true, -1.0, true)


func _on_wheel(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			var d: float = ev.position.distance_to(_wheel.size * 0.5)
			_held = "ring" if d > _wheel.size.x * 0.5 - 20.0 else "square"
			_move(ev.position)
		elif _held != "":
			_done()
		_wheel.accept_event()
	elif ev is InputEventMouseMotion and _held in ["ring", "square"]:
		_move(ev.position)
		_wheel.accept_event()


func _move(p: Vector2) -> void:
	if _held == "ring":
		_h = minf(fposmod((p - _wheel.size * 0.5).angle() / TAU, 1.0), 0.9999)
		if _s < 0.02:
			# Turning the wheel on gray should show something.
			_s = 0.8
			_v = maxf(_v, 0.7)
	else:
		var q := _square()
		_s = clampf((p.x - q.position.x) / q.size.x, 0.0, 1.0)
		_v = clampf(1.0 - (p.y - q.position.y) / q.size.y, 0.0, 1.0)
	_from_hsv()

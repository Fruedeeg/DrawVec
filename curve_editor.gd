extends VBoxContainer
## A curve to draw with the finger, the pen or the mouse, with ready-made ones below. Curves can be
## copied from one setting or pen to another.

signal kept                              # a curve was added to one's own or taken out

const Curves := preload("res://curves.gd")
const NumPad := preload("res://num_pad.gd")

const UiThemes := preload("res://ui_themes.gd")
var pal: Dictionary = {}
var now := Callable()                    # the curve as it is
var put := Callable()                    # takes over a new one
var live := Callable()                   # what comes in right now, 0 to 1, or -1
var names := ["Pressure", ""]            # what goes in and what comes out
var _pad: Control
var _pts: Array = []
var _sel := -1
var _held := -1
var _hover := -1
var _off := Vector2.ZERO
var _out := false                        # the held point is far outside and goes away when let go
var _row: HBoxContainer
var _tip: Label
var _vals: Array = []
var _tiles: HFlowContainer
var _btn_paste: Button
var _seen := -1.0
var _corner: Button
var _hold: Timer
var _from := Vector2.ZERO


func setup(p_pal: Dictionary, p_now: Callable, p_put: Callable, high: float, p_names: Array, p_live := Callable()) -> void:
	pal = p_pal
	now = p_now
	put = p_put
	live = p_live
	names = p_names
	add_theme_constant_override("separation", 6)
	_pad = Control.new()
	_pad.custom_minimum_size.y = high
	_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	_pad.mouse_default_cursor_shape = Control.CURSOR_CROSS
	_pad.set_meta("no_scroll", true)
	_pad.draw.connect(_draw_pad)
	_pad.gui_input.connect(_on_pad)
	add_child(_pad)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 3)
	add_child(_row)
	_tip = Label.new()
	_tip.text = "Tap to add a point. Hold one to make it straight."
	_tip.add_theme_font_size_override("font_size", 12)
	_tip.modulate.a = 0.6
	_tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tip.clip_text = true
	_tip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tip.custom_minimum_size.y = 32
	_tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_row.add_child(_tip)
	for axis in 2:
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if NumPad.wanted() else Control.CURSOR_ARROW
		l.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and not ev.pressed and _sel >= 0 and NumPad.wanted():
				NumPad.open(l, {"value": _pts[_sel][axis] * 100.0, "low": 0.0, "high": 100.0, "step": 1.0, "unit": "%", "name": ["In", "Out"][axis], "reset": NAN}, func(v: float): _set_axis(axis, v / 100.0)))
		l.add_theme_font_size_override("font_size", 12)
		l.custom_minimum_size.x = 62
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_row.add_child(l)
		var minus := _step(axis, -1)
		var plus := _step(axis, 1)
		_vals.append([l, minus, plus])
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row.add_child(gap)
	_corner = _icon(_row, "corner_point", "Straight Corner", func(): _turn_corner(_sel))
	_vals.append([gap, _icon(_row, "trash", "Remove Point", _remove_selected), _corner])
	_hold = Timer.new()
	_hold.one_shot = true
	_hold.wait_time = 0.42
	_hold.timeout.connect(func():
		if _held >= 0:
			_turn_corner(_held)
			if OS.has_feature("mobile"):
				Input.vibrate_handheld(12))
	add_child(_hold)
	_tiles = HFlowContainer.new()
	_tiles.add_theme_constant_override("h_separation", 5)
	_tiles.add_theme_constant_override("v_separation", 5)
	add_child(_tiles)
	_fill_tiles()
	refresh()
	set_process(live.is_valid() and is_visible_in_tree())


func _ready() -> void:
	set_process(live.is_valid() and is_visible_in_tree())


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		set_process(live.is_valid() and is_visible_in_tree())


## Switched off: only the curve itself fades.
func dim(on: bool) -> void:
	for c: Control in [_pad, _row]:
		c.modulate.a = 0.5 if on else 1.0


func _step(axis: int, dir: int) -> Button:
	var b := Button.new()
	b.text = "+" if dir > 0 else "-"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(34, 34) if UiIcons.touch_ui() else Vector2(28, 30)
	UiIcons.repeat_while_held(b, func(): _nudge(axis, dir))
	_row.add_child(b)
	return b


func _icon(box: Control, icon: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	UiIcons.apply_button_icon(b, icon, 15.0)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(40, 34)
	b.tooltip_text = tip
	b.pressed.connect(cb)
	box.add_child(b)
	return b


## The curve gets as tall as there is room.
func fill_height() -> void:
	_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL


# The line goes straight to such a point and on from it, or bends through it again.
func _turn_corner(i: int) -> void:
	if i < 0 or i >= _pts.size():
		return
	var p: Array = _pts[i]
	_pts[i] = [p[0], p[1]] if Curves.is_corner(p) else [p[0], p[1], 1]
	_give()


## Shows the curve as it is now.
func refresh() -> void:
	if _held < 0 and now.is_valid():
		var cur: Variant = now.call()
		var p := Curves.points(cur) if Curves.is_curve(cur) else Curves.points([])
		if p != _pts:
			_pts = p
			if _sel >= _pts.size():
				_sel = -1
	_show_row()
	_btn_paste.disabled = Curves.clip.is_empty()
	_pad.queue_redraw()
	for b in _tiles.get_children():
		if b.has_meta("curve"):
			b.queue_redraw()


func _show_row() -> void:
	var on := _sel >= 0 and _sel < _pts.size()
	_tip.visible = not on
	for i in 2:
		for c: Control in _vals[i]:
			c.visible = on
		if on:
			(_vals[i][0] as Label).text = "%s %s%%" % [["In", "Out"][i], NumPad.trim(_pts[_sel][i] * 100.0, 1)]
	for c: Control in _vals[2]:
		c.visible = on
	if on:
		(_vals[2][1] as Button).disabled = _pts.size() <= 2
		var bent := not Curves.is_corner(_pts[_sel])
		if bool(_corner.get_meta("bent", not bent)) != bent:
			_corner.set_meta("bent", bent)
			UiIcons.apply_button_icon(_corner, "corner_point" if bent else "smooth_point", 16.0)
			_corner.tooltip_text = "Make This Point Straight" if bent else "Make This Point Round"


func _give() -> void:
	put.call(_pts.duplicate(true))
	_show_row()
	_pad.queue_redraw()


func _use(c: Array) -> void:
	_pts = Curves.points(c)
	_sel = -1
	_give()
	refresh()


func _box() -> Rect2:
	return Rect2(20, 14, maxf(10.0, _pad.size.x - 40.0), maxf(10.0, _pad.size.y - 28.0))


func _to_pad(p: Array) -> Vector2:
	var b := _box()
	return Vector2(b.position.x + b.size.x * p[0], b.end.y - b.size.y * p[1])


func _process(_d: float) -> void:
	if not live.is_valid() or not is_visible_in_tree():
		set_process(false)
		return
	var x: float = live.call()
	if x != _seen:
		_seen = x
		_pad.queue_redraw()


func _draw_pad() -> void:
	var b := _box()
	var txt: Color = pal.get("text", Color.WHITE)
	var acc := Color(pal.get("accent", Color.SKY_BLUE), 1.0)
	var bg := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	bg.bg_color = Color(txt, 0.05)
	# Outlined like everything else in themes with outlines.
	var bw := int(pal.get("border_w", 1))
	bg.border_color = pal["border"] if bw > 1 and pal.has("border") else Color(txt, 0.16)
	bg.set_border_width_all(maxi(1, bw))
	bg.set_corner_radius_all(int(pal.get("btn_radius", 6)))
	_pad.draw_style_box(bg, Rect2(Vector2.ZERO, _pad.size))
	for i in 5:
		var k := i / 4.0
		var c := Color(txt, 0.16 if i % 2 == 0 else 0.08)
		_pad.draw_line(b.position + Vector2(b.size.x * k, 0), b.position + Vector2(b.size.x * k, b.size.y), c, 1.0)
		_pad.draw_line(b.position + Vector2(0, b.size.y * k), b.position + Vector2(b.size.x, b.size.y * k), c, 1.0)
	_pad.draw_line(Vector2(b.position.x, b.end.y), Vector2(b.end.x, b.position.y), Color(txt, 0.14), 1.0, true)
	var f := _pad.get_theme_font("font", "Label")
	_pad.draw_string(f, Vector2(b.position.x + 4, b.position.y + 13), str(names[1]), HORIZONTAL_ALIGNMENT_LEFT, b.size.x * 0.5, UiIcons.whole_text(11), Color(txt, 0.55))
	_pad.draw_string(f, Vector2(b.position.x + b.size.x * 0.5, b.end.y - 5), str(names[0]), HORIZONTAL_ALIGNMENT_RIGHT, b.size.x * 0.5 - 4, UiIcons.whole_text(11), Color(txt, 0.55))
	var tab := Curves.table(_pts)
	var line := PackedVector2Array()
	for i in tab.size():
		line.append(b.position + Vector2(b.size.x * i / (tab.size() - 1.0), b.size.y * (1.0 - tab[i])))
	var area := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in line.size():
		area.append(line[i])
		area.append(Vector2(line[i].x, b.end.y))
		if i > 0:
			idx.append_array(PackedInt32Array([i * 2 - 2, i * 2 - 1, i * 2, i * 2, i * 2 - 1, i * 2 + 1]))
	RenderingServer.canvas_item_add_triangle_array(_pad.get_canvas_item(), idx, area, PackedColorArray([Color(acc, 0.12)]))
	_pad.draw_polyline(line, acc, 2.5, true)
	if _seen >= 0.0:
		var y := Curves.at(tab, clampf(_seen, 0.0, 1.0))
		var at := b.position + Vector2(b.size.x * _seen, b.size.y * (1.0 - y))
		_pad.draw_line(Vector2(at.x, b.end.y), at, Color(txt, 0.5), 1.5)
		_pad.draw_line(Vector2(b.position.x, at.y), at, Color(txt, 0.25), 1.0)
		_pad.draw_circle(at, 5.0, txt, true, -1.0, true)
	var hole := Color(pal.get("hud_bg", Color.BLACK), 1.0)
	for i in _pts.size():
		var p := _to_pad(_pts[i])
		var gone := i == _held and _out
		var big := 10.0 if i == _held else (8.0 if i == _sel else 6.5)
		if i == _held or i == _sel:
			_pad.draw_circle(p, big + 5.0, Color(acc, 0.25), true, -1.0, true)
		elif i == _hover:
			_pad.draw_circle(p, big + 4.0, Color(acc, 0.16), true, -1.0, true)
		var ring := Color(0.94, 0.33, 0.33) if gone else acc
		if Curves.is_corner(_pts[i]):
			# Corners are square, as in splines.
			for e: Array in [[big, ring], [big - 3.0, hole]]:
				_pad.draw_rect(Rect2(p - Vector2.ONE * e[0] * 0.92, Vector2.ONE * e[0] * 1.84), e[1], true, -1.0, true)
		else:
			_pad.draw_circle(p, big, ring, true, -1.0, true)
			_pad.draw_circle(p, big - 3.0, hole, true, -1.0, true)
	if _held >= 0:
		# The value stands beside the point, where no finger covers it.
		var t := "Remove" if _out else "%s → %s%%" % [NumPad.trim(_pts[_held][0] * 100.0, 1), NumPad.trim(_pts[_held][1] * 100.0, 1)]
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiIcons.whole_text(13)).x + 16.0
		var q := _to_pad(_pts[_held])
		var r := Rect2(clampf(q.x - w * 0.5, 2.0, _pad.size.x - w - 2.0), q.y - 58.0 if q.y > 66.0 else q.y + 34.0, w, 24)
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		sb.bg_color = hole
		sb.border_color = Color(acc, 0.8)
		sb.set_border_width_all(maxi(1, bw))
		sb.set_corner_radius_all(UiIcons.soft(6))
		_pad.draw_style_box(sb, r)
		_pad.draw_string(f, r.position + Vector2(8, 17), t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiIcons.whole_text(13), txt)


func _near(at: Vector2) -> int:
	var best := -1
	var far := 34.0 if UiIcons.touch_ui() else 18.0
	for i in _pts.size():
		var d := _to_pad(_pts[i]).distance_to(at)
		if d < far:
			far = d
			best = i
	return best


func _on_pad(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		_pad.accept_event()
		if ev.button_index == MOUSE_BUTTON_RIGHT:
			if ev.pressed and _near(ev.position) >= 0:
				_sel = _near(ev.position)
				_remove_selected()
			return
		if ev.pressed:
			_held = _near(ev.position)
			_out = false
			if _held < 0 and _pts.size() < Curves.MOST:
				# A new point, right where the finger is.
				var b := _box()
				var x := clampf((ev.position.x - b.position.x) / b.size.x, 0.0, 1.0)
				var y := clampf((b.end.y - ev.position.y) / b.size.y, 0.0, 1.0)
				_held = 0
				while _held < _pts.size() and _pts[_held][0] < x:
					_held += 1
				_pts.insert(_held, [_free_place(snappedf(x, 0.001)), snappedf(y, 0.001)])
				_off = Vector2.ZERO
				_sel = _held
				_give()
			elif _held >= 0:
				# It moves along with the finger and doesn't jump below it.
				_off = _to_pad(_pts[_held]) - ev.position
				_sel = _held
				_from = ev.position
				_hold.start()
			_show_row()
		elif _held >= 0:
			_hold.stop()
			var gone := _out
			_held = -1
			_out = false
			if gone:
				_remove_selected()
			else:
				_give()
		_pad.queue_redraw()
	elif ev is InputEventMouseMotion:
		if _held < 0:
			var nh := _near(ev.position)
			if nh != _hover:
				_hover = nh
				_pad.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hover >= 0 else Control.CURSOR_CROSS
				_pad.queue_redraw()
			return
		_pad.accept_event()
		if not _hold.is_stopped():
			# A finger that only rests always moves a little.
			if ev.position.distance_to(_from) < 7.0:
				return
			_hold.stop()
		var b := _box()
		var p: Vector2 = ev.position + _off
		_out = _pts.size() > 2 and not Rect2(Vector2.ZERO, _pad.size).grow(26.0).has_point(ev.position)
		var least: float = _pts[_held - 1][0] + Curves.CLOSEST if _held > 0 else 0.0
		var most: float = _pts[_held + 1][0] - Curves.CLOSEST if _held < _pts.size() - 1 else 1.0
		var x := snappedf(clampf((p.x - b.position.x) / b.size.x, minf(least, most), maxf(least, most)), 0.001)
		# The ends like to stay at the ends.
		if _held == 0 and x < 0.025:
			x = 0.0
		elif _held == _pts.size() - 1 and x > 0.975:
			x = 1.0
		_pts[_held][0] = x
		_pts[_held][1] = snappedf(clampf((b.end.y - p.y) / b.size.y, 0.0, 1.0), 0.001)
		if _out:
			_pad.queue_redraw()
		else:
			_give()


# No two points may stand on top of each other.
func _free_place(x: float) -> float:
	for p: Array in _pts:
		if absf(p[0] - x) < Curves.CLOSEST:
			x = p[0] + (Curves.CLOSEST if x >= p[0] and p[0] < 1.0 - Curves.CLOSEST else -Curves.CLOSEST)
	return clampf(x, 0.0, 1.0)


func _nudge(axis: int, dir: int) -> void:
	if _sel < 0 or _sel >= _pts.size():
		return
	_set_axis(axis, snappedf(_pts[_sel][axis] + dir * 0.01, 0.01))


func _set_axis(axis: int, to: float) -> void:
	var v := clampf(to, 0.0, 1.0)
	if axis == 0:
		v = clampf(v, _pts[_sel - 1][0] + Curves.CLOSEST if _sel > 0 else 0.0, _pts[_sel + 1][0] - Curves.CLOSEST if _sel < _pts.size() - 1 else 1.0)
	_pts[_sel][axis] = v
	_give()


func _remove_selected() -> void:
	if _sel >= 0 and _sel < _pts.size() and _pts.size() > 2:
		_pts.remove_at(_sel)
		_sel = -1
		_give()


# ---------------------------------------------------------------- Ready-made ones and one's own

func _fill_tiles() -> void:
	for ch in _tiles.get_children():
		_tiles.remove_child(ch)
		ch.queue_free()
	for e: Array in Curves.READY:
		_tile(e[1], e[0], -1)
	for i in Curves.own.size():
		_tile(Curves.own[i], "Yours. Hold to delete.", i)
	_icon(_tiles, "copy", "Copy Curve", func():
		Curves.clip = _pts.duplicate(true)
		refresh()
	)
	_btn_paste = _icon(_tiles, "paste", "Paste Curve", func(): _use(Curves.clip))
	_icon(_tiles, "flip_horizontal", "Mirror", func(): _use(Curves.mirrored(_pts)))
	_icon(_tiles, "flip_vertical", "Upside Down", func(): _use(Curves.upside_down(_pts)))
	_icon(_tiles, "rotate_ccw", "Reset to Linear", func(): _use([[0.0, 0.0], [1.0, 1.0]]))
	_icon(_tiles, "star", "Keep This Curve", func():
		if not Curves.own.has(_pts):
			Curves.own.append(_pts.duplicate(true))
			if Curves.own.size() > 24:
				Curves.own.pop_front()
			_fill_tiles()
			refresh()
			kept.emit()
	)


func _tile(c: Array, tip: String, own: int) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(48, 36)
	b.tooltip_text = tip
	b.set_meta("curve", c)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var held := [false]
	b.draw.connect(func():
		var txt: Color = pal.get("text", Color.WHITE)
		var acc := Color(pal.get("accent", Color.SKY_BLUE), 1.0)
		var on := _pts == Curves.points(c)
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		# Built like the buttons beside them.
		var ink := txt
		if on and pal.has("btn_bg"):
			UiThemes.shape_choice(sb, pal)
			var under := Color(pal.get("hud_bg", Color.BLACK), 1.0).blend(sb.bg_color)
			ink = acc if absf(under.get_luminance() - acc.get_luminance()) > 0.28 else txt
		elif pal.has("btn_bg"):
			sb.bg_color = pal["btn_hover"] if b.is_hovered() else pal["btn_bg"]
			sb.border_color = pal["border"]
			UiThemes.shape_button(sb, "hover" if b.is_hovered() else "normal", pal, int(pal.get("border_w", 1)), int(pal.get("btn_radius", 6)))
			ink = Color(acc if own >= 0 else txt, 0.85)
		b.draw_style_box(sb, Rect2(Vector2.ZERO, b.size))
		var tab := Curves.table(c)
		var pts := PackedVector2Array()
		for i in range(0, tab.size(), 16):
			pts.append(Vector2(9 + (b.size.x - 18) * i / (tab.size() - 1.0), b.size.y - 8 - (b.size.y - 16) * tab[i]))
		b.draw_polyline(pts, ink, 2.0, true)
	)
	b.pressed.connect(func():
		if held[0]:
			held[0] = false
			return
		_use(c)
	)
	if own >= 0:
		b.button_down.connect(func():
			held[0] = false
			await get_tree().create_timer(0.6).timeout
			if is_instance_valid(b) and b.button_pressed:
				held[0] = true
				Curves.own.remove_at(own)
				_fill_tiles()
				refresh()
				kept.emit()
		)
	_tiles.add_child(b)

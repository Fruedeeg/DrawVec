extends HSlider
## A slider for exact values. Moving the finger away from the line slows it down, and so does Shift.
## A small mark shows the value one started from.
##
## There are two looks. The usual one is a line with a knob. The other is a single field, as in Blender:
## dragging anywhere on it changes the value, the arrows take one step, and a tap opens it for typing.

signal fine_changed(on: bool)
signal reset_requested

const Tuning := preload("res://tuning.gd")
const NumPad := preload("res://num_pad.gd")

## The steps one can choose in the settings, by kind of slider. 0 leaves it to the slider.
const SIZES := [0.0, 0.01, 0.05, 0.1, 0.25, 0.5, 1.0, 2.0, 5.0]
const PERCENTS := [0.0, 0.001, 0.005, 0.01, 0.02, 0.05, 0.1]
const ANGLES := [0.0, 0.1, 0.5, 1.0, 5.0, 15.0, 45.0]
const ARROW := 26.0
const NO_BOX := ["slider", "grabber_area", "grabber_area_highlight"]
const NO_ICON := ["grabber", "grabber_highlight", "grabber_disabled", "tick"]

static var pal: Dictionary = {}          # the theme, for sliders that aren't given colors
static var _all: Array = []              # weak references to every slider there is
static var _nothing: ImageTexture

var coarse := 0.0                        # steps while dragging normally, 0: like step
var origin := NAN                        # where the mark is
var tint := Color.WHITE
var accent := Color(0.42, 0.68, 1.0)
var bipolar := false
var kind := ""                           # "size", "percent", "angle", "turn" (1 is once around) or "" to find out
var open_ended := false                  # no bar: the end of the range means nothing
var title: Label = null                  # what stands before and behind it. A field shows both inside.
var readout: Label = null
var text_of := Callable()                # value -> text, if there is no readout
var own_colors := false
var _held := false
var _fine := false
var _raw := 0.0
var _field := false
var _press := Vector2.INF
var _moved := false
var _arrow := 0                          # the one that is held down
var _wait: Timer
var _hover := false
var _hidden: Array = []                  # what a field makes unnecessary
var _low := 0.0
var _edit: LineEdit
var _tapped := 0


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	scrollable = false
	_all.append(weakref(self))
	add_to_group("fine_sliders")
	mouse_entered.connect(func():
		_hover = true
		if _field:
			queue_redraw())
	mouse_exited.connect(func():
		_hover = false
		if _field:
			queue_redraw())
	value_changed.connect(func(_v: float):
		if _field:
			queue_redraw())


func _ready() -> void:
	_find_labels.call_deferred()


# In a row the label before the slider is its name and the one behind it its value.
func _find_labels() -> void:
	var row := get_parent()
	if row is HBoxContainer and (title == null or readout == null):
		var before: Label = title
		var after: Label = readout
		for c in row.get_children():
			if c is Label:
				if c.get_index() < get_index():
					before = c if title == null else title
				elif after == null:
					after = c
		with(before, after)
	restyle()


## Switches every slider to the look chosen in the settings.
static func restyle_all() -> void:
	var left: Array = []
	for w: WeakRef in _all:
		var s: Object = w.get_ref()
		if s != null:
			left.append(w)
			s.restyle()
	_all = left


## Labels a field shows itself, and buttons it does without.
func with(p_title: Label, p_readout: Label, extra: Array = []) -> void:
	title = p_title
	readout = p_readout
	_hidden.append_array(extra)
	if readout != null and not readout.has_meta("types"):
		# A tap on the number behind the slider opens it for typing.
		readout.set_meta("types", true)
		readout.mouse_filter = Control.MOUSE_FILTER_STOP
		readout.mouse_default_cursor_shape = Control.CURSOR_IBEAM
		readout.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and Rect2(Vector2.ZERO, readout.size).has_point(ev.position):
				type_in(readout))
	if _field:
		_field = false
		restyle()


## A button that only makes sense beside a line with a knob.
func replaces(c: Control) -> void:
	_hidden.append(c)
	if _field:
		c.visible = false


func is_field() -> bool:
	return _field


func restyle() -> void:
	var on := Tuning.slider_field > 0.5
	if on != _field:
		_field = on
		for c: Variant in [title, readout] + _hidden:
			if is_instance_valid(c):
				(c as Control).visible = not on
		if on:
			_low = custom_minimum_size.y
			if _nothing == null:
				var img := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
				_nothing = ImageTexture.create_from_image(img)
			for k: String in NO_BOX:
				add_theme_stylebox_override(k, StyleBoxEmpty.new())
			for k: String in NO_ICON:
				add_theme_icon_override(k, _nothing)
		else:
			custom_minimum_size.y = _low
			for k: String in NO_BOX:
				remove_theme_stylebox_override(k)
			for k: String in NO_ICON:
				remove_theme_icon_override(k)
	if on:
		custom_minimum_size.y = Tuning.row_height if Tuning.row_height > 0.0 else maxf(_low, 34.0 if UiIcons.touch_ui() else 28.0)
	mouse_default_cursor_shape = Control.CURSOR_HSIZE if on else Control.CURSOR_ARROW
	queue_redraw()


func set_origin(v: float) -> void:
	if v != origin and not (is_nan(v) and is_nan(origin)):
		origin = v
		queue_redraw()


# ---------------------------------------------------------------- Steps

func _kind_now() -> String:
	if kind != "":
		return kind
	var t := shown()
	if t.ends_with("°"):
		return "turn" if max_value <= 1.0 else "angle"
	if is_instance_valid(title) and title.text == "Size" and not t.ends_with("%"):
		return "size"
	return "percent" if t.ends_with("%") and max_value - min_value <= 10.0 else ""


# The step chosen in the settings, or 0.
func _chosen_step() -> float:
	match _kind_now():
		"size": return SIZES[clampi(roundi(Tuning.step_size), 0, SIZES.size() - 1)]
		"percent": return PERCENTS[clampi(roundi(Tuning.step_percent), 0, PERCENTS.size() - 1)]
		"angle": return ANGLES[clampi(roundi(Tuning.step_angle), 0, ANGLES.size() - 1)]
		"turn": return ANGLES[clampi(roundi(Tuning.step_angle), 0, ANGLES.size() - 1)] / 360.0
	return 0.0


func drag_step() -> float:
	var own := _chosen_step()
	return own if own > 0.0 else (coarse if coarse > 0.0 else step)


## One step of an arrow or of the buttons beside the slider.
func arrow_step() -> float:
	var own := _chosen_step()
	return own if own > 0.0 else (float(get_meta("nudge")) if has_meta("nudge") else (step if step > 0.0 else 1.0))


func nudge(by: float) -> void:
	var st := arrow_step()
	var v := snappedf(value + by * st, minf(st, step) if step > 0.0 else st)
	if _chosen_step() > 0.0:
		# To the next multiple of the step: 27, 30, 35 and not 27, 32, 37.
		v = (floorf(value / st + 0.001) + 1.0 if by > 0.0 else ceilf(value / st - 0.001) - 1.0) * st
	_put(clampf(v, min_value, max_value))


# Steps finer than the slider was made for are fine if someone asks for them.
func _put(v: float) -> void:
	var own := _chosen_step()
	if own > 0.0 and step > 0.0 and own < step - 0.0000001 and fmod(step, 1.0) != 0.0:
		step = own
	value = v


# ---------------------------------------------------------------- Where values lie

# Where a value lies on the line, 0 to 1. The size runs from thin to wide in even ratios.
func _ratio_of(v: float) -> float:
	if exp_edit and min_value > 0.0:
		return log(v / min_value) / log(max_value / min_value)
	return (v - min_value) / maxf(max_value - min_value, 0.000001)


func _value_at(r: float) -> float:
	r = clampf(r, 0.0, 1.0)
	return min_value * pow(max_value / min_value, r) if exp_edit and min_value > 0.0 else lerpf(min_value, max_value, r)


func _span() -> float:
	return maxf(1.0, size.x) if _field else maxf(1.0, size.x - 16.0)


func _set_to(v: float, exact: bool) -> void:
	var st := step if exact else drag_step()
	_put(clampf(min_value + snappedf(v - min_value, st) if st > 0.0 else v, min_value, max_value))


# ---------------------------------------------------------------- Input

func _gui_input(ev: InputEvent) -> void:
	if not editable:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if _field:
			_field_button(ev)
			return
		if ev.double_click and ev.pressed:
			_held = false
			_be_fine(false)
			reset_requested.emit()
			return
		if ev.pressed:
			_held = true
			_raw = _ratio_of(value)
			var at := 8.0 + _span() * _raw
			if absf(ev.position.x - at) > 20.0:
				_raw = clampf((ev.position.x - 8.0) / _span(), 0.0, 1.0)
				_set_to(_value_at(_raw), false)
			drag_started.emit()
		elif _held:
			_held = false
			_be_fine(false)
			drag_ended.emit(true)
	elif ev is InputEventMouseMotion and _held:
		accept_event()
		if _field and not _moved:
			if _arrow != 0 or absf(ev.position.x - _press.x) < 5.0:
				return
			_moved = true
			drag_started.emit()
		var far := absf(ev.position.y - size.y * 0.5)
		var slow := 1.0 if far < 44.0 else (0.25 if far < 110.0 else 0.08)
		if ev.shift_pressed:
			slow = minf(slow, 0.12)
		_be_fine(slow < 1.0)
		_raw = clampf(_raw + ev.relative.x * slow / _span(), 0.0, 1.0)
		_set_to(_value_at(_raw), _fine)
	elif ev is InputEventMouseButton and _field and ev.pressed and ev.ctrl_pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		accept_event()
		nudge(1.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)


func _field_button(ev: InputEventMouseButton) -> void:
	if ev.pressed:
		_held = true
		_moved = false
		_press = ev.position
		_raw = _ratio_of(value)
		_arrow = _arrow_at(ev.position)
		if _arrow != 0:
			nudge(_arrow)
			if _wait == null:
				_wait = Timer.new()
				_wait.one_shot = true
				_wait.timeout.connect(func():
					if _arrow != 0:
						nudge(_arrow)
						_wait.start(0.07))
				add_child(_wait)
			_wait.start(0.42)
		queue_redraw()
	elif _held:
		_held = false
		var was_arrow := _arrow != 0
		_arrow = 0
		if _wait != null:
			_wait.stop()
		_be_fine(false)
		queue_redraw()
		if _moved or was_arrow:
			drag_ended.emit(true)
		elif Rect2(Vector2.ZERO, size).has_point(ev.position):
			var now := Time.get_ticks_msec()
			if now - _tapped < 330 and not is_nan(origin):
				_tapped = 0
				NumPad.close()
				if is_instance_valid(_edit):
					_edit.queue_free()
				reset_requested.emit()
				return
			_tapped = now
			if Tuning.slider_type > 0.5:
				type_in(self)


func _arrow_at(p: Vector2) -> int:
	if Tuning.slider_arrows < 0.5 or size.x < 110.0:
		return 0
	return -1 if p.x < ARROW else (1 if p.x > size.x - ARROW else 0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SCROLL_BEGIN and _held:
		_held = false
		_arrow = 0
		if _wait != null:
			_wait.stop()
		_be_fine(false)


func _be_fine(on: bool) -> void:
	if _fine != on:
		_fine = on
		fine_changed.emit(on)
		queue_redraw()


# ---------------------------------------------------------------- Typing

## The value as it is shown.
func shown() -> String:
	if text_of.is_valid():
		return str(text_of.call(value))
	return readout.text if is_instance_valid(readout) else NumPad.trim(value, 2)


# What one of the numbers that are shown is worth: a hundredth for percent, a part of a turn, or 1.
func unit_part() -> float:
	var parts := [1.0, 0.01, 1.0 / 360.0]
	var best := 1.0
	if text_of.is_valid():
		var probe := lerpf(min_value, max_value, 0.73)
		var num := NumPad.number_in(str(text_of.call(probe)))
		for x: float in parts:
			if absf(num * x - probe) < absf(num * best - probe):
				best = x
		return best
	return 0.01 if shown().ends_with("%") and max_value <= 10.0 else 1.0


func unit_name() -> String:
	var part := unit_part()
	if part == 0.01:
		return "%"
	var t := str(text_of.call(lerpf(min_value, max_value, 0.73))) if text_of.is_valid() else shown()
	var out := ""
	for i in range(t.length() - 1, -1, -1):
		if t[i] in "0123456789.":
			break
		out = t[i] + out
	return out.strip_edges() if out.length() < 5 and out.length() < t.length() else ""


## Opens the value for typing, beside `at`.
func type_in(at: Control) -> void:
	var part := unit_part()
	if NumPad.wanted():
		NumPad.open(at, {"value": value / part, "low": min_value / part, "high": max_value / part, "step": arrow_step() / part, "unit": unit_name(),
			"name": title.text if is_instance_valid(title) else "", "reset": origin / part if not is_nan(origin) else NAN},
			func(v: float): _put(clampf(v * part, min_value, max_value)))
		return
	if is_instance_valid(_edit):
		return
	var e := LineEdit.new()
	_edit = e
	e.text = NumPad.trim(value / part, 2)
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER if at == self else HORIZONTAL_ALIGNMENT_RIGHT
	e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	e.select_all_on_focus = true
	e.add_theme_font_size_override("font_size", 13)
	e.top_level = true
	add_child(e)
	var r := at.get_global_rect()
	e.size = Vector2(maxf(r.size.x, 58.0), maxf(r.size.y, 26.0))
	e.global_position = Vector2(r.end.x - e.size.x, r.get_center().y - e.size.y * 0.5)
	e.grab_focus()
	var done := [false]
	var end := func(take: bool):
		if done[0]:
			return
		done[0] = true
		if take and e.text.strip_edges() != "":
			var got: Variant = NumPad.worked_out(e.text)
			if got != null:
				_put(clampf(float(got) * part, min_value, max_value))
		e.queue_free()
	e.gui_input.connect(func(kev: InputEvent):
		if kev is InputEventKey and kev.pressed and kev.keycode == KEY_ESCAPE:
			e.accept_event()
			end.call(false))
	e.text_submitted.connect(func(_t: String): end.call(true))
	e.focus_exited.connect(func(): end.call(true))
	visibility_changed.connect(func(): if is_instance_valid(e) and not is_visible_in_tree(): end.call(false), CONNECT_ONE_SHOT)


# ---------------------------------------------------------------- Look

func _draw() -> void:
	if max_value <= min_value:
		return
	if _field:
		_draw_field()
		return
	var cy := size.y * 0.5
	if _fine:
		draw_line(Vector2(8.0, cy), Vector2(8.0 + _span(), cy), Color(accent, 0.35), 3.0)
	if bipolar or (min_value < 0.0 and max_value > 0.0):
		var zx := 8.0 + _span() * clampf(_ratio_of(0.0), 0.0, 1.0)
		draw_line(Vector2(zx, cy - 6.0), Vector2(zx, cy + 6.0), Color(tint, 0.30), 1.5)
	if is_nan(origin) or is_equal_approx(origin, value):
		return
	var x := 8.0 + _span() * clampf(_ratio_of(clampf(origin, min_value, max_value)), 0.0, 1.0)
	draw_line(Vector2(x, cy - 7.0), Vector2(x, cy + 7.0), Color(accent, 0.75), 2.0)
	draw_circle(Vector2(x, cy - 8.5), 2.2, Color(accent, 0.85), true, -1.0, true)


func _box(col: Color, left: int, right: int) -> StyleBoxFlat:
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.bg_color = col
	sb.corner_radius_top_left = left
	sb.corner_radius_bottom_left = left
	sb.corner_radius_top_right = right
	sb.corner_radius_bottom_right = right
	return sb


func _draw_field() -> void:
	var txt: Color = tint if own_colors else pal.get("text", Color.WHITE)
	var acc: Color = accent if own_colors else Color(pal.get("accent", accent), 1.0)
	var rad := mini(int(pal.get("btn_radius", 6)), 9)
	var h := size.y - 2.0
	var lit := _hover or _held
	var back := _box(Color(txt, 0.15 if lit else 0.09), rad, rad)
	var bw := int(pal.get("btn_border_w", pal.get("border_w", 1)))
	if bw > 1 or (bw == 1 and pal.has("btn_border_w")):
		back.border_color = pal.get("border", txt)
		back.set_border_width_all(bw)
	draw_style_box(back, Rect2(0.0, 1.0, size.x, h))
	var at := size.x * clampf(_ratio_of(value), 0.0, 1.0)
	var bar := Tuning.slider_bar > 0.5 and not open_ended
	if bar:
		var from := 0.0
		if bipolar or (min_value < 0.0 and max_value > 0.0):
			from = size.x * clampf(_ratio_of(0.0), 0.0, 1.0)
		var a := minf(from, at)
		var b := maxf(from, at)
		if b - a > 0.5:
			var fill := _box(Color(acc, 0.62 if lit else 0.5), rad if a < 1.0 else 0, rad if b > size.x - 1.0 else 0)
			draw_style_box(fill, Rect2(a, 1.0, b - a, h))
		if from > 0.0:
			draw_line(Vector2(from, 4.0), Vector2(from, h - 2.0), Color(txt, 0.35), 1.0)
	if not is_nan(origin) and not is_equal_approx(origin, value):
		var x := clampf(size.x * _ratio_of(clampf(origin, min_value, max_value)), 2.0, size.x - 2.0)
		draw_line(Vector2(x, h - 6.0), Vector2(x, h + 1.0), acc if not bar else Color(txt, 0.8), 2.0)
	if _fine:
		var ring := _box(Color(acc, 0.0), rad, rad)
		ring.draw_center = false
		ring.border_color = acc
		ring.set_border_width_all(2)
		draw_style_box(ring, Rect2(0.0, 1.0, size.x, h))
	var arrows := Tuning.slider_arrows > 0.5 and size.x >= 110.0
	var side := 10.0
	if arrows:
		side = ARROW
		if lit or UiIcons.touch_ui():
			for d in [-1, 1]:
				var c := Vector2(13.0 if d < 0 else size.x - 13.0, size.y * 0.5)
				if _arrow == d:
					draw_circle(c, 11.0, Color(txt, 0.2), true, -1.0, true)
				draw_polyline(PackedVector2Array([c + Vector2(-2.0 * d, -4.5), c + Vector2(2.5 * d, 0.0), c + Vector2(-2.0 * d, 4.5)]), Color(txt, 0.95 if _arrow == d else 0.6), 1.8, true)
	var f := get_theme_font("font", "Label")
	var fs := maxi(8, roundi(13.0 * Tuning.ui_text))
	var y := size.y * 0.5 + (f.get_ascent(fs) - f.get_descent(fs)) * 0.5
	var ink := Color(txt, 1.0 if editable else 0.45)
	var num := shown()
	var name := title.text if is_instance_valid(title) else ""
	var room := size.x - side * 2.0
	if name == "":
		draw_string(f, Vector2(side, y), num, HORIZONTAL_ALIGNMENT_CENTER, room, fs, ink)
		return
	var nw := f.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2(size.x - side - nw, y), num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	var changed := title.has_theme_color_override("font_color")
	var left := room - nw - 8.0
	if left > 14.0:
		var line := TextLine.new()
		line.add_string(name, f, fs)
		line.width = left
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.draw(get_canvas_item(), Vector2(side, size.y * 0.5 - line.get_size().y * 0.5), title.get_theme_color("font_color") if changed and not bar else Color(ink, ink.a * 0.92))
		if changed and bar:
			# On the bar its own color would be hard to read.
			draw_circle(Vector2(side + minf(left, line.get_line_width()) + 6.0, size.y * 0.5), 2.2, txt, true, -1.0, true)

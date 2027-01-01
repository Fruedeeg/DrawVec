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
const UiThemes := preload("res://ui_themes.gd")
const Skins := preload("res://control_skins.gd")

## The steps one can choose in the settings, by kind of slider. 0 leaves it to the slider.
const SIZES := [0.0, 0.01, 0.05, 0.1, 0.25, 0.5, 1.0, 2.0, 5.0]
const PERCENTS := [0.0, 0.001, 0.005, 0.01, 0.02, 0.05, 0.1]
const ANGLES := [0.0, 0.1, 0.5, 1.0, 5.0, 15.0, 45.0]
const ARROW := 26.0
const NO_BOX := ["slider", "grabber_area", "grabber_area_highlight"]
const NO_ICON := ["grabber", "grabber_highlight", "grabber_disabled", "tick"]

static var pal: Dictionary = {}          # the theme, for sliders that aren't given colors
static var _all: Array = []              # weak references to every slider there is
static var _tidy_at := 200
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
var _skin := ""                          # the look of the theme, for sliders with a knob
var _press := Vector2.INF
var _moved := false
var _arrow := 0                          # the one that is held down
var _wait: Timer
var _hover := false
var _hidden: Array = []                  # what a field makes unnecessary
var _low := -1.0                         # the height it was made with
var _edit: LineEdit
var _tapped := 0
var _num_at := Rect2()                   # where a field shows its number
var _back_at := Rect2()                  # and the arrow back to the usual value
var _on_back := false
var _pointer_was := -1                   # how the mouse pointer was before it got hidden
var _by_pen := false
var _bare := false                       # drawn here, not by the engine
var is_usual := Callable()               # with these two a field has such an arrow
var to_usual := Callable()
var in_settings := false                 # always has its arrow
var _back_btn: Button                    # the arrow behind a line with a knob


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	scrollable = false
	if _all.size() >= _tidy_at:           # windows are built anew all the time
		_all = _all.filter(func(w: WeakRef) -> bool: return w.get_ref() != null)
		_tidy_at = maxi(200, _all.size() * 2)
	_all.append(weakref(self))
	add_to_group("fine_sliders")
	mouse_entered.connect(func():
		_hover = true
		if _bare:
			queue_redraw())
	mouse_exited.connect(func():
		_hover = false
		if _bare:
			queue_redraw())
	value_changed.connect(func(_v: float):
		if _bare:
			queue_redraw())


func _ready() -> void:
	# Its height has to be right before the window around it gets measured.
	restyle()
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


func _has_arrow() -> bool:
	return to_usual.is_valid() and is_usual.is_valid() and (in_settings or Tuning.slider_reset > 0.5)


## Gives the slider an arrow back to a value: a number, or something that returns one (NAN for none).
func home(to: Variant, back := Callable()) -> void:
	var where := func() -> float: return float(to.call()) if to is Callable else float(to)
	is_usual = func() -> bool:
		var v: float = where.call()
		return is_nan(v) or absf(clampf(v, min_value, max_value) - value) <= maxf((max_value - min_value) * 0.0005, step * 0.51 if step < 1.0 else 0.0)
	to_usual = back if back.is_valid() else func():
		var v: float = where.call()
		if not is_nan(v):
			drag_started.emit()
			value = v
			drag_ended.emit(true)
	queue_redraw()


## The arrow as a button to put behind the number, for a line with a knob. A field draws its own.
func back_button() -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "Reset"
	b.custom_minimum_size.x = 26
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiIcons.apply_button_icon(b, "rotate_ccw", 13.0)
	b.pressed.connect(func():
		to_usual.call()
		queue_redraw())
	_back_btn = b
	b.visible = not _field and _has_arrow()
	return b


func is_field() -> bool:
	return _field


func restyle() -> void:
	var on := Tuning.slider_field > 0.5
	var skin := "" if on or Tuning.sl_knob_look > 0.5 or Tuning.sl_thick != Tuning.usual("sl_thick") else str(pal.get("knob", ""))
	var bare := on or skin != ""
	if on != _field or bare != _bare:
		_field = on
		_bare = bare
		for c: Variant in [title, readout] + _hidden:
			if is_instance_valid(c):
				(c as Control).visible = not on
		if on and _low < 0.0:
			_low = custom_minimum_size.y
		if not on:
			custom_minimum_size.y = _low if _low >= 0.0 else custom_minimum_size.y
		if bare:
			if _nothing == null:
				var img := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
				_nothing = ImageTexture.create_from_image(img)
			for k: String in NO_BOX:
				add_theme_stylebox_override(k, StyleBoxEmpty.new())
			for k: String in NO_ICON:
				add_theme_icon_override(k, _nothing)
		else:
			for k: String in NO_BOX:
				remove_theme_stylebox_override(k)
			for k: String in NO_ICON:
				remove_theme_icon_override(k)
	_skin = skin
	if on:
		custom_minimum_size.y = field_height(_low)
	if _back_btn != null:
		_back_btn.visible = not on and _has_arrow()
	mouse_default_cursor_shape = Control.CURSOR_HSIZE if on else Control.CURSOR_ARROW
	queue_redraw()


static func field_height(low := 0.0) -> float:
	var h := Tuning.height(Tuning.field_h)
	if h == 0.0:
		h = Tuning.height(Tuning.row_height)
	return h if h > 0.0 else maxf(low, 34.0 if UiIcons.touch_ui() else 28.0)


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
	return maxf(1.0, _wide()) if _field else maxf(1.0, size.x - 16.0)


func _set_to(v: float, exact: bool) -> void:
	var st := step if exact else drag_step()
	_put(clampf(min_value + snappedf(v - min_value, st) if st > 0.0 else v, min_value, max_value))


# ---------------------------------------------------------------- Input

func _gui_input(ev: InputEvent) -> void:
	if not editable:
		return
	if _field and _pad_left() > 0.0 and ev is InputEventMouse:
		# Inside, everything counts from the left edge of the field itself.
		ev = ev.duplicate()
		ev.position.x -= _pad_left()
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
			if _arrow != 0 or _on_back or absf(ev.position.x - _press.x) < 5.0:
				return
			_moved = true
			drag_started.emit()
		if _field:
			_hide_pointer(ev)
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
		_on_back = _arrow == 0 and _back_at.has_point(ev.position)
		if _arrow == 0 and not _on_back and _jumps(ev.position):
			# The value goes to the finger at once and follows it from there.
			_moved = true
			drag_started.emit()
			_raw = clampf(ev.position.x / _span(), 0.0, 1.0)
			_set_to(_value_at(_raw), false)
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
		_show_pointer()
		var was_arrow := _arrow != 0
		_arrow = 0
		if _wait != null:
			_wait.stop()
		_be_fine(false)
		queue_redraw()
		if _on_back:
			_on_back = false
			if _back_at.has_point(ev.position) and to_usual.is_valid():
				to_usual.call()
				queue_redraw()
		elif _moved or was_arrow:
			drag_ended.emit(true)
			if not was_arrow and Tuning.slider_jump > 0.5 and ev.position.distance_to(_press) < 5.0:
				_second_tap()
		elif Rect2(0.0, 0.0, _wide(), size.y).has_point(ev.position):
			if not _second_tap() and Tuning.slider_type > 0.5:
				type_in(self)


# Two quick taps bring back the value one started from.
func _second_tap() -> bool:
	var now := Time.get_ticks_msec()
	if now - _tapped < 330 and not is_nan(origin):
		_tapped = 0
		NumPad.close()
		if is_instance_valid(_edit):
			_edit.queue_free()
		reset_requested.emit()
		return true
	_tapped = now
	return false


# Whether a press here sets the value. The number stays free for typing.
func _jumps(p: Vector2) -> bool:
	return Tuning.slider_jump > 0.5 and not open_ended and not (Tuning.slider_type > 0.5 and _num_at.has_point(p))


func _arrow_at(p: Vector2) -> int:
	if Tuning.slider_arrows < 0.5 or size.x < 110.0:
		return 0
	if _beside():
		var x := p.x + _pad_left()
		for d in [-1, 1]:
			if _arrow_box(d).grow_individual(GAP * 0.5, 0, GAP * 0.5, 0).has_point(Vector2(x, size.y * 0.5)):
				return d
		return 0
	return -1 if p.x < ARROW else (1 if p.x > size.x - ARROW else 0)


# ---- Arrows as buttons of their own beside the field

const GAP := 3.0


func _beside() -> bool:
	return _field and Tuning.slider_arrows > 1.5 and size.x >= 110.0


func _arrow_wide() -> float:
	return clampf(size.y, 24.0, 36.0)


func _pad_left() -> float:
	return _arrow_wide() + GAP if _beside() and Tuning.slider_arrows < 2.5 else 0.0


## How wide the field itself is.
func _wide() -> float:
	return size.x - (2.0 * (_arrow_wide() + GAP) if _beside() else 0.0)


func _arrow_box(d: int) -> Rect2:
	var w := _arrow_wide()
	var x := size.x - w
	if d < 0:
		x = 0.0 if Tuning.slider_arrows < 2.5 else size.x - 2.0 * w - GAP
	return Rect2(x, 0.0, w, size.y)


func _draw_sign(c: Vector2, d: int, col: Color) -> void:
	if Tuning.slider_signs > 0.5:
		draw_line(c - Vector2(4.5, 0), c + Vector2(4.5, 0), col, 1.8, true)
		if d > 0:
			draw_line(c - Vector2(0, 4.5), c + Vector2(0, 4.5), col, 1.8, true)
	else:
		draw_polyline(PackedVector2Array([c + Vector2(-2.0 * d, -4.5), c + Vector2(2.5 * d, 0.0), c + Vector2(-2.0 * d, 4.5)]), col, 1.8, true)


# With a mouse the pointer is only in the way while the value changes.
func _hide_pointer(ev: InputEventMouseMotion) -> void:
	if _pointer_was >= 0 or Tuning.slider_hide < 0.5 or OS.has_feature("mobile") or ev.device == InputEvent.DEVICE_ID_EMULATION or ev.position.distance_to(_press) < 3.0:
		return
	_by_pen = ev.pressure > 0.0
	_pointer_was = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


# It comes back on the field, wherever it went in the meantime.
func _show_pointer() -> void:
	if _pointer_was < 0:
		return
	Input.mouse_mode = _pointer_was as Input.MouseMode
	_pointer_was = -1
	if not _by_pen and is_visible_in_tree():
		warp_mouse(Vector2(_pad_left() + clampf(_wide() * _ratio_of(value) if Tuning.slider_jump > 0.5 else _press.x, 4.0, maxf(4.0, _wide() - 4.0)), clampf(_press.y, 2.0, size.y - 2.0)))


func _notification(what: int) -> void:
	if what in [NOTIFICATION_EXIT_TREE, NOTIFICATION_VISIBILITY_CHANGED, NOTIFICATION_WM_WINDOW_FOCUS_OUT] and _pointer_was >= 0 and not (what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree()):
		Input.mouse_mode = _pointer_was as Input.MouseMode
		_pointer_was = -1
	if what == NOTIFICATION_SCROLL_BEGIN and _held:
		_held = false
		_on_back = false
		_show_pointer()
		if _moved or not _field:
			# The list puts the old value back right after this.
			drag_ended.emit.call_deferred(true)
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
	e.add_theme_font_size_override("font_size", UiIcons.body_text())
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
	if _back_btn != null and _has_arrow():
		# Keeps its place while there is nothing to reset, so that nothing jumps.
		var same: bool = is_usual.call()
		_back_btn.modulate.a = 0.0 if same else 0.8
		_back_btn.disabled = same
	var cy := size.y * 0.5
	if _skin != "":
		var look := pal
		if own_colors:
			look = pal.duplicate()
			look["accent"] = accent
		var from := clampf(_ratio_of(0.0), 0.0, 1.0) if bipolar or (min_value < 0.0 and max_value > 0.0) else 0.0
		Skins.slider(self, _skin, 8.0, _span(), roundf(cy), clampf(_ratio_of(value), 0.0, 1.0), from, look, _hover or _held, 1.0 if editable else 0.4)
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
	var wide_all := _wide()
	var beside := _beside()
	var txt: Color = tint if own_colors else pal.get("text", Color.WHITE)
	var acc: Color = accent if own_colors else Color(pal.get("accent", accent), 1.0)
	var rad := mini(int(pal.get("btn_radius", 6)), 9)
	var h := size.y - 2.0
	var lit := _hover or _held
	var back := _box(UiThemes.shade(pal, 1.3 * Tuning.field_back, lit, Tuning.field_sat) if not pal.is_empty() else Color(txt, 0.15 if lit else 0.09), rad, rad)
	var bw := int(pal.get("btn_border_w", pal.get("border_w", 1)))
	if bw > 1 or (bw == 1 and pal.has("btn_border_w")):
		back.border_color = pal.get("border", txt)
		back.set_border_width_all(bw)
	if beside:
		for d in [-1, 1]:
			var ab := _arrow_box(d)
			draw_style_box(back, Rect2(ab.position.x, 1.0, ab.size.x, h))
			if _arrow == d:
				draw_style_box(_box(Color(acc, 0.4), rad, rad), Rect2(ab.position.x, 1.0, ab.size.x, h))
			_draw_sign(ab.get_center(), d, Color(txt, 0.95 if _arrow == d else 0.75))
	draw_set_transform(Vector2(_pad_left(), 0.0))
	draw_style_box(back, Rect2(0.0, 1.0, wide_all, h))
	var at := wide_all * clampf(_ratio_of(value), 0.0, 1.0)
	var bar := Tuning.slider_bar > 0.5 and not open_ended
	if bar:
		var from := 0.0
		if bipolar or (min_value < 0.0 and max_value > 0.0):
			from = wide_all * clampf(_ratio_of(0.0), 0.0, 1.0)
		var a := minf(from, at)
		var b := maxf(from, at)
		if b - a > 0.5:
			if not Skins.field(self, str(pal.get("knob", "")), Rect2(a + bw, 1.0 + bw, maxf(0.0, b - a - bw * (2 if b > wide_all - 1.0 else 1)), h - bw * 2), pal if not own_colors else pal.merged({"accent": accent}, true), lit, Rect2(bw, 1.0, wide_all, h)):
				var fill := _box(Color(acc, 0.62 if lit else 0.5), rad if a < 1.0 else 0, rad if b > wide_all - 1.0 else 0)
				draw_style_box(fill, Rect2(a, 1.0, b - a, h))
		if from > 0.0:
			draw_line(Vector2(from, 4.0), Vector2(from, h - 2.0), Color(txt, 0.35), 1.0)
	if not is_nan(origin) and not is_equal_approx(origin, value):
		var x := clampf(wide_all * _ratio_of(clampf(origin, min_value, max_value)), 2.0, wide_all - 2.0)
		draw_line(Vector2(x, h - 6.0), Vector2(x, h + 1.0), acc if not bar else Color(txt, 0.8), 2.0)
	if _fine:
		var ring := _box(Color(acc, 0.0), rad, rad)
		ring.draw_center = false
		ring.border_color = acc
		ring.set_border_width_all(2)
		draw_style_box(ring, Rect2(0.0, 1.0, wide_all, h))
	var arrows := Tuning.slider_arrows > 0.5 and wide_all >= 110.0 and not beside
	var side := 10.0
	if arrows:
		side = ARROW
		if lit or UiIcons.touch_ui():
			for d in [-1, 1]:
				var c := Vector2(13.0 if d < 0 else wide_all - 13.0, size.y * 0.5)
				if _arrow == d:
					draw_circle(c, 11.0, Color(txt, 0.2), true, -1.0, true)
				_draw_sign(c, d, Color(txt, 0.95 if _arrow == d else 0.6))
	var f := get_theme_font("font", "Label")
	# Smaller in low fields, so that it stays inside the outline.
	var fs := clampi(roundi(UiIcons.body_text() * Tuning.ui_text * Tuning.field_text), 8, maxi(8, floori((h - 2.0 * (bw if back.border_width_top > 0 else 0)) / f.get_height(100) * 100.0)))
	fs = UiIcons.whole_text(fs)
	var y := size.y * 0.5 + (f.get_ascent(fs) - f.get_descent(fs)) * 0.5
	var ink := Color(txt, 1.0 if editable else 0.45)
	var num := shown()
	var name := title.text if is_instance_valid(title) else ""
	var room := wide_all - side * 2.0
	var wide := f.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	# At least as wide as a finger, up to the arrow.
	var zone := maxf(wide + 14.0, 46.0)
	_num_at = Rect2((wide_all - zone) * 0.5 if name == "" else wide_all - (side if arrows else 0.0) - zone, 0.0, zone, size.y)
	var apart := roundi(Tuning.field_num)
	if apart > 0:
		var plate := Rect2((wide_all - wide) * 0.5 - 6.0 if name == "" else wide_all - side - wide - 6.0, minf(4.0, h * 0.12), wide + 12.0, h + 2.0 - 2.0 * minf(4.0, h * 0.12))
		var pb := _box(Color(txt, (0.16 if lit else 0.11) if apart != 2 else 0.0), mini(rad, 6), mini(rad, 6))
		if apart > 1:
			pb.border_color = Color(txt, 0.6 if lit else 0.4)
			pb.set_border_width_all(1)
		draw_style_box(pb, plate)
	_back_at = Rect2()
	if _has_arrow() and not is_usual.call():
		var bx := (_num_at.position.x if Tuning.slider_jump > 0.5 else wide_all - side - wide - 6.0) - 24.0
		if bx > side + 30.0:
			_back_at = Rect2(bx - 4.0, 0.0, 28.0, size.y)
			var ic := UiIcons.get_icon("rotate_ccw", 13.0)
			draw_texture_rect(ic, Rect2(bx + 3.0, size.y * 0.5 - 6.5, 13.0, 13.0), false, Color(1, 1, 1, 0.8) if not UiIcons.light_ui_mode else Color(txt, 0.8))
	if name == "":
		draw_string(f, Vector2(side, y), num, HORIZONTAL_ALIGNMENT_CENTER, room, fs, ink)
		return
	var nw := f.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2(wide_all - side - nw, y), num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	var changed := title.has_theme_color_override("font_color")
	var left := room - nw - 8.0 if _back_at.size.x == 0.0 else _back_at.position.x - side - 4.0
	if left > 14.0:
		var line := TextLine.new()
		line.add_string(name, f, fs)
		line.width = left
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.draw(get_canvas_item(), Vector2(side, size.y * 0.5 - line.get_size().y * 0.5), title.get_theme_color("font_color") if changed and not bar else Color(ink, ink.a * 0.92))
		if changed and bar:
			# On the bar its own color would be hard to read.
			draw_circle(Vector2(side + minf(left, line.get_line_width()) + 6.0, size.y * 0.5), 2.2, txt, true, -1.0, true)

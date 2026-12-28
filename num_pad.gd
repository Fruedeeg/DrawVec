extends PanelContainer
## A number pad of the app's own, for screens without a keyboard. It opens beside the value that was
## tapped, takes the first digit in place of the old value, and closes with a tap anywhere else. Keys
## work the moment they are touched. A real keyboard works too, also with + - * and /.

const Tuning := preload("res://tuning.gd")

static var _pad: PanelContainer
static var host: Control                 # what covers the whole window
static var pal: Dictionary = {}
static var closed_at := 0

var _at: Control                         # the value it belongs to
var _over := Rect2()
var _o: Dictionary = {}
var _put := Callable()
var _live := Callable()
var _done := Callable()
var _text := ""
var _fresh := true                       # the next digit starts over
var _eating := false
var _name: Label
var _num: Control
var _range: Label
var _keys: Array = []
var _steps: Array = []
var _sign: Button
var _back_to: Button


## Whether numbers are typed with it on this device.
static func wanted() -> bool:
	return host != null and is_instance_valid(host) and (Tuning.num_pad > 1.5 or (Tuning.num_pad > 0.5 and UiIcons.touch_ui()))


static func is_open() -> bool:
	return _pad != null and is_instance_valid(_pad) and _pad.visible


## o: value, low, high, step, unit, name, reset (or NAN). put(value) takes over a finished number,
## live(text) every key, done() is called at the end.
static func open(at: Control, o: Dictionary, put: Callable, live := Callable(), done := Callable()) -> void:
	if _pad == null or not is_instance_valid(_pad):
		_pad = (load("res://num_pad.gd") as GDScript).new()
		host.add_child(_pad)
	elif _pad.visible:
		_pad.finish(true)
	_pad._show(at, o, put, live, done)


static func close(take := false) -> void:
	if is_open():
		_pad.finish(take)


## A text field for numbers that uses the pad instead of the system's keyboard.
static func hook(e: LineEdit, low := -1e9, high := 1e9, step := 1.0, unit := "") -> void:
	e.focus_entered.connect(func():
		var on := wanted()
		e.virtual_keyboard_enabled = not on
		if on:
			open(e, {"value": number_in(e.text), "low": low, "high": high, "step": step, "unit": unit, "name": "", "reset": NAN}, func(v: float):
				e.text = trim(v, 4)
				e.text_changed.emit(e.text)
				e.text_submitted.emit(e.text)
			, Callable(), func(): if is_instance_valid(e): e.release_focus())
	)


static func number_in(t: String) -> float:
	var out := ""
	for ch in t.replace(",", ".").replace("−", "-"):
		if ch in "0123456789." or (ch == "-" and out == ""):
			out += ch
	return out.to_float()


# A number without zeros at its end.
static func trim(v: float, most: int) -> String:
	var t := ("%." + str(most) + "f") % v
	t = t.rstrip("0").rstrip(".") if "." in t else t
	return "0" if t == "-0" else t


## A number or a small calculation, or null if it is neither.
static func worked_out(t: String) -> Variant:
	var clean := ""
	for ch in t.replace(",", ".").replace("−", "-").replace("×", "*").replace("÷", "/"):
		if ch in "0123456789.+-*/()":
			clean += ch
	if clean == "" or not RegEx.create_from_string("[0-9]").search(clean):
		return null
	if clean.is_valid_float():
		return clean.to_float()
	# Whole numbers would be divided without a rest.
	clean = RegEx.create_from_string("(?<![0-9.])([0-9]+)(?![0-9.])").sub(clean, "$1.0", true)
	var ex := Expression.new()
	if ex.parse(clean) != OK:
		return null
	var got: Variant = ex.execute([], null, false)
	return float(got) if not ex.has_execute_failed() and (got is float or got is int) and is_finite(float(got)) else null


func _init() -> void:
	visible = false
	top_level = true
	z_index = 4000
	z_as_relative = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 12)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(_name)
	_range = Label.new()
	_range.add_theme_font_size_override("font_size", 11)
	head.add_child(_range)
	_num = Control.new()
	_num.custom_minimum_size.y = 40
	_num.mouse_filter = Control.MOUSE_FILTER_STOP
	_num.draw.connect(_draw_num)
	_num.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			_fresh = not _fresh
			_num.queue_redraw())
	v.add_child(_num)
	var steps := HBoxContainer.new()
	steps.add_theme_constant_override("separation", 6)
	v.add_child(steps)
	for by in [-10, -1, 1, 10]:
		var b := _key("", func(): pass, "step")
		b.custom_minimum_size.y = 34
		b.add_theme_font_size_override("font_size", 13)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiIcons.repeat_while_held(b, func(): _step(by))
		steps.add_child(b)
		_steps.append([b, by])
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	v.add_child(g)
	for k: String in ["7", "8", "9", "back", "4", "5", "6", "sign", "1", "2", "3", "reset", ".", "0", "cancel", "ok"]:
		var b: Button
		match k:
			"back":
				b = _key("", func(): pass, "side")
				UiIcons.apply_button_icon(b, "backspace", 19.0)
				UiIcons.repeat_while_held(b, _erase)
			"sign":
				b = _key("±", _flip, "side")
				_sign = b
			"reset":
				b = _key("", func(): _type_all(_o["reset"]), "side")
				UiIcons.apply_button_icon(b, "rotate_ccw", 17.0)
				b.tooltip_text = "Back to where it was"
				_back_to = b
			"cancel":
				b = _key("", func(): finish(false), "side")
				UiIcons.apply_button_icon(b, "close", 17.0)
				b.tooltip_text = "Keep the old value"
			"ok":
				b = _key("", func(): finish(true), "ok")
				UiIcons.apply_button_icon(b, "check", 20.0)
			_:
				b = _key(k, _add.bind(k), "digit")
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(56, 48)
		g.add_child(b)


func _key(text: String, what: Callable, look: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	if look in ["digit", "ok"] or text == "±":
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	var last := [0]
	b.pressed.connect(func():
		# On tablets a touch also arrives as a mouse press, and both count here.
		var now := Time.get_ticks_msec()
		if now - int(last[0]) >= 35:
			last[0] = now
			what.call())
	_keys.append([b, look])
	return b


func _style() -> void:
	var txt: Color = pal.get("text", Color.WHITE)
	var acc := Color(pal.get("accent", Color.SKY_BLUE), 1.0)
	var bw := int(pal.get("border_w", 1))
	var box := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	box.bg_color = pal.get("menu_bg", pal.get("hud_bg", Color(0.12, 0.14, 0.18)))
	box.border_color = pal.get("border", Color(txt, 0.2))
	box.set_border_width_all(maxi(1, bw))
	box.set_corner_radius_all(int(pal.get("hud_radius", 10)))
	box.set_content_margin_all(10)
	box.shadow_color = Color(0, 0, 0, 0.32)
	box.shadow_size = 12
	add_theme_stylebox_override("panel", box)
	_name.add_theme_color_override("font_color", Color(txt, 0.8))
	_range.add_theme_color_override("font_color", Color(txt, 0.5))
	var rad := int(pal.get("btn_radius", 6))
	for e: Array in _keys:
		var b: Button = e[0]
		for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			var down := st in ["pressed", "hover_pressed"]
			var base: Color = {"digit": Color(txt, 0.13), "side": Color(txt, 0.06), "step": Color(txt, 0.06), "ok": acc}[e[1]]
			sb.bg_color = base.lerp(Color(txt, 1.0), 0.18) if down and e[1] == "ok" else (Color(acc, 0.55) if down else (Color(base, base.a * 1.5) if st == "hover" and e[1] != "ok" else base))
			sb.set_corner_radius_all(rad)
			if bw > 1:
				sb.border_color = pal.get("border", txt)
				sb.set_border_width_all(bw)
			b.add_theme_stylebox_override(st, sb)
		var on := txt if e[1] != "ok" else (Color.BLACK if acc.get_luminance() > 0.45 else Color.WHITE)
		for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(c, on)
		for c: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
			if e[1] == "ok":
				b.add_theme_color_override(c, on)


func _show(at: Control, o: Dictionary, put: Callable, live: Callable, done: Callable) -> void:
	_at = at
	_over = at.get_global_rect()
	_o = o
	_put = put
	_live = live
	_done = done
	_style()
	_text = trim(float(o["value"]), 2)
	_fresh = true
	_eating = false
	_name.text = str(o.get("name", ""))
	var low := float(o["low"])
	var high := float(o["high"])
	_range.text = "%s – %s" % [trim(low, 2), trim(high, 1)] if high < 1e6 else ""
	_sign.disabled = low >= 0.0
	_sign.modulate.a = 0.35 if low >= 0.0 else 1.0
	var had := not is_nan(float(o.get("reset", NAN)))
	_back_to.disabled = not had
	_back_to.modulate.a = 1.0 if had else 0.35
	for e: Array in _steps:
		(e[0] as Button).text = ("+" if e[1] > 0 else "−") + trim(absf(e[1] * float(o["step"])), 3)
	visible = true
	reset_size()
	_place()
	move_to_front()
	_num.queue_redraw()
	set_process(true)


# Beside the value, where it covers neither that nor the edge of the screen.
func _place() -> void:
	var area := Rect2(host.global_position, host.size).grow(-6.0)
	var s := size
	var y := clampf(_over.get_center().y - s.y * 0.4, area.position.y, area.end.y - s.y)
	var x := clampf(_over.end.x - s.x, area.position.x, area.end.x - s.x)
	var best := Vector2(x, clampf(_over.end.y + 8.0, area.position.y, area.end.y - s.y))
	for p: Vector2 in [Vector2(_over.end.x + 14.0, y), Vector2(x, _over.end.y + 8.0), Vector2(x, _over.position.y - s.y - 8.0), Vector2(_over.position.x - s.x - 10.0, y)]:
		if area.encloses(Rect2(p, s)):
			best = p
			break
	global_position = best.round()


func _process(_d: float) -> void:
	if not visible:
		set_process(false)
	elif not is_instance_valid(_at) or not _at.is_inside_tree() or (not _at.is_visible_in_tree()):
		finish(false)


func finish(take: bool) -> void:
	if not visible:
		return
	visible = false
	closed_at = Time.get_ticks_msec()
	if take and not _fresh and _put.is_valid() and _put.get_object() != null:
		var v: Variant = worked_out(_text)
		if v != null:
			_put.call(clampf(float(v), float(_o["low"]), float(_o["high"])))
	if _done.is_valid():
		_done.call()


# ---------------------------------------------------------------- Keys

func _add(ch: String) -> void:
	if _fresh:
		_text = ""
	_fresh = false
	if ch == "." and _text.get_slice("+", _text.get_slice_count("+") - 1).contains(".") and not (_text.right(1) in "+-*/"):
		return
	if _text == "0" and ch != "." and not ch in "+-*/":
		_text = ""
	if ch == "." and (_text == "" or _text == "-"):
		_text += "0"
	if _text.length() < 14:
		_text += ch
	_changed()


func _erase() -> void:
	_text = "" if _fresh else _text.left(-1)
	_fresh = false
	_changed()


func _flip() -> void:
	_text = _text.substr(1) if _text.begins_with("-") else "-" + _text
	_fresh = false
	_changed()


func _type_all(v: float) -> void:
	_text = trim(v, 3)
	_changed()
	_apply(v)


# These show their effect right away.
func _step(by: int) -> void:
	var now: Variant = worked_out(_text)
	var st := float(_o["step"])
	var v := clampf(snappedf((float(now) if now != null else float(_o["value"])) + by * st, minf(st, 0.01)), float(_o["low"]), float(_o["high"]))
	_text = trim(v, 3)
	_changed()
	_apply(v)


func _apply(v: float) -> void:
	_fresh = true
	if _put.is_valid():
		_put.call(clampf(v, float(_o["low"]), float(_o["high"])))
	_num.queue_redraw()


func _changed() -> void:
	if _live.is_valid():
		_live.call(_text)
	_num.queue_redraw()


func _draw_num() -> void:
	var txt: Color = pal.get("text", Color.WHITE)
	var acc := Color(pal.get("accent", Color.SKY_BLUE), 1.0)
	var got: Variant = worked_out(_text)
	var off := got != null and (float(got) < float(_o["low"]) - 0.0001 or float(got) > float(_o["high"]) + 0.0001)
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.bg_color = Color(txt, 0.06)
	sb.border_color = Color(0.94, 0.42, 0.36) if off else acc
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(pal.get("btn_radius", 6)))
	_num.draw_style_box(sb, Rect2(Vector2.ZERO, _num.size))
	var f := _num.get_theme_font("font", "Label")
	var unit := str(_o.get("unit", ""))
	var uw := f.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + (5.0 if unit != "" else 0.0)
	var show := _text.replace("-", "−").replace("*", "×").replace("/", "÷")
	var w := f.get_string_size(show, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var x := _num.size.x - 12.0 - uw - w
	if _fresh and _text != "":
		_num.draw_rect(Rect2(x - 3.0, 7.0, w + 6.0, _num.size.y - 14.0), Color(acc, 0.35))
	_num.draw_string(f, Vector2(x, _num.size.y * 0.5 + 8.0), show, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, txt)
	if not _fresh:
		_num.draw_line(Vector2(x + w + 2.0, 9.0), Vector2(x + w + 2.0, _num.size.y - 9.0), acc, 2.0)
	if unit != "":
		_num.draw_string(f, Vector2(_num.size.x - 7.0 - uw, _num.size.y * 0.5 + 6.0), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(txt, 0.6))


func _input(ev: InputEvent) -> void:
	if not visible:
		if _eating:
			_swallow(ev)
		return
	if ev is InputEventKey:
		if not ev.pressed:
			return
		get_viewport().set_input_as_handled()
		match ev.keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_TAB: finish(true)
			KEY_ESCAPE: finish(false)
			KEY_BACKSPACE, KEY_DELETE: _erase()
			KEY_UP: _step(1)
			KEY_DOWN: _step(-1)
			_:
				var ch := char(ev.unicode).replace(",", ".") if ev.unicode > 0 else ""
				if ch != "" and ch in "0123456789.+-*/":
					if ch in "+-*/" and _fresh:
						_fresh = false
					_add(ch)
		return
	if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and ev.pressed:
		if ev is InputEventMouseButton and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			return
		var p: Vector2 = ev.position
		if get_global_rect().has_point(p):
			return
		# A tap on the page only closes it. In the window it belongs to, it does what it always does.
		var win := _window_of(_at)
		var stays := is_instance_valid(win) and win.get_global_rect().has_point(p) and not _over.has_point(p)
		finish(true)
		if not stays:
			_eating = true
			get_viewport().set_input_as_handled()


func _swallow(ev: InputEvent) -> void:
	if ev is InputEventMouse or ev is InputEventScreenTouch or ev is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and not ev.pressed:
			set_deferred("_eating", false)


# The outermost box around a value: the window or bar it is in.
func _window_of(c: Control) -> Control:
	var out: Control = null
	var n: Node = c
	while is_instance_valid(n) and n != host:
		if n is PanelContainer or n is Panel:
			out = n
		n = n.get_parent()
	return out

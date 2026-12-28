extends VBoxContainer
## What a setting of a pen follows: pressure, speed, tilt and all the others. Every input can be switched
## on by itself and has its own strength and curve. One that is switched off keeps both for later.
##
## The same pane opens below a setting in a small window and stands beside the settings in a large one.

const Brush := preload("res://ink_brush.gd")
const Curves := preload("res://curves.gd")
const CurveEditor := preload("res://curve_editor.gd")
const FineToggle := preload("res://fine_toggle.gd")

var panel: Control                       # the pen settings it belongs to
var k := ""                              # the setting
var chosen := ""                         # the input shown below the list
var beside := false                      # it has a place of its own beside the settings
static var last := {}                    # setting -> input looked at last

var _title: Label
var _sub: Label
var _split: BoxContainer
var _chips: HFlowContainer
var _low: VBoxContainer
var _by_id := {}
var _name: Label
var _on: CheckButton
var _editor: CurveEditor
var _shown_for := ""
var _paste: Button


func setup(p_panel: Control, p_beside: bool) -> void:
	panel = p_panel
	beside = p_beside
	add_theme_constant_override("separation", 8)
	if beside:
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_title = Label.new()
		_title.add_theme_font_size_override("font_size", 15)
		_title.clip_text = true
		_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_child(_title)
		_sub = Label.new()
		_sub.add_theme_font_size_override("font_size", 12)
		_sub.modulate.a = 0.6
		_sub.clip_text = true
		_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_child(_sub)
	_split = BoxContainer.new()
	_split.vertical = true
	_split.add_theme_constant_override("separation", 10)
	_split.size_flags_vertical = Control.SIZE_EXPAND_FILL if beside else Control.SIZE_FILL
	add_child(_split)
	_chips = HFlowContainer.new()
	_chips.add_theme_constant_override("h_separation", 4)
	_chips.add_theme_constant_override("v_separation", 4)
	_split.add_child(_chips)
	for id: String in Brush.INPUTS:
		var b := Button.new()
		b.text = Brush.INPUTS[id][0]
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = Brush.INPUTS[id][1] + ". Tap again to switch off"
		b.custom_minimum_size.y = 32 if UiIcons.touch_ui() else 27
		b.add_theme_font_size_override("font_size", UiIcons.body_text())
		UiIcons.tap_or_hold(b, func(): _tap(id), func(was_on: bool):
			if was_on:
				chosen = id
				last[k] = id
				_write(_entry(id), false)
				_refill()
		, func() -> bool: return is_on(id))
		b.draw.connect(func():
			if chosen == id:
				var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
				sb.draw_center = false
				sb.border_color = Color(panel.pal.get("text", Color.WHITE), 0.75)
				sb.set_border_width_all(2)
				sb.set_corner_radius_all(int(panel.pal.get("btn_radius", 6)))
				b.draw_style_box(sb, Rect2(Vector2.ZERO, b.size)))
		_chips.add_child(b)
		_by_id[id] = b
	_paste = Button.new()
	_paste.focus_mode = Control.FOCUS_NONE
	_paste.add_theme_font_size_override("font_size", 12)
	_paste.custom_minimum_size.y = 32 if UiIcons.touch_ui() else 27
	UiIcons.apply_button_icon(_paste, "paste", 13.0, "Paste")
	_paste.tooltip_text = "Paste the copied input with its strength and curve"
	_paste.pressed.connect(func():
		var e: Array = panel._link_clip.duplicate(true)
		chosen = e[0]
		_write(e, true)
		_refill())
	_chips.add_child(_paste)
	panel.mark.call(_paste, false)
	_low = VBoxContainer.new()
	_low.add_theme_constant_override("separation", 6)
	_low.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_low.size_flags_vertical = Control.SIZE_EXPAND_FILL if beside else Control.SIZE_FILL
	_split.add_child(_low)
	resized.connect(_arrange)


# With enough room the list stands to the left of the curve.
func _arrange() -> void:
	var wide := size.x >= 540.0
	if _split.vertical == wide:
		_split.vertical = not wide
		_chips.custom_minimum_size.x = 176.0 if wide else 0.0
		_chips.size_flags_horizontal = Control.SIZE_FILL if wide else Control.SIZE_EXPAND_FILL
		for id: String in _by_id:
			(_by_id[id] as Button).size_flags_horizontal = Control.SIZE_EXPAND_FILL if wide else Control.SIZE_FILL
			(_by_id[id] as Button).custom_minimum_size.x = 170.0 if wide else 0.0
			(_by_id[id] as Button).alignment = HORIZONTAL_ALIGNMENT_LEFT if wide else HORIZONTAL_ALIGNMENT_CENTER


func _links(which: String) -> Array:
	return (panel._look().get(which, {}) as Dictionary).get(k, [])


func _find(which: String, id: String) -> Array:
	for e: Array in _links(which):
		if e[0] == id:
			return e
	return []


func is_on(id: String) -> bool:
	return not _find("by", id).is_empty()


# The link as it is, as it was before it was switched off, or a new one.
func _entry(id: String) -> Array:
	var e := _find("by", id)
	if e.is_empty():
		e = _find("idle", id)
	return e.duplicate(true) if not e.is_empty() else [id, 0.8, 0.0]


func _write(e: Array, on: bool) -> void:
	var look: Dictionary = panel._look()
	var out := {}
	for which: String in ["by", "idle"]:
		var all: Dictionary = (look.get(which, {}) as Dictionary).duplicate()
		var list: Array = (all.get(k, []) as Array).duplicate(true)
		var at := list.find_custom(func(x: Array) -> bool: return x[0] == e[0])
		if (which == "by") == on:
			if at < 0:
				list.append(e)
			else:
				list[at] = e
		elif at >= 0:
			list.remove_at(at)
		all[k] = list
		if list.is_empty():
			all.erase(k)
		out[which] = all
	if on and not is_on(e[0]):
		panel._make_visible(k)
	panel._set_look(out)


func _tap(id: String) -> void:
	# On and off in turns. One that is on but not shown comes into view first, so that its curve
	# can be seen without switching it off.
	var shown := chosen == id
	chosen = id
	last[k] = id
	if not is_on(id):
		_write(_entry(id), true)
	elif shown:
		_write(_entry(id), false)
	_refill()


## Shows a setting, or the values of the one that is shown.
func show_for(p_k: String) -> void:
	if k != p_k:
		k = p_k
		var on := _links("by")
		chosen = last.get(k, on[0][0] if not on.is_empty() else "pressure")
		if not on.is_empty() and not is_on(chosen):
			chosen = on[0][0]
	_refill()


func _refill() -> void:
	var key := "%s:%s:%d" % [k, chosen, panel.look_key()]
	if _shown_for != key:
		_shown_for = key
		_fill_low()
	sync()
	if not beside:
		panel.refit.call_deferred()


func sync() -> void:
	if k == "":
		return
	for id: String in _by_id:
		panel.mark.call(_by_id[id], is_on(id))
		(_by_id[id] as Button).queue_redraw()
	_paste.visible = not panel._link_clip.is_empty()
	if _title != null:
		_title.text = panel.name_of(k)
		var on := _links("by").map(func(e: Array) -> String: return Brush.INPUTS[e[0]][0])
		_sub.text = ("Follows " + ", ".join(PackedStringArray(on))) if not on.is_empty() else "Stays the same. Tap an input to let it follow the pen."
	if _on == null:
		return
	var lit := is_on(chosen)
	_on.set_pressed_no_signal(lit)
	# Where buttons have hard shadows these would show through and turn them gray.
	var solid := str(panel.pal.get("btn_style", "")) == "pop"
	for c: Control in _low.get_children().slice(1):
		c.modulate.a = 1.0 if lit or (solid and c == _editor) else 0.5
	_editor.dim(not lit and solid)
	for f: Callable in _syncs:
		f.call()
	_editor.refresh()


var _syncs: Array[Callable] = []


func _fill_low() -> void:
	for ch in _low.get_children():
		_low.remove_child(ch)
		ch.queue_free()
	_syncs.clear()
	var id := chosen
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	_low.add_child(head)
	_name = Label.new()
	_name.text = Brush.INPUTS[id][0]
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.tooltip_text = Brush.INPUTS[id][1]
	_name.mouse_filter = Control.MOUSE_FILTER_PASS
	head.add_child(_name)
	var copy := Button.new()
	UiIcons.apply_button_icon(copy, "copy", 14.0)
	copy.focus_mode = Control.FOCUS_NONE
	copy.custom_minimum_size = Vector2(34, 32) if UiIcons.touch_ui() else Vector2(30, 28)
	copy.tooltip_text = "Copy for another setting"
	copy.pressed.connect(func():
		panel._link_clip.assign(_entry(id))
		sync())
	panel.mark.call(copy, false)
	head.add_child(copy)
	_on = FineToggle.new()
	_on.focus_mode = Control.FOCUS_NONE
	_on.tooltip_text = "Off keeps the strength and the curve for later"
	_on.toggled.connect(func(on: bool):
		_write(_entry(id), on)
		sync())
	head.add_child(_on)
	var change := func(v: Variant, n: int):
		var e := _entry(id)
		while e.size() <= n:
			e.append(null)
		e[n] = v
		# Whoever changes something wants to see what it does.
		_write(e, true)
	_syncs.append(panel.small_slider(_low, "Amount", func() -> float: return float(_entry(id)[1]), change.bind(1), panel._signed, -1.0, 1.0, 0.05, 64.0, 0.8))
	if Brush.INPUT_LENGTHS.has(id):
		var len_key: String = Brush.INPUT_LENGTHS[id]
		var p: Array = Brush.PARAMS[len_key]
		_syncs.append(panel.small_slider(_low, "Length", func() -> float: return Brush.value(panel._look(), len_key), func(v: float): panel._set_look({len_key: v}), panel._int, p[1], p[2], p[3], 64.0, float(p[4])))
	_editor = CurveEditor.new()
	var curve := func() -> Array:
		var e := _entry(id)
		if e.size() > 3 and e[3] is Array:
			return e[3]
		var bend := float(e[2])
		return [[0.0, 0.0], [1.0, 1.0]] if bend == 0.0 else [0.0, pow(0.25, pow(4.0, -bend)), pow(0.5, pow(4.0, -bend)), pow(0.75, pow(4.0, -bend)), 1.0]
	_editor.setup(panel.pal, curve, change.bind(3), 170.0, [Brush.INPUTS[id][0], panel.name_of(k)], func() -> float: return panel._coming_in(id))
	_editor.kept.connect(func(): panel.action.emit("curves"))
	if beside:
		_editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_editor.fill_height()
	_low.add_child(_editor)
	if k == "pen_size" and id == "pressure":
		var l := Label.new()
		l.text = "The Pressure slider already makes the line wider. Turn it down to use only this curve."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 12)
		l.modulate.a = 0.6
		_low.add_child(l)
		_syncs.append(func(): l.visible = panel.kind == "pen" and panel.canvas.use_pressure and panel.canvas.width_dynamics_strength > 0.01)
	if k in Brush.AT_START:
		var l := Label.new()
		l.text = "Set once, where the stroke begins."
		l.add_theme_font_size_override("font_size", 12)
		l.modulate.a = 0.6
		_low.add_child(l)

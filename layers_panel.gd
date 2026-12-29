class_name LayersPanel
extends PanelContainer
## The layers of the page: what is on top of what, how it is mixed, and which one is drawn on.
## Rows stay as they are and are only filled anew when something about them changed. The small
## pictures follow a moment after the page rests, and only those of layers that changed.

signal close_requested
signal pin_changed(on: bool)
signal size_changed(sz: Vector2)
signal moved(to: Vector2)

const TouchScroll := preload("res://touch_scroll.gd")
const PopupSheet := preload("res://popup_sheet.gd")
const FineSlider := preload("res://fine_slider.gd")

const MIN_WIN_SIZE := Vector2(280.0, 290.0)
const THUMB_SIZE := Vector2(54.0, 38.0)
const THUMB_ITEMS := 220                 # more than that can't be told apart in it anyway
const THUMB_WAIT := 0.5
const HOLD_SEC := 0.42
const TAGS := ["", "ef4444", "f97316", "eab308", "22c55e", "3b82f6", "a855f7"]

var canvas: InkCanvas
var pal: Dictionary = {}
var pinned := false

var _title: Label
var _count: Label
var _btn_add: Button
var _btn_pin: Button
var _btn_more_head: Button
var _btn_close: Button
var _controls_card: PanelContainer
var _opacity_slider: HSlider
var _opacity_val: Label
var _opacity_from := -1.0
var _blend_opt: OptionButton
var _btn_clip: Button
var _btn_lock: Button
var _scroll: ScrollContainer
var _stack: VBoxContainer
var _grips: HBoxContainer
var _foot := {}

var _syncing := false
var _rows := {}                          # layer -> its row
var _renaming_id := ""
var _hold: Timer
var _held_eye := ""

# Window move & resize
var _moving_window := false
var _move_off := Vector2.ZERO
var _resizing := 0
var _resize_from := Rect2()
var _resize_mouse := Vector2.ZERO

# Moving a layer
var _drag_lid := ""
var _drag_y := 0.0
var _dragging := false

# Small pictures
var _wait: Timer
var _in_layer := {}                      # layer -> [number of things, what they were]
var _shots := {}                         # layer -> things that are drawn in its picture
var _shot_area := Rect2()
var _look_no := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = MIN_WIN_SIZE
	_wait = Timer.new()
	_wait.one_shot = true
	_wait.timeout.connect(_look_again)
	add_child(_wait)
	_hold = Timer.new()
	_hold.one_shot = true
	_hold.wait_time = HOLD_SEC
	_hold.timeout.connect(_on_eye_held)
	add_child(_hold)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 2)
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.mouse_default_cursor_shape = Control.CURSOR_MOVE
	head.gui_input.connect(_on_head_input)
	v.add_child(head)
	var names := HBoxContainer.new()
	names.add_theme_constant_override("separation", 6)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(names)
	_title = _label(names, "Layers", 16)
	_count = _label(names, "", 12, 0.62)
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count.clip_text = true
	_btn_add = _head_btn(head, "plus", "New Layer", func() -> void: _do("new"))
	_btn_more_head = _head_btn(head, "more_horizontal", "More", _open_global_menu)
	_btn_pin = _head_btn(head, "pin", "Keep Open", func() -> void: set_pinned(not pinned))
	_btn_close = _head_btn(head, "close", "Close", func() -> void: close_requested.emit())

	# What the layer drawn on looks like
	_controls_card = PanelContainer.new()
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	_controls_card.add_child(cv)
	v.add_child(_controls_card)
	var op_row := HBoxContainer.new()
	op_row.add_theme_constant_override("separation", 8)
	cv.add_child(op_row)
	_label(op_row, "Opacity", 12).custom_minimum_size.x = 50
	_opacity_slider = FineSlider.new()
	_opacity_slider.min_value = 0.0
	_opacity_slider.max_value = 100.0
	_opacity_slider.step = 1.0
	_opacity_slider.value = 100.0
	_opacity_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_opacity_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_opacity_slider.drag_started.connect(func() -> void:
		if canvas != null:
			_opacity_from = float(canvas.get_active_layer().get("opacity", 1.0)))
	_opacity_slider.value_changed.connect(func(val: float) -> void:
		_opacity_val.text = "%d%%" % roundi(val)
		if not _syncing and canvas != null:
			canvas.set_layer_opacity(canvas.active_layer_id, val / 100.0, _opacity_from < 0.0))
	_opacity_slider.drag_ended.connect(func(changed: bool) -> void:
		if canvas != null and changed:
			canvas.set_layer_opacity(canvas.active_layer_id, _opacity_slider.value / 100.0, true, _opacity_from)
		_opacity_from = -1.0)
	op_row.add_child(_opacity_slider)
	_opacity_slider.home(100.0)
	_opacity_val = _label(op_row, "100%", 12)
	_opacity_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_opacity_val.custom_minimum_size.x = 38

	var bm_row := HBoxContainer.new()
	bm_row.add_theme_constant_override("separation", 6)
	cv.add_child(bm_row)
	_label(bm_row, "Blend", 12).custom_minimum_size.x = 50
	_blend_opt = OptionButton.new()
	_blend_opt.focus_mode = Control.FOCUS_NONE
	_blend_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_blend_opt.custom_minimum_size.y = 32
	_blend_opt.clip_text = true
	_blend_opt.add_theme_font_size_override("font_size", 12)
	for nm: String in InkCanvas.LAYER_BLEND_NAMES:
		_blend_opt.add_item(nm)
	_blend_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing and canvas != null:
			canvas.set_layer_blend_mode(canvas.active_layer_id, idx))
	bm_row.add_child(_blend_opt)
	_btn_clip = _toggle(bm_row, "Clip", "Only show it where the layer below has something", func(on: bool) -> void:
		canvas.set_layer_clip_below(canvas.active_layer_id, on))
	_btn_lock = _toggle(bm_row, "Lock", "Keep it from being changed", func(on: bool) -> void:
		canvas.set_layer_locked(canvas.active_layer_id, on))

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_scroll)
	TouchScroll.attach(_scroll)
	_scroll.set_meta("pen_drags", true)      # a pen moves layers
	_stack = VBoxContainer.new()
	_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stack.add_theme_constant_override("separation", 4)
	_scroll.add_child(_stack)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 4)
	v.add_child(foot)
	for e: Array in [["new", "plus", "New Layer"], ["copy", "copy", "Duplicate"], ["up", "arrow_up", "Move Up"], ["down", "arrow_down", "Move Down"], ["merge", "send_backward", "Merge Down"], ["delete", "trash", "Delete Layer"]]:
		var b := Button.new()
		UiIcons.apply_button_icon(b, e[1], 17.0)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 34
		b.tooltip_text = e[2]
		if e[0] == "delete":
			preload("res://sure.gd").guard(b, _do.bind(e[0]))
		else:
			b.pressed.connect(_do.bind(e[0]))
		foot.add_child(b)
		_foot[e[0]] = b

	_grips = HBoxContainer.new()
	_grips.custom_minimum_size.y = 14
	_grips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_grips)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c: Control in [_make_grip(-1), spacer, _make_grip(1)]:
		_grips.add_child(c)
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			refresh())


static func _label(at: Control, words: String, px: int, see := 1.0) -> Label:
	var l := Label.new()
	l.text = words
	l.modulate.a = see
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", px)
	at.add_child(l)
	return l


func _toggle(at: Control, words: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = words
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(50, 32)
	b.tooltip_text = tip
	b.add_theme_font_size_override("font_size", 12)
	b.toggled.connect(func(on: bool) -> void:
		if not _syncing and canvas != null:
			cb.call(on))
	at.add_child(b)
	return b


func _head_btn(parent: HBoxContainer, icon: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	UiIcons.apply_button_icon(b, icon, 16.0)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(30, 30)
	b.tooltip_text = tip
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _make_grip(side: int) -> Control:
	var g := Control.new()
	g.custom_minimum_size = Vector2(20, 14)
	g.mouse_filter = Control.MOUSE_FILTER_STOP
	g.mouse_default_cursor_shape = Control.CURSOR_BDIAGSIZE if side < 0 else Control.CURSOR_FDIAGSIZE
	g.draw.connect(func():
		var col: Color = pal.get("muted", Color(0.5, 0.5, 0.55, 0.7))
		col.a = 0.5
		if side < 0:
			g.draw_line(Vector2(2, 6), Vector2(10, 14), col, 1.5)
			g.draw_line(Vector2(2, 10), Vector2(6, 14), col, 1.5)
		else:
			g.draw_line(Vector2(18, 6), Vector2(10, 14), col, 1.5)
			g.draw_line(Vector2(18, 10), Vector2(14, 14), col, 1.5)
	)
	g.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := ev as InputEventMouseButton
			if mb.pressed:
				_resizing = side
				_resize_from = Rect2(position, size)
				_resize_mouse = mb.global_position
				g.accept_event()
			elif _resizing == side:
				_resizing = 0
				size_changed.emit(size)
				g.accept_event()
		elif ev is InputEventMouseMotion and _resizing == side:
			var mm := ev as InputEventMouseMotion
			var d := mm.global_position - _resize_mouse
			var parent_ctrl := get_parent() as Control
			var p_sz := parent_ctrl.size if parent_ctrl != null else Vector2(1280, 800)
			var new_pos := _resize_from.position
			var new_sz := _resize_from.size
			if side < 0:
				new_sz.x = clampf(_resize_from.size.x - d.x, MIN_WIN_SIZE.x, p_sz.x - 16.0)
				new_pos.x = clampf(_resize_from.end.x - new_sz.x, 8.0, p_sz.x - new_sz.x - 8.0)
			else:
				new_sz.x = clampf(_resize_from.size.x + d.x, MIN_WIN_SIZE.x, p_sz.x - _resize_from.position.x - 8.0)
			new_sz.y = clampf(_resize_from.size.y + d.y, MIN_WIN_SIZE.y, p_sz.y - _resize_from.position.y - 8.0)
			position = new_pos
			set_window_size(new_sz)
			g.accept_event()
	)
	return g


func _on_head_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := ev as InputEventMouseButton
		if mb.pressed:
			_moving_window = true
			_move_off = mb.global_position - position
		else:
			_moving_window = false
			moved.emit(position)
	elif ev is InputEventMouseMotion and _moving_window:
		var mm := ev as InputEventMouseMotion
		position = mm.global_position - _move_off
		clamp_to_parent()


func clamp_to_parent() -> void:
	var p := get_parent() as Control
	if p == null or p.size.x <= 20.0 or p.size.y <= 20.0:
		return
	var max_x := maxf(8.0, p.size.x - size.x - 8.0)
	var max_y := maxf(8.0, p.size.y - size.y - 8.0)
	position = Vector2(clampf(position.x, 8.0, max_x), clampf(position.y, 8.0, max_y))


func set_window_size(sz: Vector2) -> void:
	var p := get_parent() as Control
	var max_sz := Vector2(p.size.x - 16.0, p.size.y - 16.0) if (p != null and p.size.x > 100.0) else Vector2(600.0, 900.0)
	var w := clampf(sz.x, MIN_WIN_SIZE.x, maxf(MIN_WIN_SIZE.x, max_sz.x))
	var h := clampf(sz.y, MIN_WIN_SIZE.y, maxf(MIN_WIN_SIZE.y, max_sz.y))
	custom_minimum_size = Vector2(w, h)
	size = Vector2(w, h)
	clamp_to_parent()


func set_pinned(on: bool) -> void:
	pinned = on
	_apply_pin_style()
	pin_changed.emit(on)


func _apply_pin_style() -> void:
	if _btn_pin == null:
		return
	var accent: Color = pal.get("accent", Color("3b82f6"))
	if pinned:
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		sb.bg_color = Color(accent, 0.22)
		sb.set_corner_radius_all(UiIcons.soft(6))
		_btn_pin.add_theme_stylebox_override("normal", sb)
		_btn_pin.add_theme_color_override("icon_normal_color", accent)
		_btn_pin.modulate = Color.WHITE
	else:
		_btn_pin.remove_theme_stylebox_override("normal")
		_btn_pin.remove_theme_color_override("icon_normal_color")
		_btn_pin.modulate.a = 0.72


func apply_look(theme_pal: Dictionary) -> void:
	pal = theme_pal.duplicate()
	var is_light := bool(pal.get("is_light", true))
	var bg_col: Color = pal.get("group_bg", Color(1, 1, 1, 0.55) if is_light else Color(0, 0, 0, 0.22))
	var bd_col: Color = pal.get("border", Color(0.5, 0.5, 0.55, 0.35))
	var csb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	csb.bg_color = bg_col
	csb.set_corner_radius_all(UiIcons.soft(8))
	csb.set_border_width_all(1)
	csb.border_color = Color(bd_col, 0.28)
	csb.content_margin_left = 10
	csb.content_margin_right = 10
	csb.content_margin_top = 8
	csb.content_margin_bottom = 8
	_controls_card.add_theme_stylebox_override("panel", csb)
	_apply_pin_style()
	for g in _grips.get_children():
		g.queue_redraw()
	for row: Control in _rows.values():
		row.set_meta("sig", [])
	refresh()


func set_canvas(c: InkCanvas) -> void:
	if canvas != c:
		if canvas != null and is_instance_valid(canvas):
			canvas.layers_changed.disconnect(refresh)
			canvas.history_changed.disconnect(_soon)
		canvas = c
		_in_layer.clear()
		_shots.clear()
		if canvas != null:
			canvas._ensure_layers_valid()
			canvas.layers_changed.connect(refresh)
			canvas.history_changed.connect(_soon)
	refresh()


# ---------------------------------------------------------------- Rows

func refresh() -> void:
	if _stack == null or not is_visible_in_tree():
		return
	if canvas == null or not is_instance_valid(canvas):
		_count.text = ""
		return
	canvas._ensure_layers_valid()
	var n := canvas.layers.size()
	_count.text = str(n)
	_syncing = true
	var al := canvas.get_active_layer()
	var at := canvas.get_layer_index(canvas.active_layer_id)
	if _opacity_from < 0.0:
		_opacity_slider.set_value_no_signal(roundf(float(al["opacity"]) * 100.0))
	_opacity_val.text = "%d%%" % roundi(float(al["opacity"]) * 100.0)
	_blend_opt.select(clampi(int(al["blend_mode"]), 0, InkCanvas.LAYER_BLEND_NAMES.size() - 1))
	_btn_clip.disabled = at <= 0
	_btn_clip.set_pressed_no_signal(bool(al["clip_below"]) and at > 0)
	_btn_lock.set_pressed_no_signal(bool(al["locked"]))
	_foot["merge"].disabled = at <= 0
	_foot["down"].disabled = at <= 0
	_foot["up"].disabled = at >= n - 1
	_foot["delete"].disabled = n <= 1
	_syncing = false

	var there := {}
	for i in n:
		var ly: Dictionary = canvas.layers[i]
		var lid: String = ly["id"]
		there[lid] = true
		if not _rows.has(lid):
			_rows[lid] = _make_row(lid)
			_stack.add_child(_rows[lid])
		if not _dragging:
			_stack.move_child(_rows[lid], mini(n - 1 - i, _stack.get_child_count() - 1))
		_fill_row(_rows[lid], ly, i)
	for lid: String in _rows.keys():
		if not there.has(lid):
			_rows[lid].queue_free()
			_stack.remove_child(_rows[lid])
			_rows.erase(lid)
	if _in_layer.is_empty():
		_look_again()
	else:
		_soon()


func _make_row(lid: String) -> Control:
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_stylebox_override("panel", UiIcons.smooth_stylebox(StyleBoxFlat.new()))
	row.gui_input.connect(_on_row_input.bind(lid, row))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(h)
	var eye := _row_btn(h, "eye", "Show or Hide. Hold: Only This Layer")
	eye.button_down.connect(func() -> void:
		_held_eye = lid
		_hold.start())
	eye.pressed.connect(func() -> void:
		_hold.stop()
		if _held_eye == lid:
			canvas.set_layer_visible(lid, not bool(canvas.get_layer(lid).get("visible", true)))
		_held_eye = "")
	var clip := _label(h, "↳", 13)
	var thumb := Control.new()
	thumb.custom_minimum_size = THUMB_SIZE
	thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.clip_contents = true
	thumb.draw.connect(_draw_thumb.bind(thumb, lid))
	h.add_child(thumb)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 0)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(info)
	var name_l := _label(info, "", 13)
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var sub := _label(info, "", 10, 0.6)
	sub.clip_text = true
	var lock := _row_btn(h, "lock", "Unlock")
	lock.pressed.connect(func() -> void: canvas.set_layer_locked(lid, false))
	var more := _row_btn(h, "more_vertical", "Options")
	more.pressed.connect(func() -> void: _open_layer_menu(lid, more))
	var grip := _row_btn(h, "grip", "Drag to Move")
	grip.set_meta("no_scroll", true)
	grip.mouse_default_cursor_shape = Control.CURSOR_VSIZE
	grip.modulate.a = 0.5
	grip.gui_input.connect(_on_grip_input.bind(lid, grip))
	row.set_meta("parts", {"eye": eye, "clip": clip, "thumb": thumb, "name": name_l, "sub": sub, "info": info, "lock": lock, "more": more})
	return row


func _row_btn(at: Control, icon: String, tip: String) -> Button:
	var b := Button.new()
	UiIcons.apply_button_icon(b, icon, 16.0)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(32, 38) if UiIcons.touch_ui() else Vector2(26, 30)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = tip
	at.add_child(b)
	return b


func _fill_row(row: Control, ly: Dictionary, i: int) -> void:
	var lid: String = ly["id"]
	var n: int = _in_layer[lid][0] if _in_layer.has(lid) else -1
	var active := lid == canvas.active_layer_id
	var sig := [ly.duplicate(), i > 0, active, n, lid == _renaming_id]
	if row.has_meta("sig") and row.get_meta("sig") == sig:
		return
	row.set_meta("sig", sig)
	var p: Dictionary = row.get_meta("parts")
	var is_light := bool(pal.get("is_light", true))
	var accent: Color = pal.get("accent", Color("3b82f6"))
	var clipped := bool(ly["clip_below"]) and i > 0
	var tag := str(ly.get("tag", ""))
	var sb: StyleBoxFlat = row.get_theme_stylebox("panel")
	sb.set_corner_radius_all(UiIcons.soft(8))
	sb.content_margin_left = 4
	sb.content_margin_right = 2
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.set_border_width_all(1)
	sb.border_width_left = 4 if tag != "" else 1
	if active:
		sb.bg_color = Color(accent, 0.16 if is_light else 0.24)
		sb.border_color = Color(accent, 0.72)
	else:
		sb.bg_color = Color(1, 1, 1, 0.42) if is_light else Color(0, 0, 0, 0.18)
		sb.border_color = Color(pal.get("border", Color(0.5, 0.5, 0.55)), 0.2)
	if tag != "":
		sb.border_color = Color(Color(tag), 1.0 if active else 0.75)
	row.queue_redraw()
	var seen := canvas.is_layer_visible(lid)
	UiIcons.apply_button_icon(p["eye"], "eye" if ly["visible"] else "eye_off", 16.0)
	p["eye"].modulate.a = 1.0 if ly["visible"] else 0.55
	p["clip"].visible = clipped
	p["clip"].modulate = accent
	p["thumb"].modulate.a = 1.0 if seen else 0.4
	p["info"].modulate.a = 1.0 if seen else 0.6
	p["lock"].visible = ly["locked"]
	var name_l: Label = p["name"]
	name_l.text = ly["name"]
	if active:
		# In the accent color, unless that is hard to read here.
		var under: Color = pal.get("hud_bg", Color.WHITE)
		var ok := absf(accent.get_luminance() - under.get_luminance()) > 0.36
		name_l.add_theme_color_override("font_color", accent if ok else accent.lerp(Color(pal.get("text", Color.BLACK), 1.0), 0.65))
	else:
		name_l.remove_theme_color_override("font_color")
	name_l.visible = lid != _renaming_id
	if lid == _renaming_id and p["info"].get_node_or_null("Edit") == null:
		var e := LineEdit.new()
		e.name = "Edit"
		e.text = ly["name"]
		e.select_all_on_focus = true
		e.custom_minimum_size.y = 30
		e.text_submitted.connect(func(_t: String) -> void: _end_rename(e))
		e.focus_exited.connect(func() -> void: _end_rename(e))
		p["info"].add_child(e)
		p["info"].move_child(e, 0)
		e.grab_focus.call_deferred()
	var words := PackedStringArray()
	if int(ly["blend_mode"]) != 0:
		words.append(InkCanvas.LAYER_BLEND_NAMES[int(ly["blend_mode"])])
	if float(ly["opacity"]) < 0.995:
		words.append("%d%%" % roundi(float(ly["opacity"]) * 100.0))
	if n >= 0:
		words.append("Empty" if n == 0 else ("1 item" if n == 1 else "%d items" % n))
	p["sub"].text = " · ".join(words)


func _end_rename(e: LineEdit) -> void:
	var lid := _renaming_id
	if lid == "" or e.is_queued_for_deletion():
		return
	_renaming_id = ""
	e.queue_free()
	if canvas != null and e.text.strip_edges() != "":
		canvas.rename_layer(lid, e.text)
	refresh()


func _start_rename(lid: String) -> void:
	_renaming_id = lid
	refresh()


func _on_eye_held() -> void:
	if canvas != null and _held_eye != "":
		canvas.solo_layer(_held_eye)
	_held_eye = ""


func _on_row_input(ev: InputEvent, lid: String, row: Control) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed and ev.double_click:
			_start_rename(lid)
			row.accept_event()
		elif ev.pressed:
			_drag_lid = lid
			_drag_y = ev.global_position.y
		else:
			if _dragging:
				_end_drag()
			elif _drag_lid == lid and absf(ev.global_position.y - _drag_y) < 12.0:
				canvas.set_active_layer(lid)
			_drag_lid = ""
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
		_open_layer_menu(lid, row.get_meta("parts")["more"])
	elif ev is InputEventMouseMotion and _drag_lid != "" and ev.device != InputEvent.DEVICE_ID_EMULATION:
		_drag_to(ev.global_position.y, 8.0)


func _on_grip_input(ev: InputEvent, lid: String, grip: Control) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_drag_lid = lid
			_drag_y = ev.global_position.y
		else:
			_end_drag()
			_drag_lid = ""
		grip.accept_event()
	elif ev is InputEventMouseMotion and _drag_lid != "":
		_drag_to(ev.global_position.y, 3.0)
		grip.accept_event()


# The row goes along at once, the layer itself moves when it is let go.
func _drag_to(y: float, least: float) -> void:
	if not _rows.has(_drag_lid):
		return
	if not _dragging:
		if absf(y - _drag_y) < least:
			return
		_dragging = true
	var row: Control = _rows[_drag_lid]
	row.z_index = 5
	row.modulate = Color(1.1, 1.1, 1.1, 0.9)
	var at := row.get_index()
	while at > 0 and y < (_stack.get_child(at - 1) as Control).get_global_rect().get_center().y:
		at -= 1
	while at < _stack.get_child_count() - 1 and y > (_stack.get_child(at + 1) as Control).get_global_rect().get_center().y:
		at += 1
	if at != row.get_index():
		_stack.move_child(row, at)


func _end_drag() -> void:
	if not _dragging:
		return
	_dragging = false
	var row: Control = _rows[_drag_lid]
	row.z_index = 0
	row.modulate = Color.WHITE
	var to := _stack.get_child_count() - 1 - row.get_index()
	var from := canvas.get_layer_index(_drag_lid)
	if from >= 0 and to != from:
		canvas.move_layer(from, to)
	refresh()


# ---------------------------------------------------------------- Menus

func _do(what: String) -> void:
	if canvas == null:
		return
	var lid := canvas.active_layer_id
	var at := canvas.get_layer_index(lid)
	match what:
		"new": canvas.add_layer(true)
		"below": canvas.add_layer(false)
		"copy": canvas.duplicate_layer(lid)
		"up": canvas.move_layer(at, at + 1)
		"down": canvas.move_layer(at, at - 1)
		"merge": canvas.merge_layer_down(lid)
		"delete": canvas.delete_layer(lid)
		"solo": canvas.solo_layer(lid)
		"clear": canvas.clear_layer(lid)
		"select": canvas.select_layer_items(lid)
		"rename": _start_rename(lid)
		"here": canvas.move_selection_to_layer(lid)
		"from_sel": canvas.layer_from_selection()
		"show": canvas.show_all_layers()
		"flat": canvas.flatten_layers()
		"pick": canvas.picks_layer = true
		"fade":
			canvas.fade_layers = canvas.Tuning.layers_fade if canvas.fade_layers > 0.99 else 1.0
			canvas._show_layers()


func _open_layer_menu(lid: String, anchor: Control) -> void:
	if canvas == null or canvas.get_layer(lid).is_empty():
		return
	canvas.set_active_layer(lid)
	var ly := canvas.get_layer(lid)
	var several := canvas.layers.size() > 1
	var items: Array = [["rename", "text", "Rename"], ["copy", "copy", "Duplicate"], ["select", "select_all", "Select Everything on It"]]
	if canvas._has_selection():
		items.append(["here", "paste", "Move Selection Here"])
	items.append([])
	if several:
		items.append(["solo", "eye", "Show Only This"])
	if canvas.get_layer_index(lid) > 0:
		items.append(["merge", "send_backward", "Merge Down"])
	items.append(["below", "plus", "New Layer Below"])
	items.append([])
	items.append(["!clear", "clear_format", "Clear"])
	if several:
		items.append(["!delete", "trash", "Delete"])
	var sheet := PopupSheet.open(_host(), anchor.get_global_rect(), pal, items, TAGS, str(ly.get("tag", "")), ly["name"])
	sheet.chosen.connect(_do)
	sheet.color_chosen.connect(func(hex: String) -> void:
		canvas.set_layer_tag(lid, hex)
		sheet.close())


func _open_global_menu() -> void:
	if canvas == null:
		return
	var items: Array = [["pick", "pick", "Find Layer by Tapping"], ["fade", "droplet", "Fade Other Layers" if canvas.fade_layers > 0.99 else "Stop Fading Layers"], ["show", "eye", "Show All"]]
	if canvas._has_selection():
		items.append_array([[], ["from_sel", "layers", "New Layer from Selection"], ["here", "paste", "Move Selection to This Layer"]])
	items.append_array([[], ["flat", "send_back", "Flatten All"]])
	PopupSheet.open(_host(), _btn_more_head.get_global_rect(), pal, items).chosen.connect(_do)


func _host() -> Control:
	var at: Node = self
	while at.get_parent() is Control:
		at = at.get_parent()
	return at


# ---------------------------------------------------------------- Small pictures

func _soon() -> void:
	if is_visible_in_tree() and _wait.is_stopped():
		_wait.start(THUMB_WAIT)


# Goes through everything once, and draws those pictures again that have something new in them.
func _look_again() -> void:
	if canvas == null or not is_instance_valid(canvas) or not is_visible_in_tree():
		return
	if canvas.live != null or canvas.live_erasing or canvas.selection_drag_mode != 0 or Time.get_ticks_msec() - canvas._last_pen_msec < 700:
		_wait.start(THUMB_WAIT)
		return
	_look_no += 1
	var no := _look_no
	var c := canvas
	var items: Array = c.draw_order
	var many := items.size()
	var t := Time.get_ticks_usec()
	var all := {}
	for ly: Dictionary in canvas.layers:
		all[ly["id"]] = []
	var area := Rect2()
	var one := canvas.layers.size() == 1
	var only: Array = all.values()[0]
	for i in many:
		if i & 127 == 127 and Time.get_ticks_usec() - t > 2500:
			# A long note is gone through bit by bit, so that writing goes on undisturbed.
			await get_tree().process_frame
			if no != _look_no or not is_instance_valid(c) or c != canvas:
				return
			if not is_same(items, c.draw_order) or items.size() != many or c.live != null:
				_wait.start(THUMB_WAIT)
				return
			t = Time.get_ticks_usec()
		var item: Object = items[i]
		if item is NoteImage and item.is_pdf_document_page():
			continue
		var b: Rect2 = item.bounds if item is Stroke else item.get_bounds()
		area = area.merge(b) if area.has_area() else b
		if one:
			only.append(item)
		else:
			var its: Variant = all.get(canvas.item_layer_id(item))
			if its != null:
				its.append(item)
	# On a long page the pictures show what is around the screen.
	var view: Rect2 = canvas._visible_world_rect()
	var most := view.size * 2.5
	if area.size.x > most.x or area.size.y > most.y:
		area = area.intersection(view.grow_individual(view.size.x * 0.3, view.size.y * 0.3, view.size.x * 0.3, view.size.y * 0.3))
	area = area.grow(maxf(area.size.x, area.size.y) * 0.04 + 4.0)
	var moved_on := not _shot_area.has_area() or not _shot_area.grow(maxf(_shot_area.size.x, _shot_area.size.y) * 0.1).encloses(area) or area.get_area() < _shot_area.get_area() * 0.5
	if moved_on:
		_shot_area = area
	for lid: String in all:
		var list: Array = all[lid]
		var sum := list.size()
		var step := maxi(1, list.size() / 400)
		for k in range(0, list.size(), step):
			var item: Object = list[k]
			sum = hash([sum, item.get_instance_id(), item.bounds.position if item is Stroke else item.get_bounds().position, item.color if not item is NoteImage else 0])
		var was: Array = _in_layer.get(lid, [])
		if moved_on or was.is_empty() or was[1] != sum or was[2] != canvas.dark_mode:
			_shots[lid] = _pick_some(list)
			if _rows.has(lid):
				(_rows[lid].get_meta("parts")["thumb"] as Control).queue_redraw()
		_in_layer[lid] = [list.size(), sum, canvas.dark_mode]
	for i in canvas.layers.size():
		var lid: String = canvas.layers[i]["id"]
		if _rows.has(lid):
			_fill_row(_rows[lid], canvas.layers[i], i)


func _pick_some(list: Array) -> Array:
	var near := list.filter(func(it: Object) -> bool: return _shot_area.intersects(it.bounds if it is Stroke else it.get_bounds()))
	if near.size() <= THUMB_ITEMS:
		return near
	var out: Array = []
	for k in THUMB_ITEMS:
		out.append(near[k * near.size() / THUMB_ITEMS])
	return out


func _draw_thumb(at: Control, lid: String) -> void:
	var dark: bool = canvas != null and canvas.dark_mode
	var sz := at.size
	at.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.11, 0.12, 0.14) if dark or canvas == null else canvas.paper_color)
	var items: Array = _shots.get(lid, [])
	if not items.is_empty() and _shot_area.has_area():
		var k := minf((sz.x - 4.0) / _shot_area.size.x, (sz.y - 4.0) / _shot_area.size.y)
		var off := (sz - _shot_area.size * k) * 0.5 - _shot_area.position * k
		for item: Object in items:
			if item is Stroke:
				var pts: PackedVector2Array = item.points
				if pts.is_empty():
					continue
				var col: Color = canvas._display_color(item.color)
				col.a = item.opacity if item.is_highlighter else 1.0
				var w := clampf(item.full_width() * k, 1.0, 12.0)
				if pts.size() == 1:
					at.draw_circle(pts[0] * k + off, w * 0.5, col)
					continue
				var line := PackedVector2Array()
				for i in range(0, pts.size(), maxi(1, pts.size() / 16)):
					line.append(pts[i] * k + off)
				line.append(pts[-1] * k + off)
				at.draw_polyline(line, col, w, true)
			elif item is NoteImage:
				at.draw_set_transform(item.rect.get_center() * k + off, item.rotation, Vector2(k, k))
				if item.texture != null:
					at.draw_texture_rect(item.texture, Rect2(-item.rect.size * 0.5, item.rect.size), false)
				at.draw_set_transform(Vector2.ZERO)
			elif item is NoteText:
				var b: Rect2 = item.get_bounds()
				var h := maxf(2.0, item.font_size * k * 0.5) if "font_size" in item else 2.0
				var y := b.position.y * k + off.y + h
				while y < b.end.y * k + off.y:
					at.draw_rect(Rect2(b.position.x * k + off.x, y, b.size.x * k, minf(h * 0.6, 2.0)), Color(canvas._display_color(item.color), 0.6))
					y += h * 2.0
	at.draw_rect(Rect2(Vector2.ZERO, sz), Color(pal.get("border", Color(0.5, 0.5, 0.55)), 0.35), false, 1.0)

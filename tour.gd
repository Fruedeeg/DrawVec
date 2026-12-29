extends Control
## A short walk through the app: one thing at a time is lit up and explained.

const Motion := preload("res://motion.gd")

signal done

var _steps: Array = []                   # [title, text, what to light up (a call that gives a rectangle on the screen)]
var _at := 0
var _card: PanelContainer
var _title: Label
var _text: Label
var _dots: Label
var _back: Button
var _next: Button
var _hole := Rect2()
var _acc := Color.SKY_BLUE


func setup(steps: Array, box: StyleBox, accent: Color, mark: Callable) -> void:
	_steps = steps
	_acc = Color(accent, 1.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 320
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", box)
	_card.custom_minimum_size.x = 330
	add_child(_card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_card.add_child(v)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 18)
	v.add_child(_title)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 14)
	_text.modulate.a = 0.85
	_text.custom_minimum_size.x = 300
	v.add_child(_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	var skip := _button(row, "Skip", finish)
	skip.flat = true
	_dots = Label.new()
	_dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dots.modulate.a = 0.6
	_dots.add_theme_font_size_override("font_size", 13)
	row.add_child(_dots)
	_back = _button(row, "Back", func(): _show(_at - 1))
	_next = _button(row, "Next", func(): _show(_at + 1))
	mark.call(_next, true)
	resized.connect(func(): _show(_at))
	_show.call_deferred(0)


func _button(row: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(68, 38)
	b.pressed.connect(cb)
	row.add_child(b)
	return b


func finish() -> void:
	done.emit()
	queue_free()


func _show(i: int) -> void:
	if i >= _steps.size():
		finish()
		return
	_at = maxi(0, i)
	var s: Array = _steps[_at]
	_title.text = s[0]
	_text.text = s[1]
	_dots.text = "%d / %d" % [_at + 1, _steps.size()]
	_back.visible = _at > 0
	_next.text = "Done" if _at == _steps.size() - 1 else "Next"
	var r: Rect2 = s[2].call() if s[2] is Callable and (s[2] as Callable).is_valid() else Rect2()
	_hole = Rect2(r.position - global_position, r.size).grow(6.0) if r.has_area() else Rect2()
	_card.reset_size()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_card.reset_size()
	var m := _card.size
	var p := (size - m) * 0.5
	if _hole.has_area():
		p.x = _hole.get_center().x - m.x * 0.5
		p.y = _hole.end.y + 16.0
		if p.y + m.y > size.y - 12.0:
			p.y = _hole.position.y - m.y - 16.0
		if p.y < 12.0:
			# Tall things: beside them
			p.y = clampf(_hole.get_center().y - m.y * 0.5, 12.0, maxf(12.0, size.y - m.y - 12.0))
			p.x = _hole.end.x + 16.0 if _hole.end.x + m.x + 28.0 < size.x else _hole.position.x - m.x - 16.0
	_card.position = p.clamp(Vector2(12, 12), (size - m - Vector2(12, 12)).max(Vector2(12, 12))).round()
	queue_redraw()


func _draw() -> void:
	var dark := Color(0, 0, 0, 0.5)
	if not _hole.has_area():
		draw_rect(Rect2(Vector2.ZERO, size), dark)
		return
	var h := _hole.intersection(Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(0, 0, size.x, h.position.y), dark)
	draw_rect(Rect2(0, h.end.y, size.x, size.y - h.end.y), dark)
	draw_rect(Rect2(0, h.position.y, h.position.x, h.size.y), dark)
	draw_rect(Rect2(h.end.x, h.position.y, size.x - h.end.x, h.size.y), dark)
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.draw_center = false
	sb.border_color = _acc
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	draw_style_box(sb, h.grow(2.0))


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_show(_at + 1)
	accept_event()


func _unhandled_key_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed:
		match ev.keycode:
			KEY_ESCAPE: finish()
			KEY_RIGHT, KEY_ENTER, KEY_SPACE: _show(_at + 1)
			KEY_LEFT: _show(_at - 1)
		get_viewport().set_input_as_handled()

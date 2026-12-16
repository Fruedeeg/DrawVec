class_name RichNoteTextEditor
extends Control

signal content_changed
signal selection_changed
signal commit_requested

var target: NoteText = null
var view_zoom: float = 1.0
var pad := Vector2(6.0, 4.0)
var paper_color := Color(0.98, 0.97, 0.94)

var sel_anchor: int = 0
var sel_caret: int = 0
var typing_style: Dictionary = {}

var _dragging := false
var _caret_visible := true
var _blink_timer: Timer


func _ready() -> void:
	focus_mode = Control.FOCUS_CLICK
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_IBEAM
	clip_contents = false

	_blink_timer = Timer.new()
	_blink_timer.wait_time = 0.5
	_blink_timer.one_shot = false
	_blink_timer.timeout.connect(_on_blink_timeout)
	add_child(_blink_timer)

	focus_entered.connect(_on_focus_changed)
	focus_exited.connect(_on_focus_changed)


func _on_blink_timeout() -> void:
	_caret_visible = not _caret_visible
	queue_redraw()


func _on_focus_changed() -> void:
	_caret_visible = has_focus()
	queue_redraw()


func _reset_blink() -> void:
	_caret_visible = true
	if _blink_timer != null:
		_blink_timer.start()


func show_virtual_keyboard() -> void:
	if target == null or not visible:
		return
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		var r := get_selection_range()
		DisplayServer.virtual_keyboard_show(
			target.text,
			get_global_rect(),
			DisplayServer.KEYBOARD_TYPE_MULTILINE,
			-1,
			r.x,
			r.y
		)


func hide_virtual_keyboard() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()


func begin_edit(item: NoteText, z: float) -> void:
	target = item
	view_zoom = maxf(0.05, z)
	var end_idx := target.text.length()
	sel_anchor = end_idx
	sel_caret = end_idx
	typing_style = target.get_style_at(maxi(0, end_idx - 1))
	visible = true
	_dragging = false
	_reset_blink()
	grab_focus()
	call_deferred("show_virtual_keyboard")
	queue_redraw()


func end_edit() -> void:
	hide_virtual_keyboard()
	visible = false
	_dragging = false
	if _blink_timer != null:
		_blink_timer.stop()
	if has_focus():
		release_focus()
	target = null
	queue_redraw()


func has_text_selection() -> bool:
	return sel_anchor != sel_caret


func get_selection_range() -> Vector2i:
	return Vector2i(mini(sel_anchor, sel_caret), maxi(sel_anchor, sel_caret))


func get_active_style() -> Dictionary:
	if target == null:
		return typing_style
	if has_text_selection():
		var r := get_selection_range()
		return target.get_range_format_state(r.x, r.y)
	if not typing_style.is_empty():
		return typing_style
	return target.get_style_at(maxi(0, sel_caret - 1))


func _sync_typing_style_from_caret() -> void:
	if target == null:
		return
	if has_text_selection():
		var r := get_selection_range()
		typing_style = target.get_range_format_state(r.x, r.y)
	else:
		typing_style = target.get_style_at(maxi(0, sel_caret - 1))


func toggle_format(key: String) -> void:
	if target == null:
		return
	if has_text_selection():
		var r := get_selection_range()
		var st := target.get_range_format_state(r.x, r.y)
		var next_val := not bool(st.get(key, false))
		target.apply_format_to_range(r.x, r.y, {key: next_val})
		typing_style[key] = next_val
	elif target.text.is_empty():
		typing_style[key] = not bool(typing_style.get(key, false))
	else:
		var st := target.get_range_format_state(0, target.text.length())
		var next_val := not bool(st.get(key, false))
		target.apply_format_to_range(0, target.text.length(), {key: next_val})
		typing_style[key] = next_val
	_reset_blink()
	content_changed.emit()
	selection_changed.emit()
	queue_redraw()


func apply_color(col: Color) -> void:
	if target == null:
		return
	if has_text_selection():
		var r := get_selection_range()
		target.apply_format_to_range(r.x, r.y, {"color": col})
		typing_style["color"] = col
	else:
		target.color = col
		if not target.text.is_empty():
			target.apply_format_to_range(0, target.text.length(), {"color": col})
		typing_style["color"] = col
	_reset_blink()
	content_changed.emit()
	selection_changed.emit()
	queue_redraw()


func apply_font_size(new_size: float) -> void:
	if target == null:
		return
	var clamped := clampf(new_size, 4.0, 400.0)
	if has_text_selection():
		var r := get_selection_range()
		target.apply_format_to_range(r.x, r.y, {"size": clamped})
		typing_style["size"] = clamped
	else:
		target.font_size = clamped
		if not target.text.is_empty():
			target.apply_format_to_range(0, target.text.length(), {"size": clamped})
		else:
			target.recalculate_size()
		typing_style["size"] = clamped
	_reset_blink()
	content_changed.emit()
	selection_changed.emit()
	queue_redraw()


func get_preferred_screen_size(canvas_size: Vector2) -> Vector2:
	if target == null:
		return Vector2(120.0, 36.0)
	var base_w: float = target.size.x * view_zoom + pad.x * 2.0
	var base_h: float = target.size.y * view_zoom + pad.y * 2.0
	var min_w := maxf(80.0, target.font_size * view_zoom * 2.0 + pad.x * 2.0) if target.max_width <= 0.0 else base_w
	var w := clampf(maxf(base_w + 10.0, min_w), 48.0, maxf(120.0, canvas_size.x - 16.0))
	var h := clampf(base_h + 4.0, 28.0, maxf(48.0, canvas_size.y - 16.0))
	return Vector2(w, h)


func _local_to_world(local_pos: Vector2) -> Vector2:
	return (local_pos - pad) / maxf(0.05, view_zoom)


func _is_word_char(ch: String) -> bool:
	if ch.is_empty():
		return false
	var c := ch.unicode_at(0)
	return (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95 or c >= 128


func _word_bounds_at(idx: int) -> Vector2i:
	var txt := target.text
	var n := txt.length()
	if n == 0:
		return Vector2i(0, 0)
	var i := clampi(idx, 0, n - 1)
	if not _is_word_char(txt[i]) and i > 0 and _is_word_char(txt[i - 1]):
		i -= 1
	var is_w := _is_word_char(txt[i])
	var a := i
	while a > 0 and _is_word_char(txt[a - 1]) == is_w and txt[a - 1] != "\n":
		a -= 1
	var b := i + 1
	while b < n and _is_word_char(txt[b]) == is_w and txt[b] != "\n":
		b += 1
	return Vector2i(a, b)


func _prev_word_idx(idx: int) -> int:
	var txt := target.text
	var i := clampi(idx, 0, txt.length())
	while i > 0 and not _is_word_char(txt[i - 1]):
		i -= 1
	while i > 0 and _is_word_char(txt[i - 1]):
		i -= 1
	return i


func _next_word_idx(idx: int) -> int:
	var txt := target.text
	var n := txt.length()
	var i := clampi(idx, 0, n)
	while i < n and _is_word_char(txt[i]):
		i += 1
	while i < n and not _is_word_char(txt[i]):
		i += 1
	return i


func _move_caret(new_idx: int, keep_anchor: bool) -> void:
	sel_caret = clampi(new_idx, 0, target.text.length())
	if not keep_anchor:
		sel_anchor = sel_caret
	_sync_typing_style_from_caret()
	_reset_blink()
	selection_changed.emit()
	queue_redraw()


func _insert_text(s: String) -> void:
	if target == null or s.is_empty():
		return
	var r := get_selection_range()
	var style := typing_style if not typing_style.is_empty() else target.get_style_at(maxi(0, r.x - 1))
	target.replace_text_range(r.x, r.y, s, style)
	sel_caret = r.x + s.length()
	sel_anchor = sel_caret
	_reset_blink()
	content_changed.emit()
	selection_changed.emit()
	queue_redraw()


func _delete_range(a: int, b: int) -> void:
	if target == null or a >= b:
		return
	var style := typing_style if not typing_style.is_empty() else target.get_style_at(a)
	target.replace_text_range(a, b, "", style)
	sel_caret = a
	sel_anchor = a
	_sync_typing_style_from_caret()
	_reset_blink()
	content_changed.emit()
	selection_changed.emit()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if target == null or not visible:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				grab_focus()
				var idx := target.get_char_index_at_local_point(_local_to_world(mb.position))
				if mb.double_click:
					var wb := _word_bounds_at(idx)
					sel_anchor = wb.x
					sel_caret = wb.y
					_dragging = false
					_sync_typing_style_from_caret()
				elif mb.shift_pressed:
					sel_caret = idx
					_dragging = true
				else:
					sel_anchor = idx
					sel_caret = idx
					_dragging = true
					_sync_typing_style_from_caret()
				_reset_blink()
				selection_changed.emit()
				queue_redraw()
				show_virtual_keyboard()
			else:
				_dragging = false
			accept_event()
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			grab_focus()
			var idx := target.get_char_index_at_local_point(_local_to_world(st.position))
			sel_anchor = idx
			sel_caret = idx
			_dragging = false
			_sync_typing_style_from_caret()
			_reset_blink()
			selection_changed.emit()
			queue_redraw()
			show_virtual_keyboard()
		else:
			_dragging = false
		accept_event()
		return

	if event is InputEventMouseMotion:
		if _dragging:
			var mm := event as InputEventMouseMotion
			var idx := target.get_char_index_at_local_point(_local_to_world(mm.position))
			if idx != sel_caret:
				sel_caret = idx
				_reset_blink()
				selection_changed.emit()
				queue_redraw()
			accept_event()
		return

	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed:
			return

		if k.keycode == KEY_ESCAPE:
			commit_requested.emit()
			accept_event()
			return

		if (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER) and k.is_command_or_control_pressed():
			commit_requested.emit()
			accept_event()
			return

		if k.is_command_or_control_pressed():
			match k.keycode:
				KEY_B:
					toggle_format("bold")
					accept_event()
					return
				KEY_I:
					toggle_format("italic")
					accept_event()
					return
				KEY_U:
					toggle_format("underline")
					accept_event()
					return
				KEY_A:
					sel_anchor = 0
					sel_caret = target.text.length()
					_sync_typing_style_from_caret()
					_reset_blink()
					selection_changed.emit()
					queue_redraw()
					accept_event()
					return
				KEY_C:
					if has_text_selection():
						var r := get_selection_range()
						DisplayServer.clipboard_set(target.text.substr(r.x, r.y - r.x))
					accept_event()
					return
				KEY_X:
					if has_text_selection():
						var r := get_selection_range()
						DisplayServer.clipboard_set(target.text.substr(r.x, r.y - r.x))
						_delete_range(r.x, r.y)
					accept_event()
					return
				KEY_V:
					var clip := DisplayServer.clipboard_get()
					if not clip.is_empty():
						_insert_text(clip.replace("\r\n", "\n").replace("\r", "\n"))
					accept_event()
					return

		match k.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				_insert_text("\n")
				accept_event()
				return
			KEY_BACKSPACE:
				if has_text_selection():
					var r := get_selection_range()
					_delete_range(r.x, r.y)
				elif sel_caret > 0:
					var prev := _prev_word_idx(sel_caret) if k.is_command_or_control_pressed() else (sel_caret - 1)
					_delete_range(prev, sel_caret)
				accept_event()
				return
			KEY_DELETE:
				if has_text_selection():
					var r := get_selection_range()
					_delete_range(r.x, r.y)
				elif sel_caret < target.text.length():
					var nxt := _next_word_idx(sel_caret) if k.is_command_or_control_pressed() else (sel_caret + 1)
					_delete_range(sel_caret, nxt)
				accept_event()
				return
			KEY_LEFT:
				if has_text_selection() and not k.shift_pressed and not k.is_command_or_control_pressed():
					_move_caret(get_selection_range().x, false)
				else:
					var dst := _prev_word_idx(sel_caret) if k.is_command_or_control_pressed() else (sel_caret - 1)
					_move_caret(dst, k.shift_pressed)
				accept_event()
				return
			KEY_RIGHT:
				if has_text_selection() and not k.shift_pressed and not k.is_command_or_control_pressed():
					_move_caret(get_selection_range().y, false)
				else:
					var dst := _next_word_idx(sel_caret) if k.is_command_or_control_pressed() else (sel_caret + 1)
					_move_caret(dst, k.shift_pressed)
				accept_event()
				return
			KEY_HOME:
				var li := target.get_line_index_for_char(sel_caret)
				var line_start: int = int(target.layout_lines[li]["char_start"]) if not target.layout_lines.is_empty() else 0
				_move_caret(0 if k.is_command_or_control_pressed() else line_start, k.shift_pressed)
				accept_event()
				return
			KEY_END:
				var li := target.get_line_index_for_char(sel_caret)
				var line_end: int = int(target.layout_lines[li]["char_end"]) if not target.layout_lines.is_empty() else target.text.length()
				_move_caret(target.text.length() if k.is_command_or_control_pressed() else line_end, k.shift_pressed)
				accept_event()
				return
			KEY_UP:
				var li := target.get_line_index_for_char(sel_caret)
				if li > 0:
					var cur_line: Dictionary = target.layout_lines[li]
					var cur_x := target.get_char_x_in_line(cur_line, sel_caret)
					var prev_line: Dictionary = target.layout_lines[li - 1]
					var mid_y := float(prev_line["y"]) + float(prev_line["height"]) * 0.5
					_move_caret(target.get_char_index_at_local_point(Vector2(cur_x, mid_y)), k.shift_pressed)
				else:
					_move_caret(0, k.shift_pressed)
				accept_event()
				return
			KEY_DOWN:
				var li := target.get_line_index_for_char(sel_caret)
				if li + 1 < target.layout_lines.size():
					var cur_line: Dictionary = target.layout_lines[li]
					var cur_x := target.get_char_x_in_line(cur_line, sel_caret)
					var next_line: Dictionary = target.layout_lines[li + 1]
					var mid_y := float(next_line["y"]) + float(next_line["height"]) * 0.5
					_move_caret(target.get_char_index_at_local_point(Vector2(cur_x, mid_y)), k.shift_pressed)
				else:
					_move_caret(target.text.length(), k.shift_pressed)
				accept_event()
				return

		if k.unicode == 10 or k.unicode == 13:
			_insert_text("\n")
			accept_event()
			return
		if k.unicode == 8:
			if has_text_selection():
				var r := get_selection_range()
				_delete_range(r.x, r.y)
			elif sel_caret > 0:
				_delete_range(sel_caret - 1, sel_caret)
			accept_event()
			return

		if k.unicode >= 32 and not k.is_command_or_control_pressed():
			_insert_text(String.chr(k.unicode))
			accept_event()


func _draw() -> void:
	if target == null or not visible:
		return

	# Transparent background + subtle blue editing border
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.2, 0.5, 0.95, 0.85), false, 1.5)

	if target.layout_lines.is_empty():
		target.recalculate_size()

	# Draw selection highlight rectangles (stays visible even when toolbar/popup sliders have focus)
	if has_text_selection():
		var r := get_selection_range()
		var sel_col := Color(0.2, 0.5, 0.95, 0.30)
		for vline in target.layout_lines:
			var l0: int = vline["char_start"]
			var l1: int = vline["char_end"]
			if r.y <= l0 or r.x > l1:
				continue
			if r.x == l1 and l0 < l1:
				continue
			var a := maxi(r.x, l0)
			var b := mini(r.y, l1)
			var x0 := target.get_char_x_in_line(vline, a)
			var x1 := target.get_char_x_in_line(vline, b)
			if r.y > l1:
				x1 += maxf(4.0, target.font_size * 0.25)
			var ly := float(vline["y"])
			var lh := float(vline["height"])
			var scr_r := Rect2(
				pad + Vector2(x0, ly) * view_zoom,
				Vector2(maxf(3.0, (x1 - x0) * view_zoom), lh * view_zoom)
			)
			draw_rect(scr_r, sel_col, true)

	var base_xform := Transform2D.IDENTITY.translated(pad) * Transform2D.IDENTITY.scaled(Vector2(view_zoom, view_zoom))
	target.draw_rich(self, base_xform, Vector2.ZERO, view_zoom, Transform2D.IDENTITY)

	# Draw blinking caret
	if _caret_visible and has_focus() and not target.layout_lines.is_empty():
		var li := target.get_line_index_for_char(sel_caret)
		var vline: Dictionary = target.layout_lines[li]
		var cx := target.get_char_x_in_line(vline, sel_caret)
		var ly := float(vline["y"])
		var lh := float(vline["height"])
		var caret_x := pad.x + cx * view_zoom
		var caret_y0 := pad.y + ly * view_zoom + 1.0
		var caret_y1 := pad.y + (ly + lh) * view_zoom - 1.0
		var caret_col: Color = typing_style.get("color", target.color)
		draw_line(Vector2(caret_x, caret_y0), Vector2(caret_x, caret_y1), caret_col, 1.5, true)

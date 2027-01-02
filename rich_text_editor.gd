class_name RichNoteTextEditor
extends Control

signal content_changed
signal selection_changed
signal commit_requested

var target: NoteText = null
var view_zoom: float = 1.0
var pad := Vector2(6.0, 4.0)
var paper_color := Color(0.98, 0.97, 0.94)
var dark_mode: bool = false
var theme_enabled: bool = true
var accent_color: Color = Color(0.2, 0.5, 0.95, 1.0)
var handle_fill_color: Color = Color.WHITE
var sharp_handles: bool = false

var sel_anchor: int = 0
var sel_caret: int = 0
var typing_style: Dictionary = {}

var _dragging := false
var _caret_visible := true
var _blink_timer: Timer

var _touch_idx: int = -1
var _last_tap_msec: int = -10000
var _last_tap_pos := Vector2.ZERO
var _tap_count: int = 0
var _touch_press_pos := Vector2.ZERO
var _touch_moved := false
var _touch_word_mode := false
var _touch_word_anchor := Vector2i.ZERO
var _drag_handle_mode: int = 0   # 0: none, 1: start handle, 2: end handle

const Markdown := preload("res://markdown.gd")
static var Latex: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://latex.gd")
const Tuning := preload("res://tuning.gd")
static var MathEdit: GDScript:
	get: return load("res://math_edit.gd")

## The formula with the caret in it, and its place in the text
var math: RefCounted = null
var math_at := -1
var _math_drag := false
var _drawn_zoom := 0.0
var _zoomed_msec := -1000
var _math_new := ""                      # what was typed to start it

## Shows the Markdown itself instead of what it looks like
var as_source := false
## How wide pasted text may get before it is wrapped, in the units of the page
var widest := 0.0
static var _copied := {}                 # {"text", "runs"}: what was copied here, with its look
var _before := {}                        # how it was before typing turned into something else


# ---------------------------------------------------------------- Undo while typing

var _past: Array = []                    # states before each step
var _future: Array = []
var _now := {}                           # the state after the last step
var _step_kind := ""                     # letters typed one after the other are one step
var _step_msec := 0
var _turning_back := false


func _state() -> Dictionary:
	return {"runs": target.state(), "text": target.text, "caret": sel_caret, "anchor": sel_anchor, "style": typing_style.duplicate(), "source": as_source,
		"math": {"at": math_at, "s": math.state()} if math != null else {},
		"fine": target.fine, "size": target.font_size, "color": target.color, "font": target.font_id, "width": target.max_width}


func _start_history() -> void:
	_past.clear()
	_future.clear()
	_step_kind = ""
	_now = _state()


# Called after every change.
func _record() -> void:
	if target == null or _turning_back or _now.is_empty():
		return
	var after := _state()
	var before: String = _now["text"]
	var text: String = after["text"]
	var same: bool = before == text and after["runs"] == _now["runs"] and after["source"] == _now["source"] and after["size"] == _now["size"] and after["color"] == _now["color"] and after["width"] == _now["width"]
	if same:
		return
	var kind := "other"
	if math != null and not _now["math"].is_empty() and _now["math"]["at"] == math_at and math.kind != "other":
		kind = "math " + math.kind
	var more := text.length() - before.length()
	if kind != "other":
		pass
	elif more == 1 and sel_caret > 0 and after["runs"].size() <= _now["runs"].size() + 1 and text.left(sel_caret - 1) == before.left(sel_caret - 1):
		kind = "type"
	elif more == -1:
		kind = "delete"
	var msec := Time.get_ticks_msec()
	var ch := text.substr(sel_caret - 1, 1) if kind == "type" else ""
	# A new step begins with every word and after a pause.
	var goes_on: bool = kind != "other" and kind == _step_kind and msec - _step_msec < 1500 and not (ch != " " and before.substr(sel_caret - 2, 1) in [" ", "\n"] and kind == "type")
	if not goes_on:
		_past.append(_now)
		if _past.size() > 200:
			_past.pop_front()
	_future.clear()
	_step_kind = kind
	_step_msec = msec
	_now = after


func can_undo() -> bool:
	return target != null and not _past.is_empty()


func can_redo() -> bool:
	return target != null and not _future.is_empty()


func undo() -> bool:
	if not can_undo():
		return false
	_future.append(_now)
	_go_to(_past.pop_back())
	return true


func redo() -> bool:
	if not can_redo():
		return false
	_past.append(_now)
	_go_to(_future.pop_back())
	return true


func _go_to(s: Dictionary) -> void:
	_turning_back = true
	_now = s
	math = null
	target.open_formula = {}
	_before = {}
	_step_kind = ""
	as_source = s["source"]
	target.font_size = s["size"]
	target.color = s["color"]
	target.font_id = s["font"]
	target.max_width = s["width"]
	target.fine = s["fine"]
	target.go_back_to(s["runs"])
	sel_caret = clampi(s["caret"], 0, target.text.length())
	sel_anchor = clampi(s["anchor"], 0, target.text.length())
	typing_style = (s["style"] as Dictionary).duplicate()
	if not s["math"].is_empty():
		math = MathEdit.new()
		math_at = s["math"]["at"]
		math.go_to(s["math"]["s"])
		_show_math()
	_changed_now()
	_turning_back = false


func _ready() -> void:
	content_changed.connect(_record)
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
	visibility_changed.connect(_on_focus_changed)


func _on_blink_timeout() -> void:
	if not visible or not has_focus():
		_caret_visible = false
		if _blink_timer != null:
			_blink_timer.stop()
		return
	_caret_visible = not _caret_visible
	queue_redraw()


func _on_focus_changed() -> void:
	_caret_visible = visible and has_focus()
	if _blink_timer != null:
		if _caret_visible:
			_blink_timer.start()
		else:
			_blink_timer.stop()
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
		if math != null:
			_fresh_keyboard()
			return
		DisplayServer.virtual_keyboard_show(
			target.text,
			get_global_rect(),
			DisplayServer.KEYBOARD_TYPE_MULTILINE,
			-1,
			r.x,
			r.y
		)


# In a formula the keyboard of a tablet knows nothing of what is before the caret. It would otherwise correct "words" in it.
# The digits are only there so that there is something to delete.
func _fresh_keyboard() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_show("1111", get_global_rect(), DisplayServer.KEYBOARD_TYPE_MULTILINE, -1, 4, 4)


func hide_virtual_keyboard() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()


func begin_edit(item: NoteText, z: float, caret_world_pos: Vector2 = Vector2.INF) -> void:
	target = item
	view_zoom = maxf(0.05, z)
	var start_idx := target.text.length()
	if caret_world_pos != Vector2.INF:
		start_idx = target.get_char_index_at_local_point(_spot(item, caret_world_pos))
	sel_anchor = start_idx
	sel_caret = start_idx
	typing_style = target.style_for_typing(start_idx)
	as_source = false
	math = null
	target.open_formula = {}
	_before = {}
	visible = true
	_start_history()
	if caret_world_pos != Vector2.INF and _tap_math(_spot(item, caret_world_pos), 1, false):
		_math_drag = false
	elif caret_world_pos != Vector2.INF and _tap_object(start_idx, _spot(item, caret_world_pos), false):
		content_changed.emit.call_deferred()
	_dragging = false
	_reset_touch_state()
	_reset_blink()
	grab_focus()
	call_deferred("show_virtual_keyboard")
	queue_redraw()


static func _spot(item: NoteText, world: Vector2) -> Vector2:
	if is_zero_approx(item.rotation):
		return world - item.position
	return (world - item.get_center()).rotated(-item.rotation) + item.size * 0.5


## Everything that is open for editing becomes what it stands for.
func settle() -> void:
	if target == null:
		return
	leave_math()
	if as_source:
		show_source(false)
	target.close_sources()


func end_edit() -> void:
	hide_virtual_keyboard()
	visible = false
	_dragging = false
	_reset_touch_state()
	if _blink_timer != null:
		_blink_timer.stop()
	if has_focus():
		release_focus()
	math = null
	if target != null:
		target.open_formula = {}
	target = null
	queue_redraw()


func _reset_touch_state() -> void:
	_touch_idx = -1
	_last_tap_msec = -10000
	_last_tap_pos = Vector2.ZERO
	_tap_count = 0
	_touch_press_pos = Vector2.ZERO
	_touch_moved = false
	_touch_word_mode = false
	_touch_word_anchor = Vector2i.ZERO
	_drag_handle_mode = 0
	_math_drag = false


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
	return target.style_for_typing(sel_caret)


func _sync_typing_style_from_caret() -> void:
	if target == null:
		return
	if has_text_selection():
		var r := get_selection_range()
		typing_style = target.get_range_format_state(r.x, r.y)
	else:
		_leave_sources()
		typing_style = target.style_for_typing(sel_caret)


# ---------------------------------------------------------------- Markdown and formulas

# A formula shows its source only as long as the caret is in it.
func _leave_sources() -> void:
	if not target.fine or target.next_source().x < 0:
		return
	var n := target.text.length()
	var at := target.close_sources(sel_caret, sel_caret)
	if at == sel_caret and target.text.length() == n:
		return
	sel_caret = clampi(at, 0, target.text.length())
	sel_anchor = sel_caret
	content_changed.emit.call_deferred()


func _base_style() -> Dictionary:
	var st := typing_style.duplicate() if not typing_style.is_empty() else target.style_for_typing(sel_caret)
	if st.has("hd"):
		st["size"] = target.font_size
		st["bold"] = false
	for k: String in Markdown.EXTRAS:
		st.erase(k)
	return st


func _put_runs(a: int, b: int, runs: Array) -> void:
	target.replace_with_runs(a, b, runs)
	var n := 0
	for r: Dictionary in runs:
		n += str(r["text"]).length()
	sel_caret = clampi(a + n, 0, target.text.length())
	sel_anchor = sel_caret


func _changed_now() -> void:
	_reset_blink()
	content_changed.emit()
	selection_changed.emit()
	queue_redraw()


func _remember() -> void:
	_before = {"runs": target.state(), "caret": sel_caret, "fine": target.fine}


## What was copied here comes back as it was; Markdown and formulas from elsewhere are laid out.
func paste_text(plain := false) -> void:
	if target == null:
		return
	var clip := DisplayServer.clipboard_get().replace("\r\n", "\n").replace("\r", "\n")
	if clip.is_empty():
		return
	_before = {}
	if math != null:
		if math.paste(clip):
			_math_changed()
		return
	var inside := typing_style.has("raw") or typing_style.has("cb")
	var runs: Array = []
	if not plain and not inside and not as_source:
		if _copied.get("text", "") == clip:
			runs = _copied["runs"].duplicate(true)
		elif Tuning.md_paste > 0.5 or NoteLinks.has_some(clip):
			var got := Markdown.parse(clip.strip_edges(false, true) if "\n" in clip else clip, _base_style())
			if got["styled"]:
				runs = got["runs"]
	if runs.is_empty():
		_insert_text(clip)
	else:
		var r := get_selection_range()
		target.fine = true
		# A list or a headline starts on a line of its own.
		var own := false
		for k: String in Markdown.OF_LINE:
			own = own or runs[0].has(k)
		if own and target.line_around(r.x).x < r.x:
			var nl := _base_style()
			nl["text"] = "\n"
			runs.push_front(nl)
		_put_runs(r.x, r.y, runs)
		typing_style = target.style_for_typing(sel_caret)
	fit_width()
	_changed_now()


## Long lines get a width at which they are easy to read.
func fit_width() -> void:
	var most := target.font_size * 38.0
	if widest > 0.0:
		most = maxf(minf(most, widest), target.font_size * 8.0)
	if target.max_width <= 0.0 and target.size.x > most:
		target.max_width = most
		target.recalculate_size()


func copy_text(a: int, b: int) -> void:
	var runs := target.runs_between(a, b)
	var t := target.text.substr(a, b - a)
	if target.fine and not as_source:
		t = Markdown.source(runs)
	_copied = {"text": t, "runs": runs}
	DisplayServer.clipboard_set(t)


## Between the Markdown and what it looks like
func show_source(on: bool) -> void:
	if target == null or on == as_source:
		return
	leave_math()
	_before = {}
	var st := NoteText.make_style(target.font_size, target.color, false, false, false, false, target.font_id)
	if on:
		target.close_sources()
		st["text"] = Markdown.source(target.runs_between(0, target.text.length()))
		target.set_runs([st] if st["text"] != "" else [])
	else:
		target.fine = true
		target.set_runs(Markdown.parse(target.text, st)["runs"])
	as_source = on
	sel_caret = target.text.length()
	sel_anchor = sel_caret
	typing_style = target.style_for_typing(sel_caret)
	if not on:
		fit_width()
	_changed_now()


func has_markdown() -> bool:
	for r in target.runs:
		if r.size() > 8 or r["bold"] or r["italic"] or r["strike"]:
			return true
	return false


func toggle_source() -> void:
	if target == null:
		return
	if not as_source and not has_markdown():
		# Text that was typed or pasted as it is
		as_source = true
	show_source(not as_source)


## The formula at the caret opens, the selected text becomes one, or a new one starts.
func edit_formula() -> void:
	if target == null or as_source:
		return
	_before = {}
	if math != null:
		leave_math(1)
		return
	var r := get_selection_range()
	if typing_style.has("raw"):
		_close_source()
		return
	for at: int in [r.x, r.x - 1]:
		if at >= 0 and at < target.text.length() and target._run_at(at).get("obj", "") in ["math", "table"] and r.y - r.x <= 1:
			if not _open_math(at):
				_open_source(at)
			return
	var st := _base_style()
	for k: String in Markdown.OF_LINE:
		if typing_style.has(k):
			st[k] = typing_style[k]
	var picked := target.text.substr(r.x, r.y - r.x).strip_edges()
	if picked != "" and not Markdown.OBJ in picked:
		target.fine = true
		_put_runs(r.x, r.y, [Markdown.object("math", picked.replace("\n", " "), st)])
		if _open_math(r.x):
			return
	elif Tuning.math_wysiwyg > 0.5:
		_start_math(r.x, r.y, st)
		return
	else:
		st["raw"] = "math"
		st["text"] = "$$"
		_put_runs(r.x, r.y, [st])
		sel_caret = r.x + 1
		sel_anchor = sel_caret
	typing_style = target.style_for_typing(sel_caret)
	_changed_now()


func _open_source(at: int) -> void:
	leave_math()
	at = mini(at, target.text.length() - 1)
	var r := target._run_at(at).duplicate()
	var kind: String = r["obj"]
	var t: String = r["src"]
	if kind == "math":
		t = "$$%s$$" % t if r.get("disp", false) else "$%s$" % t
	for k: String in ["obj", "src", "disp"]:
		r.erase(k)
	r["raw"] = kind
	r["text"] = t
	target.replace_with_runs(at, at + 1, [r])
	sel_caret = at + t.length() - (0 if kind == "table" else (2 if t.begins_with("$$") else 1))
	sel_anchor = sel_caret
	typing_style = target.style_for_typing(sel_caret)
	_changed_now()


# ---------------------------------------------------------------- The caret inside of a formula

func in_formula() -> bool:
	return math != null


# An empty formula in place of a part of the text
func _start_math(a: int, b: int, st: Dictionary, typed := "") -> void:
	target.fine = true
	target.replace_with_runs(a, b, [Markdown.object("math", "", st)])
	_open_math(a)
	_math_new = typed
	_math_changed()


## False when this is no formula, or one that can only be edited as LaTeX.
func _open_math(at: int) -> bool:
	if Tuning.math_wysiwyg < 0.5 or as_source or at < 0 or at >= target.text.length():
		return false
	var r := target._run_at(at)
	if r.get("obj", "") != "math":
		return false
	var m: RefCounted = MathEdit.new()
	if not m.open(str(r["src"]), bool(r.get("disp", false))):
		return false
	if math != null:
		leave_math()
	math = m
	math_at = at
	_math_new = ""
	_before = {}
	_show_math()
	_after_math()
	_fresh_keyboard()
	return true


# The caret goes from the text into the formula right beside it.
func _step_into(right: bool) -> bool:
	if has_text_selection() or not _open_math(sel_caret if right else sel_caret - 1):
		return false
	if right:
		math.at = math._snapped(0)
		math.anchor = math.at
	return true


# The page shows the formula as it is being edited.
func _show_math() -> void:
	target.open_formula = {"at": math_at, "box": math.box}
	sel_caret = math_at + 1
	sel_anchor = sel_caret
	typing_style = target.style_for_typing(sel_caret)
	target.lay_line(math_at)


func _after_math() -> void:
	_reset_blink()
	selection_changed.emit()
	queue_redraw()


# After every key
func _math_changed() -> void:
	var r := target._run_at(math_at).duplicate()
	target.open_formula = {"at": math_at, "box": math.box}
	if r["src"] != math.src or bool(r.get("disp", false)) != math.disp:
		r["src"] = math.src
		r.erase("disp")
		if math.disp:
			r["disp"] = true
		target.replace_with_runs(math_at, math_at + 1, [r])
		sel_caret = math_at + 1
		sel_anchor = sel_caret
		typing_style = target.style_for_typing(sel_caret)
	else:
		_show_math()
	_reset_blink()
	content_changed.emit()
	selection_changed.emit()
	queue_redraw()


## The formula is finished. side: 1 the caret goes behind it, -1 before it, 0 it stays where it is.
func leave_math(side := 0) -> void:
	if math == null:
		return
	var src: String = math.close()
	var at := math_at
	var typed := _math_new
	var r := target._run_at(at).duplicate()
	math = null
	target.open_formula = {}
	_math_new = ""
	_math_drag = false
	var caret := sel_caret
	if src == "":
		var back: Array = []
		if typed != "":
			var st := target.style_for_typing(at)
			st["text"] = typed
			back = [st]
		target.replace_with_runs(at, at + 1, back)
		caret = at + typed.length()
	elif src != str(r["src"]):
		r["src"] = src
		target.replace_with_runs(at, at + 1, [r])
	else:
		target.lay_line(at)
	if src != "":
		caret = at if side < 0 else at + 1
	sel_caret = clampi(caret, 0, target.text.length())
	sel_anchor = sel_caret
	typing_style = target.style_for_typing(sel_caret)
	show_virtual_keyboard()
	_changed_now()


## Puts a sign or a part where the caret is, for the buttons. | is where the caret goes.
func put_math(t: String) -> void:
	if math != null:
		math.put_or_take(t)
		_math_changed()


## size: rows and columns. A matrix that is there already gets that size, or a new one is made.
func put_table(size_: Vector2i, kind: String) -> void:
	if math == null:
		return
	if kind == "":
		math.set_table_size(size_.x, size_.y)
	else:
		math.put_table(size_.x, size_.y, kind)
	_math_changed()


## The size of what is selected in the formula, or of all of it
func resize_math(more: bool) -> void:
	if math == null:
		return
	if math.resize(more):
		_math_changed()
		return
	var r := target._run_at(math_at).duplicate()
	var k: float = MathEdit.next_size(float(r["size"]) / maxf(target.font_size, 1.0), more)
	r["size"] = clampf(target.font_size * k, 4.0, 400.0)
	target.replace_with_runs(math_at, math_at + 1, [r])
	_math_changed()


func math_do(what: String) -> void:
	if math == null:
		return
	match what:
		"resized":
			selection_changed.emit()
			return
		"left":
			if not math.move(false):
				leave_math(-1)
				return
		"right":
			if not math.move(true):
				leave_math(1)
				return
		"next":
			if not math.next():
				leave_math(1)
				return
		"up": math.climb(false)
		"down": math.climb(true)
		"back": math.back()
		"line": math.add_line()
		"enter": math.new_line()
		"column": math.add_column()
		"own_line": math.disp = not math.disp; math._read()
		"code":
			var at := math_at
			leave_math(1)
			if at < target.text.length() and target._run_at(at).get("obj", "") == "math":
				_open_source(at)
			return
		"done":
			leave_math(1)
			return
	_math_changed()


# A key while the caret is in a formula. False when the text has to deal with it.
func _math_key(k: InputEventKey) -> bool:
	var ctrl := k.is_command_or_control_pressed()
	if ctrl:
		match k.keycode:
			KEY_Z, KEY_Y, KEY_V, KEY_ENTER, KEY_KP_ENTER:
				return false
			KEY_A:
				if math.has_all() or math.is_empty():
					leave_math(1)
					return false
				math.select_all()
				_after_math()
				return true
			KEY_C, KEY_X:
				copy_math(k.keycode == KEY_X)
				return true
			KEY_LEFT, KEY_RIGHT, KEY_BACKSPACE, KEY_DELETE, KEY_HOME, KEY_END:
				pass
			_:
				# Ctrl+Alt is how some keyboards type brackets and the backslash.
				if not (k.alt_pressed and k.unicode >= 32):
					return true
	match k.keycode:
		KEY_ESCAPE:
			leave_math(1)
			return true
		KEY_ENTER, KEY_KP_ENTER:
			_math_enter(k.shift_pressed)
			return true
		KEY_TAB:
			# On to what is still empty or to the next cell, otherwise a wide space
			if k.shift_pressed:
				if math.next(true):
					_math_changed()
				else:
					leave_math(-1)
			elif math.has_next():
				math.next()
				_math_changed()
			else:
				math.put("\\quad")
				_math_changed()
			return true
		KEY_BACKSPACE:
			_math_back()
			return true
		KEY_DELETE:
			if math.forward():
				_math_changed()
			else:
				leave_math(1)
			return true
		KEY_LEFT, KEY_RIGHT:
			var on := k.keycode == KEY_RIGHT
			if ctrl or not math.move(on, k.shift_pressed):
				if k.shift_pressed:
					_grow_out(on)
				else:
					leave_math(1 if on else -1)
			else:
				_math_changed()
			return true
		KEY_UP, KEY_DOWN:
			if math.climb(k.keycode == KEY_DOWN, k.shift_pressed):
				_math_changed()
				return true
			if k.shift_pressed:
				return true
			leave_math(1)
			return false
		KEY_HOME, KEY_END:
			math.to_end(k.keycode == KEY_END, k.shift_pressed)
			_math_changed()
			return true
	if k.unicode == 8:
		_math_back()
		return true
	if k.unicode == 10 or k.unicode == 13:
		_math_enter(k.shift_pressed)
		return true
	if k.unicode >= 32:
		_math_type(String.chr(k.unicode))
		return true
	return true


# A new line, or done: on an empty last line, or with Shift.
func _math_enter(done: bool) -> void:
	if not done and math.new_line():
		_math_changed()
		_fresh_keyboard()
	else:
		leave_math(1)


func _math_type(ch: String) -> void:
	if ch == "$":
		if math.is_empty() and not math.disp:
			# $$ : a line of its own
			math.disp = true
			math._read()
			_math_new = "$$" if _math_new != "" else ""
			_math_changed()
		else:
			leave_math(1)
		return
	if ch == " " and math.wants_out():
		var was_new: bool = math.is_empty() and _math_new == ""
		leave_math(1)
		if not was_new:
			_insert_text(" ")
		return
	math.type(ch)
	_math_changed()
	_fresh_keyboard()


func _math_back() -> void:
	if math.back():
		_math_changed()
		_fresh_keyboard()
	else:
		leave_math(-1)


# Selecting beyond the formula: all of it, and on in the text
func _grow_out(right: bool) -> void:
	var at := math_at
	leave_math(1)
	if at < target.text.length() and target._run_at(at).get("obj", "") == "math":
		sel_anchor = at if right else at + 1
		sel_caret = at + 1 if right else at
	_sync_typing_style_from_caret()
	_after_math()


func copy_math(cut := false) -> void:
	var t: String = math.selected()
	if t == "":
		return
	var r := target._run_at(math_at).duplicate()
	r["src"] = t
	r.erase("disp")
	_copied = {"text": t, "runs": [r]}
	DisplayServer.clipboard_set(t)
	if cut:
		math.cut_selected()
		_math_changed()


# Where the formula stands in the text: the start of its baseline, its measure, and the room it takes
func _math_frame() -> Dictionary:
	return _frame_of(math_at)


func _frame_of(at: int) -> Dictionary:
	if target.layout_lines.is_empty():
		target.recalculate_size()
	for l: Dictionary in target.layout_lines:
		if at < int(l["char_start"]) or at > int(l["char_end"]):
			continue
		for s: Dictionary in l["segments"]:
			if s.has("box") and int(s["char_start"]) == at:
				var o := Vector2(float(s["x"]), float(l["y"]) + float(l["ascent"]))
				return {"o": o, "em": float(s["em"]), "r": Rect2(o.x, o.y - float(s["ascent"]), float(s["width"]), float(s["ascent"]) + float(s["descent"]))}
	return {}


# A tap or press in a formula. taps: two take the part, three all of it. False when it was somewhere else.
func _tap_math(spot: Vector2, taps: int, select: bool) -> bool:
	if Tuning.math_wysiwyg < 0.5 or not target.fine or as_source:
		return false
	var em := target.font_size
	if math != null:
		var f := _math_frame()
		if not f.is_empty() and (f["r"] as Rect2).grow(em * 0.3).has_point(spot):
			if taps == 2:
				math.select_part()
			elif taps >= 3:
				math.select_all()
			else:
				math.tap((spot - f["o"]) / f["em"], select)
			_math_drag = taps < 2
			_math_changed()
			return true
	for l: Dictionary in target.layout_lines:
		for s: Dictionary in l["segments"]:
			if s.get("obj", "") != "math" or math != null and int(s["char_start"]) == math_at:
				continue
			var f := _frame_of(int(s["char_start"]))
			if not (f["r"] as Rect2).grow_individual(0.0, em * 0.2, 0.0, em * 0.2).has_point(spot):
				continue
			var at := int(s["char_start"])
			if math != null:
				# An empty one goes, and what comes after it moves up.
				var n := target.text.length()
				var was := math_at
				leave_math()
				if was < at:
					at += target.text.length() - n
			if not _open_math(at):
				return false
			f = _math_frame()
			if not f.is_empty():
				math.tap((spot - f["o"]) / f["em"])
			_math_drag = true
			_after_math()
			return true
	if math != null:
		leave_math(1)
	return false


# The finger moves on: within the formula its parts are selected, beyond it the text.
func _drag_math(local_pos: Vector2) -> void:
	var f := _math_frame()
	var spot := _local_to_world(local_pos)
	if f.is_empty():
		return
	if (f["r"] as Rect2).grow(target.font_size * 0.7).has_point(spot):
		math.tap((spot - f["o"]) / f["em"], true)
		_after_math()
		return
	var at := math_at
	var idx := target.get_char_index_at_local_point(spot)
	leave_math(1)
	if at < target.text.length() and target._run_at(at).get("obj", "") == "math":
		sel_anchor = at if idx > at else at + 1
		sel_caret = maxi(idx, at + 1) if idx > at else idx
	_math_drag = false
	_dragging = true
	_drag_handle_mode = 0
	_touch_word_mode = false
	_sync_typing_style_from_caret()
	_after_math()


func _draw_math(xform: Transform2D) -> void:
	var f := _math_frame()
	if f.is_empty():
		return
	var em: float = float(f["em"]) * view_zoom
	var o: Vector2 = xform * (f["o"] as Vector2)
	var put := func(r: Rect2) -> Rect2: return Rect2(o + r.position * em, r.size * em)
	var b: RefCounted = math.box
	draw_rect(put.call(Rect2(-0.08, -maxf(b.h, 0.7) - 0.08, b.w + 0.16, maxf(b.h, 0.7) + maxf(b.d, 0.2) + 0.16)), _get_accent(0.07))
	var sel: Rect2 = math.selected_rect()
	if sel.has_area():
		draw_rect(put.call(sel), _get_accent(0.30))
	else:
		var part: Rect2 = math.part()
		if part.has_area():
			draw_rect(put.call(part.grow(0.03)), _get_accent(0.13))
	for g: Rect2 in math.gaps():
		draw_rect(put.call(g), _get_accent(0.5), false, 1.2)
	if _caret_visible and has_focus():
		var c: Array = math.caret()
		var at := o + Vector2(c[0], c[1]) * em
		draw_line(at + Vector2(0.0, 0.24 * em * c[2]), at - Vector2(0.0, 0.76 * em * c[2]), _get_accent(0.98), 1.8, true)


func _close_source() -> void:
	var spot := _source_here()
	if spot.x < 0:
		return
	sel_caret = target.close_sources(-1, spot.y)
	sel_anchor = sel_caret
	typing_style = target.style_for_typing(sel_caret)
	_changed_now()


func _source_here() -> Vector2i:
	var spot := target.next_source()
	while spot.x >= 0 and not (sel_caret >= spot.x and sel_caret <= spot.y):
		spot = target.next_source(spot.y)
	return spot


# Two taps open a formula or table, one is enough for a check box.
func _tap_object(idx: int, at: Vector2, twice: bool) -> bool:
	if not target.fine:
		return false
	for l in target.layout_lines:
		if at.y < float(l["y"]) or at.y > float(l["y"]) + float(l["height"]):
			continue
		for s: Dictionary in l["segments"]:
			if not s.has("obj") or at.x < float(s["x"]) or at.x > float(s["x"]) + float(s["width"]):
				continue
			var i := int(s["char_start"])
			if s["obj"] == "check":
				var r := target._run_at(i).duplicate()
				r["src"] = "" if r["src"] == "x" else "x"
				target.replace_with_runs(i, i + 1, [r])
				_changed_now()
				return true
			if twice and s["obj"] in ["math", "table"]:
				_open_source(i)
				return true
	return false


func link_here() -> String:
	if target == null or not target.fine:
		return ""
	for at: int in [sel_caret - 1, sel_caret]:
		if at >= 0 and at < target.text.length() and target._run_at(at).has("link"):
			return str(target._run_at(at)["link"])
	return ""


signal wants_note                        # [[ was typed
signal note_link(url: String)

const NoteLinks := preload("res://note_links.gd")


## Puts a link in the place of the [[ that was just typed.
func put_note_link(folder: String, title: String) -> void:
	if target == null:
		return
	var to := sel_caret
	var from := to
	if to >= 2 and target.text.substr(to - 2, 2) == "[[":
		from = to - 2
	_remember()
	target.fine = true
	var st := typing_style.duplicate()
	for k: String in Markdown.EXTRAS:
		if k != "in" and k != "qt":
			st.erase(k)
	var r := st.duplicate()
	r["text"] = title
	r["link"] = NoteLinks.address(folder, title)
	r["underline"] = true
	_put_runs(from, to, [r])
	typing_style = st
	_changed_now()


# Typed Markdown takes effect as soon as it is complete. Backspace brings back what was typed.
func _live(ch: String) -> void:
	if ch == "[" and not as_source and not typing_style.has("raw") and not typing_style.has("cb") and sel_caret >= 2 and target.text.substr(sel_caret - 2, 2) == "[[":
		wants_note.emit()
		return
	if Tuning.md_type < 0.5 or as_source or not ch in " $*_~`" or typing_style.has("raw") or typing_style.has("cb"):
		return
	var line := target.line_around(sel_caret)
	var t := target.text.substr(line.x, sel_caret - line.x)
	if ch == "$" and Tuning.math_wysiwyg > 0.5 and t.ends_with("$") and (t.length() == 1 or t[-2] in " \t([{„\"'-–:;,/"):
		var st := _base_style()
		for k: String in Markdown.OF_LINE:
			if typing_style.has(k):
				st[k] = typing_style[k]
		_start_math(sel_caret - 1, sel_caret, st, "$")
		return
	if ch == " ":
		_live_line(line.x, t)
		return
	# In a list its sign doesn't count.
	var off := t.find("\t") + 1 if typing_style.has("in") else 0
	for i in range(off, t.length() - 1):
		if t[i] != ch or i > 0 and t[i - 1] == ch or i > 0 and t[i - 1] == "\\":
			continue
		if ch == "$":
			var e := Markdown.formula_end(t, i)
			var two := t.substr(i, 2) == "$$"
			if e < 0 or e + (2 if two else 1) != t.length():
				continue
			_remember()
			target.fine = true
			var n := 2 if two else 1
			var alone := two and t.left(i).strip_edges() == "" and target.text.substr(sel_caret, line.y - sel_caret).strip_edges() == ""
			_put_runs(line.x + i, sel_caret, [Markdown.object("math", t.substr(i + n, e - i - n).strip_edges(), typing_style, alone)])
			_after_live()
			return
		var got := Markdown.span(t, i)
		if got.is_empty():
			continue
		_remember()
		target.fine = true
		var n: int = got["n"]
		var runs := target.runs_between(line.x + i + n, sel_caret - n)
		for r: Dictionary in runs:
			for k: String in got["set"]:
				r[k] = got["set"][k]
			if ch == "`":
				r["size"] = float(r["size"]) * 0.92
		var st := typing_style.duplicate()
		_put_runs(line.x + i, sel_caret, runs)
		typing_style = st
		_changed_now()
		return


func _live_line(from: int, t: String) -> void:
	var sign := t.strip_edges()
	var st := target.style_for_typing(from)
	if typing_style.has("in"):
		if t.begins_with("•\t") and sign.substr(2) in ["[]", "[ ]", "[x]", "[X]"]:
			_remember()
			var box := _base_style()
			var tab := box.duplicate()
			tab["text"] = "\t"
			box = Markdown.object("check", "x" if "x" in sign.to_lower() else "", box)
			box["in"] = typing_style["in"]
			_put_runs(from, sel_caret, [box, tab])
			_after_live()
		return
	if typing_style.has("hd"):
		return
	var change := {}
	var mark := ""
	if sign in ["#", "##", "###", "####", "#####", "######"]:
		change = {"hd": sign.length(), "bold": true, "size": target.font_size * float(Markdown.HEADS[sign.length()])}
	elif sign == ">":
		change = {"qt": 1}
	elif sign in ["-", "*", "+"]:
		change = {"in": Markdown.STEP}
		mark = "•\t"
	elif sign.length() <= 4 and sign.length() >= 2 and sign.left(-1).is_valid_int() and sign[-1] in ".)" and t.length() == sign.length() + 1:
		change = {"in": Markdown.STEP}
		mark = sign + "\t"
	if change.is_empty() or t != sign + " ":
		return
	_remember()
	target.fine = true
	if mark != "":
		var r := _base_style()
		r["text"] = mark
		_put_runs(from, sel_caret, [r])
	else:
		_put_runs(from, sel_caret, [])
	if from < target.text.length():
		target.set_line(from, change)
	st = _base_style()
	for k: String in change:
		st[k] = change[k]
	typing_style = st
	_changed_now()


func _after_live() -> void:
	typing_style = target.style_for_typing(sel_caret)
	_changed_now()


# Back to what was typed. True when there was something to bring back.
func _back_to_typed(b: Dictionary) -> bool:
	if b.is_empty():
		return false
	target.fine = b["fine"]
	target.go_back_to(b["runs"])
	sel_caret = b["caret"]
	sel_anchor = sel_caret
	typing_style = target.style_for_typing(sel_caret)
	_changed_now()
	return true


# Enter goes on with a list, ends a headline and closes a formula. True when that was all.
func _enter(shift: bool) -> bool:
	if not target.fine and Tuning.md_type < 0.5 or as_source or has_text_selection():
		return false
	if typing_style.has("raw"):
		if shift or typing_style["raw"] == "table":
			return false
		_close_source()
		return true
	var line := target.line_around(sel_caret)
	var t := target.text.substr(line.x, line.y - line.x)
	var bare := t.strip_edges()
	if sel_caret == line.y and not typing_style.has("cb") and Tuning.md_type > 0.5:
		if bare.begins_with("```") and not "`" in bare.substr(3):
			_remember()
			target.fine = true
			_put_runs(line.x, line.y, [])
			var st := _base_style()
			st["cb"] = true
			st["font"] = Markdown.CODE_FONT
			st["size"] = target.font_size * 0.92
			typing_style = st
			_changed_now()
			return true
		if bare in ["---", "***", "___"]:
			_remember()
			target.fine = true
			var nl := _base_style()
			nl["text"] = "\n"
			_put_runs(line.x, line.y, [Markdown.object("hr", "---", _base_style()), nl])
			_after_live()
			return true
	if shift:
		return false
	if typing_style.has("cb"):
		# An empty line at the end leaves the code.
		if t == "" and line.x > 0:
			typing_style = _base_style()
			typing_style["font"] = target.font_id
			typing_style["size"] = target.font_size
			if line.x < target.text.length():
				target.set_line(line.x, {"cb": null, "in": null})
			_changed_now()
			return true
		return false
	if typing_style.has("in"):
		var tab := t.find("\t")
		if tab < 0:
			return false
		if t.substr(tab + 1).strip_edges() == "":
			_end_line_kind(line)
			return true
		if sel_caret <= line.x + tab:
			return false
		var mark := t.left(tab)
		var st := _base_style()
		st["in"] = typing_style["in"]
		if typing_style.has("qt"):
			st["qt"] = typing_style["qt"]
		var nl := st.duplicate()
		nl["text"] = "\n"
		var next := st.duplicate()
		var runs: Array = [nl]
		if mark == Markdown.OBJ:
			runs.append(Markdown.object("check", "", st))
			next["text"] = "\t"
		else:
			if mark.left(-1).is_valid_int():
				mark = str(int(mark.left(-1)) + 1) + mark[-1]
			next["text"] = mark + "\t"
		runs.append(next)
		_put_runs(sel_caret, sel_caret, runs)
		typing_style = st
		_changed_now()
		return true
	if typing_style.has("qt") and bare == "":
		_end_line_kind(line)
		return true
	if typing_style.has("hd") and sel_caret == line.y:
		_insert_text("\n")
		typing_style = _base_style()
		return true
	return false


# The line becomes ordinary text again.
func _end_line_kind(line: Vector2i) -> void:
	var tab := target.text.substr(line.x, line.y - line.x).find("\t") + 1 if typing_style.has("in") else 0
	if tab > 0:
		_put_runs(line.x, line.x + tab, [])
	var change := {"in": null, "qt": null, "hd": null}
	if typing_style.has("hd"):
		change["size"] = target.font_size
		change["bold"] = false
	if line.x < target.text.length():
		target.set_line(line.x, change)
	sel_caret = line.x
	sel_anchor = line.x
	typing_style = _base_style()
	_changed_now()


# Backspace at the start of a list item, quote or headline takes that away first.
func _unline() -> bool:
	if not target.fine or has_text_selection():
		return false
	var line := target.line_around(sel_caret)
	var tab := target.text.substr(line.x, line.y - line.x).find("\t") + 1 if typing_style.has("in") else 0
	if sel_caret != line.x + tab or not (typing_style.has("in") or typing_style.has("qt") or typing_style.has("hd")):
		return false
	_end_line_kind(line)
	return true


# Tab moves a list item in, with Shift out.
func _shift_item(out: bool) -> bool:
	if not typing_style.has("in"):
		return false
	var to := clampf(float(typing_style["in"]) + (-Markdown.STEP if out else Markdown.STEP), Markdown.STEP, Markdown.STEP * 8.0)
	target.set_line(sel_caret, {"in": to})
	var line := target.line_around(sel_caret)
	var level := roundi(to / Markdown.STEP) - 1
	if target.text.substr(line.x, 1) in Markdown.BULLETS:
		var r := target._run_at(line.x).duplicate()
		r["text"] = Markdown.BULLETS[level % Markdown.BULLETS.size()]
		target.replace_with_runs(line.x, line.x + 1, [r])
	typing_style["in"] = to
	_changed_now()
	return true


# A tab in the text. Shift takes the one before the caret away.
func _tab(back: bool) -> void:
	if back:
		if not has_text_selection() and sel_caret > 0 and target.text[sel_caret - 1] == "\t":
			_delete_range(sel_caret - 1, sel_caret)
		return
	if not as_source and not typing_style.has("raw"):
		target.fine = true               # only these lines know where tabs end
		target.lay_all()
	_insert_text("\t")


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
	if math != null:
		# What is selected in the formula, or all of it. The color of the text itself needs no word of its own.
		var own: Color = target._run_at(math_at)["color"]
		if not math.color(null if col.is_equal_approx(own) else col):
			var r := target._run_at(math_at).duplicate()
			r["color"] = col
			target.replace_with_runs(math_at, math_at + 1, [r])
		_math_changed()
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
		if not target.text.is_empty():
			target.apply_format_to_range(0, target.text.length(), {"size": clamped})
		else:
			target.font_size = clamped
			target.recalculate_size()
		typing_style["size"] = clamped
	_reset_blink()
	content_changed.emit()
	selection_changed.emit()
	queue_redraw()


func apply_font(f_id: String) -> void:
	if target == null:
		return
	if has_text_selection():
		var r := get_selection_range()
		target.apply_format_to_range(r.x, r.y, {"font": f_id})
		typing_style["font"] = f_id
	else:
		target.font_id = f_id
		if not target.text.is_empty():
			target.apply_format_to_range(0, target.text.length(), {"font": f_id})
		else:
			target.recalculate_size()
		typing_style["font"] = f_id
	_reset_blink()
	content_changed.emit()
	selection_changed.emit()
	queue_redraw()


func clear_formatting() -> void:
	if target == null:
		return
	var clr := {"bold": false, "italic": false, "underline": false, "strike": false, "font": ""}
	if target.fine:
		for k: String in ["code", "link", "hd", "cb", "qt"]:
			clr[k] = null
	if has_text_selection():
		var r := get_selection_range()
		target.apply_format_to_range(r.x, r.y, clr)
	else:
		target.font_id = ""
		if not target.text.is_empty():
			target.apply_format_to_range(0, target.text.length(), clr)
	for k in clr.keys():
		if clr[k] == null:
			typing_style.erase(k)
		else:
			typing_style[k] = clr[k]
	_reset_blink()
	content_changed.emit()
	selection_changed.emit()
	queue_redraw()


func select_all_text() -> void:
	if target == null:
		return
	leave_math()
	sel_anchor = 0
	sel_caret = target.text.length()
	_sync_typing_style_from_caret()
	_reset_blink()
	selection_changed.emit()
	queue_redraw()


func paste_clipboard_text() -> void:
	paste_text()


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


func _line_bounds_at(idx: int) -> Vector2i:
	if target == null:
		return Vector2i.ZERO
	if target.layout_lines.is_empty():
		target.recalculate_size()
	if target.layout_lines.is_empty():
		return Vector2i(0, target.text.length())
	var li := target.get_line_index_for_char(idx)
	var vline: Dictionary = target.layout_lines[li]
	return Vector2i(int(vline["char_start"]), int(vline["char_end"]))


func _get_selection_handle_positions() -> Dictionary:
	if math != null:
		var box: Rect2 = math.selected_rect()
		var f := _math_frame()
		if not box.has_area() or f.is_empty():
			return {}
		var a: Vector2 = pad + ((f["o"] as Vector2) + box.position * float(f["em"])) * view_zoom
		var z: Vector2 = pad + ((f["o"] as Vector2) + box.end * float(f["em"])) * view_zoom
		return {"start_top": a, "start_bot": Vector2(a.x, z.y), "end_top": Vector2(z.x, a.y), "end_bot": z, "start_knob": Vector2(a.x, a.y - 5.0), "end_knob": Vector2(z.x, z.y + 5.0)}
	if target == null or not has_text_selection():
		return {}
	if target.layout_lines.is_empty():
		target.recalculate_size()
	if target.layout_lines.is_empty():
		return {}
	var r := get_selection_range()
	var li0 := target.get_line_index_for_char(r.x)
	var li1 := target.get_line_index_for_char(r.y)
	var line0: Dictionary = target.layout_lines[li0]
	var line1: Dictionary = target.layout_lines[li1]
	var sx := pad.x + target.get_char_x_in_line(line0, r.x) * view_zoom
	var sy0 := pad.y + float(line0["y"]) * view_zoom
	var sy1 := pad.y + (float(line0["y"]) + float(line0["height"])) * view_zoom
	var ex := pad.x + target.get_char_x_in_line(line1, r.y) * view_zoom
	var ey0 := pad.y + float(line1["y"]) * view_zoom
	var ey1 := pad.y + (float(line1["y"]) + float(line1["height"])) * view_zoom
	return {
		"start_top": Vector2(sx, sy0),
		"start_bot": Vector2(sx, sy1),
		"end_top": Vector2(ex, ey0),
		"end_bot": Vector2(ex, ey1),
		"start_knob": Vector2(sx, maxf(3.0, sy0 - 3.5)),
		"end_knob": Vector2(ex, minf(size.y - 3.0, ey1 + 3.5))
	}


func _hit_selection_handle(local_pos: Vector2, radius: float = 18.0) -> int:
	var h := _get_selection_handle_positions()
	if h.is_empty():
		return 0
	var d_start := local_pos.distance_to(h["start_knob"])
	var d_end := local_pos.distance_to(h["end_knob"])
	if d_start <= radius and d_start <= d_end:
		return 1
	if d_end <= radius:
		return 2
	return 0


# One end of what is selected in a formula is taken.
func _grab_math(end: int) -> void:
	var s: Array = math.selection()
	if s.is_empty():
		return
	math.anchor = s[4] if end == 1 else s[3]
	math.at = s[3] if end == 1 else s[4]
	_drag_handle_mode = end
	_math_drag = true
	_dragging = true
	_touch_word_mode = false


func _update_drag_selection_at(local_pos: Vector2) -> void:
	if target == null:
		return
	if math != null:
		if _math_drag:
			_drag_math(local_pos)
		return
	var idx := target.get_char_index_at_local_point(_local_to_world(local_pos))
	var changed := false
	if _drag_handle_mode == 1 or _drag_handle_mode == 2:
		if idx != sel_caret:
			sel_caret = idx
			changed = true
	elif _touch_word_mode:
		var wb := _word_bounds_at(idx)
		var next_anchor: int
		var next_caret: int
		if idx < _touch_word_anchor.x:
			next_anchor = _touch_word_anchor.y
			next_caret = wb.x
		else:
			next_anchor = _touch_word_anchor.x
			next_caret = maxi(_touch_word_anchor.y, wb.y)
		if next_anchor != sel_anchor or next_caret != sel_caret:
			sel_anchor = next_anchor
			sel_caret = next_caret
			changed = true
	else:
		if idx != sel_caret:
			sel_caret = idx
			changed = true

	if changed:
		_sync_typing_style_from_caret()
		_reset_blink()
		selection_changed.emit()
		queue_redraw()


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
	if math != null:
		leave_math(1)
	var r := get_selection_range()
	var style := typing_style if not typing_style.is_empty() else target.style_for_typing(r.x)
	target.replace_text_range(r.x, r.y, s, style)
	sel_caret = r.x + s.length()
	sel_anchor = sel_caret
	if style.has("raw"):
		_sync_typing_style_from_caret()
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


func _input(event: InputEvent) -> void:
	if target == null or not visible or _touch_idx == -1:
		return
	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index != _touch_idx:
			return
		var local_p := sd.position - global_position
		if _dragging:
			if not _touch_moved and _drag_handle_mode == 0 and not _touch_word_mode:
				if local_p.distance_to(_touch_press_pos) <= 4.0:
					get_viewport().set_input_as_handled()
					return
				_touch_moved = true
			_update_drag_selection_at(local_p)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.index == _touch_idx and (not st.pressed or st.is_canceled()):
			_touch_idx = -1
			_dragging = false
			_touch_moved = false
			_touch_word_mode = false
			_drag_handle_mode = 0
			_sync_typing_style_from_caret()
			selection_changed.emit()
			queue_redraw()
			get_viewport().set_input_as_handled()
			return


func _open_link_at(idx: int) -> bool:
	if not target.fine or idx >= target.text.length() or not target._run_at(idx).has("link"):
		return false
	var url := str(target._run_at(idx)["link"])
	if NoteLinks.is_one(url):
		note_link.emit(url)
	else:
		open_link(url)
	return true


static func open_link(url: String) -> void:
	if url.begins_with("www."):
		url = "https://" + url
	if url.begins_with("https://") or url.begins_with("http://") or url.begins_with("mailto:"):
		OS.shell_open(url)


func _gui_input(event: InputEvent) -> void:
	if target == null or not visible:
		return

	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		accept_event()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				grab_focus()
				var hit_h := _hit_selection_handle(mb.position, 14.0)
				if hit_h != 0 and math != null:
					_grab_math(hit_h)
				elif hit_h != 0:
					var r := get_selection_range()
					_drag_handle_mode = hit_h
					if hit_h == 1:
						sel_anchor = r.y
						sel_caret = r.x
					else:
						sel_anchor = r.x
						sel_caret = r.y
					_dragging = true
					_touch_word_mode = false
				else:
					_drag_handle_mode = 0
					_touch_word_mode = false
					if mb.double_click:
						_tap_count = 2
					else:
						_tap_count = 3 if _tap_count == 2 and Time.get_ticks_msec() - _last_tap_msec < 400 else 1
					_last_tap_msec = Time.get_ticks_msec()
					if _tap_math(_local_to_world(mb.position), _tap_count, mb.shift_pressed):
						_dragging = _math_drag
						accept_event()
						return
					var idx := target.get_char_index_at_local_point(_local_to_world(mb.position))
					var spot := _local_to_world(mb.position)
					if not mb.shift_pressed and _tap_object(idx, spot, mb.double_click):
						_dragging = false
						accept_event()
						return
					if mb.is_command_or_control_pressed() and _open_link_at(idx):
						accept_event()
						return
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
				_drag_handle_mode = 0
			accept_event()
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and not st.is_canceled():
			if _touch_idx != -1 and st.index != _touch_idx:
				accept_event()
				return
			_touch_idx = st.index
			_touch_press_pos = st.position
			_touch_moved = false
			grab_focus()
			var hit_h := _hit_selection_handle(st.position, 20.0)
			if math != null and Time.get_ticks_msec() - _last_tap_msec <= 380:
				hit_h = 0                # the knobs of a small part are where the next tap of three goes
			if hit_h != 0 and math != null:
				_grab_math(hit_h)
				_tap_count = 0
			elif hit_h != 0:
				var r := get_selection_range()
				_drag_handle_mode = hit_h
				if hit_h == 1:
					sel_anchor = r.y
					sel_caret = r.x
				else:
					sel_anchor = r.x
					sel_caret = r.y
				_dragging = true
				_touch_word_mode = false
				_tap_count = 0
			else:
				_drag_handle_mode = 0
				var now := Time.get_ticks_msec()
				var is_repeat := st.double_tap or (now - _last_tap_msec <= 380 and st.position.distance_to(_last_tap_pos) <= 28.0)
				_tap_count = (_tap_count + 1) if is_repeat else 1
				_last_tap_msec = now
				_last_tap_pos = st.position
				if _tap_math(_local_to_world(st.position), _tap_count, false):
					_dragging = _math_drag
					accept_event()
					return
				var idx := target.get_char_index_at_local_point(_local_to_world(st.position))
				if _tap_object(idx, _local_to_world(st.position), _tap_count == 2):
					_dragging = false
					accept_event()
					return
				if _tap_count >= 3:
					var lb := _line_bounds_at(idx)
					sel_anchor = lb.x
					sel_caret = lb.y
					_dragging = false
					_touch_word_mode = false
					_tap_count = 0
				elif _tap_count == 2:
					var wb := _word_bounds_at(idx)
					sel_anchor = wb.x
					sel_caret = wb.y
					_dragging = true
					_touch_word_mode = true
					_touch_word_anchor = wb
				else:
					sel_anchor = idx
					sel_caret = idx
					_dragging = true
					_touch_word_mode = false
			_sync_typing_style_from_caret()
			_reset_blink()
			selection_changed.emit()
			queue_redraw()
			show_virtual_keyboard()
		elif st.index == _touch_idx or _touch_idx == -1:
			_touch_idx = -1
			_dragging = false
			_touch_moved = false
			_touch_word_mode = false
			_drag_handle_mode = 0
		accept_event()
		return

	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _dragging and (_touch_idx == -1 or sd.index == _touch_idx):
			if not _touch_moved and _drag_handle_mode == 0 and not _touch_word_mode:
				if sd.position.distance_to(_touch_press_pos) <= 4.0:
					accept_event()
					return
				_touch_moved = true
			_update_drag_selection_at(sd.position)
		accept_event()
		return

	if event is InputEventMouseMotion:
		if _dragging:
			var mm := event as InputEventMouseMotion
			_update_drag_selection_at(mm.position)
			accept_event()
		return

	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed:
			return

		if math != null and not k.keycode in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META] and _math_key(k):
			accept_event()
			return

		var typed := _before
		if not k.keycode in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]:
			_before = {}

		if k.keycode == KEY_ESCAPE and typing_style.has("raw") and not as_source:
			_close_source()
			accept_event()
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
				KEY_Z:
					if k.shift_pressed:
						redo()
					else:
						undo()
					accept_event()
					return
				KEY_Y:
					redo()
					accept_event()
					return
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
						copy_text(r.x, r.y)
					accept_event()
					return
				KEY_X:
					if has_text_selection():
						var r := get_selection_range()
						copy_text(r.x, r.y)
						_delete_range(r.x, r.y)
					accept_event()
					return
				KEY_V:
					paste_text(k.shift_pressed)
					accept_event()
					return

		match k.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				if not _enter(k.shift_pressed):
					_insert_text("\n")
				accept_event()
				return
			KEY_TAB:
				if typing_style.has("cb"):
					_insert_text("    ")
				elif not _shift_item(k.shift_pressed):
					_tab(k.shift_pressed)
				accept_event()
				return
			KEY_BACKSPACE:
				if _back_to_typed(typed) or _unline():
					accept_event()
					return
				if has_text_selection():
					var r := get_selection_range()
					_delete_range(r.x, r.y)
				elif _step_into(false):
					_fresh_keyboard()
				elif sel_caret > 0:
					var prev := _prev_word_idx(sel_caret) if k.is_command_or_control_pressed() else (sel_caret - 1)
					_delete_range(prev, sel_caret)
				accept_event()
				return
			KEY_DELETE:
				if has_text_selection():
					var r := get_selection_range()
					_delete_range(r.x, r.y)
				elif _step_into(true):
					pass
				elif sel_caret < target.text.length():
					var nxt := _next_word_idx(sel_caret) if k.is_command_or_control_pressed() else (sel_caret + 1)
					_delete_range(sel_caret, nxt)
				accept_event()
				return
			KEY_LEFT:
				if has_text_selection() and not k.shift_pressed and not k.is_command_or_control_pressed():
					_move_caret(get_selection_range().x, false)
				elif not k.shift_pressed and not k.is_command_or_control_pressed() and _step_into(false):
					pass
				else:
					var dst := _prev_word_idx(sel_caret) if k.is_command_or_control_pressed() else (sel_caret - 1)
					_move_caret(dst, k.shift_pressed)
				accept_event()
				return
			KEY_RIGHT:
				if has_text_selection() and not k.shift_pressed and not k.is_command_or_control_pressed():
					_move_caret(get_selection_range().y, false)
				elif not k.shift_pressed and not k.is_command_or_control_pressed() and _step_into(true):
					pass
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
			if not _enter(k.shift_pressed):
				_insert_text("\n")
			accept_event()
			return
		if k.unicode == 8:
			if _back_to_typed(typed) or _unline():
				accept_event()
				return
			if has_text_selection():
				var r := get_selection_range()
				_delete_range(r.x, r.y)
			elif _step_into(false):
				_fresh_keyboard()
			elif sel_caret > 0:
				_delete_range(sel_caret - 1, sel_caret)
			accept_event()
			return

		if k.unicode >= 32 and not k.is_command_or_control_pressed():
			var ch := String.chr(k.unicode)
			# The $ at the end of a formula is there already.
			if ch == "$" and typing_style.has("raw") and not has_text_selection() and target.text.substr(sel_caret, 1) == "$":
				_close_source()
			else:
				_insert_text(ch)
				_live(ch)
			accept_event()


func set_selection_theme(enabled: bool, accent: Color, handle_fill: Color, sharp: bool) -> void:
	theme_enabled = enabled
	accent_color = accent
	handle_fill_color = handle_fill
	sharp_handles = sharp
	queue_redraw()


func _get_accent(alpha: float = 1.0) -> Color:
	var c := accent_color if theme_enabled else Color(0.2, 0.5, 0.95, 1.0)
	return Color(c.r, c.g, c.b, alpha)


func _get_handle_fill() -> Color:
	return handle_fill_color if theme_enabled else Color.WHITE


func _draw() -> void:
	if target == null or not visible:
		return

	# Transparent background + themed editing border
	draw_rect(Rect2(Vector2.ZERO, size), _get_accent(0.85), false, 1.5)

	if target.layout_lines.is_empty():
		target.recalculate_size()

	# Draw selection highlight rectangles (stays visible even when toolbar/popup sliders have focus)
	if has_text_selection():
		var r := get_selection_range()
		var sel_col := _get_accent(0.30)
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
	if math != null:
		_draw_math(base_xform)
	var win := get_window()
	var dpi_scale := maxf(1.0, win.content_scale_factor if win != null else 1.0)
	# Of a long text only what is on the screen
	var seen: Rect2 = get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	seen = Rect2((seen.position - pad) / maxf(view_zoom, 0.01), seen.size / maxf(view_zoom, 0.01))
	# While zooming only in a few sizes, see NoteText.raster(). The canvas asks for a sharp one when it rests.
	if view_zoom != _drawn_zoom:
		_drawn_zoom = view_zoom
		_zoomed_msec = Time.get_ticks_msec()
	var was_moving: bool = NoteText.moving
	NoteText.moving = Time.get_ticks_msec() - _zoomed_msec < 60
	target.draw_rich(self, base_xform, Vector2.ZERO, view_zoom * dpi_scale, Transform2D.IDENTITY, dark_mode, seen, view_zoom * dpi_scale)
	NoteText.moving = was_moving

	# Draw touch/pencil selection handle pins when text is selected
	if has_text_selection() or math != null:
		var hpos := _get_selection_handle_positions()
		if not hpos.is_empty():
			var pin_col := _get_accent(0.95)
			var fill_col := _get_handle_fill()
			draw_line(hpos["start_knob"], hpos["start_bot"], pin_col, 1.8, true)
			draw_line(hpos["end_top"], hpos["end_knob"], pin_col, 1.8, true)
			if theme_enabled and sharp_handles:
				var sk: Vector2 = hpos["start_knob"]
				var ek: Vector2 = hpos["end_knob"]
				draw_rect(Rect2(sk - Vector2(4.5, 4.5), Vector2(9.0, 9.0)), pin_col, true)
				draw_rect(Rect2(sk - Vector2(1.8, 1.8), Vector2(3.6, 3.6)), fill_col, true)
				draw_rect(Rect2(ek - Vector2(4.5, 4.5), Vector2(9.0, 9.0)), pin_col, true)
				draw_rect(Rect2(ek - Vector2(1.8, 1.8), Vector2(3.6, 3.6)), fill_col, true)
			else:
				draw_circle(hpos["start_knob"], 4.5, pin_col)
				draw_circle(hpos["start_knob"], 1.8, fill_col)
				draw_circle(hpos["end_knob"], 4.5, pin_col)
				draw_circle(hpos["end_knob"], 1.8, fill_col)

	_draw_preview(base_xform, dpi_scale)

	# Draw blinking caret
	if math == null and _caret_visible and has_focus() and not target.layout_lines.is_empty():
		var li := target.get_line_index_for_char(sel_caret)
		var vline: Dictionary = target.layout_lines[li]
		var cx := target.get_char_x_in_line(vline, sel_caret)
		var ly := float(vline["y"])
		var lh := float(vline["height"])
		var caret_x := pad.x + cx * view_zoom
		var caret_y0 := pad.y + ly * view_zoom + 1.0
		var caret_y1 := pad.y + (ly + lh) * view_zoom - 1.0
		var caret_col: Color
		var caret_w := 1.5
		if theme_enabled:
			caret_col = _get_accent(0.98)
			caret_w = 1.8
		else:
			caret_col = typing_style.get("color", target.color)
			if dark_mode:
				caret_col = InkCanvas.dark_adapt_color(caret_col)
		draw_line(Vector2(caret_x, caret_y0), Vector2(caret_x, caret_y1), caret_col, caret_w, true)


# While the source of a formula is open, the formula itself is shown below.
func _draw_preview(xform: Transform2D, dpi: float) -> void:
	if not typing_style.has("raw") or typing_style["raw"] != "math":
		return
	var spot := _source_here()
	if spot.x < 0:
		return
	var src := target.text.substr(spot.x, spot.y - spot.x).strip_edges()
	var disp := src.begins_with("$$") and src.length() > 3
	src = src.trim_prefix("$$" if disp else "$").trim_suffix("$$" if disp else "$").strip_edges()
	if src == "":
		return
	var b: RefCounted = Latex.box(src, disp)
	var em: float = maxf(target.font_size * view_zoom, 15.0) * Latex.LARGER
	var line: Dictionary = target.layout_lines[target.get_line_index_for_char(spot.y)]
	var at := xform * Vector2(target.get_char_x_in_line(line, clampi(spot.x, int(line["char_start"]), int(line["char_end"]))), float(line["y"]) + float(line["height"]))
	var gap := Vector2(10.0, 8.0)
	var box := Rect2(at + Vector2(0.0, 7.0), Vector2(b.w * em, (b.h + b.d) * em) + gap * 2.0)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_rect(box, paper_color if not dark_mode else InkCanvas.dark_adapt_color(paper_color) if paper_color.get_luminance() > 0.5 else paper_color)
	draw_rect(box, _get_accent(0.7), false, 1.2)
	var col: Color = target.color
	if dark_mode:
		col = InkCanvas.dark_adapt_color(col)
	Latex.draw(self, Transform2D(0.0, box.position + gap + Vector2(0.0, b.h * em)), b, em, dpi, col, InkCanvas.dark_adapt_color if dark_mode else Callable())
	draw_set_transform_matrix(Transform2D.IDENTITY)

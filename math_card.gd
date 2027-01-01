extends PanelContainer
## What a handwritten or printed formula was read as: shown set, with other readings and its LaTeX to mend it, and what
## comes out when it can be worked out. Nothing on the page changes before one of the buttons is used.

const Jobs := preload("res://jobs.gd")
const MathCalc := preload("res://math_calc.gd")
const Latex := preload("res://latex.gd")
const MathReader := preload("res://math_reader.gd")
const MOST_LINES := 12

static var _now: WeakRef                 # only one is open at a time

var c: Control
var _area := Rect2()                     # where the formula stands on the page
var _ink: Array = []                     # the strokes it was read from
var _place := ""                         # the note it belongs to
var _rows: Array = []                    # a line each: {"src", "other": [LaTeX, ...], "busy", "said": result}
var _at := 0
var _live := [true]                      # shared with the thread that reads
var _drag := Vector2.INF
var _auto := "ask"                      # or "replace" and "below": put on the page without asking, the card stays hidden
var _preview: Control
var _edit: LineEdit
var _others: HFlowContainer
var _result: HBoxContainer
var _said: Label
var _add: Button
var _graph: Button
var _replace: Button
var _insert: Button
var _copy: Button
var _wait: Label
var _tall: Array[float] = []             # how high each line of the preview is


## lines: for each line of the formula what MathReader needs: strokes (PackedVector2Arrays), or a Callable () -> Array of
## [width, height, pixels, signs that can't be there] that is asked on the thread and may find several lines.
static func open(canvas: Control, lines: Variant, area: Rect2, ink: Array = []) -> void:
	var v: Control = new()
	v._auto = str(canvas.formula_mode)
	if v._auto == "ask":
		if _now != null and _now.get_ref() != null:
			_now.get_ref().close()
		_now = weakref(v)
	else:
		v.visible = false
		canvas._say_later("Reading the formula ...")
	v.c = canvas
	v._area = area
	v._ink = ink
	v._place = str(canvas.current_notebook) + "/" + str(canvas.current_note)
	canvas.add_child(v)
	v._read(lines)


# ---------------------------------------------------------------- Reading

func _read(lines: Variant) -> void:
	var live := _live
	var me: WeakRef = weakref(self)
	var go_on := func() -> bool: return live[0]
	if lines is Array:
		for i in mini(MOST_LINES, (lines as Array).size()):
			_rows.append({"src": "", "other": [], "busy": true})
	else:
		_rows = [{"src": "", "other": [], "busy": true}]
	_show_all()
	Jobs.run(func() -> void:
		var list: Array = lines if lines is Array else (lines as Callable).call()
		var n := mini(MOST_LINES, maxi(1, list.size()))
		for i in n:
			if not live[0]:
				return
			var got: Array = []
			if i < list.size():
				var l: Variant = list[i]
				if l is Dictionary:
					got = _read_mixed(l["parts"], go_on)
				elif lines is Callable:
					var without: PackedInt32Array = l[3] if (l as Array).size() > 3 else PackedInt32Array()
					got = MathReader.read_picture(l[0], l[1], l[2], go_on, 3, without)
					# Does not fit the letters that the PDF says? Then these may be wrong.
					if not without.is_empty() and live[0] and (got.is_empty() or got[0][1] < -0.25):
						got.append_array(MathReader.read_picture(l[0], l[1], l[2], go_on))
					# A picture may also be a photo of handwriting.
					elif without.is_empty() and live[0] and (got.is_empty() or got[0][1] < -0.12):
						got.append_array(MathReader.read_picture(l[0], l[1], l[2], go_on, 3, without, MathReader.HAND))
					got.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
				else:
					got = MathReader.read(l, go_on)
			(func() -> void:
				var v: Variant = me.get_ref()
				if v != null:
					v._take(i, n, got)
			).call_deferred()
	)


static func _table_rows(t: String) -> PackedStringArray:
	var inner := t.trim_prefix("\\begin{matrix}").trim_suffix("\\end{matrix}")
	if inner.length() != t.length() - 27 or inner.contains("&") or inner.contains("\\begin"):
		return PackedStringArray()
	return inner.split("\\\\", false)


var _more := 0                           # lines that were found while reading, above the one that is next


# Words and formulas in one line: the words stand in \text{}.
static func _read_mixed(parts: Array, go_on: Callable) -> Array:
	var all: Array = [["", 0.0]]
	for k in parts.size():
		var p: Array = parts[k]
		if p[0] == "gap":
			for a: Array in all:
				a[0] += "\\quad "
			continue
		if p[0] == "text":
			for a: Array in all:
				a[0] += "\\text{%s%s%s}" % [" " if k > 0 else "", str(p[1]).replace("\\", "").replace("{", "(").replace("}", ")"), " " if k < parts.size() - 1 else ""]
			continue
		var got := MathReader.read((p[1] as Array).map(func(e: Array) -> PackedVector2Array: return e[1]), go_on)
		if got.is_empty():
			if not go_on.call():
				return []
			continue
		# Other readings only where there is one formula, or there would be too many.
		if parts.size() <= 3 and parts.filter(func(q: Array) -> bool: return q[0] == "ink").size() == 1:
			var more: Array = []
			for g: Array in got:
				more.append([str(all[0][0]) + MathCalc.neat(g[0]), g[1]])
			all = more
		else:
			all[0][0] += MathCalc.neat(got[0][0])
	return all


func _take(i: int, n: int, got: Array) -> void:
	i += _more
	while _rows.size() < n + _more:
		_rows.append({"src": "", "other": [], "busy": true})
	var r: Dictionary = _rows[i]
	r["busy"] = false
	var seen := PackedStringArray()
	for g: Array in got:
		var t := MathCalc.neat(str(g[0]))
		if t != "" and not t in seen:
			seen.append(t)
	# Two lines close together are read as one table of two rows.
	if not seen.is_empty() and str(r["src"]) == "":
		var both := _table_rows(seen[0])
		if both.size() > 1:
			r["src"] = both[0]
			r["said"] = MathCalc.new_one().work_out(both[0])
			for k in range(1, both.size()):
				_rows.insert(i + k, {"src": both[k], "other": [], "busy": false, "said": MathCalc.new_one().work_out(both[k])})
			_more += both.size() - 1
			_show_all()
			return
	r["other"] = Array(seen)
	# What is no formula at all among others
	if got.is_empty() or got[0][1] < -0.45:
		r["weak"] = true
	if str(r["src"]) == "" and not seen.is_empty():
		r["src"] = seen[0]
		r["said"] = MathCalc.new_one().work_out(seen[0])
	if _rows.size() > 1 and not _rows.any(func(q: Dictionary) -> bool: return q["busy"]):
		var good := _rows.filter(func(q: Dictionary) -> bool: return not q.has("weak"))
		if not good.is_empty() and good.size() < _rows.size():
			_rows = good
			_edit.text = ""
	_show_all()


# ---------------------------------------------------------------- The card

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 6
	c._ensure_gui_built()
	theme = c.theme
	var look: StyleBox = c.text_format_menu.get_theme_stylebox("panel") if c.text_format_menu != null else null
	if look != null:
		look = look.duplicate()
		look.set_content_margin_all(10)
		add_theme_stylebox_override("panel", look)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.mouse_default_cursor_shape = Control.CURSOR_MOVE
	head.gui_input.connect(_on_head)
	box.add_child(head)
	var l := Label.new()
	l.text = "Formula"
	l.add_theme_font_size_override("font_size", 16)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(l)
	_wait = Label.new()
	_wait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wait.modulate.a = 0.6
	head.add_child(_wait)
	_button(head, "close", "", "Close", close).flat = true
	_preview = Control.new()
	_preview.clip_contents = true
	_preview.draw.connect(_draw_preview)
	_preview.gui_input.connect(_on_preview)
	box.add_child(_preview)
	_others = HFlowContainer.new()
	box.add_child(_others)
	_edit = LineEdit.new()
	_edit.placeholder_text = "LaTeX"
	_edit.custom_minimum_size.y = 40 if UiIcons.touch_ui() else 34
	_edit.text_changed.connect(_on_typed)
	_edit.focus_entered.connect(_make_room)
	box.add_child(_edit)
	_result = HBoxContainer.new()
	_result.add_theme_constant_override("separation", 6)
	box.add_child(_result)
	_said = Label.new()
	_said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_said.add_theme_font_size_override("font_size", 17)
	_result.add_child(_said)
	_add = _button(_result, "plus", "Write It Down", "Adds the result to the formula", _add_result)
	_graph = _button(_result, "graph", "Graph", "Draws the graph", func() -> void:
		c.graph_wanted.emit(str(_rows[_at].get("said", {}).get("graph", "")))
		close())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	if not _ink.is_empty():
		_replace = _button(row, "check", "Replace", "Puts the set formula in the place of the handwriting", _put.bind(true))
	_insert = _button(row, "arrow_down", "Insert Below", "Puts the set formula under it", _put.bind(false))
	_copy = _button(row, "copy", "Copy LaTeX", "", func() -> void:
		DisplayServer.clipboard_set(" \\\\\n".join(_lines()))
		c._say_later("LaTeX copied"))
	for b: Button in row.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resized.connect(_keep_inside)
	# Texts that wrap know their height only once they have their width.
	minimum_size_changed.connect(func() -> void:
		if not _waits:
			_waits = true
			_settle.call_deferred())
	_show_all()
	_stand()


func _button(into: Control, icon: String, text: String, tip: String, what: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(38, 38 if UiIcons.touch_ui() else 32)
	UiIcons.apply_button_icon(b, icon, 16.0, text)
	b.tooltip_text = tip
	b.pressed.connect(what)
	into.add_child(b)
	return b


func _lines() -> PackedStringArray:
	var out := PackedStringArray()
	for r: Dictionary in _rows:
		if str(r["src"]).strip_edges() != "":
			out.append(str(r["src"]).strip_edges())
	return out


# All that is shown, after anything changed
func _show_all() -> void:
	if _preview == null or _rows.is_empty():
		return
	_at = clampi(_at, 0, _rows.size() - 1)
	var busy := _rows.any(func(r: Dictionary) -> bool: return r["busy"])
	var none := not busy and _lines().is_empty()
	_wait.text = "Reading ..." if busy else ("Nothing could be read" if none and not _edit.has_focus() else "")
	var r: Dictionary = _rows[_at]
	if _edit.text != str(r["src"]):
		_edit.text = r["src"]
	_fill_others()
	var said: Dictionary = r.get("said", {})
	_said.text = str(said.get("text", ""))
	_said.modulate = Color(1.0, 0.55, 0.45) if said.get("kind", "") == "check" and not said.get("ok", true) else Color.WHITE
	_add.visible = str(said.get("latex", "")) != ""
	_graph.visible = said.has("graph") and c.has_signal("graph_wanted")
	_result.visible = _said.text != "" or _graph.visible
	for b: Button in [_replace, _insert, _copy]:
		if b != null:
			b.disabled = busy or _lines().is_empty()
	_measure()
	reset_size()


func _fill_others() -> void:
	for ch in _others.get_children():
		_others.remove_child(ch)
		ch.queue_free()
	var r: Dictionary = _rows[_at]
	for t: String in r["other"]:
		if t == str(r["src"]) or _others.get_child_count() >= 3:
			continue
		var f := Latex.box(t, false)
		if f.bad:
			continue
		var em := minf(20.0, 320.0 / maxf(f.w, 0.1))
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "Another reading: " + t
		b.custom_minimum_size = Vector2(f.w * em + 20.0, maxf(38.0 if UiIcons.touch_ui() else 32.0, (f.h + f.d) * em + 12.0))
		b.draw.connect(func() -> void:
			var at := Vector2((b.size.x - f.w * em) * 0.5, (b.size.y + (f.h - f.d) * em) * 0.5)
			Latex.draw(b, Transform2D(0.0, at), f, em, _sharp(), _ink_color())
			b.draw_set_transform_matrix(Transform2D.IDENTITY)
		)
		b.pressed.connect(func() -> void:
			_rows[_at]["src"] = t
			_rows[_at]["said"] = MathCalc.new_one().work_out(t)
			_show_all.call_deferred()
		)
		_others.add_child(b)
	_others.visible = _others.get_child_count() > 0


func _sharp() -> float:
	return maxf(1.0, get_global_transform_with_canvas().get_scale().x * get_viewport().get_screen_transform().get_scale().x)


func _ink_color() -> Color:
	return get_theme_color("font_color", "Label")


func _em(f: RefCounted) -> float:
	return minf(30.0 if _rows.size() == 1 else 24.0, (_wide() - 16.0) / maxf(f.w, 0.1))


func _wide() -> float:
	return clampf(c.size.x - 40.0, 260.0, 400.0)


func _measure() -> void:
	_tall.clear()
	var all := 0.0
	for r: Dictionary in _rows:
		var h := 30.0
		if str(r["src"]) != "":
			var f := Latex.box(r["src"], true)
			h = maxf(h, (f.h + f.d) * _em(f))
		_tall.append(h + 14.0)
		all += h + 14.0
	# What is too high for the screen is drawn smaller.
	_preview.custom_minimum_size = Vector2(_wide(), minf(all, maxf(80.0, c.size.y * 0.4)))
	_preview.queue_redraw()


func _draw_preview() -> void:
	var all := 0.0
	for h in _tall:
		all += h
	var k := minf(1.0, _preview.size.y / maxf(all, 1.0))
	var y := 0.0
	var col := _ink_color()
	for i in mini(_rows.size(), _tall.size()):
		var h := _tall[i] * k
		var t: String = _rows[i]["src"]
		_preview.draw_set_transform_matrix(Transform2D.IDENTITY)
		if _rows.size() > 1 and i == _at:
			_preview.draw_rect(Rect2(0, y, _preview.size.x, h), Color(col, 0.08))
		if t == "":
			if _rows[i]["busy"]:
				_preview.draw_string(get_theme_default_font(), Vector2(8, y + h * 0.5 + 5), "...", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(col, 0.5))
		else:
			var f := Latex.box(t, true)
			var em := _em(f) * k
			Latex.draw(_preview, Transform2D(0.0, Vector2((_preview.size.x - f.w * em) * 0.5, y + (h + (f.h - f.d) * em) * 0.5)), f, em, _sharp(), col)
		y += h
	_preview.draw_set_transform_matrix(Transform2D.IDENTITY)


func _on_preview(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	var all := 0.0
	for h in _tall:
		all += h
	var y: float = ev.position.y * maxf(1.0, all / maxf(_preview.size.y, 1.0))
	for i in _tall.size():
		if y < _tall[i]:
			_at = i
			break
		y -= _tall[i]
	_show_all.call_deferred()


func _on_typed(t: String) -> void:
	_rows[_at]["src"] = t
	_rows[_at]["said"] = MathCalc.new_one().work_out(t)
	_show_all()


func _add_result() -> void:
	var r: Dictionary = _rows[_at]
	var said: Dictionary = r.get("said", {})
	var t := str(r["src"]).strip_edges()
	var more := str(said.get("latex", ""))
	if said.get("kind", "") == "solve":
		t += "\\;\\Rightarrow\\; " + more
	else:
		t = t.trim_suffix("?").strip_edges().trim_suffix("=").strip_edges() + more
	r["src"] = t
	r["said"] = {}
	_show_all.call_deferred()


# Without asking: as soon as everything is read, but never in the middle of a stroke
func _put_by_itself() -> void:
	if _rows.is_empty() or _rows.any(func(q: Dictionary) -> bool: return q["busy"]) or c.is_interacting():
		return
	if _lines().is_empty():
		c._say_later("This could not be read")
		close()
		return
	_put(_auto == "replace")


func _put(instead: bool) -> void:
	# The note may be another one by now, or the ink gone.
	if str(c.current_notebook) + "/" + str(c.current_note) == _place and not _lines().is_empty():
		# Somebody who already goes on writing keeps the pen and the selection.
		var aside: bool = _auto != "ask" and (c.current_tool != InkCanvas.Tool.LASSO_SELECT or not _ink.is_empty() and not c.selected_strokes.has(_ink[0]))
		c.put_formulas(_lines(), _area, _ink if instead else [], aside)
	close()


# ---------------------------------------------------------------- Where it stands

var _waits := false


func _settle() -> void:
	_waits = false
	reset_size()
	if _drag == Vector2.INF and not _placed:
		_stand()


var _placed := false                     # somebody moved it


func _stand() -> void:
	var r := Rect2(c.to_screen(_area.position), Vector2.ZERO).expand(c.to_screen(_area.end))
	var s := get_combined_minimum_size()
	var y := r.end.y + 16.0
	if y + s.y > c.size.y - 12.0:
		y = r.position.y - s.y - 16.0 if r.position.y - s.y > 20.0 else c.size.y - s.y - 12.0
	position = Vector2(r.get_center().x - s.x * 0.5, y)
	_keep_inside()


func _keep_inside() -> void:
	position = position.clamp(Vector2(8, 8), (c.size - size - Vector2(8, 8)).max(Vector2(8, 8))).round()


# The keyboard on the screen takes its lower half.
func _make_room() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) and UiIcons.touch_ui():
		_placed = true
		position.y = minf(position.y, maxf(8.0, c.size.y * 0.5 - size.y))


func _on_head(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_drag = get_global_mouse_position() - global_position if ev.pressed else Vector2.INF
	elif ev is InputEventMouseMotion and _drag != Vector2.INF:
		_placed = true
		global_position = get_global_mouse_position() - _drag
		_keep_inside()


func _process(_dt: float) -> void:
	if str(c.current_notebook) + "/" + str(c.current_note) != _place:
		close()
	elif _auto != "ask" and not is_queued_for_deletion():
		_put_by_itself()


func _unhandled_key_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	_live[0] = false
	if not is_queued_for_deletion():
		queue_free()


func _exit_tree() -> void:
	_live[0] = false

extends RefCounted
## Text in PDFs on the page: select and copy it, mark it, and show what a search has found.

const PDFText := preload("res://pdf_text.gd")
const Tuning := preload("res://tuning.gd")

signal changed

const Motion := preload("res://motion.gd")

var on := false                          # the pen selects text instead of writing
var c: Control
## Found places: [page, rectangles in the page's own units 0..1] or [text box, rectangles on the note]
var hits: Array = []
var hit := -1
var _from := Vector2i(-1, -1):           # page (in the order of the list), word
	set(v):
		_from = v
		_lines_ok = false
var _to := Vector2i(-1, -1):
	set(v):
		_to = v
		_lines_ok = false
var _some: Array[Vector2i] = []:         # exactly these words, when they were circled
	set(v):
		_some = v
		_lines_ok = false
var _lines: Array = []                   # the selected lines: [page, rectangle in the page's units]
var _lines_ok := false
var _held := false
var _finger := -1
var _press: InputEvent
var _swallow := false                    # this press only closed the selection
var _at := Vector2.ZERO                  # where the drag is, for moving the page at the edges
var _bar: PanelContainer
var _dots: HBoxContainer
var _bar_btn := {}
var _dots_key := ""
var _marks: Array = []                   # what is marked in the selection: [stroke, kind, line]
var _marks_key := ""
var _last := {}                          # the last coloring, so that trying colors stays one step to undo
var _last_msec := 0
var _taps := 0
var _tap_msec := -10000
var _tap_at := Vector2.INF
var _jobs: Array[int] = []
var _loop_key := 0
var _loop_rects: Array[Rect2] = []


func setup(canvas: Control) -> void:
	c = canvas


func pages() -> Array:
	return c._cached_pdf_pages


func _words(i: int) -> Array:
	var img: NoteImage = pages()[i]
	return PDFText.words(img.pdf_global_path, img.pdf_page_index) if _readable(img) else []


static func _readable(img: NoteImage) -> bool:
	return img.is_pdf_page and img.pdf_global_path != "" and is_zero_approx(img.rotation)


## Reads the pages on the screen in the background, so that nothing waits for them later.
func warm() -> void:
	if not PDFText.can():
		return
	_jobs = _jobs.filter(func(j: int) -> bool:
		if not WorkerThreadPool.is_task_completed(j):
			return true
		WorkerThreadPool.wait_for_task_completion(j)
		return false
	)
	if not _jobs.is_empty():
		return
	var view := Rect2(c.origin, c.view_px / maxf(c.zoom, 0.01))
	var todo: Array = []
	for img: NoteImage in pages():
		if _readable(img) and img.rect.intersects(view) and not PDFText.known(img.pdf_global_path, img.pdf_page_index):
			todo.append([img.pdf_global_path, img.pdf_page_index])
	if todo.is_empty():
		return
	_jobs.append(WorkerThreadPool.add_task(func():
		for e: Array in todo.slice(0, 12):
			PDFText.words(e[0], e[1])
	))


func has() -> bool:
	return _from.x >= 0 and _to.x >= 0 and maxi(_from.x, _to.x) < pages().size()


# From the first to the last word, whichever way it was dragged
func _span() -> Array[Vector2i]:
	if _from.x < _to.x or _from.x == _to.x and _from.y <= _to.y:
		return [_from, _to]
	return [_to, _from]


# The selected words: [page, words]
func _parts() -> Array:
	var out: Array = []
	if not has():
		return out
	var s := _span()
	for i in range(s[0].x, s[1].x + 1):
		var w := _words(i)
		if _some.is_empty():
			out.append([i, w.slice(s[0].y if i == s[0].x else 0, (s[1].y if i == s[1].x else w.size() - 1) + 1)])
			continue
		var part: Array = []
		for v in _some:
			if v.x == i and v.y < w.size():
				part.append(w[v.y])
		out.append([i, part])
	return out


func set_on(v: bool) -> void:
	on = v
	if v:
		warm()
	else:
		clear()
		c.mouse_default_cursor_shape = Control.CURSOR_ARROW
	changed.emit()
	c.overlay.queue_redraw()


func clear() -> void:
	var had := _from.x >= 0
	_from = Vector2i(-1, -1)
	_to = _from
	_some = []
	_held = false
	_finger = -1
	_marks = []
	_marks_key = ""
	_last = {}
	_hide_bar()
	if had:
		changed.emit()
		c.overlay.queue_redraw()


## The word below a place on the note: page and word, or -1, -1
func word_at(w: Vector2, wide := false) -> Vector2i:
	if not PDFText.can():
		return Vector2i(-1, -1)
	var list := pages()
	for i in list.size():
		var r: Rect2 = list[i].rect
		if not r.has_point(w):
			continue
		var words := _words(i)
		if words.is_empty():
			return Vector2i(-1, -1)
		var near := 14.0 / maxf(c.zoom, 0.01)
		var n := PDFText.at(words, (w - r.position) / r.size, Vector2(1.0, 1.0) if wide else Vector2(near, near * 0.7) / r.size)
		return Vector2i(i, n) if n >= 0 else Vector2i(-1, -1)
	return Vector2i(-1, -1)


func pick_word(at: Vector2i) -> void:
	_some = []
	_from = at
	_to = at
	_chosen()


## The whole line this word is in
func pick_line(at: Vector2i) -> void:
	var w := _words(at.x)
	if at.y >= w.size():
		return
	var line: Rect2 = w[at.y][1]
	var a := at.y
	var b := at.y
	while a > 0 and PDFText.same_line(w[a - 1][1], line) and line.position.x - (w[a - 1][1] as Rect2).end.x < 0.12:
		a -= 1
		line = line.merge(w[a][1])
	line = w[at.y][1]
	while b < w.size() - 1 and PDFText.same_line(line, w[b + 1][1]) and (w[b + 1][1] as Rect2).position.x - line.end.x < 0.12:
		b += 1
		line = line.merge(w[b][1])
	_some = []
	_from = Vector2i(at.x, a)
	_to = Vector2i(at.x, b)
	_chosen()


func select_page(i: int) -> void:
	var n := _words(i).size()
	if n > 0:
		_some = []
		_from = Vector2i(i, 0)
		_to = Vector2i(i, n - 1)
		_chosen()


func _pick_these(list: Array[Vector2i]) -> bool:
	if list.is_empty():
		return false
	_from = list[0]
	_to = list[-1]
	_some = list
	_chosen()
	return true


func _chosen() -> void:
	_last = {}
	_show_bar()
	changed.emit()


# The words inside a loop, in reading order. Pages that were not read yet are left out unless it may wait.
func _inside(poly: PackedVector2Array, wait: bool) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if poly.size() < 3 or not PDFText.can():
		return out
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	var list := pages()
	for i in list.size():
		var img: NoteImage = list[i]
		if not img.rect.intersects(box) or not _readable(img) or not wait and not PDFText.known(img.pdf_global_path, img.pdf_page_index):
			continue
		var words := _words(i)
		for k in words.size():
			var r := _on_note(img, words[k][1])
			if not box.intersects(r):
				continue
			var n := 0
			for q: float in [0.1, 0.3, 0.5, 0.7, 0.9]:
				if Geometry2D.is_point_in_polygon(Vector2(r.position.x + r.size.x * q, r.get_center().y), poly):
					n += 1
			if n >= 2:
				out.append(Vector2i(i, k))
	return out


## Selects the text inside a loop, or along a line that was drawn through it. False: there is none.
func pick_in(poly: PackedVector2Array, path: PackedVector2Array, least := 1) -> bool:
	var got := _inside(poly, true)
	var along := _along(path)
	if not along.is_empty() and along[2] - along[1] + 1 > got.size():
		got = []
		for k in range(along[1], along[2] + 1):
			got.append(Vector2i(along[0], k))
	return got.size() >= least and _pick_these(got)


## Highlights the text inside a loop right away.
func mark_in(poly: PackedVector2Array, path: PackedVector2Array) -> bool:
	if Tuning.hl_text < 0.5 or not pick_in(poly, path):
		return false
	var list := rects()
	clear()
	mark_rects(list)
	return true


## A tap with the selection tool: on a highlight of text it selects that, the second one on the same
## place selects a word and the third the line.
func tap(w: Vector2) -> bool:
	if Tuning.lasso_text < 0.5 or pages().is_empty():
		return false
	var now := Time.get_ticks_msec()
	_taps = _taps + 1 if now - _tap_msec < 450 and w.distance_to(_tap_at) * c.zoom < 16.0 else 1
	_tap_msec = now
	_tap_at = w
	if _taps == 1:
		return pick_mark_at(w)
	var at := word_at(w)
	if at.x < 0:
		return false
	if _taps == 2:
		pick_word(at)
	else:
		pick_line(at)
	return true


func text() -> String:
	var out := PackedStringArray()
	for e: Array in _parts():
		if not e[1].is_empty():
			out.append(PDFText.say(e[1], 0, e[1].size() - 1))
	return "\n".join(out)


## The selected lines as rectangles on the note
func rects() -> Array[Rect2]:
	if not _lines_ok:
		_lines_ok = true
		_lines = []
		for e: Array in _parts():
			for r in PDFText.rects(e[1], 0, e[1].size() - 1):
				_lines.append([e[0], r])
	var out: Array[Rect2] = []
	if has():
		for e: Array in _lines:
			out.append(_on_note(pages()[e[0]], e[1]))
	return out


static func _on_note(img: NoteImage, r: Rect2) -> Rect2:
	return Rect2(img.rect.position + r.position * img.rect.size, r.size * img.rect.size)


# ---------------------------------------------------------------- Selecting

## True when the event was meant for the text. Everything else still moves the page.
func input(ev: InputEvent) -> bool:
	if not on:
		return _input_beside(ev)
	if ev is InputEventKey:
		return false
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if _held and ev.index != _finger:
				# A second finger: this is about moving the page after all.
				_let_go()
				_show_bar()
				var first := _press
				_press = null
				if first != null:
					c._handle_screen_touch(first)
				return false
			if _begin(ev.position):
				_finger = ev.index
				_press = ev
				return true
			return false
		if _held and ev.index == _finger:
			_end()
			return true
		return false
	if ev is InputEventScreenDrag:
		if _held and ev.index == _finger:
			_drag(ev.position)
			return true
		return false
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			if ev.double_click and has() and _some.is_empty():
				pick_line(_span()[0])
				return true
			return _begin(ev.position)
		if _held:
			_end()
			return true
		return false
	if ev is InputEventMouseMotion:
		if _held:
			_drag(ev.position)
			return true
		c.mouse_default_cursor_shape = Control.CURSOR_IBEAM if word_at(c.to_world(ev.position)).x >= 0 else Control.CURSOR_ARROW
	return false


# Text is selected while another tool is in use: only its two ends can be held.
func _input_beside(ev: InputEvent) -> bool:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if _held:
				_let_go()
				_show_bar()
				return false
			if _take_knob(ev.position):
				_finger = ev.index
				return true
			return false
		if _held and ev.index == _finger:
			_end()
			return true
		return false
	if ev is InputEventScreenDrag:
		if _held and ev.index == _finger:
			_drag(ev.position)
			return true
		return false
	if ev.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			if _take_knob(ev.position):
				return true
			if c.current_tool == c.Tool.LASSO_SELECT:
				return false
			clear()
			_swallow = true
			return true
		if _held:
			_end()
			return true
		if _swallow:
			_swallow = false
			return true
	if ev is InputEventMouseMotion:
		if _held:
			_drag(ev.position)
			return true
		return _swallow
	return false


func wants_input() -> bool:
	return on or _swallow or has()


func _take_knob(p: Vector2) -> bool:
	var ends := _knobs()
	var near := 26.0
	var which := -1
	for i in ends.size():
		if p.distance_to(ends[i]) < near:
			near = p.distance_to(ends[i])
			which = i
	if which < 0:
		return false
	var s := _span()
	_some = []
	_from = s[1 - which]
	_to = s[which]
	_hold(p)
	return true


func _hold(p: Vector2) -> void:
	_held = true
	_at = p
	_hide_bar()
	if not c.get_tree().process_frame.is_connected(_at_edge):
		c.get_tree().process_frame.connect(_at_edge)


func _let_go() -> void:
	_held = false
	if c.is_inside_tree() and c.get_tree().process_frame.is_connected(_at_edge):
		c.get_tree().process_frame.disconnect(_at_edge)


# Held at the upper or lower edge, the page moves along.
func _at_edge() -> void:
	if not _held:
		_let_go()
		return
	var top := 70.0
	var by := minf(0.0, _at.y - top) + maxf(0.0, _at.y - (c.view_px.y - 50.0))
	if absf(by) < 1.0:
		return
	c.origin.y += clampf(by, -60.0, 60.0) * 9.0 * c.get_process_delta_time() / maxf(c.zoom, 0.01)
	c._refresh_navigation()
	_drag(_at)


const PdfLinks := preload("res://pdf_links.gd")
var _press_at := Vector2.INF            # where a press began that may be a tap on a link


func _begin(p: Vector2) -> bool:
	_press_at = Vector2.INF
	if _take_knob(p):
		return true
	var w := word_at(c.to_world(p))
	if w.x < 0:
		if has():
			clear()
			return true
		return false
	_press_at = p if not has() else Vector2.INF
	_some = []
	_from = w
	_to = w
	_hold(p)
	c.overlay.queue_redraw()
	return true


func _drag(p: Vector2) -> void:
	_at = p
	var w := word_at(c.to_world(p), true)
	if w.x >= 0 and w != _to:
		_to = w
		c.overlay.queue_redraw()


func _end() -> void:
	if _press_at != Vector2.INF and _at.distance_to(_press_at) < 6.0 and not PdfLinks.at(c, c.to_world(_press_at)).is_empty():
		var p := _press_at
		_let_go()
		clear()
		PdfLinks.tap(c, p)
		return
	_let_go()
	_press = null
	_chosen()


func _knobs() -> Array[Vector2]:
	if _held:
		return []
	return _ends()


func _ends() -> Array[Vector2]:
	var list := rects()
	if list.is_empty():
		return []
	return [c.to_screen(list[0].position) - Vector2(0, 7), c.to_screen(list[-1].end) + Vector2(0, 7)]


# ---------------------------------------------------------------- What to do with it

func _hide_bar() -> void:
	if _bar != null:
		_bar.visible = false


func _show_bar() -> void:
	c.overlay.queue_redraw()
	if not has():
		return
	if _bar == null:
		_make_bar()
	_sync_bar()
	place_bar()
	Motion.pop_in(_bar)


const PdfLatex := preload("res://pdf_latex.gd")


func copy_latex() -> void:
	var all: Array = []
	for e: Array in _parts():
		all.append(PdfLatex.make(e[1]))
	DisplayServer.clipboard_set("\n".join(all))
	clear()


func _make_bar() -> void:
	_bar = c.make_bar([["copy", "Copy", copy], ["formula", "", copy_latex], ["highlighter", "Highlight", func(): put("mark")], ["underline", "", func(): put("under")], ["strikethrough", "", func(): put("strike")],
		["eraser", "", func(): put("remove")], ["select_all", "", func(): select_page(_to.x)], ["close", "", clear]])
	var row: Control = _bar.get_child(0)
	var names := ["copy", "latex", "mark", "under", "strike", "remove", "page", "close"]
	var tips := ["", "Copy as LaTeX", "", "Underline", "Strike Through", "Remove Highlight", "Select the Whole Page", "Close"]
	for i in names.size():
		_bar_btn[names[i]] = row.get_child(i)
		(row.get_child(i) as Button).tooltip_text = tips[i]
	var both := VBoxContainer.new()
	both.add_theme_constant_override("separation", 6)
	_bar.remove_child(row)
	_bar.add_child(both)
	both.add_child(row)
	_dots = HBoxContainer.new()
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.add_theme_constant_override("separation", 4)
	both.add_child(_dots)


func _sync_bar() -> void:
	if _bar == null:
		return
	(_bar_btn["remove"] as Button).visible = not marks().is_empty()
	(_bar_btn["latex"] as Button).visible = _parts().any(func(e: Array) -> bool: return PdfLatex.worth(e[1]))
	var now := color_index()
	var cols: Array[Color] = c.colors.slice(0, 9)
	var key := "%s%d%s" % [cols, now, c._paper_is_dark() if c.has_method("_paper_is_dark") else false]
	if key != _dots_key:
		_dots_key = key
		for ch in _dots.get_children():
			_dots.remove_child(ch)
			ch.queue_free()
		for i in cols.size():
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(34, 34) if UiIcons.touch_ui() else Vector2(28, 28)
			for st in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
			b.tooltip_text = "Highlight in This Color"
			b.draw.connect(func():
				var mid := b.size * 0.5
				var rad := minf(mid.x, mid.y) - 5.0
				if i == now:
					b.draw_circle(mid, rad + 3.5, c._get_sel_accent(1.0), false, 2.0, true)
				b.draw_circle(mid, rad, c._display_color(cols[i]), true, -1.0, true)
				b.draw_circle(mid, rad, Color(0.5, 0.5, 0.5, 0.6), false, 1.0, true)
			)
			b.pressed.connect(func(): put_color(i))
			_dots.add_child(b)
	_bar.reset_size()


func place_bar() -> void:
	if _bar == null or not has() or _held:
		return
	var box := Rect2()
	for r in rects():
		var s := Rect2(c.to_screen(r.position), r.size * c.zoom)
		box = s if not box.has_area() else box.merge(s)
	box = c.glass_rect(box)
	_bar.visible = box.intersects(Rect2(Vector2.ZERO, c.size))
	var m := _bar.get_combined_minimum_size()
	if _bar.size != m:
		_bar.size = m
	var y := box.position.y - m.y - 24.0
	if y < 150.0:
		# Up there is the toolbar.
		y = minf(box.end.y + 24.0, c.size.y - m.y - 60.0)
	_bar.position = Vector2(clampf(box.get_center().x - m.x * 0.5, 8.0, maxf(8.0, c.size.x - m.x - 8.0)), maxf(56.0, y)).round()


func copy() -> void:
	DisplayServer.clipboard_set(text())
	clear()


## The color the toolbar shows while text is selected: the one it is marked in, or the highlighter's.
func color_index() -> int:
	var wide := {}
	var all := 0.0
	for r in rects():
		all += r.size.x
	for main: bool in [true, false]:
		for e: Array in marks():
			if (e[1] == "mark") != main:
				continue
			var i: int = c._find_palette_color_index((e[0] as Stroke).color)
			var b := _box(e[0])
			for r in rects():
				if i >= 0 and _kind(b, r) != "":
					wide[i] = float(wide.get(i, 0.0)) + minf(b.end.x, r.end.x) - maxf(b.position.x, r.position.x)
		for i: int in wide:
			if wide[i] > all * 0.5:
				return i
		wide.clear()
	return c.highlighter_color_index


## A color was chosen in the toolbar: marked text gets it, and the highlighter uses it from now on.
func take_color(i: int) -> void:
	c.highlighter_color_index = i
	if not marks().is_empty():
		_paint(rects(), "color")
	_sync_bar()


## A color was tapped in the bar at the text: marks the text in it.
func put_color(i: int) -> void:
	c.highlighter_color_index = i
	_paint(rects(), "mark" if marks().is_empty() else "color")
	_sync_bar()
	changed.emit()


func put(what: String) -> void:
	c.highlighter_color_index = color_index()
	_paint(rects(), what)
	_sync_bar()
	changed.emit()


## Highlights lines of text, all as one step to undo.
func mark_rects(list: Array[Rect2]) -> void:
	_paint(list, "mark")


# ---------------------------------------------------------------- Marks on text

# Only the outline of the shape: the bounds of a stroke have some room added.
static func _box(s: Stroke) -> Rect2:
	var r := Rect2(s.points[0], Vector2.ZERO)
	for p in s.points:
		r = r.expand(p)
	return r


## Made by marking text: a rounded rectangle
static func is_mark(s: Stroke) -> bool:
	if not (s.is_highlighter and s.is_hull and s.points.size() == 20 and s.shape_type == ""):
		return false
	var b := _box(s)
	var twice := 0.0
	for i in 20:
		twice += (s.points[i] - b.position).cross(s.points[(i + 1) % 20] - b.position)
	return absf(twice) * 0.5 > b.get_area() * 0.9


# What a shape at this place is for a line of text: "mark", "under", "strike" or nothing
static func _kind(b: Rect2, line: Rect2) -> String:
	var h := line.size.y
	var y := (b.get_center().y - line.position.y) / maxf(h, 0.001)
	if minf(b.end.x, line.end.x) - maxf(b.position.x, line.position.x) < minf(h * 0.3, b.size.x * 0.3):
		return ""
	if b.size.y < h * 0.35:
		return "strike" if y > 0.25 and y < 0.75 else ("under" if y >= 0.75 and y < 1.25 else "")
	return "mark" if b.size.y < h * 2.2 and y > 0.0 and y < 1.0 else ""


# Every highlight that lies on these lines: [stroke, kind, line]
func _marks_on(list: Array[Rect2], among: Array) -> Array:
	var out: Array = []
	for s: Stroke in among:
		var b := _box(s)
		var mark := is_mark(s)
		for r in list:
			var k := _kind(b, r)
			# Drawn by hand: only if most of it is on the text
			if k == "" or not mark and (k != "mark" or minf(b.end.x, r.end.x) - maxf(b.position.x, r.position.x) < b.size.x * 0.5):
				continue
			out.append([s, k, r])
			break
	return out


func _highlights_near(list: Array[Rect2]) -> Array:
	var out: Array = []
	if list.is_empty():
		return out
	var area := list[0]
	for r in list:
		area = area.merge(r)
	area = area.grow(list[0].size.y)
	for s: Stroke in c.strokes:
		if s.is_highlighter and s.shape_type == "" and not s.points.is_empty() and s.bounds.intersects(area) and c.is_item_editable(s):
			out.append(s)
	return out


func marks() -> Array:
	if not has():
		return []
	var key := "%s%s%d|%d|%d|%d" % [_from, _to, _some.size(), c.strokes.size(), c.undo_stack.size(), c.redo_stack.size()]
	if key != _marks_key:
		_marks_key = key
		var list := rects()
		_marks = _marks_on(list, _highlights_near(list))
	return _marks


## Selects the text below a highlight.
func pick_mark_at(w: Vector2) -> bool:
	for i in range(c.strokes.size() - 1, -1, -1):
		var s: Stroke = c.strokes[i]
		if s.is_highlighter and s.is_hull and s.bounds.has_point(w) and is_mark(s) and c.is_item_editable(s) and _box(s).grow(3.0 / c.zoom).has_point(w):
			return pick_mark(s)
	return false


func pick_mark(s: Stroke) -> bool:
	var all: Array[Rect2] = []
	for o: Stroke in c.strokes:
		if o == s or s.group_id != "" and o.group_id == s.group_id and is_mark(o):
			all.append(_box(o))
	var got: Array[Vector2i] = []
	var list := pages()
	for i in list.size():
		var img: NoteImage = list[i]
		var here := all.filter(func(b: Rect2) -> bool: return b.intersects(img.rect))
		if here.is_empty():
			continue
		var words := _words(i)
		for k in words.size():
			var r := _on_note(img, words[k][1])
			for b: Rect2 in here:
				if minf(b.end.x, r.end.x) - maxf(b.position.x, r.position.x) > r.size.x * 0.5 and _kind(b, r) != "":
					got.append(Vector2i(i, k))
					break
	return _pick_these(got)


func _make(r: Rect2, col: Color, opacity: float, gid: String) -> Stroke:
	var hl := Stroke.new()
	hl.layer_id = c.active_layer_id
	hl.color = col
	hl.opacity = opacity
	hl.is_highlighter = true
	hl.is_hull = true
	hl.group_id = gid
	hl.points = _round(r, minf(r.size.y * 0.2, r.size.x * 0.4))
	hl.widths.resize(hl.points.size())
	hl.widths.fill(1.0)
	hl.finalize()
	return hl


# Marks, colors or clears lines of text. What was marked there before gives way, so that nothing lies on top of
# each other, and what reaches beyond the lines stays as it was.
func _paint(list: Array[Rect2], what: String) -> void:
	if list.is_empty():
		return
	var again: bool = what == "color" and not _last.is_empty() and not c.undo_stack.is_empty() and is_same(c.undo_stack[-1], _last) and Time.get_ticks_msec() - _last_msec < 800
	if again:
		c._undo_ops(c.undo_stack.pop_back()["ops"])
	var col: Color = c._safe_color(c.highlighter_color_index)
	var gid := "hl_%d_%d" % [Time.get_ticks_usec(), randi() % 100000] if list.size() > 1 else ""
	var near := _highlights_near(list)
	var ops: Array = []
	for r in list:
		var h := r.size.y
		var fresh := r.grow_individual(h * 0.12, h * 0.14, h * 0.12, h * 0.14)
		if what == "under":
			fresh = Rect2(r.position.x, r.end.y - h * 0.02, r.size.x, maxf(h * 0.09, 0.8))
		elif what == "strike":
			fresh = Rect2(r.position.x, r.position.y + h * 0.5, r.size.x, maxf(h * 0.09, 0.8))
		for e: Array in _marks_on([r], near):
			var s: Stroke = e[0]
			if what in ["mark", "under", "strike"] and (e[1] != what or not is_mark(s)):
				continue
			var new: Array = []
			if not is_mark(s):
				if what == "color":
					var o: Stroke = c._clone_stroke(s)
					o.color = col
					o._stale = true
					new.append(o)
			else:
				var b := _box(s)
				var from := maxf(b.position.x, fresh.position.x)
				var to := minf(b.end.x, fresh.end.x)
				if what == "color":
					# Only a sliver would be left: take it along.
					from = b.position.x if from - b.position.x < h * 0.6 else from
					to = b.end.x if b.end.x - to < h * 0.6 else to
					new.append(_make(Rect2(from, b.position.y, to - from, b.size.y), col, s.opacity, gid))
				elif what == e[1] and s.color.is_equal_approx(col) and is_equal_approx(s.opacity, _opacity(what)):
					# The same color: both become one.
					var end := maxf(fresh.end.x, b.end.x)
					fresh.position.x = minf(fresh.position.x, b.position.x)
					fresh.size.x = end - fresh.position.x
					from = b.position.x
					to = b.end.x
				for part: Vector2 in [Vector2(b.position.x, from), Vector2(to, b.end.x)]:
					if part.y - part.x > h * 0.6:
						new.append(_make(Rect2(part.x, b.position.y, part.y - part.x, b.size.y), s.color, s.opacity, s.group_id))
			for o: Stroke in new:
				o.layer_id = s.layer_id
				o.hl_layer = s.hl_layer
			var si: int = c._find_stroke(s)
			var oi: int = c._find_in_order(s)
			if si < 0 or oi < 0:
				continue
			c._swap_strokes([s], new, si, oi)
			ops.append({"k": "s", "old": [s], "new": new, "i": si, "o": oi})
			near.erase(s)
			if what != "color":
				near.append_array(new)
		if what in ["mark", "under", "strike"]:
			var hl := _make(fresh, col, _opacity(what), gid)
			c.strokes.append(hl)
			c._insert_highlight_in_draw_order(hl)
			ops.append({"k": "s", "old": [], "new": [hl], "i": c.strokes.size() - 1, "o": c.draw_order.find(hl)})
	if ops.is_empty():
		return
	_last = {"type": "ops", "ops": ops}
	_last_msec = Time.get_ticks_msec()
	c.undo_stack.append(_last)
	c.redo_stack.clear()
	c.mark_content_dirty()
	c._invalidate_render_batches()
	c._refresh()


func _opacity(what: String) -> float:
	return c.highlighter_opacity if what == "mark" else 1.0


static func _round(r: Rect2, rad: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 4:
		var mid := Vector2(r.end.x - rad if i in [0, 3] else r.position.x + rad, r.end.y - rad if i < 2 else r.position.y + rad)
		for k in 5:
			out.append(mid + Vector2(rad, 0.0).rotated((i + k / 4.0) * PI * 0.5))
	return out


## The lines of text a highlighter stroke runs along, or nothing if it was not meant for text.
func under_stroke(s: Stroke) -> Array[Rect2]:
	var none: Array[Rect2] = []
	if Tuning.hl_text < 0.5:
		return none
	var a := _along(s.points)
	if a.is_empty():
		return none
	return [_on_note(pages()[a[0]], PDFText.rects(_words(a[0]), a[1], a[2])[0])]


# The words a flat line runs along: [page, first, last], or nothing
func _along(pts: PackedVector2Array) -> Array:
	if pts.size() < 2 or not PDFText.can():
		return []
	var mn := pts[0]
	var mx := mn
	for p in pts:
		mn = mn.min(p)
		mx = mx.max(p)
	if mx.x - mn.x < (mx.y - mn.y) * 1.5:
		return []
	var mid := (mn.y + mx.y) * 0.5
	var list := pages()
	for i in list.size():
		var img: NoteImage = list[i]
		if not img.rect.has_point(pts[0]):
			continue
		if not img.rect.grow(20.0).has_point(pts[-1]):
			return []
		var words := _words(i)
		# Along one line: the words the stroke covers for the most part
		var first := -1
		var last := -1
		for k in words.size():
			var r := _on_note(img, words[k][1])
			if mid < r.position.y - r.size.y * 0.35 or mid > r.end.y + r.size.y * 0.35 or mx.y - mn.y > r.size.y * 1.5:
				continue
			var cover := minf(mx.x, r.end.x) - maxf(mn.x, r.position.x)
			if cover < minf(r.size.x * 0.35, r.size.y * 1.5):
				continue
			if first < 0:
				first = k
			elif not PDFText.same_line(words[last][1], words[k][1]):
				# Between two lines: the closer one
				var was := _on_note(img, words[last][1])
				if absf(r.get_center().y - mid) >= absf(was.get_center().y - mid):
					continue
				first = k
			last = k
		if first < 0:
			return []
		var got := PDFText.rects(words, first, last)
		if got.size() != 1:
			return []
		var line := _on_note(img, got[0])
		# Far longer than the text: a line under or beside it, not a mark.
		if mn.x < line.position.x - line.size.y * 3.0 or mx.x > line.end.x + line.size.y * 3.0:
			return []
		return [i, first, last]
	return []


# ---------------------------------------------------------------- Drawing

func draw(on_what: CanvasItem) -> void:
	var view := Rect2(Vector2.ZERO, c.view_px)
	for i in hits.size():
		var h: Array = hits[i]
		for r: Rect2 in h[1]:
			var w := _on_note(h[0], r) if h[0] is NoteImage else r
			var s := Rect2(c.to_screen(w.position), w.size * c.zoom).grow(2.0)
			if view.intersects(s):
				on_what.draw_rect(s, Color(1.0, 0.55, 0.0, 0.45) if i == hit else Color(1.0, 0.85, 0.1, 0.32))
				if i == hit:
					on_what.draw_rect(s, Color(0.95, 0.4, 0.0), false, 2.0)
	_draw_loop(on_what)
	if not has():
		return
	var tint := _tint()
	var acc: Color = c._get_sel_accent(1.0)
	var marked: Array[Rect2] = []
	if not _held:
		for e: Array in marks():
			if e[1] == "mark":
				marked.append(_box(e[0]))
	var list := rects()
	for r in list:
		var s := Rect2(c.to_screen(r.position), r.size * c.zoom).grow_individual(1.0, 2.0, 1.0, 2.0)
		if not view.intersects(s):
			continue
		var covered := 0.0
		for b in marked:
			if _kind(b, r) == "mark":
				covered += minf(b.end.x, r.end.x) - maxf(b.position.x, r.position.x)
		if covered < r.size.x * 0.6:
			on_what.draw_rect(s, tint)
		else:
			# Marked already: its color stays visible.
			on_what.draw_rect(s.grow(1.0), Color(acc, 0.9), false, 1.5)
	if list.is_empty():
		return
	var ends := _ends()
	for i in 2:
		var r: Rect2 = list[0] if i == 0 else list[-1]
		var x: float = ends[i].x
		on_what.draw_line(Vector2(x, c.to_screen(r.position).y - 2.0), Vector2(x, c.to_screen(r.end).y + 2.0), acc, 2.5)
		on_what.draw_circle(ends[i], 7.0, acc, true, -1.0, true)
		on_what.draw_circle(ends[i], 3.0, Color.WHITE, true, -1.0, true)


# Selected text looks the way it will look highlighted.
func _tint() -> Color:
	return Color(c._display_color(c._safe_color(c.highlighter_color_index)), clampf(c.highlighter_opacity, 0.35, 0.6))


# While the loop is drawn, the words inside it show already.
func _draw_loop(on_what: CanvasItem) -> void:
	if not c.lasso_active or not c.lasso_dragged or pages().is_empty():
		return
	var marking: bool = c.current_tool == c.Tool.HULL_HIGHLIGHTER
	if not marking and c.current_tool != c.Tool.LASSO_SELECT or (Tuning.hl_text if marking else Tuning.lasso_text) < 0.5:
		return
	var pts: PackedVector2Array = c.lasso_points
	if pts.size() < 2:
		return
	var key := hash([pts.size(), pts[-1]])
	if key != _loop_key:
		_loop_key = key
		_loop_rects = []
		var poly := pts
		if not marking and c.selection_rect_mode:
			poly = PackedVector2Array([pts[0], Vector2(pts[1].x, pts[0].y), pts[1], Vector2(pts[0].x, pts[1].y)])
		var box := Rect2(poly[0], Vector2.ZERO)
		for p in poly:
			box = box.expand(p)
		if c._collect_candidate_strokes_in_rect(box, true, false).is_empty():
			var by_page := {}
			for v in _inside(poly, false):
				(by_page.get_or_add(v.x, []) as Array).append(_words(v.x)[v.y])
			for i: int in by_page:
				for r in PDFText.rects(by_page[i], 0, by_page[i].size() - 1):
					_loop_rects.append(_on_note(pages()[i], r))
	for r in _loop_rects:
		on_what.draw_rect(Rect2(c.to_screen(r.position), r.size * c.zoom).grow_individual(1.0, 2.0, 1.0, 2.0), _tint())

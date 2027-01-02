extends PanelContainer
## Finds text in the open note: in PDFs, in text boxes and in handwriting that was read.

const PDFText := preload("res://pdf_text.gd")
const Handwriting := preload("res://handwriting.gd")

signal closed

var c: Control
var _edit: LineEdit
var _count: Label
var _wait: Timer
var _job := -1
var _lock := Mutex.new()
var _got: Array = []                     # found by the thread, not yet shown
var _turn := 0
var _busy := false
var _no_text := false
var _first := true


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	_edit = LineEdit.new()
	_edit.placeholder_text = "Find in this note"
	_edit.custom_minimum_size = Vector2(210, 34)
	_edit.clear_button_enabled = true
	row.add_child(_edit)
	_count = Label.new()
	_count.custom_minimum_size.x = 76
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_count)
	for e: Array in [["chevron_up", "Previous", func(): step(-1)], ["chevron_down", "Next", func(): step(1)], ["close", "Close", close]]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(36, 34)
		b.tooltip_text = e[1]
		UiIcons.apply_button_icon(b, e[0], 16.0)
		b.pressed.connect(e[2])
		row.add_child(b)
	_wait = Timer.new()
	_wait.one_shot = true
	_wait.wait_time = 0.2
	_wait.timeout.connect(_search)
	add_child(_wait)
	_edit.text_changed.connect(func(_t: String): _wait.start())
	_edit.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed:
			if ev.keycode in [KEY_ENTER, KEY_KP_ENTER]:
				step(-1 if ev.shift_pressed else 1)
				_edit.accept_event()
			elif ev.keycode == KEY_ESCAPE:
				close()
				_edit.accept_event()
	)


func _ready() -> void:
	set_process(false)


func open(canvas: Control, what := "") -> void:
	if c != null and c != canvas and is_instance_valid(c):
		_clear()
	c = canvas
	visible = true
	if what != "":
		_edit.text = what
	_edit.grab_focus()
	_edit.select_all()
	if _edit.text != "":
		_search()


func close() -> void:
	visible = false
	set_process(false)
	_wait.stop()
	_turn += 1
	_clear()
	_edit.release_focus()
	closed.emit()


func _clear() -> void:
	if c != null and is_instance_valid(c):
		c.text_pick.hits = []
		c.text_pick.hit = -1
		c.overlay.queue_redraw()


func _exit_tree() -> void:
	_turn += 1
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1


func _search() -> void:
	_clear()
	_turn += 1
	_first = true
	_no_text = false
	_busy = false
	_lock.lock()
	_got = []
	_lock.unlock()
	_count.text = ""
	var q := _edit.text.strip_edges()
	if q == "" or c == null or not is_instance_valid(c):
		return
	var low := q.to_lower()
	var found: Array = []
	for t: NoteText in c.texts:
		var all := t.text.to_lower()
		var p := all.find(low)
		while p >= 0:
			found.append([t, _in_text(t, p, p + low.length()), t.position.y])
			p = all.find(low, p + low.length())
	for rects: Array in Handwriting.find(c.ink_words, low):
		found.append([null, rects, rects[0].position.y])
	c.text_pick.hits = found
	var todo: Array = []
	for img: NoteImage in c._cached_pdf_pages:
		if img.is_pdf_page and img.pdf_global_path != "" and is_zero_approx(img.rotation):
			todo.append([img, img.pdf_global_path, img.pdf_page_index, img.rect.position.y])
	_busy = not todo.is_empty() and PDFText.can()
	set_process(_busy)
	if _busy:
		if _job >= 0:
			WorkerThreadPool.wait_for_task_completion(_job)
		_got = []
		var turn := _turn
		_job = WorkerThreadPool.add_task(func():
			var some := false
			for e: Array in todo:
				if turn != _turn:
					return
				var words := PDFText.words(e[1], e[2])
				some = some or not words.is_empty()
				var here: Array = []
				for m: Array in PDFText.find(words, low):
					here.append([e[0], PDFText.rects(words, m[0], m[1]), e[3]])
				if not here.is_empty():
					_lock.lock()
					_got.append_array(here)
					_lock.unlock()
			_no_text = not some
			_busy = false
		)
	_show()


static func _in_text(t: NoteText, a: int, b: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for l in t.layout_lines:
		var x := maxi(a, int(l["char_start"]))
		var y := mini(b, int(l["char_end"]))
		if y > x:
			var from := t.get_char_x_in_line(l, x)
			out.append(Rect2(t.position + Vector2(from, float(l["y"])), Vector2(maxf(2.0, t.get_char_x_in_line(l, y) - from), float(l["height"]))))
	return out


func _process(_d: float) -> void:
	if not visible or c == null or not is_instance_valid(c):
		set_process(false)
		return
	var still_busy := _busy
	_lock.lock()
	var got := _got
	if not got.is_empty():
		_got = []
	_lock.unlock()
	if not got.is_empty():
		c.text_pick.hits.append_array(got)
		_show()
	elif _count.has_meta("busy") != _busy:
		_show()
	if not still_busy and got.is_empty():
		set_process(false)


func _show() -> void:
	var p: RefCounted = c.text_pick
	if _busy:
		_count.set_meta("busy", true)
	else:
		_count.remove_meta("busy")
	if _first and not p.hits.is_empty():
		# Begin with what is on the screen or below it.
		_first = false
		p.hit = 0
		for i in p.hits.size():
			if float(p.hits[i][2]) + (p.hits[i][0].rect.size.y if p.hits[i][0] is NoteImage else 0.0) >= c.origin.y:
				p.hit = i
				break
		_go()
	if p.hits.is_empty():
		_count.text = "..." if _busy else ("No Text" if _no_text and c.texts.is_empty() else "Nothing")
		_count.tooltip_text = "This PDF is a scan and has no text in it" if _no_text else ""
	else:
		_count.text = "%d of %d%s" % [p.hit + 1, p.hits.size(), "+" if _busy else ""]
	c.overlay.queue_redraw()


func step(by: int) -> void:
	if _wait.time_left > 0.0:
		_wait.stop()
		_search()
		return
	if not is_instance_valid(c) or c.text_pick.hits.is_empty():
		return
	c.text_pick.hit = posmod(c.text_pick.hit + by, c.text_pick.hits.size())
	_first = false
	_go()
	_show()


func _go() -> void:
	var h: Array = c.text_pick.hits[c.text_pick.hit]
	var r: Rect2 = h[1][0] if not h[1].is_empty() else Rect2()
	if h[0] is NoteImage:
		r = c.text_pick._on_note(h[0], r)
	var see := Rect2(c.origin, c.view_px / c.zoom).grow_individual(-20.0 / c.zoom, -130.0 / c.zoom, -20.0 / c.zoom, -60.0 / c.zoom)
	if see.encloses(r):
		return
	var to: Vector2 = c.origin
	if r.position.x < see.position.x or r.end.x > see.end.x:
		to.x = r.get_center().x - c.view_px.x * 0.5 / c.zoom
	if r.position.y < see.position.y or r.end.y > see.end.y:
		to.y = r.get_center().y - c.view_px.y * 0.4 / c.zoom
	c.animate_view_to(to, c.zoom)

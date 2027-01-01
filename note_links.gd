extends PanelContainer
## Links from one note to another. In the text they are ordinary links with an address such as note:Folder%2FTitle#1250,
## where the number is the height on the page. This is also the small window that opens after typing [[, to pick a note.

const Motion := preload("res://motion.gd")
const PopupSheet := preload("res://popup_sheet.gd")
const HEAD := "note:"

signal picked(folder: String, title: String)
signal closed


# ---------------------------------------------------------------- Addresses

static func address(folder: String, title: String, y := NAN) -> String:
	return HEAD + (folder + "/" + title).uri_encode() + ("" if is_nan(y) else "#%d" % roundi(y))


## As Markdown, for the clipboard. Pasted into a text or onto the page it becomes a link.
static func as_text(folder: String, title: String, y := NAN, name_ := "") -> String:
	return "[%s](%s)" % [(name_ if name_ != "" else title).replace("[", "(").replace("]", ")").replace("\n", " "), address(folder, title, y)]


static func is_one(url: String) -> bool:
	return url.begins_with(HEAD)


## Whether a text holds links to notes, so that it is read as Markdown even where that is switched off.
static func has_some(t: String) -> bool:
	return "](" + HEAD in t


## [folder, title, height or NAN]
static func parts(url: String) -> Array:
	var rest := url.trim_prefix(HEAD)
	var y := NAN
	var at := rest.rfind("#")
	if at >= 0:
		if rest.substr(at + 1).is_valid_float():
			y = rest.substr(at + 1).to_float()
		rest = rest.left(at)
	var key := rest.uri_decode()
	return [key.get_base_dir(), key.get_file(), y] if "/" in key else ["", key, y]


## The link at a place on the page, as [address, the text it is in]. Empty: none
static func at(c: Control, p: Vector2) -> Array:
	var t: NoteText = c._find_text_at(p)
	if t == null or not t.fine or t.text.is_empty():
		return []
	var i := t.get_char_index_at_local_point(p - t.position)
	for k: int in [i, i - 1]:
		if k >= 0 and k < t.text.length():
			var r: Dictionary = t._run_at(k)
			if r.has("link"):
				# The index is that of the closest letter, which may be far away.
				var l: Dictionary = t.layout_lines[t.get_line_index_for_char(k)]
				var x := p.x - t.position.x
				if x >= t.get_char_x_in_line(l, k) - 6.0 / c.zoom and x <= t.get_char_x_in_line(l, k + 1) + 6.0 / c.zoom:
					return [str(r["link"]), t]
	return []


## Follows the link in a text below this point of the screen. False: there is none.
static func tap(c: Control, screen_p: Vector2) -> bool:
	var l := at(c, c.to_world(screen_p))
	if l.is_empty():
		return false
	var url: String = l[0]
	var items: Array = [["open", "book_open", "Open"], ["beside", "split_v", "Open Beside"]] if is_one(url) else [["open", "link", "Open"], ["copy", "copy", "Copy Address"]]
	var name_: String = parts(url)[1] if is_one(url) else url.trim_prefix("https://").trim_prefix("http://").trim_prefix("mailto:").trim_suffix("/")
	var s := PopupSheet.open(c, Rect2(c.global_position + screen_p, Vector2.ZERO), c._cached_ui_theme_pal, items, [], "", name_.left(46) + ("..." if name_.length() > 46 else ""))
	s.chosen.connect(func(id: String) -> void:
		if id == "copy":
			DisplayServer.clipboard_set(url)
		elif is_one(url):
			c.note_link_followed.emit(url, id == "beside")
		else:
			RichNoteTextEditor.open_link(url)
	)
	return true


# ---------------------------------------------------------------- Picking a note

var notes: Array = []                    # [folder, title], the ones used last first
var _edit: LineEdit
var _list: VBoxContainer
var _shown: Array = []
var _at := 0


func _init() -> void:
	custom_minimum_size.x = 300
	mouse_filter = Control.MOUSE_FILTER_STOP
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	add_child(col)
	_edit = LineEdit.new()
	_edit.placeholder_text = "Link to which note?"
	_edit.custom_minimum_size.y = 36
	_edit.text_changed.connect(func(_t: String) -> void:
		_at = 0
		_fill()
	)
	_edit.gui_input.connect(_on_key)
	col.add_child(_edit)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	col.add_child(_list)


func open(p_notes: Array, accent: Color) -> void:
	notes = p_notes
	_accent = accent
	_edit.text = ""
	_at = 0
	_fill()
	visible = true
	_edit.grab_focus()
	Motion.fade_in(self, Motion.NORMAL, 0.25)


var _accent := Color("3b82f6")


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func _fill() -> void:
	for b in _list.get_children():
		_list.remove_child(b)
		b.queue_free()
	var words := _edit.text.strip_edges().to_lower().split(" ", false)
	_shown = []
	for best: bool in [true, false]:
		for n: Array in notes:
			var t := str(n[1]).to_lower()
			var all := (str(n[0]).to_lower() + " " + t)
			var fits := true
			for w in words:
				fits = fits and w in all
			if fits and (words.is_empty() or t.begins_with(words[0])) == best and _shown.size() < 7:
				_shown.append(n)
	for i in _shown.size():
		var b := Button.new()
		b.text = _shown[i][1]
		b.tooltip_text = _shown[i][0]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 38
		b.flat = i != _at
		if i == _at:
			b.add_theme_color_override("font_color", _accent)
		b.pressed.connect(_pick.bind(i))
		_list.add_child(b)
	if _shown.is_empty():
		var l := Label.new()
		l.text = "No note with this name"
		l.modulate.a = 0.6
		_list.add_child(l)
	reset_size.call_deferred()


func _pick(i: int) -> void:
	if i < _shown.size():
		visible = false
		picked.emit(_shown[i][0], _shown[i][1])


func _on_key(ev: InputEvent) -> void:
	if not ev is InputEventKey or not ev.pressed:
		return
	match ev.keycode:
		KEY_ENTER, KEY_KP_ENTER, KEY_TAB:
			_pick(_at)
		KEY_ESCAPE:
			close()
		KEY_DOWN, KEY_UP:
			_at = posmod(_at + (1 if ev.keycode == KEY_DOWN else -1), maxi(1, _shown.size()))
			_fill()
		_:
			return
	_edit.accept_event()

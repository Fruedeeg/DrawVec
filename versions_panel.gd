extends ColorRect
## Looks through the earlier states of a note, to go back to one or open it next to the note.

const Versions := preload("res://note_versions.gd")
const TouchScroll := preload("res://touch_scroll.gd")
const Motion := preload("res://motion.gd")

signal restore_requested(file: String)
signal copy_requested(file: String)

var _path := ""
var _notes: NotesManager
var _card: PanelContainer
var _list: VBoxContainer
var _pic: TextureRect
var _says: Label
var _go: Button
var _copy: Button
var _picked := ""
var _rows := {}
var _mark: Callable
var _task := -1


func setup(notes: NotesManager, note_path: String, title: String, box: StyleBox, mark: Callable) -> void:
	_notes = notes
	_path = note_path
	_mark = mark
	color = Color(0, 0, 0, 0.4)
	z_index = 300
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", box)
	add_child(_card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_card.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var l := Label.new()
	l.text = "Older Versions of \"%s\"" % title
	l.add_theme_font_size_override("font_size", 18)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(l)
	var x := Button.new()
	x.flat = true
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(38, 34)
	UiIcons.apply_button_icon(x, "close", 16.0)
	x.pressed.connect(queue_free)
	head.add_child(x)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size.x = 210
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	sc.add_child(_list)
	TouchScroll.attach(sc)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 6)
	h.add_child(side)
	_pic = TextureRect.new()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(_pic)
	_says = Label.new()
	_says.modulate.a = 0.7
	_says.add_theme_font_size_override("font_size", 13)
	_says.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(_says)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	v.add_child(foot)
	_copy = _button(foot, "Open as a Copy", func(): copy_requested.emit(_picked))
	_go = _button(foot, "Go Back to This Version", func(): restore_requested.emit(_picked))
	resized.connect(_place)
	_fill()
	_place.call_deferred()
	Motion.pop_in(_card)


func _button(row: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = true
	b.custom_minimum_size.y = 42
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	row.add_child(b)
	return b


func _place() -> void:
	_card.size = Vector2(minf(820.0, size.x - 24.0), minf(600.0, size.y - 40.0))
	_card.position = ((size - _card.size) * 0.5).round()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		queue_free()


static func when(t: int) -> String:
	var off := int(Time.get_time_zone_from_system()["bias"]) * 60
	var now := int(Time.get_unix_time_from_system())
	var d := Time.get_datetime_dict_from_unix_time(t + off)
	var days := (now + off) / 86400 - (t + off) / 86400
	var clock := "%02d:%02d" % [d["hour"], d["minute"]]
	if days == 0:
		return "Today, " + clock
	if days == 1:
		return "Yesterday, " + clock
	const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d %s%s, %s" % [d["day"], MONTHS[int(d["month"]) - 1], "" if days < 300 else " %d" % d["year"], clock]


func _fill() -> void:
	var all := Versions.of(_path)
	if all.is_empty():
		_says.text = "None yet. One is kept every %d minutes while you work." % int(preload("res://tuning.gd").version_min)
		return
	for e: Dictionary in all:
		var b := Button.new()
		b.text = when(e["time"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 40
		if e["why"] != "":
			b.text += "  ·  " + ("Before Sync" if e["why"] == "sync" else "Before Going Back")
			b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(func(): _pick(e["file"]))
		_list.add_child(b)
		_rows[e["file"]] = b
	_pick(all[0]["file"])


func _pick(file: String) -> void:
	_picked = file
	_go.disabled = false
	_copy.disabled = false
	for k in _rows:
		_mark.call(_rows[k], k == file)
	_says.text = "..."
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
	_task = WorkerThreadPool.add_task(func():
		var tmp := ProjectSettings.globalize_path("user://.version_preview_%d.json" % (Time.get_ticks_usec()))
		var data := Versions.fitting(file, _path)
		var f := FileAccess.open(tmp, FileAccess.WRITE)
		if f == null:
			return
		f.store_buffer(data)
		f.close()
		var im := _notes._render_note_preview_image(tmp, 720, 720, {}, _path.get_base_dir())
		DirAccess.remove_absolute(tmp)
		var t := data.get_string_from_utf8()
		_show.call_deferred(file, im, [t.count("\"t\":\"s\""), t.count("\"t\":\"i\""), t.count("\"t\":\"t\"")])
	)


func _show(file: String, im: Image, n: Array) -> void:
	if file != _picked:
		return
	_pic.texture = ImageTexture.create_from_image(im) if im != null else null
	var parts := PackedStringArray()
	for i in 3:
		if n[i] > 0:
			parts.append("%d %s%s" % [n[i], ["stroke", "picture", "text"][i], "" if n[i] == 1 else "s"])
	_says.text = "  ·  ".join(parts) if not parts.is_empty() else "Empty"


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

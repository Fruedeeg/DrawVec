extends PanelContainer
## From a picture to a paper or a tip for the pens: crop, light and seams, with a view of what comes out.

signal finished(kind: String, id: String)

const Own := preload("res://brush_textures.gd")
const FineSlider := preload("res://fine_slider.gd")
const Motion := preload("res://motion.gd")
const VIEW := 192

var pal: Dictionary = {}
var kind := "paper"
var mark := Callable()
var _src: Image
var _little: Image
var _opts := {"zoom": 1.0, "bright": 0.0, "contrast": 0.0, "invert": false, "even": true, "seamless": true, "turn": 0}
var _view: Control
var _tex: ImageTexture
var _ink_tex: ImageTexture
var _name: LineEdit
var _waits := false
var _shade: ColorRect
var _kinds: Array = []
var _only_paper: Array = []


static func open(host: Control, theme_def: Dictionary, p_mark: Callable, img: Image, p_kind: String, title: String, style: StyleBox) -> PanelContainer:
	var s: PanelContainer = load("res://texture_import.gd").new()
	s.pal = theme_def
	s.mark = p_mark
	s.kind = p_kind
	s._src = img
	s._little = img.duplicate()
	var most := maxi(img.get_width(), img.get_height())
	if most > 640:
		s._little.resize(maxi(1, img.get_width() * 640 / most), maxi(1, img.get_height() * 640 / most), Image.INTERPOLATE_BILINEAR)
	if most > 2048:
		s._src = img.duplicate()
		s._src.resize(maxi(1, img.get_width() * 2048 / most), maxi(1, img.get_height() * 2048 / most), Image.INTERPOLATE_LANCZOS)
	s.add_theme_stylebox_override("panel", style)
	s._shade = ColorRect.new()
	s._shade.color = Color(0, 0, 0, 0.35)
	s._shade.z_index = 129
	host.add_child(s._shade)
	s._shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(s)
	s._build(title)
	s.reset_size()
	s.position = ((host.size - s.get_combined_minimum_size()) * 0.5).max(Vector2(8, 8)).round()
	Motion.pop_in(s)
	return s


func _build(title: String) -> void:
	z_index = 130
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var l := Label.new()
	l.text = "New Texture"
	l.add_theme_font_size_override("font_size", 16)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(l)
	for e: Array in [["paper", "Paper"], ["tip", "Pen Tip"]]:
		var b := _button(e[1], func():
			kind = e[0]
			_sync()
			_later()
		)
		b.custom_minimum_size.x = 84
		head.add_child(b)
		_kinds.append([b, e[0]])
	_view = Control.new()
	_view.custom_minimum_size = Vector2(440, 190)
	_view.clip_contents = true
	_view.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_view.draw.connect(_draw_view)
	v.add_child(_view)
	_slider(v, "Zoom", "zoom", 1.0, 4.0, func(x: float) -> String: return "%.1fx" % x)
	_slider(v, "Brightness", "bright", -1.0, 1.0, func(x: float) -> String: return "%+d%%" % roundi(x * 100.0))
	_slider(v, "Contrast", "contrast", -1.0, 1.0, func(x: float) -> String: return "%+d%%" % roundi(x * 100.0))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 16)
	v.add_child(row)
	for e: Array in [["Invert", "invert", "Swaps light and dark"], ["Even Light", "even", "Takes out the shadows of a photo"], ["Seamless", "seamless", "Hides the edges where the picture repeats"]]:
		var b := CheckButton.new()
		b.text = e[0]
		b.tooltip_text = e[2]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 36
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.button_pressed = _opts[e[1]]
		b.toggled.connect(func(on: bool):
			_opts[e[1]] = on
			_later()
		)
		row.add_child(b)
		if e[1] != "invert":
			_only_paper.append(b)
	var turn := _button("Turn", func():
		_opts["turn"] = (_opts["turn"] + 1) % 4
		_later()
	)
	turn.custom_minimum_size.x = 70
	row.add_child(turn)
	_name = LineEdit.new()
	_name.text = title.left(24)
	_name.placeholder_text = "Name"
	_name.max_length = 24
	_name.custom_minimum_size.y = 38
	v.add_child(_name)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	v.add_child(foot)
	foot.add_child(_button("Cancel", close))
	var use := _button("Use It", _use_it)
	foot.add_child(use)
	mark.call(use, true)
	_sync()
	_make()


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 38
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	mark.call(b, false)
	return b


func _slider(box: Control, text: String, key: String, lo: float, hi: float, fmt: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 96
	row.add_child(l)
	var s := FineSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.01
	s.value = _opts[key]
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size.y = 34
	row.add_child(s)
	var val := Label.new()
	val.custom_minimum_size.x = 52
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.text = fmt.call(s.value)
	row.add_child(val)
	s.value_changed.connect(func(x: float):
		_opts[key] = x
		val.text = fmt.call(x)
		_later()
	)


func _sync() -> void:
	for e: Array in _kinds:
		mark.call(e[0], e[1] == kind)
	for b: Control in _only_paper:
		b.visible = kind == "paper"


# However many changes there are in a frame, one new picture is enough.
func _later() -> void:
	if not _waits:
		_waits = true
		await get_tree().process_frame
		_waits = false
		_make()


func _make() -> void:
	var img := Own.made(kind, _little, _opts, VIEW)
	_tex = ImageTexture.create_from_image(img)
	# The same as ink: where the paper is high, or where the tip leaves something.
	var d := img.get_data()
	var out := PackedByteArray()
	out.resize(d.size() * 4)
	for i in d.size():
		out[i * 4] = 255
		out[i * 4 + 1] = 255
		out[i * 4 + 2] = 255
		out[i * 4 + 3] = d[i] if kind == "tip" else clampi((d[i] - 96) * 4, 0, 255)
	_ink_tex = ImageTexture.create_from_image(Image.create_from_data(VIEW, VIEW, false, Image.FORMAT_RGBA8, out))
	_view.queue_redraw()


func _draw_view() -> void:
	if _tex == null:
		return
	var h := _view.size.y
	_view.draw_rect(Rect2(0, 0, h, h), Color(0.1, 0.1, 0.1))
	if kind == "paper":
		_view.draw_texture_rect_region(_tex, Rect2(0, 0, h, h), Rect2(0, 0, VIEW * 2, VIEW * 2))
	else:
		_view.draw_texture_rect(_tex, Rect2(0, 0, h, h), false)
	var right := Rect2(h + 8, 0, _view.size.x - h - 8, h)
	_view.draw_rect(right, Color(0.98, 0.97, 0.94))
	var ink := Color(0.13, 0.2, 0.42)
	if kind == "paper":
		_view.draw_texture_rect_region(_ink_tex, right.grow(-14), Rect2(Vector2.ZERO, right.grow(-14).size * 1.1), Color(ink, 0.85))
	else:
		_view.draw_texture_rect(_ink_tex, Rect2(right.position + Vector2(12, 10), Vector2(64, 64)), false, ink)
		for i in 40:
			var f := i / 39.0
			var s := 16.0 + 20.0 * sin(f * PI)
			var p := Vector2(right.position.x + 24 + (right.size.x - 48) * f, h * 0.68 + 24.0 * sin(f * 6.0))
			_view.draw_set_transform(p, i * 2.4, Vector2.ONE)
			_view.draw_texture_rect(_ink_tex, Rect2(-s * 0.5, -s * 0.5, s, s), false, Color(ink, 0.6))
		_view.draw_set_transform(Vector2.ZERO)


func _use_it() -> void:
	var n := _name.text.strip_edges()
	var id := Own.add(kind, n if n != "" else ("My Paper" if kind == "paper" else "My Tip"), Own.made(kind, _src, _opts))
	close()
	if id != "":
		finished.emit(kind, id)


func close() -> void:
	_shade.queue_free()
	queue_free()


func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()

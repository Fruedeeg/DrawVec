extends PanelContainer
## Toolbar layouts, each shown as the toolbar it gives. Tapping one switches to it right away
## and leaves the window open, so layouts can be tried one after the other.

signal close_requested
signal apply_requested(id: String)
signal save_requested(layout_name: String)
signal rename_requested(id: String, layout_name: String)
signal delete_requested(id: String)
signal edit_requested

const TouchScroll := preload("res://touch_scroll.gd")
const PopupSheet := preload("res://popup_sheet.gd")

var pal: Dictionary = {}
var _scroll: ScrollContainer
var _list: VBoxContainer
var _name: LineEdit
var _save_row: HBoxContainer
var _rename_id := ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := Label.new()
	t.text = "Toolbar Layouts"
	t.add_theme_font_size_override("font_size", 17)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var x := Button.new()
	UiIcons.apply_button_icon(x, "close", 17.0)
	x.flat = true
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(38, 38)
	x.pressed.connect(func(): close_requested.emit())
	head.add_child(x)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_scroll)
	TouchScroll.attach(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)

	_save_row = HBoxContainer.new()
	_save_row.add_theme_constant_override("separation", 6)
	_save_row.visible = false
	v.add_child(_save_row)
	_name = LineEdit.new()
	_name.placeholder_text = "Name"
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.custom_minimum_size = Vector2(0, 40)
	_name.add_theme_font_size_override("font_size", 15)
	_name.text_submitted.connect(func(_t: String): _commit_name())
	_save_row.add_child(_name)
	var ok := Button.new()
	ok.text = "Save"
	ok.focus_mode = Control.FOCUS_NONE
	ok.custom_minimum_size = Vector2(76, 40)
	ok.pressed.connect(_commit_name)
	_save_row.add_child(ok)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	v.add_child(foot)
	for e in [["star", "Save Current", func(): _ask_name("", "")], ["pen", "Edit Toolbar", func(): edit_requested.emit()]]:
		var b := Button.new()
		UiIcons.apply_centered(b, e[0], 16.0, e[1], 14)
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 40)
		b.pressed.connect(e[2])
		foot.add_child(b)


func _ask_name(id: String, text: String) -> void:
	_rename_id = id
	_save_row.visible = true
	_name.text = text
	_name.grab_focus()
	_name.select_all()


func _commit_name() -> void:
	_save_row.visible = false
	if _rename_id != "":
		rename_requested.emit(_rename_id, _name.text)
	else:
		save_requested.emit(_name.text)
	reset_size()


## own, builtin: [{"id", "name", "about", "preview": [[kind, icon or color, color]], "on"}]
func fill(own: Array, builtin: Array) -> void:
	var y := _scroll.scroll_vertical
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if not own.is_empty():
		_head("My Layouts")
		for e: Dictionary in own:
			_list.add_child(_card(e, true))
	_head("Built-in")
	for e: Dictionary in builtin:
		_list.add_child(_card(e, false))
	var area := get_parent_control().size if get_parent_control() != null else Vector2(900, 700)
	_scroll.custom_minimum_size = Vector2(minf(470.0, area.x - 44.0), clampf(_list.get_combined_minimum_size().y, 80.0, minf(area.y - 190.0, 480.0)))
	if is_inside_tree():
		await get_tree().process_frame
		_scroll.scroll_vertical = y


func _head(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.modulate.a = 0.6
	l.add_theme_font_size_override("font_size", 13)
	_list.add_child(l)


func _card(e: Dictionary, own: bool) -> Button:
	var on: bool = e["on"]
	var acc := Color(pal.get("accent", Color(0.42, 0.68, 1.0)), 1.0)
	var txt: Color = pal.get("text", Color.WHITE)
	var rad := int(pal.get("btn_radius", 6)) + 2
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 72)
	b.tooltip_text = str(e.get("about", ""))
	for st in ["normal", "hover", "pressed"]:
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		sb.bg_color = Color(acc, 0.22) if on else Color(txt, 0.06 if st == "normal" else 0.12)
		var lined := int(pal.get("border_w", 1)) > 1
		sb.border_color = acc if on or not lined else Color(pal["border"], 0.45)
		sb.set_border_width_all(2 if on else int(lined))
		sb.set_corner_radius_all(rad)
		b.add_theme_stylebox_override(st, sb)
	b.draw.connect(_draw_card.bind(b, e, own))
	b.pressed.connect(func(): apply_requested.emit(str(e["id"])))
	if own:
		var m := Button.new()
		UiIcons.apply_button_icon(m, "more_horizontal", 17.0)
		m.flat = true
		m.focus_mode = Control.FOCUS_NONE
		m.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		m.offset_left = -44
		m.offset_right = -4
		m.offset_top = -20
		m.offset_bottom = 20
		m.pressed.connect(func():
			var s := PopupSheet.open(get_parent_control(), m.get_global_rect(), pal, [["rename", "pen", "Rename"], [], ["!del", "trash", "Delete"]], [], "", str(e["name"]))
			s.chosen.connect(func(a: String):
				if a == "rename":
					_ask_name(str(e["id"]), str(e["name"]))
				else:
					delete_requested.emit(str(e["id"]))
			)
		)
		b.add_child(m)
	return b


func _draw_card(b: Button, e: Dictionary, own: bool) -> void:
	var txt: Color = pal.get("text", Color.WHITE)
	var f := b.get_theme_font("font", "Label")
	b.draw_string(f, Vector2(12, 21), str(e["name"]), HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 60.0, UiIcons.whole_text(14), txt)
	if str(e.get("about", "")) != "":
		var nx := 12.0 + f.get_string_size(str(e["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 10.0
		b.draw_string(f, Vector2(nx, 21), str(e["about"]), HORIZONTAL_ALIGNMENT_LEFT, b.size.x - nx - 10.0, UiIcons.whole_text(12), Color(txt, 0.55))
	# The toolbar in small: the same order, the same icons, the palette that comes with it.
	var bar := Rect2(10, 30, b.size.x - (58.0 if own else 20.0), 32)
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.bg_color = pal.get("menu_bg", pal.get("hud_bg", Color(0.12, 0.14, 0.18)))
	sb.border_color = Color(txt, 0.14)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(int(pal.get("btn_radius", 6)))
	b.draw_style_box(sb, bar)
	var prev: Array = e["preview"]
	var w := 0.0
	for p: Array in prev:
		w += {"line": 9.0, "dot": 15.0, "size": 13.0}.get(p[0], 23.0)
	var k := minf(1.0, (bar.size.x - 12.0) / maxf(1.0, w))
	var x := bar.position.x + 7.0
	var cy := bar.get_center().y
	for p: Array in prev:
		match p[0]:
			"line":
				b.draw_line(Vector2(x + 4.0 * k, cy - 9), Vector2(x + 4.0 * k, cy + 9), Color(txt, 0.22), 1.0)
				x += 9.0 * k
			"dot":
				b.draw_circle(Vector2(x + 7.0 * k, cy), 5.6 * k, p[1], true, -1.0, true)
				b.draw_arc(Vector2(x + 7.0 * k, cy), 5.6 * k, 0, TAU, 20, Color(txt, 0.25), 1.0, true)
				x += 15.0 * k
			"size":
				b.draw_line(Vector2(x + 2.0, cy), Vector2(x + 10.0 * k, cy), Color(txt, 0.75), float(p[1]), true)
				x += 13.0 * k
			_:
				var ic := UiIcons.get_icon(str(p[1]), 17.0 * k)
				if ic != null:
					b.draw_texture(ic, Vector2(x + 2.0, cy - ic.get_height() * 0.5 - (2.0 if p.size() > 2 else 0.0)).round())
				if p.size() > 2:
					b.draw_line(Vector2(x + 3.0, cy + 11), Vector2(x + 18.0 * k, cy + 11), p[2], 2.6, true)
				x += 23.0 * k

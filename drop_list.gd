extends Control
## What an OptionButton opens: a list in the look of the theme and of the interface settings, instead of the
## engine's own menu. It takes the place of that menu on every OptionButton, see take_over.

const Tuning := preload("res://tuning.gd")
const UiThemes := preload("res://ui_themes.gd")
const TouchScroll := preload("res://touch_scroll.gd")
const Motion := preload("res://motion.gd")

static var _open: Control

var _ob: OptionButton
var _ws: Control
var _panel: PanelContainer
var _scroll: ScrollContainer
var _list: VBoxContainer
var _rows := {}                          # item -> button
var _on := -1                            # the row the arrow keys are at


## From now on the button opens such a list.
static func take_over(ob: OptionButton, ws: Control) -> void:
	if ob.has_meta("_drop"):
		return
	ob.set_meta("_drop", Vector2.INF)
	ob.gui_input.connect(func(ev: InputEvent):
		if ob.get_window() != ws.get_window():
			return
		if ev is InputEventScreenTouch or ev is InputEventScreenDrag:
			# A button also takes the finger itself and would open the engine's menu on top. The click made
			# out of the touch comes on its own.
			ob.accept_event()
			return
		if not ev is InputEventMouseButton or ev.button_index != MOUSE_BUTTON_LEFT:
			return
		ob.accept_event()
		if ev.pressed:
			ob.set_meta("_drop", ev.global_position)
		else:
			# Not after scrolling the list the button is in.
			var from: Vector2 = ob.get_meta("_drop")
			ob.set_meta("_drop", Vector2.INF)
			if not ob.disabled and from.distance_to(ev.global_position) < 12.0 and Rect2(Vector2.ZERO, ob.size).has_point(ev.position):
				open(ob, ws)
	)


static func open(ob: OptionButton, ws: Control) -> Control:
	close_open()
	var d: Control = new()
	d._ob = ob
	d._ws = ws
	_open = d
	ws.add_child(d)
	return d


static func close_open() -> void:
	if is_instance_valid(_open):
		_open.queue_free()
	_open = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 400
	var pal: Dictionary = _ws._get_active_theme_def()
	var txt := Color(pal.get("text", Color.WHITE), 1.0)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", preload("res://popup_sheet.gd").panel_box(pal))
	_panel.draw.connect(func(): UiThemes.paint_surface(_panel, pal))
	add_child(_panel)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 2)
	_scroll.add_child(_list)
	var high := Tuning.height(Tuning.row_height)
	if high == 0.0:
		high = 40.0 if UiIcons.touch_ui() else 31.0
	var subs: Dictionary = _ob.get_meta("subs", {})
	for i in _ob.item_count:
		if _ob.is_item_separator(i):
			_heading(_ob.get_item_text(i), txt, i == 0)
		else:
			_row(i, high, str(subs.get(i, "")), pal, txt)
	_place()
	Motion.set_origin(_panel, _ob.get_global_rect().get_center())
	Motion.pop_in(_panel)
	_show_chosen.call_deferred()
	_ob.tree_exiting.connect(close_open)
	_ob.visibility_changed.connect(_gone)


func _gone() -> void:
	if not is_instance_valid(_ob) or not _ob.is_visible_in_tree():
		queue_free()


func _heading(text: String, txt: Color, first: bool) -> void:
	if text == "":
		var gap := MarginContainer.new()
		gap.add_theme_constant_override("margin_top", 3)
		gap.add_theme_constant_override("margin_bottom", 3)
		var ln := ColorRect.new()
		ln.color = Color(txt, 0.14 * Tuning.ui_lines)
		ln.custom_minimum_size.y = 1
		ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gap.add_child(ln)
		_list.add_child(gap)
		return
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_top", 2 if first else 8)
	m.add_theme_constant_override("margin_bottom", 1)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(txt, 0.6))
	m.add_child(l)
	_list.add_child(m)


func _box(col: Color, pal: Dictionary, sides: Vector2) -> StyleBoxFlat:
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.bg_color = col
	UiThemes.set_corners(sb, pal, "btn_corners", mini(int(pal.get("btn_radius", 6)), 16))
	_pad(sb, sides)
	return sb


func _pad(sb: StyleBox, sides: Vector2) -> void:
	sb.content_margin_left = sides.x
	sb.content_margin_right = sides.y
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2


func _row(i: int, high: float, sub: String, pal: Dictionary, txt: Color) -> void:
	var chosen := i == _ob.selected
	var b := Button.new()
	b.set_meta("_on_touch", true)
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.disabled = _ob.is_item_disabled(i)
	b.custom_minimum_size.y = high
	var fs := UiIcons.body_text()
	b.add_theme_font_size_override("font_size", fs)
	var name := _ob.get_item_text(i)
	var pic := _ob.get_item_icon(i)
	var sides := Vector2(10, 34)
	var ink := txt
	var rest: StyleBox = StyleBoxEmpty.new()
	if chosen:
		var fill := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		UiThemes.shape_bare_choice(fill, pal, _ws._hairlines())
		rest = fill
		# On a strong color the text has to stay readable.
		var under := Color(pal.get("menu_bg", pal.get("hud_bg", Color.BLACK)), 1.0).blend(fill.bg_color)
		if absf(under.get_luminance() - txt.get_luminance()) < 0.4:
			ink = Color(0.08, 0.09, 0.12) if under.get_luminance() > 0.45 else Color.WHITE
			for k: String in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(k, ink)
	_pad(rest, sides)
	if sub == "":
		b.text = name
		if pic != null:
			b.icon = pic
			b.add_theme_constant_override("icon_max_width", roundi(fs * 1.4))
	else:
		# With what it is like below the name
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", -2)
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.offset_left = sides.x
		for t: Array in [[name, fs, 1.0], [sub, maxi(10, fs - 3), 0.62]]:
			var l := Label.new()
			l.text = t[0]
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.add_theme_font_size_override("font_size", t[1])
			l.add_theme_color_override("font_color", Color(ink, t[2]))
			v.add_child(l)
		b.add_child(v)
		var fit := func(): b.custom_minimum_size = Vector2(v.get_combined_minimum_size().x + sides.x + sides.y, maxf(high, v.get_combined_minimum_size().y + 8.0))
		v.minimum_size_changed.connect(fit)
		fit.call()
	# A font in its own letters, a set of icons with some of them
	var look: Callable = _ob.get_meta("row_look", Callable())
	var own: Dictionary = look.call(i) if look.is_valid() else {}
	if own.get("font") is Font:
		b.add_theme_font_override("font", own["font"])
	if own.has("icons"):
		var some := HBoxContainer.new()
		some.mouse_filter = Control.MOUSE_FILTER_IGNORE
		some.add_theme_constant_override("separation", 8)
		for t: Texture2D in own["icons"]:
			var r := TextureRect.new()
			r.texture = t
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			some.add_child(r)
		b.add_child(some)
		some.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		some.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		some.grow_vertical = Control.GROW_DIRECTION_BOTH
		some.offset_right = -sides.y
		b.custom_minimum_size.x = 150.0 + some.get_combined_minimum_size().x + sides.x + sides.y
	if chosen:
		var tick := TextureRect.new()
		tick.texture = UiIcons.get_icon("check", 15.0)
		tick.modulate = ink if not UiIcons.light_ui_mode else (Color(6, 6, 6) if ink.get_luminance() > 0.6 else Color.WHITE)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tick.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		b.add_child(tick)
		tick.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		tick.position.x -= 10
	var hov := rest if chosen else _box(UiThemes.shade(pal, 1.6, true), pal, sides)
	b.add_theme_stylebox_override("normal", rest)
	b.add_theme_stylebox_override("disabled", rest)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.set_meta("looks", [rest, hov])
	b.pressed.connect(_pick.bind(i))
	_list.add_child(b)
	_rows[i] = b


func _pick(i: int) -> void:
	var ob := _ob
	close_open()
	if not is_instance_valid(ob) or i == ob.selected:
		return
	ob.select(i)
	ob.item_selected.emit(i)


func _place() -> void:
	var at := _ob.get_global_rect()
	at.position -= global_position
	var area := _ws.size
	var pad := _panel.get_theme_stylebox("panel").get_minimum_size()
	var need := _list.get_combined_minimum_size()
	var below := area.y - at.end.y - 14.0
	var above := at.position.y - 14.0
	var up := need.y + pad.y > below and above > below
	var most := maxf(120.0, above if up else below) - pad.y
	_scroll.custom_minimum_size.y = minf(need.y, most)
	if need.y > most:
		need.x += 12.0
		TouchScroll.attach(_scroll).mouse = true
	_panel.custom_minimum_size.x = clampf(maxf(at.size.x, need.x + pad.x), 120.0, area.x - 16.0)
	_panel.reset_size()
	var sz := _panel.get_combined_minimum_size()
	var p := Vector2(at.end.x - sz.x, at.position.y - sz.y - 4.0 if up else at.end.y + 4.0)
	_panel.position = p.clamp(Vector2(8, 8), (area - sz - Vector2(8, 8)).max(Vector2(8, 8))).round()


func _show_chosen() -> void:
	await get_tree().process_frame
	if not is_instance_valid(_ob):
		return
	# Now everything has its real size.
	_place()
	await get_tree().process_frame
	if is_instance_valid(_ob) and _rows.has(_ob.selected):
		var b: Control = _rows[_ob.selected]
		_scroll.scroll_vertical = int(b.position.y - (_scroll.size.y - b.size.y) * 0.5)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		accept_event()
		if ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			close_open()


func _input(ev: InputEvent) -> void:
	if not ev is InputEventKey or not ev.pressed:
		return
	var all := _rows.keys().filter(func(i: int) -> bool: return not _rows[i].disabled)
	match ev.keycode:
		KEY_ESCAPE:
			close_open()
		KEY_UP, KEY_DOWN:
			if all.is_empty():
				return
			var k := all.find(_on if _on >= 0 else _ob.selected)
			_light(all[clampi(k + (1 if ev.keycode == KEY_DOWN else -1), 0, all.size() - 1)])
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if _on >= 0:
				_pick(_on)
		_:
			return
	get_viewport().set_input_as_handled()


func _light(i: int) -> void:
	if _rows.has(_on):
		(_rows[_on] as Button).add_theme_stylebox_override("normal", _rows[_on].get_meta("looks")[0])
	_on = i
	(_rows[i] as Button).add_theme_stylebox_override("normal", _rows[i].get_meta("looks")[1])
	_scroll.ensure_control_visible(_rows[i])

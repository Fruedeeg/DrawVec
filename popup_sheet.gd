extends PanelContainer
## A small action list next to whatever was tapped, with an optional row of colors.
## Closes on a tap elsewhere, and that tap does nothing else.

signal chosen(id: String)
signal color_chosen(hex: String)

const Motion := preload("res://motion.gd")
const SwatchRow := preload("res://swatch_row.gd")

const Sure := preload("res://sure.gd")
const TouchScroll := preload("res://touch_scroll.gd")
const UiThemes := preload("res://ui_themes.gd")
const Tuning := preload("res://tuning.gd")

var on_hold := Callable()                # called when the sheet itself is touched and held
var _hold_at := Vector2.INF
var _hold_no := 0
var asks := false                       # deleting wants a second tap: notes and folders
var _closing := false
var _scroll: ScrollContainer
var _list: VBoxContainer
var _anchor := Rect2()
var _lean := 0                          # at a finger: -1 up and to the left of it, 1 up and to the right
var _beside := Rect2()                  # a window to stand next to instead of covering it


## items: [id, icon, label] entries, or [] for a dividing line. An id starting with "!" is
## destructive and drawn in red; one ending in "~" keeps the sheet open.
static func open(host: Control, anchor: Rect2, pal: Dictionary, items: Array, colors: Array = [], current := "", title := "", beside: Control = null, lean := 0) -> PanelContainer:
	var s: PanelContainer = load("res://popup_sheet.gd").new()
	s._anchor = anchor
	s._lean = lean
	s._beside = beside.get_global_rect() if beside != null else Rect2()
	s._build(pal, items, colors, current, title)
	host.add_child(s)
	s._place()
	Motion.set_origin(s, anchor.get_center())
	Motion.pop_in(s)
	return s


## The panel of menus and lists
static func panel_box(pal: Dictionary) -> StyleBoxFlat:
	var light := bool(pal.get("is_light", false))
	var bw := int(pal.get("border_w", 1))
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.bg_color = pal.get("menu_bg", pal.get("hud_bg", Color(0.12, 0.14, 0.18)))
	sb.border_color = pal.get("border", Color(1, 1, 1, 0.14))
	sb.set_border_width_all(0 if roundi(Tuning.ui_border) == 1 else maxi(1, bw))
	UiThemes.set_corners(sb, pal, "hud_corners", int(pal.get("hud_radius", 10)))
	sb.set_content_margin_all(6)
	# Themes with a hard shadow keep it here too.
	var hard: bool = bw > 1 and int(pal.get("shadow_size", 0)) > 0
	sb.shadow_color = pal["shadow_color"] if hard else Color(0, 0, 0, minf(0.6, (0.16 if light else 0.32) * Tuning.ui_shadow_ink))
	sb.shadow_size = int(pal["shadow_size"]) if hard else roundi(14.0 * minf(Tuning.ui_shadow, 2.0))
	sb.shadow_offset = pal["shadow_offset"] if hard else Vector2(0, 4)
	return sb


func _build(pal: Dictionary, items: Array, colors: Array, current: String, title: String) -> void:
	z_index = 120
	mouse_filter = Control.MOUSE_FILTER_STOP
	var txt: Color = pal.get("text", Color.WHITE)
	var acc: Color = pal.get("accent", Color(0.42, 0.68, 1.0))
	var brad := int(pal.get("btn_radius", 6))
	add_theme_stylebox_override("panel", panel_box(pal))
	draw.connect(func(): preload("res://ui_themes.gd").paint_surface(self, pal))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	_scroll.add_child(v)
	_list = v
	if title != "":
		var l := Label.new()
		l.text = title
		l.custom_minimum_size = Vector2(0, 30)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", Color(txt, 0.6))
		var lm := MarginContainer.new()
		lm.add_theme_constant_override("margin_left", 10)
		lm.add_theme_constant_override("margin_right", 10)
		lm.add_child(l)
		v.add_child(lm)
	if not colors.is_empty():
		var sw := SwatchRow.new()
		sw.custom_minimum_size.x = minf(colors.size(), 7) * 40.0
		sw.setup(colors, current, acc, txt)
		sw.picked.connect(func(hex: String): color_chosen.emit(hex))
		v.add_child(sw)
		if not items.is_empty():
			v.add_child(_line(pal))
	for it: Array in items:
		if it.is_empty():
			v.add_child(_line(pal))
			continue
		var id: String = it[0]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(212, Tuning.height(Tuning.row_height) if Tuning.height(Tuning.row_height) > 0.0 else (42.0 if UiIcons.touch_ui() else 36.0))
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_constant_override("h_separation", 12)
		UiIcons.apply_button_icon(b, it[1], 18.0, it[2])
		var plain := StyleBoxEmpty.new()
		plain.content_margin_left = 10
		plain.content_margin_right = 14
		b.add_theme_stylebox_override("normal", plain)
		var hov := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		hov.bg_color = UiThemes.shade(pal, 1.6, true)
		UiThemes.set_corners(hov, pal, "btn_corners", mini(brad, 16))
		hov.content_margin_left = 10
		hov.content_margin_right = 14
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_stylebox_override("pressed", hov)
		if id.begins_with("!"):
			Sure.red(b)
		b.pressed.connect(func():
			if id.begins_with("!") and not Sure.go(b, asks):
				return
			if not id.ends_with("~"):
				close()
			chosen.emit(id.trim_prefix("!").trim_suffix("~"))
		)
		v.add_child(b)


func _line(pal: Dictionary) -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 4)
	m.add_theme_constant_override("margin_bottom", 4)
	var r := ColorRect.new()
	r.color = pal.get("border", Color(1, 1, 1, 0.14))
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(r)
	return m


func _place() -> void:
	var host := get_parent_control()
	# Long lists can be scrolled.
	var high := _list.get_combined_minimum_size().y
	var most := maxf(host.size.y - 40.0, 120.0)
	_scroll.custom_minimum_size.y = minf(high, most)
	if high > most:
		TouchScroll.attach(_scroll)
	reset_size()
	var area := host.size
	var a := _anchor
	a.position -= host.global_position
	var sz := get_combined_minimum_size()
	var p := Vector2(a.end.x - sz.x, a.end.y + 4.0)
	if _beside.size.x > 0.0:
		var w := _beside
		w.position -= host.global_position
		p = Vector2(w.end.x + 6.0, a.position.y)
		if p.x + sz.x > area.x - 8.0:
			p.x = w.position.x - sz.x - 6.0
	elif _lean != 0:
		p = a.position + Vector2(-sz.x - 14.0 if _lean < 0 else 14.0, -sz.y - 14.0)
		if p.y < 8.0:
			# No room above: beside the finger, never under it.
			p.y = 8.0
		if p.x < 8.0 or p.x + sz.x > area.x - 8.0:
			p.x = clampf(p.x, 8.0, area.x - sz.x - 8.0)
			if a.position.y - sz.y - 30.0 < 8.0:
				p.x = a.position.x + (34.0 if _lean < 0 else -sz.x - 34.0)
	elif a.size.x < 1.0:
		p = a.position + Vector2(-16.0, 12.0)
	if _beside.size.x <= 0.0 and _lean == 0 and p.y + sz.y > area.y - 8.0:
		p.y = a.position.y - sz.y - 4.0
	position = p.clamp(Vector2(8, 8), (area - sz - Vector2(8, 8)).max(Vector2(8, 8)))


func _on_held(no: int) -> void:
	if no != _hold_no or _hold_at == Vector2.INF or _closing:
		return
	Motion.buzz(12)
	var where := get_global_rect()
	close()
	on_hold.call(where)


func close() -> void:
	if _closing:
		return
	_closing = true
	visible = false
	# The finger that closed it may still be down: keep swallowing until it is gone.
	get_tree().create_timer(0.05).timeout.connect(queue_free)


func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE and not _closing:
		close()
		get_viewport().set_input_as_handled()
		return
	var down: bool = (ev is InputEventMouseButton or ev is InputEventScreenTouch) and ev.pressed
	if on_hold.is_valid() and not _closing:
		if down and get_global_rect().has_point(ev.position):
			if _hold_at == Vector2.INF:
				_hold_at = ev.position
				_hold_no += 1
				get_tree().create_timer(0.45).timeout.connect(_on_held.bind(_hold_no))
		elif (ev is InputEventMouseButton or ev is InputEventScreenTouch) and not ev.pressed:
			_hold_at = Vector2.INF
		elif (ev is InputEventMouseMotion or ev is InputEventScreenDrag) and _hold_at != Vector2.INF and ev.position.distance_to(_hold_at) > 12.0:
			_hold_at = Vector2.INF
	if down and not _closing and not get_global_rect().has_point(ev.position):
		_closing = true
		visible = false
	if not _closing or not (ev is InputEventMouse or ev is InputEventScreenTouch or ev is InputEventScreenDrag):
		return
	get_viewport().set_input_as_handled()
	if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and not ev.pressed:
		get_tree().create_timer(0.05).timeout.connect(queue_free)

extends Control
## Small floating helpers on top of the page: zoom read-out, "back to content",
## notices with an action (undo a deletion, retry a save) and the shortcut sheet.
## Everything is hidden, and costs nothing, until it is needed.

signal zoom_reset_requested
signal back_to_content_requested
signal straighten_requested

const Motion := preload("res://motion.gd")
const Tuning := preload("res://tuning.gd")
const EDGE := 14.0

var bottom_inset := 0.0
var top_inset := 48.0
var panel_style: StyleBox

var _zoom_btn: Button
var _back_btn: Button
var _turn_btn: Button
var _notice: PanelContainer
var _notice_label: Label
var _notice_action: Button
var _notice_call := Callable()
var zoom_shown := false                  # the percentage while zooming
var _notice_sticky := false
var _zoom_timer: Timer
var _notice_timer: Timer
var _sheet: PanelContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_place)
	_zoom_timer = _make_timer(func():
		_zoom_btn.visible = false
		_place()
	)
	_notice_timer = _make_timer(hide_notice)

	_zoom_btn = _make_pill("Back to 100%")
	_zoom_btn.pressed.connect(func(): zoom_reset_requested.emit())
	_turn_btn = _make_pill("Straighten the Page")
	_turn_btn.pressed.connect(func(): straighten_requested.emit())
	_back_btn = _make_pill("Go to the nearest content")
	_back_btn.text = "Back to Content"
	_back_btn.pressed.connect(func(): back_to_content_requested.emit())

	_notice = PanelContainer.new()
	_notice.visible = false
	_notice.add_theme_stylebox_override("panel", panel_style)
	add_child(_notice)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_notice.add_child(row)
	_notice_label = Label.new()
	row.add_child(_notice_label)
	_notice_action = Button.new()
	_notice_action.focus_mode = Control.FOCUS_NONE
	_notice_action.custom_minimum_size = Vector2(64, 38)
	_notice_action.pressed.connect(func():
		var cb := _notice_call
		hide_notice()
		if cb.is_valid():
			cb.call()
	)
	row.add_child(_notice_action)
	Motion.attach_popup(_notice)
	Motion.attach_popup(_back_btn)


func _make_timer(cb: Callable) -> Timer:
	var t := Timer.new()
	t.one_shot = true
	t.timeout.connect(cb)
	add_child(t)
	return t


func _make_pill(tip: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(72, 40)
	b.tooltip_text = tip
	b.visible = false
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, panel_style)
	add_child(b)
	return b


func show_zoom(z: float) -> void:
	if not zoom_shown:
		return
	_zoom_btn.text = "%d%%" % roundi(z * 100.0)
	if not _zoom_btn.visible:
		_zoom_btn.visible = true
	_zoom_timer.start(Tuning.zoom_secs)
	_place()


func show_turn(a: float) -> void:
	var on := absf(a) > 0.001
	_turn_btn.text = "%d°" % roundi(rad_to_deg(a))
	if _turn_btn.visible != on:
		_turn_btn.visible = on
		_place()


func set_off_content(off: bool) -> void:
	off = off and Tuning.back_button > 0.5
	if _back_btn.visible != off:
		_back_btn.visible = off
		_place()


## `sticky` notices stay until they are acted on; the rest fade out by themselves.
func notify_user(text: String, action := "", cb := Callable(), sticky := false, secs := 0.0) -> void:
	if _notice_sticky and not sticky and _notice.visible:
		return
	_notice_label.text = text
	_notice_action.text = action
	_notice_action.visible = action != ""
	_notice_call = cb
	_notice_sticky = sticky
	_notice.visible = true
	if sticky:
		_notice_timer.stop()
	else:
		_notice_timer.start((secs if secs > 0.0 else (4.5 if action != "" else 1.8)) * Tuning.notice_scale)
	_place()


func hide_notice() -> void:
	_notice_timer.stop()
	_notice_call = Callable()
	_notice_sticky = false
	if _notice.visible:
		_notice.visible = false
		_place()


func _place() -> void:
	var y := size.y - EDGE - bottom_inset
	for n: Control in [_turn_btn, _zoom_btn, _back_btn, _notice]:
		if n == null or not n.visible:
			continue
		n.reset_size()
		var sz := n.get_combined_minimum_size()
		if n == _notice and Tuning.notice_top > 0.5:
			n.position = Vector2(roundf((size.x - sz.x) * 0.5), top_inset + EDGE)
			continue
		y -= sz.y
		n.position = Vector2(roundf((size.x - sz.x) * 0.5), roundf(y))
		y -= 8.0
	if is_sheet_open():
		_place_sheet()


# ---- Shortcut sheet

func is_sheet_open() -> bool:
	return _sheet != null and _sheet.visible


func toggle_sheet(sections: Array) -> void:
	if is_sheet_open():
		close_sheet()
		return
	if _sheet == null:
		_build_sheet(sections)
	_sheet.visible = true
	_place_sheet()


## So that the list is made anew: keys may have changed.
func close_sheet_quietly() -> void:
	if _sheet != null and not _sheet.visible:
		_sheet.queue_free()
		_sheet = null


func close_sheet() -> void:
	if _sheet != null:
		_sheet.visible = false


func _place_sheet() -> void:
	var scroll: ScrollContainer = _sheet.get_meta("scroll")
	var body: Control = scroll.get_child(0)
	var want := body.get_combined_minimum_size()
	scroll.custom_minimum_size = Vector2(minf(want.x + 12.0, size.x - 60.0), minf(want.y, size.y - 120.0))
	_sheet.reset_size()
	_sheet.position = ((size - _sheet.get_combined_minimum_size()) * 0.5).round().max(Vector2.ZERO)


func _build_sheet(sections: Array) -> void:
	_sheet = PanelContainer.new()
	_sheet.visible = false
	Motion.attach_popup(_sheet)
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet.add_theme_stylebox_override("panel", panel_style)
	add_child(_sheet)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_sheet.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var title := Label.new()
	title.text = "Keyboard Shortcuts"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var x := Button.new()
	x.text = "Close"
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(72, 40)
	x.pressed.connect(close_sheet)
	head.add_child(x)
	var scroll := ScrollContainer.new()
	v.add_child(scroll)
	_sheet.set_meta("scroll", scroll)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	scroll.add_child(cols)
	for sec: Array in sections:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		cols.add_child(col)
		var h := Label.new()
		h.text = sec[0]
		h.modulate.a = 0.65
		col.add_child(h)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 4)
		col.add_child(grid)
		for pair: Array in sec[1]:
			for i in 2:
				var l := Label.new()
				l.text = pair[i]
				l.add_theme_font_size_override("font_size", 13)
				grid.add_child(l)

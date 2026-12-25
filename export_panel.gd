extends PanelContainer
## Asks how to export: the format, and the few choices that go with it.

signal export_requested(opts: Dictionary)
signal close_requested

const FORMATS := [
	["zip", "backup", "Editable", "A ZIP with everything. Can be imported again."],
	["pdf", "file_text", "PDF", "One PDF per note, sharp at any size."],
	["png", "image", "Images", "One PNG per page."],
]
const MODES := [["auto", "Automatic"], ["fit", "One Page"], ["a4", "A4 Pages"]]

var pal: Dictionary = {}
var mark := Callable()
var opts := {"format": "zip", "mode": "auto", "background": true, "light": true, "scale": 2.0, "pack": true}

var _title: Label
var _what: Label
var _hint: Label
var _tiles := {}
var _mode_row: HBoxContainer
var _modes := {}
var _scale_row: HBoxContainer
var _scales := {}
var _bg: CheckButton
var _light: CheckButton
var _pack: CheckButton
var _several := false
var _can_choose_folder := true


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size.x = 420
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 18)
	v.add_child(_title)
	_what = Label.new()
	_what.modulate.a = 0.65
	_what.add_theme_font_size_override("font_size", 13)
	_what.clip_text = true
	_what.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(_what)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	for f: Array in FORMATS:
		var b := _choice(row, f[2], func(): _set_opt("format", f[0]))
		b.custom_minimum_size = Vector2(120, 66)
		UiIcons.apply_button_icon(b, f[1], 22.0, f[2])
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		_tiles[f[0]] = b
	_hint = Label.new()
	_hint.modulate.a = 0.65
	_hint.add_theme_font_size_override("font_size", 13)
	v.add_child(_hint)
	_mode_row = _labeled(v, "Pages")
	for m: Array in MODES:
		_modes[m[0]] = _choice(_mode_row, m[1], func(): _set_opt("mode", m[0]))
	_scale_row = _labeled(v, "Sharpness")
	for s: Array in [[1.0, "Normal"], [2.0, "High"], [3.0, "Very High"]]:
		_scales[s[0]] = _choice(_scale_row, s[1], func(): _set_opt("scale", s[0]))
	_bg = _toggle(v, "Paper Color and Lines", "background")
	_light = _toggle(v, "Always on Light Paper", "light")
	_pack = _toggle(v, "Pack into One ZIP", "pack")
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	v.add_child(foot)
	var no := _choice(foot, "Cancel", func(): close_requested.emit())
	no.custom_minimum_size.y = 42
	var yes := Button.new()
	yes.focus_mode = Control.FOCUS_NONE
	yes.custom_minimum_size = Vector2(0, 42)
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes.name = "Go"
	UiIcons.apply_centered(yes, "export_pdf", 16.0, "Export", 15)
	yes.pressed.connect(func(): export_requested.emit(opts.duplicate()))
	foot.add_child(yes)


func _labeled(parent: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 86
	row.add_child(l)
	return row


func _choice(row: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 38
	b.pressed.connect(cb)
	row.add_child(b)
	return b


func _toggle(parent: Control, text: String, key: String) -> CheckButton:
	var b := CheckButton.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 38
	b.toggled.connect(func(on: bool): _set_opt(key, on))
	parent.add_child(b)
	return b


## what: e.g. "Lecture 4" or "2 folders and 3 notes". several: more than one file may result.
func ask(what: String, several: bool, can_choose_folder: bool) -> void:
	_title.text = "Export"
	_what.text = what
	_several = several
	_can_choose_folder = can_choose_folder
	_sync()


func _set_opt(key: String, v: Variant) -> void:
	opts[key] = v
	_sync()


func _sync() -> void:
	var f: String = opts["format"]
	for k in _tiles:
		mark.call(_tiles[k], k == f)
	for k in _modes:
		mark.call(_modes[k], k == opts["mode"])
	for k in _scales:
		mark.call(_scales[k], is_equal_approx(k, opts["scale"]))
	for e: Array in FORMATS:
		if e[0] == f:
			_hint.text = e[3]
	_mode_row.visible = f != "zip"
	_scale_row.visible = f == "png"
	_bg.visible = f == "pdf"
	_light.visible = f != "zip"
	# Images may always turn out to be several files.
	_pack.visible = _can_choose_folder and f != "zip" and (_several or f == "png")
	_bg.set_pressed_no_signal(opts["background"])
	_light.set_pressed_no_signal(opts["light"])
	_pack.set_pressed_no_signal(opts["pack"])
	reset_size()
	if get_parent_control() != null:
		position = ((get_parent_control().size - get_combined_minimum_size()) * 0.5).round()

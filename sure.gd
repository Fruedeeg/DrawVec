extends RefCounted
## Buttons that delete: red, and asking once more on the button itself instead of in a window.

const Tuning := preload("res://tuning.gd")
const RED := Color(0.9, 0.27, 0.27)


## Makes a button red, and keeps it red when the theme changes.
static func red(b: Button) -> void:
	if b.has_meta("_red"):
		return
	b.set_meta("_red", true)
	_tint(b)
	b.draw.connect(_check.bind(b))


static func _check(b: Button) -> void:
	if b.get_meta("_red_light", null) != UiIcons.light_ui_mode or b.get_theme_color("font_color") != _want(b):
		_tint.call_deferred(b)


static func _want(b: Button) -> Color:
	return Color.WHITE if b.has_meta("_armed") else RED


static func _tint(b: Button) -> void:
	if not is_instance_valid(b):
		return
	b.set_meta("_red_light", UiIcons.light_ui_mode)
	var armed := b.has_meta("_armed")
	var col := _want(b)
	for n in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(n, col)
	# The pictures are dark in light themes.
	var pic := Color(5.2, 1.6, 1.1) if UiIcons.light_ui_mode else RED
	if armed:
		pic = Color(6, 6, 6) if UiIcons.light_ui_mode else Color.WHITE
	for n in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(n, pic)


## Call when the button was pressed: true means go ahead. The first press only asks.
static func go(b: Button, on_page := false) -> bool:
	if Tuning.ask_delete < 0.5 or on_page and Tuning.ask_delete < 1.5:
		return true
	if b.has_meta("_armed"):
		disarm(b)
		return true
	var was := {"text": b.text, "side": b.icon_alignment, "min": b.custom_minimum_size, "looks": {}}
	for st in ["normal", "hover", "pressed"]:
		was["looks"][st] = b.get_theme_stylebox(st) if b.has_theme_stylebox_override(st) else null
		var base := b.get_theme_stylebox(st)
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		sb.bg_color = RED if st != "hover" else RED.lightened(0.1)
		sb.set_corner_radius_all((base as StyleBoxFlat).corner_radius_top_left if base is StyleBoxFlat else 6)
		for side in 4:
			sb.set_content_margin(side as Side, maxf(0.0, base.get_margin(side as Side)) if base != null else 6.0)
		if b.text == "":
			sb.content_margin_left = maxf(8.0, sb.content_margin_left)
			sb.content_margin_right = maxf(8.0, sb.content_margin_right)
		b.add_theme_stylebox_override(st, sb)
	b.set_meta("_armed", was)
	b.text = "Sure?" if b.text == "" else "Tap Again" if b.text.length() < 10 else "Tap Again to Delete"
	if b.icon != null:
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_tint(b)
	var token := Time.get_ticks_usec()
	b.set_meta("_armed_at", token)
	b.get_tree().create_timer(2.6).timeout.connect(func():
		if is_instance_valid(b) and b.get_meta("_armed_at", 0) == token:
			disarm(b)
	)
	return false


static func disarm(b: Button) -> void:
	if not b.has_meta("_armed"):
		return
	var was: Dictionary = b.get_meta("_armed")
	b.remove_meta("_armed")
	b.set_meta("_armed_at", 0)
	b.text = was["text"]
	b.icon_alignment = was["side"]
	for st: String in was["looks"]:
		if was["looks"][st] != null:
			b.add_theme_stylebox_override(st, was["looks"][st])
		else:
			b.remove_theme_stylebox_override(st)
	if b.has_meta("_red"):
		_tint(b)
	else:
		for n in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			b.remove_theme_color_override(n)
	b.reset_size()


## A button that deletes: red, and `what` runs once it is sure.
static func guard(b: Button, what: Callable, on_page := false) -> void:
	red(b)
	b.pressed.connect(func():
		if go(b, on_page):
			what.call()
	)

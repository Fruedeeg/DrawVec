extends CheckButton
## The switch for everything that is on or off. Name and switch share one row that can be tapped anywhere,
## so it is clear what belongs together. There are several looks to choose from in the settings, see
## LOOKS; all switches of the app change together.

const Tuning := preload("res://tuning.gd")
const Motion := preload("res://motion.gd")
const UiThemes := preload("res://ui_themes.gd")
const Skins := preload("res://control_skins.gd")

enum Look { SWITCH, SLIM, CHECK, FILLED, WORDS, LAMP, PLAIN }
const LOOKS := ["Switch", "Slim", "Check Box", "Filled Row", "On / Off", "Lamp", "Plain"]
enum Side { RIGHT, LEFT, AFTER }

static var pal: Dictionary = {}
static var _all: Array = []
static var _tidy_at := 200
static var _boxes := {}
static var _nothing: ImageTexture

var look := -1                           # a fixed one, for the samples in the settings
var _t := 0.0                            # 0 off, 1 on, and in between on the way
var _hover := false
var _mine: StyleBox                      # what it looks like, to notice when something else was put there
var _named := false


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	if _all.size() >= _tidy_at:           # windows are built anew all the time
		_all = _all.filter(func(w: WeakRef) -> bool: return w.get_ref() != null)
		_tidy_at = maxi(200, _all.size() * 2)
	_all.append(weakref(self))
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if _nothing == null:
		_nothing = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
	for k: String in ["checked", "unchecked", "checked_disabled", "unchecked_disabled", "checked_mirrored", "unchecked_mirrored", "checked_disabled_mirrored", "unchecked_disabled_mirrored"]:
		add_theme_icon_override(k, _nothing)
	add_theme_constant_override("h_separation", 0)
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	mouse_entered.connect(func():
		_hover = true
		queue_redraw())
	mouse_exited.connect(func():
		_hover = false
		queue_redraw())
	toggled.connect(func(_on: bool): _go())


func _ready() -> void:
	_t = float(button_pressed)
	restyle()


static func restyle_all() -> void:
	_boxes.clear()
	var left: Array = []
	for w: WeakRef in _all:
		var c: Object = w.get_ref()
		if c != null:
			left.append(w)
			c.restyle()
	_all = left


func _look() -> int:
	return look if look >= 0 else clampi(roundi(Tuning.toggle_look), 0, LOOKS.size() - 1)


# What the theme makes of the ordinary switch. Samples in the settings show it too.
func _skin() -> String:
	return str(pal.get("knob", ""))


func _side() -> int:
	if text == "":
		return Side.LEFT
	return Side.RIGHT if _look() in [Look.FILLED] else clampi(roundi(Tuning.toggle_side), 0, 2)


# How large the part is that shows the state.
func _mark() -> Vector2:
	var k := Tuning.toggle_size
	match _look():
		Look.SWITCH:
			if _skin() != "":
				return Skins.mark(_skin()) * k
		Look.SLIM: return Vector2(36, 20) * k
		Look.CHECK: return Vector2(20, 20) * k
		Look.FILLED: return Vector2(18, 18) * k
		Look.WORDS: return Vector2(66, 24) * k
		Look.LAMP: return Vector2(26, 12) * k
		Look.PLAIN: return Vector2(34, 18) * k
	return Vector2(40, 22) * k


func _has_back() -> bool:
	return text != "" and (_look() == Look.FILLED or Tuning.toggle_back > 0.0)


# The shade reaches a little beyond the row, so names line up with those of sliders and lists.
func _edge() -> float:
	return 9.0 if text != "" and (_look() == Look.FILLED or _flush()) else 0.0


# Beside sliders that are fields the shade can end where they do.
func _flush() -> bool:
	return Tuning.toggle_flush > 0.5 and Tuning.slider_field > 0.5 and _has_back()


## How much further apart switches have to stand than buttons to look the same.
func beyond() -> float:
	if text == "":
		return 0.0
	return 0.0 if _look() == Look.FILLED or _flush() else (12.0 if _has_back() else 10.0)


func restyle() -> void:
	if get_parent() is Control and get_parent().has_meta("btn_row"):
		Tuning.btn_row(get_parent())
	var m := _mark()
	var side := _side()
	var edge := _edge()
	_named = text != ""
	var tall := 0.0
	if text != "":
		var FineSlider: Script = load("res://fine_slider.gd")
		tall = Tuning.height(Tuning.toggle_h)
		if tall == 0.0 and Tuning.slider_field > 0.5:
			tall = FineSlider.field_height()
		if tall == 0.0:
			tall = Tuning.height(Tuning.row_height)
		if tall == 0.0:
			tall = 36.0 if UiIcons.touch_ui() else 30.0
	custom_minimum_size = Vector2(maxf(custom_minimum_size.x, m.x) if text == "" else custom_minimum_size.x, maxf(tall, m.y + (2.0 if text != "" else 0.0)))
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "hover_mirrored", "normal_mirrored", "pressed_mirrored", "hover_pressed_mirrored", "disabled_mirrored"]:
		add_theme_stylebox_override(st, _back(st, edge + (m.x + 9.0 if side == Side.LEFT and text != "" else 0.0), edge + (m.x + 9.0 if side != Side.LEFT else 0.0), int(pal.get("btn_radius", 6))))
	_mine = get_theme_stylebox("normal")
	queue_redraw()


# The row behind name and switch. All switches of a kind share these.
func _back(st: String, left: float, right: float, rad: int) -> StyleBox:
	var filled := _look() == Look.FILLED
	var on := st.contains("pressed")
	var hov := st.contains("hover")
	var key := "%s %s %d %d %d" % [on and filled, hov, left, right, 2 if filled else int(_has_back()) + 4 * int(_flush())]
	if _boxes.has(key):
		return _boxes[key]
	var txt: Color = pal.get("text", Color.WHITE)
	var acc := Color(pal.get("accent", Color.SKY_BLUE), 1.0)
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.set_corner_radius_all(mini(int(pal.get("pill_radius", rad)) if str(pal.get("btn_style", "")) == "pill" else rad, 18))
	if filled:
		sb.bg_color = Color(acc, 0.62 if hov else 0.5) if on else UiThemes.shade(pal, maxf(1.0, Tuning.toggle_back), hov, Tuning.toggle_sat)
		if int(pal.get("border_w", 1)) > 1:
			sb.border_color = pal.get("border", txt)
			sb.set_border_width_all(int(pal.get("border_w", 1)))
	elif _has_back():
		sb.bg_color = UiThemes.shade(pal, Tuning.toggle_back, hov, Tuning.toggle_sat)
		sb.expand_margin_left = 0 if _flush() else 6
		sb.expand_margin_right = 0 if _flush() else 6
	else:
		sb.draw_center = false
	sb.content_margin_left = left
	sb.content_margin_right = right
	# As high as the shade of a field, which leaves a pixel free above and below.
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	if _has_back() and Tuning.slider_field > 0.5:
		sb.expand_margin_top = -1
		sb.expand_margin_bottom = -1
	_boxes[key] = sb
	return sb


func _go() -> void:
	if not Motion.enabled or not is_visible_in_tree():
		_t = float(button_pressed)
		queue_redraw()
		return
	Motion.run(self, "toggle", _t, float(button_pressed), func(v: float):
		_t = v
		queue_redraw())


func _pill(r: Rect2, col: Color, rim := Color.TRANSPARENT, bw := 0.0) -> void:
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 10)
	sb.bg_color = col
	sb.set_corner_radius_all(int(_soft(r.size.y)))
	if bw > 0.0:
		sb.border_color = rim
		sb.set_border_width_all(ceili(bw))
	draw_style_box(sb, r)


# Round in most themes, square in those with sharp buttons.
func _soft(h: float) -> float:
	var rad := int(pal.get("btn_radius", 6))
	return 0.0 if rad == 0 else (3.0 if rad <= 2 else ceilf(h * 0.5))


func _draw() -> void:
	# A name that came later or a style from elsewhere: the switch needs its room next to the name.
	if _named != (text != "") or get_theme_stylebox("normal") != _mine:
		restyle.call_deferred()
	# Pressing without a signal leaves no other trace.
	if absf(_t - float(button_pressed)) > 0.001 and not (has_meta("_motion_toggle") and get_meta("_motion_toggle") is Tween and (get_meta("_motion_toggle") as Tween).is_running()):
		_t = float(button_pressed)
	var m := _mark()
	var edge := _edge()
	var x := size.x - edge - m.x
	match _side():
		Side.LEFT: x = edge
		Side.AFTER:
			var f := get_theme_font("font")
			x = minf(x, edge + f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size("font_size")).x + 10.0)
	var r := Rect2(Vector2(x, (size.y - m.y) * 0.5).round(), m)
	var a := 0.4 if disabled else 1.0
	var txt := Color(pal.get("text", Color.WHITE), a)
	var acc := Color(pal.get("accent", Color.SKY_BLUE), a)
	var light := bool(pal.get("is_light", false))
	var line := int(pal.get("border_w", 1)) > 1
	var on_acc := Color(Color(0.1, 0.12, 0.16) if acc.get_luminance() > 0.62 else Color.WHITE, a)
	match _look():
		Look.SWITCH when _skin() != "" and Skins.toggle(self, _skin(), r, _t, pal, _hover, a):
			pass
		Look.SWITCH:
			var off := Color(txt, (0.30 if _hover else 0.24) * a) if light else Color(txt, (0.30 if _hover else 0.22) * a)
			_pill(r, off.lerp(acc, _t), Color(pal.get("border", txt), a), 2.0 if line else 0.0)
			var d := m.y - 6.0
			var k := Rect2(r.position + Vector2(3.0 + (m.x - m.y) * _t, 3.0), Vector2(d, d))
			if not line:
				_pill(k.grow(0.5).grow_individual(0, -1, 0, 1), Color(0, 0, 0, 0.18 * a))
			_pill(k, Color(1, 1, 1, a).lerp(on_acc, _t) if light or _t > 0.0 else Color(1, 1, 1, 0.9 * a))
		Look.SLIM:
			var tr := Rect2(r.position + Vector2(1.0, m.y * 0.3), Vector2(m.x - 2.0, m.y * 0.4))
			_pill(tr, Color(txt, 0.26 * a).lerp(Color(acc, 0.5 * a), _t))
			var k := Rect2(r.position + Vector2((m.x - m.y) * _t, 0.0), Vector2(m.y, m.y)).grow(-1.0)
			_pill(k.grow_individual(0, -1, 0, 1), Color(0, 0, 0, 0.16 * a))
			_pill(k, (Color(0.99, 0.99, 1.0, a) if light else Color(0.80, 0.83, 0.88, a)).lerp(acc, _t), Color(pal.get("border", txt), a), 2.0 if line else (1.0 if light and _t < 0.5 else 0.0))
		Look.CHECK:
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 8)
			sb.set_corner_radius_all(mini(int(pal.get("btn_radius", 6)), int(m.y * 0.3)))
			sb.bg_color = Color(txt, (0.10 if _hover else 0.04) * a).lerp(acc, _t)
			sb.border_color = Color(txt, 0.5 * a).lerp(acc if not line else txt, _t)
			sb.set_border_width_all(2)
			draw_style_box(sb, r)
			_tick(r.grow(-m.y * 0.2), on_acc)
		Look.FILLED:
			_tick(r.grow(-m.y * 0.1), txt)
		Look.WORDS:
			var half := Vector2(m.x * 0.5, m.y)
			_pill(r, Color(txt, 0.11 * a), Color(pal.get("border", txt), a), 2.0 if line else 0.0)
			_pill(Rect2(r.position + Vector2(half.x * _t, 0.0), half).grow(-2.0), Color(txt, 0.28 * a).lerp(acc, _t))
			var f := get_theme_font("font", "Label")
			var fs := maxi(8, roundi(11.0 * Tuning.toggle_size))
			for i in 2:
				draw_string(f, r.position + Vector2(half.x * i, m.y * 0.5 + (f.get_ascent(fs) - f.get_descent(fs)) * 0.5), ["Off", "On"][i], HORIZONTAL_ALIGNMENT_CENTER, half.x, fs, (on_acc if i == 1 else txt) if (i == 1) == (_t > 0.5) else Color(txt, 0.55 * a))
		Look.LAMP:
			if _t > 0.0:
				_pill(r.grow(3.0), Color(acc, 0.28 * _t * a))
			_pill(r, Color(txt, (0.28 if _hover else 0.2) * a).lerp(acc, _t), Color(pal.get("border", txt), a), 2.0 if line else 0.0)
		Look.PLAIN:
			_pill(r, Color(txt, 0.0).lerp(acc, _t), Color(txt, 0.75 * a).lerp(acc, _t), 2.0)
			var d := m.y - 8.0
			_pill(Rect2(r.position + Vector2(4.0 + (m.x - m.y) * _t, 4.0), Vector2(d, d)), txt.lerp(on_acc, _t))


func _tick(r: Rect2, col: Color) -> void:
	if _t <= 0.02:
		return
	var p := PackedVector2Array([r.position + r.size * Vector2(0.12, 0.54), r.position + r.size * Vector2(0.40, 0.82), r.position + r.size * Vector2(0.90, 0.22)])
	# It is drawn from left to right.
	var way := PackedVector2Array([p[0], p[0].lerp(p[1], minf(1.0, _t * 2.5))])
	if _t > 0.4:
		way.append(p[1].lerp(p[2], (_t - 0.4) / 0.6))
	draw_polyline(way, col, maxf(2.0, r.size.y * 0.16), true)

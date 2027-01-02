extends Control
## A strip to press on with the pen: how hard it is pressed, and what becomes of it.

signal enough                            # there is something to go by for match_hand()

const Tuning := preload("res://tuning.gd")
const LONG := 180

var pal: Callable                        # colors of the theme
var _raw := PackedFloat32Array()
var _all := PackedFloat32Array()
var _down := false


func _init() -> void:
	custom_minimum_size.y = 92.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	set_meta("no_scroll", true)
	set_process(false)


func _ready() -> void:
	set_process(_down)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton or ev is InputEventScreenTouch:
		_down = ev.pressed
		set_process(_down)
		accept_event()
	elif ev is InputEventMouseMotion or ev is InputEventScreenDrag:
		if _down:
			_take(ev.pressure)
			accept_event()


# On the iPad the pressure doesn't come with the event.
func _process(_d: float) -> void:
	if IOSBridge.is_available():
		IOSBridge.poll_udp_now()
		if IOSBridge.pencil_active:
			_take(IOSBridge.pencil_pressure)


func _take(p: float) -> void:
	if p <= 0.0 or p > 0.9999:
		return
	InkCanvas.note_pressure(p)
	_raw.append(p)
	if _raw.size() > LONG:
		_raw.remove_at(0)
	_all.append(p)
	if _all.size() == 60:
		enough.emit()
	queue_redraw()


## How hard it is pressed right now, or -1.
static func now() -> float:
	return InkCanvas.pen_pressure if Time.get_ticks_msec() - InkCanvas.pen_pressure_msec < 150 else -1.0


func knows_hand() -> bool:
	return _all.size() >= 60


## [ignore below, full at] for the way it was pressed so far.
func match_hand() -> Array:
	var l := Array(_all)
	l.sort()
	return [snappedf(clampf(float(l[l.size() / 20]) * 0.6, 0.0, 0.4), 0.01), snappedf(clampf(float(l[l.size() * 24 / 25]), 0.3, 1.0), 0.01)]


func forget() -> void:
	_raw.clear()
	_all.clear()
	queue_redraw()


func _draw() -> void:
	var c: Dictionary = pal.call()
	var txt: Color = c["text"]
	var acc := Color(c["accent"], 1.0)
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.bg_color = Color(txt, 0.06)
	sb.border_color = Color(txt, 0.16)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(mini(10, int(c.get("btn_radius", 8))))
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	var font := get_theme_font("font", "Label")
	if _raw.size() < 2:
		draw_string(font, Vector2(0, size.y * 0.5 + 5.0), "Write here with your pen", HORIZONTAL_ALIGNMENT_CENTER, size.x, UiIcons.whole_text(13), Color(txt, 0.55))
		return
	var top := 22.0
	var high := size.y - top - 8.0
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	for i in _raw.size():
		var x := 8.0 + (size.x - 16.0) * float(i + LONG - _raw.size()) / (LONG - 1)
		a.append(Vector2(x, top + high * (1.0 - _raw[i])))
		b.append(Vector2(x, top + high * (1.0 - PenDynamics.pen_pressure(_raw[i]))))
	draw_polyline(a, Color(txt, 0.35), 1.5, true)
	draw_polyline(b, acc, 2.5, true)
	draw_string(font, Vector2(10, 16), "Pressed %d%%" % roundi(_raw[-1] * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, UiIcons.whole_text(12), Color(txt, 0.6))
	draw_string(font, Vector2(0, 16), "Counts as %d%%" % roundi(PenDynamics.pen_pressure(_raw[-1]) * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 10.0, UiIcons.whole_text(12), acc)

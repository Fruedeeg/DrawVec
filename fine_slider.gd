extends HSlider
## A slider for exact values. Moving the finger away from the line slows it down, and so does Shift.
## A small mark shows the value one started from.

signal fine_changed(on: bool)

var coarse := 0.0                        # steps while dragging normally, 0: like step
var origin := NAN                        # where the mark is
var tint := Color.WHITE
var _held := false
var _fine := false
var _raw := 0.0


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	scrollable = false


func set_origin(v: float) -> void:
	if v != origin and not (is_nan(v) and is_nan(origin)):
		origin = v
		queue_redraw()


# Where a value lies on the line, 0 to 1. The size runs from thin to wide in even ratios.
func _ratio_of(v: float) -> float:
	if exp_edit and min_value > 0.0:
		return log(v / min_value) / log(max_value / min_value)
	return (v - min_value) / maxf(max_value - min_value, 0.000001)


func _value_at(r: float) -> float:
	r = clampf(r, 0.0, 1.0)
	return min_value * pow(max_value / min_value, r) if exp_edit and min_value > 0.0 else lerpf(min_value, max_value, r)


func _span() -> float:
	return maxf(1.0, size.x - 16.0)


func _set_to(v: float, exact: bool) -> void:
	var st := step if exact or coarse <= 0.0 else coarse
	value = clampf(min_value + snappedf(v - min_value, st) if st > 0.0 else v, min_value, max_value)


func _gui_input(ev: InputEvent) -> void:
	if not editable:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if ev.pressed:
			_held = true
			_raw = _ratio_of(value)
			var at := 8.0 + _span() * _raw
			if absf(ev.position.x - at) > 20.0:
				_raw = clampf((ev.position.x - 8.0) / _span(), 0.0, 1.0)
				_set_to(_value_at(_raw), false)
			drag_started.emit()
		elif _held:
			_held = false
			_be_fine(false)
			drag_ended.emit(true)
	elif ev is InputEventMouseMotion and _held:
		accept_event()
		var far := absf(ev.position.y - size.y * 0.5)
		var slow := 1.0 if far < 44.0 else (0.25 if far < 110.0 else 0.08)
		if ev.shift_pressed:
			slow = minf(slow, 0.12)
		_be_fine(slow < 1.0)
		_raw = clampf(_raw + ev.relative.x * slow / _span(), 0.0, 1.0)
		_set_to(_value_at(_raw), _fine)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SCROLL_BEGIN and _held:
		_held = false
		_be_fine(false)


func _be_fine(on: bool) -> void:
	if _fine != on:
		_fine = on
		fine_changed.emit(on)


func _draw() -> void:
	if is_nan(origin) or is_equal_approx(origin, value) or max_value <= min_value:
		return
	var x := 8.0 + _span() * clampf(_ratio_of(clampf(origin, min_value, max_value)), 0.0, 1.0)
	draw_line(Vector2(x, size.y * 0.5 - 8.0), Vector2(x, size.y * 0.5 + 8.0), Color(tint, 0.55), 2.0)

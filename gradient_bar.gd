extends VBoxContainer
## A gradient to edit: tap to add a color, drag to move it, drag it off to take it out.

signal changed(grad: Array)
signal selected(i: int)

const Brush := preload("res://ink_brush.gd")
const READY := [
	["Sunset", [[0.0, "2b1055"], [0.35, "d53369"], [0.7, "ff8a3d"], [1.0, "ffe29a"]]], ["Ocean", [[0.0, "03045e"], [0.45, "0077b6"], [0.75, "00b4d8"], [1.0, "caf0f8"]]],
	["Forest", [[0.0, "132a13"], [0.4, "31572c"], [0.75, "90a955"], [1.0, "ecf39e"]]], ["Fire", [[0.0, "3b0000"], [0.35, "d00000"], [0.7, "ff8800"], [1.0, "fff3b0"]]],
	["Gold", [[0.0, "6b4f12"], [0.3, "d4af37"], [0.5, "fff6c8"], [0.7, "d4af37"], [1.0, "6b4f12"]]], ["Neon", [[0.0, "00f5d4"], [0.35, "00bbf9"], [0.65, "9b5de5"], [1.0, "f15bb5"]]],
	["Pastel", [[0.0, "ffd6e0"], [0.33, "ffef9f"], [0.66, "c1fba4"], [1.0, "a2d2ff"]]], ["Rainbow", [[0.0, "e53935"], [0.2, "fb8c00"], [0.4, "fdd835"], [0.6, "43a047"], [0.8, "1e88e5"], [1.0, "8e24aa"]]],
	["Heat", [[0.0, "000080"], [0.25, "00b7ff"], [0.5, "5dff5d"], [0.75, "ffd500"], [1.0, "d00000"]]], ["Chrome", [[0.0, "1f2937"], [0.45, "e5e7eb"], [0.55, "6b7280"], [1.0, "f9fafb"]]],
	["Skin", [[0.0, "4a2c2a"], [0.4, "a0674b"], [0.75, "e0ac85"], [1.0, "ffe3cf"]]], ["Pen Fades", [[0.0, "1"], [1.0, "2"]]],
]

var pal: Dictionary = {}
var grad: Array = []
var c1 := Color.BLACK
var c2 := Color.WHITE
var at := -1                             # the color that is selected
var _bar: Control
var _held := -1


func setup(theme_def: Dictionary) -> void:
	pal = theme_def
	add_theme_constant_override("separation", 6)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(0, 52)
	_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_bar.draw.connect(_draw_bar)
	_bar.gui_input.connect(_on_bar)
	add_child(_bar)
	var g := HFlowContainer.new()
	g.add_theme_constant_override("h_separation", 5)
	g.add_theme_constant_override("v_separation", 5)
	add_child(g)
	for e: Array in READY:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(62, 24)
		b.tooltip_text = e[0]
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.draw.connect(func(): _paint(b, Rect2(Vector2(1, 1), b.size - Vector2(2, 2)), e[1], b.is_hovered() or hash(grad) == hash(e[1])))
		b.pressed.connect(func():
			at = -1
			grad = (e[1] as Array).duplicate(true)
			changed.emit(grad)
			selected.emit(-1)
			_bar.queue_redraw()
		)
		g.add_child(b)


func show_grad(g: Array, a: Color, b: Color) -> void:
	if _held >= 0:
		return
	grad = g.duplicate(true)
	c1 = a
	c2 = b
	at = mini(at, grad.size() - 1)
	_bar.queue_redraw()
	for ch in get_child(1).get_children():
		ch.queue_redraw()


func set_selected_color(hex: String) -> void:
	if at >= 0 and at < grad.size():
		grad[at][1] = hex
		changed.emit(grad)
		_bar.queue_redraw()


func color_of(i: int) -> Color:
	var h := str(grad[i][1])
	return c1 if h == "1" else (c2 if h == "2" else Color.html(h))


func _paint(ci: Control, r: Rect2, g: Array, ring := false) -> void:
	var cs := Brush.ramp(c1, c2, g)
	var n := 32
	for i in n:
		var x0 := r.position.x + r.size.x * i / n
		var x1 := r.position.x + r.size.x * (i + 1) / n
		var a := cs[i * 2]
		var b := cs[mini(64, i * 2 + 2)]
		ci.draw_polygon(PackedVector2Array([Vector2(x0, r.position.y), Vector2(x1, r.position.y), Vector2(x1, r.end.y), Vector2(x0, r.end.y)]), PackedColorArray([a, b, b, a]))
	ci.draw_rect(r, Color(pal.get("accent", Color.SKY_BLUE), 1.0) if ring else Color(pal.get("text", Color.WHITE), 0.25), false, 1.5 if ring else 1.0)


func _x(t: float) -> float:
	return 10.0 + t * (_bar.size.x - 20.0)


func _draw_bar() -> void:
	_paint(_bar, Rect2(10, 2, _bar.size.x - 20, 26), grad)
	for i in grad.size():
		var p := Vector2(_x(grad[i][0]), 39)
		var on := i == at
		_bar.draw_line(Vector2(p.x, 26), Vector2(p.x, 34), Color(pal.get("text", Color.WHITE), 0.7), 1.5)
		_bar.draw_circle(p, 10.5 if on else 9.0, Color(0, 0, 0, 0.35), true, -1.0, true)
		_bar.draw_circle(p, 9.5 if on else 8.0, Color(pal.get("accent", Color.SKY_BLUE), 1.0) if on else Color(pal.get("text", Color.WHITE), 0.75), true, -1.0, true)
		_bar.draw_circle(p, 6.5, color_of(i), true, -1.0, true)
	if _held >= 0 and _held < grad.size():
		var p := Vector2(_x(grad[_held][0]), 15)
		var txt := "%d%%" % roundi(float(grad[_held][0]) * 100.0)
		var f := _bar.get_theme_font("font", "Label")
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, UiIcons.whole_text(11)).x + 12.0
		var r := Rect2(clampf(p.x - w * 0.5, 2.0, _bar.size.x - w - 2.0), 4.0, w, 20.0)
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		sb.bg_color = Color(pal.get("hud_bg", Color.BLACK), 0.92)
		sb.border_color = Color(pal.get("accent", Color.SKY_BLUE), 0.85)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(UiIcons.soft(5))
		_bar.draw_style_box(sb, r)
		_bar.draw_string(f, r.position + Vector2(6, 14), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, UiIcons.whole_text(11), pal.get("text", Color.WHITE))


func _on_bar(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_held = -1
			for i in grad.size():
				if absf(_x(grad[i][0]) - ev.position.x) < 12.0 and (_held < 0 or absf(_x(grad[i][0]) - ev.position.x) < absf(_x(grad[_held][0]) - ev.position.x)):
					_held = i
			if _held < 0 and grad.size() < 10:
				var t := clampf((ev.position.x - 10.0) / (_bar.size.x - 20.0), 0.0, 1.0)
				var c := Brush.ramp(c1, c2, grad)[roundi(t * 64.0)]
				grad.append([snappedf(t, 0.01), c.to_html(false)])
				_sort(grad.size() - 1)
				changed.emit(grad)
			at = _held
			selected.emit(at)
		else:
			if _held >= 0 and ev.position.y > 95.0 and grad.size() > 2:
				remove()
			_held = -1
		_bar.queue_redraw()
		_bar.accept_event()
	elif ev is InputEventMouseMotion and _held >= 0:
		grad[_held][0] = snappedf(clampf((ev.position.x - 10.0) / (_bar.size.x - 20.0), 0.0, 1.0), 0.01)
		_sort(_held)
		at = _held
		changed.emit(grad)
		_bar.queue_redraw()
		_bar.accept_event()


func _sort(i: int) -> void:
	var e: Array = grad[i]
	grad.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_held = grad.find(e)


func remove() -> void:
	if at >= 0 and grad.size() > 2:
		grad.remove_at(at)
		at = -1
		changed.emit(grad)
		selected.emit(-1)
		_bar.queue_redraw()


## The other way round.
func flip() -> void:
	grad.reverse()
	for e: Array in grad:
		e[0] = snappedf(1.0 - float(e[0]), 0.001)
	at = -1
	changed.emit(grad)
	_bar.queue_redraw()

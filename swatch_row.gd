extends HFlowContainer
## A row of round color swatches; "" stands for "no color". Used wherever something can be
## given a color, so picking one looks and feels the same everywhere.

signal picked(hex: String)

var colors: Array = []
var current := ""
var dot := 13.0
var ring := Color(0.42, 0.68, 1.0)
var ink := Color(1, 1, 1)


func setup(p_colors: Array, p_current: String, p_ring: Color, p_ink: Color, btn := 40.0) -> void:
	colors = p_colors
	current = p_current
	ring = p_ring
	ink = p_ink
	dot = btn * 0.32
	add_theme_constant_override("h_separation", 0)
	add_theme_constant_override("v_separation", 0)
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	for hex: String in colors:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(btn, btn)
		b.tooltip_text = "No color" if hex.is_empty() else ""
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.draw.connect(_draw_swatch.bind(b, hex))
		b.pressed.connect(func():
			set_current(hex)
			picked.emit(hex)
		)
		add_child(b)


func set_current(hex: String) -> void:
	current = hex
	for ch: Control in get_children():
		ch.queue_redraw()


func _draw_swatch(b: Button, hex: String) -> void:
	var c := b.size * 0.5
	if hex.is_empty():
		b.draw_arc(c, dot - 1.0, 0.0, TAU, 32, Color(ink, 0.55), 1.6, true)
		var d := Vector2(dot - 1.0, -(dot - 1.0)) * 0.7071
		b.draw_line(c - d, c + d, Color(ink, 0.55), 1.6, true)
	else:
		b.draw_circle(c, dot, Color.html(hex), true, -1.0, true)
	if hex == current:
		b.draw_arc(c, dot + 3.5, 0.0, TAU, 36, ring, 2.2, true)

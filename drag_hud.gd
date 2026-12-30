extends Control
## Shows what a drag with several fingers changes: the size of the tool as it is on the page, or a value.

var pal: Dictionary = {}
var text := ""
var ring := -1.0                         # radius in pixels, below 0: none
var ink := Color.BLACK
var at := Vector2.ZERO
var _fade: Tween


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 30
	visible = false
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func show_value(t: String, p: Vector2, radius := -1.0, color := Color.BLACK) -> void:
	text = t
	ring = radius
	ink = color
	at = p.clamp(Vector2(90, 90), (size - Vector2(90, 60)).max(Vector2(90, 90)))
	if _fade != null:
		_fade.kill()
	modulate.a = 1.0
	visible = true
	queue_redraw()


func done() -> void:
	if not visible:
		return
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_interval(0.35)
	_fade.tween_property(self, "modulate:a", 0.0, 0.18)
	_fade.tween_callback(hide)


func _draw() -> void:
	var f := get_theme_font("font", "Label")
	var acc := Color(pal.get("accent", Color("3b82f6")), 1.0)
	var y := at.y
	if ring >= 0.0:
		var r := clampf(ring, 0.75, minf(size.x, size.y) * 0.48)
		draw_circle(at, r, Color(ink, minf(ink.a, 0.85)), true, -1.0, true)
		draw_arc(at, r + 1.5, 0, TAU, 72, Color(1, 1, 1, 0.9), 3.0, true)
		draw_arc(at, r + 1.5, 0, TAU, 72, acc, 1.5, true)
		y -= r + 34.0
		if y < 26.0:
			y = minf(size.y - 26.0, at.y + r + 34.0)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 28.0
	var b := Rect2(at.x - w * 0.5, y - 17.0, w, 34.0)
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.bg_color = Color(pal.get("hud_bg", Color("1e2230")), 1.0)
	sb.border_color = Color(pal.get("border", Color.GRAY), 0.6)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(UiIcons.soft(12))
	sb.shadow_size = 6
	sb.shadow_color = Color(0, 0, 0, 0.18)
	draw_style_box(sb, b)
	draw_string(f, Vector2(b.position.x, b.position.y + 17.0 + (f.get_ascent(17) - f.get_descent(17)) * 0.5), text, HORIZONTAL_ALIGNMENT_CENTER, w, 17, Color(pal.get("text", Color.WHITE), 1.0))

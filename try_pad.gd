extends Control
## The sample on top of the brush editor. One can draw on it, and what was drawn is redone with every
## change of the brush, so its effect can be seen on one's own strokes.

const InkSample := preload("res://ink_sample.gd")
const PP := preload("res://tool_presets_panel.gd")

var pal: Dictionary = {}
var paper := Color.WHITE
var dark := false
var preset: Dictionary = {}
var tracks: Array = []                   # own strokes: {p, raw, v, tilt, seed}
var can_draw := true
var _ink: InkSample
var _now: Dictionary = {}
var _last := 0
var _clear: Button
var _hint: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_ink = InkSample.new()
	_ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	add_child(_ink)
	_hint = Label.new()
	_hint.text = "Draw here"
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.position = Vector2(10, 5)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	_clear = Button.new()
	_clear.text = "Clear"
	_clear.focus_mode = Control.FOCUS_NONE
	_clear.add_theme_font_size_override("font_size", 12)
	_clear.visible = false
	_clear.pressed.connect(func():
		tracks.clear()
		refresh()
	)
	add_child(_clear)


func _draw() -> void:
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.bg_color = paper
	sb.set_corner_radius_all(int(pal.get("btn_radius", 6)))
	if int(pal.get("border_w", 1)) > 1:
		sb.border_color = pal["border"]
		sb.set_border_width_all(2)
	draw_style_box(sb, Rect2(Vector2.ZERO, size))


func show_preset(p: Dictionary) -> void:
	preset = p
	refresh()


func refresh() -> void:
	queue_redraw()
	_clear.visible = not tracks.is_empty()
	_clear.position = Vector2(size.x - 58, 5)
	_hint.visible = can_draw and tracks.is_empty() and size.x > 420.0
	_hint.add_theme_color_override("font_color", Color(0, 0, 0, 0.4) if paper.get_luminance() > 0.5 else Color(1, 1, 1, 0.45))
	var p := preset
	var pp := paper
	var dk := dark
	var own := tracks
	_ink.show_with(func(ci: Control, r: Rect2):
		if not own.is_empty() and p.get("tool_kind", "") in ["pen", "highlighter"]:
			PP.draw_tracks(ci, own, p, dk, pp)
			return
		var most := 420.0 if p.get("tool_kind", "") == "pen" else 270.0
		if r.size.x > most:
			r = Rect2(r.get_center().x - most * 0.5, r.position.y, most, r.size.y)
		PP.draw_sample(ci, r, p, dk, pp)
	)


func _gui_input(ev: InputEvent) -> void:
	if not can_draw:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_now = {"p": PackedVector2Array([ev.position - Vector2(4, 4)]), "raw": PackedFloat32Array([0.4]), "v": PackedFloat32Array([200.0]), "tilt": PackedVector2Array([Vector2.ZERO]), "seed": randi() & 1023}
			_last = Time.get_ticks_usec()
			tracks.append(_now)
			if tracks.size() > 8:
				tracks.pop_front()
		else:
			_now = {}
		refresh()
		accept_event()
	elif ev is InputEventMouseMotion and not _now.is_empty():
		var ps: PackedVector2Array = _now["p"]
		var q: Vector2 = ev.position - Vector2(4, 4)
		var l := q.distance_to(ps[ps.size() - 1])
		if l < 2.0 or ps.size() > 700:
			return
		var t := Time.get_ticks_usec()
		var v := clampf(l / maxf(0.004, (t - _last) / 1000000.0), 0.0, 4000.0)
		_last = t
		# A little smoother than the hand, like on the page.
		if ps.size() > 1:
			q = ps[ps.size() - 1].lerp(q, 0.6)
		ps.append(q)
		_now["p"] = ps
		var vs: PackedFloat32Array = _now["v"]
		vs.append(lerpf(vs[vs.size() - 1], v, 0.25))
		_now["v"] = vs
		var raw: PackedFloat32Array = _now["raw"]
		# A mouse has no pressure: slow counts as firm.
		var p: float = ev.pressure if ev.pressure > 0.0 and ev.pressure < 0.999 else clampf(1.0 - vs[vs.size() - 1] / 2200.0, 0.25, 0.85)
		raw.append(lerpf(raw[raw.size() - 1], p, 0.3))
		_now["raw"] = raw
		var tl: PackedVector2Array = _now["tilt"]
		tl.append(ev.tilt)
		_now["tilt"] = tl
		refresh()
		accept_event()

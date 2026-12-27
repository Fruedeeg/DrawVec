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
var original: Dictionary = {}            # the pen before the changes, to compare with
var _kind: Button
var _old: Button
var _shows_old := false
static var sample := 0
const SAMPLES := ["Wave", "Pressure", "Crossing", "Writing"]
## What the pen is doing right now, for the curves: input -> 0 to 1, or nothing.
static var now := {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _ink != null and not preset.is_empty():
		refresh()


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
	_kind = _chip("Another sample line")
	_kind.pressed.connect(func():
		tracks.clear()
		sample = (sample + 1) % SAMPLES.size()
		refresh()
	)
	_old = _chip("Hold to see the pen without your changes")
	_old.text = "Original"
	_old.button_down.connect(func():
		_shows_old = true
		refresh()
	)
	_old.button_up.connect(func():
		_shows_old = false
		refresh()
	)


func _chip(tip: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	b.add_theme_font_size_override("font_size", 12)
	b.custom_minimum_size = Vector2(64, 30 if UiIcons.touch_ui() else 24)
	b.modulate.a = 0.85
	add_child(b)
	return b


# Strokes that show more than a wave does: how pressure works, what happens where lines cross.
func _built() -> Array:
	var w := size.x - 8.0
	var h := size.y - 8.0
	var out := []
	var add := func(pts: PackedVector2Array, press: Callable):
		var raw := PackedFloat32Array()
		var v := PackedFloat32Array()
		var tl := PackedVector2Array()
		for i in pts.size():
			raw.append(press.call(i / maxf(1.0, pts.size() - 1.0)))
			v.append(500.0)
			tl.append(Vector2.ZERO)
		out.append({"p": pts, "raw": raw, "v": v, "tilt": tl, "seed": 40 + out.size()})
	var even := func(_t: float) -> float: return 0.6
	match sample:
		1:
			var a := PackedVector2Array()
			for i in 90:
				a.append(Vector2(w * (0.1 + 0.8 * i / 89.0), h * 0.5))
			add.call(a, func(t: float) -> float: return t)
		2:
			for k in 3:
				var a := PackedVector2Array()
				for i in 50:
					a.append(Vector2(w * (0.1 + 0.36 * i / 49.0), h * (0.25 + 0.25 * k) + 3.0 * sin(i * 0.2)))
				add.call(a, even)
			for k in 3:
				var a := PackedVector2Array()
				for i in 40:
					a.append(Vector2(w * (0.18 + 0.1 * k) + 3.0 * sin(i * 0.2), h * (0.12 + 0.76 * i / 39.0)))
				add.call(a, even)
			var z := PackedVector2Array()
			for i in 180:
				z.append(Vector2(w * (0.56 + 0.34 * i / 179.0), h * (0.5 + 0.34 * asin(sin(i * 0.42)) / 1.57)))
			add.call(z, even)
		3:
			var a := PackedVector2Array()
			for i in 260:
				var t := i / 259.0
				var turn := t * TAU * 9.0
				var tall := h * (0.16 + 0.1 * maxf(0.0, sin(t * TAU * 2.6)))
				a.append(Vector2(w * (0.14 + 0.72 * t) - w * 0.018 * sin(turn), h * 0.56 - tall * cos(turn)))
			add.call(a, func(t: float) -> float: return 0.55 + 0.25 * cos(t * TAU * 9.0 + 1.6))
	return out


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
	_kind.text = SAMPLES[sample]
	_kind.visible = can_draw and size.y > 66.0
	_kind.position = Vector2(6, size.y - _kind.size.y - 6)
	_old.visible = can_draw and not original.is_empty() and size.y > 66.0
	_old.position = Vector2(size.x - _old.size.x - 6, size.y - _old.size.y - 6)
	_hint.add_theme_color_override("font_color", Color(0, 0, 0, 0.4) if paper.get_luminance() > 0.5 else Color(1, 1, 1, 0.45))
	var p := original if _shows_old and not original.is_empty() else preset
	var pp := paper
	var dk := dark
	var own := tracks if not tracks.is_empty() or sample == 0 or not can_draw else _built()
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
			now.clear()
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
		now = {"pressure": raw[-1], "speed": clampf(vs[-1] / 2500.0, 0.0, 1.0), "tilt": clampf(ev.tilt.length(), 0.0, 1.0)}
		_now["raw"] = raw
		var tl: PackedVector2Array = _now["tilt"]
		tl.append(ev.tilt)
		_now["tilt"] = tl
		refresh()
		accept_event()

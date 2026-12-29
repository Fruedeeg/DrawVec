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
var quiet := false                       # no text on the paper
var _old_badge: PanelContainer
var _old_badge_lbl: Label
var original: Dictionary = {}            # the pen before the changes, to compare with
var _kind: Button
var _old: Button
var _shows_old := false
const Tuning := preload("res://tuning.gd")
signal page_eraser(on: bool)
var for_size := false                    # only shows how thick the tool is
var size_now := 1.0
var zoom := 1.0                          # of the page
static var at_zoom := true               # as it looks on the page right now, or as at 100%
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

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(s, 6)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	var overlay := VBoxContainer.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(overlay)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 6)
	overlay.add_child(top_row)

	_hint = Label.new()
	_hint.text = "Test Here"
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_row.add_child(_hint)

	var top_left_spacer := Control.new()
	top_left_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_left_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(top_left_spacer)

	_old_badge = PanelContainer.new()
	_old_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_old_badge.visible = false
	_old_badge_lbl = Label.new()
	_old_badge_lbl.text = "Showing Original"
	_old_badge_lbl.add_theme_font_size_override("font_size", 11)
	_old_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_old_badge.add_child(_old_badge_lbl)
	top_row.add_child(_old_badge)

	var top_right_spacer := Control.new()
	top_right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(top_right_spacer)

	_clear = _chip("Clear your test strokes")
	_clear.text = "Clear"
	_clear.visible = false
	_clear.pressed.connect(func():
		tracks.clear()
		refresh()
	)
	top_row.add_child(_clear)

	var mid_spacer := Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(mid_spacer)

	var bot_row := HBoxContainer.new()
	bot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_row.add_theme_constant_override("separation", 6)
	overlay.add_child(bot_row)

	_kind = _chip("Another sample line")
	_kind.pressed.connect(func():
		if for_size and str(preset.get("tool_kind", "")) in ["eraser", "lasso_eraser"]:
			page_eraser.emit(Tuning.eraser_on_page < 0.5)
			return
		if for_size:
			at_zoom = not at_zoom
			refresh()
			return
		tracks.clear()
		sample = (sample + 1) % SAMPLES.size()
		refresh()
	)
	bot_row.add_child(_kind)

	var bot_spacer := Control.new()
	bot_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_row.add_child(bot_spacer)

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
	bot_row.add_child(_old)


func _chip(tip: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	b.add_theme_font_size_override("font_size", 11)
	b.custom_minimum_size = Vector2(0, 28 if UiIcons.touch_ui() else 23)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


func _style_chips() -> void:
	var light_paper := paper.get_luminance() > 0.5
	var rad := mini(int(pal.get("btn_radius", 6)), 8)
	var bg := Color(1, 1, 1, 0.78) if light_paper else Color(0.08, 0.09, 0.12, 0.72)
	var bg_h := Color(1, 1, 1, 0.94) if light_paper else Color(0.14, 0.16, 0.22, 0.9)
	var bd := Color(0, 0, 0, 0.14) if light_paper else Color(1, 1, 1, 0.18)
	var fg := Color(0.1, 0.12, 0.16, 0.88) if light_paper else Color(0.95, 0.96, 0.98, 0.92)
	var make_sb := func(c: Color, b: Color) -> StyleBoxFlat:
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		sb.bg_color = c
		sb.border_color = b
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(rad)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		return sb
	var norm: StyleBoxFlat = make_sb.call(bg, bd)
	var hov: StyleBoxFlat = make_sb.call(bg_h, Color(pal.get("accent", Color.SKY_BLUE), 0.55))
	var acc := Color(pal.get("accent", Color.SKY_BLUE), 1.0)
	var prs: StyleBoxFlat = make_sb.call(Color(acc, 0.25), acc)
	for b: Button in [_clear, _kind, _old]:
		b.add_theme_stylebox_override("normal", norm)
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_stylebox_override("pressed", prs)
		b.add_theme_color_override("font_color", fg)
		b.add_theme_color_override("font_hover_color", fg)
		b.add_theme_color_override("font_pressed_color", fg)
	var bsb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	bsb.bg_color = Color(acc, 0.92)
	bsb.set_corner_radius_all(rad)
	bsb.content_margin_left = 8
	bsb.content_margin_right = 8
	bsb.content_margin_top = 2
	bsb.content_margin_bottom = 2
	_old_badge.add_theme_stylebox_override("panel", bsb)
	_old_badge_lbl.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1) if acc.get_luminance() > 0.55 else Color.WHITE)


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
		sb.set_border_width_all(int(pal.get("border_w", 2)))
	else:
		sb.border_color = Color(pal.get("border", Color(0.5, 0.5, 0.5)), 0.35)
		sb.set_border_width_all(1)
	draw_style_box(sb, Rect2(Vector2.ZERO, size))


func show_preset(p: Dictionary) -> void:
	preset = p
	refresh()


func refresh() -> void:
	queue_redraw()
	_style_chips()
	_clear.visible = not tracks.is_empty()
	_hint.visible = not quiet and can_draw and tracks.is_empty() and not _shows_old and size.x >= 250.0
	_old_badge.visible = can_draw and _shows_old and not original.is_empty()
	_kind.text = SAMPLES[sample]
	_kind.visible = can_draw and size.y >= 62.0
	_old.text = "Hold: Original" if size.x >= 380.0 else "Original"
	_old.visible = can_draw and not original.is_empty() and size.y >= 62.0
	_hint.add_theme_color_override("font_color", Color(0, 0, 0, 0.42) if paper.get_luminance() > 0.5 else Color(1, 1, 1, 0.48))
	_kind.tooltip_text = "Another sample line"
	if for_size:
		_show_size()
		return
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


# A line, a letter or a ring in the size it has on the screen. Nothing is made smaller to fit.
func _show_size() -> void:
	var what := str(preset.get("tool_kind", "pen"))
	var ring := what in ["eraser", "lasso_eraser"]
	# An eraser has one size on the screen, or one on the page that grows with the view.
	var on_page := Tuning.eraser_on_page > 0.5
	var k := zoom if (on_page if ring else at_zoom) else 1.0
	_old.visible = false
	_clear.visible = false
	_kind.visible = true
	_kind.text = ("On the Page" if on_page else "On the Screen") if ring else ("On the Page" if at_zoom else "At 100%")
	_kind.tooltip_text = "As it looks at the zoom you are at" if at_zoom else "As it looks without zoom"
	if ring:
		_kind.tooltip_text = "The eraser grows when you zoom in" if on_page else "The eraser keeps its size when you zoom"
	_hint.visible = false
	var px := size_now * k
	var p := preset.duplicate(true)
	_ink.show_with(func(ci: Control, r: Rect2):
		var ink := PP.ink_of(p, dark)
		var mid := r.get_center()
		if ring:
			ci.draw_arc(mid, px, 0.0, TAU, 64, Color(0.5, 0.52, 0.56), 1.5, true)
			ci.draw_circle(mid, px, Color(0.5, 0.52, 0.56, 0.16), true, -1.0, true)
		elif what == "text":
			var f := ci.get_theme_font("font", "Label")
			var fs := clampi(roundi(px), 1, 600)
			var w := f.get_string_size("Aa", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			ci.draw_string(f, Vector2(mid.x - w * 0.5, mid.y + f.get_ascent(fs) * 0.36), "Aa", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		else:
			var st: Dictionary = p.get("settings", {})
			st["highlighter_size" if what == "highlighter" else "brush_size"] = px
			var t := {"p": PackedVector2Array(), "raw": PackedFloat32Array(), "v": PackedFloat32Array(), "tilt": PackedVector2Array(), "seed": 41}
			var side := minf(px * 0.5 + 12.0, r.size.x * 0.3)
			for i in 61:
				var x := i / 60.0
				t["p"].append(Vector2(lerpf(r.position.x + side, r.end.x - side, x), mid.y - sin(x * TAU) * clampf((r.size.y - px) * 0.3, 0.0, 14.0)))
				t["raw"].append(0.75)
				t["v"].append(420.0)
				t["tilt"].append(Vector2.ZERO)
			PP.draw_tracks(ci, [t], p, dark, paper)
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

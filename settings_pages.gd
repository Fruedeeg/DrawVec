extends RefCounted
## What is on the pages of the settings window. Tool settings are not here: they live in the
## window of each tool, those of the toolbar and the tab bar in theirs.

const UiThemes := preload("res://ui_themes.gd")
const Motion := preload("res://motion.gd")
const SwatchRow := preload("res://swatch_row.gd")
const Papers := preload("res://papers.gd")
const Keymap := preload("res://keymap.gd")

var ws: Control                          # the workspace
var _sync: Array[Callable] = []
var _busy := false
var _theme_grid: GridContainer
var _storage: Label



func setup(workspace: Control, page: Callable) -> void:
	ws = workspace
	for e in [["Appearance", _appearance], ["Paper", _paper], ["Writing & Touch", _writing], ["PDF & Images", _pdf], ["General", _general], ["Shortcuts", _shortcuts], ["Performance", _performance]]:
		_todo[e[0]] = [e[1], page.call(e[0])]


var _todo := {}                          # pages that nobody has looked at yet: title -> [builder, box]


## Builds a page the first time it is needed.
func ensure(title: String) -> void:
	if not _todo.has(title):
		return
	var t: Array = _todo[title]
	_todo.erase(title)
	(t[0] as Callable).call(t[1])
	ws._touch_size_settings(t[1])
	sync()


## The next page still to be built, or "".
func next_todo() -> String:
	return "" if _todo.is_empty() else str(_todo.keys()[0])


## Shows the current values. Called whenever something may have changed.
func sync() -> void:
	_busy = true
	for f in _sync:
		f.call()
	_busy = false


func _c() -> InkCanvas:
	return ws.get_active_canvas()


func _v(key: String, def: Variant) -> Variant:
	return ws.workspace_settings.get(key, def)


# ---------------------------------------------------------------- Building blocks

# A titled group of settings on a surface of its own.
func card(page: VBoxContainer, title: String) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.set_meta("card", true)
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb)
	_sync.append(func():
		var pal: Dictionary = ws._get_active_theme_def()
		sb.bg_color = Color(1, 1, 1, 0.5) if bool(pal.get("is_light", false)) else Color(0, 0, 0, 0.17)
		sb.set_corner_radius_all(mini(14, int(pal.get("hud_radius", 10))))
		var bw := int(pal.get("border_w", 1))
		sb.set_border_width_all(1 if bw > 1 or int(pal.get("hud_radius", 10)) == 0 else 0)
		sb.border_color = Color(pal["border"], 0.35)
	)
	page.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	pc.add_child(v)
	if title != "":
		var l := Label.new()
		l.text = title
		l.modulate.a = 0.6
		l.set_meta("small", true)
		l.add_theme_font_size_override("font_size", 13)
		v.add_child(l)
	return v


func hint(box: VBoxContainer, text: String) -> void:
	ws._add_setting_hint(box, text)


func row(box: VBoxContainer, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.custom_minimum_size.y = 42
	box.add_child(h)
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h


func toggle(box: VBoxContainer, text: String, now: Callable, on_set: Callable, tip := "") -> CheckButton:
	var b := CheckButton.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.toggled.connect(func(on: bool):
		if not _busy:
			on_set.call(on)
			sync()
	)
	_sync.append(func(): b.set_pressed_no_signal(bool(now.call())))
	box.add_child(b)
	return b


# A switch that is stored under a key and applied to every open note.
func key_toggle(box: VBoxContainer, text: String, key: String, def: bool, tip := "") -> CheckButton:
	return toggle(box, text, func() -> bool: return bool(_v(key, def)), func(on: bool): put(key, on), tip)


func put(key: String, value: Variant) -> void:
	ws.workspace_settings[key] = value
	ws._apply_global_setting(key, value)


func slider(box: VBoxContainer, text: String, lo: float, hi: float, step: float, now: Callable, on_set: Callable, fmt: Callable) -> Dictionary:
	var r: Dictionary = ws._add_labeled_slider(box, text, lo, hi, step, lo, func(_v2: float): pass)
	var s: HSlider = r["slider"]
	s.value_changed.connect(func(x: float):
		r["val"].text = fmt.call(x)
		if not _busy:
			on_set.call(x)
	)
	_sync.append(func():
		var x := float(now.call())
		s.set_value_no_signal(x)
		r["val"].text = fmt.call(x)
	)
	return r


func segment(box: VBoxContainer, text: String, options: Array, now: Callable, on_set: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	box.add_child(h)
	if text != "":
		var l := Label.new()
		l.text = text
		l.custom_minimum_size.x = 132
		h.add_child(l)
	var btns: Array = []
	for o: Array in options:
		var b := Button.new()
		b.text = o[1]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			on_set.call(o[0])
			sync()
		)
		h.add_child(b)
		btns.append([b, o[0]])
	_sync.append(func():
		var cur: Variant = now.call()
		for e: Array in btns:
			ws._mark_choice(e[0], typeof(e[1]) == typeof(cur) and e[1] == cur)
	)
	return h


func choice(box: VBoxContainer, text: String, options: Array, now: Callable, on_set: Callable) -> void:
	var h := row(box, text)
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	for e: Array in options:
		o.add_item(e[1])
		o.set_item_metadata(o.item_count - 1, e[0])
	o.item_selected.connect(func(i: int):
		on_set.call(o.get_item_metadata(i))
		sync()
	)
	_sync.append(func():
		var cur: Variant = now.call()
		for i in o.item_count:
			if o.get_item_metadata(i) == cur:
				o.select(i)
	)
	h.add_child(o)


func button(box: Control, text: String, cb: Callable, icon := "") -> Button:
	var b := Button.new()
	if icon != "":
		UiIcons.apply_button_icon(b, icon, 16.0, text)
	else:
		b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	box.add_child(b)
	return b


func _desktop() -> bool:
	return not (OS.get_name() in ["iOS", "Android"])


static func _pct(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


# ---------------------------------------------------------------- Pages

func _appearance(p: VBoxContainer) -> void:
	var t := card(p, "Theme")
	segment(t, "", [["light", "Light"], ["dark", "Dark"], ["auto", "Auto"]], func() -> String:
		return "auto" if bool(_v("ui_dark_auto", false)) else ("dark" if bool(_v("ui_dark_mode", true)) else "light"), func(m: String):
			ws.workspace_settings["ui_dark_auto"] = m == "auto"
			ws._set_ui_dark(DisplayServer.is_dark_mode() if m == "auto" else m == "dark")
	)
	_theme_grid = GridContainer.new()
	_theme_grid.columns = 3
	_theme_grid.add_theme_constant_override("h_separation", 8)
	_theme_grid.add_theme_constant_override("v_separation", 8)
	t.add_child(_theme_grid)
	for tid: String in ws.UI_THEME_IDS:
		_theme_grid.add_child(_theme_tile(tid))
	_sync.append(func():
		for c in _theme_grid.get_children():
			c.queue_redraw()
	)

	var a := card(p, "Accent Color")
	var ar := HBoxContainer.new()
	a.add_child(ar)
	var sw := SwatchRow.new()
	sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ar.add_child(sw)
	var set_accent := func(hex: String):
		var all: Dictionary = (_v("theme_accents", {}) as Dictionary).duplicate()
		var tid := str(_v("ui_theme", "midnight"))
		if hex == "":
			all.erase(tid)
		else:
			all[tid] = hex
		ws.workspace_settings["theme_accents"] = all
		ws._apply_ui_theme_and_icons()
		ws._sync_toolbar()
	sw.picked.connect(func(hex: String):
		set_accent.call(hex)
		sync()
	)
	var own := ColorPickerButton.new()
	own.focus_mode = Control.FOCUS_NONE
	own.edit_alpha = false
	own.custom_minimum_size = Vector2(44, 32)
	own.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	own.tooltip_text = "Custom color"
	UiIcons.configure_simple_color_picker(own.get_picker(), 156, 130, 18)
	own.popup_closed.connect(func():
		set_accent.call(own.color.to_html(false))
		sync()
	)
	ar.add_child(own)
	hint(a, "Saved for each theme.")
	_sync.append(func():
		var pal: Dictionary = ws._get_active_theme_def()
		var cur := str((_v("theme_accents", {}) as Dictionary).get(str(_v("ui_theme", "midnight")), ""))
		sw.setup(UiThemes.ACCENTS, cur, Color(pal["accent"], 1.0), pal["text"], 36.0)
		own.color = Color(pal["accent"], 1.0)
	)

	var l := card(p, "Details")
	var fonts: Array = []
	for f in ws.UI_FONT_IDS:
		fonts.append([f, str(ws.UI_FONT_NAMES[f])])
	choice(l, "Font", fonts, func() -> String: return str(_v("ui_font", "default")), func(f: String):
		ws.workspace_settings["ui_font"] = f
		ws._apply_ui_theme_and_icons()
	)
	var icons: Array = []
	for i in UiIcons.ICON_SET_IDS:
		icons.append([i, str(UiIcons.ICON_SET_NAMES[i])])
	choice(l, "Icons", icons, func() -> String: return str(_v("icon_set", "lucide")), func(i: String):
		ws.workspace_settings["icon_set"] = i
		ws._apply_ui_theme_and_icons()
		ws._sync_toolbar()
	)
	var sc := slider(l, "Interface Size", 0.5, 2.0, 0.05, func() -> float: return float(_v("ui_scale", 1.0)), func(_x: float): pass, _pct)
	sc["slider"].drag_ended.connect(func(_ch: bool): ws._apply_ui_scale(sc["slider"].value))
	sc["slider"].value_changed.connect(func(x: float):
		if not _busy and not sc["slider"].has_meta("drag"):
			ws._apply_ui_scale(x)
	)
	sc["slider"].drag_started.connect(func(): sc["slider"].set_meta("drag", true))
	sc["slider"].drag_ended.connect(func(_ch: bool): sc["slider"].remove_meta("drag"))
	toggle(l, "Thin Outlines", func() -> bool: return bool(_v("thin_outlines", true)), func(on: bool):
		ws.workspace_settings["thin_outlines"] = on
		ws._apply_ui_theme_and_icons()
		ws._sync_toolbar()
	, "Around windows and buttons")
	toggle(l, "Theme Decorations", func() -> bool: return bool(_v("theme_decorations", true)), func(on: bool):
		ws.workspace_settings["theme_decorations"] = on
		ws._apply_ui_theme_and_icons()
	, "Patterns on bars and windows")
	toggle(l, "Corner Picture", func() -> bool: return bool(_v("theme_picture", true)), func(on: bool): ws.set_theme_picture(on),
		"At the bottom right of the page")
	var tabs := toggle(l, "Themed Tabs", func() -> bool: return bool(_v("theme_tabs", true)), func(on: bool): ws.set_theme_tabs(on),
		"Tabs shaped to match the theme")
	# Most themes only have the ordinary ones.
	_sync.append(func(): tabs.disabled = not ws.theme_has_tabs())
	toggle(l, "Animations", func() -> bool: return bool(_v("animations", true)), func(on: bool):
		ws.workspace_settings["animations"] = on
		Motion.enabled = on
	)
	slider(l, "Animation Speed", 0.25, 3.0, 0.05, func() -> float: return Motion.speed, func(x: float):
		ws.workspace_settings["animation_speed"] = x
		Motion.speed = x
	, func(x: float) -> String: return "%.2fx" % x)


# A theme shown as the toolbar it makes.
func _theme_tile(tid: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(120, 88)
	b.set_meta("tile", true)
	b.tooltip_text = str(ws._theme_base(tid)["name"])
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.pressed.connect(func():
		ws._choose_theme(tid)
		sync()
	)
	b.draw.connect(func():
		var dark := bool(_v("ui_dark_mode", true))
		var pal := UiThemes.with_accent(ws._theme_variant(tid, dark), str((_v("theme_accents", {}) as Dictionary).get(tid, "")))
		var now: Dictionary = ws._get_active_theme_def()
		var on := str(_v("ui_theme", "midnight")) == tid
		var r := Rect2(3, 3, b.size.x - 6, b.size.y - 24)
		var bg := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		bg.bg_color = Color(pal["browser_bg"], 1.0)
		bg.set_corner_radius_all(8)
		if on or b.is_hovered():
			bg.border_color = Color(now["accent"], 1.0 if on else 0.4)
			bg.set_border_width_all(3)
			bg.set_expand_margin_all(3)
			bg.set_corner_radius_all(11)
		b.draw_style_box(bg, r)
		var pat := UiThemes.pattern(pal)
		if pat != null:
			b.draw_texture_rect(pat, r.grow(-2), not UiThemes.pattern_fills(pal))
		var bw := int(pal.get("border_w", 1))
		var bar := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		bar.bg_color = Color(pal.get("bar_bg", pal["hud_bg"]), 1.0)
		bar.border_color = pal["border"]
		bar.set_border_width_all(bw)
		UiThemes.set_corners(bar, pal, "hud_corners", mini(12, int(pal["hud_radius"])))
		if bw > 1:
			bar.shadow_size = int(pal["shadow_size"])
			bar.shadow_offset = (pal["shadow_offset"] as Vector2) * 0.6
			bar.shadow_color = pal["shadow_color"]
		var br := Rect2(r.position + Vector2(10, 16), Vector2(r.size.x - 20, r.size.y - 32))
		b.draw_style_box(bar, br)
		var n := 4
		var side := minf(br.size.y - 10.0, (br.size.x - 14.0) / n - 4.0)
		var x := br.position.x + (br.size.x - n * side - (n - 1) * 4.0) * 0.5
		for i in n:
			var cell := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			cell.bg_color = pal["btn_bg"]
			cell.border_color = pal["border"]
			UiThemes.shape_button(cell, "normal", pal, bw if bw > 1 else 0, mini(int(side * 0.5), int(pal["btn_radius"])))
			if str(pal.get("btn_style", "")) == "pill":
				cell.set_corner_radius_all(int(side * 0.5))
			if i == 0:
				UiThemes.shape_choice(cell, pal)
				if str(pal.get("btn_style", "")) == "pill":
					cell.set_corner_radius_all(int(side * 0.5))
			var cr := Rect2(x + i * (side + 4.0), br.get_center().y - side * 0.5, side, side)
			b.draw_style_box(cell, cr)
			if i > 0:
				var tc := Color(pal["text"], 0.85)
				b.draw_line(cr.get_center() - Vector2(side * 0.22, -side * 0.18), cr.get_center() + Vector2(side * 0.22, -side * 0.18), tc, 1.6, true)
		var f := b.get_theme_font("font", "Label")
		var nm := str(ws._theme_base(tid)["name"])
		var tl := TextLine.new()
		tl.add_string(nm, f, 13)
		tl.width = b.size.x
		tl.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tl.draw(b.get_canvas_item(), Vector2(0, b.size.y - 17.0), Color(now["text"], 1.0 if on else 0.75))
	)
	return b


func _patterns(g: VBoxContainer) -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	g.add_child(flow)
	var tiles: Array[Button] = []
	for i in Papers.NAMES.size():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(95, 78)
		b.tooltip_text = Papers.HINTS[i]
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.draw.connect(func():
			var now: Dictionary = ws._get_active_theme_def()
			var on: bool = int(_c().grid_type) == i
			var acc := Color(now["accent"], 1.0)
			var r := Rect2(3, 3, b.size.x - 6, b.size.y - 24)
			var paper: Color = _c().paper_color
			var ink := Color(_c().grid_color, maxf(0.55, _c().grid_color.a))
			if _c().dark_mode:
				paper = InkCanvas.dark_adapt_color(paper) if paper.get_luminance() > 0.45 else paper
				ink = Color(0.7, 0.74, 0.8, 0.5)
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			sb.bg_color = paper
			sb.set_corner_radius_all(int(now.get("btn_radius", 6)))
			b.draw_style_box(sb, r)
			Papers.paint(b, r.grow(-3.0), i, ink)
			if on or b.is_hovered():
				sb = UiIcons.smooth_stylebox(StyleBoxFlat.new())
				sb.draw_center = false
				sb.border_color = acc if on else Color(acc, 0.4)
				sb.set_border_width_all(2)
				sb.set_corner_radius_all(int(now.get("btn_radius", 6)) + 2)
				b.draw_style_box(sb, r.grow(2.0))
			b.draw_string(b.get_theme_font("font", "Label"), Vector2(0, b.size.y - 5.0), Papers.NAMES[i], HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 12, acc if on else Color(now["text"], 0.85))
		)
		b.pressed.connect(func():
			_c().grid_type = i as InkCanvas.GridType
			_c()._refresh()
			ws.workspace_settings["grid_type"] = i
			sync()
			for t in tiles:
				t.queue_redraw()
		)
		flow.add_child(b)
		tiles.append(b)
	_sync.append(func():
		for t in tiles:
			t.queue_redraw()
	)


func _paper(p: VBoxContainer) -> void:
	var g := card(p, "Page")
	_patterns(g)
	var pr := row(g, "Paper")
	var colors := ["faf7f0", "ffffff", "f5ecd7", "e6e8ed", "e3efe3", "24292f", "0f1217"]
	var sw := SwatchRow.new()
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.custom_minimum_size.x = colors.size() * 34.0
	pr.add_child(sw)
	var set_paper := func(col: Color):
		_c().paper_color = col
		_c()._refresh()
		ws.workspace_settings["paper_color"] = col.to_html(false)
	sw.picked.connect(func(hex: String):
		set_paper.call(Color.html(hex))
		sync()
	)
	pr.add_child(_picker(func() -> Color: return _c().paper_color, set_paper))
	var gr := row(g, "Line Color")
	gr.add_child(_picker(func() -> Color: return Color(_c().grid_color, 1.0), func(col: Color):
		_c().grid_color = Color(col, _c().grid_color.a)
		ws.workspace_settings["grid_color"] = _c().grid_color.to_html(true)
		_c()._refresh()
	))
	slider(g, "Line Opacity", 0.05, 1.0, 0.05, func() -> float: return _c().grid_color.a, func(v: float):
		_c().grid_color.a = v
		ws.workspace_settings["grid_color"] = _c().grid_color.to_html(true)
		_c()._refresh()
	, _pct)
	slider(g, "Line Spacing", 12.0, 100.0, 2.0, func() -> float: return _c().grid_spacing, func(v: float):
		_c().grid_spacing = v
		ws.workspace_settings["grid_spacing"] = v
		_c()._refresh()
	, func(v: float) -> String: return "%d" % roundi(v))
	slider(g, "Line Thickness", 0.5, 3.0, 0.1, func() -> float: return _c().grid_line_scale, func(v: float):
		_c().grid_line_scale = v
		ws.workspace_settings["grid_line_scale"] = v
		_c()._refresh()
	, func(v: float) -> String: return "%.1fx" % v)
	segment(g, "Page Guides", [[0, "Off"], [1, "A4"], [2, "Letter"]], func() -> int: return int(_c().page_guide_mode), func(v: int): put("page_guide_mode", v))
	hint(g, "Guides show where printed pages end. New notes use this paper too.")
	_sync.append(func():
		var pal: Dictionary = ws._get_active_theme_def()
		sw.setup(colors, _c().paper_color.to_html(false), Color(pal["accent"], 1.0), pal["text"], 34.0)
	)

	var d := card(p, "Dark Mode")
	toggle(d, "Dark Pages", func() -> bool: return _c().dark_mode, func(on: bool):
		put("dark_mode", on)
		ws._sync_toolbar()
	)
	key_toggle(d, "Match Theme", "dark_paper_follows", false, "Pages turn dark with the interface")
	key_toggle(d, "Darken Images", "dark_mode_invert_images", false)
	slider(d, "PDF Contrast", 1.0, 2.2, 0.05, func() -> float: return _c().dark_pdf_contrast, func(v: float): put("dark_pdf_contrast", v), func(v: float) -> String: return "%.2f" % v)


func _picker(now: Callable, on_set: Callable) -> ColorPickerButton:
	var b := ColorPickerButton.new()
	b.focus_mode = Control.FOCUS_NONE
	b.edit_alpha = false
	b.custom_minimum_size = Vector2(44, 32)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiIcons.configure_simple_color_picker(b.get_picker(), 156, 130, 18)
	b.color_changed.connect(func(c: Color):
		if not _busy:
			on_set.call(c)
	)
	_sync.append(func(): b.color = now.call())
	return b


func _writing(p: VBoxContainer) -> void:
	var h := card(p, "Hand & Pencil")
	segment(h, "Writing Hand", [["left", "Left"], ["right", "Right"]], func() -> String: return str(_v("writing_hand", "right")), func(v: String): put("writing_hand", v))
	hint(h, "Menus open where your hand doesn't cover them.")
	toggle(h, "Draw with Finger", func() -> bool: return _c().finger_draw_mode, func(on: bool):
		put("finger_draw_mode", on)
		ws._sync_toolbar()
	, "One finger draws, two move the page")
	segment(h, "Palm Rejection", [[0, "Off"], [200, "Light"], [400, "Normal"], [800, "Strong"]], func() -> int:
		var ms: int = _c().palm_rejection_ms
		return 0 if ms < 100 else (200 if ms < 300 else (400 if ms < 600 else 800)), func(v: int): put("palm_rejection_ms", v))
	var acts: Array = []
	for a: Array in ws.PENCIL_ACTIONS:
		acts.append([a[0], a[1]])
	choice(h, "Pencil Double-Tap", acts, func() -> String: return str(_v("pencil_tap_action", "system")), func(v: String): ws.workspace_settings["pencil_tap_action"] = v)
	choice(h, "Pencil Squeeze", acts.slice(1), func() -> String: return str(_v("pencil_squeeze_action", "quick_menu")), func(v: String): ws.workspace_settings["pencil_squeeze_action"] = v)
	button(h, "Edit Quick Menu...", func():
		var at: Vector2 = ws.canvas_area.global_position + ws.canvas_area.size * Vector2(0.5, 0.75)
		ws._hide_all_popups()
		ws._toggle_quick_menu(at, true)
	, "pen")
	if _desktop():
		hint(h, "Shortcut: Q")

	var g := card(p, "Gestures")
	for e in [["Two-Finger Tap", "gesture_tap2", "undo"], ["Three-Finger Tap", "gesture_tap3", "redo"], ["Touch and Hold", "gesture_hold", "menu"]]:
		choice(g, e[0], ws.GESTURE_ACTIONS, func() -> String: return str(_v(e[1], e[2])), func(v: String): put(e[1], v))
	slider(g, "Hold Time", 0.15, 0.8, 0.05, func() -> float: return _c().touch_hold_menu_delay, func(v: float): put("touch_hold_menu_delay", v), func(v: float) -> String: return "%.2fs" % v)
	key_toggle(g, "Momentum Scrolling", "pan_inertia_enabled", true)
	key_toggle(g, "Lock Scroll Direction", "vertical_scroll_lock_enabled", true, "Vertical swipes don't drift sideways")
	toggle(g, "Vibration", func() -> bool: return Motion.haptics, func(on: bool):
		ws.workspace_settings["haptics"] = on
		Motion.haptics = on
	)
	toggle(g, "Show Zoom Level", func() -> bool: return bool(_v("show_zoom", false)), func(on: bool):
		ws.workspace_settings["show_zoom"] = on
		ws._assist.zoom_shown = on
	)
	if _desktop():
		slider(g, "Wheel Zoom Speed", 1.03, 1.3, 0.01, func() -> float: return _c().zoom_step_factor, func(v: float): put("zoom_step_factor", v), func(v: float) -> String: return "%.2fx" % v)

	var pn := card(p, "Pen")
	key_toggle(pn, "Pen Pressure", "use_pressure", true)
	choice(pn, "Cursor", [[0, "Brush Shape"], [1, "Circle"], [2, "Dot"], [-1, "Off"]], func() -> int: return int(ws.workspace_settings.get("cursor_style", 0)) if bool(ws.workspace_settings.get("show_pen_tip", true)) else -1, func(v: int):
		put("show_pen_tip", v >= 0)
		if v >= 0:
			put("cursor_style", v)
	)
	own(pn, "Smoothing", "smoothing", 0.2, 0.0, 1.0, 0.01, _perc)
	own(pn, "Clean-Up", "line_cleanup", 0.5, 0.0, 1.0, 0.05, _perc, "Evens out small wobbles as you write")
	key_toggle(pn, "Hold to Snap to Shape", "hold_shape_enabled", true)
	own(pn, "Hold Time", "hold_shape_delay", 0.45, 0.15, 1.2, 0.05, _sec)

	# The same choices are in the window of the lasso.
	var sl := card(p, "Selection")
	for e in [["Size Slider", "selection_size_slider_mode"], ["Opacity Slider", "selection_opacity_slider_mode"]]:
		var seg := segment(sl, e[0], [[0, "Off"], [1, "Popup"], [2, "Top"], [3, "Both"]], func() -> int: return int(_v(e[1], 3)), func(v: int): put(e[1], v))
		seg.set_meta("search", "%s selection popup top position place" % e[0])
	hint(sl, "Popup shows it at the selection, Top at the top of the screen.")
	key_toggle(sl, "Fill Selection Box", "selection_fill_enabled", false)


func _pdf(p: VBoxContainer) -> void:
	var t := card(p, "This Note")
	toggle(t, "Two-Page View", func() -> bool: return _c().pdf_dual_page, func(on: bool):
		ws.workspace_settings["pdf_dual_page"] = on
		_c().set_pdf_dual_page(on, true)
	)
	toggle(t, "Separate Cover Page", func() -> bool: return _c().pdf_cover_alone, func(on: bool):
		ws.workspace_settings["pdf_cover_alone"] = on
		_c().pdf_cover_alone = on
		if _c().pdf_dual_page:
			_c().reflow_pdf_pages(true)
	)
	toggle(t, "Lock PDF Pages", func() -> bool: return _c().pdf_locked, func(on: bool): _c().set_pdf_locked(on))
	toggle(t, "Lock Images", func() -> bool: return _c().images_locked, func(on: bool): _c().set_images_locked(on), "Selected only when nothing else is")

	var m := card(p, "Page Margins")
	for e in [["Left", "pdf_margin_left"], ["Right", "pdf_margin_right"], ["Bottom", "pdf_margin_bottom"]]:
		slider(m, e[0], 0.0, 1.0, 0.05, func() -> float: return float(_c().get(e[1])), func(v: float):
			ws.workspace_settings[e[1]] = v
			var c := _c()
			c.set_pdf_margins(v if e[1] == "pdf_margin_left" else c.pdf_margin_left, v if e[1] == "pdf_margin_right" else c.pdf_margin_right, v if e[1] == "pdf_margin_bottom" else c.pdf_margin_bottom, false)
		, _pct)
	hint(m, "Included in exported PDFs.")

	var n := card(p, "Page Layout")
	slider(n, "Page Width", 500.0, 1400.0, 25.0, func() -> float: return _c().pdf_page_width, func(v: float): put("pdf_page_width", v), func(v: float) -> String: return "%d" % roundi(v))
	slider(n, "Page Gap", 0.0, 120.0, 5.0, func() -> float: return _c().pdf_page_gap, func(v: float):
		put("pdf_page_gap", v)
		put("pdf_column_gap", v * 0.7)
	, func(v: float) -> String: return "%d" % roundi(v))
	button(n, "Apply to This Note", func(): _c().reflow_pdf_pages(true))

	var o := card(p, "Outline")
	toggle(o, "\"Add to Outline\" Button", func() -> bool: return bool(_v("show_top_add_outline_btn", true)), func(on: bool):
		ws.workspace_settings["show_top_add_outline_btn"] = on
		ws._sync_pdf_nav_ui()
	)


func _general(p: VBoxContainer) -> void:
	var s := card(p, "Startup & Saving")
	segment(s, "Start With", [["last", "Last Notes"], ["browser", "All Notes"], ["new", "New Note"]], func() -> String: return str(_v("startup", "last")), func(v: String): ws.workspace_settings["startup"] = v)
	toggle(s, "Autosave", func() -> bool: return bool(_v("autosave_enabled", true)), func(on: bool): ws.workspace_settings["autosave_enabled"] = on, "Saves whenever the pen rests")
	toggle(s, "Keep Screen On", func() -> bool: return bool(_v("keep_screen_on", true)), func(on: bool):
		ws.workspace_settings["keep_screen_on"] = on
		DisplayServer.screen_set_keep_on(on)
	)
	key_toggle(s, "Select After Inserting", "auto_select_inserted", true)

	var w := card(p, "Window")
	toggle(w, "Full Screen", func() -> bool:
		if OS.get_name() == "iOS":
			return bool(_v("ios_fullscreen", true))
		if OS.get_name() == "Android":
			return bool(_v("android_fullscreen", true))
		return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN], func(_on: bool): ws.toggle_fullscreen())
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	w.add_child(h)
	button(h, "Toolbar...", ws._open_toolbar_settings_popup, "panel_left")
	button(h, "Tab Bar...", func(): ws._open_tabbar_settings_popup(ws.tab_panel.global_position + Vector2(ws.size.x * 0.5, 30)), "folder")
	hint(w, "Or hold the toolbar grip or an empty part of the tab bar.")

	_profiles(p)
	var o := card(p, "Reset")
	button(o, "Reset All Settings", ws._ask_reset_settings, "undo")


# All settings under a name, to switch between ways of working or to take them to another device.
func _profiles(p: VBoxContainer) -> void:
	var c := card(p, "Profiles")
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	c.add_child(list)
	var shown := [null]
	_sync.append(func():
		var names: Array = ws.load_profiles().keys()
		if shown[0] == names:
			return
		shown[0] = names
		for ch in list.get_children():
			list.remove_child(ch)
			ch.queue_free()
		for n: String in names:
			var r := row(list, n)
			(r.get_child(0) as Label).clip_text = true
			for e in [["Use", func(): ws.use_profile(ws.load_profiles()[n])], ["Replace", func():
				ws.save_profile(n)
				ws._assist.notify_user("Saved")], ["Export", func(): ws.export_profile(n)]]:
				var b := button(r, e[0], e[1])
				b.size_flags_horizontal = Control.SIZE_SHRINK_END
			var x := button(r, "", func(): ws.delete_profile(n), "trash")
			x.size_flags_horizontal = Control.SIZE_SHRINK_END
			x.tooltip_text = "Delete"
			ws._touch_size_settings(r)
	)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	c.add_child(h)
	var e := LineEdit.new()
	e.placeholder_text = "Name"
	e.max_length = 40
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(e)
	var save := func():
		var n := e.text.strip_edges()
		if n == "":
			n = "Profile %d" % (ws.load_profiles().size() + 1)
		ws.save_profile(n)
		e.text = ""
	e.text_submitted.connect(func(_t: String): save.call())
	button(h, "Save Settings", save, "plus").size_flags_horizontal = Control.SIZE_SHRINK_END
	button(h, "Import", ws.import_profile, "folder_open").size_flags_horizontal = Control.SIZE_SHRINK_END
	hint(c, "Keeps all settings, toolbars and tool presets together.")


func _shortcuts(p: VBoxContainer) -> void:
	hint(p, "Choose one, then press the new keys. Backspace removes them.")
	for g: Array in Keymap.GROUPS:
		var c := card(p, g[0])
		for a: Array in g[1]:
			_key_row(c, a[0], a[1])
	var own := card(p, "Tool Presets")
	var shown := [null]
	_sync.append(func():
		var list: Array = ws._get_tool_presets().map(func(pr: Dictionary) -> Array: return [str(pr.get("id", "")), str(pr.get("name", ""))])
		if shown[0] == list:
			return
		shown[0] = list
		for i in range(own.get_child_count() - 1, 0, -1):
			own.get_child(i).free()
		_key_btns = _key_btns.filter(func(e: Array) -> bool: return is_instance_valid(e[1]))
		for e: Array in list:
			_key_row(own, "preset:" + e[0], e[1])
		(own.get_parent() as Control).visible = not list.is_empty()
		_show_keys()
		ws._touch_size_settings(own)
	)
	button(p, "Reset This Page", func():
		Keymap.own = {}
		_keys_changed()
	, "rotate_ccw")
	button(p, "Show as a List (F1)", ws._toggle_shortcut_sheet, "list")
	_sync.append(_show_keys)


var _key_btns: Array = []                # [action, button]


func _show_keys() -> void:
	for e: Array in _key_btns:
		if is_instance_valid(e[1]):
			var t := Keymap.keys_of(e[0])
			(e[1] as Button).text = t if t != "" else "–"
			ws._mark_choice(e[1], Keymap.own.has(e[0]) and t != "")


func _keys_changed() -> void:
	ws.workspace_settings["keys"] = Keymap.own.duplicate()
	ws._save_aids_later()
	_show_keys()


func _key_row(box: VBoxContainer, id: String, title: String) -> void:
	var r := row(box, title)
	r.custom_minimum_size.y = 38
	var b := Button.new()
	b.custom_minimum_size.x = 150
	b.focus_mode = Control.FOCUS_CLICK
	b.pressed.connect(func():
		b.text = "Press keys..."
		b.grab_focus()
	)
	b.focus_exited.connect(_show_keys)
	b.gui_input.connect(func(ev: InputEvent):
		if not (ev is InputEventKey and ev.pressed and b.text == "Press keys..."):
			return
		b.accept_event()
		var t := Keymap.text(ev)
		if t == "":
			return
		if t != "Escape":
			var lost := Keymap.put(id, "" if t in ["Backspace", "Delete"] and id != "delete" else t)
			if lost != "":
				ws._assist.notify_user("Taken from " + Keymap.name_of(lost))
			_keys_changed()
		b.release_focus()
		_show_keys()
	)
	r.add_child(b)
	_key_btns.append([id, b])


func _performance(p: VBoxContainer) -> void:
	var c := card(p, "Preset")
	var seg := segment(c, "", [[0, "High"], [1, "Balanced"], [2, "Battery"], [3, "Low-End"], [4, "Minimal"]], func() -> int: return ws._detect_performance_preset(), func(v: int): ws._apply_performance_preset(v))
	seg.set_meta("search", "Performance preset quality battery")
	var about := Label.new()
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.add_theme_font_size_override("font_size", 10)
	about.modulate.a = 0.6
	c.add_child(about)
	_sync.append(func():
		about.text = ["Best quality.", "Sharp, up to 60 fps.", "Saves power. Slightly softer.", "For older devices.", "For very old devices. Softer, but light on memory.", "Custom."][clampi(ws._detect_performance_preset() if ws._detect_performance_preset() >= 0 else 5, 0, 5)]
	)
	var d := card(p, "Quality and Speed")
	segment(d, "Ink Sharpness", [[1, "Normal"], [2, "Extra"]], func() -> int: return int(_v("supersample", 1)), func(v: int):
		var ms := int(Viewport.MSAA_4X) if v >= 2 else int(Viewport.MSAA_2X)
		ws.workspace_settings["supersample"] = v
		ws.workspace_settings["msaa_level"] = ms
		for cv in ws.canvases:
			cv.set_supersample(v)
			cv.set_msaa_level(ms)
	)
	segment(d, "Live Ink", [[0, "Fast"], [1, "Smooth"], [2, "Smoothest"]], func() -> int: return int(_c().live_stroke_aa), func(v: int):
		ws.workspace_settings["live_stroke_aa"] = v
		for cv in ws.canvases:
			cv.set_live_stroke_aa(v)
	)
	var pt := card(p, "Painting")
	engine_segment(pt, "Paint Detail", "paint_detail", 1, [[0, "Simple"], [1, "Full"]], "Simple leaves out the light on thick paint")
	engine_segment(pt, "While Moving", "move_mode", 1, [[0, "Sharp"], [1, "Automatic"], [2, "Fast"]], "Fast moves a picture of the page and sharpens it when you stop")
	engine_segment(pt, "Redraw After a Stroke", "fast_lift", 1, [[0, "At Once"], [1, "Automatic"], [2, "Later"]], "Later waits until the pen rests, for pages full of paint")
	engine_segment(pt, "Watercolor Stays Wet", "wet_time", 1, [[0, "Never"], [1, "Normal"], [3, "Long"]], "While it is wet, new strokes run into it")
	engine_toggle(pt, "Watch It Dry", "watch_dry", true, "Watercolor settles and gets its edges after you lift the pen")
	engine_toggle(pt, "Fine Color Pickup", "fine_pick", true, "Brushes look at more spots below them")
	segment(d, "PDF Quality", [[0, "Low"], [1, "Medium"], [2, "High"]], func() -> int: return int(_v("pdf_quality", 2)), func(v: int): ws._set_pdf_quality_level(v))
	segment(d, "Frame Rate Limit", [[30, "30"], [60, "60"], [90, "90"], [120, "120"], [0, "None"]], func() -> int: return int(_v("max_fps_cap", 0)), func(v: int):
		ws.workspace_settings["max_fps_cap"] = v
		ws._is_power_idle = false
		ws._apply_active_fps_and_sleep()
	)
	toggle(d, "Fast PDF Previews", func() -> bool: return bool(_v("fast_nav_low_res", false)), func(on: bool):
		ws.workspace_settings["fast_nav_low_res"] = on
		for cv in ws.canvases:
			cv.set_fast_nav_low_res(on)
	)
	if _desktop():
		toggle(d, "VSync", func() -> bool: return bool(_v("vsync_enabled", true)), func(on: bool):
			ws.workspace_settings["vsync_enabled"] = on
			ws._apply_vsync_setting()
			ws._apply_active_fps_and_sleep()
		, "Turn off if the pen lags")


# ---------------------------------------------------------------- Advanced

const Tuning := preload("res://tuning.gd")

## The pages for those who want to set everything. Built when looked at, like the others.
const ADVANCED := ["Pen Input", "Touch & Moving", "Tools & Editing", "Interface", "Engine"]


func setup_advanced(page: Callable) -> void:
	var make := [_adv_pen, _adv_touch, _adv_tools, _adv_interface, _adv_engine]
	for i in ADVANCED.size():
		_todo[ADVANCED[i]] = [make[i], page.call(ADVANCED[i])]


# One value from tuning.gd. The arrow puts it back and is only there when there is a reason to.
func tune(box: VBoxContainer, key: String) -> void:
	var t: Array = Tuning.ALL[key]
	var r := slider(box, t[4], t[1], t[2], t[3], func() -> float: return Tuning.now(key), func(v: float): _set_tune(key, v), func(v: float) -> String: return Tuning.text(key, v))
	var line: Control = r["slider"].get_parent()
	line.tooltip_text = t[6]
	(r["slider"] as Control).tooltip_text = t[6]
	var back := Button.new()
	back.flat = true
	back.focus_mode = Control.FOCUS_NONE
	back.tooltip_text = "Usual: " + Tuning.text(key, Tuning.usual(key))
	UiIcons.apply_button_icon(back, "rotate_ccw", 13.0)
	back.custom_minimum_size.x = 26
	back.pressed.connect(func():
		_set_tune(key, Tuning.usual(key))
		sync()
	)
	line.add_child(back)
	var show_back := func(): 
		back.modulate.a = 0.0 if is_equal_approx(Tuning.now(key), Tuning.usual(key)) else 0.8
		back.disabled = back.modulate.a == 0.0
	_sync.append(show_back)
	(r["slider"] as HSlider).value_changed.connect(func(_v2: float): show_back.call())


func tunes(p: VBoxContainer, title: String, keys: Array) -> VBoxContainer:
	var c := card(p, title)
	for k: String in keys:
		tune(c, k)
	return c


func _set_tune(key: String, v: float) -> void:
	Tuning.put(key, v)
	var stored: Dictionary = (_v("tuning", {}) as Dictionary).duplicate()
	if is_equal_approx(v, Tuning.usual(key)):
		stored.erase(key)
	else:
		stored[key] = snappedf(v, 0.001)
	ws.workspace_settings["tuning"] = stored
	if key.begins_with("ui_"):
		_later("look", ws._apply_ui_theme_and_icons)
	elif key.begins_with("quick_") and ws._quick_menu != null:
		_later("quick", ws._quick_menu.rebuild)


var _waiting := {}


# Runs what is too slow for every step of a slider once it has come to rest.
func _later(id: String, what: Callable) -> void:
	if not _waiting.has(id):
		var t := Timer.new()
		t.one_shot = true
		t.wait_time = 0.25
		t.timeout.connect(what)
		ws.add_child(t)
		_waiting[id] = t
	(_waiting[id] as Timer).start()


# A setting that is stored under its own name and taken over by every open note.
func own(box: VBoxContainer, text: String, key: String, def: float, lo: float, hi: float, step: float, fmt: Callable, tip := "") -> void:
	var r := slider(box, text, lo, hi, step, func() -> float: return float(_v(key, def)), func(v: float): _set_own(key, v), fmt)
	(r["slider"] as Control).tooltip_text = tip


func own_toggle(box: VBoxContainer, text: String, key: String, def: bool, tip := "") -> void:
	toggle(box, text, func() -> bool: return bool(_v(key, def)), func(on: bool): _set_own(key, on), tip)


func _set_own(key: String, v: Variant) -> void:
	ws.workspace_settings[key] = v
	for cv in ws.canvases:
		if cv != null:
			if cv.has_method("set_" + key):
				cv.call("set_" + key, v)
			elif key in cv:
				cv.set(key, v)


# Settings of the engine are taken over together.
func engine(box: VBoxContainer, text: String, key: String, def: float, lo: float, hi: float, step: float, fmt: Callable, tip := "") -> void:
	var r := slider(box, text, lo, hi, step, func() -> float: return float(_v(key, def)), func(v: float):
		ws.workspace_settings[key] = int(v) if step >= 1.0 else v
		_later("engine", func(): ws._apply_runtime_performance_settings(true, false))
	, fmt)
	(r["slider"] as Control).tooltip_text = tip


func engine_toggle(box: VBoxContainer, text: String, key: String, def: bool, tip := "") -> void:
	toggle(box, text, func() -> bool: return bool(_v(key, def)), func(on: bool):
		ws.workspace_settings[key] = on
		ws._apply_runtime_performance_settings(true, false)
	, tip)


func engine_segment(box: VBoxContainer, text: String, key: String, def: int, choices: Array, tip := "") -> void:
	var seg := segment(box, text, choices, func() -> int: return int(_v(key, def)), func(v: int):
		ws.workspace_settings[key] = v
		ws._apply_runtime_performance_settings(true, false)
	)
	seg.set_meta("search", text + " paint speed lag slow")
	if tip != "":
		hint(box, tip)


func _reset_row(p: VBoxContainer, keys: Array, more := Callable()) -> void:
	button(p, "Reset This Page", func():
		for k: String in keys:
			_set_tune(k, Tuning.usual(k))
		if more.is_valid():
			more.call()
		sync()
	, "rotate_ccw")


func _back_to_usual(keys: Array) -> void:
	var def: Dictionary = ws._get_default_settings()
	for k: String in keys:
		_set_own(k, def[k])


static func _px(v: float) -> String:
	return "%d px" % roundi(v)


static func _ms(v: float) -> String:
	return "%d ms" % roundi(v)


static func _sec(v: float) -> String:
	return "%.2f s" % v


static func _times(v: float) -> String:
	return "%.2fx" % v


static func _num(v: float) -> String:
	return str(roundi(v))


static func _perc(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


func _adv_pen(p: VBoxContainer) -> void:
	tunes(p, "Pressure", ["pressure_from", "pressure_to", "pressure_smooth"])
	tunes(p, "Speed and Tilt", ["speed_full", "tilt_gain"])
	var l := tunes(p, "Line", ["point_dist", "curve_step"])
	own_toggle(l, "Raw Pen Input", "raw_stylus_input", true, "Uses every position the pen reports, not one per frame")
	tunes(p, "Hold to Snap to Shape", ["shape_still", "shape_loose", "straighten"])
	hint(p, "Everything else about the pen is in its own window: tap the pen twice.")
	_reset_row(p, ["pressure_from", "pressure_to", "pressure_smooth", "speed_full", "tilt_gain", "point_dist", "curve_step", "shape_still", "shape_loose", "straighten"])


func _adv_touch(p: VBoxContainer) -> void:
	var t := tunes(p, "Taps and Holds", ["tap_ms", "tap_move", "hold_slop", "drag_start"])
	own(t, "Ignore Fingers After Pen", "palm_rejection_ms", 400, 0, 1500, 10, _ms, "How long touches are ignored after the pen was used")
	own(t, "Hold Before Dragging Tabs", "tab_hold_delay", 0.25, 0.1, 0.6, 0.01, _sec)
	var g := card(p, "Scrolling")
	own(g, "Glide Friction", "pan_inertia_decay", 2.6, 0.6, 8.0, 0.1, _times, "Low glides far")
	tune(g, "glide_start")
	tune(g, "glide_max")
	own(g, "Straight Within", "vertical_scroll_lock_angle", 22.0, 5.0, 60.0, 1.0, func(v: float) -> String: return "%d°" % roundi(v), "How slanted a swipe may be and still go straight")
	tune(g, "list_friction")
	tune(g, "list_start")
	tunes(p, "Zoom", ["pinch_gain", "zoom_min", "zoom_max"])
	if _desktop():
		tunes(p, "Mouse and Keyboard", ["wheel_px", "key_px", "page_part"])
	_reset_row(p, ["tap_ms", "tap_move", "hold_slop", "drag_start", "glide_start", "glide_max", "list_friction", "list_start", "pinch_gain", "zoom_min", "zoom_max", "wheel_px", "key_px", "page_part"],
		func(): _back_to_usual(["palm_rejection_ms", "tab_hold_delay", "pan_inertia_decay", "vertical_scroll_lock_angle"]))


func _adv_tools(p: VBoxContainer) -> void:
	var s := card(p, "Selection")
	own(s, "Smallest Box", "min_selection_box_px", 60.0, 20.0, 200.0, 5.0, _px, "Small things get a bigger box, so their handles stay easy to grab")
	own(s, "Rotation Handle", "rotate_zone_px", 28.0, 10.0, 90.0, 2.0, _px, "How far it stands off the box")
	own_toggle(s, "Handles in Theme Colors", "theme_selection_handles", true)
	tune(s, "nudge")
	tune(s, "nudge_big")
	var d := card(p, "What the Lasso Picks Up")
	for e in [["Ink", "select_strokes"], ["Highlights", "select_highlights"], ["Images", "select_images"], ["PDF Pages", "select_pdfs"]]:
		own_toggle(d, e[0], e[1], true)
	tunes(p, "Shapes", ["snap_deg"])
	var e := card(p, "Eraser")
	own(e, "Size", "eraser_radius_px", 14.0, 4.0, 60.0, 1.0, _px)
	own_toggle(e, "Highlights Too", "eraser_affects_highlighters", true)
	own_toggle(e, "Only What It Touches", "eraser_partial", true, "Off, whole strokes go")
	tunes(p, "Undo, Images and Trash", ["undo_steps", "image_max", "trash_keep"])
	tunes(p, "Autosave", ["save_rest", "save_gap"])
	_reset_row(p, ["nudge", "nudge_big", "snap_deg", "undo_steps", "image_max", "trash_keep", "save_rest", "save_gap"],
		func(): _back_to_usual(["min_selection_box_px", "rotate_zone_px", "theme_selection_handles", "select_strokes", "select_highlights", "select_images", "select_pdfs", "eraser_radius_px", "eraser_affects_highlighters", "eraser_partial"]))


func _adv_interface(p: VBoxContainer) -> void:
	tunes(p, "Windows and Buttons", ["ui_round", "ui_solid", "ui_shadow"])
	var b := card(p, "Toolbar")
	slider(b, "Size", 0.5, 2.0, 0.05, func() -> float: return float(_v("toolbar_scale", 1.0)), func(v: float): _later("bar", func(): ws._apply_toolbar_scale(v)), _perc)
	tune(b, "dock_in")
	tune(b, "dock_out")
	tunes(p, "Quick Menu", ["quick_cell", "quick_cols"])
	var o := card(p, "Outline")
	slider(o, "Text Size", 10, 22, 1, func() -> float: return float(_v("outline_font_size", 13)), func(v: float):
		ws.workspace_settings["outline_font_size"] = int(v)
		if ws.pdf_outline_popup != null:
			ws.pdf_outline_popup.apply_look(ws._get_active_theme_def(), int(v))
	, _px)
	if _desktop():
		var t := card(p, "Tooltips and Cursor")
		toggle(t, "Show Tooltips", func() -> bool: return bool(_v("tooltips", true)), func(on: bool): ws.workspace_settings["tooltips"] = on)
		tune(t, "tip_delay")
		own_toggle(t, "Hide the Mouse Pointer over Notes", "hide_os_cursor", true)
	_reset_row(p, ["ui_round", "ui_solid", "ui_shadow", "dock_in", "dock_out", "quick_cell", "quick_cols", "tip_delay"], func(): ws._apply_toolbar_scale(float(ws._get_default_settings()["toolbar_scale"])))


func _adv_engine(p: VBoxContainer) -> void:
	hint(p, "Choosing a preset under Performance replaces most of these.")
	var d := card(p, "Drawing")
	engine(d, "Render Scale", "canvas_render_scale", 1.0, 0.5, 1.0, 0.05, _perc, "Lower is faster and softer")
	segment(d, "Curve Quality", [[0, "Low"], [1, "Medium"], [2, "High"]], func() -> int: return int(_v("stroke_detail", 2)), func(v: int):
		ws.workspace_settings["stroke_detail"] = v
		ws._apply_runtime_performance_settings(true, false)
	)
	engine_toggle(d, "Smooth Interface Corners", "smooth_ui_corners", true)
	engine_toggle(d, "Simple Effects", "low_end_shaders", false, "For weak graphics chips")
	tune(d, "build_ms")
	var f := card(p, "PDFs")
	engine(f, "Resolution", "pdf_scale_mult", 1.0, 0.5, 1.5, 0.05, _perc)
	engine(f, "Sharp up to Zoom", "pdf_max_zoom_scale", 8.0, 2.0, 16.0, 1.0, func(v: float) -> String: return "%dx" % roundi(v))
	engine(f, "Largest Picture", "pdf_max_tex_side", 3072, 1024, 8192, 512, _px)
	engine(f, "Pages Loaded Ahead", "pdf_preload_pages", 1, 0, 6, 1, _num)
	engine(f, "Threads", "pdf_worker_threads", 2, 1, 4, 1, _num)
	engine(f, "Sharpen After", "pdf_zoom_debounce_ms", 140, 40, 600, 10, _ms, "How long to wait after zooming")
	engine_toggle(f, "Extra Sharp Close Up", "pdf_deep_tiles_enabled", true)
	var m := card(p, "Memory")
	engine(m, "PDF Cache", "pdf_cache_mb", 160, 32, 1024, 16, func(v: float) -> String: return "%d MB" % roundi(v))
	engine_toggle(m, "Unload PDFs of Hidden Tabs", "unload_inactive_tab_pdfs", true)
	engine_toggle(m, "Save Memory", "low_ram_mode", false, "Keeps fewer things ready")
	var b := card(p, "Battery")
	engine_toggle(b, "Rest When Idle", "battery_saver_idle", true)
	engine(b, "Frames While Resting", "idle_fps_limit", 20, 10, 60, 1, func(v: float) -> String: return "%d fps" % roundi(v))
	tune(b, "idle_after")
	_reset_row(p, ["build_ms", "idle_after"])


## What the notes take up, and the way to throw away what can be made again.
func add_storage(page: VBoxContainer) -> void:
	var c := card(page, "Storage")
	_storage = Label.new()
	_storage.text = "..."
	c.add_child(_storage)
	button(c, "Clear Cache", func():
		ws._clear_caches()
		measure()
	, "trash")
	hint(c, "Your notes are not affected.")


func measure() -> void:
	if _storage == null:
		return
	var root := ProjectSettings.globalize_path(ws.notes_manager.notebooks_root)
	var caches: Array = ws._cache_dirs()
	var out := [0, 0]
	var tid := WorkerThreadPool.add_task(func():
		out[0] = _dir_size(root, true)
		for d: String in caches:
			out[1] += _dir_size(d, false)
	)
	while not WorkerThreadPool.is_task_completed(tid):
		await ws.get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(tid)
	_storage.text = "Notes %s   ·   Cache %s" % [String.humanize_size(out[0]), String.humanize_size(out[1])]


static func _dir_size(dir: String, skip_hidden: bool) -> int:
	var n := 0
	var d := DirAccess.open(dir)
	if d == null:
		return 0
	d.include_hidden = true
	for f in d.get_files():
		var fa := FileAccess.open(dir.path_join(f), FileAccess.READ)
		if fa != null:
			n += fa.get_length()
	for s in d.get_directories():
		if not (skip_hidden and s.begins_with(".")):
			n += _dir_size(dir.path_join(s), skip_hidden)
	return n

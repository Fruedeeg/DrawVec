extends RefCounted
## What is on the pages of the settings window. Tool settings are not here: they live in the
## window of each tool, those of the toolbar and the tab bar in theirs.

const UiThemes := preload("res://ui_themes.gd")
const Motion := preload("res://motion.gd")
const SwatchRow := preload("res://swatch_row.gd")

var ws: Control                          # the workspace
var _sync: Array[Callable] = []
var _busy := false
var _theme_grid: GridContainer
var _storage: Label



func setup(workspace: Control, page: Callable) -> void:
	ws = workspace
	for e in [["Appearance", _appearance], ["Paper", _paper], ["Writing & Touch", _writing], ["PDF & Images", _pdf], ["General", _general], ["Performance", _performance]]:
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
	segment(t, "", [["light", "Light"], ["dark", "Dark"], ["auto", "Like the System"]], func() -> String:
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
	own.tooltip_text = "Any other color"
	UiIcons.configure_simple_color_picker(own.get_picker(), 156, 130, 18)
	own.popup_closed.connect(func():
		set_accent.call(own.color.to_html(false))
		sync()
	)
	ar.add_child(own)
	hint(a, "Every theme remembers its own accent. The crossed circle goes back to the original.")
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
	, "The hairlines around windows, buttons and dark colors")
	toggle(l, "Theme Decorations", func() -> bool: return bool(_v("theme_decorations", true)), func(on: bool):
		ws.workspace_settings["theme_decorations"] = on
		ws._apply_ui_theme_and_icons()
	, "The patterns on bars and windows")
	toggle(l, "Corner Picture", func() -> bool: return bool(_v("theme_picture", true)), func(on: bool): ws.set_theme_picture(on),
		"The small picture of the theme in the bottom right corner of the page")
	var tabs := toggle(l, "Tabs in Theme Style", func() -> bool: return bool(_v("theme_tabs", true)), func(on: bool): ws.set_theme_tabs(on),
		"Off, every theme uses the ordinary tabs")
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


func _paper(p: VBoxContainer) -> void:
	var g := card(p, "Page")
	segment(g, "Pattern", [[0, "Blank"], [1, "Dots"], [2, "Lines"], [3, "Grid"]], func() -> int: return int(_c().grid_type), func(v: int):
		_c().grid_type = v as InkCanvas.GridType
		_c()._refresh()
		ws.workspace_settings["grid_type"] = v
	)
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
	slider(g, "Line Strength", 0.05, 1.0, 0.05, func() -> float: return _c().grid_color.a, func(v: float):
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
	hint(g, "Guides show where pages end on an endless note, for clean printing. New notes start with the paper chosen here.")
	_sync.append(func():
		var pal: Dictionary = ws._get_active_theme_def()
		sw.setup(colors, _c().paper_color.to_html(false), Color(pal["accent"], 1.0), pal["text"], 34.0)
	)

	var d := card(p, "Dark Pages")
	toggle(d, "Dark Mode for Notes and PDFs", func() -> bool: return _c().dark_mode, func(on: bool):
		put("dark_mode", on)
		ws._sync_toolbar()
	)
	key_toggle(d, "Switch Together with the Theme", "dark_paper_follows", false, "Pages turn dark when the interface does")
	key_toggle(d, "Darken Pictures Too", "dark_mode_invert_images", false)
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
	var h := card(p, "Hand and Pencil")
	segment(h, "I Write With", [["left", "Left Hand"], ["right", "Right Hand"]], func() -> String: return str(_v("writing_hand", "right")), func(v: String): put("writing_hand", v))
	hint(h, "Menus at the pen open on the other side, where your hand doesn't cover them.")
	toggle(h, "Draw with the Finger", func() -> bool: return _c().finger_draw_mode, func(on: bool):
		put("finger_draw_mode", on)
		ws._sync_toolbar()
	, "One finger draws and two move the page. Off, only the pen draws.")
	segment(h, "Ignore the Palm", [[0, "Off"], [200, "Light"], [400, "Normal"], [800, "Strong"]], func() -> int:
		var ms: int = _c().palm_rejection_ms
		return 0 if ms < 100 else (200 if ms < 300 else (400 if ms < 600 else 800)), func(v: int): put("palm_rejection_ms", v))
	var acts: Array = []
	for a: Array in ws.PENCIL_ACTIONS:
		acts.append([a[0], a[1]])
	choice(h, "Pencil Double-Tap", acts, func() -> String: return str(_v("pencil_tap_action", "system")), func(v: String): ws.workspace_settings["pencil_tap_action"] = v)
	choice(h, "Pencil Pro Squeeze", acts.slice(1), func() -> String: return str(_v("pencil_squeeze_action", "quick_menu")), func(v: String): ws.workspace_settings["pencil_squeeze_action"] = v)
	button(h, "Edit Quick Menu...", func():
		var at: Vector2 = ws.canvas_area.global_position + ws.canvas_area.size * Vector2(0.5, 0.75)
		ws._hide_all_popups()
		ws._toggle_quick_menu(at, true)
	, "pen")
	hint(h, "Choose what the quick menu holds, and whether it is a card or a ring. The Q key opens it as well.")

	var g := card(p, "Gestures")
	for e in [["Tap with Two Fingers", "gesture_tap2", "undo"], ["Tap with Three Fingers", "gesture_tap3", "redo"], ["Press and Hold", "gesture_hold", "menu"]]:
		choice(g, e[0], ws.GESTURE_ACTIONS, func() -> String: return str(_v(e[1], e[2])), func(v: String): put(e[1], v))
	slider(g, "Hold for", 0.15, 0.8, 0.05, func() -> float: return _c().touch_hold_menu_delay, func(v: float): put("touch_hold_menu_delay", v), func(v: float) -> String: return "%.2fs" % v)
	key_toggle(g, "Pages Glide After a Swipe", "pan_inertia_enabled", true)
	key_toggle(g, "Keep Scrolling Straight", "vertical_scroll_lock_enabled", true, "A swipe that goes mostly up or down doesn't drift sideways")
	toggle(g, "Vibrate on Touch", func() -> bool: return Motion.haptics, func(on: bool):
		ws.workspace_settings["haptics"] = on
		Motion.haptics = on
	)
	toggle(g, "Show the Percentage While Zooming", func() -> bool: return bool(_v("show_zoom", false)), func(on: bool):
		ws.workspace_settings["show_zoom"] = on
		ws._assist.zoom_shown = on
	)
	if _desktop():
		slider(g, "Zoom per Wheel Step", 1.03, 1.3, 0.01, func() -> float: return _c().zoom_step_factor, func(v: float): put("zoom_step_factor", v), func(v: float) -> String: return "%.2fx" % v)
		key_toggle(g, "Show the Tip of the Pen", "show_pen_tip", true)


func _pdf(p: VBoxContainer) -> void:
	var t := card(p, "In This Note")
	toggle(t, "Two Pages Side by Side", func() -> bool: return _c().pdf_dual_page, func(on: bool):
		ws.workspace_settings["pdf_dual_page"] = on
		_c().set_pdf_dual_page(on, true)
	)
	toggle(t, "Cover Page on Its Own", func() -> bool: return _c().pdf_cover_alone, func(on: bool):
		ws.workspace_settings["pdf_cover_alone"] = on
		_c().pdf_cover_alone = on
		if _c().pdf_dual_page:
			_c().reflow_pdf_pages(true)
	)
	toggle(t, "Lock PDF Pages", func() -> bool: return _c().pdf_locked, func(on: bool): _c().set_pdf_locked(on))
	toggle(t, "Lock Pictures", func() -> bool: return _c().images_locked, func(on: bool): _c().set_images_locked(on), "Locked pictures are only selected when nothing else is")

	var m := card(p, "Room for Notes Around the Pages")
	for e in [["Left", "pdf_margin_left"], ["Right", "pdf_margin_right"], ["Below", "pdf_margin_bottom"]]:
		slider(m, e[0], 0.0, 1.0, 0.05, func() -> float: return float(_c().get(e[1])), func(v: float):
			ws.workspace_settings[e[1]] = v
			var c := _c()
			c.set_pdf_margins(v if e[1] == "pdf_margin_left" else c.pdf_margin_left, v if e[1] == "pdf_margin_right" else c.pdf_margin_right, v if e[1] == "pdf_margin_bottom" else c.pdf_margin_bottom, false)
		, _pct)
	hint(m, "Exported PDFs keep this extra space.")

	var n := card(p, "Size and Spacing")
	slider(n, "Page Width", 500.0, 1400.0, 25.0, func() -> float: return _c().pdf_page_width, func(v: float): put("pdf_page_width", v), func(v: float) -> String: return "%d" % roundi(v))
	slider(n, "Gap Between Pages", 0.0, 120.0, 5.0, func() -> float: return _c().pdf_page_gap, func(v: float):
		put("pdf_page_gap", v)
		put("pdf_column_gap", v * 0.7)
	, func(v: float) -> String: return "%d" % roundi(v))
	button(n, "Apply to the PDFs in This Note", func(): _c().reflow_pdf_pages(true))

	var o := card(p, "Outline")
	toggle(o, "\"Add to Outline\" Button at the Top", func() -> bool: return bool(_v("show_top_add_outline_btn", true)), func(on: bool):
		ws.workspace_settings["show_top_add_outline_btn"] = on
		ws._sync_pdf_nav_ui()
	)


func _general(p: VBoxContainer) -> void:
	var s := card(p, "Start and Save")
	segment(s, "Open With", [["last", "Last Notes"], ["browser", "All Notes"], ["new", "New Note"]], func() -> String: return str(_v("startup", "last")), func(v: String): ws.workspace_settings["startup"] = v)
	toggle(s, "Save Automatically", func() -> bool: return bool(_v("autosave_enabled", true)), func(on: bool): ws.workspace_settings["autosave_enabled"] = on, "In the background, whenever the pen rests for a moment")
	toggle(s, "Keep the Screen On", func() -> bool: return bool(_v("keep_screen_on", true)), func(on: bool):
		ws.workspace_settings["keep_screen_on"] = on
		DisplayServer.screen_set_keep_on(on)
	)
	key_toggle(s, "Select What Was Just Inserted", "auto_select_inserted", true)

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
	hint(w, "Their settings also open with a long press on the toolbar's grip or on the empty part of the tab bar.")

	var o := card(p, "Help and Reset")
	button(o, "Keyboard Shortcuts (F1)", ws._toggle_shortcut_sheet, "file_text")
	button(o, "Reset Settings to Defaults", ws._ask_reset_settings, "undo")


func _performance(p: VBoxContainer) -> void:
	var c := card(p, "Overall")
	var seg := segment(c, "", [[0, "High"], [1, "Balanced"], [2, "Battery"], [3, "Low-End"], [4, "Minimal"]], func() -> int: return ws._detect_performance_preset(), func(v: int): ws._apply_performance_preset(v))
	seg.set_meta("search", "Performance preset quality battery")
	var about := Label.new()
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.add_theme_font_size_override("font_size", 10)
	about.modulate.a = 0.6
	c.add_child(about)
	_sync.append(func():
		about.text = ["Everything at its sharpest.", "Sharp, at up to 60 frames per second.", "Less work for the battery: slightly softer, slower when idle.", "For older devices.", "For very old devices: softer pages, little memory.", "Your own mix."][clampi(ws._detect_performance_preset() if ws._detect_performance_preset() >= 0 else 5, 0, 5)]
	)
	var d := card(p, "Fine Tuning")
	segment(d, "Ink Sharpness", [[1, "Normal"], [2, "Extra"]], func() -> int: return int(_v("supersample", 1)), func(v: int):
		var ms := int(Viewport.MSAA_4X) if v >= 2 else int(Viewport.MSAA_2X)
		ws.workspace_settings["supersample"] = v
		ws.workspace_settings["msaa_level"] = ms
		for cv in ws.canvases:
			cv.set_supersample(v)
			cv.set_msaa_level(ms)
	)
	segment(d, "While Drawing", [[0, "Fastest"], [1, "Smooth"], [2, "Smoothest"]], func() -> int: return int(_c().live_stroke_aa), func(v: int):
		ws.workspace_settings["live_stroke_aa"] = v
		for cv in ws.canvases:
			cv.set_live_stroke_aa(v)
	)
	segment(d, "PDF Quality", [[0, "Low"], [1, "Medium"], [2, "High"]], func() -> int: return int(_v("pdf_quality", 2)), func(v: int): ws._set_pdf_quality_level(v))
	segment(d, "Frame Limit", [[30, "30"], [60, "60"], [90, "90"], [120, "120"], [0, "None"]], func() -> int: return int(_v("max_fps_cap", 0)), func(v: int):
		ws.workspace_settings["max_fps_cap"] = v
		ws._is_power_idle = false
		ws._apply_active_fps_and_sleep()
	)
	toggle(d, "Quick PDF Previews While Moving", func() -> bool: return bool(_v("fast_nav_low_res", false)), func(on: bool):
		ws.workspace_settings["fast_nav_low_res"] = on
		for cv in ws.canvases:
			cv.set_fast_nav_low_res(on)
	)
	if _desktop():
		toggle(d, "VSync", func() -> bool: return bool(_v("vsync_enabled", true)), func(on: bool):
			ws.workspace_settings["vsync_enabled"] = on
			ws._apply_vsync_setting()
			ws._apply_active_fps_and_sleep()
		, "Turn it off if the pen feels delayed")


## What the notes take up, and the way to throw away what can be made again.
func add_storage(page: VBoxContainer) -> void:
	var c := card(page, "Storage")
	_storage = Label.new()
	_storage.text = "..."
	c.add_child(_storage)
	button(c, "Delete Temporary Files", func():
		ws._clear_caches()
		measure()
	, "trash")
	hint(c, "Thumbnails and prepared pages. They are made again when needed; notes are not touched.")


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
	_storage.text = "Notes %s   ·   Temporary files %s" % [String.humanize_size(out[0]), String.humanize_size(out[1])]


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

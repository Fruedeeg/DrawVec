extends RefCounted
## What is on the pages of the settings window. Tool settings are not here: they live in the
## window of each tool, those of the toolbar and the tab bar in theirs.

const FineToggle := preload("res://fine_toggle.gd")
const UiThemes := preload("res://ui_themes.gd")
const Motion := preload("res://motion.gd")
const PopupSheet := preload("res://popup_sheet.gd")
const SwatchRow := preload("res://swatch_row.gd")
const Papers := preload("res://papers.gd")
const Keymap := preload("res://keymap.gd")
const CurveEditor := preload("res://curve_editor.gd")
const PressurePad := preload("res://pressure_pad.gd")

var ws: Control                          # the workspace
var _sync: Array[Callable] = []
var _busy := false
var _fresh: Dictionary = {}              # the settings of a fresh app
var _theme_grids: Array[GridContainer] = []
var _storage: Label

static var _made: Array[WeakRef] = []


func _init() -> void:
	_made.append(weakref(self))


## The functions in _sync belong to this object and it holds them, so it never goes away by itself.
## When the app quits, that circle has to be opened.
static func finish() -> void:
	for r in _made:
		var pages: Variant = r.get_ref()
		if pages != null:
			pages._sync.clear()
			pages._todo.clear()
			pages._theme_grids.clear()
	_made.clear()


func setup(workspace: Control, page: Callable) -> void:
	ws = workspace
	for e in [["Appearance", _appearance], ["Paper", _paper], ["Pen & Eraser", _pens], ["Touch", _writing], ["Selection & Layers", _selecting], ["PDF & Images", _pdf], ["General", _general], ["Notes Browser", _browser], ["Shortcuts", _shortcuts], ["Performance", _performance]]:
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
	_fold_page(title, t[1])
	sync()


## The next page still to be built, or "".
func next_todo() -> String:
	return "" if _todo.is_empty() else str(_todo.keys()[0])


## Shows the current values. Called whenever something may have changed.
func sync() -> void:
	if _c() == null:
		return                            # no note is open, and most settings belong to one
	_busy = true
	for f in _sync:
		f.call()
	_busy = false


func _c() -> InkCanvas:
	return ws.get_active_canvas()


func _v(key: String, def: Variant) -> Variant:
	return ws.workspace_settings.get(key, def)


# ---------------------------------------------------------------- Building blocks

const FileBox := preload("res://file_box.gd")
const FoldCard := preload("res://fold_card.gd")
var folds := false                       # groups can be folded, as in the settings window
var _page_now := ""


func cards_of(content: Node) -> Array:
	return content.get_children().filter(func(n: Node) -> bool: return n is FoldCard and n.folds)


# On a page with many groups only the first is open, until someone opens others.
func _fold_page(title: String, content: Node) -> void:
	var all := cards_of(content)
	var kept: Dictionary = ws.workspace_settings.get("open_cards", {})
	for i in all.size():
		var k: String = title + "/" + all[i].title
		all[i].folded = not bool(kept.get(k, i == 0 or all.size() <= 2))
		all[i].folded_changed.connect(keep_fold.bind(k, all[i]))


func keep_fold(k: String, card_: Control) -> void:
	var kept: Dictionary = ws.workspace_settings.get_or_add("open_cards", {})
	kept[k] = not card_.folded
	ws._save_aids_later()
	ws._sync_fold_all()


# A titled group of settings on a surface of its own.
func card(page: VBoxContainer, title: String) -> VBoxContainer:
	var pc := FoldCard.new()
	pc.set_meta("card", true)
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	pc.setup(title, sb, folds)
	_sync.append(func():
		pc.queue_redraw()
		var pal: Dictionary = ws._get_active_theme_def()
		sb.bg_color = pal.get("group_bg", Color(0, 0, 0, 0.17))
		sb.set_corner_radius_all(int(pal.get("card_radius", 10)))
		var bw := int(pal.get("border_w", 1))
		sb.set_border_width_all(1 if bw > 1 or int(pal.get("hud_radius", 10)) == 0 else 0)
		sb.border_color = Color(pal["border"], 0.35)
	)
	page.add_child(pc)
	var v: VBoxContainer = pc.box
	v.set_meta("title", title)
	if title != "" and not folds:
		var l := Label.new()
		l.text = title
		l.modulate.a = 0.62
		l.set_meta("small", true)
		l.add_theme_font_size_override("font_size", 12)
		v.add_child(l)
	return v


## What full_screen_note() has to say, below the switch. Later, because the iPad takes a moment.
func _tell_full_screen(w: VBoxContainer, wait: float) -> void:
	# Twice: the first call makes the other side look again.
	for t: float in [wait, wait + 0.5]:
		ws.get_tree().create_timer(t).timeout.connect(_show_full_screen_note.bind(w))


func _show_full_screen_note(w: Variant) -> void:
	if not is_instance_valid(w):
		return
	var box: VBoxContainer = w
	var txt := full_screen_note(IOSBridge.status_bar_report())
	var l: Label = box.get_node_or_null("FullScreenNote")
	if l == null:
		if txt.is_empty():
			return
		l = ws._add_setting_hint(box, txt)
		l.name = "FullScreenNote"
		for c in box.get_children():
			if c is CheckButton:
				box.move_child(l, c.get_index() + 1)
				break
	l.text = txt
	l.visible = not txt.is_empty()


static func full_screen_note(r: Dictionary) -> String:
	if r.is_empty() or not r.has("really"):
		return ""
	if not bool(r.get("fills", true)):
		return "InkNotes is in a window right now, and there the iPad shows the clock and the window buttons itself. To fill the screen, double-tap the top edge of the window, or choose Full Screen Apps in the iPad settings under Multitasking & Gestures."
	if bool(r["really"]) != bool(r.get("hidden", true)):
		return "The iPad did not follow this switch. Details: iPadOS %s, %s, %s." % [r.get("system", "?"), r.get("root", "?"), r.get("root_says", "?")]
	return ""


func hint(box: VBoxContainer, text: String) -> void:
	ws._add_setting_hint(box, text)


func row(box: VBoxContainer, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.custom_minimum_size.y = 40 if UiIcons.touch_ui() else 34
	box.add_child(h)
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h


func toggle(box: VBoxContainer, text: String, now: Callable, on_set: Callable, tip := "") -> CheckButton:
	var b := FineToggle.new()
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


func slider(box: VBoxContainer, text: String, lo: float, hi: float, step: float, now: Callable, on_set: Callable, fmt: Callable, usual := NAN) -> Dictionary:
	var r: Dictionary = ws._add_labeled_slider(box, text, lo, hi, step, lo, func(_v2: float): pass)
	var s: HSlider = r["slider"]
	s.text_of = fmt
	if not is_nan(usual):
		s.in_settings = true
		s.home(usual)
		s.get_parent().add_child(s.back_button())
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


# The value a setting has in a fresh app.
func _usual_of(key: String, or_else := NAN) -> float:
	if _fresh.is_empty():
		_fresh = ws._get_default_settings()
	var v: Variant = _fresh.get(key)
	return float(v) if v is float or v is int else or_else


func segment(box: VBoxContainer, text: String, options: Array, now: Callable, on_set: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	Tuning.btn_row(h)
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


# Every part of a theme on its own: from the theme in use, from another one, or none.
func _parts_card(p: VBoxContainer) -> void:
	var c := card(p, "Theme Parts")
	hint(c, "As in the Theme changes along with every theme you choose.")
	var from := [["", "As in the Theme"], ["none", "None"], ["mixed", "Mixed"]]
	for tid: String in ws.UI_THEME_IDS:
		from.append([tid, str(ws._theme_base(tid)["name"])])
	choice(c, "All Parts", from, func() -> String: return ws.parts_from(), func(k: String): ws.take_parts(k))
	button(c, "Surprise Me", _mix_theme, "dice")
	var part := func(name: String, key: String, names: Dictionary, none := true) -> void:
		var list := [["", "As in the Theme"]]
		if none:
			list.append(["none", "None"])
		for k: String in names:
			list.append([k, names[k]])
		choice(c, name, list, func() -> String: return str(ws.theme_parts().get(key, "")), func(k: String): ws.set_theme_part(key, k))
	var P: Script = ws.Parts
	_small_head(c, "Window")
	part.call("Frame", "frame", P.FRAMES)
	slider(c, "Size of the Frame", 0.0, 1.5, 0.05, func() -> float: return float(_v("theme_frame", 1.0)), func(x: float):
		ws.workspace_settings["theme_frame"] = x
		ws._layout_stage()
	, _pct, 1.0)
	_own_toggle(c, "Frame Moves Along", "theme_alive", true, "Reels turn and figures walk while you write and scroll")
	part.call("Tabs", "tabs", P.TABS, false)
	part.call("HUD Layout", "hud", P.HUDS, false)
	part.call("Toolbar", "toolbar", P.NAMES["toolbar"])
	part.call("Sliders and Switches", "knob", P.KNOBS)
	part.call("Opening Windows", "window", P.NAMES["window"])
	_small_head(c, "Page")
	var fx := choice(c, "Page Effect", _effects(), func() -> String: return str(_v("page_effect", "theme")), func(k: String):
		ws.workspace_settings["page_effect"] = k
		ws._sync_page_effect()
		ws._sync_toolbar()
	)
	fx.tooltip_text = "Only on the screen. Notes and exports keep their colors."
	slider(c, "Strength of the Effect", 0.05, 1.0, 0.05, func() -> float: return float(_v("page_effect_much", 1.0)), func(x: float):
		ws.workspace_settings["page_effect_much"] = x
		ws._sync_page_effect()
		ws._sync_toolbar()
	, _pct, 1.0)
	_small_head(c, "Colors")
	part.call("Color Buttons", "swatch", P.NAMES["swatch"])
	_own_toggle(c, "Colors as on the Page", "theme_seen", true, "The buttons show what a color looks like below the page effect")
	toggle(c, "Pen Colors of the Theme", func() -> bool: return bool(_v("theme_palette", true)), func(on: bool): ws.set_theme_palette(on), "Every theme keeps its own set. Your colors come back when this is off.")
	_small_head(c, "Pen")
	part.call("Pen Picture", "pen", P.NAMES["pen"])
	_own_slider(c, "Size of the Picture", "pen_look_size", 0.4, 2.0, 1.0)
	_own_slider(c, "Visible While Writing", "pen_look_writing", 0.0, 1.0, 1.0)
	part.call("Pen Trail", "trail", P.NAMES["trail"])
	_own_slider(c, "Amount of the Trail", "trail_much", 0.0, 2.0, 0.7)
	if _desktop():
		part.call("Mouse Pointer", "pointer", P.NAMES["pointer"])
		_own_slider(c, "Size of the Pointer", "pointer_size", 0.6, 2.5, 1.0)
	_small_head(c, "Sound")
	_own_toggle(c, "Sounds", "sounds", false, "Buttons and windows")
	part.call("Kind of Sound", "sound", P.NAMES["sound"], false)
	_own_toggle(c, "Sound of the Pen", "sound_pen", false, "A quiet scratching while you write")
	_own_slider(c, "Volume", "sound_volume", 0.0, 1.0, 0.4)


func _own_toggle(box: VBoxContainer, text: String, key: String, usual: bool, tip := "") -> void:
	toggle(box, text, func() -> bool: return bool(_v(key, usual)), func(on: bool):
		ws.workspace_settings[key] = on
		ws._apply_theme_parts()
		ws._layout_stage()
		ws._sync_toolbar()
	, tip)


func _own_slider(box: VBoxContainer, text: String, key: String, lo: float, hi: float, usual: float) -> void:
	slider(box, text, lo, hi, 0.05, func() -> float: return float(_v(key, usual)), func(x: float):
		ws.workspace_settings[key] = x
		ws._apply_theme_parts()
	, _pct, usual)


# A mix nobody has planned
func _mix_theme() -> void:
	var P: Script = ws.Parts
	var d := {}
	for e: Array in [["frame", P.FRAMES], ["tabs", P.TABS], ["hud", P.HUDS], ["knob", P.KNOBS]] + P.NAMES.keys().map(func(k: String) -> Array: return [k, P.NAMES[k]]):
		d[e[0]] = (e[1] as Dictionary).keys().pick_random()
	ws.workspace_settings["theme_parts"] = d
	ws.workspace_settings["page_effect"] = (ws.PageEffects.KINDS as Array).pick_random()
	ws.restyle_look()
	sync()


func _effects() -> Array:
	var out := [["theme", "As in the Theme"], ["none", "None"]]
	for k: String in ws.PageEffects.KINDS:
		out.append([k, ws.PageEffects.NAMES[k]])
	return out


func choice(box: VBoxContainer, text: String, options: Array, now: Callable, on_set: Callable) -> OptionButton:
	var h := row(box, text)
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	for e: Array in options:
		if str(e[0]).begins_with("-"):
			o.add_separator(str(e[0]).substr(1))
			continue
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
	return o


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
	var mc := card(p, "Mode")
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 6)
	mc.add_child(mrow)
	var mbtns: Array = []
	for me: Array in [["notes", "book_open", "Note Taking"], ["art", "paint_brush", "Art"], ["all", "layout_grid", "All"]]:
		var m_id := str(me[0])
		var mb := Button.new()
		UiIcons.apply_centered(mb, str(me[1]), 16.0, str(me[2]), 13)
		mb.focus_mode = Control.FOCUS_NONE
		mb.custom_minimum_size = Vector2(0, 44)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.pressed.connect(func():
			ws.set_app_mode(m_id)
			sync()
		)
		mrow.add_child(mb)
		mbtns.append([mb, m_id])
	var mode_desc := Label.new()
	mode_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mode_desc.add_theme_font_size_override("font_size", 11)
	mode_desc.modulate.a = 0.72
	mc.add_child(mode_desc)
	_sync.append(func():
		var m: String = str(ws.app_mode()) if ws.has_method("app_mode") else "notes"
		for e: Array in mbtns:
			ws._mark_choice(e[0], str(e[1]) == m)
		mode_desc.text = {
			"notes": "Focused on writing, highlighting, study tools, and PDFs. Clean pen & highlighter popovers.",
			"art": "Full brush studio, color mixing, brush shelf, symmetry, and reference tools. Hides study & PDF clutter.",
			"all": "Shows all note-taking, study, and art studio features together.",
		}.get(m, "")
	)
	key_toggle(mc, "Separate Toolbar & Palette per Mode", "mode_switch_toolbar", true, "Each mode keeps its own toolbar, palette, and pen settings")
	key_toggle(mc, "Show Layers in Note Taking", "notes_show_layers", false, "Show the Layers button to the right of Outline while in Note Taking mode")

	var t := card(p, "Theme")
	segment(t, "", [["light", "Light"], ["dark", "Dark"], ["auto", "Auto"]], func() -> String:
		return "auto" if bool(_v("ui_dark_auto", false)) else ("dark" if bool(_v("ui_dark_mode", true)) else "light"), func(m: String):
			ws.workspace_settings["ui_dark_auto"] = m == "auto"
			ws._set_ui_dark(DisplayServer.is_dark_mode() if m == "auto" else m == "dark")
	)
	toggle(t, "Clean Mode", func() -> bool: return ws.is_clean(), func(on: bool): ws.set_clean(on), "Only colors, font, and icons of the theme: no frames, effects, pictures, or trails")
	_own_tiles(t)
	_own_row(t, true)
	_own_head(t)
	for group: Array in ws.UI_THEME_GROUPS:
		if group[0] != "":
			hint(t, group[0])
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		t.add_child(grid)
		_theme_grids.append(grid)
		for tid: String in group[1]:
			grid.add_child(_theme_tile(tid))
	_sync.append(func():
		var want_cols := 2 if ws._settings_narrow else 3
		for grid in _theme_grids:
			if grid.columns != want_cols:
				grid.columns = want_cols
			for c in grid.get_children():
				c.queue_redraw()
	)
	hint(t, "A saved theme keeps the accent color, font, icons, and everything under Interface.")

	_parts_card(p)

	var a := card(p, "Accent Color")
	var ar := HBoxContainer.new()
	a.add_child(ar)
	var sw := SwatchRow.new()
	sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ar.add_child(sw)
	var set_accent := func(hex: String):
		ws.own_themes.set_accent(hex)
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
		var cur: String = ws.own_themes.accent()
		sw.setup(UiThemes.ACCENTS, cur, Color(pal["accent"], 1.0), pal["text"], 36.0)
		own.color = Color(pal["accent"], 1.0)
	)

	var l := card(p, "Details")
	var fonts: Array = []
	for f in ws.UI_FONT_IDS:
		fonts.append([f, str(ws.UI_FONT_NAMES.get(f, ""))])
	var by_font := choice(l, "Font", fonts, func() -> String: return str(_v("ui_font", "default")), func(f: String):
		ws.workspace_settings["ui_font"] = f
		ws._apply_ui_theme_and_icons()
	)
	var icons: Array = []
	for i in UiIcons.ICON_SET_IDS:
		icons.append([i, str(UiIcons.ICON_SET_NAMES.get(i, ""))])
	var by_icons := choice(l, "Icons", icons, func() -> String: return str(_v("icon_set", "lucide")), func(i: String):
		ws.workspace_settings["icon_set"] = i
		ws._apply_ui_theme_and_icons()
		ws._sync_toolbar()
	)
	# Every font in its own letters, every set with some of its icons.
	by_font.set_meta("row_look", func(i: int) -> Dictionary: return {"font": ws._load_ui_font(str(by_font.get_item_metadata(i)))})
	by_icons.set_meta("row_look", func(i: int) -> Dictionary:
		return {"icons": ["pen", "highlighter", "eraser", "lasso", "folder", "image"].map(func(n: String) -> Texture2D: return UiIcons.sample(str(by_icons.get_item_metadata(i)), n, 18.0))})
	var by: Label = ws._add_setting_hint(l, "")
	_sync.append(func():
		by.text = str(UiIcons.CREDITS.get(UiIcons.current_icon_set, ""))
		by.visible = by.text != "")
	var sc := slider(l, "Interface Size", 0.5, 2.0, 0.05, func() -> float: return float(_v("ui_scale", 1.0)), func(_x: float): pass, _pct, 1.0)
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
	, func(x: float) -> String: return "%.2fx" % x, 1.0)
	tune(l, "bars_alpha")


# A theme shown as the toolbar it makes.
func _theme_tile(tid: String, own_id := "") -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(100, 78)
	b.set_meta("tile", true)
	b.tooltip_text = str(ws._theme_base(tid)["name"])
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	if own_id == "":
		b.pressed.connect(func():
			ws._choose_theme(tid)
			sync()
		)
	else:
		b.tooltip_text = str(ws.own_themes.one(own_id)["name"])
	var paint := func(pal: Dictionary, now: Dictionary, nm: String, on: bool, soft_now: int):
		var r := Rect2(3, 3, b.size.x - 6, b.size.y - 24)
		var bg := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		bg.bg_color = Color(pal["browser_bg"], 1.0)
		bg.set_corner_radius_all(UiIcons.soft(8))
		if on or b.is_hovered():
			bg.border_color = Color(now["accent"], 1.0 if on else 0.4)
			bg.set_border_width_all(3)
			bg.set_expand_margin_all(3)
			bg.set_corner_radius_all(soft_now)
		b.draw_style_box(bg, r)
		var mine: Dictionary = ws.own_themes.one(own_id) if own_id != "" else {}
		var look: Dictionary = ws.Stage.of(tid if mine.is_empty() else str(mine["look"]["base"]))
		var staged := true
		var at := str(look.get("tabs", "top")) if staged else "top"
		var bw := int(pal.get("border_w", 1))
		var strip := Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, 9))
		var page := Rect2(r.position + Vector2(2, 11), r.size - Vector2(4, 13))
		match at:
			"bottom", "floating_bottom":
				strip.position.y = r.end.y - 11
				page.position.y = r.position.y + 2
				if at == "floating_bottom":
					strip = strip.grow_individual(-6, 0, -6, -1)
			"floating_top", "strip_ribbon":
				strip = strip.grow_individual(-6, 1, -6, 0)
			"left", "right", "binder_left", "binder_right":
				var sw_t := 10.0 if at.begins_with("binder") else 22.0
				var is_l := at in ["left", "binder_left"]
				strip.size = Vector2(sw_t, r.size.y - 4)
				page = Rect2(r.position + Vector2((sw_t + 2.0) if is_l else 2.0, 2), r.size - Vector2(sw_t + 4.0, 4))
				if not is_l:
					strip.position.x = r.end.x - sw_t - 2.0
			"corner_drawer":
				strip = Rect2(r.position + Vector2(4, 3), Vector2(22, 8))
				page = Rect2(r.position + Vector2(2, 2), r.size - Vector2(4, 4))
		var tabs_bg := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		tabs_bg.bg_color = Color(pal["tab_bg"], 1.0)
		tabs_bg.set_corner_radius_all(UiIcons.soft(6))
		b.draw_style_box(tabs_bg, r.grow(-1))
		for i in 2:
			var t := Rect2(strip.position + (Vector2(5 + i * 23.0, 2) if at in ["top", "bottom"] else Vector2(3, 5 + i * 8.0)), Vector2(20, 6) if at in ["top", "bottom"] else Vector2(16, 5))
			var tb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			tb.bg_color = Color(pal["tab_active_bg"] if i == 0 else pal["tab_inactive_bg"], 1.0)
			tb.set_corner_radius_all(mini(int(pal.get("tab_radius", 4)), 3))
			tb.border_color = pal["accent"] if i == 0 else pal["border"]
			tb.set_border_width_all(1)
			b.draw_style_box(tb, t)
		if staged and look.has("frame"):
			var m: Array = look["room"]
			page = page.grow_individual(-1.0 - m[0] * 0.09, -1.0 - m[1] * 0.09, -1.0 - m[2] * 0.09, -1.0 - m[3] * 0.09)
			b.draw_rect(page.grow(1), Color(pal["accent"] if look.has("sky") else pal["border"], 0.85))
		b.draw_rect(page, ws.PageEffects.paper(str(look.get("fx", "")), bool(pal.get("is_light", false))))
		var bar := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		bar.bg_color = Color(pal.get("bar_bg", pal["hud_bg"]), 1.0)
		bar.border_color = pal["border"]
		bar.set_border_width_all(mini(bw, 1))
		UiThemes.set_corners(bar, pal, "", int(pal.get("card_radius", mini(int(pal.get("hud_radius", 10)), 10))))
		var hud_m := str(look.get("hud", "classic"))
		var by := page.end.y - 16 if hud_m == "bottom" else (page.position.y + 5)
		var br := Rect2(page.position.x + (9 if hud_m == "center_pill" else 5), by, page.size.x - (18 if hud_m == "center_pill" else 10), 12 if hud_m == "bottom" else 16)
		b.draw_style_box(bar, br)
		if hud_m == "split_side":
			b.draw_rect(Rect2(page.position.x + 2, page.position.y + 10, 3, page.size.y - 20), Color(pal["accent"], 0.7))
			b.draw_rect(Rect2(page.end.x - 5, page.position.y + 10, 3, page.size.y - 20), Color(pal["accent"], 0.7))
		var n := 4
		var side := minf(br.size.y - 8.0, (br.size.x - 14.0) / n - 4.0)
		var x := br.position.x + (br.size.x - n * side - (n - 1) * 4.0) * 0.5
		# A line of ink, as it looks on the page
		var inked: Color = ws.PageEffects.ink(str(look.get("fx", "")), bool(pal.get("is_light", false)))
		var wave := PackedVector2Array()
		var wy := lerpf(page.position.y, br.position.y, 0.5) if hud_m == "bottom" else lerpf(br.end.y, page.end.y, 0.5)
		for i in 19:
			wave.append(Vector2(br.position.x + 3 + i * (br.size.x - 6) / 18.0, wy + 2.5 * sin(i * 1.15)))
		b.draw_polyline(wave, inked, 1.6, true)
		for i in n:
			var cr := Rect2(x + i * (side + 4.0), br.get_center().y - side * 0.5, side, side)
			if side < 9.0:
				# Too small for the shapes of buttons: their corners would turn into long lines.
				if side > 1.0:
					b.draw_circle(cr.get_center(), side * 0.5, Color(pal["accent"], 1.0) if i == 0 else Color(pal["text"], 0.55), true, -1.0, true)
				continue
			var cell := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			cell.bg_color = pal["btn_bg"]
			cell.border_color = pal["border"]
			UiThemes.shape_button(cell, "normal", pal, bw if bw > 1 else 0, mini(int(side * 0.5), mini(int(pal["btn_radius"]), 4)))
			if str(pal.get("btn_style", "")) == "pill":
				cell.set_corner_radius_all(int(side * 0.5))
			if i == 0:
				UiThemes.shape_choice(cell, pal)
				if str(pal.get("btn_style", "")) == "pill":
					cell.set_corner_radius_all(int(side * 0.5))
			b.draw_style_box(cell, cr)
			if i > 0:
				var tc := Color(pal["text"], 0.85)
				b.draw_line(cr.get_center() - Vector2(side * 0.22, -side * 0.18), cr.get_center() + Vector2(side * 0.22, -side * 0.18), tc, 1.6, true)
		var f := b.get_theme_font("font", "Label")
		var tl := TextLine.new()
		tl.add_string(nm, f, 13)
		tl.width = b.size.x
		tl.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tl.draw(b.get_canvas_item(), Vector2(0, b.size.y - 17.0), Color(now["text"], 1.0 if on else 0.75))
	b.draw.connect(func():
		var dark := bool(_v("ui_dark_mode", true))
		var now: Dictionary = ws._get_active_theme_def()
		var own_on := str(_v("own_theme", ""))
		var soft_now := UiIcons.soft(11)
		if own_id == "":
			var pal := UiThemes.with_accent(ws._theme_variant(tid, dark), str((_v("theme_accents", {}) as Dictionary).get(tid, "")))
			paint.call(pal, now, str(ws._theme_base(tid)["name"]), own_on == "" and str(_v("ui_theme", "midnight")) == tid, soft_now)
			return
		var e: Dictionary = ws.own_themes.one(own_id)
		if e.is_empty():
			return
		var look: Dictionary = e["look"]
		ws.own_themes.with_look(look["tuning"], func():
			var pal := UiThemes.with_accent(ws._theme_variant(look["base"], dark), look["accent"])
			if not look["theme_decorations"]:
				pal = pal.duplicate()
				pal["surface"] = ""
			paint.call(UiThemes.tuned(pal), now, e["name"], own_on == own_id, soft_now)
		)
	)
	return b


func _small_head(box: VBoxContainer, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.modulate.a = 0.62
	l.set_meta("small", true)
	l.add_theme_font_size_override("font_size", 12)
	box.add_child(l)
	return l


func _own_head(box: VBoxContainer) -> void:
	var l := _small_head(box, "Built-in")
	_sync.append(func(): l.visible = not ws.own_themes.list().is_empty())


# The user's own themes, before the built-in ones.
func _own_tiles(box: VBoxContainer) -> void:
	var head := _small_head(box, "Your Themes")
	var grid := GridContainer.new()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	var shown := [null]
	_sync.append(func():
		var ids: Array = ws.own_themes.list().map(func(e: Dictionary) -> String: return e["id"])
		grid.columns = 2 if ws._settings_narrow else 3
		for n: Control in [head, grid]:
			n.visible = not ids.is_empty()
		if shown[0] != ids:
			shown[0] = ids
			for c in grid.get_children():
				grid.remove_child(c)
				c.queue_free()
			for id: String in ids:
				grid.add_child(_own_tile(id))
		for c in grid.get_children():
			c.tooltip_text = ws.own_themes.one(str(c.get_meta("own")))["name"]
			c.queue_redraw()
	)


func _own_tile(id: String) -> Button:
	var b := _theme_tile("", id)
	b.set_meta("own", id)
	var menu := func(_lit := false): _own_menu(id, b)
	UiIcons.tap_or_hold(b, func():
		ws.own_themes.use(id)
		sync()
	, menu, func() -> bool: return false)
	b.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			b.accept_event()
			menu.call()
	)
	var m := Button.new()
	m.focus_mode = Control.FOCUS_NONE
	m.tooltip_text = "More"
	m.set_meta("tile", true)
	UiIcons.apply_button_icon(m, "more_horizontal", 14.0)
	m.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	m.offset_left = -36
	m.offset_top = 4
	m.offset_right = -4
	m.offset_bottom = 32
	m.pressed.connect(menu)
	b.add_child(m)
	return b


func _own_menu(id: String, b: Control) -> void:
	var own: RefCounted = ws.own_themes
	var items: Array = []
	if str(_v("own_theme", "")) == id and own.changed():
		items = [["save", "check", "Save Changes"], ["undo", "undo", "Undo Changes"], []]
	items.append_array([["rename", "text", "Rename"], ["export", "export_pdf", "Export"], [], ["!delete", "trash", "Delete"]])
	var at := b.get_global_rect()
	var s := PopupSheet.open(ws.canvas_area, at, ws._get_active_theme_def(), items, [], "", own.one(id)["name"])
	s.chosen.connect(func(a: String):
		match a:
			"save": own.save_changes()
			"undo":
				own.undo_changes()
				sync()
			"rename": ws._open_rename_popover(at, "Name", own.one(id)["name"], func(n: String): own.rename(id, n))
			"export": own.export_one(id)
			"delete": own.delete(id)
	)


# Saves the look in use as a theme, or into the theme it came from.
func _own_row(box: VBoxContainer, with_import := false) -> void:
	var own: RefCounted = ws.own_themes
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 6)
	box.add_child(ch)
	var keep := button(ch, "Save Changes", func(): own.save_changes(), "check")
	keep.clip_text = true
	keep.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button(ch, "Undo Changes", func():
		own.undo_changes()
		sync()
	, "undo").size_flags_horizontal = Control.SIZE_SHRINK_END
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	box.add_child(h)
	var n: Array = [null]
	n[0] = button(h, "Save as New Theme", func():
		ws._open_rename_popover((n[0] as Control).get_global_rect(), "Name", own.suggestion(), func(t: String): own.save(t))
	, "plus")
	if with_import:
		button(h, "Import", ws.import_profile, "folder_open").size_flags_horizontal = Control.SIZE_SHRINK_END
	_sync.append(func():
		ch.visible = own.changed()
		if ch.visible:
			keep.text = "Save Changes to \"%s\"" % own.active()["name"]
	)


const ART_PAPERS := [0, 1, 2, 3, 4, 5, 14]
const MARGIN_COLORS := ["fcfcfb", "faf7f0", "f5ecd7", "e6e8ed", "e3efe3", "24292f"]
const NOTE_PAPER_COLORS := ["faf7f0", "ffffff", "f5ecd7", "e6e8ed", "e3efe3", "24292f", "0f1217"]
const ART_PAPER_COLORS := ["faf7f0", "ffffff", "d8d4cc", "c9b89e", "8a8d91", "36393f", "181a1f"]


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
			b.draw_string(b.get_theme_font("font", "Label"), Vector2(0, b.size.y - 5.0), Papers.NAMES[i], HORIZONTAL_ALIGNMENT_CENTER, b.size.x, UiIcons.whole_text(12), acc if on else Color(now["text"], 0.85))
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
		var m := str(ws.app_mode()) if ws.has_method("app_mode") else "all"
		for i in tiles.size():
			tiles[i].visible = (m == "all") or (i in ART_PAPERS if m == "art" else i != 14)
			tiles[i].queue_redraw()
	)


func _paper(p: VBoxContainer) -> void:
	var g := card(p, "Page")
	_patterns(g)
	var pr := row(g, "Paper")
	var sw := SwatchRow.new()
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.custom_minimum_size.x = NOTE_PAPER_COLORS.size() * 34.0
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
	, _pct, 0.45)
	slider(g, "Line Spacing", 12.0, 100.0, 2.0, func() -> float: return _c().grid_spacing, func(v: float):
		_c().grid_spacing = v
		ws.workspace_settings["grid_spacing"] = v
		_c()._refresh()
	, func(v: float) -> String: return "%d" % roundi(v), _usual_of("grid_spacing"))
	slider(g, "Line Thickness", 0.5, 3.0, 0.1, func() -> float: return _c().grid_line_scale, func(v: float):
		_c().grid_line_scale = v
		ws.workspace_settings["grid_line_scale"] = v
		_c()._refresh()
	, func(v: float) -> String: return "%.1fx" % v, _usual_of("grid_line_scale"))
	var guides_seg := segment(g, "Page Guides", [[0, "Off"], [1, "A4"], [2, "Letter"]], func() -> int: return int(_c().page_guide_mode), func(v: int): put("page_guide_mode", v))
	var paper_hint := Label.new()
	paper_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	paper_hint.add_theme_font_size_override("font_size", 11)
	paper_hint.modulate.a = 0.65
	g.add_child(paper_hint)
	_sync.append(func():
		var m: String = str(ws.app_mode()) if ws.has_method("app_mode") else "all"
		var pal: Dictionary = ws._get_active_theme_def()
		var pcols: Array = ART_PAPER_COLORS if m == "art" else NOTE_PAPER_COLORS
		sw.setup(pcols, _c().paper_color.to_html(false), Color(pal["accent"], 1.0), pal["text"], 34.0)
		guides_seg.visible = (m != "art")
		paper_hint.text = "New canvases use this paper." if m == "art" else "Guides show where printed pages end. New notes use this paper too."
	)

	var d := card(p, "Dark Mode")
	toggle(d, "Dark Pages", func() -> bool: return _c().dark_mode, func(on: bool):
		put("dark_mode", on)
		ws._sync_toolbar()
	)
	key_toggle(d, "Match Theme", "dark_paper_follows", false, "Pages turn dark with the interface")
	segment(d, "Pictures", [[0, "Keep"], [1, "Drawings Dark"], [2, "All Dark"]], func() -> int: return int(_v("dark_pictures", 1)), func(x: int): put("dark_pictures", x))
	_only_if(d, func(): _old_or_new(d, "Picture Style", "old_pictures", "New looks at what is in a picture and keeps photos in it. Old turns it as a whole or not at all."), func() -> bool: return int(_v("dark_pictures", 1)) > 0)
	_old_or_new(d, "PDF Style", "pdf_old", "New gives everything on a page its own dark color. Old turns the page as a whole. Colors and brightness are under PDF & Images.")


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


## Used here and in the window of the tool
func snap_rows(at: VBoxContainer) -> void:
	tune(at, "snap_on")
	_only_if(at, func():
		for k: String in ["snap_things", "snap_pages", "shape_snap", "move_snap", "snap_turn", "snap_px"]:
			tune(at, k)
	, func() -> bool: return Tuning.snap_on > 0.5)


# What can be picked up with a finger, and what the menus offer when it stays down
## The rows for changing what holding the page offers: here and in a window of their own.
func menu_rows(m: VBoxContainer) -> void:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	m.add_child(list)
	var add := OptionButton.new()
	add.focus_mode = Control.FOCUS_NONE
	var own_names := {"paste": "Paste", "paste_sys": "Paste from Clipboard", "words": "Select Text", "image": "Insert Image", "sticker": "Stickers", "all": "Select All"}
	# Kept at the list, so that it goes away together with it
	var fill := func():
		for ch in list.get_children():
			list.remove_child(ch)
			ch.queue_free()
		var now: Array = ws.page_menu()
		var names := own_names.duplicate()
		for e: Array in ws.QUICK_ACTIONS:
			if not names.has(e[0]) and e[0] != "select_all":
				names[e[0]] = e[2]
		for i in now.size():
			if not names.has(now[i]):
				continue
			var r := row(list, names[now[i]])
			for d: Array in [["arrow_up", -1, "Move Up"], ["arrow_down", 1, "Move Down"], ["close", 0, "Remove"]]:
				var b := button(r, "", func():
					var l: Array = ws.page_menu().duplicate()
					var it: Variant = l[i]
					l.remove_at(i)
					if d[1] != 0:
						l.insert(clampi(i + d[1], 0, l.size()), it)
					ws.set_page_menu(l)
					(list.get_meta("fill") as Callable).call()
				, d[0])
				b.size_flags_horizontal = Control.SIZE_SHRINK_END
				b.tooltip_text = d[2]
				b.disabled = d[1] == -1 and i == 0 or d[1] == 1 and i == now.size() - 1
			ws._touch_size_settings(r)
		add.clear()
		add.add_item("Add...")
		for id: String in names:
			if not id in now:
				add.add_item(names[id])
				add.set_item_metadata(add.item_count - 1, id)
		add.select(0)
	list.set_meta("fill", fill)
	add.item_selected.connect(func(i: int):
		if i > 0:
			ws.set_page_menu(ws.page_menu() + [add.get_item_metadata(i)])
			(list.get_meta("fill") as Callable).call()
	)
	m.add_child(add)
	button(m, "Reset", func():
		ws.set_page_menu(["paste", "paste_sys", "words", "image", "sticker", "all"])
		(list.get_meta("fill") as Callable).call()
	)
	(list.get_meta("fill") as Callable).call()


func _finger_cards(p: VBoxContainer) -> void:
	var f := card(p, "A Finger Tap Selects")
	for k: String in ["tap_shapes", "tap_images", "tap_marks", "tap_texts", "tap_strokes"]:
		tune(f, k)
	hint(f, "While the pen or another tool is in use. The lasso always picks up everything.")
	var m := card(p, "What the Menu Offers")
	hint(m, "Touch and hold the page with nothing selected. Hold the menu itself to change it right there.")
	menu_rows(m)
	var sm := card(p, "Menu of a Selection")
	tune(sm, "hold_list")
	hint(sm, "Touch and hold a selection. What it offers can be changed under Appearance > Edit Toolbar > Touch.")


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
	var g_last_mode := [""]
	var g_opts: Array = []
	for e in [["-Tap"], ["Two Fingers", "gesture_tap2", "undo"], ["Three Fingers", "gesture_tap3", "redo"], ["Four Fingers", "gesture_tap4", ""], ["Five Fingers", "gesture_tap5", ""], ["One Finger, Twice", "gesture_double", ""], ["Pen, Twice", "gesture_pen_twice", ""],
			["-Press and Hold"], ["One Finger", "gesture_hold", "menu"], ["Two Fingers", "gesture_rest2", ""], ["Three Fingers", "gesture_rest3", ""], ["Four Fingers", "gesture_rest4", ""], ["Pen", "gesture_pen_rest", ""]]:
		if str(e[0]).begins_with("-"):
			_small_head(g, str(e[0]).substr(1))
			continue
		var gr := row(g, e[0])
		var go := OptionButton.new()
		go.focus_mode = Control.FOCUS_NONE
		var g_key := str(e[1])
		var g_def := str(e[2])
		go.item_selected.connect(func(i: int):
			put(g_key, go.get_item_metadata(i))
			sync()
		)
		gr.add_child(go)
		g_opts.append([go, g_key, g_def])
	_sync.append(func():
		var m: String = str(ws.app_mode()) if ws.has_method("app_mode") else "all"
		var rebuild_g: bool = (g_last_mode[0] != m)
		g_last_mode[0] = m
		for entry: Array in g_opts:
			var go: OptionButton = entry[0]
			var cur := str(_v(str(entry[1]), str(entry[2])))
			if rebuild_g:
				go.clear()
				for a: Array in ws.GESTURE_ACTIONS:
					var aid := str(a[0])
					if aid == "" or aid == cur or not ws.has_method("_item_allowed_in_mode") or ws._item_allowed_in_mode(aid, m):
						go.add_item(str(a[1]))
						go.set_item_metadata(go.item_count - 1, aid)
			for i in go.item_count:
				if str(go.get_item_metadata(i)) == cur:
					go.select(i)
					break
	)
	_small_head(g, "Drag")
	for n: Array in [["Three", 3], ["Four", 4], ["Five", 5]]:
		for way: Array in [["Sideways", "h"], ["Up and Down", "v"]]:
			var dk := "gesture_drag%d_%s" % [n[1], way[1]]
			var dr := choice(g, "%s Fingers %s" % [n[0], way[0]], preload("res://finger_drag.gd").DRAGS, func() -> String: return str(_v(dk, preload("res://finger_drag.gd").KEYS[dk])), func(v: String): put(dk, v))
			dr.set_meta("search", "gesture drag swipe fingers size tool %s" % way[0])
	own(g, "Drag Speed", "gesture_drag_gain", 1.0, 0.3, 3.0, 0.1, func(v: float) -> String: return "%.1fx" % v)
	if OS.get_name() == "iOS":
		hint(g, "The iPad uses four and five fingers itself to switch apps. Turn that off in its settings under Multitasking & Gestures.")
	_small_head(g, "Feel")
	slider(g, "Hold Time", 0.15, 0.8, 0.05, func() -> float: return _c().touch_hold_menu_delay, func(v: float): put("touch_hold_menu_delay", v), func(v: float) -> String: return "%.2fs" % v, _usual_of("touch_hold_menu_delay"))
	slider(g, "Pen Hold Time", 0.2, 1.5, 0.05, func() -> float: return _c().pen_taps.rest_s, func(v: float): put("gesture_pen_rest_s", v), func(v: float) -> String: return "%.2fs" % v, 0.5)
	hint(g, "The pen's gestures take back the mark that they leave on the page.")
	_finger_cards(p)
	key_toggle(g, "Rotate the Page", "canvas_turn", false, "Turn two fingers" + (", or Alt and the mouse wheel" if _desktop() else "") + ". Tap the angle at the bottom to straighten the page again.")
	tune(g, "zoom_lock")
	key_toggle(g, "Momentum Scrolling", "pan_inertia_enabled", true)
	key_toggle(g, "Lock Scroll Direction", "vertical_scroll_lock_enabled", true, "Vertical swipes don't drift sideways")
	toggle(g, "Vibration", func() -> bool: return Motion.haptics, func(on: bool):
		ws.workspace_settings["haptics"] = on
		Motion.haptics = on
	)
	if _desktop():
		tune(g, "wheel_zooms")
		tune(g, "right_pans")
		slider(g, "Wheel Zoom Speed", 1.03, 1.3, 0.01, func() -> float: return _c().zoom_step_factor, func(v: float): put("zoom_step_factor", v), func(v: float) -> String: return "%.2fx" % v, _usual_of("zoom_step_factor"))


func _pens(p: VBoxContainer) -> void:
	_pressure(p)
	var pn := card(p, "Pen")
	choice(pn, "Cursor", [[0, "Brush Shape"], [1, "Circle"], [2, "Dot"], [-1, "Off"]], func() -> int: return int(ws.workspace_settings.get("cursor_style", 0)) if bool(ws.workspace_settings.get("show_pen_tip", true)) else -1, func(v: int):
		put("show_pen_tip", v >= 0)
		if v >= 0:
			put("cursor_style", v)
	)
	tune(pn, "cursor_writing")
	own(pn, "Smoothing", "smoothing", 0.2, 0.0, 1.0, 0.01, _perc)
	own(pn, "Clean-Up", "line_cleanup", 0.5, 0.0, 1.0, 0.05, _perc, "Evens out small wobbles as you write")
	key_toggle(pn, "Hold to Snap to Shape", "hold_shape_enabled", true)
	own(pn, "Hold Time", "hold_shape_delay", 0.45, 0.15, 1.2, 0.05, _sec)

	var er := card(p, "Eraser")
	tune(er, "scribble_erase")
	hint(er, "Scribble tightly over ink with the pen and it goes away.")
	tune(er, "eraser_press")
	tune(er, "eraser_on_page")

	var bk := card(p, "Back to the Last Tool")
	for k in ["back_eraser", "back_highlighter", "back_shape"]:
		tune(bk, k)


func _selecting(p: VBoxContainer) -> void:
	# The same choices are in the window of the lasso.
	var sl := card(p, "Selection")
	for e in [["Size Slider", "selection_size_slider_mode"], ["Opacity Slider", "selection_opacity_slider_mode"]]:
		var seg := segment(sl, e[0], [[0, "Off"], [1, "Popup"], [2, "Top"], [3, "Both"]], func() -> int: return int(_v(e[1], 3)), func(v: int): put(e[1], v))
		seg.set_meta("search", "%s selection popup top position place" % e[0])
	hint(sl, "Popup shows it at the selection, Top at the top of the screen.")
	tune(sl, "sel_popup")
	key_toggle(sl, "Fill Selection Box", "selection_fill_enabled", false)
	tune(sl, "lasso_inside")
	var sp := card(p, "Snapping")
	snap_rows(sp)
	hint(sp, "Also a button: All Tools > Switches.")
	var sh := card(p, "Sharing as a Picture")
	for k: String in ["share_paper", "share_light", "share_scale"]:
		tune(sh, k)
	hint(sh, "Share and Share Box are under All Tools. The menu of a selection can have the button too.")

	var sn := card(p, "Snapshot")
	tune(sn, "snap_more")
	_only_if(sn, func(): tune(sn, "snap_room"), func() -> bool: return Tuning.snap_more > 0.5)
	var md := card(p, "Markdown and Formulas")
	tune(md, "md_paste")
	tune(md, "md_type")
	tune(md, "math_wysiwyg")
	hint(md, "In text boxes. In a formula, / makes a fraction, ^ and _ go up and down, and words like sqrt, pi or sum become signs. Backspace right after brings the word back.")

	var ly := card(p, "Layers")
	tune(ly, "layers_erase")
	tune(ly, "layers_select")
	tune(ly, "layers_follow")
	_sync.append(func():
		(ly.get_parent() as Control).visible = ws.app_mode() != "notes" or bool(_v("notes_show_layers", false))
	)


# How the pen itself reacts, whatever it draws with.
func _pressure(p: VBoxContainer) -> void:
	var c := card(p, "Pen Pressure")
	key_toggle(c, "Use Pressure", "use_pressure", true)
	var pad := PressurePad.new()
	pad.pal = ws._get_active_theme_def
	c.add_child(pad)
	_curve_of(c, "pressure", "Pressure", PressurePad.now, pad.queue_redraw)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	c.add_child(h)
	var fit := button(h, "Match My Hand", func():
		var r: Array = pad.match_hand()
		_set_tune("pressure_from", r[0])
		_set_tune("pressure_to", r[1])
		pad.forget()
		sync()
		ws._assist.notify_user("Full pressure is now at %d%%" % roundi(r[1] * 100.0))
	, "pen")
	fit.tooltip_text = "Write a few words above first"
	button(h, "Reset", func():
		_put_curve("pressure", [])
		_set_tune("pressure_from", 0.0)
		_set_tune("pressure_to", 1.0)
		pad.forget()
		sync()
	, "rotate_ccw")
	hint(c, "Counts for every tool. To match your hand, write a few words above first.")
	pad.enough.connect(func(): fit.disabled = false)
	_sync.append(func():
		fit.disabled = not pad.knows_hand()
		pad.queue_redraw()
	)


func _curve_of(box: Control, id: String, what: String, live: Callable, after := Callable()) -> void:
	var e := CurveEditor.new()
	var now := func() -> Array: return PenDynamics.input_curves.get(id, [[0.0, 0.0], [1.0, 1.0]])
	e.setup(ws._get_active_theme_def(), now, func(pts: Array):
		_put_curve(id, pts)
		if after.is_valid():
			after.call()
	, 170.0, [what, "Counts As"], live)
	e.kept.connect(func():
		ws.workspace_settings["own_curves"] = CurveEditor.Curves.own.duplicate(true))
	box.add_child(e)
	_sync.append(func():
		e.pal = ws._get_active_theme_def()
		e.refresh()
	)


func _put_curve(id: String, pts: Array) -> void:
	var all: Dictionary = (_v("pen_curves", {}) as Dictionary).duplicate(true)
	if pts.is_empty() or pts == [[0.0, 0.0], [1.0, 1.0]]:
		all.erase(id)
	else:
		all[id] = pts
	ws.workspace_settings["pen_curves"] = all
	PenDynamics.set_input_curves(all)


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
	for e in [["Left", "left"], ["Right", "right"], ["Top", "top"], ["Bottom", "bottom"]]:
		slider(m, e[0], 0.0, 3.0, 0.05, func() -> float: return float(_c().margins.get(e[1])), func(v: float): _set_margin(e[1], v), _pct, 0.0)
	var mr := row(m, "Color")
	var ms := SwatchRow.new()
	ms.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ms.custom_minimum_size.x = MARGIN_COLORS.size() * 34.0
	mr.add_child(ms)
	ms.picked.connect(func(hex: String):
		_set_margin("color", Color.html(hex))
		sync()
	)
	mr.add_child(_picker(func() -> Color: return _c().margins.color, func(col: Color): _set_margin("color", col)))
	_sync.append(func():
		var pal: Dictionary = ws._get_active_theme_def()
		ms.setup(MARGIN_COLORS, _c().margins.color.to_html(false), Color(pal["accent"], 1.0), pal["text"], 34.0)
	)
	var pats: Array = [[-1, "Same as Paper"]]
	for i in Papers.NAMES.size():
		pats.append([i, Papers.NAMES[i]])
	choice(m, "Pattern", pats, func() -> int: return _c().margins.pattern, func(v: int): _set_margin("pattern", v))
	_only_if(m, func():
		var lr := row(m, "Line Color")
		lr.add_child(_picker(func() -> Color: return Color(_c().margins.lines, 1.0), func(col: Color): _set_margin("lines", Color(col, _c().margins.lines.a))))
		slider(m, "Line Opacity", 0.05, 1.0, 0.05, func() -> float: return _c().margins.lines.a, func(v: float): _set_margin("lines", Color(_c().margins.lines, v)), _pct, 0.45)
		slider(m, "Line Spacing", 12.0, 100.0, 1.0, func() -> float: return _c().margins.spacing, func(v: float): _set_margin("spacing", v), func(v: float) -> String: return "%d" % roundi(v), 32.0)
		slider(m, "Line Thickness", 0.5, 3.0, 0.1, func() -> float: return _c().margins.thick, func(v: float): _set_margin("thick", v), func(v: float) -> String: return "%.1fx" % v, 1.0)
	, func() -> bool: return _c().margins.pattern > 0)
	toggle(m, "Make Room for Margins", func() -> bool: return _c().margins.room, func(on: bool): _set_margin("room", on), "Pages move apart so that their margins don't overlap")
	hint(m, "For this note and new ones. Included in exported PDFs.")

	var pn := card(p, "Page Numbers")
	pick(pn, "pn_place")
	_only_if(pn, func():
		tune(pn, "pn_edge")
		tune(pn, "pn_size")
		tune(pn, "pn_grow")
	, func() -> bool: return Tuning.pn_place > 0.5)

	var tx := card(p, "Text in PDFs")
	tune(tx, "pdf_links")
	tune(tx, "link_boxes")
	tune(tx, "lasso_text")
	tune(tx, "hl_text")
	_pdf_slider(tx, "Text Strength in Light Mode", "ink", 0.0, 1.0, 0.05)
	key_toggle(tx, "White Paper for Scans", "pdf_clean", true, "Gray or yellow paper gets as clean as the page around it")
	hint(tx, "You can also touch and hold a word, or use Select Text from All Tools.")

	var k := card(p, "PDFs in Dark Mode")
	_old_or_new(k, "Style", "pdf_old", "New gives everything on a page its own dark color. Old turns the page as a whole.")
	segment(k, "Preset", DARK_LOOKS.keys().map(func(n: String) -> Array: return [n, n]), _dark_look_now, func(n: String):
		for key: String in DARK_LOOKS[n]:
			put(key, DARK_LOOKS[n][key])
	)
	segment(k, "Page Color", [["gray", "Gray"], ["warm", "Warm"], ["blue", "Blue"], ["note", "Like Note"]], func() -> String: return str(_v("pdf_tint", "gray")), func(x: String): put("pdf_tint", x))
	slider(k, "Text Contrast", 1.0, 2.2, 0.05, func() -> float: return _c().dark_pdf_contrast, func(v: float): put("dark_pdf_contrast", v), func(v: float) -> String: return "%.2f" % v, _usual_of("dark_pdf_contrast"))
	_pdf_slider(k, "Text Brightness", "text", 0.6, 1.0, 0.01)
	_pdf_slider(k, "Page Brightness", "paper", 0.0, 0.3, 0.005)
	_pdf_slider(k, "Color Strength", "colors", 0.0, 1.5, 0.05)
	_only_if(k, func():
		_pdf_slider(k, "Brightness of Colored Areas", "areas", 0.35, 0.8, 0.01)
		_pdf_slider(k, "Brightness of Strong Colors", "shine", 0.6, 1.0, 0.01)
	, func() -> bool: return not bool(_v("pdf_old", false)))
	key_toggle(k, "Keep Colors of Photos", "pdf_photos", true)
	_only_if(k, func(): _pdf_slider(k, "Photo Brightness", "photo_light", 0.4, 1.0, 0.05), func() -> bool: return bool(_v("pdf_photos", true)))

	var n := card(p, "Page Layout")
	slider(n, "Page Width", 500.0, 1400.0, 25.0, func() -> float: return _c().pdf_page_width, func(v: float): put("pdf_page_width", v), func(v: float) -> String: return "%d" % roundi(v), _usual_of("pdf_page_width"))
	slider(n, "Page Gap", 0.0, 120.0, 1.0, func() -> float: return _c().pdf_page_gap, func(v: float):
		put("pdf_page_gap", v)
		put("pdf_column_gap", v * 0.7)
	, func(v: float) -> String: return "%d" % roundi(v), _usual_of("pdf_page_gap"))
	button(n, "Apply to This Note", func(): _c().reflow_pdf_pages(true))

	var o := card(p, "Outline")
	toggle(o, "\"Add to Outline\" Button", func() -> bool: return bool(_v("show_top_add_outline_btn", true)), func(on: bool):
		ws.workspace_settings["show_top_add_outline_btn"] = on
		ws._sync_pdf_nav_ui()
	)


func _set_margin(what: String, v: Variant) -> void:
	var c := _c()
	if c == null:
		return
	c.margins.set(what, v)
	if what in ["left", "right", "bottom"]:
		ws.workspace_settings["pdf_margin_" + what] = v
	else:
		var look: Dictionary = c.margins.to_dict()
		look.erase("laid")
		ws.workspace_settings["pdf_look"] = look
	InkCanvas.PageMargins.set_usual(ws.workspace_settings)
	c.margins_changed()


const NB_KEYS := ["nb_start", "nb_side", "nb_recent", "nb_size", "nb_shape", "nb_info", "nb_lines", "nb_folders", "nb_inside", "nb_pins", "nb_months", "nb_group", "ask_delete"]


func _browser(p: VBoxContainer) -> void:
	var a := card(p, "Opening")
	pick(a, "nb_start")
	tune(a, "nb_side")
	tune(a, "nb_recent")
	var l := card(p, "List")
	segment(l, "Show as", [["large", "Large"], ["small", "Small"], ["list", "List"]], func() -> String: return ws.notes_manager._get_layout(), func(v: String): ws.notes_manager._set_layout(v))
	tune(l, "nb_size")
	tune(l, "nb_shape")
	tune(l, "nb_info")
	tune(l, "nb_lines")
	var o := card(p, "Order")
	choice(o, "Sort by", ws.notes_manager.SORTS.map(func(e: Array) -> Array: return [e[0], e[1]]), func() -> String: return ws.notes_manager.get_sort_mode(), func(v: String): ws.notes_manager.set_sort_mode(v))
	tune(o, "nb_pins")
	tune(o, "nb_months")
	var f := card(p, "Folders")
	tune(f, "nb_folders")
	tune(f, "nb_inside")
	tune(f, "nb_group")
	var dl := card(p, "Deleting")
	tune(dl, "ask_delete")
	_reset_row(p, NB_KEYS)


func _general(p: VBoxContainer) -> void:
	var s := card(p, "Startup & Saving")
	segment(s, "Start With", [["last", "Last Notes"], ["browser", "All Notes"], ["new", "New Note"]], func() -> String: return str(_v("startup", "last")), func(v: String): ws.workspace_settings["startup"] = v)
	toggle(s, "Autosave", func() -> bool: return bool(_v("autosave_enabled", true)), func(on: bool): ws.workspace_settings["autosave_enabled"] = on, "Saves whenever the pen rests")
	var ink := toggle(s, "Search Handwriting", func() -> bool: return bool(_v("read_ink", true)), func(on: bool): ws.set_read_ink(on), "The iPad reads your handwriting while you pause, so that searching finds it. Off: it is neither read nor searched" if preload("res://handwriting.gd").can() else "Searching also finds handwriting that your iPad has read. Off: only typed text")
	if ink is Control:
		ink.set_meta("search", "handwriting search read find ocr recognise recognize")
	toggle(s, "Keep Screen On", func() -> bool: return bool(_v("keep_screen_on", true)), func(on: bool):
		ws.workspace_settings["keep_screen_on"] = on
		DisplayServer.screen_set_keep_on(on)
	)
	key_toggle(s, "Select After Inserting", "auto_select_inserted", true)
	if ResourceLoader.exists("res://math_reader_a.res"):
		segment(s, "Read Formula", [["ask", "Show Choices"], ["replace", "Replace Ink"], ["below", "Insert Below"]], func() -> String: return str(_v("formula_mode", "ask")), func(v: String): put("formula_mode", v))

	var nn := card(p, "New and Opened Notes")
	tune(nn, "note_name")
	tune(nn, "new_zoom")
	tune(nn, "open_at")
	if _desktop() and FileBox.has_system():
		tune(nn, "sys_files")

	var hp := card(p, "Help")
	button(hp, "Show the Short Tour", func(): ws.show_tour(), "book_open")
	own_toggle(hp, "Count Time per Note", "time_log", true, "Shown in the Timer. Stays on this device")

	var pg := card(p, "On the Page")
	tune(pg, "back_button")
	pick(pg, "load_mark")
	tune(pg, "timer_shown")
	_only_if(pg, func(): tune(pg, "timer_size"), func() -> bool: return Tuning.timer_shown > 0.5)
	toggle(pg, "Show Zoom Level", func() -> bool: return bool(_v("show_zoom", false)), func(on: bool):
		ws.workspace_settings["show_zoom"] = on
		ws._assist.zoom_shown = on
	, "While you zoom")
	tune(pg, "notice_top")

	var f := card(p, "Sliders and Numbers")
	tune(f, "slider_field")
	tune(f, "slider_reset")
	_field_ways(f)
	pick(f, "num_pad")
	var st := card(p, "Slider Steps")
	for k: String in ["step_size", "step_percent", "step_angle"]:
		pick(st, k)
	hint(st, "One step while dragging and for the + and - buttons. Move the finger away from a slider for the finest steps.")

	var w := card(p, "Window")
	toggle(w, "Full Screen", func() -> bool:
		if OS.get_name() == "iOS":
			return bool(_v("ios_fullscreen", true))
		if OS.get_name() == "Android":
			return bool(_v("android_fullscreen", true))
		return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN], func(_on: bool):
			ws.toggle_fullscreen()
			if OS.get_name() == "iOS":
				_tell_full_screen(w, 1.2))
	if OS.get_name() == "iOS":
		_tell_full_screen(w, 0.1)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	w.add_child(h)
	button(h, "Toolbar...", ws._open_toolbar_settings_popup, "panel_left")
	button(h, "Tab Bar...", func(): ws._open_tabbar_settings_popup(ws.tab_panel.global_position + Vector2(ws.size.x * 0.5, 30)), "folder")
	hint(w, "Or hold the toolbar grip or an empty part of the tab bar.")

	_profiles(p)
	var o := card(p, "Reset")
	button(o, "Reset All Settings", ws._ask_reset_settings, "undo")
	if ResourceLoader.exists("res://math_reader_a.res"):
		hint(p, "Formulas are read with the model m6 by David Schmid (Professor Euler), trained further for this app, CC BY-NC-SA 4.0. It learned from MathWriting by Google.")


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
			var x := button(r, "", func(): pass, "trash")
			preload("res://sure.gd").guard(x, func(): ws.delete_profile(n))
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
	var sc_groups: Array = []
	for g: Array in Keymap.GROUPS:
		var c := card(p, g[0])
		var crows: Array = []
		for a: Array in g[1]:
			var r := _key_row(c, a[0], a[1])
			crows.append([r, str(a[0])])
		sc_groups.append([c.get_parent() as Control, crows])
	_sync.append(func():
		var m: String = str(ws.app_mode()) if ws.has_method("app_mode") else "all"
		for ge: Array in sc_groups:
			var card_ctrl: Control = ge[0]
			var any_vis := false
			for re: Array in ge[1]:
				var row_ctrl: Control = re[0]
				var ok := Keymap.allows_action(str(re[1]), m)
				row_ctrl.visible = ok
				if ok:
					any_vis = true
			card_ctrl.visible = any_vis
	)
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


func _key_row(box: VBoxContainer, id: String, title: String) -> HBoxContainer:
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
	return r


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
	var pdf_q := segment(d, "PDF Quality", [[0, "Low"], [1, "Medium"], [2, "High"]], func() -> int: return int(_v("pdf_quality", 2)), func(v: int): ws._set_pdf_quality_level(v))
	segment(d, "Frame Rate Limit", [[30, "30"], [60, "60"], [90, "90"], [120, "120"], [0, "None"]], func() -> int: return int(_v("max_fps_cap", 0)), func(v: int):
		ws.workspace_settings["max_fps_cap"] = v
		ws._is_power_idle = false
		ws._apply_active_fps_and_sleep()
	)
	var fast_pdf := toggle(d, "Fast PDF Previews", func() -> bool: return bool(_v("fast_nav_low_res", false)), func(on: bool):
		ws.workspace_settings["fast_nav_low_res"] = on
		for cv in ws.canvases:
			cv.set_fast_nav_low_res(on)
	)
	_sync.append(func():
		var m := str(ws.app_mode()) if ws.has_method("app_mode") else "all"
		(pt.get_parent() as Control).visible = (m != "notes")
		pdf_q.visible = (m != "art")
		fast_pdf.visible = (m != "art")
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
func tune(box: VBoxContainer, key: String, least := NAN, home := NAN) -> void:
	var t: Array = Tuning.ALL[key]
	var usual := Tuning.usual(key) if is_nan(home) else home
	if t[5] == "on":
		toggle(box, t[4], func() -> bool: return Tuning.now(key) > 0.5, func(on: bool): _set_tune(key, float(on)), t[6])
		return
	if t[5] == "pick":
		var opts: Array = []
		for i in (t[7] as Array).size():
			opts.append([i, t[7][i]])
		segment(box, t[4], opts, func() -> int: return roundi(Tuning.now(key)), func(i: int): _set_tune(key, i)).tooltip_text = t[6]
		return
	var r := slider(box, t[4], t[1] if is_nan(least) else least, t[2], t[3], func() -> float: return Tuning.now(key), func(v: float): _set_tune(key, v), func(v: float) -> String: return Tuning.text(key, v))
	var line: Control = r["slider"].get_parent()
	line.tooltip_text = t[6]
	if key in look_keys():
		line.set_meta("search", "%s| look interface %s" % [box.get_meta("title", ""), t[6]])
	(r["slider"] as Control).tooltip_text = t[6]
	var back := Button.new()
	back.flat = true
	back.focus_mode = Control.FOCUS_NONE
	back.tooltip_text = "Usual: " + Tuning.text(key, usual)
	UiIcons.apply_button_icon(back, "rotate_ccw", 13.0)
	back.custom_minimum_size.x = 26
	back.pressed.connect(func():
		_set_tune(key, usual)
		sync()
	)
	line.add_child(back)
	# A field has the arrow inside, so that it can be as wide as everything else.
	var s: HSlider = r["slider"]
	s.in_settings = true
	s.is_usual = func() -> bool: return is_equal_approx(Tuning.now(key), usual)
	s.to_usual = func(): back.pressed.emit()
	s.replaces(back)
	var show_back := func(): 
		back.modulate.a = 0.0 if is_equal_approx(Tuning.now(key), usual) else 0.8
		back.disabled = back.modulate.a == 0.0
	_sync.append(show_back)
	(r["slider"] as HSlider).value_changed.connect(func(_v2: float): show_back.call())


# What only matters while sliders are fields.
func _field_ways(box: VBoxContainer) -> void:
	for k: String in ["slider_jump", "slider_type", "slider_arrows", "slider_bar"] + (["slider_hide"] if _desktop() else []):
		_only_if(box, func(): (pick if k == "slider_arrows" else tune).call(box, k), func() -> bool: return Tuning.slider_field > 0.5)
		if k == "slider_arrows":
			_only_if(box, func(): tune(box, "slider_signs"), func() -> bool: return Tuning.slider_field > 0.5 and Tuning.slider_arrows > 0.5)


# A choice from tuning.gd as a list to open, for those with many options.
func pick(box: VBoxContainer, key: String) -> void:
	var t: Array = Tuning.ALL[key]
	var opts: Array = []
	for i in (t[7] as Array).size():
		opts.append([i, t[7][i]])
	choice(box, t[4], opts, func() -> int: return roundi(Tuning.now(key)), func(i: int): _set_tune(key, i))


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
	if key.begins_with("slider_") or key == "wide_editor":
		_later("sliders", func():
			ws.restyle_sliders()
			sync()
		, 0.05)
	elif key == "link_boxes":
		for cv: InkCanvas in ws.canvases:
			cv._refresh_erase_mask(1)
	elif key.begins_with("nb_"):
		ws.notes_manager.look_changed()
	elif key.get_slice("_", 0) in ["ui", "toggle", "field", "sl", "sb", "row"]:
		_later("look", ws.restyle_look, 0.05)
	elif key.begins_with("quick_") and ws._quick_menu != null:
		_later("quick", ws._quick_menu.rebuild)
	elif key.begins_with("pn_") and _c() != null:
		_c().overlay.queue_redraw()
	elif key == "back_button" and _c() != null:
		ws._assist.set_off_content(_c().is_off_content())


var _waiting := {}


# Runs what is too slow for every step of a slider once it has come to rest.
func _later(id: String, what: Callable, rest := 0.25) -> void:
	if not _waiting.has(id):
		var t := Timer.new()
		t.one_shot = true
		t.wait_time = rest
		t.timeout.connect(what)
		ws.add_child(t)
		_waiting[id] = t
	(_waiting[id] as Timer).start()


# A setting that is stored under its own name and taken over by every open note.
func own(box: VBoxContainer, text: String, key: String, def: float, lo: float, hi: float, step: float, fmt: Callable, tip := "") -> void:
	var r := slider(box, text, lo, hi, step, func() -> float: return float(_v(key, def)), func(v: float): _set_own(key, v), fmt, _usual_of(key, def))
	(r["slider"] as Control).tooltip_text = tip


func own_toggle(box: VBoxContainer, text: String, key: String, def: bool, tip := "") -> CheckButton:
	return toggle(box, text, func() -> bool: return bool(_v(key, def)), func(on: bool): _set_own(key, on), tip)


func _set_own(key: String, v: Variant) -> void:
	ws.workspace_settings[key] = v
	for cv in ws.canvases:
		if cv != null:
			if cv.has_method("set_" + key):
				cv.call("set_" + key, v)
			elif key in cv:
				cv.set(key, v)


# Settings of the engine are taken over together.
func engine(box: VBoxContainer, text: String, key: String, def: float, lo: float, hi: float, step: float, fmt: Callable, tip := "") -> Dictionary:
	var r := slider(box, text, lo, hi, step, func() -> float: return float(_v(key, def)), func(v: float):
		ws.workspace_settings[key] = int(v) if step >= 1.0 else v
		_later("engine", func(): ws._apply_runtime_performance_settings(true, false))
	, fmt, _usual_of(key, def))
	(r["slider"] as Control).tooltip_text = tip
	return r


func engine_toggle(box: VBoxContainer, text: String, key: String, def: bool, tip := "") -> CheckButton:
	return toggle(box, text, func() -> bool: return bool(_v(key, def)), func(on: bool):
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
	var sp := tunes(p, "Speed", ["speed_full"])
	_curve_of(sp, "speed", "Speed", func() -> float: return _c().live_input("speed"))
	var ti := tunes(p, "Tilt", ["tilt_gain"])
	_curve_of(ti, "tilt", "Tilt", func() -> float: return _c().live_input("tilt"))
	hint(p, "The pressure curve is under Pen & Eraser.")
	tunes(p, "Without a Pen", ["finger_pressure"])
	var l := tunes(p, "Line", ["point_dist", "curve_step", "dot_size", "stray_ms"])
	own_toggle(l, "Raw Pen Input", "raw_stylus_input", true, "Uses every position the pen reports, not one per frame")
	tunes(p, "Hold to Snap to Shape", ["shape_still", "shape_loose", "straighten"])
	tunes(p, "Cursor", ["cursor_alpha"])
	hint(p, "Everything else about the pen is in its own window: tap the pen twice.")
	_reset_row(p, ["pressure_from", "pressure_to", "pressure_smooth", "speed_full", "tilt_gain", "finger_pressure", "point_dist", "curve_step", "dot_size", "stray_ms", "shape_still", "shape_loose", "straighten", "cursor_alpha"], func():
		_put_curve("speed", [])
		_put_curve("tilt", []))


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
	tunes(p, "Zoom", ["pinch_gain", "zoom_catch", "zoom_min", "zoom_max", "zoom_secs"])
	tunes(p, "Vibration", ["buzz"])
	if _desktop():
		tunes(p, "Mouse and Keyboard", ["wheel_px", "key_px", "page_part"])
	_reset_row(p, ["tap_ms", "tap_move", "hold_slop", "drag_start", "glide_start", "glide_max", "list_friction", "list_start", "pinch_gain", "zoom_catch", "zoom_min", "zoom_max", "zoom_secs", "buzz", "wheel_px", "key_px", "page_part"],
		func(): _back_to_usual(["palm_rejection_ms", "tab_hold_delay", "pan_inertia_decay", "vertical_scroll_lock_angle"]))


func _adv_tools(p: VBoxContainer) -> void:
	var s := card(p, "Selection")
	own(s, "Smallest Box", "min_selection_box_px", 60.0, 20.0, 200.0, 5.0, _px, "Small things get a bigger box, so their handles stay easy to grab")
	own(s, "Rotation Handle", "rotate_zone_px", 28.0, 10.0, 90.0, 2.0, _px, "How far it stands off the box")
	own_toggle(s, "Handles in Theme Colors", "theme_selection_handles", true)
	tune(s, "nudge")
	tune(s, "nudge_big")
	tune(s, "copy_shift")
	tune(s, "handle_size")
	var d := card(p, "What the Lasso Picks Up")
	var d_hl := own_toggle(d, "Highlights", "select_highlights", true)
	own_toggle(d, "Ink", "select_strokes", true)
	own_toggle(d, "Images", "select_images", true)
	var d_pdf := own_toggle(d, "PDF Pages", "select_pdfs", true)
	tunes(p, "Shapes and Rulers", ["snap_deg", "line_bend", "ruler_h", "ruler_near"])
	var e := card(p, "Eraser")
	own(e, "Size", "eraser_radius_px", 14.0, 0.5, 100.0, 0.5, _px)
	var e_hl := own_toggle(e, "Highlights Too", "eraser_affects_highlighters", true)
	own_toggle(e, "Only What It Touches", "eraser_partial", true, "Off, whole strokes go")
	own_toggle(e, "Pen's Eraser End Takes Whole Strokes", "pen_inverted_uses_whole_stroke", true)
	tune(e, "scribble_tight")
	tunes(p, "Layers", ["layers_fade"])
	_sync.append(func():
		var not_art: bool = (str(ws.app_mode()) if ws.has_method("app_mode") else "all") != "art"
		d_hl.visible = not_art
		d_pdf.visible = not_art
		e_hl.visible = not_art
	)
	tunes(p, "Undo, Images and Trash", ["undo_steps", "image_max", "trash_keep"])
	tunes(p, "Older Versions", ["version_keep", "version_min"])
	tunes(p, "Autosave", ["save_rest", "save_gap"])
	_reset_row(p, ["nudge", "nudge_big", "copy_shift", "handle_size", "snap_deg", "line_bend", "ruler_h", "ruler_near", "scribble_tight", "layers_fade", "undo_steps", "image_max", "trash_keep", "version_keep", "version_min", "save_rest", "save_gap"],
		func(): _back_to_usual(["min_selection_box_px", "rotate_zone_px", "theme_selection_handles", "select_strokes", "select_highlights", "select_images", "select_pdfs", "eraser_radius_px", "eraser_affects_highlighters", "eraser_partial", "pen_inverted_uses_whole_stroke"]))


## Whole looks to start from: name, values, what it is like, and the group that begins here.
## What isn't named is as in the theme.
const READY_LOOKS := [
	["As in the Theme", {}, "Nothing changed.", "Calm"],
	["Clean", {"ui_border": 1, "ui_border_btn": 1, "ui_solid_btn": 0.0, "ui_ch_tint": 0.22, "ui_lines": 0.4, "ui_shadow": 0.6, "ui_card": 0.5, "ui_pattern": 0.0, "toggle_look": 1, "toggle_back": 0.5, "field_back": 0.8, "sb_width": 4, "sb_ink": 0.7}, "No outlines, hardly any lines."],
	["Flat", {"ui_btn": 1, "ui_border": 1, "ui_border_btn": 1, "ui_shadow": 0.0, "ui_ch_fill": 0.7, "ui_lines": 0.6, "ui_tab": 1, "ui_pattern": 0.0, "toggle_look": 1, "sl_knob_look": 2}, "Plain areas of color without shadows."],
	["Zen", {"ui_border": 1, "ui_border_btn": 1, "ui_solid_btn": 0.0, "ui_shadow": 0.3, "ui_lines": 0.0, "ui_card": 0.0, "ui_pattern": 0.0, "ui_ch_line": 2, "ui_ch_ink": 0.8, "ui_tab": 3, "ui_bold": -0.1, "ui_icon_line": 0.85, "ui_gap": 1.15, "ui_row_gap": 10, "toggle_look": 6, "toggle_back": 0.0, "toggle_size": 0.9, "field_back": 0.5, "field_sat": 0.5, "sl_thick": 3, "sl_knob_look": 2, "sl_knob": 0.8, "sb_width": 3, "sb_ink": 0.5}, "Only words and icons. The rest steps back."],
	["Quiet", {"ui_sat": 0.35, "ui_border_ink": 0.6, "ui_shadow": 0.5, "ui_lines": 0.5, "ui_pattern": 0.3, "ui_ch_tint": 0.16, "ui_ch_line": 2, "toggle_look": 6, "toggle_sat": 0.5, "toggle_back": 0.7, "field_sat": 0.5, "field_back": 0.8, "sl_thick": 4, "sb_ink": 0.6}, "Muted colors that stay in the background."],
	["Lines", {"ui_btn": 2, "ui_border": 2, "ui_shadow": 0.0, "ui_solid_btn": 0.3, "ui_ch_line": 3, "ui_tab": 3, "toggle_look": 6, "toggle_back": 0.0, "field_num": 2, "field_back": 0.6, "sl_thick": 3, "sl_knob_look": 1, "ui_row_gap": 8}, "Thin outlines, underlined selection."],
	["Mono", {"ui_sat": 0.0, "ui_pattern": 0.0, "ui_ch_tint": 0.1, "ui_ch_rim": 2, "toggle_look": 2, "toggle_sat": 0.0, "field_sat": 0.0, "ui_shadow": 0.5}, "Gray, with color only where something is on."],
	["Editorial", {"ui_round": 0.3, "ui_border": 1, "ui_border_btn": 1, "ui_solid_btn": 0.0, "ui_shadow": 0.8, "ui_lines": 1.8, "ui_card": 0.3, "ui_pattern": 0.0, "ui_text": 1.05, "ui_track": 0.5, "ui_bold": 0.1, "ui_icon_line": 0.8, "ui_ch_line": 3, "ui_tab": 3, "ui_tab_gap": 14, "ui_gap": 1.2, "ui_row_gap": 12, "toggle_look": 2, "toggle_back": 0.0, "field_back": 0.6, "sl_thick": 2, "sl_knob_look": 4}, "Airy like a magazine, with fine lines."],
	["Soft", {"ui_round": 1.8, "ui_btn": 3, "ui_border": 1, "ui_shadow": 1.8, "ui_shadow_ink": 0.7, "ui_tab": 5, "ui_ch_fill": 0.7, "sl_thick": 10, "ui_gap": 1.1, "ui_row_gap": 8, "toggle_flush": 1, "sb_width": 8}, "Round buttons and gentle shadows.", "Round"],
	["Bubbly", {"ui_round": 2.8, "ui_btn": 3, "ui_border": 1, "ui_pad": 1.25, "ui_gap": 1.15, "ui_row_gap": 9, "ui_ch_fill": 0.85, "ui_tab": 5, "ui_tab_h": 4, "ui_bold": 0.2, "ui_press": 2.0, "sl_thick": 12, "sl_knob": 1.3, "ui_shadow": 1.4, "ui_shadow_ink": 0.6, "toggle_size": 1.1, "sb_width": 9}, "As round as it gets, a bit larger."],
	["Pebble", {"ui_round": 2.2, "ui_btn": 4, "ui_border": 1, "ui_border_btn": 1, "ui_sat": 0.7, "ui_shadow": 1.2, "ui_shadow_ink": 0.5, "ui_card": 1.6, "ui_ch_tint": 0.28, "ui_ch_rim": 2, "ui_ch_ink": 0.7, "ui_tab": 5, "ui_gap": 1.1, "ui_row_gap": 10, "toggle_look": 5, "toggle_back": 1.3, "toggle_sat": 0.7, "field_back": 1.3, "field_sat": 0.7, "sl_thick": 8, "sl_knob_look": 2}, "Smooth stones: matte, soft and evenly spaced."],
	["Floating", {"ui_round": 1.6, "ui_border": 1, "ui_border_btn": 1, "ui_shadow": 2.8, "ui_shadow_ink": 0.8, "ui_ch_fill": 0.55, "ui_solid_btn": 0.4, "ui_tab": 1, "ui_tab_top": 4, "ui_tab_room": 6, "ui_card": 0.6}, "Windows hover over the page."],
	["Glass", {"ui_solid": 0.72, "ui_solid_bar": 0.6, "ui_solid_menu": 0.9, "ui_solid_btn": 0.5, "ui_round": 1.5, "ui_shadow": 1.6, "ui_card": 0.4, "ui_ch_tint": 0.22, "ui_ch_rim": 1, "toggle_look": 1, "toggle_back": 0.6, "field_back": 0.7, "ui_pattern": 0.0}, "The page shines through."],
	["Sharp", {"ui_round": 0.0, "ui_border": 2, "ui_border_btn": 2, "ui_shadow": 0.0, "ui_ch_rim": 2, "ui_tab": 1, "toggle_look": 4, "sl_knob_look": 3, "ui_row_gap": 4, "field_num": 2}, "Square with thin outlines.", "Strong"],
	["Bold", {"ui_bold": 0.35, "ui_icon_line": 1.3, "ui_border": 3, "ui_border_ink": 1.6, "ui_contrast": 0.5, "ui_ch_fill": 0.7, "ui_lines": 1.6, "sl_thick": 10, "sl_knob": 1.2, "toggle_size": 1.1, "toggle_back": 1.4, "field_back": 1.4}, "Thick lines and heavy text."],
	["Poster", {"ui_btn": 6, "ui_round": 0.8, "ui_border": 4, "ui_border_btn": 3, "ui_border_ink": 2.0, "ui_bold": 0.45, "ui_icon_line": 1.4, "ui_sat": 1.4, "ui_ch_fill": 0.8, "ui_tab": 1, "ui_tab_room": 8, "ui_gap": 1.1, "ui_row_gap": 10, "ui_press": 1.6, "toggle_look": 3, "toggle_back": 1.3, "field_back": 1.4, "field_sat": 1.4, "sl_thick": 12, "sl_knob_look": 3, "sl_knob": 1.2}, "Buttons that pop off the page."],
	["High Contrast", {"ui_contrast": 1.0, "ui_border": 3, "ui_border_btn": 3, "ui_border_ink": 2.0, "ui_bold": 0.25, "ui_icon_line": 1.25, "ui_shadow": 0.0, "ui_pattern": 0.0, "ui_ch_fill": 0.8, "ui_ch_rim": 2, "ui_row_gap": 8, "toggle_look": 4, "toggle_back": 1.6, "field_back": 1.6, "field_num": 3, "sb_width": 9, "sb_ink": 2.0}, "Easy to read in bright light."],
	["Vivid", {"ui_tint": 0.2, "ui_sat": 1.5, "ui_ch_fill": 0.9, "toggle_look": 3, "toggle_back": 1.4, "toggle_sat": 1.8, "field_back": 1.4, "field_sat": 1.8, "sl_thick": 9, "ui_bold": 0.1}, "Lots of the accent color."],
	["Neon", {"ui_round": 0.7, "ui_tint": 0.12, "ui_sat": 1.6, "ui_light": -0.08, "ui_contrast": 0.25, "ui_btn": 2, "ui_border": 2, "ui_border_btn": 2, "ui_border_ink": 1.8, "ui_solid_btn": 0.35, "ui_shadow": 2.2, "ui_ch_tint": 0.14, "ui_ch_rim": 2, "ui_tab": 4, "ui_track": 0.25, "toggle_look": 5, "toggle_back": 0.7, "toggle_sat": 2.0, "field_back": 0.8, "field_sat": 2.2, "field_num": 1, "sl_thick": 3, "sl_knob_look": 1}, "Glowing lines, best in dark mode."],
	["Tinted", {"ui_tint": 0.35, "ui_border_ink": 0.7, "ui_ch_tint": 0.3, "ui_ch_rim": 1, "toggle_look": 1, "toggle_sat": 1.5, "field_sat": 1.5, "ui_card": 1.3}, "Everything in shades of the accent color."],
	["Retro", {"ui_btn": 5, "ui_round": 0.0, "ui_border": 2, "ui_shadow": 0.0, "ui_tab": 2, "ui_ch_tint": 0.26, "ui_ch_line": 2, "ui_row_gap": 4, "toggle_look": 2, "toggle_side": 1, "toggle_back": 0.0, "field_num": 2, "sl_knob_look": 4, "sb_width": 12, "sb_ink": 1.5}, "Raised buttons and check boxes."],
	["Terminal", {"ui_round": 0.0, "ui_btn": 2, "ui_border": 2, "ui_border_btn": 2, "ui_border_ink": 1.3, "ui_solid_btn": 0.2, "ui_shadow": 0.0, "ui_sat": 0.5, "ui_pattern": 0.0, "ui_card": 0.4, "ui_track": 1.0, "ui_text": 0.95, "ui_icon_line": 0.9, "ui_ch_fill": 0.9, "ui_tab": 4, "ui_tab_text": 13, "ui_row_gap": 4, "toggle_look": 4, "toggle_side": 2, "toggle_back": 0.0, "slider_field": 1, "slider_arrows": 3, "slider_signs": 1, "field_back": 0.7, "field_sat": 0.4, "field_num": 2, "sb_width": 4}, "Square, spaced letters, plus and minus."],
	["Compact", {"ui_gap": 0.6, "ui_pad": 0.7, "ui_text": 0.9, "ui_row_gap": 4, "row_height": 26, "ui_tab_h": -5, "ui_tab_text": 13, "ui_tab_gap": 5, "toggle_size": 0.85, "sl_knob": 0.85, "sl_thick": 5, "sb_width": 5}, "Fits more on the screen.", "Size"],
	["Studio", {"slider_field": 1, "slider_arrows": 1, "slider_signs": 0, "slider_bar": 1, "field_h": 24, "toggle_h": 24, "row_height": 24, "ui_round": 0.6, "ui_gap": 0.6, "ui_pad": 0.75, "ui_text": 0.9, "ui_row_gap": 3, "ui_tab_h": -5, "ui_tab_text": 13, "ui_tab_gap": 4, "ui_ch_fill": 0.6, "ui_shadow": 0.6, "toggle_look": 2, "toggle_side": 1, "toggle_size": 0.85, "toggle_back": 0.0, "sb_width": 5}, "Dense, with sliders as fields, like in Blender."],
	["Control Panel", {"slider_field": 1, "slider_arrows": 2, "slider_signs": 1, "slider_bar": 1, "field_h": 34, "toggle_h": 34, "row_height": 34, "field_num": 1, "field_back": 1.3, "toggle_look": 4, "toggle_back": 1.3, "toggle_flush": 1, "ui_round": 0.8, "ui_btn": 5, "ui_ch_fill": 0.65, "ui_card": 1.5, "ui_row_gap": 6, "ui_shadow": 1.2, "ui_tab": 1}, "Fields with large buttons on both sides."],
	["Roomy", {"ui_gap": 1.4, "ui_pad": 1.4, "row_height": 44, "ui_row_gap": 10, "ui_tab_h": 6, "ui_text": 1.05, "toggle_size": 1.1, "sl_thick": 7, "sl_knob": 1.15}, "More space for fingers."],
	["Thumbs", {"slider_field": 1, "slider_arrows": 2, "slider_signs": 0, "slider_bar": 1, "field_h": 48, "toggle_h": 48, "row_height": 48, "field_text": 1.1, "ui_round": 1.4, "ui_gap": 1.2, "ui_pad": 1.35, "ui_row_gap": 10, "ui_text": 1.05, "ui_icon": 1.1, "ui_tab_h": 8, "ui_ch_fill": 0.65, "ui_border": 1, "ui_press": 1.6, "toggle_size": 1.25, "sb_width": 10}, "Tall fields and buttons, made for a tablet."],
	["Large", {"ui_text": 1.25, "ui_icon": 1.2, "ui_bold": 0.15, "row_height": 46, "ui_gap": 1.2, "ui_pad": 1.2, "ui_row_gap": 9, "ui_tab_h": 6, "ui_tab_text": 18, "toggle_size": 1.25, "sl_knob": 1.3, "sl_thick": 8, "sb_width": 9}, "Large text and icons."],
]
## The parts selected buttons can be put together from: key, name, where it starts, least value.
const CHOSEN := [["ui_ch_fill", "Filled", 0.7, 0.05], ["ui_ch_tint", "Tinted", 0.22, 0.02], ["ui_ch_rim", "Outlined", 2.0, 1.0], ["ui_ch_line", "Underlined", 3.0, 1.0]]
const LOOK_CARDS := [
	["Corners", ["ui_round", "ui_round_win", "ui_round_bar", "ui_round_btn", "ui_round_tab"]],
	["Opacity", ["ui_solid", "ui_solid_menu", "ui_solid_bar", "ui_solid_btn", "ui_card"]],
	["Colors", ["ui_tint", "ui_sat", "ui_light", "ui_contrast", "ui_pattern"]],
	["Outlines", ["ui_border", "ui_border_btn", "ui_border_ink", "ui_lines"]],
	["Shadows", ["ui_shadow", "ui_shadow_ink"]],
	["Buttons", ["ui_btn", "ui_pad", "ui_press"]],
	["Selected Buttons", ["ui_ch_fill", "ui_ch_tint", "ui_ch_rim", "ui_ch_line", "ui_ch_ink", "ui_choice_ink"]],
	["Switches", ["toggle_look", "toggle_side", "toggle_h", "toggle_back", "toggle_flush", "toggle_sat", "toggle_size"]],
	["Sliders and Scroll Bars", ["slider_field", "field_h", "field_text", "field_back", "field_sat", "field_num", "sl_thick", "sl_knob_look", "sl_knob", "sb_width", "sb_ink"]],
	["Tabs", ["ui_tab", "ui_tab_h", "ui_tab_top", "ui_tab_room", "ui_tab_gap", "ui_tab_text"]],
	["Text and Icons", ["ui_text", "ui_bold", "ui_track", "ui_icon", "ui_icon_line"]],
	["Spacing", ["ui_gap", "ui_row_gap", "row_height"]],
]


## How fields are used. A look leaves these alone unless it is about them.
const FIELD_KEYS := ["slider_arrows", "slider_signs", "slider_bar"]


static func look_keys() -> Array:
	var out: Array = FIELD_KEYS.duplicate()
	for c: Array in LOOK_CARDS:
		out.append_array(c[1])
	return out


# Sliders stay lines or fields unless the look says otherwise.
static func _wants(look: Dictionary, key: String) -> float:
	return float(look.get(key, Tuning.now(key) if key == "slider_field" or key in FIELD_KEYS else Tuning.usual(key)))


static func _look_now() -> int:
	for i in READY_LOOKS.size():
		if look_keys().all(func(k: String) -> bool: return is_equal_approx(Tuning.now(k), _wants(READY_LOOKS[i][1], k))):
			return i
	return -1


var _fields_before := {}                 # whether sliders were fields and how they were used, before a look changed that


func _start_from(i: int) -> void:
	var was := {}
	var from := _look_now()
	var next: Dictionary = (READY_LOOKS[i][1] as Dictionary).duplicate()
	for k: String in ["slider_field"] + FIELD_KEYS:
		var had: bool = from >= 0 and (READY_LOOKS[from][1] as Dictionary).has(k)
		if next.has(k) and not had:
			_fields_before[k] = Tuning.now(k)
		elif had and not next.has(k):
			next[k] = _fields_before.get(k, Tuning.usual(k))
	var mine: bool = from < 0 and (str(_v("own_theme", "")) == "" or ws.own_themes.changed())
	for k: String in look_keys():
		was[k] = Tuning.now(k)
		_set_tune(k, _wants(next, k))
	if mine:
		# Something put together by hand was replaced.
		ws._assist.notify_user("Look Replaced", "Undo", func():
			for k: String in was:
				_set_tune(k, was[k])
			sync()
		)


func _ready_looks(p: VBoxContainer) -> void:
	var c := card(p, "")
	var h := row(c, "Start From")
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var subs := {}
	for i in READY_LOOKS.size():
		if (READY_LOOKS[i] as Array).size() > 3:
			o.add_separator(READY_LOOKS[i][3])
		o.add_item(READY_LOOKS[i][0], i)
		subs[o.item_count - 1] = READY_LOOKS[i][2]
	o.set_meta("subs", subs)
	h.add_child(o)
	var about := Label.new()
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.set_meta("small", true)
	about.add_theme_font_size_override("font_size", 11)
	about.modulate.a = 0.72
	c.add_child(about)
	o.item_selected.connect(func(at: int):
		_start_from(o.get_item_id(at))
		sync()
	)
	_sync.append(func():
		var i := _look_now()
		if i >= 0:
			o.select(o.get_item_index(i))
			about.text = READY_LOOKS[i][2]
		else:
			o.select(-1)
			o.text = "Custom"
			about.text = "Your own mix. Save it to find it with the themes under Appearance."
	)
	_own_row(c)


# Any of these together, each with a slider of its own once it is on.
func _chosen_looks(c: VBoxContainer) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	c.add_child(h)
	var last := {}
	for e: Array in CHOSEN:
		var k: String = e[0]
		var b := button(h, e[1], func():
			if Tuning.now(k) > 0.0:
				last[k] = Tuning.now(k)
				_set_tune(k, 0.0)
			else:
				_set_tune(k, float(last.get(k, e[2])))
			sync()
		)
		b.clip_text = true
		b.tooltip_text = "Choose as many as you like"
		_sync.append(func(): ws._mark_choice(b, Tuning.now(k) > 0.0))
	var any := func() -> bool: return CHOSEN.any(func(e: Array) -> bool: return Tuning.now(e[0]) > 0.0)
	for e: Array in CHOSEN:
		_only_if(c, func(): tune(c, e[0], e[3], e[2]), func() -> bool: return Tuning.now(e[0]) > 0.0)
	_only_if(c, func(): tune(c, "ui_ch_ink"), func() -> bool: return Tuning.ui_ch_rim > 0.0 or Tuning.ui_ch_line > 0.0)
	_only_if(c, func(): tune(c, "ui_choice_ink"), func() -> bool: return not any.call())
	_only_if(c, func(): hint(c, "None: as in the theme."), func() -> bool: return not any.call())


# Settings that only show up while they matter.
func _only_if(box: VBoxContainer, build: Callable, when: Callable) -> void:
	var had := box.get_child_count()
	build.call()
	for i in range(had, box.get_child_count()):
		var line: Control = box.get_child(i)
		_sync.append(func(): line.visible = when.call())


const DARK_LOOKS := {
	"Standard": {"dark_pdf_contrast": 1.55, "pdf_text": 0.91, "pdf_paper": 0.085, "pdf_colors": 1.0, "pdf_photo_light": 0.9, "pdf_tint": "gray", "pdf_areas": 0.6, "pdf_shine": 0.84},
	"Soft": {"dark_pdf_contrast": 1.5, "pdf_text": 0.81, "pdf_paper": 0.115, "pdf_colors": 0.9, "pdf_photo_light": 0.8, "pdf_tint": "warm", "pdf_areas": 0.6, "pdf_shine": 0.84},
	"Strong": {"dark_pdf_contrast": 1.9, "pdf_text": 1.0, "pdf_paper": 0.05, "pdf_colors": 1.1, "pdf_photo_light": 0.95, "pdf_tint": "gray", "pdf_areas": 0.6, "pdf_shine": 0.84},
	"Night": {"dark_pdf_contrast": 1.6, "pdf_text": 0.78, "pdf_paper": 0.0, "pdf_colors": 0.8, "pdf_photo_light": 0.65, "pdf_tint": "warm", "pdf_areas": 0.6, "pdf_shine": 0.84},
}


# The preset that fits the settings, if there is one
func _dark_look_now() -> String:
	for n: String in DARK_LOOKS:
		var same := true
		for key: String in DARK_LOOKS[n]:
			var a: Variant = _v(key, DARK_LOOKS["Standard"][key])
			var b: Variant = DARK_LOOKS[n][key]
			same = same and (is_equal_approx(float(a), float(b)) if b is float else str(a) == str(b))
		if same:
			return n
	return ""


func _old_or_new(box: VBoxContainer, text: String, key: String, tip: String) -> void:
	segment(box, text, [[false, "New"], [true, "Old"]], func() -> bool: return bool(_v(key, false)), func(x: bool): put(key, x)).tooltip_text = tip


func _pdf_slider(box: VBoxContainer, text: String, what: String, lo: float, hi: float, step: float) -> void:
	slider(box, text, lo, hi, step, func() -> float: return float(_c().pdf_look[what]), func(v: float): put("pdf_" + what, v), _perc, _usual_of("pdf_" + what))


# Every look a switch can have, to try out right there.
func _switch_looks(c: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	c.add_child(grid)
	for i in FineToggle.LOOKS.size():
		var frame := PanelContainer.new()
		frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		sb.draw_center = false
		sb.set_content_margin_all(4)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		frame.add_theme_stylebox_override("panel", sb)
		grid.add_child(frame)
		var t := FineToggle.new()
		t.look = i
		t.text = FineToggle.LOOKS[i]
		t.button_pressed = true
		frame.add_child(t)
		t.toggled.connect(func(_on: bool):
			if roundi(Tuning.toggle_look) != i:
				t.set_pressed_no_signal(true)
				_set_tune("toggle_look", i)
				sync()
		)
		_sync.append(func():
			var pal: Dictionary = ws._get_active_theme_def()
			sb.border_color = Color(pal["accent"], 1.0 if roundi(Tuning.toggle_look) == i else 0.0)
			sb.set_border_width_all(2)
			sb.set_corner_radius_all(int(pal.get("btn_radius", 6)) + 3)
		)


func _adv_interface(p: VBoxContainer) -> void:
	_ready_looks(p)
	for e: Array in LOOK_CARDS:
		var lc := card(p, e[0])
		if e[0] == "Selected Buttons":
			_chosen_looks(lc)
			continue
		for k: String in e[1]:
			if k in ["sl_thick", "sl_knob", "sl_knob_look"]:
				# A field has neither a line nor a knob.
				_only_if(lc, func(): (pick if k == "sl_knob_look" else tune).call(lc, k), func() -> bool: return Tuning.slider_field < 0.5)
			elif k.begins_with("field_"):
				_only_if(lc, func(): tune(lc, k), func() -> bool: return Tuning.slider_field > 0.5)
			elif k == "toggle_flush":
				_only_if(lc, func(): tune(lc, k), func() -> bool: return Tuning.slider_field > 0.5 and Tuning.toggle_back > 0.0 and roundi(Tuning.toggle_look) != FineToggle.Look.FILLED)
			elif k == "toggle_sat":
				_only_if(lc, func(): tune(lc, k), func() -> bool: return Tuning.toggle_back > 0.0 or roundi(Tuning.toggle_look) == FineToggle.Look.FILLED)
			elif k == "toggle_look":
				_switch_looks(lc)
			elif Tuning.ALL[k][5] == "pick" and (Tuning.ALL[k][7] as Array).size() > 3:
				pick(lc, k)
			else:
				tune(lc, k)
			if k == "slider_field":
				tune(lc, "slider_reset")
				_field_ways(lc)
		if e[0] == "Text and Icons":
			hint(lc, "Font, icon style and overall size are under Appearance.")
	var b := card(p, "Toolbar")
	slider(b, "Size", 0.5, 2.0, 0.05, func() -> float: return float(_v("toolbar_scale", 1.0)), func(v: float): _later("bar", func(): ws._apply_toolbar_scale(v)), _perc, _usual_of("toolbar_scale"))
	tune(b, "dock_in")
	tune(b, "dock_out")
	tune(card(p, "Pen Settings"), "wide_editor")
	tunes(p, "Quick Menu", ["quick_cell", "quick_cols"])
	tunes(p, "Messages", ["notice_scale"])
	var o := card(p, "Outline")
	slider(o, "Text Size", 10, 22, 1, func() -> float: return float(_v("outline_font_size", 13)), func(v: float):
		ws.workspace_settings["outline_font_size"] = int(v)
		if ws.pdf_outline_popup != null:
			ws.pdf_outline_popup.apply_look(ws._get_active_theme_def(), int(v))
	, _px, _usual_of("outline_font_size"))
	_sync.append(func():
		(o.get_parent() as Control).visible = (str(ws.app_mode()) if ws.has_method("app_mode") else "all") != "art"
	)
	if _desktop():
		var t := card(p, "Tooltips and Cursor")
		toggle(t, "Show Tooltips", func() -> bool: return bool(_v("tooltips", true)), func(on: bool): ws.workspace_settings["tooltips"] = on)
		tune(t, "tip_delay")
		own_toggle(t, "Hide the Mouse Pointer over Notes", "hide_os_cursor", true)
	_reset_row(p, look_keys() + ["slider_reset", "slider_jump", "slider_type", "slider_arrows", "slider_signs", "slider_bar", "slider_hide", "wide_editor", "dock_in", "dock_out", "quick_cell", "quick_cols", "notice_scale", "tip_delay"], func(): ws._apply_toolbar_scale(float(ws._get_default_settings()["toolbar_scale"])))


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
	tune(d, "rest_ms")
	tune(d, "dry_ms")
	var f := card(p, "PDFs")
	engine(f, "Resolution", "pdf_scale_mult", 1.0, 0.5, 1.0, 0.05, _perc, "Lower is faster and softer")
	engine(f, "Largest Whole Page", "pdf_max_tex_side", 3072, 1024, 8192, 512, _px)
	engine(f, "Pages Loaded Ahead", "pdf_preload_pages", 1, 0, 6, 1, _num)
	tune(f, "ready_pages")
	engine(f, "Threads", "pdf_worker_threads", 2, 1, 4, 1, _num)
	engine(f, "Sharpen After", "pdf_zoom_debounce_ms", 60, 40, 600, 10, _ms, "How long the page has to stand still")
	engine_toggle(f, "Extra Sharp Close Up", "pdf_deep_tiles_enabled", true, "Draws just the part you see when a page is larger than that")
	tune(f, "pdf_paint")
	var m := card(p, "Memory")
	var m_pdf_cache := engine(m, "PDF Cache", "pdf_cache_mb", 160, 32, 1024, 16, func(v: float) -> String: return "%d MB" % roundi(v))
	var m_unload_pdf := engine_toggle(m, "Unload PDFs of Hidden Tabs", "unload_inactive_tab_pdfs", true)
	engine_toggle(m, "Save Memory", "low_ram_mode", false, "Keeps fewer things ready")
	_sync.append(func():
		var not_art: bool = (str(ws.app_mode()) if ws.has_method("app_mode") else "all") != "art"
		(f.get_parent() as Control).visible = not_art
		if m_pdf_cache.has("row"):
			(m_pdf_cache["row"] as Control).visible = not_art
		m_unload_pdf.visible = not_art
	)
	var b := card(p, "Battery")
	engine_toggle(b, "Rest When Idle", "battery_saver_idle", true)
	engine(b, "Frames While Resting", "idle_fps_limit", 20, 10, 60, 1, func(v: float) -> String: return "%d fps" % roundi(v))
	tune(b, "idle_after")
	_reset_row(p, ["build_ms", "rest_ms", "dry_ms", "pdf_paint", "idle_after", "ready_pages"])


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

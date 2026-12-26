extends Control
## The little menu at the tip of the Pencil. As a card or as a ring, with exactly the tools and
## actions the user wants there. The pen icon in it opens its own editor.

signal picked(id: String)
signal color_picked(i: int)
signal size_picked(i: int)
signal preset_picked(id: String)
signal config_changed(cfg: Dictionary)
signal closed

const Tuning := preload("res://tuning.gd")
const Motion := preload("res://motion.gd")
const UiThemes := preload("res://ui_themes.gd")
const GAP := 4.0
const DEFAULT := {
	"style": "card", "colors": true, "sizes": false, "presets": true,
	"items": ["pen", "highlighter", "eraser", "select", "undo", "redo"]
}

var pal: Dictionary = {}
var cfg: Dictionary = {}
var catalog: Array = []                  # [[id, icon, label]]
var state_of := Callable()               # (id) -> {"on": bool, "dim": bool}
var colors: Array = []                   # Color
var color_on := -1
var sizes: Array = []                    # stroke widths to show, in px
var size_on := -1
var presets: Array = []                  # [{"id", "name", "icon", "preset", "on"}]
var preset_badge := Callable()           # (button, preset)

var _panel: PanelContainer
var side := -1.0                         # which way it leans, away from the writing hand
var _at := Vector2.ZERO
var _editing := false
var _boxes := {}
var _editor: PanelContainer              # stands next to the menu, which shows every change right away
var _edit_since := 0
var _stay: Array = ["undo", "redo"]      # these leave the menu open, for several steps in a row
var _drag_tile: Control = null
var _drag_moved := false


static func clean(raw: Variant) -> Dictionary:
	var c := DEFAULT.duplicate(true)
	if raw is Dictionary:
		for k in c:
			if raw.has(k) and typeof(raw[k]) == typeof(c[k]):
				c[k] = raw[k]
	return c


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func open(at: Vector2) -> void:
	_at = at
	_editing = false
	visible = true
	rebuild()
	Motion.set_origin(_panel, global_position + at)
	Motion.pop_in(_panel)


func close() -> void:
	visible = false
	if _editing:
		_end_edit()
		config_changed.emit(cfg)
	closed.emit()


func _txt() -> Color:
	return pal.get("text", Color.WHITE)


func _acc() -> Color:
	return Color(pal.get("accent", Color(0.42, 0.68, 1.0)), 1.0)


func _box(bg: Color, rad: int, border := Color.TRANSPARENT, bw := 0) -> StyleBoxFlat:
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 10)
	sb.bg_color = bg
	sb.set_corner_radius_all(rad)
	sb.border_color = border
	sb.set_border_width_all(bw)
	return sb


func rebuild() -> void:
	_boxes.clear()
	if _panel != null:
		remove_child(_panel)
		_panel.queue_free()
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	if str(cfg["style"]) == "ring":
		_build_ring()
	else:
		_build_card()
	if _editor != null:
		remove_child(_editor)
		_editor.queue_free()
		_editor = null
	if _editing:
		# While it is being edited the menu only shows itself.
		for c: Control in _panel.find_children("*", "Control", true, false):
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_editor = PanelContainer.new()
		_editor.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(_editor)
		_build_editor()
	_place()


func _card_style(on: PanelContainer) -> void:
	var bw := int(pal.get("border_w", 1))
	var bg := Color(pal["hud_bg"], 1.0)
	var bd: Color = pal["border"]
	var sb := _box(bg, int(pal.get("hud_radius", 10)) + (4 if int(pal.get("hud_radius", 10)) > 4 else 0), bg.lerp(Color(bd, 1.0), bd.a), bw)
	sb.set_content_margin_all(8)
	sb.shadow_color = pal.get("shadow_color", Color(0, 0, 0, 0.3)) if int(pal.get("shadow_size", 0)) < 4 else Color(0, 0, 0, 0.3)
	sb.shadow_size = maxi(int(pal.get("shadow_size", 0)), 0) if bw > 1 else 14
	sb.shadow_offset = pal.get("shadow_offset", Vector2(0, 3)) if bw > 1 else Vector2(0, 4)
	on.add_theme_stylebox_override("panel", sb)
	on.draw.connect(func(): UiThemes.paint_surface(on, pal))


# One button of the menu. Round in the ring, and everywhere with the corners of the theme.
func _cell(icon: String, tip: String, on: bool, round := false) -> Button:
	var b := Button.new()
	if icon != "":
		UiIcons.apply_button_icon(b, icon, 22.0)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(Tuning.quick_cell, Tuning.quick_cell)
	b.size = Vector2(Tuning.quick_cell, Tuning.quick_cell)
	var bx := _cell_boxes(round)
	b.add_theme_stylebox_override("normal", bx["on"] if on else bx["idle"])
	b.add_theme_stylebox_override("hover", bx["on"] if on else bx["hover"])
	b.add_theme_stylebox_override("pressed", bx["down"])
	return b


# The boxes are the same for every cell.
func _cell_boxes(round: bool) -> Dictionary:
	if _boxes.has(round):
		return _boxes[round]
	var base := int(pal.get("btn_radius", 6))
	var rad := 23 if round and base > 2 else (base + (4 if base > 2 else 0))
	var chosen := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 10)
	UiThemes.shape_choice(chosen, pal)
	if round and base > 2:
		chosen.set_corner_radius_all(rad)
	_boxes[round] = {"on": chosen, "idle": _idle_box(rad), "hover": _box(Color(_acc(), 0.18), rad), "down": _box(Color(_acc(), 0.5), rad)}
	return _boxes[round]


# A button that isn't chosen, built the way the theme builds its buttons.
func _idle_box(rad: int) -> StyleBoxFlat:
	if int(pal.get("border_w", 1)) <= 1 and str(pal.get("btn_style", "")) in ["", "pill"]:
		return _box(Color(_txt(), 0.05), rad)
	var sb := _box(pal["btn_bg"], rad, pal["border"], 1)
	UiThemes.shape_button(sb, "normal", pal, mini(2, int(pal.get("border_w", 1))), int(pal.get("btn_radius", 6)))
	if rad >= 23:
		sb.set_corner_radius_all(rad)
	return sb


func _entry(id: String) -> Array:
	for e: Array in catalog:
		if e[0] == id:
			return e
	return []


func _item_cell(id: String, round := false) -> Button:
	var e := _entry(id)
	if e.is_empty():
		return null
	var st: Dictionary = state_of.call(id) if state_of.is_valid() else {}
	var b := _cell(e[1], e[2], bool(st.get("on", false)), round)
	b.modulate.a = 0.35 if bool(st.get("dim", false)) else 1.0
	b.pressed.connect(func():
		picked.emit(id)
		if _stay.has(id):
			for c in _all_cells():
				if c.has_meta("item"):
					c.modulate.a = 0.35 if bool((state_of.call(c.get_meta("item")) as Dictionary).get("dim", false)) else 1.0
		else:
			close()
	)
	b.set_meta("item", id)
	return b


func _all_cells() -> Array:
	return _panel.find_children("*", "Button", true, false)


func _color_cell(i: int, d := 30.0) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(Tuning.quick_cell, 40)
	b.size = Vector2(40, 40)
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.draw.connect(func():
		var m := b.size * 0.5
		var r := d * 0.5
		var col: Color = colors[i]
		var sharp := int(pal.get("btn_radius", 6)) <= 2
		if i == color_on:
			if sharp:
				b.draw_rect(Rect2(m - Vector2.ONE * (r + 4.0), Vector2.ONE * (d + 8.0)), _acc(), false, 2.0)
			else:
				b.draw_arc(m, r + 3.5, 0, TAU, 40, _acc(), 2.4, true)
		# Only a color that would vanish into the panel gets an edge.
		var bg: Color = pal["hud_bg"]
		if absf(col.r - bg.r) + absf(col.g - bg.g) + absf(col.b - bg.b) < 0.4:
			var edge := col.lerp(Color(_txt(), 1.0), 0.45)
			if sharp:
				b.draw_rect(Rect2(m - Vector2.ONE * r, Vector2.ONE * d), edge)
			else:
				b.draw_circle(m, r, edge, true, -1.0, true)
			r -= 1.6
		if sharp:
			b.draw_rect(Rect2(m - Vector2.ONE * r, Vector2.ONE * r * 2.0), col)
		else:
			b.draw_circle(m, r, col, true, -1.0, true)
	)
	b.pressed.connect(func():
		color_picked.emit(i)
		close()
	)
	return b


func _row(cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", int(GAP))
	g.add_theme_constant_override("v_separation", int(GAP))
	return g


func _line() -> Control:
	var r := ColorRect.new()
	r.color = Color(_txt(), 0.1)
	r.custom_minimum_size = Vector2(0, 1)
	return r


func _build_card() -> void:
	_card_style(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	_panel.add_child(v)
	var g := _row(int(Tuning.quick_cols))
	v.add_child(g)
	for id in cfg["items"]:
		var b := _item_cell(str(id))
		if b != null:
			g.add_child(b)
	if bool(cfg["colors"]) and not colors.is_empty():
		var cg := _row(int(Tuning.quick_cols))
		cg.add_theme_constant_override("v_separation", 0)
		v.add_child(cg)
		for i in mini(12, colors.size()):
			cg.add_child(_color_cell(i))
	if bool(cfg["sizes"]) and not sizes.is_empty():
		var sg := HBoxContainer.new()
		sg.add_theme_constant_override("separation", int(GAP))
		v.add_child(sg)
		for i in mini(6, sizes.size()):
			var b := _cell("", "", i == size_on)
			b.custom_minimum_size = Vector2(Tuning.quick_cell, 34)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var w: float = clampf(float(sizes[i]), 1.5, 16.0)
			b.draw.connect(func(): b.draw_line(Vector2(13, b.size.y * 0.5), Vector2(b.size.x - 13, b.size.y * 0.5), Color(_txt(), 0.9), w, true))
			b.pressed.connect(func():
				size_picked.emit(i)
				close()
			)
			sg.add_child(b)
	if bool(cfg["presets"]) and not presets.is_empty():
		v.add_child(_line())
		var pg := _row(int(Tuning.quick_cols))
		v.add_child(pg)
		for p: Dictionary in presets.slice(0, 12):
			var b := _cell(str(p["icon"]), str(p["name"]), bool(p["on"]))
			if preset_badge.is_valid():
				preset_badge.call(b, p["preset"])
			b.pressed.connect(func():
				preset_picked.emit(str(p["id"]))
				close()
			)
			pg.add_child(b)
	# The way into the editor sits in the corner, small and out of the way.
	var e := Button.new()
	UiIcons.apply_button_icon(e, "more_horizontal", 15.0)
	e.flat = true
	e.focus_mode = Control.FOCUS_NONE
	e.tooltip_text = "Edit Menu"
	e.custom_minimum_size = Vector2(0, 20)
	e.modulate.a = 0.6
	e.pressed.connect(_edit)
	e.visible = not _editing
	v.add_child(e)
	v.add_theme_constant_override("separation", 6)


func _edit() -> void:
	if _editing:
		return
	_editing = true
	_edit_since = Time.get_ticks_msec()
	rebuild()
	Motion.fade_in(_editor, Motion.QUICK, 0.3)


func _end_edit() -> void:
	_editing = false
	_drag_tile = null
	if _editor != null:
		remove_child(_editor)
		_editor.queue_free()
		_editor = null


# The tap that opened the editor must not reach into it: whatever turned up under the finger
# would be pressed right along with it.
func _too_soon() -> bool:
	return Time.get_ticks_msec() - _edit_since < 260


# Tools close around the tip, colors on a second ring outside.
func _build_ring() -> void:
	var cells: Array[Button] = []
	for id in cfg["items"]:
		var b := _item_cell(str(id), true)
		if b != null:
			cells.append(b)
	if bool(cfg["presets"]):
		for p: Dictionary in presets.slice(0, maxi(0, 12 - cells.size())):
			var b := _cell(str(p["icon"]), str(p["name"]), bool(p["on"]), true)
			if preset_badge.is_valid():
				preset_badge.call(b, p["preset"])
			b.pressed.connect(func():
				preset_picked.emit(str(p["id"]))
				close()
			)
			cells.append(b)
	var r1 := maxf(62.0, cells.size() * (Tuning.quick_cell + 5.0) / TAU)
	var dots := mini(12, colors.size()) if bool(cfg["colors"]) else 0
	var r2 := r1 + 48.0
	var outer := (r2 + 21.0) if dots > 0 else r1 + 31.0
	var c := Control.new()
	c.custom_minimum_size = Vector2.ONE * outer * 2.0
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder := StyleBoxEmpty.new()
	_panel.add_theme_stylebox_override("panel", holder)
	_panel.add_child(c)
	var mid := Vector2.ONE * outer
	c.draw.connect(func():
		var bg := Color(pal["hud_bg"], 1.0)
		var bd: Color = pal["border"]
		for i in 6:
			c.draw_arc(mid + Vector2(0, 2), outer + i, 0, TAU, 96, Color(0, 0, 0, 0.1 - i * 0.016), 1.6, true)
		var w := r1 - 25.0
		var band := outer - w
		c.draw_arc(mid, w + band * 0.5, 0, TAU, 96, bg, band, true)
		var edge := bg.lerp(Color(bd, 1.0), bd.a)
		c.draw_arc(mid, outer - 0.5, 0, TAU, 96, edge, maxf(1.2, float(pal.get("border_w", 1))), true)
		c.draw_arc(mid, w + 0.5, 0, TAU, 64, edge, maxf(1.2, float(pal.get("border_w", 1))), true)
	)
	for i in cells.size():
		var a := -PI * 0.5 + TAU * i / cells.size()
		cells[i].position = mid + Vector2.from_angle(a) * r1 - Vector2.ONE * Tuning.quick_cell * 0.5
		c.add_child(cells[i])
	for i in dots:
		var a := -PI * 0.5 + (i - (dots - 1) * 0.5) * minf(TAU / dots, 40.0 / r2)
		var b := _color_cell(i, 25.0)
		b.custom_minimum_size = Vector2(38, 38)
		b.size = Vector2(38, 38)
		b.position = mid + Vector2.from_angle(a) * r2 - Vector2.ONE * 19.0
		c.add_child(b)
	var e := Button.new()
	UiIcons.apply_button_icon(e, "more_horizontal", 15.0)
	e.focus_mode = Control.FOCUS_NONE
	e.tooltip_text = "Edit Menu"
	for s in ["normal", "hover", "pressed"]:
		e.add_theme_stylebox_override(s, _box(Color(_txt(), 0.08), 12))
	e.pressed.connect(_edit)
	e.visible = not _editing
	e.size = Vector2(38, 24)
	e.position = mid + Vector2(0, (r2 if dots > 0 else r1 + 100.0)) - Vector2(19, 12)
	if dots > 0:
		c.add_child(e)
	else:
		e.size = Vector2(30, 24)
		e.position = mid - Vector2(15, 12)
		c.add_child(e)


func _place() -> void:
	_panel.reset_size()
	var sz := _panel.get_combined_minimum_size()
	var p := _at - Vector2(sz.x * 0.5 - side * 46.0, sz.y + 26.0)     # above the tip, where the hand does not cover it
	if str(cfg["style"]) == "ring":
		p = _at - sz * 0.5
	elif p.y < 8.0:
		p.y = _at.y + 34.0
	p = p.clamp(Vector2(8, 8), (size - sz - Vector2(8, 8)).max(Vector2(8, 8)))
	if _editor != null:
		_editor.reset_size()
		var ez := _editor.get_combined_minimum_size()
		var room := size.x - ez.x - 28.0
		_panel.visible = room >= sz.x
		var q := Vector2(p.x + sz.x + 12.0, p.y + sz.y * 0.5 - ez.y * 0.5)
		if side > 0.0 and p.x - ez.x - 12.0 >= 8.0 or q.x + ez.x > size.x - 8.0:
			q.x = p.x - ez.x - 12.0
		if q.x < 8.0:
			# Neither side has room as things are: both move over.
			q.x = size.x - ez.x - 8.0
			p.x = q.x - sz.x - 12.0
		if not _panel.visible:
			q = (size - ez) * 0.5
		_editor.position = q.clamp(Vector2(8, 8), (size - ez - Vector2(8, 8)).max(Vector2(8, 8)))
	_panel.position = p


# ---------------------------------------------------------------- Editor

func _build_editor() -> void:
	_card_style(_editor)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size.x = int(Tuning.quick_cols) * Tuning.quick_cell + (int(Tuning.quick_cols) - 1) * GAP
	_editor.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	v.add_child(head)
	var t := Label.new()
	t.text = "Quick Menu"
	t.add_theme_font_size_override("font_size", 16)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	for s in [["card", "Card"], ["ring", "Ring"]]:
		var b := Button.new()
		b.text = s[1]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(58, 34)
		b.add_theme_font_size_override("font_size", 13)
		if cfg["style"] == s[0]:
			var ch := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 10)
			UiThemes.shape_choice(ch, pal)
			b.add_theme_stylebox_override("normal", ch)
		b.pressed.connect(func():
			cfg["style"] = s[0]
			_changed()
		)
		head.add_child(b)
	_note(v, "Drag to reorder, tap to remove")
	var g := _row(int(Tuning.quick_cols))
	v.add_child(g)
	for id in cfg["items"]:
		var e := _entry(str(id))
		if e.is_empty():
			continue
		var b := _cell(e[1], e[2], true)
		b.set_meta("item", str(id))
		b.gui_input.connect(_on_edit_tile.bind(b, g))
		b.button_down.connect(func():
			if _too_soon():
				return
			_drag_tile = b
			_drag_moved = false
		)
		b.button_up.connect(func():
			if _drag_tile != b:
				return
			_drag_tile = null
			if not _drag_moved and (cfg["items"] as Array).size() > 1:
				(cfg["items"] as Array).erase(str(id))
			else:
				var order: Array = []
				for c in g.get_children():
					order.append(c.get_meta("item"))
				cfg["items"] = order
			_changed()
		)
		g.add_child(b)
	_note(v, "Tap to add")
	var more := _row(int(Tuning.quick_cols))
	v.add_child(more)
	for e: Array in catalog:
		if (cfg["items"] as Array).has(e[0]):
			continue
		var b := _cell(e[1], e[2], false)
		b.disabled = (cfg["items"] as Array).size() >= 12
		b.pressed.connect(func():
			(cfg["items"] as Array).append(e[0])
			_changed()
		)
		more.add_child(b)
	for k in [["colors", "Colors"], ["sizes", "Sizes"], ["presets", "Tool Presets"]]:
		if k[0] == "sizes" and cfg["style"] == "ring":
			continue
		var cb := CheckButton.new()
		cb.text = k[1]
		cb.focus_mode = Control.FOCUS_NONE
		cb.button_pressed = bool(cfg[k[0]])
		cb.custom_minimum_size.y = 34
		cb.add_theme_font_size_override("font_size", 14)
		for s in ["normal", "hover", "pressed", "hover_pressed"]:
			cb.add_theme_stylebox_override(s, StyleBoxEmpty.new())
		cb.toggled.connect(func(on: bool):
			cfg[k[0]] = on
			_changed()
		)
		v.add_child(cb)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	v.add_child(foot)
	for f in [["Reset", func():
		cfg = DEFAULT.duplicate(true)
		_changed()], ["Done", func():
		if _too_soon():
			return
		config_changed.emit(cfg)
		_end_edit()
		rebuild()]]:
		var b := Button.new()
		b.text = f[0]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 38)
		b.pressed.connect(f[1])
		foot.add_child(b)


func _changed() -> void:
	config_changed.emit(cfg)
	rebuild.call_deferred()


func _note(v: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.modulate.a = 0.6
	l.add_theme_font_size_override("font_size", 12)
	v.add_child(l)


func _on_edit_tile(ev: InputEvent, b: Button, g: GridContainer) -> void:
	if _drag_tile != b or not (ev is InputEventMouseMotion or ev is InputEventScreenDrag):
		return
	var at: Vector2 = b.global_position + ev.position
	for c: Control in g.get_children():
		if c != b and Rect2(c.global_position, c.size).has_point(at):
			g.move_child(b, c.get_index())
			_drag_moved = true
			return

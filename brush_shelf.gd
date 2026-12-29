extends PanelContainer
## Brushes next to the page. Shows those with one tag, stays open while drawing, and can be moved
## and pulled to any size. Besides the ready-made tags there are Favorites, Recent, the user's own
## pens, and tags the user makes.

signal closed

const InkSheet := preload("res://ink_sheet.gd")
const PP := preload("res://tool_presets_panel.gd")
const PopupSheet := preload("res://popup_sheet.gd")
const TouchScroll := preload("res://touch_scroll.gd")
const ToolBox := preload("res://tool_box.gd")

const LEAST := Vector2(150, 190)
const TILE := Vector2(100, 70)
const GAP := 6.0

var ws: Control
var ui: Control                         # like the other tool windows: something with sync()
var _box: VBoxContainer
var _pick_tag: Button
var _btn_add: Button
var _name_row: HBoxContainer
var _name: LineEdit
var _name_for := Callable()
var _pick_row: HBoxContainer
var _pick_label: Label
var _scroll: ScrollContainer
var _list: VBoxContainer
var _grip: Control
var _tiles: Array = []                  # [button, key]
var _tag := "Pencils"
var _into := ""                         # own tag that brushes are being picked for
var _drag := Vector2.INF
var _pull := Vector2.INF
var _pull_from := Vector2.ZERO
var _shown := []                        # what the tiles were made for
var _cols := 0


func setup(workspace: Control, _k: String) -> void:
	ws = workspace
	ui = self
	mouse_filter = Control.MOUSE_FILTER_STOP
	var kept: Dictionary = _kept()
	_tag = str(kept.get("tag", "Pencils"))
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	add_child(_box)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.mouse_default_cursor_shape = Control.CURSOR_MOVE
	head.add_theme_constant_override("separation", 2)
	head.gui_input.connect(_on_head)
	_box.add_child(head)
	var hold_it := UiIcons.make_icon_rect("grip", 14.0)
	hold_it.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold_it.modulate.a = 0.6
	hold_it.custom_minimum_size.x = 18
	head.add_child(hold_it)
	_pick_tag = Button.new()
	_pick_tag.focus_mode = Control.FOCUS_NONE
	_pick_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pick_tag.custom_minimum_size.y = 36
	_pick_tag.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_pick_tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_pick_tag.clip_text = true
	_pick_tag.tooltip_text = "Choose a tag"
	_pick_tag.pressed.connect(_choose_tag)
	head.add_child(_pick_tag)
	_btn_add = _head_btn(head, "plus", "Add Brushes", func(): _start_picking(_tag))
	_head_btn(head, "more_horizontal", "More", _menu.bind(head))
	_head_btn(head, "close", "Close", close)

	_name_row = HBoxContainer.new()
	_name_row.visible = false
	_box.add_child(_name_row)
	_name = LineEdit.new()
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.custom_minimum_size.y = 36
	_name.max_length = 24
	_name.text_submitted.connect(func(_t: String): _take_name())
	_name_row.add_child(_name)
	_head_btn(_name_row, "check", "Done", _take_name)

	_pick_row = HBoxContainer.new()
	_pick_row.visible = false
	_box.add_child(_pick_row)
	_pick_label = Label.new()
	_pick_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pick_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pick_label.add_theme_font_size_override("font_size", 13)
	_pick_row.add_child(_pick_label)
	var done := Button.new()
	done.text = "Done"
	done.focus_mode = Control.FOCUS_NONE
	done.custom_minimum_size = Vector2(64, 36)
	done.pressed.connect(func(): _open_tag(_into))
	_pick_row.add_child(done)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	TouchScroll.attach(_scroll)

	_grip = Control.new()
	_grip.size = Vector2(32, 32)
	_grip.mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
	_grip.tooltip_text = "Drag to resize"
	_grip.draw.connect(_draw_grip)
	_grip.gui_input.connect(_on_grip)
	var over := Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(over)
	over.add_child(_grip)
	over.resized.connect(func(): _grip.position = over.size - Vector2(22, 22))
	get_parent_control().resized.connect(func(): if visible: _keep_inside())


func _head_btn(on: Control, icon: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(36, 36)
	b.tooltip_text = tip
	UiIcons.apply_button_icon(b, icon, 16.0)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(cb)
	on.add_child(b)
	return b


# ---- Window

func _kept() -> Dictionary:
	var d: Variant = ws.workspace_settings.get("brush_shelf", {})
	return (d as Dictionary).duplicate() if d is Dictionary else {}


func _keep(with: Dictionary) -> void:
	var d := _kept()
	d.merge(with, true)
	ws.workspace_settings["brush_shelf"] = d
	ws._save_aids_later()


func open() -> void:
	var area := get_parent_control().size
	var d := _kept()
	visible = true
	move_to_front()
	_take_size(Vector2(float(d.get("w", 356.0)), float(d.get("h", 420.0))))
	sync()
	position = Vector2(float(d["x"]), float(d["y"])) if d.has("x") and d.has("y") else Vector2(area.x - size.x - 14.0, minf(86.0, maxf(8.0, area.y - size.y - 8.0)))
	_keep_inside()
	_keep({"open": true})


func close() -> void:
	visible = false
	_into = ""
	_keep({"open": false})
	closed.emit()


func _take_size(to: Vector2) -> void:
	var most := (get_parent_control().size - Vector2(12, 12)).max(LEAST)
	custom_minimum_size = to.clamp(LEAST, most)
	reset_size()


func _keep_inside() -> void:
	var area := get_parent_control().size
	if size.x > area.x - 12.0 or size.y > area.y - 12.0:
		_take_size(size)
	position = position.clamp(Vector2(6, 6), (area - size - Vector2(6, 6)).max(Vector2(6, 6)))


func _on_head(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			move_to_front()
			_drag = get_global_mouse_position() - global_position
		elif _drag != Vector2.INF:
			_drag = Vector2.INF
			_keep({"x": position.x, "y": position.y})
	elif ev is InputEventMouseMotion and _drag != Vector2.INF:
		global_position = get_global_mouse_position() - _drag
		_keep_inside()


func _draw_grip() -> void:
	var c := Color(_pal().get("text", Color.WHITE), 0.75 if _pull != Vector2.INF else 0.4)
	for i in 3:
		var d := 4.0 + i * 4.5
		var at := _grip.size - Vector2(6, 6)
		_grip.draw_line(at - Vector2(d, 0), at - Vector2(0, d), c, 1.6, true)


func _on_grip(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_grip.accept_event()
		if ev.pressed:
			_pull = get_global_mouse_position()
			_pull_from = size
		elif _pull != Vector2.INF:
			_pull = Vector2.INF
			_keep({"w": size.x, "h": size.y})
			sync()
		_grip.queue_redraw()
	elif ev is InputEventMouseMotion and _pull != Vector2.INF:
		_grip.accept_event()
		_take_size((_pull_from + get_global_mouse_position() - _pull).min(get_parent_control().size - position - Vector2(6, 6)))
		if _cols_now() != _cols:
			sync()


func _pal() -> Dictionary:
	return ws._get_active_theme_def()


# ---- Tags. The user's own are kept as [{id, name, pens}] with pens as "s:Pencil" for a ready-made one
# and "o:id" for one of their own.

func _own_tags() -> Array:
	var t: Variant = ws.workspace_settings.get("pen_tags", [])
	return (t as Array).filter(func(e: Variant) -> bool: return e is Dictionary and e.get("pens") is Array and e.has("id")) if t is Array else []


func _own_tag(id: String) -> Dictionary:
	for t: Dictionary in _own_tags():
		if "#" + str(t["id"]) == id:
			return t
	return {}


func _put_tags(list: Array) -> void:
	ws.workspace_settings["pen_tags"] = list
	ws._save_aids_later()
	_shown = []
	sync()


func _new_tag(name: String, pens: Array) -> String:
	var id := "%x%x" % [int(Time.get_unix_time_from_system()), randi() % 4096]
	_put_tags(_own_tags() + [{"id": id, "name": name, "pens": pens}])
	return "#" + id


func _change_pens(tag: String, how: Callable) -> void:
	var list := _own_tags().duplicate(true)
	for t: Dictionary in list:
		if "#" + str(t["id"]) == tag:
			t["pens"] = how.call(t["pens"])
	_put_tags(list)


func _tag_name(tag: String) -> String:
	if tag == "All":
		return "All"
	if tag == "Untagged":
		return "All Untagged"
	if tag.begins_with("#"):
		return str(_own_tag(tag).get("name", "Tag"))
	return "My Pens" if tag == "Mine" else tag


func _own_pens() -> Array:
	return ws._get_tool_presets().filter(func(p: Variant) -> bool: return p is Dictionary and p.get("tool_kind", "") == "pen" and p.get("settings") is Dictionary)


func _loved() -> Array:
	return ws.workspace_settings.get("loved_pens", [])


# All tags there are something in. "All" & "All Untagged" first, then the user's own ones.
func _tags() -> Array:
	var out: Array = ["All", "Untagged"]
	for t: Dictionary in _own_tags():
		out.append("#" + str(t["id"]))
	if not _loved().is_empty():
		out.append("Favorites")
	if not (ws.workspace_settings.get("recent_pens", []) as Array).is_empty():
		out.append("Recent")
	if not _own_pens().is_empty():
		out.append("Mine")
	return out + PenDynamics.STYLE_CATS


func _is_untagged(key: String) -> bool:
	for t: Dictionary in _own_tags():
		if (t.get("pens", []) as Array).has(key):
			return false
	var added_map: Variant = ws.workspace_settings.get("cat_tag_added", {})
	if added_map is Dictionary:
		for cn: Variant in (added_map as Dictionary):
			var alist: Variant = (added_map as Dictionary)[cn]
			if alist is Array and (alist as Array).has(key):
				return false
	if key.begins_with("s:"):
		var sname := key.substr(2)
		var rem_map: Variant = ws.workspace_settings.get("cat_tag_removed", {})
		var rem_dict: Dictionary = rem_map if rem_map is Dictionary else {}
		for st: Dictionary in PenDynamics.STYLES:
			if str(st.get("name", "")) == sname:
				var c1 := str(st.get("cat", ""))
				if c1 != "":
					var r1: Variant = rem_dict.get(c1, [])
					if not (r1 is Array and (r1 as Array).has(key)):
						return false
				var c2 := str(st.get("also", ""))
				if c2 != "":
					var r2: Variant = rem_dict.get(c2, [])
					if not (r2 is Array and (r2 as Array).has(key)):
						return false
				break
	return true


# The brushes with a tag, as [key, name, settings, what it is for].
func _brushes(tag: String) -> Array:
	var keys: Array = []
	if tag == "All":
		for p: Dictionary in _own_pens():
			keys.append("o:" + str(p.get("id", "")))
		for st: Dictionary in PenDynamics.STYLES:
			keys.append("s:" + str(st["name"]))
	elif tag == "Untagged":
		for p: Dictionary in _own_pens():
			var ok := "o:" + str(p.get("id", ""))
			if _is_untagged(ok):
				keys.append(ok)
		for st: Dictionary in PenDynamics.STYLES:
			var sk := "s:" + str(st["name"])
			if _is_untagged(sk):
				keys.append(sk)
	elif tag.begins_with("#"):
		keys = _own_tag(tag).get("pens", [])
	elif tag == "Mine":
		keys = _own_pens().map(func(p: Dictionary) -> String: return "o:" + str(p.get("id", "")))
	elif tag == "Favorites" or tag == "Recent":
		keys = (ws.workspace_settings.get("loved_pens" if tag == "Favorites" else "recent_pens", []) as Array).map(func(n: Variant) -> String: return "s:" + str(n))
	else:
		var removed_map: Variant = ws.workspace_settings.get("cat_tag_removed", {})
		var removed: Array = (removed_map as Dictionary).get(tag, []) if removed_map is Dictionary else []
		for st: Dictionary in PenDynamics.STYLES:
			if st["cat"] == tag or st.get("also", "") == tag:
				var sk := "s:" + str(st["name"])
				if not removed.has(sk):
					keys.append(sk)
		var added_map: Variant = ws.workspace_settings.get("cat_tag_added", {})
		var added: Array = (added_map as Dictionary).get(tag, []) if added_map is Dictionary else []
		for ak: Variant in added:
			var aks := str(ak)
			if not keys.has(aks):
				keys.append(aks)
	var by_name := {}
	for i in PenDynamics.STYLES.size():
		by_name["s:" + str(PenDynamics.STYLES[i]["name"])] = PenDynamics.STYLES[i]
	for p: Dictionary in _own_pens():
		by_name["o:" + str(p.get("id", ""))] = p
	var overrides_var: Variant = ws.workspace_settings.get("style_overrides", {})
	var overrides: Dictionary = overrides_var if overrides_var is Dictionary else {}
	var out: Array = []
	for k: Variant in keys:
		var ks := str(k)
		var e: Variant = by_name.get(ks)
		# One that was deleted meanwhile is just not there anymore.
		if e is Dictionary:
			var dname: String = ws._pen_display_name(ks)
			var st_dict: Dictionary = e if ks.begins_with("s:") else e["settings"]
			if ks.begins_with("s:") and overrides.has(ks) and overrides[ks] is Dictionary:
				st_dict = st_dict.merged(overrides[ks] as Dictionary, true)
			out.append([ks, dname, st_dict, str(e.get("tip", ""))])
	return out


# ---- Contents

func _cols_now() -> int:
	return maxi(1, floori((_room() + GAP) / (TILE.x + GAP)))


func _room() -> float:
	return maxf(custom_minimum_size.x - 36.0, 80.0)


## Brings everything up to date. Cheap when nothing changed.
func sync() -> void:
	if not visible:
		return
	if _tag.begins_with("#") and _own_tag(_tag).is_empty():
		_tag = "Writing"
	if _into != "" and _own_tag(_into).is_empty():
		_into = ""
	var c: InkCanvas = ws.get_active_canvas()
	if c == null:
		return
	var pal := _pal()
	var list := _brushes(_tag)
	var dirty_keys: Array = ws._dirty_pen_edits.keys()
	var now := [_tag, _into, list.map(func(e: Array) -> String: return e[0] + e[1]), dirty_keys, _cols_now(), int(_room() / 8.0), c.dark_mode, pal.hash(), UiIcons.current_icon_set]
	if now != _shown:
		var tag_was: Variant = _shown[0] if not _shown.is_empty() else null
		_shown = now
		var at := _scroll.scroll_vertical if tag_was == _tag or tag_was == null else 0
		_build(list, c, pal)
		_scroll.set_deferred("scroll_vertical", at)
		# Fewer columns may have been in the way of a smaller window before.
		reset_size()
	_mark()


func _build(list: Array, c: InkCanvas, pal: Dictionary) -> void:
	add_theme_stylebox_override("panel", ws._make_hud_style(12, 10, 10))
	ws._style_lazy_popup(self)
	_pick_tag.text = _tag_name(_tag)
	UiIcons.apply_button_icon(_pick_tag, "chevron_down", 14.0, _pick_tag.text)
	_btn_add.visible = _tag.begins_with("#") and _into == ""
	_pick_row.visible = _into != ""
	_pick_label.text = "Tap brushes to add them to %s." % _tag_name(_into) if _into != "" else ""
	for ch in _list.get_children():
		_list.remove_child(ch)
		ch.queue_free()
	_tiles.clear()
	_cols = _cols_now()
	if list.is_empty():
		_empty()
		return
	# The pen window knows how to make a sample of any brush.
	ws._ensure_tool_popup()
	ws._feed_tool_panel(c)
	var g := GridContainer.new()
	g.columns = _cols
	g.add_theme_constant_override("h_separation", int(GAP))
	g.add_theme_constant_override("v_separation", int(GAP))
	_list.add_child(g)
	var w := floorf((_room() - GAP * (_cols - 1)) / _cols)
	var sheet := InkSheet.new()
	sheet.cell = Vector2(104.0, TILE.y - 26.0)
	g.add_child(sheet)
	var paper: Color = ws.tool_popup.paper
	for e: Array in list:
		var b := _tile(e, w, paper, pal)
		var p: Dictionary = ws.tool_popup._pen_preset(e[2], sheet.cell.x)
		var ckey := "p:%d:%d:%d:%d:%s" % [int(sheet.cell.x), int(sheet.cell.y), 1 if c.dark_mode else 0, paper.to_rgba32(), str(hash(p))]
		var ink := sheet.add(PP.draw_sample.bind(p, c.dark_mode, paper), PP.prepare.bind(sheet.cell, p, c.dark_mode), ckey)
		ink.set_anchors_preset(Control.PRESET_FULL_RECT)
		ink.offset_left = 6.0
		ink.offset_right = -6.0
		ink.offset_top = 4.0
		ink.offset_bottom = -22.0
		b.add_child(ink)
		g.add_child(b)
		_tiles.append([b, e[0]])
	sheet.start(get_viewport())


func _tile(e: Array, w: float, paper: Color, pal: Dictionary) -> Button:
	var txt: Color = pal.get("text", Color.WHITE)
	var acc := Color(pal.get("accent", Color(0.42, 0.68, 1.0)), 1.0)
	var rad := int(pal.get("btn_radius", 6))
	var key: String = e[0]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, TILE.y)
	b.tooltip_text = e[3]
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.draw.connect(func():
		var on: bool = b.get_meta("on", false)
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		sb.bg_color = paper
		sb.set_corner_radius_all(rad)
		if int(pal.get("border_w", 1)) > 1:
			sb.border_color = Color(pal["border"], 0.9)
			sb.set_border_width_all(1)
		var pr := Rect2(2, 2, b.size.x - 4, b.size.y - 20)
		b.draw_style_box(sb, pr)
		if on or b.is_hovered():
			var ring := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			ring.draw_center = false
			ring.border_color = acc if on else Color(acc, 0.4)
			ring.set_border_width_all(2)
			ring.set_corner_radius_all(rad + 2)
			b.draw_style_box(ring, pr.grow(2.0))
		if bool(b.get_meta("dirty", false)):
			var dc := Vector2(pr.end.x - 8.0, pr.position.y + 8.0)
			b.draw_circle(dc, 5.0, Color(acc, 0.22), true, -1.0, true)
			b.draw_circle(dc, 3.0, acc, true, -1.0, true)
		var f := b.get_theme_font("font", "Label")
		var tw := f.get_string_size(e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, UiIcons.whole_text(12)).x
		b.draw_string(f, Vector2(maxf(0.0, (b.size.x - tw) * 0.5), b.size.y - 4.0), e[1], HORIZONTAL_ALIGNMENT_LEFT, b.size.x, UiIcons.whole_text(12), acc if on else Color(txt, 0.85))
	)
	if _into != "":
		var tick := UiIcons.make_icon_rect("check", 14.0)
		tick.name = "Tick"
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tick.position = Vector2(w - 22.0, 6.0)
		tick.z_index = 1
		b.add_child(tick)
	b.pressed.connect(func():
		if _into != "":
			_change_pens(_into, func(pens: Array) -> Array: return pens.filter(func(k: Variant) -> bool: return str(k) != key) if pens.has(key) else pens + [key])
		elif _in_use() == key:
			_brush_menu(key, str(e[1]), b)
		else:
			_use(key)
	)
	ToolBox.hold(b, func(): if _into == "": _brush_menu(key, str(e[1]), b))
	return b


func _empty() -> void:
	var l := Label.new()
	l.text = "No brushes yet."
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(l)
	if _tag.begins_with("#"):
		var b := Button.new()
		b.text = "Add Brushes"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 40
		b.pressed.connect(func(): _start_picking(_tag))
		_list.add_child(b)


# Which brush is in use, or while choosing, which ones are in.
func _mark() -> void:
	var on: Array = []
	if _into != "":
		on = _own_tag(_into).get("pens", [])
	else:
		on = [_in_use()]
	for e: Array in _tiles:
		var b: Button = e[0]
		if not is_instance_valid(b):
			continue
		var is_on := on.has(e[1])
		var is_dirty: bool = ws._dirty_pen_edits.has(str(e[1]))
		var changed := false
		if not b.has_meta("on") or bool(b.get_meta("on", false)) != is_on:
			b.set_meta("on", is_on)
			changed = true
			if b.has_node("Tick"):
				(b.get_node("Tick") as Control).visible = is_on
		if bool(b.get_meta("dirty", false)) != is_dirty:
			b.set_meta("dirty", is_dirty)
			changed = true
		if changed:
			b.queue_redraw()


func _in_use() -> String:
	var c: InkCanvas = ws.get_active_canvas()
	if c.current_tool != InkCanvas.Tool.PEN:
		return ""
	if ws._active_tool_preset_id != "":
		return "o:" + str(ws._active_tool_preset_id)
	var panel: Control = ws.tool_popup
	if panel != null and panel._origin_own != "":
		return "o:" + str(panel._origin_own)
	var i := PenDynamics.style_of(c)
	if i >= 0:
		return "s:" + str(PenDynamics.STYLES[i]["name"])
	if panel == null:
		return ""
	# Changed a little since.
	return "s:" + str(panel._origin_name) if panel._origin_name != "" else ""


# ---- What can be done

func _use(key: String) -> void:
	ws._activate_pen_key(key)
	ws._sync_tool_panel()
	sync()


func _sheet(from: Control, items: Array, title := "") -> PanelContainer:
	return PopupSheet.open(get_parent_control(), from.get_global_rect(), _pal(), items, [], "", title)


func _choose_tag() -> void:
	var items: Array = [["+", "plus", "New Tag"], []]
	var tags := _tags()
	for i in tags.size():
		var t: String = tags[i]
		if t == PenDynamics.STYLE_CATS[0] and i > 0:
			items.append([])
		items.append([t, "check" if t == _tag else ("tag" if t.begins_with("#") else {"All": "grid_large", "Untagged": "tag", "Favorites": "star", "Recent": "clock", "Mine": "pen"}.get(t, "blank")), _tag_name(t)])
	_sheet(_pick_tag, items).chosen.connect(func(t: String):
		if t == "+":
			_ask_name("Name of the tag", "", func(n: String): _start_picking(_new_tag(n, [])))
		elif _into != "":
			# Still choosing, just from another tag.
			_tag = t
			sync()
		else:
			_open_tag(t)
	)


func _open_tag(tag: String) -> void:
	_into = ""
	_tag = tag
	_keep({"tag": tag})
	sync()


func _start_picking(tag: String) -> void:
	_into = tag
	if _tag == tag or _tag.begins_with("#"):
		_tag = PenDynamics.STYLE_CATS[0]
	sync()


func _menu(from: Control) -> void:
	var items: Array = []
	if _tag.begins_with("#"):
		items = [["add", "plus", "Add Brushes"], ["rename", "text", "Rename Tag"], ["copy", "copy", "Copy Tag"], [], ["!delete", "trash", "Delete Tag"]]
	else:
		items = [["new", "plus", "New Tag"], ["copy", "copy", "Copy to a New Tag"]]
	items += [[], ["edit", "pen", "Pen Settings"]]
	_sheet(from.get_child(3), items, _tag_name(_tag)).chosen.connect(func(a: String):
		match a:
			"add": _start_picking(_tag)
			"new": _ask_name("Name of the tag", "", func(n: String): _start_picking(_new_tag(n, [])))
			"copy": _ask_name("Name of the tag", "My " + _tag_name(_tag).trim_prefix("My "), func(n: String): _open_tag(_new_tag(n, _brushes(_tag).map(func(e: Array) -> String: return e[0]))))
			"rename": _ask_name("Name of the tag", _tag_name(_tag), func(n: String):
				var list := _own_tags().duplicate(true)
				for t: Dictionary in list:
					if "#" + str(t["id"]) == _tag:
						t["name"] = n
				_put_tags(list)
			)
			"delete":
				# The brushes themselves stay.
				var gone := _tag
				_tag = PenDynamics.STYLE_CATS[0]
				_put_tags(_own_tags().filter(func(t: Dictionary) -> bool: return "#" + str(t["id"]) != gone))
				_keep({"tag": _tag})
			"edit": _show_settings()
	)


func _show_settings() -> void:
	var c: InkCanvas = ws.get_active_canvas()
	if c != null:
		if c.current_tool != InkCanvas.Tool.PEN:
			c._set_tool(InkCanvas.Tool.PEN)
		ws._toggle_tool_popup(InkCanvas.Tool.PEN, ws.btn_pen)


func _brush_menu(key: String, name: String, from: Control) -> void:
	var items: Array = [["rename", "text", "Rename"], []]
	for t: Dictionary in _own_tags():
		if "#" + str(t["id"]) != _tag:
			items.append(["#" + str(t["id"]), "check" if (t["pens"] as Array).has(key) else "tag", str(t["name"])])
	items.append(["new", "plus", "New Tag"])
	if key.begins_with("s:"):
		items += [[], ["love", "star", "Remove Favorite" if _loved().has(key.substr(2)) else "Add to Favorites"]]
	if _tag.begins_with("#"):
		items += [[], ["front", "arrow_up", "Move to Front"], ["out", "close", "Remove from " + _tag_name(_tag)]]
	elif _tag != "All" and _tag != "Untagged" and _tag != "Mine":
		items += [[], ["out", "close", "Remove from " + _tag_name(_tag)]]
	_sheet(from, items, name).chosen.connect(func(a: String):
		match a:
			"rename": _ask_name("Pen name", name, func(n: String):
				ws._rename_pen(key, n)
				_shown = []
				sync()
			)
			"new": _ask_name("Name of the tag", "", func(n: String): _new_tag(n, [key]))
			"love": ws._on_tool_panel_action("love_pen:" + key.substr(2))
			"front": _change_pens(_tag, func(pens: Array) -> Array: return [key] + pens.filter(func(k: Variant) -> bool: return str(k) != key))
			"out":
				ws._pen_tag_remove(key, _tag)
				_shown = []
			_: _change_pens(a, func(pens: Array) -> Array: return pens.filter(func(k: Variant) -> bool: return str(k) != key) if pens.has(key) else pens + [key])
		sync()
	)


func _ask_name(hint: String, text: String, done: Callable) -> void:
	_name_for = done
	_name_row.visible = true
	_name.placeholder_text = hint
	_name.text = text
	_name.grab_focus()
	_name.select_all()


func _take_name() -> void:
	_name_row.visible = false
	var t := _name.text.strip_edges()
	if t != "" and _name_for.is_valid():
		_name_for.call(t)

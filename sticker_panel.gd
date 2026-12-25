extends PanelContainer
## The sticker drawer. Packs on the left, their stickers on the right. Tap to use one, drag it
## onto the page, hold it for more. Pinned, it stays open while writing.

signal close_requested
signal use_requested(st: Dictionary)
signal drop_requested(st: Dictionary, global_pos: Vector2)
signal save_requested
signal import_requested
signal export_requested(pack: String, list: Array)
signal place_mode_changed(mode: String)
signal message(text: String, action: String, cb: Callable)

const Motion := preload("res://motion.gd")
const TouchScroll := preload("res://touch_scroll.gd")
const PopupSheet := preload("res://popup_sheet.gd")
const StickerLibrary := preload("res://sticker_library.gd")
const TILE := 78.0
const COLS := 4
const RECENT := "Recent"
const FAV := "Favorites"

var pal: Dictionary = {}
var paper := Color(0.98, 0.97, 0.94)
var pinned := false
var place_mode := "once"                 # "middle", "once" where tapped, "many" times
var armed_id := ""
var can_save := false
var draw_thumb := Callable()             # (sticker) -> Image, for stickers made of ink
var mark := Callable()

var _title: Label
var _btn_pin: Button
var _search: LineEdit
var _packs: VBoxContainer
var _packs_scroll: ScrollContainer
var _scroll: ScrollContainer
var _touch: Node
var _grid: GridContainer
var _head: Label
var _btn_pack: Button
var _empty: Label
var _btn_save: Button
var _mode_btns: Array[Button] = []
var _name_row: HBoxContainer
var _name: LineEdit
var _name_done := Callable()
var _own: Array[Dictionary] = []
var _meta: Dictionary = {}
var _pack := ""
var _query := ""
var _drag_at := Vector2.INF
var _hold: Timer
var _press: Control = null
var _press_at := Vector2.ZERO
var _held := false
var _ghost: TextureRect
var _thumb_jobs: Array = []

static var _tex: Dictionary = {}         # sticker id -> Texture2D
static var _premult: CanvasItemMaterial


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var head := HBoxContainer.new()
	head.mouse_default_cursor_shape = Control.CURSOR_MOVE
	head.add_theme_constant_override("separation", 2)
	head.gui_input.connect(_on_head_input)
	v.add_child(head)
	_title = Label.new()
	_title.text = "Stickers"
	_title.add_theme_font_size_override("font_size", 17)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_title)
	_search = LineEdit.new()
	_search.placeholder_text = "Search"
	_search.clear_button_enabled = true
	_search.custom_minimum_size = Vector2(120, 36)
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.add_theme_font_size_override("font_size", 14)
	_search.text_changed.connect(func(t: String):
		_query = t.strip_edges().to_lower()
		_fill_grid()
	)
	var sm := MarginContainer.new()
	sm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sm.add_theme_constant_override("margin_left", 12)
	sm.add_theme_constant_override("margin_right", 6)
	sm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sm.add_child(_search)
	head.add_child(sm)
	_btn_pin = _icon_btn(head, "pin", "Keep open while writing", func(): set_pinned(not pinned))
	_icon_btn(head, "close", "Close", func(): close_requested.emit())

	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 10)
	v.add_child(mid)
	_packs_scroll = ScrollContainer.new()
	_packs_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_packs_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	mid.add_child(_packs_scroll)
	TouchScroll.attach(_packs_scroll)
	_packs = VBoxContainer.new()
	_packs.add_theme_constant_override("separation", 4)
	_packs_scroll.add_child(_packs)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(right)
	var ph := HBoxContainer.new()
	right.add_child(ph)
	_head = Label.new()
	_head.add_theme_font_size_override("font_size", 14)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head.clip_text = true
	_head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ph.add_child(_head)
	_btn_pack = _icon_btn(ph, "more_horizontal", "Pack", _open_pack_menu)
	_btn_pack.custom_minimum_size = Vector2(38, 30)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(COLS * (TILE + 8.0) + 6.0, 330)
	right.add_child(_scroll)
	_touch = TouchScroll.attach(_scroll, true)
	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(sv)
	_empty = Label.new()
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.custom_minimum_size = Vector2(COLS * (TILE + 8.0) - 8.0, 0)
	_empty.modulate.a = 0.65
	_empty.add_theme_font_size_override("font_size", 14)
	sv.add_child(_empty)
	_grid = GridContainer.new()
	_grid.columns = COLS
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	sv.add_child(_grid)

	_name_row = HBoxContainer.new()
	_name_row.add_theme_constant_override("separation", 6)
	_name_row.visible = false
	v.add_child(_name_row)
	_name = LineEdit.new()
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.custom_minimum_size = Vector2(0, 40)
	_name.max_length = 40
	_name.text_submitted.connect(func(_t: String): _commit_name())
	_name_row.add_child(_name)
	var ok := Button.new()
	ok.text = "OK"
	ok.focus_mode = Control.FOCUS_NONE
	ok.custom_minimum_size = Vector2(64, 40)
	ok.pressed.connect(_commit_name)
	_name_row.add_child(ok)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	v.add_child(foot)
	var ml := Label.new()
	ml.text = "Place"
	ml.add_theme_font_size_override("font_size", 13)
	ml.modulate.a = 0.7
	foot.add_child(ml)
	for e in [["once", "Where I Tap", "Pick a sticker, then tap the spot for it"], ["many", "Several", "Every tap puts down another one"], ["middle", "In the Middle", "Puts it in the middle of the page right away"]]:
		var b := Button.new()
		b.text = e[1]
		b.tooltip_text = e[2]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 38)
		b.add_theme_font_size_override("font_size", 13)
		b.set_meta("mode", e[0])
		b.pressed.connect(func(): set_place_mode(e[0]))
		foot.add_child(b)
		_mode_btns.append(b)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gap)
	_btn_save = Button.new()
	UiIcons.apply_button_icon(_btn_save, "lasso", 16.0, "Save Selection")
	_btn_save.tooltip_text = "Turns what is selected on the page into a sticker"
	_btn_save.focus_mode = Control.FOCUS_NONE
	_btn_save.custom_minimum_size = Vector2(0, 38)
	_btn_save.add_theme_font_size_override("font_size", 13)
	_btn_save.pressed.connect(func(): save_requested.emit())
	foot.add_child(_btn_save)
	var imp := Button.new()
	UiIcons.apply_button_icon(imp, "import_pdf", 16.0, "Import")
	imp.tooltip_text = "SVG, PNG, JPG and WebP pictures, or a whole pack as ZIP or .wastickers"
	imp.focus_mode = Control.FOCUS_NONE
	imp.custom_minimum_size = Vector2(0, 38)
	imp.add_theme_font_size_override("font_size", 13)
	imp.pressed.connect(func(): import_requested.emit())
	foot.add_child(imp)

	_hold = Timer.new()
	_hold.one_shot = true
	_hold.wait_time = 0.35
	_hold.timeout.connect(_on_hold)
	add_child(_hold)
	set_process(false)


func _icon_btn(box: Control, icon: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	UiIcons.apply_button_icon(b, icon, 17.0)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(38, 36)
	b.tooltip_text = tip
	b.pressed.connect(cb)
	box.add_child(b)
	return b


func set_pinned(on: bool) -> void:
	pinned = on
	_btn_pin.flat = not on
	if mark.is_valid():
		mark.call(_btn_pin, on)


func set_place_mode(m: String) -> void:
	place_mode = m
	for b in _mode_btns:
		if mark.is_valid():
			mark.call(b, b.get_meta("mode") == m)
	place_mode_changed.emit(m)


func _on_head_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_drag_at = get_global_mouse_position() - global_position if ev.pressed else Vector2.INF
	elif ev is InputEventMouseMotion and _drag_at != Vector2.INF:
		var to := get_global_mouse_position() - _drag_at
		if not pinned:
			if to.distance_to(global_position) < 8.0:
				return
			set_pinned(true)
		global_position = to
		var area := get_parent_control().size
		position = position.clamp(Vector2(6, 6), (area - size - Vector2(6, 6)).max(Vector2(6, 6)))


# ---------------------------------------------------------------- Contents

func fill(open_pack := "") -> void:
	_own = StemTools.load_user_stamps()
	_meta = StemTools.load_meta()
	var names := pack_names()
	if open_pack != "":
		_pack = open_pack
	elif not names.has(_pack):
		_pack = str(_meta.get("last", ""))
	if not names.has(_pack):
		_pack = StickerLibrary.PACKS[0][0]
	set_place_mode(place_mode)
	_btn_save.disabled = not can_save
	var area := get_parent_control().size if get_parent_control() != null else Vector2(900, 700)
	var cols := clampi(int((area.x - 130.0) / (TILE + 8.0)), 2, COLS + 1)
	_grid.columns = cols
	var h := clampf(area.y - 230.0, 170.0, 360.0)
	_scroll.custom_minimum_size = Vector2(cols * (TILE + 8.0) + 6.0, h)
	_packs_scroll.custom_minimum_size = Vector2(70, h + 36.0)
	_fill_packs(names)
	_fill_grid()
	reset_size()


func pack_names() -> Array[String]:
	var out: Array[String] = []
	if not (_meta["recent"] as Array).is_empty():
		out.append(RECENT)
	if not (_meta["fav"] as Array).is_empty():
		out.append(FAV)
	out.append(StemTools.MY_PACK)
	for p in _meta["packs"]:
		if not out.has(str(p)):
			out.append(str(p))
	for st in _own:
		if not out.has(StemTools.pack_of(st)):
			out.append(StemTools.pack_of(st))
	for p: Array in StickerLibrary.PACKS:
		if not (_meta["hidden"] as Array).has(p[0]):
			out.append(p[0])
	return out


func is_builtin(pack: String) -> bool:
	for p: Array in StickerLibrary.PACKS:
		if p[0] == pack:
			return true
	return false


func _stickers_of(pack: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if pack == RECENT or pack == FAV:
		for id in _meta["recent" if pack == RECENT else "fav"]:
			var st := StemTools.find_sticker(str(id), _own)
			if not st.is_empty():
				out.append(st)
		return out
	if is_builtin(pack):
		return StemTools.library_pack(pack)
	for st in _own:
		if StemTools.pack_of(st) == pack:
			out.append(st)
	if pack == StemTools.MY_PACK:
		out.reverse()     # newest first
	return out


func _fill_packs(names: Array[String]) -> void:
	for c in _packs.get_children():
		_packs.remove_child(c)
		c.queue_free()
	for n in names:
		_packs.add_child(_pack_btn(n))
	var add := _pack_btn("New Pack")
	_packs.add_child(add)


func _pack_btn(n: String) -> Control:
	var b := Control.new()
	b.custom_minimum_size = Vector2(66, 62)
	b.tooltip_text = n
	b.set_meta("pack", n)
	var first := _stickers_of(n) if n != "New Pack" else ([] as Array[Dictionary])
	var icon := ""
	match n:
		"New Pack": icon = "plus"
		RECENT: icon = "clock"
		FAV: icon = "star"
		_:
			if first.is_empty():
				icon = "sticker"
	b.draw.connect(func():
		var txt: Color = pal.get("text", Color.WHITE)
		var on := n == _pack and _query == ""
		if on:
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			preload("res://ui_themes.gd").shape_choice(sb, pal, false)
			sb.set_corner_radius_all(int(pal.get("btn_radius", 6)) + 2 if int(pal.get("btn_radius", 6)) > 0 else 0)
			b.draw_style_box(sb, Rect2(Vector2.ZERO, b.size))
		if icon != "":
			var ic := UiIcons.get_icon(icon, 22.0)
			b.draw_texture(ic, Vector2(33.0 - ic.get_width() * 0.5, 9).round())
		var f := b.get_theme_font("font", "Label")
		var t := TextLine.new()
		t.add_string("Mine" if n == StemTools.MY_PACK else n, f, 11)
		t.width = 62.0
		t.alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t.draw(b.get_canvas_item(), Vector2(2, 42), Color(txt, 1.0 if on else 0.75))
	)
	if icon == "":
		var tr := _picture(first[0])
		tr.position = Vector2(17, 5)
		tr.size = Vector2(32, 34)
		b.add_child(tr)
	b.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and Rect2(Vector2.ZERO, b.size).has_point(ev.position) and not _packs_scroll.get_node("TouchScroll").is_scrolling():
			if n == "New Pack":
				_ask_name("Name of the new pack", "", _new_pack)
				return
			_query = ""
			_search.text = ""
			_pack = n
			_meta["last"] = n
			StemTools.save_meta(_meta)
			_fill_grid()
			Motion.fade_in(_grid, Motion.QUICK, 0.3)
	)
	return b


func _fill_grid() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	var list: Array[Dictionary] = []
	if _query != "":
		for n in pack_names():
			if n in [RECENT, FAV]:
				continue
			for st in _stickers_of(n):
				if str(st.get("name", "")).to_lower().contains(_query) or n.to_lower().contains(_query):
					list.append(st)
		_head.text = "Results"
	else:
		list = _stickers_of(_pack)
		_head.text = _pack
	for st in list:
		_grid.add_child(_tile(st))
	_grid.visible = not list.is_empty()
	_btn_pack.visible = _query == "" and _pack != FAV
	_empty.visible = list.is_empty()
	if _query != "":
		_empty.text = "Nothing found."
	elif _pack == StemTools.MY_PACK:
		_empty.text = "Select anything on the page with the lasso, ink, shapes, text or pictures, and tap Save Selection to use it again.\n\nImport adds your own pictures and packs."
	else:
		_empty.text = "This pack is empty. Hold a sticker of yours to move it here, or tap Import."
	_scroll.scroll_vertical = 0
	for c in _packs.get_children():
		c.queue_redraw()


func _picture(st: Dictionary) -> TextureRect:
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if str(st.get("kind", "vector")) != "svg":
		tr.material = premult()
	var id := str(st.get("id", ""))
	if _tex.has(id):
		tr.texture = _tex[id]
	else:
		_thumb_jobs.append([st, tr])
		set_process(true)
	return tr


# Rendered on a transparent background, these pictures hold premultiplied colors.
static func premult() -> CanvasItemMaterial:
	if _premult == null:
		_premult = CanvasItemMaterial.new()
		_premult.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	return _premult


# A few pictures per frame, so opening a big pack never stalls.
func _process(_dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	while not _thumb_jobs.is_empty() and Time.get_ticks_usec() - t0 < 7000:
		var j: Array = _thumb_jobs.pop_front()
		if is_instance_valid(j[1]):
			_load_thumb(j[0], j[1])
	if _thumb_jobs.is_empty():
		set_process(false)


func _load_thumb(st: Dictionary, tr: TextureRect) -> void:
	var id := str(st.get("id", ""))
	if not _tex.has(id):
		var img: Image = null
		if str(st.get("kind", "")) == "svg":
			img = StemTools.render_svg(st, 176)
		else:
			var path := StemTools.thumb_path(st)
			img = Image.load_from_file(ProjectSettings.globalize_path(path)) if FileAccess.file_exists(path) else null
			if img == null or img.is_empty():
				if str(st.get("kind", "")) == "image":
					img = StemTools.load_stamp_image(st)
					if img != null:
						var m := maxi(img.get_width(), img.get_height())
						if m > 176:
							img.resize(maxi(1, img.get_width() * 176 / m), maxi(1, img.get_height() * 176 / m), Image.INTERPOLATE_LANCZOS)
						img.convert(Image.FORMAT_RGBA8)
						img.premultiply_alpha()
				elif draw_thumb.is_valid():
					img = await draw_thumb.call(st)
				if img != null and not img.is_empty():
					DirAccess.make_dir_recursive_absolute(StemTools.STAMP_IMAGES_DIR)
					img.save_png(path)
		if img == null or img.is_empty():
			return
		img.generate_mipmaps()
		_tex[id] = ImageTexture.create_from_image(img)
	if is_instance_valid(tr):
		tr.texture = _tex[id]


static func texture_of(id: String) -> Texture2D:
	return _tex.get(id)


# ---------------------------------------------------------------- Tiles

func _tile(st: Dictionary) -> Control:
	var t := Control.new()
	t.custom_minimum_size = Vector2(TILE, TILE)
	t.tooltip_text = str(st.get("name", ""))
	t.set_meta("st", st)
	var id := str(st.get("id", ""))
	t.draw.connect(func():
		var acc := Color(pal.get("accent", Color(0.42, 0.68, 1.0)), 1.0)
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		sb.bg_color = paper if t != _press else paper.lerp(acc, 0.25)
		sb.set_corner_radius_all(int(pal.get("btn_radius", 6)) + 2 if int(pal.get("btn_radius", 6)) > 0 else 0)
		if place_mode != "middle" and armed_id == id:
			sb.border_color = acc
			sb.set_border_width_all(3)
		t.draw_style_box(sb, Rect2(Vector2.ZERO, t.size))
	)
	var tr := _picture(st)
	tr.position = Vector2(7, 7)
	tr.size = Vector2(TILE - 14.0, TILE - 14.0)
	t.add_child(tr)
	if (_meta["fav"] as Array).has(id) and _pack != FAV:
		var s := TextureRect.new()
		s.texture = UiIcons.get_icon("star", 12.0)
		s.modulate = Color(0.95, 0.7, 0.1) if not UiIcons.light_ui_mode else Color(4.0, 2.6, 0.4)
		s.position = Vector2(TILE - 17.0, 4)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add_child(s)
	t.gui_input.connect(_on_tile_input.bind(t))
	return t


func _on_tile_input(ev: InputEvent, t: Control) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_press = t
			_held = false
			_press_at = t.global_position + ev.position
			_touch.track_begin(_press_at)
			_hold.start()
			t.queue_redraw()
		else:
			_release(t, t.global_position + ev.position)
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
		_open_menu(t, Rect2(t.global_position + ev.position, Vector2.ZERO))
	elif ev is InputEventMouseMotion and _press == t:
		_move(t, t.global_position + ev.position)


func _on_hold() -> void:
	if _press == null or _touch.is_scrolling() or _ghost != null:
		return
	_held = true
	Motion.buzz(12)
	Motion.press(_press, true)


func _move(t: Control, g: Vector2) -> void:
	if _ghost != null:
		_ghost.global_position = g - _ghost.size * 0.5
		return
	if _touch.is_scrolling():
		_touch.track(g)
		return
	var d := g - _press_at
	if d.length() < 9.0:
		return
	_hold.stop()
	# Sideways, out of the window, or after holding: it comes along. Up and down scrolls.
	if _held or absf(d.x) > absf(d.y) * 1.3 or not get_global_rect().has_point(g):
		_ghost = TextureRect.new()
		_ghost.texture = _tex.get(str((t.get_meta("st") as Dictionary).get("id", "")))
		_ghost.material = (t.get_child(0) as TextureRect).material
		_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_ghost.size = Vector2(120, 120)
		_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ghost.top_level = true
		_ghost.z_index = 200
		get_parent_control().add_child(_ghost)
		_ghost.global_position = g - _ghost.size * 0.5
		if not pinned:
			modulate.a = 0.25
		return
	_touch.track(g)


func _release(t: Control, g: Vector2) -> void:
	_hold.stop()
	if _press == null:
		return
	_press = null
	t.queue_redraw()
	Motion.press(t, false)
	var st: Dictionary = t.get_meta("st")
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
		modulate.a = 1.0
		if not get_global_rect().has_point(g) and get_parent_control().get_global_rect().has_point(g):
			_remember(st)
			drop_requested.emit(st, g)
		return
	if _touch.is_scrolling():
		_touch.release()
		return
	if _held:
		_open_menu(t, Rect2(_press_at, Vector2.ZERO))
	elif Rect2(t.global_position, t.size).has_point(g):
		_remember(st)
		armed_id = str(st.get("id", ""))
		use_requested.emit(st)
		for c in _grid.get_children():
			c.queue_redraw()


func _remember(st: Dictionary) -> void:
	var r: Array = _meta["recent"]
	var id := str(st.get("id", ""))
	r.erase(id)
	r.push_front(id)
	while r.size() > 24:
		r.pop_back()
	StemTools.save_meta(_meta)


# ---------------------------------------------------------------- Menus

func _open_menu(t: Control, anchor: Rect2) -> void:
	var st: Dictionary = t.get_meta("st")
	var id := str(st.get("id", ""))
	var fav := (_meta["fav"] as Array).has(id)
	var items: Array = [["fav", "star", "Remove from Favorites" if fav else "Add to Favorites"]]
	if not id.begins_with("lib/"):
		items.append(["rename", "pen", "Rename"])
		items.append(["move", "folder", "Move to Pack..."])
		if str(st.get("kind", "")) == "image" and StemTools.sheet_parts(StemTools.load_stamp_image(st)).size() > 1:
			items.append(["split", "layout_grid", "Split Sheet into Stickers"])
		items.append([])
		items.append(["!del", "trash", "Delete"])
	var s := PopupSheet.open(get_parent_control(), anchor, pal, items, [], "", str(st.get("name", "Sticker")))
	s.chosen.connect(func(a: String):
		match a:
			"fav":
				if fav:
					(_meta["fav"] as Array).erase(id)
				else:
					(_meta["fav"] as Array).append(id)
				StemTools.save_meta(_meta)
				_reload()
			"rename":
				_ask_name("Name", str(st.get("name", "")), func(n: String): _edit_own(id, "name", n))
			"move":
				_open_move_menu(id, anchor)
			"split":
				var n := StemTools.split_sheet(id)
				pass
				_reload()
			"del":
				StemTools.delete_user_stamp(id)
				(_meta["fav"] as Array).erase(id)
				(_meta["recent"] as Array).erase(id)
				StemTools.save_meta(_meta)
				_reload()
	)


func _open_move_menu(id: String, anchor: Rect2) -> void:
	var items: Array = []
	for n in pack_names():
		if not (n in [RECENT, FAV, _pack]) and not is_builtin(n):
			items.append([n, "sticker", n])
	if not items.is_empty():
		items.append([])
	items.append(["\tnew", "plus", "New Pack..."])
	var s := PopupSheet.open(get_parent_control(), anchor, pal, items, [], "", "Move to")
	s.chosen.connect(func(a: String):
		if a == "\tnew":
			_ask_name("Name of the new pack", "", func(n: String): _edit_own(id, "pack", n))
		else:
			_edit_own(id, "pack", a)
	)


func _open_pack_menu() -> void:
	var items: Array = []
	var built := is_builtin(_pack)
	if _pack == RECENT:
		items = [["clear", "close", "Clear Recent"]]
	else:
		if not built and _pack != StemTools.MY_PACK:
			items.append(["rename", "pen", "Rename Pack"])
		if not _stickers_of(_pack).is_empty():
			items.append(["export", "export_pdf", "Export Pack..."])
		if built:
			items.append(["hide", "minus", "Hide This Pack"])
		elif _pack != StemTools.MY_PACK:
			items.append([])
			items.append(["!del", "trash", "Delete Pack and Stickers"])
	if not (_meta["hidden"] as Array).is_empty():
		items.append(["show", "plus", "Show Hidden Packs"])
	if items.is_empty():
		items = [["import~", "import_pdf", "Import..."]]
	var s := PopupSheet.open(get_parent_control(), _btn_pack.get_global_rect(), pal, items, [], "", _pack)
	s.chosen.connect(func(a: String):
		match a:
			"clear":
				(_meta["recent"] as Array).clear()
			"hide":
				(_meta["hidden"] as Array).append(_pack)
			"show":
				(_meta["hidden"] as Array).clear()
			"export":
				export_requested.emit(_pack, _stickers_of(_pack))
				return
			"import":
				import_requested.emit()
				return
			"rename":
				_ask_name("Name of the pack", _pack, _rename_pack)
				return
			"del":
				for st in _stickers_of(_pack):
					StemTools.delete_user_stamp(str(st["id"]))
				(_meta["packs"] as Array).erase(_pack)
		StemTools.save_meta(_meta)
		_reload()
	)


func _reload() -> void:
	StemTools.save_meta(_meta)
	fill()


func _edit_own(id: String, key: String, value: String) -> void:
	var own := StemTools.load_user_stamps()
	for st in own:
		if str(st.get("id", "")) == id:
			st[key] = value
	StemTools.save_user_stamps(own)
	_reload()


func _new_pack(n: String) -> void:
	if not pack_names().has(n):
		(_meta["packs"] as Array).append(n)
		_meta["last"] = n
	StemTools.save_meta(_meta)
	fill(n)


func _rename_pack(n: String) -> void:
	if n == _pack or pack_names().has(n):
		return
	var own := StemTools.load_user_stamps()
	for st in own:
		if StemTools.pack_of(st) == _pack:
			st["pack"] = n
	StemTools.save_user_stamps(own)
	var i := (_meta["packs"] as Array).find(_pack)
	if i >= 0:
		_meta["packs"][i] = n
	StemTools.save_meta(_meta)
	fill(n)


func _ask_name(hint: String, text: String, done: Callable) -> void:
	_name_done = done
	_name_row.visible = true
	_name.placeholder_text = hint
	_name.text = text
	_name.grab_focus()
	_name.select_all()


func _commit_name() -> void:
	_name_row.visible = false
	reset_size()
	var t := _name.text.strip_edges()
	if t != "" and _name_done.is_valid():
		_name_done.call(t)


## The pack new stickers go into: the one that is open, if it is the user's.
func target_pack() -> String:
	return StemTools.MY_PACK if _pack in [RECENT, FAV, ""] or is_builtin(_pack) else _pack

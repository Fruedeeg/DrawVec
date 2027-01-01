extends PanelContainer
## Outline window: the PDF's own table of contents, the note's own outline, and the PDF pages.
## Rows are drawn by one control instead of being built from nodes, so a book with thousands of
## entries opens and scrolls as easily as a short one, and rows can slide while being reordered.

signal close_requested
signal jumped                      # an entry was opened; the owner may close the window
signal pin_changed(on: bool)
signal size_changed(sz: Vector2)   # after resizing by hand
signal text_size_changed(sz: int)
signal page_columns_changed(n: int)
signal export_pages(pages: Array[NoteImage])

const PdfLook := preload("res://pdf_look.gd")
const PdfParts := preload("res://pdf_parts.gd")
const PdfTwins := preload("res://pdf_twins.gd")
const Motion := preload("res://motion.gd")
const TouchScroll := preload("res://touch_scroll.gd")
const PopupSheet := preload("res://popup_sheet.gd")
const PageOrder := preload("res://page_order.gd")
const SwatchRow := preload("res://swatch_row.gd")

const TAB_PDF := "pdf"
const TAB_MINE := "custom"
const TAB_PAGES := "pages"
const INDENT := 18.0
const HOLD_SEC := 0.32
const PAGE_GAP := 12.0

var canvas: InkCanvas
var assist: Control
var pal: Dictionary = {}
var text_size := 13
var pinned := false
var tab := TAB_MINE
var wanted_tab := TAB_PDF            # what the user picked last; shown whenever the note has it

var _title: Label
var _count: Label
var _tabs: HBoxContainer
var _tab_btns: Dictionary = {}
var _btn_find: Button
var _btn_pin: Button
var _btn_more: Button
var _find: LineEdit
var _filter: SwatchRow
var _filter_sig := ""
var _scroll: ScrollContainer
var _touch: Node
var _list: Control
var _empty: VBoxContainer
var _empty_title: Label
var _empty_text: Label
var _footer: HBoxContainer
var _btn_add: Button
var _btn_sel: Button
var _btn_add_style: StyleBoxFlat
var _grips: HBoxContainer
var _rename: LineEdit
var _rename_idx := -1

var _rows: Array[Dictionary] = []  # everything in the list, in order
var _vis: Array[Dictionary] = []   # rows not hidden by a collapsed parent or the filter
var _sig := ""
var _current := -1
var _query := ""
var _filter_color := ""
var _pdf_collapsed: Dictionary = {}   # pdf path -> {row index: true}
var _pdf_key := ""
var _dark_pages: Control
var _thumbs: Dictionary = {}          # handwriting snippets
var _content_h := 0.0
var _animating := false

var _press_row := -1
var _press_zone := ""
var _press_pos := Vector2.ZERO        # global
var _press_touch := false
var _down := false
var _hover := -1
var _hold: Timer
var _drag_from := -1
var _drag_count := 0
var _drag_pos := Vector2.ZERO
var _drag_at := 0                     # index in the list without the block
var _drag_depth := 0
var _moving_window := false
var _move_off := Vector2.ZERO
var _resizing := 0                    # -1 left corner, 1 right corner
var _resize_from := Rect2()
var _resize_mouse := Vector2.ZERO

var page_columns := 0                 # 0: as many as fit
var _pages: Array[NoteImage] = []
var _picked := {}                     # selected pages
var _picking := false
var _page_drag: Array[NoteImage] = [] # pages being moved
var _page_at := -1                    # before which page they would go
var _page_from := {}                  # where pages come from while they slide to their new place
var _page_foot: HBoxContainer
var _pick_foot: HBoxContainer
var _page_tex: Dictionary = {}
var _twin_tex: Dictionary = {}           # the same for dark twins, see pdf_twins.gd
var _page_missing := false
var _page_jobs: Dictionary = {}       # page -> task id
var _page_done: Array = []
var _page_mutex := Mutex.new()
var _page_cols := 2
var _page_cell := Vector2(140, 200)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 0)
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.mouse_default_cursor_shape = Control.CURSOR_MOVE
	head.gui_input.connect(_on_head_input)
	v.add_child(head)
	var names := HBoxContainer.new()
	names.add_theme_constant_override("separation", 8)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(names)
	_title = Label.new()
	_title.text = "Outline"
	_title.add_theme_font_size_override("font_size", 17)
	names.add_child(_title)
	_count = Label.new()
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count.clip_text = true
	_count.add_theme_font_size_override("font_size", 12)
	names.add_child(_count)
	_btn_find = _head_btn(head, "search", "Search", _toggle_find)
	_btn_pin = _head_btn(head, "pin", "Keep open", func(): set_pinned(not pinned))
	_btn_more = _head_btn(head, "more_horizontal", "More", _open_more)
	_head_btn(head, "close", "Close", func(): close_requested.emit())

	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 4)
	v.add_child(_tabs)
	for t in [[TAB_PDF, "Contents"], [TAB_MINE, "My Outline"], [TAB_PAGES, "Pages"]]:
		var b := Button.new()
		b.text = t[1]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 36)
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(func():
			wanted_tab = t[0]
			set_tab(t[0])
		)
		_tabs.add_child(b)
		_tab_btns[t[0]] = b

	_find = LineEdit.new()
	_find.placeholder_text = "Search"
	_find.clear_button_enabled = true
	_find.visible = false
	_find.custom_minimum_size = Vector2(0, 38)
	_find.add_theme_font_size_override("font_size", 15)
	_find.text_changed.connect(func(t: String):
		_query = t.strip_edges().to_lower()
		_layout(false)
	)
	v.add_child(_find)

	_filter = SwatchRow.new()
	_filter.visible = false
	_filter.picked.connect(func(hex: String):
		_filter_color = hex
		_layout(true)
	)
	v.add_child(_filter)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_scroll)
	_touch = TouchScroll.attach(_scroll, true)
	_scroll.get_v_scroll_bar().value_changed.connect(func(_v: float): _on_scrolled())
	_scroll.resized.connect(func(): _layout(false))
	_list = Control.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.mouse_filter = Control.MOUSE_FILTER_PASS   # the wheel still reaches the scroll area
	_list.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_list.draw.connect(_draw_list)
	# On a dark page the small pages are dark as well. They need the shader of the big ones.
	_dark_pages = Control.new()
	_dark_pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark_pages.show_behind_parent = true
	_dark_pages.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dark_pages.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_dark_pages.draw.connect(_draw_dark_pages)
	_list.draw.connect(_dark_pages.queue_redraw)
	_list.add_child(_dark_pages)
	_list.add_to_group("follows_dark_page")
	_list.gui_input.connect(_on_list_input)
	_list.mouse_exited.connect(func(): _set_hover(-1))
	_scroll.add_child(_list)

	_rename = LineEdit.new()
	_rename.visible = false
	_rename.text_submitted.connect(func(_t: String): _finish_rename(true))
	_rename.focus_exited.connect(func(): _finish_rename(true))
	_rename.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			_finish_rename(false)
			accept_event()
	)
	_list.add_child(_rename)

	_empty = VBoxContainer.new()
	_empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_empty.alignment = BoxContainer.ALIGNMENT_CENTER
	_empty.add_theme_constant_override("separation", 6)
	_empty.visible = false
	v.add_child(_empty)
	var ic := TextureRect.new()
	ic.set_meta("_ui_icon_name", "outline")
	ic.set_meta("_ui_icon_size", 34.0)
	ic.texture = UiIcons.get_icon("outline", 34.0)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.modulate.a = 0.45
	_empty.add_child(ic)
	_empty_title = Label.new()
	_empty_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_title.add_theme_font_size_override("font_size", 15)
	_empty.add_child(_empty_title)
	_empty_text = Label.new()
	_empty_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_text.custom_minimum_size.x = 240.0
	_empty_text.add_theme_font_size_override("font_size", 13)
	_empty.add_child(_empty_text)

	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override("separation", 6)
	v.add_child(_footer)
	_btn_add = _foot_btn("plus", "Add This Spot", "Adds what's on screen", _add_here)
	_btn_sel = _foot_btn("lasso", "Add Selection", "Uses the selection as the title", _add_selection)

	_page_foot = HBoxContainer.new()
	_page_foot.add_theme_constant_override("separation", 6)
	v.add_child(_page_foot)
	var add := _foot_btn("plus", "Add Page", "Adds a page after this one", func(): pass, _page_foot)
	add.pressed.connect(func(): _ask_sheet(_current + 1, add.get_global_rect()))
	_foot_btn("check", "Select", "Select pages to move, turn, copy, export or delete them", func(): _set_picking(true), _page_foot)
	var cols := _foot_btn("layout_grid", "", "Columns", func(): pass, _page_foot)
	cols.size_flags_horizontal = Control.SIZE_SHRINK_END
	cols.custom_minimum_size.x = 44
	cols.pressed.connect(func(): _ask_columns(cols.get_global_rect()))
	_pick_foot = HBoxContainer.new()
	_pick_foot.add_theme_constant_override("separation", 4)
	v.add_child(_pick_foot)
	for e: Array in [["select_all", "Select All", "all"], ["copy", "Copy", "copy"], ["rotate_cw", "Turn 90°", "turn"], ["drag_duplicate", "Duplicate", "dup"], ["share", "Export", "export"], ["trash", "Delete", "del"]]:
		_foot_btn(e[0], "", e[1], func(): _pages_do(e[2], _picked_list()), _pick_foot)
	var done := _foot_btn("", "Done", "", func(): _set_picking(false), _pick_foot)
	done.custom_minimum_size.x = 64

	_grips = HBoxContainer.new()
	_grips.custom_minimum_size = Vector2(0, 14)
	v.add_child(_grips)
	for side: int in [-1, 1]:
		var g := Control.new()
		g.custom_minimum_size = Vector2(44, 14)
		g.size_flags_horizontal = Control.SIZE_EXPAND | (Control.SIZE_SHRINK_BEGIN if side < 0 else Control.SIZE_SHRINK_END)
		g.mouse_default_cursor_shape = Control.CURSOR_BDIAGSIZE if side < 0 else Control.CURSOR_FDIAGSIZE
		g.tooltip_text = "Drag to resize"
		g.draw.connect(_draw_grip.bind(g, side))
		g.gui_input.connect(_on_grip_input.bind(side))
		_grips.add_child(g)

	_hold = Timer.new()
	_hold.one_shot = true
	_hold.wait_time = HOLD_SEC
	_hold.timeout.connect(_on_hold)
	add_child(_hold)


func _ready() -> void:
	set_process(false)


func _exit_tree() -> void:
	for id: int in _page_jobs.values():
		WorkerThreadPool.wait_for_task_completion(id)
	_page_jobs.clear()


func _head_btn(parent: Control, icon: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	UiIcons.apply_button_icon(b, icon, 17.0)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(38, 38)
	b.tooltip_text = tip
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _foot_btn(icon: String, text: String, tip: String, cb: Callable, foot: HBoxContainer = null) -> Button:
	var b := Button.new()
	if icon == "":
		b.text = text
		b.add_theme_font_size_override("font_size", 14)
	elif text == "":
		UiIcons.apply_button_icon(b, icon, 17.0)
	else:
		UiIcons.apply_centered(b, icon, 16.0, text, 14)
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 40)
	b.tooltip_text = tip
	b.pressed.connect(cb)
	(foot if foot != null else _footer).add_child(b)
	return b


# ---------------------------------------------------------------- Look

func apply_look(p_pal: Dictionary, p_text_size: int) -> void:
	pal = p_pal
	text_size = p_text_size
	var txt := _txt()
	_count.add_theme_color_override("font_color", Color(txt, 0.5))
	_empty_text.add_theme_color_override("font_color", Color(txt, 0.6))
	_style_tabs()
	_style_pin()
	_filter_sig = ""
	_sig = ""
	refresh()
	for g: Control in _grips.get_children():
		g.queue_redraw()


func _acc() -> Color:
	return Color(pal.get("accent", Color(0.42, 0.68, 1.0)), 1.0)


func _txt() -> Color:
	return pal.get("text", Color(0.94, 0.96, 0.98))


func _box(bg: Color, border := Color.TRANSPARENT, bw := 0) -> StyleBoxFlat:
	var rad := int(pal.get("btn_radius", 6))
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 6, 1.0 if rad > 0 else 0.0)
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	return sb


func _style_tabs() -> void:
	for k: String in _tab_btns:
		var b: Button = _tab_btns[k]
		var on := k == tab
		var sb := _box(Color(_acc(), 0.24) if on else Color(_txt(), 0.05))
		for st in ["normal", "pressed"]:
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_stylebox_override("hover", sb if on else _box(Color(_txt(), 0.1)))
		b.add_theme_color_override("font_color", Color(_txt(), 1.0 if on else 0.65))


func _style_pin() -> void:
	_btn_pin.modulate = Color.WHITE if pinned else Color(1, 1, 1, 0.6)
	_btn_pin.flat = not pinned
	if pinned:
		_btn_pin.add_theme_stylebox_override("normal", _box(Color(_acc(), 0.28)))
	else:
		_btn_pin.remove_theme_stylebox_override("normal")
	_btn_pin.tooltip_text = "Unpin" if pinned else "Keep open"


func set_pinned(on: bool) -> void:
	if pinned == on:
		return
	pinned = on
	_style_pin()
	pin_changed.emit(on)


func _draw_grip(g: Control, side: int) -> void:
	for k in 3:
		var d := 3.0 + k * 4.0
		var x := 1.0 if side < 0 else g.size.x - 1.0
		g.draw_line(Vector2(x, g.size.y - d), Vector2(x - side * d, g.size.y), Color(_txt(), 0.4), 1.4, true)


# ---------------------------------------------------------------- Data

func set_canvas(c: InkCanvas) -> void:
	if c != canvas:
		canvas = c
		_finish_rename(false)
		_cancel_drag()
		_filter_color = ""
		_page_tex.clear()
		_twin_tex.clear()
		_page_from.clear()
		_set_picking(false)
		_sig = ""
		_scroll.scroll_vertical = 0
		tab = wanted_tab
		if tab == TAB_PDF and not c.custom_outline.is_empty() and c.get_pdf_outline().is_empty():
			tab = TAB_MINE
		_style_tabs()
	refresh()


func set_tab(t: String) -> void:
	if t == tab:
		return
	_finish_rename(true)
	_set_picking(false)
	tab = t
	_style_tabs()
	_sig = ""
	_scroll.scroll_vertical = 0
	refresh()
	reveal_current()
	Motion.fade_in(_scroll, Motion.NORMAL, 0.15)


## Brings everything in line with the note. Cheap when nothing changed.
func refresh() -> void:
	if canvas == null or not is_instance_valid(canvas) or pal.is_empty():
		return
	var pdf := canvas.get_pdf_outline()
	var stats := canvas.get_pdf_page_stats()
	var pages := int(stats["count"])
	(_tab_btns[TAB_PDF] as Button).visible = not pdf.is_empty()
	(_tab_btns[TAB_PAGES] as Button).visible = pages > 0
	_tabs.visible = not pdf.is_empty() or pages > 0
	if (tab == TAB_PDF and pdf.is_empty()) or (tab == TAB_PAGES and pages == 0):
		tab = TAB_MINE
		_style_tabs()
	_pdf_key = str(stats.get("pdf_path", ""))
	var sig := "%d|%s|%d|%d|%d|%d|%s" % [canvas.get_instance_id(), tab, canvas._custom_outline_ver, pdf.size(), pages, canvas._pages_ver, _pdf_key]
	if sig != _sig:
		var same_list := _sig.get_slice("|", 0) == sig.get_slice("|", 0) and _sig.get_slice("|", 1) == tab
		_sig = sig
		match tab:
			TAB_PDF: _load_pdf(pdf)
			TAB_MINE: _load_mine()
			TAB_PAGES: _load_pages()
		_update_filter()
		_layout(same_list)
	_btn_add.visible = tab == TAB_MINE
	_btn_sel.visible = tab == TAB_MINE and canvas.has_outline_addable_selection()
	_footer.visible = tab == TAB_MINE
	_show_page_foot()
	_btn_find.visible = tab != TAB_PAGES
	_find.visible = _find.visible and tab != TAB_PAGES
	update_current()


func _load_pdf(items: Array) -> void:
	_rows.clear()
	var no := {}                      # where its pages are in the note by now
	for img in canvas.pages_in_order():
		if img.pdf_file() == _pdf_key and not no.has(img.pdf_page_index):
			no[img.pdf_page_index] = canvas.page_no(img)
	for it: Dictionary in items:
		var t := str(it.get("title", "")).strip_edges()
		if t != "":
			_rows.append({"i": _rows.size(), "title": t, "page": int(it.get("page", -1)), "no": int(no.get(int(it.get("page", -1)), 0 if not no.is_empty() else int(it.get("page", -1)) + 1)), "depth": clampi(int(it.get("depth", 0)), 0, 6), "color": ""})
	_mark_parents()
	if not _pdf_collapsed.has(_pdf_key):
		var col := {}
		if _rows.size() > 30:
			for r in _rows:
				if r["kids"]:
					col[r["i"]] = true
		_pdf_collapsed[_pdf_key] = col
	_set_count(_rows.size(), "entry", "entries")


func _load_mine() -> void:
	_rows.clear()
	var with_pages := int(canvas.get_pdf_page_stats()["count"]) > 0
	for e in canvas.custom_outline:
		var pg := canvas.get_pdf_page_at_world_y(float(e.get("top_y", e.get("cy", 0.0)))) - 1 if with_pages else -1
		_rows.append({"i": _rows.size(), "title": str(e.get("title", "")), "page": pg, "depth": clampi(int(e.get("depth", 0)), 0, 4),
			"color": str(e.get("color", "")), "e": e, "tex": _thumb_of(e)})
	_mark_parents()
	_set_count(_rows.size(), "entry", "entries")


func _load_pages() -> void:
	_rows.clear()
	var was := {}
	for i in _pages.size():
		was[_pages[i]] = _page_pos(i)
	_pages = canvas.pages_in_order().duplicate()
	_page_from.clear()
	var there := {}
	for i in _pages.size():
		there[_pages[i]] = true
		if Motion.enabled and not was.is_empty() and was.has(_pages[i]) and was[_pages[i]] != _page_pos(i):
			_page_from[_pages[i]] = was[_pages[i]]
	for img: NoteImage in _picked.keys():
		if not there.has(img):
			_picked.erase(img)
	if not _page_from.is_empty():
		set_process(true)
	_count_pages()


func _count_pages() -> void:
	if _picking:
		_count.text = "%d of %d selected" % [_picked.size(), _pages.size()]
	else:
		_set_count(_pages.size(), "page", "pages")


func _set_count(n: int, one: String, many: String) -> void:
	_count.text = "" if n == 0 else "%d %s" % [n, one if n == 1 else many]


func _mark_parents() -> void:
	for i in _rows.size():
		_rows[i]["kids"] = i + 1 < _rows.size() and int(_rows[i + 1]["depth"]) > int(_rows[i]["depth"])


func _thumb_of(e: Dictionary) -> Texture2D:
	var b64 := str(e.get("thumb_b64", ""))
	if b64 == "" or not bool(e.get("show_thumb", true)):
		return null
	if not _thumbs.has(b64):
		if _thumbs.size() > 200:
			_thumbs.clear()
		var img := Image.new()
		_thumbs[b64] = ImageTexture.create_from_image(img) if img.load_png_from_buffer(Marshalls.base64_to_raw(b64)) == OK else null
	return _thumbs[b64]


func _is_collapsed(r: Dictionary) -> bool:
	if tab == TAB_MINE:
		return bool((r["e"] as Dictionary).get("_folded", false))
	return (_pdf_collapsed.get(_pdf_key, {}) as Dictionary).has(r["i"])


func _set_collapsed(r: Dictionary, on: bool) -> void:
	if tab == TAB_MINE:
		(r["e"] as Dictionary)["_folded"] = on
	elif on:
		_pdf_collapsed[_pdf_key][r["i"]] = true
	else:
		(_pdf_collapsed[_pdf_key] as Dictionary).erase(r["i"])


func set_all_collapsed(on: bool) -> void:
	for r in _rows:
		if r["kids"]:
			_set_collapsed(r, on)
	_layout(true)


func _filtering() -> bool:
	return _query != "" or (_filter_color != "" and tab == TAB_MINE)


func _update_filter() -> void:
	var used := [""]
	if tab == TAB_MINE:
		for hex in InkCanvas.CUSTOM_OUTLINE_COLORS:
			if hex != "" and _rows.any(func(r: Dictionary) -> bool: return r["color"] == hex):
				used.append(hex)
	if not used.has(_filter_color):
		_filter_color = ""
	_filter.visible = used.size() > 2
	var fs := ",".join(used)
	if fs != _filter_sig:
		_filter_sig = fs
		_filter.setup(used, _filter_color, _acc(), _txt(), 34.0)
		if _filter.get_child_count() > 0:
			(_filter.get_child(0) as Control).tooltip_text = "All colors"


# ---------------------------------------------------------------- Layout

func _row_h(r: Dictionary) -> float:
	if r.get("tex") != null:
		return maxf(52.0, text_size + 38.0)
	return maxf(42.0 if UiIcons.touch_ui() else 34.0, text_size + 20.0)


func _layout(animate: bool) -> void:
	if canvas == null or pal.is_empty():
		return
	if tab == TAB_PAGES:
		_layout_pages()
		return
	var was := {}
	if animate and Motion.enabled and _rows.size() <= 400:
		for r in _vis:
			was[r["e"] if tab == TAB_MINE else r["i"]] = r.get("ay", r.get("y", 0.0))
	_vis.clear()
	if _filtering():
		var show := {}
		for r in _rows:
			var hit: bool = (_query == "" or str(r["title"]).to_lower().contains(_query)) and (_filter_color == "" or tab != TAB_MINE or r["color"] == _filter_color)
			r["hit"] = hit
			if hit:
				# Keep the chapters above it, so it is clear where it belongs.
				var d := int(r["depth"])
				show[r["i"]] = true
				for j in range(int(r["i"]) - 1, -1, -1):
					if d == 0:
						break
					if int(_rows[j]["depth"]) < d:
						d = _rows[j]["depth"]
						show[j] = true
		for r in _rows:
			if show.has(r["i"]):
				_vis.append(r)
	else:
		var hide_below := 99
		for r in _rows:
			r["hit"] = true
			if int(r["depth"]) > hide_below:
				continue
			hide_below = 99
			_vis.append(r)
			if r["kids"] and _is_collapsed(r):
				hide_below = r["depth"]
	_place_rows()
	_animating = false
	for r in _vis:
		var key: Variant = r["e"] if tab == TAB_MINE else r["i"]
		if was.has(key):
			r["ay"] = was[key]
			r["aa"] = 1.0
			_animating = _animating or not is_equal_approx(was[key], r["y"])
		elif not was.is_empty():
			r["ay"] = float(r["y"]) - 10.0
			r["aa"] = 0.0
			_animating = true
		else:
			r["ay"] = r["y"]
			r["aa"] = 1.0
	if _animating:
		set_process(true)
	_scroll.visible = not _vis.is_empty()
	_empty.visible = _vis.is_empty()
	if _vis.is_empty():
		if _filtering():
			_empty_title.text = "Nothing found"
			_empty_text.text = ""
		else:
			_empty_title.text = "No outline yet"
			_empty_text.text = "Add this spot, or select a heading and add it."
	_list.queue_redraw()


# Vertical places. While a block is dragged it leaves the list and a gap opens where it would go.
func _place_rows() -> void:
	var y := 2.0
	var slot := 0
	var gap := _row_h(_rows[_drag_from]) if _drag_from >= 0 else 0.0
	for r in _vis:
		var i := int(r["i"])
		if _drag_from >= 0:
			if i >= _drag_from and i < _drag_from + _drag_count:
				continue
			slot = i if i < _drag_from else i - _drag_count
			if slot >= _drag_at and gap > 0.0:
				y += gap
				gap = 0.0
		r["y"] = y
		r["h"] = _row_h(r)
		y += r["h"]
	_content_h = y + gap + 6.0
	_list.custom_minimum_size.y = _content_h


func _process(delta: float) -> void:
	var busy := false
	if _drag_from >= 0:
		busy = true
		_autoscroll(delta)
	if _animating:
		_animating = false
		var k := 1.0 - exp(-minf(delta, 0.05) * 20.0 * Motion.speed)
		for r in _vis:
			var d: float = float(r["y"]) - float(r["ay"])
			if absf(d) > 0.4 or float(r["aa"]) < 0.98:
				r["ay"] = float(r["ay"]) + d * k
				r["aa"] = lerpf(r["aa"], 1.0, k)
				_animating = true
			else:
				r["ay"] = r["y"]
				r["aa"] = 1.0
		busy = busy or _animating
	if not _page_jobs.is_empty():
		busy = true
		_collect_pages()
	if _page_missing:
		_page_missing = false        # until it is drawn without gaps
		busy = true
	if not _page_drag.is_empty():
		busy = true
		_autoscroll(delta)
	if not _page_from.is_empty():
		busy = true
		var kp := 1.0 - exp(-minf(delta, 0.05) * 16.0 * Motion.speed)
		for i in _pages.size():
			var img := _pages[i]
			if _page_from.has(img):
				var to := _page_pos(i)
				var at: Vector2 = (_page_from[img] as Vector2).lerp(to, kp)
				if at.distance_to(to) < 0.6:
					_page_from.erase(img)
				else:
					_page_from[img] = at
	_list.queue_redraw()
	if not busy:
		set_process(false)


func _on_scrolled() -> void:
	_list.queue_redraw()
	if tab == TAB_PAGES:
		_request_pages()


# ---------------------------------------------------------------- Drawing

func _draw_list() -> void:
	if tab == TAB_PAGES:
		_draw_pages()
		return
	var font := _list.get_theme_font("font", "Label")
	var top := float(_scroll.scroll_vertical) - 8.0
	var bottom := top + _scroll.size.y + 16.0
	for r in _vis:
		var i := int(r["i"])
		if _drag_from >= 0 and i >= _drag_from and i < _drag_from + _drag_count:
			continue
		var y: float = r["ay"]
		if y + float(r["h"]) < top:
			continue
		if y > bottom:
			if not _animating:
				break
			continue
		_draw_row(r, y, 0.0, float(r["aa"]), font)
	if _drag_from >= 0:
		var gy := 2.0
		for r in _vis:
			var i2 := int(r["i"])
			if i2 >= _drag_from and i2 < _drag_from + _drag_count:
				continue
			if (i2 if i2 < _drag_from else i2 - _drag_count) < _drag_at:
				gy = float(r["y"]) + float(r["h"])
		var h := _row_h(_rows[_drag_from])
		var x := 4.0 + _drag_depth * INDENT
		_list.draw_style_box(_box(Color(_acc(), 0.1), Color(_acc(), 0.55), 1), Rect2(x, gy + 2.0, _list.size.x - x - 4.0, h - 4.0))
		var lp := _drag_pos - _list.global_position
		var off := lp.x - (_press_pos.x - _list.global_position.x)
		var sb := _box(Color(pal.get("hud_bg", Color.BLACK), 1.0), Color(_acc(), 0.9), 1)
		sb.shadow_size = 8
		sb.shadow_color = Color(0, 0, 0, 0.35)
		_list.draw_style_box(sb, Rect2(4.0 + clampf(off, -20.0, 60.0), lp.y - h * 0.5, _list.size.x - 24.0, h))
		_draw_row(_rows[_drag_from], lp.y - h * 0.5, clampf(off, -20.0, 60.0), 1.0, font, true)


func _draw_row(r: Dictionary, y: float, dx: float, a: float, font: Font, lifted := false) -> void:
	var h: float = _row_h(r)
	var w := _list.size.x
	var depth := int(r["depth"])
	var x := 4.0 + depth * INDENT + dx
	var txt := _txt()
	var i := int(r["i"])
	if not lifted:
		var body := Rect2(x, y + 1.0, w - x - 4.0, h - 2.0)
		if i == _current:
			_list.draw_style_box(_box(Color(_acc(), 0.2 * a)), body)
			_list.draw_style_box(_box(Color(_acc(), a)), Rect2(x, y + 7.0, 3.0, h - 14.0))
		elif _down and i == _press_row:
			_list.draw_style_box(_box(Color(txt, 0.12 * a)), body)
		elif i == _hover:
			_list.draw_style_box(_box(Color(txt, 0.06 * a)), body)
		for g in depth:
			var gx := 4.0 + g * INDENT + 14.0
			_list.draw_line(Vector2(gx, y), Vector2(gx, y + h), Color(txt, 0.1 * a), 1.0)
	var cy := y + h * 0.5
	x += 6.0
	if r["kids"]:
		var ic := UiIcons.get_icon("chevron_right" if _is_collapsed(r) and not _filtering() else "chevron_down", 15.0)
		_list.draw_texture(ic, Vector2(x, cy - ic.get_height() * 0.5).round(), Color(1, 1, 1, 0.7 * a))
	x += 20.0
	if r["color"] != "":
		_list.draw_circle(Vector2(x + 5.0, cy), 5.0, Color(Color.html(r["color"]), a), true, -1.0, true)
		x += 17.0
	var right := w - 10.0
	if tab == TAB_MINE:
		if not lifted:
			var dots := UiIcons.get_icon("more_horizontal", 17.0)
			_list.draw_texture(dots, Vector2(w - 31.0, cy - dots.get_height() * 0.5).round(), Color(1, 1, 1, (0.85 if i == _hover else 0.45) * a))
		right = w - 38.0
	var fs := text_size + (1 if depth == 0 else 0)
	if int(r["page"]) >= 0 and int(r.get("no", 1)) > 0:
		var ps := str(int(r.get("no", int(r["page"]) + 1)))
		var pw := font.get_string_size(ps, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size - 1).x
		_list.draw_string(font, Vector2(right - pw, cy + _mid(font, text_size - 1)).round(), ps, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size - 1, Color(txt, 0.5 * a))
		right -= pw + 10.0
	var strong := (1.0 if depth == 0 else (0.88 if depth == 1 else 0.72)) * (1.0 if r.get("hit", true) else 0.45) * a
	if i == _rename_idx:
		return
	var tex: Texture2D = r.get("tex")
	if tex != null:
		var room := Vector2(maxf(10.0, right - x), h - 12.0)
		var ts := tex.get_size()
		var k := minf(minf(room.x / ts.x, room.y / ts.y), 1.0)
		_list.draw_texture_rect(tex, Rect2(Vector2(x, cy - ts.y * k * 0.5), ts * k), false, Color(txt, strong))
		return
	var key := "%d|%d" % [roundi(right - x), fs]
	if r.get("tk") != key:
		var tl := TextLine.new()
		tl.add_string(r["title"], font, fs)
		tl.width = maxf(10.0, right - x)
		tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		r["tl"] = tl
		r["tk"] = key
	var line: TextLine = r["tl"]
	line.draw(_list.get_canvas_item(), Vector2(x, cy - line.get_size().y * 0.5).round(), Color(txt, strong))


func _mid(font: Font, fs: int) -> float:
	return (font.get_ascent(fs) - font.get_descent(fs)) * 0.5


# ---------------------------------------------------------------- Where am I

func update_current() -> void:
	if canvas == null or not is_instance_valid(canvas):
		return
	var best := -1
	if tab == TAB_MINE:
		best = canvas.get_active_custom_outline_index()
	else:
		var st := canvas.get_pdf_page_stats()
		var cur := int(st["current"])
		if tab == TAB_PAGES:
			best = cur - 1
		else:
			cur = int(st.get("index", cur - 1)) + 1
			for r in _rows:
				if int(r["page"]) >= 0 and int(r["page"]) + 1 <= cur:
					best = r["i"]
			# Inside a folded chapter: mark the chapter instead.
			if best >= 0 and not _filtering():
				var d := int(_rows[best]["depth"])
				for j in range(best - 1, -1, -1):
					if int(_rows[j]["depth"]) < d:
						d = _rows[j]["depth"]
						if _is_collapsed(_rows[j]):
							best = j
	if best != _current:
		_current = best
		_list.queue_redraw()


## Unfolds the chapters above the current entry and scrolls to it.
func reveal_current() -> void:
	update_current()
	if tab != TAB_PAGES and _current >= 0 and _current < _rows.size():
		var d := int(_rows[_current]["depth"])
		for j in range(_current - 1, -1, -1):
			if int(_rows[j]["depth"]) < d:
				d = _rows[j]["depth"]
				_set_collapsed(_rows[j], false)
		_layout(false)
		update_current()
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	var y := -1.0
	var h := 40.0
	if tab == TAB_PAGES:
		y = float(_current / _page_cols) * (_page_cell.y + PAGE_GAP)
		h = _page_cell.y
	else:
		for r in _vis:
			if r["i"] == _current:
				y = r["y"]
				h = r["h"]
	if y >= 0.0 and (y < _scroll.scroll_vertical or y + h > _scroll.scroll_vertical + _scroll.size.y):
		_scroll.scroll_vertical = roundi(y - (_scroll.size.y - h) * 0.4)


# ---------------------------------------------------------------- Pointer

func _row_at(p: Vector2) -> int:
	if tab == TAB_PAGES:
		var c := int(p.x / (_page_cell.x + PAGE_GAP))
		var i := int(p.y / (_page_cell.y + PAGE_GAP)) * _page_cols + c
		return i if c < _page_cols and i >= 0 and i < _pages.size() else -1
	for r in _vis:
		if p.y >= float(r["y"]) and p.y < float(r["y"]) + float(r["h"]):
			return r["i"]
	return -1


func _set_hover(i: int) -> void:
	if i != _hover:
		_hover = i
		_list.queue_redraw()


func _on_list_input(ev: InputEvent) -> void:
	var emulated := ev.device == InputEvent.DEVICE_ID_EMULATION
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			if ev.double_click and tab == TAB_MINE and pinned and _row_at(ev.position) >= 0:
				_down = false
				_hold.stop()
				start_rename(_row_at(ev.position))
			else:
				_pointer_down(ev.position, emulated)
		else:
			_pointer_up(ev.position)
		_list.accept_event()
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
		var i := _row_at(ev.position)
		if i >= 0 and tab == TAB_MINE:
			_open_row_menu(i, Rect2(_list.global_position + ev.position, Vector2.ZERO))
		elif i >= 0 and tab == TAB_PAGES:
			_open_page_menu(i, Rect2(_list.global_position + ev.position, Vector2.ZERO))
		_list.accept_event()
	elif ev is InputEventMouseMotion:
		if _down:
			_pointer_move(_list.global_position + ev.position)
			_list.accept_event()
		elif not emulated:
			_set_hover(_row_at(ev.position))
	elif not Input.emulate_mouse_from_touch:
		if ev is InputEventScreenTouch and ev.index == 0:
			if ev.pressed:
				_pointer_down(ev.position, true)
			else:
				_pointer_up(ev.position)
			_list.accept_event()
		elif ev is InputEventScreenDrag and ev.index == 0 and _down:
			_pointer_move(_list.global_position + ev.position)
			_list.accept_event()


func _pointer_down(p: Vector2, by_touch: bool) -> void:
	_finish_rename(true)
	var flying: bool = _touch.is_flinging()
	_press_pos = _list.global_position + p
	_touch.track_begin(_press_pos)
	_down = true
	_press_touch = by_touch
	_press_row = -1 if flying else _row_at(p)
	_press_zone = "body"
	if _press_row >= 0 and tab == TAB_PAGES:
		var o := p - _page_pos(_press_row)
		if o.y > _page_cell.y - 26.0 and o.x > _page_cell.x - 44.0:
			_press_zone = "more"
		else:
			_hold.start()
	if _press_row >= 0 and tab != TAB_PAGES:
		var r := _rows[_press_row]
		if tab == TAB_MINE and p.x > _list.size.x - 42.0:
			_press_zone = "more"
		elif r["kids"] and p.x < 4.0 + int(r["depth"]) * INDENT + 32.0:
			_press_zone = "fold"
		if tab == TAB_MINE and _press_zone == "body" and not _filtering():
			_hold.start()
	_list.queue_redraw()


func _pointer_move(g: Vector2) -> void:
	if not _page_drag.is_empty():
		_drag_pos = g
		_update_page_drop()
		return
	if _drag_from >= 0:
		_drag_pos = g
		_update_drop()
		return
	if _touch.is_scrolling():
		_touch.track(g)
		return
	if g.distance_to(_press_pos) < 8.0:
		return
	if not _press_touch and tab == TAB_PAGES and _press_row >= 0 and _press_zone == "body":
		_begin_page_drag()
		_pointer_move(g)
		return
	if not _press_touch and tab == TAB_MINE and _press_row >= 0 and _press_zone == "body" and not _filtering():
		_begin_drag()        # with a mouse there is no need to hold first
		_pointer_move(g)
		return
	_hold.stop()
	_press_row = -1
	_press_zone = ""
	_touch.track(g)
	_list.queue_redraw()


func _pointer_up(p: Vector2) -> void:
	if not _down:
		return
	_down = false
	_hold.stop()
	if _drag_from >= 0:
		_drop()
		return
	if not _page_drag.is_empty():
		_drop_pages()
		return
	if _touch.is_scrolling():
		_touch.release()
		return
	var i := _press_row
	_press_row = -1
	_list.queue_redraw()
	if i < 0 or i != _row_at(p):
		return
	if tab == TAB_PAGES:
		_tap_page(i)
		return
	var r := _rows[i]
	if _press_zone == "more":
		_open_row_menu(i, Rect2(_list.global_position + Vector2(_list.size.x - 40.0, r["y"]), Vector2(36.0, r["h"])))
	elif _press_zone == "fold" or (tab == TAB_PDF and int(r["page"]) < 0 and r["kids"]):
		_set_collapsed(r, not _is_collapsed(r))
		_layout(true)
		update_current()
	elif tab == TAB_MINE:
		canvas.jump_to_custom_outline_entry(i)
		jumped.emit()
	elif int(r["page"]) >= 0:
		if canvas.jump_to_page(canvas.page_of(_pdf_key, int(r["page"]))):
			jumped.emit()


# ---------------------------------------------------------------- Reordering

func _block_len(i: int) -> int:
	var n := 1
	while i + n < _rows.size() and int(_rows[i + n]["depth"]) > int(_rows[i]["depth"]):
		n += 1
	return n


func _on_hold() -> void:
	if _down and _press_row >= 0 and tab == TAB_MINE and not _touch.is_scrolling():
		_begin_drag()
		Motion.buzz(12)
	elif _down and _press_row >= 0 and tab == TAB_PAGES and not _touch.is_scrolling():
		_begin_page_drag()
		Motion.buzz(12)


func _begin_drag() -> void:
	_hold.stop()
	_drag_from = _press_row
	_drag_count = _block_len(_drag_from)
	_drag_at = _drag_from
	_drag_depth = _rows[_drag_from]["depth"]
	_drag_pos = _press_pos
	set_process(true)
	_relayout_drag()


func _update_drop() -> void:
	var ly := _drag_pos.y - _list.global_position.y
	var at := 0
	var y := 2.0
	var prev_depth := -1
	var next_depth := 0
	var found := false
	for r in _vis:
		var i := int(r["i"])
		if i >= _drag_from and i < _drag_from + _drag_count:
			continue
		var h: float = r["h"]
		if not found and ly < y + h * 0.5:
			next_depth = r["depth"]
			found = true
			break
		y += h
		# After a folded chapter means after everything inside it.
		var last := i + (_block_len(i) if r["kids"] and _is_collapsed(r) else 1)
		at = last if last <= _drag_from else last - _drag_count
		prev_depth = r["depth"]
	var deepest := 0
	for k in _drag_count:
		deepest = maxi(deepest, int(_rows[_drag_from + k]["depth"]) - int(_rows[_drag_from]["depth"]))
	var want := int(_rows[_drag_from]["depth"]) + roundi((_drag_pos.x - _press_pos.x) / (INDENT * 1.4))
	var depth := clampi(want, next_depth if found else 0, maxi(next_depth if found else 0, prev_depth + 1))
	depth = clampi(depth, 0, 4 - deepest)
	if at != _drag_at or depth != _drag_depth:
		_drag_at = at
		_drag_depth = depth
		_relayout_drag()
	_list.queue_redraw()


func _relayout_drag() -> void:
	_place_rows()
	if Motion.enabled:
		_animating = true
	else:
		for r in _vis:
			r["ay"] = r["y"]
	set_process(true)


func _autoscroll(delta: float) -> void:
	var r := _scroll.get_global_rect()
	var v := 0.0
	if _drag_pos.y < r.position.y + 36.0:
		v = _drag_pos.y - (r.position.y + 36.0)
	elif _drag_pos.y > r.end.y - 36.0:
		v = _drag_pos.y - (r.end.y - 36.0)
	if v != 0.0:
		_scroll.scroll_vertical += roundi(clampf(v * 9.0, -700.0, 700.0) * delta)
		if tab == TAB_PAGES:
			_update_page_drop()
		else:
			_update_drop()


func _drop() -> void:
	var from := _drag_from
	var count := _drag_count
	var at := _drag_at
	var delta := _drag_depth - int(_rows[from]["depth"])
	var stayed := _drag_pos.distance_to(_press_pos) < 8.0
	_drag_from = -1
	_press_row = -1
	if stayed:
		# Held without moving: that asks for the menu.
		_relayout_drag()
		_open_row_menu(from, Rect2(_press_pos, Vector2.ZERO))
	elif at == from and delta == 0:
		_relayout_drag()
	else:
		var before := canvas.copy_custom_outline()
		canvas.move_custom_outline_block(from, count, at, delta)
		refresh()
		_offer_undo("Moved", before)


func _cancel_drag() -> void:
	_drag_from = -1
	_page_drag = []
	_down = false
	_press_row = -1
	_hold.stop()


# ---------------------------------------------------------------- Changing entries

func _offer_undo(what: String, before: Array[Dictionary]) -> void:
	if assist == null:
		return
	var c := canvas
	assist.notify_user(what, "Undo", func():
		if is_instance_valid(c):
			c.restore_custom_outline(before)
			refresh()
	)


func _add_here() -> void:
	set_tab(TAB_MINE)
	_clear_filters()
	var i := canvas.add_outline_entry_here()
	refresh()
	start_rename(i)


func _add_selection() -> void:
	_clear_filters()
	var i := canvas.add_selection_to_custom_outline()
	refresh()
	_flash_to(i)


## Used by the button in the top bar as well.
func show_added(i: int) -> void:
	set_tab(TAB_MINE)
	_clear_filters()
	refresh()
	_flash_to(i)


func _flash_to(i: int) -> void:
	_current = i
	reveal_row(i)


func reveal_row(i: int) -> void:
	for r in _vis:
		if r["i"] == i:
			await get_tree().process_frame
			await get_tree().process_frame
			if float(r["y"]) < _scroll.scroll_vertical or float(r["y"]) + float(r["h"]) > _scroll.scroll_vertical + _scroll.size.y:
				_scroll.scroll_vertical = roundi(float(r["y"]) - _scroll.size.y * 0.4)


func _clear_filters() -> void:
	_query = ""
	_find.text = ""
	_filter_color = ""
	_filter.set_current("")
	_layout(false)


func start_rename(i: int) -> void:
	if i < 0 or i >= _rows.size():
		return
	_finish_rename(true)
	_rename_idx = i
	var r := _rows[i]
	var x := 4.0 + int(r["depth"]) * INDENT + 22.0 + (17.0 if r["color"] != "" else 0.0)
	_rename.position = Vector2(x, float(r["y"]) + 1.0)
	_rename.size = Vector2(_list.size.x - x - 40.0, float(r["h"]) - 2.0)
	_rename.add_theme_font_size_override("font_size", maxi(text_size, 14))
	_rename.text = r["title"]
	_rename.visible = true
	_rename.grab_focus()
	_rename.select_all()
	_list.queue_redraw()
	reveal_row(i)


func _finish_rename(keep: bool) -> void:
	if _rename_idx < 0:
		return
	var i := _rename_idx
	_rename_idx = -1
	_rename.visible = false
	if keep and canvas != null and is_instance_valid(canvas) and i < _rows.size() and _rename.text.strip_edges() != _rows[i]["title"]:
		canvas.rename_custom_outline_entry(i, _rename.text)
	refresh()
	_list.queue_redraw()


func _open_row_menu(i: int, anchor: Rect2) -> void:
	var r := _rows[i]
	var e: Dictionary = r["e"]
	var depth := int(r["depth"])
	var items: Array = [["rename", "pen", "Rename"], ["sub", "plus", "Add Entry Below"]]
	if i > 0 and depth <= int(_rows[i - 1]["depth"]) and depth < 4:
		items.append(["in", "chevron_right", "Indent"])
	if depth > 0:
		items.append(["out", "arrow_left", "Outdent"])
	items.append(["here", "pin", "Link to This Spot"])
	if str(e.get("thumb_b64", "")) != "":
		items.append(["thumb", "text" if bool(e.get("show_thumb", true)) else "pen", "Show Text" if bool(e.get("show_thumb", true)) else "Show Handwriting"])
	items.append(["dup", "drag_duplicate", "Duplicate"])
	items.append(["link", "link", "Copy Link"])
	items.append([])
	items.append(["!del", "trash", "Delete"])
	var s := PopupSheet.open(get_parent_control(), anchor, pal, items, InkCanvas.CUSTOM_OUTLINE_COLORS, r["color"])
	s.color_chosen.connect(func(hex: String):
		canvas.set_custom_outline_color(i, hex)
		refresh()
	)
	s.chosen.connect(_on_row_action.bind(i))


func _on_row_action(id: String, i: int) -> void:
	if i >= _rows.size():
		return
	var before := canvas.copy_custom_outline()
	var n := _block_len(i)
	match id:
		"rename":
			start_rename(i)
		"sub":
			var k := canvas.add_custom_outline_entry("", clampi(int(_rows[i]["depth"]) + 1, 0, 4), i + 1, _rows[i]["color"])
			_set_collapsed(_rows[i], false)
			refresh()
			start_rename(k)
		"in":
			canvas.move_custom_outline_block(i, n, i, 1)
		"out":
			canvas.move_custom_outline_block(i, n, i, -1)
		"here":
			canvas.update_custom_outline_entry_pos(i)
			_offer_undo("Moved", before)
		"thumb":
			canvas.toggle_custom_outline_thumb(i)
		"dup":
			canvas.duplicate_custom_outline_entry(i)
		"link":
			InkCanvas.selection_clipboard.clear()
			DisplayServer.clipboard_set(preload("res://note_links.gd").as_text(canvas.current_notebook, canvas.current_note, float(_rows[i]["e"].get("top_y", 0.0)), str(_rows[i]["title"])))
		"del":
			var next: Array[Dictionary] = []
			next.assign(canvas.custom_outline.slice(0, i) + canvas.custom_outline.slice(i + n))
			canvas.restore_custom_outline(next)
			_offer_undo("Deleted", before)
	refresh()


func _toggle_find() -> void:
	_find.visible = not _find.visible
	if _find.visible:
		_find.grab_focus()
	elif _query != "":
		_find.text = ""
		_query = ""
		_layout(false)


func _open_more() -> void:
	var items: Array = []
	if tab != TAB_PAGES:
		for r in _rows:
			if r["kids"]:
				items = [["open", "chevron_down", "Expand All"], ["fold", "chevron_right", "Collapse All"], []]
				break
		items.append(["bigger~", "plus", "Larger Text"])
		items.append(["smaller~", "minus", "Smaller Text"])
	if tab == TAB_MINE and _rows.size() > 1:
		items.append([])
		items.append(["sort", "sort", "Sort by Position"])
		items.append(["!clear", "trash", "Delete All"])
	if tab == TAB_PDF:
		items.append([])
		items.append(["copy", "copy", "Copy to My Outline"])
	if tab == TAB_PAGES:
		items = [["pick", "check", "Select Pages"], ["add", "plus", "Add Page..."]]
		if not PageOrder.held.is_empty():
			items.append(["paste", "paste", _paste_name()])
		items.append(["cols", "layout_grid", "Columns..."])
	var s := PopupSheet.open(get_parent_control(), _btn_more.get_global_rect(), pal, items)
	s.chosen.connect(func(id: String):
		match id:
			"open": set_all_collapsed(false)
			"fold": set_all_collapsed(true)
			"bigger": text_size_changed.emit(mini(22, text_size + 1))
			"smaller": text_size_changed.emit(maxi(10, text_size - 1))
			"pick": _set_picking(true)
			"add": _ask_sheet(_current + 1, _btn_more.get_global_rect())
			"paste": _paste_pages(_current + 1)
			"cols": _ask_columns(_btn_more.get_global_rect())
			"copy": _copy_pdf_outline()
			"sort":
				var b := canvas.copy_custom_outline()
				canvas.sort_custom_outline_by_position()
				refresh()
				_offer_undo("Sorted", b)
			"clear":
				var b2 := canvas.copy_custom_outline()
				canvas.clear_custom_outline()
				refresh()
				_offer_undo("Deleted", b2)
	)


# The PDF's contents as editable entries, added behind what is already there.
func _copy_pdf_outline() -> void:
	var before := canvas.copy_custom_outline()
	var next: Array[Dictionary] = []
	next.assign(before.duplicate(true))
	var by_page := {}
	for p: NoteImage in canvas.pages_in_order():
		if p.pdf_file() == _pdf_key:
			by_page[p.pdf_page_index] = p.rect
	for r in _rows:
		if by_page.has(r["page"]):
			var pr: Rect2 = by_page[r["page"]]
			next.append({"title": r["title"], "cx": pr.get_center().x, "cy": pr.get_center().y, "top_y": pr.position.y, "depth": mini(4, r["depth"])})
	canvas.restore_custom_outline(next)
	set_tab(TAB_MINE)
	refresh()
	_offer_undo("Copied", before)


# ---------------------------------------------------------------- Pages

func _layout_pages() -> void:
	_vis.clear()
	_scroll.visible = true
	_empty.visible = false
	var w := maxf(120.0, _scroll.size.x - 10.0)
	_page_cols = page_columns if page_columns > 0 else clampi(roundi(w / 150.0), 1, 8)
	var cw := floorf((w - PAGE_GAP * (_page_cols - 1)) / _page_cols)
	var ratio := 1.414
	if not _pages.is_empty():
		var r: Rect2 = (_pages[0] as NoteImage).rect
		ratio = clampf(r.size.y / maxf(1.0, r.size.x), 0.4, 2.2)
	_page_cell = Vector2(cw, roundf(cw * ratio) + 26.0)
	_list.custom_minimum_size.y = ceilf(float(_pages.size()) / _page_cols) * (_page_cell.y + PAGE_GAP)
	_list.queue_redraw()
	_request_pages.call_deferred()


func _page_range() -> Vector2i:
	var rh := _page_cell.y + PAGE_GAP
	var a := maxi(0, int(_scroll.scroll_vertical / rh)) * _page_cols
	var b := (int((_scroll.scroll_vertical + _scroll.size.y) / rh) + 1) * _page_cols
	return Vector2i(a, mini(b, _pages.size()))


func _page_pos(i: int) -> Vector2:
	return Vector2((i % _page_cols) * (_page_cell.x + PAGE_GAP), (i / _page_cols) * (_page_cell.y + PAGE_GAP))


func _draw_pages() -> void:
	var font := _list.get_theme_font("font", "Label")
	var rg := _page_range()
	for i in range(rg.x, rg.y):
		_draw_page(i, _page_from.get(_pages[i], _page_pos(i)), font, 0.35 if _pages[i] in _page_drag else 1.0)
	if _page_drag.is_empty():
		return
	# A line where the pages would go
	if _page_at >= 0:
		var g := PAGE_GAP * 0.5
		var ends := _page_at > 0 and (_page_at >= _pages.size() or _page_at % _page_cols == 0 and _page_row_of_drop() < _page_at / _page_cols)
		var o := _page_pos(_page_at - 1 if ends else _page_at)
		if _page_cols == 1:
			var y := maxf(2.0, o.y - g if not ends else o.y + _page_cell.y + g)
			_list.draw_style_box(_box(_acc()), Rect2(o.x, y - 2.0, _page_cell.x, 4.0))
		else:
			var x := clampf(o.x - g if not ends else o.x + _page_cell.x + g, 2.0, _list.size.x - 2.0)
			_list.draw_style_box(_box(_acc()), Rect2(x - 2.0, o.y, 4.0, _page_cell.y - 26.0))
	# and the pages at the finger
	var small := minf(1.0, 110.0 / _page_cell.x)
	var sz := (_page_cell - Vector2(0, 26)) * small
	var at := _drag_pos - _list.global_position - sz * 0.5
	for k in range(mini(_page_drag.size(), 3) - 1, -1, -1):
		var r := Rect2(at + Vector2(k, k) * 6.0, sz)
		_list.draw_rect(r.grow(3.0), Color(0, 0, 0, 0.18))
		_list.draw_rect(r, Color(0.97, 0.97, 0.97))
		_draw_thumb(_page_drag[k], r)
		_list.draw_rect(r, _acc(), false, 2.0, true)
	if _page_drag.size() > 1:
		var t := str(_page_drag.size())
		var c := at + Vector2(sz.x, 0)
		_list.draw_circle(c, 13.0, _acc(), true, -1.0, true)
		var fs := UiIcons.whole_text(13)
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_list.draw_string(font, c + Vector2(-tw * 0.5, _mid(font, fs)), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _on_acc())


func _on_acc() -> Color:
	return Color.BLACK if _acc().get_luminance() > 0.45 else Color.WHITE


func _draw_thumb(img: NoteImage, pr: Rect2, a := 1.0) -> void:
	var tex := _thumb_tex(img)
	if tex != null:
		var ts := tex.get_size()
		var k := minf(pr.size.x / ts.x, pr.size.y / ts.y)
		_list.draw_texture_rect(tex, Rect2(pr.get_center() - ts * k * 0.5, ts * k), false, Color(1, 1, 1, a))
	elif img.pdf_global_path != "" and not _page_tex.has(_page_key(img)):
		# Either this list draws it, or the page itself is about to.
		_page_missing = true
		_request_pages.call_deferred()
		set_process.call_deferred(true)


func _on_dark() -> bool:
	return canvas != null and canvas.dark_mode and canvas._pdf_dark_mat != null


func _draw_dark_pages() -> void:
	if tab != TAB_PAGES or not _on_dark():
		return
	_dark_pages.material = canvas._pdf_dark_mat
	var rg := _page_range()
	for i in range(rg.x, rg.y):
		var img := _pages[i]
		var pr := Rect2(_page_from.get(img, _page_pos(i)), _page_cell - Vector2(0, 26)).grow(-3.0)
		_dark_pages.draw_rect(pr, Color.WHITE)     # the shader makes it dark
		var tex: Texture2D = _page_tex.get(_page_key(img))
		if img.dark_look != NoteImage.Look.KEEP:
			# Its dark twin: from the page itself, or made for this list. One of another look only when there is nothing else.
			var twin: Texture2D = _twin_tex.get(_page_key(img))
			var fresh: bool = twin != null and twin.get_meta("twin") == canvas._look_new
			if not fresh and img.dark_thumb != null and canvas._is_fresh(img):
				twin = img.dark_thumb
				fresh = true
			if not fresh and _page_jobs.is_empty() and img.pdf_global_path != "":
				_request_pages.call_deferred()
			if fresh or twin != null and _thumb_tex(img) == null:
				var tw := twin.get_size()
				var fit := minf(pr.size.x / tw.x, pr.size.y / tw.y)
				canvas._draw_page(_dark_pages, img, twin, Rect2(pr.get_center() - tw * fit * 0.5, tw * fit), tw.x * fit, Rect2(0, 0, 1, 1), true)
				continue
		if _page_jobs.is_empty() and (tex == null or not tex.has_meta("dark")) and img.pdf_global_path != "":
			_request_pages.call_deferred()
		if tex == null:
			tex = _thumb_tex(img)
		if tex == null:
			continue
		var ts := tex.get_size()
		var k := minf(pr.size.x / ts.x, pr.size.y / ts.y)
		var at := Rect2(pr.get_center() - ts * k * 0.5, ts * k)
		if img.dark_look == NoteImage.Look.KEEP:
			_dark_pages.draw_rect(pr, PdfLook.KEEP)
			_dark_pages.draw_texture_rect(tex, at, false, PdfLook.KEEP)
			continue
		_dark_pages.draw_texture_rect(tex, at, false, PdfLook.page(ts.x))
		canvas._draw_pdf_photos(_dark_pages, img, tex, at)


func _thumb_tex(img: NoteImage) -> Texture2D:
	var tex: Texture2D = img.pdf_thumb if img.pdf_thumb != null else _page_tex.get(_page_key(img))
	return img.texture if tex == null and not img.is_pdf_page else tex


func _draw_page(i: int, o: Vector2, font: Font, a: float) -> void:
	var img := _pages[i]
	var pr := Rect2(o, _page_cell - Vector2(0, 26)).grow(-3.0)
	if not _on_dark():
		_list.draw_rect(pr, Color(0.97, 0.97, 0.97, a))
		_draw_thumb(img, pr, a)
	var cur := i == _current
	var on := _picked.has(img)
	if on:
		_list.draw_rect(pr, Color(_acc(), 0.14 * a))
	var lit := on or cur and not _picking
	_list.draw_rect(pr.grow(1.5), Color(_acc(), a) if lit else Color(_txt(), (0.4 if i == _hover else 0.18) * a), false, 3.0 if lit else 1.0, true)
	if _picking:
		var c := pr.position + Vector2(17, 17)
		_list.draw_circle(c, 11.0, _acc() if on else Color(0, 0, 0, 0.28), true, -1.0, true)
		_list.draw_circle(c, 11.0, _on_acc() if on else Color(1, 1, 1, 0.9), false, 1.6, true)
		if on:
			_list.draw_polyline([c + Vector2(-4.5, 0.2), c + Vector2(-1.3, 3.6), c + Vector2(4.8, -3.4)], _on_acc(), 2.2, true)
	var fs := UiIcons.whole_text(12)
	var t := str(i + 1)
	var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ty := o.y + _page_cell.y - 13.0
	_list.draw_string(font, Vector2(o.x + (_page_cell.x - tw) * 0.5, ty + _mid(font, fs)).round(), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(_txt(), (1.0 if cur else 0.6) * a))
	if not _picking:
		var dots := UiIcons.get_icon("more_horizontal", 17.0)
		_list.draw_texture(dots, Vector2(o.x + _page_cell.x - 25.0, ty - dots.get_height() * 0.5).round(), Color(1, 1, 1, 0.85 if i == _hover else 0.45))


static func _page_key(img: NoteImage) -> String:
	return "%d|%s" % [img.pdf_page_index, img.pdf_global_path]


# ---------------------------------------------------------------- Selecting and moving pages

func _show_page_foot() -> void:
	_page_foot.visible = tab == TAB_PAGES and not _picking
	_pick_foot.visible = tab == TAB_PAGES and _picking
	for i in range(1, _pick_foot.get_child_count() - 1):
		var b: Button = _pick_foot.get_child(i)
		b.disabled = _picked.is_empty()
		b.modulate.a = 0.4 if b.disabled else 1.0


func _set_picking(on: bool) -> void:
	if not on:
		_picked.clear()
	if _picking == on:
		return
	_picking = on
	_show_page_foot()
	if tab == TAB_PAGES:
		_count_pages()
	_list.queue_redraw()


func _picked_list() -> Array[NoteImage]:
	var out: Array[NoteImage] = []
	for img in _pages:
		if _picked.has(img):
			out.append(img)
	return out


var _last_pick := -1


func _pick(i: int, on: bool) -> void:
	if on:
		_picked[_pages[i]] = true
	else:
		_picked.erase(_pages[i])


func _tap_page(i: int) -> void:
	if _press_zone == "more" and not _picking:
		_open_page_menu(i, Rect2(_list.global_position + _page_pos(i) + _page_cell - Vector2(36, 26), Vector2(30, 24)))
		return
	var ctrl := Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META)
	var shift := Input.is_key_pressed(KEY_SHIFT)
	if not _picking and not ctrl and not shift:
		canvas.jump_to_page(_pages[i])
		jumped.emit()
		return
	if shift:
		var from := _last_pick if _last_pick >= 0 and _last_pick < _pages.size() else maxi(0, _current)
		for k in range(mini(from, i), maxi(from, i) + 1):
			_pick(k, true)
	else:
		_pick(i, not _picked.has(_pages[i]))
	_last_pick = i
	_set_picking(true)
	_show_page_foot()
	_count_pages()
	_list.queue_redraw()


func _begin_page_drag() -> void:
	_hold.stop()
	var img := _pages[_press_row]
	_page_drag = _picked_list()
	if not _picked.has(img):
		_page_drag.assign([img])
	_drag_pos = _press_pos
	_page_at = -1
	set_process(true)
	_list.queue_redraw()


func _page_row_of_drop() -> int:
	return clampi(int((_drag_pos.y - _list.global_position.y) / (_page_cell.y + PAGE_GAP)), 0, maxi(0, ceili(float(_pages.size()) / _page_cols) - 1))


func _update_page_drop() -> void:
	var p := _drag_pos - _list.global_position
	if _drag_pos.distance_to(_press_pos) < 8.0:
		_page_at = -1
	elif _page_cols == 1:
		_page_at = clampi(roundi(p.y / (_page_cell.y + PAGE_GAP)), 0, _pages.size())
	else:
		_page_at = clampi(_page_row_of_drop() * _page_cols + clampi(roundi(p.x / (_page_cell.x + PAGE_GAP)), 0, _page_cols), 0, _pages.size())
	_list.queue_redraw()


func _drop_pages() -> void:
	var what := _page_drag
	var at := _page_at
	var row := _press_row
	_page_drag = []
	_press_row = -1
	_list.queue_redraw()
	if at < 0:
		if row >= 0 and row < _pages.size():
			_open_page_menu(row, Rect2(_press_pos, Vector2.ZERO))       # held without moving
		return
	var to := at
	for i in at:
		if _pages[i] in what:
			to -= 1
	var rest: Array[NoteImage] = []
	rest.assign(_pages.filter(func(p: NoteImage) -> bool: return not p in what))
	var next := rest.slice(0, to)
	next.append_array(what)
	next.append_array(rest.slice(to))
	if next == _pages:
		return
	if PageOrder.put(canvas, what, to):
		refresh()
		_said("Moved" if what.size() == 1 else "%d pages moved" % what.size())


func _said(what: String) -> void:
	if assist == null or canvas.undo_stack.is_empty():
		return
	var c := canvas
	var step: Dictionary = c.undo_stack[-1]
	assist.notify_user(what, "Undo", func():
		if is_instance_valid(c) and not c.undo_stack.is_empty() and is_same(c.undo_stack[-1], step):
			c.undo()
	)


func _open_page_menu(i: int, anchor: Rect2) -> void:
	var what := _picked_list()
	if not _picked.has(_pages[i]):
		what.assign([_pages[i]])
	var items: Array = []
	if not _picking:
		items.append(["pick", "check", "Select"])
	items.append(["copy", "copy", "Copy"])
	if what.size() < _pages.size():
		items.append(["cut", "scissors", "Cut"])
	if not PageOrder.held.is_empty():
		items.append(["paste", "paste", _paste_name() + " After"])
	items.append(["dup", "drag_duplicate", "Duplicate"])
	items.append([])
	items.append(["turn", "rotate_cw", "Turn Right"])
	items.append(["turn_left", "rotate_ccw", "Turn Left"])
	items.append([])
	if i == 0:
		items.append(["before", "plus", "Add Page Before..."])
	items.append(["after", "plus", "Add Page After..."])
	items.append(["export", "share", "Export..."])
	if what.size() < _pages.size():
		items.append([])
		items.append(["!del", "trash", "Delete"])
	var s := PopupSheet.open(get_parent_control(), anchor, pal, items, [], "", "Page %d" % (i + 1) if what.size() == 1 else "%d Pages" % what.size())
	s.chosen.connect(func(id: String):
		if i >= _pages.size():
			return
		match id:
			"pick":
				_pick(i, true)
				_last_pick = i
				_set_picking(true)
				_show_page_foot()
				_count_pages()
			"paste": _paste_pages(i + 1)
			"before": _ask_sheet(i, anchor)
			"after": _ask_sheet(i + 1, anchor)
			_: _pages_do(id, what)
	)


func _pages_do(id: String, what: Array[NoteImage]) -> void:
	if id == "all":
		var all := _picked.size() == _pages.size()
		_picked.clear()
		if not all:
			for img in _pages:
				_picked[img] = true
		_show_page_foot()
		_count_pages()
		_list.queue_redraw()
		return
	if what.is_empty():
		return
	var n := "" if what.size() == 1 else "%d pages " % what.size()
	match id:
		"copy":
			PageOrder.copy(canvas, what)
			_set_picking(false)
			if assist != null:
				assist.notify_user("Page copied" if n == "" else n + "copied")
		"cut", "del":
			if what.size() >= _pages.size():
				if assist != null:
					assist.notify_user("One page has to stay")
				return
			if id == "cut":
				PageOrder.copy(canvas, what)
			if PageOrder.remove(canvas, what):
				_set_picking(false)
				refresh()
				_said("Page deleted" if n == "" and id == "del" else n + "deleted" if id == "del" else "Page cut" if n == "" else n + "cut")
		"dup":
			var got := PageOrder.duplicate_pages(canvas, what)
			_set_picking(false)
			refresh()
			_reveal_page(got)
			_said("Page duplicated" if n == "" else n + "duplicated")
		"turn", "turn_left":
			_turn_pages(what, 1 if id == "turn" else -1)
		"export":
			export_pages.emit(what)
			_set_picking(false)


var _turning := false


# The pages stay selected, so that another tap turns them on.
func _turn_pages(what: Array[NoteImage], quarters: int) -> void:
	if _turning:
		return
	_turning = true
	var c := canvas
	var got: Array = await PageOrder.turn(c, what, quarters)
	_turning = false
	if not is_instance_valid(c):
		return
	if c == canvas:
		refresh()
	if assist == null:
		return
	if got.size() < what.size():
		assist.notify_user("This PDF can't be turned" if got.is_empty() else "%d of %d pages turned, the others can't be" % [got.size(), what.size()])
	elif c == canvas:
		_said("Page turned" if got.size() == 1 else "%d pages turned" % got.size())


func _paste_name() -> String:
	return "Paste Page" if PageOrder.held.size() == 1 else "Paste %d Pages" % PageOrder.held.size()


func _paste_pages(at: int) -> void:
	var got := PageOrder.paste(canvas, at)
	refresh()
	_reveal_page(got)
	if not got.is_empty():
		_said("Page pasted" if got.size() == 1 else "%d pages pasted" % got.size())


func _ask_sheet(at: int, anchor: Rect2) -> void:
	var items: Array = []
	for e: Array in PageOrder.PAPERS:
		items.append([e[0], {"blank": "shape_rect", "lined": "list", "grid": "grid_large", "dots": "grip"}[e[0]], e[1]])
	if not PageOrder.held.is_empty():
		items.append_array([[], ["paste", "paste", _paste_name()]])
	var s := PopupSheet.open(get_parent_control(), anchor, pal, items, [], "", "Add Page")
	s.chosen.connect(func(id: String):
		if id == "paste":
			_paste_pages(at)
			return
		var img := PageOrder.add_sheet(canvas, at, id)
		if img == null:
			return
		refresh()
		canvas.jump_to_page(img)
		_reveal_page([img] as Array[NoteImage])
	)


func _reveal_page(list: Array[NoteImage]) -> void:
	if list.is_empty():
		return
	var i := _pages.find(list[0])
	await get_tree().process_frame
	await get_tree().process_frame
	var y := _page_pos(maxi(0, i)).y
	if y < _scroll.scroll_vertical or y + _page_cell.y > _scroll.scroll_vertical + _scroll.size.y:
		_scroll.scroll_vertical = roundi(y - (_scroll.size.y - _page_cell.y) * 0.4)


func _ask_columns(anchor: Rect2) -> void:
	var items: Array = []
	for e: Array in [[1, "One Column"], [2, "Two Columns"], [3, "Three Columns"], [4, "Four Columns"], [0, "Automatic"]]:
		items.append([str(e[0]), "check" if e[0] == page_columns else "blank", e[1]])
	var s := PopupSheet.open(get_parent_control(), anchor, pal, items)
	s.chosen.connect(func(id: String):
		page_columns = int(id)
		page_columns_changed.emit(page_columns)
		_layout(false)
		reveal_current()
	)


# Missing thumbnails come from the disk cache or are drawn in the background, two at a time.
func _request_pages() -> void:
	if tab != TAB_PAGES or not is_visible_in_tree():
		return
	var rg := _page_range()
	for i in range(rg.x, rg.y):
		if _page_jobs.size() >= 2:
			break
		var img := _pages[i]
		var pi := img.pdf_page_index
		var key := _page_key(img)
		var dark := _on_dark()
		if _page_jobs.has(key) or img.pdf_global_path == "":
			continue
		if dark:
			var none: bool = img.dark_look == NoteImage.Look.KEEP or PdfTwins.known(img.pdf_global_path, pi, canvas._dark_stamp) is bool
			if none and _page_tex.has(key) and (_page_tex[key] == null or _page_tex[key].has_meta("dark")):
				continue
			if not none and (canvas._dark_stamp != canvas._look_new or canvas._is_fresh(img) and img.dark_thumb != null or _twin_tex.has(key) and _twin_tex[key].get_meta("twin") == canvas._look_new):
				continue
		elif img.pdf_thumb != null or _page_tex.has(key):
			continue
		var path := img.pdf_global_path
		var owner_id := canvas.get_instance_id()
		var look := canvas._dark_look
		var stamp := canvas._dark_stamp
		var own := img.dark_look == NoteImage.Look.KEEP
		_page_jobs[key] = WorkerThreadPool.add_task(func():
			if dark and not own:
				var pic := PdfTwins.preview(path, pi, look, stamp)
				if not pic.is_empty():
					_page_mutex.lock()
					_page_done.append([owner_id, key, PdfTwins.texture(pic, true), stamp, {}])
					_page_mutex.unlock()
					return
			var im := PDFImporter.load_or_render_thumb_image(path, pi)
			var over := {}
			if dark and im != null and not im.is_empty():
				# Which parts keep their colors takes a larger picture to find out.
				if PdfLook.kept(path, pi) == null:
					PdfLook.look_at(path, pi, PDFImporter.render_page(path, pi, 1.4))
				over = PdfParts.layers(path, pi, im, func(f: String, n: int, _r: Rect2i) -> Image: return PDFImporter.render_page(f, n, PDFImporter.THUMB_SCALE))
			_page_mutex.lock()
			_page_done.append([owner_id, key, im, dark, over])
			_page_mutex.unlock()
		)
	if not _page_jobs.is_empty():
		set_process(true)


func _collect_pages() -> void:
	_page_mutex.lock()
	var done := _page_done
	_page_done = []
	_page_mutex.unlock()
	for d: Array in done:
		if _page_jobs.has(d[1]):
			WorkerThreadPool.wait_for_task_completion(_page_jobs[d[1]])
			_page_jobs.erase(d[1])
		if not is_instance_valid(canvas) or d[0] != canvas.get_instance_id():
			continue
		if _page_tex.size() > 160:
			_page_tex.clear()
		if _twin_tex.size() > 160:
			_twin_tex.clear()
		if d[2] is ImageTexture:
			_twin_tex[d[1]] = d[2]
			d[2].set_meta("twin", d[3])
			continue
		var tex: ImageTexture = NoteImage.make_mipmapped_texture(d[2]) if d[2] != null and not (d[2] as Image).is_empty() else null
		_page_tex[d[1]] = tex
		if tex != null and d[3]:
			tex.remove_meta("small")
			tex.set_meta("dark", [])
			canvas._with_layers(tex, d[4])
	if not done.is_empty():
		_request_pages()


# ---------------------------------------------------------------- Window

func _on_head_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_moving_window = ev.pressed
		_move_off = get_global_mouse_position() - global_position
	elif ev is InputEventMouseMotion and _moving_window:
		var area := get_parent_control()
		var p := get_global_mouse_position() - _move_off - area.global_position
		position = p.clamp(Vector2(8, 8), (area.size - size - Vector2(8, 8)).max(Vector2(8, 8)))


func _on_grip_input(ev: InputEvent, side: int) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_resizing = side
			_resize_from = Rect2(position, size)
			_resize_mouse = get_global_mouse_position()
		elif _resizing != 0:
			_resizing = 0
			size_changed.emit(size)
	elif ev is InputEventMouseMotion and _resizing != 0:
		var d := get_global_mouse_position() - _resize_mouse
		set_window_size(_resize_from.size + Vector2(d.x * side, d.y))
		if side < 0:
			position.x = _resize_from.end.x - size.x


func set_window_size(want: Vector2) -> void:
	var area := get_parent_control().size
	var s := want.clamp(Vector2(280, 260), (area - Vector2(16, 16)).max(Vector2(280, 260)))
	custom_minimum_size = s
	size = s
	position = position.clamp(Vector2(8, 8), (area - s - Vector2(8, 8)).max(Vector2(8, 8)))

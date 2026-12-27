extends PanelContainer
## The settings of the tool in hand. One window for every tool: a live sample on top, the
## settings below, split into tabs where there are many. Pinned, it stays open while writing
## and follows the tool, so changes can be tried out right away.

signal changed(key: String, value: Variant)
signal action(id: String)
signal pin_changed(on: bool)
signal restored(settings: Dictionary)    # everything about the pen goes back to this
signal resized_to(which: String, to: Vector2)
signal close_requested

const Motion := preload("res://motion.gd")
const TouchScroll := preload("res://touch_scroll.gd")
const InkSample := preload("res://ink_sample.gd")
const InkSheet := preload("res://ink_sheet.gd")
const PP := preload("res://tool_presets_panel.gd")
const SwatchRow := preload("res://swatch_row.gd")
const FineSlider := preload("res://fine_slider.gd")
const CurveEditor := preload("res://curve_editor.gd")
const Curves := preload("res://curves.gd")
const PopupSheet := preload("res://popup_sheet.gd")

const WIDTH := 356.0
const SIDE := 126.0                      # of the list of pages
const LARGE := Vector2(640, 700)
const LEAST := Vector2(340, 330)
## The pages of the brush editor, in groups.
const GROUPS := [
	["", [["pen", "Library"], ["quick", "Adjust"]]],
	["Shape", [["tip", "Tip"], ["edge", "Edges"], ["width", "Width"], ["tips", "Taper"]]],
	["Ink", [["color", "Color"], ["ink", "Ink"], ["mix", "Paint"], ["grain", "Texture"]]],
	["Behavior", [["inputs", "Pen Control"], ["vary", "Variation"], ["line", "Smoothing"], ["layers", "Layers"]]],
]
const TABS := {
	"pen": [["pen", "Library"], ["quick", "Adjust"], ["tip", "Tip"], ["edge", "Edges"], ["width", "Width"], ["tips", "Taper"], ["color", "Color"], ["ink", "Ink"], ["mix", "Paint"], ["grain", "Texture"], ["inputs", "Pen Control"], ["vary", "Variation"], ["line", "Smoothing"], ["layers", "Layers"]],
	"highlighter": [["pen", "Highlighter"], ["tip", "Tip"], ["vary", "Variation"], ["grain", "Texture"], ["inputs", "Pen Control"], ["line", "Smoothing"]],
}
const SIMPLE_TABS := {"pen": ["pen", "quick", "color", "line"], "highlighter": ["pen"]}
const TAB_HINTS := {"pen": "Ready-made and saved pens", "tip": "What the pen leaves behind", "quick": "The settings that matter most for this pen", "vary": "Everything random", "edge": "Soft, wet, rough and bleeding edges", "grain": "Paper that shows through", "ink": "Opacity, overlaps, ink flow and shine", "mix": "Water, thick paint, pigment and mixing", "inputs": "What pressure, tilt and speed change",
	"color": "Colors, gradients and how they change", "layers": "Several brushes in one pen", "width": "What makes the line thick or thin", "tips": "How a line begins and ends", "line": "Smoothing and shapes"}

## Which settings are on which page. What a brush can't do is left out.
const PARTS := {
	"tip": [["", ["threads", "pull", "swing", "flow", "fall", "whirl", "count", "thick", "spread", "sprout", "grow", "grow_turn", "curl", "fork", "tip", "stem", "gap", "size", "press", "line", "tile_len", "tile_h", "twist", "web", "web_amt", "web_ink", "web_all", "hard", "hatch_turn", "hatch_gap", "cross"]],
		["Broad Nib", ["nib", "nib_turn", "nib_thin", "rail"]], ["Bristles", ["streak", "hairs", "parch", "load", "lift", "dry", "fray"]], ["Angle", ["squash", "turn", "spin", "follow"]], ["Placing", ["dab", "snap", "amount", "density", "sides", "model", "offset"]]],
	"vary": [["Random", ["size_rand", "scatter", "amount_rand", "turn_rand", "flip"]], ["Growth", ["chaos"]], ["Accidents", ["blob", "drip", "drip_len", "drip_turn"]], ["Hand", ["pulse", "pulse_len", "wiggle", "wiggle_len"]]],
	"edge": [["", ["soft", "side"]], ["Wet", ["wet", "bleed", "feather", "seep"]], ["Dry", ["rough", "tear", "edge", "edge_len"]]],
	"grain": [["", ["tooth", "melt", "lead", "smear", "settle", "grit_size"]], ["Cut-Outs", ["paper", "paper_size", "paper_fix"]]],
	"mix": [["Water", ["water", "stay", "rewet"]], ["Surface", ["thin", "relief", "gloss", "knife", "lip", "skin", "weave"]], ["Pigment", ["cloud", "bloom", "split", "hair_tint"]], ["Mixing", ["pick", "paint", "drag", "blend", "spend", "keep"]]],
	"ink": [["", ["opacity", "build", "glaze", "deepen"]], ["Ink Flow", ["felt", "pool", "sheen", "skip"]], ["Shine", ["foil", "glitter"]], ["In the Second Color", ["glow", "halo", "core"]], ["", ["shadow"]]],
}

var pal: Dictionary = {}
var canvas: InkCanvas
var kind := ""
var preset_id := ""
var paper := Color(0.98, 0.97, 0.94)
var dark := false
var swatches: Array = []                 # the note's palette as hex values
var size_spec: Dictionary = {}
var size_value := 0.0
var mark := Callable()                   # (button, chosen): the app's look for a chosen option
var sample_of := Callable()              # returns the tool as a preset, for the sample
var shape_modes: Array = []              # [[mode, icon, name]]
var slot_count := 1
var separate := {}                       # which selection tools have their own button
var pinned := false
var simple := false                      # only the settings one needs every day
var my_shape := ""                       # the drawing last taken as a brush shape
var own_pens: Array = []                 # saved pens: [id, name, settings]
var _style_was := -1
var _mix_from: Array = []                # the two colors a mixed one came from
var _open_by := ""                       # the slider whose inputs are shown
var group_row: HFlowContainer

var _title: Label
var _btn_pin: Button
var _btn_more: Button
var _btn_mode: Button
var _sample: Control
var _tab_row: HFlowContainer
var _scroll: ScrollContainer
var _body: VBoxContainer
var _pad: MarginContainer
var _foot: HBoxContainer
var _tab := {}                           # last open tab per tool
var _sync_list: Array[Callable] = []
var _syncing := false
var _drag := Vector2.INF
static var _plain := StyleBoxEmpty.new()
var _thin := 0.0                         # size before a brush that needs a bigger one
var _cat := ""                           # which part of the pen library is shown
const Brush := preload("res://ink_brush.gd")
const TryPad := preload("res://try_pad.gd")
const ColorBoard := preload("res://color_board.gd")
const GradientBar := preload("res://gradient_bar.gd")

var recent_pens: Array = []              # names of ready-made pens used lately
var loved_pens: Array = []               # and of the favorites
var recent: Array = []                   # colors used before, as hex values
var _pad_view: TryPad
var _side: VBoxContainer                 # list of pages, in the large window
var _side_scroll: ScrollContainer
var _find: LineEdit                      # looks for settings and pens
var _find_box: Control
var _before_find := "pen"
var _btn_undo: Button
var _btn_redo: Button
var _btn_find: Button
var _grips: Array = []                   # corners to pull the window larger or smaller
var wins := {}                           # the size it was given: "large" and "small" -> Vector2
var _full := false                       # over the whole page, after a double tap on the title
var _pull := Vector2.INF
var _base_title := ""
var _origin := {}                        # the pen as it was before it was changed
var _origin_name := ""
var _origin_own := ""                    # its id, if it is one of one's own
var _hist := {}                          # tool -> [steps, place]
var _hist_timer: Timer
var _open_link := ""                     # the link whose curve is open, on the page for them
var _adding := ""                        # the setting that is about to get one
static var _link_clip: Array = []        # a copied link: [input, amount, bend, curve]
static var _page_clip: Array = []        # a copied page: [page, settings]
var _cw := WIDTH - 46.0                  # room for the content
var _layer := -1                         # the layer that is being edited, -1 for the pen itself
var _aim := "1"                          # what the color board changes: "1", "2" or "g" for the gradient


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size.x = WIDTH
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.mouse_default_cursor_shape = Control.CURSOR_MOVE
	head.add_theme_constant_override("separation", 2)
	head.gui_input.connect(_on_head_input)
	v.add_child(head)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 16)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_title)
	_btn_undo = _head_btn(head, "undo", "Undo", func(): _step_back(-1))
	_btn_redo = _head_btn(head, "redo", "Redo", func(): _step_back(1))
	_btn_find = _head_btn(head, "search", "Find Settings and Pens", _toggle_find)
	_btn_mode = _head_btn(head, "settings", "", func(): action.emit("mode"))
	_btn_more = _head_btn(head, "more_horizontal", "More", func(): action.emit("menu"))
	_btn_pin = _head_btn(head, "pin", "Keep open", func(): set_pinned(not pinned))
	_head_btn(head, "close", "Close", func(): close_requested.emit())

	group_row = HFlowContainer.new()
	group_row.add_theme_constant_override("h_separation", 4)
	group_row.add_theme_constant_override("v_separation", 4)
	group_row.visible = false
	v.add_child(group_row)

	_pad_view = TryPad.new()
	_sample = _pad_view
	v.add_child(_sample)

	_find = LineEdit.new()
	_find.placeholder_text = "Find settings and pens"
	_find.clear_button_enabled = true
	_find.custom_minimum_size.y = 36
	_find.visible = false
	_find.text_changed.connect(func(_t: String): _look_for())
	v.add_child(_find)

	_tab_row = HFlowContainer.new()
	_tab_row.add_theme_constant_override("h_separation", 3)
	_tab_row.add_theme_constant_override("v_separation", 3)
	v.add_child(_tab_row)

	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 10)
	v.add_child(mid)
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 2)
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side_scroll = ScrollContainer.new()
	_side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_side_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_side_scroll.custom_minimum_size.x = SIDE
	_side_scroll.add_child(_side)
	mid.add_child(_side_scroll)
	TouchScroll.attach(_side_scroll)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mid.add_child(_scroll)
	TouchScroll.attach(_scroll)
	_foot = HBoxContainer.new()
	_foot.add_theme_constant_override("separation", 6)
	v.add_child(_foot)
	_hist_timer = Timer.new()
	_hist_timer.one_shot = true
	_hist_timer.wait_time = 0.4
	_hist_timer.timeout.connect(_note_step)
	add_child(_hist_timer)
	changed.connect(func(_k: String, _v: Variant): _hist_timer.start())
	var over := Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(over)
	for right in [true, false]:
		over.add_child(_grip(right))
	over.resized.connect(_place_grips)


func _head_btn(box: Control, icon: String, tip: String, cb: Callable) -> Button:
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
	if pinned == on:
		return
	pinned = on
	_btn_pin.flat = not on
	if mark.is_valid():
		mark.call(_btn_pin, on)
	_btn_pin.tooltip_text = "Unpin" if on else "Keep open"
	pin_changed.emit(on)


# Dragging the title moves the window, and a window placed by hand should stay. A double tap makes the
# brush editor as large as the page and back.
func _on_head_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.double_click and _can_resize():
			_drag = Vector2.INF
			_full = not _full
			show_tool(kind, _base_title)
			refit()
			return
		_drag = get_global_mouse_position() - global_position if ev.pressed else Vector2.INF
	elif ev is InputEventMouseMotion and _drag != Vector2.INF:
		var to := get_global_mouse_position() - _drag
		if not pinned:
			if to.distance_to(global_position) < 8.0:
				return
			set_pinned(true)
		global_position = to
		keep_inside()


# ---------------------------------------------------------------- Size

func _can_resize() -> bool:
	return kind in ["pen", "highlighter"]


func _which() -> String:
	return "large" if _large() else "small"


# How large the brush editor is. Without a size of its own it leaves the toolbar free.
func _window() -> Vector2:
	var area := get_parent_control().size - Vector2(12, 12)
	var least := LEAST.min(area)
	if _full:
		return area
	var own: Vector2 = wins.get(_which(), Vector2.ZERO)
	if own.x > 0.0:
		return own.clamp(least, area)
	return Vector2(LARGE.x if _large() else WIDTH, minf(LARGE.y, _room_now())).clamp(least, area)


func _grip(right: bool) -> Control:
	var g := Control.new()
	g.custom_minimum_size = Vector2(30, 30)
	g.size = Vector2(30, 30)
	g.mouse_filter = Control.MOUSE_FILTER_STOP
	g.mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE if right else Control.CURSOR_BDIAGSIZE
	g.tooltip_text = "Drag to resize"
	g.draw.connect(func():
		var c := Color(pal.get("text", Color.WHITE), 0.75 if _pull != Vector2.INF else 0.4)
		for i in 3:
			var d := 4.0 + i * 4.5
			var at := g.size - Vector2(4, 4)
			var a := at - Vector2(d, 0)
			var b := at - Vector2(0, d)
			if not right:
				a.x = g.size.x - a.x
				b.x = g.size.x - b.x
			g.draw_line(a, b, c, 1.6, true)
	)
	g.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			g.accept_event()
			if ev.double_click:
				wins.erase(_which())
				resized_to.emit(_which(), Vector2.ZERO)
				_full = false
				_pull = Vector2.INF
				show_tool(kind, _base_title)
				refit()
			elif ev.pressed:
				_pull = g.get_global_transform() * ev.position
				_full = false
				set_meta("pull_from", Rect2(position, size))
				if not pinned:
					set_pinned(true)
			elif _pull != Vector2.INF:
				_pull = Vector2.INF
				resized_to.emit(_which(), wins.get(_which(), size))
				_fit_room()
			g.queue_redraw()
		elif ev is InputEventMouseMotion and _pull != Vector2.INF:
			g.accept_event()
			_pull_to(g.get_global_transform() * ev.position - _pull, right)
	)
	_grips.append([g, right])
	return g


func _pull_to(by: Vector2, right: bool) -> void:
	var from: Rect2 = get_meta("pull_from")
	var area := get_parent_control().size
	var most := Vector2((area.x - 6.0 - from.position.x) if right else (from.end.x - 6.0), area.y - 6.0 - from.position.y)
	var to := (from.size + Vector2(by.x if right else -by.x, by.y)).clamp(LEAST.min(most), most)
	wins[_which()] = to
	# The list of pages comes and goes with the width.
	if _side_scroll.visible != (to.x >= 560.0 and _large()):
		show_tool(kind, _base_title)
	elif absf(_room_for(to.x) - _cw) > 50.0:
		_fit_room()
	refit()
	if not right:
		position.x = from.end.x - size.x


func _place_grips() -> void:
	for e: Array in _grips:
		var g: Control = e[0]
		var in_it := g.get_parent_control().size
		# The corner of the window is a little outside of its content.
		g.position = Vector2(in_it.x - 20.0 if e[1] else -10.0, in_it.y - 20.0)


func _room_for(w: float) -> float:
	return floorf((w - (SIDE + 52.0 if w >= 560.0 and _large() else 46.0)) / 10.0) * 10.0


# Fills the page anew for the room there is now.
func _fit_room() -> void:
	var cw := _room_for(_window().x)
	if cw != _cw:
		_cw = cw
		var at := _scroll.scroll_vertical
		_build()
		refit()
		_scroll.set_deferred("scroll_vertical", at)


func keep_inside() -> void:
	var area := get_parent_control().size
	position = position.clamp(Vector2(6, 6), (area - size - Vector2(6, 6)).max(Vector2(6, 6)))


# ---------------------------------------------------------------- Contents

func show_tool(p_kind: String, title: String) -> void:
	if kind != p_kind:
		_origin = {}
		_open_link = ""
		_adding = ""
	kind = p_kind
	_title.text = title
	_base_title = title
	_btn_more.visible = kind not in ["size", "group"]
	var tabs: Array = TABS.get(kind, [])
	_btn_mode.visible = not tabs.is_empty()
	if simple:
		tabs = tabs.filter(func(t: Array) -> bool: return t[0] in SIMPLE_TABS[kind])
	_btn_mode.flat = simple
	mark.call(_btn_mode, not simple)
	_btn_mode.tooltip_text = "Show All Settings" if simple else "Show Fewer Settings"
	for b: Button in [_btn_undo, _btn_redo]:
		b.visible = _can_resize()
	_btn_find.visible = kind == "pen"
	for e: Array in _grips:
		e[0].visible = _can_resize()
	var win := _window() if _can_resize() else Vector2(WIDTH, 0)
	var large := _large() and win.x >= 560.0
	_cw = _room_for(win.x) if _can_resize() else WIDTH - 46.0
	_scroll.custom_minimum_size.x = 0.0
	_tab_row.visible = tabs.size() > 1 and not large
	_side_scroll.visible = large
	for box: Control in [_tab_row, _side]:
		for ch in box.get_children():
			box.remove_child(ch)
			ch.queue_free()
	if tabs.is_empty():
		_layer = -1
	else:
		if not tabs.any(func(t: Array) -> bool: return t[0] == _tab.get(kind, "")) and not (kind == "pen" and _tab.get(kind, "") in ["find", "new"]):
			_tab[kind] = tabs[0][0]
		for g: Array in GROUPS:
			var mine: Array = (g[1] as Array).map(func(t: Array) -> Array: return t).filter(func(t: Array) -> bool: return tabs.any(func(x: Array) -> bool: return x[0] == t[0]))
			if large and g[0] != "" and not mine.is_empty():
				var l := Label.new()
				l.text = g[0]
				l.add_theme_font_size_override("font_size", 11)
				l.modulate.a = 0.5
				l.custom_minimum_size.y = 22
				l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
				_side.add_child(l)
			for t: Array in mine:
				var name: String = tabs.filter(func(x: Array) -> bool: return x[0] == t[0])[0][1]
				var b := Button.new()
				b.text = name
				b.focus_mode = Control.FOCUS_NONE
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.custom_minimum_size = Vector2(0, 36.0 if UiIcons.touch_ui() else 30.0)
				b.add_theme_font_size_override("font_size", 14 if large else (13 if tabs.size() < 7 else 12))
				if large:
					b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				b.tooltip_text = TAB_HINTS.get(t[0], "")
				b.pressed.connect(func(): go_to(t[0]))
				b.set_meta("tab", t[0])
				# A dot for pages where something is not as it was.
				b.draw.connect(func():
					if b.get_meta("changed", false):
						b.draw_circle(Vector2(b.size.x - (9.0 if large else 5.0), b.size.y * 0.5 if large else 5.0), 3.0 if large else 2.5, Color(pal.get("accent", Color.SKY_BLUE), 1.0), true, -1.0, true)
				)
				(_side if large else _tab_row).add_child(b)
	_build()


func go_to(page: String) -> void:
	if page != "find" and _find.visible:
		_find.visible = false
		_find.text = ""
	_tab[kind] = page
	_build()
	refit()


## How much height there is beside the toolbar, or 0 for all of the window.
var room := 0.0


func _room_now() -> float:
	var all := get_parent_control().size.y - 12.0
	return clampf(room, 300.0, all) if room > 0.0 else all


# The brush editor gets a large window where there is room for one.
func _large() -> bool:
	return kind in ["pen", "highlighter"] and not simple and get_parent_control() != null and get_parent_control().size.x >= 760.0 and _room_now() >= 500.0


# Finished pages, the last used one at the end. Opening the window again or going back to a tab
# only has to show the current values.
var _pages := {}
var _foot_for := ""


# Everything a page is built from. The values its controls show are not part of it.
func _page_key() -> int:
	var c := canvas
	if _tab.get(kind, "") == "inputs":
		return hash([_cw, _layer, _adding, _open_link, _links_key(), kind, pal, dark, UiIcons.touch_ui(), Curves.own, _link_clip.is_empty()])
	var more: Array = (canvas.pen_look.get("more", []) as Array).map(func(l: Dictionary) -> Array: return [l.get("body", 0), l.has("off"), l.has("under"), l.has("art")])
	return hash([_cw, _layer, more, _aim if _tab.get(kind, "") == "color" else "", simple, own_pens if _cat == "Mine" else (recent_pens if _cat == "Recent" else (loved_pens if _cat == "Favorites" else [])), loved_pens.is_empty(), recent_pens.is_empty(), kind, preset_id, _tab.get(kind, ""), _cat if _tab.get(kind, "") == "pen" else "", _find.text if _tab.get(kind, "") == "find" else "", Brush.Own.list("paper") if _tab.get(kind, "") == "grain" else [], Brush.Own.list("tip") if _tab.get(kind, "") == "tip" else [], _page_clip.is_empty() or _page_clip[0] != _tab.get(kind, ""), pal, paper, dark, swatches, size_spec, separate, shape_modes, get_theme_default_font(),
		c.line_shape_mode if kind == "shape" else "", UiIcons.current_icon_set, UiIcons.touch_ui(),
		[my_shape, c.pen_look.has("art"), c.hl_look.has("art"), c._safe_color(c.color_index) if _tab.get(kind, "") != "color" else 0, c.nib_angle_deg, c.ink_color2 if _tab.get(kind, "") != "color" else "", PP.min_pressure, PP.pressure_on, PP.dash_scale, PP.gap_scale] if kind in ["pen", "highlighter"] else []])


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for k in _pages:
			var p: Control = _pages[k]["pad"]
			if is_instance_valid(p) and p.get_parent() == null:
				p.free()


func _build() -> void:
	var key := _page_key()
	var known := _pages.has(key)
	var stays: bool = known and _pages[key]["pad"] == _pad
	if _pad != null and not stays:
		_scroll.remove_child(_pad)
	if known:
		var pg: Dictionary = _pages[key]
		_pages.erase(key)
		_pages[key] = pg
		_pad = pg["pad"]
		_body = pg["body"]
		_sync_list = pg["sync"]
	else:
		_sync_list = []
		_body = VBoxContainer.new()
		_body.add_theme_constant_override("separation", 7)
		_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Room for the scroll bar, so it never lies on the values.
		_pad = MarginContainer.new()
		_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pad.add_child(_body)
	if not stays:
		_scroll.add_child(_pad)
	_scroll.scroll_vertical = 0
	for b in _tab_row.get_children() + _side.get_children():
		if b is Button:
			mark.call(b, b.get_meta("tab") == _tab.get(kind, ""))
	if not known:
		_fill_page()
		_pages[key] = {"pad": _pad, "body": _body, "sync": _sync_list}
		if _pages.size() > 13:
			var oldest: int = _pages.keys()[0]
			(_pages[oldest]["pad"] as Control).queue_free()
			_pages.erase(oldest)
	_renew_foot()
	_sample.visible = kind in ["pen", "highlighter", "hull_highlighter", "shape", "eraser", "text"]
	sync()


# The buttons at the bottom, which are others for a pen of one's own.
func _renew_foot() -> void:
	var foot := "%s %d" % [kind, hash([pal, UiIcons.current_icon_set, _origin_own])]
	if foot != _foot_for:
		_foot_for = foot
		_fill_foot()
	_foot.visible = _foot.get_child_count() > 0


func _fill_page() -> void:
	match kind:
		"pen", "highlighter":
			match str(_tab[kind]):
				"pen":
					if kind == "pen":
						_pen_main()
					else:
						_highlighter()
				"tip": _pen_tip()
				"quick": _pen_quick()
				"edge": _params("edge")
				"vary": _params("vary")
				"grain": _pen_grain()
				"ink": _params("ink")
				"mix": _params("mix")
				"inputs": _pen_inputs()
				"find": _found()
				"new": _new_pen()
				"color": _pen_color()
				"layers": _pen_layers()
				"width": _pen_width()
				"tips": _pen_tips()
				"line": _pen_line()
		"hull_highlighter": _area_highlighter()
		"shape": _shape()
		"eraser": _eraser()
		"lasso_eraser": _lasso_eraser()
		"select": _select()
		"text": _size_row()
		"size":
			_size_row()


func _fill_foot() -> void:
	for ch in _foot.get_children():
		_foot.remove_child(ch)
		ch.queue_free()
	if _can_resize():
		_foot_gap()
	if kind == "size":
		_foot_btn("trash", "Remove", "size_remove")
		_foot_btn("plus", "New", "size_add")
		_foot_btn("check", "Done", "size_done")
	if kind in ["pen", "highlighter", "hull_highlighter", "shape", "eraser", "text", "select"]:
		if _origin_own != "" and kind == "pen":
			_foot_btn("check", "Save Changes", "update_pen:" + _origin_own).set_meta("saves", true)
			_foot_btn("star", "Save as New", "save_preset")
		else:
			_foot_btn("star", "Save as Preset", "save_preset")
		_foot_btn("grid_large", "Presets", "presets")
	if _can_resize():
		_foot_gap()


# Room for the corners the window is resized with.
func _foot_gap() -> void:
	var c := Control.new()
	c.custom_minimum_size.x = 14
	_foot.add_child(c)


func _foot_btn(icon: String, text: String, id: String) -> Button:
	var b := Button.new()
	UiIcons.apply_centered(b, icon, 15.0, text, 13)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 38)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func(): action.emit(id))
	b.clip_text = true
	_foot.add_child(b)
	return b


## Fits the height to the content, up to what the screen has room for. The brush editor has a size of
## its own.
func refit() -> void:
	var want := _body.get_combined_minimum_size().y if _body != null else 0.0
	if _can_resize():
		var win := _window()
		custom_minimum_size = win
		# While it is pulled, the page inside may be wider than the window for a moment.
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if _pull != Vector2.INF else ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.custom_minimum_size.y = 0.0
		_side_scroll.custom_minimum_size.y = 0.0
		_scroll.custom_minimum_size.y = maxf(60.0, win.y - _height_of_rest())
		_side_scroll.custom_minimum_size.y = _scroll.custom_minimum_size.y
		if simple and not wins.has(_which()) and not _full:
			# Nothing to scroll, nothing to fill.
			custom_minimum_size.y = 0.0
			_scroll.custom_minimum_size.y = minf(_scroll.custom_minimum_size.y, maxf(want, 90.0))
	else:
		custom_minimum_size = Vector2(WIDTH, 0)
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.custom_minimum_size.y = minf(want, clampf(_room_now() + 28.0 - _height_of_rest() - 40.0, 90.0, 380.0))
	_scroll.visible = want > 0.0
	_pad.add_theme_constant_override("margin_right", 12 if want > _scroll.custom_minimum_size.y + 1.0 else 0)
	reset_size()
	if visible:
		keep_inside()


# Everything but the scrolling part.
func _height_of_rest() -> float:
	var h := 0.0
	var v: VBoxContainer = _scroll.get_parent().get_parent()
	var n := 0
	for ch: Control in v.get_children():
		if ch.visible:
			n += 1
			if ch != _scroll.get_parent():
				h += ch.get_combined_minimum_size().y
	return h + (n - 1) * v.get_theme_constant("separation") + get_theme_stylebox("panel").get_minimum_size().y


## Shows the values the canvas has now.
func sync() -> void:
	if canvas == null or not is_instance_valid(canvas):
		return
	if _can_resize():
		_find_origin()
		_renew_foot()
	_syncing = true
	for f in _sync_list:
		f.call()
	_syncing = false
	for b in _side.get_children() + _tab_row.get_children():
		if b is Button:
			var on := _page_changed(b.get_meta("tab"))
			if b.get_meta("changed", false) != on:
				b.set_meta("changed", on)
				b.queue_redraw()
	_show_steps()
	if kind == "pen":
		_title.text = _origin_name if _origin_name != "" else _base_title
	refresh_sample()


func refresh_sample() -> void:
	if not _sample.visible or not sample_of.is_valid():
		return
	var p: Dictionary = sample_of.call()
	var h := 62.0
	if _can_resize():
		var win := _window()
		h = clampf(win.y * 0.17, 62.0, 320.0) if win.y >= 480.0 else 62.0
	elif kind == "hull_highlighter" or (kind == "shape" and canvas.line_shape_mode != "line"):
		h = 92.0
	if not is_equal_approx(_sample.custom_minimum_size.y, h):
		_sample.custom_minimum_size.y = h
	_pad_view.pal = pal
	_pad_view.paper = paper
	_pad_view.dark = dark
	_pad_view.can_draw = kind in ["pen", "highlighter"]
	_pad_view.mouse_default_cursor_shape = Control.CURSOR_CROSS if _pad_view.can_draw else Control.CURSOR_ARROW
	_pad_view.original = _with_origin(p) if _can_resize() and _any_change() else {}
	_pad_view.show_preset(p)


func _emit(key: String, v: Variant) -> void:
	if _syncing:
		return
	if key.begins_with("look:"):
		_set_look({key.substr(5): v})
		if key == "look:body":
			# On a thin pen one could not see any of it.
			if kind != "pen" or _layer >= 0:
				pass
			elif int(v) > 0 and size_value < 6.0:
				_thin = size_value
				changed.emit("_size", 9.0)
			elif int(v) == 0 and _thin > 0.0:
				changed.emit("_size", _thin)
				_thin = 0.0
	elif key.begins_with("mix:"):
		var mix := canvas.width_mix.duplicate()
		mix[key.substr(4)] = v
		changed.emit("width_mix", mix)
	else:
		changed.emit(key, v)


func _value_of(key: String) -> float:
	if key == "_size":
		return size_value
	if key.begins_with("look:"):
		return Brush.value(_look(), key.substr(5))
	if key.begins_with("mix:"):
		return float(canvas.width_mix.get(key.substr(4), 0.0))
	return float(canvas.get(key))


func _look_key() -> String:
	return "hl_look" if kind == "highlighter" else "pen_look"


## The brush that is being edited: the pen's own or one of its layers.
func _look() -> Dictionary:
	var l: Dictionary = canvas.get(_look_key())
	if _layer >= 0 and kind == "pen":
		var more: Array = l.get("more", [])
		if _layer < more.size():
			return more[_layer]
		_layer = -1
	return l


func _set_look(with: Dictionary) -> void:
	var look := _look().duplicate()
	look.merge(with, true)
	_put_look(look)


func _put_look(look: Dictionary) -> void:
	if _layer >= 0 and kind == "pen":
		var whole: Dictionary = canvas.pen_look.duplicate()
		var more: Array = (whole.get("more", []) as Array).duplicate()
		more[_layer] = look
		whole["more"] = more
		look = whole
	changed.emit(_look_key(), Brush.tidy(look))


# ---------------------------------------------------------------- Building blocks

func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.modulate.a = 0.6
	_body.add_child(l)
	return l


func _hint(text_of: Callable) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = _cw - 6.0
	l.add_theme_font_size_override("font_size", 12)
	l.modulate.a = 0.65
	_body.add_child(l)
	_sync_list.append(func(): l.text = text_of.call())
	return l


func _when(c: Control, cond: Callable) -> void:
	_sync_list.append(func():
		var on: bool = cond.call()
		if c.visible != on:
			c.visible = on
			refit.call_deferred()
	)


static func _pct(v: float) -> String:
	return _trim(v * 100.0, 1) + "%"


# A number without zeros at its end.
static func _trim(v: float, most: int) -> String:
	var t := ("%." + str(most) + "f") % v
	return t.rstrip("0").rstrip(".") if "." in t else t


static func _signed(v: float) -> String:
	return ("+" if v > 0.0 else "") + _pct(v)


# How far a slider goes with one step: [while dragging, at its finest].
static func _steps(step: float) -> Array:
	if step <= 0.021:
		return [0.005, 0.001]
	return [step / 5.0, maxf(step / 50.0, 0.001)]


func _slider(text: String, key: String, lo: float, hi: float, step: float, fmt := Callable(), parent: Control = null) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	(parent if parent != null else _body).add_child(row)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 92 if _cw < 400.0 else 128
	l.clip_text = _cw < 400.0
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(l)
	var f := fmt if fmt.is_valid() else _pct
	var whole := key.begins_with("look:") and Brush.PARAMS.has(key.substr(5)) and Brush.PARAMS[key.substr(5)][4] is int
	var s := FineSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 1.0 if whole else _steps(step)[1]
	s.coarse = 1.0 if whole else _steps(step)[0]
	s.set_meta("nudge", s.coarse)
	s.tint = pal.get("text", Color.WHITE)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(70, 34)
	row.add_child(UiIcons.make_slider_step_button(s, -1.0))
	row.add_child(s)
	row.add_child(UiIcons.make_slider_step_button(s, 1.0))
	var val := _value_label(row, s, f)
	s.value_changed.connect(func(v: float):
		val.text = f.call(v)
		_emit(key, v)
	)
	var acc := Color(pal.get("accent", Color.SKY_BLUE), 1.0)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	l.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.double_click:
			var was := _origin_value(key)
			if is_nan(was) and key.begins_with("look:"):
				was = float(Brush.PARAMS[key.substr(5)][4])
			if not is_nan(was):
				s.value = was
	)
	_sync_list.append(func():
		var v := _value_of(key)
		s.set_value_no_signal(v)
		val.text = f.call(v)
		var was := _origin_value(key)
		s.set_origin(was)
		var other := not is_nan(was) and absf(was - v) > 0.0015
		if other != l.has_theme_color_override("font_color"):
			if other:
				l.add_theme_color_override("font_color", acc)
			else:
				l.remove_theme_color_override("font_color")
	)
	return row


# The number at the end of a slider. A tap on it allows typing one.
func _value_label(row: Control, s: FineSlider, f: Callable, small := false) -> Label:
	var val := Label.new()
	val.custom_minimum_size.x = 52
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.mouse_filter = Control.MOUSE_FILTER_STOP
	val.mouse_default_cursor_shape = Control.CURSOR_IBEAM
	val.tooltip_text = "Tap to type a value"
	if small:
		val.add_theme_font_size_override("font_size", 12)
	row.add_child(val)
	s.fine_changed.connect(func(on: bool): val.modulate = Color(pal.get("accent", Color.SKY_BLUE), 1.0) if on else Color.WHITE)
	val.gui_input.connect(func(ev: InputEvent):
		if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed) or not Rect2(Vector2.ZERO, val.size).has_point(ev.position):
			return
		# What is shown may be a hundredth of a percent or a part of a turn.
		var probe := lerpf(s.min_value, s.max_value, 0.73)
		var shown := _number_in(f.call(probe))
		var part := 1.0
		for x: float in [0.01, 1.0 / 360.0]:
			if absf(shown * x - probe) < absf(shown * part - probe):
				part = x
		var e := LineEdit.new()
		e.text = _trim(s.value / part, 2)
		e.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		e.custom_minimum_size = Vector2(val.size.x + 6.0, 0)
		e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
		e.select_all_on_focus = true
		e.add_theme_font_size_override("font_size", 13)
		row.add_child(e)
		row.move_child(e, val.get_index())
		val.visible = false
		e.grab_focus()
		var done := [false]
		var end := func(take: bool):
			if done[0]:
				return
			done[0] = true
			if take and e.text.strip_edges() != "":
				s.value = clampf(_number_in(e.text) * part, s.min_value, s.max_value)
			val.visible = true
			e.queue_free()
		e.text_submitted.connect(func(_t: String): end.call(true))
		e.focus_exited.connect(func(): end.call(true))
	)
	return val


static func _number_in(t: String) -> float:
	var out := ""
	for ch in t.replace(",", "."):
		if ch in "0123456789." or (ch == "-" and out == ""):
			out += ch
	return out.to_float()


# ---------------------------------------------------------------- What was changed

func _find_origin() -> void:
	if kind != "pen":
		if _origin.is_empty():
			_origin = _now_settings()
		return
	var i := _current_style()
	if i >= 0:
		if _origin_name != PenDynamics.STYLES[i]["name"] or _origin_own != "":
			_take_origin(PenDynamics.STYLES[i], PenDynamics.STYLES[i]["name"], "")
	elif preset_id != "" and _origin_own != preset_id:
		for p: Array in own_pens:
			if p[0] == preset_id:
				_take_origin(p[2], p[1], p[0])
	if _origin.is_empty():
		_origin = _now_settings()
		_origin_name = ""


func _take_origin(st: Dictionary, name: String, own: String) -> void:
	_origin = style_keys.duplicate()
	for k: String in st:
		_origin[k] = st[k]
	for k in ["name", "cat", "also", "tip", "color_index", "color_hex", "pressure_points"]:
		_origin.erase(k)
	_origin["pen_look"] = Brush.tidy(_origin.get("pen_look", {}))
	_origin_name = name
	_origin_own = own


var style_keys := {}                     # what a pen that doesn't say anything else is like


func _now_settings() -> Dictionary:
	var st: Dictionary = (sample_of.call().get("settings", {}) as Dictionary).duplicate() if sample_of.is_valid() else {}
	for k in ["color_index", "color_hex", "highlighter_color_index"]:
		st.erase(k)
	return st


# The look before the changes, of the layer that is being edited. Null if there was no such layer.
func _origin_look() -> Variant:
	var l: Variant = _origin.get(_look_key())
	if l is Dictionary and _layer >= 0 and kind == "pen":
		var more: Array = l.get("more", [])
		return more[_layer] if _layer < more.size() else null
	return l


func _origin_value(key: String) -> float:
	if key.begins_with("look:"):
		var l: Variant = _origin_look()
		return Brush.value(l, key.substr(5)) if l is Dictionary else NAN
	if key.begins_with("mix:"):
		return float((_origin.get("width_mix", {}) as Dictionary).get(key.substr(4), 0.0)) if _origin.has("width_mix") else NAN
	var v: Variant = _origin.get("brush_size" if kind == "pen" else "highlighter_size") if key == "_size" else _origin.get(key)
	return float(v) if v is float or v is int else NAN


const PAGE_LOOK := {"tip": ["body", "shape", "shape_b", "tile", "print", "cap", "web_kind", "craft"], "grain": ["grit_kind", "paper_kind"], "color": ["tint", "across", "marble", "mix", "hue", "sat", "val", "hue_rand", "sat_rand", "val_rand", "hue_each", "sat_each", "val_each"]}
const PAGE_SETTINGS := {"width": ["use_pressure", "width_dynamics_strength", "min_pressure_scale", "width_response", "width_dynamics_mode", "nib_angle_deg", "pressure_curve_mode"], "tips": ["stroke_taper_mode", "stroke_taper_strength", "stroke_taper_length"],
	"line": ["smoothing", "smoothing_algorithm", "end_catchup_strength", "line_cleanup"], "color": ["ink_effect"], "pen": []}


func _page_changed(page: String) -> bool:
	if _origin.is_empty():
		return false
	for k: String in PAGE_SETTINGS.get(page, []):
		var was := _origin_value(k)
		if not is_nan(was) and absf(was - float(canvas.get(k))) > 0.0015:
			return true
	var l := _look()
	var o: Variant = _origin_look()
	if page == "layers":
		return kind == "pen" and hash((canvas.pen_look as Dictionary).get("more", [])) != hash((_origin.get("pen_look", {}) as Dictionary).get("more", []))
	if not o is Dictionary:
		return false
	if page == "inputs":
		return hash(l.get("by", {})) != hash((o as Dictionary).get("by", {}))
	var keys: Array = (PAGE_LOOK.get(page, []) as Array).duplicate()
	for g: Array in PARTS.get(page, []):
		keys.append_array(g[1])
	for k: String in keys:
		if absf(Brush.value(l, k) - Brush.value(o, k)) > 0.0015:
			return true
	for k: String in {"grain": ["grit_own"], "tip": ["print_own", "art"], "color": ["grad"]}.get(page, []):
		if hash(l.get(k)) != hash((o as Dictionary).get(k)):
			return true
	return false


func _any_change() -> bool:
	if _origin.is_empty():
		return false
	if hash(canvas.get(_look_key())) != hash(_origin.get(_look_key(), {})):
		return true
	return PAGE_SETTINGS.keys().any(func(p: String) -> bool: return _page_changed(p))


func _with_origin(p: Dictionary) -> Dictionary:
	var out := p.duplicate()
	var st: Dictionary = (p.get("settings", {}) as Dictionary).duplicate()
	st.merge(_origin, true)
	out["settings"] = st
	return out


# ---------------------------------------------------------------- Steps back and forth

func _note_step() -> void:
	if canvas == null or not is_instance_valid(canvas) or not _can_resize():
		return
	var st := _now_settings()
	var h: Array = _hist.get(kind, [[], -1])
	if h[1] >= 0 and hash(h[0][h[1]][0]) == hash(st):
		return
	h[0] = (h[0] as Array).slice(0, h[1] + 1)
	h[0].append([st, _origin, _origin_name, _origin_own])
	if h[0].size() > 80:
		h[0].pop_front()
	h[1] = h[0].size() - 1
	_hist[kind] = h
	_show_steps()


func _step_back(by: int) -> void:
	if not _hist_timer.is_stopped():
		_hist_timer.stop()
		_note_step()
	var h: Array = _hist.get(kind, [[], -1])
	var to: int = h[1] + by
	if to < 0 or to >= h[0].size():
		return
	h[1] = to
	_layer = -1 if _layer >= ((h[0][to][0].get("pen_look", {}) as Dictionary).get("more", []) as Array).size() else _layer
	_origin = h[0][to][1]
	_origin_name = h[0][to][2]
	_origin_own = h[0][to][3]
	restored.emit(h[0][to][0])
	_build()
	refit()


func _show_steps() -> void:
	if not _can_resize():
		return
	if not _hist.has(kind):
		_note_step()
		return
	var h: Array = _hist[kind]
	_btn_undo.disabled = h[1] <= 0
	_btn_redo.disabled = h[1] >= h[0].size() - 1
	for b in _foot.get_children():
		if b is Button and b.has_meta("saves"):
			b.disabled = not _any_change()


# ---------------------------------------------------------------- Finding things

func _toggle_find() -> void:
	_find.visible = not _find.visible
	if _find.visible:
		if _tab.get(kind, "") != "find":
			_before_find = _tab.get(kind, "pen")
		refit()
		_find.grab_focus()
	else:
		_find.text = ""
		if _tab.get(kind, "") == "find":
			go_to(_before_find)
		else:
			refit()


var _find_wait := 0


func _look_for() -> void:
	_find_wait += 1
	var mine := _find_wait
	await get_tree().create_timer(0.18).timeout
	if mine != _find_wait or not _find.visible:
		return
	if _find.text.strip_edges() == "":
		if _tab.get(kind, "") == "find":
			_tab[kind] = _before_find
	else:
		if _tab.get(kind, "") != "find":
			_before_find = _tab.get(kind, "pen")
		_tab[kind] = "find"
	_build()
	refit()


func _found() -> void:
	var q := _find.text.strip_edges().to_lower()
	var hits := []
	for page: String in PARTS:
		for g: Array in PARTS[page]:
			for k: String in g[1]:
				var p: Array = Brush.PARAMS[k]
				var at := 0 if str(p[0]).to_lower().begins_with(q) else (1 if q in str(p[0]).to_lower() else (2 if q in str(p[5]).to_lower() else 9))
				if at < 9 and _can(k):
					hits.append([at, hits.size(), page, k])
	hits.sort()
	var pages: Array = TABS[kind].filter(func(t: Array) -> bool: return q in str(t[1]).to_lower() or q in str(TAB_HINTS.get(t[0], "")).to_lower())
	if not hits.is_empty() or not pages.is_empty():
		_label("Settings")
	for h: Array in hits.slice(0, 7):
		_param(h[3], "", func() -> bool: return true)
	if not pages.is_empty():
		_foot_row(pages.slice(0, 3).map(func(t: Array) -> Array: return [t[1], go_to.bind(t[0])]))
	var pens := []
	for i in PenDynamics.STYLES.size():
		var st: Dictionary = PenDynamics.STYLES[i]
		var n := str(st["name"]).to_lower()
		var at := 0 if n.begins_with(q) else (1 if q in n else (2 if q in str(st["cat"]).to_lower() else (3 if q in str(st["tip"]).to_lower() else 9)))
		if at < 9:
			pens.append([at, i])
	pens.sort()
	var mine := []
	for i in own_pens.size():
		if q in str(own_pens[i][1]).to_lower():
			mine.append([-1 - i, own_pens[i][1], ""])
	if mine.is_empty() and pens.is_empty() and hits.is_empty() and pages.is_empty():
		_hint(func() -> String: return "Nothing found")
		return
	if mine.is_empty() and pens.is_empty():
		return
	_label("Pens")
	_tiles(mine.slice(0, 8) + pens.slice(0, 28).map(func(e: Array) -> Array: return [e[1], PenDynamics.STYLES[e[1]]["name"], PenDynamics.STYLES[e[1]]["tip"]]), _current_style, _use_pen, Callable(),
		func(i: int) -> Dictionary: return PenDynamics.STYLES[i] if i >= 0 else own_pens[-1 - i][2], 3, 72.0)


# i counts the ready-made pens, or one's own from -1 down.
func _use_pen(i: int) -> void:
	if i >= 0:
		_emit("_style", i)
		return
	var p: Array = own_pens[-1 - i]
	_style_was = -1
	_take_origin(p[2], p[1], p[0])
	action.emit("own_pen:" + str(p[0]))
	_build()
	refit()


# ---------------------------------------------------------------- A pen from scratch

const STARTS := [
	["Plain Line", 3.0, {}], ["Pencil", 3.0, {"body": 8, "build": 1.0, "soft": 0.6, "tooth": 1.0, "melt": 0.5, "grit_size": 0.45, "opacity": 0.95, "glaze": 1, "by": {"opacity": [["pressure", 0.85, 0.0]]}}],
	["Marker", 14.0, {"body": 8, "glaze": 1, "opacity": 0.6, "felt": 0.5}], ["Paint", 24.0, {"body": 8, "build": 0.0, "streak": 0.5, "hairs": 30, "relief": 0.6, "pick": 0.4, "paint": 0.8, "drag": 6.0}],
	["Watercolor", 26.0, {"body": 8, "glaze": 1, "opacity": 0.5, "wet": 0.6, "bleed": 0.3, "cloud": 0.4, "water": 0.4}], ["Airbrush", 30.0, {"body": 8, "build": 0.5, "soft": 1.0, "opacity": 0.5}],
	["Bristles", 14.0, {"body": 1, "count": 14, "dry": 0.3}], ["Shapes", 14.0, {"body": 2, "shape": 4, "gap": 1.3}], ["Tip Print", 24.0, {"body": 11, "print": 3, "gap": 0.12, "turn_rand": 0.5}],
	["Pattern", 10.0, {"body": 3, "tile": 0}], ["Web", 2.2, {"body": 6, "web": 9.0, "web_amt": 0.5, "line": 0.5}], ["Threads", 20.0, {"body": 10}],
]


func _new_pen() -> void:
	_label("Start With")
	var opts := []
	for i in STARTS.size():
		opts.append([i, STARTS[i][0], ""])
	_tiles(opts, func() -> int: return -1, func(i: int):
		_layer = -1
		_style_was = -1
		var st := style_keys.duplicate(true)
		st["brush_size"] = STARTS[i][1]
		st["pen_look"] = Brush.tidy(STARTS[i][2])
		_origin = {}
		_origin_own = ""
		_origin_name = ""
		restored.emit(st)
		_hist_timer.start()
		go_to("quick")
	, Callable(), func(i: int) -> Dictionary: return {"brush_size": STARTS[i][1], "pen_look": STARTS[i][2]}, 3, 72.0)
	_foot_row([["Surprise Me", func():
		_layer = -1
		_random_look()
		go_to("quick")], ["Paste Pen", func(): action.emit("paste_pen")]])


static func _no_box(b: Control) -> void:
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, _plain)


func _toggle(text: String, key: String, parent: Control = null) -> CheckButton:
	var b := CheckButton.new()
	_no_box(b)
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 34
	(parent if parent != null else _body).add_child(b)
	b.toggled.connect(func(on: bool): _emit(key, on))
	_sync_list.append(func(): b.set_pressed_no_signal(bool(canvas.get(key))))
	return b


## options: [value, icon or "", text]
func _segment(text: String, options: Array, cur: Callable, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_body.add_child(row)
	if text != "":
		var l := Label.new()
		l.text = text
		l.custom_minimum_size.x = 92
		row.add_child(l)
	var btns: Array = []
	for o: Array in options:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 36)
		b.set_meta("_on_touch", true)
		if o[1] != "" and o[2] != "":
			UiIcons.apply_centered(b, o[1], 16.0, o[2], 13)
		elif o[1] != "":
			UiIcons.apply_button_icon(b, o[1], 18.0)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.tooltip_text = o[3] if o.size() > 3 else ""
		else:
			b.text = o[2]
			b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(func(): on_pick.call(o[0]))
		row.add_child(b)
		btns.append([b, o[0]])
	_sync_list.append(func():
		var now: Variant = cur.call()
		for e: Array in btns:
			mark.call(e[0], e[1] == now)
	)
	return row


func _segment_key(text: String, options: Array, key: String) -> HBoxContainer:
	return _segment(text, options, func() -> Variant: return canvas.get(key), func(v: Variant): _emit(key, v))


## A grid of choices that each show what they do. paint(ci, rect, value) draws one.
# paint draws a sample; preset_of, for tiles that show a pen, gives its settings instead.
func _tiles(options: Array, cur: Callable, on_pick: Callable, paint: Callable, preset_of := Callable(), cols := 3, h := 62.0) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	_body.add_child(g)
	if _cw > 400.0:
		# As many as there is room for.
		cols = maxi(cols, floori((_cw + 6.0) / ({3: 106.0, 4: 84.0, 5: 62.0}.get(cols, _cw / cols) + 6.0)))
	g.columns = cols
	var w := floorf((_cw - 6.0 * (cols - 1)) / cols)
	var txt: Color = pal.get("text", Color.WHITE)
	var acc := Color(pal.get("accent", Color(0.42, 0.68, 1.0)), 1.0)
	var rad := int(pal.get("btn_radius", 6))
	var tiles: Array = []
	var sheet := InkSheet.new()
	sheet.cell = Vector2(w - 14, h - 26)
	g.add_child(sheet)
	for o: Array in options:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(w, h)
		b.tooltip_text = o[2] if o.size() > 2 else ""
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
			var f := b.get_theme_font("font", "Label")
			var tw := f.get_string_size(o[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			b.draw_string(f, Vector2(maxf(0.0, (b.size.x - tw) * 0.5), b.size.y - 4.0), o[1], HORIZONTAL_ALIGNMENT_LEFT, b.size.x, 12, acc if on else Color(txt, 0.85))
		)
		var val: Variant = o[0]
		var ink: TextureRect
		if preset_of.is_valid():
			var p := _pen_preset(preset_of.call(val), sheet.cell.x)
			ink = sheet.add(PP.draw_sample.bind(p, dark, paper), PP.prepare.bind(sheet.cell, p, dark))
		else:
			ink = sheet.add(paint.bind(val))
		ink.position = Vector2(7, 5)
		b.add_child(ink)
		b.pressed.connect(func(): on_pick.call(val))
		g.add_child(b)
		tiles.append([b, val])
	sheet.start(get_viewport())
	_sync_list.append(func():
		var now: Variant = cur.call()
		for e: Array in tiles:
			if bool(e[0].get_meta("on", false)) != (e[1] == now):
				e[0].set_meta("on", e[1] == now)
				e[0].queue_redraw()
	)
	return g


# A pen with these settings in the color in use, thin enough for a tile.
func _pen_preset(st: Dictionary, width: float) -> Dictionary:
	var s := {"brush_size": 4.0, "width_dynamics_strength": 1.0, "nib_angle_deg": canvas.nib_angle_deg, "stroke_taper_strength": 1.0, "ink_length": width * 1.3}
	s.merge(st, true)
	s["brush_size"] = clampf(float(s["brush_size"]), 1.2, 5.0 if kind == "pen" and (s.get("pen_look", {}) as Dictionary).is_empty() else 14.0)
	if kind == "highlighter":
		return {"tool_kind": "pen", "color": PP._marker(canvas._safe_color(canvas.highlighter_color_index), 0.75, dark, paper).to_html(false), "exact": true, "settings": s}
	return {"tool_kind": "pen", "color": canvas._safe_color(canvas.color_index).to_html(false), "settings": s}


func _size_row() -> void:
	var most := float(size_spec.get("max", 25.0))
	var row := _slider("Size", "_size", float(size_spec.get("min", 0.2)), maxf(most, 100.0) if kind == "pen" else most, float(size_spec.get("step", 0.1)), func(v: float) -> String: return _trim(v, 2 if v < 10.0 else 1))
	if kind == "pen":
		# Thin lines need the most room on the slider.
		for c in row.get_children():
			if c is FineSlider:
				c.exp_edit = true
				c.coarse = 0.05


func _x(v: float) -> String:
	return "%.1fx" % v


func _int(v: float) -> String:
	return str(roundi(v))


# ---------------------------------------------------------------- Tools

func _pen_main() -> void:
	_size_row()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_body.add_child(row)
	for t in [["Fill Inside", "pen_fill_enabled"], ["Dashed", "line_dashed"]]:
		_toggle(t[0], t[1], row).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_when(_slider("Fill Opacity", "fill_opacity", 0.05, 1.0, 0.05), func() -> bool: return canvas.pen_fill_enabled)
	_dash_sliders()
	if _cat == "":
		var now := _current_style()
		_cat = PenDynamics.STYLES[now]["cat"] if now >= 0 else PenDynamics.STYLE_CATS[0]
	_foot_row([["New Pen", func(): go_to("new")], ["Find a Pen", _toggle_find]])
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 5)
	chips.add_theme_constant_override("v_separation", 5)
	_body.add_child(chips)
	if _cat == "Mine" and own_pens.is_empty():
		_cat = PenDynamics.STYLE_CATS[0]
	if _cat == "Recent" and recent_pens.is_empty() or _cat == "Favorites" and loved_pens.is_empty():
		_cat = PenDynamics.STYLE_CATS[0]
	for name: String in ([] if loved_pens.is_empty() else ["Favorites"]) + ([] if recent_pens.is_empty() else ["Recent"]) + PenDynamics.STYLE_CATS + ([] if own_pens.is_empty() else ["Mine"]):
		var b := Button.new()
		b.text = name
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 32)
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(func():
			_cat = name
			var at := _scroll.scroll_vertical
			_build()
			refit()
			_scroll.set_deferred("scroll_vertical", at)
		)
		chips.add_child(b)
		mark.call(b, name == _cat)
	if _cat == "Mine":
		var mine: Array = []
		for i in own_pens.size():
			mine.append([i, own_pens[i][1], ""])
		_tiles(mine, func() -> int: return own_pens.find_custom(func(p: Array) -> bool: return p[0] == _origin_own), func(i: int): _use_pen(-1 - i), Callable(), func(i: int) -> Dictionary: return own_pens[i][2])
		return
	var opts: Array = []
	for i in PenDynamics.STYLES.size():
		if PenDynamics.STYLES[i]["cat"] == _cat or PenDynamics.STYLES[i].get("also", "") == _cat or (_cat == "Recent" and PenDynamics.STYLES[i]["name"] in recent_pens) or (_cat == "Favorites" and PenDynamics.STYLES[i]["name"] in loved_pens):
			opts.append([i, PenDynamics.STYLES[i]["name"], PenDynamics.STYLES[i]["tip"]])
	if _cat == "Recent":
		opts.sort_custom(func(a: Array, b: Array) -> bool: return recent_pens.find(a[1]) < recent_pens.find(b[1]))
	_pen_name()
	_tiles(opts, _current_style, func(i: int): _emit("_style", i), Callable(), func(i: int) -> Dictionary: return PenDynamics.STYLES[i], 3, 72.0)


# Which pen it is, what it is for, and whether it is one of the favorites.
func _pen_name() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_body.add_child(row)
	var l := Label.new()
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	l.add_theme_font_size_override("font_size", 13)
	l.modulate.a = 0.75
	row.add_child(l)
	var star := Button.new()
	star.focus_mode = Control.FOCUS_NONE
	star.custom_minimum_size = Vector2(40, 32)
	star.tooltip_text = "Favorite"
	UiIcons.apply_button_icon(star, "star", 16.0)
	star.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	star.pressed.connect(func():
		if _last_style() >= 0:
			action.emit("love_pen:" + str(PenDynamics.STYLES[_last_style()]["name"]))
	)
	row.add_child(star)
	_sync_list.append(func():
		var i := _last_style()
		l.text = (_origin_name if _origin_own != "" else "Your own mix") + (", changed" if _origin_own != "" and _any_change() else "") if i < 0 or _origin_own != "" else ("%s: %s" % [PenDynamics.STYLES[i]["name"], PenDynamics.STYLES[i]["tip"]] if _current_style() == i else "%s, changed" % PenDynamics.STYLES[i]["name"])
		star.visible = i >= 0 and _origin_own == ""
		mark.call(star, i >= 0 and PenDynamics.STYLES[i]["name"] in loved_pens)
	)


# The ready-made pen in use, also after some of its settings were changed.
func _last_style() -> int:
	var now := _current_style()
	if now >= 0:
		_style_was = now
	return _style_was


## Settings worth having at hand, the most telling ones first.
const QUICK := ["water", "stay", "nib_turn", "nib_thin", "web", "web_amt", "web_ink", "hard", "felt", "pool", "sheen", "rail", "skip", "seep", "foil", "glitter", "threads", "pull", "swing", "flow", "fall", "whirl", "line", "spread", "model", "count", "gap", "size", "amount", "scatter", "tile_len", "hatch_gap", "web", "sprout", "grow", "curl", "chaos", "relief", "knife", "marble", "gloss", "lip", "skin", "weave", "dab", "tear", "tooth", "melt", "wet", "bleed", "soft", "settle", "bloom", "cloud", "parch", "rough", "load", "lift", "streak",
	"side", "build", "grit_size", "thin", "pick", "blend", "paint", "drag", "spend", "keep", "dry", "glow", "feather", "blob", "drip", "wiggle", "edge", "paper", "shadow", "turn"]
const QUICK_MOST := 9


# The few settings that make this pen what it is, all in one place.
func _pen_quick() -> void:
	_layer = -1
	_pen_name()
	_size_row()
	_when(_slider("Opacity", "look:opacity", 0.02, 1.0, 0.02), func() -> bool: return _can("opacity"))
	_slider("Pressure", "width_dynamics_strength", 0.0, 1.0, 0.05)
	_slider("Smoothing", "smoothing", 0.0, 1.0, 0.01)
	var chosen := [[], 0]
	var pick := func() -> void:
		# What a setting is turned down to must not make it disappear under the finger.
		var i := _last_style()
		var from: Dictionary = (PenDynamics.STYLES[i].get("pen_look", {}) as Dictionary) if i >= 0 and int((PenDynamics.STYLES[i].get("pen_look", {}) as Dictionary).get("body", 0)) == int(Brush.value(_look(), "body")) else {}
		var l := _look()
		chosen[0] = QUICK.filter(func(k: String) -> bool: return (l.has(k) or from.has(k)) and _can(k)).slice(0, QUICK_MOST)
	_sync_list.append(pick)
	var some := func() -> bool: return not (chosen[0] as Array).is_empty()
	_when(_label("This Pen"), some)
	for k: String in QUICK:
		_param(k, "", func() -> bool: return k in chosen[0], false)
	_hint(func() -> String: return "Turn on all settings at the top for more." if simple else ("Changed settings are colored. Double tap a name to undo that one." if _any_change() else "Move your finger away from a slider for finer steps, or tap the number to type one."))
	var changed_now := func() -> bool: return _any_change()
	var back := Button.new()
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size.y = 36
	back.pressed.connect(func():
		_layer = -1
		restored.emit(_origin)
		_hist_timer.start()
	)
	_body.add_child(back)
	mark.call(back, false)
	_sync_list.append(func(): back.text = "Undo All Changes" if _origin_name == "" else "Back to %s" % _origin_name)
	_when(back, changed_now)


# What the pen leaves behind.
func _pen_tip() -> void:
	_layer_note()
	var body := func() -> int: return int(Brush.value(_look(), "body"))
	var opts: Array = []
	for i in Brush.BODY_NAMES.size():
		opts.append([i, Brush.BODY_NAMES[i], Brush.BODY_HINTS[i]])
	_tiles(opts, body, func(i: int):
		if i == Brush.Body.WASH and not Brush.is_painted(_look().merged({"body": 0}, true)):
			# As such it would look like any line.
			_set_look({"wet": 0.6, "bleed": 0.25, "opacity": 0.6, "glaze": 1})
		if i == Brush.Body.TIP:
			# The usual gap for shapes would leave holes.
			_set_look({"gap": 0.12})
		_emit("look:body", i)
	, Callable(), func(i: int) -> Dictionary: return {"brush_size": 14.0 if i in [7, 11] else 9.0, "pen_look": {"body": i} if not (i in [8, 11]) else ({"body": i, "print": 3, "gap": 0.1, "turn_rand": 1.0} if i == 11 else {"body": i, "glaze": 1, "opacity": 0.6, "wet": 0.6, "bleed": 0.25})}, 4, 56.0)
	var is_body := func(b: int) -> Callable: return func() -> bool: return body.call() == b
	_when(_shape_tiles("shape"), func() -> bool: return body.call() == Brush.Body.STAMPS or (body.call() == Brush.Body.BRANCH and Brush.value(_look(), "tip") > 0.0))
	var two := _segment("Second Shape", [[0, "", "Off"], [1, "", "In Turn"]], func() -> int: return int(Brush.value(_look(), "shape_b") > 0.0), func(v: int):
		_set_look({"shape_b": 0 if v == 0 else (int(Brush.value(_look(), "shape")) + 1) % 20 + 1})
	)
	_when(two, is_body.call(Brush.Body.STAMPS))
	_when(_shape_tiles("shape_b"), func() -> bool: return body.call() == Brush.Body.STAMPS and Brush.value(_look(), "shape_b") > 0.0)
	var own := Button.new()
	own.text = "My Own Shape..."
	own.focus_mode = Control.FOCUS_NONE
	own.custom_minimum_size.y = 34
	own.tooltip_text = "Pick a drawing from the page"
	own.pressed.connect(func(): action.emit("take_shape"))
	_body.add_child(own)
	mark.call(own, false)
	_when(own, func() -> bool: return body.call() == Brush.Body.STAMPS and _layer < 0)
	var tiles: Array = []
	for i in Brush.TILE_NAMES.size():
		tiles.append([i, Brush.TILE_NAMES[i], ""])
	_when(_tiles(tiles, func() -> int: return int(Brush.value(_look(), "tile")), func(i: int): _emit("look:tile", i), Callable(),
		func(i: int) -> Dictionary: return {"brush_size": 10.0, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": i}}, 4, 54.0), is_body.call(Brush.Body.PATTERN))
	var prints: Array = []
	for i in Brush.TIP_NAMES.size():
		prints.append([i, Brush.TIP_NAMES[i], ""])
	var mine := Brush.Own.list("tip")
	for i in mine.size():
		prints.append([100 + i, mine[i][1], ""])
	_when(_tiles(prints, func() -> int: return 100 + mine.find_custom(func(e: Array) -> bool: return e[0] == _look()["print_own"]) if _look().has("print_own") else int(Brush.value(_look(), "print")), func(i: int):
		var l := _look().duplicate()
		l.erase("print_own")
		l["print"] = i if i < 100 else 0
		if i >= 100:
			l["print_own"] = mine[i - 100][0]
		_put_look(l)
	, Callable(),
		func(i: int) -> Dictionary: return {"brush_size": 22.0, "width_dynamics_strength": 0.0, "pen_look": {"body": 11, "print_own": mine[i - 100][0], "gap": 1.1, "hard": 0.2, "follow": 0}} if i >= 100 else {"brush_size": 22.0, "width_dynamics_strength": 0.0, "pen_look": {"body": 11, "print": i, "gap": 1.1, "hard": 0.2, "follow": 0}}, 4, 56.0), is_body.call(Brush.Body.TIP))
	if kind == "pen":
		_when(_own_row("tip", "print_own"), is_body.call(Brush.Body.TIP))
	var webs: Array = []
	for i in Brush.WEB_NAMES.size():
		webs.append([i, Brush.WEB_NAMES[i], ""])
	_when(_label("Connect With"), is_body.call(Brush.Body.SKETCH))
	_when(_tiles(webs, func() -> int: return int(Brush.value(_look(), "web_kind")), func(i: int): _emit("look:web_kind", i), Callable(),
		func(i: int) -> Dictionary: return {"brush_size": 2.2, "width_dynamics_strength": 0.0, "pen_look": {"body": 6, "web_kind": i, "web": 9.0, "web_amt": 0.6, "line": 0.5, "web_ink": 0.6, "opacity": 0.95}}, 3, 56.0), is_body.call(Brush.Body.SKETCH))
	var stuff: Array = []
	for i in Brush.CRAFT_NAMES.size():
		stuff.append([i, Brush.CRAFT_NAMES[i], ""])
	_when(_label("Material"), is_body.call(Brush.Body.WASH))
	_when(_tiles(stuff, func() -> int: return int(Brush.value(_look(), "craft")), func(i: int): _emit("look:craft", i), Callable(),
		func(i: int) -> Dictionary: return {"brush_size": 13.0, "width_dynamics_strength": 0.0, "ink_color2": "ffffff" if i < 10 else "475569", "pen_look": {"body": 8, "build": 1.0, "craft": i}}, 4, 56.0), is_body.call(Brush.Body.WASH))
	var caps: Array = []
	for i in Brush.CAP_NAMES.size():
		caps.append([i, "", Brush.CAP_NAMES[i]])
	_when(_segment("Ends", caps, func() -> int: return int(Brush.value(_look(), "cap")), func(v: int): _emit("look:cap", v)),
		func() -> bool: return body.call() in [Brush.Body.LINE, Brush.Body.OUTLINE])
	_part_rows("tip")
	_foot_row([["Surprise Me", _random_look], ["Plain Line", func(): _put_look({"wide": Brush.value(_look(), "wide")} if _layer >= 0 else {})]])


# Brings in pictures of one's own, and changes the name of the chosen one or takes it out.
func _own_row(what: String, key: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_body.add_child(row)
	var add := Button.new()
	UiIcons.apply_centered(add, "image", 15.0, "Import Texture" if what == "paper" else "Import Tip", 13)
	add.focus_mode = Control.FOCUS_NONE
	add.custom_minimum_size.y = 38
	add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add.pressed.connect(func(): action.emit("import_" + what))
	mark.call(add, false)
	row.add_child(add)
	var more := Button.new()
	UiIcons.apply_button_icon(more, "more_horizontal", 16.0)
	more.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	more.focus_mode = Control.FOCUS_NONE
	more.custom_minimum_size = Vector2(44, 38)
	more.tooltip_text = "Rename or Delete"
	more.pressed.connect(func(): action.emit("own_texture:" + str(_look().get(key, ""))))
	mark.call(more, false)
	row.add_child(more)
	_sync_list.append(func(): more.visible = _look().has(key))
	return row


func _shape_tiles(key: String) -> GridContainer:
	var shift := 1 if key == "shape_b" else 0
	var shapes: Array = []
	for i in Brush.SHAPE_NAMES.size():
		if i != 20:
			shapes.append([i + shift, Brush.SHAPE_NAMES[i], ""])
	if _look().has("art") or not my_shape.is_empty():
		shapes.append([20 + shift, "My Shape", ""])
	return _tiles(shapes, func() -> int: return int(Brush.value(_look(), key)), func(i: int):
		_set_look({key: i, "art": my_shape} if i == 20 + shift and not _look().has("art") else {key: i})
	, Callable(), func(i: int) -> Dictionary: return {"brush_size": 9.0, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": i - shift, "gap": 1.5, "art": my_shape if my_shape != "" else str(_look().get("art", ""))}}, 5, 52.0)


func _foot_row(list: Array) -> void:
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	_body.add_child(foot)
	for e: Array in list:
		var b := Button.new()
		b.text = e[0]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 36
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(e[1])
		mark.call(b, false)
		foot.add_child(b)


# A page that is only made of settings.
func _params(page: String) -> void:
	_layer_note()
	_part_rows(page)
	if page == "ink":
		_when(_hint(func() -> String: return "Choose the second color under Color."), func() -> bool: return _uses_color2())
	_page_foot(page)


# Copies a page of settings to another pen or layer.
func _page_foot(page: String) -> void:
	var list := [["Copy Page", func():
		_page_clip = [page, _page_part(page)]
		_build()
		refit()
	]]
	if not _page_clip.is_empty() and _page_clip[0] == page:
		list.append(["Paste Page", func(): _put_part(page, _page_clip[1])])
	list.append(["Reset Page", _reset_part.bind(page)])
	_foot_row(list)


const PAGE_MORE := {"grain": ["grit_kind", "grit_own", "paper_kind"]}


func _page_keys(page: String) -> Array:
	var out: Array = (PAGE_MORE.get(page, []) as Array).duplicate()
	for g: Array in PARTS[page]:
		out.append_array(g[1])
	return out


func _page_part(page: String) -> Dictionary:
	var l := _look()
	var out := {"by": {}}
	for k: String in _page_keys(page):
		if l.has(k):
			out[k] = l[k]
		if (l.get("by", {}) as Dictionary).has(k):
			out["by"][k] = (l["by"][k] as Array).duplicate(true)
	return out


func _put_part(page: String, part: Dictionary) -> void:
	var look := _look().duplicate(true)
	var by: Dictionary = look.get("by", {})
	for k: String in _page_keys(page):
		look.erase(k)
		by.erase(k)
	for k: String in part:
		if k != "by":
			look[k] = part[k]
	by.merge((part["by"] as Dictionary).duplicate(true), true)
	look["by"] = by
	_put_look(look)


# Back to how the pen was, or to nothing.
func _reset_part(page: String) -> void:
	var o: Variant = _origin_look()
	var part := {"by": {}}
	if o is Dictionary:
		var was: Dictionary = o
		for k: String in _page_keys(page):
			if was.has(k):
				part[k] = was[k]
			if (was.get("by", {}) as Dictionary).has(k):
				part["by"][k] = was["by"][k]
		if hash(part) == hash(_page_part(page)):
			# It is like that already, so take everything out.
			part = {"by": {}}
	_put_part(page, part)


func _part_rows(page: String, only := -1) -> void:
	for g: Array in (PARTS[page] if only < 0 else [PARTS[page][only]]):
		var there := func() -> bool: return (g[1] as Array).any(func(k: String) -> bool: return _can(k))
		if g[0] != "":
			_when(_label(g[0]), there)
		for k: String in g[1]:
			_param(k)


# Whether a setting means anything for the brush as it is.
func _can(k: String) -> bool:
	var l := _look()
	if k == "build" and Brush.value(l, "stay") > 0.0 and Brush.value(l, "glaze") > 0.5:
		return false
	if k in ["water", "stay", "split", "smear"] and not Brush.is_painted(l):
		return false
	if k == "hair_tint":
		return int(Brush.value(l, "body")) == Brush.Body.WASH and Brush.value(l, "streak") > 0.0
	if k == "grit_size" or k == "melt":
		return kind != "highlighter" and (Brush.value(l, "tooth") > 0.0 or (k == "grit_size" and Brush.value(l, "settle") > 0.0))
	if k == "build" and kind == "pen":
		return Brush.is_painted(l)
	if k in ["gloss", "knife", "lip", "skin", "weave"] and Brush.value(l, "relief") <= 0.0 and not (l.get("by", {}) as Dictionary).has("relief"):
		return false
	if k in ["paint", "drag", "blend", "spend", "keep"] and Brush.value(l, "pick") <= 0.0 or k in ["blend", "spend", "keep"] and Brush.value(l, "paint") <= 0.0:
		return false
	if k in ["nib_turn", "nib_thin"]:
		return int(Brush.value(l, "body")) in [Brush.Body.LINE, Brush.Body.WASH] and Brush.value(l, "nib") > 0.5
	if k == "hairs" and int(Brush.value(l, "body")) == Brush.Body.WASH:
		return ["streak", "parch", "load", "lift", "knife", "marble"].any(func(m: String) -> bool: return Brush.value(l, m) > 0.0 or (l.get("by", {}) as Dictionary).has(m))
	if k == "edge_len" and int(Brush.value(l, "body")) == Brush.Body.WASH:
		return Brush.value(l, "rough") > 0.0
	if k == "sprout" or k == "stem":
		return int(Brush.value(l, "body")) == Brush.Body.BRANCH
	if kind == "highlighter" and (k in Brush.INK or k in Brush.FINE or k in Brush.SHARED or k in ["core", "halo", "shadow", "mix"]):
		return false
	if k in ["amount", "amount_rand", "sides", "spin"] and Brush.value(l, "snap") > 0.5:
		return false
	return k in Brush.uses(int(Brush.value(l, "body"))) and (not Brush.NEEDS.has(k) or Brush.value(l, Brush.NEEDS[k]) > 0.0 or (l.get("by", {}) as Dictionary).has(Brush.NEEDS[k]))


func _param(k: String, title := "", there := Callable(), with_inputs := true) -> void:
	var p: Array = Brush.PARAMS[k]
	if title == "":
		title = p[0]
	if not there.is_valid():
		there = _can.bind(k)
	var row: Control
	if k == "cross":
		row = _segment(title, [[0, "", "Off"], [1, "", "1"], [2, "", "2"]], func() -> int: return int(Brush.value(_look(), k)), func(v: int): _emit("look:" + k, v))
	elif k in ["follow", "flip", "paper_fix", "under", "snap", "stem", "glaze", "nib", "web_all"]:
		row = _segment(title, [[1, "", "On"], [0, "", "Off"]], func() -> int: return int(Brush.value(_look(), k)), func(v: int): _emit("look:" + k, v))
	else:
		var f := func(v: float) -> String: return _trim(v, 3)
		if k in ["count", "amount", "fork", "hairs", "threads"]:
			f = _int
		elif k in ["turn", "spin", "hatch_turn", "grow_turn", "nib_turn"]:
			f = func(v: float) -> String: return _trim(v, 1) + "°"
		elif k == "opacity":
			f = _pct
		elif k == "hue":
			f = func(v: float) -> String: return "Off" if absf(v) < 0.0005 else ("+" if v > 0.0 else "") + _trim(v * 360.0, 1) + "°"
		elif k in ["hue_rand", "hue_each"]:
			f = func(v: float) -> String: return "Off" if v < 0.0005 else "±" + _trim(v * 360.0, 1) + "°"
		elif k in ["sat", "val"]:
			f = func(v: float) -> String: return "Off" if absf(v) < 0.0005 else _signed(v)
		elif float(p[1]) == 0.0:
			f = func(v: float) -> String: return "Off" if v < 0.0005 else _pct(v)
		row = _slider(title, "look:" + k, p[1], p[2], p[3], f)
	row.tooltip_text = p[5]
	for c in row.get_children():
		if c is Label:
			c.mouse_filter = Control.MOUSE_FILTER_PASS
	_when(row, there)
	if with_inputs and k in Brush.DRIVEN:
		_inputs(k, title, row, there)
	elif with_inputs and row.get_child(1) is Button and row.get_child(2) is FineSlider:
		# As wide as the rows with a button at their end.
		row.add_theme_constant_override("separation", 3)
		var gap := Control.new()
		gap.custom_minimum_size.x = 28
		row.add_child(gap)


func _pen_grain() -> void:
	_layer_note()
	if kind == "pen":
		var papers: Array = [[-1, "Smooth", ""]]
		for i in Brush.PaperGrain.NAMES.size():
			papers.append([i, Brush.PaperGrain.NAMES[i], ""])
		var own_now := func() -> int:
			var ids: Array = Brush.Own.list("paper").map(func(e: Array) -> String: return e[0])
			return 100 + ids.find(_look()["grit_own"]) if _look().has("grit_own") else int(Brush.value(_look(), "grit_kind"))
		var mine := Brush.Own.list("paper")
		for i in mine.size():
			papers.append([100 + i, mine[i][1], ""])
		_tiles(papers, func() -> int: return -1 if Brush.value(_look(), "tooth") <= 0.0 and Brush.value(_look(), "settle") <= 0.0 else own_now.call(), func(i: int):
			var l := _look().duplicate()
			l.erase("grit_own")
			if i < 0:
				l.merge({"tooth": 0.0, "settle": 0.0}, true)
			else:
				l.merge({"tooth": 0.8 if Brush.value(l, "tooth") + Brush.value(l, "settle") <= 0.0 else Brush.value(l, "tooth"), "grit_kind": i if i < 100 else 0}, true)
				if i >= 100:
					l["grit_own"] = mine[i - 100][0]
			_put_look(l)
		, Callable(), func(i: int) -> Dictionary: return {"brush_size": 18.0, "width_dynamics_strength": 0.2, "pen_look": {"tooth": 1.0, "grit_own": mine[i - 100][0], "opacity": 0.9, "by": {"opacity": [["pressure", 0.8, 0.0]]}}} if i >= 100 else {"brush_size": 18.0, "width_dynamics_strength": 0.2, "pen_look": {"opacity": 0.75, "by": {"opacity": [["pressure", 0.8, 0.0]]}} if i < 0 else {"tooth": 1.0, "grit_kind": i, "opacity": 0.9, "by": {"opacity": [["pressure", 0.8, 0.0]]}}}, 3, 62.0)
		_own_row("paper", "grit_own")
		_part_rows("grain", 0)
	var opts: Array = [[-1, "None", ""]]
	for i in Brush.PAPER_NAMES.size():
		opts.append([i, Brush.PAPER_NAMES[i], ""])
	_when(_tiles(opts, func() -> int: return -1 if Brush.value(_look(), "paper") <= 0.0 else int(Brush.value(_look(), "paper_kind")), func(i: int):
		_set_look({"paper": 0.0} if i < 0 else {"paper": maxf(0.6, Brush.value(_look(), "paper")), "paper_kind": i})
	, Callable(), func(i: int) -> Dictionary: return {"brush_size": 14.0, "width_dynamics_strength": 0.3, "pen_look": {} if i < 0 else {"paper": 0.75, "paper_kind": i, "paper_fix": 1, "opacity": 0.98}}, 3, 62.0), func() -> bool: return _can("paper"))
	_part_rows("grain", 1)
	_page_foot("grain")


# Says which layer the page is about, if it is not the pen itself.
func _layer_note() -> void:
	if _layer < 0 or kind != "pen":
		return
	var h := HBoxContainer.new()
	_body.add_child(h)
	var l := Label.new()
	l.text = "Layer %d" % (_layer + 1)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var b := Button.new()
	b.text = "Edit the Pen Itself"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 32
	b.pressed.connect(func():
		_layer = -1
		_build()
		refit()
	)
	mark.call(b, false)
	h.add_child(b)


# ---- Layers

const READY_LAYERS := [
	["Specks", {"body": 2, "shape": 0, "size": 0.12, "amount": 4, "scatter": 1.1, "gap": 0.9, "size_rand": 0.6}],
	["Glow", {"soft": 1.0, "wide": 3.5, "ink": "2", "opacity": 0.5, "under": 1}],
	["Shine", {"wide": 0.22, "ink": "ffffff", "opacity": 0.75, "soft": 0.5, "offset": 1.0}],
	["Edge", {"body": 4, "ink": "2", "line": 0.12, "wide": 1.15}],
	["Stars", {"body": 2, "shape": 4, "size": 0.7, "scatter": 1.4, "gap": 2.2, "ink": "2", "size_rand": 0.5}],
	["Dry Streaks", {"body": 1, "count": 9, "dry": 0.6, "ink": "2", "opacity": 0.6}],
	["Hatching", {"body": 7, "wide": 1.6, "opacity": 0.7}],
	["Wash", {"body": 8, "glaze": 1, "wide": 5.0, "opacity": 0.3, "wet": 0.5, "bleed": 0.4, "cloud": 0.3, "under": 1}],
	["Smudge", {"body": 8, "wide": 4.0, "opacity": 0.2, "soft": 1.0, "tooth": 0.4, "melt": 1.0, "grit_size": 0.4, "under": 1}],
	["Bristles", {"body": 8, "build": 1.0, "ink": "2", "parch": 0.6, "hairs": 18, "wide": 1.1}],
	["Grain", {"body": 8, "build": 1.0, "ink": "2", "tooth": 1.0, "melt": 0.1, "grit_kind": 1, "grit_size": 0.4, "opacity": 0.5}],
	["Pattern", {"body": 3, "tile": 0, "ink": "2", "wide": 1.4}],
]


func _pen_layers() -> void:
	var whole: Dictionary = canvas.pen_look
	var more: Array = whole.get("more", [])
	for i in range(-1, more.size()):
		var l: Dictionary = whole if i < 0 else more[i]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 5)
		_body.add_child(h)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 44
		b.text = "%s   ·   %s%s" % ["Pen" if i < 0 else "Layer %d" % (i + 1), Brush.BODY_NAMES[int(l.get("body", 0))], "   ·   below" if l.has("under") else ""]
		b.pressed.connect(func():
			_layer = i
			_build()
			refit()
		)
		mark.call(b, i == _layer)
		h.add_child(b)
		if i < 0:
			continue
		for e: Array in [["finger_draw" if not l.has("off") else "minus", "Show or Hide", func(): _change_layers(func(m: Array): m[i]["off"] = not l.has("off"))],
				["copy", "Duplicate", func(): _change_layers(func(m: Array): m.insert(i + 1, m[i].duplicate(true)))], ["trash", "Remove", func():
					_layer = -1
					_change_layers(func(m: Array): m.remove_at(i))]]:
			var x := Button.new()
			UiIcons.apply_button_icon(x, e[0], 15.0)
			x.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			x.focus_mode = Control.FOCUS_NONE
			x.custom_minimum_size = Vector2(38, 44)
			x.tooltip_text = e[1]
			x.modulate.a = 0.45 if l.has("off") and e[1] == "Show or Hide" else 1.0
			x.pressed.connect(e[2])
			mark.call(x, false)
			h.add_child(x)
	if _layer >= 0 and _layer < more.size():
		_label("Layer %d" % (_layer + 1))
		var yes := func() -> bool: return true
		_param("wide", "", yes)
		_param("opacity", "", yes)
		_param("offset", "", yes)
		_param("under", "", yes)
		_hint(func() -> String: return "Every page about the tip, ink and color now changes this layer.")
	if more.size() < Brush.MOST_LAYERS:
		_label("Add a Layer")
		var opts: Array = []
		for i in READY_LAYERS.size():
			opts.append([i, READY_LAYERS[i][0], ""])
		_tiles(opts, func() -> int: return -1, func(i: int):
			_layer = more.size()
			_change_layers(func(m: Array): m.append((READY_LAYERS[i][1] as Dictionary).duplicate(true)))
		, Callable(), func(i: int) -> Dictionary: return {"brush_size": 7.0, "width_dynamics_strength": 0.4, "pen_look": {"more": [READY_LAYERS[i][1]]}}, 3, 62.0)


func _change_layers(how: Callable) -> void:
	var whole: Dictionary = canvas.pen_look.duplicate()
	var more: Array = (whole.get("more", []) as Array).duplicate(true)
	how.call(more)
	whole["more"] = more
	changed.emit("pen_look", Brush.tidy(whole))
	_build()
	refit()


# The inputs that control a slider: pressure, speed and so on. Opened with the button at its end.
func _inputs(k: String, title: String, row: Control, there: Callable) -> void:
	row.add_theme_constant_override("separation", 3)
	var b := Button.new()
	UiIcons.apply_button_icon(b, "pen", 13.0)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(28, 30)
	b.tooltip_text = "Let the pen control " + title
	row.add_child(b)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.visible = false
	_body.add_child(box)
	b.pressed.connect(func():
		_open_by = "" if _open_by == k else k
		sync()
		refit()
	)
	var list := func() -> Array: return (_look().get("by", {}) as Dictionary).get(k, [])
	var shown := [null]
	_sync_list.append(func():
		var now: Array = list.call()
		mark.call(b, not now.is_empty())
		var on: bool = _open_by == k and there.call()
		if box.visible != on:
			box.visible = on
			refit.call_deferred()
		if not on:
			return
		var names := now.map(func(e: Array) -> String: return e[0])
		names.append(str(_links_shown))
		if shown[0] == names:
			return
		shown[0] = names
		_fill_inputs.call_deferred(box, k, list)
	)


func _fill_inputs(box: VBoxContainer, k: String, list: Callable) -> void:
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()
	_input_chips(box, k)
	for e: Array in list.call():
		_link(box, k, e[0], true)
	refit()


# The inputs to choose from, those in use lit up.
func _input_chips(box: Control, k: String) -> void:
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 4)
	chips.add_theme_constant_override("v_separation", 4)
	box.add_child(chips)
	var list := func() -> Array: return (_look().get("by", {}) as Dictionary).get(k, [])
	for id: String in Brush.INPUTS:
		var on := (list.call() as Array).any(func(e: Array) -> bool: return e[0] == id)
		var c := _chip(Brush.INPUTS[id][0], func():
			var l: Array = (list.call() as Array).filter(func(e: Array) -> bool: return e[0] != id)
			if not on:
				l.append([id, 0.8, 0.0])
				_make_visible(k)
				_open_link = k + ":" + id
			_set_inputs(k, l)
			_links_changed()
		, on)
		c.tooltip_text = Brush.INPUTS[id][1]
		chips.add_child(c)
	if not _link_clip.is_empty():
		var p := _chip("Paste Link", func():
			var l: Array = (list.call() as Array).filter(func(e: Array) -> bool: return e[0] != _link_clip[0])
			l.append(_link_clip.duplicate(true))
			_make_visible(k)
			_open_link = "%s:%s" % [k, _link_clip[0]]
			_set_inputs(k, l)
			_links_changed()
		, false)
		UiIcons.apply_button_icon(p, "paste", 13.0, "Paste Link")
		chips.add_child(p)


func _chip(text: String, cb: Callable, on: bool) -> Button:
	var c := Button.new()
	c.text = text
	c.focus_mode = Control.FOCUS_NONE
	c.custom_minimum_size = Vector2(0, 34 if UiIcons.touch_ui() else 28)
	c.add_theme_font_size_override("font_size", 12)
	c.pressed.connect(cb)
	mark.call(c, on)
	return c


# There has to be something the input can change.
func _make_visible(k: String) -> void:
	if Brush.value(_look(), k) == 0.0:
		_set_look({k: {"tint": 1.0, "hue": 0.15, "wiggle": 0.8, "halo": 0.6, "shadow": 0.6, "scatter": 0.8, "turn": 1.0}.get(k, float(Brush.PARAMS[k][2]) * 0.5)})


func _links_changed() -> void:
	if _tab.get(kind, "") == "inputs":
		var at := _scroll.scroll_vertical
		_build()
		refit()
		_scroll.set_deferred("scroll_vertical", at)


# One link between an input and a setting: how strong it is, and its curve.
func _link(box: Control, k: String, id: String, inside: bool) -> void:
	var part := func(n: int) -> Variant:
		for x: Array in (_look().get("by", {}) as Dictionary).get(k, []):
			if x[0] == id:
				return x[n] if n < x.size() else null
		return null
	var put := func(n: int, v: Variant):
		var l: Array = ((_look().get("by", {}) as Dictionary).get(k, []) as Array).duplicate(true)
		for x: Array in l:
			if x[0] == id:
				if n < x.size():
					x[n] = v
				else:
					x.append(v)
		_set_inputs(k, l)
	var curve := func() -> Array:
		if part.call(3) is Array:
			return part.call(3)
		var bend := float(part.call(2)) if part.call(2) != null else 0.0
		return [0.0, pow(0.25, pow(4.0, -bend)), pow(0.5, pow(4.0, -bend)), pow(0.75, pow(4.0, -bend)), 1.0]
	var name := "%s:%s" % [k, id]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	box.add_child(row)
	_small_slider(row, Brush.INPUTS[id][0] if inside else "%s  →  %s" % [Brush.INPUTS[id][0], Brush.PARAMS[k][0]], func() -> float: return float(part.call(1)) if part.call(1) != null else 0.0, put.bind(1), _signed, -1.0, 1.0, 0.05, 104.0 if inside else (150.0 if _cw < 400.0 else 210.0))
	var show := Button.new()
	show.focus_mode = Control.FOCUS_NONE
	show.custom_minimum_size = Vector2(44, 34)
	show.tooltip_text = "Curve"
	show.draw.connect(func():
		var cur: Variant = curve.call()
		var tab := Curves.table(cur if Curves.is_curve(cur) else Curves.READY[0][1])
		var pts := PackedVector2Array()
		for i in range(0, tab.size(), 4):
			pts.append(Vector2(8 + (show.size.x - 16) * i / (tab.size() - 1.0), show.size.y - 8 - (show.size.y - 16) * tab[i]))
		show.draw_polyline(pts, Color(pal.get("text", Color.WHITE), 0.9), 2.0, true)
	)
	row.add_child(show)
	var tools: Array = [["copy", "Copy Link", func():
		for x: Array in (_look().get("by", {}) as Dictionary).get(k, []):
			if x[0] == id:
				_link_clip = x.duplicate(true)
		_tab_refresh()
	], ["trash", "Remove", func():
		_set_inputs(k, ((_look().get("by", {}) as Dictionary).get(k, []) as Array).filter(func(e: Array) -> bool: return e[0] != id))
		_links_changed()
	]]
	for t: Array in tools:
		var b := Button.new()
		UiIcons.apply_button_icon(b, t[0], 14.0)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(34, 34)
		b.tooltip_text = t[1]
		b.pressed.connect(t[2])
		mark.call(b, false)
		row.add_child(b)
	if Brush.INPUT_LENGTHS.has(id):
		var len_key: String = Brush.INPUT_LENGTHS[id]
		var p: Array = Brush.PARAMS[len_key]
		_small_slider(box, "   Length", func() -> float: return Brush.value(_look(), len_key), func(v: float): _set_look({len_key: v}), _int, p[1], p[2], p[3])
	var hold := VBoxContainer.new()
	box.add_child(hold)
	var open := func(on: bool):
		for ch in hold.get_children():
			hold.remove_child(ch)
			ch.queue_free()
		if on:
			_curve(hold, curve, func(c: Array):
				put.call(3, c)
				show.queue_redraw()
			, id, Brush.PARAMS[k][0])
		mark.call(show, on)
	show.pressed.connect(func():
		_open_link = "" if _open_link == name else name
		open.call(_open_link == name)
		refit()
	)
	open.call(_open_link == name)


func _tab_refresh() -> void:
	if _open_by != "":
		# The chips under the open setting get one to paste it.
		var was := _open_by
		_open_by = ""
		sync()
		_open_by = was
		_links_shown += 1
		sync()
	else:
		_links_changed()


var _links_shown := 0


# Everything that belongs on the page of links, apart from the values.
func _links_key() -> Array:
	var by: Dictionary = _look().get("by", {})
	var out := []
	for k: String in by:
		out.append([k, (by[k] as Array).map(func(e: Array) -> String: return e[0])])
	return out


# All links of the pen in one place.
func _pen_inputs() -> void:
	_layer_note()
	var by: Dictionary = _look().get("by", {})
	if by.is_empty():
		_hint(func() -> String: return "Nothing yet. Choose a setting below, then what should control it.")
	else:
		_label("What the Pen Controls")
		for k: String in by:
			for e: Array in by[k]:
				_link(_body, k, e[0], false)
	_label("Add a Link")
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 4)
	chips.add_theme_constant_override("v_separation", 4)
	_body.add_child(chips)
	for k: String in Brush.DRIVEN:
		if _can(k):
			chips.add_child(_chip(Brush.PARAMS[k][0], func():
				_adding = "" if _adding == k else k
				_links_changed()
			, _adding == k))
	if _adding != "" and _can(_adding):
		_label("%s Follows" % Brush.PARAMS[_adding][0])
		_input_chips(_body, _adding)


# A curve to change. now: the curve; put: takes it over; id: the input it is for.
func _curve(parent: Control, now: Callable, put: Callable, id: String, what: String) -> Control:
	var c := CurveEditor.new()
	c.setup(pal, now, put, clampf(_cw * 0.42, 150.0, 300.0), [Brush.INPUTS[id][0] if Brush.INPUTS.has(id) else "Pressure", what], func() -> float: return _coming_in(id))
	c.kept.connect(func(): action.emit("curves"))
	parent.add_child(c)
	return c


# What the pen does at this moment, on the pad or on the page. -1: nothing.
func _coming_in(id: String) -> float:
	if TryPad.now.has(id):
		return TryPad.now[id]
	if id == "pressure" and canvas != null and is_instance_valid(canvas) and canvas.live != null:
		return clampf(canvas.pressure, 0.0, 1.0)
	return -1.0


func _set_inputs(k: String, l: Array) -> void:
	var by: Dictionary = (_look().get("by", {}) as Dictionary).duplicate()
	by[k] = l
	if l.is_empty():
		by.erase(k)
	_set_look({"by": by})


func _small_slider(box: Control, text: String, now: Callable, put: Callable, fmt: Callable, lo := -1.0, hi := 1.0, step := 0.05, wide := 104.0) -> void:
	var row: HBoxContainer = box if box is HBoxContainer else HBoxContainer.new()
	if row != box:
		row.add_theme_constant_override("separation", 6)
		box.add_child(row)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 12)
	l.modulate.a = 0.85
	l.custom_minimum_size.x = wide
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(l)
	var s := FineSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = _steps(step)[1]
	s.coarse = _steps(step)[0]
	s.set_meta("nudge", s.coarse)
	s.value = now.call()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(70, 32)
	row.add_child(s)
	var val := _value_label(row, s, fmt, true)
	val.text = fmt.call(s.value)
	s.value_changed.connect(func(v: float):
		val.text = fmt.call(v)
		if _syncing:
			return
		# At exactly zero the input would be taken out.
		put.call(v if absf(v) > 0.01 or text.begins_with(" ") else 0.011)
	)
	_sync_list.append(func():
		if is_instance_valid(s):
			var v: float = now.call()
			if v != s.value:
				s.set_value_no_signal(v)
				val.text = fmt.call(v)
	)


func _uses_color2() -> bool:
	for l: Dictionary in [canvas.pen_look] + (canvas.pen_look.get("more", []) as Array):
		var by: Dictionary = l.get("by", {})
		for k in ["core", "halo", "mix", "glow", "across", "tint", "marble", "twin", "sheen"]:
			if l.has(k) or by.has(k):
				return true
		if int(l.get("body", 0)) == Brush.Body.RIBBON or l.get("ink", "") == "2":
			return true
	return false


func _random_look() -> void:
	var look := {"body": [0, 0, 1, 1, 2, 2, 2, 2, 3, 3, 4, 5, 6, 7, 8, 8, 9, 9, 10, 11, 11, 11].pick_random()}
	if look["body"] == Brush.Body.WASH:
		_put_look(_random_paint())
		return
	look["shape"] = randi() % 20 if randf() < 0.5 else randi_range(21, Brush.SHAPE_NAMES.size() - 1)
	look["tile"] = randi() % Brush.TILE_NAMES.size()
	look["cap"] = randi() % 3
	look["print"] = randi() % Brush.TIP_NAMES.size()
	look["web_kind"] = randi() % Brush.WEB_NAMES.size()
	look["paper_kind"] = randi() % Brush.PAPER_NAMES.size()
	for k: String in Brush.USES[look["body"]]:
		var p: Array = Brush.PARAMS[k]
		# Mostly near the usual value, and now and then something wild.
		if k in ["shadow", "halo", "core", "wiggle", "mix", "edge", "pulse", "scatter", "paper", "offset", "spin", "sides", "soft", "wet", "glow", "across", "shape_b", "flip", "side", "twin", "relief", "feather", "blob", "bloom", "load", "lift"]:
			if randf() < 0.24:
				look[k] = lerpf(p[1], p[2], 0.15 + 0.4 * randf())
		elif randf() < 0.6:
			look[k] = lerpf(float(p[4]), lerpf(p[1], p[2], randf()), 0.5)
	if randf() < 0.35:
		look["opacity"] = randf_range(0.3, 0.8)
	if randf() < 0.4:
		look["tooth"] = randf_range(0.5, 1.0)
		look["grit_kind"] = randi() % 4
	for k in ["hue_rand", "val_rand", "hue_each"]:
		if randf() < 0.22:
			look[k] = randf_range(0.05, 0.25)
	var by := {}
	for k: String in look:
		if k in Brush.DRIVEN and randf() < 0.35:
			by[k] = [[Brush.INPUTS.keys().pick_random(), snappedf(randf_range(-1.0, 1.0), 0.1), 0.0]]
	if randf() < 0.3:
		look["grad"] = (GradientBar.READY.pick_random()[1] as Array).duplicate(true)
		look["tint"] = 1.0
		by["tint"] = [[["fade", "repeat", "drift", "pressure", "dab"].pick_random(), 1.0, 0.0]]
	look["by"] = by
	if _layer < 0:
		if randf() < 0.3:
			look["more"] = [READY_LAYERS.pick_random()[1]]
	else:
		look["wide"] = Brush.value(_look(), "wide")
	_put_look(look)


# Somewhere between two ready-made brushes of the same kind, and a little off.
func _random_paint() -> Dictionary:
	var all := PenDynamics.STYLES.map(func(st: Dictionary) -> Dictionary: return st.get("pen_look", {})).filter(func(l: Dictionary) -> bool: return int(l.get("body", 0)) == Brush.Body.WASH and not l.has("pick"))
	var a: Dictionary = all.pick_random()
	var alike := all.filter(func(l: Dictionary) -> bool: return l.has("glaze") == a.has("glaze") and l.has("tooth") == a.has("tooth"))
	var b: Dictionary = alike.pick_random()
	var look := a.duplicate(true)
	for k: String in Brush.USES[Brush.Body.WASH] + ["tooth", "settle", "melt", "grit_size", "opacity"]:
		if not a.has(k) and not b.has(k):
			continue
		var p: Array = Brush.PARAMS[k]
		var v := lerpf(float(a.get(k, p[4])), float(b.get(k, p[4])), randf())
		look[k] = clampf(v + (float(p[2]) - float(p[1])) * randf_range(-0.12, 0.12) * (1.0 if v > float(p[1]) else 0.0), p[1], p[2])
	look["opacity"] = maxf(0.25, float(look.get("opacity", 1.0)))
	if randf() < 0.3:
		look["hue_rand"] = randf_range(0.01, 0.06)
	return look


func _current_style() -> int:
	return PenDynamics.style_of(canvas)


func _pen_width() -> void:
	_toggle("Pen Pressure", "use_pressure")
	_slider("Amount", "width_dynamics_strength", 0.0, 1.0, 0.05)
	var minr := _slider("Min Width", "min_pressure_scale", 0.05, 0.9, 0.05)
	_when(minr, func() -> bool: return canvas.use_pressure)
	_slider("Response", "width_response", 0.0, 1.0, 0.05, func(v: float) -> String: return "Lazy" if v < 0.3 else ("Instant" if v > 0.75 else "Normal"))
	var own := func() -> bool: return canvas.width_dynamics_mode == PenDynamics.Mode.OWN_MIX
	for k: String in PenDynamics.MIX:
		var row := _slider(PenDynamics.MIX[k][0], "mix:" + k, -1.0, 1.0, 0.05, func(v: float) -> String: return "Off" if absf(v) < 0.0005 else _signed(v))
		row.tooltip_text = PenDynamics.MIX[k][1]
		_when(row, own)
	_when(_hint(func() -> String: return "Right makes it thicker, left thinner."), own)
	var nib := _slider("Nib Angle", "nib_angle_deg", 0.0, 180.0, 5.0, func(v: float) -> String: return _trim(v, 1) + "°")
	_when(nib, func() -> bool: return canvas.width_dynamics_mode in [5, 7, 8, 15, 19, 23, 29])
	for g: Array in PenDynamics.MODE_GROUPS:
		_label(g[0])
		var opts: Array = []
		for m: int in g[1]:
			opts.append([m, PenDynamics.MODE_SHORT[m], PenDynamics.MODE_DESCS[m]])
		_tiles(opts, func() -> int: return canvas.width_dynamics_mode, func(m: int): _emit("width_dynamics_mode", m), Callable(),
			func(m: int) -> Dictionary: return {"width_dynamics_mode": m, "width_mix": {"pressure": 0.5, "nib": 0.7}})
	var l := _label("Pressure Curve")
	var copts: Array = []
	for i in PenDynamics.PRESSURE_CURVE_NAMES.size():
		copts.append([i, PenDynamics.CURVE_SHORT[i], PenDynamics.PRESSURE_CURVE_DESCS[i]])
	var col := canvas._safe_color(canvas.color_index)
	var tiles := _tiles(copts, func() -> int: return canvas.pressure_curve_mode, func(i: int): _emit("pressure_curve_mode", i), func(ci: Control, r: Rect2, i: int):
		var pts := PackedVector2Array()
		var box := Rect2(r.get_center().x - 26.0, r.position.y + 1.0, 52.0, r.size.y - 2.0)
		for k in 33:
			var x := k / 32.0
			pts.append(Vector2(box.position.x + box.size.x * x, box.end.y - box.size.y * PenDynamics.map_pressure(maxf(x, 0.001), i)))
		ci.draw_line(Vector2(box.position.x, box.end.y), box.end, Color(0.5, 0.52, 0.56, 0.5), 1.0)
		ci.draw_line(box.position, Vector2(box.position.x, box.end.y), Color(0.5, 0.52, 0.56, 0.5), 1.0)
		ci.draw_polyline(pts, InkCanvas.dark_adapt_color(col) if dark else col, 2.0, true)
	)
	var edit := Button.new()
	edit.text = "Edit This Curve"
	edit.focus_mode = Control.FOCUS_NONE
	edit.custom_minimum_size.y = 36
	edit.pressed.connect(func():
		var pts := []
		for i in 7:
			pts.append([i / 6.0, PenDynamics.map_pressure(maxf(i / 6.0, 0.001), canvas.pressure_curve_mode)])
		_emit("pressure_points", pts)
		_emit("pressure_curve_mode", PenDynamics.PressureCurve.CUSTOM)
	)
	mark.call(edit, false)
	_body.add_child(edit)
	_when(edit, func() -> bool: return canvas.use_pressure and canvas.pressure_curve_mode != PenDynamics.PressureCurve.CUSTOM)
	_when(_curve_editor(), func() -> bool: return canvas.use_pressure and canvas.pressure_curve_mode == PenDynamics.PressureCurve.CUSTOM)
	_when(l, func() -> bool: return canvas.use_pressure)
	_when(tiles, func() -> bool: return canvas.use_pressure)
	var h := _hint(func() -> String: return PenDynamics.get_pressure_curve_description(canvas.pressure_curve_mode))
	_when(h, func() -> bool: return canvas.use_pressure)


func _curve_editor() -> Control:
	var c := _curve(_body, func() -> Array: return PenDynamics.own_points, func(pts: Array): _emit("pressure_points", pts), "pressure", "Width")
	_sync_list.append(c.refresh)
	return c


func _pen_tips() -> void:
	var opts: Array = []
	for i in PenDynamics.TAPER_MODE_NAMES.size():
		opts.append([i, PenDynamics.TAPER_SHORT[i], PenDynamics.TAPER_MODE_DESCS[i]])
	var a := _slider("Amount", "stroke_taper_strength", 0.0, 1.0, 0.05)
	var b := _slider("Length", "stroke_taper_length", 0.3, 3.0, 0.1, _x)
	for r in [a, b]:
		_when(r, func() -> bool: return canvas.stroke_taper_mode != 0)
	_tiles(opts, func() -> int: return canvas.stroke_taper_mode, func(m: int): _emit("stroke_taper_mode", m), Callable(), func(m: int) -> Dictionary:
		return {"width_dynamics_strength": 0.0, "stroke_taper_mode": m, "stroke_taper_length": 0.6})
	_hint(func() -> String: return PenDynamics.get_taper_description(canvas.stroke_taper_mode))


func _pen_color() -> void:
	_layer_note()
	var on_layer := _layer >= 0
	if _aim == "g" and simple:
		_aim = "1"
	_segment("", [["1", "", "Layer" if on_layer else "Pen Color"], ["2", "", "Second Color"]] + ([] if simple else [["g", "", "Gradient"]]), func() -> String: return _aim, func(v: String):
		_aim = v
		_build()
		refit()
	)
	var bar: GradientBar = null
	var board_on := func() -> bool: return true
	if _aim == "1" and on_layer:
		var src := func() -> String:
			var ink := str(_look().get("ink", ""))
			return ink if ink in ["", "2"] else "own"
		_segment("Color", [["", "", "Of the Pen"], ["2", "", "Second"], ["own", "", "Own"]], src, func(v: String): _set_look({"ink": v if v != "own" else _pen_ink().to_html(false)}))
		board_on = func() -> bool: return src.call() == "own"
	elif _aim == "2":
		var which := func() -> String: return canvas.ink_color2 if canvas.ink_color2 in ["light", "dark"] else "color"
		_segment("", [["light", "", "Lighter"], ["dark", "", "Darker"], ["color", "", "Own Color"]], which, func(v: String): _emit("ink_color2", v if v != "color" else _second_ink().to_html(false)))
		board_on = func() -> bool: return which.call() == "color"
	elif _aim == "g":
		var on := func() -> bool: return _look().has("grad")
		_segment("Gradient", [[true, "", "On"], [false, "", "Off"]], on, func(v: bool):
			if v:
				_gradient(GradientBar.READY[0][1])
			else:
				var l := _look().duplicate()
				l.erase("grad")
				_put_look(l)
		)
		bar = GradientBar.new()
		bar.setup(pal)
		_body.add_child(bar)
		bar.changed.connect(_gradient)
		bar.selected.connect(func(_i: int): sync())
		_sync_list.append(func(): bar.show_grad(_look().get("grad", GradientBar.READY[0][1]), _pen_ink(), _second_ink()))
		var tools := HBoxContainer.new()
		tools.add_theme_constant_override("separation", 6)
		_body.add_child(tools)
		for e: Array in [["Turn Around", func(): bar.flip()], ["Pen Color", func(): bar.set_selected_color("1")], ["Second Color", func(): bar.set_selected_color("2")], ["Remove", func(): bar.remove()]]:
			var b := Button.new()
			b.text = e[0]
			b.focus_mode = Control.FOCUS_NONE
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size.y = 32
			b.add_theme_font_size_override("font_size", 12)
			b.pressed.connect(e[1])
			mark.call(b, false)
			tools.add_child(b)
			if e[0] != "Turn Around":
				_sync_list.append(func(): b.disabled = bar.at < 0)
		_hint(func() -> String: return "Tap the bar to add a color, then choose it below." if bar.at < 0 else "This color is selected. Choose another one below.")
		board_on = func() -> bool: return bar.at >= 0
	var board := ColorBoard.new()
	board.setup(pal, 178.0 if _cw > 400.0 else 138.0)
	_body.add_child(board)
	var aim := _aim
	board.picked.connect(func(c: Color):
		var hex := c.to_html(false)
		if aim == "g":
			bar.set_selected_color(hex)
		elif aim == "2":
			_emit("ink_color2", hex)
		elif on_layer:
			_set_look({"ink": hex})
		else:
			_emit("_color", hex)
	)
	board.chosen.connect(func(c: Color): action.emit("recent:" + c.to_html(false)))
	var first := [true]
	_sync_list.append(func():
		var c := _pen_ink()
		if aim == "g":
			c = bar.color_of(bar.at) if bar.at >= 0 else c
		elif aim == "2":
			c = _second_ink()
		elif on_layer and str(_look().get("ink", "")).length() > 2:
			c = Color.html(_look()["ink"])
		board.show_color(c, swatches, recent, first[0])
		first[0] = false
	)
	_when(board, board_on)
	if aim == "1" and not on_layer:
		_mix_strip()
		_foot_row([["Add to Palette", func(): action.emit("add_color")]])
	if simple:
		_effects()
		return
	_label("Changes with the Pen")
	_param("tint")
	_param("across")
	_param("marble")
	_param("mix")
	_label("Shift")
	for k in ["hue", "sat", "val"]:
		_param(k)
	_label("Random for Each Piece")
	for k in ["hue_rand", "sat_rand", "val_rand"]:
		_param(k)
	_label("Random for Each Stroke")
	for k in ["hue_each", "sat_each", "val_each"]:
		_param(k)
	if not on_layer:
		_effects()


# The pen color and the second color stirred together like paint. Tap a step to draw with it.
func _mix_strip() -> void:
	_label("Mix with the Second Color")
	var strip := Control.new()
	strip.custom_minimum_size = Vector2(_cw - 6.0, 36)
	strip.tooltip_text = "Mixes like paint. Tap a step to use it."
	_body.add_child(strip)
	const STEPS := 9
	var shown := [Color.BLACK, Color.WHITE]
	var step := func(i: int) -> Color: return Brush.mix_paint(shown[0], shown[1], float(i) / (STEPS - 1))
	strip.draw.connect(func():
		var w := strip.size.x / STEPS
		for i in STEPS:
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			sb.bg_color = canvas._display_color(step.call(i))
			sb.set_corner_radius_all(int(pal.get("btn_radius", 6)))
			strip.draw_style_box(sb, Rect2(i * w + 2.0, 2.0, w - 4.0, strip.size.y - 4.0))
	)
	strip.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_mix_from = [shown[0], shown[1]]
			_emit("_color", (step.call(clampi(int(ev.position.x / strip.size.x * STEPS), 0, STEPS - 1)) as Color).to_html(false))
	)
	_sync_list.append(func():
		var a := _pen_ink()
		var b := _second_ink()
		# Taking a step from the strip leaves the strip as it is, or one could not try another one.
		if not _mix_from.is_empty() and range(STEPS).any(func(i: int) -> bool: return Brush.mix_paint(_mix_from[0], _mix_from[1], float(i) / (STEPS - 1)).is_equal_approx(a)):
			a = _mix_from[0]
			b = _mix_from[1]
		else:
			_mix_from = []
		if a != shown[0] or b != shown[1]:
			shown[0] = a
			shown[1] = b
			strip.queue_redraw()
	)


func _pen_ink() -> Color:
	return canvas._safe_color(canvas.color_index)


func _second_ink() -> Color:
	return PenDynamics.second_color(_pen_ink(), canvas.ink_color2)


# Takes over a gradient. Without anything that moves along it, one would only see its first color.
func _gradient(g: Array) -> void:
	var with := {"grad": g.duplicate(true)}
	var by: Dictionary = (_look().get("by", {}) as Dictionary).duplicate()
	if not by.has("tint") and Brush.value(_look(), "tint") <= 0.0 and Brush.value(_look(), "across") <= 0.0 and Brush.value(_look(), "mix") <= 0.0:
		with["tint"] = 1.0
		by["tint"] = [["fade", 1.0, 0.0]]
		with["by"] = by
	_set_look(with)


# Ready-made ways to change the color.
func _effects() -> void:
	_label("Quick Effects")
	var on := func() -> bool: return canvas.ink_effect != 0
	_when(_slider("Amount", "ink_strength", 0.05, 1.0, 0.05), on)
	_when(_slider("Length", "ink_length", 60.0, 1200.0, 20.0, _int), func() -> bool: return canvas.ink_effect in [3, 4, 5, 8])
	var opts: Array = []
	for i in PenDynamics.INK_NAMES.size():
		opts.append([i, PenDynamics.INK_NAMES[i], PenDynamics.INK_DESCS[i]])
	_tiles(opts, func() -> int: return canvas.ink_effect, func(m: int): _emit("ink_effect", m), Callable(), func(m: int) -> Dictionary:
		return {"brush_size": 5.0, "width_dynamics_strength": 0.4, "ink_effect": m, "ink_strength": 1.0, "ink_color2": canvas.ink_color2})


func _pen_line() -> void:
	_slider("Smoothing", "smoothing", 0.0, 1.0, 0.01)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_body.add_child(row)
	var l := Label.new()
	l.text = "Method"
	l.custom_minimum_size.x = 92
	row.add_child(l)
	var opt := OptionButton.new()
	opt.focus_mode = Control.FOCUS_NONE
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.custom_minimum_size.y = 36
	opt.fit_to_longest_item = false
	opt.clip_text = true
	for n in StrokeSmoother.ALGO_NAMES:
		opt.add_item(n)
	opt.item_selected.connect(func(i: int): _emit("smoothing_algorithm", i))
	row.add_child(opt)
	_sync_list.append(func(): opt.select(clampi(canvas.smoothing_algorithm, 0, opt.item_count - 1)))
	_hint(func() -> String: return StrokeSmoother.get_description(canvas.smoothing_algorithm))
	_catch_up()
	_body.add_child(HSeparator.new())
	_toggle("Hold to Snap to Shape", "hold_shape_enabled")
	_when(_slider("Hold Time", "hold_shape_delay", 0.15, 1.2, 0.05, func(v: float) -> String: return "%.2fs" % v), func() -> bool: return canvas.hold_shape_enabled)


# Smoothing trails behind the pen; this is how much of the gap is closed at the end.
func _catch_up() -> void:
	var on := func() -> bool: return canvas.smoothing > 0.01 and not (canvas.smoothing_algorithm in [2, 12]) and not (canvas.smoothing_algorithm in [5, 9, 10, 14, 15, 16])
	_when(_slider("Catch-Up", "end_catchup_strength", 0.0, 1.0, 0.05, func(v: float) -> String: return "Off" if v < 0.0005 else _pct(v)), on)
	_when(_hint(func() -> String: return "How far the line catches up when you lift the pen"), on)
	_slider("Clean-Up", "line_cleanup", 0.0, 1.0, 0.05, func(v: float) -> String: return "Off" if v < 0.0005 else _pct(v))
	_hint(func() -> String: return "Evens out small wobbles as you write" if canvas.smoothing > 0.01 else "Evens out the width. Turn on Smoothing to even out the line too.")


func _dashes(_for_kind: String) -> void:
	_toggle("Dashed", "line_dashed")
	_dash_sliders()


func _dash_sliders() -> void:
	var on := func() -> bool: return canvas.line_dashed
	_when(_slider("Dash Length", "dash_length_scale", 0.4, 3.0, 0.1, _x), on)
	_when(_slider("Gap", "dash_gap_scale", 0.4, 3.0, 0.1, _x), on)


func _highlighter() -> void:
	_size_row()
	_slider("Opacity", "highlighter_opacity", 0.05, 1.0, 0.01)
	if simple:
		_slider("Smoothing", "smoothing", 0.0, 1.0, 0.01)
	_toggle("Pen Pressure", "use_pressure")
	var opts: Array = []
	for i in PenDynamics.HL_STYLES.size():
		opts.append([i, PenDynamics.HL_STYLES[i][0], ""])
	_tiles(opts, func() -> int:
		for i in PenDynamics.HL_STYLES.size():
			if Brush.tidy(PenDynamics.HL_STYLES[i][1]).hash() == canvas.hl_look.hash():
				return i
		return -1
	, func(i: int): changed.emit("hl_look", Brush.tidy(PenDynamics.HL_STYLES[i][1])), Callable(), func(i: int) -> Dictionary: return {"brush_size": 14.0, "width_dynamics_strength": 0.0, "pen_look": PenDynamics.HL_STYLES[i][1]})


func _area_highlighter() -> void:
	_segment_key("Shape", [[false, "lasso_highlighter", "Around Ink"], [true, "shape_rect", "Rectangle"]], "hull_highlighter_rect_mode")
	var rect := func() -> bool: return canvas.hull_highlighter_rect_mode
	_when(_slider("Distance", "hull_highlighter_radius", 0.0, 50.0, 0.5, _int), func() -> bool: return not canvas.hull_highlighter_rect_mode)
	_when(_slider("Corners", "rect_highlight_corner_radius", 0.0, 200.0, 1.0, _int), rect)
	_slider("Opacity", "hull_highlighter_opacity", 0.05, 1.0, 0.01)


func _shape() -> void:
	if not shape_modes.is_empty():
		var o: Array = []
		for m: Array in shape_modes:
			o.append([m[0], m[1], "", m[2]])
		_segment("", o, func() -> String: return canvas.line_shape_mode, func(m: String): action.emit("shape:" + m))
	_size_row()
	var is_mode := func(ms: Array) -> bool: return canvas.line_shape_mode in ms
	_when(_slider("Corners", "shape_corner_radius", 0.0, 200.0, 1.0, _int), is_mode.bind(["rect", "triangle"]))
	if canvas.line_shape_mode in ["arrow", "coords"]:
		_slider("Arrowhead", "arrow_head_scale", 0.4, 2.5, 0.1, _x)
		var heads: Array = []
		for st: int in InkCanvas.ARROW_STYLE_ORDER:
			heads.append([st, str(InkCanvas.ARROW_STYLE_ICONS[st]), "", str(InkCanvas.ARROW_STYLE_TOOLTIPS[st])])
		_segment_key("Style", heads, "arrow_head_style")
	if canvas.line_shape_mode == "coords":
		var ax: Array = []
		for i in 4:
			ax.append([i, InkCanvas.COORD_MODE_ICONS[i], "", InkCanvas.COORD_MODE_TOOLTIPS[i]])
		_segment_key("Axes", ax, "coord_axes_mode")
		_segment_key("Arrows", [[0, "", "None"], [1, "", "One End"], [2, "", "Both"]], "coord_arrows")
		_toggle("Ticks", "coord_ticks")
		_toggle("Grid", "coord_grid")
		_slider("Spacing", "coord_tick_step", 12.0, 120.0, 2.0, _int)
		var b := Button.new()
		b.text = "Match Paper Grid"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 34
		b.pressed.connect(func(): action.emit("match_grid"))
		_body.add_child(b)
	if canvas.line_shape_mode == "grid":
		_slider("Rows", "grid_shape_rows", 1.0, 24.0, 1.0, _int)
		_slider("Columns", "grid_shape_cols", 1.0, 24.0, 1.0, _int)
	if canvas.line_shape_mode not in ["line", "coords"]:
		_toggle("Fill", "shape_fill_enabled")
		_when(_slider("Fill Opacity", "fill_opacity", 0.05, 1.0, 0.05), func() -> bool: return canvas.shape_fill_enabled)
	_dashes("shape")
	if preset_id == "" and not shape_modes.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_body.add_child(row)
		var l := Label.new()
		l.text = "Shape Buttons"
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var less := _mini("minus", "slot_remove", row)
		var n := Label.new()
		n.custom_minimum_size.x = 24
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(n)
		_mini("plus", "slot_add", row)
		_sync_list.append(func():
			n.text = str(slot_count)
			less.disabled = slot_count <= 1
		)


func _mini(icon: String, id: String, row: Control) -> Button:
	var b := Button.new()
	UiIcons.apply_button_icon(b, icon, 14.0)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(36, 34)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(func(): action.emit(id))
	row.add_child(b)
	return b


func _eraser() -> void:
	_segment_key("Erases", [[true, "eraser", "Partial"], [false, "eraser_stroke", "Whole Strokes"]], "eraser_partial")
	_size_row()
	_toggle("Erase Highlights", "eraser_affects_highlighters")
	_toggle("Pen Tail Erases Strokes", "pen_inverted_uses_whole_stroke")


func _lasso_eraser() -> void:
	_segment_key("Area", [[false, "lasso_eraser", "Lasso"], [true, "rect_eraser", "Rectangle"]], "lasso_eraser_rect_mode")
	_segment_key("Erases", [[true, "", "Inside Only"], [false, "", "Whole Strokes"]], "lasso_eraser_partial")
	_toggle("Erase Highlights", "eraser_affects_highlighters")


func _select() -> void:
	if group_row.visible == false:
		_segment("", [["lasso", "lasso", "Lasso"], ["rect", "select_square", "Rectangle"], ["vspace", "vertical_space", "Add Space"]], func() -> String:
			if canvas.current_tool == InkCanvas.Tool.VERTICAL_SPACE:
				return "vspace"
			return "rect" if canvas.selection_rect_mode else "lasso", func(m: String): action.emit("subtool:" + m))
	_label("Selects")
	for e in [["Ink", "select_strokes"], ["Highlights", "select_highlights"], ["Images", "select_images"], ["PDF Pages", "select_pdfs"]]:
		_toggle(e[0], e[1])
	if group_row.visible or preset_id != "":
		return
	_label("Toolbar Buttons")
	for e in [["Rectangle Selection", "rect"], ["Add Space", "vspace"]]:
		var b := CheckButton.new()
		b.text = e[0]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 34
		b.toggled.connect(func(_on: bool):
			if not _syncing:
				action.emit("separate:" + e[1])
		)
		_no_box(b)
		_body.add_child(b)
		_sync_list.append(func(): b.set_pressed_no_signal(bool(separate.get(e[1], false))))
	_label("Selection Controls")
	var places := [[0, "", "Off"], [1, "", "Popup"], [2, "", "Top"], [3, "", "Both"]]
	_segment_key("Size Slider", places, "selection_size_slider_mode")
	_segment_key("Opacity Slider", places, "selection_opacity_slider_mode")
	_toggle("Fill Selection Box", "selection_fill_enabled")

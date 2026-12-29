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
const LinkPane := preload("res://link_pane.gd")
const FineToggle := preload("res://fine_toggle.gd")
const Tuning := preload("res://tuning.gd")
const PopupSheet := preload("res://popup_sheet.gd")
const ToolBox := preload("res://tool_box.gd")

const WIDTH := 356.0
const SIDE := 146.0                      # of the list of pages
const LARGE := Vector2(680, 720)
const LEAST := Vector2(340, 330)
## The pages of the brush editor, in groups.
const GROUPS := [
	["", [["pen", "Library"], ["quick", "Adjust"]]],
	["Shape", [["tip", "Tip"], ["edge", "Edges"], ["width", "Width"], ["tips", "Taper"]]],
	["Ink", [["color", "Color"], ["ink", "Ink"], ["mix", "Paint"], ["grain", "Texture"]]],
	["Behavior", [["inputs", "Pen Control"], ["vary", "Variation"], ["line", "Smoothing"], ["layers", "Layers"]]],
]
const TAB_ICONS := {
	"pen": "brushes", "quick": "settings", "tip": "brush_tip", "edge": "waves",
	"width": "width_line", "tips": "taper_line", "color": "color_swatch", "ink": "droplet",
	"mix": "paint_brush", "grain": "grid_texture", "inputs": "pen_dynamics", "vary": "sparkles",
	"line": "shape_curve", "layers": "layers", "tune": "pen_dynamics",
}
const TABS := {
	"pen": [["pen", "Library"], ["quick", "Adjust"], ["tip", "Tip"], ["edge", "Edges"], ["width", "Width"], ["tips", "Taper"], ["color", "Color"], ["ink", "Ink"], ["mix", "Paint"], ["grain", "Texture"], ["inputs", "Pen Control"], ["vary", "Variation"], ["line", "Smoothing"], ["layers", "Layers"]],
	"highlighter": [["pen", "Highlighter"], ["tip", "Tip"], ["vary", "Variation"], ["grain", "Texture"], ["inputs", "Pen Control"], ["line", "Smoothing"]],
}
const SIMPLE_TABS := {"pen": ["pen", "quick", "line"], "highlighter": ["pen"]}
const NOTE_TABS := {"pen": ["pen", "quick", "width", "tips", "color", "line"], "highlighter": ["pen", "line"]}
const NOTE_STYLE_CATS := ["Writing", "Lines", "Markers", "Calligraphy"]
const ART_STYLE_CATS := ["Pencils", "Colored Pencils", "Charcoal", "Ink", "Paint", "Watercolor", "Mixing", "Markers", "Spray", "Sketching", "Webs", "Threads", "Nature", "Texture", "Digital", "Glow", "Colorful", "Craft", "Patterns", "Calligraphy", "Writing", "Lines"]
const NOTES_PENS := [["Ballpoint", "Ballpoint"], ["Gel Pen", "Gel Pen"], ["Fineliner", "Fineliner"], ["Fountain", "Fountain"], ["Felt Tip", "Felt Tip"], ["Soft Pencil", "Pencil"]]
const NOTES_PEN_TABS := [["pen", "Pen"], ["tune", "Feel & Width"]]
const NOTES_SWAP_CATS := ["Writing", "Lines", "Markers", "Calligraphy", "Pencils", "Ink", "All"]
const NOTES_HL_TIPS := [[0, "Round"], [1, "Chisel"], [2, "Flat"]]
const TAB_HINTS := {"pen": "Ready-made and saved pens", "tip": "What the pen leaves behind, and how the tip turns", "quick": "The settings that matter most for this pen", "vary": "Everything random", "edge": "Soft, wet, rough and bleeding edges", "grain": "Paper that shows through", "ink": "Opacity, overlaps, ink flow and shine", "mix": "Water, thick paint, pigment and mixing", "inputs": "What pressure, tilt and speed change",
	"color": "Colors, gradients and how they change", "layers": "Several brushes in one pen", "width": "What makes the line thick or thin", "tips": "How a line begins and ends", "line": "Smoothing and shapes"}

## Which settings are on which page. What a brush can't do is left out.
const PARTS := {
	"tip": [["", ["threads", "pull", "swing", "flow", "fall", "whirl", "count", "thick", "spread", "sprout", "grow", "grow_turn", "curl", "fork", "tip", "stem", "gap", "size", "press", "line", "tile_len", "tile_h", "twist", "web", "web_amt", "web_ink", "web_all", "hard", "hatch_turn", "hatch_gap", "cross"]],
		["Broad Nib", ["nib", "nib_turn", "nib_thin", "rail"]], ["Bristles", ["streak", "hairs", "parch", "load", "lift", "dry", "fray"]], ["Angle", ["squash", "turn", "spin"]], ["Placing", ["dab", "snap", "amount", "density", "sides", "model", "offset"]]],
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
var _fit_waits := false
var _first := {}                         # the values from when the window opened
var mark := Callable()                   # (button, chosen): the app's look for a chosen option
var sample_of := Callable()              # returns the tool as a preset, for the sample
var shape_modes: Array = []              # [[mode, icon, name]]
var slot_count := 1
var separate := {}                       # which selection tools have their own button
var pinned := false
var simple := false                      # only the settings one needs every day
var app_mode := "notes"                  # "notes", "art" or "all"
var my_shape := ""                       # the drawing last taken as a brush shape
var own_pens: Array = []                 # saved pens: [id, name, settings]
var notes_tag_pens: Array = []           # "Note Taking" tag keys ("s:..." / "o:...")
var dirty_pen_keys: Array = []           # pen keys with unsaved edits
var pen_names: Dictionary = {}           # "s:<canon>" -> custom display name
var style_overrides: Dictionary = {}     # "s:<canon>" -> overridden settings dict
var pen_tags: Array = []                 # [{id, name, pens}]
var cat_tag_added: Dictionary = {}       # cat_name -> [pen_key]
var cat_tag_removed: Dictionary = {}     # cat_name -> [pen_key]
var _style_was := -1
var _color_jitter_tab := 0
var _open_by := ""                       # the slider whose inputs are shown
var group_row: HFlowContainer

var _title: Label
var _mod_dot: Button
var _layer_pill: Button
var _btn_pin: Button
var _btn_more: Button
var _btn_mode: Button
var _sample: Control
var _pad_grip: Control
var _pad_h := 0.0
var _pad_pull := NAN
var _pad_pull_from := 0.0
var _top_sep: ColorRect
var _foot_sep: ColorRect
var _tab_scroll: ScrollContainer
var _tab_row: HBoxContainer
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
const BrushCursor := preload("res://brush_cursor.gd")
const ColorBoard := preload("res://color_board.gd")
const GradientBar := preload("res://gradient_bar.gd")

var recent_pens: Array = []              # names of ready-made pens used lately
var loved_pens: Array = []               # and of the favorites
var recent: Array = []                   # colors used before, as hex values
var _pad_view: TryPad
var _side: VBoxContainer                 # list of pages, in the large window
var _side_scroll: ScrollContainer
var _side_frame: PanelContainer
var _side_style: StyleBoxFlat
var _find: LineEdit                      # looks for settings and pens
var _find_box: Control
var _rename_row: HBoxContainer
var _rename_edit: LineEdit
var _rename_cb := Callable()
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
var _side_pane: PanelContainer           # what the chosen setting follows, beside the settings in a wide window
var _links_pane: LinkPane
var _row_keys: Array = []                # the settings on this page that can follow an input
static var _link_clip: Array = []        # a copied link: [input, amount, bend, curve]
static var _page_clip: Array = []        # a copied page: [page, settings]
var _cw := WIDTH - 46.0                  # room for the content
var _layer := -1                         # the layer that is being edited, -1 for the pen itself
var _aim := "1"                          # what the color board changes: "1", "2" or "g" for the gradient
var _notes_swap_idx := -1
var _notes_swap_cat := "Writing"
var _notes_swap_query := ""
var _notes_width_dd_open := false
var _root_v: VBoxContainer
var _mid: HBoxContainer


func _notes_simple() -> bool:
	return app_mode == "notes" and kind in ["pen", "highlighter"]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size.x = WIDTH
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	_root_v = v
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.mouse_default_cursor_shape = Control.CURSOR_MOVE
	head.tooltip_text = "Drag to move · Double-click to maximize"
	head.add_theme_constant_override("separation", 2)
	head.gui_input.connect(_on_head_input)
	v.add_child(head)
	var grip_ic := UiIcons.make_icon_rect("grip", 14.0)
	grip_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grip_ic.modulate.a = 0.45
	grip_ic.custom_minimum_size.x = 16
	head.add_child(grip_ic)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 16)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_title)
	_mod_dot = Button.new()
	_no_box(_mod_dot)
	_mod_dot.focus_mode = Control.FOCUS_NONE
	_mod_dot.custom_minimum_size = Vector2(22, 22)
	_mod_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mod_dot.mouse_filter = Control.MOUSE_FILTER_STOP
	_mod_dot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_mod_dot.tooltip_text = "Modified from preset · Tap for options"
	_mod_dot.visible = false
	_mod_dot.draw.connect(func():
		var acc := Color(pal.get("accent", Color.SKY_BLUE), 1.0)
		if _mod_dot.is_hovered():
			_mod_dot.draw_circle(_mod_dot.size * 0.5, 8.0, Color(acc, 0.2), true, -1.0, true)
		_mod_dot.draw_circle(_mod_dot.size * 0.5, 4.0, acc, true, -1.0, true)
	)
	_mod_dot.pressed.connect(func(): _open_active_pen_menu(_mod_dot))
	head.add_child(_mod_dot)
	_layer_pill = Button.new()
	_layer_pill.focus_mode = Control.FOCUS_NONE
	_layer_pill.custom_minimum_size = Vector2(0, 24)
	_layer_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_layer_pill.add_theme_font_size_override("font_size", 11)
	_layer_pill.tooltip_text = "Editing a layer — click to open Layers"
	_layer_pill.visible = false
	_layer_pill.pressed.connect(func(): go_to("layers"))
	head.add_child(_layer_pill)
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

	_pad_grip = Control.new()
	_pad_grip.custom_minimum_size.y = 8
	_pad_grip.mouse_filter = Control.MOUSE_FILTER_STOP
	_pad_grip.mouse_default_cursor_shape = Control.CURSOR_VSIZE
	_pad_grip.tooltip_text = "Drag to resize preview · Double-click to reset"
	_pad_grip.draw.connect(func():
		var col := Color(pal.get("text", Color.WHITE), 0.55 if not is_nan(_pad_pull) else 0.22)
		var pill := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		pill.bg_color = col
		pill.set_corner_radius_all(2)
		_pad_grip.draw_style_box(pill, Rect2((_pad_grip.size.x - 36.0) * 0.5, (_pad_grip.size.y - 3.0) * 0.5, 36.0, 3.0))
	)
	_pad_grip.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			_pad_grip.accept_event()
			if ev.double_click and ev.pressed:
				_pad_h = 0.0
				_pad_pull = NAN
				refresh_sample()
				refit()
				_pad_grip.queue_redraw()
			elif ev.pressed:
				_pad_pull = get_global_mouse_position().y
				_pad_pull_from = _sample.custom_minimum_size.y
				_pad_grip.queue_redraw()
			elif not is_nan(_pad_pull):
				_pad_pull = NAN
				_pad_grip.queue_redraw()
		elif ev is InputEventMouseMotion and not is_nan(_pad_pull):
			_pad_grip.accept_event()
			_pad_h = clampf(_pad_pull_from + get_global_mouse_position().y - _pad_pull, 68.0, 260.0)
			refresh_sample()
			refit()
	)
	v.add_child(_pad_grip)

	_top_sep = ColorRect.new()
	_top_sep.custom_minimum_size.y = 1
	_top_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_top_sep)

	_find = LineEdit.new()
	_find.placeholder_text = "Find settings and pens"
	_find.clear_button_enabled = true
	_find.custom_minimum_size.y = 34
	_find.visible = false
	_find.text_changed.connect(func(_t: String): _look_for())
	_find.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			_find.accept_event()
			_toggle_find()
	)
	v.add_child(_find)

	_rename_row = HBoxContainer.new()
	_rename_row.add_theme_constant_override("separation", 4)
	_rename_row.visible = false
	v.add_child(_rename_row)
	_rename_edit = LineEdit.new()
	_rename_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rename_edit.custom_minimum_size.y = 32
	_rename_edit.max_length = 40
	_rename_edit.text_submitted.connect(func(_t: String): _commit_inline_name())
	_rename_edit.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			_rename_edit.accept_event()
			_close_inline_name()
	)
	_rename_row.add_child(_rename_edit)
	var rn_ok := Button.new()
	UiIcons.apply_button_icon(rn_ok, "check", 14.0)
	rn_ok.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rn_ok.focus_mode = Control.FOCUS_NONE
	rn_ok.custom_minimum_size = Vector2(32, 32)
	rn_ok.pressed.connect(_commit_inline_name)
	_rename_row.add_child(rn_ok)
	var rn_cancel := Button.new()
	UiIcons.apply_button_icon(rn_cancel, "close", 14.0)
	rn_cancel.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rn_cancel.focus_mode = Control.FOCUS_NONE
	rn_cancel.custom_minimum_size = Vector2(32, 32)
	rn_cancel.pressed.connect(_close_inline_name)
	_rename_row.add_child(rn_cancel)

	_tab_scroll = ScrollContainer.new()
	_tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tab_scroll.custom_minimum_size.y = 36
	_tab_scroll.visible = false
	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 4)
	_tab_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_scroll.add_child(_tab_row)
	v.add_child(_tab_scroll)
	TouchScroll.attach(_tab_scroll)

	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 10)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(mid)
	_mid = mid
	_side_style = UiIcons.smooth_stylebox(StyleBoxFlat.new())
	_side_style.content_margin_left = 6
	_side_style.content_margin_right = 6
	_side_style.content_margin_top = 6
	_side_style.content_margin_bottom = 6
	_side_frame = PanelContainer.new()
	_side_frame.add_theme_stylebox_override("panel", _side_style)
	_side_frame.custom_minimum_size.x = _side_w()
	_side_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 2)
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side_scroll = ScrollContainer.new()
	_side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_side_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_side_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side_scroll.add_child(_side)
	_side_frame.add_child(_side_scroll)
	mid.add_child(_side_frame)
	TouchScroll.attach(_side_scroll)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mid.add_child(_scroll)
	TouchScroll.attach(_scroll)
	_side_pane = PanelContainer.new()
	_side_pane.visible = false
	_side_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_child(_side_pane)
	var ps := ScrollContainer.new()
	ps.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side_pane.add_child(ps)
	TouchScroll.attach(ps)
	_links_pane = LinkPane.new()
	# Room for the scroll bar.
	var pm := MarginContainer.new()
	pm.add_theme_constant_override("margin_right", 8)
	pm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pm.add_child(_links_pane)
	ps.add_child(pm)
	_foot_sep = ColorRect.new()
	_foot_sep.custom_minimum_size.y = 1
	_foot_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_foot_sep)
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
	UiIcons.apply_button_icon(b, icon, 16.0 if not UiIcons.touch_ui() else 17.0)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(38, 36) if UiIcons.touch_ui() else Vector2(32, 32)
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
	return kind in ["pen", "highlighter"] and not _notes_simple()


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
				set_meta("columns_were", _side_pane.visible)
				_pause_sheets(true)
				if not pinned:
					set_pinned(true)
			elif _pull != Vector2.INF:
				_pull = Vector2.INF
				_pause_sheets(false)
				resized_to.emit(_which(), wins.get(_which(), size))
				var new_cw := _room_for(size.x)
				var flipped_compact := (_cw < 360.0) != (new_cw < 360.0) or _side_pane.visible != bool(get_meta("columns_were", _side_pane.visible))
				_cw = new_cw
				var cur_t := str(_tab.get(kind, ""))
				if flipped_compact and not (cur_t in ["pen", "find", "new"]):
					var at := _scroll.scroll_vertical
					_build()
					_scroll.set_deferred("scroll_vertical", at)
				refit()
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
	var want_side := _large() and to.x >= 560.0 and _side.get_child_count() > 0
	if _side_frame.visible != want_side:
		_side_frame.visible = want_side
	var want_tabs := not want_side and _tab_row.get_child_count() > 1
	if _tab_scroll.visible != want_tabs:
		_tab_scroll.visible = want_tabs
	_show_columns()
	_reflow_grids(_room_for(to.x))
	custom_minimum_size = to
	_scroll.custom_minimum_size.y = 0.0
	_side_frame.custom_minimum_size.y = 0.0
	size = to
	if not right:
		position.x = from.end.x - to.x
	keep_inside()


func _pause_sheets(on: bool) -> void:
	if _body == null:
		return
	for n in _body.find_children("*", "SubViewport", true, false):
		if n is InkSheet:
			(n as InkSheet).paused = on
			if not on and n.is_inside_tree():
				n.set_process(true)


func _reflow_grids(cw_now: float) -> void:
	if _body == null:
		return
	for n in _body.find_children("*", "GridContainer", true, false):
		if not n.has_meta("tile_base_cols"):
			continue
		var g := n as GridContainer
		var base_cols := int(g.get_meta("tile_base_cols"))
		var in_card := bool(g.get_meta("tile_in_card", false))
		var avail := cw_now - (20.0 if in_card else 0.0)
		var cols := base_cols
		if avail > 380.0:
			var target_w := float({3: 106.0, 4: 84.0, 5: 62.0}.get(base_cols, avail / maxf(1.0, float(base_cols))))
			cols = maxi(base_cols, floori((avail + 6.0) / (target_w + 6.0)))
		if g.columns != cols:
			g.columns = cols


func _place_grips() -> void:
	for e: Array in _grips:
		var g: Control = e[0]
		var in_it := g.get_parent_control().size
		# The corner of the window is a little outside of its content.
		g.position = Vector2(in_it.x - 20.0 if e[1] else -10.0, in_it.y - 20.0)


func _room_for(w: float) -> float:
	var all := w - (_side_w() + 52.0 if w >= 560.0 and _large() else 46.0)
	return floorf((all - (_pane_width(w) + 10.0 if _in_columns(w) else 0.0)) / 10.0) * 10.0


const PANE_PAGES := ["quick", "tip", "edge", "width", "tips", "color", "ink", "mix", "grain", "inputs", "vary", "line"]


# In a wide window the curves stand beside the settings, so nothing has to open and close.
func _in_columns(w: float) -> bool:
	return Tuning.wide_editor > 0.5 and _large() and not simple and w - _side_w() - 52.0 >= 610.0 and str(_tab.get(kind, "")) in PANE_PAGES


func _pane_width(w: float) -> float:
	return clampf((w - _side_w() - 52.0) * 0.52, 300.0, 760.0)


func _show_columns() -> void:
	var w := _window().x if _can_resize() else 0.0
	var on := _can_resize() and _in_columns(w)
	if _side_pane.visible != on:
		_side_pane.visible = on
	if on:
		_side_pane.custom_minimum_size.x = _pane_width(w)
		_choose_row()


# There is always one setting to show, of this page if possible.
func _choose_row() -> void:
	if _open_by != "" and _row_keys.has(_open_by) and _can(_open_by):
		return
	var by: Dictionary = _look().get("by", {})
	var able := _row_keys.filter(_can)
	var used := able.filter(func(k: String) -> bool: return by.has(k))
	_open_by = str((used + able + [""])[0])


## After other sliders or columns were chosen in the settings.
func new_layout() -> void:
	show_tool(kind, _base_title)
	refit()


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
	if kind != p_kind or title != _base_title or not is_visible_in_tree():
		_first = {}
	if kind != p_kind:
		_origin = {}
		_open_by = ""
		_notes_swap_idx = -1
		_notes_width_dd_open = false
	_close_inline_name()
	kind = p_kind
	_title.text = title
	_base_title = title
	_btn_more.visible = kind not in ["size", "group"]
	var notes_compact := _notes_simple()
	var notes_pen_tabs := app_mode == "notes" and kind == "pen"
	var tabs: Array = NOTES_PEN_TABS if notes_pen_tabs else ([] if notes_compact else TABS.get(kind, []))
	_btn_mode.visible = not tabs.is_empty() and not notes_pen_tabs
	if notes_compact:
		_layer = -1
		_find.visible = false
		_find.text = ""
	elif app_mode == "notes":
		_layer = -1
		if NOTE_TABS.has(kind):
			var allowed: Array = NOTE_TABS[kind]
			tabs = tabs.filter(func(t: Array) -> bool: return t[0] in allowed)
	if not notes_compact and simple:
		tabs = tabs.filter(func(t: Array) -> bool: return t[0] in SIMPLE_TABS[kind])
	_btn_mode.flat = not simple
	if mark.is_valid():
		mark.call(_btn_mode, simple)
	_btn_mode.tooltip_text = "Show All Settings (currently Simple)" if simple else "Simple Mode (fewer settings)"
	for b: Button in [_btn_undo, _btn_redo]:
		b.visible = _can_resize()
	_btn_find.visible = kind == "pen" and not notes_compact
	if mark.is_valid():
		mark.call(_btn_find, _find.visible)
	_pad_grip.visible = _can_resize()
	for e: Array in _grips:
		e[0].visible = _can_resize()
	var win := _window() if _can_resize() else Vector2(WIDTH, 0)
	var large := _large() and win.x >= 560.0
	_cw = _room_for(win.x) if _can_resize() else WIDTH - 26.0
	_scroll.custom_minimum_size.x = 0.0
	_tab_scroll.visible = tabs.size() > 1 and not large
	_side_frame.visible = large
	if notes_pen_tabs:
		if _tab_scroll.get_index() < _mid.get_index():
			_root_v.move_child(_tab_scroll, _mid.get_index())
	else:
		if _tab_scroll.get_index() > _mid.get_index():
			_root_v.move_child(_tab_scroll, _mid.get_index())
	_style_chrome()
	for box: Control in [_tab_row, _side]:
		for ch in box.get_children():
			box.remove_child(ch)
			ch.queue_free()
	if tabs.is_empty():
		_layer = -1
	elif notes_pen_tabs:
		if not (str(_tab.get("pen", "pen")) in ["pen", "tune"]):
			_tab["pen"] = "pen"
		for t: Array in NOTES_PEN_TABS:
			var tab_id := str(t[0])
			var tab_name := str(t[1])
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(0, 36.0 if UiIcons.touch_ui() else 32.0)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UiIcons.apply_centered(b, "pen" if tab_id == "pen" else "pen_dynamics", 14.0, tab_name, 12)
			b.set_meta("tab", tab_id)
			b.pressed.connect(func(): go_to(tab_id))
			_tab_row.add_child(b)
	else:
		if not tabs.any(func(t: Array) -> bool: return t[0] == _tab.get(kind, "")) and not (kind == "pen" and (_tab.get(kind, "") == "find" or (_tab.get(kind, "") == "new" and app_mode != "notes"))):
			_tab[kind] = tabs[0][0]
		for g: Array in GROUPS:
			var mine: Array = (g[1] as Array).map(func(t: Array) -> Array: return t).filter(func(t: Array) -> bool: return tabs.any(func(x: Array) -> bool: return x[0] == t[0]))
			if g[0] != "" and not mine.is_empty():
				var l := Label.new()
				l.text = str(g[0]).to_upper()
				l.add_theme_font_size_override("font_size", 10)
				l.modulate.a = 0.48
				l.custom_minimum_size.y = 24
				l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
				_side.add_child(l)
			for t: Array in mine:
				var name: String = tabs.filter(func(x: Array) -> bool: return x[0] == t[0])[0][1]
				var tab_id := str(t[0])
				# Build both sidebar and top-tab buttons so resizing across 560px never rebuilds the page.
				for is_side_btn: bool in [true, false]:
					var b := Button.new()
					b.focus_mode = Control.FOCUS_NONE
					b.custom_minimum_size = Vector2(0, 36.0 if UiIcons.touch_ui() else 30.0)
					b.tooltip_text = TAB_HINTS.get(tab_id, "")
					b.pressed.connect(func(): go_to(tab_id))
					b.set_meta("tab", tab_id)
					if is_side_btn:
						UiIcons.apply_button_icon(b, TAB_ICONS.get(tab_id, "settings"), 14.0, name)
						b.alignment = HORIZONTAL_ALIGNMENT_LEFT
						b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
						b.add_theme_font_size_override("font_size", UiIcons.body_text())
					else:
						if tabs.size() <= 4:
							b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
						else:
							UiIcons.apply_button_icon(b, TAB_ICONS.get(tab_id, "settings"), 13.0, name)
						b.text = name
						b.add_theme_font_size_override("font_size", UiIcons.body_text())
					# Dot for modified pages, plus count badge for active links/layers.
					b.draw.connect(func():
						var changed_on: bool = b.get_meta("changed", false)
						var count: int = int(b.get_meta("badge", 0))
						var acc := Color(pal.get("accent", Color.SKY_BLUE), 1.0)
						if is_side_btn:
							var rx := b.size.x - 8.0
							if count > 0:
								var f := b.get_theme_font("font", "Label")
								var ct := str(count)
								var tw := f.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, UiIcons.whole_text(10)).x
								var pw := maxf(16.0, tw + 8.0)
								var pr := Rect2(rx - pw, (b.size.y - 16.0) * 0.5, pw, 16.0)
								var psb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
								psb.bg_color = acc
								psb.set_corner_radius_all(UiIcons.soft(8))
								b.draw_style_box(psb, pr)
								b.draw_string(f, pr.position + Vector2((pw - tw) * 0.5, 12.0), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, UiIcons.whole_text(10), Color(0.08, 0.09, 0.12) if acc.get_luminance() > 0.5 else Color.WHITE)
								rx -= pw + 5.0
							if changed_on:
								b.draw_circle(Vector2(rx - 2.0, b.size.y * 0.5), 3.0, acc, true, -1.0, true)
						else:
							if changed_on:
								b.draw_circle(Vector2(b.size.x - 5.0, 5.0), 2.5, acc, true, -1.0, true)
					)
					(_side if is_side_btn else _tab_row).add_child(b)
	_build()


var _chrome_for := 0


func _style_chrome() -> void:
	_chrome_for = look_key()
	var light := bool(pal.get("is_light", false))
	var bw := int(pal.get("border_w", 1))
	var rad := int(pal.get("card_radius", 10))
	var sep_col := Color(pal.get("border", Color(0.5, 0.5, 0.5)), clampf((0.35 if bw <= 1 else 0.7) * Tuning.ui_lines, 0.0, 1.0))
	_top_sep.color = sep_col
	_foot_sep.color = sep_col
	_side_style.bg_color = pal.get("group_bg", Color(0, 0, 0, 0.16))
	_side_style.set_corner_radius_all(rad)
	_side_style.border_color = Color(pal.get("border", Color(0.5, 0.5, 0.5)), 0.32 if bw <= 1 else 0.75)
	_side_style.set_border_width_all(1 if bw > 1 or int(pal.get("hud_radius", 10)) == 0 else 0)
	_side_frame.add_theme_stylebox_override("panel", _side_style)
	var pane_style := _side_style.duplicate() as StyleBoxFlat
	pane_style.set_content_margin_all(12)
	_side_pane.add_theme_stylebox_override("panel", pane_style)
	if mark.is_valid():
		mark.call(_layer_pill, true)
		if _links_pane.panel == null:
			_links_pane.setup(self, true)
	_mod_dot.queue_redraw()
	_pad_grip.queue_redraw()


func go_to(page: String) -> void:
	if page != "find" and _find.visible:
		_find.visible = false
		_find.text = ""
		if mark.is_valid():
			mark.call(_btn_find, false)
	_notes_swap_idx = -1
	_notes_width_dd_open = false
	_close_inline_name()
	_tab[kind] = page
	_build()
	refit()
	if _tab_scroll.visible:
		for b in _tab_row.get_children():
			if b is Button and b.get_meta("tab", "") == page:
				var target_btn: Control = b
				(func():
					if is_instance_valid(_tab_scroll) and is_instance_valid(target_btn) and _tab_scroll.is_ancestor_of(target_btn):
						_tab_scroll.ensure_control_visible(target_btn)
				).call_deferred()
				break


## How much height there is beside the toolbar, or 0 for all of the window.
var room := 0.0


func _room_now() -> float:
	var all := get_parent_control().size.y - 12.0
	return clampf(room, 300.0, all) if room > 0.0 else all


# The brush editor gets a large window where there is room for one.
func _large() -> bool:
	return kind in ["pen", "highlighter"] and not _notes_simple() and not simple and get_parent_control() != null and get_parent_control().size.x >= 760.0 and _room_now() >= 500.0


# Finished pages, the last used one at the end. Opening the window again or going back to a tab
# only has to show the current values.
var _pages := {}
var _foot_for := ""


## What themes and settings change about the look of a finished page.
func look_key() -> int:
	return hash([pal, UiIcons.current_icon_set, UiIcons.custom_mono_hex, UiIcons.light_ui_mode, Tuning.version, get_theme_default_font()])


# Everything a page is built from. The values its controls show are not part of it.
func _page_key() -> int:
	var c := canvas
	var cw_bucket := 1 if _cw < 360.0 else 2
	var how := [Tuning.slider_field > 0.5, _in_columns(_window().x) if _can_resize() else false]
	if _tab.get(kind, "") == "inputs":
		return hash([app_mode, cw_bucket, _layer, _links_key(), kind, look_key(), dark, UiIcons.touch_ui(), how, canvas.stroke_taper_mode, canvas.width_dynamics_mode, canvas.line_dashed, canvas.pen_fill_enabled, canvas.use_pressure, int(Brush.value(_look(), "body"))])
	var more: Array = (canvas.pen_look.get("more", []) as Array).map(func(l: Dictionary) -> Array: return [l.get("body", 0), l.has("off"), l.has("under"), l.has("art"), Brush.value(l, "opacity")])
	var cur_tab := str(_tab.get(kind, ""))
	return hash([app_mode, how, [notes_tag_pens, _notes_swap_idx, _notes_swap_cat, _notes_width_dd_open] if _notes_simple() else [], [pen_names, style_overrides, pen_tags, cat_tag_added, cat_tag_removed] if cur_tab in ["pen", "find"] or _notes_simple() else [], _color_jitter_tab if cur_tab == "color" else 0, cw_bucket, _layer, more, _aim if cur_tab == "color" else "", simple, own_pens if _cat in ["All", "Untagged", "Mine"] or _notes_simple() else (recent_pens if _cat == "Recent" else (loved_pens if _cat == "Favorites" else [])), loved_pens if cur_tab in ["pen", "find"] else [], loved_pens.is_empty(), recent_pens.is_empty(), kind, preset_id, cur_tab, _cat if cur_tab == "pen" else "", _find.text if cur_tab == "find" else "", Brush.Own.list("paper") if cur_tab == "grain" else [], Brush.Own.list("tip") if cur_tab == "tip" else [], _page_clip.is_empty() or _page_clip[0] != cur_tab, look_key(), paper, dark, swatches, size_spec, separate, shape_modes, get_theme_default_font(),
		c.line_shape_mode if kind == "shape" else "", UiIcons.current_icon_set, UiIcons.touch_ui(),
		[my_shape, c.pen_look.has("art"), c.hl_look.has("art"), c._safe_color(c.highlighter_color_index) if kind == "highlighter" else (c._safe_color(c.color_index) if cur_tab != "color" else 0), c.nib_angle_deg, c.ink_color2 if cur_tab != "color" else "", PP.min_pressure, PP.pressure_on, PP.dash_scale, PP.gap_scale] if kind in ["pen", "highlighter"] else []])


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for k in _pages:
			var p: Control = _pages[k]["pad"]
			if is_instance_valid(p) and p.get_parent() == null:
				p.free()


func _build() -> void:
	if _chrome_for != look_key():
		# The theme changed while the window was open.
		_style_chrome()
	if _can_resize() and _pull == Vector2.INF:
		_cw = _room_for(_window().x)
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
		_row_keys = pg["keys"]
	else:
		_sync_list = []
		_row_keys = []
		_body = VBoxContainer.new()
		_body.minimum_size_changed.connect(_fit_soon)
		_body.add_theme_constant_override("separation", 5)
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
		UiIcons.even_text(_pad)
		_pages[key] = {"pad": _pad, "body": _body, "sync": _sync_list, "keys": _row_keys}
		if _pages.size() > 13:
			var oldest: int = _pages.keys()[0]
			(_pages[oldest]["pad"] as Control).queue_free()
			_pages.erase(oldest)
	_renew_foot()
	_sample.visible = kind in ["pen", "highlighter", "hull_highlighter", "shape", "eraser", "text"] or (kind == "size" and _sizes_a_tool())
	_pad_grip.visible = _sample.visible and _can_resize()
	_top_sep.visible = _sample.visible or _tab_scroll.visible or _side_frame.visible
	_foot_sep.visible = _foot.visible
	_show_columns()
	sync()


# The buttons at the bottom, which are others for a pen of one's own.
func _renew_foot() -> void:
	var foot := "%s %s %d" % [kind, app_mode, hash([look_key(), _origin_own])]
	if foot != _foot_for:
		_foot_for = foot
		_fill_foot()
	var any_vis := false
	for ch in _foot.get_children():
		if ch is Button and ch.visible:
			any_vis = true
			break
	_foot.visible = any_vis
	_foot_sep.visible = any_vis


func _fill_page() -> void:
	match kind:
		"pen", "highlighter":
			if _notes_simple():
				if kind == "pen":
					if str(_tab.get("pen", "pen")) == "tune":
						_notes_pen_tune()
					else:
						_notes_pen()
				else:
					_notes_highlighter()
				return
			match str(_tab.get(kind, "pen")):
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
	if kind == "size":
		_foot_btn("trash", "Remove", "size_remove")
		_foot_btn("plus", "New", "size_add")
		_foot_btn("check", "Done", "size_done")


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
	b.pressed.connect(func():
		if id == "revert_origin":
			_layer = -1
			restored.emit(_origin)
			_hist_timer.start()
		else:
			action.emit(id)
	)
	b.clip_text = true
	_foot.add_child(b)
	return b


## Fits the height to the content, up to what the screen has room for. The brush editor has a size of
## its own.
# A page that grew a little gets its room, instead of a scroll bar.
func _fit_soon() -> void:
	if _fit_waits or _can_resize() or not is_visible_in_tree():
		return
	_fit_waits = true
	(func():
		_fit_waits = false
		if _body != null and is_visible_in_tree() and not _can_resize():
			refit()
	).call_deferred()


func refit() -> void:
	var want := _body.get_combined_minimum_size().y if _body != null else 0.0
	if _can_resize():
		var win := _window()
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if _pull != Vector2.INF else ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.custom_minimum_size.y = 0.0
		_side_frame.custom_minimum_size = Vector2(_side_w(), 0.0)
		if simple and not wins.has(_which()) and not _full:
			custom_minimum_size = Vector2(win.x, 0.0)
			_scroll.custom_minimum_size.y = minf(maxf(60.0, win.y - _height_of_rest()), maxf(want, 90.0))
		else:
			custom_minimum_size = win
		_reflow_grids(_room_for(win.x))
	else:
		custom_minimum_size = Vector2(WIDTH, 0)
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.custom_minimum_size.y = minf(want, clampf(_room_now() + 28.0 - _height_of_rest() - 40.0, 90.0, 640.0))
	_scroll.visible = want > 0.0
	_pad.add_theme_constant_override("margin_right", 12 if want > maxf(60.0, _scroll.size.y if _scroll.size.y > 10.0 else _scroll.custom_minimum_size.y) + 1.0 else 0)
	reset_size()
	if _can_resize() and not (simple and not wins.has(_which()) and not _full):
		size = _window()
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
	if _can_resize() or kind in ["pen", "highlighter"]:
		_find_origin()
		_renew_foot()
	_syncing = true
	for f in _sync_list:
		f.call()
	if _side_pane.visible:
		_choose_row()
		_links_pane.visible = _open_by != ""
		if _open_by != "":
			_links_pane.show_for(_open_by)
	_syncing = false
	var any_mod := (kind == "pen" or _can_resize()) and _any_change()
	_mod_dot.visible = any_mod
	_renew_foot()
	_layer_pill.visible = kind == "pen" and _layer >= 0
	if _layer_pill.visible:
		_layer_pill.text = "L%d" % (_layer + 1)
	var by_count := 0
	var by_dict: Dictionary = _look().get("by", {})
	for bk in by_dict:
		by_count += (by_dict[bk] as Array).size()
	var layer_count: int = (canvas.pen_look.get("more", []) as Array).size() if kind == "pen" else 0
	for b in _side.get_children() + _tab_row.get_children():
		if b is Button:
			var tid := str(b.get_meta("tab"))
			var on := false if _notes_simple() else _page_changed(tid)
			var badge := 0 if _notes_simple() else (by_count if tid == "inputs" else (layer_count if tid == "layers" else 0))
			var dirty := false
			if b.get_meta("changed", false) != on:
				b.set_meta("changed", on)
				dirty = true
			if int(b.get_meta("badge", 0)) != badge:
				b.set_meta("badge", badge)
				dirty = true
			if dirty:
				b.queue_redraw()
	_show_steps()
	if kind == "pen":
		_title.text = _base_title if _notes_simple() else (_origin_name if _origin_name != "" else _base_title)
	refresh_sample()


# The size popup belongs to whatever tool is in use.
func _sizes_a_tool() -> bool:
	return sample_of.is_valid() and not (sample_of.call() as Dictionary).is_empty()


func _on_page_eraser(on: bool) -> void:
	action.emit("eraser_on:%d" % int(on))
	refresh_sample()


func refresh_sample() -> void:
	if not _sample.visible or not sample_of.is_valid():
		return
	var p: Dictionary = sample_of.call()
	if kind != "size" and Tuning.eraser_on_page > 0.5 and str(p.get("tool_kind", "")) == "eraser":
		p = p.duplicate(true)
		(p["settings"] as Dictionary)["eraser_radius_px"] = canvas.eraser_radius_px * canvas.zoom
	var h := 62.0
	if _can_resize():
		if _pad_h > 0.0:
			h = _pad_h
		else:
			var win := _window()
			h = clampf(win.y * 0.17, 68.0, 260.0) if win.y >= 480.0 else 68.0
	elif kind == "hull_highlighter" or (kind == "shape" and canvas.line_shape_mode != "line"):
		h = 92.0
	_pad_view.for_size = kind == "size"
	_pad_view.quiet = app_mode == "notes"
	if kind == "size":
		_pad_view.size_now = size_value
		_pad_view.zoom = canvas.zoom
		h = 112.0
	if not is_equal_approx(_sample.custom_minimum_size.y, h):
		_sample.custom_minimum_size.y = h
	_pad_view.pal = pal
	if not _pad_view.page_eraser.is_connected(_on_page_eraser):
		_pad_view.page_eraser.connect(_on_page_eraser)
	_pad_view.paper = paper
	_pad_view.dark = dark
	_pad_view.can_draw = kind in ["pen", "highlighter"]
	_pad_view.mouse_default_cursor_shape = Control.CURSOR_CROSS if _pad_view.can_draw else Control.CURSOR_ARROW
	_pad_view.original = _with_origin(p) if _can_resize() and not _notes_simple() and _any_change() else {}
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

func _card(title := "", subtitle := "", parent: Control = null) -> VBoxContainer:
	var pc := PanelContainer.new()
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	var light := bool(pal.get("is_light", false))
	var bw := int(pal.get("border_w", 1))
	sb.bg_color = pal.get("group_bg", Color(0, 0, 0, 0.17))
	sb.set_corner_radius_all(int(pal.get("card_radius", 10)))
	sb.set_border_width_all(1 if bw > 1 or int(pal.get("hud_radius", 10)) == 0 else 0)
	sb.border_color = Color(pal.get("border", Color(0.5, 0.5, 0.5)), 0.35 if bw <= 1 else 0.75)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	pc.add_theme_stylebox_override("panel", sb)
	(parent if parent != null else _body).add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	pc.add_child(v)
	if title != "" or subtitle != "":
		var head := VBoxContainer.new()
		head.add_theme_constant_override("separation", 1)
		v.add_child(head)
		if title != "":
			var l := Label.new()
			l.text = title
			l.add_theme_font_size_override("font_size", 12)
			l.modulate.a = 0.62
			head.add_child(l)
		if subtitle != "":
			var sub := Label.new()
			sub.text = subtitle
			sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sub.add_theme_font_size_override("font_size", 11)
			sub.modulate.a = 0.52
			head.add_child(sub)
	return v


func _page_header(page: String, with_page_actions := false) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_body.add_child(row)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 1)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var tabs: Array = TABS.get(kind, [])
	var page_name := page.capitalize()
	for t: Array in tabs:
		if t[0] == page:
			page_name = str(t[1])
			break
	var tl := Label.new()
	tl.text = page_name
	tl.add_theme_font_size_override("font_size", 14)
	left.add_child(tl)
	var hint_text := str(TAB_HINTS.get(page, ""))
	if hint_text != "":
		var hl := Label.new()
		hl.text = hint_text
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hl.add_theme_font_size_override("font_size", 11)
		hl.modulate.a = 0.62
		left.add_child(hl)
	if with_page_actions:
		var acts := HBoxContainer.new()
		acts.add_theme_constant_override("separation", 3)
		acts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(acts)
		var mk := func(ic: String, tip: String, cb: Callable):
			var b := Button.new()
			UiIcons.apply_button_icon(b, ic, 14.0)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(32, 32) if UiIcons.touch_ui() else Vector2(28, 28)
			b.tooltip_text = tip
			b.pressed.connect(cb)
			if mark.is_valid():
				mark.call(b, false)
			acts.add_child(b)
		mk.call("copy", "Copy Page", func():
			_page_clip = [page, _page_part(page)]
			_build()
			refit()
		)
		if not _page_clip.is_empty() and _page_clip[0] == page:
			mk.call("paste", "Paste Page", func(): _put_part(page, _page_clip[1]))
		mk.call("rotate_ccw", "Reset Page", _reset_part.bind(page))


func _label(text: String, parent: Control = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", UiIcons.body_text())
	l.modulate.a = 0.6
	(parent if parent != null else _body).add_child(l)
	return l


func _hint(text_of: Callable, parent: Control = null) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = minf(_cw - 24.0, 200.0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 12)
	l.modulate.a = 0.65
	(parent if parent != null else _body).add_child(l)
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


func _slider(text: String, key: String, lo: float, hi: float, step: float, fmt := Callable(), parent: Control = null) -> Control:
	var compact := _cw < 360.0 and Tuning.slider_field < 0.5
	var acc := Color(pal.get("accent", Color.SKY_BLUE), 1.0)
	var f := fmt if fmt.is_valid() else _pct
	var whole := key.begins_with("look:") and Brush.PARAMS.has(key.substr(5)) and Brush.PARAMS[key.substr(5)][4] is int
	var l := Label.new()
	l.text = text
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	var s := FineSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 1.0 if whole else _steps(step)[1]
	s.coarse = 1.0 if whole else _steps(step)[0]
	s.set_meta("nudge", s.coarse)
	s.tint = pal.get("text", Color.WHITE)
	s.accent = acc
	s.own_colors = true
	s.text_of = f
	s.bipolar = (lo < 0.0 and hi > 0.0)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(70, 26 if not UiIcons.touch_ui() else 32)
	var val_holder: Control
	var container: Control
	if compact:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		(parent if parent != null else _body).add_child(box)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 4)
		box.add_child(top)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(l)
		val_holder = top
		var bot := HBoxContainer.new()
		bot.add_theme_constant_override("separation", 4)
		box.add_child(bot)
		bot.add_child(UiIcons.make_slider_step_button(s, -1.0))
		bot.add_child(s)
		bot.add_child(UiIcons.make_slider_step_button(s, 1.0))
		box.set_meta("top_row", top)
		box.set_meta("slider", s)
		container = box
	else:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		(parent if parent != null else _body).add_child(row)
		l.custom_minimum_size.x = 114
		row.add_child(l)
		row.add_child(UiIcons.make_slider_step_button(s, -1.0))
		row.add_child(s)
		row.add_child(UiIcons.make_slider_step_button(s, 1.0))
		row.set_meta("top_row", row)
		row.set_meta("slider", s)
		val_holder = row
		container = row
	var val := _value_label(val_holder, s)
	s.with(l, val)
	var do_reset := func():
		var was := _origin_value(key)
		if is_nan(was) and key.begins_with("look:"):
			was = float(Brush.PARAMS[key.substr(5)][4])
		if not is_nan(was):
			s.value = was
	s.reset_requested.connect(do_reset)
	s.home(func() -> float:
		var was := _origin_value(key)
		return float(Brush.PARAMS[key.substr(5)][4]) if is_nan(was) and key.begins_with("look:") else was
	, do_reset)
	val_holder.add_child(s.back_button())
	s.value_changed.connect(func(v: float):
		val.text = f.call(v)
		_emit(key, v)
	)
	l.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.double_click:
			do_reset.call()
	)
	_sync_list.append(func():
		var v := _value_of(key)
		if not _first.has(key):
			_first[key] = v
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
		var base_tip := str(container.tooltip_text)
		if other and not ("Double-tap to reset" in base_tip):
			l.tooltip_text = "Double-tap to reset"
		elif not other:
			l.tooltip_text = ""
	)
	return container


# The number at the end of a slider. A tap on it allows typing one.
func _value_label(row: Control, s: FineSlider, small := false) -> Label:
	var val := Label.new()
	val.custom_minimum_size.x = 50
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val.mouse_filter = Control.MOUSE_FILTER_STOP
	val.mouse_default_cursor_shape = Control.CURSOR_IBEAM
	val.tooltip_text = "Tap to type a value"
	val.add_theme_font_size_override("font_size", UiIcons.body_text())
	var hov := [false]
	val.mouse_entered.connect(func():
		hov[0] = true
		val.queue_redraw()
	)
	val.mouse_exited.connect(func():
		hov[0] = false
		val.queue_redraw()
	)
	val.draw.connect(func():
		if hov[0]:
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			sb.bg_color = Color(pal.get("text", Color.WHITE), 0.1)
			sb.set_corner_radius_all(UiIcons.soft(5))
			val.draw_style_box(sb, Rect2(Vector2(2, 1), val.size - Vector2(2, 2)))
	)
	row.add_child(val)
	s.fine_changed.connect(func(on: bool): val.modulate = Color(pal.get("accent", Color.SKY_BLUE), 1.0) if on else Color.WHITE)
	return val


# ---------------------------------------------------------------- What was changed

func _find_origin() -> void:
	if kind != "pen":
		if _origin.is_empty():
			_origin = _now_settings()
		return
	if preset_id != "" and _origin_own != preset_id:
		for p: Array in own_pens:
			if p[0] == preset_id:
				_take_origin(p[2], p[1], p[0])
				return
	if _origin.is_empty():
		var i := _current_style()
		if i >= 0:
			_take_origin(PenDynamics.STYLES[i], PenDynamics.STYLES[i]["name"], "")
		else:
			_origin = _now_settings()
			_origin_name = ""


func _active_pen_key_now() -> String:
	if _origin_own != "":
		return "o:" + _origin_own
	if preset_id != "":
		return "o:" + preset_id
	if _origin_name != "":
		return "s:" + _origin_name
	var ci := _current_style()
	return "s:" + str(PenDynamics.STYLES[ci]["name"]) if ci >= 0 else ""


func _pen_display_name(key: String, fallback := "") -> String:
	if key.begins_with("s:"):
		if pen_names.has(key):
			var custom := str(pen_names[key]).strip_edges()
			if custom != "":
				return custom
		return key.substr(2) if fallback == "" else fallback
	if key.begins_with("o:"):
		var pid := key.substr(2)
		for p: Array in own_pens:
			if str(p[0]) == pid:
				return str(p[1])
		return fallback if fallback != "" else "Pen"
	return fallback if fallback != "" else key


func _tag_display_name(tag_id: String) -> String:
	if tag_id == "All":
		return "All"
	if tag_id == "Untagged":
		return "All Untagged"
	if tag_id == "Mine":
		return "My Pens"
	if tag_id.begins_with("#"):
		var raw := tag_id.substr(1)
		for t: Variant in pen_tags:
			if t is Dictionary and str((t as Dictionary).get("id", "")) == raw:
				return str((t as Dictionary).get("name", "Tag"))
		return "Tag"
	return tag_id


func _is_pen_untagged(key: String) -> bool:
	for t: Variant in pen_tags:
		if t is Dictionary and ((t as Dictionary).get("pens", []) as Array).has(key):
			return false
	for cn: Variant in cat_tag_added:
		var alist: Variant = cat_tag_added[cn]
		if alist is Array and (alist as Array).has(key):
			return false
	if key.begins_with("s:"):
		var sname := key.substr(2)
		for st: Dictionary in PenDynamics.STYLES:
			if str(st.get("name", "")) == sname:
				var c1 := str(st.get("cat", ""))
				if c1 != "":
					var r1: Variant = cat_tag_removed.get(c1, [])
					if not (r1 is Array and (r1 as Array).has(key)):
						return false
				var c2 := str(st.get("also", ""))
				if c2 != "":
					var r2: Variant = cat_tag_removed.get(c2, [])
					if not (r2 is Array and (r2 as Array).has(key)):
						return false
				break
	return true


func _ask_inline_name(hint: String, initial: String, on_done: Callable) -> void:
	_rename_cb = on_done
	_rename_edit.placeholder_text = hint
	_rename_edit.text = initial
	_rename_row.visible = true
	refit()
	_rename_edit.grab_focus()
	_rename_edit.select_all()


func _commit_inline_name() -> void:
	var t := _rename_edit.text.strip_edges()
	var cb := _rename_cb
	_close_inline_name()
	if t != "" and cb.is_valid():
		cb.call(t)


func _close_inline_name() -> void:
	_rename_cb = Callable()
	if _rename_row != null and _rename_row.visible:
		_rename_row.visible = false
		refit()


func _take_origin(st: Dictionary, name: String, own: String) -> void:
	_origin = style_keys.duplicate()
	for k: String in st:
		_origin[k] = st[k]
	for k in ["name", "cat", "also", "tip", "color_index", "color_hex", "pressure_points"]:
		_origin.erase(k)
	if canvas != null:
		for k: String in ["use_pressure", "min_pressure_scale", "smoothing", "smoothing_algorithm", "end_catchup_strength", "line_cleanup", "fill_opacity", "hold_shape_enabled", "hold_shape_delay"]:
			if not _origin.has(k):
				_origin[k] = canvas.get(k)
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
	if v is float or v is int:
		return float(v)
	# Other tools go back to what they had when the window opened.
	return float(_first.get(key, NAN)) if kind != "pen" else NAN


const PAGE_LOOK := {"tip": ["body", "shape", "shape_b", "tile", "print", "cap", "web_kind", "craft"], "grain": ["grit_kind", "paper_kind"], "color": ["tint", "across", "marble", "mix", "hue", "sat", "val", "hue_rand", "sat_rand", "val_rand", "hue_each", "sat_each", "val_each"]}
const PAGE_SETTINGS := {"width": ["use_pressure", "width_dynamics_strength", "min_pressure_scale", "width_response", "width_dynamics_mode", "nib_angle_deg", "pressure_curve_mode"], "tips": ["stroke_taper_mode", "stroke_taper_strength", "stroke_taper_length"],
	"line": ["smoothing", "smoothing_algorithm", "end_catchup_strength", "line_cleanup", "hold_shape_enabled", "hold_shape_delay"], "color": ["ink_effect"], "pen": ["line_dashed", "pen_fill_enabled", "fill_opacity"]}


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
	if kind == "pen":
		if hash(canvas.width_mix) != hash(_origin.get("width_mix", {})):
			return true
		if str(canvas.ink_color2) != str(_origin.get("ink_color2", "light")):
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
	var any_mod := _any_change()
	var any_vis := false
	for b in _foot.get_children():
		if b is Button and b.has_meta("saves"):
			b.disabled = not any_mod
			b.visible = any_mod
			if mark.is_valid():
				mark.call(b, any_mod)
		elif b is Button and b.has_meta("reverts"):
			b.visible = any_mod
		if b is Button and b.visible:
			any_vis = true
	_foot.visible = any_vis
	_foot_sep.visible = any_vis


# ---------------------------------------------------------------- Finding things

func _toggle_find() -> void:
	_find.visible = not _find.visible
	if mark.is_valid():
		mark.call(_btn_find, _find.visible)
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


const EXTRA_SEARCH := [
	["smoothing", "Smoothing", "line", "even wobble steady", 0.0, 1.0, 0.01, "pct"],
	["width_dynamics_strength", "Pressure Amount", "width", "width size force", 0.0, 1.0, 0.05, "pct"],
	["min_pressure_scale", "Min Width", "width", "thin minimum pressure", 0.05, 0.9, 0.05, "pct"],
	["stroke_taper_strength", "Taper Amount", "tips", "end start fade", 0.0, 1.0, 0.05, "pct"],
	["stroke_taper_length", "Taper Length", "tips", "end start point", 0.3, 3.0, 0.1, "x"],
	["nib_angle_deg", "Nib Angle", "width", "calligraphy tilt turn", 0.0, 180.0, 5.0, "deg"],
	["line_cleanup", "Clean-Up", "line", "wobble smooth width", 0.0, 1.0, 0.05, "pct"],
	["end_catchup_strength", "Catch-Up", "line", "lag tail lift", 0.0, 1.0, 0.05, "pct"],
]


func _style_in_mode(st: Dictionary) -> bool:
	if app_mode != "notes":
		return true
	return str(st.get("cat", "")) in NOTE_STYLE_CATS or str(st.get("also", "")) in NOTE_STYLE_CATS


func _found() -> void:
	var q := _find.text.strip_edges().to_lower()
	var hits := []
	if app_mode != "notes":
		for page: String in PARTS:
			for g: Array in PARTS[page]:
				for k: String in g[1]:
					var p: Array = Brush.PARAMS[k]
					var at := 0 if str(p[0]).to_lower().begins_with(q) else (1 if q in str(p[0]).to_lower() else (2 if q in str(p[5]).to_lower() else 9))
					if at < 9 and _can(k):
						hits.append([at, hits.size(), page, k])
		hits.sort()
	var extra_hits := []
	for e: Array in EXTRA_SEARCH:
		var lbl := str(e[1]).to_lower()
		var kw := str(e[3]).to_lower()
		var at := 0 if lbl.begins_with(q) else (1 if q in lbl else (2 if q in kw else 9))
		if at < 9:
			extra_hits.append([at, e])
	extra_hits.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var allowed_tabs: Array = NOTE_TABS.get(kind, []) if app_mode == "notes" else []
	var pages: Array = TABS[kind].filter(func(t: Array) -> bool: return (allowed_tabs.is_empty() or t[0] in allowed_tabs) and (q in str(t[1]).to_lower() or q in str(TAB_HINTS.get(t[0], "")).to_lower()))
	if not hits.is_empty() or not extra_hits.is_empty() or not pages.is_empty():
		var sc := _card("Settings")
		for eh: Array in extra_hits.slice(0, 4):
			var e: Array = eh[1]
			var fmt := Callable()
			match e[7]:
				"x": fmt = _x
				"deg": fmt = func(v: float) -> String: return _trim(v, 1) + "°"
			_slider(e[1], e[0], e[4], e[5], e[6], fmt, sc)
		for h: Array in hits.slice(0, 7):
			_param(h[3], "", func() -> bool: return true, true, sc)
		if not pages.is_empty():
			_foot_row(pages.slice(0, 3).map(func(t: Array) -> Array: return ["Open " + str(t[1]), go_to.bind(t[0])]), sc)
	var pens := []
	for i in PenDynamics.STYLES.size():
		var st: Dictionary = PenDynamics.STYLES[i]
		if not _style_in_mode(st):
			continue
		var canon := str(st["name"])
		var dname := _pen_display_name("s:" + canon, canon)
		var n := dname.to_lower()
		var nc := canon.to_lower()
		var at := 0 if (n.begins_with(q) or nc.begins_with(q)) else (1 if (q in n or q in nc) else (2 if q in str(st["cat"]).to_lower() else (3 if q in str(st["tip"]).to_lower() else 9)))
		if at < 9:
			pens.append([at, i, "s:" + canon, dname])
	pens.sort()
	var mine := []
	for i in own_pens.size():
		var pn := str(own_pens[i][1])
		if q in pn.to_lower():
			mine.append(["o:" + str(own_pens[i][0]), pn, "Saved pen"])
	if mine.is_empty() and pens.is_empty() and hits.is_empty() and extra_hits.is_empty() and pages.is_empty():
		_hint(func() -> String: return "Nothing found for \"%s\"" % _find.text.strip_edges())
		return
	if mine.is_empty() and pens.is_empty():
		return
	var pc := _card("Pens")
	var preset_by_key := {}
	var display_by_key := {}
	var tile_opts: Array = []
	for m: Array in mine.slice(0, 8):
		tile_opts.append(m)
		display_by_key[m[0]] = m[1]
		var pid_m := str(m[0]).substr(2)
		for op: Array in own_pens:
			if str(op[0]) == pid_m:
				preset_by_key[m[0]] = op[2]
				break
	for e: Array in pens.slice(0, 28):
		var sk := str(e[2])
		tile_opts.append([sk, str(e[3]), str(PenDynamics.STYLES[int(e[1])]["tip"])])
		display_by_key[sk] = str(e[3])
		preset_by_key[sk] = _effective_style(sk, PenDynamics.STYLES[int(e[1])])
	_tiles(tile_opts, _active_pen_key_now, func(k: String): action.emit("activate_pen:" + k), Callable(),
		func(k: String) -> Dictionary: return preset_by_key.get(k, {}), 3, 66.0, pc, true, _open_art_pen_menu.bind(display_by_key))


# i counts the ready-made pens, or one's own from -1 down.
func _use_pen(i: int) -> void:
	if i >= 0:
		action.emit("activate_pen:s:" + str(PenDynamics.STYLES[i]["name"]))
		return
	var p: Array = own_pens[-1 - i]
	action.emit("activate_pen:o:" + str(p[0]))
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
	var b := FineToggle.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	(parent if parent != null else _body).add_child(b)
	b.toggled.connect(func(on: bool): _emit(key, on))
	_sync_list.append(func(): b.set_pressed_no_signal(bool(canvas.get(key))))
	return b


func _switch(text: String, now: Callable, put: Callable, parent: Control = null) -> CheckButton:
	var b := FineToggle.new()
	b.text = text
	(parent if parent != null else _body).add_child(b)
	b.toggled.connect(func(on: bool):
		if not _syncing:
			put.call(on))
	_sync_list.append(func(): b.set_pressed_no_signal(bool(now.call())))
	return b


## options: [value, icon or "", text]
func _segment(text: String, options: Array, cur: Callable, on_pick: Callable, parent: Control = null) -> HBoxContainer:
	var row := HBoxContainer.new()
	Tuning.btn_row(row)
	(parent if parent != null else _body).add_child(row)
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
		b.custom_minimum_size = Vector2(0, 32 if UiIcons.touch_ui() else 28)
		b.set_meta("_on_touch", true)
		if o[1] != "" and o[2] != "":
			UiIcons.apply_centered(b, o[1], 16.0, o[2], 13)
		elif o[1] != "":
			UiIcons.apply_button_icon(b, o[1], 18.0)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.tooltip_text = o[3] if o.size() > 3 else ""
		else:
			b.text = o[2]
			b.add_theme_font_size_override("font_size", UiIcons.body_text())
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
func _tiles(options: Array, cur: Callable, on_pick: Callable, paint: Callable, preset_of := Callable(), cols := 3, h := 62.0, parent: Control = null, is_library := false, on_hold := Callable()) -> GridContainer:
	var host := parent if parent != null else _body
	var avail := _cw - (20.0 if parent != null else 0.0)
	var g := GridContainer.new()
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.set_meta("tile_base_cols", cols)
	g.set_meta("tile_in_card", parent != null)
	g.columns = cols
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	host.add_child(g)
	if avail > 380.0:
		# As many as there is room for.
		cols = maxi(cols, floori((avail + 6.0) / ({3: 106.0, 4: 84.0, 5: 62.0}.get(cols, avail / cols) + 6.0)))
	g.columns = cols
	var w := maxf(48.0, floorf((avail - 6.0 * (cols - 1)) / cols))
	var txt: Color = pal.get("text", Color.WHITE)
	var acc := Color(pal.get("accent", Color(0.42, 0.68, 1.0)), 1.0)
	var rad := int(pal.get("btn_radius", 6))
	var tiles: Array = []
	var sheet := InkSheet.new()
	# Fixed canonical preview cell size so cached textures hit across any window width.
	sheet.cell = Vector2(104.0, maxf(24.0, h - 24.0))
	g.add_child(sheet)
	for o: Array in options:
		var val: Variant = o[0]
		var tile_name := str(o[1])
		var tile_key := ""
		if val is String and ((val as String).begins_with("s:") or (val as String).begins_with("o:")):
			tile_key = str(val)
		elif is_library and val is int and val >= 0 and val < PenDynamics.STYLES.size():
			tile_key = "s:" + str(PenDynamics.STYLES[val]["name"])
		var canon_fav := tile_key.substr(2) if tile_key.begins_with("s:") else tile_name
		var is_fav: bool = is_library and tile_key.begins_with("s:") and canon_fav in loved_pens
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(minf(w, 60.0), h)
		b.tooltip_text = o[2] if o.size() > 2 else ""
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.draw.connect(func():
			var on: bool = b.get_meta("on", false)
			var is_dirty: bool = b.get_meta("dirty", false)
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			sb.bg_color = paper
			sb.set_corner_radius_all(rad)
			if int(pal.get("border_w", 1)) > 1:
				sb.border_color = Color(pal["border"], 0.9)
				sb.set_border_width_all(int(pal.get("border_w", 1)))
			else:
				sb.border_color = Color(txt, 0.14)
				sb.set_border_width_all(1)
			var pr := Rect2(2, 2, b.size.x - 4, b.size.y - 20)
			b.draw_style_box(sb, pr)
			if on or b.is_hovered():
				var ring := UiIcons.smooth_stylebox(StyleBoxFlat.new())
				ring.draw_center = false
				ring.border_color = acc if on else Color(acc, 0.45)
				ring.set_border_width_all(2)
				ring.set_corner_radius_all(rad + 2)
				b.draw_style_box(ring, pr.grow(1.5))
			if is_fav:
				var star_c := Vector2(pr.position.x + 8.0, pr.position.y + 8.0)
				b.draw_circle(star_c, 4.5, Color(acc, 0.2), true, -1.0, true)
				b.draw_circle(star_c, 2.5, acc, true, -1.0, true)
			if is_dirty:
				var dirty_c := Vector2(pr.end.x - 8.0, pr.position.y + 8.0)
				b.draw_circle(dirty_c, 5.0, Color(acc, 0.22), true, -1.0, true)
				b.draw_circle(dirty_c, 3.0, acc, true, -1.0, true)
			var f := b.get_theme_font("font", "Label")
			var max_tw := maxf(8.0, b.size.x - 8.0)
			var shown_name := tile_name
			if f.get_string_size(shown_name, HORIZONTAL_ALIGNMENT_LEFT, -1, UiIcons.whole_text(12)).x > max_tw:
				while shown_name.length() > 1 and f.get_string_size(shown_name + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, UiIcons.whole_text(12)).x > max_tw:
					shown_name = shown_name.left(shown_name.length() - 1)
				shown_name = shown_name.strip_edges() + "…"
			var tw := f.get_string_size(shown_name, HORIZONTAL_ALIGNMENT_LEFT, -1, UiIcons.whole_text(12)).x
			var tx := maxf(4.0, (b.size.x - tw) * 0.5)
			b.draw_string(f, Vector2(tx, b.size.y - 4.0), shown_name, HORIZONTAL_ALIGNMENT_LEFT, max_tw, UiIcons.whole_text(12), acc if on else Color(txt, 0.85))
		)
		var ink: TextureRect
		if preset_of.is_valid():
			var p := _pen_preset(preset_of.call(val), sheet.cell.x)
			var ckey := "p:%d:%d:%d:%d:%s" % [int(sheet.cell.x), int(sheet.cell.y), 1 if dark else 0, paper.to_rgba32(), str(hash(p))]
			ink = sheet.add(PP.draw_sample.bind(p, dark, paper), PP.prepare.bind(sheet.cell, p, dark), ckey)
		else:
			ink = sheet.add(paint.bind(val))
		ink.set_anchors_preset(Control.PRESET_FULL_RECT)
		ink.offset_left = 6.0
		ink.offset_right = -6.0
		ink.offset_top = 4.0
		ink.offset_bottom = -22.0
		b.add_child(ink)
		b.pressed.connect(func():
			if on_hold.is_valid() and (bool(b.get_meta("on", false)) or cur.call() == val):
				on_hold.call(val, b)
			else:
				on_pick.call(val)
		)
		if on_hold.is_valid():
			ToolBox.hold(b, func(): on_hold.call(val, b))
		elif is_library:
			b.gui_input.connect(func(ev: InputEvent):
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
					b.accept_event()
					var items: Array = []
					if tile_key.begins_with("s:"):
						items.append(["love", "star", "Remove Favorite" if canon_fav in loved_pens else "Add to Favorites"])
					items.append(["edit", "settings", "Customize"])
					items.append(["save", "plus", "Save as Preset"])
					PopupSheet.open(get_parent_control(), b.get_global_rect(), pal, items, [], "", tile_name).chosen.connect(func(a: String):
						on_pick.call(val)
						match a:
							"love": action.emit("love_pen:" + canon_fav)
							"edit": go_to("quick")
							"save": action.emit("save_preset")
					)
			)
		g.add_child(b)
		tiles.append([b, val, tile_key])
	sheet.start(get_viewport())
	_sync_list.append(func():
		if not is_instance_valid(g):
			return
		var now: Variant = cur.call()
		for e: Array in tiles:
			if not is_instance_valid(e[0]):
				continue
			var tk := str(e[2])
			var want_on: bool = (e[1] == now)
			var want_dirty: bool = (tk != "" and dirty_pen_keys.has(tk))
			var redraw := false
			if bool(e[0].get_meta("on", false)) != want_on:
				e[0].set_meta("on", want_on)
				redraw = true
			if bool(e[0].get_meta("dirty", false)) != want_dirty:
				e[0].set_meta("dirty", want_dirty)
				redraw = true
			if redraw:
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


func _size_row(parent: Control = null) -> void:
	var most := float(size_spec.get("max", 25.0))
	var row := _slider("Size", "_size", float(size_spec.get("min", 0.2)), maxf(most, 100.0) if kind == "pen" else most, float(size_spec.get("step", 0.1)), func(v: float) -> String: return _trim(v, 2 if v < 10.0 else 1), parent)
	if kind == "pen":
		# Thin lines need the most room on the slider.
		var s: FineSlider = row.get_meta("slider", null)
		if s != null:
			s.exp_edit = true
			s.coarse = 0.05
			s.kind = "size"
			s.open_ended = true
	_follows("pen_size", row, parent)


func _x(v: float) -> String:
	return "%.1fx" % v


func _int(v: float) -> String:
	return str(roundi(v))


# ---------------------------------------------------------------- Tools

func _pen_main() -> void:
	var mode_cats: Array = NOTE_STYLE_CATS if app_mode == "notes" else (ART_STYLE_CATS if app_mode == "art" else PenDynamics.STYLE_CATS)
	var mode_favs: Array = loved_pens.filter(func(n: Variant) -> bool:
		if app_mode != "notes":
			return true
		return PenDynamics.STYLES.any(func(st: Dictionary) -> bool: return st["name"] == n and _style_in_mode(st))
	)
	var mode_recent: Array = recent_pens.filter(func(n: Variant) -> bool:
		if app_mode != "notes":
			return true
		return PenDynamics.STYLES.any(func(st: Dictionary) -> bool: return st["name"] == n and _style_in_mode(st))
	)
	var user_tag_ids: Array = []
	for t: Variant in pen_tags:
		if t is Dictionary and (t as Dictionary).has("id"):
			user_tag_ids.append("#" + str((t as Dictionary)["id"]))
	if _cat == "":
		_cat = "All"
	if _cat == "Mine" and own_pens.is_empty():
		_cat = "All"
	if (_cat == "Recent" and mode_recent.is_empty()) or (_cat == "Favorites" and mode_favs.is_empty()):
		_cat = "All"
	if _cat.begins_with("#") and not (_cat in user_tag_ids):
		_cat = "All"
	if _cat != "All" and _cat != "Untagged" and not (_cat in ["Favorites", "Recent", "Mine"]) and not (_cat in user_tag_ids) and not (_cat in mode_cats):
		_cat = "All"

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	_body.add_child(top)

	var tag_btn := Button.new()
	tag_btn.focus_mode = Control.FOCUS_NONE
	tag_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag_btn.custom_minimum_size = Vector2(0, 36 if UiIcons.touch_ui() else 32)
	tag_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	tag_btn.clip_text = true
	tag_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UiIcons.apply_button_icon(tag_btn, "chevron_down", 14.0, _tag_display_name(_cat))
	tag_btn.tooltip_text = "Choose a pen tag"
	mark.call(tag_btn, false)
	tag_btn.pressed.connect(func():
		var items: Array = [["+new", "plus", "New Tag..."], [], ["All", "check" if _cat == "All" else "grid_large", "All"], ["Untagged", "check" if _cat == "Untagged" else "tag", "All Untagged"]]
		for tid_s: String in user_tag_ids:
			items.append([tid_s, "check" if _cat == tid_s else "tag", _tag_display_name(tid_s)])
		if not mode_favs.is_empty():
			items.append(["Favorites", "check" if _cat == "Favorites" else "star", "Favorites"])
		if not mode_recent.is_empty():
			items.append(["Recent", "check" if _cat == "Recent" else "clock", "Recent"])
		if not own_pens.is_empty():
			items.append(["Mine", "check" if _cat == "Mine" else "pen", "My Pens"])
		items.append([])
		for cn: String in mode_cats:
			items.append([cn, "check" if _cat == cn else "blank", cn])
		PopupSheet.open(get_parent_control(), tag_btn.get_global_rect(), pal, items, [], "", "Pen Tags").chosen.connect(func(picked: String):
			if picked == "+new":
				_ask_inline_name("New tag name", "", func(n: String): action.emit("pen_tag_new:|" + n))
				return
			_cat = picked
			_build()
			refit()
		)
	)
	top.add_child(tag_btn)

	if app_mode != "notes":
		var new_btn := Button.new()
		UiIcons.apply_centered(new_btn, "plus", 14.0, "New Pen", 12)
		new_btn.focus_mode = Control.FOCUS_NONE
		new_btn.custom_minimum_size = Vector2(92, 36 if UiIcons.touch_ui() else 32)
		new_btn.pressed.connect(func(): go_to("new"))
		mark.call(new_btn, false)
		top.add_child(new_btn)

	var keys: Array = []
	if _cat == "All":
		for p: Array in own_pens:
			keys.append("o:" + str(p[0]))
		for st: Dictionary in PenDynamics.STYLES:
			if _style_in_mode(st):
				keys.append("s:" + str(st["name"]))
	elif _cat == "Untagged":
		for p: Array in own_pens:
			var ok := "o:" + str(p[0])
			if _is_pen_untagged(ok):
				keys.append(ok)
		for st: Dictionary in PenDynamics.STYLES:
			if _style_in_mode(st):
				var sk := "s:" + str(st["name"])
				if _is_pen_untagged(sk):
					keys.append(sk)
	elif _cat == "Mine":
		for p: Array in own_pens:
			keys.append("o:" + str(p[0]))
	elif _cat == "Favorites":
		for n: Variant in mode_favs:
			keys.append("s:" + str(n))
	elif _cat == "Recent":
		for n: Variant in mode_recent:
			keys.append("s:" + str(n))
	elif _cat.begins_with("#"):
		var raw_id := _cat.substr(1)
		for t: Variant in pen_tags:
			if t is Dictionary and str((t as Dictionary).get("id", "")) == raw_id:
				keys = ((t as Dictionary).get("pens", []) as Array).duplicate()
				break
	else:
		var removed: Array = cat_tag_removed.get(_cat, []) if cat_tag_removed.has(_cat) else []
		for st: Dictionary in PenDynamics.STYLES:
			if st["cat"] == _cat or st.get("also", "") == _cat:
				var sk := "s:" + str(st["name"])
				if not removed.has(sk):
					keys.append(sk)
		var added: Array = cat_tag_added.get(_cat, []) if cat_tag_added.has(_cat) else []
		for ak: Variant in added:
			var aks := str(ak)
			if not keys.has(aks):
				keys.append(aks)

	var opts: Array = []
	var preset_by_key := {}
	var display_by_key := {}
	var style_by_key := {}
	for st: Dictionary in PenDynamics.STYLES:
		style_by_key["s:" + str(st["name"])] = st
	var own_by_key := {}
	for p: Array in own_pens:
		own_by_key["o:" + str(p[0])] = p
	for k_raw: Variant in keys:
		var k := str(k_raw)
		if k.begins_with("s:") and style_by_key.has(k):
			var st: Dictionary = style_by_key[k]
			var dname := _pen_display_name(k, str(st["name"]))
			opts.append([k, dname, str(st["tip"])])
			preset_by_key[k] = _effective_style(k, st)
			display_by_key[k] = dname
		elif k.begins_with("o:") and own_by_key.has(k):
			var p: Array = own_by_key[k]
			var dname := str(p[1])
			opts.append([k, dname, "Saved pen"])
			preset_by_key[k] = p[2]
			display_by_key[k] = dname
	if opts.is_empty():
		_hint(func() -> String: return "No pens in this tag yet.")
		return
	_tiles(opts, _active_pen_key_now, func(k: String): action.emit("activate_pen:" + k), Callable(), func(k: String) -> Dictionary: return preset_by_key.get(k, {}), 3, 66.0, null, true, _open_art_pen_menu.bind(display_by_key))


func _effective_style(key: String, base_st: Dictionary) -> Dictionary:
	if style_overrides.has(key) and style_overrides[key] is Dictionary:
		return base_st.merged(style_overrides[key] as Dictionary, true)
	return base_st


func _open_active_pen_menu(anchor: Control) -> void:
	if kind != "pen":
		action.emit("menu")
		return
	var k := _active_pen_key_now()
	if _notes_simple():
		var slot_idx := notes_tag_pens.find(k)
		_open_notes_pen_menu(k, slot_idx, anchor)
	else:
		_open_art_pen_menu(k, anchor, {})


func _open_notes_pen_menu(k: String, slot_idx: int, anchor: Control) -> void:
	var tile_name := _pen_display_name(k, k.substr(2) if k.begins_with("s:") else "Pen") if k != "" else "Current Pen"
	var is_k_dirty: bool = k != "" and dirty_pen_keys.has(k)
	var can_save: bool = _any_change() or is_k_dirty or (_current_style() < 0 and _origin_own == "")
	var items: Array = []
	if can_save:
		if k != "":
			items.append(["override", "check", "Override"])
		items.append(["save_new", "plus", "Save as New"])
	if is_k_dirty:
		items.append(["revert_pen", "rotate_ccw", "Revert to Original"])
	if not items.is_empty() and (k != "" or slot_idx >= 0):
		items.append([])
	if k != "":
		items.append(["rename", "text", "Rename"])
	if slot_idx >= 0:
		items.append(["choose", "brushes", "Choose Different Preset"])
	if slot_idx >= 0 and notes_tag_pens.size() > 1:
		items += [[], ["remove", "trash", "Remove from Tag"]]
	PopupSheet.open(get_parent_control(), anchor.get_global_rect(), pal, items, [], "", tile_name).chosen.connect(func(a: String):
		match a:
			"override":
				action.emit("pen_override:" + k)
			"save_new":
				action.emit("pen_save_new:%s|#note_taking" % k)
			"revert_pen":
				action.emit("revert_pen:" + k)
			"rename":
				_ask_inline_name("Rename pen", tile_name, func(n: String): action.emit("rename_pen:%s|%s" % [k, n]))
			"choose":
				_tab["pen"] = "pen"
				_notes_swap_idx = slot_idx
				_notes_swap_query = ""
				_build()
				refit()
			"remove":
				action.emit("notes_tag_remove:" + str(slot_idx))
	)


func _open_art_pen_menu(pen_key: String, btn: Control, display_by_key: Dictionary) -> void:
	var tile_name := str(display_by_key.get(pen_key, _pen_display_name(pen_key))) if pen_key != "" else "Current Pen"
	var canon := pen_key.substr(2) if pen_key.begins_with("s:") else ""
	var is_dirty: bool = pen_key != "" and dirty_pen_keys.has(pen_key)
	var can_save: bool = _any_change() or is_dirty
	var items: Array = []
	if can_save:
		if pen_key != "":
			items.append(["override", "check", "Override"])
		items.append(["save_new", "plus", "Save as New"])
	if is_dirty:
		items.append(["revert_pen", "rotate_ccw", "Revert to Original"])
	if not items.is_empty() and pen_key != "":
		items.append([])
	if pen_key != "":
		items.append(["rename", "text", "Rename"])
		items.append(["add_tag", "tag", "Add to Tag"])
		if _cat != "All" and _cat != "Untagged" and _cat != "Mine":
			items.append(["remove_tag", "close", "Remove from " + _tag_display_name(_cat)])
		items.append([])
		if pen_key.begins_with("s:"):
			items.append(["love", "star", "Remove Favorite" if canon in loved_pens else "Add to Favorites"])
		items.append(["edit", "settings", "Customize"])
	if not can_save:
		items.append(["save_new", "plus", "Save as New"])
	PopupSheet.open(get_parent_control(), btn.get_global_rect(), pal, items, [], "", tile_name).chosen.connect(func(a: String):
		match a:
			"override":
				action.emit("pen_override:" + pen_key)
			"save_new":
				action.emit("pen_save_new:%s|%s" % [pen_key, _cat])
			"rename":
				_ask_inline_name("Rename pen", tile_name, func(n: String): action.emit("rename_pen:%s|%s" % [pen_key, n]))
			"add_tag":
				var mode_cats: Array = NOTE_STYLE_CATS if app_mode == "notes" else (ART_STYLE_CATS if app_mode == "art" else PenDynamics.STYLE_CATS)
				var tag_items: Array = [["+new", "plus", "New Tag..."], []]
				var in_user_tag := {}
				for t: Variant in pen_tags:
					if t is Dictionary and (t as Dictionary).has("id"):
						var tid := "#" + str((t as Dictionary)["id"])
						var has_it: bool = ((t as Dictionary).get("pens", []) as Array).has(pen_key)
						in_user_tag[tid] = has_it
						tag_items.append([tid, "check" if has_it else "tag", str((t as Dictionary).get("name", "Tag"))])
				tag_items.append([])
				for cn: String in mode_cats:
					var has_cat := false
					var rem_c: Array = cat_tag_removed.get(cn, []) if cat_tag_removed.has(cn) else []
					var add_c: Array = cat_tag_added.get(cn, []) if cat_tag_added.has(cn) else []
					if add_c.has(pen_key):
						has_cat = true
					elif pen_key.begins_with("s:") and not rem_c.has(pen_key):
						for st: Dictionary in PenDynamics.STYLES:
							if str(st.get("name", "")) == canon and (str(st.get("cat", "")) == cn or str(st.get("also", "")) == cn):
								has_cat = true
								break
					tag_items.append([cn, "check" if has_cat else "blank", cn])
				PopupSheet.open(get_parent_control(), btn.get_global_rect(), pal, tag_items, [], "", "Add to Tag").chosen.connect(func(picked_tag: String):
					if picked_tag == "+new":
						_ask_inline_name("New tag name", "", func(n: String): action.emit("pen_tag_new:%s|%s" % [pen_key, n]))
					elif picked_tag.begins_with("#") and bool(in_user_tag.get(picked_tag, false)):
						action.emit("pen_tag_remove:%s|%s" % [pen_key, picked_tag])
					else:
						action.emit("pen_tag_add:%s|%s" % [pen_key, picked_tag])
				)
			"remove_tag":
				action.emit("pen_tag_remove:%s|%s" % [pen_key, _cat])
			"revert_pen":
				action.emit("revert_pen:" + pen_key)
			"love":
				action.emit("love_pen:" + canon)
			"edit":
				action.emit("activate_pen:" + pen_key)
				go_to("quick")
	)


# Active brush summary card: name, description/modified state, Favorite star, and optional action.
func _pen_name(with_customize := false, with_revert := false) -> void:
	var card_v := _card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card_v.add_child(row)
	var text_box := VBoxContainer.new()
	text_box.add_theme_constant_override("separation", 1)
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text_box)
	var nm := Label.new()
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.clip_text = true
	nm.add_theme_font_size_override("font_size", 14)
	text_box.add_child(nm)
	var sub := Label.new()
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub.clip_text = true
	sub.add_theme_font_size_override("font_size", 11)
	sub.modulate.a = 0.65
	text_box.add_child(sub)
	var star := Button.new()
	star.focus_mode = Control.FOCUS_NONE
	star.custom_minimum_size = Vector2(36, 32)
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	star.tooltip_text = "Favorite"
	UiIcons.apply_button_icon(star, "star", 15.0)
	star.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	star.pressed.connect(func():
		if _last_style() >= 0:
			action.emit("love_pen:" + str(PenDynamics.STYLES[_last_style()]["name"]))
	)
	row.add_child(star)
	if with_customize:
		var cust := Button.new()
		cust.text = "Adjust"
		cust.focus_mode = Control.FOCUS_NONE
		cust.custom_minimum_size = Vector2(0, 32)
		cust.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cust.add_theme_font_size_override("font_size", 12)
		cust.pressed.connect(func(): go_to("quick"))
		mark.call(cust, false)
		row.add_child(cust)
	var rev: Button = null
	if with_revert:
		rev = Button.new()
		rev.text = "Revert"
		rev.focus_mode = Control.FOCUS_NONE
		rev.custom_minimum_size = Vector2(0, 30)
		rev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rev.add_theme_font_size_override("font_size", 12)
		rev.pressed.connect(func():
			_layer = -1
			restored.emit(_origin)
			_hist_timer.start()
		)
		mark.call(rev, false)
		row.add_child(rev)
	_sync_list.append(func():
		var i := _last_style()
		var mod := _any_change()
		if _origin_own != "":
			nm.text = _origin_name
			sub.text = "Custom pen · Modified" if mod else "Custom pen"
		elif i < 0:
			nm.text = "Custom mix"
			sub.text = "Unsaved brush settings"
		else:
			nm.text = _pen_display_name("s:" + str(PenDynamics.STYLES[i]["name"]), str(PenDynamics.STYLES[i]["name"]))
			sub.text = ("Modified · " if mod or _current_style() != i else "") + str(PenDynamics.STYLES[i]["tip"])
		sub.visible = sub.text != ""
		star.visible = i >= 0 and _origin_own == ""
		mark.call(star, i >= 0 and PenDynamics.STYLES[i]["name"] in loved_pens)
		if rev != null:
			rev.visible = mod
			rev.tooltip_text = "Undo all changes" if _origin_name == "" else "Back to %s" % _origin_name
	)


# The ready-made pen in use, also after some of its settings were changed.
func _last_style() -> int:
	var now := _current_style()
	if now >= 0:
		_style_was = now
	return _style_was


## Settings worth having at hand, the most telling ones first.
const QUICK := ["water", "stay", "nib_thin", "web", "web_amt", "web_ink", "hard", "felt", "pool", "sheen", "rail", "skip", "seep", "foil", "glitter", "threads", "pull", "swing", "flow", "fall", "whirl", "line", "spread", "model", "count", "gap", "size", "amount", "scatter", "tile_len", "hatch_gap", "sprout", "grow", "curl", "chaos", "relief", "knife", "marble", "gloss", "lip", "skin", "weave", "dab", "tear", "tooth", "melt", "wet", "bleed", "soft", "settle", "bloom", "cloud", "parch", "rough", "load", "lift", "streak",
	"side", "build", "grit_size", "thin", "pick", "blend", "paint", "drag", "spend", "keep", "dry", "glow", "feather", "blob", "drip", "wiggle", "edge", "paper", "shadow"]
const QUICK_MOST := 9


# ---- Which way the tip lies

# Widths that come from a nib without the pen drawing with a real edge: [stays, tilt, roll].
const NIB_WIDTHS := [5, 7, 8, 15, 19, 23, 29]    # ways to change the width that have a nib angle
const NIB_MODES := [PenDynamics.Mode.CALLIGRAPHY_NIB, PenDynamics.Mode.TILT_ROTATION_NIB, PenDynamics.Mode.BARREL_ROLL_NIB]
const TURNS := [[0, "", "Fixed", "Always the same angle"], [1, "", "Line", "Lies across the line"], [2, "", "Tilt", "Follows the way you hold the pen"], [3, "", "Roll", "Turn the pen between your fingers. For Apple Pencil Pro"]]


# What about this pen can be turned: "nib", "shape", "width" for a nib that only changes the width, or
# "flat" for a brush that lies across the line. "" for round tips.
func _tip_kind() -> String:
	var l := _look()
	var body := int(Brush.value(l, "body"))
	if body in [Brush.Body.STAMPS, Brush.Body.TIP]:
		return "shape"
	if not body in [Brush.Body.LINE, Brush.Body.WASH]:
		return ""
	if Brush.value(l, "nib") > 0.5:
		return "nib"
	if kind == "pen" and _layer < 0 and canvas.width_dynamics_mode in NIB_MODES and canvas.width_dynamics_strength > 0.05:
		return "width"
	return "flat" if BrushCursor._is_flat(l, canvas.brush_size if kind == "pen" else canvas.highlighter_size) else ""


func _turns_with() -> int:
	var l := _look()
	var steer := int(Brush.value(l, "steer"))
	match _tip_kind():
		"width": return [0, 2, 3][NIB_MODES.find(canvas.width_dynamics_mode)]
		"flat": return 1
		"shape":
			if steer < Brush.Steer.TILT:
				return 1 if Brush.value(l, "follow") > 0.5 else 0
	return {Brush.Steer.LINE: 1, Brush.Steer.TILT: 2, Brush.Steer.ROLL: 3}.get(steer, 0)


func _turn_tip_with(to: int) -> void:
	var steer: int = [Brush.Steer.NONE, Brush.Steer.LINE, Brush.Steer.TILT, Brush.Steer.ROLL][to]
	match _tip_kind():
		"width":
			_emit("width_dynamics_mode", NIB_MODES[[0, 0, 1, 2][to]])
		"shape":
			_set_look({"follow": 1 if to == 1 else 0, "steer": 0 if to < 2 else steer})
		"flat":
			if to != 1:
				_set_look({"nib": 1, "nib_thin": 0.16, "steer": steer})
		"nib":
			var was: Variant = _origin_look()
			if to == 1 and was is Dictionary and Brush.value(was, "nib") < 0.5:
				# A flat brush is one again.
				var l := _look().duplicate()
				for k: String in ["nib", "nib_thin", "nib_turn", "steer"]:
					l.erase(k)
				_put_look(l)
			else:
				_set_look({"steer": steer})


func _turn_rows(with_angle: bool, parent: Control = null) -> void:
	var host := parent if parent != null else _body
	var there := func() -> bool: return _tip_kind() != ""
	var row := _segment("Tip Turns With", TURNS, _turns_with, _turn_tip_with, host)
	(row.get_child(0) as Label).custom_minimum_size.x = 100
	for i in TURNS.size():
		(row.get_child(i + 1) as Control).tooltip_text = TURNS[i][3]
	# Across the line, a nib that only changes the width would be no nib.
	_sync_list.append(func(): (row.get_child(2) as Control).visible = _tip_kind() != "width")
	_when(row, there)
	_when(_hint(func() -> String: return ["The tip always lies at the angle below.", "", "The tip turns when you lean the pen another way.", "The tip turns when you turn the pen. Other pens use tilt."][_turns_with()], host), func() -> bool: return there.call() and _turns_with() != 1)
	if with_angle:
		var free := func() -> bool: return _turns_with() != 1
		_param("nib_turn", "Tip Angle", func() -> bool: return _tip_kind() == "nib" and free.call(), true, host)
		_param("turn", "Tip Angle", func() -> bool: return _tip_kind() == "shape", true, host)
		var na := _slider("Tip Angle", "nib_angle_deg", 0.0, 180.0, 5.0, func(v: float) -> String: return _trim(v, 1) + "°", host)
		_when(na, func() -> bool: return _tip_kind() == "width")
		_follows("pen_nib", na, host)


# The few settings that make this pen what it is, all in one place.
func _pen_quick() -> void:
	_layer = -1
	_pen_name(false, true)
	var basics := _card("Basics")
	_size_row(basics)
	var op := _slider("Opacity", "look:opacity", 0.02, 1.0, 0.02, Callable(), basics)
	_when(op, func() -> bool: return _can("opacity"))
	_follows("opacity", op, basics)
	_follows("pen_press", _slider("Pressure", "width_dynamics_strength", 0.0, 1.0, 0.05, Callable(), basics), basics)
	_follows("pen_smooth", _slider("Smoothing", "smoothing", 0.0, 1.0, 0.01, Callable(), basics), basics)
	var line_toggles := HBoxContainer.new()
	line_toggles.add_theme_constant_override("separation", 14)
	basics.add_child(line_toggles)
	for t: Array in [["Fill Inside", "pen_fill_enabled"], ["Dashed", "line_dashed"]]:
		_toggle(str(t[0]), str(t[1]), line_toggles).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fo := _slider("Fill Opacity", "fill_opacity", 0.05, 1.0, 0.05, Callable(), basics)
	_when(fo, func() -> bool: return canvas.pen_fill_enabled)
	_follows("pen_fill", fo, basics)
	_dash_sliders(basics)
	var angle_card := _card("Tip Angle")
	_turn_rows(true, angle_card)
	_when(angle_card.get_parent(), func() -> bool: return _tip_kind() != "")
	var chosen := [[], 0]
	var pick := func() -> void:
		# What a setting is turned down to must not make it disappear under the finger.
		var i := _last_style()
		var from: Dictionary = (PenDynamics.STYLES[i].get("pen_look", {}) as Dictionary) if i >= 0 and int((PenDynamics.STYLES[i].get("pen_look", {}) as Dictionary).get("body", 0)) == int(Brush.value(_look(), "body")) else {}
		var l := _look()
		chosen[0] = QUICK.filter(func(k: String) -> bool: return (l.has(k) or from.has(k)) and _can(k)).slice(0, QUICK_MOST)
	_sync_list.append(pick)
	var some := func() -> bool: return app_mode != "notes" and not (chosen[0] as Array).is_empty()
	var this_card := _card("This Pen")
	_when(this_card.get_parent(), some)
	for k: String in QUICK:
		_param(k, "", func() -> bool: return app_mode != "notes" and k in chosen[0], true, this_card)
	_hint(func() -> String: return "Turn off Simple Mode at the top for more." if simple else (("Changed settings have a dot. Double-tap one to reset it." if Tuning.slider_field > 0.5 else "Changed settings are highlighted. Double-tap a label or slider to reset.") if _any_change() else "Drag away from a slider for finer steps, or tap a number to type."))


# What the pen leaves behind.
func _pen_tip() -> void:
	_layer_note()
	_page_header("tip", true)
	var body := func() -> int: return int(Brush.value(_look(), "body"))
	var opts: Array = []
	for i in Brush.BODY_NAMES.size():
		opts.append([i, Brush.BODY_NAMES[i], Brush.BODY_HINTS[i]])
	var type_card := _card("Brush Type")
	_tiles(opts, body, func(i: int):
		if i == Brush.Body.WASH and not Brush.is_painted(_look().merged({"body": 0}, true)):
			# As such it would look like any line.
			_set_look({"wet": 0.6, "bleed": 0.25, "opacity": 0.6, "glaze": 1})
		if i == Brush.Body.TIP:
			# The usual gap for shapes would leave holes.
			_set_look({"gap": 0.12})
		_emit("look:body", i)
	, Callable(), func(i: int) -> Dictionary: return {"brush_size": 14.0 if i in [7, 11] else 9.0, "pen_look": {"body": i} if not (i in [8, 11]) else ({"body": i, "print": 3, "gap": 0.1, "turn_rand": 1.0} if i == 11 else {"body": i, "glaze": 1, "opacity": 0.6, "wet": 0.6, "bleed": 0.25})}, 4, 56.0, type_card)
	var is_body := func(b: int) -> Callable: return func() -> bool: return body.call() == b
	var shape_card := _card("Shape")
	var show_shape := func() -> bool: return body.call() == Brush.Body.STAMPS or (body.call() == Brush.Body.BRANCH and Brush.value(_look(), "tip") > 0.0)
	_when(shape_card.get_parent(), show_shape)
	_shape_tiles("shape", shape_card)
	var two := _segment("Second Shape", [[0, "", "Off"], [1, "", "In Turn"]], func() -> int: return int(Brush.value(_look(), "shape_b") > 0.0), func(v: int):
		_set_look({"shape_b": 0 if v == 0 else (int(Brush.value(_look(), "shape")) + 1) % 20 + 1})
	, shape_card)
	_when(two, is_body.call(Brush.Body.STAMPS))
	_when(_shape_tiles("shape_b", shape_card), func() -> bool: return body.call() == Brush.Body.STAMPS and Brush.value(_look(), "shape_b") > 0.0)
	var own := Button.new()
	own.text = "My Own Shape..."
	own.focus_mode = Control.FOCUS_NONE
	own.custom_minimum_size.y = 34
	own.tooltip_text = "Pick a drawing from the page"
	own.pressed.connect(func(): action.emit("take_shape"))
	shape_card.add_child(own)
	mark.call(own, false)
	_when(own, func() -> bool: return body.call() == Brush.Body.STAMPS and _layer < 0)
	var pat_card := _card("Pattern")
	_when(pat_card.get_parent(), is_body.call(Brush.Body.PATTERN))
	var tiles: Array = []
	for i in Brush.TILE_NAMES.size():
		tiles.append([i, Brush.TILE_NAMES[i], ""])
	_tiles(tiles, func() -> int: return int(Brush.value(_look(), "tile")), func(i: int): _emit("look:tile", i), Callable(),
		func(i: int) -> Dictionary: return {"brush_size": 10.0, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": i}}, 4, 54.0, pat_card)
	var tip_card := _card("Real Tip")
	_when(tip_card.get_parent(), is_body.call(Brush.Body.TIP))
	var prints: Array = []
	for i in Brush.TIP_NAMES.size():
		prints.append([i, Brush.TIP_NAMES[i], ""])
	var mine := Brush.Own.list("tip")
	for i in mine.size():
		prints.append([100 + i, mine[i][1], ""])
	_tiles(prints, func() -> int: return 100 + mine.find_custom(func(e: Array) -> bool: return e[0] == _look()["print_own"]) if _look().has("print_own") else int(Brush.value(_look(), "print")), func(i: int):
		var l := _look().duplicate()
		l.erase("print_own")
		l["print"] = i if i < 100 else 0
		if i >= 100:
			l["print_own"] = mine[i - 100][0]
		_put_look(l)
	, Callable(),
		func(i: int) -> Dictionary: return {"brush_size": 22.0, "width_dynamics_strength": 0.0, "pen_look": {"body": 11, "print_own": mine[i - 100][0], "gap": 1.1, "hard": 0.2, "follow": 0}} if i >= 100 else {"brush_size": 22.0, "width_dynamics_strength": 0.0, "pen_look": {"body": 11, "print": i, "gap": 1.1, "hard": 0.2, "follow": 0}}, 4, 56.0, tip_card)
	if kind == "pen":
		_own_row("tip", "print_own", tip_card)
	var web_card := _card("Connect With")
	_when(web_card.get_parent(), is_body.call(Brush.Body.SKETCH))
	var webs: Array = []
	for i in Brush.WEB_NAMES.size():
		webs.append([i, Brush.WEB_NAMES[i], ""])
	_tiles(webs, func() -> int: return int(Brush.value(_look(), "web_kind")), func(i: int): _emit("look:web_kind", i), Callable(),
		func(i: int) -> Dictionary: return {"brush_size": 2.2, "width_dynamics_strength": 0.0, "pen_look": {"body": 6, "web_kind": i, "web": 9.0, "web_amt": 0.6, "line": 0.5, "web_ink": 0.6, "opacity": 0.95}}, 3, 56.0, web_card)
	var mat_card := _card("Material")
	_when(mat_card.get_parent(), is_body.call(Brush.Body.WASH))
	var stuff: Array = []
	for i in Brush.CRAFT_NAMES.size():
		stuff.append([i, Brush.CRAFT_NAMES[i], ""])
	_tiles(stuff, func() -> int: return int(Brush.value(_look(), "craft")), func(i: int): _emit("look:craft", i), Callable(),
		func(i: int) -> Dictionary: return {"brush_size": 13.0, "width_dynamics_strength": 0.0, "ink_color2": "ffffff" if i < 10 else "475569", "pen_look": {"body": 8, "build": 1.0, "craft": i}}, 4, 56.0, mat_card)
	var end_card := _card("Ends & Orientation")
	var caps: Array = []
	for i in Brush.CAP_NAMES.size():
		caps.append([i, "", Brush.CAP_NAMES[i]])
	_when(_segment("Ends", caps, func() -> int: return int(Brush.value(_look(), "cap")), func(v: int): _emit("look:cap", v), end_card),
		func() -> bool: return body.call() in [Brush.Body.LINE, Brush.Body.OUTLINE])
	_turn_rows(false, end_card)
	_param("follow", "", func() -> bool: return body.call() == Brush.Body.BRANCH, true, end_card)
	_when(end_card.get_parent(), func() -> bool: return body.call() in [Brush.Body.LINE, Brush.Body.OUTLINE, Brush.Body.BRANCH] or _tip_kind() != "")
	_part_rows("tip")
	_foot_row([["Surprise Me", _random_look, "sparkles"], ["Plain Line", func(): _put_look({"wide": Brush.value(_look(), "wide")} if _layer >= 0 else {}), "rotate_ccw"]])


# Brings in pictures of one's own, and changes the name of the chosen one or takes it out.
func _own_row(what: String, key: String, parent: Control = null) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	(parent if parent != null else _body).add_child(row)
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


func _shape_tiles(key: String, parent: Control = null) -> GridContainer:
	var shift := 1 if key == "shape_b" else 0
	var shapes: Array = []
	for i in Brush.SHAPE_NAMES.size():
		if i != 20:
			shapes.append([i + shift, Brush.SHAPE_NAMES[i], ""])
	if _look().has("art") or not my_shape.is_empty():
		shapes.append([20 + shift, "My Shape", ""])
	return _tiles(shapes, func() -> int: return int(Brush.value(_look(), key)), func(i: int):
		_set_look({key: i, "art": my_shape} if i == 20 + shift and not _look().has("art") else {key: i})
	, Callable(), func(i: int) -> Dictionary: return {"brush_size": 9.0, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": i - shift, "gap": 1.5, "art": my_shape if my_shape != "" else str(_look().get("art", ""))}}, 5, 52.0, parent)


func _foot_row(list: Array, parent: Control = null) -> void:
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	(parent if parent != null else _body).add_child(foot)
	for e: Array in list:
		var b := Button.new()
		if e.size() > 2 and str(e[2]) != "":
			UiIcons.apply_centered(b, str(e[2]), 14.0, str(e[0]), 13)
		else:
			b.text = e[0]
			b.add_theme_font_size_override("font_size", UiIcons.body_text())
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 34 if not UiIcons.touch_ui() else 38
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(e[1])
		mark.call(b, false)
		foot.add_child(b)


# A page that is only made of settings.
func _params(page: String) -> void:
	_layer_note()
	_page_header(page, true)
	_part_rows(page)
	if page == "ink":
		_when(_hint(func() -> String: return "Choose the second color under Color."), func() -> bool: return _uses_color2())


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


const PAGE_MORE := {"grain": ["grit_kind", "grit_own", "paper_kind"], "tip": ["follow", "steer"]}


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


func _part_rows(page: String, only := -1, parent: Control = null) -> void:
	for g: Array in (PARTS[page] if only < 0 else [PARTS[page][only]]):
		var there := func() -> bool: return (g[1] as Array).any(func(k: String) -> bool: return _can(k))
		var target: Control = parent
		if target == null:
			var cv := _card(str(g[0]))
			_when(cv.get_parent(), there)
			target = cv
		elif g[0] != "":
			_when(_label(str(g[0]), target), there)
		for k: String in g[1]:
			_param(k, "", Callable(), true, target)


# Whether a setting means anything for the brush as it is.
func _can(k: String) -> bool:
	var l := _look()
	if k in Brush.OF_PEN:
		if _layer >= 0 or (kind == "highlighter" and not k in ["pen_size", "pen_smooth", "pen_dash", "pen_gap"]):
			return false
		match k:
			"pen_least": return canvas.use_pressure
			"pen_nib": return canvas.width_dynamics_mode in NIB_WIDTHS
			"pen_taper", "pen_taper_len": return canvas.stroke_taper_mode != 0
			"pen_fill": return canvas.pen_fill_enabled
			"pen_dash", "pen_gap": return canvas.line_dashed
		return true
	if k == "build" and Brush.value(l, "stay") > 0.0 and Brush.value(l, "glaze") > 0.5:
		return false
	if k in ["water", "stay", "split", "smear", "melt", "deepen"] and not Brush.is_painted(l):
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


func _param(k: String, title := "", there := Callable(), with_inputs := true, parent: Control = null) -> void:
	var p: Array = Brush.PARAMS[k]
	if title == "":
		title = p[0]
	if not there.is_valid():
		there = _can.bind(k)
	var row: Control
	if k == "cross":
		row = _segment(title, [[0, "", "Off"], [1, "", "1"], [2, "", "2"]], func() -> int: return int(Brush.value(_look(), k)), func(v: int): _emit("look:" + k, v), parent)
	elif k in ["follow", "flip", "paper_fix", "under", "snap", "stem", "glaze", "nib", "web_all"]:
		row = _switch(title, func() -> bool: return Brush.value(_look(), k) > 0.5, func(on: bool): _emit("look:" + k, int(on)), parent)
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
		elif float(p[1]) == 0.0 and float(p[2]) > 4.0:
			f = func(v: float) -> String: return "Off" if v < 0.0005 else _trim(v, 1)
		elif float(p[1]) == 0.0:
			f = func(v: float) -> String: return "Off" if v < 0.0005 else _pct(v)
		row = _slider(title, "look:" + k, p[1], p[2], p[3], f, parent)
	row.tooltip_text = p[5]
	var top_row: Control = row.get_meta("top_row", row)
	for c in top_row.get_children():
		if c is Label:
			c.mouse_filter = Control.MOUSE_FILTER_PASS
	_when(row, there)
	if with_inputs and not simple and row.has_meta("slider"):
		if k in Brush.DRIVEN:
			_inputs(k, title, row, there, parent)
		else:
			_no_inputs(row)


func _pen_grain() -> void:
	_layer_note()
	_page_header("grain", true)
	if kind == "pen":
		var gcard := _card("Paper Grain")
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
		, Callable(), func(i: int) -> Dictionary: return {"brush_size": 18.0, "width_dynamics_strength": 0.2, "pen_look": {"tooth": 1.0, "grit_own": mine[i - 100][0], "opacity": 0.9, "by": {"opacity": [["pressure", 0.8, 0.0]]}}} if i >= 100 else {"brush_size": 18.0, "width_dynamics_strength": 0.2, "pen_look": {"opacity": 0.75, "by": {"opacity": [["pressure", 0.8, 0.0]]}} if i < 0 else {"tooth": 1.0, "grit_kind": i, "opacity": 0.9, "by": {"opacity": [["pressure", 0.8, 0.0]]}}}, 3, 62.0, gcard)
		_own_row("paper", "grit_own", gcard)
		_part_rows("grain", 0, gcard)
	var ccard := _card("Cut-Outs")
	_when(ccard.get_parent(), func() -> bool: return _can("paper"))
	var opts: Array = [[-1, "None", ""]]
	for i in Brush.PAPER_NAMES.size():
		opts.append([i, Brush.PAPER_NAMES[i], ""])
	_tiles(opts, func() -> int: return -1 if Brush.value(_look(), "paper") <= 0.0 else int(Brush.value(_look(), "paper_kind")), func(i: int):
		_set_look({"paper": 0.0} if i < 0 else {"paper": maxf(0.6, Brush.value(_look(), "paper")), "paper_kind": i})
	, Callable(), func(i: int) -> Dictionary: return {"brush_size": 14.0, "width_dynamics_strength": 0.3, "pen_look": {} if i < 0 else {"paper": 0.75, "paper_kind": i, "paper_fix": 1, "opacity": 0.98}}, 3, 62.0, ccard)
	_part_rows("grain", 1, ccard)


# Banner showing which layer is active, with quick switcher pills to jump to any layer or main pen.
func _layer_note() -> void:
	if _layer < 0 or kind != "pen":
		return
	var acc := Color(pal.get("accent", Color.SKY_BLUE), 1.0)
	var pc := PanelContainer.new()
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.bg_color = Color(acc, 0.14)
	sb.border_color = Color(acc, 0.5)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(int(pal.get("card_radius", 10)))
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	pc.add_theme_stylebox_override("panel", sb)
	_body.add_child(pc)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	pc.add_child(h)
	var l := Label.new()
	l.text = "Editing Layer %d" % (_layer + 1)
	l.add_theme_font_size_override("font_size", 12)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var more: Array = (canvas.pen_look as Dictionary).get("more", [])
	for i in range(-1, more.size()):
		var b := Button.new()
		b.text = "Pen" if i < 0 else "L%d" % (i + 1)
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 26)
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func():
			_layer = i
			_build()
			refit()
		)
		mark.call(b, i == _layer)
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
	_page_header("layers")
	var whole: Dictionary = canvas.pen_look
	var more: Array = whole.get("more", [])
	var stack := _card("Stack")
	for i in range(-1, more.size()):
		var l: Dictionary = whole if i < 0 else more[i]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		stack.add_child(h)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 44
		b.clip_text = true
		var body_name := str(Brush.BODY_NAMES[int(l.get("body", 0))])
		var meta := body_name
		if i >= 0:
			var pct_txt := "%d%%" % roundi(Brush.value(l, "opacity") * 100.0)
			if l.has("off"):
				meta = "Hidden · %s" % body_name
			else:
				meta = "%s · %s%s" % [body_name, pct_txt, " · Below" if l.has("under") else ""]
		b.text = "%s   ·   %s" % ["Main Pen" if i < 0 else "Layer %d" % (i + 1), meta]
		b.modulate.a = 0.55 if i >= 0 and l.has("off") else 1.0
		b.pressed.connect(func():
			_layer = i
			_build()
			refit()
		)
		mark.call(b, i == _layer)
		h.add_child(b)
		if i < 0:
			continue
		var mk_act := func(ic: String, tip: String, cb: Callable, dis := false, dim := false):
			var x := Button.new()
			UiIcons.apply_button_icon(x, ic, 14.0)
			x.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			x.focus_mode = Control.FOCUS_NONE
			x.custom_minimum_size = Vector2(32, 44) if not UiIcons.touch_ui() else Vector2(36, 44)
			x.tooltip_text = tip
			x.disabled = dis
			x.modulate.a = 0.45 if dim else 1.0
			x.pressed.connect(cb)
			mark.call(x, false)
			h.add_child(x)
		mk_act.call("eye" if not l.has("off") else "eye_off", "Show or Hide", func(): _change_layers(func(m: Array):
			if l.has("off"):
				m[i].erase("off")
			else:
				m[i]["off"] = true
		), false, l.has("off"))
		if more.size() > 1:
			mk_act.call("arrow_up", "Move Up", func(): _change_layers(func(m: Array):
				var tmp = m[i]
				m[i] = m[i - 1]
				m[i - 1] = tmp
				if _layer == i:
					_layer = i - 1
				elif _layer == i - 1:
					_layer = i
			), i == 0)
			mk_act.call("arrow_down", "Move Down", func(): _change_layers(func(m: Array):
				var tmp = m[i]
				m[i] = m[i + 1]
				m[i + 1] = tmp
				if _layer == i:
					_layer = i + 1
				elif _layer == i + 1:
					_layer = i
			), i == more.size() - 1)
		mk_act.call("copy", "Duplicate", func(): _change_layers(func(m: Array): m.insert(i + 1, m[i].duplicate(true))))
		mk_act.call("trash", "Remove", func():
			_layer = -1
			_change_layers(func(m: Array): m.remove_at(i))
		)
	if _layer >= 0 and _layer < more.size():
		var sel_card := _card("Layer %d Settings" % (_layer + 1), "Tip, Edges, Ink, and Color pages now edit this layer.")
		var yes := func() -> bool: return true
		_param("wide", "", yes, true, sel_card)
		_param("opacity", "", yes, true, sel_card)
		_param("offset", "", yes, true, sel_card)
		_param("under", "", yes, true, sel_card)
		_foot_row([["Tip", go_to.bind("tip"), "brush_tip"], ["Edges", go_to.bind("edge"), "waves"], ["Ink", go_to.bind("ink"), "droplet"], ["Color", go_to.bind("color"), "color_swatch"]], sel_card)
	if more.size() < Brush.MOST_LAYERS:
		var add_card := _card("Add a Layer")
		var opts: Array = []
		for i in READY_LAYERS.size():
			opts.append([i, READY_LAYERS[i][0], ""])
		_tiles(opts, func() -> int: return -1, func(i: int):
			_layer = more.size()
			_change_layers(func(m: Array): m.append((READY_LAYERS[i][1] as Dictionary).duplicate(true)))
		, Callable(), func(i: int) -> Dictionary: return {"brush_size": 7.0, "width_dynamics_strength": 0.4, "pen_look": {"more": [READY_LAYERS[i][1]]}}, 3, 62.0, add_card)


func _change_layers(how: Callable) -> void:
	var whole: Dictionary = canvas.pen_look.duplicate()
	var more: Array = (whole.get("more", []) as Array).duplicate(true)
	how.call(more)
	whole["more"] = more
	changed.emit("pen_look", Brush.tidy(whole))
	_build()
	refit()


# The inputs that control a slider: pressure, speed and so on. Opened with the button at its end.
## What a setting is called.
func name_of(k: String) -> String:
	return str({"hue_rand": "Random Hue", "sat_rand": "Random Saturation", "val_rand": "Random Brightness", "hue_each": "Hue per Stroke", "sat_each": "Saturation per Stroke", "val_each": "Brightness per Stroke"}.get(k, Brush.PARAMS[k][0]))


# Lets a setting of the pen itself follow the inputs too.
func _follows(k: String, row: Control, parent: Control) -> void:
	if kind in ["pen", "highlighter"] and not _notes_simple() and not simple:
		_inputs(k, name_of(k), row, _can.bind(k), parent)


# Keeps a slider as wide as those that have a button at their end.
func _no_inputs(row: Control) -> void:
	if Tuning.slider_field > 0.5 or row.get_meta("top_row", row) != row or simple or not kind in ["pen", "highlighter"] or _notes_simple():
		return
	row.add_theme_constant_override("separation", 4)
	var gap := Control.new()
	gap.custom_minimum_size.x = _dyn_size().x
	row.add_child(gap)


func _dyn_size() -> Vector2:
	var all := Vector2(32, 32) if UiIcons.touch_ui() else Vector2(26, 28)
	if Tuning.slider_field > 0.5:
		all.y = minf(all.y, FineSlider.field_height(all.y))      # low fields stay low
	return all


# The button that shows what a setting follows. In a small window that opens below it.
func _inputs(k: String, title: String, row: Control, there: Callable, parent: Control = null) -> void:
	var top_row: Control = row.get_meta("top_row", row)
	top_row.add_theme_constant_override("separation", 4)
	_row_keys.append(k)
	var b := Button.new()
	UiIcons.apply_button_icon(b, "pen_dynamics", 14.0)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = _dyn_size()
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(b)
	var acc := Color(pal.get("accent", Color.SKY_BLUE), 1.0)
	b.draw.connect(func():
		if _open_by == k:
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			sb.draw_center = false
			sb.border_color = Color(pal.get("text", Color.WHITE), 0.75)
			sb.set_border_width_all(2)
			sb.set_corner_radius_all(int(pal.get("btn_radius", 6)))
			b.draw_style_box(sb, Rect2(Vector2.ZERO, b.size)))
	var columns := _in_columns(_window().x) if _can_resize() else false
	var wrap: PanelContainer = null
	if not columns:
		wrap = PanelContainer.new()
		var wsb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		wsb.bg_color = Color(acc, 0.06)
		wsb.border_color = Color(acc, 0.6)
		wsb.border_width_left = 2
		wsb.set_content_margin_all(8)
		wsb.set_corner_radius_all(UiIcons.soft(6))
		wrap.add_theme_stylebox_override("panel", wsb)
		wrap.visible = false
		(parent if parent != null else _body).add_child(wrap)
	UiIcons.tap_or_hold(b, func():
		_open_by = "" if _open_by == k and not columns else k
		sync()
		refit()
	, func(_was: bool): _all_inputs(k), func() -> bool: return (_look().get("by", {}) as Dictionary).has(k))
	if columns and row.has_meta("slider"):
		# Whoever changes a setting wants to see what it follows.
		(row.get_meta("slider") as FineSlider).drag_started.connect(func():
			if _open_by != k:
				_open_by = k
				sync.call_deferred()
		)
	_sync_list.append(func():
		var now: Array = (_look().get("by", {}) as Dictionary).get(k, [])
		mark.call(b, not now.is_empty())
		b.queue_redraw()
		if now.is_empty():
			b.tooltip_text = "Let the pen control " + title + (". Hold to switch back on" if (_look().get("idle", {}) as Dictionary).has(k) else "")
		else:
			b.tooltip_text = "Hold to switch off. Follows: " + ", ".join(PackedStringArray(now.map(func(e: Array) -> String: return "%s (%s)" % [Brush.INPUTS[e[0]][0], _signed(float(e[1]))])))
		if wrap == null:
			return
		var on: bool = _open_by == k and there.call()
		if on and wrap.get_child_count() == 0:
			var pane := LinkPane.new()
			pane.setup(self, false)
			wrap.add_child(pane)
		if wrap.visible != on:
			wrap.visible = on
			refit.call_deferred()
		if on:
			(wrap.get_child(0) as LinkPane).show_for(k)
	)


# Switches off everything a setting follows, and the next time on again. Strengths and curves stay.
func _all_inputs(k: String) -> void:
	var by: Dictionary = (_look().get("by", {}) as Dictionary).duplicate()
	var idle: Dictionary = (_look().get("idle", {}) as Dictionary).duplicate()
	if by.has(k):
		var rest: Array = (idle.get(k, []) as Array).filter(func(e: Array) -> bool: return not (by[k] as Array).any(func(x: Array) -> bool: return x[0] == e[0]))
		# Those that were on stand first, so they are the ones that come back.
		idle[k] = (by[k] as Array).map(func(e: Array) -> Array: return _marked(e, true)) + rest.map(func(e: Array) -> Array: return _marked(e, false))
		by.erase(k)
	elif idle.has(k):
		var all: Array = idle[k]
		var back := all.filter(func(e: Array) -> bool: return e.size() > 4 and e[4])
		if back.is_empty():
			back = all
		by[k] = back.map(func(e: Array) -> Array: return _marked(e, false))
		var left := all.filter(func(e: Array) -> bool: return not back.has(e))
		idle[k] = left
		if left.is_empty():
			idle.erase(k)
	else:
		return
	_set_look({"by": by, "idle": idle})
	sync()


# A link with a note whether it was on when everything was switched off.
func _marked(e: Array, on: bool) -> Array:
	var out: Array = e.slice(0, 4).duplicate(true)
	if on:
		if out.size() < 4:
			out.append([])
		out.append(true)
	elif out.size() > 3 and (not out[3] is Array or (out[3] as Array).is_empty()):
		out.resize(3)
	return out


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


# Everything that belongs on the page of links, apart from the values.
func _links_key() -> Array:
	var by: Dictionary = _look().get("by", {})
	var out := []
	for k: String in by:
		out.append([k, (by[k] as Array).map(func(e: Array) -> String: return e[0])])
	return out


# Every setting that follows something, and all that could.
func _pen_inputs() -> void:
	_layer_note()
	_page_header("inputs")
	var used: Array = []
	for which in ["by", "idle"]:
		for k: String in _look().get(which, {}):
			if not used.has(k) and _can(k):
				used.append(k)
	var card := _card("Follows the Pen")
	if used.is_empty():
		_hint(func() -> String: return "Nothing yet. Pick a setting below.", card)
	for k: String in used:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.custom_minimum_size.y = 34
		card.add_child(row)
		var l := Label.new()
		l.text = name_of(k)
		l.custom_minimum_size.x = 114
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(l)
		var what := Label.new()
		what.add_theme_font_size_override("font_size", 12)
		what.modulate.a = 0.65
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.clip_text = true
		what.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(what)
		_sync_list.append(func():
			var now: Array = (_look().get("by", {}) as Dictionary).get(k, [])
			what.text = "Off" if now.is_empty() else ", ".join(PackedStringArray(now.map(func(e: Array) -> String: return "%s %s" % [Brush.INPUTS[e[0]][0], _signed(float(e[1]))])))
		)
		row.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and Rect2(Vector2.ZERO, row.size).has_point(ev.position):
				_open_by = "" if _open_by == k and not _side_pane.visible else k
				sync()
				refit()
		)
		_inputs(k, name_of(k), row, _can.bind(k), card)
	var add_card := _card("Add")
	var seen := used.duplicate()
	var pages: Array = [["Pen", Brush.OF_PEN + ["opacity"]]]
	for t: Array in TABS["pen"]:
		var ks: Array = []
		for g: Array in PARTS.get(t[0], []):
			ks.append_array(g[1])
		if t[0] == "color":
			ks = PAGE_LOOK["color"]
		pages.append([t[1], ks])
	for pg: Array in pages:
		var free: Array = (pg[1] as Array).filter(func(k: String) -> bool: return k in Brush.DRIVEN and not seen.has(k) and _can(k))
		if free.is_empty():
			continue
		seen.append_array(free)
		_label(pg[0], add_card)
		var chips := HFlowContainer.new()
		chips.add_theme_constant_override("h_separation", 4)
		chips.add_theme_constant_override("v_separation", 4)
		add_card.add_child(chips)
		for k: String in free:
			chips.add_child(_chip(name_of(k), func():
				_open_by = k
				LinkPane.last[k] = "pressure"
				_make_visible(k)
				var by: Dictionary = (_look().get("by", {}) as Dictionary).duplicate()
				by[k] = [["pressure", 0.8, 0.0]]
				_set_look({"by": by})
				_build()
				refit()
				_scroll.scroll_vertical = 0
			, false))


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


## A slider that isn't part of a page. Gives back what has to be called to show the value anew.
# The list of pages gets wider with larger text and icons.
func _side_w() -> float:
	# The longest name with its icon, dot and count.
	var name := get_theme_font("font", "Button").get_string_size("Pen Control", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(UiIcons.body_text() * Tuning.ui_text)).x
	return maxf(SIDE, ceilf(name + 14.0 * Tuning.ui_icon + 66.0))


func small_slider(box: Control, text: String, now: Callable, put: Callable, fmt: Callable, lo := -1.0, hi := 1.0, step := 0.05, wide := 104.0, usual := NAN) -> Callable:
	var row: HBoxContainer = box if box is HBoxContainer else HBoxContainer.new()
	if row != box:
		row.add_theme_constant_override("separation", 6)
		box.add_child(row)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", UiIcons.body_text())
	l.modulate.a = 0.85
	l.custom_minimum_size.x = wide * maxf(1.0, Tuning.ui_text)
	if wide > 70.0:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(l)
	var s := FineSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = _steps(step)[1]
	s.coarse = _steps(step)[0]
	s.set_meta("nudge", s.coarse)
	s.accent = Color(pal.get("accent", Color.SKY_BLUE), 1.0)
	s.tint = pal.get("text", Color.WHITE)
	s.bipolar = (lo < 0.0 and hi > 0.0)
	s.own_colors = true
	s.text_of = fmt
	s.value = now.call()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(70, 30)
	row.add_child(s)
	var val := _value_label(row, s, true)
	s.with(l, val)
	if not is_nan(usual):
		s.home(usual)
		row.add_child(s.back_button())
	val.text = fmt.call(s.value)
	s.value_changed.connect(func(v: float):
		val.text = fmt.call(v)
		if not _syncing:
			put.call(v)
	)
	return func():
		if is_instance_valid(s):
			var v: float = now.call()
			if v != s.value:
				s.set_value_no_signal(v)
				s.queue_redraw()
				val.text = fmt.call(v)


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
	_page_header("width")
	var pcard := _card("Pressure & Width")
	_toggle("Pen Pressure", "use_pressure", pcard)
	_follows("pen_press", _slider("Amount", "width_dynamics_strength", 0.0, 1.0, 0.05, Callable(), pcard), pcard)
	var minr := _slider("Min Width", "min_pressure_scale", 0.05, 0.9, 0.05, Callable(), pcard)
	_when(minr, func() -> bool: return canvas.use_pressure)
	_follows("pen_least", minr, pcard)
	_follows("pen_react", _slider("Response", "width_response", 0.0, 1.0, 0.05, func(v: float) -> String: return "Lazy" if v < 0.3 else ("Instant" if v > 0.75 else "Normal"), pcard), pcard)
	var own := func() -> bool: return canvas.width_dynamics_mode == PenDynamics.Mode.OWN_MIX
	for k: String in PenDynamics.MIX:
		var row := _slider(PenDynamics.MIX[k][0], "mix:" + k, -1.0, 1.0, 0.05, func(v: float) -> String: return "Off" if absf(v) < 0.0005 else _signed(v), pcard)
		row.tooltip_text = PenDynamics.MIX[k][1]
		_no_inputs(row)
		_when(row, own)
	_when(_hint(func() -> String: return "Right makes it thicker, left thinner.", pcard), own)
	var nib := _slider("Nib Angle", "nib_angle_deg", 0.0, 180.0, 5.0, func(v: float) -> String: return _trim(v, 1) + "°", pcard)
	_when(nib, func() -> bool: return canvas.width_dynamics_mode in NIB_WIDTHS)
	_follows("pen_nib", nib, pcard)
	for g: Array in PenDynamics.MODE_GROUPS:
		if app_mode == "notes" and not (str(g[0]) in ["Everyday", "Calligraphy"] or (str(g[0]) == "Your Own" and canvas.width_dynamics_mode == PenDynamics.Mode.OWN_MIX)):
			continue
		var mcard := _card(str(g[0]))
		var opts: Array = []
		for m: int in g[1]:
			opts.append([m, PenDynamics.MODE_SHORT[m], PenDynamics.MODE_DESCS[m]])
		_tiles(opts, func() -> int: return canvas.width_dynamics_mode, func(m: int): _emit("width_dynamics_mode", m), Callable(),
			func(m: int) -> Dictionary: return {"width_dynamics_mode": m, "width_mix": {"pressure": 0.5, "nib": 0.7}}, 3, 54.0, mcard)
	var ccard := _card("Pressure Curve")
	_when(ccard.get_parent(), func() -> bool: return canvas.use_pressure)
	var copts: Array = []
	for i in PenDynamics.PRESSURE_CURVE_NAMES.size():
		copts.append([i, PenDynamics.CURVE_SHORT[i], PenDynamics.PRESSURE_CURVE_DESCS[i]])
	var col := canvas._safe_color(canvas.color_index)
	_tiles(copts, func() -> int: return canvas.pressure_curve_mode, func(i: int): _emit("pressure_curve_mode", i), func(ci: Control, r: Rect2, i: int):
		var pts := PackedVector2Array()
		var box := Rect2(r.get_center().x - 26.0, r.position.y + 1.0, 52.0, r.size.y - 2.0)
		for k in 33:
			var x := k / 32.0
			pts.append(Vector2(box.position.x + box.size.x * x, box.end.y - box.size.y * PenDynamics.shape_pressure(maxf(x, 0.001), i)))
		ci.draw_line(Vector2(box.position.x, box.end.y), box.end, Color(0.5, 0.52, 0.56, 0.5), 1.0)
		ci.draw_line(box.position, Vector2(box.position.x, box.end.y), Color(0.5, 0.52, 0.56, 0.5), 1.0)
		ci.draw_polyline(pts, InkCanvas.dark_adapt_color(col) if dark else col, 2.0, true)
	, Callable(), 3, 54.0, ccard)
	var edit := Button.new()
	edit.text = "Edit This Curve"
	edit.focus_mode = Control.FOCUS_NONE
	edit.custom_minimum_size.y = 34
	edit.pressed.connect(func():
		var pts := []
		for i in 7:
			pts.append([i / 6.0, PenDynamics.shape_pressure(maxf(i / 6.0, 0.001), canvas.pressure_curve_mode)])
		_emit("pressure_points", pts)
		_emit("pressure_curve_mode", PenDynamics.PressureCurve.CUSTOM)
	)
	mark.call(edit, false)
	ccard.add_child(edit)
	_when(edit, func() -> bool: return canvas.use_pressure and canvas.pressure_curve_mode != PenDynamics.PressureCurve.CUSTOM)
	_when(_curve_editor(ccard), func() -> bool: return canvas.use_pressure and canvas.pressure_curve_mode == PenDynamics.PressureCurve.CUSTOM)
	_hint(func() -> String: return PenDynamics.get_pressure_curve_description(canvas.pressure_curve_mode), ccard)


func _curve_editor(parent: Control = null) -> Control:
	var c := _curve(parent if parent != null else _body, func() -> Array: return PenDynamics.own_points, func(pts: Array): _emit("pressure_points", pts), "pressure", "Width")
	_sync_list.append(c.refresh)
	return c


func _pen_tips() -> void:
	_page_header("tips")
	var tcard := _card("Taper Tuning")
	_when(tcard.get_parent(), func() -> bool: return canvas.stroke_taper_mode != 0)
	_follows("pen_taper", _slider("Amount", "stroke_taper_strength", 0.0, 1.0, 0.05, Callable(), tcard), tcard)
	_follows("pen_taper_len", _slider("Length", "stroke_taper_length", 0.3, 3.0, 0.1, _x, tcard), tcard)
	var scard := _card("Taper Style")
	var opts: Array = []
	for i in PenDynamics.TAPER_MODE_NAMES.size():
		opts.append([i, PenDynamics.TAPER_SHORT[i], PenDynamics.TAPER_MODE_DESCS[i]])
	_tiles(opts, func() -> int: return canvas.stroke_taper_mode, func(m: int): _emit("stroke_taper_mode", m), Callable(), func(m: int) -> Dictionary:
		return {"width_dynamics_strength": 0.0, "stroke_taper_mode": m, "stroke_taper_length": 0.6}, 3, 54.0, scard)
	_hint(func() -> String: return PenDynamics.get_taper_description(canvas.stroke_taper_mode), scard)


func _pen_color() -> void:
	_layer_note()
	_page_header("color")
	var on_layer := _layer >= 0
	var notes_only := app_mode == "notes"
	if notes_only or (_aim == "g" and simple):
		_aim = "1"
	if not notes_only:
		var target_seg := _segment("", [["1", "", "Layer" if on_layer else "Pen Color"], ["2", "", "Second Color"]] + ([] if simple else [["g", "", "Gradient"]]), func() -> String: return _aim, func(v: String):
			_aim = v
			_build()
			refit()
		)
		# Live color swatch indicators next to Pen Color and Second Color buttons.
		var make_dot := func(btn: Button, color_of: Callable):
			var dot := Control.new()
			dot.custom_minimum_size = Vector2(12, 12)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.anchor_top = 0.5
			dot.anchor_bottom = 0.5
			dot.offset_left = 8
			dot.offset_right = 20
			dot.offset_top = -6
			dot.offset_bottom = 6
			dot.draw.connect(func():
				var col: Color = color_of.call()
				dot.draw_circle(Vector2(6, 6), 5.5, Color(pal.get("text", Color.WHITE), 0.3), true, -1.0, true)
				dot.draw_circle(Vector2(6, 6), 4.5, col, true, -1.0, true)
			)
			btn.add_child(dot)
			_sync_list.append(dot.queue_redraw)
		if target_seg.get_child_count() >= 2:
			make_dot.call(target_seg.get_child(0) as Button, func() -> Color:
				if on_layer and str(_look().get("ink", "")).length() > 2:
					return Color.html(_look()["ink"])
				return _pen_ink()
			)
			make_dot.call(target_seg.get_child(1) as Button, _second_ink)
	var bcard := _card()
	var bar: GradientBar = null
	var board_on := func() -> bool: return true
	if _aim == "1" and on_layer:
		var src := func() -> String:
			var ink := str(_look().get("ink", ""))
			return ink if ink in ["", "2"] else "own"
		_segment("Color", [["", "", "Of the Pen"], ["2", "", "Second"], ["own", "", "Own"]], src, func(v: String): _set_look({"ink": v if v != "own" else _pen_ink().to_html(false)}), bcard)
		board_on = func() -> bool: return src.call() == "own"
	elif _aim == "2":
		var which := func() -> String: return canvas.ink_color2 if canvas.ink_color2 in ["light", "dark"] else "color"
		_segment("", [["light", "", "Lighter"], ["dark", "", "Darker"], ["color", "", "Own Color"]], which, func(v: String): _emit("ink_color2", v if v != "color" else _second_ink().to_html(false)), bcard)
		board_on = func() -> bool: return which.call() == "color"
	elif _aim == "g":
		var on := func() -> bool: return _look().has("grad")
		_switch("Gradient", on, func(v: bool):
			if v:
				_gradient(GradientBar.READY[0][1])
			else:
				var l := _look().duplicate()
				l.erase("grad")
				_put_look(l)
		, bcard)
		bar = GradientBar.new()
		bar.setup(pal)
		bcard.add_child(bar)
		bar.changed.connect(_gradient)
		bar.selected.connect(func(_i: int): sync())
		_sync_list.append(func(): bar.show_grad(_look().get("grad", GradientBar.READY[0][1]), _pen_ink(), _second_ink()))
		var tools := HBoxContainer.new()
		tools.add_theme_constant_override("separation", 5)
		bcard.add_child(tools)
		for e: Array in [["Turn Around", func(): bar.flip()], ["Pen Color", func(): bar.set_selected_color("1")], ["Second Color", func(): bar.set_selected_color("2")], ["Remove", func(): bar.remove()]]:
			var b := Button.new()
			b.text = e[0]
			b.focus_mode = Control.FOCUS_NONE
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size.y = 30
			b.add_theme_font_size_override("font_size", 11)
			b.pressed.connect(e[1])
			mark.call(b, false)
			tools.add_child(b)
			if e[0] != "Turn Around":
				_sync_list.append(func(): b.disabled = bar.at < 0)
		_hint(func() -> String: return "Tap the bar to add a color, then choose it below." if bar.at < 0 else "This color is selected. Choose another one below.", bcard)
		board_on = func() -> bool: return bar.at >= 0
	var board := ColorBoard.new()
	board.setup(pal, 136.0 if _cw > 400.0 else 120.0)
	bcard.add_child(board)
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
	if notes_only:
		return
	if simple:
		_effects()
		return
	var dyn_c := _card("Color Mix")
	for k in ["tint", "across", "marble", "mix"]:
		_param(k, "", Callable(), true, dyn_c)
	_when(dyn_c.get_parent(), func() -> bool: return ["tint", "across", "marble", "mix"].any(_can))
	var jitter_c := _card("Color Jitter")
	_segment("", [[0, "", "Per Dab"], [1, "", "Per Stroke"]], func() -> int: return _color_jitter_tab, func(v: int):
		_color_jitter_tab = v
		_build()
		refit()
	, jitter_c)
	if _color_jitter_tab == 0:
		for k in ["hue_rand", "sat_rand", "val_rand"]:
			_param(k, "", Callable(), true, jitter_c)
	else:
		for k in ["hue_each", "sat_each", "val_each"]:
			_param(k, "", Callable(), true, jitter_c)
	if not on_layer:
		_effects()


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
	var ec := _card("Quick Effects")
	var on := func() -> bool: return canvas.ink_effect != 0
	_when(_slider("Amount", "ink_strength", 0.05, 1.0, 0.05, Callable(), ec), on)
	_when(_slider("Length", "ink_length", 60.0, 1200.0, 20.0, _int, ec), func() -> bool: return canvas.ink_effect in [3, 4, 5, 8])
	var opts: Array = []
	for i in PenDynamics.INK_NAMES.size():
		opts.append([i, PenDynamics.INK_NAMES[i], PenDynamics.INK_DESCS[i]])
	_tiles(opts, func() -> int: return canvas.ink_effect, func(m: int): _emit("ink_effect", m), Callable(), func(m: int) -> Dictionary:
		return {"brush_size": 5.0, "width_dynamics_strength": 0.4, "ink_effect": m, "ink_strength": 1.0, "ink_color2": canvas.ink_color2}, 4, 52.0, ec)


func _pen_line() -> void:
	_page_header("line")
	var sc := _card("Stroke Smoothing")
	_follows("pen_smooth", _slider("Smoothing", "smoothing", 0.0, 1.0, 0.01, Callable(), sc), sc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	sc.add_child(row)
	var l := Label.new()
	l.text = "Method"
	l.custom_minimum_size.x = 92
	row.add_child(l)
	var opt := OptionButton.new()
	opt.focus_mode = Control.FOCUS_NONE
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.custom_minimum_size.y = 34
	opt.fit_to_longest_item = false
	opt.clip_text = true
	for n in StrokeSmoother.ALGO_NAMES:
		opt.add_item(n)
	opt.item_selected.connect(func(i: int): _emit("smoothing_algorithm", i))
	row.add_child(opt)
	_sync_list.append(func(): opt.select(clampi(canvas.smoothing_algorithm, 0, opt.item_count - 1)))
	_hint(func() -> String: return StrokeSmoother.get_description(canvas.smoothing_algorithm), sc)
	_catch_up(sc)
	var snap_c := _card("Shape Snapping")
	_toggle("Hold to Snap to Shape", "hold_shape_enabled", snap_c)
	_when(_slider("Hold Time", "hold_shape_delay", 0.15, 1.2, 0.05, func(v: float) -> String: return "%.2fs" % v, snap_c), func() -> bool: return canvas.hold_shape_enabled)


# Smoothing trails behind the pen; this is how much of the gap is closed at the end.
func _catch_up(parent: Control = null) -> void:
	var on := func() -> bool: return canvas.smoothing > 0.01 and not (canvas.smoothing_algorithm in [2, 12]) and not (canvas.smoothing_algorithm in [5, 9, 10, 14, 15, 16])
	var cu := _slider("Catch-Up", "end_catchup_strength", 0.0, 1.0, 0.05, func(v: float) -> String: return "Off" if v < 0.0005 else _pct(v), parent)
	_when(cu, on)
	_no_inputs(cu)
	_when(_hint(func() -> String: return "How far the line catches up when you lift the pen", parent), on)
	_no_inputs(_slider("Clean-Up", "line_cleanup", 0.0, 1.0, 0.05, func(v: float) -> String: return "Off" if v < 0.0005 else _pct(v), parent))
	_hint(func() -> String: return "Evens out small wobbles as you write" if canvas.smoothing > 0.01 else "Evens out the width. Turn on Smoothing to even out the line too.", parent)


func _dashes(_for_kind: String) -> void:
	_toggle("Dashed", "line_dashed")
	_dash_sliders()


func _dash_sliders(parent: Control = null) -> void:
	var on := func() -> bool: return canvas.line_dashed
	for e: Array in [["Dash Length", "dash_length_scale", "pen_dash"], ["Gap", "dash_gap_scale", "pen_gap"]]:
		var row := _slider(e[0], e[1], 0.4, 3.0, 0.1, _x, parent)
		_when(row, on)
		_follows(e[2], row, parent)


func _notes_pen() -> void:
	var style_card := _card()
	var tag_keys: Array = notes_tag_pens.duplicate()
	if tag_keys.is_empty():
		for entry: Array in NOTES_PENS:
			tag_keys.append("s:" + str(entry[0]))

	if _notes_swap_idx == -1:
		var hdr := HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 4)
		style_card.add_child(hdr)
		var hdr_lbl := Label.new()
		hdr_lbl.text = "Pen Style"
		hdr_lbl.add_theme_font_size_override("font_size", 12)
		hdr_lbl.modulate.a = 0.62
		hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hdr.add_child(hdr_lbl)
		var add_btn := Button.new()
		UiIcons.apply_button_icon(add_btn, "plus", 14.0)
		add_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_btn.focus_mode = Control.FOCUS_NONE
		add_btn.custom_minimum_size = Vector2(32, 30) if UiIcons.touch_ui() else Vector2(28, 26)
		add_btn.tooltip_text = "Add pen to Note Taking tag"
		add_btn.pressed.connect(func():
			_notes_swap_idx = -2
			_notes_swap_query = ""
			_build()
			refit()
		)
		if mark.is_valid():
			mark.call(add_btn, false)
		hdr.add_child(add_btn)

		var opts: Array = []
		var preset_by_key := {}
		var slot_by_key := {}
		for slot_i in tag_keys.size():
			var key := str(tag_keys[slot_i])
			if key.begins_with("s:"):
				var sname := key.substr(2)
				for i in PenDynamics.STYLES.size():
					var st: Dictionary = PenDynamics.STYLES[i]
					if str(st.get("name", "")) == sname:
						var dname := _pen_display_name(key, sname)
						opts.append([key, dname, str(st.get("tip", "")) + " · Tap again or hold for options"])
						preset_by_key[key] = _effective_style(key, st)
						slot_by_key[key] = slot_i
						break
			elif key.begins_with("o:"):
				var pid := key.substr(2)
				for p: Array in own_pens:
					if str(p[0]) == pid:
						opts.append([key, str(p[1]), "Saved pen · Tap again or hold for options"])
						preset_by_key[key] = p[2]
						slot_by_key[key] = slot_i
						break
		_tiles(opts, _active_pen_key_now, func(k: String):
			action.emit("activate_pen:" + k)
		, Callable(), func(k: String) -> Dictionary: return preset_by_key.get(k, {}), 3, 74.0, style_card, false, func(k: String, btn: Button):
			_open_notes_pen_menu(k, int(slot_by_key.get(k, -1)), btn)
		)
		var swap_hint := Label.new()
		swap_hint.text = "Tap again or hold a pen for options"
		swap_hint.add_theme_font_size_override("font_size", 11)
		swap_hint.modulate.a = 0.52
		style_card.add_child(swap_hint)
	else:
		var is_add := (_notes_swap_idx == -2)
		var cur_name := ""
		if not is_add and _notes_swap_idx >= 0 and _notes_swap_idx < tag_keys.size():
			var ck := str(tag_keys[_notes_swap_idx])
			cur_name = _pen_display_name(ck, ck.substr(2) if ck.begins_with("s:") else "Pen")
		var phdr := HBoxContainer.new()
		phdr.add_theme_constant_override("separation", 4)
		style_card.add_child(phdr)
		var plbl := Label.new()
		plbl.text = "Add Pen" if is_add else ("Replace %s" % cur_name)
		plbl.add_theme_font_size_override("font_size", 12)
		plbl.modulate.a = 0.78
		plbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		plbl.clip_text = true
		plbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		phdr.add_child(plbl)
		if not is_add and tag_keys.size() > 1:
			var rem_idx := _notes_swap_idx
			var rem_btn := Button.new()
			rem_btn.text = "Remove"
			rem_btn.focus_mode = Control.FOCUS_NONE
			rem_btn.custom_minimum_size = Vector2(0, 26)
			rem_btn.add_theme_font_size_override("font_size", 11)
			rem_btn.pressed.connect(func():
				_notes_swap_idx = -1
				action.emit("notes_tag_remove:" + str(rem_idx))
			)
			mark.call(rem_btn, false)
			phdr.add_child(rem_btn)
		var cancel_btn := Button.new()
		cancel_btn.text = "Cancel"
		cancel_btn.focus_mode = Control.FOCUS_NONE
		cancel_btn.custom_minimum_size = Vector2(0, 26)
		cancel_btn.add_theme_font_size_override("font_size", 11)
		cancel_btn.pressed.connect(func():
			_notes_swap_idx = -1
			_notes_swap_query = ""
			_build()
			refit()
		)
		mark.call(cancel_btn, false)
		phdr.add_child(cancel_btn)

		var search := LineEdit.new()
		search.placeholder_text = "Search pens..."
		search.clear_button_enabled = true
		search.text = _notes_swap_query
		search.custom_minimum_size.y = 32
		style_card.add_child(search)

		var chips := HFlowContainer.new()
		chips.add_theme_constant_override("h_separation", 4)
		chips.add_theme_constant_override("v_separation", 4)
		style_card.add_child(chips)

		var results_scroll := ScrollContainer.new()
		results_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		results_scroll.custom_minimum_size.y = 200
		results_scroll.set_meta("no_scroll", true)
		style_card.add_child(results_scroll)
		TouchScroll.attach(results_scroll)
		var results_box := VBoxContainer.new()
		results_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		results_box.add_theme_constant_override("separation", 4)
		results_scroll.add_child(results_box)

		var swap_slot := _notes_swap_idx
		var cand_sync := [Callable()]
		_sync_list.append(func():
			if (cand_sync[0] as Callable).is_valid():
				(cand_sync[0] as Callable).call()
		)
		var fill_candidates := func():
			cand_sync[0] = Callable()
			for ch in results_box.get_children():
				results_box.remove_child(ch)
				ch.queue_free()
			var q := _notes_swap_query.strip_edges().to_lower()
			chips.visible = (q == "")
			var c_opts: Array = []
			var c_presets := {}
			var cur_key := str(tag_keys[swap_slot]) if not is_add and swap_slot >= 0 and swap_slot < tag_keys.size() else ""
			if q != "" or _notes_swap_cat == "Mine":
				for p: Array in own_pens:
					var pn := str(p[1])
					if q != "" and not (q in pn.to_lower()):
						continue
					var ok := "o:" + str(p[0])
					c_opts.append([ok, pn, "Saved pen"])
					c_presets[ok] = p[2]
			if _notes_swap_cat != "Mine" or q != "":
				for st: Dictionary in PenDynamics.STYLES:
					var sn := str(st.get("name", ""))
					var sc := str(st.get("cat", ""))
					var sa := str(st.get("also", ""))
					if q != "":
						if not (q in sn.to_lower() or q in sc.to_lower() or q in str(st.get("tip", "")).to_lower()):
							continue
					elif _notes_swap_cat != "All" and sc != _notes_swap_cat and sa != _notes_swap_cat:
						continue
					var sk := "s:" + sn
					c_opts.append([sk, sn, str(st.get("tip", ""))])
					c_presets[sk] = st
			if c_opts.is_empty():
				var nl := Label.new()
				nl.text = "No matching pens."
				nl.add_theme_font_size_override("font_size", 12)
				nl.modulate.a = 0.6
				results_box.add_child(nl)
				return
			_tiles(c_opts, func() -> String: return cur_key, func(picked_key: String):
				_notes_swap_idx = -1
				_notes_swap_query = ""
				if is_add:
					action.emit("notes_tag_add:" + picked_key)
				else:
					action.emit("notes_tag_replace:%d|%s" % [swap_slot, picked_key])
			, Callable(), func(k: String) -> Dictionary: return c_presets.get(k, {}), 3, 60.0, results_box, false)
			var popped: Callable = _sync_list.pop_back()
			cand_sync[0] = popped
			if popped.is_valid():
				popped.call()

		var chip_btns: Array = []
		var cat_list: Array = NOTES_SWAP_CATS.duplicate()
		if not own_pens.is_empty():
			cat_list.append("Mine")
		if not (str(_notes_swap_cat) in cat_list):
			_notes_swap_cat = "Writing"
		for cname: String in cat_list:
			var cb := Button.new()
			cb.text = cname
			cb.focus_mode = Control.FOCUS_NONE
			cb.custom_minimum_size = Vector2(0, 26)
			cb.add_theme_font_size_override("font_size", 11)
			var cap_c := cname
			cb.pressed.connect(func():
				_notes_swap_cat = cap_c
				for pair: Array in chip_btns:
					mark.call(pair[0], str(pair[1]) == _notes_swap_cat)
				fill_candidates.call()
			)
			mark.call(cb, cname == _notes_swap_cat)
			chips.add_child(cb)
			chip_btns.append([cb, cname])
		search.text_changed.connect(func(t: String):
			_notes_swap_query = t
			fill_candidates.call()
		)
		fill_candidates.call()

	var line_card := _card("Line")
	var line_toggles := HBoxContainer.new()
	line_toggles.add_theme_constant_override("separation", 18)
	line_card.add_child(line_toggles)
	for t: Array in [["Fill Inside", "pen_fill_enabled"], ["Dashed", "line_dashed"]]:
		_toggle(str(t[0]), str(t[1]), line_toggles).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dash_sliders(line_card)
	_when(_slider("Fill Opacity", "fill_opacity", 0.05, 1.0, 0.05, Callable(), line_card), func() -> bool: return canvas.pen_fill_enabled)
	_slider("Smoothing", "smoothing", 0.0, 1.0, 0.01, Callable(), line_card)


func _notes_pen_tune() -> void:
	var wcard := _card("Width & Pressure")
	_toggle("Pen Pressure", "use_pressure", wcard)
	_slider("Sensitivity", "width_dynamics_strength", 0.0, 1.0, 0.05, Callable(), wcard)
	_when(_slider("Min Width", "min_pressure_scale", 0.05, 0.9, 0.05, Callable(), wcard), func() -> bool: return canvas.use_pressure)
	_slider("Response", "width_response", 0.0, 1.0, 0.05, func(v: float) -> String: return "Lazy" if v < 0.3 else ("Instant" if v > 0.75 else "Normal"), wcard)
	var nib := _slider("Nib Angle", "nib_angle_deg", 0.0, 180.0, 5.0, func(v: float) -> String: return _trim(v, 1) + "°", wcard)
	_when(nib, func() -> bool: return canvas.width_dynamics_mode in [5, 7, 8, 15, 19, 23, 29])
	var own := func() -> bool: return canvas.width_dynamics_mode == PenDynamics.Mode.OWN_MIX
	for k: String in PenDynamics.MIX:
		var mrow := _slider(PenDynamics.MIX[k][0], "mix:" + k, -1.0, 1.0, 0.05, func(v: float) -> String: return "Off" if absf(v) < 0.0005 else _signed(v), wcard)
		mrow.tooltip_text = PenDynamics.MIX[k][1]
		_when(mrow, own)
	_when(_hint(func() -> String: return "Right makes it thicker, left thinner.", wcard), own)

	_width_preset_dropdown(wcard)

	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 6)
	wcard.add_child(crow)
	var cl := Label.new()
	cl.text = "Curve"
	cl.custom_minimum_size.x = 64
	crow.add_child(cl)
	var copt := OptionButton.new()
	copt.focus_mode = Control.FOCUS_NONE
	copt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copt.custom_minimum_size.y = 32
	copt.fit_to_longest_item = false
	copt.clip_text = true
	for n: String in PenDynamics.PRESSURE_CURVE_NAMES:
		copt.add_item(n)
	copt.item_selected.connect(func(i: int): _emit("pressure_curve_mode", i))
	crow.add_child(copt)
	_sync_list.append(func(): copt.select(clampi(canvas.pressure_curve_mode, 0, copt.item_count - 1)))
	_when(crow, func() -> bool: return canvas.use_pressure)
	_when(_curve_editor(wcard), func() -> bool: return canvas.use_pressure and canvas.pressure_curve_mode == PenDynamics.PressureCurve.CUSTOM)

	var scard := _card("Smoothing & Shapes")
	_slider("Smoothing", "smoothing", 0.0, 1.0, 0.01, Callable(), scard)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 6)
	scard.add_child(srow)
	var sl := Label.new()
	sl.text = "Method"
	sl.custom_minimum_size.x = 64
	srow.add_child(sl)
	var sopt := OptionButton.new()
	sopt.focus_mode = Control.FOCUS_NONE
	sopt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sopt.custom_minimum_size.y = 32
	sopt.fit_to_longest_item = false
	sopt.clip_text = true
	for n: String in StrokeSmoother.ALGO_NAMES:
		sopt.add_item(n)
	sopt.item_selected.connect(func(i: int): _emit("smoothing_algorithm", i))
	srow.add_child(sopt)
	_sync_list.append(func(): sopt.select(clampi(canvas.smoothing_algorithm, 0, sopt.item_count - 1)))
	_hint(func() -> String: return StrokeSmoother.get_description(canvas.smoothing_algorithm), scard)
	_catch_up(scard)
	_toggle("Hold to Snap to Shape", "hold_shape_enabled", scard)
	_when(_slider("Hold Time", "hold_shape_delay", 0.15, 1.2, 0.05, func(v: float) -> String: return "%.2fs" % v, scard), func() -> bool: return canvas.hold_shape_enabled)


func _width_preset_dropdown(parent: Control) -> void:
	var lbl := Label.new()
	lbl.text = "Width Preset"
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.modulate.a = 0.65
	parent.add_child(lbl)

	var rad := int(pal.get("btn_radius", 6))
	var trig := Button.new()
	trig.focus_mode = Control.FOCUS_NONE
	trig.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trig.custom_minimum_size = Vector2(0, 46)
	trig.pressed.connect(func():
		var at := _scroll.scroll_vertical
		_notes_width_dd_open = not _notes_width_dd_open
		_build()
		refit()
		_scroll.set_deferred("scroll_vertical", at)
	)
	mark.call(trig, _notes_width_dd_open)
	parent.add_child(trig)

	var tmargin := MarginContainer.new()
	tmargin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tmargin.add_theme_constant_override("margin_left", 8)
	tmargin.add_theme_constant_override("margin_right", 8)
	tmargin.add_theme_constant_override("margin_top", 6)
	tmargin.add_theme_constant_override("margin_bottom", 6)
	tmargin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trig.add_child(tmargin)

	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 8)
	trow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tmargin.add_child(trow)

	var pbox := PanelContainer.new()
	pbox.custom_minimum_size = Vector2(84, 28)
	pbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var psb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	psb.bg_color = paper
	psb.set_corner_radius_all(maxi(3, rad - 1))
	psb.border_color = Color(pal.get("text", Color.WHITE), 0.16)
	psb.set_border_width_all(1)
	psb.content_margin_left = 3
	psb.content_margin_right = 3
	psb.content_margin_top = 2
	psb.content_margin_bottom = 2
	pbox.add_theme_stylebox_override("panel", psb)
	trow.add_child(pbox)

	var sample := InkSample.new()
	sample.custom_minimum_size = Vector2(78, 24)
	sample.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pbox.add_child(sample)

	var tcol := VBoxContainer.new()
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tcol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tcol.add_theme_constant_override("separation", 0)
	tcol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trow.add_child(tcol)

	var tname := Label.new()
	tname.add_theme_font_size_override("font_size", 12)
	tname.clip_text = true
	tname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tname.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tcol.add_child(tname)

	var tdesc := Label.new()
	tdesc.add_theme_font_size_override("font_size", 10)
	tdesc.modulate.a = 0.62
	tdesc.clip_text = true
	tdesc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tdesc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tcol.add_child(tdesc)

	var chev := UiIcons.make_icon_rect("chevron_up" if _notes_width_dd_open else "chevron_down", 14.0)
	chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trow.add_child(chev)

	var last_mode := [-1]
	_sync_list.append(func():
		var m := clampi(canvas.width_dynamics_mode, 0, PenDynamics.MODE_SHORT.size() - 1)
		tname.text = str(PenDynamics.MODE_SHORT[m])
		tdesc.text = str(PenDynamics.MODE_DESCS[m])
		if last_mode[0] != m:
			last_mode[0] = m
			var p: Dictionary = _pen_preset({"width_dynamics_mode": m, "width_mix": {"pressure": 0.5, "nib": 0.7}}, 78.0)
			sample.show_with(func(ci: Control, r: Rect2): PP.draw_sample(ci, r, p, dark, paper))
	)

	if not _notes_width_dd_open:
		return

	var list_panel := PanelContainer.new()
	var lsb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	var light := bool(pal.get("is_light", false))
	lsb.bg_color = Color(0, 0, 0, 0.06) if light else Color(0, 0, 0, 0.22)
	lsb.set_corner_radius_all(int(pal.get("card_radius", 8)))
	lsb.content_margin_left = 6
	lsb.content_margin_right = 6
	lsb.content_margin_top = 6
	lsb.content_margin_bottom = 6
	list_panel.add_theme_stylebox_override("panel", lsb)
	parent.add_child(list_panel)

	var dd_scroll := ScrollContainer.new()
	dd_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dd_scroll.custom_minimum_size.y = 220
	dd_scroll.set_meta("no_scroll", true)
	list_panel.add_child(dd_scroll)
	TouchScroll.attach(dd_scroll)

	var dd_list := VBoxContainer.new()
	dd_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dd_list.add_theme_constant_override("separation", 3)
	dd_scroll.add_child(dd_list)

	var sheet := InkSheet.new()
	sheet.cell = Vector2(76, 22)
	dd_list.add_child(sheet)

	var row_btns: Array = []
	var group_order := ["Everyday", "Calligraphy", "Brush & Ink", "Shading & Curves", "Decorative", "Your Own"]
	for gname: String in group_order:
		var found_modes: Array = []
		for g: Array in PenDynamics.MODE_GROUPS:
			if str(g[0]) == gname:
				found_modes = g[1]
				break
		if found_modes.is_empty():
			continue
		var glbl := Label.new()
		glbl.text = gname.to_upper()
		glbl.add_theme_font_size_override("font_size", 10)
		glbl.modulate.a = 0.52
		dd_list.add_child(glbl)
		for m_raw: Variant in found_modes:
			var m: int = int(m_raw)
			var rb := Button.new()
			rb.focus_mode = Control.FOCUS_NONE
			rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rb.custom_minimum_size = Vector2(0, 40)
			rb.tooltip_text = str(PenDynamics.MODE_DESCS[m])
			rb.pressed.connect(func():
				var at := _scroll.scroll_vertical
				_emit("width_dynamics_mode", m)
				_notes_width_dd_open = false
				_build()
				refit()
				_scroll.set_deferred("scroll_vertical", at)
			)
			mark.call(rb, canvas.width_dynamics_mode == m)
			var rm := MarginContainer.new()
			rm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			rm.add_theme_constant_override("margin_left", 6)
			rm.add_theme_constant_override("margin_right", 6)
			rm.add_theme_constant_override("margin_top", 4)
			rm.add_theme_constant_override("margin_bottom", 4)
			rm.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rb.add_child(rm)
			var rr := HBoxContainer.new()
			rr.add_theme_constant_override("separation", 8)
			rr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rm.add_child(rr)
			var chip := PanelContainer.new()
			chip.custom_minimum_size = Vector2(82, 28)
			chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var csb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			csb.bg_color = paper
			csb.set_corner_radius_all(maxi(3, rad - 2))
			csb.border_color = Color(pal.get("text", Color.WHITE), 0.14)
			csb.set_border_width_all(1)
			csb.content_margin_left = 3
			csb.content_margin_right = 3
			csb.content_margin_top = 3
			csb.content_margin_bottom = 3
			chip.add_theme_stylebox_override("panel", csb)
			rr.add_child(chip)
			var mp: Dictionary = _pen_preset({"width_dynamics_mode": m, "width_mix": {"pressure": 0.5, "nib": 0.7}}, sheet.cell.x)
			var ink := sheet.add(PP.draw_sample.bind(mp, dark, paper), PP.prepare.bind(sheet.cell, mp, dark))
			ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chip.add_child(ink)
			var rcol := VBoxContainer.new()
			rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rcol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rcol.add_theme_constant_override("separation", 0)
			rcol.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rr.add_child(rcol)
			var rname := Label.new()
			rname.text = str(PenDynamics.MODE_SHORT[m])
			rname.add_theme_font_size_override("font_size", 12)
			rname.clip_text = true
			rname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			rname.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rcol.add_child(rname)
			var rdesc := Label.new()
			rdesc.text = str(PenDynamics.MODE_DESCS[m])
			rdesc.add_theme_font_size_override("font_size", 10)
			rdesc.modulate.a = 0.62
			rdesc.clip_text = true
			rdesc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			rdesc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rcol.add_child(rdesc)
			dd_list.add_child(rb)
			row_btns.append([rb, m])
	sheet.start(get_viewport())
	_sync_list.append(func():
		for pair: Array in row_btns:
			mark.call(pair[0], canvas.width_dynamics_mode == int(pair[1]))
	)


func _notes_highlighter() -> void:
	var style_card := _card("Style")
	var opts: Array = []
	for entry: Array in NOTES_HL_TIPS:
		var idx: int = int(entry[0])
		if idx < PenDynamics.HL_STYLES.size():
			opts.append([idx, str(entry[1]), ""])
	_tiles(opts, func() -> int:
		for i in mini(3, PenDynamics.HL_STYLES.size()):
			if Brush.tidy(PenDynamics.HL_STYLES[i][1]).hash() == canvas.hl_look.hash():
				return i
		return 0
	, func(i: int): changed.emit("hl_look", Brush.tidy(PenDynamics.HL_STYLES[i][1])), Callable(), func(i: int) -> Dictionary: return {"brush_size": 14.0, "width_dynamics_strength": 0.0, "pen_look": PenDynamics.HL_STYLES[i][1]}, 3, 58.0, style_card, false)
	_slider("Opacity", "highlighter_opacity", 0.05, 1.0, 0.01, Callable(), style_card)

	var stroke_card := _card("Stroke")
	_segment("", [[false, "shape_curve", "Freehand"], [true, "shape_line", "Straight Line"]], func() -> bool: return canvas.highlighter_straight_line, func(v: bool): _emit("highlighter_straight_line", v), stroke_card)
	_when(_slider("Smoothing", "smoothing", 0.0, 1.0, 0.01, Callable(), stroke_card), func() -> bool: return not canvas.highlighter_straight_line)
	_when(_toggle("Hold to Snap Shape", "hold_shape_enabled", stroke_card), func() -> bool: return not canvas.highlighter_straight_line)
	var div := ColorRect.new()
	div.custom_minimum_size.y = 1
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	div.color = Color(pal.get("border", Color(0.5, 0.5, 0.5)), 0.28)
	stroke_card.add_child(div)
	_toggle("Pen Pressure", "use_pressure", stroke_card)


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
			if app_mode == "art" and str(m[0]) == "coords" and canvas.line_shape_mode != "coords":
				continue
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
		# The style also says whether both ends have a head (4) and whether the arrow is curved (8).
		_segment("Style", heads, func() -> int: return canvas.arrow_head_style & 3, func(v: int): _emit("arrow_head_style", canvas.arrow_head_style & 12 | v))
		if canvas.line_shape_mode == "arrow":
			_switch("Head at Both Ends", func() -> bool: return canvas.arrow_head_style & 4 != 0, func(on: bool): _emit("arrow_head_style", canvas.arrow_head_style & 11 | (4 if on else 0)))
			_switch("Curved", func() -> bool: return canvas.arrow_head_style & 8 != 0, func(on: bool): _emit("arrow_head_style", canvas.arrow_head_style & 7 | (8 if on else 0)))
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
	_segment("Size on", [[0, "", "Screen"], [1, "", "Page"]], func() -> int: return int(Tuning.eraser_on_page > 0.5), func(v: int):
		action.emit("eraser_on:%d" % v)
		sync()
		refresh_sample()
	)
	if app_mode != "art":
		_toggle("Erase Highlights", "eraser_affects_highlighters")
	_toggle("Pen Tail Erases Strokes", "pen_inverted_uses_whole_stroke")


func _lasso_eraser() -> void:
	_segment_key("Area", [[false, "lasso_eraser", "Lasso"], [true, "rect_eraser", "Rectangle"]], "lasso_eraser_rect_mode")
	_segment_key("Erases", [[true, "", "Inside Only"], [false, "", "Whole Strokes"]], "lasso_eraser_partial")
	if app_mode != "art":
		_toggle("Erase Highlights", "eraser_affects_highlighters")


func _select() -> void:
	if group_row.visible == false:
		var seg_opts: Array = [["lasso", "lasso", "Lasso"], ["rect", "select_square", "Rectangle"]]
		if app_mode != "art":
			seg_opts.append(["vspace", "vertical_space", "Add Space"])
		_segment("", seg_opts, func() -> String:
			if canvas.current_tool == InkCanvas.Tool.VERTICAL_SPACE:
				return "vspace"
			return "rect" if canvas.selection_rect_mode else "lasso", func(m: String): action.emit("subtool:" + m))
	_label("Selects")
	if preset_id == "" and not group_row.visible:
		_switch("Add to Selection", func() -> bool: return canvas.selection_add, func(_on: bool): action.emit("tool:multi"))
	for e in [["Ink", "select_strokes"], ["Highlights", "select_highlights"], ["Images", "select_images"], ["PDF Pages", "select_pdfs"]]:
		if app_mode == "art" and str(e[1]) in ["select_highlights", "select_pdfs"]:
			continue
		_toggle(e[0], e[1])
	if group_row.visible or preset_id != "":
		return
	_label("Toolbar Buttons")
	var sep_opts: Array = [["Rectangle Selection", "rect"]]
	if app_mode != "art":
		sep_opts.append(["Add Space", "vspace"])
	for e: Array in sep_opts:
		var b := FineToggle.new()
		b.text = e[0]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 34
		b.toggled.connect(func(_on: bool):
			if not _syncing:
				action.emit("separate:" + e[1])
		)
		_body.add_child(b)
		_sync_list.append(func(): b.set_pressed_no_signal(bool(separate.get(e[1], false))))
	_label("Selection Controls")
	var places := [[0, "", "Off"], [1, "", "Popup"], [2, "", "Top"], [3, "", "Both"]]
	_segment_key("Size Slider", places, "selection_size_slider_mode")
	_segment_key("Opacity Slider", places, "selection_opacity_slider_mode")
	_toggle("Fill Selection Box", "selection_fill_enabled")

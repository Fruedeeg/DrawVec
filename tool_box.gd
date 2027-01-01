extends PanelContainer
## All the tools that are not pens: rulers and guides, study helpers, things for showing and picking.
## One list for the toolbar, the quick menu, gestures and shortcuts, and the panel to choose from.

signal picked(id: String)
signal settings_asked(id: String)
signal pinned(id: String, on: bool)

const Motion := preload("res://motion.gd")
const TouchScroll := preload("res://touch_scroll.gd")

const GROUPS := ["Rulers and Guides", "Study", "Show and Pick", "Switches", "Share"]
## Switches: they are on or off and have no window.
const SWITCHES := ["snap", "multi", "fill_in", "auto_shape", "press_sw", "arrow_ends", "arrow_bend"]
## id: [icon, name, short name, group, what it is for]
const TOOLS := {
	"ruler": ["ruler", "Ruler", "Ruler", 0, "Draw along its edge"],
	"triangle": ["triangle_rule", "Set Square", "Set Square", 0, "Right angles, 45° or 30° and 60°"],
	"protractor": ["protractor", "Protractor", "Protractor", 0, "Measure and draw angles"],
	"compass": ["compass", "Compass", "Compass", 0, "Circles and arcs of a set size"],
	"curve": ["curve_rule", "Curve Ruler", "Curve", 0, "Bend it into shape and draw along"],
	"sym": ["sym", "Symmetry", "Symmetry", 0, "Everything you draw is mirrored"],
	"guide": ["guide", "Drawing Guides", "Guides", 0, "Perspective, isometric, thirds and more"],
	"gauge": ["gauge", "Measure", "Measure", 0, "Lengths, angles and areas on the page"],
	"find": ["search", "Find in Note", "Find", 1, "Finds text in PDFs and text boxes"],
	"words": ["select_text", "Select Text", "Select Text", 1, "Copy or highlight text in a PDF"],
	"calc": ["calc", "Calculator", "Calculator", 1, "Also solves equations and knows units"],
	"convert": ["convert", "Unit Converter", "Units", 1, "Lengths, weights, temperature and more"],
	"graph": ["graph", "Graph", "Graph", 1, "Draw formulas and measured points"],
	"elements": ["elements", "Periodic Table", "Elements", 1, "All elements with their numbers"],
	"timer": ["timer", "Timer", "Timer", 1, "Focus, breaks, countdown, stopwatch"],
	"practice": ["cards", "Practice", "Practice", 1, "Goes through what you covered with tape and asks again when it is time"],
	"dice": ["dice", "Random", "Random", 1, "Dice, coin, numbers and names"],
	"laser": ["laser", "Laser Pointer", "Laser", 2, "Writes and fades away"],
	"spot": ["spot", "Spotlight", "Spotlight", 2, "Dims all but one spot or line"],
	"tape": ["tape", "Tape", "Tape", 2, "Cover answers, tap to look"],
	"brushes": ["brushes", "Brushes", "Brushes", 2, "Your brushes next to the page, sorted by tag"],
	"layers": ["layers", "Layers", "Layers", 2, "What lies on top of what"],
	"pick": ["pick", "Pick a Color", "Pick Color", 2, "Take a color from the page"],
	"reference": ["reference", "Reference Picture", "Reference", 2, "A picture that stays next to your page"],
	"snap": ["magnet", "Snapping", "Snapping", 3, "Lines things up with others and with the grid. Hold for settings"],
	"multi": ["select_add", "Add to Selection", "Add Select", 3, "Each new selection joins the one before"],
	"fill_in": ["fill_bucket", "Fill Inside", "Fill Inside", 3, "What you draw is filled with color"],
	"auto_shape": ["shape_rect_rounded", "Hold for Shapes", "Auto Shapes", 3, "Hold still at the end of a stroke to get a clean shape"],
	"press_sw": ["pen_dynamics", "Pen Pressure", "Pressure", 3, "Lines get wider when you press harder"],
	"arrow_ends": ["shape_arrow_both", "Arrow with Two Heads", "Two Heads", 3, "Arrows get a head at both ends"],
	"arrow_bend": ["shape_arrow_bent", "Curved Arrow", "Curved Arrow", 3, "The arrow tool draws curved arrows"],
	"read_box": ["formula", "Read Formula", "Read Formula", 1, "Draw a box around a formula in a PDF, a picture or your handwriting, and it becomes LaTeX"],
	"share": ["share", "Share Selection", "Share", 4, "Sends what is selected as a picture"],
	"share_box": ["share_box", "Share Box", "Share Box", 4, "Draw a box, and what is inside is shared as a picture"],
}
## These lie on the page until they are put away.
const LYING := ["ruler", "triangle", "protractor", "compass", "curve"]
## While one of these is on, the pen does something else.
const MODES := ["laser", "tape", "pick", "gauge", "spot"]

const NOTE_TOOLS := ["ruler", "triangle", "protractor", "compass", "curve", "gauge", "find", "words", "read_box", "calc", "convert", "graph", "elements", "practice", "timer", "dice", "laser", "spot", "tape", "snap", "multi", "fill_in", "auto_shape", "press_sw", "arrow_ends", "arrow_bend", "share", "share_box"]
const ART_TOOLS := ["brushes", "layers", "pick", "reference", "sym", "guide", "ruler", "triangle", "protractor", "compass", "curve", "gauge", "snap", "multi", "fill_in", "auto_shape", "press_sw", "share", "share_box"]
const NOTE_GROUPS := [
	["Study", ["find", "words", "read_box", "calc", "convert", "graph", "elements", "practice", "timer", "dice"]],
	["Present & Review", ["laser", "spot", "tape"]],
	["Switches", SWITCHES],
	["Share", ["share", "share_box"]],
	["Rulers & Measure", ["ruler", "triangle", "protractor", "compass", "curve", "gauge"]],
]
const ART_GROUPS := [
	["Art Studio", ["brushes", "layers", "pick", "reference", "sym", "guide"]],
	["Switches", ["snap", "multi", "fill_in", "auto_shape", "press_sw"]],
	["Share", ["share", "share_box"]],
	["Rulers & Curves", ["ruler", "triangle", "protractor", "compass", "curve", "gauge"]],
]

var pal := {}
var app_mode := "notes"
var state_of: Callable
var in_bar: Callable
var _pins := false
var _box: VBoxContainer
var _scroll: ScrollContainer


static func allows(id: String, mode: String) -> bool:
	if mode == "all" or not TOOLS.has(id):
		return true
	if mode == "art":
		return id in ART_TOOLS
	return id in NOTE_TOOLS


static func icon_of(id: String) -> String:
	return TOOLS[id][0] if TOOLS.has(id) else "toolbox"


static func name_of(id: String) -> String:
	return TOOLS[id][1] if TOOLS.has(id) else "Tools"


## For the toolbar editor.
static func catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"id": "toolbox", "label": "All Tools", "icon": "toolbox", "cat": GROUPS[0]}]
	for id: String in TOOLS:
		out.append({"id": id, "label": TOOLS[id][2], "icon": TOOLS[id][0], "cat": GROUPS[TOOLS[id][3]]})
	return out


## As [id, icon, name], with only: as [id, name].
static func listed(with_icon: bool) -> Array:
	var out := [["toolbox", "toolbox", "All Tools"]] if with_icon else [["toolbox", "All Tools"]]
	for id: String in TOOLS:
		out.append([id, TOOLS[id][0], TOOLS[id][1]] if with_icon else [id, TOOLS[id][1]])
	return out


func build() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var l := Label.new()
	l.text = "Tools"
	l.add_theme_font_size_override("font_size", 17)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(l)
	var pin := Button.new()
	pin.focus_mode = Control.FOCUS_NONE
	pin.toggle_mode = true
	pin.button_pressed = _pins
	pin.text = "Done" if _pins else "Add to Toolbar"
	pin.custom_minimum_size = Vector2(72 if _pins else 134, 38)
	pin.pressed.connect(func():
		_pins = not _pins
		build()
	)
	head.add_child(pin)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_scroll)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_box)
	var mode_groups: Array = NOTE_GROUPS if app_mode == "notes" else (ART_GROUPS if app_mode == "art" else [])
	if not mode_groups.is_empty():
		for mg: Array in mode_groups:
			var t := Label.new()
			t.text = str(mg[0])
			t.add_theme_font_size_override("font_size", 13)
			t.modulate.a = 0.7
			_box.add_child(t)
			var grid := GridContainer.new()
			grid.columns = _wide
			grid.add_theme_constant_override("h_separation", 6)
			grid.add_theme_constant_override("v_separation", 6)
			_box.add_child(grid)
			for id: String in mg[1]:
				if TOOLS.has(id):
					grid.add_child(_tile(id))
	else:
		for g in GROUPS.size():
			var t := Label.new()
			t.text = GROUPS[g]
			t.add_theme_font_size_override("font_size", 13)
			t.modulate.a = 0.7
			_box.add_child(t)
			var grid := GridContainer.new()
			grid.columns = _wide
			grid.add_theme_constant_override("h_separation", 6)
			grid.add_theme_constant_override("v_separation", 6)
			_box.add_child(grid)
			for id: String in TOOLS:
				if TOOLS[id][3] == g:
					grid.add_child(_tile(id))
	TouchScroll.attach(_scroll)
	_scroll.custom_minimum_size.y = _high
	reset_size()


var _high := 0.0
var _wide := 4


func _tile(id: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(88, 72)
	b.tooltip_text = TOOLS[id][4]
	b.set_meta("tool", id)
	var acc: Color = pal.get("accent", Color(0.42, 0.68, 1.0))
	var txt: Color = pal.get("text", Color.WHITE)
	var on: bool = in_bar.call(id) if _pins else state_of.call(id)
	var rad := int(pal.get("btn_radius", 6))
	for st in ["normal", "hover", "pressed"]:
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		sb.bg_color = Color(acc, 0.24) if on else Color(txt, 0.06 if st == "normal" else 0.12)
		sb.set_corner_radius_all(rad)
		if on:
			sb.border_color = acc
			sb.set_border_width_all(2)
		b.add_theme_stylebox_override(st, sb)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var ic := UiIcons.make_icon_rect(TOOLS[id][0], 26.0)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ic)
	var l := Label.new()
	l.text = TOOLS[id][2]
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 12)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	if _pins:
		var mark := UiIcons.make_icon_rect("check" if on else "plus", 14.0)
		mark.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		mark.position += Vector2(-20, 6)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(mark)
	b.pressed.connect(func():
		if _pins:
			pinned.emit(id, not on)
			build()
		else:
			picked.emit(id)
	)
	hold(b, func(): if not _pins: settings_asked.emit(id))
	return b


func open_at(anchor: Rect2, area: Control) -> void:
	_wide = 4 if area.size.x > 430.0 else 3
	build()
	visible = true
	move_to_front()
	_high = minf(_box.get_combined_minimum_size().y, area.size.y - 90.0)
	_scroll.custom_minimum_size.y = _high
	reset_size()
	var at := anchor.get_center() - area.global_position
	var below := anchor.end.y - area.global_position.y + 8.0
	var p := Vector2(at.x - size.x * 0.5, below)
	if p.y + size.y > area.size.y - 8.0:
		p.y = anchor.position.y - area.global_position.y - size.y - 8.0
	if p.y < 8.0:
		# Neither below nor above: next to it.
		p = Vector2(anchor.end.x - area.global_position.x + 8.0, area.size.y * 0.5 - size.y * 0.5)
		if p.x + size.x > area.size.x - 8.0:
			p.x = anchor.position.x - area.global_position.x - size.x - 8.0
	position = p.clamp(Vector2(8, 8), (area.size - size - Vector2(8, 8)).max(Vector2(8, 8)))
	Motion.pop_in(self)


## Holding a button, or a right click, does something else than a tap.
static func hold(b: Button, what: Callable) -> void:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = 0.45
	b.add_child(t)
	var spot := [Vector2.ZERO]
	t.timeout.connect(func():
		# The tap that would follow is not meant any more.
		b.disabled = true
		b.set_deferred("disabled", false)
		what.call()
	)
	b.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton:
			if ev.button_index == MOUSE_BUTTON_LEFT:
				if ev.pressed:
					spot[0] = ev.position
					t.start()
				else:
					t.stop()
			elif ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
				b.accept_event()
				what.call()
		elif ev is InputEventMouseMotion and not t.is_stopped() and ev.position.distance_to(spot[0]) > 12.0:
			t.stop()
	)

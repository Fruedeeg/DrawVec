extends VBoxContainer
## The buttons for a formula that is being edited. They stand in the menu of the text box in place of its usual ones.

const Latex := preload("res://latex.gd")

signal put(latex: String)                # | is where the caret goes
signal do(what: String)                  # see math_do() of the text editor
signal table(size: Vector2i, kind: String)   # kind "": the matrix that is there gets this size
signal color(button: Button)
signal sized(more: bool)

# [what is shown, what is put, tooltip]
const PARTS := [
	["\\frac{}{}", "\\frac{|}{}", "Fraction ( / )"], ["\\sqrt{}", "\\sqrt{|}", "Root (sqrt)"], ["x^{}", "^{|}", "Power ( ^ )"], ["x_{}", "_{|}", "Index ( _ )"],
	["(\\,)", "(|)", "Brackets"], ["\\sum", "\\sum_{|}^{}", "Sum (sum)"], ["\\int", "\\int_{|}^{}", "Integral (int)"], ["\\lim", "\\lim_{|}", "Limit (lim)"],
	["\\vec{a}", "\\vec{|}", "Vector (vec). Again takes the arrow away"], ["\\begin{pmatrix}a&b\\\\c&d\\end{pmatrix}", "matrix", "Matrix. Choose its size"], ["\\text{Ab}", "\\text{|}", "Words ( \" )"],
]
const GREEK := ["\\alpha", "\\beta", "\\gamma", "\\delta", "\\varepsilon", "\\zeta", "\\eta", "\\vartheta", "\\theta", "\\kappa", "\\lambda", "\\mu", "\\nu", "\\xi", "\\pi", "\\rho", "\\sigma", "\\tau", "\\varphi", "\\phi", "\\chi", "\\psi", "\\omega",
	"\\Gamma", "\\Delta", "\\Theta", "\\Lambda", "\\Xi", "\\Pi", "\\Sigma", "\\Phi", "\\Psi", "\\Omega"]
const MARKS := ["\\hat", "\\bar", "\\dot", "\\ddot", "\\tilde", "\\overline"]
const SIGNS := ["\\cdot", "\\times", "\\pm", "\\neq", "\\leq", "\\geq", "\\approx", "\\equiv", "\\sim", "\\propto", "\\infty", "\\partial", "\\nabla", "\\to", "\\Rightarrow", "\\Leftrightarrow", "\\mapsto",
	"\\in", "\\notin", "\\subset", "\\subseteq", "\\cup", "\\cap", "\\setminus", "\\emptyset", "\\forall", "\\exists", "\\neg", "\\wedge", "\\vee", "\\mathbb{R}", "\\mathbb{N}", "\\mathbb{Z}", "\\mathbb{Q}", "\\mathbb{C}",
	"\\circ", "\\perp", "\\parallel", "\\angle", "\\hbar", "\\ell", "\\dots"]

var _greek: HFlowContainer
var _signs: HFlowContainer
var _table: HBoxContainer
var _tabs: Dictionary = {}
var _matrix: Button
var _resize: Button
var _paint: Button
var _picker: Picker
var now_size := Vector2i.ZERO


## Squares to choose how many rows and columns a matrix has, and its brackets.
class Picker:
	extends HBoxContainer

	signal chosen(size: Vector2i, kind: String)

	const MOST := Vector2i(8, 8)
	const KINDS := [["pmatrix", "(\\,)"], ["bmatrix", "[\\,]"], ["vmatrix", "|\\,|"], ["cases", "\\{"], ["matrix", "\\cdot\\cdot"]]
	static var kind := "pmatrix"
	var at := Vector2i(2, 2):
		set(v):
			at = v.clamp(Vector2i.ONE, MOST)
			if _said != null:
				_said.text = "%d \u00d7 %d" % [at.x, at.y]
				_field.queue_redraw()
	var resizing := false:
		set(v):
			resizing = v
			_kinds.visible = not v
	var _field := Control.new()
	var _said: Label
	var _kinds := HFlowContainer.new()
	var _cell := 26.0 if UiIcons.touch_ui() else 20.0

	func _init() -> void:
		add_theme_constant_override("separation", 12)
		_field.custom_minimum_size = Vector2(MOST.y, MOST.x) * _cell
		_field.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_field.draw.connect(_draw_field)
		_field.gui_input.connect(_touch)
		add_child(_field)
		var side := VBoxContainer.new()
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(side)
		_said = Label.new()
		side.add_child(_said)
		var hint := Label.new()
		hint.text = "rows \u00d7 columns"
		hint.modulate.a = 0.6
		side.add_child(hint)
		side.add_child(_kinds)
		at = at

	func add_kinds(draws: Callable) -> void:
		for k: Array in KINDS:
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.toggle_mode = true
			b.custom_minimum_size = Vector2(34.0, 32.0)
			b.button_pressed = kind == k[0]
			draws.call(b, k[1])
			b.pressed.connect(func() -> void:
				kind = k[0]
				for i in _kinds.get_child_count():
					(_kinds.get_child(i) as Button).button_pressed = KINDS[i][0] == kind
			)
			_kinds.add_child(b)

	func _touch(e: InputEvent) -> void:
		if e is InputEventMouse:
			at = Vector2i(floori(e.position.y / _cell) + 1, floori(e.position.x / _cell) + 1)
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
				if Rect2(Vector2.ZERO, _field.size).grow(_cell).has_point(e.position):
					chosen.emit(at, "" if resizing else kind)
			_field.accept_event()

	func _draw_field() -> void:
		var col := _said.get_theme_color("font_color", "Label")
		for y in MOST.x:
			for x in MOST.y:
				var r := Rect2(Vector2(x, y) * _cell, Vector2.ONE * _cell).grow(-1.5)
				if y < at.x and x < at.y:
					_field.draw_rect(r, Color(0.3, 0.6, 1.0, 0.55))
				_field.draw_rect(r, Color(col, 0.35), false, 1.0)


func _init() -> void:
	add_theme_constant_override("separation", 4)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 2)
	add_child(top)
	for p: Array in PARTS:
		if p[1] == "matrix":
			_matrix = _tab_button(p[2])
			_matrix.custom_minimum_size = _size()
			_draws(_matrix, p[0])
			top.add_child(_matrix)
		else:
			top.add_child(_key(p[0], p[1], p[2]))
	_greek = _grid(GREEK)
	_signs = _grid(SIGNS)
	for m: String in MARKS:
		_signs.add_child(_key(m + "{a}", m + "{|}", m + ". Again takes it away"))
	_picker = Picker.new()
	_picker.visible = false
	_picker.chosen.connect(func(size_: Vector2i, kind: String) -> void:
		_show_only(null)
		table.emit(size_, kind)
	)
	_picker.add_kinds(_draws)
	add_child(_picker)
	_table = HBoxContainer.new()
	_resize = _tab_button("Another size for this matrix")
	_resize.text = "Size"
	_table.add_child(_resize)
	_table.add_child(_word("Add Row", "line", "Enter"))
	_table.add_child(_word("Add Column", "column", "&"))
	_table.visible = false
	add_child(_table)
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 4)
	add_child(low)
	low.add_child(_icon("\\leftarrow", "left", "Back"))
	low.add_child(_icon("\\rightarrow", "right", "On, out of this part and out of the formula"))
	var greek := _tab_button("Greek Letters")
	_draws(greek, "\\alpha\\beta\\gamma")
	var signs := _tab_button("More Signs")
	_draws(signs, "\\leq\\,\\in\\,\\to")
	_tabs = {_greek: greek, _signs: signs}
	for b: Button in [greek, signs]:
		b.custom_minimum_size.x = 52.0
		low.add_child(b)
	for e: Array in [[greek, _greek], [signs, _signs], [_matrix, _picker], [_resize, _picker]]:
		(e[0] as Button).toggled.connect(func(on: bool) -> void:
			if on:
				_picker.resizing = e[0] == _resize
				_picker.at = now_size if e[0] == _resize else Vector2i(2, 2)
				_show_only(e[0])
				(e[1] as Control).visible = true
			else:
				(e[1] as Control).visible = false
			_laid_out()
		)
	_paint = _button("Color of what is selected, or of the formula")
	_paint.pressed.connect(func() -> void: color.emit(_paint))
	_paint.draw.connect(func() -> void:
		var r := minf(_paint.size.x, _paint.size.y) * 0.26
		for k in 3:
			_paint.draw_arc(_paint.size * 0.5, r * 0.72, TAU * k / 3.0, TAU * (k + 1) / 3.0, 12, [Color(0.9, 0.3, 0.3), Color(0.3, 0.55, 0.95), Color(0.35, 0.75, 0.4)][k], r * 0.56, true)
	)
	low.add_child(_paint)
	for more: bool in [false, true]:
		var b := _button("Larger" if more else "Smaller")
		_draws(b, "\\text{A}^{+}" if more else "\\text{A}^{-}")
		b.pressed.connect(func() -> void: sized.emit(more))
		low.add_child(b)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	low.add_child(gap)
	low.add_child(_icon("\\hookleftarrow", "enter", "New line (Enter). On an empty line: done"))
	low.add_child(_word("Own Line", "own_line", "In the middle of a line of its own, or in the text"))
	low.add_child(_word("LaTeX", "code", "Edit the code of this formula"))
	low.add_child(_word("Done", "done", "Back to the text (Esc)"))


func in_table(now: Vector2i) -> void:
	now_size = now
	_table.visible = now != Vector2i.ZERO
	if not _table.visible and _resize.button_pressed:
		_resize.button_pressed = false


# One of the boxes with more at a time
func _show_only(b: Button) -> void:
	for o: Button in [_matrix, _resize] + _tabs.values():
		if o != b and o.button_pressed:
			o.button_pressed = false


func _laid_out() -> void:
	if not is_inside_tree():
		return
	# How high it all is is known once it is laid out.
	for i in 2:
		await get_tree().process_frame
	do.emit("resized")


static func _size() -> Vector2:
	return Vector2(38.0, 38.0) if UiIcons.touch_ui() else Vector2(33.0, 32.0)


func _button(tip: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	b.custom_minimum_size = _size()
	return b


func _word(t: String, what: String, tip: String) -> Button:
	var b := _button(tip)
	b.text = t
	b.pressed.connect(func() -> void: do.emit(what))
	return b


func _icon(shown: String, what: String, tip: String) -> Button:
	var b := _button(tip)
	_draws(b, shown)
	b.pressed.connect(func() -> void: do.emit(what))
	return b


func _tab_button(tip: String) -> Button:
	var b := _button(tip)
	b.toggle_mode = true
	return b


func _grid(all: Array) -> HFlowContainer:
	var g := HFlowContainer.new()
	g.add_theme_constant_override("h_separation", 2)
	g.add_theme_constant_override("v_separation", 2)
	for t: String in all:
		g.add_child(_key(t, t, t))
	g.visible = false
	add_child(g)
	return g


func _key(shown: String, latex: String, tip: String) -> Button:
	var b := _button(tip)
	_draws(b, shown)
	b.pressed.connect(func() -> void: put.emit(latex))
	return b


func _draws(b: Button, shown: String) -> void:
	var f: Array = [null]
	b.draw.connect(func() -> void:
		if f[0] == null:
			f[0] = Latex.opened(shown, false)
		var box: RefCounted = f[0]
		var em := minf(18.0, minf((b.size.x - 8.0) / maxf(box.w, 0.1), (b.size.y - 6.0) / maxf(box.h + box.d, 0.1)))
		var at := Vector2((b.size.x - box.w * em) * 0.5, (b.size.y + (box.h - box.d) * em) * 0.5)
		var col := b.get_theme_color("font_color", "Button")
		var px := maxf(1.0, b.get_global_transform_with_canvas().get_scale().x * b.get_viewport().get_screen_transform().get_scale().x)
		Latex.draw(b, Transform2D(0.0, at), box, em, px, col)
		b.draw_set_transform_matrix(Transform2D.IDENTITY)
		for s: Array in box.stops:
			if s[6]:
				b.draw_rect(Rect2(at + Vector2(s[2], s[3] - 0.6 * s[4]) * em, Vector2(0.44, 0.62) * s[4] * em), Color(col, 0.6), false, 1.0)
	)

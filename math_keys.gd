extends VBoxContainer
## The buttons for a formula that is being edited. They stand in the menu of the text box in place of its usual ones.

const Latex := preload("res://latex.gd")

signal put(latex: String)                # | is where the caret goes
signal do(what: String)                  # see math_do() of the text editor

# [what is shown, what is put, tooltip]
const PARTS := [
	["\\frac{}{}", "\\frac{|}{}", "Fraction ( / )"], ["\\sqrt{}", "\\sqrt{|}", "Root (sqrt)"], ["x^{}", "^{|}", "Power ( ^ )"], ["x_{}", "_{|}", "Index ( _ )"],
	["(\\,)", "(|)", "Brackets"], ["\\sum", "\\sum_{|}^{}", "Sum (sum)"], ["\\int", "\\int_{|}^{}", "Integral (int)"], ["\\lim", "\\lim_{|}", "Limit (lim)"],
	["\\vec{a}", "\\vec{|}", "Vector (vec)"], ["\\begin{pmatrix}a&b\\\\c&d\\end{pmatrix}", "\\begin{pmatrix}|&\\\\&\\end{pmatrix}", "Matrix (matrix)"], ["\\text{Ab}", "\\text{|}", "Words ( \" )"],
]
const GREEK := ["\\alpha", "\\beta", "\\gamma", "\\delta", "\\varepsilon", "\\zeta", "\\eta", "\\vartheta", "\\theta", "\\kappa", "\\lambda", "\\mu", "\\nu", "\\xi", "\\pi", "\\rho", "\\sigma", "\\tau", "\\varphi", "\\phi", "\\chi", "\\psi", "\\omega",
	"\\Gamma", "\\Delta", "\\Theta", "\\Lambda", "\\Xi", "\\Pi", "\\Sigma", "\\Phi", "\\Psi", "\\Omega"]
const SIGNS := ["\\cdot", "\\times", "\\pm", "\\neq", "\\leq", "\\geq", "\\approx", "\\equiv", "\\sim", "\\propto", "\\infty", "\\partial", "\\nabla", "\\to", "\\Rightarrow", "\\Leftrightarrow", "\\mapsto",
	"\\in", "\\notin", "\\subset", "\\subseteq", "\\cup", "\\cap", "\\setminus", "\\emptyset", "\\forall", "\\exists", "\\neg", "\\wedge", "\\vee", "\\mathbb{R}", "\\mathbb{N}", "\\mathbb{Z}", "\\mathbb{Q}", "\\mathbb{C}",
	"\\circ", "\\perp", "\\parallel", "\\angle", "\\hbar", "\\ell", "\\dots"]

var _greek: HFlowContainer
var _signs: HFlowContainer
var _table: HBoxContainer
var _tabs: Dictionary = {}


func _init() -> void:
	add_theme_constant_override("separation", 4)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 2)
	add_child(top)
	for p: Array in PARTS:
		top.add_child(_key(p[0], p[1], p[2]))
	_greek = _grid(GREEK)
	_signs = _grid(SIGNS)
	_table = HBoxContainer.new()
	_table.add_child(_word("Add Row", "line", "Enter"))
	_table.add_child(_word("Add Column", "column", "&"))
	_table.visible = false
	add_child(_table)
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 4)
	add_child(low)
	low.add_child(_icon("\\leftarrow", "left", "Back"))
	low.add_child(_icon("\\rightarrow", "right", "On, out of this part and out of the formula"))
	_tabs = {_greek: _tab("\\alpha\\beta\\gamma", _greek, "Greek Letters"), _signs: _tab("\\leq\\,\\in\\,\\to", _signs, "More Signs")}
	for g: Control in _tabs:
		low.add_child(_tabs[g])
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	low.add_child(gap)
	low.add_child(_word("Own Line", "own_line", "In the middle of a line of its own, or in the text"))
	low.add_child(_word("LaTeX", "code", "Edit the code of this formula"))
	low.add_child(_word("Done", "done", "Back to the text (Enter)"))


func in_table(on: bool) -> void:
	_table.visible = on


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


func _tab(shown: String, grid: Control, tip: String) -> Button:
	var b := _button(tip)
	b.custom_minimum_size.x = 64.0
	b.toggle_mode = true
	_draws(b, shown)
	b.toggled.connect(func(on: bool) -> void:
		grid.visible = on
		for g: Control in _tabs:
			if on and g != grid:
				(_tabs[g] as Button).button_pressed = false
		if not is_inside_tree():
			return
		# How high the letters stand is known once they are laid out.
		for i in 2:
			await get_tree().process_frame
		do.emit("resized")
	)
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

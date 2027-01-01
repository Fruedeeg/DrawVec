extends RefCounted
## Reads LaTeX formulas and lays them out the way TeX does. One em is 1.0, y goes down from the baseline.
## The result is a list of letters, bars and lines that can be drawn at any size, or written into a PDF.

const Data := preload("res://latex_data.gd")

## Formulas are drawn a bit larger than the text around them, since these letters look smaller.
const LARGER := 1.14
const BAD := Color(0.82, 0.2, 0.2)

enum { LETTER, BAR, LINE }

# What letters and signs are, which decides about the space between them.
enum C { ORD, OP, BIN, REL, OPEN, CLOSE, PUNCT, INNER, NONE }

enum F { MAIN, MATH, BOLD, MATH_BOLD, ITALIC, BOLD_ITALIC, AMS, CAL, SCRIPT, FRAKTUR, SANS, SANS_BOLD, SANS_ITALIC, MONO, SIZE1, SIZE2, SIZE3, SIZE4 }

# Sizes for text, script and scriptscript, as in TeX's fonts.
const NUM1 := [0.677, 0.732, 0.925]
const NUM2 := [0.394, 0.384, 0.387]
const NUM3 := [0.444, 0.471, 0.504]
const DENOM1 := [0.686, 0.752, 1.025]
const DENOM2 := [0.345, 0.344, 0.532]
const SUP1 := [0.413, 0.503, 0.504]
const SUP2 := [0.363, 0.431, 0.404]
const SUP3 := [0.289, 0.286, 0.294]
const SUB1 := [0.15, 0.143, 0.2]
const SUB2 := [0.247, 0.286, 0.4]
const SUP_DROP := [0.386, 0.353, 0.494]
const SUB_DROP := [0.05, 0.071, 0.1]
const SCALE := [1.0, 1.0, 0.7, 0.5]
const AXIS := 0.25
const XH := 0.431
const RULE := 0.04

const THIN := 0.16667
const MED := 0.22222
const THICK := 0.27778
# Space after the row, before the column: 1 thin, 2 medium, 3 thick. Negative: not in small sizes.
const GAPS := [
	[0, 1, -2, -3, 0, 0, 0, -1],
	[1, 1, 0, -3, 0, 0, 0, -1],
	[-2, -2, 0, 0, -2, 0, 0, -2],
	[-3, -3, 0, 0, -3, 0, 0, -3],
	[0, 0, 0, 0, 0, 0, 0, 0],
	[0, 1, -2, -3, 0, 0, 0, -1],
	[-1, -1, 0, -3, -1, -1, -1, -1],
	[-1, 1, -2, -3, -1, 0, -1, -1],
]

const FONT_CMDS := {
	"\\mathbf": F.BOLD, "\\mathrm": F.MAIN, "\\mathit": F.ITALIC, "\\mathsf": F.SANS, "\\mathtt": F.MONO, "\\mathbb": F.AMS, "\\Bbb": F.AMS,
	"\\mathcal": F.CAL, "\\mathscr": F.SCRIPT, "\\mathfrak": F.FRAKTUR, "\\frak": F.FRAKTUR, "\\boldsymbol": F.MATH_BOLD, "\\bm": F.MATH_BOLD, "\\bold": F.BOLD,
	"\\mathnormal": F.MATH, "\\pmb": F.MATH_BOLD, "\\symbf": F.BOLD, "\\mathbfit": F.MATH_BOLD,
}
const OLD_FONTS := {"\\rm": F.MAIN, "\\bf": F.BOLD, "\\it": F.ITALIC, "\\sf": F.SANS, "\\tt": F.MONO, "\\cal": F.CAL}
const TEXT_CMDS := {
	"\\text": -1, "\\textrm": F.MAIN, "\\textnormal": F.MAIN, "\\textbf": F.BOLD, "\\textit": F.ITALIC, "\\emph": F.ITALIC, "\\textsf": F.SANS, "\\texttt": F.MONO,
	"\\mbox": -1, "\\hbox": -1, "\\textup": F.MAIN, "\\textmd": F.MAIN, "\\textsl": F.ITALIC, "\\textsc": F.MAIN,
}
const STYLES := {"\\displaystyle": 0, "\\textstyle": 1, "\\scriptstyle": 2, "\\scriptscriptstyle": 3}
const SPACES := {
	"\\,": THIN, "\\thinspace": THIN, "\\:": MED, "\\>": MED, "\\medspace": MED, "\\;": THICK, "\\thickspace": THICK, "\\!": -THIN, "\\negthinspace": -THIN,
	"\\negmedspace": -MED, "\\negthickspace": -THICK, "\\quad": 1.0, "\\qquad": 2.0, "\\enspace": 0.5, "\\enskip": 0.5, "\\ ": 0.25, "~": 0.25, "\\space": 0.25,
	"\\nobreakspace": 0.25,
}
const NAMES := ["arcsin", "arccos", "arctan", "arctg", "arcctg", "arg", "ch", "cos", "cosec", "cosh", "cot", "cotg", "coth", "csc", "ctg", "cth", "deg", "dim", "exp", "hom", "ker", "lg", "ln", "log", "sec", "sin", "sinh", "sh", "tan", "tanh", "tg", "th",
	"rank", "Rang", "spur", "tr", "Tr", "sgn", "sign", "grad", "rot", "div*", "curl", "im", "Kern", "Bild", "erf", "Var", "Cov", "diag", "span", "supp", "id"]
const NAMES_LIMITS := ["det", "gcd", "inf", "lim", "max", "min", "Pr", "sup", "argmax", "argmin", "ggT", "kgV", "lcm"]
const ACCENTS := {
	"\\hat": 0x5e, "\\tilde": 0x7e, "\\bar": 0x2c9, "\\vec": 0x20d7, "\\dot": 0x2d9, "\\ddot": 0xa8, "\\acute": 0x2ca, "\\grave": 0x2cb, "\\breve": 0x2d8,
	"\\check": 0x2c7, "\\mathring": 0x2da,
}
const WIDE := ["\\widehat", "\\widetilde", "\\overrightarrow", "\\overleftarrow", "\\overleftrightarrow", "\\underrightarrow", "\\underleftarrow", "\\underleftrightarrow", "\\Overrightarrow", "\\widecheck", "\\overline", "\\underline", "\\underbar", "\\cancel", "\\bcancel", "\\xcancel", "\\sout", "\\boxed", "\\fbox", "\\overbrace", "\\underbrace", "\\overbracket", "\\underbracket"]
const BIG := {"\\big": 1, "\\Big": 2, "\\bigg": 3, "\\Bigg": 4}
const ARROWS := {
	"\\xrightarrow": 0x2192, "\\xleftarrow": 0x2190, "\\xleftrightarrow": 0x2194, "\\xRightarrow": 0x21d2, "\\xLeftarrow": 0x21d0, "\\xLeftrightarrow": 0x21d4,
	"\\xmapsto": 0x21a6, "\\xhookrightarrow": 0x21aa, "\\xhookleftarrow": 0x21a9, "\\xlongequal": 0x3d, "\\xrightharpoonup": 0x21c0, "\\xrightharpoondown": 0x21c1,
}
## Names that stand for something else. #1 and #2 are what follows them.
const MACROS := {
	"\\neq": [0, "\\mathrel{\\@not=}"], "\\ne": [0, "\\mathrel{\\@not=}"], "≠": [0, "\\mathrel{\\@not=}"], "\\notin": [0, "\\mathrel{\\@not\\in}"], "∉": [0, "\\mathrel{\\@not\\in}"], "\\notni": [0, "\\mathrel{\\@not\\ni}"],
	"\\not": [1, "\\mathrel{\\@not #1}"], "\\iff": [0, "\\;\\Longleftrightarrow\\;"], "\\implies": [0, "\\;\\Longrightarrow\\;"], "\\impliedby": [0, "\\;\\Longleftarrow\\;"],
	"\\cdots": [0, "\\@cdots"], "\\dotsb": [0, "\\@cdots"], "\\dotsm": [0, "\\@cdots"], "\\dotsi": [0, "\\!\\@cdots"], "\\dotsc": [0, "\\ldots"], "\\dotso": [0, "\\ldots"], "\\dotsx": [0, "\\ldots\\,"],
	"\\vdots": [0, "{\\varvdots\\rule{0em}{1.4em}}"], "⋮": [0, "{\\varvdots\\rule{0em}{1.4em}}"], "\\imath": [0, "\\@imath"], "\\jmath": [0, "\\@jmath"],
	"\\R": [0, "\\mathbb{R}"], "\\N": [0, "\\mathbb{N}"], "\\Z": [0, "\\mathbb{Z}"], "\\Q": [0, "\\mathbb{Q}"], "\\C": [0, "\\mathbb{C}"], "\\K": [0, "\\mathbb{K}"], "\\F": [0, "\\mathbb{F}"], "\\P": [0, "\\mathbb{P}"], "\\E": [0, "\\mathbb{E}"],
	"\\reals": [0, "\\mathbb{R}"], "\\natnums": [0, "\\mathbb{N}"], "\\Complex": [0, "\\mathbb{C}"], "ℝ": [0, "\\mathbb{R}"], "ℕ": [0, "\\mathbb{N}"], "ℤ": [0, "\\mathbb{Z}"], "ℚ": [0, "\\mathbb{Q}"], "ℂ": [0, "\\mathbb{C}"],
	"\\coloneqq": [0, "\\mathrel{\\mathop{:}\\!\\!=}"], "\\coloneq": [0, "\\mathrel{\\mathop{:}\\!\\!=}"], "\\colonequals": [0, "\\mathrel{\\mathop{:}\\!\\!=}"], "≔": [0, "\\mathrel{\\mathop{:}\\!\\!=}"], "\\eqqcolon": [0, "\\mathrel{=\\!\\!\\mathop{:}}"], "≕": [0, "\\mathrel{=\\!\\!\\mathop{:}}"],
	"\\colon": [0, "\\mathpunct{:}\\,"], "\\vcentcolon": [0, "\\mathrel{:}"], "\\dblcolon": [0, "\\mathrel{::}"], "\\doteqdot": [0, "\\Doteq"],
	"\\limsup": [0, "\\operatorname*{lim\\,sup}"], "\\liminf": [0, "\\operatorname*{lim\\,inf}"], "\\injlim": [0, "\\operatorname*{inj\\,lim}"], "\\projlim": [0, "\\operatorname*{proj\\,lim}"],
	"\\varGamma": [0, "\\mathit{\\Gamma}"], "\\varDelta": [0, "\\mathit{\\Delta}"], "\\varTheta": [0, "\\mathit{\\Theta}"], "\\varLambda": [0, "\\mathit{\\Lambda}"], "\\varPi": [0, "\\mathit{\\Pi}"], "\\varSigma": [0, "\\mathit{\\Sigma}"], "\\varPhi": [0, "\\mathit{\\Phi}"], "\\varPsi": [0, "\\mathit{\\Psi}"], "\\varOmega": [0, "\\mathit{\\Omega}"],
	"\\bmod": [0, "\\mathbin{\\mathrm{mod}}"], "\\mod": [1, "\\quad\\mathrm{mod}\\;#1"], "\\pmod": [1, "\\quad(\\mathrm{mod}\\;#1)"], "\\pod": [1, "\\quad(#1)"],
	"\\ket": [1, "\\left|#1\\right\\rangle"], "\\bra": [1, "\\left\\langle#1\\right|"], "\\braket": [1, "\\left\\langle#1\\right\\rangle"], "\\abs": [1, "\\left|#1\\right|"], "\\norm": [1, "\\left\\|#1\\right\\|"], "\\set": [1, "\\left\\{#1\\right\\}"], "\\Set": [1, "\\left\\{#1\\right\\}"],
	"\\dv": [2, "\\frac{\\mathrm{d}#1}{\\mathrm{d}#2}"], "\\pdv": [2, "\\frac{\\partial #1}{\\partial #2}"], "\\dd": [0, "\\,\\mathrm{d}"], "\\degree": [0, "{}^\\circ"], "\\celsius": [0, "{}^\\circ\\mathrm{C}"],
	"\\llbracket": [0, "\\mathopen{[\\![}"], "\\rrbracket": [0, "\\mathclose{]\\!]}"], "⟦": [0, "\\mathopen{[\\![}"], "⟧": [0, "\\mathclose{]\\!]}"], "\\mathstrut": [0, "\\vphantom{(}"], "\\lt": [0, "<"], "\\gt": [0, ">"], "\\euro": [0, "\\text{€}"],
	"\\darr": [0, "\\downarrow"], "\\uarr": [0, "\\uparrow"], "\\larr": [0, "\\leftarrow"], "\\rarr": [0, "\\rightarrow"], "\\harr": [0, "\\leftrightarrow"], "\\rArr": [0, "\\Rightarrow"], "\\lArr": [0, "\\Leftarrow"], "\\hArr": [0, "\\Leftrightarrow"], "\\lang": [0, "\\langle"], "\\rang": [0, "\\rangle"],
	"\\infin": [0, "\\infty"], "\\empty": [0, "\\emptyset"], "\\exist": [0, "\\exists"], "\\isin": [0, "\\in"], "\\sub": [0, "\\subset"], "\\sube": [0, "\\subseteq"], "\\plusmn": [0, "\\pm"], "\\sdot": [0, "\\cdot"], "\\weierp": [0, "\\wp"], "\\real": [0, "\\Re"], "\\image": [0, "\\Im"], "\\thetasym": [0, "\\vartheta"],
	"\\intercal": [0, "\\top"], "\\mapsfrom": [0, "\\mathrel{\\leftarrow\\!\\!\\!\\shortmid}"], "\\dddot": [1, "\\overset{...}{#1}"], "\\Alpha": [0, "\\mathrm{A}"], "\\Beta": [0, "\\mathrm{B}"], "\\Epsilon": [0, "\\mathrm{E}"], "\\Zeta": [0, "\\mathrm{Z}"], "\\Eta": [0, "\\mathrm{H}"], "\\Iota": [0, "\\mathrm{I}"], "\\Kappa": [0, "\\mathrm{K}"], "\\Mu": [0, "\\mathrm{M}"], "\\Nu": [0, "\\mathrm{N}"], "\\Omicron": [0, "\\mathrm{O}"], "\\Rho": [0, "\\mathrm{P}"], "\\Tau": [0, "\\mathrm{T}"], "\\Chi": [0, "\\mathrm{X}"],
	"²": [0, "^2"], "³": [0, "^3"], "¹": [0, "^1"], "⁻": [0, "^-"], "₀": [0, "_0"], "₁": [0, "_1"], "₂": [0, "_2"], "₃": [0, "_3"],
}
const IGNORED := ["\\limits", "\\nolimits", "\\relax", "\\nonumber", "\\notag", "\\allowbreak", "\\nobreak", "\\break", "\\displaylimits", "\\null", "\\noindent", "\\centering", "\\protect", "\\hfill", "\\hfil",
	"\\tiny", "\\scriptsize", "\\footnotesize", "\\small", "\\normalsize", "\\large", "\\Large", "\\LARGE", "\\huge", "\\Huge"]
const COLORS := {
	"red": Color(0.85, 0.15, 0.15), "blue": Color(0.1, 0.3, 0.9), "green": Color(0.1, 0.55, 0.2), "orange": Color(0.95, 0.5, 0.05), "purple": Color(0.5, 0.15, 0.65), "violet": Color(0.5, 0.15, 0.65), "gray": Color(0.5, 0.5, 0.5), "grey": Color(0.5, 0.5, 0.5), "black": Color.BLACK, "white": Color.WHITE,
	"teal": Color(0.0, 0.5, 0.5), "cyan": Color(0.0, 0.65, 0.8), "magenta": Color(0.85, 0.1, 0.6), "brown": Color(0.55, 0.35, 0.15), "yellow": Color(0.85, 0.7, 0.0), "pink": Color(0.95, 0.45, 0.65), "lime": Color(0.45, 0.75, 0.1), "olive": Color(0.5, 0.5, 0.0),
}

static var _symbols := {}                # name -> [kind, extra font, character]
static var _names := {}                  # names inside of text
static var _sizes: Array = []            # per font: character -> [depth, height, slant, accent, width]
static var _fonts: Array = []
static var _done := {}                   # finished formulas


## A piece of a finished formula.
class Box:
	var w := 0.0
	var h := 0.0                         # above the baseline
	var d := 0.0                         # below it
	var it := 0.0                        # how far a slanted letter leans out at the top
	var sk := 0.0
	var cls := C.ORD
	var one := false                     # a single letter
	var sole := -1                       # what the only sign in it is, when it is only one: a + in color stays a +
	var bad := false                     # something in it wasn't understood
	var items: Array = []
	var made: Array = []                 # its letters as meshes: [size, [[picture, mesh], ...], letters that are not in them], the last two sizes
	# Only while it is being edited, see opened():
	var stops: Array = []                # the places for the caret: [from, to, x, y, size, row, empty, above, below, text]
	var loose: Array = []                # [from, to] of what stands without { } where they belong

	func put(b: Box, dx: float, dy := 0.0) -> void:
		for s: Array in b.stops:
			var c := s.duplicate()
			c[2] += dx
			c[3] += dy
			stops.append(c)
		for i: Array in b.items:
			var c := i.duplicate()
			if i[0] == LINE:
				var pts := PackedVector2Array()
				for p: Vector2 in i[1]:
					pts.append(p + Vector2(dx, dy))
				c[1] = pts
			else:
				c[1] += dx
				c[2] += dy
			items.append(c)
		h = maxf(h, b.h - dy)
		d = maxf(d, b.d + dy)
		bad = bad or b.bad

	# The same in another size
	func scaled(q: float) -> Box:
		var out := Box.new()
		for i: Array in items:
			var c := i.duplicate()
			match i[0]:
				LINE:
					var pts := PackedVector2Array()
					for p: Vector2 in i[1]:
						pts.append(p * q)
					c[1] = pts
					c[2] *= q
				BAR:
					for n in range(1, 5):
						c[n] *= q
				_:
					for n in range(1, 4):
						c[n] *= q
			out.items.append(c)
		for s: Array in stops:
			var c := s.duplicate()
			for n: int in [2, 3, 4, 7, 8]:
				c[n] *= q
			out.stops.append(c)
		out.w = w * q
		out.h = h * q
		out.d = d * q
		out.it = it * q
		out.sk = sk * q
		out.cls = cls
		out.sole = sole
		out.bad = bad
		return out

	func bar(x: float, top: float, width: float, height: float, col: Variant) -> void:
		items.append([BAR, x, top, width, height, col])
		h = maxf(h, -top)
		d = maxf(d, top + height)


## How a piece is to be set: its size, font and color.
class Env:
	var style := 0                       # 0 display, 1 text, 2 script, 3 scriptscript
	var cramped := false
	var font := -1
	var col: Variant = null

	func with(p_style: int, p_cramped := false) -> Env:
		var e := Env.new()
		e.style = p_style
		e.cramped = cramped or p_cramped
		e.font = font
		e.col = col
		return e

	func scale() -> float:
		return SCALE[style]

	func size() -> int:
		return maxi(0, style - 1)


# ================================================================ For the rest of the app

## The finished formula, or null if there is none. bad says that something wasn't understood.
static func box(src: String, display: bool) -> Box:
	var key := ("D" if display else "T") + src
	if _done.has(key):
		return _done[key]
	_load()
	var p := new()
	p._s = p._own_macros(src)
	var list: Array = p._list([])
	if p._i < p._s.length():
		p._bad = true
	var e := Env.new()
	e.style = 0 if display else 1
	var b: Box = p._row(list, e)
	b.bad = b.bad or p._bad
	if _done.size() > 600:
		_done.clear()
	_done[key] = b
	return b


## A formula that is being edited: with the places for the caret, and room for what is still missing.
static func opened(src: String, display: bool) -> Box:
	_load()
	var p := new()
	p._s = src
	p._mark = true
	var list: Array = p._list([])
	if p._i < p._s.length():
		p._bad = true
	var e := Env.new()
	e.style = 0 if display else 1
	var b: Box = p._row(list, e)
	b.bad = b.bad or p._bad
	b.loose = p._loose
	return b


## What a sign or \name is: "b" operator, "r" relation, "p" comma, "o" and "c" brackets, "O" big sign, "" unknown
static func kind_of(t: String) -> String:
	_load()
	return str(_symbols[t][0]) if _symbols.has(t) else ""


static func font(at: int) -> Font:
	_load()
	if _fonts[at] == null:
		var path := "res://fonts/math/KaTeX_%s.ttf" % Data.FONTS[at]
		_fonts[at] = load(path) if ResourceLoader.exists(path) else ThemeDB.fallback_font
	return _fonts[at]


## Draws a formula with its baseline at the origin of xform. em is its size there, px how many pixels one unit has.
static func draw(on: CanvasItem, xform: Transform2D, b: Box, em: float, px: float, col: Color, dark := Callable(), sharp := 0.0) -> void:
	# sharp: how many pixels one unit has where it is drawn, px: on the screen
	var want := em * px
	var raster := NoteText.raster(em * (sharp if sharp > 0.0 else px * NoteText.density(on) / maxf(1.0, on.get_window().content_scale_factor)))
	var thin := 1.1 * NoteText.coarse * raster / maxf(0.01, want)        # a pixel, and a little more so that none falls between two
	on.draw_set_transform_matrix(xform * Transform2D.IDENTITY.scaled(Vector2.ONE * (em / raster)))
	var made := _letters(b, raster)
	var list := b.items
	if not made.is_empty():
		var rid := on.get_canvas_item()
		for m: Array in made[1]:
			RenderingServer.canvas_item_add_mesh(rid, (m[1] as ArrayMesh).get_rid(), Transform2D.IDENTITY, col, m[0])
		list = made[2]
	for i: Array in list:
		var c: Color = col if i[-1] == null else i[-1]
		if i[-1] != null and dark.is_valid():
			c = dark.call(c)
		match i[0]:
			LETTER:
				on.draw_char(font(i[4]) if i[4] >= 0 else NoteText.get_styled_font(false, false, "lora"), Vector2(i[1], i[2]) * raster, String.chr(i[5]), maxi(1, roundi(i[3] * raster)), c, 1.0)
			BAR:
				var r := Rect2(i[1] * raster, i[2] * raster, i[3] * raster, i[4] * raster)
				if r.size.y < thin and r.size.x > thin:
					r = Rect2(r.position.x, r.get_center().y - thin * 0.5, r.size.x, thin)
				if r.size.x < thin and r.size.y > thin:
					r = Rect2(r.get_center().x - thin * 0.5, r.position.y, thin, r.size.y)
				on.draw_rect(r, c)
			LINE:
				var pts := PackedVector2Array()
				for q: Vector2 in i[1]:
					pts.append(q * raster)
				on.draw_polyline(pts, c, maxf(thin, i[2] * raster), true)


static var _glyphs := {}                 # [font, size, letter] -> [picture, where in it, place, size]
static var _made_in := -1                # the frame, and how long meshes were made in it
static var _made_usec := 0
const MAKE_USEC := 2500


# The letters of a formula in one size as meshes, one for each picture of letters. A formula is drawn with a few
# calls then instead of one for every letter. [] when there was no time for it in this frame.
static func _letters(b: Box, raster: int) -> Array:
	if not b.made.is_empty():
		if b.made[0][0] == raster:
			return b.made[0]
		if b.made.size() > 1 and b.made[1][0] == raster:
			b.made.reverse()
			return b.made[0]
	if b.items.size() < 4:
		return []
	var frame := Engine.get_process_frames()
	if frame != _made_in:
		_made_in = frame
		_made_usec = 0
	if _made_usec > MAKE_USEC:
		return []
	var t0 := Time.get_ticks_usec()
	# New letters are all painted first, the picture they are in goes to the graphics chip once then.
	var ts := TextServerManager.get_primary_interface()
	for i: Array in b.items:
		if i[0] == LETTER and i[-1] == null and i[4] >= 0:
			var size := maxi(1, roundi(i[3] * raster))
			if not _glyphs.has(Vector3i(i[4], size, i[5])):
				var rids := font(i[4]).get_rids()
				if not rids.is_empty():
					ts.font_render_glyph(rids[0], Vector2i(size, 0), ts.font_get_glyph_index(rids[0], size, i[5], 0))
	var by := {}
	var rest: Array = []
	for i: Array in b.items:
		if i[0] != LETTER or i[-1] != null or i[4] < 0:
			rest.append(i)
			continue
		var g := _glyph(i[4], maxi(1, roundi(i[3] * raster)), i[5])
		if g.is_empty():
			rest.append(i)
			continue
		if not by.has(g[0]):
			by[g[0]] = [PackedVector2Array(), PackedVector2Array(), PackedInt32Array()]
		var to: Array = by[g[0]]
		var at := Vector2(i[1] * raster, i[2] * raster) + (g[2] as Vector2)
		var s: Vector2 = g[3]
		var uv: Rect2 = g[1]
		var n: int = to[0].size()
		to[0].append_array([at, at + Vector2(s.x, 0.0), at + s, at + Vector2(0.0, s.y)])
		to[1].append_array([uv.position, Vector2(uv.end.x, uv.position.y), uv.end, Vector2(uv.position.x, uv.end.y)])
		to[2].append_array([n, n + 1, n + 2, n, n + 2, n + 3])
	var meshes: Array = []
	for tex: RID in by:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = by[tex][0]
		a[Mesh.ARRAY_TEX_UV] = by[tex][1]
		a[Mesh.ARRAY_INDEX] = by[tex][2]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
		meshes.append([tex, m])
	var out := [raster, meshes, rest]
	b.made = [out] + b.made.slice(0, 1)
	_made_usec += Time.get_ticks_usec() - t0
	return out


static func forget() -> void:
	_glyphs.clear()


static func _glyph(f: int, size: int, letter: int) -> Array:
	var key := Vector3i(f, size, letter)
	if _glyphs.has(key):
		return _glyphs[key]
	var out := []
	var rids := font(f).get_rids()
	if not rids.is_empty():
		var ts := TextServerManager.get_primary_interface()
		var rid: RID = rids[0]
		var g := ts.font_get_glyph_index(rid, size, letter, 0)
		var s := Vector2i(size, 0)
		if g > 0:
			var tex := ts.font_get_glyph_texture_rid(rid, s, g)
			var full := ts.font_get_glyph_texture_size(rid, s, g)
			if tex.is_valid() and full.x > 0.0 and full.y > 0.0:
				var uv := ts.font_get_glyph_uv_rect(rid, s, g)
				out = [tex, Rect2(uv.position / full, uv.size / full), ts.font_get_glyph_offset(rid, s, g), ts.font_get_glyph_size(rid, s, g)]
	_glyphs[key] = out
	return out


## Whether a text is a formula without the usual $ around it.
static func is_bare(t: String) -> bool:
	t = t.strip_edges()
	if t.length() < 3 or t.length() > 4000 or "$" in t or not "\\" in t or "\n\n" in t or "](" in t or "`" in t:
		return false
	if t.begins_with("\\begin{") and t.contains("\\end{"):
		return true
	var re := RegEx.create_from_string("\\\\(text|mathrm|operatorname|textbf|mbox)\\*?\\s*\\{[^}]*\\}|\\\\(begin|end)\\{[^}]*\\}")
	var rest := re.sub(t, " ", true)
	var cmds := RegEx.create_from_string("\\\\[a-zA-Z]+").search_all(rest)
	if cmds.is_empty() and rest == t:
		return false
	_load()
	for m in cmds:
		if not _known(m.get_string()):
			return false
	rest = RegEx.create_from_string("\\\\[a-zA-Z]+").sub(rest, " ", true)
	# Words mean that this is a sentence.
	return RegEx.create_from_string("[A-Za-zÄÖÜäöüß]{4,}").search(rest) == null and RegEx.create_from_string("[A-Za-zäöü]{2,} [A-Za-zäöü]{2,}").search(rest) == null


static func _known(c: String) -> bool:
	return _symbols.has(c) or MACROS.has(c) or FONT_CMDS.has(c) or OLD_FONTS.has(c) or TEXT_CMDS.has(c) or STYLES.has(c) or SPACES.has(c) or c.substr(1) in NAMES or c.substr(1) in NAMES_LIMITS or ACCENTS.has(c) or c in WIDE or ARROWS.has(c) or c in IGNORED \
		or c in ["\\frac", "\\dfrac", "\\tfrac", "\\cfrac", "\\binom", "\\dbinom", "\\tbinom", "\\sqrt", "\\left", "\\right", "\\middle", "\\begin", "\\end", "\\overset", "\\underset", "\\stackrel", "\\operatorname", "\\color", "\\textcolor", "\\scalebox", "\\tag", "\\label", "\\hspace", "\\phantom", "\\mathop", "\\mathrel", "\\mathbin", "\\mathord", "\\substack", "\\bigl", "\\bigr", "\\big", "\\Big", "\\Bigl", "\\Bigr", "\\bigg", "\\Bigg", "\\biggl", "\\biggr", "\\Biggl", "\\Biggr"]


static func _load() -> void:
	if not _symbols.is_empty():
		return
	for l: String in Data.SYMBOLS.split("\n", false):
		var p := l.split(" ")
		_symbols[p[0]] = [p[1][0], p[1][1] == "A", p[2].unicode_at(0)]
	for l: String in Data.TEXT.split("\n", false):
		var p := l.split(" ")
		_names[p[0]] = p[1]
	for f: String in Data.SIZES:
		var d := {}
		for e: String in f.split(" "):
			var n := e.split(",")
			d[int(n[0])] = [int(n[1]) * 0.001, int(n[2]) * 0.001, int(n[3]) * 0.001, int(n[4]) * 0.001, int(n[5]) * 0.001]
		_sizes.append(d)
	_fonts.resize(Data.FONTS.size())


# ================================================================ Reading

var _s := ""
var _i := 0
var _bad := false
var _deep := 0


# \newcommand and \def at the start, the simple way: by replacing the name.
func _own_macros(src: String) -> String:
	if not ("\\newcommand" in src or "\\def" in src or "\\DeclareMathOperator" in src or "\\renewcommand" in src):
		return src
	var re := RegEx.create_from_string("\\\\(?:re)?newcommand\\*?\\s*\\{?(\\\\[a-zA-Z]+)\\}?\\s*\\{((?:[^{}]|\\{[^{}]*\\})*)\\}|\\\\def\\s*(\\\\[a-zA-Z]+)\\s*\\{((?:[^{}]|\\{[^{}]*\\})*)\\}|\\\\DeclareMathOperator\\*?\\s*\\{(\\\\[a-zA-Z]+)\\}\\s*\\{([^{}]*)\\}")
	var own := {}
	for m in re.search_all(src):
		for g in [1, 3, 5]:
			if m.get_string(g) != "":
				own[m.get_string(g)] = m.get_string(g + 1) if g != 5 else "\\operatorname{%s}" % m.get_string(6)
	src = re.sub(src, "", true)
	for n: String in own:
		src = RegEx.create_from_string("\\" + n + "(?![a-zA-Z])").sub(src, ("{" + str(own[n]) + "}").replace("\\", "\\\\").replace("$", "\\$"), true)
	return src


func _skip() -> void:
	while _i < _s.length():
		var ch := _s[_i]
		if ch == "%":
			while _i < _s.length() and _s[_i] != "\n":
				_i += 1
		elif ch in " \t\n\r":
			_i += 1
		else:
			return


# The next sign or \name, without taking it.
func _peek() -> String:
	_skip()
	if _i >= _s.length():
		return ""
	if _s[_i] != "\\":
		return _s[_i]
	var e := _i + 1
	while e < _s.length() and (_s[e] >= "a" and _s[e] <= "z" or _s[e] >= "A" and _s[e] <= "Z" or _s[e] == "@"):
		e += 1
	return _s.substr(_i, maxi(2, e - _i))


func _take() -> String:
	var t := _peek()
	_i += t.length()
	return t


# Everything up to one of the ends, which stays.
var _mark := false
var _loose: Array = []
var _rows_n := 0


func _spot(from: int, row: int) -> Dictionary:
	_skip()
	return {"t": "mark", "a": from, "z": _i, "row": row, "e": false}


func _list(ends: Array) -> Array:
	var out: Array = []
	_rows_n += 1
	var row := _rows_n
	var was := _i
	_deep += 1
	if _deep > 60:
		_bad = true
		_i = _s.length()
	while true:
		var t := _peek()
		if _mark:
			out.append(_spot(was, row))
		if t == "" or t == "}" or t in ends:
			if _mark:
				out[-1]["e"] = out.size() == 1
			break
		if t in ["\\over", "\\choose", "\\atop"]:
			_take()
			out = [{"t": "frac", "a": out, "b": _list(ends), "line": t == "\\over", "l": "(" if t == "\\choose" else "", "r": ")" if t == "\\choose" else "", "st": -1}]
			break
		var n: Variant = _atom(ends)
		if n is Array:
			out.append_array(n)
		elif n != null:
			out.append(n)
		was = _i
	_deep -= 1
	return out


# { ... } or a single sign
func _arg() -> Array:
	var t := _peek()
	if t == "{":
		_take()
		var l := _list([])
		if _peek() == "}":
			_take()
		else:
			_bad = true
		return l
	if t == "" or t == "}":
		_bad = true
		return []
	var from := _i
	var n: Variant = _nucleus(_take(), [])
	if _mark:
		_loose.append([from, _i])
	return n if n is Array else ([n] if n != null else [])


# [ ... ] or null
func _option() -> Variant:
	if _peek() != "[":
		return null
	_take()
	var l := _list(["]"])
	if _peek() == "]":
		_take()
	return l


# { ... } as it was written
func _raw() -> String:
	if _peek() != "{":
		return _take()
	_i += 1
	var from := _i
	var open := 1
	while _i < _s.length():
		if _s[_i] == "\\":
			_i += 1
		elif _s[_i] == "{":
			open += 1
		elif _s[_i] == "}":
			open -= 1
			if open == 0:
				_i += 1
				return _s.substr(from, _i - from - 1)
		_i += 1
	_bad = true
	return _s.substr(from)


func _atom(ends: Array) -> Variant:
	var t := _take()
	var base: Variant = null
	if not t in ["^", "_", "'", "’", "′"]:
		base = _nucleus(t, ends)
		if base is Array:
			if base.is_empty() or _peek() not in ["^", "_", "'"]:
				return base
			var last: Variant = base.pop_back()
			var more: Variant = _scripts(last)
			base.append(more)
			return base
		if base == null or base["t"] in ["space", "style", "ink"]:
			return base
	else:
		_i -= t.length()
	return _scripts(base)


func _scripts(base: Variant) -> Variant:
	var up: Variant = null
	var low: Variant = null
	var primes := 0
	var limits := -1
	while true:
		var t := _peek()
		if t == "\\limits":
			limits = 1
		elif t == "\\nolimits":
			limits = 0
		elif t in ["'", "’", "′"]:
			primes += 1
		elif t == "^" and up == null:
			_take()
			up = _arg()
			continue
		elif t == "_" and low == null:
			_take()
			low = _arg()
			continue
		elif MACROS.has(t) and str(MACROS[t][1]).length() == 2 and str(MACROS[t][1])[0] in "^_":
			# ² and the like
			_take()
			var n := [_sign(str(MACROS[t][1])[1])]
			if str(MACROS[t][1])[0] == "^":
				up = (up if up != null else []) + n
			else:
				low = (low if low != null else []) + n
			continue
		else:
			break
		_take()
	if primes > 0:
		var p := []
		for k in primes:
			p.append({"t": "sym", "k": "t", "c": 0x2032, "f": F.MAIN})
		up = p + (up if up != null else [])
	if up == null and low == null:
		if limits >= 0 and base != null:
			base["lim"] = limits
		return base
	return {"t": "scr", "b": base, "up": up, "low": low, "lim": limits}


# Text in which every sign stands for itself
static func _is_plain(t: String) -> bool:
	var i := 0
	while i < t.length():
		if t[i] == "\\":
			if i + 1 >= t.length() or not t[i + 1] in "%#&_":
				return false
			i += 1
		elif t[i] in "$#{}&^_~%":
			return false
		i += 1
	return not ("--" in t or "``" in t or "''" in t)


func _sign(t: String) -> Dictionary:
	var s: Array = _symbols.get(t, [])
	if s.is_empty():
		return {"t": "sym", "k": "t", "c": t.unicode_at(0), "f": F.MAIN}
	return {"t": "sym", "k": s[0], "c": s[2], "f": F.AMS if s[1] else F.MAIN}


func _grp(l: Array, cls := C.ORD) -> Dictionary:
	return {"t": "grp", "b": l, "cls": cls}


# Reads what a piece of LaTeX stands for.
func _inside(src: String) -> Array:
	var was := [_s, _i, _mark]
	_s = src
	_i = 0
	_mark = false
	var l := _list([])
	_s = was[0]
	_i = was[1]
	_mark = was[2]
	return l


func _nucleus(t: String, ends: Array) -> Variant:
	if t == "{":
		var l := _list([])
		if _peek() == "}":
			_take()
		else:
			_bad = true
		return _grp(l)
	if MACROS.has(t):
		var m: Array = MACROS[t]
		var src: String = m[1]
		for k in m[0]:
			_skip()
			var a := "{%s}" % _raw()
			src = src.replace("#%d" % (k + 1), a if a.length() != 3 and not a.begins_with("{\\") else a.substr(1, a.length() - 2))
		var l := _inside(src)
		return l[0] if l.size() == 1 else l
	if SPACES.has(t):
		return {"t": "space", "w": SPACES[t]}
	if t == "\\@not":
		return {"t": "sym", "k": "r", "c": 0xe020, "f": F.MAIN}
	if _symbols.has(t) and not t in ["\\text"]:
		if _symbols[t][0] != "a":
			return _sign(t)
	if STYLES.has(t):
		return {"t": "style", "st": STYLES[t]}
	if FONT_CMDS.has(t):
		return {"t": "font", "f": FONT_CMDS[t], "b": _arg()}
	if OLD_FONTS.has(t):
		return {"t": "font", "f": OLD_FONTS[t], "b": _list(ends)}
	if TEXT_CMDS.has(t):
		var n := {"t": "text", "s": "", "f": TEXT_CMDS[t], "at": -1}
		if _peek() == "{":
			n["at"] = _i + 1
		n["s"] = _raw()
		_rows_n += 1
		n["row"] = _rows_n
		if not _mark or not _is_plain(n["s"]):
			n["at"] = -1
		return n
	if ACCENTS.has(t):
		return {"t": "acc", "c": ACCENTS[t], "b": _arg()}
	if t in WIDE:
		return {"t": "wide", "n": t, "b": _arg()}
	if ARROWS.has(t):
		var below: Variant = _option()
		return {"t": "arrow", "c": ARROWS[t], "up": _arg(), "low": below if below != null else []}
	if t in IGNORED:
		return null
	if t.length() > 1 and (t.substr(1) in NAMES or t.substr(1) in NAMES_LIMITS):
		return {"t": "name", "s": t.substr(1).replace("arg", "arg ") if t in ["\\argmax", "\\argmin"] else t.substr(1), "lims": t.substr(1) in NAMES_LIMITS}
	match t:
		"\\frac", "\\dfrac", "\\tfrac", "\\cfrac":
			var a := _arg()
			return {"t": "frac", "a": a, "b": _arg(), "line": true, "l": "", "r": "", "st": {"\\dfrac": 0, "\\tfrac": 1, "\\cfrac": 0}.get(t, -1), "strut": t == "\\cfrac"}
		"\\binom", "\\dbinom", "\\tbinom":
			var a := _arg()
			return {"t": "frac", "a": a, "b": _arg(), "line": false, "l": "(", "r": ")", "st": {"\\dbinom": 0, "\\tbinom": 1}.get(t, -1)}
		"\\sqrt":
			var n: Variant = _option()
			return {"t": "root", "n": n, "b": _arg()}
		"\\left":
			var parts: Array = [_delim()]
			while true:
				parts.append(_list(["\\right", "\\middle"]))
				var n := _peek()
				if n in ["\\right", "\\middle"]:
					_take()
					parts.append(_delim())
					if n == "\\right":
						break
				else:
					_bad = true
					parts.append(".")
					break
			return {"t": "lr", "p": parts}
		"\\big", "\\Big", "\\bigg", "\\Bigg", "\\bigl", "\\Bigl", "\\biggl", "\\Biggl", "\\bigr", "\\Bigr", "\\biggr", "\\Biggr", "\\bigm", "\\Bigm", "\\biggm", "\\Biggm":
			var end := t[-1]
			var name := t if BIG.has(t) else t.left(-1)
			return {"t": "big", "n": BIG[name], "d": _delim(), "cls": C.ORD if BIG.has(t) else (C.OPEN if end == "l" else (C.CLOSE if end == "r" else C.REL))}
		"\\operatorname", "\\mathop":
			var star := _peek() == "*"
			if star:
				_take()
			if t == "\\mathop":
				return {"t": "grp", "b": _arg(), "cls": C.OP, "lims": true}
			return {"t": "font", "f": F.MAIN, "b": _arg(), "cls": C.OP, "lims": star}
		"\\mathrel": return _grp(_arg(), C.REL)
		"\\mathbin": return _grp(_arg(), C.BIN)
		"\\mathord": return _grp(_arg(), C.ORD)
		"\\mathopen": return _grp(_arg(), C.OPEN)
		"\\mathclose": return _grp(_arg(), C.CLOSE)
		"\\mathpunct": return _grp(_arg(), C.PUNCT)
		"\\mathinner": return _grp(_arg(), C.INNER)
		"\\overset", "\\stackrel":
			var a := _arg()
			return {"t": "stack", "up": a, "low": null, "b": _arg(), "rel": t == "\\stackrel"}
		"\\underset":
			var a := _arg()
			return {"t": "stack", "up": null, "low": a, "b": _arg(), "rel": false}
		"\\color":
			var c: Variant = _color(_raw())
			return {"t": "ink", "c": c}
		"\\textcolor":
			var c: Variant = _color(_raw())
			return {"t": "col", "c": c, "b": _arg()}
		"\\scalebox":
			var k := clampf(_raw().to_float(), 0.2, 5.0)
			return {"t": "scale", "k": k, "b": _arg()}
		"\\colorbox", "\\bbox":
			_raw()
			return _grp(_arg())
		"\\phantom", "\\hphantom", "\\vphantom", "\\smash", "\\mathllap", "\\mathrlap", "\\mathclap", "\\llap", "\\rlap", "\\clap":
			_option()
			return {"t": "ghost", "n": t, "b": _arg()}
		"\\rule":
			_option()
			var w := _length(_raw())
			return {"t": "rule", "w": w, "h": _length(_raw())}
		"\\hspace", "\\hskip", "\\kern", "\\mkern", "\\mskip", "\\mspace":
			if _peek() == "*":
				_take()
			if _peek() == "{":
				return {"t": "space", "w": _length(_raw())}
			var m := RegEx.create_from_string("^\\s*-?[0-9.]*\\s*[a-z]{2}").search(_s.substr(_i))
			if m == null:
				return null
			_i += m.get_string().length()
			return {"t": "space", "w": _length(m.get_string())}
		"\\vspace", "\\label", "\\ref", "\\cite", "\\setlength":
			_raw()
			return null
		"\\tag":
			var star := _peek() == "*"
			if star:
				_take()
			var s := _raw()
			return [{"t": "space", "w": 2.0}, {"t": "text", "s": s if star else "(%s)" % s, "f": F.MAIN}]
		"\\substack":
			_i -= 0
			if _peek() == "{":
				_take()
			var a := _rows("substack", ["}"])
			if _peek() == "}":
				_take()
			return a
		"\\dots":
			var n := _peek()
			var mid: bool = _symbols.has(n) and _symbols[n][0] in "br" or n in ["\\cdot", "\\int", "\\sum", "\\neq"]
			return _sign("\\@cdots" if mid else "\\ldots")
		"\\raisebox":
			_raw()
			return {"t": "text", "s": _raw(), "f": -1}
		"\\mathchoice":
			var a := _arg()
			var b := _arg()
			_arg()
			_arg()
			return {"t": "grp", "b": a if a == b else b, "cls": C.ORD}
		"\\begin":
			return _environment(_raw())
		"\\end", "\\right", "\\middle":
			_bad = true
			if t == "\\end":
				_raw()
			else:
				_delim()
			return null
		"&", "\\\\", "\\cr", "\\hline", "\\newline":
			return {"t": "space", "w": 1.0} if t in ["\\\\", "\\newline"] else null
		"$", "#", "\"":
			return _sign("\\$") if t == "$" else null
	if t != "\\" and (t.length() == 1 or t.length() == 2 and t.unicode_at(0) > 0xd7ff):      # not a \ whose name is still being typed
		# Letters like ä have no place in formulas, but people write them.
		return {"t": "text", "s": t, "f": F.MAIN}
	_bad = true
	return {"t": "col", "c": BAD, "b": [{"t": "text", "s": t.replace("\\", "\\textbackslash "), "f": F.MONO}]}


func _delim() -> String:
	var t := _take()
	if t in ["{", ""]:
		_bad = true
		return "."
	return t


static func _color(s: String) -> Variant:
	s = s.strip_edges()
	if COLORS.has(s.to_lower()):
		return COLORS[s.to_lower()]
	return Color.html(s) if Color.html_is_valid(s) else null


# 1em, 3pt, 18mu and so on
static func _length(s: String) -> float:
	const UNITS := {"em": 1.0, "ex": XH, "pt": 0.1, "mu": 1.0 / 18.0, "cm": 2.845, "mm": 0.2845, "in": 7.227, "px": 0.075, "pc": 1.2}
	s = s.strip_edges().replace(" ", "")
	return clampf(s.left(-2).to_float() * UNITS.get(s.right(2), 0.0), -20.0, 60.0)


const FENCES := {"pmatrix": ["(", ")"], "bmatrix": ["[", "]"], "Bmatrix": ["\\{", "\\}"], "vmatrix": ["|", "|"], "Vmatrix": ["\\|", "\\|"], "cases": ["\\{", "."], "dcases": ["\\{", "."], "rcases": [".", "\\}"], "drcases": [".", "\\}"]}


func _environment(name: String) -> Variant:
	var plain := name.replace("*", "")
	var cols := ""
	if plain in ["array", "subarray", "tabular"]:
		_option()
		cols = _raw()
	elif plain in ["alignat", "alignedat"]:
		_raw()
	elif plain in ["matrix", "pmatrix", "bmatrix", "Bmatrix", "vmatrix", "Vmatrix"] and _peek() == "[":
		_i += 1
		cols = _s.substr(_i, 1)
		_option_end()
	elif plain in ["aligned", "gathered"] and _peek() == "[":
		_i += 1
		_option_end()
	if plain in ["equation", "math", "displaymath", "document"]:
		var l := _list(["\\end"])
		_close_env()
		return _grp(l)
	if not (plain in ["matrix", "smallmatrix", "array", "subarray", "tabular", "aligned", "align", "alignat", "alignedat", "split", "gather", "gathered", "multline", "eqnarray", "flalign", "CD"] or FENCES.has(plain)):
		_bad = true
	var a := _rows(plain, ["\\end"])
	a["cols"] = cols
	_close_env()
	if FENCES.has(plain):
		return {"t": "lr", "p": [FENCES[plain][0], [a], FENCES[plain][1]]}
	return a


func _option_end() -> void:
	while _i < _s.length() and _s[_i] != "]":
		_i += 1
	_i += 1


func _close_env() -> void:
	if _peek() == "\\end":
		_take()
		_raw()
	else:
		_bad = true


func _rows(kind: String, ends: Array) -> Dictionary:
	var rows: Array = [[]]
	var gaps: Array = []
	var lines := {}                      # above which rows there is a line
	var stops := ends + ["&", "\\\\", "\\cr", "\\hline", "\\newline", "\\tabularnewline"]
	while true:
		while _peek() in ["\\hline", "\\hdashline", "\\toprule", "\\midrule", "\\bottomrule"]:
			_take()
			lines[rows.size() - 1] = true
		rows[-1].append(_list(stops))
		var t := _peek()
		if t == "&":
			_take()
		elif t in ["\\\\", "\\cr", "\\newline", "\\tabularnewline"]:
			_take()
			var gap := 0.0
			if _i < _s.length() and _s[_i] == "[":
				var e := _s.find("]", _i)
				if e > 0 and RegEx.create_from_string("^-?[0-9.]+ *[a-z]{2}$").search(_s.substr(_i + 1, e - _i - 1)) != null:
					gap = _length(_s.substr(_i + 1, e - _i - 1))
					_i = e + 1
			gaps.append(gap)
			rows.append([])
		elif t == "\\hline":
			continue
		else:
			break
	# A last empty row only comes from a line break at the end.
	if not _mark and rows.size() > 1 and rows[-1].size() == 1 and (rows[-1][0] as Array).is_empty():
		rows.pop_back()
	return {"t": "arr", "kind": kind, "rows": rows, "gaps": gaps, "lines": lines, "cols": ""}


# ================================================================ Building

static func _has(f: int, c: int) -> bool:
	return _sizes[f].has(c)


static func _letter(c: int, f: int, e: Env, s := -1.0) -> Box:
	var b := Box.new()
	var k: float = e.scale() if s < 0.0 else s
	var m: Array = _sizes[f].get(c, [])
	if m.is_empty():
		return _strange(c, e, k)
	b.w = m[4] * k
	b.h = m[1] * k
	b.d = m[0] * k
	b.it = m[2] * k
	b.sk = m[3] * k
	b.one = true
	b.items.append([LETTER, 0.5 * k if c == 0x20d7 else 0.0, 0.0, k, f, c, e.col])
	return b


# Letters that these fonts don't have: ä is put together, the rest comes from a font for text.
static func _strange(c: int, e: Env, k: float) -> Box:
	const PARTS := {"ä": "a¨", "ö": "o¨", "ü": "u¨", "Ä": "A¨", "Ö": "O¨", "Ü": "U¨", "é": "e´", "è": "e`", "ê": "eˆ", "á": "a´", "à": "a`", "â": "aˆ", "ó": "o´", "ò": "o`", "ô": "oˆ", "ú": "u´", "ù": "u`", "û": "uˆ", "í": "ı´", "ì": "ı`", "î": "ıˆ", "ñ": "n˜", "ã": "a˜", "õ": "o˜", "ç": "c¸", "å": "a˚", "É": "E´", "È": "E`", "ë": "e¨", "ï": "ı¨"}
	var p: String = PARTS.get(String.chr(c), "")
	var f: int = e.font if e.font in [F.BOLD, F.ITALIC, F.SANS, F.SANS_BOLD, F.MONO] else F.MAIN
	if p != "":
		var a := {"´": 0x2ca, "`": 0x2cb, "¨": 0xa8, "ˆ": 0x2c6, "˜": 0x2dc, "˚": 0x2da, "¸": 0xb8}[p[1]] as int
		var base := _letter(p.unicode_at(0) if _has(f, p.unicode_at(0)) else 0x69, f, e, k)
		if _has(F.MAIN, a) or _has(f, a):
			var top := _letter(a, f if _has(f, a) else F.MAIN, e, k)
			var out := Box.new()
			out.put(base, 0.0)
			out.put(top, (base.w - top.w) * 0.5 + base.sk, -maxf(0.0, base.h - XH * k))
			out.w = base.w
			return out
	var b := Box.new()
	var font_ := NoteText.get_styled_font(false, false, "lora")
	b.w = font_.get_string_size(String.chr(c), HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x / 64.0 * k if font_ != null else 0.6 * k
	b.h = 0.7 * k
	b.items.append([LETTER, 0.0, 0.0, k, -1, c, e.col])
	return b


# Puts pieces next to each other, with the space that belongs between them.
func _row(list: Array, e: Env, first := C.NONE) -> Box:
	var out := Box.new()
	var boxes: Array = []
	var marks: Array = []
	var m := 0
	e = e.with(e.style)
	for n: Dictionary in list:
		if n["t"] == "style":
			e.style = n["st"]
			continue
		if n["t"] == "ink":
			if n["c"] != null:
				e.col = n["c"]
			continue
		if n["t"] == "mark":
			marks.append([boxes.size(), n, e.scale()])
			continue
		if n["t"] == "space":
			boxes.append([null, n["w"] * e.scale()])
			continue
		boxes.append([_build(n, e), e.style])
	if boxes.size() == 1 and boxes[0][0] != null:
		out.sole = boxes[0][0].cls
	# A minus at the start or after another sign is no operator.
	var before: Box = null
	var prev: int = first
	for p: Array in boxes:
		var b: Box = p[0]
		if b == null:
			continue
		if b.cls == C.BIN and prev in [C.NONE, C.BIN, C.OPEN, C.REL, C.OP, C.PUNCT]:
			b.cls = C.ORD
		elif b.cls in [C.REL, C.CLOSE, C.PUNCT] and prev == C.BIN and before != null:
			before.cls = C.ORD
		prev = b.cls
		before = b
	if before != null and before.cls == C.BIN:
		before.cls = C.ORD
	var x := 0.0
	prev = first
	for q in boxes.size():
		var p: Array = boxes[q]
		var b: Box = p[0]
		while m < marks.size() and marks[m][0] <= q:
			out.stops.append([marks[m][1]["a"], marks[m][1]["z"], x, 0.0, marks[m][2], marks[m][1]["row"], false, 0.0, 0.0, false])
			m += 1
		if b == null:
			x += p[1]
			continue
		if prev != C.NONE and b.cls != C.NONE:
			var g: int = GAPS[prev][b.cls]
			if g > 0 or g < 0 and p[1] < 2:
				x += [0.0, THIN, MED, THICK][absi(g)] * SCALE[p[1]]
		out.put(b, x)
		x += b.w
		if b.cls != C.NONE:
			prev = b.cls
	while m < marks.size():
		var empty: bool = marks[m][1]["e"]
		var k: float = marks[m][2]
		out.stops.append([marks[m][1]["a"], marks[m][1]["z"], x + (0.06 * k if empty else 0.0), 0.0, k, marks[m][1]["row"], empty, 0.0, 0.0, false])
		if empty:
			x += 0.56 * k
			out.h = maxf(out.h, 0.62 * k)
		m += 1
	if not marks.is_empty():
		var own: int = marks[0][1]["row"]
		for s: Array in out.stops:
			if s[5] == own:
				s[7] = out.h
				s[8] = out.d
	out.w = x
	if boxes.size() == 1 and boxes[0][0] != null:
		out.one = boxes[0][0].one
		out.sk = boxes[0][0].sk
		out.it = boxes[0][0].it
		out.cls = boxes[0][0].cls
	return out


func _build(n: Dictionary, e: Env) -> Box:
	match n["t"]:
		"sym": return _symbol(n, e)
		"grp":
			var b := _row(n["b"], e)
			b.cls = n["cls"]
			if n["cls"] != C.OP:
				b.it = 0.0
			return b
		"font":
			var e2 := e.with(e.style)
			e2.font = n["f"]
			var b := _row(n["b"], e2)
			b.cls = n.get("cls", C.ORD)
			return b
		"col":
			var e2 := e.with(e.style)
			if n["c"] != null:
				e2.col = n["c"]
			var b := _row(n["b"], e2)
			b.cls = b.sole if b.sole >= 0 else b.cls
			return b
		"scale":
			var b := _row(n["b"], e).scaled(n["k"])
			b.cls = b.sole if b.sole >= 0 else b.cls
			return b
		"text": return _text(n["s"], n["f"], e, n.get("at", -1), n.get("row", 0))
		"name":
			var b := Box.new()
			b.cls = C.OP
			for ch: String in n["s"]:
				if ch == " ":
					b.w += THIN * e.scale()
					continue
				var l := _letter(ch.unicode_at(0), F.MAIN, e)
				b.put(l, b.w)
				b.w += l.w
			return b
		"scr": return _script(n, e)
		"frac": return _fraction(n, e)
		"root": return _root(n, e)
		"lr": return _left_right(n["p"], e)
		"big":
			var b := _sized(n["d"], [0.0, 1.2, 1.8, 2.4, 3.0][n["n"]], e, n["n"])
			b.cls = n["cls"]
			return b
		"arr": return _array(n, e)
		"acc": return _accent(n, e)
		"wide": return _wide(n, e)
		"arrow": return _arrow(n, e)
		"stack": return _stack(n, e)
		"rule":
			var b := Box.new()
			b.w = n["w"]
			if n["w"] > 0.0:
				b.bar(0.0, -n["h"], n["w"], n["h"], e.col)
			b.h = n["h"]
			return b
		"ghost":
			var i := _row(n["b"], e)
			var b := Box.new()
			var what: String = n["n"]
			if what == "\\smash":
				b.put(i, 0.0)
				b.h = 0.0
				b.d = 0.0
				b.w = i.w
			elif what.ends_with("lap"):
				b.put(i, -i.w if what.ends_with("llap") else (0.0 if what.ends_with("rlap") else -i.w * 0.5))
			else:
				b.w = 0.0 if what == "\\vphantom" else i.w
				b.h = 0.0 if what == "\\hphantom" else i.h
				b.d = 0.0 if what == "\\hphantom" else i.d
			return b
	return Box.new()


const KINDS := {"t": C.ORD, "m": C.ORD, "r": C.REL, "b": C.BIN, "o": C.OPEN, "c": C.CLOSE, "p": C.PUNCT, "i": C.INNER, "O": C.OP, "a": C.ORD}


func _symbol(n: Dictionary, e: Env) -> Box:
	var c: int = n["c"]
	var k: String = n["k"]
	if k == "O":
		var large := e.style == 0 and c != 0x222b + 100000
		var f := F.SIZE2 if large else F.SIZE1
		# Double and triple integrals are set from single ones where needed.
		if not _has(f, c):
			f = F.MAIN
		var l := _letter(c, f, e, e.scale())
		var b := Box.new()
		b.put(l, 0.0, (l.h - l.d) * 0.5 - AXIS * e.scale())
		b.h = l.h - ((l.h - l.d) * 0.5 - AXIS * e.scale())
		b.d = l.d + ((l.h - l.d) * 0.5 - AXIS * e.scale())
		b.w = l.w + l.it
		b.it = l.it
		b.cls = C.OP
		b.one = true
		return b
	var f: int = n["f"]
	if k == "m" and f == F.MAIN and _has(F.MATH, c):
		f = F.MATH
	if k in "mt":
		var want := e.font
		if want == F.MATH_BOLD and k == "t" or want == F.BOLD and not _has(F.BOLD, c) and _has(F.MATH_BOLD, c):
			want = F.BOLD if want == F.MATH_BOLD else F.MATH_BOLD
		if want >= 0 and _has(want, c):
			f = want
	elif e.font == F.MATH_BOLD and _has(F.BOLD, c):
		f = F.BOLD
	var b := _letter(c, f, e)
	b.cls = KINDS[k]
	if f in [F.ITALIC, F.MAIN, F.AMS] and k != "O":
		b.it = 0.0
	b.w += b.it
	return b


func _text(s: String, f: int, e: Env, at := -1, row := 0) -> Box:
	var out := Box.new()
	var ff := f
	if f < 0:
		ff = e.font if e.font in [F.BOLD, F.ITALIC, F.SANS, F.MONO, F.BOLD_ITALIC] else F.MAIN
	elif e.font == F.BOLD and f == F.ITALIC or e.font == F.ITALIC and f == F.BOLD:
		ff = F.BOLD_ITALIC
	var e2 := e.with(e.style)
	e2.font = ff
	s = s.replace("---", "—").replace("--", "–").replace("``", "“").replace("''", "”")
	var i := 0
	while i < s.length():
		var ch := s[i]
		var b: Box = null
		if at >= 0:
			out.stops.append([at + i, at + i, out.w, 0.0, e.scale(), row, false, 0.0, 0.0, true])
		if ch == "$":
			var end := s.find("$", i + 1)
			if end < 0:
				end = s.length()
			var plain := e.with(maxi(1, e.style))
			plain.font = -1
			b = _row(_inside(s.substr(i + 1, end - i - 1)), plain)
			i = end + 1
		elif ch in " \n\t~":
			out.w += 0.25 * e.scale()
			i += 1
			while i < s.length() and s[i] in " \n\t~":
				if at >= 0:
					out.stops.append([at + i, at + i, out.w, 0.0, e.scale(), row, false, 0.0, 0.0, true])
				i += 1
			continue
		elif ch in "{}":
			i += 1
			continue
		elif ch == "\\":
			var p := new()
			p._s = s
			p._i = i
			var t: String = p._take()
			if TEXT_CMDS.has(t):
				b = _text(p._raw(), TEXT_CMDS[t], e2)
			elif t in ["\\ ", "\\,", "\\;", "\\quad", "\\qquad", "\\:"]:
				out.w += float(SPACES[t]) * e.scale()
			elif _names.has(t) and not t in ["\\'", "\\`", "\\^", "\\\"", "\\~"]:
				b = _letter(str(_names[t]).unicode_at(0), ff if _has(ff, str(_names[t]).unicode_at(0)) else F.MAIN, e2)
			elif t in ["\\'", "\\`", "\\^", "\\\"", "\\~"]:
				var l: String = p._raw()
				var whole: String = {"\\\"a": "ä", "\\\"o": "ö", "\\\"u": "ü", "\\\"A": "Ä", "\\\"O": "Ö", "\\\"U": "Ü", "\\'e": "é", "\\`e": "è", "\\^e": "ê", "\\'a": "á", "\\`a": "à", "\\~n": "ñ"}.get(t + l, l)
				b = _letter(whole.unicode_at(0) if whole != "" else 32, ff, e2)
			elif t in ["\\(", "\\)"]:
				pass
			else:
				b = _row(_inside(t), e2)
			if t.length() > 2 and not TEXT_CMDS.has(t):
				while p._i < s.length() and s[p._i] == " ":
					p._i += 1
			i = p._i
		else:
			var c := s.unicode_at(i)
			if ch == "'":
				c = 0x2019
			elif ch == "-":
				c = 0x2d
			b = _letter(c, ff if _has(ff, c) or not _has(F.MAIN, c) else F.MAIN, e2)
			b.it = 0.0
			i += 1
		if b != null:
			out.put(b, out.w)
			out.w += b.w
	if at >= 0:
		var k := e.scale()
		out.stops.append([at + i, at + i, out.w + (0.06 * k if i == 0 else 0.0), 0.0, k, row, i == 0, 0.0, 0.0, true])
		if i == 0:
			out.w += 0.56 * k
			out.h = maxf(out.h, 0.62 * k)
		for q: Array in out.stops:
			q[7] = out.h
			q[8] = out.d
	return out


func _takes_limits(n: Variant, e: Env, asked: int) -> bool:
	if n == null:
		return false
	if asked >= 0:
		return asked == 1
	match n["t"]:
		"sym": return n["k"] == "O" and e.style == 0 and not n["c"] in [0x222b, 0x222c, 0x222d, 0x222e, 0x222f, 0x2230]
		"name": return n["lims"] and e.style == 0
		"grp", "font": return n.get("lims", false) and e.style == 0
		"wide": return n["n"] in ["\\overbrace", "\\underbrace", "\\overbracket", "\\underbracket"]
	return false


func _script(n: Dictionary, e: Env) -> Box:
	var base: Box = _build(n["b"], e) if n["b"] != null else Box.new()
	var cls: int = base.cls if n["b"] != null else C.ORD
	var small := e.with(2 if e.style < 2 else 3)
	var up: Box = _row(n["up"], small) if n["up"] != null else null
	var low: Box = _row(n["low"], small.with(small.style, true)) if n["low"] != null else null
	if _takes_limits(n["b"], e, n["lim"]):
		var out := _above_below(base, up, low, base.it if n["b"]["t"] == "sym" else 0.0)
		out.cls = cls
		return out
	var k := e.scale()
	var ks := small.scale()
	var at := small.size()
	var here := e.size()
	var out := Box.new()
	out.put(base, 0.0)
	var up_y := 0.0
	var low_y := 0.0
	if not base.one or n["b"] != null and n["b"]["t"] == "sym" and n["b"]["k"] == "O":
		up_y = base.h - SUP_DROP[at] * ks
		low_y = base.d + SUB_DROP[at] * ks
	var least: float = (SUP3[here] if e.cramped else (SUP1[here] if e.style == 0 else SUP2[here])) * k
	if up != null and low != null:
		up_y = maxf(maxf(up_y, least), up.d + 0.25 * XH * k)
		low_y = maxf(low_y, SUB2[here] * k)
		var room := 4.0 * RULE * k
		if up_y - up.d - (low.h - low_y) < room:
			low_y = room - (up_y - up.d) + low.h
			var psi := 0.8 * XH * k - (up_y - up.d)
			if psi > 0.0:
				up_y += psi
				low_y -= psi
	elif up != null:
		up_y = maxf(maxf(up_y, least), up.d + 0.25 * XH * k)
	elif low != null:
		low_y = maxf(maxf(low_y, SUB1[here] * k), low.h - 0.8 * XH * k)
	var wide := 0.0
	if up != null:
		out.put(up, base.w, -up_y)
		wide = up.w
	if low != null:
		out.put(low, base.w - base.it, low_y)
		wide = maxf(wide, low.w - base.it)
	out.w = base.w + wide + 0.05 * k
	out.cls = cls
	return out


# Something above and below, in the middle: sums with limits, \overset and the like.
func _above_below(base: Box, up: Box, low: Box, slant := 0.0, pad := 0.1) -> Box:
	var out := Box.new()
	var w := base.w
	if up != null:
		w = maxf(w, up.w)
	if low != null:
		w = maxf(w, low.w)
	out.put(base, (w - base.w) * 0.5)
	if up != null:
		var y := base.h + maxf(0.111, 0.2 - up.d) + up.d
		out.put(up, (w - up.w) * 0.5 + slant * 0.5, -y)
		out.h += pad
	if low != null:
		var y := base.d + maxf(0.167, 0.6 - low.h) + low.h
		out.put(low, (w - low.w) * 0.5 - slant * 0.5, y)
		out.d += pad
	out.w = w
	return out


func _stack(n: Dictionary, e: Env) -> Box:
	var base := _row(n["b"], e)
	var small := e.with(2 if e.style < 2 else 3)
	var up: Box = _row(n["up"], small) if n["up"] != null else null
	var low: Box = _row(n["low"], small) if n["low"] != null else null
	var cls: int = C.REL if n["rel"] else base.cls
	var out := Box.new()
	var w := maxf(base.w, maxf(up.w if up != null else 0.0, low.w if low != null else 0.0))
	out.put(base, (w - base.w) * 0.5)
	if up != null:
		out.put(up, (w - up.w) * 0.5, -(base.h + maxf(0.111, 0.2 - up.d) + up.d))
	if low != null:
		out.put(low, (w - low.w) * 0.5, base.d + maxf(0.167, 0.35 - low.h) + low.h)
	out.w = w
	out.cls = cls
	return out


func _fraction(n: Dictionary, e: Env) -> Box:
	if n["st"] >= 0 and e.style != n["st"]:
		e = e.with(maxi(n["st"], 0))
	var st := e.style
	var k := e.scale()
	var s := e.size()
	var part := 1 if st == 0 else (2 if st == 1 else 3)
	var a := _row(n["a"], e.with(part))
	var b := _row(n["b"], e.with(part, true))
	if n.get("strut", false):
		a.h = maxf(a.h, 0.85)
		a.d = maxf(a.d, 0.35)
	var line: bool = n["line"]
	var th := RULE * k if line else 0.0
	var up: float
	var down: float
	var room: float
	if st == 0:
		up = NUM1[s] * k
		down = DENOM1[s] * k
		room = 3.0 * th if line else 7.0 * RULE
	else:
		up = (NUM2[s] if line else NUM3[s]) * k
		down = DENOM2[s] * k
		room = th if line else 3.0 * RULE
	var ax := AXIS * k
	if line:
		up += maxf(0.0, room - (up - a.d - (ax + th * 0.5)))
		down += maxf(0.0, room - (ax - th * 0.5 - (b.h - down)))
	else:
		var free := up - a.d - (b.h - down)
		if free < room:
			up += (room - free) * 0.5
			down += (room - free) * 0.5
	var i := Box.new()
	var w := maxf(a.w, b.w)
	i.put(a, (w - a.w) * 0.5, -up)
	i.put(b, (w - b.w) * 0.5, down)
	if line:
		i.bar(0.0, -ax - th * 0.5, w, th, e.col)
	i.w = w
	var out := Box.new()
	if n["l"] == "":
		out.put(i, 0.12 * k)
		out.w = w + 0.24 * k
	else:
		var tall := (2.39 if st == 0 else 1.157 if s > 0 else 1.01) * (1.0 if st == 0 else k)
		var l := _delimiter(n["l"], tall, e)
		var r := _delimiter(n["r"], tall, e)
		out.put(l, 0.0)
		out.put(i, l.w)
		out.put(r, l.w + w)
		out.w = l.w + w + r.w
	return out


func _root(n: Dictionary, e: Env) -> Box:
	var i := _row(n["b"], e.with(e.style, true))
	var k := e.scale()
	if i.h == 0.0:
		i.h = XH * k
	var th := RULE * k
	var clear := th + (XH * k if e.style == 0 else th) * 0.25
	var need := i.h + i.d + clear + th
	var out := Box.new()
	var sign: Box = null
	var deep := need
	for t: Array in [[F.MAIN, 1.0 * k, k], [F.SIZE1, 1.2, 1.0], [F.SIZE2, 1.8, 1.0], [F.SIZE3, 2.4, 1.0], [F.SIZE4, 3.0, 1.0]]:
		if t[1] >= need - 0.001:
			sign = _letter(0x221a, t[0], e, t[2])
			deep = t[1]
			break
	var sw := sign.w if sign != null else 1.056
	if deep - th > i.h + i.d + clear:
		clear = (clear + deep - th - i.h - i.d) * 0.5
	var top := i.h + clear + th
	if sign != null:
		out.put(sign, 0.0, -top + sign.h)
	else:
		# Taller than any letter: drawn.
		var bottom := deep - top
		out.items.append([LINE, PackedVector2Array([Vector2(0.08, bottom - 1.02), Vector2(0.26, bottom - 1.2), Vector2(0.27, bottom - 1.18)]), 0.045, e.col])
		out.items.append([LINE, PackedVector2Array([Vector2(0.27, bottom - 1.2), Vector2(0.56, bottom - 0.02)]), 0.1, e.col])
		out.items.append([LINE, PackedVector2Array([Vector2(0.575, bottom), Vector2(sw - 0.02, -top + th * 0.5)]), 0.045, e.col])
		out.d = maxf(out.d, bottom)
	out.bar(sw - 0.01, -top, i.w + 0.01, th, e.col)
	out.put(i, sw)
	out.h = top + th
	out.w = sw + i.w
	if n["n"] == null:
		return out
	var ind := _row(n["n"], e.with(3))
	var lift := 0.6 * (out.h - out.d)
	var x := maxf(0.0, ind.w + 0.278 * k - 0.556 * k)
	var all := Box.new()
	all.put(ind, maxf(0.0, 0.278 * k - maxf(0.0, 0.0)), -lift)
	all.put(out, x + 0.1 * k)
	all.w = x + 0.1 * k + out.w
	return all


# ---------------------------------------------------------------- Brackets

const ALIAS := {
	"(": 0x28, "\\lparen": 0x28, ")": 0x29, "\\rparen": 0x29, "[": 0x5b, "\\lbrack": 0x5b, "]": 0x5d, "\\rbrack": 0x5d, "\\{": 0x7b, "\\lbrace": 0x7b, "\\}": 0x7d, "\\rbrace": 0x7d,
	"<": 0x27e8, "\\langle": 0x27e8, "\\lang": 0x27e8, "⟨": 0x27e8, "\\lt": 0x27e8, ">": 0x27e9, "\\rangle": 0x27e9, "\\rang": 0x27e9, "⟩": 0x27e9, "\\gt": 0x27e9, "|": 0x2223, "\\vert": 0x2223, "\\lvert": 0x2223, "\\rvert": 0x2223, "∣": 0x2223, "\\mid": 0x2223,
	"\\|": 0x2225, "\\Vert": 0x2225, "\\lVert": 0x2225, "\\rVert": 0x2225, "‖": 0x2225, "∥": 0x2225, "\\lfloor": 0x230a, "⌊": 0x230a, "\\rfloor": 0x230b, "⌋": 0x230b, "\\lceil": 0x2308, "⌈": 0x2308, "\\rceil": 0x2309, "⌉": 0x2309, "/": 0x2f, "\\backslash": 0x5c,
	"\\uparrow": 0x2191, "\\downarrow": 0x2193, "\\updownarrow": 0x2195, "\\Uparrow": 0x21d1, "\\Downarrow": 0x21d3, "\\Updownarrow": 0x21d5,
}
# top, middle, bottom, what repeats in between
const PIECES := {
	0x28: [0x239b, 0, 0x239d, 0x239c], 0x29: [0x239e, 0, 0x23a0, 0x239f], 0x5b: [0x23a1, 0, 0x23a3, 0x23a2], 0x5d: [0x23a4, 0, 0x23a6, 0x23a5],
	0x7b: [0x23a7, 0x23a8, 0x23a9, 0x23aa], 0x7d: [0x23ab, 0x23ac, 0x23ad, 0x23aa], 0x230a: [0, 0, 0x23a3, 0x23a2], 0x230b: [0, 0, 0x23a6, 0x23a5], 0x2308: [0x23a1, 0, 0, 0x23a2], 0x2309: [0x23a4, 0, 0, 0x23a5],
}


static func _middle(b: Box, k: float) -> Box:
	var y := (b.h - b.d) * 0.5 - AXIS * k
	var out := Box.new()
	out.put(b, 0.0, y)
	out.h = b.h - y
	out.d = b.d + y
	out.w = b.w
	return out


# A bracket at least that tall, around the middle of the line.
func _delimiter(name: String, tall: float, e: Env) -> Box:
	var k := e.scale()
	if name == "." or name == "":
		var none := Box.new()
		none.w = 0.12 * k
		return none
	var c: int = ALIAS.get(name, 0)
	if c == 0:
		_bad = true
		return Box.new()
	if c in [0x2223, 0x2225]:
		return _bars(c == 0x2225, maxf(tall, k), e)
	if c in [0x2191, 0x2193, 0x2195, 0x21d1, 0x21d3, 0x21d5]:
		return _tall_arrow(c, tall, e)
	for t: Array in [[F.MAIN, k], [F.SIZE1, 1.0], [F.SIZE2, 1.0], [F.SIZE3, 1.0], [F.SIZE4, 1.0]]:
		if not _has(t[0], c):
			continue
		var m: Array = _sizes[t[0]][c]
		if (m[0] + m[1]) * t[1] >= tall or t[0] == F.SIZE4 and not PIECES.has(c):
			return _middle(_letter(c, t[0], e, t[1]), k)
	return _stacked(PIECES[c], tall, e)


func _sized(name: String, tall: float, e: Env, n: int) -> Box:
	var c: int = ALIAS.get(name, 0)
	if name == "." or c == 0:
		return _delimiter(name, tall, e)
	var f: int = [0, F.SIZE1, F.SIZE2, F.SIZE3, F.SIZE4][n]
	if _has(f, c) and not c in [0x2223, 0x2225, 0x2191, 0x2193, 0x2195, 0x21d1, 0x21d3, 0x21d5]:
		return _middle(_letter(c, f, e, 1.0), e.scale())
	return _delimiter(name, tall, e)


func _bars(two: bool, tall: float, e: Env) -> Box:
	var k := e.scale()
	var b := Box.new()
	var small := tall <= 1.01 * k
	b.w = (0.5 if two else 0.278) * k if small else (0.556 if two else 0.333)
	var th := RULE * (k if small else 1.0) * 1.05
	var top := -AXIS * k - tall * 0.5
	for x: float in ([b.w * 0.5 - 0.095 * (b.w / 0.5), b.w * 0.5 + 0.095 * (b.w / 0.5)] if two else [b.w * 0.5]):
		b.bar(x - th * 0.5, top, th, tall, e.col)
	return b


func _tall_arrow(c: int, tall: float, e: Env) -> Box:
	var k := e.scale()
	var twice := c >= 0x21d0
	var b := Box.new()
	b.w = 0.667 if not twice else 0.778
	var top := -AXIS * k - maxf(tall, k) * 0.5
	var end := top + maxf(tall, k)
	var up: bool = c in [0x2191, 0x2195, 0x21d1, 0x21d5]
	var down: bool = c in [0x2193, 0x2195, 0x21d3, 0x21d5]
	for x: float in ([b.w * 0.5 - 0.09, b.w * 0.5 + 0.09] if twice else [b.w * 0.5]):
		b.bar(x - 0.02, top + (0.14 if up and twice else 0.02), 0.04, end - top - (0.14 if up and twice else 0.02) - (0.14 if down and twice else 0.02), e.col)
	var r := 0.27 if twice else 0.2
	if up:
		b.items.append([LINE, PackedVector2Array([Vector2(b.w * 0.5 - r, top + r * 0.95), Vector2(b.w * 0.5 - r * 0.35, top + r * 0.45), Vector2(b.w * 0.5, top), Vector2(b.w * 0.5 + r * 0.35, top + r * 0.45), Vector2(b.w * 0.5 + r, top + r * 0.95)]), 0.045, e.col])
	if down:
		b.items.append([LINE, PackedVector2Array([Vector2(b.w * 0.5 - r, end - r * 0.95), Vector2(b.w * 0.5 - r * 0.35, end - r * 0.45), Vector2(b.w * 0.5, end), Vector2(b.w * 0.5 + r * 0.35, end - r * 0.45), Vector2(b.w * 0.5 + r, end - r * 0.95)]), 0.045, e.col])
	b.h = -top
	b.d = end
	return b


func _stacked(p: Array, tall: float, e: Env) -> Box:
	var size := func(c: int) -> float: return _sizes[F.SIZE4][c][0] + _sizes[F.SIZE4][c][1] if c != 0 else 0.0
	var a: float = size.call(p[0])
	var m: float = size.call(p[1])
	var z: float = size.call(p[2])
	tall = maxf(tall, a + m + z)
	var top := -AXIS * e.scale() - tall * 0.5
	var b := Box.new()
	var put := func(c: int, y: float) -> void:
		var l := _letter(c, F.SIZE4, e, 1.0)
		b.put(l, 0.0, y + l.h)
		b.w = maxf(b.w, l.w)
	var spans := []
	if p[1] != 0:
		var half := (tall - a - m - z) * 0.5
		spans = [[top + a, half], [top + a + half + m, half]]
		put.call(p[1], top + a + half)
	else:
		spans = [[top + a, tall - a - z]]
	if p[0] != 0:
		put.call(p[0], top)
	if p[2] != 0:
		put.call(p[2], top + tall - z)
	var rep: float = size.call(p[3])
	for s: Array in spans:
		if s[1] < 0.004:
			continue
		# The parts overlap a little, so that no gaps show.
		var from: float = s[0] - (0.02 if p[0] != 0 or s[0] > top + 0.1 else 0.0)
		var length: float = s[1] + (s[0] - from) + 0.02
		if length <= rep:
			put.call(p[3], from + (length - rep) * 0.5)
			continue
		var n := ceili((length - rep) / (rep - 0.03))
		for i in n + 1:
			put.call(p[3], from + (length - rep) * i / n)
	b.h = -top
	b.d = top + tall
	return b


func _left_right(p: Array, e: Env) -> Box:
	var ins: Array = []
	var h := 0.0
	var d := 0.0
	for i in range(1, p.size(), 2):
		var b := _row(p[i], e, C.OPEN)
		ins.append(b)
		h = maxf(h, b.h)
		d = maxf(d, b.d)
	var ax := AXIS * e.scale()
	var far := maxf(h - ax, d + ax)
	var tall := maxf(far / 500.0 * 901.0, 2.0 * far - 0.5)
	var out := Box.new()
	for i in p.size():
		var b: Box = ins[(i - 1) / 2] if i % 2 == 1 else _delimiter(p[i], tall, e)
		out.put(b, out.w)
		out.w += b.w
	out.cls = C.INNER
	return out


# ---------------------------------------------------------------- Tables

func _array(n: Dictionary, e: Env) -> Box:
	var kind: String = n["kind"]
	var rows: Array = n["rows"]
	var pairs: bool = kind in ["aligned", "align", "split", "alignat", "alignedat", "eqnarray", "flalign"]
	var tight: bool = kind in ["substack", "subarray", "smallmatrix"]
	var cells := e.with(0 if pairs or kind in ["gather", "gathered", "multline", "dcases", "drcases"] else (2 if kind == "smallmatrix" else maxi(1, e.style)))
	var k: float = cells.scale()
	var stretch := 1.2 if kind in ["cases", "dcases", "rcases", "drcases"] else (0.5 if tight else 1.0)
	var skip := 1.2 * stretch * (k if not tight else e.scale() if kind != "smallmatrix" else 0.7 * 1.9)
	var jot := 0.3 if pairs or kind in ["gather", "gathered", "multline"] else 0.0
	var built: Array = []
	var widths: Array[float] = []
	var hs: Array[float] = []
	var ds: Array[float] = []
	for r: Array in rows:
		var line: Array = []
		var h := 0.7 * skip
		var d := 0.3 * skip
		for c in r.size():
			var b := _row(r[c], cells, C.ORD if pairs and c % 2 == 1 else C.NONE)
			line.append(b)
			if c >= widths.size():
				widths.append(0.0)
			widths[c] = maxf(widths[c], b.w)
			h = maxf(h, b.h)
			d = maxf(d, b.d)
		var gap: float = n["gaps"][built.size()] if built.size() < n["gaps"].size() else 0.0
		if gap > 0.0:
			gap += 0.3 * skip
			d = maxf(d, gap)
			gap = 0.0
		built.append(line)
		hs.append(h)
		ds.append(d + gap + (jot if built.size() < rows.size() else 0.0))
	# Lines that only start with an & : nothing to fill in there.
	if _mark and pairs and built.all(func(l: Array) -> bool: return l.size() > 1 and l[0].stops.size() == 1 and l[0].stops[0][6]):
		widths[0] = 0.0
	# Where the columns are
	var spec := []
	var bars := {}
	for ch: String in n["cols"]:
		if ch in "lcr":
			spec.append(ch)
		elif ch == "|":
			bars[spec.size()] = bars.get(spec.size(), 0) + 1
	var sep := 0.5 * k if kind != "smallmatrix" else 0.2
	if tight and kind != "smallmatrix":
		sep = 0.0
	var outer: bool = kind == "array"
	var x := 0.0
	var xs: Array[float] = []
	var lines: Array[float] = []
	for c in widths.size():
		if bars.has(c):
			lines.append(x)
			x += 0.04
		if pairs:
			x += (1.0 if kind != "eqnarray" else 0.0) if c > 0 and c % 2 == 0 else 0.0
		elif c > 0 or outer:
			x += sep
		xs.append(x)
		x += widths[c]
		if not pairs and (c < widths.size() - 1 or outer):
			x += sep
			if kind in ["cases", "rcases", "dcases", "drcases"]:
				x += 1.0 - 2.0 * sep if c < widths.size() - 1 else 0.0
	if bars.has(widths.size()):
		lines.append(x)
		x += 0.04
	var total := 0.0
	for i in hs.size():
		total += hs[i] + ds[i]
	var top := -(total * 0.5 + AXIS * e.scale())
	var out := Box.new()
	var y := top
	for r in built.size():
		if n["lines"].has(r):
			out.bar(0.0, y - 0.02, x, 0.04, e.col)
		y += hs[r]
		for c in built[r].size():
			var b: Box = built[r][c]
			var how := "c"
			if pairs:
				how = "r" if c % 2 == 0 else "l"
				if kind == "eqnarray":
					how = ["r", "c", "l"][mini(c, 2)]
			elif kind in ["cases", "dcases", "rcases", "drcases"]:
				how = "l"
			elif c < spec.size():
				how = spec[c]
			elif spec.size() == 1 and kind != "array":
				how = spec[0]
			elif kind == "multline":
				how = "l" if r == 0 else ("r" if r == built.size() - 1 else "c")
			out.put(b, xs[c] + (0.0 if how == "l" else (widths[c] - b.w) * (1.0 if how == "r" else 0.5)), y)
		y += ds[r]
	if n["lines"].has(built.size()):
		out.bar(0.0, y - 0.02, x, 0.04, e.col)
	for l: float in lines:
		out.bar(l, top, 0.04, total, e.col)
	out.h = -top
	out.d = top + total
	out.w = x
	return out


# ---------------------------------------------------------------- Accents, lines and arrows

func _accent(n: Dictionary, e: Env) -> Box:
	var b := _row(n["b"], e.with(e.style, true))
	var k := e.scale()
	var f := F.MAIN
	if e.font == F.BOLD and _has(F.BOLD, n["c"]):
		f = F.BOLD
	var a := _letter(n["c"], f, e)
	var out := Box.new()
	out.put(b, 0.0)
	var w := b.w - b.it
	out.put(a, w * 0.5 + (b.sk if b.one else 0.0) - a.w * 0.5, -(b.h - minf(b.h, XH * k) + a.d))
	out.w = b.w
	return out


func _wide(n: Dictionary, e: Env) -> Box:
	var what: String = n["n"]
	var k := e.scale()
	var th := RULE * k
	var i := _row(n["b"], e.with(0 if what in ["\\boxed", "\\fbox"] else e.style, true))
	var out := Box.new()
	match what:
		"\\overline":
			out.put(i, 0.0)
			out.bar(0.0, -i.h - 4.0 * th, i.w, th, e.col)
			out.h += th
			out.w = i.w
		"\\underline", "\\underbar":
			out.put(i, 0.0)
			out.bar(0.0, i.d + 3.0 * th, i.w, th, e.col)
			out.d += th
			out.w = i.w
		"\\boxed", "\\fbox":
			var pad := 0.3
			var w := i.w + 2.0 * pad
			var top := -i.h - pad
			var tall := i.h + i.d + 2.0 * pad
			out.put(i, pad)
			out.bar(0.0, top, w, 0.04, e.col)
			out.bar(0.0, top + tall - 0.04, w, 0.04, e.col)
			out.bar(0.0, top, 0.04, tall, e.col)
			out.bar(w - 0.04, top, 0.04, tall, e.col)
			out.w = w
		"\\cancel", "\\bcancel", "\\xcancel", "\\sout":
			out.put(i, 0.0)
			var y0 := -i.h - 0.1
			var y1 := i.d + 0.1
			if what in ["\\cancel", "\\xcancel"]:
				out.items.append([LINE, PackedVector2Array([Vector2(-0.05, y1), Vector2(i.w + 0.05, y0)]), 0.045, e.col])
			if what in ["\\bcancel", "\\xcancel"]:
				out.items.append([LINE, PackedVector2Array([Vector2(-0.05, y0), Vector2(i.w + 0.05, y1)]), 0.045, e.col])
			if what == "\\sout":
				out.bar(0.0, -0.27 * k, i.w, th, e.col)
			out.w = i.w
		"\\widehat", "\\widetilde", "\\widecheck":
			out.put(i, 0.0)
			var c := 0x2dc if what == "\\widetilde" else (0x2c6 if what == "\\widehat" else 0x2c7)
			var best := F.SIZE1
			for f: int in [F.SIZE1, F.SIZE2, F.SIZE3, F.SIZE4]:
				if _has(f, c) and _sizes[f][c][4] * k <= i.w + 0.25:
					best = f
			if what == "\\widecheck":
				var y := -i.h - 0.12
				out.items.append([LINE, PackedVector2Array([Vector2(0.03, y - 0.16), Vector2(i.w * 0.5, y), Vector2(i.w - 0.03, y - 0.16)]), 0.05, e.col])
				out.h = i.h + 0.32
			else:
				var a := _letter(c, best, e)
				out.put(a, (i.w - i.it - a.w) * 0.5 + (i.sk if i.one else 0.0), -maxf(0.0, i.h - XH * k) - 0.02)
			out.w = i.w
		"\\overbrace", "\\underbrace", "\\overbracket", "\\underbracket":
			var over := what.begins_with("\\over")
			var w := maxf(i.w, 1.8)
			out.put(i, (w - i.w) * 0.5)
			var y := -i.h - 0.1 if over else i.d + 0.1
			if what.ends_with("bracket"):
				var s := -1.0 if over else 1.0
				out.items.append([LINE, PackedVector2Array([Vector2(0.02, y), Vector2(0.02, y + 0.2 * s), Vector2(w - 0.02, y + 0.2 * s), Vector2(w - 0.02, y)]), 0.05, e.col])
				if over:
					out.h = -y + 0.22
				else:
					out.d = y + 0.22
			else:
				_brace(out, w, y, over, e)
			out.w = w
			out.cls = C.OP if false else C.ORD
		_:
			var over: bool = what.to_lower().begins_with("\\over")
			var c := 0x2194 if what.ends_with("leftrightarrow") else (0x2190 if what.ends_with("leftarrow") else (0x21d2 if what == "\\Overrightarrow" else 0x2192))
			var w := maxf(i.w, 0.8 * k)
			var a := _long(c, w, e, k)
			out.put(i, (w - i.w) * 0.5)
			out.put(a, 0.0, -(i.h + 0.05) if over else i.d + 0.45 * k)
			out.w = w
	return out


# A lying brace from two hooks at the ends, two in the middle and bars between them.
func _brace(out: Box, w: float, y: float, over: bool, e: Env) -> void:
	# In the font: the left and right end of the upper brace, then those of the lower one.
	var ends := [0xe150, 0xe153, 0xe152, 0xe151] if over else [0xe152, 0xe151, 0xe150, 0xe153]
	const PIECE := 0.45
	var half := w * 0.5
	var base := y - 0.213 if over else y + 0.333
	var at := [0.0, half - PIECE, half, w - PIECE]
	for n in 4:
		out.items.append([LETTER, at[n], base, 1.0, F.SIZE4, ends[n], e.col])
	if half > 2.0 * PIECE:
		out.items.append([BAR, PIECE - 0.01, base - 0.12, half - 2.0 * PIECE + 0.02, 0.12, e.col])
		out.items.append([BAR, half + PIECE - 0.01, base - 0.12, half - 2.0 * PIECE + 0.02, 0.12, e.col])
	if over:
		out.h = 0.333 - base
	else:
		out.d = base + 0.213


# An arrow of any length: the letter with its shaft made longer.
func _long(c: int, w: float, e: Env, k: float) -> Box:
	var out := Box.new()
	var l := _letter(c, F.MAIN, e, k)
	if w <= l.w * 1.02:
		var s := maxf(0.6, w / maxf(0.01, l.w)) * k
		l = _letter(c, F.MAIN, e, s)
		out.put(l, (w - l.w) * 0.5)
		out.w = w
		return out
	var right: bool = c in [0x2192, 0x21d2, 0x21a6, 0x21aa, 0x21c0, 0x21c1]
	var both: bool = c in [0x2194, 0x21d4]
	var plain := c == 0x3d
	if right or both:
		out.put(_letter(c if right else (0x2192 if c == 0x2194 else 0x21d2), F.MAIN, e, k), w - k)
	if not right or both:
		out.put(_letter(c if not both else (0x2190 if c == 0x2194 else 0x21d0), F.MAIN, e, k), 0.0)
	if c in [0x21a6, 0x21aa]:
		# The start of these belongs to the left end.
		out.items.clear()
		out.put(_letter(0x2192, F.MAIN, e, k), w - k)
		if c == 0x21a6:
			out.bar(0.05 * k, -AXIS * k - 0.12 * k, 0.04 * k, 0.24 * k, e.col)
	var two: bool = c in [0x21d2, 0x21d0, 0x21d4] or plain
	var from := 0.05 * k if right and not both else k * 0.5
	var to := w - (0.05 * k if not right and not both else k * 0.5)
	for off: float in ([-0.116, 0.116] if two else [0.0]):
		out.items.append([BAR, from, (-AXIS + off) * k - RULE * 0.5 * k, to - from, RULE * k, e.col])
	out.w = w
	out.h = maxf(out.h, 0.45 * k)
	return out


func _arrow(n: Dictionary, e: Env) -> Box:
	var small := e.with(2 if e.style < 2 else 3)
	var up := _row(n["up"], small)
	var low := _row(n["low"], small)
	var w := maxf(1.75 * e.scale(), maxf(up.w, low.w) + 0.9 * e.scale())
	var a := _long(n["c"], w, e, e.scale())
	var out := Box.new()
	out.put(a, 0.0)
	var ax := AXIS * e.scale()
	if up.w > 0.0:
		out.put(up, (w - up.w) * 0.5 - (0.1 if n["c"] == 0x2192 else 0.0), -(ax + 0.16 + up.d))
	if low.w > 0.0:
		out.put(low, (w - low.w) * 0.5, 0.167 - ax + low.h + 0.1)
	out.w = w
	out.cls = C.REL
	return out

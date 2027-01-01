extends RefCounted
## A formula with a caret in it. Its LaTeX stays what is saved; typing, deleting and moving work on the finished formula.
## After every step the LaTeX is a whole formula again: a key that would break it does nothing.
##
## A row is what one caret moves along: the formula itself, the top of a fraction, an exponent, a cell of a matrix ...
## Between its pieces are places for the caret. Each place knows where it is in the LaTeX.

const Latex := preload("res://latex.gd")

# Typed words that become signs. | is where the caret goes.
const WORDS := {
	"alpha": "\\alpha", "beta": "\\beta", "gamma": "\\gamma", "delta": "\\delta", "epsilon": "\\varepsilon", "zeta": "\\zeta", "eta": "\\eta", "theta": "\\theta",
	"iota": "\\iota", "kappa": "\\kappa", "lambda": "\\lambda", "mu": "\\mu", "nu": "\\nu", "xi": "\\xi", "pi": "\\pi", "rho": "\\rho", "sigma": "\\sigma",
	"tau": "\\tau", "phi": "\\varphi", "chi": "\\chi", "psi": "\\psi", "omega": "\\omega",
	"Gamma": "\\Gamma", "Delta": "\\Delta", "Theta": "\\Theta", "Lambda": "\\Lambda", "Sigma": "\\Sigma", "Phi": "\\Phi", "Psi": "\\Psi", "Omega": "\\Omega",
	"sin": "\\sin", "cos": "\\cos", "tan": "\\tan", "cot": "\\cot", "sinh": "\\sinh", "cosh": "\\cosh", "tanh": "\\tanh", "arcsin": "\\arcsin", "arccos": "\\arccos", "arctan": "\\arctan",
	"ln": "\\ln", "log": "\\log", "exp": "\\exp", "min": "\\min", "max": "\\max", "sup": "\\sup", "inf": "\\inf", "det": "\\det", "dim": "\\dim", "ker": "\\ker", "arg": "\\arg", "gcd": "\\gcd",
	"sqrt": "\\sqrt{|}", "sum": "\\sum_{|}^{}", "prod": "\\prod_{|}^{}", "int": "\\int_{|}^{}", "iint": "\\iint_{|}", "oint": "\\oint_{|}", "lim": "\\lim_{|}",
	"vec": "\\vec{|}", "hat": "\\hat{|}", "bar": "\\bar{|}", "dot": "\\dot{|}", "ddot": "\\ddot{|}", "binom": "\\binom{|}{}",
	"infty": "\\infty", "oo": "\\infty", "pm": "\\pm", "in": "\\in", "notin": "\\notin", "to": "\\to", "forall": "\\forall", "exists": "\\exists", "nabla": "\\nabla", "partial": "\\partial",
	"cdot": "\\cdot", "times": "\\times", "approx": "\\approx", "neq": "\\neq", "leq": "\\leq", "geq": "\\geq", "subset": "\\subset", "cup": "\\cup", "cap": "\\cap",
	"RR": "\\mathbb{R}", "NN": "\\mathbb{N}", "ZZ": "\\mathbb{Z}", "QQ": "\\mathbb{Q}", "CC": "\\mathbb{C}",
	"matrix": "\\begin{pmatrix}|&\\\\&\\end{pmatrix}", "cases": "\\begin{cases}|&\\\\&\\end{cases}",
}
# What a \name needs behind it
const PARTS := {
	"\\frac": "{|}{}", "\\dfrac": "{|}{}", "\\tfrac": "{|}{}", "\\binom": "{|}{}", "\\sqrt": "{|}", "\\sum": "_{|}^{}", "\\prod": "_{|}^{}", "\\int": "_{|}^{}",
	"\\scalebox": "", "\\overset": "{|}{}", "\\underset": "{|}{}", "\\stackrel": "{|}{}", "\\textcolor": "", "\\color": "", "\\begin": "", "\\end": "", "\\left": "", "\\right": "", "\\middle": "",
}
# Letters that stand alone: one never goes into them.
const LETTERS := ["\\mathbb", "\\mathcal", "\\mathfrak", "\\mathscr"]
const OPENING := ["(", "[", "\\{"]
const CLOSING := [")", "]", "\\}"]
const PAIRS := {"(": ")", "[": "]", "\\{": "\\}"}

var src := ""
var disp := false
var at := 0                              # the caret: a place in src
var anchor := 0                          # the other end of what is selected
var cmd := ""                            # a \name that is being typed
var box: RefCounted                      # how it looks now
var kind := ""                           # what the last step was: "type", "delete" or "other"

var _rows: Array = []                    # {"id", "s": its places, "a", "z", "up": row around it or -1, "i": the piece of that row it belongs to, "text", "quiet"}
var _typed: Array = []                   # [src, at] before typing turned into something else
var _kept := -1                          # letters before this place stay letters
var _from := -1                          # where the letters typed just now began: only they become words
var _spaced := false                     # the last key was a space
var _was := ""                           # as it was opened ...
var _even := ""                          # ... and the same with all its { }

static var _name_end: RegEx
static var _beginnings := {}             # of the typed words


# ================================================================ Opening and closing

## False when this formula can only be edited as LaTeX.
func open(source: String, display: bool) -> bool:
	_was = source
	disp = display
	src = source.strip_edges()
	if "\\newcommand" in src or "\\def" in src or "\\renewcommand" in src or "%" in src.replace("\\%", ""):
		return false
	src = with_braces(src, disp)
	_even = src
	at = src.length()
	anchor = at
	_read()
	if box.bad or not _is_whole():
		return false
	if _show_limits():
		_even = src
		at = src.length()
		anchor = at
	if _all_lines():
		at = _rows[_inside(0, 0)[-1]]["z"]
		anchor = at
	return true


# The whole formula is several lines: there is nothing before or behind them.
func _all_lines() -> bool:
	return src.begins_with(LINES) and not _rows.is_empty() and _rows[0]["s"].size() == 2 and _holder_of_first().ends_with(LINES_END)


func _holder_of_first() -> String:
	return _between(_rows[0], 0, 1)


# A sum or integral without limits gets empty fields for them. close() takes away what stays empty.
func _show_limits() -> bool:
	var any := false
	for turn in 40:
		var spot := -1
		var add := ""
		for n in _rows.size():
			var r: Dictionary = _rows[n]
			if r["text"]:
				continue
			for i in range(r["s"].size() - 2, -1, -1):
				var p := _between(r, i, i + 1)
				if not _is_big(p):
					continue
				var has := _inside(n, i).map(func(k: int) -> String: return _what(k))
				var miss := ("" if "_" in has else "_{}") + ("" if "^" in has or p.begins_with("\\lim") else "^{}")
				if miss != "":
					spot = r["s"][i + 1][0]
					add = miss
					break
			if spot >= 0:
				break
		if spot < 0:
			break
		var was := [src, at]
		if not _make(src.left(spot) + add + src.substr(spot), at):
			src = was[0]
			at = was[1]
			_read()
			break
		any = true
	return any


## The same formula with { } around every part, so that each place is there only once.
static func with_braces(t: String, display: bool) -> String:
	for n in 60:
		var l: Array = Latex.opened(t, display).loose
		if l.is_empty():
			break
		var most: Array = l[0]
		for p: Array in l:
			if p[0] > most[0]:
				most = p
		if most[1] <= most[0]:
			break
		t = t.left(most[0]) + "{" + t.substr(most[0], most[1] - most[0]) + "}" + t.substr(most[1])
	return t


func _is_whole() -> bool:
	for r: Dictionary in _rows:
		if r["up"] < 0 and r["a"] == 0 and r["z"] == src.length():
			return true
	return false


## What is saved in the end: without the parts that stayed empty.
func close() -> String:
	_end_name()
	if src == _even:
		return _was
	_words(true)
	if src == _even:
		return _was
	var t := src
	var re := RegEx.create_from_string("[_^]\\s*\\{\\s*\\}|\\\\(frac|dfrac|tfrac|binom|sqrt|vec|hat|bar|dot|ddot|overline|underline|text|textbf|mathrm|mathbf|mathbb|mathcal|operatorname)\\s*(\\{\\s*\\})+|\\\\left[(\\[|]\\s*\\\\right[)\\]|]")
	for n in 20:
		var m := re.search(t)
		if m == null:
			break
		t = _glued(t.left(m.get_start()), t.substr(m.get_end()))
	t = RegEx.create_from_string("(\\\\[a-zA-Z]+) +(?=[^a-zA-Z\\s])").sub(t, "$1", true).strip_edges()
	return t if t == "" or not Latex.box(t, disp).bad else src


func is_empty() -> bool:
	return src.strip_edges() == "" and cmd == ""


func state() -> Dictionary:
	return {"src": src, "disp": disp, "at": at, "anchor": anchor, "kept": _kept, "was": _was, "even": _even}


func go_to(s: Dictionary) -> void:
	src = s["src"]
	disp = s["disp"]
	at = s["at"]
	anchor = s["anchor"]
	_kept = s["kept"]
	_was = s["was"]
	_even = s["even"]
	cmd = ""
	_forget()
	_read()


# ================================================================ Rows and places

func _read() -> void:
	var t := src
	if cmd != "":
		t = _glued(src.left(at), _shown_name() + src.substr(at))
	box = Latex.opened(t, disp)
	_rows = []
	var by := {}
	for s: Array in box.stops:
		if not by.has(s[5]):
			by[s[5]] = {"id": s[5], "s": [], "text": s[9], "up": -1, "i": -1, "quiet": false}
			_rows.append(by[s[5]])
		by[s[5]]["s"].append(s)
	for r: Dictionary in _rows:
		r["s"].sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		r["a"] = r["s"][0][0]
		r["z"] = r["s"][-1][1]
	_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["a"] < b["a"])
	var around: Array[int] = []
	for n in _rows.size():
		var r := _rows[n] as Dictionary
		while not around.is_empty() and _rows[around[-1]]["z"] < r["z"]:
			around.pop_back()
		if not around.is_empty():
			var u: Dictionary = _rows[around[-1]]
			r["up"] = around[-1]
			var i := 0
			while i + 2 < u["s"].size() and u["s"][i + 1][1] <= r["a"]:
				i += 1
			r["i"] = i
			r["quiet"] = r["s"].size() <= 2 and _name_before(t, r["a"]) in LETTERS
			if r["s"].size() == 1 and t.substr(r["z"], 1) == "&" and _begins_line(t, r["a"]) and t.substr(u["s"][r["i"]][1], LINES.length()) == LINES:
				r["quiet"] = true
		around.append(n)


const LINES := "\\begin{aligned}"
const LINES_END := "\\end{aligned}"


static func _begins_line(t: String, at: int) -> bool:
	var b := t.left(at).strip_edges(false, true)
	return b.ends_with(LINES) or b.ends_with("\\\\")


func _shown_name() -> String:
	return "\\texttt{\\textbackslash " + cmd.substr(1) + "}"


# The \name whose { } starts here
static func _name_before(t: String, from: int) -> String:
	var b := t.rfind("{", from)
	if b < 1:
		return ""
	var n := t.rfind("\\", b)
	return t.substr(n, b - n).strip_edges() if n >= 0 else ""


## [row, place in it], or [] if the caret can't be there
func _find(pos: int) -> Array:
	for n in _rows.size():
		var r: Dictionary = _rows[n]
		if pos < r["a"] or pos > r["z"]:
			continue
		var s: Array = r["s"]
		for i in s.size():
			if pos >= s[i][0] and pos <= s[i][1]:
				return [n, i]
	return []


func _snapped(pos: int) -> int:
	if not _find(pos).is_empty():
		return pos
	var best := 0
	var far := 1 << 30
	for r: Dictionary in _rows:
		for s: Array in r["s"]:
			var d := mini(absi(s[1] - pos), absi(s[0] - pos))
			if d < far:
				far = d
				best = s[1]
	return best


# The LaTeX between two places of a row
func _between(r: Dictionary, i: int, j: int) -> String:
	return src.substr(r["s"][i][1], r["s"][j][0] - r["s"][i][1])


# The rows inside of one piece
func _inside(n: int, i: int) -> Array:
	var out: Array = []
	for k in _rows.size():
		if _rows[k]["up"] == n and _rows[k]["i"] == i:
			out.append(k)
	return out


# "^" and "_" for an exponent or index, "left" in growing brackets, "table" in a matrix, "text", or "part"
func _what(n: int) -> String:
	var r: Dictionary = _rows[n]
	if r["up"] < 0:
		return ""
	if r["text"]:
		return "text"
	var h: String = _holder(n)
	var b: String = src.left(r["a"]).strip_edges(false, true)
	if b.ends_with("{"):
		var c := b.left(-1).strip_edges(false, true).right(1)
		if c in ["^", "_"]:
			return c
		if not b.ends_with("}{") and not h.begins_with("\\begin"):
			return "part"
	if h.begins_with("\\left"):
		return "left"
	if h.begins_with("\\begin"):
		return "table"
	return "part"


func _holder(n: int) -> String:
	var r: Dictionary = _rows[n]
	return "" if r["up"] < 0 else _between(_rows[r["up"]], r["i"], r["i"] + 1)


# ================================================================ Changing

static func _ends_with_name(t: String) -> bool:
	if _name_end == null:
		_name_end = RegEx.create_from_string("\\\\[a-zA-Z]+$")
	return _name_end.search(t.right(40)) != null


static func _is_letter(c: String) -> bool:
	return c != "" and (c >= "a" and c <= "z" or c >= "A" and c <= "Z")


static func _glued(a: String, b: String) -> String:
	return a + " " + b if _is_letter(b.left(1)) and _ends_with_name(a) else a + b


# The next state, if it is a formula.
func _make(t: String, pos: int, what := "other") -> bool:
	var was := [src, at, anchor]
	src = t
	at = pos
	cmd = ""
	_read()
	if box.bad or not _is_whole():
		src = was[0]
		at = was[1]
		anchor = was[2]
		_read()
		return false
	at = _snapped(pos)
	anchor = at
	kind = what
	return true


## Puts LaTeX where the caret is. | is where the caret goes; what is selected goes there as well.
func put(t: String, what := "other") -> bool:
	_end_name()
	var sel := selection()
	var a := at
	var b := at
	var inner := ""
	if not sel.is_empty():
		a = sel[3]
		b = sel[4]
		inner = src.substr(a, b - a)
	var hole := t.find("|")
	if hole >= 0:
		t = t.left(hole) + t.substr(hole + 1)
		if inner != "":
			t = t.left(hole) + inner + t.substr(hole)
			hole += inner.length()
			# On to the next part that is empty, or behind it all
			var free := t.find("{}", hole)
			hole = free + 1 if free >= 0 else t.length()
	else:
		hole = t.length()
	var front := _glued(src.left(a), t)
	hole += front.length() - t.length()
	return _make(_glued(front, src.substr(b)), hole, what)


func _forget() -> void:
	_typed = []
	_from = -1
	_spaced = false


## A typed sign
func type(ch: String) -> void:
	if cmd != "":
		if _is_letter(ch):
			cmd += ch
			_read()
			return
		if cmd == "\\" and ch in ",;:!|{}%#&_":
			cmd = ""
			_read()
			put({"{": "\\{", "}": "\\}"}.get(ch, "\\" + ch))
			return
		_end_name()
		if ch in " {":
			return
	var here := _find(at)
	if here.is_empty():
		return
	var spaced := _spaced
	_spaced = false
	if _rows[here[0]]["text"]:
		_type_text(ch)
		return
	if _is_letter(ch) and ch.length() == 1:
		_letter(ch)
		return
	var just_word := not _typed.is_empty()
	_typed = []
	_words(true)
	here = _find(at)
	if ch != " ":
		_typed = []
	if spaced and src.left(at).ends_with(SPACE) and (ch in "=+-<>*,;:)/^_" or ch in "−–·×"):
		_make(src.left(at - SPACE.length()) + src.substr(at), at - SPACE.length(), "type")
		here = _find(at)
	match ch:
		" ":
			_space(here, spaced, just_word or not _typed.is_empty())
		"/", "÷":
			_over(here)
		"^", "_":
			_script(ch, here)
		"(", "[":
			put(ch + "|" + PAIRS[ch], "type")
		")", "]":
			_close_bracket(ch, here)
		"{":
			if _rows[here[0]]["s"].size() > 1 or not _what(here[0]) in ["part", "^", "_"]:
				put("\\{|\\}", "type")
		"}":
			_leave_part(here)
		"|":
			put("\\vert ", "type")
		"\\":
			if not selection().is_empty():
				_drop_selection()
			cmd = "\\"
			_read()
		"\"", "“", "”", "„", "«", "»":
			put("\\text{|}")
		"'", "’", "‘", "′", "`":
			put("'", "type")
		"*", "·", "•":
			put("\\cdot", "type")
		"×":
			put("\\times", "type")
		"−", "–", "-":
			if not _merged("+", "\\pm"):
				put("-", "type")
		"=":
			if not (_merged("<", "\\leq") or _merged(">", "\\geq") or _merged("!", "\\neq")):
				_leave_exponent(here)
				put("=", "type")
		">":
			if not (_merged("-", "\\to") or _merged("=", "\\Rightarrow") or _merged("\\leq", "\\Leftrightarrow")):
				put(">", "type")
		".":
			if not _merged("..", "\\dots"):
				put(".", "type")
		"—":
			put("-", "type")
		"%":
			put("\\%", "type")
		"#":
			put("\\#", "type")
		"~":
			put("\\sim", "type")
		"&":
			add_column()
		"$", "\t", "\n", "\r":
			pass
		_:
			if ch >= " ":
				put(ch, "type")
	_tidy()


func _type_text(ch: String) -> void:
	_typed = []
	if ch in "\\{}$^~\n\t" or ch == "-" and src.substr(at - 1, 1) == "-":
		if ch == "}":
			_leave_part(_find(at))
		return
	if ch in "\"“”„":
		_step_out(_find(at)[0])
		return
	if not selection().is_empty():
		_drop_selection()
	if ch in "%#&_":
		ch = "\\" + ch
	_make(src.left(at) + ch + src.substr(at), at + ch.length(), "type")


# Signs typed one after the other that mean something together
func _merged(first: String, both: String) -> bool:
	if not selection().is_empty() or not src.left(at).ends_with(first) or at <= _kept:
		return false
	var before := [src, at]
	var t := src
	var pos := at
	at -= first.length()
	anchor = at
	src = t.left(at) + t.substr(pos)
	_read()
	if _find(at).is_empty() or not put(both, "type"):
		src = before[0]
		at = before[1]
		anchor = at
		_read()
		return false
	_typed = before
	return true


# ---------------------------------------------------------------- Words

func _letter(ch: String) -> void:
	if not selection().is_empty():
		_drop_selection()
	var tail := _tail()
	if tail != "":
		var w := _word_in(tail, true)
		if w != "":
			var longer := false
			for n in range(w.length(), mini(tail.length(), 10) + 1):
				longer = longer or _begins(tail.right(n) + ch)
			if not longer:
				_words(true)
	_typed = []
	if _from < 0 or _from > at:
		_from = at
	if not put(ch, "type"):
		return
	_words(false)
	var here := _find(at)
	if not here.is_empty() and _rows[here[0]]["quiet"]:
		_step_out(here[0])
	_tidy()


# The letters right before the caret that were typed one by one
func _tail() -> String:
	var here := _find(at)
	if here.is_empty() or _from < 0:
		return ""
	var least := maxi(maxi(_rows[here[0]]["a"], _kept), _from)
	var a := at
	while a > least and _is_letter(src[a - 1]):
		a -= 1
	if a > 0 and src[a - 1] == "\\":
		return ""
	return src.substr(a, at - a)


static func _begins(t: String) -> bool:
	if _beginnings.is_empty():
		for w: String in WORDS:
			for n in range(1, w.length() + 1):
				_beginnings[w.left(n)] = true
	return _beginnings.has(t)


# The typed word at the end of these letters. While typing it waits as long as it could become a longer one.
static func _word_in(tail: String, done: bool) -> String:
	for n in range(mini(tail.length(), 10), 1, -1):
		var w := tail.right(n)
		if WORDS.has(w) and (n > 2 or n == tail.length() or w == "pi"):
			if not done:
				for c in "abcdefghijklmnopqrstuvwxyz":
					if _begins(w + c):
						return ""
			return w
		if not done and _begins(w) and n > 2:
			return ""
	return ""


func _words(done: bool) -> void:
	if cmd != "":
		return
	var here := _find(at)
	if here.is_empty() or _rows[here[0]]["text"] or _rows[here[0]]["quiet"] or anchor != at:
		return
	var w := _word_in(_tail(), done)
	if w == "":
		return
	var before := [src, at]
	var t := src.left(at - w.length())
	if t.ends_with(SPACE) and not t.ends_with(SPACE + SPACE) and not "|" in str(WORDS[w]) and _has_room(WORDS[w]):
		t = t.left(-SPACE.length())      # "x in A": the sign has room of its own
	src = t + src.substr(at)
	at = t.length()
	anchor = at
	_read()
	if _find(at).is_empty() or not put(WORDS[w], "type"):
		src = before[0]
		at = before[1]
		anchor = at
		_read()
		return
	_typed = before


# A \name is finished.
func _end_name() -> void:
	if cmd == "":
		return
	var name := cmd
	cmd = ""
	_read()
	if name == "\\" or PARTS.get(name, "-") == "":
		return
	var more: String = PARTS.get(name, "")
	if more == "" and Latex.box(name, disp).bad:
		more = "{|}"
		if Latex.box(name + "{x}", disp).bad:
			# Nothing we know: the letters stay.
			name = name.substr(1)
			more = ""
	put(name + more)


# ---------------------------------------------------------------- Signs with a meaning

# A space ends a part, and otherwise it is a space. Around signs such as + it goes again, they have their own.
func _space(here: Array, spaced: bool, worded: bool) -> void:
	var r: Dictionary = _rows[here[0]]
	_spaced = true
	# Under a sum or limit there are often several words.
	var wait := not spaced and _what(here[0]) == "_" and _is_big(_holder(here[0]))
	if r["up"] >= 0 and here[1] == r["s"].size() - 1 and r["s"].size() > 1 and _what(here[0]) != "table" and not wait:
		if spaced and src.left(at).ends_with(SPACE):
			_make(src.left(at - SPACE.length()) + src.substr(at), at - SPACE.length())
			here = _find(at)
		_step_out(here[0])
	elif not worded and selection().is_empty():
		if not spaced and here[1] > 0 and _has_room(_between(r, here[1] - 1, here[1])):
			return
		put(SPACE, "type")


const SPACE := "\\:"


# Signs that stand apart anyway
func _has_room(p: String) -> bool:
	return Latex.kind_of(p) in ["b", "r", "p"] or p in ["+", "-", "=", "<", ">", ","] or Latex.box(p, disp).cls == Latex.C.REL


## A space typed now goes behind the formula.
func wants_out() -> bool:
	return cmd == "" and is_empty()


# What is before the caret goes on top of a fraction.
func _over(here: Array) -> void:
	if not selection().is_empty():
		put("\\frac{|}{}")
		return
	var r: Dictionary = _rows[here[0]]
	var i: int = here[1]
	var from := i
	var depth := 0
	while from > 0:
		var p := _between(r, from - 1, from)
		var k := Latex.kind_of(p)
		if p in CLOSING:
			depth += 1
		elif p in OPENING:
			if depth == 0:
				break
			depth -= 1
			from -= 1
			if depth == 0 and i - from > 2 and _between(r, from, from + 1) in OPENING:
				# (a+b)/ : the brackets go, and it stops here unless something stands right before them.
				pass
			continue
		elif depth == 0 and (k in ["b", "r", "p"] or p in ["+", "-", ":", "\\quad", "\\,"] or _is_big(p) or Latex.box(p, disp).cls in [Latex.C.REL, Latex.C.PUNCT]):
			break
		from -= 1
	if depth > 0:
		from = i
	var top := _between(r, from, i) if from < i else ""
	# One pair of brackets around it all isn't needed any more.
	if i - from > 2 and _between(r, from, from + 1) == "(" and _between(r, i - 1, i) == ")" and _closes(r, from) == i - 1:
		top = _between(r, from + 1, i - 1)
	elif i - from == 1 and top.begins_with("\\left(") and top.ends_with("\\right)"):
		top = top.substr(6, top.length() - 13)
	var a: int = r["s"][from][1]
	var head := "\\frac{%s}{" % top
	var before := [src, at]
	if _make(src.left(a) + head + "}" + src.substr(r["s"][i][0]), a + (head.length() if top != "" else 6)):
		_typed = before


static func _is_big(p: String) -> bool:
	for n: String in ["\\sum", "\\prod", "\\int", "\\iint", "\\oint", "\\lim", "\\bigcup", "\\bigcap"]:
		if p.begins_with(n) and not _is_letter(p.substr(n.length(), 1)):
			return true
	return false


# Where the bracket that opens with this piece is closed again, or -1
func _closes(r: Dictionary, i: int) -> int:
	var depth := 0
	for j in range(i, r["s"].size() - 1):
		var p := _between(r, j, j + 1)
		if p in OPENING:
			depth += 1
		elif p in CLOSING:
			depth -= 1
			if depth == 0:
				return j
	return -1


func _opens(r: Dictionary, i: int) -> int:
	var depth := 0
	for j in range(i - 1, -1, -1):
		var p := _between(r, j, j + 1)
		if p in CLOSING:
			depth += 1
		elif p in OPENING:
			if depth == 0:
				return j
			depth -= 1
	return -1


func _script(ch: String, here: Array) -> void:
	var n: int = here[0]
	var r: Dictionary = _rows[n]
	var what := _what(n)
	if r["s"].size() == 1 and what == ch:
		return                           # sum_ : we are there already
	if what == "_" and ch == "^" and here[1] == r["s"].size() - 1 and r["s"].size() > 1:
		_step_out(n)                     # x_i^2 is the square of x_i
		here = _find(at)
		n = here[0]
		r = _rows[n]
	if not selection().is_empty():
		var s := selection()
		at = s[4]
		anchor = at
		here = _find(at)
	# One of each is enough.
	if here[1] > 0:
		for k: int in _inside(here[0], here[1] - 1):
			if _what(k) == ch and _ends_piece(k):
				at = _rows[k]["s"][-1][1]
				anchor = at
				return
	put(ch + "{|}")


# The exponent belongs to the piece itself and not to something inside of it: nothing but other { } comes after it.
func _ends_piece(n: int) -> bool:
	var rest := _between_ends(n).strip_edges()
	return rest == "}" or rest.begins_with("}") and rest.substr(1).strip_edges().left(1) in ["^", "_"]


func _between_ends(n: int) -> String:
	var r: Dictionary = _rows[n]
	var end: int = _rows[r["up"]]["s"][r["i"] + 1][0]
	return src.substr(r["z"], end - r["z"])


func _close_bracket(ch: String, here: Array) -> void:
	# From inside a fraction or exponent it closes the bracket around that.
	var n: int = here[0]
	var out := n
	while selection().is_empty() and _opens(_rows[out], here[1] if out == n else _rows[out]["s"].size() - 1) < 0 and _what(out) in ["part", "^", "_"] and here[1] == _rows[n]["s"].size() - 1:
		var up: int = _rows[out]["up"]
		var i: int = _rows[out]["i"]
		if _opens(_rows[up], i) >= 0 or _what(up) == "left" and i == _rows[up]["s"].size() - 2:
			_step_out(out)
			here = _find(at)
			break
		if i != _rows[up]["s"].size() - 2:
			break
		out = up
	n = here[0]
	var r: Dictionary = _rows[n]
	var i: int = here[1]
	if i < r["s"].size() - 1:
		var next := _between(r, i, i + 1)
		if next in CLOSING and _opens(r, i) >= 0:
			_make(src.left(r["s"][i][1]) + ch + src.substr(r["s"][i + 1][0]), r["s"][i][1] + 1, "type")
			return
	elif _what(n) == "left":
		var rest := _between_ends(n)
		if rest.begins_with("\\right") and rest.length() == 7:
			var z: int = r["z"]
			_make(src.left(z) + "\\right" + ch + src.substr(z + 7), z + 7, "type")
			return
	put(ch, "type")


# } goes on to the next part, or out.
func _leave_part(here: Array) -> void:
	var n: int = here[0]
	var r: Dictionary = _rows[n]
	if r["up"] < 0:
		return
	for k: int in _inside(r["up"], r["i"]):
		if _rows[k]["a"] > r["z"] and _rows[k]["s"].size() == 1 and _what(k) == "part":
			at = _rows[k]["a"]
			anchor = at
			return
	_step_out(n)


func _step_out(n: int) -> void:
	var r: Dictionary = _rows[n]
	if r["up"] >= 0:
		at = _rows[r["up"]]["s"][r["i"] + 1][1]
		anchor = at


# There is no = in an exponent.
func _leave_exponent(here: Array) -> void:
	while not here.is_empty() and selection().is_empty() and _what(here[0]) == "^" and here[1] > 0 and here[1] == _rows[here[0]]["s"].size() - 1 and not _is_big(_holder(here[0])):
		_step_out(here[0])
		here = _find(at)


# Brackets around the caret fit what is in them.
func _tidy() -> void:
	if cmd != "":
		return
	for turn in 8:
		if not _tidy_once():
			return


func _tidy_once() -> bool:
	var here := _find(at)
	if here.is_empty():
		return false
	var n: int = here[0]
	var i: int = here[1]
	while n >= 0:
		var r: Dictionary = _rows[n]
		if _what(n) == "left":
			var s: Array = r["s"][0]
			var h := _holder(n)
			var k: float = s[4]
			if not "\\middle" in h and h.length() > 13 and h[5] in "([" and h[-1] in ")]" and s[7] < 0.95 * k and s[8] < 0.42 * k and h.substr(h.length() - 7, 6) == "\\right":
				var u: Dictionary = _rows[r["up"]]
				var a: int = u["s"][r["i"]][1]
				var z: int = u["s"][r["i"] + 1][0]
				return _swap(_glued(src.left(a), h.substr(5, h.length() - 12)) + h[-1] + src.substr(z), at - 5)
		elif not r["text"] and r["s"].size() > 3:
			var o := _opens(r, i)
			var c := _closes(r, o) if o >= 0 else -1
			if c > o + 1:
				var t := _between(r, o + 1, c)
				var b: RefCounted = Latex.box(t, disp)
				if b.h > 0.95 or b.d > 0.42:
					var a: int = r["s"][o][1]
					var z: int = r["s"][c][1]
					return _swap(src.left(a) + "\\left" + src.substr(a, z - a) + "\\right" + src.substr(z), at + 5)
		i = r["i"]
		n = r["up"]
	return false


func _swap(t: String, pos: int) -> bool:
	var k := kind
	var typed := _typed
	var ok := _make(t, pos)
	kind = k
	_typed = typed
	return ok


# ================================================================ Deleting

## Backspace. False when there is nothing before the caret.
func back() -> bool:
	_spaced = false
	kind = "delete"
	if cmd != "":
		cmd = cmd.left(-1)
		_read()
		return true
	if not _typed.is_empty():
		# What was typed comes back.
		var t := _typed
		_typed = []
		src = t[0]
		at = t[1]
		anchor = at
		_kept = at
		_read()
		return true
	if not selection().is_empty():
		_drop_selection()
		return true
	var here := _find(at)
	var n: int = here[0]
	var i: int = here[1]
	var r: Dictionary = _rows[n]
	if i == 0:
		return false if r["up"] < 0 else _dissolve(n)
	if not r["text"]:
		var inner := _inside(n, i - 1)
		if not inner.is_empty() and not inner.all(func(k: int) -> bool: return _rows[k]["quiet"] or _rows[k]["s"].size() == 1):
			at = _rows[inner[-1]]["s"][-1][1]
			anchor = at
			return true
		# An empty pair of brackets goes together.
		if i < r["s"].size() - 1 and PAIRS.get(_between(r, i - 1, i), "") == _between(r, i, i + 1):
			_cut(r["s"][i - 1][1], r["s"][i + 1][0])
			return true
	if not _cut(r["s"][i - 1][1], r["s"][i][0]):
		_cut(r["s"][i - 1][0], r["s"][i][1])
	_tidy()
	return true


## The Delete key. False when there is nothing behind the caret.
func forward() -> bool:
	_end_name()
	_forget()
	kind = "delete"
	if not selection().is_empty():
		_drop_selection()
		return true
	var here := _find(at)
	var n: int = here[0]
	var i: int = here[1]
	var r: Dictionary = _rows[n]
	if i == r["s"].size() - 1:
		if r["up"] < 0:
			return false
		_step_out(n)
		return true
	var inner := _inside(n, i)
	if not inner.is_empty() and not inner.all(func(k: int) -> bool: return _rows[k]["quiet"] or _rows[k]["s"].size() == 1):
		at = _rows[inner[0]]["a"]
		anchor = at
		return true
	_cut(r["s"][i][1], r["s"][i + 1][0])
	_tidy()
	return true


func _cut(a: int, b: int) -> bool:
	_kept = mini(_kept, a)
	return _make(_glued(src.left(a), src.substr(b)), a, "delete")


# Backspace at the start of a part: the part goes, what is in it stays.
func _dissolve(n: int) -> bool:
	var r: Dictionary = _rows[n]
	var u: Dictionary = _rows[r["up"]]
	var a: int = u["s"][r["i"]][1]
	var z: int = u["s"][r["i"] + 1][0]
	var all := _inside(r["up"], r["i"])
	var what := _what(n)
	var bare := all.all(func(k: int) -> bool: return _rows[k]["s"].size() == 1)
	if what in ["^", "_"]:
		# x^{2} : only the exponent
		var from := src.rfind(what, r["a"])
		var to := src.find("}", r["z"]) + 1
		var inner := src.substr(r["a"], r["z"] - r["a"]).strip_edges()
		var rest := src.substr(to, z - to)
		if rest.strip_edges() == "":
			if not _make(_glued(_glued(src.left(from), inner), src.substr(to)), from, "delete"):
				at = a
		elif inner == "":
			if _make(_glued(src.left(from), src.substr(to)), z - (to - from), "delete"):
				return true
			at = a
		else:
			at = a
		anchor = at
		return true
	if bare and not _holder(n).begins_with(LINES):
		_cut(a, z)
		return true
	if what == "table":
		var g := _grid(n)
		if _holder(n).begins_with(LINES):
			if g[2] == 0 or g[2] == 1 and _rows[g[0][g[1]][0]]["quiet"]:
				if g[1] == 0:
					return false
				_join_lines(g)
				return true
		var line: Array = g[0][g[1]] if not g.is_empty() else []
		if g.size() > 0 and g[0].size() > 1 and g[2] == 0 and line.all(func(k: int) -> bool: return _rows[k]["s"].size() == 1):
			_drop_line(g)
		else:
			_back_one()
		return true
	if what == "text":
		at = a
		anchor = at
		return true
	var t := ""
	var pos := a
	for k: int in all:
		if k == n:
			pos = a + t.length()
		t = _glued(t, src.substr(_rows[k]["a"], _rows[k]["z"] - _rows[k]["a"]).strip_edges())
	if not _make(_glued(_glued(src.left(a), t), src.substr(z)), pos, "delete"):
		at = a
		anchor = a
	return true


func _back_one() -> void:
	var l := _places()
	for i in range(l.size() - 1, -1, -1):
		if l[i] < at and _find(l[i]) != _find(at):
			at = l[i]
			break
	anchor = at


func _drop_selection() -> void:
	var s := selection()
	if not s.is_empty():
		_cut(s[3], s[4])


# ================================================================ Moving

# All places in the order of the LaTeX
func _places() -> Array[int]:
	var out: Array[int] = []
	var lines := _all_lines()
	for r: Dictionary in _rows:
		if r["quiet"] or lines and r["up"] < 0:
			continue
		for s: Array in r["s"]:
			out.append(s[1])
	out.sort()
	return out


## One place on, false at the end of the formula.
func move(right: bool, select := false) -> bool:
	_end_name()
	_words(true)
	_forget()
	var sel := selection()
	if not sel.is_empty() and not select:
		at = sel[4] if right else sel[3]
		at = _snapped(at)
		anchor = at
		return true
	var l := _places()
	var here := _find(at)
	if right:
		for p in l:
			if p > at and _find(p) != here:
				at = p
				if not select:
					anchor = at
				return true
	else:
		for k in range(l.size() - 1, -1, -1):
			if l[k] < at and _find(l[k]) != here:
				at = l[k]
				if not select:
					anchor = at
				return true
	return false


## To the part above or below. False when there is none.
func climb(down: bool, select := false) -> bool:
	_end_name()
	_words(true)
	_forget()
	var here := _find(at)
	var n: int = here[0]
	var i: int = here[1]
	var mine: Array = _rows[n]["s"][i]
	var way := 1.0 if down else -1.0
	# An exponent or a fraction right beside the caret
	for j: int in [i - 1, i]:
		if j < 0 or j >= _rows[n]["s"].size() - 1:
			continue
		if _to_row(_inside(n, j), mine, way, select):
			return true
	while _rows[n]["up"] >= 0:
		var up: int = _rows[n]["up"]
		if _to_row(_inside(up, _rows[n]["i"]).filter(func(k: int) -> bool: return k != n), mine, way, select):
			return true
		# From an exponent back to the line
		if _what(n) == ("^" if down else "_"):
			at = _rows[up]["s"][_rows[n]["i"] + 1][1]
			if not select:
				anchor = at
			return true
		n = up
	return false


func _to_row(rows: Array, mine: Array, way: float, select: bool) -> bool:
	var best := INF
	var to := -1
	for k: int in rows:
		if _rows[k]["quiet"]:
			continue
		for s: Array in _rows[k]["s"]:
			var dy: float = (s[3] - mine[3]) * way
			if dy < 0.15:
				continue
			var d: float = absf(s[2] - mine[2]) + dy * 3.0
			if d < best:
				best = d
				to = s[1]
	if to < 0:
		return false
	at = to
	if not select:
		anchor = at
	return true


## Whether Tab has somewhere to go: an empty part further on, or another cell.
func has_next() -> bool:
	_end_name()
	_words(true)
	for r: Dictionary in _rows:
		if r["s"].size() == 1 and r["up"] >= 0 and not r["quiet"] and r["a"] > at:
			return true
	var n := _cell()
	if n < 0 or not in_table():
		return false
	var g := _grid(n)
	return g[1] < g[0].size() - 1 or g[2] < g[0][g[1]].size() - 1


## To the next part that is still empty, or out of this one. False when that leaves the formula.
func next(back_ := false) -> bool:
	_end_name()
	_words(true)
	_forget()
	var l: Array[int] = []
	for r: Dictionary in _rows:
		if r["s"].size() == 1 and r["up"] >= 0 and not r["quiet"]:
			l.append(r["a"])
	l.sort()
	if back_:
		l.reverse()
	for p in l:
		if p < at if back_ else p > at:
			at = p
			anchor = at
			return true
	var here := _find(at)
	if _rows[here[0]]["up"] < 0:
		return false
	if _what(here[0]) == "table":
		var g := _grid(here[0])
		if not g.is_empty():
			var flat: Array = []
			for line: Array in g[0]:
				flat.append_array(line)
			var k: int = flat.find(here[0]) + (-1 if back_ else 1)
			if k >= 0 and k < flat.size():
				at = _rows[flat[k]]["s"][-1][1]
				anchor = at
				return true
	if back_:
		at = _rows[_rows[here[0]]["up"]]["s"][_rows[here[0]]["i"]][1]
		anchor = at
	else:
		_step_out(here[0])
	return true


## To the start or end of this part, then of the formula
func to_end(end: bool, select := false) -> void:
	_end_name()
	_words(true)
	_forget()
	var r: Dictionary = _rows[_find(at)[0]]
	var p: int = r["s"][-1][1] if end else r["s"][0][1]
	at = p if p != at else (src.length() if end else _snapped(0))
	if not select:
		anchor = at


# ================================================================ Touching and selecting

## The caret goes where the finger is. p is in the measure of the formula, from the start of its baseline.
func tap(p: Vector2, select := false) -> void:
	_end_name()
	if not select:
		_words(true)
	_forget()
	var best := INF
	var row := 0
	var lines := _all_lines()
	for n in _rows.size():
		var r: Dictionary = _rows[n]
		if r["quiet"] or lines and n == 0:
			continue
		var d := _row_rect(r).grow(0.1 if r["up"] >= 0 else 0.0)
		var off := Vector2(maxf(maxf(d.position.x - p.x, p.x - d.end.x), 0.0), maxf(maxf(d.position.y - p.y, p.y - d.end.y), 0.0)).length()
		off += minf(d.size.x * d.size.y, 100.0) * 0.0001
		if off < best:
			best = off
			row = n
	var near := INF
	var to := at
	for s: Array in _rows[row]["s"]:
		if absf(s[2] - p.x) < near - 0.001:
			near = absf(s[2] - p.x)
			to = s[1]
	at = to
	if not select:
		anchor = at


func _row_rect(r: Dictionary) -> Rect2:
	var a: Array = r["s"][0]
	var z: Array = r["s"][-1]
	var h := maxf(a[7], 0.5 * a[4])
	var d := maxf(a[8], 0.12 * a[4])
	return Rect2(a[2], a[3] - h, z[2] - a[2] + (0.44 * a[4] if a[6] else 0.0), h + d)


## All of this part, then all of the formula
func select_part() -> void:
	_end_name()
	_forget()
	var here := _find(at)
	var n: int = here[0]
	while n > 0 and _rows[n]["s"].size() == 1 and _rows[n]["up"] >= 0:
		n = _rows[n]["up"]
	var r: Dictionary = _rows[n]
	anchor = r["s"][0][1]
	at = r["s"][-1][1]


func select_all() -> void:
	_end_name()
	_words(true)
	_forget()
	anchor = _snapped(0)
	at = src.length()


func has_all() -> bool:
	return mini(at, anchor) <= _snapped(0) and maxi(at, anchor) == src.length()


## [row, first place, last place, from, to] of what is selected: whole pieces of one row. [] when nothing is.
func selection() -> Array:
	if anchor == at or cmd != "":
		return []
	var a := _find(anchor)
	var b := _find(at)
	if a.is_empty() or b.is_empty() or a == b:
		return []
	# Up to the row that both are in
	var ups := {}
	var n: int = a[0]
	var lo: int = a[1]
	var hi: int = a[1]
	while n >= 0:
		ups[n] = [lo, hi]
		lo = _rows[n]["i"]
		hi = lo + 1
		n = _rows[n]["up"]
	n = b[0]
	lo = b[1]
	hi = b[1]
	while n >= 0 and not ups.has(n):
		lo = _rows[n]["i"]
		hi = lo + 1
		n = _rows[n]["up"]
	if n < 0:
		return []
	lo = mini(lo, ups[n][0])
	hi = maxi(hi, ups[n][1])
	if lo == hi:
		return []
	var s: Array = _rows[n]["s"]
	return [n, lo, hi, s[lo][1], s[hi][0]]


func selected() -> String:
	var s := selection()
	return "" if s.is_empty() else src.substr(s[3], s[4] - s[3]).strip_edges()


func cut_selected() -> void:
	_forget()
	_drop_selection()


## LaTeX from elsewhere. Words become text. False when it is neither.
func paste(t: String) -> bool:
	_end_name()
	_words(true)
	_forget()
	t = t.replace("\r", " ").replace("\n", " ").strip_edges()
	for p: Array in [["$$", "$$"], ["\\[", "\\]"], ["\\(", "\\)"], ["$", "$"]]:
		if t.length() > 3 and t.begins_with(p[0]) and t.ends_with(p[1]):
			t = t.substr(p[0].length(), t.length() - p[0].length() - p[1].length()).strip_edges()
			break
	if t == "":
		return false
	var here := _find(at)
	if _rows[here[0]]["text"]:
		var ok := true
		for ch in t:
			_type_text(ch)
		return ok
	var words := RegEx.create_from_string("(?<![\\\\a-zA-Z{])[a-zA-ZäöüÄÖÜéèà]{2,} +[a-zA-ZäöüÄÖÜéèà]{2,}").search(t) != null and not "\\" in t
	if not words and not Latex.box(t, disp).bad and not "\\newcommand" in t and not "%" in t.replace("\\%", ""):
		if _put_plain(with_braces(t, disp)):
			return true
	var safe := ""
	for ch in t:
		safe += "" if ch in "\\{}$^~" else ("\\" + ch if ch in "%#&_" else ch)
	return _put_plain("\\text{%s}" % safe.replace("--", "-"))


# put() without a meaning for |
func _put_plain(t: String) -> bool:
	if not selection().is_empty():
		_drop_selection()
	var front := _glued(src.left(at), t)
	return _make(_glued(front, src.substr(at)), front.length())


# ================================================================ Parts around a part

const ACCENTS := ["\\vec", "\\hat", "\\bar", "\\dot", "\\ddot", "\\tilde", "\\overline", "\\underline"]


# The piece around the caret or right before it, or the selected one, that starts with one of these names:
# [from, to, where its content starts, where that ends], or []
func _around(names: Array) -> Array:
	var spots: Array = []                # [row, piece]
	var sel := selection()
	if not sel.is_empty():
		if sel[2] - sel[1] == 1:
			spots.append([sel[0], sel[1]])
		var r: Dictionary = _rows[sel[0]]
		if sel[1] == 0 and sel[2] == r["s"].size() - 1 and r["up"] >= 0:
			spots.append([r["up"], r["i"]])
	else:
		var here := _find(at)
		var n: int = here[0]
		if here[1] > 0:
			spots.append([n, here[1] - 1])
		if _rows[n]["up"] >= 0:
			spots.append([_rows[n]["up"], _rows[n]["i"]])
	for q: Array in spots:
		var p := _between(_rows[q[0]], q[1], q[1] + 1)
		for name: String in names:
			if p.begins_with(name) and not _is_letter(p.substr(name.length(), 1)):
				var inner := _inside(q[0], q[1])
				if not inner.is_empty():
					var a: int = _rows[q[0]]["s"][q[1]][1]
					return [a, a + p.length(), _rows[inner[-1]]["a"], _rows[inner[-1]]["z"]]
	return []


# What is inside of a piece takes its place.
func _unwrap(w: Array) -> bool:
	var inner := src.substr(w[2], w[3] - w[2]).strip_edges()
	var off := clampi(at - int(w[2]), 0, inner.length())
	if at >= w[1]:
		off = inner.length()
	var chosen := not selection().is_empty()
	if not _make(_glued(_glued(src.left(w[0]), inner), src.substr(w[1])), int(w[0]) + off):
		return false
	if chosen and inner != "":
		anchor = _snapped(w[0])
		at = _snapped(int(w[0]) + inner.length())
	return true


## For the buttons: an arrow, hat or bar goes on, or off again when it is there already.
func put_or_take(t: String) -> void:
	_end_name()
	_words(true)
	_forget()
	var name := t.left(t.find("{"))
	if name in ACCENTS:
		var w := _around([name])
		if not w.is_empty():
			_unwrap(w)
			return
	put(t)


# Color or size of what is selected. arg "" takes it away.
func _dress(name: String, arg: String) -> bool:
	_end_name()
	_forget()
	if selection().is_empty():
		return false
	var w := _around([name])
	if not w.is_empty():
		if arg == "":
			return _unwrap(w)
		var head := name + "{" + arg + "}{"
		var inner := src.substr(w[2], w[3] - w[2])
		var t := src.left(w[0]) + head + inner + "}" + src.substr(w[1])
		if not _make(t, int(w[0]) + head.length() + inner.length() + 1):
			return false
		anchor = _snapped(w[0])
		return true
	if arg == "":
		return true
	var s := selection()
	var text := src.substr(s[3], s[4] - s[3])
	var whole := name + "{" + arg + "}{" + text + "}"
	var front := _glued(src.left(s[3]), whole)
	if not _make(front + src.substr(s[4]), front.length()):
		return false
	anchor = _snapped(front.length() - whole.length())
	return true


## False when nothing is selected: then it is meant for the whole formula.
func color(c: Variant) -> bool:
	return _dress("\\textcolor", "" if c == null else "#" + (c as Color).to_html(false))


const SIZES := [0.5, 0.6, 0.7, 0.85, 1.0, 1.2, 1.5, 2.0, 2.5, 3.0]


static func next_size(now: float, more: bool) -> float:
	var near := 0
	for i in SIZES.size():
		if absf(SIZES[i] - now) < absf(SIZES[near] - now):
			near = i
	return SIZES[clampi(near + (1 if more else -1), 0, SIZES.size() - 1)]


func resize(more: bool) -> bool:
	if selection().is_empty():
		return false
	var w := _around(["\\scalebox"])
	var now := 1.0
	if not w.is_empty():
		now = src.substr(int(w[0]) + 10, 6).to_float()
	var k := next_size(now, more)
	return _dress("\\scalebox", "" if is_equal_approx(k, 1.0) else String.num(k, 2))


# ================================================================ Lines

# The row of the line the caret is in, when the formula has several. -1 otherwise
func _line_row() -> int:
	var here := _find(at)
	var n: int = here[0] if not here.is_empty() else -1
	while n >= 0 and not _holder(n).begins_with(LINES):
		n = _rows[n]["up"]
	return n


## Enter: a new line. False on an empty last line: that one goes, and the formula is done.
func new_line() -> bool:
	_end_name()
	_words(true)
	_forget()
	if not selection().is_empty():
		_drop_selection()
	if _cell() >= 0 and not _holder(_cell()).begins_with(LINES):
		return add_line()
	if _line_row() < 0 and _all_lines():
		at = _rows[_inside(0, 0)[-1]]["z"]
		anchor = at
	var n := _line_row()
	if n < 0:
		# The first one: out of whatever part it is in, then everything becomes two lines.
		var here := _find(at)
		while _rows[here[0]]["up"] >= 0:
			_step_out(here[0])
			here = _find(at)
		var a := src.left(at).strip_edges(false, true)
		if a == "" and src.strip_edges() == "":
			return false
		var head := LINES + "&" + a + "\\\\&"
		return _make(head + src.substr(at).strip_edges() + LINES_END, head.length())
	var g := _grid(n)
	var line: Array = g[0][g[1]]
	if g[1] == g[0].size() - 1 and g[1] > 0 and line.all(func(k: int) -> bool: return _rows[k]["s"].size() == 1):
		_join_lines(g)
		at = src.length()
		anchor = at
		return false
	# Out of a fraction or the like first
	while _find(at)[0] != n:
		_step_out(_find(at)[0])
	return _make(src.left(at) + "\\\\" + "&".repeat(g[2]) + src.substr(at), at + 2 + int(g[2]))


# The line of this grid goes on in the one before. One line alone needs nothing around it.
func _join_lines(g: Array) -> void:
	var line: Array = g[0][g[1]]
	var before: Array = g[0][g[1] - 1]
	var a: int = _rows[before[-1]]["z"]
	var col := 1 if _rows[line[0]]["quiet"] and line.size() > 1 else 0
	var z: int = _rows[line[col]]["a"]
	var pos := a
	var t := src.left(a)
	var rest := src.substr(z)
	pos = t.length()
	t = _glued(t, rest)
	if g[0].size() == 2:
		# Only one is left.
		var h := _holder(g[0][0][0])
		var from: int = _rows[_rows[g[0][0][0]]["up"]]["s"][_rows[g[0][0][0]]["i"]][1]
		var end := from + h.length() - (src.length() - t.length())
		var inner := t.substr(from + LINES.length(), end - from - LINES.length() - LINES_END.length())
		if inner.begins_with("&"):
			inner = inner.substr(1)
			pos -= 1
		if not _has_and(inner):
			pos -= LINES.length()
			if _make(_glued(t.left(from), inner) + t.substr(end), pos, "delete"):
				return
			pos = a
	_make(t, pos, "delete")


static func _has_and(t: String) -> bool:
	return "&" in t.replace("\\&", "") and not "\\begin" in t


# ================================================================ Tables

# [lines of rows, line, column] of the matrix this cell is in
func _grid(n: int) -> Array:
	var r: Dictionary = _rows[n]
	var lines: Array = [[]]
	var spot := Vector2i.ZERO
	var last := -1
	for k: int in _inside(r["up"], r["i"]):
		if last >= 0 and "\\\\" in src.substr(_rows[last]["z"], _rows[k]["a"] - _rows[last]["z"]):
			lines.append([])
		lines[-1].append(k)
		if k == n:
			spot = Vector2i(lines.size() - 1, lines[-1].size() - 1)
		last = k
	return [lines, spot.x, spot.y]


# The cell of a table the caret is in, also from deeper inside. -1 when it is in none.
func _cell() -> int:
	var here := _find(at)
	var n: int = here[0] if not here.is_empty() else -1
	while n >= 0 and _what(n) != "table":
		n = _rows[n]["up"]
	return n


func in_table() -> bool:
	return _cell() >= 0 and not _holder(_cell()).begins_with(LINES)


## How many rows and columns the matrix around the caret has
func table_size() -> Vector2i:
	if not in_table():
		return Vector2i.ZERO
	var g := _grid(_cell())
	var cols := 0
	for l: Array in g[0]:
		cols = maxi(cols, l.size())
	return Vector2i(g[0].size(), cols)


## Gives the matrix around the caret another size. What no longer fits goes.
func set_table_size(rows: int, cols: int) -> bool:
	_end_name()
	_words(true)
	_forget()
	if not in_table():
		return false
	var n := _cell()
	var g := _grid(n)
	var lines := PackedStringArray()
	var pos := 0
	var out := ""
	var line: int = mini(g[1], rows - 1)
	var col: int = mini(g[2], cols - 1)
	for y in rows:
		if y > 0:
			out += "\\\\"
		for x in cols:
			if x > 0:
				out += "&"
			if y < g[0].size() and x < g[0][y].size():
				var r: Dictionary = _rows[g[0][y][x]]
				out += src.substr(r["a"], r["z"] - r["a"]).strip_edges()
			if y == line and x == col:
				pos = out.length()
	var first: Dictionary = _rows[g[0][0][0]]
	var last: Dictionary = _rows[g[0][-1][-1]]
	var head := src.left(first["a"])
	var h := _holder(n)
	if h.begins_with("\\begin{array}{"):
		var e := head.rfind("}")
		head = head.left(head.rfind("{", e) + 1) + "c".repeat(cols) + "}"
	return _make(head + out + src.substr(last["z"]), head.length() + pos)


## A new matrix. kind: pmatrix, bmatrix, vmatrix, matrix or cases
func put_table(rows: int, cols: int, which := "pmatrix") -> bool:
	var line := "&".repeat(cols - 1)
	var t := "\\begin{%s}" % which
	for y in rows:
		t += ("" if y == 0 else "\\\\") + ("|" if y == 0 else "") + line
	return put(t + "\\end{%s}" % which)


func add_line() -> bool:
	_end_name()
	_words(true)
	_forget()
	var n := _cell()
	if n < 0:
		return false
	var g := _grid(n)
	var cols := 0
	for l: Array in g[0]:
		cols = maxi(cols, l.size())
	var z: int = _rows[g[0][g[1]][-1]]["z"]
	return _make(src.left(z) + "\\\\" + "&".repeat(cols - 1) + src.substr(z), z + 2)


func add_column() -> bool:
	_end_name()
	_words(true)
	_forget()
	var n := _cell()
	if n < 0:
		return false
	var g := _grid(n)
	var t := src
	var pos := 0
	for i in range(g[0].size() - 1, -1, -1):
		var l: Array = g[0][i]
		var z: int = _rows[l[mini(g[2], l.size() - 1)]]["z"]
		t = t.left(z) + "&" + t.substr(z)
		if i == g[1]:
			pos = z + 1
		elif i < g[1]:
			pos += 1
	var h := _holder(n)
	if h.begins_with("\\begin{array}"):
		# {cc} says how many there are.
		var a: int = _rows[_rows[n]["up"]]["s"][_rows[n]["i"]][1]
		var e := t.find("}", a + 14)
		t = t.left(e) + "c" + t.substr(e)
		pos += 1
	return _make(t, pos)


func _drop_line(g: Array) -> void:
	var line: Array = g[0][g[1]]
	var a: int
	var z: int
	var to: int
	if g[1] > 0:
		a = _rows[g[0][g[1] - 1][-1]]["z"]
		z = _rows[line[-1]]["z"]
		to = a
	else:
		a = _rows[line[0]]["a"]
		z = _rows[g[0][1][0]]["a"]
		to = a
	_make(src.left(a) + src.substr(z), to, "delete")


# ================================================================ For drawing

## The caret: [x, y of its baseline, size]
func caret() -> Array:
	var pos := at
	if cmd != "":
		pos = _glued(src.left(at), _shown_name()).length()
	var here := _find(pos)
	if here.is_empty():
		return [box.w, 0.0, 1.0]
	var s: Array = _rows[here[0]]["s"][here[1]]
	return [s[2], s[3], s[4]]


## The part the caret is in, without size when that is the whole formula
func part() -> Rect2:
	var here := _find(at)
	if here.is_empty() or cmd != "" or _rows[here[0]]["up"] < 0 or _rows[here[0]]["s"].size() == 1:
		return Rect2()
	return _row_rect(_rows[here[0]])


## Where something is still missing
func gaps() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r: Dictionary in _rows:
		var s: Array = r["s"][0]
		if s[6] and not r["quiet"]:
			out.append(Rect2(s[2], s[3] - 0.6 * s[4], 0.44 * s[4], 0.62 * s[4]))
	return out


func selected_rect() -> Rect2:
	var s := selection()
	if s.is_empty():
		return Rect2()
	var r: Dictionary = _rows[s[0]]
	var all := _row_rect(r)
	var x0: float = r["s"][s[1]][2]
	return Rect2(x0, all.position.y, r["s"][s[2]][2] - x0, all.size.y)

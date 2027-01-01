extends RefCounted
## Works out a formula written in LaTeX: numbers, equations with one unknown, integrals with limits, sums. Says whether
## both sides of an equation are the same, and which function a graph can be drawn of. What it does not know it leaves
## alone, rather than to give a wrong answer.

const Maths := preload("res://maths.gd")

const NAMES := ["arcsin", "arccos", "arctan", "sinh", "cosh", "tanh", "sin", "cos", "tan", "cot", "sec", "csc", "exp", "log", "ln", "lg", "lim", "max", "min", "det", "gcd", "sup", "inf"]
const INVERSE := {"sin": "asin", "cos": "acos", "tan": "atan", "arcsin": "asin", "arccos": "acos", "arctan": "atan"}
const SIGNS := {"\\cdot": "*", "\\times": "*", "\\ast": "*", "*": "*", "\\div": "/", "/": "/", ":": "/"}
const NOTHING := ["\\left", "\\right", "\\,", "\\;", "\\!", "\\:", "\\ ", "\\quad", "\\qquad", "\\displaystyle", "\\textstyle", "\\limits", "\\nolimits", "~"]
const SAME := ["=", "\\approx", "\\triangleq", ":="]
const MARK := "\uE010"                  # around the name of an unknown

var _t := PackedStringArray()
var _i := 0
var _bad := false
var _bars := 0
var _ints := 0
var _by := ""                           # what an integral is taken by, when that stood in a fraction
var _bound := {}
var _free := {}


## sin, cos and so on were read letter by letter. As names they are set upright, and apart from what follows.
static func neat(src: String) -> String:
	var out := ""
	var i := 0
	while i < src.length():
		if src[i] == "\\":
			var n := i + 1
			while n < src.length() and _is_letter(src[n]):
				n += 1
			n = maxi(n, i + 2)
			if src.substr(i, n - i) == "\\text" and src.find("}", n) >= 0:
				n = src.find("}", n) + 1
			out += src.substr(i, n - i)
			i = n
			continue
		var hit := ""
		if _is_letter(src[i]):
			for w: String in NAMES:
				if src.substr(i, w.length()) == w and not (w in ["ln", "lg", "sup", "inf", "det"] and i > 0 and _is_letter(src[i - 1]) and src.substr(i + w.length(), 1) != "("):
					hit = w
					break
		if hit == "":
			out += src[i]
			i += 1
			continue
		out += "\\" + hit
		i += hit.length()
		if i < src.length() and _is_letter(src[i]):
			out += " "
	return out


static func _is_letter(c: String) -> bool:
	return c >= "a" and c <= "z" or c >= "A" and c <= "Z"


## {"text", "latex", "kind": "value", "solve" or "check", "ok", "graph"}, with only what there is to say
func work_out(src: String) -> Dictionary:
	if src.contains("\\text") or src.contains("\\quad"):
		return {}
	_split(src)
	var out := {}
	var sides: Array[String] = []
	var from := 0
	var ends: Array[Vector2i] = []
	var free: Array = []
	while not _bad and _i < _t.size():
		_free = {}
		from = _i
		sides.append(_sum())
		ends.append(Vector2i(from, _i))
		free.append(_free)
		if _i < _t.size():
			if not _t[_i] in SAME:
				return {}
			_i += 1
	if _bad or sides.is_empty():
		return {}
	var open: bool = _t[_t.size() - 1] in SAME
	var all := {}
	for f: Dictionary in free:
		all.merge(f)
	var m := Maths.new()
	# y = ..., f(x) = ... or only the one side with an x in it
	if not open and sides.size() <= 2:
		var last: Dictionary = free[-1]
		var left := PackedStringArray() if sides.size() == 1 else _t.slice(ends[0].x, ends[0].y)
		var named := left.size() == 1 and not last.has(left[0]) or left.size() == 4 and left[1] == "(" and left[3] == ")" and last.has(left[2])
		if last.size() == 1 and (sides.size() == 1 or named and _is_letter(left[0]) and (left[0] == "y" or ends[1].y - ends[1].x > 1)):
			var f := _with_x(sides[-1])
			if m.parse(f, ["x"]):
				out["graph"] = _short(f)
			return out
		if last.is_empty() and sides.size() == 2 and left.size() == 1 and free[0].size() == 1:
			if ends[1].y - ends[1].x > 1 and not "".join(_t.slice(ends[1].x, ends[1].y)).is_valid_float():
				_value(out, m, sides[1])
			return out
	if all.is_empty():
		if sides.size() == 1:
			if not "".join(_t).trim_suffix("=").is_valid_float():
				_value(out, m, sides[0])
			return out
		var v: Array[float] = []
		for s in sides:
			if not m.parse(s):
				return {}
			v.append(m.value())
		var off := 0.0
		for x in v:
			if not is_finite(x):
				return {}
			off = maxf(off, absf(x - v[0]) / maxf(maxf(absf(x), absf(v[0])), 1e-12))
		out["kind"] = "check"
		out["ok"] = off < 0.006
		out["text"] = "Correct" if off < 1e-9 else ("Correct, rounded" if off < 0.006 else "Not the same: %s and %s" % [Maths.text(v[0], 6), Maths.text(v[-1], 6)])
		if open:
			_value(out, m, sides[0])
		return out
	if open or sides.size() != 2 or all.size() != 1:
		return {}
	var got: Array = m.solve(_with_x(sides[0]) + "=" + _with_x(sides[1]))
	if got[0] == "":
		return {}
	var name_: String = all.keys()[0]
	out["kind"] = "solve"
	out["latex"] = name_ + (" " if name_.length() > 1 else "") + _as_latex(str(got[0]).trim_prefix("x"))
	out["text"] = (name_.trim_prefix("\\") if name_.length() > 1 else name_) + str(got[0]).trim_prefix("x")
	return out


func _value(out: Dictionary, m: Maths, s: String) -> void:
	if not m.parse(s):
		return
	var v := m.value()
	if not is_finite(v):
		return
	var t := Maths.text(v, 8)
	var exact := absf(t.to_float() - v) <= 1e-10 * maxf(1e-3, absf(v))
	out["kind"] = "value"
	out["text"] = ("= " if exact else "≈ ") + t
	out["latex"] = ("=" if exact else "\\approx ") + _as_latex(t)
	var f := Maths.fraction(v).get_slice(" ", 0)
	if not exact and f != "" and f.length() < 9:
		out["text"] += "  (%s)" % f


static func _as_latex(t: String) -> String:
	t = RegEx.create_from_string("e(-?\\d+)").sub(t, "\\cdot 10^{$1}", true)
	return t.replace(",  ", ",\\; ").replace(" ...", ",\\dots").replace(" = ", "=")


static func _with_x(s: String) -> String:
	var p := s.split(MARK)
	for i in range(1, p.size(), 2):
		p[i] = "x"
	return "".join(p)


# As somebody would type it: x^2-3*x instead of ((x)^(2))-3*(x)
static func _short(f: String) -> String:
	var bare := RegEx.create_from_string("(?<![a-z0-9])\\((x|[0-9.]+|pi|e)\\)")
	var pow_ := RegEx.create_from_string("(?<=^|[-+*(])\\((x\\^[0-9.]+)\\)(?=$|[-+*)])")
	return pow_.sub(bare.sub(f, "$1", true), "$1", true)


func _split(src: String) -> void:
	src = RegEx.create_from_string("\\\\(mathrm|mathit|operatorname)\\s*\\{([A-Za-z]+)\\}").sub(src, " $2 ", true)
	src = neat(src.replace("\\dfrac", "\\frac").replace("\\tfrac", "\\frac").replace("²", "^2").replace("³", "^3").replace("·", "\\cdot ").replace("×", "\\times ").replace("−", "-"))
	_t = PackedStringArray()
	var i := 0
	while i < src.length():
		var n := i + 1
		if src[i] == "\\":
			while n < src.length() and _is_letter(src[n]):
				n += 1
			if n == i + 1:
				n += 1
		var w := src.substr(i, n - i)
		i = n
		if not w in NOTHING and w.strip_edges() != "" and w != "?":
			_t.append(w)
	_i = 0
	_bad = false
	_bars = 0
	_ints = 0
	_by = ""
	_bound = {}
	_free = {}


func _peek(far := 0) -> String:
	return _t[_i + far] if _i + far < _t.size() else ""


func _fail() -> String:
	_bad = true
	return "0"


func _sum() -> String:
	var out := ""
	while not _bad:
		var s := ""
		while _peek() in ["+", "-"]:
			s += _peek()
			_i += 1
		if s == "" and out != "":
			break
		out += s + _term()
	return "0" if _bad else out


# Whether what follows belongs to the same product
func _goes_on() -> bool:
	var w := _peek()
	if w == "" or w in ["+", "-", ")", "]", "}", "\\}", ",", "<", ">", ";", "&", "\\\\"] or w in SAME:
		return false
	if w == "|" and _bars > 0:
		return false
	return not (_ints > 0 and w == "d" and _is_letter(_peek(1)) and _peek(1).length() == 1 or _ints > 0 and w == "d" and _peek(1).begins_with("\\"))


func _term() -> String:
	var out := ""
	var op := ""
	while not _bad and _goes_on():
		var w := _peek()
		if SIGNS.has(w):
			if out == "" or op != "":
				return _fail()
			op = SIGNS[w]
			_i += 1
			# 3 * -2
			while _peek() == "-":
				op += "-"
				_i += 1
			continue
		var f := _factor()
		# a : b c is not clear, a / b c neither.
		if op == "" and out.contains("/") and out != "":
			return _fail()
		out += ("*" if out != "" and op == "" else op) + f
		op = ""
	return _fail() if out == "" or op != "" else out


func _group() -> String:
	# what is in { }, or the one sign without them
	if _peek() != "{":
		var w := _peek()
		if w.length() == 1 and w.is_valid_int():
			_i += 1
			return w
		return _atom()
	_i += 1
	var bars := _bars
	_bars = 0
	var out := _sum()
	_bars = bars
	if _peek() != "}":
		return _fail()
	_i += 1
	return out


func _factor() -> String:
	var out := _atom()
	while not _bad:
		if _peek() == "^":
			_i += 1
			if _peek() == "\\circ" or _peek() == "{" and _peek(1) == "\\circ" and _peek(2) == "}":
				_i += 1 if _peek() == "\\circ" else 3
				out = "(%s*pi/180)" % out
				continue
			if _peek() == "\\prime" or _peek() == "{" and _peek(1) in ["\\prime", "+", "-", "*", "T"] and _peek(2) == "}":
				return _fail()
			out = "(%s^(%s))" % [out, _group()]
		elif _peek() == "!" or _peek() == "\\%" or _peek() == "%":
			out = "(%s%s)" % [out, "!" if _peek() == "!" else "%"]
			_i += 1
		elif _peek() in ["_", "'"]:
			return _fail()
		else:
			break
	return out


func _atom() -> String:
	var w := _peek()
	_i += 1
	if w.is_valid_int() or w == ".":
		while _peek().length() == 1 and (_peek().is_valid_int() or _peek() == ".") or _peek() == "," and _peek(1).is_valid_int():
			if _peek() == ",":
				# 1,5 is a number. 1,500 can be two different ones.
				var n := 0
				while _peek(1 + n).length() == 1 and _peek(1 + n).is_valid_int():
					n += 1
				if n == 3 or w.contains("."):
					return _fail()
				w += "."
			else:
				w += _peek()
			_i += 1
		return w if w.is_valid_float() and w.count(".") < 2 else _fail()
	match w:
		"(", "[", "\\lbrack":
			var bars := _bars
			_bars = 0
			var s := _sum()
			_bars = bars
			if _peek() != (")" if w == "(" else "]"):
				return _fail()
			_i += 1
			return "(%s)" % s
		"{":
			_i -= 1
			return "(%s)" % _group()
		"|":
			_bars += 1
			var s := _sum()
			_bars -= 1
			if _peek() != "|":
				return _fail()
			_i += 1
			return "abs(%s)" % s
		"\\frac":
			return _fraction()
		"\\sqrt":
			var n := ""
			if _peek() == "[":
				_i += 1
				n = _sum()
				if _peek() != "]":
					return _fail()
				_i += 1
			var s := _group()
			return "sqrt(%s)" % s if n == "" else "root(%s|%s)" % [n, s]
		"\\pi":
			return "pi"
		"\\int":
			return _integral()
		"\\sum", "\\prod":
			return _many(w == "\\prod")
	var bare := w.trim_prefix("\\")
	if w.length() > 2 and w[0] == "\\" and bare in NAMES:
		return _function(bare)
	if w.length() == 1 and _is_letter(w) or w.length() > 2 and w[0] == "\\" and (bare in ["alpha", "beta", "gamma", "delta", "epsilon", "varepsilon", "zeta", "eta", "theta", "vartheta", "kappa", "lambda", "mu", "nu", "xi", "rho", "sigma", "tau", "phi", "varphi", "chi", "psi", "omega", "Omega", "Phi", "Delta"]):
		if _bound.has(w):
			return "(b_%s)" % bare
		if w == "e":
			return "e"
		_free[w] = true
		return "(" + MARK + w + MARK + ")"
	return _fail()


func _fraction() -> String:
	if _peek() != "{":
		# \frac12
		var a := _group()
		return "((%s)/(%s))" % [a, _group()]
	# dy/dx is not a fraction to work out.
	if _ints == 0 and (_peek(1) == "d" and (_peek(2) == "}" or _is_letter(_peek(2))) or _peek(1) == "\\partial"):
		return _fail()
	var up := ""
	if _ints > 0 and _peek(1) == "d":
		_by = _peek(2)
		if _peek(3) != "}":
			return _fail()
		_i += 4
		up = "1"
	elif _ints > 0:
		_i += 1
		up = _sum()
		if _peek() == "d":
			_by = _peek(1)
			_i += 2
		if _peek() != "}":
			return _fail()
		_i += 1
	else:
		up = _group()
	return "((%s)/(%s))" % [up, _group()]


func _function(n: String) -> String:
	if n in ["lim", "max", "min", "det", "gcd", "sup", "inf"]:
		return _fail()
	var base := ""
	var power := ""
	for k in 2:
		if _peek() == "_" and n == "log":
			_i += 1
			base = _group()
		elif _peek() == "^":
			_i += 1
			power = _group()
	var s := ""
	if _peek() in ["(", "[", "{"]:
		s = _atom()
	else:
		# sin 2x, up to the next name or sign
		while not _bad and _goes_on() and not SIGNS.has(_peek()) and not (_peek().begins_with("\\") and _peek().substr(1) in NAMES):
			s += ("*" if s != "" else "") + _factor()
	if s == "":
		return _fail()
	if power == "-1":
		if not INVERSE.has(n) or n.begins_with("arc"):
			return _fail()
		n = INVERSE[n]
		power = ""
	n = str(INVERSE[n]) if n.begins_with("arc") else n
	var out := "logb(%s|%s)" % [base, s] if base != "" else "%s(%s)" % [n, s]
	return "(%s^(%s))" % [out, power] if power != "" else out


# The limits of an integral or a sum: [lower, upper] as they are written
func _limits() -> Array:
	var out := ["", ""]
	for k in 2:
		if _peek() == "_" or _peek() == "^":
			var at := 0 if _peek() == "_" else 1
			_i += 1
			if _peek() == "{":
				var from := _i
				var deep := 0
				while _i < _t.size():
					deep += 1 if _t[_i] == "{" else (-1 if _t[_i] == "}" else 0)
					_i += 1
					if deep == 0:
						break
				out[at] = " ".join(_t.slice(from + 1, _i - 1))
			else:
				out[at] = _peek()
				_i += 1
	return out


# A limit as a number. NAN when it is not one.
func _number(src: String) -> float:
	if src.replace(" ", "") in ["\\infty", "+\\infty"]:
		return INF
	if src.replace(" ", "") == "-\\infty":
		return -INF
	var other: RefCounted = new_one()
	var got: Array = other.plain(src)
	if got.is_empty() or not (got[1] as Dictionary).is_empty():
		return NAN
	var m := Maths.new()
	return m.value() if m.parse(got[0]) else NAN


static func new_one() -> RefCounted:
	return load("res://math_calc.gd").new()


## A formula in the words of maths.gd and its unknowns, or []
func plain(src: String) -> Array:
	_split(src)
	var s := _sum()
	return [] if _bad or _i < _t.size() else [s, _free]


func _integral() -> String:
	var ends := _limits()
	var a := _number(ends[0])
	var b := _number(ends[1])
	if is_nan(a) or is_nan(b):
		return _fail()
	# What it is taken by stands at the end: the first d at this level.
	var v := ""
	var deep := 0
	for k in range(_i, _t.size() - 1):
		deep += 1 if _t[k] in ["{", "("] else (-1 if _t[k] in ["}", ")"] else 0)
		if _t[k] == "d" and (deep == 0 or _t[k - 1] == "{" or deep == 1) and (_is_letter(_t[k + 1]) or _t[k + 1].length() > 2):
			v = _t[k + 1]
			break
	if v == "" or _bound.has(v):
		return _fail()
	_bound[v] = true
	_ints += 1
	var was := _by
	_by = ""
	var body := "1" if _peek() == "d" else _sum()
	if _by == "":
		if _peek() != "d" or _peek(1) != v:
			_bad = true
		_i += 2
	elif _by != v:
		_bad = true
	_by = was
	_ints -= 1
	_bound.erase(v)
	if _bad or body.contains(MARK) or body.contains("b_") and not _bound.is_empty():
		return _fail()
	var name_ := "b_" + v.trim_prefix("\\")
	var m := Maths.new()
	if not m.parse(body, [name_]):
		return _fail()
	var r := area(func(x: float) -> float: return m.value({name_: x}), a, b)
	return _fail() if is_nan(r) else "(%s)" % String.num_scientific(r)


func _many(times: bool) -> String:
	var ends := _limits()
	var from := (ends[0] as String).split("=")
	var v := from[0].strip_edges()
	if from.size() != 2 or v == "" or v.contains(" ") or _bound.has(v):
		return _fail()
	var a := _number(from[1])
	var b := _number(ends[1])
	if not is_finite(a) or not is_finite(b) or a != roundf(a) or b != roundf(b) or b - a > 20000.0:
		return _fail()
	_bound[v] = true
	var body := _term()
	_bound.erase(v)
	if _bad or body.contains(MARK) or body.contains("b_") and not _bound.is_empty():
		return _fail()
	var name_ := "b_" + v.trim_prefix("\\")
	var m := Maths.new()
	if not m.parse(body, [name_]):
		return _fail()
	var r := 1.0 if times else 0.0
	for k in range(int(a), int(b) + 1):
		var x := m.value({name_: float(k)})
		r = r * x if times else r + x
	return "(%s)" % String.num_scientific(r) if is_finite(r) else _fail()


## The integral of f from a to b, also without end or where f has no value at the ends itself (tanh-sinh). NAN when two
## ways of counting do not agree.
static func area(f: Callable, a: float, b: float) -> float:
	if a == b:
		return 0.0
	if a > b:
		return -area(f, b, a)
	var at := func(t: float) -> Array[float]:
		var s := PI * 0.5 * sinh(t)
		var ds := PI * 0.5 * cosh(t)
		if is_inf(a) and is_inf(b):
			return [sinh(s), cosh(s) * ds]
		if is_inf(b):
			return [a + exp(s), exp(s) * ds]
		if is_inf(a):
			return [b - exp(s), exp(s) * ds]
		var c := cosh(s)
		return [(a + b) * 0.5 + (b - a) * 0.5 * tanh(s), (b - a) * 0.5 * ds / (c * c)]
	var last := NAN
	var open := is_inf(a) or is_inf(b)
	for level in range(4, 11):
		var h := 1.0 / (1 << level) * 4.0
		var sum := 0.0
		var n := int((4.5 if open else 3.2) / h)
		for k in range(-n, n + 1):
			var p: Array[float] = at.call(k * h)
			if not is_finite(p[0]) or not is_finite(p[1]) or p[1] == 0.0:
				continue
			if not open and (p[0] <= a or p[0] >= b):
				continue
			var y: float = f.call(p[0])
			if not is_finite(y):
				# Outside of where it has values it is no mistake only right at the ends.
				if absf(k * h) < 2.0:
					return NAN
				continue
			sum += y * p[1]
		sum *= h
		if absf(sum - last) < 1e-9 * maxf(1.0, absf(sum)):
			return snappedf(sum, 1e-12) if absf(sum) < 1e3 else sum
		last = sum
	return NAN

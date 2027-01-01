extends RefCounted
## Reads and works out formulas: 2x^2 - 3sin(x), 5!/3, 20 km/h in m/s. For the calculator and graphs.

const CONSTANTS := {
	"pi": [PI, "π"], "tau": [TAU, "2π"], "e": [2.718281828459045, "Euler's number"], "phi": [1.618033988749895, "Golden ratio"],
	"c0": [299792458.0, "Speed of light, m/s"], "g0": [9.80665, "Gravity on Earth, m/s²"], "G0": [6.6743e-11, "Gravitational constant, m³/(kg s²)"],
	"h0": [6.62607015e-34, "Planck constant, J s"], "hbar": [1.054571817e-34, "Reduced Planck constant, J s"], "kB": [1.380649e-23, "Boltzmann constant, J/K"],
	"NA": [6.02214076e23, "Avogadro constant, 1/mol"], "R0": [8.314462618, "Gas constant, J/(mol K)"], "qe": [1.602176634e-19, "Elementary charge, C"],
	"me": [9.1093837e-31, "Electron mass, kg"], "mp": [1.67262192e-27, "Proton mass, kg"], "eps0": [8.8541878128e-12, "Electric constant, F/m"],
	"mu0": [1.25663706212e-6, "Magnetic constant, N/A²"], "F0": [96485.33212, "Faraday constant, C/mol"], "sigma0": [5.670374419e-8, "Stefan–Boltzmann constant, W/(m² K⁴)"],
}
const FUNCS := {
	"sin": 1, "cos": 1, "tan": 1, "asin": 1, "acos": 1, "atan": 1, "sinh": 1, "cosh": 1, "tanh": 1, "cot": 1, "sec": 1, "csc": 1,
	"sqrt": 1, "cbrt": 1, "exp": 1, "ln": 1, "log": 1, "lg": 1, "ld": 1, "abs": 1, "sgn": 1, "sign": 1, "floor": 1, "ceil": 1, "round": 1,
	"rad": 1, "deg": 1, "erf": 1, "gamma": 1, "step": 1,
	"min": 2, "max": 2, "mod": 2, "atan2": 2, "ncr": 2, "npr": 2, "root": 2, "logb": 2, "gcd": 2, "lcm": 2, "hypot": 2,
}
# unit: [kind, factor]
const UNITS := {
	"m": [0, 1.0], "km": [0, 1000.0], "cm": [0, 0.01], "mm": [0, 0.001], "um": [0, 1e-6], "nm": [0, 1e-9], "in": [0, 0.0254], "ft": [0, 0.3048], "yd": [0, 0.9144], "mi": [0, 1609.344], "ly": [0, 9.4607304725808e15], "au": [0, 1.495978707e11],
	"kg": [1, 1.0], "g": [1, 0.001], "mg": [1, 1e-6], "t": [1, 1000.0], "lb": [1, 0.45359237], "oz": [1, 0.028349523125], "u": [1, 1.66053906660e-27],
	"s": [2, 1.0], "ms": [2, 0.001], "us": [2, 1e-6], "ns": [2, 1e-9], "min": [2, 60.0], "h": [2, 3600.0], "d": [2, 86400.0], "week": [2, 604800.0], "yr": [2, 31557600.0],
	"J": [3, 1.0], "kJ": [3, 1000.0], "MJ": [3, 1e6], "cal": [3, 4.184], "kcal": [3, 4184.0], "Wh": [3, 3600.0], "kWh": [3, 3.6e6], "eV": [3, 1.602176634e-19], "keV": [3, 1.602176634e-16], "MeV": [3, 1.602176634e-13],
	"Pa": [4, 1.0], "hPa": [4, 100.0], "kPa": [4, 1000.0], "MPa": [4, 1e6], "bar": [4, 1e5], "mbar": [4, 100.0], "atm": [4, 101325.0], "psi": [4, 6894.757293168], "mmHg": [4, 133.322387415],
	"m/s": [5, 1.0], "km/h": [5, 1.0 / 3.6], "mph": [5, 0.44704], "kn": [5, 0.514444444],
	"W": [6, 1.0], "mW": [6, 0.001], "kW": [6, 1000.0], "MW": [6, 1e6], "hp": [6, 745.69987158227],
	"m2": [7, 1.0], "cm2": [7, 1e-4], "mm2": [7, 1e-6], "km2": [7, 1e6], "ha": [7, 1e4], "acre": [7, 4046.8564224],
	"m3": [8, 1.0], "l": [8, 0.001], "ml": [8, 1e-6], "cm3": [8, 1e-6], "gal": [8, 0.003785411784],
	"°": [9, PI / 180.0], "rad": [9, 1.0], "grad": [9, PI / 200.0], "rev": [9, TAU],
	"N": [10, 1.0], "kN": [10, 1000.0], "lbf": [10, 4.4482216152605], "dyn": [10, 1e-5],
	"B": [11, 1.0], "KB": [11, 1000.0], "MB": [11, 1e6], "GB": [11, 1e9], "TB": [11, 1e12], "KiB": [11, 1024.0], "MiB": [11, 1048576.0], "GiB": [11, 1073741824.0], "bit": [11, 0.125],
	"Hz": [12, 1.0], "kHz": [12, 1000.0], "MHz": [12, 1e6], "GHz": [12, 1e9], "rpm": [12, 1.0 / 60.0],
	"K": [13, 1.0], "°C": [13, 1.0], "°F": [13, 1.0],
}

var error := ""
var degrees := false
var _t: Array = []                       # tokens: number, "name", "op"
var _i := 0
var _code: Array = []                    # finished formula, in the order it is worked out
var _names := {}


static func clean(s: String) -> String:
	for e: Array in [["×", "*"], ["·", "*"], ["÷", "/"], ["−", "-"], ["–", "-"], ["²", "^2"], ["³", "^3"], ["√", "sqrt"], ["π", "pi"], ["φ", "phi"], ["τ", "tau"], ["**", "^"], [";", "|"]]:
		s = s.replace(e[0], e[1])
	return s


## Prepares a formula. names: what it may contain besides constants, such as ["x"].
func parse(text: String, names: Array = []) -> bool:
	error = ""
	_code = []
	_names = {}
	for n in names:
		_names[n] = true
	if not _split(clean(text)):
		return false
	if _t.is_empty():
		error = "Empty"
		return false
	_i = 0
	_sum()
	if error == "" and _i < _t.size():
		error = "\"%s\" is not expected here" % str(_t[_i]).trim_prefix("#")
	return error == ""


func _split(s: String) -> bool:
	_t = []
	var i := 0
	var open: Array[int] = []              # how many values each open bracket takes
	while i < s.length():
		var ch := s[i]
		if ch == " " or ch == "\t":
			i += 1
			continue
		if ch.is_valid_int() or ch == ".":
			var from := i
			var one: bool = open.is_empty() or open[-1] < 2
			while i < s.length() and (s[i].is_valid_int() or s[i] == "." or (one and s[i] == "," and i + 1 < s.length() and s[i + 1].is_valid_int())):
				i += 1
			# 1e5 is a number, 2e is two times e.
			if i < s.length() and s[i] in ["e", "E"]:
				var k := i + 1
				if k < s.length() and s[k] in ["+", "-"]:
					k += 1
				if k < s.length() and s[k].is_valid_int():
					while k < s.length() and s[k].is_valid_int():
						k += 1
					i = k
			_t.append(s.substr(from, i - from).replace(",", ".").to_float())
			continue
		if ch.to_lower() != ch.to_upper() or ch == "_":
			var from := i
			while i < s.length() and (s[i].to_lower() != s[i].to_upper() or s[i].is_valid_int() or s[i] == "_"):
				i += 1
			_word(s.substr(from, i - from))
			continue
		if ch == "(":
			var before: Variant = _t[-1] if not _t.is_empty() else null
			open.append(int(FUNCS.get(str(before).trim_prefix("#").to_lower(), 1)) if before is String else 1)
		elif ch == ")":
			if not open.is_empty():
				open.pop_back()
		elif ch == ",":
			ch = "|"
		elif not ch in ["+", "-", "*", "/", "^", "!", "%", "|"]:
			error = "\"%s\" is not known" % ch
			return false
		_t.append(ch)
		i += 1
	return true


# A word is one name, or several written together: xsin, 2pix.
func _word(w: String) -> void:
	while w != "":
		var hit := ""
		for n in range(w.length(), 0, -1):
			var part := w.substr(0, n)
			if _names.has(part) or CONSTANTS.has(part) or FUNCS.has(part.to_lower()):
				hit = part
				break
		if hit == "":
			_t.append("#" + w)
			return
		_t.append("#" + (hit if _names.has(hit) or CONSTANTS.has(hit) else hit.to_lower()))
		w = w.substr(hit.length())


func _peek() -> Variant:
	return _t[_i] if _i < _t.size() else null


func _is(ch: String) -> bool:
	return _peek() is String and _peek() == ch


func _sum() -> void:
	_product()
	while error == "" and (_is("+") or _is("-")):
		var op: String = _t[_i]
		_i += 1
		_product()
		_code.append(op)


func _product() -> void:
	_unary()
	while error == "":
		if _is("*") or _is("/"):
			var op: String = _t[_i]
			_i += 1
			_unary()
			_code.append(op)
		elif _peek() is float or _is("(") or (_peek() is String and str(_peek()).begins_with("#")):
			# 2x, 3(x+1)
			_power()
			_code.append("*")
		else:
			return


func _unary() -> void:
	if _is("-") or _is("+"):
		var neg := _is("-")
		_i += 1
		_unary()
		if neg:
			_code.append("neg")
		return
	_power()


func _power() -> void:
	_atom()
	while error == "" and (_is("!") or _is("%")):
		_code.append("!" if _is("!") else "%")
		_i += 1
	if error == "" and _is("^"):
		_i += 1
		_unary()
		_code.append("^")


func _atom() -> void:
	var t: Variant = _peek()
	if t == null:
		error = "Something is missing at the end"
		return
	_i += 1
	if t is float:
		_code.append(t)
		return
	if t == "(":
		_sum()
		if error == "" and _is(")"):
			_i += 1
		elif error == "" and _i < _t.size():
			error = "A bracket is missing"
		return
	if not str(t).begins_with("#"):
		error = "\"%s\" is not expected here" % t
		return
	var n: String = str(t).substr(1)
	if _names.has(n):
		_code.append("$" + n)
	elif CONSTANTS.has(n):
		_code.append(float(CONSTANTS[n][0]))
	elif FUNCS.has(n):
		if _is("("):
			_i += 1
			var got := 1
			_sum()
			while error == "" and _is("|"):
				_i += 1
				got += 1
				_sum()
			if error != "":
				return
			if _is(")"):
				_i += 1
			if got != int(FUNCS[n]):
				error = "%s needs %d values" % [n, FUNCS[n]]
				return
		elif int(FUNCS[n]) == 1:
			# sin x, sin 2x
			_power()
			while error == "" and _peek() is String and str(_peek()).begins_with("#") and _names.has(str(_peek()).substr(1)):
				_power()
				_code.append("*")
		else:
			error = "%s needs brackets" % n
			return
		_code.append(n)
	else:
		error = "\"%s\" is not known" % n


## The value of the formula. NAN where it has none.
func value(vars := {}) -> float:
	var st: Array[float] = []
	for op: Variant in _code:
		if op is float:
			st.append(op)
			continue
		var o: String = op
		if o[0] == "$":
			st.append(float(vars.get(o.substr(1), NAN)))
			continue
		var b: float = st.pop_back()
		if o in ["+", "-", "*", "/", "^"] or int(FUNCS.get(o, 1)) == 2:
			var a: float = st.pop_back()
			st.append(_two(o, a, b))
		else:
			st.append(_one(o, b))
	return st[0] if st.size() == 1 else NAN


func _two(o: String, a: float, b: float) -> float:
	match o:
		"+": return a + b
		"-": return a - b
		"*": return a * b
		"/": return a / b if b != 0.0 else (NAN if a == 0.0 else INF * signf(a))
		"^":
			if a < 0.0 and b != roundf(b):
				# Odd roots of negative numbers: (-8)^(1/3)
				var n := roundf(1.0 / b)
				return -pow(-a, b) if absf(1.0 / b - n) < 1e-9 and int(n) % 2 != 0 else NAN
			return pow(a, b)
		"min": return minf(a, b)
		"max": return maxf(a, b)
		"mod": return fposmod(a, b) if b != 0.0 else NAN
		"atan2": return _back(atan2(a, b))
		"root": return _two("^", b, 1.0 / a) if a != 0.0 else NAN
		"logb": return log(b) / log(a) if a > 0.0 and b > 0.0 else NAN
		"hypot": return sqrt(a * a + b * b)
		"npr": return _one("round", _fact(a) / _fact(a - b)) if b <= a else 0.0
		"ncr":
			if b < 0.0 or b > a:
				return 0.0
			var r := 1.0
			for k in int(minf(b, a - b)):
				r = r * (a - k) / (k + 1)
				if is_inf(r):
					break
			return roundf(r) if r < 1e15 else r
		"gcd", "lcm":
			var x := absi(int(a))
			var y := absi(int(b))
			while y > 0:
				var t := x % y
				x = y
				y = t
			return x if o == "gcd" else (absf(a * b) / x if x > 0 else 0.0)
	return NAN


func _in(x: float) -> float:
	return deg_to_rad(x) if degrees else x


func _back(x: float) -> float:
	return rad_to_deg(x) if degrees else x


func _fact(x: float) -> float:
	if x < 0.0 and x == roundf(x):
		return NAN
	if x == roundf(x) and x <= 170.0:
		var r := 1.0
		for k in range(2, int(x) + 1):
			r *= k
		return r
	return _gamma(x + 1.0)


static func _gamma(x: float) -> float:
	if x < 0.5:
		return PI / (sin(PI * x) * _gamma(1.0 - x))
	x -= 1.0
	var a := 0.99999999999980993
	var p := [676.5203681218851, -1259.1392167224028, 771.32342877765313, -176.61502916214059, 12.507343278686905, -0.13857109526572012, 9.9843695780195716e-6, 1.5056327351493116e-7]
	for i in 8:
		a += p[i] / (x + i + 1.0)
	var t := x + 7.5
	return sqrt(TAU) * pow(t, x + 0.5) * exp(-t) * a


func _one(o: String, x: float) -> float:
	match o:
		"neg": return -x
		"!": return _fact(x)
		"%": return x / 100.0
		"sin":
			var v := sin(_in(x))
			return v if absf(v) > 1e-15 else 0.0
		"cos":
			var v := cos(_in(x))
			return v if absf(v) > 1e-15 else 0.0
		"tan":
			var k := cos(_in(x))
			return sin(_in(x)) / k if absf(k) > 1e-14 else NAN
		"cot": return cos(_in(x)) / sin(_in(x)) if absf(sin(_in(x))) > 1e-14 else NAN
		"sec": return 1.0 / cos(_in(x)) if absf(cos(_in(x))) > 1e-14 else NAN
		"csc": return 1.0 / sin(_in(x)) if absf(sin(_in(x))) > 1e-14 else NAN
		"asin": return _back(asin(x)) if absf(x) <= 1.0 else NAN
		"acos": return _back(acos(x)) if absf(x) <= 1.0 else NAN
		"atan": return _back(atan(x))
		"sinh": return sinh(x)
		"cosh": return cosh(x)
		"tanh": return tanh(x)
		"sqrt": return sqrt(x) if x >= 0.0 else NAN
		"cbrt": return signf(x) * pow(absf(x), 1.0 / 3.0)
		"exp": return exp(x)
		"ln": return log(x) if x > 0.0 else NAN
		"log", "lg": return log(x) / log(10.0) if x > 0.0 else NAN
		"ld": return log(x) / log(2.0) if x > 0.0 else NAN
		"abs": return absf(x)
		"sgn", "sign": return signf(x)
		"floor": return floorf(x)
		"ceil": return ceilf(x)
		"round": return roundf(x)
		"rad": return deg_to_rad(x)
		"deg": return rad_to_deg(x)
		"gamma": return _gamma(x)
		"step": return 1.0 if x >= 0.0 else 0.0
		"erf":
			var t := 1.0 / (1.0 + 0.3275911 * absf(x))
			return signf(x) * (1.0 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * exp(-x * x))
	return NAN


## A number the way one writes it: 0.1 and not 0.100000001, 6.02e23 for the very large.
static func text(v: float, digits := 10) -> String:
	if is_nan(v):
		return "no value"
	if is_inf(v):
		return "∞" if v > 0.0 else "-∞"
	if v == 0.0:
		return "0"
	var e := floori(log(absf(v)) / log(10.0) + 1e-12)
	if e >= digits + 2 or e < -5:
		var m := v / pow(10.0, e)
		var s := _short("%.*f" % [mini(digits, 14) - 1, m])
		if s == "10" or s == "-10":
			s = s.trim_suffix("0")
			e += 1
		return "%se%d" % [s, e]
	return _short("%.*f" % [clampi(digits - 1 - e, 0, 14), v])


static func _short(s: String) -> String:
	if s.contains("."):
		s = s.rstrip("0").trim_suffix(".")
	return "0" if s == "-0" else s


## Works out one line of the calculator, units included. Returns [text, value], the text being empty
## if it can't be done, in which case `error` says why.
func answer(line: String, vars := {}) -> Array:
	line = line.strip_edges().trim_suffix("=").strip_edges()
	for word: String in [" in ", " to ", " nach "]:
		var at := line.rfind(word)
		if at > 0:
			var to := line.substr(at + word.length()).strip_edges()
			if UNITS.has(to):
				return _convert(line.substr(0, at).strip_edges(), to, vars)
	if not parse(line, vars.keys()):
		return ["", NAN]
	var v := value(vars)
	return [text(v), v]


func _convert(left: String, to: String, vars: Dictionary) -> Array:
	# The longest unit that fits at the end, or m would be found in km.
	var from := ""
	for u: String in UNITS:
		if left.ends_with(u) and u.length() > from.length():
			var before := left.substr(0, left.length() - u.length())
			if before == "" or before.ends_with(" ") or not before[-1].to_lower() != before[-1].to_upper():
				from = u
	if from == "":
		error = "Write a unit, such as 5 km in mi"
		return ["", NAN]
	if UNITS[from][0] != UNITS[to][0]:
		error = "%s and %s don't go together" % [from, to]
		return ["", NAN]
	var num := left.substr(0, left.length() - from.length()).strip_edges()
	if not parse(num if num != "" else "1", vars.keys()):
		return ["", NAN]
	var v := value(vars)
	if UNITS[from][0] == 13:
		var k: float = v if from == "K" else (v + 273.15 if from == "°C" else (v - 32.0) / 1.8 + 273.15)
		v = k if to == "K" else (k - 273.15 if to == "°C" else (k - 273.15) * 1.8 + 32.0)
	else:
		v = v * float(UNITS[from][1]) / float(UNITS[to][1])
	return [text(v) + " " + to, v]


## What x has to be so that both sides are the same: ["x = 2, -3", first of them].
func solve(line: String, vars := {}) -> Array:
	var sides := line.split("=")
	var both := "(%s) - (%s)" % [sides[0], sides[1]]
	var known := vars.duplicate()
	known["x"] = 0.0
	if not parse(both, known.keys()):
		return ["", NAN]
	if not _code.any(func(e: Variant) -> bool: return str(e).contains("x")) and not "x" in line:
		error = "There is no x to look for"
		return ["", NAN]
	var f := func(x: float) -> float:
		known["x"] = x
		return value(known)
	var roots: Array[float] = []
	# Closer steps near zero, wider ones further out.
	var more := false
	for side: float in [1.0, -1.0]:
		var last_x := NAN
		var last := NAN
		var before := NAN
		var before_x := NAN
		var found := 0
		for i in range(-1, 2401):
			var u := i / 600.0
			var x := side * signf(u) * (pow(10.0, absf(u)) - 1.0)
			var y: float = f.call(x)
			var had := roots.size()
			if is_finite(y):
				if y == 0.0:
					_root(roots, x)
				elif is_finite(last) and last != 0.0 and signf(y) != signf(last):
					var a := last_x
					var b := x
					var fa := last
					for k in 80:
						var m := (a + b) * 0.5
						var fm: float = f.call(m)
						if signf(fm) == signf(fa):
							a = m
							fa = fm
						else:
							b = m
					# A jump, as in 1/x, is not a solution.
					if absf(float(f.call((a + b) * 0.5))) < maxf(absf(last), absf(y)) + 1e-9:
						_root(roots, (a + b) * 0.5)
				elif is_finite(before) and absf(last) < absf(before) and absf(last) < absf(y):
					# It may only touch zero, as in x^2 = 0.
					var a := before_x
					var b := x
					for k in 90:
						var m1 := lerpf(a, b, 0.382)
						var m2 := lerpf(a, b, 0.618)
						if absf(f.call(m1)) < absf(f.call(m2)):
							b = m2
						else:
							a = m1
					if absf(float(f.call((a + b) * 0.5))) < 1e-10:
						_root(roots, (a + b) * 0.5)
			before = last
			before_x = last_x
			last = y
			last_x = x
			found += roots.size() - had
			if found > 5:
				more = true
				break
	# The ones nearest to zero, in order.
	roots.sort_custom(func(a: float, b: float) -> bool: return absf(a) < absf(b))
	more = more or roots.size() > 6
	roots = roots.slice(0, 6)
	roots.sort()
	if roots.is_empty():
		error = "No x found"
		return ["", NAN]
	error = ""
	var out := PackedStringArray()
	for r in roots:
		out.append(text(r))
	return ["x = " + ",  ".join(out) + (" ..." if more else ""), roots[0]]


static func _root(list: Array[float], x: float) -> void:
	var nice := snappedf(x, 1e-6)
	if absf(nice - x) < 1e-9:
		x = nice
	for r in list:
		if absf(r - x) < 1e-6 * maxf(1.0, absf(x)):
			return
	list.append(x)


## A number as a fraction, with whole parts in front, or "" if it is not a simple one.
static func fraction(v: float) -> String:
	if not is_finite(v) or absf(v) > 1e6 or absf(v - roundf(v)) < 1e-12:
		return ""
	var x := absf(v)
	var a := [0, 1]
	var b := [1, 0]
	var y := x
	for i in 12:
		var n := int(floorf(y))
		a = [a[1], n * int(a[1]) + int(a[0])]
		b = [b[1], n * int(b[1]) + int(b[0])]
		if b[1] > 5000:
			return ""
		if absf(x - float(a[1]) / float(b[1])) < 1e-10 * maxf(1.0, x):
			var whole := int(a[1]) / int(b[1])
			var top := "%d/%d" % [a[1], b[1]]
			return ("-" if v < 0.0 else "") + top + ("   = %s%d %d/%d" % ["-" if v < 0.0 else "", whole, int(a[1]) % int(b[1]), b[1]] if whole > 0 else "")
		y = 1.0 / maxf(y - n, 1e-15)
	return ""

extends RefCounted
## Turns selected text of a PDF into LaTeX, as well as it can be told from where the words stand:
## raised and lowered parts, fractions, limits of sums and integrals, and the signs.

const SIGNS := {
	"∫": "\\int", "∬": "\\iint", "∭": "\\iiint", "∮": "\\oint", "∑": "\\sum", "∏": "\\prod", "√": "\\sqrt", "∞": "\\infty", "∂": "\\partial", "∇": "\\nabla", "∆": "\\Delta",
	"≤": "\\leq", "≥": "\\geq", "≠": "\\neq", "̸": "\\not", "≈": "\\approx", "≡": "\\equiv", "∼": "\\sim", "≃": "\\simeq", "≅": "\\cong", "∝": "\\propto", "≪": "\\ll", "≫": "\\gg",
	"∈": "\\in", "∉": "\\notin", "∋": "\\ni", "⊂": "\\subset", "⊆": "\\subseteq", "⊃": "\\supset", "⊇": "\\supseteq", "∪": "\\cup", "∩": "\\cap", "∅": "\\emptyset", "\\": "\\setminus",
	"∀": "\\forall", "∃": "\\exists", "¬": "\\neg", "∧": "\\wedge", "∨": "\\vee", "⊕": "\\oplus", "⊗": "\\otimes", "⊥": "\\perp", "∥": "\\parallel", "∠": "\\angle",
	"→": "\\to", "←": "\\leftarrow", "↔": "\\leftrightarrow", "⇒": "\\Rightarrow", "⇐": "\\Leftarrow", "⇔": "\\Leftrightarrow", "↦": "\\mapsto", "⟶": "\\longrightarrow", "↓": "\\downarrow", "↑": "\\uparrow",
	"±": "\\pm", "∓": "\\mp", "×": "\\times", "÷": "\\div", "·": "\\cdot", "⋅": "\\cdot", "∗": "*", "◦": "\\circ", "∘": "\\circ", "†": "\\dagger", "′": "'", "″": "''", "−": "-", "–": "-",
	"…": "\\dots", "⋯": "\\cdots", "⋮": "\\vdots", "⋱": "\\ddots", "〈": "\\langle", "〉": "\\rangle", "⟨": "\\langle", "⟩": "\\rangle", "‖": "\\|", "∣": "|", "ℓ": "\\ell", "ℏ": "\\hbar", "ℜ": "\\Re", "ℑ": "\\Im",
	"ℝ": "\\mathbb{R}", "ℂ": "\\mathbb{C}", "ℕ": "\\mathbb{N}", "ℤ": "\\mathbb{Z}", "ℚ": "\\mathbb{Q}", "{": "\\{", "}": "\\}", "%": "\\%", "#": "\\#", "&": "\\&", "°": "^\\circ",
	"α": "\\alpha", "β": "\\beta", "γ": "\\gamma", "δ": "\\delta", "ε": "\\varepsilon", "ϵ": "\\epsilon", "ζ": "\\zeta", "η": "\\eta", "θ": "\\theta", "ϑ": "\\vartheta", "ι": "\\iota", "κ": "\\kappa", "λ": "\\lambda",
	"μ": "\\mu", "µ": "\\mu", "ν": "\\nu", "ξ": "\\xi", "π": "\\pi", "ρ": "\\rho", "σ": "\\sigma", "ς": "\\varsigma", "τ": "\\tau", "υ": "\\upsilon", "φ": "\\varphi", "ϕ": "\\phi", "χ": "\\chi", "ψ": "\\psi", "ω": "\\omega",
	"Γ": "\\Gamma", "Δ": "\\Delta", "Θ": "\\Theta", "Λ": "\\Lambda", "Ξ": "\\Xi", "Π": "\\Pi", "Σ": "\\Sigma", "Φ": "\\Phi", "Ψ": "\\Psi", "Ω": "\\Omega"
}
const NAMES := ["sin", "cos", "tan", "cot", "arcsin", "arccos", "arctan", "sinh", "cosh", "tanh", "exp", "log", "ln", "lim", "max", "min", "sup", "inf", "det", "dim", "ker", "arg", "deg", "gcd"]
const LIMITS := ["\\sum", "\\prod", "\\int", "\\iint", "\\oint", "\\lim", "\\max", "\\min", "\\sup", "\\inf", "\\bigcup", "\\bigcap"]


## Whether there is anything in there that looks like a formula
static func worth(words: Array) -> bool:
	for w: Array in words:
		for ch: String in str(w[0]):
			if SIGNS.has(ch) and not ch in ["–", "%", "&", "#", "…", "°", "·"] or ch.unicode_at(0) >= 0x1D400 and ch.unicode_at(0) < 0x1D800:
				return true
		if str(w[0]) in ["=", "+", "<", ">", ":="]:
			return true
	return false


## A formula on its own comes as bare LaTeX. Formulas in a sentence are put between $ signs.
static func make(words: Array) -> String:
	var out := PackedStringArray()
	for line: Array in _lines(words):
		var t := _line(line)
		if t != "":
			out.append(_sort_out(t))
	return "\n".join(out)


# Words are marked with these while a line is put together.
const OPEN := "\uE002"
const SHUT := "\uE003"


static func _sort_out(t: String) -> String:
	t = t.replace("\\not =", "\\neq").replace(SHUT + " " + OPEN, " ").replace(". . .", "\\dots").replace(". .", "\\dots")
	var parts: Array = []                # [is it words, text]
	var depth := 0
	var at := 0
	var i := 0
	while i < t.length():
		var ch := t[i]
		if ch == "\\":
			i += 2
			continue
		if ch == "{":
			depth += 1
		elif ch == "}":
			depth -= 1
		elif ch == OPEN and depth == 0:
			parts.append([false, t.substr(at, i - at).strip_edges()])
			var e := t.find(SHUT, i)
			if e < 0:
				break
			parts.append([true, t.substr(i + 1, e - i - 1)])
			i = e
			at = e + 1
		i += 1
	parts.append([false, t.substr(at).strip_edges()])
	var prose := parts.any(func(p: Array) -> bool: return p[0])
	var out := ""
	for p: Array in parts:
		var x: String = p[1].replace(OPEN, "\\text{").replace(SHUT, "}")
		if x == "":
			continue
		if p[0]:
			out = _glue(out, x)
		elif x.strip_edges().replace(" ", "") in [",", ".", ";", ":", "(", ")", "•"] or x.is_valid_int():
			out = out + x if x in [",", ".", ";", ":", ")"] else _glue(out, x)
		else:
			out = _glue(out, ("$%s$" % x) if prose else x)
	return out


# Words that belong to one line, tall signs and what is above and below them included
static func _lines(words: Array) -> Array:
	# A usual height, to tell a new line from a raised or lowered part
	var hs: Array = words.map(func(w: Array) -> float: return (w[1] as Rect2).size.y)
	hs.sort()
	if hs.is_empty():
		return []
	var h: float = hs[int(hs.size() * 0.7)]
	var out: Array = []
	var box := Rect2()
	for w: Array in words:
		var r: Rect2 = w[1]
		var goes_on := false
		if not out.is_empty():
			var over := minf(r.end.y, box.end.y) - maxf(r.position.y, box.position.y)
			goes_on = over > -h * 0.35 and (r.position.x > box.position.x + box.size.x * 0.02 and (r.end.x > box.end.x - h or absf(r.get_center().y - box.get_center().y) < h * 1.6) and over > -h * 0.35)
			if over > 0.0 and r.end.x < box.end.x - 0.1 and r.position.x < box.position.x + 0.02:
				goes_on = false
		if goes_on:
			out[-1].append(w)
			box = box.merge(r)
		else:
			out.append([w])
			box = r
	return out


static func _line(words: Array) -> String:
	# The line the text stands on: where most of the words end that reach no lower than they should
	var full: Array = []
	for w: Array in words:
		var r: Rect2 = w[1]
		full.append(r.size.y)
	full.sort()
	var h: float = full[int(full.size() * 0.75)]
	var ends: Array = []
	for w: Array in words:
		if (w[1] as Rect2).size.y > h * 0.55 and not _hangs(str(w[0])):
			ends.append((w[1] as Rect2).end.y)
	if ends.is_empty():
		for w: Array in words:
			ends.append((w[1] as Rect2).end.y)
	ends.sort()
	var base: float = ends[ends.size() / 2]
	var left := words.duplicate()
	left.sort_custom(func(a: Array, b: Array) -> bool: return a[1].position.x < b[1].position.x)
	var out := ""
	var before := -1.0                   # where the last word ended
	while not left.is_empty():
		var w: Array = left.pop_front()
		var r: Rect2 = w[1]
		# A small fraction within a line: one sign over the other, with a gap to the word before.
		if not left.is_empty() and not _limits_before(out) and r.position.x > before + h * 0.12:
			var o: Array = left[0]
			var q: Rect2 = o[1]
			var both := minf(r.end.x, q.end.x) - maxf(r.position.x, q.position.x)
			if maxf(r.size.y, q.size.y) < h * 0.85 and both > minf(r.size.x, q.size.x) * 0.6 and absf(r.get_center().y - q.get_center().y) > h * 0.4 and minf(r.end.y, q.end.y) - maxf(r.position.y, q.position.y) < h * 0.12:
				left.pop_front()
				var over := w if r.position.y < q.position.y else o
				var under := o if over == w else w
				out = _glue(out, ("\\%s_{%s}" % [over[0], _line([under])]) if str(over[0]) in NAMES else "\\frac{%s}{%s}" % [_line([over]), _line([under])])
				before = maxf(r.end.x, q.end.x)
				continue
		before = maxf(before, r.end.x)
		var mid := r.get_center().y
		# A fraction: something above and something below the middle of the line, one over the other
		if mid < base - h * 0.75 or mid > base + h * 0.15:
			var up: Array = []
			var low: Array = []
			var span := r
			var grew := true
			while grew:
				grew = false
				for o: Array in left + [w]:
					var q: Rect2 = o[1]
					if up.has(o) or low.has(o) or q.position.x > span.end.x + h * 0.25 or q.end.x < span.position.x:
						continue
					if q.get_center().y < base - h * 0.62:
						up.append(o)
					elif q.get_center().y > base + h * 0.12:
						low.append(o)
					else:
						continue
					span = span.merge(q)
					grew = true
			if not up.is_empty() and not low.is_empty() and not _limits_before(out):
				for o: Array in up + low:
					left.erase(o)
				out = _glue(out, "\\frac{%s}{%s}" % [_line(up), _line(low)])
				continue
			if not up.is_empty() and not low.is_empty():
				for o: Array in up + low:
					left.erase(o)
				out += "_{%s}^{%s}" % [_line(low), _line(up)]
				continue
		var t := _word(str(w[0]), r, base, h)
		var small := r.size.y < h * 0.8 and not (t.begins_with(OPEN) and r.position.y < base - h * 0.45 and r.end.y > base - h * 0.3)
		if out != "" and t in ["'", "''"]:
			out += t
		elif out != "" and small and r.end.y < base - h * 0.22 and not str(w[0]) in ["=", ":=", "-", "−", "+", "·", "⋅", "*", "∗", "'", "~", "∼", "→", "≈", "≡"]:
			# What is raised above something raised belongs inside.
			if out.ends_with("}") and out.rfind("^{") > out.rfind(" ") and out.rfind("^{") >= 0:
				out = out.left(-1) + "^" + _group(t) + "}"
			else:
				out += "^" + _group(t)
		elif out != "" and small and r.end.y > base + h * 0.1 and r.position.y > base - h * 0.42 and not str(w[0]) in [",", ";", "."]:
			# Several lowered words in a row are one index.
			var sub := out.rfind("_{")
			if out.ends_with("}") and sub >= 0 and out.find("}", sub) == out.length() - 1:
				out = out.left(-1) + " " + t + "}"
			else:
				out += "_" + _group(t)
		else:
			out = _glue(out, t)
	return out.strip_edges()


static func _limits_before(out: String) -> bool:
	return LIMITS.any(func(l: String) -> bool: return out.ends_with(l))


# Letters and signs that go below the line
static func _hangs(t: String) -> bool:
	for ch in "gjpqy,;()[]{}|∫∑∏√QJμρφβγηξζχψ":
		if ch in t:
			return true
	return false


static func _group(t: String) -> String:
	return t if t.length() == 1 else "{%s}" % t


static func _glue(a: String, b: String) -> String:
	return b if a == "" else a + " " + b


static func _word(t: String, r: Rect2, base: float, h: float) -> String:
	var low := t.trim_suffix(",").trim_suffix(".")
	if low in NAMES:
		return "\\" + low + t.substr(low.length())
	if r.size.y > h * 1.7 and t in ["Z", "X", "Y", "R", "P", "Q"]:
		return {"Z": "\\int", "R": "\\int", "X": "\\sum", "P": "\\sum", "Y": "\\prod", "Q": "\\prod"}[t]
	if t.begins_with("lim") and "→" in t:
		return "\\lim_{%s}" % _word(t.substr(3), r, base, h)
	if t == "•" or t.begins_with("(") and t.trim_suffix(".").trim_suffix(",").ends_with(")") and t.trim_suffix(".").trim_suffix(",").trim_prefix("(").trim_suffix(")").replace(".", "").is_valid_int() and "." in t:
		return OPEN + t + SHUT
	if t == "ß" or t == "™":
		return "\\{" if t == "ß" else "\\}"     # large braces of some fonts
	# Letters in a row are words, with the signs in between taken out.
	var bare := t.rstrip(",.;:!?)]\"“”»").lstrip("([\"„“«")
	if bare.length() > 1 and not bare in NAMES:
		var all := true
		for ch in bare:
			all = all and (_latin(ch) or ch == "-")
		if all and (bare.length() > 2 or bare == bare.to_lower() or bare == bare.capitalize()):
			return OPEN + t + SHUT
	var out := ""
	var run := ""
	for i in t.length() + 1:
		var ch := t[i] if i < t.length() else ""
		var plain := _plain(ch)
		if _latin(plain):
			run += plain
			continue
		if run != "":
			out += ("\\" + run + " ") if run in NAMES else (run if run.length() < 3 else OPEN + run + SHUT)
			run = ""
		if ch == "":
			break
		if SIGNS.has(ch):
			var s: String = SIGNS[ch]
			out += s + (" " if s.begins_with("\\") and s[-1].to_lower() != s[-1].to_upper() else "")
		elif ch >= "0" and ch <= "9" and out != "" and i > 0 and _is_letter(t[i - 1]) and r.size.y > 0.0:
			# x2 is lowered when it reaches below the line, else raised.
			var digits := ch
			var k := i + 1
			while k < t.length() and t[k] >= "0" and t[k] <= "9":
				digits += t[k]
				k += 1
			var lowered := r.end.y > base + h * 0.1
			return out.strip_edges() + ("_" if lowered else "^") + _group(digits) + (_word(t.substr(k), r, base, h) if k < t.length() else "")
		else:
			out += plain
	return out.strip_edges()


static func _latin(ch: String) -> bool:
	return ch.length() == 1 and ch.unicode_at(0) < 0x250 and ch.to_lower() != ch.to_upper()


static func _is_letter(ch: String) -> bool:
	var p := _plain(ch)
	return p.to_lower() != p.to_upper() or p.length() == 1 and p.unicode_at(0) > 0x390 and p.unicode_at(0) < 0x3D0


# Slanted, bold and doubled letters of mathematical fonts as ordinary ones
static func _plain(ch: String) -> String:
	if ch == "":
		return ""
	var u := ch.unicode_at(0)
	if u >= 0x1D400 and u <= 0x1D6A3:
		var k := (u - 0x1D400) % 52
		return String.chr(65 + k) if k < 26 else String.chr(97 + k - 26)
	if u >= 0x1D7CE and u <= 0x1D7FF:
		return String.chr(48 + (u - 0x1D7CE) % 10)
	if u >= 0x1D6A8 and u <= 0x1D7CB:
		var g := (u - 0x1D6A8) % 58
		var greek := "ΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠΡΘΣΤΥΦΧΨΩ∇αβγδεζηθικλμνξοπρςστυφχψω∂ϵϑϰϕϱϖ"
		return greek[g] if g < greek.length() else ch
	return ch

extends RefCounted
## Turns Markdown with formulas into styled text for a text box, and back again.
##
## A piece of text ("run") may have these on top of its style:
##   obj, src, disp   a single character that stands for a formula, table, line or check box
##   in               how far the paragraph is moved in, in sizes of the text
##   qt, cb, hd       quote (how deep), code block, headline (which)
##   code, link       code inside of a line, address of a link
##   gap              height of an empty line between paragraphs
##   raw              the source of a formula or table that is being edited

static var Latex: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://latex.gd")

const EXTRAS := ["obj", "src", "disp", "in", "qt", "cb", "hd", "code", "link", "gap", "raw"]
## What belongs to a whole paragraph
const OF_LINE := ["in", "qt", "cb", "hd"]
const OBJ := "\uFFFC"
const STEP := 1.5                        # how far each level of a list moves in
const HEADS := [1.0, 1.6, 1.38, 1.2, 1.08, 1.0, 1.0]
const CODE_FONT := "ibm_plex_mono"
const BULLETS := ["•", "–", "•", "–"]

var _base := {}
var _out: Array = []                     # finished lines: [runs, what belongs to the line]
var _changed := false


## style: how ordinary text looks. The result is {"runs", "styled"}; styled says whether there was any Markdown.
static func parse(text: String, style: Dictionary) -> Dictionary:
	var m := new()
	m._base = style.duplicate()
	for k: String in EXTRAS + ["text"]:
		m._base.erase(k)
	text = text.replace("\r\n", "\n").replace("\r", "\n").replace("\u00a0", " ").replace("\u200b", "")
	if Latex.is_bare(text):
		m._formula(text.strip_edges(), true, {})
		m._changed = true
	else:
		m._blocks(text.split("\n"))
	return {"runs": m._join(), "styled": m._changed}


## Only what can stand inside of a line.
static func inline(text: String, style: Dictionary) -> Array:
	var m := new()
	m._base = style.duplicate()
	return m._inline(text, style)


static func object(kind: String, src: String, style: Dictionary, disp := false) -> Dictionary:
	var r := style.duplicate()
	r["text"] = OBJ
	r["obj"] = kind
	r["src"] = src
	if disp:
		r["disp"] = true
	return r


# ================================================================ Paragraphs

func _join() -> Array:
	var runs: Array = []
	for i in _out.size():
		var at: Dictionary = _out[i][1]
		for r: Dictionary in _out[i][0]:
			for k: String in at:
				if k != "gap":
					r[k] = at[k]
			runs.append(r)
		if i < _out.size() - 1:
			var nl := _base.duplicate()
			nl["text"] = "\n"
			for k: String in at:
				nl[k] = at[k]
			runs.append(nl)
	return runs


func _line(runs: Array, at := {}) -> void:
	_out.append([runs, at])


func _gap() -> void:
	if _out.is_empty() or _out[-1][1].has("gap"):
		return
	_line([], {"gap": 0.55})


func _formula(src: String, disp: bool, at: Dictionary) -> void:
	_line([object("math", src, _base, disp)], at)


static func _re(p: String) -> RegEx:
	return RegEx.create_from_string(p)


static var _LIST := _re("^(\\s*)([-*+•‣◦▪]|\\d{1,4}[.)])(?:[ \\t]+(\\[[ xX]\\])(?=[ \\t]|$))?(?:[ \\t]+(.*)|)$")
static var _HEAD := _re("^ {0,3}(#{1,6})[ \\t]+(.*?)[ \\t]*#*$")
static var _RULE := _re("^ {0,3}(?:(?:-[ \\t]*){3,}|(?:\\*[ \\t]*){3,}|(?:_[ \\t]*){3,})$")
static var _QUOTE := _re("^ {0,3}((?:> ?)+)(.*)$")
static var _FENCE := _re("^(\\s*)(`{3,}|~{3,})\\s*([A-Za-z0-9+#_-]*)")
static var _TABLE := _re("^ *\\|? *:?-{1,}:? *(?:\\| *:?-{1,}:? *)*\\|? *$")


func _blocks(lines: PackedStringArray) -> void:
	var i := 0
	var levels: Array[int] = []          # how far the lists are moved in, in the text
	var list_in := 0.0
	while i < lines.size():
		var l := lines[i]
		var bare := l.strip_edges()
		if bare == "":
			_gap()
			i += 1
			# A list goes on if the next text is moved in or another item.
			var k := i
			while k < lines.size() and lines[k].strip_edges() == "":
				k += 1
			if k < lines.size() and not levels.is_empty() and _LIST.search(lines[k]) == null and not lines[k].begins_with("  "):
				levels.clear()
			continue
		var f := _FENCE.search(l)
		if f != null:
			var end := f.get_string(2)
			var code: PackedStringArray = []
			i += 1
			while i < lines.size() and not lines[i].strip_edges().begins_with(end):
				code.append(lines[i])
				i += 1
			i += 1
			_changed = true
			if f.get_string(3).to_lower() in ["math", "katex"]:
				_formula("\n".join(code).strip_edges(), true, {})
				continue
			for c in code:
				var r := _coded(c.replace("\t", "    ").trim_prefix(f.get_string(1)))
				r.erase("code")
				_line([r] if c != "" else [], {"cb": true, "in": list_in if not levels.is_empty() else 0.0} if not levels.is_empty() else {"cb": true})
			continue
		var at := {}
		var q := _QUOTE.search(l)
		if q != null:
			at["qt"] = q.get_string(1).count(">")
			l = q.get_string(2)
			_changed = true
			if l.strip_edges() == "":
				_line([], at)
				i += 1
				continue
		if _RULE.search(l) != null:
			_line([object("hr", "---", _base)], at)
			_changed = true
			levels.clear()
			i += 1
			continue
		var h := _HEAD.search(l)
		if h != null:
			var n := h.get_string(1).length()
			at["hd"] = n
			var st := _base.duplicate()
			st["size"] = float(_base["size"]) * HEADS[n]
			st["bold"] = true
			_line(_inline(h.get_string(2), st), at)
			_changed = true
			levels.clear()
			i += 1
			continue
		if i + 1 < lines.size() and "=" in lines[i + 1] and _re("^={3,}\\s*$").search(lines[i + 1]) != null:
			var st := _base.duplicate()
			st["size"] = float(_base["size"]) * HEADS[1]
			st["bold"] = true
			_line(_inline(bare, st), {"hd": 1})
			_changed = true
			i += 2
			continue
		if "|" in l and i + 1 < lines.size() and "-" in lines[i + 1] and "|" in lines[i + 1] and _TABLE.search(lines[i + 1]) != null:
			var rows: PackedStringArray = [bare]
			i += 1
			while i < lines.size() and "|" in lines[i] and lines[i].strip_edges() != "":
				rows.append(lines[i].strip_edges())
				i += 1
			_line([object("table", "\n".join(rows), _base, true)], at)
			_changed = true
			continue
		var li := _LIST.search(l)
		if li != null and (li.get_string(4) != "" or li.get_string(2).length() > 1 or li.get_string(2) in "•-*+") and not (li.get_string(4) == "" and li.get_string(3) == ""):
			var from := li.get_string(1).replace("\t", "    ").length()
			while not levels.is_empty() and from < levels[-1]:
				levels.pop_back()
			if levels.is_empty() or from > levels[-1] + 1:
				levels.append(from)
			list_in = levels.size() * STEP
			at["in"] = list_in
			var mark := li.get_string(2)
			if not mark[0] in "0123456789":
				mark = BULLETS[mini(levels.size() - 1, BULLETS.size() - 1)]
			var first := _base.duplicate()
			var runs: Array = []
			if li.get_string(3) != "":
				runs.append(object("check", "x" if li.get_string(3)[1] in "xX" else "", _base))
				first["text"] = "\t"
			else:
				first["text"] = mark + "\t"
			runs.append(first)
			i = _text(li.get_string(4), lines, i, runs, at)
			_changed = true
			continue
		if not levels.is_empty():
			if l.begins_with("  ") or l.begins_with("\t"):
				at["in"] = list_in
			else:
				levels.clear()
		i = _text(l.strip_edges(false, true) if at.has("in") == false else bare, lines, i, [], at)


# A line of text, which may contain formulas that stand on their own and go over several lines.
# Returns where to go on.
func _text(l: String, lines: PackedStringArray, i: int, runs: Array, at: Dictionary) -> int:
	while true:
		var a := -1
		var open := ""
		for o: String in ["$$", "\\[", "\\begin{"]:
			var p := l.find(o)
			while p > 0 and l[p - 1] == "\\" and (p < 2 or l[p - 2] != "\\"):
				p = l.find(o, p + 1)
			if p >= 0 and (a < 0 or p < a) and l.left(p).count("`") % 2 == 0:
				a = p
				open = o
		if a < 0:
			break
		var end := "$$" if open == "$$" else "\\]"
		if open == "\\begin{":
			var name := l.substr(a + 7, l.find("}", a) - a - 7)
			if not name.replace("*", "") in ["align", "aligned", "equation", "gather", "gathered", "matrix", "pmatrix", "bmatrix", "cases", "array", "split", "vmatrix", "eqnarray", "multline", "alignat"]:
				break
			end = "\\end{%s}" % name
		var src := l.substr(a + (open.length() if open != "\\begin{" else 0))
		var j := i
		var z := src.find(end)
		while z < 0 and j + 1 < lines.size() and j - i < 80:
			j += 1
			var from := src.length()
			src += "\n" + lines[j].trim_prefix("> ").trim_prefix(">") if at.has("qt") else "\n" + lines[j]
			z = src.find(end, maxi(0, from - 1))
		if z < 0:
			break
		var before := l.left(a).strip_edges(false, true)
		var rest := src.substr(z + end.length())
		src = src.left(z + (end.length() if open == "\\begin{" else 0)).strip_edges()
		i = j
		if src != "":
			# $$x$$ in the middle of a sentence stays there.
			var alone := before == "" or rest.strip_edges() == "" or "\n" in src or open != "$$"
			if alone:
				if before != "" or not runs.is_empty():
					_line(runs + _inline(before, _base), at)
				_formula(src, true, _in_line(at))
				runs = []
			else:
				runs = runs + _inline(before + " ", _base) + [object("math", src, _base)]
			_changed = true
		l = rest if runs.size() > 0 else rest.strip_edges()
		if l in [".", ",", ";"] and not _out.is_empty() and not _out[-1][0].is_empty() and _out[-1][0][-1].get("obj", "") == "math":
			_out[-1][0][-1]["src"] += l
			l = ""
		if l.strip_edges() == "":
			if not runs.is_empty():
				_line(runs, at)
			return i + 1
	_line(runs + _inline(l.trim_suffix("\\"), _base), at)
	return i + 1


static func _in_line(at: Dictionary) -> Dictionary:
	var d := {}
	for k: String in ["in", "qt"]:
		if at.has(k):
			d[k] = at[k]
	return d


func _coded(t: String) -> Dictionary:
	var r := _base.duplicate()
	r["text"] = t
	r["code"] = true
	r["font"] = CODE_FONT
	r["size"] = float(_base["size"]) * 0.92
	return r


# ================================================================ Inside of a line

const PAIRS := [["***", ["bold", "italic"]], ["___", ["bold", "italic"]], ["**", ["bold"]], ["__", ["bold"]], ["~~", ["strike"]], ["*", ["italic"]], ["_", ["italic"]]]
const TAGS := {"b": "bold", "strong": "bold", "i": "italic", "em": "italic", "u": "underline", "ins": "underline", "s": "strike", "del": "strike"}


func _inline(t: String, st: Dictionary) -> Array:
	var out: Array = []
	var plain := ""
	var i := 0
	var flush := func(done: String) -> void:
		if done != "":
			var r := st.duplicate()
			r["text"] = done
			out.append(r)
	while i < t.length():
		var ch := t[i]
		# Quick way through ordinary letters
		if not ch in "\\`$*_~[!<&h":
			plain += ch
			i += 1
			continue
		if ch == "\\" and i + 1 < t.length():
			var n := t[i + 1]
			if n == "(":
				var e := t.find("\\)", i + 2)
				if e > 0:
					flush.call(plain)
					plain = ""
					out.append(object("math", t.substr(i + 2, e - i - 2).strip_edges(), st))
					_changed = true
					i = e + 2
					continue
			if n in "\\`*_{}[]()#+-.!$|~<>\"":
				plain += n
				_changed = true
				i += 2
				continue
		elif ch == "`":
			var n := 1
			while i + n < t.length() and t[i + n] == "`":
				n += 1
			var e := t.find("`".repeat(n), i + n)
			if e > 0:
				flush.call(plain)
				plain = ""
				var c := t.substr(i + n, e - i - n)
				if c.length() > 2 and c.begins_with(" ") and c.ends_with(" "):
					c = c.substr(1, c.length() - 2)
				var r := st.duplicate()
				r["text"] = c
				r["code"] = true
				r["font"] = CODE_FONT
				r["size"] = float(st["size"]) * 0.92
				out.append(r)
				_changed = true
				i = e + n
				continue
		elif ch == "$":
			var e := formula_end(t, i)
			if e > 0:
				var n := 2 if t[i + 1] == "$" else 1
				flush.call(plain)
				plain = ""
				out.append(object("math", t.substr(i + n, e - i - n).strip_edges(), st))
				_changed = true
				i = e + n
				continue
		elif ch == "[" or ch == "!" and i + 1 < t.length() and t[i + 1] == "[":
			var from := i + (1 if ch == "[" else 2)
			var e := _matching(t, from)
			if e > 0 and e + 1 < t.length() and t[e + 1] == "(":
				var z := t.find(")", e + 2)
				# Addresses may contain brackets themselves.
				while z > 0 and t.substr(e + 2, z - e - 2).count("(") > t.substr(e + 2, z - e - 2).count(")"):
					z = t.find(")", z + 1)
				if z > 0:
					flush.call(plain)
					plain = ""
					var url := t.substr(e + 2, z - e - 2).strip_edges().get_slice(" ", 0).trim_prefix("<").trim_suffix(">")
					var s2 := st.duplicate()
					s2["link"] = url
					s2["underline"] = true
					var name := t.substr(from, e - from)
					out.append_array(_inline(name if name != "" else url, s2))
					_changed = true
					i = z + 1
					continue
		elif ch == "<" or ch == "h" and t.substr(i, 4) == "http" and not st.has("link"):
			var m := _re("^<?(https?://[^\\s<>]*[^\\s<>.,;:!?)\\]])>?").search(t.substr(i, 600))
			if m != null and (i == 0 or ch == "<" or not t[i - 1].to_lower() in "abcdefghijklmnopqrstuvwxyz"):
				flush.call(plain)
				plain = ""
				var r := st.duplicate()
				r["text"] = m.get_string(1)
				r["link"] = m.get_string(1)
				r["underline"] = true
				out.append(r)
				_changed = true
				i += m.get_string().length() if ch == "<" else m.get_string(1).length()
				continue
			var g := _re("^<(/?)([a-zA-Z]+) */?>").search(t.substr(i, 12)) if ch == "<" else null
			if g != null:
				var tag := g.get_string(2).to_lower()
				if tag == "br":
					plain += "\n"
					_changed = true
					i += g.get_string().length()
					continue
				var e := t.find("</%s>" % g.get_string(2), i)
				if TAGS.has(tag) and e > 0:
					flush.call(plain)
					plain = ""
					var s2 := st.duplicate()
					s2[TAGS[tag]] = true
					var from := i + g.get_string().length()
					out.append_array(_inline(t.substr(from, e - from), s2))
					_changed = true
					i = e + tag.length() + 3
					continue
		elif ch == "&":
			var hit := false
			for e: Array in [["&nbsp;", " "], ["&lt;", "<"], ["&gt;", ">"], ["&amp;", "&"], ["&quot;", "\""]]:
				if t.substr(i, e[0].length()) == e[0]:
					plain += e[1]
					i += e[0].length()
					hit = true
					break
			if hit:
				continue
		elif ch in "*_~":
			var done := false
			for p: Array in PAIRS:
				var d: String = p[0]
				if t.substr(i, d.length()) != d:
					continue
				var e := _closing(t, i, d)
				if e > 0:
					flush.call(plain)
					plain = ""
					var s2 := st.duplicate()
					for k: String in p[1]:
						s2[k] = true
					out.append_array(_inline(t.substr(i + d.length(), e - i - d.length()), s2))
					_changed = true
					i = e + d.length()
					done = true
					break
			if done:
				continue
			# No partner: the whole row of signs is just text.
			while i < t.length() and t[i] == ch:
				plain += ch
				i += 1
			continue
		plain += ch
		i += 1
	flush.call(plain)
	return out


## A pair of signs that starts at i and ends with the text: how long they are and what they set.
static func span(t: String, i: int) -> Dictionary:
	if t[i] == "`":
		return {"n": 1, "set": {"code": true, "font": CODE_FONT}} if t.find("`", i + 1) == t.length() - 1 and t.length() - i > 2 else {}
	for p: Array in PAIRS:
		var d: String = p[0]
		if t.substr(i, d.length()) == d:
			if _closing(t, i, d) == t.length() - d.length():
				var set_to := {}
				for k: String in p[1]:
					set_to[k] = true
				return {"n": d.length(), "set": set_to}
			return {}
	return {}


## Where the $ of a formula that starts at i is closed, or -1. Prices are no formulas.
static func formula_end(t: String, i: int) -> int:
	var two := t.substr(i, 2) == "$$"
	var from := i + (2 if two else 1)
	if from >= t.length() or not two and t[from] in " \t\n":
		return -1
	var e := from
	while e < t.length():
		if t[e] == "\\":
			e += 2
			continue
		if t[e] == "$":
			if two:
				if t.substr(e, 2) == "$$":
					return e if e > from else -1
			elif not t[e - 1] in " \t" and not (e + 1 < t.length() and t[e + 1] in "0123456789"):
				return e if e > from else -1
			elif not t[e - 1] in " \t":
				return -1
		elif t[e] == "\n" and e + 1 < t.length() and t[e + 1] == "\n":
			return -1
		e += 1
	return -1


static func _matching(t: String, from: int) -> int:
	var open := 1
	var i := from
	while i < t.length():
		if t[i] == "\\":
			i += 1
		elif t[i] == "[":
			open += 1
		elif t[i] == "]":
			open -= 1
			if open == 0:
				return i
		i += 1
	return -1


static func _word(ch: String) -> bool:
	return ch != "" and (ch.to_lower() != ch.to_upper() or ch in "0123456789")


# The end of **bold** and the like. Signs with spaces around them, as in 2 * 3, and those within
# words, as in my_file_name, are no Markdown.
static func _closing(t: String, i: int, d: String) -> int:
	var n := d.length()
	var from := i + n
	if from >= t.length() or t[from] in " \t\n" or t[from] == d[0]:
		return -1
	if (d[0] == "_" or d == "*") and i > 0 and _word(t[i - 1]):
		return -1
	var e := from + 1
	while e < t.length():
		var ch := t[e]
		if ch == "\\":
			e += 2
			continue
		if ch == "`":
			var z := t.find("`", e + 1)
			if z > 0:
				e = z + 1
				continue
		if ch == "$":
			var z := formula_end(t, e)
			if z > 0:
				e = z + (2 if t.substr(e, 2) == "$$" else 1)
				continue
		if ch == d[0]:
			var run := 1
			while e + run < t.length() and t[e + run] == d[0]:
				run += 1
			var fits := run == n or run > n and (run - n) >= n or n == 1 and run == 3 or n == 2 and run == 3
			if fits and not t[e - 1] in " \t\n" and not (d[0] == "_" and e + run < t.length() and _word(t[e + run])):
				return e + run - n
			e += run
			continue
		e += 1
	return -1


# ================================================================ Back to Markdown

## The Markdown for these pieces. plain: formulas and tables as their source, everything else as it reads.
static func source(runs: Array, plain := false) -> String:
	var lines: Array = [[]]
	var ats: Array = [{}]
	for r: Dictionary in runs:
		var parts := str(r["text"]).split("\n")
		for i in parts.size():
			if i > 0:
				if lines[-1].is_empty():
					ats[-1] = r
				lines.append([])
				ats.append({})
			if parts[i] != "":
				var c := r.duplicate()
				c["text"] = parts[i]
				if lines[-1].is_empty():
					ats[-1] = r
				lines[-1].append(c)
	var out := ""
	var code := false
	for n in lines.size():
		var l: Array = lines[n]
		var at: Dictionary = ats[n]
		var pre := ""
		if not plain:
			if at.get("cb", false) != code:
				code = not code
				out += "```\n"
			if not code:
				if int(at.get("qt", 0)) > 0:
					pre += "> ".repeat(int(at["qt"]))
				if float(at.get("in", 0.0)) > 0.0:
					pre += "  ".repeat(maxi(0, roundi(float(at["in"]) / STEP) - 1))
				if int(at.get("hd", 0)) > 0:
					pre += "#".repeat(int(at["hd"])) + " "
		var body := ""
		for i in l.size():
			var r: Dictionary = l[i]
			var t := str(r["text"])
			if r.has("obj"):
				match r["obj"]:
					"math": body += ("$$%s$$" if r.get("disp", false) else "$%s$") % r["src"]
					"check": body += ("- [x]" if r["src"] == "x" else "- [ ]") if not plain else ("[x]" if r["src"] == "x" else "[ ]")
					_: body += str(r["src"])
				continue
			if plain or code:
				body += t.replace("\t", " ") if plain and at.has("in") else t
				continue
			if i <= 1 and at.has("in") and "\t" in t:
				var mark := t.get_slice("\t", 0)
				body += (("- " if mark in BULLETS else mark + " ") if mark != "" else " ")
				t = t.substr(mark.length() + 1)
				if t == "":
					continue
			body += _marked(t, r, int(at.get("hd", 0)) > 0)
		out += pre + body + ("\n" if n < lines.size() - 1 else "")
	if code:
		out += "\n```"
	return out


static func _marked(t: String, r: Dictionary, head: bool) -> String:
	if r.get("code", false):
		return "`" + t + "`"
	if r.has("link"):
		return t if t == r["link"] else "[%s](%s)" % [t, r["link"]]
	# Signs that would mean something get a \ in front.
	var p := new()
	p._base = r
	p._inline(t, r)
	if p._changed:
		var safe := ""
		for ch in t:
			safe += "\\" + ch if ch in "\\`*_$~[<" else ch
		t = safe
	var a := t.length() - t.lstrip(" \t").length()
	var b := t.rstrip(" \t").length()
	if a >= b:
		return t
	var m := ""
	if r.get("bold", false) and not head:
		m += "**"
	if r.get("italic", false):
		m += "*"
	if r.get("strike", false):
		m += "~~"
	var inner := t.substr(a, b - a)
	if r.get("underline", false):
		inner = "<u>%s</u>" % inner
	return t.left(a) + m + inner + m.reverse() + t.substr(b)

extends RefCounted
## The colors of PDFs: reads color spaces and functions, and says what a color looks like on a screen.
## res: see Pick below. Everything is static, what was read is kept by whoever asked.

# What PDFium makes of cyan, magenta, yellow and black at 0, 25, 50, 75 and 100 % each. In between it is nearly straight.
const CMYK := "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"

enum {GRAY, RGB, CMYK4, LAB, CALRGB, INDEXED, INK, PATTERN}

static var _cmyk := _cmyk_table()


## A color space. n: how many numbers a color has
class Space:
	var kind := GRAY
	var n := 1
	var base: Space = null
	var table := PackedColorArray()     # of an indexed one
	var fns: Array[Fn] = []             # from inks to the base
	var none := false                   # an ink that is never printed
	var white := Vector3.ONE
	var gamma := Vector3.ONE
	var mix := PackedFloat64Array([1, 0, 0, 0, 1, 0, 0, 0, 1])
	var bounds := PackedFloat64Array()
	var seen := PackedColorArray()      # what whoever shows it makes of a grid of its colors, the first number goes on fastest
	var steps := 0                      # how many of them for each number

	func first() -> PackedFloat64Array:
		var v := PackedFloat64Array()
		v.resize(n)
		if kind == CMYK4:
			v[3] = 1.0
		elif kind == INK:
			v.fill(1.0)
		return v


## A function of a PDF
class Fn:
	var type := -1
	var from := PackedFloat64Array()
	var to := PackedFloat64Array()
	var c0 := PackedFloat64Array()
	var c1 := PackedFloat64Array()
	var power := 1.0
	var parts: Array[Fn] = []
	var bounds := PackedFloat64Array()
	var encode := PackedFloat64Array()
	var decode := PackedFloat64Array()
	var size := PackedInt32Array()
	var bits := 8
	var data := PackedByteArray()
	var code: Array = []

	func outs() -> int:
		match type:
			2: return c0.size()
			3: return parts[0].outs() if not parts.is_empty() else 0
		return to.size() / 2

	func at(v: PackedFloat64Array) -> PackedFloat64Array:
		var x := v.duplicate()
		for i in mini(x.size(), from.size() / 2):
			x[i] = clampf(x[i], from[i * 2], from[i * 2 + 1])
		var out := PackedFloat64Array()
		match type:
			0:
				out = _sampled(x)
			2:
				var t := x[0] if power == 1.0 else pow(maxf(x[0], 0.0), power)
				for i in c0.size():
					out.append(c0[i] + t * (c1[i] - c0[i]))
			3:
				var k := 0
				while k < bounds.size() and x[0] >= bounds[k]:
					k += 1
				k = mini(k, parts.size() - 1)
				var a := from[0] if k == 0 else bounds[k - 1]
				var b := from[1] if k >= bounds.size() else bounds[k]
				var t := encode[k * 2]
				if b > a:
					t += (x[0] - a) / (b - a) * (encode[k * 2 + 1] - encode[k * 2])
				out = parts[k].at(PackedFloat64Array([t]))
			4:
				var stack: Array = Array(x)
				if not _run(code, stack, 0):
					stack.clear()
				var want := to.size() / 2
				while stack.size() < want:
					stack.push_front(0.0)
				for i in want:
					out.append(float(stack[stack.size() - want + i]))
		for i in mini(out.size(), to.size() / 2):
			out[i] = clampf(out[i], to[i * 2], to[i * 2 + 1])
		return out

	func _sampled(x: PackedFloat64Array) -> PackedFloat64Array:
		var m := size.size()
		var many := to.size() / 2
		var lo := PackedInt32Array()
		var part := PackedFloat64Array()
		var step := PackedInt32Array()
		var s := 1
		for i in m:
			var span := from[i * 2 + 1] - from[i * 2]
			var e := encode[i * 2] + ((x[i] - from[i * 2]) / span if span != 0.0 else 0.0) * (encode[i * 2 + 1] - encode[i * 2])
			e = clampf(e, 0.0, size[i] - 1.0)
			var f := mini(int(e), maxi(0, size[i] - 2))
			lo.append(f)
			part.append(e - f)
			step.append(s)
			s *= size[i]
		var out := PackedFloat64Array()
		out.resize(many)
		for c in 1 << m:
			var w := 1.0
			var at_ := 0
			for i in m:
				if c >> i & 1:
					w *= part[i]
					at_ += (lo[i] + 1) * step[i]
				else:
					w *= 1.0 - part[i]
					at_ += lo[i] * step[i]
			if w > 0.0:
				for j in many:
					out[j] += w * _value(at_ * many + j)
		var top := float((1 << bits) - 1)
		for j in many:
			out[j] = decode[j * 2] + out[j] / top * (decode[j * 2 + 1] - decode[j * 2])
		return out

	func _value(i: int) -> int:
		if bits == 8:
			return data[i] if i < data.size() else 0
		var b := i * bits
		var v := 0
		for k in (bits + 7) / 8 + (1 if b % 8 != 0 and bits > 8 else 0):
			v = v << 8 | (data[b / 8 + k] if b / 8 + k < data.size() else 0)
		var have := ((bits + 7) / 8 + (1 if b % 8 != 0 and bits > 8 else 0)) * 8
		return v >> maxi(0, have - b % 8 - bits) & ((1 << bits) - 1)

	func _run(what: Array, s: Array, deep: int) -> bool:
		if deep > 12:
			return false
		var i := 0
		while i < what.size():
			var t: Variant = what[i]
			i += 1
			if t is float:
				s.append(t)
				continue
			if t is Array:
				# { } if   or   { } { } ifelse
				if i < what.size() and what[i] is String and what[i] == "if":
					i += 1
					if s.is_empty():
						return false
					if float(s.pop_back()) != 0.0 and not _run(t, s, deep + 1):
						return false
				elif i + 1 < what.size() and what[i] is Array and what[i + 1] is String:
					if s.is_empty():
						return false
					if not _run(t if float(s.pop_back()) != 0.0 else what[i], s, deep + 1):
						return false
					i += 2
				continue
			var op: String = t
			if op == "true" or op == "false":
				s.append(1.0 if op == "true" else 0.0)
				continue
			if s.is_empty():
				return false
			var b: float = s.pop_back()
			match op:
				"pop": pass
				"dup": s.append_array([b, b])
				"abs": s.append(absf(b))
				"neg": s.append(-b)
				"ceiling": s.append(ceilf(b))
				"floor": s.append(floorf(b))
				"round": s.append(floorf(b + 0.5))
				"truncate", "cvi": s.append(float(int(b)))
				"cvr": s.append(b)
				"sqrt": s.append(sqrt(maxf(b, 0.0)))
				"sin": s.append(sin(deg_to_rad(b)))
				"cos": s.append(cos(deg_to_rad(b)))
				"ln": s.append(log(maxf(b, 1e-30)))
				"log": s.append(log(maxf(b, 1e-30)) / log(10.0))
				"not": s.append(1.0 if b == 0.0 else 0.0)
				"copy":
					var n := int(b)
					if n < 0 or n > s.size():
						return false
					s.append_array(s.slice(s.size() - n))
				"index":
					var n := int(b)
					if n < 0 or n >= s.size():
						return false
					s.append(s[s.size() - 1 - n])
				_:
					if s.is_empty():
						return false
					var a: float = s.pop_back()
					match op:
						"add": s.append(a + b)
						"sub": s.append(a - b)
						"mul": s.append(a * b)
						"div": s.append(a / b if b != 0.0 else 0.0)
						"idiv": s.append(float(int(a) / int(b)) if int(b) != 0 else 0.0)
						"mod": s.append(float(int(a) % int(b)) if int(b) != 0 else 0.0)
						"exp": s.append(pow(a, b) if a >= 0.0 or b == floorf(b) else 0.0)
						"atan": s.append(fposmod(rad_to_deg(atan2(a, b)), 360.0))
						"exch": s.append_array([b, a])
						"eq": s.append(1.0 if a == b else 0.0)
						"ne": s.append(1.0 if a != b else 0.0)
						"gt": s.append(1.0 if a > b else 0.0)
						"ge": s.append(1.0 if a >= b else 0.0)
						"lt": s.append(1.0 if a < b else 0.0)
						"le": s.append(1.0 if a <= b else 0.0)
						"and": s.append(float(int(a) & int(b)))
						"or": s.append(float(int(a) | int(b)))
						"xor": s.append(float(int(a) ^ int(b)))
						"bitshift": s.append(float(int(a) << int(b) if b >= 0.0 else int(a) >> int(-b)))
						"roll":
							var n := int(a)
							if n < 0 or n > s.size():
								return false
							if n > 0:
								var j := posmod(int(b), n)
								var some := s.slice(s.size() - n)
								s.resize(s.size() - n)
								s.append_array(some.slice(n - j))
								s.append_array(some.slice(0, n - j))
						_:
							return false
		return true


static func _cmyk_table() -> PackedByteArray:
	return PDFImporter.unpack(Marshalls.base64_to_raw(CMYK))


static func from_cmyk(c: float, m: float, y: float, k: float) -> Color:
	c = clampf(c, 0.0, 1.0) * 4.0
	m = clampf(m, 0.0, 1.0) * 4.0
	y = clampf(y, 0.0, 1.0) * 4.0
	k = clampf(k, 0.0, 1.0) * 4.0
	var c0 := mini(int(c), 3)
	var m0 := mini(int(m), 3)
	var y0 := mini(int(y), 3)
	var k0 := mini(int(k), 3)
	c -= c0
	m -= m0
	y -= y0
	k -= k0
	var at := (((c0 * 5 + m0) * 5 + y0) * 5 + k0) * 3
	var r := 0.0
	var g := 0.0
	var b := 0.0
	for i in 16:
		var w := (c if i & 1 else 1.0 - c) * (m if i & 2 else 1.0 - m) * (y if i & 4 else 1.0 - y) * (k if i & 8 else 1.0 - k)
		if w > 0.0:
			var p := at + (375 if i & 1 else 0) + (75 if i & 2 else 0) + (15 if i & 4 else 0) + (3 if i & 8 else 0)
			r += w * _cmyk[p]
			g += w * _cmyk[p + 1]
			b += w * _cmyk[p + 2]
	return Color(r / 255.0, g / 255.0, b / 255.0)


static func _from_seen(s: Space, v: PackedFloat64Array) -> Color:
	var at := 0
	var step := 1
	var part := PackedFloat64Array()
	for i in s.n:
		var x := clampf(v[i], 0.0, 1.0) * (s.steps - 1)
		var k := mini(int(x), s.steps - 2)
		part.append(x - k)
		at += k * step
		step *= s.steps
	var out := Color(0, 0, 0)
	for c in 1 << s.n:
		var w := 1.0
		var i := at
		step = 1
		for k in s.n:
			if c >> k & 1:
				w *= part[k]
				i += step
			else:
				w *= 1.0 - part[k]
			step *= s.steps
		if w > 0.0:
			out += s.seen[i] * w
	return Color(out, 1.0)


static func _xyz(x: float, y: float, z: float) -> Color:
	# Everything in PDFs is meant for paper white (D50). This turns it into screen white and sRGB in one go.
	return Color(
		3.1338561 * x - 1.6168667 * y - 0.4906146 * z,
		-0.9787684 * x + 1.9161415 * y + 0.0334540 * z,
		0.0719453 * x - 0.2289914 * y + 1.4052427 * z).clamp().linear_to_srgb()


## What a color looks like. v: its numbers
static func rgb(s: Space, v: PackedFloat64Array) -> Color:
	if v.size() < s.n:
		v = v.duplicate()
		v.resize(s.n)
	if s.steps > 1:
		return _from_seen(s, v)
	match s.kind:
		GRAY:
			var g := clampf(v[0], 0.0, 1.0)
			return Color(g, g, g)
		RGB:
			return Color(v[0], v[1], v[2]).clamp()
		CMYK4:
			return from_cmyk(v[0], v[1], v[2], v[3])
		INDEXED:
			return s.table[clampi(int(v[0]), 0, s.table.size() - 1)] if not s.table.is_empty() else Color.BLACK
		INK:
			if s.none:
				return Color.WHITE
			var got := PackedFloat64Array()
			for f in s.fns:
				got.append_array(f.at(v))
			return rgb(s.base, got)
		CALRGB:
			var a := pow(clampf(v[0], 0.0, 1.0), s.gamma.x)
			var b := pow(clampf(v[1], 0.0, 1.0), s.gamma.y)
			var c := pow(clampf(v[2], 0.0, 1.0), s.gamma.z)
			var m := s.mix
			var x := (m[0] * a + m[3] * b + m[6] * c) / maxf(s.white.x, 0.01)
			var y := (m[1] * a + m[4] * b + m[7] * c) / maxf(s.white.y, 0.01)
			var z := (m[2] * a + m[5] * b + m[8] * c) / maxf(s.white.z, 0.01)
			return _xyz(x * 0.9642, y, z * 0.8249)
		LAB:
			var y := (clampf(v[0], 0.0, 100.0) + 16.0) / 116.0
			var x := y + v[1] / 500.0
			var z := y - v[2] / 200.0
			x = x * x * x if x > 6.0 / 29.0 else (x - 4.0 / 29.0) * 108.0 / 841.0
			z = z * z * z if z > 6.0 / 29.0 else (z - 4.0 / 29.0) * 108.0 / 841.0
			y = y * y * y if y > 6.0 / 29.0 else (y - 4.0 / 29.0) * 108.0 / 841.0
			return _xyz(x * 0.9642, y, z * 0.8249)
	return Color.BLACK


# ---------------------------------------------------------------- Reading

## The things in a list or a dictionary ("[...]", "<<...>>"), each one as it stands there
static func split(t: String) -> PackedStringArray:
	var out := PackedStringArray()
	var rx := PDFImporter._get_rx("(?s)%[^\\r\\n]*+|\\[[^\\[\\]()<>%]*+\\]|<<[^\\[\\]()<>%]*+>>|<<|>>|\\[|\\]|(\\((?:[^()\\\\]++|\\\\.|(?1))*+\\))|<[0-9A-Fa-f\\s]*+>|\\d++\\s++\\d++\\s++R(?![A-Za-z0-9])|/[^\\s/<>\\[\\](){}%]*+|[^\\s/<>\\[\\](){}%]++")
	var depth := 0
	var start := 0
	var from := t.find("[")
	var dict := t.find("<<")
	if from == -1 or (dict != -1 and dict < from):
		from = dict
	if from == -1:
		return out
	from += 2 if from == dict else 1
	depth = 1
	# Lists and dictionaries without others in them come in one piece.
	for m in rx.search_all(t, from):
		var a := m.get_start()
		var b := m.get_end()
		var c := t.unicode_at(a)
		if c == 37:
			continue
		if b - a == 1 and c == 91 or b - a == 2 and c == 60 and t.unicode_at(a + 1) == 60:
			depth += 1
			if depth == 2:
				start = a
		elif c == 93 or b - a == 2 and c == 62:
			depth -= 1
			if depth == 1:
				out.append(t.substr(start, b - start))
			elif depth <= 0:
				break
		elif depth == 1:
			out.append(t.substr(a, b - a))
	return out


## The entries of a dictionary, each one as it stands there. The keys come without their slash.
static func dict(t: String) -> Dictionary:
	var out := {}
	if t.find("<<") == -1:
		return out
	var l := split(t)
	var i := 0
	while i + 1 < l.size():
		if l[i].begins_with("/"):
			out[l[i].substr(1)] = l[i + 1]
			i += 2
		else:
			i += 1
	return out


static func text(d: Dictionary) -> String:
	var out := PackedStringArray()
	for k: String in d:
		out.append("/%s %s" % [k, d[k]])
	return "<<" + " ".join(out) + ">>"


static func is_ref(t: String) -> bool:
	return t.length() > 4 and t.ends_with("R") and t.unicode_at(0) < 58 and t.unicode_at(0) > 47


static func ref(t: String) -> int:
	return int(clean(t).strip_edges().get_slice(" ", 0))


static func clean(t: String) -> String:
	return t.replace("\n", " ").replace("\r", " ").replace("\t", " ").replace(String.chr(12), " ")


static func numbers(t: String) -> PackedFloat64Array:
	return clean(t).replace("[", " ").replace("]", " ").split_floats(" ", false)


static func matrix(n: PackedFloat64Array) -> Transform2D:
	return Transform2D(Vector2(n[0], n[1]), Vector2(n[2], n[3]), Vector2(n[4], n[5])) if n.size() >= 6 else Transform2D.IDENTITY


## The bytes of a string as it stands in the file, "(...)" or "<...>"
static func bytes(t: String) -> PackedByteArray:
	var out := PackedByteArray()
	if t.begins_with("<"):
		var h := clean(t.trim_prefix("<").trim_suffix(">")).replace(" ", "")
		return (h + "0" if h.length() % 2 == 1 else h).hex_decode()
	var i := 1
	var n := t.length() - 1
	while i < n:
		var c := t.unicode_at(i)
		i += 1
		if c == 13:
			c = 10
			if i < n and t.unicode_at(i) == 10:
				i += 1
		elif c == 92 and i < n:
			c = t.unicode_at(i)
			i += 1
			match c:
				110: c = 10
				114: c = 13
				116: c = 9
				98: c = 8
				102: c = 12
				10: continue
				13:
					if i < n and t.unicode_at(i) == 10:
						i += 1
					continue
				_:
					if c >= 48 and c < 56:
						c -= 48
						for k in 2:
							if i < n and t.unicode_at(i) >= 48 and t.unicode_at(i) < 56:
								c = c * 8 + t.unicode_at(i) - 48
								i += 1
							else:
								break
		out.append(c & 255)
	return out


## Reads a color space. of: has get_text(reference or text) -> String, unpacked(reference) -> PackedByteArray and
## measure(space, reference to its profile)
## names: the color spaces the page has given names. null: not one we know
static func space(t: String, names: Dictionary, of: RefCounted, deep := 0) -> Space:
	if deep > 6:
		return null
	t = of.get_text(t).strip_edges()
	var s := Space.new()
	if t.begins_with("/"):
		match t.substr(1):
			"DeviceGray", "G", "CalGray": return s
			"DeviceRGB", "RGB", "CalRGB":
				s.kind = RGB
				s.n = 3
				return s
			"DeviceCMYK", "CMYK", "CalCMYK":
				s.kind = CMYK4
				s.n = 4
				return s
			"Pattern":
				s.kind = PATTERN
				s.n = 0
				return s
		return space(names[t.substr(1)], names, of, deep + 1) if names.has(t.substr(1)) else null
	if not t.begins_with("["):
		return null
	var l := split(t)
	if l.is_empty():
		return null
	match of.get_text(l[0]).strip_edges():
		"/DeviceGray", "/G", "/DeviceRGB", "/RGB", "/DeviceCMYK", "/CMYK":
			return space(l[0], {}, of, deep + 1)
		"/CalGray":
			return s
		"/CalRGB":
			var d := dict(of.get_text(l[1])) if l.size() > 1 else {}
			s.kind = CALRGB
			s.n = 3
			var w := numbers(of.get_text(d.get("WhitePoint", "")))
			var g := numbers(of.get_text(d.get("Gamma", "")))
			var m := numbers(of.get_text(d.get("Matrix", "")))
			if w.size() == 3:
				s.white = Vector3(w[0], w[1], w[2])
			if g.size() == 3:
				s.gamma = Vector3(g[0], g[1], g[2])
			if m.size() == 9:
				s.mix = m
			elif g.size() != 3:
				s.kind = RGB
			return s
		"/Lab":
			var d := dict(of.get_text(l[1])) if l.size() > 1 else {}
			s.kind = LAB
			s.n = 3
			s.bounds = numbers(of.get_text(d.get("Range", "[-100 100 -100 100]")))
			return s
		"/ICCBased":
			if l.size() < 2:
				return null
			var d := dict(of.get_text(l[1]))
			var n := int(d.get("N", "0"))
			if n == 0 and d.has("Alternate"):
				return space(d["Alternate"], names, of, deep + 1)
			var other := space(d["Alternate"], names, of, deep + 1) if d.has("Alternate") else null
			if other != null and other.kind == LAB:
				return other
			s.n = n
			match n:
				1: s.kind = GRAY
				3: s.kind = RGB
				4: s.kind = CMYK4
				_: return null
			of.measure(s, l[1])
			return s
		"/Indexed", "/I":
			if l.size() < 4:
				return null
			s.kind = INDEXED
			s.base = space(l[1], names, of, deep + 1)
			if s.base == null or s.base.n == 0:
				return null
			var raw: PackedByteArray = of.unpacked(l[3]) if is_ref(l[3]) and of.get_text(l[3]).strip_edges().begins_with("<<") else bytes(of.get_text(l[3]).strip_edges())
			for i in clampi(int(of.get_text(l[2])), 0, 255) + 1:
				var v := PackedFloat64Array()
				for k in s.base.n:
					var x := raw[i * s.base.n + k] / 255.0 if i * s.base.n + k < raw.size() else 0.0
					if s.base.kind == LAB:
						x = x * 100.0 if k == 0 else lerpf(s.base.bounds[k * 2 - 2], s.base.bounds[k * 2 - 1], x)
					v.append(x)
				s.table.append(rgb(s.base, v))
			return s
		"/Separation", "/DeviceN":
			if l.size() < 4:
				return null
			s.kind = INK
			s.none = l[1] == "/None"
			s.n = split(of.get_text(l[1])).size() if l[0] == "/DeviceN" else 1
			s.base = space(l[2], names, of, deep + 1)
			s.fns = functions(l[3], of)
			if s.base == null or s.base.kind == PATTERN or s.fns.is_empty() or s.n < 1:
				return null
			for f in s.fns:
				if f.type != 4 and f.from.size() / 2 != s.n:
					return null
			return s
		"/Pattern":
			s.kind = PATTERN
			s.base = space(l[1], names, of, deep + 1) if l.size() > 1 else null
			s.n = s.base.n if s.base != null else 0
			return s
	return null


## One function or a list of them. Empty when there is something in it we don't know
static func functions(t: String, of: RefCounted, deep := 0) -> Array[Fn]:
	var out: Array[Fn] = []
	var there: String = of.get_text(t).strip_edges()
	if there.begins_with("["):
		for k in split(there):
			var f := _function(k, of, deep)
			if f == null:
				return []
			out.append(f)
	else:
		var f := _function(t, of, deep)
		if f != null:
			out.append(f)
	return out


static func _function(t: String, of: RefCounted, deep: int) -> Fn:
	if deep > 5:
		return null
	var d := dict(of.get_text(t))
	var f := Fn.new()
	f.type = int(d.get("FunctionType", "-1"))
	f.from = numbers(of.get_text(d.get("Domain", "[0 1]")))
	f.to = numbers(of.get_text(d.get("Range", "")))
	if f.from.size() < 2:
		return null
	match f.type:
		0:
			for v in numbers(of.get_text(d.get("Size", ""))):
				f.size.append(maxi(1, int(v)))
			f.bits = int(d.get("BitsPerSample", "8"))
			f.encode = numbers(of.get_text(d.get("Encode", "")))
			f.decode = numbers(of.get_text(d.get("Decode", "")))
			if f.encode.size() < f.size.size() * 2:
				f.encode.clear()
				for v in f.size:
					f.encode.append_array([0.0, v - 1.0])
			if f.decode.size() < f.to.size():
				f.decode = f.to
			f.data = of.unpacked(t)
			if f.size.is_empty() or f.size.size() > 6 or f.from.size() < f.size.size() * 2 or f.to.is_empty() or f.data.is_empty() or not f.bits in [1, 2, 4, 8, 12, 16, 24, 32]:
				return null
		2:
			f.c0 = numbers(of.get_text(d.get("C0", "[0]")))
			f.c1 = numbers(of.get_text(d.get("C1", "[1]")))
			f.power = float(of.get_text(d.get("N", "1")))
			if f.c0.size() != f.c1.size() or f.c0.is_empty():
				return null
		3:
			f.bounds = numbers(of.get_text(d.get("Bounds", "")))
			f.encode = numbers(of.get_text(d.get("Encode", "")))
			f.parts = functions(d.get("Functions", ""), of, deep + 1)
			if f.parts.is_empty() or f.encode.size() < f.parts.size() * 2 or f.bounds.size() < f.parts.size() - 1:
				return null
		4:
			var words := PDFImporter._get_rx("%[^\\r\\n]*|[{}]|[^\\s{}%]+").search_all(of.unpacked(t).get_string_from_ascii())
			var at: Array[Array] = [[]]
			for m in words:
				var w := m.get_string()
				if w == "{":
					at.append([])
				elif w == "}":
					if at.size() < 2:
						return null
					var done: Array = at.pop_back()
					at[-1].append(done)
				elif not w.begins_with("%"):
					at[-1].append(w.to_float() if w.is_valid_float() else w)
			if at.size() != 1 or at[0].is_empty() or not at[0][0] is Array or f.to.is_empty():
				return null
			f.code = at[0][0]
		_:
			return null
	return f

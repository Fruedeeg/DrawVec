extends RefCounted
## Reads handwritten formulas and writes them as LaTeX. The ink is drawn as a small picture, a network turns that into
## what it shows, and a second one writes the formula sign by sign. Everything happens on the device.
##
## The network is "m6" of Professor Euler math recognition by David Schmid, small and made for this:
## https://github.com/dawei7/professor-euler-math-recognition (code: MIT). Trained further for this app, once for handwriting
## (math_reader_a.res and _b.res) and once for typeset formulas (math_print_a.res and _b.res). These numbers are
## licensed CC BY-NC-SA 4.0, because it was taught with MathWriting (c) Google LLC. So they may be used and passed on with
## this note, but not in anything commercial. See licenses/math_reader.txt.
##
## Four values are kept in one Vector4 and sixteen weights in one Projection: the engine multiplies those in one go, which
## makes this about ten times faster than one number after the other.

const Jobs := preload("res://jobs.gd")

const SYMBOL := 28.0                     # how high a sign is drawn, in pixels
const MOST_H := 256.0
const MOST_W := 1280.0
const MARGIN := 6
const PEN := 1.2                         # half the width of the line
const MOST_SIGNS := 200

const END := 2
const TOKENS := ["<pad>", "<s>", "</s>", "<unk>", "!", "&", "(", ")", "*", "+", ",", "-", ".", "/", "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", ":", ";", "<", "=", ">", "?", "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z", "[", "\\#", "\\%", "\\&", "\\Delta", "\\Gamma", "\\Lambda", "\\Leftrightarrow", "\\Omega", "\\Phi", "\\Pi", "\\Psi", "\\Rightarrow", "\\Sigma", "\\Theta", "\\Upsilon", "\\Vdash", "\\Xi", "\\\\", "\\_", "\\aleph", "\\alpha", "\\angle", "\\approx", "\\backslash", "\\begin", "\\beta", "\\bigcap", "\\bigcirc", "\\bigcup", "\\bigoplus", "\\bigvee", "\\bigwedge", "\\bullet", "\\cap", "\\cdot", "\\chi", "\\circ", "\\cong", "\\cup", "\\dagger", "\\delta", "\\div", "\\dot", "\\emptyset", "\\end", "\\epsilon", "\\equiv", "\\eta", "\\exists", "\\forall", "\\frac", "\\gamma", "\\ge", "\\gg", "\\hat", "\\hbar", "\\hookrightarrow", "\\iff", "\\iint", "\\in", "\\infty", "\\int", "\\iota", "\\kappa", "\\lambda", "\\langle", "\\lceil", "\\le", "\\leftarrow", "\\leftrightarrow", "\\lfloor", "\\ll", "\\longrightarrow", "\\mapsto", "\\mathbb", "\\models", "\\mp", "\\mu", "\\nabla", "\\ne", "\\neg", "\\ni", "\\not", "\\notin", "\\nu", "\\odot", "\\oint", "\\omega", "\\ominus", "\\oplus", "\\otimes", "\\overline", "\\partial", "\\perp", "\\phi", "\\pi", "\\pm", "\\prime", "\\prod", "\\propto", "\\psi", "\\rangle", "\\rceil", "\\rfloor", "\\rho", "\\rightarrow", "\\rightleftharpoons", "\\sigma", "\\sim", "\\simeq", "\\sqrt", "\\sqsubseteq", "\\subset", "\\subseteq", "\\subsetneq", "\\sum", "\\supset", "\\supseteq", "\\tau", "\\theta", "\\tilde", "\\times", "\\top", "\\triangle", "\\triangleleft", "\\triangleq", "\\underline", "\\upsilon", "\\varphi", "\\varpi", "\\varsigma", "\\vartheta", "\\vdash", "\\vdots", "\\vec", "\\vee", "\\wedge", "\\xi", "\\zeta", "\\{", "\\|", "\\}", "]", "^", "_", "a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p", "q", "r", "s", "t", "u", "v", "w", "x", "y", "z", "{", "|", "}"]
# What the layers are: [kind, groups of four in, groups of four out, step]
enum { FIRST, POINT, DEPTH, CROSS }
const PLAN := [[0, 0, 8, 2], [1, 8, 16, 1], [2, 16, 16, 1], [1, 16, 8, 1], [1, 8, 32, 1], [2, 32, 32, 2], [1, 32, 12, 1], [1, 12, 48, 1], [2, 48, 48, 1], [1, 48, 12, 1], [1, 12, 48, 1], [2, 48, 48, 2], [1, 48, 24, 1], [1, 24, 96, 1], [2, 96, 96, 1], [1, 96, 24, 1], [1, 24, 96, 1], [2, 96, 96, 1], [1, 96, 24, 1], [1, 24, 96, 1], [2, 96, 96, 2], [1, 96, 40, 1], [1, 40, 160, 1], [2, 160, 160, 1], [1, 160, 40, 1], [1, 40, 160, 1], [2, 160, 160, 1], [1, 160, 40, 1], [1, 40, 160, 1], [2, 160, 160, 1], [1, 160, 40, 1], [1, 40, 64, 1], [3, 64, 64, 1], [3, 64, 64, 1], [3, 64, 64, 1], [3, 64, 64, 1], [3, 64, 64, 1], [3, 64, 64, 1]]
# The tables of the second network: [groups of four in, groups of four out]
const TABLES := [[64, 192], [64, 64], [64, 64], [64, 64], [64, 256], [256, 64], [64, 192], [64, 64], [64, 64], [64, 64], [64, 256], [256, 64], [64, 192], [64, 64], [64, 64], [64, 64], [64, 256], [256, 64], [64, 58]]
# How much one step of their numbers is, in each of the two networks
const STEPS := [[0.0032515651546418667, 0.0030219864565879107, 0.0026811668649315834, 0.0028781662695109844, 0.003515619086101651, 0.01009648758918047, 0.0034408527426421642, 0.002375554060563445, 0.0029664929024875164, 0.0018728463910520077, 0.0032790491823107004, 0.005802901927381754, 0.0037227431312203407, 0.002968250075355172, 0.00278751109726727, 0.0033342528622597456, 0.005065326578915119, 0.006841027177870274, 0.0020135152153670788],
	[0.00323302811011672, 0.003002795157954097, 0.0027515862602740526, 0.0028827774804085493, 0.003541450947523117, 0.01016024500131607, 0.0033548418432474136, 0.0024058346170932055, 0.0030521140433847904, 0.0018403694266453385, 0.0032957354560494423, 0.0059606521390378475, 0.0037427679635584354, 0.0030471058562397957, 0.0028506978414952755, 0.0033811794128268957, 0.00502758240327239, 0.00692815100774169, 0.0019896163139492273]]

## Two networks of the same kind: one learned from handwriting, one from typeset formulas.
enum { HAND, PRINT }
const FILES := ["res://math_reader_%s.res", "res://math_print_%s.res"]

static var _nets: Array = [null, null]
static var _users := 0                   # formulas being read now
static var _lock := Mutex.new()
var _layers: Array = []                  # [kind, in, out, step, weights, biases]
var _tables: Array = []                  # [in, out, weights, biases]
var _embed := PackedVector4Array()
var _norms: Array = []                   # [factors, offsets]


static func can() -> bool:
	return ResourceLoader.exists("res://math_reader_a.res")


## Lets go of the numbers again, about 30 MB.
static func forget() -> void:
	_lock.lock()
	if _users == 0:
		_nets = [null, null]
	_lock.unlock()


static func _take(kind: int) -> RefCounted:
	_lock.lock()
	if _nets[kind] == null:
		var n: RefCounted = new()
		n._load(kind)
		_nets[kind] = n
	# One at a time is enough to keep.
	_nets[1 - kind] = null
	_users += 1
	var out: RefCounted = _nets[kind]
	_lock.unlock()
	return out


static func _done() -> void:
	_lock.lock()
	_users -= 1
	_lock.unlock()


func _load(kind: int) -> void:
	var a := (load(FILES[kind] % "a") as Image).duplicate() as Image
	a.convert(Image.FORMAT_RGBAF)
	var half := a.get_data().to_vector4_array()
	var b := (load(FILES[kind] % "b") as Image).duplicate() as Image
	b.convert(Image.FORMAT_RGBAF)
	var bytes := b.get_data().to_vector4_array()
	var at := 0
	_layers = []
	for l: Array in PLAN:
		var n: int = l[2] * 9 if l[0] in [FIRST, DEPTH] else l[1] * l[2] * 4
		var w: Variant = half.slice(at, at + n) if l[0] in [FIRST, DEPTH] else _blocks(half, at, n, 1.0, 0.0)
		at += n
		_layers.append([l[0], l[1], l[2], l[3], w, half.slice(at, at + l[2])])
		at += l[2]
	_embed = half.slice(at, at + TOKENS.size() * 64)
	at += TOKENS.size() * 64
	_norms = []
	for i in 10:
		_norms.append([half.slice(at, at + 64), half.slice(at + 64, at + 128)])
		at += 128
	var from := 0
	_tables = []
	for i in TABLES.size():
		var t: Array = TABLES[i]
		var step: float = STEPS[kind][i]
		var n: int = t[0] * t[1] * 4
		_tables.append([t[0], t[1], _blocks(bytes, from, n, 255.0 * step, -128.0 * step), half.slice(at, at + t[1])])
		from += n
		at += t[1]


static func _blocks(v: PackedVector4Array, at: int, n: int, k: float, off: float) -> Array[Projection]:
	var out: Array[Projection] = []
	out.resize(n / 4)
	var o := Vector4(off, off, off, off)
	for i in n / 4:
		var j := at + i * 4
		out[i] = Projection(v[j] * k + o, v[j + 1] * k + o, v[j + 2] * k + o, v[j + 3] * k + o)
	return out


# ---------------------------------------------------------------- The picture

## Draws ink the way the network knows it. Returns [width, height, brightness from 0 to 1 row by row].
static func draw(strokes: Array) -> Array:
	var box := Rect2()
	var sizes := PackedFloat32Array()
	var first := true
	for s: PackedVector2Array in strokes:
		var r := Rect2(s[0], Vector2.ZERO)
		for p in s:
			r = r.expand(p)
		box = r if first else box.expand(r.position).expand(r.end)
		first = false
		if s.size() > 1:
			sizes.append(maxf(r.size.x, r.size.y))
	sizes.sort()
	var n := sizes.size()
	var sign := 1.0 if n == 0 else (sizes[n / 2] if n % 2 == 1 else (sizes[n / 2 - 1] + sizes[n / 2]) * 0.5)
	var size := box.size.max(Vector2(1e-6, 1e-6))
	var k := minf(SYMBOL / maxf(sign, 1e-6), minf((MOST_W - 2 * MARGIN) / size.x, (MOST_H - 2 * MARGIN) / size.y))
	var w := ceili(size.x * k) + 2 * MARGIN
	var h := maxi(ceili(size.y * k) + 2 * MARGIN, 32)
	var off := Vector2(MARGIN, (h - size.y * k) * 0.5)
	var px := PackedFloat32Array()
	px.resize(w * h)
	for s: PackedVector2Array in strokes:
		var a := (s[0] - box.position) * k + off
		if s.size() == 1:
			_line(px, w, h, a, a)
		for i in range(1, s.size()):
			var b := (s[i] - box.position) * k + off
			# Parts shorter than a fraction of a pixel change nothing.
			if b.distance_squared_to(a) < 0.04 and i < s.size() - 1:
				continue
			_line(px, w, h, a, b)
			a = b
	return [w, h, px]


static func _line(px: PackedFloat32Array, w: int, h: int, a: Vector2, b: Vector2) -> void:
	var d := b - a
	var l := d.length_squared()
	var x0 := maxi(floori(minf(a.x, b.x) - PEN - 1.0), 0)
	var x1 := mini(ceili(maxf(a.x, b.x) + PEN + 1.0), w - 1)
	for y in range(maxi(floori(minf(a.y, b.y) - PEN - 1.0), 0), mini(ceili(maxf(a.y, b.y) + PEN + 1.0), h - 1) + 1):
		for x in range(x0, x1 + 1):
			var p := Vector2(x + 0.5, y + 0.5) - a
			var v := minf(PEN + 0.5 - (p - d * (clampf(p.dot(d) / l, 0.0, 1.0) if l > 0.0 else 0.0)).length(), 1.0)
			if v > px[y * w + x]:
				px[y * w + x] = v


# ---------------------------------------------------------------- What it shows

# Runs job(0) to job(n - 1), with the help of other threads.
static func _spread(n: int, job: Callable) -> void:
	NotesManager._run_chunks_with_helpers(n, job)


static func _soft(v: Vector4) -> Vector4:
	return Vector4(v.x / (1.0 + exp(-v.x)), v.y / (1.0 + exp(-v.y)), v.z / (1.0 + exp(-v.z)), v.w / (1.0 + exp(-v.w)))


# Mixes the planes of a picture: each new plane is a sum of all old ones. bend: what comes out goes through a curve.
static func _point(x: Array, l: Array, o: int, bend: bool) -> PackedVector4Array:
	var gi: int = l[1]
	var w: Array[Projection] = l[4]
	var n: int = (x[0] as PackedVector4Array).size()
	var a := PackedVector4Array()
	a.resize(n)
	a.fill(l[5][o])
	for k in range(0, gi, 4):
		var p0 := w[o * gi + k]
		var p1 := w[o * gi + k + 1]
		var p2 := w[o * gi + k + 2]
		var p3 := w[o * gi + k + 3]
		var x0: PackedVector4Array = x[k]
		var x1: PackedVector4Array = x[k + 1]
		var x2: PackedVector4Array = x[k + 2]
		var x3: PackedVector4Array = x[k + 3]
		for i in n:
			a[i] += p0 * x0[i] + p1 * x1[i] + p2 * x2[i] + p3 * x3[i]
	if bend:
		for i in n:
			var v := a[i]
			a[i] = Vector4(v.x / (1.0 + exp(-v.x)), v.y / (1.0 + exp(-v.y)), v.z / (1.0 + exp(-v.z)), v.w / (1.0 + exp(-v.w)))
	return a


# Looks at the neighbors of each pixel, every plane for itself.
static func _depth(x: PackedVector4Array, w: int, h: int, l: Array, o: int) -> PackedVector4Array:
	var step: int = l[3]
	var k: PackedVector4Array = l[4]
	var bias: Vector4 = l[5][o]
	# With an empty border, so that no pixel is a special case
	var wide := w + 2
	var edge := PackedVector4Array()
	edge.resize(wide)
	var p := edge.duplicate()
	for y in h:
		p.append(Vector4.ZERO)
		p.append_array(x.slice(y * w, (y + 1) * w))
		p.append(Vector4.ZERO)
	p.append_array(edge)
	var k0 := k[o * 9]
	var k1 := k[o * 9 + 1]
	var k2 := k[o * 9 + 2]
	var k3 := k[o * 9 + 3]
	var k4 := k[o * 9 + 4]
	var k5 := k[o * 9 + 5]
	var k6 := k[o * 9 + 6]
	var k7 := k[o * 9 + 7]
	var k8 := k[o * 9 + 8]
	var w2 := (w + step - 1) / step
	var out := PackedVector4Array()
	out.resize(w2 * ((h + step - 1) / step))
	var at := 0
	for y in range(0, h, step):
		var i := y * wide
		for x_ in w2:
			var v := bias + p[i] * k0 + p[i + 1] * k1 + p[i + 2] * k2 + p[i + wide] * k3 + p[i + wide + 1] * k4 + p[i + wide + 2] * k5 \
					+ p[i + 2 * wide] * k6 + p[i + 2 * wide + 1] * k7 + p[i + 2 * wide + 2] * k8
			out[at] = Vector4(v.x / (1.0 + exp(-v.x)), v.y / (1.0 + exp(-v.y)), v.z / (1.0 + exp(-v.z)), v.w / (1.0 + exp(-v.w)))
			at += 1
			i += step
	return out


static func _all(n: int, job: Callable) -> Array:
	var out: Array = []
	out.resize(n)
	_spread(n, func(o: int) -> void: out[o] = job.call(o))
	return out


# The picture as keys and values for each layer of the second network: [[keys, values], ...], each 64 planes.
func _look(w: int, h: int, px: PackedFloat32Array) -> Array:
	# The brightness in all four numbers, so the first layer is like the others that look at neighbors.
	var first: Array = _layers[0]
	var grey := PackedVector4Array()
	grey.resize(px.size())
	for i in px.size():
		var v := px[i]
		grey[i] = Vector4(v, v, v, v)
	var x := _all(first[2], func(o: int) -> PackedVector4Array: return _depth(grey, w, h, first, o))
	w = (w + 1) / 2
	h = (h + 1) / 2
	var i := 1
	while _layers[i][1] != 40 or _layers[i][2] != 64:
		var wide: Array = _layers[i]
		var near: Array = _layers[i + 1]
		var back: Array = _layers[i + 2]
		var from := x
		var w0 := w
		var h0 := h
		var mid := _all(wide[2], func(o: int) -> PackedVector4Array: return _depth(_point(from, wide, o, true), w0, h0, near, o))
		var add: bool = near[3] == 1 and wide[1] == back[2]
		x = _all(back[2], func(o: int) -> PackedVector4Array:
			var a := _point(mid, back, o, false)
			if add:
				var b: PackedVector4Array = from[o]
				for j in a.size():
					a[j] += b[j]
			return a
		)
		w = (w + near[3] - 1) / near[3]
		h = (h + near[3] - 1) / near[3]
		i += 3
	var last: Array = _layers[i]
	var seen := x
	var w1 := w
	var h1 := h
	x = _all(64, func(o: int) -> PackedVector4Array:
		var a := _point(seen, last, o, false)
		# Where each spot is: waves over the height in the first half of the numbers, over the width in the second
		var k := o % 32
		var curve := PackedVector4Array()
		for j in (h1 if o < 32 else w1):
			curve.append(_waves(100.0 * (j + 1) / ((h1 if o < 32 else w1) + 1e-6), k, 64))
		for y in h1:
			for c in w1:
				a[y * w1 + c] += curve[y if o < 32 else c]
		return a
	)
	var at := i
	var what := x
	var out: Array = []
	for l in 3:
		out.append([_all(64, func(o: int) -> PackedVector4Array: return _point(what, _layers[at + 1 + l * 2], o, false)),
				_all(64, func(o: int) -> PackedVector4Array: return _point(what, _layers[at + 2 + l * 2], o, false))])
	return out


# Four numbers of a position, the k-th group of them: sines in the first half, cosines in the second.
static func _waves(p: float, k: int, half: int) -> Vector4:
	var out := Vector4.ZERO
	for j in 4:
		var n := k * 4 + j
		var a := p * exp(-log(10000.0) / half * (n % half))
		out[j] = sin(a) if n < half else cos(a)
	return out


# ---------------------------------------------------------------- Writing

static func _table(x: PackedVector4Array, from: int, t: Array) -> PackedVector4Array:
	var gi: int = t[0]
	var go: int = t[1]
	var w: Array[Projection] = t[2]
	var out: PackedVector4Array = (t[3] as PackedVector4Array).duplicate()
	var i := 0
	for o in go:
		var a := out[o]
		for k in range(from, from + gi, 8):
			a += w[i] * x[k] + w[i + 1] * x[k + 1] + w[i + 2] * x[k + 2] + w[i + 3] * x[k + 3] + w[i + 4] * x[k + 4] + w[i + 5] * x[k + 5] + w[i + 6] * x[k + 6] + w[i + 7] * x[k + 7]
			i += 8
		out[o] = a
	return out


static func _norm(x: PackedVector4Array, n: Array) -> PackedVector4Array:
	var f: PackedVector4Array = n[0]
	var off: PackedVector4Array = n[1]
	var sum := Vector4.ZERO
	var sq := 0.0
	for v in x:
		sum += v
		sq += v.dot(v)
	var mean := (sum.x + sum.y + sum.z + sum.w) / 256.0
	var k := 1.0 / sqrt(maxf(sq / 256.0 - mean * mean, 0.0) + 1e-5)
	var m := Vector4(mean, mean, mean, mean)
	var out := PackedVector4Array()
	out.resize(64)
	for i in 64:
		out[i] = (x[i] - m) * k * f[i] + off[i]
	return out


# How much each thing in a list matters for q, and the mix of their values. keys, values: 64 planes, 8 for each head
static func _attend(q: PackedVector4Array, keys: Array, values: Array) -> PackedVector4Array:
	var out := PackedVector4Array()
	out.resize(64)
	var n: int = (keys[0] as PackedVector4Array).size()
	var s := PackedFloat32Array()
	s.resize(n)
	for h in range(0, 64, 8):
		var q0 := q[h]
		var q1 := q[h + 1]
		var q2 := q[h + 2]
		var q3 := q[h + 3]
		var q4 := q[h + 4]
		var q5 := q[h + 5]
		var q6 := q[h + 6]
		var q7 := q[h + 7]
		var k0: PackedVector4Array = keys[h]
		var k1: PackedVector4Array = keys[h + 1]
		var k2: PackedVector4Array = keys[h + 2]
		var k3: PackedVector4Array = keys[h + 3]
		var k4: PackedVector4Array = keys[h + 4]
		var k5: PackedVector4Array = keys[h + 5]
		var k6: PackedVector4Array = keys[h + 6]
		var k7: PackedVector4Array = keys[h + 7]
		var top := -INF
		for i in n:
			var v := (q0.dot(k0[i]) + q1.dot(k1[i]) + q2.dot(k2[i]) + q3.dot(k3[i]) + q4.dot(k4[i]) + q5.dot(k5[i]) + q6.dot(k6[i]) + q7.dot(k7[i])) * 0.1767766952966369
			s[i] = v
			if v > top:
				top = v
		var sum := 0.0
		for i in n:
			var e := exp(s[i] - top)
			s[i] = e
			sum += e
		# What hardly matters is left out.
		var used := PackedInt32Array()
		for i in n:
			if s[i] > 1e-5 * sum:
				used.append(i)
		for j in 8:
			var v: PackedVector4Array = values[h + j]
			var a := Vector4.ZERO
			for i in used:
				a += v[i] * s[i]
			out[h + j] = a / sum
	return out


static func _plus(a: PackedVector4Array, b: PackedVector4Array) -> PackedVector4Array:
	for i in 64:
		a[i] += b[i]
	return a


# One more sign. past: for each layer the keys and values of the signs so far, which are added to. Returns how likely
# each sign is next, as logarithms.
func _step(token: int, place: int, cross: Array, past: Array) -> PackedFloat32Array:
	var x := PackedVector4Array()
	x.resize(64)
	for i in 64:
		x[i] = _embed[token * 64 + i] * 16.0 + _waves(place, i, 128)
	x = _norm(x, _norms[0])
	for l in 3:
		var t := l * 6
		var qkv := _table(_norm(x, _norms[1 + l * 3]), 0, _tables[t])
		var keys: Array = past[l][0]
		var values: Array = past[l][1]
		for i in 64:
			var k := (keys[i] as PackedVector4Array).duplicate()   # others go on from the same signs
			k.append(qkv[64 + i])
			keys[i] = k
			var v := (values[i] as PackedVector4Array).duplicate()
			v.append(qkv[128 + i])
			values[i] = v
		x = _plus(x, _table(_attend(qkv.slice(0, 64), keys, values), 0, _tables[t + 1]))
		var q := _table(_norm(x, _norms[2 + l * 3]), 0, _tables[t + 2])
		x = _plus(x, _table(_attend(q, cross[l][0], cross[l][1]), 0, _tables[t + 3]))
		var wide := _table(_norm(x, _norms[3 + l * 3]), 0, _tables[t + 4])
		for i in wide.size():
			wide[i] = wide[i].max(Vector4.ZERO)
		x = _plus(x, _table(wide, 0, _tables[t + 5]))
	var all := _table(x, 0, _tables[18])
	var out := PackedFloat32Array()
	out.resize(TOKENS.size())
	var top := -INF
	for i in out.size():
		out[i] = all[i / 4][i % 4]
		top = maxf(top, out[i])
	var sum := 0.0
	for v in out:
		sum += exp(v - top)
	var less := top + log(sum)
	for i in out.size():
		out[i] -= less
	return out


static func _fresh() -> Array:
	var out: Array = []
	for l in 3:
		var two: Array = []
		for k in 2:
			var planes: Array = []
			for i in 64:
				planes.append(PackedVector4Array())
			two.append(planes)
		out.append(two)
	return out


static func _copy(past: Array) -> Array:
	return past.map(func(l: Array) -> Array: return [(l[0] as Array).duplicate(), (l[1] as Array).duplicate()])


## The formula in ink, as [[LaTeX, how sure], ...], the best first. strokes: PackedVector2Arrays. Takes up to a few seconds,
## so never on the main thread. go_on: () -> bool, asked now and then.
static func read(strokes: Array, go_on := Callable(), width := 3) -> Array:
	var ink := strokes.filter(func(s: PackedVector2Array) -> bool: return not s.is_empty())
	if ink.is_empty():
		return []
	var p := draw(ink)
	return read_picture(p[0], p[1], p[2], go_on, width, PackedInt32Array(), HAND)


## The same for a picture: ink is 1, paper 0.
## not_there: signs that are known not to be in it, see missing().
static func read_picture(w: int, h: int, px: PackedFloat32Array, go_on := Callable(), width := 3, not_there := PackedInt32Array(), kind := PRINT) -> Array:
	var out: Array = _take(kind)._read(w, h, px, go_on, width, not_there)
	_done()
	return out


func _read(w: int, h: int, px: PackedFloat32Array, go_on: Callable, width: int, not_there: PackedInt32Array) -> Array:
	var cross := _look(w, h, px)
	var alive: Array = [[PackedInt32Array([1]), 0.0, _fresh()]]
	var done: Array = []
	for place in MOST_SIGNS:
		if go_on.is_valid() and not go_on.call():
			return []
		var now := alive
		var chances := _all(now.size(), func(i: int) -> PackedFloat32Array:
			var seq: PackedInt32Array = now[i][0]
			return _step(seq[seq.size() - 1], place, cross, now[i][2])
		)
		var next: Array = []
		for i in now.size():
			var row: PackedFloat32Array = chances[i]
			for j in not_there:
				row[j] = -INF
			for k in width:
				var best := 0
				for j in row.size():
					if row[j] > row[best]:
						best = j
				next.append([i, best, float(now[i][1]) + row[best]])
				row[best] = -INF
		next.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
		alive = []
		for e: Array in next:
			var seq: PackedInt32Array = (now[e[0]][0] as PackedInt32Array).duplicate()
			if e[1] == END:
				done.append([seq.slice(1), float(e[2]) / seq.size()])
			else:
				seq.append(e[1])
				alive.append([seq, e[2], _copy(now[e[0]][2])])
			if alive.size() == width:
				break
		if alive.is_empty():
			break
		var top := -INF
		for d: Array in done:
			top = maxf(top, d[1])
		if done.size() >= width and top > float(alive[0][1]) / (alive[0][0] as PackedInt32Array).size():
			break
	if done.is_empty():
		for a: Array in alive:
			done.append([(a[0] as PackedInt32Array).slice(1), float(a[1]) / (a[0] as PackedInt32Array).size()])
	done.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return done.map(func(d: Array) -> Array: return [say(d[0]), d[1]])


const LIKE := {"\\epsilon": "εϵ∊", "\\phi": "φϕ", "\\varphi": "φϕ", "\\theta": "θϑ", "\\vartheta": "θϑ", "\\pi": "πϖ", "\\varpi": "πϖ", "\\sigma": "σς", "\\varsigma": "σς", "\\rho": "ρϱ",
	"\\mu": "μµ", "\\Omega": "ΩΩ", "\\Delta": "Δ∆", "\\Sigma": "Σ∑", "\\Pi": "Π∏", "\\hat": "^ˆ̂", "\\tilde": "~˜̃", "\\dot": "˙̇¨", "\\vec": "⃗→", "l": "lℓ", "h": "hℎℏ", "\\hbar": "ℏħh", "\\mathbb": ""}


## The letters, digits and accents that a formula can't have when it is made of these letters. A PDF often tells them.
static func missing(letters: String) -> PackedInt32Array:
	var has := {}
	for i in letters.length():
		var k := letters.unicode_at(i)
		if k >= 0x1D400 and k < 0x1D6A4:
			# The letters of mathematics: 13 alphabets of 52
			var n := (k - 0x1D400) % 52
			k = 65 + n if n < 26 else 71 + n
		elif k >= 0x1D6A8 and k < 0x1D7CC:
			var n := (k - 0x1D6A8) % 58
			k = 0x391 + n if n < 25 else (0x3B1 + n - 26 if n >= 26 and n < 51 else "∇∂εθκφρπ".unicode_at(0 if n == 25 else n - 50))
		elif k >= 0x1D7CE and k < 0x1D800:
			k = 48 + (k - 0x1D7CE) % 10
		elif k >= 0x2100 and k < 0x2140 or k >= 0xE000 and k < 0xF900 or k == 0xFFFD:
			return PackedInt32Array()        # letters of their own, or nobody knows what they are
		has[k] = true
	var out := PackedInt32Array()
	const GREEK := ["\\Gamma", "\\Delta", "\\Theta", "\\Lambda", "\\Xi", "\\Pi", "\\Sigma", "\\Phi", "\\Psi", "\\Omega", "\\Upsilon", "\\alpha", "\\beta", "\\gamma", "\\delta", "\\epsilon", "\\zeta", "\\eta", "\\theta",
		"\\vartheta", "\\iota", "\\kappa", "\\lambda", "\\mu", "\\nu", "\\xi", "\\pi", "\\varpi", "\\rho", "\\sigma", "\\varsigma", "\\tau", "\\upsilon", "\\phi", "\\varphi", "\\chi", "\\psi", "\\omega"]
	const LETTERS := "ΓΔΘΛΞΠΣΦΨΩΥαβγδεζηθθικλμνξππρσςτυφφχψω"
	for id in range(3, TOKENS.size()):
		var t: String = TOKENS[id]
		var can_be := ""
		if t.length() == 1 and (_abc(t) or t.is_valid_int()):
			can_be = t
		elif t in GREEK:
			can_be = LETTERS[GREEK.find(t)]
		elif not LIKE.has(t) or t == "\\mathbb":
			continue
		can_be += str(LIKE.get(t, ""))
		var there := false
		for ch in can_be:
			there = there or has.has(ch.unicode_at(0))
		if not there:
			out.append(id)
	return out


static func _abc(t: String) -> bool:
	return t >= "a" and t <= "z" or t >= "A" and t <= "Z"


## Signs as LaTeX. A command in front of a letter needs a space.
static func say(ids: PackedInt32Array) -> String:
	var out := ""
	var command := false
	for id in ids:
		if id < 3:
			continue
		var t: String = TOKENS[id]
		if command and t.length() == 1 and (t >= "a" and t <= "z" or t >= "A" and t <= "Z"):
			out += " "
		out += t
		command = t.length() > 2 and t[0] == "\\"
	return out

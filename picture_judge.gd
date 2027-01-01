extends RefCounted
## What to do with a picture on a dark page: keep it, or turn its lightness around? A small net decides, taught with
## some thousand pictures from all kinds of documents. It sees 64 by 64 points and some measurements of them.
## How it was made: tools/ml in the handover. The numbers of the net: picture_net.gd

const Net := preload("res://picture_net.gd")
const VERSION := 3           # counts up when it decides in another way

const SMALL := 64
const FULL := 256
const N := SMALL * SMALL

# What it says about each cell of a picture, see plan()
const PAGE := 0              # turned like the page
const PHOTO := 1             # stays
const RIM := 2               # white next to something that stays
const SHADE := 3             # white that fades away softly, like a shadow. The same numbers as in pdf_look.gd


## How sure it is that a picture on white paper has to be turned: 0 to 1
static func turn(img: Image, part := Rect2i()) -> float:
	var g := _grid(img, part)
	var a := _small(g)
	return _net(_measure(g, a, part.size if part.has_area() else img.get_size()), a)


# 256 by 256 points of it, red, green and blue one after the other. img: RGB8
static func _grid(img: Image, part: Rect2i) -> PackedByteArray:
	if not part.has_area():
		part = Rect2i(Vector2i.ZERO, img.get_size())
	var src := img.get_data()
	var row := img.get_width() * 3
	var xs := PackedInt32Array()
	for i in FULL:
		xs.append((part.position.x + (i * 2 + 1) * part.size.x / (FULL * 2)) * 3)
	var out := PackedByteArray()
	out.resize(FULL * FULL * 3)
	var to := 0
	var last := -1
	for i in FULL:
		var y := part.position.y + (i * 2 + 1) * part.size.y / (FULL * 2)
		if y == last:
			# the same as the line above
			for k in FULL * 3:
				out[to + k] = out[to + k - FULL * 3]
			to += FULL * 3
			continue
		last = y
		var from := y * row
		for x in xs:
			out[to] = src[from + x]
			out[to + 1] = src[from + x + 1]
			out[to + 2] = src[from + x + 2]
			to += 3
	return out


# The mean of 4 by 4 of them, 0 to 1
static func _small(g: PackedByteArray) -> PackedFloat32Array:
	var sum := PackedInt32Array()
	sum.resize(N * 3)
	var i := 0
	for y in FULL:
		var line := (y >> 2) * SMALL * 3
		for x in FULL:
			var k := line + (x >> 2) * 3
			sum[k] += g[i]
			sum[k + 1] += g[i + 1]
			sum[k + 2] += g[i + 2]
			i += 3
	var out := PackedFloat32Array()
	out.resize(N * 3)
	for k in N * 3:
		out[k] = sum[k] / 4080.0
	return out


static var _linear := _linear_table()    # made at once: several threads measure at the same time


static func _linear_table() -> PackedFloat32Array:
	var lin := PackedFloat32Array()
	for i in 4081:
		var v := i / 4080.0
		lin.append(v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4))
	return lin


# The same as feats() in feat2.py, or the net gets it wrong.
static func _measure(g: PackedByteArray, a: PackedFloat32Array, size: Vector2i) -> PackedFloat64Array:
	var lin := _linear
	var l := PackedFloat64Array()
	var c := PackedFloat64Array()
	l.resize(N)
	c.resize(N)
	var tones := PackedInt32Array()
	tones.resize(10)
	var strong := PackedInt32Array()
	strong.resize(6)
	var hues := PackedInt32Array()
	hues.resize(8)
	var many := PackedInt32Array()
	many.resize(4096)
	var is_strong := PackedByteArray()
	is_strong.resize(N)
	var l1 := 0.0
	var l2 := 0.0
	var c1 := 0.0
	var c2 := 0.0
	var white := 0
	var light := 0
	var dark := 0
	var strongs := 0
	var t1 := 0.0
	var t2 := 0.0
	var ts := 0
	for i in N:
		var r := a[i * 3]
		var gr := a[i * 3 + 1]
		var b := a[i * 3 + 2]
		many[mini(int(r * 16.0), 15) << 8 | mini(int(gr * 16.0), 15) << 4 | mini(int(b * 16.0), 15)] += 1
		var x := lin[roundi(r * 4080.0)]
		var y := lin[roundi(gr * 4080.0)]
		var z := lin[roundi(b * 4080.0)]
		var p := pow(0.4122214708 * x + 0.5363325363 * y + 0.0514459929 * z, 1.0 / 3.0)
		var q := pow(0.2119034982 * x + 0.6806995451 * y + 0.1073969566 * z, 1.0 / 3.0)
		var s := pow(0.0883024619 * x + 0.2817188376 * y + 0.6299787005 * z, 1.0 / 3.0)
		var v := 0.2104542553 * p + 0.7936177850 * q - 0.0040720468 * s
		var ca := 1.9779984951 * p - 2.4285922050 * q + 0.4505937099 * s
		var cb := 0.0259040371 * p + 0.7827717662 * q - 0.8086757660 * s
		var m := sqrt(ca * ca + cb * cb)
		l[i] = v
		c[i] = m
		tones[clampi(int(v * 10.0), 0, 9)] += 1
		strong[clampi(int(m / 0.3 * 6.0), 0, 5)] += 1
		l1 += v
		l2 += v * v
		c1 += m
		c2 += m * m
		if v < 0.3:
			dark += 1
		if v > 0.88 and m < 0.04:
			light += 1
		if m > 0.05:
			is_strong[i] = 1
			strongs += 1
			hues[mini(int((atan2(cb, ca) + PI) / TAU * 8.0), 7)] += 1
		if v > 0.95 and m < 0.02:
			white += 1
		else:
			t1 += v
			t2 += v * v
			ts += is_strong[i]
	var f := PackedFloat64Array()
	for v in tones:
		f.append(v / float(N))
	for v in strong:
		f.append(v / float(N))
	f.append_array([l1 / N, sqrt(maxf(0.0, l2 / N - (l1 / N) ** 2)), c1 / N, sqrt(maxf(0.0, c2 / N - (c1 / N) ** 2))])
	# Its border, two points wide
	var b1 := 0.0
	var b2 := 0.0
	var bl := 0
	var bd := 0
	var bn := 0
	for y in SMALL:
		for x in SMALL:
			if x > 1 and x < SMALL - 2 and y > 1 and y < SMALL - 2:
				continue
			var v := l[y * SMALL + x]
			b1 += v
			b2 += v * v
			bl += 1 if v > 0.95 else 0
			bd += 1 if v < 0.3 else 0
			bn += 1
	f.append_array([b1 / bn, sqrt(maxf(0.0, b2 / bn - (b1 / bn) ** 2)), bl / float(bn), bd / float(bn)])
	f.append_array([white / float(N), light / float(N), dark / float(N)])
	# Steps from one point to the next
	var even := 0
	var soft := 0
	var hard := 0
	var way := 0.0
	var cn := 0
	var cs := 0
	var gn := 0
	var gs := 0
	for y in SMALL:
		for x in SMALL:
			var i := y * SMALL + x
			var v := l[i]
			var dx := absf(l[i + 1] - v) if x < SMALL - 1 else -1.0
			var dy := absf(l[i + SMALL] - v) if y < SMALL - 1 else -1.0
			for d: float in [dx, dy]:
				if d >= 0.0:
					way += d
					if d < 0.004:
						even += 1
					elif d < 0.05:
						soft += 1
					elif d > 0.15:
						hard += 1
			if dx < 0.0 or dy < 0.0:
				continue
			var u := maxf(dx, dy)
			if is_strong[i] and is_strong[i + 1] and is_strong[i + SMALL]:
				cn += 1
				if u > 0.003 and u < 0.05:
					cs += 1
			elif _gray(l, is_strong, i) and _gray(l, is_strong, i + 1) and _gray(l, is_strong, i + SMALL):
				gn += 1
				if u > 0.003 and u < 0.05:
					gs += 1
	var steps := 2.0 * SMALL * (SMALL - 1)
	f.append_array([even / steps, soft / steps, hard / steps, way / steps])
	var top := 0
	var kinds := 0
	var mess := 0.0
	for i in 4096:
		if many[i] > many[top]:
			top = i
		if many[i] > 0:
			kinds += 1
			var p := many[i] / float(N)
			mess -= p * log(p)
	f.append_array([many[top] / float(N), mess / 8.0, kinds / 500.0, (top >> 8) / 15.0, (top >> 4 & 15) / 15.0, (top & 15) / 15.0])
	f.append(strongs / float(N))
	for v in hues:
		f.append(v / float(maxi(1, strongs)))
	var tn := N - white
	if tn > 0:
		f.append_array([t1 / tn, sqrt(maxf(0.0, t2 / tn - (t1 / tn) ** 2)), ts / float(tn)])
	else:
		f.append_array([1.0, 0.0, 0.0])
	# In blocks of 8 by 8
	var calm := 0
	var spread := 0.0
	var clear := 0
	for k in 64:
		var at := (k >> 3) * 8 * SMALL + (k & 7) * 8
		var s1 := 0.0
		var s2 := 0.0
		var least := 9.0
		for y in 8:
			for x in 8:
				var v := l[at + y * SMALL + x]
				s1 += v
				s2 += v * v
				least = minf(least, v)
		var d := sqrt(maxf(0.0, s2 / 64.0 - (s1 / 64.0) ** 2))
		calm += 1 if d < 0.01 else 0
		spread += d
		clear += 1 if least > 0.9 else 0
	f.append_array([calm / 64.0, spread / 64.0, clear / 64.0])
	# Close by, every other line
	even = 0
	soft = 0
	hard = 0
	var sum := 0
	var thin := 0
	var grain := 0
	for y in range(0, FULL, 2):
		var i := y * FULL * 3
		var v0 := -1
		var v1 := (g[i] * 54 + g[i + 1] * 183 + g[i + 2] * 19) >> 8
		for x in range(1, FULL):
			i += 3
			var v := (g[i] * 54 + g[i + 1] * 183 + g[i + 2] * 19) >> 8
			var d := absi(v - v1)
			sum += d
			if d < 2:
				even += 1
			elif d < 12:
				soft += 1
			elif d > 60:
				hard += 1
			if v0 >= 0:
				d = absi(v1 * 2 - v0 - v)
				if d > 90:
					thin += 1
				elif d >= 6 and d < 30:
					grain += 1
			v0 = v1
			v1 = v
	var all := 128.0 * (FULL - 1)
	f.append_array([even / all, soft / all, hard / all, sum / all / 255.0, thin / (128.0 * (FULL - 2)), grain / (128.0 * (FULL - 2))])
	var cells := float((SMALL - 1) * (SMALL - 1))
	f.append_array([cn / cells, cs / float(cn) if cn > 0 else 0.0, gn / cells, gs / float(gn) if gn > 0 else 0.0])
	f.append_array([minf(4.0, size.x / float(size.y)) / 4.0, minf(4.0, size.y / float(size.x)) / 4.0])
	return f


static func _gray(l: PackedFloat64Array, strong: PackedByteArray, i: int) -> bool:
	return strong[i] == 0 and l[i] < 0.93 and l[i] > 0.25


# The nets, see net() in picture_net.gd: some look at the measurements alone, some at the points as well.
static func _net(f: PackedFloat64Array, a: PackedFloat32Array) -> float:
	var n := Net.net()
	var mean: PackedFloat32Array = n["mean"]
	var scale: PackedFloat32Array = n["scale"]
	var x := PackedFloat64Array()
	for i in f.size():
		x.append(clampf((f[i] - mean[i]) / scale[i], -4.0, 4.0))
	var sum := 0.0
	var few: Array = n["few"]
	for k: Array in few:
		sum += _sure(_dense(_dense(x, k[0], k[1], true), k[2], k[3], false)[0])
	var p := sum / few.size()
	if p < n["low"] or p > n["high"]:
		return p              # clear without a closer look
	sum = 0.0
	var many: Array = n["many"]
	for k: Array in many:
		sum += _sure(_look(k, a, x))
	return (p + sum / many.size()) * 0.5


static func _sure(v: float) -> float:
	return 1.0 / (1.0 + exp(-clampf(v, -30.0, 30.0)))


# w: a row for each number that comes out
static func _dense(x: PackedFloat64Array, w: PackedFloat32Array, b: PackedFloat32Array, cut: bool) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var at := 0
	for k in b.size():
		var v := b[k]
		for i in x.size():
			v += x[i] * w[at + i]
		at += x.size()
		out.append(maxf(v, 0.0) if cut else v)
	return out


# Four times a step down to half the size, then the mean and the most of each
static func _look(k: Array, a: PackedFloat32Array, f: PackedFloat64Array) -> float:
	# One plane after the other, each with a rim of zeros
	var size := SMALL
	var row := size + 2
	var planes: Array[PackedFloat32Array] = []
	for c in 3:
		var p := PackedFloat32Array()
		p.resize(row * row)
		for y in size:
			var i := (y + 1) * row + 1
			var from := (y * size) * 3 + c
			for x in size:
				p[i + x] = roundi(a[from + x * 3] * 255.0) / 255.0 * 2.0 - 1.0
		planes.append(p)
	for layer: Array in k[0]:
		var w: PackedFloat32Array = layer[0]
		var b: PackedFloat32Array = layer[1]
		var half := size / 2
		var wide := half + 2
		var next: Array[PackedFloat32Array] = []
		var at := 0
		for o in b.size():
			var out := PackedFloat32Array()
			out.resize(wide * wide)
			for p in planes:
				var w0 := w[at]
				var w1 := w[at + 1]
				var w2 := w[at + 2]
				var w3 := w[at + 3]
				var w4 := w[at + 4]
				var w5 := w[at + 5]
				var w6 := w[at + 6]
				var w7 := w[at + 7]
				var w8 := w[at + 8]
				at += 9
				for y in half:
					var i := y * 2 * row
					var j := (y + 1) * wide + 1
					for x in half:
						out[j] += p[i] * w0 + p[i + 1] * w1 + p[i + 2] * w2 + p[i + row] * w3 + p[i + row + 1] * w4 + p[i + row + 2] * w5 + p[i + row * 2] * w6 + p[i + row * 2 + 1] * w7 + p[i + row * 2 + 2] * w8
						i += 2
						j += 1
			var more := b[o]
			for y in half:
				var j := (y + 1) * wide + 1
				for x in half:
					out[j + x] = maxf(0.0, out[j + x] + more)
			next.append(out)
		planes = next
		size = half
		row = wide
	var v := PackedFloat64Array()
	var top := PackedFloat64Array()
	for p in planes:
		var sum := 0.0
		var most := -1e9
		for y in size:
			for x in size:
				var t := p[(y + 1) * row + 1 + x]
				sum += t
				most = maxf(most, t)
		v.append(sum / (size * size))
		top.append(most)
	v.append_array(top)
	v.append_array(_dense(f, k[1], k[2], true))
	return _dense(_dense(v, k[3], k[4], true), k[5], k[6], false)[0]


# ---------------------------------------------------------------- What stays and what is turned, part by part

const CELLS := 200           # along the longer side
const WHITE := 1
const LEAST := 0.04          # less white around it than this doesn't matter
const PIECES := 12


## What to do with a picture on white paper: {"turn": how sure it is, "photo": does anything of it stay, "whole": all of
## it, "marks", "w", "h": else what happens to each cell of it}. solid: it can't be divided
static func plan(img: Image, solid := false, keep := false) -> Dictionary:
	if img.get_format() != Image.FORMAT_RGB8:
		img = img.duplicate()
		img.convert(Image.FORMAT_RGB8)
	var p := turn(img) if not keep else 0.3
	var out := {"turn": p, "photo": p <= 0.5, "whole": true}
	if solid and p <= 0.5:
		return out
	var s := img.get_size()
	var side := maxi(s.x, s.y)
	var w := clampi(roundi(float(s.x) * mini(CELLS, side) / side), 1, s.x)
	var h := clampi(roundi(float(s.y) * mini(CELLS, side) / side), 1, s.y)
	if w < 8 or h < 8:
		return out
	var level := PackedByteArray()     # its darkest point, 0: it has a strong color, 1: some color
	var cells := _cells(img, w, h, level)
	var marks := PackedByteArray()
	marks.resize(w * h)
	var all := Rect2i(0, 0, w, h)
	if p <= 0.5:
		_things(cells, level, w, all, marks)
	else:
		var gray: Image = img.duplicate()
		gray.convert(Image.FORMAT_L8)
		gray.resize(w, h, Image.INTERPOLATE_TRILINEAR)
		var d := gray.get_data()
		var dark := 0
		for v in d:
			dark += 1 if v < 90 else 0
		if dark * 100 > w * h * 62:
			# Made dark already
			out["photo"] = true
			out["turn"] = minf(p, 0.4)
			return out
		if p < 0.95 and not solid:
			_panels(d, w, h, marks)
		if p < 0.97:
			_dark_rim(d, w, h, marks)
	# A figure of several parts: each one for itself, if that is clear
	var boxes := _pieces(cells, w, h) if not solid else ([] as Array[Rect2i])
	if boxes.size() > 1:
		var n := 0
		for b in boxes:
			if b.get_area() * 33 < w * h or n >= PIECES:
				break
			var from := Vector2i(b.position.x * s.x / w, b.position.y * s.y / h)
			var at := Rect2i(from, Vector2i(b.end.x * s.x / w, b.end.y * s.y / h) - from)
			if mini(at.size.x, at.size.y) < 20:
				continue
			n += 1
			var q := turn(img, at)
			if p > 0.5 and _is_dark(img, at):
				_keep(marks, w, b)       # would get light
			elif p > 0.5 and q < 0.6 * (1.0 - p) + 0.02:
				if _things(cells, level, w, b, marks) > 0.05:
					# Fades into the drawing around it. One would see the cut.
					for y in range(b.position.y, b.end.y):
						for x in range(b.position.x, b.end.x):
							marks[y * w + x] = PAGE
			elif p <= 0.5 and q > 0.8 and not _is_scale(level, w, b, marks):
				for y in range(b.position.y, b.end.y):
					for x in range(b.position.x, b.end.x):
						marks[y * w + x] = PAGE
	var stay := marks.count(PHOTO)
	out["photo"] = stay > 0
	if stay == 0 and p <= 0.5:
		out["shade"] = true
	out["whole"] = stay == 0 or stay == w * h
	if not out["whole"]:
		var words := false
		for i in w * h:
			words = words or marks[i] == PAGE and cells[i] != WHITE
		if not words:
			# Nothing but white around it
			var soft := marks.has(SHADE)
			for i in w * h:
				if marks[i] == PAGE:
					marks[i] = SHADE if soft else RIM
		out["marks"] = marks
		out["words"] = words
		out["w"] = w
		out["h"] = h
	return out


# Is it the scale of a map: a long bar full of color, with some numbers beside it? The map it belongs to stays, so it has to.
static func _is_scale(level: PackedByteArray, w: int, at: Rect2i, marks: PackedByteArray) -> bool:
	var a := at.end
	var b := at.position
	var many := 0
	for y in range(at.position.y, at.end.y):
		for x in range(at.position.x, at.end.x):
			if level[y * w + x] == 0 and marks[y * w + x] == PHOTO:
				many += 1
				a = Vector2i(mini(a.x, x), mini(a.y, y))
				b = Vector2i(maxi(b.x, x + 1), maxi(b.y, y + 1))
	var s := b - a
	return many > 0 and many * 10 > s.x * s.y * 6 and maxi(s.x, s.y) > mini(s.x, s.y) * 5


# Dark photos between charts and words, as in many papers: those with straight edges
static func _panels(d: PackedByteArray, w: int, h: int, marks: PackedByteArray) -> void:
	var seen := PackedByteArray()
	seen.resize(w * h)
	var todo := PackedInt32Array()
	for start in w * h:
		if seen[start] == 1 or d[start] > 165:
			continue
		var a := Vector2i(w, h)
		var b := Vector2i.ZERO
		var many := 0
		todo.append(start)
		seen[start] = 1
		while not todo.is_empty():
			var i := todo[-1]
			todo.remove_at(todo.size() - 1)
			var x := i % w
			var y := i / w
			a = Vector2i(mini(a.x, x), mini(a.y, y))
			b = Vector2i(maxi(b.x, x + 1), maxi(b.y, y + 1))
			many += 1
			for k: int in [i - 1 if x > 0 else i, i + 1 if x < w - 1 else i, i - w if y > 0 else i, i + w if y < h - 1 else i]:
				if seen[k] == 0 and d[k] <= 165:
					seen[k] = 1
					todo.append(k)
		if mini(b.x - a.x, b.y - a.y) < 8 or (b.x - a.x) * (b.y - a.y) * 100 < w * h:
			continue
		# Without words that touch it
		while a.y < b.y and _dark_in(d, w, Rect2i(a.x, a.y, b.x - a.x, 1)) < 0.8:
			a.y += 1
		while a.y < b.y and _dark_in(d, w, Rect2i(a.x, b.y - 1, b.x - a.x, 1)) < 0.8:
			b.y -= 1
		while a.x < b.x and _dark_in(d, w, Rect2i(a.x, a.y, 1, b.y - a.y)) < 0.8:
			a.x += 1
		while a.x < b.x and _dark_in(d, w, Rect2i(b.x - 1, a.y, 1, b.y - a.y)) < 0.8:
			b.x -= 1
		var r := Rect2i(a, b - a)
		if mini(r.size.x, r.size.y) < 8 or r.get_area() * 100 < w * h or _dark_in(d, w, r) < 0.88 or r.get_area() * 5 < many * 4:
			continue
		var sum := 0
		var rough := 0
		for y in range(a.y, b.y):
			for x in range(a.x, b.x - 1):
				sum += d[y * w + x]
				rough += absi(d[y * w + x] - d[y * w + x + 1])
		var n := r.get_area()
		var usual := PackedInt32Array()
		usual.resize(256)
		for y in range(a.y, b.y):
			for x in range(a.x, b.x):
				usual[d[y * w + x]] += 1
		var even := 0
		for i in range(3, 253):
			even = maxi(even, usual[i - 3] + usual[i - 2] + usual[i - 1] + usual[i] + usual[i + 1] + usual[i + 2] + usual[i + 3])
		if even * 5 > n * 3:
			continue
		# Areas of one color, words and hatched ones aren't photos.
		if sum < n * 145 and rough > n * 3 and rough < n * 25:
			_keep(marks, w, r)


# The dark table around a scanned book, the black bar at the top of a slide: dark things at the edge stay dark.
static func _dark_rim(d: PackedByteArray, w: int, h: int, marks: PackedByteArray) -> void:
	const DARK := 80
	var seen := PackedByteArray()
	seen.resize(w * h)
	var from := PackedInt32Array()
	for x in w:
		from.append_array([x, (h - 1) * w + x])
	for y in h:
		from.append_array([y * w, y * w + w - 1])
	for start in from:
		if seen[start] == 1 or d[start] > DARK:
			continue
		var some := PackedInt32Array([start])
		seen[start] = 1
		var at := 0
		var thick := 0
		while at < some.size():
			var i := some[at]
			at += 1
			var x := i % w
			var y := i / w
			var inner := true
			for k: Vector2i in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2)]:
				var a := x + k.x
				var b := y + k.y
				inner = inner and (a < 0 or b < 0 or a >= w or b >= h or d[b * w + a] <= DARK)
			thick += 1 if inner else 0
			for k: int in [i - 1 if x > 0 else i, i + 1 if x < w - 1 else i, i - w if y > 0 else i, i + w if y < h - 1 else i]:
				if seen[k] == 0 and d[k] <= DARK:
					seen[k] = 1
					some.append(k)
		if some.size() * 200 > w * h and thick * 4 > some.size():
			var mine := PackedByteArray()
			mine.resize(w * h)
			for i in some:
				mine[i] = 1
			# With the words in it: what has the dark on both sides, close by
			const GAP := 12
			for y in h:
				var last := -100
				for x in w:
					if mine[y * w + x] == 1:
						if x - last > 1 and x - last <= GAP:
							for k in range(last + 1, x):
								mine[y * w + k] = 2
						last = x
			for x in w:
				var last := -100
				for y in h:
					if mine[y * w + x] == 1:
						if y - last > 1 and y - last <= GAP:
							for k in range(last + 1, y):
								mine[k * w + x] = 2
						last = y
			for i in w * h:
				if mine[i] > 0:
					marks[i] = PHOTO


static func _dark_in(d: PackedByteArray, w: int, r: Rect2i) -> float:
	var dark := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			dark += 1 if d[y * w + x] <= 165 else 0
	return dark / float(maxi(1, r.get_area()))


static func _is_dark(img: Image, at: Rect2i) -> bool:
	var small := img.get_region(at)
	small.convert(Image.FORMAT_L8)
	small.resize(16, 16, Image.INTERPOLATE_TRILINEAR)
	var dark := 0
	for v in small.get_data():
		dark += 1 if v < 120 else 0
	return dark > 16 * 16 * 0.75


# Which cells are white all over
static func _cells(img: Image, w: int, h: int, level: PackedByteArray) -> PackedByteArray:
	var d := img.get_data()
	var iw := img.get_width()
	var ih := img.get_height()
	var least := PackedByteArray()
	least.resize(w * h)
	least.fill(255)
	var most := PackedByteArray()      # how colorful
	most.resize(w * h)
	var cols := PackedInt32Array()
	for x in iw:
		cols.append(x * w / iw)
	var i := 0
	for y in ih:
		var line := (y * h / ih) * w
		for x in iw:
			var r := d[i]
			var g := d[i + 1]
			var b := d[i + 2]
			i += 3
			var a := mini(r, mini(g, b))
			var k := line + cols[x]
			if a < least[k]:
				least[k] = a
			a = maxi(r, maxi(g, b)) - a
			if a > most[k]:
				most[k] = a
	var out := PackedByteArray()
	out.resize(w * h)
	for k in w * h:
		if least[k] >= 237 and most[k] <= 12:
			out[k] = WHITE
		level.append(maxi(2, least[k]) if most[k] <= (22 if least[k] > 45 else 50) else 1 if most[k] < 70 else 0)
	return out


# Marks what stays in a part of a picture: the things in it with their insides. White around them gets dark, thin things
# beside them, like words and lines, are turned. Says how much of it fades away.
static func _things(cells: PackedByteArray, level: PackedByteArray, w: int, at: Rect2i, marks: PackedByteArray) -> float:
	var tw := at.size.x
	var th := at.size.y
	var n := tw * th
	# White that is joined to the edge: 1. What it fades into: 2
	var out := PackedByteArray()
	out.resize(n)
	var todo := PackedInt32Array()
	for x in tw:
		todo.append(x)
		todo.append((th - 1) * tw + x)
	for y in th:
		todo.append(y * tw)
		todo.append(y * tw + tw - 1)
	var many := 0
	var fades := PackedInt32Array()
	while not todo.is_empty():
		var i := todo[-1]
		todo.remove_at(todo.size() - 1)
		if out[i] == 1:
			continue
		var x := i % tw
		var y := i / tw
		var c := (at.position.y + y) * w + at.position.x + x
		if cells[c] != WHITE:
			if level[c] >= 224:
				fades.append(i)
			continue
		out[i] = 1
		many += 1
		# The white behind a pale line, as in the grid of a chart, belongs to it.
		if level[c] > 1:
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				for k in range(1, 4):
					var a := x + d.x * k
					var b := y + d.y * k
					if a < 0 or b < 0 or a >= tw or b >= th:
						break
					var to := (at.position.y + b) * w + at.position.x + a
					if cells[to] == WHITE:
						if k > 1:
							todo.append(b * tw + a)
						break
					if level[to] < 180:
						break
		if x > 0:
			todo.append(i - 1)
		if x < tw - 1:
			todo.append(i + 1)
		if y > 0:
			todo.append(i - tw)
		if y < th - 1:
			todo.append(i + tw)
	var soft := 0
	if many > n * LEAST:
		while not fades.is_empty():
			var i := fades[-1]
			fades.remove_at(fades.size() - 1)
			if out[i] > 0:
				continue
			out[i] = 2
			soft += 1
			var x := i % tw
			var y := i / tw
			var here := level[(at.position.y + y) * w + at.position.x + x]
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var a := x + d.x
				var b := y + d.y
				if a < 0 or b < 0 or a >= tw or b >= th or out[b * tw + a] > 0:
					continue
				var l := level[(at.position.y + b) * w + at.position.x + a]
				if l >= 140 and absi(l - here) <= 6:
					fades.append(b * tw + a)
	# How much of the edge is like that. A photo may have some white there too.
	var sides := PackedByteArray()
	for x in tw:
		sides.append_array([out[x], out[(th - 1) * tw + x]])
	for y in th:
		sides.append_array([out[y * tw], out[y * tw + tw - 1]])
	var clear := sides.count(1)
	var edge := clear + sides.count(2)
	if soft * 2 > n - many and clear > (tw + th) * 1.9:
		# It's not the paper that fades here, the thing itself is that light.
		for i in n:
			out[i] = 1 if out[i] == 1 else 0
		soft = 0
		edge = clear
	# With less pure white than that it could be the sky.
	if many < n * LEAST or edge < tw + th or clear < (tw + th) * 1.06:
		_keep(marks, w, at)
		_strips(cells, w, at, marks)
		return soft / float(n)
	var far := _how_far(out, tw, th)
	if _is_cut_seen(out, far, level, w, at):
		var least := 255
		for y in range(at.position.y, at.end.y):
			for x in range(at.position.x, at.end.x):
				least = mini(least, level[y * w + x])
		if least > 120:
			return soft / float(n)       # nothing but a soft gray shadow: it gets dark like the page
		_keep(marks, w, at)
		return soft / float(n)
	var rim := RIM if soft * 100 < n else SHADE
	var need := maxi(2, roundi(mini(tw, th) * 0.02))
	var group := PackedInt32Array()
	group.resize(n)
	var thick := PackedByteArray([0])
	for start in n:
		if out[start] > 0 or group[start] > 0:
			continue
		var id := thick.size()
		var most := 0
		var cells_ := 0
		var strong := 0
		var black := 0
		var white := 0
		var pure := 0
		var a := Vector2i(tw, th)
		var b := Vector2i.ZERO
		todo.append(start)
		group[start] = id
		while not todo.is_empty():
			var i := todo[-1]
			todo.remove_at(todo.size() - 1)
			most = maxi(most, far[i])
			var x := i % tw
			var y := i / tw
			cells_ += 1
			var l := level[(at.position.y + y) * w + at.position.x + x]
			strong += 1 if l == 0 else 0
			black += 1 if l > 1 and l < 70 else 0
			white += 1 if l >= 140 else 0
			pure += 1 if l > 0 and l < 24 or l > 236 else 0
			a = Vector2i(mini(a.x, x), mini(a.y, y))
			b = Vector2i(maxi(b.x, x + 1), maxi(b.y, y + 1))
			for dy in range(-1 if y > 0 else 0, 2 if y < th - 1 else 1):
				for dx in range(-1 if x > 0 else 0, 2 if x < tw - 1 else 1):
					var k := i + dy * tw + dx
					if out[k] == 0 and group[k] == 0:
						group[k] = id
						todo.append(k)
		# Small ones without color are letters, however fat, and the white in an O is no part of the ink. So are larger ones
		# that are black all over.
		var is_thing := most > need and (cells_ * 250 > n and (black * 5 < (cells_ - white) * 3 or cells_ * 25 > n) or strong * 2 > cells_)
		# A shape in nothing but black and white is ink, however large: an icon, a silhouette. A photo of the night is a square.
		if is_thing and pure * 100 > cells_ * 92 and black * 2 > cells_ and cells_ * 100 < (b.x - a.x) * (b.y - a.y) * 88:
			is_thing = false
		# A narrow bar full of color is the scale of a map and stays like the map.
		var bar := most > 1 and strong * 2 > cells_ and cells_ * 500 > n and cells_ * 10 > (b.x - a.x) * (b.y - a.y) * 6 and maxi(b.x - a.x, b.y - a.y) * 4 > mini(tw, th)
		thick.append(1 if is_thing or bar else 0)
	_let_go(out, far, level, w, at)
	_square(out, group, thick, tw, th)
	for y in th:
		for x in tw:
			var i := y * tw + x
			var m := PAGE
			if out[i] == 0:
				if thick[group[i]] == 1:
					m = PHOTO if far[i] > 1 or _at_edge(x, y, tw, th) and not _by_white(out, i, x, y, tw, th) else rim
			elif out[i] == 2:
				m = rim
			elif out[i] == 3:
				m = PAGE
			else:
				# White right beside a thing
				for dy in range(-1 if y > 0 else 0, 2 if y < th - 1 else 1):
					for dx in range(-1 if x > 0 else 0, 2 if x < tw - 1 else 1):
						var k := i + dy * tw + dx
						if out[k] == 2 or out[k] == 0 and thick[group[k]] == 1:
							m = rim
			marks[(at.position.y + y) * w + at.position.x + x] = m
	return soft / float(n)


# What sticks out of a photo with straight edges, or of a block of them, are words beside it: 3
static func _square(out: PackedByteArray, group: PackedInt32Array, thick: PackedByteArray, tw: int, th: int) -> void:
	var cells := {}
	var from := {}
	var to := {}
	for y in th:
		for x in tw:
			var id := group[y * tw + x]
			if id == 0 or thick[id] == 0:
				continue
			cells[id] = cells.get(id, 0) + 1
			from[id] = (from.get(id, Vector2i(tw, th)) as Vector2i).min(Vector2i(x, y))
			to[id] = (to.get(id, Vector2i.ZERO) as Vector2i).max(Vector2i(x + 1, y + 1))
	for id: int in cells:
		if cells[id] * 25 < tw * th:
			continue
		var a: Vector2i = from[id]
		var b: Vector2i = to[id]
		var whole := Rect2i(a, b - a)
		while a.y < b.y and _of(group, id, tw, Rect2i(a.x, a.y, b.x - a.x, 1)) < 0.8:
			a.y += 1
		while a.y < b.y and _of(group, id, tw, Rect2i(a.x, b.y - 1, b.x - a.x, 1)) < 0.8:
			b.y -= 1
		while a.x < b.x and _of(group, id, tw, Rect2i(a.x, a.y, 1, b.y - a.y)) < 0.8:
			a.x += 1
		while a.x < b.x and _of(group, id, tw, Rect2i(b.x - 1, a.y, 1, b.y - a.y)) < 0.8:
			b.x -= 1
		var r := Rect2i(a, b - a)
		if r == whole or r.get_area() * 10 < cells[id] * 9 or _of(group, id, tw, r) < 0.97:
			continue
		for y in range(whole.position.y, whole.end.y):
			for x in range(whole.position.x, whole.end.x):
				if group[y * tw + x] != id or out[y * tw + x] != 0 or r.has_point(Vector2i(x, y)):
					continue
				# Only small ones: words, not parts of the thing
				var some := PackedInt32Array([y * tw + x])
				out[some[0]] = 4
				var at := 0
				while at < some.size():
					var c := Vector2i(some[at] % tw, some[at] / tw)
					at += 1
					for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
						var to_ := c + d
						if whole.has_point(to_) and not r.has_point(to_) and group[to_.y * tw + to_.x] == id and out[to_.y * tw + to_.x] == 0:
							out[to_.y * tw + to_.x] = 4
							some.append(to_.y * tw + to_.x)
				if some.size() * 170 < tw * th:
					for i in some:
						out[i] = 3
		for y in range(whole.position.y, whole.end.y):
			for x in range(whole.position.x, whole.end.x):
				if out[y * tw + x] == 4:
					out[y * tw + x] = 0


static func _of(group: PackedInt32Array, id: int, w: int, r: Rect2i) -> float:
	var n := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			n += 1 if group[y * w + x] == id else 0
	return n / float(maxi(1, r.get_area()))


# Black words and lines that touch a photo don't belong to it: 3
static func _let_go(out: PackedByteArray, far: PackedInt32Array, level: PackedByteArray, w: int, at: Rect2i) -> void:
	const THIN := 2
	var tw := at.size.x
	var th := at.size.y
	# What is left when everything thin is taken away: within THIN + 1 of something that isn't
	var solid := PackedByteArray()
	solid.resize(tw * th)
	for y in th:
		var last := -100
		for x in tw + THIN:
			if x < tw and far[y * tw + x] > THIN:
				last = x
			if x >= THIN and last >= x - THIN * 2:
				solid[y * tw + x - THIN] = 1
	var near := PackedByteArray()
	near.resize(tw * th)
	for x in tw:
		var last := -100
		for y in th + THIN:
			if y < th and solid[y * tw + x] == 1:
				last = y
			if y >= THIN and last >= y - THIN * 2:
				near[(y - THIN) * tw + x] = 1
	var todo := PackedInt32Array()
	for start in tw * th:
		if out[start] != 0 or near[start] != 0:
			continue
		var group := PackedInt32Array()
		var black := 0
		var strong := 0
		todo.append(start)
		near[start] = 2
		while not todo.is_empty():
			var i := todo[-1]
			todo.remove_at(todo.size() - 1)
			group.append(i)
			var x := i % tw
			var y := i / tw
			var l := level[(at.position.y + y) * w + at.position.x + x]
			strong += 1 if l < 2 else 0
			black += 1 if l > 1 and l < 110 else 0
			for dy in range(-1 if y > 0 else 0, 2 if y < th - 1 else 1):
				for dx in range(-1 if x > 0 else 0, 2 if x < tw - 1 else 1):
					var k := i + dy * tw + dx
					if out[k] == 0 and near[k] == 0:
						near[k] = 2
						todo.append(k)
		if black * 4 > group.size() and strong * 5 < group.size():
			for i in group:
				out[i] = 3


# How far each cell is from the white: in steps to all eight sides
static func _how_far(out: PackedByteArray, tw: int, th: int) -> PackedInt32Array:
	var far := PackedInt32Array()
	far.resize(tw * th)
	for y in th:
		for x in tw:
			var i := y * tw + x
			if out[i] > 0:
				continue
			var d := 0
			if x > 0 and y > 0:
				d = mini(far[i - 1], mini(far[i - tw], far[i - tw - 1]))
				if x < tw - 1:
					d = mini(d, far[i - tw + 1])
			far[i] = d + 1
	for y in range(th - 1, -1, -1):
		for x in range(tw - 1, -1, -1):
			var i := y * tw + x
			if out[i] > 0:
				continue
			var d := 0
			if x < tw - 1 and y < th - 1:
				d = mini(far[i + 1], mini(far[i + tw], far[i + tw + 1]))
				if x > 0:
					d = mini(d, far[i + tw - 1])
			far[i] = mini(far[i], d + 1)
	return far


# White strips along a photo, across all of it and with a straight edge: they are paper
static func _strips(cells: PackedByteArray, w: int, at: Rect2i, marks: PackedByteArray) -> void:
	var r := at
	for side in 4:
		var long := r.size.x if side < 2 else r.size.y
		var deep := r.size.y if side < 2 else r.size.x
		var shares := PackedFloat32Array()
		for k in mini(deep, maxi(4, deep / 3)):
			var white := 0
			for i in long:
				var p := Vector2i(r.position.x + i, r.position.y + k if side == 0 else r.end.y - 1 - k) if side < 2 else Vector2i(r.position.x + k if side == 2 else r.end.x - 1 - k, r.position.y + i)
				white += 1 if cells[p.y * w + p.x] == WHITE else 0
			shares.append(white / float(maxi(1, long)))
		var n := 0
		while n < shares.size() and shares[n] > 0.7:
			n += 1
		if n == 0 or n + 1 >= shares.size() or shares[0] < 0.9 and shares[n - 1] < 0.9 or shares[n + 1] > 0.15:
			continue
		var cut := Rect2i(r.position, Vector2i(r.size.x, n)) if side == 0 else Rect2i(Vector2i(r.position.x, r.end.y - n), Vector2i(r.size.x, n)) if side == 1 else Rect2i(r.position, Vector2i(n, r.size.y)) if side == 2 else Rect2i(Vector2i(r.end.x - n, r.position.y), Vector2i(n, r.size.y))
		for y in range(cut.position.y, cut.end.y):
			for x in range(cut.position.x, cut.end.x):
				marks[y * w + x] = PAGE


static func _keep(marks: PackedByteArray, w: int, at: Rect2i) -> void:
	for y in range(at.position.y, at.end.y):
		for x in range(at.position.x, at.end.x):
			marks[y * w + x] = PHOTO


# Whether much of the line between the white and the things runs where nothing is to be seen: in bright photos and drawings
# without an outline. One would see the cut.
static func _is_cut_seen(out: PackedByteArray, far: PackedInt32Array, level: PackedByteArray, w: int, at: Rect2i) -> bool:
	var tw := at.size.x
	var th := at.size.y
	var all := 0
	var weak := 0
	var fades := 0
	for y in range(2, th - 2):
		for x in range(2, tw - 2):
			var i := y * tw + x
			if out[i] == 0:
				continue
			fades += 1 if out[i] == 2 else 0
			var here := maxi(level[(at.position.y + y) * w + at.position.x + x], 1)
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				# Thin lines don't count.
				if out[i + d.y * tw + d.x] == 0 and far[i + (d.y * tw + d.x) * 2] > 1:
					var there := level[(at.position.y + y + d.y * 2) * w + at.position.x + x + d.x * 2]
					all += 1
					weak += 1 if there > 1 and here - there < 45 else 0
	if fades * 7 > tw * th and all > sqrt(tw * th) * 2.5:
		return true          # a long way through soft light: people in a bright room
	return weak * 6 > all and weak > sqrt(tw * th) * 0.7


static func _at_edge(x: int, y: int, w: int, h: int) -> bool:
	return x == 0 or y == 0 or x == w - 1 or y == h - 1


static func _by_white(out: PackedByteArray, i: int, x: int, y: int, w: int, h: int) -> bool:
	return x > 0 and out[i - 1] > 0 or x < w - 1 and out[i + 1] > 0 or y > 0 and out[i - w] > 0 or y < h - 1 and out[i + w] > 0


# The parts of a figure, cut along its white gaps, the largest first
static func _pieces(cells: PackedByteArray, w: int, h: int) -> Array[Rect2i]:
	const NEAR := 2
	var full := PackedByteArray()
	full.resize(w * h)
	# Across, then down: whatever is near something that isn't white
	for y in h:
		var last := -100
		for x in w + NEAR:
			if x < w and cells[y * w + x] != WHITE:
				last = x
			if x >= NEAR and last >= x - NEAR * 2:
				full[y * w + x - NEAR] = 1
	var wide := PackedByteArray()
	wide.resize(w * h)
	for x in w:
		var last := -100
		for y in h + NEAR:
			if y < h and full[y * w + x] == 1:
				last = y
			if y >= NEAR and last >= y - NEAR * 2:
				wide[(y - NEAR) * w + x] = 1
	var out: Array[Rect2i] = []
	var todo := PackedInt32Array()
	for start in w * h:
		if wide[start] != 1:
			continue
		var a := Vector2i(w, h)
		var b := Vector2i.ZERO
		todo.append(start)
		wide[start] = 2
		while not todo.is_empty():
			var i := todo[-1]
			todo.remove_at(todo.size() - 1)
			var x := i % w
			var y := i / w
			a = Vector2i(mini(a.x, x), mini(a.y, y))
			b = Vector2i(maxi(b.x, x), maxi(b.y, y))
			if x > 0 and wide[i - 1] == 1:
				wide[i - 1] = 2
				todo.append(i - 1)
			if x < w - 1 and wide[i + 1] == 1:
				wide[i + 1] = 2
				todo.append(i + 1)
			if y > 0 and wide[i - w] == 1:
				wide[i - w] = 2
				todo.append(i - w)
			if y < h - 1 and wide[i + w] == 1:
				wide[i + w] = 2
				todo.append(i + w)
		out.append(Rect2i(a, b - a + Vector2i.ONE))
		if out.size() > 400:
			return []
	var go := true
	while go:
		go = false
		for i in out.size():
			for k in range(out.size() - 1, i, -1):
				if out[i].intersects(out[k]):
					out[i] = out[i].merge(out[k])
					out.remove_at(k)
					go = true
	out.sort_custom(func(p: Rect2i, q: Rect2i) -> bool: return p.get_area() > q.get_area())
	return out

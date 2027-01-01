extends RefCounted
## Finds the areas of a page that need their own treatment on a dark page: dark boxes with light text (they stay),
## boxes of a strong light color with text on them, smooth changes of color, and photos that a PDF hides from us.
## Works on a small picture of the page, for worker threads.
##
## The page is cut into cells. Cells of one color that hang together are an area. What an area is, is told by what
## is on it: words, thin light or dark things, or only the white of the page (then it is a letter or a frame).
## Areas of the same color are treated the same all over the page, so that a legend still fits its chart.

const PdfLook := preload("res://pdf_look.gd")
const PdfText := preload("res://pdf_text.gd")

const DARK := 1
const LIGHT := 2
const FADING := 3        # its color changes from one end to the other


# known: what pdf_parts.gd says about the page, or null. Returns [[Rect2, Color]], see kept() in pdf_look.gd
static func find(img: Image, path: String, page: int, known: Variant) -> Array:
	var s := Vector2(img.get_size())
	var w := clampi(int(150.0 * sqrt(s.x / s.y)), 60, 260)
	var h := clampi(int(w * s.y / s.x), 20, 400)
	var small := img.get_region(Rect2i(Vector2i.ZERO, img.get_size()))
	small.convert(Image.FORMAT_RGB8)
	small.resize(w * 2, h * 2, Image.INTERPOLATE_BILINEAR if s.x < w * 5 else Image.INTERPOLATE_TRILINEAR)
	var d := small.get_data()
	var sheet := false               # a photo of paper: its own photos are known by now
	for k: Array in (known["clean"] if known is Dictionary and known.has("clean") else []):
		if k[1] == PdfLook.LIT:
			_even_light(d, w * 2, h * 2, k)
			sheet = sheet or (k[0] as Rect2).get_area() > 0.5
	var line := w * 12               # bytes from one row of cells to the next
	var down := w * 6
	var even := PackedByteArray()    # 1: one color that isn't the paper
	even.resize(w * h)
	var dense := PackedByteArray()   # 1: nothing of the paper in it
	dense.resize(w * h)
	var busy := 0
	var some := 0
	for y in h:
		var i := y * line
		var at := y * w
		for x in w:
			var a := d[i]
			var b := d[i + 1]
			var c := d[i + 2]
			var a2 := d[i + down + 3]
			var b2 := d[i + down + 4]
			var c2 := d[i + down + 5]
			# White and light gray, the usual case
			if a > 232 and b > 232 and c > 232 and a2 > 232 and b2 > 232 and c2 > 232:
				i += 6
				at += 1
				continue
			if not ((a > 232 and b > 232 and c > 232) or (a2 > 232 and b2 > 232 and c2 > 232)):
				var a3 := d[i + 3]
				var b3 := d[i + 4]
				var c3 := d[i + 5]
				var a4 := d[i + down]
				var b4 := d[i + down + 1]
				var c4 := d[i + down + 2]
				dense[at] = 1
				busy += 1
				if absi(a - a2) < 13 and absi(b - b2) < 13 and absi(c - c2) < 13 and absi(a - a3) < 13 and absi(b - b3) < 13 and absi(c - c3) < 13 and absi(a - a4) < 13 and absi(b - b4) < 13 and absi(c - c4) < 13:
					even[at] = 1
					some += 1
			i += 6
			at += 1
	if busy < 4:
		return []
	# A highlighted line or the head of a table is not much higher than its words. All there is of its color is a thin strip above or below.
	var low := PackedByteArray()     # 1: the color of the cell is the one of its lower half
	low.resize(w * h)
	for k in range(1, w * h - 2):
		if dense[k] == 0 or even[k] == 1 or dense[k + 1] == 0 or dense[k - 1] == 0:
			continue
		var i := (k / w) * line + (k % w) * 6
		var best := 256
		for half in 2:
			var a := d[i]
			var b := d[i + 1]
			var c := d[i + 2]
			var hi := maxi(a, maxi(b, c))
			var l := (a * 54 + b * 183 + c * 19) >> 8
			if l < best and (l < 105 or hi - mini(a, mini(b, c)) >= 60):
				var same := true
				for e: int in [i - 6, i - 3, i + 3, i + 6, i + 9]:
					if absi(d[e] - a) + absi(d[e + 1] - b) + absi(d[e + 2] - c) > 24:
						same = false
						break
				if same:
					best = l
					low[k] = half
			i += down
		if best < 256:
			even[k] = 1
			some += 1
	var out: Array = []
	var taken := PackedByteArray()   # cells that an area accounts for
	taken.resize(w * h)
	var words: Array[Rect2] = []
	for t: Array in (PdfText.words(path, page) if path != "" else []):
		var r: Rect2 = t[1]
		words.append(Rect2(r.position * Vector2(w, h), r.size * Vector2(w, h)))
	var cover: Image = known["there"] if known is Dictionary and known.get("there") != null else null
	if cover != null:
		var at: Rect2 = known["at"]
		var g := Vector2(cover.get_size())
		var from := Vector2i((at.position * Vector2(w, h)).floor()).clamp(Vector2i.ZERO, Vector2i(w - 1, h - 1))
		var to := Vector2i((at.end * Vector2(w, h)).ceil()).clamp(Vector2i.ZERO, Vector2i(w, h))
		for y in range(from.y, to.y):
			for x in range(from.x, to.x):
				var p := ((Vector2(x + 0.5, y + 0.5) / Vector2(w, h) - at.position) / at.size * g).clamp(Vector2.ZERO, g - Vector2.ONE)
				if cover.get_pixelv(Vector2i(p)).r > 0.5:
					dense[y * w + x] = 0
					even[y * w + x] = 0
	if some > 15 and not sheet:
		out.append_array(_figures(img, d, even, dense, taken, w, h, words))
	if some > 3:
		var areas := _areas(d, even, low, w, h, taken, 130 if sheet else 70)
		if not areas.is_empty():
			_name(img, areas, d, even, w, h, words)
			# What lies on something comes after it.
			areas.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p["n"] > q["n"])
			for a: Dictionary in areas:
				match int(a.get("as", 0)):
					DARK:
						var c: Vector3i = a["color"]
						var edge := Color(8, float((c.x >> 3) * 32 + (c.y >> 3)), float(c.z >> 3), 1)
						if not _exact(a, img, w, h, edge, out):
							_rects(a, w, h, PdfLook.PANEL, edge, out)
					LIGHT:
						_rects(a, w, h, PdfLook.BOX, PdfLook.BOX, out)
				if out.size() > 700:
					break
	if not words.is_empty():
		_highlights(img, words, Vector2(w, h), out)
	if not sheet:
		out.append_array(_hidden_photos(img, d, dense, taken, w, h, words))
	return out


# Words with a light color all around them. Highlighted lines are often so thin that nothing of their color fills a cell.
static func _highlights(img: Image, words: Array[Rect2], grid: Vector2, out: Array) -> void:
	var s := Vector2(img.get_size())
	var last := s - Vector2.ONE
	var done := out.filter(func(k: Array) -> bool: return k[1] == PdfLook.KEEP)
	var found := 0
	for b in words:
		var r := Rect2(b.position / grid * s, b.size / grid * s)
		var e := r.size.y
		if e < 4.0:
			continue
		var mid := r.get_center().y
		var out_x := maxf(1.0, e * 0.12)
		var seen: Array[Color] = []
		for q: Vector2 in [Vector2(r.position.x - out_x, mid), Vector2(r.end.x + out_x, mid), r.position + Vector2(-out_x, 1), Vector2(r.end.x + out_x, r.position.y + 1.0), Vector2(r.position.x - out_x, r.end.y - 1.0), r.end - Vector2(-out_x, 1)]:
			seen.append(img.get_pixelv(Vector2i(q.clamp(Vector2.ZERO, last))))
		var first := Color.BLACK
		var same := 0
		for one in seen.slice(0, 4):
			if maxf(one.r, maxf(one.g, one.b)) - minf(one.r, minf(one.g, one.b)) < 0.23 or one.get_luminance() < 0.5:
				continue
			var n := 0
			for o in seen:
				n += 1 if _near(o, one) else 0
			if n > same:
				same = n
				first = one
		if same < 3:
			continue
		var c := b.get_center() / grid
		var known := false
		for k: Array in done:
			if (k[0] as Rect2).has_point(c):
				known = true
				break
		if known:
			continue
		# As far as the color goes, a few letters more or less don't matter.
		var up := r.position.y
		var down := r.end.y
		for x: float in [r.position.x - maxf(1.0, e * 0.12), r.end.x + maxf(1.0, e * 0.12), r.get_center().x]:
			var y := r.position.y
			while y > r.position.y - e * 1.2 and y >= 0.0 and _near(img.get_pixelv(Vector2i(Vector2(x, y).clamp(Vector2.ZERO, last))), first):
				y -= 1.0
			up = minf(up, y)
			y = r.end.y
			while y < r.end.y + e * 1.2 and y <= last.y and _near(img.get_pixelv(Vector2i(Vector2(x, y).clamp(Vector2.ZERO, last))), first):
				y += 1.0
			down = maxf(down, y)
		if up < r.position.y - e or down > r.end.y + e:
			continue                 # not a line but a box or a shape
		var ends := [r.position.x, r.end.x]
		for side in 2:
			var step := -1.0 if side == 0 else 1.0
			var x: float = ends[side]
			var miss := 0.0
			while miss < e * 0.5 and absf(x - ends[side]) < e * 6.0 and x >= 0.0 and x <= last.x:
				miss += 1.0
				if _near(img.get_pixelv(Vector2i(Vector2(x, r.position.y + 1.0).clamp(Vector2.ZERO, last))), first) or _near(img.get_pixelv(Vector2i(Vector2(x, mid).clamp(Vector2.ZERO, last))), first):
					miss = 0.0
				x += step
			ends[side] = x - step * miss
		var left: float = ends[0]
		var right: float = ends[1]
		out.append([Rect2(Vector2(left, up + 0.5) / s, Vector2(right - left, down - up - 0.5) / s).intersection(Rect2(0, 0, 1, 1)), PdfLook.BOX])
		found += 1
		if found > 400:
			return


static func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.3


static func _even_light(d: PackedByteArray, w: int, h: int, k: Array) -> void:
	var r: Rect2 = k[0]
	var c: int = k[2]
	var gains: PackedColorArray = k[3]
	var from := Vector2i((r.position * Vector2(w, h)).round())
	var to := Vector2i((r.end * Vector2(w, h)).round()).min(Vector2i(w, h))
	for y in range(maxi(0, from.y), to.y, 4):
		for x in range(maxi(0, from.x), to.x, 4):
			var q := ((Vector2(x + 2.0, y + 2.0) / Vector2(w, h) - r.position) / r.size * c).clamp(Vector2.ZERO, Vector2(c, c))
			var g := gains[int(q.y + 0.5) * (c + 1) + int(q.x + 0.5)]
			var a := int(g.r * 256.0)
			var b := int(g.g * 256.0)
			var e := int(g.b * 256.0)
			for v in range(y, mini(to.y, y + 4)):
				var i := (v * w + x) * 3
				for u in mini(4, to.x - x):
					d[i] = mini(255, d[i] * a >> 8)
					d[i + 1] = mini(255, d[i + 1] * b >> 8)
					d[i + 2] = mini(255, d[i + 2] * e >> 8)
					i += 3


# Heat maps, surfaces, pies and other figures with many colors next to each other. Their colors mean something, so they
# stay, together with the bar that explains them.
static func _figures(img: Image, d: PackedByteArray, even: PackedByteArray, dense: PackedByteArray, taken: PackedByteArray, w: int, h: int, words: Array[Rect2]) -> Array:
	var out: Array = []
	var line := w * 6
	var bars: Array = []
	var there := dense.duplicate()
	var next := there.find(1)
	while next != -1:
		var start := next
		next = there.find(1, start + 1)
		if there[start] != 1:
			continue
		var group := PackedInt32Array()
		var todo := PackedInt32Array([start])
		there[start] = 2
		var from := Vector2i(w, h)
		var to := Vector2i.ZERO
		var bins := {}
		var exact := {}
		var flat := 0
		var strong := 0
		var pale := 0
		var ends := 0
		var fades := 0
		while not todo.is_empty():
			var k := todo[-1]
			todo.resize(todo.size() - 1)
			var y := k / w
			var x := k - y * w
			var i := y * 2 * line + x * 6
			var a := d[i]
			var b := d[i + 1]
			var c := d[i + 2]
			var hi := maxi(a, maxi(b, c))
			var spread := hi - mini(a, mini(b, c))
			if spread < 25 and hi > 205:
				there[k] = 4       # as good as paper
				continue
			group.append(k)
			from.x = mini(from.x, x)
			from.y = mini(from.y, y)
			to.x = maxi(to.x, x)
			to.y = maxi(to.y, y)
			there[k] = 3
			for n: int in [k + 1 if x < w - 1 else k, k - 1 if x > 0 else k, k + w if y < h - 1 else k, k - w if y > 0 else k]:
				if there[n] == 1:
					there[n] = 2
					todo.append(n)
				if there[n] == 0:
					ends += 1
				elif there[n] == 4:
					fades += 1
		if group.size() < 30:
			continue
		var top := 0
		var hues := PackedInt32Array()
		hues.resize(12)
		# The outermost cells are mixed with what is around.
		var inner := 0
		for k in group:
			if k < w or k >= w * h - w or there[k - 1] < 3 or there[k + 1] < 3 or there[k - w] < 3 or there[k + w] < 3:
				continue
			inner += 1
			var i := (k / w) * 2 * line + (k % w) * 6
			var a := d[i]
			var b := d[i + 1]
			var c := d[i + 2]
			flat += even[k]
			var spread := maxi(a, maxi(b, c)) - mini(a, mini(b, c))
			strong += 1 if spread > 50 else 0
			pale += 1 if spread < 75 and (a * 54 + b * 183 + c * 19) >> 8 > 215 else 0
			var bin := (a >> 5) * 64 + (b >> 5) * 8 + (c >> 5)
			bins[bin] = int(bins.get(bin, 0)) + 1
			var near := (a >> 2) << 12 | (b >> 2) << 6 | (c >> 2)
			exact[near] = int(exact.get(near, 0)) + 1
			top = maxi(top, bins[bin])
			if spread > 50:
				hues[mini(11, int(Color8(a, b, c).h * 12.0))] += 1
		var colored := strong > inner * 0.35
		var text := 0.0
		var there_ := Rect2(from, to - from + Vector2i.ONE)
		for b in words:
			text += b.intersection(there_).get_area()
		if text == 0.0 and _is_bar(d, from, to, w) and to.x - from.x < w * 0.7:
			bars.append([from, to])
			continue
		if inner < 8 or pale > inner * 0.4 or fades > (ends + fades) * 0.42 or flat < inner * (0.0 if strong > inner * 0.8 and bins.size() > 24 else 0.1 if colored else 0.4):
			continue
		if flat > inner * 0.8 and _patches(exact, inner):
			continue        # boxes of one color each, side by side. Their words have to turn with them
		var many := 0
		var fine := 0
		for n: int in bins.values():
			many += 1 if n > maxf(1.0, inner * 0.02) else 0
			fine += 1 if n > inner * 0.006 else 0
		if colored and fine > 11:
			many = 9
		if colored:
			# Text on a colored ground has shades of one color, a figure has several.
			var kinds := 0
			for n in hues:
				kinds += 1 if n > maxf(1.0, inner * 0.02) else 0
			if kinds < 3 and fine < 12 and (top > inner * 0.45 or flat < inner * 0.6):
				continue
		if many < (5 if colored else 7):
			continue
		var size := to - from + Vector2i.ONE
		if mini(size.x, size.y) < 4 or (size.x > w * 0.95 and size.y < h * 0.2) or text > there_.get_area() * 0.12:
			continue
		var mask := PackedByteArray()
		mask.resize(size.x * size.y)
		for k in group:
			mask[(k / w - from.y) * size.x + k % w - from.x] = 1
		var full := _filled(mask, size)
		if full.count(1) < full.size() * 0.35 or _mostly_white(img, group, w, h):
			continue
		for y in size.y:
			for x in size.x:
				if full[y * size.x + x] == 1:
					var k := (y + from.y) * w + x + from.x
					even[k] = 0
					taken[k] = 1
		if full.count(1) < full.size() * 0.93 or not _framed(img, from, size, w, h, out):
			_rects({"full": full, "at": from, "size": size}, w, h, PdfLook.CUT, PdfLook.CUT, out)
	if not out.is_empty():
		for b: Array in bars:
			var size: Vector2i = b[1] - b[0] + Vector2i.ONE
			for y in range(b[0].y, b[1].y + 1):
				for x in range(b[0].x, b[1].x + 1):
					even[y * w + x] = 0
					taken[y * w + x] = 1
			_framed(img, b[0], size, w, h, out)
	return out


# Are a few exact colors nearly all there is? A photo or a smooth change of color has a little of very many.
static func _patches(exact: Dictionary, inner: int) -> bool:
	var counts: Array = exact.values()
	counts.sort()
	var sum := 0
	for i in mini(24, counts.size()):
		sum += int(counts[-1 - i])
	return sum > inner * 0.9


# A figure that fills a rectangle. Looks for its edges from the inside.
static func _framed(img: Image, at: Vector2i, size: Vector2i, w: int, h: int, out: Array) -> bool:
	var s := Vector2(img.get_size())
	var cell := s / Vector2(w, h)
	var from := Vector2(at) * cell
	var to := Vector2(at + size) * cell
	var mid := (from + to) * 0.5
	var ends := [from.x, from.y, to.x, to.y]
	for side in 4:
		var got := PackedFloat32Array()
		var across := side % 2 == 1
		var sign_ := -1 if side < 2 else 1
		for q in 15:
			var along := lerpf(from.x, to.x, (q + 1) / 16.0) if across else lerpf(from.y, to.y, (q + 1) / 16.0)
			var p: float = ends[side] - sign_ * minf((cell.y if across else cell.x) * 2.0, (to.y - mid.y if across else to.x - mid.x))
			for step in 24:
				var v := img.get_pixel(clampi(int(along if across else p), 0, int(s.x) - 1), clampi(int(p if across else along), 0, int(s.y) - 1))
				if minf(v.r, minf(v.g, v.b)) > 0.93:
					break
				p += sign_
			got.append(floorf(p) + (1.0 if sign_ < 0 else 0.0))
		got.sort()
		ends[side] = got[7]
	if ends[2] - ends[0] < 5.0 or ends[3] - ends[1] < 5.0:
		return false
	var box := Rect2(ends[0], ends[1], ends[2] - ends[0], ends[3] - ends[1]).grow(-1.0).intersection(Rect2(Vector2.ZERO, s))
	if box.size.x < 3.0 or box.size.y < 3.0:
		return false
	out.append([Rect2(box.position / s, box.size / s), PdfLook.KEEP])
	return true


# Lines close to each other look like a gray area from afar. Up close there is white between them.
static func _mostly_white(img: Image, cells: PackedInt32Array, w: int, h: int) -> bool:
	var s := Vector2(img.get_size())
	var white := 0
	for i in 400:
		var k := cells[i * cells.size() / 400]
		var p := Vector2(k % w + fposmod(i * 0.37, 1.0), k / w + fposmod(i * 0.61, 1.0)) / Vector2(w, h) * s
		var c := img.get_pixel(clampi(int(p.x), 0, int(s.x) - 1), clampi(int(p.y), 0, int(s.y) - 1))
		white += 1 if minf(c.r, minf(c.g, c.b)) > 0.95 else 0
	return white > 100


# A long thin strip whose color changes along the way: it explains the colors of a figure.
static func _is_bar(d: PackedByteArray, from: Vector2i, to: Vector2i, w: int) -> bool:
	var size := to - from + Vector2i.ONE
	var long := maxi(size.x, size.y)
	var thin := mini(size.x, size.y)
	if thin > 7 or long < thin * 4 or long < 12:
		return false
	var bins := {}
	for q in long * 2:
		var x := from.x * 2 + (q if size.x == long else size.x)
		var y := from.y * 2 + (q if size.y == long else size.y)
		var i := (y * w * 2 + x) * 3
		bins[(d[i] >> 5) * 64 + (d[i + 1] >> 5) * 8 + (d[i + 2] >> 5)] = true
	return bins.size() >= 6


# Everything that can't be reached from outside belongs to it.
static func _filled(mask: PackedByteArray, size: Vector2i) -> PackedByteArray:
	var fx := size.x + 2
	var free := PackedByteArray()
	free.resize(fx * (size.y + 2))
	for y in size.y:
		for x in size.x:
			free[(y + 1) * fx + x + 1] = mask[y * size.x + x]
	var next := PackedInt32Array([0])
	free[0] = 2
	while not next.is_empty():
		var k := next[-1]
		next.resize(next.size() - 1)
		var x := k % fx
		for n: int in [k + 1 if x < fx - 1 else 0, k - 1 if x > 0 else 0, k + fx if k + fx < free.size() else 0, k - fx if k >= fx else 0]:
			if free[n] == 0:
				free[n] = 2
				next.append(n)
	var full := PackedByteArray()
	full.resize(size.x * size.y)
	for y in size.y:
		for x in size.x:
			if free[(y + 1) * fx + x + 1] != 2:
				full[y * size.x + x] = 1
	return full


# Cells of one color that hang together. Cells with only some of the color in them, at the edge or with text on them,
# belong to it as well and lead on to the next ones.
static func _areas(d: PackedByteArray, even: PackedByteArray, low: PackedByteArray, w: int, h: int, taken: PackedByteArray, ramp: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var line := w * 6
	var mark := PackedInt32Array()     # the last area that looked at a cell
	mark.resize(w * h)
	var from := PackedInt32Array()     # the cell whose color led there
	from.resize(w * h)
	var no := 0
	var next := even.find(1)
	while next != -1:
		var start := next
		next = even.find(1, start + 1)
		if taken[start] == 1:
			continue
		no += 1
		var cells := PackedInt32Array([start])
		mark[start] = no
		from[start] = start
		taken[start] = 1
		var at := 0
		var many := 0
		var least := Vector3i(255, 255, 255)
		var most := Vector3i.ZERO
		var sum := Vector3i.ZERO
		while at < cells.size():
			var k := cells[at]
			at += 1
			var y := k / w
			var x := k - y * w
			var j := from[k]
			var plain := even[k] == 1
			j = ((j / w) * 2 + low[j]) * line + (j % w) * 6
			var a := d[j]
			var b := d[j + 1]
			var c := d[j + 2]
			if plain:
				var here := Vector3i(a, b, c)
				least = least.min(here)
				most = most.max(here)
				sum += here
				many += 1
			for step in 4:
				var n := k
				match step:
					0: n = k + 1 if x < w - 1 else -1
					1: n = k - 1 if x > 0 else -1
					2: n = k + w
					3: n = k - w
				if n < 0 or n >= w * h or mark[n] == no:
					continue
				var i := (n / w) * 2 * line + (n % w) * 6
				if even[n] == 1:
					i += low[n] * line
					if taken[n] == 0 and absi(d[i] - a) + absi(d[i + 1] - b) + absi(d[i + 2] - c) < 44:
						mark[n] = no
						from[n] = n
						taken[n] = 1
						cells.append(n)
				else:
					for s: int in [i, i + 3, i + line, i + line + 3]:
						if absi(d[s] - a) + absi(d[s + 1] - b) + absi(d[s + 2] - c) < 36:
							mark[n] = no
							from[n] = from[k]
							cells.append(n)
							break
		var color := sum / many
		var spread := maxi(color.x, maxi(color.y, color.z)) - mini(color.x, mini(color.y, color.z))
		var lum := (color.x * 54 + color.y * 183 + color.z * 19) >> 8
		var range_ := most - least
		var fades := maxi(range_.x, maxi(range_.y, range_.z))
		var kind := 0
		if fades > ramp:
			kind = FADING
		elif lum < 105 or (lum < 140 and spread > 90):
			kind = DARK
		elif spread >= 60:
			kind = LIGHT
		if kind == 0 or many < 2 and kind != LIGHT:
			continue
		out.append({"cells": cells, "many": many, "color": color, "lum": lum, "kind": kind, "fades": fades, "white": mini(most.x, mini(most.y, most.z)) > 200})
		if out.size() > 400:
			break
	return out


# Says for each area what it is ("as"), and fills its gaps ("full")
static func _name(img: Image, areas: Array[Dictionary], d: PackedByteArray, even: PackedByteArray, w: int, h: int, words: Array[Rect2]) -> void:
	var groups: Array[Dictionary] = []    # areas of one color
	var line := w * 6
	for a in areas:
		var kind: int = a["kind"]
		var cells: PackedInt32Array = a["cells"]
		var c: Vector3i = a["color"]
		var many: int = a["many"]
		var from := Vector2i(w, h)
		var to := Vector2i.ZERO
		for k in cells:
			var x := k % w
			var y := k / w
			from.x = mini(from.x, x)
			from.y = mini(from.y, y)
			to.x = maxi(to.x, x)
			to.y = maxi(to.y, y)
		var size := to - from + Vector2i.ONE
		var all := Rect2(from, size)
		var mask := PackedByteArray()
		mask.resize(size.x * size.y)
		for k in cells:
			mask[(k / w - from.y) * size.x + k % w - from.x] = 1
		# Letters are inside of their word, boxes reach beyond the words on them.
		var on_it := 0
		var in_words := 0
		var inner := PackedByteArray()
		for b in words:
			if not b.intersects(all):
				continue
			if b.get_area() < all.get_area() * 0.8 and all.grow(0.7).encloses(b):
				# The color has to be around the word, not in its letters.
				var around := 0
				var mid := b.get_center()
				for q: Vector2 in [Vector2(b.position.x - 0.6, mid.y), Vector2(b.end.x + 0.6, mid.y), Vector2(mid.x, b.position.y - 0.2), Vector2(mid.x, b.end.y + 0.2), Vector2(b.position.x - 0.6, b.position.y), Vector2(b.end.x + 0.6, b.position.y)]:
					var i := clampi(int(q.y * 2.0), 0, h * 2 - 1) * line + clampi(int(q.x * 2.0), 0, w * 2 - 1) * 3
					if absi(d[i] - c.x) + absi(d[i + 1] - c.y) + absi(d[i + 2] - c.z) < (60 if kind != FADING else 200):
						around += 1
				if around > (2 if kind == LIGHT else 3):
					on_it += 1
			if inner.is_empty():
				inner.resize(size.x * size.y)
			var q := Rect2i(Vector2i(b.position.floor()), Vector2i.ZERO)
			q.end = Vector2i(b.end.ceil())
			q = q.intersection(Rect2i(from, size))
			for y in range(q.position.y - from.y, q.end.y - from.y):
				for x in range(q.position.x - from.x, q.end.x - from.x):
					inner[y * size.x + x] = 1
		if not inner.is_empty():
			for k in cells:
				if even[k] == 1:
					in_words += inner[(k / w - from.y) * size.x + k % w - from.x]
		var full := _filled(mask, size)
		var filled := full.count(1)
		# What is on it, apart from its own edge
		var lighter := 0
		var darker := 0
		var plain := 0
		var lum: int = a["lum"]
		var gaps := PackedInt32Array()
		for y in range(1, size.y - 1):
			for x in range(1, size.x - 1):
				var m := y * size.x + x
				if full[m] == 0 or full[m - 1] == 0 or full[m + 1] == 0 or full[m - size.x] == 0 or full[m + size.x] == 0:
					continue
				var i := (y + from.y) * 2 * line + (x + from.x) * 6
				if mask[m] == 1 and even[(y + from.y) * w + x + from.x] == 1:
					continue
				var up := 0
				var low := 0
				for j: int in [i, i + 3, i + line, i + line + 3]:
					var l := (d[j] * 54 + d[j + 1] * 183 + d[j + 2] * 19) >> 8
					if l > lum + 45:
						up += 1
					elif l < lum - 45:
						low += 1
				lighter += 1 if up > 0 else 0
				darker += 1 if low > 0 else 0
				if up == 4 and absi(d[i] - d[i + line + 3]) < 13 and absi(d[i + 3] - d[i + line]) < 13 and absi(d[i] - d[i + 3]) < 13 and absi(d[i + 2] - d[i + line + 5]) < 13:
					plain += 1
					gaps.append(m)
		var solid := float(filled) / (size.x * size.y)
		var letters := in_words > many * 0.9 and (kind == DARK or darker * 4 < lighter + 1)
		a["n"] = filled
		a["words"] = on_it
		a["loose"] = letters or solid < (0.55 if on_it > 0 else 0.74)
		var what := 0
		match kind:
			DARK:
				if not a["loose"] and filled >= 9 and many > filled * 0.3:
					if on_it > 0 and lighter > 0 and plain < filled * 0.5:
						what = DARK
					elif lighter >= 3 and plain * 3 < lighter and _sides(img, from, size, c, w, h)[1]:
						what = DARK
					elif filled > w * h * 0.035 and plain < filled * 0.3:
						what = DARK
					elif size.x > w * 0.2 and lighter == 0 and (from.y < 2 or to.y > h - 3):
						what = DARK      # a strip along the edge of a slide
			LIGHT:
				if on_it > 0 or (not letters and solid > 0.3 and darker >= 2):
					what = LIGHT
			FADING:
				if a["loose"] or many < 12:
					what = 0
				elif lum < 135 and lighter > 1 and darker < lighter and not a["white"]:
					what = DARK
		a["as"] = what
		# A white field on a dark box is paper like the rest of the page.
		if plain > 8:
			a["open"] = true
			var open := PackedByteArray()
			open.resize(size.x * size.y)
			for m in gaps:
				open[m] = 1
			for m in gaps:
				if open[m - 1] == 1 and open[m + 1] == 1 and open[m - size.x] == 1 and open[m + size.x] == 1:
					for n: int in [m, m - 1, m + 1, m - size.x, m + size.x]:
						full[n] = 0
		a["full"] = full
		a["at"] = from
		a["size"] = size
		if kind == FADING:
			continue
		var mine: Dictionary = {}
		for g in groups:
			var o: Vector3i = g["color"]
			if g["kind"] == kind and absi(o.x - c.x) + absi(o.y - c.y) + absi(o.z - c.z) < 30:
				mine = g
				break
		if mine.is_empty():
			mine = {"color": c, "kind": kind, "as": 0}
			groups.append(mine)
		mine["as"] = maxi(mine["as"], what)
		a["group"] = mine
	for a in areas:
		if a.has("group") and a["as"] == 0 and (not a["loose"] or a["kind"] == LIGHT and int(a["n"]) > 2):
			a["as"] = a["group"]["as"]


# Where the edges of a box are in the picture, from the inside: [[left, top, right, bottom] or [], are they straight]
static func _sides(img: Image, at: Vector2i, size: Vector2i, c: Vector3i, w: int, h: int) -> Array:
	var s := Vector2(img.get_size())
	var cell := s / Vector2(w, h)
	var color := Color8(c.x, c.y, c.z)
	var from := Vector2(at) * cell
	var to := Vector2(at + size) * cell
	var ends := [from.x, from.y, to.x, to.y]
	var straight := true
	for side in 4:
		var got := PackedFloat32Array()
		var across := side % 2 == 1         # up and down
		var sign_ := -1 if side < 2 else 1
		for q in 9:
			var along := lerpf(from.x, to.x, (q + 1) / 10.0) if across else lerpf(from.y, to.y, (q + 1) / 10.0)
			var p: float = ends[side] - sign_ * (cell.y if across else cell.x) * 1.6
			var last := NAN
			var miss := 0
			for step in 40:
				var x := clampi(int(along if across else p), 0, int(s.x) - 1)
				var y := clampi(int(p if across else along), 0, int(s.y) - 1)
				var v := img.get_pixel(x, y)
				if absf(v.r - color.r) + absf(v.g - color.g) + absf(v.b - color.b) < 0.45:
					last = float(int(p)) + (1.0 if sign_ > 0 else 0.0)
					miss = 0
				else:
					miss += 1
				p += sign_
				if miss > 4 or p < 0.0 or p >= (s.y if across else s.x):
					break
			if not is_nan(last):
				got.append(last)
		if got.size() < 5:
			return [[], false]
		got.sort()
		var mid := got[got.size() / 2]
		var near := 0
		for v in got:
			near += 1 if absf(v - mid) < 1.6 else 0
		straight = straight and near > 6
		ends[side] = mid
	return [ends, straight]


# Most boxes are rectangles. Their edges are looked up in the picture, so that text close to them stays inside.
static func _exact(a: Dictionary, img: Image, w: int, h: int, edge: Color, out: Array) -> bool:
	var size: Vector2i = a["size"]
	var at: Vector2i = a["at"]
	var full: PackedByteArray = a["full"]
	if full.count(1) < full.size() * (0.5 if a["words"] > 0 and size.y < 7 else 0.9) or a.get("open", false):
		return false
	var s := Vector2(img.get_size())
	var cell := s / Vector2(w, h)
	var c: Vector3i = a["color"]
	var color := Color8(c.x, c.y, c.z)
	var ends: Array = _sides(img, at, size, c, w, h)[0]
	if ends.size() < 4:
		return false
	var box := Rect2(ends[0], ends[1], ends[2] - ends[0], ends[3] - ends[1])
	if box.size.x < 6.0 or box.size.y < 6.0:
		return false
	var page := Rect2(0, 0, 1, 1)
	var put := func(r: Rect2, how: Color) -> void:
		var q := Rect2(r.position / s, r.size / s).intersection(page)
		if q.has_area():
			out.append([q, how])
	var o := box.grow(1.5)
	var i := box.grow(-1.0)
	put.call(i, PdfLook.PANEL)
	put.call(Rect2(o.position, Vector2(o.size.x, i.position.y - o.position.y)), edge)
	put.call(Rect2(o.position.x, i.end.y, o.size.x, o.end.y - i.end.y), edge)
	put.call(Rect2(o.position.x, i.position.y, i.position.x - o.position.x, i.size.y), edge)
	put.call(Rect2(i.end.x, i.position.y, o.end.x - i.end.x, i.size.y), edge)
	# Round corners
	var r := minf(cell.x * 1.6, minf(i.size.x, i.size.y) * 0.3)
	for x in 2:
		for y in 2:
			var tip := Vector2(box.position.x + 1.0 if x == 0 else box.end.x - 2.0, box.position.y + 1.0 if y == 0 else box.end.y - 2.0).clamp(Vector2.ZERO, s - Vector2.ONE)
			var v := img.get_pixelv(Vector2i(tip))
			if absf(v.r - color.r) + absf(v.g - color.g) + absf(v.b - color.b) > 0.45:
				put.call(Rect2(i.position.x if x == 0 else i.end.x - r, i.position.y if y == 0 else i.end.y - r, r, r), edge)
	return true


# Turns the cells of an area into rectangles. Its edge gets another mark than the rest.
static func _rects(a: Dictionary, w: int, h: int, inside: Color, edge: Color, out: Array) -> void:
	var size: Vector2i = a["size"]
	var from: Vector2i = a["at"] - Vector2i.ONE
	var full: PackedByteArray = a["full"]
	var sx := size.x + 2
	var sy := size.y + 2
	var marks := PackedByteArray()    # 1: inside, 2: at the edge
	marks.resize(sx * sy)
	for y in sy:
		for x in sx:
			var n := 0
			for v in range(maxi(y - 2, 0), mini(y + 1, size.y)):
				for u in range(maxi(x - 2, 0), mini(x + 1, size.x)):
					n += full[v * size.x + u]
			if n > 0:
				marks[y * sx + x] = 1 if n == 9 or inside == edge else 2
	var grid := Vector2(w, h)
	var page := Rect2(0, 0, 1, 1)
	var open := {}
	for y in sy:
		var here := {}
		var x := 0
		while x < sx:
			var v := marks[y * sx + x]
			var x2 := x + 1
			while x2 < sx and marks[y * sx + x2] == v:
				x2 += 1
			if v > 0:
				var key := Vector3i(x, x2, v)
				var box: Variant = open.get(key)
				if box == null:
					box = [Rect2i(x + from.x, y + from.y, x2 - x, 1), inside if v == 1 else edge]
					out.append(box)
				else:
					box[0].size.y += 1
				here[key] = box
			x = x2
		open = here
	for box: Array in out:
		if box[0] is Rect2i:
			box[0] = Rect2(Vector2(box[0].position) / grid, Vector2(box[0].size) / grid).intersection(page)


# Photos that are not pictures of their own in the file: painted with a pattern, written into the page, or made of
# thousands of small pieces, like a map of heights in many colors
static func _hidden_photos(img: Image, d: PackedByteArray, dense: PackedByteArray, taken: PackedByteArray, w: int, h: int, words: Array[Rect2]) -> Array:
	var core := PackedByteArray()
	core.resize(w * h)
	var many := 0
	for y in range(1, h - 1):
		var k := y * w + 1
		for x in range(1, w - 1):
			if dense[k] == 1 and dense[k - 1] == 1 and dense[k + 1] == 1 and dense[k - w] == 1 and dense[k + w] == 1 and dense[k - w - 1] == 1 and dense[k + w + 1] == 1 and dense[k - w + 1] == 1 and dense[k + w - 1] == 1:
				core[k] = 1
				many += 1
			k += 1
	if many < 20:
		return []
	var out: Array = []
	var start := core.find(1)
	var tries := 0
	while start != -1 and tries < 6:
		var group := PackedInt32Array([start])
		core[start] = 2
		var i := 0
		var plain := 0
		var from := Vector2i(w, h)
		var to := Vector2i.ZERO
		while i < group.size():
			var k := group[i]
			i += 1
			plain += taken[k]
			var p := Vector2i(k % w, k / w)
			from = from.min(p)
			to = to.max(p)
			for n: int in [k + 1, k - 1, k + w, k - w]:
				if core[n] == 1:
					core[n] = 2
					group.append(n)
		start = core.find(1, start + 1)
		if group.size() < 20 or plain > group.size() * 0.75:
			continue
		var text := 0.0
		var there := Rect2(from, to - from + Vector2i.ONE)
		for b in words:
			text += b.intersection(there).get_area()
		if text > there.get_area() * 0.12:
			continue
		var r := Rect2(Vector2(from - Vector2i.ONE) / Vector2(w, h), Vector2(to - from + Vector2i(3, 3)) / Vector2(w, h)).intersection(Rect2(0, 0, 1, 1))
		var tones := {}
		var colored := 0
		var deep := 0
		var light := 0
		for j in range(0, group.size(), 3):
			var q := (group[j] / w) * w * 12 + (group[j] % w) * 6
			var hi := maxi(d[q], maxi(d[q + 1], d[q + 2]))
			colored += 1 if hi - mini(d[q], mini(d[q + 1], d[q + 2])) > 40 else 0
			deep += 1 if hi < 70 else 0
			light += 1 if hi > 190 else 0
			tones[(d[q] >> 5) * 64 + (d[q + 1] >> 5) * 8 + (d[q + 2] >> 5)] = int(tones.get((d[q] >> 5) * 64 + (d[q + 1] >> 5) * 8 + (d[q + 2] >> 5), 0)) + 1
		var seen := group.size() / 3 + 1
		var many_tones := 0
		for n: int in tones.values():
			many_tones += 1 if n > seen * 0.015 else 0
		if many_tones < 6:
			continue
		if colored * 5 < seen and (deep * 10 < seen or light * 10 < seen):
			continue           # hatching and the like
		if _mostly_white(img, group, w, h):
			continue
		tries += 1
		# A photo without white around it fills its frame.
		var gaps := 0
		var box := Rect2i(from - Vector2i.ONE, to - from + Vector2i(3, 3)).intersection(Rect2i(0, 0, w, h))
		for x in range(box.position.x, box.end.x):
			gaps += 2 - dense[box.position.y * w + x] - dense[(box.end.y - 1) * w + x]
		for y in range(box.position.y, box.end.y):
			gaps += 2 - dense[y * w + box.position.x] - dense[y * w + box.end.x - 1]
		var framed := gaps < (box.size.x + box.size.y) * 0.5
		for e: Array in PdfLook._inside_picture(img, r):
			if e[1] == PdfLook.WHOLE and not framed:
				continue
			if e[1] in [PdfLook.KEEP, PdfLook.WHOLE, PdfLook.CUT, PdfLook.SHADOW]:
				# Without a frame there is no telling where it ends exactly.
				out.append([e[0], PdfLook.CUT] if e[1] == PdfLook.KEEP else e)
	return out

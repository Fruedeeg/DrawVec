extends RefCounted
## Finds the lines of formulas in handwriting and in pictures, for math_reader.gd.

const SIDE := 1600                       # a picture larger than this is made smaller first


## Sorts strokes [bounds, points, ...] into the lines of a formula, top to bottom. The parts of a fraction stay together.
static func lines_of(ink: Array) -> Array:
	var highs := PackedFloat32Array()
	for e: Array in ink:
		var r: Rect2 = e[0]
		if maxf(r.size.x, r.size.y) > 1.0:
			highs.append(r.size.y if r.size.y > r.size.x * 0.3 else r.size.x * 0.5)
	if highs.is_empty():
		return [ink] if not ink.is_empty() else []
	highs.sort()
	var m := highs[highs.size() / 2]
	var list := ink.duplicate()
	list.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Rect2).position.y < (b[0] as Rect2).position.y)
	var out: Array = []
	var line: Array = []
	var end := -INF
	for e: Array in list:
		var r: Rect2 = e[0]
		if not line.is_empty() and r.position.y - end > m * 0.4 and not _holds(line, r, m) and not _is_bar(r, m):
			out.append(line)
			line = []
			end = -INF
		line.append(e)
		end = maxf(end, r.end.y)
	out.append(line)
	# What is small and stands just under or above a part of another line belongs to it, as the limits of a sum do.
	var i := 0
	while i < out.size() and out.size() > 1:
		var mine := _around(out[i])
		var to := -1
		for k: int in [i - 1, i + 1]:
			if k < 0 or k >= out.size():
				continue
			var near := _around(out[k])
			var gap := maxf(mine[0].position.y - near[0].end.y, near[0].position.y - mine[0].end.y)
			if gap < m * 1.1 and mine[1] < near[1] * 0.75 and mine[0].size.x < near[0].size.x * 0.4 and mine[0].position.x > near[0].position.x - m and mine[0].end.x < near[0].end.x + m * 0.5:
				to = k
			elif _is_limit(mine[0], out[k], m):
				to = k
		if to < 0:
			i += 1
			continue
		(out[mini(i, to)] as Array).append_array(out[maxi(i, to)])
		out.remove_at(maxi(i, to))
		i = maxi(0, i - 1)
	return out


# Right above or below one tall sign of the other line, as what belongs to a sum or an integral
static func _is_limit(r: Rect2, line: Array, m: float) -> bool:
	for e: Array in line:
		var b: Rect2 = e[0]
		if b.size.y < m * 1.25 or b.size.x < b.size.y * 0.3 or b.size.x > b.size.y * 2.5:
			continue
		var gap := maxf(r.position.y - b.end.y, b.position.y - r.end.y)
		var off := absf(r.get_center().x - b.get_center().x)
		if gap > -m * 0.3 and gap < m * 0.75 and off < b.size.x * 0.6 and r.size.x < b.size.x * 3.0 + m and r.size.y < b.size.y * 0.9:
			return true
	return false


# The box around a line, and how high its signs are
static func _around(line: Array) -> Array:
	var r: Rect2 = line[0][0]
	var highs := PackedFloat32Array()
	for e: Array in line:
		r = r.merge(e[0])
		highs.append(maxf((e[0] as Rect2).size.y, (e[0] as Rect2).size.x * 0.5))
	highs.sort()
	return [r, highs[highs.size() / 2]]


static func _is_bar(r: Rect2, m: float) -> bool:
	return r.size.x > m * 1.4 and r.size.y < r.size.x * 0.25


# The line ends with the bar of a fraction that this stands under.
static func _holds(line: Array, r: Rect2, m: float) -> bool:
	for e: Array in line:
		var b: Rect2 = e[0]
		if _is_bar(b, m) and r.get_center().x > b.position.x - m * 0.3 and r.get_center().x < b.end.x + m * 0.3 and r.position.y - b.end.y < m * 1.6:
			var under := false
			for o: Array in line:
				if (o[0] as Rect2).position.y > b.end.y and (o[0] as Rect2).get_center().x > b.position.x and (o[0] as Rect2).get_center().x < b.end.x:
					under = true
			if not under:
				return true
	return false


# ---------------------------------------------------------------- Words between formulas

## Short words that are never a product of letters, in the languages the iPad reads most here
const SHORT := ["is", "in", "of", "to", "on", "at", "by", "if", "we", "it", "as", "an", "or", "be", "so", "no", "the", "for", "and", "are", "has", "let", "ist", "im", "am", "zu", "da", "es", "er", "ob", "wo", "für", "und", "mit", "von", "der", "die", "das", "den", "dem",
	"des", "ein", "wir", "bei", "auf", "aus", "nur", "gilt", "sei", "et", "est", "de", "la", "le", "les", "un", "du", "ou", "où", "si", "en", "il", "par", "sur", "di", "che", "per", "con", "se"]


## Lines of handwriting in which words and formulas are mixed. words: [[word, place], ...] as the iPad read them.
## Returns a list of lines, each a list of ["text", String], ["ink", strokes] and ["gap", ""] from left to right.
static func mixed(ink: Array, words: Array) -> Array:
	var real := words.filter(func(w: Array) -> bool: return _is_word(w[0]))
	var out: Array = []
	for line: Array in lines_of(ink):
		var place := _around(line)
		var mine: Array = []                 # [from the left, "text" or "ink", word or stroke, small]
		for w: Array in real:
			var r: Rect2 = w[1]
			if line.any(func(e: Array) -> bool: return _in(r, e[0])):
				mine.append([r.position.x, "text", w[0]])
		for e: Array in line:
			if not real.any(func(w: Array) -> bool: return _in(w[1], e[0])):
				mine.append([(e[0] as Rect2).position.x, "ink", e])
		mine.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var parts: Array = []
		var end := -INF
		for k in mine.size():
			var m: Array = mine[k]
			if m[1] == "ink":
				# Two formulas side by side
				var left: float = m[0]
				if not parts.is_empty() and parts[-1][0] == "ink" and left - end > float(place[1]) * 2.2 and (parts[-1][1] as Array).size() >= 3 and mine.size() - k >= 3 and not _is_bar(m[2][0], place[1]) and not _ends_open(parts[-1][1], place[1]):
					parts.append(["gap", ""])
				end = maxf(end, (m[2][0] as Rect2).end.x)
			if not parts.is_empty() and parts[-1][0] == m[1]:
				if m[1] == "text":
					parts[-1][1] += " " + str(m[2])
				else:
					(parts[-1][1] as Array).append(m[2])
			else:
				parts.append([m[1], m[2] if m[1] == "text" else [m[2]]])
		# A dot or comma that was not read with its word
		var i := 1
		while i < parts.size():
			if parts[i][0] == "ink" and parts[i - 1][0] == "text" and (parts[i][1] as Array).all(func(e: Array) -> bool: return maxf((e[0] as Rect2).size.x, (e[0] as Rect2).size.y) < float(place[1]) * 0.3):
				if not str(parts[i - 1][1]).right(1) in [".", ",", ":", ";", "!", "?"]:
					parts[i - 1][1] += "."
				parts.remove_at(i)
				if i < parts.size():
					parts[i - 1][1] += " " + str(parts[i][1])
					parts.remove_at(i)
				continue
			i += 1
		out.append(parts)
	return out


# A line that ends with = or - goes on, however far away.
static func _ends_open(strokes: Array, m: float) -> bool:
	var last: Rect2 = strokes[-1][0]
	return last.size.y < m * 0.35 and last.size.x > last.size.y * 1.5


static func _in(word: Rect2, sign_: Rect2) -> bool:
	return word.grow(word.size.y * 0.12).has_point(sign_.get_center())


static func _is_word(w: String) -> bool:
	var t := w.lstrip("(\"'„“«").rstrip(".,:;!?)\"'“”»").to_lower()
	for i in t.length():
		if t[i].to_lower() == t[i].to_upper() and not (t[i] in ["-", "'", "’", "ß"] and i > 0 and t.length() > 4):
			return false
	return (t in SHORT or t.length() >= 4) and not t in preload("res://math_calc.gd").NAMES


# ---------------------------------------------------------------- Pictures

## The lines of formulas in a picture as [width, height, pixels] the way math_reader.gd wants them, top to bottom.
## Takes a moment, so not on the main thread.
static func in_picture(im: Image) -> Array:
	if im == null or im.is_empty():
		return []
	im = im.duplicate()
	if im.is_compressed() and im.decompress() != OK:
		return []
	im.clear_mipmaps()
	var most := maxi(im.get_width(), im.get_height())
	if most > SIDE:
		im.resize(maxi(1, im.get_width() * SIDE / most), maxi(1, im.get_height() * SIDE / most), Image.INTERPOLATE_LANCZOS)
	var w := im.get_width()
	var h := im.get_height()
	var ink := _ink(im)
	if ink.is_empty():
		return []
	var signs := _signs(ink, w, h)
	# Specks, and lines around the whole picture
	var tall := 0.0
	for e: Array in signs:
		tall = maxf(tall, minf((e[0] as Rect2).size.y, h * 0.8))
	signs = signs.filter(func(e: Array) -> bool:
		var r: Rect2 = e[0]
		return maxf(r.size.x, r.size.y) > maxf(2.0, tall * 0.03) and not (r.size.x > w * 0.97 and r.size.y > h * 0.97)
	)
	var out: Array = []
	var all := lines_of(signs)
	# A box that is drawn by hand cuts through what stands next to it.
	var whole := all.filter(func(l: Array) -> bool:
		var r: Rect2 = _around(l)[0]
		return r.position.y > 1.0 and r.end.y < h - 1.0
	)
	for line: Array in (whole if not whole.is_empty() else all):
		var got := _cut(ink, w, h, _without_number(line))
		if not got.is_empty():
			out.append(got)
	return out


# How dark each place is against the paper around it: 0 to 255, ink is high. Shadows and a dark page do not matter.
static func _ink(im: Image) -> PackedByteArray:
	if im.detect_alpha() != Image.ALPHA_NONE:
		im.convert(Image.FORMAT_RGBA8)
		var on := Image.create_empty(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8)
		on.fill(Color.WHITE)
		on.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i.ZERO)
		im = on
	im.convert(Image.FORMAT_L8)
	var w := im.get_width()
	var h := im.get_height()
	var px := im.get_data()
	var count := PackedInt32Array()
	count.resize(256)
	for i in range(0, px.size(), maxi(1, px.size() / 60000)):
		count[px[i]] += 1
	var all := 0
	for n in count:
		all += n
	var mid := _at_share(count, all * 0.5)
	# More of a page is paper than ink.
	if mid - _at_share(count, all * 0.02) < _at_share(count, all * 0.98) - mid:
		for i in px.size():
			px[i] = 255 - px[i]
	# The paper, in squares
	const B := 48
	var bw := (w + B - 1) / B
	var bh := (h + B - 1) / B
	var paper := PackedByteArray()
	for by in bh:
		for bx in bw:
			count.fill(0)
			var n := 0
			for y in range(by * B, mini(h, (by + 1) * B), 3):
				for x in range(y * w + bx * B, y * w + mini(w, (bx + 1) * B), 3):
					count[px[x]] += 1
					n += 1
			paper.append(_at_share(count, n * 0.85))
	var ground := Image.create_from_data(bw, bh, false, Image.FORMAT_L8, paper)
	ground.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var g := ground.get_data()
	count.fill(0)
	for i in px.size():
		px[i] = maxi(0, g[i] - px[i])
		count[px[i]] += 1
	# How dark the ink is: what the darkest part of it has
	var some := 0
	for v in range(30, 256):
		some += count[v]
	if some < 8:
		return PackedByteArray()
	var full := 255
	var left := some * 0.25
	while full > 40 and left > 0.0:
		left -= count[full]
		full -= 1
	var low := full * 0.12
	var k := 255.0 / (full * 0.95 - low)
	for i in px.size():
		px[i] = clampi(int((px[i] - low) * k), 0, 255)
	return px


static func _at_share(count: PackedInt32Array, share: float) -> int:
	var n := 0.0
	for v in 256:
		n += count[v]
		if n >= share:
			return v
	return 255


# What hangs together, as [[place], ...]: runs of ink in each row, joined with those they touch in the row above
static func _signs(ink: PackedByteArray, w: int, h: int) -> Array:
	var root := PackedInt32Array()
	var box: Array[Rect2i] = []
	var above := PackedInt32Array()        # from, to, which
	for y in h:
		var now := PackedInt32Array()
		var x := y * w
		var end := x + w
		var k := 0
		while x < end:
			if ink[x] < 110:
				x += 1
				continue
			var from := x - y * w
			while x < end and ink[x] >= 110:
				x += 1
			var to := x - y * w
			var me := -1
			while k < above.size() and above[k + 1] < from:
				k += 3
			var j := k
			while j < above.size() and above[j] <= to:
				var o := above[j + 2]
				while root[o] != o:
					o = root[o]
				if me < 0:
					me = o
				elif me != o:
					root[o] = me
					box[me] = box[me].merge(box[o])
				j += 3
			if me < 0:
				me = root.size()
				root.append(me)
				box.append(Rect2i(from, y, to - from, 1))
			else:
				box[me] = box[me].merge(Rect2i(from, y, to - from, 1))
			now.append(from)
			now.append(to)
			now.append(me)
		above = now
	var out: Array = []
	for i in root.size():
		if root[i] == i:
			out.append([Rect2(box[i])])
	return out


# The number of an equation stands far to the right of it.
static func _without_number(line: Array) -> Array:
	var list := line.duplicate()
	list.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Rect2).position.x < (b[0] as Rect2).position.x)
	var m: float = _around(line)[1]
	var end := -INF
	for i in list.size():
		var r: Rect2 = list[i][0]
		if i > 0 and r.position.x - end > m * 4.0 and list.size() - i <= 8 and (list[-1][0] as Rect2).end.x - r.position.x < m * 6.0 and i > list.size() - i:
			return list.slice(0, i)
		end = maxf(end, r.end.x)
	return list


static func _cut(ink: PackedByteArray, w: int, h: int, line: Array) -> Array:
	var sizes := PackedFloat32Array()
	var r: Rect2 = line[0][0]
	for e: Array in line:
		r = r.merge(e[0])
		sizes.append(maxf((e[0] as Rect2).size.x, (e[0] as Rect2).size.y))
	sizes.sort()
	while sizes.size() > 1 and sizes[0] <= maxf(3.0, sizes[-1] * 0.03):
		sizes.remove_at(0)
	var m := sizes[sizes.size() / 2]
	var n := Vector2i(r.size)
	var k := minf(28.0 / maxf(m, 1.0), minf((1280.0 - 12.0) / n.x, (256.0 - 12.0) / n.y))
	var part := Image.create_from_data(w, h, false, Image.FORMAT_L8, ink).get_region(Rect2i(r))
	part.resize(maxi(1, roundi(n.x * k)), maxi(1, roundi(n.y * k)), Image.INTERPOLATE_LANCZOS)
	var pw := part.get_width()
	var ph := part.get_height()
	var high := maxi(ph + 12, 32)
	var px := PackedFloat32Array()
	px.resize((pw + 12) * high)
	var from := part.get_data()
	var top := (high - ph) / 2
	for y in ph:
		for x in pw:
			px[(y + top) * (pw + 12) + 6 + x] = from[y * pw + x] / 255.0
	return [pw + 12, high, px]

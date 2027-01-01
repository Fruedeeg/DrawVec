extends RefCounted
## Papers and tips someone made from pictures of their own. A look only names them ("grit_own",
## "print_own"); the pictures lie in a folder of the app, and every note carries those it uses.

const DIR := "user://brush_textures/"
const SIDE := {"paper": 512, "tip": 256}
const FIRST := {"paper": 8, "tip": 24}   # the numbers before are the ones that come with the app
const MOST := 64

static var _known := {}                  # id -> {"k": paper or tip, "n": name, "h": no longer in the lists, "a": ink on average}
static var _loaded := false
static var _slots := {"paper": [], "tip": []}
static var _arrays := {"paper": null, "tip": null}
static var _room := {"paper": 0, "tip": 0}
static var _filled := {"paper": 0, "tip": 0}
static var _lock := Mutex.new()


static func _load() -> void:
	if _loaded:
		return
	_lock.lock()
	if not _loaded:
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "index.json")) if FileAccess.file_exists(DIR + "index.json") else null
		if raw is Dictionary:
			for id: String in raw:
				if raw[id] is Dictionary and str(raw[id].get("k", "")) in SIDE:
					_known[id] = raw[id]
		_loaded = true
	_lock.unlock()


static func _save() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(DIR + "index.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_known))


## [[id, name]] of all that are offered, the newest first.
static func list(kind: String) -> Array:
	_load()
	var out := []
	for id: String in _known:
		if _known[id]["k"] == kind and not _known[id].get("h", false):
			out.push_front([id, str(_known[id].get("n", ""))])
	return out


static func name_of(id: String) -> String:
	_load()
	return str((_known.get(id, {}) as Dictionary).get("n", ""))


static func rename(id: String, name: String) -> void:
	if _known.has(id):
		_known[id]["n"] = name
		_save()


## Out of the lists. What was drawn with it keeps it.
static func hide(id: String, on := true) -> void:
	if _known.has(id):
		_known[id]["h"] = on
		_save()


## Takes a finished picture (see made()) and returns its id.
static func add(kind: String, name: String, img: Image) -> String:
	var bytes := img.save_webp_to_buffer(true, 0.9)
	if bytes.is_empty():
		bytes = img.save_png_to_buffer()
	return _keep(kind, name, bytes, false)


static func _keep(kind: String, name: String, bytes: PackedByteArray, hidden: bool) -> String:
	_load()
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(bytes)
	var id := h.finish().hex_encode().substr(0, 12)
	if not _known.has(id):
		var img := _read(bytes, kind)
		if img == null:
			return ""
		DirAccess.make_dir_recursive_absolute(DIR)
		var f := FileAccess.open(DIR + id + ".img", FileAccess.WRITE)
		if f == null:
			return ""
		f.store_buffer(bytes)
		f.close()
		var little: Image = img.duplicate()
		little.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
		_lock.lock()
		_known[id] = {"k": kind, "n": name, "a": snappedf(little.get_pixel(0, 0).r, 0.001)}
		_lock.unlock()
		if hidden:
			_known[id]["h"] = true
		_save()
	elif not hidden and _known[id].get("h", false):
		hide(id, false)
	return id


static func _read(bytes: PackedByteArray, kind: String) -> Image:
	var img := Image.new()
	var webp := bytes.size() > 12 and bytes.slice(8, 12).get_string_from_ascii() == "WEBP"
	if bytes.size() < 16 or (img.load_webp_from_buffer(bytes) if webp else img.load_png_from_buffer(bytes)) != OK:
		return null
	img.convert(Image.FORMAT_L8)
	if img.get_size() != Vector2i(SIDE[kind], SIDE[kind]):
		img.resize(SIDE[kind], SIDE[kind], Image.INTERPOLATE_CUBIC)
	return img


## The picture, or null if it isn't there.
static func picture(id: String) -> Image:
	_load()
	if not _known.has(id):
		return null
	return _read(FileAccess.get_file_as_bytes(DIR + id + ".img"), _known[id]["k"])


## How much ink a tip leaves on average.
static func mean(id: String) -> float:
	_load()
	return float((_known.get(id, {}) as Dictionary).get("a", 0.5))


# ---------------------------------------------------------------- For the shaders

## The number a look gets for its own paper or tip, or -1. May be called from any thread.
static func number(kind: String, id: String) -> int:
	_lock.lock()
	_load()
	var at: int = (_slots[kind] as Array).find(id)
	if at < 0 and _known.has(id) and _known[id]["k"] == kind and _slots[kind].size() < MOST:
		at = _slots[kind].size()
		_slots[kind].append(id)
	_lock.unlock()
	return FIRST[kind] + at if at >= 0 else -1


static func id_of(kind: String, number_now: int) -> String:
	var at: int = number_now - FIRST[kind]
	return _slots[kind][at] if at >= 0 and at < _slots[kind].size() else ""


static func array(kind: String) -> Texture2DArray:
	if _arrays[kind] == null:
		_arrays[kind] = Texture2DArray.new()
		_make_room(kind, 1)
	return _arrays[kind]


static func _make_room(kind: String, n: int) -> void:
	var blank := Image.create_empty(SIDE[kind], SIDE[kind], true, Image.FORMAT_L8)
	var all: Array[Image] = []
	for i in n:
		all.append(blank)
	(_arrays[kind] as Texture2DArray).create_from_images(all)
	_room[kind] = n
	_filled[kind] = 0


## Hands new pictures to the graphics card. On the main thread, before drawing.
static func refresh() -> void:
	for kind: String in _slots:
		var n: int = _slots[kind].size()
		if _filled[kind] >= n or _arrays[kind] == null:
			continue
		if n > _room[kind]:
			_make_room(kind, nearest_po2(maxi(n, 4)))
		for i in range(_filled[kind], n):
			var img := picture(_slots[kind][i])
			if img != null:
				img.generate_mipmaps()
				(_arrays[kind] as Texture2DArray).update_layer(img, i)
		_filled[kind] = n


# ---------------------------------------------------------------- Along with notes and pens

## The ids a look needs, layers included.
static func used_by(look: Dictionary) -> Array:
	var out := []
	for l: Dictionary in [look] + (look.get("more", []) as Array):
		for k in ["grit_own", "print_own"]:
			if l.has(k) and not out.has(l[k]):
				out.append(l[k])
	return out


static func packed(ids: Array) -> Dictionary:
	_load()
	var out := {}
	for id: String in ids:
		if _known.has(id):
			var bytes := FileAccess.get_file_as_bytes(DIR + id + ".img")
			if not bytes.is_empty():
				out[id] = {"k": _known[id]["k"], "n": str(_known[id].get("n", "")), "d": Marshalls.raw_to_base64(bytes)}
	return out


## shown: also puts them into the lists.
static func take_in(all: Variant, shown := false) -> void:
	if not all is Dictionary:
		return
	_load()
	for id: Variant in all:
		var e: Variant = all[id]
		if e is Dictionary and str(e.get("k", "")) in SIDE and (not _known.has(str(id)) or shown):
			_keep(str(e["k"]), str(e.get("n", "")), Marshalls.base64_to_raw(str(e.get("d", ""))), not shown)


# ---------------------------------------------------------------- From a photo to a texture

## opts: zoom 1 to 4, turn the picture by quarter turns, invert, bright and contrast -1 to 1, even (takes out
## shadows of a photo), seamless. A paper is light where it is high, a tip is light where it leaves ink.
static func made(kind: String, from: Image, opts: Dictionary, side := 0) -> Image:
	side = side if side > 0 else SIDE[kind]
	var img: Image = from.duplicate()
	if img.is_compressed():
		img.decompress()
	for i in int(opts.get("turn", 0)) % 4:
		img.rotate_90(CLOCKWISE)
	var see_through := kind == "tip" and img.detect_alpha() != Image.ALPHA_NONE
	var part := minf(img.get_width(), img.get_height()) / clampf(float(opts.get("zoom", 1.0)), 1.0, 4.0)
	if kind == "tip" and float(opts.get("zoom", 1.0)) <= 1.0:
		# All of it belongs to the tip, whatever its shape.
		var most := maxi(img.get_width(), img.get_height())
		var room := Image.create_empty(most, most, false, Image.FORMAT_RGBA8)
		img.convert(Image.FORMAT_RGBA8)
		if not see_through:
			room.fill(_rim(img))
		room.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), (Vector2i(most, most) - img.get_size()) / 2)
		img = room
	else:
		img = img.get_region(Rect2i(Vector2i((Vector2(img.get_size()) - Vector2(part, part)) * 0.5), Vector2i(maxi(1, int(part)), maxi(1, int(part)))))
	img.resize(side, side, Image.INTERPOLATE_LANCZOS if img.get_width() > side else Image.INTERPOLATE_CUBIC)
	img.convert(Image.FORMAT_RGBA8)
	var d := img.get_data()
	var n := side * side
	var a := PackedFloat32Array()
	a.resize(n)
	var flip: bool = opts.get("invert", false)
	if see_through:
		for i in n:
			a[i] = d[i * 4 + 3] / 255.0
	else:
		var rim := _rim(img)
		# On white paper the dark parts are the tip.
		if kind == "tip" and rim.r * 0.3 + rim.g * 0.59 + rim.b * 0.11 > 0.5:
			flip = not flip
		for i in n:
			a[i] = (d[i * 4] * 0.3 + d[i * 4 + 1] * 0.59 + d[i * 4 + 2] * 0.11) / 255.0
	if flip:
		for i in n:
			a[i] = 1.0 - a[i]
	if kind == "paper" and opts.get("even", true):
		var big := _blurred(a, side)
		for i in n:
			a[i] += 0.5 - big[i]
	# From the darkest to the lightest spot, without the few odd ones.
	var few := PackedFloat32Array()
	for i in range(0, n, maxi(1, n / 4096)):
		few.append(a[i])
	few.sort()
	var lo := few[int(few.size() * 0.02)]
	var hi := few[int(few.size() * 0.98)]
	if kind == "tip":
		lo = few[int(few.size() * 0.05)]
		hi = few[-1]
	var gain := pow(4.0, float(opts.get("contrast", 0.0))) / maxf(hi - lo, 0.02)
	var mid := (hi + lo) * 0.5
	var up := 0.5 + float(opts.get("bright", 0.0)) * 0.5
	for i in n:
		a[i] = clampf((a[i] - mid) * gain + up, 0.0, 1.0)
	var out := PackedByteArray()
	out.resize(n)
	if kind == "paper" and opts.get("seamless", true):
		var half := side / 2
		for y in side:
			var ey := minf(y, side - 1 - y) / (side * 0.22)
			var row := y * side
			var other := ((y + half) % side) * side
			for x in side:
				var m := minf(minf(x, side - 1 - x) / (side * 0.22), ey)
				if m >= 1.0:
					out[row + x] = int(a[row + x] * 255.0)
					continue
				m = m * m * (3.0 - 2.0 * m)
				var b := a[other + (x + half) % side]
				# Mixing two grains makes both flatter, so what is lost is given back.
				out[row + x] = int(clampf(0.5 + (lerpf(b, a[row + x], m) - 0.5) / sqrt(m * m + (1.0 - m) * (1.0 - m)), 0.0, 1.0) * 255.0)
	elif kind == "tip":
		# It has to end before the edge of the picture, or one would see the square.
		for y in side:
			var ey := minf(y, side - 1 - y)
			for x in side:
				out[y * side + x] = int(a[y * side + x] * clampf(minf(minf(x, side - 1 - x), ey) / (side * 0.03), 0.0, 1.0) * 255.0)
	else:
		for i in n:
			out[i] = int(a[i] * 255.0)
	return Image.create_from_data(side, side, false, Image.FORMAT_L8, out)


static func _rim(img: Image) -> Color:
	var sum := Color(0, 0, 0, 0)
	var w := img.get_width() - 1
	var h := img.get_height() - 1
	for i in 16:
		var f := i / 15.0
		for p in [Vector2i(int(w * f), 0), Vector2i(int(w * f), h), Vector2i(0, int(h * f)), Vector2i(w, int(h * f))]:
			sum += img.get_pixelv(p)
	return Color(sum.r / 64.0, sum.g / 64.0, sum.b / 64.0, 1.0)


static func _blurred(a: PackedFloat32Array, side: int) -> PackedFloat32Array:
	var img := Image.create_from_data(side, side, false, Image.FORMAT_RF, a.to_byte_array())
	img.resize(10, 10, Image.INTERPOLATE_TRILINEAR)
	img.resize(side, side, Image.INTERPOLATE_CUBIC)
	return img.get_data().to_float32_array()

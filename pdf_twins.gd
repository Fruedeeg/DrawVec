extends RefCounted
## Pictures of the dark twins of PDF pages (pdf_dark.gd), and what the app has to know about them.
##
## A twin is a page that is dark already: it gets drawn like any other page and is shown as it is. This here remembers
## which pages have one, keeps small pictures of them on the disk, so that a note opens dark right away, and finds out
## where a dark page is still light or as colorful as before: ink there keeps the color it was written in.
## Everything with a look in its arguments takes a while and belongs on a worker thread.

static var PdfDark: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://pdf_dark.gd")
const PdfLook := preload("res://pdf_look.gd")
const Jobs := preload("res://jobs.gd")
const Policy := preload("res://dark_policy.gd")
const VERSION := 2               # counts up when what is on the disk means something else
const CELL := 2                  # halvings from a preview to the grid that says where colors stay

class Twin:
	var file := ""
	var page := 0
	var rest: Array = []         # Rect2s that the shader still has to turn dark
	var parts := true            # parts of it can be drawn on their own

## Where a dark page kept its colors
class Shade:
	var any := false
	var mask: ImageTexture       # solid where it did
	var light: Image             # how light the dark page is
	var kept: Image

static var _lock := Mutex.new()
static var _known := {}          # "path|page|stamp": a Twin, or false when there can't be one
static var _shades := {}         # the same: a Shade
static var _small := {}          # the same: a preview that was just drawn
static var _engine := -1
static var _times := {}          # path: how often it was closed. What was found out before that is not true any more


## A number for a look. Pictures of another number are out of date.
static func stamp_of(look: Dictionary) -> int:
	if _engine < 0:
		_engine = Policy.version()
	return maxi(1, hash([VERSION, _engine, look]))


static func _key(path: String, page: int, stamp: int) -> String:
	return "%s|%d|%d" % [path, page, stamp]


## A Twin, false: there is none, null: nobody has tried yet. Never waits for anything.
static func known(path: String, page: int, stamp: int) -> Variant:
	_lock.lock()
	var got: Variant = _known.get(_key(path, page, stamp))
	_lock.unlock()
	return got


## Null as long as nobody has looked
static func shade(path: String, page: int, stamp: int) -> Shade:
	_lock.lock()
	var got: Shade = _shades.get(_key(path, page, stamp))
	_lock.unlock()
	return got


## The file was closed, moved or changed.
static func forget(path: String) -> void:
	var any := false
	_lock.lock()
	_times[path] = int(_times.get(path, 0)) + 1
	for d: Dictionary in [_known, _shades, _small]:
		for k: String in d.keys():
			if k.begins_with(path + "|"):
				d.erase(k)
				any = true
	_lock.unlock()
	if any and ResourceLoader.has_cached("res://pdf_dark.gd"):
		Jobs.run(PdfDark.drop.bind(path))


static func _time_of(path: String) -> int:
	_lock.lock()
	var n: int = _times.get(path, 0)
	_lock.unlock()
	return n


# Remembers whether a page has a twin, unless its file was closed since then.
static func _settle(path: String, page: int, stamp: int, what: Variant, time: int) -> void:
	if _time_of(path) == time:
		_put(_known, _key(path, page, stamp), what, 1500)


static func _put(d: Dictionary, key: String, what: Variant, most: int) -> void:
	_lock.lock()
	if d.size() >= most:
		d.clear()
	d[key] = what
	_lock.unlock()


## Finds or makes the twin of a page: a Twin or false.
## seen: its preview is known already, from the disk
static func make(path: String, page: int, look: Dictionary, stamp: int, seen := false) -> Variant:
	var time := _time_of(path)
	var got: Variant = known(path, page, stamp)
	if got != null:
		return got
	var old: bool = look.get("old", false)     # the whole page just gets turned, by the shader
	if seen and not old:
		var known_before: Variant = PdfDark.of(path, page, look)
		if known_before is Dictionary:
			var t := Twin.new()
			t.file = known_before["file"]
			t.page = int(known_before["page"])
			t.rest = known_before.get("rest", [])
			if not t.rest.is_empty():
				PdfLook.look_at(path, page, PDFImporter.load_or_render_thumb_image(path, page))
			_settle(path, page, stamp, t, time)
			return t
	var small := PDFImporter.load_cached_thumb_image(path, page)
	if small == null:
		small = PDFImporter.render_page(path, page, PDFImporter.THUMB_SCALE)
	if small == null or small.is_empty():
		return false
	got = false
	# Made for a dark screen: stays as it is.
	if not old and not PdfLook._is_dark(small, Rect2(0, 0, 1, 1)):
		for i in 2:
			var d: Variant = PdfDark.of(path, page, look)
			if not d is Dictionary:
				break
			var img := PDFImporter.render_page(d["file"], int(d["page"]), PDFImporter.THUMB_SCALE)
			if img == null or img.is_empty():
				continue    # the file was just growing
			if absi(img.get_width() - small.get_width()) > 1 or absi(img.get_height() - small.get_height()) > 1:
				break
			var t := Twin.new()
			t.file = d["file"]
			t.page = int(d["page"])
			t.rest = d.get("rest", [])
			got = t
			var pic := {"img": img, "rest": _rest_of(small, t.rest)}
			var key := _key(path, page, stamp)
			_put(_shades, key, _shade_of(small, img, t.rest, float(look.get("photo_light", 1.0))), 600)
			_put(_small, key, pic, 6)
			_save(path, page, stamp, pic)
			break
	if got is Twin and not (got as Twin).rest.is_empty() or got is bool:
		PdfLook.look_at(path, page, small)    # the shader has to know what is there
	_settle(path, page, stamp, got, time)
	return got


## A picture of a twin: {"img", "rest": [[picture of the light page, which part of the page]]}. Empty: use the light page.
static func whole(path: String, page: int, scale: float, look: Dictionary, stamp: int) -> Dictionary:
	var time := _time_of(path)
	for i in 3:
		var t: Variant = make(path, page, look, stamp)
		if not t is Twin:
			return {}
		var img := PDFImporter.render_page(t.file, t.page, scale) if FileAccess.file_exists(t.file) else null
		if img != null and not img.is_empty():
			return {"img": img, "rest": _rest_of(PDFImporter.render_page(path, page, scale) if not t.rest.is_empty() else null, t.rest)}
		_lost(path, page, stamp, t.file)
	_settle(path, page, stamp, false, time)
	return {}


## The same for a part of it, see render_page_region() in pdf_importer.gd, with its "uv_rect" and "scale".
static func part(path: String, page: int, scale: float, size: Vector2, uv: Rect2, look: Dictionary, stamp: int) -> Dictionary:
	for i in 3:
		var t: Variant = make(path, page, look, stamp)
		if not t is Twin:
			return {}
		var got := PDFImporter.render_page_region(t.file, t.page, scale, size, uv) if FileAccess.file_exists(t.file) else {}
		var img: Image = got.get("img")
		if img != null and not img.is_empty():
			var here: Rect2 = got["uv_rect"]
			got["rest"] = []
			if t.rest.any(func(r: Rect2) -> bool: return r.intersects(here)):
				got["rest"] = _rest_of(PDFImporter.render_page_region(path, page, scale, size, uv).get("img"), t.rest, here)
			return got
		if FileAccess.file_exists(t.file) and i > 1:
			t.parts = false
			return {}
		_lost(path, page, stamp, t.file)
	return {}


# Its file is gone, or was opened just before it grew: from the start again.
static func _lost(path: String, page: int, stamp: int, file: String) -> void:
	PDFImporter.close_doc(file)
	_lock.lock()
	_known.erase(_key(path, page, stamp))
	_lock.unlock()


## A small picture of the twin, from the disk if it is there. make_it: draw it if not
static func preview(path: String, page: int, look: Dictionary, stamp: int, make_it := true) -> Dictionary:
	var key := _key(path, page, stamp)
	_lock.lock()
	var pic: Dictionary = _small.get(key, {})
	_small.erase(key)
	_lock.unlock()
	if pic.is_empty():
		pic = _load(path, page, stamp)
	if pic.is_empty() and make_it and make(path, page, look, stamp) is Twin:
		_lock.lock()
		pic = _small.get(key, {})
		_small.erase(key)
		_lock.unlock()
		if pic.is_empty():
			pic = whole(path, page, PDFImporter.THUMB_SCALE, look, stamp)
	return pic


## small: it gets smaller copies of itself, to be shown from far away
static func texture(pic: Dictionary, small: bool) -> ImageTexture:
	var img: Image = pic.get("img")
	if img == null or img.is_empty():
		return null
	var out := _texture(img, small)
	var rest: Array = []
	for r: Array in pic.get("rest", []):
		rest.append([_texture(r[0], small), r[1]])
	if not rest.is_empty():
		out.set_meta("rest", rest)
	return out


static func _texture(img: Image, small: bool) -> ImageTexture:
	if small and not img.is_compressed() and not img.has_mipmaps():
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## How many bytes it takes on the graphics card
static func bytes_of(tex: Texture2D) -> int:
	if tex == null:
		return 0
	var n := tex.get_width() * tex.get_height() * 4
	for r: Array in tex.get_meta("rest", []):
		n += r[0].get_width() * r[0].get_height() * 4
	return n


# Cuts the places that are not dark yet out of a picture of the light page. here: which part of the page it shows
static func _rest_of(light: Image, rest: Array, here := Rect2(0, 0, 1, 1)) -> Array:
	var out: Array = []
	if light == null or light.is_empty():
		return out
	var s := Vector2(light.get_size())
	for r: Rect2 in rest:
		var on := r.intersection(here)
		if not on.has_area():
			continue
		var a := ((on.position - here.position) / here.size * s).floor()
		var b := ((on.end - here.position) / here.size * s).ceil().min(s)
		if b.x > a.x and b.y > a.y:
			out.append([light.get_region(Rect2i(Vector2i(a), Vector2i(b - a))), Rect2(here.position + a / s * here.size, (b - a) / s * here.size)])
	return out


# ---------------------------------------------------------------- Where colors stay

# Compares a page with its twin. A place that is as before, maybe a little calmer, is a photo or something like it. One
# that is light in both needs dark ink as well.
static func _shade_of(light: Image, dark: Image, rest: Array, photo_light: float) -> Shade:
	var both: Array[Image] = []
	for from: Image in [light, dark]:
		var img := from.get_region(Rect2i(Vector2i.ZERO, light.get_size()))
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGB8)
		for i in CELL:
			if img.get_width() > 3 and img.get_height() > 3:
				img.shrink_x2()
		both.append(img)
	var w := both[0].get_width()
	var h := both[0].get_height()
	var a := both[0].get_data()
	var b := both[1].get_data()
	var on := PackedByteArray()
	var lum := PackedByteArray()
	on.resize(w * h)
	lum.resize(w * h)
	var least := photo_light * 0.75
	# Plain dark boxes, counted in blocks of 8 by 8 cells: how much of each is dark and as before, and how much of that is
	# just one color
	var bw := (w >> 3) + 3
	var dark_cells := PackedInt32Array()
	var plain_cells := PackedInt32Array()
	dark_cells.resize(bw * ((h >> 3) + 3))
	plain_cells.resize(dark_cells.size())
	for i in w * h:
		var o := i * 3
		var lr := a[o]
		var lg := a[o + 1]
		var lb := a[o + 2]
		var dr := b[o]
		var dg := b[o + 1]
		var db := b[o + 2]
		var l := (lr * 54 + lg * 183 + lb * 19) >> 8
		var d := (dr * 54 + dg * 183 + db * 19) >> 8
		lum[i] = d
		if d > 128 and l > 100:
			on[i] = 255
			continue
		if d < l * least - 10 or d > l + 24:
			continue
		var k := clampf(float(d) / maxf(l, 1.0), least, 1.05)
		if absf(lr * k - dr) < 20 and absf(lg * k - dg) < 20 and absf(lb * k - db) < 20:
			on[i] = 255
			if l < 90 and i > w:
				var c := ((i / w) >> 3) * bw + bw + ((i % w) >> 3) + 1
				dark_cells[c] += 1
				if i % w > 0 and absi(a[o] - a[o - 3]) + absi(a[o + 1] - a[o - 2]) + absi(a[o] - a[o - w * 3]) + absi(a[o + 1] - a[o + 1 - w * 3]) < 2:
					plain_cells[c] += 1
				on[i] = 254
	# A plain dark box is nothing special: light ink is right there. In a photo no two places are quite the same.
	for i in w * h:
		if on[i] == 254:
			var c := ((i / w) >> 3) * bw + bw + ((i % w) >> 3) + 1
			var all := 0
			var plain := 0
			for k: int in [c - bw - 1, c - bw, c - bw + 1, c - 1, c, c + 1, c + bw - 1, c + bw, c + bw + 1]:
				all += dark_cells[k]
				plain += plain_cells[k]
			on[i] = 0 if plain > all * 0.8 else 255
	for r: Rect2 in rest:
		for y in range(floori(r.position.y * h), mini(h, ceili(r.end.y * h))):
			for x in range(floori(r.position.x * w), mini(w, ceili(r.end.x * w))):
				on[y * w + x] = 0
	# A few cells alone are thick letters, single holes something small on a photo.
	var calm := PackedByteArray()
	calm.resize(w * h)
	for y in range(1, h - 1):
		var row := y * w
		for x in range(row + 1, row + w - 1):
			var n := on[x - w - 1] + on[x - w] + on[x - w + 1] + on[x - 1] + on[x] + on[x + 1] + on[x + w - 1] + on[x + w] + on[x + w + 1]
			if n > 1200:
				calm[x] = 1
	var count := 0
	for start in w * h:
		if calm[start] != 1:
			continue
		var found := PackedInt32Array([start])
		calm[start] = 2
		var next := 0
		while next < found.size():
			var x := found[next]
			next += 1
			for k: int in [x - 1, x + 1, x - w, x + w]:    # the cells at the edge are never on
				if calm[k] == 1:
					calm[k] = 2
					found.append(k)
		if found.size() < 40:
			for x in found:
				calm[x] = 0
		count += found.size() if found.size() >= 40 else 0
	for x in w * h:
		if calm[x] == 2:
			calm[x] = 255
	var s := Shade.new()
	s.kept = Image.create_from_data(w, h, false, Image.FORMAT_L8, calm)
	s.light = Image.create_from_data(w, h, false, Image.FORMAT_L8, lum)
	s.any = count > 0
	_dress(s)
	return s


static func _dress(s: Shade) -> void:
	if not s.any:
		return
	var pair := PackedByteArray()
	pair.resize(s.kept.get_width() * s.kept.get_height() * 2)
	pair.fill(255)
	var on := s.kept.get_data()
	for i in on.size():
		pair[i * 2 + 1] = on[i]
	s.mask = ImageTexture.create_from_image(Image.create_from_data(s.kept.get_width(), s.kept.get_height(), false, Image.FORMAT_LA8, pair))


## How light a dark page is at a place that kept its colors. Negative for other places. NAN: not known
static func light_at(path: String, page: int, stamp: int, at: Vector2) -> float:
	var s := shade(path, page, stamp)
	if s == null:
		return NAN
	var p := Vector2i((at * Vector2(s.light.get_size())).clamp(Vector2.ZERO, Vector2(s.light.get_size()) - Vector2.ONE))
	var l := maxf(0.004, s.light.get_pixelv(p).r)
	return l if s.kept.get_pixelv(p).r > 0.5 else -l


# ---------------------------------------------------------------- On the disk

# One file for each page, with the look it was made for. Another look takes its place.
static func _place(path: String, page: int) -> String:
	return PDFImporter.get_thumb_cache_path(path, page).get_basename() + ".dark"


static func _save(path: String, page: int, stamp: int, pic: Dictionary) -> void:
	var s := shade(path, page, stamp)
	if s == null:
		return
	var rest := (pic["rest"] as Array).map(func(r: Array) -> Array: return [_packed(r[0]), r[1]])
	var img: Image = pic["img"]
	var what := [stamp, _packed(img), rest, s.any, s.kept.get_size(), s.kept.get_data(), s.light.get_data()]
	var dir := PDFImporter._ensure_pdf_thumbs_dir()
	var tmp := "%s/.tmp_%d_%d.dark" % [dir, page, OS.get_thread_caller_id()]
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_var(what)
	var length := f.get_position()
	f.close()
	# A full disk may have taken only a part of it.
	if FileAccess.get_size(tmp) != length or DirAccess.rename_absolute(tmp, _place(path, page)) != OK:
		DirAccess.remove_absolute(tmp)


# As small as a WebP without loss, in a tenth of the time
static func _packed(img: Image) -> Array:
	var raw := img.get_data()
	return [img.get_width(), img.get_height(), img.get_format(), raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD)]


static func _unpacked(a: Variant) -> Image:
	if not a is Array or a.size() != 5 or not a[4] is PackedByteArray:
		return null
	var raw: PackedByteArray = a[4].decompress(a[3], FileAccess.COMPRESSION_ZSTD)
	return Image.create_from_data(a[0], a[1], false, a[2], raw) if raw.size() == a[3] and not raw.is_empty() else null


static func _load(path: String, page: int, stamp: int) -> Dictionary:
	var f := FileAccess.open(_place(path, page), FileAccess.READ)
	var got: Variant = f.get_var() if f != null and f.get_length() > 8 else null
	if not got is Array or got.size() != 7 or got[0] != stamp:
		return {}
	var img := _unpacked(got[1])
	var size: Vector2i = got[4]
	if img == null or got[5].size() != size.x * size.y or got[6].size() != size.x * size.y:
		return {}
	var rest: Array = []
	for r: Array in got[2]:
		var part_img := _unpacked(r[0])
		if part_img == null:
			return {}
		rest.append([part_img, r[1]])
	if shade(path, page, stamp) == null:
		var s := Shade.new()
		s.any = got[3]
		s.kept = Image.create_from_data(size.x, size.y, false, Image.FORMAT_L8, got[5])
		s.light = Image.create_from_data(size.x, size.y, false, Image.FORMAT_L8, got[6])
		_dress(s)
		_put(_shades, _key(path, page, stamp), s, 600)
	return {"img": img, "rest": rest}

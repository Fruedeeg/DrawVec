class_name PDFImporter
extends RefCounted

static var _docs := {}  # global_path -> PDFDocument
static var _outline_cache := {}  # global_path -> Array[Dictionary]
static var _rx_cache := {}  # pattern -> RegEx
static var _pdf_mutex: Mutex = Mutex.new()
static var _thumb_dir_ready := false
static var _pdftoppm_checked := false
static var _pdftoppm_available := false
static var _tile_dir_ready := false
static var _tile_seq := 0
const Jobs := preload("res://jobs.gd")
const MAX_TEX_SIDE := 4096
const MAX_TEX_SIDE_DESKTOP := 6144
const THUMB_SCALE := 0.75
## A plan or poster can be many meters wide. A whole page never gets larger than this, a preview of it than the other:
## nearer parts are drawn on their own anyway, and the memory for all of it would not be there.
const LARGEST := 6200.0
const LARGEST_THUMB := 2600.0
const TWICE := 6600.0          # up to this many pixels pages are drawn at twice the size, see _draw_unlocked


static func get_max_tex_side() -> int:
	return MAX_TEX_SIDE if OS.get_name() in ["Android", "iOS", "Web"] else MAX_TEX_SIDE_DESKTOP


static var _no_parts := false    # the iPad could not draw a part of a page: don't ask again
static var _whole_only := {}     # "path|page": parts of it can't be drawn


static func can_render_region() -> bool:
	if IOSBridge.is_available():
		return not _no_parts
	return ClassDB.class_exists("PDFDocument") or _has_pdftoppm()


## Whether a part of this page can be drawn on its own
static func has_parts(global_path: String, page_index: int) -> bool:
	return can_render_region() and (_whole_only.is_empty() or not _whole_only.has("%s|%d" % [global_path, page_index]))


static func _has_pdftoppm() -> bool:
	if OS.get_name() in ["Android", "iOS", "Web"]:
		return false
	_pdf_mutex.lock()
	if not _pdftoppm_checked:
		var out: Array = []
		_pdftoppm_available = OS.execute("pdftoppm", ["-v"], out, true) == 0
		_pdftoppm_checked = true
	var avail := _pdftoppm_available
	_pdf_mutex.unlock()
	return avail


## How large a page may get in one piece and still be as sharp as possible. Beyond it, only what can be seen is drawn.
static func best_whole_side() -> int:
	return int(_twice() * 0.5) if ClassDB.class_exists("PDFDocument") else get_max_tex_side()


static func _twice() -> float:
	return 4800.0 if OS.get_name() in ["Android", "Web"] else TWICE


static func render_page_region(global_path: String, page_index: int, scale: float, base_size: Vector2, norm_rect: Rect2) -> Dictionary:
	if not can_render_region() or global_path.is_empty() or page_index < 0 or scale <= 0.0 or base_size.x <= 0.0 or base_size.y <= 0.0:
		return {}
	var clamped := norm_rect.intersection(Rect2(0.0, 0.0, 1.0, 1.0))
	if clamped.size.x <= 0.0001 or clamped.size.y <= 0.0001:
		return {}
	var full_w := maxi(1, roundi(base_size.x * scale))
	var full_h := maxi(1, roundi(base_size.y * scale))
	var px := clampi(floori(clamped.position.x * float(full_w)), 0, full_w - 1)
	var py := clampi(floori(clamped.position.y * float(full_h)), 0, full_h - 1)
	var pw := clampi(ceili(clamped.end.x * float(full_w)) - px, 1, full_w - px)
	var ph := clampi(ceili(clamped.end.y * float(full_h)) - py, 1, full_h - py)
	pw = mini(pw, get_max_tex_side())
	ph = mini(ph, get_max_tex_side())
	var actual_uv := Rect2(
		float(px) / float(full_w),
		float(py) / float(full_h),
		float(pw) / float(full_w),
		float(ph) / float(full_h)
	)
	if OS.get_name() == "iOS":
		var part := IOSBridge.pdf_render_part(global_path, page_index, Vector2i(full_w, full_h), Rect2i(px, py, pw, ph))
		if part == null or part.is_empty():
			_no_parts = IOSBridge.no_parts    # or just this once: the file was changing
			return {}
		return {"img": part, "uv_rect": actual_uv, "scale": scale}
	if ClassDB.class_exists("PDFDocument"):
		var got: Variant = _locked(_draw_part_unlocked.bind(global_path, page_index, base_size, full_w, Rect2i(px, py, pw, ph)))
		if got is Image:
			if (got as Image).get_width() > pw:
				(got as Image).shrink_x2()
			return {"img": got, "uv_rect": actual_uv, "scale": scale}
	if not _has_pdftoppm():
		_whole_only["%s|%d" % [global_path, page_index]] = true
		return {}
	var tile_dir := OS.get_user_data_dir() + "/.pdf_tiles"
	_pdf_mutex.lock()
	if not _tile_dir_ready:
		if not DirAccess.dir_exists_absolute(tile_dir):
			DirAccess.make_dir_recursive_absolute(tile_dir)
		_tile_dir_ready = true
	_tile_seq += 1
	var seq := _tile_seq
	_pdf_mutex.unlock()
	var prefix := "%s/t_%d_%d" % [tile_dir, OS.get_thread_caller_id(), seq]
	var out_file := prefix + ".ppm"    # plain pixels: packing them only takes time
	var dpi := scale * 72.0
	var args := PackedStringArray([
		"-cropbox", "-singlefile",
		"-r", "%.5f" % dpi,
		"-f", str(page_index + 1),
		"-l", str(page_index + 1),
		"-x", str(px), "-y", str(py),
		"-W", str(pw), "-H", str(ph),
		global_path, prefix
	])
	if load("res://pdf_links.gd").only_links(global_path, page_index):
		# The boxes around links are drawn on top at every zoom, see _draw_link_boxes in ink_canvas.gd.
		args.insert(0, "-hide-annotations")
	var out: Array = []
	var rc := OS.execute("pdftoppm", args, out, true)
	var img: Image = _read_ppm(out_file) if rc == 0 else null
	if FileAccess.file_exists(out_file):
		DirAccess.remove_absolute(out_file)
	if img == null or img.is_empty():
		return {}
	return {"img": img, "uv_rect": actual_uv, "scale": scale}


static func _read_ppm(path: String) -> Image:
	var b := FileAccess.get_file_as_bytes(path)
	var head := b.slice(0, 64).get_string_from_ascii().split("\n", false, 3)
	if head.size() < 3 or head[0] != "P6":
		return null
	var wh := head[1].split(" ", false)
	var start := head[0].length() + head[1].length() + head[2].length() + 3
	if wh.size() != 2 or b.size() != start + int(wh[0]) * int(wh[1]) * 3:
		return null
	return Image.create_from_data(int(wh[0]), int(wh[1]), false, Image.FORMAT_RGB8, b.slice(start))


static func _get_doc_unlocked(global_path: String):
	if _docs.has(global_path):
		return _docs[global_path]
	if not is_pdfium_available():
		return null
	var doc = ClassDB.instantiate("PDFDocument")
	if doc.load_from_file(global_path) != OK:
		return null
	_docs[global_path] = doc
	return doc


# The PDF library can only do one thing at a time, and letting go of a page or a file counts too. So everything
# that touches it happens in a function of its own (..._unlocked): what it held is gone when the lock opens again.
static func _locked(what: Callable) -> Variant:
	_pdf_mutex.lock()
	var got: Variant = what.call()
	_pdf_mutex.unlock()
	return got


static func _count_unlocked(global_path: String) -> int:
	var doc = _get_doc_unlocked(global_path)
	return doc.get_page_count() if doc else 0


static func _sizes_unlocked(global_path: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	var doc = _get_doc_unlocked(global_path)
	if doc != null:
		var cnt: int = doc.get_page_count()
		out.resize(cnt)
		for i in range(cnt):
			var page = doc.get_page(i)
			out[i] = page.get_page_size() if page != null else Vector2.ZERO
	return out


# [the picture, whether it is twice as large as it should be]
static func _bearable(scale: float, size: Vector2) -> float:
	return minf(scale, (LARGEST_THUMB if scale <= THUMB_SCALE else LARGEST) / maxf(1.0, maxf(size.x, size.y)))


static func _draw_unlocked(global_path: String, page_index: int, scale: float, most: float) -> Array:
	var doc = _get_doc_unlocked(global_path)
	if doc == null or page_index < 0 or page_index >= doc.get_page_count():
		return [null, false]
	var page = doc.get_page(page_index)
	if page == null:
		return [null, false]
	# Drawn at twice the size and made smaller: letters get crisper and lose their colored edges. The size is a whole
	# number of pixels, so that every pixel is made of exactly four. (The library rounds down.)
	var size: Vector2 = page.get_page_size()
	if size.x <= 0.0:
		return [page.render_to_image(scale), false]
	scale = _bearable(scale, size)
	var twice := maxf(size.x, size.y) * scale * 2.0 <= most + 1.0
	var wide := maxi(1, roundi(size.x * scale)) * (2 if twice else 1)
	return [page.render_to_image((float(wide) + 0.02) / size.x), twice]


# The library only draws whole pages. So the page gets a file of its own, in which it is just as large as the part that is
# wanted. Files like that are small, and reading them takes a few thousandths of a second.
static var _singles := {}        # "path|page": see _single_unlocked()


# {bytes, id (number of the page object), dict, root, prev, size, box, turn}, or empty if this doesn't work for a page
static func _single_unlocked(global_path: String, page_index: int) -> Dictionary:
	var key := "%s|%d" % [global_path, page_index]
	if _singles.has(key):
		var known: Dictionary = _singles[key]
		_singles.erase(key)
		_singles[key] = known    # the one used last goes last
		return known
	while _singles.size() >= 8:
		_singles.erase(_singles.keys()[0])
	_singles[key] = {}
	var doc = _get_doc_unlocked(global_path)
	if doc == null or page_index < 0 or page_index >= doc.get_page_count():
		return {}
	var one = doc.extract_pages(PackedInt32Array([page_index]))
	var bytes: PackedByteArray = one.save_to_buffer() if one != null else PackedByteArray()
	if bytes.is_empty() or bytes.size() > 48 << 20:
		return {}
	var tail := _bytes_to_safe_ascii(bytes.slice(maxi(0, bytes.size() - 1024)))
	var last := _get_rx("startxref\\s+(\\d+)").search(tail)
	if last == null:
		return {}
	var table := _bytes_to_safe_ascii(bytes.slice(int(last.get_string(1))))
	var root := _get_rx("/Root\\s+(\\d+)").search(table)
	var count := _get_rx("/Size\\s+(\\d+)").search(table)
	if root == null or count == null or not table.begins_with("xref"):
		return {}
	# Where the objects are: the page is the one that says so.
	var id := 0
	var row := 0
	var spots := {}
	for line in table.split("\n", false).slice(1):
		var w := line.strip_edges().split(" ", false)
		if w.size() == 2 and w[0].is_valid_int():
			row = int(w[0])
		elif w.size() == 3 and (w[2] == "n" or w[2] == "f"):
			if w[2] == "n":
				spots[row] = int(w[0])
			row += 1
		else:
			break
	var body := ""
	for n: int in spots:
		var from := int(spots[n])
		var text := bytes.slice(from, mini(from + 160, bytes.size())).get_string_from_ascii()
		if text.contains("/Annots") or text.contains("/Contents") or text.contains("/MediaBox") or text.contains("/Type/Page"):
			text = _bytes_to_safe_ascii(bytes.slice(from, mini(from + 8192, bytes.size())))
			text = text.left(maxi(0, text.find("endobj")))
			if text.contains("/MediaBox") and _get_rx("/Type\\s*/Page\\b").search(text) != null and not text.contains("stream"):
				id = n
				body = text.substr(text.find("<<"))
				break
	if id == 0:
		return {}
	var box := Rect2()
	for k: String in ["MediaBox", "CropBox"]:
		var m := _get_rx("/%s\\s*\\[\\s*([-\\d.]+)\\s+([-\\d.]+)\\s+([-\\d.]+)\\s+([-\\d.]+)\\s*\\]" % k).search(body)
		if m == null:
			if body.contains("/" + k):
				return {}
			continue
		var a := Vector2(float(m.get_string(1)), float(m.get_string(2)))
		var b := Vector2(float(m.get_string(3)), float(m.get_string(4)))
		var there := Rect2(a.min(b), (b - a).abs())
		box = there if not box.has_area() or not box.intersects(there) else box.intersection(there)
		body = body.replace(m.get_string(), " ")
	var turn := _get_rx("/Rotate\\s+(-?\\d+)").search(body)
	var got := {"bytes": bytes, "id": id, "dict": body.strip_edges(), "root": int(root.get_string(1)), "prev": int(last.get_string(1)), "size": int(count.get_string(1)), "box": box, "turn": posmod(int(turn.get_string(1)) if turn != null else 0, 360)}
	# Does it look the same? Hidden layers, for one, get lost on the way.
	var page = doc.get_page(page_index)
	var size: Vector2 = page.get_page_size()
	var at := minf(1.0, 500.0 / maxf(1.0, maxf(size.x, size.y)))
	var want: Image = page.render_to_image(at)
	var alone := _cropped_unlocked(got, Rect2(Vector2.ZERO, size), size)
	var have: Image = alone[0].render_to_image(at) if not alone.is_empty() else null
	if want == null or have == null or want.get_size() != have.get_size():
		return {}
	if want.get_data() != have.get_data():
		want.convert(Image.FORMAT_L8)
		have.convert(Image.FORMAT_L8)
		if float(want.compute_image_metrics(have, true)["max"]) > 24.0:
			return {}
	_singles[key] = got
	return got


# [the page that shows only a part, its file], counted in points from the top left of the page the way it lies
static func _cropped_unlocked(one: Dictionary, part: Rect2, _size: Vector2) -> Array:
	var b: Rect2 = one["box"]
	var r := Rect2()
	match int(one["turn"]):
		90:
			r = Rect2(b.position.x + part.position.y, b.position.y + part.position.x, part.size.y, part.size.x)
		180:
			r = Rect2(b.end.x - part.end.x, b.position.y + part.position.y, part.size.x, part.size.y)
		270:
			r = Rect2(b.end.x - part.end.y, b.end.y - part.end.x, part.size.y, part.size.x)
		_:
			r = Rect2(b.position.x + part.position.x, b.end.y - part.end.y, part.size.x, part.size.y)
	var frame := "[%.6f %.6f %.6f %.6f]" % [r.position.x, r.position.y, r.end.x, r.end.y]
	var bytes: PackedByteArray = (one["bytes"] as PackedByteArray).duplicate()
	var start := bytes.size() + 1
	var add := "\n%d 0 obj\n%s/MediaBox%s/CropBox%s>>\nendobj\n" % [one["id"], str(one["dict"]).trim_suffix(">>"), frame, frame]
	var here := bytes.size() + add.length()
	add += "xref\n%d 1\n%010d 00000 n \ntrailer\n<</Size %d/Root %d 0 R/Prev %d>>\nstartxref\n%d\n%%%%EOF\n" % [one["id"], start, one["size"], one["root"], one["prev"], here]
	bytes.append_array(add.to_ascii_buffer())
	var doc = ClassDB.instantiate("PDFDocument")
	if doc.load_from_buffer(bytes) != OK:
		return []
	var page = doc.get_page(0)
	return [page, doc] if page != null else []


# Up to twice as large as asked for, like whole pages. null: it doesn't work for this page
static func _draw_part_unlocked(global_path: String, page_index: int, base_size: Vector2, full_w: int, px: Rect2i) -> Variant:
	var one := _single_unlocked(global_path, page_index)
	if one.is_empty():
		return null
	var by := float(full_w) / base_size.x
	var part := Rect2(Vector2(px.position) / by, Vector2(px.size) / by)
	var got := _cropped_unlocked(one, part, base_size)
	if got.is_empty():
		return null
	# Large letters come out crisp right away.
	var k := 2 if by < 5.0 and px.get_area() <= (4 << 20 if OS.get_name() == "Android" else 12 << 20) else 1
	var img: Image = got[0].render_to_image((float(px.size.x * k) + 0.02) / part.size.x)
	if img == null or img.is_empty() or absi(img.get_width() - px.size.x * k) > 1 or absi(img.get_height() - px.size.y * k) > 1:
		return null
	if img.get_size() != px.size * k:
		img.resize(px.size.x * k, px.size.y * k, Image.INTERPOLATE_NEAREST)
	return img


static func _words_unlocked(global_path: String, page_index: int) -> Array:
	var out: Array = []
	var doc = _get_doc_unlocked(global_path)
	if doc != null and page_index >= 0 and page_index < doc.get_page_count():
		var page = doc.get_page(page_index)
		var sz: Vector2 = page.get_page_size() if page != null else Vector2.ZERO
		if sz.x > 0.0 and sz.y > 0.0:
			for w: Dictionary in page.get_text_data():
				var r: Rect2 = w["rect"]
				if str(w["text"]).strip_edges() != "" and r.has_area():
					out.append([str(w["text"]).strip_edges(), Rect2(r.position / sz, r.size / sz)])
	return out


static func close_doc(global_path: String) -> void:
	if load("res://pdf_parts.gd").copy_of(global_path) != "":
		Jobs.run(load("res://pdf_parts.gd").drop.bind(global_path))
	load("res://pdf_twins.gd").forget(global_path)
	_pdf_mutex.lock()
	_docs.erase(global_path)
	_ios_sizes.erase(global_path)
	_ios_open.erase(global_path)
	_outline_cache.erase(global_path)
	_forget_parts(global_path)
	_pdf_mutex.unlock()
	if not ClassDB.class_exists("PDFDocument") and IOSBridge.is_available():
		IOSBridge.pdf_close(global_path)


static func close_docs_under(global_dir_prefix: String) -> void:
	var pref := global_dir_prefix.simplify_path()
	if pref.is_empty():
		return
	var pref_slash := pref if pref.ends_with("/") else (pref + "/")
	var matched: Array[String] = []
	_pdf_mutex.lock()
	for k in _docs.keys():
		var ks := str(k).simplify_path()
		if ks == pref or ks.begins_with(pref_slash):
			matched.append(str(k))
	# The iPad keeps its files open on the other side, here it only says which ones it was asked about.
	for k: String in _ios_open:
		var ks := k.simplify_path()
		if (ks == pref or ks.begins_with(pref_slash)) and not matched.has(k):
			matched.append(k)
	for k in matched:
		_docs.erase(k)
		_ios_open.erase(k)
		_forget_parts(k)
	_ios_sizes.clear()
	_outline_cache.clear()
	_pdf_mutex.unlock()
	for k in matched:
		load("res://pdf_twins.gd").forget(k)
	if not ClassDB.class_exists("PDFDocument") and IOSBridge.is_available():
		for k in matched:
			IOSBridge.pdf_close(k)


static func _forget_parts(global_path: String) -> void:
	for d: Dictionary in [_singles, _whole_only]:
		for k: String in d.keys():
			if k.begins_with(global_path + "|"):
				d.erase(k)


static func clear_static_caches() -> void:
	_pdf_mutex.lock()
	var keys := _docs.keys() + _ios_open.keys()
	_docs.clear()
	_ios_open.clear()
	_singles.clear()
	_ios_sizes.clear()
	_outline_cache.clear()
	_whole_only.clear()
	_rx_mutex.lock()
	_rx_cache.clear()
	_rx_mutex.unlock()
	_pdf_mutex.unlock()
	if not ClassDB.class_exists("PDFDocument") and IOSBridge.is_available():
		for k in keys:
			IOSBridge.pdf_close(str(k))


static func page_count(global_path: String) -> int:
	if ClassDB.class_exists("PDFDocument"):
		return _locked(_count_unlocked.bind(global_path))
	if IOSBridge.is_available():
		_note_open(global_path)
		return IOSBridge.pdf_page_count(global_path)
	return 0


static func get_all_page_sizes(global_path: String) -> PackedVector2Array:
	if ClassDB.class_exists("PDFDocument"):
		return _locked(_sizes_unlocked.bind(global_path))
	if IOSBridge.is_available():
		_note_open(global_path)
		return IOSBridge.pdf_page_sizes(global_path)
	return PackedVector2Array()

## scale is relative to the page's natural size (1.0 = 1px per PDF point)
## twice: up to how many pixels it gets drawn at twice the size first
static func render_page(global_path: String, page_index: int, scale: float, twice := 0.0) -> Image:
	if ClassDB.class_exists("PDFDocument"):
		var got: Array = _locked(_draw_unlocked.bind(global_path, page_index, scale, twice if twice > 0.0 else _twice()))
		var img: Image = got[0]
		if got[1] and img != null and not img.is_empty():
			img.shrink_x2()
		return img
	if IOSBridge.is_available():
		_pdf_mutex.lock()
		var known: Variant = _ios_sizes.get(global_path)
		_pdf_mutex.unlock()
		if known == null:
			_note_open(global_path)
			known = IOSBridge.pdf_page_sizes(global_path)
			if not (known as PackedVector2Array).is_empty():    # otherwise there was no answer in time
				_pdf_mutex.lock()
				_ios_sizes[global_path] = known
				_pdf_mutex.unlock()
		var sizes: PackedVector2Array = known
		return IOSBridge.pdf_render_page(global_path, page_index, _bearable(scale, sizes[page_index]) if page_index >= 0 and page_index < sizes.size() else scale)
	return null

static var _ios_sizes := {}              # path: the sizes of its pages
static var _ios_open := {}               # paths the iPad was asked about, and may have open


static func _note_open(global_path: String) -> void:
	_pdf_mutex.lock()
	_ios_open[global_path] = true
	_pdf_mutex.unlock()


## The words on a page in reading order: [text, Rect2], places from 0 to 1 across the page.
static func page_words(global_path: String, page_index: int) -> Array:
	var out: Array = []
	if ClassDB.class_exists("PDFDocument"):
		out = _locked(_words_unlocked.bind(global_path, page_index))
	elif IOSBridge.is_available():
		out = IOSBridge.pdf_page_words(global_path, page_index)
	return _join_accents(out)


# Some PDFs draw the dots of an ä as a sign of their own. Puts them back on their letter.
static func _join_accents(words: Array) -> Array:
	var out: Array = []
	var loose: Array = []
	for w: Array in words:
		(loose if w[0] in ["¨", "´", "`", "ˆ", "¸", "˜", "\u0308"] else out).append(w)
	for w: Array in out:
		if "¨" in w[0]:
			for i in 6:
				w[0] = (w[0] as String).replace("¨" + "aouAOU"[i], "äöüÄÖÜ"[i]).replace("aouAOU"[i] + "¨", "äöüÄÖÜ"[i])
	for a: Array in loose:
		var r: Rect2 = a[1]
		var mid := r.get_center().x
		for w: Array in out:
			var q: Rect2 = w[1]
			if mid < q.position.x or mid > q.end.x or r.position.y > q.end.y or r.end.y < q.position.y - q.size.y * 0.5:
				continue
			var t: String = w[0]
			var spot := (mid - q.position.x) / maxf(q.size.x, 0.0001) * t.length() - 0.5
			var pairs: Dictionary = {"¨": "aäoöuüAÄOÖUÜeëiï", "\u0308": "aäoöuüAÄOÖUÜeëiï", "´": "eéaáoóuúiíEÉ", "`": "eèaàoòuùAÀEÈ", "ˆ": "eêaâoôuûiî", "¸": "cçCÇ", "˜": "nñaãoõ"}
			var with: String = pairs[a[0]]
			var best := -1
			for i in t.length():
				var p := with.find(t[i])
				if p >= 0 and p % 2 == 0 and absf(i - spot) < 2.2 and (best < 0 or absf(i - spot) < absf(best - spot)):
					best = i
			if best >= 0:
				w[0] = t.left(best) + with[with.find(t[best]) + 1] + t.substr(best + 1)
				w[1] = q.merge(r)
				break
	return out


static func _pdf_thumbs_dir() -> String:
	return "user://.pdf_thumbs"


static func _ensure_pdf_thumbs_dir() -> String:
	var tdir := _pdf_thumbs_dir()
	if not _thumb_dir_ready:
		_pdf_mutex.lock()
		if not DirAccess.dir_exists_absolute(tdir):
			DirAccess.make_dir_recursive_absolute(tdir)
		var cutoff := int(Time.get_unix_time_from_system()) - 90 * 86400
		var keep: Array[Array] = []
		var total := 0
		for f in DirAccess.get_files_at(tdir):
			if f.begins_with("."):
				continue
			var fp := tdir.path_join(f)
			if f.ends_with(".jpg"):
				DirAccess.remove_absolute(fp)
				continue
			var mt := int(FileAccess.get_modified_time(fp))
			if mt > 0 and mt < cutoff:
				DirAccess.remove_absolute(fp)
				continue
			var fa := FileAccess.open(fp, FileAccess.READ)
			var sz := fa.get_length() if fa != null else 0
			total += sz
			keep.append([mt, sz, fp])
		const MAX_THUMBS_BYTES := 128 * 1024 * 1024
		if total > MAX_THUMBS_BYTES:
			keep.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
			for e in keep:
				if total <= MAX_THUMBS_BYTES:
					break
				DirAccess.remove_absolute(str(e[2]))
				total -= int(e[1])
		_thumb_dir_ready = true
		_pdf_mutex.unlock()
	return tdir


static func get_thumb_cache_path(global_path: String, page_index: int, mtime_override: int = -1) -> String:
	var gp := ProjectSettings.globalize_path(global_path)
	var mtime := mtime_override if mtime_override >= 0 else (int(FileAccess.get_modified_time(gp)) if FileAccess.file_exists(gp) else 0)
	var key := ("4|%s|%d|%d|%.2f" % [gp, mtime, page_index, THUMB_SCALE]).md5_text()
	return "%s/%s.webp" % [_pdf_thumbs_dir(), key]


static func save_thumb_image(global_path: String, page_index: int, img: Image) -> void:
	if img == null or img.is_empty():
		return
	var tdir := _ensure_pdf_thumbs_dir()
	var cp := get_thumb_cache_path(global_path, page_index)
	var cp_gp := ProjectSettings.globalize_path(cp)
	var tmp_gp := ProjectSettings.globalize_path("%s/.tmp_%d_%d.webp" % [tdir, page_index, OS.get_thread_caller_id()])
	# Without loss: JPEG leaves specks around letters and lines around photos, which show in dark mode
	if img.save_webp(tmp_gp) == OK:
		if FileAccess.file_exists(cp_gp):
			DirAccess.remove_absolute(cp_gp)
		if DirAccess.rename_absolute(tmp_gp, cp_gp) != OK:
			DirAccess.remove_absolute(tmp_gp)


static func load_cached_thumb_image(global_path: String, page_index: int, mtime_override: int = -1) -> Image:
	var cp := get_thumb_cache_path(global_path, page_index, mtime_override)
	if not FileAccess.file_exists(cp):
		return null
	var img := Image.load_from_file(ProjectSettings.globalize_path(cp))
	if img != null and not img.is_empty():
		return img
	return null


static func load_or_render_thumb_image(global_path: String, page_index: int) -> Image:
	var cached := load_cached_thumb_image(global_path, page_index)
	if cached != null:
		return cached
	var img := render_page(global_path, page_index, THUMB_SCALE)
	if img != null and not img.is_empty():
		save_thumb_image(global_path, page_index, img)
	return img


## Returns {"thumb": ImageTexture, "size": Vector2 (page size in points)}
static func render_thumb(global_path: String, page_index: int) -> Dictionary:
	var img := load_or_render_thumb_image(global_path, page_index)
	if img == null or img.is_empty():
		return {}
	var sizes := get_all_page_sizes(global_path)
	return {
		"thumb": NoteImage.make_mipmapped_texture(img),
		"size": sizes[page_index] if page_index >= 0 and page_index < sizes.size() else Vector2(img.get_width(), img.get_height()) / THUMB_SCALE,
	}
	
## Checks if the native PDFium GDExtension or iOS CoreGraphics PDF renderer is active
static func is_pdfium_available() -> bool:
	return ClassDB.class_exists("PDFDocument") or IOSBridge.is_available()

static func render_pdf_to_images(pdf_global_path: String) -> Array[Image]:
	return fallback_render_pdf_to_images(pdf_global_path)

## Loads a single PDF page texture directly using PDFium
#static func load_pdf_page_texture(pdf_path: String, page_index: int, render_scale: float = 1.5) -> ImageTexture:
	#var global_path := ProjectSettings.globalize_path(pdf_path)
	#if not FileAccess.file_exists(global_path):
		#return null
#
	#if is_pdfium_available():
		#var doc = ClassDB.instantiate("PDFDocument")
		#if doc.load_from_file(global_path) == OK:
			#if page_index >= 0 and page_index < doc.get_page_count():
				#var page = doc.get_page(page_index)
				#var img: Image = page.render_to_image(render_scale)
				#if img != null and not img.is_empty():
					#return ImageTexture.create_from_image(img)
#
	## Fallback: check if pre-rendered webp page exists
	#var fallback_webp := pdf_path.get_basename() + "_pages/page_%04d.webp" % (page_index + 1)
	#if FileAccess.file_exists(fallback_webp):
		#var img := Image.load_from_file(fallback_webp)
		#if img != null:
			#return ImageTexture.create_from_image(img)
#
	#return null


## Retrieves page count (takes milliseconds)
static func get_pdf_page_count(pdf_global_path: String) -> int:
	return page_count(pdf_global_path)

#static func get_pdf_page_info(pdf_global_path: String) -> Array[Vector2]:
	#var page_sizes: Array[Vector2] = []
	#if is_pdfium_available():
		#var doc = ClassDB.instantiate("PDFDocument")
		#if doc.load_from_file(pdf_global_path) == OK:
			#for i in range(doc.get_page_count()):
				#var p = doc.get_page(i)
				#var img: Image = p.render_to_image(1.0)
				#if img != null:
					#page_sizes.append(Vector2(img.get_width(), img.get_height()))
	#return page_sizes

## Fallback rendering engine for systems without PDFium installed
static func fallback_render_pdf_to_images(pdf_global_path: String) -> Array[Image]:
	var result_images: Array[Image] = []
	var os_name := OS.get_name()
	if os_name in ["Android", "iOS", "Web"]:
		return result_images
	var temp_dir := OS.get_user_data_dir() + "/temp_pdf_render"
	if not DirAccess.dir_exists_absolute(temp_dir):
		DirAccess.make_dir_recursive_absolute(temp_dir)

	var success := false
	if os_name == "Windows":
		success = _render_windows_native(pdf_global_path, temp_dir)
	if not success:
		success = _render_pdftoppm(pdf_global_path, temp_dir)

	if DirAccess.dir_exists_absolute(temp_dir):
		var dir := DirAccess.open(temp_dir)
		if dir != null:
			var files: Array[String] = []
			for f in dir.get_files():
				if f.ends_with(".png"):
					files.append(f)
			files.sort()
			for f in files:
				var p := temp_dir + "/" + f
				var img := Image.load_from_file(p)
				if img != null:
					result_images.append(img)
				DirAccess.remove_absolute(p)
	return result_images


static func _render_windows_native(pdf_path: String, out_dir: String) -> bool:
	var script := """
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$asTaskGeneric = [System.WindowsRuntimeSystemExtensions].GetMethods() | ? { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' }[0]
function Await($t, $r) { $asTask = $asTaskGeneric.MakeGenericMethod($r); $net = $asTask.Invoke($null, @($t)); $net.Wait(-1) | Out-Null; $net.Result }
[Windows.Storage.StorageFile, Windows.Storage, ContentType=WindowsRuntime] | Out-Null
[Windows.Data.Pdf.PdfDocument, Windows.Data.Pdf, ContentType=WindowsRuntime] | Out-Null
$f = Await ([Windows.Storage.StorageFile]::GetFileFromPathAsync('%s')) ([Windows.Storage.StorageFile])
$d = Await ([Windows.Data.Pdf.PdfDocument]::LoadFromFileAsync($f)) ([Windows.Data.Pdf.PdfDocument])
for ($i=0; $i -lt $d.PageCount; $i++) {
    $p = $d.GetPage($i)
    $s = [Windows.Storage.Streams.InMemoryRandomAccessStream]::new()
    $opt = [Windows.Data.Pdf.PdfPageRenderOptions]::new()
    $opt.DestinationWidth = [uint32]($p.Size.Width * 1.5)
    Await ($p.RenderToStreamAsync($s, $opt)) ([System.Object]) | Out-Null
	$out = Join-Path '%s' ('page_{0:D4}.png' -f ($i+1))
    $fs = [System.IO.File]::Create($out); $s.AsStream().CopyTo($fs); $fs.Close(); $s.Dispose(); $p.Dispose()
}
""" % [pdf_path.replace("\\", "\\\\"), out_dir.replace("\\", "\\\\")]

	var ps_file := out_dir + "/render.ps1"
	var f := FileAccess.open(ps_file, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(script)
	f.close()

	var out: Array = []
	var code := OS.execute("powershell.exe", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ps_file], out, true)
	DirAccess.remove_absolute(ps_file)
	return code == 0


static func _render_pdftoppm(pdf_path: String, out_dir: String) -> bool:
	var out: Array = []
	return OS.execute("pdftoppm", ["-png", "-r", "120", pdf_path, out_dir + "/page"], out, true) == 0


# ---------------------------------------------------------------- PDF Outline / TOC Extraction

static func get_outline(global_path: String) -> Array:
	if global_path.is_empty():
		return []
	var gp := ProjectSettings.globalize_path(global_path)
	_pdf_mutex.lock()
	var had: Variant = _outline_cache.get(gp)
	_pdf_mutex.unlock()
	if had != null:
		return had
	if not FileAccess.file_exists(gp):
		return []    # may still come along with the sync
	var items: Array = []
	if IOSBridge.is_available():
		items = IOSBridge.pdf_outline(gp)
	if items.is_empty():
		items = _parse_pdf_outline_gdscript(gp)
	_pdf_mutex.lock()
	_outline_cache[gp] = items
	_pdf_mutex.unlock()
	return items


static func peek_pdf_title(global_path: String) -> String:
	if global_path.is_empty():
		return ""
	var gp := ProjectSettings.globalize_path(global_path)
	if not FileAccess.file_exists(gp):
		return ""
	var f := FileAccess.open(gp, FileAccess.READ)
	if f == null:
		return ""
	var file_len := f.get_length()
	if file_len < 32:
		f.close()
		return ""
	var hdr := f.get_buffer(5).get_string_from_ascii()
	if not hdr.begins_with("%PDF-"):
		f.close()
		return ""
	var tail_sz := mini(4096, file_len)
	f.seek(file_len - tail_sz)
	var tail_txt := _bytes_to_safe_ascii(f.get_buffer(tail_sz))
	var info_id := _pdf_ref_for_key(tail_txt, "Info")
	var startxref_off := -1
	var sx_all := _get_rx("startxref\\s+(\\d+)").search_all(tail_txt)
	if not sx_all.is_empty():
		startxref_off = int(sx_all[-1].get_string(1))
	if startxref_off < 0 or startxref_off >= file_len:
		f.close()
		return ""
	var ctx := {
		"file": f,
		"file_len": file_len,
		"xref": {},
		"obj_cache": {},
		"objstm_loaded": {},
		"root_id": -1
	}
	_load_xref_chain(ctx, startxref_off, {})
	if info_id <= 0:
		var back_sz := mini(2048, file_len - startxref_off)
		if back_sz > 0:
			f.seek(startxref_off)
			var x_txt := _bytes_to_safe_ascii(f.get_buffer(back_sz))
			info_id = _pdf_ref_for_key(x_txt, "Info")
	var title := ""
	if info_id > 0:
		var info_bytes := _pdf_get_obj_bytes(ctx, info_id)
		if not info_bytes.is_empty():
			title = _decode_pdf_title_bytes(info_bytes, ctx)
	f.close()
	return title.strip_edges()


static var _rx_mutex := Mutex.new()


static func _get_rx(pattern: String) -> RegEx:
	# Links are read in the background, so two threads may ask at once.
	_rx_mutex.lock()
	var rx: RegEx = _rx_cache.get(pattern, null)
	if rx == null:
		rx = RegEx.new()
		rx.compile(pattern)
		_rx_cache[pattern] = rx
	_rx_mutex.unlock()
	return rx


## Opens a PDF for reading its structure: {ctx, catalog, pages (object numbers), index (object number: page), dests}
static func open_basics(global_path: String) -> Dictionary:
	var f := FileAccess.open(global_path, FileAccess.READ)
	if f == null:
		return {}
	var file_len := f.get_length()
	if file_len < 32:
		f.close()
		return {}

	var ctx := {
		"file": f,
		"file_len": file_len,
		"xref": {},        # obj_num -> [type, field1, field2]
		"obj_cache": {},   # obj_num -> PackedByteArray
		"objstm_loaded": {},
		"root_id": -1,
		"dest_y": {}
	}

	# 1. Read startxref from tail of file and parse XRef table/stream chain (with /Prev & /XRefStm)
	var tail_sz := mini(4096, file_len)
	f.seek(file_len - tail_sz)
	var tail_txt := _bytes_to_safe_ascii(f.get_buffer(tail_sz))
	var startxref_off := -1
	var sx_all := _get_rx("startxref\\s+(\\d+)").search_all(tail_txt)
	if not sx_all.is_empty():
		startxref_off = int(sx_all[-1].get_string(1))

	if startxref_off >= 0 and startxref_off < file_len:
		_load_xref_chain(ctx, startxref_off, {})

	# Fallback for simple/synthetic PDFs without an xref table
	if int(ctx["root_id"]) <= 0 or (ctx["xref"] as Dictionary).is_empty():
		if file_len <= 2 * 1024 * 1024:
			f.seek(0)
			var all_bytes := f.get_buffer(file_len)
			var all_txt := _bytes_to_safe_ascii(all_bytes)
			for m in _get_rx("(?m)(?:^|\\r|\\n)(\\d+)\\s+\\d+\\s+obj\\b").search_all(all_txt):
				var onum := int(m.get_string(1))
				var s_pos := m.get_end()
				var e_pos := all_txt.find("endobj", s_pos)
				if e_pos != -1:
					var bslice := all_bytes.slice(s_pos, e_pos)
					ctx["obj_cache"][onum] = bslice
					var btxt := all_txt.substr(s_pos, mini(512, e_pos - s_pos))
					if btxt.find("/Catalog") != -1 and (btxt.find("/Outlines") != -1 or btxt.find("/Pages") != -1):
						ctx["root_id"] = onum

	var root_id: int = int(ctx["root_id"])
	if root_id <= 0:
		f.close()
		return {}

	var catalog_bytes := _pdf_get_obj_bytes(ctx, root_id)
	if catalog_bytes.is_empty():
		f.close()
		return {}
	var catalog_txt := _bytes_to_safe_ascii(catalog_bytes)


	# 2. Map page object numbers -> 0-based page index via /Pages tree
	var page_obj_to_idx := {}
	var order: Array[int] = []
	var pages_id := _pdf_ref_for_key(catalog_txt, "Pages")
	if pages_id > 0:
		var page_order: Array[int] = []
		_collect_pdf_page_ids_ctx(ctx, pages_id, page_order, {})
		for i in range(page_order.size()):
			page_obj_to_idx[page_order[i]] = i
		order = page_order

	# 3. Collect named destinations (/Dests and /Names -> /Dests)
	var named_dests := {}
	var dests_id := _pdf_ref_for_key(catalog_txt, "Dests")
	if dests_id > 0:
		_collect_named_dests_from_dict(_bytes_to_safe_ascii(_pdf_get_obj_bytes(ctx, dests_id)), named_dests)
	var names_id := _pdf_ref_for_key(catalog_txt, "Names")
	if names_id > 0:
		var nd_id := _pdf_ref_for_key(_bytes_to_safe_ascii(_pdf_get_obj_bytes(ctx, names_id)), "Dests")
		if nd_id > 0:
			_collect_name_tree_dests_ctx(ctx, nd_id, named_dests, {})

	return {"ctx": ctx, "catalog": catalog_txt, "pages": order, "index": page_obj_to_idx, "dests": named_dests}


static func _parse_pdf_outline_gdscript(global_path: String) -> Array:
	var b := open_basics(global_path)
	if b.is_empty():
		return []
	var ctx: Dictionary = b["ctx"]
	var f: FileAccess = ctx["file"]
	var catalog_txt: String = b["catalog"]
	var page_obj_to_idx: Dictionary = b["index"]
	var named_dests: Dictionary = b["dests"]
	var outlines_id := _pdf_ref_for_key(catalog_txt, "Outlines")
	var outlines_txt := ""
	if outlines_id > 0:
		var outlines_bytes := _pdf_get_obj_bytes(ctx, outlines_id)
		outlines_txt = _bytes_to_safe_ascii(outlines_bytes)
	else:
		var inl := _get_rx("/Outlines\\s*<<").search(catalog_txt)
		if inl != null:
			outlines_txt = catalog_txt.substr(inl.get_start())
	if outlines_txt.is_empty():
		f.close()
		return []

	# 4. Traverse outline tree from /Outlines -> /First
	var out_items: Array = []
	var first_id := _pdf_ref_for_key(outlines_txt, "First")
	if first_id > 0:
		_walk_pdf_outline_ctx(ctx, first_id, 0, page_obj_to_idx, named_dests, out_items, {})
	f.close()
	return out_items


## The links of a page: [[Rect2 0..1, address or page number (int) or null, how far down the page 0..1,
## how thick its box is as a part of the page width, color of the box]]
## `more` gets "others" when there are notes, highlights and the like on the page as well.
static func page_links(b: Dictionary, page: int, more := {}) -> Array:
	var out: Array = []
	var order: Array = b["pages"]
	if page < 0 or page >= order.size():
		return out
	var ctx: Dictionary = b["ctx"]
	var body := _bytes_to_safe_ascii(_pdf_get_obj_bytes(ctx, order[page]))
	var refs := ""
	var at := body.find("/Annots")
	if at == -1:
		return out
	var ref := _pdf_ref_for_key(body, "Annots")
	refs = _bytes_to_safe_ascii(_pdf_get_obj_bytes(ctx, ref)) if ref > 0 else body.substr(at)
	var close := refs.find("]")
	if close > 0:
		refs = refs.left(close)
	var box := _page_box(ctx, order[page])
	if not box.has_area():
		return out
	var turn := int(_inherited(ctx, order[page], "/Rotate\\s+(-?\\d+)").trim_prefix("+")) if _inherited(ctx, order[page], "/Rotate\\s+(-?\\d+)") != "" else 0
	for m in _get_rx("(\\d+)\\s+\\d+\\s+R").search_all(refs):
		var a := _bytes_to_safe_ascii(_pdf_get_obj_bytes(ctx, int(m.get_string(1))))
		if a.find("/Link") == -1:
			more["others"] = true
			continue
		var rm := _get_rx("/Rect\\s*\\[\\s*([-\\d.]+)\\s+([-\\d.]+)\\s+([-\\d.]+)\\s+([-\\d.]+)").search(a)
		if rm == null:
			continue
		var p := Vector2(float(rm.get_string(1)), float(rm.get_string(2)))
		var q := Vector2(float(rm.get_string(3)), float(rm.get_string(4)))
		var r := Rect2(p.min(q), (q - p).abs())
		var u := Rect2((r.position.x - box.position.x) / box.size.x, (box.end.y - r.end.y) / box.size.y, r.size.x / box.size.x, r.size.y / box.size.y)
		match posmod(turn, 360):
			90: u = Rect2(1.0 - u.end.y, u.position.x, u.size.y, u.size.x)
			180: u = Rect2(1.0 - u.end.x, 1.0 - u.end.y, u.size.x, u.size.y)
			270: u = Rect2(u.position.y, 1.0 - u.end.x, u.size.y, u.size.x)
		var line := _link_box(a)
		line[0] /= box.size.x if posmod(turn, 180) == 0 else box.size.y
		var act := a
		var act_id := _pdf_ref_for_key(a, "A")
		if act_id > 0:
			act = _bytes_to_safe_ascii(_pdf_get_obj_bytes(ctx, act_id))
		var um := _get_rx("/URI\\s*\\(((?:\\\\.|[^\\\\)])*)\\)").search(act)
		if um != null:
			var url := um.get_string(1).replace("\\(", "(").replace("\\)", ")").replace("\\\\", "\\").strip_edges()
			if url != "":
				out.append([u, url, 0.0] + line)
			continue
		var to := _resolve_outline_page_ctx(ctx, a, b["index"], b["dests"])
		out.append(([u, to, _dest_down(ctx, a + " " + act, b, to)] if to >= 0 else [u, null, 0.0]) + line)
	return out


# How the box around a link looks: [thickness, color], 0 for none
static func _link_box(a: String) -> Array:
	var cm := _get_rx("/C\\s*\\[([^\\]]*)\\]").search(a)
	var n := cm.get_string(1).split(" ", false) if cm != null else PackedStringArray()
	if n.is_empty():
		return [0.0, Color.BLACK]
	var wide := 1.0
	var bm := _get_rx("/Border\\s*\\[\\s*[-\\d.]+\\s+[-\\d.]+\\s+([-\\d.]+)").search(a)
	if bm != null:
		wide = float(bm.get_string(1))
	var wm := _get_rx("/BS\\s*<<[^>]*/W\\s+([\\d.]+)").search(a)
	if wm != null:
		wide = float(wm.get_string(1))
	var col := Color.BLACK
	match n.size():
		1: col = Color(float(n[0]), float(n[0]), float(n[0]))
		3: col = Color(float(n[0]), float(n[1]), float(n[2]))
		4:
			var k := 1.0 - float(n[3])
			col = Color((1.0 - float(n[0])) * k, (1.0 - float(n[1])) * k, (1.0 - float(n[2])) * k)
	return [clampf(wide, 0.0, 12.0), col]


# Something a page has itself or takes over from the group of pages it is in
static func _inherited(ctx: Dictionary, id: int, pattern: String) -> String:
	for i in 12:
		var body := _bytes_to_safe_ascii(_pdf_get_obj_bytes(ctx, id))
		var m := _get_rx(pattern).search(body)
		if m != null:
			return m.get_string(1)
		id = _pdf_ref_for_key(body, "Parent")
		if id <= 0:
			break
	return ""


static func _page_box(ctx: Dictionary, id: int) -> Rect2:
	for key: String in ["CropBox", "MediaBox"]:
		var n := _inherited(ctx, id, "/%s\\s*\\[([^\\]]+)\\]" % key).split(" ", false)
		if n.size() >= 4:
			var a := Vector2(float(n[0]), float(n[1]))
			var b := Vector2(float(n[2]), float(n[3]))
			return Rect2(a.min(b), (b - a).abs())
	return Rect2(0, 0, 612, 792)


# How far down the page a link leads
static func _dest_down(ctx: Dictionary, body: String, b: Dictionary, page: int) -> float:
	var y := NAN
	var m := _get_rx("/XYZ\\s+(?:[-\\d.]+|null)\\s+([-\\d.]+)|/FitB?H\\s+([-\\d.]+)").search(body)
	if m != null:
		y = float(m.get_string(1) if m.get_string(1) != "" else m.get_string(2))
	else:
		var n := _get_rx("/(?:D|Dest)\\s*(?:\\(([^)]*)\\)|/([^\\s/<>\\[\\]()]+))").search(body)
		if n != null:
			y = float(ctx["dest_y"].get(n.get_string(1) if n.get_string(1) != "" else n.get_string(2), NAN))
	if is_nan(y):
		return 0.0
	var box := _page_box(ctx, b["pages"][page])
	return clampf((box.end.y - y) / box.size.y, 0.0, 1.0)


static func _bytes_to_safe_ascii(b: PackedByteArray) -> String:
	if b.is_empty():
		return ""
	if b.find(0) == -1:
		return b.get_string_from_ascii()
	var cp := b.duplicate()
	for i in range(cp.size()):
		var v := cp[i]
		if v == 0 or v >= 128:
			cp[i] = 32
	return cp.get_string_from_ascii()


static func _find_ascii_in_bytes(buf: PackedByteArray, needle_str: String, from_pos: int = 0) -> int:
	if buf.find(0) == -1:
		return buf.get_string_from_ascii().find(needle_str, from_pos)
	var needle := needle_str.to_ascii_buffer()
	var nlen := needle.size()
	var blen := buf.size()
	if nlen == 0 or from_pos + nlen > blen:
		return -1
	var first_b := needle[0]
	var limit := blen - nlen
	var i := maxi(0, from_pos)
	while i <= limit:
		if buf[i] == first_b:
			var ok := true
			for k in range(1, nlen):
				if buf[i + k] != needle[k]:
					ok = false
					break
			if ok:
				return i
		i += 1
	return -1


## Unpacks a part of a file. Not with decompress_dynamic: that never comes to an end when a single byte
## follows the data, and many PDFs have a line break there. This one also saves what it can of damaged data.
static func unpack(raw: PackedByteArray, most := 64 << 20) -> PackedByteArray:
	var out := PackedByteArray()
	var z := StreamPeerGZIP.new()
	if raw.is_empty() or z.start_decompression(true, 1 << 17) != OK:
		return out
	var at := 0
	while at < raw.size() and out.size() < most:
		var put: Array = z.put_partial_data(raw.slice(at, at + (1 << 14)))
		if put[0] != OK:
			break
		at += int(put[1])
		var ready := z.get_available_bytes()
		if ready > 0:
			out.append_array(z.get_data(ready)[1])
		elif int(put[1]) == 0:
			break
	return out


static func _load_xref_chain(ctx: Dictionary, offset: int, visited: Dictionary) -> void:
	if offset < 0 or offset >= int(ctx["file_len"]) or visited.has(offset) or visited.size() > 150:
		return
	visited[offset] = true
	var f: FileAccess = ctx["file"]
	var file_len: int = int(ctx["file_len"])
	f.seek(offset)
	var peek := _bytes_to_safe_ascii(f.get_buffer(mini(32, file_len - offset))).strip_edges()
	if peek.begins_with("xref"):
		_parse_classic_xref_table(ctx, offset, visited)
	else:
		_parse_xref_stream(ctx, offset, visited)


static func _parse_classic_xref_table(ctx: Dictionary, offset: int, visited: Dictionary) -> void:
	var f: FileAccess = ctx["file"]
	var file_len: int = int(ctx["file_len"])
	var xref: Dictionary = ctx["xref"]
	f.seek(offset)
	var chunk_sz := mini(512 * 1024, file_len - offset)
	var buf := f.get_buffer(chunk_sz)
	var txt := buf.get_string_from_ascii()
	while txt.find("trailer") == -1 and offset + buf.size() < file_len and buf.size() < 4 * 1024 * 1024:
		var more := f.get_buffer(mini(512 * 1024, file_len - (offset + buf.size())))
		if more.is_empty():
			break
		buf.append_array(more)
		txt = buf.get_string_from_ascii()

	var tr_pos := txt.find("trailer")
	var table_txt := txt.substr(0, tr_pos) if tr_pos != -1 else txt
	var lines := table_txt.replace("\r\n", "\n").replace("\r", "\n").split("\n", false)
	var cur_obj := -1
	var rem := 0
	for raw_ln in lines:
		var ln := raw_ln.strip_edges()
		if ln.is_empty() or ln == "xref":
			continue
		if rem > 0:
			if ln.length() >= 18 and ln[17] == "n":
				if not xref.has(cur_obj):
					xref[cur_obj] = [1, ln.substr(0, 10).to_int(), ln.substr(11, 5).to_int()]
				cur_obj += 1
				rem -= 1
			elif ln.length() >= 18 and ln[17] == "f":
				cur_obj += 1
				rem -= 1
			else:
				var parts := ln.split(" ", false)
				if parts.size() >= 3 and parts[0].is_valid_int():
					if parts[2] == "n" and not xref.has(cur_obj):
						xref[cur_obj] = [1, int(parts[0]), int(parts[1])]
					cur_obj += 1
					rem -= 1
		else:
			var hdr_p := ln.split(" ", false)
			if hdr_p.size() >= 2 and hdr_p[0].is_valid_int() and hdr_p[1].is_valid_int():
				cur_obj = int(hdr_p[0])
				rem = int(hdr_p[1])

	if tr_pos != -1:
		var tr_tail := txt.substr(tr_pos, mini(2048, txt.length() - tr_pos))
		if int(ctx["root_id"]) <= 0:
			var rid := _pdf_ref_for_key(tr_tail, "Root")
			if rid > 0:
				ctx["root_id"] = rid
		var xstm := _pdf_int_for_key(tr_tail, "XRefStm")
		if xstm > 0:
			_load_xref_chain(ctx, xstm, visited)
		var prev := _pdf_int_for_key(tr_tail, "Prev")
		if prev > 0:
			_load_xref_chain(ctx, prev, visited)


static func _parse_xref_stream(ctx: Dictionary, offset: int, visited: Dictionary) -> void:
	var f: FileAccess = ctx["file"]
	var file_len: int = int(ctx["file_len"])
	var xref: Dictionary = ctx["xref"]
	f.seek(offset)
	# The list of numbers in it can be long.
	var hdr_buf := f.get_buffer(mini(1 << 16, file_len - offset))
	var st_rel := _find_ascii_in_bytes(hdr_buf, "stream", 0)
	if st_rel == -1:
		return
	var hdr_txt := _bytes_to_safe_ascii(hdr_buf.slice(0, st_rel)).replace("\r", " ").replace("\n", " ").replace("\t", " ")
	if int(ctx["root_id"]) <= 0:
		var rid := _pdf_ref_for_key(hdr_txt, "Root")
		if rid > 0:
			ctx["root_id"] = rid
	var length_val := _pdf_int_for_key(hdr_txt, "Length")
	var xlen_ref := _pdf_ref_for_key(hdr_txt, "Length")
	if xlen_ref > 0:
		var xlt := _bytes_to_safe_ascii(_pdf_get_obj_bytes(ctx, xlen_ref)).strip_edges()
		if xlt.is_valid_int():
			length_val = int(xlt)
	if length_val <= 0:
		return
	var abs_s := offset + st_rel + 6
	f.seek(abs_s)
	var b0 := f.get_8()
	if b0 == 13:
		abs_s += 1
		if f.get_8() == 10:
			abs_s += 1
	elif b0 == 10:
		abs_s += 1
	f.seek(abs_s)
	var stream_bytes := f.get_buffer(mini(length_val, file_len - abs_s))
	if hdr_txt.find("/FlateDecode") != -1:
		stream_bytes = unpack(stream_bytes)
	if stream_bytes.is_empty():
		return

	# Parse /W [w0 w1 w2]
	var w_vals: Array[int] = []
	var w_pos := hdr_txt.find("/W")
	if w_pos != -1:
		var lb := hdr_txt.find("[", w_pos)
		var rb := hdr_txt.find("]", lb) if lb != -1 else -1
		if lb != -1 and rb != -1:
			for tok in hdr_txt.substr(lb + 1, rb - lb - 1).split(" ", false):
				if tok.is_valid_int():
					w_vals.append(int(tok))
	if w_vals.size() < 3:
		return
	var w0 := w_vals[0]
	var w1 := w_vals[1]
	var w2 := w_vals[2]
	var row_bytes := w0 + w1 + w2
	if row_bytes <= 0:
		return

	# Decode PNG predictor if /Predictor >= 10
	var predictor := _pdf_int_for_key(hdr_txt, "Predictor")
	if predictor >= 10:
		var cols := _pdf_int_for_key(hdr_txt, "Columns")
		if cols <= 0:
			cols = row_bytes
		stream_bytes = _decode_png_predictor(stream_bytes, cols)

	# Parse /Index [start count ...] or default [0 Size]
	var ranges: Array = []
	var idx_pos := hdr_txt.find("/Index")
	if idx_pos != -1:
		var lb := hdr_txt.find("[", idx_pos)
		var rb := hdr_txt.find("]", lb) if lb != -1 else -1
		if lb != -1 and rb != -1:
			var toks := hdr_txt.substr(lb + 1, rb - lb - 1).split(" ", false)
			var ti := 0
			while ti + 1 < toks.size():
				if toks[ti].is_valid_int() and toks[ti + 1].is_valid_int():
					ranges.append([int(toks[ti]), int(toks[ti + 1])])
					ti += 2
				else:
					ti += 1
	if ranges.is_empty():
		var sz_val := _pdf_int_for_key(hdr_txt, "Size")
		if sz_val > 0:
			ranges.append([0, sz_val])

	var cursor := 0
	var slen := stream_bytes.size()
	for rng in ranges:
		var start_num: int = rng[0]
		var cnt: int = rng[1]
		for i in range(cnt):
			if cursor + row_bytes > slen:
				break
			var f0 := 1 if w0 == 0 else _read_be_uint(stream_bytes, cursor, w0)
			var f1 := _read_be_uint(stream_bytes, cursor + w0, w1)
			var f2 := _read_be_uint(stream_bytes, cursor + w0 + w1, w2)
			cursor += row_bytes
			var obj_num := start_num + i
			if not xref.has(obj_num) and (f0 == 1 or f0 == 2):
				xref[obj_num] = [f0, f1, f2]

	var prev := _pdf_int_for_key(hdr_txt, "Prev")
	if prev > 0:
		_load_xref_chain(ctx, prev, visited)


static func _read_be_uint(buf: PackedByteArray, off: int, nbytes: int) -> int:
	var v := 0
	for i in range(nbytes):
		v = (v << 8) | int(buf[off + i])
	return v


static func _decode_png_predictor(data: PackedByteArray, cols: int) -> PackedByteArray:
	var stride := cols + 1
	if stride <= 1 or data.size() < stride:
		return data
	var rows := int(data.size() / stride)
	var out := PackedByteArray()
	out.resize(rows * cols)
	var prev := PackedByteArray()
	prev.resize(cols)
	prev.fill(0)
	for r in range(rows):
		var src_off := r * stride
		var dst_off := r * cols
		var ftype := data[src_off]
		for c in range(cols):
			var x := int(data[src_off + 1 + c])
			var left := int(out[dst_off + c - 1]) if c > 0 else 0
			var up := int(prev[c])
			var ul := int(prev[c - 1]) if c > 0 else 0
			var val := x
			if ftype == 1:
				val = (x + left) & 0xFF
			elif ftype == 2:
				val = (x + up) & 0xFF
			elif ftype == 3:
				val = (x + ((left + up) >> 1)) & 0xFF
			elif ftype == 4:
				var p := left + up - ul
				var pa := absi(p - left)
				var pb := absi(p - up)
				var pc := absi(p - ul)
				var pr := left if (pa <= pb and pa <= pc) else (up if pb <= pc else ul)
				val = (x + pr) & 0xFF
			out[dst_off + c] = val
		for c in range(cols):
			prev[c] = out[dst_off + c]
	return out


static func _pdf_get_obj_bytes(ctx: Dictionary, obj_num: int) -> PackedByteArray:
	var cache: Dictionary = ctx["obj_cache"]
	if cache.has(obj_num):
		return cache[obj_num]
	var xref: Dictionary = ctx["xref"]
	if not xref.has(obj_num):
		return PackedByteArray()
	var entry: Array = xref[obj_num]
	var etype: int = entry[0]
	var f1: int = entry[1]
	var f: FileAccess = ctx["file"]
	var file_len: int = int(ctx["file_len"])
	if etype == 1:
		if f1 < 0 or f1 >= file_len:
			return PackedByteArray()
		f.seek(f1)
		var buf := f.get_buffer(mini(768, file_len - f1))
		var obj_pos := _find_ascii_in_bytes(buf, "obj", 0)
		if obj_pos == -1:
			return PackedByteArray()
		var body_start := obj_pos + 3
		var end_pos := _find_ascii_in_bytes(buf, "endobj", body_start)
		var st_pos := _find_ascii_in_bytes(buf, "stream", body_start)
		if st_pos != -1 and (end_pos == -1 or st_pos < end_pos):
			end_pos = st_pos
		while end_pos == -1 and f1 + buf.size() < file_len and buf.size() < 256 * 1024:
			var more := f.get_buffer(mini(16384, file_len - (f1 + buf.size())))
			if more.is_empty():
				break
			var prev_sz := buf.size()
			buf.append_array(more)
			end_pos = _find_ascii_in_bytes(buf, "endobj", maxi(body_start, prev_sz - 12))
			var st2 := _find_ascii_in_bytes(buf, "stream", maxi(body_start, prev_sz - 12))
			if st2 != -1 and (end_pos == -1 or st2 < end_pos):
				end_pos = st2
		var slice_end := end_pos if end_pos != -1 else buf.size()
		var res := buf.slice(body_start, slice_end)
		cache[obj_num] = res
		return res
	elif etype == 2:
		var loaded: Dictionary = ctx["objstm_loaded"]
		if not loaded.has(f1):
			loaded[f1] = true
			_load_objstm_by_num(ctx, f1)
		return cache.get(obj_num, PackedByteArray())
	return PackedByteArray()


static func _load_objstm_by_num(ctx: Dictionary, stm_obj_num: int) -> void:
	var xref: Dictionary = ctx["xref"]
	if not xref.has(stm_obj_num):
		return
	var entry: Array = xref[stm_obj_num]
	if int(entry[0]) != 1:
		return
	var offset: int = int(entry[1])
	var f: FileAccess = ctx["file"]
	var file_len: int = int(ctx["file_len"])
	if offset < 0 or offset >= file_len:
		return
	f.seek(offset)
	var hdr_buf := f.get_buffer(mini(2048, file_len - offset))
	var st_rel := _find_ascii_in_bytes(hdr_buf, "stream", 0)
	if st_rel == -1:
		return
	var hdr_txt := _bytes_to_safe_ascii(hdr_buf.slice(0, st_rel))
	var n_val := _pdf_int_for_key(hdr_txt, "N")
	var first_off := _pdf_int_for_key(hdr_txt, "First")
	var length_val := _pdf_int_for_key(hdr_txt, "Length")
	# "/Length 12 0 R" reads as the number 12, too, so ask for a reference first.
	var len_ref := _pdf_ref_for_key(hdr_txt, "Length")
	if len_ref > 0:
		var lt := _bytes_to_safe_ascii(_pdf_get_obj_bytes(ctx, len_ref)).strip_edges()
		if lt.is_valid_int():
			length_val = int(lt)
	if n_val <= 0 or first_off <= 0 or length_val <= 0:
		return
	var abs_s := offset + st_rel + 6
	f.seek(abs_s)
	var b0 := f.get_8()
	if b0 == 13:
		abs_s += 1
		if f.get_8() == 10:
			abs_s += 1
	elif b0 == 10:
		abs_s += 1
	f.seek(abs_s)
	var raw_stm := f.get_buffer(mini(length_val, file_len - abs_s))
	if hdr_txt.find("/FlateDecode") != -1:
		raw_stm = unpack(raw_stm)
	if raw_stm.size() < first_off:
		return
	var header_part := _bytes_to_safe_ascii(raw_stm.slice(0, first_off)).strip_edges()
	var tokens := header_part.replace("\r", " ").replace("\n", " ").replace("\t", " ").split(" ", false)
	var pair_nums: Array[int] = []
	var pair_offs: Array[int] = []
	var ti := 0
	while ti + 1 < tokens.size() and pair_nums.size() < n_val:
		if tokens[ti].is_valid_int() and tokens[ti + 1].is_valid_int():
			pair_nums.append(int(tokens[ti]))
			pair_offs.append(int(tokens[ti + 1]))
			ti += 2
		else:
			ti += 1
	var cache: Dictionary = ctx["obj_cache"]
	for i in range(pair_nums.size()):
		var where: Array = xref.get(pair_nums[i], [])
		if where.size() > 1 and (int(where[0]) != 2 or int(where[1]) != stm_obj_num):
			continue    # out of date: the newest table says it is somewhere else
		var o_start := first_off + pair_offs[i]
		var o_end := (first_off + pair_offs[i + 1]) if (i + 1 < pair_nums.size()) else raw_stm.size()
		if o_start >= 0 and o_end > o_start and o_end <= raw_stm.size():
			if not cache.has(pair_nums[i]):
				cache[pair_nums[i]] = raw_stm.slice(o_start, o_end)


static func _pdf_ref_for_key(body: String, key: String) -> int:
	var m := _get_rx("/" + key + "\\s+(\\d+)\\s+\\d+\\s+R\\b").search(body)
	return int(m.get_string(1)) if m != null else -1


static func _pdf_int_for_key(body: String, key: String) -> int:
	var m := _get_rx("/" + key + "\\s+(\\d+)\\b").search(body)
	return int(m.get_string(1)) if m != null else -1


static func _collect_pdf_page_ids_ctx(ctx: Dictionary, node_id: int, out: Array[int], visited: Dictionary, deep := 0) -> void:
	if visited.has(node_id) or deep > 100:    # damaged files can go on without end
		return
	visited[node_id] = true
	var body := _bytes_to_safe_ascii(_pdf_get_obj_bytes(ctx, node_id))
	if body.is_empty():
		return
	var kids_pos := body.find("/Kids")
	if kids_pos == -1:
		out.append(node_id)
		return
	var apart := _get_rx("/Kids\\s+(\\d+)\\s+\\d+\\s+R").search(body, kids_pos)
	if apart != null and apart.get_start() == kids_pos:
		# The list is an object of its own.
		body = "/Kids " + _bytes_to_safe_ascii(_pdf_get_obj_bytes(ctx, int(apart.get_string(1))))
		kids_pos = 0
	var lb := body.find("[", kids_pos)
	var rb := body.find("]", lb) if lb != -1 else -1
	if lb == -1 or rb == -1:
		out.append(node_id)
		return
	var kids_str := body.substr(lb + 1, rb - lb - 1)
	for m in _get_rx("(\\d+)\\s+\\d+\\s+R").search_all(kids_str):
		_collect_pdf_page_ids_ctx(ctx, int(m.get_string(1)), out, visited, deep + 1)


static func _collect_named_dests_from_dict(body: String, out: Dictionary) -> void:
	for m in _get_rx("/([^\\s/\\[\\]<>()]+)\\s*\\[\\s*(\\d+)\\s+\\d+\\s+R").search_all(body):
		out[m.get_string(1)] = int(m.get_string(2))


static func _collect_name_tree_dests_ctx(ctx: Dictionary, node_id: int, out: Dictionary, visited: Dictionary, deep := 0) -> void:
	if visited.has(node_id) or deep > 100:
		return
	visited[node_id] = true
	var body := _bytes_to_safe_ascii(_pdf_get_obj_bytes(ctx, node_id))
	if body.is_empty():
		return
	var kids_pos := body.find("/Kids")
	if kids_pos != -1:
		var lb := body.find("[", kids_pos)
		var rb := body.find("]", lb) if lb != -1 else -1
		if lb != -1 and rb != -1:
			for m in _get_rx("(\\d+)\\s+\\d+\\s+R").search_all(body.substr(lb + 1, rb - lb - 1)):
				_collect_name_tree_dests_ctx(ctx, int(m.get_string(1)), out, visited, deep + 1)
	var names_pos := body.find("/Names")
	if names_pos != -1:
		var lb := body.find("[", names_pos)
		if lb != -1:
			var sub := body.substr(lb + 1)
			for m in _get_rx("\\(([^)]*)\\)\\s*\\[\\s*(\\d+)\\s+\\d+\\s+R").search_all(sub):
				out[m.get_string(1)] = int(m.get_string(2))
			for m in _get_rx("\\(([^)]*)\\)\\s*(\\d+)\\s+\\d+\\s+R").search_all(sub):
				var nm := m.get_string(1)
				if out.has(nm):
					continue
				var target_id := int(m.get_string(2))
				var tb := _bytes_to_safe_ascii(_pdf_get_obj_bytes(ctx, target_id))
				if not tb.is_empty():
					var mp := _get_rx("\\[\\s*(\\d+)\\s+\\d+\\s+R").search(tb)
					if mp != null:
						out[nm] = int(mp.get_string(1))
						var my := _get_rx("/XYZ\\s+(?:[-\\d.]+|null)\\s+([-\\d.]+)").search(tb)
						if my != null:
							ctx["dest_y"][nm] = float(my.get_string(1))


static func _decode_pdf_title_bytes(buf: PackedByteArray, ctx: Dictionary = {}) -> String:
	var t_pos := _find_ascii_in_bytes(buf, "/Title", 0)
	if t_pos == -1:
		return ""
	var i := t_pos + 6
	var n := buf.size()
	while i < n and (buf[i] == 32 or buf[i] == 9 or buf[i] == 13 or buf[i] == 10):
		i += 1
	if i >= n:
		return ""
	# Indirect string: /Title 928 0 R
	if buf[i] >= 48 and buf[i] <= 57 and not ctx.is_empty():
		var ref_m := _get_rx("^(\\d+)\\s+\\d+\\s+R").search(_bytes_to_safe_ascii(buf.slice(i, mini(n, i + 32))))
		if ref_m == null:
			return ""
		var sb := _pdf_get_obj_bytes(ctx, int(ref_m.get_string(1)))
		buf = sb
		n = buf.size()
		i = 0
		while i < n and (buf[i] == 32 or buf[i] == 9 or buf[i] == 13 or buf[i] == 10):
			i += 1
		if i >= n:
			return ""
	var raw_bytes := PackedByteArray()
	if buf[i] == 40:  # '('
		i += 1
		var depth := 1
		while i < n and depth > 0:
			var b := buf[i]
			if b == 92:  # '\\'
				i += 1
				if i >= n:
					break
				var eb := buf[i]
				if eb == 110: raw_bytes.append(10)      # n
				elif eb == 114: raw_bytes.append(13)    # r
				elif eb == 116: raw_bytes.append(9)     # t
				elif eb == 98: raw_bytes.append(8)      # b
				elif eb == 102: raw_bytes.append(12)    # f
				elif eb == 40 or eb == 41 or eb == 92: raw_bytes.append(eb)
				elif eb >= 48 and eb <= 55:
					var v := eb - 48
					for _k in range(2):
						if i + 1 < n and buf[i + 1] >= 48 and buf[i + 1] <= 55:
							i += 1
							v = v * 8 + (buf[i] - 48)
						else:
							break
					raw_bytes.append(v & 0xFF)
				else:
					raw_bytes.append(eb)
				i += 1
			elif b == 40:
				depth += 1
				raw_bytes.append(40)
				i += 1
			elif b == 41:
				depth -= 1
				if depth > 0:
					raw_bytes.append(41)
				i += 1
			else:
				raw_bytes.append(b)
				i += 1
	elif buf[i] == 60:  # '<'
		var end_h := -1
		for k in range(i + 1, n):
			if buf[k] == 62:  # '>'
				end_h = k
				break
		if end_h == -1:
			return ""
		var hex := _bytes_to_safe_ascii(buf.slice(i + 1, end_h)).replace(" ", "").replace("\n", "").replace("\r", "").replace("\t", "")
		if hex.length() % 2 == 1:
			hex += "0"
		for hi in range(0, hex.length(), 2):
			raw_bytes.append(("0x" + hex.substr(hi, 2)).hex_to_int() & 0xFF)
	else:
		return ""

	if raw_bytes.size() >= 2 and raw_bytes[0] == 0xFE and raw_bytes[1] == 0xFF:
		var out := ""
		var bi := 2
		while bi + 1 < raw_bytes.size():
			var code := (int(raw_bytes[bi]) << 8) | int(raw_bytes[bi + 1])
			if code > 0:
				out += char(code)
			bi += 2
		return out.strip_edges()
	if raw_bytes.size() >= 3 and raw_bytes[0] == 0xEF and raw_bytes[1] == 0xBB and raw_bytes[2] == 0xBF:
		return raw_bytes.slice(3).get_string_from_utf8().strip_edges()
	var out_s := ""
	for b in raw_bytes:
		if b > 0:
			out_s += char(b)
	return out_s.strip_edges()


static func _resolve_outline_page_ctx(ctx: Dictionary, body: String, page_obj_to_idx: Dictionary, named_dests: Dictionary) -> int:
	# 1. Direct /Dest [N 0 R ...]
	var m := _get_rx("/Dest\\s*\\[\\s*(\\d+)\\s+\\d+\\s+R").search(body)
	if m != null:
		return int(page_obj_to_idx.get(int(m.get_string(1)), -1))
	# 1b. Indirect /Dest N 0 R (array or name object)
	var mi := _get_rx("/Dest\\s+(\\d+)\\s+\\d+\\s+R").search(body)
	if mi != null:
		var ib := _bytes_to_safe_ascii(_pdf_get_obj_bytes(ctx, int(mi.get_string(1))))
		var ip := _get_rx("\\[\\s*(\\d+)\\s+\\d+\\s+R").search(ib)
		if ip != null:
			return int(page_obj_to_idx.get(int(ip.get_string(1)), -1))
	# 2. Named /Dest (name) or /Dest /name
	var mn := _get_rx("/Dest\\s*(?:\\(([^)]*)\\)|/([^\\s/<>\\[\\]()]+))").search(body)
	if mn != null:
		var nm := mn.get_string(1) if not mn.get_string(1).is_empty() else mn.get_string(2)
		if named_dests.has(nm):
			return int(page_obj_to_idx.get(int(named_dests[nm]), -1))
	# 3. Action /A N 0 R or inline /A << ... /D ... >>
	var act_body := ""
	var act_id := _pdf_ref_for_key(body, "A")
	if act_id > 0:
		act_body = _bytes_to_safe_ascii(_pdf_get_obj_bytes(ctx, act_id))
	else:
		var a_pos := body.find("/A")
		if a_pos != -1:
			act_body = body.substr(a_pos)
	if not act_body.is_empty():
		var mad := _get_rx("/D\\s*\\[\\s*(\\d+)\\s+\\d+\\s+R").search(act_body)
		if mad != null:
			return int(page_obj_to_idx.get(int(mad.get_string(1)), -1))
		var madi := _get_rx("/D\\s+(\\d+)\\s+\\d+\\s+R").search(act_body)
		if madi != null:
			var dib := _bytes_to_safe_ascii(_pdf_get_obj_bytes(ctx, int(madi.get_string(1))))
			var dip := _get_rx("\\[\\s*(\\d+)\\s+\\d+\\s+R").search(dib)
			if dip != null:
				return int(page_obj_to_idx.get(int(dip.get_string(1)), -1))
		var man := _get_rx("/D\\s*(?:\\(([^)]*)\\)|/([^\\s/<>\\[\\]()]+))").search(act_body)
		if man != null:
			var nm2 := man.get_string(1) if not man.get_string(1).is_empty() else man.get_string(2)
			if named_dests.has(nm2):
				return int(page_obj_to_idx.get(int(named_dests[nm2]), -1))
	return -1


static func _walk_pdf_outline_ctx(ctx: Dictionary, cur_id: int, depth: int, page_obj_to_idx: Dictionary, named_dests: Dictionary, out: Array, visited: Dictionary) -> void:
	if depth > 60:
		return    # damaged
	var id := cur_id
	while id > 0 and not visited.has(id) and out.size() < 2000:
		visited[id] = true
		var obj_b := _pdf_get_obj_bytes(ctx, id)
		if obj_b.is_empty():
			break
		var body := _bytes_to_safe_ascii(obj_b)
		var title := _decode_pdf_title_bytes(obj_b, ctx)
		var page_idx := _resolve_outline_page_ctx(ctx, body, page_obj_to_idx, named_dests)
		if not title.is_empty():
			out.append({"title": title, "page": page_idx, "depth": depth})
		var child_id := _pdf_ref_for_key(body, "First")
		if child_id > 0:
			_walk_pdf_outline_ctx(ctx, child_id, depth + 1, page_obj_to_idx, named_dests, out, visited)
		id = _pdf_ref_for_key(body, "Next")

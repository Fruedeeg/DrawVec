extends RefCounted
## Takes a PDF page apart, so that its photos can keep their colors on a dark page.
##
## A PDF knows its pictures as objects, whatever lies on top of them. To look at each one alone, and to learn which
## point of the page is how much photo, a copy of the file gets a few pages more at its end (PDF allows that without
## touching the rest):
##   - one with the pictures of a page next to each other, to judge them (judge() in pdf_look.gd)
##   - the page with its photos painted black, and the same page with its photos painted white
## Where the last two differ there is photo: soft edges, shadows and text on top come out exactly as the PDF means
## them. The shader in pdf_look.gd then puts the page together again. Works with everything that can draw a PDF.

const PdfLinks := preload("res://pdf_links.gd")
const PdfLook := preload("res://pdf_look.gd")

const SIDE := 480        # how large a picture gets judged
const MOST := 300 << 20  # larger files are not worth a copy


class Doc:
	var lock := Mutex.new()  # for whoever works on it or draws from it
	var gone := false
	var copy := ""
	var bad := false
	var size := 0
	var last := 0            # where the last table of contents of the file starts
	var next := 0            # the next free object number
	var table := true        # which of the two kinds of tables the file uses
	var root := ""           # its catalog
	var tree := 0
	var kids: Array[int] = []
	var pics := {}           # object: what judge() said
	var flat := [{}, {}]     # object: its black and its white twin
	var forms := [{}, {}]    # object: the same with black or white photos in it
	var pages := {}          # page: see of()


static var _lock := Mutex.new()
static var _docs := {}
static var _count := 0


## What is known about a page. {}: nothing special. null: this file can't be taken apart.
## Else "black", "white": pages of the copy, "at": the part of the page with photos on it, from 0 to 1,
## "grid": red: photo or not, green: white of it belongs to the page, blue: something small on top of a photo,
## "there": how much of each cell is photo, without what lies on it, "clean": [[Rect2, Color]] for the paper of scans. For worker threads.
## _lock only guards the list. It is never held while something is read or drawn, so nobody has to wait for it.
static func of(path: String, page: int) -> Variant:
	var old: Array[Doc] = []
	_lock.lock()
	var doc: Doc = _docs.get(path)
	if doc == null:
		while _docs.size() > 12:
			old.append(_forget(_docs.keys()[0]))
		doc = Doc.new()
		_docs[path] = doc
	_lock.unlock()
	for d in old:
		_bury(d)
	doc.lock.lock()
	if not doc.bad and not doc.gone and not doc.pages.has(page):
		var got: Variant = _take_apart(path, page, doc)
		if got == null:
			doc.bad = true
		else:
			doc.pages[page] = got
	var out: Variant = doc.pages[page] if not doc.bad and doc.pages.has(page) else null
	doc.lock.unlock()
	if doc.gone:
		_bury(doc)
	return out


static func copy_of(path: String) -> String:
	_lock.lock()
	var doc: Doc = _docs.get(path)
	var out := doc.copy if doc != null else ""
	_lock.unlock()
	return out


## Forgets a file and removes its copy.
static func drop(path: String) -> void:
	_lock.lock()
	var doc := _forget(path) if _docs.has(path) else null
	_lock.unlock()
	if doc != null:
		_bury(doc)


# Only with _lock held. Give what is returned to _bury() afterwards.
static func _forget(path: String) -> Doc:
	var doc: Doc = _docs[path]
	_docs.erase(path)
	doc.gone = true
	return doc


# Removes the copy. If somebody is still at work on it, they do that themselves.
static func _bury(doc: Doc) -> void:
	if not doc.lock.try_lock():
		return
	var file := doc.copy
	doc.copy = ""
	doc.lock.unlock()
	if file != "":
		PDFImporter.close_doc(file)
		DirAccess.remove_absolute(file)


## Removes copies that were left behind. mine: also those of this app, when it closes
static func tidy(mine := false) -> void:
	var dir := OS.get_user_data_dir().path_join(".pdf_parts")
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		if mine or f.get_basename().get_slice("_", 0) != str(OS.get_process_id()):
			DirAccess.remove_absolute(dir.path_join(f))


## The photo layer for a picture of a page (or of a part of it): {"img": four pictures in one: the page, the page with
## black photos, with white photos, and the grid. "at": the part of the page it covers}. Empty when there is none.
## draw: gets the file, the number of a page in it and a part of img in pixels. It draws that part, or all of it, exactly
## like img.
static func layers(path: String, page: int, img: Image, draw: Callable, part := Rect2(0, 0, 1, 1)) -> Dictionary:
	if img == null or img.is_empty() or img.is_compressed():
		return {}
	for k: Array in (PdfLook.kept(path, page) if PdfLook.kept(path, page) != null else []):
		if k[1] == PdfLook.WHOLE and k[0] == Rect2(0, 0, 1, 1):
			return {}    # stays as it is anyway
	if not PdfLook.may_have_photos(path, page):
		return {}
	var entry: Variant = of(path, page)
	if entry == null or not entry.has("black"):
		return {}
	var full := Vector2(img.get_size())
	var on: Rect2 = (entry["at"] as Rect2).intersection(part)
	if not on.has_area():
		return {}
	var a := Vector2i(((on.position - part.position) / part.size * full).floor())
	var b := Vector2i(((on.end - part.position) / part.size * full).ceil()).min(img.get_size())
	var s := b - a
	if s.x < 2 or s.y < 2:
		return {}
	var twins: Array[Image] = []
	_lock.lock()
	var doc: Doc = _docs.get(path)
	_lock.unlock()
	if doc == null:
		return {}
	for k: String in ["black", "white"]:
		doc.lock.lock()    # the copy may be growing
		var t: Image = draw.call(doc.copy, int(entry[k]), Rect2i(a, s)) if doc.copy != "" else null
		doc.lock.unlock()
		if t == null or t.is_empty():
			if doc.gone:
				_bury(doc)
			return {}
		if t.get_size() != img.get_size() and t.get_size() != s:
			t.resize(img.get_width(), img.get_height(), Image.INTERPOLATE_BILINEAR)
		t.convert(Image.FORMAT_RGBA8)
		twins.append(t)
	if doc.gone:
		_bury(doc)
	var from := img
	if img.get_format() != Image.FORMAT_RGBA8 or img.has_mipmaps():
		from = img.get_region(Rect2i(Vector2i.ZERO, img.get_size()))
		from.convert(Image.FORMAT_RGBA8)
	var out := Image.create_empty(s.x * 2, s.y * 2, false, Image.FORMAT_RGBA8)
	var r := Rect2i(a, s)
	out.blit_rect(from, r, Vector2i.ZERO)
	out.blit_rect(twins[0], r if twins[0].get_size() != s else Rect2i(Vector2i.ZERO, s), Vector2i(s.x, 0))
	out.blit_rect(twins[1], r if twins[1].get_size() != s else Rect2i(Vector2i.ZERO, s), Vector2i(0, s.y))
	# The part of the grid that is needed, as large as the rest
	var grid: Image = entry["grid"]
	var all: Rect2 = entry["at"]
	var here := Rect2(part.position + Vector2(a) / full * part.size, Vector2(s) / full * part.size)
	var g := Vector2(grid.get_size())
	var c0 := ((here.position - all.position) / all.size * g).floor().clamp(Vector2.ZERO, g - Vector2.ONE)
	var c1 := ((here.end - all.position) / all.size * g).ceil().clamp(c0 + Vector2.ONE, g)
	var cells := grid.get_region(Rect2i(Vector2i(c0), Vector2i(c1 - c0)))
	var px := all.size / g / here.size * Vector2(s)    # one cell in points
	cells.resize(maxi(1, roundi((c1 - c0).x * px.x)), maxi(1, roundi((c1 - c0).y * px.y)), Image.INTERPOLATE_BILINEAR)
	cells.convert(Image.FORMAT_RGBA8)
	var off := Vector2i(((here.position - all.position) / all.size * g - c0) * px).max(Vector2i.ZERO)
	out.fill_rect(Rect2i(s, s), Color(1, 0, 0, 1))
	out.blit_rect(cells, Rect2i(off, s), s)
	if part.size == Vector2.ONE and maxi(img.get_width(), img.get_height()) < 2400:
		out.generate_mipmaps()    # may be shown a lot smaller
	return {"img": out, "at": here}


# ---------------------------------------------------------------- Taking apart

static func _take_apart(path: String, page: int, doc: Doc) -> Variant:
	var plan: Variant = PdfLinks.with_file(path, func(b: Dictionary) -> Dictionary: return PdfLook.placed(b, page))
	if plan == null:
		return null
	var pics: Array = plan.get("pics", [])
	if pics.is_empty():
		return {}
	if doc.copy == "" and not _start(path, doc):
		return null
	if doc.pics.is_empty():
		doc.pics = PdfLook.recall_pictures(path)
	# Pictures nobody has looked at yet
	var fresh: Array[int] = []
	for p: Array in pics:
		if not doc.pics.has(p[0]) and not fresh.has(p[0]):
			fresh.append(p[0])
	var wide := {}
	for p: Array in pics:
		if ((p[1] as Transform2D) * Rect2(0, 0, 1, 1)).intersection(p[2]).get_area() > 0.55:
			wide[p[0]] = true
	var more := not fresh.is_empty()
	while not fresh.is_empty():
		var some := fresh.slice(0, 10)
		fresh = fresh.slice(10)
		if not _judge(path, some, doc, wide):
			return null
	if more:
		PdfLook.remember_pictures(path, doc.pics)
	var clean := []
	var shown: Array = []
	var full := false            # a photo behind everything
	var at := Rect2()
	for p: Array in pics:
		var known: Dictionary = doc.pics[p[0]]
		var r := ((p[1] as Transform2D) * Rect2(0, 0, 1, 1)).intersection(p[2])
		if not r.has_area():
			continue
		if known.has("light"):
			clean.append(PdfLook.lit(known["light"], p[1], r))
		if known["photo"]:
			shown.append(p)
			full = full or known.get("whole", false) and r.get_area() > 0.97
			at = r if not at.has_area() else at.merge(r)
		elif not known.has("light") and known.has("gain") and r.size.x > 0.02 and r.size.y > 0.015:
			clean.append([r, known["gain"]])
	if shown.is_empty():
		return {"clean": clean} if not clean.is_empty() else {}
	var size: Vector2 = plan["size"]
	at = at.grow_individual(3.0 / size.x, 3.0 / size.y, 3.0 / size.x, 3.0 / size.y).intersection(Rect2(0, 0, 1, 1))
	var twins: Array[int] = [0, 0]
	var add: Array = []
	var ok: Variant = PdfLinks.with_file(path, func(b: Dictionary) -> bool:
		for v in 2:
			twins[v] = _twin_page(b["ctx"], int(b["pages"][page]), v, doc, add)
		return true
	)
	if ok != true or not _append(doc, add):
		return null
	var out := {"black": twins[0], "white": twins[1], "at": at, "clean": clean, "full": full}
	out["grid"] = _grid(doc, shown, at, size, out)
	return out if out["grid"] != null else {"clean": clean}


# Starts the copy of a file.
static func _start(path: String, doc: Doc) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > MOST or f.get_length() < 64:
		return false
	doc.size = f.get_length()
	f.seek(maxi(0, doc.size - 4096))
	var tail := PDFImporter._bytes_to_safe_ascii(f.get_buffer(4096))
	var sx := PDFImporter._get_rx("startxref\\s+(\\d+)").search_all(tail)
	if sx.is_empty():
		return false
	doc.last = int(sx[-1].get_string(1))
	if doc.last <= 0 or doc.last >= doc.size:
		return false
	f.seek(doc.last)
	var there := PDFImporter._bytes_to_safe_ascii(f.get_buffer(mini(1 << 20, doc.size - doc.last)))
	doc.table = there.strip_edges().begins_with("xref")
	if not doc.table and PDFImporter._get_rx("^\\s*\\d+\\s+\\d+\\s+obj").search(there) == null:
		return false
	var trailer := there.substr(there.find("trailer")) if doc.table else there.left(there.find("stream"))
	if tail.find("/Encrypt") != -1 or trailer.find("/Encrypt") != -1:
		return false
	doc.next = PDFImporter._pdf_int_for_key(trailer, "Size")
	f.close()
	var known: Variant = PdfLinks.with_file(path, func(b: Dictionary) -> Array:
		var most := 0
		for k: int in b["ctx"]["xref"]:
			most = maxi(most, k)
		return [most + 1, str(b["catalog"])]
	)
	if known == null:
		return false
	doc.next = maxi(doc.next, int(known[0]))
	doc.tree = doc.next
	doc.next += 1
	doc.root = PDFImporter._get_rx("/Pages\\s+\\d+\\s+\\d+\\s+R").sub(str(known[1]).strip_edges(), "/Pages %d 0 R" % doc.tree)
	var dir := OS.get_user_data_dir().path_join(".pdf_parts")
	DirAccess.make_dir_recursive_absolute(dir)
	_lock.lock()    # other files get their copies at the same time
	var first := _count == 0
	_count += 1
	var number := _count
	_lock.unlock()
	if first:
		tidy()
	doc.copy = dir.path_join("%d_%d.pdf" % [OS.get_process_id(), number])
	return DirAccess.copy_absolute(path, doc.copy) == OK


# Adds objects ([number, text or bytes]) to the copy and opens it again.
static func _append(doc: Doc, add: Array) -> bool:
	var list := ""
	for k in doc.kids:
		list += "%d 0 R " % k
	var root := doc.next
	doc.next += 1
	add.append([doc.tree, "<</Type/Pages/Count %d/Kids[%s]>>" % [doc.kids.size(), list]])
	add.append([root, doc.root])
	add.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var out := "\n".to_ascii_buffer()
	var places := {}
	for o: Array in add:
		places[o[0]] = doc.size + out.size()
		out.append_array(("%d 0 obj\n" % o[0]).to_ascii_buffer())
		out.append_array(o[1] if o[1] is PackedByteArray else str(o[1]).to_ascii_buffer())
		out.append_array("\nendobj\n".to_ascii_buffer())
	var here := doc.size + out.size()
	if doc.table:
		var t := "xref\n"
		for id: int in places:
			t += "%d 1\n%010d 00000 n \n" % [id, places[id]]
		out.append_array((t + "trailer\n<</Size %d/Root %d 0 R/Prev %d>>\n" % [doc.next, root, doc.last]).to_ascii_buffer())
	else:
		places[doc.next] = here
		var rows := PackedByteArray()
		var index := ""
		for id: int in places:
			index += "%d 1 " % id
			var p: int = places[id]
			rows.append_array([1, (p >> 24) & 255, (p >> 16) & 255, (p >> 8) & 255, p & 255, 0, 0])
		out.append_array(("%d 0 obj\n<</Type/XRef/Size %d/Root %d 0 R/Prev %d/W[1 4 2]/Index[%s]/Length %d>>stream\n" % [doc.next, doc.next + 1, root, doc.last, index, rows.size()]).to_ascii_buffer())
		out.append_array(rows)
		out.append_array("\nendstream\nendobj\n".to_ascii_buffer())
		doc.next += 1
	out.append_array(("startxref\n%d\n%%%%EOF\n" % here).to_ascii_buffer())
	var f := FileAccess.open(doc.copy, FileAccess.READ_WRITE)
	if f == null:
		return false
	f.seek(doc.size)
	f.store_buffer(out)
	f.close()
	doc.size += out.size()
	doc.last = here
	PDFImporter.close_doc(doc.copy)
	return PDFImporter.page_count(doc.copy) == doc.kids.size()


static func _new(doc: Doc) -> int:
	doc.next += 1
	return doc.next - 1


# Lays pictures out on a page of their own, each one twice: as it is, and black to see where it is transparent.
static func _judge(path: String, ids: Array[int], doc: Doc, wide: Dictionary) -> bool:
	const CELL := SIDE / 3.0 + 4.0
	var spots := {}
	var add: Array = []
	var ok: Variant = PdfLinks.with_file(path, func(b: Dictionary) -> bool:
		var draw := ""
		var names := ""
		for i in ids.size():
			var d := dict(PdfLook._body(b["ctx"], ids[i]))
			var px := Vector2(maxi(1, int(d.get("Width", "1"))), maxi(1, int(d.get("Height", "1"))))
			var long := clampf(maxf(px.x, px.y), 24.0, SIDE)
			var pt := (px * long / maxf(px.x, px.y) / 3.0).max(Vector2.ONE)
			var clear: bool = str(d.get("SMask", "")).ends_with("R") or str(d.get("Mask", "")).ends_with("R")
			spots[ids[i]] = [pt, clear, str(d.get("Mask", "")).begins_with("[")]
			names += "/P%d %d 0 R" % [i, ids[i]]
			draw += "q %.4f 0 0 %.4f 0 %.4f cm /P%d Do Q\n" % [pt.x, pt.y, i * CELL, i]
			if clear:
				names += "/B%d %d 0 R" % [i, _twin(b["ctx"], ids[i], 0, doc, add)]
				draw += "q %.4f 0 0 %.4f %.4f %.4f cm /B%d Do Q\n" % [pt.x, pt.y, CELL, i * CELL, i]
		var text := _new(doc)
		add.append([text, "<</Length %d>>stream\n%s\nendstream" % [draw.length(), draw]])
		var p := _new(doc)
		add.append([p, "<</Type/Page/Parent %d 0 R/MediaBox[0 0 %.4f %.4f]/Resources<</XObject<<%s>>>>/Contents %d 0 R>>" % [doc.tree, CELL * 2.0, CELL * ids.size(), names, text]])
		doc.kids.append(p)
		return true
	)
	if ok != true or not _append(doc, add):
		return false
	var img := PDFImporter.render_page(doc.copy, doc.kids.size() - 1, 3.0, 4800.0)
	if img == null or img.is_empty():
		return false
	var s := Vector2(img.get_size()) / Vector2(CELL * 2.0, CELL * ids.size())
	for i in ids.size():
		var pt: Vector2 = spots[ids[i]][0]
		var y := (ids.size() - i) * CELL - pt.y
		var r := Rect2i(Vector2i((Vector2(0, y) * s).ceil()), Vector2i((pt * s).floor())).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		if r.size.x < 6 or r.size.y < 6 or spots[ids[i]][2]:
			doc.pics[ids[i]] = {"photo": false}
			continue
		var black: Image = null
		if spots[ids[i]][1]:
			black = img.get_region(Rect2i(r.position + Vector2i(roundi(CELL * s.x), 0), r.size))
		doc.pics[ids[i]] = PdfLook.judge(img.get_region(r), black, wide.has(ids[i]))
	return true


# ---------------------------------------------------------------- Black and white twins

# A picture of one color with the same size and the same transparency. v: 0: black, 1: white
static func _twin(ctx: Dictionary, id: int, v: int, doc: Doc, add: Array) -> int:
	if doc.flat[v].has(id):
		return doc.flat[v][id]
	var d := dict(PdfLook._body(ctx, id))
	var w := maxi(1, int(d.get("Width", "1")))
	var h := maxi(1, int(d.get("Height", "1")))
	var less := minf(1.0, sqrt(1500000.0 / (float(w) * h)))
	w = maxi(1, int(w * less))
	h = maxi(1, int(h * less))
	var data := PackedByteArray()
	data.resize(w * h * 3)
	if v == 1:
		data.fill(255)
	data = data.compress(FileAccess.COMPRESSION_DEFLATE)
	var more := ""
	for k: String in ["SMask", "Mask"]:
		if str(d.get(k, "")).ends_with("R"):
			more += "/%s %s" % [k, d[k]]
	if d.has("Interpolate"):
		more += "/Interpolate " + str(d["Interpolate"])
	var n := _new(doc)
	var out := ("<</Type/XObject/Subtype/Image/Width %d/Height %d/ColorSpace/DeviceRGB/BitsPerComponent 8/Filter/FlateDecode%s/Length %d>>stream\n" % [w, h, more, data.size()]).to_ascii_buffer()
	out.append_array(data)
	out.append_array("\nendstream".to_ascii_buffer())
	add.append([n, out])
	doc.flat[v][id] = n
	return n


static func _has_photo(ctx: Dictionary, id: int, doc: Doc, seen: Dictionary) -> bool:
	if doc.pics.has(id):
		return doc.pics[id]["photo"]
	if seen.has(id):
		return false
	seen[id] = true
	var body := PdfLook._body(ctx, id)
	if body.find("/Form") == -1:
		return false
	for k: int in PdfLook._things(ctx, PdfLook._resources(ctx, body)).values():
		if _has_photo(ctx, k, doc, seen):
			return true
	return false


# The things a page or a drawing uses, with its photos exchanged. res: a dictionary or where to find it
static func _twin_things(ctx: Dictionary, res: String, v: int, doc: Doc, add: Array) -> String:
	if res.ends_with("R"):
		res = PdfLook._body(ctx, PdfLook.number(res))
	var all := dict(res)
	var things: String = all.get("XObject", "")
	if things.ends_with("R"):
		things = PdfLook._body(ctx, PdfLook.number(things))
	var out := "<<"
	var names := dict(things)
	for n: String in names:
		var id := PdfLook.number(names[n])
		if doc.pics.has(id) and doc.pics[id]["photo"]:
			out += "/%s %d 0 R" % [n, _twin(ctx, id, v, doc, add)]
		elif _has_photo(ctx, id, doc, {}):
			out += "/%s %d 0 R" % [n, _twin_form(ctx, id, v, doc, add, res)]
		else:
			out += "/%s %s" % [n, names[n]]
	all["XObject"] = out + ">>"
	return _text(all)


static func _twin_form(ctx: Dictionary, id: int, v: int, doc: Doc, add: Array, above: String) -> int:
	if doc.forms[v].has(id):
		return doc.forms[v][id]
	var n := _new(doc)
	doc.forms[v][id] = n
	var d := dict(PdfLook._body(ctx, id))
	d["Resources"] = _twin_things(ctx, str(d.get("Resources", above)), v, doc, add)
	var raw := PdfLook.raw_stream(ctx, id)
	d["Length"] = str(raw.size())
	var out := (_text(d) + "stream\n").to_ascii_buffer()
	out.append_array(raw)
	out.append_array("\nendstream".to_ascii_buffer())
	add.append([n, out])
	return n


# Returns which page of the copy it became.
static func _twin_page(ctx: Dictionary, id: int, v: int, doc: Doc, add: Array) -> int:
	var d := dict(PdfLook._body(ctx, id))
	var res: String = d.get("Resources", "")
	var up := id
	for i in 12:
		if res != "":
			break
		up = PDFImporter._pdf_ref_for_key(PdfLook._body(ctx, up), "Parent")
		if up <= 0:
			break
		res = dict(PdfLook._body(ctx, up)).get("Resources", "")
	var box := PDFImporter._page_box(ctx, id)
	var turn := int(PDFImporter._inherited(ctx, id, "/Rotate\\s+(-?\\d+)"))
	var out := {"Type": "/Page", "Parent": "%d 0 R" % doc.tree, "MediaBox": "[%.5f %.5f %.5f %.5f]" % [box.position.x, box.position.y, box.end.x, box.end.y], "Rotate": str(turn)}
	for k: String in ["Contents", "Group", "Annots", "UserUnit"]:
		if d.has(k):
			out[k] = d[k]
	out["Resources"] = _twin_things(ctx, res, v, doc, add)
	var n := _new(doc)
	add.append([n, _text(out)])
	doc.kids.append(n)
	return doc.kids.size() - 1


# ---------------------------------------------------------------- What to do where

# Red: 1 where a photo is a photo, 0 where it is paper with a drawing on it. Green: white of it belongs to the page.
# Blue: 1 where something small covers a photo, like a label or an arrow. It keeps its color too.
static func _grid(doc: Doc, shown: Array, at: Rect2, size: Vector2, entry: Dictionary) -> Image:
	var pt := at.size * size
	var cell := maxf(3.0, sqrt(pt.x * pt.y / 14000.0))
	var w := maxi(1, ceili(pt.x / cell))
	var h := maxi(1, ceili(pt.y / cell))
	# How much photo is in each cell
	var both: Array[PackedByteArray] = []
	var full := (size / cell).ceil()
	for k: String in ["black", "white"]:
		var t := PDFImporter.render_page(doc.copy, int(entry[k]), 1.0 / cell * 2.0)
		if t == null or t.is_empty():
			doc.bad = true    # not drawn this time: nothing about the page may be kept for good
			return null
		var s := Vector2(t.get_size())
		t = t.get_region(Rect2i(Vector2i((at.position * s).floor()), Vector2i((at.size * s).ceil()).max(Vector2i.ONE)))
		t.convert(Image.FORMAT_L8)
		t.resize(w, h, Image.INTERPOLATE_BILINEAR)
		both.append(t.get_data())
	var much := PackedByteArray()
	much.resize(w * h)
	var any := false
	for i in w * h:
		much[i] = maxi(0, both[1][i] - both[0][i])
		any = any or much[i] > 6
	if not any:
		return null
	var there := much.duplicate()
	var out := PackedByteArray()
	out.resize(w * h * 3)
	for i in w * h:
		out[i * 3] = 255
	for p: Array in shown:
		var known: Dictionary = doc.pics[p[0]]
		if known.get("whole", false):
			continue
		var marks: PackedByteArray = known["marks"]
		var mw: int = known["w"]
		var mh: int = known["h"]
		var to: Transform2D = p[1]
		var r := (to * Rect2(0, 0, 1, 1)).intersection(p[2])
		var back := to.affine_inverse()
		var x0 := clampi(floori((r.position.x - at.position.x) / at.size.x * w) - 1, 0, w)
		var x1 := clampi(ceili((r.end.x - at.position.x) / at.size.x * w) + 1, 0, w)
		var y0 := clampi(floori((r.position.y - at.position.y) / at.size.y * h) - 1, 0, h)
		var y1 := clampi(ceili((r.end.y - at.position.y) / at.size.y * h) + 1, 0, h)
		for y in range(y0, y1):
			for x in range(x0, x1):
				var q := back * (at.position + at.size * Vector2((x + 0.5) / w, (y + 0.5) / h))
				var m := marks[clampi(int((1.0 - q.y) * mh), 0, mh - 1) * mw + clampi(int(q.x * mw), 0, mw - 1)]
				var i := y * w + x
				out[i * 3] = 0 if m == PdfLook.M_PAGE else 255
				out[i * 3 + 1] = [0, 0, 128, 255][m]
				if m != PdfLook.M_PHOTO:
					much[i] = 0
				if m == PdfLook.M_PAGE:
					there[i] = 0
	# Gaps in a photo that are not wide get closed: that is what lies on top of it.
	var closed := much
	if w > 4 and h > 4:
		for round in 2:
			for way: int in [1, w]:
				var before := closed
				closed = before.duplicate()
				var rows := h if way == 1 else w
				var end := w if way == 1 else h
				var next := w if way == 1 else 1
				for n in rows:
					var i := n * next
					for k in end:
						var v := before[i]
						# Nothing gets more than all of it, or less than nothing.
						if v != (255 if round == 0 else 0):
							var a := before[i - way] if k > 0 else 0
							var b := before[i - way * 2] if k > 1 else 0
							var c := before[i + way] if k < end - 1 else 0
							var d := before[i + way * 2] if k < end - 2 else 0
							closed[i] = maxi(maxi(v, a), maxi(b, maxi(c, d))) if round == 0 else mini(mini(v, a), mini(b, mini(c, d)))
						i += way
	for i in w * h:
		out[i * 3 + 2] = clampi((closed[i] - much[i]) * 3, 0, 255) if closed[i] > 150 and much[i] < 235 else 0
	entry["there"] = Image.create_from_data(w, h, false, Image.FORMAT_L8, there)
	return Image.create_from_data(w, h, false, Image.FORMAT_RGB8, out)


# ---------------------------------------------------------------- Reading and writing PDF dictionaries

## The entries of the first dictionary in a text, each one as it stands there.
static func dict(t: String) -> Dictionary:
	var out := {}
	var i := t.find("<<")
	if i == -1:
		return out
	i += 2
	var name_rx := PDFImporter._get_rx("\\G\\s*/([^\\s/<>\\[\\]()]+)\\s*")
	var one_rx := PDFImporter._get_rx("\\G(\\d+\\s+\\d+\\s+R\\b|/[^\\s/<>\\[\\]()]*|\\((?:[^()\\\\]|\\\\.)*\\)|<[0-9A-Fa-f\\s]*>|[^\\s/<>\\[\\]()]+)")
	var part_rx := PDFImporter._get_rx("<<|>>|\\[|\\]|\\((?:[^()\\\\]|\\\\.)*\\)")
	while true:
		var m := name_rx.search(t, i)
		if m == null:
			break
		i = m.get_end()
		var from := i
		if t.substr(i, 2) == "<<" or t.substr(i, 1) == "[":
			var depth := 0
			while true:
				var p := part_rx.search(t, i)
				if p == null:
					return out
				i = p.get_end()
				var s := p.get_string()
				if s == "<<" or s == "[":
					depth += 1
				elif s == ">>" or s == "]":
					depth -= 1
					if depth == 0:
						break
		else:
			var v := one_rx.search(t, i)
			if v == null:
				break
			i = v.get_end()
		out[m.get_string(1)] = t.substr(from, i - from)
	return out


static func _text(d: Dictionary) -> String:
	var out := "<<"
	for k: String in d:
		out += "/%s %s" % [k, d[k]]
	return out + ">>"

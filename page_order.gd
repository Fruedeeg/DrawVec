extends RefCounted
## The pages of a note as a stack: moving, copying, removing and adding them.
## What is written on, beside and below a page goes along with it.

const PAPERS := [["blank", "Blank"], ["lined", "Lined"], ["grid", "Squared"], ["dots", "Dotted"]]
const PAPER_FILE := "paper_"             # empty sheets are small PDFs, so that they stay sharp and export like the rest

static var held: Array[Dictionary] = []   # copied pages: {img, strokes, images, texts, rel}
static var held_from := ""                # the folder their files are in


static func _things_of(c: InkCanvas) -> Dictionary:
	var by_key := {}
	for img in c.images:
		if img.is_pdf_document_page():
			by_key.get_or_add(img.get_pdf_group_key(), []).append(img)
	var groups: Array[Dictionary] = []
	for key: String in by_key:
		var g := c._pdf_group_now(by_key[key])
		g["key"] = key
		var rows: Array = g["rows"]
		g["end"] = c._row_end(rows[-1])
		g["head"] = {"from": Rect2(0.0, g["tops"][0], 0.0, 0.0), "k": 1.0, "reach": 0.0, "side": 0.0}
		g["tail"] = {"from": Rect2(0.0, g["end"], 0.0, 0.0), "k": 1.0, "reach": 0.0, "side": 0.0}
		for pg: Dictionary in g["pages"]:
			pg["g"] = g["key"]
			pg["rel"] = (pg["from"] as Rect2).size.x / float(g["usual"])
			pg["things"] = []
		groups.append(g)
	groups.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["area"] as Rect2).position.y < (b["area"] as Rect2).position.y)
	if groups.is_empty():
		return {}
	var place := func(what: Object, r: Rect2) -> Array:
		var pg := c._pdf_page_for(groups, r)
		var g: Dictionary
		for o in groups:
			if o["key"] == pg["g"]:
				g = o
		var y := r.get_center().y
		var tall := c._row_tall(g["rows"][-1])
		if y > float(g["end"]) + c.margins.laid.w * tall + 4.0:
			return [what, g["tail"]]          # written after the last page: stays there
		if y < float(g["from"][0]) - 4.0:
			return [what, g["head"]]
		(pg["things"] as Array).append(what)
		return [what, pg]
	var things: Array = []
	for s in c.strokes:
		things.append(place.call(s, s.bounds))
	for img in c.images:
		if not img.is_pdf_document_page():
			things.append(place.call(img, img.get_bounds()))
	for t in c.texts:
		things.append(place.call(t, t.get_bounds()))
	return {"groups": groups, "things": things}


## Puts pages at a place among the others (counted without them). fresh: copies that aren't in the
## note yet, see _clone(). gone: pages to take out, with everything that belongs to them.
static func put(c: InkCanvas, moved: Array[NoteImage], at: int, fresh: Array[Dictionary] = [], gone: Array[NoteImage] = []) -> bool:
	var was := _things_of(c)
	if was.is_empty():
		return false
	var groups: Array[Dictionary] = was["groups"]
	var leave := {}
	for img in moved + gone:
		leave[img] = true
	var order: Array[Dictionary] = []
	var dict_of := {}
	for img in c.pages_in_order():
		for g in groups:
			for pg: Dictionary in g["pages"]:
				if pg["img"] == img:
					dict_of[img] = pg
	for g in groups:
		c._note_extras(g)
	for img in c.pages_in_order():
		if not leave.has(img):
			order.append(dict_of[img])
	var ins: Array[Dictionary] = []
	for img in moved:
		ins.append(dict_of[img])
	for f in fresh:
		var pg := {"img": f["img"], "from": (f["img"] as NoteImage).rect, "k": 1.0, "reach": 0.0, "side": 0.0, "extra": float(f.get("extra", 0.0)), "rel": float(f["rel"]), "fresh": f}
		ins.append(pg)
	at = clampi(at, 0, order.size())
	if order.is_empty() and ins.is_empty():
		return false                         # the last page goes with the selection tool
	var key: String = groups[0]["key"]
	if at > 0:
		key = order[at - 1]["g"]
	elif not order.is_empty():
		key = order[0]["g"]
	for pg in ins:
		pg["g"] = key
	var next: Array[Dictionary] = order.slice(0, at)
	next.append_array(ins)
	next.append_array(order.slice(at))

	var rec := {"type": "page_order", "before": _arrays(c), "imgs": [], "moved": []}
	var see := c.origin + c.view_px * 0.5 / maxf(0.001, c.zoom)
	var see_page: Dictionary = c._pdf_page_for(groups, Rect2(see, Vector2.ZERO), false)
	for i in groups.size():
		var g := groups[i]
		var area: Rect2 = g["area"]
		var by := 0.0
		var near := -INF                     # the PDF above says how far this one moves
		for j in i:
			if float(groups[j]["end"]) <= area.position.y + 1.0 and float(groups[j]["end"]) > near:
				near = groups[j]["end"]
				by = groups[j]["by"]
		var mine: Array[Dictionary] = []
		for pg in next:
			if pg["g"] == g["key"]:
				mine.append(pg)
		(g["head"] as Dictionary)["to"] = Rect2(0.0, float(g["tops"][0]) + by, 0.0, 0.0)
		var end := area.position.y + by - float(g["gap"])
		if not mine.is_empty():
			var rows: Array = g["rows"]
			g["two"] = rows.any(func(r: Array) -> bool: return r.size() > 1) or rows.size() == 1 and c.pdf_dual_page
			g["cover"] = (rows[0] as Array).size() == 1 and rows.size() > 1 or rows.size() == 1 and c.pdf_cover_alone
			g["pages"] = mine
			c._place_pdf_group(g, area.position.y + by, c.margins.laid)
			end = -INF
			for pg in mine:
				end = maxf(end, (pg["to"] as Rect2).end.y)
		g["by"] = end - float(g["end"])
		(g["tail"] as Dictionary)["to"] = Rect2(0.0, end, 0.0, 0.0)

	# Everything to its new place
	var out := {}
	for img in gone:
		out[img] = true
		for t: Object in dict_of[img]["things"]:
			out[t] = true
	for pg in next:
		var img: NoteImage = pg["img"]
		var doc: String = pg["g"]
		var rect: Rect2 = pg["to"]
		if not pg.has("fresh"):
			if (pg["from"] as Rect2).is_equal_approx(rect) and img.get_pdf_group_key() == doc:
				continue
			rec["imgs"].append([img, img.rect, rect, img.pdf_doc_id, img.pdf_doc_id if img.get_pdf_group_key() == doc else doc])
		else:
			for t: Object in pg["fresh"]["things"]:
				c._move_with_page([t, (pg["from"] as Rect2).position, rect.position, float(pg["k"])], false)
			img.rect = rect
			img.pdf_doc_id = doc
	for e: Array in rec["imgs"]:
		(e[0] as NoteImage).rect = e[2]
		(e[0] as NoteImage).pdf_doc_id = e[4]
	for t: Array in was["things"]:
		if out.has(t[0]) or not (t[1] as Dictionary).has("to"):
			continue
		var pg: Dictionary = t[1]
		var p0 := (pg["from"] as Rect2).position
		var p1 := (pg["to"] as Rect2).position
		if p0.is_equal_approx(p1) and is_equal_approx(float(pg["k"]), 1.0):
			continue
		var m := [t[0], p0, p1, float(pg["k"])]
		c._move_with_page(m, false)
		rec["moved"].append(m)
	var marks: Array[Dictionary] = []
	for e in c.copy_custom_outline():
		var r := Rect2(float(e.get("cx", 0.0)), float(e.get("top_y", e.get("cy", 0.0))) + 1.0, 0.0, 0.0)
		var pg := c._pdf_page_for(groups, r, false)
		if out.has(pg.get("img")):
			continue
		if pg.has("to"):
			c._move_with_page([e, (pg["from"] as Rect2).position, (pg["to"] as Rect2).position, float(pg["k"])], false)
		marks.append(e)

	# Pages are drawn first, from top to bottom.
	var seen_page := false
	var sorted: Array[NoteImage] = []
	for g in groups:
		for pg in next:
			if pg["g"] == g["key"]:
				sorted.append(pg["img"])
	var keep_order := []
	for it: Object in c.draw_order:
		if it is NoteImage and (it as NoteImage).is_pdf_document_page():
			if not seen_page:
				seen_page = true
				keep_order.append_array(sorted)
		elif not out.has(it):
			keep_order.append(it)
	var pics: Array[NoteImage] = sorted.duplicate()
	for im in c.images:
		if not im.is_pdf_document_page() and not out.has(im):
			pics.append(im)
	var ink: Array[Stroke] = []
	for s in c.strokes:
		if not out.has(s):
			ink.append(s)
	var words: Array[NoteText] = []
	for t in c.texts:
		if not out.has(t):
			words.append(t)
	for f in fresh:
		for t: Object in f["things"]:
			keep_order.append(t)
			if t is Stroke:
				ink.append(t)
			elif t is NoteImage:
				pics.append(t)
			else:
				words.append(t)
	c._clear_selection()
	c.images = pics
	c.strokes = ink
	c.texts = words
	c.draw_order.assign(keep_order)
	c.restore_custom_outline(marks)
	rec["after"] = _arrays(c)
	if see_page.has("to") and not out.has(see_page.get("img")):
		var a: Rect2 = see_page["from"]
		c.origin += (see_page["to"] as Rect2).position - a.position
	c.undo_stack.append(rec)
	c.redo_stack.clear()
	_done(c)
	return true


static func _arrays(c: InkCanvas) -> Dictionary:
	return {"images": c.images.duplicate(), "strokes": c.strokes.duplicate(), "texts": c.texts.duplicate(), "order": c.draw_order.duplicate(), "outline": c.copy_custom_outline()}


static func _done(c: InkCanvas) -> void:
	c.mark_content_dirty()
	c._pages_ver += 1
	c._invalidate_render_batches()
	c._refresh()
	if c.is_inside_tree():
		c._update_pdf_pages()
	c.pdf_view_changed.emit()


## Undo and redo
static func turn_back(c: InkCanvas, rec: Dictionary, back: bool) -> void:
	c._clear_selection()
	for e: Array in rec["imgs"]:
		(e[0] as NoteImage).rect = e[1] if back else e[2]
		(e[0] as NoteImage).pdf_doc_id = e[3] if back else e[4]
	for m: Array in rec["moved"]:
		c._move_with_page(m, back)
	var a: Dictionary = rec["before" if back else "after"]
	c.images = (a["images"] as Array[NoteImage]).duplicate()
	c.strokes = (a["strokes"] as Array[Stroke]).duplicate()
	c.texts = (a["texts"] as Array[NoteText]).duplicate()
	c.draw_order.assign(a["order"])
	c.restore_custom_outline((a["outline"] as Array[Dictionary]).duplicate(true))
	_done.call_deferred(c)


# ---------------------------------------------------------------- Copying

static func copy(c: InkCanvas, pages: Array[NoteImage]) -> void:
	var was := _things_of(c)
	if was.is_empty():
		return
	held = []
	for img in c.pages_in_order():
		if not img in pages:
			continue
		for g: Dictionary in was["groups"]:
			for pg: Dictionary in g["pages"]:
				if pg["img"] == img:
					held.append(_clone(c, img, pg["things"], pg["rel"]))
	held_from = c._get_note_base_dir()


static func _clone(c: InkCanvas, img: NoteImage, things: Array, rel: float) -> Dictionary:
	var list: Array = []
	var low := img.rect.end.y
	for t: Object in things:
		if t is Stroke:
			list.append(c._clone_stroke(t))
			low = maxf(low, (t as Stroke).bounds.end.y)
		elif t is NoteImage:
			list.append(c._clone_image(t))
			low = maxf(low, (t as NoteImage).get_bounds().end.y)
		else:
			list.append(c._clone_text(t))
			low = maxf(low, (t as NoteText).get_bounds().end.y)
	var under := low - img.rect.end.y - c.margins.laid.w * img.rect.size.y
	return {"img": c._clone_image(img), "things": list, "rel": rel, "extra": under + 12.0 if under > 12.0 else 0.0}


static func paste(c: InkCanvas, at: int) -> Array[NoteImage]:
	var fresh: Array[Dictionary] = []
	var got: Array[NoteImage] = []
	var here := c._get_note_base_dir()
	var layer := c._open_layer_id()
	for h in held:
		var f := _clone(c, h["img"], h["things"], h["rel"])
		f["extra"] = h["extra"]
		var img: NoteImage = f["img"]
		var ink: Array[Stroke] = []
		var pics: Array[NoteImage] = [img]
		var words: Array[NoteText] = []
		for t: Object in f["things"]:
			if t is Stroke:
				ink.append(t)
			elif t is NoteImage:
				pics.append(t)
			else:
				words.append(t)
			if here != held_from:
				t.layer_id = layer
		if here != held_from:
			for p in pics:
				if not _bring_file(c, p):
					c._localize_image(p, held_from)
		c._remap_cloned_group_ids(ink, pics, words)
		fresh.append(f)
		got.append(img)
	if fresh.is_empty() or not put(c, [], at, fresh):
		got.clear()
	return got


# A page of another note's PDF needs that PDF here as well.
static func _bring_file(c: InkCanvas, p: NoteImage) -> bool:
	if not p.is_pdf_page or p.pdf_global_path == "" or not FileAccess.file_exists(p.pdf_global_path):
		return false
	var dir := c._get_note_assets_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var name_ := p.pdf_global_path.get_file()
	var size := FileAccess.get_size(p.pdf_global_path)
	var to := dir.path_join(name_)
	var n := 2
	while FileAccess.file_exists(to) and FileAccess.get_size(to) != size:
		to = dir.path_join("%s %d.%s" % [name_.get_basename(), n, name_.get_extension()])
		n += 1
	if not FileAccess.file_exists(to) and DirAccess.copy_absolute(p.pdf_global_path, to) != OK:
		return false
	p.rel_path = c._get_note_assets_rel_dir().path_join(to.get_file())
	p.pdf_global_path = ProjectSettings.globalize_path(to)
	return true


static func duplicate_pages(c: InkCanvas, pages: Array[NoteImage]) -> Array[NoteImage]:
	var keep := held
	var from := held_from
	copy(c, pages)
	var at := 0
	var all := c.pages_in_order()
	for i in all.size():
		if all[i] in pages:
			at = i + 1
	var got := paste(c, at)
	held = keep
	held_from = from
	return got


static func remove(c: InkCanvas, pages: Array[NoteImage]) -> bool:
	return put(c, [], 0, [], pages)


# ---------------------------------------------------------------- Empty sheets

static func add_sheet(c: InkCanvas, at: int, kind: String) -> NoteImage:
	var all := c.pages_in_order()
	if all.is_empty():
		return null
	var like := all[clampi(at - 1, 0, all.size() - 1)]
	var size := like.pdf_base_size if like.pdf_base_size.x > 1.0 else Vector2(595, 595.0 * like.rect.size.y / maxf(1.0, like.rect.size.x))
	size = size.round()
	var img := NoteImage.new()
	img.pdf_base_size = size
	img.rect = like.rect
	var dir := c._get_note_assets_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var stem := "%s%s_%dx%d" % [PAPER_FILE, kind, size.x, size.y]
	var pdf := PDFImporter.is_pdfium_available()
	var path := dir.path_join(stem + (".pdf" if pdf else ".webp"))
	img.rel_path = c._get_note_assets_rel_dir().path_join(path.get_file())
	img.texture = NoteImage.get_pdf_placeholder_texture()
	if pdf:
		if not FileAccess.file_exists(path):
			var f := FileAccess.open(path, FileAccess.WRITE)
			if f == null:
				return null
			f.store_buffer(sheet(kind, size))
			f.close()
		img.is_pdf_page = true
		img.pdf_global_path = ProjectSettings.globalize_path(path)
	else:
		var im := _sheet_picture(kind, size)
		im.save_webp(path, false, 0.95)
		img.texture = NoteImage.make_mipmapped_texture(im)
		img.pdf_doc_id = "new"
	var usual := 1.0
	var was := _things_of(c)
	for g: Dictionary in was["groups"]:
		for pg: Dictionary in g["pages"]:
			if pg["img"] == like:
				usual = pg["rel"]
	return img if put(c, [], at, [{"img": img, "things": [], "rel": usual}]) else null


static func is_sheet(img: NoteImage) -> bool:
	return img.rel_path.get_file().begins_with(PAPER_FILE)


static func _steps(kind: String, size: Vector2) -> Array:
	var step := (22.0 if kind == "lined" else 14.17) * minf(size.x, size.y) / 595.0
	var xs: Array[float] = []
	var ys: Array[float] = []
	if kind != "blank":
		var y := size.y - (step * 3.0 if kind == "lined" else fposmod(size.y, step) * 0.5)
		while y > 0.0:
			ys.append(y)
			y -= step
	if kind in ["grid", "dots"]:
		var x := fposmod(size.x, step) * 0.5
		while x < size.x:
			xs.append(x)
			x += step
	return [xs, ys]


## A PDF of one empty page
static func sheet(kind: String, size: Vector2) -> PackedByteArray:
	var st := _steps(kind, size)
	var s := PackedStringArray()
	if kind == "dots":
		s.append("0.66 0.68 0.72 RG 1.3 w 1 J")
		for y: float in st[1]:
			for x: float in st[0]:
				s.append("%.2f %.2f m %.2f %.2f l S" % [x, y, x + 0.01, y])
	elif kind != "blank":
		s.append("0.80 0.84 0.89 RG 0.6 w")
		for y: float in st[1]:
			s.append("0 %.2f m %.2f %.2f l S" % [y, size.x, y])
		for x: float in st[0]:
			s.append("%.2f 0 m %.2f %.2f l S" % [x, x, size.y])
	var body := "\n".join(s)
	var objs := ["<< /Type /Catalog /Pages 2 0 R >>", "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
		"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 %d %d] /Resources << >> /Contents 4 0 R >>" % [size.x, size.y],
		"<< /Length %d >>\nstream\n%s\nendstream" % [body.length(), body]]
	var t := "%PDF-1.4\n"
	var at := PackedInt32Array()
	for i in objs.size():
		at.append(t.length())
		t += "%d 0 obj\n%s\nendobj\n" % [i + 1, objs[i]]
	var x0 := t.length()
	t += "xref\n0 %d\n0000000000 65535 f \n" % (objs.size() + 1)
	for a in at:
		t += "%010d 00000 n \n" % a
	t += "trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n" % [objs.size() + 1, x0]
	return (t + "%%EOF\n").to_ascii_buffer()


# The same as a picture, where PDFs can't be drawn
static func _sheet_picture(kind: String, size: Vector2) -> Image:
	var k := 1600.0 / maxf(size.x, size.y)
	var im := Image.create(roundi(size.x * k), roundi(size.y * k), false, Image.FORMAT_RGB8)
	im.fill(Color.WHITE)
	var st := _steps(kind, size)
	for y: float in st[1]:
		var py := roundi((size.y - y) * k)
		if kind == "dots":
			for x: float in st[0]:
				im.fill_rect(Rect2i(roundi(x * k) - 1, py - 1, 3, 3), Color(0.66, 0.68, 0.72))
		else:
			im.fill_rect(Rect2i(0, py, im.get_width(), 1), Color(0.8, 0.84, 0.89))
	if kind == "grid":
		for x: float in st[0]:
			im.fill_rect(Rect2i(roundi(x * k), 0, 1, im.get_height()), Color(0.8, 0.84, 0.89))
	return im

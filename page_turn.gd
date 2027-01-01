extends RefCounted
## Pages that were turned. The PDF in the note stays as it is; what is shown, searched and exported comes from a copy in
## which every page is turned. So everything that deals with PDFs finds an ordinary file. The copies can be made again at
## any time and don't belong to the note.

const PdfLinks := preload("res://pdf_links.gd")
const PdfParts := preload("res://pdf_parts.gd")
const SIDE := 2600.0                    # how large the picture of a page gets that can't be turned as a PDF
const DAYS := 60                       # copies nobody made anew for so long go

static var _lock := Mutex.new()
static var _known := {}                # copies of this session, "" for files that can't be turned


static func _dir() -> String:
	return OS.get_user_data_dir().path_join(".turned")


## The copy of a PDF with its pages turned to the right by so many quarters. Empty if that can't be done. Works from any
## thread, and takes a moment the first time.
static func file(path: String, quarters: int) -> String:
	quarters = posmod(quarters, 4)
	if quarters == 0 or path == "":
		return path
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var size := f.get_length()
	f.close()
	var to := _dir().path_join("%s_%d.pdf" % [("%s|%d|%d" % [path.get_file(), size, FileAccess.get_modified_time(path)]).md5_text(), quarters])
	_lock.lock()
	if not _known.has(to):
		_known[to] = to if FileAccess.file_exists(to) or _make(path, to, quarters) else ""
	elif _known[to] != "" and not FileAccess.file_exists(to) and not _make(path, to, quarters):
		_known[to] = ""
	var out: String = _known[to]
	_lock.unlock()
	return out


static func _make(path: String, to: String, quarters: int) -> bool:
	DirAccess.make_dir_recursive_absolute(_dir())
	_tidy()
	var got: Variant = PdfLinks.with_file(path, _turned.bind(quarters))
	if not got is Dictionary or got.is_empty():
		return false
	var tmp := to + ".part"
	if DirAccess.copy_absolute(path, tmp) != OK:
		return false
	var f := FileAccess.open(tmp, FileAccess.READ_WRITE)
	if f == null:
		DirAccess.remove_absolute(tmp)
		return false
	f.seek_end()
	f.store_buffer(got["add"])
	var fine := f.get_error() == OK
	f.close()
	# Is it still the same document, and has it turned?
	if fine:
		var a := PDFImporter.get_all_page_sizes(path)
		var b := PDFImporter.get_all_page_sizes(tmp)
		fine = a.size() == b.size() and a.size() > 0
		if fine and quarters != 2:
			for i in a.size():
				fine = fine and absf(a[i].x - b[i].y) < 2.0 and absf(a[i].y - b[i].x) < 2.0
		PDFImporter.close_doc(tmp)
	if not fine or DirAccess.rename_absolute(tmp, to) != OK:
		DirAccess.remove_absolute(tmp)
		return false
	return true


# What goes behind the end of the file: each page once more, with another angle
static func _turned(b: Dictionary, quarters: int) -> Dictionary:
	var ctx: Dictionary = b["ctx"]
	var f: FileAccess = ctx["file"]
	var pages: Array = b["pages"]
	if pages.is_empty():
		return {}
	var size: int = ctx["file_len"]
	f.seek(maxi(0, size - 4096))
	var sx := PDFImporter._get_rx("startxref\\s+(\\d+)").search_all(PDFImporter._bytes_to_safe_ascii(f.get_buffer(mini(4096, size))))
	if sx.is_empty():
		return {}
	var last := int(sx[-1].get_string(1))
	if last <= 0 or last >= size:
		return {}
	f.seek(last)
	var there := PDFImporter._bytes_to_safe_ascii(f.get_buffer(mini(1 << 21, size - last)))
	var table := there.strip_edges().begins_with("xref")
	var trailer := ""
	if table:
		var at := there.find("trailer")
		trailer = there.substr(at) if at >= 0 else ""
	elif PDFImporter._get_rx("^\\s*\\d+\\s+\\d+\\s+obj").search(there) != null:
		trailer = there.left(there.find("stream"))
	var was := PdfParts.dict(trailer)
	if not was.has("Root"):
		return {}
	var next := int(was.get("Size", "0"))
	for k: int in ctx["xref"]:
		next = maxi(next, k + 1)
	var out := "\n".to_ascii_buffer()
	var places := {}
	for id: int in pages:
		if places.has(id):
			continue
		var bytes := PDFImporter._pdf_get_obj_bytes(ctx, id)
		var body := PDFImporter._bytes_to_safe_ascii(bytes)
		var d := PdfParts.dict(body)
		if not d.has("Parent"):
			d = PdfParts.dict(PDFImporter._get_rx("%[^\\r\\n]*").sub(body, " ", true))      # with comments in it
		if not d.has("Parent") and not d.has("Contents") and not d.has("MediaBox"):
			return {}
		d["Rotate"] = str(posmod(int(PDFImporter._inherited(ctx, id, "/Rotate\\s+([+-]?\\d+)")) + quarters * 90, 360))
		places[id] = size + out.size()
		out.append_array(("%d 0 obj\n%s\nendobj\n" % [id, PdfParts._text(d)]).to_utf8_buffer())
	var ids := places.keys()
	ids.sort()
	var keep := ""
	for k: String in ["Root", "Info", "ID", "Encrypt"]:
		if was.has(k):
			keep += "/%s %s" % [k, was[k]]
	var here := size + out.size()
	if table:
		var t := "xref\n"
		for id: int in ids:
			t += "%d 1\n%010d 00000 n \n" % [id, places[id]]
		if was.has("XRefStm"):
			keep += "/XRefStm %s" % was["XRefStm"]
		out.append_array((t + "trailer\n<</Size %d%s/Prev %d>>\n" % [next, keep, last]).to_ascii_buffer())
	else:
		places[next] = here
		ids.append(next)
		var rows := PackedByteArray()
		var index := ""
		for id: int in ids:
			index += "%d 1 " % id
			var p: int = places[id]
			rows.append_array([1, (p >> 32) & 255, (p >> 24) & 255, (p >> 16) & 255, (p >> 8) & 255, p & 255, 0, 0])
		out.append_array(("%d 0 obj\n<</Type/XRef/Size %d%s/Prev %d/W[1 5 2]/Index[%s]/Length %d>>stream\n" % [next, next + 1, keep, last, index, rows.size()]).to_ascii_buffer())
		out.append_array(rows)
		out.append_array("\nendstream\nendobj\n".to_ascii_buffer())
	out.append_array(("startxref\n%d\n%%%%EOF\n" % here).to_ascii_buffer())
	return {"add": out}


static func _tidy() -> void:
	var now := Time.get_unix_time_from_system()
	for n in DirAccess.get_files_at(_dir()):
		var p := _dir().path_join(n)
		if not _known.has(p) and now - FileAccess.get_modified_time(p) > DAYS * 86400:
			DirAccess.remove_absolute(p)


# ---------------------------------------------------------------- Turning things

## A page after turning, around the same middle
static func rect(r: Rect2, quarters: int) -> Rect2:
	return r if posmod(quarters, 2) == 0 else Rect2(r.get_center() - Vector2(r.size.y, r.size.x) * 0.5, Vector2(r.size.y, r.size.x))


static func point(p: Vector2, around: Vector2, quarters: int) -> Vector2:
	var d := p - around
	match posmod(quarters, 4):
		1: d = Vector2(-d.y, d.x)
		2: d = -d
		3: d = Vector2(d.y, -d.x)
	return around + d


## An entry of the outline
static func mark(e: Dictionary, around: Vector2, quarters: int) -> void:
	var at := point(Vector2(float(e.get("cx", 0.0)), float(e.get("cy", e.get("top_y", 0.0)))), around, quarters)
	if e.has("top_y"):
		e["top_y"] = at.y - (float(e["cy"]) - float(e["top_y"]) if e.has("cy") else 0.0)
	e["cx"] = at.x
	if e.has("cy"):
		e["cy"] = at.y
	if e.has("rect"):
		var r: Array = e["rect"]
		var q := Rect2(point(Vector2(r[0], r[1]), around, quarters), Vector2.ZERO).expand(point(Vector2(r[0] + r[2], r[1] + r[3]), around, quarters))
		e["rect"] = [q.position.x, q.position.y, q.size.x, q.size.y]


## Everything about a page that turning changes, to go back to it
static func state(img: NoteImage) -> Dictionary:
	return {"pdf": img.is_pdf_page, "turn": img.pdf_turn, "path": img.pdf_global_path, "size": img.pdf_base_size, "rel": img.rel_path, "doc": img.pdf_doc_id, "tex": null if img.is_pdf_page else img.texture,
		"thumb": img.pdf_thumb, "night": img.dark_thumb, "stamp": img.dark_stamp}


static func set_state(img: NoteImage, s: Dictionary) -> void:
	img.is_pdf_page = s["pdf"]
	img.pdf_doc_id = s["doc"]
	img.pdf_turn = s["turn"]
	img.pdf_global_path = s["path"]
	img.pdf_base_size = s["size"]
	img.rel_path = s["rel"]
	img.texture = NoteImage.get_pdf_placeholder_texture() if img.is_pdf_page else s["tex"]
	img.pdf_thumb = s["thumb"]
	if img.is_pdf_page and img.pdf_thumb != null:
		img.texture = img.pdf_thumb
	img.pdf_tex_scale = 0.0
	img.pdf_mem_bytes = 0
	img.clear_pdf_tile()
	img.clear_dark()
	if s["night"] != null:
		img.dark_thumb = s["night"]
		img.dark_stamp = s["stamp"]


## Small pictures of a page for the moment until the real ones are there
static func small(s: Dictionary, quarters: int) -> void:
	for k: String in ["thumb", "night"]:
		var tex: Texture2D = s[k]
		s[k] = null
		if tex == null or tex.has_meta("photos") or not (tex.get_meta("rest", []) as Array).is_empty():
			continue
		var im := tex.get_image()
		if im == null or im.is_empty() or im.is_compressed():
			continue
		im.clear_mipmaps()
		if posmod(quarters, 4) == 2:
			im.rotate_180()
		else:
			im.rotate_90(CLOCKWISE if posmod(quarters, 4) == 1 else COUNTERCLOCKWISE)
		im.generate_mipmaps()
		s[k] = ImageTexture.create_from_image(im)


## Turned states of pages: [[page, state, how it was turned before], ...] without those that can't be turned. Give it copies of what it needs, see
## jobs(). For worker threads.
static func work(jobs: Array) -> Array:
	var out: Array = []
	for j: Dictionary in jobs:
		var s: Dictionary = j["state"]
		var path := file(j["source"], s["turn"]) if j["pdf"] else ""
		if path != "":
			s["path"] = path
		else:
			# A page that is a picture. One of a locked or broken PDF becomes one.
			var im: Image = null
			if j["pdf"]:
				im = PDFImporter.render_page(j["path"], j["index"], clampf(SIDE / maxf(1.0, maxf(s["size"].x, s["size"].y)), 1.0, 5.0))
			elif FileAccess.file_exists(j["file"]):
				im = Image.load_from_file(j["file"])
			if im == null or im.is_empty():
				continue
			s.merge({"pdf": false, "turn": 0, "path": "", "rel": j["rel"], "doc": j["doc"]}, true)
			DirAccess.make_dir_recursive_absolute((j["to"] as String).get_base_dir())
			if j["by"] == 2:
				im.rotate_180()
			else:
				im.rotate_90(CLOCKWISE if j["by"] == 1 else COUNTERCLOCKWISE)
			if im.save_webp(j["to"]) != OK:
				continue
			s["img"] = im
		out.append([j["page"], s, j["was"]])
	return out


static func jobs(c: InkCanvas, pages: Array[NoteImage], quarters: int) -> Array:
	var out: Array = []
	for img in pages:
		var s := state(img)
		if quarters % 2 != 0:
			s["size"] = Vector2(img.pdf_base_size.y, img.pdf_base_size.x)
		var j := {"page": img, "state": s, "pdf": img.is_pdf_page, "by": posmod(quarters, 4)}
		if img.is_pdf_page:
			s["turn"] = posmod(img.pdf_turn + quarters, 4)
		j.merge({"source": img.pdf_file(), "path": img.pdf_global_path, "index": img.pdf_page_index, "doc": img.get_pdf_group_key(), "was": img.pdf_turn})
		j["file"] = ProjectSettings.globalize_path(c._get_note_base_dir().path_join(img.rel_path))
		var name_ := "page_%d_%d_%d.webp" % [Time.get_unix_time_from_system(), Time.get_ticks_usec() % 10000000, out.size()]
		j["to"] = ProjectSettings.globalize_path(c._get_note_assets_dir().path_join(name_))
		j["rel"] = c._get_note_assets_rel_dir().path_join(name_)
		out.append(j)
	return out

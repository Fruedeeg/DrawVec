class_name StemTools
extends RefCounted

const StickerLibrary := preload("res://sticker_library.gd")
const USER_STAMPS_PATH := "user://vector_stamps.json"
const STAMP_IMAGES_DIR := "user://stamp_images"


static func load_user_stamps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(USER_STAMPS_PATH):
		return out
	var txt := FileAccess.get_file_as_string(USER_STAMPS_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Array:
		for item in parsed:
			if item is Dictionary and (item.has("paths") or item.has("img_path") or item.has("items") or item.has("svg")):
				out.append(item)
	return out


static func save_user_stamps(stamps: Array[Dictionary]) -> void:
	var f := FileAccess.open(USER_STAMPS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(stamps))
	f.close()


static func delete_user_stamp(stamp_id: String) -> void:
	var list := load_user_stamps()
	var kept: Array[Dictionary] = []
	for st in list:
		if str(st.get("id", "")) == stamp_id:
			var ip := str(st.get("img_path", ""))
			if not ip.is_empty() and FileAccess.file_exists(ip):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(ip))
			for f in sticker_files(st):
				if FileAccess.file_exists(f):
					DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
		else:
			kept.append(st)
	save_user_stamps(kept)


static func create_stamp_from_image(stamp_name: String, img: Image) -> Dictionary:
	if img == null or img.is_empty():
		return {}
	var abs_dir := ProjectSettings.globalize_path(STAMP_IMAGES_DIR)
	if not DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.make_dir_recursive_absolute(abs_dir)
	var sid := _new_id("img")
	var rel := "%s/%s.png" % [STAMP_IMAGES_DIR, sid]
	var abs_p := ProjectSettings.globalize_path(rel)
	var save_img := img.duplicate() as Image
	var max_side := 2048
	if save_img.get_width() > max_side or save_img.get_height() > max_side:
		var sc := float(max_side) / float(maxi(save_img.get_width(), save_img.get_height()))
		save_img.resize(maxi(1, roundi(save_img.get_width() * sc)), maxi(1, roundi(save_img.get_height() * sc)), Image.INTERPOLATE_LANCZOS)
	if save_img.save_png(abs_p) != OK:
		return {}
	return {
		"id": sid,
		"kind": "image",
		"name": stamp_name.strip_edges() if not stamp_name.strip_edges().is_empty() else "Image Stamp",
		"img_path": rel
	}


static func load_stamp_image(stamp: Dictionary) -> Image:
	var p := str(stamp.get("img_path", ""))
	if p.is_empty():
		return null
	var gp := ProjectSettings.globalize_path(p)
	if not FileAccess.file_exists(gp):
		return null
	var img := Image.load_from_file(gp)
	return img if (img != null and not img.is_empty()) else null


static func instantiate_stamp_strokes(stamp: Dictionary, center_world: Vector2, scale_world: float, fallback_color: Color, base_width: float = 2.4) -> Array[Stroke]:
	var out: Array[Stroke] = []
	var paths: Array = stamp.get("paths", [])
	var sc := maxf(12.0, scale_world)
	for pd in paths:
		if not (pd is Dictionary):
			continue
		var raw_pts: Array = pd.get("pts", [])
		if raw_pts.is_empty():
			continue
		var s := Stroke.new()
		var col_hex := str(pd.get("col", ""))
		s.color = Color.html(col_hex) if not col_hex.is_empty() else fallback_color
		s.is_highlighter = bool(pd.get("hl", false))
		if s.is_highlighter:
			s.opacity = clampf(float(pd.get("op", 0.48)), 0.05, 1.0)
		var w := maxf(0.6, base_width * float(pd.get("w", 1.0)))
		for pt in raw_pts:
			if pt is Array and pt.size() >= 2:
				s.add_point(center_world + Vector2(float(pt[0]), float(pt[1])) * sc, w)
		if s.points.size() == 1:
			s.add_point(s.points[0] + Vector2(0.1, 0.0), w)
		s.finalize()
		out.append(s)
	return out


# ---- Stickers of any content
#
# {"kind": "bundle", "w", "h", "items": [{"t": "s"|"i"|"t", "d": ...}]}: the same data a note
# stores for each object, moved so that the top left corner is at (0, 0). Images keep their
# pixels in a file of their own. Stickers saved by older versions stay readable.

static func sticker_files(st: Dictionary) -> PackedStringArray:
	var out := PackedStringArray([thumb_path(st)])
	if str(st.get("svg", "")) != "":
		out.append(str(st["svg"]))
	for e in st.get("items", []):
		if e is Dictionary and e.get("t", "") == "i":
			out.append(str(e["d"].get("file", "")))
	return out


static func thumb_path(st: Dictionary) -> String:
	return "%s/%s_thumb.png" % [STAMP_IMAGES_DIR, str(st.get("id", ""))]


static func create_sticker(sticker_name: String, items: Array, rect: Rect2) -> Dictionary:
	if items.is_empty():
		return {}
	DirAccess.make_dir_recursive_absolute(STAMP_IMAGES_DIR)
	var id := "stk_%d_%d" % [Time.get_unix_time_from_system(), randi() % 100000]
	var out: Array = []
	for it: Object in items:
		if it is Stroke:
			var s: Stroke = Stroke.from_dict((it as Stroke).to_dict())
			s.translate(-rect.position)
			out.append({"t": "s", "d": s.to_dict()})
		elif it is NoteText:
			var d: Dictionary = (it as NoteText).to_dict()
			d["x"] = float(d["x"]) - rect.position.x
			d["y"] = float(d["y"]) - rect.position.y
			d.erase("gid")
			out.append({"t": "t", "d": d})
		elif it is NoteImage:
			var ni := it as NoteImage
			var px := _image_pixels(ni)
			if px == null:
				continue
			var file := "%s/%s_%d.webp" % [STAMP_IMAGES_DIR, id, out.size()]
			if px.save_webp(file, px.detect_alpha() == Image.ALPHA_NONE, 0.92) != OK:
				continue
			var r := Rect2(ni.rect.position - rect.position, ni.rect.size)
			out.append({"t": "i", "d": {"file": file, "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y, "rot": ni.rotation, "look": ni.dark_look}})
	if out.is_empty():
		return {}
	return {"id": id, "kind": "bundle", "name": sticker_name, "w": rect.size.x, "h": rect.size.y, "items": out}


static func _image_pixels(ni: NoteImage) -> Image:
	var img: Image = null
	if ni.is_pdf_page and ni.pdf_global_path != "":
		# The texture on screen may only be a small preview; take the page itself.
		var longest := maxf(1.0, maxf(ni.pdf_base_size.x, ni.pdf_base_size.y))
		img = PDFImporter.render_page(ni.pdf_global_path, ni.pdf_page_index, clampf(1600.0 / longest, 1.0, 3.0))
	if (img == null or img.is_empty()) and ni.texture != null:
		img = ni.texture.get_image()
	if img == null or img.is_empty():
		return null
	img = img.duplicate()
	if img.is_compressed() and img.decompress() != OK:
		return null
	img.clear_mipmaps()
	var m := maxi(img.get_width(), img.get_height())
	if m > 1600:
		img.resize(maxi(1, img.get_width() * 1600 / m), maxi(1, img.get_height() * 1600 / m), Image.INTERPOLATE_LANCZOS)
	return img


## Fresh objects for any sticker, old or new: {"strokes", "images", "texts", "rect"}.
static func instantiate_sticker(st: Dictionary) -> Dictionary:
	var strokes: Array[Stroke] = []
	var images: Array[NoteImage] = []
	var texts: Array[NoteText] = []
	var kind := str(st.get("kind", "vector"))
	if kind == "image":
		var im := load_stamp_image(st)
		if im != null:
			images.append(NoteImage.create_from_image(im, Vector2.ZERO, 220.0))
			images[-1].dark_look = NoteImage.Look.KEEP
	elif kind == "svg":
		var pic := render_svg(st, 1000)
		if pic != null:
			var ni := NoteImage.new()
			ni.dark_look = dark_look_of(st)
			ni.texture = NoteImage.make_mipmapped_texture(pic)
			ni.rect = Rect2(Vector2.ZERO, natural_size(st))
			images.append(ni)
	elif kind == "vector":
		strokes = instantiate_stamp_strokes(st, Vector2.ZERO, 110.0, Color.BLACK, 2.2)
	for e in st.get("items", []):
		var d: Dictionary = e["d"]
		match e["t"]:
			"s":
				var s := Stroke.from_dict(d)
				if s != null:
					strokes.append(s)
			"t":
				var t := NoteText.from_dict(d)
				if t != null:
					texts.append(t)
			"i":
				var img: Image = Image.load_from_file(ProjectSettings.globalize_path(d["file"])) if FileAccess.file_exists(d["file"]) else null
				if img != null and not img.is_empty():
					var ni := NoteImage.new()
					ni.texture = NoteImage.make_mipmapped_texture(img)
					ni.rect = Rect2(d["x"], d["y"], d["w"], d["h"])
					ni.rotation = float(d.get("rot", 0.0))
					ni.dark_look = clampi(int(d.get("look", 0)), 0, 3) as NoteImage.Look
					images.append(ni)
	var rect := Rect2()
	var first := true
	for arr: Array in [strokes, images, texts]:
		for o in arr:
			var b: Rect2 = o.bounds if o is Stroke else o.get_bounds()
			rect = b if first else rect.merge(b)
			first = false
	return {"strokes": strokes, "images": images, "texts": texts, "rect": rect}


# ---- Packs
#
# Every sticker of the user's own carries the name of its pack; without one it is in MY_PACK.
# Empty packs, favorites and what was used last are kept in a small file next to the stickers.

const MY_PACK := "My Stickers"
const META_PATH := "user://sticker_meta.json"
const PACK_FILE := "pack.json"
const PICTURES := ["png", "jpg", "jpeg", "webp", "svg", "bmp"]
const PACK_FILES := ["zip", "wastickers", "stickers"]


static func load_meta() -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(META_PATH)) if FileAccess.file_exists(META_PATH) else null
	var m: Dictionary = v if v is Dictionary else {}
	for k in ["packs", "recent", "fav", "hidden"]:
		if not (m.get(k) is Array):
			m[k] = []
	return m


static func save_meta(m: Dictionary) -> void:
	var f := FileAccess.open(META_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(m))


static func pack_of(st: Dictionary) -> String:
	var p := str(st.get("pack", ""))
	return p if p != "" else MY_PACK


# The library's bare lines, drawn without a backing.
const INK_LIKE := ["Curved arrow", "Straight arrow", "Loop arrow", "Down arrow", "Circled", "Wavy line", "Double underline", "Brace"]


static func dark_look_of(st: Dictionary) -> NoteImage.Look:
	var id := str(st.get("id", ""))
	return NoteImage.Look.LIKE_INK if id.begins_with("lib/Arrows/") and INK_LIKE.has(id.get_slice("/", 2)) else NoteImage.Look.KEEP


static func library_pack(pack: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Array in StickerLibrary.PACKS:
		if p[0] == pack:
			for e: Array in p[1]:
				out.append({"id": "lib/%s/%s" % [pack, e[0]], "kind": "svg", "name": e[0], "size": e[1], "src": e[2]})
	return out


## Any sticker by its id, from the library or the user's own.
static func find_sticker(id: String, own: Array[Dictionary]) -> Dictionary:
	if id.begins_with("lib/"):
		for st in library_pack(id.get_slice("/", 1)):
			if st["id"] == id:
				return st
		return {}
	for st in own:
		if str(st.get("id", "")) == id:
			return st
	return {}


static func _svg_text(st: Dictionary) -> String:
	return str(st["src"]) if st.has("src") else (FileAccess.get_file_as_string(str(st.get("svg", ""))) if FileAccess.file_exists(str(st.get("svg", ""))) else "")


static func render_svg(st: Dictionary, longest: int) -> Image:
	var txt := _svg_text(st)
	if txt == "":
		return null
	var probe := Image.new()
	if probe.load_svg_from_string(txt, 0.25) != OK or probe.is_empty():
		return null
	var m := 4.0 * maxf(probe.get_width(), probe.get_height())
	var img := Image.new()
	if img.load_svg_from_string(txt, clampf(longest / m, 0.02, 40.0)) != OK or img.is_empty():
		return null
	return img


static func natural_size(st: Dictionary) -> Vector2:
	if st.get("kind", "") == "svg":
		var img := Image.new()
		if img.load_svg_from_string(_svg_text(st), 0.5) != OK or img.is_empty():
			return Vector2(100, 100)
		var s := Vector2(img.get_size())
		return s / maxf(s.x, s.y) * float(st.get("size", 140))
	if float(st.get("w", 0.0)) > 0.0:
		return Vector2(st["w"], st["h"])
	var pic := load_stamp_image(st)
	if pic != null:
		var ps := Vector2(pic.get_size())
		return ps / maxf(ps.x, ps.y) * 220.0
	return Vector2(110, 110)


static func _new_id(tag: String) -> String:
	return "%s_%d_%d" % [tag, int(Time.get_unix_time_from_system()), randi() % 1000000]


static func sticker_from_svg(sticker_name: String, txt: String) -> Dictionary:
	var img := Image.new()
	if img.load_svg_from_string(txt, 0.25) != OK or img.is_empty() or not img.get_used_rect().has_area():
		return {}
	DirAccess.make_dir_recursive_absolute(STAMP_IMAGES_DIR)
	var id := _new_id("svg")
	var path := "%s/%s.svg" % [STAMP_IMAGES_DIR, id]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {}
	f.store_string(txt)
	return {"id": id, "kind": "svg", "name": sticker_name, "svg": path, "size": 140}


static func _sticker_from_bytes(file: String, bytes: PackedByteArray) -> Dictionary:
	var title := file.get_file().get_basename().replace("_", " ").replace("-", " ").strip_edges()
	var ext := file.get_extension().to_lower()
	if ext == "svg":
		return sticker_from_svg(title, bytes.get_string_from_utf8())
	var img := Image.new()
	var err := ERR_UNAVAILABLE
	match ext:
		"png": err = img.load_png_from_buffer(bytes)
		"jpg", "jpeg": err = img.load_jpg_from_buffer(bytes)
		"webp": err = img.load_webp_from_buffer(bytes)
		"bmp": err = img.load_bmp_from_buffer(bytes)
	if err != OK or img.is_empty():
		return {}
	return create_stamp_from_image(title, trimmed(img))


## Cuts off the empty margin many sticker files come with.
static func trimmed(img: Image) -> Image:
	if img.is_compressed() and img.decompress() != OK:
		return img
	if img.detect_alpha() == Image.ALPHA_NONE:
		return img
	var r := img.get_used_rect()
	if not r.has_area() or r.size == img.get_size():
		return img
	return img.get_region(r)


## Reads pictures and whole packs: SVG, PNG, JPG and WebP files, ZIPs of those, WhatsApp
## .wastickers, and packs exported from here. Returns {"count", "pack", "failed", "ids"}.
static func import_files(paths: PackedStringArray, into: String) -> Dictionary:
	var own := load_user_stamps()
	var res := {"count": 0, "pack": into, "failed": 0, "ids": []}
	var add := func(st: Dictionary, pack: String) -> void:
		if st.is_empty():
			res["failed"] += 1
			return
		st["pack"] = pack
		own.append(st)
		res["count"] += 1
		res["ids"].append(st["id"])
	for p in paths:
		var ext := p.get_extension().to_lower()
		if ext in PICTURES:
			add.call(_sticker_from_bytes(p, FileAccess.get_file_as_bytes(p)), into)
		elif ext in PACK_FILES:
			var zip := ZIPReader.new()
			if zip.open(p) != OK:
				res["failed"] += 1
				continue
			var files := zip.get_files()
			var title := p.get_file().get_basename()
			var known: Array = []
			if files.has(PACK_FILE):
				var pj: Variant = JSON.parse_string(zip.read_file(PACK_FILE).get_string_from_utf8())
				if pj is Dictionary:
					title = str(pj.get("name", title))
					known = pj.get("stickers", []) if pj.get("stickers") is Array else []
			elif files.has("title.txt"):
				title = zip.read_file("title.txt").get_string_from_utf8()
			title = title.strip_edges().left(40)
			if title == "" or title == MY_PACK:
				title = "Imported"
			title = _free_pack_name(title, own)
			if not known.is_empty():
				for d: Variant in known:
					if d is Dictionary:
						add.call(_unpack(d, zip, files), title)
			else:
				for f in files:
					var nm := f.get_file()
					if f.ends_with("/") or nm.begins_with(".") or f.begins_with("__MACOSX") or not (nm.get_extension().to_lower() in PICTURES) or nm.to_lower().begins_with("tray"):
						continue
					if int(res["count"]) >= 400:
						break
					add.call(_sticker_from_bytes(f, zip.read_file(f)), title)
			zip.close()
			res["pack"] = title
	if int(res["count"]) > 0:
		save_user_stamps(own)
	return res


static func _free_pack_name(want: String, own: Array[Dictionary]) -> String:
	var used := {}
	for st in own:
		used[pack_of(st)] = true
	for p: Array in StickerLibrary.PACKS:
		used[p[0]] = true
	var out := want
	var i := 2
	while used.has(out):
		out = "%s %d" % [want, i]
		i += 1
	return out


# One sticker of an exported pack, with its files moved in under new names.
static func _unpack(d: Dictionary, zip: ZIPReader, files: PackedStringArray) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(STAMP_IMAGES_DIR)
	var st := d.duplicate(true)
	var id := _new_id("stk")
	st["id"] = id
	var n := [0]
	var take := func(name_in_zip: Variant) -> String:
		var z := "files/" + str(name_in_zip).get_file()
		if not files.has(z):
			return ""
		var dst := "%s/%s_%d.%s" % [STAMP_IMAGES_DIR, id, n[0], z.get_extension()]
		n[0] += 1
		var f := FileAccess.open(dst, FileAccess.WRITE)
		if f == null:
			return ""
		f.store_buffer(zip.read_file(z))
		return dst
	for k in ["svg", "img_path"]:
		if st.has(k):
			st[k] = take.call(st[k])
			if st[k] == "":
				return {}
	for e: Variant in st.get("items", []):
		if e is Dictionary and e.get("t", "") == "i" and e.get("d") is Dictionary:
			e["d"]["file"] = take.call(e["d"].get("file", ""))
	return st


## Writes a pack as a ZIP. It opens here with everything editable; the pictures inside also work
## in other apps.
static func export_pack(pack: String, list: Array[Dictionary], path: String) -> bool:
	var zip := ZIPPacker.new()
	if zip.open(path) != OK:
		return false
	var out: Array = []
	var put := func(file: String) -> String:
		if FileAccess.file_exists(file):
			zip.start_file("files/" + file.get_file())
			zip.write_file(FileAccess.get_file_as_bytes(file))
			zip.close_file()
		return file.get_file()
	for st in list:
		var d := st.duplicate(true)
		for k in ["id", "pack"]:
			d.erase(k)
		for k in ["svg", "img_path"]:
			if d.has(k):
				d[k] = put.call(str(d[k]))
		for e: Variant in d.get("items", []):
			if e is Dictionary and e.get("t", "") == "i":
				e["d"]["file"] = put.call(str(e["d"].get("file", "")))
		if d.has("items") and FileAccess.file_exists(thumb_path(st)):
			zip.start_file("pictures/%s.png" % str(st.get("name", "Sticker")).validate_filename())
			zip.write_file(FileAccess.get_file_as_bytes(thumb_path(st)))
			zip.close_file()
		out.append(d)
	zip.start_file(PACK_FILE)
	zip.write_file(JSON.stringify({"app": "InkNotes", "name": pack, "stickers": out}).to_utf8_buffer())
	zip.close_file()
	return zip.close() == OK


## The separate pictures on a see-through sticker sheet, in reading order. Fewer than two parts
## means it is one sticker.
static func sheet_parts(img: Image) -> Array[Rect2i]:
	var none: Array[Rect2i] = []
	if img.is_compressed() or img.detect_alpha() == Image.ALPHA_NONE:
		return none
	var k := maxf(1.0, maxf(img.get_width(), img.get_height()) / 220.0)
	var small := img.duplicate() as Image
	small.convert(Image.FORMAT_RGBA8)
	small.resize(maxi(1, int(img.get_width() / k)), maxi(1, int(img.get_height() / k)), Image.INTERPOLATE_BILINEAR)
	var w := small.get_width()
	var h := small.get_height()
	var px := small.get_data()
	var seen := PackedByteArray()
	seen.resize(w * h)
	var out: Array[Rect2i] = []
	for start in w * h:
		if seen[start] or px[start * 4 + 3] < 24:
			continue
		var stack := PackedInt32Array([start])
		seen[start] = 1
		var r := Rect2i(start % w, start / w, 1, 1)
		var area := 0
		while not stack.is_empty():
			var i := stack[stack.size() - 1]
			stack.remove_at(stack.size() - 1)
			area += 1
			var x := i % w
			var y := i / w
			r = r.merge(Rect2i(x, y, 1, 1))
			for dy in range(maxi(0, y - 1), mini(h, y + 2)):
				for dx in range(maxi(0, x - 1), mini(w, x + 2)):
					var j := dy * w + dx
					if seen[j] == 0 and px[j * 4 + 3] >= 24:
						seen[j] = 1
						stack.append(j)
		if area >= 30:
			out.append(r)
	# Loose dots and dashes belong to the picture they touch or sit inside.
	var merged := true
	while merged:
		merged = false
		for a in out.size():
			for b in range(a + 1, out.size()):
				if out[a].grow(1).intersects(out[b]):
					out[a] = out[a].merge(out[b])
					out.remove_at(b)
					merged = true
					break
			if merged:
				break
	if out.size() < 2 or out.size() > 120:
		return none
	out.sort_custom(func(p: Rect2i, q: Rect2i) -> bool:
		return p.position.x < q.position.x if absi(p.get_center().y - q.get_center().y) < mini(p.size.y, q.size.y) / 2 else p.position.y < q.position.y
	)
	var full: Array[Rect2i] = []
	for r in out:
		full.append(Rect2i(Vector2i(Vector2(r.position) * k), Vector2i((Vector2(r.size) * k).ceil())).grow(ceili(k)).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	return full


## Replaces a sheet by its single stickers.
static func split_sheet(id: String) -> int:
	var own := load_user_stamps()
	var st := find_sticker(id, own)
	var img := load_stamp_image(st)
	if img == null:
		return 0
	var parts := sheet_parts(img)
	var i := 0
	for r in parts:
		var one := create_stamp_from_image("%s %d" % [str(st.get("name", "Sticker")), i + 1], trimmed(img.get_region(r)))
		if not one.is_empty():
			one["pack"] = pack_of(st)
			own.append(one)
			i += 1
	if i > 0:
		save_user_stamps(own)
		delete_user_stamp(id)
	return i

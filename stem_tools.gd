class_name StemTools
extends RefCounted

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
			if item is Dictionary and (item.has("paths") or item.has("img_path") or item.has("items")):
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
	var sid := "img_%d_%d" % [Time.get_unix_time_from_system(), randi() % 10000]
	var rel := "%s/%s.png" % [STAMP_IMAGES_DIR, sid]
	var abs_p := ProjectSettings.globalize_path(rel)
	var save_img := img.duplicate() as Image
	var max_side := 1024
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
			out.append({"t": "i", "d": {"file": file, "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y, "rot": ni.rotation}})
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
					images.append(ni)
	var rect := Rect2()
	var first := true
	for arr: Array in [strokes, images, texts]:
		for o in arr:
			var b: Rect2 = o.bounds if o is Stroke else o.get_bounds()
			rect = b if first else rect.merge(b)
			first = false
	return {"strokes": strokes, "images": images, "texts": texts, "rect": rect}

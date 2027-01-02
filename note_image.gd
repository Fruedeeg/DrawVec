class_name NoteImage
extends RefCounted

const PictureLook := preload("res://picture_look.gd")

var texture: Texture2D
var rect: Rect2                     # World coordinates
var rotation: float = 0.0           # Angle in radians
var snap := Rect2()                  # a snapshot of the page: the part that was selected, the rest is room for cropping
var crop := Rect2(0, 0, 1, 1)       # the part of the picture file that is shown

# Asset Reference Fields
var rel_path: String = ""           # Relative path to asset file inside note assets folder
var is_pdf_page: bool = false
var pdf_page_index: int = 0
var pdf_doc_id: String = ""
var group_id: String = ""
var layer_id: String = ""
# How a dark page shows it. Stickers keep their colors: a face turned inside out is no fun.
# Bare lines and arrows are ink, and turn light like ink does.
# LIKE_PAGE: turned dark like a PDF page, because somebody asked for it.
enum Look { AS_SET, KEEP, LIKE_INK, LIKE_PAGE }
var dark_look := Look.AS_SET
var pdf_base_size := Vector2.ZERO
var pdf_thumb: Texture2D
var pdf_tex_scale := 0.0   # scale the current full-res texture was rendered at
var pdf_global_path := ""    # what the page is drawn from
var pdf_turn := 0            # by how many quarters it was turned to the right. Then that is a copy, see page_turn.gd
var _pdf_file := ""          # and this the PDF of the note
var pdf_tile_tex: ImageTexture = null
var pdf_tile_uv_rect: Rect2 = Rect2()
var pdf_tile_scale: float = 0.0
var pdf_last_used_msec: int = 0
var pdf_mem_bytes: int = 0
# The same for its dark twin, see pdf_twins.gd. Its textures are shown as they are.
var dark_thumb: Texture2D
var dark_tex: Texture2D
var dark_scale := 0.0
var dark_tile: Texture2D
var dark_tile_uv := Rect2()
var dark_tile_scale := 0.0
var dark_stamp := 0        # the look they were made for
var dark_since := 0        # when it came into view, while nobody knows yet whether there is a twin
# A snapshot taken in dark mode also has a file with what the dark page looked like. It counts for that look only.
var night_look := 0
var night: Texture2D       # all of that file, also when the picture is cropped
var _night_asked := false
static var _pdf_placeholder_tex: ImageTexture = null


static func get_pdf_placeholder_texture() -> ImageTexture:
	if _pdf_placeholder_tex == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.98, 0.98, 0.98, 1.0))
		_pdf_placeholder_tex = ImageTexture.create_from_image(img)
	return _pdf_placeholder_tex


## iPads and phones: the system closes apps that take too much memory.
static func small_device() -> bool:
	return OS.get_name() in ["iOS", "Android"]


## A picture from a file, no larger than the graphics chip can take. From any thread, null if it can't be read.
static func load_file(path: String) -> Image:
	if not FileAccess.file_exists(path):
		return null
	var im := Image.load_from_file(path)
	if im == null or im.is_empty():
		return null
	var most := 4096 if small_device() else 16384
	var side := maxi(im.get_width(), im.get_height())
	if side > most:
		if im.is_compressed():
			im.decompress()
		im.clear_mipmaps()
		im.resize(maxi(1, im.get_width() * most / side), maxi(1, im.get_height() * most / side), Image.INTERPOLATE_BILINEAR)
	return im


static func clear_static_caches() -> void:
	PictureLook.finish()
	_pdf_placeholder_tex = null

static func make_mipmapped_texture(img: Image) -> ImageTexture:
	if img == null or img.is_empty():
		return null
	if not img.is_compressed() and not img.has_mipmaps():
		img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var small: Image = PictureLook.small_of(img)
	if small != null:
		tex.set_meta("small", small)     # to find out how it should look on a dark page
	return tex


static func create_from_image(img: Image, world_center: Vector2, max_world_size: float = 350.0) -> NoteImage:
	var item := NoteImage.new()
	item.texture = make_mipmapped_texture(img)

	var w := float(img.get_width())
	var h := float(img.get_height())
	var aspect := w / maxf(1.0, h)
	var size: Vector2
	if w > h:
		size = Vector2(max_world_size, max_world_size / aspect)
	else:
		size = Vector2(max_world_size * aspect, max_world_size)

	item.rect = Rect2(world_center - size * 0.5, size)
	item.rotation = 0.0
	return item


## A part of a picture that stays whole on the graphics card, so cropping costs nothing.
static func part_of(whole: Texture2D, part: Rect2) -> AtlasTexture:
	var t := AtlasTexture.new()
	var s := whole.get_size()
	var a := (part.position * s).round()
	t.atlas = whole
	t.region = Rect2(a, ((part.end * s).round() - a).max(Vector2.ONE))
	t.filter_clip = true
	if whole.has_meta("parts"):
		# A fresh snapshot, whose picture is still on its way. See _snap_arrived in ink_canvas.gd.
		(whole.get_meta("parts") as Array).append(t)
	return t


## Where the dark version of a picture is
static func night_path(path: String) -> String:
	return path.get_basename() + ".dark.jpg"


## Loads the dark version in the background. done: called when it is there, or when there is none after all
func ask_night(base_dir: String, done: Callable) -> void:
	if _night_asked or night != null:
		return
	_night_asked = true
	var path := night_path(base_dir.path_join(rel_path))
	PictureLook.in_background(func() -> void:
		var tex := _read_night(path)
		(func() -> void:
			_night_asked = false
			if tex == null:
				night_look = 0
			elif night == null:
				night = tex
			if done.is_valid():
				done.call()
		).call_deferred()
	)


## The same for somebody who can wait
func take_night(base_dir: String) -> void:
	if night == null and night_look != 0:
		night = _read_night(night_path(base_dir.path_join(rel_path)))
		if night == null:
			night_look = 0


static func _read_night(path: String) -> Texture2D:
	var im: Image = Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if im == null or im.is_empty():
		return null
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


func is_cropped() -> bool:
	return crop != Rect2(0, 0, 1, 1)


## The part of a loaded file that is shown. Works from any thread.
func cropped(im: Image) -> Image:
	if im == null or im.is_empty() or not is_cropped():
		return im
	var s := Vector2(im.get_size())
	var a := Vector2i((crop.position * s).round())
	var b := Vector2i((crop.end * s).round())
	if im.is_compressed():
		im.decompress()
	var part := im.get_region(Rect2i(a, (b - a).max(Vector2i.ONE)))
	part.clear_mipmaps()
	part.generate_mipmaps()
	return part


func is_pdf_document_page() -> bool:
	return is_pdf_page or pdf_doc_id != ""


## Is there any picture of the light page?
func has_light() -> bool:
	return texture != null and texture != _pdf_placeholder_tex


func clear_pdf_tile() -> void:
	pdf_tile_tex = null
	pdf_tile_uv_rect = Rect2()
	pdf_tile_scale = 0.0


func clear_dark_tile() -> void:
	dark_tile = null
	dark_tile_uv = Rect2()
	dark_tile_scale = 0.0


## thumb: the small one too
func clear_dark(thumb := true) -> void:
	dark_tex = null
	dark_scale = 0.0
	clear_dark_tile()
	if thumb:
		dark_thumb = null
		dark_stamp = 0


## The PDF of the note this page is from
func pdf_file() -> String:
	return pdf_global_path if pdf_turn == 0 or _pdf_file == "" else _pdf_file


func set_pdf_file(path: String) -> void:
	_pdf_file = path
	pdf_global_path = path
	if pdf_turn != 0:
		var turned: String = load("res://page_turn.gd").file(path, pdf_turn)
		if turned != "":
			pdf_global_path = turned


func get_pdf_group_key() -> String:
	return pdf_doc_id if pdf_doc_id != "" else rel_path


func translate(delta: Vector2) -> void:
	rect.position += delta


func rotate_around(pivot: Vector2, angle: float) -> void:
	var c := rect.get_center()
	var new_c := pivot + (c - pivot).rotated(angle)
	rect.position = new_c - rect.size * 0.5
	rotation = wrapf(rotation + angle, -PI, PI)


func scale_around(pivot: Vector2, factor: Vector2) -> void:
	var p_min := pivot + (rect.position - pivot) * factor
	var p_max := pivot + (rect.position + rect.size - pivot) * factor
	rect.position = p_min.min(p_max)
	rect.size = (p_max - p_min).abs()


func has_point(p: Vector2) -> bool:
	if is_zero_approx(rotation):
		return rect.has_point(p)
	var local_p := (p - rect.get_center()).rotated(-rotation)
	return Rect2(-rect.size * 0.5, rect.size).has_point(local_p)


func get_corners() -> Array[Vector2]:
	var c := rect.get_center()
	var hs := rect.size * 0.5
	var unrotated = [
		Vector2(-hs.x, -hs.y),
		Vector2(hs.x, -hs.y),
		Vector2(hs.x, hs.y),
		Vector2(-hs.x, hs.y)
	]
	var res: Array[Vector2] = []
	for pt in unrotated:
		res.append(c + pt.rotated(rotation))
	return res


func get_bounds() -> Rect2:
	if is_zero_approx(rotation):
		return rect
	var corners := get_corners()
	var mn := corners[0]
	var mx := corners[0]
	for pt in corners:
		mn = mn.min(pt)
		mx = mx.max(pt)
	return Rect2(mn, mx - mn)


func is_fully_inside_polygon(poly: PackedVector2Array) -> bool:
	if poly.size() < 3:
		return false
	for c in get_corners():
		if not Geometry2D.is_point_in_polygon(c, poly):
			return false
	return true


func border_intersects_polygon(poly: PackedVector2Array) -> bool:
	if poly.size() < 2:
		return false
	var corners := get_corners()
	for i in range(4):
		var a = corners[i]
		var b = corners[(i + 1) % 4]
		for j in range(poly.size()):
			var p1 = poly[j]
			var p2 = poly[(j + 1) % poly.size()]
			if Geometry2D.segment_intersects_segment(a, b, p1, p2) != null:
				return true
	return false


func is_touched_by_polygon(poly: PackedVector2Array) -> bool:
	if poly.size() < 3:
		return false
	if is_fully_inside_polygon(poly):
		return true
	if Geometry2D.is_point_in_polygon(rect.get_center(), poly):
		return true
	return border_intersects_polygon(poly)


## Saves clean relative paths without embedding large image buffers
func to_dict() -> Dictionary:
	var d := {
		"x": rect.position.x,
		"y": rect.position.y,
		"w": rect.size.x,
		"h": rect.size.y,
		"rot": rotation,
		"rel_path": rel_path
	}
	if is_pdf_page:
		d["is_pdf"] = true
		d["page"] = pdf_page_index
		d["pdf_w"] = pdf_base_size.x
		d["pdf_h"] = pdf_base_size.y
		if pdf_turn != 0:
			d["turn"] = pdf_turn
	if pdf_doc_id != "":
		d["pdf_doc"] = pdf_doc_id
		d["page"] = pdf_page_index
	if not group_id.is_empty():
		d["gid"] = group_id
	if not layer_id.is_empty():
		d["ly"] = layer_id
	if dark_look != Look.AS_SET:
		d["look"] = dark_look
	if is_cropped():
		d["crop"] = [crop.position.x, crop.position.y, crop.size.x, crop.size.y]
	if snap.has_area():
		d["snap"] = [snap.position.x, snap.position.y, snap.size.x, snap.size.y]
	if night_look != 0:
		d["night"] = night_look
	return d


static func _num(v: Variant, fallback: float) -> float:
	return float(v) if (v is float or v is int) else fallback


static func _flag(v: Variant, fallback: bool = false) -> bool:
	return bool(v) if (v is bool or v is int or v is float) else fallback


static func read_snap(d: Dictionary) -> Rect2:
	var k: Variant = d.get("snap")
	if not (k is Array and k.size() == 4) or (k as Array).any(func(v: Variant) -> bool: return not (v is float or v is int)):
		return Rect2()
	return Rect2(float(k[0]), float(k[1]), float(k[2]), float(k[3]))


static func read_crop(d: Dictionary) -> Rect2:
	var k: Variant = d.get("crop")
	if not (k is Array and k.size() == 4) or (k as Array).any(func(v: Variant) -> bool: return not (v is float or v is int)):
		return Rect2(0, 0, 1, 1)
	var r := Rect2(float(k[0]), float(k[1]), float(k[2]), float(k[3])).intersection(Rect2(0, 0, 1, 1))
	return r if r.size.x > 0.0005 and r.size.y > 0.0005 else Rect2(0, 0, 1, 1)


static func from_dict(d: Dictionary, note_base_dir: String, defer_asset_load: bool = false) -> NoteImage:
	var item := NoteImage.new()
	item.rect = Rect2(_num(d.get("x"), 0.0), _num(d.get("y"), 0.0), _num(d.get("w"), 1.0), _num(d.get("h"), 1.0))
	item.rotation = _num(d.get("rot"), 0.0)
	item.rel_path = str(d.get("rel_path", "")) if d.get("rel_path", "") is String else ""
	item.is_pdf_page = _flag(d.get("is_pdf", false))
	item.pdf_page_index = int(_num(d.get("page"), 0.0))
	item.pdf_doc_id = str(d.get("pdf_doc", ""))
	item.group_id = str(d.get("gid", ""))
	item.layer_id = str(d.get("ly", ""))
	item.crop = read_crop(d)
	item.snap = read_snap(d)
	item.night_look = int(_num(d.get("night"), 0.0))
	item.dark_look = clampi(int(_num(d.get("look"), 0.0)), 0, 3) as Look

	# 1. Load by file reference
	if item.rel_path != "":
		var full_path := note_base_dir + "/" + item.rel_path
		if item.is_pdf_page:
			var gp := ProjectSettings.globalize_path(full_path)
			item.pdf_turn = posmod(int(_num(d.get("turn"), 0.0)), 4)
			item.set_pdf_file(gp)
			item.pdf_base_size = Vector2(_num(d.get("pdf_w"), 0.0), _num(d.get("pdf_h"), 0.0))
			if item.pdf_base_size == Vector2.ZERO and item.rect.size.x > 0.0 and item.rect.size.y > 0.0:
				item.pdf_base_size = item.rect.size
			if FileAccess.file_exists(gp):
				if defer_asset_load:
					item.texture = get_pdf_placeholder_texture()
					item.pdf_thumb = null
					item.pdf_tex_scale = 0.0
				else:
					var t := PDFImporter.render_thumb(item.pdf_global_path, item.pdf_page_index)
					if not t.is_empty():
						item.pdf_base_size = t.size
						item.pdf_thumb = t.thumb
						item.texture = t.thumb
		else:
			if FileAccess.file_exists(full_path):
				if defer_asset_load:
					return item
				var img := load_file(full_path)
				if img != null and not img.is_empty():
					item.texture = make_mipmapped_texture(item.cropped(img))

	# 2. Backward compatibility: auto-migrate legacy Base64 notes to WebP
	elif d.has("png"):
		var raw: PackedByteArray = Marshalls.base64_to_raw(d["png"])
		var img := Image.new()
		if img.load_png_from_buffer(raw) == OK:
			item.texture = make_mipmapped_texture(img)
			var assets_dir := note_base_dir + "/assets"
			if not DirAccess.dir_exists_absolute(assets_dir):
				DirAccess.make_dir_recursive_absolute(assets_dir)
			var fname := "migrated_%d_%d.webp" % [Time.get_unix_time_from_system(), randi() % 1000]
			var fpath := assets_dir + "/" + fname
			img.save_webp(fpath, false, 0.85)
			item.rel_path = "assets/" + fname

	if item.texture == null:
		return null
	return item

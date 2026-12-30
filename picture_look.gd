extends RefCounted
## How pictures look on a dark page. A photo stays as it is. A drawing on white paper, a screenshot of text or black
## lines on nothing would glare or disappear there: those turn dark the way a PDF page does (pdf_look.gd).

const PdfLook := preload("res://pdf_look.gd")
const ALL := Rect2(0, 0, 1, 1)
const SIDE := 480        # how large a picture gets looked at
const PAGE := Color(10, 3, 0, 1)       # drawn like a page
const INK := Color(12, 12, 12, 1)      # drawn like ink

static var _next := 0                  # the frame in which the next one may be read back from the graphics chip


## What is known about a picture: [] for one that stays as it is, a list like the ones in pdf_look.gd for one that turns
## dark, null while somebody is still looking. done: called when that changes
static func of(tex: Texture2D, done: Callable) -> Variant:
	var got: Variant = tex.get_meta("dark", 0)
	if got is Array:
		return got
	if got is bool:
		return null
	var small: Image = tex.get_meta("small", null)
	if small == null:
		# Not made by NoteImage. Reading it back takes a moment, so only one at a time.
		if tex.has_meta("parts") or Engine.get_process_frames() < _next:
			done.call_deferred()
			return null
		_next = Engine.get_process_frames() + 3
		small = tex.get_image()
		if small == null or small.is_empty():
			tex.set_meta("dark", [])
			return []
	else:
		tex.remove_meta("small")
	tex.set_meta("dark", true)
	WorkerThreadPool.add_task(func() -> void:
		var list := look_at(small)
		var solid := _solid(small)
		var light := Image.new()
		light.copy_from(small)
		light.clear_mipmaps()
		light.convert(Image.FORMAT_L8)
		light.resize(24, 24, Image.INTERPOLATE_BILINEAR if light.get_width() < 200 else Image.INTERPOLATE_TRILINEAR)
		(func() -> void:
			tex.set_meta("dark", list)
			tex.set_meta("solid", solid)
			tex.set_meta("light", light)
			if done.is_valid():
				done.call()
		).call_deferred()
	)
	return null


## Does it cover what is below it? Known as soon as of() is.
static func is_solid(tex: Texture2D) -> bool:
	return tex.get_meta("solid", false)


static func glare(tex: Texture2D) -> float:
	var light: Image = tex.get_meta("light", null)
	if light == null:
		return 0.0
	if not tex.has_meta("glare"):
		var sum := 0
		for v in light.get_data():
			sum += v
		tex.set_meta("glare", smoothstep(0.4, 0.8, sum / 255.0 / 576.0))
	return tex.get_meta("glare")


static func light_at(tex: Texture2D, at: Vector2) -> float:
	var light: Image = tex.get_meta("light", null)
	return light.get_pixelv(Vector2i((at * 24.0).clamp(Vector2.ZERO, Vector2(23, 23)))).r if light != null else -1.0


static func _solid(img: Image) -> bool:
	if img.detect_alpha() == Image.ALPHA_NONE:
		return true
	var n := 0
	var full := 0
	for y in range(1, img.get_height(), 7):
		for x in range(1, img.get_width(), 7):
			n += 1
			full += 1 if img.get_pixel(x, y).a > 0.5 else 0
	return full > n * 0.85


## A small copy of a picture that is about to become a texture, for of()
static func small_of(img: Image) -> Image:
	if img.is_compressed():
		return null
	var s := img.get_size()
	var level := 0
	while maxi(s.x, s.y) >> level > SIDE:
		level += 1
	if level == 0:
		return img
	if not img.has_mipmaps() or level > img.get_mipmap_count():
		return null
	var from := img.get_mipmap_offset(level)
	var size := Vector2i(maxi(1, s.x >> level), maxi(1, s.y >> level))
	var bits := img.get_data()
	var to := img.get_mipmap_offset(level + 1) if level < img.get_mipmap_count() else bits.size()
	return Image.create_from_data(size.x, size.y, false, img.get_format(), bits.slice(from, to))


## For worker threads
static func look_at(from: Image) -> Array:
	var img := Image.new()
	img.copy_from(from)
	if img.is_compressed() and img.decompress() != OK:
		return []
	img.clear_mipmaps()
	var by := float(SIDE) / maxi(img.get_width(), img.get_height())
	if by < 1.0:
		img.resize(maxi(1, int(img.get_width() * by)), maxi(1, int(img.get_height() * by)), Image.INTERPOLATE_BILINEAR)
	if mini(img.get_width(), img.get_height()) < 8:
		return []
	img.convert(Image.FORMAT_RGBA8)
	if img.detect_alpha() != Image.ALPHA_NONE:
		var how := _clear(img)
		if how < 2:
			return [] if how == 0 else [[ALL, PAGE]]
	img.convert(Image.FORMAT_RGB8)
	if PdfLook._is_dark(img, ALL):
		return []
	var out: Array = [[ALL, PAGE]]
	var spots: Array = PdfLook._inside_picture(img, ALL)
	for k: Array in spots:
		if k[1] == PdfLook.WHOLE:
			return []
		if (k[1] as Color).r < 1.5 and k[1] != PdfLook.LIT:
			var c: Color = k[1]
			k = [ALL, PdfLook.LIT, 1, PackedColorArray([c, c, c, c]), 0.5, ALL, []]
		out.append(k)
	# Nothing white in it: a slide with a color behind it, a map
	if not spots.any(func(k: Array) -> bool: return k[1] == PdfLook.LIT) and not _light(img):
		return []
	out.append_array(load("res://pdf_areas.gd").find(img, "", 0, null))
	return out


static func _light(img: Image) -> bool:
	var white := 0
	var n := 0
	for y in range(2, img.get_height(), 5):
		for x in range(2, img.get_width(), 5):
			var c := img.get_pixel(x, y)
			n += 1
			white += 1 if minf(c.r, minf(c.g, c.b)) > 0.8 else 0
	return white > n * 0.35


# A picture with clear parts. 0: stays, 1: turns dark, 2: is hardly clear anywhere. Then img is on white afterwards.
static func _clear(img: Image) -> int:
	var d := img.get_data()
	var clear := 0
	var dark := 0
	var light := 0
	var tones := 0
	var n := 0
	var bins := PackedInt32Array()
	bins.resize(16)
	for i in range(0, d.size() - 3, 4 * maxi(1, d.size() / 160000)):
		n += 1
		if d[i + 3] < 128:
			clear += 1
			continue
		var hi := maxi(d[i], maxi(d[i + 1], d[i + 2]))
		var lo := mini(d[i], mini(d[i + 1], d[i + 2]))
		bins[(d[i] * 54 + d[i + 1] * 183 + d[i + 2] * 19) >> 12] += 1
		if hi < 90:
			dark += 1
		elif lo > 205:
			light += 1
	var seen := n - clear
	if seen < 8:
		return 0
	for b in bins:
		tones += 1 if b > seen * 0.03 else 0
	var paper := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	paper.fill(Color.WHITE)
	paper.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	if clear < n * 0.12:
		img.copy_from(paper)
		return 2
	# Lines that would disappear, and nothing with the tones of a photo in it
	if light > seen * 0.6:
		return 1 if dark > seen * 0.02 else 0
	return 1 if dark > seen * 0.25 and tones < 9 else 0


## The shader for the layer with the pictures on a dark page
static func code(ink_code: String) -> String:
	var c: String = PdfLook.dark_code().replace("shader_type canvas_item;\n", "shader_type canvas_item;\n" + ink_code)
	c = c.replace("\nvoid fragment() {\n", """
void fragment() {
	if (_v_mod.a > 0.75 && _v_mod.r < 1.5) {
		vec2 size = max(vec2(1.0), vec2(textureSize(TEXTURE, 0)));
		vec2 along = dFdx(UV);
		vec2 down = dFdy(UV);
		COLOR = (fast_mode > 0.5 ? texture(TEXTURE, UV) : _crisp(TEXTURE, UV, size, along, down, max(length(along * size), length(down * size)))) * _v_mod;
	} else if (_v_mod.r > 11.0) {
		COLOR = texture(TEXTURE, UV);
		COLOR.rgb = _dark_adapt_rgb(COLOR.rgb);
	} else {
""")
	return c.trim_suffix("\n") + "\n}\n"


static func draw(ci: CanvasItem, tex: Texture2D, rect: Rect2, list: Array) -> void:
	for k: Array in list:
		if k[1] == PdfLook.LIT:
			if not tex is AtlasTexture:
				PdfLook.draw_lit(ci, k, tex, rect, ALL)
			continue
		var r: Rect2 = k[0]
		var s := tex.get_size()
		ci.draw_texture_rect_region(tex, Rect2(rect.position + r.position * rect.size, r.size * rect.size), Rect2(r.position * s, r.size * s), Color((k[1] as Color).r, 0, 0, 1) if (k[1] as Color).r > 1.5 and (k[1] as Color).r < 5.5 else k[1])


## The same for the previews in the notes browser, with round corners
static func card_code() -> String:
	var c: String = PdfLook.dark_code().replace("void vertex() {", "uniform vec2 card = vec2(180.0, 240.0);\nuniform float rad = 8.0;\nvarying vec2 _at;\nvoid vertex() {\n\t_at = VERTEX;")
	return c.trim_suffix("\n").trim_suffix("}") + """
	vec2 q = abs(_at - card * 0.5) - card * 0.5 + rad;
	COLOR.a *= (_v_mod.r < 1.5 ? 1.0 : _v_mod.a) * (1.0 - smoothstep(-0.8, 0.4, length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - rad));
}
"""


## part: how much of the picture shows, from its top
static func draw_card(ci: Control, tex: Texture2D, list: Array, part: float) -> void:
	var s := tex.get_size()
	for k: Array in list:
		var r := (k[0] as Rect2).intersection(Rect2(0, 0, 1, part))
		if k[1] == PdfLook.LIT:
			PdfLook.draw_lit(ci, k, tex, Rect2(Vector2.ZERO, ci.size / Vector2(1, part)), ALL)
		elif r.has_area():
			ci.draw_texture_rect_region(tex, Rect2(r.position / Vector2(1, part) * ci.size, r.size / Vector2(1, part) * ci.size), Rect2(r.position * s, r.size * s), Color((k[1] as Color).r, 0, 0, 1) if (k[1] as Color).r > 1.5 and (k[1] as Color).r < 5.5 else k[1])

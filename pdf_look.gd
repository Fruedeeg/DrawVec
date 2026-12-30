extends RefCounted
## How PDF pages look on a dark and on a light page: the shaders, and which parts are photos that keep their colors.

const PdfLinks := preload("res://pdf_links.gd")

const KEEP := Color(2, 2, 2, 1)          # tells the shaders to leave the colors as they are

static var _lock := Mutex.new()
static var _keep := {}                   # "path|page": the parts that keep their colors, from 0 to 1 across the page

# Text on screens of computers comes with colored edges. They only blur it here, where pages get zoomed and turned dark.
const SAMPLE := """
uniform float fast_mode = 0.0;
varying vec4 _v_mod;

void vertex() {
	_v_mod = COLOR;
}

float _spread(vec3 c) {
	return max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
}
"""

const SAMPLE_BODY := """
	vec2 sz = max(vec2(1.0), vec2(textureSize(TEXTURE, 0)));
	vec4 s;
	if (fast_mode > 0.5) {
		s = texture(TEXTURE, UV);
	} else {
		vec2 dx = dFdx(UV);
		vec2 dy = dFdy(UV);
		float foot = max(length(dx * sz), length(dy * sz));
		if (foot <= 1.18) {
			s = textureLod(TEXTURE, UV, 0.0);
			vec2 px = vec2(1.0 / sz.x, 0.0);
			vec3 l = textureLod(TEXTURE, UV - px, 0.0).rgb;
			vec3 r = textureLod(TEXTURE, UV + px, 0.0).rgb;
			vec3 third = vec3(1.0 / 3.0);
			float g = dot(s.rgb, third);
			float edge = smoothstep(0.02, 0.08, max(abs(dot(l, third) - g), abs(dot(r, third) - g)));
			if (edge > 0.0) {
				// The color of the surroundings instead of the one the edge has.
				vec3 near = (s.rgb + l + r + textureLod(TEXTURE, UV - px * 2.0, 0.0).rgb + textureLod(TEXTURE, UV + px * 2.0, 0.0).rgb) * 0.2;
				float plain = 1.0 - smoothstep(0.10, 0.18, _spread(near));
				s.rgb = mix(s.rgb, clamp(near + vec3(g - dot(near, third)), 0.0, 1.0), edge * plain);
			}
		} else {
			// Smaller than the picture of the page: four places, then the smaller copies of it.
			float spread = foot <= 2.2 ? clamp((foot - 1.0) / foot, 0.0, 0.5) * 0.5 : 0.25;
			vec2 ox = dx * spread;
			vec2 oy = dy * spread;
			s = 0.25 * (textureLod(TEXTURE, UV - ox - oy, 0.0) + textureLod(TEXTURE, UV + ox - oy, 0.0)
				+ textureLod(TEXTURE, UV - ox + oy, 0.0) + textureLod(TEXTURE, UV + ox + oy, 0.0));
			if (foot > 2.2) {
				s = mix(s, texture(TEXTURE, UV), clamp((foot - 2.2) / 0.8, 0.0, 1.0));
			}
		}
	}
"""

# Turns lightness around the way the eye sees it (Oklab). What was easy to read on white stays easy to read on black,
# whatever color it has: a plain blue is far darker than its numbers say, a plain yellow far lighter.
const DARK_CODE := """
uniform float dark_pdf_contrast = 1.55;
uniform float paper = 0.085;
uniform float colors = 1.0;
uniform float photo_light = 0.9;

vec3 _to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 _to_srgb(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

vec3 _dark_page(vec3 c) {
	vec3 n = _to_lin(clamp(c, 0.0, 1.0));
	vec3 lms = pow(max(vec3(
		0.4122214708 * n.r + 0.5363325363 * n.g + 0.0514459929 * n.b,
		0.2119034982 * n.r + 0.6806995451 * n.g + 0.1073969566 * n.b,
		0.0883024619 * n.r + 0.2817188376 * n.g + 0.6299787005 * n.b), vec3(0.0)), vec3(1.0 / 3.0));
	float l = 0.2104542553 * lms.x + 0.7936177850 * lms.y - 0.0040720468 * lms.z;
	vec2 ab = vec2(
		1.9779984951 * lms.x - 2.4285922050 * lms.y + 0.4505937099 * lms.z,
		0.0259040371 * lms.x + 0.7827717662 * lms.y - 0.8086757660 * lms.z);
	float chroma = length(ab);
	// The last bit below white is paper too: scans are never quite white.
	float x = clamp((1.0 - l - 0.006) / 0.994, 0.0, 1.0);
	float low = pow(_to_lin(vec3(paper)).r, 1.0 / 3.0);
	// Gray in between is mostly the edge of a letter and may be bright. Light colors are boxes behind text and stay dark.
	float strong = smoothstep(0.06, 0.10, chroma) * (1.0 - smoothstep(0.74, 0.83, l));
	float box = smoothstep(0.01, 0.07, chroma) * smoothstep(0.55, 0.8, l) * (1.0 - strong);
	float up = mix(low, 0.955, pow(x, mix(1.04 / dark_pdf_contrast, 1.15, box)));
	// Light but strong colors, like a yellow box, would otherwise sink into the page.
	up += 0.30 * chroma * pow(l, 6.0);
	// Red, blue and orange text needs more light than its place in the middle gives it.
	up += 0.30 * chroma * smoothstep(0.3, 0.5, l) * (1.0 - smoothstep(0.75, 0.88, l));
	ab *= colors;
	vec3 q = vec3(
		up + 0.3963377774 * ab.x + 0.2158037573 * ab.y,
		up - 0.1055613458 * ab.x - 0.0638541728 * ab.y,
		up - 0.0894841775 * ab.x - 1.2914855480 * ab.y);
	q = q * q * q;
	vec3 o = vec3(
		4.0767416621 * q.x - 3.3077115913 * q.y + 0.2309699292 * q.z,
		-1.2684380046 * q.x + 2.6097574011 * q.y - 0.3413193965 * q.z,
		-0.0041960863 * q.x - 0.7034186147 * q.y + 1.7076147010 * q.z);
	// Colors a screen can't show move towards gray of the same lightness.
	float g = up * up * up;
	float hi = max(o.r, max(o.g, o.b));
	float lo = min(o.r, min(o.g, o.b));
	float t = 1.0;
	if (hi > 1.0) {
		t = min(t, (1.0 - g) / max(hi - g, 0.0001));
	}
	if (lo < 0.0) {
		t = min(t, g / max(g - lo, 0.0001));
	}
	return _to_srgb(clamp(vec3(g) + (o - vec3(g)) * t, 0.0, 1.0));
}
"""


static func light_code() -> String:
	return "shader_type canvas_item;\nuniform float ink = 0.0;\n" + SAMPLE + "\nvoid fragment() {\n" + SAMPLE_BODY + """
	if (_v_mod.r <= 1.5) {
		s *= _v_mod;
		s.rgb = pow(s.rgb, vec3(1.0 + ink));
	}
	COLOR = s;
}
"""


static func dark_code() -> String:
	return "shader_type canvas_item;\n" + SAMPLE + DARK_CODE + "\nvoid fragment() {\n" + SAMPLE_BODY + """
	if (_v_mod.r > 1.5) {
		COLOR = vec4(s.rgb * photo_light, s.a);
	} else {
		s *= _v_mod;
		COLOR = vec4(_dark_page(s.rgb), s.a);
	}
}
"""


# ---------------------------------------------------------------- Photos

## The parts of a page that keep their colors, or null when nobody has looked yet.
static func kept(path: String, page: int) -> Variant:
	_lock.lock()
	var got: Variant = _keep.get("%s|%d" % [path, page])
	_lock.unlock()
	return got


## Finds the photos on a page, with a picture of the page at hand. For worker threads.
static func look_at(path: String, page: int, img: Image) -> void:
	if img == null or img.is_empty() or img.is_compressed() or kept(path, page) != null:
		return
	var out: Array[Rect2] = []
	var all := Rect2(0, 0, 1, 1)
	if _is_dark(img, all):
		# Made for a dark screen, like many slides. Turning it around would make it light.
		out.append(all)
	else:
		for r: Rect2 in _joined(PdfLinks.with_file(path, _pictures.bind(page))):
			if r.size.x > 0.04 and r.size.y > 0.03 and _is_photo(img, r):
				out.append(r)
	_lock.lock()
	if _keep.size() > 3000:
		_keep.clear()
	_keep["%s|%d" % [path, page]] = out
	_lock.unlock()


# How light the places of a grid over a part of the page are
static func _tones(img: Image, r: Rect2, n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var s := Vector2(img.get_size())
	for j in n:
		for i in n:
			var p := (r.position + r.size * Vector2((i + 0.5) / n, (j + 0.5) / n)) * s
			out.append(img.get_pixel(clampi(int(p.x), 0, int(s.x) - 1), clampi(int(p.y), 0, int(s.y) - 1)).get_luminance())
	return out


# [the most common lightness, how much of it there is]
static func _most(t: PackedFloat32Array) -> Vector2:
	var bins := PackedInt32Array()
	bins.resize(21)
	for v in t:
		bins[clampi(int(v * 20.0), 0, 20)] += 1
	var best := 0
	var at := 0
	for i in 20:
		var n := bins[i] + bins[i + 1]
		if n > best:
			best = n
			at = i
	return Vector2((at + 1) / 20.0, float(best) / maxf(1.0, t.size()))


static func _is_dark(img: Image, r: Rect2) -> bool:
	var t := _tones(img, r, 28)
	var dark := 0
	for v in t:
		if v < 0.3:
			dark += 1
	return dark > t.size() * 0.6


# Scans, drawings and screenshots of text are mostly paper. A photo has all kinds of tones.
static func _is_photo(img: Image, r: Rect2) -> bool:
	var m := _most(_tones(img, r, 30))
	return m.y < 0.45 or m.x < 0.45


# Some programs cut pictures into strips.
static func _joined(list: Variant) -> Array:
	var out: Array = []
	for r: Rect2 in (list if list is Array else []):
		var put := false
		for i in out.size():
			var o: Rect2 = out[i]
			var stacked := absf(o.position.x - r.position.x) < 0.004 and absf(o.end.x - r.end.x) < 0.004 and r.position.y < o.end.y + 0.003 and r.end.y > o.position.y - 0.003
			var beside := absf(o.position.y - r.position.y) < 0.004 and absf(o.end.y - r.end.y) < 0.004 and r.position.x < o.end.x + 0.003 and r.end.x > o.position.x - 0.003
			if stacked or beside:
				out[i] = o.merge(r)
				put = true
				break
		if not put:
			out.append(r)
	return out


# Where the pictures of a page are. b: what open_basics in pdf_importer.gd returns
static func _pictures(b: Dictionary, page: int) -> Array:
	var order: Array = b.get("pages", [])
	if page < 0 or page >= order.size():
		return []
	var ctx: Dictionary = b["ctx"]
	var id: int = order[page]
	var body := _body(ctx, id)
	var res := ""
	var from := id
	for i in 12:
		res = _resources(ctx, _body(ctx, from))
		if res != "":
			break
		from = PDFImporter._pdf_ref_for_key(_body(ctx, from), "Parent")
		if from <= 0:
			break
	if not _has_pictures(ctx, res, 0):
		return []
	var text := ""
	var m := PDFImporter._get_rx("/Contents\\s*(\\[[^\\]]*\\]|\\d+\\s+\\d+\\s+R)").search(body)
	if m == null:
		return []
	var refs := m.get_string(1)
	if not refs.begins_with("["):
		# One reference may lead to a list of them.
		var there := _body(ctx, int(refs)).strip_edges()
		if there.begins_with("["):
			refs = there
	for r in PDFImporter._get_rx("(\\d+)\\s+\\d+\\s+R").search_all(refs):
		text += stream(ctx, int(r.get_string(1))) + "\n"
	var box := PDFImporter._page_box(ctx, id)
	if not box.has_area():
		return []
	var out: Array = []
	_walk(ctx, text, res, Transform2D.IDENTITY, box, out, 0)
	var turn := posmod(int(PDFImporter._inherited(ctx, id, "/Rotate\\s+(-?\\d+)")), 360)
	return out.map(func(r: Rect2) -> Rect2:
		var u := Rect2((r.position.x - box.position.x) / box.size.x, (box.end.y - r.end.y) / box.size.y, r.size.x / box.size.x, r.size.y / box.size.y)
		match turn:
			90: u = Rect2(1.0 - u.end.y, u.position.x, u.size.y, u.size.x)
			180: u = Rect2(1.0 - u.end.x, 1.0 - u.end.y, u.size.x, u.size.y)
			270: u = Rect2(u.position.y, 1.0 - u.end.x, u.size.y, u.size.x)
		return u.intersection(Rect2(0, 0, 1, 1))
	)


static func _body(ctx: Dictionary, id: int) -> String:
	return PDFImporter._bytes_to_safe_ascii(PDFImporter._pdf_get_obj_bytes(ctx, id))


static func _resources(ctx: Dictionary, body: String) -> String:
	var at := body.find("/Resources")
	if at == -1:
		return ""
	var ref := PDFImporter._get_rx("^/Resources\\s+(\\d+)\\s+\\d+\\s+R").search(body.substr(at, 60))
	return _body(ctx, int(ref.get_string(1))) if ref != null else body.substr(at)


# name: object number
static func _things(ctx: Dictionary, res: String) -> Dictionary:
	var out := {}
	var at := res.find("/XObject")
	if at == -1:
		return out
	var list := res.substr(at + 8)
	var ref := PDFImporter._get_rx("^\\s*(\\d+)\\s+\\d+\\s+R").search(list.left(40))
	if ref != null:
		list = _body(ctx, int(ref.get_string(1)))
	var close := list.find(">>")
	if close > 0:
		list = list.left(close)
	for m in PDFImporter._get_rx("/([^\\s/<>\\[\\]()]+)\\s+(\\d+)\\s+\\d+\\s+R").search_all(list):
		out[m.get_string(1)] = int(m.get_string(2))
	return out


static func _is_picture(body: String) -> bool:
	return body.find("/Image") != -1 and body.find("/ImageMask true") == -1 and PDFImporter._get_rx("/Subtype\\s*/Image").search(body) != null


static func _has_pictures(ctx: Dictionary, res: String, depth: int) -> bool:
	for id: int in _things(ctx, res).values():
		var body := _body(ctx, id)
		if _is_picture(body):
			return true
		if depth < 3 and body.find("/Form") != -1 and _has_pictures(ctx, _resources(ctx, body), depth + 1):
			return true
	return false


# Follows the drawing commands of a page, but only those that move and place pictures.
static func _walk(ctx: Dictionary, text: String, res: String, at: Transform2D, clip: Rect2, out: Array, depth: int) -> void:
	var things := _things(ctx, res)
	if things.is_empty():
		return
	var back: Array = []
	var rx := PDFImporter._get_rx("\\((?:[^()\\\\]|\\\\.)*+\\)|(?<![\\w/])(q|Q)(?![\\w*])|((?:[-+.\\d]++\\s++){6})cm\\b|((?:[-+.\\d]++\\s++){4})re\\s+W\\*?\\s+n\\b|/([^\\s/<>\\[\\]()]+)\\s+Do\\b")
	for m in rx.search_all(text):
		if m.get_string(1) == "q":
			back.append([at, clip])
		elif m.get_string(1) == "Q":
			if not back.is_empty():
				var was: Array = back.pop_back()
				at = was[0]
				clip = was[1]
		elif m.get_string(2) != "":
			at = at * _matrix(m.get_string(2))
		elif m.get_string(3) != "":
			var n := _numbers(m.get_string(3))
			var r := at * Rect2(n[0], n[1], n[2], n[3]).abs()
			clip = clip.intersection(r)
		elif m.get_string(4) != "" and things.has(m.get_string(4)) and out.size() < 200:
			var id: int = things[m.get_string(4)]
			var body := _body(ctx, id)
			if _is_picture(body):
				var r := (at * Rect2(0, 0, 1, 1)).intersection(clip)
				if r.has_area():
					out.append(r)
			elif depth < 4 and body.find("/Form") != -1:
				var mm := PDFImporter._get_rx("/Matrix\\s*\\[([^\\]]+)\\]").search(body)
				var own := _resources(ctx, body)
				_walk(ctx, stream(ctx, id), own if own != "" else res, at * _matrix(mm.get_string(1)) if mm != null else at, clip, out, depth + 1)


static func _numbers(s: String) -> PackedFloat64Array:
	return s.replace("\n", " ").replace("\r", " ").replace("\t", " ").split_floats(" ", false)


static func _matrix(s: String) -> Transform2D:
	var n := _numbers(s)
	return Transform2D(Vector2(n[0], n[1]), Vector2(n[2], n[3]), Vector2(n[4], n[5])) if n.size() >= 6 else Transform2D.IDENTITY


## What a page draws, as text. Empty if it is packed in a way we don't know.
static func stream(ctx: Dictionary, id: int) -> String:
	var entry: Array = (ctx["xref"] as Dictionary).get(id, [])
	if entry.is_empty() or int(entry[0]) != 1:
		return ""
	var body := PDFImporter._pdf_get_obj_bytes(ctx, id)
	var dict := PDFImporter._bytes_to_safe_ascii(body)
	var filter := PDFImporter._get_rx("/Filter\\s*(?:\\[([^\\]]*)\\]|/(\\w+))").search(dict)
	var packed := ""
	if filter != null:
		packed = (filter.get_string(1) + filter.get_string(2)).replace("/", "").strip_edges()
	if not packed in ["", "FlateDecode"] or dict.find("/Predictor") != -1:
		return ""
	var lm := PDFImporter._get_rx("/Length\\s+(\\d+)(\\s+\\d+\\s+R)?").search(dict)
	if lm == null:
		return ""
	var size := int(lm.get_string(1))
	if lm.get_string(2) != "":
		size = int(_body(ctx, size).strip_edges())
	var f: FileAccess = ctx["file"]
	f.seek(int(entry[1]))
	var head := f.get_buffer(64)
	var from := PDFImporter._find_ascii_in_bytes(head, "obj", 0)
	if from == -1 or size <= 0 or size > 12000000:
		return ""
	f.seek(int(entry[1]) + from + 3 + body.size())
	var start := f.get_buffer(8)
	if start.slice(0, 6).get_string_from_ascii() != "stream":
		return ""
	f.seek(int(entry[1]) + from + 3 + body.size() + (8 if start[6] == 13 and start[7] == 10 else 7))
	var raw := f.get_buffer(size)
	if packed != "":
		raw = raw.decompress_dynamic(30000000, FileAccess.COMPRESSION_DEFLATE)
	return raw.get_string_from_ascii() if raw.size() > 0 else ""

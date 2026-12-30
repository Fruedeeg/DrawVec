extends RefCounted
## How PDF pages look on a dark and on a light page: the shaders, and which parts are photos that keep their colors.

const PdfLinks := preload("res://pdf_links.gd")

# Tell the shaders what to do with a part of a page. Any other color is multiplied with the page.
const KEEP := Color(2, 2, 2, 1)          # leave the colors as they are
const WHOLE := Color(5, 5, 5, 1)         # the same for a photo up to its edges, where it is mixed with the white of the page
const LAYERS := Color(6, 6, 6, 1)        # four pictures in one, see layers() in pdf_parts.gd
const PANEL := Color(7, 7, 7, 1)         # a dark box with light text on it: already as it should be
const PANEL_EDGE := Color(8, 8, 8, 1)    # the same where the page around it begins
const BOX := Color(9, 9, 9, 1)           # a box of a strong light color, which gets quite dark to make text on it easy to read
const CUT := Color(3, 3, 3, 1)           # the same, but white around it turns dark with the page
const SHADOW := Color(4, 4, 4, 1)        # the same, and a soft shadow on the white fades into the page

# What judge() says about each cell of a picture
const M_PAGE := 0      # like the rest of the page
const M_PHOTO := 1
const M_CUT := 2       # a photo with white next to it that belongs to the page
const M_SHADOW := 3    # the same with a soft shadow

static var _lock := Mutex.new()
static var _keep := {}                   # "path|page": [[Rect2 from 0 to 1 across the page, KEEP, CUT or how much brighter]]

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

# One of the four pictures of a photo layer. It ends up in %s.
const PICK := """
		vec3 %s;
		{
			vec2 u = at + vec2(%s);
			if (fast_mode > 0.5) {
				%s = textureGrad(TEXTURE, u, dx, dy).rgb;
			} else if (foot <= 1.18) {
				%s = textureLod(TEXTURE, u, 0.0).rgb;
			} else if (foot <= 2.2) {
				%s = 0.25 * (textureLod(TEXTURE, u - ox - oy, 0.0).rgb + textureLod(TEXTURE, u + ox - oy, 0.0).rgb
					+ textureLod(TEXTURE, u - ox + oy, 0.0).rgb + textureLod(TEXTURE, u + ox + oy, 0.0).rgb);
			} else {
				%s = textureGrad(TEXTURE, u, dx, dy).rgb;
			}
		}
"""

const LAYER_HEAD := """
	vec2 sz = max(vec2(1.0), vec2(textureSize(TEXTURE, 0)));
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	float foot = max(length(dx * sz), length(dy * sz));
	if (_v_mod.r > 5.5 && _v_mod.r < 6.5) {
		vec2 off = (vec2(0.5) + 0.5 * max(0.0, foot - 1.0)) / sz;
		vec2 at = clamp(UV, off, vec2(0.5) - off);
		vec2 ox = dx * clamp((foot - 1.0) / foot, 0.0, 0.5) * 0.5;
		vec2 oy = dy * clamp((foot - 1.0) / foot, 0.0, 0.5) * 0.5;
"""

# How much photo there is, its color, and the rest of the page without it
const LAYER_BODY := """
		vec3 grid = textureLod(TEXTURE, at + vec2(0.5), 0.0).rgb;
		float much = clamp(dot(white - black, vec3(1.0 / 3.0)), 0.0, 1.0);
		much = smoothstep(0.0, 0.02, much) * much;
		vec3 photo = clamp((page - black) / max(much, 0.02), 0.0, 1.0);
		vec3 rest = clamp(black / max(1.0 - much, 0.02), 0.0, 1.0);
		// Also covers the pixels right next to a photo: below, they may have some of it mixed in
		float beside = 0.0;
		vec2 reach = 1.25 * max(1.0, foot) / sz;
		for (int i = 0; i < 4; i++) {
			vec2 u = clamp(at + reach * vec2(i < 2 ? -1.0 : 1.0, i % 2 == 0 ? -1.0 : 1.0), off, vec2(0.5) - off);
			beside = max(beside, textureLod(TEXTURE, u + vec2(0.0, 0.5), 0.0).g - textureLod(TEXTURE, u + vec2(0.5, 0.0), 0.0).g);
		}
		float near_photo = max(much, beside * smoothstep(0.7, 0.95, min(rest.r, min(rest.g, rest.b))));
"""

const SAMPLE_BODY := """
	vec4 s;
	vec2 uv = UV;
	if (_v_mod.r > 4.5 && _v_mod.r < 5.5) {
		// Nothing from closer to the edge than this. The photo gets drawn a little too large to cover what is there.
		vec2 off = min((vec2(3.5) + 0.75 * max(0.0, foot - 1.0)) / sz, REGION_RECT.zw * 0.5);
		uv = clamp(UV, REGION_RECT.xy + off, REGION_RECT.xy + REGION_RECT.zw - off);
	}
	if (fast_mode > 0.5) {
		s = textureGrad(TEXTURE, uv, dx, dy);
	} else {
		if (foot <= 1.18) {
			s = textureLod(TEXTURE, uv, 0.0);
			vec2 px = vec2(1.0 / sz.x, 0.0);
			vec3 l = textureLod(TEXTURE, uv - px, 0.0).rgb;
			vec3 r = textureLod(TEXTURE, uv + px, 0.0).rgb;
			vec3 third = vec3(1.0 / 3.0);
			float g = dot(s.rgb, third);
			float edge = smoothstep(0.02, 0.08, max(abs(dot(l, third) - g), abs(dot(r, third) - g)));
			if (edge > 0.0) {
				// The color of the surroundings instead of the one the edge has.
				vec3 near = (s.rgb + l + r + textureLod(TEXTURE, uv - px * 2.0, 0.0).rgb + textureLod(TEXTURE, uv + px * 2.0, 0.0).rgb) * 0.2;
				float plain = 1.0 - smoothstep(0.10, 0.18, _spread(near));
				s.rgb = mix(s.rgb, clamp(near + vec3(g - dot(near, third)), 0.0, 1.0), edge * plain);
			}
		} else {
			// Smaller than the picture of the page: four places, then the smaller copies of it.
			float spread = foot <= 2.2 ? clamp((foot - 1.0) / foot, 0.0, 0.5) * 0.5 : 0.25;
			vec2 ox = dx * spread;
			vec2 oy = dy * spread;
			s = 0.25 * (textureLod(TEXTURE, uv - ox - oy, 0.0) + textureLod(TEXTURE, uv + ox - oy, 0.0)
				+ textureLod(TEXTURE, uv - ox + oy, 0.0) + textureLod(TEXTURE, uv + ox + oy, 0.0));
			if (foot > 2.2) {
				s = mix(s, textureGrad(TEXTURE, uv, dx, dy), clamp((foot - 2.2) / 0.8, 0.0, 1.0));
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
uniform float text = 0.91;
uniform float photo_light = 0.9;

vec3 _to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 _to_srgb(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

vec3 _dark_color(vec3 c, float lines) {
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
	float up = mix(low, pow(_to_lin(vec3(text)).r, 1.0 / 3.0), pow(x, mix(1.04 / dark_pdf_contrast, 1.15, box)));
	// Light but strong colors, like a yellow box, would otherwise sink into the page.
	up += 0.30 * chroma * pow(l, 6.0);
	// Red, blue and orange text needs more light than its place in the middle gives it.
	up += 0.30 * chroma * smoothstep(0.3, 0.5, l) * (1.0 - smoothstep(0.75, 0.88, l));
	// Yellow and orange lines and markers must not end up as a dark brown.
	up = max(up, low + 0.30 * lines * smoothstep(0.09, 0.15, chroma) * smoothstep(0.6, 0.7, l));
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

vec3 _dark_page(vec3 c) {
	return _dark_color(c, 1.0);
}

// Something that is dark already. It must not get darker than the page, or it would disappear.
vec3 _panel(vec3 c) {
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float least = paper + 0.13;
	return clamp(c * mix(1.0, photo_light, 0.5) + vec3(max(0.0, least - l) * (1.0 - l)), 0.0, 1.0);
}

// A photo with white around it. s: its color, o: how it would look otherwise, shadow: how far a shadow may fade
vec3 _cut_out(vec3 s, vec3 o, float shadow) {
	float least = min(s.r, min(s.g, s.b));
	// White and the light gray of a shadow belong to the page, everything else to the photo.
	o = mix(o, _dark_page(s), smoothstep(0.55, 0.90, least) * (1.0 - smoothstep(0.08, 0.20, _spread(s))));
	float gray = smoothstep(0.20, 0.60, least) * (1.0 - smoothstep(0.05, 0.14, _spread(s)));
	return mix(o, _dark_page(mix(s, vec3(1.0), 0.94)), gray * smoothstep(0.6, 0.9, shadow));
}
"""


static func _layer_code() -> String:
	var out := LAYER_HEAD
	for p: Array in [["page", "0.0, 0.0"], ["black", "0.5, 0.0"], ["white", "0.0, 0.5"]]:
		out += PICK % [p[0], p[1], p[0], p[0], p[0], p[0]]
	return out + LAYER_BODY


static func light_code() -> String:
	return "shader_type canvas_item;\nuniform float ink = 0.0;\n" + SAMPLE + "\nvoid fragment() {\n" + _layer_code() + """
		COLOR = vec4(page, max(much, grid.b) * grid.r);
	} else {
""" + SAMPLE_BODY + """
	if (_v_mod.r <= 1.5) {
		s *= _v_mod;
		s.rgb = pow(s.rgb, vec3(1.0 + ink));
	}
	COLOR = s;
	}
}
"""


static func dark_code() -> String:
	return "shader_type canvas_item;\n" + SAMPLE + DARK_CODE + "\nvoid fragment() {\n" + _layer_code() + """
		// What lies on a photo as a label keeps its color, the rest gets dark like the page.
		vec3 under = mix(_dark_page(rest), rest * photo_light, grid.b);
		// At the edge between a photo and a dark box
		under = mix(under, _panel(rest), smoothstep(0.0, 0.05, much) * (1.0 - smoothstep(0.25, 0.4, dot(rest, vec3(1.0 / 3.0)))));
		vec3 o = photo * photo_light;
		if (grid.g > 0.02) {
			o = mix(o, _cut_out(photo, o, grid.g), smoothstep(0.02, 0.3, grid.g));
		}
		COLOR = vec4(under * (1.0 - much) + o * much, grid.r * smoothstep(0.0, 0.02, max(near_photo, grid.b)));
	} else {
""" + SAMPLE_BODY + """
	if (_v_mod.r > 8.5) {
		COLOR = vec4(_dark_color(s.rgb, 0.0), s.a);
	} else if (_v_mod.r > 6.5) {
		vec3 o = _panel(s.rgb);
		if (_v_mod.r > 7.5) {
			o = mix(o, _dark_page(s.rgb), smoothstep(0.62, 0.92, min(s.r, min(s.g, s.b))));
		}
		COLOR = vec4(o, s.a);
	} else if (_v_mod.r > 1.5) {
		vec3 o = s.rgb * photo_light;
		if (_v_mod.r > 2.5 && _v_mod.r < 4.5) {
			o = _cut_out(s.rgb, o, _v_mod.r - 3.0);
		}
		COLOR = vec4(o, s.a);
	} else {
		s = min(s * _v_mod, vec4(1.0));
		COLOR = vec4(_dark_page(s.rgb), s.a);
	}
	}
}
"""


# ---------------------------------------------------------------- Photos

## What is special on a page: [[Rect2, Color], ...], see _keep. Null when nobody has looked yet.
static func kept(path: String, page: int) -> Variant:
	_lock.lock()
	var got: Variant = _keep.get("%s|%d" % [path, page])
	_lock.unlock()
	return got


## Finds the photos on a page, with a picture of the page at hand. For worker threads.
static func look_at(path: String, page: int, img: Image) -> void:
	if img == null or img.is_empty() or img.is_compressed() or kept(path, page) != null:
		return
	var out: Array = []
	var all := Rect2(0, 0, 1, 1)
	var apart: Variant = null
	if _is_dark(img, all):
		# Made for a dark screen, like many slides. Turning it around would make it light.
		out.append([all, WHOLE])
	else:
		apart = load("res://pdf_parts.gd").of(path, page)
		if apart != null:
			out = apart.get("clean", [])
		out = _panels(img) + out
	if apart == null and not (out.size() == 1 and out[0][1] == WHOLE):
		var until := Time.get_ticks_msec() + 300
		for r: Rect2 in _joined(PdfLinks.with_file(path, _pictures.bind(page))):
			if r.size.x < 0.02 or r.size.y < 0.015:
				continue
			if Time.get_ticks_msec() < until:
				out.append_array(_inside_picture(img, r))
			elif _is_photo(img, r):
				out.append([r, WHOLE])
	_lock.lock()
	if _keep.size() > 3000:
		_keep.clear()
	_keep["%s|%d" % [path, page]] = out
	_lock.unlock()


# Boxes of one color: dark ones, and strong light ones like yellow. Returns [[Rect2, PANEL, PANEL_EDGE or BOX]]
static func _panels(img: Image) -> Array:
	# Two points for each cell and direction, to see whether it has one color
	var s := Vector2(img.get_size())
	var w := clampi(int(150.0 * sqrt(s.x / s.y)), 60, 260)
	var h := clampi(int(w * s.y / s.x), 20, 400)
	var small := img.get_region(Rect2i(Vector2i.ZERO, img.get_size()))
	small.convert(Image.FORMAT_RGB8)
	small.resize(w * 2, h * 2, Image.INTERPOLATE_BILINEAR if s.x < w * 5 else Image.INTERPOLATE_TRILINEAR)
	var d := small.get_data()
	var kind := PackedByteArray()    # 1: dark, 2: strong and light
	kind.resize(w * h)
	var some := false
	for y in h:
		for x in w:
			var i := (y * 4 * w + x * 2) * 3
			var a := d[i]
			var b := d[i + 1]
			var c := d[i + 2]
			var hi := maxi(a, maxi(b, c))
			var spread := hi - mini(a, mini(b, c))
			var l := (a * 54 + b * 183 + c * 19) >> 8
			var is_dark := l < 100 or (l < 128 and spread > 90)
			if not is_dark and (spread < 70 or l < 128):
				continue
			var even := true
			for k: int in [i + 3, i + w * 6, i + w * 6 + 3]:
				if absi(d[k] - a) > 9 or absi(d[k + 1] - b) > 9 or absi(d[k + 2] - c) > 9:
					even = false
					break
			if even:
				kind[y * w + x] = 1 if is_dark else 2
				some = true
	if not some:
		return []
	var out: Array = []
	var seen := PackedByteArray()
	seen.resize(w * h)
	for start in w * h:
		if kind[start] == 0 or seen[start] == 1:
			continue
		var what := kind[start]
		var group := PackedInt32Array([start])
		seen[start] = 1
		var at := 0
		var from := Vector2i(w, h)
		var to := Vector2i.ZERO
		var j := (start / w * 4 * w + start % w * 2) * 3
		while at < group.size():
			var k := group[at]
			at += 1
			var x := k % w
			var y := k / w
			from = from.min(Vector2i(x, y))
			to = to.max(Vector2i(x, y))
			# Text in a box makes gaps, so it may jump a little.
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
				var q := Vector2i(x, y) + step
				if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h:
					continue
				var n := q.y * w + q.x
				if kind[n] != what or seen[n] == 1:
					continue
				var i := (q.y * 4 * w + q.x * 2) * 3
				if absi(d[i] - d[j]) + absi(d[i + 1] - d[j + 1]) + absi(d[i + 2] - d[j + 2]) < 60:
					seen[n] = 1
					group.append(n)
		var size := to - from + Vector2i.ONE
		if group.size() < (12 if what == 1 else 4) or mini(size.x, size.y) < (3 if what == 1 else 2):
			continue
		if what == 2:
			var box := _as_rects(group, w, h, from, to, BOX, BOX)
			# Without text on it, it may stay bright.
			var area := 0.0
			for b: Array in box:
				area += (b[0] as Rect2).get_area() * w * h
			if area > group.size() + (size.x + size.y) * 2.6 + group.size() * 0.04 or group.size() < 60:
				out.append_array(box)
		elif group.size() > size.x * size.y * 0.3:
			out.append_array(_as_rects(group, w, h, from, to, PANEL, PANEL_EDGE))
		if out.size() > 600:
			break
	return out


# Fills the gaps of a group of cells and turns it into rectangles.
static func _as_rects(group: PackedInt32Array, w: int, h: int, from: Vector2i, to: Vector2i, inside: Color, edge: Color) -> Array:
	var sx := to.x - from.x + 3
	var sy := to.y - from.y + 3
	var m := PackedByteArray()
	m.resize(sx * sy)
	for k in group:
		m[(k / w - from.y + 1) * sx + k % w - from.x + 1] = 1
	# Between two of its cells in a row and between two in a column: inside
	var rows := m.duplicate()
	var columns := m.duplicate()
	for y in sy:
		var a := m.find(1, y * sx)
		var b := m.rfind(1, y * sx + sx - 1)
		if a >= 0 and a < y * sx + sx and b >= a:
			for i in range(a, b + 1):
				rows[i] = 1
	for x in sx:
		var a := -1
		var b := -1
		for y in sy:
			if m[y * sx + x] == 1:
				a = y if a == -1 else a
				b = y
		for y in range(a, b + 1) if a != -1 else []:
			columns[y * sx + x] = 1
	var full := m.duplicate()
	for i in m.size():
		full[i] = 1 if m[i] == 1 or (rows[i] == 1 and columns[i] == 1) else 0
	var marks := full.duplicate()
	for y in sy:
		for x in sx:
			var i := y * sx + x
			var all := full[i] == 1
			var any := full[i] == 1
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var v := full[i + dy * sx + dx] if x + dx >= 0 and x + dx < sx and y + dy >= 0 and y + dy < sy else 0
					all = all and v == 1
					any = any or v == 1
			marks[i] = 1 if all else (2 if any else 0)
	var out: Array = []
	var open := {}
	for y in sy:
		var here := {}
		var x := 0
		while x < sx:
			var v := marks[y * sx + x]
			if inside == edge and v == 2:
				v = 1
			var x2 := x + 1
			while x2 < sx and (marks[y * sx + x2] == v or (inside == edge and marks[y * sx + x2] > 0 and v > 0)):
				x2 += 1
			if v > 0:
				var key := Vector3i(x, x2, v)
				var box: Array = open.get(key, [])
				if box.is_empty():
					box = [Rect2(x + from.x - 1, y + from.y - 1, x2 - x, 1), inside if v == 1 else edge]
					out.append(box)
				else:
					box[0].size.y += 1
				here[key] = box
			x = x2
		open = here
	for box: Array in out:
		box[0] = Rect2(box[0].position / Vector2(w, h), box[0].size / Vector2(w, h)).intersection(Rect2(0, 0, 1, 1))
	return out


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
	var edge := 0
	for i in t.size():
		if t[i] < 0.3:
			dark += 1
			if i < 28 or i >= 27 * 28 or i % 28 == 0 or i % 28 == 27:
				edge += 1
	return dark > t.size() * 0.6 and edge > 65


# Scans, drawings and screenshots of text are mostly paper. A photo has all kinds of tones.
static func _is_photo(img: Image, r: Rect2) -> bool:
	var m := _most(_tones(img, r, 30))
	return m.y < 0.45 or m.x < 0.45


# The same for a file that can't be taken apart (see pdf_parts.gd): all there is to look at is the finished page.
static func _inside_picture(img: Image, r: Rect2) -> Array:
	var whole := Rect2i(Rect2(r.position * Vector2(img.get_size()), r.size * Vector2(img.get_size()))).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if whole.size.x < 6 or whole.size.y < 6:
		return []
	var known := judge(img.get_region(whole), null)
	var all := [[r, known["gain"]]] if known.has("gain") else []
	if not known["photo"]:
		return all
	if known.get("whole", false):
		return [[r, WHOLE]]
	var marks: PackedByteArray = known["marks"]
	var cw: int = known["w"]
	var ch: int = known["h"]
	var first := all.size()
	var open := {}
	var size: Vector2 = known["size"]
	for y in ch:
		var here := {}
		var x := 0
		while x < cw:
			var m := marks[y * cw + x]
			var x2 := x + 1
			while x2 < cw and marks[y * cw + x2] == m:
				x2 += 1
			if m > 0:
				var key := Vector3i(x, x2, m)
				var box: Array = open.get(key, [])
				if box.is_empty():
					box = [Rect2(x, y, x2 - x, 1), [KEEP, CUT, SHADOW][m - 1]]
					all.append(box)
				else:
					box[0].size.y += 1
				here[key] = box
			x = x2
		open = here
	for i in range(first, all.size()):
		var b: Rect2 = all[i][0]
		all[i][0] = Rect2(r.position + b.position / size * r.size, b.size / size * r.size).intersection(r)
	return all


## Looks at a picture: is it a photo, which parts of it are one, is it paper with something drawn on it?
## {"photo": bool, "whole": all of it, "marks": M_... for each cell, "w", "h": how many, "size": the same, exactly,
## "gain": how much brighter the paper should be}. black: the picture as a black shape on white, if it has clear parts
static func judge(img: Image, black: Image) -> Dictionary:
	const C := 4    # the picture is judged in cells of this many points
	var part := img
	var shrink := minf(1.0, 160.0 / maxf(part.get_width(), part.get_height()))
	var less := Vector2i(maxi(6, int(part.get_width() * shrink)), maxi(6, int(part.get_height() * shrink)))
	if black != null:
		black.resize(less.x, less.y, Image.INTERPOLATE_NEAREST)
		black.convert(Image.FORMAT_L8)
		var clear := black.get_data()
		var holes := 0
		for v in clear:
			if v > 6:
				holes += 1
		if holes > clear.size() * 0.006:
			part.resize(less.x, less.y, Image.INTERPOLATE_NEAREST)
			part.convert(Image.FORMAT_RGB8)
			if _judge_shape(part.get_data(), clear, less.x, less.y):
				return {"photo": true, "whole": true}
			if holes > clear.size() * 0.5:
				return {"photo": false}
			# It may still have a photo in it, like a picture of a website.
			var in_it := judge(part, null)
			in_it.erase("gain")
			return in_it if not in_it.get("whole", false) else {"photo": false}
	part.resize(less.x, less.y, Image.INTERPOLATE_NEAREST)
	part.convert(Image.FORMAT_RGB8)
	var d := part.get_data()
	var w := part.get_width()
	var h := part.get_height()
	var n := w * h
	var lum := PackedByteArray()
	lum.resize(n)
	var spread := PackedByteArray()
	spread.resize(n)
	var bins := PackedInt32Array()
	bins.resize(33)
	for i in n:
		var a := d[i * 3]
		var b := d[i * 3 + 1]
		var c := d[i * 3 + 2]
		var l := (a * 54 + b * 183 + c * 19) >> 8
		lum[i] = l
		spread[i] = maxi(a, maxi(b, c)) - mini(a, mini(b, c))
		bins[l >> 3] += 1
	var best := 0
	var tone := 0
	for i in 32:
		if bins[i] + bins[i + 1] > best:
			best = bins[i] + bins[i + 1]
			tone = i * 8 + 8
	var mostly := float(best) / n
	var many := 0
	for i in range(0, 32, 2):
		if bins[i] + bins[i + 1] > n * 0.015:
			many += 1
	var photo := (mostly < 0.45 or tone < 115) and many > 4
	var rich := many > 6

	# The paper: light points that can be reached from the edge
	var light := clampi(tone - 18, 196, 236) if tone > 200 and mostly > 0.2 else 232
	var out := PackedByteArray()    # 1: paper
	out.resize(n)
	var next := PackedInt32Array()
	for x in w:
		next.append(x)
		next.append(n - 1 - x)
	for y in h:
		next.append(y * w)
		next.append(y * w + w - 1)
	var bright := 0
	for i in n:
		if spread[i] > 64:
			bright += 1
	var edge := 0
	for i in next:
		if lum[i] >= light and spread[i] < 46:
			edge += 1
	# A photo that fills its frame stays whole. What floats on white, like a logo, gets cut out.
	var framed := edge < next.size() * (0.4 if bright > n * 0.1 or tone < 115 else 0.8)
	var filled := edge < next.size() * 0.12
	if filled and photo:
		return {"photo": true, "whole": true}
	while not next.is_empty():
		var i := next[-1]
		next.resize(next.size() - 1)
		if out[i] == 1 or lum[i] < light or spread[i] >= 46:
			continue
		out[i] = 1
		var x := i % w
		if x > 0 and out[i - 1] == 0:
			next.append(i - 1)
		if x < w - 1 and out[i + 1] == 0:
			next.append(i + 1)
		if i >= w and out[i - w] == 0:
			next.append(i - w)
		if i < n - w and out[i + w] == 0:
			next.append(i + w)
	var white := _white(out, lum)
	var soft_at := PackedInt32Array()
	if white and bright > (n - out.count(1)) * 0.15:
		# Soft shadows on the white
		for i in n:
			if out[i] == 1:
				next.append(i)
		while not next.is_empty():
			var i := next[-1]
			next.resize(next.size() - 1)
			var x := i % w
			for to: int in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w, i + w]:
				if to >= 0 and to < n and out[to] == 0 and lum[to] > 45 and spread[to] < 26 and absi(lum[to] - lum[i]) < 22:
					out[to] = 1
					next.append(to)
					soft_at.append(to)
	var red := 0
	var green := 0
	var blue := 0
	var papers := 0
	for i in n:
		if out[i] == 1:
			papers += 1
			red += d[i * 3]
			green += d[i * 3 + 1]
			blue += d[i * 3 + 2]

	# Cells full of something other than paper that hang together, with soft changes and many tones, are a photo.
	var cw := ceili(float(w) / C)
	var ch := ceili(float(h) / C)
	var paper := PackedByteArray()
	paper.resize(cw * ch)
	var plain := PackedByteArray()    # white that can't be reached from the edge
	plain.resize(cw * ch)
	for i in n:
		if out[i] == 1:
			paper[i / w / C * cw + i % w / C] += 1
		elif lum[i] >= light and spread[i] < 46:
			plain[i / w / C * cw + i % w / C] += 1
	var shade := PackedByteArray()
	shade.resize(cw * ch)
	for i in soft_at:
		shade[i / w / C * cw + i % w / C] = 1
	var seen := PackedByteArray()
	seen.resize(cw * ch)
	var kind := PackedByteArray()    # 1: photo, 2: photo next to paper
	kind.resize(cw * ch)
	var in_photos := 0
	for start in cw * ch:
		if seen[start] == 1 or paper[start] + plain[start] > 3:
			continue
		var group := PackedInt32Array([start])
		seen[start] = 1
		var at := 0
		var pairs := 0
		var soft := 0
		var flat := 0
		var strong := 0
		var count := 0
		var tones := PackedInt32Array()
		tones.resize(16)
		while at < group.size():
			var k := group[at]
			at += 1
			var kx := k % cw
			var ky := k / cw
			for y in range(ky * C, mini(h, ky * C + C)):
				for x in range(kx * C, mini(w, kx * C + C)):
					var i := y * w + x
					count += 1
					tones[lum[i] >> 4] += 1
					if lum[i] < 115 or spread[i] > 64:
						strong += 1
					if x + 1 < w:
						var by := absi(lum[i] - lum[i + 1])
						pairs += 1
						if by < 26:
							soft += 1
						if by < 2 and absi(spread[i] - spread[i + 1]) < 3:
							flat += 1
			for to: int in [k - 1 if kx > 0 else -1, k + 1 if kx < cw - 1 else -1, k - cw, k + cw]:
				if to >= 0 and to < cw * ch and seen[to] == 0 and paper[to] + plain[to] <= 3:
					seen[to] = 1
					group.append(to)
		many = 0
		for t in tones:
			if t > count * 0.02:
				many += 1
		if group.size() >= maxi(16, int(cw * ch * 0.006)) and soft > pairs * 0.58 and flat < pairs * 0.53 and many >= 7 and strong > count * 0.15:
			in_photos += count
			for k in group:
				kind[k] = 1
	if (framed and photo and in_photos > n * 0.25) or (filled and in_photos > n * 0.15):
		return {"photo": true, "whole": true}
	if filled:
		# No white at its edges at all. Soft changes all over make it a photo, else it is a drawing on a colored ground.
		var flat := 0
		var soft := 0
		for i in n - 1:
			var by := absi(lum[i] - lum[i + 1])
			if by < 2:
				flat += 1
			if by < 26:
				soft += 1
		var is_photo := rich and flat < n * 0.7 and soft > n * 0.6
		return {"photo": is_photo, "whole": is_photo}
	if in_photos == 0:
		if photo and not white:
			return {"photo": true, "whole": true}
		# With nothing but lines on it, everything light is paper, also inside of a closed line.
		for i in n:
			if out[i] == 0 and lum[i] >= light and spread[i] < 46:
				papers += 1
				red += d[i * 3]
				green += d[i * 3 + 1]
				blue += d[i * 3 + 2]
		return _brighter({"photo": false}, papers, n, red, green, blue)
	if not white and in_photos > (n - papers) * 0.5 and papers < n * 0.75:
		return {"photo": true, "whole": true}    # a photo in front of a light wall
	# White inside of a photo is part of it.
	var grow := PackedInt32Array()
	for k in cw * ch:
		if kind[k] == 1:
			grow.append(k)
	while not grow.is_empty():
		var k := grow[-1]
		grow.resize(grow.size() - 1)
		for to: int in [k - 1 if k % cw > 0 else -1, k + 1 if k % cw < cw - 1 else -1, k - cw, k + cw]:
			if to >= 0 and to < cw * ch and kind[to] == 0 and paper[to] == 0:
				kind[to] = 1
				grow.append(to)
	# If there is hardly anything but the photo, thin parts like a cable or hair belong to it as well. Unless they are text.
	var others := 0
	var dark := 0
	for i in n:
		if out[i] == 0 and kind[i / w / C * cw + i % w / C] == 0:
			others += 1
			if lum[i] < 100:
				dark += 1
	var alone := others < (n - papers) * 0.3 and dark < others * 0.3
	var marks := kind.duplicate()
	for k in cw * ch:
		if kind[k] == 1:
			if paper[k] > 0:
				marks[k] = 2
		elif paper[k] < C * C and alone:
			marks[k] = 2
		else:
			var kx := k % cw
			for to: int in [k - 1, k + 1, k - cw, k + cw, k - cw - 1, k - cw + 1, k + cw - 1, k + cw + 1]:
				if to >= 0 and to < cw * ch and absi(to % cw - kx) <= 1 and kind[to] == 1:
					marks[k] = 2
					break
	for k in cw * ch:
		if shade[k] == 1:
			marks[k] = 3
	return _brighter({"photo": true, "whole": false, "marks": marks, "w": cw, "h": ch, "size": Vector2(w, h) / C}, papers, n, red, green, blue)


# The same for a picture with clear parts. Its maker already cut it out, so it is a photo as a whole or not at all.
# d: its colors on white, clear: 0 where it is solid, 255 where there is nothing
static func _judge_shape(d: PackedByteArray, clear: PackedByteArray, w: int, h: int) -> bool:
	var n := w * h
	var there := 0
	var mid := 0
	var steep := 0
	var sum := 0.0
	var sum2 := 0.0
	var color := 0.0
	var count := 0
	var solid := 0
	var inner := 0
	var pairs := 0
	var soft := 0
	var flat := 0
	var strong := 0
	var bins := PackedInt32Array()
	bins.resize(33)
	var lum := PackedByteArray()
	lum.resize(n)
	for i in n:
		lum[i] = (d[i * 3] * 54 + d[i * 3 + 1] * 183 + d[i * 3 + 2] * 19) >> 8
	for y in h:
		for x in w:
			var i := y * w + x
			var a := 255 - clear[i]
			if a < 12:
				continue
			there += 1
			if a < 240:
				mid += 1
			if x + 1 < w and absi(clear[i] - clear[i + 1]) > 60 or y + 1 < h and absi(clear[i] - clear[i + w]) > 60:
				steep += 1
			var hi := maxi(d[i * 3], maxi(d[i * 3 + 1], d[i * 3 + 2]))
			var lo := mini(d[i * 3], mini(d[i * 3 + 1], d[i * 3 + 2]))
			if a > 50:
				var own := clampf((lum[i] - clear[i]) * 255.0 / a, 0.0, 255.0)
				sum += own
				sum2 += own * own
				color += (hi - lo) * 255.0 / a
				count += 1
			if a > 235:
				solid += 1
				bins[lum[i] >> 3] += 1
				if lum[i] < 115 or hi - lo > 64:
					strong += 1
				if x > 2 and y > 2 and x < w - 3 and y < h - 3 and clear[i - 3] < 20 and clear[i + 3] < 20 and clear[i - 3 * w] < 20 and clear[i + 3 * w] < 20:
					inner += 1
					var by := absi(lum[i] - lum[i + 1])
					pairs += 1
					if by < 26:
						soft += 1
					if by < 2:
						flat += 1
	if there < 20 or count == 0:
		return false
	var mean := sum / count
	if mean < 95.0 and color / count < 40.0 and sqrt(maxf(0.0, sum2 / count - mean * mean)) < 24.0:
		# One dark color. Soft all over: a shadow, which has to stay dark. Else: letters and lines.
		return mid > there * 0.45 and steep < there * 0.04
	if solid < 30 or inner < solid * 0.5:
		return false
	var best := 0
	var tone := 0
	var many := 0
	for i in 32:
		if bins[i] + bins[i + 1] > best:
			best = bins[i] + bins[i + 1]
			tone = i * 8 + 8
		if i % 2 == 0 and bins[i] + bins[i + 1] > solid * 0.015:
			many += 1
	if soft > pairs * 0.58 and flat < pairs * 0.53 and many >= 6 and strong > solid * 0.08:
		return true
	return (best < solid * 0.45 or tone < 115) and many > 4 and flat < pairs * 0.8 and soft > pairs * 0.5


static func _white(out: PackedByteArray, lum: PackedByteArray) -> bool:
	var sum := 0
	var count := 0
	for i in range(0, out.size(), 3):
		if out[i] == 1:
			sum += lum[i]
			count += 1
	return count > 0 and float(sum) / count > 240.0


# Gray or yellow paper of a scan gets as white as the page around it.
static func _brighter(known: Dictionary, papers: int, n: int, red: int, green: int, blue: int) -> Dictionary:
	if papers < n * 0.3:
		return known
	var c := Color(red, green, blue) / float(papers) / 255.0
	if maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b)) > 0.14 or minf(c.r, minf(c.g, c.b)) > 0.996:
		return known
	known["gain"] = Color(minf(1.45, 1.03 / c.r), minf(1.45, 1.03 / c.g), minf(1.45, 1.03 / c.b), 1.0)
	return known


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
	return placed(b, page).get("pics", []).map(func(p: Array) -> Rect2: return ((p[1] as Transform2D) * Rect2(0, 0, 1, 1)).intersection(p[2]))


## {"pics": [[object, where its corners (0, 0) to (1, 1) end up on the page, from 0 to 1, how far it is visible]],
## "size": of the page}
static func placed(b: Dictionary, page: int) -> Dictionary:
	var order: Array = b.get("pages", [])
	if page < 0 or page >= order.size():
		return {}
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
	var job := {"has": {}, "in": {}, "until": Time.get_ticks_msec() + 400}
	if not _has_pictures(ctx, res, job):
		return {}
	var text := ""
	var m := PDFImporter._get_rx("/Contents\\s*(\\[[^\\]]*\\]|\\d+\\s+\\d+\\s+R)").search(body)
	if m == null:
		return {}
	var refs := m.get_string(1)
	if not refs.begins_with("["):
		# One reference may lead to a list of them.
		var there := _body(ctx, number(refs)).strip_edges()
		if there.begins_with("["):
			refs = there
	for r in PDFImporter._get_rx("(\\d+)\\s+\\d+\\s+R").search_all(refs):
		text += stream(ctx, int(r.get_string(1))) + "\n"
	var box := PDFImporter._page_box(ctx, id)
	if not box.has_area():
		return {}
	var box_t := Transform2D(Vector2(1.0 / box.size.x, 0), Vector2(0, -1.0 / box.size.y), Vector2(-box.position.x / box.size.x, box.end.y / box.size.y))
	var turn := posmod(int(PDFImporter._inherited(ctx, id, "/Rotate\\s+(-?\\d+)")), 360)
	match turn:
		90: box_t = Transform2D(Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)) * box_t
		180: box_t = Transform2D(Vector2(-1, 0), Vector2(0, -1), Vector2(1, 1)) * box_t
		270: box_t = Transform2D(Vector2(0, -1), Vector2(1, 0), Vector2(0, 1)) * box_t
	var out: Array = []
	for p: Array in _walk(ctx, text, res, job):
		var at := box_t * (p[1] as Transform2D)
		var clip := (box_t * (p[2] as Rect2)).intersection(Rect2(0, 0, 1, 1))
		if (at * Rect2(0, 0, 1, 1)).intersection(clip).has_area():
			out.append([p[0], at, clip])
	return {"pics": out, "size": box.size if turn % 180 == 0 else Vector2(box.size.y, box.size.x)}


## The object a reference like "12 0 R" leads to
static func number(ref: String) -> int:
	return int(ref.strip_edges().get_slice(" ", 0))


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


# job: what is already known about the parts of the page, and when to stop looking
static func _has_pictures(ctx: Dictionary, res: String, job: Dictionary) -> bool:
	var got := false
	for id: int in _things(ctx, res).values():
		if not job["has"].has(id):
			job["has"][id] = false
			var body := _body(ctx, id)
			job["has"][id] = _is_picture(body) or (body.find("/Form") != -1 and _has_pictures(ctx, _resources(ctx, body), job))
		got = got or job["has"][id]
	return got


# Follows the drawing commands of a page, but only those that move and place pictures. Returns [[object, Transform2D, how
# far it is visible]].
static func _walk(ctx: Dictionary, text: String, res: String, job: Dictionary) -> Array:
	var out: Array = []
	var things := _things(ctx, res)
	if things.is_empty():
		return out
	var at := Transform2D.IDENTITY
	var clip := Rect2(-1e6, -1e6, 2e6, 2e6)
	var back: Array = []
	var from := 0
	var rx := PDFImporter._get_rx("\\((?:[^()\\\\]|\\\\.)*+\\)|(?<![\\w/])(q|Q)(?![\\w*])|((?:[-+.\\d]++\\s++){6})cm\\b|((?:[-+.\\d]++\\s++){4})re\\s+W\\*?\\s+n\\b|/([^\\s/<>\\[\\]()]+)\\s+Do\\b")
	while from < text.length() and out.size() < 400 and Time.get_ticks_msec() < int(job["until"]):
		# In pieces that end at a line, so that a huge page can be left early.
		var to := text.find("\n", from + 60000)
		if to == -1:
			to = text.length()
		for m in rx.search_all(text, from, to):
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
				clip = clip.intersection(at * Rect2(n[0], n[1], n[2], n[3]).abs())
			elif m.get_string(4) != "" and job["has"].get(int(things.get(m.get_string(4), -1)), false) and out.size() < 400:
				for p: Array in _inside(ctx, things[m.get_string(4)], res, job):
					out.append([p[0], at * (p[1] as Transform2D), (at * (p[2] as Rect2)).intersection(clip)])
		from = to + 1
	return out


# Where the pictures in a part of the page are, before it is moved to its place
static func _inside(ctx: Dictionary, id: int, res: String, job: Dictionary) -> Array:
	if job["in"].has(id):
		return job["in"][id]
	job["in"][id] = []
	var body := _body(ctx, id)
	if _is_picture(body):
		job["in"][id] = [[id, Transform2D.IDENTITY, Rect2(0, 0, 1, 1)]]
	else:
		var mm := PDFImporter._get_rx("/Matrix\\s*\\[([^\\]]+)\\]").search(body)
		var own := _resources(ctx, body)
		var move := _matrix(mm.get_string(1)) if mm != null else Transform2D.IDENTITY
		# A drawing placed on a page is often only a part of a larger one.
		var frame := Rect2(-1e6, -1e6, 2e6, 2e6)
		var bm := PDFImporter._get_rx("/BBox\\s*\\[([^\\]]+)\\]").search(body)
		if bm != null:
			var n := _numbers(bm.get_string(1))
			if n.size() >= 4:
				frame = Rect2(n[0], n[1], n[2] - n[0], n[3] - n[1]).abs()
		var out: Array = []
		for p: Array in _walk(ctx, stream(ctx, id), own if own != "" else res, job):
			out.append([p[0], move * (p[1] as Transform2D), move * (p[2] as Rect2).intersection(frame)])
		job["in"][id] = out
	return job["in"][id]


static func _numbers(s: String) -> PackedFloat64Array:
	return s.replace("\n", " ").replace("\r", " ").replace("\t", " ").split_floats(" ", false)


static func _matrix(s: String) -> Transform2D:
	var n := _numbers(s)
	return Transform2D(Vector2(n[0], n[1]), Vector2(n[2], n[3]), Vector2(n[4], n[5])) if n.size() >= 6 else Transform2D.IDENTITY


## What a page draws, as text. Empty if it is packed in a way we don't know.
static func stream(ctx: Dictionary, id: int) -> String:
	var dict := _body(ctx, id)
	var filter := PDFImporter._get_rx("/Filter\\s*(?:\\[([^\\]]*)\\]|/(\\w+))").search(dict)
	var packed := ""
	if filter != null:
		packed = (filter.get_string(1) + filter.get_string(2)).replace("/", "").strip_edges()
	if not packed in ["", "FlateDecode"] or dict.find("/Predictor") != -1:
		return ""
	var raw := raw_stream(ctx, id)
	if packed != "":
		raw = PDFImporter.unpack(raw)
	# Text may have zeros in it, and a text ends at the first one. So: piece by piece
	var out := PackedStringArray()
	var from := 0
	while from < raw.size():
		var to := raw.find(0, from)
		if to == -1:
			to = raw.size()
		if to > from:
			out.append(raw.slice(from, to).get_string_from_ascii())
		from = to + 1
	return " ".join(out)


## What follows an object, just as it is in the file
static func raw_stream(ctx: Dictionary, id: int) -> PackedByteArray:
	var entry: Array = (ctx["xref"] as Dictionary).get(id, [])
	if entry.is_empty() or int(entry[0]) != 1:
		return PackedByteArray()
	var body := PDFImporter._pdf_get_obj_bytes(ctx, id)
	var dict := PDFImporter._bytes_to_safe_ascii(body)
	var lm := PDFImporter._get_rx("/Length\\s+(\\d+)(\\s+\\d+\\s+R)?").search(dict)
	if lm == null:
		return PackedByteArray()
	var size := int(lm.get_string(1))
	if lm.get_string(2) != "":
		size = int(_body(ctx, size).strip_edges())
	var f: FileAccess = ctx["file"]
	f.seek(int(entry[1]))
	var head := f.get_buffer(64)
	var from := PDFImporter._find_ascii_in_bytes(head, "obj", 0)
	if from == -1 or size <= 0 or size > 12000000:
		return PackedByteArray()
	f.seek(int(entry[1]) + from + 3 + body.size())
	var start := f.get_buffer(8)
	if start.slice(0, 6).get_string_from_ascii() != "stream":
		return PackedByteArray()
	f.seek(int(entry[1]) + from + 3 + body.size() + (8 if start[6] == 13 and start[7] == 10 else 7))
	return f.get_buffer(size)

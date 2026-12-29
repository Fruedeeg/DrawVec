extends RefCounted
## Where a theme puts things and what it builds around the page: the tab bar above, below or beside it,
## a frame, what lies over the page and how sliders and switches look. One line per theme in LOOK.
##
##   "tabs"    top, bottom, left or right
##   "frame"   what is drawn around the page, see paint_frame()
##   "room"    how much of it there is: left, top, right, bottom
##   "round"   corners of the page, "cut" makes them slanted
##   "fx"      what lies over the page, see page_effects.gd
##   "knob"    sliders and switches, see control_skins.gd
##   "dock"    where the toolbar goes when the theme is chosen
##   "sky"     a moving-looking background behind everything, drawn by a shader

const LOOK := {
	"midnight": {"knob": "ring"},
	"eink": {"tabs": "bottom", "frame": "reader", "room": [26, 26, 26, 40], "round": 5, "fx": "eink", "knob": "rule"},
	"nord": {"fx": "frost", "knob": "crystal", "frame": "ice", "room": [8, 8, 8, 8], "round": 10},
	"aurora": {"sky": "aurora", "frame": "sky", "room": [24, 10, 24, 24], "round": 26, "fx": "aurora", "knob": "glow"},
	"matcha": {"tabs": "left", "frame": "shoji", "room": [16, 34, 16, 16], "fx": "fiber", "knob": "bamboo"},
	"brutalist": {"tabs": "left", "frame": "slab", "room": [0, 0, 0, 64], "knob": "block"},
	"paper": {"tabs": "right", "frame": "notebook", "room": [40, 8, 6, 10], "round": 8, "fx": "pencil", "knob": "pencil"},
	"edition": {"frame": "masthead", "room": [22, 70, 22, 22], "fx": "news", "knob": "rule"},
	"blueprint": {"tabs": "bottom", "frame": "sheet", "room": [26, 26, 26, 26], "fx": "duo", "knob": "measure"},
	"comic": {"frame": "panel", "room": [18, 18, 18, 18], "fx": "dots", "knob": "bang"},
	"poster": {"tabs": "left", "frame": "shapes", "room": [0, 0, 0, 58], "fx": "riso", "knob": "shapes"},
	"moebius": {"tabs": "right", "frame": "desert", "room": [16, 16, 16, 104], "round": 12, "fx": "ligne", "knob": "planet"},
	"story": {"tabs": "bottom", "frame": "meadow", "room": [18, 16, 18, 62], "round": 26, "fx": "crayon", "knob": "sun"},
	"candy": {"tabs": "bottom", "frame": "icing", "room": [18, 34, 18, 18], "round": 24, "knob": "candy"},
	"office": {"tabs": "bottom", "frame": "status", "room": [5, 26, 5, 24], "knob": "track", "dock": "top"},
	"cutting": {"tabs": "right", "frame": "timeline", "room": [24, 0, 24, 82], "fx": "film", "knob": "fader", "dock": "left"},
	"future": {"tabs": "bottom", "sky": "dusk", "frame": "canopy", "room": [30, 40, 30, 112], "round": 34, "cut": true, "fx": "dusk", "knob": "chevron"},
	"matrix": {"tabs": "bottom", "frame": "signal", "room": [14, 46, 14, 14], "round": 20, "fx": "matrix", "knob": "dots"},
	"cassette": {"tabs": "right", "frame": "deck", "room": [30, 24, 30, 74], "round": 10, "fx": "tape", "knob": "fader"},
	"cyberpunk": {"tabs": "left", "frame": "brackets", "room": [16, 16, 16, 24], "round": 20, "cut": true, "fx": "neon", "knob": "laser"},
	"sprite": {"frame": "editor", "room": [44, 0, 0, 40], "fx": "sprite", "knob": "pixels"},
	"pocket": {"frame": "handheld", "room": [54, 40, 54, 104], "round": 4, "fx": "lcd", "knob": "segments"},
	"arcade": {"tabs": "bottom", "frame": "cabinet", "room": [46, 62, 46, 18], "round": 14, "fx": "crt", "knob": "meter"},
	"blocks": {"tabs": "left", "frame": "blocks", "room": [26, 26, 26, 26], "knob": "xp", "dock": "bottom"},
	"cafe": {"tabs": "left", "frame": "cafe", "room": [14, 44, 14, 54], "fx": "coffee", "knob": "coffee"},
	"deck": {"tabs": "bottom", "frame": "scales", "room": [34, 26, 34, 26], "knob": "tape"},
	"terminal": {"tabs": "left", "frame": "tube", "room": [36, 30, 36, 46], "round": 26, "fx": "phosphor", "knob": "text"},
	"desktop": {"tabs": "bottom", "frame": "window", "room": [12, 36, 12, 12], "knob": "track95", "dock": "top"},
	"retro_8bitdo": {"frame": "console", "room": [34, 16, 34, 56], "round": 8, "fx": "crt", "knob": "meter"},
	"pixel_cute": {"tabs": "left", "frame": "forest", "room": [30, 28, 30, 48], "round": 6, "knob": "vine"}
}

const SKY := {
	"aurora": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { v = VERTEX + from; }
void fragment() { vec2 u = v / all; vec3 c = mix(vec3(0.020, 0.030, 0.095), vec3(0.075, 0.060, 0.190), u.y); vec3 s = vec3(0.0);
	for (int i = 0; i < 4; i++) { float k = float(i); float w = 0.20 + 0.19 * k + 0.13 * sin(u.x * (3.1 + k) + k * 1.7) + 0.05 * sin(u.x * 11.0 + k * 4.0); float d = u.y - w;
		float ray = 0.45 + 0.55 * n(vec2(u.x * (46.0 + 9.0 * k), k * 7.0)); float a = d < 0.0 ? exp(d * (7.0 - k)) * ray : exp(-d * 42.0);
		vec3 t = mix(vec3(0.10, 0.98, 0.62), vec3(0.45, 0.30, 1.0), clamp(-d * 3.2 + k * 0.10, 0.0, 1.0)); t = mix(t, vec3(1.0, 0.32, 0.72), clamp(-d * 2.4 - 0.45, 0.0, 1.0)); s += t * a * (0.62 - 0.09 * k); }
	float st = step(0.9975, h(floor(v / 2.0))); vec3 day = mix(vec3(0.80, 0.86, 1.0), vec3(0.95, 0.90, 1.0), u.y); day = mix(day, vec3(0.62, 0.96, 0.88), clamp(s.g * 0.55, 0.0, 0.75)); day = mix(day, vec3(0.78, 0.66, 1.0), clamp(s.b * 0.35, 0.0, 0.7));
	COLOR = vec4(mix(c + s * 0.80 + st * 0.75 * (1.0 - u.y), day, light), 1.0); }""",
	"dusk": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(float p) { return fract(sin(p * 127.1) * 43758.5453); }
float n(float p) { float i = floor(p); float f = fract(p); return mix(h(i), h(i + 1.0), f * f * (3.0 - 2.0 * f)); }
void vertex() { v = VERTEX + from; }
void fragment() { vec2 u = vec2(v.x / all.x, max(0.0, (v.y - all.y + 240.0) / 300.0)); float y = 0.35 * clamp(v.y / (all.y - 240.0), 0.0, 1.0) + u.y / 0.62 * 0.65; vec3 a = mix(vec3(0.050, 0.070, 0.200), vec3(0.30, 0.52, 0.76), light); vec3 b = mix(vec3(0.42, 0.16, 0.42), vec3(0.96, 0.78, 0.62), light); vec3 d = mix(vec3(1.0, 0.47, 0.20), vec3(1.0, 0.62, 0.36), light);
	vec3 c = mix(a, b, smoothstep(0.0, 0.62, y)); c = mix(c, d, smoothstep(0.5, 1.0, y)); vec2 q = (v - vec2(all.x * 0.76, all.y - 126.0)) / 420.0; float r = length(q);
	c = mix(c, vec3(1.0, 0.86, 0.60), smoothstep(0.118, 0.114, r) * step(0.34, fract(q.y * 26.0 + 0.5) + smoothstep(0.02, -0.10, q.y))); c += d * exp(-r * 5.0) * 0.32;
	for (int i = 0; i < 3; i++) { float k = float(i); float x = v.x / (34.0 + 22.0 * k); float t = 0.50 - 0.05 * k - 0.20 * pow(n(floor(x) * 1.7 + k * 31.0), 3.0) * (0.45 + 0.4 * k) + 0.045 * k * 2.0; float sp = 1.0 - smoothstep(0.02, 0.10, abs(fract(x) - 0.5)); t -= sp * 0.07 * step(0.72, h(floor(x) + k * 9.0)); 
		vec3 m = mix(c, mix(vec3(0.045, 0.040, 0.115), vec3(0.34, 0.28, 0.42), light), 0.42 + 0.26 * k); if (u.y > t) { c = m; float w = step(0.80, h(floor(v.x / 5.0) + floor(v.y / 7.0) * 57.0 + k)); c += vec3(1.0, 0.76, 0.42) * w * 0.30 * step(t + 0.02, u.y) * (1.0 - 0.6 * light); } }
	float g = smoothstep(0.62, 0.9, u.y); c = mix(c, mix(vec3(0.050, 0.055, 0.110), vec3(0.62, 0.56, 0.60), light), g * 0.9); float l = smoothstep(0.985, 1.0, sin((u.x - 0.5) / max(0.02, u.y - 0.55) * 9.0)) * step(0.60, u.y); c += d * l * 0.35; COLOR = vec4(c, 1.0); }"""
}

const More := preload("res://more_themes.gd")

static var _fonts := {}
static var _made := {}
static var _sky := {}
static var info := {"name": "Note", "at": 1, "count": 1, "date": ""}


## Parts of the frame that do something: [place, what, name]
static var hits: Array = []
static var live_parts := true            # whether they move, see paint_live()
## What goes on: how much was written (px), where on the page (0 to 1), scroll and zoom, the push of the
## last scrolling. Frames and toolbars take part in it.
static var live := {"ink": 0.0, "at": 0.0, "origin": Vector2.ZERO, "zoom": 1.0, "push": Vector2.ZERO, "writes": false}


static func of(tid: String) -> Dictionary:
	return LOOK.get(tid, {})


## Room for the frame, smaller where the window is small. page is what would be left of the window.
static func room(pal: Dictionary, area: Vector2, share: float) -> PackedFloat32Array:
	var r: Array = pal.get("room", [0, 0, 0, 0])
	var k := clampf((minf(area.x * 0.8, area.y) - 260.0) / 420.0, 0.0, 1.0) * share
	var out := PackedFloat32Array()
	for v: float in r:
		out.append(roundf(v * k))
	return out


static func font(id: String) -> Font:
	if not _fonts.has(id):
		var path := "res://fonts/%s" % id
		var f: Resource = load(path) if ResourceLoader.exists(path) else null
		if f == null and FileAccess.file_exists(path):
			var raw := FontFile.new()
			f = raw if raw.load_dynamic_font(path) == OK else null
		_fonts[id] = f if f != null else ThemeDB.fallback_font
	return _fonts[id]


static func sky_material(kind: String, light: bool, all: Vector2, from: Vector2) -> ShaderMaterial:
	if not _sky.has(kind):
		var s := Shader.new()
		s.code = SKY[kind]
		_sky[kind] = s
	var m := ShaderMaterial.new()
	m.shader = _sky[kind]
	m.set_shader_parameter("light", 1.0 if light else 0.0)
	m.set_shader_parameter("all", all)
	m.set_shader_parameter("from", from)
	return m


# ---------------------------------------------------------------- Drawing helpers

static func _box(ci: CanvasItem, r: Rect2, col: Color, rad := 0.0, rim := Color.TRANSPARENT, bw := 0, shade := 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	sb.corner_detail = 8
	if bw > 0:
		sb.border_color = rim
		sb.set_border_width_all(bw)
	if shade > 0:
		sb.shadow_size = shade
		sb.shadow_color = Color(0, 0, 0, 0.3)
		sb.shadow_offset = Vector2(0, shade * 0.3)
	ci.draw_style_box(sb, r)


# Only a line around r.
static func _ring(ci: CanvasItem, r: Rect2, col: Color, bw: float, rad := 0.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = col
	sb.set_border_width_all(ceili(bw))
	sb.set_corner_radius_all(int(rad))
	sb.corner_detail = 10
	ci.draw_style_box(sb, r)


static func _say(ci: CanvasItem, f: Font, at: Vector2, text: String, px: int, col: Color, side := 0, wide := -1.0) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if wide > 0.0 and w > wide:
		while text.length() > 2 and f.get_string_size(text + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide:
			text = text.left(-1)
		text += "…"
		w = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	ci.draw_string(f, at - Vector2(w * 0.5 * side, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


# Text in the middle of a band: side 0 starts at x, 1 is centered there, 2 ends there.
static func _in(ci: CanvasItem, f: Font, x: float, y: float, h: float, text: String, px: int, col: Color, side := 0, wide := -1.0) -> void:
	_say(ci, f, Vector2(x, roundf(y + h * 0.5 + (f.get_ascent(px) - f.get_descent(px)) * 0.5)), text, px, col, side, wide)


static func _svg(ci: CanvasItem, key: String, r: Rect2, w: float, h: float, body: String, col := Color.WHITE) -> void:
	var on: float = clampf(UiIcons.PixelIcon._density() * r.size.x / w, 0.5, 4.0)
	var name := "%s|%.2f" % [key, on]
	if not _made.has(name):
		if _made.size() > 120:
			_made.clear()
		var img := Image.new()
		if img.load_svg_from_string("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%.1f\" height=\"%.1f\" viewBox=\"0 0 %.1f %.1f\">%s</svg>" % [w, h, w, h, body], on) != OK:
			return
		_made[name] = ImageTexture.create_from_image(img)
	ci.draw_texture_rect(_made[name], r, false, col)


static func _screw(ci: CanvasItem, p: Vector2, col: Color, r := 4.0) -> void:
	ci.draw_circle(p + Vector2(0, 0.8), r, col.lightened(0.35), true, -1.0, true)
	ci.draw_circle(p, r, col.darkened(0.25), true, -1.0, true)
	ci.draw_line(p - Vector2(r * 0.6, r * 0.45), p + Vector2(r * 0.6, r * 0.45), col.darkened(0.6), 1.3, true)


static func _lamp(ci: CanvasItem, p: Vector2, col: Color, r := 3.0) -> void:
	ci.draw_circle(p, r * 2.4, Color(col, 0.22), true, -1.0, true)
	ci.draw_circle(p, r, col, true, -1.0, true)
	ci.draw_circle(p - Vector2(r, r) * 0.3, r * 0.35, Color(1, 1, 1, 0.7), true, -1.0, true)


static func _hx(c: Color) -> String:
	return "#" + Color(c, 1.0).to_html(false)


# The four strips around the page.
static func _strips(s: Vector2, p: Rect2) -> Array[Rect2]:
	return [Rect2(0, 0, s.x, p.position.y), Rect2(0, p.end.y, s.x, s.y - p.end.y), Rect2(0, p.position.y, p.position.x, p.size.y), Rect2(p.end.x, p.position.y, s.x - p.end.x, p.size.y)]


static func _fill(ci: CanvasItem, s: Vector2, p: Rect2, col: Color) -> void:
	for r in _strips(s, p):
		if r.has_area():
			ci.draw_rect(r, col)


## The color the frame has right at the page, for the corners.
static func ground(pal: Dictionary) -> Color:
	var light := bool(pal.get("is_light", false))
	var tab := Color(pal["tab_bg"], 1.0)
	match str(pal.get("frame", "")):
		"reader": return Color.html("d3d2cd") if light else Color.html("1c1c1c")
		"ice": return tab
		"notebook": return Color.html("5b4636") if light else Color.html("3a281a")
		"desert": return Color(pal["hud_bg"], 1.0)
		"meadow": return Color(pal["browser_bg"], 1.0)
		"icing": return Color(pal["browser_bg"], 1.0)
		"signal": return Color.html("0b0b0b") if not light else Color.html("e9e9e9")
		"deck": return tab
		"brackets": return tab
		"handheld": return Color.html("4c5160") if light else Color.html("101820")
		"cabinet": return Color.html("0c0820")
		"tube": return Color.html("1c211d") if not light else Color.html("a9b5aa")
		"console": return Color.html("1b1b20")
		"forest": return tab
	return tab


# ---------------------------------------------------------------- Around the page

## s: the whole place, p: the page in it.
static func paint_frame(ci: Control, pal: Dictionary, p: Rect2) -> void:
	var s := ci.size
	var kind := str(pal.get("frame", ""))
	hits.clear()
	if kind == "" or p.size == s:
		return
	var light := bool(pal.get("is_light", false))
	var tab := Color(pal["tab_bg"], 1.0)
	var line := Color(pal["border"], 1.0)
	var acc := Color(pal["accent"], 1.0)
	var txt := Color(pal["text"], 1.0)
	var hud := Color(pal["hud_bg"], 1.0)
	var l := p.position.x
	var t := p.position.y
	var r := s.x - p.end.x
	var b := s.y - p.end.y
	var u := More.px()
	var g := ground(pal)
	var title := str(info["name"])
	var f := ci.get_theme_font("font", "Label")
	match kind:
		"ice":
			_fill(ci, s, p, tab)
		"sky":
			_ring(ci, p.grow(1.5), Color(1, 1, 1, 0.30 if not light else 0.85), 1.5, 25)
			_ring(ci, p.grow(5), Color(1, 1, 1, 0.08), 3, 28)
		"reader":
			_fill(ci, s, p, g)
			_ring(ci, p.grow(3), g.darkened(0.22), 1, 7)
			_ring(ci, p.grow(1), g.darkened(0.45), 1, 5)
			ci.draw_rect(Rect2(0, 0, s.x, 1), Color(1, 1, 1, 0.5 if light else 0.08))
			if b > 24:
				_in(ci, font("Fraunces.ttf"), s.x * 0.5, p.end.y, b, title, 14, Color(txt, 0.62), 1, s.x * 0.5)
				_in(ci, font("Fraunces.ttf"), s.x - r - 2, p.end.y, b, "%d / %d" % [info["at"], info["count"]], 12, Color(txt, 0.5), 2)
		"shoji":
			var wood := Color.html("8a6a45") if light else Color.html("3a2c1e")
			_fill(ci, s, p, wood)
			for i in 9:
				ci.draw_rect(Rect2(0, t * (0.12 + i * 0.1), s.x, 1), Color(0, 0, 0, 0.05 + 0.03 * (i % 3)))
			if t > 18:
				# Paper windows above
				var n := maxi(3, roundi(s.x / 120.0))
				var w := (s.x - 8.0) / n
				for i in n:
					var c := Rect2(4.0 + i * w + 2.0, 6, w - 4.0, t - 14)
					ci.draw_rect(c, Color.html("fbf3df") if light else Color.html("cdb98c").darkened(0.35))
					ci.draw_rect(Rect2(c.position, Vector2(c.size.x, 3)), Color(0, 0, 0, 0.10))
					for k in 2:
						ci.draw_rect(Rect2(c.position.x + c.size.x * (k + 1) / 3.0 - 1, c.position.y, 2, c.size.y), wood)
			_ring(ci, p.grow(2), wood.darkened(0.45), 2)
			_ring(ci, p.grow(4), wood.lightened(0.14), 1)
		"slab":
			_fill(ci, s, p, txt if light else Color.html("e63946"))
			if b > 30:
				var big := font("SpaceGrotesk.ttf")
				var px := int(b * 0.86)
				var ink := hud if light else Color.html("0c0c0d")
				_in(ci, big, 14, p.end.y, b, title, px, ink, 0, s.x - b * 3.4)
				_in(ci, big, s.x - 14, p.end.y, b, "%02d" % int(info["at"]), px, acc if light else ink, 2)
			ci.draw_rect(Rect2(0, p.end.y - 0, s.x, 4), acc if light else Color.html("f2f0ea"))
		"notebook":
			_fill(ci, s, p, g)
			# Edges of the pages below
			for i in 3:
				var k := 3 - i
				ci.draw_rect(Rect2(l, p.end.y + i * b * 0.24, p.size.x + r * 0.5 - i * 2, b * 0.24), hud.darkened(0.05 + 0.05 * (i % 2)))
				ci.draw_rect(Rect2(l, p.end.y + i * b * 0.24, p.size.x, 1), Color(0, 0, 0, 0.25))
			ci.draw_rect(Rect2(l * 0.42, t, l * 0.6, p.size.y), hud)
			if l > 20:
				var n := floori(p.size.y / 34.0)
				for i in n:
					var y := t + (i + 0.5) * p.size.y / n
					ci.draw_circle(Vector2(l * 0.72, y), 4.5, g.darkened(0.35), true, -1.0, true)
					for k in 2:
						ci.draw_arc(Vector2(l * 0.36, y - 1.0 + k * 3.0), l * 0.36, -PI * 0.92, PI * 0.02, 14, Color.html("8d949b") if k == 1 else Color.html("e8ecef"), 2.0, true)
		"masthead":
			_fill(ci, s, p, hud)
			if t > 34:
				var big := font("Fraunces.ttf")
				_in(ci, big, s.x * 0.5, 2, t - 24, "The Morning Edition", clampi(int(t * 0.52), 16, 40), txt, 1)
				var y := t - 21.0
				ci.draw_rect(Rect2(l, y, p.size.x, 1), line)
				ci.draw_rect(Rect2(l, t - 5, p.size.x, 3), line)
				_in(ci, big, l + 2, y, 16, str(info["date"]), 12, txt)
				_in(ci, big, s.x * 0.5, y, 16, title, 12, txt, 1, p.size.x * 0.45)
				_in(ci, big, p.end.x - 2, y, 16, "No. %d of %d" % [info["at"], info["count"]], 12, txt, 2)
			ci.draw_rect(Rect2(p.end.x + r * 0.5, t, 1, p.size.y), Color(line, 0.35))
			ci.draw_rect(Rect2(l * 0.5, t, 1, p.size.y), Color(line, 0.35))
			ci.draw_rect(Rect2(l, p.end.y + 3, p.size.x, 1), line)
		"sheet":
			_fill(ci, s, p, tab)
			_ring(ci, Rect2(3, 3, s.x - 6, s.y - 6), Color(line, 0.55), 1)
			_ring(ci, p.grow(1), Color(line, 0.95), 2)
			var nx := 8
			var ny := 4 if s.y < s.x else 8
			for i in nx + 1:
				var x := l + p.size.x * i / nx
				for y: Array in [[3.0, t - 1], [p.end.y + 1, s.y - 3]]:
					ci.draw_rect(Rect2(x, y[0], 1, y[1] - y[0]), Color(line, 0.55))
				if i < nx and t > 14:
					_in(ci, f, x + p.size.x / nx * 0.5, 3, t - 4, str(i + 1), 11, Color(txt, 0.8), 1)
					_in(ci, f, x + p.size.x / nx * 0.5, p.end.y + 1, b - 4, str(i + 1), 11, Color(txt, 0.8), 1)
			for i in ny + 1:
				var y := t + p.size.y * i / ny
				ci.draw_rect(Rect2(3, y, l - 4, 1), Color(line, 0.55))
				ci.draw_rect(Rect2(p.end.x + 1, y, r - 4, 1), Color(line, 0.55))
				if i < ny and l > 14:
					_in(ci, f, l * 0.5 + 1, y, p.size.y / ny, "ABCDEFGH"[i], 11, Color(txt, 0.8), 1)
					_in(ci, f, s.x - r * 0.5 - 1, y, p.size.y / ny, "ABCDEFGH"[i], 11, Color(txt, 0.8), 1)
		"panel":
			_fill(ci, s, p, Color.WHITE if light else Color.html("14102e"))
			var q := p.grow(4)
			ci.draw_rect(Rect2(q.position + Vector2(5, 5), q.size), Color.html("0d0d0d") if light else Color.html("12b5e0"))
			ci.draw_rect(q, Color.html("0d0d0d") if light else Color.WHITE)
			ci.draw_rect(Rect2(0, 0, s.x, 1), line)
		"shapes":
			_fill(ci, s, p, hud)
			if b > 20:
				var ink: Array = pal.get("inks", [])
				if ink.size() > 4:
					var n := maxi(6, roundi(s.x / b))
					var w := s.x / n
					_svg(ci, "bau%s%d" % [_hx(ink[1]), n], Rect2(0, p.end.y + 3, s.x, b - 3), w * n, b - 3, More._quarters(ink, w, n).replace("height=\"%.2f\"" % w, "height=\"%.2f\"" % w))
			ci.draw_rect(Rect2(0, p.end.y, s.x, 3), line)
		"desert":
			_fill(ci, s, p, hud)
			if b > 40:
				_desert(ci, Rect2(0, p.end.y + 6, s.x, b - 6), light)
			_ring(ci, p.grow(2), line, 2, 13)
			_ring(ci, p.grow(6), Color(line, 0.45), 1, 16)
		"meadow":
			_fill(ci, s, p, g)
			if b > 24:
				_meadow(ci, Rect2(0, p.end.y - 4, s.x, b + 4), light)
			_ring(ci, p.grow(4), Color.html("ffffff") if light else Color.html("5a539c"), 5, 29)
		"icing":
			_fill(ci, s, p, g)
			_ring(ci, p.grow(6), Color.html("ff8fc0") if light else Color.html("ff7ac0"), 7, 29)
			_ring(ci, p.grow(4), Color(1, 1, 1, 0.55), 2, 27)
			for i in 40:
				var q := Vector2(fmod(i * 137.0 + 20.0, s.x), fmod(i * 71.0, s.y))
				if not p.grow(12).has_point(q):
					ci.draw_set_transform(q, i * 1.7)
					_box(ci, Rect2(-5, -1.7, 10, 3.4), [Color.html("7fe0c8"), Color.html("ffd166"), Color.html("8ec5ff"), Color.WHITE][i % 4], 2)
			ci.draw_set_transform(Vector2.ZERO)
		"status":
			var top := Color.html("2f63c4") if light else Color.html("24272c")
			_fill(ci, s, p, tab)
			for i in ceili(t):
				var k := i / maxf(1.0, t)
				ci.draw_rect(Rect2(0, i, s.x, 1), top.lightened(0.45 * (1.0 - k) if k < 0.5 else 0.10 + 0.14 * k))
			if t > 18:
				_in(ci, f, l + 8, 0, t, "%s - Office Days" % title, 13, Color.WHITE, 0, s.x * 0.6)
			if b > 16:
				ci.draw_rect(Rect2(0, p.end.y, s.x, 1), Color(line, 0.6))
				var x := 8.0
				for w: Array in [["Note %d of %d" % [info["at"], info["count"]], 130.0], [str(info["date"]), 170.0]]:
					if x + w[1] < s.x:
						_in(ci, f, x + 4, p.end.y, b, w[0], 12, txt)
						ci.draw_rect(Rect2(x + w[1], p.end.y + 5, 1, b - 10), Color(line, 0.45))
						ci.draw_rect(Rect2(x + w[1] + 1, p.end.y + 5, 1, b - 10), Color(1, 1, 1, 0.5 if light else 0.08))
					x += w[1] + 6.0
			_ring(ci, p.grow(1), Color(line, 0.8), 1)
		"timeline":
			_fill(ci, s, p, Color.html("101112"))
			for x: float in [l * 0.5, p.end.x + r * 0.5]:
				if l > 12:
					for i in ceili(p.size.y / 26.0):
						_box(ci, Rect2(x - 5, 8 + i * 26.0, 10, 14), Color.html("e9e6dd") if light else Color.html("3b3d40"), 3)
			if b > 40:
				_timeline(ci, Rect2(0, p.end.y, s.x, b), pal, title)
		"canopy":
			# Polished metal around the window, the city shines in
			var steel := Color.html("dfe6ea") if light else Color.html("39415e")
			_cut_ring(ci, p.grow(4), 34, Color(0, 0, 0, 0.35), 9)
			_cut_ring(ci, p.grow(4), 34, steel.darkened(0.25), 6)
			_cut_ring(ci, p.grow(5), 34, steel.lightened(0.45), 1.5)
			_cut_ring(ci, p.grow(1), 34, acc, 1.5)
			if t > 26:
				var mf := font("Michroma.ttf")
				var plate := Rect2(s.x * 0.5 - 190, 5, 380, t - 13)
				ci.draw_colored_polygon([plate.position, plate.position + Vector2(plate.size.x, 0), plate.end - Vector2(24, 0), plate.position + Vector2(24, plate.size.y)], Color(steel.darkened(0.55), 0.86))
				ci.draw_polyline([plate.position, plate.position + Vector2(24, plate.size.y), plate.end - Vector2(24, 0), plate.position + Vector2(plate.size.x, 0)], acc, 1.5, true)
				_in(ci, mf, s.x * 0.5, 4, t - 14, title.to_upper(), 11, Color.html("fff1dc"), 1, 300)
				for i in 9:
					ci.draw_rect(Rect2(l + 44 + i * 15.0, t * 0.42, 9, 3), Color(acc, 0.95 - i * 0.09))
				_in(ci, mf, p.end.x - 44, 4, t - 14, "SECTOR %02d" % int(info["at"]), 9, Color.html("ffe2bf"), 2)
			for y: float in [p.get_center().y - 60, p.get_center().y + 60]:
				for x: float in [l * 0.5 - 2, p.end.x + r * 0.5 - 2]:
					ci.draw_rect(Rect2(x, y, 4, 30), Color(acc, 0.8))
		"signal":
			_fill(ci, s, p, g)
			if t > 26:
				_dot_text(ci, Vector2(l + 10, 9), title.to_upper(), maxf(2.0, floorf((t - 16.0) / 7.0)), txt if not light else Color.html("111111"), Color(txt, 0.10), s.x - l - r - 20)
		"deck":
			_deck(ci, s, p, pal, light, title)
		"brackets":
			_fill(ci, s, p, tab)
			var c2 := Color.html("21d4f5")
			for i in 4:
				_cut_ring(ci, p.grow(2.0 + i * 1.6), 22, Color(acc, [0.95, 0.35, 0.16, 0.07][i]), [2.0, 3.0, 4.0, 5.0][i])
			for x: float in [p.position.x + p.size.x * 0.12, p.position.x + p.size.x * 0.72]:
				ci.draw_rect(Rect2(x, t - 7, p.size.x * 0.14, 4), c2)
				ci.draw_rect(Rect2(x, t - 7, p.size.x * 0.14, 4).grow(3), Color(c2, 0.16))
			for i in floori(p.size.y / 60.0):
				ci.draw_rect(Rect2(3, t + 40 + i * 60.0, 5, 24), Color(c2 if i % 3 == 0 else acc, 0.75))
			if b > 18:
				_in(ci, font("ChakraPetch.ttf"), l + 26, p.end.y + 3, b - 3, title.to_upper(), 12, c2, 0, s.x * 0.4)
				_in(ci, font("ChakraPetch.ttf"), p.end.x - 26, p.end.y + 3, b - 3, "%02d//%02d" % [info["at"], info["count"]], 12, acc, 2)
		"editor":
			_editor(ci, s, p, pal, title)
		"handheld":
			_handheld(ci, s, p, light)
		"cabinet":
			_cabinet(ci, s, p, pal)
		"blocks":
			var stone := Color(pal["hud_bg"], 1.0)
			var inks: Array = pal.get("inks", [])
			for st in _strips(s, p):
				ci.draw_rect(st, stone.darkened(0.12))
			var a := {"a": stone.darkened(0.10), "b": stone.lightened(0.12), "c": stone.darkened(0.26), "d": stone.darkened(0.42)}
			var brick := ["bbbbbbbbbbbbbbbd", "baaacaaaaaabaacd", "baaaaaaaaaaaaacd", "baacaaabaaaaaacd", "baaaaaaaaacaaacd", "bcccccccccccccccd".left(16), "dddddddddddddddd", "bbbbbbbdbbbbbbbb", "aaaaaacdbaaacaaa", "acaaaaaacdbaaaaa".left(16), "aaabaaacdbaaaaac".left(16), "aaaaaaacdbaacaaa".left(16), "ccccccccdbcccccc".left(16), "dddddddddddddddd"]
			for st in _strips(s, p):
				if st.has_area():
					More._tile(ci, "brick%s" % light, brick, a, st)
			if inks.size() > 4 and t > 10:
				var cols := {"g": inks[0], "G": inks[1], "d": inks[2], "c": inks[3], "e": inks[4]}
				var rows: Array = More.TURF if light else More.LAVA
				More._tile(ci, "turft%s" % light, rows, cols, Rect2(0, 0, s.x, u * 8))
			for i in 2:
				_ring(ci, p.grow(u * (i + 1)), a["d"] if i == 0 else a["b"], u)
		"cafe":
			_cafe(ci, s, p, pal, light, title)
		"scales":
			_scales(ci, s, p, pal, f, title)
		"tube":
			_fill(ci, s, p, g)
			for i in 5:
				_ring(ci, p.grow(2.0 + i * 3.0), g.darkened(0.55 - i * 0.11), 3, 26 + i * 3.0)
			_ring(ci, Rect2(4, 4, s.x - 8, s.y - 8), g.lightened(0.16), 2, 16)
			if b > 28:
				_lamp(ci, Vector2(s.x - r - 12, s.y - b * 0.36), acc)
				_in(ci, font("DepartureMono.otf"), s.x * 0.5, s.y - b * 0.72, b * 0.66, "%s.TXT" % title.to_upper().replace(" ", "_"), 11, Color(txt, 0.7), 1, s.x * 0.5)
				for i in 9:
					ci.draw_rect(Rect2(l + 12 + i * 7.0, s.y - b * 0.52, 3, b * 0.30), g.darkened(0.55))
		"window":
			_window95(ci, s, p, pal, light, title)
		"console":
			_console(ci, s, p, light)
		"forest":
			_forest(ci, s, p, pal, light)


## The parts of a frame that move while one writes and scrolls. Little enough to be drawn anew every time.
static func paint_live(ci: Control, pal: Dictionary, p: Rect2) -> void:
	if not live_parts or p.size == ci.size:
		return
	var s := ci.size
	var light := bool(pal.get("is_light", false))
	var acc := Color(pal["accent"], 1.0)
	var txt := Color(pal["text"], 1.0)
	var ink: float = live["ink"]
	var at: float = live["at"]
	var b := s.y - p.end.y
	var u := More.px()
	var pen: Vector2 = live.get("pen", p.get_center())
	pen = pen.clamp(p.position, p.end)
	match str(pal.get("frame", "")):
		"reader":
			# How far one has read
			if b > 24:
				ci.draw_rect(Rect2(p.position.x, s.y - 5, p.size.x, 1), Color(txt, 0.3))
				ci.draw_rect(Rect2(p.position.x, s.y - 6, p.size.x * at, 3), Color(txt, 0.75))
		"deck":
			if b < 40:
				return
			var y := p.end.y + 12.0
			var h := b - 20.0
			var w := minf(190.0, s.x * 0.24)
			for i in 2:
				var c := Vector2(s.x * 0.5 - w * 0.5 + w * (0.27 if i == 0 else 0.73), y + h * 0.5)
				ci.draw_circle(c, h * lerpf(0.28, 0.45, 1.0 - at if i == 0 else at), Color.html("4a3326"), true, -1.0, true)
				ci.draw_circle(c, h * 0.20, Color.html("e8dcc4"), true, -1.0, true)
				for k in 6:
					ci.draw_line(c, c + Vector2.from_angle(k * TAU / 6.0 + ink * 0.03) * h * 0.18, Color.html("1b1814"), 2.0, true)
			_in(ci, font("IBMPlexMono.ttf"), s.x * 0.5, y + h * 0.5 - 7, 14, "%04d" % (int(ink / 40.0) % 10000), 10, Color.html("ffb066"), 1)
		"timeline":
			if b > 40:
				var x := roundf(64.0 + (s.x - 80.0) * at)
				ci.draw_rect(Rect2(x, p.end.y + 6, 1.5, b - 6), Color.html("ff4d4d"))
				ci.draw_colored_polygon([Vector2(x - 5, p.end.y + 2), Vector2(x + 6.5, p.end.y + 2), Vector2(x + 0.8, p.end.y + 11)], Color.html("ff4d4d"))
				if bool(live["writes"]):
					ci.draw_circle(Vector2(50, p.end.y + 9), 4, Color.html("ff3b3b"), true, -1.0, true)
		"desert":
			if b > 40:
				var x := fposmod(s.x * 0.36 + ink * 0.05, s.x + 60.0) - 30.0
				var k := (b - 6.0) / 100.0
				var foot := Vector2(x, p.end.y + 6 + k * (89.0 + 1.6 * sin(x * 0.02)))
				var ln := Color.html("43304f") if light else Color.html("e9d3b0")
				var st := sin(ink * 0.12) * 3.0
				ci.draw_line(foot + Vector2(0, -7) * k, foot + Vector2(st, 0) * k, ln, 1.6, true)
				ci.draw_line(foot + Vector2(0, -7) * k, foot + Vector2(-st, 0) * k, ln, 1.6, true)
				var robe := PackedVector2Array([foot + Vector2(-5, -3) * k, foot + Vector2(-2, -18) * k, foot + Vector2(3, -18) * k, foot + Vector2(6, -3) * k])
				ci.draw_colored_polygon(robe, Color.html("4f7fa8") if light else Color.html("8fb8e0"))
				robe.append(robe[0])
				ci.draw_polyline(robe, ln, 1.3, true)
				ci.draw_circle(foot + Vector2(0.6, -20) * k, 2.6 * k, Color.html("fff2cf"), true, -1.0, true)
				var hat := PackedVector2Array([foot + Vector2(-5, -21) * k, foot + Vector2(0.6, -34) * k, foot + Vector2(6, -21) * k])
				ci.draw_colored_polygon(hat, Color.html("d9775f"))
				hat.append(hat[0])
				ci.draw_polyline(hat, ln, 1.3, true)
				ci.draw_line(foot + Vector2(9 + st * 0.6, 0) * k, foot + Vector2(8, -24) * k, ln, 1.3, true)
				# Its shadow and a few footprints
				ci.draw_line(foot + Vector2(-2, 1) * k, foot + Vector2(-17, 3) * k, Color(ln, 0.4), 1.5, true)
				for i in 4:
					ci.draw_circle(foot + Vector2(-22 - i * 7, 2 + (i % 2) * 1.5) * k, 0.9, Color(ln, 0.45 - i * 0.09), true, -1.0, true)
		"meadow":
			if b > 24:
				for i in 2:
					var x := fposmod(s.x * (0.25 + i * 0.5) + ink * (0.09 + 0.03 * i), s.x + 80.0) - 40.0
					var hop := absf(sin(ink * 0.03 + i)) * 7.0
					var c := Vector2(x, p.end.y + b * 0.42 - hop)
					var fur := Color.html("fff7ea")
					ci.draw_circle(c + Vector2(0, hop + 6), 6.0, Color(0, 0, 0, 0.10), true, -1.0, true)
					ci.draw_circle(c, 6.5, fur, true, -1.0, true)
					ci.draw_circle(c + Vector2(4, 1.5), 5.4, fur, true, -1.0, true)
					ci.draw_circle(c + Vector2(8, -5), 4.6, fur, true, -1.0, true)
					for e: float in [-1.0, 2.0]:
						ci.draw_line(c + Vector2(7 + e, -8), c + Vector2(4.5 + e * 1.6 - hop * 0.3, -16 + hop * 0.3), fur, 2.8, true)
					ci.draw_circle(c + Vector2(10, -6), 0.9, Color.html("4b3a5c"), true, -1.0, true)
					ci.draw_circle(c + Vector2(-6, 0), 2.6, Color.WHITE, true, -1.0, true)
		"scales", "sheet":
			# Where the pen is
			var c := acc
			ci.draw_colored_polygon([Vector2(pen.x, p.position.y - 2), Vector2(pen.x - 6, p.position.y - 12), Vector2(pen.x + 6, p.position.y - 12)], c)
			ci.draw_colored_polygon([Vector2(p.position.x - 2, pen.y), Vector2(p.position.x - 12, pen.y - 6), Vector2(p.position.x - 12, pen.y + 6)], c)
			ci.draw_colored_polygon([Vector2(p.end.x + 2, pen.y), Vector2(p.end.x + 12, pen.y - 6), Vector2(p.end.x + 12, pen.y + 6)], c)
		"signal":
			var t := p.position.y
			if t > 26:
				var d := maxf(2.0, floorf((t - 16.0) / 7.0))
				var wide := s.x - p.position.x * 2.0 - 20.0
				var cols := floori(wide / d)
				for x in 10:
					var h := 1 + int(6.0 * absf(sin(x * 1.7 + 0.6 + ink * 0.02)) * (1.0 if live["writes"] else 0.45))
					for y in h:
						ci.draw_circle(Vector2(p.position.x + 10 + (cols - 11.5 + x) * d, 9 + (6.5 - y) * d), d * 0.42, Color.html("ff2a2a") if y > 3 else (Color.html("111111") if light else txt), true, -1.0, true)
		"cabinet":
			if p.position.y > 34:
				# A light runs along the sign
				var n := ceili((s.x - 16) / 18.0)
				for k in 3:
					var i := (int(ink / 45.0) + k * n / 3) % maxi(1, n)
					var c := Vector2(16 + i * 18.0, p.position.y - 5)
					ci.draw_circle(c, 8, Color(1, 0.95, 0.7, 0.35), true, -1.0, true)
					ci.draw_circle(c, 3.6, Color.WHITE, true, -1.0, true)
		"handheld", "console":
			if bool(live["writes"]):
				var c := Vector2(30, p.position.y + p.size.y * 0.30) if pal["frame"] == "handheld" else Vector2(196, p.end.y + 14 + 6 + (b - 18.0) * 0.5)
				if p.position.x > 20:
					ci.draw_circle(c, 9, Color(1, 0.3, 0.25, 0.35), true, -1.0, true)
					ci.draw_circle(c, 4, Color.html("ff8a7a"), true, -1.0, true)
		"canopy":
			if b > 60:
				# Traffic between the towers
				for i in 3:
					var way := 1.0 if i % 2 == 0 else -1.0
					var x := fposmod(s.x * (0.2 + i * 0.31) + way * (ink * (0.25 + 0.1 * i) + at * 900.0), s.x + 120.0) - 60.0
					var y := p.end.y + 24.0 + i * 15.0
					for k in 6:
						ci.draw_rect(Rect2(x - way * k * 7.0, y, 7, 1.6), Color(Color.html("ffd9a0") if way > 0.0 else Color.html("ff6a4a"), 0.7 - k * 0.11))
					ci.draw_colored_polygon([Vector2(x + way * 11, y + 0.8), Vector2(x, y - 2.4), Vector2(x - way * 5, y - 1.6), Vector2(x - way * 5, y + 3), Vector2(x + way * 2, y + 3)], Color.html("fff1dc"))
		"status":
			if b > 16 and s.x > 500:
				var f := ci.get_theme_font("font", "Label")
				_in(ci, f, 324, p.end.y, b, "Writing…" if live["writes"] else "Ready", 12, txt)
				_in(ci, f, s.x - 10, p.end.y, b, "%d%%" % roundi(float(live["zoom"]) * 100.0), 12, txt, 2)
				var z := Rect2(s.x - 160, p.end.y + b * 0.5 - 1, 96, 2)
				ci.draw_rect(z, Color(txt, 0.35))
				ci.draw_rect(Rect2(z.position.x + 96 * clampf(log(float(live["zoom"])) / log(8.0) * 0.5 + 0.5, 0, 1) - 2, z.position.y - 4, 5, 10), acc)
		"forest":
			if b > 34:
				# A duck out for a walk, with its young
				var x := fposmod(s.x * 0.3 + ink * 0.07, s.x + 120.0) - 20.0
				for i in 4:
					var big := 27.0 if i == 0 else 18.0
					var tex := UiIcons.make_pixel_charm_icon("duck" if i == 0 else "duckling", big)
					if tex != null:
						var up := roundf(absf(sin(ink * 0.05 + i)) * 2.0) * u
						ci.draw_texture_rect(tex, Rect2(roundf(x - (0.0 if i == 0 else 12.0 + i * 20.0)), s.y - big - 5 - up, big, big), false)
		"brackets":
			var n := floori(p.size.y / 60.0)
			if n > 0:
				var i := int(ink / 50.0) % n
				ci.draw_rect(Rect2(3, p.position.y + 40 + i * 60.0, 5, 24), Color.WHITE)
				ci.draw_rect(Rect2(0, p.position.y + 37 + i * 60.0, 11, 30), Color(acc, 0.35))
		"tube":
			if b > 28:
				for i in 9:
					if live["writes"] and i <= int(4.0 + 4.5 * sin(ink * 0.05)):
						ci.draw_rect(Rect2(p.position.x + 12 + i * 7.0, s.y - b * 0.52, 3, b * 0.30), acc)
		"cafe":
			if b > 34:
				var k := maxf(1.0, floorf((b - 10.0) / 13.0))
				for i in 3:
					var q := PackedVector2Array()
					for j in 9:
						q.append(Vector2(26 + i * (13.0 * k + 8.0) + 4.5 * k + 3.0 * sin(j * 0.8 + ink * 0.02 + i), s.y - 13.0 * k + 2.0 - j * 3.4))
					ci.draw_polyline(q, Color(1, 1, 1, 0.35), 2.0, true)
		"editor":
			pass


## Drawn over the edges of the page. It must not hide more than a little.
static func paint_front(ci: Control, pal: Dictionary) -> void:
	var s := ci.size
	var light := bool(pal.get("is_light", false))
	var kind := str(pal.get("frame", ""))
	var u := More.px()
	match kind:
		"panel":
			# The box of the narrator
			var f := font("Bangers.ttf")
			var t := str(info["name"]).left(28).to_upper()
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 26.0
			if s.x > 500.0:
				ci.draw_rect(Rect2(0, s.y - 34, w + 3, 34), Color.html("0d0d0d") if light else Color.WHITE)
				ci.draw_rect(Rect2(0, s.y - 31, w, 31), Color.html("ffd83d") if light else Color.html("e0246e"))
				_in(ci, f, 13, s.y - 31, 31, t, 20, Color.html("0d0d0d") if light else Color.WHITE)
		"icing":
			var c := Color.html("ff8fc0") if light else Color.html("ff7ac0")
			var drip := "<path d=\"M0 0H240V4"
			for d: float in [10.0, 22.0, 6.0, 14.0, 8.0, 27.0, 5.0, 16.0, 11.0, 4.0]:
				drip += "a4 4 0 0 0-8 0V%.1fa8 8 0 0 1-16 0V4" % (3.0 + d)
			drip += "z\" fill=\"%s\"/>" % _hx(c)
			var n := maxi(1, roundi(s.x / 260.0))
			for i in n:
				_svg(ci, "bigdrip%s" % light, Rect2(i * s.x / n, 0, s.x / n + 0.5, 40.0 * s.x / n / 240.0), 240, 40, drip)
		"cafe":
			# The awning hangs over the page a little.
			More._tile(ci, "awnf%s" % light, ["aaaaaabbbbbb", ".aaaa..bbbb.", "..aa....bb.."], {"a": Color(pal["inks"][0]).darkened(0.12), "b": Color(pal["inks"][1]).darkened(0.08)}, Rect2(0, 0, s.x, u * 3))
			ci.draw_rect(Rect2(0, 0, s.x, u), Color(0, 0, 0, 0.10))
		"forest":
			var leaf := {"g": Color.html("5f9a4a") if light else Color.html("2f5a38"), "G": Color.html("437a3a") if light else Color.html("204428"), "l": Color.html("8cc063") if light else Color.html("4a8050")}
			More._tile(ci, "leaff%s" % light, ["GgGGgGGgggGGgGGgGgGG", "gGgg.GgGgGgg.GGgg.gG", ".gg...gG.gg...gg...g", ".g.....g..g...g....."], leaf, Rect2(0, 0, s.x, u * 4))
		"handheld", "tube", "console", "cabinet":
			# Glass
			var gl := Color(1, 1, 1, 0.05 if light else 0.035)
			ci.draw_colored_polygon([Vector2(s.x * 0.62, 0), Vector2(s.x * 0.80, 0), Vector2(s.x * 0.80 - s.y * 0.45, s.y), Vector2(s.x * 0.62 - s.y * 0.45, s.y)], gl)
			for i in 6:
				ci.draw_rect(Rect2(0, i, s.x, 1), Color(0, 0, 0, 0.16 * (1.0 - i / 6.0)))
				ci.draw_rect(Rect2(i, 0, 1, s.y), Color(0, 0, 0, 0.10 * (1.0 - i / 6.0)))
		"deck", "timeline", "blocks", "shoji":
			for i in 5:
				ci.draw_rect(Rect2(0, i, s.x, 1), Color(0, 0, 0, 0.13 * (1.0 - i / 5.0)))
		"notebook":
			for i in 14:
				ci.draw_rect(Rect2(i, 0, 1, s.y), Color(0, 0, 0, 0.07 * (1.0 - i / 14.0)))


## Covers the corners of the page with what is around it.
static func corners(ci: CanvasItem, s: Vector2, rad: float, cut: bool, col: Color) -> void:
	for i in 4:
		var c := Vector2(s.x if i in [1, 2] else 0.0, s.y if i > 1 else 0.0)
		var d := Vector2(-1.0 if i in [1, 2] else 1.0, -1.0 if i > 1 else 1.0)
		var pts := PackedVector2Array([c - d * 2.0])
		if cut:
			pts.append(c + Vector2(d.x * rad, -d.y * 2.0))
			pts.append(c + Vector2(d.x * rad, 0))
			pts.append(c + Vector2(0, d.y * rad))
			pts.append(c + Vector2(-d.x * 2.0, d.y * rad))
		else:
			pts.append(c + Vector2(d.x * rad, -d.y * 2.0))
			for k in 13:
				var a := k / 12.0 * PI * 0.5
				pts.append(c + d * rad - Vector2(d.x * sin(a), d.y * cos(a)) * rad)
			pts.append(c + Vector2(-d.x * 2.0, d.y * rad))
		ci.draw_colored_polygon(pts, col)
		var rim := pts.slice(2, pts.size() - 1)
		if rim.size() > 1:
			ci.draw_polyline(rim, col, 1.0, true)


static func _cut_ring(ci: CanvasItem, r: Rect2, c: float, col: Color, w: float) -> void:
	var a := r.position
	var e := r.end
	ci.draw_polyline([Vector2(a.x + c, a.y), Vector2(e.x - c, a.y), Vector2(e.x, a.y + c), Vector2(e.x, e.y - c), Vector2(e.x - c, e.y), Vector2(a.x + c, e.y), Vector2(a.x, e.y - c), Vector2(a.x, a.y + c), Vector2(a.x + c, a.y), Vector2(a.x + c + 1, a.y)], col, w, true)


# A desert that goes on forever: far mesas, a wanderer, floating stones.
static func _desert(ci: CanvasItem, r: Rect2, light: bool) -> void:
	var ink := "#43304f" if light else "#e9d3b0"
	var sky := "#f7c9a0" if light else "#2b2350"
	var far := "#e8a48c" if light else "#4b3a78"
	var mid := "#e9c07a" if light else "#7a4f8a"
	var near := "#f3dca6" if light else "#a8688a"
	var teal := "#6fc0b4" if light else "#58b8b0"
	var st := "stroke=\"%s\" stroke-width=\"1.300\" stroke-linejoin=\"round\" stroke-linecap=\"round\"" % ink
	var b := "<rect width=\"900\" height=\"100\" fill=\"%s\"/><circle cx=\"690\" cy=\"34\" r=\"19\" fill=\"%s\" %s/>" % [sky, "#fff2cf" if light else "#ffd98f", st]
	b += "<path d=\"M0 58l40-3 12-20 46-2 14 21 60 3 20-31 70-2 10 12 34 1 14 21 90 3 30-12 40 9 90 1 12-28 58-3 16 30 74 2 22-15 60 11 88 2V100H0z\" fill=\"%s\" %s/>" % [far, st]
	b += "<path d=\"M0 72c90-14 160 6 260-2s180-16 300-3 210-6 340 2V100H0z\" fill=\"%s\" %s/><path d=\"M0 86c120-13 230 7 380-2s300-10 520 3V100H0z\" fill=\"%s\" %s/>" % [mid, st, near, st]
	b += "<g fill=\"none\" stroke=\"%s\" stroke-width=\".7\" stroke-opacity=\".75\" stroke-linecap=\"round\">" % ink
	for i in 34:
		var x := 26.0 * i + 8.0
		b += "<path d=\"M%.1f %.1fl%.1f 1.600M%.1f %.1fl9 1\"/>" % [x, 76.0 + 3.0 * sin(i * 1.3), 7.0 + 5.0 * absf(sin(i * 2.1)), x + 6.0, 92.0 + 2.0 * cos(i * 1.7)]
	for i in 12:
		b += "<path d=\"M%.1f 38v%.1f\"/>" % [56.0 + i * 3.6, 6.0 + 9.0 * absf(sin(i * 1.9))]
		b += "<path d=\"M%.1f 28v%.1f\"/>" % [548.0 + i * 4.0, 8.0 + 14.0 * absf(sin(i * 2.3))]
	b += "</g>"
	# Floating stones, a tower and a wanderer with a tall hat
	b += "<path d=\"M420 20l16-9 18 4 7 11-14 11-20-2z\" fill=\"%s\" %s/><path d=\"M436 11l3 14 22 1M439 25l-6 10\" fill=\"none\" %s stroke-width=\".8\"/><path d=\"M486 38l8-5 9 2 2 6-8 4-9-2z\" fill=\"%s\" %s/>" % [teal, st, st, teal, st]
	b += "<path d=\"M250 84c2-24 4-44 9-52 5 8 7 28 9 52z\" fill=\"%s\" %s/><ellipse cx=\"259\" cy=\"32\" rx=\"9\" ry=\"3\" fill=\"%s\" %s/><path d=\"M256 60h6M255 68h8\" %s/>" % ["#d9775f" if light else "#d98a6c", st, teal, st, st]
	var walker := "<path d=\"M340 90l3-14 5 0 3 14z\" fill=\"%s\" %s/><circle cx=\"345.500\" cy=\"73\" r=\"2.300\" fill=\"#fff2cf\" %s/><path d=\"M341 72l4.500-11 4.500 11z\" fill=\"%s\" %s/><path d=\"M352 90V70\" %s/>" % ["#4f7fa8" if light else "#8fb8e0", st, st, "#d9775f", st, st]
	b += "" if live_parts else walker
	var n := maxi(1, roundi(r.size.x / (r.size.y * 9.0)))
	var w := r.size.x / n
	for i in n:
		_svg(ci, "desert%s%s" % [light, live_parts], Rect2(r.position.x + i * w, r.position.y, w + 0.5, r.size.y), 900, 100, b)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), Color.html(ink.trim_prefix("#")))


static func _meadow(ci: CanvasItem, r: Rect2, light: bool) -> void:
	var a := "#9bd894" if light else "#4a4590"
	var c := "#6fbf8b" if light else "#35316e"
	var b := "<path d=\"M0 26C80 2 160 30 250 14s170-6 250 6 160-14 200 4V70H0z\" fill=\"%s\"/><path d=\"M0 42C120 24 220 48 340 34s240 14 360 2V70H0z\" fill=\"%s\"/>" % [a, c]
	for i in 22:
		var x := 14.0 + i * 31.0 + 9.0 * sin(i * 2.7)
		var y := 40.0 + 9.0 * absf(sin(i * 1.9))
		var pc: String = ["#ffd56b", "#ff9e8a", "#ffffff", "#b9a2f0"][i % 4]
		b += "<path d=\"M%.1f %.1fv12\" stroke=\"%s\" stroke-width=\"1.600\"/>" % [x, y, "#4d9a6a" if light else "#6a64c0"]
		for k in 5:
			b += "<circle cx=\"%.1f\" cy=\"%.1f\" r=\"2.500\" fill=\"%s\"/>" % [x + 3.0 * cos(k * TAU / 5.0), y + 3.0 * sin(k * TAU / 5.0), pc]
		b += "<circle cx=\"%.1f\" cy=\"%.1f\" r=\"1.900\" fill=\"#f39a4a\"/>" % [x, y]
	var rabbit := "<path d=\"M600 40c-2-10 6-14 12-12s12-2 14 6 0 12-6 12h-14c-4 0-5-2-6-6z\" fill=\"#fff7ea\"/><circle cx=\"624\" cy=\"31\" r=\"6\" fill=\"#fff7ea\"/><path d=\"M621 26l-3-8M626 25l1-8\" stroke=\"#fff7ea\" stroke-width=\"3.600\" stroke-linecap=\"round\"/><circle cx=\"626\" cy=\"30\" r=\"1\" fill=\"#4b3a5c\"/><circle cx=\"599\" cy=\"41\" r=\"3\" fill=\"#fff\"/>"
	b += "" if live_parts else rabbit
	var n := maxi(1, roundi(r.size.x / (r.size.y * 9.0)))
	var w := r.size.x / n
	for i in n:
		_svg(ci, "meadow%s%s" % [light, live_parts], Rect2(r.position.x + i * w, r.position.y, w + 0.5, r.size.y), 700, 70, b)


static func _timeline(ci: Control, r: Rect2, pal: Dictionary, title: String) -> void:
	var light := bool(pal.get("is_light", false))
	var bg := Color(pal["tab_bg"], 1.0)
	var txt := Color(pal["text"], 1.0)
	var acc := Color(pal["accent"], 1.0)
	var f := ci.get_theme_font("font", "Label")
	var ink: Array = pal.get("inks", [acc, acc, acc])
	ci.draw_rect(r, bg)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(0, 0, 0, 0.6))
	ci.draw_rect(Rect2(r.position + Vector2(0, 1), Vector2(r.size.x, 15)), bg.darkened(0.12))
	var x0 := 64.0
	for i in ceili((r.size.x - x0) / 12.0):
		var long := i % 10 == 0
		ci.draw_rect(Rect2(r.position + Vector2(x0 + i * 12.0, 16.0 - (9.0 if long else 4.0)), Vector2(1, 9.0 if long else 4.0)), Color(txt, 0.5 if long else 0.25))
		if long and i > 0:
			_say(ci, f, r.position + Vector2(x0 + i * 12.0 + 3, 11), "00:%02d" % (i / 2), 9, Color(txt, 0.55))
	var h := (r.size.y - 20.0) / 3.0
	for k in 3:
		var y := r.position.y + 18.0 + k * h
		ci.draw_rect(Rect2(0, y, r.size.x, h - 2), bg.darkened(0.06) if light else bg.lightened(0.04))
		_in(ci, f, 10, y, h - 2, ["V1", "A1", "A2"][k], 10, Color(txt, 0.7))
		var x := x0 + k * 22.0
		var i := 0
		while x < r.size.x - 10.0:
			var w := minf(90.0 + 130.0 * absf(sin(i * 2.3 + k * 1.7)), r.size.x - x - 4.0)
			var c: Color = Color(ink[k]).lerp(bg, 0.45 if light else 0.5)
			_box(ci, Rect2(x, y + 1, w, h - 4), c, 3, c.lightened(0.25), 1)
			if k > 0:
				for q in floori((w - 8.0) / 3.0):
					var a := absf(sin(q * 0.9 + i) * sin(q * 0.23 + k)) * (h - 8.0)
					ci.draw_rect(Rect2(x + 4 + q * 3.0, y + (h - 2) * 0.5 - a * 0.5, 1, maxf(1.0, a)), Color(1, 1, 1, 0.45))
			elif w > 60:
				_in(ci, f, x + 6, y, h - 2, title if i % 2 == 0 else "Title", 10, Color(1, 1, 1, 0.8) if not light else Color(0, 0, 0, 0.7), 0, w - 12)
			x += w + 3.0 + (26.0 if i % 3 == 2 else 0.0)
			i += 1
	if live_parts:
		return
	var at := roundf(r.size.x * 0.38)
	ci.draw_rect(Rect2(at, r.position.y + 6, 1.5, r.size.y - 6), Color.html("ff4d4d"))
	ci.draw_colored_polygon([Vector2(at - 5, r.position.y + 2), Vector2(at + 6.5, r.position.y + 2), Vector2(at + 0.8, r.position.y + 11)], Color.html("ff4d4d"))


const GLYPHS := {" ": [0, 0, 0, 0, 0], "A": [126, 9, 9, 9, 126], "B": [127, 73, 73, 73, 54], "C": [62, 65, 65, 65, 34], "D": [127, 65, 65, 65, 62], "E": [127, 73, 73, 73, 65], "F": [127, 9, 9, 9, 1], "G": [62, 65, 73, 73, 58], "H": [127, 8, 8, 8, 127], "I": [0, 65, 127, 65, 0], "J": [32, 64, 65, 63, 1], "K": [127, 8, 20, 34, 65], "L": [127, 64, 64, 64, 64], "M": [127, 2, 12, 2, 127], "N": [127, 4, 8, 16, 127], "O": [62, 65, 65, 65, 62], "P": [127, 9, 9, 9, 6], "Q": [62, 65, 81, 33, 94], "R": [127, 9, 25, 41, 70], "S": [38, 73, 73, 73, 50], "T": [1, 1, 127, 1, 1], "U": [63, 64, 64, 64, 63], "V": [31, 32, 64, 32, 31], "W": [63, 64, 56, 64, 63], "X": [99, 20, 8, 20, 99], "Y": [7, 8, 112, 8, 7], "Z": [97, 81, 73, 69, 67],
	"0": [62, 81, 73, 69, 62], "1": [0, 66, 127, 64, 0], "2": [66, 97, 81, 73, 70], "3": [33, 65, 69, 75, 49], "4": [24, 20, 18, 127, 16], "5": [39, 69, 69, 69, 57], "6": [60, 74, 73, 73, 48], "7": [1, 113, 9, 5, 3], "8": [54, 73, 73, 73, 54], "9": [6, 73, 73, 41, 30], ".": [0, 96, 96, 0, 0], ",": [0, 80, 48, 0, 0], "-": [8, 8, 8, 8, 8], ":": [0, 54, 54, 0, 0], "/": [32, 16, 8, 4, 2], "!": [0, 0, 95, 0, 0], "?": [2, 1, 81, 9, 6], "Ä": [125, 10, 9, 10, 125], "Ö": [61, 66, 66, 66, 61], "Ü": [61, 64, 64, 64, 61]}


# A board of lamps. All of them can be seen, those of the text are lit.
static func _dot_text(ci: CanvasItem, at: Vector2, text: String, d: float, on: Color, off: Color, wide: float) -> void:
	var cols := floori(wide / d)
	var bits := []
	for ch in text:
		bits.append_array(GLYPHS.get(ch, [127, 65, 65, 65, 127]))
		bits.append(0)
	var lit := PackedVector2Array()
	for x in cols:
		for y in 7:
			var p := at + Vector2((x + 0.5) * d, (y + 0.5) * d)
			if x < bits.size() and (int(bits[x]) >> y) & 1:
				lit.append(p)
			else:
				ci.draw_rect(Rect2(p - Vector2.ONE * d * 0.22, Vector2.ONE * d * 0.44), off)
	for p in lit:
		ci.draw_circle(p, d * 0.42, on, true, -1.0, true)
	# A level meter at the end
	for x in 0 if live_parts else 10:
		var h := 1 + int(6.0 * absf(sin(x * 1.7 + 0.6)))
		for y in h:
			ci.draw_circle(at + Vector2((cols - 11.5 + x) * d, (6.5 - y) * d), d * 0.42, Color.html("ff2a2a") if y > 3 else on, true, -1.0, true)


static func _deck(ci: Control, s: Vector2, p: Rect2, pal: Dictionary, light: bool, title: String) -> void:
	var g := ground(pal)
	var b := s.y - p.end.y
	_fill(ci, s, p, g)
	for i in 3:
		ci.draw_rect(Rect2(0, i, s.x, 1), Color(1, 1, 1, (0.5 if light else 0.10) * (1.0 - i / 3.0)))
	for i in 4:
		_ring(ci, p.grow(1.0 + i * 2.0), [g.darkened(0.7), g.darkened(0.45), g.darkened(0.2), g.lightened(0.2)][i], 2, 11 + i * 2)
	if p.position.x > 16:
		for q: Vector2 in [Vector2(12, 12), Vector2(s.x - 12, 12), Vector2(12, s.y - 12), Vector2(s.x - 12, s.y - 12)]:
			_screw(ci, q, g)
	if b < 40:
		return
	var y := p.end.y + 12.0
	var h := b - 20.0
	# Tape behind a small window
	var w := minf(190.0, s.x * 0.24)
	var win := Rect2(s.x * 0.5 - w * 0.5, y, w, h)
	_box(ci, win, Color.html("1b1814"), 6, g.darkened(0.5), 2)
	for x: float in [] if live_parts else [0.27, 0.73]:
		var c := win.position + Vector2(w * x, h * 0.5)
		ci.draw_circle(c, h * (0.44 if x < 0.5 else 0.33), Color.html("4a3326"), true, -1.0, true)
		ci.draw_circle(c, h * 0.20, Color.html("e8dcc4"), true, -1.0, true)
		for k in 6:
			ci.draw_line(c, c + Vector2.from_angle(k * TAU / 6.0 + x) * h * 0.18, Color.html("1b1814"), 2.0, true)
	# Stripes and a label
	for i in 4:
		ci.draw_rect(Rect2(win.end.x + 18, y + 4 + i * (h - 8) / 4.0, s.x - win.end.x - p.position.x - 26, (h - 8) / 4.0 - 2), [Color.html("d9542b"), Color.html("e8963a"), Color.html("e6c65a"), Color.html("3f8f86")][i])
	var lab := Rect2(p.position.x + 6, y + 2, win.position.x - p.position.x - 28, h - 4)
	if lab.size.x > 80:
		_box(ci, lab, Color.html("f3ead4") if light else Color.html("d8ccb0"), 3, g.darkened(0.4), 1)
		var f := font("IBMPlexMono.ttf")
		_in(ci, f, lab.position.x + 10, lab.position.y, lab.size.y * 0.56, title, 13, Color.html("2a241c"), 0, lab.size.x - 60)
		ci.draw_rect(Rect2(lab.position.x + 8, lab.position.y + lab.size.y * 0.58, lab.size.x - 16, 1), Color.html("c0503a"))
		_in(ci, f, lab.position.x + 10, lab.position.y + lab.size.y * 0.56, lab.size.y * 0.44, "SIDE A   %s" % info["date"], 9, Color(0.16, 0.14, 0.11, 0.7), 0, lab.size.x - 40)
		_lamp(ci, Vector2(lab.end.x - 14, lab.position.y + 13), Color.html("ff4a2a"))


static func _editor(ci: Control, s: Vector2, p: Rect2, pal: Dictionary, title: String) -> void:
	var u := More.px()
	var hud := Color(pal["hud_bg"], 1.0)
	var line := Color(pal["border"], 1.0)
	var txt := Color(pal["text"], 1.0)
	var acc := Color(pal["accent"], 1.0)
	var ink: Array = pal["inks"]
	var l := p.position.x
	var b := s.y - p.end.y
	var f := ci.get_theme_font("font", "Label")
	_fill(ci, s, p, hud)
	if l > 24:
		# The palette, two colors wide
		var c := floorf((l - u * 6.0) / 2.0)
		for i in ink.size():
			var q := Rect2(u * 3.0 + (i % 2) * c, u * 3.0 + (i / 2) * c, c, c)
			ci.draw_rect(q, line)
			ci.draw_rect(q.grow(-u * 0.5), ink[i])
			hits.append([q, "color:" + (ink[i] as Color).to_html(false), "Color"])
		ci.draw_rect(Rect2(u * 3.0 + c, u * 3.0 + c, c, c).grow(-u * 0.5), Color.WHITE, false, u)
		var y := u * 5.0 + 8.0 * c
		for i in 2:
			var q := Rect2(u * 4.0 + (1 - i) * c * 0.6, y + (1 - i) * c * 0.6, c * 1.2, c * 1.2)
			ci.draw_rect(q, line)
			ci.draw_rect(q.grow(-u), ink[[8, 4][i]])
	ci.draw_rect(Rect2(l - u, 0, u, p.end.y), line)
	ci.draw_rect(Rect2(0, p.end.y, s.x, u), line)
	if b > 24:
		# Frames of the animation
		var y := p.end.y + u * 3.0
		var h := b - u * 6.0
		for i in 5:
			var tri := Rect2(8 + i * (h + 2), y, h, h)
			ci.draw_rect(tri, line)
			ci.draw_rect(tri.grow(-u), Color(pal["btn_bg"], 1.0))
			hits.append([tri, ["first", "prev", "next", "next", "last"][i], ["First Note", "Previous Note", "Next Note", "Next Note", "Last Note"][i]])
			var m := tri.get_center()
			var d: float = [-1.0, -1.0, 1.0, 1.0, 1.0][i]
			if i == 2:
				for k in 4:
					ci.draw_rect(Rect2(m.x - u * 2 + k * u, m.y - u * (3 - k * 0.8), u, u * 2.0 * (3 - k * 0.8)), txt)
			else:
				for k in 3:
					ci.draw_rect(Rect2(m.x + (k - 1) * u * -d, m.y - u * (k + 0.5), u, u * (2 * k + 1)), txt)
		var x := 8 + 5 * (h + 2) + 14
		_in(ci, f, x, y, h, title, UiIcons.whole_text(13), txt, 0, 150)
		x += 160
		var i := 1
		while x < s.x - h - 8 and i <= maxi(int(info["count"]), 1) + 8:
			var q := Rect2(x, y, h, h)
			ci.draw_rect(q, line)
			ci.draw_rect(q.grow(-u), acc.lerp(hud, 0.3) if i == int(info["at"]) else Color(pal["panel_bg"], 1.0))
			_in(ci, f, q.get_center().x, y, h, str(i), UiIcons.whole_text(12), txt if i <= int(info["count"]) else Color(txt, 0.35), 1)
			if i <= int(info["count"]):
				hits.append([q, "tab:%d" % (i - 1), "Note %d" % i])
			x += h - u
			i += 1


static func _handheld(ci: Control, s: Vector2, p: Rect2, light: bool) -> void:
	var shell := Color.html("cfcdc2") if light else Color.html("23333c")
	var glass := ground({"frame": "handheld", "is_light": light, "tab_bg": Color.BLACK})
	var u := More.px()
	var b := s.y - p.end.y
	_fill(ci, s, p, shell)
	ci.draw_rect(Rect2(0, 0, s.x, u), shell.lightened(0.4))
	var lens := Rect2(10, 8, s.x - 20, p.end.y - 8 + minf(30.0, b * 0.3))
	_box(ci, lens, glass, 10, glass.darkened(0.45), int(u))
	if p.position.x < 24:
		return
	for i in 2:
		var c := [Color.html("a3325e"), Color.html("3b4a9c")][i] as Color
		var y := 18.0 + i * 7.0
		ci.draw_rect(Rect2(lens.position.x + 14, y, lens.size.x * 0.30, 3), c)
		ci.draw_rect(Rect2(lens.end.x - 14 - lens.size.x * 0.30, y, lens.size.x * 0.30, 3), c)
	_in(ci, font("Jersey10.ttf"), s.x * 0.5, 11, 18, "POCKET LCD NOTEBOOK", 19, Color.html("c9ccd6"), 1)
	_lamp(ci, Vector2(lens.position.x + 20, p.position.y + p.size.y * 0.30), Color.html("ff3b3b"), 4)
	_in(ci, font("Jersey10.ttf"), lens.position.x + 20, p.position.y + p.size.y * 0.30 + 6, 18, "ON", 19, Color.html("9ea3b3"), 1)
	if b < 60:
		return
	var y0 := lens.end.y
	var mid := (y0 + s.y) * 0.5
	var h := s.y - y0
	# Cross, two round buttons, two slanted ones and the slots of the speaker
	var k := h * 0.26
	var dark := Color.html("2c2d33")
	for q in [Rect2(-k * 1.5, -k * 0.5, k * 3.0, k), Rect2(-k * 0.5, -k * 1.5, k, k * 3.0)]:
		var a: Rect2 = q
		a.position += Vector2(96, mid)
		_box(ci, Rect2(a.position + Vector2(0, 2), a.size), shell.darkened(0.35), 2)
		_box(ci, a, dark, 2)
	for w: Array in [[Vector2(-k, 0), "pan:-160,0", "Left"], [Vector2(k, 0), "pan:160,0", "Right"], [Vector2(0, -k), "pan:0,-160", "Up"], [Vector2(0, k), "pan:0,160", "Down"]]:
		hits.append([Rect2(Vector2(96, mid) + w[0] - Vector2(k, k) * 0.5, Vector2(k, k)), w[1], w[2]])
	for i in 2:
		var c := Vector2(s.x - 74 - i * h * 0.72, mid + (-0.10 + i * 0.20) * h)
		ci.draw_circle(c + Vector2(0, 2), h * 0.24, shell.darkened(0.4), true, -1.0, true)
		ci.draw_circle(c, h * 0.24, Color.html("a3325e") if light else Color.html("2f9c93"), true, -1.0, true)
		ci.draw_circle(c - Vector2(h, h) * 0.07, h * 0.06, Color(1, 1, 1, 0.35), true, -1.0, true)
		_in(ci, font("Jersey10.ttf"), c.x, c.y - 9, 18, ["A", "B"][i], 19, Color(1, 1, 1, 0.75), 1)
		hits.append([Rect2(c - Vector2(h, h) * 0.26, Vector2(h, h) * 0.52), ["redo", "undo"][i], ["Redo", "Undo"][i]])
	for i in 2:
		ci.draw_set_transform(Vector2(s.x * 0.5 - 40 + i * 70, mid), -0.42)
		_box(ci, Rect2(-20, -4.5, 40, 9), shell.darkened(0.42), 5)
		hits.append([Rect2(s.x * 0.5 - 62 + i * 70, mid - 16, 44, 32), ["browse", "settings"][i], ["Notes", "Settings"][i]])
	for i in 6:
		ci.draw_set_transform(Vector2(s.x * 0.5 + 120 + i * 13.0, mid), -0.42 + PI * 0.5)
		if s.x * 0.5 + 200 < s.x - 74 - h * 1.1:
			_box(ci, Rect2(-h * 0.24, -2.2, h * 0.48, 4.4), shell.darkened(0.30), 2)
	ci.draw_set_transform(Vector2.ZERO)


static func _cabinet(ci: Control, s: Vector2, p: Rect2, pal: Dictionary) -> void:
	var u := More.px()
	var dark := ground(pal)
	var ink: Array = pal["inks"]
	_fill(ci, s, p, dark)
	var l := p.position.x
	var t := p.position.y
	if l > 20:
		for side in 2:
			var x := 0.0 if side == 0 else p.end.x
			for i in 5:
				var c: Color = [Color.html("ff3ea5"), Color.html("ff8a3d"), Color.html("ffd23f"), Color.html("35e0ff"), Color.html("6a4bff")][i]
				var w := l * 0.15
				var a := x + (4.0 + i * w if side == 0 else l - 4.0 - (i + 1) * w)
				var d := -30.0 if side == 0 else 30.0
				ci.draw_colored_polygon([Vector2(a, t * 0.9), Vector2(a + w - 2, t * 0.9), Vector2(a + w - 2, s.y * 0.55 + i * 14.0 + d * 0.0), Vector2(a + w - 2, s.y), Vector2(a, s.y)], Color(c, 0.92 if i % 2 == 0 else 0.75))
			ci.draw_rect(Rect2(x, 0, l, s.y), Color(0, 0, 0, 0.0))
	for i in 3:
		_ring(ci, p.grow(2.0 + i * 3.0), Color.html("05020e").lightened(i * 0.07), 3, 14 + i * 3)
	if t < 34:
		return
	# The sign above, lit from behind
	var sg := Rect2(8, 5, s.x - 16, t - 16)
	_box(ci, sg.grow(3), Color(ink[2], 0.30), 6)
	_box(ci, sg, Color.html("2a1a6e"), 4, ink[1], 2)
	for i in 14:
		ci.draw_colored_polygon([Vector2(sg.get_center().x, sg.end.y - 2), Vector2(sg.position.x + 2 + i * (sg.size.x - 4) / 14.0, sg.position.y + 2), Vector2(sg.position.x + 2 + (i + 0.5) * (sg.size.x - 4) / 14.0, sg.position.y + 2)], Color(Color.html("ff3ea5") if i % 2 == 0 else Color.html("6a4bff"), 0.50))
	var f := font("PressStart2P.ttf")
	var px := 24 if t > 50 else 16
	for o in [Vector2(3, 3), Vector2.ZERO]:
		_in(ci, f, sg.get_center().x + o.x, sg.position.y + o.y + 1, sg.size.y, "INK FIGHTER", px, Color.html("c01880") if o != Vector2.ZERO else Color.html("fff07a"), 1)
	for i in ceili((s.x - 16) / 18.0):
		var c := Color.html("fff3b0") if i % 2 == 0 else Color.html("8a6a20")
		ci.draw_circle(Vector2(16 + i * 18.0, t - 5), 3.0, c, true, -1.0, true)
		if i % 2 == 0:
			ci.draw_circle(Vector2(16 + i * 18.0, t - 5), 6.0, Color(c, 0.18), true, -1.0, true)


static func _cafe(ci: Control, s: Vector2, p: Rect2, pal: Dictionary, light: bool, title: String) -> void:
	var u := More.px()
	var ink: Array = pal["inks"]
	var wood := Color.html("a8703f") if light else Color.html("4a2f1f")
	var t := p.position.y
	var b := s.y - p.end.y
	_fill(ci, s, p, wood)
	More._tile(ci, "plank%s" % light, ["aaaaaaaaaaaaaaaaaaaaaaaa", "aaaabbbaaaaaaaaaaabbaaaa", "aaaaaaaaaaaabbbaaaaaaaaa", "aabbaaaaaaaaaaaaaaaabbba", "aaaaaaaabbaaaaaaaaaaaaaa", "cccccccccccccccccccccccc"], {"b": Color(0, 0, 0, 0.10), "c": Color(0, 0, 0, 0.28)}, Rect2(0, p.end.y, s.x, b))
	if t > 16:
		var h := floorf((t - u * 2.0) / u) * u
		More._tile(ci, "awb%s" % light, ["aaaaaabbbbbb"], {"a": ink[0], "b": ink[1]}, Rect2(0, 0, s.x, t))
		for i in 3:
			ci.draw_rect(Rect2(0, i * u, s.x, u), Color(0, 0, 0, 0.18 - 0.06 * i))
	_ring(ci, Rect2(p.position - Vector2(u, 0), p.size + Vector2(u * 2, u)), wood.darkened(0.5), u)
	if b > 34:
		ci.draw_rect(Rect2(0, p.end.y, s.x, u * 2), wood.lightened(0.22))
		var k := maxf(1.0, floorf((b - 10.0) / 13.0))
		var x := 26.0
		var pic := More.charm(pal if str(pal.get("charm", "")).trim_prefix("art/") in More.PIX else pal.merged({"charm": "art/cup"}, true), 13)
		for i in 3:
			if pic != null:
				ci.draw_texture_rect(pic, Rect2(x, s.y - 13.0 * k - 4.0, 13.0 * k, 13.0 * k), false)
			x += 13.0 * k + 8.0
		# The board with today's note
		var w := minf(330.0, s.x * 0.4)
		var bd := Rect2(s.x * 0.5 - w * 0.5, p.end.y + u * 4, w, b - u * 6)
		ci.draw_rect(bd, wood.darkened(0.45))
		ci.draw_rect(bd.grow(-u * 1.5), Color.html("2f3b35"))
		_in(ci, font("Galmuri11.ttf"), bd.get_center().x, bd.position.y, bd.size.y, "Today: %s" % title, UiIcons.whole_text(14) if not UiIcons.pixel_font.is_empty() else 12, Color.html("f4efe0"), 1, w - 24)
		# Plants
		for q in 3:
			var o := Vector2(s.x - 44.0 - q * 40.0, s.y - 4.0)
			var pot := ["....g....g...", "..g.gg..gg.g.", ".ggg.ggggggg.", "..gGgGgGgGg..", "...gGGGGgg...", "....gGGg.....", "..ppppppppp..", "..pPPPPPPPp..", "...pPPPPPp...", "...ppppppp..."]
			More._tile(ci, "pot", pot, {"g": Color.html("5fa052"), "G": Color.html("3f7a44"), "p": Color.html("b5533c"), "P": Color.html("d9704f")}, Rect2(o.x, o.y - 10.0 * u * 1.0, 13.0 * u, 10.0 * u))


static func _scales(ci: Control, s: Vector2, p: Rect2, pal: Dictionary, f: Font, title: String) -> void:
	var tab := Color(pal["tab_bg"], 1.0)
	var line := Color(pal["border"], 1.0)
	var acc := Color(pal["accent"], 1.0)
	var txt := Color(pal["text"], 1.0)
	_fill(ci, s, p, tab)
	ci.draw_rect(p.grow(1), line, false, 1.0)
	var fs := UiIcons.whole_text(9)
	for i in floori(p.size.x / 10.0):
		var x := p.position.x + i * 10.0
		var long := i % 10 == 0
		var h := 8.0 if long else (5.0 if i % 5 == 0 else 3.0)
		ci.draw_rect(Rect2(x, p.position.y - 2 - h, 1, h), Color(line, 0.9))
		ci.draw_rect(Rect2(x, p.end.y + 2, 1, h), Color(line, 0.9))
		if long and p.position.y > 18:
			_say(ci, f, Vector2(x + 3, p.position.y - 7), "%03d" % (i * 10), fs, Color(txt, 0.75))
	for i in floori(p.size.y / 10.0):
		var y := p.position.y + i * 10.0
		var long := i % 10 == 0
		var w := 9.0 if long else (6.0 if i % 5 == 0 else 3.0)
		ci.draw_rect(Rect2(p.position.x - 2 - w, y, w, 1), Color(line, 0.9))
		ci.draw_rect(Rect2(p.end.x + 2, y, w, 1), Color(line, 0.9))
		if long and p.position.x > 26:
			_say(ci, f, Vector2(2, y + 4), "%02d" % (90 - i), fs, Color(txt, 0.75))
			_say(ci, f, Vector2(p.end.x + 14, y + 4), "%02d" % (90 - i), fs, Color(txt, 0.75))
	# Pointers
	for y: float in [] if live_parts else [0.31, 0.62]:
		var q := Vector2(p.position.x - 2, p.position.y + p.size.y * y)
		ci.draw_colored_polygon([q, q + Vector2(-11, -6), q + Vector2(-11, 6)], acc)
	if not live_parts:
		var q := Vector2(p.position.x + p.size.x * 0.5, p.position.y - 2)
		ci.draw_colored_polygon([q, q + Vector2(-6, -10), q + Vector2(6, -10)], acc)
	if s.y - p.end.y > 20:
		var by := p.end.y + 12.0
		ci.draw_rect(Rect2(p.position.x, by, 8, 8), acc)
		_say(ci, f, Vector2(p.position.x + 14, by + 9), "%s  LEG %02d/%02d" % [title.to_upper(), info["at"], info["count"]], UiIcons.whole_text(11), txt, 0, p.size.x * 0.6)
		_say(ci, f, Vector2(p.end.x, by + 9), str(info["date"]).to_upper(), UiIcons.whole_text(11), Color(txt, 0.75), 2)


static func _window95(ci: Control, s: Vector2, p: Rect2, pal: Dictionary, light: bool, title: String) -> void:
	var desk := Color(pal["browser_bg"], 1.0)
	var gray := Color(pal["hud_bg"], 1.0)
	_fill(ci, s, p, desk)
	var w := Rect2(p.position - Vector2(4, 27), p.size + Vector2(8, 31))
	if p.position.y < 28:
		w = p.grow(3)
	ci.draw_rect(w, gray)
	for i in 2:
		var q := w.grow(-i)
		var hi := Color(1, 1, 1, 0.9 if light else 0.25) if i == 0 else gray.lightened(0.2)
		ci.draw_rect(Rect2(q.position, Vector2(q.size.x, 1)), hi)
		ci.draw_rect(Rect2(q.position, Vector2(1, q.size.y)), hi)
		ci.draw_rect(Rect2(q.position.x, q.end.y - 1, q.size.x, 1), Color.html("0a0a0a") if i == 0 else gray.darkened(0.45))
		ci.draw_rect(Rect2(q.end.x - 1, q.position.y, 1, q.size.y), Color.html("0a0a0a") if i == 0 else gray.darkened(0.45))
	if p.position.y < 28:
		return
	var bar := Rect2(w.position + Vector2(3, 3), Vector2(w.size.x - 6, 21))
	var n := 48
	for i in n:
		ci.draw_rect(Rect2(bar.position.x + i * bar.size.x / n, bar.position.y, bar.size.x / n + 1, bar.size.y), Color.html("000080").lerp(Color.html("1084d0"), i / float(n)) if light else Color.html("20205a").lerp(Color.html("4a6ac0"), i / float(n)))
	ci.draw_texture_rect(UiIcons.get_icon("file_text", 16), Rect2(bar.position + Vector2(4, 2), Vector2(16, 16)), false)
	_in(ci, font("Galmuri11Bold.ttf"), bar.position.x + 25, bar.position.y, bar.size.y, "%s - Notes" % title, 12, Color.WHITE, 0, bar.size.x * 0.6)
	ci.draw_rect(p.grow(1), gray.darkened(0.5), false, 1.0)


static func _console(ci: Control, s: Vector2, p: Rect2, light: bool) -> void:
	var shell := Color.html("d6d4cd") if light else Color.html("33333b")
	var dark := Color.html("1b1b20")
	var b := s.y - p.end.y
	_fill(ci, s, p, shell)
	_box(ci, p.grow_individual(minf(18.0, p.position.x), p.position.y * 0.6, minf(18.0, p.position.x), 10), dark, 8)
	if p.position.x > 20:
		for i in 7:
			for x: float in [4.0, s.x - 12.0]:
				ci.draw_rect(Rect2(x, 40 + i * 9.0, 8, 4), shell.darkened(0.25))
	if b < 36:
		return
	var y := p.end.y + 14.0
	var h := b - 18.0
	ci.draw_rect(Rect2(0, y, s.x, h), shell.darkened(0.06))
	ci.draw_rect(Rect2(0, y, s.x, 3), Color.html("c8232c"))
	ci.draw_rect(Rect2(0, y + 5, s.x, 1), Color.html("c8232c"))
	for i in 2:
		var q := Rect2(24 + i * 78, y + 13, 66, h - 20)
		_box(ci, Rect2(q.position + Vector2(0, 2), q.size), shell.darkened(0.45), 2)
		_box(ci, q, Color.html("8f8e88") if light else Color.html("55555f"), 2)
		hits.append([q.grow(3), ["save", "home"][i], ["Save", "Back to Content"][i]])
		_in(ci, font("Jersey10.ttf"), q.get_center().x, q.position.y, q.size.y, ["SAVE", "HOME"][i], 19, Color.html("c8232c") if light else Color.html("ff6a6a"), 1)
	_lamp(ci, Vector2(196, y + 6 + h * 0.5), Color.html("ff3b3b"), 3)
	_in(ci, font("Jersey10.ttf"), s.x - 28, y + 6, h - 8, "8-BIT NOTE SYSTEM", 28 if h > 30 else 19, Color.html("c8232c"), 2)
	for i in 2:
		_box(ci, Rect2(s.x * 0.5 - 60 + i * 64, y + 13, 56, h - 20), dark, 3, shell.darkened(0.4), 2)
		for k in 5:
			ci.draw_circle(Vector2(s.x * 0.5 - 50 + i * 64 + k * 9.0, y + 6 + h * 0.5), 1.8, shell.darkened(0.2), true, -1.0, true)


static func _forest(ci: Control, s: Vector2, p: Rect2, pal: Dictionary, light: bool) -> void:
	var u := More.px()
	var g := Color(pal["tab_bg"], 1.0)
	var b := s.y - p.end.y
	var t := p.position.y
	_fill(ci, s, p, g)
	var leaf := {"g": Color.html("5f9a4a") if light else Color.html("2f5a38"), "G": Color.html("437a3a") if light else Color.html("204428"), "l": Color.html("8cc063") if light else Color.html("4a8050")}
	var crown := ["gGgglGGgggGlgGGgggGg", "lgGGggGllgGggGGgGggl", "GggGglGgGGgglgGgggGG", "ggGlgGGggGgGGgGlgGgg", "GGgggGggGlggGgggGGgg", "gGgglgGGgggGggGgglgG"]
	More._tile(ci, "crown%s" % light, crown, leaf, Rect2(0, 0, s.x, t))
	# Trunks with ivy
	var bark := {"a": Color.html("8a5f3c") if light else Color.html("4a3424"), "b": Color.html("a3744a") if light else Color.html("5c4230"), "c": Color.html("6b4629") if light else Color.html("35251a"), "g": leaf["g"], "l": leaf["l"]}
	var trunk := ["caabaaaacabaaaacaabc", "caabagaacabaaaacaabc", "caabgglacabaaaacaabc", "caabagaacaabaaacaabc", "cabaaaaacaabgaacabac", "cabaaaacaabggglcabac", "caabaaacaabagaacabac", "caabaaaacabaaaacaabc"]
	for x: float in [0.0, p.end.x]:
		More._tile(ci, "trunk%s" % light, trunk, bark, Rect2(x, t, p.position.x, p.size.y))
	_ring(ci, p.grow(u), Color(bark["c"]).darkened(0.35), u)
	if b > 16:
		ci.draw_rect(Rect2(0, p.end.y + u, s.x, b), Color.html("9c7448") if light else Color.html("3b2a1c"))
		More._tile(ci, "soil%s" % light, ["..a.......b..a..", "........a.......", "...b.......a....", "a......a......b.", "................"], {"a": Color(0, 0, 0, 0.18), "b": Color(1, 1, 1, 0.14)}, Rect2(0, p.end.y + u * 6, s.x, b - u * 6))
		More._tile(ci, "grass%s" % light, ["..l...g....l..g.....l.g.", "g.l.g.gg.l.lg.g..g.gl.gg", "gGlggGggGlgGgGggGgGglgGg", "GgGGgGGgGGgGGgGgGGgGGgGG", "GG.GG.GGG.GGG.GG.GG.GGG.", ".G....G....G.....G...G.."], leaf, Rect2(0, p.end.y - u * 1, s.x, u * 6))
	if b > 34:
		var k := ["mushroom", "tree", "duck", "duckling", "duckling", "mushroom", "acorn", "tree", "mushroom", "duck", "tree", "acorn"]
		var big := roundf((b - 14.0) / 18.0) * 18.0 if b > 40 else 18.0
		for i in floori(s.x / 118.0):
			var tex := UiIcons.make_pixel_charm_icon(k[i % k.size()], big)
			if tex != null:
				ci.draw_texture_rect(tex, Rect2(roundf(30.0 + i * 118.0 + 20.0 * sin(i * 2.1)), s.y - big - 4.0, big, big), false)


# ---------------------------------------------------------------- Tab bar beside or below the page

## where: left, right or bottom. Themes with the tab bar on top draw it with ui_themes.gd.
static func paint_rail(ci: Control, pal: Dictionary, where: String) -> void:
	var s := ci.size
	var light := bool(pal.get("is_light", false))
	var line := Color(pal["border"], 1.0)
	var acc := Color(pal["accent"], 1.0)
	var txt := Color(pal["text"], 1.0)
	var u := More.px()
	var side := where in ["left", "right"]
	# The edge next to the page
	var e := Rect2(s.x - 1, 0, 1, s.y) if where == "left" else (Rect2(0, 0, 1, s.y) if where == "right" else Rect2(0, 0, s.x, 1))
	match str(pal.get("frame", "")):
		"reader":
			ci.draw_rect(Rect2(Vector2.ZERO, s), ground(pal))
			ci.draw_rect(e, Color(txt, 0.25))
		"shoji":
			for i in ceili(s.x / 11.0):
				ci.draw_rect(Rect2(i * 11.0, 0, 1, s.y), Color(line, 0.09))
				ci.draw_rect(Rect2(i * 11.0 + 5.0, 0, 5, s.y), Color(line, 0.045))
			# Bamboo
			var c := Color.html("7fa05c") if light else Color.html("3f5c3a")
			var x := s.x - 9.0 if where == "left" else 0.0
			ci.draw_rect(Rect2(x, 0, 9, s.y), c)
			ci.draw_rect(Rect2(x + 2, 0, 2, s.y), c.lightened(0.28))
			for i in ceili(s.y / 92.0):
				ci.draw_rect(Rect2(x - 1, 50 + i * 92.0, 11, 3), c.darkened(0.3))
				ci.draw_rect(Rect2(x - 1, 53 + i * 92.0, 11, 1), c.lightened(0.4))
		"slab":
			ci.draw_rect(Rect2(s.x - 4, 0, 4, s.y) if where == "left" else Rect2(0, 0, 4, s.y), line)
		"notebook":
			ci.draw_rect(Rect2(Vector2.ZERO, s), ground(pal))
			for i in ceili(s.y / 9.0):
				ci.draw_rect(Rect2(0, i * 9.0, s.x, 1), Color(0, 0, 0, 0.05))
		"sheet":
			ci.draw_rect(e, Color(line, 0.7))
			ci.draw_rect(Rect2(3, 4, s.x - 6, s.y - 7), Color(line, 0.45), false, 1.0)
		"shapes" when not side:
			ci.draw_rect(Rect2(0, 0, s.x, 3), line)
		"shapes":
			var ink: Array = pal["inks"]
			var h := minf(s.x, 260.0)
			_svg(ci, "rail%s" % _hx(ink[0]), Rect2(0, s.y - h, s.x, h), 100, 100 * h / s.x, "<circle cx=\"0\" cy=\"%.1f\" r=\"78\" fill=\"%s\"/><path d=\"M100 %.1fA62 62 0 0 0 38 %.1fH100z\" fill=\"%s\"/><circle cx=\"70\" cy=\"26\" r=\"13\" fill=\"%s\"/>" % [100.0 * h / s.x, _hx(ink[0]), 100.0 * h / s.x - 62.0, 100.0 * h / s.x, _hx(ink[1] if light else ink[2]), _hx(ink[3] if light else ink[3])])
			ci.draw_rect(Rect2(s.x - 3, 0, 3, s.y), line)
		"desert" when not side:
			ci.draw_rect(e, line)
		"desert":
			# A tall tower beside the page
			var a := _hx(line)
			var body := "<g stroke=\"%s\" stroke-width=\"1.200\" stroke-linejoin=\"round\" fill=\"%s\"><path d=\"M62 300V150l10-16 4-50 8-20 8 20 4 50 10 16V300z\"/><path d=\"M20 300v-84l8-12 8 12v84z\"/><ellipse cx=\"84\" cy=\"150\" rx=\"25\" ry=\"6\" fill=\"%s\"/><path d=\"M130 210l14-8 16 4 5 10-12 9-18-2z\" fill=\"%s\"/></g><g stroke=\"%s\" stroke-width=\".7\">" % [a, _hx(Color.html("e8b48a") if light else Color.html("6b4a86")), _hx(Color.html("d9775f")), _hx(Color.html("6fc0b4") if light else Color.html("58b8b0")), a]
			for i in 18:
				body += "<path d=\"M%.1f %.1fh%.1f\"/>" % [92.0, 162.0 + i * 7.6, 5.0 + 6.0 * absf(sin(i * 1.7))]
			body += "</g>"
			var h := s.x * 300.0 / 180.0
			_svg(ci, "tower%s" % light, Rect2(0, s.y - h, s.x, h), 180, 300, body, Color(1, 1, 1, 0.55))
			ci.draw_rect(e.grow_individual(1, 0, 0, 0), line)
		"meadow":
			ci.draw_rect(Rect2(Vector2.ZERO, s), Color.html("5aa877") if light else Color.html("26235a"))
			for i in ceili(s.x / 26.0):
				ci.draw_circle(Vector2(i * 26.0 + 13.0, 0), 13, Color.html("6fbf8b") if light else Color.html("35316e"), true, -1.0, true)
		"icing":
			ci.draw_rect(Rect2(Vector2.ZERO, s), Color.html("e9b27a") if light else Color.html("6b3f2c"))
			var w := s.y * 0.6
			for i in ceili(s.x / w) + 1:
				for k in 2:
					ci.draw_line(Vector2(i * w, s.y if k == 0 else 0.0), Vector2((i + 1) * w, 0.0 if k == 0 else s.y), Color(0, 0, 0, 0.13), 3.0, true)
			ci.draw_rect(Rect2(0, 0, s.x, 4), Color.html("ff8fc0") if light else Color.html("ff7ac0"))
		"status":
			for i in ceili(s.y):
				ci.draw_rect(Rect2(0, i, s.x, 1), Color(pal["tab_bg"], 1.0).lightened(0.5 * (1.0 - i / s.y) if light else 0.14 * (1.0 - i / s.y)))
			ci.draw_rect(e, line)
		"timeline":
			ci.draw_rect(e, Color(0, 0, 0, 0.6))
			for i in ceili(s.y / 3.0):
				ci.draw_rect(Rect2(0, i * 3.0, s.x, 1), Color(0, 0, 0, 0.04))
		"canopy":
			var steel := Color.html("c9d2d8") if light else Color.html("20253c")
			var n := 24
			for i in n:
				var k := i / float(n)
				ci.draw_rect(Rect2(0, 4 + k * (s.y - 4), s.x, (s.y - 4) / n + 1), steel.lightened(0.38 * pow(1.0 - k, 3.0)).darkened(0.30 * k))
			ci.draw_rect(Rect2(0, 3, s.x, 1.5), acc)
			ci.draw_rect(Rect2(0, 5, s.x, 1), Color(1, 1, 1, 0.5))
			for i in 3:
				ci.draw_colored_polygon([Vector2(s.x * 0.5 - 260 + i * 9, 5), Vector2(s.x * 0.5 - 254 + i * 9, 5), Vector2(s.x * 0.5 - 266 + i * 9, s.y), Vector2(s.x * 0.5 - 272 + i * 9, s.y)], Color(acc, 0.28))
		"signal":
			ci.draw_rect(Rect2(Vector2.ZERO, s), ground(pal))
			for i in ceili(s.x / 9.0):
				for k in 2:
					ci.draw_circle(Vector2(4.5 + i * 9.0, 4.0 + k * 6.0), 1.4, acc if (i + k) % 31 < 2 else Color(txt, 0.22 - 0.12 * k), true, -1.0, true)
		"deck":
			var g := ground(pal)
			ci.draw_rect(Rect2(0, 0, 3, s.y), g.darkened(0.35))
			ci.draw_rect(Rect2(3, 0, 1, s.y), g.lightened(0.3))
			for i in 12:
				_box(ci, Rect2(18, s.y - 120 + i * 9.0, s.x - 36, 4), g.darkened(0.40), 2)
			for q: Vector2 in [Vector2(s.x - 12, 12), Vector2(s.x - 12, s.y - 12)]:
				_screw(ci, q, g)
		"brackets":
			for i in ceili(s.y / 4.0):
				ci.draw_rect(Rect2(0, i * 4.0, s.x, 1), Color(acc, 0.05))
			var x := s.x - 2 if where == "left" else 0.0
			ci.draw_rect(Rect2(x, 0, 2, s.y), acc)
			ci.draw_rect(Rect2(x - 3, 0, 8, s.y), Color(acc, 0.18))
			ci.draw_rect(Rect2(x - 1, s.y * 0.4, 4, s.y * 0.2), Color.html("21d4f5"))
		"cabinet":
			ci.draw_rect(Rect2(Vector2.ZERO, s), Color.html("1a1240") if not light else Color.html("3a2a8a"))
			ci.draw_rect(Rect2(0, 0, s.x, u), Color.html("35e0ff"))
			ci.draw_rect(Rect2(0, u, s.x, u), Color.html("ff3ea5"))
			# Buttons of the desk
			for i in 3:
				var c := Vector2(34 + i * 30.0, s.y * 0.5 + 1)
				if s.x > 1500:
					ci.draw_circle(c, 10, [Color.html("ff3ea5"), Color.html("ffd23f"), Color.html("35e0ff")][i], true, -1.0, true)
		"blocks":
			var hud := Color(pal["hud_bg"], 1.0)
			var inks: Array = pal["inks"]
			var c := {"a": Color(inks[2]), "b": Color(inks[3]), "c": Color(inks[4]), "d": Color(inks[2]).darkened(0.25)}
			More._tile(ci, "dirt%s" % light, ["abaaacaabaaaaadb", "aaaabaaaacaabaaa", "caabaaadaaaaaaba", "aaaaacaaaabaaaaa", "abdaaaaabaaacaab", "aaaabaaaaaadaaaa", "aacaaabaaaaaabaa", "baaaaaaadabaaaac"], c, Rect2(Vector2.ZERO, s))
			More._tile(ci, "turfr%s" % light, More.TURF if light else More.LAVA, {"g": inks[0], "G": inks[1], "d": inks[2], "c": inks[3], "e": inks[4]}, Rect2(0, -u, s.x, u * 8))
			ci.draw_rect(Rect2(s.x - u, 0, u, s.y), Color(0, 0, 0, 0.5))
		"cafe":
			ci.draw_rect(Rect2(Vector2.ZERO, s), Color.html("33413a") if light else Color.html("212b26"))
			var wood := Color.html("a8703f") if light else Color.html("5a3a26")
			ci.draw_rect(Rect2(0, 0, s.x, s.y), wood, false, u * 6)
			ci.draw_rect(Rect2(u * 3, u * 3, s.x - u * 6, s.y - u * 6), wood.darkened(0.4), false, u)
		"scales":
			ci.draw_rect(e, line)
			for i in ceili(s.x / 24.0):
				ci.draw_rect(Rect2(i * 24.0, 0, 1, 5), Color(line, 0.6))
		"tube":
			for i in ceili(s.y / 3.0):
				ci.draw_rect(Rect2(0, i * 3.0, s.x, 1), Color(0, 0, 0, 0.05 if light else 0.22))
			ci.draw_rect(e, Color(line, 0.8))
		"window":
			var g := Color(pal["hud_bg"], 1.0)
			ci.draw_rect(Rect2(Vector2.ZERO, s), g)
			ci.draw_rect(Rect2(0, 1, s.x, 1), Color(1, 1, 1, 0.9 if light else 0.25))
		"forest":
			var bark := {"a": Color.html("9a6d45") if light else Color.html("38281c"), "b": Color.html("b0804f") if light else Color.html("453222"), "c": Color.html("7d5533") if light else Color.html("2a1d14")}
			More._tile(ci, "planks%s" % light, ["aaaabaaaaaaaaabaaaaaaaaa", "aabbbbaaaaaaabbbaaaaaaaa", "aaaaaaaaabbaaaaaaaabbaaa", "aaaaaaaaaaaaaaaaaaaaaaaa", "abbaaaaaaaaaaaaabbbbaaaa", "aaaaaaaabbbaaaaaaaaaaaaa", "aaaaaaaaaaaaaabaaaaaaaaa", "aaabbaaaaaaaaaaaaaaaabba", "aaaaaaaaaaabbaaaaaaaaaaa", "cccccccccccccccccccccccc"], bark, Rect2(Vector2.ZERO, s))
			ci.draw_rect(Rect2(s.x - u, 0, u, s.y), Color(0, 0, 0, 0.5))
		_:
			if side or where == "bottom":
				ci.draw_rect(e, Color(line, 0.5))


## The color behind the tabs where it is not the usual one, for text on it.
static func rail_ink(pal: Dictionary) -> Color:
	match str(pal.get("frame", "")):
		"meadow", "cabinet", "cafe", "notebook": return Color.WHITE
	return Color(pal["text"], 1.0)


## A box made for tabs on top, turned to where they are.
static func turn(sb: StyleBoxFlat, where: String) -> void:
	if where == "" or where == "top":
		return
	var c := [sb.corner_radius_top_left, sb.corner_radius_top_right, sb.corner_radius_bottom_right, sb.corner_radius_bottom_left]
	var w := [sb.border_width_left, sb.border_width_top, sb.border_width_right, sb.border_width_bottom]
	var x := [sb.expand_margin_left, sb.expand_margin_top, sb.expand_margin_right, sb.expand_margin_bottom]
	match where:
		"bottom":
			c = [c[3], c[2], c[1], c[0]]
			w = [w[0], w[3], w[2], w[1]]
			x = [x[0], x[3], x[2], x[1]]
		"left":
			# What was below faces the page on the right.
			c = [c[1], c[2], c[3], c[0]]
			w = [w[1], w[2], w[3], w[0]]
			x = [x[1], x[2], x[3], x[0]]
		"right":
			c = [c[3], c[0], c[1], c[2]]
			w = [w[3], w[0], w[1], w[2]]
			x = [x[3], x[0], x[1], x[2]]
	sb.corner_radius_top_left = c[0]
	sb.corner_radius_top_right = c[1]
	sb.corner_radius_bottom_right = c[2]
	sb.corner_radius_bottom_left = c[3]
	sb.border_width_left = w[0]
	sb.border_width_top = w[1]
	sb.border_width_right = w[2]
	sb.border_width_bottom = w[3]
	sb.expand_margin_left = x[0]
	sb.expand_margin_top = x[1]
	sb.expand_margin_right = x[2]
	sb.expand_margin_bottom = x[3]

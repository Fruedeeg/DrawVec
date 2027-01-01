extends RefCounted
## What a theme lays over the page: the four shades of a small screen, scan lines, newsprint and so on.
## Only the picture on the screen changes. Notes, exports and the color picker keep the real colors.

const KINDS := ["lcd", "phosphor", "duo", "fiber", "coffee", "crt", "neon", "sprite", "matrix", "eink", "dusk", "aurora", "frost", "ligne", "riso", "tape", 
	"synthwave", "woodblock", "xerox", "rain_glass",
	"tempera"]
const NAMES := {"lcd": "LCD", "phosphor": "Phosphor Screen", "duo": "Blueprint", "fiber": "Paper Fibers", "coffee": "Cream Paper", "crt": "Arcade Monitor",
	"neon": "Neon", "sprite": "Pixel Art", "matrix": "Dot Matrix", "eink": "E-Ink", "dusk": "Sunset Light", "aurora": "Aurora", "frost": "Frost", "ligne": "Drawing Paper", "riso": "Print Grain", "tape": "Warm White", "synthwave": "Evening Glow", "woodblock": "Washi Paper", "xerox": "Photocopy", "rain_glass": "Rainy Window",
	"tempera": "Chalk Ground"}

const HEAD := """shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D scr : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 area = vec2(1000.0, 700.0);
uniform vec2 one = vec2(0.001);
uniform float much = 1.0;
uniform float flip = 0.0;
uniform float inv = 0.0;
uniform float now = 0.0;
uniform vec3 c0; uniform vec3 c1; uniform vec3 c2; uniform vec3 c3;
float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float bayer(vec2 p) { ivec2 q = ivec2(mod(p, 4.0)); int v = (q.x ^ q.y) & 1; int w = ((q.x ^ q.y) >> 1) & 1;
	return (float(v * 8 + (q.y & 1) * 4 + w * 2 + ((q.y >> 1) & 1)) + 0.5) / 16.0; }
vec3 cellmean(vec2 uv, vec2 p, float s, vec2 o) { vec2 m = (floor(p / s) + 0.5) * s - p; float q = s * 0.25;
	return 0.25 * (texture(scr, uv + (m + vec2(-q, -q)) * o).rgb + texture(scr, uv + (m + vec2(q, -q)) * o).rgb + texture(scr, uv + (m + vec2(-q, q)) * o).rgb + texture(scr, uv + (m + vec2(q, q)) * o).rgb); }
float sat(vec3 c) { float a = max(c.r, max(c.g, c.b)); return a - min(c.r, min(c.g, c.b)); }
float edge(vec2 u, vec2 s) { vec2 d = min(u, 1.0 - u) * s; return min(d.x, d.y); }
"""

const BODY := {
	"lcd": """float s = 2.0; vec3 m = cellmean(SCREEN_UV, p, s, one); float l = lum(m);
	float dark = 1.0 - lum(cellmean(SCREEN_UV - vec2(2.0) * one, p, s, one));
	l -= dark * 0.10 * (1.0 - flip);
	l = mix(l, 1.0 - l, inv); float v = clamp(floor(l * 3.0 + 0.5 + (bayer(floor(p / s)) - 0.5) * 0.85), 0.0, 3.0);
	o = v < 0.5 ? c0 : (v < 1.5 ? c1 : (v < 2.5 ? c2 : c3));
	vec2 g = fract(p / s); o = mix(o, c3 * 1.06, (step(0.72, g.x) + step(0.72, g.y)) * 0.10);
	o *= 1.0 - 0.10 * smoothstep(0.35, 0.8, length(u - 0.5)) * 0.4;""",
	"phosphor": """float l = lum(c); float v = mix(l, 1.0 - l, flip); float b = 0.0;
	for (int i = 0; i < 8; i++) { float a = float(i) * 0.7854; float k = lum(texture(scr, SCREEN_UV + vec2(cos(a), sin(a)) * 3.0 * one).rgb); b += mix(k, 1.0 - k, flip); }
	v = clamp(v * 1.12, 0.0, 1.0); o = mix(c0, c1, v) + c1 * b * 0.02;
	o *= 0.955 + 0.045 * sin(p.y * 2.0944); o *= 1.0 - 0.20 * pow(length((u - 0.5) * vec2(1.05, 1.15)) * 1.25, 3.0);""",
	"duo": """float l = lum(c); float v = mix(l, 1.0 - l, flip); o = mix(c0, c1, v);
	float k = smoothstep(0.18, 0.55, sat(c)); vec3 h = c / max(0.05, max(c.r, max(c.g, c.b))); o = mix(o, mix(c0, mix(h, vec3(1.0), flip * 0.35), 0.86), k * 0.8);
	o += (noise(p * 0.9) - 0.5) * 0.020 + (noise(p * 0.013) + noise(p * 0.037 + 7.0) - 1.0) * 0.012;""",
	"fiber": """float f = noise(p * vec2(0.55, 0.045)) * 0.5 + noise(p.yx * vec2(0.55, 0.045) + 40.0) * 0.5; float g = noise(p * 1.1);
	float lon = smoothstep(0.93, 0.97, noise(vec2(p.x * 0.012 + p.y * 0.19, p.y * 0.016 - p.x * 0.03) * 3.0));
	o = c * mix(vec3(1.0), c1, 1.0 - flip * 0.6); o *= 1.0 - 0.034 * f - 0.028 * (g - 0.5); o = mix(o, c0, lon * 0.16);
	o *= 1.0 - 0.05 * (1.0 - smoothstep(0.0, 90.0, edge(u, area)));""",
	"coffee": """o = c * mix(vec3(1.0), c1, 1.0 - flip * 0.6); o -= 0.016 * (noise(p * 0.8) - 0.5); o -= 0.010 * (noise(p * vec2(0.03, 0.4)) - 0.5);
	o *= 1.0 - 0.035 * (1.0 - smoothstep(0.0, 120.0, edge(u, area)));""",
	"crt": """float x = mod(floor(p.x), 3.0); vec3 m = x < 0.5 ? vec3(1.04, 0.98, 0.98) : (x < 1.5 ? vec3(0.98, 1.04, 0.98) : vec3(0.98, 0.98, 1.04));
	o = c * m * (0.98 + 0.02 * sin(p.y * 2.0944)); o *= 1.0 - 0.10 * pow(length((u - 0.5) * vec2(1.1, 1.2)) * 1.22, 4.0);""",
	"neon": """float e = edge(u, area); float g = exp(-e / 16.0) * 0.32 + exp(-e / 70.0) * 0.07; vec3 t = mix(c0, c1, smoothstep(0.2, 0.8, u.x + (u.y - 0.5) * 0.5));
	o = mix(c, t, g * 0.5); o *= 0.99 + 0.01 * sin(p.y * 1.5708);""",
	"sprite": """float s = 2.0; vec3 m = cellmean(SCREEN_UV, p, s, one); m += (bayer(floor(p / s)) - 0.5) * 0.11 * smoothstep(0.02, 0.12, 1.0 - max(m.r, max(m.g, m.b)) + sat(m));
	float best = 9.0; o = m; for (int i = 0; i < 16; i++) { vec3 d = (m - SPR[i]) * vec3(0.9, 1.1, 0.8); float e = dot(d, d); if (e < best) { best = e; o = SPR[i]; } }
	vec2 h = step(vec2(0.5), fract(p / 32.0)); o *= 1.0 - 0.022 * abs(h.x - h.y);""",
	"matrix": """float s = 3.0; vec3 m = mix(c, cellmean(SCREEN_UV, p, s, one), 0.45); float d = length(fract(p / s) - 0.5); float k = smoothstep(0.62, 0.36, d);
	float l = lum(c); vec3 g = mix(vec3(l), m, smoothstep(0.25, 0.5, sat(c))); o = mix(mix(g, vec3(1.0 - flip), 0.0), g, k); o = mix(o * mix(vec3(0.90), vec3(0.62), 1.0 - step(0.5, l)), o, k);""",
	"eink": """float l = lum(c); float v = l * 11.0; float n = hash(floor(p * 1.0)); v = floor(v + mix(0.5, n, 0.55)) / 11.0; vec3 g = mix(c0, c1, clamp(v, 0.0, 1.0));
	g -= (noise(p * 0.8) - 0.5) * 0.030 + (noise(p * 0.18) - 0.5) * 0.018; o = mix(g, g * mix(vec3(1.0), c / max(0.2, l), 0.16), smoothstep(0.2, 0.5, sat(c)));""",
	"dusk": """float l = lum(c); vec3 sky = mix(mix(c0, c1, smoothstep(0.0, 0.7, u.y)), c2, smoothstep(0.7, 1.15, u.y));
	vec3 mul = c * mix(vec3(1.0), sky, 0.09); vec3 scn = 1.0 - (1.0 - c) * (1.0 - sky * 0.07); o = mix(mul, scn, flip < 0.5 && l < 0.3 ? 1.0 : 1.0 - smoothstep(0.2, 0.7, l));
	o -= (hash(p) - 0.5) * 0.012;""",
	"aurora": """float e = edge(u, area); float n = noise(vec2(p.x * 0.005, p.y * 0.004)); vec3 t = mix(c0, c1, smoothstep(0.1, 0.9, u.x + (n - 0.5) * 0.5)); t = mix(t, c2, smoothstep(0.45, 1.0, u.y + (n - 0.5) * 0.4));
	float g = exp(-e / (12.0 + 16.0 * n)); float l = lum(c); o = mix(c * mix(vec3(1.0), t, g * 0.24), 1.0 - (1.0 - c) * (1.0 - t * g * 0.35), 1.0 - smoothstep(0.25, 0.65, l));""",
	"frost": """float e = edge(u, area); vec2 q = p / 26.0; vec2 i = floor(q); vec2 f = fract(q); float a = 9.0; float b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec2 g = vec2(float(x), float(y)); vec2 h = vec2(hash(i + g), hash(i + g + 31.0)); float d = length(g + h - f); if (d < a) { b = a; a = d; } else if (d < b) { b = d; } }
	vec2 cn = min(u, 1.0 - u) * area; float k = exp(-(cn.x + cn.y) / 70.0) * 0.9 + exp(-e / 9.0) * 0.35; k *= 0.55 + 0.9 * noise(p * 0.03); float ln = smoothstep(0.10, 0.0, b - a); float sp = smoothstep(0.72, 1.0, noise(p * vec2(0.7, 0.12)) * noise(p * vec2(0.12, 0.7)) * 1.9);
	o = mix(c, c0, clamp(k * (0.30 + 0.35 * ln + 0.22 * sp), 0.0, 0.6));""",
	"ligne": """float l = lum(c); vec3 k = mix(vec3(l), c, 0.94); o = mix(k, k * c1, 1.0 - flip * 0.75); o -= (noise(p * 1.2) - 0.5) * 0.018; o -= (noise(p * 0.02) - 0.5) * 0.012;""",
	"riso": """float g = hash(floor(p * 1.2)); float ink = mix(1.0 - lum(c), lum(c), flip); o = c * mix(vec3(1.0), c1, 1.0 - flip); o = mix(o, mix(c1, c0, flip), step(0.93, g) * smoothstep(0.2, 0.6, ink) * 0.30); o -= 0.016 * (g - 0.5);""",
	"tape": """o = c * mix(vec3(1.0), c1, 1.0 - flip * 0.6); o -= (noise(p * vec2(0.9, 0.9)) - 0.5) * 0.012; o *= 1.0 - 0.03 * (1.0 - smoothstep(0.0, 140.0, edge(u, area)));""",
	"synthwave": """float e = edge(u, area); vec3 t = mix(c0, c1, u.y); o = mix(c, t, exp(-e / 14.0) * 0.16 + exp(-e / 80.0) * 0.05); o *= 0.99 + 0.01 * sin(p.y * 1.9);""",
	"woodblock": """float f = noise(vec2(p.x * 0.04, p.y * 0.5 + noise(p * 0.02) * 1.6)); float fib = smoothstep(0.90, 0.97, noise(vec2(p.x * 0.05 + p.y * 0.02, p.y * 0.30)));
	o = c * mix(vec3(1.0), c1, 1.0 - 0.7 * flip); o *= 1.0 - 0.014 * f; o -= fib * 0.018; o -= (hash(floor(p * 1.3)) - 0.5) * 0.010;""",
	"xerox": """float g = hash(floor(p * 1.1)); o = c * mix(vec3(1.0), c1, (1.0 - flip) * 0.6); float ink = 1.0 - smoothstep(0.16, 0.84, lum(c)); o = mix(o, c1, step(0.95, g) * mix(ink, 1.0 - ink, flip) * 0.22); o -= (g - 0.5) * 0.016;""",
	"rain_glass": """float t = now * 0.12; float e = edge(u, area); float vig = 1.0 - smoothstep(0.0, 110.0, e);
	vec2 drop = vec2(p.x * 0.04, p.y * 0.024 - t * 3.0); vec2 di = floor(drop); vec2 df = fract(drop);
	float pick = step(0.86, hash(di)); float dy = fract(hash(di + 3.0) + t * (0.6 + hash(di + 7.0)));
	vec2 q = df - vec2(0.5, dy); float bead = pick * smoothstep(0.13, 0.04, length(q * vec2(1.4, 1.0)));
	o = mix(c, texture(scr, SCREEN_UV + q * 0.008 * bead).rgb, bead * vig); o = mix(o, mix(c0, c1, u.y), vig * 0.07); o += c1 * bead * vig * 0.06;""",
	"tempera": """float e = edge(u, area); float vig = 1.0 - smoothstep(0.0, 110.0, e); o = c * mix(vec3(1.0), c1, 0.55 * (1.0 - flip)); o *= 1.0 - 0.02 * noise(p * 0.45) * vig; o -= (hash(p * 0.9) - 0.5) * 0.012;"""}
## The colors of an effect: dark first. For the light and the dark half of the theme.
const INKS := {
	"lcd": ["1f3a26 46693f 86a05c c3cf95", "0a2a30 135e63 2fa596 8ff0dc"],
	"phosphor": ["dff3e4 0b5a2a", "03140a 5bff96"], "duo": ["15407c f4f8ff", "0f3a78 f2f7ff"],
	"fiber": ["7f9a5c fffcf4", "9fb58a fbf8ee"], "coffee": ["7a4a26 fffbf4", "6a3c1e fdf6ea"], "crt": ["000000 ff4fb0", "000000 38dcff"], "neon": ["ff3d9a 21c8e8", "ff2d8f 19e3ff"], "sprite": ["", ""], "matrix": ["", ""],
	"eink": ["2b2b2a e4e3de", "1b1b1b d8d6cf"], "dusk": ["8fb7d9 ffb072 e86f56", "233a78 ff8a4c 5b2a66"], "aurora": ["59d8c4 8f7cff ff8ad1", "2bf0b0 7a5cff ff5fc4"], "frost": ["9cc4e6", "cfeaff"],
	"ligne": ["5a4a5e fffaf2", "3f3056 fcf6ec"], "riso": ["15161a fffcf6", "1b1c22 fdf9f1"], "tape": ["000000 fffcf6", "000000 fcf8f0"],
	"synthwave": ["ff2f9a 2be8ff", "ff2a9d 18f0ff"], "woodblock": ["b84a32 fffaf0", "28466a faf4e8"], "xerox": ["18181b f8f7f3", "08080a f2f0ea"], "rain_glass": ["486280 9cc8f0", "142034 629cd8"],
	"tempera": ["5894d8 fbf5ea e8926a", "4a7ab8 f5eee2 e89a6e"]}
const SPR := "1a1c2c 5d275d b13e53 ef7d57 ffcd75 a7f070 38b764 257179 29366f 3b5dc9 41a6f6 73eff7 f4f4f4 94b0c2 566c86 333c57"

static var _shaders := {}
## Set while the color picker looks at the page: it should see the real colors.
static var paused := false
static var on_pause := Callable()


static func pause(on: bool) -> void:
	if on != paused:
		paused = on
		if on_pause.is_valid():
			on_pause.call()


static func _shader(kind: String) -> Shader:
	if not _shaders.has(kind):
		var s := Shader.new()
		var extra := ""
		if kind == "sprite":
			var l := Array(SPR.split(" ")).map(func(h: String) -> String:
				var c := Color.html(h)
				return "vec3(%.4f, %.4f, %.4f)" % [c.r, c.g, c.b])
			extra = "const vec3 SPR[16] = vec3[16](%s);\n" % ", ".join(l)
		s.code = HEAD + extra + "void fragment() {\n\tvec2 u = UV; vec2 p = UV * area; vec3 c = texture(scr, SCREEN_UV).rgb; vec3 o = c;\n\t" + str(BODY[kind]) + "\n\tCOLOR = vec4(mix(c, clamp(o, 0.0, 1.0), much), 1.0);\n}\n"
		_shaders[kind] = s
	return _shaders[kind]


## Sets up what is laid over the page. dark: the page itself is dark.
static func set_up(rect: ColorRect, kind: String, light: bool, dark: bool, much: float, animate := true) -> void:
	if not BODY.has(kind) or much <= 0.0:
		rect.visible = false
		rect.material = null
		return
	var m := rect.material as ShaderMaterial
	if m == null:
		m = ShaderMaterial.new()
		rect.material = m
	m.shader = _shader(kind)
	var cols := str((INKS[kind] as Array)[0 if light else 1]).split(" ", false)
	for i in cols.size():
		var c := Color.html(cols[i])
		m.set_shader_parameter("c%d" % i, Vector3(c.r, c.g, c.b))
	# Screens that glow and blueprints show ink bright on dark, whatever the page is like.
	var glows := kind in ["phosphor", "duo"]
	m.set_shader_parameter("flip", (0.0 if light == not dark else 1.0) if glows else (1.0 if dark else 0.0))
	if glows and light:
		# Color 0 is the paper here for the phosphor, the ink for the blueprint.
		m.set_shader_parameter("flip", (0.0 if dark else 1.0) if kind == "phosphor" else (1.0 if dark else 0.0))
	m.set_shader_parameter("inv", 1.0 if kind == "lcd" and not light and not dark else 0.0)
	m.set_shader_parameter("now", load("res://theme_stage.gd").sky_now if animate else 0.0)
	m.set_meta("moves", animate and str(BODY[kind]).contains("now"))
	m.set_shader_parameter("much", clampf(much, 0.0, 1.0))
	rect.visible = true
	fit(rect)


static func fit(rect: ColorRect) -> void:
	var m := rect.material as ShaderMaterial
	if m == null or not rect.is_inside_tree():
		return
	m.set_shader_parameter("area", rect.size)
	m.set_shader_parameter("one", Vector2.ONE / rect.get_viewport_rect().size.max(Vector2.ONE))


## What paper and ink look like under an effect, for the small pictures of the themes.
static func paper(kind: String, light: bool) -> Color:
	match kind:
		"lcd": return Color.html("c3cf95") if light else Color.html("135e63")
		"phosphor": return Color.html("cfe6d5") if light else Color.html("03140a")
		"duo": return Color.html("f4f8ff") if light else Color.html("0f3a78")
		"eink": return Color.html("dedcd6")
		"ligne": return Color.html("fbf1de")
		"tape": return Color.html("f8f4ea")
		"dusk": return Color.html("f7efe8")
		"coffee", "riso", "fiber": return Color.html("fbf1dc")
		"woodblock": return Color.html("f8f0de")
		"xerox": return Color.html("f4f3ee")
		"tempera": return Color.html("f8f2e8")
	return Color.html("faf7f0")


static func ink(kind: String, light: bool) -> Color:
	if not light:
		match kind:
			"lcd": return Color.html("8ff0dc")
			"phosphor": return Color.html("5bff96")
			"duo": return Color.html("f2f7ff")
	return {"lcd": Color.html("1f3a26"), "phosphor": Color.html("0b5a2a"), "duo": Color.html("15407c")}.get(kind, Color.html("2a3a6a"))


## A color as it looks on the page below an effect. x and y pick a dot, for effects that mix by dots.
static func seen(kind: String, c: Color, light: bool, dark: bool, x := 1, y := 1) -> Color:
	var l := c.get_luminance() * 0.35 + (c.r * 0.299 + c.g * 0.587 + c.b * 0.114) * 0.65
	var sat := maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
	var inks := Array(str((INKS.get(kind, ["", ""]) as Array)[0 if light else 1]).split(" ", false)).map(func(h: String) -> Color: return Color.html(h))
	match kind:
		"lcd":
			if not light and not dark:
				l = 1.0 - l
			const B := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
			return inks[clampi(floori(l * 3.0 + 0.5 + ((B[(y % 4) * 4 + x % 4] + 0.5) / 16.0 - 0.5) * 0.85), 0, 3)]
		"phosphor":
			return (inks[0] as Color).lerp(inks[1], clampf((l if dark else 1.0 - l) * 1.12, 0.0, 1.0)) if light else (inks[0] as Color).lerp(inks[1], clampf((l if dark else 1.0 - l) * 1.12, 0.0, 1.0))
		"duo":
			var v := (1.0 - l if dark else l) if light else (l if dark else 1.0 - l)
			var o: Color = (inks[0] as Color).lerp(inks[1], v)
			var hi := c / maxf(0.05, maxf(c.r, maxf(c.g, c.b)))
			hi.a = 1.0
			return o.lerp((inks[0] as Color).lerp(hi if light else hi.lerp(Color.WHITE, 0.35), 0.86), smoothstep(0.18, 0.55, sat) * 0.8)
		"eink":
			var g: Color = (inks[0] as Color).lerp(inks[1], l)
			return g.lerp(g * (c / maxf(0.2, l)).clamp(Color(0, 0, 0, 1), Color(1.6, 1.6, 1.6, 1)), 0.16 * smoothstep(0.2, 0.5, sat)).clamp()
		"sprite":
			var best := 9.0
			var out := c
			for h in SPR.split(" "):
				var q := Color.html(h)
				var d := Vector3((c.r - q.r) * 0.9, (c.g - q.g) * 1.1, (c.b - q.b) * 0.8).length_squared()
				if d < best:
					best = d
					out = q
			return out
		"ligne":
			return Color(l, l, l).lerp(c, 0.94) * inks[1]
		"tape", "fiber", "coffee", "riso", "woodblock":
			return c * (inks[1] as Color)
	return c

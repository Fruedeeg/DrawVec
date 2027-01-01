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
	"midnight": {"sky": "midnight_stars", "frame": "slate", "room": [10, 8, 10, 10], "round": 14, "knob": "ring"},
	"eink": {"tabs": "bottom", "frame": "reader", "room": [20, 18, 20, 34], "round": 5, "fx": "eink", "knob": "rule"},
	"nord": {"sky": "nord_snow", "fx": "frost", "knob": "crystal", "frame": "ice", "room": [10, 8, 10, 10], "round": 12},
	"aurora": {"sky": "aurora", "frame": "sky", "room": [14, 8, 14, 14], "round": 20, "fx": "aurora", "knob": "glow"},
	"matcha": {"tabs": "left", "frame": "shoji", "room": [12, 24, 12, 12], "fx": "fiber", "knob": "bamboo"},
	"brutalist": {"tabs": "left", "frame": "slab", "room": [0, 0, 0, 38], "fx": "xerox", "knob": "block"},
	"blueprint": {"tabs": "bottom", "frame": "sheet", "room": [22, 22, 22, 22], "fx": "duo", "knob": "measure"},
	"poster": {"frame": "shapes", "room": [14, 14, 14, 40], "fx": "riso", "knob": "rule"},
	"moebius": {"frame": "desert", "room": [14, 12, 14, 72], "round": 10, "fx": "ligne", "knob": "ring"},
	"office": {"tabs": "bottom", "frame": "status", "room": [5, 26, 5, 24], "knob": "track", "dock": "top"},
	"future": {"sky": "dusk", "frame": "canopy", "room": [14, 12, 14, 84], "round": 20, "fx": "dusk", "knob": "glow"},
	"matrix": {"tabs": "bottom", "frame": "signal", "room": [12, 34, 12, 12], "round": 16, "fx": "matrix", "knob": "dots"},
	"cassette": {"frame": "deck", "room": [20, 16, 20, 48], "round": 12, "fx": "tape", "knob": "fader"},
	"cyberpunk": {"tabs": "left", "sky": "cyber_rain", "frame": "brackets", "room": [14, 12, 12, 24], "round": 14, "cut": true, "fx": "neon", "knob": "laser"},
	"sprite": {"frame": "editor", "room": [44, 0, 0, 40], "fx": "sprite", "knob": "pixels"},
	"pocket": {"frame": "handheld", "room": [26, 26, 26, 30], "round": 4, "fx": "lcd", "knob": "segments"},
	"arcade": {"tabs": "bottom", "sky": "outrun_grid", "frame": "cabinet", "room": [22, 30, 22, 16], "round": 10, "fx": "crt", "knob": "meter"},
	"blocks": {"tabs": "left", "frame": "blocks", "room": [16, 16, 16, 16], "knob": "xp", "dock": "bottom"},
	"cafe": {"tabs": "left", "frame": "cafe", "room": [10, 28, 10, 36], "fx": "coffee", "knob": "coffee"},
	"deck": {"tabs": "bottom", "frame": "scales", "room": [30, 22, 30, 24], "knob": "tape"},
	"terminal": {"tabs": "left", "frame": "tube", "room": [20, 16, 20, 32], "round": 18, "fx": "phosphor", "knob": "text"},
	"desktop": {"tabs": "bottom", "frame": "window", "room": [12, 36, 12, 12], "knob": "track95", "dock": "top"},
	"retro_8bitdo": {"frame": "console", "room": [16, 12, 16, 40], "round": 8, "fx": "crt", "knob": "meter"},
	"pixel_cute": {"tabs": "left", "frame": "forest", "room": [18, 20, 18, 40], "round": 6, "knob": "vine"},
	"outrun": {"sky": "outrun_grid", "frame": "outrun", "room": [14, 14, 14, 40], "round": 14, "cut": true, "fx": "synthwave", "knob": "synth"},
	"ukiyoe": {"sky": "ukiyoe_wave", "frame": "ukiyoe", "room": [16, 14, 16, 68], "round": 2, "fx": "woodblock", "knob": "rule"},
	"hilma": {"sky": "sacred_geometry", "frame": "hilma", "room": [16, 14, 16, 22], "round": 20, "fx": "tempera", "knob": "vesica"},
}

const ANIMATED_FRAMES := []

const SKY := {
	"aurora": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float now = 0.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { v = VERTEX + from; }
void fragment() { float t0 = now * 0.25; vec2 u = v / all; vec3 c = mix(vec3(0.020, 0.030, 0.095), vec3(0.075, 0.060, 0.190), u.y); vec3 s = vec3(0.0);
	for (int i = 0; i < 4; i++) { float k = float(i); float w = 0.20 + 0.19 * k + 0.13 * sin(u.x * (3.1 + k) + k * 1.7 + t0) + 0.05 * sin(u.x * 11.0 + k * 4.0 - t0 * 1.4); float d = u.y - w;
		float ray = 0.45 + 0.55 * n(vec2(u.x * (46.0 + 9.0 * k) + t0 * 1.5, k * 7.0)); float a = d < 0.0 ? exp(d * (7.0 - k)) * ray : exp(-d * 42.0);
		vec3 t = mix(vec3(0.10, 0.98, 0.62), vec3(0.45, 0.30, 1.0), clamp(-d * 3.2 + k * 0.10, 0.0, 1.0)); t = mix(t, vec3(1.0, 0.32, 0.72), clamp(-d * 2.4 - 0.45, 0.0, 1.0)); s += t * a * (0.62 - 0.09 * k); }
	float st = step(0.9975, h(floor(v / 2.0))) * (0.65 + 0.35 * sin(t0 * 6.0 + h(floor(v / 2.0)) * 30.0)); vec3 day = mix(vec3(0.80, 0.86, 1.0), vec3(0.95, 0.90, 1.0), u.y); day = mix(day, vec3(0.62, 0.96, 0.88), clamp(s.g * 0.55, 0.0, 0.75)); day = mix(day, vec3(0.78, 0.66, 1.0), clamp(s.b * 0.35, 0.0, 0.7));
	COLOR = vec4(mix(c + s * 0.42 + st * 0.5 * (1.0 - u.y), mix(day, vec3(0.88, 0.90, 0.98), 0.45), light), 1.0); }""",
	"dusk": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float now = 0.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(float p) { return fract(sin(p * 127.1) * 43758.5453); }
void vertex() { v = VERTEX + from; }
vec3 scene(float x, float y, float t) {
	vec3 top = mix(vec3(0.070, 0.105, 0.150), vec3(0.66, 0.78, 0.83), light); vec3 mid = mix(vec3(0.26, 0.23, 0.32), vec3(0.95, 0.88, 0.80), light); vec3 low = mix(vec3(0.94, 0.52, 0.32), vec3(1.0, 0.80, 0.62), light);
	vec3 c = mix(low, mid, smoothstep(0.0, 34.0, y)); c = mix(c, top, smoothstep(22.0, 74.0, y));
	float d = (x - all.x * 0.74) / all.x; c += mix(vec3(0.95, 0.55, 0.28), vec3(0.5, 0.34, 0.2), light) * exp(-d * d * 28.0) * exp(-max(y, 0.0) / 24.0) * 0.45;
	for (int i = 0; i < 3; i++) { float k = float(i); float w = 74.0 - 12.0 * k; float q = x / w + k * 7.31; float id = floor(q); float r = h(id + k * 31.0); float f = (fract(q) - 0.5) * w + (h(id * 1.7 + k) - 0.5) * w * 0.3;
		float tall = mix(8.0, 56.0, r * r * r) * (1.0 - 0.13 * k); float hw = w * (0.10 + 0.16 * h(id + 5.0 + k)); float a = abs(f) / hw; float g = clamp(f / hw * (h(id + 3.0) > 0.5 ? 0.5 : -0.5) + 0.5, 0.0, 1.0); float edge = tall * pow(1.0 - g * g * g, 0.55) * step(a, 1.0); float low2 = mix(3.0, 13.0, h(floor(q * 2.0) + 60.0 + k)); edge = max(edge, low2 * (0.7 + 0.2 * k));
		vec3 m = mix(mix(low, mid, 0.6), mix(vec3(0.060, 0.085, 0.130), vec3(0.30, 0.40, 0.48), light), 0.26 + 0.27 * k); m += low * 0.20 * smoothstep(-hw, hw, f * sign(all.x * 0.74 - x)) * step(a, 1.0);
		m = mix(m, mix(low, mid, 0.5), 0.45 * exp(-y / 11.0)); m += vec3(1.0, 0.80, 0.52) * step(0.90, h(floor(x / 3.0) + floor(y / 4.0) * 57.0 + k)) * step(1.0, k) * (1.0 - 0.75 * light) * 0.35 * step(5.0, y);
		c = mix(c, m, smoothstep(0.8, -0.8, y - edge)); }
	for (int i = 0; i < 2; i++) { float way = i == 0 ? 1.0 : -1.0; float z = fract(x / 460.0 * way - t * 0.05 + float(i) * 0.37); c += (i == 0 ? vec3(1.0, 0.86, 0.64) : vec3(1.0, 0.42, 0.26)) * smoothstep(0.80, 1.0, z) * smoothstep(1.1, 0.2, abs(y - 17.0 - 9.0 * float(i))) * (0.8 - 0.45 * light); }
	return c; }
void fragment() { float t = now; float y = all.y - v.y - 20.0; vec3 c;
	if (y >= 0.0) { c = scene(v.x, y, t); } else { float r = -y; float wob = sin(r * 1.9 + v.x * 0.012) * 0.8; c = scene(v.x + wob, r * 1.7, t) * mix(vec3(0.62, 0.62, 0.70), vec3(0.86, 0.88, 0.90), light); c = mix(c, mix(vec3(0.07, 0.10, 0.15), vec3(0.72, 0.78, 0.81), light), smoothstep(2.0, 22.0, r) * 0.7); }
	COLOR = vec4(c, 1.0); }""",
	"midnight_stars": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float now = 0.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { v = VERTEX + from; }
void fragment() { float t = now * 0.7; vec2 u = v / all;
	vec3 dark_bg = mix(vec3(0.045, 0.058, 0.095), vec3(0.09, 0.12, 0.20), u.y);
	vec3 day_bg = mix(vec3(0.86, 0.90, 0.97), vec3(0.76, 0.83, 0.94), u.y);
	vec2 id = floor(v / 4.0); float st = step(0.9965, h(id)) * (0.45 + 0.35 * sin(t * 0.6 + h(id) * 40.0));
	float moon = exp(-length((u - vec2(0.88, 0.14)) * vec2(1.4, 1.0)) * 5.0);
	vec3 c = dark_bg + vec3(0.55, 0.74, 1.0) * (st * 0.65 + moon * 0.12);
	COLOR = vec4(mix(c, day_bg + vec3(1.0) * moon * 0.12, light), 1.0); }""",
	"outrun_grid": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float now = 0.0; varying vec2 v; uniform vec2 from = vec2(0.0);
void vertex() { v = VERTEX + from; }
void fragment() { float t = now * 0.12; vec2 u = v / all; float y = all.y - v.y; vec3 sky = mix(vec3(0.070, 0.035, 0.150), vec3(0.24, 0.07, 0.27), smoothstep(0.2, 1.0, u.y)); float hz = 30.0; vec3 c = sky + vec3(0.9, 0.30, 0.55) * exp(-max(y - hz, 0.0) / 16.0) * 0.30;
	if (y < hz) { float d = max(1.0, hz - y); float gx = (v.x - all.x * 0.5) / (d * 3.2 + 14.0); float gz = 34.0 / d + t * 4.0; float ln = max(smoothstep(0.06, 0.0, abs(fract(gx) - 0.5) * (d / 16.0)), smoothstep(0.12, 0.0, abs(fract(gz) - 0.5))); c = vec3(0.085, 0.035, 0.165) + mix(vec3(0.95, 0.28, 0.62), vec3(0.20, 0.72, 0.92), d / hz) * ln * 0.38; }
	vec3 day = mix(vec3(0.955, 0.895, 0.950), vec3(0.900, 0.880, 0.960), u.y); COLOR = vec4(mix(c, mix(day, c, y < hz ? 0.16 : 0.05), light), 1.0); }""",
	"cyber_rain": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float now = 0.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { v = VERTEX + from; }
void fragment() { float t = now; vec2 u = v / all;
	vec3 bg = mix(vec3(0.04, 0.02, 0.10), vec3(0.10, 0.03, 0.18), u.y);
	float col = floor(v.x / 10.0); float sp = 0.6 + h(vec2(col, 1.0)) * 1.4;
	float drop = fract(v.y / 180.0 - t * sp * 0.7 + h(vec2(col, 9.0)));
	float streak = step(0.93, h(vec2(col, 3.0))) * smoothstep(0.0, 0.12, drop) * smoothstep(0.42, 0.12, drop) * step(0.72, fract(v.x / 10.0));
	vec3 rain_col = mix(vec3(1.0, 0.18, 0.56), vec3(0.13, 0.85, 0.98), step(0.5, h(vec2(col, 5.0))));
	vec3 c = bg + rain_col * streak * 0.32 + vec3(0.13, 0.85, 0.98) * exp(-abs(u.y - 0.88) * 5.0) * 0.07;
	COLOR = vec4(mix(c, mix(vec3(0.93, 0.92, 0.97), c, 0.10), light), 1.0); }""",
	"ukiyoe_wave": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float now = 0.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float line(float d, float w) { return smoothstep(w + 0.6, w - 0.4, abs(d)); }
void vertex() { v = VERTEX + from; }
void fragment() { float t = now; float x = v.x; float y = all.y - v.y; float base = 15.0;
	vec3 paper = mix(vec3(0.055, 0.086, 0.133), vec3(0.937, 0.902, 0.820), light); vec3 warm = mix(vec3(0.235, 0.215, 0.290), vec3(0.957, 0.800, 0.655), light); vec3 blue = mix(vec3(0.150, 0.250, 0.375), vec3(0.137, 0.282, 0.431), light); vec3 ink = mix(vec3(0.62, 0.66, 0.70), vec3(0.12, 0.17, 0.23), light); vec3 white = mix(vec3(0.70, 0.75, 0.80), vec3(0.985, 0.970, 0.930), light);
	vec3 c = mix(warm, paper, smoothstep(base, 52.0, y));
	float sun = length(vec2(x - all.x * 0.17, y - 38.0)); c = mix(c, mix(vec3(0.90, 0.80, 0.62), vec3(0.775, 0.290, 0.205), light), smoothstep(12.6, 11.8, sun) * 0.92);
	float wide = min(270.0, all.x * 0.24); float a = abs(x - all.x * 0.70) / wide; float top = min(48.0 * pow(max(0.0, 1.0 - a), 1.6), 43.5 + 0.7 * sin(x * 0.6)); float my = y - base; float in_m = smoothstep(0.5, -0.5, my - top) * step(0.0, my) * step(a, 1.0);
	vec3 m = mix(mix(warm, paper, 0.4), blue, smoothstep(0.0, 30.0, my) * 0.92); float snow = 27.0 + 2.2 * sin(x * 0.42) + 1.6 * sin(x * 0.97 + 1.0) - 5.0 * a; m = mix(m, white, smoothstep(-0.5, 0.5, my - snow)); c = mix(c, m, in_m); c = mix(c, ink, line(my - top, 0.45) * step(a, 0.94) * step(1.5, top) * 0.75);
	for (int i = 0; i < 2; i++) { float k = float(i); float hill = 11.0 - 4.0 * k + 5.0 * sin(x * 0.0062 + k * 2.4 + 0.8) + 2.4 * sin(x * 0.017 + k); vec3 g = mix(mix(warm, paper, 0.55), mix(blue, vec3(0.32, 0.45, 0.42), 0.45 * light + 0.2), smoothstep(-3.0, 13.0, my - (hill - 11.0)) * (0.42 + 0.2 * k)); c = mix(c, g, smoothstep(0.5, -0.5, my - hill) * step(0.0, my)); }
	if (y < base) { float dn = (base - y) / base; c = mix(mix(blue, paper, 0.45), blue, smoothstep(0.0, 0.9, dn)); float row = floor(y / 3.6); float sw = sin(x * 0.030 + row * 2.3 + t * 0.16) + 0.6 * sin(x * 0.071 - row * 1.1); c = mix(c, white, smoothstep(0.8, 1.1, sw) * line(fract(y / 3.6) - 0.5, 0.12) * 0.55); }
	for (int i = 0; i < 2; i++) { float bx = x - mod(all.x * (0.36 + 0.07 * float(i)) + t * (1.6 + 0.5 * float(i)), all.x + 60.0) + 30.0; float by = y - base + 2.0 + 3.0 * float(i); float sz = 1.0 - 0.28 * float(i); float sail = step(abs(bx), (5.2 - 0.06 * by * by * 0.3) * sz) * step(2.0, by) * step(by, 16.0 * sz); c = mix(c, white, sail); c = mix(c, ink, sail * line(fract(bx / (2.6 * sz)) - 0.5, 0.06) * 0.35); c = mix(c, ink, step(abs(bx), 8.5 * sz - by * 0.8) * step(0.0, by) * step(by, 1.8)); }
	COLOR = vec4(c, 1.0); }""",
	"nord_snow": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float now = 0.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { v = VERTEX + from; }
void fragment() { float t = now * 0.5; vec2 u = v / all;
	vec3 c = mix(mix(vec3(0.15, 0.18, 0.24), vec3(0.22, 0.28, 0.36), u.y), mix(vec3(0.85, 0.89, 0.94), vec3(0.78, 0.84, 0.91), u.y), light);
	vec2 q = vec2(v.x * 0.025 + sin(v.y * 0.01 + t) * 0.4, v.y * 0.025 - t * 1.6);
	float fl = step(0.985, h(floor(q))) * smoothstep(0.32, 0.08, length(fract(q) - 0.5));
	c = mix(c, vec3(0.95, 0.98, 1.0), fl * 0.30);
	COLOR = vec4(c, 1.0); }""",
	"voxel_sky": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float now = 0.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { v = VERTEX + from; }
void fragment() { float t = now * 0.4; vec2 p = floor(v / 12.0); vec2 u = v / all;
	float cl = step(0.64, h(vec2(floor((p.x + t * 2.0) / 5.0), floor(p.y / 2.0)))) * step(u.y, 0.45);
	vec3 l = mix(mix(vec3(0.42, 0.68, 0.98), vec3(0.68, 0.85, 1.0), u.y), vec3(0.98, 0.99, 1.0), cl * 0.82);
	float em = step(0.97, h(vec2(p.x, floor(p.y + t * 3.0))));
	vec3 d = mix(vec3(0.09, 0.09, 0.12), vec3(0.20, 0.11, 0.09), u.y) + vec3(1.0, 0.48, 0.12) * em * 0.55;
	COLOR = vec4(mix(d, l, light), 1.0); }""",
	"sacred_geometry": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float now = 0.0; varying vec2 v; uniform vec2 from = vec2(0.0);
void vertex() { v = VERTEX + from; }
void fragment() { float t = now * 0.2; vec2 u = v / all; vec2 q = (u - 0.5) * vec2(all.x / all.y, 1.0);
	float r = length(q); float ring = smoothstep(0.012, 0.0, abs(fract(r * 5.0 - t * 0.2) - 0.5));
	vec3 l = mix(vec3(0.95, 0.91, 0.84), vec3(0.76, 0.84, 0.94), smoothstep(0.0, 0.6, r));
	l = mix(l, vec3(0.92, 0.58, 0.42), smoothstep(0.02, -0.02, q.x) * 0.0);
	l += vec3(0.96, 0.84, 0.46) * ring * 0.10;
	vec3 d = mix(vec3(0.11, 0.10, 0.19), vec3(0.24, 0.20, 0.38), smoothstep(0.0, 0.7, r)) + vec3(0.96, 0.72, 0.42) * ring * 0.09;
	COLOR = vec4(mix(d, l, light), 1.0); }"""}

const More := preload("res://more_themes.gd")

static var _fonts := {}
static var _made := {}
static var _sky := {}
## The clock of everything that moves by itself, in seconds. The workspace turns it, see _move_sky() there. With the clock
## of the renderer (TIME) the whole window would be drawn again for every frame of the screen, all day long.
static var sky_now := 0.0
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


static func sky_material(kind: String, light: bool, all: Vector2, from: Vector2, animate := true) -> ShaderMaterial:
	if not _sky.has(kind):
		var s := Shader.new()
		s.code = SKY[kind]
		_sky[kind] = s
	var m := ShaderMaterial.new()
	m.shader = _sky[kind]
	m.set_shader_parameter("light", 1.0 if light else 0.0)
	m.set_shader_parameter("all", all)
	m.set_shader_parameter("from", from)
	m.set_shader_parameter("now", sky_now if animate else 0.0)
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
		"desert": return Color(pal["hud_bg"], 1.0)
		"signal": return Color.html("0b0b0b") if not light else Color.html("e9e9e9")
		"deck": return tab
		"brackets": return tab
		"handheld": return Color.html("4c5160") if light else Color.html("0d151b")
		"cabinet": return Color.html("0c0820")
		"tube": return Color.html("1c211d") if not light else Color.html("a9b5aa")
		"console": return Color.html("1b1b20")
		"forest": return tab
		"outrun": return Color.html("1a0a2e") if not light else Color.html("e8d2f4")
		"ukiyoe": return Color.html("182436") if not light else Color.html("ece2cc")
		"hilma": return Color.html("1e1a2e") if not light else Color.html("f2e8d6")
	return tab


# What shows behind the round corners of the page: the innermost ring of the frame, if it has one.
static func corner_color(pal: Dictionary) -> Color:
	var g := ground(pal)
	match str(pal.get("frame", "")):
		"tube": return g.darkened(0.55)
	return g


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
			_fill(ci, s, p, hud)
			ci.draw_rect(Rect2(0, p.end.y, s.x, 2), line)
			if b > 24:
				var big := font("SpaceGrotesk.ttf")
				var px := int(b * 0.56)
				_in(ci, big, 14, p.end.y + 1, b, title, px, txt, 0, s.x - b * 4.0)
				_in(ci, big, s.x - 14, p.end.y + 1, b, "%02d" % int(info["at"]), px, acc, 2)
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
		"shapes":
			_fill(ci, s, p, g)
			ci.draw_rect(p.grow(1), line, false, 1.0)
			if b > 26:
				_in(ci, font("BricolageGrotesque.ttf"), l + 1, p.end.y + 1, b, title, 16, txt, 0, s.x * 0.6)
				var ink: Array = pal.get("inks", [])
				if ink.size() > 2:
					var c := Vector2(p.end.x - 8, p.end.y + 1 + b * 0.5)
					ci.draw_colored_polygon([c + Vector2(-8, 7), c + Vector2(8, 7), c + Vector2(0, -7)], ink[2])
					ci.draw_rect(Rect2(c - Vector2(31, 7), Vector2(14, 14)), ink[1])
					ci.draw_circle(c - Vector2(48, 0), 7.5, ink[0], true, -1.0, true)
		"desert":
			_fill(ci, s, p, hud)
			_ring(ci, p.grow(1), Color(line, 0.9), 1, 11)
			if b > 40:
				_desert(ci, Rect2(l, p.end.y + 8, p.size.x, b - 16), light)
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
		"canopy":
			_ring(ci, p.grow(1), Color(1, 1, 1, 0.75 if light else 0.16), 1, 21)
			_ring(ci, p.grow(2), Color(0.05, 0.08, 0.12, 0.14 if light else 0.35), 1, 22)
		"signal":
			_fill(ci, s, p, g)
			if t > 26:
				_dot_text(ci, Vector2(l + 10, 9), title.to_upper(), maxf(2.0, floorf((t - 16.0) / 7.0)), txt if not light else Color.html("111111"), Color(txt, 0.10), s.x - l - r - 20)
		"deck":
			_deck(ci, s, p, pal, light, title)
		"brackets":
			_fill(ci, s, p, tab)
			var c2 := Color.html("21d4f5")
			_cut_ring(ci, p.grow(2.5), 15, Color(acc, 0.14), 4)
			_cut_ring(ci, p.grow(1), 14, Color(acc, 0.8), 1.2)
			ci.draw_rect(Rect2(p.position.x + p.size.x * 0.12, t - 2.5, 74, 2.5), c2)
			if b > 18:
				_in(ci, font("ChakraPetch.ttf"), l + 18, p.end.y + 1, b - 1, title.to_upper(), 11, Color(c2, 0.85), 0, s.x * 0.4)
				_in(ci, font("ChakraPetch.ttf"), p.end.x - 18, p.end.y + 1, b - 1, "%02d / %02d" % [info["at"], info["count"]], 11, Color(acc, 0.85), 2)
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
		"slate":
			_ring(ci, p.grow(1), Color(1, 1, 1, 0.55 if light else 0.07), 1, 15)
		"outrun":
			_outrun(ci, s, p, pal, light, title)
		"ukiyoe":
			var ink := Color.html("1f2a3a") if light else Color.html("a9b3bd")
			_ring(ci, p.grow(1), Color(ink, 0.85), 1)
			_ring(ci, p.grow(4), Color(ink, 0.35), 1)
		"hilma":
			_ring(ci, p.grow(1), Color(acc, 0.45), 1, 21)
			_ring(ci, p.grow(4), Color(pal["inks"][1] if pal.has("inks") else acc, 0.30), 1, 24)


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
			if b < 32:
				return
			# How much was written
			var y := p.end.y + 14.0
			var on: Color = pal["inks"][4] if pal.has("inks") else acc
			_in(ci, font("IBMPlexMono.ttf"), p.end.x - 11, y - 2, b - 18, "%05d" % (int(ink / 40.0) % 100000), 12, on, 2)
			for i in 4:
				ci.draw_rect(Rect2(p.end.x - 84 + i * 6.0, y + (b - 22.0) * 0.5 - 3, 4, 6), Color(on, 0.9 if bool(live["writes"]) and i <= int(ink / 30.0) % 5 else 0.22))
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
		"status":
			if b > 16 and s.x > 500:
				var f := ci.get_theme_font("font", "Label")
				_in(ci, f, 324, p.end.y, b, "Writing…" if live["writes"] else "Ready", 12, txt)
				var zr := Rect2(s.x - 58, p.end.y, 48, b)
				_in(ci, f, s.x - 10, p.end.y, b, "%d%%" % roundi(float(live["zoom"]) * 100.0), 12, txt, 2)
				var z := Rect2(s.x - 160, p.end.y + b * 0.5 - 1, 96, 2)
				ci.draw_rect(z, Color(txt, 0.35))
				ci.draw_rect(Rect2(z.position.x + 96 * clampf(log(float(live["zoom"])) / log(8.0) * 0.5 + 0.5, 0, 1) - 2, z.position.y - 4, 5, 10), acc)
				hits.append([Rect2(s.x - 180, p.end.y, 20, b), "zoom_out", "Zoom Out"])
				hits.append([Rect2(s.x - 66, p.end.y, 16, b), "zoom_in", "Zoom In"])
				hits.append([zr, "zoom_reset", "Reset Zoom"])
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
		"cafe":
			# The awning hangs over the page a little.
			More._tile(ci, "awnf%s" % light, ["aaaaaabbbbbb", ".aaaa..bbbb.", "..aa....bb.."], {"a": Color(pal["inks"][0]).darkened(0.12), "b": Color(pal["inks"][1]).darkened(0.08)}, Rect2(0, 0, s.x, u * 3))
			ci.draw_rect(Rect2(0, 0, s.x, u), Color(0, 0, 0, 0.10))
		"forest":
			var leaf := {"g": Color.html("5f9a4a") if light else Color.html("2f5a38"), "G": Color.html("437a3a") if light else Color.html("204428"), "l": Color.html("8cc063") if light else Color.html("4a8050")}
			More._tile(ci, "leaff%s" % light, ["GgGGgGGgggGGgGGgGgGG", "gGgg.GgGgGgg.GGgg.gG", ".gg...gG.gg...gg...g", ".g.....g..g...g....."], leaf, Rect2(0, 0, s.x, u * 4))
		"handheld", "tube", "console", "cabinet":
			for i in 6:
				ci.draw_rect(Rect2(0, i, s.x, 1), Color(0, 0, 0, 0.10 * (1.0 - i / 6.0)))
				ci.draw_rect(Rect2(i, 0, 1, s.y), Color(0, 0, 0, 0.10 * (1.0 - i / 6.0)))
		"deck", "blocks", "shoji":
			for i in 5:
				ci.draw_rect(Rect2(0, i, s.x, 1), Color(0, 0, 0, 0.13 * (1.0 - i / 5.0)))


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


# A long horizon, a few rocks far away, one floating stone. Drawn in the size it has, so the lines stay fine.
static func _desert(ci: CanvasItem, r: Rect2, light: bool) -> void:
	var w := roundf(r.size.x)
	var h := roundf(r.size.y)
	var ink := "#7a6676" if light else "#a99bbd"
	var st := "stroke=\"%s\" stroke-width=\"1\" stroke-linejoin=\"round\" stroke-linecap=\"round\"" % ink
	var sky := "#f9e4cc" if light else "#29243f"
	var far := "#eec7a8" if light else "#4a4067"
	var sand := "#f3dcb4" if light else "#5b4b70"
	var stone := "#9fcfc5" if light else "#5f9c98"
	var y := roundf(h * 0.70) + 0.5
	var b := "<rect width=\"%d\" height=\"%d\" rx=\"9\" fill=\"%s\"/>" % [w, h, sky]
	b += "<circle cx=\"%.1f\" cy=\"%.1f\" r=\"13\" fill=\"%s\"/>" % [w * 0.80, h * 0.44, "#fff6e4" if light else "#f0c79a"]
	for e: Array in [[0.10, 150.0, 0.30], [0.62, 230.0, 0.40], [0.93, 90.0, 0.24]]:
		var x: float = w * e[0]
		var n: float = e[1]
		var up: float = h * e[2]
		b += "<path d=\"M%.1f %.1fl%.1f-%.1f %.1f-%.1fh%.1fl%.1f %.1f %.1f %.1fz\" fill=\"%s\" %s/>" % [x - n * 0.5, y, n * 0.12, up * 0.4, n * 0.06, up * 0.6, n * 0.50, n * 0.08, up * 0.55, n * 0.24, up * 0.45, far, st]
		for i in 4:
			b += "<path d=\"M%.1f %.1fv%.1f\" %s stroke-opacity=\".5\"/>" % [x + n * (0.12 + i * 0.045), y - up * 0.86, up * (0.22 + 0.10 * (i % 3)), st]
	b += "<path d=\"M0 %.1fH%dV%dq0 9-9 9H9q-9 0-9-9z\" fill=\"%s\"/><path d=\"M0 %.1fH%d\" %s/>" % [y, w, h - 9, sand, y, w, st]
	b += "<path d=\"M%.1f %.1fq%.1f -4 %.1f 0t%.1f 1\" fill=\"none\" %s stroke-opacity=\".6\"/><path d=\"M%.1f %.1fq%.1f -3 %.1f 1\" fill=\"none\" %s stroke-opacity=\".6\"/>" % [w * 0.04, h * 0.86, w * 0.06, w * 0.14, w * 0.10, st, w * 0.46, h * 0.90, w * 0.10, w * 0.24, st]
	b += "<path d=\"M%.1f %.1fl11-6 13 3 6 8-10 7-15-2z\" fill=\"%s\" %s/><path d=\"M%.1f %.1fl11 5 19-2M%.1f %.1fl-3 9\" fill=\"none\" %s stroke-opacity=\".6\"/>" % [w * 0.34, h * 0.34, stone, st, w * 0.34, h * 0.34, w * 0.34 + 11.0, h * 0.34 + 5.0, st]
	b += "<path d=\"M%.1f %.1fl6-3 7 2 2 4-6 4-7-1z\" fill=\"%s\" %s/>" % [w * 0.34 + 46.0, h * 0.24, stone, st]
	_svg(ci, "desert%s%d%d" % [light, w, h], r, w, h, b)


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


# A molded housing around the page, with a label and a small display below
static func _deck(ci: Control, s: Vector2, p: Rect2, pal: Dictionary, light: bool, title: String) -> void:
	var g := ground(pal)
	var b := s.y - p.end.y
	var ink: Array = pal.get("inks", [Color("d4602a"), Color("dfa03c"), Color("3d8a86"), Color("2a2620"), Color("f0a23c")])
	_fill(ci, s, p, g)
	_ring(ci, p.grow(7), Color(1, 1, 1, 0.5 if light else 0.05), 1, 19)
	_ring(ci, p.grow(6), g.darkened(0.10), 2, 18)
	_ring(ci, p.grow(4), g.darkened(0.16 if light else 0.3), 3, 16)
	_ring(ci, p.grow(1), g.darkened(0.55), 1, 13)
	if b < 32:
		return
	var y := p.end.y + 14.0
	var h := b - 22.0
	var f := font("IBMPlexMono.ttf")
	# Name of the note, printed on the housing
	for i in 3:
		ci.draw_rect(Rect2(p.position.x + 2 + i * 5.0, y + 2, 3, h - 4), ink[i])
	_in(ci, f, p.position.x + 24, y, h, title.to_upper(), 12, Color(pal["text"], 0.85), 0, s.x * 0.45)
	# Display
	var d := Rect2(p.end.x - 92, y - 2, 90, h + 4)
	_box(ci, d, Color.html("1a1611"), 4, g.darkened(0.45), 1)
	if not live_parts:
		_in(ci, f, d.end.x - 9, d.position.y, d.size.y, "%02d/%02d" % [info["at"], info["count"]], 12, ink[4], 2)
	# Slots
	for i in 9:
		_box(ci, Rect2(d.position.x - 82 + i * 7.0, y, 3, h), g.darkened(0.22 if light else 0.45), 1)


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
	var shell := Color.html("cfcdc2") if light else Color.html("1d2b33")
	var glass := ground({"frame": "handheld", "is_light": light, "tab_bg": Color.BLACK})
	_fill(ci, s, p, shell)
	_box(ci, p.grow(minf(16.0, p.position.x - 4.0)), glass, 10)
	if p.position.x < 20:
		return
	_lamp(ci, Vector2(p.position.x - 8, p.get_center().y - 40), Color.html("d9544f"), 2.5)
	if s.y - p.end.y > 26:
		_in(ci, font("Jersey10.ttf"), s.x * 0.5, p.end.y - 1, 18, str(info["name"]).to_upper(), 19, Color.html("8d93a3") if light else Color.html("6d8791"), 1, s.x * 0.5)


static func _cabinet(ci: Control, s: Vector2, p: Rect2, pal: Dictionary) -> void:
	_fill(ci, s, p, ground(pal))
	var l := p.position.x
	if l > 14:
		# Two thin stripes down the sides
		for side in 2:
			for i in 3:
				var x := 4.0 + i * 4.0
				ci.draw_rect(Rect2(x if side == 0 else s.x - x - 2.0, 0, 2, s.y), Color([Color.html("ff3ea5"), Color.html("ffd23f"), Color.html("35e0ff")][i], 0.55))
	_ring(ci, p.grow(4), Color.html("05020e"), 4, 13)
	if p.position.y > 24:
		_in(ci, font("PressStart2P.ttf"), s.x * 0.5, 0, p.position.y - 3, str(info["name"]).to_upper(), 10, Color.html("ffe98a"), 1, s.x * 0.6)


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
	for i in 2:
		var q := Rect2(bar.end.x - 20 - i * 19, bar.position.y + 2, 17, 17)
		ci.draw_rect(q, gray)
		ci.draw_rect(Rect2(q.position, Vector2(q.size.x, 1)), Color(1, 1, 1, 0.85))
		ci.draw_rect(Rect2(q.position, Vector2(1, q.size.y)), Color(1, 1, 1, 0.85))
		ci.draw_rect(Rect2(q.position.x, q.end.y - 1, q.size.x, 1), Color.html("0a0a0a"))
		ci.draw_rect(Rect2(q.end.x - 1, q.position.y, 1, q.size.y), Color.html("0a0a0a"))
		_in(ci, font("Galmuri11Bold.ttf"), q.get_center().x, q.position.y - 1, q.size.y, "×" if i == 0 else "≡", 11, Color.html("0a0a0a"), 1)
		hits.append([q, "browse" if i == 0 else "settings", "Notes" if i == 0 else "Settings"])
	ci.draw_rect(p.grow(1), gray.darkened(0.5), false, 1.0)


static func _console(ci: Control, s: Vector2, p: Rect2, light: bool) -> void:
	var shell := Color.html("d6d4cd") if light else Color.html("2c2c33")
	var red := Color.html("b8353b") if light else Color.html("c9484c")
	var b := s.y - p.end.y
	_fill(ci, s, p, shell)
	_box(ci, p.grow(7), Color.html("1b1b20"), 8)
	if b < 32:
		return
	var y := p.end.y + 7.0
	var h := b - 7.0
	ci.draw_rect(Rect2(0, y, s.x, 2), red)
	for i in 2:
		var q := Rect2(18 + i * 58, y + 2, 50, h - 2)
		_in(ci, font("Jersey10.ttf"), q.position.x, q.position.y, q.size.y, ["SAVE", "HOME"][i], 19, red)
		hits.append([q, ["save", "home"][i], ["Save", "Back to Content"][i]])
	_in(ci, font("Jersey10.ttf"), s.x - 18, y + 2, h - 2, str(info["name"]).to_upper(), 19, Color(shell.darkened(0.5) if light else shell.lightened(0.45), 1.0), 2, s.x * 0.5)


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
		var k := ["mushroom", "tree", "acorn"]
		var big := roundf((b - 14.0) / 18.0) * 18.0 if b > 40 else 18.0
		for i in 3:
			var tex := UiIcons.make_pixel_charm_icon(k[i % k.size()], big)
			if tex != null:
				ci.draw_texture_rect(tex, Rect2(roundf(s.x - 40.0 - i * 26.0), s.y - big - 4.0, big, big), false)


# ---------------------------------------------------------------- Tab bar beside or below the page

## where: left, right or bottom. Themes with the tab bar on top draw it with ui_themes.gd.
static func paint_rail(ci: Control, pal: Dictionary, where: String) -> void:
	var s := ci.size
	var light := bool(pal.get("is_light", false))
	var line := Color(pal["border"], 1.0)
	var acc := Color(pal["accent"], 1.0)
	var txt := Color(pal["text"], 1.0)
	var u := More.px()
	var norm_where := where
	if where == "binder_left":
		norm_where = "left"
	elif where == "binder_right":
		norm_where = "right"
	elif where in ["floating_top", "floating_bottom", "strip_ribbon"]:
		if where == "strip_ribbon":
			return
		_box(ci, Rect2(Vector2.ZERO, s), Color(pal["tab_bg"], 0.90), mini(18, int(s.y * 0.45)), Color(acc, 0.72), 1.5, 8)
		ci.draw_rect(Rect2(18, 2, maxf(0, s.x - 36), 1.5), Color(1, 1, 1, 0.35 if not light else 0.7))
		return
	var side := norm_where in ["left", "right"]
	# The edge next to the page
	var e := Rect2(s.x - 1, 0, 1, s.y) if norm_where == "left" else (Rect2(0, 0, 1, s.y) if norm_where == "right" else Rect2(0, 0, s.x, 1))
	where = norm_where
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
		"sheet":
			ci.draw_rect(e, Color(line, 0.7))
			ci.draw_rect(Rect2(3, 4, s.x - 6, s.y - 7), Color(line, 0.45), false, 1.0)
		"status":
			for i in ceili(s.y):
				ci.draw_rect(Rect2(0, i, s.x, 1), Color(pal["tab_bg"], 1.0).lightened(0.5 * (1.0 - i / s.y) if light else 0.14 * (1.0 - i / s.y)))
			ci.draw_rect(e, line)
		"signal":
			ci.draw_rect(Rect2(Vector2.ZERO, s), ground(pal))
			for i in ceili(s.x / 9.0):
				for k in 2:
					ci.draw_circle(Vector2(4.5 + i * 9.0, 4.0 + k * 6.0), 1.4, acc if (i + k) % 31 < 2 else Color(txt, 0.22 - 0.12 * k), true, -1.0, true)
		"deck":
			var g := ground(pal)
			ci.draw_rect(e, g.darkened(0.35))
		"brackets":
			var x := s.x - 1 if where == "left" else 0.0
			ci.draw_rect(Rect2(x, 0, 1, s.y), Color(acc, 0.7))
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
		"outrun":
			ci.draw_rect(e, Color.html("ff3ea5"))
		"ukiyoe":
			ci.draw_rect(e, Color(line, 0.6))
		_:
			if side or where == "bottom":
				ci.draw_rect(e, Color(line, 0.5))


static func _outrun(ci: Control, _s: Vector2, p: Rect2, _pal: Dictionary, light: bool, _title: String) -> void:
	_cut_ring(ci, p.grow(3), 14, Color(Color.html("ff2e9c"), 0.16), 4)
	_cut_ring(ci, p.grow(1), 14, Color(Color.html("e0218a") if light else Color.html("ff5cb0"), 0.8), 1.2)


## A box made for tabs on top, turned to where they are.
static func turn(sb: StyleBoxFlat, where: String) -> void:
	if where == "" or where == "top" or where in ["floating_top", "strip_ribbon", "corner_drawer"]:
		return
	if where == "floating_bottom":
		where = "bottom"
	elif where == "binder_left":
		where = "left"
	elif where == "binder_right":
		where = "right"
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

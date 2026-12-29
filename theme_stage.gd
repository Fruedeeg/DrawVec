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
	"midnight": {"sky": "midnight_stars", "frame": "slate", "room": [12, 10, 12, 22], "round": 14, "fx": "rain_glass", "knob": "ring"},
	"eink": {"tabs": "bottom", "frame": "reader", "room": [26, 26, 26, 40], "round": 5, "fx": "eink", "knob": "rule"},
	"nord": {"sky": "nord_snow", "fx": "frost", "knob": "crystal", "frame": "ice", "room": [12, 10, 12, 12], "round": 12},
	"aurora": {"sky": "aurora", "frame": "sky", "room": [24, 10, 24, 24], "round": 26, "fx": "aurora", "knob": "glow"},
	"matcha": {"tabs": "left", "frame": "shoji", "room": [16, 34, 16, 16], "fx": "fiber", "knob": "bamboo"},
	"brutalist": {"tabs": "left", "frame": "slab", "room": [0, 0, 0, 64], "fx": "xerox", "knob": "block", "hud": "center_pill"},
	"paper": {"tabs": "right", "frame": "notebook", "room": [40, 8, 6, 10], "round": 8, "fx": "pencil", "knob": "pencil"},
	"edition": {"frame": "masthead", "room": [22, 70, 22, 22], "fx": "news", "knob": "rule"},
	"blueprint": {"tabs": "bottom", "frame": "sheet", "room": [26, 26, 26, 26], "fx": "duo", "knob": "measure"},
	"comic": {"frame": "panel", "room": [18, 18, 18, 18], "fx": "dots", "knob": "bang"},
	"poster": {"tabs": "left", "frame": "shapes", "room": [0, 0, 0, 58], "fx": "riso", "knob": "shapes"},
	"moebius": {"tabs": "right", "frame": "desert", "room": [16, 16, 16, 104], "round": 12, "fx": "ligne", "knob": "planet"},
	"story": {"tabs": "bottom", "frame": "meadow", "room": [18, 16, 18, 62], "round": 26, "fx": "crayon", "knob": "sun"},
	"candy": {"tabs": "bottom", "sky": "candy_swirl", "frame": "icing", "room": [18, 34, 18, 18], "round": 24, "fx": "holo", "knob": "candy", "hud": "bottom"},
	"office": {"tabs": "bottom", "frame": "status", "room": [5, 26, 5, 24], "knob": "track", "dock": "top"},
	"cutting": {"tabs": "right", "frame": "timeline", "room": [24, 0, 24, 82], "fx": "film", "knob": "fader", "dock": "left"},
	"future": {"tabs": "bottom", "sky": "dusk", "frame": "canopy", "room": [30, 40, 30, 112], "round": 34, "cut": true, "fx": "dusk", "knob": "chevron", "hud": "bottom"},
	"matrix": {"tabs": "bottom", "frame": "signal", "room": [14, 46, 14, 14], "round": 20, "fx": "matrix", "knob": "dots"},
	"cassette": {"tabs": "right", "frame": "deck", "room": [30, 24, 30, 74], "round": 10, "fx": "tape", "knob": "fader"},
	"cyberpunk": {"tabs": "left", "sky": "cyber_rain", "frame": "brackets", "room": [18, 18, 18, 28], "round": 20, "cut": true, "fx": "neon", "knob": "laser", "hud": "split_side"},
	"sprite": {"frame": "editor", "room": [44, 0, 0, 40], "fx": "sprite", "knob": "pixels"},
	"pocket": {"frame": "handheld", "room": [54, 40, 54, 104], "round": 4, "fx": "lcd", "knob": "segments"},
	"arcade": {"tabs": "bottom", "sky": "outrun_grid", "frame": "cabinet", "room": [46, 62, 46, 20], "round": 14, "fx": "crt", "knob": "meter"},
	"blocks": {"tabs": "left", "sky": "voxel_sky", "frame": "blocks", "room": [26, 26, 26, 26], "knob": "xp", "dock": "bottom", "hud": "center_pill"},
	"cafe": {"tabs": "left", "frame": "cafe", "room": [14, 44, 14, 54], "fx": "coffee", "knob": "coffee"},
	"deck": {"tabs": "bottom", "frame": "scales", "room": [34, 26, 34, 26], "knob": "tape"},
	"terminal": {"tabs": "left", "frame": "tube", "room": [36, 30, 36, 46], "round": 26, "fx": "phosphor", "knob": "text"},
	"desktop": {"tabs": "bottom", "frame": "window", "room": [12, 36, 12, 12], "knob": "track95", "dock": "top"},
	"retro_8bitdo": {"frame": "console", "room": [34, 16, 34, 56], "round": 8, "fx": "crt", "knob": "meter"},
	"pixel_cute": {"tabs": "left", "sky": "voxel_sky", "frame": "forest", "room": [30, 28, 30, 48], "round": 6, "knob": "vine"},
	"grimoire": {"tabs": "binder_left", "sky": "grimoire_ember", "frame": "grimoire", "room": [36, 42, 36, 48], "round": 10, "fx": "vellum", "knob": "astrolabe", "hud": "mirrored"},
	"abyss": {"tabs": "floating_bottom", "sky": "abyss_ocean", "frame": "porthole", "room": [38, 32, 38, 56], "round": 42, "fx": "caustics", "knob": "valve", "dock": "top", "hud": "classic"},
	"outrun": {"tabs": "floating_top", "sky": "outrun_grid", "frame": "outrun", "room": [28, 30, 28, 54], "round": 18, "cut": true, "fx": "synthwave", "knob": "synth", "hud": "bottom"},
	"nouveau": {"tabs": "binder_right", "sky": "nouveau_glass", "frame": "nouveau", "room": [42, 54, 42, 36], "round": 30, "fx": "stained", "knob": "filigree", "hud": "mirrored"},
	"radar": {"tabs": "corner_drawer", "sky": "radar_grid", "frame": "radar", "room": [34, 28, 34, 54], "round": 14, "cut": true, "fx": "thermal", "knob": "oscillo", "hud": "split_side"},
	"ukiyoe": {"tabs": "binder_right", "sky": "ukiyoe_wave", "frame": "ukiyoe", "room": [30, 28, 30, 62], "round": 4, "fx": "woodblock", "knob": "kintsugi"},
	"aero": {"tabs": "floating_bottom", "sky": "aqua_aero", "frame": "aero", "room": [28, 28, 28, 48], "round": 26, "fx": "aqua_glass", "knob": "aqua", "dock": "top", "hud": "center_pill"},
	"clockwork": {"tabs": "binder_left", "sky": "grimoire_ember", "frame": "clockwork", "room": [42, 32, 42, 60], "round": 12, "fx": "brass_etch", "knob": "gear", "hud": "mirrored"},
	"cosmos": {"tabs": "floating_top", "sky": "cosmos_nebula", "frame": "cosmos", "room": [32, 32, 32, 48], "round": 32, "fx": "starlight", "knob": "eclipse", "hud": "bottom"},
	"zine": {"tabs": "strip_ribbon", "frame": "zine", "room": [26, 36, 26, 40], "fx": "xerox", "knob": "staple", "hud": "split_side"},
	"klimt": {"tabs": "floating_top", "sky": "klimt_gold", "frame": "klimt", "room": [42, 38, 42, 54], "round": 10, "fx": "gold_leaf", "knob": "klimt", "hud": "bottom"},
	"vangogh": {"tabs": "corner_drawer", "sky": "starry_swirl", "frame": "vangogh", "room": [40, 34, 40, 52], "round": 22, "fx": "impasto", "knob": "swirl", "hud": "bottom"},
	"mondrian": {"tabs": "strip_ribbon", "frame": "mondrian", "room": [42, 34, 42, 50], "round": 0, "fx": "neoplastic", "knob": "destijl", "dock": "left", "hud": "classic"},
	"kusama": {"tabs": "floating_bottom", "sky": "infinity_dots", "frame": "kusama", "room": [36, 30, 36, 54], "round": 28, "fx": "polka_aura", "knob": "polka", "hud": "center_pill"},
	"hilma": {"tabs": "corner_drawer", "sky": "sacred_geometry", "frame": "hilma", "room": [38, 36, 38, 50], "round": 28, "fx": "tempera", "knob": "vesica", "hud": "mirrored"},
	"hopper": {"tabs": "floating_bottom", "sky": "nighthawks", "frame": "hopper", "room": [36, 34, 36, 54], "round": 14, "fx": "chiaroscuro", "knob": "diner", "dock": "right", "hud": "classic"}
}

const ANIMATED_FRAMES := ["grimoire", "porthole", "outrun", "nouveau", "radar", "ukiyoe", "aero", "clockwork", "cosmos", "brackets", "cabinet", "slate", "klimt", "vangogh", "kusama", "hilma", "hopper"]

const SKY := {
	"aurora": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { v = VERTEX + from; }
void fragment() { float t0 = TIME * anim * 0.25; vec2 u = v / all; vec3 c = mix(vec3(0.020, 0.030, 0.095), vec3(0.075, 0.060, 0.190), u.y); vec3 s = vec3(0.0);
	for (int i = 0; i < 4; i++) { float k = float(i); float w = 0.20 + 0.19 * k + 0.13 * sin(u.x * (3.1 + k) + k * 1.7 + t0) + 0.05 * sin(u.x * 11.0 + k * 4.0 - t0 * 1.4); float d = u.y - w;
		float ray = 0.45 + 0.55 * n(vec2(u.x * (46.0 + 9.0 * k) + t0 * 1.5, k * 7.0)); float a = d < 0.0 ? exp(d * (7.0 - k)) * ray : exp(-d * 42.0);
		vec3 t = mix(vec3(0.10, 0.98, 0.62), vec3(0.45, 0.30, 1.0), clamp(-d * 3.2 + k * 0.10, 0.0, 1.0)); t = mix(t, vec3(1.0, 0.32, 0.72), clamp(-d * 2.4 - 0.45, 0.0, 1.0)); s += t * a * (0.62 - 0.09 * k); }
	float st = step(0.9975, h(floor(v / 2.0))) * (0.65 + 0.35 * sin(t0 * 6.0 + h(floor(v / 2.0)) * 30.0)); vec3 day = mix(vec3(0.80, 0.86, 1.0), vec3(0.95, 0.90, 1.0), u.y); day = mix(day, vec3(0.62, 0.96, 0.88), clamp(s.g * 0.55, 0.0, 0.75)); day = mix(day, vec3(0.78, 0.66, 1.0), clamp(s.b * 0.35, 0.0, 0.7));
	COLOR = vec4(mix(c + s * 0.80 + st * 0.75 * (1.0 - u.y), day, light), 1.0); }""",
	"dusk": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(float p) { return fract(sin(p * 127.1) * 43758.5453); }
float n(float p) { float i = floor(p); float f = fract(p); return mix(h(i), h(i + 1.0), f * f * (3.0 - 2.0 * f)); }
void vertex() { v = VERTEX + from; }
void fragment() { float t0 = TIME * anim * 0.3; vec2 u = vec2(v.x / all.x, max(0.0, (v.y - all.y + 240.0) / 300.0)); float y = 0.35 * clamp(v.y / (all.y - 240.0), 0.0, 1.0) + u.y / 0.62 * 0.65; vec3 a = mix(vec3(0.050, 0.070, 0.200), vec3(0.30, 0.52, 0.76), light); vec3 b = mix(vec3(0.42, 0.16, 0.42), vec3(0.96, 0.78, 0.62), light); vec3 d = mix(vec3(1.0, 0.47, 0.20), vec3(1.0, 0.62, 0.36), light);
	vec3 c = mix(a, b, smoothstep(0.0, 0.62, y)); c = mix(c, d, smoothstep(0.5, 1.0, y)); vec2 q = (v - vec2(all.x * 0.76, all.y - 126.0)) / 420.0; float r = length(q);
	c = mix(c, vec3(1.0, 0.86, 0.60), smoothstep(0.118, 0.114, r) * step(0.34, fract(q.y * 26.0 + 0.5 + t0 * 0.2) + smoothstep(0.02, -0.10, q.y))); c += d * exp(-r * 5.0) * 0.32;
	for (int i = 0; i < 3; i++) { float k = float(i); float x = v.x / (34.0 + 22.0 * k); float t = 0.50 - 0.05 * k - 0.20 * pow(n(floor(x) * 1.7 + k * 31.0), 3.0) * (0.45 + 0.4 * k) + 0.045 * k * 2.0; float sp = 1.0 - smoothstep(0.02, 0.10, abs(fract(x) - 0.5)); t -= sp * 0.07 * step(0.72, h(floor(x) + k * 9.0)); 
		vec3 m = mix(c, mix(vec3(0.045, 0.040, 0.115), vec3(0.34, 0.28, 0.42), light), 0.42 + 0.26 * k); if (u.y > t) { c = m; float w = step(0.80, h(floor(v.x / 5.0) + floor(v.y / 7.0) * 57.0 + k)); c += vec3(1.0, 0.76, 0.42) * w * 0.30 * step(t + 0.02, u.y) * (1.0 - 0.6 * light); } }
	float g = smoothstep(0.62, 0.9, u.y); c = mix(c, mix(vec3(0.050, 0.055, 0.110), vec3(0.62, 0.56, 0.60), light), g * 0.9); float l = smoothstep(0.985, 1.0, sin((u.x - 0.5) / max(0.02, u.y - 0.55) * 9.0 + t0 * 0.5)) * step(0.60, u.y); c += d * l * 0.35; COLOR = vec4(c, 1.0); }""",
	"midnight_stars": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim * 0.7; vec2 u = v / all;
	vec3 dark_bg = mix(vec3(0.045, 0.058, 0.095), vec3(0.09, 0.12, 0.20), u.y);
	vec3 day_bg = mix(vec3(0.86, 0.90, 0.97), vec3(0.76, 0.83, 0.94), u.y);
	vec2 id = floor(v / 4.0); float st = step(0.994, h(id)) * (0.45 + 0.55 * sin(t + h(id) * 40.0));
	float moon = exp(-length((u - vec2(0.88, 0.14)) * vec2(1.4, 1.0)) * 5.0);
	vec3 c = dark_bg + vec3(0.55, 0.74, 1.0) * (st * 0.65 + moon * 0.12);
	COLOR = vec4(mix(c, day_bg + vec3(1.0) * moon * 0.12, light), 1.0); }""",
	"abyss_ocean": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim * 0.4; vec2 u = v / all;
	vec3 d = mix(vec3(0.03, 0.24, 0.34), vec3(0.01, 0.05, 0.11), pow(u.y, 0.8));
	vec3 l = mix(vec3(0.52, 0.88, 0.94), vec3(0.18, 0.56, 0.68), u.y);
	float ray = pow(max(0.0, sin((u.x - 0.5) * 14.0 + u.y * 4.0 + t * 0.6)), 5.0) * (1.0 - u.y);
	vec2 b = vec2(v.x * 0.025, v.y * 0.025 + t * 0.9);
	vec2 bf = fract(b) - 0.5; vec2 bi = floor(b);
	float pick = step(0.92, h(bi));
	float pl = pick * smoothstep(0.18, 0.0, length(bf)) * (0.4 + 0.6 * sin(t * 2.8 + h(bi) * 30.0));
	vec3 c = mix(d, l, light) + vec3(0.28, 0.95, 0.88) * (ray * 0.20 + pl * 0.48);
	COLOR = vec4(c, 1.0); }""",
	"outrun_grid": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim * 0.65; vec2 u = v / all; float hy = 0.52;
	vec3 sky = mix(vec3(0.06, 0.02, 0.16), vec3(0.45, 0.06, 0.38), smoothstep(0.0, hy, u.y));
	vec2 q = (u - vec2(0.5, hy - 0.06)) * vec2(all.x / all.y, 1.0); float sr = length(q);
	float sun = smoothstep(0.20, 0.19, sr) * step(0.22, fract(q.y * 20.0 + t * 0.25) + smoothstep(0.02, -0.05, q.y));
	sky = mix(sky, mix(vec3(1.0, 0.84, 0.25), vec3(1.0, 0.18, 0.58), smoothstep(-0.18, 0.18, q.y)), sun);
	sky += vec3(1.0, 0.25, 0.62) * exp(-sr * 5.0) * 0.45;
	vec3 c = sky;
	if (u.y > hy) {
		float dy = max(0.008, u.y - hy); float gx = (u.x - 0.5) / dy; float gz = 0.22 / dy + t;
		float line = max(smoothstep(0.92, 1.0, abs(cos(gx * 2.4))), smoothstep(0.90, 1.0, abs(cos(gz * 3.1416))));
		c = mix(vec3(0.04, 0.01, 0.10), vec3(0.16, 0.03, 0.28), exp(-dy * 5.0));
		c += mix(vec3(0.12, 0.92, 1.0), vec3(1.0, 0.22, 0.68), smoothstep(0.0, 0.4, dy)) * line * (0.45 + 0.55 * exp(-dy * 3.0));
	}
	vec3 day = mix(vec3(0.98, 0.82, 0.92), vec3(0.76, 0.90, 1.0), u.y);
	COLOR = vec4(mix(c, mix(day, c, 0.28), light), 1.0); }""",
	"cosmos_nebula": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim * 0.12; vec2 u = v / all;
	float f1 = n(u * 3.4 + vec2(t, -t * 0.6)); float f2 = n(u * 7.2 - vec2(t * 0.7, t) + f1 * 1.8);
	vec3 c = vec3(0.03, 0.03, 0.09) + vec3(0.28, 0.14, 0.52) * f1 * 0.55 + vec3(0.10, 0.46, 0.72) * f2 * 0.42;
	c += vec3(0.95, 0.42, 0.68) * smoothstep(0.62, 0.95, f1 * f2 * 1.8) * 0.42;
	vec2 id = floor(v / 3.0); float st = step(0.995, h(id)) * (0.4 + 0.6 * sin(TIME * anim * 2.2 + h(id) * 50.0));
	c += vec3(1.0, 0.96, 0.86) * st * 0.95;
	vec3 day = mix(vec3(0.90, 0.90, 0.98), vec3(0.84, 0.92, 0.99), u.y) + vec3(0.98, 0.85, 0.95) * f1 * 0.15;
	COLOR = vec4(mix(c, day, light), 1.0); }""",
	"aqua_aero": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim * 0.4; vec2 u = v / all;
	vec3 sky_l = mix(vec3(0.24, 0.72, 0.98), vec3(0.76, 0.96, 0.82), smoothstep(0.0, 1.0, u.y));
	vec3 sky_d = mix(vec3(0.05, 0.18, 0.34), vec3(0.06, 0.34, 0.38), u.y);
	vec3 c = mix(sky_d, sky_l, light);
	float w1 = smoothstep(0.02, -0.02, u.y - (0.62 + 0.06 * sin(u.x * 5.0 + t)));
	float w2 = smoothstep(0.02, -0.02, u.y - (0.76 + 0.05 * cos(u.x * 6.0 - t * 0.8)));
	c = mix(c, mix(vec3(0.10, 0.52, 0.62), vec3(0.45, 0.88, 0.52), light), w1 * 0.32);
	c = mix(c, vec3(0.92, 1.0, 1.0), w2 * 0.16);
	for (int i = 0; i < 4; i++) { float fi = float(i); vec2 bp = vec2(fract(0.18 + fi * 0.23 + t * 0.03), fract(0.75 - fi * 0.19 - t * 0.04)); float d = length((u - bp) * vec2(all.x / all.y, 1.0)); c += vec3(0.75, 0.98, 1.0) * smoothstep(0.10, 0.01, d) * 0.22; }
	COLOR = vec4(c, 1.0); }""",
	"cyber_rain": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim; vec2 u = v / all;
	vec3 bg = mix(vec3(0.04, 0.02, 0.10), vec3(0.10, 0.03, 0.18), u.y);
	float col = floor(v.x / 10.0); float sp = 0.6 + h(vec2(col, 1.0)) * 1.4;
	float drop = fract(v.y / 180.0 - t * sp * 0.7 + h(vec2(col, 9.0)));
	float streak = step(0.84, h(vec2(col, 3.0))) * smoothstep(0.0, 0.12, drop) * smoothstep(0.42, 0.12, drop) * step(0.72, fract(v.x / 10.0));
	vec3 rain_col = mix(vec3(1.0, 0.18, 0.56), vec3(0.13, 0.85, 0.98), step(0.5, h(vec2(col, 5.0))));
	vec3 c = bg + rain_col * streak * 0.65 + vec3(0.13, 0.85, 0.98) * exp(-abs(u.y - 0.88) * 5.0) * 0.18;
	COLOR = vec4(mix(c, mix(vec3(0.92, 0.90, 0.98), c, 0.25), light), 1.0); }""",
	"grimoire_ember": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim * 0.55; vec2 u = v / all;
	vec3 bg_d = mix(vec3(0.09, 0.06, 0.045), vec3(0.18, 0.09, 0.04), pow(u.y, 1.3));
	vec3 bg_l = mix(vec3(0.88, 0.81, 0.66), vec3(0.76, 0.65, 0.48), u.y);
	vec2 q = vec2(v.x * 0.06, v.y * 0.06 + t * 2.4); vec2 qi = floor(q); vec2 qf = fract(q) - 0.5;
	float soft_dot = smoothstep(0.24, 0.02, length(qf));
	float emb = step(0.955, h(qi)) * soft_dot * (0.45 + 0.55 * sin(t * 6.0 + h(qi) * 20.0));
	vec3 c = mix(bg_d, bg_l, light) + vec3(1.0, 0.68, 0.22) * emb * (1.0 - 0.5 * light);
	COLOR = vec4(c, 1.0); }""",
	"nouveau_glass": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim * 0.25; vec2 u = v / all;
	float ray = 0.5 + 0.5 * sin(atan(u.y - 0.0, u.x - 0.5) * 14.0 + t);
	vec3 l = mix(vec3(0.22, 0.52, 0.40), vec3(0.92, 0.84, 0.60), ray * 0.5 + u.y * 0.3);
	vec3 d = mix(vec3(0.06, 0.18, 0.16), vec3(0.28, 0.20, 0.09), ray * 0.45 + u.y * 0.35);
	COLOR = vec4(mix(d, l, light), 1.0); }""",
	"ukiyoe_wave": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim * 0.35; vec2 u = v / all;
	vec3 l = mix(vec3(0.95, 0.90, 0.78), vec3(0.84, 0.74, 0.60), u.y);
	vec3 d = mix(vec3(0.08, 0.13, 0.24), vec3(0.16, 0.22, 0.34), u.y);
	vec3 c = mix(d, l, light);
	float sun = smoothstep(0.11, 0.105, length((u - vec2(0.82, 0.26)) * vec2(all.x / all.y, 1.0)));
	c = mix(c, vec3(0.76, 0.24, 0.18), sun * 0.85);
	float w = 0.86 + 0.03 * sin(u.x * 16.0 + t) + 0.015 * cos(u.x * 32.0 - t * 1.4);
	c = mix(c, mix(vec3(0.12, 0.24, 0.42), vec3(0.16, 0.30, 0.50), light), step(w, u.y));
	c = mix(c, vec3(0.96, 0.93, 0.86), smoothstep(0.014, 0.0, abs(u.y - w)) * 0.7);
	COLOR = vec4(c, 1.0); }""",
	"nord_snow": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim * 0.5; vec2 u = v / all;
	vec3 c = mix(mix(vec3(0.15, 0.18, 0.24), vec3(0.22, 0.28, 0.36), u.y), mix(vec3(0.85, 0.89, 0.94), vec3(0.78, 0.84, 0.91), u.y), light);
	vec2 q = vec2(v.x * 0.025 + sin(v.y * 0.01 + t) * 0.4, v.y * 0.025 - t * 1.6);
	float fl = step(0.985, h(floor(q))) * smoothstep(0.32, 0.08, length(fract(q) - 0.5));
	c = mix(c, vec3(0.95, 0.98, 1.0), fl * 0.65);
	COLOR = vec4(c, 1.0); }""",
	"candy_swirl": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim * 0.35; vec2 u = v / all;
	float s = sin(u.x * 6.0 + u.y * 4.0 + t + sin(u.y * 5.0 - t) * 0.8) * 0.5 + 0.5;
	vec3 l = mix(vec3(1.0, 0.78, 0.88), vec3(0.78, 0.96, 0.90), s);
	vec3 d = mix(vec3(0.26, 0.12, 0.34), vec3(0.18, 0.28, 0.44), s);
	COLOR = vec4(mix(d, l, light), 1.0); }""",
	"voxel_sky": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim * 0.4; vec2 p = floor(v / 12.0); vec2 u = v / all;
	float cl = step(0.64, h(vec2(floor((p.x + t * 2.0) / 5.0), floor(p.y / 2.0)))) * step(u.y, 0.45);
	vec3 l = mix(mix(vec3(0.42, 0.68, 0.98), vec3(0.68, 0.85, 1.0), u.y), vec3(0.98, 0.99, 1.0), cl * 0.82);
	float em = step(0.97, h(vec2(p.x, floor(p.y + t * 3.0))));
	vec3 d = mix(vec3(0.09, 0.09, 0.12), vec3(0.20, 0.11, 0.09), u.y) + vec3(1.0, 0.48, 0.12) * em * 0.55;
	COLOR = vec4(mix(d, l, light), 1.0); }""",
	"radar_grid": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim * 0.9; vec2 u = v / all; vec2 q = (u - 0.5) * vec2(all.x / all.y, 1.0);
	float ang = atan(q.y, q.x); float sweep = fract((ang + t) / 6.2832);
	float beam = pow(sweep, 7.0) * 0.35;
	float grid = max(smoothstep(0.95, 1.0, abs(cos(v.x * 0.06))), smoothstep(0.95, 1.0, abs(cos(v.y * 0.06))));
	float ring = smoothstep(0.008, 0.0, abs(fract(length(q) * 3.2) - 0.5));
	vec3 d = vec3(0.02, 0.06, 0.04) + vec3(0.22, 1.0, 0.52) * (grid * 0.12 + ring * 0.16 + beam);
	vec3 l = vec3(0.84, 0.89, 0.84) + vec3(0.10, 0.45, 0.24) * (grid * 0.15 + beam * 0.4);
	COLOR = vec4(mix(d, l, light), 1.0); }""",
	"klimt_gold": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim * 0.35; vec2 u = v / all;
	vec3 base_d = mix(vec3(0.085, 0.075, 0.065), vec3(0.11, 0.095, 0.078), smoothstep(0.0, 1.0, u.y));
	vec3 base_l = mix(vec3(0.92, 0.88, 0.80), vec3(0.87, 0.82, 0.72), smoothstep(0.0, 1.0, u.y));
	vec3 c = mix(base_d, base_l, light);
	float sheen = smoothstep(0.45, 0.0, abs(u.x * 0.6 + u.y * 0.8 - (0.5 + 0.14 * sin(t))));
	c += vec3(0.82, 0.68, 0.36) * sheen * mix(0.07, 0.045, light);
	vec2 tile = floor(v / 56.0); vec2 tf = fract(v / 56.0);
	float pick = h(tile);
	float sq = step(0.89, pick) * step(0.16, tf.x) * step(tf.x, 0.42) * step(0.16, tf.y) * step(tf.y, 0.42);
	float glint = 0.5 + 0.5 * sin(pick * 24.0 + t * 1.4);
	c = mix(c, vec3(0.82, 0.68, 0.34), sq * (0.14 + 0.14 * glint));
	float em = step(0.955, h(tile + 13.0)) * step(0.62, tf.x) * step(tf.x, 0.82) * step(0.62, tf.y) * step(tf.y, 0.82);
	c = mix(c, vec3(0.18, 0.44, 0.34), em * 0.25);
	COLOR = vec4(c, 1.0); }""",
	"starry_swirl": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim * 0.45; vec2 u = v / all;
	float w = sin(u.x * 9.0 + sin(u.y * 7.0 + t) * 1.4) + cos(u.y * 11.0 - sin(u.x * 6.0 - t * 0.8) * 1.5);
	float band = 0.5 + 0.5 * sin(w * 2.4 + t * 0.5);
	vec3 d = mix(vec3(0.05, 0.10, 0.26), vec3(0.18, 0.38, 0.68), band);
	vec3 l = mix(vec3(0.70, 0.80, 0.96), vec3(0.92, 0.94, 0.98), band);
	vec3 c = mix(d, l, light);
	float r1 = length((u - vec2(0.86, 0.16)) * vec2(all.x / all.y, 1.0));
	float halo = 0.5 + 0.5 * sin(r1 * 55.0 - t * 2.0);
	c += vec3(1.0, 0.86, 0.32) * exp(-r1 * 4.5) * (0.45 + 0.25 * halo);
	float r2 = length((u - vec2(0.18, 0.22)) * vec2(all.x / all.y, 1.0));
	c += vec3(0.98, 0.90, 0.48) * exp(-r2 * 7.0) * 0.45;
	COLOR = vec4(c, 1.0); }""",
	"infinity_dots": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim * 0.35; vec2 u = v / all;
	vec2 g = v / 52.0; vec2 gi = floor(g); vec2 gf = fract(g) - 0.5;
	float edge_w = smoothstep(0.18, 0.58, max(abs(u.x - 0.5) * 1.15, abs(u.y - 0.5) * 1.25));
	float r = (0.07 + 0.14 * edge_w) * (0.9 + 0.1 * sin(gi.x * 0.8 + gi.y * 0.6 + t));
	float m = smoothstep(r + 0.03, r - 0.03, length(gf));
	vec3 l = mix(vec3(0.95, 0.92, 0.87), vec3(0.78, 0.22, 0.19), m * 0.72);
	vec3 d = mix(vec3(0.10, 0.07, 0.13), vec3(0.91, 0.62, 0.68), m * 0.55);
	COLOR = vec4(mix(d, l, light), 1.0); }""",
	"sacred_geometry": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
void vertex() { v = VERTEX + from; }
void fragment() { float t = TIME * anim * 0.2; vec2 u = v / all; vec2 q = (u - 0.5) * vec2(all.x / all.y, 1.0);
	float r = length(q); float ring = smoothstep(0.012, 0.0, abs(fract(r * 5.0 - t * 0.2) - 0.5));
	vec3 l = mix(vec3(0.95, 0.91, 0.84), vec3(0.76, 0.84, 0.94), smoothstep(0.0, 0.6, r));
	l = mix(l, vec3(0.92, 0.58, 0.42), smoothstep(0.02, -0.02, q.x) * 0.18);
	l += vec3(0.96, 0.84, 0.46) * ring * 0.35;
	vec3 d = mix(vec3(0.11, 0.10, 0.19), vec3(0.24, 0.20, 0.38), smoothstep(0.0, 0.7, r)) + vec3(0.96, 0.72, 0.42) * ring * 0.28;
	COLOR = vec4(mix(d, l, light), 1.0); }""",
	"nighthawks": """shader_type canvas_item; render_mode unshaded; uniform vec2 all = vec2(1400.0, 900.0); uniform float light = 0.0; uniform float anim = 1.0; varying vec2 v; uniform vec2 from = vec2(0.0);
void vertex() { v = VERTEX + from; }
void fragment() { vec2 u = v / all;
	vec3 d = mix(vec3(0.075, 0.125, 0.13), vec3(0.105, 0.165, 0.165), u.y);
	vec3 l = mix(vec3(0.90, 0.87, 0.80), vec3(0.84, 0.80, 0.72), u.y);
	float sun = smoothstep(0.28, 0.0, abs((u.x * 0.7 + u.y * 0.55) - 0.44)) * smoothstep(0.0, 0.12, u.x);
	d += vec3(0.90, 0.72, 0.40) * sun * 0.11;
	l += vec3(0.96, 0.84, 0.54) * sun * 0.14;
	COLOR = vec4(mix(d, l, light), 1.0); }"""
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
	m.set_shader_parameter("anim", 1.0 if animate else 0.0)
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
		"grimoire": return Color.html("2a1d14") if not light else Color.html("dfd0b0")
		"porthole": return Color.html("0a202c") if not light else Color.html("3d6878")
		"outrun": return Color.html("1a0a2e") if not light else Color.html("e8d2f4")
		"nouveau": return Color.html("182c24") if not light else Color.html("d8e3d0")
		"radar": return Color.html("08140d") if not light else Color.html("cfdbd0")
		"ukiyoe": return Color.html("182436") if not light else Color.html("ece2cc")
		"aero": return Color.html("0b2538") if not light else Color.html("d8eef8")
		"clockwork": return Color.html("221810") if not light else Color.html("d8c4a0")
		"cosmos": return Color.html("090b1d") if not light else Color.html("dfe4f5")
		"zine": return Color.html("1a191a") if not light else Color.html("f0ebe0")
		"klimt": return Color.html("1d160c") if not light else Color.html("ebdeb4")
		"vangogh": return Color.html("0d1834") if not light else Color.html("dce4f4")
		"mondrian": return Color.html("141416") if not light else Color.html("faf8f2")
		"kusama": return Color.html("150b20") if not light else Color.html("ffdc3a")
		"hilma": return Color.html("1e1a2e") if not light else Color.html("f2e8d6")
		"hopper": return Color.html("112222") if not light else Color.html("e6dbc2")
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
			var spots: Array[Vector2] = []
			for i in int(s.x / 58.0):
				if t > 25.0:
					spots.append(Vector2(30 + i * 58.0, (t - 12.0) * (0.35 + 0.3 * (i % 2))))
				if b > 25.0:
					spots.append(Vector2(50 + i * 58.0, s.y - (b - 12.0) * (0.35 + 0.3 * (i % 2))))
			for i in spots.size():
				var q := spots[i]
				if true:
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
		"slate":
			_ring(ci, p.grow(1.5), Color(acc, 0.35), 1.5, 14)
			if b > 16:
				var tog := Rect2(s.x - r - 64, p.end.y + 3, 56, b - 6)
				_box(ci, tog, Color(tab, 0.65), 6, Color(line, 0.4), 1)
				_in(ci, f, tog.get_center().x, tog.position.y, tog.size.y, "LIGHT" if not light else "DARK", 9, Color(txt, 0.8), 1)
				hits.append([tog, "toggle_dark", "Toggle Light / Dark"])
		"grimoire":
			_grimoire(ci, s, p, pal, light, title)
		"porthole":
			_porthole(ci, s, p, pal, light, title)
		"outrun":
			_outrun(ci, s, p, pal, light, title)
		"nouveau":
			_nouveau(ci, s, p, pal, light, title)
		"radar":
			_radar(ci, s, p, pal, light, title)
		"ukiyoe":
			_ukiyoe(ci, s, p, pal, light, title)
		"aero":
			_aero(ci, s, p, pal, light, title)
		"clockwork":
			_clockwork(ci, s, p, pal, light, title)
		"cosmos":
			_cosmos(ci, s, p, pal, light, title)
		"zine":
			_zine(ci, s, p, pal, light, title)
		"klimt":
			_klimt(ci, s, p, pal, light, title)
		"vangogh":
			_vangogh(ci, s, p, pal, light, title)
		"mondrian":
			_mondrian(ci, s, p, pal, light, title)
		"kusama":
			_kusama(ci, s, p, pal, light, title)
		"hilma":
			_hilma(ci, s, p, pal, light, title)
		"hopper":
			_hopper(ci, s, p, pal, light, title)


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
		"grimoire":
			# Subtle flickering candlelight glow beside left & right margins
			var tt := float(live.get("t", 0.0))
			for i in 2:
				var cx := p.position.x * 0.5 if i == 0 else p.end.x + (s.x - p.end.x) * 0.5
				var cy := p.position.y + 42.0
				var fl := 0.86 + 0.14 * sin(tt * 5.2 + i * 2.1)
				ci.draw_circle(Vector2(cx, cy), 14.0 * fl, Color(1.0, 0.72, 0.32, 0.16), true, -1.0, true)
				ci.draw_circle(Vector2(cx, cy), 3.6 * fl, Color(1.0, 0.90, 0.56, 0.78), true, -1.0, true)
		"porthole":
			# Tiny bioluminescent jellyfish gliding softly across bottom margin + subtle sonar ring
			var tt := float(live.get("t", 0.0))
			var ping_age := tt - float(live.get("ping_t", -99.0))
			if ping_age >= 0.0 and ping_age < 1.8:
				var rr := 18.0 + ping_age * 160.0
				var c0 := Vector2(s.x * 0.5, p.end.y + b * 0.5)
				ci.draw_arc(c0, rr, 0, TAU, 48, Color(0.28, 0.96, 0.88, (1.0 - ping_age / 1.8) * 0.45), 1.8, true)
			if b > 26:
				for i in 2:
					var jx := fposmod(s.x * (0.28 + i * 0.42) + tt * (9.0 + i * 4.0), s.x + 60.0) - 30.0
					var jy := p.end.y + b * 0.52 + sin(tt * 1.4 + i * 2.2) * 5.0
					var bell := 6.5 - i * 1.2 + sin(tt * 2.8 + i) * 1.2
					ci.draw_arc(Vector2(jx, jy), bell, PI, TAU, 16, Color(0.35, 0.94, 0.88, 0.65), 1.8, true)
					ci.draw_circle(Vector2(jx, jy - 1.5), bell * 0.72, Color(0.35, 0.94, 0.88, 0.16), true, -1.0, true)
					for k in 3:
						var tx_j := jx + (k - 1) * 3.2
						ci.draw_line(Vector2(tx_j, jy), Vector2(tx_j + sin(tt * 3.0 + k + i) * 2.4, jy + 10.0), Color(0.35, 0.94, 0.88, 0.38), 1.0, true)
		"outrun":
			var tt := float(live.get("t", 0.0))
			if b > 28:
				for i in 12:
					var bw := 6.0 + 14.0 * absf(sin(tt * 2.8 + i * 0.7 + ink * 0.02)) * (1.2 if bool(live["writes"]) else 0.7)
					ci.draw_rect(Rect2(p.position.x + 12 + i * 10.0, s.y - 8 - bw, 6, bw), Color.html("ff3ea5").lerp(Color.html("2be8ff"), i / 11.0))
		"radar":
			var tt := float(live.get("t", 0.0))
			var ping_age := tt - float(live.get("ping_t", -99.0))
			if b > 28:
				var sc := Vector2(p.position.x + 28, p.end.y + b * 0.5)
				ci.draw_circle(sc, 19, Color(0.05, 0.14, 0.09, 0.85), true, -1.0, true)
				ci.draw_arc(sc, 19, 0, TAU, 28, acc, 1.4, true)
				ci.draw_line(sc, sc + Vector2.from_angle(tt * 2.2) * 18.0, acc, 2.0, true)
				var bx := sc + Vector2.from_angle(1.1) * 11.0
				ci.draw_circle(bx, 2.6, Color(acc, 0.5 + 0.5 * sin(tt * 5.0)), true, -1.0, true)
			if ping_age >= 0.0 and ping_age < 1.5:
				ci.draw_arc(pen, ping_age * 110.0, 0, TAU, 36, Color(acc, (1.0 - ping_age / 1.5) * 0.55), 2.0, true)
		"nouveau":
			# Tiny golden dragonfly drifting gently along bottom margin
			var tt := float(live.get("t", 0.0))
			if b > 22:
				var df_x := fposmod(s.x * 0.18 + tt * 16.0, maxf(100.0, p.size.x)) + p.position.x
				var df_y := p.end.y + b * 0.5 + sin(tt * 1.8) * 4.0
				var wf := sin(tt * 18.0) * 3.0
				var dg := Color("c6a664") if light else Color("d6b978")
				ci.draw_line(Vector2(df_x - 8, df_y), Vector2(df_x + 4, df_y), dg, 1.4, true)
				ci.draw_line(Vector2(df_x + 1, df_y), Vector2(df_x - 2, df_y - 6.0 - wf * 0.3), Color(dg, 0.55), 1.2, true)
				ci.draw_line(Vector2(df_x + 1, df_y), Vector2(df_x - 2, df_y + 5.0 + wf * 0.3), Color(dg, 0.42), 1.1, true)
				ci.draw_circle(Vector2(df_x + 4.5, df_y), 1.5, dg, true, -1.0, true)
		"clockwork":
			var ang := ink * 0.015 + float(live.get("t", 0.0)) * 0.22
			var specs: Array = [
				[Vector2(p.position.x + 14.0, p.position.y - 12.0), 11.0, 8, 1.0, Color.html("c89442")],
				[Vector2(p.end.x - 14.0, p.position.y - 12.0), 11.0, 8, -1.0, Color.html("a86634")],
				[Vector2(p.position.x + 16.0, p.end.y + 14.0), 14.0, 10, -0.8, Color.html("c89442")],
				[Vector2(p.end.x - 16.0, p.end.y + 14.0), 14.0, 10, 0.8, Color.html("d8a246")]
			]
			for sp: Array in specs:
				_gear(ci, sp[0], sp[1], sp[2], ang * float(sp[3]), sp[4])
			# Quiet swinging brass pendulum at bottom-center
			if b > 26:
				var pivot := Vector2(s.x * 0.5, p.end.y + 2.0)
				var swing := sin(float(live.get("t", 0.0)) * 2.1) * 0.58
				var bob := pivot + Vector2(sin(swing) * 28.0, cos(swing) * (b - 14.0))
				ci.draw_line(pivot, bob, Color.html("c89442"), 1.6, true)
				ci.draw_circle(bob, 6.5, Color.html("d8a246"), true, -1.0, true)
				ci.draw_arc(bob, 6.5, 0, TAU, 18, Color.html("4a3218"), 1.0, true)
		"cosmos":
			var tt := float(live.get("t", 0.0))
			if b > 26:
				var oc := Vector2(s.x * 0.5, p.end.y + b * 0.5)
				for i in 3:
					var rad := 10.0 + i * 7.0
					var pl := oc + Vector2(cos(tt * (0.8 - i * 0.2) + i * 2.0) * rad * 2.4, sin(tt * (0.8 - i * 0.2) + i * 2.0) * rad * 0.65)
					ci.draw_circle(pl, 3.0 - i * 0.4, [Color.html("ffe29a"), Color.html("7ac4ff"), Color.html("d88cff")][i], true, -1.0, true)
		"ukiyoe":
			# Two tiny white cranes gliding peacefully along bottom horizon
			var tt := float(live.get("t", 0.0))
			if b > 28:
				var ink_c := Color.html("f6f0e4") if not light else Color.html("1e2836")
				for i in 2:
					var cx_u := fposmod(s.x * (0.25 + i * 0.14) + tt * (12.0 + i * 2.5), s.x + 80.0) - 40.0
					var cy_u := p.end.y + 18.0 + i * 10.0 + sin(tt * 1.4 + i) * 3.0
					var flap := sin(tt * 3.2 + i * 1.6) * 4.5
					ci.draw_polyline(PackedVector2Array([Vector2(cx_u - 9, cy_u - flap), Vector2(cx_u, cy_u + 1.5), Vector2(cx_u + 9, cy_u - flap)]), ink_c, 1.6, true)
		"aero":
			var tt := float(live.get("t", 0.0))
			if b > 24:
				for i in 5:
					var bx := fposmod(s.x * (0.1 + i * 0.2) + sin(tt * 0.7 + i) * 24.0, s.x)
					var by := p.end.y + b * 0.5 + cos(tt * 1.1 + i * 1.7) * 6.0
					ci.draw_circle(Vector2(bx, by), 7.0, Color(0.55, 0.92, 1.0, 0.28), true, -1.0, true)
					ci.draw_arc(Vector2(bx, by), 7.0, 0, TAU, 18, Color(1, 1, 1, 0.6), 1.0, true)
		"klimt":
			# Soft twinkling gold dust specks near corners
			var tt := float(live.get("t", 0.0))
			for i in 5:
				var sx := p.position.x + (i + 0.5) * p.size.x / 5.0
				var sy := p.position.y - 12.0 if i % 2 == 0 else p.end.y + 12.0
				var gl := 0.25 + 0.75 * absf(sin(tt * 1.1 + i * 1.7))
				ci.draw_circle(Vector2(sx, sy), 1.6 + 1.0 * gl, Color(0.84, 0.70, 0.36, 0.42 * gl), true, -1.0, true)
		"vangogh":
			# Soft shimmering starlight halo dots
			var tt := float(live.get("t", 0.0))
			for i in 4:
				var sc := Vector2(p.position.x + p.size.x * (0.18 + i * 0.22), p.position.y - 14.0)
				var rr := 4.5 + 1.8 * sin(tt * 1.2 + i * 1.5)
				ci.draw_arc(sc, rr, 0, TAU, 18, Color(0.90, 0.77, 0.38, 0.42), 1.1, true)
		"kusama":
			var tt := float(live.get("t", 0.0))
			var wr := 1.0 if bool(live.get("writes", false)) else 0.35
			for i in 4:
				var rx_k := p.position.x + 28.0 + i * 24.0
				var ry_k := p.end.y + b * 0.5
				var dr := 2.4 + 2.0 * absf(sin(tt * 1.6 + i * 0.9)) * wr
				ci.draw_circle(Vector2(rx_k, ry_k), dr, Color(acc, 0.45), true, -1.0, true)
		"hilma":
			# Twin opposing light/dark swans gliding softly along bottom margin
			var tt := float(live.get("t", 0.0))
			if b > 24:
				var sc_x := s.x * 0.5
				var sc_y := p.end.y + b * 0.56 + sin(tt * 0.9) * 2.0
				var off := 36.0 + sin(tt * 0.5) * 14.0
				# Dark swan (left, facing right)
				ci.draw_circle(Vector2(sc_x - off, sc_y + 2), 6.0, Color("2c2638"), true, -1.0, true)
				ci.draw_line(Vector2(sc_x - off + 4, sc_y + 1), Vector2(sc_x - off + 9, sc_y - 6), Color("2c2638"), 2.0, true)
				# Light swan (right, facing left)
				ci.draw_circle(Vector2(sc_x + off, sc_y + 2), 6.0, Color("f7f2e9"), true, -1.0, true)
				ci.draw_line(Vector2(sc_x + off - 4, sc_y + 1), Vector2(sc_x + off - 9, sc_y - 6), Color("f7f2e9"), 2.0, true)
		"hopper":
			# Delicate rising steam wisps above the tiny windowsill mug
			var tt := float(live.get("t", 0.0))
			if b > 26:
				for i in 2:
					var sx := p.position.x + 42.0 + i * 6.0
					var pts := PackedVector2Array()
					for k in 5:
						pts.append(Vector2(sx + sin(tt * 1.6 + k * 0.9 + i) * 2.5, p.end.y + b - 24.0 - k * 5.0))
					ci.draw_polyline(pts, Color(1, 0.95, 0.84, 0.34), 1.3, true)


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
		"grimoire", "clockwork":
			ci.draw_rect(e, acc)
			for i in ceili(s.y / 64.0):
				ci.draw_circle(Vector2(s.x - 10 if where == "left" else 10, 32 + i * 64.0), 2.5, Color(acc, 0.65), true, -1.0, true)
		"porthole", "aero":
			ci.draw_rect(e, Color(acc, 0.65))
		"outrun":
			ci.draw_rect(e.grow_individual(1, 0, 1, 0), Color.html("ff3ea5"))
		"ukiyoe":
			ci.draw_rect(e, Color.html("a83226"))
		"radar":
			ci.draw_rect(e, Color(acc, 0.8))
			for i in ceili(s.x / 20.0):
				ci.draw_rect(Rect2(i * 20.0, 0, 1, 6), Color(acc, 0.35))
		"zine":
			for i in ceili(s.y / 14.0):
				ci.draw_rect(Rect2(s.x - 4 if where == "left" else 0, i * 14.0, 4, 8), txt if i % 2 == 0 else acc)
		_:
			if side or where == "bottom":
				ci.draw_rect(e, Color(line, 0.5))


static func _gear(ci: CanvasItem, c: Vector2, r: float, teeth: int, ang: float, col: Color) -> void:
	var p := PackedVector2Array()
	for i in teeth * 4:
		var a := ang + i * TAU / (teeth * 4.0)
		var rr := r + (3.5 if (i % 4) in [1, 2] else 0.0)
		p.append(c + Vector2.from_angle(a) * rr)
	ci.draw_colored_polygon(p, col)
	ci.draw_circle(c, r * 0.42, Color(0.08, 0.06, 0.04, 0.85), true, -1.0, true)
	ci.draw_arc(c, r * 0.42, 0, TAU, 16, col.lightened(0.25), 1.4, true)


static func _grimoire(ci: Control, s: Vector2, p: Rect2, pal: Dictionary, light: bool, _title: String) -> void:
	# Clean leather & gilded hairline frame with crimson silk bookmark ribbon & quiet corner knotwork
	var gold := Color.html("c99846") if light else Color.html("d8b264")
	var bg := Color(0.12, 0.09, 0.06, 0.62) if not light else Color(0.88, 0.82, 0.70, 0.65)
	_fill(ci, s, p, bg)
	_ring(ci, p.grow(2), gold, 1.8, 10)
	_ring(ci, p.grow(6), Color(gold, 0.36), 1.0, 12)
	var knot := "<path d=\"M4 28V12A8 8 0 0 1 12 4H28\" fill=\"none\" stroke=\"%s\" stroke-width=\"1.4\"/><circle cx=\"11\" cy=\"11\" r=\"2.4\" fill=\"%s\" fill-opacity=\".7\"/>" % [_hx(gold), _hx(gold)]
	_svg(ci, "g_knot_tl%s" % light, Rect2(p.position - Vector2(6, 6), Vector2(30, 30)), 32, 32, knot)
	var knot_br := "<path d=\"M28 4V20A8 8 0 0 1 20 28H4\" fill=\"none\" stroke=\"%s\" stroke-width=\"1.4\"/><circle cx=\"21\" cy=\"21\" r=\"2.4\" fill=\"%s\" fill-opacity=\".7\"/>" % [_hx(gold), _hx(gold)]
	_svg(ci, "g_knot_br%s" % light, Rect2(p.end - Vector2(24, 24), Vector2(30, 30)), 32, 32, knot_br)
	# Crimson silk ribbon bookmark (click to save)
	var rib_x := p.position.x + 26.0
	var rib_r := Rect2(rib_x, 0, 14, p.position.y + 18)
	ci.draw_colored_polygon([Vector2(rib_x, 0), Vector2(rib_x + 14, 0), Vector2(rib_x + 14, p.position.y + 18), Vector2(rib_x + 7, p.position.y + 11), Vector2(rib_x, p.position.y + 18)], Color.html("8c2426"))
	hits.append([rib_r, "save", "Save Note"])
	# Quiet bottom wax seal icon (toggle dark)
	var b := s.y - p.end.y
	if b > 26:
		var seal_c := Vector2(p.end.x - 32.0, p.end.y + b * 0.5)
		ci.draw_circle(seal_c, 11.0, Color.html("8c2426"), true, -1.0, true)
		ci.draw_arc(seal_c, 8.2, 0, TAU, 18, Color(gold, 0.72), 1.0, true)
		hits.append([Rect2(seal_c - Vector2(13, 13), Vector2(26, 26)), "toggle_dark", "Toggle Light / Dark"])


static func _porthole(ci: Control, s: Vector2, p: Rect2, pal: Dictionary, light: bool, _title: String) -> void:
	# Refined dark-teal bathysphere bezel with tiny brass rivets & clickable circular sonar dial
	var acc := Color(pal["accent"], 1.0)
	var hull := Color.html("18323e") if not light else Color.html("527886")
	var brass := Color.html("c79a4b")
	_ring(ci, p.grow(3), hull, 4.0, 42)
	_ring(ci, p.grow(6), Color(brass, 0.65), 1.6, 45)
	for i in 10:
		var rx := p.position.x + (i + 0.5) * p.size.x / 10.0
		ci.draw_circle(Vector2(rx, p.position.y - 8), 1.8, Color(brass, 0.68), true, -1.0, true)
	var b := s.y - p.end.y
	if b > 26:
		var pg := Rect2(p.end.x - 42.0, p.end.y + b * 0.5 - 12.0, 24.0, 24.0)
		ci.draw_arc(pg.get_center(), 10.0, 0, TAU, 24, Color(acc, 0.65), 1.4, true)
		ci.draw_circle(pg.get_center(), 2.8, acc, true, -1.0, true)
		hits.append([pg, "ping", "Send Sonar Ping"])


static func _outrun(ci: Control, s: Vector2, p: Rect2, pal: Dictionary, light: bool, title: String) -> void:
	var pink := Color.html("ff2e9c")
	var cyan := Color.html("2be8ff")
	for i in 3:
		_cut_ring(ci, p.grow(2.0 + i * 2.0), 18, Color(pink if i == 0 else cyan, [0.95, 0.35, 0.15][i]), 2.0)
	var b := s.y - p.end.y
	if b > 24:
		var f := font("Righteous.ttf")
		_in(ci, f, s.x * 0.5, p.end.y, b, title.to_upper(), 15, Color.html("ffda6b") if not light else pink, 1, p.size.x * 0.4)
		var fx_b := Rect2(p.end.x - 100, p.end.y + 9, 86, b - 18)
		_box(ci, fx_b, Color(pink, 0.25), 4, cyan, 1)
		_in(ci, f, fx_b.get_center().x, fx_b.position.y, fx_b.size.y, "VHS FX", 10, Color.WHITE if not light else Color.html("241038"), 1)
		hits.append([fx_b, "fx_toggle", "Toggle Page Shader"])


static func _nouveau(ci: Control, s: Vector2, p: Rect2, _pal: Dictionary, light: bool, _title: String) -> void:
	# Belle Époque: serene sage/alabaster mat, delicate golden aureole peeking at top, slender iris & poppy stems on sides
	var gold := Color.html("c6a664") if light else Color.html("d6b978")
	var sage := Color.html("7d967d") if light else Color.html("587a62")
	var rose := Color.html("b4707c") if light else Color.html("c0808e")
	_ring(ci, p.grow(2), gold, 1.8, 28)
	_ring(ci, p.grow(6), Color(sage, 0.60), 1.2, 32)
	if p.position.y > 26:
		var hx := s.x * 0.5
		var halo_svg := "<path d=\"M24 52A116 46 0 0 1 256 52\" fill=\"%s\" fill-opacity=\".14\" stroke=\"%s\" stroke-width=\"1.8\"/><path d=\"M46 52A94 34 0 0 1 234 52\" fill=\"none\" stroke=\"%s\" stroke-opacity=\".55\" stroke-width=\"1\"/><circle cx=\"140\" cy=\"10\" r=\"3.2\" fill=\"%s\"/><circle cx=\"116\" cy=\"14\" r=\"1.8\" fill=\"%s\"/><circle cx=\"164\" cy=\"14\" r=\"1.8\" fill=\"%s\"/>" % [_hx(sage), _hx(gold), _hx(rose), _hx(gold), _hx(rose), _hx(rose)]
		_svg(ci, "belle_halo%s" % light, Rect2(hx - 140, p.position.y - 46, 280, 52), 280, 52, halo_svg)
	if p.position.x > 24:
		var stem_svg := "<path d=\"M18 280C10 210 26 140 16 70C12 42 18 20 18 10\" fill=\"none\" stroke=\"%s\" stroke-width=\"1.5\" stroke-linecap=\"round\"/><path d=\"M18 18C10 28 8 42 18 48C28 42 26 28 18 18Z\" fill=\"%s\" fill-opacity=\".55\" stroke=\"%s\" stroke-width=\"1\"/><path d=\"M16 128C6 118 4 104 14 96C20 108 20 120 16 128Z\" fill=\"%s\" fill-opacity=\".45\"/><path d=\"M18 214C28 202 30 186 20 176C14 188 14 202 18 214Z\" fill=\"%s\" fill-opacity=\".45\"/><circle cx=\"18\" cy=\"10\" r=\"3.5\" fill=\"%s\"/>" % [_hx(sage), _hx(rose), _hx(gold), _hx(sage), _hx(sage), _hx(gold)]
		_svg(ci, "belle_stem%s" % light, Rect2(4, p.position.y + 18, 34, maxf(120.0, p.size.y - 36)), 36, 280, stem_svg)
		_svg(ci, "belle_stem_r%s" % light, Rect2(p.end.x + 4, p.position.y + 18, 34, maxf(120.0, p.size.y - 36)), 36, 280, stem_svg)


static func _radar(ci: Control, s: Vector2, p: Rect2, pal: Dictionary, light: bool, title: String) -> void:
	var acc := Color(pal["accent"], 1.0)
	_cut_ring(ci, p.grow(2), 14, acc, 2.0)
	var b := s.y - p.end.y
	if b > 26:
		var f := font("Orbitron.ttf")
		_in(ci, f, p.position.x + 62, p.end.y, b, "SECTOR %02d  ·  %s" % [int(info["at"]), title.to_upper()], 11, acc, 0, p.size.x * 0.5)
		var ping := Rect2(p.end.x - 102, p.end.y + 9, 88, b - 18)
		_box(ci, ping, Color(acc, 0.16), 2, acc, 1)
		_in(ci, f, ping.get_center().x, ping.position.y, ping.size.y, "PING", 10, acc, 1)
		hits.append([ping, "ping", "Radar Pulse"])


static func _ukiyoe(ci: Control, s: Vector2, p: Rect2, _pal: Dictionary, light: bool, _title: String) -> void:
	# Edo Print: tranquil washi surround, curved wooden footbridge over rippling water, overhanging pine branch, quiet vermilion hanko seal
	var red := Color.html("b43c2f")
	var ink := Color.html("1e2836") if light else Color.html("d8d2c4")
	var water := Color.html("2c4f74") if light else Color.html("243c5c")
	var foam := Color.html("f6f0e4") if light else Color.html("8ea8c6")
	_ring(ci, p.grow(2), Color(ink, 0.72), 1.6, 2)
	_ring(ci, p.grow(6), Color(water, 0.36), 1.0, 2)
	# Overhanging pine branch in top-left corner
	var pine := "<path d=\"M0 8C34 10 64 22 92 14\" fill=\"none\" stroke=\"%s\" stroke-width=\"2.2\" stroke-linecap=\"round\"/><path d=\"M38 14L26 26M38 14L38 28M38 14L50 24M74 17L62 28M74 17L76 30M74 17L88 26\" stroke=\"%s\" stroke-width=\"1.4\" stroke-linecap=\"round\"/>" % [_hx(ink), _hx(Color("3c5c4a") if light else Color("587c68"))]
	_svg(ci, "edo_pine%s" % light, Rect2(8, 2, 110, 38), 110, 38, pine)
	var b := s.y - p.end.y
	if b > 34:
		var br_svg := "<path d=\"M0 54Q150 40 300 48T600 46T900 50V64H0Z\" fill=\"%s\" fill-opacity=\".75\"/><path d=\"M0 54Q150 40 300 48T600 46T900 50\" fill=\"none\" stroke=\"%s\" stroke-opacity=\".55\" stroke-width=\"1.5\"/><path d=\"M520 50Q600 18 680 50\" fill=\"none\" stroke=\"%s\" stroke-width=\"3.2\"/><path d=\"M536 44V52M564 36V52M600 32V52M636 36V52M664 44V52\" stroke=\"%s\" stroke-width=\"1.8\"/>" % [_hx(water), _hx(foam), _hx(ink), _hx(ink)]
		_svg(ci, "edo_bridge%s" % light, Rect2(0, p.end.y + 4, s.x, b - 4), 900, 64, br_svg)
		# Quiet vermilion hanko seal (click to save)
		var stamp := Rect2(p.position.x + 14, p.end.y + b * 0.5 - 15, 30, 30)
		_box(ci, stamp, red, 2, Color.html("f6f0e4"), 1.0)
		_in(ci, font("Cinzel.ttf"), stamp.get_center().x, stamp.position.y, stamp.size.y, "印", 14, Color.html("f6f0e4"), 1)
		hits.append([stamp, "save", "Save Note (Hanko Seal)"])


static func _aero(ci: Control, s: Vector2, p: Rect2, pal: Dictionary, light: bool, title: String) -> void:
	_ring(ci, p.grow(2), Color(1, 1, 1, 0.85 if light else 0.45), 2.5, 26)
	_ring(ci, p.grow(5), Color(0.25, 0.78, 1.0, 0.35), 2.0, 29)
	var b := s.y - p.end.y
	if b > 24:
		var bar := Rect2(p.position.x + 18, p.end.y + 7, p.size.x - 36, b - 14)
		_box(ci, bar, Color(1, 1, 1, 0.55 if light else 0.16), 14, Color(1, 1, 1, 0.65), 1)
		_in(ci, font("Quicksand.ttf"), bar.get_center().x, bar.position.y, bar.size.y, "Aqua Studio  ·  %s" % title, 12, Color.html("0d3a5c") if light else Color.WHITE, 1, bar.size.x - 40)


static func _clockwork(ci: Control, _s: Vector2, p: Rect2, _pal: Dictionary, _light: bool, _title: String) -> void:
	# Clean walnut & brass bezel (interlocking gears + swinging pendulum drawn live in paint_live)
	var brass := Color.html("c89442")
	var copper := Color.html("9a5832")
	_ring(ci, p.grow(2), brass, 2.2, 10)
	_ring(ci, p.grow(6), Color(copper, 0.55), 1.2, 12)
	for q: Vector2 in [p.position + Vector2(-4, -4), Vector2(p.end.x + 4, -4), p.position + Vector2(-4, p.size.y + 4), p.end + Vector2(4, 4)]:
		_screw(ci, q, brass, 3.6)


static func _klimt(ci: Control, s: Vector2, p: Rect2, _pal: Dictionary, light: bool, _title: String) -> void:
	# Gilded Salon: matte obsidian/linen surround, curving Tree of Life spiral branch along bottom, delicate side hairlines & gold corner squares
	var gold := Color.html("c8a042") if light else Color.html("cfae5e")
	var em := Color.html("245a46") if light else Color.html("2e6e56")
	var lapis := Color.html("284060") if light else Color.html("426088")
	_ring(ci, p.grow(2), gold, 1.8, 8)
	_ring(ci, p.grow(6), Color(gold, 0.30), 0.9, 10)
	# Subtle square gold-leaf corner accents
	for q: Vector2 in [p.position - Vector2(10, 10), Vector2(p.end.x + 2, p.position.y - 10), Vector2(p.position.x - 10, p.end.y + 2), p.end + Vector2(2, 2)]:
		ci.draw_rect(Rect2(q, Vector2(8, 8)), Color(gold, 0.85))
		ci.draw_rect(Rect2(q + Vector2(2, 2), Vector2(4, 4)), Color(em, 0.72))
	# Delicate Wiener Werkstätte hairline ticks on sides
	if p.position.x > 20:
		for i in 6:
			var y := p.position.y + (i + 1) * p.size.y / 7.0
			ci.draw_rect(Rect2(p.position.x - 16, y, 5, 5), Color(gold, 0.45 if i % 2 == 0 else 0.25))
			ci.draw_rect(Rect2(p.end.x + 11, y, 5, 5), Color(gold, 0.25 if i % 2 == 0 else 0.45))
	# Original curving golden Tree of Life spiral branch across bottom margin
	var b := s.y - p.end.y
	if b > 30:
		var tree_svg := "<path d=\"M20 44Q160 22 300 38T580 30T880 42\" fill=\"none\" stroke=\"%s\" stroke-width=\"1.8\" stroke-linecap=\"round\"/><path d=\"M160 30C156 10 176 8 178 20C180 28 168 30 168 22\" fill=\"none\" stroke=\"%s\" stroke-width=\"1.5\"/><path d=\"M420 33C420 12 442 10 444 22C446 30 434 32 434 24\" fill=\"none\" stroke=\"%s\" stroke-width=\"1.5\"/><path d=\"M680 32C678 12 700 10 702 22C704 30 692 32 692 24\" fill=\"none\" stroke=\"%s\" stroke-width=\"1.5\"/><circle cx=\"172\" cy=\"22\" r=\"2.6\" fill=\"%s\"/><circle cx=\"438\" cy=\"24\" r=\"2.6\" fill=\"%s\"/><circle cx=\"696\" cy=\"24\" r=\"2.6\" fill=\"%s\"/>" % [_hx(gold), _hx(gold), _hx(gold), _hx(gold), _hx(em), _hx(lapis), _hx(em)]
		_svg(ci, "klimt_tree%s" % light, Rect2(p.position.x, p.end.y + 4, p.size.x, b - 4), 900, 50, tree_svg)
		# Tiny clickable gold/obsidian crescent toggle in right corner
		var tg := Rect2(p.end.x - 32, p.end.y + b * 0.5 - 10, 20, 20)
		ci.draw_circle(tg.get_center(), 7.5, gold, true, -1.0, true)
		ci.draw_circle(tg.get_center() + Vector2(3, -1), 5.8, Color.html("1a1815") if not light else Color.html("f5efe2"), true, -1.0, true)
		hits.append([tg, "toggle_dark", "Toggle Light / Dark"])


static func _vangogh(ci: Control, s: Vector2, p: Rect2, pal: Dictionary, light: bool, _title: String) -> void:
	# Provence: rolling golden wheatfields, swaying cypress silhouettes, tiny warm farmhouse window, quiet clickable crescent moon
	var gold := Color.html("e6c462") if not light else Color.html("c89e3c")
	var ink := Color.html("6c86b0") if not light else Color.html("424a5e")
	var hill_1 := Color.html("2a3a4a") if not light else Color.html("c6ba8c")
	var hill_2 := Color.html("1d2e28") if not light else Color.html("9e9c68")
	var cyp := Color.html("14201c") if not light else Color.html("2e3c2e")
	_ring(ci, p.grow(2), Color(ink, 0.72), 1.6, 18)
	_ring(ci, p.grow(6), Color(gold, 0.34), 1.1, 22)
	# Quiet crescent moon in upper right (click toggles day/night!)
	var moon_c := Vector2(s.x - 28.0, 22.0)
	ci.draw_circle(moon_c, 12.0, Color(gold, 0.16), true, -1.0, true)
	ci.draw_circle(moon_c, 8.2, gold, true, -1.0, true)
	ci.draw_circle(moon_c + Vector2(-3.5, -1.8), 6.4, Color(pal["browser_bg"], 0.96), true, -1.0, true)
	hits.append([Rect2(moon_c - Vector2(14, 14), Vector2(28, 28)), "toggle_dark", "Toggle Light / Dark"])
	var b := s.y - p.end.y
	if b > 30:
		var arles := "<path d=\"M0 44Q180 22 360 36T720 28T900 40V58H0Z\" fill=\"%s\"/><path d=\"M0 50Q220 34 450 44T900 38V58H0Z\" fill=\"%s\"/><path d=\"M94 46C90 32 96 18 98 6C102 18 106 32 102 46Z\" fill=\"%s\"/><path d=\"M114 48C111 36 116 26 118 18C121 26 125 36 122 48Z\" fill=\"%s\"/><rect x=\"648\" y=\"34\" width=\"18\" height=\"12\" fill=\"%s\"/><polygon points=\"645,34 657,26 669,34\" fill=\"%s\"/><rect x=\"655\" y=\"38\" width=\"4\" height=\"4\" fill=\"%s\"/>" % [_hx(hill_1), _hx(hill_2), _hx(cyp), _hx(cyp), _hx(cyp), _hx(hill_1), _hx(gold)]
		_svg(ci, "provence_hills%s" % light, Rect2(0, p.end.y + 4, s.x, b - 4), 900, 58, arles)


static func _mondrian(ci: Control, s: Vector2, p: Rect2, _pal: Dictionary, light: bool, _title: String) -> void:
	# Studio Grid: generous negative space, razor-sharp asymmetric black architectural rules, just 3 proportioned color blocks (clickable ink swatches)
	var black := Color.html("181818") if light else Color.html("5a5a64")
	var white := Color.html("faf9f5") if light else Color.html("18181a")
	var red := Color.html("c82c24")
	var blue := Color.html("244ea8")
	var yel := Color.html("e8c230")
	_fill(ci, s, p, white)
	ci.draw_rect(p.grow(1), black, false, 2.5)
	var b := s.y - p.end.y
	if b > 22:
		var r_red := Rect2(p.position.x, p.end.y + 2, 76, b - 2)
		var r_yel := Rect2(p.end.x - 134, p.end.y + 2, 68, b - 2)
		var r_blu := Rect2(p.end.x - 66, p.end.y + 2, 66, b - 2)
		ci.draw_line(Vector2(0, p.end.y + 2), Vector2(s.x, p.end.y + 2), black, 2.0)
		ci.draw_rect(r_red, red)
		ci.draw_rect(r_red, black, false, 2.0)
		ci.draw_rect(r_yel, yel)
		ci.draw_rect(r_yel, black, false, 2.0)
		ci.draw_rect(r_blu, blue)
		ci.draw_rect(r_blu, black, false, 2.0)
		hits.append([r_red, "color:c82c24", "Cadmium Red"])
		hits.append([r_yel, "color:e8c230", "Cadmium Yellow"])
		hits.append([r_blu, "color:244ea8", "Ultramarine Blue"])


static func _kusama(ci: Control, s: Vector2, p: Rect2, _pal: Dictionary, light: bool, _title: String) -> void:
	# Infinity Net: quiet gallery mat with graceful organic clusters of multi-scale dots emerging from two opposite corners
	var dot_c := Color.html("c83830") if light else Color.html("e89aa8")
	var ink := Color.html("584e4a") if light else Color.html("74647e")
	_ring(ci, p.grow(2), Color(ink, 0.55), 1.4, 26)
	var tl_svg := "<g fill=\"%s\"><circle cx=\"14\" cy=\"14\" r=\"7\" fill-opacity=\".75\"/><circle cx=\"30\" cy=\"10\" r=\"4\" fill-opacity=\".55\"/><circle cx=\"10\" cy=\"32\" r=\"4.5\" fill-opacity=\".6\"/><circle cx=\"28\" cy=\"26\" r=\"2.8\" fill-opacity=\".4\"/><circle cx=\"46\" cy=\"12\" r=\"2\" fill-opacity=\".35\"/><circle cx=\"12\" cy=\"48\" r=\"2.2\" fill-opacity=\".35\"/></g>" % _hx(dot_c)
	_svg(ci, "kusama_tl%s" % light, Rect2(p.position - Vector2(18, 18), Vector2(60, 60)), 60, 60, tl_svg)
	var br_svg := "<g fill=\"%s\"><circle cx=\"46\" cy=\"46\" r=\"7.5\" fill-opacity=\".78\"/><circle cx=\"28\" cy=\"50\" r=\"4.2\" fill-opacity=\".55\"/><circle cx=\"50\" cy=\"28\" r=\"4.6\" fill-opacity=\".58\"/><circle cx=\"32\" cy=\"32\" r=\"2.8\" fill-opacity=\".4\"/><circle cx=\"16\" cy=\"48\" r=\"2\" fill-opacity=\".32\"/><circle cx=\"48\" cy=\"14\" r=\"2.2\" fill-opacity=\".32\"/></g>" % _hx(dot_c)
	_svg(ci, "kusama_br%s" % light, Rect2(p.end - Vector2(42, 42), Vector2(60, 60)), 60, 60, br_svg)
	var b := s.y - p.end.y
	if b > 26:
		var pulse_r := Rect2(p.end.x - 40, p.end.y + b * 0.5 - 12, 24, 24)
		ci.draw_circle(pulse_r.get_center(), 8.0, Color(dot_c, 0.25), true, -1.0, true)
		ci.draw_circle(pulse_r.get_center(), 4.2, dot_c, true, -1.0, true)
		hits.append([pulse_r, "ping", "Dot Ripple"])


static func _hilma(ci: Control, s: Vector2, p: Rect2, _pal: Dictionary, light: bool, _title: String) -> void:
	# Tempera Study: serene studio parchment with delicate pastel geometric shell & concentric diagram tucked at top/bottom
	var blue := Color.html("4c78a8") if light else Color.html("6c98c8")
	var coral := Color.html("d89878") if light else Color.html("e6a686")
	var gold := Color.html("e8cf82")
	_ring(ci, p.grow(2), Color(blue, 0.58), 1.4, 26)
	_ring(ci, p.grow(6), Color(coral, 0.36), 1.0, 30)
	if p.position.y > 22:
		var top_arc := "<path d=\"M24 34A46 28 0 0 1 116 34\" fill=\"none\" stroke=\"%s\" stroke-opacity=\".5\" stroke-width=\"1.2\"/><path d=\"M42 34A28 16 0 0 1 98 34\" fill=\"none\" stroke=\"%s\" stroke-opacity=\".55\" stroke-width=\"1.2\"/><circle cx=\"70\" cy=\"10\" r=\"3.2\" fill=\"%s\" fill-opacity=\".85\"/>" % [_hx(blue), _hx(coral), _hx(gold)]
		_svg(ci, "hilma_top%s" % light, Rect2(s.x * 0.5 - 70, p.position.y - 32, 140, 34), 140, 34, top_arc)
	var b := s.y - p.end.y
	if b > 24:
		var vc := Vector2(s.x * 0.5, p.end.y + b * 0.5)
		ci.draw_circle(vc + Vector2(-7, 0), 9.0, Color(blue, 0.65), true, -1.0, true)
		ci.draw_circle(vc + Vector2(7, 0), 9.0, Color(coral, 0.65), true, -1.0, true)
		ci.draw_circle(vc, 3.8, gold, true, -1.0, true)


static func _hopper(ci: Control, s: Vector2, p: Rect2, _pal: Dictionary, light: bool, _title: String) -> void:
	# Late Sun: quiet architectural light — warm diagonal trapezoid of late-afternoon sunlight, subtle window mullion, tiny coffee mug (click toggles day/night)
	var amber := Color.html("e2b668")
	var teal := Color.html("485c5a") if light else Color.html("56726e")
	var sill := Color.html("dcd5c2") if light else Color.html("192626")
	_ring(ci, p.grow(2), Color(teal, 0.72), 1.6, 6)
	# Warm diagonal afternoon sunbeam along left margin
	if p.position.x > 20:
		var sun_poly := PackedVector2Array([Vector2(0, p.position.y + 40), Vector2(p.position.x, p.position.y + 90), Vector2(p.position.x, p.position.y + 210), Vector2(0, p.position.y + 160)])
		ci.draw_colored_polygon(sun_poly, Color(amber, 0.16 if light else 0.11))
		ci.draw_line(Vector2(p.position.x - 10, p.position.y), Vector2(p.position.x - 10, p.end.y), Color(teal, 0.35), 1.0)
	var b := s.y - p.end.y
	if b > 26:
		ci.draw_rect(Rect2(0, p.end.y + 6, s.x, b - 6), sill)
		ci.draw_rect(Rect2(0, p.end.y + 6, s.x, 1.5), Color(amber, 0.55))
		# Tiny steaming coffee mug resting on windowsill (click toggles light/dark!)
		var mug := Rect2(p.position.x + 36.0, p.end.y + b - 22.0, 18.0, 14.0)
		_box(ci, mug, Color.html("f8f4ea") if not light else Color.html("202c2c"), 2)
		ci.draw_arc(mug.position + Vector2(18, 7), 4.0, -PI * 0.5, PI * 0.5, 10, Color.html("f8f4ea") if not light else Color.html("202c2c"), 1.6, true)
		hits.append([mug.grow(6), "toggle_dark", "Toggle Day / Night"])


static func _cosmos(ci: Control, s: Vector2, p: Rect2, pal: Dictionary, light: bool, title: String) -> void:
	var gold := Color.html("f0d28c") if not light else Color.html("5a4a8c")
	_ring(ci, p.grow(2), Color(gold, 0.72), 1.6, 32)
	var b := s.y - p.end.y
	if b > 22:
		var f := font("Cinzel.ttf")
		_in(ci, f, p.position.x + 24, p.end.y, b, "RA %02d°  ·  %s" % [int(info["at"]) * 15, title.to_upper()], 11, gold, 0, p.size.x * 0.36)
		_in(ci, f, p.end.x - 24, p.end.y, b, "%d / %d" % [int(info["at"]), int(info["count"])], 11, gold, 2)


static func _zine(ci: Control, s: Vector2, p: Rect2, pal: Dictionary, light: bool, title: String) -> void:
	var acc := Color(pal["accent"], 1.0)
	var txt := Color(pal["text"], 1.0)
	_fill(ci, s, p, Color.html("e8e2d5") if light else Color.html("19181b"))
	ci.draw_rect(p.grow(3), txt, false, 3.0)
	# Corner duct tape strips
	for i in 2:
		ci.draw_set_transform(Vector2(p.position.x + 10 if i == 0 else p.end.x - 10, p.position.y), -0.45 if i == 0 else 0.45)
		ci.draw_rect(Rect2(-24, -7, 48, 14), Color(acc, 0.85))
	ci.draw_set_transform(Vector2.ZERO)
	var b := s.y - p.end.y
	if b > 20:
		_in(ci, font("Bangers.ttf"), p.position.x + 14, p.end.y, b, "ZINE #%02d // %s!" % [int(info["at"]), title.to_upper()], 18, acc, 0, p.size.x * 0.65)
		var bt := Rect2(p.end.x - 92, p.end.y + 5, 84, b - 10)
		_box(ci, bt, acc, 0, txt, 2)
		_in(ci, font("Bangers.ttf"), bt.get_center().x, bt.position.y, bt.size.y, "TOGGLE FX", 13, Color.WHITE if light else Color.BLACK, 1)
		hits.append([bt, "fx_toggle", "Toggle Photocopy FX"])


## The color behind the tabs where it is not the usual one, for text on it.
static func rail_ink(pal: Dictionary) -> Color:
	match str(pal.get("frame", "")):
		"meadow", "cabinet", "cafe", "notebook": return Color.WHITE
	return Color(pal["text"], 1.0)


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

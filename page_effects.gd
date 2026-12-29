extends RefCounted
## What a theme lays over the page: the four shades of a small screen, scan lines, newsprint and so on.
## Only the picture on the screen changes. Notes, exports and the color picker keep the real colors.

const KINDS := ["lcd", "phosphor", "duo", "news", "dots", "fiber", "pencil", "crayon", "coffee", "crt", "neon", "sprite", "matrix", "eink", "dusk", "aurora", "frost", "ligne", "riso", "tape", "film",
	"caustics", "vellum", "synthwave", "stained", "thermal", "woodblock", "aqua_glass", "brass_etch", "starlight", "xerox", "holo", "rain_glass",
	"gold_leaf", "impasto", "neoplastic", "polka_aura", "tempera", "chiaroscuro"]
const NAMES := {"lcd": "LCD", "phosphor": "Phosphor Screen", "duo": "Blueprint", "news": "Newsprint", "dots": "Comic Dots", "fiber": "Paper Fibers", "pencil": "Pencil", "crayon": "Crayon", "coffee": "Coffee Stains", "crt": "Arcade Monitor",
	"neon": "Neon", "sprite": "Pixel Art", "matrix": "Dot Matrix", "eink": "E-Ink", "dusk": "Sunset Light", "aurora": "Aurora", "frost": "Frost", "ligne": "Ink and Hatching", "riso": "Poster Print", "tape": "Video Tape", "film": "Film",
	"caustics": "Quiet Caustics", "vellum": "Candlelit Vellum", "synthwave": "Outrun Horizon", "stained": "Lithograph Tint", "thermal": "Thermal FLIR", "woodblock": "Washi Print", "aqua_glass": "Aqua Gloss", "brass_etch": "Brass Engraving",
	"starlight": "Celestial Chart", "xerox": "Photocopier Zine", "holo": "Holographic Foil", "rain_glass": "Rainy Window",
	"gold_leaf": "Gilded Vellum", "impasto": "Linen Brushwork", "neoplastic": "Gallery Weave", "polka_aura": "Infinity Mist",
	"tempera": "Tempera Wash", "chiaroscuro": "Afternoon Sun"}

const HEAD := """shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D scr : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 area = vec2(1000.0, 700.0);
uniform vec2 one = vec2(0.001);
uniform float much = 1.0;
uniform float flip = 0.0;
uniform float inv = 0.0;
uniform float anim = 1.0;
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
	o *= 1.0 - 0.10 * smoothstep(0.35, 0.8, length(u - 0.5));""",
	"phosphor": """float l = lum(c); float v = mix(l, 1.0 - l, flip); float b = 0.0;
	for (int i = 0; i < 8; i++) { float a = float(i) * 0.7854; float k = lum(texture(scr, SCREEN_UV + vec2(cos(a), sin(a)) * 3.2 * one).rgb); b += mix(k, 1.0 - k, flip); }
	v = clamp(v * 1.12, 0.0, 1.0); o = mix(c0, c1, v) + c1 * b * 0.03;
	o *= 0.90 + 0.10 * sin(p.y * 2.0944); o *= 1.0 - 0.42 * pow(length((u - 0.5) * vec2(1.05, 1.15)) * 1.25, 3.0);
	o += c1 * 0.035 * smoothstep(0.75, 0.0, length(u - vec2(0.42, 0.3)));""",
	"duo": """float l = lum(c); float v = mix(l, 1.0 - l, flip); o = mix(c0, c1, v);
	float k = smoothstep(0.18, 0.55, sat(c)); vec3 h = c / max(0.05, max(c.r, max(c.g, c.b))); o = mix(o, mix(c0, mix(h, vec3(1.0), flip * 0.35), 0.86), k * 0.8);
	o += (noise(p * 0.9) - 0.5) * 0.020 + (noise(p * 0.013) + noise(p * 0.037 + 7.0) - 1.0) * 0.012;""",
	"news": """float l = lum(c); vec3 g = mix(vec3(l), c, 0.45); vec2 r = mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * p / 3.4;
	float d = 0.5 + 0.25 * (cos(r.x * 6.2832) + cos(r.y * 6.2832)); float mid = smoothstep(0.02, 0.3, l) * (1.0 - smoothstep(0.86, 0.97, l));
	g += (d - 0.5) * 0.55 * mid;
	o = mix(c0, c1, clamp(g, 0.0, 1.0)); float f = noise(p * vec2(0.9, 0.16)) + noise(p * vec2(0.14, 1.0)); o *= 1.0 - 0.05 * f; o -= 0.05 * step(0.995, hash(floor(p * 0.8)));""",
	"dots": """float k = smoothstep(0.12, 0.45, sat(c)); vec2 r = mat2(vec2(0.866, 0.5), vec2(-0.5, 0.866)) * p / 5.0; float d = length(fract(r) - 0.5);
	vec3 hi = clamp((c - lum(c)) * 1.35 + lum(c), 0.0, 1.0); o = mix(hi, mix(hi, vec3(1.0), 0.42), k * smoothstep(0.30, 0.36, d));
	vec2 q = mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * p / 9.0; float e = edge(u, area); float s = 0.42 * (1.0 - smoothstep(0.0, 150.0, e));
	o = mix(o, c0, smoothstep(s + 0.04, s - 0.04, length(fract(q) - 0.5)) * step(0.02, s) * (1.0 - k) * 0.55 * smoothstep(0.3, 0.8, mix(lum(c), 1.0 - lum(c), flip)));""",
	"fiber": """float f = noise(p * vec2(0.55, 0.045)) * 0.5 + noise(p.yx * vec2(0.55, 0.045) + 40.0) * 0.5; float g = noise(p * 1.1);
	float lon = smoothstep(0.93, 0.97, noise(vec2(p.x * 0.012 + p.y * 0.19, p.y * 0.016 - p.x * 0.03) * 3.0));
	o = c * mix(vec3(1.0), c1, 1.0 - flip * 0.6); o *= 1.0 - 0.034 * f - 0.028 * (g - 0.5); o = mix(o, c0, lon * 0.16);
	o *= 1.0 - 0.05 * (1.0 - smoothstep(0.0, 90.0, edge(u, area)));""",
	"pencil": """float l = lum(c); float ink = mix(1.0 - l, l, flip); vec2 q = mat2(vec2(0.82, 0.57), vec2(-0.57, 0.82)) * p; float th = noise(p * 1.35) * 0.6 + noise(q * vec2(0.22, 1.7)) * 0.6; vec3 pap = mix(c1, c0, flip);
	o = c * mix(vec3(1.0), c1, 1.0 - flip); o = mix(o, mix(pap, vec3(l), 0.12), smoothstep(0.52, 0.82, th) * smoothstep(0.10, 0.45, ink) * 0.72); o *= 1.0 - 0.030 * (noise(p * 0.9) - 0.5) - 0.02 * noise(p * vec2(0.5, 0.05));""",
	"crayon": """float l = lum(c); float ink = mix(1.0 - l, l, flip) + sat(c) * 0.4; float th = noise(p * 0.62) * 0.55 + noise(p * 1.5) * 0.45; vec3 pap = mix(c1, c0, flip); vec3 k = mix(vec3(l), c, 1.18);
	o = clamp(k, 0.0, 1.0) * mix(vec3(1.0), c1, 1.0 - flip); o = mix(o, pap, smoothstep(0.50, 0.66, th) * smoothstep(0.14, 0.40, ink) * 0.62); o -= 0.026 * (noise(p * 0.62) - 0.4);""",
	"coffee": """o = c * mix(vec3(1.0), c1, 1.0 - flip * 0.6); o *= 1.0 + 0.05 * smoothstep(0.7, 0.0, length((u - vec2(0.5, 0.0)) * vec2(0.8, 1.0))); vec2 a = vec2(0.13, 0.80) * area; vec2 b = vec2(0.90, 0.30) * area; float st = 0.0;
	for (int i = 0; i < 2; i++) { vec2 d = p - (i == 0 ? a : b); float an = atan(d.y, d.x); float r = length(d) - (i == 0 ? 58.0 : 44.0) - 2.2 * sin(an * 3.0 + float(i)); float w = noise(vec2(an * 2.6 + 9.0 * float(i), 1.0)); st += smoothstep(5.0, 0.8, abs(r)) * smoothstep(0.22, 0.75, w) * 0.42 + smoothstep(2.0, -60.0, r) * 0.05; }
	st += smoothstep(4.0, 3.0, length(p - a - vec2(96, -34))) * 0.35 + smoothstep(2.6, 1.8, length(p - a - vec2(108, -22))) * 0.35; o = mix(o, o * c0, st); o -= 0.018 * (noise(p * 0.8) - 0.5);""",
	"crt": """vec2 w = (u - 0.5); float a = dot(w, w) * 2.2; vec2 off = w * a * 2.4 * one * smoothstep(1.0, 14.0, edge(u, area)); vec3 k = vec3(texture(scr, SCREEN_UV + off).r, c.g, texture(scr, SCREEN_UV - off).b);
	float x = mod(floor(p.x), 3.0); vec3 m = x < 0.5 ? vec3(1.12, 0.93, 0.93) : (x < 1.5 ? vec3(0.93, 1.12, 0.93) : vec3(0.93, 0.93, 1.12));
	o = k * m * 1.07 * (0.94 + 0.06 * sin(p.y * 2.0944)); o += c1 * 0.05 * smoothstep(0.5, 0.0, abs(u.y - 0.12)) * (1.0 - u.x);
	o *= 1.0 - 0.30 * pow(length(w * vec2(1.1, 1.2)) * 1.22, 4.0);""",
	"neon": """vec2 w = u - 0.5; float a = smoothstep(0.12, 0.75, length(w)); vec2 off = vec2(3.2, 0.0) * a * one * smoothstep(3.0, 20.0, edge(u, area)); vec3 k = vec3(texture(scr, SCREEN_UV + off).r, c.g, texture(scr, SCREEN_UV - off).b);
	o = k * (0.965 + 0.035 * sin(p.y * 1.5708)); float e = edge(u, area); float g = exp(-e / 34.0) * 0.55 + exp(-e / 120.0) * 0.18; vec3 t = mix(c0, c1, smoothstep(0.2, 0.8, u.x + (u.y - 0.5) * 0.5));
	o = mix(o, t, g * 0.5); float ln = step(0.985, hash(vec2(floor(p.y / 3.0), 7.0))); o = mix(o, o.gbr, ln * 0.35 * a);""",
	"sprite": """float s = 2.0; vec3 m = cellmean(SCREEN_UV, p, s, one); m += (bayer(floor(p / s)) - 0.5) * 0.11 * smoothstep(0.02, 0.12, 1.0 - max(m.r, max(m.g, m.b)) + sat(m));
	float best = 9.0; o = m; for (int i = 0; i < 16; i++) { vec3 d = (m - SPR[i]) * vec3(0.9, 1.1, 0.8); float e = dot(d, d); if (e < best) { best = e; o = SPR[i]; } }
	vec2 h = step(vec2(0.5), fract(p / 32.0)); o *= 1.0 - 0.022 * abs(h.x - h.y);""",
	"matrix": """float s = 3.0; vec3 m = mix(c, cellmean(SCREEN_UV, p, s, one), 0.45); float d = length(fract(p / s) - 0.5); float k = smoothstep(0.62, 0.36, d);
	float l = lum(c); vec3 g = mix(vec3(l), m, smoothstep(0.25, 0.5, sat(c))); o = mix(mix(g, vec3(1.0 - flip), 0.0), g, k); o = mix(o * mix(vec3(0.90), vec3(0.62), 1.0 - step(0.5, l)), o, k);""",
	"eink": """float l = lum(c); float v = l * 11.0; float n = hash(floor(p * 1.0)); v = floor(v + mix(0.5, n, 0.55)) / 11.0; vec3 g = mix(c0, c1, clamp(v, 0.0, 1.0));
	g -= (noise(p * 0.8) - 0.5) * 0.030 + (noise(p * 0.18) - 0.5) * 0.018; o = mix(g, g * mix(vec3(1.0), c / max(0.2, l), 0.16), smoothstep(0.2, 0.5, sat(c)));""",
	"dusk": """float l = lum(c); float y = u.y + (noise(vec2(u.x * 3.0, 2.0)) - 0.5) * 0.04; vec3 sky = mix(c0, c1, smoothstep(0.0, 0.62, y)); sky = mix(sky, c2, smoothstep(0.55, 1.0, y));
	vec3 mul = c * mix(vec3(1.0), sky, 0.24); vec3 scn = 1.0 - (1.0 - c) * (1.0 - sky * 0.16); o = mix(mul, scn, flip < 0.5 && l < 0.3 ? 1.0 : 1.0 - smoothstep(0.2, 0.7, l));
	float sun = exp(-length((u - vec2(0.80, 0.16)) * vec2(area.x / area.y, 1.0)) * 5.0); o += c1 * sun * 0.16; float ray = u.x * 1.4 + u.y; o += 0.022 * smoothstep(0.0, 0.05, fract(ray * 1.3)) * smoothstep(0.22, 0.10, fract(ray * 1.3));
	o -= (hash(p) - 0.5) * 0.028; o *= 1.0 - 0.10 * (1.0 - smoothstep(0.0, 130.0, edge(u, area)));""",
	"aurora": """float e = edge(u, area); float n = noise(vec2(p.x * 0.006, p.y * 0.004)) + 0.5 * noise(p * 0.013 + 9.0); vec3 t = mix(c0, c1, smoothstep(0.1, 0.9, u.x + (n - 0.7) * 0.5)); t = mix(t, c2, smoothstep(0.45, 1.0, u.y + (n - 0.7) * 0.4));
	float g = exp(-e / (26.0 + 46.0 * n)); float l = lum(c); o = mix(c * mix(vec3(1.0), t, g * 0.45), 1.0 - (1.0 - c) * (1.0 - t * g * 0.55), 1.0 - smoothstep(0.25, 0.65, l));
	float rim = smoothstep(2.6, 0.6, e); o = mix(o, vec3(1.0), rim * 0.35);""",
	"frost": """float e = edge(u, area); vec2 q = p / 26.0; vec2 i = floor(q); vec2 f = fract(q); float a = 9.0; float b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec2 g = vec2(float(x), float(y)); vec2 h = vec2(hash(i + g), hash(i + g + 31.0)); float d = length(g + h - f); if (d < a) { b = a; a = d; } else if (d < b) { b = d; } }
	vec2 cn = min(u, 1.0 - u) * area; float k = exp(-(cn.x + cn.y) / 95.0) * 1.5 + exp(-e / 13.0) * 0.8; k *= 0.55 + 0.9 * noise(p * 0.03); float ln = smoothstep(0.10, 0.0, b - a); float sp = smoothstep(0.72, 1.0, noise(p * vec2(0.7, 0.12)) * noise(p * vec2(0.12, 0.7)) * 1.9);
	o = mix(c, c0, clamp(k * (0.42 + 0.5 * ln + 0.35 * sp), 0.0, 0.9));""",
	"ligne": """float l = lum(c); vec3 k = mix(vec3(l), c, 0.86); k = mix(k, k * c1, 1.0 - flip * 0.75); o = k; float e = edge(u, area) + (noise(p * 0.011) - 0.5) * 90.0;
	vec2 h = vec2(p.x + p.y * 1.7, p.x * 1.5 - p.y); float w = noise(p * 0.05) * 1.6; float sh = 1.0 - smoothstep(0.0, 74.0, e); float a = smoothstep(0.50 - 0.42 * sh, 0.30 - 0.42 * sh, abs(fract((h.x + w) / 11.0) - 0.5)) ;
	float ln = smoothstep(0.10 * sh + 0.03, 0.02, abs(fract((h.x + w * 2.0) / 9.0) - 0.5)) * step(0.03, sh) * step(0.18, noise(p * 0.09)); float cr = smoothstep(0.07, 0.01, abs(fract((h.y + w) / 11.0) - 0.5)) * step(0.62, sh) * step(0.3, noise(p * 0.07 + 5.0));
	o = mix(o, mix(c0, c1, flip), clamp(ln + cr, 0.0, 1.0) * 0.55); o -= (noise(p * 1.2) - 0.5) * 0.022;""",
	"riso": """vec3 k = vec3(texture(scr, SCREEN_UV + vec2(0.9, 0.5) * one).r, c.g, texture(scr, SCREEN_UV - vec2(0.7, 0.6) * one).b); float l = lum(k); float g = hash(floor(p * 1.2)); float bl = noise(p * 0.35);
	float ink = mix(1.0 - l, l, flip); vec3 pap = mix(c1, c0, flip); o = mix(k * mix(vec3(1.0), c1, 1.0 - flip), pap, step(0.86, g * (0.75 + 0.35 * bl)) * smoothstep(0.12, 0.5, ink) * 0.8); o -= 0.035 * (g - 0.5);""",
	"tape": """vec3 k = c; vec3 b = 0.34 * texture(scr, SCREEN_UV - vec2(2.6, 0.0) * one).rgb + 0.33 * c + 0.33 * texture(scr, SCREEN_UV + vec2(2.6, 0.0) * one).rgb; float l = lum(c); o = vec3(l) + (b - lum(b)) * 1.15; o *= mix(vec3(1.0), c1, 1.0 - flip * 0.6);
	o *= 0.955 + 0.045 * sin(p.y * 1.5708); float bd = smoothstep(0.02, 0.0, abs(u.y - 0.93)) ; o += (hash(vec2(p.x * 0.3, floor(p.y))) - 0.5) * 0.14 * bd; o *= 1.0 - 0.16 * pow(length(u - 0.5) * 1.35, 3.0);""",
	"film": """o = mix(c0, vec3(1.0), c * mix(vec3(1.0), c1, 0.75)); float g = hash(p + 3.0) + hash(p * 0.5 + 9.0) - 1.0; o += g * 0.045; o *= 1.0 - 0.24 * pow(length((u - 0.5) * vec2(1.0, 1.1)) * 1.3, 2.6); float sc = step(0.9992, hash(vec2(floor(p.x), 2.0))) * step(0.35, noise(vec2(3.0, p.y * 0.01))); o += sc * 0.10;""",
	"caustics": """float t = TIME * anim * 0.35; vec2 q = p * 0.011;
	float w1 = sin(q.x * 1.5 + t + noise(q + t * 0.25) * 2.4);
	float w2 = sin(q.y * 1.7 - t * 0.7 + noise(q.yx * 1.1 - t * 0.2) * 2.4);
	float caus = pow(clamp(1.0 - abs(w1 + w2) * 0.5, 0.0, 1.0), 4.5);
	float e = edge(u, area); float vig = 1.0 - smoothstep(0.0, 160.0, e);
	o = mix(c, c * c1, 0.14 * (1.0 - flip) + 0.12 * vig);
	o += c0 * caus * (0.04 + 0.15 * vig);""",
	"vellum": """float t = TIME * anim; float fl = 0.94 + 0.06 * sin(t * 7.3) * sin(t * 2.1 + 1.2);
	float tooth = noise(p * 0.38) * 0.55 + noise(p * 1.1) * 0.45;
	float fox = smoothstep(0.76, 0.96, noise(p * 0.022 + 5.0));
	float e = edge(u, area); float vig = 1.0 - smoothstep(0.0, 160.0, e);
	float warm = exp(-length((u - vec2(0.18, 0.18)) * vec2(1.2, 1.0)) * 2.1) * fl;
	o = c * mix(vec3(1.0), c1, 0.82 - 0.55 * flip);
	o *= 1.0 - 0.06 * tooth - 0.14 * vig - 0.09 * fox;
	o = mix(o, o * c0, vig * 0.34);
	o += c2 * warm * 0.10;""",
	"synthwave": """float t = TIME * anim; vec2 w = u - 0.5; float sp = smoothstep(0.08, 0.72, length(w));
	vec2 off = vec2(2.6, 0.0) * sp * one * smoothstep(2.0, 16.0, edge(u, area));
	vec3 k = vec3(texture(scr, SCREEN_UV + off).r, c.g, texture(scr, SCREEN_UV - off).b);
	float scan = 0.955 + 0.045 * sin(p.y * 1.9 + t * 2.0);
	float hor = exp(-abs(u.y - 0.92) * 8.0);
	float diag = smoothstep(0.96, 1.0, sin((u.x + u.y * 0.4) * 32.0 + t * 0.35)) * 0.04;
	o = k * scan + mix(c0, c1, u.x) * (hor * 0.22 + diag);
	float e = edge(u, area); o = mix(o, mix(c0, c1, u.y), exp(-e / 30.0) * 0.26);""",
	"stained": """float e = edge(u, area); float rim = 1.0 - smoothstep(0.0, 145.0, e);
	float grain = (noise(p * 0.42) * 0.6 + noise(p * 1.15) * 0.4 - 0.5) * 0.032;
	float tl = exp(-length(u * vec2(1.1, 1.2)) * 2.2);
	float br = exp(-length((1.0 - u) * vec2(1.1, 1.2)) * 2.2);
	vec3 tint = mix(c0, c1, u.y) * tl * 0.10 + mix(c2, c1, u.x) * br * 0.09;
	o = mix(c, c * mix(vec3(1.0), c1, 0.18), rim * 0.22) + tint + grain;""",
	"thermal": """float l = clamp(lum(c), 0.0, 1.0); float h = mix(1.0 - l, l, flip);
	vec3 heat = h < 0.25 ? mix(c0, c1, h * 4.0) : (h < 0.55 ? mix(c1, c2, (h - 0.25) / 0.30) : (h < 0.85 ? mix(c2, c3, (h - 0.55) / 0.30) : mix(c3, lum(c0) > 0.5 ? c3 * 0.5 : vec3(1.0, 0.98, 0.88), (h - 0.85) / 0.15)));
	float gr = (hash(p + vec2(floor(TIME * anim * 14.0), 0.0)) - 0.5) * 0.06;
	float scan = 0.93 + 0.07 * sin(p.y * 2.2);
	o = heat * scan + gr;
	o *= 1.0 - 0.22 * pow(length((u - 0.5) * vec2(1.05, 1.15)) * 1.25, 3.0);""",
	"woodblock": """float grain = noise(vec2(p.x * 0.018, p.y * 0.24 + noise(p * 0.02) * 1.8));
	float e = edge(u, area); float rim = 1.0 - smoothstep(0.0, 135.0, e);
	o = c * mix(vec3(1.0), c1, 0.88 - 0.62 * flip);
	o *= 1.0 - 0.038 * grain;
	o = mix(o, c0, rim * 0.12);
	o -= (hash(floor(p * 1.3)) - 0.5) * 0.018;""",
	"aqua_glass": """float t = TIME * anim * 0.4; float e = edge(u, area);
	float sheen = smoothstep(0.18, 0.0, abs(u.y - (0.09 + 0.03 * sin(t)))) * (0.28 + 0.18 * (1.0 - u.x));
	float rim = exp(-e / 22.0); float spec = smoothstep(0.86, 0.98, sin((u.x * 5.0 - u.y * 2.5) + t) * 0.5 + 0.5);
	o = mix(c, mix(c0, c1, u.x), rim * 0.28);
	o += vec3(0.92, 0.98, 1.0) * sheen * (0.35 - 0.12 * flip);
	o += mix(c0, c2, u.x) * spec * rim * 0.25;""",
	"brass_etch": """float l = lum(c); vec2 r1 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	float h1 = smoothstep(0.32, 0.08, abs(fract(r1.x / 6.5) - 0.5));
	float h2 = smoothstep(0.28, 0.06, abs(fract(r1.y / 6.5) - 0.5));
	float ink = mix(1.0 - l, l, flip); float e = edge(u, area); float vig = 1.0 - smoothstep(0.0, 140.0, e);
	o = c * mix(vec3(1.0), c1, 0.86 - 0.55 * flip);
	o = mix(o, c0, (h1 * smoothstep(0.18, 0.62, ink) + h2 * smoothstep(0.50, 0.90, ink)) * 0.24);
	o += c2 * (exp(-e / 28.0) * 0.14 + 0.05 * smoothstep(0.35, 0.0, abs(u.x + u.y - 0.9)));
	o *= 1.0 - 0.14 * vig;""",
	"starlight": """float t = TIME * anim; float e = edge(u, area); float vig = 1.0 - smoothstep(0.0, 190.0, e);
	float neb = noise(u * 4.2 + vec2(t * 0.02, -t * 0.015));
	float tw = step(0.9965, hash(floor(p / 2.0))) * (0.45 + 0.55 * sin(t * 2.4 + hash(floor(p / 2.0)) * 40.0));
	float arc = smoothstep(0.0025, 0.0, abs(length((u - 0.5) * vec2(area.x / area.y, 1.0)) - 0.58));
	o = mix(c, mix(c0, c1, neb), vig * 0.34);
	o += c2 * tw * vig * 0.85 + c2 * arc * 0.055;""",
	"xerox": """float l = lum(c); float c1v = smoothstep(0.16, 0.84, l);
	float g = hash(floor(p * 1.1)); float streak = step(0.97, hash(vec2(floor(p.x * 0.5), 4.0))) * (0.05 + 0.08 * noise(vec2(p.x, p.y * 0.04)));
	vec3 bw = mix(c0, c1, c1v); o = mix(c, bw, 0.55);
	o = mix(o, c0, step(0.86, g * (0.65 + 0.5 * (1.0 - c1v))) * 0.38);
	o -= streak * (1.0 - flip) - streak * flip * 0.5;""",
	"holo": """float t = TIME * anim * 0.55; float e = edge(u, area); float rim = 1.0 - smoothstep(0.0, 180.0, e);
	float ph = (u.x * 3.8 + u.y * 2.6 + noise(u * 3.5) * 0.8 + t * 0.35) * 6.2832;
	vec3 ir = 0.5 + 0.5 * cos(ph + vec3(0.0, 2.094, 4.188));
	float rib = pow(max(0.0, sin((u.x - u.y) * 9.0 + t * 1.1)), 6.0);
	o = mix(c, c * 0.88 + ir * 0.36, 0.18 + 0.22 * rim);
	o += ir * rib * 0.11;""",
	"rain_glass": """float t = TIME * anim * 0.22; float e = edge(u, area); float vig = 1.0 - smoothstep(0.0, 160.0, e);
	vec2 drop = vec2(p.x * 0.04, p.y * 0.024 - t * 6.0); vec2 di = floor(drop); vec2 df = fract(drop);
	float pick = step(0.76, hash(di)); float dy = fract(hash(di + 3.0) + t * (1.0 + hash(di + 7.0)));
	vec2 q = df - vec2(0.5, dy); float bead = pick * smoothstep(0.16, 0.04, length(q * vec2(1.4, 1.0)));
	vec3 refr = texture(scr, SCREEN_UV + q * 0.012 * bead).rgb;
	o = mix(c, refr * 1.06, bead * vig);
	o = mix(o, mix(c0, c1, u.y), vig * 0.22);
	o += c1 * bead * vig * 0.16;""",
	"gold_leaf": """float t = TIME * anim * 0.3; float e = edge(u, area); float vig = 1.0 - smoothstep(0.0, 130.0, e);
	float vellum = (noise(p * 0.32) * 0.6 + noise(p * 0.95) * 0.4 - 0.5) * 0.028;
	float glint = smoothstep(0.68, 0.99, sin(u.x * 5.0 + u.y * 4.0 - t) * 0.5 + 0.5) * vig;
	o = mix(c, c * mix(vec3(1.0), c1, 0.38 - 0.22 * flip), 0.24 * vig) + vellum;
	o += c0 * (glint * 0.16 + smoothstep(14.0, 0.0, e) * 0.12);""",
	"impasto": """float e = edge(u, area); float vig = 1.0 - smoothstep(0.0, 150.0, e);
	float tooth = (noise(p * vec2(0.55, 0.16)) + noise(p * vec2(0.16, 0.55))) * 0.5 - 0.5;
	float brush = noise(vec2(u.x * 16.0, u.y * 48.0 + sin(u.x * 10.0) * 1.5));
	o = c + tooth * 0.022;
	o = mix(o, c * c1, vig * 0.22);
	o += c0 * smoothstep(0.65, 0.95, brush) * vig * 0.08;""",
	"neoplastic": """float weave = (noise(p * vec2(0.8, 0.12)) + noise(p * vec2(0.12, 0.8))) * 0.5 - 0.5;
	o = c + weave * 0.025;
	float e = edge(u, area);
	vec3 rim = u.x < 0.06 ? c0 : (u.y > 0.94 ? c1 : c2);
	o = mix(o, rim, smoothstep(10.0, 0.0, e) * 0.24);""",
	"polka_aura": """float t = TIME * anim * 0.32; float e = edge(u, area); float vig = 1.0 - smoothstep(0.0, 120.0, e);
	vec2 g = p / 34.0; vec2 gi = floor(g); vec2 gf = fract(g) - 0.5;
	float rad = (0.08 + 0.14 * vig) * (0.88 + 0.12 * sin(t + hash(gi) * 6.28));
	float dotm = smoothstep(rad + 0.04, rad - 0.04, length(gf)) * smoothstep(0.16, 0.5, vig);
	o = mix(c, c0, dotm * 0.18);""",
	"tempera": """float e = edge(u, area); float vig = 1.0 - smoothstep(0.0, 150.0, e);
	float wash = noise(u * 3.8) * 0.6 + noise(p * 0.45) * 0.4;
	o = c * mix(vec3(1.0), c1, 0.25 * vig);
	o += mix(c0, c2, u.x) * wash * vig * 0.18;
	o -= (hash(p * 0.9) - 0.5) * 0.022;""",
	"chiaroscuro": """float diag = u.x * 0.72 + u.y * 0.52;
	float beam = smoothstep(0.30, 0.0, abs(diag - 0.52));
	float e = edge(u, area); float vig = 1.0 - smoothstep(0.0, 180.0, e);
	o = mix(c, c * c0, beam * 0.24);
	o *= 1.0 - 0.08 * vig;
	o += c2 * beam * 0.035;"""
}
## The colors of an effect: dark first. For the light and the dark half of the theme.
const INKS := {
	"lcd": ["1f3a26 46693f 86a05c c3cf95", "0a2a30 135e63 2fa596 8ff0dc"],
	"phosphor": ["dff3e4 0b5a2a", "03140a 5bff96"], "duo": ["15407c f4f8ff", "0f3a78 f2f7ff"], "news": ["1f1b17 f1ead9", "141d2b f0e6cf"], "dots": ["12b5e0", "ff2f7f"],
	"fiber": ["7f9a5c fbf5e4", "9fb58a f3ecd6"], "pencil": ["1c1c1c fffcf3", "22302a f4f0e2"], "crayon": ["26234a fffdf6", "26234a f6efe4"], "coffee": ["7a4a26 fff4e2", "6a3c1e f8e6cc"], "crt": ["000000 ff4fb0", "000000 38dcff"], "neon": ["ff3d9a 21c8e8", "ff2d8f 19e3ff"], "sprite": ["", ""], "matrix": ["", ""],
	"eink": ["2b2b2a e4e3de", "1b1b1b d8d6cf"], "dusk": ["8fb7d9 ffb072 e86f56", "233a78 ff8a4c 5b2a66"], "aurora": ["59d8c4 8f7cff ff8ad1", "2bf0b0 7a5cff ff5fc4"], "frost": ["9cc4e6", "cfeaff"],
	"ligne": ["5a4a5e fdf0d8", "3f3056 f3dfc4"], "riso": ["15161a fbf4e4", "1b1c22 fbf4e4"], "tape": ["000000 fff0d6", "000000 ffe6c4"], "film": ["141416 fff2dc", "121214 ffe9cc"],
	"caustics": ["4fe8d8 d8f4f8", "28f0d2 0e3848"], "vellum": ["8a6238 faf0d8 f5b654", "5a381a d9c496 ffad42"],
	"synthwave": ["ff2f9a 2be8ff", "ff2a9d 18f0ff"], "stained": ["1aa87a d99a2b 3d7ec8 2a241c", "26d498 f5be4f 5ea2ff 14120f"],
	"thermal": ["fbf4e4 f7a63c d42f5e 3a1560", "0a0420 9b1157 ea580c fef08a"], "woodblock": ["b84a32 f8edd6", "28466a d3cab4"],
	"aqua_glass": ["40c8ff 9ef4e8 6090ff", "18b4f0 48f0d8 5278ff"], "brass_etch": ["6a4b1f f6e8cb f2c14e", "402e12 d6c08e e6b24c"],
	"starlight": ["1f3366 6b48b8 ffe4a8", "0d1638 4a2e8f fff0c2"], "xerox": ["18181b f5f3ed", "08080a e4e0d4"],
	"holo": ["ff70c8 70e8ff", "ff58be 4fe0ff"], "rain_glass": ["486280 9cc8f0", "142034 629cd8"],
	"gold_leaf": ["e8b83a f4e4b4 241c10", "f2c852 281f10 0e0a04"], "impasto": ["f6d052 3868b8", "ffe066 1c3a78"],
	"neoplastic": ["d42020 1c48b8 f5cf1e", "e03228 3868dc f5d430"], "polka_aura": ["141414 ffdc3a", "ff3ca8 1a0c24"],
	"tempera": ["5894d8 f5ead6 e8926a", "4a7ab8 2a2438 e89a6e"], "chiaroscuro": ["fff0d2 2c504c e8b858", "f2cfa0 142c2c d8a448"]
}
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
	m.set_shader_parameter("anim", 1.0 if animate else 0.0)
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
		"news": return Color.html("ddd6c3")
		"eink": return Color.html("dedcd6")
		"ligne", "film", "tape": return Color.html("f8e6c8")
		"dusk": return Color.html("ecd6cc")
		"coffee", "riso", "fiber": return Color.html("fbf1dc")
		"caustics": return Color.html("d8f4f8") if light else Color.html("0a2a38")
		"vellum": return Color.html("f3e4c2") if light else Color.html("281e14")
		"synthwave": return Color.html("fce8ff") if light else Color.html("190d2e")
		"stained": return Color.html("f0f5ef") if light else Color.html("15201c")
		"thermal": return Color.html("f6ecda") if light else Color.html("26103d")
		"woodblock": return Color.html("f4ead3") if light else Color.html("1b2738")
		"aqua_glass": return Color.html("e4f6ff") if light else Color.html("0d2638")
		"brass_etch": return Color.html("f2e3c0") if light else Color.html("241a0f")
		"starlight": return Color.html("e9e6f6") if light else Color.html("0d1430")
		"xerox": return Color.html("edeae3") if light else Color.html("141416")
		"holo": return Color.html("f9f2ff") if light else Color.html("1c162b")
		"rain_glass": return Color.html("e6edf5") if light else Color.html("111927")
		"gold_leaf": return Color.html("f6ead0") if light else Color.html("261d0f")
		"impasto": return Color.html("eef2fc") if light else Color.html("101e40")
		"neoplastic": return Color.html("faf8f2") if light else Color.html("161618")
		"polka_aura": return Color.html("fff6c4") if light else Color.html("1a0e26")
		"tempera": return Color.html("f8f2e8") if light else Color.html("221c34")
		"chiaroscuro": return Color.html("f4ecd8") if light else Color.html("122626")
	return Color.html("faf7f0")


static func ink(kind: String, light: bool) -> Color:
	if not light:
		match kind:
			"lcd": return Color.html("8ff0dc")
			"phosphor": return Color.html("5bff96")
			"duo": return Color.html("f2f7ff")
			"thermal": return Color.html("fde047")
			"synthwave": return Color.html("2be8ff")
			"caustics": return Color.html("4fe8d8")
	return {"lcd": Color.html("1f3a26"), "phosphor": Color.html("0b5a2a"), "duo": Color.html("15407c"), "thermal": Color.html("5a1f70"), "vellum": Color.html("5c3518"), "woodblock": Color.html("a83226")}.get(kind, Color.html("2a3a6a"))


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
		"news":
			var g := Color(l, l, l).lerp(c, 0.45)
			return Color(lerpf(inks[0].r, inks[1].r, g.r), lerpf(inks[0].g, inks[1].g, g.g), lerpf(inks[0].b, inks[1].b, g.b))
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
		"dots":
			return Color(clampf((c.r - l) * 1.35 + l, 0, 1), clampf((c.g - l) * 1.35 + l, 0, 1), clampf((c.b - l) * 1.35 + l, 0, 1))
		"ligne":
			return Color(l, l, l).lerp(c, 0.86) * inks[1]
		"film":
			var m: Color = c * (inks[1] as Color)
			return Color(lerpf(inks[0].r, 1, m.r), lerpf(inks[0].g, 1, m.g), lerpf(inks[0].b, 1, m.b))
		"tape", "fiber", "pencil", "crayon", "coffee", "riso", "vellum", "woodblock", "brass_etch":
			return c * (inks[1] as Color)
		"thermal":
			var th := l if dark else (1.0 - l)
			return (inks[0] as Color).lerp(inks[1], th * 3.0) if th < 0.33 else ((inks[1] as Color).lerp(inks[2], (th - 0.33) * 3.0) if th < 0.66 else (inks[2] as Color).lerp(inks[3], (th - 0.66) * 3.0))
		"caustics", "aqua_glass", "rain_glass":
			return c.lerp(inks[0], 0.14)
		"synthwave", "holo":
			return c.lerp(inks[0], 0.10)
		"xerox":
			return c.lerp((inks[0] as Color).lerp(inks[1], smoothstep(0.16, 0.84, l)), 0.55)
	return c

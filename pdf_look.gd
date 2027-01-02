extends RefCounted
## How PDF pages look on a dark and on a light page: the shaders, and which parts are photos that keep their colors.

const PdfLinks := preload("res://pdf_links.gd")

# Tell the shaders what to do with a part of a page. Any other color is multiplied with the page.
const KEEP := Color(2, 2, 2, 1)          # leave the colors as they are
const WHOLE := Color(5, 5, 5, 1)         # the same for a photo up to its edges, where it is mixed with the white of the page
const LAYERS := Color(6, 6, 6, 1)        # four pictures in one, see layers() in pdf_parts.gd
const PANEL := Color(7, 7, 7, 1)         # a dark box with light text on it: already as it should be
const PANEL_EDGE := Color(8, 0, 0, 1)    # the same where the page around it begins. Green and blue tell the color of the box
const READY := Color(12, 12, 12, 1)       # a page that is dark already, see dark_pages.gd
const TWIN := Color(13, 13, 13, 1)        # the same for one that comes from a PDF, whose letters may have colored edges, see pdf_twins.gd
## How to draw a page. wide: how many points of the picture the whole page would have from left to right
static func page(wide: float) -> Color:
	return Color(10, clampf(wide * 0.0045, 1.6, 40.0), 0, 1)
const BOX := Color(9, 9, 9, 1)           # a box of a strong light color, which gets quite dark to make text on it easy to read
const LIT := Color(1.25, 1, 1, 1)        # paper under uneven light, see lit()
const CUT := Color(3, 3, 3, 1)           # the same, but white around it turns dark with the page
const SHADOW := Color(4, 4, 4, 1)        # the same, and a soft shadow on the white fades into the page

# What judge() says about each cell of a picture
const M_PAGE := 0      # like the rest of the page
const M_PHOTO := 1
const M_CUT := 2       # a photo with white next to it that belongs to the page
const M_SHADOW := 3    # the same with a soft shadow

static var _lock := Mutex.new()
const LIGHT := Vector2i(40, 56)
const VERSION := 3             # counts up when pages are looked at in another way
static var _photos := {}                 # "path|page": see may_have_photos()
static var _light := {}                  # "path|page": see light_at()
static var _keep := {}                   # "path|page": [[Rect2 from 0 to 1 across the page, KEEP, CUT or how much brighter]]

# In between the pixels of a picture: a curve through sixteen of them (Catmull-Rom, in five reads) instead of a straight
# line between four. Letters stay far crisper while a page is zoomed, or when it lies at an angle.
const CUBIC := """
vec4 _cubic(sampler2D t, vec2 uv, vec2 size) {
	vec2 p = uv * size;
	vec2 c = floor(p - 0.5) + 0.5;
	vec2 f = p - c;
	vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
	vec2 w3 = f * f * (-0.5 + 0.5 * f);
	vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f));
	vec2 w12 = 1.0 + f * f * (-2.5 + 1.5 * f) + w2;
	vec2 a = (c - 1.0) / size;
	vec2 b = (c + w2 / w12) / size;
	vec2 d = (c + 2.0) / size;
	vec4 k = vec4(w12.y * w0.x, w12.y * w3.x, w0.y * w12.x, w3.y * w12.x);
	float m = w12.x * w12.y;
	vec4 o = textureLod(t, b, 0.0) * m + textureLod(t, vec2(a.x, b.y), 0.0) * k.x + textureLod(t, vec2(d.x, b.y), 0.0) * k.y
		+ textureLod(t, vec2(b.x, a.y), 0.0) * k.z + textureLod(t, vec2(b.x, d.y), 0.0) * k.w;
	return clamp(o / (m + k.x + k.y + k.z + k.w), 0.0, 1.0);
}

// foot: how many pixels of the picture there are for one of the screen
vec4 _crisp(sampler2D t, vec2 uv, vec2 size, vec2 dx, vec2 dy, float foot) {
	if (foot < 1.3) {
		vec2 off = abs(fract(uv * size) - 0.5);
		return max(off.x, off.y) < 0.02 ? textureLod(t, uv, 0.0) : _cubic(t, uv, size);
	}
	// Smaller than the picture: four places, then the smaller copies of it
	float far = 0.25 * min(sqrt(foot * foot - 1.0) / foot, 1.0);
	vec2 ox = dx * far;
	vec2 oy = dy * far;
	vec4 s = 0.25 * (textureLod(t, uv - ox - oy, 0.0) + textureLod(t, uv + ox - oy, 0.0)
		+ textureLod(t, uv - ox + oy, 0.0) + textureLod(t, uv + ox + oy, 0.0));
	return foot > 2.6 ? mix(s, textureGrad(t, uv, dx * 0.7, dy * 0.7), clamp((foot - 2.6) / 0.8, 0.0, 1.0)) : s;
}
"""

# Text on screens of computers comes with colored edges. They only blur it here, where pages get zoomed and turned dark.
const SAMPLE := """
uniform float fast_mode = 0.0;
uniform float fringes = 1.0;     // whether letters may have colored edges, see above
varying vec4 _v_mod;

void vertex() {
	_v_mod = COLOR;
}

float _spread(vec3 c) {
	return max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
}
""" + CUBIC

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
	float plain_ = 0.0;          // 1: no edge here
	vec2 uv = UV;
	if (_v_mod.r > 4.5 && _v_mod.r < 5.5) {
		// Nothing from closer to the edge than this. The photo gets drawn a little too large to cover what is there.
		vec2 off = min((vec2(3.5) + 0.75 * max(0.0, foot - 1.0)) / sz, REGION_RECT.zw * 0.5);
		uv = clamp(UV, REGION_RECT.xy + off, REGION_RECT.xy + REGION_RECT.zw - off);
	}
	if (fast_mode > 0.5) {
		s = textureGrad(TEXTURE, uv, dx, dy);
	} else {
		s = _crisp(TEXTURE, uv, sz, dx, dy, foot);
		if (foot <= 1.18 && fringes > 0.5 && (_v_mod.r < 11.0 || _v_mod.r > 12.5) && min(s.r, min(s.g, s.b)) < 0.995) {
			vec2 px = vec2(1.0 / sz.x, 0.0);
			vec3 l = textureLod(TEXTURE, uv - px, 0.0).rgb;
			vec3 r = textureLod(TEXTURE, uv + px, 0.0).rgb;
			vec3 third = vec3(1.0 / 3.0);
			float g = dot(s.rgb, third);
			float edge = smoothstep(0.02, 0.08, max(abs(dot(l, third) - g), abs(dot(r, third) - g)));
			plain_ = 1.0 - edge;
			if (edge > 0.0) {
				// The color of the surroundings instead of the one the edge has.
				vec3 l2 = textureLod(TEXTURE, uv - px * 2.0, 0.0).rgb;
				vec3 r2 = textureLod(TEXTURE, uv + px * 2.0, 0.0).rgb;
				vec3 near = (s.rgb + l + r + l2 + r2) * 0.2;
				float plain = 1.0 - smoothstep(0.10, 0.18, _spread(near));
				if (_v_mod.r > 12.5) {
					// Colored letters on a dark page: something between the darkest and the lightest color around
					vec3 low_ = s.rgb;
					vec3 high_ = s.rgb;
					vec3 all_[4] = { l, r, l2, r2 };
					for (int i = 0; i < 4; i++) {
						float t = dot(all_[i], third);
						if (t < dot(low_, third)) {
							low_ = all_[i];
						}
						if (t > dot(high_, third)) {
							high_ = all_[i];
						}
					}
					float a = dot(low_, third);
					vec3 mixed = mix(low_, high_, clamp((g - a) / max(dot(high_, third) - a, 0.01), 0.0, 1.0));
					s.rgb = mix(s.rgb, mixed, edge * (1.0 - plain));
				}
				s.rgb = mix(s.rgb, clamp(near + vec3(g - dot(near, third)), 0.0, 1.0), edge * plain);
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
uniform float low = 0.198747;     // how light the paper is to the eye (Oklab), and the text, see dress()
uniform float high = 0.931151;
uniform float photo_light = 0.9;
uniform vec2 tint = vec2(0.0);    // the color of the paper (Oklab), see TINTS
uniform vec3 sheet = vec3(0.085); // paper and tint together

vec3 _to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 _to_srgb(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

// lines: 0: a box behind text, 1: anything, 2: a thin line. plain: how sure it is that this is no edge of something
vec3 _dark_tone(vec3 c, float lines, float plain) {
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
	// Gray in between is mostly the edge of a letter and may be bright. Light colors are boxes behind text and stay dark.
	float strong = smoothstep(0.06, 0.10, chroma) * (1.0 - smoothstep(0.74, 0.83, l));
	float thin = max(0.0, lines - 1.0);
	float box = smoothstep(0.01, 0.07, chroma) * smoothstep(0.55, 0.8, l) * (1.0 - strong) * (1.0 - thin);
	// Red and dark blue are fine as they are, a sky blue needs more light.
	plain = mix(plain, smoothstep(0.64, 0.72, l), smoothstep(0.04, 0.10, chroma)) * (1.0 - smoothstep(0.75, 0.88, l));
	float up = mix(low, high, pow(x, mix(mix(1.04, 0.80, plain) / dark_pdf_contrast, 1.15, box)));
	// Light but strong colors, like a yellow box, would otherwise sink into the page.
	up += 0.30 * chroma * pow(l, 6.0);
	// Red, blue and orange text needs more light than its place in the middle gives it.
	up += 0.30 * chroma * smoothstep(0.3, 0.5, l) * (1.0 - smoothstep(0.75, 0.88, l));
	// Yellow and orange lines and markers must not end up as a dark brown.
	up = max(up, low + 0.46 * min(lines, 1.0) * smoothstep(0.09, 0.16, chroma) * smoothstep(0.6, 0.7, l));
	// Thin lines in light blue or pink, as charts like them, would be hard to see.
	up = mix(up, max(up, 0.63), thin * smoothstep(0.03, 0.07, chroma));
	ab = ab * colors + tint * (1.0 - 0.6 * clamp((up - low) / (high - low), 0.0, 1.0));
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

vec3 _dark_color(vec3 c, float lines) {
	return _dark_tone(c, lines, 0.0);
}

vec3 _dark_page(vec3 c) {
	// Most of a page is nothing but paper.
	return min(c.r, min(c.g, c.b)) > 0.995 ? sheet : _dark_color(c, 1.0);
}

// A photo. glare: how bright all of it is. The bright parts of a bright one would dazzle in the dark.
vec3 _photo(vec3 c, float glare) {
	return c * photo_light * (1.0 - 0.18 * clamp(glare, 0.0, 1.0) * smoothstep(0.5, 1.0, dot(c, vec3(0.2126, 0.7152, 0.0722))));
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


## The way the eye sees colors: how light, how much from green to red, how much from blue to yellow
static func oklab(c: Color) -> Vector3:
	var n := c.srgb_to_linear()
	var l := pow(0.4122214708 * n.r + 0.5363325363 * n.g + 0.0514459929 * n.b, 1.0 / 3.0)
	var m := pow(0.2119034982 * n.r + 0.6806995451 * n.g + 0.1073969566 * n.b, 1.0 / 3.0)
	var s := pow(0.0883024619 * n.r + 0.2817188376 * n.g + 0.6299787005 * n.b, 1.0 / 3.0)
	return Vector3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


static func from_oklab(v: Vector3) -> Color:
	var l := pow(v.x + 0.3963377774 * v.y + 0.2158037573 * v.z, 3.0)
	var m := pow(v.x - 0.1055613458 * v.y - 0.0638541728 * v.z, 3.0)
	var s := pow(v.x - 0.0894841775 * v.y - 1.2914855480 * v.z, 3.0)
	return Color(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s, -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s, -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s).clamp().linear_to_srgb()


## Hands a dark shader what the settings say
static func dress(m: ShaderMaterial, look: Dictionary, contrast: float) -> void:
	m.set_shader_parameter("dark_pdf_contrast", contrast)
	for k: String in ["paper", "colors", "photo_light"]:
		m.set_shader_parameter(k, float(look[k]))
	var lab := oklab(Color(look["paper"], look["paper"], look["paper"]))
	if look.get("tint") is Color:
		# The paper of the note, or a color of its own: Color(0, a, b)
		var t: Color = look["tint"]
		lab = Vector3(t.r if t.r > 0.0 else lab.x, t.g, t.b)
	m.set_shader_parameter("low", lab.x)
	m.set_shader_parameter("tint", Vector2(lab.y, lab.z))
	var c := from_oklab(lab)
	m.set_shader_parameter("sheet", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("high", oklab(Color(look["text"], look["text"], look["text"])).x)


static func _layer_code() -> String:
	var out := LAYER_HEAD
	for p: Array in [["page", "0.0, 0.0"], ["black", "0.5, 0.0"], ["white", "0.0, 0.5"]]:
		out += PICK % [p[0], p[1], p[0], p[0], p[0], p[0]]
	return out + LAYER_BODY


## For anything else that gets drawn at another size than it has, or at an angle: pictures, and the whole canvas when turned
static func picture_code() -> String:
	return "shader_type canvas_item;\nuniform float fast_mode = 0.0;\n" + CUBIC + """
varying vec4 _v_mod;

void vertex() {
	_v_mod = COLOR;
}

void fragment() {
	if (fast_mode < 0.5) {
		vec2 size = max(vec2(1.0), vec2(textureSize(TEXTURE, 0)));
		vec2 dx = dFdx(UV);
		vec2 dy = dFdy(UV);
		COLOR = _v_mod * _crisp(TEXTURE, UV, size, dx, dy, max(length(dx * size), length(dy * size)));
	} else {
		COLOR = _v_mod * texture(TEXTURE, UV);
	}
}
"""


static func light_code() -> String:
	return "shader_type canvas_item;\nuniform float ink = 0.0;\n" + SAMPLE + "\nvoid fragment() {\n" + _layer_code() + """
		COLOR = vec4(page, max(much, grid.b) * grid.r);
	} else {
""" + SAMPLE_BODY + """
	if (_v_mod.r <= 1.5) {
		s.rgb *= _v_mod.a < 0.75 ? _v_mod.rgb * 8.0 : _v_mod.rgb;
		s.rgb = pow(s.rgb, vec3(1.0 + ink));
	}
	COLOR = s;
	}
}
"""


static func dark_code() -> String:
	return "shader_type canvas_item;\n" + SAMPLE + DARK_CODE + "\nvoid fragment() {\n" + _layer_code() + """
		// What lies on a photo as a label keeps its color, the rest gets dark like the page.
		vec3 under = mix(_dark_page(rest), _photo(rest, _v_mod.g), grid.b);
		// At the edge between a photo and a dark box
		under = mix(under, _panel(rest), smoothstep(0.0, 0.05, much) * (1.0 - smoothstep(0.25, 0.4, dot(rest, vec3(1.0 / 3.0)))));
		vec3 o = _photo(photo, _v_mod.g);
		if (grid.g > 0.02) {
			o = mix(o, _cut_out(photo, o, grid.g), smoothstep(0.02, 0.3, grid.g));
		}
		COLOR = vec4(under * (1.0 - much) + o * much, grid.r * smoothstep(0.0, 0.02, max(near_photo, grid.b)));
	} else {
""" + SAMPLE_BODY + """
	if (_v_mod.r > 11.0) {
		COLOR = s;
	} else if (_v_mod.a < 0.75 && _v_mod.r < 1.5) {
		// Paper under uneven light, see draw_lit()
		vec3 c = min(s.rgb * _v_mod.rgb * 8.0, vec3(1.0));
		vec3 o;
		if (_v_mod.a > 0.45) {
			o = _dark_page(c);
		} else if (_v_mod.a > 0.3) {
			o = _dark_color(c, 0.0);
		} else {
			o = _v_mod.a > 0.2 ? _cut_out(c, _photo(c, 0.0), 0.0) : _panel(c);
		}
		COLOR = vec4(o, s.a);
	} else if (_v_mod.r > 8.5 && _v_mod.r < 9.5) {
		vec3 o = _dark_color(s.rgb, 0.0);
		if (_v_mod.r > 9.1) {
			// White words on a light color, see _light_words() in picture_look.gd
			vec3 box = vec3(floor(_v_mod.g / 32.0), mod(_v_mod.g, 32.0), _v_mod.b) / 31.0;
			vec3 way = vec3(1.0) - box;
			float t = smoothstep(0.12, 0.9, dot(s.rgb - box, way) / max(dot(way, way), 0.01));
			o = mix(o, _dark_color(vec3(0.0), 0.0), t);
		}
		COLOR = vec4(o, s.a);
	} else if (_v_mod.r > 6.5 && _v_mod.r < 9.5) {
		vec3 o = _panel(s.rgb);
		if (_v_mod.r > 7.5) {
			// The color of the box is known here. In between it and the white of the page: its soft edge
			vec3 box = vec3(floor(_v_mod.g / 32.0), mod(_v_mod.g, 32.0), _v_mod.b) / 31.0;
			vec3 way = vec3(1.0) - box;
			float t = clamp(dot(s.rgb - box, way) / max(dot(way, way), 0.01), 0.0, 1.0);
			float other = smoothstep(0.08, 0.2, distance(s.rgb, box + way * t));
			vec3 next = mix(o, _dark_color(s.rgb, 0.0), smoothstep(0.3, 0.5, dot(s.rgb, vec3(0.2126, 0.7152, 0.0722))));
			o = mix(mix(_panel(box), _dark_color(vec3(1.0), 0.0), t), next, max(other, smoothstep(0.8, 0.95, t)));
		}
		COLOR = vec4(o, s.a);
	} else if (_v_mod.r > 1.5 && _v_mod.r < 9.5) {
		vec3 o = _photo(s.rgb, _v_mod.g);
		if (_v_mod.r > 2.5 && _v_mod.r < 4.5) {
			o = _cut_out(s.rgb, o, _v_mod.r - 3.0);
		}
		COLOR = vec4(o, s.a);
	} else {
		if (_v_mod.r < 1.5) {
			s.rgb = min(s.rgb * _v_mod.rgb, vec3(1.0));
		}
		vec3 o = sheet;
		if (min(s.r, min(s.g, s.b)) <= 0.995) {
			o = _dark_tone(s.rgb, 1.0, plain_);
			float strong = _spread(s.rgb);
			if (_v_mod.r > 9.5 && fast_mode < 0.5 && strong > 0.02) {
				// Its color without the paper that is mixed in at its edge
				vec3 core = s.rgb;
				float most = strong;
				for (int i = 0; i < 4; i++) {
					vec2 way = i < 2 ? vec2(float(i) * 2.0 - 1.0, 0.0) : vec2(0.0, float(i) * 2.0 - 5.0);
					vec3 there = textureLod(TEXTURE, uv + way / sz, 0.0).rgb;
					float much = _spread(there);
					if (much > most) {
						most = much;
						core = there;
					}
				}
				// A thin line or a letter has its color on a few sides around it, an area on five or more.
				float far = distance(core, vec3(1.0));
				vec2 step_ = vec2(_v_mod.g) / sz;
				float same = 0.0;
				for (int i = 0; i < 8; i++) {
					float turn = float(i) * 0.785398;
					vec3 there = textureLod(TEXTURE, uv + vec2(cos(turn), sin(turn)) * step_, 0.0).rgb;
					same += 1.0 - smoothstep(0.25, 0.5, distance(there, core) / far);
				}
				float much = strong / most;
				float thin = (1.0 - smoothstep(3.3, 4.8, same)) * smoothstep(0.08, 0.13, most);
				// Between two colors there is no paper.
				thin *= 1.0 - smoothstep(0.10, 0.20, distance(s.rgb, mix(vec3(1.0), core, much)));
				if (thin > 0.0) {
					o = mix(o, mix(sheet, _dark_tone(core, 2.0, 1.0), much), thin);
				}
			}
		}
		COLOR = vec4(o, s.a);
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
	if img == null or img.is_empty() or img.is_compressed() or kept(path, page) != null or _recall(path, page):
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
			out = (apart.get("clean", []) as Array).duplicate()
		if apart != null and apart.get("full", false) and Array(_tones(img, all, 28)).filter(func(v: float) -> bool: return v < 0.5).size() > 28 * 28 * 0.6:
			# A dark photo behind everything: what is on it was made for it.
			out = [[all, WHOLE]]
		var done: bool = out.size() == 1 and out[0][1] == WHOLE
		var sheets := out.filter(func(k: Array) -> bool: return k[1] == LIT)
		for k: Array in load("res://pdf_areas.gd").find(img, path, page, apart) if not done else []:
			for s: Array in sheets:
				if (s[0] as Rect2).has_point((k[0] as Rect2).get_center()):
					# Under uneven light a box needs both: more light and its own way of getting dark.
					k = [k[0], LIT, s[2], s[3], {PANEL.r: 0.125, BOX.r: 0.375}.get((k[1] as Color).r, 0.25), s[0], []]
					break
			out.append(k)
	if apart == null and not (out.size() == 1 and out[0][1] == WHOLE):
		var until := Time.get_ticks_msec() + 300
		for r: Rect2 in _joined(PdfLinks.with_file(path, _pictures.bind(page))):
			if r.size.x < 0.02 or r.size.y < 0.015:
				continue
			if Time.get_ticks_msec() < until:
				out.append_array(_inside_picture(img, r))
			elif _is_photo(img, r):
				out.append([r, WHOLE])
	var light := _light_of(img, out, apart)
	for k: Array in out:
		if k.size() == 2 and (k[1] as Color).r > 1.5 and (k[1] as Color).r < 5.5:
			k.append(_glare(light, k[0]))
	_lock.lock()
	if _keep.size() > 3000:
		_keep.clear()
		_light.clear()
		_photos.clear()
	_keep["%s|%d" % [path, page]] = out
	_light["%s|%d" % [path, page]] = light
	_photos["%s|%d" % [path, page]] = apart == null or apart.has("black")
	_lock.unlock()
	if apart != null or out.size() == 1:
		_remember(path, page, [VERSION, out, light, apart == null or apart.has("black")])


## Has a page photos that need layers of their own (pdf_parts.gd)? Only sure when it says no.
static func may_have_photos(path: String, page: int) -> bool:
	_lock.lock()
	var got: bool = _photos.get("%s|%d" % [path, page], true)
	_lock.unlock()
	return got


# What was found out about a page stays the same as long as the file does.
static func _place(path: String, page: int) -> String:
	return PDFImporter.get_thumb_cache_path(path, page).get_basename() + ".look"


static func _remember(path: String, page: int, what: Array) -> void:
	PDFImporter._ensure_pdf_thumbs_dir()
	var f := FileAccess.open(_place(path, page), FileAccess.WRITE)
	if f != null:
		f.store_var(what)


## What judge() said about the pictures in a file, by their numbers in it
static func remember_pictures(path: String, pics: Dictionary) -> void:
	PDFImporter._ensure_pdf_thumbs_dir()
	var f := FileAccess.open(_place(path, 0) + "s", FileAccess.WRITE)
	if f != null:
		f.store_var([VERSION, pics])


static func recall_pictures(path: String) -> Dictionary:
	var f := FileAccess.open(_place(path, 0) + "s", FileAccess.READ)
	var got: Variant = f.get_var() if f != null and f.get_length() > 8 else null
	return got[1] if got is Array and got.size() == 2 and got[0] == VERSION and got[1] is Dictionary else {}


static func _recall(path: String, page: int) -> bool:
	var place := _place(path, page)
	if not FileAccess.file_exists(place):
		return false
	var f := FileAccess.open(place, FileAccess.READ)
	var got: Variant = f.get_var() if f != null and f.get_length() > 8 else null
	if not got is Array or got.size() != 4 or got[0] != VERSION or not got[1] is Array or not got[2] is PackedFloat32Array:
		return false
	_lock.lock()
	_keep["%s|%d" % [path, page]] = got[1]
	_light["%s|%d" % [path, page]] = got[2]
	_photos["%s|%d" % [path, page]] = got[3]
	_lock.unlock()
	return true


## The color to draw an entry of kept() with
static func mark(k: Array) -> Color:
	var c: Color = k[1]
	return Color(c.r, k[2], 0, 1) if k.size() == 3 else c


# How much of a glare a part of the page would be. at: its place on the page
static func _glare(light: PackedFloat32Array, at: Rect2) -> float:
	var a := Vector2i((at.position * Vector2(LIGHT)).floor()).clamp(Vector2i.ZERO, LIGHT - Vector2i.ONE)
	var b := Vector2i((at.end * Vector2(LIGHT)).ceil()).clamp(a + Vector2i.ONE, LIGHT)
	var sum := 0.0
	for y in range(a.y, b.y):
		for x in range(a.x, b.x):
			sum += absf(light[y * LIGHT.x + x])
	return smoothstep(0.4, 0.8, sum / ((b.x - a.x) * (b.y - a.y)))


## The same for a photo that is known by its place only
static func glare_at(path: String, page: int, at: Rect2) -> float:
	_lock.lock()
	var got: PackedFloat32Array = _light.get("%s|%d" % [path, page], PackedFloat32Array())
	_lock.unlock()
	return _glare(got, at) if not got.is_empty() else 0.0


# How light a page is, in a grid. Negative where it turns dark.
static func _light_of(img: Image, out: Array, apart: Variant) -> PackedFloat32Array:
	var small := img.get_region(Rect2i(Vector2i.ZERO, img.get_size()))
	small.convert(Image.FORMAT_RGB8)
	small.resize(LIGHT.x, LIGHT.y, Image.INTERPOLATE_BILINEAR if img.get_width() < 300 else Image.INTERPOLATE_TRILINEAR)
	var on := PackedByteArray()
	on.resize(LIGHT.x * LIGHT.y)
	for k: Array in out:
		var r: Rect2 = k[0]
		var code := (k[1] as Color).r
		if code < 1.5 and k[1] != LIT:
			continue
		var kept := code > 1.5 and code < 5.5
		for y in range(int(r.position.y * LIGHT.y + 0.5), int(r.end.y * LIGHT.y + 0.5)):
			for x in range(int(r.position.x * LIGHT.x + 0.5), int(r.end.x * LIGHT.x + 0.5)):
				on[y * LIGHT.x + x] = 1 if kept else 0
	var there: Image = apart.get("there") if apart is Dictionary else null
	var at: Rect2 = apart["at"] if there != null else Rect2()
	var light := PackedFloat32Array()
	light.resize(LIGHT.x * LIGHT.y)
	for y in LIGHT.y:
		for x in LIGHT.x:
			var c := small.get_pixel(x, y)
			var l := maxf(0.004, c.get_luminance())
			var i := y * LIGHT.x + x
			var kept := on[i] == 1
			if there != null and not kept:
				var q := (Vector2((x + 0.5) / LIGHT.x, (y + 0.5) / LIGHT.y) - at.position) / at.size
				kept = Rect2(0, 0, 1, 1).has_point(q) and there.get_pixelv(Vector2i(q * Vector2(there.get_size()))).r > 0.5
			light[i] = l if kept else -l
	return light


## How light a place on a page is that keeps its colors. Negative for other places.
static func light_at(path: String, page: int, at: Vector2) -> float:
	_lock.lock()
	var got: PackedFloat32Array = _light.get("%s|%d" % [path, page], PackedFloat32Array())
	_lock.unlock()
	if got.is_empty():
		return -1.0
	var p := Vector2i((at * Vector2(LIGHT)).clamp(Vector2.ZERO, Vector2(LIGHT) - Vector2.ONE))
	return got[p.y * LIGHT.x + p.x]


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
	var known := judge(img.get_region(whole), null, r.get_area() > 0.55)
	var all := [[r, known["gain"]]] if known.has("gain") else []
	if known.has("light"):
		all = [lit(known["light"], Transform2D(Vector2(r.size.x, 0), Vector2(0, -r.size.y), Vector2(r.position.x, r.end.y)), r)]
	if not known["photo"]:
		return all
	if known.get("whole", false):
		return [[r, WHOLE]]
	return all + boxes(known["marks"], known["w"], known["h"], r, known["size"])


## What was found out about a picture cell by cell, as parts of the page. r: where the picture is
static func boxes(marks: PackedByteArray, cw: int, ch: int, r: Rect2, size := Vector2.ZERO) -> Array:
	if size == Vector2.ZERO:
		size = Vector2(cw, ch)
	var all := []
	var open := {}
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
	for box: Array in all:
		var b: Rect2 = box[0]
		box[0] = Rect2(r.position + b.position / size * r.size, b.size / size * r.size).intersection(r)
	return all


## Looks at a picture: is it a photo, which parts of it are one, is it paper with something drawn on it?
## {"photo": bool, "whole": all of it, "marks": M_... for each cell, "w", "h": how many, "size": the same, exactly,
## "gain": how much brighter the paper should be}. black: the picture as a black shape on white, if it has clear parts
## sheet: it fills most of the page, like a scan
static func judge(img: Image, black: Image, sheet := false) -> Dictionary:
	if not sheet:
		var banner := _banner(img, black)
		if not banner.is_empty():
			return banner
	var lit := {}
	var out := _judge(img, black, lit, sheet)
	if lit.has("light"):
		out.erase("gain")
		if out.get("whole", false):
			out = {"photo": false}
		out["light"] = lit["light"]
	return out


# Much of it one field of a strong color, like a banner: what is written on it is made for that color, so that part keeps
# its colors. White beside the field is still paper. {} if it isn't one.
static func _banner(img: Image, black: Image) -> Dictionary:
	const W := 96
	var h := clampi(roundi(W * float(img.get_height()) / img.get_width()), 4, W * 2)
	var part := img.duplicate() as Image
	part.resize(W * 2, h * 2, Image.INTERPOLATE_NEAREST)
	part.convert(Image.FORMAT_RGB8)
	var d := part.get_data()
	if black != null:
		var m := black.duplicate() as Image
		m.resize(W, h, Image.INTERPOLATE_NEAREST)
		m.convert(Image.FORMAT_L8)
		var holes := 0
		for v in m.get_data():
			if v > 6:
				holes += 1
		if holes > W * h / 20:
			return {}
	var strong := PackedByteArray()
	strong.resize(W * h)
	var many := 0
	var white := 0
	for i in W * h * 4:
		var r := d[i * 3]
		var g := d[i * 3 + 1]
		var b := d[i * 3 + 2]
		var l := (r * 54 + g * 183 + b * 19) >> 8
		if maxi(r, maxi(g, b)) - mini(r, mini(g, b)) > 90 and l < 170:
			strong[(i / (W * 2) / 2) * W + (i % (W * 2)) / 2] += 1
			many += 1
		elif l > 240:
			white += 1
	if many <= W * h * 2:
		return {}
	if white < W * h * 2 / 5:
		return {"photo": true, "whole": true}
	# The cells of the field, and what lies inside of it: between two of its cells across and above or below one.
	var marks := PackedByteArray()
	marks.resize(W * h)
	for y in h:
		for x in W:
			var sides := [false, false, false, false]
			for k in W:
				if strong[y * W + k] >= 2:
					sides[0 if k <= x else 1] = true
					if k == x:
						sides[1] = true
			for k in h:
				if strong[k * W + x] >= 2:
					sides[2 if k <= y else 3] = true
			if strong[y * W + x] >= 2 or sides[0] and sides[1] and (sides[2] and sides[3]):
				marks[y * W + x] = M_PHOTO
	return {"photo": true, "whole": false, "marks": marks, "w": W, "h": h, "size": Vector2(W, h), "solid": true}


# Is much of it black in large pieces, not just in strokes? Then it shows a thing, like the panels of a satellite.
static func _dark_masses(lum: PackedByteArray, w: int, h: int) -> bool:
	var inner := 0
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var i := y * w + x
			if lum[i] < 48 and lum[i - 1] < 48 and lum[i + 1] < 48 and lum[i - w] < 48 and lum[i + w] < 48:
				inner += 1
	return inner > w * h * 0.22


static func _judge(img: Image, black: Image, lit: Dictionary, sheet := false) -> Dictionary:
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
			var in_it := _judge(part, null, {})
			in_it.erase("gain")
			return in_it if not in_it.get("whole", false) else {"photo": false}
	part.resize(less.x, less.y, Image.INTERPOLATE_NEAREST)
	part.convert(Image.FORMAT_RGB8)
	var d := part.get_data()
	var w := part.get_width()
	var h := part.get_height()
	var n := w * h
	var light_on := _paper(d, w, h, sheet) if black == null and n > 4000 else {}
	if light_on.has("even"):
		# Gray or yellowed paper with something written on it. The tones of the letter edges don't make it a photo.
		var c: Color = light_on["even"]
		return {"photo": false, "gain": Color(minf(1.5, 1.03 / c.r), minf(1.5, 1.03 / c.g), minf(1.5, 1.03 / c.b), 1.0)}
	if not light_on.is_empty():
		_flatten(d, w, h, light_on)
		lit["light"] = light_on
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
		var is_photo := (rich and flat < n * 0.7 and soft > n * 0.6) or (not sheet and _bright_photo(lum, w, h))
		return {"photo": is_photo, "whole": is_photo}
	# A thing with large black parts in front of white: flat as they are, they belong to a photo and are not ink.
	if white and rich and black == null and not sheet and in_photos < n * 0.3 and _dark_masses(lum, w, h):
		for k in cw * ch:
			if paper[k] + plain[k] <= 3 and kind[k] == 0:
				kind[k] = 1
				in_photos += C * C
	if in_photos == 0:
		if (photo and not white) or (not sheet and _bright_photo(lum, w, h)):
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


# Snow, clouds, a pale or washed out photo: hardly anything dark or strong, so nothing above sees it. But there is no
# white ground, no sharp edge as letters and lines have them, and light goes up and down in a way no plain change of
# color does. Not for pictures that fill a page: those may be the texture of the paper.
static func _bright_photo(lum: PackedByteArray, w: int, h: int) -> bool:
	const B := 8
	if w < B * 4 or h < B * 4:
		return false
	var white := 0
	var sharp := 0
	var dark := 0
	for i in w * h:
		var v := lum[i]
		if v >= 250:
			white += 1
		elif v < 100:
			dark += 1
		if i % w < w - 1 and absi(v - lum[i + 1]) > 40:
			sharp += 1
	if white > w * h * 0.3 or sharp > w * h * 0.012 or dark > w * h * 0.2:
		return false
	var bw := w / B
	var bh := h / B
	var mean := PackedFloat32Array()
	mean.resize(bw * bh)
	for y in bh * B:
		for x in bw * B:
			mean[y / B * bw + x / B] += float(lum[y * w + x]) / (B * B)
	var bends := PackedFloat32Array()
	for y in bh:
		for x in bw:
			var k := y * bw + x
			if x > 0 and x < bw - 1:
				bends.append(absf(mean[k - 1] - 2.0 * mean[k] + mean[k + 1]))
			if y > 0 and y < bh - 1:
				bends.append(absf(mean[k - bw] - 2.0 * mean[k] + mean[k + bw]))
	# In the middle of them all: a drawing on a plain ground bends only where its lines are.
	bends.sort()
	return not bends.is_empty() and bends[bends.size() / 2] > 2.0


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


# A sheet of paper under uneven light: how light and what color it is in each part of the picture.
# {} if it isn't paper, or white paper. {"even": Color} if the light is the same all over. d: its points, three bytes each
static func _paper(d: PackedByteArray, w: int, h: int, sheet: bool) -> Dictionary:
	var bw := clampi(w / 8, 6, 20)
	var bh := clampi(h / 8, 6, 20)
	var n := bw * bh
	var tone := PackedVector3Array()
	tone.resize(n)
	var sure := PackedFloat32Array()
	sure.resize(n)
	var good := 0
	for by in bh:
		for bx in bw:
			var bins := PackedInt32Array()
			bins.resize(34)
			var x0 := bx * w / bw
			var x1 := (bx + 1) * w / bw
			var y0 := by * h / bh
			var y1 := (by + 1) * h / bh
			var most := 0
			for y in range(y0, y1):
				for x in range(x0, x1):
					var i := (y * w + x) * 3
					var l := (d[i] * 54 + d[i + 1] * 183 + d[i + 2] * 19) >> 11
					bins[l] += 1
			# The paper is the most common of the light tones.
			var count := (x1 - x0) * (y1 - y0)
			var top := 31
			var seen := 0
			while top > 0:
				seen += bins[top]
				if seen > count * 0.05:
					break
				top -= 1
			var best := top
			for l in range(maxi(0, int(top * 0.7)), top + 1):
				var c := bins[l] + bins[l + 1] + (bins[l - 1] if l > 0 else 0)
				if c > most:
					most = c
					best = l
			var sum := Vector3.ZERO
			var many := 0
			for y in range(y0, y1):
				for x in range(x0, x1):
					var i := (y * w + x) * 3
					var l := (d[i] * 54 + d[i + 1] * 183 + d[i + 2] * 19) >> 11
					if absi(l - best) < 2:
						sum += Vector3(d[i], d[i + 1], d[i + 2])
						many += 1
			var k := by * bw + bx
			tone[k] = sum / maxf(1.0, many) / 255.0
			sure[k] = float(many) / count
			good += 1 if sure[k] > 0.42 else 0
	if good < n * 0.88:
		return {}
	if sheet and _is_drawn(tone, bw, bh):
		return {}
	# Boxes and pictures on the paper are not the paper: where a block differs from all around it, they decide.
	var first := tone.duplicate()
	for round in 3:
		var before := tone.duplicate()
		for y in bh:
			for x in bw:
				var near: Array[Vector3] = []
				for q: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1)]:
					var u := x + q.x
					var v := y + q.y
					if u >= 0 and v >= 0 and u < bw and v < bh:
						near.append(before[v * bw + u])
				near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
				var mid := near[near.size() / 2]
				var here := before[y * bw + x]
				var most := near[-1]
				if x < 2 or y < 2 or x > bw - 3 or y > bh - 3:
					# The fold of a book, the edge of a scan: dark all along the side
					var along: Array[Vector3] = []
					for q: int in [-2, -1, 0, 1, 2]:
						var u := x if x < 2 or x > bw - 3 else x + q
						var v := y + q if x < 2 or x > bw - 3 else y
						if u >= 0 and v >= 0 and u < bw and v < bh:
							along.append(first[v * bw + u])
					along.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
					var side := along[along.size() / 2]
					if side.y < mid.y * 0.8:
						tone[y * bw + x] = side
						continue
				if here.y < mid.y * (0.86 if sure[y * bw + x] < 0.4 else 0.6) or here.y > most.y * 1.1 or _tint(here).distance_to(_tint(mid)) > 0.07:
					tone[y * bw + x] = mid
	var least := 2.0
	var top_ := 0.0
	var steps := 0
	var pairs := 0
	var tint := Vector3.ZERO
	for y in bh:
		for x in bw:
			var c := tone[y * bw + x]
			least = minf(least, c.y)
			top_ = maxf(top_, c.y)
			tint += _tint(c) / n
			for o: float in [tone[y * bw + x + 1].y if x < bw - 1 else -1.0, tone[y * bw + x + bw].y if y < bh - 1 else -1.0]:
				if o >= 0.0:
					pairs += 1
					steps += 1 if absf(log(maxf(0.02, o) / maxf(0.02, c.y))) > 0.42 else 0
	var tints := 0.0
	for c in first:
		tints += _tint(c).distance_to(tint) / n
	if least < 0.1 or tints > 0.1 or steps > pairs * 0.1 or maxf(tint.x, maxf(tint.y, tint.z)) - minf(tint.x, minf(tint.y, tint.z)) > 0.4:
		return {}
	var even := least > 0.72 and top_ - least < 0.05
	if least > 0.93 or (not even and not sheet and (least > 0.7 or top_ > 0.98)):
		return {}                    # white enough, see _brighter()
	# Most of it has to be bare paper, with something thin on it.
	var bare := 0
	var ink := 0
	var thick := 0
	var tested := 0
	var where := PackedInt32Array()
	where.resize(n)
	for y in range(1, h - 1, 2):
		for x in range(1, w - 1):
			var l := d[(y * w + x) * 3 + 1] / 255.0
			var k := (y * bh / h) * bw + x * bw / w
			var c := tone[k].y
			tested += 1
			if l > c * 0.86:
				bare += 1
			elif l < c * 0.72:
				ink += 1
				where[k] += 1
				if d[(y * w + x - 1) * 3 + 1] / 255.0 < c * 0.72 and d[(y * w + x + 1) * 3 + 1] / 255.0 < c * 0.72 and d[((y - 1) * w + x) * 3 + 1] / 255.0 < c * 0.72 and d[((y + 1) * w + x) * 3 + 1] / 255.0 < c * 0.72:
					thick += 1
	var written := 0
	for c in where:
		if c > 1:
			written += 1
	if written < n * 0.1 or bare < tested * 0.6 or ink < tested * 0.004 or thick > ink * 0.25:
		return {}
	if even:
		var mean := Vector3.ZERO
		for c in tone:
			mean += c / n
		return {"even": Color(maxf(0.05, mean.x), maxf(0.05, mean.y), maxf(0.05, mean.z))}
	var gains := PackedColorArray()
	for c in tone:
		gains.append(Color(minf(6.0, 1.03 / maxf(0.05, c.x)), minf(6.0, 1.03 / maxf(0.05, c.y)), minf(6.0, 1.03 / maxf(0.05, c.z))))
	return {"w": bw, "h": bh, "gains": gains}


# A picture made by a program: pure white, and right beside it flat areas of a color, however large. Light on paper
# never does that, it fades.
static func _is_drawn(tone: PackedVector3Array, bw: int, bh: int) -> bool:
	var white := 0
	var jumps := 0
	var soft := 0
	for y in bh:
		for x in bw:
			var c := tone[y * bw + x]
			if minf(c.x, minf(c.y, c.z)) < 0.97:
				continue
			white += 1
			for q: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var u := x + q.x
				var v := y + q.y
				if u < 0 or v < 0 or u >= bw or v >= bh:
					continue
				var o := tone[v * bw + u]
				var less := minf(o.x, minf(o.y, o.z))
				if less < 0.9:
					jumps += 1
				elif less < 0.965:
					soft += 1
	return white * 7 > bw * bh and jumps > soft * 2


static func _tint(c: Vector3) -> Vector3:
	return c / maxf(0.03, (c.x + c.y + c.z) / 3.0)


## How much brighter a picture gets at a place (0 to 1 across it). light: what _paper() returned
static func gain_at(light: Dictionary, p: Vector2) -> Color:
	var bw: int = light["w"]
	var bh: int = light["h"]
	var g: PackedColorArray = light["gains"]
	var q := Vector2(p.x * bw - 0.5, p.y * bh - 0.5)
	var x := clampi(int(q.x), 0, bw - 2)
	var y := clampi(int(q.y), 0, bh - 2)
	var k := y * bw + x
	# Towards the edges it goes on the way it did before.
	return g[k].lerp(g[k + 1], q.x - x).lerp(g[k + bw].lerp(g[k + bw + 1], q.x - x), q.y - y).clamp(Color(0.9, 0.9, 0.9), Color(8, 8, 8))


static func _flatten(d: PackedByteArray, w: int, h: int, light: Dictionary) -> void:
	var step := 4
	for y in range(0, h, step):
		for x in range(0, w, step):
			var g := gain_at(light, Vector2((x + 2.0) / w, (y + 2.0) / h))
			var r := int(g.r * 256.0)
			var gr := int(g.g * 256.0)
			var b := int(g.b * 256.0)
			for v in range(y, mini(h, y + step)):
				for u in range(x, mini(w, x + step)):
					var i := (v * w + u) * 3
					d[i] = mini(255, d[i] * r >> 8)
					d[i + 1] = mini(255, d[i + 1] * gr >> 8)
					d[i + 2] = mini(255, d[i + 2] * b >> 8)


## The same for a part of a page, as a grid to draw it with: [Rect2, LIT, columns, rows, how much brighter at each corner].
## to: where the corners of the picture end up on the page
static func lit(light: Dictionary, to: Transform2D, r: Rect2) -> Array:
	var back := to.affine_inverse()
	var c := maxi(light["w"], light["h"])
	var g := PackedColorArray()
	for y in c + 1:
		for x in c + 1:
			var q := back * (r.position + r.size * Vector2(x, y) / c)
			g.append(gain_at(light, Vector2(q.x, 1.0 - q.y)))
	return [r, LIT, c, g, 0.5, r, []]


# Draws such a grid. on: which part of the page, page: where the whole page is, part: what the texture shows of it
static func draw_lit(ci: CanvasItem, k: Array, tex: Texture2D, page: Rect2, part: Rect2) -> void:
	var old: Array = k[6]
	if old.is_empty() or old[0] != part:
		k[6] = _lit_mesh(k, part)     # the same for every frame
		old = k[6]
	if old.size() > 1:
		var at := Transform2D(Vector2(page.size.x, 0), Vector2(0, page.size.y), page.position)
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), old[1], at * (old[2] as PackedVector2Array), old[3], old[2], PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


static func _lit_mesh(k: Array, part: Rect2) -> Array:
	var r: Rect2 = k[5]
	var on := (k[0] as Rect2).intersection(r).intersection(part)
	if not on.has_area():
		return [part]
	var c: int = k[2]
	var gains: PackedColorArray = k[3]
	var xs := PackedFloat32Array([on.position.x])
	var ys := PackedFloat32Array([on.position.y])
	for i in range(1, c):
		var x := r.position.x + r.size.x * i / c
		var y := r.position.y + r.size.y * i / c
		if x > on.position.x and x < on.end.x:
			xs.append(x)
		if y > on.position.y and y < on.end.y:
			ys.append(y)
	xs.append(on.end.x)
	ys.append(on.end.y)
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for y in ys:
		for x in xs:
			var q := ((Vector2(x, y) - r.position) / r.size * c).clamp(Vector2.ZERO, Vector2(c, c) * 0.9999)
			var a := Vector2i(q)
			var f := q - Vector2(a)
			var i := a.y * (c + 1) + a.x
			# Divided by 8 to stay clear of the marks above. How solid it is tells the shader.
			var g := gains[i].lerp(gains[i + 1], f.x).lerp(gains[i + c + 1].lerp(gains[i + c + 2], f.x), f.y) / 8.0
			cols.append(Color(g.r, g.g, g.b, k[4]))
			uvs.append((Vector2(x, y) - part.position) / part.size)
	var w := xs.size()
	for y in ys.size() - 1:
		for x in w - 1:
			var i := y * w + x
			idx.append_array(PackedInt32Array([i, i + 1, i + w, i + 1, i + w + 1, i + w]))
	return [part, idx, uvs, cols]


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
	var packed := PackedStringArray()
	if filter != null:
		packed = (filter.get_string(1) + " " + filter.get_string(2)).replace("/", " ").replace("\r", " ").replace("\n", " ").split(" ", false)
	if dict.find("/Predictor") != -1:
		return ""
	var raw := raw_stream(ctx, id)
	for how: String in packed:
		if how == "FlateDecode" or how == "Fl":
			raw = PDFImporter.unpack(raw)
		elif how == "ASCII85Decode" or how == "A85":
			raw = load("res://pdf_dark.gd")._unpack_85(raw)
		else:
			return ""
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

extends RefCounted
## Paint: brushes whose look is worked out for every pixel instead of being made of triangles.
##
## The geometry only says where a pixel is: how far along the stroke, how far to its side and how
## deep inside. From that a shader draws edges, bristles, pigment and paper, sharp at any zoom.
##
## There are two kinds. A band follows the pen and gets darker where it crosses itself, as pencils
## do. A field is one even area: on a grid it stores how deep inside the stroke each place is, so a
## stroke can fold and cross as it likes without a seam. Watercolor and everything see-through is
## made of fields.

const Pigment := preload("res://pigment.gd")
const PaperGrain := preload("res://paper_grain.gd")

const TEXELS := 12                       # colors per row of the book
const ROWS := 1024
const SIDE := 9                          # corners along a side of a tile of a field
const CORNERS := SIDE * SIDE

## What a brush tells the shader, in the order of the book. Values not listed here are part of the
## corners: color, opacity and pressure.
const KEYS := ["rough", "edge_len", "bleed", "soft", "wet", "cloud", "bloom", "settle", "tooth", "melt", "grit_kind", "grit_size",
	"streak", "hairs", "parch", "load", "side", "relief", "feather", "glaze", "lift", "inky", "full", "margin",
	"knife", "lip", "skin", "gloss", "marble", "tear", "weave", "spare",
	"rail", "seep", "foil", "glitter", "skip", "craft", "sheen", "pool",
	"tipped", "felt", "hard", "thin",
	"flows", "split", "hair_tint", "smear"]

const CODE_VERTEX := """
uniform sampler2D marks : repeat_enable, filter_linear_mipmap;
uniform sampler2D book : filter_nearest, repeat_disable;
uniform bool turned = false;             // the picture gets its dark version afterwards, light for dark
uniform sampler2D thick : repeat_enable, filter_linear_mipmap;
uniform sampler2D skin : repeat_enable, filter_linear_mipmap;
uniform sampler2DArray tips : repeat_disable, filter_linear_mipmap;
uniform sampler2DArray own_tips : repeat_disable, filter_linear_mipmap;
uniform float damp = 0.0;                // how wet watercolor still is, while it is being drawn and just after
uniform vec2 corner = vec2(0.0);           // where the picture begins on the page
uniform float detail = 1.0;              // 1: light on every ridge, 0: paint only gets lighter and darker
varying flat vec4 b0;
varying flat vec4 b1;
varying flat vec4 b2;
varying flat vec4 b3;
varying flat vec4 b4;
varying flat vec4 b5;
varying flat vec2 who;
varying highp vec4 way;
varying highp vec2 page;
varying highp vec2 own;
varying float push;
float chance(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}
// Threads, beads and patterns. Gives how things rise along and across the stroke, how far they bulge
// out at the side, and how deep a place lies. x: way in half widths.
vec4 crafted(int kind, float x, float y, out float other) {
	other = 0.0;
	if (kind == 1) {
		// Satin stitch
		float s = x * 3.4 + y * 1.3;
		float f = fract(s) - 0.5;
		return vec4(-f * 2.0, -y * 0.45, (chance(vec2(floor(s), 3.0)) - 0.7) * 0.16, 1.0 - 4.0 * f * f);
	}
	if (kind == 2) {
		// Rope
		float s = x * 0.66 + y * 0.62;
		float f = fract(s) - 0.5;
		float g = fract(s * 6.0 + 2.2 * y) - 0.5;
		return vec4(-f * 1.7 - g * 0.5, -f * 1.6 - y * 0.8 - g * 0.35, -0.3 * f * f * 2.4, 1.0 - 4.0 * f * f);
	}
	if (kind == 3) {
		// Knit: two rows of slanted loops
		float a = abs(y);
		float q = (a - 0.5) * 2.0;
		float f = fract(x * 0.78 - a * 0.85) - 0.5;
		float g = fract((x * 0.78 + a * 0.5) * 5.0) - 0.5;
		float d = clamp(1.0 - 3.6 * f * f - 0.75 * q * q * q * q, 0.0, 1.0);
		return vec4(-f * 2.0 - g * 0.3, -sign(y) * q * 1.3, -0.12 * f * f * 4.0, d);
	}
	if (kind == 4) {
		// Pearls
		float f = (fract(x * 0.5) - 0.5) * 2.0;
		float d = min(length(vec2(f, y)), 0.999);
		vec2 up = -vec2(f, y) / sqrt(1.0 - d * d * 0.92) * 0.85;
		return vec4(up, 1.0 - d - (1.0 - abs(y)), 1.0);
	}
	if (kind == 5) {
		// Sequins, each a little tilted
		float row = floor((y * 0.5 + 0.5) * 3.0);
		vec2 q = vec2(x * 1.5 + 0.5 * mod(row, 2.0), (y * 0.5 + 0.5) * 3.0);
		vec2 cell = floor(q);
		vec2 f = fract(q) - 0.5;
		float d = length(f);
		vec2 tilt = vec2(chance(cell), chance(cell + 7.7)) - 0.5;
		return vec4(tilt * 1.7 - f * step(0.4, d) * 1.5, -0.05, 1.0 - smoothstep(0.46, 0.56, d));
	}
	if (kind == 6) {
		float f = abs(fract(x * 0.42 + y * 0.42) - 0.5);
		other = smoothstep(-1.0, 1.0, (f - 0.25) / max(fwidth(x * 0.42 + y * 0.42), 0.0001));
	} else if (kind == 7) {
		vec2 f = abs(fract(vec2(x * 0.5, y * 0.99 + 0.25)) - 0.5);
		vec2 s = smoothstep(vec2(-1.0), vec2(1.0), (f - 0.25) / max(vec2(fwidth(x * 0.5), fwidth(y * 0.99)), vec2(0.0001)));
		other = (s.x + s.y) * 0.5;
	} else if (kind == 8) {
		float row = floor((y * 0.5 + 0.5) * 3.0);
		vec2 f = fract(vec2(x * 1.5 + 0.5 * mod(row, 2.0), (y * 0.5 + 0.5) * 3.0)) - 0.5;
		other = 1.0 - smoothstep(-1.0, 1.0, (length(f) - 0.24) / max(fwidth(x * 1.5), 0.0001));
	} else if (kind == 9) {
		// Braid
		float side = step(0.0, y);
		float s = x * 0.62 + mix(-y, y, side) * -0.75 + 0.5 * side;
		float f = fract(s) - 0.5;
		float g = fract(s * 5.0) - 0.5;
		return vec4(-f * 1.7 - g * 0.4, mix(-1.0, 1.0, side) * f * 1.3 - y * 0.9, -0.25 * f * f * 2.0, 1.0 - 4.0 * f * f);
	} else if (kind == 10) {
		// Zipper
		float a = abs(y);
		float tooth = fract(x * 1.1 + 0.5 * step(0.0, y)) - 0.5;
		if (a < 0.42) return vec4(-sign(tooth) * smoothstep(0.24, 0.4, abs(tooth)) * 2.0, -sign(y) * smoothstep(0.25, 0.42, a) * 1.6, 0.0, 1.0 - smoothstep(0.3, 0.45, abs(tooth)));
		other = 1.0;
		return vec4((fract(x * 7.0 + a * 9.0) - 0.5) * 0.5, 0.0, 0.0, 0.8);
	}
	return vec4(0.0, 0.0, 0.0, 1.0);
}
"""
const CODE_VERTEX_BODY := """
	who = vec2(0.0);
	page = VERTEX;
	// Moved strokes keep the marks from where they were drawn.
	own = CUSTOM1.xy == vec2(0.0) ? VERTEX : CUSTOM1.xy;
	way = vec4(0.0);
	push = 1.0;
	if (abs(CUSTOM0.x) > 0.5) {
		int row = int(abs(CUSTOM0.x) + 0.5) - 1;
		b0 = texelFetch(book, ivec2(0, row), 0);
		b1 = texelFetch(book, ivec2(1, row), 0);
		b2 = texelFetch(book, ivec2(2, row), 0);
		b3 = texelFetch(book, ivec2(3, row), 0);
		b4 = texelFetch(book, ivec2(4, row), 0);
		b5 = texelFetch(book, ivec2(5, row), 0);
		who = vec2(CUSTOM0.x, floor(CUSTOM0.z));
		push = fract(CUSTOM0.z) / 0.99;
		way = vec4(UV, CUSTOM0.y, CUSTOM0.w);
		grit = vec2(0.0);
	}
"""
## Leaves the light that gets through in "through" for glazes, and COLOR otherwise.
const CODE_FRAGMENT := """
	bool is_glaze = false;
	vec3 through = vec3(1.0);
	vec4 laid = vec4(COLOR.rgb, COLOR.a);    // for clear ink: its color, and how much of it
	float deep = 1.0;
	float laid_cover = 1.0;
	if (who.x != 0.0) {
		float r = max(way.z, 0.25);
		// Patterns keep their size where the stroke gets thinner, or they would smear.
		float whole = max(b5.z, 0.25);
		// How deep inside, in pixels of the page.
		float inner = who.x > 0.0 ? r - length(vec2(way.w, way.y * r)) : way.w;
		float v = clamp(way.y, -1.0, 1.0);
		vec2 home = vec2(who.y * 0.377, who.y * 0.713);
		float px = max(length(dFdx(page)), length(dFdy(page)));
		vec4 b8 = vec4(0.0);
		vec4 b9 = vec4(0.0);
		vec4 b10 = vec4(0.0);
		vec4 b11 = vec4(0.0);
		float moist = 0.0;
		int row = int(abs(who.x) + 0.5) - 1;
		if (b5.y > 0.5) {
			b8 = texelFetch(book, ivec2(8, row), 0);
			b9 = texelFetch(book, ivec2(9, row), 0);
			b10 = texelFetch(book, ivec2(10, row), 0);
			b11 = texelFetch(book, ivec2(11, row), 0);
			moist = b11.x > 0.95 ? damp : 0.0;
		}
		// Most of what is drawn around a stroke stays empty. The farthest that any of the edges below
		// can reach, and nothing beyond needs to be worked out.
		if (b10.x < 0.5 && b9.y < 0.5 && (who.x < 0.0 || way.w == 0.0)) {
			float reach = 2.5 * px + (b0.x * 1.3 * min(r, 4.0 + 0.45 * r) + b4.z * min(r, 14.0)) + 0.55 * b0.z * r + 1.4 * b10.y
				+ (b0.x > 0.6 ? 0.5 * whole : 0.0) + b8.y * 1.75 * min(r, 3.0 + 0.35 * r) + (b4.y > 0.0 ? min(r * 0.16, 4.5) : 0.0);
			if (inner < -reach) discard;
		}
		// Pictures are only looked up by the brushes that use them.
		vec4 broad = vec4(0.5);
		vec4 middle = vec4(0.5);
		float fine = 0.5;
		if (b0.z + b1.y + b10.y + b11.x + b11.y > 0.0) broad = texture(marks, own / (whole * 9.0) + home);
		if (b0.x + b0.z + b4.z + b1.z + b8.y + b9.z + b10.y + b11.x > 0.0) middle = texture(marks, own / (max(whole, 2.0) * 5.0 * max(b0.y, 0.1)) + home.yx);
		if (b0.x + b4.z + b2.x + b3.z + b3.w + b8.x + b8.y + b8.z + b9.x + b10.y + b11.x * b1.w + b11.y > 0.0) fine = texture(marks, own / 190.0 + home).a;

		// Edges
		if (b0.x > 0.0) {
			float wild = b0.x * (1.3 - 0.75 * push);
			float most = min(r, 4.0 + 0.45 * r);
			float was = inner;
			inner += ((middle.g - 0.5) * 1.1 + (fine - 0.5) * 0.9) * wild * most;
			// Ink that jumped off the nib.
			if (b0.x > 0.6 && was < 0.0) inner = max(inner, (fine - 0.8 - 0.1 * push) * 9.0 * (b0.x - 0.6) * whole + was * 1.6);
		}
		if (b0.z > 0.0) inner += ((broad.r - 0.5) * 0.85 + (middle.g - 0.5) * 0.22) * b0.z * r;
		if (b4.z > 0.0) inner += (pow(fine, 3.0) * 0.5 + pow(middle.a, 4.0) * 0.6) * b4.z * min(r, 14.0) * 0.8 - 0.1 * b4.z * min(r, 14.0);
		vec4 b6 = vec4(0.0);
		vec4 b7 = vec4(0.0);
		// Still wet, it has not yet run out to where it will dry.
		if (b11.x > 0.0) inner -= moist * min(r * 0.12, 3.5) * (0.5 + middle.g);
		bool is_thick = b4.y > 0.0;
		float rows = max(b3.y, 2.0) / 60.0;
		vec2 along = vec2(way.x / (whole * 13.0), (way.y * 0.5 + 0.5) * rows) + home;
		// Ink and threads
		// The print of a real tip. How dark it is there also says how high the paint stands.
		bool printed = b10.x > 0.5;
		float mark = 0.0;
		if (printed) {
			mark = b10.x > 24.5 ? texture(own_tips, vec3(way.xy * 0.5 + 0.5, b10.x - 25.0)).r : texture(tips, vec3(way.xy * 0.5 + 0.5, b10.x - 1.0)).r;
			mark = clamp(mark - b5.x * (1.0 - push) * 0.75, 0.0, 1.0);
			inner = (mark - 0.45) * r;
		} else if (b10.y > 0.0) {
			// Felt is never quite sharp.
			inner += ((middle.g - 0.5) * 0.5 + (fine - 0.5) * 0.7) * b10.y * min(0.9 + 0.035 * r, min(2.2, r * 0.42));
		}
		float dry = inner;
		int craft = int(b9.y + 0.5);
		float other = 0.0;
		vec4 threads = vec4(0.0, 0.0, 0.0, 1.0);
		if (craft > 0) {
			threads = crafted(craft, way.x / whole, v, other);
			inner += threads.z * r;
		}
		vec4 ridges = vec4(0.5);
		vec4 surface = vec4(0.5);
		if (is_thick) {
			b6 = texelFetch(book, ivec2(6, row), 0);
			b7 = texelFetch(book, ivec2(7, row), 0);
			ridges = texture(thick, along);
			if (b6.x + b6.z + b6.y > 0.0) surface = texture(skin, own / (46.0 + whole * 1.6) + home);
		}
		float lumps = b6.x + b7.y > 0.0 ? texture(skin, own / (whole * 14.0) + home.yx).a : 0.5;
		if (who.x > 0.0 && way.w != 0.0 && b3.x + b3.z + b3.w + b6.x > 0.0) {
			// Every hair lets go at a different place, a knife all at once. Where a stroke starts or
			// turns, it is blunt.
			float last = texture(marks, vec2(home.x, (way.y * 0.5 + 0.5) * max(b3.y, 2.0) / 60.0 + home.y)).b;
			float reach = way.w > 0.0 ? mix(0.1 + 1.1 * last * last, 0.22 + 0.3 * lumps + 0.12 * last, b6.x) : 0.3 + 0.1 * last;
			inner = min(max(inner, min(r * (1.0 - abs(way.y)), r * 0.5)), reach * r - abs(way.w));
		}
		// Paint doesn't fray, it tears off in lumps.
		if (b7.y > 0.0) inner -= b7.y * r * (0.75 - 0.35 * push) * smoothstep(0.35, 1.0, lumps);
		float blur = max(fwidth(inner), 0.0001);
		float cover = clamp(inner / blur + 0.5, 0.0, 1.0);
		if (b0.z > 0.0 && b0.w < 0.3) {
			// The coats don't end in the same place.
			float step1 = clamp((inner - r * b0.z * (0.05 + 0.22 * broad.g)) / blur + 0.5, 0.0, 1.0);
			float step2 = clamp((inner - r * b0.z * (0.1 + 0.4 * middle.r)) / blur + 0.5, 0.0, 1.0);
			cover *= 0.6 + 0.22 * step1 + 0.18 * step2;
		}
		if (b0.w > 0.0) {
			float s = clamp(inner / (b0.w * r), 0.0, 1.0);
			cover *= s * s * (3.0 - 2.0 * s);
		}
		if (moist > 0.0) {
			float s = clamp(inner / max(moist * min(r * 0.3, 6.0), 0.01), 0.0, 1.0);
			cover *= mix(1.0, s * (2.0 - s), moist);
		}
		if (printed) {
			float wide = mix(1.0, max(fwidth(mark) * 1.2, 0.05), b10.z);
			cover = smoothstep(0.5 - 0.5 * wide, 0.5 + 0.5 * wide, mark) * step(0.004, mark);
		}
		if (b5.y > 0.5) {
			if (b8.x > 0.0) {
				float flow = texture(marks, vec2(way.x / (whole * 80.0) + home.x, home.y)).r;
				// The tines part under pressure. When the ink can't keep up, only their two lines are left.
				float part = smoothstep(0.5, 0.85, push) * b8.x;
				float gap = 0.74 * smoothstep(0.62 - 0.5 * part, 0.8 - 0.4 * part, flow + 0.1 * (fine - 0.5)) * smoothstep(0.0, 0.3, part);
				cover *= 1.0 - smoothstep(-0.5, 0.5, (gap - abs(v)) * r / max(px, 0.05)) * step(0.05, gap);
			}
			if (b9.x > 0.0) {
				float at = texture(marks, vec2(way.x / (whole * 44.0) + home.y, home.x + v * 0.012)).g * 0.86 + fine * 0.14;
				float gone = b9.x * (0.62 - 0.32 * push) + 0.5 * b9.x * (1.0 - smoothstep(0.0, r * 5.0, way.x)) * step(0.45, fract(who.y * 0.618));
				cover *= smoothstep(gone - 0.07, gone + 0.07, at + 0.001);
			}
		}
		if (b4.x > 0.0) cover *= mix(1.0, pow(0.5 - 0.5 * v, 1.5), b4.x);

		// Where wet colors meet, they reach into each other in fingers.
		if (b11.x > 0.0 && who.x < 0.0) {
			vec2 off = (vec2(middle.r, middle.b) - 0.5) * (0.1 * whole * b11.x / max(px, 0.0001)) * smoothstep(0.0, 0.5 * r, inner);
			COLOR = clamp(COLOR + clamp(dFdx(COLOR) * off.x + dFdy(COLOR) * off.y, vec4(-0.06), vec4(0.06)), 0.0, 1.0);
		}
		// Pigment
		float ink = COLOR.a;
		float shade = 0.0;
		float paper_no = b2.z;
		vec4 paper_at = vec4(0.5);
		vec4 before_at = vec4(0.5);
		if (b1.w + b2.x + b11.y > 0.0 || (is_thick && b7.z > 0.0)) {
			vec2 on_it = page / (256.0 * max(b2.w, 0.1));
			// Where the brush came from: what stands there has shielded this place, or let paint pile up.
			vec2 behind = vec2(0.0);
			if (b11.w > 0.0) {
				vec2 to = vec2(dFdx(way.x), dFdy(way.x) * sign(dFdy(page.y)));
				behind = to / max(length(to), 1e-6) * (0.012 + 0.02 * push);
			}
			if (paper_no > 7.5) {
				paper_at = vec4(texture(own_papers, vec3(on_it, paper_no - 8.0)).r);
				if (b11.w > 0.0) before_at = vec4(texture(own_papers, vec3(on_it + behind, paper_no - 8.0)).r);
				paper_no = 0.0;
			} else if (paper_no > 3.5) {
				paper_no -= 4.0;
				paper_at = texture(paper_b, on_it);
				if (b11.w > 0.0) before_at = texture(paper_b, on_it + behind);
			} else {
				paper_at = texture(paper, on_it);
				if (b11.w > 0.0) before_at = texture(paper, on_it + behind);
			}
		}
		float high = paper_no < 0.5 ? paper_at.r : (paper_no < 1.5 ? paper_at.g : (paper_no < 2.5 ? paper_at.b : paper_at.a));
		if (b11.w > 0.0) {
			float before = paper_no < 0.5 ? before_at.r : (paper_no < 1.5 ? before_at.g : (paper_no < 2.5 ? before_at.b : before_at.a));
			high = clamp(high + (before - high) * 0.5 * b11.w + (before - high) * abs(before - high) * b11.w, 0.0, 1.0);
		}
		if (b1.y > 0.0) {
			float cloud = texture(marks, own / (whole * 15.0) + home.yx).r;
			ink *= 1.0 + b1.y * ((cloud - 0.5) * 1.5 + (broad.g - 0.5) * 0.5);
		}
		if (b1.x > 0.0) {
			float rim = max(inner, 0.0) / max(r * 0.075, 1.1 * px);
			float edge = 1.15 * exp(-rim * rim) + 0.16 * exp(-rim * 0.35);
			if (b11.x > 0.0) {
				// No rim is the same all around: the water leaves faster here than there, and where the
				// paper slopes down, more of it gathers.
				float down = dFdy(page.y);
				float falls = dFdy(inner) / (abs(down) > 1e-6 ? down : 1.0);
				edge *= mix(1.0, (0.7 + 2.1 * smoothstep(0.3, 0.7, broad.g)) * (1.0 + 0.4 * clamp(-falls, -1.0, 1.0)), b11.x) * (1.0 - moist);
			}
			ink *= mix(1.0, mix(0.74, 0.92, moist) + edge, b1.x);
		}
		// Wet color is deeper than dry color.
		ink *= 1.0 + 0.16 * moist;
		if (b11.x > 0.0) ink = min(ink, 1.0 + 0.25 * min(COLOR.a, 1.0));
		float amount = COLOR.a;
		if (b9.w > 0.0) {
			// Where ink stood longest it dries darkest: in lakes along the line, and a little at its rim.
			float lake = texture(marks, own / (max(whole, 7.0) * 20.0) + home).r;
			float rim = max(inner, 0.0) / max(r * 0.3, 1.2 * px);
			amount *= 1.0 + b9.w * ((lake - 0.55) * 0.7 + 0.16 * exp(-rim * rim));
			ink = clamp(ink * amount / max(COLOR.a, 0.001), 0.0, 1.0);
		}
		if (b10.y > 0.0) {
			// Fibers of the tip leave faint lines, the paper drinks unevenly, and a wet edge dries darker.
			float fiber = texture(marks, vec2(way.x / (whole * 70.0) + home.x, v * 0.16 + home.y)).b;
			float rim = max(inner, 0.0) / max(min(r * 0.12, 2.2), 1.1 * px);
			ink *= 1.0 + b10.y * ((fiber - 0.5) * 0.34 + (fine - 0.5) * 0.2 + (broad.g - 0.5) * 0.2 + 0.2 * exp(-rim * rim));
		}
		if (b1.z > 0.0) {
			// Backruns: water flowed back, thinned the inside and left a jagged dark line.
			float drop = texture(marks, own / (whole * 11.0) + home * 1.7).r + (middle.g - 0.5) * 0.1;
			float line = (drop - 0.7) / 0.022;
			ink *= 1.0 - 0.4 * b1.z * smoothstep(0.68, 0.76, drop) + 0.8 * b1.z * exp(-line * line);
		}
		if (b1.w > 0.0) {
			float grains = (0.5 - high) * 1.7;
			// Heavy pigment clumps together in the pits.
			if (b11.x > 0.0) grains = (grains * 0.55 + 0.75 * smoothstep(0.5, 0.85, fine + (0.5 - high) * 0.6) * (0.35 + 1.3 * broad.b) - 0.08) * (1.0 - 0.8 * moist);
			ink *= 1.0 + b1.w * grains;
		}

		// Bristles
		if (b3.x > 0.0 || b3.z > 0.0 || b3.w > 0.0 || b5.x > 0.0 || b10.w > 0.0) {
			float hair = is_thick ? mix(ridges.w, ridges.y * 0.45 + surface.w * 0.55, b6.x) : texture(marks, along).b;
			float thirst = b3.z * (1.45 - 0.75 * push);
			if (b3.w > 0.0) thirst += 1.25 * smoothstep(0.45, 1.25, way.x / (b3.w * r * 2.0 * (0.55 + 0.9 * texture(marks, vec2(home.x, along.y)).b)));
			if (thirst > 0.0) cover *= smoothstep(thirst - 0.13, thirst + 0.13, hair * 0.86 + fine * 0.2);
			if (b5.x > 0.0) cover *= 1.0 - smoothstep(-0.1, 0.1, abs(v) * 0.95 + 0.4 * hair - 0.15 - mix(1.4, 1.2 * push, b5.x));
			float tone = b3.x > 0.0 ? texture(marks, along * vec2(0.7, 1.0) + 0.37).b - 0.5 : 0.0;
			shade += b3.x * tone * 0.5;
			if (b2.x > 0.0) {
				// Lead leaves streaks along the way.
				shade = 0.0;
				ink *= 1.0 + b3.x * (hair - 0.5) * 1.9;
			} else {
				ink *= 1.0 + b3.x * tone * 0.7 * (1.0 - step(0.98, COLOR.a));
			}
			if (b10.w > 0.0) {
				// Runny paint hardly covers in the furrows, and gathers on the ridges and at the rim.
				float body = is_thick ? mix(ridges.w, ridges.y, b6.x) : hair;
				float rim = max(inner, 0.0) / max(min(r * 0.14, 4.0), 1.1 * px);
				ink *= 1.0 - b10.w * (0.3 + 0.5 * (1.0 - smoothstep(0.2, 0.8, body)) - 0.25 * exp(-rim * rim));
			}
		}
		vec3 light = vec3(1.0);              // how bright, shine, and how dark the shadow beside it is
		float swap = 0.0;                    // how far to go toward the other color
		bool is_lit = is_thick || b8.z > 0.0 || (craft > 0 && (craft < 6 || craft > 8));
		if (detail < 0.5 && is_thick && b8.z <= 0.0 && craft == 0 && !printed) {
			// Simple paint: ridges are lighter, the furrows between them and the far side darker.
			light = vec3(1.0, 0.0, 0.0);
			float high_up = mix(ridges.z, ridges.x, b6.x) - 0.5;
			float deep = mix(ridges.w, ridges.y, b6.x) - 0.5;
			float rim = (1.0 - smoothstep(0.0, max(min(r * 0.17, 5.0), 0.8) * 1.6, inner)) * b6.y;
			light.x = 1.0 + b4.y * ((high_up * 0.7 + deep * 0.65) * clamp(b3.x * 1.7 + b6.x, 0.0, 1.0) + (surface.w - 0.5) * 0.5 * b6.z + rim * 0.12 - (high - 0.5) * b7.z * 0.3);
			if (b7.x > 0.0) swap = b7.w > 0.5 ? smoothstep(0.98 - b7.x * 0.95, 1.12 - b7.x * 0.62, deep + 0.5) * min(b7.x * 1.6, 1.0) : deep * 2.4 * b7.x;
		} else if (is_lit) {
			// Which way things rise on the page, whatever way the picture is up.
			vec2 px_x = dFdx(page);
			vec2 px_y = dFdy(page);
			float det = px_x.x * px_y.y - px_x.y * px_y.x;
			det = abs(det) > 1e-9 ? det : 1.0;
			vec2 across_way = vec2(dFdx(way.y) * px_y.y - dFdy(way.y) * px_x.y, dFdy(way.y) * px_x.x - dFdx(way.y) * px_y.x) / det;
			across_way /= max(length(across_way), 1e-6);
			vec2 in_way = vec2(dFdx(inner) * px_y.y - dFdy(inner) * px_x.y, dFdy(inner) * px_x.x - dFdx(inner) * px_y.x) / det;
			in_way /= max(length(in_way), 1.0);
			float slope = (mix(ridges.z, ridges.x, b6.x) * 2.0 - 1.0) * (0.35 + 0.65 * push);
			slope = sign(slope) * pow(abs(slope), 1.33) * clamp(b3.x * 1.7 + b6.x, 0.0, 1.0);
			// Without any ridges it is a smooth, round bead.
			if (b3.x + b6.x < 0.01) slope = craft > 0 ? 0.0 : -v * abs(v) * 0.75;
			vec2 rough_way = (surface.xy * 2.0 - 1.0) * b6.z;
			// Squeezed out to the sides, paint stands up in a rim.
			float near_rim = max(inner, 0.0) / max(min(r * 0.17, 5.0), 0.8);
			float rim_up = (1.0 - near_rim) * exp(1.0 - near_rim) * b6.y * (0.55 + 0.9 * surface.w);
			// Where paint is thin, the weave below still shows.
			float weave = 0.0;
			if (b7.z > 0.0) weave = (high - 0.5) * b7.z;
			vec2 up = across_way * slope * (2.0 + 0.6 * b6.x) + rough_way * 0.75 + in_way * rim_up * 0.6;
			if (b7.z > 0.0) up += vec2(dFdx(high) * px_y.y - dFdy(high) * px_x.y, dFdy(high) * px_x.x - dFdx(high) * px_y.x) / det * b7.z * 1.6;
			if (printed) {
				// Paint stands as high as the tip left it.
				vec2 steep = vec2(dFdx(mark) * px_y.y - dFdy(mark) * px_x.y, dFdy(mark) * px_x.x - dFdx(mark) * px_y.x) / det;
				up = -steep * min(r, 14.0) * 0.45 + rough_way * 0.5;
			}
			up *= b4.y;
			vec2 along_way = vec2(across_way.y, -across_way.x);
			// Small threads far away turn into an even tone.
			float near = 1.0 - smoothstep(0.22, 0.55, px / whole);
			if (craft > 0) up += (along_way * threads.x + across_way * threads.y) * near;
			vec3 stands = normalize(vec3(-up * 1.15, 1.0));
			vec3 sun = normalize(vec3(-0.5, -0.68, 0.72));
			float lit = dot(stands, sun) / 0.6494;
			float shine = pow(max(dot(stands, normalize(sun + vec3(0.0, 0.0, 1.0))), 0.0), 36.0);
			float deep = mix(ridges.w, ridges.y, b6.x);
			light.x = mix(1.0, clamp(lit, 0.18, 1.7), 0.8) * (1.0 - 0.22 * b4.y * (0.5 - deep) - weave * 0.25);
			if (craft == 0 && !printed && b3.x + b6.x > 0.0) {
				// The next ridge toward the light throws a soft shadow over this place.
				float near_by = sign(dot(across_way, sun.xy)) * (0.007 + 0.012 * b6.x);
				vec4 next = texture(thick, along + vec2(0.0, near_by));
				vec4 after = texture(thick, along + vec2(0.0, near_by * 2.3));
				float hides = max(mix(next.w, next.y, b6.x) - deep, (mix(after.w, after.y, b6.x) - deep) * 0.7);
				light.x *= 1.0 - 0.3 * b4.y * smoothstep(0.03, 0.45, hides) * clamp(b3.x * 1.7 + b6.x, 0.0, 1.0);
			}
			light.y = max(shine - 0.03, 0.0) * b6.w * (0.4 + 0.6 * b4.y);
			if (b6.w > 0.0) {
				// Wet oil mirrors the room: a tall window to the left and the pale sky above.
				vec3 mirrored = reflect(vec3(0.0, 0.0, -1.0), stands);
				float window = smoothstep(0.3, 0.12, abs(mirrored.x + 0.42)) * smoothstep(0.42, 0.2, abs(mirrored.y + 0.46));
				float sky = smoothstep(0.1, 0.95, -mirrored.y) * 0.22;
				light.y += b6.w * b4.y * (window * 0.34 + sky * 0.4);
			}
			if (craft > 0) {
				light.x *= mix(1.0, 0.42 + 0.58 * threads.w, near);
				light.y = max(shine - 0.03, 0.0) * (craft == 4 ? 0.95 : (craft == 5 ? 0.8 : (craft == 1 ? 0.4 : (craft == 10 && other < 0.5 ? 0.6 : 0.1)))) * near;
			}
			if (b8.z > 0.0) {
				// Metal mirrors bands of light. They move over it when the page moves.
				float turn = dot(across_way, vec2(0.6, 0.8)) * v;
				float where = dot(page - corner, vec2(0.8, 0.6)) / (90.0 + whole * 3.0) + dot(own, vec2(0.31, -0.2)) / 160.0;
				float band = sin(where * 6.2832 + turn * 2.4) * 0.6 + sin(where * 14.7 + turn * 1.3 + 1.0) * 0.4;
				float sharp = smoothstep(0.35, 0.95, band);
				light.x *= mix(1.0, 0.78 + 0.42 * band - turn * 0.35 + (fine - 0.5) * 0.12, b8.z);
				light.y += b8.z * (sharp * 0.75 + pow(max(1.0 - abs(turn + 0.35) * 2.2, 0.0), 2.0) * 0.18);
			}
			light.z = b4.y * (0.35 + 0.65 * b6.y) * max(dot(-in_way, vec2(0.592, 0.806)), 0.0) * smoothstep(-min(r * 0.16, 4.5), 0.0, inner) * 0.5;
			if (b7.x > 0.0) {
				float streaks = mix(ridges.w, ridges.y, 0.35 + 0.5 * b6.x);
				streaks = mix(streaks, texture(thick, along * vec2(0.6, 0.45) + 0.31).y, 0.5);
				swap = b7.w > 0.5 ? smoothstep(0.98 - b7.x * 0.95, 1.12 - b7.x * 0.62, streaks) * min(b7.x * 1.6, 1.0) : (streaks - 0.5) * 2.4 * b7.x;
			}
		}

		// Dry pigment catches on the paper. Pressing harder reaches deeper into it.
		if (b2.x > 0.0) {
			float tooth_at = mix(high, fine, 0.3);
			float far = max(1.0, px * 512.0 / (256.0 * max(b2.w, 0.1)));
			float give = mix(0.07, 0.62, b2.y) + clamp(log2(far) * 0.16, 0.0, 0.35);
			float want = ink * cover;
			float line = 1.0 - want * 1.08;
			float hit = smoothstep(line - give, line + give, tooth_at) * smoothstep(0.0, 0.08, want);
			float full = step(0.001, cover);
			float sum = mix(want, hit * mix(0.42, 1.0, want) * full, b2.x);
			cover = mix(cover, full, b2.x);
			ink = sum / max(cover, 0.001);
		}
		ink = max(ink, 0.0);
		vec3 rgb = COLOR.rgb;
		if (b9.z > 0.0) {
			// Ink with a sheen shows a second color where a lot of it dried, most of all at the rim.
			float rim = max(inner, 0.0) / max(r * 0.45, 1.5 * px);
			other = clamp(b9.z * 1.25 * smoothstep(0.66, 1.02, amount) * (0.12 + 0.95 * exp(-rim * rim) + 0.5 * (middle.r - 0.45)), 0.0, 1.0);
		}
		bool is_two = b9.z > 0.0 || (craft >= 6 && craft <= 8) || craft == 10;
		// In an even area the colors of both sides are already laid next to each other.
		if (is_two || (is_thick && (who.x > 0.0 || b7.w > 0.5) && (b7.x > 0.0 || b7.w < 0.5))) {
			if (is_two) swap = other;
			// The corners only bring an even change from one side to the other. How fast it changes
			// tells both colors, and those then run into each other in streaks.
			vec2 to_v = vec2(dFdx(way.y), dFdy(way.y));
			vec3 by_v = (dFdx(COLOR.rgb) * to_v.x + dFdy(COLOR.rgb) * to_v.y) / max(dot(to_v, to_v), 1e-9);
			float where = clamp(way.y, -b5.w, b5.w);
			float part = is_two || b7.w > 0.5 ? swap : clamp(where / b5.w * 0.5 + 0.5 + swap, 0.0, 1.0);
			vec3 one = clamp(rgb - by_v * (where + b5.w), 0.02, 1.0);
			vec3 two = clamp(rgb + by_v * (b5.w - where), 0.02, 1.0);
			// Between them they mix like pigments: each takes away its share of the light.
			rgb = mix(mix(one, two, part), exp(mix(log(one), log(two), part)), 0.75);
		}
		if (b11.y > 0.0) {
			// Two pigments in one color: the heavy one sinks into the pits, the light one runs further.
			float apart = b11.y * clamp((0.5 - high) * 0.55 + (broad.r - 0.5) * 2.4 + (middle.r - 0.5) * 1.1 + (fine - 0.5) * 0.4, -1.0, 1.0) * (1.0 - 0.6 * moist);
			rgb = clamp(rgb * (vec3(1.0) + apart * vec3(-0.34, -0.02, 0.28)) + apart * vec3(-0.05, 0.0, 0.05), 0.0, 1.0);
		}
		if (b11.z > 0.0) {
			vec3 one_hair = texture(marks, vec2(way.x / (whole * 70.0) + home.y, along.y) + 0.13).rgb - 0.5;
			rgb = clamp(rgb * (1.0 + b11.z * (0.6 * one_hair.b + 0.45 * vec3(one_hair.r, 0.3 * one_hair.g, -one_hair.r))) + b11.z * 0.08 * one_hair.b, 0.0, 1.0);
		}
		rgb = shade > 0.0 ? mix(rgb, vec3(1.0), min(shade, 0.8)) : rgb * (1.0 + max(shade, -0.75));
		if (is_lit) {
			if (turned) {
				float will_be = 0.095 + 0.84 * (1.0 - 0.5 * (max(rgb.r, max(rgb.g, rgb.b)) + min(rgb.r, min(rgb.g, rgb.b))));
				rgb = clamp(rgb - ((light.x - 1.0) * will_be + light.y * 0.7) / 0.84, 0.0, 1.0);
				light.z = 0.0;
			} else {
				rgb = clamp(rgb * light.x + (light.x - 1.0) * 0.07 + light.y * mix(vec3(1.0), rgb, 0.15), 0.0, 1.0);
			}
		}
		if (b8.w > 0.0) {
			// Flakes in the ink, each turned its own way
			float size = clamp(whole * 0.24, 1.3, 2.4);
			vec2 cell = floor(own / size);
			vec2 spot = vec2(chance(cell + who.y), chance(cell + 41.3)) * 0.6 + 0.2;
			float lies = chance(cell + 17.7);
			float dot_at = 1.0 - smoothstep(0.24, 0.46, length(fract(own / size) - spot));
			float move = dot(page - corner, vec2(0.7, 0.71)) / 60.0;
			float flash = pow(abs(sin(lies * 47.0 + move * (2.0 + 4.0 * lies))), 9.0);
			float there = step(1.0 - 0.75 * b8.w, chance(cell + 5.1)) * dot_at * (1.0 - smoothstep(0.7, 2.2, px / size));
			vec3 tone = mix(vec3(1.0), 0.55 + 0.45 * cos(6.2832 * (lies * 5.0 + vec3(0.0, 0.33, 0.67))), 0.55);
			if (turned) tone = 1.0 - tone * 0.95;
			rgb = mix(rgb, tone, there * (0.4 + 0.6 * flash));
			// Also in thin ink they are solid.
			ink = max(ink, there * (0.3 + 0.7 * flash));
			cover = max(cover, there * flash * smoothstep(0.02, 0.2, cover));
		}
		if (b4.w > 0.5) {
			is_glaze = true;
			// Thin paint lets the neighbors of its own color through a little more easily, as pigments do.
			vec3 stops = -log(max(rgb, vec3(0.04)));
			float most = max(max(stops.r, stops.g), max(stops.b, 0.05));
			float cool = 0.04 + clamp((rgb.b - rgb.r) * 0.7, 0.0, 0.4);
			// Bright pigments are laid on more thickly, or yellow would get lost next to blue.
			float bright = dot(rgb, vec3(0.3, 0.5, 0.2));
			float thins = 1.22 - 0.36 * bright * bright;
			if (b8.y > 0.0) {
				// Thin ink creeps on along the fibers.
				float far = b8.y * (min(r, 3.0 + r * 0.35)) * (0.35 + 1.1 * middle.r + 0.5 * (fine - 0.5));
				cover = max(cover, 0.5 * min(b8.y * 1.5, 1.0) * pow(clamp(1.0 + min(dry, 0.0) / max(far, 0.01), 0.0, 1.0), 1.6));
			}
			laid = vec4(rgb, ink);
			laid_cover = cover;
			deep = b4.w;
			through = mix(vec3(1.0), exp(-stops * pow(vec3(max(ink, 0.0001)), thins + cool * (1.0 - stops / most))), cover);
		} else {
			float solid = clamp(ink, 0.0, 1.0) * cover;
			if (b8.y > 0.0) {
				// Soft paper drinks the ink, and it runs out into the fibers.
				float far = b8.y * (min(r, 3.0 + r * 0.35)) * (0.35 + 1.1 * middle.r + 0.5 * (fine - 0.5));
				solid = max(solid, clamp(ink, 0.0, 1.0) * 0.42 * min(b8.y * 1.5, 1.0) * pow(clamp(1.0 + min(dry, 0.0) / max(far, 0.01), 0.0, 1.0), 1.6));
			}
			float shaded = is_thick ? light.z * (1.0 - solid) : 0.0;
			COLOR = vec4(rgb * solid / max(solid + shaded, 0.0001), solid + shaded);
		}
	}
"""
## Drawn on top like any other ink.
const CODE_OVER := """
	if (is_glaze) {
		float least = min(through.r, min(through.g, through.b));
		COLOR = vec4((through - least) / max(1.0 - least, 0.0001), 1.0 - least);
	}
"""
## Turns the color into pigment for the ink picture of a page, see pigment.gd.
const CODE_STORED := """
	COLOR.rgb = pigment(COLOR.rgb);
"""
## Paint on top of clear ink hides it. For the picture of the clear ink, see pigment.gd.
const CODE_COVER := """
	COLOR = vec4(1.0 - COLOR.a);
"""
const CODE_STORED_CLEAR := """
	COLOR = clear_laid(laid.rgb, laid.a, deep, laid_cover);
"""
## Multiplied with what is below, like light that passes through both colors.
const CODE_THROUGH := """
	COLOR = vec4(is_glaze ? through : mix(vec3(1.0), COLOR.rgb, COLOR.a), 1.0);
"""

static var _image: Image
static var _book: ImageTexture
static var _marks: ImageTexture
static var _thick: ImageTexture
static var _skin: ImageTexture
static var _tips: Texture2DArray
static var _rows := {}
static var _changed := false
static var _detail := 1.0
static var _corner := Vector2.ZERO
static var _lock := Mutex.new()
static var _over: ShaderMaterial
static var _over_turned: ShaderMaterial
static var _mul: ShaderMaterial
static var _stored: ShaderMaterial
static var _stored_turned: ShaderMaterial
static var _stored_clear: ShaderMaterial
static var _stored_plain: ShaderMaterial
static var _wet: ShaderMaterial
static var _cover: ShaderMaterial
static var _cover_plain: ShaderMaterial
static var _drying: ShaderMaterial


static func marks_picture() -> Image:
	return load("res://paint_marks.res") as Image


static func _texture(img: Image) -> ImageTexture:
	if img == null:
		return ImageTexture.new()
	var i: Image = img.duplicate()
	i.generate_mipmaps()
	return ImageTexture.create_from_image(i)


## The vertex function and the uniforms for every shader that draws ink.
static func code_head() -> String:
	return PaperGrain.CODE_VERTEX.replace("void vertex() {", CODE_VERTEX + "void vertex() {").replace("vec2(0.0);\n}", "vec2(0.0);\n" + CODE_VERTEX_BODY + "}")


## The picture of one of the tips that come with the app.
static func tip_picture(no: int) -> Image:
	var all: Image = load("res://paint_tips.res")
	var side := all.get_width()
	return all.get_region(Rect2i(0, clampi(no, 0, all.get_height() / side - 1) * side, side, side))


static func dress(m: ShaderMaterial) -> void:
	if _marks == null:
		_marks = _texture(marks_picture())
		_thick = _texture(load("res://paint_thick.res") as Image)
		_skin = _texture(load("res://paint_skin.res") as Image)
	if _tips == null:
		# One below the other in the file.
		var all: Image = load("res://paint_tips.res")
		var list: Array[Image] = []
		var side := all.get_width()
		for i in all.get_height() / side:
			var one := all.get_region(Rect2i(0, i * side, side, side))
			one.generate_mipmaps()
			list.append(one)
		_tips = Texture2DArray.new()
		_tips.create_from_images(list)
	if _book == null:
		_open_book()
		_book = ImageTexture.create_from_image(_image)
	m.set_shader_parameter("paper", PaperGrain.texture())
	m.set_shader_parameter("paper_b", PaperGrain.texture2())
	m.set_shader_parameter("marks", _marks)
	m.set_shader_parameter("thick", _thick)
	m.set_shader_parameter("skin", _skin)
	m.set_shader_parameter("tips", _tips)
	m.set_shader_parameter("own_tips", PaperGrain.Own.array("tip"))
	m.set_shader_parameter("own_papers", PaperGrain.Own.array("paper"))
	m.set_shader_parameter("book", _book)
	m.set_shader_parameter("detail", _detail)
	m.set_shader_parameter("corner", _corner)


## For everything that draws ink. turned: for pictures that become their dark version as a whole.
static func material(turned := false) -> ShaderMaterial:
	if _over == null:
		_over = ShaderMaterial.new()
		_over.shader = Shader.new()
		_over.shader.code = "shader_type canvas_item;\n" + code_head() + "void fragment() {\n" + PaperGrain.CODE_FRAGMENT + CODE_FRAGMENT + CODE_OVER + "}\n"
		dress(_over)
		_over_turned = _over.duplicate()
		_over_turned.set_shader_parameter("turned", true)
	turn_page()
	return _over_turned if turned else _over


## For the ink picture of a page, which holds pigment and not light, see pigment.gd. clear: for
## glazes, which have a picture of their own.
static func stored_material(clear := false, turned := false) -> ShaderMaterial:
	if _stored == null:
		_stored = ShaderMaterial.new()
		_stored.shader = Shader.new()
		_stored.shader.code = "shader_type canvas_item;\n" + Pigment.CODE + code_head() + "void fragment() {\n" + PaperGrain.CODE_FRAGMENT + CODE_FRAGMENT + CODE_OVER + CODE_STORED + "}\n"
		dress(_stored)
		_stored_turned = _stored.duplicate()
		_stored_turned.set_shader_parameter("turned", true)
		_stored_clear = ShaderMaterial.new()
		_stored_clear.shader = Shader.new()
		_stored_clear.shader.code = "shader_type canvas_item;\nrender_mode blend_premul_alpha;\n" + Pigment.CODE + "uniform bool from_linear = false;\n" + code_head() + "void fragment() {\n	if (from_linear) COLOR.rgb = mix(COLOR.rgb * 12.92, 1.055 * pow(max(COLOR.rgb, vec3(0.0)), vec3(0.4166667)) - 0.055, step(0.0031308, COLOR.rgb));\n" + PaperGrain.CODE_FRAGMENT + CODE_FRAGMENT + CODE_STORED_CLEAR + "}\n"
		dress(_stored_clear)
		# It is drawn into pictures with fine steps, for which the renderer changes all colors.
		_stored_clear.set_shader_parameter("from_linear", RenderingServer.get_rendering_device() != null)
	turn_page()
	return _stored_clear if clear else (_stored_turned if turned else _stored)


## Paint and other ink that lies on glazes, for the picture of the glazes: it hides them.
static func cover_material(plain := false) -> ShaderMaterial:
	if _cover == null:
		_cover = ShaderMaterial.new()
		_cover.shader = Shader.new()
		_cover.shader.code = "shader_type canvas_item;\nrender_mode blend_mul;\n" + code_head() + "void fragment() {\n" + PaperGrain.CODE_FRAGMENT + CODE_FRAGMENT + CODE_OVER + CODE_COVER + "}\n"
		dress(_cover)
		_cover_plain = ShaderMaterial.new()
		_cover_plain.shader = Shader.new()
		_cover_plain.shader.code = "shader_type canvas_item;\nrender_mode blend_mul;\nvoid fragment() {\n" + CODE_COVER + "}\n"
	turn_page()
	return _cover_plain if plain else _cover


## The same for watercolor being drawn right now, and for strokes that are drying (see dry_to()).
static func wet_material(drying := false) -> ShaderMaterial:
	if _wet == null:
		_wet = stored_material(true).duplicate()
		_wet.set_shader_parameter("damp", 1.0)
		_drying = _wet.duplicate()
		# Only wet once something starts to dry, or strokes would stay wet where drying is turned off.
		_drying.set_shader_parameter("damp", 0.0)
	turn_page()
	return _drying if drying else _wet


static func dry_to(damp: float) -> void:
	wet_material(true).set_shader_parameter("damp", damp)


## The same for ink without any paint in it, which is most of what people write. Costs next to nothing.
static func stored_plain_material() -> ShaderMaterial:
	if _stored_plain == null:
		_stored_plain = ShaderMaterial.new()
		_stored_plain.shader = Shader.new()
		_stored_plain.shader.code = "shader_type canvas_item;\n" + Pigment.CODE + "void fragment() {\n" + CODE_STORED + "}\n"
	return _stored_plain


## How much of the paint is worked out: 1 with light on every ridge, 0 without. For all pages.
static func set_detail(d: float) -> void:
	if is_equal_approx(d, _detail):
		return
	_detail = d
	for m: ShaderMaterial in [_over, _over_turned, _mul, _stored, _stored_turned, _stored_clear, _wet, _drying, _cover]:
		if m != null:
			m.set_shader_parameter("detail", d)


## Where the picture begins on the page. What glitters or shines depends on where it is on the screen.
static func set_corner(at: Vector2) -> void:
	if at != _corner:
		_corner = at
		for m: ShaderMaterial in [_over, _over_turned, _mul, _stored, _stored_turned, _stored_clear, _wet, _drying, _cover]:
			if m != null:
				m.set_shader_parameter("corner", at)


## For glazes that lie on a picture without transparency.
static func glaze_material() -> ShaderMaterial:
	if _mul == null:
		_mul = ShaderMaterial.new()
		_mul.shader = Shader.new()
		_mul.shader.code = "shader_type canvas_item;\nrender_mode blend_mul;\n" + code_head() + "void fragment() {\n" + PaperGrain.CODE_FRAGMENT + CODE_FRAGMENT + CODE_THROUGH + "}\n"
		dress(_mul)
	turn_page()
	return _mul


## The light that gets through a glaze, the same as in the shader.
static func through(c: Color, ink: float) -> Color:
	var stops := Vector3(-log(maxf(c.r, 0.04)), -log(maxf(c.g, 0.04)), -log(maxf(c.b, 0.04)))
	var most := maxf(maxf(stops.x, stops.y), maxf(stops.z, 0.05))
	var d := maxf(ink, 0.0001)
	var cool := 0.04 + clampf((c.b - c.r) * 0.7, 0.0, 0.4)
	var bright := c.r * 0.3 + c.g * 0.5 + c.b * 0.2
	var thins := 1.22 - 0.36 * bright * bright
	return Color(exp(-stops.x * pow(d, thins + cool * (1.0 - stops.x / most))), exp(-stops.y * pow(d, thins + cool * (1.0 - stops.y / most))), exp(-stops.z * pow(d, thins + cool * (1.0 - stops.z / most))))


# ---------------------------------------------------------------- The book of looks

static func _open_book() -> void:
	if _image == null:
		_image = Image.create_empty(TEXELS, ROWS, false, Image.FORMAT_RGBAF)


## The row with these values. May be called from any thread; turn_page() makes it visible.
static func row(values: PackedFloat32Array) -> int:
	var key := hash(values)
	_lock.lock()
	_open_book()
	var at: int = _rows.get(key, -1)
	if at < 0:
		# Hundreds of different brushes on one device are rare. The oldest make room then.
		at = _rows.size() % ROWS
		_rows[key] = at
		for i in TEXELS:
			_image.set_pixel(i, at, Color(values[i * 4], values[i * 4 + 1], values[i * 4 + 2], values[i * 4 + 3]))
		_changed = true
	_lock.unlock()
	return at


## Hands new rows to the graphics card. On the main thread, before drawing.
static func turn_page() -> void:
	PaperGrain.Own.refresh()
	if not _changed or _book == null:
		return
	_lock.lock()
	_changed = false
	_book.update(_image)
	_lock.unlock()


# ---------------------------------------------------------------- Painter

## Collects one stroke.
class Painter:
	extends RefCounted
	var field := true
	var number := 0                      # of the stroke, for its randomness
	var margin := 0.3                    # how far edges may reach beyond the stroke, in half widths
	var build := 0.0
	var nib := false                     # sections slant like the edge of a nib
	var edge := Vector2.ZERO             # in a field: which way the edge of a nib points
	var thick := 0.0                     # half as thick as the edge is
	var _wait: Array = []                # the last piece of a nib, until it is known whether more follows
	var _opens := true
	var flows := false                   # colors that meet in it mix, as they do while they are wet
	var turn := 0                        # how many strokes ran into the first one
	var wave := 1.0                      # how wide the fingers of wet color are
	var runs := false                    # there is wet paint of an earlier stroke that this one can run into
	var strongest := 0.0                 # the most ink any stroke of it brought
	var _base2 := {}                     # and the ones that one went on from
	var _mid: Array = []                 # places inside that piece that were left out: [place, half width, colors, pressure, way]
	# A band: triangles with everything the shader needs for each corner
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var cust := PackedFloat32Array()
	# A field: place on the grid -> Tile
	var tiles := {}
	var cell := 1.0
	var _base := {}                      # tiles of the stroke this one goes on from, not to be changed
	# The last place
	var on := false
	var p0 := Vector2.ZERO
	var n0 := Vector2.ZERO
	var r0 := 0.0
	var u0 := 0.0
	var push0 := 0.0
	var c0 := Color.BLACK
	var c0b := Color.BLACK
	var row0 := 0
	var lean := Vector2.ZERO             # which way on the page the pen lies, if one side fades out
	var rim := 0.0                       # another color toward the edges of a field
	var rim_ink := Color.BLACK

	func copy() -> Painter:
		var c := Painter.new()
		c.field = field
		c.number = number
		c.margin = margin
		c.build = build
		c.nib = nib
		c.edge = edge
		c.thick = thick
		c._wait = _wait
		c._opens = _opens
		c._mid = _mid
		c.cell = cell
		c.wave = wave
		c.turn = turn
		c._base = tiles
		c._base2 = _base
		c.flows = flows
		c.runs = runs
		c.strongest = strongest
		c.on = on
		c.p0 = p0
		c.n0 = n0
		c.r0 = r0
		c.u0 = u0
		c.push0 = push0
		c.c0 = c0
		c.c0b = c0b
		c.row0 = row0
		c.rim = rim
		c.rim_ink = rim_ink
		c.lean = lean
		return c

	func is_empty() -> bool:
		return tiles.is_empty() if field else verts.is_empty()

	## The next place of the stroke. n points to its left side, u is the way so far. ca and cb are
	## the colors of the right and the left side, their alpha says how much ink there is.
	func to(p: Vector2, n: Vector2, r: float, u: float, push: float, ca: Color, cb: Color, row_no: int, draw: bool) -> void:
		if field and edge != Vector2.ZERO:
			if draw and on:
				if not _join(p, r, u, push, ca, cb, row_no, minf(thick * 0.12, cell * 0.2)):
					if not _wait.is_empty():
						_sweep(_wait, _opens, false)
						_opens = false
					_wait = [p0, p, r0, r, u0, u, push0, push, c0, ca, c0b, cb, row_no]
					_mid = []
			else:
				lift()
		elif field and not draw or field and not on:
			lift()
		elif draw and on and ca.a + c0.a + cb.a > 0.006:
			if field:
				if not _join(p, r, u, push, ca, cb, row_no, minf(r * 0.03, cell * 0.12)):
					lift()
					_wait = [p0, p, r0, r, u0, u, push0, push, c0, ca, c0b, cb, row_no]
					_mid = []
			elif nib:
				_band(p, n, r, u, push, ca, cb, row_no)
			elif n.dot(n0) < 0.55 and r > 1.5:
				# Around a sharp corner a wide band would fold. It ends round instead and starts anew.
				var way := (p - p0).normalized() if p != p0 else Vector2(n.y, -n.x)
				var was := n0
				cap(Vector2(n0.y, -n0.x), false)
				n0 = Vector2(-way.y, way.x)
				cap(-way, false)
				_band(p, n if n.dot(n0) > 0.3 else n0, r, u, push, ca, cb, row_no)
				n0 = was
			else:
				var turn := n0.angle_to(n)
				var parts := ceili(absf(turn) / 0.13) if r > 2.0 else 1
				# On the inside of a tight bend a wide band would lie on itself and show dark folds.
				var bend := p0.distance_to(p) / maxf(absf(turn), 0.0001)
				var in_left := bend if turn > 0.0 else INF
				var in_right := bend if turn < 0.0 else INF
				if parts < 2:
					_band(p, n, r, u, push, ca, cb, row_no, in_right, in_left)
				else:
					# Wide paint shows every corner of a tight curve, so it gets a rounder one.
					var way := p0.distance_to(p)
					var ta := Vector2(n0.y, -n0.x) * way
					var tb := Vector2(n.y, -n.x) * way
					var from := [p0, n0, r0, u0, push0, c0, c0b]
					for k in range(1, parts + 1):
						var t := float(k) / parts
						var q: Vector2 = p if k == parts else (from[0] as Vector2).bezier_interpolate(from[0] + ta / 3.0, p - tb / 3.0, p, t)
						var nn: Vector2 = n if k == parts else (from[1] as Vector2).rotated(turn * t)
						var rr := lerpf(from[2], r, t)
						var uu := lerpf(from[3], u, t)
						var pp := lerpf(from[4], push, t)
						var c1 := (from[5] as Color).lerp(ca, t)
						var c2 := (from[6] as Color).lerp(cb, t)
						_band(q, nn, rr, uu, pp, c1, c2, row_no, in_right, in_left)
						p0 = q
						n0 = nn
						r0 = rr
						u0 = uu
						push0 = pp
						c0 = c1
						c0b = c2
		on = draw
		p0 = p
		n0 = n
		r0 = r
		u0 = u
		push0 = push
		c0 = ca
		c0b = cb
		row0 = row_no

	## The nib leaves the paper, or nothing may be left waiting.
	func lift() -> void:
		if not _wait.is_empty():
			if edge != Vector2.ZERO:
				_sweep(_wait, _opens, true)
			else:
				_capsule(_wait[0], _wait[1], _wait[2], _wait[3], _wait[4], _wait[5], _wait[6], _wait[7], _wait[8], _wait[9], _wait[10], _wait[11], _wait[12])
		_wait = []
		_opens = true

	# Pens send many places close together. Where the stroke runs straight and even, one long piece
	# looks the same as many short ones and takes a fraction of the time.
	## The edge of the nib turns. What is waiting was drawn with it as it lay before.
	func turn_edge(to_edge: Vector2) -> void:
		if to_edge == edge:
			return
		if not _wait.is_empty() and absf(edge.cross(to_edge)) > 0.004:
			_sweep(_wait, _opens, false)
			_opens = false
			_wait = []
			_mid = []
		edge = to_edge

	func _join(p: Vector2, r: float, u: float, push: float, ca: Color, cb: Color, row_no: int, off: float) -> bool:
		if _wait.is_empty() or _wait[12] != row_no or _wait[1] != p0:
			return false
		var a: Vector2 = _wait[0]
		var way := p - a
		var long := way.length()
		if long > maxf(maxf(r, _wait[2]) * 1.5, cell * 3.0) or long < 0.0001:
			return false
		var mid := _mid + [[_wait[1], _wait[3], _wait[9], _wait[11], _wait[7], _wait[5]]]
		if mid.size() > 8:
			return false
		way /= long
		for m: Array in mid:
			var q: Vector2 = m[0] - a
			var t := q.dot(way) / long
			if absf(q.cross(way)) > off or t < 0.0 or t > 1.0 or absf(lerpf(_wait[2], r, t) - m[1]) > r * 0.04 or absf(lerpf(_wait[6], push, t) - m[4]) > 0.05 \
					or absf(lerpf(_wait[4], u, t) - m[5]) > r * 0.1 or _unlike((_wait[8] as Color).lerp(ca, t), m[2]) or _unlike((_wait[10] as Color).lerp(cb, t), m[3]):
				return false
		_wait = [a, p, _wait[2], r, _wait[4], u, _wait[6], push, _wait[8], ca, _wait[10], cb, row_no]
		_mid = mid
		return true

	static func _unlike(a: Color, b: Color) -> bool:
		return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) + absf(a.a - b.a) > 0.03

	## The end of a band, or a dot. dir points away from the stroke.
	func cap(dir: Vector2, flat: bool, last := false) -> void:
		if not on:
			return
		if field:
			lift()
			_capsule(p0, p0, r0, r0, u0, u0, push0, push0, c0, c0, c0b, c0b, row0)
			return
		if flat:
			return
		var m := reach_of(r0)
		var a := p0 - n0 * (r0 * m)
		var b := p0 + n0 * (r0 * m)
		var far := dir * (r0 * m)
		# Below zero: a blunt end. A hair more than zero, or triangles that start there would not know.
		var s := 1.0 if last else -1.0
		_quad(a, b, a + far, b + far, u0, u0, r0, r0, push0, push0, c0, c0b, c0, c0b, 0.0001 * s, r0 * m * s, row0)

	## A round spot in the same paint.
	func spot(p: Vector2, r: float, u: float, push: float, c: Color, row_no: int) -> void:
		if field:
			_capsule(p, p, r, r, u, u, push, push, c, c, c, c, row_no)
			return
		var m := reach_of(r)
		for s: float in [-1.0, 1.0]:
			_quad(p - Vector2(r * m, 0.0), p + Vector2(r * m, 0.0), p + Vector2(-r * m, s * r * m), p + Vector2(r * m, s * r * m), u, u, r, r, push, push, c, c, c, c, 0.0, r * m, row_no)

	## A line apart from the stroke, such as a drip.
	func line(a: Vector2, b: Vector2, ra: float, rb: float, u: float, push: float, c: Color, row_no: int) -> void:
		if field:
			_capsule(a, b, ra, rb, u, u, push, push, c, c, c, c, row_no)
			return
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x)
		ra = maxf(ra, 0.02)
		rb = maxf(rb, 0.02)
		_quad(a - n * (ra * reach_of(ra)), a + n * (ra * reach_of(ra)), b - n * (rb * reach_of(rb)), b + n * (rb * reach_of(rb)), u, u + a.distance_to(b), ra, rb, push, push, c, c, c, c, 0.0, 0.0, row_no)

	## The print of a tip. at: from a square with sides of one to where it lands.
	func dab(at: Transform2D, u: float, push: float, c: Color, row_no: int) -> void:
		var a := at * Vector2(-0.5, -0.5)
		var b := at * Vector2(0.5, -0.5)
		var d := at * Vector2(0.5, 0.5)
		var e := at * Vector2(-0.5, 0.5)
		verts.append_array(PackedVector2Array([a, b, d, a, d, e]))
		cols.append_array(PackedColorArray([c, c, c, c, c, c]))
		uvs.append_array(PackedVector2Array([Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]))
		var x := row_no + 1.0
		var r := at.x.length() * 0.5
		var z := number + clampf(push, 0.0, 1.0) * 0.99
		cust.append_array(PackedFloat32Array([x, r, z, 0.0, x, r, z, 0.0, x, r, z, 0.0, x, r, z, 0.0, x, r, z, 0.0, x, r, z, 0.0]))

	# How far a band reaches beyond its edge, in half widths. Thin lines need room to fade out in.
	func reach_of(r: float) -> float:
		return 1.0 + maxf(margin, 0.75 / maxf(r, 0.1))

	## One piece of a thread. na and nb point to its side at both ends.
	func strand(a: Vector2, na: Vector2, ra: float, b: Vector2, nb: Vector2, rb: float, ua: float, ub: float, push: float, c: Color, row_no: int) -> void:
		var wa := na * (ra * reach_of(ra))
		var wb := nb * (rb * reach_of(rb))
		_quad(a - wa, a + wa, b - wb, b + wb, ua, ub, ra, rb, push, push, c, c, c, c, 0.0, 0.0, row_no)

	func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ua: float, ub: float, ra: float, rb: float, pa: float, pb: float, ca: Color, cb: Color, cc: Color, cd: Color, over_a: float, over_b: float, row_no: int) -> void:
		var ma := reach_of(ra)
		var mb := reach_of(rb)
		verts.append_array(PackedVector2Array([a, c, d, a, d, b]))
		cols.append_array(PackedColorArray([ca, cc, cd, ca, cd, cb]))
		uvs.append_array(PackedVector2Array([Vector2(ua, -ma), Vector2(ub, -mb), Vector2(ub, mb), Vector2(ua, -ma), Vector2(ub, mb), Vector2(ua, ma)]))
		var x := row_no + 1.0
		var za := number + clampf(pa, 0.0, 1.0) * 0.99
		var zb := number + clampf(pb, 0.0, 1.0) * 0.99
		cust.append_array(PackedFloat32Array([x, ra, za, over_a, x, rb, zb, over_b, x, rb, zb, over_b, x, ra, za, over_a, x, rb, zb, over_b, x, ra, za, over_a]))

	func _band(p: Vector2, n: Vector2, r: float, u: float, push: float, ca: Color, cb: Color, row_no: int, in_right := INF, in_left := INF) -> void:
		var m := reach_of(r)
		var m0 := reach_of(r0)
		if minf(in_right, in_left) < maxf(r * m, r0 * m0):
			var ra := minf(m0, in_right / r0)
			var la := minf(m0, in_left / r0)
			var rb := minf(m, in_right / r)
			var lb := minf(m, in_left / r)
			var a := p0 - n0 * (r0 * ra)
			var b := p0 + n0 * (r0 * la)
			var c := p - n * (r * rb)
			var d := p + n * (r * lb)
			verts.append_array(PackedVector2Array([a, c, d, a, d, b]))
			cols.append_array(PackedColorArray([c0, ca, cb, c0, cb, c0b]))
			uvs.append_array(PackedVector2Array([Vector2(u0, -ra), Vector2(u, -rb), Vector2(u, lb), Vector2(u0, -ra), Vector2(u, lb), Vector2(u0, la)]))
			var x := row_no + 1.0
			var za := number + clampf(push0, 0.0, 1.0) * 0.99
			var zb := number + clampf(push, 0.0, 1.0) * 0.99
			cust.append_array(PackedFloat32Array([x, r0, za, 0.0, x, r, zb, 0.0, x, r, zb, 0.0, x, r0, za, 0.0, x, r, zb, 0.0, x, r0, za, 0.0]))
			return
		_quad(p0 - n0 * (r0 * m0), p0 + n0 * (r0 * m0), p - n * (r * m), p + n * (r * m), u0, u, r0, r, push0, push, c0, c0b, ca, cb, 0.0, 0.0, row_no)

	# Lays what the edge of a nib passes over on a straight way into the field. opens, ends: whether
	# the stroke begins or stops here.
	func _sweep(w: Array, opens: bool, ends: bool) -> void:
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		var ha: float = w[2]
		var hb: float = w[3]
		var most := maxf(ha, hb)
		var beyond := maxf(most * margin, cell * 1.6)
		var reach := thick + beyond
		var size := cell * (SIDE - 1)
		var ea := edge * ha
		var eb := edge * hb
		var lo := (a - ea).min(a + ea).min((b - eb).min(b + eb)) - Vector2(reach, reach)
		var hi := (a - ea).max(a + ea).max((b - eb).max(b + eb)) + Vector2(reach, reach)
		var from := (lo / size).floor()
		var till := (hi / size).floor()
		var ab := b - a
		var long := maxf(ab.length(), 0.0001)
		var over := ab.cross(edge)
		var lean_by := absf(over) / long
		var flat := absf(over) < 0.02 * long
		var size_of := absf(over)
		var rim_pts := [a - ea, a + ea, b + eb, b - eb, a - ea]
		var x_row := -(float(w[12]) + 1.0)
		var lid := 8.0 * (most + reach) * (most + reach)
		var ca: Color = w[8]
		var ca2: Color = w[9]
		var cl: Color = w[10]
		var cl2: Color = w[11]
		var sided := ca != cl or ca2 != cl2
		var far := reach + size * 0.7072
		for ty in range(int(from.y), int(till.y) + 1):
			for tx in range(int(from.x), int(till.x) + 1):
				var key := Vector2i(tx, ty)
				var corner := Vector2(tx, ty) * size
				if not flat:
					# Tiles the nib only passes by are left out.
					var mid := corner + Vector2(size, size) * 0.5 - a
					if (absf(ab.cross(mid) / over) - most) * lean_by > far:
						continue
				var t: Tile = tiles.get(key)
				if t == null:
					var old: Tile = _base.get(key, _base2.get(key))
					t = old.copy() if old != null else Tile.new(corner, cell, build > 0.0, -beyond)
					tiles[key] = t
				t.changed = true
				var c := t.cols
				var uv := t.uvs
				var cu := t.cust
				var we := t.weight
				var i0 := maxi(0, ceili((lo.x - corner.x) / cell))
				var i1 := mini(SIDE - 1, floori((hi.x - corner.x) / cell))
				for j in range(maxi(0, ceili((lo.y - corner.y) / cell)), mini(SIDE - 1, floori((hi.y - corner.y) / cell)) + 1):
					var ry := corner.y + j * cell - a.y
					for i in range(i0, i1 + 1):
						var k := j * SIDE + i
						var rx := corner.x + i * cell - a.x
						var f := 0.0
						var q := 0.0
						if flat:
							f = clampf((rx * ab.x + ry * ab.y) / (long * long), 0.0, 1.0)
							q = (rx - ab.x * f) * edge.x + (ry - ab.y * f) * edge.y
						else:
							# Most places are far before or behind this short piece.
							f = (rx * edge.y - ry * edge.x) / over
							if maxf(-f, f - 1.0) * size_of > reach:
								continue
							q = (ab.x * ry - ab.y * rx) / over
							if (absf(q) - most) * lean_by > reach:
								continue
						var rel := Vector2(rx, ry)
						var g := clampf(f, 0.0, 1.0)
						var h := lerpf(ha, hb, g)
						var inner := 0.0
						if not flat and f >= 0.0 and f <= 1.0 and absf(q) <= h:
							inner = (h - absf(q)) * lean_by
							if opens:
								inner = minf(inner, f * absf(over))
							if ends:
								inner = minf(inner, (1.0 - f) * absf(over))
							inner += thick
						else:
							var x := rel + a
							var d := INF
							for s in 4:
								var p1: Vector2 = rim_pts[s]
								var e: Vector2 = rim_pts[s + 1] - p1
								var y := x - p1
								d = minf(d, (y - e * clampf(y.dot(e) / maxf(e.length_squared(), 0.000001), 0.0, 1.0)).length_squared())
							inner = thick - sqrt(d)
						if inner < -beyond:
							continue
						var share_w := inner + beyond
						share_w *= share_w
						var all := we[k] + share_w
						var share := share_w / all if all > 0.0 else 1.0
						var side := clampf(q / maxf(h, 0.01), -1.0, 1.0)
						var ink := ca.lerp(ca2, g)
						if sided:
							ink = ink.lerp(cl.lerp(cl2, g), side * 0.5 + 0.5)
						if rim > 0.0:
							var aside := clampf(1.0 - inner / h, 0.0, 1.0)
							ink = ink.lerp(rim_ink, rim * aside * aside)
						we[k] = minf(all, lid)
						if build > 0.0:
							var u := lerpf(w[4], w[5], g)
							var away := (u - t.seen[k]) / most
							if away > 2.6:
								t.passes[k] += t.passing[k] * minf((away - 2.6) * 0.16, 1.0)
								t.passing[k] = 0.0
							t.seen[k] = u
							t.passing[k] = maxf(t.passing[k], clampf(inner / (thick + most * 0.15) + 0.5, 0.0, 1.0))
							var base := t.plain[k].lerp(ink, share)
							t.plain[k] = base
							base.a = 1.0 - pow(1.0 - minf(base.a, 0.99), 1.0 + build * maxf(0.0, t.passes[k] + t.passing[k] - 1.0))
							c[k] = base
						else:
							c[k] = c[k].lerp(ink, share)
						var o := k * 4
						if inner > cu[o + 3]:
							uv[k] = Vector2(lerpf(w[4], w[5], g), side)
							cu[o] = x_row
							cu[o + 1] = h
							cu[o + 2] = number + clampf(lerpf(w[6], w[7], g), 0.0, 1.0) * 0.99
							cu[o + 3] = inner

	# Lays a piece with round ends into the field. Every place keeps how deep inside it is at most.
	func _capsule(a: Vector2, b: Vector2, ra: float, rb: float, ua: float, ub: float, pa: float, pb: float, ca: Color, ca2: Color, cl: Color, cl2: Color, row_no: int) -> void:
		var most := maxf(ra, rb)
		var beyond := maxf(most * margin, cell * 1.6)
		var reach := most + beyond
		if flows:
			beyond += cell * 0.8
			reach += cell * 0.8
		var edge_of := -beyond
		if flows:
			strongest = maxf(strongest, ca.a)
			if runs:
				# In wet paint, color goes on beyond the brush.
				reach += most * 1.25
				edge_of = most - reach
		var size := cell * (SIDE - 1)
		var from := ((a.min(b) - Vector2(reach, reach)) / size).floor()
		var till := ((a.max(b) + Vector2(reach, reach)) / size).floor()
		var ab := b - a
		var l2 := maxf(ab.length_squared(), 0.000001)
		var dir := ab / sqrt(l2)
		if ab == Vector2.ZERO:
			dir = Vector2(n0.y, -n0.x)
		var sided := ca != cl or ca2 != cl2
		var leans := lean != Vector2.ZERO
		var x_row := -(row_no + 1.0)
		# Later paint keeps some say, however long a place was painted on.
		# How much it says must not depend on how many pieces the way is cut into.
		var part := clampf(a.distance_to(b) / most, 0.02, 1.5) if a != b else 0.6
		var lid := (1.8 if flows else 8.0) * (most + beyond) * (most + beyond)
		for ty in range(int(from.y), int(till.y) + 1):
			for tx in range(int(from.x), int(till.x) + 1):
				var key := Vector2i(tx, ty)
				var corner := Vector2(tx, ty) * size
				# Tiles the round piece only passes by are left out.
				var mid := corner + Vector2(size, size) * 0.5
				var mt := clampf((mid - a).dot(ab) / l2, 0.0, 1.0)
				if mid.distance_to(a + ab * mt) > reach + size * 0.7072:
					continue
				var t: Tile = tiles.get(key)
				if t == null:
					var old: Tile = _base.get(key, _base2.get(key))
					t = old.copy() if old != null else Tile.new(corner, cell, build > 0.0, -beyond)
					tiles[key] = t
				t.changed = true
				var c := t.cols
				var uv := t.uvs
				var cu := t.cust
				var we := t.weight
				if turn > 0 and t.turn != turn:
					# What lay there before this stroke says how far it can change.
					t.turn = turn
					t.before = _faded(t)
					t.wetted = PackedFloat32Array()
					t.wetted.resize(CORNERS)
				var i0 := maxi(0, ceili((minf(a.x, b.x) - reach - corner.x) / cell))
				var i1 := mini(SIDE - 1, floori((maxf(a.x, b.x) + reach - corner.x) / cell))
				for j in range(maxi(0, ceili((minf(a.y, b.y) - reach - corner.y) / cell)), mini(SIDE - 1, floori((maxf(a.y, b.y) + reach - corner.y) / cell)) + 1):
					var y := corner.y + j * cell - a.y
					for i in range(i0, i1 + 1):
						var k := j * SIDE + i
						var x := corner.x + i * cell - a.x
						var f := clampf((x * ab.x + y * ab.y) / l2, 0.0, 1.0)
						var ex := x - ab.x * f
						var ey := y - ab.y * f
						var r := ra + (rb - ra) * f
						var inner := r - sqrt(ex * ex + ey * ey)
						if inner < -beyond:
							if runs and inner > edge_of and cu[k * 4 + 3] > cell * 0.5:
								_run_on(t, k, (inner - edge_of) / (-beyond - edge_of), beyond, ca.lerp(ca2, f), lid, part)
							continue
						var w := inner + beyond
						var soft := false
						if turn > 0 and flows and t.before[k].a > 0.004:
							soft = true
							# Strong in the middle and nothing at the edge, in waves wider than the grid.
							var d := clampf(w / (r + beyond), 0.0, 1.0)
							var at := t.verts[k] / wave
							var n := _drift.get_noise_2d(at.x + number * 13.0, at.y)
							d = clampf(d * 1.12 + n * d * (1.9 - 1.5 * d), 0.0, 1.0)
							t.wetted[k] = maxf(t.wetted[k], d * d * (3.0 - 2.0 * d) * (0.8 + 0.35 * n))
						w *= w
						if flows:
							w *= part
						if flows and not soft and we[k] > 0.0 and cu[k * 4 + 3] > -beyond:
							# One color gets further here, the other there.
							# In waves that are wider than the grid, or one would see its squares.
							var at := t.verts[k] / wave
							w *= clampf(1.0 + 1.1 * _drift.get_noise_2d(at.x + number * 13.0, at.y), 0.3, 1.7)
						var all := we[k] + w
						var share := w / all if all > 0.0 else 1.0
						var side := (dir.y * ex - dir.x * ey) / r if not leans else (lean.x * ex + lean.y * ey) / r
						var ink := ca.lerp(ca2, f)
						if sided:
							ink = ink.lerp(cl.lerp(cl2, f), clampf(side * 0.5 + 0.5, 0.0, 1.0))
						if rim > 0.0:
							var aside := clampf(1.0 - inner / r, 0.0, 1.0)
							ink = ink.lerp(rim_ink, rim * aside * aside)
						we[k] = minf(all, lid)
						if build > 0.0:
							# Coming back after having been away adds another layer.
							var u := ua + (ub - ua) * f
							var away := (u - t.seen[k]) / r
							if away > 2.6:
								# The longer the way back, the more of a new layer it is. Turns stay smooth.
								t.passes[k] += t.passing[k] * minf((away - 2.6) * 0.16, 1.0)
								t.passing[k] = 0.0
							t.seen[k] = u
							t.passing[k] = maxf(t.passing[k], clampf(inner / (r * 0.3) + 0.5, 0.0, 1.0))
							var base := t.plain[k].lerp(ink, share)
							t.plain[k] = base
							base.a = 1.0 - pow(1.0 - minf(base.a, 0.99), 1.0 + build * maxf(0.0, t.passes[k] + t.passing[k] - 1.0))
							c[k] = base
						else:
							var had := c[k]
							if soft:
								c[k] = had.lerp(_washed(t.before[k], ink, t.wetted[k]), 1.0 - exp(-3.5 * part))
							elif flows and we[k] > w and absf(had.r - ink.r) + absf(had.g - ink.g) + absf(had.b - ink.b) > 0.04 and had.a > 0.0:
								# Clear water thins the color, but has none of its own to give.
								var much := share * ink.a
								c[k] = Color(Pigment.mix(had, ink, much / maxf(much + (1.0 - share) * had.a, 0.0001)), lerpf(had.a, ink.a, share))
							else:
								c[k] = had.lerp(ink, share)
						var o := k * 4
						if inner > cu[o + 3]:
							uv[k] = Vector2(ua + (ub - ua) * f, side)
							cu[o] = x_row
							cu[o + 1] = r
							cu[o + 2] = number + clampf(pa + (pb - pa) * f, 0.0, 1.0) * 0.99
							cu[o + 3] = inner

	# The colors of a tile, running out along the edge of what is painted there. Water carries the edge
	# further, and without this the color would end in steps where the grid does.
	func _faded(t: Tile) -> PackedColorArray:
		var out := t.cols.duplicate()
		for k in CORNERS:
			var a := out[k].a
			if a > 0.0:
				var d := clampf(t.cust[k * 4 + 3] / (cell * 1.8) + 0.5, 0.0, 1.0)
				if d < 1.0:
					out[k].a = a * d * d * (3.0 - 2.0 * d)
		return out

	# Where wet color gets further and where it stays behind. One wave is about as wide as the brush.
	static var _drift := _make_drift()

	static func _make_drift() -> FastNoiseLite:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.seed = 5
		n.frequency = 0.12
		n.fractal_octaves = 2
		n.fractal_gain = 0.35
		n.fractal_lacunarity = 1.9
		return n

	# What wet color becomes when some of another gets into it. Clear water thins it, but has no color of
	# its own to give.
	static func _washed(was: Color, ink: Color, m: float) -> Color:
		var much := m * ink.a
		return Color(Pigment.mix(was, ink, much / maxf(much + (1.0 - m) * was.a, 0.0001)), lerpf(was.a, ink.a, m))

	# What reaches a wet place next to the brush. near: 1 at the brush, 0 where it ends.
	func _run_on(t: Tile, k: int, near: float, beyond: float, ink: Color, lid: float, part: float) -> void:
		var had := t.cols[k]
		var other := absf(had.r - ink.r) + absf(had.g - ink.g) + absf(had.b - ink.b)
		var water := had.a > ink.a * 1.6
		if had.a <= 0.0 or (other < 0.05 and not water):
			return
		# It gets much further at some places than at others.
		var at := t.verts[k] / wave
		var far := clampf(0.5 + 0.9 * _drift.get_noise_2d(at.x + number * 13.0 + 71.0, at.y), 0.0, 1.0)
		var got := smoothstep(0.0, 1.0, (near - 0.6 * far) / (1.0 - 0.6 * far))
		if got <= 0.0:
			return
		if water:
			# Water pushes the color away, and it piles up around it.
			var most: float = t.before[k].a * (1.0 + 0.45 * got) if turn > 0 else maxf(had.a, strongest * 1.5 * got)
			t.cols[k].a = maxf(had.a, minf(had.a + 0.35 * got * part * strongest, minf(most, 1.6)))
			return
		if turn > 0 and t.before[k].a > 0.004:
			t.wetted[k] = maxf(t.wetted[k], 0.5 * got)
			t.cols[k] = had.lerp(_washed(t.before[k], Color(ink, maxf(ink.a, had.a)), t.wetted[k]), 1.0 - exp(-2.0 * part))
			return
		var w := beyond * got
		w *= w * 2.2 * part
		var all := t.weight[k] + w
		var share := w / all
		var much := share * ink.a
		t.cols[k] = Color(Pigment.mix(had, ink, much / maxf(much + (1.0 - share) * had.a, 0.0001)), lerpf(had.a, ink.a, share * 0.5))
		t.weight[k] = minf(all, lid)

	## Everything as arrays for a mesh: [corners, colors, uvs, custom, indices or null].
	func arrays() -> Array:
		if not field:
			return [verts, cols, uvs, cust, null]
		var v := PackedVector2Array()
		var c := PackedColorArray()
		var u := PackedVector2Array()
		var x := PackedFloat32Array()
		var idx := PackedInt32Array()
		var all_runs := PackedByteArray()
		var no := 0
		for key: Vector2i in tiles:
			var t: Tile = tiles[key]
			v.append_array(t.verts)
			c.append_array(t.cols)
			u.append_array(t.uvs)
			x.append_array(Mesher.whole(t.cust))
			var runs := t.runs()
			all_runs.append_array(runs)
			Mesher.list_runs(idx, no, runs, 0)
			no += 1
		return [v, c, u, x, idx, null, all_runs]


## A piece of a field: what is known at 9 by 9 places.
class Tile:
	extends RefCounted
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var cust := PackedFloat32Array()
	var weight := PackedFloat32Array()
	var plain := PackedColorArray()
	var passes := PackedFloat32Array()
	var passing := PackedFloat32Array()
	var seen := PackedFloat32Array()
	var changed := true
	var turn := 0
	var before := PackedColorArray()     # the colors when the stroke that runs into them began
	var wetted := PackedFloat32Array()   # how much of it got in, 0 to 1
	var mesh: ArrayMesh = null           # while drawing

	func _init(corner := Vector2.ZERO, cell := 0.0, builds := false, outside := 0.0) -> void:
		if cell <= 0.0:
			return
		verts.resize(CORNERS)
		for j in SIDE:
			for i in SIDE:
				verts[j * SIDE + i] = corner + Vector2(i, j) * cell
		cols.resize(CORNERS)
		cols.fill(Color(0.0, 0.0, 0.0, 0.0))
		uvs.resize(CORNERS)
		cust.resize(CORNERS * 4)
		for k in CORNERS:
			# Just out of reach, so the edge of what is known stays well outside.
			cust[k * 4 + 3] = outside
		weight.resize(CORNERS)
		if builds:
			plain.resize(CORNERS)
			passes.resize(CORNERS)
			passing.resize(CORNERS)
			seen.resize(CORNERS)
			seen.fill(-1000000.0)

	func copy() -> Tile:
		var t := Tile.new()
		t.verts = verts
		t.cols = cols.duplicate()
		t.uvs = uvs.duplicate()
		t.cust = cust.duplicate()
		t.weight = weight.duplicate()
		t.turn = turn
		# Never changed again, so it can be shared.
		t.before = before
		t.wetted = wetted.duplicate()
		if not plain.is_empty():
			t.plain = plain.duplicate()
			t.passes = passes.duplicate()
			t.passing = passing.duplicate()
			t.seen = seen.duplicate()
		return t

	## Which squares of each row have any ink: from, to. About half of them have none, and the
	## graphics chip would work through every pixel of them.
	func runs() -> PackedByteArray:
		var a := PackedByteArray()
		a.resize(SIDE)
		var b := a.duplicate()
		for j in SIDE:
			var o := j * SIDE
			var lo := 0
			while lo < SIDE and weight[o + lo] <= 0.0:
				lo += 1
			var hi := SIDE - 1
			while hi > lo and weight[o + hi] <= 0.0:
				hi -= 1
			a[j] = lo
			b[j] = hi if lo < SIDE else 0
		var out := PackedByteArray()
		out.resize((SIDE - 1) * 2)
		for j in SIDE - 1:
			var lo := mini(a[j], a[j + 1])
			if lo < SIDE:
				out[j * 2] = maxi(lo - 1, 0)
				out[j * 2 + 1] = mini(maxi(b[j], b[j + 1]) + 1, SIDE - 1)
		return out

	func to_mesh() -> ArrayMesh:
		if mesh == null or changed:
			# The row has to be the same all over, or corners nobody reached would point elsewhere.
			mesh = Mesher.make_mesh([verts, cols, uvs, Mesher.whole(cust), Mesher.indices(0)], mesh)
			changed = false
		return mesh


## Turns corners into meshes.
class Mesher:
	extends RefCounted
	static var _hold := Mutex.new()

	# Corners no piece came near still need to know their brush: triangles take it from one corner.
	static func whole(cust: PackedFloat32Array) -> PackedFloat32Array:
		var good := -1
		for k in range(0, cust.size(), 4):
			if cust[k] != 0.0:
				good = k
				break
		if good < 0:
			return cust
		for k in range(0, cust.size(), 4):
			if cust[k] == 0.0:
				cust[k] = cust[good]
				cust[k + 1] = cust[good + 1]
				cust[k + 2] = cust[good + 2]
		return cust

	static var _idx: Array[PackedInt32Array] = []

	## The triangles of tile no. in a list of tiles.
	static func indices(no: int) -> PackedInt32Array:
		_hold.lock()
		while _idx.size() <= no:
			var a := PackedInt32Array()
			var o := _idx.size() * CORNERS
			for j in SIDE - 1:
				for i in SIDE - 1:
					var k := o + j * SIDE + i
					a.append_array(PackedInt32Array([k, k + 1, k + SIDE + 1, k, k + SIDE + 1, k + SIDE]))
			_idx.append(a)
		var got := _idx[no]
		_hold.unlock()
		return got

	## The same, only for the squares that have ink. at: where those of this tile begin in runs.
	static func list_runs(idx: PackedInt32Array, no: int, runs: PackedByteArray, at: int) -> void:
		var all := indices(no)
		var from := -1
		var to := -1
		for j in SIDE - 1:
			var a := (j * (SIDE - 1) + runs[at + j * 2]) * 6
			var b := (j * (SIDE - 1) + runs[at + j * 2 + 1]) * 6
			if a >= b:
				continue
			if a != to:
				if to > from:
					idx.append_array(all.slice(from, to))
				from = a
			to = b
		if to > from:
			idx.append_array(all if to - from == all.size() else all.slice(from, to))

	## Adds where moved corners were drawn, if any were. Returns the format of the mesh.
	static func own_into(arr: Array, own: Variant) -> int:
		var format := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		if own == null or (own as PackedVector2Array).is_empty():
			return format
		arr[Mesh.ARRAY_CUSTOM1] = (own as PackedVector2Array).to_byte_array().to_float32_array()
		return format | (Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)

	static func make_mesh(a: Array, into: ArrayMesh = null) -> ArrayMesh:
		var m := into if into != null else ArrayMesh.new()
		m.clear_surfaces()
		if (a[0] as PackedVector2Array).is_empty():
			return m
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = a[0]
		arr[Mesh.ARRAY_COLOR] = a[1]
		arr[Mesh.ARRAY_TEX_UV] = a[2]
		arr[Mesh.ARRAY_CUSTOM0] = a[3]
		if a[4] != null:
			arr[Mesh.ARRAY_INDEX] = a[4]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, own_into(arr, a[5] if a.size() > 5 else null))
		return m


## The triangles of tile no. in a list of tiles.
static func indices(no: int) -> PackedInt32Array:
	return Mesher.indices(no)


static func list_runs(idx: PackedInt32Array, no: int, runs: PackedByteArray, at: int) -> void:
	Mesher.list_runs(idx, no, runs, at)


## A mesh from what Painter.arrays() gives. On the main thread.
static func make_mesh(a: Array, into: ArrayMesh = null) -> ArrayMesh:
	turn_page()
	return Mesher.make_mesh(a, into)

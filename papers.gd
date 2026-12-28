extends RefCounted
## The patterns a page can have: how the page draws them (shader) and as lines, for PDFs and previews.
## The order is saved in notes, so new ones go to the end.

const NAMES := ["Blank", "Dots", "Lines", "Grid", "Isometric", "Iso Dots", "Hexagons", "Engineering", "Millimeter", "Semi-Log", "Log-Log",
	"Music", "Notebook", "Handwriting", "Storyboard", "Polar"]
const HINTS := ["", "", "", "", "For 3D sketches", "For 3D sketches", "For organic chemistry and maps", "Every fifth line is bold", "Like graph paper", "Logarithmic upward", "Logarithmic both ways",
	"Staves", "Lines with a margin", "With a middle line, for practice", "Frames with room for notes", "Circles and angles"]

## Every pattern, the plain ones too: how much of the line color there is at a place of the page
const SHADER_ALL := SHADER + """
float paper_lines(int t, vec2 wp, float s, float z, float scale) {
	if (t == 0) return 0.0;
	if (t > 3) return paper_pattern(t, wp, s, z, scale);
	vec2 g_mod = abs(mod(wp + s * 0.5, s) - s * 0.5) * z;
	float fade = smoothstep(2.0, 6.0, s * z);
	if (t == 1) {
		float r = 2.5 * max(0.4, scale) * z;
		float eff_r = max(r, 0.5);
		return (1.0 - smoothstep(eff_r - 0.5, eff_r + 0.5, length(g_mod))) * min(1.0, (r * r) / (eff_r * eff_r)) * fade;
	}
	float hw = max(0.4, scale) * 0.5 * z;
	float eff_hw = max(hw, 0.5);
	return (1.0 - smoothstep(eff_hw - 0.5, eff_hw + 0.5, (t == 2) ? g_mod.y : min(g_mod.x, g_mod.y))) * min(1.0, hw / 0.5) * fade;
}
"""

const SHADER := """
float rep(float v, float s) { return abs(mod(v + s * 0.5, s) - s * 0.5); }
float ln(float d, float w, float z, float scale) {
	float hw = max(0.4, scale) * w * 0.5 * z;
	float eff = max(hw, 0.5);
	return (1.0 - smoothstep(eff - 0.5, eff + 0.5, d * z)) * min(1.0, hw / 0.5);
}
float fine(float s, float z) { return smoothstep(3.0, 8.0, s * z); }
float logline(float v, float s, float z, float scale) {
	float big = s * 8.0;
	float f = 1.0 - mod(v, big) / big;
	float a = 0.0;
	for (int k = 1; k < 11; k++) {
		a = max(a, ln(abs(f - log(float(k)) / log(10.0)) * big, (k == 1 || k == 10) ? 1.8 : 0.7, z, scale));
	}
	return a;
}
float paper_pattern(int t, vec2 p, float s, float z, float scale) {
	float h = s * 0.8660254;
	if (t == 4) {
		float d = min(rep(p.x, h), min(rep(p.x * 0.5 + p.y * 0.8660254, h), rep(-p.x * 0.5 + p.y * 0.8660254, h)));
		return ln(d, 1.0, z, scale) * fine(s, z);
	}
	if (t == 5) {
		float d = min(length(vec2(rep(p.x, 2.0 * h), rep(p.y, s))), length(vec2(rep(p.x - h, 2.0 * h), rep(p.y - s * 0.5, s))));
		return ln(d, 4.0, z, scale) * fine(s, z);
	}
	if (t == 6) {
		vec2 c = vec2(s, s * 1.7320508);
		vec2 a = abs(mod(p + c * 0.5, c) - c * 0.5);
		vec2 b = abs(mod(p - c * 0.5 + c * 0.5, c) - c * 0.5);
		vec2 q = dot(a, a) < dot(b, b) ? a : b;
		return ln(s * 0.5 - max(q.x, dot(q, vec2(0.5, 0.8660254))), 1.0, z, scale) * fine(s, z);
	}
	if (t == 7) {
		float a = ln(min(rep(p.x, s / 5.0), rep(p.y, s / 5.0)), 0.6, z, scale) * 0.55 * fine(s / 5.0, z);
		return max(a, ln(min(rep(p.x, s), rep(p.y, s)), 1.4, z, scale) * fine(s, z));
	}
	if (t == 8) {
		float a = ln(min(rep(p.x, s / 10.0), rep(p.y, s / 10.0)), 0.4, z, scale) * 0.5 * fine(s / 10.0, z);
		a = max(a, ln(min(rep(p.x, s / 2.0), rep(p.y, s / 2.0)), 0.8, z, scale) * 0.75 * fine(s / 2.0, z));
		return max(a, ln(min(rep(p.x, s), rep(p.y, s)), 1.5, z, scale) * fine(s, z));
	}
	if (t == 9) {
		return max(ln(rep(p.x, s), 0.8, z, scale) * fine(s, z), logline(p.y, s, z, scale));
	}
	if (t == 10) {
		return max(logline(-p.x, s, z, scale), logline(p.y, s, z, scale));
	}
	if (t == 11) {
		float y = mod(p.y + s * 0.2, s * 4.0) - s * 0.2;
		return y < s * 1.8 ? ln(rep(y, s * 0.4), 1.0, z, scale) * fine(s * 0.4, z) : 0.0;
	}
	if (t == 12) {
		return max(ln(rep(p.y, s), 1.0, z, scale) * fine(s, z), ln(abs(p.x - s * 3.0), 2.0, z, scale));
	}
	if (t == 13) {
		float y = mod(p.y + s * 0.5, s * 3.0) - s * 0.5;
		float mid = mod(p.x, s * 0.5) < s * 0.28 ? 0.8 : 0.0;
		return fine(s, z) * max(max(ln(abs(y), 1.0, z, scale), ln(abs(y - s * 2.0), 1.6, z, scale)), ln(abs(y - s), 0.8, z, scale) * mid);
	}
	if (t == 14) {
		vec2 q = mod(p, vec2(s * 10.0, s * 8.0));
		vec2 m = abs(q - vec2(s * 5.0, s * 3.03)) - vec2(s * 4.5, s * 2.53);
		float box = abs(max(m.x, m.y));
		float a = ln(box, 1.8, z, scale);
		if (abs(q.x - s * 5.0) < s * 4.5) {
			a = max(a, ln(min(abs(q.y - s * 6.4), abs(q.y - s * 7.2)), 0.8, z, scale) * 0.7);
		}
		return a;
	}
	if (t == 15) {
		vec2 q = mod(p, vec2(s * 16.0)) - vec2(s * 8.0);
		float r = length(q);
		if (r > s * 7.0 + 2.0 / z) return 0.0;
		float a = ln(rep(r, s), 0.9, z, scale) * step(s * 0.5, r);
		float turn = atan(q.y, q.x);
		float off = abs(mod(turn + 0.2617994, 0.5235988) - 0.2617994) * r;
		a = max(a, ln(off, 0.7, z, scale) * step(s, r));
		return max(a, ln(min(abs(q.x), abs(q.y)), 1.5, z, scale)) * fine(s, z);
	}
	return 0.0;
}
"""


## The pattern as lines within an area: [[points in pairs, width], ...]. Dots are pairs of equal points.
static func lines(t: int, r: Rect2, s: float) -> Array:
	var out := []
	var h := s * sqrt(3.0) * 0.5
	match t:
		1: out.append([_dots(r, Vector2(s, s), Vector2.ZERO), 3.6])
		2: out.append([_rows(r, s), 1.0])
		3: out.append([_rows(r, s) + _cols(r, s), 1.0])
		4: out.append([_cols(r, h) + _slanted(r, Vector2(0.5, 0.8660254), h) + _slanted(r, Vector2(-0.5, 0.8660254), h), 1.0])
		5: out.append([_dots(r, Vector2(2.0 * h, s), Vector2.ZERO) + _dots(r, Vector2(2.0 * h, s), Vector2(h, s * 0.5)), 3.6])
		6:
			var g := PackedVector2Array()
			var c := Vector2(s, s * sqrt(3.0))
			var k := s / sqrt(3.0)
			for off: Vector2 in [Vector2.ZERO, c * 0.5]:
				for m: Vector2 in _spots(r.grow(s), c, off):
					# Three sides each: the neighbors draw the others.
					for e in [[Vector2(0, -k), Vector2(s * 0.5, -k * 0.5)], [Vector2(s * 0.5, -k * 0.5), Vector2(s * 0.5, k * 0.5)], [Vector2(s * 0.5, k * 0.5), Vector2(0, k)]]:
						_clip(g, r, m + e[0], m + e[1])
			out.append([g, 1.0])
		7:
			out.append([_rows(r, s / 5.0) + _cols(r, s / 5.0), 0.4])
			out.append([_rows(r, s) + _cols(r, s), 1.4])
		8:
			out.append([_rows(r, s / 10.0) + _cols(r, s / 10.0), 0.25])
			out.append([_rows(r, s / 2.0) + _cols(r, s / 2.0), 0.6])
			out.append([_rows(r, s) + _cols(r, s), 1.4])
		9, 10:
			var thin := PackedVector2Array()
			var bold := PackedVector2Array()
			if t == 9:
				thin = _cols(r, s)
			var big := s * 8.0
			for k in range(1, 10):
				var f := (1.0 - log(k) / log(10.0)) * big
				var y := (floorf((r.position.y - f) / big) + 1.0) * big + f
				while y <= r.end.y:
					(bold if k == 1 else thin).append_array([Vector2(r.position.x, y), Vector2(r.end.x, y)])
					y += big
				if t == 10:
					var x := (floorf((r.position.x + f - big) / big) + 1.0) * big + big - f
					while x <= r.end.x:
						(bold if k == 1 else thin).append_array([Vector2(x, r.position.y), Vector2(x, r.end.y)])
						x += big
			out.append([thin, 0.7])
			out.append([bold, 1.8])
		11:
			var g := PackedVector2Array()
			for k in 5:
				g.append_array(_rows(r, s * 4.0, s * 0.4 * k))
			out.append([g, 1.0])
		12:
			out.append([_rows(r, s), 1.0])
			var m := PackedVector2Array()
			if s * 3.0 > r.position.x and s * 3.0 < r.end.x:
				m = PackedVector2Array([Vector2(s * 3.0, r.position.y), Vector2(s * 3.0, r.end.y)])
			out.append([m, 2.0])
		13:
			out.append([_rows(r, s * 3.0), 1.0])
			out.append([_rows(r, s * 3.0, s * 2.0), 1.6])
			var g := PackedVector2Array()
			var mid := _rows(r, s * 3.0, s)
			for i in range(0, mid.size(), 2):
				var x := floorf(r.position.x / (s * 0.5)) * s * 0.5
				while x < r.end.x:
					_clip(g, r, Vector2(x, mid[i].y), Vector2(x + s * 0.28, mid[i].y))
					x += s * 0.5
			out.append([g, 0.8])
		14:
			var g := PackedVector2Array()
			var n := PackedVector2Array()
			for m: Vector2 in _spots(r.grow(s * 10.0), Vector2(s * 10.0, s * 8.0), Vector2.ZERO):
				var a := m + Vector2(s, s) * 0.5
				var b := a + Vector2(9.0, 5.06) * s
				for e in [[a, Vector2(b.x, a.y)], [Vector2(b.x, a.y), b], [b, Vector2(a.x, b.y)], [Vector2(a.x, b.y), a]]:
					_clip(g, r, e[0], e[1])
				for y: float in [6.4, 7.2]:
					_clip(n, r, Vector2(a.x, m.y + s * y), Vector2(b.x, m.y + s * y))
			out.append([g, 1.8])
			out.append([n, 0.6])
		15:
			var g := PackedVector2Array()
			var ax := PackedVector2Array()
			for m: Vector2 in _spots(r.grow(s * 16.0), Vector2(s, s) * 16.0, Vector2(s, s) * 8.0):
				for k in range(1, 8):
					for i in 72:
						_clip(g, r, m + Vector2.from_angle(TAU * i / 72.0) * s * k, m + Vector2.from_angle(TAU * (i + 1) / 72.0) * s * k)
				for i in 12:
					var d := Vector2.from_angle(TAU * i / 12.0) * s
					_clip(ax if i % 3 == 0 else g, r, m + (Vector2.ZERO if i % 3 == 0 else d), m + d * 7.0)
			out.append([g, 0.8])
			out.append([ax, 1.5])
	return out


static func _rows(r: Rect2, s: float, off := 0.0) -> PackedVector2Array:
	var g := PackedVector2Array()
	var y := ceilf((r.position.y - off) / s) * s + off
	while y <= r.end.y:
		g.append(Vector2(r.position.x, y))
		g.append(Vector2(r.end.x, y))
		y += s
	return g


static func _cols(r: Rect2, s: float) -> PackedVector2Array:
	var g := PackedVector2Array()
	var x := ceilf(r.position.x / s) * s
	while x <= r.end.x:
		g.append(Vector2(x, r.position.y))
		g.append(Vector2(x, r.end.y))
		x += s
	return g


# Lines across n, one every s.
static func _slanted(r: Rect2, n: Vector2, s: float) -> PackedVector2Array:
	var g := PackedVector2Array()
	var lo := INF
	var hi := -INF
	for c: Vector2 in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
		lo = minf(lo, c.dot(n))
		hi = maxf(hi, c.dot(n))
	var far := r.size.length()
	var mid := r.get_center()
	var k := ceilf(lo / s) * s
	while k <= hi:
		var p := mid + n * (k - mid.dot(n))
		_clip(g, r, p - n.orthogonal() * far, p + n.orthogonal() * far)
		k += s
	return g


static func _spots(r: Rect2, c: Vector2, off: Vector2) -> Array:
	var out := []
	var y := ceilf((r.position.y - off.y) / c.y) * c.y + off.y
	while y <= r.end.y:
		var x := ceilf((r.position.x - off.x) / c.x) * c.x + off.x
		while x <= r.end.x:
			out.append(Vector2(x, y))
			x += c.x
		y += c.y
	return out


static func _dots(r: Rect2, c: Vector2, off: Vector2) -> PackedVector2Array:
	var g := PackedVector2Array()
	for p: Vector2 in _spots(r, c, off):
		g.append(p)
		g.append(p)
	return g


static func _clip(g: PackedVector2Array, r: Rect2, a: Vector2, b: Vector2) -> void:
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	for e: Array in [[-d.x, a.x - r.position.x], [d.x, r.end.x - a.x], [-d.y, a.y - r.position.y], [d.y, r.end.y - a.y]]:
		var p: float = e[0]
		var q: float = e[1]
		if absf(p) < 0.000001:
			if q < 0.0:
				return
		elif p < 0.0:
			t0 = maxf(t0, q / p)
		else:
			t1 = minf(t1, q / p)
	if t0 < t1:
		g.append(a + d * t0)
		g.append(a + d * t1)


## A small picture of a pattern.
static func paint(ci: CanvasItem, r: Rect2, t: int, col: Color) -> void:
	var s := 11.0
	var shift := Vector2.ZERO
	match t:
		1, 2, 3: s = 9.0
		4, 5, 6: s = 12.0
		7: s = 22.0
		8: s = 30.0
		9, 10: s = r.size.y / 8.0
		11: s = 11.0
		12: s = 8.0
		13: s = 8.0
		14: s = r.size.x / 10.0
		15:
			s = r.size.y / 15.0
			shift = Vector2(8.0 * s - r.size.x * 0.5, 0.5 * s)
	for e: Array in lines(t, Rect2(shift, r.size), s):
		var g: PackedVector2Array = e[0]
		if g.is_empty():
			continue
		for i in g.size():
			g[i] += r.position - shift
		if g[0] == g[1]:
			for i in range(0, g.size(), 2):
				ci.draw_circle(g[i], 1.0, col, true, -1.0, true)
		else:
			ci.draw_multiline(g, Color(col, col.a * clampf(float(e[1]), 0.35, 1.0)), 1.0, true)

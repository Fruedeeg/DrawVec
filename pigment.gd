extends RefCounted
## How colors behave as pigment.
##
## Mixing red, green and blue light halfway gives gray for blue and yellow. Pigments take light away
## instead, and what is left over in both is green. Mixing the absorption of whole spectra, as
## Kubelka and Munk described it, needs dozens of numbers for each color. Here three are enough: the
## light in three overlapping bands, close to its logarithm. In these numbers an even mix of two colors
## is what their pigments would give, so ordinary blending of the graphics card mixes paint.
## The bands and the curve were fitted to mixtures of spectra.
##
## "Stored" numbers are what the ink picture of a page holds.
##
## Clear ink, such as colored pencil, marker or watercolor, has a picture of its own. Paper can only hold
## so much of it: a red pencil gets a little darker with the second and third layer, and then no more. And
## another color does not make it black, it changes the mixture that lies there. So the picture holds the
## mixture and, as alpha, how much there is (see clear_laid() and clear_seen()).

# How far neighbor bands overlap, the curve, and how much livelier mixtures are than plain averages.
const RG := 0.10
const GB := 0.06
const POWER := 0.09
const FLOOR := 0.0022
const LIVELY := 1.3
const FULL := 0.83
const HOLDS := 1.1                       # how many full layers of clear ink the paper takes
const LAID := 0.25                       # how much of the mixture one full layer makes up

const CODE := """
vec3 pigment_bands(vec3 c) {
	c = clamp(c, 0.0, 1.0);
	vec3 l = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
	l = vec3(mix(l.r, l.g, 0.10), mix(l.g, l.b, 0.06), l.b);
	return (pow(l + 0.0022, vec3(0.09)) - 0.576525) * 2.360311;
}
vec3 pigment_bands_color(vec3 y) {
	vec3 l = pow(clamp(y, 0.0, 1.0) / 2.360311 + 0.576525, vec3(11.111111)) - 0.0022;
	l.g = (l.g - 0.06 * l.b) / 0.94;
	l.r = (l.r - 0.10 * l.g) / 0.90;
	l = clamp(l, 0.0, 1.0);
	return mix(l * 12.92, 1.055 * pow(l, vec3(0.4166667)) - 0.055, step(0.0031308, l));
}
vec3 pigment(vec3 c) {
	vec3 y = pigment_bands(c);
	float m = (y.r + y.g + y.b) / 3.0;
	vec3 d = y - m;
	return m + d / (2.3 - 1.3 * min(length(d) / 0.83, 1.0));
}
vec3 pigment_color(vec3 y) {
	float m = (y.r + y.g + y.b) / 3.0;
	vec3 d = y - m;
	return pigment_bands_color(m + d * 2.3 / (1.0 + 1.3 * min(length(d) / 0.83, 1.0)));
}
vec3 pigment_clear(vec3 c) {
	vec3 y = pigment_bands(c);
	float m = max(y.r, max(y.g, y.b));
	vec3 d = m - y;
	return m - d / (2.3 - 1.3 * max(d.r, max(d.g, d.b)));
}
// A layer of clear ink. amount: 1 is its full color. deep: how much darker than that many layers get.
vec4 clear_laid(vec3 color, float amount, float deep, float cover) {
	float light = dot(color, vec3(0.3, 0.5, 0.2));
	float h = deep / (1.0 - 0.22 * light);
	float a = (1.0 - exp(-0.25 * pow(max(amount, 0.0001), 1.2 - 0.3 * light * light) / h)) * cover;
	return vec4(pigment(pow(max(color, vec3(0.03)), vec3(h))) * a, a);
}
// The light that gets through all of the layers.
vec3 clear_seen(vec4 g) {
	if (g.a < 0.002) return vec3(1.0);
	float much = -log(max(1.0 - g.a, 0.003)) / 0.25;
	float k = much / 1.1;
	k *= k;
	return pow(max(pigment_color(g.rgb / g.a), vec3(0.003)), vec3(much / sqrt(sqrt(1.0 + k * k))));
}
vec3 pigment_clear_color(vec3 y) {
	float m = max(y.r, max(y.g, y.b));
	vec3 d = m - y;
	return pigment_bands_color(m - d * 2.3 / (1.0 + 1.3 * max(d.r, max(d.g, d.b))));
}
"""


static func bands(c: Color) -> Vector3:
	var l := Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0)).srgb_to_linear()
	return Vector3(_bend(lerpf(l.r, l.g, RG)), _bend(lerpf(l.g, l.b, GB)), _bend(l.b))


static func _bend(x: float) -> float:
	return (pow(x + FLOOR, POWER) - _a) * _b


static var _a := pow(FLOOR, POWER)
static var _b := 1.0 / (pow(1.0 + FLOOR, POWER) - pow(FLOOR, POWER))


static func bands_color(y: Vector3) -> Color:
	var r := pow(clampf(y.x, 0.0, 1.0) / _b + _a, 1.0 / POWER) - FLOOR
	var g := pow(clampf(y.y, 0.0, 1.0) / _b + _a, 1.0 / POWER) - FLOOR
	var b := pow(clampf(y.z, 0.0, 1.0) / _b + _a, 1.0 / POWER) - FLOOR
	g = (g - GB * b) / (1.0 - GB)
	r = (r - RG * g) / (1.0 - RG)
	return Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0)).linear_to_srgb()


static func stored(c: Color) -> Vector3:
	var y := bands(c)
	var m := (y.x + y.y + y.z) / 3.0
	var d := y - Vector3(m, m, m)
	return Vector3(m, m, m) + d / (1.0 + LIVELY - LIVELY * minf(d.length() / FULL, 1.0))


static func color(y: Vector3) -> Color:
	var m := (y.x + y.y + y.z) / 3.0
	var d := y - Vector3(m, m, m)
	return bands_color(Vector3(m, m, m) + d * (1.0 + LIVELY) / (1.0 + LIVELY * minf(d.length() / FULL, 1.0)))


## Mixes two paints. t: how much of b.
static func mix(a: Color, b: Color, t: float) -> Color:
	var c := color(stored(a).lerp(stored(b), clampf(t, 0.0, 1.0)))
	return Color(c, lerpf(a.a, b.a, t))


## Puts ink on top of other ink, both with how much of the paper they cover.
static func over(top: Color, below: Color) -> Color:
	var rest := below.a * (1.0 - top.a)
	var a := top.a + rest
	if a <= 0.0001:
		return Color(0, 0, 0, 0)
	return Color(color((stored(top) * top.a + stored(below) * rest) / a), a)

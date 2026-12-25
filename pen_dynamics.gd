class_name PenDynamics
extends RefCounted

enum Mode {
	PRESSURE_LINEAR,
	PRESSURE_SCURVE,
	SPEED_TAPER,
	SPEED_SWELL,
	PRESSURE_SPEED,
	CALLIGRAPHY_NIB,
	PEN_TILT_SHADE,
	TILT_ROTATION_NIB,
	BARREL_ROLL_NIB,
	COPPERPLATE_FLEX,
	CHINESE_BRUSH,
	CURVATURE_THIN,
	CURVATURE_FLARE,
	ARCHITECT_NIB,
	COMIC_G_PEN,
	FLAT_MARKER_3D,
	ACCELERATION_WHIP,
	RIBBON_WAVE,
	# Saved by number in notes' presets: only ever add at the end.
	BALLPOINT,
	FOUNTAIN_REAL,
	BRUSH_PEN,
	PENCIL,
	ROUGH_INK,
	QUILL,
	PRESSURE_INVERTED,
	GROWING,
	PEARLS,
	THORNS,
	BAMBOO,
}

const MODE_NAMES: Array[String] = [
	"Pressure (Linear)",
	"Pressure (Ink S-Curve)",
	"Speed Taper (Fountain)",
	"Speed Swell (Marker)",
	"Pressure + Speed (Brush)",
	"Calligraphy Nib (Angle)",
	"Pen Tilt Shading",
	"Tilt-Rotated Nib",
	"Barrel Roll Chisel (Pro)",
	"Copperplate Flex Nib",
	"Sumi / Hair Brush",
	"Curvature Pinch (Corners)",
	"Art Nouveau Flare (Curves)",
	"Architect Nib (Horiz Bold)",
	"Manga G-Pen (Snap Contrast)",
	"Chisel Marker (Tilt + Angle)",
	"Whip / Flick (Acceleration)",
	"Ornamental Wave (Distance)",
	"Ballpoint",
	"Fountain Pen (Real Ink)",
	"Brush Pen",
	"Pencil",
	"Rough Ink",
	"Quill",
	"Inverted Pressure",
	"Growing Line",
	"Pearl Chain",
	"Thorns",
	"Bamboo",
]

const MODE_DESCS: Array[String] = [
	"Classic linear stylus pressure scaling from Min Pressure up to full brush size.",
	"Firm mid-weight response with delicate hairlines on light touch and bold peaks.",
	"Fast strokes taper thin like an ink pen; slow strokes pool richer, wider ink.",
	"Slow strokes stay crisp and controlled; fast sweeps swell bolder like a marker.",
	"Stylus pressure controls stroke body while fast flicks naturally taper down.",
	"Fixed flat chisel nib whose width varies with stroke direction relative to Nib Angle.",
	"Tilting the stylus sideways widens shading smoothly up to 2.2x base width.",
	"Stylus azimuth tilt dynamically rotates the chisel nib angle as you turn your hand.",
	"Flat chisel nib rotated live by Apple Pencil Pro barrel roll (falls back to tilt azimuth), modulated by pressure.",
	"Pointed calligraphy pen: downstrokes flex boldly with pressure while upstrokes stay crisp hairlines.",
	"Pools rich ink on slow turns and pressure; thins dramatically on fast sweeping flicks.",
	"Narrows automatically at tight bends and sharp corners to prevent ink blobs in small writing.",
	"Swells expressively through sweeping curves and loops while keeping straight segments slender.",
	"Architectural fountain grind: razor-thin vertical strokes with bold horizontal crossbars.",
	"High-contrast dip pen with steep pressure snap and fast-flick taper for expressive inking.",
	"Combines nib orientation with stylus lean: upright draws a crisp edge, leaning flat opens a wide wedge.",
	"Fast acceleration snaps thin like a whip flick; braking into stops swells gently as ink pools.",
	"Smooth rhythmic ribbon oscillation along stroke length for decorative borders and underlines.",
	"Almost the same width everywhere, with just a hint of pressure. Made for fast, small writing.",
	"Pressure, nib angle and speed each play a small part, like a real fountain pen.",
	"From hairline to very wide with pressure, with a soft start where the tip touches down.",
	"Light pressure, a fine grain, and broad shading when you lay the pen on its side.",
	"An uneven edge as on rough paper. Pressure still controls the width.",
	"Bold downstrokes, thin upstrokes and a slightly scratchy edge.",
	"The lighter you press, the wider the line.",
	"Starts fine and gets wider the longer the stroke.",
	"A string of beads. Good for frames and dividers.",
	"Runs from wide to thin over and over, like a thorny stem.",
	"An even line with small knots at regular distances.",
]

## How the modes are grouped where they are picked.
const MODE_GROUPS := [
	["Everyday", [0, 1, 18, 19, 2, 21, 24]],
	["Calligraphy", [5, 9, 23, 13, 7, 8]],
	["Brush & Ink", [20, 10, 4, 14, 3, 16, 22]],
	["Shading & Curves", [6, 15, 11, 12, 25]],
	["Decorative", [17, 26, 27, 28]],
]

## Short names for small tiles.
const MODE_SHORT: Array[String] = [
	"Pressure", "Ink S-Curve", "Speed Taper", "Speed Swell", "Brush", "Nib", "Tilt Shading", "Tilt Nib",
	"Barrel Roll", "Copperplate", "Sumi Brush", "Pinch", "Flare", "Architect", "G-Pen", "Chisel", "Whip", "Wave",
	"Ballpoint", "Fountain", "Brush Pen", "Pencil", "Rough Ink", "Quill", "Inverted", "Growing", "Pearls", "Thorns", "Bamboo",
]
const CURVE_SHORT: Array[String] = ["Balanced", "Linear", "Soft", "Firm", "Contrast", "Two-Tone", "Late", "Early", "Three Steps"]
const TAPER_SHORT: Array[String] = ["None", "Subtle", "Exit Flick", "Spindle", "Entry", "Teardrop", "Needle", "Comet", "Leaf", "Ink Dots", "Hourglass"]

enum PressureCurve {
	BALANCED,
	LINEAR_RAW,
	SOFT_LIGHT,
	FIRM_HEAVY,
	S_CURVE_SNAP,
	STEP_INK,
	LATE_BLOOM,
	EARLY_FULL,
	THREE_STEPS,
}

const PRESSURE_CURVE_NAMES: Array[String] = [
	"Balanced (Standard)",
	"Linear (Raw Sensor)",
	"Soft / Light Touch",
	"Firm / Heavy Hand",
	"Contrast S-Curve",
	"Two-Tone Ink (Bold/Fine)",
	"Late Bloom",
	"Early Full",
	"Three Steps",
]

const PRESSURE_CURVE_DESCS: Array[String] = [
	"Mild gamma boost (p^0.75) for natural everyday handwriting across most styluses.",
	"Direct unmodified hardware pressure values for calibrated linear control.",
	"Reaches wider strokes easily with minimal force; ideal for light-touch writers.",
	"Requires firmer pressure to swell wide, keeping fine hairlines steady and crisp.",
	"Holds light touches thin and firm touches bold with a crisp transition in the middle.",
	"Snaps smoothly between thin hairline and bold stroke tones around mid-pressure.",
	"Stays fine for normal writing and only opens up when you really press.",
	"Reaches full width at a little over half pressure, then stays there.",
	"Fine, medium and bold with soft transitions, like three pens in one.",
]

enum TaperMode {
	NONE,
	SUBTLE_TIPS,
	CALLIGRAPHY_FLICK,
	SYMMETRIC_SPINDLE,
	FOUNTAIN_ENTRY,
	BRUSH_TEARDROP,
	NEEDLE,
	COMET,
	LEAF,
	INK_DOTS,
	HOURGLASS,
}

const TAPER_MODE_NAMES: Array[String] = [
	"None (Natural)",
	"Subtle Needle Tips",
	"Calligraphy Exit Flick",
	"Symmetric Spindle",
	"Fountain Entry Swell",
	"Brush Teardrop",
	"Long Needle",
	"Comet",
	"Leaf",
	"Ink Dots",
	"Hourglass",
]

const TAPER_MODE_DESCS: Array[String] = [
	"Keeps exact start and end widths from your live stroke dynamics.",
	"Gently narrows both stroke entry and exit for clean, refined line endings.",
	"Preserves natural entry weight and feathers the exit smoothly into a sharp tail.",
	"Smoothly tapers both ends toward the middle for elegant flourish strokes.",
	"Quick tapered lead-in that swells smoothly into the full body of the stroke.",
	"Soft rounded brush entry that tapers long and gracefully into a fine point.",
	"Long, very sharp points at both ends.",
	"Starts bold and thins out over the whole stroke.",
	"Swells to the middle of the stroke and closes again, whatever its length.",
	"The ends are a little thicker, as if ink had pooled where the pen rested.",
	"Full ends with a slim waist in between.",
]


## What the color of a stroke may follow.
enum Ink { SOLID, PRESSURE, SPEED, ALONG, RIPPLE, RAINBOW, DIRECTION, TILT, MARBLED }

const INK_NAMES: Array[String] = ["Solid", "Pressure", "Speed", "Fade", "Ripple", "Rainbow", "Direction", "Tilt", "Marbled"]
const INK_DESCS: Array[String] = [
	"One color for the whole stroke.",
	"Press lightly for the second color, firmly for the pen color.",
	"Fast strokes drift toward the second color.",
	"Fades from the pen color to the second color along the stroke.",
	"Goes back and forth between both colors.",
	"Runs through the color wheel, starting at the pen color.",
	"The color depends on which way the pen moves.",
	"The flatter you hold the pen, the more of the second color shows.",
	"Both colors mix irregularly, like marbled ink.",
]

## Ready-made pens, each with a job of its own. Anything not named here goes back to its default.
## Where a ready-made pen says nothing, it means these.
const STYLE_RESET := {"width_dynamics_mode": 0, "width_dynamics_strength": 1.0, "stroke_taper_mode": 0, "stroke_taper_strength": 0.7, "pressure_curve_mode": 0, "ink_effect": 0, "ink_strength": 1.0, "ink_length": 300.0, "ink_color2": "light", "line_dashed": false, "pen_fill_enabled": false}

const STYLES := [
	{"name": "Fineliner", "brush_size": 1.6, "width_dynamics_mode": 18, "width_dynamics_strength": 0.3, "tip": "Even and thin, for everyday notes"},
	{"name": "Ballpoint", "brush_size": 2.0, "width_dynamics_mode": 18, "tip": "A hint of pressure, for fast writing"},
	{"name": "Gel Pen", "brush_size": 2.6, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "tip": "Always exactly the same width"},
	{"name": "Fountain", "brush_size": 3.0, "width_dynamics_mode": 19, "stroke_taper_mode": 1, "stroke_taper_strength": 0.6, "tip": "Lively handwriting"},
	{"name": "Small Notes", "brush_size": 1.3, "width_dynamics_mode": 11, "width_dynamics_strength": 0.7, "tip": "Thins out in tight curves, so small letters stay open"},
	{"name": "Pencil", "brush_size": 2.4, "width_dynamics_mode": 21, "ink_effect": 1, "ink_strength": 0.75, "ink_color2": "light", "tip": "Lighter with less pressure, and shades when you tilt it"},
	{"name": "Felt Tip", "brush_size": 4.0, "width_dynamics_mode": 1, "width_dynamics_strength": 0.35, "stroke_taper_mode": 1, "stroke_taper_strength": 0.4, "tip": "For headings"},
	{"name": "Marker", "brush_size": 8.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.55, "nib_angle_deg": 45.0, "tip": "A chisel tip, for titles and boards"},
	{"name": "Steady Line", "brush_size": 2.2, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "smoothing": 0.9, "tip": "Takes the shake out, for diagrams and underlines"},
	{"name": "Dashed", "brush_size": 2.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "line_dashed": true, "tip": "Hidden edges, cut lines and guides"},
	{"name": "Filled Area", "brush_size": 2.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_fill_enabled": true, "fill_opacity": 0.25, "tip": "Fills what you draw around"},
	{"name": "Brush Pen", "brush_size": 6.0, "width_dynamics_mode": 20, "stroke_taper_mode": 5, "stroke_taper_strength": 0.8, "tip": "From hairline to very bold"},
	{"name": "Calligraphy", "brush_size": 6.0, "width_dynamics_mode": 5, "nib_angle_deg": 45.0, "tip": "A broad nib held at 45°"},
	{"name": "Copperplate", "brush_size": 4.0, "width_dynamics_mode": 9, "pressure_curve_mode": 4, "stroke_taper_mode": 1, "tip": "Thin up, bold down"},
	{"name": "Inking", "brush_size": 4.0, "width_dynamics_mode": 14, "stroke_taper_mode": 6, "stroke_taper_strength": 0.9, "tip": "Pointed ends, for drawings"},
]


## Which ready-made pen these settings are, or -1.
static func style_of(c: Object) -> int:
	for i in STYLES.size():
		var st: Dictionary = STYLES[i]
		var same := true
		for k: String in ["width_dynamics_mode", "stroke_taper_mode", "ink_effect", "pressure_curve_mode"]:
			same = same and int(st.get(k, 0)) == int(c.get(k))
		for k: String in ["line_dashed", "pen_fill_enabled"]:
			same = same and bool(st.get(k, false)) == bool(c.get(k))
		same = same and (float(c.get("smoothing")) >= 0.8) == st.has("smoothing")
		if same and is_equal_approx(float(st.get("width_dynamics_strength", 1.0)), float(c.get("width_dynamics_strength"))):
			return i
	return -1


## Where between the pen color (0) and the second color (1) the ink is right now.
static func ink_tone(effect: int, strength: float, p: float, speed_px: float, angle: float, tilt: Vector2, dist_px: float, length_px: float) -> float:
	var t := 0.0
	var len_px := maxf(20.0, length_px)
	match effect:
		Ink.PRESSURE:
			t = 1.0 - smoothstep(0.08, 0.92, p)
		Ink.SPEED:
			t = smoothstep(0.05, 0.85, speed_px / 1400.0)
		Ink.ALONG:
			t = minf(1.0, dist_px / len_px)
		Ink.RIPPLE:
			t = 0.5 - 0.5 * cos(TAU * dist_px / len_px)
		Ink.RAINBOW:
			t = fposmod(dist_px / len_px, 1.0)
			if strength < 0.99:
				t = 1.0 - absf(t * 2.0 - 1.0)
		Ink.DIRECTION:
			t = 0.5 - 0.5 * cos(angle * 2.0 + PI * 0.5)
		Ink.TILT:
			t = smoothstep(0.1, 0.8, tilt.length())
		Ink.MARBLED:
			var x := TAU * dist_px / len_px
			t = clampf(0.5 + 0.3 * sin(x * 1.0) + 0.24 * sin(x * 2.7 + 1.3) + 0.16 * sin(x * 6.1 + 4.0), 0.0, 1.0)
	return clampf(t * clampf(strength, 0.0, 1.0), 0.0, 1.0)


## "light" and "dark" follow the pen color; anything else is a color of its own.
static func second_color(base: Color, spec: String) -> Color:
	match spec:
		"light", "":
			return base.lerp(Color.WHITE, 0.7)
		"dark":
			return base.lerp(Color.BLACK, 0.7)
	return Color.html(spec) if Color.html_is_valid(spec) else base


# Repeatable unevenness along a stroke, about -1..1.
static func _grain(d: float) -> float:
	return (sin(d * 0.61) + sin(d * 1.37 + 1.7) + sin(d * 2.9 + 0.4)) * 0.38


static func get_description(mode: int) -> String:
	if mode >= 0 and mode < MODE_DESCS.size():
		return MODE_DESCS[mode]
	return ""


static func get_pressure_curve_description(curve: int) -> String:
	if curve >= 0 and curve < PRESSURE_CURVE_DESCS.size():
		return PRESSURE_CURVE_DESCS[curve]
	return ""


static func get_taper_description(mode: int) -> String:
	if mode >= 0 and mode < TAPER_MODE_DESCS.size():
		return TAPER_MODE_DESCS[mode]
	return ""


static func map_pressure(raw_p: float, curve: int) -> float:
	if raw_p <= 0.0:
		return 0.5
	var p := clampf(raw_p, 0.0, 1.0)
	match curve:
		PressureCurve.LINEAR_RAW:
			return p
		PressureCurve.SOFT_LIGHT:
			return pow(p, 0.50)
		PressureCurve.FIRM_HEAVY:
			return pow(p, 1.55)
		PressureCurve.S_CURVE_SNAP:
			return smoothstep(0.05, 0.95, p)
		PressureCurve.STEP_INK:
			return lerpf(0.22, 1.0, smoothstep(0.35, 0.65, p))
		PressureCurve.LATE_BLOOM:
			return lerpf(0.12 * p, 1.0, pow(p, 2.6))
		PressureCurve.EARLY_FULL:
			return pow(minf(1.0, p / 0.6), 0.85)
		PressureCurve.THREE_STEPS:
			return lerpf(0.12, 0.5, smoothstep(0.18, 0.36, p)) + 0.5 * smoothstep(0.58, 0.76, p)
		_:
			return pow(p, 0.75)


static func width_slope_for_mode(mode: int) -> float:
	match mode:
		Mode.CALLIGRAPHY_NIB, Mode.TILT_ROTATION_NIB, Mode.PEN_TILT_SHADE, \
		Mode.BARREL_ROLL_NIB, Mode.COPPERPLATE_FLEX, Mode.ARCHITECT_NIB, \
		Mode.COMIC_G_PEN, Mode.FLAT_MARKER_3D, Mode.RIBBON_WAVE, Mode.QUILL, Mode.BRUSH_PEN:
			return 0.26
		Mode.PEARLS, Mode.THORNS, Mode.BAMBOO, Mode.ROUGH_INK:
			return 0.5
		Mode.PENCIL, Mode.FOUNTAIN_REAL:
			return 0.2
		Mode.CHINESE_BRUSH, Mode.CURVATURE_THIN, Mode.CURVATURE_FLARE, Mode.ACCELERATION_WHIP:
			return 0.16
		_:
			return 0.08


## Modes with a rhythm of their own; smoothing their width would wipe it out.
static func has_pattern(mode: int) -> bool:
	return mode in [Mode.RIBBON_WAVE, Mode.ROUGH_INK, Mode.PEARLS, Mode.THORNS, Mode.BAMBOO]


# One pass of a moving average whose window closes toward the ends, so they stay put.
static func _soften(v: PackedFloat32Array, r: int) -> PackedFloat32Array:
	var n := v.size()
	var sum := PackedFloat64Array()
	sum.resize(n + 1)
	for i in n:
		sum[i + 1] = sum[i] + v[i]
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var k := mini(r, mini(i, n - 1 - i))
		out[i] = (sum[i + k + 1] - sum[i - k]) / (2 * k + 1)
	return out


## Goes over a finished freehand stroke once more: widths and tones flow, and the line loses the
## tiny corners of the pen's sampling. The line itself moves by less than a pixel.
static func fair(s: Stroke, reach_px: float, world_px: float, with_line: bool) -> void:
	var n := s.points.size()
	if n < 5:
		return
	var step := maxf(0.05, s.points[0].distance_to(s.points[1]) / world_px)
	for i in range(1, mini(n - 1, 6)):
		step = maxf(step, s.points[i].distance_to(s.points[i + 1]) / world_px)
	if reach_px > 0.0:
		var r := clampi(roundi(reach_px * 0.6 / step), 1, 60)
		s.widths = _soften(_soften(s.widths, r), r)
	if s.tone_kind == Stroke.TONE_BLEND and s.tones.size() == n:
		var t := PackedFloat32Array()
		t.resize(n)
		for i in n:
			t[i] = s.tones[i]
		var r := clampi(roundi(maxf(8.0, reach_px) / step), 1, 60)
		t = _soften(_soften(t, r), r)
		for i in n:
			s.tones[i] = clampi(roundi(t[i]), 0, 255)
	if with_line:
		var most := 0.75 * world_px
		var out := s.points.duplicate()
		for k in 3:
			var src := out.duplicate()
			for i in range(1, n - 1):
				if i > 1 and i < n - 2:
					out[i] = (src[i - 2] + src[i + 2]) * 0.12 + (src[i - 1] + src[i + 1]) * 0.24 + src[i] * 0.28
				else:
					out[i] = (src[i - 1] + src[i + 1]) * 0.25 + src[i] * 0.5
		for i in range(1, n - 1):
			out[i] = s.points[i] + (out[i] - s.points[i]).limit_length(most)
		s.points = out
	s._dirty = true


static func compute_width(
	base_width: float,
	mode: int,
	strength: float,
	min_scale: float,
	use_pressure: bool,
	pressure: float,
	has_pressure: bool,
	speed_px: float,
	stroke_angle: float,
	tilt: Vector2,
	nib_angle_deg: float,
	curvature: float = 0.0,
	accel_px: float = 0.0,
	distance_px: float = 0.0,
	roll_rad: float = 0.0,
	has_roll: bool = false
) -> float:
	var s := clampf(strength, 0.0, 1.0)
	if s <= 0.005:
		return base_width

	var p := clampf(pressure, 0.0, 1.0)
	var eff_min := clampf(min_scale, 0.05, 0.95)
	var speed_t := clampf(speed_px / 1400.0, 0.0, 1.0)
	var mult := 1.0

	match mode:
		Mode.PRESSURE_LINEAR:
			if not use_pressure or not has_pressure:
				return base_width
			mult = lerpf(eff_min, 1.0, p)
		Mode.PRESSURE_SCURVE:
			if not use_pressure or not has_pressure:
				return base_width
			var sc := p * p * (3.0 - 2.0 * p)
			mult = lerpf(eff_min * 0.75, 1.25, sc)
		Mode.SPEED_TAPER:
			var taper := 1.0 - smoothstep(0.0, 1.0, speed_t)
			mult = lerpf(maxf(eff_min, 0.25), 1.15, taper)
		Mode.SPEED_SWELL:
			var swell := smoothstep(0.0, 1.0, speed_t)
			mult = lerpf(maxf(eff_min, 0.65), 1.75, swell)
		Mode.PRESSURE_SPEED:
			var p_mult := lerpf(eff_min, 1.2, p) if (use_pressure and has_pressure) else 1.0
			var fast_taper := lerpf(1.05, 0.45, smoothstep(0.15, 1.0, speed_t))
			mult = p_mult * fast_taper
		Mode.CALLIGRAPHY_NIB:
			var nib_rad := deg_to_rad(nib_angle_deg)
			var factor := absf(sin(stroke_angle - nib_rad))
			mult = lerpf(maxf(0.18, eff_min * 0.6), 1.65, factor)
		Mode.PEN_TILT_SHADE:
			var tilt_mag := clampf(tilt.length(), 0.0, 1.0)
			var p_base := lerpf(eff_min, 1.0, p) if (use_pressure and has_pressure) else 1.0
			mult = p_base * lerpf(1.0, 2.2, tilt_mag * tilt_mag)
		Mode.TILT_ROTATION_NIB:
			var tilt_len := tilt.length()
			var nib_rad := tilt.angle() if tilt_len > 0.08 else deg_to_rad(nib_angle_deg)
			var factor := absf(sin(stroke_angle - nib_rad))
			var tilt_boost := lerpf(1.0, 1.4, clampf(tilt_len, 0.0, 1.0))
			mult = lerpf(maxf(0.18, eff_min * 0.6), 1.65 * tilt_boost, factor)
		Mode.BARREL_ROLL_NIB:
			var rot := roll_rad if has_roll else (tilt.angle() if tilt.length() > 0.08 else 0.0)
			var nib_rad := deg_to_rad(nib_angle_deg) + rot
			var edge := absf(sin(stroke_angle - nib_rad))
			var p_s := lerpf(0.7, 1.25, p) if (use_pressure and has_pressure) else 1.0
			mult = lerpf(maxf(0.16, eff_min * 0.55), 1.75, edge) * p_s
		Mode.COPPERPLATE_FLEX:
			var down := clampf(sin(stroke_angle), 0.0, 1.0)
			var flex_p := pow(p, 1.15) if (use_pressure and has_pressure) else 0.72
			var down_w := lerpf(maxf(0.32, eff_min), 2.15, flex_p)
			var up_w := maxf(0.22, eff_min * 0.65)
			mult = lerpf(up_w, down_w, smoothstep(0.05, 0.75, down))
		Mode.CHINESE_BRUSH:
			var curv_t := clampf(curvature * 18.0, 0.0, 1.0)
			var slow_t := 1.0 - smoothstep(0.0, 1.0, speed_t)
			var accel_thin := 1.0 - 0.35 * clampf(accel_px / 6000.0, 0.0, 1.0)
			var p_w := lerpf(eff_min * 0.75, 1.55, p) if (use_pressure and has_pressure) else 1.0
			var entry := lerpf(0.65, 1.0, clampf(distance_px / 18.0, 0.0, 1.0))
			mult = p_w * lerpf(0.45, 1.35, slow_t * 0.7 + curv_t * 0.3) * accel_thin * entry
		Mode.CURVATURE_THIN:
			var curv_t := clampf(curvature * 22.0, 0.0, 1.0)
			var p_w := lerpf(eff_min, 1.1, p) if (use_pressure and has_pressure) else 1.0
			mult = p_w * lerpf(1.25, maxf(0.25, eff_min * 0.75), smoothstep(0.05, 0.9, curv_t))
		Mode.CURVATURE_FLARE:
			var curv_t := clampf(curvature * 20.0, 0.0, 1.0)
			var p_w := lerpf(eff_min, 1.1, p) if (use_pressure and has_pressure) else 1.0
			mult = p_w * lerpf(maxf(0.42, eff_min * 0.9), 1.85, smoothstep(0.05, 0.85, curv_t))
		Mode.ARCHITECT_NIB:
			var horiz := absf(cos(stroke_angle))
			var p_w := lerpf(0.8, 1.15, p) if (use_pressure and has_pressure) else 1.0
			mult = lerpf(maxf(0.22, eff_min * 0.65), 1.65, pow(horiz, 1.1)) * p_w
		Mode.COMIC_G_PEN:
			var snap_p := pow(p, 1.8) if (use_pressure and has_pressure) else (1.0 - 0.55 * speed_t)
			var flick := lerpf(1.08, 0.38, smoothstep(0.2, 1.0, speed_t))
			mult = lerpf(maxf(0.16, eff_min * 0.5), 1.95, snap_p) * flick
		Mode.FLAT_MARKER_3D:
			var tilt_len := clampf(tilt.length(), 0.0, 1.0)
			var nib_rad := (tilt.angle() + deg_to_rad(nib_angle_deg)) if tilt_len > 0.08 else deg_to_rad(nib_angle_deg)
			var edge := absf(sin(stroke_angle - nib_rad))
			var lean_boost := lerpf(0.85, 2.1, tilt_len)
			var p_w := lerpf(0.85, 1.15, p) if (use_pressure and has_pressure) else 1.0
			mult = lerpf(maxf(0.28, eff_min * 0.75), 1.45, edge) * lean_boost * p_w
		Mode.ACCELERATION_WHIP:
			var norm_a := clampf(accel_px / 5500.0, -1.0, 1.0)
			var p_w := lerpf(eff_min, 1.15, p) if (use_pressure and has_pressure) else 1.0
			mult = p_w * lerpf(1.55, maxf(0.28, eff_min * 0.7), (norm_a + 1.0) * 0.5)
		Mode.RIBBON_WAVE:
			var wave := 0.5 + 0.5 * sin(distance_px * 0.14)
			var p_w := lerpf(0.75, 1.2, p) if (use_pressure and has_pressure) else 1.0
			mult = lerpf(maxf(0.32, eff_min * 0.8), 1.6, wave) * p_w
		Mode.BALLPOINT:
			mult = (lerpf(0.84, 1.08, p) if (use_pressure and has_pressure) else 1.0) * lerpf(1.02, 0.93, speed_t)
		Mode.FOUNTAIN_REAL:
			var p_w := lerpf(maxf(0.4, eff_min), 1.28, p) if (use_pressure and has_pressure) else 1.0
			var edge := absf(sin(stroke_angle - deg_to_rad(nib_angle_deg)))
			mult = p_w * lerpf(0.76, 1.16, edge) * lerpf(1.12, 0.8, smoothstep(0.0, 1.0, speed_t))
		Mode.BRUSH_PEN:
			var p_w := lerpf(maxf(0.1, eff_min * 0.35), 2.35, pow(p, 1.55)) if (use_pressure and has_pressure) else lerpf(1.5, 0.5, speed_t)
			mult = p_w * lerpf(0.4, 1.0, smoothstep(0.0, 24.0, distance_px)) * lerpf(1.06, 0.82, speed_t)
		Mode.PENCIL:
			var p_w := lerpf(maxf(0.5, eff_min), 1.05, p) if (use_pressure and has_pressure) else 0.85
			mult = p_w * lerpf(1.0, 3.4, pow(clampf(tilt.length(), 0.0, 1.0), 1.6)) * (1.0 + 0.09 * _grain(distance_px * 1.3))
		Mode.ROUGH_INK:
			var p_w := lerpf(eff_min, 1.25, p) if (use_pressure and has_pressure) else 1.0
			mult = p_w * (1.0 + 0.26 * _grain(distance_px * 0.8))
		Mode.QUILL:
			var p_w := lerpf(0.65, 1.3, p) if (use_pressure and has_pressure) else 1.0
			var down := smoothstep(-0.25, 0.9, sin(stroke_angle))
			var edge := absf(sin(stroke_angle - deg_to_rad(nib_angle_deg)))
			mult = p_w * lerpf(maxf(0.24, eff_min * 0.7), 1.7, down * 0.65 + edge * 0.35) * (1.0 + 0.07 * _grain(distance_px))
		Mode.PRESSURE_INVERTED:
			if not use_pressure or not has_pressure:
				return base_width
			mult = lerpf(1.6, eff_min, p)
		Mode.GROWING:
			var p_w := lerpf(0.8, 1.15, p) if (use_pressure and has_pressure) else 1.0
			mult = p_w * lerpf(maxf(0.25, eff_min * 0.8), 2.2, 1.0 - exp(-distance_px / 320.0))
		Mode.PEARLS:
			var bead := absf(sin(distance_px * 0.11))
			var p_w := lerpf(0.75, 1.2, p) if (use_pressure and has_pressure) else 1.0
			mult = p_w * lerpf(0.16, 1.7, pow(bead, 0.65))
		Mode.THORNS:
			var p_w := lerpf(0.75, 1.2, p) if (use_pressure and has_pressure) else 1.0
			mult = p_w * lerpf(1.75, 0.4, fposmod(distance_px / 36.0, 1.0))
		Mode.BAMBOO:
			var x := (fposmod(distance_px / 64.0, 1.0) - 0.5) * 13.0
			var p_w := lerpf(0.75, 1.2, p) if (use_pressure and has_pressure) else 1.0
			mult = p_w * (0.85 + 0.85 * exp(-x * x))

	var blended := lerpf(1.0, mult, s)
	return clampf(base_width * blended, maxf(0.25, base_width * minf(eff_min * 0.4, 0.12)), base_width * 2.6)


## Start and end length (px at 100% zoom), how thin the tips get, and the shape of the slope.
static func _taper_spec(mode: int, total_px: float) -> Array:
	match mode:
		TaperMode.SUBTLE_TIPS:
			return [minf(total_px * 0.16, 26.0), minf(total_px * 0.20, 32.0), 0.35, 0.30, 1.0, 1.0]
		TaperMode.CALLIGRAPHY_FLICK:
			return [0.0, minf(total_px * 0.38, 72.0), 1.0, 0.10, 1.0, 1.35]
		TaperMode.SYMMETRIC_SPINDLE:
			return [minf(total_px * 0.34, 84.0), minf(total_px * 0.34, 84.0), 0.14, 0.14, 1.25, 1.25]
		TaperMode.FOUNTAIN_ENTRY:
			return [minf(total_px * 0.26, 48.0), 0.0, 0.20, 1.0, 1.0, 1.0]
		TaperMode.BRUSH_TEARDROP:
			return [minf(total_px * 0.12, 20.0), minf(total_px * 0.48, 105.0), 0.55, 0.08, 1.0, 1.35]
		TaperMode.NEEDLE:
			return [minf(total_px * 0.42, 130.0), minf(total_px * 0.42, 130.0), 0.04, 0.04, 1.7, 1.7]
		TaperMode.COMET:
			return [0.0, total_px, 1.0, 0.05, 1.0, 1.15]
		TaperMode.LEAF:
			return [total_px * 0.5, total_px * 0.5, 0.05, 0.05, 1.0, 1.0]
		TaperMode.INK_DOTS:
			return [minf(total_px * 0.25, 14.0), minf(total_px * 0.25, 14.0), 1.7, 1.7, 1.0, 1.0]
		TaperMode.HOURGLASS:
			return [total_px * 0.5, total_px * 0.5, 1.0, 1.0, 1.0, 1.0]
	return []


static func apply_stroke_taper(
	pts: PackedVector2Array,
	ws: PackedFloat32Array,
	mode: int,
	taper_strength: float,
	world_px_size: float = 1.0,
	length_scale: float = 1.0
) -> PackedFloat32Array:
	var n := pts.size()
	var s := clampf(taper_strength, 0.0, 1.0)
	if mode == TaperMode.NONE or s <= 0.01 or n < 4 or ws.size() != n:
		return ws

	var px := maxf(0.01, world_px_size)
	var cum := PackedFloat32Array()
	cum.resize(n)
	var total := 0.0
	for i in range(1, n):
		total += pts[i - 1].distance_to(pts[i]) / px
		cum[i] = total
	if total < 6.0:
		return ws
	var sp := _taper_spec(mode, total)
	if sp.is_empty():
		return ws
	var ls := clampf(length_scale, 0.2, 4.0)
	var whole := mode == TaperMode.COMET or mode == TaperMode.LEAF or mode == TaperMode.HOURGLASS
	var start_len: float = sp[0] if whole else minf(sp[0] * ls, total * (0.5 if sp[1] > 0.0 else 0.9))
	var end_len: float = sp[1] if whole else minf(sp[1] * ls, total * (0.5 if sp[0] > 0.0 else 0.9))
	var floor_s: float = sp[2]
	var floor_e: float = sp[3]
	var pow_s: float = sp[4]
	var pow_e: float = sp[5]
	# For shapes that span the stroke, the length setting moves where the slope happens.
	if whole:
		pow_s *= ls
		pow_e *= ls

	var out := PackedFloat32Array()
	out.resize(n)
	var min_abs_w := 0.22 * px
	for i in range(n):
		# cum is less exact than total, so the difference can end up just below zero, and a
		# root of that is not a number.
		var d_s := clampf(cum[i], 0.0, total)
		var d_e := total - d_s
		var env := 1.0
		if mode == TaperMode.HOURGLASS:
			env = lerpf(1.0, 0.22, pow(maxf(0.0, sin(PI * d_s / total)), pow_s))
		else:
			if start_len > 0.0001 and d_s < start_len:
				env *= lerpf(floor_s, 1.0, pow(sin(d_s / start_len * PI * 0.5), pow_s))
			if end_len > 0.0001 and d_e < end_len:
				env *= lerpf(floor_e, 1.0, pow(sin(d_e / end_len * PI * 0.5), pow_e))
		out[i] = maxf(min_abs_w, ws[i] * lerpf(1.0, env, s))
	return out


## The start taper while the stroke is still being drawn, when its length isn't known yet.
static func live_start_taper(mode: int, taper_strength: float, length_scale: float, dist_px: float) -> float:
	var sp := _taper_spec(mode, 400.0)
	if sp.is_empty() or mode == TaperMode.COMET or mode == TaperMode.LEAF or mode == TaperMode.HOURGLASS:
		return 1.0
	var l: float = sp[0] * clampf(length_scale, 0.2, 4.0)
	if l <= 0.0001 or dist_px >= l:
		return 1.0
	return lerpf(1.0, lerpf(sp[2], 1.0, pow(sin(dist_px / l * PI * 0.5), sp[4])), clampf(taper_strength, 0.0, 1.0))

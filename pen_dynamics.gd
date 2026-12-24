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
]

enum PressureCurve {
	BALANCED,
	LINEAR_RAW,
	SOFT_LIGHT,
	FIRM_HEAVY,
	S_CURVE_SNAP,
	STEP_INK,
}

const PRESSURE_CURVE_NAMES: Array[String] = [
	"Balanced (Standard)",
	"Linear (Raw Sensor)",
	"Soft / Light Touch",
	"Firm / Heavy Hand",
	"Contrast S-Curve",
	"Two-Tone Ink (Bold/Fine)",
]

const PRESSURE_CURVE_DESCS: Array[String] = [
	"Mild gamma boost (p^0.75) for natural everyday handwriting across most styluses.",
	"Direct unmodified hardware pressure values for calibrated linear control.",
	"Reaches wider strokes easily with minimal force; ideal for light-touch writers.",
	"Requires firmer pressure to swell wide, keeping fine hairlines steady and crisp.",
	"Holds light touches thin and firm touches bold with a crisp transition in the middle.",
	"Snaps smoothly between thin hairline and bold stroke tones around mid-pressure.",
]

enum TaperMode {
	NONE,
	SUBTLE_TIPS,
	CALLIGRAPHY_FLICK,
	SYMMETRIC_SPINDLE,
	FOUNTAIN_ENTRY,
	BRUSH_TEARDROP,
}

const TAPER_MODE_NAMES: Array[String] = [
	"None (Natural)",
	"Subtle Needle Tips",
	"Calligraphy Exit Flick",
	"Symmetric Spindle",
	"Fountain Entry Swell",
	"Brush Teardrop",
]

const TAPER_MODE_DESCS: Array[String] = [
	"Keeps exact start and end widths from your live stroke dynamics.",
	"Gently narrows both stroke entry and exit for clean, refined line endings.",
	"Preserves natural entry weight and feathers the exit smoothly into a sharp tail.",
	"Smoothly tapers both ends toward the middle for elegant flourish strokes.",
	"Quick tapered lead-in that swells smoothly into the full body of the stroke.",
	"Soft rounded brush entry that tapers long and gracefully into a fine point.",
]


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
		_:
			return pow(p, 0.75)


static func width_slope_for_mode(mode: int) -> float:
	match mode:
		Mode.CALLIGRAPHY_NIB, Mode.TILT_ROTATION_NIB, Mode.PEN_TILT_SHADE, \
		Mode.BARREL_ROLL_NIB, Mode.COPPERPLATE_FLEX, Mode.ARCHITECT_NIB, \
		Mode.COMIC_G_PEN, Mode.FLAT_MARKER_3D, Mode.RIBBON_WAVE:
			return 0.26
		Mode.CHINESE_BRUSH, Mode.CURVATURE_THIN, Mode.CURVATURE_FLARE, Mode.ACCELERATION_WHIP:
			return 0.16
		_:
			return 0.08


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

	var blended := lerpf(1.0, mult, s)
	return clampf(base_width * blended, maxf(0.25, base_width * eff_min * 0.4), base_width * 2.6)


static func apply_stroke_taper(
	pts: PackedVector2Array,
	ws: PackedFloat32Array,
	mode: int,
	taper_strength: float,
	world_px_size: float = 1.0
) -> PackedFloat32Array:
	var n := pts.size()
	var s := clampf(taper_strength, 0.0, 1.0)
	if mode == TaperMode.NONE or s <= 0.01 or n < 4 or ws.size() != n:
		return ws

	var px := maxf(0.01, world_px_size)
	var cum := PackedFloat32Array()
	cum.resize(n)
	cum[0] = 0.0
	var total_len := 0.0
	for i in range(1, n):
		total_len += pts[i - 1].distance_to(pts[i])
		cum[i] = total_len
	if total_len < 6.0 * px:
		return ws

	var start_len := 0.0
	var end_len := 0.0
	var start_floor := 0.25
	var end_floor := 0.25
	match mode:
		TaperMode.SUBTLE_TIPS:
			start_len = minf(total_len * 0.16, 26.0 * px)
			end_len = minf(total_len * 0.20, 32.0 * px)
			start_floor = 0.35
			end_floor = 0.30
		TaperMode.CALLIGRAPHY_FLICK:
			start_len = 0.0
			end_len = minf(total_len * 0.38, 72.0 * px)
			end_floor = 0.12
		TaperMode.SYMMETRIC_SPINDLE:
			start_len = minf(total_len * 0.34, 84.0 * px)
			end_len = minf(total_len * 0.34, 84.0 * px)
			start_floor = 0.14
			end_floor = 0.14
		TaperMode.FOUNTAIN_ENTRY:
			start_len = minf(total_len * 0.26, 48.0 * px)
			end_len = 0.0
			start_floor = 0.20
		TaperMode.BRUSH_TEARDROP:
			start_len = minf(total_len * 0.12, 20.0 * px)
			end_len = minf(total_len * 0.48, 105.0 * px)
			start_floor = 0.55
			end_floor = 0.10
		_:
			return ws

	var out := PackedFloat32Array()
	out.resize(n)
	var min_abs_w := 0.22 * px
	for i in range(n):
		var d_s := cum[i]
		var d_e := total_len - d_s
		var env := 1.0
		if start_len > 0.0001 and d_s < start_len:
			var t_s := clampf(d_s / start_len, 0.0, 1.0)
			var shape_s := sin(t_s * PI * 0.5)
			if mode == TaperMode.SYMMETRIC_SPINDLE:
				shape_s = pow(shape_s, 1.25)
			env = minf(env, lerpf(start_floor, 1.0, shape_s))
		if end_len > 0.0001 and d_e < end_len:
			var t_e := clampf(d_e / end_len, 0.0, 1.0)
			var shape_e := sin(t_e * PI * 0.5)
			if mode == TaperMode.CALLIGRAPHY_FLICK or mode == TaperMode.BRUSH_TEARDROP:
				shape_e = pow(shape_e, 1.35)
			env = minf(env, lerpf(end_floor, 1.0, shape_e))
		var mult := lerpf(1.0, env, s)
		out[i] = maxf(min_abs_w, ws[i] * mult)
	return out

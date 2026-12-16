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
]

const MODE_DESCS: Array[String] = [
	"Classic linear stylus pressure scaling.",
	"Firm mid-weight with delicate hairlines and bold peaks.",
	"Fast strokes taper thin; slow strokes pool richer ink.",
	"Slow strokes stay crisp; fast sweeps swell bolder.",
	"Stylus pressure controls body while fast flicks taper.",
	"Fixed chisel nib angled to stroke direction.",
	"Tilting the stylus sideways widens shading up to 2.2x.",
	"Stylus azimuth tilt dynamically rotates the chisel nib.",
]


static func get_description(mode: int) -> String:
	if mode >= 0 and mode < MODE_DESCS.size():
		return MODE_DESCS[mode]
	return ""


static func width_slope_for_mode(mode: int) -> float:
	if mode == Mode.CALLIGRAPHY_NIB or mode == Mode.TILT_ROTATION_NIB or mode == Mode.PEN_TILT_SHADE:
		return 0.22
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
	nib_angle_deg: float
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

	var blended := lerpf(1.0, mult, s)
	return clampf(base_width * blended, maxf(0.25, base_width * eff_min * 0.45), base_width * 2.5)

extends RefCounted
## Fine tuning. Every value here used to be fixed in the code; the advanced pages of the settings
## are built from ALL, so a value added there shows up by itself. Stored in the settings under
## "tuning", and only what differs from the usual value.

# Pen
static var pressure_from := 0.0
static var pressure_to := 1.0
static var pressure_smooth := 0.25
static var speed_full := 1400.0
static var tilt_gain := 1.0
static var point_dist := 0.8
static var curve_step := 1.2
static var shape_still := 8.0
static var shape_loose := 1.0
static var straighten := 1.8
# Touch
static var tap_ms := 360.0
static var tap_move := 26.0
static var hold_slop := 14.0
static var drag_start := 6.0
static var list_friction := 2.4
static var list_start := 9.0
# Moving around
static var glide_start := 85.0
static var glide_max := 14000.0
static var zoom_min := 0.05
static var zoom_max := 90.0
static var pinch_gain := 1.0
static var wheel_px := 60.0
static var key_px := 80.0
static var page_part := 0.85
# Tools
static var snap_deg := 15.0
static var nudge := 1.0
static var nudge_big := 10.0
static var undo_steps := 3000.0
static var image_max := 2048.0
static var trash_keep := 100.0
static var save_rest := 2.0
static var save_gap := 12.0
# Interface
static var ui_round := 1.0
static var ui_solid := 1.0
static var ui_shadow := 1.0
static var tip_delay := 0.5
static var quick_cell := 48.0
static var quick_cols := 6.0
static var dock_in := 46.0
static var dock_out := 96.0
# Engine
static var build_ms := 5.0
static var idle_after := 0.0

## key: [usual value, lowest, highest, step, name, unit, hint]
const ALL := {
	"pressure_from": [0.0, 0.0, 0.4, 0.01, "Ignore Below", "%", "Lighter touches count as no pressure"],
	"pressure_to": [1.0, 0.3, 1.0, 0.01, "Full Pressure At", "%", "Lower if you don't want to press hard"],
	"pressure_smooth": [0.25, 0.03, 1.0, 0.01, "Pressure Reaction", "%", "Low is calm, high follows every change"],
	"speed_full": [1400.0, 300.0, 4000.0, 50.0, "Full Speed At", " px/s", "For pens that react to speed"],
	"tilt_gain": [1.0, 0.0, 2.5, 0.05, "Tilt Strength", "x", "For pens that react to tilt"],
	"point_dist": [0.8, 0.3, 5.0, 0.1, "Smallest Movement", " px", "Higher ignores tiny movements of the pen"],
	"curve_step": [1.2, 0.5, 5.0, 0.1, "Point Spacing", " px", "Lower is finer, higher makes smaller notes"],
	"shape_still": [8.0, 2.0, 30.0, 1.0, "Allowed Shake", " px", "How still the pen has to be"],
	"shape_loose": [1.0, 0.3, 2.5, 0.05, "Line Tolerance", "x", "How crooked a stroke may be to become a line"],
	"straighten": [1.8, 0.0, 15.0, 0.1, "Level Lines Within", "°", "Nearly level or upright lines get straightened"],
	"tap_ms": [360.0, 150.0, 700.0, 10.0, "Longest Tap", " ms", "For taps with two or three fingers"],
	"tap_move": [26.0, 6.0, 60.0, 1.0, "Movement During a Tap", " px", ""],
	"hold_slop": [14.0, 4.0, 40.0, 1.0, "Movement While Holding", " px", ""],
	"drag_start": [6.0, 2.0, 24.0, 1.0, "Drag Starts After", " px", ""],
	"list_friction": [2.4, 0.8, 6.0, 0.1, "Window Scroll Friction", "x", "How quickly lists come to rest"],
	"list_start": [9.0, 3.0, 24.0, 1.0, "Window Scroll Starts After", " px", ""],
	"glide_start": [85.0, 0.0, 600.0, 5.0, "Glide From", " px/s", "Slower swipes stop at once"],
	"glide_max": [14000.0, 1000.0, 30000.0, 500.0, "Top Speed", " px/s", ""],
	"zoom_min": [0.05, 0.02, 1.0, 0.01, "Smallest Zoom", "%", ""],
	"zoom_max": [90.0, 2.0, 90.0, 1.0, "Largest Zoom", "%", ""],
	"pinch_gain": [1.0, 0.3, 2.5, 0.05, "Pinch Strength", "x", ""],
	"wheel_px": [60.0, 10.0, 300.0, 5.0, "Wheel Step", " px", ""],
	"key_px": [80.0, 10.0, 400.0, 10.0, "Arrow Key Step", " px", ""],
	"page_part": [0.85, 0.2, 1.0, 0.05, "Page Up / Down", "%", "Of the screen height"],
	"snap_deg": [15.0, 1.0, 45.0, 1.0, "Snap Angle", "°", "For lines and rotation with Shift"],
	"nudge": [1.0, 0.5, 20.0, 0.5, "Arrow Key Nudge", " px", "Moves the selection"],
	"nudge_big": [10.0, 2.0, 100.0, 1.0, "Nudge with Shift", " px", ""],
	"undo_steps": [3000.0, 50.0, 10000.0, 50.0, "Undo Steps", "", "Fewer use less memory"],
	"image_max": [2048.0, 512.0, 8192.0, 256.0, "Largest Imported Image", " px", "Bigger images get scaled down"],
	"trash_keep": [100.0, 0.0, 1000.0, 10.0, "Notes in the Trash", "", "The oldest ones go first"],
	"save_rest": [2.0, 0.5, 30.0, 0.5, "Save After a Pause Of", " s", ""],
	"save_gap": [12.0, 5.0, 180.0, 1.0, "Time Between Saves", " s", "At least"],
	"ui_round": [1.0, 0.0, 2.5, 0.05, "Corner Roundness", "x", ""],
	"ui_solid": [1.0, 0.4, 1.0, 0.02, "Window Opacity", "%", ""],
	"ui_shadow": [1.0, 0.0, 3.0, 0.1, "Shadows", "x", ""],
	"tip_delay": [0.5, 0.1, 2.0, 0.05, "Tooltip Delay", " s", ""],
	"quick_cell": [48.0, 36.0, 76.0, 2.0, "Quick Menu Size", " px", ""],
	"quick_cols": [6.0, 3.0, 9.0, 1.0, "Quick Menu Columns", "", ""],
	"dock_in": [46.0, 10.0, 140.0, 2.0, "Toolbar Docks Within", " px", ""],
	"dock_out": [96.0, 30.0, 260.0, 2.0, "Toolbar Comes Off After", " px", ""],
	"build_ms": [5.0, 1.0, 20.0, 0.5, "Work per Frame", " ms", "Higher shows notes sooner, lower stays smoother"],
	"idle_after": [0.0, 0.0, 60.0, 0.5, "Rest After", " s", "0 decides by itself"],
}


static func usual(key: String) -> float:
	return float(ALL[key][0])


static func now(key: String) -> float:
	return float((load("res://tuning.gd") as GDScript).get(key))


static func put(key: String, v: float) -> void:
	if ALL.has(key):
		(load("res://tuning.gd") as GDScript).set(key, clampf(v, ALL[key][1], ALL[key][2]))


## Takes over what is stored in the settings; everything else goes back to its usual value.
static func take(stored: Variant) -> void:
	for k: String in ALL:
		var v := usual(k)
		if stored is Dictionary and stored.has(k):
			v = float(stored[k])
			if not is_finite(v):
				v = usual(k)
		put(k, v)


static func text(key: String, v: float) -> String:
	var unit: String = ALL[key][5]
	if unit == "%":
		return "%d%%" % roundi(v * 100.0)
	var step := float(ALL[key][3])
	var num := str(roundi(v)) if step >= 1.0 else ("%.1f" % v if is_equal_approx(step, 0.1) or is_equal_approx(step, 0.5) else "%.2f" % v)
	return num + unit

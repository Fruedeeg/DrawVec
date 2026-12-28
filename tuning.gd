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
static var finger_pressure := 0.75
static var dot_size := 1.0
static var stray_ms := 0.0
static var cursor_alpha := 1.0
static var cursor_writing := 1.0
# Eraser
static var eraser_on_page := 0.0
static var eraser_press := 0.0
static var scribble_erase := 0.0
static var scribble_tight := 4.2
# Back to the tool before
static var back_eraser := 0.0
static var back_highlighter := 0.0
static var back_shape := 0.0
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
static var wheel_zooms := 0.0
static var right_pans := 0.0
static var zoom_lock := 0.0
static var zoom_catch := 0.0
static var new_zoom := 1.0
static var back_button := 1.0
static var zoom_secs := 1.6
# Tools
static var snap_deg := 15.0
static var nudge := 1.0
static var nudge_big := 10.0
static var lasso_inside := 0.0
static var move_snap := 0.0
static var shape_snap := 0.0
static var handle_size := 1.0
static var open_at := 0.0
static var sel_popup := 1.0
static var copy_shift := 24.0
static var ruler_h := 74.0
static var ruler_near := 24.0
static var note_name := 0.0
# Layers
static var layers_erase := 0.0
static var layers_select := 1.0
static var layers_follow := 0.0
static var layers_fade := 0.3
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
static var bars_alpha := 1.0
static var notice_scale := 1.0
static var notice_top := 0.0
static var buzz := 1.0
# Engine
static var build_ms := 5.0
static var idle_after := 0.0
static var dry_ms := 1500.0
static var rest_ms := 120.0
static var pdf_paint := 2.5

## key: [usual value, lowest, highest, step, name, unit, hint]. A unit of "on" is a switch, and with
## "pick" the choices follow at the end.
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
	"finger_pressure": [0.75, 0.05, 1.0, 0.05, "Pressure Without a Pen", "%", "For fingers and the mouse"],
	"dot_size": [1.0, 0.5, 3.0, 0.1, "Dot Size", "x", "For dots made with a single tap"],
	"stray_ms": [0.0, 0.0, 150.0, 5.0, "Ignore Taps Shorter Than", " ms", "Keeps out dots you didn't mean to make"],
	"cursor_alpha": [1.0, 0.1, 1.0, 0.05, "Cursor Opacity", "%", ""],
	"cursor_writing": [1.0, 0.0, 1.0, 1.0, "Show Cursor While Drawing", "on", ""],
	"eraser_on_page": [0.0, 0.0, 1.0, 1.0, "Size Stays the Same On", "pick", "On the page, zooming in makes the eraser larger too", ["Screen", "Page"]],
	"eraser_press": [0.0, 0.0, 1.0, 1.0, "Press Harder to Erase More", "on", "The eraser gets larger with pressure"],
	"scribble_erase": [0.0, 0.0, 1.0, 1.0, "Scribble to Erase", "on", "Scribble over ink with the pen and it goes away"],
	"scribble_tight": [4.2, 2.5, 9.0, 0.1, "Scribble Density", "x", "How tight a scribble has to be to erase"],
	"back_eraser": [0.0, 0.0, 1.0, 1.0, "After Erasing", "on", "Goes back to the tool you had before"],
	"back_highlighter": [0.0, 0.0, 1.0, 1.0, "After Highlighting", "on", "Goes back to the tool you had before"],
	"back_shape": [0.0, 0.0, 1.0, 1.0, "After Drawing a Shape", "on", "Goes back to the tool you had before"],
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
	"wheel_zooms": [0.0, 0.0, 1.0, 1.0, "Mouse Wheel", "pick", "Ctrl always does the other", ["Scrolls", "Zooms"]],
	"right_pans": [0.0, 0.0, 1.0, 1.0, "Right Mouse Button", "pick", "", ["Menu", "Moves Page"]],
	"zoom_lock": [0.0, 0.0, 1.0, 1.0, "Lock Zoom", "on", "Two fingers only move the page"],
	"zoom_catch": [0.0, 0.0, 0.2, 0.01, "Catch at 100%", "%", "Zooming stops at 100% when it gets this close"],
	"new_zoom": [1.0, 0.25, 4.0, 0.05, "Zoom of New Notes", "%", ""],
	"back_button": [1.0, 0.0, 1.0, 1.0, "\"Back to Content\" Button", "on", "Shows up when nothing is in view"],
	"zoom_secs": [1.6, 0.4, 6.0, 0.1, "Zoom Level Stays For", " s", ""],
	"snap_deg": [15.0, 1.0, 45.0, 1.0, "Snap Angle", "°", "For lines and rotation with Shift"],
	"nudge": [1.0, 0.5, 20.0, 0.5, "Arrow Key Nudge", " px", "Moves the selection"],
	"nudge_big": [10.0, 2.0, 100.0, 1.0, "Nudge with Shift", " px", ""],
	"lasso_inside": [0.0, 0.0, 1.0, 1.0, "Lasso Selects What It", "pick", "", ["Touches", "Surrounds"]],
	"move_snap": [0.0, 0.0, 1.0, 1.0, "Moving Snaps to Page Lines", "on", "While you drag a selection"],
	"shape_snap": [0.0, 0.0, 1.0, 1.0, "Shapes Snap to Page Lines", "on", "While you draw them"],
	"handle_size": [1.0, 0.6, 3.0, 0.1, "Handle Size", "x", ""],
	"open_at": [0.0, 0.0, 1.0, 1.0, "Open Notes", "pick", "", ["Where You Were", "At the Start"]],
	"sel_popup": [1.0, 0.0, 1.0, 1.0, "Show Popup at Selection", "on", ""],
	"copy_shift": [24.0, 0.0, 120.0, 2.0, "Copies Move Over By", " px", "So a copy doesn't cover the original"],
	"ruler_h": [74.0, 44.0, 160.0, 2.0, "Ruler Width", " px", ""],
	"ruler_near": [24.0, 6.0, 80.0, 1.0, "Pen Follows Edges Within", " px", ""],
	"note_name": [0.0, 0.0, 2.0, 1.0, "Name New Notes By", "pick", "", ["Number", "Date", "Date and Time"]],
	"layers_erase": [0.0, 0.0, 1.0, 1.0, "Eraser Works On", "pick", "", ["Active Layer", "All Layers"]],
	"layers_select": [1.0, 0.0, 1.0, 1.0, "Lasso Works On", "pick", "", ["Active Layer", "All Layers"]],
	"layers_follow": [0.0, 0.0, 1.0, 1.0, "Go to the Layer You Select From", "on", ""],
	"layers_fade": [0.3, 0.05, 0.9, 0.05, "Opacity of Faded Layers", "%", "For Fade Other Layers in the layers menu"],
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
	"bars_alpha": [1.0, 0.0, 1.0, 0.05, "Toolbars While Drawing", "%", "Lower fades them as long as the pen is down"],
	"notice_scale": [1.0, 0.3, 4.0, 0.1, "Messages Stay For", "x", ""],
	"notice_top": [0.0, 0.0, 1.0, 1.0, "Messages Appear At", "pick", "", ["Bottom", "Top"]],
	"buzz": [1.0, 0.3, 4.0, 0.1, "Vibration Strength", "x", ""],
	"build_ms": [5.0, 1.0, 20.0, 0.5, "Work per Frame", " ms", "Higher shows notes sooner, lower stays smoother"],
	"idle_after": [0.0, 0.0, 60.0, 0.5, "Rest After", " s", "0 decides by itself"],
	"dry_ms": [1500.0, 200.0, 8000.0, 100.0, "Drying Time", " ms", "How long watercolor takes to settle"],
	"rest_ms": [120.0, 40.0, 1000.0, 10.0, "Tidy Up After", " ms", "How long the pen rests before the page gets put in order"],
	"pdf_paint": [2.5, 1.0, 6.0, 0.5, "Paint Sharpness in PDFs", "x", "Higher makes larger files"],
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
	if unit == "on":
		return "On" if v > 0.5 else "Off"
	if unit == "pick":
		return ALL[key][7][clampi(roundi(v), 0, ALL[key][7].size() - 1)]
	if unit == "%":
		return "%d%%" % roundi(v * 100.0)
	var step := float(ALL[key][3])
	var num := str(roundi(v)) if step >= 1.0 else ("%.1f" % v if is_equal_approx(step, 0.1) or is_equal_approx(step, 0.5) else "%.2f" % v)
	return num + unit

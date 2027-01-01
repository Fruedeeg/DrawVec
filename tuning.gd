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
static var md_paste := 1.0
static var version_keep := 60.0
static var version_min := 10.0
static var hl_text := 1.0
static var lasso_text := 1.0
static var ask_delete := 1.0
static var snap_on := 1.0
static var snap_things := 1.0
static var snap_pages := 1.0
static var snap_turn := 1.0
static var snap_px := 10.0
static var line_bend := 0.05
static var tap_shapes := 1.0
static var tap_images := 1.0
static var tap_marks := 1.0
static var tap_texts := 0.0
static var tap_strokes := 0.0
static var hold_list := 1.0
static var pdf_links := 1.0
static var link_boxes := 1.0
static var ready_pages := 1.0
static var sys_files := 1.0
static var timer_shown := 1.0
static var timer_size := 1.0
static var load_mark := 1.0
static var ui_row_gap := 6.0
static var toggle_h := 0.0
static var slider_signs := 0.0
static var nb_start := 0.0
static var nb_size := 1.0
static var nb_shape := 0.0
static var nb_info := 2.0
static var nb_lines := 1.0
static var nb_folders := 1.0
static var nb_inside := 0.0
static var nb_recent := 40.0
static var nb_pins := 1.0
static var nb_side := 1.0
static var nb_group := 1.0
static var nb_months := 1.0
static var share_paper := 0.0
static var share_light := 1.0
static var share_scale := 3.0
static var snap_more := 1.0
static var snap_room := 0.25
static var pn_place := 1.0
static var pn_edge := 0.0
static var pn_size := 1.0
static var pn_grow := 0.0
static var md_type := 1.0
static var math_wysiwyg := 1.0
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
static var ui_round_win := 1.0
static var ui_round_bar := 1.0
static var ui_round_btn := 1.0
static var ui_round_tab := 1.0
static var ui_solid := 1.0
static var ui_solid_bar := 1.0
static var ui_solid_btn := 1.0
static var ui_solid_menu := 1.0
static var ui_card := 1.0
static var ui_border := 0.0
static var ui_border_btn := 0.0
static var ui_border_ink := 1.0
static var ui_lines := 1.0
static var ui_shadow := 1.0
static var ui_shadow_ink := 1.0
static var ui_btn := 0.0
static var ui_ch_fill := 0.0             # how selected buttons look: each 0 is off
static var ui_ch_tint := 0.0
static var ui_ch_rim := 0.0
static var ui_ch_line := 0.0
static var ui_ch_ink := 1.0
static var ui_choice_ink := 1.0
static var ui_press := 1.0
static var ui_pad := 1.0
static var ui_gap := 1.0
static var ui_text := 1.0
static var ui_bold := 0.0
static var ui_track := 0.0
static var ui_icon := 1.0
static var ui_icon_line := 1.0
static var ui_tab := 0.0
static var ui_tab_h := 0.0
static var ui_tab_gap := 8.0
static var ui_tab_top := 0.0
static var ui_tab_room := 0.0
static var ui_tab_text := 15.0
static var ui_tint := 0.0
static var ui_sat := 1.0
static var ui_light := 0.0
static var ui_contrast := 0.0
static var ui_pattern := 1.0
static var row_height := 0.0
static var sl_thick := 6.0
static var sl_knob := 1.0
static var sl_knob_look := 0.0
static var sb_width := 6.0
static var sb_ink := 1.0
static var toggle_look := 0.0
static var toggle_side := 0.0
static var toggle_back := 1.0
static var toggle_sat := 1.0
static var toggle_flush := 1.0
static var field_h := 0.0
static var field_text := 1.0
static var field_back := 1.0
static var field_sat := 1.0
static var field_num := 0.0
static var toggle_size := 1.0
## Goes up with every change, for things that are worked out from these values.
static var version := 0
static var tip_delay := 0.5
static var quick_cell := 48.0
# Sliders and numbers
static var slider_field := 0.0
static var slider_arrows := 1.0
static var slider_bar := 1.0
static var slider_type := 1.0
static var slider_jump := 0.0
static var slider_reset := 1.0
static var slider_hide := 1.0
static var step_size := 0.0
static var step_percent := 0.0
static var step_angle := 0.0
static var num_pad := 1.0
static var wide_editor := 1.0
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
	"pn_place": [1.0, 0.0, 6.0, 1.0, "Position", "pick", "", ["Off", "Bottom Right", "Bottom", "Bottom Left", "Top Right", "Top", "Top Left"]],
	"pn_edge": [0.0, 0.0, 1.0, 1.0, "Place It", "pick", "Only matters for pages with margins", ["On the Page", "In the Margin"]],
	"pn_size": [1.0, 0.5, 6.0, 0.05, "Size", "%", ""],
	"pn_grow": [0.0, 0.0, 1.0, 1.0, "Grow with the Page", "on", "Zooming in makes the number larger too"],
	"hl_text": [1.0, 0.0, 1.0, 1.0, "Highlighter Follows Text in PDFs", "on", "A mark along a line of text becomes straight and as tall as the letters"],
	"lasso_text": [1.0, 0.0, 1.0, 1.0, "Lasso Selects Text in PDFs", "on", "Circle text to select it. Tap a highlight to select it, tap twice for a word, three times for a line"],
	"pdf_links": [1.0, 0.0, 1.0, 1.0, "Links Can Be Tapped", "on", "With a finger, or with the lasso and Select Text. On a computer also with Ctrl and a click"],
	"ready_pages": [1.0, 0.0, 1.0, 1.0, "Keep Dark Pages Ready", "on", "Smoother and easier on the battery, but needs some memory"],
	"link_boxes": [1.0, 0.0, 1.0, 1.0, "Boxes Around Links", "on", "In PDFs that have them"],
	"version_keep": [60.0, 0.0, 300.0, 10.0, "Older Versions per Note", "", "0 keeps none. The oldest go first"],
	"share_paper": [0.0, 0.0, 1.0, 1.0, "Selection with Paper", "on", "Otherwise the picture is transparent. The share box always takes the paper along"],
	"share_light": [1.0, 0.0, 1.0, 1.0, "Always on Light Paper", "on", ""],
	"share_scale": [3.0, 1.0, 6.0, 0.5, "Sharpness", "", "Higher makes bigger pictures"],
	"snap_on": [1.0, 0.0, 1.0, 1.0, "Snapping", "on", "While you draw shapes, move and resize. Hold Ctrl to do without it for a moment"],
	"snap_things": [1.0, 0.0, 1.0, 1.0, "To Shapes, Pictures and Text", "on", "Corners, ends, middles and edges"],
	"snap_pages": [1.0, 0.0, 1.0, 1.0, "To Page Edges", "on", "And to the middle of the page"],
	"snap_turn": [1.0, 0.0, 1.0, 1.0, "Turning Catches at 45°", "on", ""],
	"snap_px": [10.0, 3.0, 30.0, 1.0, "Snapping Distance", "px", "How close something has to be"],
	"line_bend": [0.05, 0.01, 0.2, 0.005, "Bend That Is Still a Line", "", "When you hold at the end of a stroke. Low keeps slight curves as curves"],
	"tap_shapes": [1.0, 0.0, 1.0, 1.0, "Shapes", "on", ""],
	"tap_images": [1.0, 0.0, 1.0, 1.0, "Pictures", "on", "Unless they are locked"],
	"tap_marks": [1.0, 0.0, 1.0, 1.0, "Highlights in PDFs", "on", ""],
	"tap_texts": [0.0, 0.0, 1.0, 1.0, "Text Boxes", "on", ""],
	"tap_strokes": [0.0, 0.0, 1.0, 1.0, "Handwriting", "on", ""],
	"hold_list": [1.0, 0.0, 1.0, 1.0, "Menu as a List", "on", "Off shows a row of buttons"],
	"ask_delete": [1.0, 0.0, 1.0, 1.0, "Ask Before Deleting Notes and Folders", "on", "The button wants a second tap"],
	"snap_more": [1.0, 0.0, 1.0, 1.0, "Keep Some Room Around Snapshots", "on", "The snapshot shows exactly what you selected, but cropping it can bring back a bit more"],
	"snap_room": [0.25, 0.05, 1.0, 0.05, "Room on Each Side", "", "Compared to the size of the snapshot. Only what was on the screen can be kept"],
	"version_min": [10.0, 1.0, 60.0, 1.0, "Keep One Every", " min", "While you work on a note"],
	"md_paste": [1.0, 0.0, 1.0, 1.0, "When Pasting", "on", "Pasted Markdown and LaTeX show up as they are meant to look. Ctrl+Shift+V pastes the plain text"],
	"md_type": [1.0, 0.0, 1.0, 1.0, "While Typing", "on", "**bold**, # headline, - list, $x^2$ and so on. Backspace right after brings back what you typed"],
	"math_wysiwyg": [1.0, 0.0, 1.0, 1.0, "Edit Formulas", "pick", "In Place: tap into a formula and type. LaTeX: tap it twice to edit its code", ["As LaTeX", "In Place"]],
	"move_snap": [0.0, 0.0, 1.0, 1.0, "To the Grid While Moving", "on", "The upper left corner stays on the lines of the page"],
	"shape_snap": [0.0, 0.0, 1.0, 1.0, "To the Grid While Drawing", "on", "For shapes, not for writing"],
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
	"ui_round": [1.0, 0.0, 3.0, 0.05, "Everything", "x", "The others below work on top of this"],
	"ui_round_win": [1.0, 0.0, 3.0, 0.05, "Windows and Menus", "x", ""],
	"ui_round_bar": [1.0, 0.0, 3.0, 0.05, "Toolbars", "x", ""],
	"ui_round_btn": [1.0, 0.0, 3.0, 0.05, "Buttons and Fields", "x", ""],
	"ui_round_tab": [1.0, 0.0, 3.0, 0.05, "Tabs", "x", ""],
	"ui_solid": [1.0, 0.2, 1.0, 0.02, "Windows", "%", "Lower lets the page shine through"],
	"ui_solid_menu": [1.0, 0.2, 1.0, 0.02, "Menus", "%", ""],
	"ui_solid_bar": [1.0, 0.1, 1.0, 0.02, "Toolbars", "%", ""],
	"ui_solid_btn": [1.0, 0.0, 1.0, 0.02, "Buttons", "%", "0% leaves only the icon or text"],
	"ui_card": [1.0, 0.0, 3.0, 0.1, "Groups in Windows", "x", "How much groups of settings stand out"],
	"ui_border": [0.0, 0.0, 4.0, 1.0, "Windows and Bars", "pick", "", ["As in the Theme", "None", "Thin", "Medium", "Thick"]],
	"ui_border_btn": [0.0, 0.0, 4.0, 1.0, "Buttons and Fields", "pick", "", ["As in the Theme", "None", "Thin", "Medium", "Thick"]],
	"ui_border_ink": [1.0, 0.0, 3.0, 0.1, "Strength", "x", "How dark or bright outlines are"],
	"ui_lines": [1.0, 0.0, 3.0, 0.1, "Dividing Lines", "x", "Between groups of buttons"],
	"ui_shadow": [1.0, 0.0, 4.0, 0.1, "Size", "x", ""],
	"ui_shadow_ink": [1.0, 0.0, 3.0, 0.1, "Darkness", "x", ""],
	"ui_btn": [0.0, 0.0, 6.0, 1.0, "Shape", "pick", "", ["As in the Theme", "Flat", "Outlined", "Pill", "Soft Edge", "Raised", "Pop"]],
	"ui_choice_ink": [1.0, 0.2, 2.0, 0.05, "Strength", "x", "How much of the accent color selected buttons get"],
	"ui_ch_fill": [0.0, 0.0, 1.0, 0.05, "Fill", "%", ""],
	"ui_ch_tint": [0.0, 0.0, 0.6, 0.02, "Tint", "%", ""],
	"ui_ch_rim": [0.0, 0.0, 6.0, 1.0, "Outline", " px", ""],
	"ui_ch_line": [0.0, 0.0, 8.0, 1.0, "Underline", " px", ""],
	"ui_ch_ink": [1.0, 0.1, 1.0, 0.05, "Strength of the Lines", "%", "For outline and underline"],
	"ui_press": [1.0, 0.0, 4.0, 0.1, "Give When Pressed", "x", "How much buttons shrink under the finger"],
	"ui_pad": [1.0, 0.4, 2.0, 0.05, "Space in Buttons", "x", ""],
	"ui_gap": [1.0, 0.4, 2.0, 0.05, "Space Between Things", "x", ""],
	"row_height": [0.0, 0.0, 56.0, 1.0, "Height of Rows", " px", ""],
	"ui_text": [1.0, 0.75, 1.5, 0.05, "Text Size", "%", "Interface Size under Appearance makes everything larger"],
	"ui_bold": [0.0, -0.5, 1.0, 0.05, "Weight", "", "Thinner to the left, bolder to the right"],
	"ui_track": [0.0, -1.0, 4.0, 0.25, "Letter Spacing", " px", ""],
	"ui_icon": [1.0, 0.7, 1.5, 0.05, "Icon Size", "%", ""],
	"ui_icon_line": [1.0, 0.5, 1.8, 0.05, "Icon Line Thickness", "x", ""],
	"ui_tab": [0.0, 0.0, 5.0, 1.0, "Shape", "pick", "", ["As in the Theme", "Boxes", "Folders", "Underline", "Corner Marks", "Pills"]],
	"ui_tab_h": [0.0, -5.0, 14.0, 1.0, "Extra Height", " px", ""],
	"ui_tab_top": [0.0, 0.0, 20.0, 1.0, "Space Above", " px", ""],
	"ui_tab_room": [0.0, -4.0, 20.0, 1.0, "Space Below", " px", "Room for the outline and shadow under the tabs"],
	"ui_tab_gap": [8.0, 0.0, 24.0, 1.0, "Space Between Tabs", " px", ""],
	"ui_tab_text": [15.0, 10.0, 22.0, 1.0, "Text Size", " px", ""],
	"ui_tint": [0.0, 0.0, 0.5, 0.02, "Accent Tint", "%", "Mixes the accent color into windows and bars"],
	"ui_sat": [1.0, 0.0, 2.0, 0.05, "Saturation", "x", "Of windows, bars and buttons"],
	"ui_light": [0.0, -0.3, 0.3, 0.02, "Brightness", "%", ""],
	"ui_contrast": [0.0, 0.0, 1.0, 0.05, "Contrast", "%", "Clearer text, outlines and selections"],
	"ui_pattern": [1.0, 0.0, 3.0, 0.1, "Theme Patterns", "x", "On bars and windows, in themes that have one"],
	"sl_thick": [6.0, 2.0, 18.0, 1.0, "Line Thickness", " px", ""],
	"sl_knob": [1.0, 0.6, 2.0, 0.05, "Knob Size", "x", ""],
	"sl_knob_look": [0.0, 0.0, 5.0, 1.0, "Knob", "pick", "", ["As in the Theme", "Ring", "Dot", "Square", "Bar", "None"]],
	"sb_width": [6.0, 2.0, 16.0, 1.0, "Scroll Bar Width", " px", ""],
	"sb_ink": [1.0, 0.0, 3.0, 0.1, "Scroll Bar Strength", "x", ""],
	"toggle_look": [0.0, 0.0, 6.0, 1.0, "Look", "pick", "", ["Switch", "Slim", "Check Box", "Filled Row", "On / Off", "Lamp", "Plain"]],
	"toggle_side": [0.0, 0.0, 2.0, 1.0, "Position", "pick", "", ["Right", "Left", "After the Text"]],
	"toggle_back": [1.0, 0.0, 3.0, 0.1, "Shade Behind the Row", "%", "In the color of the theme. 0 leaves it out"],
	"toggle_flush": [1.0, 0.0, 1.0, 1.0, "Shade Ends with the Fields", "on", "Otherwise it reaches a little further out on both sides"],
	"toggle_sat": [1.0, 0.0, 3.0, 0.1, "Saturation of the Shade", "%", ""],
	"field_h": [0.0, 0.0, 64.0, 1.0, "Field Height", " px", ""],
	"field_text": [1.0, 0.7, 1.6, 0.05, "Text in Fields", "%", "100% is the same size as everywhere else"],
	"field_back": [1.0, 0.0, 3.0, 0.1, "Shade of Fields", "%", "In the color of the theme. 0 leaves it out"],
	"field_sat": [1.0, 0.0, 3.0, 0.1, "Saturation of the Shade", "%", ""],
	"field_num": [0.0, 0.0, 3.0, 1.0, "Number", "pick", "Sets the number of a field apart", ["Plain", "Tinted", "Outlined", "Both"]],
	"toggle_size": [1.0, 0.7, 1.6, 0.05, "Size", "x", ""],
	"tip_delay": [0.5, 0.1, 2.0, 0.05, "Tooltip Delay", " s", ""],
	"slider_field": [0.0, 0.0, 1.0, 1.0, "Sliders as Fields, like in Blender", "on", "Drag anywhere on a field to change its value"],
	"slider_arrows": [1.0, 0.0, 3.0, 1.0, "Arrows for Single Steps", "pick", "", ["None", "In the Field", "Buttons on Both Sides", "Buttons on the Right"]],
	"slider_signs": [0.0, 0.0, 1.0, 1.0, "Arrows Look Like", "pick", "", ["< >", "- +"]],
	"toggle_h": [0.0, 0.0, 64.0, 1.0, "Height", " px", "Auto is as high as a field"],
	"ui_row_gap": [6.0, 0.0, 20.0, 1.0, "Space Between Buttons in a Row", " px", ""],
	"sys_files": [1.0, 0.0, 1.0, 1.0, "File Windows of the System", "on", "Off, opening and saving uses the built-in ones"],
	"timer_shown": [1.0, 0.0, 2.0, 1.0, "Time on the Page", "pick", "Drag it to where you want it", ["Never", "While It Runs", "Always"]],
	"timer_size": [1.0, 0.7, 2.5, 0.05, "Size on the Page", "%", ""],
	"load_mark": [1.0, 0.0, 3.0, 1.0, "While Pages Load", "pick", "", ["Nothing", "Small Ring", "Line at the Bottom", "Ring With Text"]],
	"nb_start": [0.0, 0.0, 3.0, 1.0, "Opens With", "pick", "", ["Where You Left It", "Folder of the Note", "All Notes", "Recent"]],
	"nb_size": [1.0, 0.6, 2.0, 0.05, "Size of Previews", "%", ""],
	"nb_shape": [0.0, 0.0, 2.0, 1.0, "Shape of Previews", "pick", "", ["Page", "Square", "Wide"]],
	"nb_info": [2.0, 0.0, 2.0, 1.0, "Below a Name", "pick", "The folder is only shown where notes of several folders are listed", ["Nothing", "Date", "Date and Folder"]],
	"nb_lines": [1.0, 1.0, 3.0, 1.0, "Lines for Long Names", "", ""],
	"nb_folders": [1.0, 0.0, 1.0, 1.0, "Folders Above the Notes", "on", "Off, they are only in the sidebar"],
	"nb_inside": [0.0, 0.0, 1.0, 1.0, "Show Notes of the Folders Inside", "on", ""],
	"nb_recent": [40.0, 5.0, 200.0, 5.0, "Notes in Recent", "", ""],
	"nb_pins": [1.0, 0.0, 1.0, 1.0, "Pinned Notes First", "on", ""],
	"nb_side": [1.0, 0.0, 1.0, 1.0, "All, Recent and Pinned in the Sidebar", "on", ""],
	"nb_group": [1.0, 0.0, 1.0, 1.0, "Offer to Sort Into Folders", "on", "After an import, when names look like a row, such as Series 1, Series 2"],
	"nb_months": [1.0, 0.0, 1.0, 1.0, "Headings by Date", "on", "Today, This Week, This Month... when sorted by date"],
	"slider_bar": [1.0, 0.0, 1.0, 1.0, "Fill Shows the Value", "on", ""],
	"slider_type": [1.0, 0.0, 1.0, 1.0, "Tap to Type a Number", "on", ""],
	"slider_hide": [1.0, 0.0, 1.0, 1.0, "Hide the Pointer While Dragging", "on", "It comes back on the field afterwards"],
	"slider_reset": [1.0, 0.0, 1.0, 1.0, "Reset Arrow", "pick", "Appears on a slider once its value was changed, and brings back the one before", ["Only in Settings", "On All Sliders"]],
	"slider_jump": [0.0, 0.0, 1.0, 1.0, "Press on a Field", "pick", "Sets the value to where you press. Only a tap on the number itself opens it for typing", ["Types a Number", "Sets the Value"]],
	"step_size": [0.0, 0.0, 8.0, 1.0, "Size", "pick", "Steps of size sliders and their buttons", ["Auto", "0.01", "0.05", "0.1", "0.25", "0.5", "1", "2", "5"]],
	"step_percent": [0.0, 0.0, 6.0, 1.0, "Percent", "pick", "Opacity, smoothing and everything else in percent", ["Auto", "0.1%", "0.5%", "1%", "2%", "5%", "10%"]],
	"step_angle": [0.0, 0.0, 6.0, 1.0, "Angle", "pick", "", ["Auto", "0.1°", "0.5°", "1°", "5°", "15°", "45°"]],
	"num_pad": [1.0, 0.0, 2.0, 1.0, "Number Pad", "pick", "Opens next to the number instead of the system keyboard", ["Off", "On Touch Screens", "Always"]],
	"wide_editor": [1.0, 0.0, 1.0, 1.0, "Pen Settings in Columns", "on", "Puts curves beside the settings when the window is wide enough"],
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
		version += 1


## Takes over what is stored in the settings; everything else goes back to its usual value.
static func take(stored: Variant) -> void:
	for k: String in ALL:
		var v := usual(k)
		if stored is Dictionary and stored.has(k):
			v = float(stored[k])
			if not is_finite(v):
				v = usual(k)
		put(k, v)


## Settings from older versions, in today's terms.
static func upgrade(stored: Variant) -> Dictionary:
	if not stored is Dictionary:
		return {}
	var d: Dictionary = stored
	if not d.has("ui_choice"):
		return d
	d = d.duplicate()
	var n := roundi(float(d["ui_choice"]))
	d.erase("ui_choice")
	if n > 0 and n < 5:
		var m := clampf(float(d.get("ui_choice_ink", 1.0)), 0.2, 2.0)
		d.erase("ui_choice_ink")
		d[["ui_ch_fill", "ui_ch_tint", "ui_ch_rim", "ui_ch_line"][n - 1]] = [minf(1.0, snappedf(0.72 * m, 0.01)), snappedf(0.22 * m, 0.01), clampf(roundf(2.0 * m), 1.0, 4.0), clampf(roundf(3.0 * m), 1.0, 5.0)][n - 1]
	return d


## Rows of buttons all get the same space, wherever they are, see _find_row in note_workspace.gd.
static func btn_row(h: Control) -> void:
	h.set_meta("btn_row", true)
	var gap := roundi(ui_row_gap)
	# Switches show their shade a little beyond themselves, or no shade at all. What counts is what one sees.
	for ch in h.get_children():
		if ch.has_method("beyond"):
			gap = maxi(gap, roundi(ui_row_gap) + int(ch.beyond()))
	for k: String in (["separation"] if h is BoxContainer else (["h_separation"] if h is GridContainer else ["h_separation", "v_separation"])):
		if not h.has_theme_constant_override(k) or h.get_theme_constant(k) != gap:
			h.add_theme_constant_override(k, gap)


## The height set for rows or fields. Below what makes sense it is left to the app.
static func height(v: float) -> float:
	return v if v >= 16.0 else 0.0


static func text(key: String, v: float) -> String:
	if key in ["row_height", "field_h", "toggle_h"] and height(v) == 0.0:
		return "Auto"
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

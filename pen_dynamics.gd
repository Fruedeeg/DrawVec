class_name PenDynamics
extends RefCounted

const Tuning := preload("res://tuning.gd")
const Brush := preload("res://ink_brush.gd")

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
	OWN_MIX,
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
	"Own Mix",
]

const MODE_DESCS: Array[String] = [
	"Press harder for a wider line.",
	"Fine when light, bold when firm.",
	"Thinner when fast, wider when slow.",
	"Wider when fast.",
	"Pressure sets the width, flicks thin out.",
	"A flat nib. The width depends on the direction.",
	"Tilt for wide shading.",
	"A flat nib that turns with your hand.",
	"A flat nib that turns when you roll Pencil Pro.",
	"Thin up, bold down.",
	"Rich when slow, very thin when fast.",
	"Thinner in tight curves, for small writing.",
	"Wider in curves, thin on straights.",
	"Thin verticals, bold horizontals.",
	"Strong contrast, for comics and inking.",
	"Thin upright, wide when tilted.",
	"Thins as you speed up, swells as you slow down.",
	"An even wave, for borders and underlines.",
	"Nearly even, for fast writing.",
	"A bit of pressure, angle and speed.",
	"From hairline to very wide.",
	"Fine grain. Tilt to shade.",
	"Uneven edges, like on rough paper.",
	"Thin up, bold down, a little scratchy.",
	"Press lighter for a wider line.",
	"Gets wider along the stroke.",
	"A string of beads, for frames.",
	"A thorny stem.",
	"An even line with small knots.",
	"You decide what changes the width.",
]

## How the modes are grouped where they are picked.
const MODE_GROUPS := [
	["Your Own", [29]],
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
	"Ballpoint", "Fountain", "Brush Pen", "Pencil", "Rough Ink", "Quill", "Inverted", "Growing", "Pearls", "Thorns", "Bamboo", "Own Mix",
]
const CURVE_SHORT: Array[String] = ["Balanced", "Linear", "Soft", "Firm", "Contrast", "Two-Tone", "Late", "Early", "Three Steps", "Custom"]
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
	CUSTOM,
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
	"Custom",
]

const PRESSURE_CURVE_DESCS: Array[String] = [
	"Good for everyday writing.",
	"Exactly what the pen reports.",
	"Wide with little pressure.",
	"Stays thin until you press firmly.",
	"Thin or bold, with a quick change between.",
	"Two widths: thin and bold.",
	"Only widens when you press hard.",
	"Full width at half pressure.",
	"Three widths: fine, medium, bold.",
	"Drag the points to shape your own.",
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
	"Ends as drawn.",
	"Slightly pointed ends.",
	"Only the end is pointed.",
	"Wide in the middle, pointed ends.",
	"Only the start is pointed.",
	"Round start, long fine tail.",
	"Long, sharp points.",
	"Thins out along the stroke.",
	"Widest in the middle.",
	"Slightly thicker ends.",
	"Thin in the middle.",
]


## What the color of a stroke may follow.
enum Ink { SOLID, PRESSURE, SPEED, ALONG, RIPPLE, RAINBOW, DIRECTION, TILT, MARBLED }

const INK_NAMES: Array[String] = ["Solid", "Pressure", "Speed", "Fade", "Ripple", "Rainbow", "Direction", "Tilt", "Marbled"]
const INK_DESCS: Array[String] = [
	"One color.",
	"Light pressure shows the second color.",
	"Fast strokes show the second color.",
	"Fades to the second color.",
	"Alternates between both colors.",
	"All colors, starting with the pen color.",
	"The color changes with direction.",
	"Tilt to show the second color.",
	"Both colors mixed, like marble.",
]

## Ready-made pens, each with a job of its own. Anything not named here goes back to its default.
## Where a ready-made pen says nothing, it means these.
const STYLE_RESET := {"width_dynamics_mode": 0, "width_dynamics_strength": 1.0, "stroke_taper_mode": 0, "stroke_taper_strength": 0.7, "pressure_curve_mode": 0, "ink_effect": 0, "ink_strength": 1.0, "ink_length": 300.0, "ink_color2": "light", "line_dashed": false, "pen_fill_enabled": false}

const STYLE_CATS := ["Writing", "Pencils", "Charcoal", "Ink", "Paint", "Watercolor", "Mixing", "Markers", "Spray", "Sketching", "Lines", "Nature", "Texture", "Glow", "Colorful", "Patterns", "Shapes"]
const STYLES := [
	{"name": "Fineliner", "cat": "Writing", "brush_size": 1.6, "width_dynamics_mode": 18, "width_dynamics_strength": 0.3, "tip": "Thin and even, for notes"},
	{"name": "Ballpoint", "cat": "Writing", "brush_size": 2.0, "width_dynamics_mode": 18, "tip": "For fast writing"},
	{"name": "Gel Pen", "cat": "Writing", "brush_size": 2.6, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "tip": "Always the same width"},
	{"name": "Fountain", "cat": "Writing", "brush_size": 3.0, "width_dynamics_mode": 19, "stroke_taper_mode": 1, "stroke_taper_strength": 0.6, "tip": "For handwriting"},
	{"name": "Small Notes", "cat": "Writing", "brush_size": 1.3, "width_dynamics_mode": 11, "width_dynamics_strength": 0.7, "tip": "Keeps small letters readable"},
	{"name": "Felt Tip", "cat": "Writing", "brush_size": 4.0, "width_dynamics_mode": 1, "width_dynamics_strength": 0.35, "stroke_taper_mode": 1, "stroke_taper_strength": 0.4, "tip": "For headings"},
	{"name": "Marker", "cat": "Markers", "brush_size": 8.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.55, "nib_angle_deg": 45.0, "tip": "A chisel tip, for titles and boards"},
	{"name": "Steady Line", "cat": "Lines", "brush_size": 2.2, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "smoothing": 0.9, "tip": "Steadies your hand, for diagrams"},
	{"name": "Dashed", "cat": "Lines", "brush_size": 2.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "line_dashed": true, "tip": "Hidden edges, cut lines and guides"},
	{"name": "Filled Area", "cat": "Lines", "brush_size": 2.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_fill_enabled": true, "fill_opacity": 0.25, "tip": "Fills what you draw around"},
	{"name": "Brush Pen", "cat": "Ink", "brush_size": 6.0, "width_dynamics_mode": 20, "stroke_taper_mode": 5, "stroke_taper_strength": 0.8, "tip": "From hairline to very bold"},
	{"name": "Calligraphy", "cat": "Ink", "brush_size": 6.0, "width_dynamics_mode": 5, "nib_angle_deg": 45.0, "tip": "A broad nib held at 45°"},
	{"name": "Copperplate", "cat": "Ink", "brush_size": 4.0, "width_dynamics_mode": 9, "pressure_curve_mode": 4, "stroke_taper_mode": 1, "tip": "Thin up, bold down"},
	{"name": "Inking", "cat": "Ink", "brush_size": 4.0, "width_dynamics_mode": 14, "stroke_taper_mode": 6, "stroke_taper_strength": 0.9, "tip": "Pointed ends, for drawings"},
	{"name": "Quill", "cat": "Ink", "brush_size": 4.0, "width_dynamics_mode": 23, "pen_look": {"edge": 0.2, "edge_len": 0.9}, "tip": "Old letters, a little uneven"},
	{"name": "Flat Brush", "cat": "Ink", "brush_size": 9.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "pen_look": {"body": 2, "shape": 1, "gap": 0.08, "squash": 0.16, "follow": 0, "turn": 45.0, "size": 1.1}, "tip": "A flat brush held at 45°"},
	{"name": "Rough Ink", "cat": "Ink", "brush_size": 4.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "pen_look": {"edge": 0.55, "edge_len": 0.5}, "tip": "Ink on rough paper"},
	{"name": "Comic", "cat": "Ink", "brush_size": 5.0, "width_dynamics_mode": 14, "pen_look": {"cap": 2}, "tip": "Bold with pointed ends"},
	{"name": "Loose Ink", "cat": "Ink", "brush_size": 2.6, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "pen_look": {"wiggle": 0.45, "wiggle_len": 7.0, "pulse": 0.35}, "tip": "As if drawn quickly"},
	{"name": "Bold Marker", "cat": "Markers", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"cap": 1}, "tip": "Square ends, for headings"},
	{"name": "Paint Marker", "cat": "Markers", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"halo": 0.45}, "tip": "With a light border, like a sticker"},
	{"name": "Two-Tone", "cat": "Markers", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"core": 0.4}, "tip": "A second color in the middle"},
	{"name": "Shadow", "cat": "Markers", "brush_size": 7.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"shadow": 0.8}, "tip": "Lifts off the page"},
	{"name": "Outline", "cat": "Markers", "brush_size": 11.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 4, "line": 0.13}, "tip": "Open letters"},
	{"name": "Worn Marker", "cat": "Markers", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 1, "count": 14, "dry": 0.45, "thick": 1.5, "fray": 0.1}, "tip": "A marker that is running out"},
	{"name": "Rake", "cat": "Markers", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 1, "count": 5, "dry": 0.0, "thick": 0.45, "fray": 0.0}, "tip": "Several lines at once"},
	{"name": "Staff", "cat": "Lines", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 1, "count": 5, "dry": 0.0, "thick": 0.2, "fray": 0.0, "spread": 1.2}, "tip": "Five lines, for music"},
	{"name": "Dash Dot", "cat": "Lines", "brush_size": 3.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 12, "line": 0.6}, "tip": "Center lines and axes"},
	{"name": "Dotted", "cat": "Lines", "brush_size": 3.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "gap": 2.0}, "tip": "Round dots"},
	{"name": "Double", "cat": "Lines", "brush_size": 6.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 17, "line": 0.2}, "tip": "Two lines"},
	{"name": "Triple", "cat": "Lines", "brush_size": 8.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 18, "line": 0.12}, "tip": "Three lines"},
	{"name": "Arrows", "cat": "Lines", "brush_size": 7.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 16, "line": 0.2}, "tip": "Shows a direction"},
	{"name": "Ruler", "cat": "Lines", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 9, "line": 0.08}, "tip": "With marks at even distances"},
	{"name": "Railway", "cat": "Lines", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 7, "line": 0.11}, "tip": "For maps"},
	{"name": "Ladder", "cat": "Lines", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 8, "line": 0.1}, "tip": "Along the line"},
	{"name": "Fence", "cat": "Lines", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 22, "line": 0.09}, "tip": "Along the line"},
	{"name": "Hatching", "cat": "Lines", "brush_size": 8.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 13, "line": 0.12}, "tip": "Shades an edge"},
	{"name": "Wave", "cat": "Patterns", "brush_size": 8.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 0, "line": 0.14}, "tip": "For underlining"},
	{"name": "Zigzag", "cat": "Patterns", "brush_size": 8.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 1, "line": 0.14}, "tip": "For underlining"},
	{"name": "Square Wave", "cat": "Patterns", "brush_size": 8.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 2, "line": 0.12}, "tip": "A digital signal"},
	{"name": "Sawtooth", "cat": "Patterns", "brush_size": 8.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 19, "line": 0.12}, "tip": "A ramp signal"},
	{"name": "Heartbeat", "cat": "Patterns", "brush_size": 14.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 20, "line": 0.08}, "tip": "A pulse"},
	{"name": "Scallops", "cat": "Patterns", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 3, "line": 0.13}, "tip": "For frames"},
	{"name": "Loops", "cat": "Patterns", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 4, "line": 0.1}, "tip": "For frames"},
	{"name": "Spring", "cat": "Patterns", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 21, "line": 0.09}, "tip": "Coils and springs"},
	{"name": "Braid", "cat": "Patterns", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 5, "line": 0.12}, "tip": "A rope of three"},
	{"name": "Chain", "cat": "Patterns", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 6, "line": 0.14}, "tip": "Links"},
	{"name": "Stitches", "cat": "Patterns", "brush_size": 8.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 10, "line": 0.16}, "tip": "Cross-stitch"},
	{"name": "Barbed Wire", "cat": "Patterns", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 14, "line": 0.1}, "tip": "For frames"},
	{"name": "Vine", "cat": "Nature", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 15, "line": 0.09}, "tip": "With leaves"},
	{"name": "Feather", "cat": "Patterns", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 23, "line": 0.1}, "tip": "For frames"},
	{"name": "Stars", "cat": "Shapes", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 4, "gap": 1.4}, "tip": "A row of stars"},
	{"name": "Hearts", "cat": "Shapes", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 5, "gap": 1.3, "follow": 0}, "tip": "A row of hearts"},
	{"name": "Flowers", "cat": "Shapes", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 16, "gap": 1.3, "turn_rand": 0.4}, "tip": "A row of flowers"},
	{"name": "Leaves", "cat": "Nature", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 6, "gap": 0.7, "turn": 35.0, "turn_rand": 0.35, "scatter": 0.5, "size_rand": 0.4, "mix": 0.6}, "tip": "Falling leaves"},
	{"name": "Confetti", "cat": "Shapes", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 1, "size": 0.35, "gap": 1.6, "amount": 3, "scatter": 1.0, "turn_rand": 1.0, "mix": 1.0, "squash": 0.6}, "tip": "In both colors"},
	{"name": "Snow", "cat": "Nature", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 17, "size": 0.7, "gap": 1.6, "scatter": 1.0, "turn_rand": 1.0, "size_rand": 0.6}, "tip": "Scattered flakes"},
	{"name": "Sparkles", "cat": "Shapes", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 19, "size": 0.8, "gap": 1.3, "scatter": 0.9, "size_rand": 0.8, "follow": 0}, "tip": "Scattered sparks"},
	{"name": "Spray", "cat": "Spray", "brush_size": 14.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 0, "size": 0.1, "gap": 2.4, "amount": 8, "scatter": 0.9, "size_rand": 0.7}, "tip": "A spray can"},
	{"name": "Splatter", "cat": "Spray", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 14, "size": 0.4, "gap": 2.0, "amount": 3, "scatter": 1.0, "turn_rand": 1.0, "size_rand": 0.9}, "tip": "Drops of ink"},
	{"name": "Bubbles", "cat": "Shapes", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 12, "size": 0.8, "gap": 1.1, "scatter": 0.6, "size_rand": 0.8, "line": 0.1}, "tip": "Rings of any size"},
	{"name": "Footsteps", "cat": "Shapes", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 7, "size": 0.8, "gap": 1.9, "scatter": 0.5, "turn": 180.0}, "tip": "Left, right, left"},
	{"name": "Airbrush", "cat": "Spray", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 0, "size": 0.06, "gap": 1.6, "amount": 12, "scatter": 0.9, "size_rand": 0.6, "by": {"density": [["pressure", 0.8, 0.0]]}}, "tip": "Fine mist, denser with pressure"},
	{"name": "Fast Splatter", "cat": "Spray", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 14, "size": 0.7, "gap": 0.8, "amount": 3, "scatter": 1.6, "size_rand": 0.8, "turn_rand": 1.0, "by": {"scatter": [["speed", 1.0, 0.0]]}}, "tip": "The faster, the wilder"},
	{"name": "Ribbon", "cat": "Paint", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 5}, "tip": "A band that shows its other side"},
	{"name": "Foliage", "cat": "Nature", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 6, "size": 0.6, "gap": 0.35, "amount": 3, "scatter": 1.0, "size_rand": 0.5, "turn_rand": 1.0, "mix": 0.8}, "tip": "For trees and bushes"},
	{"name": "Grass", "cat": "Nature", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 6, "size": 1.2, "gap": 0.16, "squash": 0.25, "follow": 0, "turn": 90.0, "turn_rand": 0.12, "size_rand": 0.6, "mix": 0.7}, "tip": "Blades that grow upward"},
	{"name": "Sketch Web", "cat": "Sketching", "brush_size": 2.4, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "pen_look": {"body": 6, "web": 14.0, "web_amt": 0.5}, "tip": "Connects lines that are close together"},
	{"name": "Shading", "cat": "Sketching", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "pen_look": {"body": 7, "hatch_gap": 0.2, "edge": 0.4, "line": 0.12}, "tip": "Slanted lines for shadows"},
	{"name": "Cross-Hatching", "cat": "Sketching", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "pen_look": {"body": 7, "hatch_gap": 0.24, "cross": 1, "edge": 0.4, "line": 0.12}, "tip": "Darker shadows"},
	{"name": "Stippling", "cat": "Sketching", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 0, "size": 0.12, "gap": 1.8, "amount": 4, "scatter": 0.9, "size_rand": 0.5, "by": {"density": [["pressure", 0.9, 0.0]]}}, "tip": "Dots for soft shading"},
	{"name": "Fur", "cat": "Sketching", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 6, "size": 1.3, "gap": 0.14, "squash": 0.12, "turn": 25.0, "turn_rand": 0.12, "scatter": 0.4, "size_rand": 0.6}, "tip": "Short hairs along the line"},
	{"name": "Nervous", "cat": "Sketching", "brush_size": 2.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "pen_look": {"wiggle": 1.0, "wiggle_len": 3.0, "by": {"wiggle": [["speed", 0.9, 0.0]]}}, "tip": "Shaky when fast, calm when slow"},
	{"name": "Beads", "cat": "Shapes", "brush_size": 11.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 0, "gap": 1.0, "by": {"size": [["repeat", 0.8, 0.0]]}}, "tip": "Grow and shrink in turn"},
	{"name": "Soft Airbrush", "cat": "Spray", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"soft": 1.0, "opacity": 0.3, "by": {"opacity": [["pressure", 0.9, 0.0]]}}, "tip": "Smooth shading, stronger with pressure"},
	{"name": "Neon", "cat": "Glow", "brush_size": 5.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"more": [{"soft": 1.0, "wide": 4.0, "opacity": 0.55, "under": 1}, {"wide": 0.4, "ink": "ffffff", "soft": 0.4}]}, "tip": "A glowing tube"},
	{"name": "Light Trail", "cat": "Glow", "brush_size": 5.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "stroke_taper_mode": 2, "pen_look": {"glow": 2.0, "tint": 1.0, "grad": [[0.0, "ffffff"], [0.4, "1"], [1.0, "2"]], "by": {"tint": [["fade", 1.0, 0.0]]}, "fade_len": 60.0}, "tip": "Starts white hot and cools down"},
	{"name": "Smoke", "cat": "Glow", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 0, "gap": 0.18, "soft": 1.0, "opacity": 0.14, "scatter": 0.45, "size_rand": 0.6, "size": 1.1}, "tip": "Soft clouds"},
	{"name": "Stardust", "cat": "Glow", "brush_size": 14.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 19, "size": 0.45, "gap": 0.9, "amount": 2, "scatter": 1.0, "size_rand": 0.9, "turn_rand": 1.0, "mix": 0.6, "more": [{"soft": 1.0, "wide": 0.9, "opacity": 0.25, "under": 1}]}, "tip": "Sparks over a soft light"},
	{"name": "Sunset", "cat": "Colorful", "brush_size": 10.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "pen_look": {"tint": 1.0, "grad": [[0.0, "2b1055"], [0.35, "d53369"], [0.7, "ff8a3d"], [1.0, "ffe29a"]], "by": {"tint": [["fade", 1.0, 0.0]]}, "fade_len": 60.0}, "tip": "Changes color along the line"},
	{"name": "Rainbow Page", "cat": "Colorful", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"tint": 1.0, "grad": [[0.0, "e53935"], [0.2, "fb8c00"], [0.4, "fdd835"], [0.6, "43a047"], [0.8, "1e88e5"], [1.0, "8e24aa"]], "by": {"tint": [["page_x", 1.0, 0.0]]}, "page_len": 900.0}, "tip": "The color depends on where you draw"},
	{"name": "Gold", "cat": "Colorful", "brush_size": 9.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "pen_look": {"tint": 1.0, "grad": [[0.0, "6b4f12"], [0.3, "d4af37"], [0.5, "fff6c8"], [0.7, "d4af37"], [1.0, "6b4f12"]], "by": {"tint": [["repeat", 1.0, 0.0]]}, "beat_len": 14.0, "shadow": 0.25}, "tip": "Shiny metal"},
	{"name": "Chrome", "cat": "Colorful", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"tint": 0.0, "grad": [[0.0, "f8fafc"], [0.3, "9ca3af"], [0.6, "374151"], [1.0, "cbd5e1"]], "across": 1.0}, "tip": "A metal pipe"},
	{"name": "Speed Heat", "cat": "Colorful", "brush_size": 7.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"tint": 1.0, "grad": [[0.0, "000080"], [0.25, "00b7ff"], [0.5, "5dff5d"], [0.75, "ffd500"], [1.0, "d00000"]], "by": {"tint": [["speed", 1.0, 0.0]]}}, "tip": "Blue when slow, red when fast"},
	{"name": "Fire", "cat": "Colorful", "brush_size": 16.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 2, "shape": 7, "gap": 0.28, "size": 1.0, "opacity": 0.6, "soft": 0.6, "scatter": 0.35, "size_rand": 0.6, "follow": 0, "turn": 270.0, "turn_rand": 0.06, "tint": 1.0, "grad": [[0.0, "3b0000"], [0.35, "d00000"], [0.7, "ff8800"], [1.0, "fff3b0"]], "by": {"tint": [["dab", 1.0, 0.0]]}}, "tip": "Flames that rise"},
	{"name": "Autumn", "cat": "Nature", "brush_size": 15.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 6, "size": 0.8, "gap": 0.45, "amount": 2, "scatter": 1.0, "size_rand": 0.5, "turn_rand": 1.0, "tint": 1.0, "grad": [[0.0, "7f1d1d"], [0.4, "c2410c"], [0.75, "f59e0b"], [1.0, "a3a635"]], "by": {"tint": [["dab", 1.0, 0.0]]}}, "tip": "Leaves in many colors"},
	{"name": "New Color", "cat": "Colorful", "brush_size": 4.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "pen_look": {"hue_each": 0.5, "val_each": 0.1}, "tip": "Every stroke gets its own"},
	{"name": "Alcohol Marker", "cat": "Markers", "brush_size": 12.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.4, "nib_angle_deg": 45.0, "pen_look": {"opacity": 0.55, "wet": 0.25}, "tip": "Darker where strokes cross"},
	{"name": "Sticker Line", "cat": "Markers", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "dark", "pen_look": {"halo": 0.4, "shadow": 0.4}, "tip": "With a border and a shadow"},
	{"name": "Halftone", "cat": "Patterns", "brush_size": 20.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 0, "snap": 1, "gap": 0.24, "size": 0.2, "press": 0.0, "by": {"size": [["pressure", 0.8, 0.0]]}}, "tip": "Comic dots, bigger with pressure"},
	{"name": "HB Pencil", "cat": "Pencils", "brush_size": 2.2, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"tooth": 0.9, "grit_size": 0.7, "opacity": 0.8, "by": {"opacity": [["pressure", 0.75, 0.0]]}}, "tip": "For writing and sketching"},
	{"name": "2B Pencil", "cat": "Pencils", "brush_size": 3.4, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"tooth": 1.0, "grit_size": 0.8, "soft": 0.2, "opacity": 0.95, "by": {"opacity": [["pressure", 0.8, 0.0]]}}, "tip": "Soft and dark"},
	{"name": "6B Pencil", "cat": "Pencils", "brush_size": 6.5, "width_dynamics_mode": 21, "width_dynamics_strength": 0.9, "pen_look": {"tooth": 1.0, "grit_size": 0.9, "soft": 0.35, "opacity": 1.0, "by": {"opacity": [["pressure", 0.85, 0.0]]}}, "tip": "Very soft, for deep shadows"},
	{"name": "4H Pencil", "cat": "Pencils", "brush_size": 1.3, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"tooth": 0.7, "grit_size": 0.6, "opacity": 0.42, "by": {"opacity": [["pressure", 0.6, 0.0]]}}, "tip": "Hard and pale, for construction lines"},
	{"name": "Mechanical", "cat": "Pencils", "brush_size": 1.2, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"tooth": 0.6, "grit_size": 0.5, "opacity": 0.85, "by": {"opacity": [["pressure", 0.5, 0.0]]}}, "tip": "Always sharp"},
	{"name": "Side Shading", "cat": "Pencils", "brush_size": 20.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"tooth": 1.0, "grit_size": 0.9, "side": 0.7, "soft": 0.35, "opacity": 0.75, "by": {"opacity": [["pressure", 0.9, 0.0]]}}, "tip": "The side of the lead"},
	{"name": "Pencil", "cat": "Pencils", "brush_size": 3.0, "width_dynamics_mode": 21, "width_dynamics_strength": 1.0, "pen_look": {"tooth": 1.0, "grit_size": 0.8, "soft": 0.25, "opacity": 0.95, "by": {"opacity": [["pressure", 0.7, 0.0], ["tilt", -0.5, 0.0]]}}, "tip": "Tilt to shade"},
	{"name": "Graphite Stick", "cat": "Pencils", "brush_size": 14.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.4, "nib_angle_deg": 45.0, "pen_look": {"tooth": 1.0, "grit_size": 1.1, "edge": 0.15, "opacity": 0.85, "by": {"opacity": [["pressure", 0.85, 0.0]]}}, "tip": "Broad and rubbed into the paper"},
	{"name": "Graphite", "cat": "Pencils", "brush_size": 4.0, "width_dynamics_mode": 21, "width_dynamics_strength": 1.0, "pen_look": {"tooth": 1.0, "soft": 0.3, "val_rand": 0.06, "opacity": 0.9, "by": {"opacity": [["pressure", 0.8, 0.0]]}}, "tip": "Press harder to fill the paper"},
	{"name": "Blue Pencil", "cat": "Pencils", "brush_size": 2.6, "width_dynamics_mode": 0, "width_dynamics_strength": 0.45, "pen_look": {"tooth": 0.95, "grit_size": 0.8, "tint": 1.0, "grad": [[0.0, "6ba4dc"], [1.0, "6ba4dc"]], "opacity": 0.8, "by": {"opacity": [["pressure", 0.75, 0.0]]}}, "tip": "Light blue, to draw the ink over later"},
	{"name": "Red Pencil", "cat": "Pencils", "brush_size": 2.6, "width_dynamics_mode": 0, "width_dynamics_strength": 0.45, "pen_look": {"tooth": 0.95, "grit_size": 0.8, "tint": 1.0, "grad": [[0.0, "e2725b"], [1.0, "e2725b"]], "opacity": 0.8, "by": {"opacity": [["pressure", 0.75, 0.0]]}}, "tip": "For figure and pose sketches"},
	{"name": "Colored Pencil", "cat": "Pencils", "brush_size": 5.0, "width_dynamics_mode": 21, "width_dynamics_strength": 0.8, "pen_look": {"tooth": 1.0, "grit_size": 0.9, "soft": 0.2, "opacity": 0.75, "by": {"opacity": [["pressure", 0.85, 0.0]]}}, "tip": "Colored lead. Layer it to mix colors."},
	{"name": "Wax Pencil", "cat": "Pencils", "brush_size": 5.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"tooth": 0.85, "grit_size": 1.0, "val_rand": 0.08, "sat_rand": 0.1, "opacity": 1.0, "by": {"opacity": [["pressure", 0.6, 0.0]]}}, "tip": "Strong, creamy color"},
	{"name": "Rainbow Pencil", "cat": "Pencils", "brush_size": 5.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"tooth": 0.95, "grit_size": 0.9, "tint": 1.0, "grad": [[0.0, "d7263d"], [0.25, "f49d37"], [0.5, "3f9b57"], [0.75, "1b6ca8"], [1.0, "7a3e9d"]], "drift_len": 9.0, "opacity": 0.95, "by": {"opacity": [["pressure", 0.6, 0.0]], "tint": [["drift", 1.0, 0.0]]}}, "tip": "A lead with many colors"},
	{"name": "Double Pencil", "cat": "Pencils", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "ink_color2": "dark", "pen_look": {"tooth": 0.95, "twin": 1.0, "opacity": 0.95, "by": {"opacity": [["pressure", 0.7, 0.0]]}}, "tip": "One color on each side of the lead"},
	{"name": "Flat Pencil", "cat": "Pencils", "brush_size": 7.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.8, "nib_angle_deg": 40.0, "pen_look": {"tooth": 1.0, "grit_size": 1.0, "opacity": 0.95, "by": {"opacity": [["pressure", 0.6, 0.0]]}}, "tip": "Flat lead, thick and thin"},
	{"name": "Loose Sketch", "cat": "Pencils", "brush_size": 2.2, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"tooth": 0.95, "grit_size": 0.7, "opacity": 0.75, "by": {"opacity": [["pressure", 0.75, 0.0]]}, "wiggle": 0.15, "wiggle_len": 9.0, "more": [{"tooth": 0.95, "grit_size": 0.7, "opacity": 0.45, "wiggle": 0.9, "wiggle_len": 14.0, "wide": 0.8}]}, "tip": "Draws every line twice, a little off"},
	{"name": "Vine Charcoal", "cat": "Charcoal", "brush_size": 14.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"tooth": 1.0, "grit_kind": 1, "grit_size": 0.55, "soft": 0.5, "opacity": 0.8, "by": {"opacity": [["pressure", 0.85, 0.0]]}}, "tip": "Light and dusty"},
	{"name": "Charcoal", "cat": "Charcoal", "brush_size": 12.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"tooth": 0.95, "grit_kind": 1, "grit_size": 0.45, "edge": 0.2, "edge_len": 0.8, "opacity": 1.0, "by": {"opacity": [["pressure", 0.6, 0.0]]}}, "tip": "Deep black with rough edges"},
	{"name": "Broad Charcoal", "cat": "Charcoal", "brush_size": 38.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"tooth": 1.0, "grit_kind": 1, "grit_size": 0.8, "side": 0.5, "edge": 0.1, "opacity": 0.8, "by": {"opacity": [["pressure", 0.85, 0.0]]}}, "tip": "The whole side, for large areas"},
	{"name": "Fine Charcoal", "cat": "Charcoal", "brush_size": 4.5, "width_dynamics_mode": 0, "width_dynamics_strength": 0.8, "pen_look": {"tooth": 1.0, "grit_kind": 1, "grit_size": 0.35, "soft": 0.2, "opacity": 1.0, "by": {"opacity": [["pressure", 0.75, 0.0]]}}, "tip": "For details and edges"},
	{"name": "Soft Charcoal", "cat": "Charcoal", "brush_size": 20.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"tooth": 0.8, "grit_kind": 1, "grit_size": 0.5, "soft": 0.9, "opacity": 0.7, "by": {"opacity": [["pressure", 0.9, 0.0]]}}, "tip": "Already half rubbed in"},
	{"name": "Conte Crayon", "cat": "Charcoal", "brush_size": 9.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.35, "nib_angle_deg": 30.0, "pen_look": {"tooth": 0.95, "grit_kind": 0, "grit_size": 1.4, "tint": 1.0, "grad": [[0.0, "8a3b22"], [1.0, "a5502f"]], "opacity": 1.0, "by": {"opacity": [["pressure", 0.65, 0.0]], "tint": [["drift", 1.0, 0.0]]}}, "tip": "Red-brown, for portraits"},
	{"name": "Pastel", "cat": "Charcoal", "brush_size": 20.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"tooth": 0.85, "grit_kind": 1, "grit_size": 0.45, "soft": 0.35, "val_rand": 0.07, "hue_rand": 0.012, "opacity": 1.0, "by": {"opacity": [["pressure", 0.55, 0.0]]}}, "tip": "Rich pigment, a little dusty"},
	{"name": "Hard Pastel", "cat": "Charcoal", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"tooth": 1.0, "grit_kind": 2, "grit_size": 0.5, "opacity": 1.0, "by": {"opacity": [["pressure", 0.6, 0.0]]}}, "tip": "Catches the weave of the paper"},
	{"name": "Oil Pastel", "cat": "Charcoal", "brush_size": 16.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 1, "count": 22, "thick": 2.0, "dry": 0.12, "fray": 0.1, "tooth": 0.75, "grit_kind": 1, "grit_size": 0.6, "val_rand": 0.1, "sat_rand": 0.08, "opacity": 1.0, "by": {"opacity": [["pressure", 0.4, 0.0]]}}, "tip": "Greasy and streaky"},
	{"name": "Chalk", "cat": "Charcoal", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"tooth": 1.0, "grit_kind": 0, "grit_size": 1.8, "edge": 0.25, "edge_len": 0.5, "opacity": 0.95, "by": {"opacity": [["pressure", 0.45, 0.0]]}}, "tip": "Scratchy, best on a dark page"},
	{"name": "Sidewalk Chalk", "cat": "Charcoal", "brush_size": 26.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.25, "pen_look": {"tooth": 1.0, "grit_kind": 1, "grit_size": 1.6, "edge": 0.2, "val_rand": 0.06, "opacity": 0.95, "by": {"opacity": [["pressure", 0.5, 0.0]]}}, "tip": "Coarse grain of the street"},
	{"name": "Crayon", "cat": "Charcoal", "brush_size": 10.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.25, "pen_look": {"tooth": 0.95, "grit_kind": 2, "grit_size": 0.7, "edge": 0.15, "val_rand": 0.05, "opacity": 1.0, "by": {"opacity": [["pressure", 0.4, 0.0]]}}, "tip": "Like in kindergarten"},
	{"name": "Dip Pen", "cat": "Ink", "brush_size": 3.4, "width_dynamics_mode": 9, "width_dynamics_strength": 1.0, "stroke_taper_mode": 1, "stroke_taper_strength": 0.5, "pen_look": {"edge": 0.1, "edge_len": 1.4, "blob": 0.35}, "tip": "Swells with pressure, blots at the ends"},
	{"name": "Crow Quill", "cat": "Ink", "brush_size": 2.0, "width_dynamics_mode": 20, "width_dynamics_strength": 1.0, "stroke_taper_mode": 5, "stroke_taper_strength": 0.8, "pen_look": {"edge": 0.12, "edge_len": 2.0}, "tip": "Hair-thin to thick in one line"},
	{"name": "Scratchy Nib", "cat": "Ink", "brush_size": 2.6, "width_dynamics_mode": 0, "width_dynamics_strength": 0.8, "stroke_taper_mode": 1, "pen_look": {"edge": 0.45, "edge_len": 0.5, "tooth": 0.55, "grit_size": 0.5, "opacity": 0.95}, "tip": "An old nib that catches the paper"},
	{"name": "Leaky Pen", "cat": "Ink", "brush_size": 3.0, "width_dynamics_mode": 19, "width_dynamics_strength": 0.8, "pen_look": {"blob": 1.0, "feather": 0.25, "opacity": 0.95}, "tip": "Leaves blots where it rests"},
	{"name": "Wet Paper Ink", "cat": "Ink", "brush_size": 5.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "pen_look": {"feather": 1.1, "soft": 0.3, "opacity": 0.9, "more": [{"body": 8, "wide": 3.2, "opacity": 0.16, "soft": 0.7, "bleed": 0.8, "under": 1}]}, "tip": "Creeps into the paper"},
	{"name": "Sumi", "cat": "Ink", "brush_size": 14.0, "width_dynamics_mode": 20, "width_dynamics_strength": 1.0, "stroke_taper_mode": 5, "stroke_taper_strength": 0.7, "pen_look": {"body": 1, "count": 26, "thick": 2.1, "dry": 0.02, "load": 60.0, "lift": 0.45, "fray": 0.12, "settle": 0.3, "grit_kind": 1, "opacity": 0.95, "by": {"opacity": [["pressure", 0.3, 0.0]]}}, "tip": "Wet at first, then streaks open up"},
	{"name": "Dry Sumi", "cat": "Ink", "brush_size": 18.0, "width_dynamics_mode": 20, "width_dynamics_strength": 0.9, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 1, "count": 30, "thick": 1.3, "dry": 0.3, "load": 22.0, "lift": 0.7, "fray": 0.3, "tooth": 0.6, "grit_kind": 1, "grit_size": 0.5}, "tip": "Almost no ink left"},
	{"name": "Rough Brush", "cat": "Ink", "brush_size": 8.0, "width_dynamics_mode": 20, "width_dynamics_strength": 1.0, "stroke_taper_mode": 5, "stroke_taper_strength": 0.9, "pen_look": {"edge": 0.3, "edge_len": 0.7, "tooth": 0.75, "grit_size": 0.7, "opacity": 1.0, "by": {"opacity": [["pressure", 0.55, -0.4]]}}, "tip": "Paper shows when you touch it lightly"},
	{"name": "Hair Brush", "cat": "Ink", "brush_size": 7.0, "width_dynamics_mode": 20, "width_dynamics_strength": 1.0, "stroke_taper_mode": 5, "pen_look": {"body": 1, "count": 16, "thick": 1.6, "dry": 0.0, "lift": 0.9, "fray": 0.35}, "tip": "Splits into hairs when light or fast"},
	{"name": "G-Pen", "cat": "Ink", "brush_size": 3.6, "width_dynamics_mode": 20, "width_dynamics_strength": 0.85, "stroke_taper_mode": 5, "stroke_taper_strength": 1.0, "pressure_curve_mode": 4, "pen_look": {}, "tip": "The manga classic, springy and sharp"},
	{"name": "Comic Inker", "cat": "Ink", "brush_size": 6.0, "width_dynamics_mode": 20, "width_dynamics_strength": 1.0, "stroke_taper_mode": 5, "stroke_taper_strength": 1.0, "pen_look": {"edge": 0.06, "edge_len": 3.0}, "tip": "Bold outlines with pointed ends"},
	{"name": "Woodcut", "cat": "Ink", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.8, "pen_look": {"cap": 2, "edge": 0.35, "edge_len": 1.2, "tooth": 0.4, "grit_kind": 3, "grit_size": 0.6, "opacity": 0.97}, "tip": "Carved edges and printed ink"},
	{"name": "Linocut", "cat": "Ink", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"cap": 1, "edge": 0.22, "edge_len": 0.8, "tooth": 0.5, "grit_kind": 1, "grit_size": 0.35, "opacity": 0.95}, "tip": "Block print with worn spots"},
	{"name": "Reed Pen", "cat": "Ink", "brush_size": 7.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.75, "nib_angle_deg": 35.0, "pen_look": {"edge": 0.2, "edge_len": 1.0, "tooth": 0.5, "grit_size": 0.7, "opacity": 0.95, "load": 0.0}, "tip": "Broad, dry strokes like van Gogh's letters"},
	{"name": "Ink Splash", "cat": "Ink", "brush_size": 7.0, "width_dynamics_mode": 20, "width_dynamics_strength": 0.9, "stroke_taper_mode": 5, "pen_look": {"blob": 0.7, "more": [{"body": 2, "shape": 14, "size": 0.35, "gap": 2.6, "amount": 3, "amount_rand": 0.8, "scatter": 2.2, "size_rand": 0.9, "turn_rand": 1.0, "by": {"scatter": [["speed", 0.8, 0.0]]}}]}, "tip": "Fast strokes fling drops"},
	{"name": "Bleeding", "cat": "Ink", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"feather": 0.6, "halo": 0.0, "more": [{"soft": 1.0, "wide": 1.9, "opacity": 0.3, "under": 1}]}, "tip": "Soaks into cheap paper"},
	{"name": "Old Print", "cat": "Ink", "brush_size": 4.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"edge": 0.3, "edge_len": 0.4, "tooth": 0.7, "grit_kind": 1, "grit_size": 0.3, "opacity": 0.93}, "tip": "Like a worn letterpress"},
	{"name": "Flat Oil", "cat": "Paint", "brush_size": 26.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.25, "pen_look": {"body": 1, "count": 30, "thick": 2.8, "dry": 0.02, "relief": 0.6, "val_rand": 0.1, "load": 160.0, "lift": 0.3}, "tip": "Bristle marks that catch the light"},
	{"name": "Round Oil", "cat": "Paint", "brush_size": 16.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "stroke_taper_mode": 5, "stroke_taper_strength": 0.4, "pen_look": {"body": 1, "count": 20, "thick": 2.8, "dry": 0.02, "relief": 0.5, "val_rand": 0.09, "hue_rand": 0.012, "load": 120.0, "lift": 0.5}, "tip": "For shapes and strokes"},
	{"name": "Oil Paint", "cat": "Paint", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 1, "count": 24, "thick": 2.0, "dry": 0.05, "relief": 0.35, "val_rand": 0.2, "hue_rand": 0.03, "sat_rand": 0.12, "more": [{"wide": 0.86, "cap": 1, "under": 1}]}, "tip": "Thick, uneven color"},
	{"name": "Impasto", "cat": "Paint", "brush_size": 30.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.2, "pen_look": {"body": 1, "count": 22, "thick": 2.3, "dry": 0.0, "relief": 1.0, "val_rand": 0.12, "fray": 0.2, "shadow": 0.12, "more": [{"wide": 0.86, "cap": 1, "under": 1}]}, "tip": "Paint so thick it stands up"},
	{"name": "Palette Knife", "cat": "Paint", "brush_size": 28.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.85, "nib_angle_deg": 60.0, "pen_look": {"body": 1, "count": 40, "thick": 1.8, "dry": 0.08, "spread": 1.0, "relief": 0.35, "twin": 0.35, "val_rand": 0.06, "load": 70.0, "fray": 0.0}, "tip": "Flat, scraped color with a streak of the second"},
	{"name": "Dry Brush", "cat": "Paint", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 1, "count": 36, "thick": 1.0, "dry": 0.4, "load": 30.0, "lift": 0.6, "fray": 0.12, "tooth": 0.8, "grit_kind": 2, "grit_size": 0.6}, "tip": "Drags over the canvas"},
	{"name": "Scumble", "cat": "Paint", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"tooth": 1.0, "grit_kind": 2, "grit_size": 0.9, "soft": 0.5, "val_rand": 0.1, "opacity": 0.6, "by": {"opacity": [["pressure", 0.8, 0.0]]}}, "tip": "A thin veil of paint on canvas"},
	{"name": "Double Loaded", "cat": "Paint", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 1, "count": 28, "thick": 2.0, "dry": 0.02, "twin": 1.0, "relief": 0.3, "val_rand": 0.05, "more": [{"wide": 0.86, "cap": 1, "under": 1, "twin": 1.0}]}, "tip": "Two paints on one brush, for petals and leaves"},
	{"name": "Acrylic", "cat": "Paint", "brush_size": 20.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.25, "pen_look": {"body": 1, "count": 22, "thick": 2.2, "dry": 0.0, "relief": 0.25, "val_rand": 0.05, "more": [{"wide": 0.86, "cap": 1, "under": 1}]}, "tip": "Even color with fine streaks"},
	{"name": "Gouache", "cat": "Paint", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"edge": 0.08, "edge_len": 1.5, "tooth": 0.25, "grit_kind": 1, "grit_size": 0.5, "val_rand": 0.05, "opacity": 0.97}, "tip": "Flat and opaque"},
	{"name": "House Paint", "cat": "Paint", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 1, "count": 26, "thick": 2.1, "dry": 0.0, "relief": 0.2, "drip": 0.55, "drip_len": 4.0, "more": [{"wide": 0.86, "cap": 1, "under": 1}]}, "tip": "Too much paint, so it runs"},
	{"name": "Fan Brush", "cat": "Paint", "brush_size": 34.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 1, "count": 18, "thick": 0.55, "dry": 0.12, "spread": 1.25, "fray": 0.4, "lift": 0.7, "val_rand": 0.12}, "tip": "Thin separate hairs, for grass and fur"},
	{"name": "Enamel", "cat": "Paint", "brush_size": 9.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"relief": 0.8, "blob": 0.2}, "tip": "Glossy and round"},
	{"name": "Fresco", "cat": "Paint", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "bleed": 0.25, "cloud": 0.8, "opacity": 0.8, "wet": 0.1, "tooth": 0.5, "grit_kind": 1, "grit_size": 1.6}, "tip": "Color on an old wall"},
	{"name": "Comma Strokes", "cat": "Paint", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 2, "shape": 31, "gap": 0.5, "size": 1.4, "turn_rand": 0.08, "size_rand": 0.35, "scatter": 0.4, "val_rand": 0.18, "hue_rand": 0.03}, "tip": "Short dabs, like an impressionist"},
	{"name": "Watercolor", "cat": "Watercolor", "brush_size": 20.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.55, "pen_look": {"body": 8, "opacity": 0.5, "wet": 0.6, "bleed": 0.35, "cloud": 0.45, "settle": 0.3, "grit_kind": 1, "grit_size": 0.7}, "tip": "Several thin coats with a darker rim"},
	{"name": "Wash", "cat": "Watercolor", "brush_size": 44.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "opacity": 0.28, "wet": 0.4, "bleed": 0.3, "cloud": 0.6, "settle": 0.35, "grit_kind": 1, "grit_size": 0.9}, "tip": "Large, light areas. Overlap to build up."},
	{"name": "Wet in Wet", "cat": "Watercolor", "brush_size": 30.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "opacity": 0.5, "soft": 0.75, "bleed": 0.7, "cloud": 0.7, "settle": 0.2, "grit_kind": 1}, "tip": "Soft edges on damp paper"},
	{"name": "Wet Bleed", "cat": "Watercolor", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "opacity": 0.6, "soft": 0.5, "bleed": 0.8, "across": 0.9, "cloud": 0.5, "feather": 0.3}, "tip": "Runs into the second color"},
	{"name": "Granulating", "cat": "Watercolor", "brush_size": 30.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "opacity": 0.55, "wet": 0.45, "bleed": 0.35, "settle": 1.0, "grit_kind": 1, "grit_size": 0.8}, "tip": "Heavy pigment sinks into the paper"},
	{"name": "Dry Watercolor", "cat": "Watercolor", "brush_size": 22.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "opacity": 0.75, "wet": 0.3, "bleed": 0.25, "tooth": 0.85, "grit_kind": 1, "grit_size": 0.8, "by": {"opacity": [["pressure", 0.6, 0.0]]}}, "tip": "The paper stays white in places"},
	{"name": "Blooms", "cat": "Watercolor", "brush_size": 30.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "opacity": 0.45, "wet": 0.7, "bleed": 0.6, "bloom": 1.0, "cloud": 0.6, "settle": 0.3, "grit_kind": 1}, "tip": "Water drops push the color away"},
	{"name": "Two Washes", "cat": "Watercolor", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "f59e0b", "pen_look": {"body": 8, "opacity": 0.6, "wet": 0.35, "bleed": 0.45, "twin": 1.0, "cloud": 0.4, "settle": 0.4, "grit_kind": 1}, "tip": "One color flows into the other"},
	{"name": "Detail Brush", "cat": "Watercolor", "brush_size": 5.0, "width_dynamics_mode": 20, "width_dynamics_strength": 0.9, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "opacity": 0.75, "wet": 0.5, "bleed": 0.2, "cloud": 0.3, "edge_len": 1.5}, "tip": "For fine lines and details"},
	{"name": "Fading Wash", "cat": "Watercolor", "brush_size": 28.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "opacity": 0.65, "wet": 0.3, "side": 0.95, "bleed": 0.35, "settle": 0.35, "grit_kind": 1}, "tip": "One wet edge, one that disappears"},
	{"name": "Ink Wash", "cat": "Watercolor", "brush_size": 16.0, "width_dynamics_mode": 20, "width_dynamics_strength": 1.0, "pen_look": {"body": 8, "opacity": 0.9, "wet": 0.35, "bleed": 0.25, "cloud": 0.35, "by": {"opacity": [["pressure", 0.9, 0.0]]}}, "tip": "Press lightly for a pale gray"},
	{"name": "Sky Wash", "cat": "Watercolor", "brush_size": 56.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "opacity": 0.4, "soft": 0.35, "bleed": 0.4, "cloud": 0.7, "tint": 1.0, "grad": [[0.0, "2f6db5"], [0.5, "8dbfe6"], [1.0, "f6d9b8"]], "by": {"tint": [["page_y", 1.0, 0.0]]}, "page_len": 700.0, "settle": 0.3, "grit_kind": 1}, "tip": "Blue at the top of the page, warm below"},
	{"name": "Coffee Stain", "cat": "Watercolor", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "opacity": 0.4, "wet": 1.0, "bleed": 0.5, "bloom": 0.6, "cloud": 0.6, "tint": 1.0, "grad": [[0.0, "6b4423"], [1.0, "a9713c"]], "by": {"tint": [["drift", 1.0, 0.0]]}}, "tip": "Brown rings and all"},
	{"name": "Galaxy Wash", "cat": "Watercolor", "brush_size": 40.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "opacity": 0.8, "bleed": 0.6, "cloud": 0.8, "soft": 0.3, "tint": 1.0, "grad": [[0.0, "0b1033"], [0.4, "3b1e6d"], [0.7, "b03a8c"], [1.0, "2b8fc9"]], "by": {"tint": [["drift", 1.0, 0.0]]}, "drift_len": 14.0, "more": [{"body": 2, "shape": 0, "size": 0.035, "gap": 3.0, "amount": 4, "scatter": 0.8, "size_rand": 0.9, "ink": "ffffff"}]}, "tip": "Night sky with stars"},
	{"name": "Smudge", "cat": "Mixing", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"pick": 1.0, "paint": 0.0, "drag": 7.0, "soft": 0.6, "opacity": 0.95}, "tip": "Smears what is already there"},
	{"name": "Blender", "cat": "Mixing", "brush_size": 12.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"pick": 1.0, "paint": 0.0, "drag": 3.0, "soft": 0.6, "tooth": 0.5, "grit_size": 0.8, "opacity": 0.7, "by": {"opacity": [["pressure", 0.7, 0.0]]}}, "tip": "For pencil and charcoal"},
	{"name": "Oil Mixer", "cat": "Mixing", "brush_size": 22.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 1, "count": 26, "thick": 2.0, "dry": 0.04, "pick": 0.9, "paint": 0.35, "drag": 10.0, "relief": 0.4, "val_rand": 0.08}, "tip": "Picks up wet paint and mixes it in"},
	{"name": "Wet Mixer", "cat": "Mixing", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "pick": 0.85, "paint": 0.4, "drag": 7.0, "opacity": 0.6, "bleed": 0.35, "soft": 0.3, "cloud": 0.4}, "tip": "Watercolor that mingles with others"},
	{"name": "Clean Water", "cat": "Mixing", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "pick": 1.0, "paint": 0.0, "drag": 14.0, "opacity": 0.6, "soft": 0.6, "bleed": 0.5, "cloud": 0.5}, "tip": "Pulls color out into a pale wash"},
	{"name": "Knife Mixer", "cat": "Mixing", "brush_size": 30.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.85, "nib_angle_deg": 60.0, "pen_look": {"body": 1, "count": 40, "thick": 1.7, "dry": 0.1, "pick": 1.0, "paint": 0.12, "drag": 26.0, "relief": 0.35}, "tip": "Drags long streaks of color"},
	{"name": "Soft Mixer", "cat": "Mixing", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"pick": 0.7, "paint": 0.6, "drag": 6.0, "soft": 1.0, "opacity": 0.5, "by": {"opacity": [["pressure", 0.8, 0.0]]}}, "tip": "An airbrush that blends as it goes"},
	{"name": "Brush Marker", "cat": "Markers", "brush_size": 9.0, "width_dynamics_mode": 20, "width_dynamics_strength": 0.9, "stroke_taper_mode": 5, "stroke_taper_strength": 0.5, "pen_look": {"opacity": 0.82, "wet": 0.12}, "tip": "A felt brush for lettering"},
	{"name": "Dried Out", "cat": "Markers", "brush_size": 13.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.4, "nib_angle_deg": 45.0, "pen_look": {"body": 1, "count": 34, "thick": 1.2, "dry": 0.45, "fray": 0.05, "tooth": 0.6, "grit_size": 1.2, "load": 60.0}, "tip": "Streaky, needs a new cap"},
	{"name": "Whiteboard", "cat": "Markers", "brush_size": 7.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"opacity": 0.88, "cloud": 0.0, "val_rand": 0.1, "tooth": 0.2, "grit_size": 0.6, "soft": 0.08}, "tip": "Slightly uneven on a smooth board"},
	{"name": "Poster Marker", "cat": "Markers", "brush_size": 20.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.8, "nib_angle_deg": 30.0, "pen_look": {"cap": 1, "opacity": 0.9, "wet": 0.2}, "tip": "A wide chisel tip"},
	{"name": "Blend Marker", "cat": "Markers", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.2, "pen_look": {"opacity": 0.35, "soft": 0.12, "wet": 0.15}, "tip": "Soft layers, for skin and shadows"},
	{"name": "Drip Marker", "cat": "Markers", "brush_size": 14.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"drip": 0.7, "drip_len": 7.0, "relief": 0.15}, "tip": "Mop marker, for tags"},
	{"name": "Spray Can", "cat": "Spray", "brush_size": 34.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 0, "gap": 0.5, "size": 0.05, "amount": 8, "scatter": 0.75, "size_rand": 0.7, "more": [{"soft": 1.0, "opacity": 0.35, "wide": 1.15, "under": 1}], "by": {"density": [["pressure", 0.7, 0.0]]}}, "tip": "Paint in the middle, specks around it"},
	{"name": "Fat Cap", "cat": "Spray", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"soft": 0.35, "opacity": 0.95, "drip": 0.35, "drip_len": 4.0, "more": [{"body": 2, "shape": 0, "gap": 0.6, "size": 0.035, "amount": 7, "scatter": 1.0, "size_rand": 0.7}]}, "tip": "Bold graffiti lines that drip"},
	{"name": "Skinny Cap", "cat": "Spray", "brush_size": 8.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"soft": 0.5, "opacity": 0.95, "more": [{"body": 2, "shape": 0, "gap": 0.7, "size": 0.08, "amount": 3, "scatter": 1.3, "size_rand": 0.8}]}, "tip": "Thin lines with mist"},
	{"name": "Spatter", "cat": "Spray", "brush_size": 36.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 14, "size": 0.07, "gap": 3.0, "amount": 8, "amount_rand": 0.6, "scatter": 1.1, "size_rand": 1.0, "turn_rand": 1.0}, "tip": "Fine drops all over"},
	{"name": "Grain Spray", "cat": "Spray", "brush_size": 50.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"soft": 1.0, "tooth": 1.0, "grit_size": 0.8, "opacity": 0.55, "by": {"opacity": [["pressure", 0.9, 0.0]]}}, "tip": "Shading that breaks up into grain"},
	{"name": "Stencil Edge", "cat": "Spray", "brush_size": 40.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"side": 1.0, "opacity": 0.8, "tooth": 0.6, "grit_size": 0.7}, "tip": "One sharp edge, as if sprayed past a mask"},
	{"name": "Ivy", "cat": "Nature", "brush_size": 7.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "light", "pen_look": {"body": 9, "sprout": 2.4, "grow": 2.0, "fork": 1, "tip": 1.5, "shape": 5, "mix": 0.8, "line": 0.22, "curl": 0.4, "chaos": 0.35}, "tip": "Climbs along your line"},
	{"name": "Fern", "cat": "Nature", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.8, "stroke_taper_mode": 2, "pen_look": {"body": 9, "sprout": 0.45, "grow": 2.6, "grow_turn": 55.0, "fork": 0, "tip": 0.9, "shape": 29, "line": 0.2, "curl": 0.35, "chaos": 0.08}, "tip": "One fine frond"},
	{"name": "Blossoms", "cat": "Nature", "brush_size": 7.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 9, "sprout": 3.2, "grow": 3.0, "fork": 1, "tip": 1.2, "shape": 16, "mix": 1.0, "line": 0.35, "curl": 0.15, "chaos": 0.7, "wiggle": 0.5, "wiggle_len": 8.0, "tint": 0.0, "grad": [[0.0, "5b4031"], [0.35, "6f4e3b"], [0.5, "f472b6"], [1.0, "fce7f3"]]}, "tip": "A twig in spring"},
	{"name": "Maple Branch", "cat": "Nature", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 9, "sprout": 2.6, "grow": 2.6, "fork": 1, "tip": 1.6, "shape": 22, "line": 0.3, "chaos": 0.6, "wiggle": 0.4, "tint": 0.5, "grad": [[0.0, "5b3a1e"], [0.45, "b45309"], [0.75, "dc2626"], [1.0, "facc15"]], "mix": 0.5, "by": {"tint": [["dab", 1.0, 0.0]]}}, "tip": "Maple leaves in warm colors"},
	{"name": "Pine Branch", "cat": "Nature", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "stroke_taper_mode": 2, "pen_look": {"body": 9, "sprout": 0.3, "grow": 1.6, "grow_turn": 45.0, "fork": 0, "line": 0.16, "curl": 0.1, "chaos": 0.25}, "tip": "Needles on both sides"},
	{"name": "Grass Tufts", "cat": "Nature", "brush_size": 12.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 9, "sprout": 0.4, "grow": 2.4, "grow_turn": 35.0, "follow": 0, "fork": 0, "line": 0.16, "curl": 0.25, "chaos": 0.5, "stem": 0, "val_rand": 0.2, "hue_rand": 0.04}, "tip": "Always grows upward"},
	{"name": "Tree Line", "cat": "Nature", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "light", "pen_look": {"body": 9, "sprout": 5.0, "grow": 4.5, "grow_turn": 10.0, "follow": 0, "fork": 2, "line": 0.35, "chaos": 0.5, "stem": 0, "tip": 1.6, "shape": 27, "mix": 1.0}, "tip": "Little trees side by side"},
	{"name": "Fir Forest", "cat": "Nature", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 28, "follow": 0, "turn": 90.0, "gap": 0.45, "size_rand": 0.6, "scatter": 0.25, "val_rand": 0.15}, "tip": "A wood on the horizon"},
	{"name": "Bare Tree", "cat": "Nature", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 9, "sprout": 7.0, "grow": 6.0, "grow_turn": 15.0, "follow": 0, "fork": 3, "line": 0.4, "chaos": 0.75, "stem": 0, "curl": 0.1}, "tip": "Winter branches"},
	{"name": "Roots", "cat": "Nature", "brush_size": 10.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "stroke_taper_mode": 2, "pen_look": {"body": 9, "sprout": 1.6, "grow": 4.5, "grow_turn": 30.0, "fork": 2, "line": 0.5, "chaos": 0.7, "curl": 0.4, "wiggle": 0.6, "wiggle_len": 6.0}, "tip": "Spread out and get thinner"},
	{"name": "Coral", "cat": "Nature", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 9, "sprout": 1.8, "grow": 2.8, "fork": 2, "grow_turn": 60.0, "line": 0.6, "chaos": 0.4, "curl": -0.2, "tip": 0.4, "shape": 0}, "tip": "Branches with round ends"},
	{"name": "Seaweed", "cat": "Nature", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 9, "sprout": 1.2, "grow": 4.0, "grow_turn": 25.0, "follow": 0, "fork": 0, "line": 0.4, "curl": 0.7, "chaos": 0.4, "stem": 0, "val_rand": 0.15}, "tip": "Sways upward"},
	{"name": "Lightning", "cat": "Nature", "brush_size": 5.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 9, "sprout": 4.5, "grow": 6.0, "grow_turn": 35.0, "fork": 2, "line": 0.35, "curl": 0.0, "chaos": 1.0, "wiggle": 1.4, "wiggle_len": 3.0, "more": [{"soft": 1.0, "wide": 4.0, "opacity": 0.4, "under": 1, "wiggle": 0.35, "wiggle_len": 3.0}]}, "tip": "Sparks in every direction"},
	{"name": "Cracks", "cat": "Nature", "brush_size": 4.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "stroke_taper_mode": 5, "pen_look": {"body": 9, "sprout": 3.0, "grow": 5.0, "grow_turn": 60.0, "fork": 2, "line": 0.5, "curl": 0.0, "chaos": 0.9, "wiggle": 1.0, "wiggle_len": 2.5}, "tip": "Broken glass or dry earth"},
	{"name": "Frost", "cat": "Nature", "brush_size": 7.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 9, "sprout": 0.8, "grow": 3.4, "grow_turn": 60.0, "fork": 1, "line": 0.18, "curl": 0.0, "chaos": 0.12}, "tip": "Ice on a window"},
	{"name": "Clouds", "cat": "Nature", "brush_size": 36.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 27, "follow": 0, "gap": 0.45, "size_rand": 0.5, "scatter": 0.35, "opacity": 0.3, "soft": 0.5, "flip": 1}, "tip": "Soft and layered"},
	{"name": "Rain", "cat": "Nature", "brush_size": 34.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 18, "follow": 0, "turn": 15.0, "size": 0.45, "squash": 0.35, "gap": 0.7, "amount": 3, "scatter": 1.4, "size_rand": 0.7, "opacity": 0.6}, "tip": "Falls at a slant"},
	{"name": "Birds", "cat": "Nature", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 24, "follow": 0, "gap": 2.6, "scatter": 1.6, "size_rand": 0.55, "turn_rand": 0.06}, "tip": "A flock far away"},
	{"name": "Butterflies", "cat": "Nature", "brush_size": 20.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "f59e0b", "pen_look": {"body": 2, "shape": 25, "gap": 2.0, "scatter": 1.0, "size_rand": 0.5, "turn_rand": 0.5, "mix": 1.0}, "tip": "In both colors"},
	{"name": "Fish", "cat": "Nature", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 30, "gap": 1.7, "scatter": 1.0, "size_rand": 0.5, "mix": 0.8}, "tip": "They swim along your line"},
	{"name": "Petals", "cat": "Nature", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 21, "gap": 1.0, "amount": 2, "scatter": 1.3, "size_rand": 0.6, "turn_rand": 1.0, "opacity": 0.85, "val_rand": 0.12, "hue_rand": 0.02}, "tip": "Blown by the wind"},
	{"name": "Feathers", "cat": "Nature", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 23, "gap": 1.1, "scatter": 0.8, "size_rand": 0.5, "turn_rand": 0.6}, "tip": "Light and loose"},
	{"name": "Moss", "cat": "Nature", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 34, "size": 0.8, "gap": 0.4, "scatter": 0.6, "size_rand": 0.5, "turn_rand": 1.0, "val_rand": 0.22, "hue_rand": 0.05, "opacity": 0.85}, "tip": "Small clumps in many greens"},
	{"name": "Sea Sponge", "cat": "Texture", "brush_size": 40.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 34, "size": 1.0, "gap": 0.45, "turn_rand": 1.0, "scatter": 0.25, "size_rand": 0.3, "opacity": 0.6, "val_rand": 0.08}, "tip": "Dab for walls, trees and stone"},
	{"name": "Stone", "cat": "Texture", "brush_size": 44.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"tooth": 1.0, "grit_kind": 1, "grit_size": 3.5, "val_rand": 0.08, "edge": 0.15, "edge_len": 1.0, "opacity": 0.8, "by": {"opacity": [["pressure", 0.7, 0.0]]}}, "tip": "Large, rough grain"},
	{"name": "Linen", "cat": "Texture", "brush_size": 40.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"tooth": 1.0, "grit_kind": 2, "grit_size": 2.4, "opacity": 0.85, "by": {"opacity": [["pressure", 0.7, 0.0]]}}, "tip": "Woven cloth"},
	{"name": "Washi Paper", "cat": "Texture", "brush_size": 40.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"tooth": 1.0, "grit_kind": 3, "grit_size": 2.0, "opacity": 0.7, "by": {"opacity": [["pressure", 0.7, 0.0]]}}, "tip": "Long fibers of handmade paper"},
	{"name": "Rubbing", "cat": "Texture", "brush_size": 46.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"tooth": 1.0, "grit_kind": 0, "grit_size": 4.0, "side": 0.4, "opacity": 0.8, "by": {"opacity": [["pressure", 0.8, 0.0]]}}, "tip": "Like rubbing a pencil over a coin"},
	{"name": "Bristle Prints", "cat": "Texture", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 32, "gap": 0.8, "size_rand": 0.25, "turn_rand": 0.1, "opacity": 0.8, "flip": 1}, "tip": "Pressed on, not dragged"},
	{"name": "Plaster", "cat": "Texture", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 33, "gap": 0.3, "size": 1.1, "turn_rand": 1.0, "size_rand": 0.4, "val_rand": 0.16, "scatter": 0.2, "tooth": 0.4, "grit_kind": 1}, "tip": "Rough patches on top of each other"},
	{"name": "Rust", "cat": "Texture", "brush_size": 34.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 33, "gap": 0.25, "size": 0.7, "amount": 2, "scatter": 0.6, "turn_rand": 1.0, "size_rand": 0.7, "tooth": 0.7, "grit_kind": 1, "grit_size": 1.4, "tint": 1.0, "grad": [[0.0, "3f2415"], [0.4, "8c3f16"], [0.75, "c4622d"], [1.0, "d99a5b"]], "by": {"tint": [["dab", 1.0, 0.0]]}}, "tip": "Old iron in brown and orange"},
	{"name": "Wood Grain", "cat": "Texture", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 1, "count": 26, "thick": 1.3, "dry": 0.15, "fray": 0.8, "tint": 1.0, "grad": [[0.0, "5c3a1e"], [0.5, "9a6a3a"], [1.0, "c89b63"]], "val_rand": 0.25, "wiggle": 0.25, "wiggle_len": 14.0, "by": {"tint": [["dab", 1.0, 0.0]]}}, "tip": "Boards, one stroke each"},
	{"name": "Fur Coat", "cat": "Texture", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 9, "sprout": 0.15, "grow": 1.0, "grow_turn": 25.0, "fork": 0, "line": 0.09, "curl": 0.3, "chaos": 0.45, "stem": 0, "val_rand": 0.3, "more": [{"body": 9, "sprout": 0.15, "grow": 0.9, "grow_turn": 15.0, "fork": 0, "line": 0.09, "curl": -0.2, "chaos": 0.5, "stem": 0, "val_rand": 0.3}]}, "tip": "Hair along the line"},
	{"name": "North Lights", "cat": "Glow", "brush_size": 60.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"side": 1.0, "opacity": 0.55, "tint": 1.0, "grad": [[0.0, "34d399"], [0.5, "22d3ee"], [1.0, "a78bfa"]], "by": {"tint": [["drift", 1.0, 0.0]], "opacity": [["repeat", 0.5, 0.0]]}, "beat_len": 3.0}, "tip": "Best on a dark page"},
	{"name": "Fireflies", "cat": "Glow", "brush_size": 22.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 0, "size": 0.32, "gap": 2.2, "amount": 2, "scatter": 1.4, "size_rand": 0.8, "soft": 1.0, "tint": 1.0, "grad": [[0.0, "fef9c3"], [1.0, "facc15"]], "more": [{"body": 2, "shape": 0, "size": 0.06, "gap": 2.2, "amount": 2, "scatter": 1.4, "ink": "ffffff"}]}, "tip": "Small lights in the dark"},
	{"name": "Embers", "cat": "Glow", "brush_size": 20.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 15, "size": 0.14, "gap": 1.0, "amount": 4, "scatter": 1.5, "size_rand": 0.9, "turn_rand": 1.0, "tint": 1.0, "grad": [[0.0, "7f1d1d"], [0.5, "f97316"], [1.0, "fef3c7"]], "by": {"tint": [["dab", 1.0, 0.0]]}, "more": [{"soft": 1.0, "wide": 1.6, "opacity": 0.25, "ink": "f97316", "under": 1}]}, "tip": "Sparks above a fire"},
	{"name": "Comet", "cat": "Glow", "brush_size": 14.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "stroke_taper_mode": 3, "pen_look": {"soft": 0.6, "opacity": 1.0, "tint": 1.0, "grad": [[0.0, "ffffff"], [0.35, "67e8f9"], [1.0, "3b82f6"]], "glow": 1.2, "by": {"opacity": [["fade", -1.0, 0.0]], "tint": [["fade", 1.0, 0.0]]}, "fade_len": 26.0}, "tip": "A bright head and a fading tail"},
	{"name": "Aurora Ribbon", "cat": "Colorful", "brush_size": 22.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"twin": 1.0, "soft": 0.3, "opacity": 0.85, "tint": 0.0, "grad": [[0.0, "14b8a6"], [0.35, "6366f1"], [0.7, "ec4899"], [1.0, "f59e0b"]]}, "tip": "Four colors side by side"},
	{"name": "Toothpaste", "cat": "Colorful", "brush_size": 14.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"relief": 0.7, "twin": 1.0, "tint": 0.0, "grad": [[0.0, "e11d48"], [0.28, "e11d48"], [0.34, "ffffff"], [0.66, "ffffff"], [0.72, "2563eb"], [1.0, "2563eb"]], "blob": 0.2}, "tip": "Striped and round"},
	{"name": "Puffy Paint", "cat": "Colorful", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"relief": 1.0, "blob": 0.4, "shadow": 0.2}, "tip": "Stands out from the page"},
	{"name": "Copper", "cat": "Colorful", "brush_size": 10.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"twin": 1.0, "tint": 0.0, "grad": [[0.0, "5a2a14"], [0.3, "b5653a"], [0.45, "ffd9bf"], [0.6, "c9784a"], [1.0, "4a2010"]]}, "tip": "A polished wire"},
	{"name": "Lava", "cat": "Colorful", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "opacity": 0.95, "bleed": 0.5, "cloud": 0.5, "across": 1.0, "tint": 0.0, "grad": [[0.0, "fff3b0"], [0.35, "ff8800"], [0.7, "d00000"], [1.0, "2b0a0a"]]}, "tip": "Hot inside, dark crust"},
	{"name": "Oil Slick", "cat": "Colorful", "brush_size": 22.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "opacity": 0.8, "bleed": 0.4, "cloud": 0.6, "twin": 1.0, "tint": 0.6, "grad": [[0.0, "1e1b4b"], [0.25, "7c3aed"], [0.5, "06b6d4"], [0.75, "84cc16"], [1.0, "f472b6"]], "by": {"tint": [["drift", 1.0, 0.0]]}}, "tip": "Shimmers like petrol on water"},
	{"name": "Watermelon", "cat": "Colorful", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"twin": 1.0, "tint": 0.0, "grad": [[0.0, "ef4444"], [0.7, "f87171"], [0.78, "fef2f2"], [0.86, "4ade80"], [1.0, "166534"]], "more": [{"body": 2, "shape": 7, "size": 0.12, "gap": 4.5, "offset": -0.2, "ink": "1f1007"}]}, "tip": "With seeds"},
	{"name": "Candy Stripes", "cat": "Colorful", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"relief": 0.5, "more": [{"body": 3, "tile": 13, "ink": "ffffff", "line": 0.3, "tile_h": 1.0}]}, "tip": "A sugar stick in your color"},
	{"name": "Rope", "cat": "Patterns", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 24, "line": 0.1}, "tip": "Twisted and strong"},
	{"name": "Greek Key", "cat": "Patterns", "brush_size": 14.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 25, "line": 0.1}, "tip": "An old border"},
	{"name": "Lace", "cat": "Patterns", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 26, "line": 0.06}, "tip": "For cards and frames"},
	{"name": "Staff Lines", "cat": "Patterns", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 27, "line": 0.025}, "tip": "Five lines for music notes"},
	{"name": "Film Strip", "cat": "Patterns", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 28, "line": 0.06}, "tip": "For storyboards"},
	{"name": "Wave Border", "cat": "Patterns", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 29, "line": 0.07}, "tip": "Rows of small waves"},
	{"name": "Scribble", "cat": "Sketching", "brush_size": 14.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 4, "line": 0.08, "wiggle": 1.2, "wiggle_len": 2.4, "edge": 0.4, "tooth": 0.6, "grit_size": 0.7, "more": [{"wide": 0.09, "wiggle": 2.0, "wiggle_len": 20.0, "tooth": 0.6, "grit_size": 0.7, "opacity": 0.9}]}, "tip": "Messy on purpose"},
	{"name": "Gesture", "cat": "Sketching", "brush_size": 10.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.8, "stroke_taper_mode": 5, "pen_look": {"body": 1, "count": 9, "thick": 0.35, "dry": 0.1, "spread": 1.1, "fray": 0.7, "tooth": 0.8, "grit_size": 0.8, "opacity": 0.8}, "tip": "Several loose lines at once"},
	{"name": "Hatching Pen", "cat": "Sketching", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 7, "hatch_gap": 0.14, "line": 0.07, "edge": 0.5, "tooth": 0.8, "grit_size": 0.7, "opacity": 0.85, "by": {"opacity": [["pressure", 0.7, 0.0]]}}, "tip": "Pencil hatching that follows your hand"},
]


## Ready-made highlighters: [name, look].
const HL_STYLES := [
	["Even", {}], ["Chisel", {"body": 2, "shape": 1, "gap": 0.08, "squash": 0.3, "follow": 0, "turn": 60.0}], ["Flat Ends", {"cap": 1}],
	["Streaky", {"body": 1, "count": 14, "dry": 0.25, "thick": 1.6, "fray": 0.1}], ["Dry", {"body": 1, "count": 12, "dry": 0.6, "thick": 1.3, "fray": 0.2}], ["Watercolor", {"edge": 0.35, "edge_len": 1.4, "pulse": 0.4, "pulse_len": 5.0}],
	["Crayon", {"paper": 0.65, "paper_size": 0.2, "edge": 0.3}], ["Spray", {"body": 2, "shape": 0, "size": 0.08, "gap": 1.2, "amount": 12, "scatter": 0.8, "size_rand": 0.6}], ["Hatched", {"body": 7, "hatch_gap": 0.3, "line": 0.3}],
]


static var _style_looks := PackedInt64Array()


## Which ready-made pen these settings are, or -1.
static func style_of(c: Object) -> int:
	if _style_looks.is_empty():
		for st: Dictionary in STYLES:
			_style_looks.append(Brush.tidy(st.get("pen_look", {})).hash())
	var look := (c.get("pen_look") as Dictionary).hash()
	for i in STYLES.size():
		if _style_looks[i] != look:
			continue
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
			t = smoothstep(0.05, 0.85, speed_px / Tuning.speed_full)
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


## The curve drawn by hand: its height at pressures of 0, 25, 50, 75 and 100 %.
static var own_points: Array = [0.0, 0.25, 0.5, 0.75, 1.0]


static func own_curve(p: float) -> float:
	var n := own_points.size() - 1
	var x := clampf(p, 0.0, 1.0) * n
	var i := mini(int(x), n - 1)
	var a := float(own_points[i])
	var b := float(own_points[i + 1])
	return clampf(cubic_interpolate(a, b, float(own_points[maxi(0, i - 1)]), float(own_points[mini(n, i + 2)]), x - i), 0.0, 1.0)


## What can change the width in the Own Mix: [name, hint]. From -1 (thinner) over 0 (nothing) to 1.
const MIX := {
	"pressure": ["Pressure", "Press harder for more"],
	"speed": ["Speed", "Faster for more"],
	"tilt": ["Tilt", "Lay the pen down for more"],
	"nib": ["Direction", "Depends on the direction, like a flat nib. Set the angle below."],
	"down": ["Downstrokes", "Down for more, up for less"],
	"bend": ["Curves", "More in tight curves"],
	"grow": ["Length", "More the longer the stroke"],
	"random": ["Randomness", "Changes by itself"],
}
const MIX_START := {"pressure": 0.7}


static func own_mix(mix: Dictionary, p: float, speed_t: float, tilt: float, across: float, down: float, bend: float, dist_px: float) -> float:
	var m := 1.0
	for k: String in mix:
		var f := float(mix[k])
		if absf(f) < 0.01 or not MIX.has(k):
			continue
		var x := 0.5
		match k:
			"pressure": x = p
			"speed": x = smoothstep(0.0, 1.0, speed_t)
			"tilt": x = tilt
			"nib": x = across
			"down": x = down
			"bend": x = bend
			"grow": x = 1.0 - exp(-dist_px / 260.0)
			"random": x = 0.5 + 0.5 * _grain(dist_px * 0.35)
		if f < 0.0:
			x = 1.0 - x
		m *= lerpf(1.0, lerpf(0.12, 1.7 if k != "pressure" else 1.35, x), absf(f))
	return clampf(m, 0.06, 4.0)


static func map_pressure(raw_p: float, curve: int) -> float:
	if raw_p <= 0.0:
		return 0.5
	var p := clampf((raw_p - Tuning.pressure_from) / maxf(0.05, Tuning.pressure_to - Tuning.pressure_from), 0.0, 1.0)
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
		PressureCurve.CUSTOM:
			return own_curve(p)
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


# One pass of a moving average whose window closes toward the ends, so they stay put. v may be the
# end of a longer row that starts `first` values earlier.
static func _soften(v: PackedFloat32Array, r: int, first := 0) -> PackedFloat32Array:
	var n := v.size()
	var sum := PackedFloat64Array()
	sum.resize(n + 1)
	for i in n:
		sum[i + 1] = sum[i] + v[i]
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var k := mini(r, mini(first + i, n - 1 - i))
		k = mini(k, i)
		out[i] = (sum[i + k + 1] - sum[i - k]) / (2 * k + 1)
	return out


# The clean-up of a freehand stroke: it takes the tiny corners of the pen's sampling out of the
# line and lets its width flow. How strong it is goes from 0 (off) over 0.5 (usual) to 1.

## How many times the line is gone over.
static func fair_passes(strength: float) -> int:
	return maxi(1, roundi(12.0 * strength * strength)) if strength > 0.01 else 0


## How many points it reaches to each side when it evens out widths, 0 for not at all.
static func fair_radius(pts: PackedVector2Array, reach_px: float, world_px: float) -> int:
	if pts.size() < 5 or reach_px < 0.01:
		return 0
	var step := 0.05
	for i in mini(pts.size() - 1, 6):
		step = maxf(step, pts[i].distance_to(pts[i + 1]) / world_px)
	return clampi(roundi(reach_px * 0.6 / step), 1, 60)


## The points at the end that can still move while a stroke grows. All before them are final.
static func fair_lag(r: int, passes: int) -> int:
	return maxi(2 * r, 2 * passes + 1 if passes > 0 else 0)


## Cleans up the end of a stroke that is still being drawn. p and w are its points from number `first` to its
## current end. Returns [points, widths] from number `from` on. Points further than fair_lag() from
## the end come out exactly as they will in the finished stroke. No point moves by more than `most`.
static func fair_tail(p: PackedVector2Array, w: PackedFloat32Array, first: int, from: int, r: int, passes: int, most: float) -> Array:
	var m := p.size()
	var skip := from - first
	if first + m < 5:
		return [p.slice(skip), w.slice(skip)]
	if r > 0:
		w = _soften(_soften(w, r, first), r, first)
	if passes > 0:
		var out := p.duplicate()
		var lo := maxi(1, skip - 2 * passes)
		for k in passes:
			var src := out.duplicate()
			for i in range(lo, m - 1):
				if i > 1 and first + i > 1 and i < m - 2:
					out[i] = (src[i - 2] + src[i + 2]) * 0.12 + (src[i - 1] + src[i + 1]) * 0.24 + src[i] * 0.28
				else:
					out[i] = (src[i - 1] + src[i + 1]) * 0.25 + src[i] * 0.5
		for i in range(maxi(1, skip), m - 1):
			out[i] = p[i] + (out[i] - p[i]).limit_length(most)
		p = out
	return [p.slice(skip), w.slice(skip)]


## Evens out the colors of a finished stroke.
static func fair_tones(s: Stroke, reach_px: float, world_px: float) -> void:
	var step := 0.05
	for i in mini(s.points.size() - 1, 6):
		step = maxf(step, s.points[i].distance_to(s.points[i + 1]) / world_px)
	_fair_tones(s, reach_px, step)


static func _fair_tones(s: Stroke, reach_px: float, step: float) -> void:
	var n := s.points.size()
	if n < 5:
		return
	if s.tone_kind == Stroke.TONE_BLEND and s.tones.size() == n:
		var t := PackedFloat32Array()
		t.resize(n)
		for i in n:
			t[i] = s.tones[i]
		var r := clampi(roundi(maxf(8.0, reach_px) / step), 1, 60)
		t = _soften(_soften(t, r), r)
		for i in n:
			s.tones[i] = clampi(roundi(t[i]), 0, 255)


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
	has_roll: bool = false,
	mix := {}
) -> float:
	var s := clampf(strength, 0.0, 1.0)
	if s <= 0.005:
		return base_width

	var p := clampf(pressure, 0.0, 1.0)
	var eff_min := clampf(min_scale, 0.05, 0.95)
	var speed_t := clampf(speed_px / Tuning.speed_full, 0.0, 1.0)
	var mult := 1.0
	tilt *= Tuning.tilt_gain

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
		Mode.OWN_MIX:
			var turned := deg_to_rad(nib_angle_deg) + (roll_rad if has_roll else 0.0)
			mult = own_mix(mix, lerpf(eff_min, 1.0, p) if (use_pressure and has_pressure) else 0.7, speed_t, clampf(tilt.length(), 0.0, 1.0),
				absf(sin(stroke_angle - turned)), smoothstep(-0.4, 0.9, sin(stroke_angle)), clampf(curvature * 18.0, 0.0, 1.0), distance_px)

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

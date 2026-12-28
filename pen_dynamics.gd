class_name PenDynamics
extends RefCounted

const Tuning := preload("res://tuning.gd")
const Curves := preload("res://curves.gd")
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

const STYLE_CATS := ["Writing", "Calligraphy", "Ink", "Pencils", "Colored Pencils", "Charcoal", "Paint", "Watercolor", "Mixing", "Markers", "Spray", "Sketching", "Webs", "Threads", "Lines", "Nature", "Texture", "Digital", "Glow", "Colorful", "Craft", "Patterns"]
const STYLES := [
	{"name": "Fineliner", "cat": "Writing", "brush_size": 1.6, "width_dynamics_mode": 18, "width_dynamics_strength": 0.3, "tip": "Thin and even, for notes"},
	{"name": "Small Notes", "cat": "Writing", "brush_size": 1.3, "width_dynamics_mode": 11, "width_dynamics_strength": 0.7, "tip": "Keeps small letters readable"},
	{"name": "Steady Line", "cat": "Lines", "brush_size": 2.2, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "smoothing": 0.9, "tip": "Steadies your hand, for diagrams"},
	{"name": "Dashed", "cat": "Lines", "brush_size": 2.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "line_dashed": true, "tip": "Hidden edges, cut lines and guides"},
	{"name": "Filled Area", "cat": "Lines", "brush_size": 2.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_fill_enabled": true, "fill_opacity": 0.25, "tip": "Fills what you draw around"},
	{"name": "Calligraphy", "cat": "Calligraphy", "brush_size": 6.0, "width_dynamics_mode": 5, "nib_angle_deg": 45.0, "tip": "A broad nib held at 45°"},
	{"name": "Copperplate", "cat": "Calligraphy", "brush_size": 4.0, "width_dynamics_mode": 9, "pressure_curve_mode": 4, "stroke_taper_mode": 1, "tip": "Thin up, bold down"},
	{"name": "Quill", "cat": "Calligraphy", "brush_size": 4.0, "width_dynamics_mode": 23, "pen_look": {"edge": 0.2, "edge_len": 0.9}, "tip": "Old letters, a little uneven"},
	{"name": "Comic", "cat": "Ink", "brush_size": 5.0, "width_dynamics_mode": 14, "pen_look": {"cap": 2}, "tip": "Bold with pointed ends"},
	{"name": "Two-Tone", "cat": "Lines", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"core": 0.4}, "tip": "A second color in the middle"},
	{"name": "Shadow", "cat": "Lines", "brush_size": 7.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"shadow": 0.8}, "tip": "Lifts off the page"},
	{"name": "Outline", "cat": "Lines", "brush_size": 11.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 4, "line": 0.13}, "tip": "Open letters"},
	{"name": "Rake", "cat": "Lines", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 1, "count": 5, "dry": 0.0, "thick": 0.45, "fray": 0.0}, "tip": "Several lines at once"},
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
	{"name": "Chain", "cat": "Patterns", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 6, "line": 0.14}, "tip": "Links"},
	{"name": "Stitches", "cat": "Patterns", "brush_size": 8.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 10, "line": 0.16}, "tip": "Cross-stitch"},
	{"name": "Barbed Wire", "cat": "Patterns", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 14, "line": 0.1}, "tip": "For frames"},
	{"name": "Vine", "cat": "Nature", "brush_size": 17.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 15, "line": 0.09}, "tip": "With leaves"},
	{"name": "Feather", "cat": "Patterns", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 23, "line": 0.1}, "tip": "For frames"},
	{"name": "Stars", "cat": "Patterns", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 4, "gap": 1.4, "model": 0.7}, "tip": "A row of stars"},
	{"name": "Hearts", "cat": "Patterns", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 5, "gap": 1.3, "follow": 0, "model": 0.7, "shadow": 0.12}, "tip": "A row of hearts"},
	{"name": "Flowers", "cat": "Patterns", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 16, "gap": 1.3, "turn_rand": 0.4, "model": 0.7, "shadow": 0.12}, "tip": "A row of flowers"},
	{"name": "Leaves", "cat": "Nature", "brush_size": 19.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 6, "gap": 0.7, "turn": 35.0, "turn_rand": 0.35, "scatter": 0.5, "size_rand": 0.4, "mix": 0.6, "model": 0.65, "shadow": 0.12, "hue_rand": 0.025, "val_rand": 0.1}, "tip": "Falling leaves"},
	{"name": "Confetti", "cat": "Patterns", "brush_size": 20.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 1, "size": 0.35, "gap": 1.6, "amount": 3, "scatter": 1.0, "turn_rand": 1.0, "mix": 1.0, "squash": 0.6, "model": 0.7}, "tip": "In both colors"},
	{"name": "Snow", "cat": "Nature", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 17, "size": 0.7, "gap": 1.6, "scatter": 1.0, "turn_rand": 1.0, "size_rand": 0.6}, "tip": "Scattered flakes"},
	{"name": "Sparkles", "cat": "Patterns", "brush_size": 20.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 19, "size": 0.8, "gap": 1.3, "scatter": 0.9, "size_rand": 0.8, "follow": 0}, "tip": "Scattered sparks"},
	{"name": "Bubbles", "cat": "Patterns", "brush_size": 20.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 12, "size": 0.8, "gap": 1.1, "scatter": 0.6, "size_rand": 0.8, "line": 0.1, "model": 0.7}, "tip": "Rings of any size"},
	{"name": "Ribbon", "cat": "Colorful", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 5}, "tip": "A band that shows its other side"},
	{"name": "Foliage", "cat": "Nature", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 6, "size": 0.6, "gap": 0.35, "amount": 3, "scatter": 1.0, "size_rand": 0.5, "turn_rand": 1.0, "mix": 0.8, "model": 0.65, "shadow": 0.12, "hue_rand": 0.025, "val_rand": 0.1}, "tip": "For trees and bushes"},
	{"name": "Grass", "cat": "Nature", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 6, "size": 1.2, "gap": 0.16, "squash": 0.25, "follow": 0, "turn": 90.0, "turn_rand": 0.12, "size_rand": 0.6, "mix": 0.7, "model": 0.65, "hue_rand": 0.025, "val_rand": 0.1}, "tip": "Blades that grow upward"},
	{"name": "Shading", "cat": "Sketching", "brush_size": 22.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "pen_look": {"body": 7, "hatch_gap": 0.2, "edge": 0.4, "line": 0.12}, "tip": "Slanted lines for shadows"},
	{"name": "Cross-Hatching", "cat": "Sketching", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "pen_look": {"body": 7, "hatch_gap": 0.24, "cross": 1, "edge": 0.4, "line": 0.12}, "tip": "Darker shadows"},
	{"name": "Neon", "cat": "Glow", "brush_size": 5.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"more": [{"soft": 1.0, "wide": 4.0, "opacity": 0.55, "under": 1}, {"wide": 0.4, "ink": "ffffff", "soft": 0.4}]}, "tip": "A glowing tube"},
	{"name": "Light Trail", "cat": "Glow", "brush_size": 5.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "stroke_taper_mode": 2, "pen_look": {"glow": 2.0, "tint": 1.0, "grad": [[0.0, "ffffff"], [0.4, "1"], [1.0, "2"]], "by": {"tint": [["fade", 1.0, 0.0]]}, "fade_len": 60.0}, "tip": "Starts white hot and cools down"},
	{"name": "Sunset", "cat": "Colorful", "brush_size": 10.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "pen_look": {"tint": 1.0, "grad": [[0.0, "2b1055"], [0.35, "d53369"], [0.7, "ff8a3d"], [1.0, "ffe29a"]], "by": {"tint": [["fade", 1.0, 0.0]]}, "fade_len": 60.0}, "tip": "Changes color along the line"},
	{"name": "Rainbow Page", "cat": "Colorful", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"tint": 1.0, "grad": [[0.0, "e53935"], [0.2, "fb8c00"], [0.4, "fdd835"], [0.6, "43a047"], [0.8, "1e88e5"], [1.0, "8e24aa"]], "by": {"tint": [["page_x", 1.0, 0.0]]}, "page_len": 900.0}, "tip": "The color depends on where you draw"},
	{"name": "Gold", "cat": "Colorful", "brush_size": 9.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "pen_look": {"tint": 1.0, "grad": [[0.0, "6b4f12"], [0.3, "d4af37"], [0.5, "fff6c8"], [0.7, "d4af37"], [1.0, "6b4f12"]], "by": {"tint": [["repeat", 1.0, 0.0]]}, "beat_len": 14.0, "shadow": 0.25}, "tip": "Shiny metal"},
	{"name": "Speed Heat", "cat": "Colorful", "brush_size": 7.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"tint": 1.0, "grad": [[0.0, "000080"], [0.25, "00b7ff"], [0.5, "5dff5d"], [0.75, "ffd500"], [1.0, "d00000"]], "by": {"tint": [["speed", 1.0, 0.0]]}}, "tip": "Blue when slow, red when fast"},
	{"name": "Autumn", "cat": "Nature", "brush_size": 22.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 6, "size": 0.8, "gap": 0.45, "amount": 2, "scatter": 1.0, "size_rand": 0.5, "turn_rand": 1.0, "tint": 1.0, "grad": [[0.0, "7f1d1d"], [0.4, "c2410c"], [0.75, "f59e0b"], [1.0, "a3a635"]], "by": {"tint": [["dab", 1.0, 0.0]]}, "model": 0.65, "shadow": 0.12}, "tip": "Leaves in many colors"},
	{"name": "New Color", "cat": "Colorful", "brush_size": 4.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "pen_look": {"hue_each": 0.5, "val_each": 0.1}, "tip": "Every stroke gets its own"},
	{"name": "Sticker Line", "cat": "Lines", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "dark", "pen_look": {"halo": 0.4, "shadow": 0.4}, "tip": "With a border and a shadow"},
	{"name": "Halftone", "cat": "Patterns", "brush_size": 20.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 0, "snap": 1, "gap": 0.24, "size": 0.2, "press": 0.0, "by": {"size": [["pressure", 0.8, 0.0]]}}, "tip": "Comic dots, bigger with pressure"},
	{"name": "Woodcut", "cat": "Ink", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.8, "pen_look": {"cap": 2, "edge": 0.35, "edge_len": 1.2, "tooth": 0.4, "grit_kind": 3, "grit_size": 0.6, "opacity": 0.97}, "tip": "Carved edges and printed ink"},
	{"name": "Ivy", "cat": "Nature", "brush_size": 7.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "light", "pen_look": {"body": 9, "sprout": 2.4, "grow": 2.0, "fork": 1, "tip": 1.5, "shape": 5, "mix": 0.8, "line": 0.22, "curl": 0.4, "chaos": 0.35, "model": 0.65}, "tip": "Climbs along your line"},
	{"name": "Blossoms", "cat": "Nature", "brush_size": 7.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 9, "sprout": 3.2, "grow": 3.0, "fork": 1, "tip": 1.2, "shape": 16, "mix": 1.0, "line": 0.35, "curl": 0.15, "chaos": 0.7, "wiggle": 0.5, "wiggle_len": 8.0, "tint": 0.0, "grad": [[0.0, "5b4031"], [0.35, "6f4e3b"], [0.5, "f472b6"], [1.0, "fce7f3"]], "model": 0.65}, "tip": "A twig in spring"},
	{"name": "Maple Branch", "cat": "Nature", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 9, "sprout": 2.6, "grow": 2.6, "fork": 1, "tip": 1.6, "shape": 22, "line": 0.3, "chaos": 0.6, "wiggle": 0.4, "tint": 0.5, "grad": [[0.0, "5b3a1e"], [0.45, "b45309"], [0.75, "dc2626"], [1.0, "facc15"]], "mix": 0.5, "by": {"tint": [["dab", 1.0, 0.0]]}, "model": 0.65}, "tip": "Maple leaves in warm colors"},
	{"name": "Pine Branch", "cat": "Nature", "brush_size": 14.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "stroke_taper_mode": 2, "pen_look": {"body": 9, "sprout": 0.3, "grow": 1.6, "grow_turn": 45.0, "fork": 0, "line": 0.16, "curl": 0.1, "chaos": 0.25, "model": 0.65}, "tip": "Needles on both sides"},
	{"name": "Grass Tufts", "cat": "Nature", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 9, "sprout": 0.4, "grow": 2.4, "grow_turn": 35.0, "follow": 0, "fork": 0, "line": 0.16, "curl": 0.25, "chaos": 0.5, "stem": 0, "val_rand": 0.1, "hue_rand": 0.025, "model": 0.65}, "tip": "Always grows upward"},
	{"name": "Tree Line", "cat": "Nature", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "light", "pen_look": {"body": 9, "sprout": 5.0, "grow": 4.5, "grow_turn": 10.0, "follow": 0, "fork": 2, "line": 0.35, "chaos": 0.5, "stem": 0, "tip": 1.6, "shape": 27, "mix": 1.0, "model": 0.65}, "tip": "Little trees side by side"},
	{"name": "Fir Forest", "cat": "Nature", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 28, "follow": 0, "turn": 90.0, "gap": 0.45, "size_rand": 0.6, "scatter": 0.25, "val_rand": 0.1, "model": 0.65, "hue_rand": 0.025}, "tip": "A wood on the horizon"},
	{"name": "Bare Tree", "cat": "Nature", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 9, "sprout": 7.0, "grow": 6.0, "grow_turn": 15.0, "follow": 0, "fork": 3, "line": 0.4, "chaos": 0.75, "stem": 0, "curl": 0.1}, "tip": "Winter branches"},
	{"name": "Roots", "cat": "Nature", "brush_size": 10.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "stroke_taper_mode": 2, "pen_look": {"body": 9, "sprout": 1.6, "grow": 4.5, "grow_turn": 30.0, "fork": 2, "line": 0.5, "chaos": 0.7, "curl": 0.4, "wiggle": 0.6, "wiggle_len": 6.0}, "tip": "Spread out and get thinner"},
	{"name": "Coral", "cat": "Nature", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 9, "sprout": 1.8, "grow": 2.8, "fork": 2, "grow_turn": 60.0, "line": 0.6, "chaos": 0.4, "curl": -0.2, "tip": 0.4, "shape": 0, "model": 0.65}, "tip": "Branches with round ends"},
	{"name": "Seaweed", "cat": "Nature", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 9, "sprout": 1.2, "grow": 4.0, "grow_turn": 25.0, "follow": 0, "fork": 0, "line": 0.4, "curl": 0.7, "chaos": 0.4, "stem": 0, "val_rand": 0.15, "model": 0.65}, "tip": "Sways upward"},
	{"name": "Lightning", "cat": "Nature", "brush_size": 5.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 9, "sprout": 4.5, "grow": 6.0, "grow_turn": 35.0, "fork": 2, "line": 0.35, "curl": 0.0, "chaos": 1.0, "wiggle": 1.4, "wiggle_len": 3.0, "more": [{"soft": 1.0, "wide": 4.0, "opacity": 0.4, "under": 1, "wiggle": 0.35, "wiggle_len": 3.0}]}, "tip": "Sparks in every direction"},
	{"name": "Cracks", "cat": "Nature", "brush_size": 4.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "stroke_taper_mode": 5, "pen_look": {"body": 9, "sprout": 3.0, "grow": 5.0, "grow_turn": 60.0, "fork": 2, "line": 0.5, "curl": 0.0, "chaos": 0.9, "wiggle": 1.0, "wiggle_len": 2.5}, "tip": "Broken glass or dry earth"},
	{"name": "Frost", "cat": "Nature", "brush_size": 7.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 9, "sprout": 0.8, "grow": 3.4, "grow_turn": 60.0, "fork": 1, "line": 0.18, "curl": 0.0, "chaos": 0.12}, "tip": "Ice on a window"},
	{"name": "Birds", "cat": "Nature", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 24, "follow": 0, "gap": 2.6, "scatter": 1.6, "size_rand": 0.55, "turn_rand": 0.06}, "tip": "A flock far away"},
	{"name": "Butterflies", "cat": "Nature", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "f59e0b", "pen_look": {"body": 2, "shape": 25, "gap": 2.0, "scatter": 1.0, "size_rand": 0.5, "turn_rand": 0.5, "mix": 1.0, "model": 0.65}, "tip": "In both colors"},
	{"name": "Petals", "cat": "Nature", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 21, "gap": 1.0, "amount": 2, "scatter": 1.3, "size_rand": 0.6, "turn_rand": 1.0, "opacity": 0.85, "val_rand": 0.12, "hue_rand": 0.02, "model": 0.65, "shadow": 0.12}, "tip": "Blown by the wind"},
	{"name": "Feathers", "cat": "Nature", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 23, "gap": 1.1, "scatter": 0.8, "size_rand": 0.5, "turn_rand": 0.6, "model": 0.65}, "tip": "Light and loose"},
	{"name": "Moss", "cat": "Nature", "brush_size": 24.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 34, "size": 0.8, "gap": 0.4, "scatter": 0.6, "size_rand": 0.5, "turn_rand": 1.0, "val_rand": 0.22, "hue_rand": 0.05, "opacity": 0.85, "model": 0.65}, "tip": "Small clumps in many greens"},
	{"name": "Sea Sponge", "cat": "Texture", "brush_size": 40.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 34, "size": 1.0, "gap": 0.45, "turn_rand": 1.0, "scatter": 0.25, "size_rand": 0.3, "opacity": 0.6, "val_rand": 0.08}, "tip": "Dab for walls, trees and stone"},
	{"name": "Stone", "cat": "Texture", "brush_size": 44.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"tooth": 1.0, "grit_kind": 1, "grit_size": 3.5, "val_rand": 0.08, "edge": 0.15, "edge_len": 1.0, "opacity": 0.8, "by": {"opacity": [["pressure", 0.7, 0.0]]}}, "tip": "Large, rough grain"},
	{"name": "Linen", "cat": "Texture", "brush_size": 40.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"tooth": 1.0, "grit_kind": 2, "grit_size": 2.4, "opacity": 0.85, "by": {"opacity": [["pressure", 0.7, 0.0]]}}, "tip": "Woven cloth"},
	{"name": "Washi Paper", "cat": "Texture", "brush_size": 40.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"tooth": 1.0, "grit_kind": 3, "grit_size": 2.0, "opacity": 0.7, "by": {"opacity": [["pressure", 0.7, 0.0]]}}, "tip": "Long fibers of handmade paper"},
	{"name": "Rubbing", "cat": "Texture", "brush_size": 46.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"tooth": 1.0, "grit_kind": 0, "grit_size": 4.0, "side": 0.4, "opacity": 0.8, "by": {"opacity": [["pressure", 0.8, 0.0]]}}, "tip": "Like rubbing a pencil over a coin"},
	{"name": "Bristle Prints", "cat": "Texture", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 32, "gap": 0.8, "size_rand": 0.25, "turn_rand": 0.1, "opacity": 0.8, "flip": 1}, "tip": "Pressed on, not dragged"},
	{"name": "Plaster", "cat": "Texture", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 33, "gap": 0.3, "size": 1.1, "turn_rand": 1.0, "size_rand": 0.4, "val_rand": 0.16, "scatter": 0.2, "tooth": 0.4, "grit_kind": 1}, "tip": "Rough patches on top of each other"},
	{"name": "Rust", "cat": "Texture", "brush_size": 34.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 33, "gap": 0.25, "size": 0.7, "amount": 2, "scatter": 0.6, "turn_rand": 1.0, "size_rand": 0.7, "tooth": 0.7, "grit_kind": 1, "grit_size": 1.4, "tint": 1.0, "grad": [[0.0, "3f2415"], [0.4, "8c3f16"], [0.75, "c4622d"], [1.0, "d99a5b"]], "by": {"tint": [["dab", 1.0, 0.0]]}}, "tip": "Old iron in brown and orange"},
	{"name": "North Lights", "cat": "Glow", "brush_size": 60.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"side": 1.0, "opacity": 0.55, "tint": 1.0, "grad": [[0.0, "34d399"], [0.5, "22d3ee"], [1.0, "a78bfa"]], "by": {"tint": [["drift", 1.0, 0.0]], "opacity": [["repeat", 0.5, 0.0]]}, "beat_len": 3.0}, "tip": "Best on a dark page"},
	{"name": "Fireflies", "cat": "Glow", "brush_size": 22.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 0, "size": 0.32, "gap": 2.2, "amount": 2, "scatter": 1.4, "size_rand": 0.8, "soft": 1.0, "tint": 1.0, "grad": [[0.0, "fef9c3"], [1.0, "facc15"]], "more": [{"body": 2, "shape": 0, "size": 0.06, "gap": 2.2, "amount": 2, "scatter": 1.4, "ink": "ffffff"}]}, "tip": "Small lights in the dark"},
	{"name": "Embers", "cat": "Glow", "brush_size": 20.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 15, "size": 0.14, "gap": 1.0, "amount": 4, "scatter": 1.5, "size_rand": 0.9, "turn_rand": 1.0, "tint": 1.0, "grad": [[0.0, "7f1d1d"], [0.5, "f97316"], [1.0, "fef3c7"]], "by": {"tint": [["dab", 1.0, 0.0]]}, "more": [{"soft": 1.0, "wide": 1.6, "opacity": 0.25, "ink": "f97316", "under": 1}]}, "tip": "Sparks above a fire"},
	{"name": "Comet", "cat": "Glow", "brush_size": 14.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "stroke_taper_mode": 3, "pen_look": {"soft": 0.6, "opacity": 1.0, "tint": 1.0, "grad": [[0.0, "ffffff"], [0.35, "67e8f9"], [1.0, "3b82f6"]], "glow": 1.2, "by": {"opacity": [["fade", -1.0, 0.0]], "tint": [["fade", 1.0, 0.0]]}, "fade_len": 26.0}, "tip": "A bright head and a fading tail"},
	{"name": "Aurora Ribbon", "cat": "Colorful", "brush_size": 22.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"twin": 1.0, "soft": 0.3, "opacity": 0.85, "tint": 0.0, "grad": [[0.0, "14b8a6"], [0.35, "6366f1"], [0.7, "ec4899"], [1.0, "f59e0b"]]}, "tip": "Four colors side by side"},
	{"name": "Greek Key", "cat": "Patterns", "brush_size": 14.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 25, "line": 0.1}, "tip": "An old border"},
	{"name": "Lace", "cat": "Patterns", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 26, "line": 0.06}, "tip": "For cards and frames"},
	{"name": "Staff Lines", "cat": "Patterns", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 27, "line": 0.025}, "tip": "Five lines for music notes"},
	{"name": "Film Strip", "cat": "Patterns", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 28, "line": 0.06}, "tip": "For storyboards"},
	{"name": "Wave Border", "cat": "Patterns", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 3, "tile": 29, "line": 0.07}, "tip": "Rows of small waves"},
	{"name": "Hatching Pen", "cat": "Sketching", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 7, "hatch_gap": 0.14, "line": 0.07, "edge": 0.5, "tooth": 0.8, "grit_size": 0.7, "opacity": 0.85, "by": {"opacity": [["pressure", 0.7, 0.0]]}}, "tip": "Pencil hatching that follows your hand"},
	{"name": "Ballpoint", "cat": "Writing", "brush_size": 2.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 1.0, "tooth": 0.42, "grit_kind": 4, "grit_size": 0.32, "melt": 0.62, "streak": 0.25, "hairs": 3, "opacity": 1.0, "by": {"opacity": [["pressure", 0.45, 0.0, [0, 0.35, 0.7, 0.92, 1]]]}}, "tip": "Smooth, darker when you press"},
	{"name": "Biro", "cat": "Writing", "brush_size": 2.4, "width_dynamics_mode": 18, "width_dynamics_strength": 0.15, "pen_look": {"body": 8, "build": 1.0, "tooth": 0.7, "grit_kind": 4, "grit_size": 0.32, "melt": 0.5, "streak": 0.4, "hairs": 4, "opacity": 0.96, "by": {"opacity": [["pressure", 0.45, 0.0, [0, 0.35, 0.7, 0.92, 1]]]}, "skip": 0.18, "blob": 0.12}, "tip": "With skips, streaks and small blobs"},
	{"name": "Fine Ballpoint", "cat": "Writing", "brush_size": 1.4, "width_dynamics_mode": 18, "width_dynamics_strength": 0.25, "pen_look": {"body": 8, "build": 1.0, "tooth": 0.42, "grit_kind": 4, "grit_size": 0.32, "melt": 0.66, "streak": 0.25, "hairs": 3, "opacity": 0.95, "by": {"opacity": [["pressure", 0.45, 0.0, [0, 0.35, 0.7, 0.92, 1]]]}}, "tip": "For small, dense notes"},
	{"name": "Bold Ballpoint", "cat": "Writing", "brush_size": 3.2, "width_dynamics_mode": 18, "width_dynamics_strength": 0.35, "pen_look": {"body": 8, "build": 1.0, "tooth": 0.42, "grit_kind": 4, "grit_size": 0.32, "melt": 0.6, "streak": 0.25, "hairs": 3, "opacity": 1.0, "by": {"opacity": [["pressure", 0.45, 0.0, [0, 0.35, 0.7, 0.92, 1]]]}, "blob": 0.08}, "tip": "Oily and dark, for lists"},
	{"name": "Gel Pen", "cat": "Writing", "brush_size": 2.6, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "pool": 0.12, "wet": 0.22, "rough": 0.03, "edge_len": 0.4}, "tip": "Wet, dark and even"},
	{"name": "Fine Gel", "cat": "Writing", "brush_size": 1.6, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "pool": 0.1, "wet": 0.18}, "tip": "Crisp, for grid paper"},
	{"name": "Bold Gel", "cat": "Writing", "brush_size": 4.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.1, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "pool": 0.16, "wet": 0.26, "rough": 0.03, "edge_len": 0.4, "blob": 0.08}, "tip": "Juicy, for headings"},
	{"name": "White Gel", "cat": "Writing", "brush_size": 3.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.1, "pen_look": {"body": 8, "build": 1.0, "opacity": 0.96, "tint": 1.0, "grad": [[0.0, "ffffff"], [1.0, "ffffff"]], "rough": 0.04, "edge_len": 0.4, "cloud": 0.08}, "tip": "Notes and highlights on dark areas"},
	{"name": "Rollerball", "cat": "Writing", "brush_size": 2.8, "width_dynamics_mode": 18, "width_dynamics_strength": 0.15, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "pool": 0.25, "rough": 0.05, "edge_len": 0.4, "seep": 0.18, "wet": 0.12}, "tip": "Wet and dark, soaks in a little"},
	{"name": "Needle Point", "cat": "Writing", "brush_size": 1.2, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "pool": 0.15, "wet": 0.1}, "tip": "Very thin and always clear"},
	{"name": "Liner 01", "cat": "Writing", "brush_size": 0.9, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "opacity": 0.95, "felt": 0.5, "blob": 0.1}, "tip": "Technical pen, 0.1 mm"},
	{"name": "Liner 03", "cat": "Writing", "brush_size": 1.5, "width_dynamics_mode": 18, "width_dynamics_strength": 0.05, "pen_look": {"body": 8, "build": 1.0, "opacity": 0.95, "felt": 0.5, "blob": 0.1}, "tip": "Technical pen, 0.3 mm"},
	{"name": "Liner 05", "cat": "Writing", "brush_size": 2.3, "width_dynamics_mode": 18, "width_dynamics_strength": 0.1, "pen_look": {"body": 8, "build": 1.0, "opacity": 0.95, "felt": 0.5, "blob": 0.1}, "tip": "Technical pen, 0.5 mm"},
	{"name": "Liner 08", "cat": "Writing", "brush_size": 3.6, "width_dynamics_mode": 18, "width_dynamics_strength": 0.15, "pen_look": {"body": 8, "build": 1.0, "opacity": 0.95, "felt": 0.5, "blob": 0.1}, "tip": "Technical pen, 0.8 mm"},
	{"name": "Felt Tip", "cat": "Writing", "brush_size": 4.0, "width_dynamics_mode": 1, "width_dynamics_strength": 0.35, "stroke_taper_mode": 1, "stroke_taper_strength": 0.3, "pen_look": {"body": 8, "build": 1.0, "opacity": 0.95, "felt": 0.55, "rough": 0.04, "edge_len": 0.35, "blob": 0.14, "glaze": 1}, "tip": "Soft fiber tip, for headings"},
	{"name": "Fine Felt Tip", "cat": "Writing", "brush_size": 2.2, "width_dynamics_mode": 1, "width_dynamics_strength": 0.3, "stroke_taper_mode": 1, "stroke_taper_strength": 0.25, "pen_look": {"body": 8, "build": 1.0, "opacity": 0.93, "felt": 0.55, "rough": 0.04, "edge_len": 0.35, "blob": 0.12, "glaze": 1}, "tip": "Colorful notes and sketches"},
	{"name": "Worn Felt Tip", "cat": "Writing", "brush_size": 3.6, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 1.0, "opacity": 0.9, "felt": 0.8, "tooth": 0.5, "melt": 0.5, "grit_size": 0.45, "rough": 0.22, "edge_len": 0.3, "skip": 0.1, "glaze": 1}, "tip": "A fiber tip that has written a lot"},
	{"name": "Fountain", "cat": "Writing", "brush_size": 3.0, "width_dynamics_mode": 19, "width_dynamics_strength": 0.65, "stroke_taper_mode": 1, "stroke_taper_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "pool": 0.35, "wet": 0.16, "rough": 0.04, "edge_len": 0.4}, "tip": "For handwriting"},
	{"name": "Fine Nib", "cat": "Writing", "brush_size": 1.9, "width_dynamics_mode": 19, "width_dynamics_strength": 0.45, "stroke_taper_mode": 1, "stroke_taper_strength": 0.4, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "pool": 0.35, "wet": 0.15, "rough": 0.04, "edge_len": 0.4}, "tip": "Fountain pen, fine"},
	{"name": "Medium Nib", "cat": "Writing", "brush_size": 3.2, "width_dynamics_mode": 19, "width_dynamics_strength": 0.6, "stroke_taper_mode": 1, "stroke_taper_strength": 0.4, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "pool": 0.5, "wet": 0.2, "rough": 0.05, "edge_len": 0.4}, "tip": "Fountain pen with lively ink"},
	{"name": "Broad Nib", "cat": "Writing", "brush_size": 4.6, "width_dynamics_mode": 19, "width_dynamics_strength": 0.55, "stroke_taper_mode": 1, "stroke_taper_strength": 0.35, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "pool": 0.55, "wet": 0.24, "rough": 0.05, "edge_len": 0.4}, "tip": "Round and wet, for signatures"},
	{"name": "Soft Nib", "cat": "Writing", "brush_size": 3.8, "width_dynamics_mode": 0, "width_dynamics_strength": 0.85, "stroke_taper_mode": 1, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "pool": 0.5, "wet": 0.2, "rough": 0.04, "edge_len": 0.4}, "tip": "Gold nib that gives way under pressure"},
	{"name": "Architect Nib", "cat": "Writing", "brush_size": 4.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.15, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "nib": 1, "nib_turn": 95.0, "nib_thin": 0.3, "pool": 0.35, "wet": 0.15}, "tip": "Thin down, broad across"},
	{"name": "Left Stub", "cat": "Writing", "brush_size": 4.4, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "nib": 1, "nib_turn": 140.0, "nib_thin": 0.28, "pool": 0.45, "wet": 0.18}, "tip": "Stub nib for left-handed writing"},
	{"name": "School Ink", "cat": "Writing", "brush_size": 2.8, "width_dynamics_mode": 19, "width_dynamics_strength": 0.5, "stroke_taper_mode": 1, "stroke_taper_strength": 0.35, "pen_look": {"body": 8, "build": 1.0, "opacity": 0.92, "pool": 0.45, "wet": 0.2, "seep": 0.12, "rough": 0.05, "edge_len": 0.4, "tint": 1.0, "grad": [[0.0, "1f4fb8"], [1.0, "1f4fb8"]], "glaze": 1}, "tip": "Washable blue, a bit pale"},
	{"name": "Document Ink", "cat": "Writing", "brush_size": 2.6, "width_dynamics_mode": 19, "width_dynamics_strength": 0.45, "stroke_taper_mode": 1, "stroke_taper_strength": 0.35, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "pool": 0.15, "wet": 0.08, "tint": 1.0, "grad": [[0.0, "15171c"], [1.0, "15171c"]]}, "tip": "Deep black that stays put"},
	{"name": "Everyday Pen", "cat": "Writing", "brush_size": 2.2, "width_dynamics_mode": 18, "width_dynamics_strength": 0.35, "stroke_taper_mode": 1, "stroke_taper_strength": 0.25, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "pool": 0.12, "felt": 0.2}, "tip": "Calm and readable, for everything"},
	{"name": "Quick Notes", "cat": "Writing", "brush_size": 2.2, "width_dynamics_mode": 2, "width_dynamics_strength": 0.4, "stroke_taper_mode": 1, "stroke_taper_strength": 0.35, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "pool": 0.2, "wet": 0.1}, "tip": "Slims down when you hurry"},
	{"name": "Soft Pencil", "cat": "Writing", "brush_size": 2.8, "width_dynamics_mode": 18, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 1.0, "soft": 0.55, "tooth": 1.0, "melt": 0.75, "grit_size": 0.36, "opacity": 1.0, "by": {"opacity": [["pressure", 0.6, 0.0, [0, 0.3, 0.6, 0.88, 1]]]}}, "tip": "Pencil for writing, dark and smooth"},
	{"name": "Hard Pencil", "cat": "Writing", "brush_size": 1.8, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 1.0, "soft": 0.45, "tooth": 1.0, "melt": 0.8, "grit_size": 0.33, "opacity": 0.75, "by": {"opacity": [["pressure", 0.5, 0.0]]}}, "tip": "Light gray, easy to write over"},
	{"name": "Erasable Pen", "cat": "Writing", "brush_size": 2.4, "width_dynamics_mode": 18, "width_dynamics_strength": 0.1, "pen_look": {"body": 8, "build": 1.0, "opacity": 0.82, "felt": 0.35, "cloud": 0.12, "wet": 0.05}, "tip": "A little pale, like friction ink"},
	{"name": "Fiber Liner", "cat": "Writing", "brush_size": 2.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.1, "pen_look": {"body": 8, "build": 1.0, "opacity": 0.95, "felt": 0.9, "seep": 0.12, "blob": 0.18, "rough": 0.08, "edge_len": 0.35, "glaze": 1}, "tip": "Soaks in where the pen rests"},
	{"name": "Signature Pen", "cat": "Writing", "brush_size": 3.6, "width_dynamics_mode": 20, "width_dynamics_strength": 0.75, "stroke_taper_mode": 5, "stroke_taper_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "pool": 0.4, "wet": 0.18, "rough": 0.06, "edge_len": 0.4}, "tip": "Swings from thin to bold"},
	{"name": "Exam Pen", "cat": "Writing", "brush_size": 2.2, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "wet": 0.08, "felt": 0.15}, "tip": "Strong and steady, never pale"},
	{"name": "Brush Pen", "cat": "Ink", "brush_size": 6.0, "width_dynamics_mode": 20, "width_dynamics_strength": 0.85, "stroke_taper_mode": 5, "stroke_taper_strength": 0.8, "pen_look": {"body": 8, "build": 1.0, "rough": 0.05, "edge_len": 0.4, "pool": 0.12, "wet": 0.06}, "tip": "From hairline to very bold"},
	{"name": "Inking", "cat": "Ink", "brush_size": 4.0, "width_dynamics_mode": 14, "width_dynamics_strength": 0.7, "stroke_taper_mode": 6, "stroke_taper_strength": 0.9, "pen_look": {"body": 8, "build": 1.0, "rough": 0.03, "edge_len": 0.4}, "tip": "Pointed ends, for drawings"},
	{"name": "Dip Pen", "cat": "Ink", "brush_size": 3.4, "width_dynamics_mode": 9, "width_dynamics_strength": 1.0, "stroke_taper_mode": 1, "stroke_taper_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "rough": 0.1, "edge_len": 0.5, "pool": 0.35, "wet": 0.15, "blob": 0.22}, "tip": "Swells with pressure, blots at the ends"},
	{"name": "G-Pen", "cat": "Ink", "brush_size": 3.6, "width_dynamics_mode": 20, "width_dynamics_strength": 0.85, "stroke_taper_mode": 5, "stroke_taper_strength": 1.0, "pressure_curve_mode": 4, "pen_look": {"body": 8, "build": 1.0, "rough": 0.05, "edge_len": 0.35}, "tip": "The manga classic, springy and sharp"},
	{"name": "Flat Brush", "cat": "Ink", "brush_size": 12.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 45.0, "nib_thin": 0.14, "rough": 0.06, "edge_len": 0.5, "pool": 0.12}, "tip": "A flat brush held at 45°"},
	{"name": "Mapping Pen", "cat": "Ink", "brush_size": 1.8, "width_dynamics_mode": 9, "width_dynamics_strength": 1.0, "stroke_taper_mode": 5, "stroke_taper_strength": 1.0, "pen_look": {"body": 8, "build": 1.0, "rough": 0.05, "edge_len": 0.3, "pool": 0.2}, "tip": "Finest hairlines, for details"},
	{"name": "Spoon Nib", "cat": "Ink", "brush_size": 2.8, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "stroke_taper_mode": 1, "stroke_taper_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "rough": 0.05, "edge_len": 0.4, "pool": 0.3, "wet": 0.12}, "tip": "Even and calm, for backgrounds"},
	{"name": "Studio Ink", "cat": "Ink", "brush_size": 5.0, "width_dynamics_mode": 20, "width_dynamics_strength": 0.8, "stroke_taper_mode": 5, "stroke_taper_strength": 0.9, "pen_look": {"body": 8, "build": 1.0}, "tip": "Clean and tapered, for line art"},
	{"name": "Liquid Line", "cat": "Ink", "brush_size": 7.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.9, "stroke_taper_mode": 3, "stroke_taper_strength": 0.4, "pen_look": {"body": 8, "build": 1.0, "wet": 0.1, "pool": 0.1}, "tip": "Smooth like syrup, round ends"},
	{"name": "Technical Ink", "cat": "Ink", "brush_size": 3.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "rough": 0.02, "edge_len": 0.3}, "tip": "One width, clean corners"},
	{"name": "Dry Ink", "cat": "Ink", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.8, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "rough": 0.45, "edge_len": 0.3, "parch": 0.3, "hairs": 14, "tooth": 0.55, "melt": 0.12, "grit_size": 0.5, "opacity": 0.97, "by": {"parch": [["speed", 0.8, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}}, "tip": "Black that breaks up on the paper"},
	{"name": "Textured Ink", "cat": "Ink", "brush_size": 7.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "rough": 0.35, "edge_len": 0.25, "tooth": 0.6, "melt": 0.08, "grit_kind": 5, "grit_size": 0.4, "opacity": 0.96}, "tip": "Small holes and rough edges"},
	{"name": "Blotted Line", "cat": "Ink", "brush_size": 4.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "rough": 0.4, "edge_len": 0.5, "skip": 0.35, "blob": 0.35, "pool": 0.3, "opacity": 0.96}, "tip": "Printed off while still wet"},
	{"name": "Pocket Brush", "cat": "Ink", "brush_size": 8.0, "width_dynamics_mode": 20, "width_dynamics_strength": 1.0, "stroke_taper_mode": 5, "stroke_taper_strength": 0.9, "pen_look": {"body": 8, "build": 1.0, "rough": 0.1, "edge_len": 0.4, "parch": 0.18, "hairs": 18, "by": {"parch": [["speed", 0.8, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}}, "tip": "Synthetic hairs, sharp point"},
	{"name": "Sable Brush", "cat": "Ink", "brush_size": 11.0, "width_dynamics_mode": 20, "width_dynamics_strength": 1.0, "stroke_taper_mode": 5, "stroke_taper_strength": 0.7, "pen_look": {"body": 8, "build": 1.0, "rough": 0.08, "edge_len": 0.5, "parch": 0.12, "hairs": 26, "lift": 0.3, "by": {"parch": [["speed", 0.8, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}}, "tip": "Holds a point and a belly"},
	{"name": "Worn Brush", "cat": "Ink", "brush_size": 10.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.8, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "rough": 0.3, "edge_len": 0.35, "parch": 0.4, "hairs": 16, "lift": 0.5, "streak": 0.1, "by": {"parch": [["speed", 0.8, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}}, "tip": "Splayed hairs, for texture"},
	{"name": "Speed Ink", "cat": "Ink", "brush_size": 6.0, "width_dynamics_mode": 20, "width_dynamics_strength": 0.8, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "rough": 0.12, "edge_len": 0.4, "parch": 0.55, "hairs": 20, "by": {"parch": [["speed", 1.0, 0.0, [0, 0.05, 0.3, 0.8, 1]]]}}, "tip": "Solid when slow, dry when fast"},
	{"name": "Rice Paper", "cat": "Ink", "brush_size": 14.0, "width_dynamics_mode": 20, "width_dynamics_strength": 0.9, "stroke_taper_mode": 5, "stroke_taper_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "seep": 0.7, "feather": 0.7, "rough": 0.15, "edge_len": 0.6, "cloud": 0.3, "opacity": 0.86, "pool": 0.4}, "tip": "Soft paper drinks the ink"},
	{"name": "Zen Brush", "cat": "Ink", "brush_size": 26.0, "width_dynamics_mode": 20, "width_dynamics_strength": 0.8, "pen_look": {"body": 8, "build": 1.0, "streak": 0.5, "hairs": 40, "parch": 0.45, "load": 90, "lift": 0.3, "rough": 0.25, "edge_len": 0.4, "opacity": 0.96, "by": {"opacity": [["pressure", 0.3, 0.0]], "parch": [["speed", 0.8, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}}, "tip": "One breath, one stroke"},
	{"name": "Splayed Quill", "cat": "Ink", "brush_size": 4.0, "width_dynamics_mode": 9, "width_dynamics_strength": 1.0, "stroke_taper_mode": 1, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "rail": 0.75, "rough": 0.2, "edge_len": 0.3, "skip": 0.15, "pool": 0.3}, "tip": "Splits and scratches"},
	{"name": "Stick and Ink", "cat": "Ink", "brush_size": 5.0, "width_dynamics_mode": 3, "width_dynamics_strength": 0.7, "pen_look": {"body": 8, "build": 1.0, "rough": 0.55, "edge_len": 0.45, "skip": 0.28, "blob": 0.3, "pool": 0.45, "parch": 0.15, "hairs": 6}, "tip": "A twig dipped in ink"},
	{"name": "Flat Dry Ink", "cat": "Ink", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 40.0, "nib_thin": 0.12, "streak": 0.4, "hairs": 26, "parch": 0.42, "rough": 0.25, "edge_len": 0.35, "by": {"parch": [["speed", 0.8, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}}, "tip": "Broad, dry sweeps"},
	{"name": "Bristle Ink", "cat": "Ink", "brush_size": 26.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 11, "print": 7, "gap": 0.04, "hard": 0.85, "lift": 0.4, "opacity": 0.95}, "tip": "Every hair leaves its own line"},
	{"name": "Dry Bush Ink", "cat": "Ink", "brush_size": 34.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 11, "print": 9, "gap": 0.12, "hard": 0.8, "lift": 0.55, "flip": 1, "turn_rand": 0.02, "opacity": 0.95}, "tip": "Broken strokes for rocks and bark"},
	{"name": "Ink Splatter", "cat": "Ink", "brush_size": 46.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 11, "print": 12, "gap": 0.95, "hard": 0.95, "turn_rand": 1.0, "size_rand": 0.65, "scatter": 0.5}, "tip": "Drops and splashes, turned at random"},
	{"name": "Ink Speckles", "cat": "Ink", "brush_size": 44.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 11, "print": 13, "gap": 0.55, "hard": 0.95, "turn_rand": 1.0, "size_rand": 0.5, "scatter": 0.4}, "tip": "Small flicked dots"},
	{"name": "Crosshatch Nib", "cat": "Ink", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 7, "hatch_gap": 0.2, "line": 0.07, "cross": 1, "edge": 0.35, "opacity": 0.96}, "tip": "Two layers of fine nib lines"},
	{"name": "Alcohol Marker", "cat": "Markers", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.15, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.6, "felt": 0.3, "wet": 0.08, "seep": 0.1, "build": 0.35, "deepen": 0.4}, "tip": "Clear color, darker with every layer"},
	{"name": "Alcohol Brush", "cat": "Markers", "brush_size": 14.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.95, "stroke_taper_mode": 5, "stroke_taper_strength": 0.5, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.62, "felt": 0.28, "wet": 0.08, "seep": 0.1, "build": 0.35, "stay": 4, "deepen": 0.4}, "tip": "Brush end: from thin to broad"},
	{"name": "Alcohol Chisel", "cat": "Markers", "brush_size": 24.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.6, "felt": 0.4, "wet": 0.06, "nib": 1, "nib_turn": 40.0, "nib_thin": 0.16, "build": 0.3, "deepen": 0.4}, "tip": "Chisel end, for large areas"},
	{"name": "Alcohol Fine", "cat": "Markers", "brush_size": 4.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.15, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.72, "felt": 0.3, "seep": 0.18, "build": 0.5}, "tip": "Fine end, for edges and details"},
	{"name": "Sketch Marker", "cat": "Markers", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "stroke_taper_mode": 5, "stroke_taper_strength": 0.2, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.38, "felt": 0.5, "wet": 0.04, "seep": 0.12, "build": 0.7, "stay": 4, "deepen": 0.4}, "tip": "Pale, builds up stroke by stroke"},
	{"name": "Layout Marker", "cat": "Markers", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.3, "felt": 0.35, "wet": 0.05, "nib": 1, "nib_turn": 45.0, "nib_thin": 0.2, "build": 0.3, "deepen": 0.4}, "tip": "Light tones for designers"},
	{"name": "Warm Gray", "cat": "Markers", "brush_size": 20.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.45, "felt": 0.35, "wet": 0.06, "seep": 0.1, "build": 0.5, "tint": 1.0, "grad": [[0.0, "8c857b"], [1.0, "8c857b"]]}, "tip": "For shadows, layer it"},
	{"name": "Cool Gray", "cat": "Markers", "brush_size": 20.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.45, "felt": 0.35, "wet": 0.06, "seep": 0.1, "build": 0.5, "tint": 1.0, "grad": [[0.0, "7b8794"], [1.0, "7b8794"]]}, "tip": "For shadows, layer it"},
	{"name": "Blend Marker", "cat": "Markers", "brush_size": 24.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.34, "felt": 0.15, "soft": 0.25, "wet": 0.03, "stay": 10}, "tip": "Pale and soft, for transitions"},
	{"name": "Blender Pen", "cat": "Markers", "brush_size": 24.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.2, "pick": 1.0, "paint": 0.0, "drag": 14.0, "soft": 0.5, "opacity": 0.7}, "tip": "No ink, dissolves what is there"},
	{"name": "Brush Marker", "cat": "Markers", "brush_size": 11.0, "width_dynamics_mode": 0, "width_dynamics_strength": 1.0, "stroke_taper_mode": 5, "stroke_taper_strength": 0.5, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.72, "felt": 0.5, "wet": 0.22, "build": 0.5}, "tip": "Water-based, for lettering"},
	{"name": "Water Marker", "cat": "Markers", "brush_size": 14.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "stroke_taper_mode": 5, "stroke_taper_strength": 0.3, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.55, "felt": 0.3, "wet": 0.5, "bleed": 0.14, "cloud": 0.25, "settle": 0.2, "build": 0.3, "stay": 8}, "tip": "Loosened with a wet brush"},
	{"name": "Felt Pen", "cat": "Markers", "brush_size": 7.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.15, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.74, "felt": 0.75, "wet": 0.22, "build": 0.6, "rough": 0.04, "edge_len": 0.3}, "tip": "School felt pen, lines show"},
	{"name": "Kids Marker", "cat": "Markers", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.15, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.7, "felt": 0.9, "wet": 0.3, "build": 0.8}, "tip": "Washable, streaky where it overlaps"},
	{"name": "Marker", "cat": "Markers", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.15, "pen_look": {"body": 8, "build": 0.6, "opacity": 0.95, "felt": 0.5, "nib": 1, "nib_turn": 45.0, "nib_thin": 0.2, "glaze": 1}, "tip": "A chisel tip, for titles and boards"},
	{"name": "Permanent", "cat": "Markers", "brush_size": 8.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.1, "pen_look": {"body": 8, "build": 0.7, "opacity": 0.94, "felt": 0.6, "seep": 0.22, "blob": 0.1, "rough": 0.06, "edge_len": 0.3, "glaze": 1}, "tip": "Bullet tip that bleeds a little"},
	{"name": "Fine Permanent", "cat": "Markers", "brush_size": 3.6, "width_dynamics_mode": 18, "width_dynamics_strength": 0.1, "pen_look": {"body": 8, "build": 0.7, "opacity": 0.94, "felt": 0.5, "seep": 0.2, "blob": 0.14, "glaze": 1}, "tip": "For labels and lettering"},
	{"name": "Wide Permanent", "cat": "Markers", "brush_size": 24.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.6, "opacity": 0.92, "felt": 0.75, "nib": 1, "nib_turn": 35.0, "nib_thin": 0.16, "glaze": 1}, "tip": "Thick chisel, for boxes and signs"},
	{"name": "Paint Marker", "cat": "Markers", "brush_size": 8.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.15, "pen_look": {"body": 8, "build": 0.8, "opacity": 1.0, "relief": 0.18, "gloss": 0.4, "skin": 0.1, "blob": 0.12, "rough": 0.03}, "tip": "Opaque enamel, covers everything"},
	{"name": "Acrylic Marker", "cat": "Markers", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 0.8, "opacity": 0.98, "streak": 0.18, "hairs": 12, "rough": 0.08, "edge_len": 0.3, "relief": 0.08, "skin": 0.2}, "tip": "Matte and opaque, for any surface"},
	{"name": "White Marker", "cat": "Markers", "brush_size": 8.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 0.8, "opacity": 0.95, "cloud": 0.14, "rough": 0.06, "edge_len": 0.3, "tint": 1.0, "grad": [[0.0, "ffffff"], [1.0, "ffffff"]]}, "tip": "Lights on dark areas"},
	{"name": "Bold Marker", "cat": "Markers", "brush_size": 14.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.6, "opacity": 0.95, "felt": 0.45}, "tip": "Thick and round, for headings"},
	{"name": "Broad Chisel", "cat": "Markers", "brush_size": 20.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.5, "nib": 1, "nib_turn": 35.0, "nib_thin": 0.12, "opacity": 0.93, "felt": 0.7, "glaze": 1}, "tip": "Large letters, thick and thin"},
	{"name": "Poster Marker", "cat": "Markers", "brush_size": 24.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.5, "nib": 1, "nib_turn": 40.0, "nib_thin": 0.2, "opacity": 0.96, "felt": 0.25, "rough": 0.05}, "tip": "Flat and opaque, for signs"},
	{"name": "Flip Chart", "cat": "Markers", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.5, "nib": 1, "nib_turn": 45.0, "nib_thin": 0.35, "opacity": 0.92, "felt": 0.7, "glaze": 1}, "tip": "Readable from the last row"},
	{"name": "Whiteboard", "cat": "Markers", "brush_size": 7.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 0.5, "streak": 0.6, "hairs": 10, "parch": 0.12, "opacity": 0.86, "wet": 0.3, "felt": 0.3, "glaze": 1}, "tip": "Streaky, on a shiny board"},
	{"name": "Dried Out", "cat": "Markers", "brush_size": 13.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.1, "pen_look": {"body": 8, "build": 0.9, "nib": 1, "nib_turn": 45.0, "nib_thin": 0.25, "streak": 0.45, "hairs": 20, "parch": 0.36, "opacity": 0.8, "tooth": 0.35, "melt": 0.5, "load": 260, "by": {"parch": [["speed", 0.8, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}, "glaze": 1}, "tip": "Nearly empty, with dry streaks"},
	{"name": "Worn Marker", "cat": "Markers", "brush_size": 10.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "build": 0.7, "rough": 0.2, "edge_len": 0.5, "streak": 0.4, "hairs": 12, "parch": 0.18, "felt": 0.7, "opacity": 0.85, "glaze": 1}, "tip": "The tip has gone soft"},
	{"name": "Marker Strokes", "cat": "Markers", "brush_size": 34.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.1, "pen_look": {"body": 8, "build": 0.8, "opacity": 0.72, "felt": 0.5, "streak": 0.4, "hairs": 26, "parch": 0.25, "by": {"parch": [["speed", 0.8, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}, "glaze": 1}, "tip": "Quick fills with open streaks"},
	{"name": "Classic Yellow", "cat": "Markers", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.85, "nib": 1, "nib_turn": 80.0, "nib_thin": 0.35, "build": 0.3, "felt": 0.25, "tint": 1.0, "grad": [[0.0, "fff04a"], [1.0, "fff04a"]]}, "tip": "The highlighter everyone knows"},
	{"name": "Neon Marker", "cat": "Markers", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.9, "nib": 1, "nib_turn": 80.0, "nib_thin": 0.35, "build": 0.3, "felt": 0.2, "tint": 1.0, "grad": [[0.0, "d9ff3a"], [1.0, "d9ff3a"]]}, "tip": "Leaves the text readable"},
	{"name": "Soft Highlight", "cat": "Markers", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.38, "nib": 1, "nib_turn": 80.0, "nib_thin": 0.35, "build": 0.3, "felt": 0.25}, "tip": "Pastel highlighter in your color"},
	{"name": "Mop Marker", "cat": "Markers", "brush_size": 20.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 0.7, "opacity": 0.96, "felt": 0.25, "drip": 0.6, "drip_len": 7.0, "wet": 0.12, "pool": 0.2}, "tip": "Runs down when you go slowly"},
	{"name": "Bullet Marker", "cat": "Markers", "brush_size": 11.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.1, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.7, "felt": 0.45, "wet": 0.12, "seep": 0.14, "build": 0.55}, "tip": "Round tip, even and friendly"},
	{"name": "Tone Marker", "cat": "Markers", "brush_size": 28.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.24, "felt": 0.2, "nib": 1, "nib_turn": 50.0, "nib_thin": 0.24, "build": 0.3, "deepen": 0.7}, "tip": "One light step of tone per pass"},
	{"name": "Crayon Marker", "cat": "Markers", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 0.8, "opacity": 0.9, "felt": 0.3, "tooth": 0.6, "melt": 0.45, "grit_kind": 4, "grit_size": 0.6, "smear": 0.4}, "tip": "Gel stick, dry over the paper"},
	{"name": "Fabric Marker", "cat": "Markers", "brush_size": 8.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.15, "pen_look": {"body": 8, "build": 0.7, "opacity": 0.88, "felt": 0.6, "seep": 0.4, "tooth": 0.35, "melt": 0.6, "grit_kind": 1, "grit_size": 0.5, "glaze": 1}, "tip": "Creeps into the weave"},
	{"name": "Chancery", "cat": "Calligraphy", "brush_size": 7.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.15, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "nib": 1, "nib_turn": 45.0, "nib_thin": 0.1, "pool": 0.3, "wet": 0.12, "rough": 0.03, "edge_len": 0.4}, "tip": "Classic italic hand, 45 degrees"},
	{"name": "Pilot Plate", "cat": "Calligraphy", "brush_size": 14.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.5, "opacity": 0.93, "nib": 1, "nib_turn": 40.0, "nib_thin": 0.07, "pool": 0.55, "wet": 0.2}, "tip": "Two metal plates, sharp and wet"},
	{"name": "Lettering", "cat": "Calligraphy", "brush_size": 9.0, "width_dynamics_mode": 20, "width_dynamics_strength": 1.0, "stroke_taper_mode": 2, "stroke_taper_strength": 0.4, "pen_look": {"body": 8, "build": 1.0, "felt": 0.35, "opacity": 0.94, "pool": 0.1}, "tip": "Brush tip for modern lettering"},
	{"name": "Monoline", "cat": "Calligraphy", "brush_size": 4.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0, "wet": 0.06}, "tip": "One smooth width, for scripts"},
	{"name": "Pointed Nib", "cat": "Calligraphy", "brush_size": 3.0, "width_dynamics_mode": 9, "width_dynamics_strength": 1.0, "stroke_taper_mode": 1, "stroke_taper_strength": 0.4, "pen_look": {"body": 8, "build": 1.0, "pool": 0.3, "wet": 0.14, "rough": 0.03, "edge_len": 0.4}, "tip": "Hairline up, swell down"},
	{"name": "Walnut Ink", "cat": "Calligraphy", "brush_size": 6.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.15, "pen_look": {"body": 8, "build": 1.0, "opacity": 0.92, "nib": 1, "nib_turn": 40.0, "nib_thin": 0.1, "pool": 0.9, "wet": 0.35, "cloud": 0.15, "tint": 1.0, "grad": [[0.0, "5a3a1e"], [1.0, "5a3a1e"]], "glaze": 1}, "tip": "Warm brown that shades strongly"},
	{"name": "Slate Pen", "cat": "Calligraphy", "brush_size": 5.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 1.0, "tooth": 0.9, "melt": 0.3, "grit_kind": 4, "grit_size": 0.5, "opacity": 0.85, "nib": 1, "nib_turn": 40.0, "nib_thin": 0.2}, "tip": "Scratched on slate, for practice"},
	{"name": "Sketch Web", "cat": "Webs", "brush_size": 2.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "pen_look": {"body": 6, "web_kind": 0, "web": 14.0, "web_amt": 0.5, "line": 0.35, "web_ink": 0.75, "web_all": 1, "opacity": 0.95}, "tip": "Connects lines that are close together"},
	{"name": "Open Web", "cat": "Webs", "brush_size": 1.8, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 6, "web_kind": 0, "web": 34.0, "web_amt": 0.22, "line": 0.4, "web_ink": 0.32, "web_all": 1, "opacity": 0.95}, "tip": "Also reaches lines you drew before"},
	{"name": "Fine Web", "cat": "Webs", "brush_size": 1.2, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 6, "web_kind": 0, "web": 56.0, "web_amt": 0.2, "line": 0.45, "web_ink": 0.2, "web_all": 1, "opacity": 0.95}, "tip": "Thin like a spider's thread"},
	{"name": "Soft Shading", "cat": "Webs", "brush_size": 1.5, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 6, "web_kind": 0, "web": 46.0, "web_amt": 0.6, "line": 0.7, "web_ink": 0.06, "web_all": 1, "opacity": 0.9, "by": {"opacity": [["pressure", 0.5, 0.0]]}}, "tip": "Shadows grow where lines meet"},
	{"name": "Hair Web", "cat": "Webs", "brush_size": 1.6, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 6, "web_kind": 2, "web": 40.0, "web_amt": 0.35, "line": 0.4, "web_ink": 0.3, "web_all": 1, "opacity": 0.9}, "tip": "Short hairs across the line"},
	{"name": "Short Links", "cat": "Webs", "brush_size": 1.8, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 6, "web_kind": 1, "web": 36.0, "web_amt": 0.4, "line": 0.4, "web_ink": 0.5, "web_all": 1, "opacity": 0.95}, "tip": "Only the middle of each connection"},
	{"name": "Arc Web", "cat": "Webs", "brush_size": 1.6, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 6, "web_kind": 3, "web": 38.0, "web_amt": 0.2, "line": 0.4, "web_ink": 0.4, "web_all": 1, "opacity": 0.95}, "tip": "Curved threads, like lace"},
	{"name": "Overshoot", "cat": "Webs", "brush_size": 1.6, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 6, "web_kind": 4, "web": 28.0, "web_amt": 0.16, "line": 0.45, "web_ink": 0.4, "web_all": 1, "opacity": 0.95}, "tip": "Goes past the mark, like an architect"},
	{"name": "Circuit Web", "cat": "Webs", "brush_size": 1.8, "width_dynamics_mode": 0, "width_dynamics_strength": 0.2, "pen_look": {"body": 6, "web_kind": 5, "web": 30.0, "web_amt": 0.07, "line": 0.5, "web_ink": 0.7, "web_all": 1, "opacity": 0.95}, "tip": "Connects at right angles"},
	{"name": "Ink Web", "cat": "Webs", "brush_size": 3.4, "width_dynamics_mode": 0, "width_dynamics_strength": 0.9, "pen_look": {"body": 6, "web_kind": 0, "web": 14.0, "web_amt": 0.16, "line": 0.5, "web_ink": 0.6, "web_all": 1, "opacity": 0.96}, "tip": "Bold line with strong links"},
	{"name": "Color Web", "cat": "Webs", "brush_size": 1.8, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 6, "web_kind": 0, "web": 38.0, "web_amt": 0.3, "line": 0.4, "web_ink": 0.4, "web_all": 1, "opacity": 0.95, "mix": 1.0, "hue_rand": 0.06}, "tip": "Links between both colors"},
	{"name": "Dense Web", "cat": "Webs", "brush_size": 2.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 6, "web_kind": 0, "web": 24.0, "web_amt": 0.9, "line": 0.4, "web_ink": 0.22, "web_all": 1, "opacity": 0.95}, "tip": "Fills corners quickly"},
	{"name": "Pencil Web", "cat": "Webs", "brush_size": 2.2, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 6, "web_kind": 0, "web": 30.0, "web_amt": 0.3, "line": 0.6, "web_ink": 0.3, "web_all": 1, "opacity": 0.85, "tooth": 0.8, "melt": 0.5, "grit_size": 0.4, "by": {"opacity": [["pressure", 0.5, 0.0]]}}, "tip": "Graphite lines that find each other"},
	{"name": "Dotted Links", "cat": "Webs", "brush_size": 1.6, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 6, "web_kind": 1, "web": 44.0, "web_amt": 0.5, "line": 0.4, "web_ink": 0.35, "web_all": 1, "opacity": 0.95, "wiggle": 0.6, "wiggle_len": 6.0}, "tip": "Loose and nervous"},
	{"name": "Tilted Pencil", "cat": "Pencils", "brush_size": 20.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 2, "gap": 0.07, "tooth": 0.95, "melt": 0.5, "grit_size": 0.45, "opacity": 0.34, "hard": 0.1, "size_rand": 0.05, "by": {"opacity": [["pressure", 0.9, 0.0]]}, "glaze": 1, "lead": 0.7}, "tip": "The side of the lead, with a firm point"},
	{"name": "Shading Pencil", "cat": "Pencils", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 3, "gap": 0.09, "tooth": 0.95, "melt": 0.55, "grit_kind": 4, "grit_size": 0.5, "turn_rand": 1.0, "opacity": 0.24, "hard": 0.1, "by": {"opacity": [["pressure", 0.9, 0.0]]}, "glaze": 1, "lead": 0.7}, "tip": "Soft tones that build up slowly"},
	{"name": "Broad Lead", "cat": "Pencils", "brush_size": 16.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 11, "print": 4, "gap": 0.08, "tooth": 1.0, "melt": 0.4, "grit_size": 0.5, "turn_rand": 0.06, "opacity": 0.5, "hard": 0.15, "by": {"opacity": [["pressure", 0.8, 0.0]]}, "glaze": 1, "lead": 0.7}, "tip": "Blunt block lead for quick studies"},
	{"name": "Raw Charcoal", "cat": "Charcoal", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "pen_look": {"body": 11, "print": 3, "gap": 0.08, "tooth": 1.0, "melt": 0.22, "grit_size": 0.75, "turn_rand": 1.0, "size_rand": 0.15, "opacity": 0.8, "hard": 0.2, "lift": 0.2, "by": {"opacity": [["pressure", 0.8, 0.0]]}}, "tip": "Crumbles as you draw"},
	{"name": "Charcoal Edge", "cat": "Charcoal", "brush_size": 30.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 11, "print": 4, "gap": 0.06, "tooth": 1.0, "melt": 0.25, "grit_size": 0.8, "turn_rand": 0.05, "opacity": 0.5, "hard": 0.25, "by": {"opacity": [["pressure", 0.8, 0.0]]}}, "tip": "The long edge of a stick"},
	{"name": "Willow Dust", "cat": "Charcoal", "brush_size": 40.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 3, "gap": 0.12, "tooth": 0.9, "melt": 0.6, "grit_size": 0.8, "turn_rand": 1.0, "scatter": 0.18, "opacity": 0.2, "hard": 0.0, "by": {"opacity": [["pressure", 0.9, 0.0]]}}, "tip": "Pale and dusty, easy to layer"},
	{"name": "Pastel Block", "cat": "Charcoal", "brush_size": 30.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 11, "print": 5, "gap": 0.09, "tooth": 0.9, "melt": 0.3, "grit_size": 0.8, "turn_rand": 1.0, "size_rand": 0.1, "opacity": 0.75, "hard": 0.35, "val_rand": 0.05, "by": {"opacity": [["pressure", 0.7, 0.0]]}, "pick": 0.3, "paint": 0.85, "drag": 2.0}, "tip": "Crumbly color, covers well"},
	{"name": "Square Pastel", "cat": "Charcoal", "brush_size": 34.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 4, "gap": 0.06, "tooth": 0.85, "melt": 0.35, "grit_size": 0.9, "turn_rand": 0.03, "opacity": 0.7, "hard": 0.3, "follow": 1, "by": {"opacity": [["pressure", 0.7, 0.0]]}, "pick": 0.3, "paint": 0.85, "drag": 2.0}, "tip": "Flat side of a hard stick"},
	{"name": "Blackboard", "cat": "Charcoal", "brush_size": 16.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 11, "print": 4, "gap": 0.08, "tooth": 1.0, "melt": 0.15, "grit_kind": 1, "grit_size": 0.8, "turn_rand": 0.1, "opacity": 0.7, "hard": 0.4, "by": {"opacity": [["pressure", 0.6, 0.0]]}}, "tip": "School chalk with gaps"},
	{"name": "Litho Crayon", "cat": "Charcoal", "brush_size": 14.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "pen_look": {"body": 11, "print": 5, "gap": 0.09, "tooth": 1.0, "melt": 0.08, "grit_kind": 5, "grit_size": 0.7, "turn_rand": 1.0, "opacity": 0.8, "hard": 0.5, "by": {"opacity": [["pressure", 0.8, 0.0]]}}, "tip": "Greasy grain, deep black"},
	{"name": "Bristle Round", "cat": "Paint", "brush_size": 30.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 11, "print": 6, "gap": 0.05, "lift": 0.3, "hard": 0.2, "opacity": 0.9, "flip": 1, "size_rand": 0.05, "relief": 0.25, "gloss": 0.3, "by": {"opacity": [["pressure", 0.5, 0.0]]}, "pick": 0.4, "paint": 1.0, "drag": 4.0, "blend": 0.4, "hair_tint": 0.3}, "tip": "Single bristles of a round brush"},
	{"name": "Bristle Flat", "cat": "Paint", "brush_size": 36.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 11, "print": 7, "gap": 0.04, "lift": 0.3, "hard": 0.3, "opacity": 0.9, "relief": 0.25, "gloss": 0.3, "by": {"opacity": [["pressure", 0.5, 0.0]]}, "pick": 0.4, "paint": 1.0, "drag": 4.0, "blend": 0.4, "hair_tint": 0.3}, "tip": "Flat hog brush, half dry"},
	{"name": "Fan Bristle", "cat": "Paint", "brush_size": 46.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 8, "gap": 0.1, "lift": 0.35, "hard": 0.5, "opacity": 0.65, "follow": 0, "turn": 90.0, "turn_rand": 0.05, "size_rand": 0.1}, "tip": "For grass, hair and soft edges"},
	{"name": "Stipple Brush", "cat": "Paint", "brush_size": 34.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.3, "pen_look": {"body": 11, "print": 6, "gap": 0.55, "lift": 0.3, "hard": 0.7, "opacity": 0.95, "turn_rand": 1.0, "size_rand": 0.2, "scatter": 0.35, "relief": 0.4, "gloss": 0.3, "val_rand": 0.08}, "tip": "Dabbed on with the tip"},
	{"name": "Dry Scumble", "cat": "Paint", "brush_size": 46.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.3, "pen_look": {"body": 11, "print": 9, "gap": 0.1, "tooth": 0.8, "melt": 0.3, "grit_kind": 1, "grit_size": 1.0, "lift": 0.5, "hard": 0.4, "opacity": 0.5, "flip": 1, "by": {"opacity": [["pressure", 0.6, 0.0]]}}, "tip": "Old paint shows through"},
	{"name": "Sponge Dab", "cat": "Paint", "brush_size": 48.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 10, "gap": 0.45, "hard": 0.7, "opacity": 0.85, "turn_rand": 1.0, "size_rand": 0.3, "scatter": 0.25, "val_rand": 0.08}, "tip": "Natural sponge with paint"},
	{"name": "Paint Rag", "cat": "Paint", "brush_size": 54.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 11, "gap": 0.4, "hard": 0.45, "opacity": 0.55, "turn_rand": 1.0, "size_rand": 0.3, "scatter": 0.2}, "tip": "Rubbed on with a cloth"},
	{"name": "Paint Roller", "cat": "Paint", "brush_size": 50.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 11, "print": 22, "gap": 0.1, "hard": 0.55, "opacity": 0.4, "flip": 1, "load": 22}, "tip": "Runs dry and breaks up"},
	{"name": "Water Drops", "cat": "Watercolor", "brush_size": 44.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 11, "print": 15, "gap": 1.0, "hard": 0.0, "opacity": 0.75, "turn_rand": 1.0, "size_rand": 0.75, "scatter": 1.0, "glaze": 1}, "tip": "Dried drops with dark rims"},
	{"name": "Splashed Wash", "cat": "Watercolor", "brush_size": 52.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 16, "gap": 0.3, "hard": 0.0, "opacity": 0.3, "turn_rand": 1.0, "size_rand": 0.5, "scatter": 0.45, "settle": 0.4, "grit_size": 0.8, "glaze": 1}, "tip": "Cloudy washes, wet in wet"},
	{"name": "Flicked Water", "cat": "Watercolor", "brush_size": 52.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 11, "print": 12, "gap": 0.9, "hard": 0.85, "opacity": 0.55, "turn_rand": 1.0, "size_rand": 0.6, "scatter": 0.6, "val_rand": 0.08, "glaze": 1}, "tip": "Tapped off a loaded brush"},
	{"name": "Sponge Wash", "cat": "Watercolor", "brush_size": 48.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 10, "gap": 0.4, "hard": 0.5, "opacity": 0.35, "turn_rand": 1.0, "size_rand": 0.4, "scatter": 0.35, "settle": 0.3, "grit_size": 0.8, "glaze": 1}, "tip": "For leaves, stone and texture"},
	{"name": "Dry Bristle", "cat": "Watercolor", "brush_size": 34.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 11, "print": 7, "gap": 0.04, "hard": 0.3, "opacity": 0.8, "lift": 0.3, "tooth": 0.6, "melt": 0.4, "grit_size": 0.8, "by": {"opacity": [["pressure", 0.5, 0.0]]}, "glaze": 1}, "tip": "Split hairs over rough paper"},
	{"name": "Grainy Blender", "cat": "Mixing", "brush_size": 34.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 3, "gap": 0.1, "turn_rand": 1.0, "opacity": 0.4, "hard": 0.1, "tooth": 0.6, "melt": 0.6, "grit_size": 0.6, "pick": 1.0, "paint": 0.0, "drag": 8.0}, "tip": "Rubs colors together, keeps the grain"},
	{"name": "Cloth Blender", "cat": "Mixing", "brush_size": 46.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 20, "gap": 0.14, "turn_rand": 1.0, "opacity": 0.22, "hard": 0.0, "pick": 1.0, "paint": 0.0, "drag": 10.0}, "tip": "Soft, wide and uneven"},
	{"name": "Spatter Spray", "cat": "Spray", "brush_size": 56.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 14, "gap": 0.22, "turn_rand": 1.0, "size_rand": 0.3, "hard": 0.4, "opacity": 0.9}, "tip": "Fine drops, denser in the middle"},
	{"name": "Toothbrush", "cat": "Spray", "brush_size": 60.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 11, "print": 13, "gap": 0.3, "turn_rand": 1.0, "size_rand": 0.5, "scatter": 0.35, "hard": 0.95}, "tip": "Flicked paint for stars and grit"},
	{"name": "Soft Air", "cat": "Spray", "brush_size": 50.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.1, "pen_look": {"body": 11, "print": 0, "gap": 0.1, "opacity": 0.09, "hard": 0.0, "by": {"opacity": [["pressure", 0.9, 0.0]]}}, "tip": "Very gentle, for light and shadow"},
	{"name": "Leafy Tree", "cat": "Nature", "brush_size": 54.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 17, "gap": 0.42, "turn_rand": 1.0, "size_rand": 0.4, "scatter": 0.5, "hard": 0.3, "val_rand": 0.22, "hue_rand": 0.03, "opacity": 0.95}, "tip": "Real leaves in many tones"},
	{"name": "Meadow", "cat": "Nature", "brush_size": 46.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 18, "gap": 0.16, "follow": 0, "turn_rand": 0.04, "size_rand": 0.6, "scatter": 0.25, "flip": 1, "hard": 0.3, "val_rand": 0.2, "hue_rand": 0.02}, "tip": "Blades of grass, tuft by tuft"},
	{"name": "Animal Fur", "cat": "Nature", "brush_size": 34.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 11, "print": 19, "gap": 0.16, "follow": 1, "turn": 270.0, "turn_rand": 0.06, "size_rand": 0.4, "flip": 1, "scatter": 0.15, "hard": 0.25, "opacity": 0.7, "val_rand": 0.2}, "tip": "Combed along your stroke"},
	{"name": "Rock", "cat": "Nature", "brush_size": 50.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 21, "gap": 0.4, "turn_rand": 1.0, "size_rand": 0.4, "scatter": 0.3, "hard": 0.45, "opacity": 0.8, "val_rand": 0.12}, "tip": "Cracked, grainy surfaces"},
	{"name": "Cloud Brush", "cat": "Nature", "brush_size": 64.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.3, "pen_look": {"body": 11, "print": 20, "gap": 0.22, "turn_rand": 1.0, "size_rand": 0.5, "scatter": 0.35, "hard": 0.05, "opacity": 0.16}, "tip": "Builds soft clouds and mist"},
	{"name": "Concrete", "cat": "Texture", "brush_size": 60.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 21, "gap": 0.3, "turn_rand": 1.0, "size_rand": 0.3, "scatter": 0.4, "hard": 0.2, "opacity": 0.3}, "tip": "Quiet surface for backgrounds"},
	{"name": "Grunge", "cat": "Texture", "brush_size": 60.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 21, "gap": 0.35, "turn_rand": 1.0, "size_rand": 0.5, "scatter": 0.4, "hard": 0.9, "lift": 0.4, "opacity": 0.85}, "tip": "Worn print and scratches"},
	{"name": "Crumpled", "cat": "Texture", "brush_size": 60.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 11, "gap": 0.4, "turn_rand": 1.0, "size_rand": 0.3, "scatter": 0.3, "hard": 0.3, "opacity": 0.45}, "tip": "Folds, like crushed paper"},
	{"name": "Gesture Lead", "cat": "Sketching", "brush_size": 7.0, "width_dynamics_mode": 0, "width_dynamics_strength": 1.0, "stroke_taper_mode": 1, "stroke_taper_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "soft": 0.6, "tooth": 1.0, "melt": 0.5, "grit_size": 0.45, "opacity": 0.9, "by": {"opacity": [["pressure", 0.95, 0.0, [0, 0.05, 0.3, 0.75, 1]]]}, "rough": 0.2, "edge_len": 0.25, "lead": 0.7}, "tip": "Whisper to bold, for poses"},
	{"name": "Storyboard", "cat": "Sketching", "brush_size": 6.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "stroke_taper_mode": 1, "stroke_taper_strength": 0.4, "pen_look": {"body": 8, "build": 0.7, "opacity": 0.85, "soft": 0.3, "tooth": 0.6, "melt": 0.6, "grit_size": 0.45, "streak": 0.15, "hairs": 8, "by": {"opacity": [["pressure", 0.6, 0.0]]}}, "tip": "Fast, dark and forgiving"},
	{"name": "Thumbnail Pen", "cat": "Sketching", "brush_size": 3.0, "width_dynamics_mode": 1, "width_dynamics_strength": 0.5, "stroke_taper_mode": 1, "stroke_taper_strength": 0.4, "pen_look": {"body": 8, "build": 1.0, "opacity": 0.9, "felt": 0.6, "tooth": 0.25, "melt": 0.6, "grit_size": 0.4}, "tip": "Small ideas, quick lines"},
	{"name": "Layout Pencil", "cat": "Sketching", "brush_size": 4.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "build": 1.0, "soft": 0.65, "tooth": 1.0, "melt": 0.6, "grit_size": 0.42, "opacity": 0.55, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.12, 0.42, 0.8, 1]]]}, "tint": 1.0, "grad": [[0.0, "6b8fb5"], [1.0, "6b8fb5"]], "lead": 0.7}, "tip": "Light construction under the final line"},
	{"name": "HB Pencil", "cat": "Pencils", "brush_size": 2.6, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "build": 1.0, "soft": 0.6, "tooth": 1.0, "melt": 0.68, "grit_size": 0.4, "opacity": 0.95, "by": {"opacity": [["pressure", 0.75, 0.0, [0, 0.24, 0.55, 0.86, 1]]]}, "smear": 0.2, "glaze": 1, "lead": 0.85}, "tip": "For writing and sketching"},
	{"name": "2B Pencil", "cat": "Pencils", "brush_size": 3.4, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "soft": 0.65, "tooth": 1.0, "melt": 0.58, "grit_size": 0.45, "opacity": 1.0, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.24, 0.55, 0.86, 1]]]}, "smear": 0.25, "glaze": 1, "lead": 0.7}, "tip": "Soft and dark"},
	{"name": "Mechanical", "cat": "Pencils", "brush_size": 1.6, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "soft": 0.4, "tooth": 1.0, "melt": 0.74, "grit_size": 0.35, "opacity": 0.95, "by": {"opacity": [["pressure", 0.5, 0.0]]}, "glaze": 1, "lead": 0.85}, "tip": "Always sharp"},
	{"name": "Colored Pencil", "cat": "Colored Pencils", "brush_size": 5.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.45, "pen_look": {"body": 8, "build": 1.0, "glaze": 1, "soft": 0.5, "tooth": 0.9, "melt": 0.7, "grit_size": 0.42, "grit_kind": 4, "rough": 0.15, "edge_len": 0.25, "opacity": 0.72, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.16, 0.5, 0.84, 1]]]}}, "tip": "Layer light strokes to mix colors"},
	{"name": "Fine Color", "cat": "Colored Pencils", "brush_size": 2.6, "width_dynamics_mode": 18, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 1.0, "glaze": 1, "soft": 0.4, "tooth": 0.9, "melt": 0.74, "grit_size": 0.36, "grit_kind": 4, "rough": 0.15, "edge_len": 0.25, "opacity": 0.78, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.16, 0.5, 0.84, 1]]]}}, "tip": "Hard lead with a sharp point, for details"},
	{"name": "Soft Core", "cat": "Colored Pencils", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "glaze": 1, "soft": 0.45, "tooth": 0.9, "melt": 0.76, "grit_size": 0.48, "grit_kind": 4, "rough": 0.15, "edge_len": 0.25, "opacity": 0.82, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.16, 0.5, 0.84, 1]]]}, "streak": 0.12, "hairs": 8}, "tip": "Creamy wax, rich after two layers"},
	{"name": "First Layer", "cat": "Colored Pencils", "brush_size": 11.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"body": 8, "build": 1.0, "glaze": 1, "soft": 0.7, "tooth": 0.9, "melt": 0.78, "grit_size": 0.5, "grit_kind": 4, "rough": 0.15, "edge_len": 0.25, "opacity": 0.34, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.16, 0.5, 0.84, 1]]]}}, "tip": "Pale and even, to start with"},
	{"name": "Side Color", "cat": "Colored Pencils", "brush_size": 28.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 11, "print": 2, "gap": 0.07, "tooth": 0.9, "melt": 0.6, "grit_size": 0.5, "opacity": 0.3, "hard": 0.1, "size_rand": 0.05, "by": {"opacity": [["pressure", 0.9, 0.0]]}, "glaze": 1}, "tip": "The side of the lead, for large areas"},
	{"name": "Oil Pencil", "cat": "Colored Pencils", "brush_size": 6.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.45, "pen_look": {"body": 8, "build": 1.0, "glaze": 1, "soft": 0.4, "tooth": 0.7, "melt": 0.86, "grit_size": 0.4, "grit_kind": 4, "rough": 0.15, "edge_len": 0.25, "opacity": 0.85, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.16, 0.5, 0.84, 1]]]}, "streak": 0.14, "hairs": 7}, "tip": "Smooth and strong, hardly any grain"},
	{"name": "Kids Pencil", "cat": "Colored Pencils", "brush_size": 4.5, "width_dynamics_mode": 18, "width_dynamics_strength": 0.25, "pen_look": {"body": 8, "build": 1.0, "glaze": 1, "soft": 0.5, "tooth": 0.9, "melt": 0.45, "grit_size": 0.7, "grit_kind": 4, "rough": 0.25, "edge_len": 0.25, "opacity": 0.5, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.16, 0.5, 0.84, 1]]]}}, "tip": "Hard and pale, shows the paper"},
	{"name": "Wax Pencil", "cat": "Colored Pencils", "brush_size": 7.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "soft": 0.35, "tooth": 0.9, "melt": 0.72, "grit_size": 0.55, "grit_kind": 4, "rough": 0.15, "edge_len": 0.25, "opacity": 0.92, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.16, 0.5, 0.84, 1]]]}, "streak": 0.15, "hairs": 8}, "tip": "Thick wax that covers what is below"},
	{"name": "Pastel Pencil", "cat": "Colored Pencils", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "soft": 0.6, "tooth": 0.9, "melt": 0.45, "grit_size": 0.7, "grit_kind": 1, "rough": 0.15, "edge_len": 0.25, "opacity": 0.8, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.16, 0.5, 0.84, 1]]]}}, "tip": "Powdery, light colors show on dark"},
	{"name": "White Pencil", "cat": "Colored Pencils", "brush_size": 4.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.45, "pen_look": {"body": 8, "build": 1.0, "soft": 0.5, "tooth": 0.9, "melt": 0.6, "grit_size": 0.45, "grit_kind": 4, "rough": 0.15, "edge_len": 0.25, "opacity": 0.95, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.16, 0.5, 0.84, 1]]]}, "tint": 1.0, "grad": [[0.0, "ffffff"], [1.0, "ffffff"]]}, "tip": "Lights and highlights over other colors"},
	{"name": "Cream Pencil", "cat": "Colored Pencils", "brush_size": 7.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"body": 8, "build": 1.0, "soft": 0.6, "tooth": 0.9, "melt": 0.85, "grit_size": 0.45, "grit_kind": 4, "rough": 0.15, "edge_len": 0.25, "opacity": 0.45, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.16, 0.5, 0.84, 1]]]}, "tint": 1.0, "grad": [[0.0, "fff6df"], [1.0, "fff6df"]]}, "tip": "Softens and lightens what is below"},
	{"name": "Shadow Pencil", "cat": "Colored Pencils", "brush_size": 6.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.45, "pen_look": {"body": 8, "build": 1.0, "glaze": 1, "soft": 0.5, "tooth": 0.9, "melt": 0.74, "grit_size": 0.45, "grit_kind": 4, "rough": 0.15, "edge_len": 0.25, "opacity": 0.5, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.16, 0.5, 0.84, 1]]]}, "tint": 1.0, "grad": [[0.0, "5b5f86"], [1.0, "5b5f86"]]}, "tip": "Cool violet gray, darkens any color"},
	{"name": "Two-Color Lead", "cat": "Colored Pencils", "brush_size": 6.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.45, "pen_look": {"body": 8, "build": 1.0, "glaze": 1, "soft": 0.5, "tooth": 0.9, "melt": 0.66, "grit_size": 0.45, "grit_kind": 4, "rough": 0.15, "edge_len": 0.25, "opacity": 0.62, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.16, 0.5, 0.84, 1]]]}, "mix": 0.9, "hue_rand": 0.03}, "tip": "Both of your colors in one lead"},
	{"name": "Rainbow Pencil", "cat": "Colored Pencils", "brush_size": 5.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.45, "pen_look": {"body": 8, "build": 1.0, "glaze": 1, "soft": 0.5, "tooth": 0.9, "melt": 0.66, "grit_size": 0.45, "grit_kind": 4, "rough": 0.15, "edge_len": 0.25, "opacity": 0.7, "by": {"opacity": [["pressure", 0.7, 0.0, [0, 0.16, 0.5, 0.84, 1]]], "tint": [["drift", 1.0, 0.0]]}, "tint": 1.0, "drift_len": 9.0, "grad": [[0.0, "d7263d"], [0.25, "f49d37"], [0.5, "3f9b57"], [0.75, "1b6ca8"], [1.0, "7a3e9d"]]}, "tip": "A lead with many colors"},
	{"name": "Water Pencil", "cat": "Colored Pencils", "brush_size": 5.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.45, "pen_look": {"body": 8, "build": 1.0, "glaze": 1, "soft": 0.5, "tooth": 0.9, "melt": 0.64, "grit_size": 0.5, "grit_kind": 4, "rough": 0.15, "edge_len": 0.25, "opacity": 0.66, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.16, 0.5, 0.84, 1]]]}}, "tip": "Go over it with Pencil Wash to dissolve it"},
	{"name": "Pencil Wash", "cat": "Colored Pencils", "brush_size": 20.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "pick": 1.0, "paint": 0.0, "drag": 9.0, "soft": 0.35, "wet": 0.45, "bleed": 0.12, "cloud": 0.25, "opacity": 0.85}, "tip": "Dissolves pencil into watercolor"},
	{"name": "Color Blender", "cat": "Colored Pencils", "brush_size": 12.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 0.6, "pick": 1.0, "paint": 0.0, "drag": 2.2, "soft": 0.6, "tooth": 0.25, "melt": 0.9, "grit_size": 0.4, "opacity": 0.8}, "tip": "Colorless wax, melts layers together"},
	{"name": "Burnisher", "cat": "Colored Pencils", "brush_size": 9.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 0.8, "pick": 1.0, "paint": 0.0, "drag": 1.4, "soft": 0.35, "opacity": 0.96, "streak": 0.1, "hairs": 8, "by": {"opacity": [["pressure", 0.4, 0.0]]}}, "tip": "Presses the wax flat, no paper left"},
	{"name": "Solvent", "cat": "Colored Pencils", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "pick": 1.0, "paint": 0.0, "drag": 3.5, "soft": 0.6, "opacity": 0.8, "cloud": 0.12}, "tip": "Spirit on a brush, smooth like paint"},
	{"name": "Bristle Mixer", "cat": "Mixing", "brush_size": 34.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 11, "print": 7, "gap": 0.04, "opacity": 0.75, "hard": 0.3, "lift": 0.25, "pick": 1.0, "paint": 0.0, "drag": 9.0}, "tip": "Drags wet paint in fine lines"},
	{"name": "Pencil", "cat": "Pencils", "brush_size": 3.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.45, "pen_look": {"body": 8, "build": 1.0, "soft": 0.7, "tooth": 1.0, "melt": 0.55, "grit_size": 0.45, "opacity": 0.95, "by": {"opacity": [["pressure", 0.85, 0.0, [0, 0.2, 0.5, 0.85, 1]], ["tilt", -0.8, 0.0, [0, 0, 0.25, 0.8, 1]]]}, "more": [{"body": 8, "glaze": 1, "build": 0.7, "side": 1.0, "soft": 0.25, "streak": 0.25, "hairs": 18, "tooth": 1.0, "melt": 0.45, "grit_kind": 4, "grit_size": 0.55, "opacity": 1.0, "wide": 6.0, "by": {"opacity": [["tilt", 1.0, 0.0, [0, 0, 0.25, 0.8, 1]], ["pressure", 0.7, 0.0]]}}], "smear": 0.2, "glaze": 1, "lead": 0.7}, "tip": "Lay the pen down to shade with the side"},
	{"name": "4B Pencil", "cat": "Pencils", "brush_size": 5.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.55, "pen_look": {"body": 8, "build": 1.0, "soft": 0.75, "tooth": 1.0, "melt": 0.5, "grit_size": 0.5, "opacity": 1.0, "by": {"opacity": [["pressure", 0.85, 0.0, [0, 0.12, 0.42, 0.8, 1]]]}, "rough": 0.25, "edge_len": 0.25, "smear": 0.35, "glaze": 1, "lead": 0.55}, "tip": "Grainy, for drawing"},
	{"name": "4H Pencil", "cat": "Pencils", "brush_size": 1.7, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 1.0, "soft": 0.5, "tooth": 1.0, "melt": 0.75, "grit_size": 0.35, "opacity": 0.42, "by": {"opacity": [["pressure", 0.6, 0.0]]}, "glaze": 1, "lead": 1.0}, "tip": "Hard and pale, for construction lines"},
	{"name": "8B Pencil", "cat": "Pencils", "brush_size": 9.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "soft": 0.6, "tooth": 1.0, "melt": 0.4, "grit_size": 0.6, "opacity": 1.0, "by": {"opacity": [["pressure", 0.85, 0.0, [0, 0.12, 0.42, 0.8, 1]]]}, "grit_kind": 4, "rough": 0.4, "edge_len": 0.2, "streak": 0.2, "hairs": 10, "smear": 0.5, "glaze": 1, "lead": 0.4}, "tip": "Very soft, for deep shadows"},
	{"name": "Side Shading", "cat": "Pencils", "brush_size": 28.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.6, "side": 1.0, "soft": 0.25, "streak": 0.25, "hairs": 20, "tooth": 1.0, "melt": 0.5, "grit_kind": 4, "grit_size": 0.55, "opacity": 0.85, "by": {"opacity": [["pressure", 0.85, 0.0]]}, "smear": 0.5, "glaze": 1, "lead": 0.7}, "tip": "One firm edge, one that fades"},
	{"name": "Quick Shade", "cat": "Pencils", "brush_size": 24.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.5, "soft": 0.45, "streak": 0.55, "hairs": 22, "tooth": 1.0, "melt": 0.7, "grit_kind": 4, "grit_size": 0.6, "opacity": 0.7, "by": {"opacity": [["pressure", 0.8, 0.0]]}, "glaze": 1, "lead": 0.7}, "tip": "Fills areas on laid paper"},
	{"name": "Smooth Shade", "cat": "Pencils", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.5, "soft": 1.0, "tooth": 0.75, "melt": 0.85, "grit_kind": 4, "grit_size": 0.4, "opacity": 0.5, "by": {"opacity": [["pressure", 0.9, 0.0]]}, "glaze": 1, "lead": 0.7}, "tip": "Even tones without lines"},
	{"name": "Soft to Thin", "cat": "Pencils", "brush_size": 18.0, "width_dynamics_mode": 24, "width_dynamics_strength": 1.0, "pen_look": {"body": 8, "build": 1.0, "soft": 0.6, "tooth": 1.0, "melt": 0.5, "grit_kind": 4, "grit_size": 0.5, "opacity": 1.0, "by": {"opacity": [["pressure", 0.95, 0.0, [0, 0.1, 0.25, 0.6, 1]]]}, "glaze": 1, "lead": 0.7}, "tip": "Light shades wide, hard draws a thin line"},
	{"name": "Chisel Point", "cat": "Pencils", "brush_size": 12.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.75, "nib_angle_deg": 55.0, "pen_look": {"body": 8, "build": 1.0, "soft": 0.25, "tooth": 1.0, "melt": 0.4, "grit_size": 0.6, "opacity": 1.0, "by": {"opacity": [["pressure", 0.85, 0.0, [0, 0.12, 0.42, 0.8, 1]]]}, "grit_kind": 4, "rough": 0.2, "edge_len": 0.3, "streak": 0.3, "hairs": 10, "glaze": 1, "lead": 0.7}, "tip": "Cut flat, for hatching and lettering"},
	{"name": "Sandy Lead", "cat": "Pencils", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "soft": 0.45, "tooth": 1.0, "melt": 0.12, "grit_size": 0.5, "opacity": 1.0, "by": {"opacity": [["pressure", 0.7, 0.0]]}, "grit_kind": 5, "rough": 0.3, "edge_len": 0.3, "glaze": 1, "lead": 0.7}, "tip": "Breaks up into small grains"},
	{"name": "Fine Lines", "cat": "Pencils", "brush_size": 34.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.8, "soft": 0.75, "streak": 1.0, "hairs": 46, "parch": 0.42, "tooth": 0.7, "melt": 0.7, "grit_size": 0.4, "opacity": 0.75, "by": {"opacity": [["pressure", 0.8, 0.0]]}, "glaze": 1, "lead": 0.7}, "tip": "Many thin lines in one stroke"},
	{"name": "Burnished", "cat": "Pencils", "brush_size": 16.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.8, "pen_look": {"body": 8, "build": 1.0, "soft": 0.5, "streak": 0.4, "hairs": 26, "tooth": 0.35, "melt": 1.0, "grit_size": 0.4, "feather": 0.5, "opacity": 0.95, "by": {"opacity": [["pressure", 0.8, 0.0]]}, "glaze": 1, "lead": 0.7}, "tip": "Pressed so hard that it shines"},
	{"name": "Graphite Stick", "cat": "Pencils", "brush_size": 18.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.4, "nib_angle_deg": 45.0, "pen_look": {"body": 8, "build": 1.0, "soft": 0.3, "tooth": 1.0, "melt": 0.4, "grit_size": 0.7, "opacity": 0.95, "by": {"opacity": [["pressure", 0.8, 0.0]]}, "grit_kind": 4, "rough": 0.35, "edge_len": 0.3, "streak": 0.3, "hairs": 14, "smear": 0.5, "glaze": 1, "lead": 0.7}, "tip": "Broad and rubbed into the paper"},
	{"name": "Flat Pencil", "cat": "Pencils", "brush_size": 8.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.8, "nib_angle_deg": 40.0, "pen_look": {"body": 8, "build": 1.0, "soft": 0.45, "tooth": 1.0, "melt": 0.5, "grit_size": 0.5, "opacity": 0.95, "by": {"opacity": [["pressure", 0.7, 0.0]]}, "rough": 0.2, "edge_len": 0.3, "glaze": 1, "lead": 0.7}, "tip": "Flat lead, thick and thin"},
	{"name": "Blue Pencil", "cat": "Colored Pencils", "brush_size": 3.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.45, "pen_look": {"body": 8, "build": 1.0, "soft": 0.7, "tooth": 1.0, "melt": 0.6, "grit_size": 0.45, "opacity": 0.85, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.12, 0.42, 0.8, 1]]]}, "tint": 1.0, "grad": [[0.0, "4f93d2"], [1.0, "4f93d2"]]}, "tip": "Light blue, to draw the ink over later"},
	{"name": "Red Pencil", "cat": "Colored Pencils", "brush_size": 3.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.45, "pen_look": {"body": 8, "build": 1.0, "soft": 0.7, "tooth": 1.0, "melt": 0.6, "grit_size": 0.45, "opacity": 0.85, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.12, 0.42, 0.8, 1]]]}, "tint": 1.0, "grad": [[0.0, "d9583f"], [1.0, "d9583f"]]}, "tip": "For figure and pose sketches"},
	{"name": "Loose Sketch", "cat": "Pencils", "brush_size": 2.6, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "soft": 0.65, "tooth": 1.0, "melt": 0.55, "grit_size": 0.45, "opacity": 0.8, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.12, 0.42, 0.8, 1]]]}, "wiggle": 0.15, "wiggle_len": 9.0, "more": [{"body": 8, "build": 1.0, "soft": 0.65, "tooth": 1.0, "melt": 0.55, "grit_size": 0.45, "opacity": 0.5, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.12, 0.42, 0.8, 1]]]}, "wiggle": 0.9, "wiggle_len": 14.0, "wide": 0.8}], "smear": 0.3, "glaze": 1, "lead": 0.7}, "tip": "Draws every line twice, a little off"},
	{"name": "Smudged", "cat": "Pencils", "brush_size": 4.5, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "soft": 0.7, "tooth": 1.0, "melt": 0.5, "grit_size": 0.5, "opacity": 0.95, "by": {"opacity": [["pressure", 0.8, 0.0, [0, 0.12, 0.42, 0.8, 1]]]}, "more": [{"body": 8, "build": 0.3, "soft": 1.0, "tooth": 0.4, "melt": 1.0, "grit_size": 0.4, "opacity": 0.16, "wide": 4.5, "under": 1}], "glaze": 1, "lead": 0.7}, "tip": "Soft lead with a rubbed shadow"},
	{"name": "Charcoal", "cat": "Charcoal", "brush_size": 16.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "soft": 0.2, "tooth": 1.0, "melt": 0.16, "grit_size": 0.7, "opacity": 1.0, "by": {"opacity": [["pressure", 0.75, 0.0]]}, "grit_kind": 6, "rough": 0.7, "edge_len": 0.35, "streak": 0.35, "hairs": 12, "smear": 0.55}, "tip": "Willow stick, breaks up into flakes"},
	{"name": "Vine Charcoal", "cat": "Charcoal", "brush_size": 20.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "soft": 0.75, "tooth": 1.0, "melt": 0.4, "grit_size": 0.55, "opacity": 0.85, "by": {"opacity": [["pressure", 0.85, 0.0]]}, "grit_kind": 6, "rough": 0.4, "edge_len": 0.3, "streak": 0.6, "hairs": 22, "smear": 0.45}, "tip": "Light and wispy"},
	{"name": "Charcoal Side", "cat": "Charcoal", "brush_size": 46.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.7, "side": 0.6, "streak": 0.5, "hairs": 26, "rough": 0.35, "edge_len": 0.4, "tooth": 1.0, "grit_kind": 6, "melt": 0.2, "grit_size": 0.9, "opacity": 1.0, "by": {"opacity": [["pressure", 0.75, 0.0]]}, "smear": 0.65}, "tip": "The whole side, for large areas"},
	{"name": "Charcoal Pen", "cat": "Charcoal", "brush_size": 5.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "pen_look": {"body": 8, "build": 1.0, "soft": 0.4, "tooth": 1.0, "melt": 0.35, "grit_size": 0.45, "opacity": 1.0, "by": {"opacity": [["pressure", 0.75, 0.0, [0, 0.12, 0.42, 0.8, 1]]]}, "grit_kind": 1, "rough": 0.45, "edge_len": 0.25}, "tip": "For details and edges"},
	{"name": "Compressed", "cat": "Charcoal", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.55, "pen_look": {"body": 8, "build": 1.0, "soft": 0.35, "tooth": 1.0, "melt": 0.3, "grit_size": 0.8, "opacity": 1.0, "by": {"opacity": [["pressure", 0.8, 0.0]]}, "grit_kind": 4, "rough": 0.3, "edge_len": 0.3}, "tip": "Dense black on laid paper"},
	{"name": "Charcoal Block", "cat": "Charcoal", "brush_size": 40.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.35, "nib_angle_deg": 20.0, "pen_look": {"body": 8, "build": 0.8, "soft": 0.2, "rough": 0.3, "edge_len": 0.4, "streak": 0.75, "hairs": 40, "tooth": 1.0, "melt": 0.35, "grit_kind": 4, "grit_size": 0.5, "opacity": 1.0, "by": {"opacity": [["pressure", 0.75, 0.0]]}, "smear": 0.65}, "tip": "Square block with fine streaks"},
	{"name": "Ghost Lines", "cat": "Charcoal", "brush_size": 14.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "pen_look": {"body": 8, "build": 1.0, "soft": 0.3, "rough": 0.3, "streak": 0.6, "hairs": 16, "parch": 0.5, "tooth": 1.0, "melt": 0.3, "grit_kind": 1, "grit_size": 0.5, "opacity": 0.75, "by": {"opacity": [["pressure", 0.7, 0.0]]}}, "tip": "Barely touches the paper, to lay things out"},
	{"name": "Dusty Charcoal", "cat": "Charcoal", "brush_size": 30.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 0.5, "soft": 1.0, "tooth": 0.8, "grit_kind": 5, "melt": 0.7, "grit_size": 0.35, "opacity": 0.75, "by": {"opacity": [["pressure", 0.9, 0.0]]}, "smear": 0.5}, "tip": "Already half rubbed in"},
	{"name": "Chamois", "cat": "Charcoal", "brush_size": 52.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.4, "soft": 1.0, "cloud": 0.8, "tooth": 0.75, "grit_kind": 6, "melt": 0.8, "grit_size": 0.6, "opacity": 0.4, "by": {"opacity": [["pressure", 0.8, 0.0]]}}, "tip": "Cloudy tone, as from a dusty cloth"},
	{"name": "Pressed Coal", "cat": "Charcoal", "brush_size": 11.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "build": 1.0, "soft": 0.1, "tooth": 1.0, "melt": 0.4, "grit_size": 0.5, "opacity": 1.0, "by": {"opacity": [["pressure", 0.4, 0.0]]}, "grit_kind": 6, "rough": 0.5, "edge_len": 0.35}, "tip": "For the darkest black"},
	{"name": "Conte Crayon", "cat": "Charcoal", "brush_size": 10.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.35, "nib_angle_deg": 30.0, "pen_look": {"body": 8, "build": 1.0, "soft": 0.25, "tooth": 1.0, "melt": 0.35, "grit_size": 0.7, "opacity": 1.0, "by": {"opacity": [["pressure", 0.7, 0.0]], "tint": [["drift", 1.0, 0.0]]}, "grit_kind": 0, "rough": 0.4, "edge_len": 0.3, "streak": 0.3, "hairs": 12, "tint": 1.0, "grad": [[0.0, "8a3b22"], [1.0, "a5502f"]], "smear": 0.45}, "tip": "Red-brown, for portraits"},
	{"name": "Soft Pastel", "cat": "Charcoal", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 0.7, "soft": 0.55, "rough": 0.3, "edge_len": 0.3, "tooth": 0.8, "melt": 0.6, "grit_kind": 1, "grit_size": 0.45, "hue_rand": 0.01, "opacity": 1.0, "by": {"opacity": [["pressure", 0.65, 0.0]]}, "smear": 0.5, "pick": 0.35, "paint": 0.8, "drag": 2.5}, "tip": "Rich pigment, a little dusty"},
	{"name": "Hard Pastel", "cat": "Charcoal", "brush_size": 10.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "soft": 0.2, "tooth": 1.0, "melt": 0.3, "grit_size": 0.5, "opacity": 1.0, "by": {"opacity": [["pressure", 0.65, 0.0]]}, "grit_kind": 2, "rough": 0.35, "edge_len": 0.3, "smear": 0.55, "pick": 0.3, "paint": 0.85, "drag": 2.0}, "tip": "Catches the weave of the paper"},
	{"name": "Oil Pastel", "cat": "Charcoal", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 1.0, "rough": 0.5, "edge_len": 0.4, "streak": 0.55, "hairs": 16, "relief": 0.25, "tooth": 0.8, "melt": 0.55, "grit_kind": 1, "grit_size": 0.7, "opacity": 1.0, "by": {"opacity": [["pressure", 0.45, 0.0]]}, "smear": 0.4, "pick": 0.45, "paint": 0.75, "drag": 3.0}, "tip": "Greasy and streaky"},
	{"name": "Chalk", "cat": "Charcoal", "brush_size": 11.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 1.0, "soft": 0.2, "tooth": 1.0, "melt": 0.12, "grit_size": 0.7, "opacity": 1.0, "by": {"opacity": [["pressure", 0.65, 0.0]]}, "grit_kind": 1, "rough": 0.6, "edge_len": 0.3, "smear": 0.5, "pick": 0.3, "paint": 0.85, "drag": 2.0}, "tip": "Dry and crumbly, best on dark paper"},
	{"name": "Sidewalk Chalk", "cat": "Charcoal", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "soft": 0.25, "tooth": 1.0, "melt": 0.15, "grit_size": 1.6, "opacity": 0.95, "by": {"opacity": [["pressure", 0.5, 0.0]]}, "grit_kind": 1, "rough": 0.6, "edge_len": 0.3, "streak": 0.2, "hairs": 14, "smear": 0.55}, "tip": "Big chalk on rough ground"},
	{"name": "Crayon", "cat": "Charcoal", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 1.0, "rough": 0.55, "edge_len": 0.3, "streak": 0.3, "hairs": 9, "tooth": 1.0, "melt": 0.3, "grit_kind": 0, "grit_size": 1.0, "opacity": 0.9, "by": {"opacity": [["pressure", 0.55, 0.0]]}, "smear": 0.45, "glaze": 1}, "tip": "Waxy, like in first grade"},
	{"name": "Hair Brush", "cat": "Ink", "brush_size": 14.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.8, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "lift": 0.75, "parch": 0.1, "hairs": 22, "streak": 0.1, "rough": 0.15}, "tip": "Splits into hairs with a light touch"},
	{"name": "Rough Ink", "cat": "Ink", "brush_size": 5.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.8, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "rough": 0.9, "edge_len": 0.35, "parch": 0.3, "hairs": 8, "by": {"parch": [["speed", 0.85, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}}, "tip": "Frays on rough paper, drier when quick"},
	{"name": "Worn G-Pen", "cat": "Ink", "brush_size": 5.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.8, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "rough": 0.45, "edge_len": 0.3, "tooth": 0.85, "melt": 0.12, "grit_kind": 4, "grit_size": 0.5, "by": {"opacity": [["pressure", 0.7, 0.0, [0, 0.35, 0.8, 1, 1]]]}}, "tip": "Grainy at first, solid when you press"},
	{"name": "Scratchy Nib", "cat": "Ink", "brush_size": 3.0, "width_dynamics_mode": 1, "width_dynamics_strength": 1.0, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "rough": 0.8, "edge_len": 0.3, "parch": 0.25, "hairs": 5, "by": {"parch": [["speed", 0.85, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}}, "tip": "A nib that catches the paper"},
	{"name": "Burnt", "cat": "Ink", "brush_size": 11.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "pen_look": {"body": 8, "build": 1.0, "rough": 0.9, "edge_len": 0.4, "tooth": 1.0, "melt": 0.02, "grit_kind": 5, "grit_size": 1.0, "by": {"opacity": [["pressure", 0.55, 0.0]]}}, "tip": "Eaten away into dots"},
	{"name": "Diluted Ink", "cat": "Ink", "brush_size": 12.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.75, "nib_angle_deg": 35.0, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.5, "wet": 0.7, "bleed": 0.15, "cloud": 0.35, "stay": 12}, "tip": "Watered ink with a darker rim"},
	{"name": "Rough Brush", "cat": "Ink", "brush_size": 16.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.9, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "rough": 0.75, "edge_len": 0.5, "parch": 0.45, "hairs": 24, "by": {"parch": [["speed", 0.85, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}}, "tip": "Dries up when you are quick"},
	{"name": "Fude Pen", "cat": "Ink", "brush_size": 9.0, "width_dynamics_mode": 20, "width_dynamics_strength": 1.0, "stroke_taper_mode": 5, "stroke_taper_strength": 0.8, "pen_look": {"body": 8, "build": 1.0, "rough": 0.2, "edge_len": 0.5, "parch": 0.38, "hairs": 22, "by": {"parch": [["speed", 0.85, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}}, "tip": "Japanese brush pen, from hairline to thick"},
	{"name": "Big Fude", "cat": "Ink", "brush_size": 22.0, "width_dynamics_mode": 20, "width_dynamics_strength": 0.9, "stroke_taper_mode": 5, "stroke_taper_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "rough": 0.4, "edge_len": 0.4, "parch": 0.5, "hairs": 38, "streak": 0.15, "by": {"parch": [["speed", 0.85, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}}, "tip": "Large brush with long dry streaks"},
	{"name": "Flat Rake", "cat": "Ink", "brush_size": 26.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.7, "nib_angle_deg": 35.0, "pen_look": {"body": 8, "build": 1.0, "parch": 0.55, "hairs": 20, "rough": 0.25, "edge_len": 0.4, "lift": 0.35, "by": {"parch": [["speed", 0.85, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}}, "tip": "Split bristles, for hair and speed lines"},
	{"name": "Dry Ink Brush", "cat": "Ink", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "stroke_taper_mode": 5, "stroke_taper_strength": 0.4, "pen_look": {"body": 8, "build": 1.0, "rough": 0.6, "edge_len": 0.4, "parch": 0.5, "hairs": 34, "tooth": 0.6, "melt": 0.1, "grit_kind": 6, "grit_size": 0.7}, "tip": "Mostly paper, some ink"},
	{"name": "Sumi", "cat": "Ink", "brush_size": 15.0, "width_dynamics_mode": 20, "width_dynamics_strength": 1.0, "stroke_taper_mode": 5, "stroke_taper_strength": 0.7, "pen_look": {"body": 8, "build": 1.0, "streak": 0.45, "hairs": 30, "rough": 0.3, "parch": 0.3, "load": 140, "opacity": 0.95, "by": {"opacity": [["pressure", 0.45, 0.0]], "parch": [["speed", 0.85, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}}, "tip": "Black ink that slowly runs out"},
	{"name": "Dry Sumi", "cat": "Ink", "brush_size": 18.0, "width_dynamics_mode": 20, "width_dynamics_strength": 0.8, "stroke_taper_mode": 5, "stroke_taper_strength": 0.4, "pen_look": {"body": 8, "build": 1.0, "streak": 0.4, "hairs": 34, "rough": 0.45, "edge_len": 0.4, "parch": 0.42, "load": 40, "opacity": 0.95, "by": {"opacity": [["pressure", 0.35, 0.0]]}}, "tip": "Ends in dry streaks"},
	{"name": "Ink Gaps", "cat": "Ink", "brush_size": 7.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "rough": 0.4, "edge_len": 0.5, "parch": 0.62, "hairs": 3, "by": {"parch": [["speed", 0.85, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}}, "tip": "Skips and catches again"},
	{"name": "Bamboo", "cat": "Ink", "brush_size": 10.0, "width_dynamics_mode": 20, "width_dynamics_strength": 1.0, "stroke_taper_mode": 5, "stroke_taper_strength": 0.9, "pen_look": {"body": 8, "build": 1.0, "streak": 0.3, "hairs": 14, "rough": 0.25, "load": 90, "lift": 0.35, "opacity": 0.92, "by": {"opacity": [["pressure", 0.4, 0.0]]}}, "tip": "Leaves and stems in one stroke"},
	{"name": "Ink and Wash", "cat": "Ink", "brush_size": 3.0, "width_dynamics_mode": 1, "width_dynamics_strength": 0.9, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "rough": 0.4, "edge_len": 0.4, "more": [{"body": 8, "glaze": 1, "opacity": 0.24, "wet": 0.55, "bleed": 0.45, "cloud": 0.45, "wide": 7.0, "under": 1, "offset": 0.35}]}, "tip": "A line that brings its own gray wash"},
	{"name": "Reed Pen", "cat": "Ink", "brush_size": 8.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.75, "nib_angle_deg": 35.0, "pen_look": {"body": 8, "build": 1.0, "rough": 0.4, "edge_len": 0.6, "parch": 0.12, "hairs": 10}, "tip": "Cut by hand, a bit clumsy"},
	{"name": "Flat Oil", "cat": "Paint", "brush_size": 28.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 1.0, "streak": 0.6, "hairs": 22, "relief": 0.65, "lip": 0.4, "skin": 0.15, "gloss": 0.35, "rough": 0.12, "edge_len": 0.5, "load": 240, "lift": 0.2, "pick": 0.45, "paint": 1.0, "drag": 4.0, "thin": 0.14, "blend": 0.5, "marble": 0.3, "hair_tint": 0.3}, "tip": "Bristle marks that catch the light"},
	{"name": "Round Oil", "cat": "Paint", "brush_size": 16.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "stroke_taper_mode": 5, "stroke_taper_strength": 0.35, "pen_look": {"body": 8, "build": 1.0, "streak": 0.6, "hairs": 16, "relief": 0.6, "lip": 0.4, "skin": 0.15, "gloss": 0.35, "rough": 0.1, "edge_len": 0.5, "load": 200, "lift": 0.3, "pick": 0.45, "paint": 1.0, "drag": 4.0, "thin": 0.12, "blend": 0.5, "marble": 0.25, "hair_tint": 0.25}, "tip": "For shapes and edges"},
	{"name": "Filbert", "cat": "Paint", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "stroke_taper_mode": 5, "stroke_taper_strength": 0.2, "pen_look": {"body": 8, "build": 1.0, "streak": 0.6, "hairs": 24, "relief": 0.55, "lip": 0.55, "skin": 0.1, "gloss": 0.35, "rough": 0.1, "pick": 0.5, "paint": 1.0, "drag": 4.0, "thin": 0.18, "blend": 0.6, "marble": 0.25, "hair_tint": 0.3}, "tip": "Soft, rounded flat brush"},
	{"name": "Oil Paint", "cat": "Paint", "brush_size": 22.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 1.0, "streak": 0.6, "hairs": 22, "relief": 0.6, "lip": 0.4, "skin": 0.15, "gloss": 0.35, "marble": 0.5, "hue_rand": 0.012, "sat_rand": 0.06, "pick": 0.5, "paint": 1.0, "drag": 4.0, "thin": 0.12, "blend": 0.45, "hair_tint": 0.35}, "tip": "Not quite stirred, with lighter streaks"},
	{"name": "Impasto", "cat": "Paint", "brush_size": 34.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 1.0, "streak": 0.5, "hairs": 15, "relief": 1.0, "lip": 0.8, "skin": 0.35, "gloss": 0.5, "knife": 0.35, "tear": 0.2, "pick": 0.35, "paint": 1.0, "drag": 4.0, "blend": 0.4, "marble": 0.35, "hair_tint": 0.4}, "tip": "Paint so thick it stands up"},
	{"name": "Juicy Oil", "cat": "Paint", "brush_size": 26.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 1.0, "streak": 0.4, "hairs": 18, "relief": 0.85, "lip": 0.7, "skin": 0.05, "gloss": 0.9, "marble": 0.35, "pick": 0.55, "paint": 1.0, "drag": 4.0, "thin": 0.08, "blend": 0.4, "hair_tint": 0.25}, "tip": "Wet and shiny, straight from the tube"},
	{"name": "Palette Knife", "cat": "Paint", "brush_size": 34.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.45, "nib_angle_deg": 60.0, "pen_look": {"body": 8, "build": 1.0, "knife": 1.0, "hairs": 10, "relief": 0.85, "lip": 0.85, "skin": 0.45, "gloss": 0.35, "tear": 0.5, "parch": 0.1, "pick": 0.45, "paint": 1.0, "drag": 4.0, "blend": 0.35, "marble": 0.45}, "tip": "Flat paint with hard ridges"},
	{"name": "Smooth Knife", "cat": "Paint", "brush_size": 38.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.35, "nib_angle_deg": 60.0, "pen_look": {"body": 8, "build": 1.0, "knife": 1.0, "hairs": 5, "relief": 0.5, "lip": 1.0, "skin": 0.25, "gloss": 0.45, "tear": 0.2, "pick": 0.5, "paint": 1.0, "drag": 4.0, "blend": 0.35, "marble": 0.3}, "tip": "Spread evenly, with a clean rim"},
	{"name": "Rough Knife", "cat": "Paint", "brush_size": 34.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.4, "nib_angle_deg": 60.0, "pen_look": {"body": 8, "build": 1.0, "knife": 1.0, "hairs": 8, "relief": 0.75, "lip": 0.6, "skin": 0.95, "gloss": 0.2, "tear": 0.85, "parch": 0.24}, "tip": "Dry paint that tears and leaves gaps"},
	{"name": "Marbled Knife", "cat": "Paint", "brush_size": 36.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.35, "ink_color2": "f3c623", "nib_angle_deg": 60.0, "pen_look": {"body": 8, "build": 1.0, "knife": 0.85, "hairs": 12, "relief": 0.8, "lip": 0.8, "skin": 0.3, "gloss": 0.45, "tear": 0.35, "twin": 1.0, "marble": 0.6, "pick": 0.35, "paint": 1.0, "drag": 4.0}, "tip": "Two colors, scraped on together"},
	{"name": "Knife Detail", "cat": "Paint", "brush_size": 9.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.6, "nib_angle_deg": 45.0, "pen_look": {"body": 8, "build": 1.0, "knife": 1.0, "hairs": 4, "relief": 0.9, "lip": 1.0, "skin": 0.3, "gloss": 0.5, "tear": 0.25}, "tip": "The edge of the knife, for lines"},
	{"name": "Dry Brush", "cat": "Paint", "brush_size": 28.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 1.0, "streak": 0.3, "hairs": 40, "relief": 0.3, "rough": 0.3, "edge_len": 0.4, "parch": 0.5, "load": 70, "tooth": 0.55, "melt": 0.25, "grit_kind": 2, "grit_size": 0.9, "smear": 0.7}, "tip": "Drags over the canvas"},
	{"name": "On Canvas", "cat": "Paint", "brush_size": 30.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.25, "pen_look": {"body": 8, "build": 1.0, "streak": 0.35, "hairs": 28, "relief": 0.5, "lip": 0.2, "skin": 0.15, "gloss": 0.2, "weave": 0.6, "grit_kind": 2, "grit_size": 1.2, "tooth": 0.35, "melt": 0.4, "pick": 0.4, "paint": 1.0, "drag": 4.0, "thin": 0.22, "blend": 0.4, "marble": 0.25, "hair_tint": 0.25, "smear": 0.5}, "tip": "Thin paint that shows the weave"},
	{"name": "Scumble", "cat": "Paint", "brush_size": 36.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.7, "soft": 0.55, "rough": 0.3, "streak": 0.4, "hairs": 30, "tooth": 1.0, "melt": 0.3, "grit_kind": 2, "grit_size": 1.0, "opacity": 0.8, "by": {"opacity": [["pressure", 0.75, 0.0]]}}, "tip": "A thin veil of paint on canvas"},
	{"name": "Double Loaded", "cat": "Paint", "brush_size": 28.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "ink_color2": "light", "pen_look": {"body": 8, "build": 1.0, "streak": 0.6, "hairs": 26, "relief": 0.55, "lip": 0.3, "skin": 0.15, "gloss": 0.35, "twin": 1.0, "marble": 0.22}, "tip": "Two paints on one brush, for petals"},
	{"name": "Acrylic", "cat": "Paint", "brush_size": 22.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.25, "pen_look": {"body": 8, "build": 1.0, "streak": 0.4, "hairs": 28, "relief": 0.35, "lip": 0.35, "skin": 0.1, "gloss": 0.2, "rough": 0.1, "edge_len": 0.6, "thin": 0.12, "pick": 0.16, "paint": 1.0, "drag": 3.0}, "tip": "Even color with fine streaks"},
	{"name": "Heavy Body", "cat": "Paint", "brush_size": 28.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.25, "pen_look": {"body": 8, "build": 1.0, "streak": 0.45, "hairs": 20, "relief": 0.8, "lip": 0.6, "skin": 0.3, "gloss": 0.12, "parch": 0.06, "pick": 0.2, "paint": 1.0, "drag": 4.0, "blend": 0.3, "marble": 0.2, "hair_tint": 0.2}, "tip": "Thick acrylic, dries matte"},
	{"name": "Gouache", "cat": "Paint", "brush_size": 20.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"body": 8, "build": 1.0, "streak": 0.3, "hairs": 34, "relief": 0.1, "skin": 0.3, "rough": 0.2, "edge_len": 0.5, "parch": 0.1, "load": 200, "thin": 0.15, "pick": 0.22, "paint": 1.0, "drag": 3.0, "opacity": 0.94}, "tip": "Flat and matte, dry at the end"},
	{"name": "House Paint", "cat": "Paint", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "streak": 0.5, "hairs": 30, "relief": 0.35, "lip": 0.5, "skin": 0.05, "gloss": 0.5, "rough": 0.1, "drip": 0.5, "drip_len": 4.0}, "tip": "Too much paint, so it runs"},
	{"name": "Fan Brush", "cat": "Paint", "brush_size": 38.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 1.0, "streak": 0.4, "hairs": 18, "relief": 0.4, "lip": 0.1, "skin": 0.15, "gloss": 0.35, "lift": 0.8, "parch": 0.45, "rough": 0.2, "pick": 0.4, "paint": 1.0, "drag": 4.0, "thin": 0.15, "blend": 0.4, "marble": 0.25, "hair_tint": 0.3}, "tip": "Thin separate hairs, for grass and fur"},
	{"name": "Enamel", "cat": "Paint", "brush_size": 10.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "build": 1.0, "relief": 0.8, "gloss": 0.9}, "tip": "Glossy and round"},
	{"name": "Fresco", "cat": "Paint", "brush_size": 28.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 0.6, "relief": 0.25, "streak": 0.25, "hairs": 24, "skin": 0.8, "rough": 0.3, "edge_len": 0.4, "opacity": 0.92, "tooth": 0.5, "melt": 0.5, "grit_kind": 1, "grit_size": 1.6}, "tip": "Color on an old wall"},
	{"name": "Egg Tempera", "cat": "Paint", "brush_size": 7.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "streak": 0.6, "hairs": 9, "rough": 0.12, "opacity": 0.55, "lift": 0.3, "thin": 0.25}, "tip": "Fine strokes, layer by layer"},
	{"name": "Short Dabs", "cat": "Paint", "brush_size": 20.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.25, "pen_look": {"body": 8, "build": 1.0, "streak": 0.5, "hairs": 14, "relief": 0.75, "lip": 0.5, "skin": 0.15, "gloss": 0.35, "dab": 1.5, "marble": 0.3, "hue_rand": 0.03, "val_rand": 0.08, "sat_rand": 0.08, "pick": 0.4, "paint": 1.0, "drag": 4.0, "thin": 0.05}, "tip": "Stroke beside stroke, like Van Gogh"},
	{"name": "Knife Dabs", "cat": "Paint", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "knife": 1.0, "hairs": 9, "relief": 0.85, "lip": 0.9, "skin": 0.4, "gloss": 0.4, "tear": 0.5, "dab": 1.0, "marble": 0.25, "val_rand": 0.07, "hue_rand": 0.015, "pick": 0.3, "paint": 1.0, "drag": 4.0}, "tip": "Pats of paint set down with a knife"},
	{"name": "Worn Bristle", "cat": "Paint", "brush_size": 32.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "build": 1.0, "streak": 0.6, "hairs": 18, "relief": 0.6, "lip": 0.4, "skin": 0.4, "gloss": 0.15, "rough": 0.4, "edge_len": 0.6, "parch": 0.32, "lift": 0.5, "pick": 0.35, "paint": 1.0, "drag": 4.0, "thin": 0.1, "blend": 0.3, "hair_tint": 0.45}, "tip": "An old brush that has seen a lot"},
	{"name": "Watercolor", "cat": "Watercolor", "brush_size": 22.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.55, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.55, "wet": 0.65, "bleed": 0.22, "cloud": 0.22, "settle": 0.22, "grit_kind": 1, "grit_size": 0.7, "stay": 20, "deepen": 0.45}, "tip": "One even area with a darker rim"},
	{"name": "Flat Wash", "cat": "Watercolor", "brush_size": 40.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.42, "wet": 0.3, "bleed": 0.1, "cloud": 0.08, "settle": 0.1, "grit_kind": 1, "grit_size": 0.7, "stay": 20, "deepen": 0.45}, "tip": "Large areas, perfectly even"},
	{"name": "Soft Wash", "cat": "Watercolor", "brush_size": 46.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.45, "soft": 0.55, "bleed": 0.3, "cloud": 0.3, "settle": 0.15, "grit_kind": 1, "grit_size": 0.7, "stay": 25, "deepen": 0.45}, "tip": "Melts into the paper"},
	{"name": "Fringe", "cat": "Watercolor", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.4, "wet": 1.0, "bleed": 0.3, "cloud": 0.1, "stay": 15}, "tip": "Pale inside, a crisp dark rim"},
	{"name": "Wet in Wet", "cat": "Watercolor", "brush_size": 34.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.6, "soft": 0.9, "bleed": 0.55, "cloud": 0.5, "stay": 45}, "tip": "Runs on damp paper"},
	{"name": "Wet Bleed", "cat": "Watercolor", "brush_size": 28.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.65, "soft": 0.5, "bleed": 0.65, "across": 0.9, "cloud": 0.35, "feather": 0.25}, "tip": "Runs into the second color"},
	{"name": "Granulating", "cat": "Watercolor", "brush_size": 32.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.6, "wet": 0.45, "bleed": 0.25, "settle": 0.75, "grit_kind": 1, "grit_size": 0.6, "stay": 20, "deepen": 0.45}, "tip": "Heavy pigment sinks into the paper"},
	{"name": "Dry Watercolor", "cat": "Watercolor", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.7, "wet": 0.25, "rough": 0.5, "edge_len": 0.4, "parch": 0.45, "hairs": 32, "streak": 0.25, "settle": 0.3, "grit_kind": 1, "grit_size": 0.7, "water": 0.3, "smear": 0.4}, "tip": "Skips over the paper with a light touch"},
	{"name": "Blooms", "cat": "Watercolor", "brush_size": 34.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.5, "wet": 0.6, "bleed": 0.4, "bloom": 1.0, "cloud": 0.45, "settle": 0.2, "grit_kind": 1, "grit_size": 0.7, "stay": 20}, "tip": "Water drops push the color away"},
	{"name": "Salt", "cat": "Watercolor", "brush_size": 40.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.6, "wet": 0.4, "bleed": 0.3, "bloom": 0.45, "cloud": 0.6, "settle": 0.9, "grit_kind": 3, "grit_size": 1.6, "stay": 20}, "tip": "Pale stars, as from salt grains"},
	{"name": "Two Washes", "cat": "Watercolor", "brush_size": 32.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "f59e0b", "pen_look": {"body": 8, "glaze": 1, "opacity": 0.65, "wet": 0.3, "bleed": 0.3, "twin": 1.0, "cloud": 0.25, "settle": 0.2, "grit_kind": 1, "grit_size": 0.7}, "tip": "One color flows into the other"},
	{"name": "Detail Brush", "cat": "Watercolor", "brush_size": 5.0, "width_dynamics_mode": 20, "width_dynamics_strength": 0.9, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.8, "wet": 0.45, "bleed": 0.12, "cloud": 0.2, "stay": 8}, "tip": "For fine lines and details"},
	{"name": "Fading Wash", "cat": "Watercolor", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.7, "side": 0.95, "bleed": 0.25, "cloud": 0.2, "settle": 0.2, "grit_kind": 1, "grit_size": 0.7, "stay": 15}, "tip": "One edge fades into the paper"},
	{"name": "Ink Wash", "cat": "Watercolor", "brush_size": 18.0, "width_dynamics_mode": 20, "width_dynamics_strength": 0.9, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.95, "wet": 0.35, "bleed": 0.2, "cloud": 0.25, "by": {"opacity": [["pressure", 0.9, 0.0]]}, "stay": 15}, "tip": "Press lightly for a pale gray"},
	{"name": "Glaze", "cat": "Watercolor", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.3, "wet": 0.15, "bleed": 0.08}, "tip": "A thin, clear coat over other colors"},
	{"name": "Second Coat", "cat": "Watercolor", "brush_size": 26.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.45, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.4, "wet": 0.5, "bleed": 0.2, "cloud": 0.2, "build": 0.5, "settle": 0.2, "grit_kind": 1, "grit_size": 0.7}, "tip": "Darker each time you go over it"},
	{"name": "Sky Wash", "cat": "Watercolor", "brush_size": 60.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.5, "soft": 0.4, "bleed": 0.35, "cloud": 0.5, "tint": 1.0, "grad": [[0.0, "2f6db5"], [0.5, "8dbfe6"], [1.0, "f6d9b8"]], "page_len": 700.0, "by": {"tint": [["page_y", 1.0, 0.0]]}}, "tip": "Blue at the top, warm at the horizon"},
	{"name": "Galaxy Wash", "cat": "Watercolor", "brush_size": 44.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "opacity": 0.92, "bleed": 0.45, "cloud": 0.6, "soft": 0.3, "tint": 1.0, "grad": [[0.0, "0b1033"], [0.4, "3b1e6d"], [0.7, "b03a8c"], [1.0, "2b8fc9"]], "by": {"tint": [["drift", 1.0, 0.0]]}, "more": [{"body": 2, "shape": 0, "ink": "ffffff", "gap": 1.0, "size": 0.04, "amount": 3, "scatter": 0.8, "size_rand": 0.9}]}, "tip": "Night sky with stars"},
	{"name": "Airbrush", "cat": "Spray", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.6, "soft": 1.0, "opacity": 0.5, "by": {"opacity": [["pressure", 0.9, 0.0]]}}, "tip": "Smooth shading, stronger with pressure"},
	{"name": "Hard Airbrush", "cat": "Spray", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "build": 0.5, "soft": 0.45, "opacity": 0.8, "by": {"opacity": [["pressure", 0.8, 0.0]]}}, "tip": "Soft edge, firm center"},
	{"name": "Grain Spray", "cat": "Spray", "brush_size": 50.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.7, "soft": 1.0, "tooth": 1.0, "melt": 0.35, "grit_size": 0.6, "opacity": 0.7, "by": {"opacity": [["pressure", 0.9, 0.0]]}}, "tip": "Shading that breaks up into grain"},
	{"name": "Stencil Edge", "cat": "Spray", "brush_size": 44.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.5, "side": 1.0, "tooth": 0.6, "melt": 0.5, "grit_size": 0.5, "opacity": 0.85}, "tip": "One sharp edge, as if past a mask"},
	{"name": "Fine Mist", "cat": "Spray", "brush_size": 40.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.6, "soft": 1.0, "tooth": 1.0, "melt": 0.15, "grit_kind": 1, "grit_size": 0.35, "opacity": 0.55, "by": {"opacity": [["pressure", 0.85, 0.0]]}}, "tip": "Tiny dots, denser with pressure"},
	{"name": "Spray", "cat": "Spray", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.7, "soft": 0.9, "tooth": 1.0, "melt": 0.08, "grit_kind": 1, "grit_size": 0.3, "opacity": 0.95, "by": {"opacity": [["pressure", 0.6, 0.0]]}, "more": [{"body": 2, "shape": 0, "gap": 0.8, "size": 0.035, "amount": 3, "scatter": 1.0, "size_rand": 0.8}]}, "tip": "Paint from a can, with loose drops"},
	{"name": "Spray Can", "cat": "Spray", "brush_size": 38.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.8, "soft": 0.75, "tooth": 0.75, "melt": 0.2, "grit_kind": 1, "grit_size": 0.35, "opacity": 1.0, "by": {"opacity": [["pressure", 0.5, 0.0]]}, "more": [{"body": 2, "shape": 0, "gap": 0.8, "size": 0.03, "amount": 4, "scatter": 1.05, "size_rand": 0.8}]}, "tip": "Covers well, dusty at the rim"},
	{"name": "Fat Cap", "cat": "Spray", "brush_size": 34.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.6, "soft": 0.35, "opacity": 0.96, "drip": 0.35, "drip_len": 4.0, "more": [{"body": 2, "shape": 0, "gap": 0.8, "size": 0.03, "amount": 4, "scatter": 1.0, "size_rand": 0.8}]}, "tip": "Bold graffiti lines that run"},
	{"name": "Skinny Cap", "cat": "Spray", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.6, "soft": 0.5, "opacity": 0.96, "more": [{"body": 2, "shape": 0, "gap": 0.8, "size": 0.09, "amount": 2, "scatter": 1.4, "size_rand": 0.8}]}, "tip": "Thin lines with mist"},
	{"name": "Splatter", "cat": "Spray", "brush_size": 20.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 14, "size": 0.5, "gap": 1.8, "amount": 3, "amount_rand": 0.6, "scatter": 1.1, "turn_rand": 1.0, "size_rand": 1.0, "more": [{"body": 2, "shape": 0, "gap": 0.8, "size": 0.07, "amount": 3, "scatter": 1.4, "size_rand": 0.8}]}, "tip": "Flicked off the brush"},
	{"name": "Wood Grain", "cat": "Texture", "brush_size": 34.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "streak": 1.0, "hairs": 22, "rough": 0.1, "tint": 1.0, "grad": [[0.0, "6b4423"], [0.5, "9a6a3a"], [1.0, "c79a62"]], "drift_len": 26.0, "by": {"tint": [["drift", 0.6, 0.0]]}}, "tip": "Boards and tables"},
	{"name": "Stub Nib", "cat": "Writing", "brush_size": 4.6, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 15.0, "nib_thin": 0.3, "pool": 0.55, "rough": 0.05, "edge_len": 0.4, "wet": 0.2}, "tip": "Broad down, narrow across"},
	{"name": "Oblique Nib", "cat": "Writing", "brush_size": 4.4, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 60.0, "nib_thin": 0.22, "pool": 0.5, "rough": 0.05, "edge_len": 0.4, "wet": 0.2}, "tip": "Cut at an angle, for slanted handwriting"},
	{"name": "Shading Ink", "cat": "Writing", "brush_size": 3.8, "width_dynamics_mode": 19, "width_dynamics_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "pool": 1.0, "rough": 0.05, "edge_len": 0.4, "opacity": 0.95, "wet": 0.35, "glaze": 1}, "tip": "Dark where you linger, pale where you hurry"},
	{"name": "Sheen Ink", "cat": "Writing", "brush_size": 4.0, "width_dynamics_mode": 19, "width_dynamics_strength": 0.6, "ink_color2": "c2255c", "pen_look": {"body": 8, "build": 1.0, "pool": 0.65, "rough": 0.05, "edge_len": 0.4, "sheen": 1.0, "wet": 0.15}, "tip": "Dries with a red shine at the rim"},
	{"name": "Shimmer Ink", "cat": "Craft", "brush_size": 4.2, "width_dynamics_mode": 19, "width_dynamics_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "pool": 0.6, "rough": 0.05, "edge_len": 0.4, "glitter": 0.55, "wet": 0.2}, "tip": "Gold dust in the ink. Move the page!"},
	{"name": "Iron Gall", "cat": "Writing", "brush_size": 3.2, "width_dynamics_mode": 23, "width_dynamics_strength": 0.7, "pen_look": {"body": 8, "build": 1.0, "pool": 0.6, "rough": 0.05, "edge_len": 0.4, "seep": 0.25, "tint": 1.0, "grad": [[0.0, "2b1d14"], [1.0, "5b4636"]], "drift_len": 18.0, "by": {"tint": [["drift", 1.0, 0.0]]}}, "tip": "Brown-black ink of old letters"},
	{"name": "Cheap Paper", "cat": "Writing", "brush_size": 3.0, "width_dynamics_mode": 19, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "pool": 0.3, "rough": 0.05, "edge_len": 0.4, "seep": 0.6, "feather": 0.5}, "tip": "Ink that spreads into the fibers"},
	{"name": "Glitter Gel", "cat": "Craft", "brush_size": 3.6, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "glitter": 0.9, "relief": 0.25}, "tip": "Sparkles when you move the page"},
	{"name": "Metallic Gel", "cat": "Craft", "brush_size": 3.2, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "foil": 0.85}, "tip": "Your color as shiny metal"},
	{"name": "Gold Gel", "cat": "Craft", "brush_size": 3.2, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "foil": 1.0, "tint": 1.0, "grad": [[0.0, "c99a2e"], [1.0, "c99a2e"]]}, "tip": "For cards and envelopes"},
	{"name": "Silver Gel", "cat": "Craft", "brush_size": 3.2, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "foil": 1.0, "tint": 1.0, "grad": [[0.0, "a7afb8"], [1.0, "a7afb8"]]}, "tip": "For cards and dark paper"},
	{"name": "Puffy Gel", "cat": "Craft", "brush_size": 4.4, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "relief": 0.6, "gloss": 0.8}, "tip": "Thick gel that stands up and shines"},
	{"name": "Italic Nib", "cat": "Calligraphy", "brush_size": 7.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 40.0, "nib_thin": 0.07}, "tip": "Held at 40 degrees, for italic"},
	{"name": "Gothic Nib", "cat": "Calligraphy", "brush_size": 13.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 42.0, "nib_thin": 0.05}, "tip": "Wide, for blackletter"},
	{"name": "Uncial Nib", "cat": "Calligraphy", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 18.0, "nib_thin": 0.06}, "tip": "Held flat, for round old letters"},
	{"name": "Bold Upright", "cat": "Calligraphy", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 2.0, "nib_thin": 0.08}, "tip": "Bold down, hairline across"},
	{"name": "Arabic Reed", "cat": "Calligraphy", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 118.0, "nib_thin": 0.07, "pool": 0.35, "rough": 0.05, "edge_len": 0.4}, "tip": "Reed pen, held the other way"},
	{"name": "Inked Nib", "cat": "Calligraphy", "brush_size": 8.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.15, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 40.0, "nib_thin": 0.07, "pool": 0.7, "rough": 0.05, "edge_len": 0.4, "wet": 0.25}, "tip": "Broad nib with ink that pools"},
	{"name": "Flex Nib", "cat": "Calligraphy", "brush_size": 7.0, "width_dynamics_mode": 9, "width_dynamics_strength": 1.0, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "rail": 0.5, "pool": 0.35, "rough": 0.05}, "tip": "Press too hard and the nib splits"},
	{"name": "Spencerian", "cat": "Calligraphy", "brush_size": 5.0, "width_dynamics_mode": 9, "width_dynamics_strength": 1.0, "stroke_taper_mode": 5, "stroke_taper_strength": 1.0, "pressure_curve_mode": 4, "pen_look": {"body": 8, "build": 1.0, "pool": 0.35, "rough": 0.05, "edge_len": 0.4}, "tip": "Hairlines and soft swells"},
	{"name": "Two-Color Nib", "cat": "Calligraphy", "brush_size": 11.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "f59e0b", "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 40.0, "nib_thin": 0.06, "twin": 1.0, "relief": 0.02}, "tip": "Each corner dipped into another ink"},
	{"name": "Fading Nib", "cat": "Calligraphy", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "ec4899", "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 40.0, "nib_thin": 0.06, "tint": 1.0, "grad": [[0.0, "2"], [1.0, "1"]], "fade_len": 26.0, "by": {"tint": [["fade", 1.0, 0.0]]}}, "tip": "Starts in the second color, ends in yours"},
	{"name": "Gold Leaf", "cat": "Calligraphy", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 40.0, "nib_thin": 0.07, "foil": 1.0, "tint": 1.0, "grad": [[0.0, "c99a2e"], [1.0, "c99a2e"]]}, "tip": "Gilded letters"},
	{"name": "Ruling Pen", "cat": "Calligraphy", "brush_size": 10.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 55.0, "nib_thin": 0.09, "rough": 1.2, "edge_len": 0.5, "skip": 0.25, "rail": 0.4, "pool": 0.3}, "tip": "Wild strokes with splashes"},
	{"name": "Folded Pen", "cat": "Calligraphy", "brush_size": 14.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.8, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 70.0, "nib_thin": 0.05, "rough": 0.7, "edge_len": 0.4, "parch": 0.35, "hairs": 12, "by": {"parch": [["speed", 0.85, 0.0, [0, 0.15, 0.5, 0.85, 1]]]}}, "tip": "Cut from a can: thin edge, wide belly"},
	{"name": "Dry Broad Nib", "cat": "Calligraphy", "brush_size": 14.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 40.0, "nib_thin": 0.05, "tooth": 0.9, "melt": 0.12, "grit_kind": 4, "grit_size": 0.8, "streak": 0.4, "hairs": 18, "by": {"opacity": [["speed", -0.55, 0.0]]}}, "tip": "Nearly empty, the paper shows"},
	{"name": "Carved Letters", "cat": "Calligraphy", "brush_size": 13.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 35.0, "nib_thin": 0.06, "relief": 0.9, "gloss": 0.15, "skin": 0.35}, "tip": "As if cut and raised in stone"},
	{"name": "Bleeding", "cat": "Ink", "brush_size": 6.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "seep": 0.9, "feather": 0.5, "wet": 0.2}, "tip": "Ink on blotting paper"},
	{"name": "Wet Paper Ink", "cat": "Ink", "brush_size": 3.6, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "feather": 1.1, "seep": 0.45, "rough": 0.1}, "tip": "Creeps into damp paper"},
	{"name": "Spatter Nib", "cat": "Ink", "brush_size": 4.0, "width_dynamics_mode": 1, "width_dynamics_strength": 0.9, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "rough": 1.4, "edge_len": 0.3, "blob": 0.4, "rail": 0.4, "more": [{"body": 2, "shape": 0, "gap": 5.0, "size": 0.16, "amount": 1, "scatter": 2.2, "size_rand": 0.8}]}, "tip": "Spits drops at every turn"},
	{"name": "Leaky Pen", "cat": "Ink", "brush_size": 3.4, "width_dynamics_mode": 19, "width_dynamics_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "pool": 0.4, "blob": 1.0, "seep": 0.3, "feather": 0.25}, "tip": "Leaves blots where you stop"},
	{"name": "Old Print", "cat": "Ink", "brush_size": 3.4, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "rough": 0.45, "edge_len": 0.4, "tooth": 0.7, "melt": 0.06, "grit_kind": 6, "grit_size": 0.4, "by": {"opacity": [["pressure", 0.35, 0.0]]}}, "tip": "Worn type from an old book"},
	{"name": "Crow Quill", "cat": "Ink", "brush_size": 2.6, "width_dynamics_mode": 9, "width_dynamics_strength": 1.0, "stroke_taper_mode": 5, "stroke_taper_strength": 0.9, "pen_look": {"body": 8, "build": 1.0, "rail": 0.5, "pool": 0.3, "rough": 0.12, "edge_len": 0.4}, "tip": "Very fine and springy"},
	{"name": "Hard Start", "cat": "Ink", "brush_size": 4.0, "width_dynamics_mode": 1, "width_dynamics_strength": 0.8, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "skip": 0.55, "pool": 0.4, "rough": 0.15}, "tip": "Needs a moment until the ink comes"},
	{"name": "Thick and Thin", "cat": "Ink", "brush_size": 7.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "rough": 0.12, "edge_len": 0.6, "pulse": 0.75, "pulse_len": 5.0}, "tip": "Changes its width on its own"},
	{"name": "Scratchboard", "cat": "Ink", "brush_size": 3.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.9, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "rough": 0.5, "edge_len": 0.3, "parch": 0.25, "hairs": 4, "tint": 1.0, "grad": [[0.0, "ffffff"], [1.0, "ffffff"]]}, "tip": "Scratches white lines out of black"},
	{"name": "Ink Halo", "cat": "Ink", "brush_size": 5.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "pen_look": {"body": 8, "build": 1.0, "rough": 0.1, "wet": 0.2, "more": [{"body": 8, "glaze": 1, "opacity": 0.22, "bleed": 0.35, "soft": 0.5, "cloud": 0.3, "wide": 4.5, "under": 1}]}, "tip": "A line with a pale stain around it"},
	{"name": "Sketch Threads", "cat": "Threads", "brush_size": 14.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 10, "threads": 14, "line": 0.045, "opacity": 0.7, "pull": 0.32, "swing": 0.55}, "tip": "Loose lines that find each other"},
	{"name": "Silk", "cat": "Threads", "brush_size": 20.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 10, "threads": 34, "line": 0.02, "opacity": 0.45, "pull": 0.2, "swing": 0.72, "chaos": 0.3, "mix": 0.6}, "tip": "Many fine threads, soft folds"},
	{"name": "Spring Sketch", "cat": "Threads", "brush_size": 10.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 10, "threads": 5, "line": 0.07, "opacity": 0.8, "pull": 0.16, "swing": 0.82, "chaos": 0.4}, "tip": "Overshoots in every curve"},
	{"name": "Feather Sketch", "cat": "Threads", "brush_size": 16.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.7, "pen_look": {"body": 10, "threads": 20, "line": 0.035, "opacity": 0.6, "pull": 0.45, "swing": 0.4, "chaos": 0.8, "spread": 1.3}, "tip": "Light and quick, for figures"},
	{"name": "Drifting Hair", "cat": "Threads", "brush_size": 16.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 10, "threads": 28, "line": 0.03, "opacity": 0.6, "pull": 0.14, "swing": 0.7, "flow": 0.5, "chaos": 0.5, "val_rand": 0.12}, "tip": "Carried along by currents"},
	{"name": "Long Fur", "cat": "Threads", "brush_size": 22.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 10, "threads": 40, "line": 0.025, "opacity": 0.65, "pull": 0.1, "swing": 0.6, "flow": 0.8, "chaos": 0.9, "spread": 1.2, "val_rand": 0.18}, "tip": "Strands that part and wave"},
	{"name": "Orbit", "cat": "Threads", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 10, "threads": 4, "line": 0.05, "opacity": 0.85, "pull": 0.12, "swing": 0.9, "whirl": 0.25, "spread": 1.8}, "tip": "Lines that circle around the pen"},
	{"name": "Wire Coil", "cat": "Threads", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 10, "threads": 2, "line": 0.09, "opacity": 1.0, "pull": 0.6, "swing": 0.4, "whirl": 0.75, "spread": 2.0}, "tip": "Winds around your line"},
	{"name": "Smoke Threads", "cat": "Threads", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 10, "threads": 40, "line": 0.03, "opacity": 0.16, "pull": 0.05, "swing": 0.88, "flow": 0.9, "fall": -0.6, "chaos": 0.7}, "tip": "Rises and curls like incense"},
	{"name": "Hanging Yarn", "cat": "Threads", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 10, "threads": 18, "line": 0.035, "opacity": 0.6, "pull": 0.1, "swing": 0.72, "fall": 0.55, "chaos": 0.8}, "tip": "Hang down like wet yarn"},
	{"name": "Aurora Veil", "cat": "Threads", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 10, "threads": 40, "line": 0.03, "opacity": 0.3, "pull": 0.08, "swing": 0.82, "flow": 0.9, "tint": 1.0, "grad": [[0.0, "34d399"], [0.5, "22d3ee"], [1.0, "a78bfa"]], "mix": 1.0, "by": {"tint": [["drift", 0.5, 0.0]]}}, "tip": "Glowing veils, best on dark paper"},
	{"name": "Tangle", "cat": "Threads", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 10, "threads": 8, "line": 0.05, "opacity": 0.75, "pull": 0.2, "swing": 0.92, "chaos": 0.6, "spread": 1.6}, "tip": "Barely under control"},
	{"name": "Comet Hair", "cat": "Threads", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 10, "threads": 26, "line": 0.035, "opacity": 0.5, "pull": 0.08, "swing": 0.78, "chaos": 0.9, "grad": [[0.0, "ffffff"], [0.4, "1"], [1.0, "2"]], "mix": 1.0}, "tip": "Long bright tails"},
	{"name": "Satin Stitch", "cat": "Craft", "brush_size": 14.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "craft": 1}, "tip": "Embroidery, thread by thread"},
	{"name": "Rope", "cat": "Craft", "brush_size": 13.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "craft": 2, "tint": 1.0, "grad": [[0.0, "b8945f"], [1.0, "b8945f"]]}, "tip": "Twisted from three strands"},
	{"name": "Cord", "cat": "Craft", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "craft": 2}, "tip": "A rope in your color"},
	{"name": "Knitting", "cat": "Craft", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "craft": 3}, "tip": "A row of soft stitches"},
	{"name": "Braid", "cat": "Craft", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "craft": 9}, "tip": "Plaited hair or bread"},
	{"name": "Pearls", "cat": "Craft", "brush_size": 11.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "craft": 4, "tint": 1.0, "grad": [[0.0, "efe6da"], [1.0, "efe6da"]]}, "tip": "A string of pearls"},
	{"name": "Beads", "cat": "Craft", "brush_size": 11.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "craft": 4, "hue_rand": 0.02}, "tip": "Shiny beads in your color"},
	{"name": "Sequins", "cat": "Craft", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "craft": 5}, "tip": "Glittering discs, each a little tilted"},
	{"name": "Gold Foil", "cat": "Craft", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "foil": 1.0, "relief": 0.25, "gloss": 0.4, "tint": 1.0, "grad": [[0.0, "c99a2e"], [1.0, "c99a2e"]]}, "tip": "Pressed gold that mirrors the light"},
	{"name": "Silver Foil", "cat": "Craft", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "foil": 1.0, "relief": 0.25, "gloss": 0.4, "tint": 1.0, "grad": [[0.0, "a7afb8"], [1.0, "a7afb8"]]}, "tip": "Pressed silver"},
	{"name": "Rose Gold", "cat": "Craft", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "foil": 1.0, "relief": 0.25, "gloss": 0.4, "tint": 1.0, "grad": [[0.0, "c98276"], [1.0, "c98276"]]}, "tip": "Warm and shiny"},
	{"name": "Holo Foil", "cat": "Craft", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "foil": 0.8, "tint": 1.0, "grad": [[0.0, "f0abfc"], [0.25, "93c5fd"], [0.5, "86efac"], [0.75, "fde68a"], [1.0, "fda4af"]], "drift_len": 4.0, "by": {"tint": [["drift", 1.0, 0.0]]}}, "tip": "All colors at once, like a sticker"},
	{"name": "Glitter Glue", "cat": "Craft", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "glitter": 1.0, "relief": 0.7, "gloss": 0.7, "lip": 0.3}, "tip": "Thick glue full of sparkles"},
	{"name": "Striped Tape", "cat": "Craft", "brush_size": 22.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "ffffff", "pen_look": {"body": 8, "build": 1.0, "craft": 6, "opacity": 0.88, "glaze": 0, "cap": 1}, "tip": "Washi tape with stripes"},
	{"name": "Checked Tape", "cat": "Craft", "brush_size": 22.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "ffffff", "pen_look": {"body": 8, "build": 1.0, "craft": 7, "opacity": 0.88, "cap": 1}, "tip": "Washi tape with checks"},
	{"name": "Dotted Tape", "cat": "Craft", "brush_size": 22.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "ffffff", "pen_look": {"body": 8, "build": 1.0, "craft": 8, "opacity": 0.9, "cap": 1}, "tip": "Washi tape with dots"},
	{"name": "Satin Ribbon", "cat": "Craft", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "foil": 0.45, "cap": 1, "streak": 0.15, "hairs": 30}, "tip": "Smooth cloth with a soft shine"},
	{"name": "Graphite Web", "cat": "Webs", "brush_size": 12.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 10, "threads": 12, "line": 0.07, "opacity": 0.85, "pull": 0.35, "swing": 0.5, "chaos": 0.5, "tooth": 0.8, "melt": 0.5, "grit_size": 0.45, "lead": 0.7}, "tip": "Pencil lines that search for the right one"},
	{"name": "Pen Search", "cat": "Sketching", "brush_size": 9.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 10, "threads": 3, "line": 0.09, "opacity": 0.9, "pull": 0.4, "swing": 0.55, "chaos": 0.7}, "tip": "Three loose lines at once"},
	{"name": "Stippling", "cat": "Sketching", "brush_size": 24.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.8, "soft": 0.5, "tooth": 1.0, "melt": 0.02, "grit_kind": 5, "grit_size": 0.45, "opacity": 0.8, "by": {"opacity": [["pressure", 0.85, 0.0]]}}, "tip": "Fine dots, denser with pressure"},
	{"name": "Scribble", "cat": "Sketching", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 10, "threads": 2, "line": 0.07, "opacity": 0.9, "pull": 0.5, "swing": 0.5, "whirl": 0.8, "spread": 1.6}, "tip": "Fills areas with loose circles"},
	{"name": "Smoke", "cat": "Glow", "brush_size": 40.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "soft": 1.0, "bleed": 0.9, "cloud": 0.9, "opacity": 0.5}, "tip": "Soft clouds that build up"},
	{"name": "Stardust", "cat": "Glow", "brush_size": 34.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "soft": 0.95, "cloud": 0.5, "opacity": 0.3, "glitter": 0.9}, "tip": "A veil full of sparkles"},
	{"name": "Fire Hair", "cat": "Glow", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 10, "threads": 28, "line": 0.05, "opacity": 0.4, "pull": 0.12, "swing": 0.66, "fall": -0.9, "chaos": 0.9, "grad": [[0.0, "fff3b0"], [0.35, "ffb703"], [0.7, "f3722c"], [1.0, "9d0208"]], "mix": 1.0}, "tip": "Flames that lick upwards"},
	{"name": "Light Threads", "cat": "Glow", "brush_size": 22.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 10, "threads": 20, "line": 0.035, "opacity": 0.7, "pull": 0.1, "swing": 0.85, "chaos": 0.5, "mix": 1.0, "tint": 0.0, "more": [{"body": 8, "soft": 1.0, "opacity": 0.3, "wide": 1.2, "under": 1}]}, "tip": "Long exposure of moving lights"},
	{"name": "Oil on Water", "cat": "Colorful", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "foil": 0.5, "relief": 0.35, "gloss": 0.7, "tint": 1.0, "grad": [[0.0, "1e3a8a"], [0.2, "0e9aa7"], [0.4, "c026d3"], [0.6, "f59e0b"], [0.8, "0e9aa7"], [1.0, "1e3a8a"]], "beat_len": 22.0, "by": {"tint": [["repeat", 1.0, 0.0]]}}, "tip": "Shimmering film of colors"},
	{"name": "Metal Marker", "cat": "Markers", "brush_size": 10.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.5, "nib_angle_deg": 45.0, "pen_look": {"body": 8, "build": 0.6, "foil": 0.8, "streak": 0.2, "hairs": 14}, "tip": "Opaque metallic paint"},
	{"name": "Chalk Marker", "cat": "Markers", "brush_size": 12.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.4, "nib_angle_deg": 45.0, "pen_look": {"body": 8, "build": 0.6, "tooth": 0.35, "melt": 0.6, "grit_kind": 1, "grit_size": 0.4, "cloud": 0.25, "opacity": 0.95, "rough": 0.12}, "tip": "Liquid chalk for menu boards"},
	{"name": "Clouds", "cat": "Nature", "brush_size": 60.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "soft": 0.55, "bleed": 1.0, "cloud": 0.75, "opacity": 0.6}, "tip": "Ragged, soft and airy"},
	{"name": "Waterfall", "cat": "Nature", "brush_size": 28.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 10, "threads": 28, "line": 0.035, "opacity": 0.45, "pull": 0.12, "swing": 0.6, "fall": 0.9, "chaos": 0.9, "mix": 0.8}, "tip": "Falls down from your line"},
	{"name": "Wheat Field", "cat": "Nature", "brush_size": 26.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 10, "threads": 28, "line": 0.04, "opacity": 0.8, "pull": 0.14, "swing": 0.6, "fall": -0.8, "chaos": 0.9, "flow": 0.4, "hue_rand": 0.02, "val_rand": 0.12}, "tip": "Stalks bending in the wind"},
	{"name": "Fern", "cat": "Nature", "brush_size": 3.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "stroke_taper_mode": 2, "pen_look": {"more": [{"body": 2, "shape": 6, "size": 2.0, "gap": 0.5, "squash": 0.42, "turn": 62.0, "offset": 0.4, "turn_rand": 0.03, "size_rand": 0.12, "model": 0.7, "val_rand": 0.1, "hue_rand": 0.02, "wide": 5.0}, {"body": 2, "shape": 6, "size": 2.0, "gap": 0.5, "squash": 0.42, "turn": 298.0, "offset": -0.4, "turn_rand": 0.03, "size_rand": 0.12, "model": 0.7, "val_rand": 0.1, "hue_rand": 0.02, "wide": 5.0}], "model": 0.65}, "tip": "Leaflets on both sides, small at the ends"},
	{"name": "Rain", "cat": "Nature", "brush_size": 40.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 6, "follow": 0, "turn": 104.0, "turn_rand": 0.015, "size": 0.7, "squash": 0.05, "gap": 0.3, "amount": 3, "scatter": 1.1, "size_rand": 0.7, "opacity": 0.55}, "tip": "Falls at a slant"},
	{"name": "Wet Oil", "cat": "Paint", "brush_size": 26.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"body": 8, "build": 0.0, "opacity": 0.9, "thin": 0.35, "pick": 0.62, "paint": 0.8, "drag": 6.0, "streak": 0.5, "hairs": 26, "relief": 0.5, "lip": 0.35, "skin": 0.1, "gloss": 0.3, "rough": 0.1, "edge_len": 0.5, "marble": 0.4, "lift": 0.25, "hair_tint": 0.2}, "tip": "Soft oil that mixes with every stroke"},
	{"name": "Thin Oil", "cat": "Paint", "brush_size": 30.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 0.0, "opacity": 0.72, "thin": 0.65, "pick": 0.6, "paint": 0.7, "drag": 7.0, "streak": 0.45, "hairs": 32, "relief": 0.5, "lip": 0.35, "skin": 0.1, "gloss": 0.3, "rough": 0.1, "edge_len": 0.5, "marble": 0.4, "lift": 0.3, "by": {"opacity": [["pressure", 0.6, 0.0, [0, 0.3, 0.62, 0.88, 1]]]}}, "tip": "Thinned down, colors below shine through"},
	{"name": "Oil Wash", "cat": "Paint", "brush_size": 44.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.0, "opacity": 0.5, "thin": 0.9, "pick": 0.45, "paint": 0.6, "drag": 8.0, "streak": 0.35, "hairs": 36, "relief": 0.12, "lip": 0, "skin": 0, "gloss": 0, "rough": 0.1, "edge_len": 0.5, "marble": 0.4, "soft": 0.12, "bleed": 0.12, "cloud": 0.3}, "tip": "Mostly turpentine, for a first layer"},
	{"name": "Oil Glaze", "cat": "Paint", "brush_size": 36.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.34, "streak": 0.25, "hairs": 34, "build": 0.35, "cloud": 0.15, "soft": 0.15}, "tip": "A clear layer that tints the paint below"},
	{"name": "Paint & Blend", "cat": "Paint", "brush_size": 26.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"body": 8, "build": 0.0, "opacity": 0.92, "thin": 0.2, "pick": 0.35, "paint": 1.0, "drag": 4.0, "streak": 0.5, "hairs": 28, "relief": 0.5, "lip": 0.35, "skin": 0.1, "gloss": 0.3, "rough": 0.1, "edge_len": 0.5, "marble": 0.4, "blend": 1.0}, "tip": "Light touch blends, hard press adds paint"},
	{"name": "Long Blend", "cat": "Paint", "brush_size": 28.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 0.0, "opacity": 0.92, "thin": 0.2, "pick": 0.35, "paint": 1.0, "drag": 5.0, "streak": 0.5, "hairs": 28, "relief": 0.5, "lip": 0.35, "skin": 0.1, "gloss": 0.3, "rough": 0.1, "edge_len": 0.5, "marble": 0.4, "spend": 9.0, "lift": 0.2}, "tip": "Runs out of paint, then only blends"},
	{"name": "Dirty Brush", "cat": "Paint", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"body": 8, "build": 1.0, "opacity": 0.9, "thin": 0.25, "pick": 0.6, "paint": 0.75, "drag": 7.0, "streak": 0.5, "hairs": 26, "relief": 0.5, "lip": 0.35, "skin": 0.1, "gloss": 0.3, "rough": 0.1, "edge_len": 0.5, "marble": 0.3, "keep": 1.0, "hair_tint": 0.35}, "tip": "Keeps some color from the last stroke"},
	{"name": "Soft Oil", "cat": "Paint", "brush_size": 32.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 0.0, "opacity": 0.7, "thin": 0.4, "pick": 0.55, "paint": 0.75, "drag": 8.0, "streak": 0.25, "hairs": 40, "relief": 0.25, "lip": 0, "skin": 0.05, "gloss": 0.3, "rough": 0.1, "edge_len": 0.5, "marble": 0.4, "soft": 0.5}, "tip": "Smooth turns of color, for skin and skies"},
	{"name": "Portrait Brush", "cat": "Paint", "brush_size": 16.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "stroke_taper_mode": 5, "stroke_taper_strength": 0.2, "pen_look": {"body": 8, "build": 0.0, "opacity": 0.8, "thin": 0.3, "pick": 0.5, "paint": 0.85, "drag": 5.0, "streak": 0.35, "hairs": 34, "relief": 0.35, "lip": 0.1, "skin": 0.1, "gloss": 0.3, "rough": 0.1, "edge_len": 0.5, "marble": 0.4, "blend": 0.6, "soft": 0.22}, "tip": "Soft filbert, blends with a light touch"},
	{"name": "Sky Brush", "cat": "Paint", "brush_size": 64.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.0, "opacity": 0.6, "thin": 0.5, "pick": 0.65, "paint": 0.6, "drag": 12.0, "streak": 0.4, "hairs": 60, "relief": 0.2, "lip": 0, "skin": 0.1, "gloss": 0.3, "rough": 0.1, "edge_len": 0.5, "marble": 0.4, "soft": 0.45}, "tip": "Wide and soft, for clouds and evenings"},
	{"name": "Broken Color", "cat": "Paint", "brush_size": 28.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 1.0, "opacity": 0.95, "thin": 0.1, "pick": 0.7, "paint": 0.9, "drag": 5.0, "streak": 0.55, "hairs": 16, "relief": 0.7, "lip": 0.35, "skin": 0.1, "gloss": 0.3, "rough": 0.1, "edge_len": 0.5, "marble": 0.8, "hair_tint": 0.5}, "tip": "Both colors stay visible as streaks"},
	{"name": "Scumble Veil", "cat": "Paint", "brush_size": 40.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "opacity": 0.55, "thin": 0.5, "pick": 0.3, "paint": 0.9, "drag": 5.0, "streak": 0.5, "hairs": 30, "relief": 0.2, "lip": 0, "skin": 0.1, "gloss": 0.3, "rough": 0.3, "edge_len": 0.5, "marble": 0.4, "parch": 0.35, "tooth": 0.7, "melt": 0.4, "grit_kind": 2, "grit_size": 1.0}, "tip": "Half dry, a haze over the color below"},
	{"name": "Thin Acrylic", "cat": "Paint", "brush_size": 28.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.25, "pen_look": {"body": 8, "build": 0.0, "opacity": 0.62, "thin": 0.55, "pick": 0.22, "paint": 1.0, "drag": 3.0, "streak": 0.35, "hairs": 30, "relief": 0.15, "lip": 0.1, "skin": 0.1, "gloss": 0.1, "rough": 0.1, "edge_len": 0.5, "marble": 0.4}, "tip": "Watered down, layer over layer"},
	{"name": "Milky Gouache", "cat": "Paint", "brush_size": 24.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"body": 8, "build": 0.0, "opacity": 0.66, "thin": 0.45, "pick": 0.4, "paint": 0.9, "drag": 4.0, "streak": 0.25, "hairs": 34, "relief": 0.06, "lip": 0, "skin": 0.2, "gloss": 0, "rough": 0.1, "edge_len": 0.5, "marble": 0.4, "wet": 0.18, "cloud": 0.2}, "tip": "Thinned, wakes up the color below"},
	{"name": "Round Sable", "cat": "Watercolor", "brush_size": 16.0, "width_dynamics_mode": 20, "width_dynamics_strength": 0.9, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.62, "stay": 20, "wet": 0.6, "bleed": 0.22, "cloud": 0.22, "settle": 0.25, "grit_kind": 1, "grit_size": 0.7, "by": {"opacity": [["pressure", 0.55, 0.0]]}, "deepen": 0.45}, "tip": "Holds a lot of water, comes to a fine point"},
	{"name": "Big Mop", "cat": "Watercolor", "brush_size": 64.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.45, "stay": 40, "wet": 0.55, "bleed": 0.22, "cloud": 0.22, "settle": 0.25, "grit_kind": 1, "grit_size": 0.7, "water": 0.7, "soft": 0.08, "deepen": 0.45}, "tip": "Floods the page, plenty of time to add color"},
	{"name": "Damp Paper", "cat": "Watercolor", "brush_size": 30.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.45, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.6, "stay": 60, "wet": 0.15, "bleed": 0.6, "cloud": 0.4, "settle": 0.25, "grit_kind": 1, "grit_size": 0.7, "soft": 0.7}, "tip": "As if the sheet was wet, edges melt away"},
	{"name": "Charge In", "cat": "Watercolor", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.6, "stroke_taper_mode": 5, "stroke_taper_strength": 0.3, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.9, "stay": 30, "wet": 0.4, "bleed": 0.22, "cloud": 0.35, "settle": 0.25, "grit_kind": 1, "grit_size": 0.7, "water": 0.6}, "tip": "Strong color to drop into a wet wash"},
	{"name": "Drippy Wash", "cat": "Watercolor", "brush_size": 38.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.55, "stay": 30, "wet": 0.65, "bleed": 0.22, "cloud": 0.22, "settle": 0.25, "grit_kind": 1, "grit_size": 0.7, "water": 0.75, "drip": 0.45, "drip_len": 4.0}, "tip": "So wet that it runs down the page"},
	{"name": "Moon Glow", "cat": "Watercolor", "brush_size": 36.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.6, "stay": 25, "wet": 0.5, "bleed": 0.22, "cloud": 0.4, "settle": 0.6, "grit_kind": 1, "grit_size": 0.7, "split": 0.7, "deepen": 0.45}, "tip": "One color dries into a warm and a cool one"},
	{"name": "Thirsty Brush", "cat": "Watercolor", "brush_size": 26.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.62, "stay": 0, "wet": 0.3, "bleed": 0.22, "cloud": 0.22, "settle": 0.25, "grit_kind": 1, "grit_size": 0.7, "water": 0.12, "hairs": 34, "streak": 0.25, "smear": 0.5, "tooth": 0.35, "melt": 0.35}, "tip": "Hardly any water, skips over the paper"},
	{"name": "Rigger", "cat": "Watercolor", "brush_size": 3.2, "width_dynamics_mode": 20, "width_dynamics_strength": 0.9, "stroke_taper_mode": 5, "stroke_taper_strength": 0.7, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.8, "stay": 12, "wet": 0.4, "bleed": 0.08, "cloud": 0.15, "settle": 0.25, "grit_kind": 1, "grit_size": 0.7}, "tip": "Long, thin lines for twigs and grass"},
	{"name": "Ink & Water", "cat": "Ink", "brush_size": 18.0, "width_dynamics_mode": 20, "width_dynamics_strength": 0.9, "stroke_taper_mode": 5, "stroke_taper_strength": 0.6, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.92, "stay": 20, "wet": 0.35, "bleed": 0.3, "cloud": 0.35, "settle": 0.1, "grit_kind": 1, "grit_size": 0.7, "by": {"opacity": [["pressure", 0.8, 0.0]]}}, "tip": "Ink on a wet brush, runs into itself"},
	{"name": "Hog Bristle", "cat": "Paint", "brush_size": 34.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"body": 8, "build": 1.0, "streak": 0.7, "hairs": 15, "relief": 0.8, "lip": 0.4, "skin": 0.15, "gloss": 0.45, "hair_tint": 0.55, "lift": 0.4, "parch": 0.08, "rough": 0.18, "pick": 0.4, "paint": 1.0, "drag": 4.0, "blend": 0.45, "marble": 0.35}, "tip": "Stiff hairs, each with its own color"},
	{"name": "Fine Bristle", "cat": "Paint", "brush_size": 22.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.45, "pen_look": {"body": 8, "build": 1.0, "streak": 0.55, "hairs": 52, "relief": 0.5, "lip": 0.4, "skin": 0.15, "gloss": 0.5, "hair_tint": 0.35, "lift": 0.25, "pick": 0.4, "paint": 1.0, "drag": 4.0, "blend": 0.5, "marble": 0.25}, "tip": "Many soft hairs for smooth paint"},
	{"name": "Express Oil", "cat": "Paint", "brush_size": 52.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 1.0, "streak": 0.45, "hairs": 44, "relief": 0.22, "lip": 0.1, "skin": 0.05, "gloss": 0.12, "hair_tint": 0.25, "pick": 0.35, "paint": 1.0, "drag": 4.0, "blend": 0.5, "thin": 0.12}, "tip": "Covers a lot, quick and flat"},
	{"name": "Creamy Oil", "cat": "Paint", "brush_size": 30.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 1.0, "streak": 0.4, "hairs": 18, "relief": 0.9, "lip": 0.75, "skin": 0.05, "gloss": 1.0, "pick": 0.5, "paint": 1.0, "drag": 5.0, "blend": 0.4, "marble": 0.4, "hair_tint": 0.2}, "tip": "Soft as butter, with a wet shine"},
	{"name": "Canvas Drag", "cat": "Paint", "brush_size": 40.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 1.0, "streak": 0.5, "hairs": 26, "relief": 0.45, "lip": 0.4, "skin": 0.15, "gloss": 0.25, "parch": 0.3, "tooth": 0.75, "melt": 0.28, "weave": 0.5, "smear": 0.9, "grit_kind": 2, "grit_size": 1.3, "hair_tint": 0.3, "pick": 0.25, "paint": 1.0, "drag": 4.0}, "tip": "Stiff paint that catches on the canvas"},
	{"name": "Hard Round", "cat": "Digital", "brush_size": 22.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.6, "opacity": 1.0, "by": {"opacity": [["pressure", 0.85, 0.0]]}}, "tip": "The classic: clean edge, opacity by pressure"},
	{"name": "Soft Round", "cat": "Digital", "brush_size": 44.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 0.5, "soft": 0.95, "opacity": 0.8, "by": {"opacity": [["pressure", 0.9, 0.0]]}}, "tip": "Smooth shadows and soft light"},
	{"name": "Flat Color", "cat": "Digital", "brush_size": 30.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0}, "tip": "Pure, even color for shapes"},
	{"name": "Cel Shader", "cat": "Digital", "brush_size": 34.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "stroke_taper_mode": 5, "stroke_taper_strength": 0.3, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.5, "deepen": 0.0}, "tip": "One even shadow tone, never gets darker"},
	{"name": "Speed Taper", "cat": "Digital", "brush_size": 16.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "stroke_taper_mode": 5, "stroke_taper_strength": 1.0, "pen_look": {"body": 8, "build": 1.0, "opacity": 1.0}, "tip": "Razor-sharp ends for fast lines"},
	{"name": "Pixel Pen", "cat": "Digital", "brush_size": 6.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 1, "gap": 1.0, "size": 1.0, "snap": 1, "follow": 0}, "tip": "Snaps to a grid, like old games"},
	{"name": "Vapor", "cat": "Digital", "brush_size": 38.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "build": 1.0, "soft": 0.25, "tint": 1.0, "grad": [[0.0, "ff71ce"], [0.5, "b967ff"], [1.0, "01cdfe"]], "page_len": 420.0, "by": {"tint": [["page_x", 1.0, 0.0]]}}, "tip": "Pink to cyan across the page"},
	{"name": "Split Tone", "cat": "Digital", "brush_size": 30.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "twin": 1.0, "tint": 0.0, "grad": [[0.0, "ff3b6b"], [1.0, "3a86ff"]]}, "tip": "Red on one side, blue on the other"},
	{"name": "Glitch", "cat": "Digital", "brush_size": 12.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "more": [{"body": 8, "ink": "ff0054", "offset": 0.24, "under": 1, "opacity": 0.85}, {"body": 8, "ink": "00f0ff", "offset": -0.24, "under": 1, "opacity": 0.85}]}, "tip": "Red and cyan slip out of place"},
	{"name": "Laser", "cat": "Digital", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "light", "pen_look": {"body": 8, "build": 1.0, "soft": 0.75, "opacity": 0.95, "glow": 2.6, "more": [{"body": 8, "wide": 0.38, "ink": "ffffff"}]}, "tip": "White-hot line with a glow, made for dark paper"},
	{"name": "Hologram", "cat": "Digital", "brush_size": 24.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "foil": 0.75, "relief": 0.25, "gloss": 0.8, "tint": 1.0, "grad": [[0.0, "a5f3fc"], [0.2, "c4b5fd"], [0.4, "fbcfe8"], [0.6, "fde68a"], [0.8, "bbf7d0"], [1.0, "a5f3fc"]], "by": {"tint": [["angle", 1.0, 0.0]]}}, "tip": "Changes color with every turn"},
	{"name": "Chrome Tube", "cat": "Digital", "brush_size": 22.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "relief": 1.0, "gloss": 1.0, "foil": 0.9, "lip": 0.3, "tint": 1.0, "grad": [[0.0, "c9d1dc"], [1.0, "c9d1dc"]]}, "tip": "Polished metal pipe"},
	{"name": "Gel Tube", "cat": "Digital", "brush_size": 20.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"body": 8, "build": 1.0, "relief": 0.9, "gloss": 1.0, "opacity": 0.92}, "tip": "Shiny and round, in your color"},
	{"name": "Clean Water", "cat": "Watercolor", "brush_size": 30.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "also": "Mixing", "pen_look": {"body": 8, "glaze": 1, "pick": 1.0, "paint": 0.0, "stay": 20, "opacity": 0.45, "rewet": 0.75, "drag": 7.0, "soft": 0.45, "bleed": 0.4, "cloud": 0.3}, "tip": "Wets dried watercolor again, so it runs and blends"},
	{"name": "Lift Out", "cat": "Watercolor", "brush_size": 22.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.45, "pen_look": {"body": 8, "glaze": 1, "pick": 1.0, "paint": 0.0, "stay": 25, "opacity": 0.4, "rewet": 1.0, "drag": 2.5, "soft": 0.7, "bleed": 0.15}, "tip": "Takes color back off, for highlights and mistakes"},
	{"name": "Water Bloom", "cat": "Watercolor", "brush_size": 48.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "glaze": 1, "pick": 1.0, "paint": 0.0, "stay": 25, "opacity": 0.4, "rewet": 0.95, "drag": 5.0, "soft": 0.2, "bleed": 0.9, "cloud": 0.5}, "tip": "A big wet drop, pushes color into frilly rims"},
	{"name": "Smudge", "cat": "Mixing", "brush_size": 22.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.15, "pen_look": {"body": 8, "pick": 1.0, "paint": 0.0, "drag": 5.0, "soft": 0.6, "opacity": 1.0, "by": {"opacity": [["pressure", 0.35, 0.0]]}}, "tip": "Smears what is there, like a finger"},
	{"name": "Blender", "cat": "Mixing", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "pick": 1.0, "paint": 0.0, "build": 0.4, "drag": 1.5, "soft": 0.8, "opacity": 1.0, "by": {"opacity": [["pressure", 0.5, 0.0]]}}, "tip": "Smooths colors into each other"},
	{"name": "Blur", "cat": "Mixing", "brush_size": 44.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "pick": 1.0, "paint": 0.0, "build": 0.3, "drag": 1.0, "soft": 1.0, "opacity": 0.9}, "tip": "Evens out colors and hard edges, moves nothing"},
	{"name": "Paper Stump", "cat": "Mixing", "brush_size": 8.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "pick": 1.0, "paint": 0.0, "build": 0.7, "drag": 2.5, "soft": 0.7, "tooth": 0.45, "melt": 0.9, "grit_size": 0.45, "opacity": 0.85, "by": {"opacity": [["pressure", 0.6, 0.0]]}}, "tip": "For shading in pencil, charcoal and pastel"},
	{"name": "Oil Mixer", "cat": "Mixing", "brush_size": 26.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "pick": 1.0, "paint": 0.0, "drag": 7.0, "thin": 0.2, "edge_len": 0.5, "opacity": 0.96, "by": {"opacity": [["pressure", 0.3, 0.0]]}, "build": 1.0, "streak": 0.5, "hairs": 30, "relief": 0.55, "lip": 0.4, "skin": 0.12, "gloss": 0.35, "marble": 0.55, "rough": 0.1, "blend": 0.6}, "tip": "Works wet paint together, adds no color"},
	{"name": "Loaded Mixer", "cat": "Mixing", "brush_size": 26.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"body": 8, "pick": 0.85, "paint": 0.4, "drag": 9.0, "blend": 0.75, "keep": 0.4, "build": 1.0, "streak": 0.5, "hairs": 30, "relief": 0.55, "lip": 0.4, "skin": 0.12, "gloss": 0.35, "marble": 0.55, "rough": 0.1}, "tip": "Presses in your color, a light touch only mixes"},
	{"name": "Palette Mix", "cat": "Mixing", "brush_size": 28.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 8, "pick": 0.9, "paint": 0.7, "drag": 9.0, "opacity": 0.95, "thin": 0.1, "spend": 8.0, "edge_len": 0.5, "build": 1.0, "streak": 0.5, "hairs": 30, "relief": 0.55, "lip": 0.4, "skin": 0.12, "gloss": 0.35, "marble": 0.4, "rough": 0.1}, "tip": "Lays down your color, then works it in"},
	{"name": "Knife Mixer", "cat": "Mixing", "brush_size": 34.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.85, "nib_angle_deg": 60.0, "pen_look": {"body": 8, "pick": 1.0, "paint": 0.0, "build": 1.0, "drag": 22.0, "knife": 1.0, "hairs": 14, "relief": 0.75, "lip": 0.8, "skin": 0.35, "gloss": 0.35, "marble": 0.85, "tear": 0.3}, "tip": "Drags long streaks of color"},
	{"name": "Swirl Mixer", "cat": "Mixing", "brush_size": 30.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "pick": 1.0, "paint": 0.0, "build": 1.0, "drag": 34.0, "streak": 0.65, "hairs": 18, "relief": 0.4, "lip": 0.2, "gloss": 0.5, "thin": 0.5, "marble": 1.0}, "tip": "Draws colors into each other like marbled paper"},
	{"name": "Fan Blender", "cat": "Mixing", "brush_size": 46.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "pick": 1.0, "paint": 0.0, "build": 0.8, "drag": 5.0, "streak": 0.6, "hairs": 22, "parch": 0.2, "lift": 0.5, "opacity": 0.85, "thin": 0.3, "soft": 0.15}, "tip": "Dry fan, feathers wet paint together"},
	{"name": "Mop Blender", "cat": "Mixing", "brush_size": 60.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "pick": 1.0, "paint": 0.0, "build": 0.5, "drag": 2.5, "soft": 0.95, "opacity": 0.8, "by": {"opacity": [["pressure", 0.4, 0.0]]}}, "tip": "Large and very soft, melts edges away"},
	{"name": "Soft Mixer", "cat": "Mixing", "brush_size": 36.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "pick": 0.8, "paint": 0.35, "build": 0.4, "drag": 5.0, "soft": 1.0, "opacity": 0.6, "by": {"opacity": [["pressure", 0.8, 0.0]]}}, "tip": "An airbrush that blends in your color"},
	{"name": "Wet Mixer", "cat": "Mixing", "brush_size": 28.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "glaze": 1, "pick": 0.85, "paint": 0.4, "stay": 15, "opacity": 0.55, "rewet": 0.5, "drag": 7.0, "bleed": 0.35, "soft": 0.3, "cloud": 0.25, "wet": 0.5}, "tip": "Your color runs into watercolor, dry or wet"},
	{"name": "Turning Nib", "cat": "Calligraphy", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 40.0, "nib_thin": 0.07, "steer": 3, "rough": 0.03, "edge_len": 0.4}, "tip": "Turns with the way you hold the pen"},
	{"name": "Turning Flat", "cat": "Paint", "brush_size": 30.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.2, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 45.0, "nib_thin": 0.14, "steer": 3, "streak": 0.4, "hairs": 30, "rough": 0.1, "edge_len": 0.5, "relief": 0.3, "lip": 0.2}, "tip": "Flat brush that turns with the way you hold it"},
	{"name": "Gilded Ink", "cat": "Calligraphy", "also": "Ink", "brush_size": 8.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.15, "pen_look": {"body": 8, "build": 1.0, "nib": 1, "nib_turn": 42.0, "nib_thin": 0.08, "pool": 0.45, "wet": 0.2, "more": [{"body": 8, "build": 1.0, "nib": 1, "nib_turn": 42.0, "nib_thin": 0.12, "foil": 1.0, "relief": 0.3, "gloss": 0.5, "wide": 1.32, "under": 1, "ink": "d4af37"}]}, "tip": "Broad nib ink framed in gleaming gold leaf"},
	{"name": "Sumi Wash & Ink", "cat": "Ink", "also": "Watercolor", "brush_size": 7.0, "width_dynamics_mode": 20, "width_dynamics_strength": 0.8, "stroke_taper_mode": 5, "stroke_taper_strength": 0.7, "pen_look": {"body": 8, "build": 1.0, "rough": 0.14, "hairs": 12, "parch": 0.18, "by": {"parch": [["speed", 0.7, 0.0]]}, "more": [{"body": 8, "glaze": 1, "opacity": 0.32, "bleed": 0.55, "cloud": 0.45, "soft": 0.6, "stay": 20, "wide": 2.8, "under": 1}]}, "tip": "Crisp sumi ink gliding over a wet wash"},
	{"name": "Watercolor & Pencil", "cat": "Watercolor", "also": "Sketching", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "glaze": 1, "opacity": 0.52, "stay": 25, "wet": 0.55, "bleed": 0.35, "cloud": 0.35, "settle": 0.4, "split": 0.35, "more": [{"body": 8, "build": 1.0, "wide": 0.16, "offset": 0.36, "tooth": 1.0, "melt": 0.5, "grit_size": 0.4, "opacity": 0.72, "wiggle": 0.25, "wiggle_len": 7.0, "ink": "2b2d38"}]}, "tip": "Pigment-splitting wash paired with a loose pencil line"},
	{"name": "Iridescent Oil", "cat": "Paint", "also": "Colorful", "brush_size": 28.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.35, "pen_look": {"body": 8, "build": 1.0, "relief": 0.85, "lip": 0.6, "gloss": 0.9, "streak": 0.55, "hairs": 22, "marble": 0.65, "pick": 0.45, "paint": 0.85, "drag": 5.0, "more": [{"body": 8, "build": 1.0, "wide": 0.65, "foil": 0.75, "opacity": 0.48, "tint": 1.0, "grad": [[0.0, "a5f3fc"], [0.33, "f0abfc"], [0.66, "fde68a"], [1.0, "a5f3fc"]], "by": {"tint": [["angle", 1.0, 0.0]]}}]}, "tip": "Impasto oil topped with angle-shifting pearl foil"},
	{"name": "Impasto Palette", "cat": "Paint", "brush_size": 32.0, "width_dynamics_mode": 5, "width_dynamics_strength": 0.7, "nib_angle_deg": 55.0, "pen_look": {"body": 8, "build": 1.0, "knife": 1.0, "relief": 0.95, "lip": 0.85, "tear": 0.35, "marble": 0.7, "pick": 0.55, "paint": 0.85, "drag": 10.0, "hair_tint": 0.45, "more": [{"body": 8, "build": 1.0, "wide": 1.25, "under": 1, "tooth": 0.9, "melt": 0.25, "grit_kind": 2, "grit_size": 1.2, "opacity": 0.55, "ink": "2"}]}, "tip": "Sculpted palette knife over raw canvas scumble"},
	{"name": "Bioluminescence", "cat": "Glow", "also": "Nature", "brush_size": 12.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 8, "soft": 0.4, "glow": 1.8, "tint": 1.0, "grad": [[0.0, "e0ffff"], [0.45, "22d3ee"], [1.0, "818cf8"]], "by": {"tint": [["drift", 1.0, 0.0]]}, "drift_len": 10.0, "more": [{"body": 8, "soft": 1.0, "wide": 3.4, "opacity": 0.38, "under": 1, "tint": 1.0, "grad": [[0.0, "0d9488"], [1.0, "4f46e5"]], "by": {"tint": [["drift", 1.0, 0.0]]}}, {"body": 2, "shape": 0, "size": 0.22, "gap": 1.1, "amount": 3, "scatter": 1.6, "size_rand": 0.8, "soft": 0.8, "ink": "e0ffff"}]}, "tip": "Glowing cyan-violet trail with drifting spores"},
	{"name": "Prism Plasma", "cat": "Glow", "also": "Digital", "brush_size": 10.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "stroke_taper_mode": 3, "pen_look": {"body": 8, "soft": 0.5, "opacity": 0.95, "tint": 1.0, "grad": [[0.0, "f43f5e"], [0.5, "38bdf8"], [1.0, "facc15"]], "by": {"tint": [["fade", 1.0, 0.0]]}, "fade_len": 45.0, "more": [{"body": 8, "soft": 1.0, "wide": 3.2, "opacity": 0.36, "under": 1}, {"body": 10, "threads": 9, "line": 0.04, "pull": 0.22, "swing": 0.85, "chaos": 0.8, "wide": 1.6, "ink": "2", "opacity": 0.75}, {"body": 8, "wide": 0.32, "ink": "ffffff", "soft": 0.25}]}, "tip": "Triple-layer beam with crackling plasma arcs"},
	{"name": "Stained Glass", "cat": "Craft", "also": "Colorful", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "build": 1.0, "foil": 0.35, "gloss": 0.9, "cloud": 0.35, "tint": 1.0, "grad": [[0.0, "2563eb"], [0.33, "10b981"], [0.66, "f59e0b"], [1.0, "e11d48"]], "by": {"tint": [["drift", 1.0, 0.0]]}, "drift_len": 10.0, "more": [{"body": 8, "build": 1.0, "wide": 1.48, "under": 1, "ink": "1a1c22", "relief": 0.65, "gloss": 0.35}]}, "tip": "Jewel-toned glass framed in raised dark lead"},
	{"name": "Embroidered Ribbon", "cat": "Craft", "also": "Patterns", "brush_size": 16.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "475569", "pen_look": {"body": 8, "build": 1.0, "craft": 1, "relief": 0.45, "more": [{"body": 8, "build": 1.0, "wide": 1.45, "under": 1, "foil": 0.35, "cap": 1, "streak": 0.15, "hairs": 24, "ink": "2"}, {"body": 8, "build": 1.0, "wide": 0.18, "foil": 0.9, "ink": "e6c25a"}]}, "tip": "Satin stitch over a cloth band with gold thread"},
	{"name": "Starlit Nebula", "cat": "Glow", "also": "Spray", "brush_size": 34.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 8, "soft": 1.0, "bleed": 0.8, "cloud": 0.85, "opacity": 0.34, "tint": 1.0, "grad": [[0.0, "4c1d95"], [0.45, "db2777"], [1.0, "06b6d4"]], "by": {"tint": [["drift", 1.0, 0.0]]}, "drift_len": 12.0, "more": [{"body": 8, "soft": 0.9, "opacity": 0.3, "glitter": 1.0, "wide": 0.9}, {"body": 2, "shape": 19, "size": 0.26, "gap": 1.5, "amount": 2, "scatter": 1.4, "size_rand": 0.85, "ink": "fffbeb"}]}, "tip": "Cosmic cloud veil dusted with twinkling stars"},
	{"name": "Enchanted Vine", "cat": "Nature", "also": "Craft", "brush_size": 9.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "ink_color2": "f472b6", "pen_look": {"body": 9, "sprout": 2.2, "grow": 2.4, "fork": 1, "tip": 1.3, "shape": 6, "line": 0.24, "curl": 0.45, "chaos": 0.4, "model": 0.65, "more": [{"body": 8, "soft": 0.9, "opacity": 0.2, "wide": 1.9, "under": 1, "ink": "1f2937"}, {"body": 2, "shape": 16, "size": 0.48, "gap": 1.8, "scatter": 0.9, "turn_rand": 1.0, "size_rand": 0.45, "ink": "2", "model": 0.7, "wide": 1.3}]}, "tip": "Branching vine with soft shadow and blossoms"},
	{"name": "Comic Halftone Ink", "cat": "Ink", "also": "Patterns", "brush_size": 6.0, "width_dynamics_mode": 14, "width_dynamics_strength": 0.8, "stroke_taper_mode": 5, "stroke_taper_strength": 0.8, "pen_look": {"body": 8, "build": 1.0, "rough": 0.04, "more": [{"body": 2, "shape": 0, "snap": 1, "gap": 0.28, "size": 0.24, "offset": 0.55, "wide": 1.8, "under": 1, "opacity": 0.55, "ink": "2"}]}, "tip": "Tapered G-pen with an offset halftone dot shadow"},
	{"name": "Chalk & Dust", "cat": "Charcoal", "also": "Texture", "brush_size": 18.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 11, "print": 4, "gap": 0.07, "tooth": 1.0, "melt": 0.18, "grit_kind": 1, "grit_size": 0.8, "opacity": 0.85, "hard": 0.35, "by": {"opacity": [["pressure", 0.7, 0.0]]}, "more": [{"body": 8, "soft": 1.0, "cloud": 0.65, "tooth": 0.85, "grit_kind": 5, "opacity": 0.22, "wide": 2.4, "under": 1}, {"body": 2, "shape": 15, "size": 0.14, "gap": 1.2, "amount": 3, "scatter": 1.2, "size_rand": 0.8, "opacity": 0.55}]}, "tip": "Solid chalk stick with dusty halo and loose crumbs"},
	{"name": "Woven Tapestry", "cat": "Texture", "also": "Craft", "brush_size": 22.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 7, "hatch_gap": 0.18, "cross": 1, "line": 0.14, "edge": 0.25, "mix": 0.7, "opacity": 0.85, "more": [{"body": 8, "tooth": 0.95, "grit_kind": 2, "grit_size": 2.2, "opacity": 0.45, "wide": 1.35, "under": 1, "ink": "2"}]}, "tip": "Cross-hatched weave layered on coarse linen"},
	{"name": "Silk & Gold Thread", "cat": "Threads", "also": "Craft", "brush_size": 20.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.3, "pen_look": {"body": 10, "threads": 26, "line": 0.025, "opacity": 0.48, "pull": 0.18, "swing": 0.78, "flow": 0.45, "mix": 0.75, "more": [{"body": 10, "threads": 3, "line": 0.045, "pull": 0.26, "swing": 0.86, "whirl": 0.25, "ink": "e6b84c", "opacity": 0.9}]}, "tip": "Flowing silk strands entwined with swirling gold"},
	{"name": "Spider Silk & Dew", "cat": "Webs", "also": "Nature", "brush_size": 2.2, "width_dynamics_mode": 0, "width_dynamics_strength": 0.4, "pen_look": {"body": 6, "web_kind": 3, "web": 42.0, "web_amt": 0.28, "line": 0.35, "web_ink": 0.42, "web_all": 1, "opacity": 0.85, "more": [{"body": 2, "shape": 12, "size": 0.55, "gap": 4.0, "scatter": 0.8, "size_rand": 0.7, "line": 0.18, "ink": "e0f2fe", "opacity": 0.75, "wide": 2.0}]}, "tip": "Delicate lace web sparkling with morning dewdrops"},
	{"name": "Double Exposure", "cat": "Sketching", "also": "Digital", "brush_size": 10.0, "width_dynamics_mode": 0, "width_dynamics_strength": 0.5, "pen_look": {"body": 8, "build": 1.0, "tooth": 0.75, "melt": 0.45, "rough": 0.2, "opacity": 0.9, "more": [{"body": 8, "build": 1.0, "offset": 0.42, "wiggle": 0.35, "wiggle_len": 10.0, "tooth": 0.8, "opacity": 0.45, "ink": "06b6d4", "under": 1}, {"body": 8, "build": 1.0, "offset": -0.42, "wiggle": 0.4, "wiggle_len": 11.0, "tooth": 0.8, "opacity": 0.45, "ink": "f43f5e", "under": 1}]}, "tip": "Grainy sketch with shifted cyan and rose ghosts"},
	{"name": "Sakura Breeze", "cat": "Nature", "also": "Watercolor", "brush_size": 18.0, "width_dynamics_mode": 18, "width_dynamics_strength": 0.0, "pen_look": {"body": 2, "shape": 21, "gap": 0.85, "amount": 2, "scatter": 1.4, "size_rand": 0.65, "turn_rand": 1.0, "tint": 1.0, "grad": [[0.0, "f472b6"], [0.55, "fbcfe8"], [1.0, "fff1f2"]], "by": {"tint": [["dab", 1.0, 0.0]]}, "model": 0.65, "shadow": 0.14, "more": [{"body": 8, "glaze": 1, "soft": 0.9, "cloud": 0.4, "opacity": 0.25, "wide": 2.2, "under": 1, "ink": "fbcfe8"}, {"body": 2, "shape": 0, "size": 0.12, "gap": 1.4, "amount": 3, "scatter": 1.7, "ink": "fef08a", "opacity": 0.75}]}, "tip": "Cherry petals drifting through a soft blush mist"},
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
			t = smoothstep(0.05, 0.85, pen_speed(speed_px) if _input_tables.has("speed") else speed_px / Tuning.speed_full)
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
static var own_points: Array = [0.0, 0.25, 0.5, 0.75, 1.0]:
	set(v):
		own_points = v
		_own_table = Brush.Curves.table(v) if not v.is_empty() and v[0] is Array else PackedFloat32Array()
static var _own_table := PackedFloat32Array()


static func own_curve(p: float) -> float:
	if not _own_table.is_empty():
		return Brush.Curves.at(_own_table, clampf(p, 0.0, 1.0))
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


# What the pen reports goes through these before any tool gets to see it. Empty: as it comes.
static var input_curves := {}            # "pressure", "tilt", "speed" -> curve
static var _input_tables := {}


static func set_input_curves(d: Variant) -> void:
	input_curves = {}
	_input_tables = {}
	if d is Dictionary:
		for k: String in ["pressure", "tilt", "speed"]:
			var c: Array = Curves.tidy(d.get(k))
			if not c.is_empty():
				input_curves[k] = c
				_input_tables[k] = Curves.table(c)


static func from_pen(k: String, x: float) -> float:
	return Curves.at(_input_tables[k], x) if _input_tables.has(k) else x


static func pen_pressure(raw_p: float) -> float:
	return from_pen("pressure", clampf((raw_p - Tuning.pressure_from) / maxf(0.05, Tuning.pressure_to - Tuning.pressure_from), 0.0, 1.0))


static func pen_tilt(length: float) -> float:
	return from_pen("tilt", clampf(length * Tuning.tilt_gain, 0.0, 1.0))


static func pen_speed(px: float) -> float:
	return from_pen("speed", clampf(px / Tuning.speed_full, 0.0, 1.0))


static func map_pressure(raw_p: float, curve: int) -> float:
	return 0.5 if raw_p <= 0.0 else shape_pressure(pen_pressure(raw_p), curve)


## The curve of one pen on its own.
static func shape_pressure(p: float, curve: int) -> float:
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
	var speed_t := pen_speed(speed_px)
	var mult := 1.0
	tilt = tilt.normalized() * pen_tilt(tilt.length()) if _input_tables.has("tilt") else tilt * Tuning.tilt_gain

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
			# Held as usual, the nib has just the angle it was given.
			var nib_rad := deg_to_rad(nib_angle_deg) + (tilt.angle() - PI * 0.25 if tilt_len > 0.08 else 0.0)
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

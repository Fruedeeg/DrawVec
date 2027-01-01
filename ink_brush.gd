extends RefCounted
## Turns the line of a stroke into what a brush leaves behind: a plain line, bristles, shapes along
## the way, a repeating pattern or an outline.
##
## A brush is a small dictionary ("look") that only holds what differs from PARAMS. The work is done
## piece by piece: feed() takes the next points of a stroke, end() closes it. While a stroke is
## being drawn only new points are fed, and the open end is a copy() that gets closed and thrown
## away. That keeps long strokes fast, and a finished stroke looks exactly like it did while it was
## drawn. Everything is measured in widths of the stroke, so it scales along with it.

const PaperGrain := preload("res://paper_grain.gd")
const Own := preload("res://brush_textures.gd")
const Curves := preload("res://curves.gd")
const Paint := preload("res://paint.gd")

enum Body { LINE, BRISTLES, STAMPS, PATTERN, OUTLINE, RIBBON, SKETCH, HATCHING, WASH, BRANCH, THREADS, TIP }

const BODY_NAMES := ["Line", "Bristles", "Shapes", "Pattern", "Outline", "Ribbon", "Sketch", "Hatching", "Paint", "Branches", "Threads", "Real Tip"]
const BODY_HINTS := ["One solid line", "Many hairs side by side", "Shapes placed along the way", "A pattern that repeats", "Only the edges", "A band that turns over", "Thin lines that connect to what is nearby", "Slanted lines, as for shading", "For pencils, ink and watercolor, with real edges, bristles and paper", "Twigs that grow out of the line", "Fine threads on springs that swing behind the pen", "Prints of charcoal, bristles, sponges and more, one after another"]

## key: [name, lowest, highest, step, default, hint]
const PARAMS := {
	"body": ["Type", 0, 11, 1, 0, ""],
	# line and outline
	"edge": ["Roughness", 0.0, 1.0, 0.05, 0.0, "Uneven edges, like ink on rough paper"],
	"edge_len": ["Grain Size", 0.1, 3.0, 0.05, 0.6, ""],
	"pulse": ["Width Wobble", 0.0, 1.0, 0.05, 0.0, "The line gets thicker and thinner by itself"],
	"pulse_len": ["Wobble Length", 1.0, 30.0, 0.5, 8.0, ""],
	"wiggle": ["Wiggle", 0.0, 2.0, 0.05, 0.0, "The line wanders off its path, as if drawn loosely"],
	"wiggle_len": ["Wiggle Length", 1.0, 30.0, 0.5, 8.0, ""],
	"cap": ["Ends", 0, 2, 1, 0, ""],
	"line": ["Line Width", 0.03, 1.0, 0.01, 0.16, "Of the lines that make up the pattern or outline"],
	# bristles
	"count": ["Bristles", 2, 40, 1, 7, ""],
	"thick": ["Bristle Width", 0.2, 2.0, 0.05, 1.0, ""],
	"spread": ["Spread", 0.3, 2.0, 0.05, 1.0, ""],
	"dry": ["Dryness", 0.0, 1.0, 0.05, 0.3, "How often a bristle runs out of ink. Pressing harder helps."],
	"fray": ["Fraying", 0.0, 1.0, 0.05, 0.25, "Bristles wander from their place"],
	# shapes
	"shape": ["Shape", 0, 34, 1, 0, ""],
	"gap": ["Spacing", 0.08, 5.0, 0.02, 1.2, ""],
	"size": ["Size", 0.1, 2.5, 0.05, 1.0, ""],
	"size_rand": ["Size Variation", 0.0, 1.0, 0.05, 0.0, ""],
	"scatter": ["Scatter", 0.0, 3.0, 0.05, 0.0, "How far shapes land from the line"],
	"amount": ["Amount", 1, 8, 1, 1, "Shapes at each step"],
	"turn": ["Angle", 0.0, 360.0, 5.0, 0.0, ""],
	"turn_rand": ["Angle Variation", 0.0, 1.0, 0.05, 0.0, ""],
	"squash": ["Roundness", 0.1, 1.0, 0.05, 1.0, "Low values make shapes narrow"],
	"follow": ["Follow the Line", 0, 1, 1, 1, "Shapes turn with the line"],
	"density": ["Density", 0.05, 1.0, 0.05, 1.0, "How many of the shapes really appear"],
	"spin": ["Turn per Step", 0.0, 180.0, 5.0, 0.0, "Each shape is turned further than the one before"],
	"sides": ["Alternate Sides", 0.0, 2.0, 0.05, 0.0, "Left, right, left, like footsteps"],
	"load": ["Paint Load", 0.0, 300.0, 5.0, 0.0, "How far the paint lasts, in line widths. Off never runs out."],
	"lift": ["Light Touch", 0.0, 1.0, 0.05, 0.0, "Pressing lightly puts fewer bristles on the paper"],
	"relief": ["Thick Paint", 0.0, 1.0, 0.05, 0.0, "How high the paint stands. It catches the light."],
	"knife": ["Knife Ridges", 0.0, 1.0, 0.05, 0.0, "From fine bristle marks to the few hard ridges of a knife"],
	"lip": ["Raised Rim", 0.0, 1.0, 0.05, 0.0, "Paint squeezed out to the sides"],
	"skin": ["Surface Grain", 0.0, 1.0, 0.05, 0.0, "Small bumps and pits all over the paint"],
	"gloss": ["Shine", 0.0, 1.0, 0.05, 0.0, "Wet oil shines, gouache is matte"],
	"marble": ["Streaky Color", 0.0, 1.0, 0.05, 0.0, "The second color runs through the paint in streaks"],
	"tear": ["Torn Edge", 0.0, 1.0, 0.05, 0.0, "Lumps are missing at the edge"],
	"model": ["Light and Shade", 0.0, 1.0, 0.05, 0.0, "Every piece gets a bright and a dark side"],
	# nib and ink
	"nib": ["Broad Nib", 0, 1, 1, 0, "Thick and thin by direction, with slanted ends"],
	"nib_turn": ["Nib Angle", 0.0, 360.0, 5.0, 40.0, ""],
	"steer": ["Tip Turns With", 0, 4, 1, 0, ""],
	"nib_thin": ["Thinnest Line", 0.02, 0.6, 0.02, 0.1, ""],
	"pool": ["Shading", 0.0, 1.0, 0.05, 0.0, "Slow strokes get dark, quick ones stay pale"],
	"sheen": ["Sheen", 0.0, 1.0, 0.05, 0.0, "The second color shines where much ink dried"],
	"rail": ["Split Nib", 0.0, 1.0, 0.05, 0.0, "Press hard and the line breaks into two rails"],
	"skip": ["Skips", 0.0, 1.0, 0.05, 0.0, "The ink doesn't always come"],
	"seep": ["Soaks In", 0.0, 1.0, 0.05, 0.0, "Soft paper drinks the ink"],
	"foil": ["Metal", 0.0, 1.0, 0.05, 0.0, "Mirrors the light. It moves when you move the page."],
	"glitter": ["Glitter", 0.0, 1.0, 0.05, 0.0, "Flakes that sparkle when you move the page"],
	"craft": ["Material", 0, 10, 1, 0, ""],
	"felt": ["Felt", 0.0, 1.0, 0.05, 0.0, "Fibers and uneven ink, as from a real marker"],
	# real tips
	"print": ["Tip", 0, 23, 1, 0, ""],
	"hard": ["Contrast", 0.0, 1.0, 0.05, 0.3, "Low is soft, high keeps only the strongest marks"],
	# threads
	"threads": ["Threads", 1, 48, 1, 14, ""],
	"pull": ["Springs", 0.02, 1.0, 0.02, 0.3, "Weak springs swing far out"],
	"swing": ["Swing", 0.0, 0.97, 0.01, 0.6, "How long they keep moving"],
	"flow": ["Drift", 0.0, 1.0, 0.05, 0.0, "Currents on the page carry them along"],
	"fall": ["Gravity", -1.0, 1.0, 0.05, 0.0, "Pulls them down, or up"],
	"whirl": ["Spin", 0.0, 1.0, 0.05, 0.0, "They circle around the pen"],
	"dab": ["Short Strokes", 0.0, 20.0, 0.25, 0.0, "Lifts again and again, every so many line widths"],
	"weave": ["Canvas Below", 0.0, 1.0, 0.05, 0.0, "The paper chosen under Texture shows through the paint"],
	# paint
	"build": ["Build-Up", 0.0, 1.0, 0.05, 0.0, "How much darker a stroke gets where it crosses itself"],
	"glaze": ["Glaze", 0, 1, 1, 0, "Colors below shine through and mix, so yellow over blue turns green"],
	"rough": ["Rough Edge", 0.0, 1.5, 0.05, 0.0, "Ink that frays on the paper, more so with a light touch"],
	"streak": ["Bristle Marks", 0.0, 1.0, 0.05, 0.0, "Lighter and darker lines along the stroke"],
	"hairs": ["Bristles", 2, 80, 1, 24, ""],
	"parch": ["Dryness", 0.0, 1.0, 0.05, 0.0, "Bristles skip over the paper. Pressing harder helps."],
	"melt": ["Soft Grain", 0.0, 1.0, 0.05, 0.4, "Low is crisp like chalk, high is smooth like graphite"],
	"bleed": ["Bleeding", 0.0, 1.0, 0.05, 0.0, "The water runs out unevenly"],
	"cloud": ["Uneven Pigment", 0.0, 1.0, 0.05, 0.0, "Darker and lighter spots inside"],
	"bloom": ["Blooms", 0.0, 1.0, 0.05, 0.0, "Rings where extra water pushed the pigment away"],
	"thin": ["Thinned", 0.0, 1.0, 0.05, 0.0, "Runny paint that lets the colors below shine through"],
	"lead": ["Graphite", 0.0, 1.0, 0.05, 0.0, "Black stays a dark, silvery gray, as with a real lead"],
	"deepen": ["Darker in Layers", 0.0, 1.0, 0.05, 0.0, "How far going over the same place again darkens the color"],
	# branches
	"sprout": ["Spacing", 0.15, 12.0, 0.05, 1.6, ""],
	"grow": ["Length", 0.2, 12.0, 0.1, 2.5, ""],
	"grow_turn": ["Angle", 0.0, 180.0, 5.0, 50.0, "Between the line and its twigs"],
	"curl": ["Curl", -1.0, 1.0, 0.05, 0.2, ""],
	"fork": ["Forks", 0, 3, 1, 1, "How often twigs split again"],
	"chaos": ["Wildness", 0.0, 1.0, 0.05, 0.25, "No twig is like the other"],
	"tip": ["Leaf Size", 0.0, 3.0, 0.05, 0.0, "Puts a shape at the end of each twig"],
	"stem": ["Stem", 0, 1, 1, 1, "Draws the line itself too"],
	# ribbon, sketch, hatching
	"twist": ["Twist Length", 1.0, 30.0, 0.5, 9.0, "How far until the band has turned over"],
	"web": ["Reach", 1.0, 60.0, 0.5, 6.0, "How far away the lines still connect"],
	"web_amt": ["Connections", 0.05, 1.0, 0.05, 0.4, ""],
	"web_ink": ["Link Strength", 0.02, 1.0, 0.02, 1.0, "How dark the connections are"],
	"web_kind": ["Connect With", 0, 5, 1, 0, ""],
	"web_all": ["Other Lines Too", 0, 1, 1, 0, "Also connects to lines you drew before with this pen"],
	"hatch_turn": ["Direction", 0.0, 180.0, 5.0, 45.0, "Of the lines, on the page"],
	"hatch_gap": ["Line Distance", 0.08, 2.0, 0.02, 0.3, ""],
	"cross": ["Cross Lines", 0, 2, 1, 0, ""],
	# pattern
	"tile": ["Pattern", 0, 29, 1, 0, ""],
	"tile_len": ["Length", 0.3, 4.0, 0.05, 1.0, ""],
	"tile_h": ["Height", 0.2, 3.0, 0.05, 1.0, ""],
	# all
	"offset": ["Offset", -2.0, 2.0, 0.05, 0.0, "Moves everything to one side of the pen"],
	"paper": ["Paper Texture", 0.0, 1.0, 0.05, 0.0, "The paper shows through. Pressing harder covers more."],
	"fade_len": ["Distance", 5.0, 300.0, 5.0, 40.0, "How long it takes, in line widths"],
	"beat_len": ["Rhythm", 2.0, 60.0, 1.0, 12.0, "How long one beat is, in line widths"],
	"paper_size": ["Texture Size", 0.05, 1.5, 0.05, 0.3, ""],
	"paper_kind": ["Texture", 0, 4, 1, 0, ""],
	"paper_fix": ["Stays on the Page", 0, 1, 1, 0, "Strokes share one texture instead of each having its own"],
	"flip": ["Random Mirroring", 0, 1, 1, 0, ""],
	"amount_rand": ["Amount Variation", 0.0, 1.0, 0.05, 0.0, ""],
	"snap": ["Fixed Grid", 0, 1, 1, 0, "Shapes keep their place on the page, as in printed comics"],
	"shape_b": ["Second Shape", 0, 35, 1, 0, "Taken in turn with the first one"],
	# ink
	"opacity": ["Opacity", 0.02, 1.0, 0.02, 1.0, "Ink builds up where a line crosses itself"],
	"soft": ["Soft Edge", 0.0, 1.0, 0.05, 0.0, ""],
	"wet": ["Watercolor Edge", 0.0, 1.0, 0.05, 0.0, "Ink gathers at the edge, as when a wet line dries"],
	"glow": ["Glow", 0.0, 3.0, 0.05, 0.0, "Light around the line in the second color"],
	"across": ["Color to the Edge", 0.0, 1.0, 0.05, 0.0, "The edges take on the second color"],
	"tint": ["Second Color", 0.0, 1.0, 0.05, 0.0, "How far along the gradient the color is"],
	"hue": ["Hue", -0.5, 0.5, 0.01, 0.0, ""],
	"sat": ["Saturation", -1.0, 1.0, 0.05, 0.0, ""],
	"val": ["Brightness", -1.0, 1.0, 0.05, 0.0, ""],
	"hue_rand": ["Hue", 0.0, 0.5, 0.01, 0.0, ""],
	"sat_rand": ["Saturation", 0.0, 1.0, 0.05, 0.0, ""],
	"val_rand": ["Brightness", 0.0, 1.0, 0.05, 0.0, ""],
	"hue_each": ["Hue", 0.0, 0.5, 0.01, 0.0, ""],
	"sat_each": ["Saturation", 0.0, 1.0, 0.05, 0.0, ""],
	"val_each": ["Brightness", 0.0, 1.0, 0.05, 0.0, ""],
	"side": ["One-Sided", 0.0, 1.0, 0.05, 0.0, "One edge is firm, the other fades out"],
	"twin": ["Two-Sided Color", 0.0, 1.0, 0.05, 0.0, "Goes from the pen color to the second color across the line"],
	# paper
	"tooth": ["Paper Grain", 0.0, 1.0, 0.05, 0.0, "The paper shows where there is little ink"],
	"settle": ["Settling", 0.0, 1.0, 0.05, 0.0, "Pigment gathers in the pits of the paper"],
	"grit_kind": ["Paper", 0, 7, 1, 0, ""],
	"grit_size": ["Grain Size", 0.25, 8.0, 0.05, 1.0, ""],
	# accidents
	"feather": ["Feathering", 0.0, 2.0, 0.05, 0.0, "Ink creeps into the paper in fine hairs"],
	"blob": ["Ink Blots", 0.0, 1.5, 0.05, 0.0, "Ink gathers where the line starts and ends"],
	"drip": ["Drips", 0.0, 1.0, 0.05, 0.0, "Wet paint runs down the page"],
	"drip_len": ["Drip Length", 0.5, 20.0, 0.5, 5.0, ""],
	"drip_turn": ["Runs Toward", 0.0, 360.0, 5.0, 90.0, "As if you tilted the paper. 90° is down"],
	# water
	"water": ["Water", 0.0, 1.0, 0.05, 0.5, "Little is dry and scratchy, a lot runs and spreads"],
	"stay": ["Stays Wet", 0.0, 60.0, 1.0, 0.0, "For this many seconds, new strokes run into it"],
	"rewet": ["Loosens Dry Paint", 0.0, 1.0, 0.05, 0.0, "Makes dried watercolor wet again. A lot also washes it out"],
	"finer": ["", 1, 4, 1, 1, ""],
	"split": ["Pigments Separate", 0.0, 1.0, 0.05, 0.0, "The color parts into a warm and a cool one as it dries"],
	"hair_tint": ["Colorful Bristles", 0.0, 1.0, 0.05, 0.0, "Every bristle carries a slightly different color"],
	"smear": ["Catches on Bumps", 0.0, 1.0, 0.05, 0.0, "Paint piles up in front of the bumps of the paper"],
	# mixing
	"pick": ["Picks Up Color", 0.0, 1.0, 0.05, 0.0, "Takes color from the ink it crosses and drags it along"],
	"paint": ["Own Color", 0.0, 1.0, 0.05, 1.0, "At 0 it only moves what is already there"],
	"drag": ["Carries It", 1.0, 80.0, 1.0, 12.0, "How far, in line widths"],
	"blend": ["Light Touch Blends", 0.0, 1.0, 0.05, 0.0, "A light touch only mixes, pressing harder adds paint"],
	"spend": ["Paint Runs Out", 0.0, 100.0, 1.0, 0.0, "Then it only blends. How far, in line widths, 0 is never"],
	"keep": ["Dirty Brush", 0.0, 1.0, 0.05, 0.0, "Starts with some of the color it picked up last"],
	# layers
	"wide": ["Layer Size", 0.05, 6.0, 0.05, 1.0, "Compared to the pen"],
	"under": ["Below the Pen", 0, 1, 1, 0, ""],
	"page_len": ["Page", 40.0, 4000.0, 20.0, 400.0, "How far until it turns back"],
	"drift_len": ["Drift", 1.0, 80.0, 1.0, 10.0, "How slowly it wanders, in line widths"],
	"press": ["Follows Pressure", 0.0, 1.0, 0.05, 1.0, "How much the size of shapes and patterns changes with the width of the line"],
	"core": ["Center Line", 0.0, 0.95, 0.05, 0.0, "A line in the second color on top"],
	"halo": ["Border", 0.0, 2.0, 0.05, 0.0, "A border in the second color around the line"],
	"shadow": ["Shadow", 0.0, 2.0, 0.05, 0.0, ""],
	"mix": ["Color Mix", 0.0, 1.0, 0.05, 0.0, "Pieces get random colors between the pen color and the second color"],
	# settings of the pen itself, only here so they can follow an input
	"pen_size": ["Size", 0.0, 1.0, 0.05, 1.0, ""],
	"pen_press": ["Pressure Amount", 0.0, 1.0, 0.05, 1.0, ""],
	"pen_least": ["Min Width", 0.0, 1.0, 0.05, 1.0, ""],
	"pen_react": ["Response", 0.0, 1.0, 0.05, 1.0, ""],
	"pen_nib": ["Nib Angle", 0.0, 1.0, 0.05, 1.0, ""],
	"pen_smooth": ["Smoothing", 0.0, 1.0, 0.05, 1.0, ""],
	"pen_taper": ["Taper Amount", 0.0, 1.0, 0.05, 1.0, ""],
	"pen_taper_len": ["Taper Length", 0.0, 1.0, 0.05, 1.0, ""],
	"pen_fill": ["Fill Opacity", 0.0, 1.0, 0.05, 1.0, ""],
	"pen_dash": ["Dash Length", 0.0, 1.0, 0.05, 1.0, ""],
	"pen_gap": ["Dash Gap", 0.0, 1.0, 0.05, 1.0, ""],
}

## Of the pen itself: worked out by the canvas while drawing, not by the brush.
const OF_PEN := ["pen_size", "pen_press", "pen_least", "pen_react", "pen_nib", "pen_smooth", "pen_taper", "pen_taper_len", "pen_fill", "pen_dash", "pen_gap"]
## So is what a brush does with the color it crosses.
const OF_MIXING := ["pick", "paint", "drag", "blend", "spend"]
## These can't change in the middle of a stroke. What the inputs say when it begins counts for all of it.
const AT_START := ["edge_len", "pulse_len", "wiggle_len", "count", "hairs", "threads", "twist", "hatch_turn", "hatch_gap", "tile_len", "paper_size", "grit_size",
	"dab", "water", "stay", "rewet", "deepen", "keep", "build", "spin", "press", "hue_each", "sat_each", "val_each", "pen_taper", "pen_taper_len", "pen_fill", "pen_dash", "pen_gap"]
## Angles are turned further by an input instead of getting smaller.
const TURNED := {"turn": 360.0, "hatch_turn": 180.0, "drip_turn": 360.0, "pen_nib": 180.0}

## What every body can do with its ink. Any of these, or the ones in FINE, needs a color of its own for
## every corner; without them a brush is drawn the simpler and faster way.
const INK := ["opacity", "tint", "hue", "sat", "val", "hue_rand", "sat_rand", "val_rand", "hue_each", "sat_each", "val_each"]
const FINE := ["soft", "wet", "glow", "across", "side", "twin", "relief", "tooth", "settle", "pick", "feather", "build", "glaze", "rough", "streak", "marble", "pool", "sheen", "rail", "skip", "seep", "foil", "glitter", "craft", "felt", "model", "water", "stay"]
## For every brush: the paper it is drawn on, and mixing with what is already there.
const SHARED := ["tooth", "settle", "melt", "grit_kind", "grit_size", "build", "glaze", "pick", "paint", "drag", "blend", "spend", "keep", "deepen", "drip", "drip_len", "drip_turn", "water", "stay", "rewet", "finer", "split", "smear", "lead"]
const SIGNED := ["hue", "sat", "val"]    # random inputs push these both ways
const MOST_LAYERS := 3                   # besides the pen itself

const PAPER_NAMES := ["Rough", "Canvas", "Lines", "Dots", "Fibers"]

const CRAFT_NAMES := ["Plain", "Satin Stitch", "Rope", "Knitting", "Pearls", "Sequins", "Stripes", "Checks", "Dots", "Braid", "Zipper"]

const TIP_NAMES := ["Soft Round", "Round", "Pencil Side", "Charcoal", "Chalk", "Pastel", "Round Bristle", "Flat Bristle", "Fan", "Dry Brush", "Sponge", "Cloth",
	"Splash", "Speckles", "Fine Spray", "Water Drop", "Wash", "Foliage", "Grass", "Fur", "Cloud", "Stone", "Roller", "Knife"]

const WEB_NAMES := ["Lines", "Short Lines", "Fur", "Arcs", "Long Lines", "Corners"]

const CAP_NAMES := ["Round", "Flat", "Pointed"]

## Which of PARAMS a body uses, in the order they are shown.
const USES := [
	["edge", "edge_len", "pulse", "pulse_len", "wiggle", "wiggle_len", "paper", "paper_kind", "paper_size", "paper_fix", "core", "halo", "shadow", "offset", "soft", "wet", "glow", "across", "side", "twin", "relief", "feather", "blob", "nib", "nib_turn", "nib_thin", "steer", "pool", "sheen", "rail", "skip", "seep", "foil", "glitter", "craft", "felt", "rough"],
	["count", "thick", "spread", "dry", "fray", "edge", "paper", "paper_kind", "paper_size", "paper_fix", "pulse", "pulse_len", "wiggle", "wiggle_len", "mix", "shadow", "offset", "glow", "across", "load", "lift", "relief", "side", "twin"],
	["gap", "size", "size_rand", "scatter", "amount", "amount_rand", "density", "turn", "turn_rand", "spin", "follow", "steer", "flip", "squash", "sides", "shape_b", "snap", "press", "paper", "paper_kind", "paper_size", "paper_fix", "wiggle", "wiggle_len", "mix", "model", "shadow", "offset", "soft", "wet"],
	["tile_len", "tile_h", "line", "press", "wiggle", "wiggle_len", "mix", "shadow", "offset"],
	["line", "edge", "edge_len", "pulse", "pulse_len", "wiggle", "wiggle_len", "core", "shadow", "offset", "glow"],
	["twist", "edge", "edge_len", "wiggle", "wiggle_len", "shadow", "offset", "glow"],
	["web_kind", "web", "web_amt", "web_ink", "web_all", "line", "wiggle", "wiggle_len", "mix", "offset", "glow"],
	["hatch_turn", "hatch_gap", "line", "cross", "edge", "edge_len", "pulse", "pulse_len", "mix", "shadow", "offset"],
	["rough", "edge_len", "streak", "hairs", "parch", "load", "lift", "relief", "knife", "lip", "skin", "gloss", "marble", "tear", "weave", "thin", "hair_tint", "dab", "nib", "nib_turn", "nib_thin", "steer", "pool", "sheen", "rail", "skip", "seep", "foil", "glitter", "craft", "felt", "bleed", "cloud", "bloom", "pulse", "pulse_len", "wiggle", "wiggle_len", "soft", "wet", "glow", "across", "side", "twin", "feather", "blob", "cap", "shadow", "offset"],
	["sprout", "grow", "grow_turn", "curl", "fork", "chaos", "tip", "stem", "line", "follow", "press", "mix", "model", "shadow", "offset", "wiggle", "wiggle_len"],
	["threads", "line", "spread", "tooth", "pull", "swing", "flow", "fall", "whirl", "chaos", "press", "mix", "shadow", "offset", "wiggle", "wiggle_len"],
	["print", "gap", "size", "hard", "size_rand", "scatter", "amount", "amount_rand", "density", "turn", "turn_rand", "spin", "follow", "steer", "flip", "squash", "sides", "lift", "press", "relief", "gloss", "skin", "wet", "cloud", "load", "mix", "offset", "wiggle", "wiggle_len"],
]

## What can follow the pen: a parameter's value is multiplied by what an input says.
const DRIVEN := ["edge", "pulse", "wiggle", "core", "halo", "shadow", "mix", "line", "thick", "spread", "dry", "fray", "gap", "size", "size_rand",
	"scatter", "amount", "turn", "turn_rand", "squash", "density", "sides", "tile_h", "offset", "paper", "web", "web_amt", "web_ink",
	"opacity", "soft", "wet", "glow", "across", "tint", "hue", "sat", "val", "side", "twin", "relief", "feather", "bleed", "cloud", "grow", "tip", "curl", "sprout", "rough", "streak", "parch", "tooth", "water", "split", "hair_tint", "smear", "settle", "melt", "bloom", "build", "knife", "lip", "skin", "gloss", "marble", "tear", "weave", "thin", "lift", "nib_turn", "pool", "sheen", "rail", "skip", "seep", "foil", "glitter", "felt", "hard", "pull", "swing", "flow", "fall", "whirl",
	"edge_len", "pulse_len", "wiggle_len", "count", "load", "spin", "amount_rand", "model", "press", "hue_rand", "sat_rand", "val_rand", "hue_each", "sat_each", "val_each",
	"grow_turn", "fork", "chaos", "twist", "hatch_turn", "hatch_gap", "tile_len", "paper_size", "threads", "hairs", "nib_thin", "dab", "grit_size",
	"lead", "deepen", "drip", "drip_len", "drip_turn", "blob", "stay", "rewet", "pick", "paint", "drag", "blend", "spend", "keep",
	"pen_size", "pen_press", "pen_least", "pen_react", "pen_nib", "pen_smooth", "pen_taper", "pen_taper_len", "pen_fill", "pen_dash", "pen_gap"]

## What turns the tip besides its own angle: nothing (or the line, for shapes that follow it), the line for
## a broad nib, the way the pen leans, or turning the pen between the fingers. For the last two the canvas
## writes down how the pen was held: "aim" is where it leaned, "barrel" how far it was turned.
enum Steer { NONE, LINE, TILT, ROLL }
## Where the pen leans when one writes. Held like this, a broad nib has just the angle it was given.
const USUAL_LEAN := PI * 0.25

## Inputs: [name, hint, has to be written down while drawing]
const INPUTS := {
	"pressure": ["Pressure", "How hard you press", true],
	"speed": ["Speed", "How fast you draw", true],
	"tilt": ["Tilt", "How flat you hold the pen", true],
	"lean": ["Tilt Direction", "Where the pen leans", true],
	"roll": ["Barrel Roll", "For Apple Pencil Pro", true],
	"bend": ["Curves", "How tight the curve is", true],
	"time": ["Time", "Grows over three seconds", true],
	"angle": ["Direction", "Where the line goes", false],
	"fade": ["Distance", "From the start on", false],
	"repeat": ["Rhythm", "Up and down along the line", false],
	"dab": ["Random", "Different each time", false],
	"stroke": ["Random per Stroke", "Different for every stroke", false],
	"drift": ["Drift", "Wanders slowly by itself", false],
	"width": ["Line Width", "How wide the line is at that place", false],
	"page_x": ["Across the Page", "Where on the page it is, from side to side", false],
	"page_y": ["Down the Page", "Where on the page it is, from top to bottom", false],
}

## Tape that covers what is under it, and the same uncovered.
const TAPE_ON := {"cap": 1, "tape": 1}
const TAPE_OFF := {"body": 4, "cap": 1, "line": 0.05, "tape": 2}

## Parameters that only matter while another one is above zero.
const NEEDS := {"paper_kind": "paper", "paper_fix": "paper", "edge_len": "edge", "pulse_len": "pulse", "wiggle_len": "wiggle", "paper_size": "paper", "paint": "pick", "drag": "pick", "drip_len": "drip", "drip_turn": "drip", "smear": "tooth", "water": "glaze", "stay": "glaze", "rewet": "glaze", "deepen": "glaze", "lead": "tooth"}

const SHAPE_NAMES := ["Dot", "Square", "Triangle", "Diamond", "Star", "Heart", "Leaf", "Drop", "Plus", "Cross",
	"Chevron", "Dash", "Ring", "Moon", "Splat", "Grain", "Flower", "Snow", "Bar", "Spark", "My Shape",
	"Petal", "Maple", "Feather", "Bird", "Butterfly", "Paw", "Cloud", "Fir", "Blade", "Fish", "Comma", "Bristles", "Dab", "Sponge"]

const TILE_NAMES := ["Wave", "Zigzag", "Square Wave", "Scallops", "Loops", "Braid", "Chain", "Railway", "Ladder", "Ruler",
	"Stitches", "Dashes", "Dash Dot", "Hatching", "Barbed Wire", "Vine", "Arrows", "Double Line", "Triple Line", "Sawtooth",
	"Heartbeat", "Spring", "Fence", "Feather", "Rope", "Greek Key", "Lace", "Staff Lines", "Film Strip", "Waves"]

# Where the colors go, from the bottom up.
enum { SHADOW, HALO, MAIN, CORE }
const LAYER := 1000

static var _rnd := PackedFloat32Array()
static var _shapes: Array[PackedVector2Array] = []
static var _tiny: Array[PackedVector2Array] = []   # rounder ones with fewer corners, for specks
static var _tiles: Array = []            # [length, [lines], [triangles], where it begins, where it ends]
static var _lock := Mutex.new()

## What came out so far: LAYER * layer + color band -> triangles
var out := {}
## The colors belonging to it, corner by corner. Only filled by rich brushes, see is_rich().
var cols := {}
## Further brushes that draw along with this one: [[added to their layer numbers, brush], ...]
var subs: Array = []
var rich := false

var _c2 := Color.WHITE
var _c1 := Color.BLACK
var _lift := false                       # colors of its own only get lighter on a dark page
var _dark := false                       # colors for a dark page, while drawing
var _hued := false                       # color bands go around the color wheel
var _ramp := PackedColorArray()
var _wide := 1.0
var _now := Color.BLACK                  # the ink of what is drawn next
var _each := Vector3.ZERO                # how far this stroke is off in hue, saturation, brightness
var _jit := Vector3.ZERO
var _soft := 0.0
var _wet := 0.0
var _glow := 0.0
var _across := 0.0
var _w_now := 0.0
var _here := Vector2.ZERO
var _xs := PackedFloat32Array([-1.0, 1.0])
var _rows := [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]   # last section of the line and of its glow, column by column
var _rows_c := [PackedColorArray(), PackedColorArray(), PackedColorArray(), PackedColorArray(), PackedColorArray()]
var _row_on := PackedByteArray([0, 0, 0, 0, 0])
var _edge_c := PackedColorArray()

var _body := 0
var _v := {}                             # every parameter with its value
var _edge := 0.0
var _edge_len := 0.0
var _pulse := 0.0
var _pulse_len := 0.0
var _wiggle := 0.0
var _wiggle_len := 0.0
var _halo := 0.0
var _core := 0.0
var _shadow := 0.0
var _mix := 0.0
var _press := 0.0
var _fray := 0.0
var _offset := 0.0
var _paper := 0.0
var _by := {}                            # parameter -> [[input, amount, bend]]
var _base := {}                          # values before the inputs changed them
var _sense := {}                         # input -> one byte per point
var _at := 0                             # the point that is being drawn
var _at_b := 0
var _fine := 0.2                         # points closer together than this add nothing one could see
var _most := INF                         # longest piece that may stay straight
var _my := PackedVector2Array()          # a shape of the user's own
var _near := PackedVector2Array()        # places on other lines a sketch may connect to
var _pieces := false                     # made of single prints or shapes
var _joins := false
var _joined := PackedVector2Array()
var _past := PackedVector2Array()        # where a sketch has been
var _full := 1.0                         # usual width of the stroke
var _seed := 0
var _dash_on := 0.0
var _dash_off := 0.0

var _u := 0.0                            # way behind us, in widths
var _next := 0.0                         # where the next shape or tile starts
var _step_no := 0
var _pa := Vector2.ZERO                  # the last finished section
var _pb := Vector2.ZERO                  # the one after it, waiting for its direction
var _wa := 0.0
var _wb := 0.0
var _band_b := 0
var _have := 0
var _dir := Vector2.RIGHT
var _grid := 0.0                         # how far apart shapes on the page grid are
var _seen: Dictionary = {}               # the places on the grid that already have one
var _seen_old: Dictionary = {}
## What this brush wants from the paper, see paper_grain.gd.
var grit := Vector2.ZERO
var _side := 0.0
var _twin := 0.0
var _relief := 0.0
var _pick := 0.0
var _got2 := Color.BLACK
var _nib := false
var _steer := 0
var _nib_field := false
var _th_p := PackedVector2Array()       # threads: where they are, how they move, their ends with the side and half width
var _th_v := PackedVector2Array()
var _th_l := PackedVector2Array()
var _th_r := PackedVector2Array()
var _th_h := PackedFloat32Array()
var _th_at := Vector2.ZERO
var _dab_no := -1                       # which of the short strokes this is
var _dab_at := Vector2.ZERO             # and where it began
var _got := Color.BLACK                  # what a brush that picks up color carries right now
## Draws the stroke if its look is made by the shader, see paint.gd.
var paint: Paint.Painter = null
var _page := 0                           # of the book of looks
var _row_moves := false                  # some of it follows the pen
var fed := -1                            # how many points it has been given, see Stroke.wet_brush
var _drip_at := INF                      # where the next drip and blot are due
var _blot_at := INF
var _raw := Vector2.ZERO                 # the last point fed
var _raw_w := 0.0
var _edges := PackedVector2Array()       # corners of the last section, for each strip that is drawn
var _on := PackedByteArray()
var _sec_p := PackedVector2Array()       # sections of the tile that is being filled
var _sec_n := PackedVector2Array()
var _sec_u := PackedFloat32Array()
var _sec_w := PackedFloat32Array()


static func value(look: Dictionary, key: String) -> float:
	return float(look.get(key, PARAMS[key][4]))


## Everything a kind of brush can be set to.
static func uses(body: int) -> Array:
	return USES[clampi(body, 0, 11)] + INK + SHARED + OF_PEN


## Whether a brush needs a color of its own for every corner.
static func is_rich(look: Dictionary) -> bool:
	if look.has("grad") or int(look.get("body", 0)) in [Body.WASH, Body.THREADS, Body.TIP] or look.has("near"):
		return true
	var by: Dictionary = look.get("by", {})
	for k: String in INK + FINE:
		if look.has(k) or by.has(k):
			return true
	return by.has("web_ink") or by.has("load") or by.has("lift")


## Lengths that belong to an input: they are only kept while that input is used.
const INPUT_LENGTHS := {"fade": "fade_len", "repeat": "beat_len", "page_x": "page_len", "page_y": "page_len", "drift": "drift_len"}


## Only what differs from an ordinary line, or {} if nothing does.
static func tidy(look: Dictionary, layer := false) -> Dictionary:
	var t := {}
	var can := uses(int(look.get("body", 0)))
	for k: String in PARAMS:
		if not look.has(k):
			continue
		var p: Array = PARAMS[k]
		var v := clampf(float(look[k]), p[1], p[2])
		if is_equal_approx(v, float(p[4])):
			continue
		if k in can or k in ["body", "cap", "shape", "tile"] or k in INPUT_LENGTHS.values() or (layer and k in ["wide", "under"]):
			t[k] = int(v) if p[4] is int else snappedf(v, 0.001)
	var asked := {}
	for which in ["by", "idle"]:
		var had: Variant = look.get(which)
		if not had is Dictionary:
			continue
		var by := {}
		for k: String in DRIVEN:
			if not (had.has(k) and k in can and had[k] is Array) or (layer and k in OF_PEN):
				continue
			var list: Array = []
			for e: Variant in had[k]:
				if e is Array and e.size() >= 3 and INPUTS.has(str(e[0])):
					var one := [str(e[0]), snappedf(clampf(float(e[1]), -1.0, 1.0), 0.001), snappedf(clampf(float(e[2]), -1.0, 1.0), 0.01)]
					var curve := Curves.tidy(e[3]) if e.size() >= 4 else []
					if not curve.is_empty():
						one.append(curve)
					if which == "idle" and e.size() > 4 and e[4]:
						# Was on when all inputs of a setting were switched off together.
						if curve.is_empty():
							one.append([])
						one.append(true)
					list.append(one)
					asked[INPUT_LENGTHS.get(one[0], "")] = true
			if not list.is_empty():
				by[k] = list
		if not by.is_empty():
			t[which] = by
	for k: String in INPUT_LENGTHS.values():
		if t.has(k) and not asked.has(k):
			t.erase(k)
	if look.has("tape"):
		t["tape"] = clampi(int(look["tape"]), 1, 2)
		for k: String in ["box", "due"]:     # how well the answer below is known, see practice.gd
			if int(look.get(k, 0)) > 0:
				t[k] = int(look[k])
	if look.has("art") and (int(t.get("shape", 0)) == 20 or int(t.get("shape_b", 0)) == 21):
		t["art"] = str(look["art"])
	if look.has("grit_own") and value(t, "tooth") + value(t, "settle") + value(t, "weave") > 0.0:
		t["grit_own"] = str(look["grit_own"]).left(16)
	if look.has("print_own") and int(t.get("body", 0)) == Body.TIP:
		t["print_own"] = str(look["print_own"]).left(16)
	var grad := tidy_grad(look.get("grad"))
	if not grad.is_empty():
		t["grad"] = grad
	if look.has("near") and int(t.get("body", 0)) == Body.SKETCH:
		t["near"] = str(look["near"])
	if layer:
		var ink := str(look.get("ink", ""))
		if ink == "2" or (ink != "" and Color.html_is_valid(ink)):
			t["ink"] = ink
		if look.get("off", false):
			t["off"] = true
	elif look.get("more") is Array:
		var more := []
		for l: Variant in look["more"]:
			if l is Dictionary and more.size() < MOST_LAYERS:
				more.append(tidy(l, true))
		if not more.is_empty():
			t["more"] = more
	return t


## The colors of a gradient: [[place from 0 to 1, color], ...]. A color is a hex value, or "1" and "2"
## for the pen color and the second color.
static func tidy_grad(g: Variant) -> Array:
	var out := []
	if g is Array:
		for e: Variant in g:
			if e is Array and e.size() >= 2 and out.size() < 10 and (str(e[1]) in ["1", "2"] or Color.html_is_valid(str(e[1]))):
				out.append([snappedf(clampf(float(e[0]), 0.0, 1.0), 0.001), str(e[1])])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out if out.size() >= 2 else []


## The layers that are really drawn, without the pen itself.
static func layers(look: Dictionary) -> Array:
	return (look.get("more", []) as Array).filter(func(l: Dictionary) -> bool: return not l.has("off"))


## The inputs a brush needs to have written down for every point.
static func channels(look: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for l: Dictionary in [look] + layers(look):
		for list: Array in (l.get("by", {}) as Dictionary).values():
			for e: Array in list:
				if INPUTS[e[0]][2] and not out.has(e[0]):
					out.append(e[0])
		if (value(l, "lift") + value(l, "rough") + value(l, "parch") + value(l, "relief") + value(l, "rail") + value(l, "skip") > 0.0) and int(l.get("body", 0)) in [Body.LINE, Body.WASH, Body.BRISTLES] and not out.has("pressure"):
			out.append("pressure")
		if value(l, "pool") > 0.0 and not out.has("speed"):
			out.append("speed")
		var by_pen: String = {Steer.TILT: "aim", Steer.ROLL: "barrel"}.get(int(value(l, "steer")), "")
		if by_pen != "" and not out.has(by_pen):
			out.append(by_pen)
		if value(l, "side") > 0.0 and not out.has("lean"):
			out.append("lean")
		if value(l, "pick") > 0.0 and not out.has("mix_r"):
			out.append_array(PackedStringArray(["mix_r", "mix_g", "mix_b", "mix_a", "mix2_r", "mix2_g", "mix2_b", "mix2_a"] if is_painted(l) else ["mix_r", "mix_g", "mix_b", "mix_a"]))
	return out


# ---------------------------------------------------------------- Colors

static var _ramps := {}


## 65 colors from one end of the gradient to the other, mixed the way the eye sees them, or like paint.
static func ramp(c1: Color, c2: Color, grad: Array, pigment := false) -> PackedColorArray:
	var key := hash([c1, c2, grad, pigment])
	_lock.lock()
	var got: PackedColorArray = _ramps.get(key, PackedColorArray())
	_lock.unlock()
	if not got.is_empty():
		return got
	var at := PackedFloat32Array([0.0, 1.0])
	var labs := [_lab(c1), _lab(c2)]
	var inks := [c1, c2]
	if not grad.is_empty():
		at.clear()
		labs = []
		inks = []
		for e: Array in grad:
			at.append(e[0])
			inks.append(c1 if e[1] == "1" else (c2 if e[1] == "2" else Color.html(e[1])))
			labs.append(_lab(inks[-1]))
	var k := 0
	for i in 65:
		var t := i / 64.0
		while k < at.size() - 2 and t > at[k + 1]:
			k += 1
		var f := clampf((t - at[k]) / maxf(0.0001, at[k + 1] - at[k]), 0.0, 1.0)
		got.append(mix_paint(Color(inks[k], 1.0), Color(inks[k + 1], 1.0), f) if pigment else _from_lab((labs[k] as Vector3).lerp(labs[k + 1], f)))
	if grad.is_empty():
		got[0] = Color(c1, 1.0)
		got[64] = Color(c2, 1.0)
	_lock.lock()
	if _ramps.size() > 80:
		_ramps.clear()
	_ramps[key] = got
	_lock.unlock()
	return got


# Oklab.
static func _lab(c: Color) -> Vector3:
	c = c.srgb_to_linear()
	var l := pow(0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b, 1.0 / 3.0)
	var m := pow(0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b, 1.0 / 3.0)
	var s := pow(0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b, 1.0 / 3.0)
	return Vector3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


static func _from_lab(v: Vector3) -> Color:
	var l := v.x + 0.3963377774 * v.y + 0.2158037573 * v.z
	var m := v.x - 0.1055613458 * v.y - 0.0638541728 * v.z
	var s := v.x - 0.0894841775 * v.y - 1.2914855480 * v.z
	l = l * l * l
	m = m * m * m
	s = s * s * s
	return Color(clampf(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s, 0.0, 1.0), clampf(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s, 0.0, 1.0),
		clampf(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s, 0.0, 1.0)).linear_to_srgb()


## How much of its place a print really covers, for strokes that are too small to show it.
const PRINT_COVER := [0.9, 1.0, 1.1, 0.75, 0.8, 0.8, 0.4, 0.4, 0.35, 0.65, 0.14, 0.11, 0.1, 0.08, 0.08, 0.1, 0.25, 0.17, 0.12, 0.2, 0.3, 0.28, 1.4]


## One color for a brush seen from far away.
static func mean_ink(look: Dictionary, c1: Color, c2: Color) -> Color:
	var by: Dictionary = look.get("by", {})
	var t := value(look, "tint") * (0.5 if by.has("tint") else 1.0) + 0.5 * value(look, "mix") + 0.3 * value(look, "across") + 0.5 * value(look, "twin")
	var c := ramp(c1, c2, look.get("grad", []))[clampi(roundi(t * 64.0), 0, 64)]
	c = _shifted(c, value(look, "hue") * (0.5 if by.has("hue") else 1.0), value(look, "sat"), value(look, "val"))
	return Color(c, clampf(value(look, "opacity") * (0.6 if by.has("opacity") else 1.0) * (1.0 - 0.4 * value(look, "soft")) * lerpf(1.0, 0.42, smoothstep(0.86, 1.0, value(look, "soft"))) * (1.0 - 0.45 * value(look, "wet")) * (1.0 - 0.4 * value(look, "tooth")) * (1.0 - 0.4 * value(look, "side")), 0.02, 1.0))


static func _shifted(c: Color, h: float, sa: float, v: float) -> Color:
	if h == 0.0 and sa == 0.0 and v == 0.0:
		return c
	var s0 := c.s
	# Brighter also means paler for a color that is already as bright as it gets.
	var v1 := c.v + v
	if s0 > 0.02:
		s0 = clampf(s0 + sa - maxf(0.0, v1 - 1.0), 0.0, 1.0)
	return Color.from_hsv(fposmod(c.h + h, 1.0), s0, clampf(v1, 0.0, 1.0))


## A drawing as a shape for brushes: its triangles, one unit wide.
static func pack_art(tris: PackedVector2Array) -> String:
	if tris.size() < 3 or tris.size() > 1800:
		return ""
	var box := Rect2(tris[0], Vector2.ZERO)
	for q in tris:
		box = box.expand(q)
	var k := 1.0 / maxf(0.0001, maxf(box.size.x, box.size.y))
	var b := PackedByteArray()
	for q in tris:
		var v := (q - box.get_center()) * k
		b.append(clampi(roundi(v.x * 254.0) + 128, 0, 255))
		# Shapes count y upwards.
		b.append(clampi(roundi(-v.y * 254.0) + 128, 0, 255))
	return Marshalls.raw_to_base64(b)


static var _arts := {}


static func _unpack_art(t: String) -> PackedVector2Array:
	_lock.lock()
	if not _arts.has(t):
		var b := Marshalls.base64_to_raw(t)
		var v := PackedVector2Array()
		for i in range(0, b.size() - b.size() % 6, 2):
			v.append(Vector2(b[i] - 128, b[i + 1] - 128) / 254.0)
		if _arts.size() > 64:
			_arts.clear()
		_arts[t] = v
	var got: PackedVector2Array = _arts[t]
	_lock.unlock()
	return got


## How far a brush reaches to each side, in widths. 0.5 is the edge of a plain line.
static func reach(look: Dictionary) -> float:
	var r := 0.5
	match int(look.get("body", 0)):
		Body.BRISTLES:
			r = 0.5 * value(look, "spread") + 0.2 * value(look, "fray") + 0.1
		Body.SKETCH:
			if look.has("near") or value(look, "web_kind") > 1.0:
				r = 0.5 + value(look, "web") * [1.0, 0.7, 0.5, 1.0, 0.5, 1.0][int(value(look, "web_kind"))]
		Body.STAMPS, Body.TIP:
			r = value(look, "scatter") + 0.75 * value(look, "size") + value(look, "sides") + 0.5 * value(look, "snap")
		Body.PATTERN:
			r = 0.5 * value(look, "tile_h") + 0.5 * value(look, "line")
		Body.HATCHING:
			r = 0.6
		Body.WASH:
			r = 0.5 + 0.5 * value(look, "bleed") + 0.5 * value(look, "rough") + 0.25 * value(look, "feather") + 0.4 * value(look, "seep")
		Body.BRANCH:
			r = 0.5 + value(look, "grow") * 1.7 + value(look, "tip")
		Body.THREADS:
			r = 0.6 * value(look, "spread") + 2.0 * value(look, "swing") + 3.0 * value(look, "flow") + 4.0 * absf(value(look, "fall"))
	for l: Dictionary in layers(look):
		r = maxf(r, reach(l) * value(l, "wide"))
	return maxf(r, 0.5 + 0.9 * value(look, "glow")) * (1.0 + 0.6 * value(look, "pulse")) + 0.5 * value(look, "halo") + value(look, "wiggle") + absf(value(look, "offset")) + 0.6 * value(look, "shadow") \
		+ value(look, "feather") + 0.4 * value(look, "blob") + (value(look, "drip_len") if value(look, "drip") > 0.0 else 0.0)


## start: how far into the pattern the stroke begins (pieces of an erased stroke go on in place).
## inks: [color, second color, whether color bands are hues, whether the page is dark], for rich brushes.
func setup(look: Dictionary, full_width: float, seed_no: int, start := 0.0, dash := Vector2.ZERO, inks := [], is_layer := false) -> void:
	_prepare()
	rich = not inks.is_empty() and (is_layer or is_rich(look))
	if is_layer:
		_wide = value(look, "wide")
		full_width *= _wide
	for k: String in PARAMS:
		_v[k] = float(look.get(k, PARAMS[k][4]))
	_edge = _v["edge"]
	_edge_len = _v["edge_len"]
	_pulse = _v["pulse"]
	_pulse_len = _v["pulse_len"]
	_wiggle = _v["wiggle"]
	_wiggle_len = _v["wiggle_len"]
	_halo = _v["halo"]
	_core = _v["core"]
	_shadow = _v["shadow"]
	_mix = _v["mix"]
	_press = _v["press"]
	_fray = _v["fray"]
	_offset = _v["offset"]
	_paper = _v["paper"]
	_body = int(_v["body"])
	_nib = _v["nib"] > 0.5 and _body in [Body.LINE, Body.WASH]
	_steer = int(_v["steer"])
	if look.has("art"):
		_my = _unpack_art(look["art"])
	_full = maxf(full_width, 0.01)
	_seed = seed_no & 1023
	_dash_on = dash.x
	_dash_off = dash.y
	_u = start
	_soft = _v["soft"]
	if _body == Body.STAMPS and _v["snap"] > 0.5:
		_grid = maxf(0.1, _v["gap"]) * _full
	_pieces = _body in [Body.STAMPS, Body.TIP]
	if look.has("near"):
		_near = unpack_near(look["near"])
	# Tips set down so close that they are meant as one line get joined, or their corners would show.
	_joins = _body == Body.STAMPS and _grid <= 0.0 and int(_v["shape"]) in [0, 1, 2, 3, 18] and _v["scatter"] + _v["sides"] + _v["turn_rand"] + _v["size_rand"] + _v["shape_b"] + _v["soft"] + _v["wet"] + _paper + _mix + _v["model"] + _v["hue_rand"] + _v["sat_rand"] + _v["val_rand"] <= 0.0 \
		and _v["amount"] < 2.0 and _v["density"] >= 1.0 and _v["spin"] <= 10.0 and _v["opacity"] >= 0.99 and _v["gap"] <= 0.35
	var every: float = _every()
	if every > 0.0:
		_step_no = ceili(start / every - 0.0001)
		_next = _step_no * every
		if _body == Body.PATTERN and start > 0.0:
			_step_no -= 1
			_next -= every
	var strips := 1
	match _body:
		Body.BRISTLES:
			strips = int(_v["count"])
		Body.OUTLINE:
			strips = 2
		Body.LINE:
			if _paper > 0.0 and not rich:
				strips = PAPER_ROWS
	if _v["drip"] > 0.0:
		_drip_at = start + _drip_gap(0)
	if _v["blob"] > 0.0:
		_blot_at = start + 14.0 + 26.0 * _r(611)
	for own: String in ["grit_own", "print_own"]:
		if look.has(own):
			var no := Own.number("paper" if own == "grit_own" else "tip", look[own])
			if no >= 0:
				_v["grit_kind" if own == "grit_own" else "print"] = float(no)
	_by = look.get("by", {})
	if _by.values().any(func(l: Array) -> bool: return l.any(func(e: Array) -> bool: return e.size() > 3 and e[3][0] is Array)):
		_by = _by.duplicate(true)
		for l: Array in _by.values():
			for e: Array in l:
				if e.size() > 3 and e[3][0] is Array:
					e[3] = Curves.table(e[3])
	if not _by.is_empty():
		_v["full"] = snappedf(_full * 0.5, 0.05)
		_base = _v.duplicate()
	_edges.resize((strips + 3) * 2)
	_on.resize(strips + 3)
	if rich:
		_edge_c.resize(strips + 3)
		_c1 = inks[0]
		_c2 = inks[1]
		_hued = inks[2]
		_dark = inks[3]
		_lift = has_own_colors(look)
		if is_layer and look.has("ink"):
			_c1 = _c2 if look["ink"] == "2" else Color.html(look["ink"])
			_hued = false
		_ramp = ramp(_c1, _c2, look.get("grad", []), _body in [Body.WASH, Body.BRISTLES] and _v["tooth"] + _v["glaze"] + _v["streak"] + _v["relief"] + _v["sheen"] + _twin_of(look) > 0.0)
		_jit = Vector3(_v["hue_rand"], _v["sat_rand"], _v["val_rand"])
		_each = Vector3(_v["hue_each"] * (_r(501) * 2.0 - 1.0), _v["sat_each"] * (_r(502) * 2.0 - 1.0), _v["val_each"] * (_r(503) * 2.0 - 1.0))
		_soft = _v["soft"]
		_wet = _v["wet"]
		_glow = _v["glow"]
		_across = _v["across"]
		_side = _v["side"]
		_twin = _v["twin"]
		_relief = _v["relief"]
		_pick = _v["pick"]
		_got = Color(_c1, 1.0 if _v["paint"] > 0.0 else 0.35)
		grit = PaperGrain.pack(int(_v["grit_kind"]), _v["tooth"], _v["settle"], _v["grit_size"])
		if _paints(look):
			_start_paint(look, seed_no)
		if paint == null and _body == Body.LINE and (_soft > 0.0 or _wet > 0.0 or _across > 0.0 or _paper > 0.0 or _side > 0.0 or _twin > 0.0 or _relief > 0.0 or _by.has("soft") or _by.has("wet") or _by.has("across") or _by.has("paper") or _by.has("side") or _by.has("twin") or _by.has("relief")):
			_xs = PackedFloat32Array([-1.0, -0.8, -0.6, -0.4, -0.2, 0.0, 0.2, 0.4, 0.6, 0.8, 1.0]) if _paper > 0.0 else PackedFloat32Array([-1.0, -0.92, -0.74, -0.45, 0.0, 0.45, 0.74, 0.92, 1.0])
	_measure()
	if not is_layer:
		var above := 0
		var below := 0
		for l: Dictionary in layers(look):
			var b: RefCounted = get_script().new()
			b.setup(l, full_width, seed_no + 101 * (subs.size() + 1), start / value(l, "wide"), dash, inks, true)
			if l.has("under"):
				below -= 1
				subs.append([below * 10000, b])
			else:
				above += 1
				subs.append([above * 10000, b])


const PAPER_ROWS := 7                     # a line on rough paper is made of this many


func _measure() -> void:
	var fine: float = [0.16, 0.42, 0.22, 0.22, 0.16, 0.16, 0.5, 0.1, 0.2, 0.2, 0.15, 0.22][_body]
	if _nib:
		fine = 0.08
	var most := INF
	if _edge > 0.0 and not _pieces and _body != Body.PATTERN and paint == null:
		most = maxf(0.12, _edge_len * 0.5)
		fine = minf(fine, most * 0.7)
	if paint != null:
		# A field rounds every bend by itself, a band has to follow it.
		fine = 0.2 if paint.field else clampf(1.1 / _full, 0.06, 0.4)
		if not _by.is_empty() or _pick > 0.0 or _jit != Vector3.ZERO:
			most = 0.8
	elif _body == Body.BRANCH:
		most = 1.0
	elif _body == Body.THREADS:
		most = 0.5
	if _v["drip"] > 0.0 or _v["blob"] > 0.0 or _pick > 0.0:
		most = minf(most, 1.0)
	if _wiggle > 0.0:
		most = minf(most, _wiggle_len / 7.0)
	if _pulse > 0.0:
		most = minf(most, _pulse_len / 7.0)
	if (_body == Body.BRISTLES and paint == null) or _dash_on > 0.0 or (_body == Body.LINE and _paper > 0.0):
		most = minf(most, 1.1)
		if _paper > 0.0:
			most = minf(most, maxf(0.24, _v["paper_size"] * 0.8))
			fine = minf(fine, most * 0.6)
	elif _body == Body.RIBBON:
		most = minf(most, _v["twist"] / 14.0)
	elif _body == Body.HATCHING:
		most = minf(most, _v["hatch_gap"] * 0.45)
		fine = minf(fine, most * 0.5)
	elif _body == Body.SKETCH:
		most = minf(most, 1.5)
	elif _body == Body.PATTERN:
		most = minf(most, _every() / 5.0)
	if rich and paint == null and _body == Body.LINE and _xs.size() > 2 and _paper <= 0.0 and _edge <= 0.0:
		fine = 0.28
	if rich and _body in [Body.LINE, Body.OUTLINE, Body.RIBBON, Body.SKETCH, Body.BRISTLES] and (_jit != Vector3.ZERO or not _by.is_empty()):
		most = minf(most, 1.0)
	_fine = fine
	_most = most


func copy() -> RefCounted:
	var c: RefCounted = get_script().new()
	c._body = _body
	c._v = _v if _by.is_empty() else _v.duplicate()
	c._full = _full
	c._grid = _grid
	if _grid > 0.0:
		c._seen = _seen.duplicate()
		c._seen_old = _seen_old
	c._seed = _seed
	c._dash_on = _dash_on
	c._dash_off = _dash_off
	c._u = _u
	c._next = _next
	c._step_no = _step_no
	c._pa = _pa
	c._pb = _pb
	c._wa = _wa
	c._wb = _wb
	c._band_b = _band_b
	c._have = _have
	c._dir = _dir
	c._raw = _raw
	c._raw_w = _raw_w
	c._edge = _edge
	c._edge_len = _edge_len
	c._pulse = _pulse
	c._pulse_len = _pulse_len
	c._wiggle = _wiggle
	c._wiggle_len = _wiggle_len
	c._halo = _halo
	c._core = _core
	c._shadow = _shadow
	c._mix = _mix
	c._press = _press
	c._fray = _fray
	c._edges = _edges.duplicate()
	c._on = _on.duplicate()
	c._sec_p = _sec_p.duplicate()
	c._sec_n = _sec_n.duplicate()
	c._sec_u = _sec_u.duplicate()
	c._sec_w = _sec_w.duplicate()
	for k in ["_offset", "_paper", "_by", "_base", "_at", "_at_b", "_fine", "_most", "_my", "rich", "_c1", "_c2", "_dark", "_lift", "_hued", "_ramp", "_wide", "_now", "_each", "_jit", "_soft", "_wet", "_glow", "_across", "_xs", "grit", "_side", "_twin", "_relief", "_pick", "_got", "_got2", "_th_at", "_nib", "_nib_field", "_dab_no", "_dab_at", "_drip_at", "_blot_at", "_page", "_row_moves", "_pieces", "_joins", "_joined", "_near"]:
		c.set(k, get(k))
	if rich:
		c._rows = _rows.duplicate(true)
		c._rows_c = _rows_c.duplicate(true)
		c._row_on = _row_on.duplicate()
		c._edge_c = _edge_c.duplicate()
	if paint != null:
		c.paint = paint.copy()
	if not _th_p.is_empty():
		c._th_p = _th_p.duplicate()
		c._th_v = _th_v.duplicate()
		c._th_l = _th_l.duplicate()
		c._th_r = _th_r.duplicate()
		c._th_h = _th_h.duplicate()
	for e: Array in subs:
		c.subs.append([e[0], e[1].copy()])
	c._past = _past.duplicate()
	return c


# Distance between two shapes or tiles, 0 for the other bodies.
func _every() -> float:
	if _grid > 0.0:
		return _grid / _full * 0.6
	if _body == Body.TIP:
		return maxf(0.04 * _v["amount"], _v["gap"] * _v["size"])
	if _body == Body.STAMPS:
		return maxf((0.07 if not rich or _soft <= 0.0 else 0.16) if _v["amount"] < 2.0 else 0.22, _v["gap"] * _v["size"])
	if _body == Body.PATTERN:
		return maxf(0.1, float(_tiles[int(_v["tile"])][0]) * _v["tile_len"])
	if _body == Body.BRANCH:
		return maxf(0.12, _v["sprout"])
	return 0.0


## bands: one color band per point, or empty.
func feed(pts: PackedVector2Array, ws: PackedFloat32Array, bands: PackedInt32Array, from := 0, sense := {}) -> void:
	for e: Array in subs:
		e[1].feed(pts, ws, bands, from, sense)
	_sense = sense
	var gaps: PackedByteArray = sense.get("gap", PackedByteArray())
	for i in range(from, pts.size()):
		if i > 0 and i < gaps.size() and gaps[i] > 127:
			pen_up()
		var p := pts[i]
		var w := maxf(ws[i] * _wide, 0.02)
		var b := bands[i] if i < bands.size() else 0
		if _have == 0:
			_pb = p
			_wb = w
			_band_b = b
			_have = 1
			_at_b = i
			_raw = p
			_raw_w = w
			continue
		var unit := maxf(w, _full * 0.25)
		var l := p.distance_to(_pb)
		if l < _fine * unit:
			_raw = p
			_raw_w = w
			continue
		var parts := 1 if _most == INF else clampi(ceili(l / (_most * unit)), 1, 4000)
		var p0 := _pb
		var w0 := _wb
		for k in range(1, parts + 1):
			var t := float(k) / parts
			_push(p0.lerp(p, t), lerpf(w0, w, t), b)
			_at_b = i
		_raw = p
		_raw_w = w


## Several strokes that ran together wet are one, with places where the pen was lifted.
func pen_up() -> void:
	if _have == 0:
		return
	if _raw.distance_to(_pb) > maxf(0.03 * _full, 0.001):
		_push(_raw, _raw_w, _band_b)
	if _have == 1:
		_dot()
	else:
		_u += _pa.distance_to(_pb) / _unit(_wa, _wb)
		_section(_pb, _dir, _wb, _u, _band_b, false)
		if not _pieces:
			_cap(_dir, _band_b)
	_have = 0
	_u += 6.0
	if paint != null:
		if paint.field:
			paint.lift()
			paint.runs = paint.flows
			if paint.flows:
				paint.turn += 1
		paint.on = false


## For a stroke that runs into this one while it is wet.
func flow_on(ink: float) -> void:
	pen_up()
	_v = _v.duplicate()
	_v["opacity"] = ink
	if _base.has("opacity"):
		_base = _base.duplicate()
		_base["opacity"] = ink
	_pick = maxf(_pick, 0.001)


## Closes the stroke: the last points and the end cap.
func end() -> void:
	for e: Array in subs:
		e[1].end()
	if _have == 0:
		return
	if _raw.distance_to(_pb) > maxf(0.03 * _full, 0.001):
		_push(_raw, _raw_w, _band_b)
	if _have == 1:
		_dot()
		return
	if _v["blob"] > 0.0:
		_blot(_pb, _wb, _u, _band_b, 2)
	_section(_pb, _dir, _wb, _u + _pa.distance_to(_pb) / _unit(_wa, _wb), _band_b, false)
	if _body == Body.PATTERN:
		while _next < _sec_u[_sec_u.size() - 1]:
			_tile(true, _band_b)
			_next += _every()
			_step_no += 1
	elif not _pieces:
		_cap(_dir, _band_b)


func _unit(wa: float, wb: float) -> float:
	var w := (wa + wb) * 0.5
	if _pieces or _body == Body.PATTERN:
		w = lerpf(_full, w, _press)
	return maxf(w, _full * 0.2)


func _push(p: Vector2, w: float, band: int) -> void:
	if _have == 1:
		_dir = (p - _pb).normalized()
		_have = 2
		_section(_pb, _dir, _wb, _u, _band_b, true)
		if not _pieces and _body != Body.PATTERN:
			_cap(-_dir, _band_b)
		if _v["blob"] > 0.0 and _u < 0.01:
			_blot(_pb, _wb, _u, _band_b, 1)
	else:
		var l := _pa.distance_to(_pb)
		var d := (p - _pb).normalized()
		var turn := _dir.dot(d)
		var mid := (_dir + d).normalized() if turn > -0.98 else d
		if paint != null and turn < 0.0 and not _nib:
			# The end of the way there. The way back begins with a section of its own.
			mid = _dir
		var u := _u + l / _unit(_wa, _wb)
		_section(_pb, mid, _wb, u, _band_b, false)
		_u = u
		if turn < 0.55 and not _pieces and _body != Body.PATTERN and not _nib and _body != Body.THREADS:
			_corner(_pb, _wb, _band_b)
			if turn < 0.0:
				if paint != null:
					paint.cap(_dir, _v["cap"] == 1)
				elif rich and _body == Body.LINE:
					_round_end(0, MAIN, _dir)
				# Start over in the new direction, or the strip would fold.
				_section(_pb, d, _wb, u, _band_b, true)
				if paint != null and not paint.field:
					paint.cap(-d, _v["cap"] == 1)
		_dir = d
	_pa = _pb
	_wa = _wb
	_pb = p
	_wb = w
	_band_b = band


# ---------------------------------------------------------------- Inputs

# Sets every parameter that follows an input for the place that is drawn next.
func _follow(u: float, dir: Vector2, no: int) -> void:
	for k: String in _by:
		var v: float = _base[k]
		for e: Array in _by[k]:
			v = _pushed(k, v, e, _input(e[0], u, dir, no * 31 + k.length() * 7 + k.unicode_at(0)))
		_v[k] = v
		match k:
			"edge": _edge = v
			"pulse": _pulse = v
			"wiggle": _wiggle = v
			"core": _core = v
			"halo": _halo = v
			"shadow": _shadow = v
			"mix": _mix = v
			"fray": _fray = v
			"offset": _offset = v
			"paper": _paper = v
			"soft": _soft = v
			"wet": _wet = v
			"glow": _glow = v
			"across": _across = v
			"side": _side = v
			"twin": _twin = v
			"relief": _relief = v
			"hue_rand": _jit.x = v
			"sat_rand": _jit.y = v
			"val_rand": _jit.z = v
	if _row_moves:
		_page = _book_row(0.08)


# What one input makes of a value. x: the input, 0 to 1.
static func _pushed(k: String, v: float, e: Array, x: float) -> float:
	if e.size() > 3:
		x = _on_curve(e[3], x)
	elif float(e[2]) != 0.0:
		x = pow(x, pow(4.0, -float(e[2])))
	var a := float(e[1])
	if k in SIGNED and e[0] in ["dab", "stroke", "drift"]:
		return v * absf(a) * (x * 2.0 - 1.0)
	if TURNED.has(k):
		return v + float(TURNED[k]) * a * x
	return v * (1.0 - absf(a) + absf(a) * (x if a > 0.0 else 1.0 - x))


## The same for someone outside of a brush. links: as in look["by"]; input: gives an input from 0 to 1.
static func pushed(k: String, v: float, links: Array, input: Callable) -> float:
	for e: Array in links:
		if e.size() > 3 and not e[3] is PackedFloat32Array:
			e = [e[0], e[1], e[2], Curves.table(e[3])]
		v = _pushed(k, v, e, clampf(input.call(e[0]), 0.0, 1.0))
	return v


## Inputs that don't come from the pen but from where it is. way: how far the stroke got, in widths.
static func outer_input(what: String, look: Dictionary, way: float, angle: float, at: Vector2, wide: float, seed_no: int) -> float:
	match what:
		"angle":
			return fposmod(angle / TAU, 1.0)
		"fade":
			return clampf(way / value(look, "fade_len"), 0.0, 1.0)
		"repeat":
			return 0.5 - 0.5 * cos(way * TAU / value(look, "beat_len"))
		"page_x":
			return pingpong(at.x / value(look, "page_len"), 1.0)
		"page_y":
			return pingpong(at.y / value(look, "page_len"), 1.0)
		"width":
			return clampf(wide, 0.0, 1.0)
		"stroke":
			return _hash(seed_no * 7 + 3)
		"dab", "drift":
			var x := way / (1.5 if what == "dab" else value(look, "drift_len"))
			var i := floori(x)
			var f := x - i
			return lerpf(_hash(seed_no * 31 + i), _hash(seed_no * 31 + i + 1), f * f * (3.0 - 2.0 * f))
	return 0.5


static func _hash(n: int) -> float:
	return fposmod(sin(n * 12.9898 + 4.137) * 43758.5453, 1.0)


## The look a stroke gets. Everything the canvas works out itself is taken out, and what can't change on
## the way is set to what the inputs say now.
static func for_stroke(look: Dictionary, input: Callable) -> Dictionary:
	var more: Array = look.get("more", [])
	if not (look.has("by") or look.has("idle") or more.any(func(l: Dictionary) -> bool: return l.has("by") or l.has("idle"))):
		return look
	var out := look.duplicate()
	out.erase("idle")
	if look.has("by"):
		var by: Dictionary = (look["by"] as Dictionary).duplicate()
		for k: String in look["by"]:
			# Without paint, the grain is one for the whole stroke.
			var once: bool = k in AT_START or (k in ["tooth", "settle"] and not is_painted(look))
			if once and not k in OF_PEN:
				var p: Array = PARAMS[k]
				var v := pushed(k, value(look, k), by[k], input)
				v = fposmod(v, 180.0) if k == "hatch_turn" else clampf(v, p[1], p[2])
				out[k] = roundi(v) if p[4] is int else v
			if once or k in OF_PEN or k in OF_MIXING:
				by.erase(k)
		if by.is_empty():
			out.erase("by")
		else:
			out["by"] = by
	var left: Array = []
	for list: Array in (out.get("by", {}) as Dictionary).values():
		left.append_array(list.map(func(e: Array) -> String: return e[0]))
	for what: String in INPUT_LENGTHS:
		var length: String = INPUT_LENGTHS[what]
		if out.has(length) and not left.any(func(w: String) -> bool: return INPUT_LENGTHS.get(w, "") == length):
			out.erase(length)
	if not more.is_empty():
		out["more"] = more.map(func(l: Dictionary) -> Dictionary: return for_stroke(l, input))
	return out


# 0 to 1.
func _input(what: String, u: float, dir: Vector2, no: int) -> float:
	match what:
		"angle":
			return fposmod(dir.angle() / TAU, 1.0)
		"fade":
			return clampf(u / float(_v["fade_len"]), 0.0, 1.0)
		"width":
			return clampf(_w_now / _full, 0.0, 1.0)
		"drift":
			return clampf(0.5 + 0.62 * _wave(u / float(_v["drift_len"]), 90 + no % 7), 0.0, 1.0)
		"page_x":
			return pingpong(_here.x / float(_v["page_len"]), 1.0)
		"page_y":
			return pingpong(_here.y / float(_v["page_len"]), 1.0)
		"repeat":
			return 0.5 - 0.5 * cos(u * TAU / float(_v["beat_len"]))
		"dab":
			return _r(no)
		"stroke":
			return _r(77 + what.length())
	var row: PackedByteArray = _sense.get(what, PackedByteArray())
	return row[mini(_at, row.size() - 1)] / 255.0 if not row.is_empty() else 0.5


static func _on_curve(c: Variant, x: float) -> float:
	var n: int = c.size() - 1
	var i := mini(n - 1, int(x * n))
	return lerpf(c[i], c[i + 1], x * n - i)


# Whether the paper shows through at a place, given along and across the line and on the page.
func _bare(u: float, across: float, cover: float, p := Vector2.ZERO) -> bool:
	return _paper > 0.0 and _grain(u, across, p) < _paper * lerpf(1.0, 0.45, clampf(cover, 0.0, 1.0)) * 0.95


# How high the paper is at a place, 0 to 1.
func _grain(u: float, across: float, p: Vector2) -> float:
	var k: float = 1.0 / float(_v["paper_size"])
	var x := u * k
	var y := across * k
	var fixed: bool = _v["paper_fix"] > 0.5
	if fixed:
		x = p.x * k / _full
		y = p.y * k / _full
	match int(_v["paper_kind"]):
		1:
			return 0.5 + 0.25 * (sin(x * 3.1) * signf(sin(y * 1.55 + 0.2)) + sin(y * 3.1) * signf(sin(x * 1.55 + 1.7)))
		2:
			return 0.5 + 0.5 * sin((x + y) * 2.4)
		3:
			return 0.5 + 0.5 * sin((x + y) * 1.7) * sin((x - y) * 1.7)
		4:
			x *= 0.16
			y *= 1.6
	var row := floori(y)
	var f := y - row
	if fixed:
		# The same for every stroke.
		var keep := _seed
		_seed = 0
		var m := lerpf(_wave(x + (row & 255) * 5.3, 300 + (row & 63)), _wave(x + ((row + 1) & 255) * 5.3, 300 + ((row + 1) & 63)), f) * 0.5 + 0.5
		_seed = keep
		return m
	return lerpf(_wave(x + row * 5.3, 300 + (row & 63)), _wave(x + (row + 1) * 5.3, 300 + ((row + 1) & 63)), f) * 0.5 + 0.5


# ---------------------------------------------------------------- Ink

# The color of one piece. no: its number, or -1 for something that flows on, given by u.
# aside: how far it is from the middle, 0 to 1.
func _shade(no: int, u: float, aside := 0.0, band := 0, extra := 0.0, light := 0.0) -> Color:
	var t: float = _v["tint"] + extra + _across * aside * aside
	var c: Color
	if _hued:
		c = Color.from_hsv(fposmod(_c1.h + band / 56.0, 1.0), maxf(_c1.s, 0.72), clampf(_c1.v, 0.62, 0.92))
		if t > 0.0:
			c = c.lerp(_c2, minf(1.0, t))
	else:
		c = _ramp[clampi(roundi((t + band / 55.0) * 64.0), 0, 64)]
	if _pick > 0.0:
		c = _got
	var h: float = _v["hue"] + _each.x
	var sa: float = _v["sat"] + _each.y
	var v: float = _v["val"] + _each.z
	if _jit != Vector3.ZERO:
		if no >= 0:
			h += _jit.x * (_r(no * 7 + 211) * 2.0 - 1.0)
			sa += _jit.y * (_r(no * 7 + 212) * 2.0 - 1.0)
			v += _jit.z * (_r(no * 7 + 213) * 2.0 - 1.0)
		else:
			h += _jit.x * 1.5 * _wave(u / 5.0, 71)
			sa += _jit.y * 1.5 * _wave(u / 4.0, 72)
			v += _jit.z * 1.5 * _wave(u / 3.0, 73)
	c = _shifted(c, h, sa, v)
	if float(_v["lead"]) > 0.0:
		var top := maxf(c.r, maxf(c.g, c.b))
		if top < 0.3:
			c = c.lerp(Color(0.31, 0.315, 0.33), float(_v["lead"]) * 0.75 * (1.0 - top / 0.3))
	if light != 0.0:
		c = c.lerp(Color.WHITE if light > 0.0 else Color.BLACK, minf(0.85, absf(light)))
	if _dark:
		c = for_dark(c, _lift)
	return Color(c, clampf(_v["opacity"], 0.0, 1.0) * (_got.a if _pick > 0.0 else 1.0))


## Whether a brush, or one of its layers, brings colors that don't come from the pen.
static func has_own_colors(look: Dictionary) -> bool:
	if look.has("ink") and look["ink"] != "2":
		return true
	for stop: Array in look.get("grad", []):
		if str(stop[1]).length() > 1:
			return true
	return false


## A color as it shows on a dark page. Pen colors turn around, dark to light and light to dark. Where
## a brush has colors of its own that would ruin it: gold has to stay gold. There only what is too
## dark to be seen gets lighter.
static func for_dark(c: Color, lift: bool) -> Color:
	if not lift:
		return InkCanvas.dark_adapt_color(c)
	var l := 0.5 * (maxf(c.r, maxf(c.g, c.b)) + minf(c.r, minf(c.g, c.b)))
	return Color(c.lerp(Color.WHITE, 0.38 * (1.0 - l) * (1.0 - l)), c.a)


func _second(k := 1.0) -> Color:
	return Color(for_dark(_c2, _lift) if _dark else _c2, clampf(float(_v["opacity"]) * k, 0.0, 1.0))


# What _put() draws a layer with.
func _layer_ink(layer: int) -> Color:
	match layer:
		CORE, HALO:
			return _second()
		SHADOW:
			var c := _c1.lerp(Color(0.62, 0.62, 0.64) if _c1.get_luminance() < 0.6 else Color(0.36, 0.36, 0.4), 0.72)
			return Color(for_dark(c, _lift) if _dark else c, _now.a)
	return _now


# How much ink there is between the middle of the line (0) and its edge (1).
func _profile(x: float) -> float:
	var a := 1.0
	if _soft > 0.0 and x > 1.0 - _soft:
		var k := (1.0 - x) / _soft
		a = k * k * (3.0 - 2.0 * k)
	if _wet > 0.0:
		a *= lerpf(1.0, lerpf(0.32, 1.0, smoothstep(0.5, 0.94, x)), _wet)
	return a


func _ink_to(k: int, n: int, c: Color) -> void:
	var a := PackedColorArray()
	a.resize(n)
	a.fill(c)
	if cols.has(k):
		var o: PackedColorArray = cols[k]
		o.append_array(a)
	else:
		cols[k] = a


# The next section of a line whose ink differs from its middle to its edges.
func _row(which: int, layer: int, pts: PackedVector2Array, inks: PackedColorArray, on: bool, fresh: bool) -> void:
	if on and not fresh and _row_on[which] == 1:
		var k := layer * LAYER
		var t := _to(layer, 0)
		if not cols.has(k):
			cols[k] = PackedColorArray()
		var c: PackedColorArray = cols[k]
		var was: PackedVector2Array = _rows[which]
		var was_c: PackedColorArray = _rows_c[which]
		for i in pts.size() - 1:
			t.append(was[i]); t.append(pts[i]); t.append(pts[i + 1])
			t.append(was[i]); t.append(pts[i + 1]); t.append(was[i + 1])
			c.append(was_c[i]); c.append(inks[i]); c.append(inks[i + 1])
			c.append(was_c[i]); c.append(inks[i + 1]); c.append(was_c[i + 1])
	_rows[which] = pts
	_rows_c[which] = inks
	_row_on[which] = 1 if on else 0


# Part of a disc whose ink follows the profile. inks: from the middle out.
func _round(layer: int, c: Vector2, from: float, sweep: float, rad: float, at: PackedFloat32Array, inks: PackedColorArray) -> void:
	var segs := maxi(4, ceili(_segs(rad) * absf(sweep) / TAU))
	var k := layer * LAYER
	var t := _to(layer, 0)
	if not cols.has(k):
		cols[k] = PackedColorArray()
	var o: PackedColorArray = cols[k]
	var a := Vector2.from_angle(from)
	for i in segs:
		var b := Vector2.from_angle(from + sweep * (i + 1) / segs)
		for j in at.size() - 1:
			var r0 := at[j] * rad
			var r1 := at[j + 1] * rad
			t.append(c + a * r0); t.append(c + a * r1); t.append(c + b * r1)
			o.append(inks[j]); o.append(inks[j + 1]); o.append(inks[j + 1])
			if j > 0:
				t.append(c + a * r0); t.append(c + b * r1); t.append(c + b * r0)
				o.append(inks[j]); o.append(inks[j + 1]); o.append(inks[j])
		a = b


# The end of a line, made from the columns of its last section. sweep: PI for an end, TAU for a dot.
func _round_end(which: int, layer: int, dir: Vector2) -> void:
	if _row_on[which] == 0 or (which == 0 and _paper > 0.0):
		return
	var pts: PackedVector2Array = _rows[which]
	var inks: PackedColorArray = _rows_c[which]
	var m := pts.size()
	var mid := (pts[0] + pts[m - 1]) * 0.5
	var h := pts[0].distance_to(pts[m - 1]) * 0.5
	if h < 0.001:
		return
	if which == 0 and int(_v["cap"]) == 2:
		var tip := mid + dir * (h * 3.2)
		var k := layer * LAYER
		for i in m - 1:
			var t := _to(layer, 0)
			t.append(pts[i]); t.append(pts[i + 1]); t.append(tip)
			var c: PackedColorArray = cols[k] if cols.has(k) else PackedColorArray()
			c.append(inks[i]); c.append(inks[i + 1]); c.append(inks[m / 2])
			cols[k] = c
		return
	var at := PackedFloat32Array([0.0])
	var ring := PackedColorArray()
	if m < 3:
		at.append(1.0)
		ring = PackedColorArray([inks[0], inks[0]])
	else:
		ring.append(inks[m / 2])
		for i in range(m / 2 + 1, m):
			at.append((pts[i] - mid).length() / h if i < m - 1 else 1.0)
			ring.append(inks[i])
	_round(layer, mid, dir.angle() - PI * 0.5, PI, h, at, ring)


# A line in ink of its own. l and r are its edges.
func _line_row(p: Vector2, n: Vector2, hl: float, hr: float, w: float, u: float, band: int, dash: bool, fresh: bool) -> void:
	var pts := PackedVector2Array()
	var inks := PackedColorArray()
	var base := _shade(-1, u, 0.0, band)
	_now = base
	for x in _xs:
		# From right to left, like the corners of a strip.
		var q := p + n * (x * (hl if x > 0.0 else hr))
		var c := _shade(-1, u, absf(x), band) if _across > 0.0 else base
		var a := _profile(absf(x))
		if _paper > 0.0:
			var line := _paper * lerpf(1.0, 0.45, clampf(w / _full * (0.55 + 0.6 * (1.0 - absf(x))), 0.0, 1.0)) * 0.95
			a *= smoothstep(line - 0.08, line + 0.05, _grain(u, x * 0.5, q))
		c.a *= a
		pts.append(q)
		inks.append(c)
	_row(0, MAIN, pts, inks, dash, fresh)


const LIGHT := Vector2(-0.55, -0.835)
const GLOW_AT := [-1.0, -0.8, -0.6, -0.4, -0.2, 0.0, 0.2, 0.4, 0.6, 0.8, 1.0]


func _glow_row(p: Vector2, n: Vector2, w: float, dash: bool, fresh: bool) -> void:
	var h := w * 0.5 + _glow * _full * 0.75
	var pts := PackedVector2Array()
	var inks := PackedColorArray()
	var c := _second()
	for x: float in GLOW_AT:
		var k := 1.0 - absf(x)
		pts.append(p + n * (x * h))
		inks.append(Color(c, c.a * 0.75 * k * k))
	_row(1, HALO, pts, inks, dash, fresh)


# ---------------------------------------------------------------- Turning the tip

# How the pen was held at this place, as an angle on the page.
func _held(k: String, usual: float) -> float:
	var row: PackedByteArray = _sense.get(k, PackedByteArray())
	return row[mini(_at, row.size() - 1)] / 256.0 * TAU if not row.is_empty() else usual


# Which way the edge of a broad nib lies.
func _edge_now(dir: Vector2) -> Vector2:
	var own := -deg_to_rad(_v["nib_turn"])
	match _steer:
		Steer.LINE: return dir.orthogonal()
		Steer.TILT: own += _held("aim", USUAL_LEAN) - USUAL_LEAN
		Steer.ROLL: own += _held("barrel", 0.0)
	return Vector2.from_angle(own)


# How far shapes are turned besides their own angle.
func _shape_turn(dir: Vector2) -> float:
	match _steer:
		Steer.TILT: return _held("aim", USUAL_LEAN)
		Steer.ROLL: return _held("barrel", 0.0)
	return dir.angle() if _v["follow"] > 0.5 else 0.0


# ---------------------------------------------------------------- Mixing

# The color that was on the brush at this place. The canvas works it out while drawing.
func _look_up_mix() -> void:
	if (_sense.get("mix_r", PackedByteArray()) as PackedByteArray).is_empty():
		return
	_got = _mix_at(MIX_KEYS)
	_got2 = _mix_at(MIX2_KEYS) if _sense.has("mix2_r") else _got


const MIX_KEYS := ["mix_r", "mix_g", "mix_b", "mix_a"]
const MIX2_KEYS := ["mix2_r", "mix2_g", "mix2_b", "mix2_a"]


func _mix_at(keys: Array) -> Color:
	var c := Color.BLACK
	for k in 4:
		var row: PackedByteArray = _sense[keys[k]]
		if not row.is_empty():
			c[k] = row[mini(_at, row.size() - 1)] / 255.0
	return c


## Mixes two paints the way pigments do, so blue and yellow make green. t: how much of b.
static func mix_paint(a: Color, b: Color, t: float) -> Color:
	if t <= 0.0 or a.is_equal_approx(b):
		return a
	return Paint.Pigment.mix(a, b, t)


# ---------------------------------------------------------------- Paint and accidents

func _drip_gap(no: int) -> float:
	return lerpf(9.0, 1.2, _v["drip"]) * (0.4 + 1.2 * _r(no * 3 + 501))


# Paint that runs down the page and ends in a drop.
func _drip(p: Vector2, n: Vector2, w: float, u: float, band: int) -> void:
	var no := floori(_drip_at * 10.0)
	_drip_at += _drip_gap(no)
	var r := _r(no * 7 + 502)
	var l: float = _v["drip_len"] * w * (0.15 + 0.85 * r * r)
	var h := w * (0.035 + 0.04 * _r(no * 7 + 503))
	var a := p + n * ((_r(no * 7 + 504) - 0.5) * 0.75 * w)
	var down := Vector2.from_angle(deg_to_rad(_v["drip_turn"]))
	if paint != null:
		# It gathers under the stroke, runs in small turns around the bumps of the paper, leaves a
		# trail that gets thinner, and stops as a drop.
		var c := _shade(-1, u, 0.0, band)
		h = maxf(h, paint.cell * 0.9 if paint.field else 0.0)
		var side := down.orthogonal()
		var steps := clampi(ceili(l / maxf(h * 5.0, 1.0)), 4, 12)
		var q := a
		var had := h * 1.9
		for k in range(1, steps + 1):
			var t := float(k) / steps
			var to := a + down * (l * t) + side * (_wave(t * steps * 0.55, 830 + (no & 31)) * h * 1.7 * minf(t * 3.0, 1.0))
			var thin := h * (lerpf(1.25, 0.72, t) + 0.16 * _wave(k * 1.3, 860 + (no & 31)))
			paint.line(q, to, had, thin, u, 0.7, c, _page)
			q = to
			had = thin
		var drop := Color(c, minf(c.a * 1.25, 1.0))
		paint.line(q, q + down * h * 1.1, h * 1.15, h * 1.75, u, 0.8, drop, _page)
		paint.spot(q + down * h * 1.3, h * 1.7, u, 0.8, drop, _page)
		return
	var tris := PackedVector2Array()
	var was := 2.6 * h
	var y0 := 0.0
	for k in 6:
		var y: float = [0.02, 0.07, 0.2, 0.6, 0.9, 1.0][k] * l
		var hh: float = [1.8, 1.2, 0.9, 0.75, 0.95, 1.25][k] * h
		tris.append_array(PackedVector2Array([a + (Vector2(-was, y0)).rotated(down.angle() - PI * 0.5), a + (Vector2(was, y0)).rotated(down.angle() - PI * 0.5), a + (Vector2(hh, y)).rotated(down.angle() - PI * 0.5), a + (Vector2(-was, y0)).rotated(down.angle() - PI * 0.5), a + (Vector2(hh, y)).rotated(down.angle() - PI * 0.5), a + (Vector2(-hh, y)).rotated(down.angle() - PI * 0.5)]))
		was = hh
		y0 = y
	tris.append_array(_disc(a + down * l, h * 1.4, 10))
	if rich:
		_now = _shade(-1, u, 0.0, band)
	_put(MAIN, band, tris)


# ---------------------------------------------------------------- Paint

# Whether the shader makes this look.
func _paints(look: Dictionary) -> bool:
	match _body:
		Body.WASH, Body.THREADS, Body.TIP, Body.SKETCH:
			return true
		Body.LINE:
			return _paper <= 0.0
		Body.BRISTLES:
			return _v["lift"] + _v["load"] + _v["relief"] > 0.0 or _v["count"] > 14.0
	return false


## Whether a brush is worked out by the shader, see paint.gd.
static func is_painted(look: Dictionary) -> bool:
	match int(value(look, "body")):
		Body.WASH, Body.THREADS, Body.TIP:
			return true
		Body.LINE:
			return is_rich(look) and value(look, "paper") <= 0.0
		Body.SKETCH:
			return is_rich(look)
		Body.BRISTLES:
			return is_rich(look) and (value(look, "lift") + value(look, "load") + value(look, "relief") > 0.0 or value(look, "count") > 14.0)
	return false


static func _twin_of(look: Dictionary) -> float:
	return value(look, "twin")


func _start_paint(look: Dictionary, seed_no: int) -> void:
	paint = Paint.Painter.new()
	paint.number = (seed_no & 1023)
	if _body == Body.LINE:
		_v["rough"] = maxf(_v["rough"], _edge * 0.7)
		_edge = 0.0
		if _v["tooth"] > 0.0 and not look.has("build"):
			_v["build"] = 1.0
	elif _body == Body.BRISTLES:
		_v["streak"] = maxf(_v["streak"], 0.35 + _v["val_rand"])
		_v["hairs"] = _v["count"]
		_v["parch"] = _v["dry"]
		_jit = Vector3.ZERO
		if not look.has("build"):
			_v["build"] = 1.0
	if _v["glaze"] > 0.5:
		# Wax and lead soon fill the paper, dye and water sink in and get a bit deeper with every layer.
		_v["glaze"] = 1.0 + 0.9 * maxf(_v["deepen"], 0.3 if _v["felt"] + _v["wet"] + _v["stay"] > 0.0 else 0.0)
		# More or less water than usual changes several things at once.
		var more := maxf(_v["water"] * 2.0 - 1.0, 0.0)
		var less := maxf(1.0 - _v["water"] * 2.0, 0.0)
		if more > 0.0:
			_v["bleed"] = minf(_v["bleed"] + 0.4 * more, 1.0)
			_v["soft"] = minf(_v["soft"] + 0.12 * more, 1.0)
			_v["cloud"] = minf(_v["cloud"] + 0.35 * more, 1.0)
			_v["bloom"] = minf(_v["bloom"] + 0.3 * more * more, 1.0)
			_v["wet"] = minf(_v["wet"] + 0.2 * more, 1.0)
			_v["opacity"] *= 1.0 - 0.38 * more
		if less > 0.0:
			_v["parch"] = minf(_v["parch"] + 0.6 * less, 1.0)
			_v["rough"] = minf(_v["rough"] + 0.4 * less, 1.5)
			_v["bleed"] *= 1.0 - less
			_v["wet"] *= 1.0 - 0.8 * less
			_v["bloom"] *= 1.0 - less
			_v["opacity"] = minf(_v["opacity"] * (1.0 + 0.25 * less), 1.0)
		_v["flows"] = clampf(_v["wet"] * 1.6, 0.0, 1.0)
		if _v["stay"] > 0.0:
			_v["build"] = 0.0
			_v["flows"] = 1.0
			paint.flows = true
	paint.build = _v["build"]
	var marks: bool = _v["streak"] + _v["parch"] + _v["load"] + _v["lift"] > 0.0
	# What gets darker anyway can do without a grid as long as it is thin.
	if _body in [Body.THREADS, Body.SKETCH]:
		paint.build = 1.0
		_v["build"] = 1.0
	paint.field = not (_body in [Body.THREADS, Body.TIP, Body.SKETCH]) and _v["craft"] < 0.5 and (_across > 0.0 or paint.build <= 0.0 or _side > 0.0 or (_full >= 6.95 and (not marks or _v["tooth"] > 0.5) and _v["opacity"] < 0.97))
	if _nib:
		# Clear ink from a broad edge has to be one even area too.
		paint.field = not marks and _full >= 4.95 and (_v["glaze"] > 0.5 or (_v["opacity"] < 0.97 and _full >= 11.95))
	paint.cell = _full / 6.0 if _full >= 5.95 else maxf(_full / 4.0, 0.7)
	if paint.flows and _full >= 12.0:
		paint.cell = _full / 8.0 / maxf(_v["finer"], 1.0)
	paint.wave = _full / 8.0
	paint.margin = clampf(0.12 + 0.75 * _v["rough"] + 0.6 * _v["bleed"] + 0.45 * _v["feather"] + 0.14 * _v["relief"] + 1.1 * _v["seep"], 0.12, 1.4)
	paint.nib = _nib and not paint.field
	if _nib and paint.field:
		_nib_field = true
		paint.edge = _edge_now(Vector2.RIGHT)
		paint.cell = clampf(_full * _v["nib_thin"] / 1.7, _full / 13.0, _full / 6.0)
		paint.thick = maxf(_full * 0.5 * _v["nib_thin"], paint.cell * 0.85)
	if _v["thin"] > 0.0:
		# Runny paint can't stand up.
		_v["relief"] *= 1.0 - 0.6 * _v["thin"]
		_v["lip"] *= 1.0 - 0.5 * _v["thin"]
	if _v["marble"] > 0.0:
		_v["relief"] = maxf(_v["relief"], 0.02)
	_v["inky"] = 1.0 if _v["rail"] + _v["seep"] + _v["foil"] + _v["glitter"] + _v["skip"] + _v["craft"] + _v["sheen"] + _v["pool"] + _v["felt"] + _v["thin"] + _v.get("flows", 0.0) + _v["split"] + _v["hair_tint"] + _v["smear"] > 0.0 or _body == Body.TIP else 0.0
	_v["tipped"] = _v["print"] + 1.0 if _body == Body.TIP else 0.0
	_v["margin"] = 1.0 if paint.field else 1.0 + paint.margin
	_v["spare"] = 0.0 if _twin > 0.0 or _pick > 0.0 else 1.0
	for k: String in look.get("by", {}):
		_row_moves = _row_moves or k in Paint.KEYS
	if _row_moves:
		_v["full"] = snappedf(_full * 0.5, 0.05)
		_base = _v.duplicate()
	_v["full"] = snappedf(_full * 0.5, 0.05)
	_page = _book_row(0.001)


# step: how finely values are told apart, so a brush that follows the pen gets by with few rows.
func _book_row(step: float) -> int:
	var a := PackedFloat32Array()
	for k: String in Paint.KEYS:
		var x: float = _v.get(k, 0.0)
		a.append(snappedf(x, step) if k in DRIVEN else x)
	return Paint.row(a)


# How hard the pen presses, or how wide the line is if that was not written down.
func _push_at(w: float) -> float:
	return _input("pressure", 0.0, Vector2.RIGHT, 0) if _sense.has("pressure") else clampf(w / _full, 0.0, 1.0)


func _paint_on(p: Vector2, n: Vector2, dir: Vector2, w: float, u: float, band: int, dash: bool, fresh: bool) -> void:
	var c := _shade(-1, u, 0.0, band)
	var c2 := _shade(-1, u, 0.0, band, _twin if _twin > 0.0 else 1.0) if _twin > 0.0 or _v["marble"] + _v["sheen"] > 0.0 or _v["craft"] > 5.5 else c
	if _v["pool"] > 0.0:
		# Where the pen lingers, more ink gets onto the paper.
		var quick := _input("speed", u, dir, 0)
		var wet := lerpf(1.0, 0.34 + 0.66 * pow(1.0 - quick, 1.8), _v["pool"])
		c.a *= wet
		c2.a *= wet
	if _pick > 0.0 and _got2 != _got:
		var one := _got
		_got = _got2
		c2 = _shade(-1, u, 0.0, band)
		_got = one
	_now = c
	if paint.field:
		if _across > 0.0:
			paint.rim_ink = _shade(-1, u, 1.0, band)
			paint.rim = 1.0
		# Lines thinner than the grid get paler instead of falling through it.
		var least := paint.cell * 1.7
		if w < least:
			c.a *= w / least
			c2.a *= w / least
			w = least
	if fresh:
		paint.on = false
	if _v["dab"] > 0.0 and not paint.field:
		# Lifts and sets down again, every time a little different.
		var no := floori(u / _v["dab"])
		var long := (0.72 + 0.24 * _r(no * 11 + 811)) * float(_v["dab"])
		var down := dash and u - no * float(_v["dab"]) < long
		if no != _dab_no or not down:
			if paint.on:
				paint.cap(_dir, false, true)
			paint.on = false
		if not down:
			return
		var turned := (_r(no * 11 + 812) - 0.5) * 0.7
		var near := p + n * ((_r(no * 11 + 813) - 0.5) * w)
		w *= 0.75 + 0.4 * _r(no * 11 + 814)
		c = _shade(no, u, 0.0, band)
		c2 = _shade(no, u, 0.0, band, _twin if _twin > 0.0 else 1.0) if _twin > 0.0 or _v["marble"] > 0.0 else c
		var starts := not paint.on
		if no != _dab_no:
			_dab_no = no
			_dab_at = near
			paint.number = (_seed + no * 37) & 1023
		p = _dab_at + (near - _dab_at).rotated(turned)
		n = n.rotated(turned)
		paint.to(p, n, w * 0.5, u * _full, _push_at(w), c, c2, _page, true)
		if starts:
			paint.cap(-Vector2(n.y, -n.x), false)
		return
	if _side > 0.0:
		# The pen lies to the lower right unless it says otherwise. The other side has the firm edge.
		var lies := _input("lean", 0.0, Vector2.RIGHT, 0) if _sense.has("lean") else 0.0
		paint.lean = Vector2.from_angle(lies * TAU) if lies > 0.0 else Vector2(0.64, 0.77)
	paint.to(p, n, w * 0.5, u * _full, _push_at(w), c, c2, _page, dash)


# Where ink had time to gather.
func _blot(p: Vector2, w: float, u: float, band: int, no: int) -> void:
	if _nib:
		return
	var r: float = w * 0.5 * (1.0 + _v["blob"] * (0.25 + 0.55 * _r(no * 5 + 601)))
	if paint != null:
		paint.spot(p, r, u, 0.9, _shade(-1, u, 0.0, band), _page)
		return
	var rim := PackedVector2Array()
	for i in 17:
		rim.append(p + Vector2.from_angle(TAU * i / 16.0) * r * (1.0 + 0.16 * _wave((i % 16) * 0.75, 180 + (no & 7))))
	if rich:
		_now = _shade(-1, u, 0.0, band)
	_put(MAIN, band, _fan(p, rim, 1.0))


# ---------------------------------------------------------------- Threads

# Every thread hangs on a spring of its own that the pen drags along.
func _swing(p: Vector2, w: float, u: float, band: int, dash: bool, fresh: bool) -> void:
	if fresh or _th_p.is_empty():
		var n := int(_v["threads"])
		_th_p.resize(n)
		_th_v.resize(n)
		_th_l.resize(n)
		_th_r.resize(n)
		_th_h.resize(n)
		for i in n:
			_th_p[i] = p + _th_place(i, w, u)
			_th_v[i] = Vector2.ZERO
			_th_l[i] = _th_p[i]
			_th_r[i] = Vector2.ZERO
		_th_at = p
		return
	var l := _th_at.distance_to(p)
	var steps := clampi(ceili(l / (_full * 0.2)), 1, 40)
	var from := _th_at
	for k in range(1, steps + 1):
		_swing_step(from.lerp(p, float(k) / steps), w, u, band, 1.0, dash)
	_th_at = p


func _th_place(i: int, w: float, u: float) -> Vector2:
	var far := sqrt(_r(i * 3 + 851)) * 0.5 * float(_v["spread"]) * w
	return Vector2.from_angle(TAU * _r(i * 3 + 852) + float(_v["whirl"]) * u * (1.8 + 2.0 * _r(i * 3 + 853))) * far


func _swing_step(at: Vector2, w: float, u: float, band: int, fades: float, on: bool) -> void:
	var pull: float = _v["pull"] * 0.6
	var keep: float = _v["swing"]
	# Stronger springs hold them back less far, so both stay near the pen whatever they are.
	var flow: float = _v["flow"] * _full * 0.8
	var fall: float = _v["fall"] * _full * 1.1
	var wild: float = _v["chaos"]
	var thin: float = _v["line"] * _full * 0.5
	for i in _th_p.size():
		var q := _th_p[i]
		var k := pull * (1.0 - 0.75 * wild * _r(i * 3 + 854))
		var go := _th_v[i] * keep + (at + _th_place(i, w, u) - q) * k
		if flow > 0.0:
			# Slow currents that stay in their place on the page.
			var a := sin(q.x * 0.011 + 1.7 * sin(q.y * 0.0083)) + sin(q.y * 0.0137 + 1.3 * sin(q.x * 0.0071 + 2.0))
			go += Vector2.from_angle(a * 2.6 + 0.5 * wild * (_r(i * 3 + 855) - 0.5)) * (flow * k)
		go.y += fall * k * (0.4 + 1.6 * _r(i * 3 + 856))
		_th_v[i] = go
		var z := q + go
		_th_p[i] = z
		var far := go.length()
		if far < 0.0001:
			continue
		# Quick threads get thin, as if they were stretched.
		var h := maxf(0.03, thin * (0.4 + 0.9 * _r(i * 3 + 857)) * fades / (1.0 + 0.6 * far / _full))
		var side := Vector2(-go.y, go.x) / far
		if on and _th_r[i] != Vector2.ZERO:
			var c := _shade(i, u, 0.0, band, _mix * _r(i * 3 + 858))
			paint.strand(_th_l[i], _th_r[i], _th_h[i], z, side, h, u * _full, u * _full + far, _push_at(w), Color(c, c.a * (0.35 + 0.65 * fades)), _page)
		_th_l[i] = z
		_th_r[i] = side
		_th_h[i] = h


# ---------------------------------------------------------------- Branches

# One twig with everything that grows on it.
func _sprout(p: Vector2, dir: Vector2, w: float, band: int) -> void:
	_w_now = w
	var no := _step_no
	w = lerpf(_full, w, _press)
	var side := 1.0 if no % 2 == 0 else -1.0
	var ang: float = deg_to_rad(_v["grow_turn"])
	if _v["follow"] > 0.5:
		ang = dir.angle() - side * ang
	else:
		# Grows on the page: up, and to both sides of it.
		ang = -PI * 0.5 + side * ang * _r(no * 9 + 703)
	var wild: float = _v["chaos"]
	ang += wild * 1.1 * (_r(no * 9 + 701) - 0.5)
	_twig(p, ang, _v["grow"] * w * (1.0 - 0.7 * wild * _r(no * 9 + 702)), _v["line"] * w * 0.7, int(_v["fork"]), no * 29, side, w, band)
	_step_no += 1
	_next += _every()


func _twig(p: Vector2, ang: float, l: float, thick: float, forks: int, no: int, side: float, w: float, band: int) -> void:
	var wild: float = _v["chaos"]
	var steps := 6 if forks > 0 or absf(_v["curl"]) > 0.3 else 4
	var tris := PackedVector2Array()
	var q := p
	var was := Vector2.from_angle(ang).orthogonal() * (thick * 0.5)
	for i in steps:
		ang -= side * _v["curl"] * 2.4 / steps
		ang += wild * 1.5 * (_r(no * 5 + i * 3 + 711) - 0.5)
		var d := Vector2.from_angle(ang)
		var z := q + d * (l / steps)
		var t := d.orthogonal() * (thick * 0.5 * (1.0 - 0.75 * (i + 1.0) / steps))
		tris.append_array(PackedVector2Array([q - was, q + was, z + t, q - was, z + t, z - t]))
		q = z
		was = t
		if forks > 0 and i in [1, 3] and i < steps - 1:
			var s := side if i == 1 else -side
			_twig(q, ang - s * (0.55 + 0.5 * wild * _r(no * 5 + i + 721)), l * (0.62 - 0.08 * i) * (1.0 - 0.4 * wild * _r(no * 5 + i + 731)), thick * 0.62, forks - 1, no * 3 + i + 1, s, w, band)
	var deep: float = 1.0 - forks / maxf(1.0, _v["fork"])
	if rich:
		_now = _shade(no & 4095, _next, 0.0, band, _mix * deep * 0.6)
	_put(MAIN, clampi(band + roundi(_mix * deep * 0.6 * 55.0), 0, 55) if _mix > 0.0 else band, tris)
	if _v["tip"] > 0.0:
		var kind := int(_v["shape"])
		var art := _my if kind == 20 else _shapes[kind]
		var s: float = _v["tip"] * w * (0.7 + 0.5 * _r(no * 5 + 741))
		var x := Vector2.from_angle(ang) * s
		if rich:
			_now = _shade((no + 1) & 4095, _next, 0.0, band, _mix * (0.6 + 0.4 * _r(no * 5 + 742)))
		if rich and _v["model"] > 0.0:
			_modeled(Transform2D(x, -x.orthogonal(), q + x * 0.35), art, kind, (no + 1) & 4095, _next, band, _mix * (0.6 + 0.4 * _r(no * 5 + 742)))
			return
		_put(MAIN, clampi(roundi(_mix * (0.6 + 0.4 * floorf(_r(no * 5 + 742) * 4.0) / 4.0) * 55.0), 0, 55) if _mix > 0.0 else band, Transform2D(x, -x.orthogonal(), q + x * 0.35) * art)


# ---------------------------------------------------------------- Randomness

static func _prepare() -> void:
	if not _tiles.is_empty():
		return
	_lock.lock()
	if _tiles.is_empty():
		var g := RandomNumberGenerator.new()
		g.seed = 20261226
		_rnd.resize(1024)
		for i in 1024:
			_rnd[i] = g.randf()
		_make_shapes()
		_make_tiny()
		_make_tiles()
	_lock.unlock()


# 0 to 1, always the same for the same number.
func _r(i: int) -> float:
	return _rnd[(i * 167 + _seed) & 1023]


# Smooth, -1 to 1.
func _wave(x: float, row: int) -> float:
	var i := floori(x)
	var f := x - i
	f = f * f * (3.0 - 2.0 * f)
	var k := row * 211 + _seed
	return lerpf(_rnd[(i * 7 + k) & 1023], _rnd[(i * 7 + 7 + k) & 1023], f) * 2.0 - 1.0


# ---------------------------------------------------------------- Drawing

func _to(layer: int, band: int) -> PackedVector2Array:
	var k := layer * LAYER + band
	if not out.has(k):
		out[k] = PackedVector2Array()
	return out[k]


func _put(layer: int, band: int, tris: PackedVector2Array) -> void:
	if _shadow > 0.0 and layer == MAIN:
		var by := Vector2(0.28, 0.34) * (_shadow * _full)
		var s := _to(SHADOW, 0)
		for p in tris:
			s.append(p + by)
		if rich:
			_ink_to(SHADOW * LAYER, tris.size(), _layer_ink(SHADOW))
	if rich:
		_to(layer, 0).append_array(tris)
		_ink_to(layer * LAYER, tris.size(), _layer_ink(layer))
	else:
		_to(layer, band).append_array(tris)


func _mixed(no: int, band: int) -> int:
	if _mix <= 0.0:
		return band
	# A few steps are enough and keep the number of colors low.
	return roundi(floorf(_r(no * 13 + 5) * 5.0) / 4.0 * _mix * 55.0)


# One strip of the stroke, from its last section to this one.
func _strip(no: int, l: Vector2, r: Vector2, on: bool, layer: int, band: int, fresh: bool) -> void:
	var i := no * 2
	if rich:
		var c := _layer_ink(layer)
		if on and not fresh and _on[no] == 1:
			var a := _edges[i]
			var b := _edges[i + 1]
			var ca := _edge_c[no]
			for lay: int in ([SHADOW, layer] if _shadow > 0.0 and layer == MAIN else [layer]):
				var by := Vector2(0.28, 0.34) * (_shadow * _full) if lay == SHADOW else Vector2.ZERO
				var t := _to(lay, 0)
				t.append(a + by); t.append(l + by); t.append(r + by)
				t.append(a + by); t.append(r + by); t.append(b + by)
				var k := lay * LAYER
				if not cols.has(k):
					cols[k] = PackedColorArray()
				var o: PackedColorArray = cols[k]
				var c0 := ca if lay == layer else _layer_ink(SHADOW)
				var c1 := c if lay == layer else c0
				o.append(c0); o.append(c1); o.append(c1)
				o.append(c0); o.append(c1); o.append(c0)
		_edge_c[no] = c
		_edges[i] = l
		_edges[i + 1] = r
		_on[no] = 1 if on else 0
		return
	if on and not fresh and _on[no] == 1:
		var a := _edges[i]
		if _shadow > 0.0:
			_put(layer, band, PackedVector2Array([a, l, r, a, r, _edges[i + 1]]))
		else:
			var t := _to(layer, band)
			t.append(a)
			t.append(l)
			t.append(r)
			t.append(a)
			t.append(r)
			t.append(_edges[i + 1])
	_edges[i] = l
	_edges[i + 1] = r
	_on[no] = 1 if on else 0


func _section(p: Vector2, dir: Vector2, w: float, u: float, band: int, fresh: bool) -> void:
	var n := Vector2(-dir.y, dir.x)
	_at = _at_b
	_w_now = w
	_here = p
	if not _by.is_empty() and not _pieces:
		_follow(u, dir, floori(u * 1.5))
	if _pick > 0.0:
		_look_up_mix()
	if _offset != 0.0:
		p += n * (_offset * _full)
	if _wiggle > 0.0:
		p += n * (_wave(u / _wiggle_len, 1) * _wiggle * maxf(w, _full * 0.3))
	if _pulse > 0.0:
		w *= 1.0 + 0.75 * _pulse * _wave(u / _pulse_len, 2)
	if _nib_field:
		paint.turn_edge(_edge_now(dir))
	elif _nib:
		# The edge of the nib sweeps over the page. How wide the line gets depends on where it goes,
		# and it begins and ends with the slant of the nib.
		var edge := _edge_now(dir)
		var over := edge.dot(n)
		var half := w * 0.5 * absf(over) + _full * 0.5 * float(_v["nib_thin"])
		# Going along the edge leaves a hairline without a slant, so no corner sticks out of a curve.
		n += dir * (edge.dot(dir) * signf(over) * w * 0.5 / half * smoothstep(0.0, 0.4, absf(over)))
		w = half * 2.0
	var dash := _dash_on <= 0.0 or fposmod(u, _dash_on + _dash_off) < _dash_on
	var last := _on.size() - 1
	if rich:
		if _glow > 0.0 and _body in [Body.LINE, Body.WASH, Body.BRISTLES, Body.OUTLINE, Body.RIBBON, Body.SKETCH]:
			_glow_row(p, n, w, dash, fresh)
		if _body in [Body.OUTLINE, Body.RIBBON, Body.SKETCH]:
			_now = _shade(-1, u, 0.0, band)
	if not fresh and dash:
		if _drip_at <= u:
			_drip(p, n, w, u, band)
		if _blot_at <= u:
			_blot(p, w * 0.8, u, band, floori(_blot_at))
			_blot_at += 14.0 + 40.0 * _r(floori(_blot_at) + 612)
	if _body == Body.THREADS:
		if paint != null:
			_swing(p, w, u, band, dash, fresh)
		return
	if paint != null and not (_body in [Body.LINE, Body.TIP, Body.SKETCH]):
		if _shadow > 0.0:
			var by := Vector2(0.28, 0.34) * (_shadow * _full)
			_now = _shade(-1, u, 0.0, band)
			_strip(0, p + by + n * w * 0.5, p + by - n * w * 0.5, dash, SHADOW, 0, fresh)
		_paint_on(p, n, dir, w, u, band, dash, fresh)
		return
	match _body:
		Body.WASH:
			# As a highlighter.
			_strip(0, p + n * w * 0.5, p - n * w * 0.5, dash, MAIN, band, fresh)
		Body.BRANCH:
			var h: float = _v["line"] * 0.5 * w
			if rich:
				_now = _shade(-1, u, 0.0, band)
			_strip(0, p + n * h, p - n * h, dash and _v["stem"] > 0.5, MAIN, band, fresh)
			if fresh:
				_sec_p = PackedVector2Array([p])
				return
			while _next <= u + 0.0001:
				var t := clampf((_next - _u) / maxf(0.0001, u - _u), 0.0, 1.0)
				_sprout(_sec_p[0].lerp(p, t), dir, w, band)
			_sec_p[0] = p
		Body.LINE, Body.OUTLINE:
			var hl := w * 0.5
			var hr := hl
			if _edge > 0.0:
				var x: float = u / _edge_len
				hl *= 1.0 - _edge * (0.42 + 0.42 * _wave(x, 3) + 0.16 * _wave(x * 2.7, 4))
				hr *= 1.0 - _edge * (0.42 + 0.42 * _wave(x, 5) + 0.16 * _wave(x * 2.7, 6))
			if _halo > 0.0 and _body == Body.LINE:
				var h: float = _halo * _full * 0.5
				_strip(last, p + n * (hl + h), p - n * (hr + h), dash, HALO, 0, fresh)
			if _body == Body.LINE and rich:
				if _shadow > 0.0:
					var by := Vector2(0.28, 0.34) * (_shadow * _full)
					_now = _shade(-1, u, 0.0, band)
					_strip(0, p + by + n * hl, p + by - n * hr, dash, SHADOW, 0, fresh)
				if paint != null:
					_paint_on(p, n, dir, w, u, band, dash, fresh)
				else:
					_line_row(p, n, hl, hr, w, u, band, dash, fresh)
			elif _body == Body.LINE and _paper > 0.0:
				# Rows next to each other, each of them with gaps where the paper shows.
				for k in PAPER_ROWS:
					var a0 := lerpf(-hr, hl, float(k) / PAPER_ROWS)
					var a1 := lerpf(-hr, hl, float(k + 1.12) / PAPER_ROWS)
					var middle := 1.0 - absf((k + 0.5) / PAPER_ROWS * 2.0 - 1.0)
					_strip(k, p + n * minf(a1, hl), p + n * a0, dash and not _bare(u, float(k) / PAPER_ROWS, w / _full * (0.55 + 0.6 * middle), p + n * a0), MAIN, band, fresh)
			elif _body == Body.LINE:
				_strip(0, p + n * hl, p - n * hr, dash, MAIN, band, fresh)
			else:
				var t := minf(_v["line"] * _full, w * 0.5)
				_strip(0, p + n * hl, p + n * (hl - t), dash, MAIN, band, fresh)
				_strip(1, p - n * (hr - t), p - n * hr, dash, MAIN, band, fresh)
			if _core > 0.0:
				var c: float = _core
				_strip(last - 1, p + n * hl * c, p - n * hr * c, dash, CORE, 0, fresh)
		Body.BRISTLES:
			var cnt := int(_v["count"])
			var dry: float = _v["dry"]
			# Pressing harder brings more of the brush onto the paper.
			dry = clampf(dry * lerpf(1.5, 0.75, clampf(w / _full, 0.0, 1.0)), 0.0, 1.0)
			for k in cnt:
				var at: float = ((k + 0.5) / cnt - 0.5) * _v["spread"]
				at += _fray * 0.2 * _wave(u / 7.0, 20 + k)
				var th: float = 0.5 / cnt * _v["thick"] * (0.65 + 0.8 * _r(900 + k))
				if _edge > 0.0:
					th *= 1.0 - 0.8 * _edge * (0.5 + 0.5 * _wave(u * 1.7, 60 + k))
				var wet := dry <= 0.0 or 0.5 + 0.5 * _wave(u / (2.0 + 5.0 * _r(700 + k)) + k * 9.0, 40 + k) >= dry * (0.55 + 0.6 * _r(800 + k))
				if rich:
					var aside := clampf(at + 0.5, 0.0, 1.0)
					_now = _shade(k, u, clampf(absf(at) * 2.0, 0.0, 1.0), band, _r(k * 13 + 5) * _mix + _twin * aside)
					if _side > 0.0:
						_now.a *= lerpf(1.0, pow(1.0 - aside, 1.4), _side)
				_strip(k, p + n * (at + th) * w, p + n * (at - th) * w, wet and dash and not _bare(u, at, w / _full, p + n * at * w), MAIN, _mixed(k, band), fresh)
		Body.RIBBON:
			var turn := cos(PI * u / float(_v["twist"]))
			var h := w * 0.5 * maxf(0.06, absf(turn))
			if _edge > 0.0:
				h *= 1.0 - _edge * (0.42 + 0.42 * _wave(u / _edge_len, 3))
			var side := 0 if turn >= 0.0 else 1
			# The other side starts where this one ends.
			_strip(0, p + n * h, p - n * h, side == 0 and dash, MAIN, band, fresh)
			if rich:
				_now = _shade(-1, u, 0.0, 0, 1.0)
			_strip(1, p + n * h, p - n * h, side == 1 and dash, MAIN, 55, fresh)
		Body.SKETCH:
			var h: float = _v["line"] * 0.5 * w
			if paint != null:
				if fresh:
					paint.on = false
				var c := _shade(-1, u, 0.0, band)
				paint.to(p, n, h, u * _full, _push_at(w), c, c, _page, dash)
			else:
				_strip(0, p + n * h, p - n * h, dash, MAIN, band, fresh)
			var far: float = _v["web"] * _full
			var hits := 0
			var no := floori(u * 2.0)
			# Lines to earlier places nearby, more often to near ones. The very last ones are skipped.
			for i in range(_past.size() - 5, -1, -1):
				var q := _past[i]
				var d := p.distance_to(q)
				if d < far and _r(no * 53 + i * 17) < float(_v["web_amt"]) * (1.0 - d / far) * 0.45:
					_link(p, q, h, no + i, u, band)
					hits += 1
					if hits > 6:
						break
			hits = 0
			for q in _near:
				var d := p.distance_to(q)
				if d < far:
					# Which ones it takes depends on where they are, not on how many are known.
					var name := (roundi(q.x * 7.0) * 73 + roundi(q.y * 7.0) * 179) & 0xffff
					if _r(no * 59 + name) < float(_v["web_amt"]) * (1.0 - d / far) * 0.5:
						_link(p, q, h, no + name, u, band)
						hits += 1
						if hits > 8:
							break
			_past.append(p)
			if _past.size() > 260:
				_past = _past.slice(60)
		Body.HATCHING:
			for pass_no in int(_v["cross"]) + 1:
				var along := Vector2.from_angle(deg_to_rad(float(_v["hatch_turn"]) + [0.0, 90.0, 45.0][pass_no]))
				var across := Vector2(-along.y, along.x)
				var at: float = p.dot(across) / (float(_v["hatch_gap"]) * _full)
				if not fresh:
					var was := _sec_p[pass_no].dot(across) / (float(_v["hatch_gap"]) * _full)
					for line in range(ceili(minf(at, was) + 0.0001), floori(maxf(at, was)) + 1):
						var f := (line - was) / (at - was) if absf(at - was) > 0.00001 else 0.0
						var c := _sec_p[pass_no].lerp(p, f)
						var h := w * 0.5
						if _edge > 0.0:
							h *= 1.0 - 0.7 * _edge * _r(line * 7 + pass_no * 91)
						var t: Vector2 = across * float(_v["line"]) * w * 0.35
						var e := along * h
						if rich:
							_now = _shade(line & 4095, u, 0.0, band, _r((line & 4095) * 13 + 5) * _mix)
						_put(MAIN, _mixed(line, band), PackedVector2Array([c - e - t, c + e - t, c + e + t, c - e - t, c + e + t, c - e + t]))
			_sec_p = PackedVector2Array([p, p, p])
		Body.STAMPS, Body.TIP:
			if fresh:
				_sec_p = PackedVector2Array([p])
				_sec_w = PackedFloat32Array([w])
				if _next <= u + 0.0001:
					_stamp(p, dir, w, band)
				return
			var a := _sec_p[0]
			var l := u - _u
			while _next <= u + 0.0001 and l > 0.0:
				var t := clampf((_next - _u) / l, 0.0, 1.0)
				_stamp(a.lerp(p, t), dir, lerpf(_sec_w[0], w, t), band)
			_sec_p[0] = p
			_sec_w[0] = w
		Body.PATTERN:
			_sec_p.append(p)
			_sec_n.append(n)
			_sec_u.append(u)
			_sec_w.append(lerpf(_full, w, _press))
			var every := _every()
			var t: Array = _tiles[int(_v["tile"])]
			while u >= _next + every * float(t[4]):
				_tile(false, band)
				_next += every
				_step_no += 1
				var keep := maxi(0, _sec_u.bsearch(_next + every * float(t[3])) - 1)
				if keep > 0:
					_sec_p = _sec_p.slice(keep)
					_sec_n = _sec_n.slice(keep)
					_sec_u = _sec_u.slice(keep)
					_sec_w = _sec_w.slice(keep)


# One connection of a sketch.
func _link(p: Vector2, q: Vector2, h: float, no: int, u: float, band: int) -> void:
	if rich:
		_now = _shade(no, u, 0.0, band, _r(no * 13 + 5) * _mix)
	var m := q - p
	var path: PackedVector2Array
	match int(_v["web_kind"]):
		1:
			path = PackedVector2Array([p + m * 0.28, p + m * 0.72])
		2:
			path = PackedVector2Array([p - m * 0.5, p + m * 0.5])
		3:
			var side := m.orthogonal() * (0.22 + 0.2 * _r(no * 3 + 71)) * (1.0 if _r(no * 3 + 72) > 0.5 else -1.0)
			path = PackedVector2Array([p, p + m * 0.2 + side * 0.64, p + m * 0.5 + side, p + m * 0.8 + side * 0.64, q])
		4:
			path = PackedVector2Array([p - m * 0.4, p + m * 1.4])
		5:
			path = PackedVector2Array([p, Vector2(q.x, p.y) if _r(no * 3 + 73) > 0.5 else Vector2(p.x, q.y), q])
		_:
			path = PackedVector2Array([p, p + m * 0.92])
	if paint != null:
		var c := Color(_now, _now.a * float(_v["web_ink"]))
		for i in path.size() - 1:
			var side := (path[i + 1] - path[i]).orthogonal().normalized()
			paint.strand(path[i], side, h * 0.55, path[i + 1], side, h * 0.55, u, u + 0.1, 0.8, c, _page)
		return
	var tris := PackedVector2Array()
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		var t := (b - a).orthogonal().normalized() * h * 0.55
		tris.append_array(PackedVector2Array([a + t, b + t, b - t, a + t, b - t, a - t]))
	_put(MAIN, _mixed(no, band), tris)


## Places on other lines, small enough to be kept with every stroke.
static func pack_near(list: PackedVector2Array) -> String:
	if list.is_empty():
		return ""
	var at := list[0].round()
	var b := PackedByteArray()
	b.resize(8 + list.size() * 4)
	b.encode_float(0, at.x)
	b.encode_float(4, at.y)
	for i in list.size():
		var d := (list[i] - at) * 4.0
		b.encode_s16(8 + i * 4, clampi(roundi(d.x), -32767, 32767))
		b.encode_s16(10 + i * 4, clampi(roundi(d.y), -32767, 32767))
	return Marshalls.raw_to_base64(b)


static func unpack_near(t: String) -> PackedVector2Array:
	var list := PackedVector2Array()
	var b := Marshalls.base64_to_raw(t)
	if b.size() < 12:
		return list
	var at := Vector2(b.decode_float(0), b.decode_float(4))
	for i in range(8, b.size() - 3, 4):
		list.append(at + Vector2(b.decode_s16(i), b.decode_s16(i + 2)) * 0.25)
	return list


func _disc(c: Vector2, r: float, segs: int) -> PackedVector2Array:
	var t := PackedVector2Array()
	t.resize(segs * 3)
	var last := c + Vector2(r, 0.0)
	for i in segs:
		var q := c + Vector2.from_angle(TAU * (i + 1) / segs) * r
		t[i * 3] = c
		t[i * 3 + 1] = last
		t[i * 3 + 2] = q
		last = q
	return t


func _segs(r: float) -> int:
	return clampi(roundi(8.0 + 3.0 * sqrt(r)), 8, 40)


# Fills the outside of a sharp turn.
func _corner(p: Vector2, w: float, band: int) -> void:
	if _offset != 0.0:
		return
	if rich:
		return
	if _body == Body.LINE and _on[0] == 1 and _paper <= 0.0:
		var r := w * 0.5 * (1.0 - 0.42 * _edge)
		if _halo > 0.0:
			_put(HALO, 0, _disc(p, r + _halo * _full * 0.5, _segs(r)))
		_put(MAIN, band, _disc(p, r, _segs(r)))
		if _core > 0.0:
			_put(CORE, 0, _disc(p, r * _core, _segs(r)))


# dir points away from the stroke.
func _cap(dir: Vector2, band: int) -> void:
	if _body == Body.THREADS:
		if dir == _dir and not _th_p.is_empty():
			# The threads come to rest and get thinner.
			for i in 9:
				_swing_step(_th_at, _wb, _u, band, 1.0 - (i + 1) / 9.0, true)
		return
	if _nib:
		if _nib_field and dir == _dir:
			paint.lift()
		return
	if paint != null:
		if not paint.field:
			paint.cap(dir, _v["cap"] == 1, dir == _dir)
		elif dir == _dir:
			paint.lift()
	if _body == Body.WASH:
		if _row_on[1] == 1 and _glow > 0.0:
			_round_end(1, HALO, dir)
		return
	if _body == Body.BRANCH:
		return
	if rich and _body != Body.OUTLINE:
		if _row_on[1] == 1 and _glow > 0.0:
			_round_end(1, HALO, dir)
		if _body == Body.LINE and int(_v["cap"]) != 1:
			_round_end(0, MAIN, dir)
			if _core > 0.0 and _on[_on.size() - 2] == 1:
				var i := (_on.size() - 2) * 2
				var a := _edges[i]
				var b := _edges[i + 1]
				_put(CORE, 0, _half_disc((a + b) * 0.5, dir, a.distance_to(b) * 0.5))
			if _halo > 0.0 and _on[_on.size() - 1] == 1:
				var i := (_on.size() - 1) * 2
				_put(HALO, 0, _half_disc((_edges[i] + _edges[i + 1]) * 0.5, dir, _edges[i].distance_to(_edges[i + 1]) * 0.5))
		return
	if not (_body == Body.LINE or _body == Body.OUTLINE) or int(_v["cap"]) == 1 or _on[0] == 0 or (_body == Body.LINE and _paper > 0.0):
		return
	var i := 0
	var l := _edges[0]
	var r := _edges[1]
	if _body == Body.OUTLINE:
		r = _edges[3]
	var c := (l + r) * 0.5
	var h := l.distance_to(r) * 0.5
	var pointed := int(_v["cap"]) == 2
	var rim := PackedVector2Array()
	var n := Vector2(-dir.y, dir.x)
	if pointed:
		rim = PackedVector2Array([c + n * h, c + dir * (h * 3.2), c - n * h])
	else:
		var s := maxi(4, _segs(h) / 2)
		for k in s + 1:
			rim.append(c + (n * cos(PI * k / s) + dir * sin(PI * k / s)) * h)
	if _body == Body.OUTLINE:
		var t := minf(_v["line"] * _full, h)
		var inner := maxf(0.0, 1.0 - t / maxf(h, 0.0001))
		var q := PackedVector2Array()
		for k in rim.size() - 1:
			var a := rim[k]
			var b := rim[k + 1]
			var a2 := c + (a - c) * inner
			var b2 := c + (b - c) * inner
			q.append_array(PackedVector2Array([a, b, b2, a, b2, a2]))
		_put(MAIN, band, q)
	else:
		if _halo > 0.0:
			_put(HALO, 0, _fan(c, rim, 1.0 + _halo * _full * 0.5 / maxf(h, 0.0001)))
		_put(MAIN, band, _fan(c, rim, 1.0))
	if _core > 0.0:
		_put(CORE, 0, _fan(c, rim, _core))


func _half_disc(c: Vector2, dir: Vector2, h: float) -> PackedVector2Array:
	var rim := PackedVector2Array()
	var s := maxi(4, _segs(h) / 2)
	var n := Vector2(-dir.y, dir.x)
	for k in s + 1:
		rim.append(c + (n * cos(PI * k / s) + dir * sin(PI * k / s)) * h)
	return _fan(c, rim, 1.0)


func _fan(c: Vector2, rim: PackedVector2Array, k: float) -> PackedVector2Array:
	var t := PackedVector2Array()
	for i in rim.size() - 1:
		t.append(c)
		t.append(c + (rim[i] - c) * k)
		t.append(c + (rim[i + 1] - c) * k)
	return t


# A tap.
func _dot() -> void:
	var r := _wb * 0.5
	if _nib:
		# A tap leaves the shape of the nib.
		var d := _edge_now(Vector2.RIGHT).orthogonal() * maxf(0.3, _full * 0.09)
		_section(_pb - d, d.normalized(), _wb, _u, _band_b, true)
		_section(_pb + d, d.normalized(), _wb, _u + 0.1, _band_b, false)
		if _nib_field:
			paint.lift()
		return
	if rich:
		_w_now = _wb
		_here = _pb
		_at = _at_b
		if not _by.is_empty() and not _pieces:
			_follow(_u, Vector2.RIGHT, 0)
		_now = _shade(0, _u, 0.0, _band_b)
		if _glow > 0.0 and not _pieces and _body != Body.PATTERN:
			var g := PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
			var inks := PackedColorArray()
			var c := _second()
			for x in g:
				inks.append(Color(c, c.a * 0.75 * (1.0 - x) * (1.0 - x)))
			_round(HALO, _pb, 0.0, TAU, r + _glow * _full * 0.75, g, inks)
		if paint != null:
			_at = _at_b
			if _pick > 0.0:
				_look_up_mix()
			if _pieces:
				_stamp(_pb, Vector2.RIGHT, _wb, _band_b)
				return
			paint.spot(_pb, maxf(r, paint.cell * 0.8 if paint.field else 0.0), 0.0, _push_at(_wb), _shade(0, _u, 0.0, _band_b), _page)
			return
		if _body == Body.LINE:
			var at := PackedFloat32Array([0.0, 0.4, 0.66, 0.84, 1.0])
			var inks := PackedColorArray()
			for x in at:
				var c := _shade(0, _u, x, _band_b)
				inks.append(Color(c, c.a * _profile(x)))
			if _halo > 0.0:
				_put(HALO, 0, _disc(_pb, r + _halo * _full * 0.5, _segs(r)))
			_round(MAIN, _pb, 0.0, TAU, r, at, inks)
			if _core > 0.0:
				_put(CORE, 0, _disc(_pb, r * _core, _segs(r)))
			return
	match _body:
		Body.STAMPS:
			_stamp(_pb, Vector2.RIGHT, _wb, _band_b)
		Body.OUTLINE:
			var t := minf(_v["line"] * _full, r)
			var q := PackedVector2Array()
			var s := _segs(r)
			for i in s:
				var a := Vector2.from_angle(TAU * i / s)
				var b := Vector2.from_angle(TAU * (i + 1) / s)
				q.append_array(PackedVector2Array([_pb + a * r, _pb + b * r, _pb + b * (r - t), _pb + a * r, _pb + b * (r - t), _pb + a * (r - t)]))
			_put(MAIN, _band_b, q)
		_:
			if _halo > 0.0:
				_put(HALO, 0, _disc(_pb, r + _halo * _full * 0.5, _segs(r)))
			_put(MAIN, _band_b, _disc(_pb, r, _segs(r)))
			if _core > 0.0:
				_put(CORE, 0, _disc(_pb, r * _core, _segs(r)))


func _stamp(p: Vector2, dir: Vector2, w: float, band: int) -> void:
	if _grid > 0.0:
		_stamp_grid(p, dir, w, band)
		return
	var n := Vector2(-dir.y, dir.x)
	_w_now = w
	_here = p
	if not _by.is_empty():
		_follow(_next, dir, _step_no)
	var sides: float = _v["sides"]
	if sides != 0.0:
		p += n * (sides * w * (0.5 if _step_no % 2 == 0 else -0.5))
	var thin := float(_v["density"])
	w = lerpf(_full, w, _press)
	var no_shape := int(_v["shape"])
	var art := _my if no_shape == 20 else _shapes[no_shape]
	if _body == Body.STAMPS and no_shape < 20 and _v["size"] <= 0.3 and _tiny[no_shape].size() > 0:
		art = _tiny[no_shape]
	var many := int(_v["amount"])
	if _v["amount_rand"] > 0.0:
		many = maxi(1, roundi(many * (1.0 - float(_v["amount_rand"]) * _r(_step_no * 3 + 401))))
	if _v["shape_b"] > 0.0 and _step_no % 2 == 1:
		no_shape = int(_v["shape_b"]) - 1
		art = _my if no_shape == 20 else _shapes[no_shape]
	for k in many:
		var no := _step_no * 8 + k
		if thin < 1.0 and _r(no * 5 + 4) > thin:
			continue
		var s: float = w * _v["size"] * (1.0 - _v["size_rand"] * 0.85 * _r(no * 5))
		var at := p
		if _v["scatter"] > 0.0:
			# Denser near the line than far from it.
			var x := _r(no * 5 + 1) * 2.0 - 1.0
			at += n * (x * (0.45 + 0.55 * absf(x)) * _v["scatter"] * w) + dir * ((_r(no * 5 + 2) - 0.5) * minf(_v["scatter"], 1.0) * w)
		if _paper > 0.0 and _bare(_next, (at - p).dot(n) / _full, w / _full, at):
			continue
		var ang: float = deg_to_rad(float(_v["turn"]) + float(_v["spin"]) * _step_no) + _v["turn_rand"] * (_r(no * 5 + 3) - 0.5) * TAU
		ang += _shape_turn(dir)
		var x := Vector2.from_angle(ang) * s
		var y: Vector2 = x.orthogonal() * -_v["squash"]
		if _v["flip"] > 0.5 and _r(no * 5 + 402) > 0.5:
			y = -y
		if _body == Body.TIP:
			if _v["load"] > 0.0 and _r(no * 5 + 403) < smoothstep(0.35, 1.2, _next / float(_v["load"])):
				continue
			paint.dab(Transform2D(x, y, at), _next * _full, _push_at(w), _shade(no, _next, 0.0, band, _r(no * 13 + 5) * _mix), _page)
			continue
		if _joins:
			_join(Transform2D(x, y, at) * art, no, band)
		if rich:
			_now = _shade(no, _next, 0.0, band, _r(no * 13 + 5) * _mix)
			if _v["model"] > 0.0 and _soft <= 0.0:
				_modeled(Transform2D(x, y, at), art, no_shape, no, _next, band, _r(no * 13 + 5) * _mix)
			else:
				_dab(Transform2D(x, y, at), art, no_shape == 0, s)
		else:
			_put(MAIN, _mixed(no, band), Transform2D(x, y, at) * art)
	_step_no += 1
	if _by.has("gap") or _by.has("size"):
		_next += _every()
	else:
		_next = _step_no * _every()


# Fills what lies between a tip and the one before it.
func _join(tris: PackedVector2Array, no: int, band: int) -> void:
	if not _joined.is_empty():
		var both := _joined.duplicate()
		both.append_array(tris)
		var rim := Geometry2D.convex_hull(both)
		var fill := PackedVector2Array()
		for i in range(1, rim.size() - 2):
			fill.append_array(PackedVector2Array([rim[0], rim[i], rim[i + 1]]))
		if rich:
			_now = _shade(no, _next, 0.0, band)
		_put(MAIN, _mixed(no, band), fill)
	_joined = tris


# Shapes that sit on a grid of the page: the line only decides which of them show.
func _stamp_grid(p: Vector2, dir: Vector2, w: float, band: int) -> void:
	_w_now = w
	_here = p
	if not _by.is_empty():
		_follow(_next, dir, _step_no)
	var r: float = w * (0.5 + _v["scatter"])
	var row := _grid * 0.866
	for j in range(ceili((p.y - r) / row), floori((p.y + r) / row) + 1):
		var y := j * row
		var half := sqrt(maxf(0.0, r * r - (y - p.y) * (y - p.y)))
		var shift := 0.5 if j & 1 else 0.0
		for i in range(ceili((p.x - half) / _grid - shift), floori((p.x + half) / _grid - shift) + 1):
			var key := Vector2i(i, j)
			if _seen.has(key) or _seen_old.has(key):
				continue
			_seen[key] = true
			var no := ((i * 7919 + j * 104729) & 0xffff) * 8
			if _v["density"] < 1.0 and _r(no * 5 + 4) > _v["density"]:
				continue
			var at := Vector2((i + shift) * _grid, y)
			if _paper > 0.0 and _bare(_next, 0.0, w / _full, at):
				continue
			var no_shape := int(_v["shape"])
			if _v["shape_b"] > 0.0 and i & 1:
				no_shape = int(_v["shape_b"]) - 1
			var s: float = lerpf(_full, w, _press) * _v["size"] * (1.0 - _v["size_rand"] * 0.85 * _r(no * 5))
			var art := _my if no_shape == 20 else _shapes[no_shape]
			if no_shape < 20 and s < 5.0 and _tiny[no_shape].size() > 0:
				art = _tiny[no_shape]
			var x := Vector2.from_angle(deg_to_rad(float(_v["turn"])) + _v["turn_rand"] * (_r(no * 5 + 3) - 0.5) * TAU + (_shape_turn(dir) if no_shape > 0 else 0.0)) * s
			var up: Vector2 = x.orthogonal() * -_v["squash"]
			if _v["flip"] > 0.5 and _r(no * 5 + 402) > 0.5:
				up = -up
			if rich:
				_now = _shade(no, _next, 0.0, band, _r(no * 13 + 5) * _mix)
				_dab(Transform2D(x, up, at), art, no_shape == 0, s)
			else:
				_put(MAIN, _mixed(no, band), Transform2D(x, up, at) * art)
	if _seen.size() > 400:
		_seen_old = _seen
		_seen = {}
	_step_no += 1
	_next = _step_no * _every()


# One shape with a bright side toward the light and a dark one, leaves with a fold in the middle.
func _modeled(at: Transform2D, art: PackedVector2Array, kind: int, no: int, u: float, band: int, extra: float) -> void:
	var much: float = _v["model"]
	var dark := _shade(no, u, 0.0, band, extra, -0.5 * much)
	var lit := _shade(no, u, 0.0, band, extra, 0.42 * much)
	var tris: PackedVector2Array = at * art
	var size := maxf(at.x.length(), 0.001)
	var folds := kind in [6, 21, 22, 23, 29, 16]
	if _shadow > 0.0:
		var by := Vector2(0.28, 0.34) * (_shadow * _full)
		var s := _to(SHADOW, 0)
		for p in tris:
			s.append(p + by)
		_ink_to(SHADOW * LAYER, tris.size(), _layer_ink(SHADOW))
	_to(MAIN, 0).append_array(tris)
	var k := MAIN * LAYER
	if not cols.has(k):
		cols[k] = PackedColorArray()
	var o: PackedColorArray = cols[k]
	for i in range(0, tris.size() - 2, 3):
		var half := 0.0
		if folds:
			half = 0.2 if art[i].y + art[i + 1].y + art[i + 2].y < 0.0 else -0.2
		for j in 3:
			var d := (tris[i + j] - at.origin) / size
			o.append(dark.lerp(lit, clampf(0.5 - (d.x * 0.62 + d.y * 0.78) * 0.95 + half, 0.0, 1.0)))


# One shape in rich ink, with soft or wet edges if it has any.
func _dab(at: Transform2D, art: PackedVector2Array, disc: bool, s: float) -> void:
	if _soft <= 0.0 and _wet <= 0.0:
		_put(MAIN, 0, at * art)
		return
	if disc:
		var fine := s > 4.0 or _wet > 0.0
		var unit := _unit_disc(fine, s > 14.0)
		var tris: PackedVector2Array = at * (unit[0] as PackedVector2Array)
		var rings: PackedByteArray = unit[1]
		var ink := PackedColorArray()
		for x: float in (FINE_RINGS if fine else [0.0, 1.0]):
			ink.append(Color(_now, _now.a * _profile(x)))
		_to(MAIN, 0).append_array(tris)
		var k := MAIN * LAYER
		if not cols.has(k):
			cols[k] = PackedColorArray()
		var o: PackedColorArray = cols[k]
		for i in rings:
			o.append(ink[i])
		return
	# Any other shape: smaller copies on top of each other, which add up toward the middle.
	var full := _now
	for i in 4:
		_now = Color(full, full.a * [0.16, 0.34, 0.6, 1.0][i])
		_put(MAIN, 0, at.scaled_local(Vector2.ONE * (1.0 - maxf(_soft, 0.15) * 0.2 * i)) * art)
	_now = full


const FINE_RINGS := [0.0, 0.5, 0.78, 1.0]
static var _discs := {}


# A disc of diameter one in rings: its triangles and the ring each corner is on.
static func _unit_disc(fine: bool, large: bool) -> Array:
	var key := int(fine) + 2 * int(large)
	_lock.lock()
	var got: Array = _discs.get(key, [])
	_lock.unlock()
	if not got.is_empty():
		return got
	var t := PackedVector2Array()
	var o := PackedByteArray()
	var at: Array = FINE_RINGS if fine else [0.0, 1.0]
	var segs := 20 if large else 10
	for i in segs:
		var a := Vector2.from_angle(TAU * i / segs) * 0.5
		var b := Vector2.from_angle(TAU * (i + 1) / segs) * 0.5
		for j in at.size() - 1:
			t.append_array(PackedVector2Array([a * at[j], a * at[j + 1], b * at[j + 1]]))
			o.append_array(PackedByteArray([j, j + 1, j + 1]))
			if j > 0:
				t.append_array(PackedVector2Array([a * at[j], b * at[j + 1], b * at[j]]))
				o.append_array(PackedByteArray([j, j + 1, j]))
	_lock.lock()
	_discs[key] = [t, o]
	_lock.unlock()
	return [t, o]


# Bends the current tile onto the line. open: only up to where the line has come.
func _tile(open: bool, band: int) -> void:
	if _sec_p.size() < 2:
		return
	var t: Array = _tiles[int(_v["tile"])]
	var every := _every()
	var till := _sec_u[_sec_u.size() - 1] if open else INF
	var first := _sec_u[0]
	var hue := _mixed(_step_no, band)
	if rich:
		_now = _shade(_step_no & 4095, _next, 0.0, band, _r((_step_no & 4095) * 13 + 5) * _mix)
	var half: float = _v["line"] * 0.5
	var tris := PackedVector2Array()
	for ln: PackedVector2Array in t[1]:
		var pts := PackedVector2Array()
		var wide := PackedFloat32Array()
		var at := 0
		for i in ln.size():
			var u := _next + ln[i].x * every
			var y := ln[i].y
			if u > till:
				# Cut where the stroke ends.
				if i == 0 or pts.is_empty():
					break
				var ua := _next + ln[i - 1].x * every
				y = lerpf(ln[i - 1].y, y, (till - ua) / maxf(u - ua, 0.0001))
				at = _bend(till, y, at, pts, wide)
				break
			if u < first - 0.001:
				if not pts.is_empty():
					break
				continue
			at = _bend(u, y, at, pts, wide)
		_thread(pts, wide, half, tris)
	for f: PackedVector2Array in t[2]:
		var pts := PackedVector2Array()
		var wide := PackedFloat32Array()
		for q in f:
			var u := _next + q.x * every
			if u > till or u < first - 0.001:
				pts.clear()
				break
			_bend(u, q.y, 0, pts, wide)
		tris.append_array(pts)
	if not tris.is_empty():
		_put(MAIN, hue, tris)


# Adds the place at u along and y across the line. Returns where to go on searching.
func _bend(u: float, y: float, at: int, pts: PackedVector2Array, wide: PackedFloat32Array) -> int:
	var last := _sec_u.size() - 2
	if at > 0 and _sec_u[at] > u:
		at = 0
	while at < last and _sec_u[at + 1] < u:
		at += 1
	var l := _sec_u[at + 1] - _sec_u[at]
	var f := clampf((u - _sec_u[at]) / l, 0.0, 1.0) if l > 0.00001 else 0.0
	var w := lerpf(_sec_w[at], _sec_w[at + 1], f)
	pts.append(_sec_p[at].lerp(_sec_p[at + 1], f) - _sec_n[at].lerp(_sec_n[at + 1], f) * (y * _v["tile_h"] * w))
	wide.append(w)
	return at


# A thin line through pts, with round-looking ends that hide the seams between tiles.
func _thread(pts: PackedVector2Array, wide: PackedFloat32Array, half: float, tris: PackedVector2Array) -> void:
	var m := pts.size()
	if m < 2:
		return
	var pl := Vector2.ZERO
	var pr := Vector2.ZERO
	for i in m:
		var a := pts[maxi(0, i - 1)]
		var b := pts[mini(m - 1, i + 1)]
		var d := (b - a).normalized()
		var h := half * wide[i]
		var n := Vector2(-d.y, d.x)
		if i > 0 and i < m - 1:
			# Corners keep their width.
			var d1 := (pts[i] - a).normalized()
			n /= maxf(0.45, absf(d.dot(d1)))
		var p := pts[i]
		if i == 0:
			p -= d * h * 0.6
		elif i == m - 1:
			p += d * h * 0.6
		var l := p + n * h
		var r := p - n * h
		if i > 0:
			tris.append(pl)
			tris.append(l)
			tris.append(r)
			tris.append(pl)
			tris.append(r)
			tris.append(pr)
		pl = l
		pr = r


# ---------------------------------------------------------------- Art

# Shapes are one unit wide, tiles one unit long and high. x goes along the line, y up.

static func _poly(rim: PackedVector2Array) -> PackedVector2Array:
	var idx := Geometry2D.triangulate_polygon(rim)
	var t := PackedVector2Array()
	for i in idx:
		t.append(rim[i])
	return t


static func _ngon(n: int, r := 0.5, phase := 0.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		p.append(Vector2.from_angle(phase + TAU * i / n) * r)
	return p


static func _bars(list: Array) -> PackedVector2Array:
	# [from, to, width]
	var t := PackedVector2Array()
	for e: Array in list:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var n := (b - a).normalized().orthogonal() * float(e[2]) * 0.5
		t.append_array(PackedVector2Array([a + n, b + n, b - n, a + n, b - n, a - n]))
	return t


static func _make_shapes() -> void:
	var star := PackedVector2Array()
	for i in 10:
		star.append(Vector2.from_angle(TAU * i / 10.0) * (0.54 if i % 2 == 0 else 0.22))
	var heart := PackedVector2Array()
	for i in 22:
		var a := TAU * i / 22.0
		heart.append(Vector2(-(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)), 16.0 * pow(sin(a), 3.0)) / 32.0)
	# Hearts stand upright next to a line that goes to the right.
	for i in heart.size():
		heart[i] = Vector2(heart[i].y, heart[i].x)
	var leaf := PackedVector2Array()
	for i in 9:
		leaf.append(Vector2(i / 8.0 - 0.5, 0.2 * sin(PI * pow(i / 8.0, 0.8))))
	for i in range(7, 0, -1):
		leaf.append(Vector2(i / 8.0 - 0.5, -0.2 * sin(PI * pow(i / 8.0, 0.8))))
	var drop := PackedVector2Array([Vector2(-0.55, 0.0)])
	for i in 11:
		drop.append(Vector2(0.16, 0.0) + Vector2.from_angle(-2.05 + 4.1 * i / 10.0) * 0.3)
	var ring := PackedVector2Array()
	for i in 16:
		var a := Vector2.from_angle(TAU * i / 16.0)
		var b := Vector2.from_angle(TAU * (i + 1) / 16.0)
		ring.append_array(PackedVector2Array([a * 0.5, b * 0.5, b * 0.34, a * 0.5, b * 0.34, a * 0.34]))
	var moon := PackedVector2Array()
	for i in 13:
		moon.append(Vector2.from_angle(0.9 + (TAU - 1.8) * i / 12.0) * 0.5)
	for i in range(11, 0, -1):
		moon.append(Vector2(0.24, 0.0) + Vector2.from_angle(1.35 + (TAU - 2.7) * i / 12.0) * 0.4)
	var splat := PackedVector2Array()
	for i in 18:
		splat.append(Vector2.from_angle(TAU * i / 18.0) * [0.5, 0.33, 0.38, 0.56, 0.34, 0.31, 0.46, 0.36, 0.3, 0.52, 0.35, 0.4, 0.33, 0.5, 0.3, 0.36, 0.42, 0.33][i])
	var flower := PackedVector2Array()
	for k in 5:
		var c := Vector2.from_angle(TAU * k / 5.0) * 0.28
		var rim := PackedVector2Array()
		for q in _ngon(9, 0.21):
			rim.append(c + q)
		flower.append_array(_poly(rim))
	var flake: Array = []
	for k in 6:
		var a := Vector2.from_angle(TAU * k / 6.0)
		flake.append([Vector2.ZERO, a * 0.52, 0.07])
		for side in [-0.75, 0.75]:
			flake.append([a * 0.28, a * 0.28 + a.rotated(side) * 0.17, 0.06])
	var spark := PackedVector2Array()
	for i in 8:
		spark.append(Vector2.from_angle(TAU * i / 8.0) * (0.58 if i % 2 == 0 else 0.13))
	var h := 0.42
	_shapes = [
		_poly(_ngon(16)), _poly(PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])),
		_poly(_ngon(3, 0.55)), _poly(PackedVector2Array([Vector2(0.55, 0.0), Vector2(0.0, 0.4), Vector2(-0.55, 0.0), Vector2(0.0, -0.4)])),
		_poly(star), _poly(heart), _poly(leaf), _poly(drop),
		_bars([[Vector2(-0.5, 0.0), Vector2(0.5, 0.0), 0.24], [Vector2(0.0, 0.5), Vector2(0.0, 0.12), 0.24], [Vector2(0.0, -0.12), Vector2(0.0, -0.5), 0.24]]),
		_bars([[Vector2(-0.4, -0.4), Vector2(0.4, 0.4), 0.2], [Vector2(-0.4, 0.4), Vector2(0.4, -0.4), 0.2]]),
		_poly(PackedVector2Array([Vector2(0.45, 0.0), Vector2(-0.05, 0.5), Vector2(-0.35, 0.5), Vector2(0.15, 0.0), Vector2(-0.35, -0.5), Vector2(-0.05, -0.5)])),
		_bars([[Vector2(-0.5, 0.0), Vector2(0.5, 0.0), 0.3]]), ring, _poly(moon), _poly(splat),
		_poly(PackedVector2Array([Vector2(-0.4, -0.3), Vector2(0.15, -0.42), Vector2(0.42, 0.1), Vector2(0.0, 0.4), Vector2(-0.36, 0.2)])),
		flower, _bars(flake), _bars([[Vector2(0.0, -0.5), Vector2(0.0, 0.5), 0.2]]), _poly(spark),
	]
	_make_more_shapes()


# Mirrored at the x axis: only the upper half of the outline is given, from left to right.
static func _mirrored(half: Array) -> PackedVector2Array:
	var rim := PackedVector2Array()
	for q: Vector2 in half:
		rim.append(q)
	for i in range(half.size() - 1, -1, -1):
		if absf(half[i].y) > 0.001:
			rim.append(Vector2(half[i].x, -half[i].y))
	return _poly(rim)


static func _make_more_shapes() -> void:
	var V := func(x: float, y: float) -> Vector2: return Vector2(x, y)
	var g := RandomNumberGenerator.new()
	g.seed = 77
	var petal := _mirrored([V.call(-0.5, 0.0), V.call(-0.3, 0.1), V.call(0.0, 0.25), V.call(0.25, 0.3), V.call(0.42, 0.22), V.call(0.5, 0.08), V.call(0.45, 0.0)])
	var maple := _mirrored([V.call(-0.5, 0.0), V.call(-0.26, 0.02), V.call(-0.3, 0.2), V.call(-0.16, 0.16), V.call(-0.14, 0.46), V.call(-0.03, 0.36), V.call(0.08, 0.5), V.call(0.08, 0.2), V.call(0.24, 0.26), V.call(0.24, 0.12), V.call(0.5, 0.0)])
	var quill: Array = [[V.call(-0.5, 0.0), V.call(0.5, 0.0), 0.03]]
	for i in 13:
		var x := -0.28 + i * 0.06
		var h := 0.2 * sin(PI * clampf((i + 1.5) / 14.0, 0.0, 1.0))
		for s: float in [-1.0, 1.0]:
			quill.append([Vector2(x, 0.0), Vector2(x + 0.1, s * h), 0.045])
	var bird := _poly(PackedVector2Array([V.call(-0.5, 0.18), V.call(-0.28, 0.27), V.call(-0.08, 0.12), V.call(0.0, 0.0), V.call(0.08, 0.12), V.call(0.28, 0.27), V.call(0.5, 0.18), V.call(0.27, 0.18), V.call(0.07, -0.02), V.call(0.0, -0.1), V.call(-0.07, -0.02), V.call(-0.27, 0.18)]))
	var fly := _bars([[V.call(-0.24, 0.0), V.call(0.24, 0.0), 0.05]])
	for s: float in [-1.0, 1.0]:
		fly.append_array(_poly(PackedVector2Array([V.call(0.02, 0.0), V.call(0.3, 0.42 * s), V.call(0.44, 0.34 * s), V.call(0.36, 0.12 * s), V.call(0.14, 0.02 * s)])))
		fly.append_array(_poly(PackedVector2Array([V.call(0.0, 0.02 * s), V.call(-0.16, 0.3 * s), V.call(-0.34, 0.28 * s), V.call(-0.32, 0.1 * s), V.call(-0.12, 0.01 * s)])))
	var paw := PackedVector2Array()
	for c: Array in [[-0.14, 0.0, 0.24], [0.14, 0.3, 0.1], [0.3, 0.11, 0.11], [0.3, -0.11, 0.11], [0.14, -0.3, 0.1]]:
		for q in _poly(_ngon(10, c[2])):
			paw.append(q + Vector2(c[0], c[1]))
	var cloud := PackedVector2Array()
	for c: Array in [[-0.28, -0.04, 0.19], [-0.05, 0.1, 0.25], [0.22, 0.02, 0.21], [0.0, -0.08, 0.2], [-0.1, -0.1, 0.16]]:
		for q in _poly(_ngon(12, c[2])):
			cloud.append(q + Vector2(c[0], c[1]))
	var fir := _bars([[V.call(-0.5, 0.0), V.call(-0.3, 0.0), 0.08]])
	for e: Array in [[-0.34, 0.34, 0.05], [-0.12, 0.27, 0.22], [0.1, 0.19, 0.5]]:
		fir.append_array(PackedVector2Array([Vector2(e[0], e[1]), Vector2(e[2], 0.0), Vector2(e[0], -e[1])]))
	var blade := _poly(PackedVector2Array([V.call(-0.5, -0.05), V.call(-0.15, 0.0), V.call(0.2, 0.09), V.call(0.5, 0.26), V.call(0.16, 0.16), V.call(-0.18, 0.08), V.call(-0.5, 0.05)]))
	var fish := _mirrored([V.call(-0.5, 0.0), V.call(-0.48, 0.2), V.call(-0.26, 0.04), V.call(-0.05, 0.17), V.call(0.18, 0.2), V.call(0.38, 0.11), V.call(0.5, 0.0)])
	# Marks of a real brush: laid down round and pulled away thin.
	var comma := _poly(PackedVector2Array([V.call(0.5, 0.06), V.call(0.42, 0.2), V.call(0.26, 0.24), V.call(0.08, 0.17), V.call(-0.2, 0.08), V.call(-0.5, 0.05), V.call(-0.22, 0.0), V.call(0.05, -0.05), V.call(0.26, -0.13), V.call(0.44, -0.08)]))
	var hairs: Array = []
	for i in 15:
		var y := -0.46 + 0.92 * i / 14.0
		var x := -0.42 - g.randf() * 0.08
		while x < 0.44:
			var to := minf(0.5, x + g.randf_range(0.12, 0.9))
			hairs.append([Vector2(x, y), Vector2(to, y + g.randf_range(-0.015, 0.015)), g.randf_range(0.03, 0.075)])
			x = to + g.randf_range(0.03, 0.16)
	var rough := PackedVector2Array()
	for i in 26:
		rough.append(Vector2.from_angle(TAU * i / 26.0) * g.randf_range(0.34, 0.48))
	var dab := _poly(rough)
	for i in 12:
		var c := Vector2.from_angle(g.randf() * TAU) * g.randf_range(0.47, 0.58)
		for q in _ngon3(g.randf_range(0.015, 0.05), g.randf() * TAU):
			dab.append(c + q)
	var sponge := PackedVector2Array()
	for i in 46:
		var c := Vector2.from_angle(g.randf() * TAU) * 0.46 * sqrt(g.randf())
		var r := g.randf_range(0.02, 0.085)
		var rim := PackedVector2Array()
		for k in 6:
			rim.append(c + Vector2.from_angle(TAU * k / 6.0) * r * g.randf_range(0.6, 1.2))
		sponge.append_array(_poly(rim))
	# Number 20 is the shape people draw themselves.
	_shapes.append_array([PackedVector2Array(), petal, maple, _bars(quill), bird, fly, paw, cloud, fir, blade, fish, comma, _bars(hairs), dab, sponge])


static func _ngon3(r: float, a: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2.from_angle(a) * r, Vector2.from_angle(a + 2.1) * r, Vector2.from_angle(a + 4.2) * r])


static func _make_tiny() -> void:
	for i in _shapes.size():
		_tiny.append(PackedVector2Array())
	_tiny[0] = _poly(_ngon(6))
	_tiny[14] = _poly(_ngon(5))
	_tiny[15] = _poly(PackedVector2Array([Vector2(-0.42, -0.3), Vector2(0.35, -0.38), Vector2(0.4, 0.3), Vector2(-0.3, 0.4)]))


# A straight line in a tile, with enough points to follow a bend.
static func _seg(a: Vector2, b: Vector2) -> PackedVector2Array:
	var n := maxi(1, ceili(absf(b.x - a.x) / 0.13))
	var p := PackedVector2Array()
	for i in n + 1:
		p.append(a.lerp(b, float(i) / n))
	return p


static func _path(list: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in list.size() - 1:
		var s := _seg(list[i], list[i + 1])
		p.append_array(s if i == 0 else s.slice(1))
	return p


static func _fn(f: Callable, n := 16) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n + 1:
		p.append(f.call(float(i) / n))
	return p


static func _make_tiles() -> void:
	var V := func(x: float, y: float) -> Vector2: return Vector2(x, y)
	var flat := func(y: float) -> PackedVector2Array: return _seg(Vector2(0.0, y), Vector2(1.0, y))
	var v := func(x: float, a: float, b: float) -> PackedVector2Array: return PackedVector2Array([Vector2(x, a), Vector2(x, b)])
	var leaf := func(at: Vector2, d: Vector2) -> PackedVector2Array:
		var n := d.orthogonal() * 0.32
		var rim := PackedVector2Array([at, at + d * 0.3 + n, at + d * 0.65 + n * 0.8, at + d, at + d * 0.65 - n * 0.8, at + d * 0.3 - n])
		return _poly(rim)
	var made: Array = [
		[2.4, [_fn(func(t: float) -> Vector2: return Vector2(t, 0.42 * sin(TAU * t)))], []],
		[1.6, [_path([V.call(0.0, 0.0), V.call(0.25, 0.42), V.call(0.75, -0.42), V.call(1.0, 0.0)])], []],
		[1.8, [_path([V.call(0.0, 0.42), V.call(0.5, 0.42), V.call(0.5, -0.42), V.call(1.0, -0.42), V.call(1.0, 0.42)])], []],
		[1.1, [_fn(func(t: float) -> Vector2: return Vector2(t, 0.85 * sin(PI * t) - 0.42), 12)], []],
		[1.0, [_fn(func(t: float) -> Vector2: return Vector2(t + 0.42 * sin(TAU * t), -0.42 * cos(TAU * t)), 20)], []],
		[2.6, [_fn(func(t: float) -> Vector2: return Vector2(t, 0.36 * sin(TAU * t))), _fn(func(t: float) -> Vector2: return Vector2(t, 0.36 * sin(TAU * t + TAU / 3.0))),
			_fn(func(t: float) -> Vector2: return Vector2(t, 0.36 * sin(TAU * t + TAU * 2.0 / 3.0)))], []],
		[1.5, [_fn(func(t: float) -> Vector2: return Vector2(0.5 + 0.44 * cos(TAU * t), 0.32 * sin(TAU * t)), 18), _seg(Vector2(-0.06, 0.0), Vector2(0.06, 0.0)), _seg(Vector2(0.94, 0.0), Vector2(1.06, 0.0))], []],
		[0.7, [flat.call(0.27), flat.call(-0.27), v.call(0.5, -0.48, 0.48)], []],
		[0.7, [flat.call(0.42), flat.call(-0.42), v.call(0.5, -0.42, 0.42)], []],
		[2.0, [flat.call(-0.4), v.call(0.02, -0.4, 0.45), v.call(0.2, -0.4, -0.05), v.call(0.4, -0.4, -0.05), v.call(0.6, -0.4, 0.15), v.call(0.8, -0.4, -0.05)], []],
		[1.1, [PackedVector2Array([Vector2(0.18, -0.38), Vector2(0.5, 0.0), Vector2(0.82, 0.38)]), PackedVector2Array([Vector2(0.18, 0.38), Vector2(0.5, 0.0), Vector2(0.82, -0.38)])], []],
		[3.2, [_seg(Vector2(0.06, 0.0), Vector2(0.64, 0.0))], []],
		[4.2, [_seg(Vector2(0.04, 0.0), Vector2(0.56, 0.0)), _seg(Vector2(0.76, 0.0), Vector2(0.8, 0.0))], []],
		[0.45, [PackedVector2Array([Vector2(0.0, -0.45), Vector2(0.5, 0.0), Vector2(1.0, 0.45)])], []],
		[2.4, [flat.call(0.0), PackedVector2Array([Vector2(0.4, -0.38), Vector2(0.5, 0.0), Vector2(0.6, 0.38)]), PackedVector2Array([Vector2(0.4, 0.38), Vector2(0.5, 0.0), Vector2(0.6, -0.38)])], []],
		[2.8, [_fn(func(t: float) -> Vector2: return Vector2(t, 0.12 * sin(TAU * t)))], [leaf.call(Vector2(0.25, 0.1), Vector2(0.2, 0.36)), leaf.call(Vector2(0.75, -0.1), Vector2(0.2, -0.36))]],
		[1.1, [_path([V.call(0.2, 0.4), V.call(0.72, 0.0)]), _path([V.call(0.2, -0.4), V.call(0.72, 0.0)])], []],
		[1.0, [flat.call(0.36), flat.call(-0.36)], []],
		[1.0, [flat.call(0.4), flat.call(0.0), flat.call(-0.4)], []],
		[1.1, [_path([V.call(0.0, -0.4), V.call(0.98, 0.4), V.call(1.0, -0.4)])], []],
		[5.0, [_path([V.call(0.0, 0.0), V.call(0.3, 0.0), V.call(0.36, 0.12), V.call(0.42, 0.0), V.call(0.47, -0.12), V.call(0.53, 0.48), V.call(0.6, -0.4), V.call(0.65, 0.0), V.call(0.78, 0.14), V.call(0.88, 0.0), V.call(1.0, 0.0)])], []],
		[0.62, [_fn(func(t: float) -> Vector2: return Vector2(t + 0.8 * sin(TAU * t), -0.44 * cos(TAU * t)), 20)], []],
		[0.9, [flat.call(0.18), flat.call(-0.18), _path([V.call(0.3, -0.45), V.call(0.3, 0.3), V.call(0.5, 0.48), V.call(0.7, 0.3), V.call(0.7, -0.45)])], []],
		[0.5, [flat.call(0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(-0.35, 0.22), Vector2(-0.9, 0.45)]), PackedVector2Array([Vector2(0.0, 0.0), Vector2(-0.35, -0.22), Vector2(-0.9, -0.45)])], []],
		[0.5, [flat.call(0.4), flat.call(-0.4), _fn(func(t: float) -> Vector2: return Vector2(1.5 * t - 0.25, 0.4 * -cos(PI * t)), 10)], []],
		[1.35, [_path([V.call(0.0, -0.42), V.call(0.0, 0.42), V.call(0.8, 0.42), V.call(0.8, -0.16), V.call(0.4, -0.16), V.call(0.4, 0.14)]), _path([V.call(0.0, -0.42), V.call(1.0, -0.42)])], []],
		[1.0, [flat.call(0.45), _fn(func(t: float) -> Vector2: return Vector2(t, 0.3 - 0.78 * sin(PI * t)), 12), _fn(func(t: float) -> Vector2: return Vector2(t, 0.3 - 0.44 * sin(PI * t)), 10), _fn(func(t: float) -> Vector2: return Vector2(0.5 + 0.1 * cos(TAU * t), 0.16 + 0.1 * sin(TAU * t)), 8)], []],
		[1.0, [flat.call(0.44), flat.call(0.22), flat.call(0.0), flat.call(-0.22), flat.call(-0.44)], []],
		[0.8, [flat.call(0.46), flat.call(-0.46), flat.call(0.24), flat.call(-0.24), v.call(0.0, -0.24, 0.24), v.call(0.25, 0.3, 0.4), v.call(0.75, 0.3, 0.4), v.call(0.25, -0.4, -0.3), v.call(0.75, -0.4, -0.3)], []],
		[1.2, [_fn(func(t: float) -> Vector2: return Vector2(t, 0.45 * sin(PI * t) - 0.4), 12), _fn(func(t: float) -> Vector2: return Vector2(0.18 + 0.64 * t, 0.36 * sin(PI * t) - 0.44), 10), _fn(func(t: float) -> Vector2: return Vector2(0.36 + 0.28 * t, 0.2 * sin(PI * t) - 0.44), 8), _fn(func(t: float) -> Vector2: return Vector2(t + 0.5, 0.45 * sin(PI * t)), 12)], []],
	]
	for t: Array in made:
		var lo := 0.0
		var hi := 1.0
		for part in [t[1], t[2]]:
			for pts: PackedVector2Array in part:
				for q in pts:
					lo = minf(lo, q.x)
					hi = maxf(hi, q.x)
		t.append(lo)
		t.append(hi)
	_tiles = made


## Rough share of the area a brush covers, for views where only a plain line is drawn.
static func cover(look: Dictionary) -> float:
	match int(look.get("body", 0)):
		Body.BRISTLES:
			return clampf(value(look, "spread") * (1.0 - 0.5 * value(look, "dry")), 0.3, 1.2)
		Body.STAMPS, Body.TIP:
			return clampf(value(look, "size") * 0.7 / maxf(1.0, value(look, "gap")) + value(look, "scatter") * 0.3, 0.25, 1.5)
		Body.PATTERN:
			return 0.45
		Body.OUTLINE:
			return 0.6
		Body.SKETCH:
			return 1.4
		Body.HATCHING:
			return 0.4
		Body.RIBBON:
			return 0.7
	return (1.0 - 0.35 * value(look, "paper")) * (1.0 - 0.4 * value(look, "edge"))

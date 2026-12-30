extends RefCounted
## Everything a theme consists of besides colors, as parts that can be exchanged: the toolbar of one
## theme, the cursor of another. What is chosen is kept in the settings under "theme_parts",
## part -> kind. Without an entry the theme in use decides.

const Stage := preload("res://theme_stage.gd")

## Theme -> toolbar, swatches, pen, pointer, trail, windows, sounds, palette
const OF := {
	"midnight": ["", "", "", "", "", "", "soft", "111827 3b82f6 0ea5e9 8b5cf6 f59e0b"],
	"eink": ["", "round", "stylus", "", "", "", "soft", "1c1c1c 5b5b5b 8d8d8d 7a4b45 46586b"],
	"nord": ["ice", "gem", "crystal", "glass", "", "", "glass", "2e3440 5e81ac bf616a 7d9b62 b48ead d08770"],
	"aurora": ["glass", "bead", "wand", "glass", "", "bloom", "glass", "1b1f4a 5b4be0 12a594 d6409f e58a1f"],
	"matcha": ["tray", "leaf", "bamboo", "", "", "", "wood", "2c2620 4d8f5e b06f44 d49a3a 8c4a4a"],
	"brutalist": ["slab", "block", "marker", "block", "", "cut", "click", "09090b e63946 1d4ed8 f2a900"],
	"blueprint": ["dimension", "chip", "drafting", "cross", "", "", "click", "143b6e db4d29 2f7fd0 1d8a7a c98a10"],
	"poster": ["bauhaus", "shapes", "marker", "block", "", "", "wood", "1c1d22 cf4a30 2f57a8 d69e22 3d8a5c"],
	"moebius": ["skiff", "planet", "dip", "sketch", "", "", "glass", "43384c c4623f 4f9d93 c99a4a 7a6aa8 a8586a"],
	"office": ["", "", "ballpoint", "classic", "", "", "click", "0d2247 1f5fc4 c02a2a 2e8b3d e8851a"],
	"future": ["wing", "bead", "stylus", "glass", "", "slide", "scifi", "1c2a38 d0572a 2f7a90 a04a6e d79a3a"],
	"matrix": ["lamps", "lamp", "dot", "", "", "", "soft", "0a0a0a e01010 6a6a6a 1f5fd0"],
	"cassette": ["tape", "key", "drafting", "", "", "", "click", "2a2620 d4602a dfa03c 3d8a86 4a6a8c"],
	"cyberpunk": ["neon", "tube", "laser", "neon", "", "slide", "scifi", "241448 e0247c 0a9ec0 8a3ff0 d99a00"],
	"sprite": ["toolwin", "pixel", "pixelpen", "pixel", "", "step", "chip", "1a1c2c b13e53 3b5dc9 38b764 ef7d57 5d275d"],
	"pocket": ["cartridge", "shades", "pixelpen", "pixel", "", "step", "chip", "000000 555555 8a8a8a b4b4b4"],
	"arcade": ["desk", "button", "glove", "glove", "", "step", "chip", "2a1a5e e0218a 0f8fc0 e08a00 1fa04a"],
	"blocks": ["hotbar", "ore", "pickaxe", "pixel", "", "step", "wood", "2b2a28 4f9a34 3f7fd0 c8452f c99a20 7a4fc0"],
	"cafe": ["platter", "cup", "spoon", "pixel", "", "step", "wood", "4a2c20 c2573f 3f7a5a d98a30 6a5a9a"],
	"deck": ["bracket", "signal", "reticle", "cross", "", "", "scifi", "1c1c1a f0500a 1f7fb0 2f8f5a c99a10"],
	"terminal": ["ascii", "cell", "caret", "cross", "", "", "type", "06150b 1f7a3f 3fae68 7a9a20"],
	"desktop": ["", "", "ballpoint", "classic", "", "cut", "click", "000000 000080 a00000 007000 808000"],
	"retro_8bitdo": ["pad", "button", "pixelpen", "pixel", "", "step", "chip", "18181b d92626 2563eb 3a9a3a e0a010"],
	"pixel_cute": ["sign", "mushroom", "twig", "pixel", "", "step", "wood", "1e291e 2f6f3e d9911f 9a4e2a 3f7fa8 c85a53"],
	"outrun": ["chrome", "eq", "laser_stylus", "neon", "", "slide", "synth", "2d1042 ff2e9c 2be8ff ffda4a 8a3ffc e0218a"],
	"ukiyoe": ["lacquer", "hanko", "bamboo", "", "", "unfold", "wood", "1f2a3a 23486e b8452f 5f8f7a c9963c 7c6a9a"],
	"hilma": ["sacred_bar", "vesica", "glass_pen", "glass", "", "bloom", "chime", "282238 3e76b8 e8926a d4a8c8 f2d878"]}
const ORDER := ["toolbar", "swatch", "pen", "pointer", "trail", "window", "sound", "palette"]

## What can be chosen: part -> kind -> name
const NAMES := {
	"toolbar": {"glass": "Glass Island", "ice": "Ice", "tray": "Bamboo Tray", "slab": "Slab", "dimension": "Drawing", "bauhaus": "Bauhaus",
		"skiff": "Desert", "wing": "Polished Bar", "lamps": "Lamps", "tape": "Control Panel", "neon": "Neon Blade", "toolwin": "Tool Window", "cartridge": "Cartridge", "desk": "Arcade Desk",
		"hotbar": "Hotbar", "platter": "Café Tray", "bracket": "Instrument", "ascii": "ASCII Box", "pad": "Game Pad", "sign": "Wooden Sign",
		"chrome": "Outrun Chrome", "lacquer": "Print Border", "sacred_bar": "Tempera Arc"},
	"swatch": {"round": "Circles", "gem": "Gems", "bead": "Glass Beads", "leaf": "Leaves", "block": "Blocks", "chip": "Color Chips", "shapes": "Shapes", "planet": "Planets",
		"light": "Arrows of Light", "lamp": "Lamps", "key": "Keys", "tube": "Neon Tubes", "pixel": "Pixels", "shades": "LCD Shades", "button": "Arcade Buttons", "ore": "Ore", "cup": "Cups",
		"signal": "Signals", "cell": "Cells", "mushroom": "Mushrooms",
		"eq": "Equalizer", "hanko": "Hanko Stamps", "vesica": "Vesica Circles"},
	"pen": {"stylus": "Stylus", "ballpoint": "Ballpoint Pen", "pencil": "Pencil", "crayon": "Crayon", "marker": "Marker", "brush": "Paint Brush", "bamboo": "Bamboo Brush", "quill": "Quill", "dip": "Dip Pen", "drafting": "Drafting Pen", "crystal": "Crystal",
		"wand": "Wand", "beam": "Light Beam", "laser": "Laser", "dot": "Dot", "needle": "Needle", "reticle": "Reticle", "caret": "Text Cursor", "pixelpen": "Pixel Pencil", "pickaxe": "Pickaxe", "spoon": "Spoon",
		"twig": "Twig", "glove": "Glove",
		"laser_stylus": "Laser Stylus", "glass_pen": "Glass Dip Pen"},
	"pointer": {"classic": "Classic", "pixel": "Pixel Arrow", "glove": "Pixel Glove", "fat": "Cartoon", "block": "Black Arrow", "sketch": "Hand-Drawn", "glass": "Glass", "neon": "Neon", "cross": "Crosshair"},
	"trail": {"pixels": "Pixels", "sparks": "Sparks", "stars": "Stars", "snow": "Snow", "petals": "Petals", "leaves": "Leaves", "bubbles": "Bubbles", "dust": "Dust", "steam": "Steam", "blocks": "Bits of Blocks",
		"glyphs": "Ones and Zeros", "beams": "Streaks of Light",
		"laser": "Laser Streaks", "sakura": "Sakura Petals", "stardust": "Stardust", "sacred_rings": "Sacred Rings"},
	"window": {"unfold": "Unfold", "pop": "Pop", "bounce": "Bounce", "bloom": "Bloom", "slide": "Slide", "step": "In Steps", "tube": "Switch On a Tube", "glitch": "Glitch", "cut": "At Once", "iris": "Iris", "warp": "Warp", "flip": "Flip"},
	"sound": {"soft": "Soft", "click": "Clicks", "wood": "Wood", "glass": "Glass", "paper": "Paper", "type": "Typewriter", "chip": "Chip Tune", "pop": "Pops", "scifi": "Signals",
		"brass": "Brass", "water": "Water", "synth": "Synth", "chime": "Chime"}
}
const FRAMES := {"slate": "Starlit Slate", "reader": "Reader", "ice": "Ice", "sky": "Aurora", "shoji": "Paper Windows", "slab": "Big Title", "sheet": "Drawing Sheet", "shapes": "Bauhaus", "desert": "Desert", "status": "Office Window", "canopy": "City Lights", "signal": "Dot Display", "deck": "Control Panel", "brackets": "Neon Brackets", "editor": "Sprite Editor", "handheld": "Handheld", "cabinet": "Arcade Cabinet",
	"blocks": "Blocks", "cafe": "Café", "scales": "Scales", "tube": "Tube Monitor", "window": "Old Window", "console": "Game Console", "forest": "Forest", "outrun": "Outrun Grid", "ukiyoe": "Edo Print", "hilma": "Tempera Study"}
const KNOBS := {"ring": "Ring", "rule": "Fine Rule", "crystal": "Crystal", "glow": "Glow", "bamboo": "Bamboo", "block": "Block", "measure": "Dimension Line", "shapes": "Shapes", "planet": "Planet",
	"track": "Classic", "track95": "Old Window", "fader": "Mixer", "chevron": "Arrows", "dots": "Dots", "laser": "Laser", "pixels": "Pixels", "segments": "LCD Bar", "meter": "Level Meter", "xp": "Experience Bar", "coffee": "Coffee", "tape": "Tape Gauge", "text": "Text", "vine": "Vine", "synth": "Synth Fader", "kintsugi": "Kintsugi", "vesica": "Vesica"}
const TABS := {
	"top": "Above",
	"bottom": "Below",
	"left": "Left Sidebar",
	"right": "Right Sidebar",
	"floating_top": "Floating Top Island",
	"floating_bottom": "Floating Bottom Dock",
	"binder_left": "Left Binder Index",
	"binder_right": "Right Binder Index",
	"corner_drawer": "Corner Drawer",
	"strip_ribbon": "Hanging Ribbons"
}
const HUDS := {"classic": "Top Corners", "bottom": "Bottom Corners", "mirrored": "Mirrored", "split_side": "Split Sides", "center_pill": "Center Cockpit"}


## The parts in use, ready to be merged into the colors of the theme.
static func of(tid: String, chosen: Dictionary) -> Dictionary:
	var out := Stage.of(tid).duplicate()
	var mine: Array = OF.get(tid, OF["midnight"])
	for i in ORDER.size():
		out[ORDER[i]] = mine[i]
	for k: String in chosen:
		var v := str(chosen[k])
		match k:
			"frame":
				for n in ["frame", "room", "round", "cut", "sky"]:
					out.erase(n)
				for other: String in Stage.LOOK:
					var l: Dictionary = Stage.LOOK[other]
					if v != "none" and l.get("frame", "") == v:
						for n in ["frame", "room", "round", "cut", "sky"]:
							if l.has(n):
								out[n] = l[n]
						out["frame_of"] = other
			"tabs", "hud", "knob", "toolbar", "swatch", "pen", "pointer", "trail", "window", "sound":
				out[k] = "" if v == "none" else v
	if out.get("knob", "") == "":
		out.erase("knob")
	return out


## All parts of a theme, chosen one by one. "none": nothing at all
static func whole(tid: String) -> Dictionary:
	var l: Dictionary = {} if tid == "none" else Stage.of(tid)
	var out := {"frame": str(l.get("frame", "none")), "tabs": str(l.get("tabs", "top")), "hud": str(l.get("hud", "classic")), "knob": str(l.get("knob", "none"))}
	var mine: Array = [] if tid == "none" else OF.get(tid, [])
	for i in ORDER.size() - 1:
		out[ORDER[i]] = "none" if mine.is_empty() or mine[i] == "" else str(mine[i])
	if tid == "none":
		out["sound"] = "soft"
	return clean(out)


static func effect(tid: String) -> String:
	return "none" if tid == "none" else str(Stage.of(tid).get("fx", "none"))


## Only what is known, for settings that come from elsewhere.
static func clean(d: Variant) -> Dictionary:
	var out := {}
	if d is Dictionary:
		for k: Variant in d:
			var known: Dictionary = {"frame": FRAMES, "tabs": TABS, "hud": HUDS, "knob": KNOBS}.get(k, NAMES.get(k, {}))
			if known.has(str(d[k])) or (str(d[k]) == "none" and not (k in ["tabs", "hud"]) and not known.is_empty()):
				out[str(k)] = str(d[k])
	return out

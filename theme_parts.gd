extends RefCounted
## Everything a theme consists of besides colors, as parts that can be exchanged: the toolbar of one
## theme, the cursor of another. What is chosen is kept in the settings under "theme_parts",
## part -> kind. Without an entry the theme in use decides.

const Stage := preload("res://theme_stage.gd")

## Theme -> toolbar, swatches, pen, pointer, trail, windows, sounds, palette
const OF := {
	"midnight": ["", "", "", "", "", "", "soft", "111827 3b82f6 0ea5e9 8b5cf6 f59e0b"],
	"eink": ["", "round", "stylus", "", "", "", "soft", "1c1c1c 5b5b5b 8d8d8d 7a4b45 46586b"],
	"nord": ["ice", "gem", "crystal", "glass", "snow", "", "glass", "2e3440 5e81ac bf616a 7d9b62 b48ead d08770"],
	"aurora": ["glass", "bead", "wand", "glass", "stars", "bloom", "glass", "1b1f4a 5b4be0 12a594 d6409f e58a1f"],
	"matcha": ["tray", "leaf", "bamboo", "", "leaves", "", "wood", "2c2620 4d8f5e b06f44 d49a3a 8c4a4a"],
	"brutalist": ["slab", "block", "marker", "block", "", "cut", "click", "09090b e63946 1d4ed8 f2a900"],
	"paper": ["torn", "scribble", "pencil", "sketch", "crumbs", "unfold", "paper", "2b2b35 d14a5c 2f6f9f 3f8a5a e0a030"],
	"edition": ["rules", "drop", "quill", "", "", "unfold", "type", "1d1a16 a3261b 2b4a6f 4d5b3c 8a6a2f"],
	"blueprint": ["dimension", "chip", "drafting", "cross", "", "", "click", "143b6e db4d29 2f7fd0 1d8a7a c98a10"],
	"comic": ["balloon", "burst", "marker", "fat", "puffs", "pop", "pop", "101010 ff2f7f 1597e5 ffb000 23b45d 7a3ff2"],
	"poster": ["bauhaus", "shapes", "brush", "block", "", "pop", "wood", "15161a e2432a 2b55d4 f2b010 2f8f5b"],
	"moebius": ["skiff", "planet", "dip", "sketch", "dust", "", "glass", "43304f d9694a 3f9a90 c98a2e 6a5aa8 a8485e"],
	"story": ["cloud", "crayon", "crayon", "fat", "petals", "bounce", "wood", "4b3a5c ef6f4e 3f9fd0 4fae74 f0a92a b06fc8"],
	"candy": ["cookie", "sweet", "lolly", "fat", "bubbles", "bounce", "pop", "5e2145 f0408a 1fb89a 8a5cf0 f59a1c"],
	"office": ["", "", "ballpoint", "classic", "", "", "click", "0d2247 1f5fc4 c02a2a 2e8b3d e8851a"],
	"cutting": ["film", "label", "blade", "", "", "", "click", "22262a 2f7fb8 c0584a 3f9a72 c98f2c"],
	"future": ["wing", "light", "beam", "glass", "beams", "slide", "scifi", "1d2938 e2571c 2f6f9f b0407a c98a2e"],
	"matrix": ["lamps", "lamp", "dot", "", "", "", "soft", "0a0a0a e01010 6a6a6a 1f5fd0"],
	"cassette": ["tape", "key", "needle", "", "", "", "click", "1c1917 ea580c d49a1a 0d9488 dc2626"],
	"cyberpunk": ["neon", "tube", "laser", "neon", "sparks", "glitch", "scifi", "241448 e0247c 0a9ec0 8a3ff0 d99a00"],
	"sprite": ["toolwin", "pixel", "pixelpen", "pixel", "pixels", "step", "chip", "1a1c2c b13e53 3b5dc9 38b764 ef7d57 5d275d"],
	"pocket": ["cartridge", "shades", "pixelpen", "pixel", "pixels", "step", "chip", "000000 555555 8a8a8a b4b4b4"],
	"arcade": ["desk", "button", "glove", "glove", "sparks", "step", "chip", "2a1a5e e0218a 0f8fc0 e08a00 1fa04a"],
	"blocks": ["hotbar", "ore", "pickaxe", "pixel", "blocks", "step", "wood", "2b2a28 4f9a34 3f7fd0 c8452f c99a20 7a4fc0"],
	"cafe": ["platter", "cup", "spoon", "pixel", "steam", "step", "wood", "4a2c20 c2573f 3f7a5a d98a30 6a5a9a"],
	"deck": ["bracket", "signal", "reticle", "cross", "", "", "scifi", "1c1c1a f0500a 1f7fb0 2f8f5a c99a10"],
	"terminal": ["ascii", "cell", "caret", "cross", "glyphs", "tube", "type", "06150b 1f7a3f 3fae68 7a9a20"],
	"desktop": ["", "", "ballpoint", "classic", "", "cut", "click", "000000 000080 a00000 007000 808000"],
	"retro_8bitdo": ["pad", "button", "pixelpen", "pixel", "pixels", "step", "chip", "18181b d92626 2563eb 3a9a3a e0a010"],
	"pixel_cute": ["sign", "mushroom", "twig", "pixel", "leaves", "step", "wood", "1e291e 2f6f3e d9911f 9a4e2a 3f7fa8 c85a53"]
}
const ORDER := ["toolbar", "swatch", "pen", "pointer", "trail", "window", "sound", "palette"]

## What can be chosen: part -> kind -> name
const NAMES := {
	"toolbar": {"glass": "Glass Island", "ice": "Ice", "tray": "Bamboo Tray", "slab": "Slab", "torn": "Torn Paper", "rules": "Newspaper Rules", "dimension": "Drawing", "balloon": "Speech Balloon", "bauhaus": "Bauhaus",
		"skiff": "Desert Skiff", "cloud": "Cloud", "cookie": "Cookie", "film": "Film Strip", "wing": "Wing", "lamps": "Lamps", "tape": "Cassette", "neon": "Neon Blade", "toolwin": "Tool Window", "cartridge": "Cartridge", "desk": "Arcade Desk",
		"hotbar": "Hotbar", "platter": "Café Tray", "bracket": "Instrument", "ascii": "ASCII Box", "pad": "Game Pad", "sign": "Wooden Sign"},
	"swatch": {"round": "Circles", "gem": "Gems", "bead": "Glass Beads", "leaf": "Leaves", "block": "Blocks", "scribble": "Scribbles", "drop": "Ink Drops", "chip": "Color Chips", "burst": "Bursts", "shapes": "Shapes", "planet": "Planets",
		"crayon": "Crayons", "sweet": "Sweets", "label": "Labels", "light": "Arrows of Light", "lamp": "Lamps", "key": "Keys", "tube": "Neon Tubes", "pixel": "Pixels", "shades": "LCD Shades", "button": "Arcade Buttons", "ore": "Ore", "cup": "Cups",
		"signal": "Signals", "cell": "Cells", "mushroom": "Mushrooms"},
	"pen": {"stylus": "Stylus", "ballpoint": "Ballpoint Pen", "pencil": "Pencil", "crayon": "Crayon", "marker": "Marker", "brush": "Paint Brush", "bamboo": "Bamboo Brush", "quill": "Quill", "dip": "Dip Pen", "drafting": "Drafting Pen", "crystal": "Crystal",
		"wand": "Wand", "lolly": "Lollipop", "blade": "Razor Blade", "beam": "Light Beam", "laser": "Laser", "dot": "Dot", "needle": "Needle", "reticle": "Reticle", "caret": "Text Cursor", "pixelpen": "Pixel Pencil", "pickaxe": "Pickaxe", "spoon": "Spoon",
		"twig": "Twig", "glove": "Glove"},
	"pointer": {"classic": "Classic", "pixel": "Pixel Arrow", "glove": "Pixel Glove", "fat": "Cartoon", "block": "Black Arrow", "sketch": "Hand-Drawn", "glass": "Glass", "neon": "Neon", "cross": "Crosshair"},
	"trail": {"pixels": "Pixels", "sparks": "Sparks", "stars": "Stars", "snow": "Snow", "petals": "Petals", "leaves": "Leaves", "bubbles": "Bubbles", "crumbs": "Pencil Crumbs", "dust": "Dust", "puffs": "Puffs", "steam": "Steam", "blocks": "Bits of Blocks",
		"glyphs": "Ones and Zeros", "beams": "Streaks of Light"},
	"window": {"unfold": "Unfold", "pop": "Pop", "bounce": "Bounce", "bloom": "Bloom", "slide": "Slide", "step": "In Steps", "tube": "Switch On a Tube", "glitch": "Glitch", "cut": "At Once"},
	"sound": {"soft": "Soft", "click": "Clicks", "wood": "Wood", "glass": "Glass", "paper": "Paper", "type": "Typewriter", "chip": "Chip Tune", "pop": "Pops", "scifi": "Signals"}
}
const FRAMES := {"reader": "Reader", "ice": "Ice", "sky": "Aurora", "shoji": "Paper Windows", "slab": "Big Title", "notebook": "Notebook", "masthead": "Newspaper", "sheet": "Drawing Sheet", "panel": "Comic Panel", "shapes": "Bauhaus", "desert": "Desert", "meadow": "Meadow",
	"icing": "Icing", "status": "Office Window", "timeline": "Film and Timeline", "canopy": "City Window", "signal": "Dot Display", "deck": "Cassette Deck", "brackets": "Neon Brackets", "editor": "Sprite Editor", "handheld": "Handheld", "cabinet": "Arcade Cabinet",
	"blocks": "Blocks", "cafe": "Café", "scales": "Scales", "tube": "Tube Monitor", "window": "Old Window", "console": "Game Console", "forest": "Forest"}
const KNOBS := {"ring": "Ring", "rule": "Fine Rule", "crystal": "Crystal", "glow": "Glow", "bamboo": "Bamboo", "block": "Block", "pencil": "Pencil", "measure": "Dimension Line", "bang": "Bang", "shapes": "Shapes", "planet": "Planet", "sun": "Sun and Moon", "candy": "Candy",
	"track": "Classic", "track95": "Old Window", "fader": "Mixer", "chevron": "Arrows", "dots": "Dots", "laser": "Laser", "pixels": "Pixels", "segments": "LCD Bar", "meter": "Level Meter", "xp": "Experience Bar", "coffee": "Coffee", "tape": "Tape Gauge", "text": "Text", "vine": "Vine"}
const TABS := {"top": "Above", "bottom": "Below", "left": "Left", "right": "Right"}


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
			"tabs", "knob", "toolbar", "swatch", "pen", "pointer", "trail", "window", "sound":
				out[k] = "" if v == "none" else v
	if out.get("knob", "") == "":
		out.erase("knob")
	return out


## Only what is known, for settings that come from elsewhere.
static func clean(d: Variant) -> Dictionary:
	var out := {}
	if d is Dictionary:
		for k: Variant in d:
			var known: Dictionary = {"frame": FRAMES, "tabs": TABS, "knob": KNOBS}.get(k, NAMES.get(k, {}))
			if known.has(str(d[k])) or (str(d[k]) == "none" and k != "tabs" and not known.is_empty()):
				out[str(k)] = str(d[k])
	return out

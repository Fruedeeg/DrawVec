extends RefCounted
## Themes built around the more special icon sets and fonts. Each has a place it comes from, and everything
## in it belongs there: colors, buttons, tab bar, windows, the note browser and the picture in the corner.
## ui_themes.gd asks this file for what it does not know itself.
##
## Keys of their own: "pixel" everything sits on whole pixels, "cut" corners are cut off instead of round,
## "inks" further colors for the decoration.

const ORDER := ["hud_bg", "docked_bg", "tab_bg", "tab_active_bg", "tab_inactive_bg", "btn_bg", "btn_hover", "accent", "border", "text", "browser_bg", "sidebar_bg", "panel_bg", "card_bg", "icon_hex"]

# name, [light name, dark name] or "", icons, font, shape, light colors, dark colors, further colors light, dark
const LIST := {
	"future": ["Sentinel City", "phosphor", "saira",
		{"btn_style": "", "bar": "canopy", "surface": "chrome", "pattern": "skyline", "border_w": 1, "hud_radius": 18, "btn_radius": 10, "tab_radius": 12, "charm": "art/city", "shadow": 9},
		"eef2f4 e4eaee d3dce2 fbfdfe c9d4dc f8fafb f6dfcd d0572a 8b9cab 1c2a38 dde5ea e8edf1 dfe6eb fcfdfe 1c2a38",
		"18222e 141c27 0f1720 2a3a4a 16202b 22303d 37495a ff9a5c 4d6275 f3ece2 0d141c 141d28 111a24 20303e f3ece2", "d0572a ffc08a 7fb0c4 2f4156", "ff9a5c ffd9a8 6fb3c0 b0627e"],
	"cassette": ["Cassette Futurism", "lucide", "mono",
		{"btn_style": "inset", "bar": "panel", "surface": "molded", "pattern": "vents", "border_w": 1, "hud_radius": 10, "btn_radius": 5, "tab_radius": 6, "charm": "art/readout", "shadow": 5},
		"ebe5d8 e3ddcf d6cfbf f7f3ea cbc4b3 f2ede1 f3dcc4 c9551f 8a8272 2a2620 ddd6c7 e7e1d3 e0dacb f5f1e7 2a2620",
		"25231f 1f1d1a 181613 38342d 211f1b 2e2b26 4a3a2a f08a3c 6e6657 efe8d8 141311 1f1d1a 1b1917 2b2823 efe8d8", "d4602a dfa03c 3d8a86 2a2620 f0a23c", "f08a3c e3b04a 4fa39c efe8d8 ffb454"],
	"moebius": ["Endless Desert", "phosphor", "delius",
		{"btn_style": "", "bar": "", "surface": "hatch", "pattern": "dunes", "border_w": 1, "hud_radius": 12, "btn_radius": 9, "tab_radius": 10, "charm": "art/crystal", "shadow": 4},
		"fcf4e6 f7ecd9 f3e2cb fffaf0 eedcc2 fdf7ec d7ebe5 c4623f 84748a 43384c f4e6d2 f9efdf f6ead8 fffbf4 43384c",
		"2b2740 252138 1f1b30 443d62 29243e 373152 4b4470 f0a987 8379a0 f6ecdd 1d1a2d 252138 211d33 37314f f6ecdd", "86c2b8 e3a98c cf6f52 efd9b4", "6fb0aa 9a7fa6 f0a987 e8c99a"],
	"poster": ["Poster Shop", "remix", "bricolage",
		{"btn_style": "outline", "bar": "poster", "surface": "poster", "pattern": "shapes", "border_w": 1, "tab_style": "line", "charm": "art/shapes"},
		"faf6ec f4efe2 efe8d8 fffdf7 e6dfcd ffffff ece3cc c5432a 2a2b31 1c1d22 f1ebdd f7f2e7 f2ecdf fffdf8 1c1d22",
		"202127 1a1b20 16171b 33343d 1e1f25 2a2b33 3d3e49 f07a5c 8f8a7e f4efe3 141519 1b1c21 18191e 2a2b32 f4efe3", "cf4a30 2f57a8 e5b53a 1c1d22 f4efe3", "e8694c 5f86d6 e5b53a f4efe3 202127"],
	"ukiyoe": ["Edo Print", "mingcute", "playfair",
		{"btn_style": "gallery", "bar": "bokashi", "surface": "bokashi", "pattern": "edo_seigaiha", "border_w": 1, "hud_radius": 3, "btn_radius": 3, "tab_radius": 3, "tab_style": "line", "charm": "art/hanko", "shadow": 4},
		"fbf6ea f5eedd efe6d1 fdf9f0 e9dfc8 f7f0e0 ecdcc6 23486e 6a7482 1f2a3a f0e8d6 f7f1e3 f2ead8 fdfaf2 1f2a3a",
		"16212f 121b28 0e1622 22334a 142030 1c2b3e 2a4058 e08a63 4e6780 efe7d8 0f1824 131d2b 111a27 1d2c40 efe7d8", "23486e b8452f 7c9cb8 f3dfc0", "6f97bd d8694a 8fb0c8 f3dfc0"],
	"sprite": ["Sprite Studio", "pixel_color", "galmuri11",
		{"btn_style": "notch", "pixel": true, "bar": "swatches", "surface": "frame", "pattern": "checker", "border_w": 2, "tab_style": "folder", "charm": "art/brush"},
		"d8cfc8 cbbfb8 8f7f8c f3ece4 b5a6ab efe7de ffe2b8 d9532c 3a2c3e 2f2433 7d6f80 d8cfc8 c7bbb6 f3ece4 2f2433",
		"3b3247 342b40 221b2c 5a4b6b 2e2539 4a3f59 64557a ff9b54 120d18 f2e9f5 1f1828 342b40 2a2235 4a3f59 f2e9f5",
		"1a1c2c 5d275d b13e53 ef7d57 ffcd75 a7f070 38b764 257179 29366f 3b5dc9 41a6f6 73eff7 f4f4f4 94b0c2 566c86 333c57", ""],
	"pocket": ["Pocket LCD", "pixel", "jersey",
		{"btn_style": "notch", "pixel": true, "bar": "lcd", "surface": "lcd", "pattern": "lcd", "border_w": 2, "charm": "art/blob"},
		"c3cf95 b8c58a 94a66b d4dfa8 a9b87c d0dba3 e2ebbd 2f5d3a 1f3a26 16291b a5b578 b8c58a aebd80 d0dba3 16291b",
		"0e2a33 0b242c 071a21 17505c 0c2f38 123a45 1b5a67 7ff5e0 4fd0c0 b9fff2 061820 0b242c 08202a 113844 a6fbec",
		"1f3a26 4c6b42 86a05c", "7ff5e0 2f9c93 155a63"],
	"arcade": ["Arcade Cabinet", "pixel_color", "jersey",
		{"btn_style": "notch", "pixel": true, "bar": "marquee", "surface": "arcade", "pattern": "stars", "border_w": 2, "charm": "art/joystick"},
		"fff3d9 ffe9bd ff8fb8 ffffff ffc2d6 ffffff fff07a e0218a 2a1a5e 2a1a5e 7fe3f2 fff3d9 fbe6c4 ffffff 2a1a5e",
		"17102e 120c26 0a0618 3a1a6b 1c1238 251a49 3c2879 ff3ea5 35e0ff fff6d6 080414 120c26 0d0820 201640 fff6d6",
		"2a1a5e ffd23f e0218a 18b5d8", "05020e ffd23f ff3ea5 35e0ff"],
	"blocks": ["Block World", "pixel_color", "galmuri11b",
		{"btn_style": "notch", "pixel": true, "bar": "turf", "surface": "stone", "pattern": "earth", "border_w": 2, "charm": "art/cube"},
		"b9b6ae a9a69e 7fb2ff e6e2d6 9fc6ff cfcbc0 e9e4d3 4f9a34 2b2a28 20201e 7fb2ff b9b6ae a39f96 dcd8cb 20201e",
		"3a3a42 303038 17171d 55555f 26262d 4a4a54 5f5f6b ff8a2b 0e0e12 f0efe9 1b1b21 303038 26262d 454550 f0efe9",
		"6cc04a 4f9a34 8a5a35 6f4527 a3714a", "ff8a2b e0501a 3c3c46 2c2c34 52525e"],
	"cafe": ["Pixel Café", "pixel_color", "galmuri11",
		{"btn_style": "notch", "pixel": true, "bar": "awning", "surface": "frame", "pattern": "gingham", "border_w": 2, "charm": "art/cup"},
		"fff6ea fdebd6 fbe3d3 fffdf8 f4d2c0 fff0de ffd9c9 c2573f 6b4230 4a2c20 f6e0cc fff3e4 fae6d2 fffaf2 4a2c20",
		"3a2720 33211b 241611 5a3d30 3a261e 4c342a 6a4838 ffb36b 1a0f0b fdeedd 211410 33211b 2b1b16 4a3329 fdeedd",
		"d9604a fff6ea", "a8442f f2d9bd"],
	"deck": ["Flight Deck", "pixel", "departure",
		{"btn_style": "outline", "pixel": true, "bar": "register", "surface": "crosses", "pattern": "crosses", "border_w": 1, "tab_style": "marks", "charm": "art/rocket"},
		"f1efe8 e9e6dd dedad0 faf8f2 d6d2c7 f8f6f0 ffe4d2 f0500a 2b2b28 1c1c1a e4e1d7 efece4 e9e6dd fbfaf6 1c1c1a",
		"101214 0c0e10 08090b 23272b 13161a 1a1d21 2b3036 ffb000 5c6268 f0ead8 0a0c0e 0e1012 0c0e10 1a1e22 f0ead8", "", ""],
	"matrix": ["Dot Matrix", "material", "geist_mono",
		{"btn_style": "pill", "bar": "dots", "surface": "dots", "pattern": "dotgrid", "border_w": 1, "hud_radius": 22, "btn_radius": 18, "tab_radius": 18, "charm": "art/smile"},
		"ffffff f4f4f4 ebebeb ffffff e0e0e0 f0f0f0 e2e2e2 e01010 c8c8c8 0a0a0a f2f2f2 fafafa f4f4f4 ffffff 0a0a0a",
		"0b0b0b 000000 000000 262626 121212 1b1b1b 2e2e2e ff2a2a 3a3a3a ffffff 000000 0b0b0b 060606 171717 ffffff", "", ""],
	"office": ["Office Days", "colorful_lucide", "default",
		{"btn_style": "menu", "bar": "sheen", "surface": "sheen", "pattern": "sky", "border_w": 1, "hud_radius": 4, "btn_radius": 2, "tab_radius": 5, "tab_style": "folder", "charm": "art/floppy", "shadow": 3},
		"dce8fb c5d9f7 9ebef5 fdfdff bcd3f8 e3edfc ffdf9e e8851a 3a5fa8 0d2247 8fb0ea d3e2fb c5d9f7 ffffff 0d2247",
		"3a3d42 2f3237 1c1e21 5a5f67 33363b 45494f 7a6231 ffb22e 15171a f2f2f2 232529 2f3237 2a2c30 484c53 f2f2f2", "", ""],
	"outrun": ["Outrun 1984", "neon_glow", "righteous",
		{"btn_style": "plate", "cut": true, "bar": "canopy", "surface": "chrome", "pattern": "skyline", "border_w": 2, "hud_radius": 10, "btn_radius": 6, "tab_radius": 8, "charm": "art/outrun_sun", "shadow": 8},
		"fce8f6 f8d2ee f2b4e4 fff4fc f6c6ec fce0f4 ffd2e4 e0218a 5a1e6e 2d1042 e8b8e6 f8d8f2 f2c4ea fff6fc 2d1042",
		"1d0c34 160828 110520 3b1462 200a38 2c104c 4a1b78 ff2e9c 2be8ff fff2fb 0c0318 160828 120622 260e42 fff2fb", "e0218a 0ea5c6 ffb02e 5a1e6e", "ff2e9c 2be8ff ffda4a 8a3ffc"],
	"hilma": ["Tempera Study", "solar", "literata",
		{"btn_style": "arch", "bar": "botanical_rule", "surface": "sacred_arc", "pattern": "hilma_diagrams", "border_w": 1, "hud_radius": 20, "btn_radius": 15, "tab_radius": 15, "charm": "art/vesica", "shadow": 4},
		"f7f2e9 f1e9dc e6dfeb fdfaf4 ece6ee f5efe8 f6e2d0 4c78a8 7c7288 2c2638 eae3d8 f6f0e6 eee7dd fdfbf7 2c2638",
		"232032 1c1a29 151320 342e4c 211d30 2c2640 423a5e e8bc78 82789e f4eee6 161422 1d1a2a 191726 2b263e f4eee6", "4c78a8 d89878 c4a8c8 e8cf82", "6c98c8 e6a686 c4a2d2 e8cb78"]
}

static var _built := {}
static var _made := {}


static func has(tid: String) -> bool:
	return LIST.has(tid)


static func base(tid: String) -> Dictionary:
	return _whole(tid, not tid in ["arcade", "matrix", "future", "outrun"])


## The other half, dark or light
static func variant(tid: String) -> Dictionary:
	return _whole(tid, tid in ["arcade", "matrix", "future", "outrun"])


static func _whole(tid: String, light: bool) -> Dictionary:
	var key := "%s|%s" % [tid, light]
	if _built.has(key):
		return _built[key]
	var e: Array = LIST[tid]
	var d := {"name": e[0], "is_light": light, "whimsy": "charm", "default_icon_set": e[1], "default_font": e[2], "hud_radius": 0, "btn_radius": 0, "tab_radius": 0, "more": tid}
	d.merge(e[3], true)
	var cols := str(e[4] if light else e[5]).split(" ")
	for i in ORDER.size():
		d[ORDER[i]] = "#" + cols[i] if ORDER[i] == "icon_hex" else Color.html(cols[i])
	var inks := str(e[6] if light or str(e[7]) == "" else e[7])
	d["inks"] = Array(inks.split(" ", false)).map(func(h: String) -> Color: return Color.html(h))
	var sh := int(e[3].get("shadow", 0))
	d["shadow_size"] = sh if sh > 0 else (1 if d.get("pixel", false) and int(d["border_w"]) > 1 or str(d["btn_style"]) == "bold" else 0)
	d["shadow_offset"] = Vector2(0, 2.0 + sh * 0.3) if sh > 0 else Vector2(3, 3)
	d["shadow_color"] = Color(0, 0, 0, (0.16 if light else 0.42) if sh > 0 else (0.28 if light else 0.5))
	if str(d["btn_style"]) == "bold":
		d["shadow_offset"] = Vector2(4, 4)
		d["shadow_color"] = d["border"]
	_built[key] = d
	return d


# ---------------------------------------------------------------- Pixels


## One pixel of the decoration, as large as those of the pixel icons.
static func px() -> float:
	var on: float = UiIcons.PixelIcon._density()
	return maxf(1.0, roundf(19.0 * on / 12.0)) / on


# A tile out of rows of letters, "." is empty. Each of its pixels covers whole pixels of the screen.
static func _tile(ci: Control, key: String, rows: Array, cols: Dictionary, r: Rect2, much := 1.0) -> void:
	var on: float = UiIcons.PixelIcon._density()
	var k := maxi(1, roundi(px() * on))
	var name := "%s|%d|%s" % [key, k, cols.hash()]
	if not _made.has(name):
		_made[name] = ImageTexture.create_from_image(_image(rows, cols, k))
	ci.draw_set_transform((r.position * on).round() / on, 0.0, Vector2.ONE / on)
	ci.draw_texture_rect(_made[name], Rect2(Vector2.ZERO, r.size * on), true, Color(1, 1, 1, much))
	ci.draw_set_transform(Vector2.ZERO)


static func _image(rows: Array, cols: Dictionary, k: int) -> Image:
	var w := str(rows[0]).length()
	var img := Image.create_empty(w, rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in w:
			var c: Variant = cols.get(str(rows[y])[x])
			if c is Color:
				img.set_pixel(x, y, c)
	if k > 1:
		img.resize(w * k, rows.size() * k, Image.INTERPOLATE_NEAREST)
	return img


# Grains that always fall the same way: rows of "a" with some "b" and "c" in them.
static func _grain(w: int, h: int, seed_: int, b := 0.16, c := 0.10) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var out := []
	for y in h:
		var s := ""
		for x in w:
			var v := rng.randf()
			s += "b" if v < b else ("c" if v < b + c else "a")
		out.append(s)
	return out


static func _svg(key: String, w: float, h: float, body: String, much := 1.0) -> Texture2D:
	var on: float = clampf(ceilf(UiIcons.PixelIcon._density()), 1.0, 3.0) * much
	var name := "%s|%.2f" % [key, on]
	if not _made.has(name):
		var img := Image.new()
		if img.load_svg_from_string("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%.1f\" height=\"%.1f\" viewBox=\"0 0 %.1f %.1f\">%s</svg>" % [w, h, w, h, body], on) != OK:
			return null
		_made[name] = ImageTexture.create_from_image(img)
	return _made[name]


# The tile is finer than it is large, so it is laid out in its own size.
static func _lay(ci: Control, t: Texture2D, w: float, r: Rect2, col := Color.WHITE) -> void:
	if t == null:
		return
	var f := w / t.get_width()
	ci.draw_set_transform(r.position, 0.0, Vector2.ONE * f)
	ci.draw_texture_rect(t, Rect2(Vector2.ZERO, r.size / f), true, col)
	ci.draw_set_transform(Vector2.ZERO)


static func _hx(c: Color) -> String:
	return "#" + Color(c, 1.0).to_html(false)


static func _shade(ci: Control, key: String, cols: PackedColorArray, r: Rect2, across := false) -> void:
	var name := "g|%s|%s|%s" % [key, across, var_to_str(cols).hash()]
	if not _made.has(name):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array(range(cols.size()).map(func(i: int) -> float: return i / maxf(1.0, cols.size() - 1.0)))
		g.colors = cols
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 128 if across else 2
		t.height = 2 if across else 128
		t.fill_from = Vector2.ZERO
		t.fill_to = Vector2(1, 0) if across else Vector2(0, 1)
		_made[name] = t
	ci.draw_texture_rect(_made[name], r, false)


# ---------------------------------------------------------------- Tab bar

const TURF := ["..g.....g......g..g.....", "ggGggggggGgggggGgggggGgg", "gGggGgggGgggGggggGggGggG", "GdGGGdGGGGdGGGdGGGGdGGGd", "dddcdddedddddddcddddeddd", "ddeddddddddcdddddddddddc", "cdddddcdddddddeddddcdddd", "dddddddddeddddddddcddddd"]
const LAVA := ["........................", "..e.......e.....e.......", "dddddcddddddddddddcddddd", "ddeddddddcdddddeddddddcd", "cddddgddddddddddddgddddd", "dGgddGgdddcdgddddGgdddgd", "gGGgGGGgdddgGgddgGGggGGg", "GgGGgGGGgGgGGGggGgGGGgGG"]


## True when it drew the bar.
static func bar(ci: Control, pal: Dictionary) -> bool:
	if not pal.has("more"):
		return false
	var w := ci.size.x
	var h := ci.size.y
	var line := Color(pal["border"], 1.0)
	var acc := Color(pal["accent"], 1.0)
	var light := bool(pal.get("is_light", false))
	var ink: Array = pal["inks"]
	var u := px()
	match str(pal.get("bar", "")):
		"swatches":
			ci.draw_rect(Rect2(0, h - u * 4.0, w, u * 4.0), line)
			var cell := u * 7.0
			for i in ceili(w / cell):
				var c: Color = ink[i % ink.size()]
				ci.draw_rect(Rect2(i * cell, h - u * 3.0, cell - u, u * 2.0), c)
				ci.draw_rect(Rect2(i * cell, h - u * 3.0, u, u), c.lightened(0.45))
		"lcd":
			_grid_lcd(ci, Rect2(0, 0, w, h), line, 0.10)
			ci.draw_rect(Rect2(0, h - u * 2.0, w, u), line)
			for i in ceili(w / (u * 4.0)):
				if i % 9 != 8:
					ci.draw_rect(Rect2(i * u * 4.0, h - u * 4.0, u * 3.0, u), Color(line, 0.75 if i % 9 < 5 else 0.25))
		"marquee":
			var top := h - u * 6.0
			ci.draw_rect(Rect2(0, top, w, u * 6.0), ink[0])
			ci.draw_rect(Rect2(0, top, w, u), ink[2])
			ci.draw_rect(Rect2(0, h - u, w, u), ink[3])
			for i in ceili(w / (u * 5.0)):
				var c: Color = ink[1] if i % 2 == 0 else (ink[1] as Color).darkened(0.55)
				ci.draw_rect(Rect2(u * 1.0 + i * u * 5.0, top + u * 2.0, u * 2.0, u * 2.0), c)
				if i % 2 == 0:
					ci.draw_rect(Rect2(u * 1.0 + i * u * 5.0, top + u * 2.0, u, u), Color.WHITE)
		"turf":
			var cols := {"g": ink[0], "G": ink[1], "d": ink[2], "c": ink[3], "e": ink[4]}
			_tile(ci, "turf" + str(light), TURF if light else LAVA, cols, Rect2(0, h - u * 8.0, w, u * 8.0))
		"awning":
			var cols := {"a": ink[0], "b": ink[1]}
			var low := {"a": (ink[0] as Color).darkened(0.2), "b": (ink[1] as Color).darkened(0.12)}
			ci.draw_rect(Rect2(0, h - u * 6.0, w, u), line)
			_tile(ci, "awn", ["aaaaaabbbbbb"], cols, Rect2(0, h - u * 5.0, w, u * 3.0))
			_tile(ci, "awn2", ["aaaaaabbbbbb"], low, Rect2(0, h - u * 2.0, w, u))
			_tile(ci, "awn3", [".aaaa..bbbb."], low, Rect2(0, h - u, w, u))
		"register":
			ci.draw_rect(Rect2(0, h - 1, w, 1), line)
			for i in ceili(w / 8.0):
				var long := i % 10 == 0
				ci.draw_rect(Rect2(i * 8.0, h - (7.0 if long else 4.0), 1, 7.0 if long else 4.0), Color(line, 0.9 if long else 0.45))
			ci.draw_rect(Rect2(0, h - 4, 56, 4), acc)
		"dots":
			var gap := 7.0
			for row in 4:
				var a := [0.5, 0.26, 0.13, 0.06][row] as float
				for i in ceili(w / gap):
					var hot := row == 0 and i % 23 < 3
					ci.draw_circle(Vector2(gap * 0.5 + i * gap, h - 4.0 - row * gap), 1.9, acc if hot else Color(pal["text"], a), true, -1.0, true)
		"sheen":
			var t := Color(pal["tab_bg"], 1.0)
			_shade(ci, "sheen", [t.lightened(0.42 if light else 0.2), t.lightened(0.18 if light else 0.09), t, t.darkened(0.08)], Rect2(0, 0, w, h))
			ci.draw_rect(Rect2(0, h - 2, w, 1), t.darkened(0.35))
			ci.draw_rect(Rect2(0, h - 1, w, 1), t.lightened(0.5 if light else 0.25))
		"poster":
			ci.draw_rect(Rect2(0, h - 2, w, 2), line)
			for i in 3:
				ci.draw_rect(Rect2(w * 0.5 - 30.0 + i * 20.0, h - 4, 20, 4), ink[i])
		"canopy":
			# Polished, like the side of a ship
			var t := Color(pal["tab_bg"], 1.0)
			_shade(ci, "canopy", [t.lightened(0.34 if light else 0.13), t.lightened(0.12 if light else 0.04), t, t.darkened(0.05), t.lightened(0.10 if light else 0.03)], Rect2(0, 0, w, h))
			_shade(ci, "canopyline", [Color(acc, 0.0), Color(acc, 0.75), Color(ink[1], 0.9), Color(acc, 0.0)], Rect2(w * 0.3, h - 1.5, w * 0.6, 1.5), true)
		"panel":
			var t := Color(pal["tab_bg"], 1.0)
			ci.draw_rect(Rect2(0, 0, w, 1), t.lightened(0.5 if light else 0.12))
			ci.draw_rect(Rect2(0, h - 2, w, 1), t.darkened(0.28))
			ci.draw_rect(Rect2(0, h - 1, w, 1), t.lightened(0.45 if light else 0.10))
			for i in 3:
				ci.draw_rect(Rect2(0, h - 11 + i * 3.0, 64.0 - i * 8.0, 2), ink[i])
		"bokashi":
			# The band of blue that prints have at the top, fading out downwards
			_shade(ci, "bokbar", [Color(ink[0], 0.30 if light else 0.34), Color(ink[0], 0.10), Color(ink[0], 0.0)], Rect2(0, 0, w, h))
			ci.draw_rect(Rect2(0, h - 1, w, 1), Color(line, 0.55))
		"botanical_rule":
			ci.draw_rect(Rect2(0, h - 1, w, 1), Color(acc, 0.38))
			for i in ceili(w / 120.0):
				ci.draw_circle(Vector2(i * 120.0 + 60.0, h - 1.5), 1.8, Color(acc, 0.55), true, -1.0, true)
		"gallery_rule":
			ci.draw_rect(Rect2(0, h - 1, w, 1), Color(line, 0.34))
			ci.draw_rect(Rect2(0, h - 2, minf(56.0, w * 0.14), 2), Color(acc, 0.85))
		_:
			return false
	return true


static func _wave(ci: Control, r: Rect2, ink: Array) -> void:
	var n := ceili(r.size.x / 4.0)
	for i in n:
		var t := i * 0.37
		var a := absf(sin(t) * 0.5 + sin(t * 2.7 + 1.0) * 0.3 + sin(t * 0.31) * 0.45)
		var c: Color = ink[int(i / 46.0) % ink.size()]
		ci.draw_rect(Rect2(r.position.x + i * 4.0, r.get_center().y - a * r.size.y * 0.42, 2, maxf(2.0, a * r.size.y * 0.84)), Color(c, 0.17))


static func _quarters(ink: Array, s: float, n: int) -> String:
	var out := ""
	var kinds := [[0, 2, 0], [1, 0, 1], [3, 1, 4], [2, 3, 2], [4, 0, 0], [0, 4, 3], [1, 2, 4], [2, 1, 1]]
	for i in n:
		var k: Array = kinds[i % kinds.size()]
		var x := i * s
		out += "<rect x=\"%.2f\" width=\"%.2f\" height=\"%.2f\" fill=\"%s\"/>" % [x, s + 0.2, s, _hx(ink[k[0]])]
		var f := _hx(ink[k[1]] if k[1] != k[0] else ink[3])
		match int(k[2]):
			0: out += "<path d=\"M%.2f 0A%.2f %.2f 0 0 1 %.2f %.2fH%.2fz\" fill=\"%s\"/>" % [x, s, s, x + s, s, x, f]
			1: out += "<circle cx=\"%.2f\" cy=\"%.2f\" r=\"%.2f\" fill=\"%s\"/>" % [x + s * 0.5, s * 0.5, s * 0.34, f]
			2: out += "<path d=\"M%.2f %.2fA%.2f %.2f 0 0 1 %.2f 0V%.2fz\" fill=\"%s\"/>" % [x, s, s, s, x + s, s, f]
			3: out += "<path d=\"M%.2f 0H%.2fL%.2f %.2fz\" fill=\"%s\"/>" % [x, x + s, x, s, f]
			4: out += "<path d=\"M%.2f %.2fA%.2f %.2f 0 0 1 %.2f %.2fz\" fill=\"%s\"/>" % [x, s, s * 0.5, s * 0.5, x + s, s, f]
	return out


static func _grid_lcd(ci: Control, r: Rect2, c: Color, a: float) -> void:
	_tile(ci, "lcd%.2f" % a, ["aa", "a."], {"a": Color(c, a)}, r)


# ---------------------------------------------------------------- Windows and toolbars


static func surface(ci: Control, pal: Dictionary, is_bar: bool, r: Rect2, much: float) -> bool:
	if not pal.has("more"):
		return false
	var light := bool(pal.get("is_light", false))
	var win := Color(pal["hud_bg"], 1.0)
	var line := Color(pal["border"], 1.0)
	var acc := Color(pal["accent"], 1.0)
	var ink: Array = pal["inks"]
	var u := px()
	var w := r.size.x
	var h := r.size.y
	# On the small bars in the corners these would only look like stray lines.
	if is_bar and h < 70.0 and str(pal.get("surface", "")) in ["crosses", "crayon", "sprinkles", "hull", "chrome"]:
		return true
	match str(pal.get("surface", "")):
		"frame":
			_bevel(ci, r, u, win.lightened(0.5 if light else 0.18), win.darkened(0.16 if light else 0.28), much)
		"lcd":
			_grid_lcd(ci, r, line, 0.07 * much)
			_bevel(ci, r, u, Color(line, 0.12), Color(line, 0.35), much)
		"arcade":
			_tile(ci, "arc", ["a", "."], {"a": Color(0, 0, 0, 0.05 if light else 0.22)}, r, much)
			ci.draw_rect(Rect2(r.position, Vector2(w, u)), Color(ink[2], much))
			ci.draw_rect(Rect2(r.position, Vector2(u, h)), Color(ink[2], much))
		"stone":
			var g := _grain(24, 24, 7)
			_tile(ci, "stone" + str(light), g, {"b": Color(1, 1, 1, 0.13 if light else 0.05), "c": Color(0, 0, 0, 0.09 if light else 0.16)}, r, much)
			_bevel(ci, r, u, win.lightened(0.5 if light else 0.2), win.darkened(0.3), much)
		"crosses":
			var c := Color(line, 0.8 * much)
			for p: Vector2 in [Vector2(7, 7), Vector2(w - 7, 7), Vector2(7, h - 7), Vector2(w - 7, h - 7)]:
				var q := (r.position + p).round()
				ci.draw_rect(Rect2(q - Vector2(3, 0), Vector2(7, 1)), c)
				ci.draw_rect(Rect2(q - Vector2(0, 3), Vector2(1, 7)), c)
			ci.draw_rect(Rect2(r.position + Vector2(22, 0), Vector2(minf(46.0, w * 0.2), 3)), Color(acc, much))
			if not is_bar:
				for i in floori((h - 40.0) / 8.0):
					ci.draw_rect(Rect2(r.end.x - (6.0 if i % 5 == 0 else 3.0), r.position.y + 20.0 + i * 8.0, 6, 1), Color(line, 0.4 * much))
		"dots":
			var t := _svg("sdots" + _hx(pal["text"]), 8, 8, "<circle cx=\"4\" cy=\"4\" r=\"1\" fill=\"%s\" fill-opacity=\".10\"/>" % _hx(pal["text"]))
			_lay(ci, t, 8.0, r.grow(-6.0), Color(1, 1, 1, much))
		"sheen":
			var rad := float(pal.get("hud_radius", 4))
			_shade(ci, "ssheen", [Color(1, 1, 1, 0.75 if light else 0.14), Color(1, 1, 1, 0.12 if light else 0.03), Color(0, 0, 0, 0.05)], Rect2(r.position.x + 1, r.position.y + rad * 0.5, w - 2, minf(h - rad, 62.0) if not is_bar else h - rad))
			if not is_bar:
				var head := Color(pal["tab_bg"], 1.0)
				ci.draw_rect(Rect2(r.position + Vector2(rad, 0), Vector2(w - rad * 2.0, 3)), head.darkened(0.12))
		"ruled":
			if not is_bar:
				_lay(ci, _svg("ruled" + _hx(line), 40, 24, "<path d=\"M0 23.500h40\" stroke=\"%s\" stroke-opacity=\".13\"/>" % _hx(line)), 40.0, r, Color(1, 1, 1, much))
				ci.draw_rect(Rect2(r.position + Vector2(7, 0), Vector2(1, h)), Color(acc, 0.45 * much))
			else:
				for i in 2:
					ci.draw_circle(r.position + Vector2(5, h * (0.32 + i * 0.36)), 2.6, Color(0, 0, 0, 0.32 * much), true, -1.0, true)
		"hull":
			var c := Color(line, 0.45 * much)
			for p: Vector2 in [Vector2(w - 9, 9), Vector2(9, h - 9)]:
				ci.draw_circle(r.position + p, 2.6, c, true, -1.0, true)
				ci.draw_line(r.position + p - Vector2(1.6, 1.6), r.position + p + Vector2(1.6, 1.6), Color(win, 1.0), 1.0, true)
			ci.draw_line(r.position + Vector2(3, 19), r.position + Vector2(19, 3), Color(acc, much), 2.0, true)
			ci.draw_line(r.end - Vector2(3, 19), r.end - Vector2(19, 3), Color(acc, much), 2.0, true)
			if not is_bar:
				_lay(ci, _svg("hz" + _hx(acc), 10, 5, "<path d=\"M0 5L5 0H9L4 5z\" fill=\"%s\"/>" % _hx(acc)), 10.0, Rect2(r.end.x - 86, r.position.y + 4, 60, 5), Color(1, 1, 1, 0.9 * much))
				ci.draw_rect(Rect2(r.position + Vector2(24, 4), Vector2(w * 0.3, 1)), c)
		"chrome":
			_shade(ci, "chr", [Color(1, 1, 1, 0.42 if light else 0.07), Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.0)], Rect2(r.position + Vector2(9, 1), Vector2(w - 18, minf(h * 0.6, 56.0))))
		"hatch":
			var g := minf(34.0, h * 0.25)
			for i in floori(g * 2.0 / 6.0):
				var d := 8.0 + i * 6.0
				var long := (d + 3.0 * sin(i * 2.1)) * (1.0 - i * 6.0 / (g * 2.4))
				ci.draw_line(r.end + Vector2(-d, -5), r.end + Vector2(-d + long * 0.5, -5 - long * 0.5), Color(line, 0.20 * much), 0.8, true)
		"poster":
			if not is_bar:
				for i in 3:
					ci.draw_rect(Rect2(r.position + Vector2(i * 26.0, 0), Vector2(26, 3)), Color(ink[i], much))
		"molded":
			ci.draw_rect(Rect2(r.position + Vector2(8, 0), Vector2(w - 16, 1)), Color(1, 1, 1, (0.6 if light else 0.08) * much))
			if not is_bar:
				for i in 3:
					ci.draw_rect(Rect2(r.end.x - 40.0, r.position.y + 7 + i * 3.0, 28.0, 1), Color(line, 0.45 * much))
		"gloss":
			var a := (0.5 if light else 0.05) * much
			ci.draw_set_transform(r.position)
			var g := minf(h, 220.0)
			ci.draw_colored_polygon([Vector2(w * 0.62, 1), Vector2(w * 0.78, 1), Vector2(w * 0.78 - g * 0.5, g - 1), Vector2(w * 0.62 - g * 0.5, g - 1)] if w * 0.62 > g * 0.5 else [Vector2(2, 1), Vector2(6, 1), Vector2(6, 4)], Color(0.86, 0.93, 0.97, a) if light else Color(1, 1, 1, a))
			ci.draw_set_transform(Vector2.ZERO)
		"bokashi":
			_shade(ci, "bok" + _hx(ink[0]) + str(light), [Color(ink[0], (0.10 if light else 0.20) * much), Color(ink[0], 0.0)], Rect2(r.position, Vector2(w, minf(h, 34.0))))
		"sacred_arc":
			# Pastel concentric half-arcs along the top edge
			var a_svg := _svg("sarc" + _hx(acc), 96, 26, "<path d=\"M8 26A40 40 0 0 1 88 26\" fill=\"none\" stroke=\"#4c78a8\" stroke-opacity=\".28\" stroke-width=\"1.2\"/><path d=\"M22 26A26 26 0 0 1 74 26\" fill=\"none\" stroke=\"#d89878\" stroke-opacity=\".32\" stroke-width=\"1.2\"/><circle cx=\"48\" cy=\"24\" r=\"4\" fill=\"#e8cf82\" fill-opacity=\".45\"/>")
			if a_svg != null and w > 100.0:
				ci.draw_texture_rect(a_svg, Rect2(Vector2(r.get_center().x - 48.0, r.position.y + 1), Vector2(96, 26)), false, Color(1, 1, 1, much))
			ci.draw_rect(Rect2(r.position + Vector2(20, 0), Vector2(maxf(0.0, w - 40), 1)), Color(acc, 0.28 * much))
		_:
			return false
	return true


static func _bevel(ci: Control, r: Rect2, u: float, hi: Color, lo: Color, much: float) -> void:
	hi.a *= much
	lo.a *= much
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, u)), hi)
	ci.draw_rect(Rect2(r.position + Vector2(0, u), Vector2(u, r.size.y - u)), hi)
	ci.draw_rect(Rect2(r.position + Vector2(u, r.size.y - u), Vector2(r.size.x - u, u)), lo)
	ci.draw_rect(Rect2(r.position + Vector2(r.size.x - u, u), Vector2(u, r.size.y - u * 2.0)), lo)


# ---------------------------------------------------------------- Note browser


## A tile for the background, or null when this is not a theme of this file.
static func pattern(pal: Dictionary) -> Texture2D:
	if not pal.has("more"):
		return null
	var light := bool(pal.get("is_light", false))
	var bg := Color(pal["browser_bg"], 1.0)
	var tx := _hx(pal["text"])
	var ink: Array = pal["inks"]
	var key := "pat|%s|%s|%s" % [pal["pattern"], bg.to_html(), Color(pal["accent"]).to_html()]
	if _made.has(key):
		return _made[key]
	var rows := []
	var cols := {}
	match str(pal["pattern"]):
		"checker":
			rows = ["aaaabbbb", "aaaabbbb", "aaaabbbb", "aaaabbbb", "bbbbaaaa", "bbbbaaaa", "bbbbaaaa", "bbbbaaaa"]
			cols = {"a": Color(1, 1, 1, 0.05), "b": Color(0, 0, 0, 0.05)}
		"lcd":
			rows = ["aaa", "a..", "a.."]
			cols = {"a": Color(pal["border"], 0.10)}
		"stars":
			rows = ["a...............b...", "....................", "......c.............", "....................", "..............a.....", "...b................", "....................", ".........d.........c", "........ddd.........", ".........d..........", "....................", ".a...............b..", "....................", "............c.......", "....................", "......a............."]
			cols = {"a": Color(pal["text"], 0.55), "b": Color(ink[3], 0.7), "c": Color(ink[2], 0.7), "d": Color(ink[1], 0.8)} if not light else {"a": Color(1, 1, 1, 0.8), "b": Color(1, 1, 1, 0.5), "c": Color(1, 1, 1, 0.5), "d": Color(ink[1], 0.9)}
		"earth":
			if light:
				rows = ["................................", "......wwwwww....................", "....wwwwwwwwww..........wwww....", "....wwwwwwwwwwww......wwwwwwww..", "......wwwwwwwwww......wwwwwwww..", "................................", "................................", "................................", "................................", "..............wwwwwwww..........", "............wwwwwwwwwwww........", "............wwwwwwwwwwww........", "................................", "................................"]
				cols = {"w": Color(1, 1, 1, 0.42)}
			else:
				rows = _grain(32, 32, 11)
				cols = {"a": Color(0, 0, 0, 0), "b": Color(1, 1, 1, 0.035), "c": Color(0, 0, 0, 0.22)}
		"gingham":
			rows = ["aaaabbbb", "aaaabbbb", "aaaabbbb", "aaaabbbb", "bbbbcccc", "bbbbcccc", "bbbbcccc", "bbbbcccc"]
			cols = {"a": Color(ink[0], 0.20), "b": Color(ink[0], 0.10), "c": Color(0, 0, 0, 0)}
	if not rows.is_empty():
		_made[key] = ImageTexture.create_from_image(_image(rows, cols, maxi(2, roundi(px()))))
		return _made[key]
	var w := 100.0
	var h := 100.0
	var s := ""
	match str(pal["pattern"]):
		"crosses":
			w = 64.0
			h = 64.0
			s = "<path d=\"M32 28v9M27.500 32.500h9\" stroke=\"%s\" stroke-opacity=\".32\"/><path d=\"M0 .5h64M.5 0v64\" stroke=\"%s\" stroke-opacity=\".06\"/>" % [tx, tx]
		"dotgrid":
			w = 14.0
			h = 14.0
			s = "<circle cx=\"7\" cy=\"7\" r=\"1.500\" fill=\"%s\" fill-opacity=\"%s\"/>" % [tx, ".14" if light else ".17"]
		"sky":
			w = 260.0
			h = 170.0
			s = "<g fill=\"#ffffff\" fill-opacity=\"%s\"><path d=\"M40 60c-14 0-14-18 0-19 4-16 30-16 34 0 14-4 24 8 14 19z\"/><path d=\"M150 130c-10 0-10-13 0-14 3-12 22-12 25 0 10-3 18 6 10 14z\"/><path d=\"M196 48c-7 0-7-9 0-10 2-8 15-8 17 0 7-2 12 4 7 10z\"/></g>" % (".30" if light else ".035")
		"desk":
			w = 240.0
			h = 48.0
			s = "<g fill=\"none\" stroke=\"%s\" stroke-opacity=\".10\"><path d=\"M0 .5h240M0 24.500h240\"/><path d=\"M0 10c40-4 70 5 120 1s80-4 120-1M0 17c50 3 90-3 130 0s70 2 110 0M0 34c60-4 80 6 130 2s70-5 110-2M0 42c40 2 100-2 150 0s60 1 90 0\" stroke-opacity=\".06\"/><path d=\"M80.500 0v24M200.500 24v24\"/></g>" % _hx(Color.BLACK)
		"hex":
			w = 48.0
			h = 83.14
			s = "<path d=\"M24 0L48 13.860V41.570L24 55.430 0 41.570V13.860zM0 41.570V13.860M24 55.430V83.140\" fill=\"none\" stroke=\"%s\" stroke-opacity=\".09\" stroke-width=\"1.200\"/>" % tx
		"shapes":
			w = 360.0
			h = 180.0
			var low := _hx(bg.darkened(0.045) if light else bg.lightened(0.035))
			s = "<g fill=\"%s\"><path d=\"M0 0A90 90 0 0 1 90 90H0z\"/><circle cx=\"225\" cy=\"135\" r=\"34\"/><path d=\"M270 90A90 90 0 0 1 360 0V90z\"/><path d=\"M90 180L180 90V180z\"/></g>" % low
		"vents":
			w = 220.0
			h = 180.0
			s = "<g fill=\"%s\">" % _hx(bg.darkened(0.06) if light else bg.lightened(0.05))
			for i in 7:
				s += "<rect x=\"132\" y=\"%d\" width=\"64\" height=\"3\" rx=\"1.500\"/>" % (24 + i * 8)
			s += "</g><path d=\"M0 .5h220M.5 0v180\" stroke=\"%s\" stroke-opacity=\".05\"/>" % tx
		"dunes":
			w = 520.0
			h = 340.0
			var st := "stroke=\"%s\" stroke-opacity=\".16\" stroke-width=\"1.100\" stroke-linecap=\"round\" fill=\"none\"" % tx
			s = "<path d=\"M0 250c90-30 180-26 270-4s170 8 250-10M0 296c110-22 200 10 300-4s140-16 220-8\" %s/>" % st
			for i in 9:
				s += "<path d=\"M%d %.1fl%d 4\" %s/>" % [i * 58 + 14, 262.0 + 8.0 * sin(i * 1.1), 10 + i % 4 * 4, st]
			s += "<g transform=\"translate(392 110)\"><path d=\"M0 0l14-8 18 4 7 10-13 10-20-2z\" fill=\"%s\" fill-opacity=\".35\"/><path d=\"M0 0l14-8 18 4 7 10-13 10-20-2z\" %s/></g>" % [_hx(ink[0]), st]
		"skyline":
			w = 640.0
			h = 360.0
			for k in 3:
				var top := 190.0 + k * 50.0
				s += "<g fill=\"%s\">" % _hx(bg.darkened(0.022 + 0.022 * k) if light else bg.lightened(0.014 + 0.014 * k))
				for i in 8:
					var tall := 34.0 + 74.0 * absf(sin(i * 2.7 + k * 1.9))
					var wide := 26.0 + 30.0 * absf(sin(i * 1.3 + k))
					s += "<path d=\"M%.0f 360V%.0fq0-%.0f %.0f-%.0fq%.0f 0 %.0f %.0fV360z\"/>" % [i * 80.0 + k * 17.0, top - tall + wide, wide, wide * 0.5, wide, wide * 0.5, wide * 0.5, wide]
				s += "<rect y=\"%.0f\" width=\"640\" height=\"200\"/></g>" % (top + 24.0)
		"smudge":
			w = 300.0
			h = 220.0
			s = "<g fill=\"none\" stroke-linecap=\"round\" stroke-opacity=\"%s\"><path d=\"M30 60c40-18 70 14 120-6\" stroke=\"%s\" stroke-width=\"9\"/><path d=\"M180 150c30 10 60-12 96 2\" stroke=\"%s\" stroke-width=\"12\"/><path d=\"M40 180c20-8 40 6 66-2\" stroke=\"%s\" stroke-width=\"7\"/></g>" % [".06" if light else ".07", _hx(ink[1]), _hx(ink[0]), _hx(ink[2])]
		"edo_seigaiha":
			w = 100.0
			h = 50.0
			var ex := _hx(pal["text"])
			s = "<g fill=\"none\" stroke=\"%s\" stroke-opacity=\".075\" stroke-width=\"1\"><circle cx=\"50\" cy=\"50\" r=\"46\"/><circle cx=\"50\" cy=\"50\" r=\"34\"/><circle cx=\"50\" cy=\"50\" r=\"22\"/><circle cx=\"0\" cy=\"50\" r=\"46\"/><circle cx=\"0\" cy=\"50\" r=\"34\"/><circle cx=\"0\" cy=\"50\" r=\"22\"/><circle cx=\"100\" cy=\"50\" r=\"46\"/><circle cx=\"100\" cy=\"50\" r=\"34\"/><circle cx=\"100\" cy=\"50\" r=\"22\"/></g>" % ex
		"hilma_diagrams":
			w = 180.0
			h = 180.0
			var hfx := _hx(pal["text"])
			s = "<g fill=\"none\" stroke=\"%s\" stroke-opacity=\".065\" stroke-width=\"1\"><circle cx=\"90\" cy=\"90\" r=\"58\"/><circle cx=\"90\" cy=\"90\" r=\"34\"/><path d=\"M90 18v144M18 90h144\" stroke-opacity=\".04\"/><path d=\"M48 90A42 42 0 0 1 132 90\" stroke=\"#4c78a8\" stroke-opacity=\".08\" stroke-width=\"1.4\"/></g>" % hfx
		_:
			return null
	var img := Image.new()
	if img.load_svg_from_string("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%.2f\" height=\"%.2f\" viewBox=\"0 0 %.2f %.2f\">%s</svg>" % [w, h, w, h, s], 1.0) != OK:
		return null
	_made[key] = ImageTexture.create_from_image(img)
	return _made[key]


# ---------------------------------------------------------------- The picture in the corner

const PIX := {
	"brush": ["..........oo", ".........oYYo", "........oYyYo", ".......oYyYo.", "......oWWYo..", ".....oWGgo...", "....oRRgo....", "...oRPRo.....", "..oRPRo......", "..oRRo.......", ".obbo........", "obo.........."],
	"blob": ["....aaaaa....", "..aaaaaaaaa..", ".aaaaaaaaaaa.", ".aa.aaaaa.aa.", "aaa.aaaaa.aaa", "aaaaaaaaaaaaa", "aaaa.aaa.aaaa", "aaaaa...aaaaa", ".aaaaaaaaaaa.", "..aa.....aa..", ".aaa.....aaa."],
	"joystick": ["....oooo.....", "...oRRRRo....", "...oRPRRo....", "...oRRRRo....", "....oooo.....", ".....oGo.....", ".....oGo.....", ".....oGo.....", "..ooooooooo..", ".oBBBBBBYYBo.", "oBBbBBBBYYBBo", "oBBBBBBBBBBBo", "ooooooooooooo"],
	"cube": [".....ggg.....", "...ggGGGgg...", ".ggGGgGGGGgg.", "ggGGGGGGgGGgg", "dgggGGGGGgggD", "dddgggGgggDDD", "dcdddggggDDCD", "dddcdddDDDDDD", "ddddddeDDCDDD", ".cddddeDDDDC.", "...dddeDDD...", ".....deD....."],
	"cup": ["...s...s.....", "....s...s....", "...s...s.....", ".............", "oooooooooo...", "oWWWWWWWWooo.", "oWPWWPWWWo.o.", "oWPPPPWWWo.o.", "oWWPPWWWWooo.", "oWWWWWWWWo...", ".oWWWWWWo....", "..oooooo.....", ".oCCCCCCCo..."],
	"rocket": ["......a......", ".....aaa.....", "....aa.aa....", "....aa.aa....", "....aaaaa....", "...aaaaaaa...", "..aaaaaaaaa..", ".aaaaaaaaaaa.", ".aa.aaaaa.aa.", "....R.R.R....", "...R..R..R..."],
	"floppy": ["ooooooooooo..", "oBBwwwwwBbBo.", "oBBwwwbwBBBo.", "oBBwwwbwBBBo.", "oBBBBBBBBBBo.", "oBWWWWWWWWBo.", "oBWggggggWBo.", "oBWWWWWWWWBo.", "oBWgggggWWBo.", "oBWWWWWWWWBo.", "oooooooooooo."]
}
const INKS := {
	"o": "1a1c2c", "W": "f4f4f4", "w": "c8d2dc", "G": "94b0c2", "g": "566c86", "R": "d9532c", "P": "ff9e80", "Y": "ffcd75", "y": "ef9a4a", "b": "333c57", "B": "3b5dc9", "s": "b8a89c", "C": "c2573f"
}


static func charm(pal: Dictionary, size_px: int) -> Texture2D:
	var want := str(pal.get("charm", "")).trim_prefix("art/")
	var ink: Array = pal.get("inks", [])
	var key := "charm|%s|%d|%s|%s" % [want, size_px, Color(pal["text"]).to_html(), Color(pal["accent"]).to_html()]
	if _made.has(key):
		return _made[key]
	if PIX.has(want):
		var cols := {}
		for k: String in INKS:
			cols[k] = Color.html(INKS[k])
		cols["a"] = pal["text"]
		if want == "cube":
			cols = {"g": ink[0], "G": (ink[0] as Color).lightened(0.18), "d": ink[2], "c": ink[3], "e": (ink[2] as Color).darkened(0.35), "D": (ink[2] as Color).darkened(0.22), "C": (ink[3] as Color).darkened(0.2)}
		elif want == "rocket":
			cols["R"] = pal["accent"]
		elif want == "joystick":
			cols["o"] = pal["border"] if bool(pal.get("is_light", false)) else Color.html("05020e")
			cols["R"] = pal["accent"]
			cols["P"] = Color(pal["accent"]).lightened(0.5)
			cols["Y"] = ink[1]
			cols["B"] = Color.html("5a43b5")
			cols["b"] = Color.html("8b74e8")
		elif want == "cup":
			cols["P"] = pal["accent"]
			cols["o"] = pal["border"] if bool(pal.get("is_light", false)) else Color.html("fdeedd")
			cols["W"] = Color.html("fffaf2") if bool(pal.get("is_light", false)) else Color.html("6a4838")
		_made[key] = ImageTexture.create_from_image(_image(PIX[want], cols, maxi(1, roundi(float(size_px) / str(PIX[want][0]).length()))))
		return _made[key]
	var tx := _hx(pal["text"])
	var acc := _hx(pal["accent"])
	var win := _hx(pal["hud_bg"])
	var s := ""
	var w := 60.0
	var h := 60.0
	match want:
		"smile":
			var dots := ["..#####..", ".#.....#.", "#..#.#..#", "#..#.#..#", "#.......#", "#.#...#.#", "#..###..#", ".#.....#.", "..#####.."]
			for y in 9:
				for x in 9:
					var on: bool = dots[y][x] == "#"
					var hot: bool = y in [2, 3] and on and x in [3, 5]
					s += "<circle cx=\"%.1f\" cy=\"%.1f\" r=\"2.500\" fill=\"%s\" fill-opacity=\"%s\"/>" % [x * 6.4 + 4.4, y * 6.4 + 4.4, acc if hot else tx, "1" if on else ".13"]
		"key":
			s = "<circle cx=\"30\" cy=\"33\" r=\"25\" fill=\"#000\" fill-opacity=\".3\"/><circle cx=\"30\" cy=\"29\" r=\"25\" fill=\"#c9c4b8\"/><circle cx=\"30\" cy=\"29\" r=\"21\" fill=\"#1f1b16\"/><path d=\"M21 40h7M32 40h7M24.500 40L30 18.500 35.500 40M26.300 33h7.400\" fill=\"none\" stroke=\"#f4e6c5\" stroke-width=\"2.600\"/><path d=\"M13 20a20 20 0 0 1 12-10\" fill=\"none\" stroke=\"#fff\" stroke-opacity=\".35\" stroke-width=\"3\" stroke-linecap=\"round\"/>"
		"badge":
			s = "<path d=\"M12 4H56V44L46 56H4V14z\" fill=\"%s\"/><path d=\"M4 47h13L8 56H4zM24 47h9l-9 9h-9zM40 47h9l-3 9H31z\" fill=\"#14181b\" fill-opacity=\".9\"/><path d=\"M14 16h13v22H14zM18.500 20.500v13h4v-13zM32 16h17v7l-8 15h-5.500l8-15.500V20.500H32z\" fill=\"#14181b\" fill-rule=\"evenodd\"/>" % acc
		"city":
			var night := not bool(pal.get("is_light", false))
			s = "<defs><linearGradient id=\"g\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"%s\"/><stop offset=\"1\" stop-color=\"%s\"/></linearGradient></defs><rect x=\"3\" y=\"8\" width=\"54\" height=\"44\" rx=\"10\" fill=\"url(#g)\"/><circle cx=\"40\" cy=\"33\" r=\"8\" fill=\"#fff0d8\" fill-opacity=\".85\"/><path d=\"M3 40V30q4-6 8 0v-8q5-10 10 0v14q3-4 6 0v4h30v2q0 10-10 10H13Q3 52 3 42z\" fill=\"%s\"/>" % ["#1d2f42" if night else "#8fb3c2", "#f08a5a" if night else "#f6c9a4", "#121c28" if night else "#33475a"]
		"readout":
			s = "<rect x=\"3\" y=\"9\" width=\"54\" height=\"42\" rx=\"6\" fill=\"%s\"/><rect x=\"3.500\" y=\"9.500\" width=\"53\" height=\"41\" rx=\"5.500\" fill=\"none\" stroke=\"#000\" stroke-opacity=\".28\"/><rect x=\"8\" y=\"14\" width=\"44\" height=\"22\" rx=\"3\" fill=\"#1c1712\"/><path d=\"M12 26h5l3-6 5 11 4-8 3 3h16\" fill=\"none\" stroke=\"%s\" stroke-width=\"1.800\" stroke-linejoin=\"round\"/><rect x=\"9\" y=\"41\" width=\"13\" height=\"3\" fill=\"%s\"/><rect x=\"24\" y=\"41\" width=\"9\" height=\"3\" fill=\"%s\"/><rect x=\"35\" y=\"41\" width=\"6\" height=\"3\" fill=\"%s\"/>" % [_hx(Color(pal["btn_bg"]).darkened(0.05)), _hx(ink[4]), _hx(ink[0]), _hx(ink[1]), _hx(ink[2])]
		"crystal":
			s = "<g stroke=\"%s\" stroke-width=\"2\" stroke-linejoin=\"round\"><path d=\"M30 4L46 22 38 44 22 46 13 24z\" fill=\"%s\"/><path d=\"M30 4l2 20 14-2M32 24l-10 22M32 24L13 24M32 24l6 20\" fill=\"none\" stroke-width=\"1.300\"/><path d=\"M8 55c14-4 30-4 46 0\" fill=\"none\"/></g>" % [tx, _hx(ink[0])]
		"shapes":
			s = "<g>" + _quarters(ink, 30.0, 2) + "</g><g transform=\"translate(0 30)\"><rect width=\"30\" height=\"30\" fill=\"%s\"/><circle cx=\"15\" cy=\"15\" r=\"9\" fill=\"%s\"/><rect x=\"30\" width=\"30\" height=\"30\" fill=\"%s\"/><path d=\"M30 30L60 0V30z\" fill=\"%s\"/></g>" % [_hx(ink[2]), _hx(ink[3]), _hx(ink[0]), _hx(ink[4])]
		"markers":
			for i in 4:
				var x := 6 + i * 13
				var y: int = [12, 4, 10, 2][i]
				s += "<rect x=\"%d\" y=\"%d\" width=\"10\" height=\"50\" rx=\"2.500\" fill=\"#f3f5f6\"/><rect x=\"%d\" y=\"%d\" width=\"10\" height=\"17\" rx=\"2.500\" fill=\"%s\"/><rect x=\"%d\" y=\"%d\" width=\"10\" height=\"3\" fill=\"#000\" fill-opacity=\".12\"/>" % [x, y, x, y, _hx(ink[i]), x, y + 17]
			s += "<path d=\"M2 34h56l-4 24H6z\" fill=\"%s\"/><path d=\"M2 34h56\" stroke=\"#fff\" stroke-opacity=\".5\" stroke-width=\"2\"/>" % _hx(Color.html("9aa7af"))
		"outrun_sun":
			s = "<circle cx=\"30\" cy=\"28\" r=\"22\" fill=\"#ff2e9c\"/><rect x=\"4\" y=\"28\" width=\"52\" height=\"4\" fill=\"#160828\"/><rect x=\"4\" y=\"36\" width=\"52\" height=\"3\" fill=\"#160828\"/><rect x=\"4\" y=\"43\" width=\"52\" height=\"2\" fill=\"#160828\"/><path d=\"M4 48h52M10 40l20 16M50 40L30 56\" stroke=\"#2be8ff\" stroke-width=\"2\"/>"
		"hanko":
			s = "<rect x=\"8\" y=\"8\" width=\"44\" height=\"44\" rx=\"6\" fill=\"#b83226\" stroke=\"#f2e8d4\" stroke-width=\"2\"/><path d=\"M20 20h20M30 20v20M22 30h16\" stroke=\"#f2e8d4\" stroke-width=\"3\" stroke-linecap=\"round\"/>"
		"vesica":
			s = "<circle cx=\"22\" cy=\"30\" r=\"18\" fill=\"#3e76b8\" fill-opacity=\".7\"/><circle cx=\"38\" cy=\"30\" r=\"18\" fill=\"#e8926a\" fill-opacity=\".7\"/><circle cx=\"30\" cy=\"30\" r=\"7\" fill=\"#f2d878\"/>"
		_:
			return null
	var img := Image.new()
	if img.load_svg_from_string("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%.0f\" height=\"%.0f\" viewBox=\"0 0 %.0f %.0f\">%s</svg>" % [w, h, w, h, s], size_px / 60.0) != OK:
		return null
	_made[key] = ImageTexture.create_from_image(img)
	return _made[key]

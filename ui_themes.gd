extends RefCounted
## Themes with a shape language of their own, and the tools to bend any theme: another accent
## color, and the look of its buttons and corners.
##
## On top of the keys every theme has, these use:
##   "btn_style"    "" flat, "raised" beveled, "chunky" with a thick lower edge, "outline",
##                  "notch" a dark edge of whole pixels, heavier below, "menu" only an edge when touched,
##                  "inset" sunken with a light lower edge, "bare" words only, "plate" a colored side,
##                  "bold" a thick outline without shadow,
##                  "pill" fully round, "pop" with a thick outline and a hard shadow
##   "tab_style"    "" chips, "folder" index tabs standing on the edge of the page, "line" plain
##                  words with a line under the open one, "marks" with corner marks
##   "bar"          what the tab bar is decorated with, see paint_bar()
##   "surface"      a faint pattern on toolbars and windows, see paint_surface()
##   "bar_bg"       the toolbar's own color where it differs from that of the windows
##   "hud_corners"  four different corner radii, clockwise from the top left; "btn_corners" too
##   "pattern"      what the note browser's background is made of
##   "charm"        a sticker from the library as decoration, "Pack/Name"

const StickerLibrary := preload("res://sticker_library.gd")
const More := preload("res://more_themes.gd")

const IDS := ["blueprint", "paper", "comic", "desktop", "eink", "aurora"]

const DEFS := {
	"blueprint": {
		"name": "Blueprint", "is_light": false, "whimsy": "charm", "charm": "Study/Formula",
		"default_icon_set": "lucide_thin", "default_font": "mono", "icon_hex": "#e8f1ff",
		"hud_radius": 0, "btn_radius": 0, "tab_radius": 0, "border_w": 1, "btn_style": "outline", "pattern": "grid", "bar": "ruler", "surface": "grid", "tab_style": "marks",
		"shadow_size": 0, "shadow_offset": Vector2.ZERO, "shadow_color": Color(0, 0, 0, 0),
		"hud_bg": Color(0.075, 0.22, 0.42, 0.98), "docked_bg": Color(0.065, 0.20, 0.39, 1.0),
		"tab_bg": Color(0.055, 0.175, 0.35, 1.0), "tab_active_bg": Color(0.12, 0.31, 0.56, 1.0), "tab_inactive_bg": Color(0.07, 0.21, 0.40, 1.0),
		"btn_bg": Color(0.10, 0.27, 0.49, 0.55), "btn_hover": Color(0.16, 0.37, 0.63, 1.0),
		"accent": Color(1.0, 0.82, 0.40, 1.0), "border": Color(0.80, 0.90, 1.0, 0.62), "text": Color(0.92, 0.96, 1.0, 1.0),
		"browser_bg": Color(0.055, 0.175, 0.35, 1.0), "sidebar_bg": Color(0.07, 0.21, 0.40, 0.92), "panel_bg": Color(0.06, 0.19, 0.375, 0.72), "card_bg": Color(0.10, 0.27, 0.49, 0.95)
	},

	"paper": {
		"name": "Paper & Ink", "is_light": true, "whimsy": "charm", "charm": "Arrows/Loop arrow",
		"default_icon_set": "lucide", "default_font": "hand", "icon_hex": "#2b2b35",
		"hud_radius": 10, "btn_radius": 7, "tab_radius": 8, "border_w": 2, "btn_style": "", "pattern": "dots", "bar": "pencil", "tab_style": "folder",
		"hud_corners": [4, 18, 6, 15], "btn_corners": [10, 4, 12, 5],
		"shadow_size": 1, "shadow_offset": Vector2(3, 4), "shadow_color": Color(0.17, 0.17, 0.21, 0.16),
		"hud_bg": Color(1.0, 0.995, 0.97, 1.0), "docked_bg": Color(0.99, 0.98, 0.95, 1.0),
		"tab_bg": Color(0.955, 0.935, 0.885, 1.0), "tab_active_bg": Color(1.0, 0.995, 0.97, 1.0), "tab_inactive_bg": Color(0.93, 0.905, 0.85, 1.0),
		"btn_bg": Color(0.985, 0.97, 0.93, 1.0), "btn_hover": Color(1.0, 0.95, 0.70, 1.0),
		"accent": Color(0.82, 0.29, 0.36, 1.0), "border": Color(0.17, 0.17, 0.21, 0.92), "text": Color(0.15, 0.15, 0.19, 1.0),
		"browser_bg": Color(0.965, 0.945, 0.895, 1.0), "sidebar_bg": Color(1.0, 0.995, 0.97, 0.85), "panel_bg": Color(0.985, 0.97, 0.93, 0.55), "card_bg": Color(1.0, 0.995, 0.97, 1.0)
	},
	"comic": {
		"name": "Comic Pop", "is_light": true, "whimsy": "charm", "charm": "Study/Attention",
		"default_icon_set": "lucide_bold", "default_font": "comic", "icon_hex": "#141414",
		"hud_radius": 9, "btn_radius": 7, "tab_radius": 7, "border_w": 3, "btn_style": "pop", "pattern": "halftone", "bar": "halftone", "surface": "halftone",
		"shadow_size": 1, "shadow_offset": Vector2(4, 4), "shadow_color": Color(0.05, 0.05, 0.05, 1.0),
		"hud_bg": Color(1.0, 0.985, 0.93, 1.0), "bar_bg": Color(1.0, 0.86, 0.24, 1.0), "docked_bg": Color(1.0, 0.86, 0.24, 1.0),
		"tab_bg": Color(0.30, 0.78, 0.93, 1.0), "tab_active_bg": Color(1.0, 0.60, 0.74, 1.0), "tab_inactive_bg": Color(1.0, 1.0, 1.0, 1.0),
		"btn_bg": Color(1.0, 1.0, 1.0, 1.0), "btn_hover": Color(0.76, 0.94, 1.0, 1.0),
		"accent": Color(0.96, 0.20, 0.48, 1.0), "border": Color(0.05, 0.05, 0.05, 1.0), "text": Color(0.06, 0.06, 0.06, 1.0),
		"browser_bg": Color(0.36, 0.80, 0.94, 1.0), "sidebar_bg": Color(1.0, 0.86, 0.24, 1.0), "panel_bg": Color(1.0, 0.985, 0.93, 0.93), "card_bg": Color(1.0, 1.0, 1.0, 1.0)
	},
	"desktop": {
		"name": "Classic Desktop", "is_light": true, "whimsy": "charm", "charm": "Planner/Calendar",
		"default_icon_set": "pixel_color", "default_font": "galmuri11", "icon_hex": "#2b2b2b",
		"hud_radius": 0, "btn_radius": 0, "tab_radius": 0, "border_w": 2, "btn_style": "raised", "pattern": "weave", "bar": "title", "surface": "bevel", "tab_style": "folder",
		"shadow_size": 0, "shadow_offset": Vector2.ZERO, "shadow_color": Color(0, 0, 0, 0),
		"hud_bg": Color(0.765, 0.765, 0.765, 1.0), "docked_bg": Color(0.765, 0.765, 0.765, 1.0),
		"tab_bg": Color(0.0, 0.0, 0.50, 1.0), "tab_active_bg": Color(0.80, 0.80, 0.80, 1.0), "tab_inactive_bg": Color(0.64, 0.64, 0.66, 1.0),
		"btn_bg": Color(0.78, 0.78, 0.78, 1.0), "btn_hover": Color(0.85, 0.85, 0.85, 1.0),
		"accent": Color(0.0, 0.0, 0.58, 1.0), "border": Color(0.36, 0.36, 0.36, 1.0), "text": Color(0.05, 0.05, 0.05, 1.0),
		"browser_bg": Color(0.0, 0.50, 0.50, 1.0), "sidebar_bg": Color(0.80, 0.80, 0.80, 1.0), "panel_bg": Color(0.765, 0.765, 0.765, 1.0), "card_bg": Color(0.95, 0.95, 0.95, 1.0)
	},
	"eink": {
		"name": "E-Ink", "is_light": true, "whimsy": "", "default_icon_set": "lucide_thin", "default_font": "serif", "icon_hex": "#2b2b2b",
		"hud_radius": 3, "btn_radius": 3, "tab_radius": 3, "border_w": 1, "btn_style": "outline", "pattern": "", "bar": "line", "tab_style": "line",
		"shadow_size": 0, "shadow_offset": Vector2.ZERO, "shadow_color": Color(0, 0, 0, 0),
		"hud_bg": Color(1.0, 1.0, 1.0, 1.0), "docked_bg": Color(1.0, 1.0, 1.0, 1.0),
		"tab_bg": Color(0.97, 0.97, 0.97, 1.0), "tab_active_bg": Color(1.0, 1.0, 1.0, 1.0), "tab_inactive_bg": Color(0.93, 0.93, 0.93, 1.0),
		"btn_bg": Color(1.0, 1.0, 1.0, 1.0), "btn_hover": Color(0.90, 0.90, 0.90, 1.0),
		"accent": Color(0.0, 0.0, 0.0, 1.0), "border": Color(0.0, 0.0, 0.0, 0.85), "text": Color(0.0, 0.0, 0.0, 1.0),
		"browser_bg": Color(1.0, 1.0, 1.0, 1.0), "sidebar_bg": Color(0.97, 0.97, 0.97, 1.0), "panel_bg": Color(1.0, 1.0, 1.0, 1.0), "card_bg": Color(1.0, 1.0, 1.0, 1.0)
	},
	"aurora": {
		"name": "Aurora Glass", "is_light": false, "whimsy": "charm", "charm": "Cozy/Moon",
		"default_icon_set": "phosphor", "default_font": "poppins", "icon_hex": "#f1f5ff",
		"hud_radius": 20, "btn_radius": 15, "tab_radius": 18, "border_w": 1, "btn_style": "pill", "pattern": "aurora", "bar": "aurora", "surface": "glass",
		"shadow_size": 14, "shadow_offset": Vector2(0, 4), "shadow_color": Color(0.20, 0.75, 0.72, 0.20),
		"hud_bg": Color(0.105, 0.115, 0.215, 0.88), "docked_bg": Color(0.095, 0.105, 0.20, 0.95),
		"tab_bg": Color(0.065, 0.075, 0.155, 1.0), "tab_active_bg": Color(0.27, 0.25, 0.52, 0.95), "tab_inactive_bg": Color(0.13, 0.14, 0.27, 0.85),
		"btn_bg": Color(1.0, 1.0, 1.0, 0.075), "btn_hover": Color(1.0, 1.0, 1.0, 0.17),
		"accent": Color(0.32, 0.86, 0.80, 1.0), "border": Color(0.80, 0.86, 1.0, 0.26), "text": Color(0.94, 0.96, 1.0, 1.0),
		"browser_bg": Color(0.06, 0.07, 0.15, 1.0), "sidebar_bg": Color(1.0, 1.0, 1.0, 0.06), "panel_bg": Color(1.0, 1.0, 1.0, 0.035), "card_bg": Color(0.17, 0.18, 0.33, 0.9)
	}
}

## The other half of each theme: dark for the light ones and the other way round.
const VARIANTS := {
	"blueprint": {
		"is_light": true, "icon_hex": "#143b6e",
		"hud_bg": Color(0.955, 0.972, 0.995, 0.99), "docked_bg": Color(0.94, 0.962, 0.99, 1.0),
		"tab_bg": Color(0.88, 0.922, 0.975, 1.0), "tab_active_bg": Color(1.0, 1.0, 1.0, 1.0), "tab_inactive_bg": Color(0.86, 0.905, 0.965, 1.0),
		"btn_bg": Color(1.0, 1.0, 1.0, 0.6), "btn_hover": Color(0.82, 0.89, 0.98, 1.0),
		"accent": Color(0.86, 0.30, 0.16, 1.0), "border": Color(0.08, 0.27, 0.52, 0.7), "text": Color(0.06, 0.21, 0.42, 1.0),
		"browser_bg": Color(0.905, 0.94, 0.985, 1.0), "sidebar_bg": Color(0.97, 0.982, 1.0, 0.92), "panel_bg": Color(0.94, 0.962, 0.99, 0.72), "card_bg": Color(1.0, 1.0, 1.0, 1.0)
	},

	"paper": {
		"name": "Chalkboard", "is_light": false, "icon_hex": "#f2f0e6", "shadow_color": Color(0, 0, 0, 0.35),
		"hud_bg": Color(0.155, 0.225, 0.20, 1.0), "docked_bg": Color(0.14, 0.21, 0.185, 1.0),
		"tab_bg": Color(0.33, 0.225, 0.145, 1.0), "tab_active_bg": Color(0.20, 0.29, 0.255, 1.0), "tab_inactive_bg": Color(0.255, 0.175, 0.115, 1.0),
		"btn_bg": Color(0.19, 0.27, 0.24, 1.0), "btn_hover": Color(0.27, 0.36, 0.32, 1.0),
		"accent": Color(1.0, 0.86, 0.45, 1.0), "border": Color(0.93, 0.92, 0.86, 0.78), "text": Color(0.95, 0.94, 0.89, 1.0),
		"browser_bg": Color(0.115, 0.175, 0.155, 1.0), "sidebar_bg": Color(0.155, 0.225, 0.20, 0.9), "panel_bg": Color(0.13, 0.195, 0.17, 0.6), "card_bg": Color(0.19, 0.27, 0.24, 1.0)
	},
	"comic": {
		"is_light": false, "icon_hex": "#ffffff", "shadow_color": Color(0.10, 0.72, 0.92, 1.0),
		"hud_bg": Color(0.135, 0.11, 0.30, 1.0), "bar_bg": Color(0.27, 0.15, 0.56, 1.0), "docked_bg": Color(0.27, 0.15, 0.56, 1.0),
		"tab_bg": Color(0.10, 0.08, 0.23, 1.0), "tab_active_bg": Color(0.80, 0.15, 0.42, 1.0), "tab_inactive_bg": Color(0.20, 0.16, 0.44, 1.0),
		"btn_bg": Color(0.20, 0.16, 0.44, 1.0), "btn_hover": Color(0.10, 0.42, 0.62, 1.0),
		"accent": Color(1.0, 0.30, 0.58, 1.0), "border": Color(1.0, 1.0, 1.0, 1.0), "text": Color(1.0, 1.0, 1.0, 1.0),
		"browser_bg": Color(0.09, 0.07, 0.22, 1.0), "sidebar_bg": Color(0.27, 0.15, 0.56, 1.0), "panel_bg": Color(0.135, 0.11, 0.30, 0.93), "card_bg": Color(0.20, 0.16, 0.44, 1.0)
	},
	"desktop": {
		"is_light": false, "icon_hex": "#f0f0f0",
		"hud_bg": Color(0.22, 0.22, 0.23, 1.0), "docked_bg": Color(0.22, 0.22, 0.23, 1.0),
		"tab_bg": Color(0.07, 0.07, 0.24, 1.0), "tab_active_bg": Color(0.33, 0.33, 0.35, 1.0), "tab_inactive_bg": Color(0.18, 0.18, 0.21, 1.0),
		"btn_bg": Color(0.28, 0.28, 0.30, 1.0), "btn_hover": Color(0.36, 0.36, 0.39, 1.0),
		"accent": Color(0.45, 0.60, 1.0, 1.0), "border": Color(0.52, 0.52, 0.55, 1.0), "text": Color(0.94, 0.94, 0.94, 1.0),
		"browser_bg": Color(0.03, 0.17, 0.18, 1.0), "sidebar_bg": Color(0.22, 0.22, 0.23, 1.0), "panel_bg": Color(0.19, 0.19, 0.20, 1.0), "card_bg": Color(0.28, 0.28, 0.30, 1.0)
	},
	"eink": {
		"is_light": false, "icon_hex": "#ffffff",
		"hud_bg": Color(0.0, 0.0, 0.0, 1.0), "docked_bg": Color(0.0, 0.0, 0.0, 1.0),
		"tab_bg": Color(0.03, 0.03, 0.03, 1.0), "tab_active_bg": Color(0.16, 0.16, 0.16, 1.0), "tab_inactive_bg": Color(0.07, 0.07, 0.07, 1.0),
		"btn_bg": Color(0.0, 0.0, 0.0, 1.0), "btn_hover": Color(0.2, 0.2, 0.2, 1.0),
		"accent": Color(1.0, 1.0, 1.0, 1.0), "border": Color(1.0, 1.0, 1.0, 0.75), "text": Color(1.0, 1.0, 1.0, 1.0),
		"browser_bg": Color(0.0, 0.0, 0.0, 1.0), "sidebar_bg": Color(0.05, 0.05, 0.05, 1.0), "panel_bg": Color(0.0, 0.0, 0.0, 1.0), "card_bg": Color(0.09, 0.09, 0.09, 1.0)
	},
	"aurora": {
		"is_light": true, "icon_hex": "#27305a", "shadow_color": Color(0.35, 0.35, 0.75, 0.16),
		"hud_bg": Color(0.975, 0.98, 1.0, 0.9), "docked_bg": Color(0.965, 0.97, 1.0, 0.97),
		"tab_bg": Color(0.885, 0.90, 0.98, 1.0), "tab_active_bg": Color(1.0, 1.0, 1.0, 0.95), "tab_inactive_bg": Color(0.86, 0.875, 0.965, 0.85),
		"btn_bg": Color(0.30, 0.34, 0.75, 0.085), "btn_hover": Color(0.30, 0.34, 0.75, 0.19),
		"accent": Color(0.42, 0.35, 0.90, 1.0), "border": Color(0.28, 0.32, 0.70, 0.22), "text": Color(0.14, 0.17, 0.34, 1.0),
		"browser_bg": Color(0.90, 0.915, 0.985, 1.0), "sidebar_bg": Color(1.0, 1.0, 1.0, 0.62), "panel_bg": Color(1.0, 1.0, 1.0, 0.42), "card_bg": Color(1.0, 1.0, 1.0, 0.92)
	}
}

const ACCENTS := ["", "3b82f6", "06b6d4", "10b981", "84cc16", "eab308", "f97316", "ef4444", "ec4899", "a855f7", "64748b"]


## The theme with another accent color. What the theme derives from its accent follows, and a
## theme in one color, like the green terminal, changes as a whole.
static func with_accent(pal: Dictionary, hex: String) -> Dictionary:
	if hex == "" or not Color.html_is_valid(hex):
		return pal
	var acc := Color.html(hex)
	var out := pal.duplicate()
	var was: Color = pal["accent"]
	var light := bool(pal.get("is_light", false))
	# Readable on the panel in either mode.
	var bg: Color = pal["hud_bg"]
	for i in 8:
		if absf(acc.get_luminance() - bg.get_luminance()) >= 0.2:
			break
		acc = acc.darkened(0.12) if light else acc.lightened(0.14)
	out["accent"] = Color(acc, was.a)
	var mono: bool = str(pal.get("whimsy", "")) == "terminal"
	for k in ["border", "btn_hover", "tab_active_bg", "text", "tab_inactive_bg", "btn_bg", "hud_bg", "docked_bg", "tab_bg", "browser_bg", "sidebar_bg", "panel_bg", "card_bg", "shadow_color"]:
		var c: Color = pal[k]
		var same_hue := c.s > 0.25 and was.s > 0.15 and absf(wrapf(c.h - was.h, -0.5, 0.5)) < 0.09
		if mono or (same_hue and k in ["border", "btn_hover", "shadow_color", "tab_active_bg"]):
			out[k] = Color.from_hsv(acc.h, c.s * clampf(acc.s / maxf(0.2, was.s), 0.15, 1.2), c.v, c.a)
	if mono:
		out["icon_hex"] = "#" + (acc.lerp(Color.WHITE, 0.15) if not light else acc.darkened(0.45)).to_html(false)
	return out


# ---------------------------------------------------------------- One's own look on top of the theme

const Tuning := preload("res://tuning.gd")
const BTN_LOOKS := ["", "flat", "outline", "pill", "chunky", "raised", "pop", "gilded", "arch", "gallery", "glass_orb", "sketch_ink", "riveted"]
const TAB_LOOKS := ["", "box", "folder", "line", "marks", "pill"]
const SURFACES := ["hud_bg", "bar_bg", "docked_bg", "tab_bg", "tab_active_bg", "tab_inactive_bg", "btn_bg", "btn_hover", "browser_bg", "sidebar_bg", "panel_bg", "card_bg"]


# Square themes get round corners too when asked for.
static func _rounder(r: float, m: float) -> int:
	return roundi(r * m if m <= 1.0 else maxf(r, 4.0) * m)


## The theme with everything from the settings under Interface worked in. Whatever draws a part of the app
## takes its colors and sizes from the result, so each setting reaches all of it.
static func tuned(pal: Dictionary) -> Dictionary:
	var d := pal.duplicate()
	var light := bool(d.get("is_light", false))
	var acc := Color(d["accent"], 1.0)
	# Corners. Each kind of thing has its own value on top of the one for all.
	var all := Tuning.ui_round
	var hud := float(d.get("hud_radius", 10))
	d["bar_radius"] = _rounder(hud, all * Tuning.ui_round_bar)
	d["card_radius"] = _rounder(minf(hud, 10.0), all * Tuning.ui_round_win)
	d["pill_radius"] = roundi(40.0 * minf(1.0, all * Tuning.ui_round_btn))
	for e: Array in [["hud_radius", 10, all * Tuning.ui_round_win], ["btn_radius", 6, all * Tuning.ui_round_btn], ["tab_radius", 7, all * Tuning.ui_round_tab]]:
		d[e[0]] = _rounder(float(d.get(e[0], e[1])), e[2])
	for e: Array in [["bar_corners", "hud_corners", all * Tuning.ui_round_bar], ["btn_corners", "btn_corners", all * Tuning.ui_round_btn], ["hud_corners", "hud_corners", all * Tuning.ui_round_win]]:
		if pal.has(e[1]):
			d[e[0]] = (pal[e[1]] as Array).map(func(x: float) -> int: return roundi(x * e[2]))
	# Colors
	if Tuning.ui_tint > 0.0 or Tuning.ui_sat != 1.0 or Tuning.ui_light != 0.0:
		for k: String in SURFACES:
			if d.has(k):
				var c: Color = d[k]
				var n := Color(c, 1.0).lerp(acc, Tuning.ui_tint * (0.6 if light else 0.5))
				n = _saturated(n, Tuning.ui_sat)
				n = n.lerp(Color.WHITE if Tuning.ui_light > 0.0 else Color.BLACK, absf(Tuning.ui_light))
				d[k] = Color(n, c.a)
	if Tuning.ui_contrast > 0.0:
		var k := Tuning.ui_contrast
		var ink := Color.BLACK if light else Color.WHITE
		d["text"] = (d["text"] as Color).lerp(ink, k)
		d["subtext"] = Color(d.get("subtext", d["border"])).lerp(Color(ink, 0.9), k * 0.8)
		var b: Color = d["border"]
		d["border"] = Color(Color(b, 1.0).lerp(ink, k * 0.8), lerpf(b.a, 1.0, k * 0.7))
		for s: String in ["hud_bg", "docked_bg", "card_bg", "browser_bg"]:
			d[s] = (d[s] as Color).lerp(Color(Color.WHITE if light else Color.BLACK, (d[s] as Color).a), k * 0.5)
		if str(d.get("icon_hex", "")) != "":
			d["icon_hex"] = "#" + Color.html(str(d["icon_hex"])).lerp(ink, k).to_html(false)
	# Outlines
	var border: Color = d["border"]
	d["border"] = Color(border, clampf(border.a * Tuning.ui_border_ink, 0.0, 1.0)) if Tuning.ui_border_ink <= 1.0 else Color(Color(border, 1.0).lerp(Color.BLACK if light else Color.WHITE, (Tuning.ui_border_ink - 1.0) * 0.3), clampf(border.a * Tuning.ui_border_ink, 0.0, 1.0))
	d["line"] = Color(d["border"], clampf(maxf(0.0, border.a) * Tuning.ui_lines, 0.0, 1.0))
	if Tuning.ui_border > 0.5:
		d["border_w"] = roundi(Tuning.ui_border) - 1
	if Tuning.ui_border_btn > 0.5:
		d["btn_border_w"] = roundi(Tuning.ui_border_btn) - 1
	# How much shines through
	var win: Color = d["hud_bg"]
	d["bar_bg"] = Color(d.get("bar_bg", win), Color(d.get("bar_bg", win)).a * Tuning.ui_solid_bar)
	d["win_bg"] = Color(win, maxf(win.a, 0.98) * Tuning.ui_solid)
	d["menu_bg"] = Color(win, Tuning.ui_solid_menu)
	d["btn_bg"] = Color(d["btn_bg"], (d["btn_bg"] as Color).a * Tuning.ui_solid_btn)
	d["group_bg"] = Color(1, 1, 1, clampf(0.5 * Tuning.ui_card, 0.0, 1.0)) if light and Tuning.ui_card <= 1.0 else (Color(0, 0, 0, 0.035 * (Tuning.ui_card - 1.0)).blend(Color(1, 1, 1, 0.5)) if light else Color(0, 0, 0, clampf(0.17 * Tuning.ui_card, 0.0, 0.6)))
	# Shadows
	var size := float(d.get("shadow_size", 0))
	var col: Color = d.get("shadow_color", Color(0, 0, 0, 0))
	if Tuning.ui_shadow > 1.0 and (size < 2.0 or col.a < 0.02) and str(d.get("btn_style", "")) != "pop":
		# This theme has none that could grow.
		size = 6.0 * (Tuning.ui_shadow - 1.0)
		d["shadow_offset"] = Vector2(0, 2.0 + size * 0.25)
		col = Color(0, 0, 0, maxf(col.a, 0.22 if light else 0.4))
	else:
		size *= Tuning.ui_shadow
		d["shadow_offset"] = Vector2(d.get("shadow_offset", Vector2.ZERO)) * minf(2.0, Tuning.ui_shadow)
	d["shadow_size"] = roundi(size)
	d["shadow_color"] = Color(col, clampf(col.a * Tuning.ui_shadow_ink, 0.0, 1.0))
	# Shapes
	var bl := clampi(roundi(Tuning.ui_btn), 0, BTN_LOOKS.size() - 1)
	if bl > 0:
		d["btn_style"] = BTN_LOOKS[bl]
	var tl := clampi(roundi(Tuning.ui_tab), 0, TAB_LOOKS.size() - 1)
	if tl > 0:
		d["tab_look"] = TAB_LOOKS[tl]
		d["tab_style"] = TAB_LOOKS[tl] if tl in [2, 3, 4] else ""
	return d


# 0 is gray, just as bright as the color was.
static func _saturated(c: Color, much: float) -> Color:
	if much > 1.0:
		return Color.from_hsv(c.h, clampf(c.s * much, 0.0, 1.0), c.v, c.a)
	var g := c.get_luminance()
	return Color(g, g, g, c.a).lerp(c, much)


## The shade behind rows and fields. It takes the color of the theme's buttons, or a touch of its accent
## color where those don't stand out. strength and sat: 1 is usual, 0 nothing or gray.
static func shade(pal: Dictionary, strength := 1.0, lit := false, sat := 1.0) -> Color:
	if strength <= 0.0 and not lit:
		return Color.TRANSPARENT
	var acc := Color(pal.get("accent", Color.SKY_BLUE), 1.0)
	var txt := Color(pal.get("text", Color.WHITE), 1.0)
	var win: Color = pal.get("win_bg", pal.get("hud_bg", Color(0.12, 0.14, 0.18)))
	var under := Color(win, 1.0).blend(pal.get("group_bg", Color.TRANSPARENT))
	var c := under.blend(pal.get("btn_bg", Color.TRANSPARENT))
	if maxf(absf(c.r - under.r), maxf(absf(c.g - under.g), absf(c.b - under.b))) < 0.03:
		c = under.lerp(acc, 0.07).lerp(txt, 0.025)
	c = c.lerp(acc, 0.06 + 0.14 * maxf(0.0, strength - 1.0))
	if sat > 1.0:
		c = c.lerp(acc, (sat - 1.0) * 0.12)
	if sat != 1.0:
		c = _saturated(c, sat)
	if lit:
		c = c.lerp(txt, 0.07)
	# See-through windows stay see-through.
	return Color(c, clampf(0.85 * maxf(strength, 0.5 if lit else 0.0), 0.0, 1.0) * lerpf(1.0, win.a, 0.6))


static func set_corners(sb: StyleBoxFlat, pal: Dictionary, key: String, rad: int) -> void:
	# Cut corners and hard pixels. What was there before comes back with the next theme.
	if pal.get("cut", false) or pal.get("pixel", false):
		sb.set_meta("_round", true)
		sb.corner_detail = 1
		sb.anti_aliasing = not pal.get("pixel", false)
	elif sb.has_meta("_round"):
		sb.corner_detail = UiIcons.corner_detail
		sb.anti_aliasing = UiIcons.corner_aa
		sb.remove_meta("_round")
	var four: Variant = pal.get(key)
	if four is Array and rad > 0:
		sb.corner_radius_top_left = four[0]
		sb.corner_radius_top_right = four[1]
		sb.corner_radius_bottom_right = four[2]
		sb.corner_radius_bottom_left = four[3]
	else:
		sb.set_corner_radius_all(rad)


## Finishes a button's box the way the theme builds its buttons. The box already has its
## colors, a border of width bw and round corners.
static func shape_button(sb: StyleBoxFlat, state: String, pal: Dictionary, bw: int, rad: int) -> void:
	set_corners(sb, pal, "btn_corners", rad)
	sb.skew = Vector2.ZERO
	sb.border_blend = false
	var down := state == "pressed"
	sb.shadow_size = 0
	match str(pal.get("btn_style", "")):
		"notch":
			var u := maxi(1, roundi(More.px()))
			sb.set_corner_radius_all(u if rad == 0 else rad)
			sb.set_border_width_all(u)
			sb.border_width_bottom = u if down else u * 2
			sb.border_color = Color(pal["border"], 1.0)
		"menu":
			if state in ["normal", "disabled"]:
				sb.bg_color = Color(sb.bg_color, sb.bg_color.a * 0.35)
				sb.set_border_width_all(0)
			else:
				sb.set_border_width_all(1)
				sb.border_color = pal["border"] if bool(pal.get("is_light", false)) else pal["accent"]
		"inset":
			sb.set_border_width_all(1)
			sb.border_color = Color(pal["border"], 0.9)
			sb.shadow_size = 1
			sb.shadow_offset = Vector2(0, 1)
			sb.shadow_color = Color(1, 1, 1, 0.55 if bool(pal.get("is_light", false)) else 0.09)
		"bare":
			sb.set_border_width_all(0)
			if state in ["hover", "pressed"]:
				sb.border_width_bottom = 2
				sb.border_color = pal["accent"]
		"plate":
			sb.set_border_width_all(1)
			sb.border_color = Color(pal["border"], 0.55)
			sb.border_width_left = 3
			if state in ["hover", "pressed"]:
				sb.border_color = pal["accent"]
		"bold":
			sb.set_border_width_all(2)
			sb.border_color = pal["border"]
		"raised":
			var dark: Color = (pal["btn_bg"] as Color).darkened(0.52)
			sb.border_color = dark
			sb.border_width_left = 2 if down else 0
			sb.border_width_top = 2 if down else 0
			sb.border_width_right = 0 if down else 2
			sb.border_width_bottom = 0 if down else 2
		"chunky":
			sb.set_border_width_all(0)
			sb.border_width_bottom = 1 if down else 3
			sb.border_color = sb.bg_color.darkened(0.14 if bool(pal.get("is_light", false)) else 0.3)
		"outline":
			sb.set_border_width_all(1)
			sb.border_color = pal["accent"] if state in ["hover", "pressed"] else Color(pal["border"], (pal["border"] as Color).a * 0.55)
		"pill":
			sb.set_corner_radius_all(int(pal.get("pill_radius", 40)))
			sb.set_border_width_all(0)
		"pop":
			sb.set_border_width_all(int(pal.get("btn_border_w", 2)))
			sb.border_color = pal["border"]
			# The hard shadow would show through and turn a see-through button gray.
			sb.shadow_size = 0 if down or state == "disabled" or sb.bg_color.a < 0.95 else 1
			sb.shadow_offset = Vector2(2, 2)
			sb.shadow_color = pal["shadow_color"]
			return
		"gilded":
			var gold := Color(pal["accent"], 1.0)
			sb.set_corner_radius_all(mini(rad, 5))
			sb.set_border_width_all(0)
			sb.border_width_bottom = 2 if state in ["hover", "pressed"] else 1
			sb.border_width_left = 1
			sb.border_width_right = 1
			sb.border_color = Color(gold, 0.85 if state in ["hover", "pressed"] else 0.42)
			sb.shadow_size = 0
		"arch":
			if not pal.has("btn_corners") and rad > 0:
				var top_r := clampi(roundi(float(rad) * 1.15), 8, 16)
				var bot_r := clampi(roundi(float(rad) * 0.38), 3, 7)
				sb.corner_radius_top_left = top_r
				sb.corner_radius_top_right = top_r
				sb.corner_radius_bottom_right = bot_r
				sb.corner_radius_bottom_left = bot_r
			sb.set_border_width_all(1)
			sb.border_color = Color(pal["accent"], 0.85) if state in ["hover", "pressed"] else Color(pal["border"], 0.52)
			sb.shadow_size = 0 if down else 1
			sb.shadow_offset = Vector2(0, 1)
			sb.shadow_color = Color(0, 0, 0, 0.08 if bool(pal.get("is_light", false)) else 0.24)
		"gallery":
			sb.set_corner_radius_all(0)
			sb.set_border_width_all(0)
			if state == "hover":
				sb.border_width_bottom = 1
				sb.border_color = Color(pal["text"], 0.55)
			elif down:
				sb.border_width_bottom = 2
				sb.border_color = Color(pal["accent"], 1.0)
			else:
				sb.bg_color = Color(sb.bg_color, sb.bg_color.a * 0.28)
		"glass_orb":
			sb.set_corner_radius_all(int(pal.get("pill_radius", 40)))
			sb.set_border_width_all(1)
			var is_lt := bool(pal.get("is_light", false))
			sb.border_color = Color(1, 1, 1, 0.82 if is_lt else 0.34) if state in ["hover", "pressed"] else Color(1, 1, 1, 0.55 if is_lt else 0.16)
			sb.border_width_bottom = 1
			sb.shadow_size = 2 if state in ["hover", "pressed"] else 1
			sb.shadow_offset = Vector2(0, 1)
			sb.shadow_color = Color(pal["accent"], 0.22) if state in ["hover", "pressed"] else Color(0, 0, 0, 0.10 if is_lt else 0.25)
		"sketch_ink":
			sb.set_corner_radius_all(maxi(2, mini(rad, 7)))
			sb.set_border_width_all(1)
			sb.border_width_bottom = 1 if down else 2
			sb.border_color = Color(pal["border"], 0.85)
			sb.shadow_size = 0 if down or state == "disabled" or sb.bg_color.a < 0.90 else 1
			sb.shadow_offset = Vector2(2, 2)
			sb.shadow_color = Color(pal["border"], 0.28 if bool(pal.get("is_light", false)) else 0.55)
			return
		"riveted":
			var is_lt := bool(pal.get("is_light", false))
			sb.set_corner_radius_all(mini(rad, 4))
			sb.set_border_width_all(1)
			sb.border_width_top = 1 if down else 2
			sb.border_width_bottom = 2 if down else 1
			sb.border_color = Color(pal["accent"], 0.9) if state in ["hover", "pressed"] else Color(pal["border"], 0.72)
			sb.shadow_size = 0 if down else 1
			sb.shadow_offset = Vector2(0, 1)
			sb.shadow_color = Color(1, 1, 1, 0.38 if is_lt else 0.08)
		_:
			sb.set_border_width_all(bw)
	if pal.has("btn_border_w"):
		sb.set_border_width_all(int(pal["btn_border_w"]))
		if state in ["hover", "pressed"]:
			sb.border_color = pal["accent"]
		elif sb.bg_color.a < 0.05 or str(pal.get("btn_style", "")) in ["raised", "chunky", "pill"]:
			sb.border_color = pal["border"]


## How "this one is chosen" looks: the same everywhere in a theme, built like its buttons and
## filled with its accent color.
static func shape_choice(sb: StyleBoxFlat, pal: Dictionary, hairlines := true) -> void:
	var acc := Color(pal["accent"], 1.0)
	var light := bool(pal.get("is_light", false))
	var bw := int(pal.get("border_w", 1))
	var rad := int(pal.get("btn_radius", 6))
	var base := Color(pal["btn_bg"], 1.0)
	set_corners(sb, pal, "btn_corners", rad)
	sb.skew = Vector2.ZERO
	sb.border_blend = false
	sb.shadow_size = 0
	var ink := Tuning.ui_choice_ink
	var fill := Tuning.ui_ch_fill
	var tint := Tuning.ui_ch_tint
	var rim := roundi(Tuning.ui_ch_rim)
	var line := roundi(Tuning.ui_ch_line)
	if fill > 0.0 or tint > 0.0 or rim > 0 or line > 0:
		# Put together from the parts chosen in the settings.
		if str(pal.get("btn_style", "")) == "pill":
			sb.set_corner_radius_all(int(pal.get("pill_radius", 40)))
		sb.bg_color = Color(acc, 1.0 - (1.0 - fill) * (1.0 - tint)) if fill > 0.0 or tint > 0.0 else pal["btn_bg"]
		sb.border_color = Color(acc.lerp(Color(pal["text"], 1.0), 0.35 * fill), Tuning.ui_ch_ink)
		sb.set_border_width_all(rim)
		sb.border_width_bottom = rim + line
		if line > 0 and rim == 0 and fill + tint < 0.12:
			sb.corner_radius_bottom_left = 0
			sb.corner_radius_bottom_right = 0
		return
	_shape_choice(sb, pal, hairlines, acc, light, bw, base)
	if ink < 1.0:
		sb.bg_color = Color(base, (pal["btn_bg"] as Color).a).lerp(sb.bg_color, ink)
	elif ink > 1.0:
		sb.bg_color = sb.bg_color.lerp(acc, (ink - 1.0) * 0.8)


## The same for things that have no background otherwise: they don't get one just for being chosen.
static func shape_bare_choice(sb: StyleBoxFlat, pal: Dictionary, hairlines := true) -> void:
	shape_choice(sb, pal, hairlines)
	if Tuning.ui_ch_fill <= 0.0 and Tuning.ui_ch_tint <= 0.0 and (Tuning.ui_ch_rim > 0.0 or Tuning.ui_ch_line > 0.0):
		sb.bg_color = Color(pal["btn_bg"], 0.0)


static func _shape_choice(sb: StyleBoxFlat, pal: Dictionary, hairlines: bool, acc: Color, light: bool, bw: int, base: Color) -> void:
	match str(pal.get("btn_style", "")):
		"notch":
			var u := maxi(1, roundi(More.px()))
			sb.set_corner_radius_all(u if int(pal.get("btn_radius", 0)) == 0 else int(pal["btn_radius"]))
			sb.bg_color = base.lerp(acc, 0.55 if light else 0.5)
			sb.border_color = Color(pal["border"], 1.0)
			# Pressed in: the heavy edge is on top.
			sb.set_border_width_all(u)
			sb.border_width_top = u * 2
		"menu":
			sb.bg_color = Color(pal["btn_hover"], 1.0).lerp(acc, 0.35)
			sb.border_color = pal["border"] if light else acc
			sb.set_border_width_all(1)
		"inset":
			sb.bg_color = Color(pal["hud_bg"], 1.0).darkened(0.12 if light else 0.35).lerp(acc, 0.16)
			sb.border_color = acc
			sb.set_border_width_all(1)
		"bare":
			sb.bg_color = Color(pal["text"], 1.0) if light else acc.lerp(base, 0.35)
			sb.bg_color.a = 0.13 if light else 0.6
			sb.set_border_width_all(0)
			sb.border_width_bottom = 3
			sb.border_color = acc
		"plate":
			sb.bg_color = base.lerp(acc, 0.42 if light else 0.38)
			sb.border_color = acc
			sb.set_border_width_all(1)
			sb.border_width_left = 4
		"bold":
			sb.bg_color = acc.lerp(Color.WHITE, 0.35) if light else acc.lerp(Color.BLACK, 0.25)
			sb.border_color = pal["border"]
			sb.set_border_width_all(2)
		"pop":
			sb.bg_color = acc.lerp(Color.WHITE, 0.32) if light else acc.lerp(Color.BLACK, 0.18)
			sb.border_color = pal["border"]
			sb.set_border_width_all(2)
			sb.shadow_size = 1
			sb.shadow_offset = Vector2(2, 2)
			sb.shadow_color = pal["shadow_color"]
		"pill":
			# No outline: around a full circle it never lines up with the fill.
			sb.bg_color = acc.lerp(Color.WHITE, 0.52) if light else acc.lerp(Color(pal["hud_bg"], 1.0), 0.42)
			sb.set_border_width_all(0)
			sb.set_corner_radius_all(int(pal.get("pill_radius", 40)))
			if not light:
				sb.shadow_size = 5
				sb.shadow_offset = Vector2.ZERO
				sb.shadow_color = Color(acc, 0.28)
		"chunky":
			sb.bg_color = acc.lerp(Color.WHITE, 0.38) if light else acc.lerp(base, 0.38)
			sb.set_border_width_all(0)
			sb.border_width_bottom = 3
			sb.border_color = sb.bg_color.darkened(0.2)
		"raised":
			sb.bg_color = base.lerp(Color.WHITE, 0.45 if light else 0.1).lerp(acc, 0.16)
			sb.border_color = base.darkened(0.62)
			sb.set_border_width_all(0)
			sb.border_width_left = 2
			sb.border_width_top = 2
		"outline":
			sb.bg_color = Color(acc, 0.16)
			sb.border_color = acc
			sb.set_border_width_all(2)
		"gilded":
			sb.set_corner_radius_all(mini(int(pal.get("btn_radius", 4)), 5))
			sb.bg_color = base.lerp(acc, 0.18 if light else 0.24)
			sb.set_border_width_all(1)
			sb.border_width_bottom = 2
			sb.border_color = Color(acc, 0.92)
			sb.shadow_size = 4
			sb.shadow_offset = Vector2.ZERO
			sb.shadow_color = Color(acc, 0.18 if light else 0.28)
		"arch":
			var r_arch := int(pal.get("btn_radius", 12))
			if not pal.has("btn_corners") and r_arch > 0:
				var tr := clampi(roundi(float(r_arch) * 1.15), 8, 16)
				var br := clampi(roundi(float(r_arch) * 0.38), 3, 7)
				sb.corner_radius_top_left = tr
				sb.corner_radius_top_right = tr
				sb.corner_radius_bottom_right = br
				sb.corner_radius_bottom_left = br
			sb.bg_color = base.lerp(acc, 0.24 if light else 0.30)
			sb.set_border_width_all(1)
			sb.border_width_bottom = 2
			sb.border_color = Color(acc, 0.88)
		"gallery":
			sb.set_corner_radius_all(0)
			sb.bg_color = Color(acc, 0.12 if light else 0.18)
			sb.set_border_width_all(0)
			sb.border_width_left = 3 if not hairlines else 0
			sb.border_width_bottom = 2 if hairlines else 0
			sb.border_color = acc
		"glass_orb":
			sb.set_corner_radius_all(int(pal.get("pill_radius", 40)))
			sb.bg_color = acc.lerp(Color.WHITE, 0.45) if light else acc.lerp(Color(pal["hud_bg"], 1.0), 0.38)
			sb.set_border_width_all(1)
			sb.border_color = Color(1, 1, 1, 0.88 if light else 0.45)
			sb.shadow_size = 6
			sb.shadow_offset = Vector2.ZERO
			sb.shadow_color = Color(acc, 0.26 if light else 0.36)
		"sketch_ink":
			sb.set_corner_radius_all(maxi(2, mini(int(pal.get("btn_radius", 6)), 7)))
			sb.bg_color = base.lerp(acc, 0.28 if light else 0.34)
			sb.set_border_width_all(2)
			sb.border_color = Color(pal["border"], 0.92)
			sb.shadow_size = 1
			sb.shadow_offset = Vector2(2, 2)
			sb.shadow_color = Color(pal["border"], 0.30 if light else 0.55)
		"riveted":
			sb.set_corner_radius_all(mini(int(pal.get("btn_radius", 4)), 4))
			sb.bg_color = Color(pal["hud_bg"], 1.0).darkened(0.08 if light else 0.28).lerp(acc, 0.22)
			sb.set_border_width_all(1)
			sb.border_width_left = 3
			sb.border_color = acc
			sb.shadow_size = 2
			sb.shadow_offset = Vector2.ZERO
			sb.shadow_color = Color(acc, 0.20)
		_:
			if light and str(pal.get("choice", "")) == "rim":
				# A plain, slightly lighter box with a border in the accent color.
				sb.bg_color = base.lerp(Color.WHITE, 0.8)
				sb.border_color = acc
				sb.set_border_width_all(maxi(2, bw))
			elif bw > 1:
				# Outlined themes keep their outline; the fill does the talking.
				sb.bg_color = base.lerp(acc, 0.5 if light else 0.3)
				sb.border_color = pal["border"] if light else acc
				sb.set_border_width_all(bw)
			else:
				sb.bg_color = Color(acc, 0.34 if hairlines else 0.46)
				sb.border_color = Color(acc, 0.9)
				sb.set_border_width_all(1 if hairlines else 0)


## The box of a tab. state: "open", "side" (the other half of a split) or "".
static func shape_tab(sb: StyleBoxFlat, pal: Dictionary, state: String) -> void:
	var bw := int(pal.get("border_w", 1))
	var rad := int(pal.get("tab_radius", 7))
	var open := state == "open"
	sb.bg_color = pal["tab_active_bg"] if open else ((pal["tab_active_bg"] as Color).lerp(pal["tab_inactive_bg"], 0.4) if state == "side" else pal["tab_inactive_bg"])
	sb.border_color = pal["accent"] if open else (Color(pal["accent"], 0.65) if state == "side" else pal["border"])
	sb.set_border_width_all(bw)
	set_corners(sb, pal, "tab_corners", rad)
	match "" if pal.has("tab_look") and pal["tab_look"] != "pill" else ("pill" if pal.has("tab_look") else str(pal.get("btn_style", ""))):
		"pop":
			sb.border_color = pal["border"]
			sb.set_border_width_all(2)
			sb.shadow_size = 1
			sb.shadow_offset = Vector2(3, 3) if open else Vector2(2, 2)
			sb.shadow_color = pal["shadow_color"]
			return
		"chunky":
			sb.set_border_width_all(0)
			sb.border_width_bottom = 3
			sb.border_color = sb.bg_color.darkened(0.14 if bool(pal.get("is_light", false)) else 0.3)
			return
		"pill":
			sb.set_border_width_all(0)
			if pal.has("tab_look"):
				sb.set_corner_radius_all(int(40.0 * minf(1.0, Tuning.ui_round * Tuning.ui_round_tab)))
				if open:
					sb.bg_color = Color(pal["accent"], 1.0).lerp(Color(pal["hud_bg"], 1.0), 0.45)
			if open:
				var acc := Color(pal["accent"], 1.0)
				sb.shadow_size = 7
				sb.shadow_offset = Vector2.ZERO
				sb.shadow_color = Color(acc, 0.32)
			return
		"gilded":
			sb.set_corner_radius_all(mini(rad, 5))
			sb.set_border_width_all(0)
			sb.border_width_bottom = 2 if open else 1
			sb.border_color = Color(pal["accent"], 0.95 if open else 0.28)
			sb.bg_color = Color(pal["tab_active_bg"], 0.96) if open else Color(pal["tab_inactive_bg"], 0.55)
			return
		"arch":
			if not pal.has("tab_corners") and rad > 0:
				var ta := clampi(roundi(float(rad) * 1.15), 8, 16)
				sb.corner_radius_top_left = ta
				sb.corner_radius_top_right = ta
				sb.corner_radius_bottom_left = 2
				sb.corner_radius_bottom_right = 2
			sb.set_border_width_all(1 if open else 0)
			sb.border_width_bottom = 2 if open else 1
			sb.border_color = Color(pal["accent"], 0.85 if open else 0.25)
			return
		"gallery":
			sb.set_corner_radius_all(0)
			sb.set_border_width_all(0)
			sb.bg_color = Color(sb.bg_color, 0.0 if not open else 0.35)
			if open:
				sb.border_width_bottom = 2
				sb.border_color = Color(pal["accent"], 1.0)
			return
		"glass_orb":
			sb.set_corner_radius_all(int(40.0 * minf(1.0, Tuning.ui_round * Tuning.ui_round_tab)))
			sb.set_border_width_all(1)
			var is_lt := bool(pal.get("is_light", false))
			sb.border_color = Color(1, 1, 1, 0.78 if is_lt else 0.38) if open else Color(1, 1, 1, 0.35 if is_lt else 0.12)
			if open:
				sb.shadow_size = 6
				sb.shadow_offset = Vector2.ZERO
				sb.shadow_color = Color(pal["accent"], 0.28)
			return
		"sketch_ink":
			sb.set_corner_radius_all(maxi(2, mini(rad, 7)))
			sb.set_border_width_all(1 if not open else 2)
			sb.border_color = Color(pal["border"], 0.9 if open else 0.55)
			if open:
				sb.shadow_size = 1
				sb.shadow_offset = Vector2(2, 2)
				sb.shadow_color = Color(pal["border"], 0.25 if bool(pal.get("is_light", false)) else 0.5)
			return
		"riveted":
			sb.set_corner_radius_all(mini(rad, 4))
			sb.set_border_width_all(1)
			sb.border_width_top = 2 if open else 1
			sb.border_color = Color(pal["accent"], 0.9) if open else Color(pal["border"], 0.55)
			return
	match str(pal.get("tab_style", "")):
		"folder":
			# Standing on the page, the open one in front.
			sb.corner_radius_bottom_left = 0
			sb.corner_radius_bottom_right = 0
			sb.border_width_bottom = 0
			sb.border_color = pal["border"]
			if str(pal.get("btn_style", "")) == "raised":
				sb.border_color = (pal["btn_bg"] as Color).lightened(0.5) if bool(pal.get("is_light", false)) else (pal["btn_bg"] as Color).lightened(0.22)
				sb.border_width_right = 0
			elif open:
				sb.border_width_top = bw + 2
				sb.border_color = pal["border"]
			if not open:
				sb.expand_margin_top = -5
		"line":
			sb.bg_color = Color(sb.bg_color, 0.0)
			sb.set_border_width_all(0)
			sb.set_corner_radius_all(0)
			if open:
				sb.border_width_bottom = 3
				sb.border_color = pal["text"]
		"marks":
			sb.border_color = Color(pal["accent"], 0.95) if open else Color(pal["border"], (pal["border"] as Color).a * 0.6)
		_:
			sb.border_width_bottom = maxi(2, bw) if open else bw
			sb.corner_radius_bottom_left = maxi(0, rad - 2 if rad < 9 else rad)
			sb.corner_radius_bottom_right = maxi(0, rad - 2 if rad < 9 else rad)
			if open:
				sb.shadow_size = int(pal.get("shadow_size", 0))
				sb.shadow_offset = pal.get("shadow_offset", Vector2.ZERO)
				sb.shadow_color = pal.get("shadow_color", Color.TRANSPARENT)


## Drafting marks at the corners of the open tab.
static func paint_tab(ci: Control, pal: Dictionary) -> void:
	if str(pal.get("tab_style", "")) != "marks":
		return
	var col := Color(pal["accent"], 1.0)
	var e := ci.size
	for c: Vector2 in [Vector2.ZERO, Vector2(e.x, 0), Vector2(0, e.y), e]:
		var d := Vector2(1 if c.x == 0.0 else -1, 1 if c.y == 0.0 else -1)
		ci.draw_line(c - Vector2(d.x * 4.0, 0), c + Vector2(d.x * 5.0, 0), col, 1.0)
		ci.draw_line(c - Vector2(0, d.y * 4.0), c + Vector2(0, d.y * 5.0), col, 1.0)


static func _tile(key: String, w: int, h: int, body: String) -> Texture2D:
	return _svg_tex(key, "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%d\" height=\"%d\" viewBox=\"0 0 %d %d\">%s</svg>" % [w, h, w, h, body])


static func _gradient(key: String, cols: PackedColorArray, down := false) -> Texture2D:
	if not _made.has(key):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array(range(cols.size()).map(func(i: int) -> float: return i / maxf(1.0, cols.size() - 1.0)))
		g.colors = cols
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 4 if down else 256
		t.height = 64 if down else 4
		t.fill_from = Vector2.ZERO
		t.fill_to = Vector2(0, 1) if down else Vector2(1, 0)
		_made[key] = t
	return _made[key]


# Halftone dots that grow toward the bottom.
static func _halftone(col: Color, rows: int, most: float) -> Texture2D:
	var hx := "#" + Color(col, 1.0).to_html(false)
	var body := "<g fill=\"%s\" fill-opacity=\"%.2f\">" % [hx, col.a]
	for r in rows:
		var rad := most * pow(float(r + 1) / rows, 1.2)
		var x := 4.0 if r % 2 == 0 else 8.0
		body += "<circle cx=\"%.1f\" cy=\"%.1f\" r=\"%.2f\"/>" % [x, r * 4.0 + 2.0, rad]
		if x == 8.0:
			body += "<circle cx=\"0\" cy=\"%.1f\" r=\"%.2f\"/>" % [r * 4.0 + 2.0, rad]
	return _tile("ht|%s|%d|%.1f|%.2f" % [hx, rows, most, col.a], 8, rows * 4, body + "</g>")


## The decoration of the tab bar, drawn over its background.
static func paint_bar(ci: Control, pal: Dictionary) -> void:
	var w := ci.size.x
	var h := ci.size.y
	var line := Color(pal["border"], 1.0)
	var acc := Color(pal["accent"], 1.0)
	var light := bool(pal.get("is_light", false))
	if More.bar(ci, pal):
		return
	match str(pal.get("bar", "")):
		"ruler":
			var hx := "#" + Color(pal["border"], 1.0).to_html(false)
			ci.draw_texture_rect(_tile("bargrid|" + hx, 50, 50, "<path d=\"M10.5 0v50M20.5 0v50M30.5 0v50M40.5 0v50M0 10.5h50M0 20.5h50M0 30.5h50M0 40.5h50\" stroke=\"%s\" stroke-opacity=\".10\"/><path d=\"M.5 0v50M0 .5h50\" stroke=\"%s\" stroke-opacity=\".26\"/>" % [hx, hx]), Rect2(0, 0, w, h), true)
			ci.draw_texture_rect(_tile("ruler|" + hx, 50, 9, "<path d=\"M.5 0v9M10.5 5v4M20.5 5v4M30.5 5v4M40.5 5v4\" stroke=\"%s\" stroke-opacity=\".75\"/>" % hx), Rect2(0, h - 9, w, 9), true)
			ci.draw_rect(Rect2(0, h - 1, w, 1), Color(line, 0.8))
		"halftone":
			var t := _halftone(Color(1, 1, 1, 0.42) if light else Color(acc, 0.5), 9, 3.0)
			ci.draw_texture_rect(t, Rect2(0, h - 3 - t.get_height(), w, t.get_height()), true)
			ci.draw_rect(Rect2(0, h - 3, w, 3), line)
		"bubbles":
			ci.draw_texture_rect(pattern(pal), Rect2(0, 0, w, h), true)
		"pencil":
			var hx := "#" + line.to_html(false)
			var t := _tile("pencil|" + hx, 160, 6, "<path d=\"M0 3.2C20 2.2 40 4.4 60 3.400S100 2.300 120 3.500s28 .6 40-.3\" fill=\"none\" stroke=\"%s\" stroke-width=\"2\"/>" % hx)
			ci.draw_texture_rect(t, Rect2(0, h - 5, w, 6), true)
		"title":
			var a: Color = pal["tab_bg"]
			ci.draw_texture_rect(_gradient("title|" + a.to_html(), [a, a.lerp(Color(0.10, 0.52, 0.82), 0.85 if light else 0.45)]), Rect2(0, 0, w, h), false)
			ci.draw_rect(Rect2(0, h - 2, w, 2), (pal["btn_bg"] as Color).lightened(0.5 if light else 0.2))
		"line":
			ci.draw_rect(Rect2(0, h - 1, w, 1), line)
		"swiss":
			ci.draw_rect(Rect2(0, h - 3, w, 3), line)
			ci.draw_rect(Rect2(0, h - 3, w * 0.22, 3), acc)
		"aurora":
			# Where the sky lies behind the whole window, the bar only lets it through.
			if not pal.has("sky"):
				var img := pattern(pal)
				ci.draw_texture_rect_region(img, Rect2(0, 0, w, h), Rect2(0, img.get_height() * 0.19, img.get_width(), img.get_height() * 0.31))
			ci.draw_rect(Rect2(0, h - 1, w, 1), Color(pal["border"], 0.3))
		"cassette", "nes", "neon", "frost":
			var kind: Array = {"cassette": ["cassette_rainbow", 4], "nes": ["nes_stripe", 4], "neon": ["neon_bar", 3], "frost": ["aurora_bar", 2]}[pal["bar"]]
			ci.draw_texture_rect(UiIcons.make_pixel_charm_icon(kind[0], 120.0), Rect2(0, h - kind[1], w, kind[1]), false)
		"forest":
			var t := UiIcons.make_pixel_charm_icon("forest_panorama", 240.0)
			ci.draw_texture_rect(t, Rect2(0, h - t.get_height(), w, t.get_height()), true, Color(1, 1, 1, 0.55))
		"scan":
			_scan(ci, Rect2(0, 0, w, h), acc, 0.10)
			ci.draw_rect(Rect2(0, h - 1, w, 1), Color(acc, 0.8))
		"leaf":
			ci.draw_rect(Rect2(0, h - 4, w, 1), Color(acc, 0.35))
			ci.draw_rect(Rect2(0, h - 2, w, 1), Color(acc, 0.7))
		_:
			ci.draw_rect(Rect2(0, h - 1, w, 1), Color(pal["border"], (pal["border"] as Color).a * 0.6))


static func _scan(ci: Control, r: Rect2, col: Color, a: float) -> void:
	var hx := "#" + Color(col, 1.0).to_html(false)
	ci.draw_texture_rect(_tile("scan|%s|%.2f" % [hx, a], 4, 4, "<rect width=\"4\" height=\"1\" fill=\"%s\" fill-opacity=\"%.2f\"/>" % [hx, a]), r, true)


## A faint pattern on toolbars and windows, between their background and what is on them.
static func paint_surface(ci: Control, pal: Dictionary, is_bar := false) -> void:
	var kind := str(pal.get("surface", ""))
	var much := Color(1, 1, 1, Tuning.ui_pattern)
	if kind == "" or much.a <= 0.0:
		return
	var bw := float(pal.get("border_w", 1))
	var r := Rect2(Vector2.ONE * bw, ci.size - Vector2.ONE * bw * 2.0)
	if More.surface(ci, pal, is_bar, r, much.a):
		return
	match kind:
		"grid":
			var hx := "#" + Color(pal["border"], 1.0).to_html(false)
			ci.draw_texture_rect(_tile("surfgrid|" + hx, 60, 60, "<path d=\"M12.5 0v60M24.5 0v60M36.5 0v60M48.5 0v60M0 12.5h60M0 24.5h60M0 36.5h60M0 48.5h60\" stroke=\"%s\" stroke-opacity=\".055\"/><path d=\"M.5 0v60M0 .5h60\" stroke=\"%s\" stroke-opacity=\".14\"/>" % [hx, hx]), r, true, much)
			# An inner frame, like the border of a drawing sheet.
			if not is_bar:
				ci.draw_rect(r.grow(-3.0), Color(pal["border"], minf(1.0, 0.22 * much.a)), false, 1.0)
		"halftone":
			var light := bool(pal.get("is_light", false))
			var t := _halftone(Color(1, 1, 1, 0.55) if is_bar and light else (Color(1.0, 0.80, 0.10, 0.5) if light else Color(pal["accent"], 0.22)), 7 if is_bar else 12, 2.7)
			var th := minf(t.get_height(), r.size.y)
			ci.draw_texture_rect(t, Rect2(r.position.x + 3, r.end.y - th, r.size.x - 6, th), true, much)
		"glass":
			var g := _gradient("glass", [Color(1, 1, 1, 0.10), Color(1, 1, 1, 0.0)], true)
			var rad := float(pal.get("hud_radius", 10))
			ci.draw_texture_rect(g, Rect2(r.position.x + rad, r.position.y, r.size.x - rad * 2.0, minf(28.0, r.size.y)), false, much)
		"bevel":
			var hi := (pal["btn_bg"] as Color).lightened(0.55 if bool(pal.get("is_light", false)) else 0.25)
			ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), hi)
			ci.draw_rect(Rect2(r.position, Vector2(2, r.size.y)), hi)
		"scan":
			_scan(ci, r, pal["accent"], 0.045 * much.a)


static func _svg_tex(key: String, svg: String) -> Texture2D:
	if not _made.has(key):
		var img := Image.new()
		if img.load_svg_from_string(svg, 1.0) != OK:
			return null
		_made[key] = ImageTexture.create_from_image(img)
	return _made[key]


static var _made: Dictionary = {}


## A tile for the note browser's background, or null.
static func pattern(pal: Dictionary) -> Texture2D:
	var kind := str(pal.get("pattern", ""))
	if kind == "":
		return null
	if pal.has("more"):
		return More.pattern(pal)
	var line := "#" + Color(pal["text"], 1.0).to_html(false)
	var acc := "#" + Color(pal["accent"], 1.0).to_html(false)
	var key := "%s|%s|%s" % [kind, line, acc]
	var wrap := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%d\" height=\"%d\" viewBox=\"0 0 %d %d\">%s</svg>"
	match kind:
		"grid":
			var g := "<path d=\"M0 .5h100M.5 0v100\" stroke=\"%s\" stroke-opacity=\".34\"/><path d=\"M0 20.5h100M0 40.5h100M0 60.5h100M0 80.5h100M20.5 0v100M40.5 0v100M60.5 0v100M80.5 0v100\" stroke=\"%s\" stroke-opacity=\".12\"/>" % [line, line]
			return _svg_tex(key, wrap % [100, 100, 100, 100, g])
		"dots":
			return _svg_tex(key, wrap % [24, 24, 24, 24, "<circle cx=\"12\" cy=\"12\" r=\"1.3\" fill=\"%s\" fill-opacity=\".2\"/>" % line])
		"halftone":
			return _svg_tex(key, wrap % [18, 18, 18, 18, "<g fill=\"%s\" fill-opacity=\".13\"><circle cx=\"4.5\" cy=\"4.5\" r=\"3\"/><circle cx=\"13.5\" cy=\"13.5\" r=\"3\"/></g>" % line])
		"weave":
			return _svg_tex(key, wrap % [4, 4, 4, 4, "<g fill=\"#000000\" fill-opacity=\".10\"><rect width=\"2\" height=\"2\"/><rect x=\"2\" y=\"2\" width=\"2\" height=\"2\"/></g>"])
		"bubbles":
			return _svg_tex(key, wrap % [150, 150, 150, 150, "<g fill=\"%s\" fill-opacity=\".08\"><circle cx=\"34\" cy=\"40\" r=\"20\"/><circle cx=\"112\" cy=\"28\" r=\"9\"/><circle cx=\"96\" cy=\"104\" r=\"28\"/><circle cx=\"26\" cy=\"118\" r=\"11\"/></g>" % acc])
		"aurora":
			if not _made.has(key):
				var w := 96
				var h := 60
				var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
				var a := Color.html(acc)
				var b := Color.from_hsv(wrapf(a.h + 0.24, 0, 1), 0.6, 0.95)
				var c := Color.from_hsv(wrapf(a.h - 0.12, 0, 1), 0.7, 0.85)
				for y in h:
					for x in w:
						var u := float(x) / w
						var v := float(y) / h
						var p := exp(-pow((v - 0.18 - 0.10 * sin(u * 5.0)) / 0.20, 2.0))
						var q := exp(-pow((v - 0.50 - 0.13 * sin(u * 4.0 + 1.6)) / 0.22, 2.0))
						var s := exp(-pow((v - 0.92 + 0.08 * sin(u * 6.0)) / 0.2, 2.0))
						var t := p + q + s
						var mix := (a * p + b * q + c * s) / maxf(0.001, t)
						img.set_pixel(x, y, Color(mix.r, mix.g, mix.b, clampf(t * 0.34, 0.0, 0.42)))
				_made[key] = ImageTexture.create_from_image(img)
			return _made[key]
	return null


## True when the pattern is one picture for the whole background instead of a tile.
static func pattern_fills(pal: Dictionary) -> bool:
	return str(pal.get("pattern", "")) == "aurora"


static func charm(pal: Dictionary, px: int) -> Texture2D:
	var want := str(pal.get("charm", ""))
	if want.begins_with("art/"):
		return More.charm(pal, px)
	var key := "charm|%s|%d" % [want, px]
	if _made.has(key):
		return _made[key]
	for p: Array in StickerLibrary.PACKS:
		if want.begins_with(str(p[0]) + "/"):
			for e: Array in p[1]:
				if e[0] == want.get_slice("/", 1):
					var img := Image.new()
					if img.load_svg_from_string(e[2], 1.0) != OK:
						return null
					var m := maxf(img.get_width(), img.get_height())
					img.load_svg_from_string(e[2], px / m)
					_made[key] = ImageTexture.create_from_image(img)
					return _made[key]
	return null

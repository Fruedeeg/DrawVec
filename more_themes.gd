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
	"cutting": ["Cutting Room", "classic_gray", "inter",
		{"btn_style": "inset", "bar": "timeline", "surface": "metal", "pattern": "film", "border_w": 1, "hud_radius": 5, "btn_radius": 3, "tab_radius": 3, "charm": "art/clapper", "shadow": 8},
		"d3d6d9 c6cacd b0b5b9 eceef0 bcc1c5 e2e5e7 f5f6f7 2f7fb8 7c8388 22262a a9aeb3 cdd1d4 bfc4c8 eef0f1 22262a",
		"26282b 1f2123 161718 3c4044 232527 303336 43474c e0a43a 0d0e0f d9dcdf 151617 1f2123 1a1c1e 2d3033 d9dcdf", "2f7fb8 3fa37a c0584a", "4f9fd0 5fc096 e0a43a"],
	"edition": ["Morning Edition", "remix", "fraunces",
		{"btn_style": "bare", "bar": "rules", "surface": "press", "pattern": "newsprint", "border_w": 1, "tab_style": "line", "charm": "art/ornament"},
		"fbf7ee f6f1e5 f1ebdc fffdf7 e9e2d0 f3ecdd ead9c0 a3261b 1d1a16 1d1a16 efe8d8 f8f3e8 f3edde fffdf7 1d1a16",
		"16202e 121b28 0e1520 24334a 172131 1f2c40 2e405d e8b45a c9b98f f4ecd8 0f1724 141e2c 111a27 1e2b3f f4ecd8", "", ""],
	"story": ["Story Time", "phosphor", "mali",
		{"btn_style": "chunky", "bar": "hills", "surface": "crayon", "pattern": "clouds", "border_w": 0, "hud_radius": 22, "btn_radius": 15, "tab_radius": 15, "hud_corners": [26, 18, 28, 20], "btn_corners": [16, 12, 17, 13], "charm": "art/house", "shadow": 7},
		"fffaf0 eaf6fb cdeaf6 fffdf6 e2f3f8 fff1d6 ffe0a8 ef7b5a 7a5c86 4b3a5c d9f0f8 fff6e6 eef8f6 ffffff 4b3a5c",
		"2c2a55 26244b 1b1a3a 45417d 2a2852 3a3769 504c8c ffd56b 8d86d6 f6f0ff 191836 26244b 201f42 383566 f6f0ff", "8fd08a 6fbf8b ffd56b ffffff", "4a4590 3a3678 ffe9a8 ffffff"],
	"candy": ["Candy Shop", "phosphor_fill", "fredoka",
		{"btn_style": "chunky", "bar": "icing", "surface": "sprinkles", "pattern": "sprinkles", "border_w": 0, "hud_radius": 24, "btn_radius": 18, "tab_radius": 18, "charm": "art/lollipop", "shadow": 9},
		"fff2f7 ffe3ef ffc4dc ffffff ffd9e8 ffe0ec d9fbef f0408a d9689c 5e2145 c9f3e6 fff2f7 ffe6f0 ffffff 5e2145",
		"43204f 391a45 2a1134 6b3480 3d1c4a 562c66 733d87 ff7ac0 b87ad0 ffeaf9 260f30 391a45 2f153a 50285f ffeaf9", "ff8fc0 7fe0c8 ffd166 8ec5ff", "ff7ac0 6fe3cf ffd166 8ec5ff"],
	"future": ["Sentinel City", "phosphor_fill", "saira",
		{"btn_style": "plate", "cut": true, "bar": "canopy", "surface": "chrome", "pattern": "skyline", "border_w": 1, "hud_radius": 16, "btn_radius": 10, "tab_radius": 12, "hud_corners": [18, 4, 18, 4], "btn_corners": [10, 2, 10, 2], "tab_corners": [12, 12, 0, 0], "charm": "art/city", "shadow": 8},
		"e9edf0 dde3e8 b9c4cd fff6ea c6d0d8 f7f9fa ffdfc2 e2571c 5a6b7d 1d2938 c9d3dc e3e9ee d4dce3 fbfcfd 1d2938",
		"1c2138 171b30 12162a 3a3a66 1f2542 2a3052 474a7c ff8438 7b86b8 fdeedd 10142a 1a1f38 151a30 283054 fdeedd", "e2571c ffb072 8fb7d9 3a4a68", "ff8438 ffd9a0 c14f8a 5f6fb8"],
	"moebius": ["Endless Desert", "phosphor", "delius",
		{"btn_style": "", "bar": "", "surface": "hatch", "pattern": "dunes", "border_w": 2, "hud_radius": 9, "btn_radius": 8, "tab_radius": 9, "charm": "art/crystal", "shadow": 0},
		"fdf0d8 f8e3c2 f2c9a0 fff8e8 f0d0a8 fff6e2 bfe3da d9694a 43304f 3a2a45 f7d9b4 fbe8c8 fbe6c6 fffaf0 3a2a45",
		"2a2247 241d3e 2f2858 5a4a86 362d62 3b3168 4c4182 f0a070 e9d3b0 fbeed8 241d40 2f2752 2a2248 3f3570 fbeed8", "6fc0b4 e8b48a d9694a f3dca6", "58b8b0 a8688a f0a070 ffd98f"],
	"poster": ["Poster Shop", "remix", "bricolage",
		{"btn_style": "bold", "bar": "shapes", "surface": "poster", "pattern": "shapes", "border_w": 2, "tab_style": "folder", "charm": "art/shapes"},
		"f7f1e3 f2c230 f2c230 f7f1e3 f7d978 ffffff cfe0ff e2432a 15161a 15161a f2c230 f7f1e3 efe7d3 ffffff 15161a",
		"1b1c22 1b1c22 2b55d4 1b1c22 1f3f9e 2a2c35 3b3e4a ff6a4d f7f1e3 f7f1e3 121317 1b1c22 16171c 282a33 f7f1e3", "e2432a 2b55d4 f2c230 15161a f7f1e3", "ff6a4d 4f7bff f2c230 f7f1e3 1b1c22"],
	"grimoire": ["Illuminated Grimoire", "phosphor", "cinzel",
		{"btn_style": "gilded", "bar": "gilded_rule", "surface": "clock_plate", "pattern": "newsprint", "border_w": 1, "hud_radius": 6, "btn_radius": 4, "tab_radius": 4, "tab_style": "line", "charm": "art/astrolabe", "shadow": 6},
		"f5ead1 ebdbb7 decaa0 faf2de e4d3ae f0e1bf e8cc94 9b2c2c 7a5a32 2e1f14 e2d1b0 f1e4c6 e6d6b4 faf2df 2e1f14",
		"261b13 1f160f 17100b 3d2b1c 221810 302217 4a3420 e8ba62 8c6a38 f5e6c8 140e09 1f160f 1a120c 302217 f5e6c8", "9b2c2c c99846 2b5b4c 4f3520", "e8ba62 c84b31 3da88c 6e4a2a"],
	"abyss": ["Deep Abyss", "solar", "orbitron",
		{"btn_style": "glass_orb", "bar": "aqua_line", "surface": "aqua_sheen", "pattern": "abyss_topo", "border_w": 1, "hud_radius": 18, "btn_radius": 14, "tab_radius": 14, "charm": "art/submarine", "shadow": 7},
		"e2f4f8 d0eaf2 b2dae6 f0fbff c2e4ee d8f0f6 aee8ee 0e8c9e 2e6e7d 0d2a34 9dd4e2 d8f0f6 c6e6ee f4fdff 0d2a34",
		"0d2834 0a202c 071822 144656 0c2c3a 123a48 1d586a 3ef0d8 2c7c8c d6fbf6 051219 0a202c 081a24 103442 d6fbf6", "0e8c9e c79a4b 1b5b70 4fe8d8", "3ef0d8 c79a4b 1c6880 7ef8ee"],
	"outrun": ["Outrun 1984", "neon_glow", "righteous",
		{"btn_style": "plate", "cut": true, "bar": "canopy", "surface": "chrome", "pattern": "skyline", "border_w": 2, "hud_radius": 10, "btn_radius": 6, "tab_radius": 8, "charm": "art/outrun_sun", "shadow": 8},
		"fce8f6 f8d2ee f2b4e4 fff4fc f6c6ec fce0f4 ffd2e4 e0218a 5a1e6e 2d1042 e8b8e6 f8d8f2 f2c4ea fff6fc 2d1042",
		"1d0c34 160828 110520 3b1462 200a38 2c104c 4a1b78 ff2e9c 2be8ff fff2fb 0c0318 160828 120622 260e42 fff2fb", "e0218a 0ea5c6 ffb02e 5a1e6e", "ff2e9c 2be8ff ffda4a 8a3ffc"],
	"nouveau": ["Belle Époque", "phosphor", "playfair",
		{"btn_style": "arch", "bar": "botanical_rule", "surface": "mucha_vine", "pattern": "mucha_botanical", "border_w": 1, "hud_radius": 18, "btn_radius": 14, "tab_radius": 14, "charm": "art/lotus", "shadow": 4},
		"f7f2e6 f0eadb e3e0cf fcf9f1 e7e3d3 f4efe2 ecdfd4 9e4d5c 9a8860 322c24 e8e5d8 f5f0e4 ede8da fdfbf5 322c24",
		"1c2520 161f1a 111814 28382f 19241e 212f27 33463c d6b978 827350 f2ece0 121915 17201b 141d18 223028 f2ece0", "7d967d c6a664 b4707c 9e4d5c", "d6b978 6c8f78 c0808e 9e4d5c"],
	"radar": ["Tactical Radar", "tabler", "michroma",
		{"btn_style": "riveted", "cut": true, "bar": "register", "surface": "crosses", "pattern": "crosses", "border_w": 1, "hud_radius": 4, "btn_radius": 2, "tab_radius": 2, "tab_style": "marks", "charm": "art/radar_scope", "shadow": 2},
		"e2eae2 d4e0d4 c2d2c2 f0f6f0 cad8ca d8e4d8 c0d8c0 1c7a44 3e5c48 16281c bed0be dee8de cddaca f2f8f2 16281c",
		"0d1b13 09140e 060f0a 183a26 0d2217 122c1e 1e4830 46f088 2c8c50 c8f8d8 050c08 09140e 07110c 11261a c8f8d8", "1c7a44 d97706 2f5b4a", "46f088 f59e0b 1f6a3c"],
	"ukiyoe": ["Edo Print", "mingcute", "playfair",
		{"btn_style": "gallery", "bar": "gallery_rule", "surface": "bokashi", "pattern": "edo_seigaiha", "border_w": 1, "hud_radius": 2, "btn_radius": 2, "tab_radius": 2, "tab_style": "line", "charm": "art/hanko", "shadow": 3},
		"f6f0e4 efe6d5 e5dbc7 fbf7ee ebe2cf f2ead9 e8dbcb 1d4470 5c6878 1e2836 e9e0cf f4ede0 ebe2d2 fcf8f1 1e2836",
		"152030 101926 0c131e 203148 142030 1b2a3e 283f5c d86246 7084a0 f2ebe0 0e1622 121c2b 101824 1c2c42 f2ebe0", "1d4470 b43c2f 5a82aa f6f0e4", "6e96be d86246 e2c06e f2ebe0"],
	"aero": ["Frutiger Aero", "solar", "quicksand",
		{"btn_style": "glass_orb", "bar": "aqua_line", "surface": "aqua_sheen", "pattern": "sky", "border_w": 1, "hud_radius": 22, "btn_radius": 18, "tab_radius": 18, "charm": "art/aero_orb", "shadow": 7},
		"edf8ff dcf0fc c0e4fa f8fdff d0eafc e4f4ff c4f0d8 0a84dc 6ab2e0 0d3452 b8e2f8 ecf7ff d8eefe ffffff 0d3452",
		"143046 102638 0b1c2c 225880 12344e 1a4668 286892 4ed4ff 6ac0ec e8f8ff 081622 102638 0c2030 183e5c e8f8ff", "0a84dc 42c46a 7ad8ff ffffff", "4ed4ff 5ce888 8ee4ff 1c527a"],
	"clockwork": ["Brass Clockwork", "tabler", "cinzel",
		{"btn_style": "riveted", "bar": "gilded_rule", "surface": "clock_plate", "pattern": "crosses", "border_w": 1, "hud_radius": 6, "btn_radius": 4, "tab_radius": 4, "charm": "art/gears", "shadow": 5},
		"efe3cc e4d2b2 d2bc94 f8efe0 d8c49e e8d8b8 f0d49c 9a5822 6c4a24 2c1d10 cfb892 eae0ca dcc9a4 f8f0e0 2c1d10",
		"2a1f16 221911 19120c 443220 261c13 36271a 523a24 d8a246 8c6430 f4e4c4 140e09 221911 1c140e 322418 f4e4c4", "9a5822 c89442 5c3c22", "d8a246 b86b35 f0ca78"],
	"cosmos": ["Celestial Observatory", "neon_glow", "cinzel",
		{"btn_style": "glass_orb", "bar": "gilded_rule", "surface": "dots", "pattern": "star_atlas", "border_w": 1, "hud_radius": 20, "btn_radius": 16, "tab_radius": 16, "charm": "art/orrery", "shadow": 7},
		"eef0fa e0e4f4 ced4ec f8f9ff d8def2 e4e8f8 d8d0f8 5a48b8 8084b8 1e1f40 c6cce6 eaedf8 dadff2 fafbff 1e1f40",
		"12162e 0d1024 090b1b 262c58 141838 1d2248 2f3670 f0d28c 5c64a8 f0f2ff 070916 0d1024 0a0d1e 1a1f42 f0f2ff", "5a48b8 d9a441 3e7ec4", "f0d28c 7ac4ff c084fc"],
	"zine": ["Punk Zine", "remix", "bangers",
		{"btn_style": "bold", "bar": "shapes", "surface": "poster", "pattern": "shapes", "border_w": 2, "hud_radius": 0, "btn_radius": 0, "tab_radius": 0, "tab_style": "folder", "charm": "art/bolt", "shadow": 4},
		"f4efe6 e8e2d5 e0d8c8 ffffff ded5c4 f7f2e8 ffd83d e6007a 141414 141414 d8d0c0 f2ede4 e6ded0 ffffff 141414",
		"1e1d20 18171a 121114 343238 222126 2b2930 48444e ff3ca8 f4efe6 f4efe6 0e0d10 18171a 141316 28262c f4efe6", "e6007a ffd83d 141414 00c2ff", "ff3ca8 ffe048 00e0ff f4efe6"],
	"klimt": ["Gilded Salon", "mingcute", "cinzel",
		{"btn_style": "gilded", "bar": "gilded_rule", "surface": "secession", "pattern": "secession_leaf", "border_w": 1, "hud_radius": 5, "btn_radius": 4, "tab_radius": 4, "charm": "art/klimt_eye", "shadow": 5},
		"f5efe2 ece3ce e0d5ba fbf7ec e8dfc8 f2ebd8 e7d9b4 9e7624 726242 262016 e5dcc8 f3ece0 eae1ce fcf8f0 262016",
		"1a1815 151311 100f0d 2c261d 191612 24201a 383024 cfae5e 746442 f0e8d4 11100e 161412 13110f 221e19 f0e8d4", "c8a042 245a46 284060 1c1812", "cfae5e 2e6e56 426088 12100e"],
	"vangogh": ["Provence", "phosphor", "fraunces",
		{"btn_style": "sketch_ink", "bar": "reed_rule", "surface": "reed_pen", "pattern": "reed_fields", "border_w": 1, "hud_radius": 10, "btn_radius": 6, "tab_radius": 6, "charm": "art/star_swirl", "shadow": 4},
		"f4efe2 ebe3d0 dcd3bc fbf7ee e3dac4 f1e9d6 f2dfb0 2b5294 424a5e 1f2636 e2dac6 f2ebda e6dfd0 fcf9f2 1f2636",
		"182238 131c2e 0f1626 24365c 17223a 1f2d4a 2d426c e6c462 6c86b0 f0ede4 101828 141e32 121b2d 1d2c4a f0ede4", "2b5294 c89e3c 6c8eb8 2b3c2c", "e6c462 5d88c4 f2e0a2 244032"],
	"mondrian": ["Studio Grid", "remix", "grotesk",
		{"btn_style": "gallery", "bar": "gallery_rule", "surface": "destijl_rule", "pattern": "mondrian_grid", "border_w": 1, "hud_radius": 0, "btn_radius": 0, "tab_radius": 0, "tab_style": "line", "charm": "art/destijl_box", "shadow": 0},
		"faf9f5 f4f2ec faf9f5 faf9f5 f0eee6 faf9f5 f4e8c4 c82c24 222222 181818 f4f2ec faf9f5 f2f0ea ffffff 181818",
		"18181a 141416 111113 28282d 1b1b1f 212126 303038 e6c438 4e4e56 f4f2ec 121214 161618 141416 1f1f24 f4f2ec", "c82c24 244ea8 e8c230 faf9f5", "d84438 4672d0 e6c438 18181a"],
	"kusama": ["Infinity Net", "phosphor_fill", "fredoka",
		{"btn_style": "arch", "bar": "gallery_rule", "surface": "infinity_net", "pattern": "kusama_nets", "border_w": 1, "hud_radius": 18, "btn_radius": 14, "tab_radius": 14, "charm": "art/pumpkin", "shadow": 4},
		"f7f3ec f0eae0 e5ded2 fcfaf6 ebe4d8 f5f0e8 f7dfd8 c83830 584e4a 241e1c eee7dc f7f2ea efe8de fdfbf8 241e1c",
		"1e1624 18111d 120d16 32223e 1c1424 281b32 3c294a e89aa8 74647e f4ede8 140e18 19121e 16101b 261b30 f4ede8", "c83830 241e1c d8a858 5c7e7a", "f0ece6 c83830 e89aa8 70607c"],
	"hilma": ["Tempera Study", "solar", "literata",
		{"btn_style": "arch", "bar": "botanical_rule", "surface": "sacred_arc", "pattern": "hilma_diagrams", "border_w": 1, "hud_radius": 20, "btn_radius": 15, "tab_radius": 15, "charm": "art/vesica", "shadow": 4},
		"f7f2e9 f1e9dc e6dfeb fdfaf4 ece6ee f5efe8 f6e2d0 4c78a8 7c7288 2c2638 eae3d8 f6f0e6 eee7dd fdfbf7 2c2638",
		"232032 1c1a29 151320 342e4c 211d30 2c2640 423a5e e8bc78 82789e f4eee6 161422 1d1a2a 191726 2b263e f4eee6", "4c78a8 d89878 c4a8c8 e8cf82", "6c98c8 e6a686 c4a2d2 e8cb78"],
	"hopper": ["Late Sun", "classic_gray", "serif",
		{"btn_style": "gallery", "bar": "gallery_rule", "surface": "sunbeam", "pattern": "hopper_blinds", "border_w": 1, "hud_radius": 2, "btn_radius": 2, "tab_radius": 2, "tab_style": "line", "charm": "art/diner_cup", "shadow": 4},
		"f1ece0 e8e1d0 dcd5c2 f8f4ea e2dac6 ece5d4 f2deb0 964a32 485c5a 202c2c dfd8c4 eee8da e4dccb f9f6ee 202c2c",
		"192626 142020 0f1818 273b3a 162424 1e2e2e 2c4240 e2b668 56726e f0e8d4 111b1b 162222 131d1d 1e2f2e f0e8d4", "2f5652 964a32 e0b868 586e74", "e2b668 ba6444 48706a f0e4c2"],
}

static var _built := {}
static var _made := {}


static func has(tid: String) -> bool:
	return LIST.has(tid)


static func base(tid: String) -> Dictionary:
	return _whole(tid, not tid in ["arcade", "matrix", "cutting", "future", "abyss", "outrun", "radar", "cosmos", "clockwork", "grimoire", "klimt", "vangogh", "hopper"])


## The other half, dark or light
static func variant(tid: String) -> Dictionary:
	return _whole(tid, tid in ["arcade", "matrix", "cutting", "future", "abyss", "outrun", "radar", "cosmos", "clockwork", "grimoire", "klimt", "vangogh", "hopper"])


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
		"timeline":
			_wave(ci, Rect2(0, h * 0.35, w, h * 0.6), ink)
			ci.draw_rect(Rect2(0, h - 9, w, 9), Color(0, 0, 0, 0.12 if light else 0.35))
			for i in ceili(w / 6.0):
				var long := i % 10 == 0
				ci.draw_rect(Rect2(i * 6.0, h - (9.0 if long else (6.0 if i % 5 == 0 else 3.0)), 1, 9), Color(pal["text"], 0.6 if long else 0.32))
			var at := roundf(w * 0.31)
			ci.draw_rect(Rect2(at, 0, 1, h), Color(acc, 0.55))
			ci.draw_colored_polygon([Vector2(at - 5, h - 12), Vector2(at + 6, h - 12), Vector2(at + 6, h - 7), Vector2(at + 0.5, h - 1), Vector2(at - 5, h - 7)], acc)
		"rules":
			ci.draw_rect(Rect2(0, h - 6, w, 3), line)
			ci.draw_rect(Rect2(0, h - 1, w, 1), line)
		"ribbon":
			ci.draw_rect(Rect2(0, h - 7, w, 4), ink[0])
			ci.draw_rect(Rect2(0, h - 3, w, 3), ink[1])
			for i in ceili(w / 14.0):
				ci.draw_rect(Rect2(5.0 + i * 14.0, h - 6, 5, 1), Color(1, 1, 1, 0.16))
		"hills":
			var body := ""
			if not light:
				for s: Array in [[30, 9, 1.3], [92, 14, 0.9], [150, 7, 1.1], [214, 12, 1.4], [262, 8, 0.8], [120, 18, 0.7]]:
					body += "<circle cx=\"%d\" cy=\"%d\" r=\"%.1f\" fill=\"%s\"/>" % [s[0], s[1], s[2], _hx(ink[2])]
			body += "<circle cx=\"246\" cy=\"24\" r=\"9\" fill=\"%s\"/>" % _hx(ink[2])
			body += "<path d=\"M0 30C30 16 60 18 90 28s70 6 100-4 60-6 110 6V44H0z\" fill=\"%s\"/><path d=\"M0 38C40 26 80 40 130 34S230 24 300 38V44H0z\" fill=\"%s\"/>" % [_hx(ink[0]), _hx(ink[1])]
			for tr: Array in [[58, 27], [70, 29], [176, 27], [284, 31]]:
				body += "<path d=\"M%d %dl4-11 4 11z\" fill=\"%s\"/>" % [tr[0], tr[1] + 4, _hx((ink[1] as Color).darkened(0.18))]
			_lay(ci, _svg("hills%s" % light + _hx(ink[0]), 300, 44, body), 300.0, Rect2(0, h - 44, w, 44), Color(1, 1, 1, 0.85))
		"icing":
			var c := _hx(ink[0])
			# Ten drops of different lengths, round below and hollow in between
			var drip := "<path d=\"M0 0H120V6"
			for d: float in [6.0, 11.0, 3.5, 8.0, 5.0, 13.0, 4.0, 9.0, 6.5, 3.0]:
				drip += "a2 2 0 0 0-4 0V%.1fa4 4 0 0 1-8 0V6" % (3.0 + d)
			drip += "z\" fill=\"%s\"/>" % c
			drip += "<path d=\"M0 1.200H120\" stroke=\"#fff\" stroke-opacity=\".45\" stroke-width=\"1.6\"/>"
			ci.draw_rect(Rect2(0, h - 23, w, 3), ink[0])
			_lay(ci, _svg("icing" + c, 120, 24, drip), 120.0, Rect2(0, h - 21, w, 21))
		"hazard":
			ci.draw_rect(Rect2(0, h - 8, w, 8), acc)
			_lay(ci, _svg("hazard" + _hx(ink[0]), 20, 8, "<path d=\"M0 8L8 0H18L10 8z\" fill=\"%s\"/>" % _hx(ink[0])), 20.0, Rect2(0, h - 8, w, 8))
			ci.draw_rect(Rect2(0, h - 9, w, 1), line)
		"shapes":
			_lay(ci, _svg("shapes" + _hx(ink[0]), 96, 12, _quarters(ink, 12.0, 8)), 96.0, Rect2(0, h - 12, w, 12))
			ci.draw_rect(Rect2(0, h - 14, w, 2), line)
		"tray":
			var m := Color(0.74, 0.77, 0.8) if light else Color(0.32, 0.38, 0.40)
			_shade(ci, "tray", [m.lightened(0.55), m, m.darkened(0.18), m.lightened(0.2)], Rect2(0, h - 7, w, 7))
			for i in 4:
				var x := w - 210.0 + i * 46.0
				ci.draw_rect(Rect2(x, h - 11, 34, 5), Color(0.96, 0.96, 0.96) if light else Color(0.85, 0.88, 0.88))
				ci.draw_rect(Rect2(x, h - 11, 10, 5), ink[i])
				ci.draw_rect(Rect2(x, h - 7, 34, 1), Color(0, 0, 0, 0.2))
		"gilded_rule":
			ci.draw_rect(Rect2(0, h - 3, w, 1), Color(acc, 0.55))
			ci.draw_rect(Rect2(0, h - 1, w, 1), Color(line, 0.32))
			for i in ceili(w / 96.0):
				ci.draw_rect(Rect2(i * 96.0 + 18.0, h - 4, 4, 3), Color(acc, 0.65))
		"botanical_rule":
			ci.draw_rect(Rect2(0, h - 1, w, 1), Color(acc, 0.38))
			for i in ceili(w / 120.0):
				ci.draw_circle(Vector2(i * 120.0 + 60.0, h - 1.5), 1.8, Color(acc, 0.55), true, -1.0, true)
		"reed_rule":
			var rpts := PackedVector2Array()
			for i in ceili(w / 14.0) + 1:
				rpts.append(Vector2(i * 14.0, h - 2.0 + sin(i * 1.1) * 1.0))
			if rpts.size() >= 2:
				ci.draw_polyline(rpts, Color(acc, 0.50), 1.2, true)
		"gallery_rule":
			ci.draw_rect(Rect2(0, h - 1, w, 1), Color(line, 0.34))
			ci.draw_rect(Rect2(0, h - 2, minf(56.0, w * 0.14), 2), Color(acc, 0.85))
		"aqua_line":
			_shade(ci, "aqline", [Color(1, 1, 1, 0.45 if light else 0.12), Color(acc, 0.18), Color(1, 1, 1, 0.0)], Rect2(0, 0, w, minf(h, 12.0)))
			ci.draw_rect(Rect2(0, h - 1, w, 1), Color(acc, 0.45))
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
		"metal":
			_lay(ci, _svg("metal%s" % light, 90, 6, "<g stroke=\"%s\" stroke-opacity=\".022\"><path d=\"M0 .5h40M52 .5h30M8 2.500h70M0 4.500h22M34 4.500h56\"/></g>" % ("#ffffff" if not light else "#000000")), 90.0, r, Color(1, 1, 1, much))
			ci.draw_rect(Rect2(r.position + Vector2(4, 0), Vector2(w - 8, 1)), Color(1, 1, 1, (0.7 if light else 0.14) * much))
			ci.draw_rect(Rect2(r.position + Vector2(4, h - 1), Vector2(w - 8, 1)), Color(0, 0, 0, 0.3 * much))
		"press":
			if not is_bar:
				ci.draw_rect(Rect2(r.position + Vector2(8, 5), Vector2(w - 16, 2)), Color(line, 0.85 * much))
				ci.draw_rect(Rect2(r.position + Vector2(8, 9), Vector2(w - 16, 1)), Color(line, 0.85 * much))
			else:
				ci.draw_rect(Rect2(r.position + Vector2(0, h - 4), Vector2(w, 1)), Color(line, 0.6 * much))
		"ruled":
			if not is_bar:
				_lay(ci, _svg("ruled" + _hx(line), 40, 24, "<path d=\"M0 23.500h40\" stroke=\"%s\" stroke-opacity=\".13\"/>" % _hx(line)), 40.0, r, Color(1, 1, 1, much))
				ci.draw_rect(Rect2(r.position + Vector2(7, 0), Vector2(1, h)), Color(acc, 0.45 * much))
			else:
				for i in 2:
					ci.draw_circle(r.position + Vector2(5, h * (0.32 + i * 0.36)), 2.6, Color(0, 0, 0, 0.32 * much), true, -1.0, true)
		"crayon":
			var body := "<path d=\"M0 3.500C12 1.500 22 5 36 3s24-1.500 40 .6 26-.8 44-.1\" fill=\"none\" stroke=\"%s\" stroke-width=\"2.6\" stroke-linecap=\"round\" stroke-opacity=\".55\"/>" % _hx(acc)
			var rad := float(pal.get("hud_radius", 20)) * 0.8
			_lay(ci, _svg("crayon" + _hx(acc), 120, 7, body), 120.0, Rect2(r.position.x + rad, r.position.y + 3, w - rad * 2.0, 7), Color(1, 1, 1, much))
		"sprinkles":
			var g := Rect2(r.position.x + 16, r.end.y - minf(34.0, h * 0.5), w - 32, minf(30.0, h * 0.45))
			_lay(ci, _sprinkle_tile(ink, 0.5 if light else 0.4), 90.0, g, Color(1, 1, 1, (0.55 if is_bar else 0.8) * much))
			ci.draw_rect(Rect2(r.position + Vector2(18, 4), Vector2(minf(60.0, w * 0.25), 4)), Color(1, 1, 1, (0.85 if light else 0.22) * much))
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
			_shade(ci, "chr", [Color(1, 1, 1, 0.55 if light else 0.13), Color(1, 1, 1, 0.05), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.10)], Rect2(r.position + Vector2(5, 1), Vector2(w - 10, h - 2 if is_bar else minf(h - 2, 120.0))))
			ci.draw_line(r.position + Vector2(3, 22), r.position + Vector2(22, 3), Color(acc, much), 2.0, true)
			ci.draw_rect(Rect2(r.position + Vector2(30, 0), Vector2(minf(120.0, w * 0.3), 2)), Color(acc, much))
			for i in 4:
				ci.draw_rect(Rect2(r.end - Vector2(26 + i * 9.0, 5), Vector2(6, 2)), Color(acc, (0.9 - i * 0.2) * much))
		"hatch":
			var g := minf(46.0, h * 0.3)
			for i in floori(g * 2.2 / 5.0):
				var d := 6.0 + i * 5.0
				var long := (d + 3.0 * sin(i * 2.1)) * (1.0 - i * 5.0 / (g * 2.6))
				ci.draw_line(r.end + Vector2(-d, -4), r.end + Vector2(-d + long * 0.5, -4 - long * 0.5), Color(line, 0.34 * much), 0.9, true)
			if not is_bar:
				ci.draw_rect(Rect2(r.position + Vector2(9, 5), Vector2(w - 18, 1)), Color(line, 0.35 * much))
		"poster":
			if not is_bar:
				var s := minf(150.0, minf(w, h) * 0.4)
				var a := 0.16 * much if light else 0.09 * much
				ci.draw_set_transform(r.end)
				var pts := PackedVector2Array([Vector2.ZERO])
				for i in 25:
					var t := PI + i / 24.0 * PI * 0.5
					pts.append(Vector2(cos(t), sin(t)) * s)
				ci.draw_colored_polygon(pts, Color(ink[2], a * 1.6))
				ci.draw_set_transform(Vector2.ZERO)
				ci.draw_rect(Rect2(r.position, Vector2(w, 5)), Color(ink[1], much))
				ci.draw_rect(Rect2(r.position, Vector2(w * 0.3, 5)), Color(ink[0], much))
		"gloss":
			var a := (0.5 if light else 0.05) * much
			ci.draw_set_transform(r.position)
			var g := minf(h, 220.0)
			ci.draw_colored_polygon([Vector2(w * 0.62, 1), Vector2(w * 0.78, 1), Vector2(w * 0.78 - g * 0.5, g - 1), Vector2(w * 0.62 - g * 0.5, g - 1)] if w * 0.62 > g * 0.5 else [Vector2(2, 1), Vector2(6, 1), Vector2(6, 4)], Color(0.86, 0.93, 0.97, a) if light else Color(1, 1, 1, a))
			ci.draw_set_transform(Vector2.ZERO)
		"secession":
			# Restrained Wiener Werkstätte gilded corner brackets & top hairline
			var ga := Color(acc, (0.55 if light else 0.65) * much)
			ci.draw_rect(Rect2(r.position + Vector2(14, 0), Vector2(maxf(0.0, w - 28), 1.5)), ga)
			ci.draw_rect(Rect2(r.position + Vector2(14, h - 1.5), Vector2(maxf(0.0, w - 28), 1.0)), Color(acc, 0.35 * much))
			for p: Vector2 in [Vector2(4, 4), Vector2(w - 11, 4), Vector2(4, h - 11), Vector2(w - 11, h - 11)]:
				ci.draw_rect(Rect2(r.position + p, Vector2(7, 7)), Color(acc, 0.14 * much))
				ci.draw_rect(Rect2(r.position + p, Vector2(7, 7)), ga, false, 1.0)
			if not is_bar:
				ci.draw_rect(Rect2(r.end - Vector2(26, 20), Vector2(4, 4)), Color(ink[1], 0.55 * much))
				ci.draw_rect(Rect2(r.end - Vector2(20, 20), Vector2(4, 4)), Color(acc, 0.55 * much))
		"mucha_vine":
			# Delicate lithograph inner corner arcs & top hairline
			var va := Color(acc, 0.42 * much)
			ci.draw_rect(Rect2(r.position + Vector2(18, 2), Vector2(maxf(0.0, w - 36), 1)), va)
			ci.draw_circle(r.position + Vector2(w * 0.5, 2.5), 2.2, Color(acc, 0.62 * much), true, -1.0, true)
			if not is_bar:
				var s_m := _svg("mvine" + _hx(acc), 44, 44, "<path d=\"M2 42C2 18 18 2 42 2\" fill=\"none\" stroke=\"%s\" stroke-opacity=\".36\" stroke-width=\"1.2\"/><path d=\"M6 42C6 22 22 6 42 6\" fill=\"none\" stroke=\"%s\" stroke-opacity=\".18\" stroke-width=\"0.9\"/><circle cx=\"14\" cy=\"14\" r=\"2.2\" fill=\"%s\" fill-opacity=\".42\"/>" % [_hx(acc), _hx(acc), _hx(acc)])
				if s_m != null:
					ci.draw_texture_rect(s_m, Rect2(r.position + Vector2(4, 4), Vector2(30, 30)), false, Color(1, 1, 1, much))
		"reed_pen":
			# Whispered hand-drawn reed-pen double margin & subtle curved top stroke
			var ra := Color(line, 0.36 * much)
			ci.draw_rect(Rect2(r.position + Vector2(8, 3), Vector2(maxf(0.0, w - 16), 1)), ra)
			if not is_bar:
				var r_svg := _svg("rpen" + _hx(acc), 120, 12, "<path d=\"M2 6C24 2 44 10 68 5s32 1 50-1\" fill=\"none\" stroke=\"%s\" stroke-opacity=\".28\" stroke-width=\"1.4\" stroke-linecap=\"round\"/>" % _hx(acc))
				if r_svg != null:
					ci.draw_texture_rect(r_svg, Rect2(r.position + Vector2(12, h - 12), Vector2(minf(120.0, w - 24), 10)), false, Color(1, 1, 1, much))
		"sunbeam":
			# Soft warm diagonal afternoon light wedge across top-right corner
			var sa := (0.16 if light else 0.08) * much
			var beam := PackedVector2Array([
				r.position + Vector2(w * 0.48, 0),
				r.position + Vector2(w * 0.88, 0),
				r.position + Vector2(w * 0.62, minf(h, 150.0)),
				r.position + Vector2(w * 0.24, minf(h, 150.0)),
			])
			ci.draw_colored_polygon(beam, Color(Color("f2c872"), sa))
			ci.draw_rect(Rect2(r.position + Vector2(0, 0), Vector2(w, 1)), Color(line, 0.40 * much))
			ci.draw_rect(Rect2(r.position + Vector2(0, 0), Vector2(minf(56.0, w * 0.25), 2)), Color(acc, 0.72 * much))
		"bokashi":
			# Gentle indigo/vermilion woodblock margin fade & crisp vermilion corner tick
			_shade(ci, "bok" + _hx(acc) + str(light), [Color(acc, (0.09 if light else 0.16) * much), Color(acc, 0.0)], Rect2(r.position, Vector2(w, minf(h, 38.0))))
			ci.draw_rect(Rect2(r.position + Vector2(0, 0), Vector2(w, 1)), Color(line, 0.35 * much))
			ci.draw_rect(Rect2(r.position + Vector2(0, 0), Vector2(4, minf(h, 24.0))), Color(ink[1] if ink.size() > 1 else acc, 0.78 * much))
		"infinity_net":
			# Restrained cluster of multi-scale dots tucked in bottom-right corner
			if not is_bar:
				var da := _hx(acc)
				var n_svg := _svg("inet" + da, 72, 48, "<g fill=\"%s\" fill-opacity=\".24\"><circle cx=\"62\" cy=\"38\" r=\"4.5\"/><circle cx=\"48\" cy=\"40\" r=\"3\"/><circle cx=\"56\" cy=\"26\" r=\"2.6\"/><circle cx=\"38\" cy=\"34\" r=\"1.8\"/><circle cx=\"64\" cy=\"18\" r=\"1.6\"/><circle cx=\"44\" cy=\"24\" r=\"1.2\"/><circle cx=\"28\" cy=\"41\" r=\"1.2\"/></g>" % da)
				if n_svg != null:
					ci.draw_texture_rect(n_svg, Rect2(r.end - Vector2(74, 50), Vector2(72, 48)), false, Color(1, 1, 1, much))
			ci.draw_rect(Rect2(r.position + Vector2(18, 2), Vector2(maxf(0.0, w - 36), 1)), Color(acc, 0.28 * much))
		"sacred_arc":
			# Pastel concentric half-arcs along the top edge
			var a_svg := _svg("sarc" + _hx(acc), 96, 26, "<path d=\"M8 26A40 40 0 0 1 88 26\" fill=\"none\" stroke=\"#4c78a8\" stroke-opacity=\".28\" stroke-width=\"1.2\"/><path d=\"M22 26A26 26 0 0 1 74 26\" fill=\"none\" stroke=\"#d89878\" stroke-opacity=\".32\" stroke-width=\"1.2\"/><circle cx=\"48\" cy=\"24\" r=\"4\" fill=\"#e8cf82\" fill-opacity=\".45\"/>")
			if a_svg != null and w > 100.0:
				ci.draw_texture_rect(a_svg, Rect2(Vector2(r.get_center().x - 48.0, r.position.y + 1), Vector2(96, 26)), false, Color(1, 1, 1, much))
			ci.draw_rect(Rect2(r.position + Vector2(20, 0), Vector2(maxf(0.0, w - 40), 1)), Color(acc, 0.28 * much))
		"destijl_rule":
			# Razor-sharp architectural top hairline with tiny proportioned color ticks
			ci.draw_rect(Rect2(r.position, Vector2(w, 1.5)), Color(line, 0.55 * much))
			ci.draw_rect(Rect2(r.position, Vector2(minf(46.0, w * 0.16), 2.5)), Color(Color("c82c24"), 0.85 * much))
			if w > 140.0:
				ci.draw_rect(Rect2(r.position + Vector2(w * 0.65, 0), Vector2(18, 2.5)), Color(Color("e8c230"), 0.85 * much))
				ci.draw_rect(Rect2(r.end.x - 28, r.position.y, 28, 2.5), Color(Color("244ea8"), 0.85 * much))
		"aqua_sheen":
			# Glossy liquid top catch-light capsule band
			var rad_aq := float(pal.get("hud_radius", 16)) * 0.6
			_shade(ci, "aqsh", [Color(1, 1, 1, (0.62 if light else 0.16) * much), Color(1, 1, 1, (0.08 if light else 0.02) * much), Color(acc, 0.0)], Rect2(r.position.x + rad_aq, r.position.y + 1, maxf(0.0, w - rad_aq * 2.0), minf(h * 0.42, 34.0)))
			ci.draw_rect(Rect2(r.position + Vector2(rad_aq, 1), Vector2(maxf(0.0, w - rad_aq * 2.0), 1)), Color(1, 1, 1, (0.85 if light else 0.30) * much))
		"clock_plate":
			# Engraved brass bezel hairline & subtle corner rivets
			var ba := Color(acc, (0.50 if light else 0.60) * much)
			ci.draw_rect(Rect2(r.position + Vector2(8, 2), Vector2(maxf(0.0, w - 16), 1)), ba)
			ci.draw_rect(Rect2(r.position + Vector2(8, h - 3), Vector2(maxf(0.0, w - 16), 1)), Color(line, 0.35 * much))
			for p: Vector2 in [Vector2(7, 7), Vector2(w - 7, 7), Vector2(7, h - 7), Vector2(w - 7, h - 7)]:
				ci.draw_circle(r.position + p, 1.8, ba, true, -1.0, true)
				ci.draw_circle(r.position + p + Vector2(-0.5, -0.5), 0.7, Color(1, 1, 1, 0.45 * much), true, -1.0, true)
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


static func _sprinkle_tile(ink: Array, a: float) -> Texture2D:
	var body := ""
	for s: Array in [[8, 10, 30], [30, 22, -40], [52, 8, 70], [74, 20, 10], [18, 32, -20], [44, 36, 50], [66, 38, -60], [84, 34, 25], [38, 2, 5]]:
		var c: Color = ink[(int(s[0]) / 8) % ink.size()]
		body += "<rect x=\"%d\" y=\"%d\" width=\"8\" height=\"3\" rx=\"1.500\" fill=\"%s\" fill-opacity=\"%.2f\" transform=\"rotate(%d %d %d)\"/>" % [s[0], s[1], _hx(c), a, s[2], s[0], s[1]]
	return _svg("spr" + _hx(ink[0]) + str(a), 90, 44, body)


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
		"film":
			w = 120.0
			h = 90.0
			s = "<g fill=\"%s\" fill-opacity=\".07\">" % tx
			for i in 6:
				s += "<rect x=\"%d\" y=\"4\" width=\"11\" height=\"8\" rx=\"2\"/><rect x=\"%d\" y=\"78\" width=\"11\" height=\"8\" rx=\"2\"/>" % [i * 20 + 5, i * 20 + 5]
			s += "</g><path d=\"M0 16.500h120M0 73.500h120\" stroke=\"%s\" stroke-opacity=\".08\"/>" % tx
		"newsprint":
			w = 220.0
			h = 60.0
			s = "<g stroke=\"%s\" stroke-opacity=\".05\" stroke-width=\"2\">" % tx
			for i in 7:
				s += "<path d=\"M14 %d h%d M124 %d h%d\"/>" % [i * 8 + 6, [84, 80, 84, 76, 84, 82, 50][i], i * 8 + 6, [84, 78, 84, 84, 70, 84, 84][i]]
			s += "</g><path d=\"M110.500 0v60M.5 0v60\" stroke=\"%s\" stroke-opacity=\".12\"/>" % tx
		"desk":
			w = 240.0
			h = 48.0
			s = "<g fill=\"none\" stroke=\"%s\" stroke-opacity=\".10\"><path d=\"M0 .5h240M0 24.500h240\"/><path d=\"M0 10c40-4 70 5 120 1s80-4 120-1M0 17c50 3 90-3 130 0s70 2 110 0M0 34c60-4 80 6 130 2s70-5 110-2M0 42c40 2 100-2 150 0s60 1 90 0\" stroke-opacity=\".06\"/><path d=\"M80.500 0v24M200.500 24v24\"/></g>" % _hx(Color.BLACK)
		"clouds":
			w = 240.0
			h = 180.0
			s = "<g fill=\"%s\" fill-opacity=\"%s\"><ellipse cx=\"58\" cy=\"54\" rx=\"38\" ry=\"14\"/><circle cx=\"48\" cy=\"44\" r=\"15\"/><circle cx=\"70\" cy=\"42\" r=\"12\"/><ellipse cx=\"178\" cy=\"132\" rx=\"32\" ry=\"11\"/><circle cx=\"172\" cy=\"124\" r=\"12\"/></g>" % ["#ffffff", ".6" if light else ".06"]
			for p: Array in [[128, 84, 5], [208, 78, 4], [24, 120, 4], [98, 156, 5]]:
				s += "<path d=\"M%d %dl1.400 3.200 3.400.3-2.600 2.300.8 3.400-3-1.800-3 1.800.8-3.400-2.600-2.300 3.400-.3z\" fill=\"%s\" fill-opacity=\"%s\"/>" % [p[0], p[1], _hx(ink[2]), ".9" if not light else ".8"]
		"sprinkles":
			w = 180.0
			h = 140.0
			for i in 26:
				var x := fmod(i * 67.0 + 11.0, 168.0) + 4.0
				var y := fmod(i * 41.0 + 23.0, 128.0) + 4.0
				s += "<rect x=\"%.1f\" y=\"%.1f\" width=\"9\" height=\"3.200\" rx=\"1.600\" fill=\"%s\" fill-opacity=\"%s\" transform=\"rotate(%d %.1f %.1f)\"/>" % [x, y, _hx(ink[i % ink.size()]), ".55" if light else ".4", i * 47 % 180, x, y]
		"hex":
			w = 48.0
			h = 83.14
			s = "<path d=\"M24 0L48 13.860V41.570L24 55.430 0 41.570V13.860zM0 41.570V13.860M24 55.430V83.140\" fill=\"none\" stroke=\"%s\" stroke-opacity=\".09\" stroke-width=\"1.200\"/>" % tx
		"shapes":
			# The left part stays calm, there is the title.
			w = 360.0
			h = 180.0
			var low := _hx(bg.darkened(0.07) if light else bg.lightened(0.05))
			s = "<path d=\"M0 0A90 90 0 0 1 90 90H0zM90 90H180L90 180z\" fill=\"%s\"/>" % low
			s += "<path d=\"M180 0H250A70 70 0 0 1 180 70z\" fill=\"%s\"/><circle cx=\"290\" cy=\"35\" r=\"25\" fill=\"%s\"/><path d=\"M325 0H360V35A35 35 0 0 1 325 0z\" fill=\"%s\"/>" % [_hx(ink[0]), _hx(ink[1]), _hx(ink[3])]
			s += "<path d=\"M0 180A45 45 0 0 1 90 180z\" fill=\"%s\"/><path d=\"M270 180V110A70 70 0 0 1 340 180z\" fill=\"%s\"/>" % [_hx(ink[1]), _hx(ink[0])]
		"dunes":
			w = 420.0
			h = 300.0
			var st := "stroke=\"%s\" stroke-opacity=\".28\" stroke-width=\"1.200\" stroke-linecap=\"round\"" % tx
			s = "<path d=\"M0 210c70-30 150-26 220-4s140 10 200-6\" fill=\"none\" %s/><path d=\"M0 262c90-22 170 10 250-4s120-18 170-6\" fill=\"none\" %s/>" % [st, st]
			for i in 15:
				s += "<path d=\"M%d %.1fl%d 6\" %s/>" % [i * 28 + 6, 222.0 + 8.0 * sin(i * 1.1), 9 + i % 4 * 3, st]
			s += "<g transform=\"translate(300 96)\"><path d=\"M0 0l16-9 20 4 8 12-15 12-22-3z\" fill=\"%s\" fill-opacity=\".5\"/><path d=\"M0 0l16-9 20 4 8 12-15 12-22-3zM16-9l4 15 24 1M20 6l-5 11\" fill=\"none\" %s/></g><g transform=\"translate(90 120)\"><path d=\"M0 0l9-5 11 3 3 6-9 6-11-2z\" fill=\"%s\" fill-opacity=\".5\" %s/></g>" % [_hx(ink[0]), st, _hx(ink[2]), st]
		"skyline":
			w = 480.0
			h = 320.0
			for k in 3:
				var top := 130.0 + k * 46.0
				s += "<path d=\"M0 320"
				for i in 16:
					var y := top + 58.0 * absf(sin(i * 2.7 + k * 1.9)) - (46.0 if (i * 5 + k) % 7 == 0 else 0.0)
					s += "L%d %.0fL%d %.0f" % [i * 30, y, i * 30 + 24, y]
				s += "L480 320z\" fill=\"%s\"/>" % _hx(bg.darkened(0.05 + 0.04 * k) if light else bg.lightened(0.025 + 0.02 * k))
			for i in 26:
				s += "<rect x=\"%d\" y=\"%d\" width=\"2\" height=\"4\" fill=\"%s\" fill-opacity=\".6\"/>" % [i * 83 % 470, 230 + i * 37 % 84, _hx(ink[1])]
		"smudge":
			w = 300.0
			h = 220.0
			s = "<g fill=\"none\" stroke-linecap=\"round\" stroke-opacity=\"%s\"><path d=\"M30 60c40-18 70 14 120-6\" stroke=\"%s\" stroke-width=\"9\"/><path d=\"M180 150c30 10 60-12 96 2\" stroke=\"%s\" stroke-width=\"12\"/><path d=\"M40 180c20-8 40 6 66-2\" stroke=\"%s\" stroke-width=\"7\"/></g>" % [".06" if light else ".07", _hx(ink[1]), _hx(ink[0]), _hx(ink[2])]
		"secession_leaf":
			w = 140.0
			h = 140.0
			var gx := _hx(pal["accent"])
			s = "<g fill=\"none\" stroke=\"%s\" stroke-opacity=\".08\" stroke-width=\"1\"><rect x=\"20\" y=\"20\" width=\"12\" height=\"12\"/><rect x=\"94\" y=\"88\" width=\"18\" height=\"18\"/><circle cx=\"70\" cy=\"70\" r=\"24\" stroke-opacity=\".06\"/><circle cx=\"70\" cy=\"70\" r=\"10\" stroke-opacity=\".05\"/><path d=\"M0 70h26M114 70h26M70 0v26M70 114v26\" stroke-opacity=\".05\"/></g>" % gx
		"mucha_botanical":
			w = 160.0
			h = 160.0
			var mx := _hx(pal["accent"])
			s = "<g fill=\"none\" stroke=\"%s\" stroke-opacity=\".075\" stroke-width=\"1.2\" stroke-linecap=\"round\"><path d=\"M20 140C40 100 60 80 80 40C100 80 120 100 140 140\"/><circle cx=\"80\" cy=\"32\" r=\"14\"/><path d=\"M80 46V120\"/><path d=\"M62 84C70 76 76 78 80 86C84 78 90 76 98 84\"/></g>" % mx
		"reed_fields":
			w = 180.0
			h = 120.0
			var rx := _hx(pal["text"])
			s = "<g fill=\"none\" stroke=\"%s\" stroke-opacity=\".07\" stroke-width=\"1.4\" stroke-linecap=\"round\"><path d=\"M10 22c20-6 36 6 58-2M92 34c22-8 42 4 68-4M24 68c28-10 52 8 82-2M118 82c18-6 36 4 54-2M18 104c24-4 44 6 70-4M104 16c10-2 20 2 32-1\"/></g>" % rx
		"edo_seigaiha":
			w = 100.0
			h = 50.0
			var ex := _hx(pal["text"])
			s = "<g fill=\"none\" stroke=\"%s\" stroke-opacity=\".075\" stroke-width=\"1\"><circle cx=\"50\" cy=\"50\" r=\"46\"/><circle cx=\"50\" cy=\"50\" r=\"34\"/><circle cx=\"50\" cy=\"50\" r=\"22\"/><circle cx=\"0\" cy=\"50\" r=\"46\"/><circle cx=\"0\" cy=\"50\" r=\"34\"/><circle cx=\"0\" cy=\"50\" r=\"22\"/><circle cx=\"100\" cy=\"50\" r=\"46\"/><circle cx=\"100\" cy=\"50\" r=\"34\"/><circle cx=\"100\" cy=\"50\" r=\"22\"/></g>" % ex
		"hopper_blinds":
			w = 160.0
			h = 160.0
			var hx_b := _hx(ink[2] if ink.size() > 2 else pal["accent"])
			s = "<g fill=\"%s\" fill-opacity=\"%s\"><polygon points=\"0,0 70,0 160,110 160,160 110,160 0,30\"/></g><path d=\"M0 80h160\" stroke=\"%s\" stroke-opacity=\".04\" stroke-width=\"1\"/>" % [hx_b, ".055" if light else ".04", tx]
		"hilma_diagrams":
			w = 180.0
			h = 180.0
			var hfx := _hx(pal["text"])
			s = "<g fill=\"none\" stroke=\"%s\" stroke-opacity=\".065\" stroke-width=\"1\"><circle cx=\"90\" cy=\"90\" r=\"58\"/><circle cx=\"90\" cy=\"90\" r=\"34\"/><path d=\"M90 18v144M18 90h144\" stroke-opacity=\".04\"/><path d=\"M48 90A42 42 0 0 1 132 90\" stroke=\"#4c78a8\" stroke-opacity=\".08\" stroke-width=\"1.4\"/></g>" % hfx
		"mondrian_grid":
			w = 240.0
			h = 240.0
			var mgx := _hx(pal["border"])
			s = "<path d=\"M72 0v240M0 164h240M192 0v164\" stroke=\"%s\" stroke-opacity=\".08\" stroke-width=\"1.5\"/><rect x=\"0\" y=\"164\" width=\"72\" height=\"76\" fill=\"#c82c24\" fill-opacity=\".045\"/><rect x=\"192\" y=\"0\" width=\"48\" height=\"52\" fill=\"#244ea8\" fill-opacity=\".045\"/>" % mgx
		"kusama_nets":
			w = 96.0
			h = 96.0
			var kx_p := _hx(pal["accent"])
			s = "<g fill=\"%s\" fill-opacity=\".075\"><circle cx=\"18\" cy=\"22\" r=\"6\"/><circle cx=\"66\" cy=\"18\" r=\"3.5\"/><circle cx=\"84\" cy=\"42\" r=\"2\"/><circle cx=\"42\" cy=\"58\" r=\"4.5\"/><circle cx=\"14\" cy=\"76\" r=\"2.8\"/><circle cx=\"74\" cy=\"80\" r=\"5.2\"/></g>" % kx_p
		"abyss_topo":
			w = 200.0
			h = 200.0
			var ax := _hx(pal["accent"])
			s = "<g fill=\"none\" stroke=\"%s\" stroke-opacity=\".07\" stroke-width=\"1\"><ellipse cx=\"100\" cy=\"100\" rx=\"82\" ry=\"48\" transform=\"rotate(-12 100 100)\"/><ellipse cx=\"100\" cy=\"100\" rx=\"56\" ry=\"30\" transform=\"rotate(-12 100 100)\"/><ellipse cx=\"100\" cy=\"100\" rx=\"28\" ry=\"14\" transform=\"rotate(-12 100 100)\"/></g>" % ax
		"star_atlas":
			w = 200.0
			h = 200.0
			var stx := _hx(pal["accent"])
			s = "<g fill=\"none\" stroke=\"%s\" stroke-opacity=\".07\" stroke-width=\"1\"><path d=\"M30 44L78 62L118 38L164 88M78 62L92 128L142 152\"/><circle cx=\"30\" cy=\"44\" r=\"2.2\" fill=\"%s\" fill-opacity=\".18\"/><circle cx=\"78\" cy=\"62\" r=\"3\" fill=\"%s\" fill-opacity=\".18\"/><circle cx=\"118\" cy=\"38\" r=\"2\" fill=\"%s\" fill-opacity=\".18\"/><circle cx=\"164\" cy=\"88\" r=\"2.5\" fill=\"%s\" fill-opacity=\".18\"/><circle cx=\"92\" cy=\"128\" r=\"2\" fill=\"%s\" fill-opacity=\".18\"/><circle cx=\"142\" cy=\"152\" r=\"2.2\" fill=\"%s\" fill-opacity=\".18\"/><circle cx=\"100\" cy=\"100\" r=\"78\" stroke-opacity=\".035\"/></g>" % [stx, stx, stx, stx, stx, stx, stx]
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
		"clapper":
			s = "<rect x=\"6\" y=\"25\" width=\"48\" height=\"30\" rx=\"3\" fill=\"%s\"/><g transform=\"rotate(-13 8 23)\"><rect x=\"6\" y=\"13\" width=\"48\" height=\"9\" rx=\"1.500\" fill=\"%s\"/><path d=\"M12 13h8l-5 9H7zM28 13h8l-5 9h-8zM44 13h8l-5 9h-8z\" fill=\"%s\"/></g><path d=\"M12 34h36M12 42h16M34 42h14\" stroke=\"%s\" stroke-width=\"2\" stroke-opacity=\".6\"/>" % [tx, tx, win, win]
		"ornament":
			s = "<g fill=\"none\" stroke=\"%s\" stroke-width=\"2\" stroke-linecap=\"round\"><path d=\"M4 30h12M44 30h12\"/><path d=\"M30 16c-9 4-9 10 0 14 9-4 9-10 0-14zM30 44c-9-4-9-10 0-14 9 4 9 10 0 14z\"/></g><circle cx=\"30\" cy=\"30\" r=\"3\" fill=\"%s\"/><circle cx=\"20\" cy=\"30\" r=\"1.800\" fill=\"%s\"/><circle cx=\"40\" cy=\"30\" r=\"1.800\" fill=\"%s\"/>" % [tx, acc, acc, acc]
		"key":
			s = "<circle cx=\"30\" cy=\"33\" r=\"25\" fill=\"#000\" fill-opacity=\".3\"/><circle cx=\"30\" cy=\"29\" r=\"25\" fill=\"#c9c4b8\"/><circle cx=\"30\" cy=\"29\" r=\"21\" fill=\"#1f1b16\"/><path d=\"M21 40h7M32 40h7M24.500 40L30 18.500 35.500 40M26.300 33h7.400\" fill=\"none\" stroke=\"#f4e6c5\" stroke-width=\"2.600\"/><path d=\"M13 20a20 20 0 0 1 12-10\" fill=\"none\" stroke=\"#fff\" stroke-opacity=\".35\" stroke-width=\"3\" stroke-linecap=\"round\"/>"
		"house":
			s = "<path d=\"M4 56c10-8 40-8 52 0z\" fill=\"%s\"/><rect x=\"17\" y=\"28\" width=\"26\" height=\"25\" rx=\"3\" fill=\"#fff3da\"/><path d=\"M12 31L30 13l18 18z\" fill=\"%s\" stroke=\"%s\" stroke-width=\"3\" stroke-linejoin=\"round\"/><rect x=\"26\" y=\"39\" width=\"9\" height=\"14\" rx=\"4.500\" fill=\"#8a6bb0\"/><circle cx=\"24\" cy=\"35\" r=\"2.600\" fill=\"%s\"/><circle cx=\"37\" cy=\"35\" r=\"2.600\" fill=\"%s\"/><path d=\"M50 5l1.900 4 4.400.5-3.200 3 .9 4.300-4-2.200-3.900 2.200.8-4.300-3.200-3 4.400-.5z\" fill=\"%s\"/>" % [_hx(ink[0]), "#ef7b5a", "#ef7b5a", _hx(ink[2]), _hx(ink[2]), _hx(ink[2])]
		"lollipop":
			s = "<path d=\"M33 36l13 21\" stroke=\"#fff\" stroke-width=\"5\" stroke-linecap=\"round\"/><path d=\"M33 36l13 21\" stroke=\"%s\" stroke-opacity=\".25\" stroke-width=\"1.500\"/><circle cx=\"25\" cy=\"23\" r=\"20\" fill=\"%s\"/><path d=\"M25 23c0-4 6-4 6 1 0 7-12 7-12-1 0-10 18-10 18 1 0 13-24 13-24-1\" fill=\"none\" stroke=\"#fff\" stroke-width=\"4\" stroke-linecap=\"round\"/><circle cx=\"16\" cy=\"12\" r=\"3\" fill=\"#fff\" fill-opacity=\".8\"/>" % [tx, _hx(ink[0])]
		"badge":
			s = "<path d=\"M12 4H56V44L46 56H4V14z\" fill=\"%s\"/><path d=\"M4 47h13L8 56H4zM24 47h9l-9 9h-9zM40 47h9l-3 9H31z\" fill=\"#14181b\" fill-opacity=\".9\"/><path d=\"M14 16h13v22H14zM18.500 20.500v13h4v-13zM32 16h17v7l-8 15h-5.500l8-15.500V20.500H32z\" fill=\"#14181b\" fill-rule=\"evenodd\"/>" % acc
		"city":
			s = "<path d=\"M4 6H46L56 16V54H14L4 44z\" fill=\"%s\"/><circle cx=\"38\" cy=\"24\" r=\"10\" fill=\"#ffe2b0\"/><path d=\"M4 44V34h6V22h5v-8l2-6 2 6v14h6v-6h6v18h7V28h5v12h13v14H14z\" fill=\"#1a1c38\"/><path d=\"M10 50c16-6 30-5 46-2\" fill=\"none\" stroke=\"#ffe2b0\" stroke-width=\"1.600\"/>" % acc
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
		"astrolabe":
			s = "<circle cx=\"30\" cy=\"30\" r=\"24\" fill=\"none\" stroke=\"%s\" stroke-width=\"2.4\"/><circle cx=\"30\" cy=\"30\" r=\"16\" fill=\"none\" stroke=\"%s\" stroke-width=\"1.6\"/><path d=\"M30 4v52M4 30h52M14 14l32 32M46 14L14 46\" stroke=\"%s\" stroke-width=\"1.3\"/><circle cx=\"30\" cy=\"30\" r=\"5\" fill=\"%s\"/>" % [acc, tx, acc, acc]
		"submarine":
			s = "<circle cx=\"30\" cy=\"30\" r=\"24\" fill=\"#1d3a46\" stroke=\"%s\" stroke-width=\"4\"/><circle cx=\"30\" cy=\"30\" r=\"17\" fill=\"#0d5c6c\"/><ellipse cx=\"24\" cy=\"23\" rx=\"7\" ry=\"4\" fill=\"#7ef8ee\" fill-opacity=\".45\"/><path d=\"M22 30h16M30 22v16\" stroke=\"#3ef0d8\" stroke-width=\"1.5\"/>" % "#c79a4b"
		"outrun_sun":
			s = "<circle cx=\"30\" cy=\"28\" r=\"22\" fill=\"#ff2e9c\"/><rect x=\"4\" y=\"28\" width=\"52\" height=\"4\" fill=\"#160828\"/><rect x=\"4\" y=\"36\" width=\"52\" height=\"3\" fill=\"#160828\"/><rect x=\"4\" y=\"43\" width=\"52\" height=\"2\" fill=\"#160828\"/><path d=\"M4 48h52M10 40l20 16M50 40L30 56\" stroke=\"#2be8ff\" stroke-width=\"2\"/>"
		"lotus":
			s = "<path d=\"M30 8c8 12 8 24 0 36-8-12-8-24 0-36z\" fill=\"%s\"/><path d=\"M12 24c12 4 18 12 18 22-10-2-18-10-18-22zM48 24c-12 4-18 12-18 22 10-2 18-10 18-22z\" fill=\"%s\"/><circle cx=\"30\" cy=\"42\" r=\"4\" fill=\"%s\"/>" % [acc, _hx(ink[0]), _hx(ink[1] if ink.size() > 1 else acc)]
		"radar_scope":
			s = "<circle cx=\"30\" cy=\"30\" r=\"25\" fill=\"#08180e\" stroke=\"%s\" stroke-width=\"2.2\"/><circle cx=\"30\" cy=\"30\" r=\"15\" fill=\"none\" stroke=\"%s\" stroke-opacity=\".45\"/><path d=\"M30 5v50M5 30h50\" stroke=\"%s\" stroke-opacity=\".35\"/><path d=\"M30 30L48 16\" stroke=\"%s\" stroke-width=\"2.5\"/><circle cx=\"40\" cy=\"22\" r=\"2.6\" fill=\"%s\"/>" % [acc, acc, acc, acc, acc]
		"hanko":
			s = "<rect x=\"8\" y=\"8\" width=\"44\" height=\"44\" rx=\"6\" fill=\"#b83226\" stroke=\"#f2e8d4\" stroke-width=\"2\"/><path d=\"M20 20h20M30 20v20M22 30h16\" stroke=\"#f2e8d4\" stroke-width=\"3\" stroke-linecap=\"round\"/>"
		"aero_orb":
			s = "<circle cx=\"30\" cy=\"30\" r=\"24\" fill=\"%s\"/><ellipse cx=\"30\" cy=\"18\" rx=\"15\" ry=\"8\" fill=\"#fff\" fill-opacity=\".55\"/><circle cx=\"30\" cy=\"30\" r=\"24\" fill=\"none\" stroke=\"#fff\" stroke-opacity=\".75\" stroke-width=\"2\"/>" % acc
		"gears":
			s = "<circle cx=\"23\" cy=\"33\" r=\"15\" fill=\"none\" stroke=\"#c89442\" stroke-width=\"6\" stroke-dasharray=\"5 3\"/><circle cx=\"42\" cy=\"20\" r=\"10\" fill=\"none\" stroke=\"#9a5822\" stroke-width=\"5\" stroke-dasharray=\"4 2.5\"/><circle cx=\"23\" cy=\"33\" r=\"5\" fill=\"#2c1d10\"/><circle cx=\"42\" cy=\"20\" r=\"3.5\" fill=\"#2c1d10\"/>"
		"orrery":
			s = "<ellipse cx=\"30\" cy=\"30\" rx=\"25\" ry=\"9\" transform=\"rotate(-18 30 30)\" fill=\"none\" stroke=\"%s\" stroke-width=\"2.2\"/><circle cx=\"30\" cy=\"30\" r=\"11\" fill=\"%s\"/><circle cx=\"49\" cy=\"23\" r=\"4\" fill=\"#7ac4ff\"/>" % [acc, acc]
		"bolt":
			s = "<rect x=\"4\" y=\"4\" width=\"52\" height=\"52\" fill=\"#141414\"/><path d=\"M34 6L12 34h16l-4 20 24-28H32z\" fill=\"%s\"/>" % acc
		"klimt_eye":
			s = "<rect x=\"4\" y=\"4\" width=\"52\" height=\"52\" rx=\"6\" fill=\"#1d160c\" stroke=\"#f0c44d\" stroke-width=\"3\"/><path d=\"M10 30c10-14 30-14 40 0-10 14-30 14-40 0z\" fill=\"#f0c44d\"/><circle cx=\"30\" cy=\"30\" r=\"7\" fill=\"#1d160c\"/><circle cx=\"30\" cy=\"30\" r=\"3\" fill=\"#2a7c5e\"/>"
		"star_swirl":
			s = "<circle cx=\"30\" cy=\"30\" r=\"26\" fill=\"#0d1834\"/><path d=\"M12 30c0-10 14-14 20-4s-2 18-10 14\" fill=\"none\" stroke=\"#5892e8\" stroke-width=\"4\" stroke-linecap=\"round\"/><circle cx=\"42\" cy=\"18\" r=\"7\" fill=\"#f6d052\"/>"
		"destijl_box":
			s = "<rect x=\"4\" y=\"4\" width=\"52\" height=\"52\" fill=\"#faf8f2\" stroke=\"#111\" stroke-width=\"4\"/><rect x=\"4\" y=\"4\" width=\"30\" height=\"30\" fill=\"#d42020\" stroke=\"#111\" stroke-width=\"3\"/><rect x=\"34\" y=\"34\" width=\"22\" height=\"22\" fill=\"#1c48b8\" stroke=\"#111\" stroke-width=\"3\"/><rect x=\"4\" y=\"34\" width=\"30\" height=\"22\" fill=\"#f5cf1e\" stroke=\"#111\" stroke-width=\"3\"/>"
		"pumpkin":
			s = "<ellipse cx=\"30\" cy=\"32\" rx=\"23\" ry=\"19\" fill=\"#ffdc3a\" stroke=\"#141414\" stroke-width=\"2.5\"/><circle cx=\"18\" cy=\"28\" r=\"3.6\" fill=\"#141414\"/><circle cx=\"30\" cy=\"24\" r=\"4.4\" fill=\"#141414\"/><circle cx=\"42\" cy=\"28\" r=\"3.6\" fill=\"#141414\"/><circle cx=\"23\" cy=\"38\" r=\"3\" fill=\"#141414\"/><circle cx=\"37\" cy=\"38\" r=\"3\" fill=\"#141414\"/><path d=\"M27 13l3-7 3 7\" fill=\"#141414\"/>"
		"vesica":
			s = "<circle cx=\"22\" cy=\"30\" r=\"18\" fill=\"#3e76b8\" fill-opacity=\".7\"/><circle cx=\"38\" cy=\"30\" r=\"18\" fill=\"#e8926a\" fill-opacity=\".7\"/><circle cx=\"30\" cy=\"30\" r=\"7\" fill=\"#f2d878\"/>"
		"diner_cup":
			s = "<rect x=\"4\" y=\"4\" width=\"52\" height=\"52\" rx=\"8\" fill=\"#112222\"/><rect x=\"14\" y=\"24\" width=\"26\" height=\"22\" rx=\"4\" fill=\"#f6ecd2\"/><path d=\"M40 28h5a5 5 0 0 1 0 10h-5\" fill=\"none\" stroke=\"#f6ecd2\" stroke-width=\"3\"/><path d=\"M22 18c0-4 4-4 4-8M31 18c0-4 4-4 4-8\" fill=\"none\" stroke=\"#f0b85c\" stroke-width=\"2.4\" stroke-linecap=\"round\"/>"
		_:
			return null
	var img := Image.new()
	if img.load_svg_from_string("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%.0f\" height=\"%.0f\" viewBox=\"0 0 %.0f %.0f\">%s</svg>" % [w, h, w, h, s], size_px / 60.0) != OK:
		return null
	_made[key] = ImageTexture.create_from_image(img)
	return _made[key]

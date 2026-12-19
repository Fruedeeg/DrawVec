class_name UiIcons
extends RefCounted

# Cross-platform crisp vector icons (Lucide ISC pack + custom vector glyphs).
const SVG_DATA: Dictionary = {
	"arrow_left": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m12 19-7-7 7-7\" /><path d=\"M19 12H5\" /></svg>",
	"arrow_up": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m5 12 7-7 7 7\" /><path d=\"M12 19V5\" /></svg>",
	"bold": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M6 12h9a4 4 0 0 1 0 8H7a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1h7a4 4 0 0 1 0 8\"/></svg>",
	"book_open": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M12 5v16\" /><path d=\"M20.001 19A2 2 0 0 0 22 17V5a2 2 0 0 0-1.999-2L16 3.002A5 5 0 0 0 12 5a5 5 0 0 0-4-2H4a2 2 0 0 0-2 2v12a2 2 0 0 0 1.999 2H8a5 5 0 0 1 4 2 5 5 0 0 1 4-2z\" /></svg>",
	"bring_front": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M5 3h14\" /><path d=\"m18 13-6-6-6 6\" /><path d=\"M12 7v14\" /></svg>",
	"chevron_down": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m6 9 6 6 6-6\" /></svg>",
	"chevron_right": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m9 18 6-6-6-6\" /></svg>",
	"close": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M18 6 6 18\" /><path d=\"m6 6 12 12\" /></svg>",
	"copy": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"14\" height=\"14\" x=\"8\" y=\"8\" rx=\"2\" ry=\"2\" /><path d=\"M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2\" /></svg>",
	"dashed": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M3 12h3.5\"/><path d=\"M10.25 12h3.5\"/><path d=\"M17.5 12H21\"/></svg>",
	"drag_duplicate": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><line x1=\"15\" x2=\"15\" y1=\"12\" y2=\"18\" /><line x1=\"12\" x2=\"18\" y1=\"15\" y2=\"15\" /><rect width=\"14\" height=\"14\" x=\"8\" y=\"8\" rx=\"2\" ry=\"2\" /><path d=\"M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2\" /></svg>",
	"eraser": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M21 21H8a2 2 0 0 1-1.42-.587l-3.994-3.999a2 2 0 0 1 0-2.828l10-10a2 2 0 0 1 2.829 0l5.999 6a2 2 0 0 1 0 2.828L12.834 21\" /><path d=\"m5.082 11.09 8.828 8.828\" /></svg>",
	"export_pdf": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M12 3v12\" /><path d=\"m17 8-5-5-5 5\" /><path d=\"M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4\" /></svg>",
	"file_text": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M6 22a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h8a2.4 2.4 0 0 1 1.704.706l3.588 3.588A2.4 2.4 0 0 1 20 8v12a2 2 0 0 1-2 2z\" /><path d=\"M14 2v5a1 1 0 0 0 1 1h5\" /><path d=\"M10 9H8\" /><path d=\"M16 13H8\" /><path d=\"M16 17H8\" /></svg>",
	"finger_draw": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M22 14a8 8 0 0 1-8 8\" /><path d=\"M18 11v-1a2 2 0 0 0-2-2 2 2 0 0 0-2 2\" /><path d=\"M14 10V9a2 2 0 0 0-2-2 2 2 0 0 0-2 2v1\" /><path d=\"M10 9.5V4a2 2 0 0 0-2-2 2 2 0 0 0-2 2v10\" /><path d=\"M18 11a2 2 0 1 1 4 0v3a8 8 0 0 1-8 8h-2c-2.8 0-4.5-.86-5.99-2.34l-3.6-3.6a2 2 0 0 1 2.83-2.82L7 15\" /></svg>",
	"flip_horizontal": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M8 3 4 7l4 4\" /><path d=\"M4 7h16\" /><path d=\"m16 21 4-4-4-4\" /><path d=\"M20 17H4\" /></svg>",
	"flip_vertical": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m21 16-4 4-4-4\" /><path d=\"M17 20V4\" /><path d=\"m3 8 4-4 4 4\" /><path d=\"M7 4v16\" /></svg>",
	"folder": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2Z\" /></svg>",
	"folder_open": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m6 14 1.5-2.9A2 2 0 0 1 9.24 10H20a2 2 0 0 1 1.94 2.5l-1.54 6a2 2 0 0 1-1.95 1.5H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h3.9a2 2 0 0 1 1.69.9l.81 1.2a2 2 0 0 0 1.67.9H18a2 2 0 0 1 2 2v2\" /></svg>",
	"grip": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><circle cx=\"9\" cy=\"12\" r=\"1\" /><circle cx=\"9\" cy=\"5\" r=\"1\" /><circle cx=\"9\" cy=\"19\" r=\"1\" /><circle cx=\"15\" cy=\"12\" r=\"1\" /><circle cx=\"15\" cy=\"5\" r=\"1\" /><circle cx=\"15\" cy=\"19\" r=\"1\" /></svg>",
	"highlighter": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m9 11-6 6v3h9l3-3\" /><path d=\"m22 12-4.6 4.6a2 2 0 0 1-2.8 0l-5.2-5.2a2 2 0 0 1 0-2.8L14 4\" /></svg>",
	"image": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"18\" height=\"18\" x=\"3\" y=\"3\" rx=\"2\" ry=\"2\" /><circle cx=\"9\" cy=\"9\" r=\"2\" /><path d=\"m21 15-3.086-3.086a2 2 0 0 0-2.828 0L6 21\" /></svg>",
	"import_pdf": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M12 15V3\" /><path d=\"M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4\" /><path d=\"m7 10 5 5 5-5\" /></svg>",
	"italic": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><line x1=\"19\" x2=\"10\" y1=\"4\" y2=\"4\" /><line x1=\"14\" x2=\"5\" y1=\"20\" y2=\"20\" /><line x1=\"15\" x2=\"9\" y1=\"4\" y2=\"20\" /></svg>",
	"layout_grid": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect width=\"7\" height=\"7\" x=\"3\" y=\"3\" rx=\"1\"/><rect width=\"7\" height=\"7\" x=\"14\" y=\"3\" rx=\"1\"/><rect width=\"7\" height=\"7\" x=\"14\" y=\"14\" rx=\"1\"/><rect width=\"7\" height=\"7\" x=\"3\" y=\"14\" rx=\"1\"/></svg>",
	"select_all_pages": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M15 2H6a2 2 0 0 0-2 2v12\"/><path d=\"M19 6H9a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8Z\"/></svg>",
	"lasso": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M3.704 14.467a10 8 0 1 1 3.115 2.375\" /><path d=\"M7 22a5 5 0 0 1-2-3.994\" /><circle cx=\"5\" cy=\"16\" r=\"2\" /></svg>",
	"lasso_eraser": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M9.5 16.5C5.2 16.5 2.5 13.8 2.5 10c0-3.8 3.6-7 8.5-7 3.8 0 6.8 1.9 7.5 4.8\" stroke-dasharray=\"2.5 2.5\"/><path d=\"m15 11 5.5 5.5a1.2 1.2 0 0 1 0 1.7L18 20.7a1.2 1.2 0 0 1-1.7 0l-4-4a1.2 1.2 0 0 1 0-1.7z\"/></svg>",
	"lasso_highlighter": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M9.5 16.5C5.2 16.5 2.5 13.8 2.5 10c0-3.8 3.6-7 8.5-7 3.8 0 6.8 1.9 7.5 4.8\" stroke-dasharray=\"2.5 2.5\"/><path d=\"m14 14 5-5 3 3-5 5-3.5.5z\"/><path d=\"m12.5 18.5-2 2\"/></svg>",
	"library": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m16 6 4 14\" /><path d=\"M12 6v14\" /><path d=\"M8 8v12\" /><path d=\"M4 4v16\" /></svg>",
	"lock": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect width=\"18\" height=\"11\" x=\"3\" y=\"11\" rx=\"2\" ry=\"2\"/><path d=\"M7 11V7a5 5 0 0 1 10 0v4\"/></svg>",
	"more_horizontal": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><circle cx=\"12\" cy=\"12\" r=\"1\" /><circle cx=\"19\" cy=\"12\" r=\"1\" /><circle cx=\"5\" cy=\"12\" r=\"1\" /></svg>",
	"more_vertical": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><circle cx=\"12\" cy=\"12\" r=\"1\" /><circle cx=\"12\" cy=\"5\" r=\"1\" /><circle cx=\"12\" cy=\"19\" r=\"1\" /></svg>",
	"panel_left": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"18\" height=\"18\" x=\"3\" y=\"3\" rx=\"2\" /><path d=\"M9 3v18\" /></svg>",
	"panel_right": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"18\" height=\"18\" x=\"3\" y=\"3\" rx=\"2\" /><path d=\"M15 3v18\" /></svg>",
	"paperclip": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m16 6-8.414 8.586a2 2 0 0 0 2.829 2.829l8.414-8.586a4 4 0 1 0-5.657-5.657l-8.379 8.551a6 6 0 1 0 8.485 8.485l8.379-8.551\" /></svg>",
	"paste": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M12 14h8\" /><path d=\"M16 4h2a2 2 0 0 1 2 2v2.37\" /><path d=\"m17 17 3-3-3-3\" /><path d=\"M8 4H6a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-.37\" /><rect x=\"8\" y=\"2\" width=\"8\" height=\"4\" rx=\"1\" /></svg>",
	"pen": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M21.174 6.812a1 1 0 0 0-3.986-3.987L3.842 16.174a2 2 0 0 0-.5.83l-1.321 4.352a.5.5 0 0 0 .623.622l4.353-1.32a2 2 0 0 0 .83-.497z\" /><path d=\"m15 5 4 4\" /></svg>",
	"pin": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M12 17v5\" /><path d=\"M9 10.76a2 2 0 0 1-1.11 1.79l-1.78.9A2 2 0 0 0 5 15.24V16a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-.76a2 2 0 0 0-1.11-1.79l-1.78-.9A2 2 0 0 1 15 10.76V7a1 1 0 0 1 1-1 2 2 0 0 0 0-4H8a2 2 0 0 0 0 4 1 1 0 0 1 1 1z\" /></svg>",
	"plus": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M5 12h14\" /><path d=\"M12 5v14\" /></svg>",
	"redo": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m15 14 5-5-5-5\" /><path d=\"M20 9H9.5A5.5 5.5 0 0 0 4 14.5 5.5 5.5 0 0 0 9.5 20H13\" /></svg>",
	"rotate_cw": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M21 12a9 9 0 1 1-9-9c2.52 0 4.93 1 6.74 2.74L21 8\" /><path d=\"M21 3v5h-5\" /></svg>",
	"send_back": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M12 17V3\" /><path d=\"m6 11 6 6 6-6\" /><path d=\"M19 21H5\" /></svg>",
	"shape_circle": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><circle cx=\"12\" cy=\"12\" r=\"10\" /></svg>",
	"shape_curve": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><circle cx=\"19\" cy=\"5\" r=\"2\" /><circle cx=\"5\" cy=\"19\" r=\"2\" /><path d=\"M5 17A12 12 0 0 1 17 5\" /></svg>",
	"shape_line": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><line x1=\"5\" y1=\"19\" x2=\"19\" y2=\"5\"/><circle cx=\"5\" cy=\"19\" r=\"1.5\" fill=\"#ffffff\"/><circle cx=\"19\" cy=\"5\" r=\"1.5\" fill=\"#ffffff\"/></svg>",
	"shape_rect": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"18\" height=\"18\" x=\"3\" y=\"3\" rx=\"2\" /></svg>",
	"shape_triangle": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M13.73 4a2 2 0 0 0-3.46 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3Z\" /></svg>",
	"strikethrough": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M16 4H9a3 3 0 0 0-2.83 4\" /><path d=\"M14 12a4 4 0 0 1 0 8H6\" /><line x1=\"4\" x2=\"20\" y1=\"12\" y2=\"12\" /></svg>",
	"text": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M12 4v16\" /><path d=\"M4 7V5a1 1 0 0 1 1-1h14a1 1 0 0 1 1 1v2\" /><path d=\"M9 20h6\" /></svg>",
	"trash": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M10 11v6\" /><path d=\"M14 11v6\" /><path d=\"M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6\" /><path d=\"M3 6h18\" /><path d=\"M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2\" /></svg>",
	"underline": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M6 4v6a6 6 0 0 0 12 0V4\" /><line x1=\"4\" x2=\"20\" y1=\"20\" y2=\"20\" /></svg>",
	"undo": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M9 14 4 9l5-5\" /><path d=\"M4 9h10.5a5.5 5.5 0 0 1 5.5 5.5 5.5 5.5 0 0 1-5.5 5.5H11\" /></svg>",
}

static var _cache: Dictionary = {}
static var current_icon_set: String = "lucide"  # "lucide", "phosphor", "remix", "pixel", "flat_color", "colorful_lucide"
static var light_ui_mode: bool = false
static var custom_mono_hex: String = ""  # Optional theme tint for monochrome packs (e.g. phosphor green for CRT)

const ICON_SET_IDS := ["lucide", "phosphor", "remix", "pixel", "flat_color", "colorful_lucide"]
const ICON_SET_NAMES := {
	"lucide": "Lucide (Minimal)",
	"phosphor": "Phosphor Duotone",
	"remix": "Remix Solid",
	"pixel": "Pixel Art (Retro)",
	"flat_color": "Flat Color (Multi-Color)",
	"colorful_lucide": "Lucide Colorful"
}

const COLORFUL_PALETTE: Dictionary = {
	"pen": "#38bdf8",
	"highlighter": "#facc15",
	"lasso_highlighter": "#fbbf24",
	"eraser": "#fb7185",
	"lasso_eraser": "#f43f5e",
	"lasso": "#a78bfa",
	"text": "#34d399",
	"dashed": "#22d3ee",
	"shape_line": "#22d3ee",
	"shape_rect": "#38bdf8",
	"shape_circle": "#818cf8",
	"shape_triangle": "#c084fc",
	"shape_curve": "#2dd4bf",
	"plus": "#4ade80",
	"undo": "#60a5fa",
	"redo": "#60a5fa",
	"copy": "#2dd4bf",
	"drag_duplicate": "#34d399",
	"paste": "#a78bfa",
	"trash": "#f87171",
	"pin": "#fb923c",
	"lock": "#f59e0b",
	"folder": "#fbbf24",
	"folder_open": "#f59e0b",
	"book_open": "#38bdf8",
	"library": "#818cf8",
	"file_text": "#93c5fd",
	"image": "#e879f9",
	"import_pdf": "#f472b6",
	"export_pdf": "#4ade80",
	"layout_grid": "#38bdf8",
	"select_all_pages": "#c084fc",
	"bring_front": "#60a5fa",
	"send_back": "#818cf8",
	"rotate_cw": "#2dd4bf",
	"finger_draw": "#fb923c",
	"bold": "#f8fafc",
	"italic": "#f8fafc",
	"underline": "#f8fafc",
	"strikethrough": "#f8fafc",
	"panel_left": "#60a5fa",
	"panel_right": "#60a5fa",
	"paperclip": "#94a3b8",
	"close": "#f87171"
}

const PASTEL_PALETTE: Dictionary = {
	"pen": "#7dd3fc",
	"highlighter": "#fde68a",
	"lasso_highlighter": "#fcd34d",
	"eraser": "#fda4af",
	"lasso_eraser": "#fca5a5",
	"lasso": "#c4b5fd",
	"text": "#6ee7b7",
	"dashed": "#67e8f9",
	"shape_line": "#67e8f9",
	"shape_rect": "#93c5fd",
	"shape_circle": "#a5b4fc",
	"shape_triangle": "#d8b4fe",
	"shape_curve": "#5eead4",
	"plus": "#86efac",
	"undo": "#93c5fd",
	"redo": "#93c5fd",
	"copy": "#5eead4",
	"drag_duplicate": "#6ee7b7",
	"paste": "#c4b5fd",
	"trash": "#fca5a5",
	"pin": "#fdba74",
	"lock": "#fcd34d",
	"folder": "#fde68a",
	"folder_open": "#fcd34d",
	"book_open": "#7dd3fc",
	"library": "#a5b4fc",
	"file_text": "#bfdbfe",
	"image": "#f0abfc",
	"import_pdf": "#f9a8d4",
	"export_pdf": "#86efac",
	"layout_grid": "#7dd3fc",
	"select_all_pages": "#d8b4fe",
	"bring_front": "#93c5fd",
	"send_back": "#a5b4fc",
	"rotate_cw": "#5eead4",
	"finger_draw": "#fdba74",
	"close": "#fca5a5"
}


static func set_icon_set(set_id: String) -> void:
	if set_id == "minimal":
		set_id = "lucide"
	elif set_id == "bold":
		set_id = "remix"
	elif set_id == "colorful" or set_id == "pastel":
		set_id = "flat_color"
	if not (set_id in ICON_SET_IDS):
		set_id = "lucide"
	if current_icon_set != set_id:
		current_icon_set = set_id
		_cache.clear()


static func set_light_ui_mode(is_light: bool, mono_hex_override: String = "") -> void:
	if light_ui_mode != is_light or custom_mono_hex != mono_hex_override:
		light_ui_mode = is_light
		custom_mono_hex = mono_hex_override
		_cache.clear()


static func _normalize_svg_24(svg: String) -> String:
	# Ensure root <svg> has width="24" height="24" while preserving its original viewBox
	var gt := svg.find(">")
	if gt <= 0:
		return svg
	var head := svg.substr(0, gt)
	var body := svg.substr(gt)
	var rx_w := RegEx.new()
	rx_w.compile("width=\"[^\"]+\"")
	head = rx_w.sub(head, "width=\"24\"", false)
	var rx_h := RegEx.new()
	rx_h.compile("height=\"[^\"]+\"")
	head = rx_h.sub(head, "height=\"24\"", false)
	return head + body


static func _styled_svg(icon_name: String, raw_svg: String) -> String:
	var mono_hex := custom_mono_hex if not custom_mono_hex.is_empty() else ("#1e293b" if light_ui_mode else "#ffffff")
	if current_icon_set == "flat_color":
		return _normalize_svg_24(raw_svg)
	if current_icon_set in ["phosphor", "remix", "pixel"]:
		var norm := _normalize_svg_24(raw_svg)
		return norm.replace("currentColor", mono_hex)
	if current_icon_set == "lucide":
		return raw_svg.replace("#ffffff", mono_hex)
	# colorful_lucide
	var hex: String = str(COLORFUL_PALETTE.get(icon_name, mono_hex))
	if light_ui_mode and hex != mono_hex:
		var c := Color.html(hex)
		hex = "#" + c.darkened(0.28).to_html(false)
	var out_c := raw_svg.replace("#ffffff", hex)
	out_c = out_c.replace("fill=\"none\"", "fill=\"%s\" fill-opacity=\"0.22\"" % hex)
	out_c = out_c.replace("stroke-width=\"2\"", "stroke-width=\"2.15\"")
	return out_c


static func get_icon(icon_name: String, size_px: float = 20.0) -> Texture2D:
	var key := "%s_%d_%s_%s_%.2f" % [current_icon_set, 1 if light_ui_mode else 0, custom_mono_hex, icon_name, size_px]
	if _cache.has(key):
		return _cache[key]
	var raw_svg := ""
	if IconPacksData.PACKS.has(current_icon_set):
		var pack_dict: Dictionary = IconPacksData.PACKS[current_icon_set]
		raw_svg = str(pack_dict.get(icon_name, ""))
	if raw_svg.is_empty():
		raw_svg = str(SVG_DATA.get(icon_name, ""))
	if raw_svg.is_empty():
		return null
	var svg := _styled_svg(icon_name, raw_svg)
	var scale := maxf(0.25, size_px / 24.0)
	var tex := DPITexture.create_from_string(svg, scale)
	_cache[key] = tex
	return tex


static func apply_button_icon(btn: Button, icon_name: String, size_px: float = 20.0, text: String = "") -> void:
	if btn == null:
		return
	btn.set_meta("_ui_icon_name", icon_name)
	btn.set_meta("_ui_icon_size", size_px)
	btn.icon = get_icon(icon_name, size_px)
	btn.text = text
	if text.is_empty():
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT


static func make_icon_rect(icon_name: String, size_px: float = 16.0, tint: Color = Color.WHITE) -> TextureRect:
	var tr := TextureRect.new()
	tr.set_meta("_ui_icon_name", icon_name)
	tr.set_meta("_ui_icon_size", size_px)
	tr.texture = get_icon(icon_name, size_px)
	tr.custom_minimum_size = Vector2(size_px, size_px)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.modulate = tint
	return tr


static func refresh_tree_icons(root_node: Node) -> void:
	if root_node == null:
		return
	if root_node is Button and root_node.has_meta("_ui_icon_name"):
		var b := root_node as Button
		b.icon = get_icon(str(b.get_meta("_ui_icon_name")), float(b.get_meta("_ui_icon_size", 20.0)))
	elif root_node is TextureRect and root_node.has_meta("_ui_icon_name"):
		var tr := root_node as TextureRect
		tr.texture = get_icon(str(tr.get_meta("_ui_icon_name")), float(tr.get_meta("_ui_icon_size", 16.0)))
	for ch in root_node.get_children():
		refresh_tree_icons(ch)


static func smooth_stylebox(sb: StyleBoxFlat, detail: int = 20, aa_size: float = 1.2) -> StyleBoxFlat:
	if sb == null:
		return null
	sb.corner_detail = detail
	sb.anti_aliasing = (aa_size > 0.0)
	if aa_size > 0.0:
		sb.anti_aliasing_size = aa_size
	return sb


static func apply_smooth_theme(ctrl: Control, detail: int = 20, aa_size: float = 1.2) -> void:
	if ctrl == null:
		return
	var t: Theme = ctrl.theme.duplicate() if ctrl.theme != null else Theme.new()
	var def_t := ThemeDB.get_default_theme()
	if def_t != null:
		var types := ["Button", "CheckButton", "CheckBox", "OptionButton", "MenuButton", "LineEdit", "TextEdit", "Panel", "PanelContainer", "PopupMenu", "PopupPanel", "HSlider", "VSlider", "TabContainer", "TabBar", "ScrollContainer", "ProgressBar"]
		for tn in types:
			for sn in def_t.get_stylebox_list(tn):
				var sb := def_t.get_stylebox(sn, tn)
				if sb is StyleBoxFlat:
					var dup := sb.duplicate() as StyleBoxFlat
					smooth_stylebox(dup, detail, aa_size)
					t.set_stylebox(sn, tn, dup)
	ctrl.theme = t

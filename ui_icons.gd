class_name UiIcons
extends RefCounted

# Cross-platform crisp vector icons (Lucide ISC pack + custom vector glyphs).
const SVG_DATA: Dictionary = {
	"blank": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"></svg>",
	"arrow_down": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M12 5v14M6 13l6 6 6-6\"/></svg>",
	"sort": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M4 6h16M4 12h10M4 18h5\"/></svg>",
	"tag": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><circle cx=\"12\" cy=\"12\" r=\"9\"/><circle cx=\"12\" cy=\"8\" r=\"1.2\"/><circle cx=\"8.300\" cy=\"14\" r=\"1.2\"/><circle cx=\"15.700\" cy=\"14\" r=\"1.2\"/></svg>",
	"grid_large": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect x=\"3\" y=\"4\" width=\"8\" height=\"16\" rx=\"1.500\"/><rect x=\"13\" y=\"4\" width=\"8\" height=\"16\" rx=\"1.500\"/></svg>",
	"clock": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><circle cx=\"12\" cy=\"12\" r=\"9\"/><path d=\"M12 7v5l3 2\"/></svg>",
	"list": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M8 6h12M8 12h12M8 18h12M4 6h.01M4 12h.01M4 18h.01\"/></svg>",
	"sticker": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M15.5 3H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V8.500Z\"/><path d=\"M15 3v4a2 2 0 0 0 2 2h4\"/><path d=\"M8 13h.01M16 13h.01M10 16s.8 1 2 1 2-1 2-1\"/></svg>",
	"arrow_left": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m12 19-7-7 7-7\" /><path d=\"M19 12H5\" /></svg>",
	"arrow_up": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m5 12 7-7 7 7\" /><path d=\"M12 19V5\" /></svg>",
	"scissors": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><circle cx=\"6\" cy=\"6\" r=\"3\"/><path d=\"M8.12 8.12 12 12\"/><path d=\"M20 4 8.12 15.88\"/><circle cx=\"6\" cy=\"18\" r=\"3\"/><path d=\"M14.8 14.8 20 20\"/></svg>",
	"bold": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M6 12h9a4 4 0 0 1 0 8H7a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1h7a4 4 0 0 1 0 8\"/></svg>",
	"book_open": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M12 5v16\" /><path d=\"M20.001 19A2 2 0 0 0 22 17V5a2 2 0 0 0-1.999-2L16 3.002A5 5 0 0 0 12 5a5 5 0 0 0-4-2H4a2 2 0 0 0-2 2v12a2 2 0 0 0 1.999 2H8a5 5 0 0 1 4 2 5 5 0 0 1 4-2z\" /></svg>",
	"bring_front": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M5 3h14\" /><path d=\"m18 13-6-6-6 6\" /><path d=\"M12 7v14\" /></svg>",
	"chevron_down": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m6 9 6 6 6-6\" /></svg>",
	"chevron_right": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m9 18 6-6-6-6\" /></svg>",
	"close": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M18 6 6 18\" /><path d=\"m6 6 12 12\" /></svg>",
	"cloud_sync": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M4 14.9A7 7 0 1 1 15.71 8h1.79a4.5 4.5 0 0 1 2.5 8.24\"/><path d=\"M12 12v9\"/><path d=\"m8 17 4-4 4 4\"/></svg>",
	"backup": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect width=\"20\" height=\"5\" x=\"2\" y=\"3\" rx=\"1\" /><path d=\"M4 8v11a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8\" /><path d=\"M10 12h4\" /></svg>",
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
	"scan": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M3 7V5a2 2 0 0 1 2-2h2\" /><path d=\"M17 3h2a2 2 0 0 1 2 2v2\" /><path d=\"M21 17v2a2 2 0 0 1-2 2h-2\" /><path d=\"M7 21H5a2 2 0 0 1-2-2v-2\" /><path d=\"M7 12h10\" /></svg>",
	"image": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"18\" height=\"18\" x=\"3\" y=\"3\" rx=\"2\" ry=\"2\" /><circle cx=\"9\" cy=\"9\" r=\"2\" /><path d=\"m21 15-3.086-3.086a2 2 0 0 0-2.828 0L6 21\" /></svg>",
	"import_pdf": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M12 15V3\" /><path d=\"M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4\" /><path d=\"m7 10 5 5 5-5\" /></svg>",
	"italic": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><line x1=\"19\" x2=\"10\" y1=\"4\" y2=\"4\" /><line x1=\"14\" x2=\"5\" y1=\"20\" y2=\"20\" /><line x1=\"15\" x2=\"9\" y1=\"4\" y2=\"20\" /></svg>",
	"layout_grid": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect width=\"7\" height=\"7\" x=\"3\" y=\"3\" rx=\"1\"/><rect width=\"7\" height=\"7\" x=\"14\" y=\"3\" rx=\"1\"/><rect width=\"7\" height=\"7\" x=\"14\" y=\"14\" rx=\"1\"/><rect width=\"7\" height=\"7\" x=\"3\" y=\"14\" rx=\"1\"/></svg>",
	"select_all_pages": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M15 2H6a2 2 0 0 0-2 2v12\"/><path d=\"M19 6H9a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8Z\"/></svg>",
	"lasso": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M3.704 14.467a10 8 0 1 1 3.115 2.375\" /><path d=\"M7 22a5 5 0 0 1-2-3.994\" /><circle cx=\"5\" cy=\"16\" r=\"2\" /></svg>",
	"select_square": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M5 3a2 2 0 0 0-2 2\"/><path d=\"M19 3a2 2 0 0 1 2 2\"/><path d=\"M21 19a2 2 0 0 1-2 2\"/><path d=\"M5 21a2 2 0 0 1-2-2\"/><path d=\"M9 3h1\"/><path d=\"M9 21h1\"/><path d=\"M14 3h1\"/><path d=\"M14 21h1\"/><path d=\"M3 9v1\"/><path d=\"M21 9v1\"/><path d=\"M3 14v1\"/><path d=\"M21 14v1\"/></svg>",
	"vertical_space": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M3 12h18\"/><path d=\"M12 2v6\"/><path d=\"m9 5 3-3 3 3\"/><path d=\"M12 16v6\"/><path d=\"m9 19 3 3 3-3\"/></svg>",
	"rect_eraser": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M4 8V5a1 1 0 0 1 1-1h3\"/><path d=\"M12 4h3\"/><path d=\"M19 4h1a1 1 0 0 1 1 1v3\"/><path d=\"M4 13v3a1 1 0 0 0 1 1h3\"/><path d=\"m15 11 5.5 5.5a1.2 1.2 0 0 1 0 1.7L18 20.7a1.2 1.2 0 0 1-1.7 0l-4-4a1.2 1.2 0 0 1 0-1.7z\"/></svg>",
	"screenshot": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M3 7V5a2 2 0 0 1 2-2h2\"/><path d=\"M17 3h2a2 2 0 0 1 2 2v2\"/><path d=\"M21 17v2a2 2 0 0 1-2 2h-2\"/><path d=\"M7 21H5a2 2 0 0 1-2-2v-2\"/><path d=\"M8 10h2l1-1.5h2L14 10h2a1 1 0 0 1 1 1v4a1 1 0 0 1-1 1H8a1 1 0 0 1-1-1v-4a1 1 0 0 1 1-1Z\"/><circle cx=\"12\" cy=\"13\" r=\"1.6\"/></svg>",
	"lasso_eraser": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M9.5 16.5C5.2 16.5 2.5 13.8 2.5 10c0-3.8 3.6-7 8.5-7 3.8 0 6.8 1.9 7.5 4.8\" stroke-dasharray=\"2.5 2.5\"/><path d=\"m15 11 5.5 5.5a1.2 1.2 0 0 1 0 1.7L18 20.7a1.2 1.2 0 0 1-1.7 0l-4-4a1.2 1.2 0 0 1 0-1.7z\"/></svg>",
	"lasso_highlighter": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M9.5 16.5C5.2 16.5 2.5 13.8 2.5 10c0-3.8 3.6-7 8.5-7 3.8 0 6.8 1.9 7.5 4.8\" stroke-dasharray=\"2.5 2.5\"/><path d=\"m14 14 5-5 3 3-5 5-3.5.5z\"/><path d=\"m12.5 18.5-2 2\"/></svg>",
	"library": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m16 6 4 14\" /><path d=\"M12 6v14\" /><path d=\"M8 8v12\" /><path d=\"M4 4v16\" /></svg>",
	"lock": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect width=\"18\" height=\"11\" x=\"3\" y=\"11\" rx=\"2\" ry=\"2\"/><path d=\"M7 11V7a5 5 0 0 1 10 0v4\"/></svg>",
	"unlock": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect width=\"18\" height=\"11\" x=\"3\" y=\"11\" rx=\"2\" ry=\"2\"/><path d=\"M7 11V7a5 5 0 0 1 9.9-1\"/></svg>",
	"more_horizontal": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><circle cx=\"12\" cy=\"12\" r=\"1\" /><circle cx=\"19\" cy=\"12\" r=\"1\" /><circle cx=\"5\" cy=\"12\" r=\"1\" /></svg>",
	"more_vertical": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><circle cx=\"12\" cy=\"12\" r=\"1\" /><circle cx=\"12\" cy=\"5\" r=\"1\" /><circle cx=\"12\" cy=\"19\" r=\"1\" /></svg>",
	"panel_left": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"18\" height=\"18\" x=\"3\" y=\"3\" rx=\"2\" /><path d=\"M9 3v18\" /></svg>",
	"panel_right": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"18\" height=\"18\" x=\"3\" y=\"3\" rx=\"2\" /><path d=\"M15 3v18\" /></svg>",
	"paperclip": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m16 6-8.414 8.586a2 2 0 0 0 2.829 2.829l8.414-8.586a4 4 0 1 0-5.657-5.657l-8.379 8.551a6 6 0 1 0 8.485 8.485l8.379-8.551\" /></svg>",
	"paste": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M12 14h8\" /><path d=\"M16 4h2a2 2 0 0 1 2 2v2.37\" /><path d=\"m17 17 3-3-3-3\" /><path d=\"M8 4H6a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-.37\" /><rect x=\"8\" y=\"2\" width=\"8\" height=\"4\" rx=\"1\" /></svg>",
	"pen": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M21.174 6.812a1 1 0 0 0-3.986-3.987L3.842 16.174a2 2 0 0 0-.5.83l-1.321 4.352a.5.5 0 0 0 .623.622l4.353-1.32a2 2 0 0 0 .83-.497z\" /><path d=\"m15 5 4 4\" /></svg>",
	"pin": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M12 17v5\" /><path d=\"M9 10.76a2 2 0 0 1-1.11 1.79l-1.78.9A2 2 0 0 0 5 15.24V16a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-.76a2 2 0 0 0-1.11-1.79l-1.78-.9A2 2 0 0 1 15 10.76V7a1 1 0 0 1 1-1 2 2 0 0 0 0-4H8a2 2 0 0 0 0 4 1 1 0 0 1 1 1z\" /></svg>",
	"plus": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M5 12h14\" /><path d=\"M12 5v14\" /></svg>",
	"minus": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M5 12h14\" /></svg>",
	"check": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M20 6 9 17l-5-5\" /></svg>",
	"outline": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><line x1=\"8\" y1=\"6\" x2=\"21\" y2=\"6\"/><line x1=\"8\" y1=\"12\" x2=\"21\" y2=\"12\"/><line x1=\"8\" y1=\"18\" x2=\"21\" y2=\"18\"/><circle cx=\"4\" cy=\"6\" r=\"1\" fill=\"#ffffff\"/><circle cx=\"4\" cy=\"12\" r=\"1\" fill=\"#ffffff\"/><circle cx=\"4\" cy=\"18\" r=\"1\" fill=\"#ffffff\"/></svg>",
	"redo": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m15 14 5-5-5-5\" /><path d=\"M20 9H9.5A5.5 5.5 0 0 0 4 14.5 5.5 5.5 0 0 0 9.5 20H13\" /></svg>",
	"rotate_cw": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M21 12a9 9 0 1 1-9-9c2.52 0 4.93 1 6.74 2.74L21 8\" /><path d=\"M21 3v5h-5\" /></svg>",
	"rotate_ccw": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M3 12a9 9 0 1 0 9-9c-2.52 0-4.93 1-6.74 2.74L3 8\" /><path d=\"M3 3v5h5\" /></svg>",
	"backspace": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M10 5a2 2 0 0 0-1.344.519l-6.328 5.74a1 1 0 0 0 0 1.481l6.328 5.741A2 2 0 0 0 10 19h10a2 2 0 0 0 2-2V7a2 2 0 0 0-2-2z\" /><path d=\"m12 9 6 6\" /><path d=\"m18 9-6 6\" /></svg>",
	"corner_point": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M3 20 12 6l9 14\" /><rect x=\"9.5\" y=\"3.5\" width=\"5\" height=\"5\" fill=\"#ffffff\" /></svg>",
	"smooth_point": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M3 20C6 4 18 4 21 20\" /><circle cx=\"12\" cy=\"8\" r=\"2.5\" fill=\"#ffffff\" /></svg>",
	"color_swatch": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><circle cx=\"13.5\" cy=\"6.5\" r=\".5\" fill=\"#ffffff\"/><circle cx=\"17.5\" cy=\"10.5\" r=\".5\" fill=\"#ffffff\"/><circle cx=\"8.5\" cy=\"7.5\" r=\".5\" fill=\"#ffffff\"/><circle cx=\"6.5\" cy=\"12.5\" r=\".5\" fill=\"#ffffff\"/><path d=\"M12 2C6.5 2 2 6.5 2 12s4.5 10 10 10c.926 0 1.648-.746 1.648-1.688 0-.437-.18-.835-.437-1.125-.29-.289-.438-.652-.438-1.125a1.64 1.64 0 0 1 1.668-1.668h1.996c3.051 0 5.555-2.503 5.555-5.554C21.965 6.012 17.461 2 12 2z\"/></svg>",
	"fill_bucket": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"m19 11-8-8-8.6 8.6a2 2 0 0 0 0 2.8l5.2 5.2c.8.8 2 .8 2.8 0L19 11Z\"/><path d=\"m5 2 5 5\"/><path d=\"M2 13h15\"/><path d=\"M22 20a2 2 0 1 1-4 0c0-1.6 1.7-2.4 2-4 .3 1.6 2 2.4 2 4Z\"/></svg>",
	"bring_forward": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect x=\"8\" y=\"8\" width=\"12\" height=\"12\" rx=\"2\"/><path d=\"M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2\"/><path d=\"m11 13 3-3 3 3\"/><path d=\"M14 10v7\"/></svg>",
	"send_backward": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect x=\"4\" y=\"4\" width=\"12\" height=\"12\" rx=\"2\"/><path d=\"M8 20h10c1.1 0 2-.9 2-2V8\"/><path d=\"m7 11 3 3 3-3\"/><path d=\"M10 14V7\"/></svg>",
	"select_similar": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"m21.64 3.64-1.28-1.28a1.21 1.21 0 0 0-1.72 0L2.36 18.64a1.21 1.21 0 0 0 0 1.72l1.28 1.28a1.2 1.2 0 0 0 1.72 0L21.64 5.36a1.2 1.2 0 0 0 0-1.72\"/><path d=\"m14 7 3 3\"/><path d=\"M5 6v4\"/><path d=\"M19 14v4\"/><path d=\"M10 2v2\"/><path d=\"M7 8H3\"/><path d=\"M21 16h-4\"/><path d=\"M11 3H9\"/></svg>",
	"align_horizontal": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><line x1=\"12\" y1=\"2\" x2=\"12\" y2=\"22\"/><rect x=\"5\" y=\"6\" width=\"14\" height=\"4\" rx=\"1\"/><rect x=\"8\" y=\"14\" width=\"8\" height=\"4\" rx=\"1\"/></svg>",
	"align_vertical": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><line x1=\"2\" y1=\"12\" x2=\"22\" y2=\"12\"/><rect x=\"6\" y=\"5\" width=\"4\" height=\"14\" rx=\"1\"/><rect x=\"14\" y=\"8\" width=\"4\" height=\"8\" rx=\"1\"/></svg>",
	"reset_rotation": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M3 17h18\"/><path d=\"M6 17a6 6 0 0 1 12 0\"/><path d=\"M12 7V4\"/><circle cx=\"12\" cy=\"17\" r=\"1.5\" fill=\"#ffffff\"/></svg>",
	"formula": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M18 7V4H6l6.5 8L6 20h12v-3\"/></svg>",
	"markdown": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect x=\"2\" y=\"5\" width=\"20\" height=\"14\" rx=\"2\"/><path d=\"M6 15V9l3 3 3-3v6\"/><path d=\"M17 9v6\"/><path d=\"m15 13 2 2 2-2\"/></svg>",
	"crop": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M6 2v14a2 2 0 0 0 2 2h14\"/><path d=\"M18 22V8a2 2 0 0 0-2-2H2\"/></svg>",
	"moon": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M12 3a6.4 6.4 0 0 0 9 9 9 9 0 1 1-9-9Z\"/></svg>",
	"sun": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><circle cx=\"12\" cy=\"12\" r=\"4\"/><path d=\"M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M6.3 17.7l-1.4 1.4M19.1 4.9l-1.4 1.4\"/></svg>",
	"magnet": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"m6 15-4-4 6.75-6.77a7.79 7.79 0 0 1 11 11L13 22l-4-4 6.39-6.36a2.14 2.14 0 0 0-3-3L6 15\"/><path d=\"m5 8 4 4\"/><path d=\"m12 15 4 4\"/></svg>",
	"share": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M12 2v13\"/><path d=\"m16 6-4-4-4 4\"/><path d=\"M8 10H6a2 2 0 0 0-2 2v8a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-8a2 2 0 0 0-2-2h-2\"/></svg>",
	"share_box": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M4 8V6a2 2 0 0 1 2-2h2\"/><path d=\"M4 16v2a2 2 0 0 0 2 2h2\"/><path d=\"M16 20h2a2 2 0 0 0 2-2v-2\"/><path d=\"M20 8V6a2 2 0 0 0-2-2h-2\"/><path d=\"M12 8v8\"/><path d=\"m15 11-3-3-3 3\"/></svg>",
	"select_add": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M4 8V6a2 2 0 0 1 2-2h2\"/><path d=\"M12 4h2\"/><path d=\"M18 4a2 2 0 0 1 2 2v2\"/><path d=\"M20 12v1\"/><path d=\"M4 12v2\"/><path d=\"M4 18a2 2 0 0 0 2 2h2\"/><path d=\"M12 20h1\"/><path d=\"M18 15v6\"/><path d=\"M15 18h6\"/></svg>",
	"shape_arrow_both": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M4 20 20 4\"/><path d=\"M13 4h7v7\"/><path d=\"M11 20H4v-7\"/></svg>",
	"shape_arrow_bent": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M4 20C5 11 11 6 20 6\"/><path d=\"m15 2 5 4-4 5\"/></svg>",
	"link": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71\"/><path d=\"M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71\"/></svg>",
	"chevron_up": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"m18 15-6-6-6 6\"/></svg>",
	"select_text": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M17 22h-1a4 4 0 0 1-4-4V6a4 4 0 0 1 4-4h1\"/><path d=\"M7 22h1a4 4 0 0 0 4-4v-1\"/><path d=\"M7 2h1a4 4 0 0 1 4 4v1\"/><path d=\"M2 12h7\"/><path d=\"M15 12h7\"/></svg>",
	"history": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8\"/><path d=\"M3 3v5h5\"/><path d=\"M12 7v5l4 2\"/></svg>",
	"split_v": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect x=\"3\" y=\"3\" width=\"18\" height=\"18\" rx=\"2\"/><path d=\"M12 3v18\"/></svg>",
	"split_h": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect x=\"3\" y=\"3\" width=\"18\" height=\"18\" rx=\"2\"/><path d=\"M3 12h18\"/></svg>",
	"swap": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M8 3 4 7l4 4\"/><path d=\"M4 7h16\"/><path d=\"m16 21 4-4-4-4\"/><path d=\"M20 17H4\"/></svg>",
	"clear_format": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M4 7V4h16v3\"/><path d=\"M5 20h6\"/><path d=\"M13 4 8 20\"/><path d=\"m15 15 5 5\"/><path d=\"m20 15-5 5\"/></svg>",
	"font_family": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"m3 18 4.5-12h1L13 18\"/><path d=\"M4.7 14h6.6\"/><circle cx=\"17.5\" cy=\"14.5\" r=\"3.5\"/><path d=\"M21 11v7\"/></svg>",
	"select_all": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect x=\"3\" y=\"3\" width=\"18\" height=\"18\" rx=\"2\" stroke-dasharray=\"3 2.5\"/><path d=\"M8 9h8\"/><path d=\"M8 12h8\"/><path d=\"M8 15h5\"/></svg>",
	"send_back": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M12 17V3\" /><path d=\"m6 11 6 6 6-6\" /><path d=\"M19 21H5\" /></svg>",
	"shape_circle": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><circle cx=\"12\" cy=\"12\" r=\"10\" /></svg>",
	"shape_curve": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><circle cx=\"19\" cy=\"5\" r=\"2\" /><circle cx=\"5\" cy=\"19\" r=\"2\" /><path d=\"M5 17A12 12 0 0 1 17 5\" /></svg>",
	"shape_coords": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M12 21V3\"/><path d=\"m9 6 3-3 3 3\"/><path d=\"M3 12h18\"/><path d=\"m18 9 3 3-3 3\"/><path d=\"M7 10.5v3\"/><path d=\"M17 10.5v3\"/><path d=\"M10.5 7h3\"/><path d=\"M10.5 17h3\"/></svg>",
	"coord_cross": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M12 21V3\"/><path d=\"m9 6 3-3 3 3\"/><path d=\"M3 12h18\"/><path d=\"m18 9 3 3-3 3\"/></svg>",
	"coord_quad1": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M5 19V4\"/><path d=\"m2.5 6.5 2.5-2.5 2.5 2.5\"/><path d=\"M5 19h15\"/><path d=\"m17.5 16.5 2.5 2.5-2.5 2.5\"/></svg>",
	"coord_right": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M6 21V3\"/><path d=\"m3.5 5.5 2.5-2.5 2.5 2.5\"/><path d=\"M6 12h15\"/><path d=\"m18.5 9.5 2.5 2.5-2.5 2.5\"/></svg>",
	"coord_3d": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M11 13V3\"/><path d=\"m8.5 5.5 2.5-2.5 2.5 2.5\"/><path d=\"M11 13h10\"/><path d=\"m18.5 10.5 2.5 2.5-2.5 2.5\"/><path d=\"M11 13 4.5 19.5\"/><path d=\"M4.5 15.8v3.7h3.7\"/></svg>",
	"shape_line": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><line x1=\"5\" y1=\"19\" x2=\"19\" y2=\"5\"/><circle cx=\"5\" cy=\"19\" r=\"1.5\" fill=\"#ffffff\"/><circle cx=\"19\" cy=\"5\" r=\"1.5\" fill=\"#ffffff\"/></svg>",
	"shape_arrow": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M5 19L19 5\"/><path d=\"M10 5h9v9\"/></svg>",
	"arrow_head_filled": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><line x1=\"3\" y1=\"12\" x2=\"12\" y2=\"12\"/><polygon points=\"21,12 11,6 11,18\" fill=\"#ffffff\" stroke=\"#ffffff\" stroke-width=\"1.4\"/></svg>",
	"arrow_head_triangle": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><line x1=\"3\" y1=\"12\" x2=\"11\" y2=\"12\"/><polygon points=\"21,12 11,6 11,18\" fill=\"none\"/></svg>",
	"arrow_head_open": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><line x1=\"3\" y1=\"12\" x2=\"20\" y2=\"12\"/><polyline points=\"13,6 20,12 13,18\"/></svg>",
	"arrow_head_detached": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><line x1=\"3\" y1=\"12\" x2=\"11.5\" y2=\"12\"/><polyline points=\"14.5,6 21,12 14.5,18\"/></svg>",
	"shape_rect": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"18\" height=\"18\" x=\"3\" y=\"3\" rx=\"1\" /></svg>",
	"shape_rect_rounded": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"18\" height=\"18\" x=\"3\" y=\"3\" rx=\"6.5\" /></svg>",
	"shape_triangle": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><polygon points=\"12,3 21,20 3,20\" /></svg>",
	"shape_triangle_rounded": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M9.8 5.2a2.5 2.5 0 0 1 4.4 0l6.4 11.6A2.5 2.5 0 0 1 18.4 20.5H5.6a2.5 2.5 0 0 1-2.2-3.7Z\" /></svg>",
	"rect_highlighter": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"18\" height=\"14\" x=\"3\" y=\"5\" rx=\"1\" fill=\"#ffffff\" fill-opacity=\"0.28\" /><line x1=\"7\" y1=\"12\" x2=\"17\" y2=\"12\" /></svg>",
	"rect_highlighter_rounded": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"18\" height=\"14\" x=\"3\" y=\"5\" rx=\"6\" fill=\"#ffffff\" fill-opacity=\"0.28\" /><line x1=\"7\" y1=\"12\" x2=\"17\" y2=\"12\" /></svg>",
	"eraser_stroke": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m7 21-4.3-4.3c-1-1-1-2.5 0-3.4l9.6-9.6c1-1 2.5-1 3.4 0l5.6 5.6c1 1 1 2.5 0 3.4L13 21\" /><path d=\"M22 21H7\" /><line x1=\"3\" y1=\"4\" x2=\"9\" y2=\"10\" /></svg>",
	"strikethrough": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M16 4H9a3 3 0 0 0-2.83 4\" /><path d=\"M14 12a4 4 0 0 1 0 8H6\" /><line x1=\"4\" x2=\"20\" y1=\"12\" y2=\"12\" /></svg>",
	"text": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M12 4v16\" /><path d=\"M4 7V5a1 1 0 0 1 1-1h14a1 1 0 0 1 1 1v2\" /><path d=\"M9 20h6\" /></svg>",
	"trash": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M10 11v6\" /><path d=\"M14 11v6\" /><path d=\"M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6\" /><path d=\"M3 6h18\" /><path d=\"M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2\" /></svg>",
	"underline": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M6 4v6a6 6 0 0 0 12 0V4\" /><line x1=\"4\" x2=\"20\" y1=\"20\" y2=\"20\" /></svg>",
	"undo": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M9 14 4 9l5-5\" /><path d=\"M4 9h10.5a5.5 5.5 0 0 1 5.5 5.5 5.5 5.5 0 0 1-5.5 5.5H11\" /></svg>",
	"search": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><circle cx=\"11\" cy=\"11\" r=\"7\"/><path d=\"m20 20-3.5-3.5\"/></svg>",
	"settings": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M21 4h-7M10 4H3M21 12h-9M8 12H3M21 20h-5M12 20H3M14 2v4M8 10v4M16 18v4\" /></svg>",
	"aids": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M4 3v17h17z\" /><path d=\"M8.5 12.5v3h3z\" /></svg>",
	"ruler": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M21.3 15.3a2.4 2.4 0 0 1 0 3.4l-2.6 2.6a2.4 2.4 0 0 1-3.4 0L2.7 8.7a2.4 2.4 0 0 1 0-3.4l2.6-2.6a2.4 2.4 0 0 1 3.4 0Z\" /><path d=\"m14.500 12.500 2-2M11.500 9.500l2-2M8.500 6.500l2-2M17.500 15.500l2-2\" /></svg>",
	"triangle_rule": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M4 3v17h17z\" /><path d=\"M8.500 12.500v3h3z\" /></svg>",
	"protractor": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M2 18a10 10 0 0 1 20 0Z\" /><path d=\"M9 18a3 3 0 0 1 6 0\" /><path d=\"M12 8v2.500M5 11l1.700 1.700M19 11l-1.700 1.700\" /></svg>",
	"compass": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M12 2v2.500\" /><circle cx=\"12\" cy=\"7\" r=\"2.4\" /><path d=\"M10.800 9.200 5 21M13.200 9.200 19 21\" /><path d=\"M7.500 15.500c3 1.700 6 1.700 9 0\" /></svg>",
	"curve_rule": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M4 19C4 8 11 16 12.500 11S16 4 20 5\" /><circle cx=\"4\" cy=\"20\" r=\"1.6\" /><circle cx=\"20.5\" cy=\"5\" r=\"1.6\" /></svg>",
	"sym": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M12 3v3M12 10.500v3M12 18v3\" /><path d=\"M8.500 6 3 17h5.500zM15.500 6 21 17h-5.500z\" /></svg>",
	"guide": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M2 8h20\" /><path d=\"M12 8 3 20M12 8l9 12M12 8v12\" /></svg>",
	"gauge": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M3 7v10M21 7v10M3 12h18M7 9l-3 3 3 3M17 9l3 3-3 3\" /></svg>",
	"convert": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M4 8h15l-4-4M20 16H5l4 4\" /></svg>",
	"elements": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M9 3h6M10 3v6L4.700 18.500A1.700 1.700 0 0 0 6.200 21h11.600a1.700 1.700 0 0 0 1.500-2.500L14 9V3M7.300 14.500h9.400\" /></svg>",
	"dice": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"18\" height=\"18\" x=\"3\" y=\"3\" rx=\"3\" /><path d=\"M8 8h.01M16 8h.01M12 12h.01M8 16h.01M16 16h.01\" /></svg>",
	"spot": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><circle cx=\"12\" cy=\"12\" r=\"4\" /><path d=\"M3 8V5a2 2 0 0 1 2-2h3M16 3h3a2 2 0 0 1 2 2v3M21 16v3a2 2 0 0 1-2 2h-3M8 21H5a2 2 0 0 1-2-2v-3\" /></svg>",
	"brushes": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"18\" height=\"18\" x=\"3\" y=\"3\" rx=\"2\" /><path d=\"M7 8c2-2 3 2 5 0s3 2 5 0M7 12.500c2-2 3 2 5 0s3 2 5 0M7 17c2-2 3 2 5 0s3 2 5 0\" /></svg>",
	"reference": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"18\" height=\"12\" x=\"3\" y=\"4\" rx=\"1\" /><path d=\"m6 13 3.500-4 3 3 2-2 3.500 3M8 21l2-5M16 21l-2-5\" /></svg>",
	"toolbox": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"20\" height=\"13\" x=\"2\" y=\"7\" rx=\"2\" /><path d=\"M8 7V5a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2M2 13h20M12 11.500v3\" /></svg>",
	"laser": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M3 21 13 11\" /><path d=\"M16 3v3\" /><path d=\"M21 8h-3\" /><path d=\"m19.5 4.5-2 2\" /><path d=\"M16 12v2\" /><path d=\"M10 8h2\" /></svg>",
	"tape": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><circle cx=\"9\" cy=\"10\" r=\"7\" /><circle cx=\"9\" cy=\"10\" r=\"2.2\" /><path d=\"M9 17h12v3\" /></svg>",
	"graph": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M3 3v18h18\" /><path d=\"M6 17c3.5 0 4-10 7.500-10S17 12 21 12\" /></svg>",
	"calc": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"16\" height=\"20\" x=\"4\" y=\"2\" rx=\"2\" /><path d=\"M8 6h8M8 11h.01M12 11h.01M16 11h.01M8 15h.01M12 15h.01M16 15h.01M8 18.500h.01M12 18.500h4\" /></svg>",
	"cards": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect x=\"3\" y=\"8\" width=\"14\" height=\"13\" rx=\"2\" /><path d=\"M7.5 4.5A1.5 1.5 0 0 1 9 3h10a2 2 0 0 1 2 2v10a1.500 1.500 0 0 1-1.500 1.500M7 14.500l2.300 2.300 4-4.300\" /></svg>",
	"timer": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"M10 2h4M12 14l3-3\" /><circle cx=\"12\" cy=\"14\" r=\"8\" /></svg>",
	"pick": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><path d=\"m2 22 1-1h3l9-9M3 21v-3l9-9\" /><path d=\"m15 6 3.4-3.4a2.1 2.1 0 1 1 3 3L18 9l.4.4a2.1 2.1 0 1 1-3 3l-3.800-3.800a2.1 2.1 0 1 1 3-3l.4.4Z\" /></svg>",
	"keyboard": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" ><rect width=\"20\" height=\"14\" x=\"2\" y=\"5\" rx=\"2\" /><path d=\"M6 9h.01M10 9h.01M14 9h.01M18 9h.01M6 12.500h.01M10 12.500h.01M14 12.500h.01M18 12.500h.01M8 16h8\" /></svg>",
	"star": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><polygon points=\"12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2\"/></svg>",
	"group": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M3 7V5c0-1.1.9-2 2-2h2\"/><path d=\"M17 3h2c1.1 0 2 .9 2 2v2\"/><path d=\"M21 17v2c0 1.1-.9 2-2 2h-2\"/><path d=\"M7 21H5c-1.1 0-2-.9-2-2v-2\"/><rect width=\"7\" height=\"5\" x=\"7\" y=\"7\" rx=\"1\"/><rect width=\"7\" height=\"5\" x=\"10\" y=\"12\" rx=\"1\"/></svg>",
	"ungroup": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect width=\"8\" height=\"6\" x=\"5\" y=\"4\" rx=\"1\"/><rect width=\"8\" height=\"6\" x=\"11\" y=\"14\" rx=\"1\"/><line x1=\"3\" y1=\"21\" x2=\"21\" y2=\"3\"/></svg>",
	"eye": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M2.062 12.348a1 1 0 0 1 0-.696 10.75 10.75 0 0 1 19.876 0 1 1 0 0 1 0 .696 10.75 10.75 0 0 1-19.876 0\"/><circle cx=\"12\" cy=\"12\" r=\"3\"/></svg>",
	"eye_off": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M10.733 5.076a10.744 10.744 0 0 1 11.205 6.575 1 1 0 0 1 0 .696 10.747 10.747 0 0 1-1.444 2.49\"/><path d=\"M14.084 14.158a3 3 0 0 1-4.242-4.242\"/><path d=\"M17.479 17.499a10.75 10.75 0 0 1-15.417-5.151 1 1 0 0 1 0-.696 10.75 10.75 0 0 1 4.446-5.143\"/><path d=\"m2 2 20 20\"/></svg>",
	"layers": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"m12.83 2.18a2 2 0 0 0-1.66 0L2.6 6.08a1 1 0 0 0 0 1.83l8.58 3.91a2 2 0 0 0 1.66 0l8.58-3.9a1 1 0 0 0 0-1.83Z\"/><path d=\"m22 17.65-9.17 4.16a2 2 0 0 1-1.66 0L2 17.65\"/><path d=\"m22 12.65-9.17 4.16a2 2 0 0 1-1.66 0L2 12.65\"/></svg>",
	"droplet": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M12 22a7 7 0 0 0 7-7c0-2-1-3.9-3-5.5s-3.5-4-4-6.5c-.5 2.5-2 4.9-4 6.5C6 11.1 5 13 5 15a7 7 0 0 0 7 7z\"/></svg>",
	"sparkles": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M9.937 15.5A2 2 0 0 0 8.5 14.063l-6.135-1.582a.5.5 0 0 1 0-.962L8.5 9.936A2 2 0 0 0 9.937 8.5l1.582-6.135a.5.5 0 0 1 .963 0L14.063 8.5A2 2 0 0 0 15.5 9.937l6.135 1.581a.5.5 0 0 1 0 .964L15.5 14.063a2 2 0 0 0-1.437 1.437l-1.582 6.135a.5.5 0 0 1-.963 0z\"/><path d=\"M20 3v4\"/><path d=\"M22 5h-4\"/></svg>",
	"waves": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M2 6c.6.5 1.2 1 2.5 1C7 7 7 5 9.5 5c2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1\"/><path d=\"M2 12c.6.5 1.2 1 2.5 1 2.5 0 2.5-2 5-2 2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1\"/><path d=\"M2 18c.6.5 1.2 1 2.5 1 2.5 0 2.5-2 5-2 2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1\"/></svg>",
	"brush_tip": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M12 19l7-7 3 3-7 7-3-3z\"/><path d=\"M18 13l-1.5-7.5L2 2l3.5 14.5L13 18l5-5z\"/><path d=\"M2 2l7.586 7.586\"/><circle cx=\"11\" cy=\"11\" r=\"2\"/></svg>",
	"paint_brush": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"m9.06 11.9 8.07-8.06a2.85 2.85 0 1 1 4.03 4.03l-8.06 8.08\"/><path d=\"M7.07 14.94c-1.66 0-3 1.35-3 3.02 0 1.33-2.5 1.52-2 2.02 1.08 1.1 2.49 2.02 4 2.02 2.2 0 4-1.8 4-4.04a3.01 3.01 0 0 0-3-3.02z\"/></svg>",
	"grid_texture": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect width=\"18\" height=\"18\" x=\"3\" y=\"3\" rx=\"2\"/><path d=\"M3 9h18\"/><path d=\"M3 15h18\"/><path d=\"M9 3v18\"/><path d=\"M15 3v18\"/></svg>",
	"pen_dynamics": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M4 20c2-8 6-14 16-16\"/><circle cx=\"11\" cy=\"11\" r=\"2.5\" fill=\"#ffffff\"/><path d=\"M4 4v16h16\" stroke-opacity=\"0.5\"/></svg>",
	"width_line": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M4 12C8 12 12 7 20 7v10c-8 0-12-5-16-5Z\"/></svg>",
	"taper_line": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#ffffff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M3 12c4-3 14-3 18 0-4 3-14 3-18 0Z\"/></svg>",
}

const PixelIcon := preload("res://pixel_icon.gd")
const SheetIcon := preload("res://sheet_icon.gd")

static var _cache: Dictionary = {}
static var current_icon_set: String = "lucide"  # one of ICON_SET_NAMES
static var light_ui_mode: bool = false
static var custom_mono_hex: String = ""  # Optional theme tint for monochrome packs (e.g. phosphor green for CRT)
static var dynamic_pen_color: Color = Color(0.22, 0.74, 0.97)
static var dynamic_hl_color: Color = Color(0.98, 0.80, 0.08)

const ICON_SET_IDS := ["-Symbolic", "lucide", "lucide_thin", "lucide_bold", "tabler", "material", "phosphor", "phosphor_fill", "solar", "mingcute", "remix",
	"-Color and Stylized", "neon_glow", "colorful_lucide", "classic_gray", "-Pixel", "pixel", "pixel_color"]
const ICON_SET_NAMES := {
	"lucide": "Lucide",
	"lucide_thin": "Lucide Thin",
	"lucide_bold": "Lucide Bold",
	"tabler": "Tabler",
	"material": "Material",
	"phosphor": "Phosphor",
	"phosphor_fill": "Phosphor Solid",
	"solar": "Solar Duotone",
	"mingcute": "MingCute",
	"remix": "Remix",
	"neon_glow": "Neon Glow",
	"classic_gray": "Classic Gray",
	"colorful_lucide": "Lucide Color",
	"pixel": "Pixelarticons",
	"pixel_color": "Pixel Color"
}
## Who has to be named where the icons are used
const CREDITS := {
	"classic_gray": "Farm-Fresh Web Icons by FatCow Web Hosting, fatcow.com/free-icons, CC BY 3.0, with additions.",
	"solar": "Solar Icons by 480 Design, CC BY 4.0, via Iconify."
}
## Sets that are no longer there, and what comes closest
const GONE := {"iconoir": "lucide_thin", "fluent": "lucide", "streamline": "pixel", "pixel_solid": "pixel",
	"poly": "colorful_lucide", "flat_color": "colorful_lucide", "plump": "phosphor_fill", "hand": "phosphor", "classic": "classic_gray", "silk": "pixel_color"}

## How strong the lines of a Lucide icon are when a set has none of its own for something
const STAND_IN := {"material": "2", "phosphor": "1.6", "phosphor_fill": "2.6", "remix": "2.5", "solar": "2", "mingcute": "2.4", "tabler": "1.8"}
static var _sets := {}                   # what was read from icon_sets so far
static var accent_hex := "#58a6f6"       # some sets take on the accent color


static func _extra(set_id: String) -> Dictionary:
	if not _sets.has(set_id):
		var path := "res://icon_sets/%s.gd" % set_id
		var s: Script = load(path) if ResourceLoader.exists(path) else null
		_sets[set_id] = s.get_script_constant_map() if s != null else {}
	return _sets[set_id]


static func pixels() -> bool:
	return current_icon_set in ["pixel", "pixel_color"]


# One picture out of a sheet. Dark gray and black would vanish on a dark theme, so they turn light there.
static func _from_sheet(set_id: String, icon_name: String, gray: bool) -> Image:
	var d := _extra(set_id)
	if not d.has("_img"):
		var sheet := Image.new()
		sheet.load_webp_from_buffer(Marshalls.base64_to_raw(str(d["SHEET"])))
		sheet.convert(Image.FORMAT_RGBA8)
		d = d.duplicate()
		d["_img"] = sheet
		_sets[set_id] = d
	var at := (d["NAMES"] as Array).find(icon_name)
	if at < 0:
		return null
	var side: int = d["SIDE"]
	var img: Image = (d["_img"] as Image).get_region(Rect2i(at % 13 * side, at / 13 * side, side, side))
	for y in side:
		for x in side:
			var c := img.get_pixel(x, y)
			if c.a == 0.0:
				continue
			if gray:
				var g := c.get_luminance()
				# On light buttons the pale grays would hardly show.
				g = pow(g, 2.1) * 0.78 if light_ui_mode else g
				c = Color(g, g, g, c.a)
			if not light_ui_mode and c.v < 0.5 and c.s < 0.25:
				var v := 0.92 - c.v * 0.5
				c = Color(v, v, v, c.a)
			img.set_pixel(x, y, c)
	return img


## An icon of any set, for choosing one.
static func sample(set_id: String, icon_name: String, size_px: float) -> Texture2D:
	var was := current_icon_set
	current_icon_set = set_id
	var t := get_icon(icon_name, size_px)
	current_icon_set = was
	return t


const COLORFUL_PALETTE: Dictionary = {
	"pen": "#38bdf8",
	"highlighter": "#facc15",
	"lasso_highlighter": "#fbbf24",
	"eraser": "#fb7185",
	"lasso_eraser": "#f43f5e",
	"rect_eraser": "#f43f5e",
	"lasso": "#a78bfa",
	"select_square": "#a78bfa",
	"vertical_space": "#a78bfa",
	"screenshot": "#38bdf8",
	"text": "#34d399",
	"dashed": "#22d3ee",
	"shape_line": "#22d3ee",
	"shape_arrow": "#22d3ee",
	"shape_rect": "#38bdf8",
	"shape_circle": "#818cf8",
	"shape_triangle": "#c084fc",
	"shape_curve": "#2dd4bf",
	"shape_coords": "#f59e0b",
	"plus": "#4ade80",
	"undo": "#60a5fa",
	"redo": "#60a5fa",
	"copy": "#2dd4bf",
	"drag_duplicate": "#34d399",
	"paste": "#a78bfa",
	"trash": "#f87171",
	"pin": "#fb923c",
	"lock": "#f59e0b",
	"unlock": "#f59e0b",
	"folder": "#fbbf24",
	"folder_open": "#f59e0b",
	"book_open": "#38bdf8",
	"library": "#818cf8",
	"file_text": "#93c5fd",
	"image": "#e879f9",
	"scan": "#e879f9",
	"import_pdf": "#f472b6",
	"export_pdf": "#4ade80",
	"layout_grid": "#38bdf8",
	"select_all_pages": "#c084fc",
	"bring_front": "#60a5fa",
	"bring_forward": "#60a5fa",
	"send_back": "#818cf8",
	"send_backward": "#818cf8",
	"rotate_cw": "#2dd4bf",
	"rotate_ccw": "#2dd4bf",
	"reset_rotation": "#38bdf8",
	"color_swatch": "#f472b6",
	"fill_bucket": "#fbbf24",
	"select_similar": "#a78bfa",
	"align_horizontal": "#34d399",
	"align_vertical": "#34d399",
	"formula": "#38bdf8",
	"markdown": "#a78bfa",
	"crop": "#34d399",
	"moon": "#a78bfa",
	"sun": "#fbbf24",
	"magnet": "#f87171",
	"share": "#60a5fa",
	"share_box": "#60a5fa",
	"select_add": "#a78bfa",
	"shape_arrow_both": "#34d399",
	"shape_arrow_bent": "#34d399",
	"link": "#60a5fa",
	"select_text": "#60a5fa",
	"history": "#fbbf24",
	"split_v": "#60a5fa",
	"split_h": "#60a5fa",
	"swap": "#a78bfa",
	"clear_format": "#f87171",
	"font_family": "#38bdf8",
	"select_all": "#60a5fa",
	"finger_draw": "#fb923c",
	"bold": "#f8fafc",
	"italic": "#f8fafc",
	"underline": "#f8fafc",
	"strikethrough": "#f8fafc",
	"panel_left": "#60a5fa",
	"panel_right": "#60a5fa",
	"paperclip": "#94a3b8",
	"close": "#f87171",
	"cloud_sync": "#38bdf8",
	"backup": "#f59e0b"
}

const PASTEL_PALETTE: Dictionary = {
	"pen": "#7dd3fc",
	"highlighter": "#fde68a",
	"lasso_highlighter": "#fcd34d",
	"eraser": "#fda4af",
	"lasso_eraser": "#fca5a5",
	"rect_eraser": "#fca5a5",
	"lasso": "#c4b5fd",
	"select_square": "#c4b5fd",
	"vertical_space": "#c4b5fd",
	"screenshot": "#7dd3fc",
	"text": "#6ee7b7",
	"dashed": "#67e8f9",
	"shape_line": "#67e8f9",
	"shape_arrow": "#67e8f9",
	"shape_rect": "#93c5fd",
	"shape_circle": "#a5b4fc",
	"shape_triangle": "#d8b4fe",
	"shape_curve": "#5eead4",
	"shape_coords": "#fcd34d",
	"plus": "#86efac",
	"undo": "#93c5fd",
	"redo": "#93c5fd",
	"copy": "#5eead4",
	"drag_duplicate": "#6ee7b7",
	"paste": "#c4b5fd",
	"trash": "#fca5a5",
	"pin": "#fdba74",
	"lock": "#fcd34d",
	"unlock": "#fcd34d",
	"folder": "#fde68a",
	"folder_open": "#fcd34d",
	"book_open": "#7dd3fc",
	"library": "#a5b4fc",
	"file_text": "#bfdbfe",
	"image": "#f0abfc",
	"scan": "#f0abfc",
	"import_pdf": "#f9a8d4",
	"export_pdf": "#86efac",
	"layout_grid": "#7dd3fc",
	"select_all_pages": "#d8b4fe",
	"bring_front": "#93c5fd",
	"bring_forward": "#93c5fd",
	"send_back": "#a5b4fc",
	"send_backward": "#a5b4fc",
	"rotate_cw": "#5eead4",
	"rotate_ccw": "#5eead4",
	"reset_rotation": "#7dd3fc",
	"color_swatch": "#f9a8d4",
	"fill_bucket": "#fde68a",
	"select_similar": "#c4b5fd",
	"align_horizontal": "#6ee7b7",
	"align_vertical": "#6ee7b7",
	"formula": "#7dd3fc",
	"markdown": "#c4b5fd",
	"crop": "#34d399",
	"moon": "#a78bfa",
	"sun": "#fbbf24",
	"magnet": "#f87171",
	"share": "#60a5fa",
	"share_box": "#60a5fa",
	"select_add": "#a78bfa",
	"shape_arrow_both": "#34d399",
	"shape_arrow_bent": "#34d399",
	"link": "#60a5fa",
	"select_text": "#60a5fa",
	"history": "#fbbf24",
	"split_v": "#60a5fa",
	"split_h": "#60a5fa",
	"swap": "#a78bfa",
	"clear_format": "#fca5a5",
	"font_family": "#7dd3fc",
	"select_all": "#93c5fd",
	"finger_draw": "#fdba74",
	"close": "#fca5a5",
	"cloud_sync": "#7dd3fc",
	"backup": "#fcd34d"
}


static func set_icon_set(set_id: String) -> void:
	if set_id == "minimal":
		set_id = "lucide"
	elif set_id == "bold":
		set_id = "remix"
	elif set_id == "colorful" or set_id == "pastel":
		set_id = "colorful_lucide"
	elif GONE.has(set_id):
		set_id = GONE[set_id]
	if not ICON_SET_NAMES.has(set_id):
		set_id = "lucide"
	current_icon_set = set_id


static func set_light_ui_mode(is_light: bool, mono_hex_override: String = "") -> void:
	light_ui_mode = is_light
	custom_mono_hex = mono_hex_override


static func set_tool_colors(pen_col: Color, hl_col: Color) -> bool:
	var pen_opaque := Color(pen_col.r, pen_col.g, pen_col.b, 1.0)
	var hl_opaque := Color(hl_col.r, hl_col.g, hl_col.b, 1.0)
	if dynamic_pen_color.is_equal_approx(pen_opaque) and dynamic_hl_color.is_equal_approx(hl_opaque):
		return false
	dynamic_pen_color = pen_opaque
	dynamic_hl_color = hl_opaque
	return current_icon_set == "colorful_lucide"


static func _contrast_safe_hex(col: Color, is_light: bool) -> String:
	var c := Color(col.r, col.g, col.b, 1.0)
	var lum := 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
	if is_light:
		if lum > 0.72:
			c = c.darkened(0.38)
	else:
		if lum < 0.25:
			c = c.lerp(Color(0.88, 0.92, 0.98), 0.72)
	return "#" + c.to_html(false)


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
	if STAND_IN.has(current_icon_set):
		var stand_in := raw_svg == str(SVG_DATA.get(icon_name, ""))
		if stand_in:
			raw_svg = raw_svg.replace("stroke-width=\"2\"", "stroke-width=\"%s\"" % STAND_IN[current_icon_set])
		var norm := _normalize_svg_24(raw_svg)
		return norm.replace("currentColor", mono_hex).replace("#ffffff", mono_hex)
	if current_icon_set == "lucide":
		return raw_svg.replace("#ffffff", mono_hex)
	if current_icon_set in ["lucide_thin", "lucide_bold"]:
		return raw_svg.replace("#ffffff", mono_hex).replace("stroke-width=\"2\"", "stroke-width=\"%s\"" % ("1.35" if current_icon_set == "lucide_thin" else "2.8"))
	if current_icon_set == "neon_glow":
		var halo_hex := accent_hex if not accent_hex.is_empty() else mono_hex
		var open_end := raw_svg.find(">")
		var close_pos := raw_svg.rfind("</svg>")
		if open_end > 0 and close_pos > open_end:
			var head := raw_svg.substr(0, open_end + 1)
			var inner := raw_svg.substr(open_end + 1, close_pos - open_end - 1)
			var glow := inner.replace("#ffffff", halo_hex).replace("currentColor", halo_hex).replace("stroke-width=\"2\"", "stroke-width=\"4.6\"")
			var core := inner.replace("#ffffff", mono_hex).replace("currentColor", mono_hex).replace("stroke-width=\"2\"", "stroke-width=\"1.7\"")
			# Color and width of the lines stand on the outermost element, where the parts take them from.
			return head + "<g opacity=\"0.34\" stroke=\"%s\" stroke-width=\"4.6\">" % halo_hex + glow + "</g><g stroke=\"%s\" stroke-width=\"1.7\">" % mono_hex + core + "</g></svg>"
		return raw_svg.replace("#ffffff", halo_hex)
	# colorful_lucide: dynamic tool-color-aware + tasteful (non-tool icons stay clean monochrome)
	if icon_name in ["pen", "shape_line", "shape_arrow", "shape_rect", "shape_circle", "shape_triangle", "shape_curve", "dashed", "text"]:
		var pen_hex := _contrast_safe_hex(dynamic_pen_color, light_ui_mode)
		var out_p := raw_svg.replace("#ffffff", pen_hex)
		out_p = out_p.replace("fill=\"none\"", "fill=\"%s\" fill-opacity=\"0.20\"" % pen_hex)
		out_p = out_p.replace("stroke-width=\"2\"", "stroke-width=\"2.15\"")
		return out_p
	if icon_name in ["highlighter", "lasso_highlighter"]:
		var hl_hex := _contrast_safe_hex(dynamic_hl_color, light_ui_mode)
		var out_h := raw_svg.replace("#ffffff", hl_hex)
		out_h = out_h.replace("fill=\"none\"", "fill=\"%s\" fill-opacity=\"0.26\"" % hl_hex)
		out_h = out_h.replace("stroke-width=\"2\"", "stroke-width=\"2.15\"")
		return out_h
	if icon_name in ["folder", "folder_open"]:
		var f_hex := "#b45309" if light_ui_mode else "#fbbf24"
		var out_f := raw_svg.replace("#ffffff", f_hex)
		out_f = out_f.replace("fill=\"none\"", "fill=\"%s\" fill-opacity=\"0.18\"" % f_hex)
		return out_f
	if icon_name == "trash":
		var t_hex := "#dc2626" if light_ui_mode else "#f87171"
		return raw_svg.replace("#ffffff", t_hex)
	return raw_svg.replace("#ffffff", mono_hex)


## The interface got another size, so the pixels of pixel icons have to be measured again.
static func redraw_pixel_icons() -> void:
	for t in _cache.values():
		if t is PixelIcon or t is SheetIcon:
			t.emit_changed()


static func clear_cache() -> void:
	_cache.clear()
	_symbol_font = null


# Tiny embedded font with the UI symbols (check, cross, triangles, arrows, dot, plus) that
# the bundled UI fonts lack. Without it each label using one triggers an operating-system
# font search every time it is shaped, e.g. on every theme change.
const SYMBOL_FONT_B64 := "AAEAAAAKAIAAAwAgT1MvMgXIa6QAAAEoAAAAYGNtYXCX9ZMOAAABrAAAAGxnbHlmk9HKugAAAiwAAAFgaGVhZDCuy0QAAACsAAAANmhoZWEFsALVAAAA5AAAACRobXR4FggC6gAAAYgAAAAkbG9jYQF0AdIAAAIYAAAAFG1heHAACwASAAABCAAAACBuYW1lELiIzQAAA4wAAAB7cG9zdAADAAAAAAQIAAAAIAABAAAAAQAAhTZMpl8PPPUAAwPoAAAAAOdTQ+gAAAAA51ND6AA3AAACuwKUAAAAAwACAAAAAAAAAAEAAAK8/5wAAAL4ADcANwK7AAEAAAAAAAAAAAAAAAAAAAAJAAEAAAAJABAAAQAAAAAAAgAAAAAAAAAAAAAAAAAAAAAAAwJzAZAABQAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACgIAAAAAAAAAAAPz8/PwAAIZEnlQK8/5wAAAK8AGQAAAAAAAAAAAAAAAAAAAAgAAAB9ABQAvgAOAKUAGQCMABuAoAAZAKUAGQCWAA3AlgANwKUAFoAAAACAAAAAwAAABQAAwABAAAAFAAEAFgAAAASABAAAwACIZEhkyW4Jb4lzycTJxUnlf//AAAhkSGTJbglviXPJxMnFSeV///edd502kvaRto22O7Y7dhzAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAOACEAOgBHAFQAcQCGAJsAsAABAFAAAAGkAlgAAwAAEyERIVABVP6sAlj9qAAAAQA4AA8CuwKHAAUAABMXARcBJ3ygAVFO/m3wAU2oAeI2/b78AAABAGQAZAIwAjAACwAANzcnNxc3FwcXBycHZKamQKamQKamQKampKamQKamQKamQKamAAEAbgBuAcwCJgACAAATBQVuAV7+ogIm3NwAAQBkAIwCHAHqAAIAABMhA2QBuNwB6v6iAAABAGQAZAIwAjAADwAAARQHBiMiJyY1NDc2MzIXFgIwQ0RfX0RDQ0RfX0RDAUpfRENDRF9fRENDRAAAAQA3AAACIQJiAAgAABMHJzcXBycRI/+HQfX1QYdaAa6MQf//QYz+UgAAAQA3ADICIQKUAAgAABMzETcXByc3F/9ah0H19UGHApT+UoxB//9BjAAAAQBaAFoCOgI6AAsAAAEjNTM1MxUzFSMVIwEEqqqMqqqMAQSMqqqMqgAAAAAEADYAAQAAAAAAAQAQAAAAAQAAAAAAAgAHABAAAwABBAkAAQAgABcAAwABBAkAAgAOADdJbmtOb3RlcyBTeW1ib2xzUmVndWxhcgBJAG4AawBOAG8AdABlAHMAIABTAHkAbQBiAG8AbABzAFIAZQBnAHUAbABhAHIAAAMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
static var _symbol_font: FontFile = null


static func get_symbol_font() -> FontFile:
	if _symbol_font == null:
		_symbol_font = FontFile.new()
		_symbol_font.data = Marshalls.base64_to_raw(SYMBOL_FONT_B64)
		_symbol_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_symbol_font.allow_system_fallback = false
	return _symbol_font


static func with_symbol_fallback(base: Font) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base
	var fbs: Array[Font] = []
	if base != null:
		fbs.append_array(base.fallbacks)
	fbs.append(get_symbol_font())
	fv.fallbacks = fbs
	return fv


static func get_icon(icon_name: String, size_px: float = 20.0) -> Texture2D:
	size_px *= icon_scale
	var tool_key := ""
	if current_icon_set == "colorful_lucide" and icon_name in ["pen", "shape_line", "shape_arrow", "shape_rect", "shape_circle", "shape_triangle", "shape_curve", "dashed", "text", "highlighter", "lasso_highlighter"]:
		tool_key = "_%s_%s" % [dynamic_pen_color.to_html(false), dynamic_hl_color.to_html(false)]
	var key := "%s_%d_%s_%s%s_%.2f_%.2f" % [current_icon_set, 1 if light_ui_mode else 0, custom_mono_hex, icon_name, tool_key, size_px, icon_line]
	if _cache.has(key):
		return _cache[key]
	if _cache.size() > 1024:
		_cache.clear()
	if current_icon_set == "classic_gray":
		var img := _from_sheet("classic", icon_name, true)
		if img != null:
			return _keep(key, SheetIcon.make(img, size_px), icon_name, size_px)
	elif pixels() and _extra("pixel")["CELLS"].has(icon_name):
		if current_icon_set == "pixel_color":
			var a: Array = _extra("pixel")["COLORED"][icon_name]
			var cols: Array = _extra("pixel")["COLORS"][a[0]]
			return _keep(key, PixelIcon.make_colored(a[1], Color.html(cols[0]), Color.html(cols[1]), size_px, light_ui_mode), icon_name, size_px)
		var mono := custom_mono_hex if not custom_mono_hex.is_empty() else ("#1e293b" if light_ui_mode else "#ffffff")
		return _keep(key, PixelIcon.make(_extra("pixel")["CELLS"][icon_name], size_px, Color.html(mono)), icon_name, size_px)
	var raw_svg := ""
	if IconPacksData.PACKS.has(current_icon_set):
		var pack_dict: Dictionary = IconPacksData.PACKS[current_icon_set]
		raw_svg = str(pack_dict.get(icon_name, ""))
	if raw_svg.is_empty() and STAND_IN.has(current_icon_set):
		raw_svg = str(_extra(current_icon_set).get("ICONS", {}).get(icon_name, ""))
	if raw_svg.is_empty():
		raw_svg = str(SVG_DATA.get(icon_name, ""))
	if raw_svg.is_empty():
		return null
	var svg := _styled_svg(icon_name, raw_svg)
	if icon_line != 1.0:
		svg = _thicker(svg)
	var scale := maxf(0.25, size_px / 24.0)
	var tex := DPITexture.create_from_string(svg, scale)
	return _keep(key, tex, icon_name, size_px)


# With its name, so that refresh_tree_icons can swap it for the one from another set, wherever it ended up.
static func _keep(key: String, tex: Texture2D, icon_name: String, size_px: float) -> Texture2D:
	tex.set_meta("icon", [icon_name, size_px / icon_scale])
	_cache[key] = tex
	return tex


static func _again(old: Texture2D) -> Texture2D:
	if old == null or not old.has_meta("icon"):
		return old
	var a: Array = old.get_meta("icon")
	return get_icon(a[0], a[1])


static var _stroke_re: RegEx


static func _thicker(svg: String) -> String:
	if _stroke_re == null:
		_stroke_re = RegEx.create_from_string("stroke-width=\"([0-9.]+)\"")
	var out := ""
	var at := 0
	for m in _stroke_re.search_all(svg):
		out += svg.substr(at, m.get_start() - at) + "stroke-width=\"%.2f\"" % (m.get_string(1).to_float() * icon_line)
		at = m.get_end()
	return out + svg.substr(at)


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
	tr.custom_minimum_size = Vector2(size_px, size_px) * icon_scale
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.modulate = tint
	return tr


## Fonts made of pixels: [pixels of the whole font size, pixels a capital letter is high]
const PIXEL_FONTS := {"tiny5": [8.0, 5.0], "galmuri7": [8.0, 7.0], "monocraft": [9.0, 7.0], "departure": [11.0, 8.0], "jersey": [18.67, 10.0], "galmuri11": [12.0, 11.0], "galmuri11b": [12.0, 11.0]}
static var pixel_font: Array = []        # what is in use, empty for ordinary fonts


## The nearest size at which every pixel of a pixel font covers a whole number of screen pixels, with
## letters about as high as those of other fonts. Ordinary fonts stay as they are.
static func whole_text(wanted: int) -> int:
	if pixel_font.is_empty():
		return wanted
	var on := PixelIcon._density()
	var fit := 0.7 * wanted * on / float(pixel_font[1])
	if fit < (0.64 if on >= 1.5 else 0.5):
		# A font with many pixels on a screen with few: there is no room for whole ones.
		return maxi(6, roundi(float(pixel_font[0]) * fit / on))
	# On a fine screen rather a little too large than half as large.
	var k := maxf(1.0, floorf(fit + (0.65 if on >= 1.5 else 0.45)))
	return maxi(6, roundi(float(pixel_font[0]) * k / on))


## The size of ordinary text in windows: the names of settings, buttons, switches and fields alike.
static func body_text() -> int:
	return 14 if touch_ui() else 13


## Gives everything in there that has no size of its own the ordinary one. Small print and headlines stay.
static func even_text(root: Node) -> void:
	for n in root.get_children():
		if (n is Label or n is Button or n is LineEdit) and not n.has_theme_font_size_override("font_size"):
			(n as Control).add_theme_font_size_override("font_size", body_text())
		even_text(n)


# Buttons meant for fingers are bigger than those meant for a mouse.
static func touch_ui() -> bool:
	return OS.get_name() in ["iOS", "Android"]


static func _refresh_icons_when_shown(c: Control) -> void:
	if c.has_meta("_icons_stale"):
		return
	c.set_meta("_icons_stale", true)
	var on_shown := func():
		if c.visible and c.has_meta("_icons_stale"):
			c.remove_meta("_icons_stale")
			refresh_tree_icons(c, true)
	if not c.has_meta("_icons_hooked"):
		c.set_meta("_icons_hooked", true)
		c.visibility_changed.connect(on_shown)


static func refresh_tree_icons(root_node: Node, skip_hidden: bool = false) -> void:
	if root_node == null or root_node is SubViewport:
		return
	if root_node is Control and not (root_node as Control).visible and (skip_hidden or root_node is NotesManager):
		_refresh_icons_when_shown(root_node)
		return
	if root_node is Button and root_node.has_meta("_ui_icon_name"):
		var b := root_node as Button
		b.icon = get_icon(str(b.get_meta("_ui_icon_name")), float(b.get_meta("_ui_icon_size", 20.0)))
	elif root_node is TextureRect and root_node.has_meta("_ui_icon_name"):
		var tr := root_node as TextureRect
		tr.texture = get_icon(str(tr.get_meta("_ui_icon_name")), float(tr.get_meta("_ui_icon_size", 16.0)))
		if tr.expand_mode == TextureRect.EXPAND_IGNORE_SIZE and tr.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED:
			tr.custom_minimum_size = Vector2.ONE * float(tr.get_meta("_ui_icon_size", 16.0)) * icon_scale
	elif root_node is LineEdit and root_node.has_meta("_ui_icon_name"):
		(root_node as LineEdit).right_icon = get_icon(str(root_node.get_meta("_ui_icon_name")), 16.0)
	elif root_node is Button:
		(root_node as Button).icon = _again((root_node as Button).icon)
	elif root_node is TextureRect:
		(root_node as TextureRect).texture = _again((root_node as TextureRect).texture)
	elif root_node is PopupMenu:
		for i in (root_node as PopupMenu).item_count:
			(root_node as PopupMenu).set_item_icon(i, _again((root_node as PopupMenu).get_item_icon(i)))
	if root_node is CanvasItem:
		(root_node as CanvasItem).queue_redraw()      # many draw their icons themselves
	for ch in root_node.get_children():
		refresh_tree_icons(ch, skip_hidden)


## A button that does something else when it is held down. held(was_on) hears whether the button was lit
## when the finger came down.
static func tap_or_hold(b: Button, tap: Callable, held: Callable, lit: Callable) -> void:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = 0.45
	b.add_child(t)
	var done := [false, false]
	b.button_down.connect(func():
		done[0] = false
		done[1] = bool(lit.call())
		t.start())
	b.button_up.connect(t.stop)
	t.timeout.connect(func():
		if not b.is_pressed() or b.disabled:
			return
		done[0] = true
		if OS.has_feature("mobile"):
			Input.vibrate_handheld(14)
		held.call(done[1]))
	b.pressed.connect(func():
		if done[0]:
			done[0] = false
			return
		tap.call())


## How round things are that have no value of their own in the themes, compared to usual.
static var round_all := 1.0
## Sizes of icons and thickness of their lines, compared to usual.
static var icon_scale := 1.0
static var icon_line := 1.0


static func soft(n: float) -> int:
	return roundi(n * round_all)


## Calls it once for a tap, and again and again while the button is held.
static func repeat_while_held(b: Button, what: Callable) -> void:
	var t := Timer.new()
	t.one_shot = true
	b.add_child(t)
	var ran := [false]
	t.timeout.connect(func():
		if not b.is_pressed() or b.disabled:
			return
		ran[0] = true
		what.call()
		t.start(0.07)
	)
	b.button_down.connect(func():
		ran[0] = false
		t.start(0.45)
	)
	b.button_up.connect(t.stop)
	b.pressed.connect(func():
		if not ran[0]:
			what.call()
	)


static func make_slider_step_button(slider: HSlider, delta_sign: float, on_stepped: Callable = Callable()) -> Button:
	var b := Button.new()
	b.text = "-" if delta_sign < 0.0 else "+"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(32, 32) if touch_ui() else Vector2(18, 18)
	b.add_theme_font_size_override("font_size", 16 if touch_ui() else 11)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	repeat_while_held(b, func():
		if not is_instance_valid(slider):
			return
		if slider.has_method("nudge"):
			slider.call("nudge", delta_sign)
		else:
			var st: float = slider.step if slider.step > 0.0 else 1.0
			slider.value = clampf(snappedf(slider.value + delta_sign * st, st), slider.min_value, slider.max_value)
		if on_stepped.is_valid():
			on_stepped.call(slider.value)
	)
	if slider.has_method("replaces"):
		slider.call("replaces", b)
	return b


static func make_slider_grabber(fill_col: Color, border_col: Color, radius_px: int, highlighted: bool = false, look := 0, much := 1.0) -> Texture2D:
	var fh := "#" + fill_col.to_html(false)
	var bh := "#" + border_col.to_html(false)
	var key := "grab_%s_%s_%d_%d_%d_%.2f" % [fh, bh, radius_px, 1 if highlighted else 0, look, much]
	if _cache.has(key):
		return _cache[key]
	var bw := 2.2 if highlighted else 1.6
	var body := ""
	match look:
		2: body = "<circle cx=\"8\" cy=\"8\" r=\"6\" fill=\"%s\"/>" % bh
		3: body = "<rect x=\"2.5\" y=\"2.5\" width=\"11\" height=\"11\" rx=\"1.5\" fill=\"%s\" stroke=\"%s\" stroke-width=\"%.1f\"/>" % [fh, bh, bw]
		4: body = "<rect x=\"5.5\" y=\"0.5\" width=\"5\" height=\"15\" rx=\"2.5\" fill=\"%s\"/>" % bh
		5: body = ""
		_:
			var r := 7 if look == 1 else clampi(radius_px, 0, 7)
			body = "<rect x=\"2\" y=\"2\" width=\"12\" height=\"12\" rx=\"%d\" ry=\"%d\" fill=\"%s\" stroke=\"%s\" stroke-width=\"%.1f\"/>" % [r, r, fh, bh, bw]
	var svg := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"16\" height=\"16\" viewBox=\"0 0 16 16\">%s</svg>" % body
	var tex := DPITexture.create_from_string(svg, much)
	_cache[key] = tex
	return tex


static func make_toggle_icon(on: bool, track_col: Color, knob_col: Color, border_col: Color, sharp: bool) -> Texture2D:
	var th := "#" + track_col.to_html(false)
	var kh := "#" + knob_col.to_html(false)
	var bh := "#" + border_col.to_html(false)
	var key := "tgl_%d_%s_%s_%s_%d" % [1 if on else 0, th, kh, bh, 1 if sharp else 0]
	if _cache.has(key):
		return _cache[key]
	var rx := 0 if sharp else 9
	var krx := 0 if sharp else 6
	var kx := 19 if on else 5
	var svg := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"36\" height=\"20\" viewBox=\"0 0 36 20\"><rect x=\"1\" y=\"1\" width=\"34\" height=\"18\" rx=\"%d\" ry=\"%d\" fill=\"%s\" stroke=\"%s\" stroke-width=\"1.6\"/><rect x=\"%d\" y=\"4\" width=\"12\" height=\"12\" rx=\"%d\" ry=\"%d\" fill=\"%s\"/></svg>" % [rx, rx, th, bh, kx, krx, krx, kh]
	var tex := DPITexture.create_from_string(svg, 1.0)
	_cache[key] = tex
	return tex


static func make_split_grabber(pill_col: Color, border_col: Color, dot_col: Color, sharp: bool) -> Texture2D:
	var ph := "#" + pill_col.to_html(false)
	var bh := "#" + border_col.to_html(false)
	var dh := "#" + dot_col.to_html(false)
	var key := "sgrab_%s_%s_%s_%d" % [ph, bh, dh, 1 if sharp else 0]
	if _cache.has(key):
		return _cache[key]
	var rx := 0 if sharp else 4
	var dots := ""
	if sharp:
		dots = "<rect x=\"3\" y=\"13\" width=\"4\" height=\"2\" fill=\"%s\"/><rect x=\"3\" y=\"19\" width=\"4\" height=\"2\" fill=\"%s\"/><rect x=\"3\" y=\"25\" width=\"4\" height=\"2\" fill=\"%s\"/>" % [dh, dh, dh]
	else:
		dots = "<circle cx=\"5\" cy=\"14\" r=\"1.3\" fill=\"%s\"/><circle cx=\"5\" cy=\"20\" r=\"1.3\" fill=\"%s\"/><circle cx=\"5\" cy=\"26\" r=\"1.3\" fill=\"%s\"/>" % [dh, dh, dh]
	var svg := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"10\" height=\"40\" viewBox=\"0 0 10 40\"><rect x=\"1\" y=\"2\" width=\"8\" height=\"36\" rx=\"%d\" ry=\"%d\" fill=\"%s\" stroke=\"%s\" stroke-width=\"1.2\"/>%s</svg>" % [rx, rx, ph, bh, dots]
	var tex := DPITexture.create_from_string(svg, 1.0)
	_cache[key] = tex
	return tex


static func _srgb_to_lin(c: float) -> float:
	return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)


static func make_swatch_check_icon(swatch_col: Color, size_px: float = 16.0) -> Texture2D:
	var lum := 0.2126 * _srgb_to_lin(swatch_col.r) + 0.7152 * _srgb_to_lin(swatch_col.g) + 0.0722 * _srgb_to_lin(swatch_col.b)
	var fg_hex := "#ffffff"
	var halo_hex := "#000000"
	var key := "swatch_chk2_%s_%s_%s_%.1f" % [pixels(), fg_hex, halo_hex, size_px]
	if _cache.has(key):
		return _cache[key]
	if pixels():
		_cache[key] = PixelIcon.swatch_check(size_px)
		return _cache[key]
	var svg := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M20 6 9 17l-5-5\" stroke=\"%s\" stroke-width=\"5.4\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/><path d=\"M20 6 9 17l-5-5\" stroke=\"%s\" stroke-width=\"2.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></svg>" % [halo_hex, fg_hex]
	var tex := DPITexture.create_from_string(svg, maxf(0.25, size_px / 24.0))
	_cache[key] = tex
	return tex


static func make_pixel_charm_icon(kind: String, size_px: float = 18.0) -> Texture2D:
	var key := "pxcharm_%s_%.1f" % [kind, size_px]
	if _cache.has(key):
		return _cache[key]
	var svg := ""
	var base_w := 16.0
	if kind == "acorn":
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"16\" height=\"16\" viewBox=\"0 0 16 16\"><rect x=\"7\" y=\"1\" width=\"2\" height=\"2\" fill=\"#4a2f1d\"/><rect x=\"4\" y=\"3\" width=\"8\" height=\"2\" fill=\"#5c3a21\"/><rect x=\"3\" y=\"5\" width=\"10\" height=\"2\" fill=\"#704628\"/><rect x=\"4\" y=\"4\" width=\"2\" height=\"1\" fill=\"#9c6644\"/><rect x=\"4\" y=\"7\" width=\"8\" height=\"4\" fill=\"#b86f38\"/><rect x=\"5\" y=\"8\" width=\"2\" height=\"2\" fill=\"#e8a86b\"/><rect x=\"5\" y=\"11\" width=\"6\" height=\"2\" fill=\"#9c5524\"/><rect x=\"7\" y=\"13\" width=\"2\" height=\"2\" fill=\"#5c3a21\"/></svg>"
	elif kind == "mushroom":
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"16\" height=\"16\" viewBox=\"0 0 16 16\"><rect x=\"5\" y=\"2\" width=\"6\" height=\"2\" fill=\"#d94e34\"/><rect x=\"3\" y=\"4\" width=\"10\" height=\"3\" fill=\"#d94e34\"/><rect x=\"2\" y=\"7\" width=\"12\" height=\"2\" fill=\"#b83a24\"/><rect x=\"5\" y=\"4\" width=\"2\" height=\"2\" fill=\"#fff3d6\"/><rect x=\"10\" y=\"5\" width=\"2\" height=\"2\" fill=\"#fff3d6\"/><rect x=\"6\" y=\"9\" width=\"4\" height=\"5\" fill=\"#f5e1b8\"/><rect x=\"6\" y=\"9\" width=\"4\" height=\"1\" fill=\"#d4b483\"/><rect x=\"5\" y=\"14\" width=\"6\" height=\"1\" fill=\"#5c3a21\"/></svg>"
	elif kind == "duck":
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"16\" height=\"16\" viewBox=\"0 0 16 16\"><rect x=\"3\" y=\"3\" width=\"4\" height=\"3\" fill=\"#1f6f43\"/><rect x=\"2\" y=\"4\" width=\"2\" height=\"1\" fill=\"#f5b726\"/><rect x=\"4\" y=\"4\" width=\"1\" height=\"1\" fill=\"#111111\"/><rect x=\"4\" y=\"6\" width=\"3\" height=\"1\" fill=\"#ffffff\"/><rect x=\"4\" y=\"7\" width=\"8\" height=\"4\" fill=\"#8c6239\"/><rect x=\"6\" y=\"8\" width=\"5\" height=\"2\" fill=\"#f5efe0\"/><rect x=\"11\" y=\"6\" width=\"2\" height=\"2\" fill=\"#5c3d2e\"/><rect x=\"6\" y=\"11\" width=\"1\" height=\"2\" fill=\"#e88b25\"/><rect x=\"9\" y=\"11\" width=\"1\" height=\"2\" fill=\"#e88b25\"/></svg>"
	elif kind == "duckling":
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"16\" height=\"16\" viewBox=\"0 0 16 16\"><rect x=\"5\" y=\"4\" width=\"4\" height=\"3\" fill=\"#ffd147\"/><rect x=\"4\" y=\"5\" width=\"1\" height=\"1\" fill=\"#f08020\"/><rect x=\"6\" y=\"5\" width=\"1\" height=\"1\" fill=\"#2a1b0e\"/><rect x=\"5\" y=\"7\" width=\"6\" height=\"4\" fill=\"#ffd147\"/><rect x=\"7\" y=\"8\" width=\"3\" height=\"2\" fill=\"#f5b726\"/><rect x=\"6\" y=\"11\" width=\"1\" height=\"2\" fill=\"#f08020\"/><rect x=\"9\" y=\"11\" width=\"1\" height=\"2\" fill=\"#f08020\"/></svg>"
	elif kind == "tree":
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"16\" height=\"16\" viewBox=\"0 0 16 16\"><rect x=\"6\" y=\"1\" width=\"4\" height=\"2\" fill=\"#4f8f47\"/><rect x=\"4\" y=\"3\" width=\"8\" height=\"3\" fill=\"#3b7a3a\"/><rect x=\"5\" y=\"3\" width=\"3\" height=\"2\" fill=\"#70b55b\"/><rect x=\"3\" y=\"6\" width=\"10\" height=\"4\" fill=\"#2c6132\"/><rect x=\"5\" y=\"6\" width=\"2\" height=\"2\" fill=\"#d94e34\"/><rect x=\"10\" y=\"7\" width=\"2\" height=\"2\" fill=\"#f5b726\"/><rect x=\"7\" y=\"10\" width=\"2\" height=\"5\" fill=\"#6b442a\"/><rect x=\"6\" y=\"14\" width=\"4\" height=\"1\" fill=\"#4a2f1d\"/></svg>"
	elif kind == "forest_panorama":
		base_w = 240.0
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"240\" height=\"22\" viewBox=\"0 0 240 22\">" \
			+ "<rect x=\"0\" y=\"0\" width=\"240\" height=\"7\" fill=\"#f5d59c\"/>" \
			+ "<rect x=\"0\" y=\"7\" width=\"240\" height=\"7\" fill=\"#fae6bd\"/>" \
			+ "<rect x=\"0\" y=\"14\" width=\"240\" height=\"4\" fill=\"#87b863\"/>" \
			+ "<rect x=\"0\" y=\"18\" width=\"240\" height=\"4\" fill=\"#5d8f44\"/>" \
			+ "<rect x=\"12\" y=\"14\" width=\"6\" height=\"2\" fill=\"#a9d47f\"/><rect x=\"46\" y=\"16\" width=\"8\" height=\"2\" fill=\"#467336\"/>" \
			+ "<rect x=\"92\" y=\"14\" width=\"10\" height=\"2\" fill=\"#a9d47f\"/><rect x=\"154\" y=\"15\" width=\"8\" height=\"2\" fill=\"#467336\"/>" \
			+ "<rect x=\"204\" y=\"14\" width=\"10\" height=\"2\" fill=\"#a9d47f\"/>" \
			+ "<rect x=\"18\" y=\"3\" width=\"6\" height=\"3\" fill=\"#3f7a3c\"/><rect x=\"15\" y=\"6\" width=\"12\" height=\"6\" fill=\"#2d5e30\"/><rect x=\"20\" y=\"12\" width=\"2\" height=\"5\" fill=\"#6b442a\"/>" \
			+ "<rect x=\"34\" y=\"5\" width=\"8\" height=\"4\" fill=\"#5a9949\"/><rect x=\"32\" y=\"9\" width=\"12\" height=\"4\" fill=\"#3b7338\"/><rect x=\"37\" y=\"13\" width=\"2\" height=\"4\" fill=\"#6b442a\"/>" \
			+ "<rect x=\"58\" y=\"11\" width=\"6\" height=\"3\" fill=\"#d94e34\"/><rect x=\"60\" y=\"12\" width=\"2\" height=\"1\" fill=\"#fff3d6\"/><rect x=\"60\" y=\"14\" width=\"2\" height=\"3\" fill=\"#f5e1b8\"/>" \
			+ "<rect x=\"84\" y=\"10\" width=\"8\" height=\"4\" fill=\"#8c5228\"/><rect x=\"82\" y=\"11\" width=\"3\" height=\"2\" fill=\"#6b3d1d\"/><rect x=\"85\" y=\"14\" width=\"2\" height=\"3\" fill=\"#5c3317\"/><rect x=\"90\" y=\"14\" width=\"2\" height=\"3\" fill=\"#5c3317\"/>" \
			+ "<rect x=\"118\" y=\"2\" width=\"8\" height=\"4\" fill=\"#4f8f47\"/><rect x=\"114\" y=\"6\" width=\"16\" height=\"6\" fill=\"#2e6132\"/><rect x=\"121\" y=\"12\" width=\"2\" height=\"5\" fill=\"#6b442a\"/>" \
			+ "<rect x=\"148\" y=\"10\" width=\"4\" height=\"2\" fill=\"#1f6f43\"/><rect x=\"147\" y=\"11\" width=\"2\" height=\"1\" fill=\"#f5b726\"/><rect x=\"150\" y=\"12\" width=\"6\" height=\"3\" fill=\"#f5efe0\"/><rect x=\"151\" y=\"15\" width=\"1\" height=\"2\" fill=\"#e88b25\"/><rect x=\"154\" y=\"15\" width=\"1\" height=\"2\" fill=\"#e88b25\"/>" \
			+ "<rect x=\"162\" y=\"13\" width=\"4\" height=\"3\" fill=\"#ffd147\"/><rect x=\"168\" y=\"13\" width=\"4\" height=\"3\" fill=\"#ffd147\"/>" \
			+ "<rect x=\"190\" y=\"4\" width=\"10\" height=\"4\" fill=\"#c97b3a\"/><rect x=\"188\" y=\"8\" width=\"14\" height=\"5\" fill=\"#a35c29\"/><rect x=\"194\" y=\"13\" width=\"2\" height=\"4\" fill=\"#5c3a21\"/>" \
			+ "<rect x=\"214\" y=\"11\" width=\"6\" height=\"3\" fill=\"#d95b26\"/><rect x=\"212\" y=\"10\" width=\"3\" height=\"2\" fill=\"#d95b26\"/><rect x=\"219\" y=\"12\" width=\"3\" height=\"2\" fill=\"#fff3d6\"/><rect x=\"215\" y=\"14\" width=\"1\" height=\"3\" fill=\"#4a2f1d\"/><rect x=\"218\" y=\"14\" width=\"1\" height=\"3\" fill=\"#4a2f1d\"/>" \
			+ "</svg>"
	elif kind == "nes_stripe":
		base_w = 120.0
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"120\" height=\"6\" viewBox=\"0 0 120 6\"><rect x=\"0\" y=\"0\" width=\"120\" height=\"2\" fill=\"#26262a\"/><rect x=\"0\" y=\"2\" width=\"120\" height=\"3\" fill=\"#d92626\"/><rect x=\"0\" y=\"5\" width=\"120\" height=\"1\" fill=\"#26262a\"/></svg>"
	elif kind == "nes_controller":
		base_w = 44.0
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"44\" height=\"22\" viewBox=\"0 0 44 22\">" \
			+ "<rect x=\"1\" y=\"1\" width=\"42\" height=\"20\" fill=\"#e4e2dc\" stroke=\"#26262a\" stroke-width=\"2\"/>" \
			+ "<rect x=\"4\" y=\"4\" width=\"36\" height=\"14\" fill=\"#323238\"/>" \
			+ "<rect x=\"7\" y=\"9\" width=\"8\" height=\"3\" fill=\"#111114\"/><rect x=\"10\" y=\"6\" width=\"3\" height=\"9\" fill=\"#111114\"/>" \
			+ "<rect x=\"18\" y=\"13\" width=\"4\" height=\"2\" fill=\"#8b8b94\"/><rect x=\"23\" y=\"13\" width=\"4\" height=\"2\" fill=\"#8b8b94\"/>" \
			+ "<rect x=\"29\" y=\"9\" width=\"4\" height=\"4\" fill=\"#d92626\"/><rect x=\"35\" y=\"9\" width=\"4\" height=\"4\" fill=\"#d92626\"/>" \
			+ "<rect x=\"19\" y=\"6\" width=\"2\" height=\"2\" fill=\"#ef4444\"/>" \
			+ "</svg>"
	elif kind == "matcha_cup":
		base_w = 24.0
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\">" \
			+ "<path d=\"M4 10h12v5a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5v-5z\" fill=\"#6b9071\" stroke=\"#1f3a28\" stroke-width=\"1.6\"/>" \
			+ "<path d=\"M16 11h2.5a2.5 2.5 0 0 1 0 5H16\" stroke=\"#1f3a28\" stroke-width=\"1.6\"/>" \
			+ "<path d=\"M8 6c0-1.5 1.5-1.5 1.5-3M12 6c0-1.5 1.5-1.5 1.5-3\" stroke=\"#5a8264\" stroke-width=\"1.5\" stroke-linecap=\"round\"/>" \
			+ "</svg>"
	elif kind == "bauhaus_stamp":
		base_w = 28.0
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"28\" height=\"16\" viewBox=\"0 0 28 16\">" \
			+ "<rect x=\"1\" y=\"2\" width=\"11\" height=\"11\" fill=\"#111111\" stroke=\"#d8d4cc\" stroke-width=\".9\"/>" \
			+ "<circle cx=\"20\" cy=\"7.5\" r=\"5.5\" fill=\"#e63946\"/>" \
			+ "</svg>"
	elif kind == "neon_bar":
		base_w = 120.0
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"120\" height=\"4\" viewBox=\"0 0 120 4\"><rect x=\"0\" y=\"0\" width=\"40\" height=\"4\" fill=\"#22d3ee\"/><rect x=\"40\" y=\"0\" width=\"40\" height=\"4\" fill=\"#a855f7\"/><rect x=\"80\" y=\"0\" width=\"40\" height=\"4\" fill=\"#ec4899\"/></svg>"
	elif kind == "aurora_bar":
		base_w = 120.0
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"120\" height=\"4\" viewBox=\"0 0 120 4\"><rect x=\"0\" y=\"0\" width=\"40\" height=\"4\" fill=\"#8fbcbb\"/><rect x=\"40\" y=\"0\" width=\"40\" height=\"4\" fill=\"#88c0d0\"/><rect x=\"80\" y=\"0\" width=\"40\" height=\"4\" fill=\"#81a1c1\"/></svg>"
	elif kind == "snowflake":
		base_w = 20.0
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"20\" height=\"20\" viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"#88c0d0\" stroke-width=\"1.7\" stroke-linecap=\"round\"><line x1=\"10\" y1=\"2\" x2=\"10\" y2=\"18\"/><line x1=\"2\" y1=\"10\" x2=\"18\" y2=\"10\"/><line x1=\"4.3\" y1=\"4.3\" x2=\"15.7\" y2=\"15.7\"/><line x1=\"15.7\" y1=\"4.3\" x2=\"4.3\" y2=\"15.7\"/></svg>"
	elif kind == "moon_stars":
		base_w = 24.0
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"20\" viewBox=\"0 0 24 20\" fill=\"none\"><path d=\"M13 3a7 7 0 1 0 7 9.5A5.5 5.5 0 0 1 13 3z\" fill=\"#93c5fd\"/><circle cx=\"18\" cy=\"5\" r=\"1.3\" fill=\"#fde68a\"/><circle cx=\"21\" cy=\"8\" r=\"0.9\" fill=\"#fde68a\"/></svg>"
	elif kind == "sun_cloud":
		base_w = 26.0
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"26\" height=\"20\" viewBox=\"0 0 26 20\" fill=\"none\"><circle cx=\"9\" cy=\"8\" r=\"4.5\" fill=\"#fbbf24\"/><path d=\"M10 16h10a3.5 3.5 0 0 0 .5-6.95A4.5 4.5 0 0 0 12 8.5a3.5 3.5 0 0 0-2 7.5z\" fill=\"#e2e8f0\" stroke=\"#94a3b8\" stroke-width=\"1.2\"/></svg>"
	if svg.is_empty():
		return null
	var tex := DPITexture.create_from_string(svg, maxf(0.5, size_px / base_w) if base_w > 32.0 else maxf(0.5, size_px / 16.0))
	_cache[key] = tex
	return tex


static func make_pixel_moss_texture() -> Texture2D:
	if _cache.has("px_moss_tile"):
		return _cache["px_moss_tile"]
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_dark := Color(0.24, 0.42, 0.22, 0.14)
	var c_light := Color(0.95, 0.98, 0.85, 0.18)
	var c_bark := Color(0.45, 0.30, 0.18, 0.10)
	var specks_dark := [Vector2i(2, 4), Vector2i(3, 4), Vector2i(14, 2), Vector2i(22, 8), Vector2i(23, 8), Vector2i(8, 16), Vector2i(28, 18), Vector2i(16, 26), Vector2i(17, 26), Vector2i(6, 28)]
	var specks_light := [Vector2i(6, 6), Vector2i(18, 10), Vector2i(19, 10), Vector2i(10, 22), Vector2i(26, 24), Vector2i(27, 24), Vector2i(4, 14), Vector2i(24, 4)]
	var specks_bark := [Vector2i(12, 12), Vector2i(26, 14), Vector2i(8, 26)]
	for p in specks_dark:
		img.set_pixel(p.x, p.y, c_dark)
		img.set_pixel((p.x + 1) % 32, (p.y + 1) % 32, c_dark)
	for p in specks_light:
		img.set_pixel(p.x, p.y, c_light)
		img.set_pixel((p.x + 1) % 32, p.y, c_light)
	for p in specks_bark:
		img.set_pixel(p.x, p.y, c_bark)
	var tex := ImageTexture.create_from_image(img)
	_cache["px_moss_tile"] = tex
	return tex


## Icon and text together in the middle of a wide button; the button alone would push the icon
## to its left edge.
static func apply_centered(btn: Button, icon_name: String, size_px: float, text: String, font_size := 14) -> void:
	btn.icon = null
	btn.text = ""
	var box := btn.get_node_or_null("Centered") as HBoxContainer
	if box == null:
		box = HBoxContainer.new()
		box.name = "Centered"
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 8)
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var tr := TextureRect.new()
		tr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(tr)
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
		btn.add_child(box)
		var fit := func(): btn.custom_minimum_size.x = maxf(btn.custom_minimum_size.x, box.get_combined_minimum_size().x + 20.0)
		box.minimum_size_changed.connect(fit)
		btn.ready.connect(fit)
	var t := box.get_child(0) as TextureRect
	t.set_meta("_ui_icon_name", icon_name)
	t.set_meta("_ui_icon_size", size_px)
	t.texture = get_icon(icon_name, size_px)
	(box.get_child(1) as Label).text = text
	(box.get_child(1) as Label).add_theme_font_size_override("font_size", font_size)


# Smoother than the outline is wide, and Godot draws a line through round buttons.
static func smooth_stylebox(sb: StyleBoxFlat, detail: int = 8, aa_size: float = 0.95) -> StyleBoxFlat:
	if sb == null:
		return null
	sb.corner_detail = detail
	sb.anti_aliasing = (aa_size > 0.0)
	if aa_size > 0.0:
		sb.anti_aliasing_size = aa_size
	return sb


static var corner_detail := 8             # what ordinary corners have at the moment
static var corner_aa := true


static func update_theme_corner_detail(t: Theme, detail: int = 8, aa_size: float = 0.95) -> void:
	corner_detail = maxi(detail, 5)
	corner_aa = aa_size > 0.0 or detail == 1
	if t == null:
		return
	# Every stylebox setter makes the Theme emit `changed`, and every emission queues a
	# full THEME_CHANGED pass over the whole UI tree. Batch them into a single one.
	var was_blocked := t.is_blocking_signals()
	t.set_block_signals(true)
	for tn in t.get_stylebox_type_list():
		for sn in t.get_stylebox_list(tn):
			var sb := t.get_stylebox(sn, tn)
			if sb is StyleBoxFlat:
				smooth_stylebox(sb as StyleBoxFlat, detail, aa_size)
	if not was_blocked:
		t.set_block_signals(false)
		t.emit_changed()


static func create_smooth_theme(detail: int = 8, aa_size: float = 0.95) -> Theme:
	var t := Theme.new()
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
	return t


static func apply_smooth_theme(ctrl: Control, detail: int = 8, aa_size: float = 0.95) -> void:
	if ctrl == null:
		return
	ctrl.theme = create_smooth_theme(detail, aa_size)


static func _is_visible_under(node: Control, stop_ancestor: Control) -> bool:
	var cur: Node = node
	while cur != null:
		if cur == stop_ancestor:
			return true
		if cur is Control and not (cur as Control).visible:
			return false
		cur = cur.get_parent()
	return true


static func align_slider_rows(rows: Array, stop_ancestor: Control = null, min_val_width: float = 38.0) -> void:
	var vis_rows: Array[HBoxContainer] = []
	for r_var in rows:
		if not (r_var is HBoxContainer):
			continue
		var row := r_var as HBoxContainer
		if row.get_child_count() < 5:
			continue
		var lbl := row.get_child(0) as Label
		var sld := row.get_child(2) as HSlider
		var val_lbl := row.get_child(4) as Label
		if lbl == null or sld == null or val_lbl == null:
			continue
		sld.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		lbl.custom_minimum_size.x = 0.0
		var is_vis := _is_visible_under(row, stop_ancestor) if stop_ancestor != null else row.visible
		if is_vis:
			vis_rows.append(row)
	if vis_rows.is_empty():
		return
	var max_lbl_w := 0.0
	var max_val_w := min_val_width
	for row in vis_rows:
		var lbl := row.get_child(0) as Label
		var val_lbl := row.get_child(4) as Label
		var l_font := lbl.get_theme_font("font")
		var l_fs := lbl.get_theme_font_size("font_size")
		var lw := lbl.get_combined_minimum_size().x
		if l_font != null and l_fs > 0:
			lw = maxf(lw, l_font.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l_fs).x)
		if lw > max_lbl_w:
			max_lbl_w = lw
		val_lbl.custom_minimum_size.x = 0.0
		var v_font := val_lbl.get_theme_font("font")
		var v_fs := val_lbl.get_theme_font_size("font_size")
		var vw := val_lbl.get_combined_minimum_size().x
		if v_font != null and v_fs > 0:
			vw = maxf(vw, v_font.get_string_size("100%", HORIZONTAL_ALIGNMENT_LEFT, -1, v_fs).x + 2.0)
		if vw > max_val_w:
			max_val_w = vw
	var target_lbl_w := ceilf(max_lbl_w) if vis_rows.size() >= 2 else 0.0
	var target_val_w := ceilf(max_val_w)
	for row in vis_rows:
		(row.get_child(0) as Label).custom_minimum_size.x = target_lbl_w
		(row.get_child(4) as Label).custom_minimum_size.x = target_val_w


static func configure_simple_color_picker(picker: ColorPicker, sv_w: int = 152, sv_h: int = 130, h_w: int = 18) -> void:
	if picker == null:
		return
	picker.edit_alpha = false
	if "edit_intensity" in picker:
		picker.set("edit_intensity", false)
	picker.presets_visible = false
	picker.sampler_visible = false
	picker.color_modes_visible = false
	picker.sliders_visible = false
	picker.hex_visible = false
	picker.can_add_swatches = false
	picker.add_theme_constant_override("sv_width", sv_w)
	picker.add_theme_constant_override("sv_height", sv_h)
	picker.add_theme_constant_override("h_width", h_w)
	picker.add_theme_constant_override("margin", 0)
	picker.custom_minimum_size = Vector2(sv_w + h_w + 14, sv_h + 6)

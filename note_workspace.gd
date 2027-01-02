class_name NoteWorkspace
extends Control

enum ViewMode { TABS, SPLIT }

# Optional feature modules are loaded on first use so startup never pays for their
# script compilation unless the user actually accesses those features.
var _pdf_exporter_script = null
var _webdav_script = null
var _np_importer_script = null


func _get_pdf_exporter_script():
	if _pdf_exporter_script == null:
		_pdf_exporter_script = load("res://pdf_exporter.gd")
	return _pdf_exporter_script


func _get_webdav_script():
	if _webdav_script == null:
		# Asked for ahead of time by _start_webdav(); this then only picks it up.
		_webdav_script = ResourceLoader.load_threaded_get(WEBDAV_PATH) if ResourceLoader.load_threaded_get_status(WEBDAV_PATH) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else load(WEBDAV_PATH)
	return _webdav_script


const InkSheet := preload("res://ink_sheet.gd")
const PdfText := preload("res://pdf_text.gd")
const FineToggle := preload("res://fine_toggle.gd")
const FineSlider := preload("res://fine_slider.gd")
const Tuning := preload("res://tuning.gd")
const Jobs := preload("res://jobs.gd")
const WEBDAV_PATH := "res://webdav_sync.gd"


# Reading and compiling the sync code takes a moment, so it happens on another thread.
func _start_webdav() -> void:
	if webdav_sync != null or not is_inside_tree():
		return
	if _webdav_script == null:
		if ResourceLoader.load_threaded_get_status(WEBDAV_PATH) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			return      # on its way
		if ResourceLoader.load_threaded_request(WEBDAV_PATH) == OK:
			while ResourceLoader.load_threaded_get_status(WEBDAV_PATH) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await get_tree().process_frame
	_setup_webdav_sync()


func _get_np_importer_script():
	if _np_importer_script == null:
		_np_importer_script = load("res://np_importer.gd")
	return _np_importer_script

@export var default_notebook: String = "General"

var current_mode: ViewMode = ViewMode.TABS
var canvases: Array[InkCanvas] = []
var active_tab_idx: int = 0
var split_left_idx: int = -1
var split_right_idx: int = -1
var _recent_tab_idx: int = -1

# Layout & Navigation Nodes
var tab_panel: PanelContainer
var tab_bar_row: BoxContainer
var tab_center_box: BoxContainer
var tab_scroll: ScrollContainer
var tab_strip: BoxContainer
## Where the theme puts the tabs: top, bottom, left or right
var tabs_at := "top"
var _root_box: BoxContainer
var _stage: Control                       # the place for page and frame
var _sky: ColorRect
var _page_fx: ColorRect
var _frame_live: Control                  # what moves in the frame
var _trail: PenTrail
var _sounds: UiSounds
var _was_writing := false
var _pen_was := Vector2.INF
var _origin_was := Vector2.INF
var _zoom_was := 1.0
var _live_drawn := 0
var _page_edge: Control                   # corners of the page
var _page_front: Control                  # what hangs over it
var btn_new_tab: Button
var _top_menus_docked := false
var _single_tab_chip: PanelContainer
var _tab_drawer_bar: PanelContainer
var _tab_drawer_btn: Button
var _tab_drawer_popup: PanelContainer
var _tab_drawer_list: VBoxContainer
var _single_tab_label: Label
var _single_tab_edit: LineEdit
var _top_menu_style_floating: StyleBoxFlat
var _top_menu_style_docked: StyleBoxEmpty
var _tab_pill_map: Array[PanelContainer] = []
var _renaming_tab_idx: int = -1
var _rename_line_edit: LineEdit = null
var _rebuilding_tabs := false

var canvas_area: Control
var split_container: SplitContainer                # one above the other when "split_down" is on
var split_drop_overlay: Control
var notes_manager: NotesManager
var active_note_pdf_dialog: FileDialog
var active_note_image_dialog: FileDialog
var active_note_file_dialog: FileDialog

# Top-left & Top-right floating HUD menus
var top_left_menu: PanelContainer
var top_right_menu: PanelContainer
var btn_back_notes: Button
var btn_undo: Button
var btn_redo: Button
var btn_finger_draw: Button
var pdf_page_box: HBoxContainer
var edit_pdf_page: LineEdit
var lbl_pdf_page_total: Label
var _pdf_total_pages: int = 1
static var OutlinePanel: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://outline_panel.gd")
static var LayersPanel: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://layers_panel.gd")
const PopupSheet := preload("res://popup_sheet.gd")
var btn_pdf_outline: Button
var chk_ol_show_top_add: CheckButton
var pdf_outline_popup: PanelContainer
var btn_layers: Button
var layers_popup: PanelContainer
var _add_sel_outline_slot: Control
var btn_add_sel_to_outline: Button
var _top_right_sep: VSeparator
var _insert_pdf_btn: Button
var _insert_scan_btn: Button
var _insert_file_btn: Button
var _insert_ref_btn: Button
var slider_outline_font_size: HSlider
var lbl_outline_font_size_val: Label

# Toolbar & Tabbar quick-settings popups (long press)
var toolbar_settings_popup: PanelContainer
var slider_tb_quick_scale: HSlider
var lbl_tb_quick_scale_val: Label
var opt_tb_quick_lines: OptionButton
var chk_tb_quick_dock: CheckButton
var chk_tb_quick_edge_float: CheckButton
var chk_tb_quick_autofit: CheckButton
var _grip_hold_timer: Timer
var _grip_pending_drag := false
var _grip_press_pos := Vector2.ZERO

# Toolbar Edit Mode
const DEFAULT_TOOLBAR_ITEMS: Array[String] = [
	"pen", "highlighter", "hull_highlighter", "eraser", "lasso_eraser",
	"spacer",
	"select", "screenshot", "text", "shape:0",
	"spacer",
	"insert", "toolbox",
	"spacer",
	"colors",
	"spacer",
	"sizes"
]
const ToolBox := preload("res://tool_box.gd")
static var TOOLBAR_CATALOG: Array[Dictionary] = ([
	{"id": "pen", "label": "Pen", "icon": "pen", "cat": "Drawing"},
	{"id": "highlighter", "label": "Highlight", "icon": "highlighter", "cat": "Drawing"},
	{"id": "hull_highlighter", "label": "Area HL", "icon": "lasso_highlighter", "cat": "Drawing"},
	{"id": "eraser", "label": "Eraser", "icon": "eraser", "cat": "Drawing"},
	{"id": "lasso_eraser", "label": "Sel Erase", "icon": "lasso_eraser", "cat": "Drawing"},
	{"id": "dashed", "label": "Dashed", "icon": "dashed", "cat": "Drawing"},
	{"id": "select", "label": "Select", "icon": "lasso", "cat": "Select & Shapes"},
	{"id": "rect_select", "label": "Rectangle", "icon": "select_square", "cat": "Select & Shapes"},
	{"id": "vspace", "label": "Add Space", "icon": "vertical_space", "cat": "Select & Shapes"},
	{"id": "screenshot", "label": "Snapshot", "icon": "screenshot", "cat": "Utilities"},
	{"id": "text", "label": "Text", "icon": "text", "cat": "Drawing"},
	{"id": "insert", "label": "Insert", "icon": "plus", "cat": "Utilities"},
	{"id": "sticker", "label": "Stickers", "icon": "sticker", "cat": "Utilities"},
	{"id": "image", "label": "Image", "icon": "image", "cat": "Utilities"},
	{"id": "undo", "label": "Undo", "icon": "undo", "cat": "Utilities"},
	{"id": "redo", "label": "Redo", "icon": "redo", "cat": "Utilities"},
	{"id": "colors", "label": "Colors", "icon": "highlighter", "cat": "Utilities"},
	{"id": "sizes", "label": "Sizes", "icon": "shape_circle", "cat": "Utilities"}
] as Array[Dictionary]) + ToolBox.catalog()
const GROUPABLE_TOOLS: Array[Dictionary] = [
	{"id": "pen", "label": "Pen", "icon": "pen"},
	{"id": "highlighter", "label": "Highlight", "icon": "highlighter"},
	{"id": "hull_highlighter", "label": "Area HL", "icon": "lasso_highlighter"},
	{"id": "eraser", "label": "Eraser", "icon": "eraser"},
	{"id": "lasso_eraser", "label": "Sel Erase", "icon": "lasso_eraser"},
	{"id": "select", "label": "Select", "icon": "lasso"},
	{"id": "rect_select", "label": "Rectangle", "icon": "select_square"},
	{"id": "vspace", "label": "Add Space", "icon": "vertical_space"},
	{"id": "screenshot", "label": "Snapshot", "icon": "screenshot"},
	{"id": "text", "label": "Text", "icon": "text"},
	{"id": "dashed", "label": "Dashed", "icon": "dashed"},
	{"id": "shape_line", "label": "Line", "icon": "shape_line"},
	{"id": "shape_arrow", "label": "Arrow", "icon": "shape_arrow"},
	{"id": "shape_rect", "label": "Rectangle", "icon": "shape_rect"},
	{"id": "shape_circle", "label": "Circle", "icon": "shape_circle"},
	{"id": "shape_triangle", "label": "Triangle", "icon": "shape_triangle"},
	{"id": "shape_curve", "label": "Curve", "icon": "shape_curve"},
	{"id": "shape_coords", "label": "Coords", "icon": "shape_coords"},
	{"id": "shape_grid", "label": "Grid", "icon": "layout_grid"}
]
var toolbar_group_buttons: Dictionary = {}
var _active_toolbar_group_id: String = ""
var _popup_group_id: String = ""
var _tb_editing_group_id: String = ""
var _tb_editing_slot_idx: int = -1
var _tb_edit_group_box: VBoxContainer
var _tb_edit_popup_box: VBoxContainer
var _tb_edit_main_box: VBoxContainer
var _tb_edit_tab_bar: HBoxContainer
var _tb_edit_active_tab: String = "main"
var _tb_edit_selection_scope: String = "all"
var _tb_edit_undo_btn: Button
var _tb_edit_redo_btn: Button
var _tb_edit_undo: Array[Dictionary] = []
var _tb_edit_redo: Array[Dictionary] = []
var _tb_panel_dragging := false
var _tb_panel_drag_off := Vector2.ZERO
var _toolbar_edit_mode := false
var _toolbar_edit_panel: PanelContainer
var _tb_edit_root_vbox: VBoxContainer
var _tb_edit_scroll: ScrollContainer
var _tb_edit_body: VBoxContainer
var _toolbar_edit_add_flow: VBoxContainer
var _toolbar_item_slots: Array[Dictionary] = []
var _tb_drag_slot_idx := -1
var _tb_drag_active := false
var _tb_drag_start := Vector2.ZERO
var _tb_drop_target_idx := -1
var _tb_drop_group_id: String = ""
var _tb_drag_remove_ready := false
var _tb_drag_ghost: PanelContainer
var _tb_drag_touch_idx := -1
var _tb_drop_indicator: ColorRect
var _tb_palette_drag_kind: String = ""
var _tb_palette_drag_id: String = ""
var _tb_palette_drag_label: String = ""
var _tb_palette_drag_active := false
var _tb_palette_drag_start := Vector2.ZERO
var _tb_palette_drag_touch_idx := -1
var _tb_palette_drop_idx := -1
var _tb_palette_drop_group_id: String = ""
var _tb_palette_suppress_click_msec := 0
var _syncing_preset_buttons := false

var tabbar_settings_popup: PanelContainer
var slider_tab_quick_scale: HSlider
var lbl_tab_quick_scale_val: Label
var chk_tab_compact: CheckButton
var chk_tab_hide_single: CheckButton
var chk_tab_show_close: CheckButton
var chk_tab_show_rename: CheckButton
var slider_tab_hold_delay: HSlider
var lbl_tab_hold_delay_val: Label
var btn_tab_quick_unsplit: Button
var chk_tab_themed: CheckButton
var _tabbar_hold_timer: Timer
var _tabbar_hold_active := false
var _tabbar_hold_pos := Vector2.ZERO
var _syncing_pdf_page_edit := false
var btn_settings: Button
var stamp_popup: PanelContainer
var stamp_image_dialog: FileDialog
var tool_preset_buttons: Dictionary = {}
var _active_tool_preset_id: String = ""
var _saved_main_tool_settings: Dictionary = {}
var _last_used_preset_by_kind: Dictionary = {}
const InkSample := preload("res://ink_sample.gd")
static var PresetsPanel: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://tool_presets_panel.gd")
var _rename_popover: PanelContainer
var _dirty_pen_edits: Dictionary = {}      # pen_key ("s:..." / "o:...") -> working settings dict
var _active_pen_key: String = ""
var _clean_pen_baseline: Dictionary = {}
var page_guide_buttons: Array[Button] = []
var slider_pdf_margin_right: HSlider
var lbl_pdf_margin_right_val: Label
var slider_pdf_margin_left: HSlider
var lbl_pdf_margin_left_val: Label
var slider_pdf_margin_bottom: HSlider
var lbl_pdf_margin_bottom_val: Label
var chk_export_pdf_annotated: CheckButton
var chk_export_pdf_light: CheckButton
var edit_export_pdf_range: LineEdit

# Floating, draggable, flippable toolbox
var floating_toolbox: PanelContainer
var _toolbox_root_box: BoxContainer
var btn_drag_grip: Button
var btn_flip_toolbox: Button
var btn_insert_plus: Button
var toolbox_vertical := false
var _toolbox_dock_edge: String = ""   # "", "top", "bottom", "left", "right"
var _toolbox_style_floating: StyleBoxFlat
var _toolbox_style_docked: StyleBoxFlat
var _single_tab_chip_style: StyleBoxFlat
var _hud_styles: Array[StyleBoxFlat] = []
var opt_ui_theme: OptionButton
var chk_ui_dark_mode: CheckButton
var _cached_theme_key: String = ""
var _cached_theme_def: Dictionary = {}
var opt_icon_set: OptionButton
var opt_ui_font: OptionButton
var chk_theme_decorations: CheckButton
var chk_theme_selection_handles: CheckButton
var _settings_accent_bar: TextureRect
var _settings_charm_box: HBoxContainer
var _theme_canvas_badge: PanelContainer
var _theme_canvas_badge_box: VBoxContainer
var _theme_canvas_badge_style: StyleBoxFlat
var slider_pan_decay: HSlider
var lbl_pan_decay_val: Label
var _font_cache: Dictionary = {}

# Those with "-" are headings in the list.
const UI_FONT_IDS := ["-Sans", "default", "inter", "jakarta", "outfit", "poppins", "sora", "grotesk", "bricolage", "chakra", "saira",
	"-Display and Dramatic", "cinzel", "orbitron", "michroma", "righteous", "bangers", "blackletter",
	"-Easy to Read", "readable", "lexend", "-Rounded", "rounded", "quicksand", "fredoka",
	"-Serif", "serif", "literata", "fraunces", "playfair",
	"-Monospace", "mono", "jetbrains", "geist_mono", "typewriter",
	"-Handwriting", "hand", "caveat", "comic", "mali", "delius",
	"-Pixel, Small to Large", "tiny5", "silkscreen", "galmuri7", "monocraft", "departure", "vt323", "jersey", "press_start", "galmuri11", "galmuri11b"]
const UI_FONT_NAMES := {
	"default": "System Sans",
	"inter": "Inter",
	"jakarta": "Plus Jakarta Sans",
	"outfit": "Outfit",
	"poppins": "Poppins",
	"sora": "Sora",
	"grotesk": "Space Grotesk",
	"bricolage": "Bricolage Grotesque",
	"chakra": "Chakra Petch",
	"cinzel": "Cinzel",
	"orbitron": "Orbitron",
	"michroma": "Michroma",
	"righteous": "Righteous",
	"bangers": "Bangers",
	"blackletter": "UnifrakturMaguntia",
	"readable": "Atkinson",
	"lexend": "Lexend",
	"rounded": "Nunito",
	"quicksand": "Quicksand",
	"fredoka": "Fredoka",
	"serif": "Lora",
	"literata": "Literata",
	"fraunces": "Fraunces",
	"playfair": "Playfair Display",
	"mono": "IBM Plex Mono",
	"jetbrains": "JetBrains Mono",
	"geist_mono": "Geist Mono",
	"typewriter": "Courier Prime",
	"hand": "Patrick Hand",
	"caveat": "Caveat",
	"comic": "Comic Neue",
	"mali": "Mali",
	"delius": "Delius",
	"tiny5": "Tiny5",
	"silkscreen": "Silkscreen",
	"galmuri7": "Galmuri 7",
	"monocraft": "Monocraft",
	"departure": "Departure Mono",
	"vt323": "VT323",
	"saira": "Saira",
	"jersey": "Jersey 10",
	"press_start": "Press Start 2P",
	"galmuri11": "Galmuri 11",
	"galmuri11b": "Galmuri 11 Bold"
}
const UI_FONT_PATHS := {
	"inter": "res://fonts/Inter.ttf",
	"jakarta": "res://fonts/PlusJakartaSans.ttf",
	"outfit": "res://fonts/Outfit.ttf",
	"poppins": "res://fonts/Poppins.ttf",
	"sora": "res://fonts/Sora.ttf",
	"grotesk": "res://fonts/SpaceGrotesk.ttf",
	"bricolage": "res://fonts/BricolageGrotesque.ttf",
	"chakra": "res://fonts/ChakraPetch.ttf",
	"cinzel": "res://fonts/Cinzel.ttf",
	"orbitron": "res://fonts/Orbitron.ttf",
	"michroma": "res://fonts/Michroma.ttf",
	"righteous": "res://fonts/Righteous.ttf",
	"bangers": "res://fonts/Bangers.ttf",
	"blackletter": "res://fonts/UnifrakturMaguntia.ttf",
	"readable": "res://fonts/AtkinsonHyperlegible.ttf",
	"lexend": "res://fonts/Lexend.ttf",
	"rounded": "res://fonts/Nunito.ttf",
	"quicksand": "res://fonts/Quicksand.ttf",
	"fredoka": "res://fonts/Fredoka.ttf",
	"serif": "res://fonts/Lora.ttf",
	"literata": "res://fonts/Literata.ttf",
	"fraunces": "res://fonts/Fraunces.ttf",
	"playfair": "res://fonts/PlayfairDisplay.ttf",
	"mono": "res://fonts/IBMPlexMono.ttf",
	"jetbrains": "res://fonts/JetBrainsMono.ttf",
	"geist_mono": "res://fonts/GeistMono.ttf",
	"typewriter": "res://fonts/CourierPrime.ttf",
	"hand": "res://fonts/PatrickHand.ttf",
	"caveat": "res://fonts/Caveat.ttf",
	"comic": "res://fonts/ComicNeue.ttf",
	"mali": "res://fonts/Mali.ttf",
	"delius": "res://fonts/Delius.ttf",
	"tiny5": "res://fonts/Tiny5.ttf",
	"silkscreen": "res://fonts/Silkscreen.ttf",
	"galmuri7": "res://fonts/Galmuri7.ttf",
	"monocraft": "res://fonts/Monocraft.ttf",
	"departure": "res://fonts/DepartureMono.otf",
	"vt323": "res://fonts/VT323.ttf",
	"saira": "res://fonts/Saira.ttf",
	"jersey": "res://fonts/Jersey10.ttf",
	"press_start": "res://fonts/PressStart2P.ttf",
	"galmuri11": "res://fonts/Galmuri11.ttf",
	"galmuri11b": "res://fonts/Galmuri11Bold.ttf"
}

const UiThemes := preload("res://ui_themes.gd")
const Stage := preload("res://theme_stage.gd")
const PageEffects := preload("res://page_effects.gd")
const Parts := preload("res://theme_parts.gd")
const BarShapes := preload("res://toolbar_shapes.gd")
const PenLooks := preload("res://pen_looks.gd")
const PenTrail := preload("res://pen_trail.gd")
const UiSounds := preload("res://ui_sounds.gd")
const UI_THEME_IDS := ["midnight", "eink", "nord", "aurora", "matcha", "brutalist",
	"ukiyoe", "hilma", "moebius", "poster", "blueprint",
	"office", "matrix", "future", "cassette", "cyberpunk", "outrun",
	"sprite", "pocket", "arcade", "blocks", "cafe", "deck", "terminal", "desktop", "retro_8bitdo", "pixel_cute"]
## How the settings sort them
const UI_THEME_GROUPS := [
	["", ["midnight", "eink", "nord", "aurora", "matcha", "brutalist"]],
	["Art and Print", ["ukiyoe", "hilma", "moebius", "poster", "blueprint"]],
	["Worlds and Machines", ["office", "matrix", "future", "cassette", "cyberpunk", "outrun"]],
	["Pixel", ["sprite", "pocket", "arcade", "blocks", "cafe", "deck", "terminal", "desktop", "retro_8bitdo", "pixel_cute"]]
]
## Themes and fonts that are no longer there, and what comes closest
const GONE_THEMES := {"clay": "aurora", "report": "eink", "board": "midnight", "hangar": "future", "paper": "ukiyoe", "edition": "eink", "comic": "poster", "story": "pixel_cute", "candy": "aurora", "cutting": "office",
	"grimoire": "hilma", "abyss": "nord", "nouveau": "hilma", "radar": "terminal", "aero": "aurora", "clockwork": "cassette", "cosmos": "midnight", "zine": "brutalist", "klimt": "hilma", "vangogh": "moebius", "mondrian": "poster",
	"kusama": "aurora", "hopper": "moebius"}
const GONE_FONTS := {"galmuri9": "galmuri11", "pixel": "departure", "jersey15": "jersey", "geist_pixel": "geist_mono"}
const UI_THEME_DEFS := {
	"midnight": {
		"name": "Midnight Slate",
		"is_light": false,
		"whimsy": "midnight",
		"default_icon_set": "lucide",
		"default_font": "default",
		"icon_hex": "",
		"hud_radius": 10,
		"btn_radius": 6,
		"tab_radius": 7,
		"border_w": 1,
		"shadow_size": 4,
		"shadow_offset": Vector2(0, 2),
		"shadow_color": Color(0.0, 0.0, 0.0, 0.28),
		"hud_bg": Color(0.12, 0.14, 0.18, 0.94),
		"docked_bg": Color(0.11, 0.13, 0.17, 0.98),
		"tab_bg": Color(0.10, 0.12, 0.15, 0.98),
		"tab_active_bg": Color(0.22, 0.28, 0.38, 0.98),
		"tab_inactive_bg": Color(0.14, 0.16, 0.21, 0.92),
		"btn_bg": Color(0.18, 0.21, 0.27, 0.92),
		"btn_hover": Color(0.24, 0.28, 0.36, 0.98),
		"accent": Color(0.42, 0.68, 1.0, 0.95),
		"border": Color(1.0, 1.0, 1.0, 0.14),
		"text": Color(0.95, 0.96, 0.98, 1.0),
		"browser_bg": Color(0.095, 0.105, 0.13, 1.0),
		"sidebar_bg": Color(0.125, 0.135, 0.165, 1.0),
		"panel_bg": Color(0.11, 0.12, 0.145, 1.0),
		"card_bg": Color(0.15, 0.165, 0.20, 0.95)
	},
	"brutalist": {
		"name": "Swiss Brutalist",
		"bar": "swiss",
		"choice": "rim",
		"tab_style": "folder",
		"is_light": true,
		"whimsy": "brutalist",
		"default_icon_set": "remix",
		"default_font": "grotesk",
		"icon_hex": "#111111",
		"hud_radius": 0,
		"btn_radius": 0,
		"tab_radius": 0,
		"border_w": 2,
		"shadow_size": 1,
		"shadow_offset": Vector2(3, 3),
		"shadow_color": Color(0.06, 0.06, 0.06, 0.88),
		"hud_bg": Color(0.96, 0.945, 0.91, 0.99),
		"docked_bg": Color(0.95, 0.935, 0.895, 1.0),
		"tab_bg": Color(0.91, 0.89, 0.845, 1.0),
		"tab_active_bg": Color(1.0, 0.99, 0.97, 1.0),
		"tab_inactive_bg": Color(0.87, 0.85, 0.80, 0.98),
		"btn_bg": Color(0.98, 0.97, 0.94, 1.0),
		"btn_hover": Color(0.98, 0.86, 0.84, 1.0),
		"accent": Color(0.90, 0.22, 0.27, 1.0),
		"border": Color(0.07, 0.07, 0.07, 1.0),
		"text": Color(0.06, 0.06, 0.06, 1.0),
		"browser_bg": Color(0.92, 0.90, 0.86, 1.0),
		"sidebar_bg": Color(0.96, 0.945, 0.91, 1.0),
		"panel_bg": Color(0.94, 0.925, 0.89, 1.0),
		"card_bg": Color(0.99, 0.98, 0.96, 1.0)
	},
	"retro_8bitdo": {
		"name": "8-Bit Console",
		"bar": "nes",
		"is_light": true,
		"whimsy": "retro_8bitdo",
		"default_icon_set": "pixel_color",
		"default_font": "jersey",
		"icon_hex": "#1d1d22",
		"hud_radius": 0,
		"btn_radius": 0,
		"tab_radius": 0,
		"border_w": 2,
		"shadow_size": 1,
		"shadow_offset": Vector2(3, 3),
		"shadow_color": Color(0.11, 0.11, 0.14, 0.85),
		"hud_bg": Color(0.89, 0.88, 0.855, 0.99),
		"docked_bg": Color(0.86, 0.85, 0.825, 1.0),
		"tab_bg": Color(0.81, 0.80, 0.775, 1.0),
		"tab_active_bg": Color(0.96, 0.955, 0.94, 1.0),
		"tab_inactive_bg": Color(0.80, 0.79, 0.765, 0.96),
		"btn_bg": Color(0.935, 0.928, 0.91, 1.0),
		"btn_hover": Color(0.96, 0.84, 0.84, 1.0),
		"accent": Color(0.85, 0.15, 0.15, 1.0),
		"border": Color(0.15, 0.15, 0.17, 1.0),
		"text": Color(0.10, 0.10, 0.12, 1.0),
		"browser_bg": Color(0.835, 0.825, 0.80, 1.0),
		"sidebar_bg": Color(0.885, 0.875, 0.85, 1.0),
		"panel_bg": Color(0.86, 0.85, 0.825, 1.0),
		"card_bg": Color(0.96, 0.955, 0.94, 0.99)
	},
	"pixel_cute": {
		"name": "Pixel Forest",
		"bar": "forest",
		"is_light": true,
		"whimsy": "pixel_forest",
		"default_icon_set": "pixel_color",
		"default_font": "galmuri11",
		"icon_hex": "#1d3826",
		"hud_radius": 0,
		"btn_radius": 0,
		"tab_radius": 0,
		"border_w": 2,
		"shadow_size": 1,
		"shadow_offset": Vector2(2, 2),
		"shadow_color": Color(0.24, 0.16, 0.10, 0.65),
		"hud_bg": Color(0.84, 0.905, 0.765, 0.98),
		"docked_bg": Color(0.79, 0.87, 0.71, 1.0),
		"tab_bg": Color(0.71, 0.815, 0.625, 1.0),
		"tab_active_bg": Color(0.975, 0.93, 0.81, 1.0),
		"tab_inactive_bg": Color(0.77, 0.855, 0.695, 0.96),
		"btn_bg": Color(0.875, 0.93, 0.81, 1.0),
		"btn_hover": Color(0.965, 0.885, 0.68, 1.0),
		"accent": Color(0.85, 0.57, 0.12, 1.0),
		"border": Color(0.36, 0.24, 0.16, 0.92),
		"text": Color(0.11, 0.22, 0.14, 1.0),
		"browser_bg": Color(0.745, 0.84, 0.665, 1.0),
		"sidebar_bg": Color(0.825, 0.895, 0.75, 1.0),
		"panel_bg": Color(0.79, 0.87, 0.715, 1.0),
		"card_bg": Color(0.975, 0.94, 0.855, 0.99)
	},
	"terminal": {
		"name": "Retro CRT",
		"bar": "scan",
		"surface": "scan",
		"btn_style": "outline",
		"is_light": false,
		"whimsy": "terminal",
		"default_icon_set": "pixel",
		"default_font": "departure",
		"icon_hex": "#4ade80",
		"hud_radius": 0,
		"btn_radius": 0,
		"tab_radius": 0,
		"border_w": 1,
		"shadow_size": 0,
		"shadow_offset": Vector2.ZERO,
		"shadow_color": Color(0.0, 0.0, 0.0, 0.0),
		"hud_bg": Color(0.03, 0.055, 0.04, 0.97),
		"docked_bg": Color(0.025, 0.045, 0.03, 0.99),
		"tab_bg": Color(0.02, 0.04, 0.025, 1.0),
		"tab_active_bg": Color(0.07, 0.16, 0.10, 1.0),
		"tab_inactive_bg": Color(0.03, 0.065, 0.045, 0.96),
		"btn_bg": Color(0.045, 0.095, 0.06, 0.96),
		"btn_hover": Color(0.09, 0.20, 0.12, 1.0),
		"accent": Color(0.29, 0.87, 0.50, 1.0),
		"border": Color(0.13, 0.77, 0.37, 0.72),
		"text": Color(0.45, 0.96, 0.62, 1.0),
		"browser_bg": Color(0.02, 0.04, 0.028, 1.0),
		"sidebar_bg": Color(0.035, 0.065, 0.045, 1.0),
		"panel_bg": Color(0.028, 0.052, 0.036, 1.0),
		"card_bg": Color(0.04, 0.08, 0.055, 0.98)
	},
	"cyberpunk": {
		"name": "Neon Cyber",
		"bar": "neon",
		"is_light": false,
		"whimsy": "cyberpunk",
		"default_icon_set": "pixel",
		"default_font": "mono",
		"icon_hex": "#22d3ee",
		"hud_radius": 2,
		"btn_radius": 2,
		"tab_radius": 2,
		"border_w": 2,
		"shadow_size": 6,
		"shadow_offset": Vector2(0, 2),
		"shadow_color": Color(0.93, 0.28, 0.60, 0.35),
		"hud_bg": Color(0.06, 0.04, 0.12, 0.96),
		"docked_bg": Color(0.05, 0.03, 0.10, 0.99),
		"tab_bg": Color(0.04, 0.025, 0.085, 1.0),
		"tab_active_bg": Color(0.22, 0.07, 0.22, 0.98),
		"tab_inactive_bg": Color(0.09, 0.055, 0.16, 0.94),
		"btn_bg": Color(0.12, 0.07, 0.21, 0.95),
		"btn_hover": Color(0.24, 0.10, 0.30, 1.0),
		"accent": Color(0.93, 0.28, 0.60, 1.0),
		"border": Color(0.93, 0.28, 0.60, 0.78),
		"text": Color(0.75, 0.96, 1.0, 1.0),
		"browser_bg": Color(0.045, 0.028, 0.09, 1.0),
		"sidebar_bg": Color(0.075, 0.048, 0.14, 1.0),
		"panel_bg": Color(0.06, 0.038, 0.115, 1.0),
		"card_bg": Color(0.095, 0.06, 0.175, 0.97)
	},
	"matcha": {
		"name": "Warm Matcha",
		"bar": "leaf",
		"is_light": true,
		"whimsy": "matcha",
		"default_icon_set": "phosphor",
		"default_font": "serif",
		"icon_hex": "#1e3a28",
		"hud_radius": 12,
		"btn_radius": 8,
		"tab_radius": 10,
		"border_w": 1,
		"shadow_size": 4,
		"shadow_offset": Vector2(0, 2),
		"shadow_color": Color(0.18, 0.28, 0.20, 0.12),
		"hud_bg": Color(0.965, 0.945, 0.895, 0.97),
		"docked_bg": Color(0.945, 0.925, 0.87, 0.99),
		"tab_bg": Color(0.90, 0.88, 0.82, 0.99),
		"tab_active_bg": Color(0.985, 0.975, 0.94, 1.0),
		"tab_inactive_bg": Color(0.86, 0.845, 0.785, 0.94),
		"btn_bg": Color(0.915, 0.90, 0.845, 0.96),
		"btn_hover": Color(0.84, 0.88, 0.82, 1.0),
		"accent": Color(0.30, 0.56, 0.37, 1.0),
		"border": Color(0.32, 0.48, 0.36, 0.38),
		"text": Color(0.12, 0.22, 0.15, 1.0),
		"browser_bg": Color(0.92, 0.90, 0.845, 1.0),
		"sidebar_bg": Color(0.96, 0.945, 0.90, 1.0),
		"panel_bg": Color(0.94, 0.92, 0.87, 1.0),
		"card_bg": Color(0.985, 0.975, 0.94, 0.98)
	},
	"nord": {
		"name": "Nord Frost",
		"bar": "frost",
		"is_light": false,
		"whimsy": "nord",
		"default_icon_set": "lucide",
		"default_font": "default",
		"icon_hex": "",
		"hud_radius": 8,
		"btn_radius": 5,
		"tab_radius": 6,
		"border_w": 1,
		"shadow_size": 4,
		"shadow_offset": Vector2(0, 2),
		"shadow_color": Color(0.05, 0.07, 0.10, 0.28),
		"hud_bg": Color(0.18, 0.205, 0.25, 0.95),
		"docked_bg": Color(0.165, 0.19, 0.235, 0.98),
		"tab_bg": Color(0.15, 0.17, 0.21, 0.98),
		"tab_active_bg": Color(0.24, 0.28, 0.35, 0.98),
		"tab_inactive_bg": Color(0.17, 0.195, 0.24, 0.92),
		"btn_bg": Color(0.22, 0.25, 0.31, 0.94),
		"btn_hover": Color(0.28, 0.32, 0.40, 1.0),
		"accent": Color(0.53, 0.75, 0.82, 1.0),
		"border": Color(0.53, 0.75, 0.82, 0.24),
		"text": Color(0.92, 0.94, 0.96, 1.0),
		"browser_bg": Color(0.145, 0.165, 0.205, 1.0),
		"sidebar_bg": Color(0.185, 0.21, 0.255, 1.0),
		"panel_bg": Color(0.165, 0.19, 0.23, 1.0),
		"card_bg": Color(0.20, 0.225, 0.275, 0.96)
	}
}

const UI_THEME_VARIANT_OVERRIDES := {
	"midnight": {
		"name": "Clean Light",
		"is_light": true,
		"whimsy": "light",
		"icon_hex": "#1e293b",
		"shadow_size": 6,
		"shadow_color": Color(0.10, 0.16, 0.28, 0.13),
		"hud_bg": Color(0.985, 0.99, 1.0, 0.98),
		"docked_bg": Color(0.965, 0.975, 0.99, 0.99),
		"tab_bg": Color(0.895, 0.92, 0.955, 0.99),
		"tab_active_bg": Color(1.0, 1.0, 1.0, 1.0),
		"tab_inactive_bg": Color(0.85, 0.885, 0.935, 0.92),
		"btn_bg": Color(0.92, 0.94, 0.97, 1.0),
		"btn_hover": Color(0.85, 0.895, 0.96, 1.0),
		"accent": Color(0.16, 0.46, 0.92, 0.95),
		"border": Color(0.12, 0.18, 0.30, 0.17),
		"text": Color(0.10, 0.14, 0.21, 1.0),
		"browser_bg": Color(0.915, 0.94, 0.97, 1.0),
		"sidebar_bg": Color(0.975, 0.985, 1.0, 1.0),
		"panel_bg": Color(0.95, 0.965, 0.985, 1.0),
		"card_bg": Color(1.0, 1.0, 1.0, 0.98)
	},
	"brutalist": {
		"is_light": false,
		"icon_hex": "#f2f0ea",
		"shadow_color": Color(0.0, 0.0, 0.0, 0.95),
		"hud_bg": Color(0.095, 0.095, 0.105, 0.99),
		"docked_bg": Color(0.08, 0.08, 0.09, 1.0),
		"tab_bg": Color(0.06, 0.06, 0.07, 1.0),
		"tab_active_bg": Color(0.18, 0.175, 0.185, 1.0),
		"tab_inactive_bg": Color(0.11, 0.11, 0.12, 0.98),
		"btn_bg": Color(0.14, 0.14, 0.155, 1.0),
		"btn_hover": Color(0.32, 0.12, 0.14, 1.0),
		"accent": Color(0.94, 0.26, 0.30, 1.0),
		"border": Color(0.92, 0.90, 0.86, 1.0),
		"text": Color(0.95, 0.94, 0.91, 1.0),
		"browser_bg": Color(0.07, 0.07, 0.08, 1.0),
		"sidebar_bg": Color(0.10, 0.10, 0.11, 1.0),
		"panel_bg": Color(0.085, 0.085, 0.095, 1.0),
		"card_bg": Color(0.13, 0.13, 0.145, 1.0)
	},
	"retro_8bitdo": {
		"is_light": false,
		"icon_hex": "#eeece8",
		"shadow_color": Color(0.0, 0.0, 0.0, 0.90),
		"hud_bg": Color(0.125, 0.125, 0.15, 0.99),
		"docked_bg": Color(0.105, 0.105, 0.128, 1.0),
		"tab_bg": Color(0.085, 0.085, 0.105, 1.0),
		"tab_active_bg": Color(0.21, 0.205, 0.24, 1.0),
		"tab_inactive_bg": Color(0.135, 0.135, 0.16, 0.96),
		"btn_bg": Color(0.175, 0.175, 0.205, 1.0),
		"btn_hover": Color(0.34, 0.14, 0.15, 1.0),
		"accent": Color(0.92, 0.22, 0.22, 1.0),
		"border": Color(0.72, 0.71, 0.74, 0.82),
		"text": Color(0.93, 0.925, 0.91, 1.0),
		"browser_bg": Color(0.09, 0.09, 0.11, 1.0),
		"sidebar_bg": Color(0.125, 0.125, 0.15, 1.0),
		"panel_bg": Color(0.11, 0.11, 0.132, 1.0),
		"card_bg": Color(0.16, 0.16, 0.19, 0.99)
	},
	"pixel_cute": {
		"is_light": false,
		"icon_hex": "#d8f0d0",
		"shadow_color": Color(0.03, 0.06, 0.04, 0.80),
		"hud_bg": Color(0.095, 0.155, 0.115, 0.98),
		"docked_bg": Color(0.08, 0.135, 0.10, 1.0),
		"tab_bg": Color(0.065, 0.11, 0.082, 1.0),
		"tab_active_bg": Color(0.18, 0.27, 0.195, 1.0),
		"tab_inactive_bg": Color(0.105, 0.17, 0.125, 0.96),
		"btn_bg": Color(0.135, 0.215, 0.155, 1.0),
		"btn_hover": Color(0.28, 0.24, 0.13, 1.0),
		"accent": Color(0.95, 0.68, 0.20, 1.0),
		"border": Color(0.58, 0.42, 0.28, 0.92),
		"text": Color(0.88, 0.95, 0.84, 1.0),
		"browser_bg": Color(0.07, 0.12, 0.088, 1.0),
		"sidebar_bg": Color(0.10, 0.165, 0.12, 1.0),
		"panel_bg": Color(0.085, 0.14, 0.105, 1.0),
		"card_bg": Color(0.13, 0.205, 0.15, 0.99)
	},
	"terminal": {
		"is_light": true,
		"icon_hex": "#0d4d24",
		"shadow_color": Color(0.0, 0.0, 0.0, 0.0),
		"hud_bg": Color(0.92, 0.965, 0.93, 0.98),
		"docked_bg": Color(0.895, 0.95, 0.908, 0.99),
		"tab_bg": Color(0.845, 0.92, 0.865, 1.0),
		"tab_active_bg": Color(0.97, 0.995, 0.975, 1.0),
		"tab_inactive_bg": Color(0.86, 0.93, 0.878, 0.96),
		"btn_bg": Color(0.88, 0.945, 0.895, 0.98),
		"btn_hover": Color(0.76, 0.895, 0.80, 1.0),
		"accent": Color(0.08, 0.56, 0.26, 1.0),
		"border": Color(0.10, 0.52, 0.24, 0.78),
		"text": Color(0.05, 0.30, 0.14, 1.0),
		"browser_bg": Color(0.87, 0.935, 0.888, 1.0),
		"sidebar_bg": Color(0.92, 0.965, 0.93, 1.0),
		"panel_bg": Color(0.895, 0.95, 0.908, 1.0),
		"card_bg": Color(0.96, 0.99, 0.968, 0.99)
	},
	"cyberpunk": {
		"is_light": true,
		"icon_hex": "#241448",
		"shadow_color": Color(0.84, 0.18, 0.52, 0.20),
		"hud_bg": Color(0.945, 0.92, 0.985, 0.97),
		"docked_bg": Color(0.925, 0.895, 0.975, 0.99),
		"tab_bg": Color(0.885, 0.85, 0.955, 1.0),
		"tab_active_bg": Color(0.99, 0.975, 1.0, 1.0),
		"tab_inactive_bg": Color(0.89, 0.855, 0.955, 0.95),
		"btn_bg": Color(0.915, 0.88, 0.97, 0.96),
		"btn_hover": Color(0.96, 0.81, 0.90, 1.0),
		"accent": Color(0.86, 0.14, 0.48, 1.0),
		"border": Color(0.84, 0.18, 0.52, 0.75),
		"text": Color(0.14, 0.08, 0.28, 1.0),
		"browser_bg": Color(0.90, 0.865, 0.965, 1.0),
		"sidebar_bg": Color(0.945, 0.92, 0.985, 1.0),
		"panel_bg": Color(0.925, 0.895, 0.975, 1.0),
		"card_bg": Color(0.985, 0.97, 1.0, 0.98)
	},
	"matcha": {
		"is_light": false,
		"icon_hex": "#e8e2d2",
		"shadow_color": Color(0.02, 0.05, 0.03, 0.35),
		"hud_bg": Color(0.105, 0.145, 0.115, 0.97),
		"docked_bg": Color(0.09, 0.128, 0.10, 0.99),
		"tab_bg": Color(0.075, 0.108, 0.085, 0.99),
		"tab_active_bg": Color(0.18, 0.25, 0.195, 1.0),
		"tab_inactive_bg": Color(0.11, 0.155, 0.122, 0.94),
		"btn_bg": Color(0.145, 0.20, 0.16, 0.96),
		"btn_hover": Color(0.20, 0.285, 0.22, 1.0),
		"accent": Color(0.44, 0.74, 0.52, 1.0),
		"border": Color(0.42, 0.60, 0.46, 0.45),
		"text": Color(0.93, 0.91, 0.85, 1.0),
		"browser_bg": Color(0.08, 0.115, 0.09, 1.0),
		"sidebar_bg": Color(0.11, 0.152, 0.12, 1.0),
		"panel_bg": Color(0.095, 0.132, 0.105, 1.0),
		"card_bg": Color(0.14, 0.19, 0.152, 0.98)
	},
	"nord": {
		"is_light": true,
		"icon_hex": "#2e3440",
		"shadow_color": Color(0.18, 0.205, 0.25, 0.14),
		"hud_bg": Color(0.925, 0.937, 0.957, 0.97),
		"docked_bg": Color(0.90, 0.915, 0.94, 0.99),
		"tab_bg": Color(0.847, 0.871, 0.914, 0.99),
		"tab_active_bg": Color(0.975, 0.982, 0.992, 1.0),
		"tab_inactive_bg": Color(0.86, 0.882, 0.922, 0.94),
		"btn_bg": Color(0.885, 0.905, 0.938, 0.96),
		"btn_hover": Color(0.81, 0.85, 0.91, 1.0),
		"accent": Color(0.369, 0.506, 0.675, 1.0),
		"border": Color(0.298, 0.337, 0.416, 0.28),
		"text": Color(0.18, 0.205, 0.25, 1.0),
		"browser_bg": Color(0.875, 0.895, 0.93, 1.0),
		"sidebar_bg": Color(0.935, 0.948, 0.968, 1.0),
		"panel_bg": Color(0.905, 0.92, 0.945, 1.0),
		"card_bg": Color(0.975, 0.982, 0.992, 0.98)
	}
}
var _toolbox_has_custom_pos := false
var _toolbox_dragging := false
var _toolbox_press_lp := Vector2.ZERO
var _toolbox_drag_offset := Vector2.ZERO
var _tab_panel_style: StyleBoxFlat

# Tool / Preset Popup
static var ToolPanel: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://tool_settings_panel.gd")
var tool_popup: PanelContainer
var _tool_settings_dirty := false
var _active_shape_slot: int = 0
var _popup_anchor_btn: Control = null
const SHAPE_MODE_ORDER := ["line", "arrow", "rect", "circle", "triangle", "curve", "coords", "grid"]
const SHAPE_MODE_ICONS := {"line": "shape_line", "arrow": "shape_arrow", "rect": "shape_rect", "circle": "shape_circle", "triangle": "shape_triangle", "curve": "shape_curve", "coords": "shape_coords", "grid": "layout_grid"}
const SHAPE_MODE_NAMES := {"line": "Line", "arrow": "Arrow", "rect": "Rectangle", "circle": "Circle", "triangle": "Triangle", "curve": "Curve / Spline", "coords": "Coordinate System", "grid": "Square Grid"}
var _popup_mode: String = ""   # "", "tool", "preset"
var _popup_tool: InkCanvas.Tool = InkCanvas.Tool.PEN
var _popup_preset_idx: int = -1

# Insert Popup
var insert_popup: PanelContainer

# Color Preset Popup
var color_popup: PanelContainer
var lbl_color_popup_title: Label
var color_picker: ColorPicker
var _color_popup_quick_buttons: Array[Button] = []
var _color_adv_toggle: Button
var _color_adv_box: VBoxContainer
var _slider_col_r: HSlider
var _lbl_col_r: Label
var _slider_col_g: HSlider
var _lbl_col_g: Label
var _slider_col_b: HSlider
var _lbl_col_b: Label
var _edit_col_hex: LineEdit
var _syncing_color_popup := false
var _color_popup_anchor: Control = null
var btn_color_confirm: Button
var btn_color_remove: Button
var _color_popup_mode: String = ""   # "", "add", "edit"
var _color_popup_idx: int = -1
var btn_add_color: Button

# Settings Popup & Dropdowns
var settings_popup: PanelContainer
var _settings_scroll: ScrollContainer
var _settings_root_vbox: VBoxContainer
var _dropdown_sections: Array[Dictionary] = []

# Paper & Grid controls
var chk_dark_mode: CheckButton
var slider_dark_pdf_contrast: HSlider
var lbl_dark_pdf_contrast_val: Label
var grid_type_buttons: Array[Button] = []
var picker_paper_color: ColorPickerButton
var picker_grid_color: ColorPickerButton
var slider_grid_opacity: HSlider
var lbl_grid_opacity_val: Label
var slider_grid_density: HSlider
var lbl_grid_density_val: Label
var slider_grid_thickness: HSlider
var lbl_grid_thickness_val: Label

# Drawing & Pen controls

# Eraser & Selection controls
var chk_auto_select: CheckButton
var chk_selection_fill: CheckButton
var sel_size_mode_buttons: Array[Button] = []
var sel_opacity_mode_buttons: Array[Button] = []
var slider_rotate_zone: HSlider
var lbl_rotate_zone_val: Label
var slider_min_sel_box: HSlider
var lbl_min_sel_box_val: Label

# PDF & Import controls
var chk_pdf_dual: CheckButton
var chk_pdf_cover: CheckButton
var chk_pdf_locked: CheckButton
var chk_images_locked: CheckButton
var slider_pdf_width: HSlider
var lbl_pdf_width_val: Label
var slider_pdf_row_gap: HSlider
var lbl_pdf_row_gap_val: Label
var slider_pdf_col_gap: HSlider
var lbl_pdf_col_gap_val: Label

# Display & Navigation controls
var chk_hide_cursor: CheckButton
var chk_show_pen_tip: CheckButton
var chk_pan_inertia: CheckButton
var chk_vert_scroll_lock: CheckButton
var slider_vert_scroll_angle: HSlider
var lbl_vert_scroll_angle_val: Label
var ss_buttons: Array[Button] = []
var live_aa_buttons: Array[Button] = []
var msaa_buttons: Array[Button] = []
var perf_preset_buttons: Array[Button] = []
var lbl_perf_preset_desc: Label
var lbl_perf_live_status: Label
var slider_render_scale: HSlider
var lbl_render_scale_val: Label
var stroke_detail_buttons: Array[Button] = []
var pdf_quality_buttons: Array[Button] = []
var pdf_max_tex_buttons: Array[Button] = []
var fps_limit_buttons: Array[Button] = []
var slider_pdf_res: HSlider
var lbl_pdf_res_val: Label
var slider_pdf_max_zoom: HSlider
var lbl_pdf_max_zoom_val: Label
var chk_pdf_deep_tiles: CheckButton
var slider_pdf_preload: HSlider
var lbl_pdf_preload_val: Label
var slider_pdf_cache_mb: HSlider
var lbl_pdf_cache_mb_val: Label
var slider_pdf_threads: HSlider
var lbl_pdf_threads_val: Label
var slider_pdf_debounce: HSlider
var lbl_pdf_debounce_val: Label
var chk_fast_nav_low_res: CheckButton
var chk_autosave: CheckButton
var chk_smooth_ui_corners: CheckButton
var chk_vsync: CheckButton
var chk_battery_saver_idle: CheckButton
var slider_idle_fps: HSlider
var lbl_idle_fps_val: Label
var chk_raw_stylus_input: CheckButton
var chk_unload_inactive_pdfs: CheckButton
var _power_timer: Timer
var _last_activity_msec: int = 0
var _is_power_idle := false
var _is_app_unfocused := false
var _is_app_paused := false
var _power_needs_restore := false
const PDF_MAX_TEX_STEPS := [2048, 3072, 4096, 6144]
const FPS_LIMIT_STEPS := [30, 60, 90, 120, 0]
var slider_zoom_step: HSlider
var lbl_zoom_step_val: Label
var slider_palm_ms: HSlider
var lbl_palm_ms_val: Label
var slider_hold_menu_delay: HSlider
var lbl_hold_menu_delay_val: Label
var chk_finger_draw: CheckButton
var slider_ui_scale: HSlider
var lbl_ui_scale_val: Label
var _ui_scale_dragging := false
var _ui_scale_apply_msec: int = -1000
var slider_toolbar_scale: HSlider
var lbl_toolbar_scale_val: Label
var _toolbar_scale_dragging := false

# Nextcloud / WebDAV Sync
var webdav_sync = null
var _sync_debounce_timer: Timer = null
var _sync_periodic_timer: Timer = null
var _sync_startup_timer: Timer = null
var _sync_suppress_local_event: bool = false
var _sync_status_msg: String = "Not configured"
var chk_sync_enabled: CheckButton
var edit_sync_url: LineEdit
var edit_sync_folder: LineEdit
var opt_sync_local_folder: OptionButton
var btn_sync_new_folder: Button
var edit_sync_user: LineEdit
var edit_sync_password: LineEdit
var btn_sync_pw_toggle: Button
var opt_sync_interval: OptionButton
var btn_sync_test: Button
var btn_sync_now: Button
var lbl_sync_status: Label
var backup_zip_dialog: FileDialog
var btn_backup_all_settings: Button
var lbl_backup_status: Label
const SYNC_INTERVAL_SECS := [0, 60, 120, 300, 900]
const SYNC_INTERVAL_LABELS := ["Manual Only", "Every 1 min", "Every 2 min", "Every 5 min", "Every 15 min"]

# Export PDF Popup & Dialog
var export_pdf_popup: PanelContainer
var export_mode_buttons: Array[Button] = []
const EXPORT_PDF_MODES := ["auto", "fit", "a4", "pdf_pages_expanded"]
const EXPORT_PDF_MODE_DESCS := {
	"auto": "PDFs page by page, everything else on one page",
	"fit": "Everything on one page",
	"a4": "Split into A4 pages",
	"pdf_pages_expanded": "PDF pages, widened to fit your notes beside them"
}
var _export_pdf_mode: String = "auto"
var chk_export_pdf_bg: CheckButton
var chk_export_pdf_border: CheckButton
var chk_export_pdf_const_w: CheckButton
var export_pdf_pad_row: HBoxContainer
var slider_export_pdf_side_pad: HSlider
var lbl_export_pdf_side_pad_val: Label
var lbl_export_pdf_mode_desc: Label
var lbl_export_pdf_status: Label
var export_pdf_dialog: FileDialog

# Workspace controls
var btn_unsplit: Button
var opt_toolbar_lines: OptionButton
var chk_toolbar_docking: CheckButton
var lbl_anim_speed: Label
var chk_toolbar_edge_floating: CheckButton
var chk_toolbar_auto_fit_dims: CheckButton
var _last_toolbox_single_line := false
var _btn_fullscreen: Button

# Tab drag-to-split, hold-to-drag, drag-scroll & reorder state
var _tab_drag_idx := -1
var _tab_drag_start := Vector2.ZERO
var _prev_tool: InkCanvas.Tool = InkCanvas.Tool.PEN
var _prev_non_eraser_tool: InkCanvas.Tool = InkCanvas.Tool.PEN
var _last_tracked_tool: InkCanvas.Tool = InkCanvas.Tool.PEN
var _tab_dragging := false
var _tab_drop_zone := ""   # "", "left", "right", "center"
var _tab_hold_timer: Timer
var _tab_bar_scrolling := false
var _tab_bar_scroll_start_x := 0.0
var _tab_bar_scroll_start_val := 0
var _tab_reorder_target_idx := -1
var _tab_drop_indicator: ColorRect

var _split_dragging := false
var _split_collapse_side := ""   # "", "left", "right"
var _saved_split_offset: int = 0
var _split_part := 0.0                   # how much the first side gets; 0: only the offset is known
var _split_grip: Button                  # on the divider: drag it, or tap it for a menu
var _grip_from := Vector2.INF
var _grip_offset := 0
var _grip_dragged := false
var _scroll_pair: Array = []             # scrolling together: [note, its place, its zoom]

# Tool, Palette & Preset References for Active Sync
var btn_pen: Button
var btn_line: Button
var shape_slot_buttons: Array[Button] = []
var btn_dashed: Button
var btn_text: Button
var btn_eraser: Button
var btn_lasso_eraser: Button
var btn_select: Button
var btn_rect_select: Button
var btn_vspace: Button
var _select_main_submode: String = "lasso"
var btn_screenshot: Button
var btn_highlighter: Button
var btn_hull_highlighter: Button

const PRESET_COLOR_PALETTES: Array[Dictionary] = [
	# Dedicated theme palettes (one for every UI theme)
	{"id": "theme_midnight", "name": "Midnight Slate", "colors": ["111827", "3b82f6", "0ea5e9", "8b5cf6", "f59e0b"]},
	{"id": "theme_light", "name": "Clean Light", "colors": ["0f172a", "2563eb", "ef4444", "10b981"]},
	{"id": "theme_brutalist", "name": "Swiss Brutalist", "colors": ["09090b", "e63946", "1d4ed8"]},
	{"id": "theme_cassette", "name": "Cassette Futurism", "colors": ["1c1917", "ea580c", "f59e0b", "0d9488", "dc2626", "57534e"]},
	{"id": "theme_8bitdo", "name": "8BitDo NES", "colors": ["18181b", "d92626", "52525b", "2563eb", "eab308"]},
	{"id": "theme_pixel_forest", "name": "Pixel Forest", "colors": ["1e291e", "2f6f3e", "d9911f", "9a4e2a", "4d9078", "c85a53"]},
	{"id": "theme_terminal", "name": "Retro CRT", "colors": ["0a1f12", "16a34a", "059669", "ca8a04"]},
	{"id": "theme_cyberpunk", "name": "Neon Cyber", "colors": ["121024", "ec4899", "06b6d4", "a855f7", "facc15", "22c55e"]},
	{"id": "theme_matcha", "name": "Warm Matcha", "colors": ["2c2620", "4d8f5e", "b06f44", "d49a3a", "8c4a4a"]},
	{"id": "nordic_frost", "name": "Nord Frost", "colors": ["2e3440", "5e81ac", "88c0d0", "a3be8c", "ebcb8b", "bf616a"]},
	# Stylish & study palettes (varied counts: 3 to 9 colors)
	{"id": "minimal_trio", "name": "Minimal Trio", "colors": ["111827", "dc2626", "2563eb"]},
	{"id": "bauhaus", "name": "Bauhaus Primary", "colors": ["111827", "dc2626", "eab308", "1d4ed8"]},
	{"id": "blueprint", "name": "Blueprint", "mode": "notes", "colors": ["0f172a", "0284c7", "e11d48", "f97316"]},
	{"id": "espresso_gold", "name": "Espresso & Gold", "colors": ["1c1410", "7c2d12", "ca8a04", "475569"]},
	{"id": "classic", "name": "Classic", "colors": ["111827", "1e40af", "dc2626", "15803d", "d97706"]},
	{"id": "kyoto_sakura", "name": "Kyoto Sakura", "colors": ["27232c", "e11d74", "fb7185", "4f46e5", "0f766e"]},
	{"id": "botanical", "name": "Botanical", "colors": ["292524", "166534", "c2410c", "a16207", "4d7c0f"]},
	{"id": "sunset_vapor", "name": "Sunset Vapor", "colors": ["1e1b4b", "f43f5e", "fb923c", "facc15", "a855f7", "06b6d4"]},
	{"id": "circuit_signals", "name": "Circuit & Signals", "mode": "notes", "colors": ["111827", "dc2626", "2563eb", "16a34a", "d97706", "7c3aed"]},
	{"id": "pastel_study", "name": "Pastel Study", "mode": "notes", "colors": ["334155", "818cf8", "f472b6", "34d399", "fbbf24", "c084fc"]},
	{"id": "tokyo_neon", "name": "Tokyo Night", "colors": ["1a1b26", "7aa2f7", "f7768e", "73daca", "e0af68", "bb9af7"]},
	{"id": "solarized", "name": "Solarized", "colors": ["073642", "268bd2", "2aa198", "859900", "b58900", "cb4b16", "d33682"]},
	{"id": "catppuccin", "name": "Catppuccin Mocha", "colors": ["1e1e2e", "89b4fa", "f38ba8", "a6e3a1", "f9e2af", "fab387", "cba6f7"]},
	{"id": "full_spectrum", "name": "Full Spectrum", "colors": ["111827", "dc2626", "f97316", "eab308", "16a34a", "06b6d4", "2563eb", "9333ea"]},
	{"id": "artist_gouache", "name": "Artist Gouache", "mode": "art", "colors": ["1c1917", "b91c1c", "ea580c", "ca8a04", "15803d", "0f766e", "1d4ed8", "6d28d9", "be185d"]},
	{"id": "watercolor_wash", "name": "Watercolor Wash", "mode": "art", "colors": ["1e293b", "1d4ed8", "0e7490", "15803d", "ca8a04", "c2410c", "be185d", "7e22ce"]},
	{"id": "oil_classics", "name": "Oil Classics", "mode": "art", "colors": ["1c1917", "7f1d1d", "9a3412", "a16207", "365314", "1e3a5f", "57534e", "e7e5e4"]},
	{"id": "portrait_skin", "name": "Portrait & Skin", "mode": "art", "colors": ["2c1a12", "5c3828", "8d553e", "b97a57", "d9a07c", "efc7ad", "c26a6a", "7a8b99"]},
	{"id": "charcoal_graphite", "name": "Charcoal & Graphite", "mode": "art", "colors": ["09090b", "27272a", "52525b", "71717a", "a1a1aa", "d4d4d8", "f4f4f5"]},
	{"id": "pastel_chalk", "name": "Pastel Chalk", "mode": "art", "colors": ["475569", "f9a8d4", "fdba74", "fde047", "86efac", "93c5fd", "c4b5fd", "f5f5f4"]},
	# More art palettes
	{"id": "zorn_limited", "name": "Zorn Limited", "mode": "art", "colors": ["1c1917", "574d44", "9b2c2c", "c9933b", "d6c7b2", "f5f0e6"]},
	{"id": "impressionist", "name": "Impressionist", "mode": "art", "colors": ["24305e", "3e6ea1", "7cb0a6", "e9d985", "e28d62", "b85c6b", "f4efe6"]},
	{"id": "sumi_ink_wash", "name": "Sumi Ink & Vermilion", "mode": "art", "colors": ["111111", "3d3d3d", "757575", "a8a29e", "d6d3d1", "c8372d"]},
	{"id": "botanical_watercolor", "name": "Botanical Illustration", "mode": "art", "colors": ["2d342b", "4e6e48", "8ba870", "d9c589", "d47a6a", "9e4756", "7e8c9a"]},
	{"id": "terracotta_earth", "name": "Earth & Ochre", "mode": "art", "colors": ["2b1d17", "6b3e26", "b85a3a", "d48c46", "e0be8a", "8f9779", "5b6b73"]},
	{"id": "comic_cel", "name": "Comic & Cel Shade", "mode": "art", "colors": ["111827", "e11d48", "2563eb", "facc15", "22c55e", "f97316", "7c3aed", "e2e8f0"]},
	{"id": "manga_screen", "name": "Manga & Ink", "mode": "art", "colors": ["09090b", "262626", "525252", "8a8a8a", "c4c4c4", "ef4444"]},
	{"id": "golden_hour", "name": "Golden Hour", "mode": "art", "colors": ["2c1e31", "6e3547", "c45b4a", "eb9448", "f6cf78", "8499b1"]},
	{"id": "nordic_landscape", "name": "Nordic Landscape", "mode": "art", "colors": ["1f2933", "3d5a6c", "6c8c9c", "a3b5bd", "8c9a7e", "c2a878", "dce3e6"]},
	{"id": "vintage_poster", "name": "Vintage Poster", "mode": "art", "colors": ["232023", "c84630", "e09f3e", "335c67", "5b8c85", "e6d5b8"]},
	{"id": "cyber_synth", "name": "Synthwave Glow", "mode": "art", "colors": ["160d2b", "3a1c71", "d76d77", "ff4e9b", "ffaf7b", "00f0ff", "8b5cf6"]},
	{"id": "deep_ocean", "name": "Deep Ocean", "mode": "art", "colors": ["0b1d2a", "134059", "1e6f8c", "38a3a5", "80ed99", "a8dadc", "f1faee"]},
	# Everyday & useful palettes
	{"id": "office_ink", "name": "Office Ink", "colors": ["111827", "1e3a8a", "991b1b", "166534", "52525b"]},
	{"id": "academic_notes", "name": "Academic Notes", "mode": "notes", "colors": ["1e293b", "1d4ed8", "b91c1c", "047857", "b45309", "6d28d9"]},
	{"id": "colorblind_safe", "name": "Okabe-Ito (Accessible)", "colors": ["000000", "e69f00", "56b4e9", "009e73", "f0e442", "0072b2", "d55e00", "cc79a7"]},
	{"id": "warm_neutrals", "name": "Warm Neutrals", "colors": ["292524", "57534e", "78716c", "a8a29e", "d6d3d1", "9a3412", "b45309"]},
	{"id": "cool_neutrals", "name": "Cool Neutrals", "colors": ["0f172a", "334155", "64748b", "94a3b8", "cbd5e1", "1e40af", "0f766e"]},
	{"id": "high_contrast", "name": "High Contrast", "colors": ["000000", "0055ff", "dd0000", "008822", "bb6600", "7700cc"]},
	{"id": "forest_journal", "name": "Forest Journal", "colors": ["222b23", "35523b", "6b8068", "9e6b43", "c29452", "5a6e7c"]},
	{"id": "pastel_highlight", "name": "Soft Markers", "mode": "notes", "colors": ["334155", "fde047", "86efac", "93c5fd", "f9a8d4", "fdba74", "c4b5fd"]}
]

var palette_colors: Array[Color] = [
	Color.BLACK, Color("1f4fd8"), Color("d12f2f"), Color("1c8a3a"), Color("e6a700")
]
var color_palette_popup: PalettesPanel
const LayoutsPanel := preload("res://layouts_panel.gd")
const PalettesPanel := preload("res://palettes_panel.gd")
var layouts_popup: LayoutsPanel
var _color_bar_hold_timer: Timer
var _color_bar_hold_active: bool = false
var _color_bar_hold_pos: Vector2 = Vector2.ZERO
var _color_bar_hold_anchor: Control = null
var _color_bar_hold_touch_idx: int = -1
var _color_bar_suppress_click_until_msec: int = 0
var _tb_edit_fit_pending: bool = false
var color_buttons: Array[Button] = []
var size_preset_buttons: Array[Button] = []
var size_preset_previews: Array[Control] = []
var _preset_pill_style: StyleBoxFlat
var _preset_pill_styles_by_rad: Dictionary = {}

var _syncing_toolbar := false

var pen_presets: Array[float] = [1.5, 3.0, 6.0, 12.0]
var text_presets: Array[float] = [14.0, 20.0, 32.0, 48.0]
var highlighter_presets: Array[float] = [10.0, 16.0, 24.0, 36.0]
var eraser_presets: Array[float] = [8.0, 16.0, 30.0, 50.0]
var _active_preset_indices: Dictionary = {"pen": 0, "highlighter": 1, "eraser": 1, "text": 1}

var workspace_settings: Dictionary = {}
const WORKSPACE_SAVE_PATH := "user://workspace.json"


static func detect_hardware_tier() -> int:
	# 0 = Ultra-Low (ancient Android phones / GLES3 fallback / low RAM)
	# 1 = Low-End (budget mobile GPUs / <=6 cores)
	# 2 = Balanced
	# 3 = High (desktop / iOS / flagship)
	var ram_gb := float(OS.get_memory_info().get("physical", -1)) / 1073741824.0
	if OS.get_name() in ["Windows", "Linux", "macOS"] or OS.get_name().ends_with("BSD"):
		# Old laptops, mini PCs and machines drawing without a graphics chip.
		var desk_gpu := RenderingServer.get_video_adapter_name().to_lower()
		for pat in ["llvmpipe", "softpipe", "swiftshader", "microsoft basic render", "svga3d", "videocore", "v3d"]:
			if desk_gpu.contains(pat):
				return 0
		if OS.get_processor_count() <= 2 or (ram_gb > 0.0 and ram_gb < 3.5):
			return 1
		return 3
	if OS.get_name() == "Web":
		return 1 if OS.get_processor_count() <= 4 else 3
	if OS.get_name() != "Android":
		return 3
	if ram_gb > 0.0 and ram_gb < 2.3:
		return 0
	if RenderingServer.get_rendering_device() == null:
		return 0
	if Engine.has_singleton("AndroidRuntime"):
		var android_rt = Engine.get_singleton("AndroidRuntime")
		if android_rt != null and android_rt.has_method("getActivity"):
			var act = android_rt.call("getActivity")
			if act != null and act.has_method("getSystemService"):
				var am = act.call("getSystemService", "activity")
				if am != null and am.has_method("isLowRamDevice") and bool(am.call("isLowRamDevice")):
					return 0
	var gpu := RenderingServer.get_video_adapter_name().to_lower()
	var cores := OS.get_processor_count()
	for pat in ["adreno (tm) 3", "adreno (tm) 4", "adreno (tm) 50", "mali-4", "mali-t6", "mali-t7", "mali-t8", "powervr ge8", "powervr sgx", "vivante", "swiftshader"]:
		if gpu.contains(pat):
			return 0
	if cores <= 4:
		return 0
	for pat in ["adreno (tm) 5", "adreno (tm) 61", "mali-g5", "mali-g6", "powervr gm9"]:
		if gpu.contains(pat):
			return 1
	if cores <= 6:
		return 1
	return 2


func _get_default_settings() -> Dictionary:
	var hw_tier := detect_hardware_tier()
	var is_ultra_low := (hw_tier == 0)
	var is_low_end := (hw_tier == 1)
	var def := {
		"grid_type": int(InkCanvas.GridType.NONE),
		"grid_spacing": 32.0,
		"grid_color": Color(0.62, 0.62, 0.66, 0.45).to_html(true),
		"grid_line_scale": 1.0,
		"paper_color": Color(0.98, 0.97, 0.94).to_html(false),
		"dark_mode": false,
		"dark_pictures": 1,
		"old_pictures": false,
		"pdf_old": false,
		"pdf_areas": 0.6,
		"pdf_shine": 0.84,
		"dark_pdf_contrast": 1.55,
		"pdf_paper": 0.085,
		"pdf_tint": "gray",
		"pdf_text": 0.91,
		"pdf_clean": true,
		"pdf_colors": 1.0,
		"pdf_photos": true,
		"pdf_photo_light": 0.9,
		"pdf_ink": 0.15,
		"use_pressure": true,
		"min_pressure_scale": 0.3,
		"pressure_curve_mode": int(PenDynamics.PressureCurve.BALANCED),
		"width_dynamics_mode": int(PenDynamics.Mode.PRESSURE_LINEAR),
		"width_dynamics_strength": 1.0,
		"nib_angle_deg": 45.0,
		"stroke_taper_mode": int(PenDynamics.TaperMode.NONE),
		"stroke_taper_strength": 0.5,
		"smoothing_algorithm": int(StrokeSmoother.Algorithm.ONE_EURO),
		"smoothing": 0.2,
		"stroke_end_catchup": true,
		"end_catchup_strength": 1.0,
		"line_cleanup": 0.5,
		"tuning": {},
		"aids": {},
		"graph": {},
		"calc_degrees": false,
		"focus_min": 25,
		"break_min": 5,
		"keys": {},
		"simple_settings": false,
		"app_mode": "notes",
		"mode_switch_toolbar": true,
		"mode_bars": {},
		"tooltips": true,
		"width_response": 0.5,
		"stroke_taper_length": 1.0,
		"ink_effect": 0,
		"ink_strength": 1.0,
		"ink_length": 300.0,
		"ink_color2": "light",
		"pen_look": {},
		"hl_look": {},
		"simple_tools": false,
		"brush_shape": "",
		"recent_colors": [],
		"recent_pens": [],
		"loved_pens": [],
		"width_mix": {"pressure": 0.7},
		"pressure_points": [0.0, 0.25, 0.5, 0.75, 1.0],
		"grid_shape_rows": 4,
		"grid_shape_cols": 4,
		"page_guide_mode": 0,
		"pdf_margin_left": 0.0,
		"pdf_margin_right": 0.0,
		"pdf_margin_bottom": 0.0,
		"tool_presets": [],
		"hold_shape_enabled": true,
		"hold_shape_delay": 0.45,
		"dash_length_scale": 1.0,
		"dash_gap_scale": 1.0,
		"highlighter_opacity": 0.48,
		"hull_highlighter_opacity": 0.48,
		"highlighter_straight_line": false,
		"hull_highlighter_rect_mode": false,
		"hull_highlighter_radius": 8.0,
		"rect_highlight_corner_radius": 0.0,
		"shape_corner_radius": 0.0,
		"pen_fill_enabled": false,
		"shape_fill_enabled": false,
		"fill_opacity": 0.35,
		"arrow_head_scale": 1.0,
		"arrow_head_style": 0,
		"coord_axes_mode": 0,
		"coord_arrows": 1,
		"coord_ticks": true,
		"coord_grid": false,
		"coord_tick_step": 32.0,
		"shape_slot_modes": ["line"],
		"eraser_partial": true,
		"lasso_eraser_partial": false,
		"lasso_eraser_rect_mode": false,
		"eraser_radius_px": 14.0,
		"eraser_affects_highlighters": true,
		"select_strokes": true,
		"select_highlights": true,
		"select_images": true,
		"select_pdfs": true,
		"selection_rect_mode": false,
		"separate_rect_select_btn": false,
		"separate_vspace_btn": false,
		"pen_inverted_uses_whole_stroke": true,
		"auto_select_inserted": true,
		"formula_mode": "ask",
		"selection_fill_enabled": false,
		"selection_size_slider_mode": int(InkCanvas.SliderPlacement.BOTH),
		"selection_opacity_slider_mode": int(InkCanvas.SliderPlacement.BOTH),
		"rotate_zone_px": 28.0,
		"min_selection_box_px": 60.0,
		"pdf_dual_page": false,
		"pdf_cover_alone": false,
		"pdf_page_width": 850.0,
		"pdf_page_gap": 40.0,
		"pdf_column_gap": 28.0,
		"hide_os_cursor": true,
		"show_pen_tip": true,
		"cursor_style": 0,
		"supersample": 2,
		"canvas_render_scale": 1.0,
		"msaa_level": int(Viewport.MSAA_4X),
		"live_stroke_aa": 1 if (OS.get_name() in ["Android", "iOS"]) else 2,
		"stroke_detail": 2,
		"pdf_quality": 2,
		"pdf_scale_mult": 1.0,
		"pdf_max_zoom_scale": 6.0 if OS.get_name() == "Android" else 12.0,
		"pdf_max_tex_side": 3072 if (OS.get_name() in ["Android", "iOS"]) else 4096,
		"pdf_deep_tiles_enabled": true,
		"pdf_preload_pages": 1 if (OS.get_name() in ["Android", "iOS"]) else 2,
		"pdf_cache_mb": 128 if (OS.get_name() in ["Android", "iOS"]) else 192,
		"pdf_worker_threads": 2 if (OS.get_name() in ["Android", "iOS"]) else 3,
		"pdf_zoom_debounce_ms": 60,
		"pdf_sharp_v": 1,
		"fast_nav_low_res": false,
		"max_fps_cap": 0,
		"vsync_enabled": true,
		"autosave_enabled": true,
		"fine_pick": true,
		"wet_time": 1,
		"watch_dry": true,
		"move_mode": 1,
		"fast_lift": 1,
		"paint_detail": 1,
		"animations": true,
		"haptics": true,
		"writing_hand": "right",
		"startup": "last",
		"keep_screen_on": true,
		"ui_dark_auto": false,
		"dark_paper_follows": false,
		"animation_speed": 1.0,
		"pencil_tap_action": "system",
		"pencil_squeeze_action": "quick_menu",
		"quick_menu": {},
		"battery_saver_idle": true,
		"idle_fps_limit": 20,
		"raw_stylus_input": true,
		"unload_inactive_tab_pdfs": true,
		"low_end_shaders": false,
		"low_ram_mode": false,
		"smooth_ui_corners": true,
		"thin_outlines": true,
		"ui_theme": "midnight",
		"ui_dark_mode": true,
		"theme_parts": {},
		"theme_parts_v": 2,
		"clean_mode": false,
		"theme_alive": true,
		"theme_palette": true,
		"theme_seen": true,
		"theme_palettes": {},
		"pen_look_size": 1.0,
		"pen_look_writing": 1.0,
		"pointer_size": 1.0,
		"trail_much": 0.7,
		"sounds": false,
		"sound_volume": 0.4,
		"sound_pen": false,
		"theme_frame": 1.0,
		"page_effect": "theme",
		"page_effect_much": 1.0,
		"icon_set": "lucide",
		"ui_font": "default",
		"theme_decorations": true,
		"theme_picture": true,
		"theme_accents": {},
		"own_theme": "",                     # the user's own theme in use
		"own_accent": "",
		"own_before": {},                    # the look before it
		"theme_selection_handles": true,
		"ui_scale": 1.0,
		"toolbar_scale": 1.15 if (OS.get_name() in ["Android", "iOS"]) else 1.0,   # fingers need more room than a mouse
		"outline_popup_w": 0.0,
		"outline_popup_h": 0.0,
		"outline_font_size": 13,
		"layers_popup_w": 0.0,
		"layers_popup_h": 0.0,
		"notes_show_layers": false,
		"tab_compact_mode": false,
		"theme_tabs": true,
		"tab_hide_single": true,
		"tab_show_close_btn": true,
		"tab_show_rename_btn": true,
		"tab_hold_delay": 0.25,
		"zoom_step_factor": 1.1,
		"pan_inertia_enabled": true,
		"pan_inertia_decay": 2.6,
		"vertical_scroll_lock_enabled": true,
		"vertical_scroll_lock_angle": 22.0,
		"palm_rejection_ms": 400,
		"touch_hold_menu_delay": 0.28,
		"finger_draw_mode": (OS.get_name() in ["Android", "iOS"] or (OS.get_name() == "Web" and DisplayServer.is_touchscreen_available())),
		"canvas_turn": false,
		"gesture_tap2": "undo",
		"gesture_tap3": "redo",
		"gesture_tap4": "",
		"gesture_tap5": "",
		"gesture_drag3_h": "size",
		"gesture_drag3_v": "",
		"gesture_drag4_h": "",
		"gesture_drag4_v": "",
		"gesture_drag5_h": "",
		"gesture_drag5_v": "",
		"gesture_rest2": "",
		"gesture_rest3": "",
		"gesture_rest4": "",
		"gesture_drag_gain": 1.0,
		"gesture_double": "",
		"gesture_pen_twice": "",
		"gesture_pen_rest": "",
		"gesture_pen_rest_s": 0.5,
		"pen_curves": {},
		"gesture_hold": "menu",
		"show_zoom": false,
		"ios_fullscreen": true,
		"android_fullscreen": true,
		"toolbar_line_mode": 0,
		"toolbar_docking_enabled": true,
		"toolbar_edge_floating": false,
		"toolbar_auto_fit_dimensions": true,
		"toolbar_groups": {},
		"popup_toolbars": {
			"selection": InkCanvas.DEFAULT_SELECTION_POPUP_ITEMS.duplicate(),
			"selection_sliders": {},
			"text": InkCanvas.DEFAULT_TEXT_POPUP_ITEMS.duplicate(),
			"text_show_size": true,
			"text_v": 8,
			"touch": InkCanvas.DEFAULT_TOUCH_MENU_ITEMS.duplicate()
		}
	}
	if is_ultra_low:
		def["canvas_render_scale"] = 0.75
		def["supersample"] = 1
		def["msaa_level"] = int(Viewport.MSAA_DISABLED)
		def["stroke_detail"] = 0
		def["pdf_quality"] = 0
		def["pdf_scale_mult"] = 1.0
		def["pdf_max_zoom_scale"] = 3.0
		def["pdf_max_tex_side"] = 1536
		def["pdf_deep_tiles_enabled"] = true
		def["pdf_preload_pages"] = 0
		def["pdf_cache_mb"] = 48
		def["pdf_worker_threads"] = 1
		def["pdf_zoom_debounce_ms"] = 130
		def["fast_nav_low_res"] = true
		def["max_fps_cap"] = 60
		def["idle_fps_limit"] = 12
		def["smooth_ui_corners"] = false
		def["low_end_shaders"] = true
		def["low_ram_mode"] = true
		def["paint_detail"] = 0
		def["fine_pick"] = false
		def["watch_dry"] = false
	elif is_low_end:
		def["canvas_render_scale"] = 1.0
		def["supersample"] = 1
		def["msaa_level"] = int(Viewport.MSAA_2X)
		def["stroke_detail"] = 0
		def["pdf_quality"] = 0
		def["pdf_scale_mult"] = 1.0
		def["pdf_max_zoom_scale"] = 4.0
		def["pdf_max_tex_side"] = 2048
		def["pdf_deep_tiles_enabled"] = true
		def["pdf_preload_pages"] = 0
		def["pdf_cache_mb"] = 64
		def["pdf_worker_threads"] = 1
		def["pdf_zoom_debounce_ms"] = 100
		def["fast_nav_low_res"] = true
		def["max_fps_cap"] = 60
		def["idle_fps_limit"] = 15
		def["smooth_ui_corners"] = false
		def["low_end_shaders"] = false
		def["low_ram_mode"] = true
		def["paint_detail"] = 0
		def["fine_pick"] = false
		def["watch_dry"] = false
	return def


func _init() -> void:
	workspace_settings = _get_default_settings()


func _input(event: InputEvent) -> void:
	_watch_touch(event)
	if event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMagnifyGesture or event is InputEventPanGesture:
		if _is_app_unfocused or _is_app_paused:
			_is_app_unfocused = false
			_is_app_paused = false
			for c in canvases:
				if is_instance_valid(c) and c.visible:
					c.set_background_throttled(false)
			_apply_active_fps_and_sleep()
	_note_user_activity()
	_tip_input(event)
	if event is InputEventMouseMotion and _tab_drag_idx == -1 and not _tab_bar_scrolling and not _grip_pending_drag and not _tabbar_hold_active and not _toolbox_dragging and _tb_drag_slot_idx == -1 and not _tb_panel_dragging and _tb_palette_drag_kind.is_empty():
		return
	if not _tb_palette_drag_kind.is_empty():
		var is_pmove: bool = (event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _tb_palette_drag_touch_idx == -1) or (event is InputEventScreenDrag and event.index == _tb_palette_drag_touch_idx)
		var is_prel: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION and _tb_palette_drag_touch_idx == -1) or (event is InputEventScreenTouch and (not event.pressed or event.is_canceled()) and event.index == _tb_palette_drag_touch_idx)
		if is_pmove:
			var pgpos: Vector2 = (event as InputEventScreenDrag).position if event is InputEventScreenDrag else ((event as InputEventMouseMotion).global_position if (event as InputEventMouseMotion).global_position != Vector2.ZERO else get_global_mouse_position())
			if not _tb_palette_drag_active and pgpos.distance_to(_tb_palette_drag_start) > 6.0:
				_tb_palette_drag_active = true
			if _tb_palette_drag_active:
				_update_tb_palette_drop_indicator(pgpos)
				get_viewport().set_input_as_handled()
				return
		elif is_prel:
			var p_kind := _tb_palette_drag_kind
			var p_id := _tb_palette_drag_id
			var p_drop_i := _tb_palette_drop_idx
			var p_drop_gid := _tb_palette_drop_group_id
			var was_pdrag := _tb_palette_drag_active
			_tb_palette_drag_kind = ""
			_tb_palette_drag_id = ""
			_tb_palette_drag_label = ""
			_tb_palette_drag_active = false
			_tb_palette_drag_touch_idx = -1
			_tb_palette_drop_idx = -1
			_tb_palette_drop_group_id = ""
			if _tb_drop_indicator != null:
				_tb_drop_indicator.visible = false
			if _tb_drag_ghost != null:
				_tb_drag_ghost.visible = false
			if was_pdrag:
				_tb_palette_suppress_click_msec = Time.get_ticks_msec() + 200
				if p_kind == "main":
					if p_drop_gid != "":
						_add_tool_to_group(p_drop_gid, p_id)
					elif p_drop_i >= 0:
						_add_toolbar_item_at(p_id, p_drop_i)
				elif p_drop_i >= 0:
					_insert_popup_toolbar_item_at(p_kind, p_id, p_drop_i)
				get_viewport().set_input_as_handled()
				return
	if _tb_panel_dragging and _toolbar_edit_panel != null:
		if event is InputEventMouseMotion:
			var pm: Vector2 = (event as InputEventMouseMotion).global_position if (event as InputEventMouseMotion).global_position != Vector2.ZERO else get_global_mouse_position()
			var ca_off := canvas_area.global_position if canvas_area != null else Vector2.ZERO
			var np := pm - ca_off - _tb_panel_drag_off
			np.x = clampf(np.x, 4.0, maxf(4.0, canvas_area.size.x - _toolbar_edit_panel.size.x - 4.0))
			np.y = clampf(np.y, 4.0, maxf(4.0, canvas_area.size.y - _toolbar_edit_panel.size.y - 4.0))
			_toolbar_edit_panel.position = np
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_tb_panel_dragging = false
			get_viewport().set_input_as_handled()
			return
	if _tb_drag_slot_idx != -1:
		var is_tb_move: bool = (event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _tb_drag_touch_idx == -1) or (event is InputEventScreenDrag and event.index == _tb_drag_touch_idx)
		var is_tb_rel: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION and _tb_drag_touch_idx == -1) or (event is InputEventScreenTouch and (not event.pressed or event.is_canceled()) and event.index == _tb_drag_touch_idx)
		if is_tb_move:
			var tgpos: Vector2 = (event as InputEventScreenDrag).position if event is InputEventScreenDrag else ((event as InputEventMouseMotion).global_position if (event as InputEventMouseMotion).global_position != Vector2.ZERO else get_global_mouse_position())
			if not _tb_drag_active and tgpos.distance_to(_tb_drag_start) > 6.0:
				_tb_drag_active = true
				for sl in _toolbar_item_slots:
					if int(sl["idx"]) == _tb_drag_slot_idx and is_instance_valid(sl["node"]):
						(sl["node"] as Control).modulate.a = 0.45
			if _tb_drag_active:
				_update_tb_reorder_indicator(tgpos)
			get_viewport().set_input_as_handled()
			return
		elif is_tb_rel:
			var src_i := _tb_drag_slot_idx
			var dst_i := _tb_drop_target_idx
			var drop_gid := _tb_drop_group_id
			var rm_ready := _tb_drag_remove_ready
			var was_drag := _tb_drag_active
			_tb_drag_slot_idx = -1
			_tb_drag_active = false
			_tb_drop_target_idx = -1
			_tb_drop_group_id = ""
			_tb_drag_remove_ready = false
			_tb_drag_touch_idx = -1
			if _tb_drop_indicator != null:
				_tb_drop_indicator.visible = false
			if _tb_drag_ghost != null:
				_tb_drag_ghost.visible = false
			for sl in _toolbar_item_slots:
				if is_instance_valid(sl["node"]):
					(sl["node"] as Control).modulate.a = 1.0
			if was_drag and drop_gid != "":
				_drop_toolbar_item_into_group(src_i, drop_gid)
			elif was_drag and rm_ready:
				_remove_toolbar_item_at(src_i)
			elif was_drag and dst_i != -1:
				_reorder_toolbar_item(src_i, dst_i)
			elif not was_drag and _toolbar_edit_mode:
				for sl in _toolbar_item_slots:
					if int(sl["idx"]) == src_i:
						var sid := str(sl.get("id", ""))
						if sid.begins_with("group:"):
							_tb_editing_group_id = sid.substr(6)
							_tb_editing_slot_idx = -1
						else:
							_tb_editing_group_id = ""
							_tb_editing_slot_idx = src_i
						_tb_edit_active_tab = "main"
						_rebuild_toolbar_edit_panel()
						if _toolbar_edit_panel != null and _toolbar_edit_panel.visible:
							_position_toolbar_edit_panel()
						break
			get_viewport().set_input_as_handled()
			return
	if _toolbar_edit_mode and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_set_toolbar_edit_mode(false)
		get_viewport().set_input_as_handled()
		return
	if _tab_drag_idx != -1 or _tab_bar_scrolling:
		if event is InputEventMouseMotion:
			var gpos := get_global_mouse_position()
			if _tab_dragging:
				if tab_panel != null and tab_panel.get_global_rect().grow(18.0).has_point(gpos):
					_tab_drop_zone = ""
					_update_tab_reorder_indicator(gpos)
				else:
					_tab_reorder_target_idx = -1
					if _tab_drop_indicator != null:
						_tab_drop_indicator.visible = false
					if canvas_area != null:
						var lp := canvas_area.get_local_mouse_position()
						if Rect2(Vector2.ZERO, canvas_area.size).has_point(lp):
							var rx := lp.y / maxf(1.0, canvas_area.size.y) if split_goes_down() else lp.x / maxf(1.0, canvas_area.size.x)
							if rx < 0.35 and canvases.size() >= 2:
								_tab_drop_zone = "left"
							elif rx > 0.65 and canvases.size() >= 2:
								_tab_drop_zone = "right"
							elif current_mode == ViewMode.SPLIT:
								_tab_drop_zone = "center"
							else:
								_tab_drop_zone = ""
						else:
							_tab_drop_zone = ""
				if split_drop_overlay != null:
					split_drop_overlay.queue_redraw()
				get_viewport().set_input_as_handled()
				return
			else:
				var ax := 0 if tabs_at in ["top", "bottom"] else 1
				if not _tab_bar_scrolling and absf(gpos[ax] - _tab_drag_start[ax]) > 12.0:
					if _tab_hold_timer != null:
						_tab_hold_timer.stop()
					_tab_bar_scrolling = true
				elif not _tab_bar_scrolling and absf(gpos[1 - ax] - _tab_drag_start[1 - ax]) > 12.0:
					if _tab_hold_timer != null:
						_tab_hold_timer.stop()
				if _tab_bar_scrolling and tab_scroll != null:
					var to := maxi(0, _tab_bar_scroll_start_val - roundi(gpos[ax] - _tab_drag_start[ax]))
					if ax == 0:
						tab_scroll.scroll_horizontal = to
					else:
						tab_scroll.scroll_vertical = to
					get_viewport().set_input_as_handled()
					return
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if _tab_hold_timer != null:
				_tab_hold_timer.stop()
			if _tab_drop_indicator != null:
				_tab_drop_indicator.visible = false
			var was_scrolling := _tab_bar_scrolling
			var was_dragging := _tab_dragging
			var drag_idx := _tab_drag_idx
			var drop_zone := _tab_drop_zone
			var reorder_idx := _tab_reorder_target_idx
			_tab_drag_idx = -1
			_tab_dragging = false
			_tab_bar_scrolling = false
			_tab_drop_zone = ""
			_tab_reorder_target_idx = -1
			if drag_idx >= 0 and drag_idx < _tab_pill_map.size() and is_instance_valid(_tab_pill_map[drag_idx]):
				_tab_pill_map[drag_idx].modulate.a = 1.0
			if split_drop_overlay != null:
				split_drop_overlay.queue_redraw()
			if was_scrolling:
				get_viewport().set_input_as_handled()
				return
			if was_dragging:
				if reorder_idx != -1:
					_reorder_tab(drag_idx, reorder_idx)
				elif drop_zone != "":
					_apply_tab_drop(drag_idx, drop_zone)
			elif drag_idx >= 0:
				_activate_tab(drag_idx)
			get_viewport().set_input_as_handled()
			return

	if _grip_pending_drag:
		if event is InputEventMouseMotion:
			if get_global_mouse_position().distance_to(_grip_press_pos) > 8.0:
				if _grip_hold_timer != null:
					_grip_hold_timer.stop()
				_grip_pending_drag = false
				_hide_all_popups()
				_toolbox_dragging = true
				_move_toolbox_to(canvas_area.get_local_mouse_position() - _toolbox_drag_offset)
				get_viewport().set_input_as_handled()
				return
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if _grip_hold_timer != null:
				_grip_hold_timer.stop()
			_grip_pending_drag = false

	if _tabbar_hold_active:
		if event is InputEventMouseMotion:
			if get_global_mouse_position().distance_to(_tabbar_hold_pos) > 10.0:
				if _tabbar_hold_timer != null:
					_tabbar_hold_timer.stop()
				_tabbar_hold_active = false
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if _tabbar_hold_timer != null:
				_tabbar_hold_timer.stop()
			_tabbar_hold_active = false

	if _color_bar_hold_active:
		var cb_moved: bool = false
		var cb_released: bool = false
		if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _color_bar_hold_touch_idx == -1:
			cb_moved = get_global_mouse_position().distance_to(_color_bar_hold_pos) > 10.0
		elif event is InputEventScreenDrag and event.index == _color_bar_hold_touch_idx:
			cb_moved = (event as InputEventScreenDrag).position.distance_to(_color_bar_hold_pos) > 10.0
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION and _color_bar_hold_touch_idx == -1:
			cb_released = true
		elif event is InputEventScreenTouch and (not event.pressed or event.is_canceled()) and event.index == _color_bar_hold_touch_idx:
			cb_released = true
		if cb_moved or cb_released:
			if _color_bar_hold_timer != null:
				_color_bar_hold_timer.stop()
			_color_bar_hold_active = false
			_color_bar_hold_touch_idx = -1

	if _toolbox_dragging:
		if event is InputEventMouseMotion:
			_move_toolbox_to(canvas_area.get_local_mouse_position() - _toolbox_drag_offset)
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_end_toolbox_drag()
			get_viewport().set_input_as_handled()
			return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11:
			toggle_fullscreen()
		elif event.keycode == KEY_ESCAPE:
			if _assist != null and _assist.is_sheet_open():
				_assist.close_sheet()
				get_viewport().set_input_as_handled()
			elif _renaming_tab_idx != -1:
				_cancel_inline_rename()
				get_viewport().set_input_as_handled()
			elif _any_popup_visible():
				_hide_all_popups()
				get_viewport().set_input_as_handled()


var _bar_sent := ""                      # what the status bar was told last
var _bar_tries := 0


## The clock and battery at the top of the iPad: hidden in full screen, otherwise light or dark to suit
## what is behind them. The windows of the system (keyboard, sharing, title bar) follow the app as well.
func _sync_ios_status_bar(again := false) -> void:
	if OS.get_name() != "iOS":
		return
	var fs_on := bool(workspace_settings.get("ios_fullscreen", true))
	var dark_ui := not bool(_get_active_theme_def().get("is_light", false))
	var dark_top := _top_is_dark()
	var style := "" if bool(workspace_settings.get("ui_dark_auto", false)) else ("dark" if dark_ui else "light")
	var want := "%s|%s|%s" % [fs_on, dark_top, style]
	if want == _bar_sent and not again:
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs_on else DisplayServer.WINDOW_MODE_WINDOWED)
	if IOSBridge.set_status_bar_hidden(fs_on, dark_top, style):
		_bar_sent = want
		_bar_tries = 0
	elif _bar_tries < 12 and is_inside_tree():
		# Right after the start the other side may not be listening yet.
		_bar_tries += 1
		get_tree().create_timer(0.4).timeout.connect(_sync_ios_status_bar.bind(true))
	_pad_top_soon()


# Whether what is behind the clock is dark
func _top_is_dark() -> bool:
	if notes_manager != null and notes_manager.visible or tab_panel != null and tab_panel.visible:
		var pal := _get_active_theme_def()
		var bg: Color = pal.get("tab_bg", pal.get("hud_bg", Color.BLACK))
		return bg.get_luminance() < 0.5 if bg.a > 0.5 else not bool(pal.get("is_light", false))
	var c := get_active_canvas()
	if c == null:
		return bool(workspace_settings.get("dark_mode", false))
	var paper: Color = c._display_color(c.paper_color) if c.dark_mode else c.paper_color
	return c.dark_mode or paper.get_luminance() < 0.5


# The system reports the new free area a little later, and not always after the same time.
func _pad_top_soon() -> void:
	if not is_inside_tree():
		return
	for wait: float in [0.1, 0.35, 0.9]:
		get_tree().create_timer(wait).timeout.connect(_update_safe_area_top_padding)


func toggle_fullscreen() -> void:
	if OS.get_name() == "iOS":
		var next_fs := not bool(workspace_settings.get("ios_fullscreen", true))
		workspace_settings["ios_fullscreen"] = next_fs
		_sync_ios_status_bar(true)
		_update_safe_area_top_padding()
		_sync_toolbar()
		_save_workspace()
		return
	if OS.get_name() == "Android":
		var next_fs := not bool(workspace_settings.get("android_fullscreen", true))
		workspace_settings["android_fullscreen"] = next_fs
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if next_fs else DisplayServer.WINDOW_MODE_WINDOWED)
		_update_safe_area_top_padding()
		if is_inside_tree():
			get_tree().create_timer(0.25).timeout.connect(_update_safe_area_top_padding)
		_sync_toolbar()
		_save_workspace()
		return
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _get_tab_scroll_height() -> float:
	return 28.0 if bool(workspace_settings.get("tab_compact_mode", false)) else 40.0


func _update_safe_area_top_padding() -> void:
	if _tab_panel_style == null:
		return
	var compact := bool(workspace_settings.get("tab_compact_mode", false))
	var pad_top := (1.0 if compact else 4.0) + _top_safe_inset()
	var pad_bot := 1.0 if compact else 4.0
	var pal := _get_active_theme_def()
	if str(pal.get("tab_style", "")) == "folder":
		pad_bot = 0.0      # index tabs stand on the page
	else:
		# The shadow of a tab has to fit below it.
		var box := StyleBoxFlat.new()
		UiThemes.shape_tab(box, pal, "open")
		if box.shadow_size > 0 and box.shadow_color.a > 0.05:
			pad_bot = clampf(box.shadow_offset.y + box.shadow_size * (1.0 if box.shadow_size <= 2 else 0.4), pad_bot, 12.0)
	pad_top += maxf(0.0, Tuning.ui_tab_top)
	pad_bot = maxf(0.0, pad_bot + Tuning.ui_tab_room)
	if tabs_at == "bottom" or tabs_at == "floating_bottom":
		var at_page := pad_bot
		pad_bot = maxf(2.0, pad_top - _top_safe_inset()) + _bottom_safe_inset()
		pad_top = at_page
	elif tabs_at in ["floating_top", "strip_ribbon"]:
		pad_top = 4.0
		pad_bot = 6.0 if tabs_at == "floating_top" else 2.0
	elif tabs_at in ["binder_left", "binder_right"]:
		pad_top = 8.0 + _top_safe_inset()
		pad_bot = 8.0 + _bottom_safe_inset()
	elif tabs_at != "top":
		pad_top = (10.0 if str(pal.get("frame", "")) != "blocks" else 22.0) + _top_safe_inset()
		pad_bot = 10.0 + _bottom_safe_inset()
	var across := 8.0 if tabs_at in ["top", "bottom", "floating_top", "floating_bottom", "strip_ribbon"] else (4.0 if tabs_at in ["binder_left", "binder_right"] else 12.0)
	_tab_panel_style.content_margin_left = across
	_tab_panel_style.content_margin_right = across
	if not is_equal_approx(_tab_panel_style.content_margin_top, pad_top):
		_tab_panel_style.content_margin_top = pad_top
	if not is_equal_approx(_tab_panel_style.content_margin_bottom, pad_bot):
		_tab_panel_style.content_margin_bottom = pad_bot
	if tab_panel != null:
		tab_panel.update_minimum_size()
		var tp_par := tab_panel.get_parent()
		if tp_par is Container:
			(tp_par as Container).queue_sort()
	call_deferred("_layout_floating_hud")


var _is_initializing := false


func _ready() -> void:
	_is_initializing = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	IOSBridge.initialize()
	Input.emulate_mouse_from_touch = true
	set_process(IOSBridge.is_available())
	if OS.get_name() == "Android":
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)
	UiIcons.apply_smooth_theme(self)
	get_tree().node_added.connect(_on_any_node_added)
	_setup_ui()
	_load_workspace()
	_setup_tips()
	_warm_up.call_deferred()
	_start_as_wished.call_deferred()
	DisplayServer.set_system_theme_change_callback(_on_system_theme_changed)
	_is_initializing = false
	_apply_ui_scale(float(workspace_settings.get("ui_scale", 1.0)))
	var tb_sc := clampf(snappedf(float(workspace_settings.get("toolbar_scale", 1.0)), 0.05), 0.50, 2.00)
	workspace_settings["toolbar_scale"] = tb_sc
	_apply_toolbar_sizing()
	_rebuild_toolbox_layout()
	_apply_ui_theme_and_icons()
	_sync_toolbar()
	_schedule_webdav_startup()
	_power_timer = Timer.new()
	_power_timer.wait_time = 0.5
	_power_timer.one_shot = false
	_power_timer.timeout.connect(_update_power_state)
	add_child(_power_timer)
	_power_timer.start()
	_last_activity_msec = Time.get_ticks_msec()
	_touched_msec = _last_activity_msec
	_apply_vsync_setting()
	_apply_active_fps_and_sleep()
	_update_power_state()
	var warm_c := get_active_canvas()
	if warm_c != null:
		warm_c.prewarm_dark_mode_shaders()
	get_tree().root.files_dropped.connect(_on_workspace_files_dropped)
	_one_press = preload("res://one_press.gd").new()
	get_tree().root.add_child.call_deferred(_one_press)


# The frame, the toolbar, the trail and the sounds take part in what happens on the page.
func _follow_pen(delta: float) -> void:
	var c := get_active_canvas()
	if c == null or _trail == null or _frame_live == null:
		if _was_writing:
			_was_writing = false
			_pen_was = Vector2.INF
			if _trail != null:
				_trail.lift()
			if _sounds != null:
				_sounds.writes(0.0)
		if not IOSBridge.is_available() and _scroll_pair.is_empty():
			set_process(false)
		return
	var writes: bool = c.live != null or c.live_erasing
	var moved := false
	if writes:
		var p: Vector2 = c.glass_global(c.cursor_pos)
		if _pen_was != Vector2.INF:
			var far := _pen_was.distance_to(p)
			Stage.live["ink"] = float(Stage.live["ink"]) + minf(far, 400.0)
			moved = far > 0.5
			_sounds.writes(far / maxf(delta, 0.004))
		_pen_was = p
		Stage.live["pen"] = p - _stage.global_position
		if c.live != null:
			_trail.here(p, _seen(c._display_color(c._safe_color(c.get_active_color_index()))))
	elif _was_writing:
		_pen_was = Vector2.INF
		_trail.lift()
		_sounds.writes(0.0)
		moved = true
	elif Stage.live_parts and c.cursor_inside and str(_get_active_theme_def().get("frame", "")) in ["scales", "sheet"]:
		var p: Vector2 = c.glass_global(c.cursor_pos) - _stage.global_position
		moved = p.distance_to(Stage.live.get("pen", Vector2.INF)) > 1.0
		Stage.live["pen"] = p
	if _origin_was != c.origin or _zoom_was != c.zoom:
		var by: Vector2 = (c.origin - _origin_was) * c.zoom if _origin_was != Vector2.INF else Vector2.ZERO
		Stage.live["push"] = by / 14.0
		if by.length() < 3000.0:
			Stage.live["ink"] = float(Stage.live["ink"]) + by.length() * 0.35
		_origin_was = c.origin
		_zoom_was = c.zoom
		Stage.live["zoom"] = c.zoom
		Stage.live["at"] = 1.0 - exp(-maxf(0.0, c.origin.y) / 5000.0)
		moved = true
	elif Stage.live["push"] != Vector2.ZERO:
		Stage.live["push"] = Vector2.ZERO
		moved = true
	Stage.live["writes"] = writes
	_was_writing = writes
	var now_ms := Time.get_ticks_msec()
	var frame_kind := str(_get_active_theme_def().get("frame", ""))
	var in_notes := notes_manager == null or not notes_manager.visible
	var anim_on: bool = Stage.live_parts and Motion.enabled and frame_kind in Stage.ANIMATED_FRAMES and in_notes
	if anim_on and (now_ms - _live_drawn > 75):
		Stage.live["t"] = now_ms * 0.001
		moved = true
	if moved and Stage.live_parts and now_ms - _live_drawn > 30:
		_live_drawn = now_ms
		if _get_active_theme_def().has("frame"):
			_frame_live.queue_redraw()
		if str(_get_active_theme_def().get("toolbar", "")) in ["lamps", "tape", "desk", "skiff", "chrome", "brass", "orrery", "sub", "tactical"]:
			floating_toolbox.queue_redraw()
	if not writes and not _was_writing and Stage.live["push"] == Vector2.ZERO and not IOSBridge.is_available() and _scroll_pair.is_empty():
		set_process(false)


## A color as the page shows it now, unless that is switched off.
func _seen(col: Color, x := 1, y := 1) -> Color:
	if not bool(workspace_settings.get("theme_seen", true)) or _page_fx == null or not _page_fx.visible:
		return col
	var c := get_active_canvas()
	var out := PageEffects.seen(_fx_kind, col, bool(_get_active_theme_def().get("is_light", false)), c != null and c.dark_mode, x, y)
	return Color(col.lerp(out, float(workspace_settings.get("page_effect_much", 1.0))), 1.0)


var _fx_kind := ""


# Everything that comes from the parts of the theme and is not drawn with the frame
func _apply_theme_parts() -> void:
	var pal := _get_active_theme_def()
	PenLooks.use(str(pal.get("pen", "")), pal)
	PenLooks.size = float(workspace_settings.get("pen_look_size", 1.0))
	PenLooks.writing = float(workspace_settings.get("pen_look_writing", 1.0))
	PenLooks.use_pointer(str(pal.get("pointer", "")), pal, float(workspace_settings.get("pointer_size", 1.0)))
	_trail.kind = str(pal.get("trail", "")) if _cached_tier() > 0 else ""
	_trail.much = float(workspace_settings.get("trail_much", 0.7))
	_trail.pal = pal
	Motion.style = str(pal.get("window", ""))
	Motion.on_open = _sounds.play.bind("open")
	_sounds.kind = str(pal.get("sound", "")) if bool(workspace_settings.get("sounds", false)) else ""
	_sounds.volume = float(workspace_settings.get("sound_volume", 0.4))
	_sounds.pen = bool(workspace_settings.get("sound_pen", false)) and _sounds.kind != ""
	Stage.live_parts = bool(workspace_settings.get("theme_alive", true))
	_frame_live.queue_redraw()
	if not floating_toolbox.has_meta("_shape"):
		floating_toolbox.set_meta("_shape", true)
		floating_toolbox.draw.connect(func():
			var kind := _bar_shape()
			if kind != "":
				BarShapes.paint(floating_toolbox, kind, _get_active_theme_def(), not toolbox_vertical)
		)
	floating_toolbox.queue_redraw()
	for c in canvases:
		if is_instance_valid(c) and c.overlay != null:
			c.overlay.queue_redraw()


## The shape of the toolbar right now. There is none in small windows, where every bit of room counts.
func _bar_shape() -> String:
	var kind := str(_get_active_theme_def().get("toolbar", ""))
	if kind == "" or canvas_area == null or canvas_area.size.x < 640.0 or canvas_area.size.y < 420.0:
		return ""
	return kind if _toolbox_dock_edge == "" or _use_floating_edge_toolbar() else ""


func _process(delta: float) -> void:
	_follow_pen(delta)
	_scroll_together()
	if not IOSBridge.is_available():
		return
	var evs := IOSBridge.drain_events(delta)
	var now_ms := Time.get_ticks_msec()
	if not IOSBridge.pencil_active and IOSBridge.pencil_last_msec > 0 and (now_ms - IOSBridge.pencil_last_msec > 120):
		for c in canvases:
			if c != null and c.has_stuck_stylus():
				c.force_end_stuck_stylus()
	var hover_on := (not IOSBridge.pencil_active) and IOSBridge.hover_active and (now_ms - IOSBridge.hover_last_msec < 250)
	if hover_on:
		var vp_sz := get_viewport().get_visible_rect().size
		var hpos := Vector2(IOSBridge.hover_norm_pos.x * vp_sz.x, IOSBridge.hover_norm_pos.y * vp_sz.y)
		for c in canvases:
			if c != null and c.visible:
				var grect := c.get_global_rect()
				if grect.has_point(hpos):
					c.update_external_hover(true, hpos - grect.position, IOSBridge.hover_tilt, IOSBridge.hover_roll, IOSBridge.hover_has_roll)
				else:
					c.update_external_hover(false, Vector2.ZERO)
	elif (not IOSBridge.pencil_active) and IOSBridge.hover_last_msec > 0 and (now_ms - IOSBridge.hover_last_msec < 600):
		for c in canvases:
			if c != null and c.visible and c.cursor_inside:
				c.update_external_hover(false, Vector2.ZERO)
	if evs.is_empty():
		return
	for ev in evs:
		var ev_name := str(ev.get("event", ""))
		match ev_name:
			"pencil_double_tap":
				var act := str(workspace_settings.get("pencil_tap_action", "system"))
				_run_pencil_action(str(ev.get("action", "switch_eraser")) if act == "system" else act, _pencil_global_pos())
			"pencil_squeeze":
				var at := _pencil_global_pos()
				if ev.has("nx"):
					at = Vector2(float(ev["nx"]), float(ev["ny"])) * get_viewport().get_visible_rect().size
				_run_pencil_action(str(workspace_settings.get("pencil_squeeze_action", "quick_menu")), at)
			"files_picked":
				_handle_ios_files_picked(str(ev.get("tag", "")), ev.get("paths", []))
			"scan_done":
				_on_scan_done(ev)
			"files_dropped":
				var raw_paths: Variant = ev.get("paths", [])
				if raw_paths is Array and not (raw_paths as Array).is_empty():
					var arr := PackedStringArray()
					for p in (raw_paths as Array):
						arr.append(str(p))
					var vp_sz := get_viewport().get_visible_rect().size
					var drop_pos := Vector2(float(ev.get("nx", 0.5)) * vp_sz.x, float(ev.get("ny", 0.5)) * vp_sz.y)
					_on_workspace_files_dropped(arr, drop_pos)


# ---------------------------------------------------------------- Pencil gestures & quick menu

const PENCIL_ACTIONS := [
	["system", "iPadOS Default"], ["quick_menu", "Quick Menu"], ["switch_eraser", "Toggle Eraser"],
	["switch_previous", "Previous Tool"], ["show_color_palette", "Colors"], ["undo", "Undo"], ["ignore", "Nothing"]
]
## What a gesture with the fingers can do. Everything the quick menu offers works as well.
static var GESTURE_ACTIONS := [
	["", "Nothing"], ["undo", "Undo"], ["redo", "Redo"], ["menu", "Paste Menu"], ["quick_menu", "Quick Menu"],
	["switch_eraser", "Toggle Eraser"], ["switch_previous", "Previous Tool"], ["show_color_palette", "Colors"],
	["select", "Lasso"], ["paste", "Paste"], ["sticker", "Stickers"], ["outline", "Outline"],
	["tip_left", "Turn Tip Left"], ["tip_right", "Turn Tip Right"], ["layer_up", "Layer Above"], ["layer_down", "Layer Below"], ["layer_new", "New Layer"], ["layer_pick", "Find Layer by Tapping"],
	["turn_reset", "Straighten the Page"], ["turn_left", "Turn Page Left"], ["turn_right", "Turn Page Right"], ["clean", "Clean Mode"],
	["zoom_lock", "Lock Zoom"], ["finger", "Toggle Finger Drawing"], ["dark", "Toggle Dark Page"], ["zoom", "Zoom to 100%"]
] + ToolBox.listed(false)


func _run_gesture(action: String, c: InkCanvas, at: Vector2) -> void:
	match action:
		"": pass
		"aids_changed":
			_aids_changed()
			_sync_windows()
		"gauged": _sync_windows()
		"menu": c._show_page_menu(at)
		"turn_reset": c.animate_turn(0.0)
		"turn_left": c.animate_turn(snappedf(c.turned(), PI / 12.0) - PI / 12.0)
		"turn_right": c.animate_turn(snappedf(c.turned(), PI / 12.0) + PI / 12.0)
		"clean": set_clean(not is_clean())
		"dark":
			_apply_global_setting("dark_mode", not c.dark_mode)
			workspace_settings["dark_mode"] = c.dark_mode
			_sync_toolbar()
		"quick_menu", "undo", "switch_eraser", "switch_previous", "show_color_palette":
			_run_pencil_action(action, c.glass_global(at))
		_:
			if action.begins_with("tool:"):
				toggle_tool_window(action.substr(5))
			elif action.begins_with("set:"):
				open_tool_settings(action.substr(4))
			else:
				_quick_at = c.glass_global(at)
				_on_quick_action(action)


const DragHud := preload("res://drag_hud.gd")
var _drag_hud: DragHud
var _drag_from := 0.0                    # the value a drag with several fingers began with
var _drag_steps := 0
## Pixels per step for what goes in steps
const DRAG_STEPS := {"undo": 40.0, "color": 48.0, "preset": 56.0, "tip": 30.0, "layer": 56.0, "tab": 110.0, "page": 90.0}


# Three or more fingers drag over the page. phase: 0 begins, 1 goes on, 2 ends. px: how far, right and up count up.
func _on_finger_drag(c: InkCanvas, what: String, phase: int, px: float, lp: Vector2) -> void:
	if _drag_hud == null:
		_drag_hud = DragHud.new()
		canvas_area.add_child(_drag_hud)
	_drag_hud.pal = _get_active_theme_def()
	canvas_area.move_child(_drag_hud, -1)
	var at := c.global_position + lp - canvas_area.global_position
	px *= clampf(float(workspace_settings.get("gesture_drag_gain", 1.0)), 0.2, 4.0)
	if phase == 0:
		if get_active_canvas() != c:
			_activate_tab(canvases.find(c))
		_hide_all_popups()
		_drag_steps = 0
	if DRAG_STEPS.has(what):
		var n := int(px / float(DRAG_STEPS[what]))
		while _drag_steps != n:
			var way := signi(n - _drag_steps)
			_drag_steps += way
			_finger_step(c, what, way, at)
			Motion.buzz(6)
		if phase == 2:
			_drag_hud.done()
		return
	match what:
		"size":
			var spec := _get_tool_size_spec(c)
			if phase == 0:
				_drag_from = maxf(_get_current_tool_size(c), maxf(float(spec["min"]), 0.4))
			var v := clampf(_drag_from * exp(px * 0.006), float(spec["min"]), float(spec["max"]))
			v = snappedf(v, float(spec["step"]))
			if phase > 0 and not is_equal_approx(v, _get_current_tool_size(c)):
				_popup_mode = ""
				_on_tool_setting("_size", v)
			var ring := -1.0
			var ink := c._safe_color(c.highlighter_color_index if c._is_highlighter_tool() else c.color_index)
			if c.current_tool == InkCanvas.Tool.ERASER:
				ring = v * (c.zoom if Tuning.eraser_on_page > 0.5 else 1.0)
				ink = Color(1, 1, 1, 0.35)
			elif str(spec["label"]) != "Text":
				ring = v * c.zoom * (1.0 if c.current_tool == InkCanvas.Tool.HULL_HIGHLIGHTER else 0.5)
			if c._is_highlighter_tool():
				ink.a = 0.5
			_drag_hud.show_value(_format_size_num(v), at, ring, Color(_seen(ink), ink.a))
		"opacity":
			var marks := c._is_highlighter_tool()
			var hull := c.current_tool == InkCanvas.Tool.HULL_HIGHLIGHTER
			if not marks and c.current_tool != InkCanvas.Tool.PEN:
				return
			if phase == 0:
				_drag_from = (c.hull_highlighter_opacity if hull else c.highlighter_opacity) if marks else InkBrush.value(c.pen_look, "opacity")
			var v := clampf(snappedf(_drag_from + px * 0.0025, 0.02), 0.04, 1.0)
			if phase > 0:
				if marks:
					_on_tool_setting("hull_highlighter_opacity" if hull else "highlighter_opacity", v)
				else:
					_on_tool_setting("pen_look", InkBrush.tidy(c.pen_look.merged({"opacity": v}, true)))
			_drag_hud.show_value("%d%%" % roundi(v * 100.0), at, 26.0, Color(_seen(c._safe_color(c.highlighter_color_index if marks else c.color_index)), v))
		"zoom":
			if phase == 0:
				_drag_from = c.zoom
			c.zoom_to(_drag_from * exp(px * 0.005), c.to_view(lp))
			_drag_hud.show_value("%d%%" % roundi(c.zoom * 100.0), at)
		"scroll":
			if phase == 0:
				_drag_from = 0.0
			c.pan_by_pixels(Vector2(0, (px - _drag_from) * 6.0))
			_drag_from = px
		"turn":
			if phase == 0:
				_drag_from = c.turned()
			c.turn_to(_drag_from + deg_to_rad(px * 0.35), lp)
			_drag_hud.show_value("%d°" % roundi(rad_to_deg(c.turned())), at)
	if phase == 2:
		_drag_hud.done()
		_sync_toolbar()


func _finger_step(c: InkCanvas, what: String, way: int, at: Vector2) -> void:
	match what:
		"undo":
			if way > 0:
				c.redo()
			else:
				c.undo()
			_drag_hud.show_value("Redo" if way > 0 else "Undo", at)
		"color":
			if palette_colors.is_empty():
				return
			c.set_active_color_index(posmod(c.get_active_color_index() + way, palette_colors.size()))
			_sync_toolbar()
			_drag_hud.show_value("Color %d" % (c.get_active_color_index() + 1), at, 22.0, _seen(palette_colors[c.get_active_color_index()]))
		"preset":
			var all := _get_active_presets(c)
			if all.is_empty():
				return
			var grp := _get_active_preset_group(c)
			var i := clampi(int(_active_preset_indices.get(grp, 0)) + way, 0, all.size() - 1)
			_active_preset_indices[grp] = i
			_apply_size_preset(i)
			_drag_hud.show_value("Size %s" % _format_size_num(all[i]), at)
		"tip": _turn_tip(15.0 * way)
		"layer":
			c.step_layer(way)
			_drag_hud.show_value(str(c.get_active_layer()["name"]), at)
		"tab":
			if canvases.size() > 1:
				_activate_tab(posmod(canvases.find(c) + way, canvases.size()))
				_drag_hud.show_value(get_active_canvas().current_note, at)
		"page":
			var st := c.get_pdf_page_stats()
			if int(st["count"]) > 0:
				# While the page still moves there, the next step counts from where it is going.
				_drag_page = clampi((int(st["current"]) if Time.get_ticks_msec() - _drag_page_msec > 900 else _drag_page) + way, 1, int(st["count"]))
				_drag_page_msec = Time.get_ticks_msec()
				c.jump_to_pdf_page(_drag_page)
				_drag_hud.show_value("%d / %d" % [_drag_page, st["count"]], at)
			else:
				c.animate_view_to(c.origin + Vector2(0, way * c.size.y * 0.8 / c.zoom), c.zoom)


var _drag_page := 1
var _drag_page_msec := 0
var _quick_at := Vector2.ZERO            # where on the screen the last quick action was asked for
static var QuickMenu: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://quick_menu.gd")
var _quick_menu: Control


func _add_pencil_action_row(parent: VBoxContainer, text: String, key: String, with_system: bool) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var ob := OptionButton.new()
	ob.focus_mode = Control.FOCUS_NONE
	for a in PENCIL_ACTIONS:
		if a[0] == "system" and not with_system:
			continue
		ob.add_item(a[1])
		ob.set_item_metadata(ob.item_count - 1, a[0])
		if a[0] == str(workspace_settings.get(key, "")):
			ob.select(ob.item_count - 1)
	ob.item_selected.connect(func(i: int): workspace_settings[key] = ob.get_item_metadata(i))
	row.add_child(ob)


func _run_pencil_action(action: String, global_pos: Vector2) -> void:
	match action:
		"quick_menu":
			_toggle_quick_menu(global_pos)
		"undo":
			var c := get_active_canvas()
			if c != null:
				c.undo()
		_:
			_handle_pencil_double_tap(action)


func _pencil_global_pos() -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	if Time.get_ticks_msec() - IOSBridge.hover_last_msec < 1500:
		return IOSBridge.hover_norm_pos * vp
	if IOSBridge.pencil_last_msec > 0:
		return IOSBridge.pencil_norm_pos * vp
	return vp * 0.5


static var QUICK_ACTIONS := [
	["pen", "pen", "Pen"], ["highlighter", "highlighter", "Highlighter"], ["hull_highlighter", "lasso_highlighter", "Area Highlighter"],
	["eraser", "eraser", "Eraser"], ["lasso_eraser", "lasso_eraser", "Area Eraser"], ["select", "lasso", "Lasso"],
	["rect_select", "select_square", "Rectangle Selection"], ["text", "text", "Text"], ["shape_line", "shape_line", "Line"],
	["shape_arrow", "shape_arrow", "Arrow"], ["shape_rect", "shape_rect", "Rectangle"], ["shape_circle", "shape_circle", "Circle"],
	["vspace", "vertical_space", "Add Space"], ["screenshot", "screenshot", "Snapshot"],
	["undo", "undo", "Undo"], ["redo", "redo", "Redo"], ["paste", "paste", "Paste"], ["select_all", "select_all", "Select All"],
	["sticker", "sticker", "Stickers"], ["image", "image", "Insert Image"],
	["tip_left", "undo", "Turn Tip Left"], ["tip_right", "redo", "Turn Tip Right"], ["outline", "outline", "Outline"], ["finger", "finger_draw", "Draw with Finger"], ["zoom", "search", "Zoom to 100%"]
] + ToolBox.listed(true)


## A small palette at the tip of the Pencil. What is in it is up to the user.
func _toggle_quick_menu(global_pos: Vector2, edit := false) -> void:
	var c := get_active_canvas()
	if c == null or (notes_manager != null and notes_manager.visible):
		return
	if _quick_menu != null and _quick_menu.visible:
		_hide_all_popups()
		return
	_hide_all_popups()
	if _quick_menu == null:
		_quick_menu = QuickMenu.new()
		_quick_menu.visible = false
		canvas_area.add_child(_quick_menu)
		_quick_menu.catalog = QUICK_ACTIONS
		_quick_menu.preset_badge = _attach_preset_visual_badge
		_quick_menu.state_of = _quick_state
		_quick_menu.picked.connect(_on_quick_action)
		_quick_menu.color_picked.connect(func(i: int):
			var ac := get_active_canvas()
			_hide_all_popups()
			if ac.get_active_color_index() != i or not _is_color_ring_visible(ac):
				_on_color_button_pressed(i)
		)
		_quick_menu.size_picked.connect(func(i: int):
			_hide_all_popups()
			_on_preset_button_pressed(i)
		)
		_quick_menu.preset_picked.connect(func(pid: String):
			_hide_all_popups()
			_activate_tool_preset(pid)
		)
		_quick_menu.config_changed.connect(func(cfg: Dictionary):
			workspace_settings["quick_menu"] = cfg.duplicate(true)
			_save_workspace()
		)
	_quick_menu.pal = _get_active_theme_def()
	_quick_menu.cfg = QuickMenu.clean(workspace_settings.get("quick_menu"))
	var qmode := app_mode()
	var q_kept: Array = _quick_menu.cfg.get("items", [])
	_quick_menu.catalog = QUICK_ACTIONS.filter(func(e: Array) -> bool: return _item_allowed_in_mode(str(e[0]), qmode) or str(e[0]) in q_kept)
	_quick_menu.colors = palette_colors.map(func(col: Color) -> Color: return _seen(InkCanvas.dark_adapt_color(col) if c.dark_mode and not c._is_highlighter_tool() else col))
	_quick_menu.color_on = c.get_active_color_index() if _is_color_ring_visible(c) else -1
	var ps := _get_active_presets(c)
	_quick_menu.sizes = ps
	_quick_menu.size_on = ps.find(_get_current_tool_size(c))
	var in_bar := _get_toolbar_items()
	var first: Array = []
	var rest: Array = []
	for pr in _get_tool_presets():
		if pr is Dictionary:
			var pid := str(pr.get("id", ""))
			# The ones in the toolbar first come to mind, so they come first here as well.
			(first if in_bar.has("preset:" + pid) else rest).append({"id": pid, "name": str(pr.get("name", "")), "icon": str(pr.get("icon", "pen")), "preset": pr, "on": _active_tool_preset_id == pid})
	_quick_menu.presets = first + rest
	canvas_area.move_child(_quick_menu, -1)
	_quick_menu.side = 1.0 if str(workspace_settings.get("writing_hand", "right")) == "left" else -1.0
	_quick_at = global_pos
	_quick_menu.open(global_pos - canvas_area.global_position)
	if edit:
		_quick_menu._edit()


## Turns the tip of the pen by an angle, clockwise, whatever kind of tip it is.
func _turn_tip(by: float) -> void:
	var c := get_active_canvas()
	var look: Dictionary = c.pen_look
	var body := int(InkBrush.value(look, "body"))
	var now := 0.0
	if body in [InkBrush.Body.STAMPS, InkBrush.Body.TIP]:
		now = fposmod(snappedf(InkBrush.value(look, "turn") + by, 15.0), 360.0)
		_on_tool_setting("pen_look", InkBrush.tidy(look.merged({"turn": now}, true)))
	elif InkBrush.value(look, "nib") > 0.5:
		# The angle of a nib is counted the other way, as calligraphers do.
		now = fposmod(snappedf(InkBrush.value(look, "nib_turn") - by, 15.0), 360.0)
		_on_tool_setting("pen_look", InkBrush.tidy(look.merged({"nib_turn": now}, true)))
	elif c.width_dynamics_mode in [PenDynamics.Mode.CALLIGRAPHY_NIB, PenDynamics.Mode.TILT_ROTATION_NIB, PenDynamics.Mode.BARREL_ROLL_NIB]:
		now = fposmod(snappedf(c.nib_angle_deg + by, 15.0), 180.0)
		_on_tool_setting("nib_angle_deg", now)
	else:
		_assist.notify_user("This tip has no angle")
		return
	c.overlay.queue_redraw()
	_assist.notify_user("Tip Angle %d°" % roundi(now))


func _quick_state(id: String) -> Dictionary:
	var c := get_active_canvas()
	match id:
		"undo": return {"dim": not c.can_undo()}
		"redo": return {"dim": not c.can_redo()}
		"paste": return {"dim": not c._has_pasteable_clipboard()}
		"finger": return {"on": c.finger_draw_mode}
		"sticker": return {"on": c.stamp_tex != null}
		"image", "outline", "zoom", "select_all", "tip_left", "tip_right": return {}
	if ToolBox.TOOLS.has(id) or id in ["aids", "toolbox"]:
		return {"on": _tool_window_on(id)}
	return {"on": _active_tool_preset_id == "" and _is_tool_id_active(c, id)}


func _on_quick_action(id: String) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	match id:
		"undo": c.undo()
		"redo": c.redo()
		"paste": c.paste(c.to_world(c.from_global(_quick_at)))
		"select_all":
			c._set_tool(InkCanvas.Tool.LASSO_SELECT)
			c.select_all_items()
		"sticker": _on_sticker_button.call_deferred()
		"image": _open_insert_image_dialog(c.to_world(c.from_global(_quick_at)))
		"outline": btn_pdf_outline.pressed.emit.call_deferred()
		"layers":
			if btn_layers != null and btn_layers.visible:
				btn_layers.pressed.emit.call_deferred()
			else:
				_toggle_layers_popup.call_deferred()
		"layer_new":
			c.add_layer()
			_tell_layer(c)
		"layer_up", "layer_down":
			c.step_layer(1 if id == "layer_up" else -1)
			_tell_layer(c)
		"zoom_lock":
			_need_settings()._set_tune("zoom_lock", 0.0 if Tuning.zoom_lock > 0.5 else 1.0)
			_settings_pages.sync()
			_assist.notify_user("Zoom Locked" if Tuning.zoom_lock > 0.5 else "Zoom Unlocked")
		"layer_solo": c.solo_layer(c.active_layer_id)
		"layer_pick":
			c.picks_layer = true
			_assist.notify_user("Tap something on the page")
		"finger": btn_finger_draw.pressed.emit.call_deferred()
		"zoom": c.reset_view()
		"tip_left": _turn_tip(-15.0)
		"tip_right": _turn_tip(15.0)
		_:
			if ToolBox.TOOLS.has(id) or id in ["aids", "toolbox"]:
				toggle_tool_window.call_deferred(id)
				return
			_active_toolbar_group_id = ""
			if not _active_tool_preset_id.is_empty():
				_exit_tool_preset_mode(c)
			_activate_tool_id(c, id)
			_sync_toolbar()


func _tell_layer(c: InkCanvas) -> void:
	if layers_popup == null or not layers_popup.visible:
		_assist.notify_user(str(c.get_active_layer()["name"]))


func _handle_pencil_double_tap(action: String) -> void:
	if action == "ignore":
		return
	var c := get_active_canvas()
	if c == null:
		return
	if action == "show_color_palette":
		if color_popup != null and color_popup.visible:
			_hide_all_popups()
			return
		var cidx := c.get_active_color_index()
		if cidx >= 0 and cidx < color_buttons.size():
			_on_color_button_pressed(cidx)
		return
	if action == "switch_previous":
		var target_tool := _prev_tool
		if target_tool == c.current_tool:
			target_tool = _prev_non_eraser_tool if c.current_tool == InkCanvas.Tool.ERASER else InkCanvas.Tool.ERASER
		_hide_all_popups()
		c._set_tool(target_tool)
		_sync_toolbar()
		return
	# Default: switch_eraser
	var is_eraser := (c.current_tool == InkCanvas.Tool.ERASER or c.current_tool == InkCanvas.Tool.LASSO_ERASER)
	var next_tool: InkCanvas.Tool = _prev_non_eraser_tool if is_eraser else InkCanvas.Tool.ERASER
	if not is_eraser:
		_prev_non_eraser_tool = c.current_tool
	_hide_all_popups()
	c._set_tool(next_tool)
	_sync_toolbar()


func _handle_ios_files_picked(tag: String, raw_paths: Variant) -> void:
	if not (raw_paths is Array) or (raw_paths as Array).is_empty():
		return
	var paths: Array = raw_paths as Array
	if tag == "import_profile":
		if not paths.is_empty():
			read_profile_file(paths[0])
		return
	if tag == "import_stickers":
		_import_stickers(PackedStringArray(paths))
		return
	if tag == "reference":
		_open_tool_window("reference")
		_tool_windows["reference"].take_reference(str(paths[0]))
		return
	if tag == "brush_texture":
		_use_texture_file(str(paths[0]))
		return
	if tag == "import_pdf_note":
		if notes_manager != null:
			notes_manager.import_picked_pdf_as_note(str(paths[0]))
		return
	var c := get_active_canvas()
	if c == null:
		return
	var image_paths := PackedStringArray()
	for p_var in paths:
		var p := str(p_var)
		if p.is_empty():
			continue
		var ext := p.get_extension().to_lower()
		if ext == "np":
			_import_np_as_new_note(p)
		elif tag == "insert_image":
			image_paths.append(p)
		elif tag == "insert_pdf":
			c.import_pdf_here(p)
		else:
			if ext == "pdf":
				c.import_pdf_here(p)
			elif ext in ["png", "jpg", "jpeg", "webp", "bmp", "gif"]:
				image_paths.append(p)
	if not image_paths.is_empty():
		c.import_image_files(image_paths, _insert_at if tag == "insert_image" else null)


var _scans := {}          # tag: [canvas, notebook, note], while the scanner is open
var _scan_count := 0


func scan_pages() -> void:
	var c := get_active_canvas()
	if c == null:
		return
	_scan_count += 1
	var tag := "scan_%d" % _scan_count
	_scans[tag] = [c, c.current_notebook, c.current_note]
	if IOSBridge.test_scan.is_valid():
		var got: Variant = IOSBridge.test_scan.call(tag)
		if got is Dictionary:
			_on_scan_done.call_deferred(got)
	elif not IOSBridge.open_scanner(tag):
		_scans.erase(tag)
		_say_about_scan("The scanner could not be opened")


## The pages go into the note they were scanned for, whatever is in front by now, or nowhere.
func _on_scan_done(ev: Dictionary) -> void:
	var tag := str(ev.get("tag", ""))
	if not _scans.has(tag):
		return
	var was: Array = _scans[tag]
	_scans.erase(tag)
	match str(ev.get("status", "")):
		"error":
			match str(ev.get("error", "")):
				"camera_denied", "camera_restricted": _say_about_scan("InkNotes may not use the camera. Allow it in Settings > InkNotes")
				"not_in_build": _say_about_scan("This build of the app can't scan yet")
				"unsupported": _say_about_scan("This device can't scan pages")
				_: _say_about_scan("Scanning failed")
		"ok":
			var raw: Variant = ev.get("paths", [])
			var paths := PackedStringArray()
			if raw is Array:
				for p: Variant in raw:
					paths.append(str(p))
			var c: InkCanvas = null
			var old: Variant = was[0]
			if is_instance_valid(old) and canvases.has(old) and old.current_notebook == was[1] and old.current_note == was[2]:
				c = old
			else:
				var idx := _find_open_tab(was[1], was[2])
				if idx != -1:
					c = canvases[idx]
			if c == null:
				_say_about_scan("Scan not added: “%s” was closed" % was[2])
			else:
				c.ensure_loaded_from_disk()
				var added := c.import_image_files(paths, null, true)
				var lost := paths.size() - added + int(ev.get("missing", 0))
				if c != get_active_canvas():
					c.save_notes(true)
					_say_about_scan("Scanned pages added to “%s”" % was[2])
				if lost > 0:
					_say_about_scan("%d of the scanned pages could not be added" % lost)
			# They are copied into the note by now.
			for p in paths:
				DirAccess.remove_absolute(p)


func _say_about_scan(text: String) -> void:
	if _assist != null:
		_assist.notify_user(text, "", Callable(), false, 4.5)


func _drop_entry_to_local_path(raw_entry: String) -> String:
	var s := raw_entry.strip_edges()
	if s.begins_with("file://"):
		var stripped := s.substr(7)
		if stripped.begins_with("localhost/"):
			stripped = stripped.substr(9)
		return stripped.uri_decode()
	return ProjectSettings.globalize_path(s)


func _on_workspace_files_dropped(files: PackedStringArray, override_gpos: Variant = null) -> void:
	if files.is_empty():
		return
	# Folders, or many notes at once, go into the notes browser.
	var many := PackedStringArray()
	var folder_in := false
	for raw_entry in files:
		var lp := _drop_entry_to_local_path(raw_entry)
		if DirAccess.dir_exists_absolute(lp):
			folder_in = true
			many.append(lp)
		elif lp.get_extension().to_lower() == "np" or (lp.get_extension().to_lower() == "pdf" and notes_manager != null and notes_manager.visible):
			many.append(lp)
	if notes_manager != null and (folder_in or many.size() > 1):
		import_many(many, notes_manager.selected_manager_notebook if notes_manager.visible else "")
		var rest := PackedStringArray()
		for raw_entry in files:
			if not many.has(_drop_entry_to_local_path(raw_entry)):
				rest.append(raw_entry)
		files = rest
		if files.is_empty():
			return
	var remaining := PackedStringArray()
	var imported_single_np := false
	var sticker_files := PackedStringArray()
	for raw_entry in files:
		var local_p := _drop_entry_to_local_path(raw_entry)
		if local_p.get_extension().to_lower() == "np" and FileAccess.file_exists(local_p):
			var is_bulk: bool = bool(_get_np_importer_script().is_bulk_np(local_p))
			_import_np_as_new_note(local_p)
			if not is_bulk:
				imported_single_np = true
		elif local_p.get_extension().to_lower() == "zip" and FileAccess.file_exists(local_p) and NoteExport.is_notes_zip(local_p):
			_import_notes_zip(local_p, "", local_p.get_file().get_basename())
		elif local_p.get_extension().to_lower() in ["wastickers", "stickers"] or (stamp_popup != null and stamp_popup.is_visible_in_tree() and FileAccess.file_exists(local_p) and stamp_popup.get_global_rect().has_point(get_viewport().get_mouse_position())):
			sticker_files.append(local_p)
		else:
			remaining.append(raw_entry)
	if not sticker_files.is_empty():
		_import_stickers(sticker_files)
	if imported_single_np and notes_manager != null and notes_manager.visible:
		notes_manager.close_manager()
	if remaining.is_empty():
		return
	var gpos: Vector2 = override_gpos if (override_gpos != null and override_gpos is Vector2) else get_viewport().get_mouse_position()
	var target: InkCanvas = null
	for c in canvases:
		if c.visible and c.get_global_rect().has_point(gpos):
			target = c
			break
	if target == null:
		target = get_active_canvas()
	if target == null:
		return
	var idx := canvases.find(target)
	if idx != -1 and idx != active_tab_idx:
		_activate_tab(idx)
	var drop_world: Vector2 = target.to_world(target.from_global(gpos)) if target.get_global_rect().has_point(gpos) else target.to_world(target.view_px * 0.5)
	target.handle_dropped_entries(remaining, drop_world)


var _one_press: Node


func _exit_tree() -> void:
	if is_instance_valid(_one_press):
		_one_press.queue_free()
	_save_workspace(true)
	if notes_manager != null:
		notes_manager.wait_pending_writes()
	InkCanvas.wait_all_detached_tasks()
	IOSBridge.shutdown()
	InkCanvas.clear_static_caches()
	UiIcons.clear_cache()
	NoteImage.clear_static_caches()
	NoteText.clear_static_caches()
	var LetGo: GDScript = load("res://let_go.gd")
	if LetGo.was_read("pdf_parts"):
		load("res://pdf_parts.gd").tidy(true)
	PDFImporter.clear_static_caches()
	if LetGo.was_read("pdf_dark"):
		load("res://pdf_dark.gd").tidy(true)
	Jobs.finish()
	LetGo.all()
	for sec_entry in _dropdown_sections:
		var margin: MarginContainer = sec_entry["margin"]
		if is_instance_valid(margin) and margin.get_parent() == null:
			margin.free()
	_dropdown_sections.clear()
	LetGo.waiting_nodes()


const ACTIVE_SLEEP_USEC := 1000


# While nothing is going on, windows are prepared one small step at a time, so that opening them
# later is instant.
## Scripts that are not needed to show a note. Reading all of them would make the start a good third longer.
const LATER := ["res://settings_pages.gd", "res://tool_settings_panel.gd", "res://tool_presets_panel.gd", "res://quick_menu.gd", "res://sticker_panel.gd", "res://outline_panel.gd",
	"res://layers_panel.gd", "res://tool_windows.gd", "res://brush_shelf.gd", "res://page_order.gd", "res://crop_view.gd", "res://pdf_dark.gd", "res://latex.gd", "res://math_edit.gd", "res://math_keys.gd", "res://math_card.gd", "res://note_export.gd", "res://versions_panel.gd"]
var _later: Array = []                   # keeps them


func _warm_up() -> void:
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().create_timer(1.2).timeout
	# What was not read at the start is read now, by another thread and one after the other.
	for file: String in LATER:
		if ResourceLoader.has_cached(file):
			_later.append(load(file))
			continue
		await _quiet_moment()
		if not is_inside_tree() or ResourceLoader.load_threaded_request(file) != OK:
			return
		while ResourceLoader.load_threaded_get_status(file) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			if not is_inside_tree():
				return
		_later.append(ResourceLoader.load_threaded_get(file))
	var steps: Array[Callable] = [
		func():
			if settings_popup == null:
				_setup_settings_popup()
				_style_lazy_popup(settings_popup),
		func():
			_ensure_tool_popup()
			_style_lazy_popup(tool_popup),
		func():
			var c := get_active_canvas()
			if c != null and c.current_tool == InkCanvas.Tool.PEN and not tool_popup.visible and _popup_mode == "":
				_show_tool_in_panel("pen"),
		_ensure_stamp_popup,
	]
	for s in steps:
		await _quiet_moment()
		if not is_inside_tree():
			return
		s.call()
	while _settings_pages != null and _settings_pages.next_todo() != "":
		await _quiet_moment()
		if not is_inside_tree():
			return
		_settings_pages.ensure(_settings_pages.next_todo())


# Returns when there was no input for a while, nothing is being drawn and no window is open.
func _quiet_moment() -> void:
	while is_inside_tree():
		await get_tree().create_timer(0.12).timeout
		var c := get_active_canvas()
		if Time.get_ticks_msec() - _last_activity_msec > 500 and not _any_popup_visible() and not _toolbar_edit_mode and not _is_app_paused \
				and c != null and c.live == null and not c.panning and c.active_touches.is_empty():
			return


# ---------------------------------------------------------------- Tooltips
#
# The engine builds a complete window for every tooltip, which can be felt when moving over a row
# of buttons. This is one label that is moved around. The texts below the mouse are
# taken off their controls until it moves on, so the engine finds nothing to show.

var _tip: PanelContainer
var _tip_label: Label
var _tip_style: StyleBoxFlat
var _tip_timer: Timer
var _tip_for: Control
var _tip_text := ""
var _tip_taken: Array = []              # [control, its text]


func _setup_tips() -> void:
	_tip_timer = Timer.new()
	_tip_timer.one_shot = true
	_tip_timer.timeout.connect(_show_tip)
	add_child(_tip_timer)
	_tip = PanelContainer.new()
	_tip.top_level = true
	_tip.visible = false
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	_tip_style = UiIcons.smooth_stylebox(StyleBoxFlat.new())
	_tip_style.content_margin_left = 9
	_tip_style.content_margin_right = 9
	_tip_style.content_margin_top = 5
	_tip_style.content_margin_bottom = 5
	_tip.add_theme_stylebox_override("panel", _tip_style)
	_tip_label = Label.new()
	_tip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_label.add_theme_font_size_override("font_size", 13)
	_tip.add_child(_tip_label)
	add_child(_tip)
	get_window().mouse_exited.connect(_hide_tip)


func _tip_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if not bool(workspace_settings.get("tooltips", true)):
			_tip_follow.call_deferred(false)
		elif event.button_mask == 0 and event.device != InputEvent.DEVICE_ID_EMULATION:
			_tip_follow.call_deferred(event.relative.length() > 5.0)
	elif event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch or event is InputEventScreenDrag:
		_hide_tip()


# After the mouse has moved and it is known what lies below it now.
func _tip_follow(far: bool) -> void:
	var now := get_viewport().gui_get_hovered_control()
	if now != _tip_for or (now != null and now.tooltip_text != ""):
		var reading := _tip.visible
		_hide_tip()
		_tip_for = now
		_take_tip(now)
		if _tip_text != "" and bool(workspace_settings.get("tooltips", true)):
			_tip_timer.start(0.12 if reading else Tuning.tip_delay)
	elif far and not _tip_timer.is_stopped():
		_tip_timer.start(maxf(_tip_timer.time_left, 0.3))


func _take_tip(n: Control) -> void:
	while n != null:
		if n.tooltip_text != "":
			if _tip_text == "":
				_tip_text = n.tooltip_text
			_tip_taken.append([n, n.tooltip_text])
			n.tooltip_text = ""
		if n.mouse_filter == Control.MOUSE_FILTER_STOP or n.top_level:
			return
		n = n.get_parent_control()


func _hide_tip() -> void:
	_tip_timer.stop()
	_tip.visible = false
	_tip_for = null
	_tip_text = ""
	for t in _tip_taken:
		if is_instance_valid(t[0]) and t[0].tooltip_text == "":
			t[0].tooltip_text = t[1]
	_tip_taken.clear()


func _show_tip() -> void:
	if not is_instance_valid(_tip_for) or not _tip_for.is_visible_in_tree():
		_hide_tip()
		return
	var pal := _get_active_theme_def()
	_tip_style.bg_color = Color(pal["hud_bg"], 1.0)
	_tip_style.border_color = pal["border"]
	_tip_style.set_border_width_all(maxi(1, mini(2, int(pal.get("border_w", 1)))))
	_tip_style.set_corner_radius_all(mini(8, int(pal.get("btn_radius", 6))))
	_tip_label.add_theme_color_override("font_color", pal["text"])
	_tip_label.text = _tip_text
	var wide := _tip_label.get_theme_font("font").get_multiline_string_size(_tip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wide > 360.0 else TextServer.AUTOWRAP_OFF
	_tip_label.custom_minimum_size.x = 360.0 if wide > 360.0 else 0.0
	_tip.visible = true
	_tip.reset_size()
	var room := get_viewport_rect().size
	var m := get_global_mouse_position()
	var at := m + Vector2(12, 20)
	if at.y + _tip.size.y > room.y - 6.0:
		at.y = m.y - _tip.size.y - 10.0
	_tip.global_position = at.clamp(Vector2(6, 6), (room - _tip.size - Vector2(6, 6)).max(Vector2(6, 6)))


# Skies and the like go on while somebody is at work, and come to rest a little after the last touch: a window that is
# drawn again and again for nobody costs a tablet hours of battery.
const SKY_RESTS := 20000
const SKY_STEP := 1.0 / 24.0
var _sky_timer: Timer
var _sky_moves := false


func _wake_sky() -> void:
	if _sky_timer == null:
		if not is_inside_tree():
			return
		_sky_timer = Timer.new()
		_sky_timer.wait_time = SKY_STEP
		_sky_timer.timeout.connect(_move_sky)
		add_child(_sky_timer)
	if _sky_timer.is_stopped():
		_sky_timer.start()


func _move_sky() -> void:
	var fx := _page_fx.material as ShaderMaterial if _page_fx != null and _page_fx.visible else null
	if fx != null and not fx.get_meta("moves", false):
		fx = null
	var left := SKY_RESTS - (Time.get_ticks_msec() - _last_activity_msec)
	if left <= 0 or _is_app_paused or _is_app_unfocused or not (_sky_moves or fx != null) or notes_manager != null and notes_manager.visible:
		_sky_timer.stop()
		return
	Stage.sky_now += SKY_STEP * minf(1.0, left / 3000.0)       # it slows down before it stops
	if _sky_moves:
		for m: ShaderMaterial in [_sky.material, _page_edge.material]:
			if m != null:
				m.set_shader_parameter("now", Stage.sky_now)
	if fx != null:
		fx.set_shader_parameter("now", Stage.sky_now)


func _note_user_activity() -> void:
	_last_activity_msec = Time.get_ticks_msec()
	_wake_sky()
	_touched_msec = _last_activity_msec
	if not _is_app_unfocused and not _is_app_paused and not _is_power_idle and not _power_needs_restore:
		return
	var is_ios := (OS.get_name() == "iOS")
	var is_mobile := is_ios or (OS.get_name() == "Android")
	var need_restore := _power_needs_restore
	if _is_app_unfocused and (is_mobile or DisplayServer.get_name() == "headless" or DisplayServer.window_is_focused()):
		_is_app_unfocused = false
		for c in canvases:
			if is_instance_valid(c) and c.visible:
				c.set_background_throttled(false)
		need_restore = true
	if _is_power_idle or _is_app_paused:
		_is_power_idle = false
		_is_app_paused = false
		need_restore = true
	if need_restore:
		_power_needs_restore = false
		_apply_active_fps_and_sleep()


func _apply_active_fps_and_sleep() -> void:
	var os_name := OS.get_name()
	var is_ios := (os_name == "iOS")
	var is_mobile := is_ios or (os_name == "Android")
	var vs := bool(workspace_settings.get("vsync_enabled", true))
	var fps_cap := clampi(int(workspace_settings.get("max_fps_cap", 0)), 0, 240)
	if is_mobile:
		OS.low_processor_usage_mode = true
		# On iOS let CADisplayLink / ProMotion pace frames directly without extra usleep jitter.
		OS.low_processor_usage_mode_sleep_usec = 0 if is_ios else ACTIVE_SLEEP_USEC
	elif vs or fps_cap > 0:
		# Disable low_processor_usage_mode while active on desktop so Wayland/VSync hovers stay instant.
		OS.low_processor_usage_mode = false
		OS.low_processor_usage_mode_sleep_usec = ACTIVE_SLEEP_USEC
	else:
		OS.low_processor_usage_mode = true
		OS.low_processor_usage_mode_sleep_usec = ACTIVE_SLEEP_USEC
	Engine.max_fps = fps_cap
	_power_needs_restore = false


func _apply_vsync_setting() -> void:
	var os_name := OS.get_name()
	if DisplayServer.get_name() == "headless" or os_name == "iOS" or os_name == "Android":
		return
	var vs := bool(workspace_settings.get("vsync_enabled", true))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vs else DisplayServer.VSYNC_DISABLED)


const SAVE_ANYWAY := 45000

# Autosave once the pen has rested for a moment. Slow writes (big note, slow storage)
# space themselves out so saving never takes more than a few percent of the time.
func _autosave_tick() -> void:
	if notes_manager == null:
		return
	var now := Time.get_ticks_msec()
	if _is_app_paused:
		return
	var saves := bool(workspace_settings.get("autosave_enabled", true))
	var rests := now - _last_activity_msec >= Tuning.save_rest * 1000.0
	var gap := maxi(int(Tuning.save_gap * 1000.0), mini(notes_manager.last_note_write_msec * 25, 180000))
	for c in canvases:
		if is_instance_valid(c) and c.visible and now - _last_activity_msec >= 3500 and not _is_app_unfocused and Handwriting.wanted:
			c.read_handwriting()
		# Who writes on and on without ever pausing that long is saved between two strokes.
		if saves and is_instance_valid(c) and c.visible and now - c._last_autosave_msec >= (gap if rests else maxi(gap, SAVE_ANYWAY)):
			c.autosave()


# While nobody touches the app, the handwriting of older notes is read as well, one note after the other.
func _read_older_notes() -> void:
	if notes_manager == null or _is_app_paused or _is_app_unfocused or not Handwriting.can() or not Handwriting.wanted:
		return
	var since := Time.get_ticks_msec() - _last_activity_msec
	if since < 8000 or Handwriting.busy() or Time.get_ticks_msec() < _older_rest:
		return
	var open_ones := {}
	for c in canvases:
		if is_instance_valid(c):
			open_ones[notes_manager.get_note_path(c.current_notebook, c.current_note)] = true
			if c._ink_reading:
				return
	if _older_notes.is_empty():
		_older_notes = notes_manager.get_all_notes().map(func(n: Dictionary) -> Array: return [n["path"], int(n["modified_at"])])
	var touched := _last_activity_msec
	var me: WeakRef = weakref(self)
	if not Handwriting.read_another(_older_notes.filter(func(n: Array) -> bool: return not open_ones.has(n[0])), func() -> bool:
		var w: Variant = me.get_ref()
		return w != null and w._last_activity_msec == touched and not w._is_app_paused
	, notes_manager.forget_text_of):
		_older_notes = []
		_older_rest = Time.get_ticks_msec() + 600000   # all done: looks for new ones in ten minutes


const Handwriting := preload("res://handwriting.gd")
var _older_notes: Array = []
var _older_rest := 0


## Whether handwriting is read and searched
func set_read_ink(on: bool) -> void:
	workspace_settings["read_ink"] = on
	Handwriting.wanted = on
	if notes_manager != null:
		notes_manager.forget_all_texts()


func _update_power_state() -> void:
	Handwriting.wanted = bool(workspace_settings.get("read_ink", true))
	_autosave_tick()
	_read_older_notes()
	var is_ios := (OS.get_name() == "iOS")
	var is_mobile := is_ios or (OS.get_name() == "Android")
	if is_ios:
		# iOS suspends backgrounded apps automatically and ProMotion CADisplayLink
		# handles idle refresh rate natively; mutating max_fps/sleep_usec traps iPad at low FPS.
		if _is_app_unfocused:
			_is_app_unfocused = false
			for c in canvases:
				if is_instance_valid(c):
					c.set_background_throttled(false)
		_is_power_idle = false
		if not _is_app_paused:
			_apply_active_fps_and_sleep()
		return
	if _is_app_unfocused and DisplayServer.get_name() != "headless" and DisplayServer.window_is_focused():
		_is_app_unfocused = false
		for c in canvases:
			if is_instance_valid(c):
				c.set_background_throttled(false)
	if _is_app_paused:
		OS.low_processor_usage_mode = true
		OS.low_processor_usage_mode_sleep_usec = 100000
		Engine.max_fps = 5
		_power_needs_restore = true
		return
	if _is_app_unfocused:
		OS.low_processor_usage_mode = true
		OS.low_processor_usage_mode_sleep_usec = 33000
		Engine.max_fps = clampi(int(workspace_settings.get("max_fps_cap", 0)), 0, 240)
		_power_needs_restore = true
		return
	var any_busy := false
	for c in canvases:
		if is_instance_valid(c) and c.visible and (
			c.is_processing()
			or c.live != null
			or c.panning
			or c.live_erasing
			or c.line_active
			or c.lasso_active
			or c.selection_drag_mode != 0
			or c.vspace_active
			or c.screenshot_drag_active
			or c.drag_duplicate_active
			or not c.active_touches.is_empty()
		):
			any_busy = true
			break
	var idle_saver := bool(workspace_settings.get("battery_saver_idle", true))
	var idle_ms := Time.get_ticks_msec() - _last_activity_msec
	var idle_threshold_ms := int(Tuning.idle_after * 1000.0) if Tuning.idle_after > 0.0 else (8000 if is_mobile else 2500)
	if idle_saver and not any_busy and idle_ms >= idle_threshold_ms:
		_is_power_idle = true
		var idle_hz := clampi(int(workspace_settings.get("idle_fps_limit", 20)), 10, 60)
		OS.low_processor_usage_mode = true
		OS.low_processor_usage_mode_sleep_usec = clampi(roundi(1000000.0 / float(idle_hz)), 12000, 30000)
		Engine.max_fps = clampi(int(workspace_settings.get("max_fps_cap", 0)), 0, 240)
		_power_needs_restore = true
	elif _is_power_idle or _power_needs_restore:
		_is_power_idle = false
		_apply_active_fps_and_sleep()


func _spare_memory(tight: bool) -> void:
	for c in canvases:
		if is_instance_valid(c):
			c.spare_memory(tight)
	if notes_manager != null and not notes_manager.visible:
		notes_manager.drop_hidden_previews()
	if tight:
		InkSheet.clear_cache()
		PdfText.forget()
		if ResourceLoader.has_cached("res://math_reader.gd"):
			InkCanvas.MathReader.forget()


func _notification(what: int) -> void:
	var is_ios := (OS.get_name() == "iOS")
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		StudyLog.save()
		var writes_running := false
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
			# Still running, just not focused: no need to freeze the app while saving.
			for c in canvases:
				if not is_instance_valid(c) or c._is_disposed or not c.is_inside_tree():
					continue
				if c._is_editing_text():
					c.autosave()   # leaves the text open, for instance to copy something from another app
				elif c._is_content_dirty():
					c.save_notes(true)
					writes_running = true
			_save_workspace(false)
		else:
			for c in canvases:
				if is_instance_valid(c) and not c._is_disposed:
					c.cancel_all_active_inputs()   # first, so that a stroke just being drawn is saved too
					c.leave_typing()
			_save_workspace(true)
			if notes_manager != null:
				notes_manager.wait_pending_writes()
		if what == NOTIFICATION_APPLICATION_PAUSED:
			_is_app_paused = true
			if not is_ios:
				_is_app_unfocused = true
				_update_power_state()
			for c in canvases:
				if is_instance_valid(c):
					c.cancel_all_active_inputs()
					c.set_background_throttled(true)
			_spare_memory(false)   # the system closes large apps in the background first
			if webdav_sync != null and webdav_sync.is_enabled():
				IOSBridge.begin_background_task()
				webdav_sync.start_sync(false)
		elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
			if not is_ios:
				_is_app_unfocused = true
				_update_power_state()
			# With writes still running, the sync starts by itself once they are done.
			if webdav_sync != null and webdav_sync.is_enabled() and not writes_running:
				IOSBridge.begin_background_task()
				webdav_sync.start_sync(false)
	elif what == NOTIFICATION_OS_MEMORY_WARNING:
		_spare_memory(true)
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		IOSBridge.on_app_resumed()
		if what == NOTIFICATION_APPLICATION_RESUMED:
			_sync_ios_status_bar.call_deferred(true)
		_is_app_paused = false
		_is_app_unfocused = false
		_is_power_idle = false
		for c in canvases:
			if is_instance_valid(c):
				c.cancel_all_active_inputs()
				if c.visible:
					c.set_background_throttled(false)
					if what == NOTIFICATION_APPLICATION_RESUMED:
						c.recover_pdf_rendering_after_resume()
						c.take_up_typing()
		_apply_active_fps_and_sleep()
		_note_user_activity()
		_update_power_state()
		if webdav_sync != null and webdav_sync.is_enabled() and webdav_sync.get_ms_since_last_sync() >= 15000:
			webdav_sync.start_sync(false)


# ---------------------------------------------------------------- UI Styling Helpers

func _make_hud_style(radius: int = 10, pad_h: int = 8, pad_v: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.12, 0.14, 0.18, 0.94)
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.border_width_left = 1
	s.border_width_top = 1
	s.border_width_right = 1
	s.border_width_bottom = 1
	s.border_color = Color(1, 1, 1, 0.14)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	var sm := UiIcons.smooth_stylebox(s)
	_hud_styles.append(sm)
	if is_node_ready():
		# Windows made later get the look of the theme at once, not with its next change.
		var pal := _get_active_theme_def()
		_restyle_hud_box(sm, pal.get("win_bg", pal["hud_bg"]), pal["border"], int(pal.get("border_w", 1)), int(pal.get("hud_radius", 10)), int(pal.get("shadow_size", 0)), pal.get("shadow_offset", Vector2.ZERO), pal.get("shadow_color", Color(0, 0, 0, 0)))
	return sm


# ---------------------------------------------------------------- Setup UI

func _setup_ui() -> void:
	_sky = ColorRect.new()
	_sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky.visible = false
	add_child(_sky)
	var vbox := BoxContainer.new()
	vbox.vertical = true
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 0)
	add_child(vbox)
	_root_box = vbox

	# --- Slim Custom Tab Bar (Supports N open notes, Rename, Close X, Drag to Split) ---
	tab_panel = PanelContainer.new()
	var tp_style := StyleBoxFlat.new()
	tp_style.bg_color = Color(0.10, 0.12, 0.15, 0.98)
	tp_style.content_margin_left = 8
	tp_style.content_margin_right = 8
	tp_style.content_margin_top = 4
	tp_style.content_margin_bottom = 4
	_tab_panel_style = tp_style
	tab_panel.add_theme_stylebox_override("panel", tp_style)
	tab_panel.draw.connect(func():
		if tabs_at == "top":
			UiThemes.paint_bar(tab_panel, _get_active_theme_def())
		elif tabs_at in ["floating_top", "floating_bottom", "strip_ribbon"]:
			Stage.paint_rail(tab_panel, _frame_pal(), tabs_at)
		elif bool(workspace_settings.get("theme_decorations", true)):
			Stage.paint_rail(tab_panel, _frame_pal(), tabs_at)
	)
	tab_panel.gui_input.connect(func(ev: InputEvent): _on_tabbar_empty_gui_input(ev, false))
	vbox.add_child(tab_panel)

	tab_bar_row = BoxContainer.new()
	tab_bar_row.add_theme_constant_override("separation", 8)
	tab_bar_row.gui_input.connect(func(ev: InputEvent): _on_tabbar_empty_gui_input(ev, false))
	tab_panel.add_child(tab_bar_row)

	tab_center_box = BoxContainer.new()
	tab_center_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_center_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tab_center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_center_box.add_theme_constant_override("separation", 6)
	tab_center_box.gui_input.connect(func(ev: InputEvent): _on_tabbar_empty_gui_input(ev, false))
	tab_bar_row.add_child(tab_center_box)

	tab_scroll = ScrollContainer.new()
	tab_scroll.set_meta("own_scroll", true)
	tab_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_scroll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	tab_scroll.custom_minimum_size = Vector2(0, _get_tab_scroll_height())
	tab_scroll.gui_input.connect(func(ev: InputEvent): _on_tabbar_empty_gui_input(ev, true))
	# Only cut off at the sides, and there a little late: shadows and outlines may reach into the space above and below.
	tab_scroll.draw.connect(func(): RenderingServer.canvas_item_set_custom_rect(tab_scroll.get_canvas_item(), true, Rect2(-6.0, -24.0, tab_scroll.size.x + 12.0, tab_scroll.size.y + 48.0) if tabs_at in ["top", "bottom", "floating_top", "floating_bottom", "strip_ribbon"] else Rect2(-16.0, -4.0, tab_scroll.size.x + 32.0, tab_scroll.size.y + 8.0)))
	tab_center_box.add_child(tab_scroll)

	tab_strip = BoxContainer.new()
	tab_strip.add_theme_constant_override("separation", 8)
	tab_strip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_scroll.add_child(tab_strip)

	btn_new_tab = Button.new()
	btn_new_tab.text = "+"
	btn_new_tab.focus_mode = Control.FOCUS_NONE
	btn_new_tab.custom_minimum_size = Vector2(38, 36)
	btn_new_tab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn_new_tab.tooltip_text = "Open New Note Tab"
	btn_new_tab.pressed.connect(_on_new_tab_pressed)
	tab_center_box.add_child(btn_new_tab)

	_tab_hold_timer = Timer.new()
	_tab_hold_timer.one_shot = true
	_tab_hold_timer.wait_time = clampf(float(workspace_settings.get("tab_hold_delay", 0.25)), 0.10, 0.60)
	_tab_hold_timer.timeout.connect(_on_tab_hold_timeout)
	add_child(_tab_hold_timer)

	_grip_hold_timer = Timer.new()
	_grip_hold_timer.one_shot = true
	_grip_hold_timer.wait_time = 0.42
	_grip_hold_timer.timeout.connect(func():
		if _grip_pending_drag:
			_grip_pending_drag = false
			_open_toolbar_settings_popup()
	)
	add_child(_grip_hold_timer)

	_tabbar_hold_timer = Timer.new()
	_tabbar_hold_timer.one_shot = true
	_tabbar_hold_timer.wait_time = 0.42
	_tabbar_hold_timer.timeout.connect(func():
		if _tabbar_hold_active:
			_tabbar_hold_active = false
			_tab_bar_scrolling = false
			_tab_drag_idx = -1
			_open_tabbar_settings_popup(_tabbar_hold_pos)
	)
	add_child(_tabbar_hold_timer)


	_color_bar_hold_timer = Timer.new()
	_color_bar_hold_timer.one_shot = true
	_color_bar_hold_timer.wait_time = 0.40
	_color_bar_hold_timer.timeout.connect(_on_color_bar_hold_timeout)
	add_child(_color_bar_hold_timer)

	_tab_drop_indicator = ColorRect.new()
	_tab_drop_indicator.color = Color(0.35, 0.72, 1.0, 0.95)
	_tab_drop_indicator.size = Vector2(3, 34)
	_tab_drop_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_drop_indicator.top_level = true
	_tab_drop_indicator.visible = false
	add_child(_tab_drop_indicator)

	# --- Canvas Area + Floating HUD Overlay ---
	_stage = Control.new()
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.clip_contents = true
	_stage.draw.connect(func(): Stage.paint_frame(_stage, _frame_pal(), Rect2(canvas_area.position, canvas_area.size)))
	_stage.resized.connect(_layout_stage)
	_stage.gui_input.connect(_on_frame_input)
	vbox.add_child(_stage)
	_frame_live = Control.new()
	_frame_live.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame_live.draw.connect(func(): Stage.paint_live(_frame_live, _frame_pal(), Rect2(canvas_area.position, canvas_area.size)))
	_stage.add_child(_frame_live)
	_sounds = UiSounds.new()
	add_child(_sounds)
	canvas_area = Control.new()
	canvas_area.clip_contents = true
	canvas_area.resized.connect(_on_canvas_area_resized)
	_stage.add_child(canvas_area)

	split_container = SplitContainer.new()
	split_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	split_container.drag_started.connect(_on_split_drag_started)
	split_container.dragged.connect(_on_split_dragged)
	split_container.drag_ended.connect(_on_split_drag_ended)
	canvas_area.add_child(split_container)
	_page_fx = ColorRect.new()
	_page_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page_fx.visible = false
	_page_fx.resized.connect(func(): PageEffects.fit(_page_fx))
	canvas_area.add_child(_page_fx)
	_page_edge = Control.new()
	_page_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page_edge.draw.connect(_draw_page_edge)
	canvas_area.add_child(_page_edge)
	# What hangs over the page has colors of its own, also where the corners show the sky.
	_page_front = Control.new()
	_page_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page_front.draw.connect(func():
		if canvas_area.size != _stage.size:
			Stage.paint_front(_page_front, _frame_pal())
	)
	_page_edge.draw.connect(_page_front.queue_redraw)
	_page_edge.add_child(_page_front)
	PageEffects.on_pause = _sync_page_effect
	_trail = PenTrail.new()
	_trail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas_area.add_child(_trail)
	split_container.sort_children.connect(func(): _place_split_grip.call_deferred())
	split_container.resized.connect(func():
		if _split_part > 0.0 and current_mode == ViewMode.SPLIT and not _split_dragging:
			_restore_split_offset.call_deferred()
	)

	notes_manager = NotesManager.new()
	notes_manager.note_opened.connect(_on_note_opened_from_manager)
	notes_manager.new_note_created.connect(_on_new_note_from_manager)
	notes_manager.pdf_note_imported.connect(_on_pdf_note_imported)
	notes_manager.note_renamed.connect(_on_note_renamed_in_manager)
	notes_manager.note_deleted.connect(_on_note_deleted_in_manager)
	notes_manager.note_moved.connect(_on_note_moved_in_manager)
	notes_manager.folder_moved.connect(_on_folder_moved_in_manager)
	notes_manager.folder_deleted.connect(_on_folder_deleted_in_manager)
	notes_manager.folder_colors_changed.connect(_rebuild_tabs_ui)
	notes_manager.local_files_changed.connect(_on_local_files_changed_for_sync)
	notes_manager.note_write_failed.connect(_on_note_write_failed)
	notes_manager.sync_requested.connect(func(): _trigger_manual_sync())
	notes_manager.backup_requested.connect(_start_backup_all_notes)
	notes_manager.export_requested.connect(_ask_export)
	notes_manager.versions_requested.connect(show_versions)
	notes_manager.beside_requested.connect(open_beside)
	notes_manager.visibility_changed.connect(_sync_ios_status_bar)
	var clock := Timer.new()
	clock.wait_time = 5.0
	clock.autostart = true
	clock.timeout.connect(_note_time)
	add_child(clock)
	get_tree().create_timer(4.0).timeout.connect(_offer_tour)
	notes_manager.zip_import_requested.connect(_import_notes_zip)
	notes_manager.many_requested.connect(import_many)
	notes_manager.settings_requested.connect(func(): open_settings_at("Notes Browser", ""))
	notes_manager.on_escape = func() -> bool:
		var shown: bool = settings_popup != null and settings_popup.visible
		if shown:
			_hide_all_popups()
		return shown
	notes_manager.visibility_changed.connect(func():
		if not notes_manager.visible and settings_popup != null and _over_browser != null and settings_popup.get_parent() == _over_browser:
			_hide_all_popups()
			settings_popup.visible = false
			settings_popup.reparent(canvas_area, false)
	)
	add_child(notes_manager)

	# --- Floating HUD Menus ---
	_setup_top_left_menu()
	_setup_top_right_menu()
	_setup_floating_toolbox()

	# Drop-zone & Split-collapse overlay
	split_drop_overlay = Control.new()
	split_drop_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	split_drop_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	split_drop_overlay.draw.connect(_draw_split_drop_overlay)
	canvas_area.add_child(split_drop_overlay)

	_theme_canvas_badge = PanelContainer.new()
	_theme_canvas_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_theme_canvas_badge_style = UiIcons.smooth_stylebox(StyleBoxFlat.new())
	_theme_canvas_badge_style.content_margin_left = 8
	_theme_canvas_badge_style.content_margin_right = 8
	_theme_canvas_badge_style.content_margin_top = 4
	_theme_canvas_badge_style.content_margin_bottom = 4
	_theme_canvas_badge.add_theme_stylebox_override("panel", _theme_canvas_badge_style)
	_theme_canvas_badge_box = VBoxContainer.new()
	_theme_canvas_badge_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_theme_canvas_badge_box.add_theme_constant_override("separation", 3)
	_theme_canvas_badge.add_child(_theme_canvas_badge_box)
	_theme_canvas_badge.visible = false
	canvas_area.add_child(_theme_canvas_badge)
	_setup_assist()
	call_deferred("_layout_floating_hud")


# ---------------------------------------------------------------- On-page helpers

const FIXED_KEYS := [["F11", "Fullscreen"], ["Space+drag", "Move the page"], ["Arrows", "Scroll, or nudge the selection"], ["PgUp / PgDn", "Scroll one screen"], ["Esc", "Clear selection"], ["Shift", "Straight lines and even shapes"]]
const Keymap := preload("res://keymap.gd")
const WorkspaceAssist := preload("res://workspace_assist.gd")
const Motion := preload("res://motion.gd")
const TouchScroll := preload("res://touch_scroll.gd")
var _assist: WorkspaceAssist


func _setup_assist() -> void:
	_setup_busy.call_deferred()
	_assist = WorkspaceAssist.new()
	_assist.panel_style = _make_hud_style(10, 12, 6)
	_assist.zoom_shown = bool(workspace_settings.get("show_zoom", false))
	canvas_area.add_child(_assist)
	_assist.straighten_requested.connect(func():
		var tc := get_active_canvas()
		if tc != null:
			tc.animate_turn(0.0)
	)
	_assist.zoom_reset_requested.connect(func():
		var c := get_active_canvas()
		if c != null:
			c.set_zoom_centered(1.0)
	)
	_assist.back_to_content_requested.connect(func():
		var c := get_active_canvas()
		if c != null:
			c.go_to_nearest_content()
	)


var _bars_faded := false


# The bars get out of the way as long as something is being drawn.
func _on_pen_down(on: bool) -> void:
	if on:
		set_process(true)
	if on == _bars_faded or (on and Tuning.bars_alpha > 0.99):
		return
	_bars_faded = on
	for bar: Control in [floating_toolbox, tab_panel, top_left_menu, top_right_menu]:
		if bar == null:
			continue
		var was: Variant = bar.get_meta("fade") if bar.has_meta("fade") else null
		if was is Tween and was.is_valid():
			was.kill()
		var t := bar.create_tween()
		bar.set_meta("fade", t)
		if not on:
			t.tween_interval(0.35)
		t.tween_property(bar, "modulate:a", Tuning.bars_alpha if on else 1.0, 0.12 if on else 0.25)


func _connect_canvas_assist(c: InkCanvas) -> void:
	c.history_changed.connect(_sync_history_buttons)
	c.zoom_shown.connect(func(z: float):
		if c == get_active_canvas():
			_assist.show_zoom(z)
	)
	c.off_content_changed.connect(func(off: bool):
		if c == get_active_canvas():
			_assist.set_off_content(off)
	)
	c.menu_edit_requested.connect(edit_page_menu)
	c.gesture_requested.connect(func(a: String, lp: Vector2): _run_gesture(a, c, lp))
	c.turned_changed.connect(func(a: float):
		if c == get_active_canvas():
			_assist.show_turn(a)
	)
	c.finger_dragged.connect(func(what: String, phase: int, px: float, lp: Vector2): _on_finger_drag(c, what, phase, px, lp))
	c.pen_down.connect(_on_pen_down)
	c.tool_done.connect(func(what: String) -> void:
		if Tuning.now("back_" + what) > 0.5 and _prev_tool != c.current_tool:
			_run_pencil_action.call_deferred("switch_previous", Vector2.ZERO))
	c.quick_menu_requested.connect(func(lp: Vector2): _toggle_quick_menu(c.glass_global(lp)))
	c.shortcut_help_requested.connect(func(): _toggle_shortcut_sheet())
	c.tab_step_requested.connect(func(dir: int):
		if canvases.size() > 1:
			_activate_tab.call_deferred(posmod(active_tab_idx + dir, canvases.size()))
	)
	c.tab_close_requested.connect(func():
		_close_tab.call_deferred(canvases.find(c))
	)


func _toggle_shortcut_sheet() -> void:
	_hide_all_popups()
	var list := []
	for g: Array in Keymap.GROUPS:
		var rows := []
		for a: Array in g[1]:
			if not Keymap.allows_action(str(a[0]), app_mode()):
				continue
			var t := Keymap.keys_of(a[0])
			if t != "":
				rows.append([t, a[1]])
		list.append([g[0], rows])
	for pr in _get_tool_presets():
		if pr is Dictionary and Keymap.keys_of("preset:" + str(pr.get("id", ""))) != "":
			list[1][1].append([Keymap.keys_of("preset:" + str(pr["id"])), str(pr.get("name", ""))])
	list[0][1].append(["1 - 9", "Pick a color"])
	list[3][1].append_array(FIXED_KEYS)
	_assist.close_sheet_quietly()
	_assist.toggle_sheet(list)


# Something chosen with the keyboard.
func _on_shortcut_action(id: String, c: InkCanvas) -> void:
	match id:
		"last_tool": _run_pencil_action("switch_previous", c.glass_global(c.cursor_pos))
		"dark": _run_gesture("dark", c, c.cursor_pos)
		_:
			if id.begins_with("preset:"):
				if _find_tool_preset(id.substr(7)) is Dictionary:
					_hide_all_popups()
					_activate_tool_preset(id.substr(7))
			else:
				_quick_at = c.glass_global(c.cursor_pos)
				_on_quick_action(id)


# Fades a button that has nothing to do right now. In themes with solid buttons only the icon
# fades, or the shadow behind would show through and turn them gray.
func _dim_button(b: Button, on: bool, full := 1.0) -> void:
	if b == null:
		return
	if str(_get_active_theme_def().get("btn_style", "")) == "pop":
		b.modulate.a = 1.0
		for cn in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
			b.add_theme_color_override(cn, Color(1, 1, 1, 1.0 if on else 0.28))
	else:
		# What is disabled is already paler by itself.
		b.modulate.a = full if on else (0.8 if b.disabled else 0.35)
		for cn in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
			b.remove_theme_color_override(cn)


func _sync_history_buttons() -> void:
	var c := get_active_canvas()
	if btn_undo != null:
		_dim_button(btn_undo, c != null and c.can_undo())
	for eid in ["undo", "redo"]:
		if c != null and _extra_tool_btns.has(eid):
			_dim_button(_extra_tool_btns[eid], not (c.undo_stack if eid == "undo" else c.redo_stack).is_empty(), 0.85)
	if btn_redo != null:
		_dim_button(btn_redo, c != null and c.can_redo())


func _on_note_write_failed(note_path: String) -> void:
	for c in canvases:
		if is_instance_valid(c) and notes_manager.get_note_path(c.current_notebook, c.current_note) == note_path:
			c.mark_content_dirty()
	_assist.notify_user("Not saved: %s" % note_path.get_file().get_basename(), "Try Again", func():
		for c in canvases:
			if is_instance_valid(c) and c._is_content_dirty():
				c.save_notes(true)
	, true)


func _setup_top_left_menu() -> void:
	_top_menu_style_floating = _make_hud_style(10, 8, 5)
	_top_menu_style_docked = StyleBoxEmpty.new()
	top_left_menu = PanelContainer.new()
	top_left_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	top_left_menu.position = Vector2(12, 12)
	top_left_menu.add_theme_stylebox_override("panel", _top_menu_style_floating)
	canvas_area.add_child(top_left_menu)

	var h := BoxContainer.new()
	h.vertical = false
	h.add_theme_constant_override("separation", 4)
	top_left_menu.add_child(h)

	btn_back_notes = Button.new()
	UiIcons.apply_button_icon(btn_back_notes, "arrow_left", 18.0)
	btn_back_notes.custom_minimum_size = Vector2(32, 30)
	btn_back_notes.focus_mode = Control.FOCUS_NONE
	btn_back_notes.tooltip_text = "All Notes (Ctrl+O)"
	btn_back_notes.pressed.connect(func():
		_hide_all_popups()
		_on_open_manager_pressed()
	)
	h.add_child(btn_back_notes)

	h.add_child(VSeparator.new())

	btn_undo = Button.new()
	UiIcons.apply_button_icon(btn_undo, "undo", 18.0)
	btn_undo.custom_minimum_size = Vector2(32, 30)
	btn_undo.focus_mode = Control.FOCUS_NONE
	btn_undo.tooltip_text = "Undo (Ctrl+Z)"
	btn_undo.pressed.connect(func():
		var c := get_active_canvas()
		if c != null:
			c.undo()
	)
	h.add_child(btn_undo)

	btn_redo = Button.new()
	UiIcons.apply_button_icon(btn_redo, "redo", 18.0)
	btn_redo.custom_minimum_size = Vector2(32, 30)
	btn_redo.focus_mode = Control.FOCUS_NONE
	btn_redo.tooltip_text = "Redo (Ctrl+Y)"
	btn_redo.pressed.connect(func():
		var c := get_active_canvas()
		if c != null:
			c.redo()
	)
	h.add_child(btn_redo)

	h.add_child(VSeparator.new())

	btn_finger_draw = Button.new()
	UiIcons.apply_button_icon(btn_finger_draw, "finger_draw", 18.0)
	btn_finger_draw.custom_minimum_size = Vector2(32, 30)
	btn_finger_draw.focus_mode = Control.FOCUS_NONE
	btn_finger_draw.tooltip_text = "Draw with Finger"
	btn_finger_draw.pressed.connect(func():
		var next_val := not bool(workspace_settings.get("finger_draw_mode", false))
		workspace_settings["finger_draw_mode"] = next_val
		_apply_global_setting("finger_draw_mode", next_val)
		_sync_toolbar()
	)
	h.add_child(btn_finger_draw)


func _setup_top_right_menu() -> void:
	top_right_menu = PanelContainer.new()
	top_right_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	top_right_menu.add_theme_stylebox_override("panel", _top_menu_style_floating if _top_menu_style_floating != null else _make_hud_style(10, 8, 5))
	canvas_area.add_child(top_right_menu)

	var h := BoxContainer.new()
	h.vertical = false
	h.add_theme_constant_override("separation", 4)
	top_right_menu.add_child(h)

	pdf_page_box = HBoxContainer.new()
	pdf_page_box.add_theme_constant_override("separation", 3)
	pdf_page_box.visible = false
	h.add_child(pdf_page_box)

	edit_pdf_page = LineEdit.new()
	edit_pdf_page.text = "1"
	edit_pdf_page.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit_pdf_page.custom_minimum_size = Vector2(28, 26)
	edit_pdf_page.add_theme_constant_override("minimum_character_width", 1)
	edit_pdf_page.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	edit_pdf_page.select_all_on_focus = true
	edit_pdf_page.tooltip_text = "Go to page"
	edit_pdf_page.text_changed.connect(func(txt: String): _update_pdf_page_edit_width(txt))
	edit_pdf_page.text_submitted.connect(func(txt: String):
		_commit_pdf_page_jump(txt)
		edit_pdf_page.release_focus()
	)
	edit_pdf_page.focus_exited.connect(func():
		_commit_pdf_page_jump(edit_pdf_page.text)
	)
	pdf_page_box.add_child(edit_pdf_page)

	lbl_pdf_page_total = Label.new()
	lbl_pdf_page_total.text = "/ 1"
	lbl_pdf_page_total.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pdf_page_box.add_child(lbl_pdf_page_total)

	_add_sel_outline_slot = Control.new()
	_add_sel_outline_slot.custom_minimum_size = Vector2(28, 30)
	_add_sel_outline_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_add_sel_outline_slot)

	btn_add_sel_to_outline = Button.new()
	UiIcons.apply_button_icon(btn_add_sel_to_outline, "plus", 16.0)
	btn_add_sel_to_outline.custom_minimum_size = Vector2(28, 30)
	btn_add_sel_to_outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn_add_sel_to_outline.focus_mode = Control.FOCUS_NONE
	btn_add_sel_to_outline.tooltip_text = "Add to Outline"
	btn_add_sel_to_outline.visible = false
	btn_add_sel_to_outline.pressed.connect(_on_add_selection_to_outline_pressed)
	_add_sel_outline_slot.add_child(btn_add_sel_to_outline)

	btn_pdf_outline = Button.new()
	UiIcons.apply_button_icon(btn_pdf_outline, "outline", 18.0)
	btn_pdf_outline.custom_minimum_size = Vector2(32, 30)
	btn_pdf_outline.focus_mode = Control.FOCUS_NONE
	btn_pdf_outline.tooltip_text = "Outline"
	btn_pdf_outline.visible = false
	btn_pdf_outline.pressed.connect(_toggle_pdf_outline_popup)
	h.add_child(btn_pdf_outline)

	btn_layers = Button.new()
	UiIcons.apply_button_icon(btn_layers, "layers", 18.0)
	btn_layers.custom_minimum_size = Vector2(32, 30)
	btn_layers.focus_mode = Control.FOCUS_NONE
	btn_layers.tooltip_text = "Layers"
	btn_layers.visible = false
	btn_layers.pressed.connect(_toggle_layers_popup)
	h.add_child(btn_layers)

	_top_right_sep = VSeparator.new()
	_top_right_sep.visible = false
	h.add_child(_top_right_sep)

	btn_settings = Button.new()
	UiIcons.apply_button_icon(btn_settings, "more_vertical", 18.0)
	btn_settings.focus_mode = Control.FOCUS_NONE
	btn_settings.custom_minimum_size = Vector2(32, 30)
	btn_settings.tooltip_text = "Settings"
	btn_settings.pressed.connect(_toggle_settings_popup)
	h.add_child(btn_settings)
	_sync_mode_ui()


func _commit_pdf_page_jump(raw_txt: String) -> void:
	if _syncing_pdf_page_edit:
		return
	var c := get_active_canvas()
	if c == null:
		return
	var clean := raw_txt.strip_edges()
	if clean.is_valid_int():
		c.jump_to_pdf_page(int(clean))
	_sync_pdf_nav_ui()


func _update_pdf_page_edit_width(txt: String) -> void:
	if edit_pdf_page == null:
		return
	var f: Font = edit_pdf_page.get_theme_font("font")
	if f == null:
		f = ThemeDB.fallback_font
	var fsz := edit_pdf_page.get_theme_font_size("font_size")
	var ref_len := maxi(str(maxi(1, _pdf_total_pages)).length(), maxi(1, txt.strip_edges().length()))
	var sample := "0".repeat(ref_len)
	var text_w := f.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x if f != null else float(ref_len) * 9.0
	var want_w := clampf(ceilf(text_w) + 14.0, 26.0, 96.0)
	if not is_equal_approx(edit_pdf_page.custom_minimum_size.x, want_w):
		edit_pdf_page.custom_minimum_size = Vector2(want_w, 26)
		if top_right_menu != null:
			top_right_menu.reset_size()
			call_deferred("_layout_floating_hud")


# ---------------------------------------------------------------- Outline

func _toggle_pdf_outline_popup() -> void:
	if pdf_outline_popup == null:
		_setup_outline_panel()
	if pdf_outline_popup.visible:
		pdf_outline_popup.visible = false
		return
	_hide_all_popups()
	var c := get_active_canvas()
	if c == null:
		return
	# Notes without a table of contents of their own open on "My Outline", see refresh().
	pdf_outline_popup.set_canvas(c)
	var want := Vector2(float(workspace_settings.get("outline_popup_w", 0.0)), float(workspace_settings.get("outline_popup_h", 0.0)))
	if want.x < 280.0 or want.y < 260.0:
		want = Vector2(350.0, canvas_area.size.y * 0.66)
	pdf_outline_popup.set_window_size(want)
	_position_popup_near(pdf_outline_popup, btn_pdf_outline)
	pdf_outline_popup.set_window_size(want)
	pdf_outline_popup.reveal_current()


func _setup_outline_panel() -> void:
	pdf_outline_popup = OutlinePanel.new()
	pdf_outline_popup.visible = false
	pdf_outline_popup.tab = OutlinePanel.TAB_PDF
	pdf_outline_popup.assist = _assist
	pdf_outline_popup.add_theme_stylebox_override("panel", _make_hud_style(12, 10, 8))
	canvas_area.add_child(pdf_outline_popup)
	pdf_outline_popup.close_requested.connect(func(): pdf_outline_popup.visible = false)
	pdf_outline_popup.jumped.connect(_hide_all_popups)
	pdf_outline_popup.size_changed.connect(func(sz: Vector2):
		workspace_settings["outline_popup_w"] = sz.x
		workspace_settings["outline_popup_h"] = sz.y
	)
	pdf_outline_popup.text_size_changed.connect(_apply_outline_font_size)
	pdf_outline_popup.page_columns = int(workspace_settings.get("outline_page_cols", 0))
	pdf_outline_popup.page_columns_changed.connect(func(n: int): workspace_settings["outline_page_cols"] = n)
	pdf_outline_popup.export_pages.connect(_open_export_pdf_file_dialog)
	_style_lazy_popup(pdf_outline_popup)
	pdf_outline_popup.apply_look(_get_active_theme_def(), int(workspace_settings.get("outline_font_size", 13)))


# ---------------------------------------------------------------- Layers

func _toggle_layers_popup() -> void:
	if layers_popup == null:
		_setup_layers_panel()
	if layers_popup.visible:
		layers_popup.visible = false
		return
	_hide_all_popups()
	var c := get_active_canvas()
	if c == null:
		return
	layers_popup.set_canvas(c)
	var want := Vector2(float(workspace_settings.get("layers_popup_w", 0.0)), float(workspace_settings.get("layers_popup_h", 0.0)))
	if want.x < 280.0 or want.y < 290.0:
		want = Vector2(320.0, minf(520.0, canvas_area.size.y * 0.65))
	layers_popup.set_window_size(want)
	var anchor: Control = btn_layers if (btn_layers != null and btn_layers.visible) else btn_settings
	_position_popup_near(layers_popup, anchor)
	var place: Variant = workspace_settings.get("layers_popup_at", null)
	if place is Array and place.size() == 2:
		layers_popup.position = Vector2(float(place[0]), float(place[1]))
	layers_popup.set_window_size(want)
	layers_popup.clamp_to_parent()
	layers_popup.visible = true


func _setup_layers_panel() -> void:
	layers_popup = LayersPanel.new()
	layers_popup.visible = false
	layers_popup.add_theme_stylebox_override("panel", _make_hud_style(12, 10, 8))
	canvas_area.add_child(layers_popup)
	layers_popup.close_requested.connect(func(): layers_popup.visible = false)
	layers_popup.size_changed.connect(func(sz: Vector2):
		workspace_settings["layers_popup_w"] = sz.x
		workspace_settings["layers_popup_h"] = sz.y
	)
	layers_popup.set_pinned(bool(workspace_settings.get("layers_popup_pin", true)))
	layers_popup.pin_changed.connect(func(on: bool) -> void: workspace_settings["layers_popup_pin"] = on)
	layers_popup.moved.connect(func(to: Vector2) -> void: workspace_settings["layers_popup_at"] = [to.x, to.y])
	_style_lazy_popup(layers_popup)
	layers_popup.apply_look(_get_active_theme_def())


func _apply_outline_font_size(sz: int) -> void:
	workspace_settings["outline_font_size"] = clampi(sz, 10, 22)
	if slider_outline_font_size != null:
		slider_outline_font_size.set_value_no_signal(float(sz))
		lbl_outline_font_size_val.text = "%dpx" % sz
	if pdf_outline_popup != null:
		pdf_outline_popup.apply_look(_get_active_theme_def(), sz)


func _on_add_selection_to_outline_pressed() -> void:
	var c := get_active_canvas()
	if c == null or not c.has_outline_addable_selection():
		return
	var before := c.copy_custom_outline()
	var at := c.add_selection_to_custom_outline()
	if at < 0:
		return
	if pdf_outline_popup != null and pdf_outline_popup.visible:
		pdf_outline_popup.show_added(at)
		return


func _sync_pdf_nav_ui() -> void:
	if pdf_page_box == null or btn_pdf_outline == null:
		return
	var c := get_active_canvas()
	if c == null:
		pdf_page_box.visible = false
		btn_pdf_outline.visible = false
		if btn_layers != null:
			btn_layers.visible = false
		if btn_add_sel_to_outline != null:
			btn_add_sel_to_outline.visible = false
		if _top_right_sep != null:
			_top_right_sep.visible = false
		return
	var st := c.get_pdf_page_stats()
	var cnt: int = int(st.get("count", 0))
	var cur: int = int(st.get("current", 0))
	var has_pdf := cnt > 0
	var mode_now := app_mode()
	var has_outline := (mode_now != "art") or has_pdf
	var has_layers := (mode_now == "art") or (mode_now == "all") or bool(workspace_settings.get("notes_show_layers", false))
	var show_top_add := bool(workspace_settings.get("show_top_add_outline_btn", true))
	var can_add_sel := show_top_add and c.has_outline_addable_selection()
	var slot_want := has_outline and show_top_add
	var vis_changed := (pdf_page_box.visible != has_pdf) or (btn_pdf_outline.visible != has_outline) or (btn_layers != null and btn_layers.visible != has_layers) or (_add_sel_outline_slot != null and _add_sel_outline_slot.visible != slot_want)
	pdf_page_box.visible = has_pdf
	btn_pdf_outline.visible = has_outline
	if btn_layers != null:
		btn_layers.visible = has_layers
	if _add_sel_outline_slot != null:
		_add_sel_outline_slot.visible = slot_want
	if btn_add_sel_to_outline != null:
		btn_add_sel_to_outline.visible = slot_want
		btn_add_sel_to_outline.disabled = not can_add_sel
		_dim_button(btn_add_sel_to_outline, can_add_sel)
		if can_add_sel:
			var sk := c.get_outline_selection_kind()
			if sk == "text":
				btn_add_sel_to_outline.tooltip_text = "Add Text to Outline"
			elif sk == "handwriting":
				btn_add_sel_to_outline.tooltip_text = "Add Handwriting to Outline"
			else:
				btn_add_sel_to_outline.tooltip_text = "Add to Outline"
		else:
			btn_add_sel_to_outline.tooltip_text = "Select something to add it to the outline"
	if _top_right_sep != null:
		_top_right_sep.visible = (has_pdf or has_outline or has_layers)
	if has_pdf:
		_pdf_total_pages = maxi(1, cnt)
		_syncing_pdf_page_edit = true
		if edit_pdf_page != null and not edit_pdf_page.has_focus():
			edit_pdf_page.text = str(cur)
		if edit_pdf_page != null:
			_update_pdf_page_edit_width(edit_pdf_page.text)
		if lbl_pdf_page_total != null:
			lbl_pdf_page_total.text = "/ %d" % cnt
		_syncing_pdf_page_edit = false
	if pdf_outline_popup != null and pdf_outline_popup.visible:
		pdf_outline_popup.set_canvas(c)
	if layers_popup != null and layers_popup.visible:
		layers_popup.set_canvas(c)
	if vis_changed and top_right_menu != null:
		top_right_menu.reset_size()
		call_deferred("_layout_floating_hud")


func _setup_floating_toolbox() -> void:
	_toolbox_style_floating = _make_hud_style(12, 6, 6)
	_toolbox_style_docked = StyleBoxFlat.new()
	_toolbox_style_docked.bg_color = Color(0.11, 0.13, 0.17, 0.98)
	_toolbox_style_docked.content_margin_left = 6
	_toolbox_style_docked.content_margin_right = 6
	_toolbox_style_docked.content_margin_top = 5
	_toolbox_style_docked.content_margin_bottom = 5
	_toolbox_style_docked.border_color = Color(1, 1, 1, 0.14)

	floating_toolbox = PanelContainer.new()
	floating_toolbox.mouse_filter = Control.MOUSE_FILTER_STOP
	floating_toolbox.add_theme_stylebox_override("panel", _toolbox_style_floating)
	floating_toolbox.gui_input.connect(_on_toolbox_drag_input)
	canvas_area.add_child(floating_toolbox)

	btn_drag_grip = Button.new()
	UiIcons.apply_button_icon(btn_drag_grip, "grip", 16.0)
	btn_drag_grip.custom_minimum_size = Vector2(24, 30)
	btn_drag_grip.flat = true
	btn_drag_grip.focus_mode = Control.FOCUS_NONE
	btn_drag_grip.mouse_default_cursor_shape = Control.CURSOR_MOVE
	btn_drag_grip.tooltip_text = "Drag to move, hold for settings"
	btn_drag_grip.gui_input.connect(_on_grip_drag_input)

	btn_flip_toolbox = Button.new()
	UiIcons.apply_button_icon(btn_flip_toolbox, "flip_vertical", 16.0)
	btn_flip_toolbox.custom_minimum_size = Vector2(28, 30)
	btn_flip_toolbox.focus_mode = Control.FOCUS_NONE
	btn_flip_toolbox.tooltip_text = "Rotate Toolbar"
	btn_flip_toolbox.pressed.connect(_toggle_toolbox_orientation)

	btn_pen = Button.new()
	UiIcons.apply_button_icon(btn_pen, "pen", 20.0)
	btn_pen.custom_minimum_size = Vector2(36, 36)
	btn_pen.focus_mode = Control.FOCUS_NONE
	btn_pen.tooltip_text = "Pen (B) · Click again for options"
	btn_pen.pressed.connect(func(): _on_tool_button_pressed(InkCanvas.Tool.PEN, btn_pen, true))

	btn_line = Button.new()
	UiIcons.apply_button_icon(btn_line, "shape_line", 20.0)
	btn_line.custom_minimum_size = Vector2(36, 36)
	btn_line.focus_mode = Control.FOCUS_NONE
	btn_line.tooltip_text = "Line (L) · Click again for options"
	btn_line.pressed.connect(func(): _on_shape_slot_pressed(0, btn_line))
	shape_slot_buttons = [btn_line]

	btn_dashed = Button.new()
	UiIcons.apply_button_icon(btn_dashed, "dashed", 20.0)
	btn_dashed.custom_minimum_size = Vector2(36, 36)
	btn_dashed.focus_mode = Control.FOCUS_NONE
	btn_dashed.tooltip_text = "Dashed Lines"
	btn_dashed.pressed.connect(_on_dashed_button_pressed)

	btn_text = Button.new()
	UiIcons.apply_button_icon(btn_text, "text", 20.0)
	btn_text.custom_minimum_size = Vector2(36, 36)
	btn_text.focus_mode = Control.FOCUS_NONE
	btn_text.tooltip_text = "Text (T) · Click again for options"
	btn_text.pressed.connect(func(): _on_tool_button_pressed(InkCanvas.Tool.TEXT, btn_text, true))

	btn_highlighter = Button.new()
	UiIcons.apply_button_icon(btn_highlighter, "highlighter", 20.0)
	btn_highlighter.custom_minimum_size = Vector2(36, 36)
	btn_highlighter.focus_mode = Control.FOCUS_NONE
	btn_highlighter.tooltip_text = "Highlighter (H) · Click again for options"
	btn_highlighter.pressed.connect(func(): _on_tool_button_pressed(InkCanvas.Tool.HIGHLIGHTER, btn_highlighter, true))

	btn_hull_highlighter = Button.new()
	UiIcons.apply_button_icon(btn_hull_highlighter, "lasso_highlighter", 20.0)
	btn_hull_highlighter.custom_minimum_size = Vector2(36, 36)
	btn_hull_highlighter.focus_mode = Control.FOCUS_NONE
	btn_hull_highlighter.tooltip_text = "Area Highlighter (G) · Click again for options"
	btn_hull_highlighter.pressed.connect(func(): _on_tool_button_pressed(InkCanvas.Tool.HULL_HIGHLIGHTER, btn_hull_highlighter, true))

	btn_select = Button.new()
	UiIcons.apply_button_icon(btn_select, "lasso", 20.0)
	btn_select.custom_minimum_size = Vector2(36, 36)
	btn_select.focus_mode = Control.FOCUS_NONE
	btn_select.tooltip_text = "Lasso (S) · Click again for options"
	btn_select.pressed.connect(_on_select_main_pressed)

	btn_rect_select = Button.new()
	UiIcons.apply_button_icon(btn_rect_select, "select_square", 20.0)
	btn_rect_select.custom_minimum_size = Vector2(36, 36)
	btn_rect_select.focus_mode = Control.FOCUS_NONE
	btn_rect_select.tooltip_text = "Rectangle Selection · Click again for options"
	btn_rect_select.pressed.connect(_on_rect_select_pressed)

	btn_vspace = Button.new()
	UiIcons.apply_button_icon(btn_vspace, "vertical_space", 20.0)
	btn_vspace.custom_minimum_size = Vector2(36, 36)
	btn_vspace.focus_mode = Control.FOCUS_NONE
	btn_vspace.tooltip_text = "Add Space (V) · Drag to move everything below"
	btn_vspace.pressed.connect(_on_vspace_pressed)

	btn_screenshot = Button.new()
	UiIcons.apply_button_icon(btn_screenshot, "screenshot", 20.0)
	btn_screenshot.custom_minimum_size = Vector2(36, 36)
	btn_screenshot.focus_mode = Control.FOCUS_NONE
	btn_screenshot.tooltip_text = "Snapshot (K) · Drag to copy an area as an image"
	btn_screenshot.pressed.connect(func(): _on_tool_button_pressed(InkCanvas.Tool.SCREENSHOT, btn_screenshot, false))

	btn_eraser = Button.new()
	UiIcons.apply_button_icon(btn_eraser, "eraser", 20.0)
	btn_eraser.custom_minimum_size = Vector2(36, 36)
	btn_eraser.focus_mode = Control.FOCUS_NONE
	btn_eraser.tooltip_text = "Eraser (E) · Click again for options"
	btn_eraser.pressed.connect(func(): _on_tool_button_pressed(InkCanvas.Tool.ERASER, btn_eraser, true))

	btn_lasso_eraser = Button.new()
	UiIcons.apply_button_icon(btn_lasso_eraser, "lasso_eraser", 20.0)
	btn_lasso_eraser.custom_minimum_size = Vector2(36, 36)
	btn_lasso_eraser.focus_mode = Control.FOCUS_NONE
	btn_lasso_eraser.tooltip_text = "Area Eraser (F) · Click again for options"
	btn_lasso_eraser.pressed.connect(func(): _on_tool_button_pressed(InkCanvas.Tool.LASSO_ERASER, btn_lasso_eraser, true))

	btn_insert_plus = Button.new()
	UiIcons.apply_button_icon(btn_insert_plus, "plus", 20.0)
	btn_insert_plus.focus_mode = Control.FOCUS_NONE
	btn_insert_plus.custom_minimum_size = Vector2(36, 36)
	btn_insert_plus.tooltip_text = "Insert Image, PDF or File"
	btn_insert_plus.pressed.connect(_toggle_insert_popup)

	_rebuild_color_buttons(false)
	_rebuild_size_preset_buttons(false)

	_rebuild_toolbox_layout()


func _rebuild_size_preset_buttons(relayout: bool = true) -> void:
	for pb in size_preset_buttons:
		if pb != null:
			_detach_node(pb)
			pb.queue_free()
	size_preset_buttons.clear()
	size_preset_previews.clear()

	var c := get_active_canvas()
	var presets: Array[float] = _get_active_presets(c) if c != null else pen_presets
	var s_tb := _get_effective_toolbar_scale()
	var preset_min := Vector2(maxf(18.0, roundf(30.0 * s_tb)), maxf(18.0, roundf(30.0 * s_tb)))

	for i in range(presets.size()):
		var pb := Button.new()
		pb.text = ""
		pb.focus_mode = Control.FOCUS_NONE
		pb.custom_minimum_size = preset_min
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var preview := Control.new()
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var preset_idx := i
		preview.draw.connect(func(): _draw_preset_preview(preview, preset_idx))
		pb.add_child(preview)
		pb.pressed.connect(func(): _on_preset_button_pressed(preset_idx))
		_act_on_touch(pb, func() -> bool:
			var ac := get_active_canvas()
			if ac == null:
				return false
			var ps := _get_active_presets(ac)
			return int(_active_preset_indices.get(_get_active_preset_group(ac), -1)) == preset_idx and preset_idx < ps.size() and is_equal_approx(_get_current_tool_size(ac), ps[preset_idx])
		)
		size_preset_buttons.append(pb)
		size_preset_previews.append(preview)

	if relayout:
		_rebuild_toolbox_layout()
		_sync_toolbar()


func _rebuild_color_buttons(relayout: bool = true) -> void:
	for cb in color_buttons:
		if cb != null:
			if cb.get_parent() != null:
				cb.get_parent().remove_child(cb)
			cb.queue_free()
	color_buttons.clear()

	var pal := _get_active_theme_def()
	var btn_radius := int(pal.get("btn_radius", 6))

	var s_tb := _get_effective_toolbar_scale()
	var col_sz := Vector2(maxf(16.0, roundf(28.0 * s_tb)), maxf(16.0, roundf(28.0 * s_tb)))
	for i in range(palette_colors.size()):
		var cb := Button.new()
		cb.focus_mode = Control.FOCUS_NONE
		cb.custom_minimum_size = col_sz
		cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cb.tooltip_text = "Tap again to edit, hold for palettes"

		var c_style := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		c_style.bg_color = palette_colors[i]
		c_style.corner_radius_bottom_left = btn_radius
		c_style.corner_radius_bottom_right = btn_radius
		c_style.corner_radius_top_left = btn_radius
		c_style.corner_radius_top_right = btn_radius
		cb.add_theme_stylebox_override("normal", c_style)
		cb.add_theme_stylebox_override("hover", c_style)
		cb.add_theme_stylebox_override("pressed", c_style)

		_attach_color_bar_long_press(cb)
		var idx := i
		cb.pressed.connect(func(): _on_color_button_pressed(idx))
		_act_on_touch(cb, func() -> bool:
			var ac := get_active_canvas()
			return ac != null and _is_color_ring_visible(ac) and ac.get_active_color_index() == idx
		)
		color_buttons.append(cb)

	if relayout:
		_rebuild_toolbox_layout()
		_sync_toolbar()


func _detach_node(n: Control) -> void:
	if n != null and n.get_parent() != null:
		n.get_parent().remove_child(n)


func _get_toolbar_items() -> Array[String]:
	var raw: Variant = workspace_settings.get("toolbar_items", null)
	var out: Array[String] = []
	var shape_cnt := _get_shape_slot_modes().size()
	if raw is Array and not (raw as Array).is_empty():
		var valid_single := {
			"pen": true, "highlighter": true, "hull_highlighter": true,
			"eraser": true, "lasso_eraser": true, "select": true,
			"rect_select": true, "vspace": true, "screenshot": true,
			"text": true, "dashed": true, "insert": true, "sticker": true, "image": true, "undo": true, "redo": true,
			"aids": true, "toolbox": true, "colors": true, "sizes": true, "spacer": true
		}
		for t_id: String in ToolBox.TOOLS:
			valid_single[t_id] = true
		var seen: Dictionary = {}
		for it_var in (raw as Array):
			var it_id := str(it_var)
			if it_id == "spacer":
				out.append(it_id)
			elif it_id.begins_with("shape:"):
				var idx_s := it_id.substr(6)
				if idx_s.is_valid_int():
					var s_idx := int(idx_s)
					if s_idx >= 0 and s_idx < shape_cnt and not seen.has(it_id):
						seen[it_id] = true
						out.append(it_id)
			elif it_id.begins_with("group:"):
				var g_id := it_id.substr(6)
				if _get_toolbar_groups().has(g_id) and not seen.has(it_id):
					seen[it_id] = true
					out.append(it_id)
			elif it_id.begins_with("preset:"):
				var p_id := it_id.substr(7)
				if _find_tool_preset(p_id) != null and not seen.has(it_id):
					seen[it_id] = true
					out.append(it_id)
			elif valid_single.has(it_id) and not seen.has(it_id):
				seen[it_id] = true
				out.append(it_id)
	else:
		var sep_r := bool(workspace_settings.get("separate_rect_select_btn", false))
		var sep_v := bool(workspace_settings.get("separate_vspace_btn", false))
		for base_id in DEFAULT_TOOLBAR_ITEMS:
			if base_id == "shape:0":
				for si in range(shape_cnt):
					out.append("shape:%d" % si)
			elif base_id == "select":
				out.append("select")
				if sep_r:
					out.append("rect_select")
				if sep_v:
					out.append("vspace")
			else:
				out.append(base_id)
		workspace_settings["toolbar_items"] = out.duplicate()
		workspace_settings["toolbox_offered"] = true

	var has_non_spacer := false
	for x in out:
		if x != "spacer":
			has_non_spacer = true
			break
	if not has_non_spacer:
		out.append("pen")
	return out


func _set_toolbar_items(items: Array[String], save_now: bool = false) -> void:
	workspace_settings["toolbar_items"] = items.duplicate()
	workspace_settings["separate_rect_select_btn"] = items.has("rect_select")
	workspace_settings["separate_vspace_btn"] = items.has("vspace")
	_rebuild_toolbox_layout()
	if _toolbar_edit_mode:
		_rebuild_toolbar_edit_panel()
	_sync_toolbar()
	if save_now:
		_save_workspace()


func _get_groupable_tool_ids() -> Array[String]:
	var out: Array[String] = []
	for e in GROUPABLE_TOOLS:
		out.append(str(e["id"]))
	return out


func _get_tool_id_label(tid: String) -> String:
	for e in GROUPABLE_TOOLS:
		if str(e["id"]) == tid:
			return str(e["label"])
	return tid


func _get_tool_id_icon(c: InkCanvas, tid: String) -> String:
	if c != null:
		if tid == "lasso_eraser":
			return "rect_eraser" if c.lasso_eraser_rect_mode else "lasso_eraser"
		if tid == "hull_highlighter":
			return "shape_rect" if c.hull_highlighter_rect_mode else "lasso_highlighter"
	for e in GROUPABLE_TOOLS:
		if str(e["id"]) == tid:
			return str(e["icon"])
	return "pen"


func _get_tool_id_canvas_tool(tid: String) -> int:
	if tid.begins_with("shape_"):
		return int(InkCanvas.Tool.LINE)
	match tid:
		"pen": return int(InkCanvas.Tool.PEN)
		"highlighter": return int(InkCanvas.Tool.HIGHLIGHTER)
		"hull_highlighter": return int(InkCanvas.Tool.HULL_HIGHLIGHTER)
		"eraser": return int(InkCanvas.Tool.ERASER)
		"lasso_eraser": return int(InkCanvas.Tool.LASSO_ERASER)
		"select", "rect_select": return int(InkCanvas.Tool.LASSO_SELECT)
		"vspace": return int(InkCanvas.Tool.VERTICAL_SPACE)
		"screenshot": return int(InkCanvas.Tool.SCREENSHOT)
		"text": return int(InkCanvas.Tool.TEXT)
	return -1


func _is_tool_id_active(c: InkCanvas, tid: String) -> bool:
	if c == null or c.aids.special != "":
		return false
	if tid.begins_with("shape_"):
		return c.current_tool == InkCanvas.Tool.LINE and c.line_shape_mode == tid.substr(6)
	match tid:
		"pen": return c.current_tool == InkCanvas.Tool.PEN
		"highlighter": return c.current_tool == InkCanvas.Tool.HIGHLIGHTER
		"hull_highlighter": return c.current_tool == InkCanvas.Tool.HULL_HIGHLIGHTER
		"eraser": return c.current_tool == InkCanvas.Tool.ERASER
		"lasso_eraser": return c.current_tool == InkCanvas.Tool.LASSO_ERASER
		"select": return c.current_tool == InkCanvas.Tool.LASSO_SELECT and not c.selection_rect_mode
		"rect_select": return c.current_tool == InkCanvas.Tool.LASSO_SELECT and c.selection_rect_mode
		"vspace": return c.current_tool == InkCanvas.Tool.VERTICAL_SPACE
		"screenshot": return c.current_tool == InkCanvas.Tool.SCREENSHOT
		"text": return c.current_tool == InkCanvas.Tool.TEXT
		"dashed":
			if not c.selected_strokes.is_empty():
				return c.selected_strokes[0].is_dashed
			return c.line_dashed
	return false


func _activate_tool_id(c: InkCanvas, tid: String) -> void:
	if c == null:
		return
	if tid == "dashed":
		if not c.selected_strokes.is_empty():
			c.toggle_selected_dashed()
		else:
			c.line_dashed = not c.line_dashed
			c._refresh()
		return
	if tid.begins_with("shape_"):
		c.line_shape_mode = tid.substr(6)
		c._set_tool(InkCanvas.Tool.LINE)
		return
	match tid:
		"pen": c._set_tool(InkCanvas.Tool.PEN)
		"highlighter": c._set_tool(InkCanvas.Tool.HIGHLIGHTER)
		"hull_highlighter": c._set_tool(InkCanvas.Tool.HULL_HIGHLIGHTER)
		"eraser": c._set_tool(InkCanvas.Tool.ERASER)
		"lasso_eraser": c._set_tool(InkCanvas.Tool.LASSO_ERASER)
		"select":
			workspace_settings["selection_rect_mode"] = false
			_apply_global_setting("selection_rect_mode", false)
			c._set_tool(InkCanvas.Tool.LASSO_SELECT)
		"rect_select":
			workspace_settings["selection_rect_mode"] = true
			_apply_global_setting("selection_rect_mode", true)
			c._set_tool(InkCanvas.Tool.LASSO_SELECT)
		"vspace": c._set_tool(InkCanvas.Tool.VERTICAL_SPACE)
		"screenshot": c._set_tool(InkCanvas.Tool.SCREENSHOT)
		"text": c._set_tool(InkCanvas.Tool.TEXT)


func _get_toolbar_groups() -> Dictionary:
	var raw: Variant = workspace_settings.get("toolbar_groups", null)
	if not (raw is Dictionary):
		workspace_settings["toolbar_groups"] = {}
		return workspace_settings["toolbar_groups"]
	return raw as Dictionary


func _get_toolbar_group(gid: String) -> Dictionary:
	var groups := _get_toolbar_groups()
	if not groups.has(gid) or not (groups[gid] is Dictionary):
		return {}
	var grp: Dictionary = groups[gid]
	var valid_ids := _get_groupable_tool_ids()
	var tools_raw: Variant = grp.get("tools", [])
	var clean_tools: Array[String] = []
	if tools_raw is Array:
		for tv in (tools_raw as Array):
			var ts := str(tv)
			if valid_ids.has(ts) and not clean_tools.has(ts):
				clean_tools.append(ts)
	grp["tools"] = clean_tools
	var act := str(grp.get("active", ""))
	if clean_tools.is_empty():
		grp["active"] = ""
	elif not clean_tools.has(act):
		grp["active"] = clean_tools[0]
	return grp


func _create_toolbar_group(initial_tools: Array = []) -> String:
	var groups := _get_toolbar_groups()
	var n := 1
	while groups.has("g%d" % n):
		n += 1
	var gid := "g%d" % n
	var tools: Array[String] = []
	var valid_ids := _get_groupable_tool_ids()
	for tv in initial_tools:
		var ts := str(tv)
		if valid_ids.has(ts) and not tools.has(ts):
			tools.append(ts)
	if tools.is_empty():
		var cur_items := _get_toolbar_items()
		for e in GROUPABLE_TOOLS:
			var eid := str(e["id"])
			if eid.begins_with("shape_"):
				continue
			if not cur_items.has(eid):
				tools.append(eid)
				if tools.size() >= 2:
					break
		if tools.is_empty():
			tools = ["highlighter", "hull_highlighter"]
	groups[gid] = {
		"name": "Group %d" % n,
		"tools": tools,
		"active": tools[0]
	}
	return gid


func _is_toolbar_group_selected(c: InkCanvas, gid: String) -> bool:
	if c == null:
		return false
	var grp := _get_toolbar_group(gid)
	var act := str(grp.get("active", ""))
	if act.is_empty():
		return false
	if not _is_tool_id_active(c, act):
		return false
	if _active_toolbar_group_id == gid:
		return true
	if _active_toolbar_group_id.is_empty() and not _get_toolbar_items().has(act):
		return true
	return false


func _round_buttons() -> bool:
	return str(_get_active_theme_def().get("btn_style", "")) == "pill"


func _draw_group_corner_badge(ctrl: Control) -> void:
	if ctrl == null:
		return
	var pal := _get_active_theme_def()
	var col: Color = pal.get("subtext", pal.get("accent", Color(0.65, 0.72, 0.85)))
	col = Color(col.r, col.g, col.b, 0.88)
	var w := ctrl.size.x
	var h := ctrl.size.y
	var d := clampf(minf(w, h) * 0.17, 4.0, 7.0)
	var pad := 2.0
	if _round_buttons():
		# A round button has no corner to put it in.
		var m := Vector2(w * 0.5, h - 2.5)
		ctrl.draw_colored_polygon(PackedVector2Array([m + Vector2(-d * 0.6, -d * 0.6), m + Vector2(d * 0.6, -d * 0.6), m]), col)
		return
	var pts := PackedVector2Array([
		Vector2(w - pad, h - pad - d),
		Vector2(w - pad, h - pad),
		Vector2(w - pad - d, h - pad)
	])
	ctrl.draw_colored_polygon(pts, col)
	ctrl.draw_line(pts[0], pts[2], col, 1.0, true)


func _ensure_toolbar_group_buttons() -> void:
	var groups := _get_toolbar_groups()
	var stale: Array[String] = []
	for existing_gid in toolbar_group_buttons.keys():
		if not groups.has(str(existing_gid)):
			stale.append(str(existing_gid))
	for sgid in stale:
		var old_b: Button = toolbar_group_buttons[sgid]
		if old_b != null:
			_detach_node(old_b)
			old_b.queue_free()
		toolbar_group_buttons.erase(sgid)

	var s_tb := _get_effective_toolbar_scale()
	var tool_btn_sz := Vector2(maxf(18.0, roundf(36.0 * s_tb)), maxf(18.0, roundf(36.0 * s_tb)))
	for gid_var in groups.keys():
		var gid := str(gid_var)
		if toolbar_group_buttons.has(gid) and is_instance_valid(toolbar_group_buttons[gid]):
			continue
		var gb := Button.new()
		gb.custom_minimum_size = tool_btn_sz
		gb.focus_mode = Control.FOCUS_NONE
		gb.pressed.connect(func(): _on_toolbar_group_pressed(gid))
		var badge := Control.new()
		badge.name = "GroupBadge"
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		badge.draw.connect(func(): _draw_group_corner_badge(badge))
		gb.add_child(badge)
		toolbar_group_buttons[gid] = gb


func _set_control_tree_mouse_filter(ctrl: Control, filt: Control.MouseFilter) -> void:
	if ctrl == null:
		return
	if filt == Control.MOUSE_FILTER_IGNORE:
		if not ctrl.has_meta("_orig_mf"):
			ctrl.set_meta("_orig_mf", int(ctrl.mouse_filter))
		ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		if ctrl.has_meta("_orig_mf"):
			ctrl.mouse_filter = int(ctrl.get_meta("_orig_mf", int(filt))) as Control.MouseFilter
			ctrl.remove_meta("_orig_mf")
		else:
			ctrl.mouse_filter = filt
	for ch in ctrl.get_children():
		if ch is Control:
			var cc := ch as Control
			# Keep preview/badge controls MOUSE_FILTER_IGNORE so button handles events in normal mode
			if filt == Control.MOUSE_FILTER_STOP and (size_preset_previews.has(cc) or cc.name == "GroupBadge" or cc.name == "PresetVisualOverlay"):
				cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			else:
				_set_control_tree_mouse_filter(cc, filt)


func _resolve_toolbar_item_control(item_id: String, vert: bool, for_edit: bool) -> Control:
	if item_id == "spacer":
		if for_edit:
			# A crisp drawn line avoids box-drawing glyph font fallback, which is
			# slow to shape on some platforms and is created on every edit mode entry.
			var sp_line := ColorRect.new()
			var sp_col: Color = _get_active_theme_def().get("text", Color.WHITE)
			sp_col.a = 0.55
			sp_line.color = sp_col
			sp_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sp_line.custom_minimum_size = Vector2(28, 2) if vert else Vector2(2, 28)
			sp_line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			sp_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			return sp_line
		var sep: Control = HSeparator.new() if vert else VSeparator.new()
		return sep
	if item_id == "colors":
		var box_c: BoxContainer = VBoxContainer.new() if vert else HBoxContainer.new()
		box_c.alignment = BoxContainer.ALIGNMENT_CENTER
		box_c.mouse_filter = Control.MOUSE_FILTER_STOP
		box_c.add_theme_constant_override("separation", maxi(1, roundi(3.0 * _get_effective_toolbar_scale())))
		_attach_color_bar_long_press(box_c)
		for cb in color_buttons:
			if cb != null:
				box_c.add_child(cb)
		return box_c
	if item_id == "sizes":
		var box_s: BoxContainer = VBoxContainer.new() if vert else HBoxContainer.new()
		box_s.alignment = BoxContainer.ALIGNMENT_CENTER
		box_s.add_theme_constant_override("separation", maxi(1, roundi(3.0 * _get_effective_toolbar_scale())))
		for pb in size_preset_buttons:
			if pb != null:
				box_s.add_child(pb)
		return box_s
	if item_id.begins_with("shape:"):
		var s_idx := int(item_id.substr(6))
		if s_idx >= 0 and s_idx < shape_slot_buttons.size():
			return shape_slot_buttons[s_idx]
		return null
	if item_id.begins_with("group:"):
		var g_id := item_id.substr(6)
		return toolbar_group_buttons.get(g_id, null)
	if item_id.begins_with("preset:"):
		var p_id := item_id.substr(7)
		return tool_preset_buttons.get(p_id, null)
	match item_id:
		"pen": return btn_pen
		"highlighter": return btn_highlighter
		"hull_highlighter": return btn_hull_highlighter
		"eraser": return btn_eraser
		"lasso_eraser": return btn_lasso_eraser
		"select": return btn_select
		"rect_select": return btn_rect_select
		"vspace": return btn_vspace
		"screenshot": return btn_screenshot
		"text": return btn_text
		"dashed": return btn_dashed
		"insert": return btn_insert_plus
		"sticker", "image", "undo", "redo", "aids", "toolbox": return _extra_tool_btn(item_id)
	return _extra_tool_btn(item_id) if ToolBox.TOOLS.has(item_id) else null


func _wrap_toolbar_edit_slot(slot_idx: int, item_id: String, inner: Control, can_remove: bool) -> PanelContainer:
	var pal := _get_active_theme_def()
	var acc: Color = pal.get("accent", Color(0.42, 0.68, 1.0))
	var rad := int(pal.get("btn_radius", 6))
	var wrap := PanelContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	wrap.mouse_default_cursor_shape = Control.CURSOR_MOVE
	wrap.tooltip_text = "Drag to reorder (%s)" % item_id
	var ws := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	ws.bg_color = Color(acc.r, acc.g, acc.b, 0.14 if item_id != "spacer" else 0.08)
	ws.border_color = Color(acc.r, acc.g, acc.b, 0.72)
	ws.set_border_width_all(1)
	ws.set_corner_radius_all(rad)
	ws.content_margin_left = 3
	ws.content_margin_right = 3
	ws.content_margin_top = 3
	ws.content_margin_bottom = 3
	wrap.add_theme_stylebox_override("panel", ws)

	var overlay_host := Control.new()
	overlay_host.mouse_filter = Control.MOUSE_FILTER_PASS
	wrap.add_child(overlay_host)

	var mc := MarginContainer.new()
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.add_theme_constant_override("margin_top", 4)
	mc.add_theme_constant_override("margin_right", 4)
	overlay_host.add_child(mc)

	_set_control_tree_mouse_filter(inner, Control.MOUSE_FILTER_IGNORE)
	mc.add_child(inner)
	var min_sz := inner.get_combined_minimum_size() + Vector2(8, 8)
	overlay_host.custom_minimum_size = Vector2(maxf(26.0, min_sz.x), maxf(26.0, min_sz.y))

	if can_remove:
		var rm := Button.new()
		rm.text = "×"
		rm.focus_mode = Control.FOCUS_NONE
		rm.mouse_filter = Control.MOUSE_FILTER_STOP
		rm.custom_minimum_size = Vector2(16, 16)
		rm.size = Vector2(16, 16)
		rm.add_theme_font_size_override("font_size", 11)
		rm.tooltip_text = "Remove from Toolbar"
		var rs := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		rs.bg_color = Color(0.86, 0.24, 0.24, 0.96)
		rs.set_corner_radius_all(UiIcons.soft(8))
		rs.content_margin_left = 0
		rs.content_margin_right = 0
		rs.content_margin_top = 0
		rs.content_margin_bottom = 0
		rm.add_theme_stylebox_override("normal", rs)
		rm.add_theme_stylebox_override("hover", rs)
		rm.add_theme_stylebox_override("pressed", rs)
		rm.add_theme_color_override("font_color", Color.WHITE)
		rm.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		rm.offset_left = -14
		rm.offset_right = 2
		rm.offset_top = -2
		rm.offset_bottom = 14
		var captured_idx := slot_idx
		rm.pressed.connect(func(): _remove_toolbar_item_at(captured_idx))
		overlay_host.add_child(rm)

	var drag_idx := slot_idx
	wrap.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION:
			_tb_drag_slot_idx = drag_idx
			_tb_drag_touch_idx = -1
			_tb_drag_active = false
			_tb_drop_target_idx = drag_idx
			_tb_drag_start = (ev as InputEventMouseButton).global_position if (ev as InputEventMouseButton).global_position != Vector2.ZERO else get_global_mouse_position()
			wrap.accept_event()
		elif ev is InputEventScreenTouch and ev.pressed and not ev.is_canceled():
			_tb_drag_slot_idx = drag_idx
			_tb_drag_touch_idx = (ev as InputEventScreenTouch).index
			_tb_drag_active = false
			_tb_drop_target_idx = drag_idx
			_tb_drag_start = (ev as InputEventScreenTouch).position
			wrap.accept_event()
	)
	return wrap


func _is_toolbox_single_line() -> bool:
	var mode := int(workspace_settings.get("toolbar_line_mode", 0))
	if mode == 1:
		return true
	if mode == 2:
		return false
	if _toolbox_dock_edge == "":
		return false
	if not bool(workspace_settings.get("toolbar_auto_fit_dimensions", true)):
		return true
	var area_sz := canvas_area.size if (canvas_area != null and canvas_area.size.x > 1.0 and canvas_area.size.y > 1.0) else get_viewport_rect().size
	if area_sz.x <= 1.0 or area_sz.y <= 1.0:
		return true
	var vert := (_toolbox_dock_edge == "left" or _toolbox_dock_edge == "right")
	var tb_items := _get_toolbar_items()
	var n_items := 0
	for it_id in tb_items:
		if it_id == "colors":
			n_items += color_buttons.size() + 1
		elif it_id == "sizes":
			# Counted for the tool that has the most, or the bar would break into two lines and
			# back while switching tools.
			n_items += maxi(maxi(pen_presets.size(), highlighter_presets.size()), maxi(eraser_presets.size(), text_presets.size())) + 1
		elif it_id == "spacer":
			n_items += 0
		else:
			n_items += 1
	var s_tb := _get_effective_toolbar_scale()
	if vert:
		var top_pad := _get_single_tab_dock_top() if _is_single_tab_hidden() else (8.0 if _top_menus_docked else 56.0)
		var avail_h := area_sz.y - ((top_pad + 8.0) if _use_floating_edge_toolbar() else (top_pad if _is_single_tab_hidden() else 0.0))
		var needed_h := (float(n_items) * 34.0 + 44.0) * s_tb
		return avail_h >= needed_h
	else:
		var avail_w := area_sz.x - (16.0 if _use_floating_edge_toolbar() else 0.0)
		var needed_w := (float(n_items) * 36.0 + 48.0) * s_tb
		return avail_w >= needed_w


func _is_single_tab_hidden() -> bool:
	return canvases.size() == 1 and bool(workspace_settings.get("tab_hide_single", true))


func _use_floating_edge_toolbar() -> bool:
	# A toolbar with a shape of its own keeps it at the edge as well.
	return _toolbox_dock_edge != "" and (_is_single_tab_hidden() or bool(workspace_settings.get("toolbar_edge_floating", false)) or str(_get_active_theme_def().get("toolbar", "")) != "")


func _apply_toolbox_style() -> void:
	if floating_toolbox == null:
		return
	if _toolbox_dock_edge == "" or _use_floating_edge_toolbar():
		if _toolbox_style_floating != null:
			var kind := _bar_shape()
			var m := BarShapes.pad(kind, not toolbox_vertical)
			_toolbox_style_floating.draw_center = kind == ""
			_toolbox_style_floating.content_margin_left = m[0]
			_toolbox_style_floating.content_margin_top = m[1]
			_toolbox_style_floating.content_margin_right = m[2]
			_toolbox_style_floating.content_margin_bottom = m[3]
			if kind != "":
				_toolbox_style_floating.set_border_width_all(0)
				_toolbox_style_floating.shadow_size = 0
			floating_toolbox.add_theme_stylebox_override("panel", _toolbox_style_floating)
		return
	if _toolbox_style_docked == null:
		return
	_toolbox_style_docked.border_width_left = 1 if _toolbox_dock_edge == "right" else 0
	_toolbox_style_docked.border_width_right = 1 if _toolbox_dock_edge == "left" else 0
	_toolbox_style_docked.border_width_top = 1 if _toolbox_dock_edge == "bottom" else 0
	_toolbox_style_docked.border_width_bottom = 1 if _toolbox_dock_edge == "top" else 0
	floating_toolbox.add_theme_stylebox_override("panel", _toolbox_style_docked)


func _rebuild_toolbox_layout() -> void:
	if _is_initializing:
		return
	_ensure_shape_slot_buttons()
	_ensure_toolbar_group_buttons()
	_ensure_tool_preset_buttons()
	var persistent: Array[Control] = [
		btn_drag_grip, btn_flip_toolbox,
		btn_pen, btn_dashed, btn_text,
		btn_highlighter, btn_hull_highlighter, btn_select, btn_rect_select, btn_vspace, btn_screenshot, btn_eraser, btn_lasso_eraser,
		btn_insert_plus
	]
	for sb_slot in shape_slot_buttons:
		persistent.append(sb_slot)
	for gb_val in toolbar_group_buttons.values():
		if gb_val is Control:
			persistent.append(gb_val)
	for pb_val in tool_preset_buttons.values():
		if pb_val is Control:
			persistent.append(pb_val)
	for eb in _extra_tool_btns.values():
		persistent.append(eb)
	for cb in color_buttons:
		persistent.append(cb)
	for pb in size_preset_buttons:
		persistent.append(pb)
	for n in persistent:
		_detach_node(n)
		if not _toolbar_edit_mode and n != null:
			_set_control_tree_mouse_filter(n, Control.MOUSE_FILTER_STOP)

	_toolbar_item_slots.clear()

	# Always use square preset buttons regardless of dock state
	var s_tb := _get_effective_toolbar_scale()
	var small_icon_px := clampf(roundf(16.0 * s_tb), 8.0, 52.0)
	var sep_sm := maxi(1, roundi(2.0 * s_tb))
	var sep_md := maxi(1, roundi(3.0 * s_tb))
	var preset_min := Vector2(maxf(18.0, roundf(30.0 * s_tb)), maxf(18.0, roundf(30.0 * s_tb)))
	for pb in size_preset_buttons:
		pb.custom_minimum_size = preset_min
	if _toolbox_root_box != null:
		floating_toolbox.remove_child(_toolbox_root_box)
		_toolbox_root_box.queue_free()
		_toolbox_root_box = null

	if btn_flip_toolbox != null:
		btn_flip_toolbox.visible = (_toolbox_dock_edge == "")
	_apply_toolbox_style()

	var is_single := _is_toolbox_single_line()
	_last_toolbox_single_line = is_single
	var vert := (_toolbox_dock_edge == "left" or _toolbox_dock_edge == "right") if _toolbox_dock_edge != "" else toolbox_vertical
	toolbox_vertical = vert

	var tb_items := _get_toolbar_items()
	var non_spacer_cnt := 0
	for it_id in tb_items:
		if it_id != "spacer":
			non_spacer_cnt += 1

	var line1: BoxContainer = null
	var line2: BoxContainer = null
	if not vert:
		UiIcons.apply_button_icon(btn_flip_toolbox, "flip_vertical", small_icon_px)
		var root_v := VBoxContainer.new()
		root_v.add_theme_constant_override("separation", sep_sm)
		_toolbox_root_box = root_v
		line1 = HBoxContainer.new()
		line1.alignment = BoxContainer.ALIGNMENT_CENTER
		line1.add_theme_constant_override("separation", sep_md)
		root_v.add_child(line1)
		if not is_single:
			line2 = HBoxContainer.new()
			line2.alignment = BoxContainer.ALIGNMENT_CENTER
			line2.add_theme_constant_override("separation", sep_md)
			root_v.add_child(line2)
	else:
		UiIcons.apply_button_icon(btn_flip_toolbox, "flip_horizontal", small_icon_px)
		var root_h := HBoxContainer.new()
		root_h.add_theme_constant_override("separation", sep_sm)
		_toolbox_root_box = root_h
		line1 = VBoxContainer.new()
		line1.alignment = BoxContainer.ALIGNMENT_CENTER
		line1.add_theme_constant_override("separation", sep_sm)
		root_h.add_child(line1)
		if not is_single:
			line2 = VBoxContainer.new()
			line2.alignment = BoxContainer.ALIGNMENT_CENTER
			line2.add_theme_constant_override("separation", sep_md)
			root_h.add_child(line2)

	line1.add_child(btn_drag_grip)
	if btn_flip_toolbox.visible:
		line1.add_child(btn_flip_toolbox)
	line1.add_child(HSeparator.new() if vert else VSeparator.new())

	# Determine where palette items start when in 2-line mode
	var first_pal_idx := tb_items.size()
	if not is_single:
		for ii in range(tb_items.size()):
			if tb_items[ii] == "colors" or tb_items[ii] == "sizes":
				first_pal_idx = ii
				break

	var placed_line2_any := false
	for ii in range(tb_items.size()):
		var item_id: String = tb_items[ii]
		var target_line: BoxContainer = line1
		if not is_single and ii >= first_pal_idx:
			target_line = line2
			# Trim leading spacer at start of line 2 (unless editing so user can drag/remove it)
			if not _toolbar_edit_mode and item_id == "spacer" and not placed_line2_any:
				continue
			placed_line2_any = true
		elif not is_single and not _toolbar_edit_mode and item_id == "spacer" and ii == first_pal_idx - 1:
			# Trim trailing spacer right before line break
			continue
		var ctrl := _resolve_toolbar_item_control(item_id, vert, _toolbar_edit_mode)
		if ctrl == null:
			continue
		if _toolbar_edit_mode:
			var can_rm := (item_id == "spacer") or (non_spacer_cnt > 1)
			var slot_wrap := _wrap_toolbar_edit_slot(ii, item_id, ctrl, can_rm)
			target_line.add_child(slot_wrap)
			_toolbar_item_slots.append({"idx": ii, "id": item_id, "node": slot_wrap})
		else:
			target_line.add_child(ctrl)

	if line2 != null and line2.get_child_count() == 0:
		line2.visible = false

	# Add the finished toolbox subtree to the live tree in one step; attaching the
	# root before filling it triggers repeated container layout passes while editing.
	if _toolbox_root_box != null:
		floating_toolbox.add_child(_toolbox_root_box)
	# Buttons that were out of the toolbar when the theme changed still have the old icons.
	for n in persistent:
		if n != null and n.is_inside_tree() and int(n.get_meta("_icon_epoch", -1)) != _ui_icon_epoch:
			UiIcons.refresh_tree_icons(n)
			n.set_meta("_icon_epoch", _ui_icon_epoch)
	floating_toolbox.reset_size()
	call_deferred("_layout_floating_hud")


func _get_popup_toolbar_config() -> Dictionary:
	var raw: Variant = workspace_settings.get("popup_toolbars", null)
	if not (raw is Dictionary):
		raw = {}
	var d := raw as Dictionary
	var sc_out := {}
	var raw_sc: Variant = d.get("selection_scopes", null)
	if raw_sc is Dictionary:
		for sc_key_var in (raw_sc as Dictionary).keys():
			var sc_key := str(sc_key_var)
			if sc_key == "all" or not InkCanvas.SELECTION_POPUP_SCOPES.has(sc_key):
				continue
			sc_out[sc_key] = InkCanvas._sanitize_popup_items((raw_sc as Dictionary)[sc_key_var], InkCanvas.get_selection_catalog_for_scope(sc_key), InkCanvas.get_default_selection_items_for_scope(sc_key))
	var sl_out := {}
	var raw_sl: Variant = d.get("selection_sliders", null)
	if raw_sl is Dictionary:
		for sl_k in (raw_sl as Dictionary).keys():
			sl_out[str(sl_k)] = bool((raw_sl as Dictionary)[sl_k])
	# Buttons that are new since this was saved
	if d.has("selection") and int(d.get("text_v", 1)) < 3:
		if d["selection"] is Array and not "crop" in d["selection"]:
			d["selection"] = (d["selection"] as Array) + ["crop"]
		var im: Variant = d["selection_scopes"].get("image") if d.get("selection_scopes") is Dictionary else null
		if im is Array and not "crop" in im:
			d["selection_scopes"]["image"] = im + ["crop"]
	if d.has("selection") and int(d.get("text_v", 1)) < 6:
		if d["selection"] is Array and not "look" in d["selection"]:
			d["selection"] = (d["selection"] as Array) + ["look"]
		for k: String in ["image", "pdf"]:
			var some: Variant = d["selection_scopes"].get(k) if d.get("selection_scopes") is Dictionary else null
			if some is Array and not "look" in some:
				d["selection_scopes"][k] = some + ["look"]
				if sc_out.has(k):
					sc_out[k].append("look")
	if d.has("selection") and int(d.get("text_v", 1)) < 7:
		if d["selection"] is Array and not "to_text" in d["selection"]:
			d["selection"] = (d["selection"] as Array) + ["to_text"]
		var ink_ones: Variant = d["selection_scopes"].get("stroke") if d.get("selection_scopes") is Dictionary else null
		if ink_ones is Array and not "to_text" in ink_ones:
			d["selection_scopes"]["stroke"] = ink_ones + ["to_text"]
			if sc_out.has("stroke"):
				sc_out["stroke"].append("to_text")
	if d.get("touch") is Array and int(d.get("text_v", 1)) < 7 and not "to_text" in d["touch"]:
		d["touch"] = (d["touch"] as Array) + ["to_text"]
	if int(d.get("text_v", 1)) < 8:
		if d.get("selection") is Array and not "to_math" in d["selection"]:
			d["selection"] = (d["selection"] as Array) + ["to_math"]
		for k: String in ["stroke", "image"]:
			var some: Variant = d["selection_scopes"].get(k) if d.get("selection_scopes") is Dictionary else null
			if some is Array and not "to_math" in some:
				d["selection_scopes"][k] = some + ["to_math"]
				if sc_out.has(k):
					sc_out[k].append("to_math")
		if d.get("touch") is Array and not "to_math" in d["touch"]:
			d["touch"] = (d["touch"] as Array) + ["to_math"]
	if d.get("text", null) is Array and int(d.get("text_v", 1)) < 2:
		d["text"] = (d["text"] as Array).duplicate()
		for id: String in ["formula", "markdown"]:
			if not id in d["text"]:
				d["text"].append(id)
	if d.get("touch") is Array and int(d.get("text_v", 1)) < 4 and str(d["touch"]) == str(["copy", "cut", "delete", "paste"]):
		d["touch"] = InkCanvas.DEFAULT_TOUCH_MENU_ITEMS.duplicate()
	var cfg := {
		"text_v": 8,
		"selection": InkCanvas._sanitize_popup_items(d.get("selection", null), InkCanvas.SELECTION_POPUP_CATALOG, InkCanvas.DEFAULT_SELECTION_POPUP_ITEMS),
		"selection_scopes": sc_out,
		"selection_sliders": sl_out,
		"text": InkCanvas._sanitize_popup_items(d.get("text", null), InkCanvas.TEXT_POPUP_CATALOG, InkCanvas.DEFAULT_TEXT_POPUP_ITEMS),
		"text_show_size": bool(d.get("text_show_size", true)),
		"touch": InkCanvas._sanitize_popup_items(d.get("touch", null), InkCanvas.TOUCH_MENU_CATALOG, InkCanvas.DEFAULT_TOUCH_MENU_ITEMS)
	}
	workspace_settings["popup_toolbars"] = cfg
	return cfg


func _apply_popup_toolbars_to_all_canvases() -> void:
	var cfg := _get_popup_toolbar_config()
	for c in canvases:
		if is_instance_valid(c):
			c.apply_popup_toolbar_config(cfg)


func _set_popup_toolbar_items(kind: String, items: Array[String], save_now: bool = true) -> void:
	_push_tb_edit_undo()
	var cfg := _get_popup_toolbar_config()
	if kind.begins_with("selection:"):
		var sc := kind.substr(10)
		var scopes: Dictionary = (cfg.get("selection_scopes", {}) as Dictionary).duplicate()
		if sc == "all" or not InkCanvas.SELECTION_POPUP_SCOPES.has(sc):
			cfg["selection"] = InkCanvas._sanitize_popup_items(items, InkCanvas.SELECTION_POPUP_CATALOG, InkCanvas.DEFAULT_SELECTION_POPUP_ITEMS)
			cfg["selection_scopes"] = {}
		else:
			scopes[sc] = InkCanvas._sanitize_popup_items(items, InkCanvas.get_selection_catalog_for_scope(sc), InkCanvas.get_default_selection_items_for_scope(sc))
			cfg["selection_scopes"] = scopes
	elif kind == "selection":
		cfg["selection"] = InkCanvas._sanitize_popup_items(items, InkCanvas.SELECTION_POPUP_CATALOG, InkCanvas.DEFAULT_SELECTION_POPUP_ITEMS)
		cfg["selection_scopes"] = {}
	elif kind == "text":
		cfg["text"] = InkCanvas._sanitize_popup_items(items, InkCanvas.TEXT_POPUP_CATALOG, InkCanvas.DEFAULT_TEXT_POPUP_ITEMS)
	elif kind == "touch":
		cfg["touch"] = InkCanvas._sanitize_popup_items(items, InkCanvas.TOUCH_MENU_CATALOG, InkCanvas.DEFAULT_TOUCH_MENU_ITEMS)
	workspace_settings["popup_toolbars"] = cfg
	_apply_popup_toolbars_to_all_canvases()
	if _toolbar_edit_mode:
		_rebuild_toolbar_edit_panel()
	if save_now:
		_save_workspace()


func _set_selection_popup_slider_visible(slider_id: String, on: bool) -> void:
	_push_tb_edit_undo()
	var cfg := _get_popup_toolbar_config()
	var sl_dict: Dictionary = (cfg.get("selection_sliders", {}) as Dictionary).duplicate()
	sl_dict[slider_id] = on
	cfg["selection_sliders"] = sl_dict
	workspace_settings["popup_toolbars"] = cfg
	_apply_popup_toolbars_to_all_canvases()
	if _toolbar_edit_mode:
		_rebuild_toolbar_edit_panel()
	_save_workspace()


func _set_text_popup_show_size(on: bool) -> void:
	_push_tb_edit_undo()
	var cfg := _get_popup_toolbar_config()
	cfg["text_show_size"] = on
	workspace_settings["popup_toolbars"] = cfg
	_apply_popup_toolbars_to_all_canvases()
	if _toolbar_edit_mode:
		_rebuild_toolbar_edit_panel()
	_save_workspace()


func _reset_popup_toolbar_to_default(kind: String) -> void:
	_push_tb_edit_undo()
	var cfg := _get_popup_toolbar_config()
	if kind.begins_with("selection:"):
		var sc := kind.substr(10)
		if sc == "all":
			cfg["selection"] = InkCanvas.DEFAULT_SELECTION_POPUP_ITEMS.duplicate()
			cfg["selection_scopes"] = {}
			cfg["selection_sliders"] = {}
		else:
			var scopes: Dictionary = (cfg.get("selection_scopes", {}) as Dictionary).duplicate()
			scopes[sc] = InkCanvas.get_default_selection_items_for_scope(sc)
			cfg["selection_scopes"] = scopes
	elif kind == "selection":
		cfg["selection"] = InkCanvas.DEFAULT_SELECTION_POPUP_ITEMS.duplicate()
		cfg["selection_scopes"] = {}
		cfg["selection_sliders"] = {}
	elif kind == "text":
		cfg["text"] = InkCanvas.DEFAULT_TEXT_POPUP_ITEMS.duplicate()
		cfg["text_show_size"] = true
	elif kind == "touch":
		cfg["touch"] = InkCanvas.DEFAULT_TOUCH_MENU_ITEMS.duplicate()
	workspace_settings["popup_toolbars"] = cfg
	_apply_popup_toolbars_to_all_canvases()
	if _toolbar_edit_mode:
		_rebuild_toolbar_edit_panel()
	_save_workspace()


func _snapshot_tb_edit_state() -> Dictionary:
	var pal_hex: Array[String] = []
	for c in palette_colors:
		pal_hex.append(c.to_html(false))
	return {
		"toolbar_items": _get_toolbar_items().duplicate(),
		"shape_slot_modes": _get_shape_slot_modes().duplicate(),
		"toolbar_groups": _get_toolbar_groups().duplicate(true),
		"popup_toolbars": _get_popup_toolbar_config().duplicate(true),
		"tool_presets": _get_tool_presets().duplicate(true),
		"palette": pal_hex
	}


func _restore_tb_edit_state(snap: Dictionary) -> void:
	if snap.has("shape_slot_modes"):
		workspace_settings["shape_slot_modes"] = (snap["shape_slot_modes"] as Array).duplicate()
	if snap.has("toolbar_groups"):
		workspace_settings["toolbar_groups"] = (snap["toolbar_groups"] as Dictionary).duplicate(true)
	if snap.has("popup_toolbars"):
		workspace_settings["popup_toolbars"] = (snap["popup_toolbars"] as Dictionary).duplicate(true)
	if snap.has("tool_presets"):
		workspace_settings["tool_presets"] = (snap["tool_presets"] as Array).duplicate(true)
	if snap.has("palette") and snap["palette"] is Array and not (snap["palette"] as Array).is_empty():
		var cols: Array[Color] = []
		for hx in (snap["palette"] as Array):
			cols.append(Color.html(str(hx)))
		_apply_color_palette_keep_popups(cols)
	var next_items: Array[String] = []
	for v in snap.get("toolbar_items", DEFAULT_TOOLBAR_ITEMS):
		next_items.append(str(v))
	_tb_editing_group_id = ""
	_tb_editing_slot_idx = -1
	_active_toolbar_group_id = ""
	_active_tool_preset_id = ""
	_saved_main_tool_settings.clear()
	_active_shape_slot = clampi(_active_shape_slot, 0, maxi(0, _get_shape_slot_modes().size() - 1))
	_set_toolbar_items(next_items, true)
	_apply_popup_toolbars_to_all_canvases()


func _push_tb_edit_undo() -> void:
	_tb_edit_undo.append(_snapshot_tb_edit_state())
	if _tb_edit_undo.size() > 30:
		_tb_edit_undo.pop_front()
	_tb_edit_redo.clear()
	_sync_tb_edit_undo_buttons()


func _undo_tb_edit() -> void:
	if _tb_edit_undo.is_empty():
		return
	_tb_edit_redo.append(_snapshot_tb_edit_state())
	var prev: Dictionary = _tb_edit_undo.pop_back()
	_restore_tb_edit_state(prev)
	_sync_tb_edit_undo_buttons()


func _redo_tb_edit() -> void:
	if _tb_edit_redo.is_empty():
		return
	_tb_edit_undo.append(_snapshot_tb_edit_state())
	var nxt: Dictionary = _tb_edit_redo.pop_back()
	_restore_tb_edit_state(nxt)
	_sync_tb_edit_undo_buttons()


func _sync_tb_edit_undo_buttons() -> void:
	if _tb_edit_undo_btn != null:
		_tb_edit_undo_btn.disabled = _tb_edit_undo.is_empty()
	if _tb_edit_redo_btn != null:
		_tb_edit_redo_btn.disabled = _tb_edit_redo.is_empty()


func _get_palette_colors_by_id(pal_id: String) -> Array[Color]:
	var out: Array[Color] = []
	for p in PRESET_COLOR_PALETTES:
		if str(p.get("id", "")) == pal_id:
			for hx in p.get("colors", []):
				out.append(Color.html(str(hx)))
			return out
	return out


func _make_layout_tool_preset(pid: String, pname: String, kind: String, icon: String, col_hex: String, size_dot: float, st: Dictionary, opacity_opt: float = -1.0) -> Dictionary:
	var d := {
		"id": pid,
		"name": pname,
		"tool_kind": kind,
		"icon": icon,
		"color": col_hex,
		"size_dot": clampf(size_dot, 0.0, 1.0),
		"settings": st
	}
	if opacity_opt >= 0.0:
		d["opacity"] = clampf(opacity_opt, 0.05, 1.0)
	return d


# A preset from one of the ready-made pens, in its own color.
func _pen_style_preset(pid: String, pname: String, style: String, col_hex: String, idx: int, extra: Dictionary = {}) -> Dictionary:
	var st := PenDynamics.STYLE_RESET.duplicate()
	for e: Dictionary in PenDynamics.STYLES:
		if e["name"] == style:
			st.merge(e, true)
	st.erase("name")
	st.erase("tip")
	st.merge({"color_index": idx, "color_hex": col_hex, "smoothing": float(st.get("smoothing", 0.35))}, true)
	st.merge(extra, true)
	return _make_layout_tool_preset(pid, pname, "pen", "pen", col_hex, clampf(float(st["brush_size"]) / 14.0, 0.08, 1.0), st)


func _get_custom_toolbar_presets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw: Variant = workspace_settings.get("custom_toolbar_presets", [])
	if raw is Array:
		for item in (raw as Array):
			if item is Dictionary:
				var d := item as Dictionary
				var pid := str(d.get("id", ""))
				if not pid.is_empty():
					out.append(d)
	return out


func _save_current_toolbar_as_preset(preset_name: String) -> Dictionary:
	var existing := _get_custom_toolbar_presets()
	var clean := preset_name.strip_edges()
	if clean.is_empty():
		clean = "Layout %d" % (existing.size() + 1)
	var pal_hex: Array[String] = []
	for c in palette_colors:
		pal_hex.append(c.to_html(false))
	var entry := {
		"id": "clp_%d_%d" % [Time.get_unix_time_from_system(), randi() % 10000],
		"name": clean,
		"toolbar_items": _get_toolbar_items().duplicate(),
		"tool_presets": _get_tool_presets().duplicate(true),
		"toolbar_groups": _get_toolbar_groups().duplicate(true),
		"shape_slot_modes": _get_shape_slot_modes().duplicate(),
		"palette": pal_hex
	}
	var out_arr: Array = []
	for e in existing:
		out_arr.append(e)
	out_arr.append(entry)
	workspace_settings["custom_toolbar_presets"] = out_arr
	_save_workspace()
	if _toolbar_edit_mode:
		_rebuild_toolbar_edit_panel()
	return entry


func _rename_custom_toolbar_preset(pid: String, new_name: String) -> void:
	var clean := new_name.strip_edges()
	if clean.is_empty():
		return
	var existing := _get_custom_toolbar_presets()
	var out_arr: Array = []
	for e in existing:
		var ed := e.duplicate(true)
		if str(ed.get("id", "")) == pid:
			ed["name"] = clean
		out_arr.append(ed)
	workspace_settings["custom_toolbar_presets"] = out_arr
	_save_workspace()
	if _toolbar_edit_mode:
		_rebuild_toolbar_edit_panel()


func _delete_custom_toolbar_preset(pid: String) -> void:
	var existing := _get_custom_toolbar_presets()
	var out_arr: Array = []
	for e in existing:
		if str(e.get("id", "")) != pid:
			out_arr.append(e)
	workspace_settings["custom_toolbar_presets"] = out_arr
	_save_workspace()
	if _toolbar_edit_mode:
		_rebuild_toolbar_edit_panel()


func _apply_custom_toolbar_preset(pid: String) -> void:
	var found: Dictionary = {}
	for e in _get_custom_toolbar_presets():
		if str(e.get("id", "")) == pid:
			found = e
			break
	if found.is_empty():
		return
	_push_tb_edit_undo()
	_tb_editing_group_id = ""
	_tb_editing_slot_idx = -1
	_active_toolbar_group_id = ""
	_active_tool_preset_id = ""
	_saved_main_tool_settings.clear()
	_active_shape_slot = 0
	if found.has("palette") and found["palette"] is Array and not (found["palette"] as Array).is_empty():
		var cols: Array[Color] = []
		for hx in (found["palette"] as Array):
			cols.append(Color.html(str(hx)))
		_apply_color_palette_keep_popups(cols)
	workspace_settings["shape_slot_modes"] = (found.get("shape_slot_modes", ["line"]) as Array).duplicate()
	workspace_settings["toolbar_groups"] = (found.get("toolbar_groups", {}) as Dictionary).duplicate(true)
	workspace_settings["tool_presets"] = _keep_own_presets(found.get("tool_presets", []))
	var next_items: Array[String] = []
	for v in found.get("toolbar_items", DEFAULT_TOOLBAR_ITEMS):
		next_items.append(str(v))
	_set_toolbar_items(next_items, true)


const ART_LAYOUT_IDS := ["art_studio", "painting", "sketchbook", "comic_ink", "lettering", "minimal_art"]
const BUILTIN_LAYOUTS := [
	["default", "Default", "The everyday tools"],
	["minimal", "Minimal", "Just the essentials"],
	["compact_pro", "Compact Pro", "Related tools share a button"],
	["lecture", "Lecture", "Three pens and two highlighters"],
	["stem", "STEM & EE", "Arrows, axes, grid and formula box"],
	["circuit_lab", "Circuit Lab", "Wires, signals and IC blocks"],
	["study", "PDF Study", "Four highlighters, text and snapshot"],
	["math_proof", "Math Proofs", "Boxes, implications and axes"],
	["whiteboard", "Whiteboard", "Thick markers and arrows"],
	["journaling", "Bullet Journal", "Fountain pen and habit grid"],
	["sketch", "Diagram", "Filled shapes and curves"],
	["art_studio", "Art Studio", "Brushes, eyedropper, symmetry and reference"],
	["painting", "Painting", "Watercolor, oil, mixer, brush shelf and reference"],
	["sketchbook", "Sketchbook", "Pencil, charcoal, shading, eyedropper and guides"],
	["minimal_art", "Minimal Studio", "Pen, eraser, brushes, eyedropper and colors"],
	["comic_ink", "Drawing", "Pencil, inking pen, brush and curves"],
	["lettering", "Hand Lettering", "Broad nib, copperplate, brush, guide lines"],
	["planner", "Planner", "Stickers, washi tape and boxes"],
	["meeting", "Meeting", "Notes, to-dos, decisions, open questions"],
	["mindmap", "Mind Map", "Bubbles, branches and headings"],
	["geometry", "Geometry", "Pencil, construction lines and figures"],
	["languages", "Languages", "One color per word class"],
	["lab", "Lab & Biology", "Sketch, label, dash and shade"],
	["marking", "Marking", "Red pen, ticks, praise stickers"],
	["reader", "Reader", "Few tools for reading along"],
	["all", "All Tools", "Everything at once"]
]


func _builtin_layout(preset_id: String) -> Dictionary:
	var next_items: Array[String] = []
	var new_presets: Array = []
	var new_groups: Dictionary = {}
	var target_pal_id := "classic"

	match preset_id:
		"minimal":
			target_pal_id = "minimal_trio"
			next_items = ["pen", "highlighter", "eraser", "select", "spacer", "colors", "spacer", "sizes"]
		"compact_pro":
			target_pal_id = "nordic_frost"
			new_groups = {
				"g1": {"name": "Highlights", "tools": ["highlighter", "hull_highlighter"], "active": "highlighter"},
				"g2": {"name": "Erasers", "tools": ["eraser", "lasso_eraser"], "active": "eraser"},
				"g3": {"name": "Select & Space", "tools": ["select", "rect_select", "vspace"], "active": "select"},
				"g4": {"name": "Shapes", "tools": ["shape_line", "shape_arrow", "shape_rect", "shape_circle", "shape_curve"], "active": "shape_arrow"}
			}
			next_items = ["pen", "group:g1", "group:g2", "group:g3", "group:g4", "text", "spacer", "colors", "spacer", "sizes"]
		"lecture":
			target_pal_id = "classic"
			new_presets = [
				_make_layout_tool_preset("lp_lec_ink", "Fine Ink", "pen", "pen", "111827", 0.14, {"brush_size": 1.8, "color_index": 0, "color_hex": "111827", "smoothing": 0.3}),
				_make_layout_tool_preset("lp_lec_blue", "Blue Note", "pen", "pen", "1e40af", 0.20, {"brush_size": 2.2, "color_index": 1, "color_hex": "1e40af", "smoothing": 0.3}),
				_make_layout_tool_preset("lp_lec_red", "Red Emphasis", "pen", "pen", "dc2626", 0.24, {"brush_size": 2.5, "color_index": 2, "color_hex": "dc2626", "smoothing": 0.3}),
				_make_layout_tool_preset("lp_lec_hl", "Yellow HL", "highlighter", "highlighter", "d97706", 0.45, {"highlighter_size": 22.0, "highlighter_color_index": 4, "color_hex": "d97706", "highlighter_opacity": 0.36}, 0.36),
				_make_layout_tool_preset("lp_lec_rhl", "Box Highlight", "hull_highlighter", "rect_highlighter_rounded", "15803d", 0.0, {"hull_highlighter_rect_mode": true, "highlighter_color_index": 3, "color_hex": "15803d", "hull_highlighter_opacity": 0.28, "rect_highlight_corner_radius": 12.0}, 0.28)
			]
			new_groups = {
				"g1": {"name": "Organize", "tools": ["select", "rect_select", "vspace"], "active": "select"}
			}
			next_items = ["preset:lp_lec_ink", "preset:lp_lec_blue", "preset:lp_lec_red", "preset:lp_lec_hl", "preset:lp_lec_rhl", "eraser", "group:g1", "spacer", "colors", "spacer", "sizes"]
		"stem":
			target_pal_id = "circuit_signals"
			new_presets = [
				_make_layout_tool_preset("lp_stem_pen", "Fine Ink", "pen", "pen", "111827", 0.12, {"brush_size": 1.6, "color_index": 0, "color_hex": "111827", "smoothing": 0.25}),
				_make_layout_tool_preset("lp_stem_red", "Signal Red", "pen", "pen", "dc2626", 0.22, {"brush_size": 2.2, "color_index": 1, "color_hex": "dc2626", "smoothing": 0.25}),
				_make_layout_tool_preset("lp_stem_arr", "Arrow", "shape", "shape_arrow", "2563eb", 0.20, {"line_shape_mode": "arrow", "brush_size": 2.2, "color_index": 2, "color_hex": "2563eb", "arrow_head_scale": 1.0, "arrow_head_style": 0}),
				_make_layout_tool_preset("lp_stem_coord", "Coord Axes", "shape", "shape_coords", "111827", 0.16, {"line_shape_mode": "coords", "brush_size": 1.8, "color_index": 0, "color_hex": "111827", "coord_axes_mode": 0, "coord_arrows": 1, "coord_ticks": true}),
				_make_layout_tool_preset("lp_stem_grid", "Square Grid", "shape", "layout_grid", "111827", 0.14, {"line_shape_mode": "grid", "brush_size": 1.5, "color_index": 0, "color_hex": "111827", "grid_shape_rows": 4, "grid_shape_cols": 4}),
				_make_layout_tool_preset("lp_stem_box", "Formula Box", "shape", "shape_rect_rounded", "2563eb", 0.18, {"line_shape_mode": "rect", "brush_size": 2.0, "color_index": 2, "color_hex": "2563eb", "shape_corner_radius": 14.0, "shape_fill_enabled": true, "fill_opacity": 0.12}),
				_make_layout_tool_preset("lp_stem_er_s", "Stroke Eraser", "eraser", "eraser_stroke", "", 0.30, {"eraser_partial": false, "eraser_radius_px": 16.0, "eraser_affects_highlighters": true})
			]
			next_items = ["preset:lp_stem_pen", "preset:lp_stem_red", "preset:lp_stem_arr", "preset:lp_stem_coord", "preset:lp_stem_grid", "preset:lp_stem_box", "eraser", "preset:lp_stem_er_s", "select", "spacer", "colors", "spacer", "sizes"]
		"circuit_lab":
			target_pal_id = "theme_cassette"
			new_presets = [
				_make_layout_tool_preset("lp_cir_wire", "Wire Ink", "pen", "pen", "1c1917", 0.14, {"brush_size": 1.8, "color_index": 0, "color_hex": "1c1917", "smoothing": 0.25}),
				_make_layout_tool_preset("lp_cir_vcc", "VCC Red", "pen", "pen", "dc2626", 0.22, {"brush_size": 2.2, "color_index": 4, "color_hex": "dc2626", "smoothing": 0.25}),
				_make_layout_tool_preset("lp_cir_sig", "Signal Arrow", "shape", "shape_arrow", "0d9488", 0.20, {"line_shape_mode": "arrow", "brush_size": 2.0, "color_index": 3, "color_hex": "0d9488"}),
				_make_layout_tool_preset("lp_cir_ic", "IC Block", "shape", "shape_rect", "ea580c", 0.18, {"line_shape_mode": "rect", "brush_size": 2.0, "color_index": 1, "color_hex": "ea580c", "shape_corner_radius": 0.0, "shape_fill_enabled": true, "fill_opacity": 0.12}),
				_make_layout_tool_preset("lp_cir_scope", "Scope Axes", "shape", "shape_coords", "1c1917", 0.16, {"line_shape_mode": "coords", "brush_size": 1.8, "color_index": 0, "color_hex": "1c1917", "coord_axes_mode": 0, "coord_ticks": true}),
				_make_layout_tool_preset("lp_cir_grid", "Pin Grid", "shape", "layout_grid", "57534e", 0.12, {"line_shape_mode": "grid", "brush_size": 1.4, "color_index": 5, "color_hex": "57534e", "grid_shape_rows": 6, "grid_shape_cols": 6})
			]
			new_groups = {
				"g1": {"name": "Cleanup", "tools": ["eraser", "lasso_eraser", "vspace"], "active": "eraser"},
				"g2": {"name": "Select", "tools": ["select", "rect_select", "screenshot"], "active": "rect_select"}
			}
			next_items = ["preset:lp_cir_wire", "preset:lp_cir_vcc", "preset:lp_cir_sig", "preset:lp_cir_ic", "preset:lp_cir_scope", "preset:lp_cir_grid", "group:g1", "group:g2", "spacer", "colors"]
		"study":
			target_pal_id = "pastel_study"
			new_presets = [
				_make_layout_tool_preset("lp_stu_pen", "Study Pen", "pen", "pen", "334155", 0.16, {"brush_size": 2.0, "color_index": 0, "color_hex": "334155", "smoothing": 0.35}),
				_make_layout_tool_preset("lp_stu_hl1", "Warm HL", "highlighter", "highlighter", "fbbf24", 0.50, {"highlighter_size": 24.0, "highlighter_color_index": 4, "color_hex": "fbbf24", "highlighter_opacity": 0.40}, 0.40),
				_make_layout_tool_preset("lp_stu_hl2", "Rose HL", "highlighter", "highlighter", "f472b6", 0.50, {"highlighter_size": 24.0, "highlighter_color_index": 2, "color_hex": "f472b6", "highlighter_opacity": 0.38}, 0.38),
				_make_layout_tool_preset("lp_stu_rhl", "Rounded Box HL", "hull_highlighter", "rect_highlighter_rounded", "34d399", 0.0, {"hull_highlighter_rect_mode": true, "highlighter_color_index": 3, "color_hex": "34d399", "hull_highlighter_opacity": 0.32, "rect_highlight_corner_radius": 10.0}, 0.32),
				_make_layout_tool_preset("lp_stu_lhl", "Area HL", "hull_highlighter", "lasso_highlighter", "818cf8", 0.0, {"hull_highlighter_rect_mode": false, "highlighter_color_index": 1, "color_hex": "818cf8", "hull_highlighter_opacity": 0.34}, 0.34)
			]
			next_items = ["preset:lp_stu_pen", "preset:lp_stu_hl1", "preset:lp_stu_hl2", "preset:lp_stu_rhl", "preset:lp_stu_lhl", "text", "screenshot", "eraser", "select", "spacer", "colors", "spacer", "sizes"]
		"math_proof":
			target_pal_id = "solarized"
			new_presets = [
				_make_layout_tool_preset("lp_mth_pen", "Fine Proof Pen", "pen", "pen", "073642", 0.12, {"brush_size": 1.5, "color_index": 0, "color_hex": "073642", "smoothing": 0.25}),
				_make_layout_tool_preset("lp_mth_def", "Definition Box", "shape", "shape_rect_rounded", "268bd2", 0.18, {"line_shape_mode": "rect", "brush_size": 2.0, "color_index": 1, "color_hex": "268bd2", "shape_corner_radius": 12.0, "shape_fill_enabled": true, "fill_opacity": 0.14}),
				_make_layout_tool_preset("lp_mth_thm", "Theorem Box", "shape", "shape_rect_rounded", "d33682", 0.18, {"line_shape_mode": "rect", "brush_size": 2.0, "color_index": 6, "color_hex": "d33682", "shape_corner_radius": 12.0, "shape_fill_enabled": true, "fill_opacity": 0.12}),
				_make_layout_tool_preset("lp_mth_arr", "Implication", "shape", "shape_arrow", "cb4b16", 0.24, {"line_shape_mode": "arrow", "brush_size": 2.4, "color_index": 5, "color_hex": "cb4b16", "arrow_head_scale": 1.1}),
				_make_layout_tool_preset("lp_mth_dash", "Dashed Line", "shape", "shape_line", "2aa198", 0.16, {"line_shape_mode": "line", "brush_size": 1.8, "color_index": 2, "color_hex": "2aa198", "line_dashed": true}),
				_make_layout_tool_preset("lp_mth_ax", "Axes", "shape", "shape_coords", "073642", 0.16, {"line_shape_mode": "coords", "brush_size": 1.8, "color_index": 0, "color_hex": "073642", "coord_axes_mode": 0, "coord_ticks": true})
			]
			next_items = ["preset:lp_mth_pen", "preset:lp_mth_def", "preset:lp_mth_thm", "preset:lp_mth_arr", "preset:lp_mth_dash", "preset:lp_mth_ax", "vspace", "eraser", "select", "spacer", "colors", "spacer", "sizes"]
		"whiteboard":
			target_pal_id = "theme_light"
			new_presets = [
				_make_layout_tool_preset("lp_wb_blk", "Chisel Black", "pen", "pen", "0f172a", 0.36, {"brush_size": 3.8, "color_index": 0, "color_hex": "0f172a", "width_dynamics_mode": 5, "smoothing": 0.35}),
				_make_layout_tool_preset("lp_wb_blu", "Blue Marker", "pen", "pen", "2563eb", 0.34, {"brush_size": 3.5, "color_index": 1, "color_hex": "2563eb", "smoothing": 0.35}),
				_make_layout_tool_preset("lp_wb_red", "Red Marker", "pen", "pen", "ef4444", 0.34, {"brush_size": 3.5, "color_index": 2, "color_hex": "ef4444", "smoothing": 0.35}),
				_make_layout_tool_preset("lp_wb_arr", "Quick Arrow", "shape", "shape_arrow", "ef4444", 0.28, {"line_shape_mode": "arrow", "brush_size": 3.0, "color_index": 2, "color_hex": "ef4444"}),
				_make_layout_tool_preset("lp_wb_hl", "Callout HL", "hull_highlighter", "rect_highlighter_rounded", "10b981", 0.0, {"hull_highlighter_rect_mode": true, "highlighter_color_index": 3, "color_hex": "10b981", "hull_highlighter_opacity": 0.30, "rect_highlight_corner_radius": 14.0}, 0.30)
			]
			new_groups = {
				"g1": {"name": "Wipe", "tools": ["eraser", "lasso_eraser"], "active": "eraser"},
				"g2": {"name": "Arrange", "tools": ["select", "vspace", "screenshot"], "active": "select"}
			}
			next_items = ["preset:lp_wb_blk", "preset:lp_wb_blu", "preset:lp_wb_red", "preset:lp_wb_arr", "preset:lp_wb_hl", "group:g1", "group:g2", "spacer", "colors"]
		"journaling":
			target_pal_id = "theme_matcha"
			new_presets = [
				_make_layout_tool_preset("lp_jrn_pen", "Fountain Pen", "pen", "pen", "2c2620", 0.16, {"brush_size": 1.9, "color_index": 0, "color_hex": "2c2620", "width_dynamics_mode": 19, "stroke_taper_mode": 1, "smoothing": 0.40}),
				_make_layout_tool_preset("lp_jrn_hl1", "Matcha HL", "highlighter", "highlighter", "4d8f5e", 0.45, {"highlighter_size": 22.0, "highlighter_color_index": 1, "color_hex": "4d8f5e", "highlighter_opacity": 0.34}, 0.34),
				_make_layout_tool_preset("lp_jrn_hl2", "Honey HL", "highlighter", "highlighter", "d49a3a", 0.45, {"highlighter_size": 22.0, "highlighter_color_index": 3, "color_hex": "d49a3a", "highlighter_opacity": 0.36}, 0.36),
				_make_layout_tool_preset("lp_jrn_grid", "Habit Grid", "shape", "layout_grid", "2c2620", 0.12, {"line_shape_mode": "grid", "brush_size": 1.4, "color_index": 0, "color_hex": "2c2620", "grid_shape_rows": 5, "grid_shape_cols": 7}),
				_make_layout_tool_preset("lp_jrn_card", "Journal Card", "shape", "shape_rect_rounded", "b06f44", 0.18, {"line_shape_mode": "rect", "brush_size": 1.8, "color_index": 2, "color_hex": "b06f44", "shape_corner_radius": 16.0, "shape_fill_enabled": true, "fill_opacity": 0.14})
			]
			new_groups = {
				"g1": {"name": "Layout", "tools": ["text", "vspace", "select"], "active": "text"}
			}
			next_items = ["preset:lp_jrn_pen", "preset:lp_jrn_hl1", "preset:lp_jrn_hl2", "preset:lp_jrn_grid", "preset:lp_jrn_card", "group:g1", "eraser", "spacer", "colors"]
		"sketch":
			target_pal_id = "botanical"
			new_presets = [
				_make_layout_tool_preset("lp_sk_fine", "Sketch Pen", "pen", "pen", "292524", 0.22, {"brush_size": 2.4, "color_index": 0, "color_hex": "292524", "width_dynamics_mode": 21, "ink_effect": 1, "ink_strength": 0.7, "stroke_taper_mode": 1, "smoothing": 0.4}),
				_make_layout_tool_preset("lp_sk_bold", "Bold Ink", "pen", "pen", "292524", 0.50, {"brush_size": 5.2, "color_index": 0, "color_hex": "292524", "smoothing": 0.4}),
				_make_layout_tool_preset("lp_sk_circ", "Filled Circle", "shape", "shape_circle", "166534", 0.22, {"line_shape_mode": "circle", "brush_size": 2.2, "color_index": 1, "color_hex": "166534", "shape_fill_enabled": true, "fill_opacity": 0.22}),
				_make_layout_tool_preset("lp_sk_rect", "Rounded Rect", "shape", "shape_rect_rounded", "c2410c", 0.22, {"line_shape_mode": "rect", "brush_size": 2.2, "color_index": 2, "color_hex": "c2410c", "shape_corner_radius": 16.0, "shape_fill_enabled": true, "fill_opacity": 0.20}),
				_make_layout_tool_preset("lp_sk_tri", "Rounded Tri", "shape", "shape_triangle_rounded", "a16207", 0.22, {"line_shape_mode": "triangle", "brush_size": 2.2, "color_index": 3, "color_hex": "a16207", "shape_corner_radius": 14.0, "shape_fill_enabled": true, "fill_opacity": 0.20}),
				_make_layout_tool_preset("lp_sk_curv", "Spline", "shape", "shape_curve", "292524", 0.22, {"line_shape_mode": "curve", "brush_size": 2.2, "color_index": 0, "color_hex": "292524"})
			]
			next_items = ["preset:lp_sk_fine", "preset:lp_sk_bold", "preset:lp_sk_circ", "preset:lp_sk_rect", "preset:lp_sk_tri", "preset:lp_sk_curv", "eraser", "select", "spacer", "colors", "spacer", "sizes"]
		"art_studio":
			target_pal_id = "artist_gouache"
			next_items = ["pen", "eraser", "lasso_eraser", "spacer", "select", "spacer", "brushes", "pick", "sym", "reference", "toolbox", "spacer", "colors", "spacer", "sizes"]
		"minimal_art":
			target_pal_id = "artist_gouache"
			next_items = ["pen", "eraser", "select", "spacer", "brushes", "pick", "spacer", "colors", "spacer", "sizes"]
		"painting":
			target_pal_id = "artist_gouache"
			new_presets = [
				_pen_style_preset("lp_pnt_wc", "Watercolor", "Watercolor", "1d4ed8", 6),
				_pen_style_preset("lp_pnt_oil", "Oil Paint", "Oil Paint", "c2410c", 2),
				_pen_style_preset("lp_pnt_mix", "Oil Mixer", "Oil Mixer", "1c1917", 0),
			]
			next_items = ["preset:lp_pnt_wc", "preset:lp_pnt_oil", "preset:lp_pnt_mix", "eraser", "select", "spacer", "brushes", "pick", "reference", "spacer", "colors", "spacer", "sizes"]
		"sketchbook":
			target_pal_id = "botanical"
			new_presets = [
				_pen_style_preset("lp_skb_pen", "Pencil", "Pencil", "292524", 0),
				_pen_style_preset("lp_skb_cha", "Charcoal", "Charcoal", "1c1917", 0),
				_pen_style_preset("lp_skb_shd", "Shading", "Shading", "475569", 5),
				_pen_style_preset("lp_skb_ink", "Fine Ink", "Fineliner", "111827", 0),
			]
			next_items = ["preset:lp_skb_pen", "preset:lp_skb_cha", "preset:lp_skb_shd", "preset:lp_skb_ink", "eraser", "select", "spacer", "brushes", "pick", "guide", "reference", "spacer", "colors", "spacer", "sizes"]
		"comic_ink":
			target_pal_id = "artist_gouache"
			new_presets = [
				_pen_style_preset("lp_cm_pencil", "Pencil", "Pencil", "1c1917", 0),
				_make_layout_tool_preset("lp_cm_gpen", "G-Pen Fine", "pen", "pen", "1c1917", 0.14, {"brush_size": 1.6, "color_index": 0, "color_hex": "1c1917", "width_dynamics_mode": 14, "stroke_taper_mode": 6, "smoothing": 0.35}),
				_make_layout_tool_preset("lp_cm_brush", "Brush Pen", "pen", "pen", "1c1917", 0.46, {"brush_size": 4.8, "color_index": 0, "color_hex": "1c1917", "width_dynamics_mode": 20, "stroke_taper_mode": 5, "smoothing": 0.45}),
				_make_layout_tool_preset("lp_cm_bub", "Bubble Box", "shape", "shape_rect_rounded", "1c1917", 0.20, {"line_shape_mode": "rect", "brush_size": 2.2, "color_index": 0, "color_hex": "1c1917", "shape_corner_radius": 24.0, "shape_fill_enabled": true, "fill_opacity": 0.16}),
				_make_layout_tool_preset("lp_cm_curv", "Spline Ink", "shape", "shape_curve", "1c1917", 0.20, {"line_shape_mode": "curve", "brush_size": 2.0, "color_index": 0, "color_hex": "1c1917"}),
				_pen_style_preset("lp_cm_area", "Flat Color", "Filled Area", "1d4ed8", 6, {"brush_size": 1.0, "fill_opacity": 0.5})
			]
			new_groups = {
				"g1": {"name": "Shapes", "tools": ["shape_circle", "shape_rect", "shape_triangle", "shape_arrow"], "active": "shape_circle"},
				"g2": {"name": "Erase & Sel", "tools": ["eraser", "lasso_eraser", "select"], "active": "eraser"}
			}
			next_items = ["preset:lp_cm_pencil", "preset:lp_cm_gpen", "preset:lp_cm_brush", "preset:lp_cm_area", "preset:lp_cm_bub", "preset:lp_cm_curv", "group:g1", "group:g2", "spacer", "colors", "spacer", "sizes"]
		"lettering":
			target_pal_id = "espresso_gold"
			new_presets = [
				_pen_style_preset("lp_let_broad", "Broad Nib", "Calligraphy", "1c1410", 0, {"brush_size": 7.0}),
				_pen_style_preset("lp_let_copper", "Copperplate", "Copperplate", "1c1410", 0),
				_pen_style_preset("lp_let_brush", "Brush Script", "Brush Pen", "7c2d12", 1, {"brush_size": 8.0}),
				_pen_style_preset("lp_let_head", "Headline", "Marker", "ca8a04", 2),
				_make_layout_tool_preset("lp_let_rule", "Guide Lines", "shape", "shape_line", "475569", 0.08, {"line_shape_mode": "line", "brush_size": 1.0, "color_index": 3, "color_hex": "475569", "line_dashed": true})
			]
			next_items = ["preset:lp_let_broad", "preset:lp_let_copper", "preset:lp_let_brush", "preset:lp_let_head", "preset:lp_let_rule", "spacer", "eraser", "select", "undo", "spacer", "colors", "spacer", "sizes"]
		"planner":
			target_pal_id = "pastel_study"
			new_presets = [
				_pen_style_preset("lp_pla_pen", "Day Pen", "Fineliner", "334155", 0),
				_make_layout_tool_preset("lp_pla_washi", "Washi Tape", "highlighter", "highlighter", "f472b6", 0.8, {"highlighter_size": 30.0, "highlighter_color_index": 2, "color_hex": "f472b6", "highlighter_opacity": 0.45}, 0.45),
				_make_layout_tool_preset("lp_pla_event", "Event Box", "shape", "shape_rect_rounded", "818cf8", 0.16, {"line_shape_mode": "rect", "brush_size": 1.8, "color_index": 1, "color_hex": "818cf8", "shape_corner_radius": 12.0, "shape_fill_enabled": true, "fill_opacity": 0.22}),
				_make_layout_tool_preset("lp_pla_week", "Week Grid", "shape", "layout_grid", "334155", 0.12, {"line_shape_mode": "grid", "brush_size": 1.3, "color_index": 0, "color_hex": "334155", "grid_shape_rows": 2, "grid_shape_cols": 7})
			]
			next_items = ["preset:lp_pla_pen", "preset:lp_pla_washi", "preset:lp_pla_event", "preset:lp_pla_week", "text", "spacer", "sticker", "image", "spacer", "eraser", "select", "spacer", "colors"]
		"meeting":
			target_pal_id = "classic"
			new_presets = [
				_pen_style_preset("lp_mee_pen", "Notes", "Fineliner", "111827", 0),
				_pen_style_preset("lp_mee_head", "Topic", "Felt Tip", "1e40af", 1),
				_make_layout_tool_preset("lp_mee_todo", "To-Do Box", "shape", "shape_rect_rounded", "dc2626", 0.16, {"line_shape_mode": "rect", "brush_size": 1.8, "color_index": 2, "color_hex": "dc2626", "shape_corner_radius": 4.0, "shape_fill_enabled": false}),
				_make_layout_tool_preset("lp_mee_dec", "Decision", "highlighter", "highlighter", "15803d", 0.45, {"highlighter_size": 22.0, "highlighter_color_index": 3, "color_hex": "15803d", "highlighter_opacity": 0.32}, 0.32),
				_make_layout_tool_preset("lp_mee_open", "Open Question", "highlighter", "highlighter", "d97706", 0.45, {"highlighter_size": 22.0, "highlighter_color_index": 4, "color_hex": "d97706", "highlighter_opacity": 0.36}, 0.36),
				_make_layout_tool_preset("lp_mee_arr", "Follow-Up", "shape", "shape_arrow", "1e40af", 0.18, {"line_shape_mode": "arrow", "brush_size": 2.0, "color_index": 1, "color_hex": "1e40af"})
			]
			next_items = ["preset:lp_mee_pen", "preset:lp_mee_head", "preset:lp_mee_todo", "preset:lp_mee_arr", "preset:lp_mee_dec", "preset:lp_mee_open", "text", "spacer", "eraser", "select", "vspace", "spacer", "undo", "redo"]
		"mindmap":
			target_pal_id = "theme_midnight"
			new_presets = [
				_pen_style_preset("lp_mm_pen", "Small Notes", "Fineliner", "111827", 0),
				_pen_style_preset("lp_mm_head", "Main Idea", "Felt Tip", "111827", 0, {"brush_size": 5.0}),
				_make_layout_tool_preset("lp_mm_bub", "Bubble", "shape", "shape_circle", "3b82f6", 0.2, {"line_shape_mode": "circle", "brush_size": 2.4, "color_index": 1, "color_hex": "3b82f6", "shape_fill_enabled": true, "fill_opacity": 0.14}),
				_make_layout_tool_preset("lp_mm_card", "Card", "shape", "shape_rect_rounded", "8b5cf6", 0.2, {"line_shape_mode": "rect", "brush_size": 2.2, "color_index": 3, "color_hex": "8b5cf6", "shape_corner_radius": 14.0, "shape_fill_enabled": true, "fill_opacity": 0.14}),
				_pen_style_preset("lp_mm_branch", "Branch", "Steady Line", "0ea5e9", 2, {"brush_size": 4.5, "stroke_taper_mode": 7, "stroke_taper_strength": 0.75}),
				_make_layout_tool_preset("lp_mm_link", "Link", "shape", "shape_arrow", "f59e0b", 0.16, {"line_shape_mode": "arrow", "brush_size": 1.8, "color_index": 4, "color_hex": "f59e0b", "line_dashed": true})
			]
			next_items = ["preset:lp_mm_pen", "preset:lp_mm_head", "preset:lp_mm_bub", "preset:lp_mm_card", "preset:lp_mm_branch", "preset:lp_mm_link", "spacer", "eraser", "select", "vspace", "spacer", "colors"]
		"geometry":
			target_pal_id = "circuit_signals"
			new_presets = [
				_pen_style_preset("lp_geo_pencil", "Pencil", "Pencil", "111827", 0, {"brush_size": 1.6}),
				_make_layout_tool_preset("lp_geo_line", "Edge", "shape", "shape_line", "111827", 0.18, {"line_shape_mode": "line", "brush_size": 2.0, "color_index": 0, "color_hex": "111827", "line_dashed": false}),
				_make_layout_tool_preset("lp_geo_help", "Construction", "shape", "shape_line", "2563eb", 0.1, {"line_shape_mode": "line", "brush_size": 1.1, "color_index": 2, "color_hex": "2563eb", "line_dashed": true}),
				_make_layout_tool_preset("lp_geo_circ", "Circle", "shape", "shape_circle", "111827", 0.18, {"line_shape_mode": "circle", "brush_size": 1.8, "color_index": 0, "color_hex": "111827", "shape_fill_enabled": false}),
				_make_layout_tool_preset("lp_geo_tri", "Triangle", "shape", "shape_triangle", "111827", 0.18, {"line_shape_mode": "triangle", "brush_size": 1.8, "color_index": 0, "color_hex": "111827", "shape_corner_radius": 0.0, "shape_fill_enabled": false}),
				_pen_style_preset("lp_geo_area", "Shade Area", "Filled Area", "16a34a", 3),
				_make_layout_tool_preset("lp_geo_axes", "Axes", "shape", "shape_coords", "111827", 0.16, {"line_shape_mode": "coords", "brush_size": 1.6, "color_index": 0, "color_hex": "111827", "coord_axes_mode": 0, "coord_ticks": true})
			]
			next_items = ["preset:lp_geo_pencil", "preset:lp_geo_line", "preset:lp_geo_help", "preset:lp_geo_circ", "preset:lp_geo_tri", "preset:lp_geo_area", "preset:lp_geo_axes", "spacer", "eraser", "select", "spacer", "colors", "spacer", "sizes"]
		"languages":
			target_pal_id = "pastel_study"
			new_presets = [
				_pen_style_preset("lp_lan_pen", "Write", "Ballpoint", "334155", 0),
				_pen_style_preset("lp_lan_small", "Translation", "Small Notes", "818cf8", 1)
			]
			for w in [["verb", "Verbs", "f472b6", 2], ["noun", "Nouns", "818cf8", 1], ["adj", "Adjectives", "34d399", 3], ["gram", "Grammar", "fbbf24", 4]]:
				new_presets.append(_make_layout_tool_preset("lp_lan_" + w[0], w[1], "highlighter", "highlighter", w[2], 0.45, {"highlighter_size": 20.0, "highlighter_color_index": w[3], "color_hex": w[2], "highlighter_opacity": 0.4}, 0.4))
			next_items = ["preset:lp_lan_pen", "preset:lp_lan_small", "spacer", "preset:lp_lan_verb", "preset:lp_lan_noun", "preset:lp_lan_adj", "preset:lp_lan_gram", "spacer", "text", "eraser", "select", "spacer", "undo", "redo"]
		"lab":
			target_pal_id = "botanical"
			new_presets = [
				_pen_style_preset("lp_lab_pencil", "Sketch", "Pencil", "292524", 0),
				_pen_style_preset("lp_lab_out", "Outline", "Steady Line", "292524", 0),
				_pen_style_preset("lp_lab_area", "Shade", "Filled Area", "166534", 1),
				_pen_style_preset("lp_lab_dash", "Hidden Edge", "Dashed", "292524", 0, {"brush_size": 1.5}),
				_make_layout_tool_preset("lp_lab_label", "Label Line", "shape", "shape_line", "c2410c", 0.1, {"line_shape_mode": "line", "brush_size": 1.2, "color_index": 2, "color_hex": "c2410c", "line_dashed": false}),
				_make_layout_tool_preset("lp_lab_table", "Table", "shape", "layout_grid", "292524", 0.12, {"line_shape_mode": "grid", "brush_size": 1.3, "color_index": 0, "color_hex": "292524", "grid_shape_rows": 5, "grid_shape_cols": 3})
			]
			next_items = ["preset:lp_lab_pencil", "preset:lp_lab_out", "preset:lp_lab_area", "preset:lp_lab_dash", "preset:lp_lab_label", "text", "preset:lp_lab_table", "image", "spacer", "eraser", "select", "spacer", "colors", "spacer", "sizes"]
		"marking":
			target_pal_id = "classic"
			new_presets = [
				_pen_style_preset("lp_mar_red", "Red Pen", "Ballpoint", "dc2626", 2, {"brush_size": 2.4}),
				_pen_style_preset("lp_mar_green", "Praise", "Fountain", "15803d", 3),
				_make_layout_tool_preset("lp_mar_ring", "Ring It", "shape", "shape_circle", "dc2626", 0.2, {"line_shape_mode": "circle", "brush_size": 2.4, "color_index": 2, "color_hex": "dc2626", "shape_fill_enabled": false}),
				_make_layout_tool_preset("lp_mar_arrow", "Point At", "shape", "shape_arrow", "1e40af", 0.2, {"line_shape_mode": "arrow", "brush_size": 2.4, "color_index": 1, "color_hex": "1e40af"}),
				_make_layout_tool_preset("lp_mar_hl", "Look Here", "hull_highlighter", "rect_highlighter_rounded", "d97706", 0.0, {"hull_highlighter_rect_mode": true, "highlighter_color_index": 4, "color_hex": "d97706", "hull_highlighter_opacity": 0.3, "rect_highlight_corner_radius": 8.0}, 0.3)
			]
			next_items = ["preset:lp_mar_red", "preset:lp_mar_green", "preset:lp_mar_ring", "preset:lp_mar_arrow", "preset:lp_mar_hl", "text", "spacer", "sticker", "spacer", "eraser", "select", "undo"]
		"reader":
			target_pal_id = "pastel_study"
			next_items = ["highlighter", "hull_highlighter", "pen", "eraser", "spacer", "screenshot", "undo", "redo", "spacer", "colors"]
		"all":
			target_pal_id = "full_spectrum"
			for e in TOOLBAR_CATALOG:
				var eid := str(e["id"])
				if eid != "colors" and eid != "sizes":
					next_items.append(eid)
			next_items.append("shape:0")
			next_items.append("spacer")
			next_items.append("colors")
			next_items.append("spacer")
			next_items.append("sizes")
		_:
			target_pal_id = "classic"
			next_items = DEFAULT_TOOLBAR_ITEMS.duplicate()

	return {"toolbar_items": next_items, "tool_presets": new_presets, "toolbar_groups": new_groups, "shape_slot_modes": ["line"],
		"palette": _get_palette_colors_by_id(target_pal_id).map(func(c: Color) -> String: return c.to_html(false))}


# Presets the user made stay available when a layout brings its own set.
func _keep_own_presets(next: Array) -> Array:
	var out := next.duplicate(true)
	var ids := out.map(func(p: Variant) -> String: return str(p.get("id", "")) if p is Dictionary else "")
	for p in _get_tool_presets():
		if p is Dictionary and not str(p.get("id", "")).begins_with("lp_") and not ids.has(str(p.get("id", ""))):
			out.append(p)
	return out


func _apply_toolbar_preset(preset_id: String) -> void:
	_push_tb_edit_undo()
	_tb_editing_group_id = ""
	_tb_editing_slot_idx = -1
	_active_toolbar_group_id = ""
	_active_tool_preset_id = ""
	_saved_main_tool_settings.clear()
	_active_shape_slot = 0
	workspace_settings["toolbar_groups"] = {}
	workspace_settings["shape_slot_modes"] = ["line"]
	var d := _builtin_layout(preset_id)
	workspace_settings["toolbar_groups"] = d["toolbar_groups"]
	workspace_settings["tool_presets"] = _keep_own_presets(d["tool_presets"])
	var pal_cols: Array[Color] = []
	for hx: String in d["palette"]:
		pal_cols.append(Color.html(hx))
	if not pal_cols.is_empty():
		_apply_color_palette_keep_popups(pal_cols)
	var next_items: Array[String] = []
	next_items.assign(d["toolbar_items"])
	_set_toolbar_items(next_items, true)


func _rename_toolbar_group(gid: String, new_name: String) -> void:
	var groups := _get_toolbar_groups()
	if not groups.has(gid):
		return
	var clean := new_name.strip_edges()
	if clean.is_empty():
		return
	var grp := _get_toolbar_group(gid)
	grp["name"] = clean
	_rebuild_toolbox_layout()
	if _toolbar_edit_mode:
		_rebuild_toolbar_edit_panel()
	_sync_toolbar()
	_save_workspace()


func _duplicate_toolbar_group(gid: String) -> String:
	var groups := _get_toolbar_groups()
	if not groups.has(gid):
		return ""
	_push_tb_edit_undo()
	var src := _get_toolbar_group(gid)
	var new_gid := _create_toolbar_group(src.get("tools", []))
	var ng := _get_toolbar_group(new_gid)
	ng["name"] = str(src.get("name", "Group")) + " Copy"
	ng["active"] = str(src.get("active", ng.get("active", "")))
	var items := _get_toolbar_items()
	var pos := items.find("group:" + gid)
	if pos >= 0:
		items.insert(pos + 1, "group:" + new_gid)
	else:
		items.append("group:" + new_gid)
	_tb_editing_group_id = new_gid
	_set_toolbar_items(items, true)
	return new_gid


func _ungroup_toolbar_group(gid: String) -> void:
	var groups := _get_toolbar_groups()
	if not groups.has(gid):
		return
	_push_tb_edit_undo()
	var grp := _get_toolbar_group(gid)
	var g_tools: Array = grp.get("tools", [])
	var items := _get_toolbar_items()
	var g_key := "group:" + gid
	var pos := items.find(g_key)
	if pos >= 0:
		items.remove_at(pos)
	else:
		pos = items.size()
	var slots := _get_shape_slot_modes()
	var ins_at := pos
	for tv in g_tools:
		var tid := str(tv)
		if tid.begins_with("shape_"):
			var sm := tid.substr(6)
			slots.append(sm)
			items.insert(ins_at, "shape:%d" % (slots.size() - 1))
			ins_at += 1
		elif not items.has(tid):
			items.insert(ins_at, tid)
			ins_at += 1
	workspace_settings["shape_slot_modes"] = slots
	groups.erase(gid)
	if _tb_editing_group_id == gid:
		_tb_editing_group_id = ""
	if _active_toolbar_group_id == gid:
		_active_toolbar_group_id = ""
	_set_toolbar_items(items, true)


func _drop_toolbar_item_into_group(src_idx: int, target_gid: String) -> void:
	var items := _get_toolbar_items()
	if src_idx < 0 or src_idx >= items.size():
		return
	var groups := _get_toolbar_groups()
	if not groups.has(target_gid):
		return
	var src_id := items[src_idx]
	if src_id == "spacer" or src_id == "colors" or src_id == "sizes" or src_id == "insert" or src_id.begins_with("group:"):
		return
	var tid := src_id
	if src_id.begins_with("shape:"):
		var si := int(src_id.substr(6))
		var slots := _get_shape_slot_modes()
		if si < 0 or si >= slots.size():
			return
		tid = "shape_" + str(slots[si])
	_push_tb_edit_undo()
	var grp := _get_toolbar_group(target_gid)
	var tools: Array = grp.get("tools", [])
	if not tools.has(tid):
		tools.append(tid)
		grp["tools"] = tools
		if str(grp.get("active", "")).is_empty():
			grp["active"] = tid
	items.remove_at(src_idx)
	if src_id.begins_with("shape:"):
		var rm_s := int(src_id.substr(6))
		var slots2 := _get_shape_slot_modes()
		if rm_s >= 0 and rm_s < slots2.size():
			slots2.remove_at(rm_s)
			workspace_settings["shape_slot_modes"] = slots2
			_active_shape_slot = clampi(_active_shape_slot, 0, maxi(0, slots2.size() - 1))
			for k in range(items.size()):
				if items[k].begins_with("shape:"):
					var ski := int(items[k].substr(6))
					if ski > rm_s:
						items[k] = "shape:%d" % (ski - 1)
	_tb_editing_group_id = target_gid
	_tb_editing_slot_idx = -1
	_set_toolbar_items(items, true)


func _setup_toolbar_edit_panel() -> void:
	_tb_drop_indicator = ColorRect.new()
	_tb_drop_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tb_drop_indicator.visible = false
	_tb_drop_indicator.z_index = 100
	canvas_area.add_child(_tb_drop_indicator)

	_tb_drag_ghost = PanelContainer.new()
	_tb_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tb_drag_ghost.visible = false
	_tb_drag_ghost.z_index = 110
	_tb_drag_ghost.add_theme_stylebox_override("panel", _make_hud_style(8, 8, 4))
	var g_lbl := Label.new()
	g_lbl.name = "GhostLabel"
	g_lbl.add_theme_font_size_override("font_size", 11)
	_tb_drag_ghost.add_child(g_lbl)
	canvas_area.add_child(_tb_drag_ghost)

	_toolbar_edit_panel = PanelContainer.new()
	_toolbar_edit_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_toolbar_edit_panel.visible = false
	_toolbar_edit_panel.add_theme_stylebox_override("panel", _make_hud_style(12, 12, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.custom_minimum_size = Vector2(TB_EDIT_CONTENT_W, 0)
	_toolbar_edit_panel.add_child(v)
	_tb_edit_root_vbox = v

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	hdr.mouse_filter = Control.MOUSE_FILTER_STOP
	hdr.mouse_default_cursor_shape = Control.CURSOR_MOVE
	hdr.tooltip_text = "Drag to move"
	hdr.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_tb_panel_dragging = true
				var gp: Vector2 = (ev as InputEventMouseButton).global_position if (ev as InputEventMouseButton).global_position != Vector2.ZERO else get_global_mouse_position()
				_tb_panel_drag_off = gp - _toolbar_edit_panel.global_position
				hdr.accept_event()
			else:
				_tb_panel_dragging = false
	)
	v.add_child(hdr)
	var lbl := Label.new()
	lbl.text = "Edit Toolbar"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 14)
	hdr.add_child(lbl)

	_tb_edit_undo_btn = Button.new()
	UiIcons.apply_button_icon(_tb_edit_undo_btn, "undo", 13.0)
	_tb_edit_undo_btn.flat = true
	_tb_edit_undo_btn.focus_mode = Control.FOCUS_NONE
	_tb_edit_undo_btn.tooltip_text = "Undo"
	_tb_edit_undo_btn.custom_minimum_size = Vector2(26, 26)
	_tb_edit_undo_btn.pressed.connect(_undo_tb_edit)
	hdr.add_child(_tb_edit_undo_btn)

	_tb_edit_redo_btn = Button.new()
	UiIcons.apply_button_icon(_tb_edit_redo_btn, "redo", 13.0)
	_tb_edit_redo_btn.flat = true
	_tb_edit_redo_btn.focus_mode = Control.FOCUS_NONE
	_tb_edit_redo_btn.tooltip_text = "Redo"
	_tb_edit_redo_btn.custom_minimum_size = Vector2(26, 26)
	_tb_edit_redo_btn.pressed.connect(_redo_tb_edit)
	hdr.add_child(_tb_edit_redo_btn)

	var b_done := Button.new()
	b_done.text = "Done"
	b_done.focus_mode = Control.FOCUS_NONE
	b_done.pressed.connect(func(): _set_toolbar_edit_mode(false))
	hdr.add_child(b_done)

	_tb_edit_tab_bar = HBoxContainer.new()
	_tb_edit_tab_bar.add_theme_constant_override("separation", 4)
	v.add_child(_tb_edit_tab_bar)
	for tab_def in [["main", "Main"], ["selection", "Selection"], ["text", "Text"], ["touch", "Touch"]]:
		var tb := Button.new()
		tb.text = str(tab_def[1])
		tb.set_meta("tb_tab_id", str(tab_def[0]))
		tb.focus_mode = Control.FOCUS_NONE
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.add_theme_font_size_override("font_size", 11)
		var cap_tid := str(tab_def[0])
		tb.pressed.connect(func():
			if _tb_edit_active_tab == cap_tid:
				return
			_tb_edit_active_tab = cap_tid
			_tb_edit_scroll.scroll_vertical = 0
			_sync_popup_toolbar_edit_target()
			_rebuild_toolbar_edit_panel(false)
			_position_toolbar_edit_panel()
		)
		_tb_edit_tab_bar.add_child(tb)

	# The body scrolls when there is not enough free space beside the toolbars, so the
	# editor can always shrink to fit instead of covering what is being edited.
	_tb_edit_scroll = ScrollContainer.new()
	TouchScroll.attach(_tb_edit_scroll)
	_tb_edit_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_tb_edit_scroll)
	_tb_edit_body = VBoxContainer.new()
	_tb_edit_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tb_edit_scroll.add_child(_tb_edit_body)

	_tb_edit_main_box = VBoxContainer.new()
	_tb_edit_main_box.add_theme_constant_override("separation", 6)
	_tb_edit_body.add_child(_tb_edit_main_box)

	var sub := Label.new()
	sub.text = "Drag tools in, around or off the toolbar. Tap one to edit it."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(330, 0)
	sub.size = Vector2(330, 0)
	sub.add_theme_font_size_override("font_size", 10)
	sub.modulate = Color(1, 1, 1, 0.70)
	_tb_edit_main_box.add_child(sub)

	var b_layouts := Button.new()
	UiIcons.apply_centered(b_layouts, "grid_large", 16.0, "Layouts", 14)
	b_layouts.focus_mode = Control.FOCUS_NONE
	b_layouts.custom_minimum_size = Vector2(0, 40)
	b_layouts.pressed.connect(func():
		_set_toolbar_edit_mode(false)
		_open_layouts_panel()
	)
	_tb_edit_main_box.add_child(b_layouts)


	_toolbar_edit_add_flow = VBoxContainer.new()
	_toolbar_edit_add_flow.add_theme_constant_override("separation", 4)
	_tb_edit_main_box.add_child(_toolbar_edit_add_flow)

	_tb_edit_group_box = VBoxContainer.new()
	_tb_edit_group_box.add_theme_constant_override("separation", 4)
	_tb_edit_group_box.visible = false
	_tb_edit_main_box.add_child(_tb_edit_group_box)

	_tb_edit_popup_box = VBoxContainer.new()
	_tb_edit_popup_box.add_theme_constant_override("separation", 5)
	_tb_edit_popup_box.visible = false
	_tb_edit_body.add_child(_tb_edit_popup_box)

	var ftr := HBoxContainer.new()
	ftr.add_theme_constant_override("separation", 6)
	v.add_child(ftr)
	var b_rst := Button.new()
	b_rst.text = "Reset"
	b_rst.focus_mode = Control.FOCUS_NONE
	b_rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_rst.pressed.connect(func():
		if _tb_edit_active_tab == "main":
			_reset_toolbar_to_default()
		elif _tb_edit_active_tab == "selection" and _tb_edit_selection_scope != "all":
			_reset_popup_toolbar_to_default("selection:" + _tb_edit_selection_scope)
		else:
			_reset_popup_toolbar_to_default(_tb_edit_active_tab)
	)
	ftr.add_child(b_rst)

	canvas_area.add_child(_toolbar_edit_panel)
	_sync_tb_edit_undo_buttons()


func _rebuild_toolbar_edit_panel(refit: bool = true) -> void:
	if _toolbar_edit_add_flow == null:
		return
	_rebuild_toolbar_edit_contents()
	_raise_small_text(_toolbar_edit_panel)
	if refit:
		_refit_toolbar_edit_panel()


func _rebuild_toolbar_edit_contents() -> void:
	_sync_tb_edit_undo_buttons()
	var pal := _get_active_theme_def()
	var acc: Color = pal.get("accent", Color(0.42, 0.68, 1.0))
	var rad := int(pal.get("btn_radius", 6))
	if _tb_edit_tab_bar != null:
		for ch in _tb_edit_tab_bar.get_children():
			if ch is Button:
				var tb := ch as Button
				var is_act := str(tb.get_meta("tb_tab_id", "")) == _tb_edit_active_tab
				if is_act:
					var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
					sb.bg_color = Color(acc.r, acc.g, acc.b, 0.28)
					sb.border_color = acc
					sb.set_border_width_all(1)
					sb.set_corner_radius_all(rad)
					tb.add_theme_stylebox_override("normal", sb)
					tb.add_theme_stylebox_override("hover", sb)
					tb.add_theme_stylebox_override("pressed", sb)
					tb.modulate = Color(1.1, 1.1, 1.1, 1.0)
				else:
					tb.remove_theme_stylebox_override("normal")
					tb.remove_theme_stylebox_override("hover")
					tb.remove_theme_stylebox_override("pressed")
					tb.modulate = Color(1, 1, 1, 0.72)

	var is_main := (_tb_edit_active_tab == "main")
	if _tb_edit_main_box != null:
		_tb_edit_main_box.visible = is_main
	if _tb_edit_popup_box != null:
		_tb_edit_popup_box.visible = not is_main

	if not is_main:
		_rebuild_popup_toolbar_editor(_tb_edit_active_tab)
		return


	for ch in _toolbar_edit_add_flow.get_children():
		_toolbar_edit_add_flow.remove_child(ch)
		ch.queue_free()
	var items := _get_toolbar_items()
	var cats := ["Drawing", "Select & Shapes", "Utilities"] + ToolBox.GROUPS
	for cat_name: String in cats:
		var cat_flow := HFlowContainer.new()
		cat_flow.custom_minimum_size = Vector2(330, 0)
		cat_flow.size = Vector2(330, 0)
		cat_flow.add_theme_constant_override("h_separation", 4)
		cat_flow.add_theme_constant_override("v_separation", 4)
		for entry in TOOLBAR_CATALOG:
			if str(entry.get("cat", "Utilities")) != cat_name:
				continue
			var eid := str(entry["id"])
			if items.has(eid) or not _item_allowed_in_mode(eid, app_mode()):
				continue
			var b := Button.new()
			UiIcons.apply_button_icon(b, str(entry["icon"]), 14.0, str(entry["label"]))
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_size_override("font_size", 11)
			b.tooltip_text = "Click or drag to add"
			var cap_elbl := str(entry["label"])
			_attach_palette_drag(b, "main", eid, cap_elbl)
			b.pressed.connect(func():
				if Time.get_ticks_msec() <= _tb_palette_suppress_click_msec:
					return
				_add_toolbar_item(eid)
			)
			cat_flow.add_child(b)
		if cat_name == "Select & Shapes":
			var b_shape := Button.new()
			UiIcons.apply_button_icon(b_shape, "plus", 13.0, "Shape")
			b_shape.focus_mode = Control.FOCUS_NONE
			b_shape.add_theme_font_size_override("font_size", 11)
			b_shape.tooltip_text = "Click or drag to add"
			_attach_palette_drag(b_shape, "main", "shape_new", "Shape")
			b_shape.pressed.connect(func():
				if Time.get_ticks_msec() <= _tb_palette_suppress_click_msec:
					return
				_add_toolbar_item("shape_new")
			)
			cat_flow.add_child(b_shape)
			var b_new_preset := Button.new()
			UiIcons.apply_button_icon(b_new_preset, "star", 13.0, "+ Tool Preset")
			b_new_preset.focus_mode = Control.FOCUS_NONE
			b_new_preset.add_theme_font_size_override("font_size", 11)
			b_new_preset.tooltip_text = "Add the current tool as its own button"
			b_new_preset.pressed.connect(func():
				_save_current_tool_as_preset(true)
			)
			cat_flow.add_child(b_new_preset)
			for pr in _get_tool_presets():
				var pid := str(pr.get("id", ""))
				var tok := "preset:" + pid
				if items.has(tok):
					continue
				var row_p := HBoxContainer.new()
				row_p.add_theme_constant_override("separation", 1)
				var bp := Button.new()
				UiIcons.apply_button_icon(bp, str(pr.get("icon", "pen")), 14.0)
				bp.custom_minimum_size = Vector2(30, 26)
				bp.focus_mode = Control.FOCUS_NONE
				bp.tooltip_text = "%s · Click or drag to add" % str(pr.get("name", "Preset"))
				_attach_preset_visual_badge(bp, pr)
				_attach_palette_drag(bp, "main", tok, str(pr.get("name", "Preset")))
				var cap_tok := tok
				bp.pressed.connect(func():
					if Time.get_ticks_msec() <= _tb_palette_suppress_click_msec:
						return
					_add_toolbar_item(cap_tok)
				)
				row_p.add_child(bp)
				var b_del_p := Button.new()
				b_del_p.text = "×"
				b_del_p.add_theme_font_size_override("font_size", 10)
				b_del_p.focus_mode = Control.FOCUS_NONE
				b_del_p.tooltip_text = "Delete Preset"
				var cap_pid := pid
				Sure.guard(b_del_p, func(): _delete_tool_preset(cap_pid))
				row_p.add_child(b_del_p)
				cat_flow.add_child(row_p)
			var b_grp := Button.new()
			UiIcons.apply_button_icon(b_grp, "plus", 13.0, "Group")
			b_grp.focus_mode = Control.FOCUS_NONE
			b_grp.add_theme_font_size_override("font_size", 11)
			b_grp.tooltip_text = "A button that holds several tools"
			_attach_palette_drag(b_grp, "main", "group_new", "Group")
			b_grp.pressed.connect(func():
				if Time.get_ticks_msec() <= _tb_palette_suppress_click_msec:
					return
				_add_toolbar_item("group_new")
			)
			cat_flow.add_child(b_grp)
		elif cat_name == "Utilities":
			var b_sp := Button.new()
			b_sp.text = "+ Spacer"
			b_sp.focus_mode = Control.FOCUS_NONE
			b_sp.add_theme_font_size_override("font_size", 11)
			b_sp.tooltip_text = "Click or drag to add"
			_attach_palette_drag(b_sp, "main", "spacer", "Spacer")
			b_sp.pressed.connect(func():
				if Time.get_ticks_msec() <= _tb_palette_suppress_click_msec:
					return
				_add_toolbar_item("spacer")
			)
			cat_flow.add_child(b_sp)
		if cat_flow.get_child_count() > 0:
			var clbl := Label.new()
			clbl.text = cat_name
			clbl.add_theme_font_size_override("font_size", 10)
			clbl.modulate = Color(1, 1, 1, 0.72)
			_toolbar_edit_add_flow.add_child(clbl)
			_toolbar_edit_add_flow.add_child(cat_flow)
		else:
			cat_flow.queue_free()

	if _tb_edit_group_box != null:
		for ch in _tb_edit_group_box.get_children():
			_tb_edit_group_box.remove_child(ch)
			ch.queue_free()
		var groups := _get_toolbar_groups()
		if _tb_editing_group_id != "" and groups.has(_tb_editing_group_id):
			_tb_edit_group_box.visible = true
			var egid := _tb_editing_group_id
			var grp := _get_toolbar_group(egid)
			var g_tools: Array = grp.get("tools", [])
			_tb_edit_group_box.add_child(HSeparator.new())
			var ghdr := HBoxContainer.new()
			ghdr.add_theme_constant_override("separation", 4)
			var gname_edit := LineEdit.new()
			gname_edit.text = str(grp.get("name", "Group"))
			gname_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gname_edit.add_theme_font_size_override("font_size", 11)
			gname_edit.tooltip_text = "Rename group"
			gname_edit.text_submitted.connect(func(nt: String): _rename_toolbar_group(egid, nt))
			ghdr.add_child(gname_edit)
			var b_gdup := Button.new()
			UiIcons.apply_button_icon(b_gdup, "copy", 12.0)
			b_gdup.flat = true
			b_gdup.focus_mode = Control.FOCUS_NONE
			b_gdup.tooltip_text = "Duplicate group"
			b_gdup.pressed.connect(func(): _duplicate_toolbar_group(egid))
			ghdr.add_child(b_gdup)
			var b_gung := Button.new()
			b_gung.text = "Ungroup"
			b_gung.flat = true
			b_gung.focus_mode = Control.FOCUS_NONE
			b_gung.add_theme_font_size_override("font_size", 10)
			b_gung.pressed.connect(func(): _ungroup_toolbar_group(egid))
			ghdr.add_child(b_gung)
			var gcls := Button.new()
			gcls.text = "×"
			gcls.flat = true
			gcls.focus_mode = Control.FOCUS_NONE
			gcls.pressed.connect(func():
				_tb_editing_group_id = ""
				_rebuild_toolbar_edit_panel()
			)
			ghdr.add_child(gcls)
			_tb_edit_group_box.add_child(ghdr)

			var gpos_idx := items.find("group:" + egid)
			if gpos_idx >= 0:
				var gmv_row := HBoxContainer.new()
				gmv_row.add_theme_constant_override("separation", 4)
				var b_gl := Button.new()
				b_gl.text = "< Move Left"
				b_gl.focus_mode = Control.FOCUS_NONE
				b_gl.disabled = (gpos_idx == 0)
				b_gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b_gl.add_theme_font_size_override("font_size", 10)
				b_gl.pressed.connect(func():
					_reorder_toolbar_item(gpos_idx, gpos_idx - 1)
				)
				gmv_row.add_child(b_gl)
				var b_gr := Button.new()
				b_gr.text = "Move Right >"
				b_gr.focus_mode = Control.FOCUS_NONE
				b_gr.disabled = (gpos_idx >= items.size() - 1)
				b_gr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b_gr.add_theme_font_size_override("font_size", 10)
				b_gr.pressed.connect(func():
					_reorder_toolbar_item(gpos_idx, gpos_idx + 2)
				)
				gmv_row.add_child(b_gr)
				_tb_edit_group_box.add_child(gmv_row)

			var cur_lbl := Label.new()
			cur_lbl.text = "In this group"
			cur_lbl.add_theme_font_size_override("font_size", 10)
			cur_lbl.modulate = Color(1, 1, 1, 0.75)
			_tb_edit_group_box.add_child(cur_lbl)

			var c_ac := get_active_canvas()
			if g_tools.is_empty():
				var emp := Label.new()
				emp.text = "Empty. Add tools below."
				emp.add_theme_font_size_override("font_size", 10)
				emp.modulate = Color(1, 1, 1, 0.6)
				_tb_edit_group_box.add_child(emp)
			else:
				for ti in range(g_tools.size()):
					var tid := str(g_tools[ti])
					var mrow := HBoxContainer.new()
					mrow.add_theme_constant_override("separation", 4)
					var m_ic := UiIcons.make_icon_rect(_get_tool_id_icon(c_ac, tid), 14.0, Color.WHITE)
					mrow.add_child(m_ic)
					var m_lbl := Label.new()
					m_lbl.text = _get_tool_id_label(tid)
					m_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					m_lbl.add_theme_font_size_override("font_size", 11)
					mrow.add_child(m_lbl)
					var captured_ti := ti
					var b_l := Button.new()
					b_l.text = "<"
					b_l.flat = true
					b_l.focus_mode = Control.FOCUS_NONE
					b_l.disabled = (ti == 0)
					b_l.custom_minimum_size = Vector2(22, 22)
					b_l.pressed.connect(func(): _move_tool_in_group(egid, captured_ti, -1))
					mrow.add_child(b_l)
					var b_r := Button.new()
					b_r.text = ">"
					b_r.flat = true
					b_r.focus_mode = Control.FOCUS_NONE
					b_r.disabled = (ti == g_tools.size() - 1)
					b_r.custom_minimum_size = Vector2(22, 22)
					b_r.pressed.connect(func(): _move_tool_in_group(egid, captured_ti, 1))
					mrow.add_child(b_r)
					var b_rm := Button.new()
					b_rm.text = "×"
					b_rm.flat = true
					b_rm.focus_mode = Control.FOCUS_NONE
					b_rm.modulate = Color(1.0, 0.55, 0.55)
					b_rm.custom_minimum_size = Vector2(22, 22)
					b_rm.pressed.connect(func(): _remove_tool_from_group(egid, tid))
					mrow.add_child(b_rm)
					_tb_edit_group_box.add_child(mrow)

			var dup_ids: Array[String] = []
			for tid_v in g_tools:
				var ts := str(tid_v)
				if items.has(ts) and not dup_ids.has(ts):
					dup_ids.append(ts)
			if not dup_ids.is_empty():
				var b_dedup := Button.new()
				b_dedup.text = "Remove Duplicates (%d)" % dup_ids.size()
				b_dedup.focus_mode = Control.FOCUS_NONE
				b_dedup.add_theme_font_size_override("font_size", 10)
				b_dedup.pressed.connect(func():
					_push_tb_edit_undo()
					var next_it := _get_toolbar_items()
					for d_id in dup_ids:
						next_it.erase(d_id)
					_set_toolbar_items(next_it, true)
				)
				_tb_edit_group_box.add_child(b_dedup)

			var add_g_lbl := Label.new()
			add_g_lbl.text = "Add to group"
			add_g_lbl.add_theme_font_size_override("font_size", 10)
			add_g_lbl.modulate = Color(1, 1, 1, 0.75)
			_tb_edit_group_box.add_child(add_g_lbl)

			var g_flow := HFlowContainer.new()
			g_flow.add_theme_constant_override("h_separation", 4)
			g_flow.add_theme_constant_override("v_separation", 4)
			for ge in GROUPABLE_TOOLS:
				var gtid := str(ge["id"])
				if g_tools.has(gtid) or not _item_allowed_in_mode(gtid, app_mode()):
					continue
				var gb_add := Button.new()
				UiIcons.apply_button_icon(gb_add, str(ge["icon"]), 13.0, str(ge["label"]))
				gb_add.focus_mode = Control.FOCUS_NONE
				gb_add.add_theme_font_size_override("font_size", 10)
				gb_add.pressed.connect(func(): _add_tool_to_group(egid, gtid))
				g_flow.add_child(gb_add)
			_tb_edit_group_box.add_child(g_flow)
		elif _tb_editing_slot_idx >= 0 and _tb_editing_slot_idx < items.size():
			_tb_edit_group_box.visible = true
			var s_idx := _tb_editing_slot_idx
			var s_id := items[s_idx]
			_tb_edit_group_box.add_child(HSeparator.new())
			var shdr := HBoxContainer.new()
			var slbl := Label.new()
			slbl.text = "Selected: %s" % s_id
			slbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slbl.add_theme_font_size_override("font_size", 11)
			shdr.add_child(slbl)
			var scls := Button.new()
			scls.text = "×"
			scls.flat = true
			scls.focus_mode = Control.FOCUS_NONE
			scls.pressed.connect(func():
				_tb_editing_slot_idx = -1
				_rebuild_toolbar_edit_panel()
			)
			shdr.add_child(scls)
			_tb_edit_group_box.add_child(shdr)

			var smv_row := HBoxContainer.new()
			smv_row.add_theme_constant_override("separation", 4)
			var b_sl := Button.new()
			b_sl.text = "< Left"
			b_sl.focus_mode = Control.FOCUS_NONE
			b_sl.disabled = (s_idx == 0)
			b_sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_sl.add_theme_font_size_override("font_size", 10)
			b_sl.pressed.connect(func():
				_tb_editing_slot_idx = maxi(0, s_idx - 1)
				_reorder_toolbar_item(s_idx, s_idx - 1)
			)
			smv_row.add_child(b_sl)
			var b_sr := Button.new()
			b_sr.text = "Right >"
			b_sr.focus_mode = Control.FOCUS_NONE
			b_sr.disabled = (s_idx >= items.size() - 1)
			b_sr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_sr.add_theme_font_size_override("font_size", 10)
			b_sr.pressed.connect(func():
				_tb_editing_slot_idx = mini(items.size() - 1, s_idx + 1)
				_reorder_toolbar_item(s_idx, s_idx + 2)
			)
			smv_row.add_child(b_sr)
			var b_srm := Button.new()
			b_srm.text = "Remove"
			b_srm.focus_mode = Control.FOCUS_NONE
			Sure.red(b_srm)
			b_srm.add_theme_font_size_override("font_size", 10)
			b_srm.pressed.connect(func():
				_tb_editing_slot_idx = -1
				_remove_toolbar_item_at(s_idx)
			)
			smv_row.add_child(b_srm)
			_tb_edit_group_box.add_child(smv_row)

			if s_id.begins_with("shape:"):
				var sh_slot := int(s_id.substr(6))
				var sh_modes := _get_shape_slot_modes()
				if sh_slot >= 0 and sh_slot < sh_modes.size():
					var mode_flow := HFlowContainer.new()
					mode_flow.custom_minimum_size = Vector2(330, 0)
					mode_flow.size = Vector2(330, 0)
					mode_flow.add_theme_constant_override("h_separation", 4)
					mode_flow.add_theme_constant_override("v_separation", 4)
					for sm in SHAPE_MODE_ORDER:
						if app_mode() == "art" and str(sm) == "coords":
							continue
						var mb := Button.new()
						UiIcons.apply_button_icon(mb, str(SHAPE_MODE_ICONS.get(sm, "shape_line")), 14.0, str(SHAPE_MODE_NAMES.get(sm, sm)))
						mb.focus_mode = Control.FOCUS_NONE
						mb.add_theme_font_size_override("font_size", 10)
						_mark_choice(mb, str(sh_modes[sh_slot]) == sm)
						var cap_sm := str(sm)
						mb.pressed.connect(func():
							_push_tb_edit_undo()
							var cur_m := _get_shape_slot_modes()
							if sh_slot < cur_m.size():
								cur_m[sh_slot] = cap_sm
								workspace_settings["shape_slot_modes"] = cur_m
							_rebuild_toolbox_layout()
							_rebuild_toolbar_edit_panel()
							_sync_toolbar()
							_save_workspace()
						)
						mode_flow.add_child(mb)
					_tb_edit_group_box.add_child(mode_flow)
		else:
			_tb_edit_group_box.visible = false


func _rebuild_popup_toolbar_editor(kind: String) -> void:
	if _tb_edit_popup_box == null:
		return
	for ch in _tb_edit_popup_box.get_children():
		_tb_edit_popup_box.remove_child(ch)
		ch.queue_free()
	var cfg := _get_popup_toolbar_config()
	var eff_kind := kind
	var catalog: Array[Dictionary] = InkCanvas.SELECTION_POPUP_CATALOG
	var cur_items: Array[String] = []
	var raw_arr: Array = cfg.get("selection", [])
	if kind == "selection":
		var scopes_dict: Dictionary = cfg.get("selection_scopes", {})
		var sc_row := HFlowContainer.new()
		sc_row.custom_minimum_size = Vector2(330, 0)
		sc_row.size = Vector2(330, 0)
		sc_row.add_theme_constant_override("h_separation", 4)
		sc_row.add_theme_constant_override("v_separation", 4)
		var pal_sc := _get_active_theme_def()
		var acc_sc: Color = pal_sc.get("accent", Color(0.3, 0.6, 1.0))
		for sc_id in InkCanvas.SELECTION_POPUP_SCOPES:
			if app_mode() == "art" and sc_id == "pdf":
				continue
			var sc_lbl: String = str(InkCanvas.SELECTION_POPUP_SCOPE_LABELS.get(sc_id, sc_id))
			if sc_id != "all" and scopes_dict.has(sc_id):
				sc_lbl += " •"
			var sc_btn := Button.new()
			sc_btn.text = sc_lbl
			sc_btn.focus_mode = Control.FOCUS_NONE
			sc_btn.add_theme_font_size_override("font_size", 10)
			if sc_id == _tb_edit_selection_scope:
				sc_btn.modulate = Color(acc_sc.r, acc_sc.g, acc_sc.b, 1.0).lightened(0.25)
			var cap_sc: String = sc_id
			sc_btn.pressed.connect(func():
				_tb_edit_selection_scope = cap_sc
				_sync_popup_toolbar_edit_target()
				_rebuild_toolbar_edit_panel(false)
				_position_toolbar_edit_panel()
			)
			sc_row.add_child(sc_btn)
		_tb_edit_popup_box.add_child(sc_row)
		var hint_lbl := Label.new()
		if _tb_edit_selection_scope == "all":
			hint_lbl.text = "Changes apply to all selection menus"
		else:
			hint_lbl.text = "Changes apply to %s only" % str(InkCanvas.SELECTION_POPUP_SCOPE_LABELS.get(_tb_edit_selection_scope, _tb_edit_selection_scope))
		hint_lbl.add_theme_font_size_override("font_size", 10)
		hint_lbl.modulate = Color(1, 1, 1, 0.68)
		_tb_edit_popup_box.add_child(hint_lbl)
		eff_kind = "selection" if _tb_edit_selection_scope == "all" else ("selection:" + _tb_edit_selection_scope)
		catalog = InkCanvas.get_selection_catalog_for_scope(_tb_edit_selection_scope)
		var ac_sc := get_active_canvas()
		if ac_sc != null:
			cur_items = ac_sc.get_selection_popup_items_for_scope(_tb_edit_selection_scope).duplicate()
		elif _tb_edit_selection_scope != "all" and scopes_dict.has(_tb_edit_selection_scope):
			for v in (scopes_dict[_tb_edit_selection_scope] as Array):
				cur_items.append(str(v))
		else:
			var base_arr: Array[String] = []
			for v in raw_arr:
				base_arr.append(str(v))
			cur_items = InkCanvas.filter_selection_items_for_scope(base_arr, _tb_edit_selection_scope)
	elif kind == "text":
		catalog = InkCanvas.TEXT_POPUP_CATALOG
		raw_arr = cfg.get("text", [])
		for v in raw_arr:
			cur_items.append(str(v))
	elif kind == "touch":
		catalog = InkCanvas.TOUCH_MENU_CATALOG
		raw_arr = cfg.get("touch", [])
		for v in raw_arr:
			cur_items.append(str(v))

	if kind == "selection":
		var sl_dict: Dictionary = cfg.get("selection_sliders", {})
		var vis_sliders: Array[Dictionary] = []
		for sl_entry in InkCanvas.SELECTION_POPUP_SLIDERS:
			var sl_scopes: Array = sl_entry.get("scopes", ["all"])
			if _tb_edit_selection_scope == "all" or sl_scopes.has(_tb_edit_selection_scope):
				vis_sliders.append(sl_entry)
		if not vis_sliders.is_empty():
			var sl_lbl := Label.new()
			sl_lbl.text = "Controls"
			sl_lbl.add_theme_font_size_override("font_size", 10)
			sl_lbl.modulate = Color(1, 1, 1, 0.72)
			_tb_edit_popup_box.add_child(sl_lbl)
			var sl_flow := HFlowContainer.new()
			sl_flow.custom_minimum_size = Vector2(330, 0)
			sl_flow.size = Vector2(330, 0)
			sl_flow.add_theme_constant_override("h_separation", 4)
			sl_flow.add_theme_constant_override("v_separation", 4)
			var pal_sl := _get_active_theme_def()
			var acc_sl: Color = pal_sl.get("accent", Color(0.3, 0.6, 1.0))
			for sl_entry in vis_sliders:
				var sid := str(sl_entry["id"])
				var sl_on := bool(sl_dict.get(sid, true))
				var sb_btn := Button.new()
				sb_btn.text = ("✓ " if sl_on else "✕ ") + str(sl_entry["label"])
				sb_btn.focus_mode = Control.FOCUS_NONE
				sb_btn.add_theme_font_size_override("font_size", 10)
				sb_btn.modulate = Color(acc_sl.r, acc_sl.g, acc_sl.b, 1.0).lightened(0.25) if sl_on else Color(1, 1, 1, 0.45)
				var cap_sid := sid
				var cap_next := not sl_on
				sb_btn.pressed.connect(func(): _set_selection_popup_slider_visible(cap_sid, cap_next))
				sl_flow.add_child(sb_btn)
			_tb_edit_popup_box.add_child(sl_flow)

	if kind == "text":
		var chk_sz := FineToggle.new()
		chk_sz.text = "Show Size Slider"
		chk_sz.focus_mode = Control.FOCUS_NONE
		chk_sz.set_pressed_no_signal(bool(cfg.get("text_show_size", true)))
		chk_sz.toggled.connect(func(on: bool): _set_text_popup_show_size(on))
		_tb_edit_popup_box.add_child(chk_sz)

	var drag_hint := Label.new()
	drag_hint.text = "Drag to reorder, drag off to remove"
	drag_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	drag_hint.custom_minimum_size = Vector2(330, 0)
	drag_hint.size = Vector2(330, 0)
	drag_hint.add_theme_font_size_override("font_size", 10)
	drag_hint.modulate = Color(1, 1, 1, 0.65)
	_tb_edit_popup_box.add_child(drag_hint)

	var add_lbl := Label.new()
	add_lbl.text = "Add Buttons"
	add_lbl.add_theme_font_size_override("font_size", 10)
	add_lbl.modulate = Color(1, 1, 1, 0.72)
	_tb_edit_popup_box.add_child(add_lbl)

	var p_flow := HFlowContainer.new()
	p_flow.custom_minimum_size = Vector2(330, 0)
	p_flow.size = Vector2(330, 0)
	p_flow.add_theme_constant_override("h_separation", 4)
	p_flow.add_theme_constant_override("v_separation", 4)
	for entry in catalog:
		var aid := str(entry["id"])
		if cur_items.has(aid):
			continue
		if app_mode() == "notes" and aid == "use_brush":
			continue
		if app_mode() == "art" and aid in ["add_outline", "to_formula", "pdf_dual", "whole_pdf", "lock_pdf"]:
			continue
		var ab := Button.new()
		UiIcons.apply_button_icon(ab, str(entry["icon"]), 13.0, str(entry["label"]))
		ab.focus_mode = Control.FOCUS_NONE
		ab.add_theme_font_size_override("font_size", 10)
		ab.tooltip_text = "Click or drag to add"
		_attach_palette_drag(ab, eff_kind, aid, str(entry["label"]))
		ab.pressed.connect(func():
			if Time.get_ticks_msec() <= _tb_palette_suppress_click_msec:
				return
			var next_arr := cur_items.duplicate()
			next_arr.append(aid)
			_set_popup_toolbar_items(eff_kind, next_arr)
		)
		p_flow.add_child(ab)
	var b_psp := Button.new()
	b_psp.text = "+ Spacer"
	b_psp.focus_mode = Control.FOCUS_NONE
	b_psp.add_theme_font_size_override("font_size", 10)
	b_psp.tooltip_text = "Click or drag to add"
	_attach_palette_drag(b_psp, eff_kind, "spacer", "Spacer")
	b_psp.pressed.connect(func():
		if Time.get_ticks_msec() <= _tb_palette_suppress_click_msec:
			return
		var next_arr := cur_items.duplicate()
		next_arr.append("spacer")
		_set_popup_toolbar_items(eff_kind, next_arr)
	)
	p_flow.add_child(b_psp)
	_tb_edit_popup_box.add_child(p_flow)


func _add_tool_to_group(gid: String, tid: String) -> void:
	var groups := _get_toolbar_groups()
	if not groups.has(gid):
		return
	var grp := _get_toolbar_group(gid)
	var tools: Array = grp.get("tools", [])
	if not tools.has(tid):
		tools.append(tid)
		grp["tools"] = tools
		if str(grp.get("active", "")).is_empty():
			grp["active"] = tid
	_rebuild_toolbox_layout()
	if _toolbar_edit_mode:
		_rebuild_toolbar_edit_panel()
	_sync_toolbar()
	_save_workspace()


func _remove_tool_from_group(gid: String, tid: String) -> void:
	var groups := _get_toolbar_groups()
	if not groups.has(gid):
		return
	var grp := _get_toolbar_group(gid)
	var tools: Array = grp.get("tools", [])
	tools.erase(tid)
	grp["tools"] = tools
	if str(grp.get("active", "")) == tid:
		grp["active"] = str(tools[0]) if not tools.is_empty() else ""
	_rebuild_toolbox_layout()
	if _toolbar_edit_mode:
		_rebuild_toolbar_edit_panel()
	_sync_toolbar()
	_save_workspace()


func _move_tool_in_group(gid: String, idx: int, delta: int) -> void:
	var groups := _get_toolbar_groups()
	if not groups.has(gid):
		return
	var grp := _get_toolbar_group(gid)
	var tools: Array = grp.get("tools", [])
	var dst := clampi(idx + delta, 0, tools.size() - 1)
	if idx < 0 or idx >= tools.size() or dst == idx:
		return
	var mv = tools[idx]
	tools.remove_at(idx)
	tools.insert(dst, mv)
	grp["tools"] = tools
	if _toolbar_edit_mode:
		_rebuild_toolbar_edit_panel()
	_sync_toolbar()
	_save_workspace()


func _set_toolbar_edit_mode(on: bool) -> void:
	if on and _tb_drop_indicator == null:
		_setup_toolbar_edit_panel()
		_style_lazy_popup(_toolbar_edit_panel)
	elif on and int(_toolbar_edit_panel.get_meta("_icon_epoch", -1)) != _ui_icon_epoch:
		# Hidden panels are skipped by icon refreshes; catch up before showing it.
		UiIcons.refresh_tree_icons(_toolbar_edit_panel)
		_toolbar_edit_panel.set_meta("_icon_epoch", _ui_icon_epoch)
	if _toolbar_edit_mode == on:
		if on:
			_sync_popup_toolbar_edit_target()
		return
	_toolbar_edit_mode = on
	_tb_drag_slot_idx = -1
	_tb_drag_active = false
	_tb_drop_target_idx = -1
	_tb_drag_touch_idx = -1
	_tb_palette_drag_kind = ""
	_tb_palette_drag_id = ""
	_tb_palette_drag_label = ""
	_tb_palette_drag_active = false
	_tb_palette_drag_touch_idx = -1
	_tb_palette_drop_idx = -1
	_tb_palette_drop_group_id = ""
	if not on:
		_tb_editing_group_id = ""
		_tb_editing_slot_idx = -1
		_tb_panel_dragging = false
		_tb_drop_group_id = ""
		_tb_drag_remove_ready = false
		if _tb_drag_ghost != null:
			_tb_drag_ghost.visible = false
	if _tb_drop_indicator != null:
		_tb_drop_indicator.visible = false
	if on:
		_hide_all_popups()
	_rebuild_toolbox_layout()
	_sync_popup_toolbar_edit_target()
	if _toolbar_edit_panel != null:
		if on:
			_rebuild_toolbar_edit_panel(false)
			# Settle the toolbar's final position first, then place the editor around it.
			_layout_floating_hud()
			_position_toolbar_edit_panel()
		else:
			_toolbar_edit_panel.visible = false
	_sync_toolbar()


const TB_EDIT_CONTENT_W := 384.0
const TB_EDIT_MIN_CONTENT_W := 220.0
const TB_EDIT_MIN_H := 172.0
const TB_EDIT_SCROLLBAR_W := 14.0
const TB_EDIT_GAP := 10.0
const TB_EDIT_MARGIN := 8.0


func _fit_toolbar_edit_content_width(w: float) -> void:
	var stk: Array[Node] = [_tb_edit_body]
	while not stk.is_empty():
		var cur: Node = stk.pop_back()
		if cur is Control and not (cur as Control).visible:
			continue
		if cur is HFlowContainer:
			var fc := cur as HFlowContainer
			fc.custom_minimum_size.x = w
			fc.size.x = w
			# Wrap right away so the height is known now instead of one frame later.
			fc.notification(Container.NOTIFICATION_SORT_CHILDREN)
			continue
		elif cur is Label:
			var lb := cur as Label
			if lb.autowrap_mode != TextServer.AUTOWRAP_OFF:
				lb.custom_minimum_size.x = w
				lb.size.x = w
		for ch in cur.get_children():
			stk.append(ch)


# Sizes the editor to its content, scrolling the body if it would exceed max_h.
func _fit_toolbar_edit_panel_size(content_w: float = TB_EDIT_CONTENT_W, max_h: float = INF) -> Vector2:
	if _toolbar_edit_panel == null:
		return Vector2.ZERO
	_tb_edit_root_vbox.custom_minimum_size.x = content_w
	_tb_edit_scroll.custom_minimum_size.y = 0.0
	_fit_toolbar_edit_content_width(content_w)
	var chrome_h := _toolbar_edit_panel.get_combined_minimum_size().y
	var body_h := _tb_edit_body.get_combined_minimum_size().y
	var avail_h := maxf(48.0, max_h - chrome_h)
	if body_h > avail_h:
		_fit_toolbar_edit_content_width(content_w - TB_EDIT_SCROLLBAR_W)
		body_h = avail_h
	_tb_edit_scroll.custom_minimum_size.y = ceilf(body_h) if body_h < avail_h else floorf(body_h)
	var pop_sz := _toolbar_edit_panel.get_combined_minimum_size()
	_toolbar_edit_panel.size = pop_sz
	return pop_sz


func _get_popup_panel_being_edited() -> Control:
	if _tb_edit_active_tab == "main":
		return null
	var ac := get_active_canvas()
	var pnl: Control = ac.get_popup_edit_panel(_tb_edit_active_tab) if ac != null else null
	return pnl if (pnl != null and pnl.is_visible_in_tree()) else null


func _get_rect_in_canvas_area(ctrl: Control) -> Rect2:
	if ctrl == null or not ctrl.is_visible_in_tree():
		return Rect2()
	return Rect2(ctrl.global_position - canvas_area.global_position, ctrl.size.max(ctrl.get_combined_minimum_size()))


# Everything the editor must stay clear of; the toolbar being edited comes first.
func _get_toolbar_edit_obstacles() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for ctrl: Control in [_get_popup_panel_being_edited(), floating_toolbox]:
		var r := _get_rect_in_canvas_area(ctrl)
		if r.has_area():
			out.append(r)
	return out


# A popup toolbar being edited opens near the top of the canvas, where it can end up
# underneath the main toolbar. Move it to the nearest spot that is clear of it.
func _separate_popup_from_main_toolbar() -> void:
	var pnl := _get_popup_panel_being_edited()
	var ac := get_active_canvas()
	var tb := _get_rect_in_canvas_area(floating_toolbox)
	if pnl == null or ac == null or not tb.has_area():
		return
	var pr := _get_rect_in_canvas_area(pnl)
	if InkCanvas._rect_overlap_area(pr, tb.grow(4.0)) <= 0.0:
		return
	var bounds := _get_rect_in_canvas_area(ac)
	var lo := bounds.position + Vector2(TB_EDIT_MARGIN, TB_EDIT_MARGIN)
	var hi := (bounds.end - pr.size - Vector2(TB_EDIT_MARGIN, TB_EDIT_MARGIN)).max(lo)
	var best := pr.position
	var best_ov := INF
	var best_dist := INF
	for raw: Vector2 in [
		Vector2(pr.position.x, tb.end.y + TB_EDIT_GAP),
		Vector2(pr.position.x, tb.position.y - pr.size.y - TB_EDIT_GAP),
		Vector2(tb.end.x + TB_EDIT_GAP, pr.position.y),
		Vector2(tb.position.x - pr.size.x - TB_EDIT_GAP, pr.position.y),
	]:
		var cp := raw.clamp(lo, hi)
		var ov := InkCanvas._rect_overlap_area(Rect2(cp, pr.size), tb)
		var dist := cp.distance_to(pr.position)
		if ov < best_ov - 0.5 or (absf(ov - best_ov) <= 0.5 and dist < best_dist):
			best = cp
			best_ov = ov
			best_dist = dist
	pnl.global_position = best + canvas_area.global_position


# Picks the best obstacle-free region at least min_w wide: the one that shows most of the
# editor, then the one closest to the toolbar being edited. Empty if there is none.
func _find_toolbar_edit_region(area: Rect2, obstacles: Array[Rect2], min_w: float, want_h: float, focus: Vector2) -> Rect2:
	var lefts: Array[float] = [area.position.x]
	var rights: Array[float] = [area.end.x]
	var tops: Array[float] = [area.position.y]
	var bottoms: Array[float] = [area.end.y]
	for o in obstacles:
		lefts.append(maxf(area.position.x, o.end.x + TB_EDIT_GAP))
		rights.append(minf(area.end.x, o.position.x - TB_EDIT_GAP))
		tops.append(maxf(area.position.y, o.end.y + TB_EDIT_GAP))
		bottoms.append(minf(area.end.y, o.position.y - TB_EDIT_GAP))
	var best := Rect2()
	var best_h := 0.0
	var best_dist := INF
	for l in lefts:
		for r in rights:
			if r - l < min_w:
				continue
			for t in tops:
				for b in bottoms:
					if b - t < 1.0:
						continue
					var reg := Rect2(l, t, r - l, b - t)
					var blocked := false
					for o in obstacles:
						if InkCanvas._rect_overlap_area(reg, o) > 0.5:
							blocked = true
							break
					if blocked:
						continue
					var h := minf(reg.size.y, want_h)
					var half := Vector2(min_w, h) * 0.5
					var dist := focus.distance_to(focus.clamp(reg.position + half, reg.end - half))
					if h > best_h + 1.0 or (absf(h - best_h) <= 1.0 and dist < best_dist):
						best = reg
						best_h = h
						best_dist = dist
	return best


func _finish_toolbar_edit_panel_fit() -> void:
	_tb_edit_fit_pending = false
	_refit_toolbar_edit_panel()


# Re-fits the editor after its content or the toolbars changed. It stays where it is
# (e.g. where the user dragged it) unless that would now cover a toolbar.
func _refit_toolbar_edit_panel() -> void:
	if _toolbar_edit_panel == null or not _toolbar_edit_panel.visible or _tb_panel_dragging or canvas_area == null:
		return
	_separate_popup_from_main_toolbar()
	var area := Rect2(Vector2.ZERO, canvas_area.size)
	var cur := Rect2(_toolbar_edit_panel.position, _fit_toolbar_edit_panel_size())
	if area.encloses(cur):
		var clear := true
		for o in _get_toolbar_edit_obstacles():
			if InkCanvas._rect_overlap_area(cur, o) > 0.0:
				clear = false
				break
		if clear:
			return
	_position_toolbar_edit_panel(false)


func _position_toolbar_edit_panel(schedule_fit: bool = true) -> void:
	if _toolbar_edit_panel == null or canvas_area == null:
		return
	_toolbar_edit_panel.visible = true
	_separate_popup_from_main_toolbar()
	var area := Rect2(Vector2.ZERO, canvas_area.size).grow(-TB_EDIT_MARGIN)
	var obstacles := _get_toolbar_edit_obstacles()
	var focus := obstacles[0].get_center() if not obstacles.is_empty() else area.position
	var content_w := TB_EDIT_CONTENT_W
	var pop_sz := _fit_toolbar_edit_panel_size()
	var pad_w := pop_sz.x - content_w
	var region := _find_toolbar_edit_region(area, obstacles, pop_sz.x, pop_sz.y, focus)
	if region.size.y < minf(pop_sz.y, 240.0):
		# Too cramped at full width (e.g. a phone in portrait): try a narrower editor.
		var slim := _find_toolbar_edit_region(area, obstacles, TB_EDIT_MIN_CONTENT_W + pad_w, pop_sz.y, focus)
		if slim.size.y > region.size.y + 1.0:
			region = slim
			content_w = clampf(slim.size.x - pad_w, TB_EDIT_MIN_CONTENT_W, TB_EDIT_CONTENT_W)
	if region.size.y < TB_EDIT_MIN_H and obstacles.size() > 1:
		# No room beside both toolbars: only the one being edited has to stay visible.
		var primary: Array[Rect2] = [obstacles[0]]
		region = _find_toolbar_edit_region(area, primary, pop_sz.x, pop_sz.y, focus)
		content_w = TB_EDIT_CONTENT_W
	if not region.has_area():
		region = area
	pop_sz = _fit_toolbar_edit_panel_size(content_w, region.size.y)
	var hi := (region.end - pop_sz).max(region.position)
	var pos := (focus - pop_sz * 0.5).clamp(region.position, hi)
	_toolbar_edit_panel.position = pos.clamp(area.position, (area.end - pop_sz).max(area.position)).round()
	if schedule_fit and not _tb_edit_fit_pending:
		_tb_edit_fit_pending = true
		call_deferred("_finish_toolbar_edit_panel_fit")


func _sync_popup_toolbar_edit_target() -> void:
	var active_c := get_active_canvas()
	var want_kind := _tb_edit_active_tab if (_toolbar_edit_mode and _tb_edit_active_tab != "main") else ""
	for c in canvases:
		if is_instance_valid(c):
			c.set_popup_toolbar_edit_mode(want_kind if c == active_c else "", _tb_edit_selection_scope)


func _on_canvas_popup_toolbar_edit_requested(kind: String) -> void:
	var ac := get_active_canvas()
	if kind == "selection":
		_tb_edit_selection_scope = ac.get_active_selection_popup_scope() if ac != null else "all"
	_tb_edit_active_tab = kind
	var was_editing := _toolbar_edit_mode
	_set_toolbar_edit_mode(true)
	if was_editing:
		_rebuild_toolbar_edit_panel(false)
		_position_toolbar_edit_panel()


func _on_canvas_popup_toolbar_items_changed(kind: String, next_items: Array) -> void:
	var arr: Array[String] = []
	for v in next_items:
		arr.append(str(v))
	_set_popup_toolbar_items(kind, arr, true)


func _attach_palette_drag(btn: Button, kind: String, item_id: String, label_txt: String) -> void:
	if btn == null:
		return
	btn.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION:
			_tb_palette_drag_kind = kind
			_tb_palette_drag_id = item_id
			_tb_palette_drag_label = label_txt
			_tb_palette_drag_active = false
			_tb_palette_drag_touch_idx = -1
			_tb_palette_drop_idx = -1
			_tb_palette_drop_group_id = ""
			_tb_palette_drag_start = (ev as InputEventMouseButton).global_position if (ev as InputEventMouseButton).global_position != Vector2.ZERO else get_global_mouse_position()
		elif ev is InputEventScreenTouch and ev.pressed and not ev.is_canceled():
			_tb_palette_drag_kind = kind
			_tb_palette_drag_id = item_id
			_tb_palette_drag_label = label_txt
			_tb_palette_drag_active = false
			_tb_palette_drag_touch_idx = (ev as InputEventScreenTouch).index
			_tb_palette_drop_idx = -1
			_tb_palette_drop_group_id = ""
			_tb_palette_drag_start = btn.get_global_transform() * (ev as InputEventScreenTouch).position
	)


func _insert_popup_toolbar_item_at(kind: String, item_id: String, insert_idx: int) -> void:
	var cfg := _get_popup_toolbar_config()
	var next_arr: Array[String] = []
	if kind.begins_with("selection:"):
		var sc := kind.substr(10)
		var ac := get_active_canvas()
		if ac != null:
			next_arr = ac.get_selection_popup_items_for_scope(sc).duplicate()
		else:
			var sc_d: Dictionary = cfg.get("selection_scopes", {})
			if sc_d.has(sc):
				for v in (sc_d[sc] as Array):
					next_arr.append(str(v))
			else:
				var base_a: Array[String] = []
				for v in (cfg.get("selection", []) as Array):
					base_a.append(str(v))
				next_arr = InkCanvas.filter_selection_items_for_scope(base_a, sc)
	else:
		var raw_arr: Array = cfg.get(kind, [])
		for v in raw_arr:
			next_arr.append(str(v))
	if item_id != "spacer" and next_arr.has(item_id):
		return
	var dst := clampi(insert_idx, 0, next_arr.size())
	next_arr.insert(dst, item_id)
	_set_popup_toolbar_items(kind, next_arr, true)


func _update_tb_palette_drop_indicator(gpos: Vector2) -> void:
	var ca_off := canvas_area.global_position if canvas_area != null else Vector2.ZERO
	var pal := _get_active_theme_def()
	_tb_palette_drop_idx = -1
	_tb_palette_drop_group_id = ""
	if _tb_drag_ghost != null:
		var gl := _tb_drag_ghost.get_node_or_null("GhostLabel") as Label
		if gl != null:
			gl.text = "+ %s" % _tb_palette_drag_label
			gl.modulate = pal.get("text", Color.WHITE)
		_tb_drag_ghost.position = gpos - ca_off + Vector2(12, 12)
		_tb_drag_ghost.visible = true

	if _tb_palette_drag_kind == "main":
		if floating_toolbox == null or not floating_toolbox.get_global_rect().grow(36.0).has_point(gpos):
			if _tb_drop_indicator != null:
				_tb_drop_indicator.visible = false
			return
		var can_group := not (_tb_palette_drag_id in ["spacer", "colors", "sizes", "insert", "shape_new", "group_new"])
		if can_group:
			for sl in _toolbar_item_slots:
				var sl_id := str(sl.get("id", ""))
				if not sl_id.begins_with("group:"):
					continue
				var node_g: Control = sl["node"]
				if is_instance_valid(node_g) and node_g.get_global_rect().has_point(gpos):
					_tb_palette_drop_group_id = sl_id.substr(6)
					var gr := node_g.get_global_rect()
					if _tb_drop_indicator != null:
						_tb_drop_indicator.color = Color(0.32, 0.90, 0.55, 0.85)
						_tb_drop_indicator.position = gr.position - ca_off
						_tb_drop_indicator.size = Vector2(gr.size.x, 4)
						_tb_drop_indicator.visible = true
					if _tb_drag_ghost != null:
						var gl2 := _tb_drag_ghost.get_node_or_null("GhostLabel") as Label
						if gl2 != null:
							gl2.text = "Add %s to %s" % [_tb_palette_drag_label, str(_get_toolbar_group(_tb_palette_drop_group_id).get("name", "Group"))]
							gl2.modulate = Color(0.55, 1.0, 0.72)
					return
		var vert := toolbox_vertical
		var best_idx := _get_toolbar_items().size()
		var best_dist := INF
		var ind_rect := Rect2()
		for sl in _toolbar_item_slots:
			var node: Control = sl["node"]
			if not is_instance_valid(node):
				continue
			var r := node.get_global_rect()
			var idx: int = int(sl["idx"])
			var d_before := absf((gpos.y - r.position.y) if vert else (gpos.x - r.position.x)) + (absf(gpos.x - r.get_center().x) if vert else absf(gpos.y - r.get_center().y)) * 0.5
			if d_before < best_dist:
				best_dist = d_before
				best_idx = idx
				ind_rect = Rect2(r.position.x, r.position.y - 2, r.size.x, 3) if vert else Rect2(r.position.x - 2, r.position.y, 3, r.size.y)
			var d_after := absf((gpos.y - r.end.y) if vert else (gpos.x - r.end.x)) + (absf(gpos.x - r.get_center().x) if vert else absf(gpos.y - r.get_center().y)) * 0.5
			if d_after < best_dist:
				best_dist = d_after
				best_idx = idx + 1
				ind_rect = Rect2(r.position.x, r.end.y - 1, r.size.x, 3) if vert else Rect2(r.end.x - 1, r.position.y, 3, r.size.y)
		_tb_palette_drop_idx = best_idx
		if _tb_drop_indicator != null:
			_tb_drop_indicator.color = pal.get("accent", Color(0.42, 0.68, 1.0))
			_tb_drop_indicator.position = ind_rect.position - ca_off
			_tb_drop_indicator.size = ind_rect.size
			_tb_drop_indicator.visible = true
		return

	var ac := get_active_canvas()
	if ac == null:
		if _tb_drop_indicator != null:
			_tb_drop_indicator.visible = false
		return
	var drop_kind := "selection" if _tb_palette_drag_kind.begins_with("selection:") else _tb_palette_drag_kind
	var info := ac.get_popup_edit_drop_info(drop_kind, gpos)
	if bool(info.get("over", false)):
		_tb_palette_drop_idx = int(info.get("idx", -1))
		var ir: Rect2 = info.get("indicator_rect", Rect2())
		if _tb_drop_indicator != null:
			_tb_drop_indicator.color = pal.get("accent", Color(0.42, 0.68, 1.0))
			_tb_drop_indicator.position = ir.position - ca_off
			_tb_drop_indicator.size = ir.size
			_tb_drop_indicator.visible = true
	elif _tb_drop_indicator != null:
		_tb_drop_indicator.visible = false


func _add_toolbar_item(item_id: String) -> void:
	_add_toolbar_item_at(item_id, -1)


func _add_toolbar_item_at(item_id: String, insert_idx: int = -1) -> void:
	_push_tb_edit_undo()
	var items := _get_toolbar_items()
	var new_token := item_id
	if item_id == "shape_new":
		var slots := _get_shape_slot_modes()
		var next_mode := str(SHAPE_MODE_ORDER[slots.size() % SHAPE_MODE_ORDER.size()])
		for cand in SHAPE_MODE_ORDER:
			if not slots.has(cand):
				next_mode = cand
				break
		slots.append(next_mode)
		workspace_settings["shape_slot_modes"] = slots
		new_token = "shape:%d" % (slots.size() - 1)
	elif item_id == "group_new":
		var new_gid := _create_toolbar_group()
		new_token = "group:" + new_gid
		_tb_editing_group_id = new_gid
		_tb_editing_slot_idx = -1
	elif item_id == "spacer":
		new_token = "spacer"
	else:
		if items.has(item_id):
			return
	if insert_idx >= 0 and insert_idx <= items.size():
		items.insert(insert_idx, new_token)
	else:
		items.append(new_token)
	_set_toolbar_items(items, true)


func _remove_toolbar_item_at(slot_idx: int) -> void:
	var items := _get_toolbar_items()
	if slot_idx < 0 or slot_idx >= items.size():
		return
	var rm_id := items[slot_idx]
	if rm_id != "spacer":
		var non_sp := 0
		for x in items:
			if x != "spacer":
				non_sp += 1
		if non_sp <= 1:
			return
	_push_tb_edit_undo()
	items.remove_at(slot_idx)
	if _tb_editing_slot_idx == slot_idx:
		_tb_editing_slot_idx = -1
	elif _tb_editing_slot_idx > slot_idx:
		_tb_editing_slot_idx -= 1
	if rm_id.begins_with("group:"):
		var rm_gid := rm_id.substr(6)
		var groups := _get_toolbar_groups()
		groups.erase(rm_gid)
		if _tb_editing_group_id == rm_gid:
			_tb_editing_group_id = ""
		if _active_toolbar_group_id == rm_gid:
			_active_toolbar_group_id = ""
	elif rm_id.begins_with("shape:"):
		var rm_s := int(rm_id.substr(6))
		var slots := _get_shape_slot_modes()
		if rm_s >= 0 and rm_s < slots.size():
			slots.remove_at(rm_s)
			workspace_settings["shape_slot_modes"] = slots
			_active_shape_slot = clampi(_active_shape_slot, 0, maxi(0, slots.size() - 1))
			for k in range(items.size()):
				if items[k].begins_with("shape:"):
					var si := int(items[k].substr(6))
					if si > rm_s:
						items[k] = "shape:%d" % (si - 1)
	_set_toolbar_items(items, true)


func _reorder_toolbar_item(from_idx: int, to_idx: int) -> void:
	var items := _get_toolbar_items()
	if from_idx < 0 or from_idx >= items.size():
		return
	var dst := clampi(to_idx, 0, items.size())
	if dst == from_idx or dst == from_idx + 1:
		return
	_push_tb_edit_undo()
	var moving := items[from_idx]
	items.remove_at(from_idx)
	if dst > from_idx:
		dst -= 1
	items.insert(clampi(dst, 0, items.size()), moving)
	_set_toolbar_items(items, true)


func _reset_toolbar_to_default() -> void:
	_push_tb_edit_undo()
	workspace_settings["shape_slot_modes"] = ["line"]
	workspace_settings["toolbar_groups"] = {}
	_tb_editing_group_id = ""
	_tb_editing_slot_idx = -1
	_active_toolbar_group_id = ""
	_active_shape_slot = 0
	var def_items: Array[String] = DEFAULT_TOOLBAR_ITEMS.duplicate()
	_set_toolbar_items(def_items, true)


func _update_tb_reorder_indicator(gpos: Vector2) -> void:
	if _tb_drop_indicator == null or _toolbar_item_slots.is_empty():
		_tb_drop_target_idx = -1
		_tb_drop_group_id = ""
		_tb_drag_remove_ready = false
		if _tb_drop_indicator != null:
			_tb_drop_indicator.visible = false
		if _tb_drag_ghost != null:
			_tb_drag_ghost.visible = false
		return
	var items := _get_toolbar_items()
	var src_id := items[_tb_drag_slot_idx] if (_tb_drag_slot_idx >= 0 and _tb_drag_slot_idx < items.size()) else ""
	var can_drop_in_group := (src_id != "" and src_id != "spacer" and src_id != "colors" and src_id != "sizes" and src_id != "insert" and not src_id.begins_with("group:"))
	_tb_drop_group_id = ""
	_tb_drag_remove_ready = false
	var ca_off := canvas_area.global_position if canvas_area != null else Vector2.ZERO
	if floating_toolbox != null and src_id != "":
		var tb_r := floating_toolbox.get_global_rect().grow(68.0)
		if not tb_r.has_point(gpos):
			_tb_drag_remove_ready = true
			_tb_drop_target_idx = -1
			_tb_drop_indicator.visible = false
			if _tb_drag_ghost != null:
				var gl := _tb_drag_ghost.get_node_or_null("GhostLabel") as Label
				if gl != null:
					gl.text = "Remove %s" % src_id
					gl.modulate = Color(1.0, 0.45, 0.45)
				_tb_drag_ghost.position = gpos - ca_off + Vector2(12, 12)
				_tb_drag_ghost.visible = true
			return
	if can_drop_in_group:
		for sl in _toolbar_item_slots:
			var sl_id := str(sl.get("id", ""))
			if not sl_id.begins_with("group:"):
				continue
			var node_g: Control = sl["node"]
			if is_instance_valid(node_g) and node_g.get_global_rect().has_point(gpos):
				_tb_drop_group_id = sl_id.substr(6)
				_tb_drop_target_idx = -1
				var gr := node_g.get_global_rect()
				_tb_drop_indicator.color = Color(0.32, 0.90, 0.55, 0.85)
				_tb_drop_indicator.position = gr.position - ca_off
				_tb_drop_indicator.size = Vector2(gr.size.x, 4)
				_tb_drop_indicator.visible = true
				if _tb_drag_ghost != null:
					var gl2 := _tb_drag_ghost.get_node_or_null("GhostLabel") as Label
					if gl2 != null:
						gl2.text = "Add %s to %s" % [src_id, str(_get_toolbar_group(_tb_drop_group_id).get("name", "Group"))]
						gl2.modulate = Color(0.55, 1.0, 0.72)
					_tb_drag_ghost.position = gpos - ca_off + Vector2(12, 12)
					_tb_drag_ghost.visible = true
				return
	var vert := toolbox_vertical
	var best_idx := 0
	var best_dist := INF
	var ind_rect := Rect2()
	for sl in _toolbar_item_slots:
		var node: Control = sl["node"]
		if not is_instance_valid(node):
			continue
		var r := node.get_global_rect()
		var idx: int = int(sl["idx"])
		var d_before := absf((gpos.y - r.position.y) if vert else (gpos.x - r.position.x)) + (absf(gpos.x - r.get_center().x) if vert else absf(gpos.y - r.get_center().y)) * 0.5
		if d_before < best_dist:
			best_dist = d_before
			best_idx = idx
			ind_rect = Rect2(r.position.x, r.position.y - 2, r.size.x, 3) if vert else Rect2(r.position.x - 2, r.position.y, 3, r.size.y)
		var d_after := absf((gpos.y - r.end.y) if vert else (gpos.x - r.end.x)) + (absf(gpos.x - r.get_center().x) if vert else absf(gpos.y - r.get_center().y)) * 0.5
		if d_after < best_dist:
			best_dist = d_after
			best_idx = idx + 1
			ind_rect = Rect2(r.position.x, r.end.y - 1, r.size.x, 3) if vert else Rect2(r.end.x - 1, r.position.y, 3, r.size.y)
	_tb_drop_target_idx = best_idx
	var pal := _get_active_theme_def()
	_tb_drop_indicator.color = pal.get("accent", Color(0.42, 0.68, 1.0))
	_tb_drop_indicator.position = ind_rect.position - ca_off
	_tb_drop_indicator.size = ind_rect.size
	_tb_drop_indicator.visible = true
	if _tb_drag_ghost != null:
		var gl3 := _tb_drag_ghost.get_node_or_null("GhostLabel") as Label
		if gl3 != null:
			gl3.text = src_id
			gl3.modulate = pal.get("text", Color.WHITE)
		_tb_drag_ghost.position = gpos - ca_off + Vector2(12, 12)
		_tb_drag_ghost.visible = true


func _on_grip_drag_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_open_toolbar_settings_popup()
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_grip_pending_drag = true
				_grip_press_pos = get_global_mouse_position()
				_toolbox_press_lp = canvas_area.get_local_mouse_position()
				_dock_home = floating_toolbox.position
				_toolbox_drag_offset = _toolbox_press_lp - floating_toolbox.position
				if _grip_hold_timer != null:
					_grip_hold_timer.start()
				accept_event()
			else:
				if _grip_hold_timer != null:
					_grip_hold_timer.stop()
				_grip_pending_drag = false
				_end_toolbox_drag()
				accept_event()


func _on_toolbox_drag_input(event: InputEvent) -> void:
	if _toolbar_edit_mode:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_hide_all_popups()
				_toolbox_dragging = true
				_toolbox_press_lp = canvas_area.get_local_mouse_position()
				_dock_home = floating_toolbox.position
				_toolbox_drag_offset = _toolbox_press_lp - floating_toolbox.position
				accept_event()
			else:
				_end_toolbox_drag()
				accept_event()


const DOCK_TURN := 170.0     # the pointer this close to an edge turns the floating bar along it...
const DOCK_SHOW := 112.0     # ...this close shows where it would go...
const DOCK_SWITCH := 70.0    # in a corner, the other edge has to be nearer by this much to take over
const DOCK_REST := 380       # ms before the bar may turn again
var _dock_preview: Panel
var _dock_offer := ""
var _dock_near := ""         # the edge the bar is currently turned to
var _dock_turned_at := 0
var _dock_home := Vector2.ZERO
var _dock_left := ""         # edge the bar just came off; no preview until it is clear of it


# The bar floats under the finger. Coming near an edge it first turns along it, then an outline
# shows its place there, and closer still it snaps in. One edge is in charge at a time: another one
# only takes over when it is clearly nearer and the bar has rested a moment, so holding it
# in a corner can't make it flip back and forth.
func _move_toolbox_to(target_pos: Vector2) -> void:
	if floating_toolbox == null or canvas_area == null:
		return
	var lp := canvas_area.get_local_mouse_position()
	var area := canvas_area.size
	var can_dock := bool(workspace_settings.get("toolbar_docking_enabled", true))
	var rested := Time.get_ticks_msec() - _dock_turned_at > DOCK_REST
	if _toolbox_dock_edge != "":
		var here := _edge_distance(_toolbox_dock_edge, lp)
		var next := _nearest_edge(lp, Tuning.dock_in) if can_dock else ""
		if next != "" and next != _toolbox_dock_edge and rested and here - _edge_distance(next, lp) > DOCK_SWITCH:
			_snap_toolbox(next)
			return
		if here < Tuning.dock_out:
			_pull_docked(here)
			return
		Motion.stop_glide(floating_toolbox)
		_dock_left = _toolbox_dock_edge
		_dock_near = _toolbox_dock_edge
		_toolbox_dock_edge = ""
		_toolbox_has_custom_pos = true
		_regrab_toolbox(lp)
		target_pos = lp - _toolbox_drag_offset
	_toolbox_has_custom_pos = true
	if _dock_left != "" and _edge_distance(_dock_left, lp) > DOCK_SHOW + 24.0:
		_dock_left = ""
	if can_dock:
		var near := _dock_edge_for(lp, rested)
		if near != _dock_near:
			_dock_near = near
			if near != "" and toolbox_vertical != (near == "left" or near == "right"):
				toolbox_vertical = not toolbox_vertical
				_dock_turned_at = Time.get_ticks_msec()
				_regrab_toolbox(lp)
				target_pos = lp - _toolbox_drag_offset
				_turn_in(lp)
				_sync_toolbar()
		var d := _edge_distance(near, lp) if near != "" else INF
		if d < Tuning.dock_in and (near != _dock_left or d < Tuning.dock_in * 0.6):
			_snap_toolbox(near)
			return
		_offer_dock(near if near != _dock_left and d < DOCK_SHOW + (16.0 if _dock_offer == near else 0.0) else "")
	var tb := floating_toolbox.get_combined_minimum_size()
	floating_toolbox.position = target_pos.clamp(Vector2(4, 4), (area - tb - Vector2(4, 4)).max(Vector2(4, 4)))


# After the bar changed shape: the finger keeps holding it by the same spot, as far from its
# start as before.
func _regrab_toolbox(lp: Vector2) -> void:
	var was := floating_toolbox.size
	var along := _toolbox_drag_offset.y if was.y > was.x else _toolbox_drag_offset.x
	var across := (_toolbox_drag_offset.x / maxf(1.0, was.x)) if was.y > was.x else (_toolbox_drag_offset.y / maxf(1.0, was.y))
	_rebuild_toolbox_layout()
	_layout_floating_hud()
	var fl := floating_toolbox.get_combined_minimum_size()
	floating_toolbox.size = fl
	along *= (fl.y if toolbox_vertical else fl.x) / maxf(1.0, maxf(was.x, was.y))
	_toolbox_drag_offset = Vector2(across * fl.x, along) if toolbox_vertical else Vector2(along, across * fl.y)
	_toolbox_drag_offset = _toolbox_drag_offset.clamp(Vector2(10, 10), (fl - Vector2(10, 10)).max(Vector2(10, 10)))
	floating_toolbox.position = lp - _toolbox_drag_offset


# The turned bar opens out from the finger instead of just being there.
func _turn_in(lp: Vector2) -> void:
	if not Motion.enabled:
		return
	floating_toolbox.pivot_offset = lp - floating_toolbox.position
	floating_toolbox.scale = Vector2(0.86, 0.55) if toolbox_vertical else Vector2(0.55, 0.86)
	floating_toolbox.modulate.a = 0.35
	var tw := floating_toolbox.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_speed_scale(Motion.speed)
	tw.tween_property(floating_toolbox, "scale", Vector2.ONE, 0.2)
	tw.tween_property(floating_toolbox, "modulate:a", 1.0, 0.16)


# A docked bar gives a little when it is pulled, before it lets go.
func _pull_docked(dist: float) -> void:
	if not Motion.enabled or Motion.is_gliding(floating_toolbox):
		return
	var give := maxf(0.0, dist - 30.0) * 0.28
	var dir := Vector2({"left": 1, "right": -1}.get(_toolbox_dock_edge, 0), {"top": 1, "bottom": -1}.get(_toolbox_dock_edge, 0))
	floating_toolbox.position = _dock_home + dir * give


func _snap_toolbox(edge: String) -> void:
	_offer_dock("")
	_dock_left = ""
	_dock_near = edge
	_dock_turned_at = Time.get_ticks_msec()
	floating_toolbox.scale = Vector2.ONE
	var mid := floating_toolbox.position + floating_toolbox.size * 0.5
	_toolbox_dock_edge = edge
	toolbox_vertical = edge == "left" or edge == "right"
	_rebuild_toolbox_layout()
	_layout_floating_hud()
	_dock_home = floating_toolbox.position
	var from := mid - floating_toolbox.size * 0.5
	if edge == "top" or edge == "bottom":
		from.x = _dock_home.x
	else:
		from.y = _dock_home.y
	Motion.buzz(10)
	Motion.glide_from(floating_toolbox, from)
	_sync_toolbar()


func _nearest_edge(p: Vector2, within: float) -> String:
	var best := ""
	var best_d := within
	for e: String in ["top", "bottom", "left", "right"]:
		var d := _edge_distance(e, p)
		if d < best_d:
			best_d = d
			best = e
	return best


func _edge_distance(edge: String, p: Vector2) -> float:
	match edge:
		"top": return p.y - (_get_single_tab_dock_top() if _is_single_tab_hidden() else 0.0)
		"bottom": return canvas_area.size.y - p.y
		"left": return p.x
		"right": return canvas_area.size.x - p.x
	return INF


# The edge that is in charge at this spot. It keeps the lead until another one is clearly nearer.
func _dock_edge_for(p: Vector2, rested: bool) -> String:
	var reach := minf(DOCK_TURN, minf(canvas_area.size.x, canvas_area.size.y) * 0.24)
	var e := _nearest_edge(p, reach)
	if _dock_near != "" and _edge_distance(_dock_near, p) < reach + 40.0:
		if e == "" or e == _dock_near or not rested or _edge_distance(_dock_near, p) - _edge_distance(e, p) < DOCK_SWITCH:
			return _dock_near
	return e


func _offer_dock(edge: String) -> void:
	if edge == _dock_offer:
		return
	var had := _dock_offer != ""
	_dock_offer = edge
	if _dock_preview == null:
		_dock_preview = Panel.new()
		_dock_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		canvas_area.add_child(_dock_preview)
	canvas_area.move_child(_dock_preview, floating_toolbox.get_index())
	var tw := _dock_preview.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_speed_scale(Motion.speed)
	if _dock_preview.has_meta("tw") and is_instance_valid(_dock_preview.get_meta("tw")):
		(_dock_preview.get_meta("tw") as Tween).kill()
	_dock_preview.set_meta("tw", tw)
	if edge == "":
		tw.tween_property(_dock_preview, "modulate:a", 0.0, 0.12)
		return
	var pal := _get_active_theme_def()
	var acc: Color = pal["accent"]
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.bg_color = Color(acc, 0.2)
	sb.border_color = Color(acc, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(pal.get("hud_radius", 10)))
	_dock_preview.add_theme_stylebox_override("panel", sb)
	var tb := floating_toolbox.get_combined_minimum_size()
	var thick := clampf(minf(tb.x, tb.y), 44.0, 110.0)
	var a := canvas_area.size
	var top := _get_single_tab_dock_top() if _is_single_tab_hidden() else 0.0
	var r := Rect2(0, top, a.x, thick)
	match edge:
		"bottom": r = Rect2(0, a.y - thick, a.x, thick)
		"left": r = Rect2(0, top, thick, a.y - top)
		"right": r = Rect2(a.x - thick, top, thick, a.y - top)
	r = r.grow(-5.0)
	if not had or not Motion.enabled:
		_dock_preview.modulate.a = 0.0
		_dock_preview.position = r.position
		_dock_preview.size = r.size
	tw.tween_property(_dock_preview, "position", r.position, 0.16)
	tw.tween_property(_dock_preview, "size", r.size, 0.16)
	tw.tween_property(_dock_preview, "modulate:a", 1.0, 0.1)


func _end_toolbox_drag() -> void:
	if not _toolbox_dragging:
		return
	_toolbox_dragging = false
	_dock_left = ""
	_dock_near = _toolbox_dock_edge
	var edge := _dock_offer
	if edge != "":
		_snap_toolbox(edge)
	elif _toolbox_dock_edge != "" and not Motion.is_gliding(floating_toolbox) and floating_toolbox.position != _dock_home:
		var from := floating_toolbox.position
		floating_toolbox.position = _dock_home
		Motion.glide_from(floating_toolbox, from)
	_offer_dock("")
	_update_canvas_top_bar_offsets()
	_layout_theme_canvas_badge()
	if _toolbar_edit_mode:
		_refit_toolbar_edit_panel()


func _toggle_toolbox_orientation() -> void:
	_hide_all_popups()
	if _toolbox_dock_edge != "":
		return
	toolbox_vertical = not toolbox_vertical
	_rebuild_toolbox_layout()
	_ensure_notes_pen_tag()
	_sync_mode_ui()
	_apply_mode_to_settings()
	_sync_toolbar()


func _on_canvas_area_resized() -> void:
	if OS.get_name() in ["iOS", "Android"]:
		_update_safe_area_top_padding()
	var from_ui_scale := (Time.get_ticks_msec() - _ui_scale_apply_msec) < 300
	_sync_mode_ui()
	_layout_floating_hud()
	_clamp_settings_popup_size()
	if not from_ui_scale:
		_hide_all_popups()
	if tabbar_settings_popup != null and tabbar_settings_popup.visible and canvas_area != null:
		var tsz := tabbar_settings_popup.get_combined_minimum_size()
		tabbar_settings_popup.position = Vector2(clampf(tabbar_settings_popup.position.x, 8.0, maxf(8.0, canvas_area.size.x - tsz.x - 8.0)), 8.0)
	if pdf_outline_popup != null and pdf_outline_popup.visible:
		pdf_outline_popup.set_window_size(pdf_outline_popup.size)


func _update_top_menus_docking() -> void:
	if tab_panel == null or tab_bar_row == null or tab_center_box == null or canvas_area == null or top_left_menu == null or top_right_menu == null:
		return
	var single_tab := _is_single_tab_hidden()
	if tabs_at in ["left", "right"]:
		_dock_top_menus(not single_tab)
		tab_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# As high as the tabs, so that + stands right below them.
		tab_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var used := top_left_menu.get_combined_minimum_size().y + top_right_menu.get_combined_minimum_size().y + btn_new_tab.get_combined_minimum_size().y
		tab_scroll.custom_minimum_size = Vector2(0, minf(tab_strip.get_combined_minimum_size().y + 4.0, maxf(40.0, _root_box.size.y - used - 70.0 - _top_safe_inset())))
		tab_center_box.alignment = BoxContainer.ALIGNMENT_BEGIN
		return
	if tabs_at in ["floating_top", "floating_bottom", "binder_left", "binder_right", "corner_drawer", "strip_ribbon"]:
		_dock_top_menus(false)
		if tabs_at in ["binder_left", "binder_right"]:
			tab_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tab_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			var used_b := btn_new_tab.get_combined_minimum_size().y + 24.0
			tab_scroll.custom_minimum_size = Vector2(0, minf(tab_strip.get_combined_minimum_size().y + 4.0, maxf(40.0, _root_box.size.y - used_b - 30.0 - _top_safe_inset())))
			tab_center_box.alignment = BoxContainer.ALIGNMENT_BEGIN
		else:
			tab_scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var max_fw := maxf(120.0, _stage.size.x - 160.0) if _stage != null else 600.0
			# Next to a toolbar at the side, not across its end
			if _toolbox_dock_edge in ["left", "right"] and floating_toolbox != null and tabs_at == "floating_bottom":
				max_fw = maxf(120.0, max_fw - floating_toolbox.size.x * 2.0)
			tab_scroll.custom_minimum_size = Vector2(minf(tab_strip.get_combined_minimum_size().x + 8.0, max_fw), _get_tab_scroll_height() + (14.0 if tabs_at == "strip_ribbon" else 0.0))
			tab_center_box.alignment = BoxContainer.ALIGNMENT_CENTER
		return
	var bar_w := (tab_panel.size.x if tab_panel.size.x > 120.0 else size.x) - 16.0
	if bar_w <= 1.0:
		bar_w = canvas_area.size.x - 16.0
	if bar_w <= 1.0:
		return

	var left_w := top_left_menu.get_combined_minimum_size().x
	var right_w := top_right_menu.get_combined_minimum_size().x
	var strip_w := tab_strip.get_combined_minimum_size().x
	var new_btn_w := btn_new_tab.get_combined_minimum_size().x
	var needed := left_w + right_w + strip_w + new_btn_w + 36.0
	var hud_mode := str(_get_active_theme_def().get("hud", "classic"))
	var should_dock := (needed <= bar_w + 4.0) if _top_menus_docked else (needed <= bar_w - 12.0)
	if not single_tab and hud_mode != "classic" and canvas_area.size.x >= 560.0 and tabs_at in ["top", "bottom"]:
		# The small bars are on the page: the tabs have the whole bar and stay together in its middle.
		_dock_top_menus(false)
		var room := maxf(120.0, tab_bar_row.size.x - btn_new_tab.get_combined_minimum_size().x - 40.0)
		tab_scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tab_scroll.custom_minimum_size = Vector2(minf(tab_strip.get_combined_minimum_size().x + 4.0, room), _get_tab_scroll_height())
		tab_center_box.alignment = BoxContainer.ALIGNMENT_CENTER
		return
	if single_tab or (hud_mode != "classic" and canvas_area.size.x >= 560.0):
		should_dock = false

	_dock_top_menus(should_dock)
	if _top_menus_docked:
		var max_scroll_w := maxf(40.0, bar_w - left_w - right_w - new_btn_w - 32.0)
		tab_scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tab_scroll.custom_minimum_size = Vector2(minf(strip_w + 4.0, max_scroll_w), _get_tab_scroll_height())


func _dock_top_menus(should_dock: bool) -> void:
	if should_dock != _top_menus_docked:
		_top_menus_docked = should_dock
		if should_dock:
			_detach_node(top_left_menu)
			_detach_node(top_right_menu)
			tab_bar_row.add_child(top_left_menu)
			tab_bar_row.move_child(top_left_menu, 0)
			tab_bar_row.add_child(top_right_menu)
			tab_bar_row.move_child(top_right_menu, tab_bar_row.get_child_count() - 1)
			top_left_menu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			top_right_menu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if _top_menu_style_docked != null:
				top_left_menu.add_theme_stylebox_override("panel", _top_menu_style_docked)
				top_right_menu.add_theme_stylebox_override("panel", _top_menu_style_docked)
			tab_center_box.alignment = BoxContainer.ALIGNMENT_CENTER
		else:
			_detach_node(top_left_menu)
			_detach_node(top_right_menu)
			canvas_area.add_child(top_left_menu)
			canvas_area.move_child(top_left_menu, mini(4, canvas_area.get_child_count() - 1))
			canvas_area.add_child(top_right_menu)
			canvas_area.move_child(top_right_menu, mini(5, canvas_area.get_child_count() - 1))
			if _top_menu_style_floating != null:
				top_left_menu.add_theme_stylebox_override("panel", _top_menu_style_floating)
				top_right_menu.add_theme_stylebox_override("panel", _top_menu_style_floating)
			tab_center_box.alignment = BoxContainer.ALIGNMENT_BEGIN
			tab_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tab_scroll.custom_minimum_size = Vector2(0, _get_tab_scroll_height())


func _top_safe_inset() -> float:
	if not (OS.get_name() in ["iOS", "Android"]):
		return 0.0
	var win := get_window()
	var sf := win.content_scale_factor if win != null else 1.0
	var inset := float(DisplayServer.get_display_safe_area().position.y) / maxf(1.0, sf)
	if inset > 0.0:
		return inset
	var expect_bar := (
		(OS.get_name() == "iOS" and not bool(workspace_settings.get("ios_fullscreen", true)))
		or (OS.get_name() == "Android" and not bool(workspace_settings.get("android_fullscreen", true)))
	)
	return 24.0 if expect_bar else 0.0


static func _theme_base(tid: String) -> Dictionary:
	if UiThemes.More.has(tid):
		return UiThemes.More.base(tid)
	return UI_THEME_DEFS[tid] if UI_THEME_DEFS.has(tid) else UiThemes.DEFS.get(tid, UI_THEME_DEFS["midnight"])


## A theme in its light or dark form, before the user's accent color.
static func _theme_variant(tid: String, dark: bool) -> Dictionary:
	var base := _theme_base(tid)
	var other: Dictionary = UiThemes.More.variant(tid) if UiThemes.More.has(tid) else UI_THEME_VARIANT_OVERRIDES.get(tid, UiThemes.VARIANTS.get(tid, {}))
	if dark == (not bool(base.get("is_light", false))) or other.is_empty():
		return base
	var merged := base.duplicate()
	merged.merge(other, true)
	return merged


func _get_active_theme_def() -> Dictionary:
	var tid := str(workspace_settings.get("ui_theme", "midnight"))
	var dark := bool(workspace_settings.get("ui_dark_mode", not bool(_theme_base(tid).get("is_light", false))))
	var hex := own_themes.accent()
	var decor := bool(workspace_settings.get("theme_decorations", true))
	var own_tabs := bool(workspace_settings.get("theme_tabs", true))
	var parts: Dictionary = theme_parts()
	var bare := is_clean()
	decor = decor and not bare
	var key := "%s:%d:%s:%s:%s:%s:%d:%s" % [tid, 1 if dark else 0, hex, decor, own_tabs, parts.hash(), Tuning.version, bare]
	if _cached_theme_key != key or _cached_theme_def.is_empty():
		_cached_theme_key = key
		_cached_theme_def = UiThemes.with_accent(_theme_variant(tid, dark), hex)
		if not decor:
			_cached_theme_def = _cached_theme_def.duplicate()
			_cached_theme_def["surface"] = ""
			_cached_theme_def["bar"] = ""
		if not own_tabs and _cached_theme_def.has("tab_style"):
			_cached_theme_def = _cached_theme_def.duplicate()
			_cached_theme_def.erase("tab_style")
		_cached_theme_def = UiThemes.tuned(_cached_theme_def)
		var look := Parts.of(tid, parts)
		if bare:
			# Colors, letters and icons of the theme, and nothing else
			look = {"tabs": parts.get("tabs", "top")}
			_cached_theme_def = _cached_theme_def.duplicate()
			_cached_theme_def["whimsy"] = ""
			_cached_theme_def["pattern"] = ""
		if not decor:
			for k in ["frame", "room", "round", "cut", "sky"]:
				look.erase(k)
		if look.has("frame_of") and UiThemes.More.has(look["frame_of"]):
			# A frame from elsewhere brings its own colors along.
			look["frame_inks"] = (UiThemes.More.base(look["frame_of"]) as Dictionary)["inks"]
		if look.has("cut"):
			look["page_cut"] = look["cut"]
			look.erase("cut")
		_cached_theme_def.merge(look, true)
	return _cached_theme_def


func theme_parts() -> Dictionary:
	var d: Variant = workspace_settings.get("theme_parts")
	return d if d is Dictionary else {}


## Nothing but the page and the tools: no frames, effects, pictures and moving things.
func is_clean() -> bool:
	return bool(workspace_settings.get("clean_mode", false))


func set_clean(on: bool) -> void:
	workspace_settings["clean_mode"] = on
	_dock_for_theme(str(workspace_settings.get("ui_theme", "midnight")))
	show_look()


## Where the parts come from: "" from the theme in use, "none", a theme, or "mixed".
func parts_from() -> String:
	var d := theme_parts()
	var fx := str(workspace_settings.get("page_effect", "theme"))
	if d.is_empty() and fx == "theme":
		return ""
	for tid: String in ["none"] + UI_THEME_IDS:
		if d == Parts.whole(tid) and fx == Parts.effect(tid):
			return tid
	return "mixed"


## All parts at once, see parts_from().
func take_parts(from: String) -> void:
	if from == "mixed":
		return
	workspace_settings["theme_parts"] = {} if from == "" else Parts.whole(from)
	workspace_settings["page_effect"] = "theme" if from == "" else Parts.effect(from)
	_dock_for_theme(str(workspace_settings.get("ui_theme", "midnight")))
	show_look()


## Takes a part from another theme, "none" for none, "" for that of the theme in use.
func set_theme_part(part: String, what: String) -> void:
	var d := theme_parts().duplicate()
	d.erase(part)
	if what != "":
		d[part] = what
	workspace_settings["theme_parts"] = Parts.clean(d)
	restyle_look()


## The colors for painting a frame, which may come from another theme.
func _frame_pal() -> Dictionary:
	var pal := _get_active_theme_def()
	return pal if not pal.has("frame_inks") else pal.merged({"inks": pal["frame_inks"]}, true)


## Whether the theme in use has a tab shape of its own, so that there is something to switch off.
func theme_has_tabs() -> bool:
	return _theme_base(str(workspace_settings.get("ui_theme", "midnight"))).has("tab_style")


func set_theme_tabs(on: bool) -> void:
	workspace_settings["theme_tabs"] = on
	_apply_ui_theme_and_icons()
	_update_top_menus_docking()
	_sync_toolbar()
	_save_workspace()


func _make_single_tab_chip_style() -> StyleBoxFlat:
	var pal := _get_active_theme_def()
	var ps := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	var rad := int(pal.get("hud_radius", 10))
	var bw := int(pal.get("border_w", 1))
	ps.bg_color = pal["tab_active_bg"]
	ps.border_color = pal["accent"]
	ps.border_width_left = bw
	ps.border_width_top = bw
	ps.border_width_right = bw
	ps.border_width_bottom = maxi(2, bw)
	ps.set_corner_radius_all(rad)
	ps.shadow_size = int(pal.get("shadow_size", 0))
	ps.shadow_offset = pal.get("shadow_offset", Vector2.ZERO)
	ps.shadow_color = pal.get("shadow_color", Color(0, 0, 0, 0))
	ps.content_margin_left = 12
	ps.content_margin_right = 6
	ps.content_margin_top = 3
	ps.content_margin_bottom = 2
	_single_tab_chip_style = ps
	return ps


func _update_single_tab_mode() -> void:
	if tab_panel == null or canvas_area == null:
		return
	var in_drawer := tabs_at == "corner_drawer"
	var in_special := tabs_at in ["floating_top", "floating_bottom", "binder_left", "binder_right", "strip_ribbon"]
	var single := _is_single_tab_hidden() and not in_special
	if in_drawer:
		tab_panel.visible = false
		if _single_tab_chip != null:
			_single_tab_chip.visible = false
		if _tab_drawer_bar != null:
			_tab_drawer_bar.visible = true
		return
	if _tab_drawer_bar != null:
		_tab_drawer_bar.visible = false
	if _tab_drawer_popup != null:
		_tab_drawer_popup.visible = false
	if tab_panel.visible == single:
		tab_panel.visible = not single
		_sync_ios_status_bar()
	if not single:
		if _single_tab_chip != null:
			_single_tab_chip.visible = false
		return
	if _single_tab_chip == null:
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		chip.add_theme_stylebox_override("panel", _make_single_tab_chip_style())
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 2)
		chip.add_child(hb)
		_single_tab_label = Label.new()
		_single_tab_label.add_theme_font_size_override("font_size", 12)
		_single_tab_label.custom_minimum_size = Vector2(0, 30)
		_single_tab_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_single_tab_label.clip_text = true
		_single_tab_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_single_tab_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(_single_tab_label)
		_single_tab_edit = LineEdit.new()
		_single_tab_edit.visible = false
		_single_tab_edit.custom_minimum_size = Vector2(140, 30)
		_single_tab_edit.add_theme_font_size_override("font_size", 12)
		_single_tab_edit.text_submitted.connect(func(t: String):
			_single_tab_edit.visible = false
			_single_tab_label.visible = true
			_renaming_tab_idx = 0
			_commit_inline_rename(t)
		)
		_single_tab_edit.focus_exited.connect(func():
			if _single_tab_edit.visible:
				_single_tab_edit.visible = false
				_single_tab_label.visible = true
				_single_tab_chip.reset_size()
		)
		hb.add_child(_single_tab_edit)
		var b_ren := Button.new()
		UiIcons.apply_button_icon(b_ren, "pen", 12.0)
		b_ren.flat = true
		b_ren.focus_mode = Control.FOCUS_NONE
		b_ren.custom_minimum_size = Vector2(26, 30)
		b_ren.tooltip_text = "Rename Note"
		b_ren.pressed.connect(func():
			if canvases.size() != 1:
				return
			_hide_all_popups()
			_single_tab_label.visible = false
			_single_tab_edit.text = canvases[0].current_note
			_single_tab_edit.visible = true
			_single_tab_chip.reset_size()
			_single_tab_edit.grab_focus()
			_single_tab_edit.select_all()
		)
		hb.add_child(b_ren)
		var b_plus := Button.new()
		b_plus.text = "+"
		b_plus.flat = true
		b_plus.focus_mode = Control.FOCUS_NONE
		var is_cmp_s := bool(workspace_settings.get("tab_compact_mode", false))
		b_plus.custom_minimum_size = Vector2(22, 24) if is_cmp_s else Vector2(26, 30)
		b_plus.add_theme_font_size_override("font_size", 13 if is_cmp_s else 15)
		b_plus.tooltip_text = "Open New Note Tab"
		b_plus.pressed.connect(_on_new_tab_pressed)
		b_plus.name = "SingleTabPlusBtn"
		hb.add_child(b_plus)
		var b_x := Button.new()
		UiIcons.apply_button_icon(b_x, "close", 12.0)
		b_x.flat = true
		b_x.focus_mode = Control.FOCUS_NONE
		b_x.custom_minimum_size = Vector2(26, 30)
		b_x.tooltip_text = "Close Tab"
		b_x.pressed.connect(func(): _close_tab(0, true))
		hb.add_child(b_x)
		canvas_area.add_child(chip)
		_single_tab_chip = chip
	var c := canvases[0]
	var is_cmp_chip := bool(workspace_settings.get("tab_compact_mode", false))
	var sp_btn := _single_tab_chip.find_child("SingleTabPlusBtn", true, false) as Button
	if sp_btn != null:
		sp_btn.custom_minimum_size = Vector2(22, 24) if is_cmp_chip else Vector2(26, 30)
		sp_btn.add_theme_font_size_override("font_size", 13 if is_cmp_chip else 15)
	_single_tab_label.text = c.current_note
	_single_tab_label.custom_minimum_size.x = minf(110.0, _single_tab_label.get_theme_font("font").get_string_size(c.current_note, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 2.0)
	_single_tab_chip.tooltip_text = "%s / %s" % [c.current_notebook, c.current_note]
	_single_tab_chip.visible = true
	_single_tab_chip.reset_size()


func _get_single_tab_dock_top() -> float:
	if not _is_single_tab_hidden():
		return 0.0
	var top_y := 10.0 + _top_safe_inset()
	var row_h := 40.0
	if top_left_menu != null:
		row_h = maxf(row_h, top_left_menu.get_combined_minimum_size().y)
	if top_right_menu != null:
		row_h = maxf(row_h, top_right_menu.get_combined_minimum_size().y)
	return top_y + row_h + 8.0


func _layout_floating_hud() -> void:
	if canvas_area == null:
		return
	var cw := canvas_area.size.x
	var ch := canvas_area.size.y
	if cw <= 1.0 or ch <= 1.0:
		return
	if _assist != null:
		var inset := floating_toolbox.get_combined_minimum_size().y + 6.0 if floating_toolbox != null and _toolbox_dock_edge == "bottom" else 0.0
		if tabs_at == "floating_bottom" and tab_panel != null and tab_panel.visible:
			inset = maxf(inset, 58.0)
		if inset != _assist.bottom_inset:
			_assist.bottom_inset = inset
			_assist._place()

	_update_single_tab_mode()
	_update_top_menus_docking()
	if floating_toolbox != null and _toolbox_root_box != null and _is_toolbox_single_line() != _last_toolbox_single_line:
		_rebuild_toolbox_layout()
	_apply_toolbox_style()
	var steady := _steady_toolbar(Vector2(cw, ch))

	var single_tab := _is_single_tab_hidden()
	var edge_floating := _use_floating_edge_toolbar()
	var dock_top_y := _get_single_tab_dock_top()
	var top_clearance := (10.0 + _top_safe_inset()) if single_tab else 12.0
	if tabs_at == "floating_top" and tab_panel != null and tab_panel.visible:
		top_clearance = maxf(top_clearance, 52.0)
	elif tabs_at == "strip_ribbon" and tab_panel != null and tab_panel.visible:
		top_clearance = maxf(top_clearance, 58.0)
	elif tabs_at == "corner_drawer" and _tab_drawer_bar != null and _tab_drawer_bar.visible:
		top_clearance = maxf(top_clearance, 52.0)
	if not single_tab and not edge_floating and _toolbox_dock_edge == "top" and floating_toolbox != null:
		top_clearance = maxf(top_clearance, floating_toolbox.get_combined_minimum_size().y + 8.0)

	var hud_mode := str(_get_active_theme_def().get("hud", "classic"))
	if hud_mode != "classic" and cw < 560.0:
		hud_mode = "classic"
	var want_vert := hud_mode == "split_side" and not _top_menus_docked
	for m: PanelContainer in [top_left_menu, top_right_menu]:
		if m != null and m.get_child_count() > 0 and m.get_child(0) is BoxContainer:
			var bx := m.get_child(0) as BoxContainer
			if bx.vertical != want_vert:
				bx.vertical = want_vert
			for child in bx.get_children():
				if child is VSeparator:
					(child as Control).visible = not want_vert
				if child == _top_right_sep and not want_vert:
					(child as Control).visible = (btn_pdf_outline != null and btn_pdf_outline.visible) or (btn_layers != null and btn_layers.visible)

	if not _top_menus_docked:
		var tb_w := floating_toolbox.get_combined_minimum_size().x if floating_toolbox != null else 0.0
		var tb_h := floating_toolbox.get_combined_minimum_size().y if floating_toolbox != null else 0.0
		var lx := 12.0 if (single_tab or edge_floating) else ((tb_w + 8.0) if _toolbox_dock_edge == "left" and floating_toolbox != null else 12.0)
		var rpad := 12.0 if (single_tab or edge_floating) else ((tb_w + 8.0) if _toolbox_dock_edge == "right" and floating_toolbox != null else 12.0)
		if hud_mode != "split_side":
			lx += _corner_room()
			rpad += _corner_room()
		var bot_pad := 12.0 + ((tb_h + 10.0) if _toolbox_dock_edge == "bottom" and floating_toolbox != null else 0.0)
		if tabs_at == "floating_bottom" and tab_panel != null and tab_panel.visible:
			bot_pad = maxf(bot_pad, 62.0)
		if top_left_menu != null:
			top_left_menu.reset_size()
		if top_right_menu != null:
			top_right_menu.reset_size()
		var tl_sz := top_left_menu.get_combined_minimum_size() if top_left_menu != null else Vector2.ZERO
		var tr_sz := top_right_menu.get_combined_minimum_size() if top_right_menu != null else Vector2.ZERO
		match hud_mode:
			"bottom":
				if top_left_menu != null:
					top_left_menu.position = Vector2(lx, maxf(top_clearance, ch - tl_sz.y - bot_pad))
				if top_right_menu != null:
					top_right_menu.position = Vector2(maxf(8.0, cw - tr_sz.x - rpad), maxf(top_clearance, ch - tr_sz.y - bot_pad))
			"mirrored":
				if top_left_menu != null:
					top_left_menu.position = Vector2(maxf(8.0, cw - tl_sz.x - rpad), top_clearance)
				if top_right_menu != null:
					top_right_menu.position = Vector2(lx, top_clearance)
			"split_side":
				if top_left_menu != null:
					top_left_menu.position = Vector2(lx, clampf((ch - tl_sz.y) * 0.5, top_clearance, maxf(top_clearance, ch - tl_sz.y - 12.0)))
				if top_right_menu != null:
					top_right_menu.position = Vector2(maxf(8.0, cw - tr_sz.x - rpad), clampf((ch - tr_sz.y) * 0.5, top_clearance, maxf(top_clearance, ch - tr_sz.y - 12.0)))
			"center_pill":
				var gap := 8.0
				var total_w := tl_sz.x + gap + tr_sz.x
				var x0 := clampf((cw - total_w) * 0.5, lx, maxf(lx, cw - total_w - rpad))
				if top_left_menu != null:
					top_left_menu.position = Vector2(x0, top_clearance)
				if top_right_menu != null:
					top_right_menu.position = Vector2(x0 + tl_sz.x + gap, top_clearance)
			_:
				if top_left_menu != null:
					top_left_menu.position = Vector2(lx, top_clearance)
				if top_right_menu != null:
					top_right_menu.position = Vector2(maxf(8.0, cw - tr_sz.x - rpad), top_clearance)

	if _single_tab_chip != null and _single_tab_chip.visible and top_left_menu != null:
		var menu_sz := top_left_menu.get_combined_minimum_size()
		_single_tab_chip.custom_minimum_size.y = menu_sz.y
		_single_tab_chip.reset_size()
		_single_tab_chip.position = Vector2(top_left_menu.position.x + menu_sz.x + 6.0, top_clearance)

	if floating_toolbox != null:
		floating_toolbox.reset_size()
		var tb_sz := floating_toolbox.get_combined_minimum_size()
		if edge_floating:
			floating_toolbox.size = tb_sz
			var edge_top_y := dock_top_y
			if not single_tab:
				if _top_menus_docked:
					edge_top_y = 8.0
				else:
					var row_h := 36.0
					if top_left_menu != null:
						row_h = maxf(row_h, top_left_menu.get_combined_minimum_size().y)
					if top_right_menu != null:
						row_h = maxf(row_h, top_right_menu.get_combined_minimum_size().y)
					edge_top_y = top_clearance + row_h + 8.0
			if _toolbox_dock_edge == "top":
				var cx := clampf((cw - tb_sz.x) * 0.5, 8.0, maxf(8.0, cw - tb_sz.x - 8.0))
				var cy := edge_top_y
				if single_tab or not _top_menus_docked:
					var tl_end := (top_left_menu.position.x + top_left_menu.get_combined_minimum_size().x + 8.0) if top_left_menu != null else 8.0
					var tr_start := (top_right_menu.position.x - 8.0) if top_right_menu != null else (cw - 8.0)
					var chip_end := (_single_tab_chip.position.x + _single_tab_chip.get_combined_minimum_size().x + 8.0) if (single_tab and _single_tab_chip != null and _single_tab_chip.visible) else tl_end
					if tb_sz.x <= tr_start - chip_end:
						cx = chip_end + (tr_start - chip_end - tb_sz.x) * 0.5
						cy = top_clearance
					elif single_tab and tb_sz.x <= tr_start - tl_end:
						cx = tl_end + (tr_start - tl_end - tb_sz.x) * 0.5
						cy = top_clearance
						if _single_tab_chip != null and _single_tab_chip.visible and top_left_menu != null:
							_single_tab_chip.position = Vector2(top_left_menu.position.x, top_clearance + top_left_menu.get_combined_minimum_size().y + 6.0)
				floating_toolbox.position = Vector2(cx, cy + BarShapes.over(_bar_shape()))
			elif _toolbox_dock_edge == "bottom":
				var cx := clampf((cw - tb_sz.x) * 0.5, 8.0, maxf(8.0, cw - tb_sz.x - 8.0))
				floating_toolbox.position = Vector2(cx, maxf(edge_top_y, ch - tb_sz.y - 8.0 - BarShapes.over(_bar_shape(), true)))
			elif _toolbox_dock_edge == "left":
				var cy := clampf(edge_top_y + maxf(0.0, ch - 8.0 - edge_top_y - tb_sz.y) * 0.5, edge_top_y, maxf(edge_top_y, ch - tb_sz.y - 8.0))
				floating_toolbox.position = Vector2(8.0, cy)
			elif _toolbox_dock_edge == "right":
				var cy := clampf(edge_top_y + maxf(0.0, ch - 8.0 - edge_top_y - tb_sz.y) * 0.5, edge_top_y, maxf(edge_top_y, ch - tb_sz.y - 8.0))
				floating_toolbox.position = Vector2(maxf(8.0, cw - tb_sz.x - 8.0), cy)
		elif _toolbox_dock_edge == "top":
			floating_toolbox.position = Vector2(0.0, dock_top_y)
			floating_toolbox.size = Vector2(cw, tb_sz.y)
		elif _toolbox_dock_edge == "bottom":
			floating_toolbox.position = Vector2(0.0, maxf(dock_top_y, ch - tb_sz.y))
			floating_toolbox.size = Vector2(cw, tb_sz.y)
		elif _toolbox_dock_edge == "left":
			floating_toolbox.position = Vector2(0.0, dock_top_y)
			floating_toolbox.size = Vector2(tb_sz.x, maxf(1.0, ch - dock_top_y))
		elif _toolbox_dock_edge == "right":
			floating_toolbox.position = Vector2(maxf(0.0, cw - tb_sz.x), dock_top_y)
			floating_toolbox.size = Vector2(tb_sz.x, maxf(1.0, ch - dock_top_y))
		elif _toolbox_has_custom_pos:
			# Moved by hand since? Then that is its place from now on.
			if not steady or floating_toolbox.position.distance_to(_steady_put) > 0.6:
				_steady_pos = floating_toolbox.position
			floating_toolbox.position = _steady_pos.clamp(Vector2(8, 8), (Vector2(cw, ch) - tb_sz - Vector2(8, 8)).max(Vector2(8, 8)))
			_steady_put = floating_toolbox.position
			_steady_pos = _steady_put      # pushed aside once is enough; no going back and forth
		else:
			var cx := clampf((cw - tb_sz.x) * 0.5, 8.0, maxf(8.0, cw - tb_sz.x - 8.0))
			var cy := 12.0
			if single_tab or not _top_menus_docked:
				var tl_end := (top_left_menu.position.x + top_left_menu.get_combined_minimum_size().x + 8.0) if top_left_menu != null else 8.0
				var tr_start := (top_right_menu.position.x - 8.0) if top_right_menu != null else (cw - 8.0)
				var chip_end := (_single_tab_chip.position.x + _single_tab_chip.get_combined_minimum_size().x + 8.0) if (single_tab and _single_tab_chip != null and _single_tab_chip.visible) else tl_end
				if tb_sz.x <= tr_start - chip_end:
					cx = chip_end + (tr_start - chip_end - tb_sz.x) * 0.5
					cy = top_clearance
				elif single_tab and tb_sz.x <= tr_start - tl_end:
					cx = tl_end + (tr_start - tl_end - tb_sz.x) * 0.5
					cy = top_clearance
					if _single_tab_chip != null and _single_tab_chip.visible and top_left_menu != null:
						_single_tab_chip.position = Vector2(top_left_menu.position.x, top_clearance + top_left_menu.get_combined_minimum_size().y + 6.0)
				else:
					cy = dock_top_y if single_tab else (top_clearance + 46.0)
			floating_toolbox.position = Vector2(cx, cy + BarShapes.over(_bar_shape()))
		if _toolbox_dock_edge == "" and not _toolbox_has_custom_pos or edge_floating:
			# Another tool brought more or fewer sizes: the bar grows at its end and otherwise
			# stays where it is, as long as there is room.
			if not steady:
				_steady_pos = floating_toolbox.position
			elif toolbox_vertical:
				floating_toolbox.position.y = clampf(_steady_pos.y, 8.0, maxf(8.0, ch - tb_sz.y - 8.0))
			elif is_equal_approx(floating_toolbox.position.y, _steady_pos.y):
				var hi := cw - 8.0
				if floating_toolbox.position.y <= top_clearance + 1.0 and top_right_menu != null and not _top_menus_docked:
					hi = top_right_menu.position.x - 8.0
				floating_toolbox.position.x = clampf(_steady_pos.x, 8.0, maxf(8.0, hi - tb_sz.x))
			_steady_pos = floating_toolbox.position
	# A long toolbar at the side reaches up to the corner. The small bar there makes room.
	if not _top_menus_docked and floating_toolbox != null and floating_toolbox.visible and toolbox_vertical:
		var bar := Rect2(floating_toolbox.position, floating_toolbox.size).grow(4.0)
		for m: Control in [top_left_menu, top_right_menu]:
			if m != null and m.visible and bar.intersects(Rect2(m.position, m.get_combined_minimum_size())):
				m.position.x = bar.end.x + 4.0 if bar.get_center().x < cw * 0.5 else bar.position.x - m.get_combined_minimum_size().x - 4.0
	_update_canvas_top_bar_offsets()
	_layout_theme_canvas_badge()
	if _toolbar_edit_mode:
		_refit_toolbar_edit_panel()


var _steady_sig := ""
var _steady_lead: Array[float] = [0.0, 0.0]
var _steady_pos := Vector2.ZERO
var _steady_put := Vector2.INF


# Both lines of the toolbar begin at a fixed distance from its start instead of being centered
# anew for every tool. Returns true when only the tool has changed since the last time.
func _steady_toolbar(area: Vector2) -> bool:
	if floating_toolbox == null or _toolbox_root_box == null:
		return false
	var v := toolbox_vertical
	var sig := "%s|%s|%s|%s|%s|%s|%s|%s|%s|%d" % [area, v, _toolbox_dock_edge, _use_floating_edge_toolbar(), _last_toolbox_single_line, _get_effective_toolbar_scale(), _get_toolbar_items(), _cached_theme_key, canvases.size(), palette_colors.size()]
	var same := sig == _steady_sig and not _toolbar_edit_mode
	_steady_sig = sig
	var lines: Array[BoxContainer] = []
	var need: Array[float] = []
	for l in _toolbox_root_box.get_children():
		if not (l is BoxContainer) or not l.visible:
			continue
		var lead := l.get_node_or_null("Lead") as Control
		if lead == null:
			lead = Control.new()
			lead.name = "Lead"
			lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.add_child(lead)
			l.move_child(lead, 0)
		lead.visible = false
		l.alignment = BoxContainer.ALIGNMENT_BEGIN
		lines.append(l)
		var m: Vector2 = l.get_combined_minimum_size()
		need.append(m.y if v else m.x)
	if lines.is_empty():
		return same
	var pad: Vector2 = floating_toolbox.get_theme_stylebox("panel").get_minimum_size()
	var docked := _toolbox_dock_edge != "" and not _use_floating_edge_toolbar()
	var room := (area.y - _get_single_tab_dock_top() - pad.y) if v else area.x - pad.x
	var widest: float = need.max()
	if docked:
		widest = maxf(widest, room)
	for i in lines.size():
		if not same:
			_steady_lead[i] = maxf(0.0, (widest - need[i]) * 0.5)
		_steady_lead[i] = minf(_steady_lead[i], maxf(0.0, room - need[i]))
		var w := _steady_lead[i] - float(lines[i].get_theme_constant("separation"))
		var lead: Control = lines[i].get_node("Lead")
		lead.visible = w > 0.0
		lead.custom_minimum_size = Vector2(0, w) if v else Vector2(w, 0)
	return same


func _layout_theme_canvas_badge() -> void:
	if _theme_canvas_badge == null or not _theme_canvas_badge.visible or canvas_area == null:
		return
	var cw := canvas_area.size.x
	var ch := canvas_area.size.y
	if cw <= 1.0 or ch <= 1.0:
		return
	_theme_canvas_badge.reset_size()
	var bsz := _theme_canvas_badge.get_combined_minimum_size()
	var rx := cw - bsz.x - 12.0
	var ry := ch - bsz.y - 12.0
	if floating_toolbox != null and floating_toolbox.visible:
		var tb_rect := Rect2(floating_toolbox.position, floating_toolbox.size)
		var badge_rect := Rect2(rx, ry, bsz.x, bsz.y)
		if badge_rect.intersects(tb_rect.grow(6.0)):
			if _toolbox_dock_edge == "right" or (tb_rect.size.y > tb_rect.size.x and tb_rect.end.x >= cw - 30.0):
				rx = minf(rx, tb_rect.position.x - bsz.x - 10.0)
			else:
				ry = minf(ry, tb_rect.position.y - bsz.y - 10.0)
	# Nor may it cover the small bars or the tabs, where these are at the bottom.
	var others: Array = [] if _top_menus_docked else [top_left_menu, top_right_menu]
	if tabs_at == "floating_bottom" and tab_panel != null:
		others.append(tab_panel)
	for m: Control in others:
		if m != null and m.visible:
			var at := m.global_position - canvas_area.global_position if m == tab_panel else m.position
			if at.y > ch * 0.5 and Rect2(rx, ry, bsz.x, bsz.y).intersects(Rect2(at, m.get_combined_minimum_size().max(m.size)).grow(4.0)):
				ry = minf(ry, at.y - bsz.y - 10.0)
	_theme_canvas_badge.position = Vector2(maxf(8.0, rx - _corner_room()), maxf(8.0, ry))


func _update_canvas_top_bar_offsets() -> void:
	if floating_toolbox == null or not floating_toolbox.is_inside_tree():
		return
	var tb_grect := floating_toolbox.get_global_rect()
	for c in canvases:
		if c == null or not c.visible or not c.is_inside_tree():
			continue
		var c_grect := c.get_global_rect()
		var mid_x := c_grect.position.x + c_grect.size.x * 0.5
		var top_band := Rect2(mid_x - 150.0, c_grect.position.y, 300.0, 140.0)
		if tb_grect.intersects(top_band):
			c.selection_top_bar_y = (tb_grect.position.y + tb_grect.size.y - c_grect.position.y) + 8.0
		else:
			c.selection_top_bar_y = 14.0
		c._update_selection_menu()


# ---------------------------------------------------------------- Popups (Tool, Preset, Insert, Color, Settings)

func _setup_tool_popup() -> void:
	tool_popup = ToolPanel.new()
	tool_popup.visible = false
	tool_popup.add_theme_stylebox_override("panel", _make_hud_style(12, 12, 10))
	tool_popup.mark = _mark_choice
	tool_popup.sample_of = func() -> Dictionary:
		var c := get_active_canvas()
		return _build_preset_dict_from_canvas(c) if c != null else {}
	for m in SHAPE_MODE_ORDER:
		tool_popup.shape_modes.append([m, str(SHAPE_MODE_ICONS[m]), str(SHAPE_MODE_NAMES[m])])
	tool_popup.changed.connect(_on_tool_setting)
	tool_popup.action.connect(_on_tool_panel_action)
	tool_popup.style_keys = STYLE_KEYS
	tool_popup.restored.connect(_restore_pen)
	var sizes: Dictionary = workspace_settings.get("pen_window", {})
	for k: String in sizes:
		if sizes[k] is Array and sizes[k].size() == 2:
			tool_popup.wins[k] = Vector2(sizes[k][0], sizes[k][1])
	tool_popup.resized_to.connect(func(which: String, to: Vector2):
		var all: Dictionary = (workspace_settings.get("pen_window", {}) as Dictionary).duplicate()
		if to == Vector2.ZERO:
			all.erase(which)
		else:
			all[which] = [roundi(to.x), roundi(to.y)]
		workspace_settings["pen_window"] = all
		_save_aids_later()
	)
	InkBrush.Curves.own = (workspace_settings.get("own_curves", []) as Array).map(func(x: Variant) -> Array: return InkBrush.Curves.tidy(x)).filter(func(x: Array) -> bool: return not x.is_empty())
	tool_popup.close_requested.connect(func():
		tool_popup.set_pinned(false)
		_hide_all_popups()
	)
	canvas_area.add_child(tool_popup)


func _setup_insert_popup() -> void:
	insert_popup = PanelContainer.new()
	insert_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	insert_popup.visible = false
	insert_popup.add_theme_stylebox_override("panel", _make_hud_style(8, 8, 8))

	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 4)
	insert_popup.add_child(iv)

	var b_img := Button.new()
	UiIcons.apply_button_icon(b_img, "image", 16.0, "Insert Image...")
	b_img.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_img.focus_mode = Control.FOCUS_NONE
	b_img.pressed.connect(func():
		_hide_all_popups()
		_open_insert_image_dialog()
	)
	iv.add_child(b_img)

	var b_scan := Button.new()
	UiIcons.apply_button_icon(b_scan, "scan", 16.0, "Scan Pages...")
	b_scan.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_scan.focus_mode = Control.FOCUS_NONE
	b_scan.pressed.connect(func():
		_hide_all_popups()
		scan_pages()
	)
	iv.add_child(b_scan)
	_insert_scan_btn = b_scan

	var b_ref := Button.new()
	UiIcons.apply_button_icon(b_ref, "reference", 16.0, "Reference Picture...")
	b_ref.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_ref.focus_mode = Control.FOCUS_NONE
	b_ref.pressed.connect(func():
		_hide_all_popups()
		toggle_tool_window("reference")
	)
	iv.add_child(b_ref)
	_insert_ref_btn = b_ref

	var b_pdf := Button.new()
	UiIcons.apply_button_icon(b_pdf, "file_text", 16.0, "Insert PDF...")
	b_pdf.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_pdf.focus_mode = Control.FOCUS_NONE
	b_pdf.pressed.connect(func():
		_hide_all_popups()
		_on_insert_pdf_into_active_note_pressed()
	)
	iv.add_child(b_pdf)
	_insert_pdf_btn = b_pdf

	var b_any := Button.new()
	UiIcons.apply_button_icon(b_any, "paperclip", 16.0, "Insert File...")
	b_any.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_any.focus_mode = Control.FOCUS_NONE
	b_any.pressed.connect(func():
		_hide_all_popups()
		_open_insert_file_dialog()
	)
	iv.add_child(b_any)
	_insert_file_btn = b_any

	iv.add_child(HSeparator.new())

	var b_stamps := Button.new()
	UiIcons.apply_button_icon(b_stamps, "sticker", 16.0, "Stickers...")
	b_stamps.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_stamps.focus_mode = Control.FOCUS_NONE
	b_stamps.pressed.connect(func():
		_open_stamp_popup()
	)
	iv.add_child(b_stamps)

	iv.add_child(HSeparator.new())
	var b_tools := Button.new()
	UiIcons.apply_button_icon(b_tools, "toolbox", 16.0, "All Tools...")
	b_tools.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_tools.focus_mode = Control.FOCUS_NONE
	b_tools.pressed.connect(func(): toggle_tool_window("toolbox"))
	iv.add_child(b_tools)

	for row in iv.get_children():
		if row is Button:
			row.custom_minimum_size = Vector2(230, 44)
			row.flat = true
	canvas_area.add_child(insert_popup)


func _setup_color_popup() -> void:
	color_popup = PanelContainer.new()
	color_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	color_popup.visible = false
	color_popup.add_theme_stylebox_override("panel", _make_hud_style(10, 10, 10))

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	color_popup.add_child(cv)

	lbl_color_popup_title = Label.new()
	lbl_color_popup_title.text = "Color Preset"
	lbl_color_popup_title.visible = false
	cv.add_child(lbl_color_popup_title)

	# Quick accent row
	var quick_row := HBoxContainer.new()
	quick_row.add_theme_constant_override("separation", 4)
	quick_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_child(quick_row)
	var quick_hex := ["e11d48", "f97316", "eab308", "10b981", "06b6d4", "3b82f6", "8b5cf6", "ec4899"]
	_color_popup_quick_buttons.clear()
	for qh in quick_hex:
		var qc := Color(qh)
		var qb := Button.new()
		qb.focus_mode = Control.FOCUS_NONE
		qb.custom_minimum_size = Vector2(24, 24)
		var qs := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		qs.bg_color = qc
		qb.add_theme_stylebox_override("normal", qs)
		qb.add_theme_stylebox_override("hover", qs)
		qb.add_theme_stylebox_override("pressed", qs)
		var col_pick := qc
		qb.pressed.connect(func():
			if color_picker != null:
				color_picker.color = col_pick
				_sync_color_popup_fields(col_pick)
				_on_color_picker_changed(col_pick)
		)
		quick_row.add_child(qb)
		_color_popup_quick_buttons.append(qb)
	_apply_color_popup_quick_styles()

	color_picker = ColorPicker.new()
	UiIcons.configure_simple_color_picker(color_picker, 156, 130, 18)
	color_picker.color_changed.connect(_on_color_picker_changed)
	cv.add_child(color_picker)

	_color_adv_toggle = Button.new()
	_color_adv_toggle.visible = false
	UiIcons.apply_button_icon(_color_adv_toggle, "chevron_right", 14.0, "RGB & Hex")
	_color_adv_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_color_adv_toggle.focus_mode = Control.FOCUS_NONE
	var adv_h_style := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	adv_h_style.bg_color = Color(1, 1, 1, 0.08)
	adv_h_style.corner_radius_top_left = 6
	adv_h_style.corner_radius_top_right = 6
	adv_h_style.corner_radius_bottom_left = 6
	adv_h_style.corner_radius_bottom_right = 6
	adv_h_style.content_margin_left = 8
	adv_h_style.content_margin_right = 8
	adv_h_style.content_margin_top = 3
	adv_h_style.content_margin_bottom = 3
	_color_adv_toggle.add_theme_stylebox_override("normal", adv_h_style)
	_color_adv_toggle.add_theme_stylebox_override("hover", adv_h_style)
	_color_adv_toggle.add_theme_stylebox_override("pressed", adv_h_style)
	_color_adv_toggle.pressed.connect(func():
		var next_open := not _color_adv_box.visible
		_color_adv_box.visible = next_open
		UiIcons.apply_button_icon(_color_adv_toggle, "chevron_down" if next_open else "chevron_right", 14.0, "RGB & Hex")
		color_popup.size = Vector2.ZERO
		if _color_popup_anchor != null:
			_position_popup_near(color_popup, _color_popup_anchor)
	)
	cv.add_child(_color_adv_toggle)

	_color_adv_box = VBoxContainer.new()
	_color_adv_box.visible = false
	_color_adv_box.add_theme_constant_override("separation", 4)
	cv.add_child(_color_adv_box)

	var rr := _make_color_channel_row(_color_adv_box, "R", func(v: float): _on_rgb_slider_changed(0, v))
	_slider_col_r = rr["slider"]
	_lbl_col_r = rr["val"]
	var rg := _make_color_channel_row(_color_adv_box, "G", func(v: float): _on_rgb_slider_changed(1, v))
	_slider_col_g = rg["slider"]
	_lbl_col_g = rg["val"]
	var rb := _make_color_channel_row(_color_adv_box, "B", func(v: float): _on_rgb_slider_changed(2, v))
	_slider_col_b = rb["slider"]
	_lbl_col_b = rb["val"]

	var hex_row := HBoxContainer.new()
	hex_row.add_theme_constant_override("separation", 6)
	_color_adv_box.add_child(hex_row)
	var lbl_hx := Label.new()
	lbl_hx.text = "Hex"
	lbl_hx.custom_minimum_size = Vector2(28, 0)
	hex_row.add_child(lbl_hx)
	_edit_col_hex = LineEdit.new()
	_edit_col_hex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit_col_hex.placeholder_text = "#RRGGBB"
	_edit_col_hex.text_submitted.connect(_on_hex_input_committed)
	_edit_col_hex.focus_exited.connect(func():
		if _edit_col_hex != null:
			_on_hex_input_committed(_edit_col_hex.text)
	)
	hex_row.add_child(_edit_col_hex)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 5)
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	cv.add_child(btn_row)

	btn_color_remove = Button.new()
	btn_color_remove.text = "Remove"
	btn_color_remove.focus_mode = Control.FOCUS_NONE
	btn_color_remove.add_theme_font_size_override("font_size", 13)
	btn_color_remove.custom_minimum_size = Vector2(0, 32)
	Sure.guard(btn_color_remove, _on_color_popup_remove)
	btn_row.add_child(btn_color_remove)

	btn_add_color = Button.new()
	UiIcons.apply_button_icon(btn_add_color, "plus", 12.0, "New")
	btn_add_color.focus_mode = Control.FOCUS_NONE
	btn_add_color.add_theme_font_size_override("font_size", 13)
	btn_add_color.custom_minimum_size = Vector2(0, 32)
	btn_add_color.tooltip_text = "Add Color"
	btn_add_color.pressed.connect(_on_add_color_pressed)
	btn_row.add_child(btn_add_color)

	var b_to_pals := Button.new()
	b_to_pals.text = "Palettes"
	b_to_pals.focus_mode = Control.FOCUS_NONE
	b_to_pals.add_theme_font_size_override("font_size", 13)
	b_to_pals.custom_minimum_size = Vector2(0, 32)
	b_to_pals.pressed.connect(func(): _open_color_palette_popup())
	btn_row.add_child(b_to_pals)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_row.add_child(spacer)

	btn_color_confirm = Button.new()
	btn_color_confirm.text = "Add Color"
	btn_color_confirm.focus_mode = Control.FOCUS_NONE
	btn_color_confirm.add_theme_font_size_override("font_size", 13)
	btn_color_confirm.custom_minimum_size = Vector2(0, 32)
	btn_color_confirm.pressed.connect(_on_color_popup_confirm)
	btn_row.add_child(btn_color_confirm)

	canvas_area.add_child(color_popup)


func _apply_color_popup_quick_styles() -> void:
	if _color_popup_quick_buttons.is_empty():
		return
	var pal := _get_active_theme_def()
	var btn_rad := int(pal.get("btn_radius", 6))
	var border_col: Color = pal.get("border", Color(1, 1, 1, 0.14))
	for qb in _color_popup_quick_buttons:
		if qb == null:
			continue
		var sb := qb.get_theme_stylebox("normal") as StyleBoxFlat
		if sb == null:
			continue
		var dup := sb.duplicate() as StyleBoxFlat
		UiIcons.smooth_stylebox(dup, 8 if btn_rad > 0 else 1, 1.0 if btn_rad > 0 else 0.0)
		dup.set_corner_radius_all(btn_rad)
		dup.set_border_width_all(1)
		dup.border_color = border_col
		dup.set_expand_margin_all(0.0)
		qb.add_theme_stylebox_override("normal", dup)
		qb.add_theme_stylebox_override("hover", dup)
		qb.add_theme_stylebox_override("pressed", dup)


func _should_adapt_color_popup() -> bool:
	var active_c := get_active_canvas()
	return active_c != null and active_c.dark_mode and active_c.current_tool != InkCanvas.Tool.HIGHLIGHTER and active_c.current_tool != InkCanvas.Tool.HULL_HIGHLIGHTER


func _attach_color_bar_long_press(ctrl: Control) -> void:
	if ctrl == null:
		return
	ctrl.gui_input.connect(func(ev: InputEvent):
		if _toolbar_edit_mode:
			return
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION:
			_color_bar_hold_active = true
			_color_bar_hold_pos = get_global_mouse_position()
			_color_bar_hold_anchor = ctrl
			_color_bar_hold_touch_idx = -1
			if _color_bar_hold_timer != null:
				_color_bar_hold_timer.start()
		elif ev is InputEventScreenTouch and ev.pressed and not ev.is_canceled():
			_color_bar_hold_active = true
			_color_bar_hold_pos = ctrl.get_global_transform() * (ev as InputEventScreenTouch).position
			_color_bar_hold_anchor = ctrl
			_color_bar_hold_touch_idx = (ev as InputEventScreenTouch).index
			if _color_bar_hold_timer != null:
				_color_bar_hold_timer.start()
	)


func _on_color_bar_hold_timeout() -> void:
	if not _color_bar_hold_active or _toolbar_edit_mode:
		return
	_color_bar_hold_active = false
	_color_bar_hold_touch_idx = -1
	_color_bar_suppress_click_until_msec = Time.get_ticks_msec() + 350
	_open_color_palette_popup(_color_bar_hold_anchor)


func _get_custom_color_palettes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw: Variant = workspace_settings.get("custom_color_palettes", [])
	if raw is Array:
		for item in (raw as Array):
			if item is Dictionary:
				var d := item as Dictionary
				var cols_raw: Variant = d.get("colors", [])
				if cols_raw is Array and not (cols_raw as Array).is_empty():
					var hex_arr: Array[String] = []
					for hx in (cols_raw as Array):
						var s := str(hx).trim_prefix("#")
						if Color.html_is_valid(s):
							hex_arr.append(s)
					if not hex_arr.is_empty():
						out.append({"name": str(d.get("name", "Custom")), "colors": hex_arr})
	return out


func _apply_color_palette_keep_popups(cols: Array[Color]) -> void:
	if cols.is_empty():
		return
	var next_pal: Array[Color] = []
	for c in cols:
		next_pal.append(Color(c.r, c.g, c.b, 1.0))
	palette_colors = next_pal
	var max_idx := maxi(0, palette_colors.size() - 1)
	for c in canvases:
		if is_instance_valid(c):
			if c.color_index != InkCanvas.PRESET_PEN_INK:
				c.color_index = clampi(c.color_index, 0, max_idx)
			if c.highlighter_color_index != InkCanvas.PRESET_HL_INK:
				c.highlighter_color_index = clampi(c.highlighter_color_index, 0, max_idx)
	_sync_palette_to_canvases()
	_rebuild_color_buttons(true)
	_sync_toolbar()
	_save_workspace()


func _apply_color_palette(cols: Array[Color]) -> void:
	_apply_color_palette_keep_popups(cols)
	_hide_all_popups()


func _open_color_palette_popup(anchor: Control = null) -> void:
	if color_palette_popup == null:
		color_palette_popup = PalettesPanel.new()
		color_palette_popup.visible = false
		color_palette_popup.assist = _assist
		color_palette_popup.builtin = PRESET_COLOR_PALETTES
		color_palette_popup.add_theme_stylebox_override("panel", _make_hud_style(12, 12, 12))
		canvas_area.add_child(color_palette_popup)
		color_palette_popup.close_requested.connect(_hide_all_popups)
		color_palette_popup.apply_requested.connect(func(cols: Array):
			var typed: Array[Color] = []
			typed.assign(cols)
			_apply_color_palette_keep_popups(typed)
		)
		color_palette_popup.custom_changed.connect(func(list: Array):
			workspace_settings["custom_color_palettes"] = list.duplicate(true)
			_save_workspace()
		)
		_style_lazy_popup(color_palette_popup)
	_hide_all_popups()
	var at: Control = anchor
	if at == null or not is_instance_valid(at):
		at = color_buttons[0] if not color_buttons.is_empty() and color_buttons[0].is_visible_in_tree() else floating_toolbox
	color_palette_popup.pal = _get_active_theme_def()
	color_palette_popup.app_mode = app_mode()
	color_palette_popup.adapt = _should_adapt_color_popup()
	color_palette_popup.custom = _get_custom_color_palettes()
	color_palette_popup.current = palette_colors.map(func(c: Color) -> String: return c.to_html(false))
	color_palette_popup.show_list()
	_position_popup_near(color_palette_popup, at)


# ---------------------------------------------------------------- Toolbar layouts

func _open_layouts_panel() -> void:
	if layouts_popup == null:
		layouts_popup = LayoutsPanel.new()
		layouts_popup.visible = false
		layouts_popup.add_theme_stylebox_override("panel", _make_hud_style(12, 12, 12))
		canvas_area.add_child(layouts_popup)
		layouts_popup.close_requested.connect(_hide_all_popups)
		layouts_popup.edit_requested.connect(func():
			_hide_all_popups()
			_set_toolbar_edit_mode(true)
		)
		layouts_popup.apply_requested.connect(func(id: String):
			var before := _snapshot_tb_edit_state()
			if id.begins_with("clp_"):
				_apply_custom_toolbar_preset(id)
			else:
				_apply_toolbar_preset(id)
			_assist.notify_user("New layout", "Undo", func():
				_restore_tb_edit_state(before)
				_refresh_layouts_panel()
			)
			_refresh_layouts_panel()
			_position_popup_near(layouts_popup, floating_toolbox)
		)
		layouts_popup.save_requested.connect(func(n: String):
			_save_current_toolbar_as_preset(n)
			_refresh_layouts_panel()
		)
		layouts_popup.rename_requested.connect(func(id: String, n: String):
			_rename_custom_toolbar_preset(id, n)
			_refresh_layouts_panel()
		)
		layouts_popup.delete_requested.connect(func(id: String):
			var before: Variant = workspace_settings.get("custom_toolbar_presets", []).duplicate(true)
			_delete_custom_toolbar_preset(id)
			_refresh_layouts_panel()
			_assist.notify_user("Deleted", "Undo", func():
				workspace_settings["custom_toolbar_presets"] = before
				_save_workspace()
				_refresh_layouts_panel()
			)
		)
		_style_lazy_popup(layouts_popup)
	_hide_all_popups()
	_refresh_layouts_panel()
	_position_popup_near(layouts_popup, floating_toolbox)


func _refresh_layouts_panel() -> void:
	if layouts_popup == null:
		return
	layouts_popup.pal = _get_active_theme_def()
	var own: Array = []
	for d in _get_custom_toolbar_presets():
		own.append(_layout_card(str(d.get("id", "")), str(d.get("name", "Layout")), "", d))
	var built: Array = []
	var m := app_mode()
	for e: Array in BUILTIN_LAYOUTS:
		var lid := str(e[0])
		if m == "art" and not (lid in ART_LAYOUT_IDS):
			continue
		if m == "notes" and (lid == "all" or lid in ART_LAYOUT_IDS):
			continue
		built.append(_layout_card(e[0], e[1], e[2], _builtin_layout(e[0])))
	layouts_popup.fill(own, built)


func _layout_card(id: String, lname: String, about: String, d: Dictionary) -> Dictionary:
	var icons := {}
	for e in TOOLBAR_CATALOG:
		icons[str(e["id"])] = str(e["icon"])
	var presets := {}
	for p in d.get("tool_presets", []):
		presets[str(p.get("id", ""))] = p
	var prev: Array = []
	for it: Variant in d.get("toolbar_items", []):
		var tok := str(it)
		if tok == "spacer":
			prev.append(["line"])
		elif tok == "colors":
			for hx: Variant in d.get("palette", []):
				prev.append(["dot", Color.html(str(hx))])
		elif tok == "sizes":
			for w in [1.4, 2.6, 4.4]:
				prev.append(["size", w])
		elif tok.begins_with("preset:"):
			var p: Dictionary = presets.get(tok.substr(7), {})
			if not p.is_empty():
				prev.append(["icon", str(p.get("icon", "pen")), PresetsPanel.ink_of(p, false)] if str(p.get("color", "")) != "" else ["icon", str(p.get("icon", "pen"))])
		elif tok.begins_with("group:"):
			var g: Dictionary = (d.get("toolbar_groups", {}) as Dictionary).get(tok.substr(6), {})
			prev.append(["icon", _get_tool_id_icon(null, str(g.get("active", "pen")))])
		elif tok.begins_with("shape:"):
			var slots: Array = d.get("shape_slot_modes", ["line"])
			prev.append(["icon", str(SHAPE_MODE_ICONS.get(str(slots[clampi(int(tok.substr(6)), 0, slots.size() - 1)]), "shape_line"))])
		elif icons.has(tok):
			prev.append(["icon", icons[tok]])
	var items: Array = _get_toolbar_items()
	return {"id": id, "name": lname, "about": about, "preview": prev, "on": items == Array(d.get("toolbar_items", []))}


func _on_color_button_pressed(idx: int) -> void:
	if Time.get_ticks_msec() <= _color_bar_suppress_click_until_msec:
		return
	var active_c := get_active_canvas()
	if active_c == null:
		return
	var already_selected := _is_color_ring_visible(active_c) and active_c.get_active_color_index() == idx
	if already_selected:
		if color_popup == null:
			_setup_color_popup()
			_style_lazy_popup(color_popup)
		if color_popup.visible and _color_popup_mode == "edit" and _color_popup_idx == idx:
			_hide_all_popups()
			return
		_hide_all_popups()
		_color_popup_mode = "edit"
		_color_popup_idx = idx
		_color_popup_anchor = color_buttons[idx]
		lbl_color_popup_title.text = "Edit Color"
		lbl_color_popup_title.visible = false
		var disp_col := InkCanvas.dark_adapt_color(palette_colors[idx]) if _should_adapt_color_popup() else palette_colors[idx]
		color_picker.color = disp_col
		_color_adv_box.visible = false
		UiIcons.apply_button_icon(_color_adv_toggle, "chevron_right", 14.0, "RGB & Hex")
		_sync_color_popup_fields(disp_col)
		btn_color_confirm.text = "Done"
		btn_color_remove.visible = true
		btn_color_remove.disabled = (palette_colors.size() <= 1)
		if btn_add_color != null:
			btn_add_color.visible = true
		_position_color_popup(color_buttons[idx])
		return

	_hide_all_popups()
	active_c.set_active_color_index(idx)
	_sync_toolbar()


func _on_add_color_pressed() -> void:
	if color_popup == null:
		_setup_color_popup()
		_style_lazy_popup(color_popup)
	if color_popup.visible and _color_popup_mode == "add":
		_hide_all_popups()
		return
	var anchor: Control = _color_popup_anchor
	if anchor == null or not is_instance_valid(anchor):
		var ac := get_active_canvas()
		var cidx := ac.get_active_color_index() if ac != null else 0
		if cidx >= 0 and cidx < color_buttons.size():
			anchor = color_buttons[cidx]
		elif not color_buttons.is_empty():
			anchor = color_buttons[0]
	_hide_all_popups()
	_color_popup_mode = "add"
	_color_popup_idx = -1
	_color_popup_anchor = anchor
	lbl_color_popup_title.text = "Add Color"
	lbl_color_popup_title.visible = false
	var init_col := Color("8e24aa")
	color_picker.color = init_col
	_color_adv_box.visible = false
	UiIcons.apply_button_icon(_color_adv_toggle, "chevron_right", 14.0, "RGB & Hex")
	_sync_color_popup_fields(init_col)
	btn_color_confirm.text = "Add Color"
	btn_color_remove.visible = false
	if btn_add_color != null:
		btn_add_color.visible = false
	if anchor != null:
		_position_color_popup(anchor)


func _position_color_popup(anchor: Control) -> void:
	_position_popup_near(color_popup, anchor)
	var c := get_active_canvas()
	if c == null or canvas_area == null:
		return
	var target_global := Rect2()
	if c._is_editing_text() and c.text_editor != null:
		target_global = c.glass_rect(Rect2(c.text_editor.position, c.text_editor.size))
		target_global.position += c.global_position
	elif c._has_selection():
		var sr := c._get_selection_screen_rect()
		sr = c.glass_rect(sr)
		target_global = Rect2(c.global_position + sr.position, sr.size)
	if target_global.size.x <= 0.0 or target_global.size.y <= 0.0:
		return
	var area_origin := canvas_area.global_position
	var target_local := Rect2(target_global.position - area_origin, target_global.size)
	var pop_sz := color_popup.size
	var min_sz := color_popup.get_combined_minimum_size()
	pop_sz = Vector2(maxf(pop_sz.x, min_sz.x), maxf(pop_sz.y, min_sz.y))
	if InkCanvas._rect_overlap_area(Rect2(color_popup.position, pop_sz), target_local) <= 0.0:
		return
	var ar := anchor.get_global_rect()
	ar.position -= area_origin
	var anchor_c := ar.get_center()
	var gap := 10.0
	var max_x := maxf(8.0, canvas_area.size.x - pop_sz.x - 8.0)
	var max_y := maxf(8.0, canvas_area.size.y - pop_sz.y - 8.0)
	var candidates: Array[Vector2] = [
		Vector2(target_local.end.x + gap, color_popup.position.y),
		Vector2(target_local.end.x + gap, target_local.position.y),
		Vector2(target_local.position.x - pop_sz.x - gap, color_popup.position.y),
		Vector2(target_local.position.x - pop_sz.x - gap, target_local.position.y),
		Vector2(target_local.position.x + (target_local.size.x - pop_sz.x) * 0.5, target_local.position.y - pop_sz.y - gap),
		Vector2(target_local.position.x + (target_local.size.x - pop_sz.x) * 0.5, target_local.end.y + gap)
	]
	var best_pos := color_popup.position
	var best_score := InkCanvas._rect_overlap_area(Rect2(best_pos, pop_sz), target_local) * 100.0 + Rect2(best_pos, pop_sz).get_center().distance_to(anchor_c) * 0.01
	for raw_p in candidates:
		var cp := Vector2(clampf(raw_p.x, 8.0, max_x), clampf(raw_p.y, 8.0, max_y))
		var cand := Rect2(cp, pop_sz)
		var score := InkCanvas._rect_overlap_area(cand, target_local) * 100.0 + cand.get_center().distance_to(anchor_c) * 0.01
		if score < best_score:
			best_score = score
			best_pos = cp
	color_popup.position = best_pos


func _make_color_channel_row(parent: VBoxContainer, ch_name: String, on_change: Callable) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var l := Label.new()
	l.text = ch_name
	l.custom_minimum_size = Vector2(20, 0)
	row.add_child(l)
	var s := FineSlider.new()
	s.focus_mode = Control.FOCUS_NONE
	s.min_value = 0.0
	s.max_value = 255.0
	s.step = 1.0
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(v: float):
		if _syncing_color_popup:
			return
		on_change.call(v)
	)
	row.add_child(UiIcons.make_slider_step_button(s, -1.0))
	row.add_child(s)
	row.add_child(UiIcons.make_slider_step_button(s, 1.0))
	var vl := Label.new()
	vl.custom_minimum_size = Vector2(30, 0)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vl.text = "0"
	row.add_child(vl)
	return {"slider": s, "val": vl}


func _sync_color_popup_fields(col: Color) -> void:
	_syncing_color_popup = true
	if _slider_col_r != null:
		_slider_col_r.set_value_no_signal(float(col.r8))
		_lbl_col_r.text = str(col.r8)
	if _slider_col_g != null:
		_slider_col_g.set_value_no_signal(float(col.g8))
		_lbl_col_g.text = str(col.g8)
	if _slider_col_b != null:
		_slider_col_b.set_value_no_signal(float(col.b8))
		_lbl_col_b.text = str(col.b8)
	if _edit_col_hex != null and not _edit_col_hex.has_focus():
		_edit_col_hex.text = "#" + col.to_html(false).to_upper()
	_syncing_color_popup = false


func _on_rgb_slider_changed(channel: int, val: float) -> void:
	var c := color_picker.color if color_picker != null else Color.BLACK
	var v01 := clampf(val / 255.0, 0.0, 1.0)
	if channel == 0:
		c.r = v01
	elif channel == 1:
		c.g = v01
	else:
		c.b = v01
	if color_picker != null:
		color_picker.color = c
	_sync_color_popup_fields(c)
	_on_color_picker_changed(c)


func _on_hex_input_committed(raw_txt: String) -> void:
	var s := raw_txt.strip_edges()
	if s.is_empty():
		return
	if not Color.html_is_valid(s):
		if color_picker != null:
			_sync_color_popup_fields(color_picker.color)
		return
	var col := Color.html(s)
	col.a = 1.0
	if color_picker != null:
		color_picker.color = col
	_sync_color_popup_fields(col)
	_on_color_picker_changed(col)


func _on_color_picker_changed(new_col: Color) -> void:
	_sync_color_popup_fields(new_col)
	if _color_popup_mode != "edit" or _color_popup_idx < 0 or _color_popup_idx >= palette_colors.size():
		return
	var adapt := _should_adapt_color_popup()
	var store_col := InkCanvas.dark_unadapt_color(new_col) if adapt else new_col
	palette_colors[_color_popup_idx] = store_col
	var active_c := get_active_canvas()
	var pal := _get_active_theme_def()
	if _color_popup_idx < color_buttons.size():
		var cb := color_buttons[_color_popup_idx]
		var s: StyleBoxFlat = cb.get_theme_stylebox("normal").duplicate()
		s.bg_color = InkCanvas.dark_adapt_color(store_col) if adapt else store_col
		s.set_border_width_all(1)
		s.border_color = pal.get("border", Color(1, 1, 1, 0.14))
		cb.add_theme_stylebox_override("normal", s)
		cb.add_theme_stylebox_override("hover", s)
		cb.add_theme_stylebox_override("pressed", s)
		if cb.icon != null:
			var check_px := maxf(11.0, roundf(19.0 * _get_effective_toolbar_scale()))
			cb.icon = UiIcons.make_swatch_check_icon(s.bg_color, check_px)
	_sync_palette_to_canvases()
	if active_c != null:
		if active_c._is_editing_text() or active_c.text_pick.has() or not active_c.selected_strokes.is_empty() or not active_c.selected_texts.is_empty():
			active_c.set_active_color_index(_color_popup_idx)


func _on_color_popup_confirm() -> void:
	if _color_popup_mode == "add":
		var chosen := InkCanvas.dark_unadapt_color(color_picker.color) if _should_adapt_color_popup() else color_picker.color
		palette_colors.append(chosen)
		var new_idx := palette_colors.size() - 1
		_sync_palette_to_canvases()
		_rebuild_color_buttons(true)
		var active_c := get_active_canvas()
		if active_c != null:
			active_c.set_active_color_index(new_idx)
		_hide_all_popups()
		_sync_toolbar()
		_save_workspace()
	else:
		_hide_all_popups()
		_sync_toolbar()
		_save_workspace()


func _on_color_popup_remove() -> void:
	if _color_popup_mode != "edit" or palette_colors.size() <= 1:
		return
	var rm_idx := _color_popup_idx
	if rm_idx < 0 or rm_idx >= palette_colors.size():
		return
	palette_colors.remove_at(rm_idx)
	for c in canvases:
		if c.color_index == rm_idx:
			c.color_index = maxi(0, rm_idx - 1)
		elif c.color_index > rm_idx and c.color_index != InkCanvas.PRESET_PEN_INK:
			c.color_index -= 1
		if c.highlighter_color_index == rm_idx:
			c.highlighter_color_index = maxi(0, rm_idx - 1)
		elif c.highlighter_color_index > rm_idx and c.highlighter_color_index != InkCanvas.PRESET_HL_INK:
			c.highlighter_color_index -= 1
	_sync_palette_to_canvases()
	_hide_all_popups()
	_rebuild_color_buttons(true)
	_save_workspace()


func _sync_palette_to_canvases() -> void:
	for c in canvases:
		if c != null:
			c.set_palette(palette_colors)


# ---------------------------------------------------------------- Settings Popup with Dropdowns

const SETTINGS_ICONS := {
	"Appearance": "color_swatch", "Paper": "layout_grid", "Pen & Eraser": "pen", "Touch": "finger_draw", "Selection & Layers": "lasso", "PDF & Images": "file_text",
	"General": "panel_left", "Notes Browser": "library", "Shortcuts": "keyboard", "Performance": "rotate_cw", "Sync & Storage": "cloud_sync",
	"Pen Input": "pen_dynamics", "Touch & Moving": "waves", "Tools & Editing": "toolbox", "Interface": "layout_grid", "Engine": "list"
}
## The headings in the list, above the page they come before
const SETTINGS_GROUPS := {"Appearance": "Look", "Pen & Eraser": "Writing", "Selection & Layers": "Editing", "General": "App"}
static var SettingsPages: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://settings_pages.gd")
const FileBox := preload("res://file_box.gd")
const DropList := preload("res://drop_list.gd")
var _settings_pages: RefCounted


## The settings are only made when they are needed, or a moment after the start.
func _need_settings() -> RefCounted:
	if settings_popup == null:
		_setup_settings_popup()
		_style_lazy_popup(settings_popup)
	return _settings_pages


const OwnThemes := preload("res://own_themes.gd")
var own_themes := OwnThemes.new(self)
var _settings_page: VBoxContainer
var _settings_panes: HBoxContainer
var _settings_page_title: Label
var _settings_back: Button
var _settings_list_scroll: ScrollContainer
var _settings_side_frame: PanelContainer
var _settings_side_style: StyleBoxFlat
var _settings_top_sep: ColorRect
var _settings_win_size: Vector2 = Vector2.ZERO
var _settings_full: bool = false
var _settings_pull: Vector2 = Vector2.INF
var _settings_grips: Array = []
var _settings_current := -1
var _settings_narrow := false
const SETTINGS_DEFAULT := Vector2(720.0, 560.0)
const SETTINGS_LEAST := Vector2(360.0, 320.0)


# One entry in the list on the left plus its page on the right. Only the page on show is part
# of the scene tree; that spares every theme change from re-shaping hundreds of hidden controls.
func _make_settings_dropdown(parent: VBoxContainer, title: String, start_open: bool = false) -> VBoxContainer:
	var header := Button.new()
	header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.focus_mode = Control.FOCUS_NONE
	header.custom_minimum_size = Vector2(0, 40 if UiIcons.touch_ui() else 34)
	header.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_theme_font_size_override("font_size", 13)
	var h_style := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	h_style.set_corner_radius_all(8)
	h_style.content_margin_left = 8
	h_style.content_margin_right = 8
	h_style.bg_color = Color(1, 1, 1, 0.0)
	for st in ["normal", "hover", "pressed"]:
		header.add_theme_stylebox_override(st, h_style)
	UiIcons.apply_button_icon(header, SETTINGS_ICONS.get(title, "file_text"), 15.0, title)
	parent.add_child(header)

	var margin := MarginContainer.new()
	margin.visible = start_open
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	_settings_page.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	margin.add_child(content)

	var entry := {"wrapper": header, "header": header, "header_style": h_style, "margin": margin, "title": title, "content": content}
	_dropdown_sections.append(entry)
	header.pressed.connect(func(): _select_settings_page(_dropdown_sections.find(entry), true))
	return content


func _settings_group_label(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.modulate.a = 0.55
	l.set_meta("small", true)
	l.add_theme_font_size_override("font_size", 12)
	l.custom_minimum_size.y = 24
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 8)
	m.add_child(l)
	_settings_root_vbox.add_child(m)


func _select_settings_page(idx: int, animate := false) -> void:
	if idx < 0 or idx >= _dropdown_sections.size():
		return
	_settings_pages.ensure(str(_dropdown_sections[idx]["title"]))
	var changed := idx != _settings_current
	_settings_current = idx
	for i in _dropdown_sections.size():
		var m: MarginContainer = _dropdown_sections[i]["margin"]
		m.visible = i == idx
		if i == idx and m.get_parent() == null:
			_settings_page.add_child(m)
			if int(m.get_meta("_icon_epoch", -1)) != _ui_icon_epoch:
				UiIcons.refresh_tree_icons(m)
	_detach_collapsed_settings_sections()
	_style_settings_list()
	_settings_page_title.text = _dropdown_sections[idx]["title"]
	_sync_fold_all()
	if changed or animate:
		_settings_scroll.scroll_vertical = 0
	if _settings_narrow and animate:
		_show_settings_pane(true)
	if animate and changed:
		Motion.fade_in(_settings_scroll, Motion.NORMAL, 0.1)
	_keep_settings_inside.call_deferred()


var _adv_header: Button
var _fold_all: Button                    # opens or folds every group on the page


func _sync_fold_all() -> void:
	if _fold_all == null or _settings_current < 0:
		return
	var cards: Array = _settings_pages.cards_of(_dropdown_sections[_settings_current]["content"])
	_fold_all.visible = cards.size() > 2
	_fold_all.text = "Open All" if cards.any(func(k: Control) -> bool: return k.folded) else "Fold All"


## Opens the settings at one group of a page.
func open_settings_at(page: String, group := "") -> void:
	_hide_all_popups()
	_toggle_settings_popup()
	for i in _dropdown_sections.size():
		if _dropdown_sections[i]["title"] != page:
			continue
		_select_settings_page(i, true)
		for k: Control in _settings_pages.cards_of(_dropdown_sections[i]["content"]):
			if k.title == group:
				_show_setting(_dropdown_sections[i], k.box.get_child(0))


func _fold_advanced() -> void:
	var closed := bool(workspace_settings.get("simple_settings", false))
	UiIcons.apply_button_icon(_adv_header, "chevron_right" if closed else "chevron_down", 13.0, "Advanced")
	for i in _dropdown_sections.size():
		if str(_dropdown_sections[i]["title"]) in SettingsPages.ADVANCED:
			(_dropdown_sections[i]["header"] as Control).visible = not closed
			if closed and i == _settings_current:
				_select_settings_page(0)


# Pages differ in width; the settings window must never go off screen.
func _keep_settings_inside() -> void:
	if settings_popup == null or canvas_area == null or not settings_popup.is_inside_tree():
		return
	var area := canvas_area.size
	var pad := Vector2(8.0, 8.0)
	var max_sz := (area - pad * 2.0).max(Vector2(200.0, 200.0))
	if settings_popup.size.x > max_sz.x or settings_popup.size.y > max_sz.y:
		var clamped := settings_popup.size.clamp(SETTINGS_LEAST.min(max_sz), max_sz)
		settings_popup.custom_minimum_size = clamped
		settings_popup.size = clamped
	var max_p := (area - settings_popup.size - pad).max(pad)
	settings_popup.position = settings_popup.position.clamp(pad, max_p)
	if settings_popup.has_meta("_moved_to"):
		settings_popup.set_meta("_moved_to", settings_popup.position)


func _style_settings_list() -> void:
	var pal := _get_active_theme_def()
	var accent: Color = pal["accent"]
	var light := bool(pal.get("is_light", false))
	var bw := int(pal.get("border_w", 1))
	var rad := int(pal.get("card_radius", 10))
	if _settings_top_sep != null:
		_settings_top_sep.color = Color(pal.get("border", Color(0.5, 0.5, 0.5)), clampf((0.35 if bw <= 1 else 0.7) * Tuning.ui_lines, 0.0, 1.0))
	if _settings_side_style != null and _settings_side_frame != null:
		_settings_side_style.bg_color = pal.get("group_bg", Color(0, 0, 0, 0.16))
		_settings_side_style.set_corner_radius_all(rad)
		_settings_side_style.border_color = Color(pal.get("border", Color(0.5, 0.5, 0.5)), 0.32 if bw <= 1 else 0.75)
		_settings_side_style.set_border_width_all(1 if bw > 1 or int(pal.get("hud_radius", 10)) == 0 else 0)
		_settings_side_frame.add_theme_stylebox_override("panel", _settings_side_style)
	for g_pair: Array in _settings_grips:
		if is_instance_valid(g_pair[0]):
			(g_pair[0] as Control).queue_redraw()
	for i in _dropdown_sections.size():
		var hs: StyleBoxFlat = _dropdown_sections[i]["header_style"]
		if i == _settings_current and not _settings_narrow:
			UiThemes.shape_bare_choice(hs, pal, _hairlines())
		else:
			hs.bg_color = Color(accent, 0.0)
			hs.set_corner_radius_all(int(pal.get("btn_radius", 6)))
			hs.set_border_width_all(0)
			hs.shadow_size = 0


# On a narrow window (split screen, phone, resized small) list and page take turns.
func _show_settings_pane(page: bool) -> void:
	if _settings_side_frame != null:
		_settings_side_frame.visible = not _settings_narrow or not page
		_settings_side_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _settings_narrow else Control.SIZE_FILL
		_settings_side_frame.custom_minimum_size.x = 0.0 if _settings_narrow else 196.0
	else:
		_settings_list_scroll.visible = not _settings_narrow or not page
	(_settings_scroll.get_parent() as Control).visible = not _settings_narrow or page
	_settings_back.visible = _settings_narrow and page


func _detach_collapsed_settings_sections() -> void:
	for sec_entry in _dropdown_sections:
		var margin: MarginContainer = sec_entry["margin"]
		if not margin.visible and margin.get_parent() != null:
			margin.get_parent().remove_child(margin)
			margin.set_meta("_icon_epoch", _ui_icon_epoch)


# Same row height, text size and switch look for every setting, respecting touch vs desktop density.
func _touch_size_settings(root: Node) -> void:
	var touch := UiIcons.touch_ui()
	var row_h := 42.0 if touch else 34.0
	var btn_h := 40.0 if touch else 32.0
	var font_sz := UiIcons.body_text()
	for n in root.get_children():
		if n.has_meta("tile") or n.has_meta("small") or n.has_meta("big") or n is HFlowContainer:
			continue
		if n is CheckButton:
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			n.add_theme_font_size_override("font_size", font_sz)
			_size_toggle(n, row_h)
		elif n is Button:
			var step: bool = n.text in ["-", "+"] and n.get_parent().get_child_count() >= 4
			n.custom_minimum_size = Vector2(maxf(n.custom_minimum_size.x, 30.0 if step else 34.0), 30.0 if step else btn_h)
			if not step:
				n.add_theme_font_size_override("font_size", font_sz)
		elif n is HSlider:
			if n.get_index() > 1 and n.get_parent().get_child(0) is Label:
				n.get_parent().get_child(0).custom_minimum_size.x = 136.0
			n.custom_minimum_size.y = 30.0 if touch else 26.0
			n.size_flags_vertical = Control.SIZE_FILL
		elif n is LineEdit or n is SpinBox:
			n.custom_minimum_size.y = btn_h
		elif n is Label:
			# Small print keeps its size difference, but stays readable.
			n.add_theme_font_size_override("font_size", 11 if n.get_theme_font_size("font_size") <= 11 and n.autowrap_mode != TextServer.AUTOWRAP_OFF else font_sz)
		if not (n is Button):
			_touch_size_settings(n)


# A switch keeps its own style, which leaves room for its mark on either side.
func _size_toggle(b: CheckButton, row_h: float) -> void:
	if b is FineToggle:
		b.restyle()
	if Tuning.height(Tuning.row_height) <= 0.0:
		b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, row_h)


func _raise_small_text(root: Node) -> void:
	if root == null:
		return
	for n in root.get_children():
		if n is Label or n is Button or n is LineEdit:
			if n.get_theme_font_size("font_size") < 13:
				n.add_theme_font_size_override("font_size", 12 if n is Label else 13)
			if n is Button and n.text != "" or n is LineEdit:
				n.custom_minimum_size.y = maxf(n.custom_minimum_size.y, 38.0 if UiIcons.touch_ui() else 30.0)
		_raise_small_text(n)


# The same text sizes, row heights and gaps in every small window, big enough for a finger on
# tablets. Runs each time a window opens, because some of them rebuild their rows.
func _even_out_sizes(root: Node, top := true) -> void:
	var touch := UiIcons.touch_ui()
	var row_h := 40.0 if touch else 34.0
	for n in root.get_children():
		if n is CheckButton:
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			n.add_theme_font_size_override("font_size", UiIcons.body_text())
			_size_toggle(n, row_h)
		elif n is Button:
			var step: bool = n.text in ["-", "+"] and n.get_parent() is HBoxContainer and n.get_parent().get_child_count() >= 4
			if step:
				var w := 34.0 if touch else 26.0
				n.custom_minimum_size = Vector2(w, w)
				n.add_theme_font_size_override("font_size", 15)
			else:
				n.custom_minimum_size = Vector2(maxf(n.custom_minimum_size.x, row_h if n.icon != null and n.text == "" else 0.0), maxf(n.custom_minimum_size.y, row_h))
				if n.text != "":
					n.add_theme_font_size_override("font_size", UiIcons.body_text())
		elif n is HSlider:
			n.custom_minimum_size.y = row_h - 6.0
			n.size_flags_vertical = Control.SIZE_FILL
		elif n is LineEdit or n is SpinBox:
			n.custom_minimum_size.y = row_h
			n.add_theme_font_size_override("font_size", UiIcons.body_text())
		elif n is Label:
			if n.autowrap_mode != TextServer.AUTOWRAP_OFF:
				n.add_theme_font_size_override("font_size", 12)
				n.custom_minimum_size.x = maxf(n.custom_minimum_size.x, 220.0)
				# Without a width it counts one letter per line and blows up the window.
				n.size.x = maxf(n.size.x, 300.0)
			elif top:
				# The first line of a window is its title.
				n.add_theme_font_size_override("font_size", 16)
			else:
				n.add_theme_font_size_override("font_size", UiIcons.body_text())
			top = false
		if not (n is Button):
			_even_out_sizes(n, top)
			if n.find_child("*", true, false) != null:
				top = false


static var _settings_plain: StyleBoxEmpty


static func _settings_plain_box() -> StyleBoxEmpty:
	if _settings_plain == null:
		_settings_plain = StyleBoxEmpty.new()
	return _settings_plain


func _add_setting_hint(parent: VBoxContainer, txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 10)
	l.modulate = Color(1.0, 1.0, 1.0, 0.58)
	parent.add_child(l)
	return l


func _add_perf_subheader(parent: VBoxContainer, txt: String) -> Label:
	parent.add_child(HSeparator.new())
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 12)
	l.modulate = Color(1.0, 1.0, 1.0, 0.88)
	parent.add_child(l)
	return l


func _add_labeled_slider(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, step_v: float, init_v: float, on_change: Callable) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(96, 0)
	row.add_child(lbl)

	var sld := FineSlider.new()
	sld.focus_mode = Control.FOCUS_NONE
	sld.min_value = min_v
	sld.max_value = max_v
	sld.step = step_v
	sld.value = init_v
	sld.custom_minimum_size = Vector2(96, 0)
	sld.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sld.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sld.value_changed.connect(func(v: float):
		if _syncing_toolbar:
			return
		on_change.call(v)
	)
	row.add_child(UiIcons.make_slider_step_button(sld, -1.0))
	row.add_child(sld)
	row.add_child(UiIcons.make_slider_step_button(sld, 1.0))

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(46, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(val_lbl)

	return {"row": row, "slider": sld, "val": val_lbl}


var _settings_search: LineEdit
var _settings_results: VBoxContainer


# Lists matching settings; choosing one opens its section and scrolls to it.
func _on_settings_search(query: String) -> void:
	for n in _settings_results.get_children():
		_settings_results.remove_child(n)
		n.queue_free()
	var words := query.strip_edges().to_lower().split(" ", false)
	var active := not words.is_empty()
	_settings_results.visible = active
	_settings_panes.visible = not active
	if active:
		while _settings_pages.next_todo() != "":
			_settings_pages.ensure(_settings_pages.next_todo())
		var by_name: Array = []
		var by_text: Array = []
		for sec in _dropdown_sections:
			for row: Node in _setting_rows(sec["content"]):
				if not (row is Control) or not (row as Control).visible:
					continue
				var name_txt := _setting_name(row)
				if name_txt == "":
					continue
				if row.has_meta("search"):
					name_txt = "%s: %s" % [str(row.get_meta("search")).get_slice("|", 0), name_txt]
				var hay := (_setting_words(row) + " " + str(sec["title"])).to_lower()
				var in_name := true
				var in_text := true
				for w in words:
					in_name = in_name and name_txt.to_lower().contains(w)
					in_text = in_text and hay.contains(w)
				if row is HSeparator:
					continue
				if in_name:
					by_name.append([name_txt, sec, row])
				elif in_text:
					by_text.append([name_txt, sec, row])
		by_name.append_array(by_text)
		var found := mini(by_name.size(), 9)
		for i in found:
			var hit: Array = by_name[i]
			var b := Button.new()
			b.text = "%s  ·  %s" % [hit[0], hit[1]["title"]]
			b.tooltip_text = b.text
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(0, 38)
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_size_override("font_size", 14)
			b.pressed.connect(_show_setting.bind(hit[1], hit[2]))
			_settings_results.add_child(b)
		if found == 0:
			var l := Label.new()
			l.text = "Nothing found"
			l.modulate.a = 0.6
			_settings_results.add_child(l)
	_clamp_settings_popup_size()


# The settings of a page, wherever its cards hold them.
func _setting_rows(content: Node) -> Array:
	var out: Array = []
	for n in content.get_children():
		if n.has_meta("card"):
			out.append_array(n.get_child(0).get_children())
		else:
			out.append(n)
	return out


# The visible name of a settings row: its own text, or that of its first labelled child.
func _setting_name(n: Node) -> String:
	if n is Label:
		# Small print below a control is found through that control instead.
		return "" if n.get_parent() is VBoxContainer else (n as Label).text
	if n is Button and not (n is OptionButton):
		return (n as Button).text
	for ch in n.get_children():
		var t := _setting_name(ch)
		if t.strip_edges().length() > 1:
			return t
	return ""


func _setting_words(n: Node) -> String:
	var out := str(n.get_meta("search", ""))
	if n is Label:
		out = (n as Label).text
	elif n is Button:
		out = (n as Button).text + " " + (n as Button).tooltip_text
	for ch in n.get_children():
		out += " " + _setting_words(ch)
	return out


func _show_setting(sec: Dictionary, row: Control) -> void:
	_settings_search.text = ""
	_settings_search.release_focus()
	_on_settings_search("")
	_select_settings_page(_dropdown_sections.find(sec), true)
	_clamp_settings_popup_size()
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(row) or not row.is_inside_tree():
		return
	var up: Node = row
	while up != null and not up.has_meta("card"):
		up = up.get_parent()
	if up != null and up.folded:
		up.folded = false
		_sync_fold_all()
		await get_tree().process_frame
	# A page that was just put in place needs a moment until its full height is known.
	for i in 6:
		var y := row.global_position.y - _settings_page.global_position.y
		_settings_scroll.scroll_vertical = maxi(0, int(y / maxf(0.01, get_global_transform().get_scale().y)) - 60)
		await get_tree().process_frame
		if not is_instance_valid(row) or not row.is_inside_tree():
			return
	var tw := row.create_tween().set_loops(2)
	var base := row.modulate
	tw.tween_property(row, "modulate:a", 0.25, 0.18)
	tw.tween_property(row, "modulate:a", base.a, 0.25)


func _setup_settings_popup() -> void:
	settings_popup = PanelContainer.new()
	settings_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_popup.visible = false
	settings_popup.z_index = 25
	settings_popup.add_theme_stylebox_override("panel", _make_hud_style(10, 10, 10))
	var saved_sz: Variant = workspace_settings.get("settings_win_size", [])
	if saved_sz is Array and (saved_sz as Array).size() == 2:
		_settings_win_size = Vector2(float(saved_sz[0]), float(saved_sz[1]))

	Motion.attach_popup(settings_popup)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_popup.add_child(outer)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 6)
	title_row.mouse_filter = Control.MOUSE_FILTER_STOP
	title_row.mouse_default_cursor_shape = Control.CURSOR_MOVE
	title_row.tooltip_text = "Drag to move · Double-click to maximize"
	title_row.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.double_click and ev.pressed:
			_settings_full = not _settings_full
			_clamp_settings_popup_size()
			_keep_settings_inside()
	)
	outer.add_child(title_row)
	var grip_ic := UiIcons.make_icon_rect("grip", 14.0)
	grip_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grip_ic.modulate.a = 0.45
	grip_ic.custom_minimum_size.x = 16
	title_row.add_child(grip_ic)
	_settings_back = Button.new()
	UiIcons.apply_button_icon(_settings_back, "arrow_left", 16.0)
	_settings_back.flat = true
	_settings_back.focus_mode = Control.FOCUS_NONE
	_settings_back.custom_minimum_size = Vector2(36, 34) if UiIcons.touch_ui() else Vector2(30, 30)
	_settings_back.visible = false
	_settings_back.pressed.connect(func(): _show_settings_pane(false))
	title_row.add_child(_settings_back)
	var title := Label.new()
	title.text = "Settings"
	title.add_theme_font_size_override("font_size", 16)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(title)
	_settings_charm_box = HBoxContainer.new()
	_settings_charm_box.add_theme_constant_override("separation", 3)
	_settings_charm_box.visible = false
	title_row.add_child(_settings_charm_box)
	_settings_search = LineEdit.new()
	_settings_search.placeholder_text = "Search settings"
	_settings_search.clear_button_enabled = true
	_settings_search.right_icon = UiIcons.get_icon("search", 14.0)
	_settings_search.set_meta("_ui_icon_name", "search")
	_settings_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_search.custom_minimum_size = Vector2(100, 34 if UiIcons.touch_ui() else 30)
	_settings_search.text_changed.connect(_on_settings_search)
	_settings_search.text_submitted.connect(func(_t: String):
		if _settings_results.get_child_count() > 0 and _settings_results.get_child(0) is Button:
			(_settings_results.get_child(0) as Button).pressed.emit()
	)
	title_row.add_child(_settings_search)
	var b_close := Button.new()
	UiIcons.apply_button_icon(b_close, "close", 16.0)
	b_close.flat = true
	b_close.focus_mode = Control.FOCUS_NONE
	b_close.custom_minimum_size = Vector2(36, 34) if UiIcons.touch_ui() else Vector2(30, 30)
	b_close.pressed.connect(_hide_all_popups)
	title_row.add_child(b_close)

	_settings_top_sep = ColorRect.new()
	_settings_top_sep.custom_minimum_size.y = 1
	_settings_top_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(_settings_top_sep)

	_settings_accent_bar = TextureRect.new()
	_settings_accent_bar.custom_minimum_size = Vector2(0, 4)
	_settings_accent_bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_settings_accent_bar.stretch_mode = TextureRect.STRETCH_SCALE
	_settings_accent_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_accent_bar.visible = false
	outer.add_child(_settings_accent_bar)

	_settings_results = VBoxContainer.new()
	_settings_results.visible = false
	_settings_results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(_settings_results)

	_settings_panes = HBoxContainer.new()
	_settings_panes.add_theme_constant_override("separation", 10)
	_settings_panes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_panes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(_settings_panes)
	_settings_side_style = UiIcons.smooth_stylebox(StyleBoxFlat.new())
	_settings_side_style.content_margin_left = 6
	_settings_side_style.content_margin_right = 6
	_settings_side_style.content_margin_top = 6
	_settings_side_style.content_margin_bottom = 6
	_settings_side_frame = PanelContainer.new()
	_settings_side_frame.add_theme_stylebox_override("panel", _settings_side_style)
	_settings_side_frame.custom_minimum_size.x = 196.0
	_settings_side_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_panes.add_child(_settings_side_frame)
	_settings_list_scroll = ScrollContainer.new()
	_settings_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_side_frame.add_child(_settings_list_scroll)
	TouchScroll.attach(_settings_list_scroll)
	_settings_root_vbox = VBoxContainer.new()
	_settings_root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_root_vbox.add_theme_constant_override("separation", 2)
	_settings_list_scroll.add_child(_settings_root_vbox)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	_settings_panes.add_child(right)
	_settings_page_title = Label.new()
	_settings_page_title.add_theme_font_size_override("font_size", 17)
	_settings_page_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var page_head := HBoxContainer.new()
	page_head.add_child(_settings_page_title)
	right.add_child(page_head)
	_fold_all = Button.new()
	_fold_all.flat = true
	_fold_all.focus_mode = Control.FOCUS_NONE
	_fold_all.add_theme_font_size_override("font_size", 13)
	_fold_all.modulate.a = 0.75
	_fold_all.pressed.connect(func():
		var cards: Array = _settings_pages.cards_of(_dropdown_sections[_settings_current]["content"])
		var open: bool = cards.any(func(k: Control) -> bool: return k.folded)
		for k: Control in cards:
			k.folded = not open
			k.folded_changed.emit()
	)
	page_head.add_child(_fold_all)
	_settings_scroll = ScrollContainer.new()
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_settings_scroll)
	TouchScroll.attach(_settings_scroll)
	_settings_page = VBoxContainer.new()
	_settings_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_scroll.add_child(_settings_page)

	_settings_pages = SettingsPages.new()
	_settings_pages.folds = true
	_settings_pages.setup(self, func(title: String) -> VBoxContainer:
		if SETTINGS_GROUPS.has(title):
			_settings_group_label(SETTINGS_GROUPS[title])
		return _make_settings_dropdown(_settings_root_vbox, title)
	)

	# Sync, backup and storage
	var sec_sync: VBoxContainer = _settings_pages.card(_make_settings_dropdown(_settings_root_vbox, "Sync & Storage"), "Cloud Sync (WebDAV)")

	chk_sync_enabled = FineToggle.new()
	chk_sync_enabled.text = "Sync Automatically"
	chk_sync_enabled.focus_mode = Control.FOCUS_NONE
	chk_sync_enabled.toggled.connect(func(_on: bool):
		if _syncing_toolbar:
			return
		_save_sync_config_from_ui()
	)
	sec_sync.add_child(chk_sync_enabled)

	var make_sync_field := func(lbl_txt: String, placeholder: String, secret: bool = false) -> Dictionary:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var l := Label.new()
		l.text = lbl_txt
		l.custom_minimum_size = Vector2(96, 0)
		l.add_theme_font_size_override("font_size", 12)
		row.add_child(l)
		var le := LineEdit.new()
		le.placeholder_text = placeholder
		le.secret = secret
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		le.custom_minimum_size = Vector2(180, 0)
		le.text_changed.connect(func(_t: String):
			if not _syncing_toolbar:
				_save_sync_config_from_ui()
		)
		row.add_child(le)
		sec_sync.add_child(row)
		return {"row": row, "edit": le}

	var f_url: Dictionary = make_sync_field.call("WebDAV URL", "https://cloud.uni.edu/remote.php/dav/files/user/", false)
	edit_sync_url = f_url["edit"]
	var f_dir: Dictionary = make_sync_field.call("Remote Folder", "DrawVec", false)
	edit_sync_folder = f_dir["edit"]

	var sync_lf_row := HBoxContainer.new()
	sync_lf_row.add_theme_constant_override("separation", 6)
	var lbl_slf := Label.new()
	lbl_slf.text = "Folder to Sync"
	lbl_slf.custom_minimum_size = Vector2(96, 0)
	lbl_slf.add_theme_font_size_override("font_size", 12)
	sync_lf_row.add_child(lbl_slf)
	opt_sync_local_folder = OptionButton.new()
	opt_sync_local_folder.focus_mode = Control.FOCUS_NONE
	opt_sync_local_folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_sync_local_folder.tooltip_text = "Sync one folder or all notes"
	opt_sync_local_folder.item_selected.connect(func(_idx: int):
		if not _syncing_toolbar:
			_save_sync_config_from_ui()
	)
	sync_lf_row.add_child(opt_sync_local_folder)
	btn_sync_new_folder = Button.new()
	UiIcons.apply_button_icon(btn_sync_new_folder, "plus", 14.0)
	btn_sync_new_folder.focus_mode = Control.FOCUS_NONE
	btn_sync_new_folder.custom_minimum_size = Vector2(28, 26)
	btn_sync_new_folder.tooltip_text = "New Folder"
	btn_sync_new_folder.pressed.connect(func():
		if notes_manager == null or webdav_sync == null:
			return
		notes_manager.prompt_user("New Folder", "Uni", func(raw_name: String):
			var created := notes_manager.create_folder("", raw_name)
			if created.is_empty():
				return
			var cur: Dictionary = webdav_sync.get_config()
			cur["local_folder"] = created
			webdav_sync.save_config(cur)
			_refresh_sync_folder_options(created)
			_update_sync_browser_btn(webdav_sync.is_syncing())
		)
	)
	sync_lf_row.add_child(btn_sync_new_folder)
	sec_sync.add_child(sync_lf_row)

	var f_user: Dictionary = make_sync_field.call("Username", "username", false)
	edit_sync_user = f_user["edit"]
	var f_pw: Dictionary = make_sync_field.call("App Password", "paste app password", true)
	edit_sync_password = f_pw["edit"]
	btn_sync_pw_toggle = Button.new()
	btn_sync_pw_toggle.text = "Show"
	btn_sync_pw_toggle.focus_mode = Control.FOCUS_NONE
	btn_sync_pw_toggle.custom_minimum_size = Vector2(48, 0)
	btn_sync_pw_toggle.pressed.connect(func():
		edit_sync_password.secret = not edit_sync_password.secret
		btn_sync_pw_toggle.text = "Show" if edit_sync_password.secret else "Hide"
	)
	(f_pw["row"] as HBoxContainer).add_child(btn_sync_pw_toggle)

	var sync_int_row := HBoxContainer.new()
	sync_int_row.add_theme_constant_override("separation", 6)
	var lbl_sint := Label.new()
	lbl_sint.text = "Sync Interval"
	lbl_sint.custom_minimum_size = Vector2(96, 0)
	lbl_sint.add_theme_font_size_override("font_size", 12)
	sync_int_row.add_child(lbl_sint)
	opt_sync_interval = OptionButton.new()
	opt_sync_interval.focus_mode = Control.FOCUS_NONE
	opt_sync_interval.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for si in range(SYNC_INTERVAL_LABELS.size()):
		opt_sync_interval.add_item(SYNC_INTERVAL_LABELS[si], si)
	opt_sync_interval.item_selected.connect(func(_idx: int):
		if not _syncing_toolbar:
			_save_sync_config_from_ui()
	)
	sync_int_row.add_child(opt_sync_interval)
	sec_sync.add_child(sync_int_row)

	var sync_btn_row := HBoxContainer.new()
	sync_btn_row.add_theme_constant_override("separation", 6)
	btn_sync_test = Button.new()
	btn_sync_test.text = "Test Connection"
	btn_sync_test.focus_mode = Control.FOCUS_NONE
	btn_sync_test.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_sync_test.pressed.connect(func():
		if webdav_sync == null:
			return
		_save_sync_config_from_ui()
		_set_sync_status("Testing...", Color(0.75, 0.85, 1.0))
		btn_sync_test.disabled = true
		webdav_sync.test_connection_async(webdav_sync.get_config())
	)
	sync_btn_row.add_child(btn_sync_test)

	btn_sync_now = Button.new()
	UiIcons.apply_button_icon(btn_sync_now, "cloud_sync", 16.0, "Sync Now")
	btn_sync_now.focus_mode = Control.FOCUS_NONE
	btn_sync_now.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_sync_now.pressed.connect(func(): _trigger_manual_sync())
	sync_btn_row.add_child(btn_sync_now)
	sec_sync.add_child(sync_btn_row)

	lbl_sync_status = Label.new()
	lbl_sync_status.text = _sync_status_msg
	lbl_sync_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_sync_status.add_theme_font_size_override("font_size", 11)
	lbl_sync_status.modulate = Color(0.85, 0.88, 0.94, 0.85)
	sec_sync.add_child(lbl_sync_status)

	var sec_backup: VBoxContainer = _settings_pages.card(_dropdown_sections[-1]["content"], "Backup")

	btn_backup_all_settings = Button.new()
	UiIcons.apply_button_icon(btn_backup_all_settings, "backup", 16.0, "Back Up All Notes...")
	btn_backup_all_settings.focus_mode = Control.FOCUS_NONE
	btn_backup_all_settings.tooltip_text = "Saves all notes and PDFs as one ZIP"
	btn_backup_all_settings.pressed.connect(_start_backup_all_notes)
	sec_backup.add_child(btn_backup_all_settings)

	lbl_backup_status = Label.new()
	lbl_backup_status.text = ""
	lbl_backup_status.visible = false
	lbl_backup_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_backup_status.add_theme_font_size_override("font_size", 11)
	lbl_backup_status.modulate = Color(0.85, 0.88, 0.94, 0.85)
	sec_backup.add_child(lbl_backup_status)

	_settings_pages.add_storage(_dropdown_sections[-1]["content"])
	_settings_pages._fold_page("Sync & Storage", _dropdown_sections[-1]["content"])
	_settings_root_vbox.add_child(HSeparator.new())
	_adv_header = Button.new()
	_adv_header.flat = true
	_adv_header.focus_mode = Control.FOCUS_NONE
	_adv_header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_adv_header.modulate.a = 0.7
	_adv_header.custom_minimum_size = Vector2(0, 34)
	_adv_header.add_theme_font_size_override("font_size", 13)
	_adv_header.pressed.connect(func():
		workspace_settings["simple_settings"] = not bool(workspace_settings.get("simple_settings", false))
		_fold_advanced()
		_save_workspace()
	)
	_settings_root_vbox.add_child(_adv_header)
	_settings_pages.setup_advanced(func(title: String) -> VBoxContainer: return _make_settings_dropdown(_settings_root_vbox, title))
	_fold_advanced()
	var b_export_pdf := Button.new()
	UiIcons.apply_button_icon(b_export_pdf, "export_pdf", 17.0, "Export as PDF...")
	b_export_pdf.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_export_pdf.focus_mode = Control.FOCUS_NONE
	b_export_pdf.custom_minimum_size = Vector2(0, 42)
	b_export_pdf.flat = true
	b_export_pdf.add_theme_font_size_override("font_size", 15)
	b_export_pdf.pressed.connect(_open_export_pdf_popup)
	_settings_group_label("This Note")
	_settings_root_vbox.add_child(b_export_pdf)
	for e: Array in [["image", "Export as Picture...", ask_picture], ["history", "Older Versions...", func(): if not canvases.is_empty(): show_versions(get_active_canvas().current_notebook, get_active_canvas().current_note)]]:
		var eb := Button.new()
		UiIcons.apply_button_icon(eb, e[0], 17.0, e[1])
		eb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		eb.focus_mode = Control.FOCUS_NONE
		eb.custom_minimum_size = Vector2(0, 42)
		eb.flat = true
		eb.add_theme_font_size_override("font_size", 15)
		eb.pressed.connect(e[2])
		_settings_root_vbox.add_child(eb)
	for sec_entry in _dropdown_sections:
		_touch_size_settings(sec_entry["content"])
	for i in _dropdown_sections.size():
		if _dropdown_sections[i]["title"] == "Appearance":
			_select_settings_page(i)
	var s_over := Control.new()
	s_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_popup.add_child(s_over)
	_settings_grips.clear()
	for right_g: bool in [true, false]:
		s_over.add_child(_make_settings_grip(right_g))
	s_over.resized.connect(func():
		for gp: Array in _settings_grips:
			var gr: Control = gp[0]
			var is_r: bool = bool(gp[1])
			gr.position = Vector2(s_over.size.x - 20.0 if is_r else -10.0, s_over.size.y - 20.0)
	)
	canvas_area.add_child(settings_popup)
	if webdav_sync != null:
		_populate_sync_ui_from_config()


func _make_settings_grip(right: bool) -> Control:
	var g := Control.new()
	g.custom_minimum_size = Vector2(30, 30)
	g.size = Vector2(30, 30)
	g.mouse_filter = Control.MOUSE_FILTER_STOP
	g.mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE if right else Control.CURSOR_BDIAGSIZE
	g.tooltip_text = "Drag to resize · Double-click to reset"
	g.draw.connect(func():
		var pal := _get_active_theme_def()
		var c := Color(pal.get("text", Color.WHITE), 0.75 if _settings_pull != Vector2.INF else 0.4)
		for i in 3:
			var d := 4.0 + i * 4.5
			var at := g.size - Vector2(4, 4)
			var a := at - Vector2(d, 0)
			var b := at - Vector2(0, d)
			if not right:
				a.x = g.size.x - a.x
				b.x = g.size.x - b.x
			g.draw_line(a, b, c, 1.6, true)
	)
	g.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			g.accept_event()
			if ev.double_click and ev.pressed:
				_settings_full = false
				_settings_pull = Vector2.INF
				_settings_win_size = Vector2.ZERO
				workspace_settings.erase("settings_win_size")
				_save_workspace()
				_clamp_settings_popup_size()
				_keep_settings_inside()
			elif ev.pressed:
				_settings_pull = g.get_global_transform() * ev.position
				_settings_full = false
				settings_popup.set_meta("_s_pull_from", Rect2(settings_popup.position, settings_popup.size))
			elif _settings_pull != Vector2.INF:
				_settings_pull = Vector2.INF
				_settings_win_size = settings_popup.size
				workspace_settings["settings_win_size"] = [roundf(_settings_win_size.x), roundf(_settings_win_size.y)]
				_save_workspace()
			g.queue_redraw()
		elif ev is InputEventMouseMotion and _settings_pull != Vector2.INF:
			g.accept_event()
			_resize_settings_to(g.get_global_transform() * ev.position - _settings_pull, right)
	)
	_settings_grips.append([g, right])
	return g


func _resize_settings_to(by: Vector2, right: bool) -> void:
	if settings_popup == null or canvas_area == null or not settings_popup.has_meta("_s_pull_from"):
		return
	var from: Rect2 = settings_popup.get_meta("_s_pull_from")
	var area := canvas_area.size
	var pad := 8.0
	var max_w := (area.x - pad - from.position.x) if right else (from.end.x - pad)
	var max_h := area.y - pad - from.position.y
	var max_sz := Vector2(maxf(200.0, max_w), maxf(200.0, max_h))
	var least := SETTINGS_LEAST.min(max_sz)
	var to := (from.size + Vector2(by.x if right else -by.x, by.y)).clamp(least, max_sz)
	_settings_win_size = to
	var narrow := to.x < 560.0
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if narrow else ScrollContainer.SCROLL_MODE_DISABLED
	if narrow != _settings_narrow:
		_settings_narrow = narrow
		_show_settings_pane(false)
		_style_settings_list()
		if _settings_pages != null:
			_settings_pages.sync()
	settings_popup.custom_minimum_size = to
	settings_popup.size = to
	if not right:
		settings_popup.position.x = maxf(pad, from.end.x - to.x)
	_keep_settings_inside()


func _apply_global_setting(key: String, val) -> void:
	if key == "notes_show_layers":
		if app_mode() == "notes" and not bool(val) and layers_popup != null and layers_popup.visible:
			layers_popup.visible = false
		_sync_pdf_nav_ui()
		_save_workspace()
		return
	for c in canvases:
		if c == null:
			continue
		if c.fingers.KEYS.has(key):
			c.fingers.chosen[key] = str(val)
			continue
		match key:
			"use_pressure": c.use_pressure = bool(val)
			"min_pressure_scale": c.min_pressure_scale = float(val)
			"pressure_curve_mode": c.pressure_curve_mode = int(val)
			"width_dynamics_mode": c.width_dynamics_mode = int(val)
			"width_dynamics_strength": c.width_dynamics_strength = float(val)
			"nib_angle_deg": c.nib_angle_deg = float(val)
			"stroke_taper_mode": c.stroke_taper_mode = int(val)
			"stroke_taper_strength": c.stroke_taper_strength = float(val)
			"smoothing_algorithm": c.smoothing_algorithm = int(val)
			"smoothing": c.smoothing = float(val)
			"stroke_end_catchup": c.stroke_end_catchup = bool(val)
			"end_catchup_strength": c.end_catchup_strength = float(val)
			"line_cleanup": c.line_cleanup = clampf(float(val), 0.0, 1.0)
			"width_response": c.width_response = float(val)
			"stroke_taper_length": c.stroke_taper_length = float(val)
			"ink_effect": c.ink_effect = int(val)
			"ink_strength": c.ink_strength = float(val)
			"ink_length": c.ink_length = float(val)
			"ink_color2": c.ink_color2 = str(val)
			"pen_look": c.pen_look = InkBrush.tidy(val) if val is Dictionary else {}
			"hl_look": c.hl_look = InkBrush.tidy(val) if val is Dictionary else {}
			"width_mix": c.width_mix = (val as Dictionary).duplicate() if val is Dictionary else {}
			"pressure_points": _use_pressure_points(val)
			"grid_shape_rows": c.grid_shape_rows = clampi(int(val), 1, 24)
			"grid_shape_cols": c.grid_shape_cols = clampi(int(val), 1, 24)
			"page_guide_mode":
				c.page_guide_mode = clampi(int(val), 0, 2)
				c._refresh()
			"hold_shape_enabled": c.hold_shape_enabled = bool(val)
			"hold_shape_delay": c.hold_shape_delay = float(val)
			"dash_length_scale":
				c.dash_length_scale = float(val)
			"dash_gap_scale":
				c.dash_gap_scale = float(val)
			"highlighter_opacity": c.highlighter_opacity = float(val)
			"hull_highlighter_opacity": c.hull_highlighter_opacity = float(val)
			"highlighter_straight_line": c.highlighter_straight_line = bool(val)
			"hull_highlighter_rect_mode": c.hull_highlighter_rect_mode = bool(val)
			"hull_highlighter_radius": c.hull_highlighter_radius = float(val)
			"rect_highlight_corner_radius": c.rect_highlight_corner_radius = float(val)
			"shape_corner_radius": c.shape_corner_radius = float(val)
			"pen_fill_enabled": c.pen_fill_enabled = bool(val)
			"shape_fill_enabled": c.shape_fill_enabled = bool(val)
			"fill_opacity": c.fill_opacity = float(val)
			"arrow_head_scale": c.arrow_head_scale = float(val)
			"arrow_head_style": c.arrow_head_style = int(val)
			"coord_axes_mode": c.coord_axes_mode = clampi(int(val), 0, 3)
			"coord_arrows": c.coord_arrows = clampi(int(val), 0, 2)
			"coord_ticks": c.coord_ticks = bool(val)
			"coord_grid": c.coord_grid = bool(val)
			"coord_tick_step": c.coord_tick_step = clampf(float(val), 8.0, 200.0)
			"eraser_partial": c.eraser_partial = bool(val)
			"lasso_eraser_partial": c.lasso_eraser_partial = bool(val)
			"lasso_eraser_rect_mode": c.lasso_eraser_rect_mode = bool(val)
			"eraser_radius_px": c.eraser_radius_px = float(val)
			"eraser_affects_highlighters": c.eraser_affects_highlighters = bool(val)
			"pen_inverted_uses_whole_stroke": c.pen_inverted_uses_whole_stroke = bool(val)
			"auto_select_inserted": c.auto_select_inserted = bool(val)
			"formula_mode": c.formula_mode = str(val)
			"selection_fill_enabled": c.selection_fill_enabled = bool(val)
			"select_strokes": c.select_strokes = bool(val)
			"select_highlights": c.select_highlights = bool(val)
			"select_images": c.select_images = bool(val)
			"select_pdfs": c.select_pdfs = bool(val)
			"selection_rect_mode": c.selection_rect_mode = bool(val)
			"pan_inertia_enabled":
				c.pan_inertia_enabled = bool(val)
				if not c.pan_inertia_enabled:
					c._stop_pan_inertia()
			"vertical_scroll_lock_enabled": c.vertical_scroll_lock_enabled = bool(val)
			"vertical_scroll_lock_angle": c.vertical_scroll_lock_angle = float(val)
			"dark_mode":
				c.set_dark_mode(bool(val))
				if notes_manager != null:
					notes_manager.dark_pages = bool(val)
				_sync_page_effect.call_deferred()
				_sync_ios_status_bar()
			"dark_pictures": c.set_dark_pictures(int(val))
			"old_pictures": c.set_old_pictures(bool(val))
			"dark_pdf_contrast": c.set_dark_pdf_contrast(float(val))
			"pdf_tint", "pdf_paper", "pdf_text", "pdf_colors", "pdf_photos", "pdf_clean", "pdf_photo_light", "pdf_ink", "pdf_old", "pdf_areas", "pdf_shine": c.set_pdf_look(key.trim_prefix("pdf_"), val)
			"selection_size_slider_mode":
				c.selection_size_slider_mode = int(val)
				c._update_selection_menu()
			"selection_opacity_slider_mode":
				c.selection_opacity_slider_mode = int(val)
				c._update_selection_menu()
			"rotate_zone_px":
				c.rotate_zone_px = float(val)
			"min_selection_box_px":
				c.min_selection_box_px = maxf(0.0, float(val))
				if c._has_selection():
					c._update_selection_menu()
			"pdf_page_width": c.pdf_page_width = float(val)
			"pdf_page_gap": c.pdf_page_gap = float(val)
			"pdf_column_gap": c.pdf_column_gap = float(val)
			"hide_os_cursor": c.hide_os_cursor = bool(val)
			"show_pen_tip": c.show_pen_tip = bool(val)
			"cursor_style":
				c.cursor_style = int(val)
				c.overlay.queue_redraw()
			"zoom_step_factor": c.zoom_step_factor = float(val)
			"palm_rejection_ms": c.palm_rejection_ms = int(val)
			"touch_hold_menu_delay": c.touch_hold_menu_delay = float(val)
			"finger_draw_mode": c.finger_draw_mode = bool(val)
			"gesture_tap2": c.tap2_action = str(val)
			"gesture_tap3": c.tap3_action = str(val)
			"gesture_tap4": c.tap4_action = str(val)
			"gesture_tap5": c.tap5_action = str(val)
			"canvas_turn":
				c.can_turn = bool(val)
				if not c.can_turn:
					c.animate_turn(0.0)
			"gesture_double": c.double_action = str(val)
			"gesture_pen_twice": c.pen_taps.twice = str(val)
			"gesture_pen_rest": c.pen_taps.rest = str(val)
			"gesture_pen_rest_s": c.pen_taps.rest_s = float(val)
			"gesture_hold": c.hold_action = str(val)
			"writing_hand": c.left_handed = str(val) == "left"
		c._refresh()


func _apply_all_settings_to_canvas(c: InkCanvas, include_note_defaults: bool = true) -> void:
	if c == null:
		return
	var s := workspace_settings
	if include_note_defaults:
		c.grid_type = int(s.get("grid_type", 0)) as InkCanvas.GridType
		c.grid_spacing = float(s.get("grid_spacing", 32.0))
		c.grid_color = Color.html(str(s.get("grid_color", Color(0.62, 0.62, 0.66, 0.45).to_html(true))))
		c.grid_line_scale = float(s.get("grid_line_scale", 1.0))
		c.paper_color = Color.html(str(s.get("paper_color", Color(0.98, 0.97, 0.94).to_html(false))))
		c.pdf_dual_page = bool(s.get("pdf_dual_page", false))
		c.pdf_cover_alone = bool(s.get("pdf_cover_alone", false))
	c.use_pressure = bool(s.get("use_pressure", true))
	c.min_pressure_scale = float(s.get("min_pressure_scale", 0.3))
	c.pressure_curve_mode = int(s.get("pressure_curve_mode", int(PenDynamics.PressureCurve.BALANCED)))
	c.width_dynamics_mode = int(s.get("width_dynamics_mode", int(PenDynamics.Mode.PRESSURE_LINEAR)))
	c.width_dynamics_strength = float(s.get("width_dynamics_strength", 1.0))
	c.nib_angle_deg = float(s.get("nib_angle_deg", 45.0))
	c.stroke_taper_mode = int(s.get("stroke_taper_mode", int(PenDynamics.TaperMode.NONE)))
	c.stroke_taper_strength = float(s.get("stroke_taper_strength", 0.5))
	c.smoothing_algorithm = int(s.get("smoothing_algorithm", int(StrokeSmoother.Algorithm.ONE_EURO)))
	c.smoothing = float(s.get("smoothing", 0.2))
	c.stroke_end_catchup = bool(s.get("stroke_end_catchup", true))
	c.end_catchup_strength = float(s.get("end_catchup_strength", 1.0)) if c.stroke_end_catchup else 0.0
	c.line_cleanup = clampf(float(s.get("line_cleanup", 0.5)), 0.0, 1.0)
	c.width_response = float(s.get("width_response", 0.5))
	c.stroke_taper_length = float(s.get("stroke_taper_length", 1.0))
	c.ink_effect = int(s.get("ink_effect", 0))
	c.ink_strength = float(s.get("ink_strength", 1.0))
	c.ink_length = float(s.get("ink_length", 300.0))
	c.ink_color2 = str(s.get("ink_color2", "light"))
	c.pen_look = InkBrush.tidy(s["pen_look"]) if s.get("pen_look") is Dictionary else {}
	c.hl_look = InkBrush.tidy(s["hl_look"]) if s.get("hl_look") is Dictionary else {}
	c.width_mix = (s["width_mix"] as Dictionary).duplicate() if s.get("width_mix") is Dictionary else {}
	_use_pressure_points(s.get("pressure_points"))
	c.grid_shape_rows = clampi(int(s.get("grid_shape_rows", 4)), 1, 24)
	c.grid_shape_cols = clampi(int(s.get("grid_shape_cols", 4)), 1, 24)
	c.page_guide_mode = clampi(int(s.get("page_guide_mode", 0)), 0, 2)
	InkCanvas.PageMargins.set_usual(s)
	if not c.has_pdf_pages():
		c.margins.read({})
	c.hold_shape_enabled = bool(s.get("hold_shape_enabled", true))
	c.hold_shape_delay = float(s.get("hold_shape_delay", 0.45))
	c.dash_length_scale = float(s.get("dash_length_scale", 1.0))
	c.dash_gap_scale = float(s.get("dash_gap_scale", 1.0))
	c.highlighter_opacity = float(s.get("highlighter_opacity", 0.48))
	c.hull_highlighter_opacity = float(s.get("hull_highlighter_opacity", 0.48))
	c.highlighter_straight_line = bool(s.get("highlighter_straight_line", false))
	c.app_mode = app_mode()
	c.hull_highlighter_rect_mode = bool(s.get("hull_highlighter_rect_mode", false))
	c.hull_highlighter_radius = float(s.get("hull_highlighter_radius", 8.0))
	c.rect_highlight_corner_radius = float(s.get("rect_highlight_corner_radius", 0.0))
	c.shape_corner_radius = float(s.get("shape_corner_radius", 0.0))
	c.pen_fill_enabled = bool(s.get("pen_fill_enabled", false))
	c.shape_fill_enabled = bool(s.get("shape_fill_enabled", false))
	c.fill_opacity = float(s.get("fill_opacity", 0.35))
	c.arrow_head_scale = float(s.get("arrow_head_scale", 1.0))
	c.arrow_head_style = int(s.get("arrow_head_style", 0))
	c.coord_axes_mode = clampi(int(s.get("coord_axes_mode", 0)), 0, 3)
	c.coord_arrows = clampi(int(s.get("coord_arrows", 1)), 0, 2)
	c.coord_ticks = bool(s.get("coord_ticks", true))
	c.coord_grid = bool(s.get("coord_grid", false))
	c.coord_tick_step = clampf(float(s.get("coord_tick_step", 32.0)), 8.0, 200.0)
	c.eraser_partial = bool(s.get("eraser_partial", true))
	c.lasso_eraser_partial = bool(s.get("lasso_eraser_partial", false))
	c.lasso_eraser_rect_mode = bool(s.get("lasso_eraser_rect_mode", false))
	c.eraser_radius_px = float(s.get("eraser_radius_px", 14.0))
	c.eraser_affects_highlighters = bool(s.get("eraser_affects_highlighters", true))
	c.pen_inverted_uses_whole_stroke = bool(s.get("pen_inverted_uses_whole_stroke", true))
	c.auto_select_inserted = bool(s.get("auto_select_inserted", true))
	c.formula_mode = str(s.get("formula_mode", "ask"))
	c.selection_fill_enabled = bool(s.get("selection_fill_enabled", false))
	c.select_strokes = bool(s.get("select_strokes", true))
	c.select_highlights = bool(s.get("select_highlights", true))
	c.select_images = bool(s.get("select_images", true))
	c.select_pdfs = bool(s.get("select_pdfs", true))
	c.selection_rect_mode = bool(s.get("selection_rect_mode", false))
	c.set_dark_mode(bool(s.get("dark_mode", false)))
	if notes_manager != null:
		notes_manager.dark_pages = bool(s.get("dark_mode", false))
	c.set_dark_pictures(int(s.get("dark_pictures", 1)))
	c.set_old_pictures(bool(s.get("old_pictures", false)))
	c.set_dark_pdf_contrast(float(s.get("dark_pdf_contrast", 1.55)))
	for k: Array in [["paper", 0.085], ["text", 0.91], ["colors", 1.0], ["photo_light", 0.9], ["ink", 0.15], ["areas", 0.6], ["shine", 0.84]]:
		c.set_pdf_look(k[0], float(s.get("pdf_" + str(k[0]), k[1])))
	c.set_pdf_look("tint", str(s.get("pdf_tint", "gray")))
	for k: String in ["photos", "clean"]:
		c.set_pdf_look(k, bool(s.get("pdf_" + k, true)))
	c.set_pdf_look("old", bool(s.get("pdf_old", false)))
	c.selection_size_slider_mode = int(s.get("selection_size_slider_mode", int(InkCanvas.SliderPlacement.BOTH)))
	c.selection_opacity_slider_mode = int(s.get("selection_opacity_slider_mode", int(InkCanvas.SliderPlacement.BOTH)))
	c.rotate_zone_px = float(s.get("rotate_zone_px", 28.0))
	c.min_selection_box_px = maxf(0.0, float(s.get("min_selection_box_px", 60.0)))
	c.pdf_page_width = float(s.get("pdf_page_width", 850.0))
	c.pdf_page_gap = float(s.get("pdf_page_gap", 40.0))
	c.pdf_column_gap = float(s.get("pdf_column_gap", 28.0))
	c.hide_os_cursor = bool(s.get("hide_os_cursor", true))
	c.show_pen_tip = bool(s.get("show_pen_tip", true))
	c.cursor_style = clampi(int(s.get("cursor_style", 0)), 0, 2)
	c.zoom_step_factor = float(s.get("zoom_step_factor", 1.1))
	c.pan_inertia_enabled = bool(s.get("pan_inertia_enabled", true))
	c.pan_inertia_decay = float(s.get("pan_inertia_decay", 2.6))
	c.vertical_scroll_lock_enabled = bool(s.get("vertical_scroll_lock_enabled", true))
	c.vertical_scroll_lock_angle = float(s.get("vertical_scroll_lock_angle", 22.0))
	c.palm_rejection_ms = int(s.get("palm_rejection_ms", 400))
	c.touch_hold_menu_delay = float(s.get("touch_hold_menu_delay", 0.28))
	var def_finger := (OS.get_name() in ["Android", "iOS"] or (OS.get_name() == "Web" and DisplayServer.is_touchscreen_available()))
	c.finger_draw_mode = bool(s.get("finger_draw_mode", def_finger))
	c.tap2_action = str(s.get("gesture_tap2", "undo"))
	c.tap3_action = str(s.get("gesture_tap3", "redo"))
	c.tap4_action = str(s.get("gesture_tap4", ""))
	c.tap5_action = str(s.get("gesture_tap5", ""))
	c.can_turn = bool(s.get("canvas_turn", false))
	for k: String in c.fingers.KEYS:
		c.fingers.chosen[k] = str(s.get(k, c.fingers.KEYS[k]))
	c.double_action = str(s.get("gesture_double", ""))
	c.pen_taps.twice = str(s.get("gesture_pen_twice", ""))
	c.pen_taps.rest = str(s.get("gesture_pen_rest", ""))
	c.pen_taps.rest_s = clampf(float(s.get("gesture_pen_rest_s", 0.5)), 0.2, 2.0)
	c.hold_action = str(s.get("gesture_hold", "menu"))
	c.left_handed = str(s.get("writing_hand", "right")) == "left"
	c.set_supersample(int(s.get("supersample", 2)))
	c.set_canvas_render_scale(float(s.get("canvas_render_scale", 1.0)))
	c.set_msaa_level(int(s.get("msaa_level", int(Viewport.MSAA_4X))))
	var def_laa := 1 if (OS.get_name() in ["Android", "iOS"]) else 2
	c.set_live_stroke_aa(int(s.get("live_stroke_aa", def_laa)))
	c.set_pdf_quality(int(s.get("pdf_quality", 2)))
	c.set_fast_nav_low_res(bool(s.get("fast_nav_low_res", false)))
	c.move_mode = int(s.get("move_mode", 1 if bool(s.get("adaptive_nav_quality", true)) else 0))
	c.fine_pick = bool(s.get("fine_pick", true))
	c.wet_time = float(s.get("wet_time", 1))
	c.watch_dry = bool(s.get("watch_dry", true))
	c.fast_lift = int(s.get("fast_lift", 1))
	c.paint_detail = int(s.get("paint_detail", 1))
	c.apply_pdf_perf_settings(s)
	c.apply_popup_toolbar_config(_get_popup_toolbar_config())
	c.set_theme_selection_handles(bool(s.get("theme_selection_handles", true)))


func _set_pdf_quality_level(q_val: int) -> void:
	var is_mob := OS.get_name() in ["Android", "iOS"]
	workspace_settings["pdf_quality"] = q_val
	if q_val == 0:
		workspace_settings["pdf_scale_mult"] = 1.0
		workspace_settings["pdf_max_zoom_scale"] = 4.0
		workspace_settings["pdf_max_tex_side"] = 2048
		workspace_settings["pdf_preload_pages"] = 0
		workspace_settings["pdf_cache_mb"] = 64
		workspace_settings["pdf_worker_threads"] = 1
		workspace_settings["pdf_zoom_debounce_ms"] = 100
		workspace_settings["pdf_deep_tiles_enabled"] = true
	elif q_val == 1:
		workspace_settings["pdf_scale_mult"] = 1.0
		workspace_settings["pdf_max_zoom_scale"] = 6.0 if is_mob else 8.0
		workspace_settings["pdf_max_tex_side"] = 3072
		workspace_settings["pdf_preload_pages"] = 1
		workspace_settings["pdf_cache_mb"] = 160
		workspace_settings["pdf_worker_threads"] = 2
		workspace_settings["pdf_zoom_debounce_ms"] = 70
		workspace_settings["pdf_deep_tiles_enabled"] = true
	else:
		workspace_settings["pdf_scale_mult"] = 1.0
		workspace_settings["pdf_max_zoom_scale"] = 6.0 if is_mob else 12.0
		workspace_settings["pdf_max_tex_side"] = 3072 if is_mob else 4096
		workspace_settings["pdf_preload_pages"] = 2
		workspace_settings["pdf_cache_mb"] = 256
		workspace_settings["pdf_worker_threads"] = 3
		workspace_settings["pdf_zoom_debounce_ms"] = 60
		workspace_settings["pdf_deep_tiles_enabled"] = true
	for c in canvases:
		c.set_pdf_quality(q_val)
		c.apply_pdf_perf_settings(workspace_settings)


func _choose_theme(tid: String) -> void:
	_dock_for_theme(tid)
	_palette_for_theme(tid)
	var from_own := str(workspace_settings.get("own_theme", "")) != ""
	own_themes.leave()
	workspace_settings["ui_theme"] = tid
	workspace_settings["icon_set"] = str(_theme_base(tid).get("default_icon_set", "lucide"))
	workspace_settings["ui_font"] = str(_theme_base(tid).get("default_font", "default"))
	if from_own:
		show_look()
		return
	_apply_ui_theme_and_icons()
	_sync_toolbar()


## After a whole look was exchanged.
func show_look() -> void:
	restyle_look()
	_rebuild_theme_canvas_badge(_get_active_theme_def())
	_layout_theme_canvas_badge()
	_save_workspace()


func _set_ui_dark(on: bool) -> void:
	workspace_settings["ui_dark_mode"] = on
	if bool(workspace_settings.get("dark_paper_follows", false)):
		workspace_settings["dark_mode"] = on
		_apply_global_setting("dark_mode", on)
	_apply_ui_theme_and_icons()
	_sync_toolbar()


func _on_system_theme_changed() -> void:
	if bool(workspace_settings.get("ui_dark_auto", false)) and DisplayServer.is_dark_mode() != bool(workspace_settings.get("ui_dark_mode", true)):
		_set_ui_dark(DisplayServer.is_dark_mode())


func _ask_reset_settings() -> void:
	var before := workspace_settings.duplicate(true)
	_reset_settings_to_defaults()
	_assist.notify_user("Reset", "Undo", func():
		workspace_settings = before
		_after_settings_replaced()
	)


# ---------------------------------------------------------------- Settings profiles

const PROFILES_PATH := "user://settings_profiles.json"
## Things that belong to this device or are no settings at all.
const NOT_IN_PROFILE := ["window_size", "webdav", "sync", "last_sym", "graph", "ui_scale"]
var _profile_dialog: FileDialog


func load_profiles() -> Dictionary:
	if not FileAccess.file_exists(PROFILES_PATH):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROFILES_PATH))
	return d if d is Dictionary else {}


func _write_profiles(d: Dictionary) -> void:
	NotesManager.atomic_write_text(PROFILES_PATH, JSON.stringify(d))


func settings_for_profile() -> Dictionary:
	var out := workspace_settings.duplicate(true)
	for k: String in out.keys():
		for no: String in NOT_IN_PROFILE:
			if k == no or no in ["webdav", "sync"] and k.contains(no):
				out.erase(k)
	return out


func save_profile(pname: String) -> void:
	var all := load_profiles()
	all[pname] = settings_for_profile()
	_write_profiles(all)
	_settings_pages.sync()


func delete_profile(pname: String) -> void:
	var before := load_profiles()
	var all := before.duplicate()
	all.erase(pname)
	_write_profiles(all)
	_settings_pages.sync()
	_assist.notify_user("Deleted", "Undo", func():
		_write_profiles(before)
		_settings_pages.sync()
	)


func use_profile(st: Dictionary) -> void:
	var before := workspace_settings.duplicate(true)
	var def := _get_default_settings()
	for k: String in st:
		# Only what this version knows, and only of the right kind.
		if def.has(k) and typeof(def[k]) != typeof(st[k]) and not (typeof(def[k]) in [TYPE_INT, TYPE_FLOAT] and typeof(st[k]) in [TYPE_INT, TYPE_FLOAT]):
			continue
		if def.has(k) or workspace_settings.has(k):
			workspace_settings[k] = type_convert(st[k], typeof(def[k])) if def.has(k) else st[k]
	_after_settings_replaced()
	_save_workspace()
	_assist.notify_user("Profile Loaded", "Undo", func():
		workspace_settings = before
		_after_settings_replaced()
		_save_workspace()
	)


func export_profile(pname: String) -> void:
	var all := load_profiles()
	if not all.has(pname):
		return
	var tmp := OS.get_user_data_dir().path_join("profile_export.json")
	NotesManager.atomic_write_text(tmp, JSON.stringify({"inknotes_profile": 1, "name": pname, "settings": all[pname]}, "\t"))
	await _deliver_file(tmp, pname.validate_filename() + ".json", "Exported")


func import_profile() -> void:
	if OS.get_name() == "iOS":
		IOSBridge.open_file_picker(["public.data"], "import_profile")
		return
	if _profile_dialog == null:
		_profile_dialog = FileDialog.new()
		_profile_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_profile_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_profile_dialog.use_native_dialog = OS.get_name() == "Android"
		_profile_dialog.filters = PackedStringArray(["*.json ; Theme or Settings Profile"])
		_profile_dialog.file_selected.connect(read_profile_file)
		add_child(_profile_dialog)
	FileBox.open(_profile_dialog, _get_active_theme_def())


func read_profile_file(path: String) -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if d is Dictionary and d.has("inknotes_theme") and d.get("look") is Dictionary:
		own_themes.take_file(d)
		return
	if not (d is Dictionary and d.has("inknotes_profile") and d.get("settings") is Dictionary):
		_assist.notify_user("This is neither a theme nor a settings profile")
		return
	var all := load_profiles()
	var pname := str(d.get("name", "Profile")).left(40)
	var n := 2
	var free := pname
	while all.has(free):
		free = "%s %d" % [pname, n]
		n += 1
	all[free] = d["settings"]
	_write_profiles(all)
	_settings_pages.sync()
	_assist.notify_user("Imported")


func _cache_dirs() -> Array:
	return [notes_manager._previews_dir(), notes_manager._note_cache_dir(), "user://.pdf_thumbs"].map(func(d: String) -> String: return ProjectSettings.globalize_path(d))


func _clear_caches() -> void:
	for d: String in _cache_dirs():
		for f in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d.path_join(f))
	notes_manager._preview_cache.clear()


func _apply_performance_preset(preset_idx: int) -> void:
	var is_mob := OS.get_name() in ["Android", "iOS"]
	if preset_idx == 0:
		# High (Full quality)
		workspace_settings["canvas_render_scale"] = 1.0
		workspace_settings["supersample"] = 2
		workspace_settings["msaa_level"] = int(Viewport.MSAA_4X)
		workspace_settings["live_stroke_aa"] = 2
		workspace_settings["paint_detail"] = 1
		workspace_settings["move_mode"] = 1
		workspace_settings["fast_lift"] = 1
		workspace_settings["fine_pick"] = true
		workspace_settings["watch_dry"] = true
		workspace_settings["stroke_detail"] = 2
		workspace_settings["pdf_quality"] = 2
		workspace_settings["pdf_scale_mult"] = 1.0
		workspace_settings["pdf_max_zoom_scale"] = 6.0 if is_mob else 12.0
		workspace_settings["pdf_max_tex_side"] = 3072 if is_mob else 4096
		workspace_settings["pdf_deep_tiles_enabled"] = true
		workspace_settings["pdf_preload_pages"] = 2
		workspace_settings["pdf_cache_mb"] = 256
		workspace_settings["pdf_worker_threads"] = 3
		workspace_settings["pdf_zoom_debounce_ms"] = 60
		workspace_settings["fast_nav_low_res"] = false
		workspace_settings["max_fps_cap"] = 0
		workspace_settings["vsync_enabled"] = true
		workspace_settings["battery_saver_idle"] = true
		workspace_settings["idle_fps_limit"] = 30
		workspace_settings["raw_stylus_input"] = true
		workspace_settings["unload_inactive_tab_pdfs"] = true
		workspace_settings["pan_inertia_enabled"] = true
		workspace_settings["smooth_ui_corners"] = true
	elif preset_idx == 1:
		# Balanced
		workspace_settings["canvas_render_scale"] = 1.0
		workspace_settings["supersample"] = 1
		workspace_settings["msaa_level"] = int(Viewport.MSAA_2X)
		workspace_settings["live_stroke_aa"] = 1 if is_mob else 2
		workspace_settings["paint_detail"] = 1
		workspace_settings["move_mode"] = 1
		workspace_settings["fast_lift"] = 1
		workspace_settings["fine_pick"] = true
		workspace_settings["watch_dry"] = true
		workspace_settings["stroke_detail"] = 1
		workspace_settings["pdf_quality"] = 1
		workspace_settings["pdf_scale_mult"] = 1.0
		workspace_settings["pdf_max_zoom_scale"] = 8.0
		workspace_settings["pdf_max_tex_side"] = 3072
		workspace_settings["pdf_deep_tiles_enabled"] = true
		workspace_settings["pdf_preload_pages"] = 1
		workspace_settings["pdf_cache_mb"] = 160
		workspace_settings["pdf_worker_threads"] = 2
		workspace_settings["pdf_zoom_debounce_ms"] = 70
		workspace_settings["fast_nav_low_res"] = false
		workspace_settings["max_fps_cap"] = 60
		workspace_settings["vsync_enabled"] = true
		workspace_settings["battery_saver_idle"] = true
		workspace_settings["idle_fps_limit"] = 20
		workspace_settings["raw_stylus_input"] = true
		workspace_settings["unload_inactive_tab_pdfs"] = true
		workspace_settings["pan_inertia_enabled"] = true
		workspace_settings["smooth_ui_corners"] = true
	elif preset_idx == 2:
		# Battery Saver
		workspace_settings["canvas_render_scale"] = 0.85
		workspace_settings["supersample"] = 1
		workspace_settings["msaa_level"] = int(Viewport.MSAA_2X)
		workspace_settings["live_stroke_aa"] = 1
		workspace_settings["paint_detail"] = 1
		workspace_settings["move_mode"] = 1
		workspace_settings["fast_lift"] = 1
		workspace_settings["fine_pick"] = true
		workspace_settings["watch_dry"] = true
		workspace_settings["stroke_detail"] = 1
		workspace_settings["pdf_quality"] = 1
		workspace_settings["pdf_scale_mult"] = 1.0
		workspace_settings["pdf_max_zoom_scale"] = 5.0
		workspace_settings["pdf_max_tex_side"] = 2048
		workspace_settings["pdf_deep_tiles_enabled"] = true
		workspace_settings["pdf_preload_pages"] = 1
		workspace_settings["pdf_cache_mb"] = 128
		workspace_settings["pdf_worker_threads"] = 1
		workspace_settings["pdf_zoom_debounce_ms"] = 90
		workspace_settings["fast_nav_low_res"] = true
		workspace_settings["max_fps_cap"] = 60
		workspace_settings["vsync_enabled"] = true
		workspace_settings["battery_saver_idle"] = true
		workspace_settings["idle_fps_limit"] = 15
		workspace_settings["raw_stylus_input"] = true
		workspace_settings["unload_inactive_tab_pdfs"] = true
		workspace_settings["pan_inertia_enabled"] = true
		workspace_settings["smooth_ui_corners"] = false
	elif preset_idx == 3:
		# Low-End Device (Smooth strokes, minimal PDF/VRAM/battery overhead)
		workspace_settings["canvas_render_scale"] = 1.0
		workspace_settings["supersample"] = 1
		workspace_settings["msaa_level"] = int(Viewport.MSAA_2X)
		workspace_settings["live_stroke_aa"] = 1
		workspace_settings["paint_detail"] = 0
		workspace_settings["move_mode"] = 1
		workspace_settings["fast_lift"] = 1
		workspace_settings["fine_pick"] = false
		workspace_settings["watch_dry"] = false
		workspace_settings["stroke_detail"] = 0
		workspace_settings["pdf_quality"] = 0
		workspace_settings["pdf_scale_mult"] = 1.0
		workspace_settings["pdf_max_zoom_scale"] = 4.0
		workspace_settings["pdf_max_tex_side"] = 2048
		workspace_settings["pdf_deep_tiles_enabled"] = true
		workspace_settings["pdf_preload_pages"] = 0
		workspace_settings["pdf_cache_mb"] = 64
		workspace_settings["pdf_worker_threads"] = 1
		workspace_settings["pdf_zoom_debounce_ms"] = 100
		workspace_settings["fast_nav_low_res"] = true
		workspace_settings["max_fps_cap"] = 60
		workspace_settings["vsync_enabled"] = true
		workspace_settings["battery_saver_idle"] = true
		workspace_settings["idle_fps_limit"] = 15
		workspace_settings["raw_stylus_input"] = true
		workspace_settings["unload_inactive_tab_pdfs"] = true
		workspace_settings["pan_inertia_enabled"] = true
		workspace_settings["smooth_ui_corners"] = false
		workspace_settings["low_end_shaders"] = false
		workspace_settings["low_ram_mode"] = true
	else:
		# Ultra-Low (Old Phones: ancient Android, 2 GB RAM, GLES3/weak GPU)
		workspace_settings["canvas_render_scale"] = 0.75
		workspace_settings["supersample"] = 1
		workspace_settings["msaa_level"] = int(Viewport.MSAA_DISABLED)
		workspace_settings["live_stroke_aa"] = 0
		workspace_settings["paint_detail"] = 0
		workspace_settings["move_mode"] = 2
		workspace_settings["fast_lift"] = 2
		workspace_settings["fine_pick"] = false
		workspace_settings["watch_dry"] = false
		workspace_settings["stroke_detail"] = 0
		workspace_settings["pdf_quality"] = 0
		workspace_settings["pdf_scale_mult"] = 1.0
		workspace_settings["pdf_max_zoom_scale"] = 3.0
		workspace_settings["pdf_max_tex_side"] = 1536
		workspace_settings["pdf_deep_tiles_enabled"] = true
		workspace_settings["pdf_preload_pages"] = 0
		workspace_settings["pdf_cache_mb"] = 48
		workspace_settings["pdf_worker_threads"] = 1
		workspace_settings["pdf_zoom_debounce_ms"] = 130
		workspace_settings["fast_nav_low_res"] = true
		workspace_settings["max_fps_cap"] = 60
		workspace_settings["vsync_enabled"] = true
		workspace_settings["battery_saver_idle"] = true
		workspace_settings["idle_fps_limit"] = 12
		workspace_settings["raw_stylus_input"] = true
		workspace_settings["unload_inactive_tab_pdfs"] = true
		workspace_settings["pan_inertia_enabled"] = true
		workspace_settings["smooth_ui_corners"] = false
		workspace_settings["low_end_shaders"] = true
		workspace_settings["low_ram_mode"] = true
	if preset_idx <= 2:
		workspace_settings["low_end_shaders"] = false
		workspace_settings["low_ram_mode"] = false
	_apply_runtime_performance_settings(true, false)
	_sync_toolbar()


func _detect_performance_preset() -> int:
	var rs := float(workspace_settings.get("canvas_render_scale", 1.0))
	var ss := int(workspace_settings.get("supersample", 2))
	var ms := int(workspace_settings.get("msaa_level", int(Viewport.MSAA_4X)))
	var sd := int(workspace_settings.get("stroke_detail", 2))
	var pq := int(workspace_settings.get("pdf_quality", 2))
	var fn := bool(workspace_settings.get("fast_nav_low_res", false))
	var fps := int(workspace_settings.get("max_fps_cap", 0))
	var pi := bool(workspace_settings.get("pan_inertia_enabled", true))
	var su := bool(workspace_settings.get("smooth_ui_corners", true))
	var pp := int(workspace_settings.get("pdf_preload_pages", 2))
	var les := bool(workspace_settings.get("low_end_shaders", false))
	if is_equal_approx(rs, 1.0) and ss == 2 and ms == int(Viewport.MSAA_4X) and sd == 2 and pq == 2 and not fn and fps == 0 and pi and su and pp == 2 and not les:
		return 0
	if is_equal_approx(rs, 1.0) and ss == 1 and ms == int(Viewport.MSAA_2X) and sd == 1 and pq == 1 and not fn and fps == 60 and pi and su and pp == 1 and not les:
		return 1
	if is_equal_approx(rs, 0.85) and ss == 1 and ms == int(Viewport.MSAA_2X) and sd == 1 and pq == 1 and fn and fps == 60 and pi and not su and not les:
		return 2
	if is_equal_approx(rs, 1.0) and ss == 1 and ms == int(Viewport.MSAA_2X) and sd == 0 and pq == 0 and fn and fps == 60 and pi and not su and pp == 0 and not les:
		return 3
	if is_equal_approx(rs, 0.75) and ss == 1 and ms == int(Viewport.MSAA_DISABLED) and sd == 0 and pq == 0 and fn and les:
		return 4
	return 5


func _load_ui_font(font_id: String) -> Font:
	font_id = GONE_FONTS.get(font_id, font_id)
	if not UI_FONT_PATHS.has(font_id):
		font_id = "default"
	if _font_cache.has(font_id):
		return _font_cache[font_id]
	if font_id == "default":
		_font_cache[font_id] = UiIcons.with_symbol_fallback(ThemeDB.fallback_font)
		return _font_cache[font_id]
	var fpath := str(UI_FONT_PATHS[font_id])
	var res: Resource = load(fpath) if ResourceLoader.exists(fpath) else null
	if res == null and FileAccess.file_exists(fpath):
		# Not imported yet, for example right after the file was added.
		var raw := FontFile.new()
		if raw.load_dynamic_font(fpath) == OK:
			res = raw
	if res != null:
		if res is FontFile:
			var ff := res as FontFile
			ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			ff.hinting = TextServer.HINTING_LIGHT
			ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
			ff.generate_mipmaps = false
			if UiIcons.PIXEL_FONTS.has(font_id):
				ff.antialiasing = TextServer.FONT_ANTIALIASING_NONE
				ff.hinting = TextServer.HINTING_NONE
				ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			var fv := UiIcons.with_symbol_fallback(ff)
			if font_id in ["grotesk", "rounded", "serif"]:
				fv.variation_opentype = {2003265652: 500}
			_font_cache[font_id] = fv
			return fv
		elif res is Font:
			_font_cache[font_id] = UiIcons.with_symbol_fallback(res)
			return _font_cache[font_id]
	return null


func _apply_ui_font_only() -> void:
	_apply_ui_theme_and_icons()


func _apply_icon_set_only() -> void:
	var icon_set := str(workspace_settings.get("icon_set", "lucide"))
	UiIcons.set_icon_set(icon_set)
	var active_c := get_active_canvas()
	if active_c != null:
		UiIcons.set_tool_colors(active_c._safe_color(active_c.color_index), active_c._safe_color(active_c.highlighter_color_index))
	UiIcons.refresh_tree_icons(self)
	if notes_manager != null:
		notes_manager.refresh_context_menu_icons()


func _apply_smooth_corners_only() -> void:
	if theme == null:
		return
	var pal := _get_active_theme_def()
	var btn_rad := int(pal.get("btn_radius", 6))
	var smooth_ui := bool(workspace_settings.get("smooth_ui_corners", true))
	var detail := (10 if smooth_ui else 5) if btn_rad > 0 else 1
	UiIcons.update_theme_corner_detail(theme, detail, (0.95 if smooth_ui and btn_rad > 0 else 0.0))


func _apply_theme_decorations_only() -> void:
	var pal := _get_active_theme_def()
	var show_decor := bool(workspace_settings.get("theme_decorations", true))
	var whimsy := str(pal.get("whimsy", "")) if show_decor else ""
	_update_settings_decorations(whimsy)
	_rebuild_theme_canvas_badge(pal)
	if notes_manager != null:
		notes_manager.apply_decorations_only(pal, show_decor)


func _update_settings_decorations(whimsy: String) -> void:
	if _settings_accent_bar != null:
		if whimsy == "retro_8bitdo":
			_settings_accent_bar.custom_minimum_size = Vector2(0, 5)
			_settings_accent_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_settings_accent_bar.stretch_mode = TextureRect.STRETCH_SCALE
			_settings_accent_bar.texture = UiIcons.make_pixel_charm_icon("nes_stripe", 120.0)
			_settings_accent_bar.visible = true
		elif whimsy == "pixel_forest":
			_settings_accent_bar.custom_minimum_size = Vector2(0, 22)
			_settings_accent_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_settings_accent_bar.stretch_mode = TextureRect.STRETCH_TILE
			_settings_accent_bar.texture = UiIcons.make_pixel_charm_icon("forest_panorama", 240.0)
			_settings_accent_bar.visible = true
		elif whimsy == "cyberpunk":
			_settings_accent_bar.custom_minimum_size = Vector2(0, 4)
			_settings_accent_bar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			_settings_accent_bar.stretch_mode = TextureRect.STRETCH_SCALE
			_settings_accent_bar.texture = UiIcons.make_pixel_charm_icon("neon_bar", 120.0)
			_settings_accent_bar.visible = true
		elif whimsy == "nord":
			_settings_accent_bar.custom_minimum_size = Vector2(0, 4)
			_settings_accent_bar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			_settings_accent_bar.stretch_mode = TextureRect.STRETCH_SCALE
			_settings_accent_bar.texture = UiIcons.make_pixel_charm_icon("aurora_bar", 120.0)
			_settings_accent_bar.visible = true
		else:
			_settings_accent_bar.visible = false
	if _settings_charm_box != null:
		for ch in _settings_charm_box.get_children():
			_settings_charm_box.remove_child(ch)
			ch.queue_free()
		if whimsy == "pixel_forest":
			for k in ["acorn", "mushroom", "duckling"]:
				var tr := TextureRect.new()
				tr.texture = UiIcons.make_pixel_charm_icon(k, 16.0)
				tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				tr.custom_minimum_size = Vector2(16, 16)
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				_settings_charm_box.add_child(tr)
			_settings_charm_box.visible = true
		elif whimsy == "retro_8bitdo":
			var tr := TextureRect.new()
			tr.texture = UiIcons.make_pixel_charm_icon("nes_controller", 36.0)
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.custom_minimum_size = Vector2(36, 18)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_settings_charm_box.add_child(tr)
			_settings_charm_box.visible = true
		elif whimsy == "matcha":
			var tr := TextureRect.new()
			tr.texture = UiIcons.make_pixel_charm_icon("matcha_cup", 18.0)
			tr.custom_minimum_size = Vector2(18, 18)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_settings_charm_box.add_child(tr)
			_settings_charm_box.visible = true
		elif whimsy == "brutalist":
			var tr := TextureRect.new()
			tr.texture = UiIcons.make_pixel_charm_icon("bauhaus_stamp", 24.0)
			tr.custom_minimum_size = Vector2(24, 14)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_settings_charm_box.add_child(tr)
			_settings_charm_box.visible = true
		elif whimsy == "nord":
			var tr := TextureRect.new()
			tr.texture = UiIcons.make_pixel_charm_icon("snowflake", 16.0)
			tr.custom_minimum_size = Vector2(16, 16)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_settings_charm_box.add_child(tr)
			_settings_charm_box.visible = true
		elif whimsy == "terminal":
			var tl := Label.new()
			tl.text = "> _"
			tl.add_theme_font_size_override("font_size", 12)
			_settings_charm_box.add_child(tl)
			_settings_charm_box.visible = true
		elif whimsy == "midnight":
			var tr := TextureRect.new()
			tr.texture = UiIcons.make_pixel_charm_icon("moon_stars", 20.0)
			tr.custom_minimum_size = Vector2(20, 16)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_settings_charm_box.add_child(tr)
			_settings_charm_box.visible = true
		elif whimsy == "light":
			var tr := TextureRect.new()
			tr.texture = UiIcons.make_pixel_charm_icon("sun_cloud", 22.0)
			tr.custom_minimum_size = Vector2(22, 16)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_settings_charm_box.add_child(tr)
			_settings_charm_box.visible = true
		else:
			_settings_charm_box.visible = false


var _theme_boxes_initialized := false
var _th_sl_track: StyleBoxFlat
var _th_sl_fill: StyleBoxFlat
var _th_le_n: StyleBoxFlat
var _th_le_f: StyleBoxFlat
var _th_sc_bg: StyleBoxFlat
var _th_sc_grab: StyleBoxFlat
var _th_sc_grab_h: StyleBoxFlat
var _th_sc_grab_p: StyleBoxFlat
var _th_split_bg: StyleBoxFlat
var _th_pe_n: StyleBoxFlat
var _th_pe_f: StyleBoxFlat
var _th_last_txt_col := Color(-1, -1, -1, -1)
var _th_last_accent_col := Color(-1, -1, -1, -1)
var _th_last_subtext_col := Color(-1, -1, -1, -1)
var _th_last_detail := -1
var _th_last_aa := -1.0
var _th_last_font_id := "__unset__"
var _th_last_grab_key := ""
var _th_last_tgl_key := ""
var _th_last_split_key := ""
var _ui_icon_epoch := 0


func _restyle_hud_box(sb: StyleBoxFlat, bg: Color, border: Color, bw: int, rad: int, sh_sz: int, sh_off: Vector2, sh_col: Color) -> void:
	if sb == null:
		return
	var corners := "bar_corners" if sb == _toolbox_style_floating or sb == _top_menu_style_floating else "hud_corners"
	if bw == 1:
		if _hairlines():
			# Mixed with the panel, so the page behind it can't shine through as a pale seam.
			border = Color(bg.lerp(Color(border, 1.0), border.a), bg.a)
		else:
			bw = 0
	if sb.bg_color == bg and sb.border_color == border and sb.border_width_left == bw and sb.corner_radius_top_right == (_get_active_theme_def()[corners][1] if _get_active_theme_def().has(corners) and rad > 0 else rad) and sb.shadow_size == sh_sz and sb.shadow_offset == sh_off and sb.shadow_color == sh_col:
		return
	# One `changed` per panel instead of one per property.
	sb.set_block_signals(true)
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	UiThemes.set_corners(sb, _get_active_theme_def(), corners, rad)
	sb.shadow_size = sh_sz
	sb.shadow_offset = sh_off
	sb.shadow_color = sh_col
	sb.set_block_signals(false)
	sb.emit_changed()


# Toolbars and windows get the theme's surface pattern between background and contents.
func _give_surface(p: Control, is_bar := false) -> void:
	if p == null or p.has_meta("_surface"):
		return
	p.set_meta("_surface", true)
	p.draw.connect(func():
		# Docked in the tab bar, the two top menus have no background of their own.
		if not (_top_menus_docked and (p == top_left_menu or p == top_right_menu)) and not (p == floating_toolbox and _bar_shape() != ""):
			UiThemes.paint_surface(p, _get_active_theme_def(), is_bar)
	)
	p.queue_redraw()


var _win_drag := Vector2.INF


# A window can be moved by its top edge and title. It stays there until it is closed; the
# settings window comes back to the same place.
func _make_draggable(p: PanelContainer) -> void:
	if p.has_meta("_draggable"):
		return
	p.set_meta("_draggable", true)
	p.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			_win_drag = p.get_global_mouse_position() - p.global_position if ev.pressed and ev.position.y < 58.0 else Vector2.INF
		elif ev is InputEventMouseMotion and _win_drag != Vector2.INF:
			var to := p.get_global_mouse_position() - _win_drag - canvas_area.global_position
			if not p.has_meta("_moved_to") and to.distance_to(p.position) < 6.0:
				return
			p.set_meta("_moved_to", to)
			_place_moved(p)
	)
	p.visibility_changed.connect(func():
		if not p.visible and p != settings_popup and p.has_meta("_moved_to"):
			p.remove_meta("_moved_to")
	)


# Keep the settings window strictly on screen; other draggable windows keep their title in reach.
func _place_moved(p: Control) -> void:
	var to: Vector2 = p.get_meta("_moved_to")
	if p == settings_popup:
		var pad := Vector2(8.0, 8.0)
		var max_p := (canvas_area.size - p.size - pad).max(pad)
		p.position = to.clamp(pad, max_p)
		return
	p.position = to.clamp(Vector2(90.0 - p.size.x, 4.0), Vector2(canvas_area.size.x - 90.0, canvas_area.size.y - 48.0))


func _style_lazy_popup(popup_node: PanelContainer) -> void:
	if popup_node == null:
		return
	_give_surface(popup_node)
	if popup_node in [settings_popup, layouts_popup, color_palette_popup, toolbar_settings_popup, tabbar_settings_popup, export_pdf_popup]:
		_make_draggable(popup_node)
	var pal := _get_active_theme_def()
	var is_light := bool(pal.get("is_light", false))
	var hud_rad := int(pal.get("hud_radius", 10))
	var btn_rad := int(pal.get("btn_radius", 6))
	var bw := int(pal.get("border_w", 1))
	var sh_sz := int(pal.get("shadow_size", 0))
	var sh_off: Vector2 = pal.get("shadow_offset", Vector2.ZERO)
	var sh_col: Color = pal.get("shadow_color", Color(0, 0, 0, 0))
	var hud_bg: Color = pal["hud_bg"]
	var border_col: Color = pal["border"]
	for sb in _hud_styles:
		_restyle_hud_box(sb, pal.get("bar_bg", hud_bg) if sb == _toolbox_style_floating or sb == _top_menu_style_floating else pal.get("win_bg", hud_bg), border_col, bw, int(pal.get("bar_radius", hud_rad)) if sb == _toolbox_style_floating or sb == _top_menu_style_floating else hud_rad, sh_sz, sh_off, sh_col)
	_style_settings_list()
	var show_decor := bool(workspace_settings.get("theme_decorations", true))
	var whimsy := str(pal.get("whimsy", "")) if show_decor else ""
	if popup_node == settings_popup:
		_update_settings_decorations(whimsy)
	elif popup_node == color_popup:
		_apply_color_popup_quick_styles()
	UiIcons.refresh_tree_icons(popup_node)
	popup_node.set_meta("_icon_epoch", _ui_icon_epoch)


var _last_icon_scale := 1.0
var _th_seps := {}                       # the dividing lines before they were changed


## After a change under Interface: the theme, and all that is only set up now and then.
func restyle_look() -> void:
	_apply_ui_theme_and_icons()
	_fit_all(self)
	_update_top_menus_docking()
	_sync_toolbar()
	restyle_sliders()
	if _settings_pages != null:
		_settings_pages.sync()
	_style_settings_list()
	for prev in size_preset_previews:
		if prev != null:
			prev.queue_redraw()


func _apply_ui_theme_and_icons() -> void:
	if _is_initializing:
		return
	_sync_ios_status_bar.call_deferred()
	# Tabs may be higher in another theme. Open windows stay open then.
	_ui_scale_apply_msec = Time.get_ticks_msec()
	var pal := _get_active_theme_def()
	var is_light := bool(pal.get("is_light", false))
	var icon_hex := str(pal.get("icon_hex", ""))
	var icon_set := str(workspace_settings.get("icon_set", "lucide"))
	var icons_changed := (UiIcons.light_ui_mode != is_light) or (UiIcons.custom_mono_hex != icon_hex) or (UiIcons.current_icon_set != icon_set)
	UiIcons.round_all = Tuning.ui_round * Tuning.ui_round_win
	UiIcons.icon_scale = Tuning.ui_icon
	if UiIcons.icon_line != Tuning.ui_icon_line or _last_icon_scale != Tuning.ui_icon:
		UiIcons.icon_line = Tuning.ui_icon_line
		_last_icon_scale = Tuning.ui_icon
		icons_changed = true
	FineToggle.pal = pal
	FineToggle.restyle_all()
	FineSlider.pal = pal
	FineSlider.NumPad.pal = pal
	FineSlider.NumPad.host = self
	if is_inside_tree():
		get_tree().call_group.call_deferred("fine_sliders", "queue_redraw")
	UiIcons.set_light_ui_mode(is_light, icon_hex)
	UiIcons.accent_hex = "#" + Color(pal["accent"], 1.0).to_html(false)
	UiIcons.set_icon_set(icon_set)
	var active_c := get_active_canvas()
	if active_c != null:
		if UiIcons.set_tool_colors(active_c._safe_color(active_c.color_index), active_c._safe_color(active_c.highlighter_color_index)):
			icons_changed = true

	var smooth_ui := bool(workspace_settings.get("smooth_ui_corners", true))
	var hud_rad := int(pal.get("hud_radius", 10))
	var btn_rad := int(pal.get("btn_radius", 6))
	var bw := int(pal.get("border_w", 1))
	var sh_sz := int(pal.get("shadow_size", 0))
	var sh_off: Vector2 = pal.get("shadow_offset", Vector2.ZERO)
	var sh_col: Color = pal.get("shadow_color", Color(0, 0, 0, 0))
	var detail := (10 if smooth_ui else 5) if btn_rad > 0 else 1
	var aa_sz := 0.95 if (smooth_ui and btn_rad > 0) else 0.0
	var font_id := str(workspace_settings.get("ui_font", "default"))
	if theme == null:
		UiIcons.apply_smooth_theme(self, detail, aa_sz)
		_theme_boxes_initialized = false
		_th_last_detail = detail
		_th_last_aa = aa_sz

	if theme != null:
		# Batch theme resource mutations: each setter otherwise emits `changed`,
		# invalidating every Control's theme cache dozens of times per switch.
		theme.set_block_signals(true)
		if _th_last_detail != detail or not is_equal_approx(_th_last_aa, aa_sz):
			UiIcons.update_theme_corner_detail(theme, detail, aa_sz)
			_th_last_detail = detail
			_th_last_aa = aa_sz
		UiIcons.pixel_font = UiIcons.PIXEL_FONTS.get(font_id, [])
		var font_key := "%s|%.2f|%.2f|%.2f|%.2f" % [font_id, Tuning.ui_bold, Tuning.ui_track, Tuning.ui_text, UiIcons.PixelIcon._density() if not UiIcons.pixel_font.is_empty() else 1.0]
		if _th_last_font_id != font_key:
			_th_last_font_id = font_key
			_fit_all.call_deferred(self)
			var font := _load_ui_font(font_id)
			if Tuning.ui_bold != 0.0 or Tuning.ui_track != 0.0:
				var fv: FontVariation = (font as FontVariation).duplicate() if font is FontVariation else UiIcons.with_symbol_fallback(font)
				fv.variation_embolden = Tuning.ui_bold
				fv.spacing_glyph = roundi(Tuning.ui_track)
				font = fv
			theme.default_font = font
			theme.default_font_size = UiIcons.whole_text(roundi(16.0 * Tuning.ui_text))
		var txt_col: Color = pal["text"]
		var btn_bg: Color = pal["btn_bg"]
		var btn_hover: Color = pal["btn_hover"]
		var border_col_t: Color = pal["border"]
		var accent_col: Color = pal["accent"]
		var subtext_col: Color = pal.get("subtext", border_col_t)
		if _th_last_txt_col != txt_col:
			_th_last_txt_col = txt_col
			for tn in ["Label", "Button", "CheckButton", "CheckBox", "OptionButton", "MenuButton", "LineEdit", "PopupMenu"]:
				theme.set_color("font_color", tn, txt_col)
				theme.set_color("font_hover_color", tn, txt_col)
				theme.set_color("font_pressed_color", tn, txt_col)
				theme.set_color("font_focus_color", tn, txt_col)
				theme.set_color("font_hover_pressed_color", tn, txt_col)
				theme.set_color("font_disabled_color", tn, Color(txt_col, 0.4))
			theme.set_color("font_placeholder_color", "LineEdit", Color(txt_col, 0.5))
			theme.set_color("caret_color", "LineEdit", txt_col)
		var btn_bw := bw if (bw > 1 or is_light or hud_rad == 0) else 0
		var btn_press := btn_hover.darkened(0.06) if is_light else btn_hover.lightened(0.08)
		for tn in ["Button", "CheckButton", "OptionButton", "MenuButton"]:
			for state_name in ["normal", "hover", "pressed", "focus", "disabled"]:
				var sb := theme.get_stylebox(state_name, tn)
				if sb is StyleBoxFlat:
					var sf := sb as StyleBoxFlat
					sf.border_color = accent_col if (state_name == "hover" or state_name == "pressed") else border_col_t
					if state_name == "normal":
						sf.bg_color = btn_bg
					elif state_name == "disabled":
						sf.bg_color = Color(btn_bg, btn_bg.a * 0.5)
					elif state_name == "hover":
						sf.bg_color = btn_hover
					elif state_name == "pressed":
						sf.bg_color = btn_press
					UiThemes.shape_button(sf, state_name, pal, btn_bw, btn_rad)
					if not sf.has_meta("pad"):
						sf.set_meta("pad", [sf.content_margin_left, sf.content_margin_top, sf.content_margin_right, sf.content_margin_bottom])
					var pads: Array = sf.get_meta("pad")
					sf.content_margin_left = pads[0] * Tuning.ui_pad if pads[0] > 0.0 else pads[0]
					sf.content_margin_top = pads[1] * Tuning.ui_pad if pads[1] > 0.0 else pads[1]
					sf.content_margin_right = pads[2] * Tuning.ui_pad if pads[2] > 0.0 else pads[2]
					sf.content_margin_bottom = pads[3] * Tuning.ui_pad if pads[3] > 0.0 else pads[3]
		var sb_pop := theme.get_stylebox("panel", "PopupMenu")
		if sb_pop is StyleBoxFlat:
			var sp := sb_pop as StyleBoxFlat
			sp.bg_color = pal["menu_bg"]
			sp.border_color = border_col_t
			sp.set_border_width_all(bw)
			sp.set_corner_radius_all(hud_rad)
			sp.shadow_size = sh_sz
			sp.shadow_offset = sh_off
			sp.shadow_color = sh_col
		var sb_pop_h := theme.get_stylebox("hover", "PopupMenu")
		if sb_pop_h is StyleBoxFlat:
			var sph := sb_pop_h as StyleBoxFlat
			sph.bg_color = btn_hover
			sph.set_corner_radius_all(btn_rad)
		# The engine's own menus are only left in a few places. A tick instead of dots.
		var none := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
		for ik: String in ["radio_checked", "checked", "radio_checked_disabled", "checked_disabled"]:
			theme.set_icon(ik, "PopupMenu", UiIcons.get_icon("check", 14.0))
		for ik: String in ["radio_unchecked", "unchecked", "radio_unchecked_disabled", "unchecked_disabled"]:
			theme.set_icon(ik, "PopupMenu", none)
		theme.set_color("font_separator_color", "PopupMenu", Color(txt_col, 0.6))
		theme.set_font_size("font_separator_size", "PopupMenu", 12)
		theme.set_font_size("font_size", "PopupMenu", UiIcons.whole_text(roundi(UiIcons.body_text() * Tuning.ui_text)))

		var sharp_widgets := (btn_rad <= 2)
		var w_aa := 1.0 if not sharp_widgets else 0.0
		var sb_rad := 0 if btn_rad == 0 else (2 if btn_rad <= 2 else ceili(maxf(5.0, Tuning.sb_width * 0.5)))
		var sc_aa := 0.8 if sb_rad > 0 else 0.0

		if not _theme_boxes_initialized:
			_theme_boxes_initialized = true
			_th_sl_track = StyleBoxFlat.new()
			_th_sl_track.content_margin_top = 3
			_th_sl_track.content_margin_bottom = 3
			_th_sl_fill = StyleBoxFlat.new()
			_th_sl_fill.content_margin_top = 3
			_th_sl_fill.content_margin_bottom = 3
			theme.set_stylebox("slider", "HSlider", _th_sl_track)
			theme.set_stylebox("grabber_area", "HSlider", _th_sl_fill)
			theme.set_stylebox("grabber_area_highlight", "HSlider", _th_sl_fill)

			_th_le_n = StyleBoxFlat.new()
			_th_le_n.content_margin_left = 8
			_th_le_n.content_margin_right = 8
			_th_le_n.content_margin_top = 4
			_th_le_n.content_margin_bottom = 4
			_th_le_f = StyleBoxFlat.new()
			_th_le_f.content_margin_left = 8
			_th_le_f.content_margin_right = 8
			_th_le_f.content_margin_top = 4
			_th_le_f.content_margin_bottom = 4
			theme.set_stylebox("normal", "LineEdit", _th_le_n)
			theme.set_stylebox("focus", "LineEdit", _th_le_f)

			_th_sc_bg = StyleBoxFlat.new()
			_th_sc_bg.content_margin_left = 3
			_th_sc_bg.content_margin_right = 3
			_th_sc_bg.content_margin_top = 3
			_th_sc_bg.content_margin_bottom = 3
			_th_sc_grab = StyleBoxFlat.new()
			_th_sc_grab_h = StyleBoxFlat.new()
			_th_sc_grab_p = StyleBoxFlat.new()
			for sbn in ["VScrollBar", "HScrollBar"]:
				theme.set_stylebox("scroll", sbn, _th_sc_bg)
				theme.set_stylebox("grabber", sbn, _th_sc_grab)
				theme.set_stylebox("grabber_highlight", sbn, _th_sc_grab_h)
				theme.set_stylebox("grabber_pressed", sbn, _th_sc_grab_p)

			_th_split_bg = StyleBoxFlat.new()
			_th_split_bg.border_width_top = 0
			_th_split_bg.border_width_bottom = 0
			for spt in ["HSplitContainer", "SplitContainer"]:
				theme.set_stylebox("split_bar_background", spt, _th_split_bg)
				theme.set_constant("separation", spt, 10)
				theme.set_constant("minimum_grab_thickness", spt, 14)
				theme.set_constant("autohide", spt, 0)

		# Update persistent StyleBoxFlats in-place (avoids theme-cache invalidation storms)
		UiIcons.smooth_stylebox(_th_sl_track, detail, w_aa)
		_th_sl_track.bg_color = pal["tab_inactive_bg"]
		_th_sl_track.border_color = border_col_t
		_th_sl_track.set_border_width_all(1)
		var sl_h := Tuning.sl_thick * 0.5
		var sl_rad := btn_rad if btn_rad <= 3 else ceili(maxf(4.0, sl_h + 1.0))
		_th_sl_track.set_corner_radius_all(sl_rad)
		for sl_box: StyleBoxFlat in [_th_sl_track, _th_sl_fill]:
			sl_box.content_margin_top = sl_h
			sl_box.content_margin_bottom = sl_h

		UiIcons.smooth_stylebox(_th_sl_fill, detail, w_aa)
		_th_sl_fill.bg_color = accent_col
		_th_sl_fill.border_color = accent_col
		_th_sl_fill.set_border_width_all(1)
		_th_sl_fill.set_corner_radius_all(sl_rad)

		var grab_fill: Color = pal["tab_active_bg"] if is_light else txt_col
		var grab_rad := 0 if btn_rad == 0 else (2 if btn_rad <= 2 else 7)
		var grab_key := "%s|%s|%s|%d|%.0f|%.2f" % [grab_fill.to_html(false), accent_col.to_html(false), txt_col.to_html(false), grab_rad, Tuning.sl_knob_look, Tuning.sl_knob]
		if _th_last_grab_key != grab_key:
			_th_last_grab_key = grab_key
			theme.set_icon("grabber", "HSlider", UiIcons.make_slider_grabber(grab_fill, accent_col, grab_rad, false, roundi(Tuning.sl_knob_look), Tuning.sl_knob))
			theme.set_icon("grabber_highlight", "HSlider", UiIcons.make_slider_grabber(accent_col, txt_col, grab_rad, true, roundi(Tuning.sl_knob_look), Tuning.sl_knob))

		var knob_on: Color = Color.WHITE if (0.299 * accent_col.r + 0.587 * accent_col.g + 0.114 * accent_col.b) < 0.68 else Color(0.10, 0.12, 0.16)
		var knob_off: Color = txt_col
		var tgl_key := "%s|%s|%s|%s|%d" % [accent_col.to_html(false), pal["tab_inactive_bg"].to_html(false), knob_off.to_html(false), border_col_t.to_html(false), 1 if sharp_widgets else 0]
		if _th_last_tgl_key != tgl_key:
			_th_last_tgl_key = tgl_key
			var tgl_on := UiIcons.make_toggle_icon(true, accent_col, knob_on, accent_col, sharp_widgets)
			var tgl_off := UiIcons.make_toggle_icon(false, pal["tab_inactive_bg"], knob_off, border_col_t, sharp_widgets)
			theme.set_icon("checked", "CheckButton", tgl_on)
			theme.set_icon("unchecked", "CheckButton", tgl_off)
			theme.set_icon("checked_disabled", "CheckButton", tgl_on)
			theme.set_icon("unchecked_disabled", "CheckButton", tgl_off)

		var le_bw := int(pal.get("btn_border_w", bw))
		for sep_kind: Array in [["VSeparator", true], ["HSeparator", false]]:
			if not _th_seps.has(sep_kind[0]):
				var made := theme.get_stylebox("separator", sep_kind[0])
				_th_seps[sep_kind[0]] = made if made is StyleBoxLine else ThemeDB.get_default_theme().get_stylebox("separator", sep_kind[0])
			var sl := _th_seps[sep_kind[0]] as StyleBoxLine
			if sl != null:
				var mine := sl.duplicate() as StyleBoxLine
				mine.color = Color(sl.color, clampf(sl.color.a * Tuning.ui_lines, 0.0, 1.0)) if Tuning.ui_lines <= 1.0 else sl.color.lerp(Color(border_col_t, 1.0), (Tuning.ui_lines - 1.0) * 0.5)
				theme.set_stylebox("separator", sep_kind[0], mine)
		UiIcons.smooth_stylebox(_th_le_n, detail, w_aa)
		_th_le_n.bg_color = pal["card_bg"]
		_th_le_n.border_color = border_col_t
		_th_le_n.set_border_width_all(le_bw)
		_th_le_n.set_corner_radius_all(btn_rad)
		UiIcons.smooth_stylebox(_th_le_f, detail, w_aa)
		_th_le_f.bg_color = pal["card_bg"]
		_th_le_f.border_color = accent_col
		_th_le_f.set_border_width_all(maxi(2, bw))
		_th_le_f.set_corner_radius_all(btn_rad)

		if _th_last_accent_col != accent_col:
			_th_last_accent_col = accent_col
			var sel_acc := Color(accent_col.r, accent_col.g, accent_col.b, 0.35)
			theme.set_color("caret_color", "LineEdit", accent_col)
			theme.set_color("selection_color", "LineEdit", sel_acc)
			theme.set_color("caret_color", "TextEdit", accent_col)
			theme.set_color("selection_color", "TextEdit", sel_acc)
			for spt in ["HSplitContainer", "SplitContainer"]:
				theme.set_color("touch_dragger_hover_color", spt, accent_col)
				theme.set_color("touch_dragger_pressed_color", spt, accent_col)
		if _th_last_subtext_col != subtext_col:
			_th_last_subtext_col = subtext_col
			for spt in ["HSplitContainer", "SplitContainer"]:
				theme.set_color("touch_dragger_color", spt, subtext_col)

		UiIcons.smooth_stylebox(_th_sc_bg, detail, sc_aa)
		_th_sc_bg.bg_color = Color(pal["tab_inactive_bg"], clampf(0.45 * Tuning.sb_ink, 0.0, 1.0))
		_th_sc_bg.content_margin_left = Tuning.sb_width * 0.5
		_th_sc_bg.content_margin_right = Tuning.sb_width * 0.5
		_th_sc_bg.content_margin_top = Tuning.sb_width * 0.5
		_th_sc_bg.content_margin_bottom = Tuning.sb_width * 0.5
		_th_sc_bg.set_corner_radius_all(sb_rad)
		UiIcons.smooth_stylebox(_th_sc_grab, detail, sc_aa)
		_th_sc_grab.bg_color = Color(txt_col, clampf(0.30 * Tuning.sb_ink, 0.0, 1.0))
		_th_sc_grab.set_corner_radius_all(sb_rad)
		UiIcons.smooth_stylebox(_th_sc_grab_h, detail, sc_aa)
		_th_sc_grab_h.bg_color = Color(accent_col, clampf(0.72 * maxf(Tuning.sb_ink, 0.3), 0.0, 1.0))
		_th_sc_grab_h.set_corner_radius_all(sb_rad)
		UiIcons.smooth_stylebox(_th_sc_grab_p, detail, sc_aa)
		_th_sc_grab_p.bg_color = accent_col
		_th_sc_grab_p.set_corner_radius_all(sb_rad)

		_th_split_bg.bg_color = pal["docked_bg"]
		_th_split_bg.border_color = border_col_t
		_th_split_bg.border_width_left = maxi(1, bw)
		_th_split_bg.border_width_right = maxi(1, bw)
		var split_key := "%s|%s|%s|%d" % [btn_bg.to_html(false), border_col_t.to_html(false), accent_col.to_html(false), 1 if sharp_widgets else 0]
		if _th_last_split_key != split_key:
			_th_last_split_key = split_key
			var split_grab := UiIcons.make_split_grabber(btn_bg, border_col_t, accent_col, sharp_widgets)
			for spt in ["HSplitContainer", "SplitContainer"]:
				theme.set_icon("grabber", spt, split_grab)
				theme.set_icon("h_grabber", spt, split_grab)

		if edit_pdf_page != null:
			if _th_pe_n == null:
				_th_pe_n = StyleBoxFlat.new()
				_th_pe_n.content_margin_left = 4
				_th_pe_n.content_margin_right = 4
				_th_pe_n.content_margin_top = 2
				_th_pe_n.content_margin_bottom = 2
				_th_pe_f = StyleBoxFlat.new()
				_th_pe_f.content_margin_left = 4
				_th_pe_f.content_margin_right = 4
				_th_pe_f.content_margin_top = 2
				_th_pe_f.content_margin_bottom = 2
				edit_pdf_page.add_theme_stylebox_override("normal", _th_pe_n)
				edit_pdf_page.add_theme_stylebox_override("focus", _th_pe_f)
			UiIcons.smooth_stylebox(_th_pe_n, detail, w_aa)
			_th_pe_n.bg_color = pal["card_bg"]
			_th_pe_n.border_color = border_col_t
			_th_pe_n.set_border_width_all(bw)
			_th_pe_n.set_corner_radius_all(btn_rad)
			UiIcons.smooth_stylebox(_th_pe_f, detail, w_aa)
			_th_pe_f.bg_color = pal["card_bg"]
			_th_pe_f.border_color = accent_col
			_th_pe_f.set_border_width_all(maxi(2, bw))
			_th_pe_f.set_corner_radius_all(btn_rad)
		if theme.is_blocking_signals():
			theme.set_block_signals(false)
			theme.emit_changed()

	if _tab_drop_indicator != null:
		_tab_drop_indicator.color = pal["accent"]

	_style_settings_list()

	var show_decor := bool(workspace_settings.get("theme_decorations", true))
	var whimsy := str(pal.get("whimsy", "")) if show_decor else ""
	_update_settings_decorations(whimsy)
	_rebuild_theme_canvas_badge(pal)

	var hud_bg: Color = pal["hud_bg"]
	var border_col: Color = pal["border"]
	for sb in _hud_styles:
		_restyle_hud_box(sb, pal.get("bar_bg", hud_bg) if sb == _toolbox_style_floating or sb == _top_menu_style_floating else pal.get("win_bg", hud_bg), border_col, bw, int(pal.get("bar_radius", hud_rad)) if sb == _toolbox_style_floating or sb == _top_menu_style_floating else hud_rad, sh_sz, sh_off, sh_col)
	if _toolbox_style_docked != null:
		_toolbox_style_docked.bg_color = pal["docked_bg"]
		_toolbox_style_docked.border_color = border_col
	if _tab_panel_style != null:
		_tab_panel_style.bg_color = Color(pal["tab_bg"], 0.0) if (pal.has("sky") or tabs_at in ["floating_top", "floating_bottom", "strip_ribbon"]) else pal["tab_bg"]
		tab_panel.queue_redraw()
	_give_surface(floating_toolbox, true)
	for n in canvas_area.get_children():
		if n is PanelContainer and n != floating_toolbox and _hud_styles.has(n.get_theme_stylebox("panel")):
			_give_surface(n, n == top_left_menu or n == top_right_menu)
	if _single_tab_chip_style != null:
		_single_tab_chip_style.bg_color = pal["tab_active_bg"]
		_single_tab_chip_style.border_color = pal["accent"]
		_single_tab_chip_style.set_border_width_all(bw)
		_single_tab_chip_style.border_width_bottom = maxi(2, bw)
		_single_tab_chip_style.set_corner_radius_all(int(pal.get("tab_radius", hud_rad)))
		_single_tab_chip_style.shadow_size = sh_sz
		_single_tab_chip_style.shadow_offset = sh_off
		_single_tab_chip_style.shadow_color = sh_col
	if notes_manager != null:
		notes_manager.apply_ui_theme(pal, show_decor)
	for c in canvases:
		if is_instance_valid(c):
			c.apply_ui_theme(pal, false)
	_layout_stage()
	_layout_stage.call_deferred()
	_sync_page_effect()
	_apply_theme_parts()
	if not canvases.is_empty():
		_rebuild_tabs_ui()
	for prev in size_preset_previews:
		if prev != null:
			prev.queue_redraw()
	if icons_changed:
		_ui_icon_epoch += 1
		UiIcons.refresh_tree_icons(self, true)
	_style_choice_box()
	if pdf_outline_popup != null:
		pdf_outline_popup.apply_look(_get_active_theme_def(), int(workspace_settings.get("outline_font_size", 13)))
	if layers_popup != null:
		layers_popup.apply_look(_get_active_theme_def())
	_apply_color_popup_quick_styles()
	if edit_pdf_page != null:
		_update_pdf_page_edit_width(edit_pdf_page.text)
	if tool_popup != null and tool_popup.visible:
		tool_popup.pal = _get_active_theme_def()
		tool_popup.app_mode = app_mode()
		tool_popup._build()
		tool_popup.refit()
	_sync_mode_ui()
	_layout_theme_canvas_badge()
	if settings_popup != null and settings_popup.visible and _settings_pages != null:
		_settings_pages.sync()


var _title_block: GridContainer


# Every drawing has one in its lower right corner: what it is, from when, and which sheet.
func _make_title_block(pal: Dictionary) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 0)
	for k in ["TITLE", "DATE", "SHEET"]:
		for v in 2:
			var l := Label.new()
			l.text = k if v == 0 else ""
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.add_theme_font_size_override("font_size", 9 if v == 0 else 11)
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.size_flags_vertical = Control.SIZE_FILL
			l.add_theme_color_override("font_color", Color(pal["text"], 0.6 if v == 0 else 0.95))
			if v == 1:
				l.custom_minimum_size.x = 96
				l.clip_text = true
				l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			g.add_child(l)
	g.draw.connect(func():
		var c := Color(pal["border"], 0.45)
		for i in [1, 2]:
			var y := roundf(g.size.y * i / 3.0) + 0.5
			g.draw_line(Vector2(-6, y), Vector2(g.size.x + 6, y), c, 1.0)
		var x: float = (g.get_child(1) as Control).position.x - 5.5
		g.draw_line(Vector2(x, -4), Vector2(x, g.size.y + 4), c, 1.0)
	)
	return g


func _sync_title_block() -> void:
	_note_for_frame()
	if _title_block == null or not is_instance_valid(_title_block):
		return
	var c := get_active_canvas()
	if c == null:
		return
	var d := Time.get_date_dict_from_system()
	(_title_block.get_child(1) as Label).text = c.current_note
	(_title_block.get_child(3) as Label).text = "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]
	(_title_block.get_child(5) as Label).text = "%d / %d" % [canvases.find(c) + 1, canvases.size()]


## The small picture in the bottom right corner. It has a switch of its own.
func set_theme_picture(on: bool) -> void:
	workspace_settings["theme_picture"] = on
	_rebuild_theme_canvas_badge(_get_active_theme_def())
	_layout_theme_canvas_badge()
	_save_workspace()


func _rebuild_theme_canvas_badge(pal: Dictionary) -> void:
	var whimsy := str(pal.get("whimsy", "")) if bool(workspace_settings.get("theme_picture", true)) else ""
	if _theme_canvas_badge == null or _theme_canvas_badge_box == null:
		return
	for ch in _theme_canvas_badge_box.get_children():
		_theme_canvas_badge_box.remove_child(ch)
		ch.queue_free()
	if whimsy.is_empty():
		_theme_canvas_badge.visible = false
		return

	var hud_rad := int(pal.get("hud_radius", 10))
	var bw := int(pal.get("border_w", 1))
	if _theme_canvas_badge_style != null:
		var bg: Color = pal["hud_bg"]
		_theme_canvas_badge_style.bg_color = Color(bg.r, bg.g, bg.b, minf(bg.a, 0.90) if bw <= 1 else 1.0)
		_theme_canvas_badge_style.border_color = pal["border"]
		_theme_canvas_badge_style.set_border_width_all(bw)
		UiThemes.set_corners(_theme_canvas_badge_style, pal, "hud_corners", hud_rad)
		_theme_canvas_badge_style.shadow_size = int(pal.get("shadow_size", 0))
		_theme_canvas_badge_style.shadow_offset = pal.get("shadow_offset", Vector2.ZERO)
		_theme_canvas_badge_style.shadow_color = pal.get("shadow_color", Color(0, 0, 0, 0))

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	_theme_canvas_badge_box.add_child(row)

	# Asked of the theme itself: without the other decorations, pal has no ruler.
	if str(_theme_base(str(workspace_settings.get("ui_theme", "midnight"))).get("bar", "")) == "ruler" and not is_clean():
		_theme_canvas_badge_box.remove_child(row)
		row.queue_free()
		_title_block = _make_title_block(pal)
		_theme_canvas_badge_box.add_child(_title_block)
		_sync_title_block()
	elif whimsy == "charm":
		var ch_tex := UiThemes.charm(pal, 60)
		var ch_rect := TextureRect.new()
		ch_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ch_rect.texture = ch_tex
		ch_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ch_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ch_rect.custom_minimum_size = Vector2(34 * clampf(float(ch_tex.get_width()) / ch_tex.get_height(), 1.0, 1.8), 30) if ch_tex != null else Vector2(30, 30)
		row.add_child(ch_rect)
	elif whimsy == "retro_8bitdo":
		var ctrl := TextureRect.new()
		ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ctrl.texture = UiIcons.make_pixel_charm_icon("nes_controller", 44.0)
		ctrl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ctrl.custom_minimum_size = Vector2(44, 22)
		ctrl.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(ctrl)
		var lb := Label.new()
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.text = "8-BIT"
		lb.add_theme_font_size_override("font_size", 11)
		row.add_child(lb)
		var bar := TextureRect.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.texture = UiIcons.make_pixel_charm_icon("nes_stripe", 120.0)
		bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bar.custom_minimum_size = Vector2(0, 4)
		bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bar.stretch_mode = TextureRect.STRETCH_SCALE
		_theme_canvas_badge_box.add_child(bar)
	elif whimsy == "pixel_forest":
		for k in ["tree", "mushroom", "duck", "duckling", "acorn"]:
			var tr := TextureRect.new()
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.texture = UiIcons.make_pixel_charm_icon(k, 18.0)
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.custom_minimum_size = Vector2(18, 18)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(tr)
	elif whimsy == "terminal":
		var lb := Label.new()
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.text = "> READY_ // 64KB"
		lb.add_theme_font_size_override("font_size", 11)
		row.add_child(lb)
	elif whimsy == "cyberpunk":
		var lb := Label.new()
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.text = "CYBER // INK"
		lb.add_theme_font_size_override("font_size", 11)
		row.add_child(lb)
		var bar := TextureRect.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.texture = UiIcons.make_pixel_charm_icon("neon_bar", 120.0)
		bar.custom_minimum_size = Vector2(0, 3)
		bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bar.stretch_mode = TextureRect.STRETCH_SCALE
		_theme_canvas_badge_box.add_child(bar)
	elif whimsy == "matcha":
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = UiIcons.make_pixel_charm_icon("matcha_cup", 20.0)
		tr.custom_minimum_size = Vector2(20, 20)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(tr)
		var lb := Label.new()
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.text = "matcha"
		lb.add_theme_font_size_override("font_size", 11)
		row.add_child(lb)
	elif whimsy == "brutalist":
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = UiIcons.make_pixel_charm_icon("bauhaus_stamp", 28.0)
		tr.custom_minimum_size = Vector2(28, 16)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(tr)
		var lb := Label.new()
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.text = "CH-01"
		lb.add_theme_font_size_override("font_size", 11)
		row.add_child(lb)
	elif whimsy == "nord":
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = UiIcons.make_pixel_charm_icon("snowflake", 16.0)
		tr.custom_minimum_size = Vector2(16, 16)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(tr)
		var bar := TextureRect.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.texture = UiIcons.make_pixel_charm_icon("aurora_bar", 120.0)
		bar.custom_minimum_size = Vector2(56, 3)
		bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bar.stretch_mode = TextureRect.STRETCH_SCALE
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
	elif whimsy == "midnight":
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = UiIcons.make_pixel_charm_icon("moon_stars", 22.0)
		tr.custom_minimum_size = Vector2(22, 18)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(tr)
	elif whimsy == "light":
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = UiIcons.make_pixel_charm_icon("sun_cloud", 24.0)
		tr.custom_minimum_size = Vector2(24, 18)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(tr)
	else:
		_theme_canvas_badge.visible = false
		return

	_theme_canvas_badge.visible = true
	_layout_theme_canvas_badge()


var _tier_cache := -1


func _cached_tier() -> int:
	if _tier_cache < 0:
		_tier_cache = detect_hardware_tier()
	return _tier_cache


var _to_fit: Array = []


func _fit_new() -> void:
	var list := _to_fit
	_to_fit = []
	for n: Variant in list:
		if is_instance_valid(n) and (n as Node).is_inside_tree() and is_ancestor_of(n):
			_fit(n)


var _rows_to_see := {}


func _see_rows() -> void:
	var list := _rows_to_see
	_rows_to_see = {}
	for n: Variant in list:
		if is_instance_valid(n) and (n as Node).is_inside_tree() and not n.has_meta("btn_row") and _is_button_row(n):
			Tuning.btn_row(n)


# Buttons or switches side by side that share the width or carry a name. Toolbars, tabs, swatches and small
# icons in headings have a spacing of their own.
func _is_button_row(c: Control) -> bool:
	if c is GridContainer and (c as GridContainer).columns > 3:
		return false
	var n := 0
	for ch in c.get_children():
		if ch is BaseButton:
			var b := ch as BaseButton
			if b is Button and (b as Button).flat or b.custom_minimum_size.y > 50.0:
				return false
			if b is Button and (b as Button).text != "" or b.size_flags_horizontal & Control.SIZE_EXPAND:
				n += 1
	if n < 2:
		return false
	for bar: Variant in [floating_toolbox, top_right_menu, top_left_menu, notes_manager.notes_grid if notes_manager != null else null]:
		if bar is Node and is_instance_valid(bar) and (bar as Node).is_ancestor_of(c):
			return false
	return true


# Many labels and rows have a size of their own. These follow the settings for text and spacing too.
func _fit(c: Control) -> void:
	_fit_one(c, "font_size", Tuning.ui_text, true)
	if c.has_meta("btn_row"):
		Tuning.btn_row(c)
	elif c.has_meta("lines"):
		# Two lines of text right below each other. Some pixel fonts leave no room of their own between them.
		c.add_theme_constant_override("separation", 3 if not UiIcons.pixel_font.is_empty() and float(UiIcons.pixel_font[1]) > 10.0 else int(c.get_meta("lines")))
	elif c is Container:
		for k: String in ["separation", "h_separation", "v_separation"]:
			_fit_one(c, k, Tuning.ui_gap, false)


func _fit_one(c: Control, k: String, much: float, font: bool) -> void:
	if not (c.has_theme_font_size_override(k) if font else c.has_theme_constant_override(k)):
		return
	var now := c.get_theme_font_size(k) if font else c.get_theme_constant(k)
	var known: Array = c.get_meta("_fit_" + k, [])
	# [as it was meant, as it was made]. If it is something else by now, that is what is meant.
	var usual: int = known[0] if known.size() == 2 and known[1] == now else now
	var want := UiIcons.whole_text(maxi(7, roundi(usual * much))) if font else roundi(usual * much)
	if want == now and known.is_empty():
		return
	c.set_meta("_fit_" + k, [usual, want])
	if want != now:
		if font:
			c.add_theme_font_size_override(k, want)
		else:
			c.add_theme_constant_override(k, want)


func _fit_all(n: Node) -> void:
	if n is Control:
		_fit(n)
	for ch in n.get_children(true):
		if not ch is SubViewport:
			_fit_all(ch)


# Deferred: who wants to handle the dragging alone has said so by then.
func _drag_to_scroll(sc: Variant) -> void:
	if is_instance_valid(sc) and not (sc as Node).has_meta("own_scroll"):
		TouchScroll.attach(sc)


var _touch_spot := Vector2.INF
var _touch_msec := -1000


# Fingers click on a computer as well. The project switches that off there, because some systems send a
# click of their own with every touch. When this is one of them, it stays off.
func _watch_touch(event: InputEvent) -> void:
	if OS.has_feature("mobile") or not Input.emulate_mouse_from_touch:
		return
	if event is InputEventScreenTouch:
		_touch_spot = event.position
		_touch_msec = Time.get_ticks_msec()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		if Time.get_ticks_msec() - _touch_msec < 120 and event.position.distance_to(_touch_spot) < 3.0:
			Input.emulate_mouse_from_touch = false


# Every button gives a little when it is pressed, the same way everywhere.
func _on_any_node_added(n: Node) -> void:
	if n is Control and (Tuning.ui_text != 1.0 or Tuning.ui_gap != 1.0 or not UiIcons.pixel_font.is_empty()):
		_to_fit.append(n)
		if _to_fit.size() == 1:
			_fit_new.call_deferred()
	if n is ScrollContainer:
		_drag_to_scroll.call_deferred(n)
	if n is OptionButton:
		DropList.take_over(n, self)
	if n is BaseButton:
		var row := n.get_parent()
		if (row is HBoxContainer or row is HFlowContainer or row is GridContainer) and not row.has_meta("btn_row"):
			if _rows_to_see.is_empty():
				_see_rows.call_deferred()
			_rows_to_see[row] = true
	if n is Button and not (n is CheckButton or n is CheckBox) and not n.has_meta("_press_fx"):
		n.set_meta("_press_fx", true)
		n.button_down.connect(Motion.press.bind(n, true))
		n.button_down.connect(func():
			if _sounds != null and _sounds.kind != "":
				_sounds.play("tap"))
		n.button_up.connect(Motion.press.bind(n, false))


func _apply_runtime_performance_settings(rebuild_strokes: bool = false, full_theme_apply: bool = false) -> void:
	var prev_detail := Stroke.mesh_detail_level
	var new_detail := clampi(int(workspace_settings.get("stroke_detail", 2)), 0, 2)
	Stroke.set_mesh_detail_level(new_detail)
	_apply_vsync_setting()
	Motion.enabled = bool(workspace_settings.get("animations", true)) and _cached_tier() > 0
	Motion.speed = clampf(float(workspace_settings.get("animation_speed", 1.0)), 0.25, 3.0)
	Motion.haptics = bool(workspace_settings.get("haptics", true))
	if DisplayServer.get_name() != "headless":
		DisplayServer.screen_set_keep_on(bool(workspace_settings.get("keep_screen_on", true)))
	_is_power_idle = false
	_apply_active_fps_and_sleep()
	if full_theme_apply:
		_apply_ui_theme_and_icons()
	else:
		_apply_smooth_corners_only()
	var need_rebuild := rebuild_strokes and (prev_detail != new_detail)
	var rs := float(workspace_settings.get("canvas_render_scale", 1.0))
	var ss := int(workspace_settings.get("supersample", 2))
	var ms := int(workspace_settings.get("msaa_level", int(Viewport.MSAA_4X)))
	var pq := int(workspace_settings.get("pdf_quality", 2))
	var fn := bool(workspace_settings.get("fast_nav_low_res", false))
	var pi := bool(workspace_settings.get("pan_inertia_enabled", true))
	for c in canvases:
		if is_instance_valid(c):
			c.apply_performance_settings(rs, ss, ms, pq, fn, pi, need_rebuild)
			c.apply_pdf_perf_settings(workspace_settings)


func _get_effective_toolbar_scale() -> float:
	var ui_s := clampf(float(workspace_settings.get("ui_scale", 1.0)), 0.50, 2.00)
	var tb_s := clampf(float(workspace_settings.get("toolbar_scale", 1.0)), 0.50, 2.00)
	return clampf(tb_s / maxf(0.1, ui_s), 0.25, 4.0)


func _apply_toolbar_sizing() -> void:
	var s := _get_effective_toolbar_scale()
	var tool_icon_px := clampf(roundf(20.0 * s), 10.0, 64.0)
	var small_icon_px := clampf(roundf(16.0 * s), 8.0, 52.0)
	var tool_btn_sz := Vector2(maxf(18.0, roundf(36.0 * s)), maxf(18.0, roundf(36.0 * s)))
	var col_btn_sz := Vector2(maxf(16.0, roundf(28.0 * s)), maxf(16.0, roundf(28.0 * s)))
	var grip_sz := Vector2(maxf(14.0, roundf(24.0 * s)), maxf(18.0, roundf(30.0 * s)))
	var flip_sz := Vector2(maxf(16.0, roundf(28.0 * s)), maxf(18.0, roundf(30.0 * s)))
	var preset_sz := Vector2(maxf(18.0, roundf(30.0 * s)), maxf(18.0, roundf(30.0 * s)))

	if _toolbox_style_floating != null:
		var mx := maxi(2, roundi(6.0 * s))
		var my := maxi(2, roundi(6.0 * s))
		_toolbox_style_floating.content_margin_left = mx
		_toolbox_style_floating.content_margin_right = mx
		_toolbox_style_floating.content_margin_top = my
		_toolbox_style_floating.content_margin_bottom = my
	if _toolbox_style_docked != null:
		var dmx := maxi(2, roundi(6.0 * s))
		var dmy := maxi(2, roundi(5.0 * s))
		_toolbox_style_docked.content_margin_left = dmx
		_toolbox_style_docked.content_margin_right = dmx
		_toolbox_style_docked.content_margin_top = dmy
		_toolbox_style_docked.content_margin_bottom = dmy

	if btn_drag_grip != null:
		btn_drag_grip.custom_minimum_size = grip_sz
		UiIcons.apply_button_icon(btn_drag_grip, "grip", small_icon_px)
	if btn_flip_toolbox != null:
		btn_flip_toolbox.custom_minimum_size = flip_sz
		UiIcons.apply_button_icon(btn_flip_toolbox, "flip_horizontal" if toolbox_vertical else "flip_vertical", small_icon_px)

	var tool_icon_map := [
		[btn_pen, "pen"],
		[btn_dashed, "dashed"],
		[btn_text, "text"],
		[btn_highlighter, "highlighter"],
		[btn_eraser, "eraser"],
		[btn_screenshot, "screenshot"],
		[btn_rect_select, "select_square"],
		[btn_vspace, "vertical_space"],
		[btn_insert_plus, "plus"],
	]
	for pair in tool_icon_map:
		var tb: Button = pair[0]
		if tb != null:
			tb.custom_minimum_size = tool_btn_sz
			UiIcons.apply_button_icon(tb, str(pair[1]), tool_icon_px)
	if btn_select != null:
		btn_select.custom_minimum_size = tool_btn_sz
	if btn_lasso_eraser != null:
		btn_lasso_eraser.custom_minimum_size = tool_btn_sz
	if btn_hull_highlighter != null:
		btn_hull_highlighter.custom_minimum_size = tool_btn_sz
	for sb_slot in shape_slot_buttons:
		if sb_slot != null:
			sb_slot.custom_minimum_size = tool_btn_sz
	for gb_val in toolbar_group_buttons.values():
		if gb_val is Button:
			(gb_val as Button).custom_minimum_size = tool_btn_sz
	for cb in color_buttons:
		if cb != null:
			cb.custom_minimum_size = col_btn_sz
	for pb in size_preset_buttons:
		if pb != null:
			pb.custom_minimum_size = preset_sz
	for prev in size_preset_previews:
		if prev != null:
			prev.queue_redraw()


func _apply_toolbar_scale(scale_val: float) -> void:
	var cl := clampf(snappedf(scale_val, 0.05), 0.50, 2.00)
	workspace_settings["toolbar_scale"] = cl
	if slider_toolbar_scale != null and not _toolbar_scale_dragging:
		slider_toolbar_scale.set_value_no_signal(cl)
	if lbl_toolbar_scale_val != null:
		lbl_toolbar_scale_val.text = "%d%%" % roundi(cl * 100.0)
	_apply_toolbar_sizing()
	_rebuild_toolbox_layout()
	_ensure_notes_pen_tag()
	_sync_mode_ui()
	_apply_mode_to_settings()
	_sync_toolbar()
	call_deferred("_layout_floating_hud")


func _apply_ui_scale(scale_val: float) -> void:
	var cl := clampf(snappedf(scale_val, 0.05), 0.50, 2.00)
	workspace_settings["ui_scale"] = cl
	_ui_scale_apply_msec = Time.get_ticks_msec()
	var win := get_window()
	if win != null:
		win.content_scale_factor = cl
	if slider_ui_scale != null:
		slider_ui_scale.set_value_no_signal(cl)
	if lbl_ui_scale_val != null:
		lbl_ui_scale_val.text = "%d%%" % roundi(cl * 100.0)
	_apply_toolbar_sizing()
	_rebuild_toolbox_layout()
	_ensure_notes_pen_tag()
	_sync_mode_ui()
	_apply_mode_to_settings()
	_sync_toolbar()
	call_deferred("_on_ui_scale_applied")


func _on_ui_scale_applied() -> void:
	UiIcons.redraw_pixel_icons()
	for c in canvases:
		if is_instance_valid(c) and c.visible:
			c._update_viewport_size()
			if not c.images.is_empty():
				c._update_pdf_pages()
	_layout_floating_hud()
	if settings_popup != null and settings_popup.visible:
		_clamp_settings_popup_size()
	if tabbar_settings_popup != null and tabbar_settings_popup.visible and canvas_area != null:
		var tsz := tabbar_settings_popup.get_combined_minimum_size()
		tabbar_settings_popup.position = Vector2(clampf(tabbar_settings_popup.position.x, 8.0, maxf(8.0, canvas_area.size.x - tsz.x - 8.0)), 8.0)
	if pdf_outline_popup != null and pdf_outline_popup.visible:
		pdf_outline_popup.set_window_size(pdf_outline_popup.size)


func _reset_settings_to_defaults() -> void:
	# The user's own things are not settings: they stay.
	var keep := {}
	for k in ["tool_presets", "custom_color_palettes", "toolbar_items", "toolbar_groups", "popup_toolbars", "quick_menu", "custom_toolbar_presets", "keys", "brush_shape", "recent_colors", "recent_pens", "loved_pens", "own_curves", "pen_tags", "pen_names", "style_overrides", "cat_tag_added", "cat_tag_removed", "brush_shelf", "mode_bars"]:
		if workspace_settings.has(k):
			keep[k] = workspace_settings[k]
	workspace_settings = _get_default_settings()
	workspace_settings.merge(keep, true)
	_after_settings_replaced()


func _after_settings_replaced() -> void:
	workspace_settings["tuning"] = Tuning.upgrade(workspace_settings.get("tuning"))
	Tuning.take(workspace_settings["tuning"])
	restyle_look.call_deferred()
	PenDynamics.set_input_curves(workspace_settings.get("pen_curves"))
	PageAids.load_cfg(workspace_settings.get("aids"))
	Keymap.take(workspace_settings.get("keys"))
	_apply_runtime_performance_settings(true, true)
	for c in canvases:
		_apply_all_settings_to_canvas(c, true)
		c._refresh()
	Motion.enabled = bool(workspace_settings.get("animations", true))
	Motion.speed = float(workspace_settings.get("animation_speed", 1.0))
	Motion.haptics = bool(workspace_settings.get("haptics", true))
	_apply_ui_scale(float(workspace_settings.get("ui_scale", 1.0)))
	_apply_toolbar_scale(float(workspace_settings.get("toolbar_scale", 1.0)))
	_rebuild_toolbox_layout()
	_ensure_notes_pen_tag()
	_sync_mode_ui()
	_apply_mode_to_settings()
	_sync_toolbar()


func _clamp_settings_popup_size() -> void:
	if settings_popup == null or _settings_scroll == null or canvas_area == null:
		return
	var area := canvas_area.size
	var pad := Vector2(8.0, 8.0)
	var max_sz := (area - pad * 2.0).max(Vector2(200.0, 200.0))
	var least := SETTINGS_LEAST.min(max_sz)
	var target: Vector2
	if _settings_full:
		target = max_sz
	elif _settings_win_size.x > 0.0 and _settings_win_size.y > 0.0:
		target = _settings_win_size.clamp(least, max_sz)
	else:
		target = SETTINGS_DEFAULT.clamp(least, max_sz)
	var narrow := target.x < 560.0
	if narrow != _settings_narrow:
		_settings_narrow = narrow
		_show_settings_pane(false)
		_style_settings_list()
	# A row that is too wide for a small window must not push the close button out of it.
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if narrow else ScrollContainer.SCROLL_MODE_DISABLED
	if _settings_side_frame != null:
		_settings_side_frame.custom_minimum_size.x = 0.0 if narrow else 196.0
	_settings_list_scroll.custom_minimum_size = Vector2.ZERO
	_settings_scroll.custom_minimum_size = Vector2.ZERO
	settings_popup.custom_minimum_size = target
	settings_popup.size = target
	if settings_popup.visible:
		if settings_popup.has_meta("_moved_to"):
			_keep_settings_inside()
		elif btn_settings != null:
			_position_popup_near(settings_popup, btn_settings)
			_keep_settings_inside()
		else:
			_keep_settings_inside()


func _any_popup_visible() -> bool:
	return (
		(tool_popup != null and tool_popup.visible and not tool_popup.pinned)
		or (insert_popup != null and insert_popup.visible)
		or (stamp_popup != null and stamp_popup.visible and not stamp_popup.pinned)
		or (_quick_menu != null and _quick_menu.visible)
		or (layouts_popup != null and layouts_popup.visible)
		or (color_popup != null and color_popup.visible)
		or (color_palette_popup != null and color_palette_popup.visible)
		or (settings_popup != null and settings_popup.visible)
		or (export_pdf_popup != null and export_pdf_popup.visible)
		or (toolbar_settings_popup != null and toolbar_settings_popup.visible)
		or (tabbar_settings_popup != null and tabbar_settings_popup.visible)
		or (pdf_outline_popup != null and pdf_outline_popup.visible and not pdf_outline_popup.pinned)
		or (layers_popup != null and layers_popup.visible and not layers_popup.pinned)
	)


func _hide_all_popups(force_outline: bool = false) -> void:
	if tool_popup == null or not tool_popup.visible or not tool_popup.pinned:
		_popup_mode = ""
		_popup_preset_idx = -1
		_popup_group_id = ""
	_color_popup_mode = ""
	_color_popup_idx = -1
	_color_popup_anchor = null
	if tool_popup != null and not tool_popup.pinned:
		tool_popup.visible = false
	if _tool_settings_dirty:
		_tool_settings_dirty = false
		_save_workspace()
	if insert_popup != null:
		insert_popup.visible = false
	if stamp_popup != null and not stamp_popup.pinned:
		stamp_popup.visible = false
	if _quick_menu != null and _quick_menu.visible:
		_quick_menu.close()
	if _toolbox != null:
		_toolbox.visible = false
	if _rename_popover != null and is_instance_valid(_rename_popover):
		_rename_popover.queue_free()
		_rename_popover = null
	if layouts_popup != null:
		layouts_popup.visible = false
	if color_popup != null:
		color_popup.visible = false
	if color_palette_popup != null:
		color_palette_popup.visible = false
	if settings_popup != null:
		settings_popup.visible = false
	if export_pdf_popup != null:
		export_pdf_popup.visible = false
	if toolbar_settings_popup != null:
		toolbar_settings_popup.visible = false
	if tabbar_settings_popup != null:
		tabbar_settings_popup.visible = false
	if pdf_outline_popup != null and (force_outline or not pdf_outline_popup.pinned):
		pdf_outline_popup.visible = false
	if layers_popup != null and (force_outline or not layers_popup.pinned):
		layers_popup.visible = false


var _tb_pages: RefCounted


# Everything about the toolbar as a whole, in one window at its grip.
func _setup_toolbar_settings_popup() -> void:
	toolbar_settings_popup = PanelContainer.new()
	toolbar_settings_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	toolbar_settings_popup.visible = false
	toolbar_settings_popup.add_theme_stylebox_override("panel", _make_hud_style(12, 12, 12))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size = Vector2(336, 0)
	toolbar_settings_popup.add_child(v)
	_tb_pages = SettingsPages.new()
	_tb_pages.ws = self
	var head := HBoxContainer.new()
	v.add_child(head)
	var lbl := Label.new()
	lbl.text = "Toolbar"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(lbl)
	var x := Button.new()
	UiIcons.apply_button_icon(x, "close", 16.0)
	x.flat = true
	x.focus_mode = Control.FOCUS_NONE
	x.pressed.connect(_hide_all_popups)
	head.add_child(x)

	# What is in it comes first: that is what most people are after.
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	v.add_child(g)
	for e in [["pen", "Edit Tools", func():
		_hide_all_popups()
		_set_toolbar_edit_mode(true)
	], ["panel_left", "Layouts", _open_layouts_panel], ["color_swatch", "Color Palettes", func(): _open_color_palette_popup()]]:
		var b := Button.new()
		UiIcons.apply_centered(b, e[0], 17.0, e[1], 14)
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 46)
		b.pressed.connect(e[2])
		g.add_child(b)

	var place: VBoxContainer = _tb_pages.card(v, "Position")
	_tb_pages.segment(place, "", [["", "Free"], ["top", "Top"], ["left", "Left"], ["right", "Right"], ["bottom", "Bottom"]], func() -> String: return _toolbox_dock_edge, _put_toolbar_at)
	_tb_pages.segment(place, "Direction", [[false, "Horizontal"], [true, "Vertical"]], func() -> bool: return toolbox_vertical, func(up: bool):
		if up != toolbox_vertical:
			_put_toolbar_at({"top": "left", "bottom": "right", "left": "top", "right": "bottom"}.get(_toolbox_dock_edge, "flip"))
	)
	_tb_pages.toggle(place, "Snap to Edges", func() -> bool: return bool(workspace_settings.get("toolbar_docking_enabled", true)), func(on: bool): workspace_settings["toolbar_docking_enabled"] = on)
	_tb_pages.toggle(place, "Floating Look at Edges", func() -> bool: return bool(workspace_settings.get("toolbar_edge_floating", false)), func(on: bool):
		workspace_settings["toolbar_edge_floating"] = on
		_relayout_toolbar()
	)

	var look: VBoxContainer = _tb_pages.card(v, "Size")
	var sc: Dictionary = _tb_pages.slider(look, "Buttons", 0.5, 2.0, 0.05, func() -> float: return float(workspace_settings.get("toolbar_scale", 1.0)), func(val: float): _apply_toolbar_scale(val), SettingsPages._pct, _tb_pages._usual_of("toolbar_scale"))
	sc["slider"].drag_started.connect(func(): _toolbar_scale_dragging = true)
	sc["slider"].drag_ended.connect(func(_changed: bool):
		_toolbar_scale_dragging = false
		_apply_toolbar_scale(sc["slider"].value)
	)
	_tb_pages.segment(look, "Rows", [[0, "Auto"], [1, "One"], [2, "Two"]], func() -> int: return int(workspace_settings.get("toolbar_line_mode", 0)), func(n: int):
		workspace_settings["toolbar_line_mode"] = n
		_relayout_toolbar()
	)
	_tb_pages.toggle(look, "Shrink in Small Windows", func() -> bool: return bool(workspace_settings.get("toolbar_auto_fit_dimensions", true)), func(on: bool):
		workspace_settings["toolbar_auto_fit_dimensions"] = on
		_relayout_toolbar()
	)
	canvas_area.add_child(toolbar_settings_popup)


func _relayout_toolbar() -> void:
	_rebuild_toolbox_layout()
	_layout_floating_hud()
	_sync_toolbar()


# Every theme has pen colors that go with it. What is changed about them stays with the theme, and the
# own colors come back when this is switched off.
func _palette_for_theme(tid: String) -> void:
	if not bool(workspace_settings.get("theme_palette", true)):
		return
	var now: Array = palette_colors.map(func(c: Color) -> String: return c.to_html(false))
	var kept: Dictionary = (workspace_settings.get("theme_palettes", {}) as Dictionary).duplicate()
	if not kept.has("own"):
		kept["own"] = now
	else:
		kept[str(workspace_settings.get("palette_of", ""))] = now
	workspace_settings["theme_palettes"] = kept
	workspace_settings["palette_of"] = tid
	_take_palette(kept.get(tid, Array(str((Parts.OF.get(tid, Parts.OF["midnight"]) as Array)[7]).split(" "))))


func _take_palette(list: Array) -> void:
	var cols: Array[Color] = []
	for h: Variant in list:
		if Color.html_is_valid(str(h)):
			cols.append(Color.html(str(h)))
	_apply_color_palette_keep_popups(cols)


func set_theme_palette(on: bool) -> void:
	if on:
		workspace_settings["theme_palette"] = true
		_palette_for_theme(str(workspace_settings.get("ui_theme", "midnight")))
		return
	var kept: Dictionary = (workspace_settings.get("theme_palettes", {}) as Dictionary).duplicate()
	workspace_settings["theme_palette"] = false
	if kept.has("own"):
		kept[str(workspace_settings.get("palette_of", ""))] = palette_colors.map(func(c: Color) -> String: return c.to_html(false))
		var own: Array = kept["own"]
		kept.erase("own")
		workspace_settings["theme_palettes"] = kept
		_take_palette(own)


# Some themes have a place of their own for the toolbar. Afterwards it goes back to where it was.
func _dock_for_theme(tid: String) -> void:
	var want := str(Stage.of(tid).get("dock", "")) if not theme_parts().has("tabs") and not is_clean() else ""
	var kept: Variant = workspace_settings.get("dock_before")
	if want == "":
		if kept is Dictionary:
			_toolbox_dock_edge = str(kept.get("edge", ""))
			toolbox_vertical = bool(kept.get("vertical", false))
			_toolbox_has_custom_pos = bool(kept.get("custom", false))
			workspace_settings.erase("dock_before")
			_relayout_toolbar()
		return
	if not (kept is Dictionary):
		workspace_settings["dock_before"] = {"edge": _toolbox_dock_edge, "vertical": toolbox_vertical, "custom": _toolbox_has_custom_pos}
	if _toolbox_dock_edge != want:
		_toolbox_dock_edge = want
		toolbox_vertical = want in ["left", "right"]
		_relayout_toolbar()


# ---------------------------------------------------------------- Tabs, frame and page as the theme has them

func _place_tabs() -> void:
	if _root_box == null or _stage == null:
		return
	var want := str(_get_active_theme_def().get("tabs", "top"))
	# Beside the page only where there is room.
	if want in ["left", "right"] and (size.x < 900.0 or size.y < 460.0):
		want = "top"
	elif want in ["binder_left", "binder_right"] and (size.x < 680.0 or size.y < 420.0):
		want = "top"
	var side := want in ["left", "right", "binder_left", "binder_right"]
	var binder := want in ["binder_left", "binder_right"]
	var floated := want in ["floating_top", "floating_bottom", "strip_ribbon", "corner_drawer"]
	# As wide as a usual name in the font of the theme needs it
	var name_w := tab_panel.get_theme_font("font", "Label").get_string_size("Quick Note 12", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(Tuning.ui_tab_text)).x
	var side_w := clampf(name_w + (92.0 if UiIcons.touch_ui() else 86.0), 204.0 if UiIcons.touch_ui() else 190.0, 250.0)
	tab_panel.custom_minimum_size.x = (84.0 if binder else side_w) if side else 0.0
	if want == tabs_at:
		return
	tabs_at = want
	if floated:
		if tab_panel.get_parent() != _stage:
			_detach_node(tab_panel)
			_stage.add_child(tab_panel)
		tab_panel.visible = want != "corner_drawer"
		if want == "corner_drawer":
			_setup_tab_drawer()
			if _tab_drawer_bar != null:
				_tab_drawer_bar.visible = true
		else:
			if _tab_drawer_bar != null:
				_tab_drawer_bar.visible = false
			if _tab_drawer_popup != null:
				_tab_drawer_popup.visible = false
		_root_box.vertical = true
	else:
		if _tab_drawer_bar != null:
			_tab_drawer_bar.visible = false
		if _tab_drawer_popup != null:
			_tab_drawer_popup.visible = false
		if tab_panel.get_parent() != _root_box:
			_detach_node(tab_panel)
			_root_box.add_child(tab_panel)
		# While it floats it may lie below other things. Left like that, the sky would cover it.
		tab_panel.z_index = 0
		tab_panel.visible = true
		_root_box.vertical = not side
		_root_box.move_child(tab_panel, 0 if want in ["top", "left", "binder_left"] else 1)
	for b: BoxContainer in [tab_bar_row, tab_center_box, tab_strip]:
		b.vertical = side
	tab_bar_row.add_theme_constant_override("separation", 6 if floated else (8 if not side else (6 if binder else 12)))
	tab_center_box.size_flags_vertical = Control.SIZE_EXPAND_FILL if side else Control.SIZE_SHRINK_CENTER
	tab_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL if side else Control.SIZE_SHRINK_CENTER
	tab_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not floated else Control.SIZE_SHRINK_CENTER
	tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if side else ScrollContainer.SCROLL_MODE_DISABLED
	tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if side else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	tab_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL if side else Control.SIZE_FILL
	btn_new_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL if side else Control.SIZE_FILL
	tab_scroll.scroll_horizontal = 0
	tab_scroll.scroll_vertical = 0
	for m: Control in [top_left_menu, top_right_menu]:
		if m != null:
			m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if side else Control.SIZE_FILL
	_rebuild_tabs_ui()
	_layout_floating_tabs()


func _setup_tab_drawer() -> void:
	if _tab_drawer_bar != null or _stage == null:
		return
	_tab_drawer_bar = PanelContainer.new()
	_tab_drawer_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_tab_drawer_bar.visible = false
	_tab_drawer_bar.z_index = 2
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	_tab_drawer_bar.add_child(hb)
	_tab_drawer_btn = Button.new()
	_tab_drawer_btn.flat = true
	_tab_drawer_btn.focus_mode = Control.FOCUS_NONE
	_tab_drawer_btn.add_theme_font_size_override("font_size", 12)
	_tab_drawer_btn.custom_minimum_size = Vector2(118, 30)
	_tab_drawer_btn.pressed.connect(func():
		if _tab_drawer_popup != null:
			_tab_drawer_popup.visible = not _tab_drawer_popup.visible
			if _tab_drawer_popup.visible:
				_rebuild_tab_drawer()
				_layout_floating_tabs()
	)
	hb.add_child(_tab_drawer_btn)
	var b_add := Button.new()
	b_add.text = "+"
	b_add.flat = true
	b_add.focus_mode = Control.FOCUS_NONE
	b_add.custom_minimum_size = Vector2(28, 30)
	b_add.tooltip_text = "Open New Note Tab"
	b_add.pressed.connect(_on_new_tab_pressed)
	hb.add_child(b_add)
	_stage.add_child(_tab_drawer_bar)

	_tab_drawer_popup = PanelContainer.new()
	_tab_drawer_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_tab_drawer_popup.visible = false
	_tab_drawer_popup.z_index = 18
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(220, 40)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tab_drawer_popup.add_child(sc)
	_tab_drawer_list = VBoxContainer.new()
	_tab_drawer_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_drawer_list.add_theme_constant_override("separation", 4)
	sc.add_child(_tab_drawer_list)
	_stage.add_child(_tab_drawer_popup)


func _rebuild_tab_drawer() -> void:
	if _tab_drawer_btn == null or _tab_drawer_list == null:
		return
	var pal := _get_active_theme_def()
	if _tab_drawer_bar != null:
		var ds := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		ds.bg_color = Color(pal["tab_bg"], 0.94)
		ds.border_color = Color(pal["accent"], 0.85)
		ds.set_border_width_all(maxi(1, int(pal.get("border_w", 1))))
		ds.set_corner_radius_all(mini(16, maxi(4, int(pal.get("tab_radius", 8)))))
		ds.content_margin_left = 10
		ds.content_margin_right = 6
		ds.content_margin_top = 3
		ds.content_margin_bottom = 3
		ds.shadow_size = 6
		ds.shadow_color = Color(0, 0, 0, 0.28)
		_tab_drawer_bar.add_theme_stylebox_override("panel", ds)
	if _tab_drawer_popup != null:
		_tab_drawer_popup.add_theme_stylebox_override("panel", _make_hud_style(10, 8, 8))
	var act := canvases[active_tab_idx] if active_tab_idx >= 0 and active_tab_idx < canvases.size() else null
	var title_txt := act.current_note.left(18) if act != null else "Notes"
	_tab_drawer_btn.text = "%02d/%02d · %s ▾" % [active_tab_idx + 1, canvases.size(), title_txt]
	for ch in _tab_drawer_list.get_children():
		_tab_drawer_list.remove_child(ch)
		ch.queue_free()
	for i in canvases.size():
		var c := canvases[i]
		var idx := i
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var bt := Button.new()
		bt.text = "%02d  %s" % [i + 1, c.current_note]
		bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bt.focus_mode = Control.FOCUS_NONE
		bt.clip_text = true
		_mark_choice(bt, i == active_tab_idx)
		bt.pressed.connect(func():
			_activate_tab(idx)
			if _tab_drawer_popup != null:
				_tab_drawer_popup.visible = false
		)
		row.add_child(bt)
		if canvases.size() > 1:
			var bx := Button.new()
			UiIcons.apply_button_icon(bx, "close", 13.0)
			bx.flat = true
			bx.focus_mode = Control.FOCUS_NONE
			bx.custom_minimum_size = Vector2(26, 26)
			bx.pressed.connect(func():
				_close_tab(idx, true)
				_rebuild_tab_drawer()
			)
			row.add_child(bx)
		_tab_drawer_list.add_child(row)


func _layout_floating_tabs() -> void:
	if _stage == null:
		return
	var pal := _get_active_theme_def()
	var m := Stage.room(pal, _stage.size, float(workspace_settings.get("theme_frame", 1.0)))
	if tabs_at == "corner_drawer":
		if _tab_drawer_bar != null and _tab_drawer_bar.visible:
			_tab_drawer_bar.reset_size()
			var bw := _tab_drawer_bar.get_combined_minimum_size().x
			_tab_drawer_bar.position = Vector2(m[0] + 10.0, maxf(8.0, m[1] + 6.0))
			_tab_drawer_bar.size = Vector2(bw, _tab_drawer_bar.get_combined_minimum_size().y)
			if _tab_drawer_popup != null and _tab_drawer_popup.visible:
				var h_pop := minf(320.0, 28.0 + canvases.size() * 38.0)
				_tab_drawer_popup.position = _tab_drawer_bar.position + Vector2(0.0, _tab_drawer_bar.size.y + 6.0)
				_tab_drawer_popup.size = Vector2(240.0, h_pop)
				_tab_drawer_popup.move_to_front()
			_tab_drawer_bar.move_to_front()
		return
	if not (tabs_at in ["floating_top", "floating_bottom", "strip_ribbon"]) or tab_panel == null:
		return
	tab_panel.reset_size()
	var dock_s := _toolbox_dock_edge if toolbox_vertical else ""
	var side_l := 96.0 if dock_s == "left" and tabs_at == "floating_bottom" else 0.0
	var side_r := 96.0 if dock_s == "right" and tabs_at == "floating_bottom" else 0.0
	var avail_x := m[0] + side_l + 20.0
	var max_w := maxf(160.0, _stage.size.x - m[0] - m[2] - side_l - side_r - 40.0)
	var tb_sz := tab_panel.get_combined_minimum_size()
	var w := minf(max_w, maxf(tb_sz.x, 180.0))
	var h := tb_sz.y
	if tabs_at == "floating_top":
		tab_panel.position = Vector2((_stage.size.x - w) * 0.5, maxf(6.0, m[1] - 4.0))
	elif tabs_at == "floating_bottom":
		tab_panel.position = Vector2(avail_x + (max_w - w) * 0.5, minf(_stage.size.y - h - 6.0, _stage.size.y - m[3] - h + 4.0))
	elif tabs_at == "strip_ribbon":
		tab_panel.position = Vector2((_stage.size.x - w) * 0.5, maxf(0.0, m[1] - 2.0))
	tab_panel.size = Vector2(w, h)
	# Above the page, below the settings
	tab_panel.z_index = 2
	tab_panel.move_to_front()


func _bottom_safe_inset() -> float:
	if OS.get_name() != "iOS":
		return 0.0
	var win := get_window()
	var sf := win.content_scale_factor if win != null else 1.0
	var a := DisplayServer.get_display_safe_area()
	return clampf(float(DisplayServer.screen_get_size().y - a.end.y) / maxf(1.0, sf), 0.0, 24.0)


func _layout_stage() -> void:
	if _stage == null or canvas_area == null:
		return
	_place_tabs()
	var pal := _get_active_theme_def()
	var m := Stage.room(pal, _stage.size, float(workspace_settings.get("theme_frame", 1.0)))
	# With the tabs elsewhere, nothing keeps the page away from the clock of the device.
	if tabs_at != "top" and not _is_single_tab_hidden():
		m[1] = maxf(m[1], _top_safe_inset())
	canvas_area.position = Vector2(m[0], m[1])
	canvas_area.size = (_stage.size - Vector2(m[0] + m[2], m[1] + m[3])).max(Vector2(1, 1))
	var sky := str(pal.get("sky", ""))
	var sky_anim := Motion.enabled and bool(workspace_settings.get("theme_alive", true))
	_sky.visible = sky != ""
	_sky_moves = sky != "" and sky_anim
	_wake_sky()
	if sky != "":
		_sky.material = Stage.sky_material(sky, bool(pal.get("is_light", false)), size, Vector2.ZERO, sky_anim)
		_page_edge.material = Stage.sky_material(sky, bool(pal.get("is_light", false)), size, canvas_area.global_position - global_position, sky_anim)
	else:
		_page_edge.material = null
	_note_for_frame()
	_layout_floating_tabs()
	_page_edge.queue_redraw()
	tab_panel.queue_redraw()
	PageEffects.fit.call_deferred(_page_fx)


# Some frames have parts that work: colors, frames of the film, the buttons of the console.
func _on_frame_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouse):
		return
	var hit: Array = []
	for h: Array in Stage.hits:
		if (h[0] as Rect2).has_point(ev.position):
			hit = h
	if ev is InputEventMouseMotion:
		_stage.tooltip_text = "" if hit.is_empty() else str(hit[2])
		_stage.mouse_default_cursor_shape = Control.CURSOR_ARROW if hit.is_empty() else Control.CURSOR_POINTING_HAND
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed and not hit.is_empty():
		_frame_action(str(hit[1]))
		_stage.accept_event()


func _frame_action(what: String) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var at := canvases.find(c)
	var arg := what.get_slice(":", 1)
	match what.get_slice(":", 0):
		"color": _on_color_picked(Color.html(arg), c)
		"tab": _activate_tab(clampi(int(arg), 0, canvases.size() - 1))
		"first": _activate_tab(0)
		"last": _activate_tab(canvases.size() - 1)
		"prev": _activate_tab(posmod(at - 1, canvases.size()))
		"next": _activate_tab(posmod(at + 1, canvases.size()))
		"undo": btn_undo.pressed.emit()
		"redo": btn_redo.pressed.emit()
		"pan": c.pan_by_pixels(Vector2(float(arg.get_slice(",", 0)), float(arg.get_slice(",", 1))))
		"browse": btn_back_notes.pressed.emit()
		"settings": _toggle_settings_popup()
		"home": _assist.back_to_content_requested.emit()
		"save": c.save_notes(true)
		"zoom_in":
			c.zoom = clampf(c.zoom * 1.2, 0.2, 8.0)
			Stage.live["zoom"] = c.zoom
			c.queue_redraw()
			_frame_live.queue_redraw()
		"zoom_out":
			c.zoom = clampf(c.zoom / 1.2, 0.2, 8.0)
			Stage.live["zoom"] = c.zoom
			c.queue_redraw()
			_frame_live.queue_redraw()
		"zoom_reset":
			c.zoom = 1.0
			Stage.live["zoom"] = 1.0
			c.queue_redraw()
			_frame_live.queue_redraw()
		"tool":
			_activate_tool_id(c, arg)
			_sync_toolbar()
		"toggle_dark":
			_set_ui_dark(not bool(workspace_settings.get("ui_dark_mode", true)))
		"fx_toggle":
			workspace_settings["page_effect"] = "none" if str(workspace_settings.get("page_effect", "theme")) != "none" else "theme"
			_sync_page_effect()
		"layers":
			_toggle_layers_popup()
		"ping":
			Stage.live["ping_t"] = Time.get_ticks_msec() * 0.001
			_frame_live.queue_redraw()
	Motion.buzz(8)


# Cut corners of the page take away the place where the small bars and the picture usually are.
func _corner_room() -> float:
	var pal := _get_active_theme_def()
	return float(pal.get("round", 0)) * 0.6 if bool(pal.get("page_cut", false)) and canvas_area.size != _stage.size else 0.0


func _draw_page_edge() -> void:
	var pal := _get_active_theme_def()
	if canvas_area.size == _stage.size:
		return
	# The page may have moved since the sky was set up.
	if _page_edge.material is ShaderMaterial:
		(_page_edge.material as ShaderMaterial).set_shader_parameter("from", _page_edge.global_position - global_position)
	var rad := float(pal.get("round", 0)) * clampf(Tuning.ui_round, 0.0, 1.3)
	if rad >= 1.0:
		Stage.corners(_page_edge, _page_edge.size, rad, bool(pal.get("page_cut", false)), Stage.corner_color(pal))


# What the frame says about the open note
func _note_for_frame() -> void:
	var c := get_active_canvas()
	if c != null and _stage != null:
		var d := Time.get_date_dict_from_system()
		var months := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
		Stage.info = {"name": c.current_note, "at": canvases.find(c) + 1, "count": canvases.size(), "date": "%d %s %d" % [d["day"], months[int(d["month"]) - 1], d["year"]]}
		_stage.queue_redraw()
		_page_edge.queue_redraw()


## What lies over the page: that of the theme, another one or none.
func _sync_page_effect() -> void:
	if _page_fx == null:
		return
	var tid := str(workspace_settings.get("ui_theme", "midnight"))
	var kind := str(workspace_settings.get("page_effect", "theme"))
	if kind == "theme":
		# Very slow devices do without, unless one is chosen.
		kind = str(Stage.of(tid).get("fx", "")) if _cached_tier() > 0 else ""
	var c := get_active_canvas()
	var pal := _get_active_theme_def()
	if PageEffects.paused or c == null or is_clean():
		kind = ""
	if kind == "none":
		kind = ""
	_fx_kind = kind
	PenLooks.mono = kind in ["lcd", "phosphor", "duo", "eink"]
	var fx_anim := Motion.enabled and bool(workspace_settings.get("theme_alive", true))
	PageEffects.set_up(_page_fx, kind, bool(pal.get("is_light", false)), c != null and c.dark_mode, float(workspace_settings.get("page_effect_much", 1.0)), fx_anim)


# From the buttons in its window: to an edge, or "" to float in its usual place.
func _put_toolbar_at(edge: String) -> void:
	if edge == "flip":
		toolbox_vertical = not toolbox_vertical
	elif edge == "":
		_toolbox_dock_edge = ""
		toolbox_vertical = false
		_toolbox_has_custom_pos = false
	else:
		_toolbox_dock_edge = edge
		toolbox_vertical = edge == "left" or edge == "right"
	_relayout_toolbar()
	await get_tree().process_frame
	if toolbar_settings_popup != null and toolbar_settings_popup.visible:
		_position_popup_near(toolbar_settings_popup, btn_drag_grip)


func _open_toolbar_settings_popup() -> void:
	if toolbar_settings_popup == null:
		_setup_toolbar_settings_popup()
		_style_lazy_popup(toolbar_settings_popup)
	if toolbar_settings_popup == null or btn_drag_grip == null:
		return
	_hide_all_popups()
	_sync_toolbar()
	_tb_pages.sync()
	_position_popup_near(toolbar_settings_popup, btn_drag_grip)


func _setup_tabbar_settings_popup() -> void:
	tabbar_settings_popup = PanelContainer.new()
	tabbar_settings_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	tabbar_settings_popup.visible = false
	tabbar_settings_popup.add_theme_stylebox_override("panel", _make_hud_style(10, 12, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.custom_minimum_size = Vector2(260, 0)
	tabbar_settings_popup.add_child(v)

	var lbl := Label.new()
	lbl.text = "Tab Bar"
	lbl.add_theme_font_size_override("font_size", 13)
	v.add_child(lbl)

	var r_sc := _add_labeled_slider(v, "Interface Size", 0.50, 2.00, 0.05, 1.00, func(val: float):
		lbl_tab_quick_scale_val.text = "%d%%" % roundi(val * 100.0)
		if not _ui_scale_dragging:
			_apply_ui_scale(val)
	)
	slider_tab_quick_scale = r_sc["slider"]
	lbl_tab_quick_scale_val = r_sc["val"]
	slider_tab_quick_scale.drag_started.connect(func(): _ui_scale_dragging = true)
	slider_tab_quick_scale.drag_ended.connect(func(_changed: bool):
		_ui_scale_dragging = false
		_apply_ui_scale(slider_tab_quick_scale.value)
	)

	chk_tab_compact = FineToggle.new()
	chk_tab_compact.text = "Compact Tabs"
	chk_tab_compact.focus_mode = Control.FOCUS_NONE
	chk_tab_compact.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["tab_compact_mode"] = on
		_rebuild_tabs_ui()
		_update_top_menus_docking()
		if tab_panel != null:
			tab_panel.update_minimum_size()
			var tp_par := tab_panel.get_parent()
			if tp_par is Container:
				(tp_par as Container).queue_sort()
		call_deferred("_layout_floating_hud")
	)
	v.add_child(chk_tab_compact)

	chk_tab_themed = FineToggle.new()
	chk_tab_themed.text = "Themed Tabs"
	chk_tab_themed.focus_mode = Control.FOCUS_NONE
	chk_tab_themed.toggled.connect(func(on: bool):
		if not _syncing_toolbar:
			set_theme_tabs(on)
	)
	v.add_child(chk_tab_themed)

	chk_tab_hide_single = FineToggle.new()
	chk_tab_hide_single.text = "Hide with One Note"
	chk_tab_hide_single.focus_mode = Control.FOCUS_NONE
	chk_tab_hide_single.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["tab_hide_single"] = on
		_update_single_tab_mode()
		_rebuild_toolbox_layout()
		call_deferred("_layout_floating_hud")
	)
	v.add_child(chk_tab_hide_single)

	chk_tab_show_close = FineToggle.new()
	chk_tab_show_close.text = "Close Buttons"
	chk_tab_show_close.focus_mode = Control.FOCUS_NONE
	chk_tab_show_close.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["tab_show_close_btn"] = on
		_rebuild_tabs_ui()
	)
	v.add_child(chk_tab_show_close)

	chk_tab_show_rename = FineToggle.new()
	chk_tab_show_rename.text = "Rename Buttons"
	chk_tab_show_rename.focus_mode = Control.FOCUS_NONE
	chk_tab_show_rename.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["tab_show_rename_btn"] = on
		_rebuild_tabs_ui()
	)
	v.add_child(chk_tab_show_rename)

	var r_hd := _add_labeled_slider(v, "Hold Before Dragging", 0.10, 0.60, 0.05, 0.25, func(val: float):
		var cl := clampf(snappedf(val, 0.05), 0.10, 0.60)
		workspace_settings["tab_hold_delay"] = cl
		lbl_tab_hold_delay_val.text = "%.2fs" % cl
		if _tab_hold_timer != null:
			_tab_hold_timer.wait_time = cl
	)
	slider_tab_hold_delay = r_hd["slider"]
	lbl_tab_hold_delay_val = r_hd["val"]
	lbl_tab_hold_delay_val.text = "0.25s"

	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 6)
	var b_new := Button.new()
	b_new.text = "New Tab"
	b_new.focus_mode = Control.FOCUS_NONE
	b_new.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_new.pressed.connect(func():
		_hide_all_popups()
		_on_new_tab_pressed()
	)
	act.add_child(b_new)
	var b_co := Button.new()
	b_co.text = "Close Others"
	b_co.focus_mode = Control.FOCUS_NONE
	b_co.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_co.pressed.connect(func():
		_hide_all_popups()
		_close_other_tabs()
	)
	act.add_child(b_co)
	v.add_child(act)

	btn_tab_quick_unsplit = Button.new()
	btn_tab_quick_unsplit.text = "Exit Split View"
	btn_tab_quick_unsplit.focus_mode = Control.FOCUS_NONE
	btn_tab_quick_unsplit.visible = false
	btn_tab_quick_unsplit.pressed.connect(func():
		_exit_split_keep(active_tab_idx)
		_hide_all_popups()
	)
	v.add_child(btn_tab_quick_unsplit)
	canvas_area.add_child(tabbar_settings_popup)


func _on_tabbar_empty_gui_input(ev: InputEvent, allow_scroll: bool) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_open_tabbar_settings_popup(get_global_mouse_position())
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_tabbar_hold_active = true
				_tabbar_hold_pos = get_global_mouse_position()
				if _tabbar_hold_timer != null:
					_tabbar_hold_timer.start()
				if allow_scroll and tab_scroll != null:
					_tab_drag_idx = -2
					_tab_drag_start = _tabbar_hold_pos
					_tab_bar_scroll_start_x = _tab_drag_start.x
					_tab_bar_scroll_start_val = tab_scroll.scroll_horizontal if tabs_at in ["top", "bottom"] else tab_scroll.scroll_vertical
					_tab_bar_scrolling = true
			else:
				if _tabbar_hold_timer != null:
					_tabbar_hold_timer.stop()
				_tabbar_hold_active = false


func _open_tabbar_settings_popup(gpos: Vector2) -> void:
	if tabbar_settings_popup == null:
		_setup_tabbar_settings_popup()
		_style_lazy_popup(tabbar_settings_popup)
	if tabbar_settings_popup == null or canvas_area == null:
		return
	_hide_all_popups()
	_sync_toolbar()
	_even_out_sizes(tabbar_settings_popup)
	_fit_all(tabbar_settings_popup)
	Motion.attach_popup(tabbar_settings_popup)
	Motion.set_origin(tabbar_settings_popup, gpos)
	tabbar_settings_popup.visible = true
	tabbar_settings_popup.reset_size()
	var ps := tabbar_settings_popup.get_combined_minimum_size()
	var lp := gpos - canvas_area.global_position
	var px := clampf(lp.x - ps.x * 0.5, 8.0, maxf(8.0, canvas_area.size.x - ps.x - 8.0))
	tabbar_settings_popup.position = Vector2(px, 8.0)


func _close_other_tabs() -> void:
	if canvases.size() <= 1:
		return
	for i in range(canvases.size() - 1, -1, -1):
		if i == active_tab_idx:
			continue
		if current_mode == ViewMode.SPLIT and (i == split_left_idx or i == split_right_idx):
			continue
		_close_tab(i, true)


func _setup_export_pdf_popup() -> void:
	export_pdf_popup = PanelContainer.new()
	export_pdf_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	export_pdf_popup.visible = false
	export_pdf_popup.add_theme_stylebox_override("panel", _make_hud_style(10, 12, 10))

	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 8)
	ev.custom_minimum_size = Vector2(340, 0)
	export_pdf_popup.add_child(ev)

	var lbl_t := Label.new()
	lbl_t.text = "Export Note as PDF"
	ev.add_child(lbl_t)

	var mode_grid := GridContainer.new()
	mode_grid.columns = 2
	mode_grid.add_theme_constant_override("h_separation", 6)
	mode_grid.add_theme_constant_override("v_separation", 6)
	ev.add_child(mode_grid)
	var mode_labels := ["Auto", "Fit Page", "A4 Pages", "Whole PDF"]
	export_mode_buttons.clear()
	for i in range(EXPORT_PDF_MODES.size()):
		var mb := Button.new()
		mb.text = mode_labels[i]
		mb.focus_mode = Control.FOCUS_NONE
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var m_val: String = EXPORT_PDF_MODES[i]
		mb.tooltip_text = str(EXPORT_PDF_MODE_DESCS.get(m_val, ""))
		mb.pressed.connect(func():
			_export_pdf_mode = m_val
			_sync_export_pdf_buttons()
		)
		mode_grid.add_child(mb)
		export_mode_buttons.append(mb)

	lbl_export_pdf_mode_desc = Label.new()
	lbl_export_pdf_mode_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_export_pdf_mode_desc.modulate = Color(1, 1, 1, 0.7)
	lbl_export_pdf_mode_desc.add_theme_font_size_override("font_size", 11)
	ev.add_child(lbl_export_pdf_mode_desc)

	chk_export_pdf_bg = FineToggle.new()
	chk_export_pdf_bg.text = "Include Paper"
	chk_export_pdf_bg.focus_mode = Control.FOCUS_NONE
	chk_export_pdf_bg.button_pressed = true
	ev.add_child(chk_export_pdf_bg)

	chk_export_pdf_border = FineToggle.new()
	chk_export_pdf_border.text = "Page Margin"
	chk_export_pdf_border.focus_mode = Control.FOCUS_NONE
	chk_export_pdf_border.button_pressed = true
	ev.add_child(chk_export_pdf_border)

	chk_export_pdf_const_w = FineToggle.new()
	chk_export_pdf_const_w.text = "Same Page Width"
	chk_export_pdf_const_w.focus_mode = Control.FOCUS_NONE
	chk_export_pdf_const_w.button_pressed = false
	ev.add_child(chk_export_pdf_const_w)

	chk_export_pdf_annotated = FineToggle.new()
	chk_export_pdf_annotated.text = "Only Pages with Notes"
	chk_export_pdf_annotated.focus_mode = Control.FOCUS_NONE
	chk_export_pdf_annotated.button_pressed = false
	ev.add_child(chk_export_pdf_annotated)

	chk_export_pdf_light = FineToggle.new()
	chk_export_pdf_light.text = "Light Paper"
	chk_export_pdf_light.focus_mode = Control.FOCUS_NONE
	chk_export_pdf_light.button_pressed = true
	ev.add_child(chk_export_pdf_light)

	var pr_row := HBoxContainer.new()
	pr_row.add_theme_constant_override("separation", 6)
	var lbl_pr := Label.new()
	lbl_pr.text = "Pages"
	lbl_pr.custom_minimum_size = Vector2(90, 0)
	pr_row.add_child(lbl_pr)
	edit_export_pdf_range = LineEdit.new()
	edit_export_pdf_range.placeholder_text = "All, or 1-3, 5"
	edit_export_pdf_range.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pr_row.add_child(edit_export_pdf_range)
	ev.add_child(pr_row)

	export_pdf_pad_row = HBoxContainer.new()
	export_pdf_pad_row.add_theme_constant_override("separation", 6)
	var lbl_sp := Label.new()
	lbl_sp.text = "Side Margin"
	lbl_sp.custom_minimum_size = Vector2(90, 0)
	export_pdf_pad_row.add_child(lbl_sp)
	slider_export_pdf_side_pad = FineSlider.new()
	slider_export_pdf_side_pad.min_value = 0.0
	slider_export_pdf_side_pad.max_value = 240.0
	slider_export_pdf_side_pad.step = 4.0
	slider_export_pdf_side_pad.value = 28.0
	slider_export_pdf_side_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider_export_pdf_side_pad.focus_mode = Control.FOCUS_NONE
	export_pdf_pad_row.add_child(UiIcons.make_slider_step_button(slider_export_pdf_side_pad, -1.0))
	export_pdf_pad_row.add_child(slider_export_pdf_side_pad)
	export_pdf_pad_row.add_child(UiIcons.make_slider_step_button(slider_export_pdf_side_pad, 1.0))
	lbl_export_pdf_side_pad_val = Label.new()
	lbl_export_pdf_side_pad_val.text = "28pt"
	lbl_export_pdf_side_pad_val.custom_minimum_size = Vector2(44, 0)
	lbl_export_pdf_side_pad_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	export_pdf_pad_row.add_child(lbl_export_pdf_side_pad_val)
	slider_export_pdf_side_pad.value_changed.connect(func(v: float):
		lbl_export_pdf_side_pad_val.text = "%dpt" % roundi(v)
	)
	ev.add_child(export_pdf_pad_row)

	lbl_export_pdf_status = Label.new()
	lbl_export_pdf_status.text = ""
	lbl_export_pdf_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ev.add_child(lbl_export_pdf_status)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	ev.add_child(btn_row)

	var b_cancel := Button.new()
	b_cancel.text = "Close"
	b_cancel.focus_mode = Control.FOCUS_NONE
	b_cancel.pressed.connect(func():
		export_pdf_popup.visible = false
	)
	btn_row.add_child(b_cancel)

	var b_save := Button.new()
	b_save.text = "Export..."
	b_save.focus_mode = Control.FOCUS_NONE
	b_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_save.pressed.connect(_open_export_pdf_file_dialog)
	btn_row.add_child(b_save)

	canvas_area.add_child(export_pdf_popup)
	_sync_export_pdf_buttons()


func _sync_export_pdf_buttons() -> void:
	for i in range(export_mode_buttons.size()):
		var active: bool = (_export_pdf_mode == EXPORT_PDF_MODES[i])
		_mark_choice(export_mode_buttons[i], active)
	if chk_export_pdf_border != null:
		chk_export_pdf_border.visible = (_export_pdf_mode == "a4")
	var is_exp := (_export_pdf_mode == "pdf_pages_expanded")
	if chk_export_pdf_const_w != null:
		chk_export_pdf_const_w.visible = is_exp
	if export_pdf_pad_row != null:
		export_pdf_pad_row.visible = is_exp
	if lbl_export_pdf_mode_desc != null:
		lbl_export_pdf_mode_desc.text = str(EXPORT_PDF_MODE_DESCS.get(_export_pdf_mode, ""))
	if export_pdf_popup != null and export_pdf_popup.visible:
		export_pdf_popup.reset_size()


func _get_export_pdf_options() -> Dictionary:
	var use_border := (chk_export_pdf_border == null or chk_export_pdf_border.button_pressed)
	return {
		"mode": _export_pdf_mode,
		"include_background": chk_export_pdf_bg.button_pressed if chk_export_pdf_bg != null else true,
		"margin": 28.0 if use_border else 0.0,
		"expanded_constant_width": chk_export_pdf_const_w.button_pressed if chk_export_pdf_const_w != null else false,
		"expanded_side_pad": slider_export_pdf_side_pad.value if slider_export_pdf_side_pad != null else 28.0,
		"annotated_only": chk_export_pdf_annotated.button_pressed if chk_export_pdf_annotated != null else false,
		"force_light_mode": chk_export_pdf_light.button_pressed if chk_export_pdf_light != null else true,
		"page_range": edit_export_pdf_range.text.strip_edges() if edit_export_pdf_range != null else ""
	}


func _open_export_pdf_popup() -> void:
	if export_pdf_popup == null:
		_setup_export_pdf_popup()
		_style_lazy_popup(export_pdf_popup)
	_hide_all_popups()
	if lbl_export_pdf_status != null:
		lbl_export_pdf_status.text = ""
	_sync_export_pdf_buttons()
	if btn_settings != null:
		_position_popup_near(export_pdf_popup, btn_settings)
	else:
		export_pdf_popup.visible = true


var _export_only: Array[NoteImage] = []   # just these pages of the note


func _open_export_pdf_file_dialog(only: Array[NoteImage] = []) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	_export_only = only.duplicate()
	if export_pdf_dialog == null:
		export_pdf_dialog = FileDialog.new()
		export_pdf_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
		export_pdf_dialog.access = FileDialog.ACCESS_FILESYSTEM
		export_pdf_dialog.use_native_dialog = (OS.get_name() in ["Android", "iOS"])
		export_pdf_dialog.filters = PackedStringArray(["*.pdf ; PDF Document"])
		export_pdf_dialog.file_selected.connect(func(path: String):
			var target_path := path if path.to_lower().ends_with(".pdf") else (path + ".pdf")
			var active_c := get_active_canvas()
			if active_c == null:
				return
			var res: Dictionary = await _export_open_pdf(active_c, target_path)
			if bool(res.get("ok", false)):
				if lbl_export_pdf_status != null:
					lbl_export_pdf_status.text = "Exported %d page(s) to %s" % [int(res["pages"]), target_path.get_file()]
			else:
				if lbl_export_pdf_status != null:
					lbl_export_pdf_status.text = "Export failed: %s" % str(res.get("error", "Unknown error"))
		)
		add_child(export_pdf_dialog)
	var raw_name := (c.current_note if not c.current_note.is_empty() else "note")
	if not only.is_empty():
		raw_name += " Page %d" % c.page_no(only[0]) if only.size() == 1 else " Pages"
	var safe_name := raw_name.replace("/", "_").replace("\\", "_").replace(":", "_") + ".pdf"
	var default_name := safe_name
	if OS.get_name() == "iOS":
		var exp_dir := OS.get_user_data_dir().path_join("Exports")
		if not DirAccess.dir_exists_absolute(exp_dir):
			DirAccess.make_dir_recursive_absolute(exp_dir)
		var out_path := exp_dir.path_join(default_name)
		var res: Dictionary = await _export_open_pdf(c, out_path)
		if bool(res.get("ok", false)) and FileAccess.file_exists(out_path):
			if IOSBridge.is_available():
				IOSBridge.share_file(out_path)
			if lbl_export_pdf_status != null:
				lbl_export_pdf_status.text = "Exported %d page(s) to Exports/%s" % [int(res["pages"]), default_name]
		else:
			if lbl_export_pdf_status != null:
				lbl_export_pdf_status.text = "Export failed: %s" % str(res.get("error", "Unknown error"))
		return
	if OS.get_name() == "Web":
		var tmp_path := "user://_export_tmp.pdf"
		var res: Dictionary = await _export_open_pdf(c, tmp_path)
		if bool(res.get("ok", false)) and FileAccess.file_exists(tmp_path):
			var pdf_bytes := FileAccess.get_file_as_bytes(tmp_path)
			DirAccess.remove_absolute(tmp_path)
			JavaScriptBridge.download_buffer(pdf_bytes, default_name, "application/pdf")
			if lbl_export_pdf_status != null:
				lbl_export_pdf_status.text = "Exported %d page(s) (%s)" % [int(res["pages"]), default_name]
		else:
			if lbl_export_pdf_status != null:
				lbl_export_pdf_status.text = "Export failed: %s" % str(res.get("error", "Unknown error"))
		return
	export_pdf_dialog.current_file = default_name
	FileBox.open(export_pdf_dialog, _get_active_theme_def())


func _position_popup_near(popup: Control, anchor_ctrl: Control, settle := true) -> void:
	if popup != null and int(popup.get_meta("_icon_epoch", -1)) != _ui_icon_epoch:
		UiIcons.refresh_tree_icons(popup)
		popup.set_meta("_icon_epoch", _ui_icon_epoch)
	if popup in [toolbar_settings_popup, tabbar_settings_popup, export_pdf_popup, insert_popup]:
		_even_out_sizes(popup)
		_fit_all(popup)
	Motion.attach_popup(popup)
	Motion.set_origin(popup, anchor_ctrl.get_global_rect().get_center())
	popup.visible = true
	popup.reset_size()
	if popup.has_meta("_moved_to"):
		_place_moved(popup)
		return
	var cw := canvas_area.size.x
	var ch := canvas_area.size.y
	var area_origin := canvas_area.global_position
	var ar := anchor_ctrl.get_global_rect()
	ar.position -= area_origin
	# A button inside the toolbar: open beside the whole toolbar, never on top of it.
	var bar := ar
	if floating_toolbox != null and floating_toolbox.visible and floating_toolbox.is_ancestor_of(anchor_ctrl):
		bar = floating_toolbox.get_global_rect()
		bar.position -= area_origin
	var pop_size := popup.get_combined_minimum_size()
	if popup.size.x > pop_size.x:
		pop_size.x = popup.size.x
	if popup.size.y > pop_size.y:
		pop_size.y = popup.size.y

	var px := 8.0
	var py := 8.0
	if toolbox_vertical and floating_toolbox != null and (floating_toolbox.is_ancestor_of(anchor_ctrl) or anchor_ctrl == floating_toolbox):
		px = bar.end.x + 8.0
		if px + pop_size.x > cw - 8.0:
			px = bar.position.x - pop_size.x - 8.0
		py = ar.position.y + (ar.size.y - pop_size.y) * 0.5
	else:
		px = ar.position.x + (ar.size.x - pop_size.x) * 0.5
		py = bar.end.y + 8.0
		if py + pop_size.y > ch - 8.0 and bar.position.y - pop_size.y - 8.0 >= 8.0:
			py = bar.position.y - pop_size.y - 8.0

	px = clampf(px, 8.0, maxf(8.0, cw - pop_size.x - 8.0))
	py = clampf(py, 8.0, maxf(8.0, ch - pop_size.y - 8.0))
	popup.position = Vector2(px, py)
	if settle and popup != pdf_outline_popup:
		# Wrapping text only knows its height after the first layout; shrink to fit then.
		await get_tree().process_frame
		if popup.visible and is_instance_valid(anchor_ctrl) and popup.size.y > popup.get_combined_minimum_size().y + 1.0:
			_position_popup_near(popup, anchor_ctrl, false)


func _toggle_insert_popup() -> void:
	if insert_popup == null:
		_setup_insert_popup()
		_style_lazy_popup(insert_popup)
	if insert_popup.visible:
		_hide_all_popups()
		return
	_hide_all_popups()
	var m := app_mode()
	var show_docs := m != "art"
	if _insert_scan_btn != null:
		_insert_scan_btn.visible = IOSBridge.can_scan()
	if _insert_pdf_btn != null:
		_insert_pdf_btn.visible = show_docs
	if _insert_file_btn != null:
		_insert_file_btn.visible = show_docs
	if _insert_ref_btn != null:
		_insert_ref_btn.visible = (m != "notes")
	insert_popup.reset_size()
	_position_popup_near(insert_popup, btn_insert_plus)


var _over_browser: Control               # lies where the page is, but above the notes browser


# The settings show above the notes browser when it is open. They have to come after it in the tree,
# or it would get the clicks.
func _put_settings_on_top() -> void:
	var home: Control = canvas_area
	if notes_manager != null and notes_manager.visible:
		if _over_browser == null:
			_over_browser = Control.new()
			_over_browser.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_over_browser.z_index = 50
			add_child(_over_browser)
			canvas_area.resized.connect(_fit_over_browser)
		_fit_over_browser()
		move_child(_over_browser, -1)
		home = _over_browser
	if settings_popup.get_parent() != home:
		settings_popup.reparent(home, false)


func _fit_over_browser() -> void:
	_over_browser.global_position = canvas_area.global_position
	_over_browser.size = canvas_area.size


func _toggle_settings_popup() -> void:
	if settings_popup == null:
		_setup_settings_popup()
		_style_lazy_popup(settings_popup)
	if webdav_sync == null:
		_start_webdav()
	if settings_popup.visible:
		_hide_all_popups()
		return
	_hide_all_popups()
	_put_settings_on_top()
	# Its controls are only synced while it is showing, so show it first.
	settings_popup.visible = true
	_apply_mode_to_settings()
	_sync_toolbar()
	if _settings_search.text != "":
		_settings_search.text = ""
		_on_settings_search("")
	_clamp_settings_popup_size()
	_position_popup_near(settings_popup, btn_settings)
	_keep_settings_inside()
	_settings_pages.measure()


func _on_dashed_button_pressed() -> void:
	var c := get_active_canvas()
	if c == null:
		return
	if not c.selected_strokes.is_empty():
		c.toggle_selected_dashed()
	else:
		c.line_dashed = not c.line_dashed
		c._refresh()
		_sync_toolbar()


func _on_tool_button_pressed(tool_type: InkCanvas.Tool, anchor_btn: Button, has_popup: bool) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var was_group_sel := (_active_toolbar_group_id != "")
	_active_toolbar_group_id = ""
	var was_preset_sel := (_active_tool_preset_id != "")
	if was_preset_sel:
		_exit_tool_preset_mode(c)
	var mk := _tool_enum_to_preset_kind(tool_type)
	if not mk.is_empty():
		_last_used_preset_by_kind[mk] = ""
	if not was_group_sel and not was_preset_sel and c.current_tool == tool_type and has_popup:
		_toggle_tool_popup(tool_type, anchor_btn)
	else:
		_hide_all_popups()
		c._set_tool(tool_type)
		_sync_toolbar()


func _populate_popup_group_row(gid: String) -> void:
	for ch in tool_popup.group_row.get_children():
		tool_popup.group_row.remove_child(ch)
		ch.queue_free()
	var c := get_active_canvas()
	var grp := _get_toolbar_group(gid)
	var tools: Array = grp.get("tools", [])
	var act := str(grp.get("active", ""))
	if tools.is_empty():
		var b_eg := Button.new()
		b_eg.text = "Edit Group..."
		b_eg.focus_mode = Control.FOCUS_NONE
		b_eg.pressed.connect(func():
			_hide_all_popups()
			_tb_editing_group_id = gid
			_set_toolbar_edit_mode(true)
		)
		tool_popup.group_row.add_child(b_eg)
		return
	var pal := _get_active_theme_def()
	var acc: Color = pal.get("accent", Color(0.42, 0.68, 1.0))
	var rad := int(pal.get("btn_radius", 6))
	for tv in tools:
		var tid := str(tv)
		var tb := Button.new()
		UiIcons.apply_button_icon(tb, _get_tool_id_icon(c, tid), 18.0)
		tb.custom_minimum_size = Vector2(36, 30)
		tb.focus_mode = Control.FOCUS_NONE
		tb.tooltip_text = _get_tool_id_label(tid)
		if tid == act:
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			sb.bg_color = Color(acc.r, acc.g, acc.b, 0.28)
			sb.border_color = acc
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(rad)
			tb.add_theme_stylebox_override("normal", sb)
			tb.add_theme_stylebox_override("hover", sb)
			tb.add_theme_stylebox_override("pressed", sb)
			tb.modulate = Color(1.25, 1.25, 1.25)
		else:
			tb.modulate = Color(1, 1, 1, 0.72)
		tb.pressed.connect(func():
			var ac := get_active_canvas()
			if ac == null:
				return
			var g := _get_toolbar_group(gid)
			var prev_tid := str(g.get("active", ""))
			g["active"] = tid
			if not _active_tool_preset_id.is_empty():
				_exit_tool_preset_mode(ac)
			_active_toolbar_group_id = gid
			_activate_tool_id(ac, tid)
			_save_workspace()
			_sync_toolbar()
			if tid != prev_tid:
				_hide_all_popups()
			else:
				var anchor: Button = toolbar_group_buttons.get(gid, null)
				if anchor != null:
					_open_toolbar_group_popup(gid, anchor, true)
		)
		tool_popup.group_row.add_child(tb)


func _on_toolbar_group_pressed(gid: String) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var grp := _get_toolbar_group(gid)
	var gb: Button = toolbar_group_buttons.get(gid, null)
	if gb == null:
		return
	var tools: Array = grp.get("tools", [])
	if tools.is_empty():
		_open_toolbar_group_popup(gid, gb, false)
		return
	var act_tid := str(grp.get("active", ""))
	if _is_toolbar_group_selected(c, gid):
		_open_toolbar_group_popup(gid, gb, false)
	else:
		_hide_all_popups()
		if not _active_tool_preset_id.is_empty():
			_exit_tool_preset_mode(c)
		_active_toolbar_group_id = gid
		_activate_tool_id(c, act_tid)
		_sync_toolbar()


func _ensure_tool_popup() -> void:
	if tool_popup != null:
		return
	_setup_tool_popup()
	_style_lazy_popup(tool_popup)


func _open_toolbar_group_popup(gid: String, anchor_btn: Button, force_open: bool = false) -> void:
	_ensure_tool_popup()
	if not force_open and tool_popup.visible and _popup_mode == "group" and _popup_group_id == gid:
		_hide_all_popups()
		return
	var c := get_active_canvas()
	if c == null:
		return
	var grp := _get_toolbar_group(gid)
	var act_tid := str(grp.get("active", ""))
	var ct := _get_tool_id_canvas_tool(act_tid)
	tool_popup.set_pinned(false)
	_hide_all_popups()
	_popup_mode = "group"
	_popup_group_id = gid
	_popup_anchor_btn = anchor_btn
	tool_popup.group_row.visible = true
	_populate_popup_group_row(gid)
	var kind := _tool_panel_kind(ct as InkCanvas.Tool) if ct != -1 and ct != InkCanvas.Tool.SCREENSHOT and ct != InkCanvas.Tool.VERTICAL_SPACE else ""
	_show_tool_in_panel(kind if kind != "" else "group")
	if kind == "":
		tool_popup._title.text = _get_tool_id_label(act_tid) if not act_tid.is_empty() else str(grp.get("name", "Group"))
	_position_popup_near(tool_popup, anchor_btn)


func _get_effective_main_select_submode() -> String:
	var sep_rect := bool(workspace_settings.get("separate_rect_select_btn", false))
	var sep_vs := bool(workspace_settings.get("separate_vspace_btn", false))
	if _select_main_submode == "vspace" and not sep_vs:
		return "vspace"
	if _select_main_submode == "rect" and not sep_rect:
		return "rect"
	return "lasso"


func _is_main_select_active(c: InkCanvas) -> bool:
	var sep_rect := bool(workspace_settings.get("separate_rect_select_btn", false))
	var sep_vs := bool(workspace_settings.get("separate_vspace_btn", false))
	if c.current_tool == InkCanvas.Tool.VERTICAL_SPACE:
		return not sep_vs
	if c.current_tool == InkCanvas.Tool.LASSO_SELECT:
		if sep_rect:
			return not c.selection_rect_mode
		return true
	return false


func _on_select_main_pressed() -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var was_group_sel := (_active_toolbar_group_id != "" or _active_tool_preset_id != "")
	_active_toolbar_group_id = ""
	if not _active_tool_preset_id.is_empty():
		_exit_tool_preset_mode(c)
	_last_used_preset_by_kind["select"] = ""
	if not was_group_sel and _is_main_select_active(c):
		_toggle_tool_popup(InkCanvas.Tool.LASSO_SELECT, btn_select)
	else:
		_hide_all_popups()
		var eff := _get_effective_main_select_submode()
		if eff == "vspace":
			c._set_tool(InkCanvas.Tool.VERTICAL_SPACE)
		elif eff == "rect":
			workspace_settings["selection_rect_mode"] = true
			_apply_global_setting("selection_rect_mode", true)
			c._set_tool(InkCanvas.Tool.LASSO_SELECT)
		else:
			workspace_settings["selection_rect_mode"] = false
			_apply_global_setting("selection_rect_mode", false)
			c._set_tool(InkCanvas.Tool.LASSO_SELECT)
		_sync_toolbar()


func _on_rect_select_pressed() -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var was_group_sel := (_active_toolbar_group_id != "" or _active_tool_preset_id != "")
	_active_toolbar_group_id = ""
	if not _active_tool_preset_id.is_empty():
		_exit_tool_preset_mode(c)
	_last_used_preset_by_kind["select"] = ""
	if not was_group_sel and c.current_tool == InkCanvas.Tool.LASSO_SELECT and c.selection_rect_mode:
		_toggle_tool_popup(InkCanvas.Tool.LASSO_SELECT, btn_rect_select)
	else:
		_hide_all_popups()
		workspace_settings["selection_rect_mode"] = true
		_apply_global_setting("selection_rect_mode", true)
		c._set_tool(InkCanvas.Tool.LASSO_SELECT)
		_sync_toolbar()


func _on_vspace_pressed() -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var was_group_sel := (_active_toolbar_group_id != "" or _active_tool_preset_id != "")
	_active_toolbar_group_id = ""
	if not _active_tool_preset_id.is_empty():
		_exit_tool_preset_mode(c)
	if not was_group_sel and c.current_tool == InkCanvas.Tool.VERTICAL_SPACE:
		_toggle_tool_popup(InkCanvas.Tool.LASSO_SELECT, btn_vspace)
	else:
		_hide_all_popups()
		c._set_tool(InkCanvas.Tool.VERTICAL_SPACE)
		_sync_toolbar()


func _select_subtool(mode: String) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var prev_mode := "lasso"
	if c.current_tool == InkCanvas.Tool.VERTICAL_SPACE:
		prev_mode = "vspace"
	elif c.current_tool == InkCanvas.Tool.LASSO_SELECT and bool(workspace_settings.get("selection_rect_mode", false)):
		prev_mode = "rect"
	if mode == "vspace":
		if not bool(workspace_settings.get("separate_vspace_btn", false)):
			_select_main_submode = "vspace"
		c._set_tool(InkCanvas.Tool.VERTICAL_SPACE)
	elif mode == "rect":
		if not bool(workspace_settings.get("separate_rect_select_btn", false)):
			_select_main_submode = "rect"
		workspace_settings["selection_rect_mode"] = true
		_apply_global_setting("selection_rect_mode", true)
		c._set_tool(InkCanvas.Tool.LASSO_SELECT)
	else:
		_select_main_submode = "lasso"
		workspace_settings["selection_rect_mode"] = false
		_apply_global_setting("selection_rect_mode", false)
		c._set_tool(InkCanvas.Tool.LASSO_SELECT)
	workspace_settings["select_main_submode"] = _select_main_submode
	if mode != prev_mode:
		_hide_all_popups()
	_sync_toolbar()


func _toggle_separate_selection_tool(which: String) -> void:
	var key := "separate_rect_select_btn" if which == "rect" else "separate_vspace_btn"
	var item_id := "rect_select" if which == "rect" else "vspace"
	var next_on := not bool(workspace_settings.get(key, false))
	workspace_settings[key] = next_on
	var items := _get_toolbar_items()
	if next_on:
		if not items.has(item_id):
			var sel_pos := items.find("select")
			if sel_pos != -1:
				items.insert(sel_pos + 1, item_id)
			else:
				items.append(item_id)
	else:
		items.erase(item_id)
	workspace_settings["toolbar_items"] = items
	if next_on and _select_main_submode == which:
		_select_main_submode = "lasso"
	workspace_settings["select_main_submode"] = _select_main_submode
	_rebuild_toolbox_layout()
	if _toolbar_edit_mode:
		_rebuild_toolbar_edit_panel()
	_sync_toolbar()
	_save_workspace()


func _get_shape_slot_modes() -> Array:
	var raw: Variant = workspace_settings.get("shape_slot_modes", ["line"])
	var out: Array = []
	if raw is Array:
		for m in raw:
			var ms := str(m)
			if SHAPE_MODE_ORDER.has(ms):
				out.append(ms)
	if out.is_empty():
		out = ["line"]
	return out


func _ensure_shape_slot_buttons() -> void:
	var slots := _get_shape_slot_modes()
	var want := slots.size()
	if shape_slot_buttons.is_empty() and btn_line != null:
		shape_slot_buttons = [btn_line]
	var s_tb := _get_effective_toolbar_scale()
	var tool_icon_px := clampf(roundf(20.0 * s_tb), 10.0, 64.0)
	var tool_btn_sz := Vector2(maxf(18.0, roundf(36.0 * s_tb)), maxf(18.0, roundf(36.0 * s_tb)))
	while shape_slot_buttons.size() < want:
		var idx := shape_slot_buttons.size()
		var sb := Button.new()
		UiIcons.apply_button_icon(sb, str(SHAPE_MODE_ICONS.get(str(slots[idx]), "shape_rect")), tool_icon_px)
		sb.custom_minimum_size = tool_btn_sz
		sb.focus_mode = Control.FOCUS_NONE
		sb.pressed.connect(func(): _on_shape_slot_pressed(idx, sb))
		shape_slot_buttons.append(sb)
	while shape_slot_buttons.size() > want and shape_slot_buttons.size() > 1:
		var extra: Button = shape_slot_buttons.pop_back()
		_detach_node(extra)
		extra.queue_free()


func _on_shape_slot_pressed(slot_idx: int, anchor_btn: Button) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var was_group_sel := (_active_toolbar_group_id != "" or _active_tool_preset_id != "")
	_active_toolbar_group_id = ""
	if not _active_tool_preset_id.is_empty():
		_exit_tool_preset_mode(c)
	_last_used_preset_by_kind["shape"] = ""
	var slots := _get_shape_slot_modes()
	var sidx := clampi(slot_idx, 0, slots.size() - 1)
	var mode_k := str(slots[sidx])
	if not was_group_sel and c.current_tool == InkCanvas.Tool.LINE and _active_shape_slot == sidx:
		_toggle_tool_popup(InkCanvas.Tool.LINE, anchor_btn)
	else:
		_hide_all_popups()
		_active_shape_slot = sidx
		c.line_shape_mode = mode_k
		c._set_tool(InkCanvas.Tool.LINE)
		_sync_toolbar()


# What the tool draws with the settings as they are now, on the note's own paper.
func _sync_sample_defaults(c: InkCanvas) -> void:
	PresetsPanel.min_pressure = c.min_pressure_scale
	PresetsPanel.pressure_on = c.use_pressure
	PresetsPanel.dash_scale = c.dash_length_scale
	PresetsPanel.gap_scale = c.dash_gap_scale


func _sample_paper(c: InkCanvas) -> Color:
	var p := Color(c.paper_color, 1.0)
	return InkCanvas.dark_adapt_color(p) if c.dark_mode and p.get_luminance() > 0.45 else p


const TOOL_TITLES := {"pen": "Pen", "highlighter": "Highlighter", "hull_highlighter": "Area Highlighter", "eraser": "Eraser", "lasso_eraser": "Area Eraser", "select": "Selection", "text": "Text"}


func _tool_panel_kind(tool_type: InkCanvas.Tool) -> String:
	if tool_type == InkCanvas.Tool.LASSO_ERASER:
		return "lasso_eraser"
	if tool_type == InkCanvas.Tool.VERTICAL_SPACE:
		return "select"
	return _tool_enum_to_preset_kind(tool_type)


# Fills the tool window for the tool as it is now.
func _show_tool_in_panel(kind: String) -> void:
	var c := get_active_canvas()
	var pr: Variant = _find_tool_preset(_active_tool_preset_id)
	tool_popup.preset_id = _active_tool_preset_id if pr is Dictionary else ""
	_feed_tool_panel(c)
	var title := str(TOOL_TITLES.get(kind, SHAPE_MODE_NAMES.get(c.line_shape_mode, "Shape")))
	if pr is Dictionary:
		title = str(pr.get("name", "Preset"))
	elif kind == "size":
		title = "Size %d" % (_popup_preset_idx + 1)
	tool_popup.show_tool(kind, title)
	tool_popup.refit()
	tool_popup.set_meta("shown", _tool_panel_key(c))


func _tool_panel_key(c: InkCanvas) -> String:
	return "%d %s %s %s" % [c.current_tool, _active_tool_preset_id, c.line_shape_mode, _active_toolbar_group_id]


# The tallest a window can be without covering the toolbar.
func _room_beside_toolbar() -> float:
	var h := canvas_area.size.y
	if floating_toolbox == null or not floating_toolbox.visible or toolbox_vertical:
		return h - 16.0
	var bar := floating_toolbox.get_global_rect()
	var top := bar.position.y - canvas_area.global_position.y
	return clampf(maxf(top, h - top - bar.size.y) - 16.0, 100.0, h - 16.0)


func _feed_tool_panel(c: InkCanvas) -> void:
	tool_popup.pal = _get_active_theme_def()
	tool_popup.app_mode = app_mode()
	tool_popup.canvas = c
	tool_popup.room = _room_beside_toolbar()
	tool_popup.paper = _sample_paper(c)
	tool_popup.dark = c.dark_mode
	tool_popup.swatches = palette_colors.map(func(col: Color) -> String: return col.to_html(false))
	tool_popup.size_spec = _get_tool_size_spec(c)
	tool_popup.recent = workspace_settings.get("recent_colors", [])
	tool_popup.recent_pens = workspace_settings.get("recent_pens", [])
	tool_popup.loved_pens = workspace_settings.get("loved_pens", [])
	tool_popup.simple = bool(workspace_settings.get("simple_tools", false))
	tool_popup.my_shape = str(workspace_settings.get("brush_shape", ""))
	tool_popup.notes_tag_pens = _notes_tag_pens()
	tool_popup.pen_names = (workspace_settings.get("pen_names", {}) as Dictionary).duplicate()
	tool_popup.style_overrides = (workspace_settings.get("style_overrides", {}) as Dictionary).duplicate(true)
	tool_popup.pen_tags = _all_user_tags().duplicate(true)
	tool_popup.cat_tag_added = (workspace_settings.get("cat_tag_added", {}) as Dictionary).duplicate(true)
	tool_popup.cat_tag_removed = (workspace_settings.get("cat_tag_removed", {}) as Dictionary).duplicate(true)
	tool_popup.dirty_pen_keys = _dirty_pen_edits.keys()
	tool_popup.own_pens = _get_tool_presets().filter(func(p: Variant) -> bool: return p is Dictionary and p.get("tool_kind", "") == "pen" and p.get("settings") is Dictionary) \
		.map(func(p: Dictionary) -> Array: return [str(p.get("id", "")), str(p.get("name", "")), p["settings"]])
	tool_popup.size_value = _get_current_tool_size(c)
	tool_popup.slot_count = _get_shape_slot_modes().size()
	tool_popup.separate = {"rect": bool(workspace_settings.get("separate_rect_select_btn", false)), "vspace": bool(workspace_settings.get("separate_vspace_btn", false))}
	_sync_sample_defaults(c)


# Keeps the open window in step with the canvas. Pinned, it also follows the tool.
func _sync_tool_panel() -> void:
	if tool_popup == null or not tool_popup.visible:
		return
	var c := get_active_canvas()
	if c == null:
		return
	if tool_popup.pinned and str(tool_popup.get_meta("shown", "")) != _tool_panel_key(c):
		var kind := _tool_panel_kind(c.current_tool)
		if kind != "":
			_popup_mode = "tool"
			_popup_tool = c.current_tool
			tool_popup.group_row.visible = false
			_show_tool_in_panel(kind)
		return
	_feed_tool_panel(c)
	tool_popup.sync()


# One setting changed in the tool window.
func _on_tool_setting(key: String, v: Variant) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	if key == "_size":
		if _popup_mode == "preset":
			var presets := _get_active_presets(c)
			if _popup_preset_idx >= 0 and _popup_preset_idx < presets.size():
				presets[_popup_preset_idx] = v
		if _get_active_preset_group(c) == "pen" and (_popup_mode != "preset" or _popup_preset_idx == int(_active_preset_indices.get("pen", -1))):
			c.saved_pen_preset_size = v
		_set_current_tool_size(c, v)
		c._refresh()
	elif key == "_color":
		if c._is_highlighter_tool():
			c.highlighter_color_index = c.color_index_for_preset(str(v), c.highlighter_color_index, true)
		else:
			c.color_index = c.color_index_for_preset(str(v), c.color_index, false)
	elif key == "_style":
		var st: Dictionary = PenDynamics.STYLES[int(v)]
		# Pens that are on the list already stay where they are, so nothing jumps under the finger.
		var used: Array = workspace_settings.get("recent_pens", [])
		if not used.has(st["name"]):
			workspace_settings["recent_pens"] = ([st["name"]] + used).slice(0, 16)
			tool_popup.recent_pens = workspace_settings["recent_pens"]
		_set_current_tool_size(c, float(st["brush_size"]))
		var was := PenDynamics.style_of(c)
		if st.has("smoothing"):
			_store_tool_setting(c, "smoothing", st["smoothing"])
		elif was >= 0 and PenDynamics.STYLES[was].has("smoothing"):
			_store_tool_setting(c, "smoothing", 0.35)
		if st.has("fill_opacity"):
			_store_tool_setting(c, "fill_opacity", st["fill_opacity"])
		for k: String in STYLE_KEYS:
			_store_tool_setting(c, k, st.get(k, STYLE_KEYS[k]))
	else:
		_store_tool_setting(c, key, v)
		if key == "end_catchup_strength":
			_store_tool_setting(c, "stroke_end_catchup", float(v) > 0.01)
	if key != "_style" and key != "_color" and c.current_tool == InkCanvas.Tool.PEN:
		_sync_dirty_pen_state(c)
	_tool_settings_dirty = true
	_sync_toolbar()


const InkBrush := preload("res://ink_brush.gd")


func _use_pressure_points(v: Variant) -> void:
	var c := InkBrush.Curves.tidy(v)
	if not c.is_empty():
		PenDynamics.own_points = c


# What a pen style sets, and what it is without one.
const STYLE_KEYS := {
	"width_dynamics_mode": 0, "width_dynamics_strength": 1.0, "nib_angle_deg": 45.0, "pressure_curve_mode": 0,
	"stroke_taper_mode": 0, "stroke_taper_strength": 1.0, "stroke_taper_length": 1.0, "width_response": 0.5,
	"ink_effect": 0, "ink_strength": 1.0, "ink_length": 300.0, "ink_color2": "light", "pen_look": {},
	"line_dashed": false, "pen_fill_enabled": false,
}


# A preset in use keeps its settings to itself; everything else is the tool's own.
func _store_tool_setting(c: InkCanvas, key: String, v: Variant) -> void:
	var in_preset := false
	if _active_tool_preset_id != "":
		in_preset = (_build_preset_dict_from_canvas(c).get("settings", {}) as Dictionary).has(key)
	if key == "line_dashed":
		c.line_dashed = bool(v)
		c._refresh()
		return
	if not in_preset:
		workspace_settings[key] = v
	_apply_global_setting(key, v)


func _on_tool_panel_action(id: String) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var arg := id.get_slice(":", 1)
	match id.get_slice(":", 0):
		"menu": _open_tool_menu()
		"save_preset": _save_preset_and_show()
		"size_remove": _on_size_preset_remove_pressed()
		"size_add": _on_add_size_preset_pressed()
		"size_done": _hide_all_popups()
		"mode":
			workspace_settings["simple_tools"] = not bool(workspace_settings.get("simple_tools", false))
			_save_workspace()
			_show_tool_in_panel(tool_popup.kind)
		"take_shape": _pick_brush_shape()
		"import_paper": _import_texture("paper")
		"import_tip": _import_texture("tip")
		"own_texture": _open_texture_menu(arg)
		"paste_pen": _paste_pen()
		"shelf":
			_hide_all_popups()
			_open_tool_window("brushes")
			_tool_windows["brushes"]._open_tag(arg)
		"curves":
			workspace_settings["own_curves"] = InkBrush.Curves.own.duplicate(true)
			_save_aids_later()
		"update_pen":
			var upd_id := id.substr(11)
			_on_preset_action(upd_id, "update", null)
			_dirty_pen_edits.erase("o:" + upd_id)
			if _active_pen_key == "o:" + upd_id:
				_dirty_pen_edits.erase(_active_pen_key)
			_feed_tool_panel(c)
			for p: Array in tool_popup.own_pens:
				if p[0] == upd_id:
					tool_popup._take_origin(p[2], p[1], p[0])
			tool_popup.sync()
			if _tool_windows.has("brushes") and _tool_windows["brushes"].visible:
				_tool_windows["brushes"].sync()
			_assist.notify_user("Pen Saved")
		"recent":
			var last: Array = (workspace_settings.get("recent_colors", []) as Array).filter(func(h: Variant) -> bool: return str(h) != arg)
			last.push_front(arg)
			workspace_settings["recent_colors"] = last.slice(0, 12)
			tool_popup.recent = workspace_settings["recent_colors"]
			_save_aids_later()
			tool_popup.sync()
		"love_pen":
			var loved: Array = (workspace_settings.get("loved_pens", []) as Array).duplicate()
			if loved.has(arg):
				loved.erase(arg)
			else:
				loved.push_front(arg)
			workspace_settings["loved_pens"] = loved
			tool_popup.loved_pens = loved
			_save_aids_later()
			tool_popup.go_to(str(tool_popup._tab["pen"]))
		"add_color":
			var hex := c._safe_color(c.highlighter_color_index if c._is_highlighter_tool() else c.color_index).to_html(false)
			if palette_colors.any(func(p: Color) -> bool: return p.to_html(false) == hex):
				_assist.notify_user("Already in the palette")
			else:
				palette_colors.append(Color.html(hex))
				_sync_palette_to_canvases()
				_rebuild_color_buttons(true)
				c.set_active_color_index(palette_colors.size() - 1)
				_sync_toolbar()
				_save_workspace()
		"own_pen":
			_activate_pen_key("o:" + id.substr(8))
		"activate_pen":
			_activate_pen_key(id.substr(13))
			if tool_popup != null and tool_popup.visible:
				_feed_tool_panel(c)
				tool_popup.sync()
		"revert_pen":
			_revert_pen_key(id.substr(11))
		"pen_override":
			_override_pen_key(id.substr(13))
		"pen_save_new":
			var psn_payload := id.substr(13)
			var psn_sep := psn_payload.find("|")
			if psn_sep >= 0:
				_save_pen_as_new(psn_payload.left(psn_sep), psn_payload.substr(psn_sep + 1))
			else:
				_save_pen_as_new(psn_payload, "")
		"rename_pen":
			var rp_payload := id.substr(11)
			var rp_sep := rp_payload.find("|")
			if rp_sep >= 0:
				_rename_pen(rp_payload.left(rp_sep), rp_payload.substr(rp_sep + 1))
		"pen_tag_add":
			var pta_payload := id.substr(12)
			var pta_sep := pta_payload.find("|")
			if pta_sep >= 0:
				_pen_tag_add(pta_payload.left(pta_sep), pta_payload.substr(pta_sep + 1))
		"pen_tag_remove":
			var ptr_payload := id.substr(15)
			var ptr_sep := ptr_payload.find("|")
			if ptr_sep >= 0:
				_pen_tag_remove(ptr_payload.left(ptr_sep), ptr_payload.substr(ptr_sep + 1))
		"pen_tag_new":
			var ptn_payload := id.substr(12)
			var ptn_sep := ptn_payload.find("|")
			if ptn_sep >= 0:
				var ptn_key := ptn_payload.left(ptn_sep)
				var ptn_name := ptn_payload.substr(ptn_sep + 1).strip_edges()
				if ptn_name != "":
					var new_tid := _pen_tag_create(ptn_name, [ptn_key] if ptn_key != "" else [])
					if ptn_key == "" and tool_popup != null:
						tool_popup._cat = new_tid
						_feed_tool_panel(c)
						tool_popup._build()
						tool_popup.refit()
		"notes_tag_replace":
			var payload := id.substr(18)
			var sep := payload.find("|")
			if sep >= 0:
				var slot_idx := int(payload.left(sep))
				var new_key := payload.substr(sep + 1)
				var pens := _notes_tag_pens()
				if slot_idx >= 0 and slot_idx < pens.size() and new_key != "":
					var existing := pens.find(new_key)
					if existing >= 0 and existing != slot_idx:
						var old_key: String = str(pens[slot_idx])
						pens[slot_idx] = new_key
						pens[existing] = old_key
					else:
						pens[slot_idx] = new_key
					_set_notes_tag_pens(pens)
					_activate_pen_key(new_key)
					tool_popup._notes_swap_idx = -1
					tool_popup._build()
					tool_popup.refit()
		"notes_tag_add":
			var add_key := id.substr(14)
			if add_key != "":
				var pens := _notes_tag_pens()
				if not pens.has(add_key):
					pens.append(add_key)
				_set_notes_tag_pens(pens)
				_activate_pen_key(add_key)
				tool_popup._notes_swap_idx = -1
				tool_popup._build()
				tool_popup.refit()
		"notes_tag_remove":
			var rem_idx := int(id.substr(17))
			var pens := _notes_tag_pens()
			if rem_idx >= 0 and rem_idx < pens.size() and pens.size() > 1:
				pens.remove_at(rem_idx)
				_set_notes_tag_pens(pens)
			tool_popup._notes_swap_idx = -1
			tool_popup._build()
			tool_popup.refit()
		"notes_tag_replace_current":
			if c == null:
				return
			var rc_idx := int(id.substr(26))
			var pens := _notes_tag_pens()
			var old_key := str(pens[rc_idx]) if rc_idx >= 0 and rc_idx < pens.size() else ""
			var prev_active := _current_active_pen_key(c)
			var pr := _build_preset_dict_from_canvas(c)
			if pr.is_empty():
				return
			var final_name := ""
			var pid := ""
			var new_key := ""
			var arr := _get_tool_presets().duplicate()
			if old_key.begins_with("o:"):
				var existing_pid := old_key.substr(2)
				var found_i := arr.find_custom(func(p: Variant) -> bool: return p is Dictionary and str(p.get("id", "")) == existing_pid)
				if found_i >= 0:
					var old_pd: Dictionary = arr[found_i]
					final_name = str(old_pd.get("name", "Pen"))
					pr["id"] = existing_pid
					pr["name"] = final_name
					arr[found_i] = pr
					workspace_settings["tool_presets"] = arr
					pid = existing_pid
					new_key = old_key
			if new_key == "":
				var base_name := _pen_display_name(prev_active) if prev_active != "" else (str(tool_popup._origin_name).strip_edges() if tool_popup != null else "")
				if base_name != "":
					base_name = base_name.trim_suffix(" (Custom)") + " (Custom)"
				else:
					base_name = _preset_name_for(pr)
				var existing_names: Array[String] = []
				for ep: Variant in arr:
					if ep is Dictionary:
						existing_names.append(str((ep as Dictionary).get("name", "")))
				final_name = base_name
				var suffix := 2
				while existing_names.has(final_name):
					final_name = "%s %d" % [base_name, suffix]
					suffix += 1
				pr["name"] = final_name
				arr.append(pr)
				workspace_settings["tool_presets"] = arr
				pid = str(pr["id"])
				new_key = "o:" + pid
				if rc_idx >= 0 and rc_idx < pens.size():
					pens[rc_idx] = new_key
				else:
					pens.append(new_key)
				_set_notes_tag_pens(pens)
			_dirty_pen_edits.erase(old_key)
			_dirty_pen_edits.erase(prev_active)
			_dirty_pen_edits.erase(new_key)
			_active_pen_key = new_key
			_feed_tool_panel(c)
			tool_popup._style_was = -1
			tool_popup._take_origin(pr["settings"], final_name, pid)
			tool_popup._notes_swap_idx = -1
			tool_popup._build()
			tool_popup.refit()
			if _tool_windows.has("brushes") and _tool_windows["brushes"].visible:
				_tool_windows["brushes"].sync()
			_save_workspace()
			if _assist != null:
				_assist.notify_user("Replaced with " + final_name)
		"shape": _set_shape_mode(c, arg)
		"tool": toggle_tool_window(arg)
		"eraser_on":
			_need_settings()._set_tune("eraser_on_page", float(arg))
			_settings_pages.sync()
			c.overlay.queue_redraw()
		"slot_add": _add_shape_slot()
		"slot_remove": _remove_shape_slot()
		"subtool": _select_subtool(arg)
		"separate": _toggle_separate_selection_tool(arg)
		"match_grid": _on_tool_setting("coord_tick_step", clampf(roundf(c.grid_spacing / 2.0) * 2.0, 12.0, 120.0))


# The "..." of the tool window opens beside the window, which stays visible where it fits.
func _open_tool_menu() -> void:
	var anchor: Rect2 = tool_popup._btn_more.get_global_rect()
	if tool_popup.preset_id != "":
		_open_preset_menu(tool_popup.preset_id, anchor, tool_popup)
		return
	var room := _sheet_fits_beside(tool_popup)
	if not room and not tool_popup.pinned:
		_hide_all_popups()
	var items: Array = []
	if tool_popup.kind == "pen" and tool_popup._origin_own != "" and tool_popup._any_change():
		items.append(["save_changes", "check", "Save Changes"])
	items.append(["save", "star", "Save as New Preset" if tool_popup._origin_own != "" else "Save as Preset"])
	if tool_popup._any_change():
		items.append(["revert", "rotate_ccw", "Revert to Original"])
	if tool_popup.kind == "pen" and app_mode() != "notes":
		items += [[], ["copy_pen", "copy", "Copy Pen as Text"], ["paste_pen", "paste", "Paste Pen"]]
	items += [[], ["reset", "undo", "Reset Settings"]]
	var s := PopupSheet.open(canvas_area, anchor, _get_active_theme_def(), items, [], "", "", tool_popup if room else null)
	s.chosen.connect(func(a: String):
		match a:
			"save_changes": _on_tool_panel_action("update_pen:" + tool_popup._origin_own)
			"save": _save_preset_and_show()
			"revert":
				var ac := get_active_canvas()
				if ac != null and ac.current_tool == InkCanvas.Tool.PEN:
					_revert_pen_key(_current_active_pen_key(ac))
				elif not tool_popup._origin.is_empty():
					_restore_pen(tool_popup._origin)
			"copy_pen": _copy_pen()
			"paste_pen": _paste_pen()
			"reset": _reset_tool_settings()
	)


const PEN_TEXT := "InkPen:"


# A pen as a line of text, to send to someone.
func _copy_pen() -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var st: Dictionary = _build_preset_dict_from_canvas(c)["settings"].duplicate(true)
	for k in ["color_index", "color_hex"]:
		st.erase(k)
	var own := InkBrush.Own.used_by(c.pen_look)
	if not own.is_empty():
		st["_textures"] = InkBrush.Own.packed(own)
	DisplayServer.clipboard_set(PEN_TEXT + Marshalls.raw_to_base64(JSON.stringify(st).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)))
	_assist.notify_user("Pen Copied")


func _paste_pen() -> void:
	var c := get_active_canvas()
	var t := DisplayServer.clipboard_get().strip_edges()
	var st: Variant = null
	if t.begins_with(PEN_TEXT) and t.length() < 1500000:
		var raw := PDFImporter.unpack(Marshalls.base64_to_raw(t.substr(PEN_TEXT.length())), 4000000)
		st = JSON.parse_string(raw.get_string_from_utf8())
	if c == null or not st is Dictionary:
		_assist.notify_user("No pen in the clipboard")
		return
	InkBrush.Own.take_in(st.get("_textures"), true)
	_use_pen_settings(c, st)


# Takes over every setting of a pen apart from its color.
func _use_pen_settings(c: InkCanvas, st: Dictionary) -> void:
	var known: Dictionary = _build_preset_dict_from_canvas(c)["settings"]
	for k: String in known:
		if k in ["color_index", "color_hex", "pressure_points"] or not (st.has(k) or STYLE_KEYS.has(k)):
			continue
		var v: Variant = st.get(k, STYLE_KEYS.get(k))
		if typeof(v) != typeof(known[k]) and not (v is float and known[k] is int or v is int and known[k] is float):
			continue
		if k == "brush_size":
			_set_current_tool_size(c, clampf(float(v), 0.2, 100.0))
		else:
			_store_tool_setting(c, k, int(v) if known[k] is int else v)
	if int(st.get("pressure_curve_mode", 0)) == PenDynamics.PressureCurve.CUSTOM:
		_use_pressure_points(st.get("pressure_points"))
	_tool_settings_dirty = true
	_sync_toolbar()


func _sheet_fits_beside(panel: Control) -> bool:
	var r := panel.get_global_rect()
	var area := canvas_area.get_global_rect()
	return area.end.x - r.end.x > 240.0 or r.position.x - area.position.x > 240.0


# Puts everything about the pen back to an earlier state.
func _restore_pen(st: Dictionary) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	for k: String in st:
		if k in ["color_index", "color_hex", "name", "cat", "also", "tip"]:
			continue
		if k in ["brush_size", "highlighter_size"]:
			_set_current_tool_size(c, float(st[k]))
		elif k == "pressure_points":
			_use_pressure_points(st[k])
		else:
			_store_tool_setting(c, k, st[k])
	_tool_settings_dirty = true
	if c.current_tool == InkCanvas.Tool.PEN:
		_sync_dirty_pen_state(c)
	_sync_toolbar()


# ---- Papers and tips from pictures

const TextureImport := preload("res://texture_import.gd")
var _texture_kind := "paper"
var _texture_dialog: FileDialog


func _import_texture(kind: String) -> void:
	_texture_kind = kind
	var c := get_active_canvas()
	var items := []
	if IOSBridge.is_available():
		items = [["photos", "image", "From Photos"], ["files", "folder", "From Files"]]
	else:
		items = [["files", "folder", "From a File"]]
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) and DisplayServer.clipboard_has_image():
		items.append(["clip", "paste", "From the Clipboard"])
	items.append(["page", "lasso", "From the Page"])
	var s := PopupSheet.open(canvas_area, tool_popup.get_global_rect().grow(-60), _get_active_theme_def(), items, [], "", "Import Texture" if kind == "paper" else "Import Tip", null)
	s.chosen.connect(func(a: String):
		match a:
			"photos": IOSBridge.open_photo_picker("brush_texture")
			"files": _open_texture_dialog()
			"clip": _use_texture_image(DisplayServer.clipboard_get_image(), "")
			"page":
				tool_popup.set_pinned(false)
				_hide_all_popups()
				c._set_tool(InkCanvas.Tool.LASSO_SELECT)
				var cid := c.get_instance_id()
				_assist.notify_user("Select a drawing", "Use It", func():
					var tc := instance_from_id(cid) as InkCanvas
					if tc == null or not tc.is_inside_tree():
						return
					var img: Image = await tc.selection_picture()
					if not is_instance_valid(tc) or not tc.is_inside_tree():
						return
					if img == null:
						_assist.notify_user("Nothing selected")
						return
					tc._clear_selection()
					tc._set_tool(InkCanvas.Tool.PEN)
					_sync_toolbar()
					_use_texture_image(img, "")
				, true)
	)


func _open_texture_dialog() -> void:
	if IOSBridge.is_available():
		IOSBridge.open_file_picker(["image"], "brush_texture")
		return
	if _texture_dialog == null:
		_texture_dialog = FileDialog.new()
		_texture_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_texture_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_texture_dialog.use_native_dialog = OS.get_name() in ["Android", "iOS"]
		_texture_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp, *.bmp, *.tga ; Pictures"])
		_texture_dialog.file_selected.connect(_use_texture_file)
		add_child(_texture_dialog)
	FileBox.open(_texture_dialog, _get_active_theme_def())


func _use_texture_file(path: String) -> void:
	var img := Image.new()
	if img.load(path) != OK or img.is_empty():
		_assist.notify_user("Can't read this picture")
		return
	_use_texture_image(img, path.get_file().get_basename())


func _use_texture_image(img: Image, title: String) -> void:
	if img == null or img.is_empty() or img.get_width() < 8 or img.get_height() < 8:
		_assist.notify_user("Can't read this picture")
		return
	var s := TextureImport.open(canvas_area, _get_active_theme_def(), _mark_choice, img, _texture_kind, title, _make_hud_style(14, 14, 12))
	s.finished.connect(_use_own_texture)


func _use_own_texture(kind: String, id: String) -> void:
	var c := get_active_canvas()
	_ensure_tool_popup()
	if c.current_tool != InkCanvas.Tool.PEN:
		c._set_tool(InkCanvas.Tool.PEN)
	var look: Dictionary = (tool_popup._look() if tool_popup.kind == "pen" and tool_popup.canvas == c else c.pen_look).duplicate()
	if kind == "tip":
		if int(look.get("body", 0)) != InkBrush.Body.TIP:
			look["body"] = InkBrush.Body.TIP
			look["gap"] = 0.2
		look["print_own"] = id
	else:
		look["grit_own"] = id
		if InkBrush.value(look, "tooth") + InkBrush.value(look, "settle") <= 0.0:
			look["tooth"] = 0.8
	if tool_popup.kind == "pen" and tool_popup.canvas == c:
		tool_popup._put_look(look)
	else:
		_on_tool_setting("pen_look", InkBrush.tidy(look))
	if kind == "tip" and c.brush_size < 12.0:
		_on_tool_setting("_size", 20.0)
	if not tool_popup.visible:
		_toggle_tool_popup(InkCanvas.Tool.PEN, btn_pen)
	tool_popup.go_to("tip" if kind == "tip" else "grain")


func _open_texture_menu(id: String) -> void:
	if id == "":
		return
	var s := PopupSheet.open(canvas_area, tool_popup.get_global_rect().grow(-60), _get_active_theme_def(), [["rename", "text", "Rename"], ["!delete", "trash", "Delete"]], [], "", InkBrush.Own.name_of(id))
	s.chosen.connect(func(a: String):
		if a == "delete":
			InkBrush.Own.hide(id)
			_assist.notify_user("Deleted", "Undo", func():
				InkBrush.Own.hide(id, false)
				tool_popup.go_to(str(tool_popup._tab.get("pen", "grain")))
			)
			tool_popup.go_to(str(tool_popup._tab.get("pen", "grain")))
		else:
			_ask_texture_name(id)
	)


func _ask_texture_name(id: String) -> void:
	var d := AcceptDialog.new()
	d.title = "Rename"
	var e := LineEdit.new()
	e.text = InkBrush.Own.name_of(id)
	e.max_length = 24
	e.custom_minimum_size.x = 260
	d.add_child(e)
	d.register_text_enter(e)
	d.confirmed.connect(func():
		if e.text.strip_edges() != "":
			InkBrush.Own.rename(id, e.text.strip_edges())
			tool_popup.go_to(str(tool_popup._tab.get("pen", "grain")))
		d.queue_free()
	)
	d.canceled.connect(d.queue_free)
	add_child(d)
	FileBox.dress(d, _get_active_theme_def())
	d.popup_centered()
	e.grab_focus()
	e.select_all()


func _reset_tool_settings() -> void:
	var c := get_active_canvas()
	var kind := _tool_enum_to_preset_kind(c.current_tool) if c != null else ""
	if kind == "":
		return
	var before := (_build_preset_dict_from_canvas(c)["settings"] as Dictionary).duplicate(true)
	var def := _get_default_settings()
	for k: String in before:
		if def.has(k):
			_store_tool_setting(c, k, def[k])
	_tool_settings_dirty = true
	_sync_toolbar()
	_assist.notify_user("Reset", "Undo", func():
		for k: String in before:
			if def.has(k):
				_store_tool_setting(c, k, before[k])
		_sync_toolbar()
	)


func _set_shape_mode(c: InkCanvas, mode_k: String) -> void:
	var slots := _get_shape_slot_modes()
	slots[clampi(_active_shape_slot, 0, slots.size() - 1)] = mode_k
	var changed := c.line_shape_mode != mode_k
	workspace_settings["shape_slot_modes"] = slots
	c.line_shape_mode = mode_k
	c.current_tool = InkCanvas.Tool.LINE
	c._clear_selection()
	c._refresh()
	_save_workspace()
	_sync_toolbar()
	if changed and not tool_popup.pinned:
		_show_tool_in_panel("shape")


func _remove_shape_slot() -> void:
	var slots := _get_shape_slot_modes()
	if slots.size() <= 1:
		return
	var rem_idx := clampi(_active_shape_slot, 0, slots.size() - 1)
	slots.remove_at(rem_idx)
	workspace_settings["shape_slot_modes"] = slots
	var items_r := _get_toolbar_items()
	items_r.erase("shape:%d" % rem_idx)
	for k in range(items_r.size()):
		if items_r[k].begins_with("shape:"):
			var si := int(items_r[k].substr(6))
			if si > rem_idx:
				items_r[k] = "shape:%d" % (si - 1)
	workspace_settings["toolbar_items"] = items_r
	_active_shape_slot = clampi(_active_shape_slot, 0, slots.size() - 1)
	var c := get_active_canvas()
	if c != null and c.current_tool == InkCanvas.Tool.LINE:
		c.line_shape_mode = str(slots[_active_shape_slot])
	_rebuild_toolbox_layout()
	_ensure_notes_pen_tag()
	_sync_mode_ui()
	_apply_mode_to_settings()
	_sync_toolbar()
	_save_workspace()


func _add_shape_slot() -> void:
	var slots := _get_shape_slot_modes()
	var next_mode := str(SHAPE_MODE_ORDER[slots.size() % SHAPE_MODE_ORDER.size()])
	for cand in SHAPE_MODE_ORDER:
		if not slots.has(cand):
			next_mode = cand
			break
	slots.append(next_mode)
	workspace_settings["shape_slot_modes"] = slots
	var items_a := _get_toolbar_items()
	var new_tag := "shape:%d" % (slots.size() - 1)
	if not items_a.has(new_tag):
		var ins_at := items_a.size()
		for k in range(items_a.size() - 1, -1, -1):
			if items_a[k].begins_with("shape:"):
				ins_at = k + 1
				break
		items_a.insert(ins_at, new_tag)
		workspace_settings["toolbar_items"] = items_a
	_rebuild_toolbox_layout()
	_ensure_notes_pen_tag()
	_sync_mode_ui()
	_apply_mode_to_settings()
	_sync_toolbar()
	_save_workspace()


func _toggle_tool_popup(tool_type: InkCanvas.Tool, anchor_btn: Button) -> void:
	_ensure_tool_popup()
	if tool_popup.visible and _popup_mode == "tool" and _popup_tool == tool_type and (_popup_anchor_btn == anchor_btn or tool_popup.pinned):
		tool_popup.set_pinned(false)
		_hide_all_popups()
		return
	_hide_all_popups()
	var kind := _tool_panel_kind(tool_type)
	if get_active_canvas() == null or kind == "":
		return
	_popup_mode = "tool"
	_popup_tool = tool_type
	_popup_preset_idx = -1
	_popup_anchor_btn = anchor_btn
	tool_popup.group_row.visible = false
	_show_tool_in_panel(kind)
	if not (tool_popup.visible and tool_popup.pinned):
		_position_popup_near(tool_popup, anchor_btn)


func _toggle_preset_popup(idx: int, anchor_btn: Button, override_pos: Variant = null) -> void:
	_ensure_tool_popup()
	if override_pos == null and tool_popup.visible and _popup_mode == "preset" and _popup_preset_idx == idx:
		_hide_all_popups()
		return
	tool_popup.set_pinned(false)
	_hide_all_popups()
	if get_active_canvas() == null:
		return
	_popup_mode = "preset"
	_popup_preset_idx = idx
	tool_popup.group_row.visible = false
	_show_tool_in_panel("size")
	_position_popup_near(tool_popup, anchor_btn)
	if override_pos is Vector2:
		tool_popup.position = override_pos
		tool_popup.keep_inside()


func _format_size_num(v: float) -> String:
	return str(int(roundf(v))) if is_equal_approx(v, roundf(v)) else "%.1f" % v


func _get_active_preset_group(c: InkCanvas) -> String:
	if c.current_tool == InkCanvas.Tool.ERASER:
		return "eraser"
	elif c._is_highlighter_tool():
		return "highlighter"
	elif c.current_tool == InkCanvas.Tool.TEXT or c._is_only_texts_selected() or c._is_editing_text():
		return "text"
	return "pen"


func _get_tool_size_spec(c: InkCanvas) -> Dictionary:
	if c.current_tool == InkCanvas.Tool.ERASER:
		return {"label": "Eraser", "min": 0.5, "max": 100.0, "step": 0.5}
	elif c.current_tool == InkCanvas.Tool.HULL_HIGHLIGHTER:
		return {"label": "Radius", "min": 0.0, "max": 50.0, "step": 0.5}
	elif c._is_highlighter_tool():
		return {"label": "Highlight", "min": 4.0, "max": 50.0, "step": 1.0}
	elif c.current_tool == InkCanvas.Tool.TEXT or c._is_only_texts_selected() or c._is_editing_text():
		return {"label": "Text", "min": 8.0, "max": 96.0, "step": 1.0}
	return {"label": "Size", "min": 0.2, "max": 25.0, "step": 0.1}


func _get_current_tool_size(c: InkCanvas) -> float:
	if c.current_tool == InkCanvas.Tool.ERASER:
		return c.eraser_radius_px
	elif c.current_tool == InkCanvas.Tool.HULL_HIGHLIGHTER:
		return c.hull_highlighter_radius
	elif c._is_highlighter_tool():
		return c.highlighter_size
	elif c.current_tool == InkCanvas.Tool.TEXT or c._is_only_texts_selected() or c._is_editing_text():
		if c._is_editing_text():
			return float(c.text_editor.get_active_style().get("size", c.editing_text.font_size))
		elif c._is_only_texts_selected():
			return c.selected_texts[0].font_size
		return c.text_size
	return c.brush_size


func _set_current_tool_size(c: InkCanvas, val: float) -> void:
	if c.current_tool == InkCanvas.Tool.ERASER:
		c.eraser_radius_px = val
	elif c.current_tool == InkCanvas.Tool.HULL_HIGHLIGHTER:
		c.hull_highlighter_radius = val
		workspace_settings["hull_highlighter_radius"] = val
	elif c._is_highlighter_tool():
		c.highlighter_size = val
	elif c.current_tool == InkCanvas.Tool.TEXT or c._is_only_texts_selected() or c._is_editing_text():
		c.text_size = val
		if c._is_editing_text() and c.text_editor != null:
			c.text_editor.grab_focus()
	else:
		c.brush_size = val


func _get_active_presets(c: InkCanvas) -> Array[float]:
	if c.current_tool == InkCanvas.Tool.ERASER:
		return eraser_presets
	elif c._is_highlighter_tool():
		return highlighter_presets
	elif c.current_tool == InkCanvas.Tool.TEXT or c._is_only_texts_selected() or c._is_editing_text():
		return text_presets
	return pen_presets


func _on_add_size_preset_pressed() -> void:
	if _toolbar_edit_mode:
		return
	var c := get_active_canvas()
	if c == null:
		return
	var grp := _get_active_preset_group(c)
	var presets := _get_active_presets(c)
	if presets.size() >= 12:
		return
	var spec := _get_tool_size_spec(c)
	var min_v := float(spec["min"])
	var max_v := float(spec["max"])
	var step_v := float(spec["step"])
	var had_popup := tool_popup != null and tool_popup.visible
	var saved_pos := tool_popup.position if had_popup else Vector2.ZERO
	var cur_idx: int = (
		_popup_preset_idx
		if (_popup_mode == "preset" and _popup_preset_idx >= 0 and _popup_preset_idx < presets.size())
		else clampi(int(_active_preset_indices.get(grp, presets.size() - 1)), 0, presets.size() - 1)
	)
	var insert_idx := cur_idx + 1
	var new_val := min_v
	if insert_idx < presets.size():
		new_val = snappedf(clampf((presets[cur_idx] + presets[insert_idx]) * 0.5, min_v, max_v), step_v)
	else:
		var cur_v: float = presets[cur_idx]
		if cur_v >= max_v - 0.001:
			var prev_v: float = presets[cur_idx - 1] if cur_idx > 0 else min_v
			new_val = snappedf(clampf((prev_v + cur_v) * 0.5, min_v, max_v), step_v)
			if is_equal_approx(new_val, cur_v):
				new_val = snappedf(clampf(cur_v * 0.75, min_v, max_v), step_v)
		else:
			var gap: float = (cur_v - presets[cur_idx - 1]) if (cur_idx > 0 and cur_v > presets[cur_idx - 1]) else maxf(step_v, (max_v - cur_v) * 0.35)
			new_val = snappedf(clampf(cur_v + maxf(step_v, minf(gap, (max_v - cur_v) * 0.5)), min_v, max_v), step_v)
	presets.insert(insert_idx, new_val)
	_active_preset_indices[grp] = insert_idx
	_rebuild_size_preset_buttons(true)
	_apply_size_preset(insert_idx)
	_save_workspace()
	if insert_idx < size_preset_buttons.size():
		_toggle_preset_popup(insert_idx, size_preset_buttons[insert_idx], saved_pos if had_popup else null)


func _on_size_preset_remove_pressed() -> void:
	if _popup_mode != "preset":
		return
	var c := get_active_canvas()
	if c == null:
		return
	var grp := _get_active_preset_group(c)
	var presets := _get_active_presets(c)
	if presets.size() <= 1:
		return
	var rm_idx := _popup_preset_idx
	if rm_idx < 0 or rm_idx >= presets.size():
		return
	presets.remove_at(rm_idx)
	var next_idx := clampi(rm_idx - 1, 0, presets.size() - 1)
	_active_preset_indices[grp] = next_idx
	_hide_all_popups()
	_rebuild_size_preset_buttons(true)
	_apply_size_preset(next_idx)
	_save_workspace()


func _on_preset_button_pressed(idx: int) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var grp := _get_active_preset_group(c)
	var presets := _get_active_presets(c)
	if idx < 0 or idx >= presets.size():
		return
	var cur_val := _get_current_tool_size(c)
	var active_idx: int = int(_active_preset_indices.get(grp, -1))
	if active_idx == idx and is_equal_approx(cur_val, presets[idx]):
		_toggle_preset_popup(idx, size_preset_buttons[idx])
		return
	_hide_all_popups()
	_active_preset_indices[grp] = idx
	_apply_size_preset(idx)


func _find_nearest_pen_preset_index(target_size: float) -> int:
	if pen_presets.is_empty():
		return 0
	var best_idx := 0
	var best_diff := INF
	for i in range(pen_presets.size()):
		var diff := absf(pen_presets[i] - target_size)
		if diff < best_diff - 0.0001:
			best_diff = diff
			best_idx = i
	return best_idx


func _apply_note_pen_preset(c: InkCanvas) -> void:
	if c == null or pen_presets.is_empty():
		return
	var target := c.saved_pen_preset_size if c.saved_pen_preset_size > 0.0 else c.brush_size
	var best_idx := _find_nearest_pen_preset_index(target)
	_active_preset_indices["pen"] = best_idx
	c.brush_size = pen_presets[best_idx]


func _apply_size_preset(idx: int) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var presets := _get_active_presets(c)
	if idx < 0 or idx >= presets.size():
		return
	var val: float = presets[idx]
	if _get_active_preset_group(c) == "pen":
		c.saved_pen_preset_size = val
	_set_current_tool_size(c, val)
	c._refresh()
	_sync_toolbar()


func _draw_preset_preview(ctrl: Control, idx: int) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var presets := _get_active_presets(c)
	if idx < 0 or idx >= presets.size():
		return
	var spec := _get_tool_size_spec(c)
	var pv: float = presets[idx]
	var t := clampf((pv - float(spec["min"])) / maxf(0.01, float(spec["max"]) - float(spec["min"])), 0.0, 1.0)
	var pv_sc := clampf(ctrl.size.y / 26.0, 0.5, 2.5)
	var th := minf(lerpf(1.5, 16.0, t) * pv_sc, maxf(2.0, ctrl.size.y - 6.0))
	var r := th * 0.5
	var pad_x := 9.0 if ctrl.size.x > 36.0 else 6.0
	var x0 := pad_x + r
	var x1 := maxf(x0, ctrl.size.x - pad_x - r)
	var cy := ctrl.size.y * 0.5

	var pal := _get_active_theme_def()
	var line_col: Color = pal.get("text", Color(0.92, 0.94, 0.98))
	if c._is_highlighter_tool():
		var hc := c._safe_color(c.highlighter_color_index)
		line_col = hc.darkened(0.15) if bool(pal.get("is_light", false)) else hc.lerp(Color.WHITE, 0.25)

	var sharp_ui := int(pal.get("btn_radius", 6)) == 0
	var pill_rect := Rect2(x0 - r, cy - r, (x1 - x0) + th, th)
	if sharp_ui:
		ctrl.draw_rect(pill_rect, line_col, true)
	else:
		var rad_i := maxi(1, ceili(r))
		var key := "%d:%s" % [rad_i, line_col.to_html(true)]
		var sb: StyleBoxFlat = _preset_pill_styles_by_rad.get(key, null)
		if sb == null:
			if _preset_pill_styles_by_rad.size() > 64:
				_preset_pill_styles_by_rad.clear()
			sb = UiIcons.smooth_stylebox(StyleBoxFlat.new(), 8)
			sb.bg_color = line_col
			sb.set_corner_radius_all(rad_i)
			_preset_pill_styles_by_rad[key] = sb
		ctrl.draw_style_box(sb, pill_rect)


func _is_color_ring_visible(active_c: InkCanvas) -> bool:
	if active_c == null:
		return false
	return (
		active_c.current_tool == InkCanvas.Tool.PEN
		or active_c.current_tool == InkCanvas.Tool.LINE
		or active_c.current_tool == InkCanvas.Tool.TEXT
		or active_c._is_highlighter_tool()
		or active_c._is_only_texts_selected()
		or active_c._is_editing_text()
		or active_c.text_pick.has()
	)


# Buttons normally act when the finger lifts, which shows as a delay before the colors change.
# These act on touch; only the one that is already active waits for the release, because its
# second tap opens the settings and holding it may mean something else.
# (Not through action_mode: on tablets each touch also arrives as a mouse press, and in that mode
# both count, so one tap would choose the tool and open its settings.)
func _act_on_touch(b: Button, is_active := Callable()) -> void:
	if b == null or b.has_meta("_on_touch"):
		return
	b.set_meta("_on_touch", true)
	b.button_down.connect(func():
		var active := bool(is_active.call()) if is_active.is_valid() else int(b.get_meta("_chosen", 0)) == 1
		if active or _toolbar_edit_mode:
			return
		b.pressed.emit()
		# This press is used up: nobody hears about its release.
		var heard := b.pressed.get_connections()
		for c: Dictionary in heard:
			b.pressed.disconnect(c["callable"])
		while is_instance_valid(b) and b.is_inside_tree() and b.is_pressed():
			await get_tree().process_frame
		await get_tree().process_frame
		if is_instance_valid(b):
			for c: Dictionary in heard:
				if (c["callable"] as Callable).is_valid() and not b.pressed.is_connected(c["callable"]):
					b.pressed.connect(c["callable"], c["flags"])
	)


var _choice_box: StyleBoxFlat
var _choice_bare: StyleBoxFlat           # for buttons that have no background otherwise


## After another look or other steps were chosen for sliders.
func restyle_sliders() -> void:
	FineSlider.restyle_all()
	FineToggle.restyle_all()
	if tool_popup != null and tool_popup.visible:
		tool_popup.new_layout()


## The one look for "this option is chosen", in the toolbar, in settings and in small windows.
func _mark_choice(b: Control, on: bool) -> void:
	if b == null:
		return
	if b is Button and not b.has_meta("_on_touch") and ((floating_toolbox != null and floating_toolbox.is_ancestor_of(b)) or (tool_popup != null and tool_popup.is_ancestor_of(b))):
		_act_on_touch(b)
	b.modulate.a = 1.0 if on or _solid_choices() else 0.8
	if int(b.get_meta("_chosen", -1)) == int(on):
		return
	if not b.has_meta("_chosen"):
		b.add_to_group("_choices")
	b.set_meta("_chosen", int(on))
	if not (b is Button):
		return
	if _choice_box == null:
		_choice_box = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_choice_box.set_content_margin_all(4)
		_choice_bare = _choice_box.duplicate()
		_style_choice_box()
	if on:
		b.set_meta("_was_flat", b.flat)
		var box := _choice_bare if b.flat else _choice_box
		b.flat = false
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, box)
	else:
		b.flat = bool(b.get_meta("_was_flat", b.flat))
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			b.remove_theme_stylebox_override(st)


# A see-through button lets its own hard shadow show and turns gray.
func _solid_choices() -> bool:
	return str(_get_active_theme_def().get("btn_style", "")) == "pop"


# Hairlines drawn over see-through edges look ragged on low resolution screens. A swatch only
# gets a rim when it would vanish into the panel, mixed from its own color and fading inwards.
func _draw_swatch(cb: Button) -> void:
	var m: Dictionary = cb.get_meta("sw", {})
	if m.is_empty() or m["kind"] == "":
		return
	var col: Color = m["color"]
	BarShapes.swatch(cb, m["kind"], _seen(col), m["on"], m["no"], _get_active_theme_def(), func(x: int, y: int) -> Color: return _seen(col, x, y))


func _rim_swatch(sb: StyleBoxFlat, pal: Dictionary) -> void:
	var bg: Color = pal["hud_bg"]
	var col := sb.bg_color
	var near := absf(col.r - bg.r) + absf(col.g - bg.g) + absf(col.b - bg.b) < 0.42
	var wide := int(pal.get("border_w", 1)) > 1
	if not wide and (not near or not _hairlines()):
		sb.set_border_width_all(0)
		sb.border_blend = false
		return
	sb.set_border_width_all(2)
	sb.border_blend = not wide
	sb.border_color = Color(pal["border"], 1.0) if wide else col.lerp(Color(pal["text"], 1.0), 0.42)


func _hairlines() -> bool:
	return roundi(Tuning.ui_border) == 2 or bool(workspace_settings.get("thin_outlines", true))


func _style_choice_box() -> void:
	if _choice_box == null:
		return
	var dim := 1.0 if _solid_choices() else 0.8
	for b in get_tree().get_nodes_in_group("_choices") if is_inside_tree() else []:
		(b as Control).modulate.a = 1.0 if int(b.get_meta("_chosen", 0)) == 1 else dim
	var pal := _get_active_theme_def()
	UiThemes.shape_choice(_choice_box, pal, _hairlines())
	UiThemes.shape_bare_choice(_choice_bare, pal, _hairlines())


func _sync_toolbar() -> void:
	if opt_toolbar_lines != null:
		opt_toolbar_lines.select(clampi(int(workspace_settings.get("toolbar_line_mode", 0)), 0, 2))
	if chk_toolbar_docking != null:
		chk_toolbar_docking.set_pressed_no_signal(bool(workspace_settings.get("toolbar_docking_enabled", true)))
	if chk_toolbar_edge_floating != null:
		chk_toolbar_edge_floating.set_pressed_no_signal(bool(workspace_settings.get("toolbar_edge_floating", false)))
	if chk_toolbar_auto_fit_dims != null:
		chk_toolbar_auto_fit_dims.set_pressed_no_signal(bool(workspace_settings.get("toolbar_auto_fit_dimensions", true)))
	if _btn_fullscreen != null:
		if OS.get_name() == "iOS":
			var fs_on := bool(workspace_settings.get("ios_fullscreen", true))
			_btn_fullscreen.text = "Full Screen" if not fs_on else "Exit Full Screen"
		elif OS.get_name() == "Android":
			var fs_on := bool(workspace_settings.get("android_fullscreen", true))
			_btn_fullscreen.text = "Full Screen" if not fs_on else "Exit Full Screen"
		else:
			_btn_fullscreen.text = "Full Screen (F11)"
	if btn_unsplit != null:
		btn_unsplit.visible = (current_mode == ViewMode.SPLIT)
	var active_c := get_active_canvas()
	if active_c == null:
		return
	var presets := _get_active_presets(active_c)
	if size_preset_buttons.size() != presets.size() and not _syncing_preset_buttons:
		_syncing_preset_buttons = true
		_rebuild_size_preset_buttons(true)
		_syncing_preset_buttons = false
		return
	if size_preset_buttons.is_empty():
		return
	if active_c.current_tool != _last_tracked_tool:
		_prev_tool = _last_tracked_tool
		if _last_tracked_tool != InkCanvas.Tool.ERASER and _last_tracked_tool != InkCanvas.Tool.LASSO_ERASER and _last_tracked_tool != InkCanvas.Tool.SCREENSHOT and _last_tracked_tool != InkCanvas.Tool.VERTICAL_SPACE:
			_prev_non_eraser_tool = _last_tracked_tool
		_last_tracked_tool = active_c.current_tool
	_syncing_toolbar = true

	var current_val := _get_current_tool_size(active_c)
	var grp := _get_active_preset_group(active_c)
	var active_preset_idx: int = int(_active_preset_indices.get(grp, -1))
	if active_preset_idx >= presets.size():
		active_preset_idx = presets.size() - 1
		_active_preset_indices[grp] = active_preset_idx
	for i in range(size_preset_buttons.size()):
		var pb := size_preset_buttons[i]
		var pv: float = presets[i]
		pb.tooltip_text = "Size %s · Click again to change" % _format_size_num(pv)
		var is_active := is_equal_approx(current_val, pv) and (active_preset_idx == i or active_preset_idx == -1)
		_mark_choice(pb, is_active)
		if i < size_preset_previews.size():
			size_preset_previews[i].queue_redraw()


	# Sync Settings popup
	for i in range(grid_type_buttons.size()):
		_mark_choice(grid_type_buttons[i], int(active_c.grid_type) == i)
	if picker_paper_color != null:
		picker_paper_color.color = active_c.paper_color
	if picker_grid_color != null:
		picker_grid_color.color = Color(active_c.grid_color.r, active_c.grid_color.g, active_c.grid_color.b, 1.0)
	if slider_grid_opacity != null:
		slider_grid_opacity.set_value_no_signal(active_c.grid_color.a)
		lbl_grid_opacity_val.text = "%d%%" % roundi(active_c.grid_color.a * 100.0)
	if slider_grid_density != null:
		var dens := clampf(64.0 / maxf(10.0, active_c.grid_spacing), 0.6, 4.0)
		slider_grid_density.set_value_no_signal(dens)
		lbl_grid_density_val.text = "%.1fx" % dens
	if slider_grid_thickness != null:
		slider_grid_thickness.set_value_no_signal(active_c.grid_line_scale)
		lbl_grid_thickness_val.text = "%.1fx" % active_c.grid_line_scale


	if not _active_tool_preset_id.is_empty():
		_update_active_preset_from_canvas()
	_sync_tool_panel()
	for pid_var in tool_preset_buttons.keys():
		var pid: String = str(pid_var)
		var pb: Button = tool_preset_buttons[pid]
		if is_instance_valid(pb):
			_mark_choice(pb, _active_tool_preset_id == pid)
			var ov := pb.get_node_or_null("PresetVisualOverlay")
			if ov != null:
				ov.queue_redraw()
	for i in range(page_guide_buttons.size()):
		_mark_choice(page_guide_buttons[i], active_c.page_guide_mode == i)
	if slider_pdf_margin_right != null:
		slider_pdf_margin_right.set_value_no_signal(active_c.pdf_margin_right)
		lbl_pdf_margin_right_val.text = "%d%%" % roundi(active_c.pdf_margin_right * 100.0)
	if slider_pdf_margin_left != null:
		slider_pdf_margin_left.set_value_no_signal(active_c.pdf_margin_left)
		lbl_pdf_margin_left_val.text = "%d%%" % roundi(active_c.pdf_margin_left * 100.0)
	if slider_pdf_margin_bottom != null:
		slider_pdf_margin_bottom.set_value_no_signal(active_c.pdf_margin_bottom)
		lbl_pdf_margin_bottom_val.text = "%d%%" % roundi(active_c.pdf_margin_bottom * 100.0)
	if chk_auto_select != null:
		chk_auto_select.set_pressed_no_signal(active_c.auto_select_inserted)
	if chk_selection_fill != null:
		chk_selection_fill.set_pressed_no_signal(active_c.selection_fill_enabled)
	if chk_dark_mode != null:
		chk_dark_mode.set_pressed_no_signal(active_c.dark_mode)
	if slider_dark_pdf_contrast != null:
		slider_dark_pdf_contrast.set_value_no_signal(active_c.dark_pdf_contrast)
		lbl_dark_pdf_contrast_val.text = "%.2f" % active_c.dark_pdf_contrast
	for i in range(sel_size_mode_buttons.size()):
		_mark_choice(sel_size_mode_buttons[i], active_c.selection_size_slider_mode == i)
	for i in range(sel_opacity_mode_buttons.size()):
		_mark_choice(sel_opacity_mode_buttons[i], active_c.selection_opacity_slider_mode == i)
	if slider_rotate_zone != null:
		slider_rotate_zone.set_value_no_signal(active_c.rotate_zone_px)
		lbl_rotate_zone_val.text = "%dpx" % roundi(active_c.rotate_zone_px)
	if slider_min_sel_box != null:
		slider_min_sel_box.set_value_no_signal(active_c.min_selection_box_px)
		lbl_min_sel_box_val.text = "%dpx" % roundi(active_c.min_selection_box_px)

	if chk_pdf_dual != null:
		chk_pdf_dual.set_pressed_no_signal(active_c.pdf_dual_page)
	if chk_pdf_cover != null:
		chk_pdf_cover.set_pressed_no_signal(active_c.pdf_cover_alone)
	if chk_pdf_locked != null:
		chk_pdf_locked.set_pressed_no_signal(active_c.pdf_locked)
	if chk_images_locked != null:
		chk_images_locked.set_pressed_no_signal(active_c.images_locked)
	if slider_pdf_width != null:
		slider_pdf_width.set_value_no_signal(active_c.pdf_page_width)
		lbl_pdf_width_val.text = "%d" % roundi(active_c.pdf_page_width)
	if slider_pdf_row_gap != null:
		slider_pdf_row_gap.set_value_no_signal(active_c.pdf_page_gap)
		lbl_pdf_row_gap_val.text = "%d" % roundi(active_c.pdf_page_gap)
	if slider_pdf_col_gap != null:
		slider_pdf_col_gap.set_value_no_signal(active_c.pdf_column_gap)
		lbl_pdf_col_gap_val.text = "%d" % roundi(active_c.pdf_column_gap)

	if chk_hide_cursor != null:
		chk_hide_cursor.set_pressed_no_signal(active_c.hide_os_cursor)
	if chk_show_pen_tip != null:
		chk_show_pen_tip.set_pressed_no_signal(active_c.show_pen_tip)
	if chk_pan_inertia != null:
		chk_pan_inertia.set_pressed_no_signal(active_c.pan_inertia_enabled)
	if chk_vert_scroll_lock != null:
		chk_vert_scroll_lock.set_pressed_no_signal(active_c.vertical_scroll_lock_enabled)
	if slider_vert_scroll_angle != null:
		slider_vert_scroll_angle.set_value_no_signal(active_c.vertical_scroll_lock_angle)
		lbl_vert_scroll_angle_val.text = "%d°" % roundi(active_c.vertical_scroll_lock_angle)
	_sync_pdf_nav_ui()
	if toolbar_settings_popup != null and toolbar_settings_popup.visible:
		_tb_pages.sync()
	if settings_popup != null and settings_popup.visible:
		_settings_pages.sync()
		if slider_pan_decay != null:
			slider_pan_decay.set_value_no_signal(active_c.pan_inertia_decay)
			lbl_pan_decay_val.text = "%.1f" % active_c.pan_inertia_decay
		for i in range(ss_buttons.size()):
			_mark_choice(ss_buttons[i], active_c.supersample == (i + 1))
		for i in range(msaa_buttons.size()):
			_mark_choice(msaa_buttons[i], active_c.msaa_level == i)
		for i in range(live_aa_buttons.size()):
			_mark_choice(live_aa_buttons[i], active_c.live_stroke_aa == i)
		var active_preset := _detect_performance_preset()
		for i in range(perf_preset_buttons.size()):
			perf_preset_buttons[i].modulate = Color(0.55, 1.15, 1.45) if active_preset == i else Color(1, 1, 1, 0.65)
		if lbl_perf_preset_desc != null:
			match active_preset:
				0:
					lbl_perf_preset_desc.text = "High: 100% scale, 2x ink SS, 4x ink MSAA, full PDF detail & 256 MB cache"
				1:
					lbl_perf_preset_desc.text = "Balanced: 100% scale, 1x ink SS, 2x ink MSAA, 60 FPS cap, 160 MB PDF cache"
				2:
					lbl_perf_preset_desc.text = "Battery: 85% scale, 0.9x PDF res, 5x max zoom, fast pan/zoom, 15 Hz idle"
				3:
					lbl_perf_preset_desc.text = "Low-End: 90% scale, smooth 2x AA strokes, low PDF cache & fast pan/zoom"
				4:
					lbl_perf_preset_desc.text = "Ultra-Low: 75% scale, fast shaders, low RAM mode, 48 MB PDF cache"
				_:
					lbl_perf_preset_desc.text = "Custom: manually tuned graphics, PDF & battery options"
		if lbl_perf_live_status != null:
			lbl_perf_live_status.text = "Active: " + active_c.get_perf_status_summary()
		var cur_rs := float(workspace_settings.get("canvas_render_scale", 1.0))
		if slider_render_scale != null:
			slider_render_scale.set_value_no_signal(roundf(cur_rs * 100.0))
			if lbl_render_scale_val != null:
				lbl_render_scale_val.text = "%d%%" % roundi(cur_rs * 100.0)
		var cur_sd := int(workspace_settings.get("stroke_detail", 2))
		for i in range(stroke_detail_buttons.size()):
			_mark_choice(stroke_detail_buttons[i], cur_sd == i)
		var cur_pq := int(workspace_settings.get("pdf_quality", 2))
		for i in range(pdf_quality_buttons.size()):
			_mark_choice(pdf_quality_buttons[i], cur_pq == i)
		if slider_pdf_res != null:
			var pr := float(workspace_settings.get("pdf_scale_mult", 1.0))
			slider_pdf_res.set_value_no_signal(pr)
			if lbl_pdf_res_val != null:
				lbl_pdf_res_val.text = "%.2fx" % pr
		if slider_pdf_max_zoom != null:
			var mz := float(workspace_settings.get("pdf_max_zoom_scale", 12.0))
			slider_pdf_max_zoom.set_value_no_signal(mz)
			if lbl_pdf_max_zoom_val != null:
				lbl_pdf_max_zoom_val.text = "%.1fx" % mz
		var cur_mts := int(workspace_settings.get("pdf_max_tex_side", 4096))
		for tb in pdf_max_tex_buttons:
			_mark_choice(tb, int(tb.get_meta("tex_side", 0)) == cur_mts)
		if chk_pdf_deep_tiles != null:
			chk_pdf_deep_tiles.set_pressed_no_signal(bool(workspace_settings.get("pdf_deep_tiles_enabled", true)))
		if slider_pdf_preload != null:
			var pp := int(workspace_settings.get("pdf_preload_pages", 2))
			slider_pdf_preload.set_value_no_signal(float(pp))
			if lbl_pdf_preload_val != null:
				lbl_pdf_preload_val.text = "%d pg" % pp
		if slider_pdf_cache_mb != null:
			var cm := int(workspace_settings.get("pdf_cache_mb", 192))
			slider_pdf_cache_mb.set_value_no_signal(float(cm))
			if lbl_pdf_cache_mb_val != null:
				lbl_pdf_cache_mb_val.text = "%dMB" % cm
		if slider_pdf_threads != null:
			var pt := int(workspace_settings.get("pdf_worker_threads", 3))
			slider_pdf_threads.set_value_no_signal(float(pt))
			if lbl_pdf_threads_val != null:
				lbl_pdf_threads_val.text = "%d" % pt
		if slider_pdf_debounce != null:
			var pd := int(workspace_settings.get("pdf_zoom_debounce_ms", 120))
			slider_pdf_debounce.set_value_no_signal(float(pd))
			if lbl_pdf_debounce_val != null:
				lbl_pdf_debounce_val.text = "%dms" % pd
		var cur_fps := int(workspace_settings.get("max_fps_cap", 0))
		for i in range(fps_limit_buttons.size()):
			_mark_choice(fps_limit_buttons[i], cur_fps == FPS_LIMIT_STEPS[i])
		if chk_fast_nav_low_res != null:
			chk_fast_nav_low_res.set_pressed_no_signal(bool(workspace_settings.get("fast_nav_low_res", false)))
		if chk_autosave != null:
			chk_autosave.set_pressed_no_signal(bool(workspace_settings.get("autosave_enabled", true)))
		if chk_smooth_ui_corners != null:
			chk_smooth_ui_corners.set_pressed_no_signal(bool(workspace_settings.get("smooth_ui_corners", true)))
		if chk_vsync != null:
			chk_vsync.set_pressed_no_signal(bool(workspace_settings.get("vsync_enabled", true)))
		if chk_battery_saver_idle != null:
			chk_battery_saver_idle.set_pressed_no_signal(bool(workspace_settings.get("battery_saver_idle", true)))
		if slider_idle_fps != null:
			var ihz := int(workspace_settings.get("idle_fps_limit", 20))
			slider_idle_fps.set_value_no_signal(float(ihz))
			if lbl_idle_fps_val != null:
				lbl_idle_fps_val.text = "%d Hz" % ihz
		if chk_raw_stylus_input != null:
			chk_raw_stylus_input.set_pressed_no_signal(bool(workspace_settings.get("raw_stylus_input", true)))
		if chk_unload_inactive_pdfs != null:
			chk_unload_inactive_pdfs.set_pressed_no_signal(bool(workspace_settings.get("unload_inactive_tab_pdfs", true)))
		if opt_ui_theme != null:
			var tid := str(workspace_settings.get("ui_theme", "midnight"))
			var tidx := UI_THEME_IDS.find(tid)
			opt_ui_theme.select(tidx if tidx >= 0 else 0)
		if chk_ui_dark_mode != null:
			chk_ui_dark_mode.set_pressed_no_signal(bool(workspace_settings.get("ui_dark_mode", true)))
		if opt_icon_set != null:
			var iid := str(workspace_settings.get("icon_set", "lucide"))
			var iidx := UiIcons.ICON_SET_IDS.find(iid)
			opt_icon_set.select(iidx if iidx >= 0 else 0)
		if opt_ui_font != null:
			var fid := str(workspace_settings.get("ui_font", "default"))
			var fidx := UI_FONT_IDS.find(fid)
			opt_ui_font.select(fidx if fidx >= 0 else 0)
		if chk_theme_decorations != null:
			chk_theme_decorations.set_pressed_no_signal(bool(workspace_settings.get("theme_decorations", true)))
		if chk_theme_selection_handles != null:
			chk_theme_selection_handles.set_pressed_no_signal(bool(workspace_settings.get("theme_selection_handles", true)))
		if slider_zoom_step != null:
			slider_zoom_step.set_value_no_signal(active_c.zoom_step_factor)
			lbl_zoom_step_val.text = "%.2fx" % active_c.zoom_step_factor
		if slider_palm_ms != null:
			slider_palm_ms.set_value_no_signal(float(active_c.palm_rejection_ms))
			lbl_palm_ms_val.text = "%dms" % active_c.palm_rejection_ms
		if slider_hold_menu_delay != null:
			slider_hold_menu_delay.set_value_no_signal(active_c.touch_hold_menu_delay)
			lbl_hold_menu_delay_val.text = "%.2fs" % active_c.touch_hold_menu_delay
		if chk_finger_draw != null:
			chk_finger_draw.set_pressed_no_signal(active_c.finger_draw_mode)
	if slider_ui_scale != null and not _ui_scale_dragging:
		var uis := float(workspace_settings.get("ui_scale", 1.0))
		slider_ui_scale.set_value_no_signal(uis)
		if lbl_ui_scale_val != null:
			lbl_ui_scale_val.text = "%d%%" % roundi(uis * 100.0)
	if slider_tab_quick_scale != null and not _ui_scale_dragging:
		var tuis := float(workspace_settings.get("ui_scale", 1.0))
		slider_tab_quick_scale.set_value_no_signal(tuis)
		if lbl_tab_quick_scale_val != null:
			lbl_tab_quick_scale_val.text = "%d%%" % roundi(tuis * 100.0)
	if slider_toolbar_scale != null and not _toolbar_scale_dragging:
		var tbs := float(workspace_settings.get("toolbar_scale", 1.0))
		slider_toolbar_scale.set_value_no_signal(tbs)
		if lbl_toolbar_scale_val != null:
			lbl_toolbar_scale_val.text = "%d%%" % roundi(tbs * 100.0)
	if slider_tb_quick_scale != null and not _toolbar_scale_dragging:
		var qtbs := float(workspace_settings.get("toolbar_scale", 1.0))
		slider_tb_quick_scale.set_value_no_signal(qtbs)
		if lbl_tb_quick_scale_val != null:
			lbl_tb_quick_scale_val.text = "%d%%" % roundi(qtbs * 100.0)
	if opt_tb_quick_lines != null:
		opt_tb_quick_lines.select(clampi(int(workspace_settings.get("toolbar_line_mode", 0)), 0, 2))
	if chk_tb_quick_dock != null:
		chk_tb_quick_dock.set_pressed_no_signal(bool(workspace_settings.get("toolbar_docking_enabled", true)))
	if chk_tb_quick_edge_float != null:
		chk_tb_quick_edge_float.set_pressed_no_signal(bool(workspace_settings.get("toolbar_edge_floating", false)))
	if chk_tb_quick_autofit != null:
		chk_tb_quick_autofit.set_pressed_no_signal(bool(workspace_settings.get("toolbar_auto_fit_dimensions", true)))
	var ol_fs_sync := clampi(int(workspace_settings.get("outline_font_size", 13)), 10, 22)
	if slider_outline_font_size != null:
		slider_outline_font_size.set_value_no_signal(float(ol_fs_sync))
	if lbl_outline_font_size_val != null:
		lbl_outline_font_size_val.text = "%dpx" % ol_fs_sync
	if chk_ol_show_top_add != null:
		chk_ol_show_top_add.set_pressed_no_signal(bool(workspace_settings.get("show_top_add_outline_btn", true)))
	if chk_tab_compact != null:
		chk_tab_compact.set_pressed_no_signal(bool(workspace_settings.get("tab_compact_mode", false)))
	if chk_tab_themed != null:
		chk_tab_themed.visible = theme_has_tabs()
		chk_tab_themed.set_pressed_no_signal(bool(workspace_settings.get("theme_tabs", true)))
	if chk_tab_hide_single != null:
		chk_tab_hide_single.set_pressed_no_signal(bool(workspace_settings.get("tab_hide_single", true)))
	if chk_tab_show_close != null:
		chk_tab_show_close.set_pressed_no_signal(bool(workspace_settings.get("tab_show_close_btn", true)))
	if chk_tab_show_rename != null:
		chk_tab_show_rename.set_pressed_no_signal(bool(workspace_settings.get("tab_show_rename_btn", true)))
	if slider_tab_hold_delay != null:
		var hd := clampf(float(workspace_settings.get("tab_hold_delay", 0.25)), 0.10, 0.60)
		slider_tab_hold_delay.set_value_no_signal(hd)
		if lbl_tab_hold_delay_val != null:
			lbl_tab_hold_delay_val.text = "%.2fs" % hd
	if btn_tab_quick_unsplit != null:
		btn_tab_quick_unsplit.visible = (current_mode == ViewMode.SPLIT)
	var theme_pal := _get_active_theme_def()
	var theme_btn_rad := int(theme_pal.get("btn_radius", 6))
	var theme_accent: Color = theme_pal.get("accent", Color(0.42, 0.68, 1.0, 0.95))
	var theme_text: Color = theme_pal.get("text", Color.WHITE)
	var theme_border: Color = theme_pal.get("border", Color(1, 1, 1, 0.25))

	if btn_finger_draw != null:
		_mark_choice(btn_finger_draw, active_c.finger_draw_mode)
		btn_finger_draw.modulate = Color.WHITE if active_c.finger_draw_mode else Color(1, 1, 1, 1.0 if _solid_choices() else 0.65)
		btn_finger_draw.tooltip_text = "Draw with Finger: On" if active_c.finger_draw_mode else "Draw with Finger: Off"

	if UiIcons.set_tool_colors(active_c._safe_color(active_c.color_index), active_c._safe_color(active_c.highlighter_color_index)):
		UiIcons.refresh_tree_icons(floating_toolbox)

	if btn_unsplit != null:
		btn_unsplit.visible = (current_mode == ViewMode.SPLIT)

	# Highlight active tool buttons
	var group_active := (_active_toolbar_group_id != "")
	var preset_active := not _active_tool_preset_id.is_empty() or active_c.aids.special != ""
	var shape_slots := _get_shape_slot_modes()
	var shape_cnt := shape_slots.size()
	if shape_cnt == 1 and not group_active and not preset_active:
		_active_shape_slot = 0
		shape_slots[0] = active_c.line_shape_mode
	else:
		_active_shape_slot = clampi(_active_shape_slot, 0, shape_cnt - 1)

	var s_tb := _get_effective_toolbar_scale()
	var tool_icon_px := clampf(roundf(20.0 * s_tb), 10.0, 64.0)
	var check_px := clampf(roundf(19.0 * s_tb), 10.0, 56.0)
	_mark_choice(btn_pen, not preset_active and active_c.current_tool == InkCanvas.Tool.PEN)
	for si in range(mini(shape_slot_buttons.size(), shape_cnt)):
		var sb_slot := shape_slot_buttons[si]
		var sm := str(shape_slots[si])
		UiIcons.apply_button_icon(sb_slot, str(SHAPE_MODE_ICONS.get(sm, "shape_line")), tool_icon_px)
		sb_slot.tooltip_text = "%s · Click again for options" % str(SHAPE_MODE_NAMES.get(sm, "Line"))
		var slot_hl := false if preset_active else ((active_c.current_tool == InkCanvas.Tool.LINE and sm == active_c.line_shape_mode) if group_active else (active_c.current_tool == InkCanvas.Tool.LINE and _active_shape_slot == si))
		_mark_choice(sb_slot, slot_hl)
	_mark_choice(btn_text, not preset_active and active_c.current_tool == InkCanvas.Tool.TEXT)
	_mark_choice(btn_eraser, not preset_active and active_c.current_tool == InkCanvas.Tool.ERASER)
	UiIcons.apply_button_icon(btn_lasso_eraser, "rect_eraser" if active_c.lasso_eraser_rect_mode else "lasso_eraser", tool_icon_px)
	_mark_choice(btn_lasso_eraser, not preset_active and active_c.current_tool == InkCanvas.Tool.LASSO_ERASER)
	var sep_rect_tb := bool(workspace_settings.get("separate_rect_select_btn", false))
	var eff_sub := _get_effective_main_select_submode()
	var main_sel_active := false
	var main_sel_icon := "lasso"
	if preset_active:
		main_sel_active = false
		if eff_sub == "vspace":
			main_sel_icon = "vertical_space"
		elif eff_sub == "rect":
			main_sel_icon = "select_square"
		else:
			main_sel_icon = "lasso"
	elif group_active:
		if eff_sub == "vspace":
			main_sel_active = (active_c.current_tool == InkCanvas.Tool.VERTICAL_SPACE)
			main_sel_icon = "vertical_space"
		elif eff_sub == "rect":
			main_sel_active = (active_c.current_tool == InkCanvas.Tool.LASSO_SELECT and active_c.selection_rect_mode)
			main_sel_icon = "select_square"
		else:
			main_sel_active = (active_c.current_tool == InkCanvas.Tool.LASSO_SELECT and not active_c.selection_rect_mode)
			main_sel_icon = "lasso"
	else:
		main_sel_active = _is_main_select_active(active_c)
		if main_sel_active:
			if active_c.current_tool == InkCanvas.Tool.VERTICAL_SPACE:
				main_sel_icon = "vertical_space"
			elif active_c.selection_rect_mode and not sep_rect_tb:
				main_sel_icon = "select_square"
			else:
				main_sel_icon = "lasso"
		else:
			if eff_sub == "vspace":
				main_sel_icon = "vertical_space"
			elif eff_sub == "rect":
				main_sel_icon = "select_square"
			else:
				main_sel_icon = "lasso"
	UiIcons.apply_button_icon(btn_select, main_sel_icon, tool_icon_px)
	_mark_choice(btn_select, main_sel_active)
	if btn_rect_select != null:
		_mark_choice(btn_rect_select, not preset_active and active_c.current_tool == InkCanvas.Tool.LASSO_SELECT and active_c.selection_rect_mode)
	if btn_vspace != null:
		_mark_choice(btn_vspace, not preset_active and active_c.current_tool == InkCanvas.Tool.VERTICAL_SPACE)
	if btn_screenshot != null:
		_mark_choice(btn_screenshot, not preset_active and active_c.current_tool == InkCanvas.Tool.SCREENSHOT)
	_mark_choice(btn_highlighter, not preset_active and active_c.current_tool == InkCanvas.Tool.HIGHLIGHTER)
	var hull_hl_icon := ("rect_highlighter_rounded" if active_c.rect_highlight_corner_radius > 0.5 else "rect_highlighter") if active_c.hull_highlighter_rect_mode else "lasso_highlighter"
	UiIcons.apply_button_icon(btn_hull_highlighter, hull_hl_icon, tool_icon_px)
	btn_hull_highlighter.tooltip_text = ("Rectangle Highlighter (G) · Click again for options" if active_c.hull_highlighter_rect_mode else "Area Highlighter (G) · Click again for options")
	_mark_choice(btn_hull_highlighter, not preset_active and active_c.current_tool == InkCanvas.Tool.HULL_HIGHLIGHTER)

	for gid_var in toolbar_group_buttons.keys():
		var gid := str(gid_var)
		var gb: Button = toolbar_group_buttons[gid]
		if gb == null or not is_instance_valid(gb):
			continue
		var tgrp := _get_toolbar_group(gid)
		var act_tid := str(tgrp.get("active", ""))
		var g_name := str(tgrp.get("name", "Group"))
		if act_tid.is_empty():
			UiIcons.apply_button_icon(gb, "plus", tool_icon_px)
			gb.tooltip_text = "%s (Empty)" % g_name
			gb.modulate = Color(1, 1, 1, 0.6)
		else:
			UiIcons.apply_button_icon(gb, _get_tool_id_icon(active_c, act_tid), tool_icon_px)
			gb.tooltip_text = "%s: %s · Click again to switch" % [g_name, _get_tool_id_label(act_tid)]
			_mark_choice(gb, not preset_active and _is_toolbar_group_selected(active_c, gid))
		var badge := gb.find_child("GroupBadge", false, false) as Control
		if badge != null:
			badge.queue_redraw()

	var dashed_on := active_c.line_dashed
	if not active_c.selected_strokes.is_empty():
		dashed_on = active_c.selected_strokes[0].is_dashed
	_mark_choice(btn_dashed, dashed_on)
	if _extra_tool_btns.has("sticker"):
		_mark_choice(_extra_tool_btns["sticker"], active_c.stamp_tex != null)
	_sync_tool_windows(active_c)
	if active_c.stamp_tex == null and not _stamp_now.is_empty():
		_disarm_stamp.call_deferred()
	for eid in ["undo", "redo"]:
		if _extra_tool_btns.has(eid):
			_dim_button(_extra_tool_btns[eid], not (active_c.undo_stack if eid == "undo" else active_c.redo_stack).is_empty(), 0.85)

	# Highlight active color button with a crisp high-contrast check icon (with halo) + ring
	var show_color_ring := _is_color_ring_visible(active_c)
	var active_col_idx := active_c.get_active_color_index()
	var adapt_swatches := active_c.dark_mode and active_c.current_tool != InkCanvas.Tool.HIGHLIGHTER and active_c.current_tool != InkCanvas.Tool.HULL_HIGHLIGHTER
	for i in range(color_buttons.size()):
		var cb := color_buttons[i]
		var style: StyleBoxFlat = cb.get_theme_stylebox("normal").duplicate()
		if i < palette_colors.size():
			style.bg_color = InkCanvas.dark_adapt_color(palette_colors[i]) if adapt_swatches else palette_colors[i]
		style.set_corner_radius_all(theme_btn_rad)
		_rim_swatch(style, theme_pal)
		if show_color_ring and i == active_col_idx:
			style.set_expand_margin_all(0.0)
			var sc := style.bg_color
			cb.icon = UiIcons.make_swatch_check_icon(sc, check_px)
			cb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cb.add_theme_color_override("icon_normal_color", Color.WHITE)
			cb.add_theme_color_override("icon_hover_color", Color.WHITE)
			cb.add_theme_color_override("icon_pressed_color", Color.WHITE)
		else:
			style.set_expand_margin_all(0.0)
			cb.icon = null
		var shape := str(theme_pal.get("swatch", ""))
		cb.set_meta("sw", {"kind": shape, "color": style.bg_color, "on": show_color_ring and i == active_col_idx, "no": i})
		style.bg_color = _seen(style.bg_color)
		style.draw_center = shape == ""
		if shape != "":
			cb.icon = null
			style.set_border_width_all(0)
		if not cb.has_meta("_sw_drawn"):
			cb.set_meta("_sw_drawn", true)
			cb.draw.connect(_draw_swatch.bind(cb))
		cb.queue_redraw()
		cb.add_theme_stylebox_override("normal", style)
		cb.add_theme_stylebox_override("hover", style)
		cb.add_theme_stylebox_override("pressed", style)
	_syncing_toolbar = false


# ---------------------------------------------------------------- Multi-Tab Management

func _create_canvas_tab(nb: String, title: String, load_from_disk: bool = true, defer_disk_load: bool = false, rebuild_tabs: bool = true) -> int:
	var c := InkCanvas.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.set_show_internal_toolbar(false)
	c.notes_manager = notes_manager
	c.current_notebook = nb
	c.current_note = title
	c.set_palette(palette_colors)
	_apply_all_settings_to_canvas(c, true)
	c._skip_ready_load = true

	c.canvas_activated.connect(func():
		if _any_popup_visible():
			_hide_all_popups()
		if _renaming_tab_idx != -1 and _rename_line_edit != null:
			_commit_inline_rename.call_deferred(_rename_line_edit.text)
		var idx := canvases.find(c)
		if idx != -1 and idx != active_tab_idx:
			_activate_tab(idx)
	)
	c.tool_changed.connect(_sync_toolbar)
	_connect_canvas_assist(c)
	c.tool_shortcut_requested.connect(_on_canvas_tool_shortcut)
	c.pdf_view_changed.connect(_sync_pdf_nav_ui)
	c.popup_toolbar_edit_requested.connect(_on_canvas_popup_toolbar_edit_requested)
	c.popup_toolbar_items_changed.connect(_on_canvas_popup_toolbar_items_changed)
	c.save_sticker_requested.connect(_save_selection_as_sticker)
	c.formula_read.connect(func() -> void:
		c._set_tool(_share_back)
		_sync_toolbar()
	)
	c.graph_wanted.connect(func(f: String) -> void:
		_open_tool_window("graph")
		_tool_windows["graph"].take_formula(f)
	)
	c.share_requested.connect(share_picture)
	c.link_followed.connect(func(was: Vector2, z: float):
		var cref: WeakRef = weakref(c)
		_assist.notify_user("Followed a link", "Back", func():
			var target: InkCanvas = cref.get_ref()
			if target != null:
				target.animate_view_to(was, z)
		, false, 8.0)
	)
	c.note_link_followed.connect(follow_note_link)
	c.note_wanted.connect(_ask_for_note.bind(c))
	c.brush_shape_requested.connect(_use_selection_as_brush)
	c.shortcut_action.connect(func(id: String): _on_shortcut_action(id, c))
	c.layer_blocked.connect(func(msg: String): if _assist != null: _assist.notify_user(msg))
	c.wants_to_say.connect(func(msg: String): if _assist != null: _assist.notify_user(msg, "", Callable(), false, 4.5))
	c.color_picked.connect(func(col: Color): _on_color_picked(col, c))
	c.insert_requested.connect(_on_insert_requested)
	_give_page_menu(c)
	c.stamp_placed.connect(func(at: Vector2): _on_stamp_placed(at, c))
	c.send_to_formula_sheet_requested.connect(_on_canvas_send_to_formula_sheet_requested)
	c.drag_duplicate_moved_global.connect(_on_drag_duplicate_moved_global)
	c.drag_move_moved_global.connect(_on_drag_move_moved_global)

	canvases.append(c)
	c.visible = false
	split_container.add_child(c)
	c.apply_ui_theme(_get_active_theme_def())
	if load_from_disk and defer_disk_load:
		c._deferred_disk_load = true
		c._update_title_label()
	elif load_from_disk:
		c.load_notes()
		_apply_note_pen_preset(c)
	else:
		c._update_title_label()

	if rebuild_tabs:
		_rebuild_tabs_ui()
	return canvases.size() - 1


func _transfer_payload_to_canvas(dst: InkCanvas, payload: Dictionary, gpos: Vector2) -> void:
	var has_items := (
		not (payload.get("strokes", []) as Array).is_empty()
		or not (payload.get("images", []) as Array).is_empty()
		or not (payload.get("texts", []) as Array).is_empty()
	)
	if not has_items:
		return
	dst.accept_drag_duplicate_payload(payload, gpos)
	var idx := canvases.find(dst)
	if idx != -1 and idx != active_tab_idx:
		if active_tab_idx >= 0 and active_tab_idx < canvases.size():
			_recent_tab_idx = active_tab_idx
			canvases[active_tab_idx].is_active_canvas = false
		active_tab_idx = idx
		dst.is_active_canvas = true
		_apply_note_pen_preset(dst)
		_rebuild_tabs_ui.call_deferred()
		_sync_toolbar.call_deferred()


func _on_drag_duplicate_moved_global(src: InkCanvas, gpos: Vector2) -> void:
	for dst in canvases:
		if dst == src or not dst.visible:
			continue
		if dst.get_global_rect().has_point(gpos):
			_transfer_payload_to_canvas(dst, src.detach_drag_duplicate_payload(), gpos)
			return


func _on_drag_move_moved_global(src: InkCanvas, gpos: Vector2, touch_idx: int) -> void:
	for dst in canvases:
		if dst == src or not dst.visible:
			continue
		if dst.get_global_rect().has_point(gpos):
			_transfer_payload_to_canvas(dst, src.detach_drag_move_payload(touch_idx), gpos)
			return


func _find_open_tab(nb: String, title: String) -> int:
	var clean_nb := notes_manager.sanitize_folder_path(nb) if notes_manager != null else nb
	var clean := notes_manager.sanitize_name(title) if notes_manager != null else title
	for i in range(canvases.size()):
		if canvases[i].current_notebook == clean_nb and canvases[i].current_note == clean:
			return i
	return -1


# What a new note is called, if its name isn't a number.
static func name_for_new_note() -> String:
	if Tuning.note_name < 0.5:
		return ""
	var d := Time.get_datetime_dict_from_system()
	var day := "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]
	return day if Tuning.note_name < 1.5 else "%s %02d.%02d" % [day, d["hour"], d["minute"]]


func _generate_unique_quick_note_title(nb: String) -> String:
	var num := 1
	var plain := name_for_new_note()
	while true:
		var cand := "Quick Note %d" % num if plain == "" else (plain if num == 1 else "%s (%d)" % [plain, num])
		var conflict := false
		for c in canvases:
			if c.current_notebook == nb and c.current_note == cand:
				conflict = true
				break
		if not conflict and notes_manager != null and FileAccess.file_exists(notes_manager.get_note_path(nb, cand)):
			conflict = true
		if not conflict:
			return cand
		num += 1
	return "Quick Note"


func _on_new_tab_pressed() -> void:
	_hide_all_popups()
	var active_c := get_active_canvas()
	var nb := active_c.current_notebook if active_c != null else default_notebook
	var title := _generate_unique_quick_note_title(nb)
	var new_idx := _create_canvas_tab(nb, title, false)
	if not pen_presets.is_empty():
		var cur_p_idx := clampi(int(_active_preset_indices.get("pen", 0)), 0, pen_presets.size() - 1)
		var cur_pen_val: float = pen_presets[cur_p_idx]
		canvases[new_idx].saved_pen_preset_size = cur_pen_val
		canvases[new_idx].brush_size = cur_pen_val
	canvases[new_idx].save_notes(true)
	_activate_tab(new_idx)


func _activate_tab(idx: int) -> void:
	if idx < 0 or idx >= canvases.size():
		return
	if idx == active_tab_idx and (current_mode != ViewMode.SPLIT or idx == split_left_idx or idx == split_right_idx):
		if _any_popup_visible():
			_hide_all_popups()
		return
	if active_tab_idx != idx:
		var prev_c := get_active_canvas()
		if prev_c != null and prev_c._is_editing_text():
			prev_c._commit_text_edit()
		if active_tab_idx >= 0 and active_tab_idx < canvases.size():
			_recent_tab_idx = active_tab_idx

	if current_mode == ViewMode.SPLIT:
		if idx != split_left_idx and idx != split_right_idx:
			if active_tab_idx == split_left_idx:
				split_left_idx = idx
			else:
				split_right_idx = idx
	active_tab_idx = idx
	if notes_manager != null and idx >= 0 and idx < canvases.size():
		notes_manager.mark_note_opened(canvases[idx].current_notebook, canvases[idx].current_note)
	_update_view_mode_layout()
	_hide_all_popups()
	_sync_assist_to_tab()


func _sync_assist_to_tab() -> void:
	if _assist != null and get_active_canvas() != null:
		_assist.show_turn(get_active_canvas().turned())
	_sync_history_buttons()
	var c := get_active_canvas()
	_assist.set_off_content(c != null and c.is_off_content())


func _close_tab(idx: int, save_before_close: bool = true) -> void:
	if idx < 0 or idx >= canvases.size():
		return
	if _renaming_tab_idx == idx:
		_renaming_tab_idx = -1
	elif _renaming_tab_idx > idx:
		_renaming_tab_idx -= 1

	var target := canvases[idx]
	if target != null:
		target._suppress_exit_save = true
		if save_before_close:
			target.save_notes(true)
		if target.get_parent() != null:
			target.get_parent().remove_child(target)
		target.queue_free()
	canvases.remove_at(idx)

	if canvases.is_empty():
		current_mode = ViewMode.TABS
		split_left_idx = -1
		split_right_idx = -1
		_recent_tab_idx = -1
		active_tab_idx = -1
		_hide_all_popups(true)
		_rebuild_tabs_ui()
		_sync_toolbar()
		if notes_manager != null:
			notes_manager.can_close_to_canvas = false
			notes_manager.open_manager()
		return

	# Remap recent_tab_idx
	if _recent_tab_idx == idx:
		_recent_tab_idx = -1
	elif _recent_tab_idx > idx:
		_recent_tab_idx -= 1

	# Remap split indices
	if current_mode == ViewMode.SPLIT:
		if idx == split_left_idx or idx == split_right_idx or canvases.size() < 2:
			var survivor := split_right_idx if idx == split_left_idx else split_left_idx
			if survivor > idx:
				survivor -= 1
			_exit_split_keep(clampi(survivor, 0, canvases.size() - 1))
			return
		else:
			if split_left_idx > idx:
				split_left_idx -= 1
			if split_right_idx > idx:
				split_right_idx -= 1

	if active_tab_idx == idx:
		active_tab_idx = clampi(idx, 0, canvases.size() - 1)
	elif active_tab_idx > idx:
		active_tab_idx -= 1

	_update_view_mode_layout()
	_sync_assist_to_tab()


func _start_inline_rename(idx: int) -> void:
	if idx < 0 or idx >= canvases.size():
		return
	_hide_all_popups()
	_renaming_tab_idx = idx
	_rebuild_tabs_ui()
	if _rename_line_edit != null and _rename_line_edit.is_inside_tree():
		_rename_line_edit.grab_focus()
		_rename_line_edit.select_all()


func _commit_inline_rename(new_text: String) -> void:
	if _renaming_tab_idx == -1:
		return
	var idx := _renaming_tab_idx
	_renaming_tab_idx = -1
	_rename_line_edit = null
	if idx < 0 or idx >= canvases.size():
		_rebuild_tabs_ui()
		return
	var c := canvases[idx]
	var clean := notes_manager.sanitize_name(new_text) if notes_manager != null else new_text.strip_edges()
	if clean != "" and clean != c.current_note:
		var dup_tab := _find_open_tab(c.current_notebook, clean)
		if dup_tab != -1 or not c.rename_current_note(clean):
			_assist.notify_user("There is already a note with this name here")
	_rebuild_tabs_ui()
	_sync_toolbar()
	call_deferred("_update_canvas_top_bar_offsets")
	_save_workspace()


func _cancel_inline_rename() -> void:
	_renaming_tab_idx = -1
	_rename_line_edit = null
	_rebuild_tabs_ui()


func _rebuild_tabs_ui() -> void:
	if tab_strip == null or _rebuilding_tabs:
		return
	_rebuilding_tabs = true
	_sync_title_block()
	_tab_pill_map.clear()
	_rename_line_edit = null
	for ch in tab_strip.get_children():
		tab_strip.remove_child(ch)
		ch.queue_free()

	var compact_tabs := bool(workspace_settings.get("tab_compact_mode", false))
	var is_binder := tabs_at in ["binder_left", "binder_right"]
	var is_ribbon := tabs_at == "strip_ribbon"
	_update_safe_area_top_padding()
	var sc_h := _get_tab_scroll_height()
	if tab_scroll != null:
		tab_scroll.custom_minimum_size.y = (sc_h + 14.0) if is_ribbon else (sc_h if tabs_at in ["top", "bottom", "floating_top", "floating_bottom"] else 0.0)
	if tab_strip != null:
		tab_strip.add_theme_constant_override("separation", 4 if (is_binder or is_ribbon) else roundi(Tuning.ui_tab_gap))
	if btn_new_tab != null:
		btn_new_tab.custom_minimum_size = Vector2(26, 26) if (compact_tabs or is_binder) else Vector2(38, 36)
		btn_new_tab.add_theme_font_size_override("font_size", 14 if (compact_tabs or is_binder) else 16)
	var top_btn_sz := Vector2(28, 26) if compact_tabs else Vector2(32, 30)
	var top_icon_px := 16.0 if compact_tabs else 18.0
	for pair in [
		[btn_back_notes, "arrow_left"],
		[btn_undo, "undo"],
		[btn_redo, "redo"],
		[btn_finger_draw, "finger_draw"],
		[btn_pdf_outline, "outline"],
		[btn_add_sel_to_outline, "plus"],
		[btn_settings, "more_vertical"],
	]:
		var tb_top: Button = pair[0]
		if tb_top != null:
			tb_top.custom_minimum_size = top_btn_sz
			UiIcons.apply_button_icon(tb_top, str(pair[1]), top_icon_px)
	if _add_sel_outline_slot != null:
		_add_sel_outline_slot.custom_minimum_size = top_btn_sz
	if edit_pdf_page != null:
		edit_pdf_page.custom_minimum_size.y = 22.0 if compact_tabs else 26.0
	# Beside the page there is little room, and a double tap renames as well.
	var show_ren_btn := bool(workspace_settings.get("tab_show_rename_btn", true)) and tabs_at in ["top", "bottom", "floating_top", "floating_bottom"]
	var show_cls_btn := bool(workspace_settings.get("tab_show_close_btn", true)) and not is_binder and not is_ribbon
	if tabs_at == "corner_drawer":
		_setup_tab_drawer()
		_rebuild_tab_drawer()
	var tab_font_sz := maxi(8, roundi(Tuning.ui_tab_text) - (2 if compact_tabs else 0))
	var tab_icon_px := 13.0 if compact_tabs else 15.0
	var tab_btn_sz := Vector2(22, 22) if compact_tabs else Vector2(28, 28)

	for i in range(canvases.size()):
		var c := canvases[i]
		var idx := i
		var is_active := (i == active_tab_idx)
		var is_left := (current_mode == ViewMode.SPLIT and i == split_left_idx)
		var is_right := (current_mode == ViewMode.SPLIT and i == split_right_idx)

		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_STOP
		pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pill.tooltip_text = "%s / %s · Drag to the edge to split" % [c.current_notebook, c.current_note]
		var pal := _get_active_theme_def()
		var ps := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		UiThemes.shape_tab(ps, pal, "open" if is_active else ("side" if is_left or is_right else ""))
		Stage.turn(ps, tabs_at)
		if is_active:
			pill.draw.connect(func(): UiThemes.paint_tab(pill, pal))
		if is_ribbon:
			var r_col: Color = (pal.get("inks", [pal["accent"]]) as Array)[idx % maxi(1, (pal.get("inks", [pal["accent"]]) as Array).size())] if pal.has("inks") and not (pal["inks"] as Array).is_empty() else Color(pal["accent"], 1.0)
			ps.bg_color = r_col if is_active else Color(r_col, 0.72)
			ps.border_color = Color(pal["border"], 1.0)
			ps.set_border_width_all(1)
			ps.border_width_top = 0
			ps.set_corner_radius_all(0)
			pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			pill.custom_minimum_size = Vector2(58, 48 if is_active else 36)
			pill.draw.connect(func():
				var s := pill.size
				var notch_c := Color(pal["browser_bg"], 1.0)
				pill.draw_colored_polygon([Vector2(0, s.y + 1), Vector2(s.x * 0.5, s.y - 8), Vector2(s.x, s.y + 1)], notch_c)
			)
		elif is_binder:
			pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pill.custom_minimum_size = Vector2(58, 42)
			ps.content_margin_left = 6
			ps.content_margin_right = 6
			ps.content_margin_top = 6
			ps.content_margin_bottom = 6
			if is_active:
				if tabs_at == "binder_left":
					ps.border_width_right = 4
				else:
					ps.border_width_left = 4
				ps.border_color = pal["accent"]
		elif str(pal.get("tab_style", "")) == "folder":
			pill.size_flags_vertical = Control.SIZE_SHRINK_END if tabs_at == "top" else Control.SIZE_SHRINK_BEGIN
			if tabs_at == "left":
				ps.expand_margin_right += 12.0
			elif tabs_at == "right":
				ps.expand_margin_left += 12.0
		if tabs_at in ["left", "right"]:
			pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not is_binder:
			ps.content_margin_left = 8 if (compact_tabs or is_ribbon) else 14
			ps.content_margin_right = 5 if (compact_tabs or is_ribbon) else 8
			var tab_v := maxf(0.0, (2.0 if compact_tabs else 6.0) + Tuning.ui_tab_h * 0.5)
			ps.content_margin_top = 4.0 if is_ribbon else tab_v
			ps.content_margin_bottom = (10.0 if is_ribbon else tab_v)
		pill.add_theme_stylebox_override("panel", ps)

		var hb := HBoxContainer.new()
		hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_theme_constant_override("separation", 4 if compact_tabs else 6)
		pill.add_child(hb)

		if is_left or is_right:
			hb.add_child(UiIcons.make_icon_rect("panel_left" if is_left else "panel_right", 13.0 if compact_tabs else 14.0, pal["accent"]))

		var fhex := notes_manager.get_folder_color(c.current_notebook) if notes_manager != null else ""
		if fhex != "":
			var fg := NotesManager._FolderGlyph.new(12.0 if compact_tabs else 14.0)
			fg.set_color(fhex)
			hb.add_child(fg)

		if _renaming_tab_idx == idx:
			var le := LineEdit.new()
			le.text = c.current_note
			le.custom_minimum_size = Vector2(130, 22 if compact_tabs else 26)
			le.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			le.expand_to_text_length = true
			le.text_submitted.connect(func(txt: String): _commit_inline_rename.call_deferred(txt))
			le.focus_exited.connect(func():
				if not _rebuilding_tabs and _renaming_tab_idx == idx:
					_commit_inline_rename.call_deferred(le.text)
			)
			_rename_line_edit = le
			hb.add_child(le)
		else:
			var lbl_t := Label.new()
			lbl_t.text = c.current_note if is_binder else (("%02d" % [idx + 1]) if is_ribbon else c.current_note)
			lbl_t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lbl_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if (is_binder or is_ribbon) else HORIZONTAL_ALIGNMENT_LEFT
			lbl_t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			lbl_t.add_theme_font_size_override("font_size", 11 if is_binder else tab_font_sz)
			if is_binder:
				# Two lines of the name instead of its first letters
				lbl_t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				lbl_t.max_lines_visible = 2
				lbl_t.custom_minimum_size.y = ceilf(lbl_t.get_theme_font("font").get_height(UiIcons.whole_text(11))) * 2.0
				lbl_t.add_theme_constant_override("line_spacing", -2)
			if compact_tabs and not is_binder and not is_ribbon:
				lbl_t.custom_minimum_size.x = minf(110.0, lbl_t.get_theme_font("font").get_string_size(c.current_note, HORIZONTAL_ALIGNMENT_LEFT, -1, tab_font_sz).x + 2.0)
				lbl_t.clip_text = true
				lbl_t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			if tabs_at in ["left", "right", "binder_left", "binder_right"]:
				lbl_t.custom_minimum_size.x = 20.0
				lbl_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				lbl_t.clip_text = true
				lbl_t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			var ink_t := Color.WHITE if (is_ribbon and Color(ps.bg_color).get_luminance() < 0.55) else (Color.BLACK if is_ribbon else (Color.WHITE if (is_active or is_left or is_right) else Color(1.0, 1.0, 1.0, 0.72)))
			lbl_t.modulate = ink_t
			hb.add_child(lbl_t)

		if show_ren_btn:
			var b_ren := Button.new()
			UiIcons.apply_button_icon(b_ren, "pen", tab_icon_px)
			b_ren.flat = true
			b_ren.focus_mode = Control.FOCUS_NONE
			b_ren.custom_minimum_size = tab_btn_sz
			b_ren.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b_ren.tooltip_text = "Rename Note"
			b_ren.modulate = Color(1.0, 1.0, 1.0, 0.78)
			b_ren.pressed.connect(func(): _start_inline_rename(idx))
			hb.add_child(b_ren)

		if show_cls_btn:
			var b_close := Button.new()
			UiIcons.apply_button_icon(b_close, "close", tab_icon_px)
			b_close.flat = true
			b_close.focus_mode = Control.FOCUS_NONE
			b_close.custom_minimum_size = tab_btn_sz
			b_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b_close.tooltip_text = "Close Tab"
			b_close.modulate = Color(1.0, 1.0, 1.0, 0.85)
			b_close.pressed.connect(func(): _close_tab(idx, true))
			hb.add_child(b_close)

		pill.gui_input.connect(func(ev: InputEvent):
			if _renaming_tab_idx == idx:
				return
			if ev is InputEventMouseButton:
				var mb := ev as InputEventMouseButton
				if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
					if mb.double_click:
						_start_inline_rename(idx)
						return
					_tab_drag_idx = idx
					_tab_drag_start = get_global_mouse_position()
					_tab_dragging = false
					_tab_bar_scrolling = false
					_tab_bar_scroll_start_x = _tab_drag_start.x
					_tab_bar_scroll_start_val = 0 if tab_scroll == null else (tab_scroll.scroll_horizontal if tabs_at in ["top", "bottom"] else tab_scroll.scroll_vertical)
					_tab_drop_zone = ""
					_tab_reorder_target_idx = -1
					if _tab_hold_timer != null:
						_tab_hold_timer.start()
				elif mb.button_index == MOUSE_BUTTON_MIDDLE and mb.pressed:
					_close_tab(idx, true)
		)

		tab_strip.add_child(pill)
		_tab_pill_map.append(pill)
	_rebuilding_tabs = false
	_update_single_tab_mode()
	call_deferred("_layout_floating_tabs")
	call_deferred("_layout_floating_hud")


func _on_tab_hold_timeout() -> void:
	if _tab_drag_idx < 0 or _tab_bar_scrolling or _tab_dragging:
		return
	var gpos := get_global_mouse_position()
	if gpos.distance_to(_tab_drag_start) > 14.0:
		return
	_tab_dragging = true
	if _tab_drag_idx < _tab_pill_map.size() and is_instance_valid(_tab_pill_map[_tab_drag_idx]):
		_tab_pill_map[_tab_drag_idx].modulate.a = 0.55
	if tab_panel != null and tab_panel.get_global_rect().grow(18.0).has_point(gpos):
		_update_tab_reorder_indicator(gpos)
	if split_drop_overlay != null:
		split_drop_overlay.queue_redraw()


func _update_tab_reorder_indicator(gpos: Vector2) -> void:
	if _tab_drop_indicator == null or _tab_pill_map.is_empty():
		_tab_reorder_target_idx = -1
		if _tab_drop_indicator != null:
			_tab_drop_indicator.visible = false
		return
	var insert_i := _tab_pill_map.size()
	if tabs_at in ["left", "right"]:
		var y := 0.0
		var pill_r := Rect2()
		for i in range(_tab_pill_map.size()):
			var p := _tab_pill_map[i]
			if not is_instance_valid(p):
				continue
			pill_r = p.get_global_rect()
			if gpos.y < pill_r.get_center().y:
				insert_i = i
				y = pill_r.position.y - 4.0
				break
			y = pill_r.end.y + 2.0
		_tab_reorder_target_idx = insert_i
		_tab_drop_indicator.position = Vector2(pill_r.position.x, y)
		_tab_drop_indicator.size = Vector2(pill_r.size.x, 3.0)
		_tab_drop_indicator.visible = true
		return
	var line_x := 0.0
	var line_y := 0.0
	var line_h := 34.0
	for i in range(_tab_pill_map.size()):
		var p := _tab_pill_map[i]
		if not is_instance_valid(p):
			continue
		var pr := p.get_global_rect()
		line_y = pr.position.y
		line_h = maxf(24.0, pr.size.y)
		if gpos.x < pr.get_center().x:
			insert_i = i
			line_x = pr.position.x - 4.0
			break
		line_x = pr.end.x + 2.0
	_tab_reorder_target_idx = insert_i
	if tab_scroll != null:
		var sr := tab_scroll.get_global_rect()
		line_x = clampf(line_x, sr.position.x, sr.end.x - 3.0)
	_tab_drop_indicator.position = Vector2(line_x, line_y)
	_tab_drop_indicator.size = Vector2(3.0, line_h)
	_tab_drop_indicator.visible = true


func _reorder_tab(from_idx: int, insert_idx: int) -> void:
	if from_idx < 0 or from_idx >= canvases.size():
		return
	var clamped_ins := clampi(insert_idx, 0, canvases.size())
	var to_idx := clamped_ins if clamped_ins <= from_idx else clamped_ins - 1
	if to_idx == from_idx or to_idx < 0 or to_idx >= canvases.size():
		return
	var active_c := canvases[active_tab_idx] if (active_tab_idx >= 0 and active_tab_idx < canvases.size()) else null
	var left_c := canvases[split_left_idx] if (split_left_idx >= 0 and split_left_idx < canvases.size()) else null
	var right_c := canvases[split_right_idx] if (split_right_idx >= 0 and split_right_idx < canvases.size()) else null
	var recent_c := canvases[_recent_tab_idx] if (_recent_tab_idx >= 0 and _recent_tab_idx < canvases.size()) else null

	var moved := canvases[from_idx]
	canvases.remove_at(from_idx)
	canvases.insert(to_idx, moved)

	if active_c != null:
		active_tab_idx = canvases.find(active_c)
	if left_c != null:
		split_left_idx = canvases.find(left_c)
	if right_c != null:
		split_right_idx = canvases.find(right_c)
	if recent_c != null:
		_recent_tab_idx = canvases.find(recent_c)
	_update_view_mode_layout()


# ---------------------------------------------------------------- Split Layout, Drag-to-Split & Edge-Collapse

func _on_split_drag_started() -> void:
	_split_dragging = true
	_split_collapse_side = ""
	if current_mode == ViewMode.SPLIT:
		var full_sz: Vector2 = split_container.size if split_container != null else get_viewport_rect().size
		if split_left_idx >= 0 and split_left_idx < canvases.size():
			canvases[split_left_idx].set_live_resizing(true, full_sz, false)
		if split_right_idx >= 0 and split_right_idx < canvases.size():
			canvases[split_right_idx].set_live_resizing(true, full_sz, not split_container.vertical)


func _get_collapse_threshold_px(total_w: float) -> float:
	return clampf(total_w * 0.12, 48.0, 120.0)


func _evaluate_split_collapse(offset: int) -> String:
	if current_mode != ViewMode.SPLIT or split_container == null:
		return ""
	if split_left_idx < 0 or split_right_idx < 0 or split_left_idx >= canvases.size() or split_right_idx >= canvases.size():
		return ""
	var ax := int(split_container.vertical)
	var total_w := maxf(1.0, split_container.size[ax])
	var thresh := _get_collapse_threshold_px(total_w)
	var est_left := total_w * 0.5 + float(offset)
	var est_right := total_w * 0.5 - float(offset)
	var left_w := minf(est_left, canvases[split_left_idx].size[ax] if canvases[split_left_idx].size[ax] > 0.0 else est_left)
	var right_w := minf(est_right, canvases[split_right_idx].size[ax] if canvases[split_right_idx].size[ax] > 0.0 else est_right)
	if left_w <= thresh:
		return "left"
	elif right_w <= thresh:
		return "right"
	return ""


func _on_split_dragged(offset: int) -> void:
	if current_mode != ViewMode.SPLIT:
		return
	_split_dragging = true
	_saved_split_offset = offset
	if split_right_idx >= 0 and split_right_idx < canvases.size():
		canvases[split_right_idx]._sync_live_resize_offset()
		canvases[split_right_idx]._sync_live_resize_offset.call_deferred()
	_split_collapse_side = _evaluate_split_collapse(offset)
	if split_drop_overlay != null:
		split_drop_overlay.queue_redraw()


func _on_split_drag_ended() -> void:
	_split_dragging = false
	if split_left_idx >= 0 and split_left_idx < canvases.size():
		canvases[split_left_idx].set_live_resizing(false)
	if split_right_idx >= 0 and split_right_idx < canvases.size():
		canvases[split_right_idx].set_live_resizing(false)
	_saved_split_offset = split_container.split_offset
	# Halves and thirds are easy to hit.
	var len := maxf(1.0, split_container.size[int(split_container.vertical)])
	for part: float in [1.0 / 3.0, 0.5, 2.0 / 3.0]:
		if absf(_saved_split_offset / len + 0.5 - part) < 0.025:
			_saved_split_offset = roundi((part - 0.5) * len)
			split_container.split_offset = _saved_split_offset
	_split_part = _saved_split_offset / len + 0.5
	var collapse := _evaluate_split_collapse(_saved_split_offset)
	if collapse == "":
		collapse = _split_collapse_side
	_split_collapse_side = ""
	if split_drop_overlay != null:
		split_drop_overlay.queue_redraw()
	if collapse == "left":
		_exit_split_keep(split_right_idx)
	elif collapse == "right":
		_exit_split_keep(split_left_idx)


func _restore_split_offset() -> void:
	if current_mode == ViewMode.SPLIT and split_container != null and split_container.size.x > 10.0:
		if _split_part > 0.0:
			# The same share after turning the device or resizing the window
			_saved_split_offset = roundi((_split_part - 0.5) * split_container.size[int(split_container.vertical)])
		split_container.split_offset = _saved_split_offset


func _exit_split_keep(keep_idx: int) -> void:
	current_mode = ViewMode.TABS
	split_left_idx = -1
	split_right_idx = -1
	_split_dragging = false
	_split_collapse_side = ""
	_saved_split_offset = 0
	if split_container != null:
		split_container.split_offset = 0
	if not canvases.is_empty():
		active_tab_idx = clampi(keep_idx, 0, canvases.size() - 1)
	else:
		active_tab_idx = 0
	_update_view_mode_layout()


func _apply_tab_drop(tab_idx: int, zone: String) -> void:
	if tab_idx < 0 or tab_idx >= canvases.size():
		return
	if zone == "center":
		_exit_split_keep(tab_idx)
		return
	if canvases.size() < 2:
		return

	var prev_other := active_tab_idx if active_tab_idx != tab_idx else _recent_tab_idx
	if prev_other < 0 or prev_other >= canvases.size() or prev_other == tab_idx:
		prev_other = 1 if tab_idx == 0 else 0

	var was_split := (current_mode == ViewMode.SPLIT)
	if zone == "left":
		if was_split and split_left_idx >= 0 and split_right_idx >= 0:
			if tab_idx == split_right_idx:
				var tmp := split_left_idx
				split_left_idx = split_right_idx
				split_right_idx = tmp
			else:
				split_left_idx = tab_idx
		else:
			split_left_idx = tab_idx
			split_right_idx = prev_other
		current_mode = ViewMode.SPLIT
		active_tab_idx = tab_idx
		if not was_split:
			_saved_split_offset = 0
			_split_part = 0.5
			if split_container != null:
				split_container.split_offset = 0
		_update_view_mode_layout()
	elif zone == "right":
		if was_split and split_left_idx >= 0 and split_right_idx >= 0:
			if tab_idx == split_left_idx:
				var tmp := split_right_idx
				split_right_idx = split_left_idx
				split_left_idx = tmp
			else:
				split_right_idx = tab_idx
		else:
			split_right_idx = tab_idx
			split_left_idx = prev_other
		current_mode = ViewMode.SPLIT
		active_tab_idx = tab_idx
		if not was_split:
			_saved_split_offset = 0
			_split_part = 0.5
			if split_container != null:
				split_container.split_offset = 0
		_update_view_mode_layout()


func _draw_split_drop_overlay() -> void:
	if canvas_area == null:
		return
	var w := canvas_area.size.x
	var h := canvas_area.size.y

	# Split divider edge-collapse feedback
	if _split_dragging and _split_collapse_side != "" and current_mode == ViewMode.SPLIT:
		var cr := Rect2(8.0, 8.0, w * 0.25, h - 16.0) if _split_collapse_side == "left" else Rect2(w * 0.75 - 8.0, 8.0, w * 0.25, h - 16.0)
		if split_container.vertical:
			cr = Rect2(8.0, 8.0, w - 16.0, h * 0.25) if _split_collapse_side == "left" else Rect2(8.0, h * 0.75 - 8.0, w - 16.0, h * 0.25)
		split_drop_overlay.draw_rect(cr, Color(0.92, 0.30, 0.30, 0.18), true)
		split_drop_overlay.draw_rect(cr, Color(0.95, 0.35, 0.35, 0.85), false, 2.5)
		var cf: Font = (theme.default_font if (theme != null and theme.default_font != null) else ThemeDB.fallback_font)
		if cf != null:
			var clbl := "Release to close pane"
			var csz := cf.get_string_size(clbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
			split_drop_overlay.draw_string(cf, cr.get_center() - Vector2(csz.x * 0.5, -csz.y * 0.25), clbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.95, 0.3, 0.3))
		return

	if not _tab_dragging:
		return
	var zone_rect := Rect2()
	var zone_label := ""
	if _tab_drop_zone == "left":
		zone_rect = Rect2(8.0, 8.0, w * 0.5 - 12.0, h - 16.0)
		zone_label = "Left"
		if split_goes_down():
			zone_rect = Rect2(8.0, 8.0, w - 16.0, h * 0.5 - 12.0)
			zone_label = "Top"
	elif _tab_drop_zone == "right":
		zone_rect = Rect2(w * 0.5 + 4.0, 8.0, w * 0.5 - 12.0, h - 16.0)
		zone_label = "Right"
		if split_goes_down():
			zone_rect = Rect2(8.0, h * 0.5 + 4.0, w - 16.0, h * 0.5 - 12.0)
			zone_label = "Bottom"
	elif _tab_drop_zone == "center":
		zone_rect = Rect2(8.0, 8.0, w - 16.0, h - 16.0)
		zone_label = "Single View"

	var pal := _get_active_theme_def()
	var acc: Color = pal["accent"]
	var txt_col: Color = pal["text"]
	var hud_bg: Color = pal["hud_bg"]
	var border_col: Color = pal["border"]
	var hud_rad := int(pal.get("hud_radius", 8))
	var bw := int(pal.get("border_w", 1))
	var draw_f: Font = (theme.default_font if (theme != null and theme.default_font != null) else ThemeDB.fallback_font)

	if zone_rect.size != Vector2.ZERO:
		var z_sb := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 12 if hud_rad > 0 else 1, 1.0 if hud_rad > 0 else 0.0)
		z_sb.bg_color = Color(acc.r, acc.g, acc.b, 0.16)
		z_sb.border_color = Color(acc.r, acc.g, acc.b, 0.88)
		z_sb.set_border_width_all(maxi(2, bw))
		z_sb.set_corner_radius_all(hud_rad)
		split_drop_overlay.draw_style_box(z_sb, zone_rect)
		if draw_f != null:
			var t_sz := draw_f.get_string_size(zone_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
			var tp := zone_rect.get_center() - Vector2(t_sz.x * 0.5, -t_sz.y * 0.25)
			split_drop_overlay.draw_string(draw_f, tp, zone_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, acc)

	# Dragging pill near cursor
	var lp := canvas_area.get_local_mouse_position()
	var tab_txt := canvases[_tab_drag_idx].current_note if (_tab_drag_idx >= 0 and _tab_drag_idx < canvases.size()) else "Tab"
	var pill_w := (draw_f.get_string_size(tab_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 22.0) if draw_f != null else maxf(80.0, tab_txt.length() * 8.0 + 20.0)
	var pill := Rect2(lp + Vector2(14, 14), Vector2(maxf(80.0, pill_w), 28.0))
	var p_sb := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 12 if hud_rad > 0 else 1, 1.0 if hud_rad > 0 else 0.0)
	p_sb.bg_color = hud_bg
	p_sb.border_color = acc
	p_sb.set_border_width_all(maxi(1, bw))
	p_sb.set_corner_radius_all(hud_rad)
	p_sb.shadow_size = int(pal.get("shadow_size", 0))
	p_sb.shadow_offset = pal.get("shadow_offset", Vector2.ZERO)
	p_sb.shadow_color = pal.get("shadow_color", Color(0, 0, 0, 0))
	split_drop_overlay.draw_style_box(p_sb, pill)
	if draw_f != null:
		split_drop_overlay.draw_string(draw_f, pill.position + Vector2(10, 19), tab_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, txt_col)


func _update_view_mode_layout() -> void:
	if notes_manager != null:
		notes_manager.can_close_to_canvas = not canvases.is_empty()
	if canvases.is_empty():
		_rebuild_tabs_ui()
		_sync_toolbar()
		return
	active_tab_idx = clampi(active_tab_idx, 0, canvases.size() - 1)

	var valid_split := (
		current_mode == ViewMode.SPLIT
		and canvases.size() >= 2
		and split_left_idx >= 0 and split_left_idx < canvases.size()
		and split_right_idx >= 0 and split_right_idx < canvases.size()
		and split_left_idx != split_right_idx
	)

	if not valid_split:
		current_mode = ViewMode.TABS
		split_left_idx = -1
		split_right_idx = -1
		for i in range(canvases.size()):
			var c := canvases[i]
			c.visible = (i == active_tab_idx)
			c.is_active_canvas = (i == active_tab_idx)
			c.set_tab_hibernated(not c.visible)
			if c.visible and c.ensure_loaded_from_disk():
				_apply_note_pen_preset(c)
	else:
		var left_c := canvases[split_left_idx]
		var right_c := canvases[split_right_idx]
		left_c.visible = true
		right_c.visible = true
		left_c.set_tab_hibernated(false)
		right_c.set_tab_hibernated(false)
		if left_c.ensure_loaded_from_disk():
			_apply_note_pen_preset(left_c)
		if right_c.ensure_loaded_from_disk():
			_apply_note_pen_preset(right_c)
		if split_container != null:
			split_container.vertical = split_goes_down()
			if left_c.get_index() != 0:
				split_container.move_child(left_c, 0)
			if right_c.get_index() != 1:
				split_container.move_child(right_c, 1)
		for i in range(canvases.size()):
			var c := canvases[i]
			if i != split_left_idx and i != split_right_idx:
				c.visible = false
				c.set_tab_hibernated(true)
			c.is_active_canvas = (i == active_tab_idx)
		if split_container != null:
			split_container.split_offset = _saved_split_offset
			call_deferred("_restore_split_offset")

	_rebuild_tabs_ui()
	_apply_note_pen_preset(get_active_canvas())
	_sync_toolbar()
	_place_split_grip.call_deferred()
	call_deferred("_update_canvas_top_bar_offsets")


# ---------------------------------------------------------------- Two notes at once

## One above the other. Until it is chosen, a tall window decides for it.
func split_goes_down() -> bool:
	var v: Variant = workspace_settings.get("split_down")
	return bool(v) if v != null else canvas_area != null and canvas_area.size.y > canvas_area.size.x * 1.15


func _place_split_grip() -> void:
	var on := current_mode == ViewMode.SPLIT and split_left_idx >= 0 and split_left_idx < canvases.size()
	if _split_grip == null:
		if not on:
			return
		_make_split_grip()
	_split_grip.visible = on
	if not on:
		_scroll_pair = []
		return
	var c := canvases[split_left_idx]
	var o := canvases[split_right_idx]
	if split_container.vertical:
		_split_grip.size = Vector2(76, 26)
		_split_grip.position = Vector2(c.size.x * 0.5 - 38.0, (c.position.y + c.size.y + o.position.y) * 0.5 - 13.0).round()
	else:
		_split_grip.size = Vector2(26, 76)
		_split_grip.position = Vector2((c.position.x + c.size.x + o.position.x) * 0.5 - 13.0, c.size.y * 0.5 - 38.0).round()
	_split_grip.queue_redraw()


func _make_split_grip() -> void:
	_split_grip = Button.new()
	_split_grip.focus_mode = Control.FOCUS_NONE
	_split_grip.tooltip_text = "Drag to resize, tap for more"
	for st in ["normal", "hover", "pressed"]:
		_split_grip.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_split_grip.draw.connect(func():
		var pal := _get_active_theme_def()
		var down := split_container.vertical
		var r := Rect2(Vector2(6, 8), _split_grip.size - Vector2(12, 16)) if not down else Rect2(Vector2(8, 6), _split_grip.size - Vector2(16, 12))
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		sb.bg_color = Color(pal["hud_bg"], 1.0)
		sb.border_color = Color(pal["accent"], 1.0) if _split_grip.is_hovered() or _split_dragging else pal["border"]
		sb.set_border_width_all(maxi(1, int(pal.get("border_w", 1))))
		sb.set_corner_radius_all(mini(7, int(pal.get("btn_radius", 6)) + 1))
		_split_grip.draw_style_box(sb, r)
		for i in [-1, 0, 1]:
			_split_grip.draw_circle(r.get_center() + (Vector2(i * 9.0, 0) if down else Vector2(0, i * 9.0)), 2.0, Color(pal["text"], 0.85), true, -1.0, true)
	)
	_split_grip.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				if ev.double_click:
					_split_to(0.5)
					return
				_grip_from = get_global_mouse_position()
				_grip_offset = split_container.split_offset
				_grip_dragged = false
			elif _grip_from != Vector2.INF:
				_grip_from = Vector2.INF
				if _grip_dragged:
					_on_split_drag_ended()
					_place_split_grip.call_deferred()
				else:
					_open_split_menu()
		elif ev is InputEventMouseMotion and _grip_from != Vector2.INF:
			var by := get_global_mouse_position() - _grip_from
			var d := by.y if split_container.vertical else by.x
			if not _grip_dragged:
				if absf(d) < 5.0:
					return
				_grip_dragged = true
				_on_split_drag_started()
			split_container.split_offset = _grip_offset + roundi(d)
			_on_split_dragged(split_container.split_offset)
	)
	canvas_area.add_child(_split_grip)
	canvas_area.move_child(_split_grip, _trail.get_index() + 1)


func _split_to(part: float) -> void:
	_split_part = part
	_restore_split_offset()
	_place_split_grip.call_deferred()


func _open_split_menu() -> void:
	var down := split_container.vertical
	var one := "Top" if down else "Left"
	var two := "Bottom" if down else "Right"
	var items := [["swap", "swap", "Swap Sides"], ["even", "split_h" if down else "split_v", "Same Size"], ["turn", "split_v" if down else "split_h", "Side by Side" if down else "One Above the Other"],
		["pair", "check" if not _scroll_pair.is_empty() else "vertical_space", "Scroll Together"], [], ["open", "folder_open", "Open Another Note Here"], ["x1", "close", "Close %s" % one], ["x2", "close", "Close %s" % two]]
	var s := preload("res://popup_sheet.gd").open(self, _split_grip.get_global_rect(), _get_active_theme_def(), items)
	s.chosen.connect(func(id: String):
		match id:
			"swap":
				var t := split_left_idx
				split_left_idx = split_right_idx
				split_right_idx = t
				_split_part = 1.0 - _split_part if _split_part > 0.0 else 0.5
				_update_view_mode_layout()
			"even": _split_to(0.5)
			"turn":
				workspace_settings["split_down"] = not down
				_update_view_mode_layout()
				_save_workspace()
			"pair":
				_scroll_pair = [] if not _scroll_pair.is_empty() else [null, Vector2.ZERO, 1.0]
				set_process(IOSBridge.is_available() or not _scroll_pair.is_empty())
			"open": _on_open_manager_pressed()
			"x1": _exit_split_keep(split_right_idx)
			"x2": _exit_split_keep(split_left_idx)
	)


# The other side follows the one that is being moved, by the same distance on the screen.
func _scroll_together() -> void:
	if _scroll_pair.is_empty() or current_mode != ViewMode.SPLIT or _split_dragging:
		return
	var c := get_active_canvas()
	if c == null or not c.visible:
		return
	if _scroll_pair[0] == c and (_scroll_pair[1] != c.origin or _scroll_pair[2] != c.zoom):
		var o := canvases[split_right_idx if active_tab_idx == split_left_idx else split_left_idx]
		if is_equal_approx(_scroll_pair[2], c.zoom):
			o.origin += (c.origin - (_scroll_pair[1] as Vector2)) * c.zoom / o.zoom
		else:
			var mid := o.origin + o.view_px * 0.5 / o.zoom
			o.zoom = clampf(o.zoom * c.zoom / float(_scroll_pair[2]), Tuning.zoom_min, Tuning.zoom_max)
			o.origin = mid - o.view_px * 0.5 / o.zoom
		o._refresh_navigation()
	_scroll_pair = [c, c.origin, c.zoom]


## Opens a note next to the one that is open.
# ---------------------------------------------------------------- Links between notes, see note_links.gd

const NoteLinks := preload("res://note_links.gd")
var _note_picker: NoteLinks


func follow_note_link(url: String, beside := false) -> void:
	var l: Array = NoteLinks.parts(url)
	var to := notes_manager.find_linked(l[0], l[1])
	if to.is_empty():
		_assist.notify_user("The note \"%s\" is not here" % l[1])
		return
	var from := get_active_canvas()
	var back := [from.current_notebook, from.current_note, from.origin, from.zoom] if from != null else []
	if beside:
		open_beside(to[0], to[1])
	else:
		var idx := _find_open_tab(to[0], to[1])
		_activate_tab(idx if idx != -1 else _create_canvas_tab(to[0], to[1], true))
		notes_manager.mark_note_opened(to[0], to[1])
	if not is_nan(l[2]):
		await get_tree().process_frame
		await get_tree().process_frame
		var i := _find_open_tab(to[0], to[1])
		if i != -1:
			var c := canvases[i]
			c.animate_view_to(Vector2(c.origin.x, float(l[2]) - c.view_px.y * 0.2 / c.zoom), c.zoom)
	if not beside and not back.is_empty():
		_assist.notify_user("Followed a link", "Back", func() -> void:
			var i := _find_open_tab(back[0], back[1])
			_activate_tab(i if i != -1 else _create_canvas_tab(back[0], back[1], true))
			var c := get_active_canvas()
			if c != null and i != -1:
				c.animate_view_to(back[2], back[3])
		, false, 8.0)


# [[ was typed: which note shall it be?
func _ask_for_note(c: InkCanvas) -> void:
	if _note_picker == null:
		_note_picker = NoteLinks.new()
		_note_picker.visible = false
		canvas_area.add_child(_note_picker)
		_note_picker.picked.connect(func(folder: String, title: String) -> void:
			var cv := get_active_canvas()
			if cv != null and cv._is_editing_text():
				cv.text_editor.grab_focus()
				cv.text_editor.put_note_link(folder, title)
		)
		_note_picker.closed.connect(func() -> void:
			var cv := get_active_canvas()
			if cv != null and cv._is_editing_text():
				cv.text_editor.grab_focus()
		)
	_note_picker.add_theme_stylebox_override("panel", _make_hud_style(10, 8, 8))
	var all := notes_manager.get_all_notes().filter(func(n: Dictionary) -> bool: return n["folder"] != c.current_notebook or n["title"] != c.current_note)
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["last_opened_at"] > b["last_opened_at"])
	_note_picker.open(all.map(func(n: Dictionary) -> Array: return [n["folder"], n["title"]]), Color(_get_active_theme_def().get("accent", Color("3b82f6")), 1.0))
	# Beside the text, above the keyboard of a tablet.
	var w := Vector2(300, 340)
	var at: Rect2 = c.text_editor.get_global_rect()
	var p := at.position - canvas_area.global_position + Vector2(0, at.size.y + 8.0)
	if p.y + w.y > canvas_area.size.y * (0.55 if OS.has_feature("mobile") else 1.0):
		p = Vector2(at.end.x - canvas_area.global_position.x + 12.0, minf(p.y, 60.0))
	_note_picker.position = p.clamp(Vector2(8, 8), (canvas_area.size - w - Vector2(8, 8)).max(Vector2(8, 8))).round()


func open_beside(folder: String, title: String) -> void:
	if notes_manager.visible:
		notes_manager.close_manager(true)
	var idx := _find_open_tab(folder, title)
	if idx == -1:
		idx = _create_canvas_tab(folder, title, true)
	notes_manager.mark_note_opened(folder, title)
	if idx == active_tab_idx or canvases.size() < 2:
		_activate_tab(idx)
		return
	_apply_tab_drop(idx, "right")


# ---------------------------------------------------------------- Time spent and the short tour

const StudyLog := preload("res://study_log.gd")
const Tour := preload("res://tour.gd")
var _touched_msec := -1000000
const Sure := preload("res://sure.gd")


func _note_time() -> void:
	if not bool(workspace_settings.get("time_log", true)) or _is_app_unfocused or _is_app_paused or notes_manager == null or notes_manager.visible or Time.get_ticks_msec() - _touched_msec > 60000:
		return
	var c := get_active_canvas()
	if c != null:
		StudyLog.add(c.current_notebook + "/" + c.current_note, 5.0)


func show_tour() -> void:
	_hide_all_popups(true)
	workspace_settings["tour_seen"] = true
	_save_aids_later()
	if notes_manager.visible:
		notes_manager.close_manager(true)
	var of := func(n: Control) -> Callable:
		return func() -> Rect2: return n.get_global_rect() if n != null and is_instance_valid(n) and n.is_visible_in_tree() else Rect2()
	var touch := UiIcons.touch_ui()
	var steps := [
		["Welcome", "A minute is enough to see where everything is. You can stop at any time.", Callable()],
		["Your Tools", "Tap a tool to use it. Tap it again to change it. The bar can be dragged to any edge.", of.call(floating_toolbox)],
		["Colors and Sizes", "They belong to the tool you are using. Hold a color or a size to change it.", of.call(floating_toolbox)],
		["Even More Tools", "Rulers, calculator, formulas, timer, periodic table and finding text are all in here.", of.call(_extra_tool_btns.get("toolbox"))],
		["Undo", "Tap with two fingers to undo and with three to redo." if touch else "Ctrl+Z undoes, Ctrl+Y brings it back. Q opens the quick menu at the pen.", of.call(btn_undo)],
		["Two Notes at Once", "Hold a tab and drag it to an edge to see two notes. The handle between them has more choices.", of.call(tab_scroll)],
		["All Notes", "Your folders and notes. The search also finds text inside your PDFs.", of.call(btn_back_notes)],
		["Settings and Export", "Themes, paper, gestures, PDFs, pictures and older versions of a note.", of.call(btn_settings)],
		["That's It", "Touch and hold the page to paste, insert a picture or select text in a PDF. The tour is in the settings under General if you want to see it again.", Callable()]]
	var t: Tour = Tour.new()
	t.theme = theme
	add_child(t)
	t.setup(steps, _make_hud_style(14, 16, 14), _get_active_theme_def()["accent"], _mark_choice)


func _offer_tour() -> void:
	if bool(workspace_settings.get("tour_seen", false)) or _assist == null:
		return
	workspace_settings["tour_seen"] = true
	_save_aids_later()
	_assist.notify_user("New: a short tour of the app", "Show", show_tour, false, 12.0)


func get_active_canvas() -> InkCanvas:
	if canvases.is_empty():
		return null
	return canvases[clampi(active_tab_idx, 0, canvases.size() - 1)]


# ---------------------------------------------------------------- Notes Manager & File Dialog Routing

func _on_open_manager_pressed() -> void:
	_hide_all_popups(true)
	var active_c := get_active_canvas()
	if active_c != null:
		active_c.save_notes(true)
		notes_manager.set_current_active(active_c.current_notebook, active_c.current_note)
	if notes_manager != null:
		notes_manager.can_close_to_canvas = not canvases.is_empty()
		notes_manager.open_manager()


func _on_note_opened_from_manager(nb: String, title: String) -> void:
	if notes_manager.opened_with != "":
		var what := notes_manager.opened_with
		notes_manager.opened_with = ""
		(func(): open_find(what)).call_deferred()
	if notes_manager.opened_to_practice:
		notes_manager.opened_to_practice = false
		open_practice.call_deferred()
	var existing := _find_open_tab(nb, title)
	if existing != -1:
		if existing == active_tab_idx and notes_manager != null:
			notes_manager.mark_note_opened(nb, title)
		_activate_tab(existing)
		return
	var idx := _create_canvas_tab(nb, title, true)
	_activate_tab(idx)


func _on_new_note_from_manager(nb: String, title: String) -> void:
	if notes_manager != null:
		notes_manager.ensure_note_created(nb, title)
	var existing := _find_open_tab(nb, title)
	if existing != -1:
		_activate_tab(existing)
		return
	var idx := _create_canvas_tab(nb, title, false)
	var c := canvases[idx]
	c._clear_canvas_for_new_note()
	if not pen_presets.is_empty():
		var cur_p_idx := clampi(int(_active_preset_indices.get("pen", 0)), 0, pen_presets.size() - 1)
		var cur_pen_val: float = pen_presets[cur_p_idx]
		c.saved_pen_preset_size = cur_pen_val
		c.brush_size = cur_pen_val
	c.save_notes(true)
	_activate_tab(idx)


static var NpImporter: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://np_importer.gd")


## Several files or whole folders at once. Folders stay folders.
func import_many(paths: PackedStringArray, parent := "") -> void:
	_busy_begin("Reading files")
	var zip := OS.get_cache_dir().path_join("_many_%d.zip" % Time.get_ticks_usec())
	var n: int = await NpImporter.pack(paths, zip, busy.tick)
	busy.finish()
	if busy.cancelled:
		pass
	elif n > 0:
		var one := paths.size() == 1
		await _import_bulk_np_archive(parent, zip, paths[0].trim_suffix("/").get_file() if one else "", one)
	else:
		notes_manager.show_status_message("No notes or PDFs found", true)
	DirAccess.remove_absolute(zip)


func _import_bulk_np_archive(parent_folder: String, np_path: String, title := "", own_folder := true) -> void:
	if notes_manager == null:
		return
	var np_imp = _get_np_importer_script()
	_busy_begin("Importing notes")
	var res: Dictionary = await np_imp.import_bulk_np(notes_manager, np_path, parent_folder, own_folder, busy.tick, title)
	busy.finish()
	if not bool(res.get("ok", false)):
		return
	var root_folder := str(res.get("root_folder", ""))
	if root_folder != "":
		notes_manager.selected_manager_notebook = root_folder
	notes_manager.refresh_dialog()
	if not notes_manager.visible:
		notes_manager.open_manager()
	if root_folder != "":
		notes_manager._open_folder(root_folder)
		notes_manager.offer_folders(root_folder)


func _import_np_as_new_note(np_path: String) -> void:
	var nb := NotesManager.DEFAULT_FOLDER
	if notes_manager != null and notes_manager.selected_manager_notebook != "":
		nb = notes_manager.selected_manager_notebook
	elif get_active_canvas() != null and get_active_canvas().current_notebook != "":
		nb = get_active_canvas().current_notebook
	var np_imp = _get_np_importer_script()
	if bool(np_imp.is_bulk_np(np_path)) and notes_manager != null:
		_import_bulk_np_archive(nb, np_path)
		return
	var raw_title := str(np_imp.peek_note_title(np_path))
	var title := notes_manager.sanitize_name(raw_title) if notes_manager != null else raw_title.validate_filename().strip_edges()
	if title.is_empty():
		title = "Untitled"
	if notes_manager != null:
		notes_manager.ensure_note_created(nb, title)
	_on_pdf_note_imported(nb, title, np_path)


func _on_pdf_note_imported(nb: String, title: String, pdf_path: String) -> void:
	var is_np := (NotesManager.resolve_import_filename(pdf_path).get_extension().to_lower() == "np" or pdf_path.get_extension().to_lower() == "np")
	if is_np and bool(_get_np_importer_script().is_bulk_np(pdf_path)) and notes_manager != null:
		_import_bulk_np_archive(nb, pdf_path)
		return
	var final_title := title
	var n := 2
	while _find_open_tab(nb, final_title) != -1 or notes_manager != null and FileAccess.file_exists(notes_manager.get_note_path(nb, final_title)):
		final_title = "%s (%d)" % [title, n]
		n += 1
	var idx := _create_canvas_tab(nb, final_title, false)
	var c := canvases[idx]
	c._clear_canvas_for_new_note()
	if NotesManager._get_file_length(pdf_path) > 4000000:
		_busy_begin("Importing", false)
		await busy.show_now(final_title)
	if is_np:
		var np_imp = _get_np_importer_script()
		var res: Dictionary = np_imp.import_np_into_canvas(c, pdf_path)
		c.zoom = 0.8
		c.origin = res.get("start", Vector2.ZERO) - Vector2(40.0, 40.0)
	else:
		c.import_pdf_file(pdf_path)
	busy.finish()
	c._refresh()
	c.save_notes(true)
	if notes_manager != null:
		notes_manager.mark_note_opened(nb, final_title)
	_activate_tab(idx)
	if not is_np:
		c.show_new_pages.call_deferred(c.images)


func _on_note_renamed_in_manager(nb: String, old_title: String, new_title: String) -> void:
	for c in canvases:
		if c.current_notebook == nb and c.current_note == old_title:
			c.current_note = new_title
			c.refresh_asset_paths()
	_rebuild_tabs_ui()


func _on_note_deleted_in_manager(nb: String, title: String) -> void:
	var idx := _find_open_tab(nb, title)
	while idx != -1:
		_close_tab(idx, false)
		idx = _find_open_tab(nb, title)


func _on_note_moved_in_manager(old_nb: String, old_title: String, new_nb: String, new_title: String) -> void:
	var changed := false
	for c in canvases:
		if c.current_notebook == old_nb and c.current_note == old_title:
			c.current_notebook = new_nb
			c.current_note = new_title
			c.refresh_asset_paths()
			changed = true
	if changed:
		_rebuild_tabs_ui()


func _on_folder_moved_in_manager(old_prefix: String, new_prefix: String) -> void:
	var changed := false
	for c in canvases:
		if c.current_notebook == old_prefix:
			c.current_notebook = new_prefix
			c.refresh_asset_paths()
			changed = true
		elif c.current_notebook.begins_with(old_prefix + "/"):
			c.current_notebook = new_prefix + c.current_notebook.substr(old_prefix.length())
			c.refresh_asset_paths()
			changed = true
	if changed:
		_rebuild_tabs_ui()
	if webdav_sync != null:
		var cfg: Dictionary = webdav_sync.get_config()
		var lf := str(cfg.get("local_folder", ""))
		if lf == old_prefix:
			cfg["local_folder"] = new_prefix
			webdav_sync.save_config(cfg)
		elif not lf.is_empty() and lf.begins_with(old_prefix + "/"):
			cfg["local_folder"] = new_prefix + lf.substr(old_prefix.length())
			webdav_sync.save_config(cfg)
		_refresh_sync_folder_options(str(cfg.get("local_folder", "")))
		_update_sync_browser_btn(webdav_sync.is_syncing())


func _on_folder_deleted_in_manager(folder_prefix: String) -> void:
	for i in range(canvases.size() - 1, -1, -1):
		var nb := canvases[i].current_notebook
		if nb == folder_prefix or nb.begins_with(folder_prefix + "/"):
			_close_tab(i, false)
	if webdav_sync != null:
		_refresh_sync_folder_options()
		_update_sync_browser_btn(webdav_sync.is_syncing())


var _insert_at: Variant = null       # where the next picked image goes; null is the middle of the view


func _on_insert_requested(kind: String, at: Vector2) -> void:
	match kind:
		"image": _open_insert_image_dialog(at)
		"sticker": _open_stamp_popup(at)
		_:
			var c := get_active_canvas()
			if c != null:
				_run_gesture(kind, c, c.to_screen(at))


## Changes the menu of the page right where it was.
func edit_page_menu(where: Rect2) -> void:
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.z_index = 120
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", preload("res://popup_sheet.gd").panel_box(_get_active_theme_def()))
	host.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.custom_minimum_size.x = 330
	p.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var l := Label.new()
	l.text = "Edit Menu"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(l)
	var ok := Button.new()
	ok.text = "Done"
	ok.focus_mode = Control.FOCUS_NONE
	ok.custom_minimum_size = Vector2(72, 38 if UiIcons.touch_ui() else 32)
	head.add_child(ok)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	sc.add_child(rows)
	_need_settings().menu_rows(rows)
	add_child(host)
	_fit_all(host)
	var place := func():
		sc.custom_minimum_size.y = minf(rows.get_combined_minimum_size().y, host.size.y - 120.0)
		p.reset_size()
		p.position = (where.position - host.global_position).clamp(Vector2(8, 8), (host.size - p.get_combined_minimum_size() - Vector2(8, 8)).max(Vector2(8, 8)))
	rows.minimum_size_changed.connect(place, CONNECT_DEFERRED)
	place.call_deferred()
	ok.pressed.connect(host.queue_free)
	host.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and ev.pressed:
			host.queue_free()
	)
	Motion.set_origin(p, where.get_center())
	Motion.pop_in(p)


## What touching and holding the page offers. Everything the quick menu knows can be in there.
func page_menu() -> Array:
	var v: Variant = workspace_settings.get("page_menu")
	return v if v is Array else ["paste", "paste_sys", "words", "image", "sticker", "all"]


func set_page_menu(list: Array) -> void:
	workspace_settings["page_menu"] = list
	for c in canvases:
		if c != null:
			_give_page_menu(c)
	_save_aids_later()


func _give_page_menu(c: InkCanvas) -> void:
	c.page_menu_items.assign(page_menu())
	if c.page_menu_names.is_empty():
		for e: Array in QUICK_ACTIONS:
			c.page_menu_names[e[0]] = [e[1], e[2]]


func _open_insert_image_dialog(at: Variant = null) -> void:
	_insert_at = at
	if IOSBridge.is_available():
		IOSBridge.open_photo_picker("insert_image")
		return
	if active_note_image_dialog == null:
		active_note_image_dialog = FileDialog.new()
		active_note_image_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
		active_note_image_dialog.access = FileDialog.ACCESS_FILESYSTEM
		active_note_image_dialog.use_native_dialog = (OS.get_name() in ["Android", "iOS"])
		active_note_image_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Image Files"])
		active_note_image_dialog.file_selected.connect(func(path: String):
			var c := get_active_canvas()
			if c != null:
				c.import_image_files(PackedStringArray([path]), _insert_at)
		)
		active_note_image_dialog.files_selected.connect(func(paths: PackedStringArray):
			var c := get_active_canvas()
			if c != null and not paths.is_empty():
				c.import_image_files(paths, _insert_at)
		)
		add_child(active_note_image_dialog)
	FileBox.open(active_note_image_dialog, _get_active_theme_def())


func _on_insert_pdf_into_active_note_pressed() -> void:
	if IOSBridge.is_available():
		IOSBridge.open_file_picker(["pdf"], "insert_pdf")
		return
	if active_note_pdf_dialog == null:
		active_note_pdf_dialog = FileDialog.new()
		active_note_pdf_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		active_note_pdf_dialog.access = FileDialog.ACCESS_FILESYSTEM
		active_note_pdf_dialog.use_native_dialog = (OS.get_name() in ["Android", "iOS"])
		active_note_pdf_dialog.filters = PackedStringArray(["*.pdf ; PDF Document"])
		active_note_pdf_dialog.file_selected.connect(func(path: String):
			var c := get_active_canvas()
			if c != null:
				c.import_pdf_here(path)
		)
		add_child(active_note_pdf_dialog)

	FileBox.open(active_note_pdf_dialog, _get_active_theme_def())


func _open_insert_file_dialog() -> void:
	if IOSBridge.is_available():
		IOSBridge.open_file_picker(["pdf", "image", "np", "public.data"], "insert_file")
		return
	if active_note_file_dialog == null:
		active_note_file_dialog = FileDialog.new()
		active_note_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
		active_note_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
		active_note_file_dialog.use_native_dialog = (OS.get_name() in ["Android", "iOS"])
		active_note_file_dialog.filters = PackedStringArray([
			"*.pdf, *.np, *.png, *.jpg, *.jpeg, *.webp ; Supported Documents, Notes & Images",
			"*.pdf ; PDF Document",
			"*.np ; Notein Note Archive (*.np)",
			"*.png, *.jpg, *.jpeg, *.webp ; Image Files"
		])
		var process_picked_files := func(paths: PackedStringArray):
			var c := get_active_canvas()
			var image_paths := PackedStringArray()
			for path in paths:
				var ext := path.get_extension().to_lower()
				if ext == "np":
					_import_np_as_new_note(path)
				elif c != null and ext == "pdf":
					c.import_pdf_here(path)
				elif c != null and ext in ["png", "jpg", "jpeg", "webp"]:
					image_paths.append(path)
			if c != null and not image_paths.is_empty():
				c.import_image_files(image_paths)
		active_note_file_dialog.file_selected.connect(func(path: String):
			process_picked_files.call(PackedStringArray([path]))
		)
		active_note_file_dialog.files_selected.connect(func(paths: PackedStringArray):
			process_picked_files.call(paths)
		)
		add_child(active_note_file_dialog)
	FileBox.open(active_note_file_dialog, _get_active_theme_def())


# ---------------------------------------------------------------- Persistence

# ---------------------------------------------------------------- Nextcloud / WebDAV Sync

func _schedule_webdav_startup() -> void:
	# Do not compile / spin up the sync subsystem at startup unless it is actually
	# enabled in the saved config. Users who open Sync settings load it on demand.
	if not FileAccess.file_exists("user://.webdav_sync_config.json"):
		return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://.webdav_sync_config.json"))
	if typeof(raw) != TYPE_DICTIONARY:
		return
	var cfg: Dictionary = raw
	if not bool(cfg.get("enabled", false)):
		return
	var url := str(cfg.get("url", "")).strip_edges()
	var user := str(cfg.get("username", "")).strip_edges()
	var passwd := str(cfg.get("password", ""))
	if url.is_empty() or user.is_empty() or passwd.is_empty():
		return
	var wd_timer := get_tree().create_timer(1.2)
	wd_timer.timeout.connect(_start_webdav)


func _setup_webdav_sync() -> void:
	if not is_inside_tree():
		return
	if webdav_sync != null:
		return
	var wd_script = _get_webdav_script()
	webdav_sync = wd_script.new()
	if notes_manager != null:
		webdav_sync.notebooks_root = notes_manager.notebooks_root
	webdav_sync.sync_started.connect(_on_webdav_sync_started)
	webdav_sync.sync_progress.connect(_on_webdav_sync_progress)
	webdav_sync.sync_finished.connect(_on_webdav_sync_finished)
	webdav_sync.test_connection_finished.connect(_on_webdav_test_finished)
	add_child(webdav_sync)

	_sync_debounce_timer = Timer.new()
	_sync_debounce_timer.one_shot = true
	_sync_debounce_timer.wait_time = 3.0
	_sync_debounce_timer.timeout.connect(func():
		if webdav_sync != null and webdav_sync.is_enabled():
			webdav_sync.start_sync(false)
	)
	add_child(_sync_debounce_timer)

	_sync_periodic_timer = Timer.new()
	_sync_periodic_timer.one_shot = false
	_sync_periodic_timer.timeout.connect(func():
		if webdav_sync != null and webdav_sync.is_enabled():
			webdav_sync.start_sync(false)
	)
	add_child(_sync_periodic_timer)

	_sync_startup_timer = Timer.new()
	_sync_startup_timer.one_shot = true
	_sync_startup_timer.wait_time = 1.5
	_sync_startup_timer.timeout.connect(func():
		if webdav_sync != null and webdav_sync.is_enabled():
			webdav_sync.start_sync(false)
	)
	add_child(_sync_startup_timer)

	_populate_sync_ui_from_config()
	_update_sync_timers()
	_update_sync_browser_btn(false)
	if webdav_sync.is_enabled():
		_sync_startup_timer.start()


func _refresh_sync_folder_options(override_selected: String = "__USE_CFG__") -> void:
	if opt_sync_local_folder == null or webdav_sync == null:
		return
	var target_lf := override_selected if override_selected != "__USE_CFG__" else str(webdav_sync.get_config().get("local_folder", ""))
	target_lf = str(_get_webdav_script().clean_local_folder(target_lf))
	var prev_syncing := _syncing_toolbar
	_syncing_toolbar = true
	opt_sync_local_folder.clear()
	opt_sync_local_folder.add_item("All Notes", 0)
	opt_sync_local_folder.set_item_metadata(0, "")
	var sel_idx := 0
	var folders: Array[String] = notes_manager.get_all_folders() if notes_manager != null else []
	var found_target := target_lf.is_empty()
	for i in range(folders.size()):
		var f := folders[i]
		var id := i + 1
		opt_sync_local_folder.add_item(f.replace("/", " / "), id)
		opt_sync_local_folder.set_item_metadata(opt_sync_local_folder.get_item_count() - 1, f)
		if f == target_lf:
			sel_idx = opt_sync_local_folder.get_item_count() - 1
			found_target = true
	if not found_target and not target_lf.is_empty():
		var extra_idx := opt_sync_local_folder.get_item_count()
		opt_sync_local_folder.add_item(target_lf.replace("/", " / "), extra_idx)
		opt_sync_local_folder.set_item_metadata(extra_idx, target_lf)
		sel_idx = extra_idx
	opt_sync_local_folder.select(sel_idx)
	_syncing_toolbar = prev_syncing


func _populate_sync_ui_from_config() -> void:
	if webdav_sync == null:
		return
	var cfg: Dictionary = webdav_sync.get_config()
	var prev_syncing := _syncing_toolbar
	_syncing_toolbar = true
	if chk_sync_enabled != null:
		chk_sync_enabled.set_pressed_no_signal(bool(cfg.get("enabled", false)))
	if edit_sync_url != null:
		edit_sync_url.text = str(cfg.get("url", ""))
	if edit_sync_folder != null:
		edit_sync_folder.text = str(cfg.get("remote_folder", str(_get_webdav_script().DEFAULT_REMOTE_FOLDER)))
	if edit_sync_user != null:
		edit_sync_user.text = str(cfg.get("username", ""))
	if edit_sync_password != null:
		edit_sync_password.text = str(cfg.get("password", ""))
	if opt_sync_interval != null:
		var iv := int(cfg.get("interval_sec", 120))
		var pick := 2
		for i in range(SYNC_INTERVAL_SECS.size()):
			if SYNC_INTERVAL_SECS[i] == iv:
				pick = i
				break
		opt_sync_interval.select(pick)
	_syncing_toolbar = prev_syncing
	_refresh_sync_folder_options(str(cfg.get("local_folder", "")))
	if webdav_sync.is_configured():
		var ts: float = webdav_sync.get_last_sync_ts()
		if ts > 0.0:
			var off := int(Time.get_time_zone_from_system()["bias"]) * 60
			var dt := Time.get_datetime_dict_from_unix_time(int(ts) + off)
			_set_sync_status("Last synced %02d:%02d" % [int(dt["hour"]), int(dt["minute"])], Color(0.60, 0.90, 0.70))
		else:
			_set_sync_status("Ready to sync", Color(0.80, 0.88, 0.98))
	else:
		_set_sync_status("Enter URL, username and app password.", Color(0.85, 0.88, 0.94, 0.85))


func _save_sync_config_from_ui() -> void:
	if webdav_sync == null:
		return
	var iv_idx := opt_sync_interval.selected if opt_sync_interval != null else 2
	var iv_sec: int = SYNC_INTERVAL_SECS[clampi(iv_idx, 0, SYNC_INTERVAL_SECS.size() - 1)]
	var cur: Dictionary = webdav_sync.get_config()
	cur["enabled"] = chk_sync_enabled.button_pressed if chk_sync_enabled != null else false
	cur["url"] = edit_sync_url.text.strip_edges() if edit_sync_url != null else ""
	var sel_lf := ""
	if opt_sync_local_folder != null and opt_sync_local_folder.selected >= 0:
		var meta_v: Variant = opt_sync_local_folder.get_item_metadata(opt_sync_local_folder.selected)
		if meta_v != null:
			sel_lf = str(meta_v)
	cur["remote_folder"] = edit_sync_folder.text.strip_edges() if edit_sync_folder != null else str(_get_webdav_script().DEFAULT_REMOTE_FOLDER)
	cur["local_folder"] = sel_lf
	cur["username"] = edit_sync_user.text.strip_edges() if edit_sync_user != null else ""
	cur["password"] = edit_sync_password.text if edit_sync_password != null else ""
	cur["interval_sec"] = iv_sec
	webdav_sync.save_config(cur)
	_update_sync_timers()
	_update_sync_browser_btn(webdav_sync.is_syncing())


func _update_sync_timers() -> void:
	if webdav_sync == null or _sync_periodic_timer == null:
		return
	var cfg: Dictionary = webdav_sync.get_config()
	var iv := int(cfg.get("interval_sec", 120))
	if webdav_sync.is_enabled() and iv > 0:
		_sync_periodic_timer.wait_time = float(iv)
		if _sync_periodic_timer.is_stopped():
			_sync_periodic_timer.start()
	else:
		_sync_periodic_timer.stop()


func _set_sync_status(msg: String, col: Color = Color(0.88, 0.90, 0.95, 0.9)) -> void:
	_sync_status_msg = msg
	if lbl_sync_status != null:
		lbl_sync_status.text = msg
		lbl_sync_status.modulate = col


func _update_sync_browser_btn(syncing: bool) -> void:
	if notes_manager == null or webdav_sync == null:
		return
	var show_btn: bool = webdav_sync.is_configured()
	var tip := "Sync Now"
	if syncing:
		tip = "Syncing..."
	elif not _sync_status_msg.is_empty():
		tip = "Sync Now (%s)" % _sync_status_msg
	notes_manager.set_sync_button_state(show_btn, syncing, tip)
	var cfg: Dictionary = webdav_sync.get_config()
	notes_manager.set_sync_folder_badge(show_btn, str(cfg.get("local_folder", "")))


func _on_local_files_changed_for_sync() -> void:
	if _sync_suppress_local_event or webdav_sync == null or _sync_debounce_timer == null:
		return
	_refresh_sync_folder_options()
	if not webdav_sync.is_enabled():
		return
	_sync_debounce_timer.start(3.0)


func _trigger_manual_sync() -> void:
	if webdav_sync == null:
		return
	_save_sync_config_from_ui()
	if not webdav_sync.is_configured():
		_set_sync_status("Enter URL, username and app password.", Color(0.98, 0.68, 0.55))
		return
	for c in canvases:
		if c != null:
			c.save_notes(false)
	webdav_sync.start_sync(true)


func _on_webdav_sync_started() -> void:
	if btn_sync_now != null:
		btn_sync_now.disabled = true
	_set_sync_status("Syncing...", Color(0.65, 0.85, 1.0))
	_update_sync_browser_btn(true)


func _on_webdav_sync_progress(msg: String) -> void:
	_set_sync_status(msg, Color(0.65, 0.85, 1.0))
	_update_sync_browser_btn(true)


func _on_webdav_test_finished(ok: bool, msg: String) -> void:
	if btn_sync_test != null:
		btn_sync_test.disabled = false
	_set_sync_status(msg, Color(0.55, 0.92, 0.68) if ok else Color(1.0, 0.55, 0.55))
	_update_sync_browser_btn(webdav_sync != null and webdav_sync.is_syncing())


func _on_webdav_sync_finished(res: Dictionary) -> void:
	IOSBridge.end_background_task()
	if btn_sync_now != null:
		btn_sync_now.disabled = false
	var ok := bool(res.get("ok", false))
	if ok:
		var up := int(res.get("uploaded", 0))
		var dl := int(res.get("downloaded", 0))
		var del_l := int(res.get("deleted_local", 0))
		var del_r := int(res.get("deleted_remote", 0))
		var cf := int(res.get("conflicts", 0))
		var meta_up := bool(res.get("meta_updated", false))
		var off := int(Time.get_time_zone_from_system()["bias"]) * 60
		var dt := Time.get_datetime_dict_from_unix_time(int(res.get("sync_ts", Time.get_unix_time_from_system())) + off)
		var hm := "%02d:%02d" % [int(dt["hour"]), int(dt["minute"])]
		if bool(res.get("skipped_fast", false)) or (up == 0 and dl == 0 and del_l == 0 and del_r == 0 and cf == 0 and not meta_up):
			_set_sync_status("Up to date (%s)" % hm, Color(0.60, 0.90, 0.70))
		else:
			var parts: Array[String] = []
			if up > 0:
				parts.append("↑%d" % up)
			if dl > 0:
				parts.append("↓%d" % dl)
			if del_l + del_r > 0:
				parts.append("-%d" % (del_l + del_r))
			if cf > 0:
				parts.append("%d conflict" % cf)
			if parts.is_empty():
				parts.append("metadata")
			_set_sync_status("Synced %s (%s)" % [", ".join(parts), hm], Color(1.0, 0.85, 0.45) if cf > 0 else Color(0.55, 0.92, 0.68))

		if (meta_up or dl > 0 or del_l > 0 or cf > 0) and notes_manager != null:
			_sync_suppress_local_event = true
			notes_manager.reload_meta_from_disk()
			var dl_notes: Array = res.get("downloaded_notes", [])
			for rel_v in dl_notes:
				var rel := str(rel_v)
				var folder := rel.get_base_dir()
				if folder == ".":
					folder = ""
				var title := rel.get_file().trim_suffix(".json")
				if " (Conflict " in title and title.ends_with(")"):
					_own_pictures(folder, title, title.left(title.rfind(" (Conflict ")))
				notes_manager.mark_preview_stale(folder, title)
				for c in canvases:
					if c != null and c.current_notebook == folder and c.current_note == title:
						var sum := str((res.get("downloaded_sums", {}) as Dictionary).get(rel, ""))
						var busy := c._is_content_dirty() or c.live != null or c._is_editing_text() or c._autosave_running
						if not busy:
							notes_manager.wait_pending_writes(notes_manager.get_note_path(folder, title))
						if c._deferred_disk_load:
							pass                  # not read yet, it will find the new one
						elif busy or sum != "" and FileAccess.get_md5(notes_manager.get_note_path(folder, title)) != sum:
							_keep_both(folder, title, sum)
						else:
							c.undo_stack.clear()
							c.redo_stack.clear()
							c.load_notes()
							c._refresh()
			for c in canvases:
				# A picture that was missing may have come along now
				if c != null and not c._deferred_disk_load and c.found_lost() and c.live == null and not c._is_editing_text():
					if c._is_content_dirty():
						c.save_notes()
					c.undo_stack.clear()
					c.redo_stack.clear()
					c.load_notes()
					c._refresh()
			_sync_history_buttons()
			if notes_manager.visible:
				notes_manager.refresh_dialog(true)
			_sync_suppress_local_event = false
	else:
		_set_sync_status("Sync error: %s" % str(res.get("error", "unknown")), Color(1.0, 0.55, 0.55))
	_update_sync_browser_btn(false)


# A note that came into being beside another one shows the pictures of that one. It gets its own, or it would lose them as
# soon as the other is renamed or deleted.
func _own_pictures(folder: String, title: String, from: String) -> void:
	var there := notes_manager.get_note_assets_dir(folder, from)
	var here := notes_manager.get_note_assets_dir(folder, title)
	if not DirAccess.dir_exists_absolute(there) or DirAccess.dir_exists_absolute(here):
		return
	notes_manager._copy_dir_recursive(there, here)
	notes_manager._rewrite_note_json_metadata(notes_manager.get_note_path(folder, title), folder, from, title)
	notes_manager._invalidate_note_cache(notes_manager.get_note_path(folder, title))


# The open note has changes of its own and will be saved over what just came from another device: that stays as a note
# beside it. sum: the md5 of what came
func _keep_both(folder: String, title: String, sum: String) -> void:
	var path := notes_manager.get_note_path(folder, title)
	var data := PackedByteArray()
	if FileAccess.get_md5(path) == sum or sum == "":
		data = FileAccess.get_file_as_bytes(path)
	else:
		for v: Dictionary in NotesManager.Versions.of(path):
			if str(v["file"]).get_file().contains("_" + sum.left(8)):
				data = NotesManager.Versions.read(v["file"])
				break
	if data.is_empty():
		return
	var other: String = webdav_sync._build_conflict_rel_path(title + ".json", "Other Device").trim_suffix(".json")
	if not NotesManager.atomic_write_bytes(notes_manager.get_note_path(folder, other), data):
		return
	_own_pictures(folder, other, title)
	notes_manager.ensure_note_created(folder, other)
	_assist.notify_user("This note was changed on another device too. That version is beside it in the same folder.", "", Callable(), false, 7.0)
	_sync_debounce_timer.start(3.0)


var _ws_save_mutex := Mutex.new()
var _ws_save_no: Array[int] = [0]       # counts the saves, shared with the ones still on their way


func _save_workspace(save_all_notes: bool = false) -> void:
	var tabs_out: Array = []
	for c in canvases:
		if c != null and is_instance_valid(c):
			if save_all_notes and not c._is_disposed and c.is_inside_tree():
				c.save_notes()
			tabs_out.append({"nb": c.current_notebook, "note": c.current_note})

	var pal_out: Array = []
	for col in palette_colors:
		pal_out.append(col.to_html(false))

	var data := {
		"mode": "split" if current_mode == ViewMode.SPLIT else "tabs",
		"active_tab_idx": active_tab_idx,
		"split_left_idx": split_left_idx,
		"split_right_idx": split_right_idx,
		"split_offset": _saved_split_offset,
		"split_part": _split_part,
		"toolbox_vertical": toolbox_vertical,
		"toolbox_dock_edge": _toolbox_dock_edge,
		"toolbox_custom_pos": _toolbox_has_custom_pos,
		"toolbox_x": floating_toolbox.position.x if floating_toolbox != null else 0.0,
		"toolbox_y": floating_toolbox.position.y if floating_toolbox != null else 12.0,
		"tabs": tabs_out,
		"palette": pal_out,
		"settings": workspace_settings,
		"presets": {
			"pen": pen_presets,
			"text": text_presets,
			"highlighter": highlighter_presets,
			"eraser": eraser_presets
		}
	}
	var json_str := JSON.stringify(data)
	_ws_save_no[0] += 1
	var no: int = _ws_save_no[0]
	if save_all_notes:
		_ws_save_mutex.lock()
		NotesManager.atomic_write_text(WORKSPACE_SAVE_PATH, json_str)
		_ws_save_mutex.unlock()
	else:
		var mtx := _ws_save_mutex
		var newest := _ws_save_no
		var p := WORKSPACE_SAVE_PATH
		Jobs.run(func():
			mtx.lock()
			if newest[0] == no:           # otherwise something newer was or will be written
				NotesManager.atomic_write_text(p, json_str)
			mtx.unlock()
		)


func _load_preset_array(src: Array, target: Array[float]) -> void:
	if src.is_empty():
		return
	target.clear()
	for i in range(mini(12, src.size())):
		var v := float(src[i])
		if v > 0.0:
			target.append(v)
	if target.is_empty():
		target.append(2.5)


func _start_as_wished() -> void:
	_on_system_theme_changed()
	if notes_manager == null or notes_manager.visible:
		return
	match str(workspace_settings.get("startup", "last")):
		"browser": notes_manager.open_manager()
		"new": _on_new_tab_pressed()
	var shelf: Variant = workspace_settings.get("brush_shelf", {})
	if app_mode() != "notes" and shelf is Dictionary and shelf.get("open", false) and get_active_canvas() != null:
		_open_tool_window("brushes")


func _load_workspace() -> void:
	var parsed := NotesManager.read_kept(WORKSPACE_SAVE_PATH)
	if parsed.is_empty():
		if canvases.is_empty():
			_create_canvas_tab(default_notebook, "Quick Note 1", false, false, false)
			_create_canvas_tab(default_notebook, "Quick Note 2", false, false, false)
			active_tab_idx = 0
		_update_view_mode_layout()
		return

	if parsed.has("palette") and typeof(parsed["palette"]) == TYPE_ARRAY:
		var pal_in: Array = parsed["palette"]
		if not pal_in.is_empty():
			var next_pal: Array[Color] = []
			for hex in pal_in:
				next_pal.append(Color.html(str(hex)))
			palette_colors = next_pal
			_rebuild_color_buttons(false)

	if parsed.has("settings") and typeof(parsed["settings"]) == TYPE_DICTIONARY:
		var st_in: Dictionary = parsed["settings"]
		for k in st_in.keys():
			workspace_settings[k] = st_in[k]
		if st_in.has("ui_scale") and not st_in.has("toolbar_scale"):
			workspace_settings["toolbar_scale"] = float(st_in["ui_scale"])
		if OS.get_name() == "iOS" and not st_in.has("pdf_ink"):
			# The iPad can now draw just the part of a page that is seen, so pages stay sharp close up.
			for k: String in ["pdf_deep_tiles_enabled", "pdf_max_zoom_scale"]:
				workspace_settings[k] = _get_default_settings()[k]
		if not st_in.has("pdf_sharp_v"):
			# Text is only crisp when every pixel of a page lands on one of the screen. Older presets had it smaller, and
			# waited longer before it got sharp.
			workspace_settings["pdf_sharp_v"] = 1
			workspace_settings["pdf_scale_mult"] = 1.0
			workspace_settings["pdf_deep_tiles_enabled"] = true
			workspace_settings["pdf_zoom_debounce_ms"] = clampi(int(workspace_settings["pdf_zoom_debounce_ms"]) / 2, 40, 600) if st_in.has("pdf_zoom_debounce_ms") else 60
			if is_equal_approx(float(workspace_settings["canvas_render_scale"]), 0.9):
				workspace_settings["canvas_render_scale"] = 1.0
		var chosen := Parts.clean(workspace_settings.get("theme_parts"))
		if int(st_in.get("theme_parts_v", 0)) < 2:
			# The themes were redone. Everyone starts with what a theme brings, and parts chosen before would hide that.
			chosen = {}
			workspace_settings["page_effect"] = "theme"
			workspace_settings["theme_parts_v"] = 2
		if workspace_settings.get("theme_layout", true) == false:
			chosen["frame"] = "none"
			chosen["tabs"] = "top"
		if workspace_settings.get("theme_controls", true) == false:
			chosen["knob"] = "none"
		workspace_settings.erase("theme_layout")
		workspace_settings.erase("theme_controls")
		workspace_settings["theme_parts"] = chosen
		var had := str(workspace_settings.get("ui_theme", ""))
		if GONE_THEMES.has(had):
			workspace_settings["ui_theme"] = GONE_THEMES[had]
			workspace_settings["icon_set"] = str(_theme_base(GONE_THEMES[had]).get("default_icon_set", "lucide"))
			workspace_settings["ui_font"] = str(_theme_base(GONE_THEMES[had]).get("default_font", "default"))
		var letters := str(workspace_settings.get("ui_font", "default"))
		workspace_settings["ui_font"] = GONE_FONTS.get(letters, letters)
		workspace_settings["tuning"] = Tuning.upgrade(workspace_settings.get("tuning"))
		Tuning.take(workspace_settings["tuning"])
		restyle_look.call_deferred()
		PenDynamics.set_input_curves(workspace_settings.get("pen_curves"))
		_offer_toolbox()
		PageAids.load_cfg(workspace_settings.get("aids"))
		Keymap.take(workspace_settings.get("keys"))
		if bool(st_in.get("dark_mode_invert_images", false)) and not st_in.has("dark_pictures"):
			workspace_settings["dark_pictures"] = 2
		if not st_in.has("theme_picture"):
			# The picture used to go with the other decorations.
			workspace_settings["theme_picture"] = bool(workspace_settings.get("theme_decorations", true))
		if str(workspace_settings.get("ui_theme", "")) == "light":
			# Clean Light is now the light side of Midnight Slate.
			workspace_settings["ui_theme"] = "midnight"
			if not st_in.has("ui_dark_mode"):
				workspace_settings["ui_dark_mode"] = false
				st_in["ui_dark_mode"] = false
			var acc: Variant = workspace_settings.get("theme_accents", {})
			if acc is Dictionary and acc.has("light"):
				if not acc.has("midnight"):
					acc["midnight"] = acc["light"]
				acc.erase("light")
		if st_in.has("touch_multitap_undo_redo") and not bool(st_in["touch_multitap_undo_redo"]) and not st_in.has("gesture_tap2"):
			workspace_settings["gesture_tap2"] = ""
			workspace_settings["gesture_tap3"] = ""
		workspace_settings.erase("touch_multitap_undo_redo")
		if not st_in.has("ui_dark_mode"):
			var load_tid := str(workspace_settings.get("ui_theme", "midnight"))
			if load_tid in UI_THEME_IDS:
				workspace_settings["ui_dark_mode"] = not bool(_theme_base(load_tid).get("is_light", false))
	var saved_sub := str(workspace_settings.get("select_main_submode", ""))
	var sep_r_load := bool(workspace_settings.get("separate_rect_select_btn", false))
	var sep_v_load := bool(workspace_settings.get("separate_vspace_btn", false))
	if saved_sub == "vspace" and not sep_v_load:
		_select_main_submode = "vspace"
	elif saved_sub == "rect" and not sep_r_load:
		_select_main_submode = "rect"
	elif saved_sub == "lasso":
		_select_main_submode = "lasso"
	elif bool(workspace_settings.get("selection_rect_mode", false)) and not sep_r_load:
		_select_main_submode = "rect"
	else:
		_select_main_submode = "lasso"
	# 11 was the size the old, denser outline came with, not one somebody chose.
	if not workspace_settings.has("outline_v2"):
		workspace_settings["outline_v2"] = true
		if int(workspace_settings.get("outline_font_size", 11)) <= 11:
			workspace_settings["outline_font_size"] = 13
		workspace_settings["outline_popup_w"] = 0.0
		workspace_settings["outline_popup_h"] = 0.0
	if _tab_hold_timer != null:
		_tab_hold_timer.wait_time = clampf(float(workspace_settings.get("tab_hold_delay", 0.25)), 0.10, 0.60)
	_apply_runtime_performance_settings(false, true)

	if parsed.has("presets") and typeof(parsed["presets"]) == TYPE_DICTIONARY:
		var pr: Dictionary = parsed["presets"]
		if pr.has("pen") and typeof(pr["pen"]) == TYPE_ARRAY:
			_load_preset_array(pr["pen"], pen_presets)
		if pr.has("text") and typeof(pr["text"]) == TYPE_ARRAY:
			_load_preset_array(pr["text"], text_presets)
		if pr.has("highlighter") and typeof(pr["highlighter"]) == TYPE_ARRAY:
			_load_preset_array(pr["highlighter"], highlighter_presets)
		if pr.has("eraser") and typeof(pr["eraser"]) == TYPE_ARRAY:
			_load_preset_array(pr["eraser"], eraser_presets)
	_rebuild_size_preset_buttons(false)

	toolbox_vertical = bool(parsed.get("toolbox_vertical", false))
	_toolbox_dock_edge = str(parsed.get("toolbox_dock_edge", ""))
	if not (_toolbox_dock_edge in ["", "top", "bottom", "left", "right"]):
		_toolbox_dock_edge = ""
	if not bool(workspace_settings.get("toolbar_docking_enabled", true)) and _toolbox_dock_edge != "":
		_toolbox_dock_edge = ""
		toolbox_vertical = false
	_toolbox_has_custom_pos = bool(parsed.get("toolbox_custom_pos", false))
	if _toolbox_has_custom_pos and _toolbox_dock_edge == "" and floating_toolbox != null:
		floating_toolbox.position = Vector2(float(parsed.get("toolbox_x", 0.0)), float(parsed.get("toolbox_y", 12.0)))
	_rebuild_toolbox_layout()
	_ensure_notes_pen_tag()
	_sync_mode_ui()
	_apply_popup_toolbars_to_all_canvases()
	if OS.get_name() == "iOS":
		_sync_ios_status_bar()
		_update_safe_area_top_padding()
	elif OS.get_name() == "Android":
		var fs_on := bool(workspace_settings.get("android_fullscreen", true))
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs_on else DisplayServer.WINDOW_MODE_WINDOWED)
		_update_safe_area_top_padding()

	# Clear initial placeholder canvases before loading saved tabs
	for c in canvases:
		c._suppress_exit_save = true
		c._is_disposed = true
		if c.get_parent() != null:
			c.get_parent().remove_child(c)
		c.queue_free()
	canvases.clear()

	# Determine which tab(s) will be immediately visible so hidden tabs lazy-load on first switch
	var pending_tabs: Array = []
	if parsed.has("tabs") and typeof(parsed["tabs"]) == TYPE_ARRAY:
		for item in parsed["tabs"]:
			if typeof(item) == TYPE_DICTIONARY:
				pending_tabs.append({
					"nb": str(item.get("nb", default_notebook)),
					"note": str(item.get("note", "Quick Note"))
				})
	else:
		if parsed.has("slot_0"):
			pending_tabs.append({"nb": str(parsed["slot_0"].get("nb", default_notebook)), "note": str(parsed["slot_0"].get("note", "Quick Note 1"))})
		if parsed.has("slot_1"):
			pending_tabs.append({"nb": str(parsed["slot_1"].get("nb", default_notebook)), "note": str(parsed["slot_1"].get("note", "Quick Note 2"))})

	var vis_indices := {}
	if not pending_tabs.is_empty():
		var n_tabs := pending_tabs.size()
		var est_active := clampi(int(parsed.get("active_tab_idx" if parsed.has("tabs") else "active_slot", 0)), 0, n_tabs - 1)
		vis_indices[est_active] = true
		if parsed.get("mode") == "split":
			var est_l := int(parsed.get("split_left_idx", -1))
			var est_r := int(parsed.get("split_right_idx", -1))
			if not parsed.has("tabs"):
				var sw := bool(parsed.get("split_swapped", false))
				est_l = 1 if sw and n_tabs > 1 else 0
				est_r = 0 if sw and n_tabs > 1 else (1 if n_tabs > 1 else -1)
			if est_l >= 0 and est_l < n_tabs and est_r >= 0 and est_r < n_tabs and est_l != est_r:
				vis_indices[est_l] = true
				vis_indices[est_r] = true
		for ti in range(n_tabs):
			var pt: Dictionary = pending_tabs[ti]
			_create_canvas_tab(str(pt["nb"]), str(pt["note"]), true, not vis_indices.has(ti), false)

	if canvases.is_empty():
		if parsed.has("tabs"):
			current_mode = ViewMode.TABS
			split_left_idx = -1
			split_right_idx = -1
			active_tab_idx = -1
			_rebuild_tabs_ui()
			_sync_toolbar()
			if notes_manager != null:
				notes_manager.can_close_to_canvas = false
				notes_manager.open_manager()
			return
		_create_canvas_tab(default_notebook, "Quick Note 1", false)

	_sync_palette_to_canvases()

	if parsed.has("tabs"):
		active_tab_idx = clampi(int(parsed.get("active_tab_idx", 0)), 0, canvases.size() - 1)
		split_left_idx = int(parsed.get("split_left_idx", -1))
		split_right_idx = int(parsed.get("split_right_idx", -1))
	else:
		active_tab_idx = clampi(int(parsed.get("active_slot", 0)), 0, canvases.size() - 1)
		var swapped := bool(parsed.get("split_swapped", false))
		split_left_idx = 1 if swapped and canvases.size() > 1 else 0
		split_right_idx = 0 if swapped and canvases.size() > 1 else (1 if canvases.size() > 1 else -1)

	if parsed.get("mode") == "split" and split_left_idx >= 0 and split_right_idx >= 0 and split_left_idx < canvases.size() and split_right_idx < canvases.size() and split_left_idx != split_right_idx:
		current_mode = ViewMode.SPLIT
		_saved_split_offset = int(parsed.get("split_offset", 0))
		_split_part = clampf(float(parsed.get("split_part", 0.0)), 0.0, 0.95)
	else:
		current_mode = ViewMode.TABS
		split_left_idx = -1
		split_right_idx = -1
		_saved_split_offset = 0

	_update_view_mode_layout()
	call_deferred("_layout_floating_hud")


static func _format_bytes(n: int) -> String:
	if n < 1024:
		return "%d B" % n
	if n < 1048576:
		return "%.1f KB" % (float(n) / 1024.0)
	if n < 1073741824:
		return "%.1f MB" % (float(n) / 1048576.0)
	return "%.2f GB" % (float(n) / 1073741824.0)


func _set_backup_status(msg: String, is_error: bool = false) -> void:
	if lbl_backup_status != null:
		lbl_backup_status.text = msg
		lbl_backup_status.modulate = Color(1.0, 0.55, 0.55) if is_error else Color(0.55, 0.92, 0.68)
		lbl_backup_status.visible = true
	if notes_manager != null:
		notes_manager.show_status_message(msg, is_error)


# Everything in one ZIP. Written next to the app's data first and only then moved, so a failed
# or cancelled backup never leaves half a file where a good one may have been.
func _run_backup_to_path(dest_path: String) -> Dictionary:
	if notes_manager == null:
		return {"ok": false, "error": "Notes aren't loaded yet"}
	notes_manager.wait_pending_writes()
	notes_manager.ensure_notebooks_structure()
	var root := ProjectSettings.globalize_path(notes_manager.notebooks_root)
	var entries: Array[Dictionary] = []
	if FileAccess.file_exists(root + "/.browser_meta.json"):
		entries.append({"abs": root + "/.browser_meta.json", "rel": ".browser_meta.json"})
	notes_manager._collect_backup_files(root, "", entries)
	_busy_begin("Backing up notes")
	var tmp := ProjectSettings.globalize_path("user://.backup_tmp.zip")
	var res: Dictionary = await _exporter.pack(entries, tmp)
	busy.finish()
	if bool(res["ok"]) and not _move_file(tmp, dest_path):
		res = {"ok": false, "error": "Can't save there"}
	if bool(res["ok"]):
		var fname := dest_path.get_file()
		_set_backup_status("Backup saved: %s (%d files, %s)" % [fname if fname != "" else "backup.zip", int(res["files"]), _format_bytes(int(res["bytes"]))], false)
	elif str(res["error"]) != "cancelled":
		_set_backup_status("Backup failed: %s" % str(res["error"]), true)
	return res


static func _move_file(from: String, to: String) -> bool:
	if not to.begins_with("content://"):
		to = ProjectSettings.globalize_path(to)
		DirAccess.make_dir_recursive_absolute(to.get_base_dir())
		if DirAccess.rename_absolute(from, to) == OK:
			return true
	var ok := NotesManager._copy_file_chunked(from, to)
	DirAccess.remove_absolute(from)
	return ok


# ---------------------------------------------------------------- Progress, export, import of exports

const BusyView := preload("res://busy_view.gd")
static var NoteExport: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://note_export.gd")
const ExportPanel := preload("res://export_panel.gd")
static var VersionsPanel: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://versions_panel.gd")
const EXPORT_TMP := "user://.export_tmp"
var busy: BusyView
var _exporter: Node:
	get:
		if _exporter == null:
			_exporter = NoteExport.new()
			_exporter.notes = notes_manager
			_exporter.busy = busy
			_exporter.setup_canvas = func(c: InkCanvas):
				c.set_palette(palette_colors)
				_apply_all_settings_to_canvas(c, true)
			add_child(_exporter)
		return _exporter
var _export_panel: ExportPanel
var _export_shade: ColorRect
var _export_save_dialog: FileDialog


func _setup_busy() -> void:
	busy = BusyView.new()
	add_child(busy)
	var t := Timer.new()
	t.wait_time = 0.25
	t.autostart = true
	t.timeout.connect(_watch_loading)
	add_child(t)


func _busy_begin(title: String, can_cancel := true) -> void:
	busy.pal = _get_active_theme_def()
	busy.speed = Motion.speed
	busy.begin(title, can_cancel)


# The little ring: something is still being loaded or drawn in the background.
func _watch_loading() -> void:
	var on := false
	var text := ""
	if notes_manager != null and notes_manager.visible:
		on = not notes_manager._preview_inflight.is_empty() and not notes_manager._preview_job_queue.is_empty()
		text = "Loading previews"
	else:
		var c := get_active_canvas()
		if c != null and c.is_visible_in_tree():
			if not c._pdf_inflight.is_empty() or not c._pdf_queue.is_empty():
				on = true
				text = "Loading pages"
			elif c.has_pending_chunks() or not c._img_load_queue.is_empty():
				on = true
				text = "Loading note"
	if on:
		busy.pal = _get_active_theme_def()
		busy.place_ring(Vector2(14, size.y - 48.0))
	busy.set_loading(on and Tuning.load_mark > 0.5, text)


func _export_open_pdf(c: InkCanvas, path: String) -> Dictionary:
	_busy_begin("Exporting PDF")
	var opts := _get_export_pdf_options()
	opts["tick"] = busy.tick
	var only := _export_only.filter(func(p: NoteImage) -> bool: return p in c.images)
	_export_only = []
	if not only.is_empty():
		opts["page_range"] = ""
		opts["areas"] = only.map(func(p: NoteImage) -> Rect2: return c.margins.around(p.rect))
	var res: Dictionary = await _get_pdf_exporter_script().export_canvas_to_pdf(c, path, opts)
	busy.finish()
	if not only.is_empty() and str(res.get("error", "")) != "cancelled":
		_assist.notify_user("%d page%s exported" % [only.size(), "" if only.size() == 1 else "s"] if bool(res.get("ok", false)) else "Export failed")
	return res


func _ask_export(folders: Array, note_keys: Array) -> void:
	var list: Array = _exporter.collect(folders, note_keys)
	if list.is_empty():
		notes_manager.show_status_message("No notes to export")
		return
	_make_export_panel()
	var what := str(list[0][1]) if list.size() == 1 else "%d notes" % list.size()
	var name_ := what
	if folders.size() == 1 and note_keys.is_empty():
		name_ = str(folders[0]).get_file()
		what = "Folder \"%s\" with %s" % [name_, "1 note" if list.size() == 1 else "%d notes" % list.size()]
	elif list.size() > 1:
		name_ = "Notes"
	_export_panel.set_meta("job", [list, name_, str(folders[0]) if folders.size() == 1 and note_keys.is_empty() else ""])
	_export_shade.move_to_front()
	_export_shade.visible = true
	_export_panel.ask(what, list.size() > 1, not (OS.get_name() in ["iOS", "Android", "Web"]))
	Motion.pop_in(_export_panel)


## Pictures of the open note, of a page or of what is selected
func ask_picture() -> void:
	var c := get_active_canvas()
	if c == null:
		return
	if c.strokes.is_empty() and c.images.is_empty() and c.texts.is_empty():
		_assist.notify_user("This note is empty")
		return
	_make_export_panel()
	_hide_all_popups(true)
	_export_panel.set_meta("job", [c])
	_export_shade.move_to_front()
	_export_shade.visible = true
	_export_panel.ask_inside(c.current_note, c._has_selection(), c.has_pdf_pages(), not (OS.get_name() in ["iOS", "Android", "Web"]))
	Motion.pop_in(_export_panel)


func show_versions(folder: String, title: String) -> void:
	_hide_all_popups()
	for cv in canvases:
		if cv != null and cv.current_notebook == folder and cv.current_note == title:
			cv.save_notes(false)
	var path := notes_manager.get_note_path(folder, title)
	notes_manager.wait_pending_writes(path)
	var p: ColorRect = VersionsPanel.new()
	p.theme = theme
	add_child(p)
	p.setup(notes_manager, path, title, _make_hud_style(12, 16, 14), _mark_choice)
	p.restore_requested.connect(func(file: String):
		p.queue_free()
		_restore_version(folder, title, file)
	)
	p.copy_requested.connect(func(file: String):
		p.queue_free()
		if NotesManager.Versions.fitting(file, notes_manager.get_note_path(folder, title)).is_empty():
			_export_note("This version can't be read", true)
			return
		var copy := notes_manager.duplicate_note(folder, title)
		if copy == "":
			return
		var to := notes_manager.get_note_path(folder, copy)
		NotesManager.atomic_write_bytes(to, NotesManager.Versions.fitting(file, to))
		notes_manager._invalidate_note_cache(to)
		notes_manager.mark_preview_stale(folder, copy)
		if notes_manager.visible:
			notes_manager.close_manager(true)
		_on_note_opened_from_manager(folder, copy)
	)


func _restore_version(folder: String, title: String, file: String) -> void:
	var path := notes_manager.get_note_path(folder, title)
	var data := NotesManager.Versions.fitting(file, path)
	if data.is_empty():
		_export_note("This version can't be read", true)
		return
	# What is there now stays available as a version too.
	NotesManager.Versions.keep(path, "restore")
	if not NotesManager.atomic_write_bytes(path, data):
		_export_note("Can't write the note", true)
		return
	notes_manager._invalidate_note_cache(path)
	notes_manager.mark_preview_stale(folder, title)
	for c in canvases:
		if c != null and c.current_notebook == folder and c.current_note == title:
			c.undo_stack.clear()
			c.redo_stack.clear()
			c.load_notes()
			c._refresh()
	_sync_toolbar()
	notes_manager.local_files_changed.emit()
	if notes_manager.visible:
		notes_manager.refresh_dialog(true)
	_export_note("Back to the version of %s" % VersionsPanel.when(int(file.get_file().get_slice("_", 0))))


func _make_export_panel() -> void:
	if _export_panel == null:
		_export_shade = ColorRect.new()
		_export_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_export_shade.color = Color(0, 0, 0, 0.35)
		_export_shade.z_index = 300
		add_child(_export_shade)
		_export_shade.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed:
				_export_shade.visible = false
		)
		_export_panel = ExportPanel.new()
		_export_panel.mark = _mark_choice
		_export_panel.add_theme_stylebox_override("panel", _make_hud_style(12, 16, 14))
		_export_shade.add_child(_export_panel)
		_export_panel.close_requested.connect(func(): _export_shade.visible = false)
		_export_panel.export_requested.connect(func(opts: Dictionary):
			_export_shade.visible = false
			var job: Array = _export_panel.get_meta("job")
			if job[0] is InkCanvas:
				_run_export([[job[0].current_notebook, job[0].current_note]], opts, job[0].current_note, "", job[0])
			else:
				_run_export(job[0], opts, job[1], job[2])
		)
		_style_lazy_popup(_export_panel)


func _run_export(list: Array, opts: Dictionary, name_: String, keep_folder: String, inside: InkCanvas = null) -> void:
	for c in canvases:
		if c != null:
			c.save_notes(false)
	var tmp := ProjectSettings.globalize_path(EXPORT_TMP)
	_clear_dir(tmp)
	DirAccess.make_dir_recursive_absolute(tmp + "/out")
	_busy_begin("Exporting %s" % (list[0][1] if list.size() == 1 else "%d notes" % list.size()))
	var res: Dictionary = await _exporter.make_files(list, opts, tmp + "/out", keep_folder) if inside == null else await _exporter.make_pictures(inside, str(opts["part"]), opts, tmp + "/out")
	var files: Array = res["files"]
	var on_mobile := OS.get_name() in ["iOS", "Android", "Web"]
	var one := {}
	if bool(res["ok"]):
		if opts["format"] != "zip" and files.size() == 1:
			one = {"abs": files[0]["abs"], "name": str(files[0]["rel"]).get_file()}
		elif opts["format"] == "zip" or bool(opts["pack"]) or on_mobile:
			busy.begin("Packing")
			var z: Dictionary = await _exporter.pack(files, tmp + "/export.zip")
			if bool(z["ok"]):
				one = {"abs": tmp + "/export.zip", "name": name_.validate_filename() + ".zip"}
			else:
				res["ok"] = false
				res["error"] = z["error"]
	busy.finish()
	if not bool(res["ok"]):
		_clear_dir(tmp)
		if str(res["error"]) != "cancelled":
			_export_note("Export failed: %s" % res["error"], true)
		return
	var missed: Array = res["failed"]
	var done := "Exported"
	if not missed.is_empty():
		done = "Not exported: " + ", ".join(missed.slice(0, 2)) + (" and %d more" % (missed.size() - 2) if missed.size() > 2 else "")
	if not one.is_empty():
		await _deliver_file(one["abs"], one["name"], done)
	else:
		var dir := await _pick_export_path(FileDialog.FILE_MODE_OPEN_DIR, "")
		if dir != "":
			var ok := true
			for f: Dictionary in files:
				ok = _move_file(f["abs"], _free_path(dir.path_join(f["rel"]))) and ok
			_export_note(done if ok else "Can't save there", not ok, dir)
	_clear_dir(tmp)


func _export_note(text: String, is_error := false, show_in := "") -> void:
	var a := notes_manager._assist if notes_manager.visible and notes_manager._assist != null else _assist
	if show_in != "" and not (OS.get_name() in ["iOS", "Android", "Web"]):
		a.notify_user(text, "Show", func(): OS.shell_show_in_file_manager(show_in, true))
	else:
		a.notify_user(text, "OK" if is_error else "")


# Hands a finished file to the user the way the platform does it.
func _deliver_file(abs_path: String, fname: String, done: String) -> void:
	match OS.get_name():
		"iOS":
			var out := OS.get_user_data_dir().path_join("Exports").path_join(fname)
			if FileAccess.file_exists(out):
				DirAccess.remove_absolute(out)
			if _move_file(abs_path, out):
				IOSBridge.share_file(out)
			else:
				_export_note("Export failed", true)
		"Web":
			JavaScriptBridge.download_buffer(FileAccess.get_file_as_bytes(abs_path), fname)
			_export_note(done)
		_:
			var to := await _pick_export_path(FileDialog.FILE_MODE_SAVE_FILE, fname)
			if to == "":
				return
			var ext := fname.get_extension()
			if not to.begins_with("content://") and to.get_extension().to_lower() != ext:
				to += "." + ext
			var ok := _move_file(abs_path, to)
			_export_note(done if ok else "Export failed", not ok, to if ok else "")


func _pick_export_path(mode: FileDialog.FileMode, fname: String) -> String:
	if _export_save_dialog != null:
		_export_save_dialog.queue_free()
	var d := FileDialog.new()
	_export_save_dialog = d
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.file_mode = mode
	d.use_native_dialog = OS.get_name() == "Android"
	if fname != "":
		d.filters = PackedStringArray(["*.%s" % fname.get_extension()])
		d.current_file = fname
	var got := [null]
	d.file_selected.connect(func(p: String):
		# Windows of the system may leave out the ending.
		got[0] = p if p.get_extension() != "" or p.begins_with("content://") else p + "." + fname.get_extension()
	)
	d.dir_selected.connect(func(p: String): got[0] = p)
	d.canceled.connect(func(): got[0] = "" if got[0] == null else got[0])
	add_child(d)
	FileBox.open(d, _get_active_theme_def())
	while got[0] == null and is_instance_valid(d):
		await get_tree().process_frame
	return str(got[0]) if got[0] != null else ""


# "Note.pdf" -> "Note (2).pdf" when there already is one.
static func _free_path(p: String) -> String:
	var out := p
	var n := 2
	while FileAccess.file_exists(out):
		out = "%s (%d).%s" % [p.get_basename(), n, p.get_extension()]
		n += 1
	return out


static func _clear_dir(path: String) -> void:
	if not path.contains(".export_tmp") or not DirAccess.dir_exists_absolute(path):
		return
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	for d in DirAccess.get_directories_at(path):
		_clear_dir(path.path_join(d))
	DirAccess.remove_absolute(path)


func _import_notes_zip(path: String, parent: String, title: String) -> void:
	if not NoteExport.is_notes_zip(path):
		if NpImporter.holds_files(path):
			_import_bulk_np_archive(parent, path, title)
			return
		notes_manager.show_status_message("No InkNotes notes in this ZIP", true)
		return
	_busy_begin("Importing notes")
	var folder: String = await _exporter.import_zip(path, parent, title)
	busy.finish()
	if folder == "":
		notes_manager.show_status_message("Import failed", true)
		return
	notes_manager.local_files_changed.emit()
	if not notes_manager.visible:
		notes_manager.open_manager()
	notes_manager._open_folder(folder)
	notes_manager.refresh_dialog(true)
	notes_manager.show_status_message("Imported into \"%s\"" % folder.get_file())


func _start_backup_all_notes() -> void:
	if notes_manager == null:
		return
	for c in canvases:
		if c != null:
			c.save_notes(false)
	var dt := Time.get_datetime_dict_from_system()
	var default_name := "DrawVec_Backup_%04d-%02d-%02d_%02d%02d.zip" % [
		int(dt["year"]), int(dt["month"]), int(dt["day"]), int(dt["hour"]), int(dt["minute"])
	]
	if OS.get_name() == "iOS":
		var bdir := OS.get_user_data_dir().path_join("Backups")
		if not DirAccess.dir_exists_absolute(bdir):
			DirAccess.make_dir_recursive_absolute(bdir)
		var out_path := bdir.path_join(default_name)
		var res := await _run_backup_to_path(out_path)
		if bool(res.get("ok", false)) and FileAccess.file_exists(out_path):
			if IOSBridge.is_available():
				IOSBridge.share_file(out_path)
		return
	if OS.get_name() == "Web":
		var tmp_path := "user://_backup_web_tmp.zip"
		var res := await _run_backup_to_path(tmp_path)
		if bool(res.get("ok", false)) and FileAccess.file_exists(tmp_path):
			var zbytes := FileAccess.get_file_as_bytes(tmp_path)
			DirAccess.remove_absolute(tmp_path)
			JavaScriptBridge.download_buffer(zbytes, default_name, "application/zip")
			_set_backup_status("Backup downloaded: %s (%d files, %s)" % [default_name, int(res.get("files", 0)), _format_bytes(zbytes.size())], false)
		else:
			_set_backup_status("Backup failed: %s" % str(res.get("error", "Unknown error")), true)
		return
	if backup_zip_dialog == null:
		backup_zip_dialog = FileDialog.new()
		backup_zip_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
		backup_zip_dialog.access = FileDialog.ACCESS_FILESYSTEM
		backup_zip_dialog.use_native_dialog = (OS.get_name() in ["Android", "iOS"])
		backup_zip_dialog.filters = PackedStringArray(["*.zip ; ZIP Archive"])
		backup_zip_dialog.file_selected.connect(func(path: String):
			var target_path := path
			if not path.begins_with("content://") and not path.to_lower().ends_with(".zip"):
				target_path = path + ".zip"
			_run_backup_to_path(target_path)
		)
		add_child(backup_zip_dialog)
	backup_zip_dialog.current_file = default_name
	FileBox.open(backup_zip_dialog, _get_active_theme_def())


# ---------------------------------------------------------------- Custom Tool Presets, Visual Stamps & Formula Sheet

func _get_tool_presets() -> Array:
	var raw: Variant = workspace_settings.get("tool_presets", [])
	return raw if raw is Array else []


func _find_tool_preset(pid: String) -> Variant:
	for p in _get_tool_presets():
		if p is Dictionary and str(p.get("id", "")) == pid:
			return p
	return null


func _attach_preset_visual_badge(btn: Button, preset: Dictionary) -> void:
	if btn == null:
		return
	var ov := btn.get_node_or_null("PresetVisualOverlay") as Control
	if ov == null:
		ov = Control.new()
		ov.name = "PresetVisualOverlay"
		ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ov.draw.connect(_draw_preset_badge.bind(ov))
		btn.add_child(ov)
	ov.set_meta("preset", preset)
	ov.queue_redraw()


# Under the icon: a short stroke in the preset's color, as thick, as see-through and as dashed as
# the tool writes. Filling tools also tint the button.
func _draw_preset_badge(ov: Control) -> void:
	var pr: Dictionary = ov.get_meta("preset", {})
	var hex := str(pr.get("color", ""))
	var kind := str(pr.get("tool_kind", "pen"))
	var size_frac := clampf(float(pr.get("size_dot", 0.0)), 0.0, 1.0)
	if ov.size.x < 8.0 or (hex == "" and size_frac <= 0.01):
		return
	var c := get_active_canvas()
	var ui_dark := not UiIcons.light_ui_mode
	var col: Color = PresetsPanel.ink_of(pr, ui_dark if hex == "" else c != null and c.dark_mode)
	var st: Dictionary = pr.get("settings", {})
	var s := ov.size
	var u := s.y / 34.0
	var btn := ov.get_parent() as Button
	var icon := str(pr.get("icon", ""))
	if bool(st.get("shape_fill_enabled", false)) or bool(st.get("pen_fill_enabled", false)):
		var i_px := float(btn.icon.get_width()) if btn != null and btn.icon != null else 18.0 * u
		_draw_fill_mark(ov, icon, s * 0.5, i_px, Color(col, 0.5))
	var h := roundf(maxf(2.0, lerpf(2.0, 5.0, size_frac) * u))
	if kind == "hull_highlighter":
		h = roundf(5.0 * u)
	var in_circle := _round_buttons()
	var y := roundf(s.y - (4.0 if in_circle else 3.0) * u - h)
	var x0 := roundf(s.x * (0.31 if in_circle else 0.2))
	var x1 := roundf(s.x * (0.69 if in_circle else 0.8))
	var bg: Color = _get_active_theme_def().get("hud_bg", Color(0.12, 0.14, 0.18))
	# Black on dark or yellow on light moves a little towards the text color to stay visible.
	if absf(col.r - bg.r) + absf(col.g - bg.g) + absf(col.b - bg.b) < 0.5:
		col = col.lerp(Color(_get_active_theme_def()["text"], 1.0), 0.5)
	var parts := [[x0, x1]]
	if bool(st.get("line_dashed", false)):
		var w3 := (x1 - x0) / 5.0
		parts = [[x0, x0 + w3], [x0 + w3 * 2.0, x0 + w3 * 3.0], [x0 + w3 * 4.0, x1]]
	var bar := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 6)
	bar.bg_color = Color(col, clampf(float(pr.get("opacity", 1.0)) + 0.25, 0.4, 1.0))
	bar.set_corner_radius_all(int(h * 0.5) if int(_get_active_theme_def().get("btn_radius", 6)) > 2 else 0)
	for p in parts:
		ov.draw_style_box(bar, Rect2(roundf(p[0]), y, roundf(p[1] - p[0]), h))


# A tool that fills shows it inside its icon: the shape itself is filled.
func _draw_fill_mark(ov: Control, icon: String, mid: Vector2, px: float, col: Color) -> void:
	var k := px / 24.0
	match icon:
		"shape_circle":
			ov.draw_circle(mid, 8.6 * k, col, true, -1.0, true)
		"shape_triangle", "shape_triangle_rounded":
			var t := PackedVector2Array([mid + Vector2(0, -6.5) * k, mid + Vector2(7.2, 6.6) * k, mid + Vector2(-7.2, 6.6) * k])
			ov.draw_colored_polygon(t, col)
		"shape_rect", "shape_rect_rounded":
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 6)
			sb.bg_color = col
			sb.set_corner_radius_all(int((1.5 if icon == "shape_rect" else 4.0) * k))
			ov.draw_style_box(sb, Rect2(mid - Vector2(7.4, 7.4) * k, Vector2(14.8, 14.8) * k))
		_:
			var from_edge := (9.0 if _round_buttons() else 6.0) * ov.size.y / 34.0
			ov.draw_circle(Vector2(ov.size.x - from_edge, from_edge), 3.0 * ov.size.y / 34.0, Color(col, 0.9), true, -1.0, true)


func _ensure_tool_preset_buttons() -> void:
	var valid_ids := {}
	for pr in _get_tool_presets():
		if pr is Dictionary:
			var pid := str(pr.get("id", ""))
			if not pid.is_empty():
				valid_ids[pid] = pr
	for existing_pid in tool_preset_buttons.keys():
		var spid := str(existing_pid)
		if not valid_ids.has(spid):
			var old_b: Button = tool_preset_buttons[spid]
			if is_instance_valid(old_b):
				old_b.queue_free()
			tool_preset_buttons.erase(spid)
	var s_tb := _get_effective_toolbar_scale()
	var tool_icon_px := clampf(roundf(20.0 * s_tb), 10.0, 64.0)
	var btn_side := clampf(roundf(34.0 * s_tb), 22.0, 80.0)
	for pid in valid_ids.keys():
		var pr: Dictionary = valid_ids[pid]
		var pb: Button
		if tool_preset_buttons.has(pid) and is_instance_valid(tool_preset_buttons[pid]):
			pb = tool_preset_buttons[pid]
		else:
			pb = Button.new()
			pb.focus_mode = Control.FOCUS_NONE
			var cap_pid: String = pid
			pb.pressed.connect(func():
				if Time.get_ticks_msec() > _preset_hold_until_msec:
					_on_tool_preset_button_pressed(cap_pid)
			)
			pb.button_down.connect(func():
				var at := Time.get_ticks_msec()
				pb.set_meta("down_at", at)
				await get_tree().create_timer(0.42).timeout
				if is_instance_valid(pb) and pb.button_pressed and int(pb.get_meta("down_at")) == at and not _toolbar_edit_mode:
					_open_held_preset_menu(cap_pid, pb)
			)
			pb.gui_input.connect(func(ev: InputEvent):
				if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed and not _toolbar_edit_mode:
					_open_preset_menu(cap_pid, pb.get_global_rect())
			)
			tool_preset_buttons[pid] = pb
		pb.custom_minimum_size = Vector2(btn_side, btn_side)
		UiIcons.apply_button_icon(pb, str(pr.get("icon", "pen")), tool_icon_px * 0.86)
		pb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pb.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		pb.tooltip_text = "%s\nTap again for options, hold for more" % str(pr.get("name", "Tool Preset"))
		_attach_preset_visual_badge(pb, pr)


func _build_preset_dict_from_canvas(c: InkCanvas, existing_id: String = "", existing_name: String = "") -> Dictionary:
	var kind := "pen"
	var icon := "pen"
	var col_hex := ""
	var size_dot := 0.0
	var has_opacity := false
	var opacity_val := 1.0
	var st: Dictionary = {}
	var default_name := "Pen Preset"
	match c.current_tool:
		InkCanvas.Tool.PEN:
			kind = "pen"
			icon = "pen"
			col_hex = c._safe_color(c.color_index).to_html(false)
			size_dot = clampf((c.brush_size - 0.4) / 14.0, 0.05, 1.0)
			default_name = "Pen (%.1f)" % c.brush_size
			st = {
				"brush_size": c.brush_size, "color_index": c.color_index, "color_hex": col_hex,
				"width_dynamics_mode": c.width_dynamics_mode, "width_dynamics_strength": c.width_dynamics_strength,
				"nib_angle_deg": c.nib_angle_deg, "pressure_curve_mode": c.pressure_curve_mode,
				"stroke_taper_mode": c.stroke_taper_mode, "stroke_taper_strength": c.stroke_taper_strength,
				"smoothing_algorithm": c.smoothing_algorithm, "smoothing": c.smoothing,
				"stroke_end_catchup": c.stroke_end_catchup, "end_catchup_strength": c.end_catchup_strength, "line_cleanup": c.line_cleanup,
				"use_pressure": c.use_pressure, "min_pressure_scale": c.min_pressure_scale, "width_response": c.width_response,
				"stroke_taper_length": c.stroke_taper_length, "ink_effect": c.ink_effect, "ink_strength": c.ink_strength,
				"ink_length": c.ink_length, "ink_color2": c.ink_color2, "pen_look": c.pen_look, "width_mix": c.width_mix, "pressure_points": PenDynamics.own_points.duplicate(), "line_dashed": c.line_dashed,
				"pen_fill_enabled": c.pen_fill_enabled, "fill_opacity": c.fill_opacity,
				"hold_shape_enabled": c.hold_shape_enabled, "hold_shape_delay": c.hold_shape_delay
			}
		InkCanvas.Tool.HIGHLIGHTER:
			kind = "highlighter"
			icon = "highlighter"
			col_hex = c._safe_color(c.highlighter_color_index).to_html(false)
			size_dot = clampf((c.highlighter_size - 4.0) / 40.0, 0.05, 1.0)
			has_opacity = true
			opacity_val = clampf(c.highlighter_opacity, 0.05, 1.0)
			default_name = "Highlighter (%d)" % roundi(c.highlighter_size)
			st = {
				"highlighter_size": c.highlighter_size, "highlighter_color_index": c.highlighter_color_index,
				"color_hex": col_hex, "highlighter_opacity": c.highlighter_opacity, "highlighter_straight_line": c.highlighter_straight_line, "smoothing": c.smoothing, "hl_look": c.hl_look
			}
		InkCanvas.Tool.HULL_HIGHLIGHTER:
			kind = "hull_highlighter"
			if c.hull_highlighter_rect_mode:
				icon = "rect_highlighter_rounded" if c.rect_highlight_corner_radius > 0.5 else "rect_highlighter"
			else:
				icon = "lasso_highlighter"
			col_hex = c._safe_color(c.highlighter_color_index).to_html(false)
			has_opacity = true
			opacity_val = clampf(c.hull_highlighter_opacity, 0.05, 1.0)
			default_name = "Rect HL" if c.hull_highlighter_rect_mode else "Area HL"
			st = {
				"hull_highlighter_rect_mode": c.hull_highlighter_rect_mode,
				"highlighter_color_index": c.highlighter_color_index, "color_hex": col_hex,
				"hull_highlighter_opacity": c.hull_highlighter_opacity,
				"hull_highlighter_radius": c.hull_highlighter_radius,
				"rect_highlight_corner_radius": c.rect_highlight_corner_radius
			}
		InkCanvas.Tool.LINE:
			kind = "shape"
			var sm := c.line_shape_mode
			if sm == "rect":
				icon = "shape_rect_rounded" if c.shape_corner_radius > 0.5 else "shape_rect"
			elif sm == "triangle":
				icon = "shape_triangle_rounded" if c.shape_corner_radius > 0.5 else "shape_triangle"
			else:
				icon = str(SHAPE_MODE_ICONS.get(sm, "shape_line"))
			col_hex = c._safe_color(c.color_index).to_html(false)
			size_dot = clampf((c.brush_size - 0.4) / 14.0, 0.05, 1.0)
			default_name = "%s Preset" % str(SHAPE_MODE_NAMES.get(sm, "Shape"))
			st = {
				"line_shape_mode": sm, "brush_size": c.brush_size, "color_index": c.color_index,
				"color_hex": col_hex, "line_dashed": c.line_dashed, "shape_fill_enabled": c.shape_fill_enabled,
				"fill_opacity": c.fill_opacity, "shape_corner_radius": c.shape_corner_radius,
				"arrow_head_scale": c.arrow_head_scale, "arrow_head_style": c.arrow_head_style,
				"coord_axes_mode": c.coord_axes_mode, "coord_arrows": c.coord_arrows,
				"coord_ticks": c.coord_ticks, "coord_grid": c.coord_grid, "coord_tick_step": c.coord_tick_step,
				"grid_shape_rows": c.grid_shape_rows, "grid_shape_cols": c.grid_shape_cols
			}
		InkCanvas.Tool.ERASER:
			kind = "eraser"
			icon = "eraser" if c.eraser_partial else "eraser_stroke"
			size_dot = clampf((c.eraser_radius_px - 4.0) / 50.0, 0.05, 1.0)
			default_name = "Partial Eraser" if c.eraser_partial else "Stroke Eraser"
			st = {
				"eraser_partial": c.eraser_partial, "eraser_radius_px": c.eraser_radius_px,
				"eraser_affects_highlighters": c.eraser_affects_highlighters
			}
		InkCanvas.Tool.LASSO_SELECT:
			kind = "select"
			icon = "select_square" if c.selection_rect_mode else "lasso"
			default_name = "Rect Select" if c.selection_rect_mode else "Lasso Select"
			st = {
				"selection_rect_mode": c.selection_rect_mode, "select_strokes": c.select_strokes,
				"select_highlights": c.select_highlights, "select_images": c.select_images, "select_pdfs": c.select_pdfs
			}
		InkCanvas.Tool.TEXT:
			kind = "text"
			icon = "text"
			col_hex = c._safe_color(c.color_index).to_html(false)
			size_dot = clampf((c.text_size - 8.0) / 48.0, 0.05, 1.0)
			default_name = "Text (%d)" % roundi(c.text_size)
			st = {
				"text_size": c.text_size, "color_index": c.color_index, "color_hex": col_hex
			}
		_:
			return {}
	var pid := existing_id if not existing_id.is_empty() else ("p_%d_%d" % [Time.get_unix_time_from_system(), randi() % 10000])
	var out_pr := {
		"id": pid,
		"name": existing_name if not existing_name.is_empty() else default_name,
		"tool_kind": kind,
		"icon": icon,
		"color": col_hex,
		"size_dot": size_dot,
		"settings": st
	}
	if has_opacity:
		out_pr["opacity"] = opacity_val
	return out_pr


var _preset_hold_until_msec := 0


func _open_held_preset_menu(pid: String, pb: Button) -> void:
	# The finger is still down; letting go must not press the button as well.
	_preset_hold_until_msec = Time.get_ticks_msec() + 100000
	Motion.buzz(12)
	while is_instance_valid(pb) and pb.button_pressed:
		await get_tree().process_frame
	_preset_hold_until_msec = Time.get_ticks_msec() + 60
	if is_instance_valid(pb):
		_open_preset_menu(pid, pb.get_global_rect())


func _save_preset_and_show() -> void:
	var c := get_active_canvas()
	var prev_key := _current_active_pen_key(c) if c != null else ""
	_save_current_tool_as_preset(true)
	if _active_tool_preset_id != "":
		if prev_key != "":
			_dirty_pen_edits.erase(prev_key)
		var pr: Variant = _find_tool_preset(_active_tool_preset_id)
		if pr is Dictionary and str((pr as Dictionary).get("tool_kind", "")) == "pen":
			var new_key := "o:" + _active_tool_preset_id
			_dirty_pen_edits.erase(new_key)
			_active_pen_key = new_key
			if tool_popup != null:
				tool_popup._style_was = -1
				tool_popup._take_origin((pr as Dictionary).get("settings", {}), str((pr as Dictionary).get("name", "Pen")), _active_tool_preset_id)
		if tool_popup != null and tool_popup.visible and c != null:
			_feed_tool_panel(c)
			tool_popup._build()
			tool_popup.refit()
		if _tool_windows.has("brushes") and _tool_windows["brushes"].visible:
			_tool_windows["brushes"].sync()
	if _assist != null:
		_assist.notify_user("Saved Preset")


func _open_rename_popover(anchor: Rect2, placeholder: String, initial: String, on_done: Callable) -> void:
	if _rename_popover != null and is_instance_valid(_rename_popover):
		_rename_popover.queue_free()
		_rename_popover = null
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _make_hud_style(10, 8, 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	p.add_child(row)
	var edit := LineEdit.new()
	edit.placeholder_text = placeholder
	edit.text = initial
	edit.max_length = 40
	edit.custom_minimum_size = Vector2(200, 34)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(edit)
	var finish := func(commit: bool):
		var t := edit.text.strip_edges()
		if is_instance_valid(p):
			p.queue_free()
		if _rename_popover == p:
			_rename_popover = null
		if commit and t != "" and on_done.is_valid():
			on_done.call(t)
	var ok_b := Button.new()
	UiIcons.apply_button_icon(ok_b, "check", 15.0)
	ok_b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ok_b.focus_mode = Control.FOCUS_NONE
	ok_b.custom_minimum_size = Vector2(34, 34)
	ok_b.pressed.connect(func(): finish.call(true))
	row.add_child(ok_b)
	var cancel_b := Button.new()
	UiIcons.apply_button_icon(cancel_b, "close", 15.0)
	cancel_b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cancel_b.focus_mode = Control.FOCUS_NONE
	cancel_b.custom_minimum_size = Vector2(34, 34)
	cancel_b.pressed.connect(func(): finish.call(false))
	row.add_child(cancel_b)
	edit.text_submitted.connect(func(_t: String): finish.call(true))
	edit.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			edit.accept_event()
			finish.call(false)
	)
	p.z_index = 121
	canvas_area.add_child(p)
	_rename_popover = p
	var area_origin := canvas_area.global_position
	var local_pos := anchor.position - area_origin + Vector2(0, anchor.size.y + 6)
	p.position = local_pos.clamp(Vector2(8, 8), (canvas_area.size - Vector2(296, 56)).max(Vector2(8, 8)))
	edit.grab_focus()
	edit.select_all()


func _open_preset_menu(pid: String, anchor: Rect2, beside: Control = null) -> void:
	var pr: Variant = _find_tool_preset(pid)
	if not (pr is Dictionary):
		return
	var pd: Dictionary = pr
	var room := beside != null and _sheet_fits_beside(beside)
	if not room:
		_hide_all_popups()
	var in_bar := _get_toolbar_items().has("preset:" + pid)
	var items: Array = [
		["rename", "text", "Rename"],
		["update", "check", "Update with Current"],
		["dup", "copy", "Duplicate"],
		["bar", "pin", "Remove from Toolbar" if in_bar else "Add to Toolbar"],
		[],
		["!del", "trash", "Delete"]
	]
	var s := PopupSheet.open(canvas_area, anchor, _get_active_theme_def(), items, [], "", str(pd.get("name", "Preset")), beside if room else null)
	s.chosen.connect(func(a: String):
		if a == "rename":
			_open_rename_popover(anchor, "Preset name", str(pd.get("name", "")), func(n: String): _on_preset_action(pid, "name", n))
		else:
			_on_preset_action(pid, a, null)
	)


func _on_preset_action(pid: String, action: String, value: Variant) -> void:
	var arr := _get_tool_presets()
	var i := arr.find_custom(func(p: Variant) -> bool: return p is Dictionary and str(p.get("id", "")) == pid)
	if i < 0:
		return
	var before := arr.duplicate(true)
	var before_items := _get_toolbar_items().duplicate()
	var tok := "preset:" + pid
	match action:
		"name":
			arr[i]["name"] = str(value)
		"update":
			var c := get_active_canvas()
			var upd := _build_preset_dict_from_canvas(c, pid, str(arr[i].get("name", ""))) if c != null else {}
			if upd.is_empty():
				_assist.notify_user("Pick a tool first")
				return
			arr[i] = upd
			_dirty_pen_edits.erase("o:" + pid)
		"dup":
			var copy: Dictionary = (arr[i] as Dictionary).duplicate(true)
			copy["id"] = "p_%d_%d" % [Time.get_unix_time_from_system(), randi() % 10000]
			copy["name"] = str(copy.get("name", "Preset")) + " Copy"
			arr.insert(i + 1, copy)
		"bar":
			var items := _get_toolbar_items()
			if items.has(tok):
				items.erase(tok)
			else:
				items.append(tok)
			workspace_settings["toolbar_items"] = items
		"del":
			_dirty_pen_edits.erase("o:" + pid)
			_delete_tool_preset(pid)
			_assist.notify_user("Deleted", "Undo", _restore_presets.bind(before, before_items))
	if action != "del":
		workspace_settings["tool_presets"] = arr
		_after_presets_changed()


func _restore_presets(presets: Array, items: Array) -> void:
	workspace_settings["tool_presets"] = presets
	workspace_settings["toolbar_items"] = items
	_after_presets_changed()


func _after_presets_changed() -> void:
	_save_workspace()
	_rebuild_toolbox_layout()
	if _toolbar_edit_mode:
		_rebuild_toolbar_edit_panel()
	_sync_toolbar()
	var c := get_active_canvas()
	if tool_popup != null and tool_popup.visible and c != null:
		_feed_tool_panel(c)
		tool_popup._build()
		tool_popup.refit()
	if _tool_windows.has("brushes") and _tool_windows["brushes"].visible:
		_tool_windows["brushes"].sync()


## "Red Pen", "Blue Pen 2": easier to tell apart than numbers.
func _preset_name_for(pr: Dictionary) -> String:
	var base := str({"pen": "Pen", "highlighter": "Highlighter", "text": "Text"}.get(pr.get("tool_kind", ""), ""))
	if base == "" and pr.get("tool_kind") == "shape":
		base = str(SHAPE_MODE_NAMES.get((pr["settings"] as Dictionary).get("line_shape_mode", "line"), "Shape"))
	if base == "":
		base = str(pr.get("name", "Preset"))
	elif str(pr.get("color", "")) != "":
		base = _color_name(Color.html(pr["color"])) + " " + base
	var taken := _get_tool_presets().map(func(p: Variant) -> String: return str(p.get("name", "")) if p is Dictionary else "")
	var out := base
	var n := 2
	while taken.has(out):
		out = "%s %d" % [base, n]
		n += 1
	return out


static func _color_name(c: Color) -> String:
	if c.v < 0.2:
		return "Black"
	if c.s < 0.15:
		return "White" if c.v > 0.92 else "Gray"
	var h := c.h * 360.0
	for e in [[14, "Red"], [40, "Brown" if c.v < 0.6 else "Orange"], [68, "Yellow"], [165, "Green"], [195, "Teal"], [255, "Blue"], [292, "Purple"], [345, "Pink"], [361, "Red"]]:
		if h < e[0]:
			return e[1]
	return "Red"


func _save_current_tool_as_preset(add_to_toolbar: bool = true) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var pr := _build_preset_dict_from_canvas(c)
	if pr.is_empty():
		return
	pr["name"] = _preset_name_for(pr)
	var arr := _get_tool_presets().duplicate()
	arr.append(pr)
	workspace_settings["tool_presets"] = arr
	var pid := str(pr["id"])
	if add_to_toolbar:
		var pr_kind := str(pr.get("tool_kind", "pen"))
		_snapshot_main_tool_settings(c, pr_kind)
		var items := _get_toolbar_items()
		items.append("preset:" + pid)
		workspace_settings["toolbar_items"] = items
		_active_tool_preset_id = pid
		_last_used_preset_by_kind[pr_kind] = pid
	_save_workspace()
	_rebuild_toolbox_layout()
	if _toolbar_edit_mode:
		_rebuild_toolbar_edit_panel()
	_sync_toolbar()


func _delete_tool_preset(pid: String) -> void:
	var arr: Array = []
	for p in _get_tool_presets():
		if p is Dictionary and str(p.get("id", "")) != pid:
			arr.append(p)
	workspace_settings["tool_presets"] = arr
	var items := _get_toolbar_items()
	items.erase("preset:" + pid)
	workspace_settings["toolbar_items"] = items
	if _active_tool_preset_id == pid:
		_exit_tool_preset_mode(get_active_canvas())
	_save_workspace()
	_rebuild_toolbox_layout()
	if _toolbar_edit_mode:
		_rebuild_toolbar_edit_panel()
	_sync_toolbar()


func _tool_enum_to_preset_kind(tool_t: InkCanvas.Tool) -> String:
	match tool_t:
		InkCanvas.Tool.PEN: return "pen"
		InkCanvas.Tool.HIGHLIGHTER: return "highlighter"
		InkCanvas.Tool.HULL_HIGHLIGHTER: return "hull_highlighter"
		InkCanvas.Tool.LINE: return "shape"
		InkCanvas.Tool.ERASER: return "eraser"
		InkCanvas.Tool.LASSO_SELECT: return "select"
		InkCanvas.Tool.TEXT: return "text"
		_: return ""


func _on_canvas_tool_shortcut(tool_val: int) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var tool_t := tool_val as InkCanvas.Tool
	var kind := _tool_enum_to_preset_kind(tool_t)
	var last_pid: String = str(_last_used_preset_by_kind.get(kind, "")) if not kind.is_empty() else ""
	if not last_pid.is_empty() and _find_tool_preset(last_pid) != null and _get_toolbar_items().has("preset:" + last_pid):
		_hide_all_popups()
		_activate_tool_preset(last_pid)
		return
	_hide_all_popups()
	_active_toolbar_group_id = ""
	if not _active_tool_preset_id.is_empty():
		_exit_tool_preset_mode(c)
	c._set_tool(tool_t)
	_sync_toolbar()


func _preset_tool_enum(kind: String) -> InkCanvas.Tool:
	match kind:
		"highlighter": return InkCanvas.Tool.HIGHLIGHTER
		"hull_highlighter": return InkCanvas.Tool.HULL_HIGHLIGHTER
		"shape": return InkCanvas.Tool.LINE
		"eraser": return InkCanvas.Tool.ERASER
		"select": return InkCanvas.Tool.LASSO_SELECT
		"text": return InkCanvas.Tool.TEXT
		_: return InkCanvas.Tool.PEN


func _on_tool_preset_button_pressed(pid: String) -> void:
	var pr_var: Variant = _find_tool_preset(pid)
	if not (pr_var is Dictionary):
		return
	var pr: Dictionary = pr_var
	var tool_t := _preset_tool_enum(str(pr.get("tool_kind", "pen")))
	var anchor: Button = tool_preset_buttons.get(pid, null)
	if _active_tool_preset_id == pid:
		if anchor != null:
			_toggle_tool_popup(tool_t, anchor)
		return
	_hide_all_popups()
	_activate_tool_preset(pid)


func _snapshot_main_tool_settings(c: InkCanvas, kind: String) -> void:
	if c == null or kind.is_empty() or _saved_main_tool_settings.has(kind):
		return
	var saved_tool := c.current_tool
	c.current_tool = _preset_tool_enum(kind)
	var snap := _build_preset_dict_from_canvas(c)
	c.current_tool = saved_tool
	if not snap.is_empty() and snap.has("settings"):
		_saved_main_tool_settings[kind] = (snap["settings"] as Dictionary).duplicate(true)


func _apply_tool_settings_dict(c: InkCanvas, kind: String, st: Dictionary, hex := "") -> void:
	match kind:
		"pen":
			c.brush_size = clampf(float(st.get("brush_size", c.brush_size)), 0.2, 25.0)
			c.color_index = c.color_index_for_preset(hex, int(st.get("color_index", c.color_index)), false)
			c.width_dynamics_mode = int(st.get("width_dynamics_mode", c.width_dynamics_mode))
			c.width_dynamics_strength = float(st.get("width_dynamics_strength", c.width_dynamics_strength))
			c.nib_angle_deg = float(st.get("nib_angle_deg", c.nib_angle_deg))
			c.pressure_curve_mode = int(st.get("pressure_curve_mode", c.pressure_curve_mode))
			c.stroke_taper_mode = int(st.get("stroke_taper_mode", c.stroke_taper_mode))
			c.stroke_taper_strength = float(st.get("stroke_taper_strength", c.stroke_taper_strength))
			c.smoothing_algorithm = int(st.get("smoothing_algorithm", c.smoothing_algorithm))
			c.smoothing = float(st.get("smoothing", c.smoothing))
			c.stroke_end_catchup = bool(st.get("stroke_end_catchup", c.stroke_end_catchup))
			c.end_catchup_strength = float(st.get("end_catchup_strength", c.end_catchup_strength if c.stroke_end_catchup else 0.0))
			c.line_cleanup = float(st.get("line_cleanup", c.line_cleanup))
			c.use_pressure = bool(st.get("use_pressure", c.use_pressure))
			c.min_pressure_scale = float(st.get("min_pressure_scale", c.min_pressure_scale))
			c.width_response = float(st.get("width_response", 0.5))
			c.stroke_taper_length = float(st.get("stroke_taper_length", 1.0))
			c.ink_effect = int(st.get("ink_effect", 0))
			c.ink_strength = float(st.get("ink_strength", 1.0))
			c.ink_length = float(st.get("ink_length", 300.0))
			c.ink_color2 = str(st.get("ink_color2", "light"))
			c.pen_look = InkBrush.tidy(st["pen_look"]) if st.get("pen_look") is Dictionary else {}
			if st.get("width_mix") is Dictionary:
				c.width_mix = (st["width_mix"] as Dictionary).duplicate()
			if st.has("pressure_points") and int(st.get("pressure_curve_mode", 0)) == PenDynamics.PressureCurve.CUSTOM:
				_use_pressure_points(st["pressure_points"])
			c.line_dashed = bool(st.get("line_dashed", false))
			c.pen_fill_enabled = bool(st.get("pen_fill_enabled", false))
			c.fill_opacity = float(st.get("fill_opacity", c.fill_opacity))
		"highlighter":
			c.highlighter_size = clampf(float(st.get("highlighter_size", c.highlighter_size)), 4.0, 50.0)
			c.highlighter_color_index = c.color_index_for_preset(hex, int(st.get("highlighter_color_index", c.highlighter_color_index)), true)
			c.highlighter_opacity = float(st.get("highlighter_opacity", c.highlighter_opacity))
			c.highlighter_straight_line = bool(st.get("highlighter_straight_line", c.highlighter_straight_line))
			c.hl_look = InkBrush.tidy(st["hl_look"]) if st.get("hl_look") is Dictionary else {}
			c.smoothing = float(st.get("smoothing", c.smoothing))
		"hull_highlighter":
			c.hull_highlighter_rect_mode = bool(st.get("hull_highlighter_rect_mode", false))
			c.highlighter_color_index = c.color_index_for_preset(hex, int(st.get("highlighter_color_index", c.highlighter_color_index)), true)
			c.hull_highlighter_opacity = float(st.get("hull_highlighter_opacity", c.hull_highlighter_opacity))
			c.hull_highlighter_radius = float(st.get("hull_highlighter_radius", c.hull_highlighter_radius))
			c.rect_highlight_corner_radius = float(st.get("rect_highlight_corner_radius", c.rect_highlight_corner_radius))
		"shape":
			c.line_shape_mode = str(st.get("line_shape_mode", "line"))
			c.brush_size = clampf(float(st.get("brush_size", c.brush_size)), 0.2, 25.0)
			c.color_index = c.color_index_for_preset(hex, int(st.get("color_index", c.color_index)), false)
			c.line_dashed = bool(st.get("line_dashed", false))
			c.shape_fill_enabled = bool(st.get("shape_fill_enabled", false))
			c.fill_opacity = float(st.get("fill_opacity", c.fill_opacity))
			c.shape_corner_radius = float(st.get("shape_corner_radius", 0.0))
			c.arrow_head_scale = float(st.get("arrow_head_scale", 1.0))
			c.arrow_head_style = int(st.get("arrow_head_style", 0))
			c.coord_axes_mode = clampi(int(st.get("coord_axes_mode", 0)), 0, 3)
			c.coord_arrows = clampi(int(st.get("coord_arrows", 1)), 0, 2)
			c.coord_ticks = bool(st.get("coord_ticks", true))
			c.coord_grid = bool(st.get("coord_grid", false))
			c.coord_tick_step = float(st.get("coord_tick_step", 32.0))
			c.grid_shape_rows = clampi(int(st.get("grid_shape_rows", 4)), 1, 24)
			c.grid_shape_cols = clampi(int(st.get("grid_shape_cols", 4)), 1, 24)
		"eraser":
			c.eraser_partial = bool(st.get("eraser_partial", true))
			c.eraser_radius_px = float(st.get("eraser_radius_px", 14.0))
			c.eraser_affects_highlighters = bool(st.get("eraser_affects_highlighters", true))
		"select":
			c.selection_rect_mode = bool(st.get("selection_rect_mode", false))
			c.select_strokes = bool(st.get("select_strokes", true))
			c.select_highlights = bool(st.get("select_highlights", true))
			c.select_images = bool(st.get("select_images", true))
			c.select_pdfs = bool(st.get("select_pdfs", true))
		"text":
			c.text_size = float(st.get("text_size", 20.0))
			c.color_index = c.color_index_for_preset(hex, int(st.get("color_index", c.color_index)), false)


func _exit_tool_preset_mode(c: InkCanvas) -> void:
	_active_tool_preset_id = ""
	if c == null or _saved_main_tool_settings.is_empty():
		_saved_main_tool_settings.clear()
		return
	for k_var in _saved_main_tool_settings.keys():
		var kind := str(k_var)
		var st_v: Variant = _saved_main_tool_settings[k_var]
		if st_v is Dictionary:
			_apply_tool_settings_dict(c, kind, st_v as Dictionary)
	_saved_main_tool_settings.clear()
	c._refresh()


func _activate_tool_preset(pid: String) -> void:
	var pr_var: Variant = _find_tool_preset(pid)
	var c := get_active_canvas()
	if not (pr_var is Dictionary) or c == null:
		return
	var pr: Dictionary = pr_var
	var kind := str(pr.get("tool_kind", "pen"))
	var st: Dictionary = pr.get("settings", {})
	_snapshot_main_tool_settings(c, kind)
	_active_toolbar_group_id = ""
	_active_tool_preset_id = pid
	_last_used_preset_by_kind[kind] = pid
	var tool_t := _preset_tool_enum(kind)
	c._set_tool(tool_t)
	_apply_tool_settings_dict(c, kind, st, str(pr.get("color", "")))
	c._refresh()
	_sync_toolbar()


func _update_active_preset_from_canvas() -> void:
	if _active_tool_preset_id.is_empty():
		return
	var c := get_active_canvas()
	if c == null:
		return
	var arr := _get_tool_presets()
	for i in range(arr.size()):
		if arr[i] is Dictionary and str(arr[i].get("id", "")) == _active_tool_preset_id:
			var expected_tool := _preset_tool_enum(str(arr[i].get("tool_kind", "pen")))
			if c.current_tool != expected_tool:
				return
			var updated := _build_preset_dict_from_canvas(c, _active_tool_preset_id, str(arr[i].get("name", "")))
			if not updated.is_empty():
				arr[i] = updated
				workspace_settings["tool_presets"] = arr
				var pb: Button = tool_preset_buttons.get(_active_tool_preset_id, null)
				if is_instance_valid(pb):
					UiIcons.apply_button_icon(pb, str(updated.get("icon", "pen")), clampf(roundf(20.0 * _get_effective_toolbar_scale()), 10.0, 64.0) * 0.86)
					_attach_preset_visual_badge(pb, updated)
			return


static var StickerPanel: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://sticker_panel.gd")
var _sticker_at: Variant = null       # where the page was held when stickers were asked for


func _ensure_stamp_popup() -> void:
	if stamp_popup != null:
		return
	stamp_popup = StickerPanel.new()
	stamp_popup.visible = false
	stamp_popup.add_theme_stylebox_override("panel", _make_hud_style(12, 12, 12))
	stamp_popup.mark = _mark_choice
	stamp_popup.place_mode = str(workspace_settings.get("sticker_place", "many" if bool(workspace_settings.get("sticker_stamp_mode", false)) else "once"))
	stamp_popup.draw_thumb = func(st: Dictionary) -> Image:
		var c := get_active_canvas()
		return await c.render_sticker_thumb(st) if c != null else null
	stamp_popup.close_requested.connect(func():
		stamp_popup.set_pinned(false)
		_disarm_stamp()
		_hide_all_popups()
	)
	stamp_popup.use_requested.connect(_use_sticker)
	stamp_popup.drop_requested.connect(func(st: Dictionary, g: Vector2): _place_sticker(st, g))
	stamp_popup.save_requested.connect(_save_selection_as_sticker)
	stamp_popup.import_requested.connect(_open_sticker_import)
	stamp_popup.export_requested.connect(_export_sticker_pack)
	stamp_popup.place_mode_changed.connect(func(m: String):
		workspace_settings["sticker_place"] = m
		if m == "middle":
			_disarm_stamp()
	)
	stamp_popup.message.connect(func(t: String, act: String, cb: Callable): _assist.notify_user(t, act, cb))
	canvas_area.add_child(stamp_popup)


func _open_stamp_popup(at: Variant = null) -> void:
	_hide_all_popups()
	_ensure_stamp_popup()
	_sticker_at = at
	_style_lazy_popup(stamp_popup)
	_fill_stickers()
	if not (stamp_popup.visible and stamp_popup.pinned):
		_position_popup_near(stamp_popup, _sticker_anchor())


func _fill_stickers(pack := "") -> void:
	var c := get_active_canvas()
	stamp_popup.pal = _get_active_theme_def()
	stamp_popup.paper = _sample_paper(c)
	stamp_popup.can_save = c != null and c._has_selection()
	stamp_popup.fill(pack)


func _sticker_anchor() -> Control:
	for b in [_extra_tool_btns.get("sticker"), btn_insert_plus]:
		if b != null and is_instance_valid(b) and b.is_visible_in_tree():
			return b
	return btn_settings


func _on_sticker_button() -> void:
	var c := get_active_canvas()
	if stamp_popup != null and stamp_popup.visible:
		stamp_popup.set_pinned(false)
		_disarm_stamp()
		_hide_all_popups()
		return
	if c != null and c.stamp_tex != null:
		_disarm_stamp()
		return
	_open_stamp_popup()


func _use_sticker(st: Dictionary) -> void:
	if stamp_popup.place_mode == "middle":
		_place_sticker(st, Vector2.INF)
		return
	var img: Image = null
	if str(st.get("kind", "")) == "svg":
		img = StemTools.render_svg(st, 512)
	elif str(st.get("kind", "")) == "image":
		img = StemTools.load_stamp_image(st)
	var tex: Texture2D = ImageTexture.create_from_image(img) if img != null else StickerPanel.texture_of(str(st.get("id", "")))
	if tex == null:
		return
	_stamp_now = st
	for c in canvases:
		c.set_stamp(tex, StemTools.natural_size(st))
	if not stamp_popup.pinned:
		_hide_all_popups()
		if stamp_popup.place_mode == "many":
			_assist.notify_user("Tap to place", "Done", _disarm_stamp, true)
	_sync_toolbar()


var _stamp_now: Dictionary = {}


func _on_stamp_placed(at: Vector2, c: InkCanvas) -> void:
	if _stamp_now.is_empty():
		return
	var once: bool = stamp_popup.place_mode != "many"
	var ok := c.insert_sticker(_stamp_now, at, false)
	if not ok:
		_assist.notify_user("Can't read this sticker")
	if once or not ok:
		_disarm_stamp()


func _disarm_stamp() -> void:
	if _stamp_now.is_empty():
		return
	_stamp_now = {}
	_assist.hide_notice()
	for c in canvases:
		c.set_stamp(null)
	if stamp_popup != null:
		stamp_popup.armed_id = ""
		stamp_popup._grid.propagate_call("queue_redraw")
	_sync_toolbar()


func _place_sticker(st: Dictionary, global_pos: Vector2) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	if global_pos != Vector2.INF:
		for cv in canvases:
			if cv.visible and cv.get_global_rect().has_point(global_pos):
				c = cv
	var at := c.get_viewport_center_world() if global_pos == Vector2.INF else c.to_world(c.from_global(global_pos))
	if global_pos == Vector2.INF and _sticker_at is Vector2:
		at = _sticker_at
	_hide_all_popups()
	if not c.insert_sticker(st, at):
		_assist.notify_user("Can't read this sticker")


func _save_selection_as_sticker() -> void:
	var c := get_active_canvas()
	if c == null or not c._has_selection():
		return
	var list := StemTools.load_user_stamps()
	var st := c.make_sticker_from_selection("Sticker %d" % (list.size() + 1))
	if st.is_empty():
		_assist.notify_user("Nothing to save")
		return
	var open := stamp_popup != null and stamp_popup.visible
	var pack: String = stamp_popup.target_pack() if open else StemTools.MY_PACK
	st["pack"] = pack
	list.append(st)
	StemTools.save_user_stamps(list)
	if open:
		_fill_stickers(pack)
	else:
		_assist.notify_user("Sticker saved")


func _open_sticker_import() -> void:
	if IOSBridge.is_available():
		IOSBridge.open_file_picker(["image", "public.zip-archive", "public.data"], "import_stickers")
		return
	if stamp_image_dialog == null:
		stamp_image_dialog = FileDialog.new()
		stamp_image_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
		stamp_image_dialog.access = FileDialog.ACCESS_FILESYSTEM
		stamp_image_dialog.use_native_dialog = (OS.get_name() in ["Android", "iOS"])
		stamp_image_dialog.filters = PackedStringArray(["*.svg, *.png, *.jpg, *.jpeg, *.webp, *.zip, *.wastickers ; Stickers and Packs"])
		stamp_image_dialog.files_selected.connect(_import_stickers)
		add_child(stamp_image_dialog)
	FileBox.open(stamp_image_dialog, _get_active_theme_def())


func _import_stickers(paths: PackedStringArray) -> void:
	_ensure_stamp_popup()
	_busy_begin("Importing stickers")
	await busy.show_now()
	var res := StemTools.import_files(paths, stamp_popup.target_pack())
	busy.finish()
	var n := int(res["count"])
	if n == 0:
		_assist.notify_user("No stickers found")
		return
	if not stamp_popup.visible:
		_open_stamp_popup()
	_fill_stickers(str(res["pack"]))
	# A see-through sheet with many pictures on it is usually meant to be cut up.
	if n == 1:
		var id := str(res["ids"][0])
		var st := StemTools.find_sticker(id, StemTools.load_user_stamps())
		var pic := StemTools.load_stamp_image(st) if str(st.get("kind", "")) == "image" else null
		var parts := StemTools.sheet_parts(pic).size() if pic != null else 0
		if parts > 1:
			_assist.notify_user("%d stickers on one sheet" % parts, "Split", func():
				StemTools.split_sheet(id)
				_fill_stickers(str(res["pack"]))
			)
			return
	if int(res["failed"]) > 0:
		_assist.notify_user("%d unreadable" % res["failed"])


func _export_sticker_pack(pack: String, list: Array) -> void:
	var tmp := ProjectSettings.globalize_path(EXPORT_TMP)
	DirAccess.make_dir_recursive_absolute(tmp)
	var out: Array[Dictionary] = []
	for st: Dictionary in list:
		var d := st.duplicate(true)
		if d.has("src"):
			# From the library: write its picture to a file first.
			var f_svg := "%s/%s.svg" % [tmp, str(d["name"]).validate_filename()]
			var f := FileAccess.open(f_svg, FileAccess.WRITE)
			if f == null:
				_export_note("Export failed", true)
				_clear_dir(tmp)
				return
			f.store_string(d["src"])
			f.close()
			d.erase("src")
			d["svg"] = f_svg
		out.append(d)
	var path := tmp + "/pack.zip"
	if not StemTools.export_pack(pack, out, path):
		_export_note("Export failed", true)
		return
	await _deliver_file(path, pack.validate_filename() + ".zip", "Exported")
	_clear_dir(tmp)


# ---- Toolbar buttons that do one thing right away, made when a toolbar first shows them.

const EXTRA_TOOLS := {
	"sticker": ["sticker", "Stickers"],
	"image": ["image", "Insert Image"],
	"undo": ["undo", "Undo"],
	"redo": ["redo", "Redo"],
	"aids": ["aids", "Drawing Aids"],
	"toolbox": ["toolbox", "All Tools"]
}
var _extra_tool_btns: Dictionary = {}


static var ToolWindow: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://tool_windows.gd")
static var BrushShelf: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://brush_shelf.gd")
const PageAids := preload("res://page_aids.gd")
var _tool_windows := {}
var _aids_save: Timer


const FindBar := preload("res://find_bar.gd")
var _find_bar: FindBar


func open_find(what := "") -> void:
	var c := get_active_canvas()
	if c == null:
		return
	if _find_bar == null:
		_find_bar = FindBar.new()
		_find_bar.visible = false
		canvas_area.add_child(_find_bar)
		_find_bar.closed.connect(_sync_toolbar)
	_find_bar.add_theme_stylebox_override("panel", _make_hud_style(8, 8, 6))
	_find_bar.open(c, what)
	_find_bar.reset_size()
	var w := _find_bar.get_combined_minimum_size()
	var r := Rect2(c.global_position.x - canvas_area.global_position.x + (c.size.x - w.x) * 0.5, 60.0, w.x, w.y)
	r.position.x = clampf(r.position.x, 8.0, maxf(8.0, canvas_area.size.x - w.x - 8.0))
	# Below the toolbar when that is in the way
	if floating_toolbox != null and floating_toolbox.visible:
		var t := Rect2(floating_toolbox.global_position - canvas_area.global_position, floating_toolbox.size * floating_toolbox.scale)
		if t.intersects(r):
			r.position.y = t.end.y + 8.0
	_find_bar.position = r.position.round()
	_sync_toolbar()


const Practice := preload("res://practice.gd")
var _practice: Practice


func open_practice() -> void:
	var c := get_active_canvas()
	if c == null:
		return
	if c._is_editing_text():
		c._commit_text_edit()
	if c._has_selection():
		c._clear_selection()
	if _tool_windows.has("tape") and _tool_windows["tape"].visible:
		_tool_windows["tape"].close()
	if c.aids.special == "tape":
		c.aids.use("")
	if c.aids.tapes().is_empty():
		_assist.notify_user("Cover answers with tape first")
		if c.aids.special != "tape":
			toggle_tool_window("tape")
		return
	if _practice == null:
		_practice = Practice.new()
		_practice.visible = false
		canvas_area.add_child(_practice)
		_practice.closed.connect(_sync_toolbar)
		_practice.next_note = func() -> Array:
			var c_now := get_active_canvas()
			return notes_manager.most_to_practice(c_now.current_notebook, c_now.current_note) if c_now != null else []
		_practice.next_asked.connect(func(folder: String, title: String) -> void:
			_practice.close()
			var i := _find_open_tab(folder, title)
			_activate_tab(i if i != -1 else _create_canvas_tab(folder, title, true))
			notes_manager.mark_note_opened(folder, title)
			open_practice.call_deferred()
		)
		notes_manager._find_practice()
	_practice.add_theme_stylebox_override("panel", _make_hud_style(12, 10, 8))
	_practice.ring = Color(_get_active_theme_def().get("accent", Color("3b82f6")), 1.0)
	_practice.lift = 24.0
	if floating_toolbox != null and floating_toolbox.visible:
		var t := Rect2(floating_toolbox.global_position - canvas_area.global_position, floating_toolbox.size * floating_toolbox.scale)
		if t.position.y > canvas_area.size.y * 0.6 and t.size.x > t.size.y:
			_practice.lift = canvas_area.size.y - t.position.y + 12.0
	_practice.open(c)
	_sync_toolbar()


func _tool_window_on(id: String) -> bool:
	var c := get_active_canvas()
	if id == "layers":
		return layers_popup != null and layers_popup.visible
	if id == "find":
		return _find_bar != null and _find_bar.visible
	if id == "practice":
		return _practice != null and _practice.visible
	if id == "words":
		return c != null and c.text_pick.on
	if id in ToolBox.SWITCHES:
		if c == null:
			return false
		match id:
			"snap": return Tuning.snap_on > 0.5
			"multi": return c.selection_add
			"fill_in": return c.shape_fill_enabled if c.current_tool == InkCanvas.Tool.LINE else c.pen_fill_enabled
			"auto_shape": return c.hold_shape_enabled
			"press_sw": return c.use_pressure
			"arrow_ends": return c.arrow_head_style & 4 != 0
			"arrow_bend": return c.arrow_head_style & 8 != 0
	if id == "share":
		return false
	if id == "share_box":
		return c != null and c.shot_shares
	if id == "read_box":
		return c != null and c.shot_reads
	if id in ToolBox.MODES:
		return c != null and c.aids.special == id
	if id in ToolBox.LYING:
		return bool(PageAids.value(id))
	if id in ["sym", "guide"]:
		return int(PageAids.value(id)) != 0
	if id == "toolbox":
		return _toolbox != null and _toolbox.visible
	if id == "aids" and c != null and c.aids.shown():
		return true
	return _tool_windows.has(id) and _tool_windows[id].visible


func _aids_changed() -> void:
	workspace_settings["aids"] = PageAids.cfg.duplicate()
	_save_aids_later()
	for cv in canvases:
		if cv != null and cv.overlay != null:
			cv.overlay.queue_redraw()


func _sync_windows() -> void:
	for w in _tool_windows.values():
		if w.visible:
			w.ui.sync()


## Switches a tool on or off. What lies on the page comes and goes by itself, the others bring their
## window along. Laser, tape and the like are on as long as theirs is open.
func toggle_tool_window(id: String) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	if id == "toolbox":
		_toggle_toolbox()
		return
	if id == "find":
		_hide_all_popups()
		if _find_bar != null and _find_bar.visible:
			_find_bar.close()
		else:
			open_find()
		return
	if id == "practice":
		_hide_all_popups()
		if _practice != null and _practice.visible:
			_practice.close()
		else:
			open_practice()
		return
	if id == "words":
		_hide_all_popups()
		var was := c.text_pick.on
		if not was:
			c._set_tool(c.current_tool)
			if not c.has_pdf_pages():
				_assist.notify_user("There is no PDF in this note")
				return
		c.text_pick.set_on(not was)
		_sync_toolbar()
		return
	if id == "layers":
		_toggle_layers_popup()
		_sync_toolbar()
		return
	if id in ToolBox.SWITCHES:
		_flip_switch(id, c)
		return
	if id == "share":
		_hide_all_popups()
		if c._has_selection():
			share_picture("selection", Rect2())
		else:
			_assist.notify_user("Select something first")
		return
	if id == "share_box":
		_hide_all_popups()
		if c.shot_shares:
			c._set_tool(_share_back)
		else:
			_share_back = c.current_tool
			c._set_tool(InkCanvas.Tool.SCREENSHOT)
			c.shot_shares = true
		_sync_toolbar()
		return
	if id == "read_box":
		_hide_all_popups()
		if c.shot_reads:
			c._set_tool(_share_back)
		else:
			_share_back = c.current_tool
			c._set_tool(InkCanvas.Tool.SCREENSHOT)
			c.shot_reads = true
		_sync_toolbar()
		return
	_hide_all_popups()
	if id in ToolBox.LYING:
		PageAids.cfg[id] = not bool(PageAids.value(id))
		if PageAids.cfg[id]:
			c.aids.tools.bring(id)
		elif _tool_windows.has(id) and _tool_windows[id].visible:
			_tool_windows[id].close()
		_aids_changed()
		_sync_windows()
		_sync_toolbar()
		return
	if id in ["sym", "guide"]:
		var on := int(PageAids.value(id)) != 0
		if on:
			workspace_settings["last_" + id] = int(PageAids.value(id))
			if _tool_windows.has(id) and _tool_windows[id].visible:
				_tool_windows[id].visible = false
		PageAids.cfg[id] = 0 if on else int(workspace_settings.get("last_" + id, 1))
		_aids_changed()
		_sync_windows()
		if on:
			_sync_toolbar()
			return
	elif id in ToolBox.MODES:
		if not _active_tool_preset_id.is_empty():
			_exit_tool_preset_mode(c)
		c.aids.use(id)
		if id == "pick" or c.aids.special != id:
			_sync_toolbar()
			return
	elif _tool_windows.has(id) and _tool_windows[id].visible:
		_tool_windows[id].close()
		return
	_open_tool_window(id)


var _share_back := InkCanvas.Tool.PEN   # the tool in use before the share box


func _flip_switch(id: String, c: InkCanvas) -> void:
	var on := not _tool_window_on(id)
	match id:
		"snap":
			_need_settings()._set_tune("snap_on", 1.0 if on else 0.0)
			_settings_pages.sync()
		"multi": c.selection_add = on
		"fill_in": _on_tool_setting("shape_fill_enabled" if c.current_tool == InkCanvas.Tool.LINE else "pen_fill_enabled", on)
		"auto_shape": _on_tool_setting("hold_shape_enabled", on)
		"press_sw": _on_tool_setting("use_pressure", on)
		"arrow_ends": _on_tool_setting("arrow_head_style", c.arrow_head_style ^ 4)
		"arrow_bend": _on_tool_setting("arrow_head_style", c.arrow_head_style ^ 8)
	if on and id in ["arrow_ends", "arrow_bend"]:
		_activate_tool_id(c, "shape_arrow")
	c._update_selection_menu()
	_sync_windows()
	_sync_toolbar()
	if _toolbox != null and _toolbox.visible:
		_toolbox.build()


## Hands a part of the page to other apps as a picture.
var _sharing := false


func share_picture(what: String, area: Rect2) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	if _sharing:
		return
	_sharing = true
	_busy_begin("Preparing the picture", false)
	var img: Image = null
	# What is on the screen is there at once, and as sharp as it was asked for unless one is zoomed out.
	if what == "area" and (Tuning.share_light > 0.5 or not c.dark_mode) and c.sharpness() >= Tuning.share_scale * 0.9:
		img = await c.picture_from_screen(area)
	if not is_instance_valid(c):
		busy.finish()
		_sharing = false
		return
	if img == null or img.is_empty():
		img = await _exporter.picture_of(c, what != "area", area, {"background": what == "area" or Tuning.share_paper > 0.5, "light": Tuning.share_light > 0.5, "scale": Tuning.share_scale})
	var tmp := ProjectSettings.globalize_path(EXPORT_TMP)
	var file := tmp + "/share_%d.png" % Time.get_ticks_usec()
	var ok := false
	if img != null and not img.is_empty():
		_clear_dir(tmp)
		DirAccess.make_dir_recursive_absolute(tmp)
		var paper: bool = what == "area" or Tuning.share_paper > 0.5
		var done := [FAILED]
		var tid := WorkerThreadPool.add_task(func():
			if paper:
				img.convert(Image.FORMAT_RGB8)
			done[0] = img.save_png(file)
		)
		while not WorkerThreadPool.is_task_completed(tid):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(tid)
		ok = done[0] == OK
	busy.finish()
	if ok:
		var stem := c.current_note.validate_filename().strip_edges() if is_instance_valid(c) else ""
		await _deliver_file(file, (stem if stem != "" else "Note") + ".png", "Exported")
	else:
		_export_note("Sharing failed", true)
	_clear_dir(tmp)
	_sharing = false
	if what == "area" and is_instance_valid(c) and c.current_tool == InkCanvas.Tool.SCREENSHOT:
		c._set_tool(_share_back)
		_sync_toolbar()


## The window of a tool, without switching it off when it is on already.
func open_tool_settings(id: String) -> void:
	_hide_all_popups()
	if id in ["pick", "toolbox", "share", "share_box", "read_box"] or id in ToolBox.SWITCHES and id != "snap":
		return
	if id in ["find", "words", "practice", "layers"]:
		if not _tool_window_on(id):
			toggle_tool_window(id)
		return
	if (id in ToolBox.MODES or id in ["sym", "guide"]) and not _tool_window_on(id):
		toggle_tool_window(id)
	else:
		_open_tool_window(id)


func _open_tool_window(id: String) -> void:
	if not _tool_windows.has(id):
		var w: Control = BrushShelf.new() if id == "brushes" else ToolWindow.new()
		w.visible = false
		canvas_area.add_child(w)
		w.setup(self, id)
		if id != "brushes":
			_style_lazy_popup(w)
			_touch_size_settings(w)
		w.closed.connect(func():
			var ac := get_active_canvas()
			if ac != null and id in ToolBox.MODES and ac.aids.special == id:
				ac.aids.use("")
			_sync_toolbar()
		)
		_tool_windows[id] = w
	_tool_windows[id].open()
	_sync_toolbar()


func _sync_tool_windows(c: InkCanvas) -> void:
	for id: String in ToolBox.MODES:
		if _tool_windows.has(id) and _tool_windows[id].visible and c.aids.special != id:
			_tool_windows[id].visible = false
	for id: String in _extra_tool_btns:
		if ToolBox.TOOLS.has(id) or id in ["aids", "toolbox"]:
			_mark_choice(_extra_tool_btns[id], _tool_window_on(id))
	if _tool_windows.has("brushes"):
		_tool_windows["brushes"].sync()


# ---- All tools at once

var _toolbox: ToolBox


func _toggle_toolbox() -> void:
	var open := _toolbox != null and _toolbox.visible
	_hide_all_popups()
	if open:
		_sync_toolbar()
		return
	if _toolbox == null:
		_toolbox = ToolBox.new()
		_toolbox.visible = false
		_toolbox.add_theme_stylebox_override("panel", _make_hud_style(12, 12, 10))
		canvas_area.add_child(_toolbox)
		_toolbox.state_of = _tool_window_on
		_toolbox.in_bar = func(id: String) -> bool: return _get_toolbar_items().has(id)
		_toolbox.picked.connect(func(id: String): toggle_tool_window(id))
		_toolbox.settings_asked.connect(open_tool_settings)
		_toolbox.pinned.connect(func(id: String, on: bool):
			var items := _get_toolbar_items()
			if on and not items.has(id):
				var at := items.find("toolbox")
				items.insert(at + 1 if at >= 0 else items.size(), id)
			elif not on:
				items.erase(id)
			_set_toolbar_items(items)
			move_popup_up.call_deferred(_toolbox)
		)
	_toolbox.pal = _get_active_theme_def()
	_toolbox.app_mode = app_mode()
	_style_lazy_popup(_toolbox)
	var from: Control = _extra_tool_btns.get("toolbox")
	if from == null or not from.is_visible_in_tree():
		from = btn_insert_plus
	var spot := Rect2(canvas_area.get_global_rect().get_center(), Vector2.ZERO)
	if from != null and from.is_visible_in_tree():
		spot = from.get_global_rect()
		if floating_toolbox != null and floating_toolbox.is_visible_in_tree() and floating_toolbox.get_global_rect().has_point(spot.get_center()):
			# Next to the whole toolbar, not over its other rows.
			var bar := floating_toolbox.get_global_rect()
			if bar.size.x > bar.size.y:
				spot = Rect2(spot.position.x, bar.position.y, spot.size.x, bar.size.y)
			else:
				spot = Rect2(bar.position.x, spot.position.y, bar.size.x, spot.size.y)
	_toolbox.open_at(spot, canvas_area)
	_sync_toolbar()


# Toolbars from before there was a button for all tools get one, once.
func _offer_toolbox() -> void:
	var items: Variant = workspace_settings.get("toolbar_items")
	if not (items is Array) or (items as Array).is_empty() or bool(workspace_settings.get("toolbox_offered", false)):
		return
	workspace_settings["toolbox_offered"] = true
	if items.has("toolbox"):
		return
	var at: int = items.find("aids")
	if at >= 0:
		items[at] = "toolbox"
		return
	at = items.find("insert")
	items.insert(at + 1 if at >= 0 else items.size(), "toolbox")


func move_popup_up(p: Control) -> void:
	if is_instance_valid(p):
		p.move_to_front()


# Settings that change with every step of a slider are written once things have calmed down.
func _save_aids_later() -> void:
	if _aids_save == null:
		_aids_save = Timer.new()
		_aids_save.one_shot = true
		_aids_save.wait_time = 1.5
		_aids_save.timeout.connect(_save_workspace)
		add_child(_aids_save)
	_aids_save.start()


func _on_color_picked(col: Color, c: InkCanvas) -> void:
	var hex := col.to_html(false)
	if c._is_highlighter_tool():
		c.highlighter_color_index = c.color_index_for_preset(hex, c.highlighter_color_index, true)
	else:
		c.color_index = c.color_index_for_preset(hex, c.color_index, false)
	_sync_toolbar()
	if palette_colors.any(func(p: Color) -> bool: return p.to_html(false) == hex):
		return
	var cref: WeakRef = weakref(c)
	_assist.notify_user("Color Picked", "Add to Colors", func():
		palette_colors.append(Color.html(hex))
		_sync_palette_to_canvases()
		_rebuild_color_buttons(true)
		var target: InkCanvas = cref.get_ref()
		if target != null:
			target.set_active_color_index(palette_colors.size() - 1)
		_sync_toolbar()
		_save_workspace()
	)


## Makes the selected drawing the shape of the pen.
func _use_selection_as_brush() -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var art := c.selection_as_shape()
	if art == "":
		_assist.notify_user("Nothing selected" if c.selected_strokes.is_empty() else "Too detailed for a brush")
		return
	workspace_settings["brush_shape"] = art
	var look := {"body": 2, "shape": 20, "art": art, "gap": 1.1}
	c._set_tool(InkCanvas.Tool.PEN)
	_store_tool_setting(c, "pen_look", InkBrush.tidy(look))
	if c.brush_size < 14.0:
		_set_current_tool_size(c, 18.0)
	_save_workspace()
	_sync_toolbar()
	_assist.notify_user("Your drawing is now the pen")


func _pick_brush_shape() -> void:
	var c := get_active_canvas()
	tool_popup.set_pinned(false)
	_hide_all_popups()
	c._set_tool(InkCanvas.Tool.LASSO_SELECT)
	_assist.notify_user("Select a drawing", "Use It", _use_selection_as_brush, true)


func _extra_tool_btn(id: String) -> Button:
	if not _extra_tool_btns.has(id):
		var b := Button.new()
		b.tooltip_text = EXTRA_TOOLS[id][1] if EXTRA_TOOLS.has(id) else ToolBox.name_of(id)
		if ToolBox.TOOLS.has(id) and id != "pick":
			ToolBox.hold(b, open_tool_settings.bind(id))
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			match id:
				"sticker": _on_sticker_button()
				"image":
					_hide_all_popups()
					_open_insert_image_dialog()
				"undo": if get_active_canvas() != null: get_active_canvas().undo()
				"redo": if get_active_canvas() != null: get_active_canvas().redo()
				_: toggle_tool_window(id)
		)
		_extra_tool_btns[id] = b
	var s_tb := _get_effective_toolbar_scale()
	var side := clampf(roundf(34.0 * s_tb), 22.0, 80.0)
	_extra_tool_btns[id].custom_minimum_size = Vector2(side, side)
	UiIcons.apply_button_icon(_extra_tool_btns[id], EXTRA_TOOLS[id][0] if EXTRA_TOOLS.has(id) else ToolBox.icon_of(id), clampf(roundf(20.0 * s_tb), 10.0, 64.0))
	return _extra_tool_btns[id]


func _on_canvas_send_to_formula_sheet_requested(bundle: Dictionary) -> void:
	var c := get_active_canvas()
	if c == null or bundle.is_empty() or c.current_notebook.is_empty():
		return
	var nb := c.current_notebook
	var target_note := "Formula Sheet"
	for cv in canvases:
		if cv != null and cv.current_notebook == nb and cv.current_note == target_note:
			cv.ensure_loaded_from_disk()     # a tab not looked at yet is still empty and would not be saved
			cv.append_bundle_below(bundle)
			cv.save_notes(true)
			return

	var nb_dir := notes_manager.get_folder_dir(nb) if notes_manager != null else ("user://notebooks/" + nb)
	if not DirAccess.dir_exists_absolute(nb_dir):
		DirAccess.make_dir_recursive_absolute(nb_dir)

	var note_path := notes_manager.get_note_path(nb, target_note) if notes_manager != null else nb_dir.path_join(target_note + ".json")
	var data: Dictionary = {"items": []}
	if notes_manager != null:
		notes_manager.wait_pending_writes(note_path)
	if FileAccess.file_exists(note_path):
		var parsed: Variant = NotesManager.read_json(FileAccess.get_file_as_bytes(note_path))
		if not NotesManager.is_note(parsed):
			_assist.notify_user("Can't read the Formula Sheet")
			return
		data = parsed
		NotesManager.drop_broken_items(data)
	var items: Array = data.get("items", [])

	var tmp_c := InkCanvas.new()
	tmp_c.current_notebook = nb
	tmp_c.current_note = target_note
	# What is there already only says where the free room begins.
	for it: Dictionary in items:
		if it.get("t") == "s":
			tmp_c.strokes.append(Stroke.from_dict(it["d"]))
		elif it.get("t") == "t":
			var nt := NoteText.from_dict(it["d"])
			if nt != null:
				tmp_c.texts.append(nt)
	var had_strokes := tmp_c.strokes.size()
	var had_texts := tmp_c.texts.size()

	tmp_c.append_bundle_below(bundle)

	for i in range(had_strokes, tmp_c.strokes.size()):
		items.append({"t": "s", "d": tmp_c.strokes[i].to_dict()})
	for i in range(had_texts, tmp_c.texts.size()):
		items.append({"t": "t", "d": tmp_c.texts[i].to_dict()})
	data["items"] = items
	tmp_c.free()
	if NotesManager.atomic_write_text(note_path, JSON.stringify(data), NotesManager.get_note_backup_path(note_path)) and notes_manager != null:
		notes_manager.ensure_note_created(nb, target_note)
		notes_manager.mark_preview_stale(nb, target_note)
		notes_manager.local_files_changed.emit()


# ---------------------------------------------------------------- Workspace Modes (Note Taking / Art / All)

const NOTES_TAG_ID := "note_taking"
const NOTES_TAG_NAME := "Note Taking"
const NOTES_DEFAULT_TAG_PENS := ["s:Ballpoint", "s:Gel Pen", "s:Fineliner", "s:Fountain", "s:Felt Tip", "s:Soft Pencil"]


func _ensure_notes_pen_tag() -> Dictionary:
	var raw_tags: Variant = workspace_settings.get("pen_tags", [])
	var tags: Array = []
	if raw_tags is Array:
		for e: Variant in raw_tags:
			if e is Dictionary and (e as Dictionary).has("id") and (e as Dictionary).get("pens") is Array:
				tags.append(e)
	for t: Dictionary in tags:
		if str(t.get("id", "")) == NOTES_TAG_ID or str(t.get("name", "")).to_lower() == "note taking":
			return t
	var created := {"id": NOTES_TAG_ID, "name": NOTES_TAG_NAME, "pens": NOTES_DEFAULT_TAG_PENS.duplicate()}
	tags.append(created)
	workspace_settings["pen_tags"] = tags
	return created


func _notes_tag_pens() -> Array:
	var tag := _ensure_notes_pen_tag()
	var pens: Variant = tag.get("pens", [])
	return (pens as Array).duplicate() if pens is Array else []


func _set_notes_tag_pens(new_pens: Array) -> void:
	var target := _ensure_notes_pen_tag()
	var target_id := str(target.get("id", NOTES_TAG_ID))
	var list: Array = (workspace_settings.get("pen_tags", []) as Array).duplicate(true)
	for t: Variant in list:
		if t is Dictionary and str((t as Dictionary).get("id", "")) == target_id:
			(t as Dictionary)["pens"] = new_pens.duplicate()
			break
	workspace_settings["pen_tags"] = list
	_save_aids_later()
	if _tool_windows.has("brushes") and _tool_windows["brushes"].visible:
		_tool_windows["brushes"].sync()
	if tool_popup != null:
		tool_popup.notes_tag_pens = new_pens.duplicate()


func _all_user_tags() -> Array:
	_ensure_notes_pen_tag()
	var raw_tags: Variant = workspace_settings.get("pen_tags", [])
	var out: Array = []
	if raw_tags is Array:
		for e: Variant in raw_tags:
			if e is Dictionary and (e as Dictionary).has("id") and (e as Dictionary).get("pens") is Array:
				out.append(e)
	return out


func _pen_display_name(key: String) -> String:
	if key.begins_with("s:"):
		var canon := key.substr(2)
		var names_var: Variant = workspace_settings.get("pen_names", {})
		if names_var is Dictionary and (names_var as Dictionary).has(key):
			var custom := str((names_var as Dictionary)[key]).strip_edges()
			if custom != "":
				return custom
		return canon
	if key.begins_with("o:"):
		var pid := key.substr(2)
		var pr: Variant = _find_tool_preset(pid)
		if pr is Dictionary:
			return str((pr as Dictionary).get("name", "Pen"))
		return "Pen"
	return key


func _rename_pen(key: String, new_name: String) -> void:
	var trimmed := new_name.strip_edges()
	if trimmed == "" or key == "":
		return
	if key.begins_with("s:"):
		var canon := key.substr(2)
		var names: Dictionary = (workspace_settings.get("pen_names", {}) as Dictionary).duplicate()
		if trimmed == canon:
			names.erase(key)
		else:
			names[key] = trimmed
		workspace_settings["pen_names"] = names
		_save_workspace()
	elif key.begins_with("o:"):
		var pid := key.substr(2)
		_on_preset_action(pid, "name", trimmed)
		if tool_popup != null and tool_popup._origin_own == pid:
			tool_popup._origin_name = trimmed
	var c := get_active_canvas()
	if tool_popup != null and tool_popup.visible and c != null:
		_feed_tool_panel(c)
		tool_popup._build()
		tool_popup.refit()
	if _tool_windows.has("brushes") and _tool_windows["brushes"].visible:
		_tool_windows["brushes"].sync()


func _style_naturally_in_cat(pen_key: String, cat_name: String) -> bool:
	if not pen_key.begins_with("s:"):
		return false
	var sname := pen_key.substr(2)
	for st: Dictionary in PenDynamics.STYLES:
		if str(st.get("name", "")) == sname:
			return str(st.get("cat", "")) == cat_name or str(st.get("also", "")) == cat_name
	return false


func _pen_tag_create(tag_name: String, initial_pens: Array) -> String:
	var trimmed := tag_name.strip_edges()
	if trimmed == "":
		return ""
	var tags := _all_user_tags().duplicate(true)
	var tid := "%x%x" % [int(Time.get_unix_time_from_system()), randi() % 4096]
	tags.append({"id": tid, "name": trimmed, "pens": initial_pens.duplicate()})
	workspace_settings["pen_tags"] = tags
	_save_aids_later()
	var c := get_active_canvas()
	if tool_popup != null and tool_popup.visible and c != null:
		_feed_tool_panel(c)
		tool_popup._build()
		tool_popup.refit()
	if _tool_windows.has("brushes") and _tool_windows["brushes"].visible:
		_tool_windows["brushes"].sync()
	return "#" + tid


func _pen_tag_add(pen_key: String, tag_id: String) -> void:
	if pen_key == "" or tag_id == "" or tag_id in ["All", "Mine"]:
		return
	if tag_id.begins_with("#"):
		var raw_id := tag_id.substr(1)
		var tags := _all_user_tags().duplicate(true)
		for t: Dictionary in tags:
			if str(t.get("id", "")) == raw_id:
				var pens: Array = t.get("pens", [])
				if not pens.has(pen_key):
					pens.append(pen_key)
				t["pens"] = pens
				break
		workspace_settings["pen_tags"] = tags
	elif tag_id == "Favorites":
		if pen_key.begins_with("s:"):
			var loved: Array = (workspace_settings.get("loved_pens", []) as Array).duplicate()
			var canon := pen_key.substr(2)
			if not loved.has(canon):
				loved.push_front(canon)
			workspace_settings["loved_pens"] = loved
	else:
		var removed: Dictionary = (workspace_settings.get("cat_tag_removed", {}) as Dictionary).duplicate(true)
		if removed.has(tag_id):
			var rlist: Array = (removed[tag_id] as Array).filter(func(k: Variant) -> bool: return str(k) != pen_key)
			if rlist.is_empty():
				removed.erase(tag_id)
			else:
				removed[tag_id] = rlist
			workspace_settings["cat_tag_removed"] = removed
		if not _style_naturally_in_cat(pen_key, tag_id):
			var added: Dictionary = (workspace_settings.get("cat_tag_added", {}) as Dictionary).duplicate(true)
			var alist: Array = (added.get(tag_id, []) as Array).duplicate()
			if not alist.has(pen_key):
				alist.append(pen_key)
			added[tag_id] = alist
			workspace_settings["cat_tag_added"] = added
	_save_aids_later()
	var c := get_active_canvas()
	if tool_popup != null and tool_popup.visible and c != null:
		_feed_tool_panel(c)
		tool_popup._build()
		tool_popup.refit()
	if _tool_windows.has("brushes") and _tool_windows["brushes"].visible:
		_tool_windows["brushes"].sync()


func _pen_tag_remove(pen_key: String, tag_id: String) -> void:
	if pen_key == "" or tag_id == "" or tag_id in ["All", "Mine"]:
		return
	if tag_id.begins_with("#"):
		var raw_id := tag_id.substr(1)
		var tags := _all_user_tags().duplicate(true)
		for t: Dictionary in tags:
			if str(t.get("id", "")) == raw_id:
				var pens: Array = (t.get("pens", []) as Array).filter(func(k: Variant) -> bool: return str(k) != pen_key)
				if raw_id == NOTES_TAG_ID and pens.is_empty():
					return
				t["pens"] = pens
				break
		workspace_settings["pen_tags"] = tags
	elif tag_id == "Favorites":
		if pen_key.begins_with("s:"):
			var loved: Array = (workspace_settings.get("loved_pens", []) as Array).duplicate()
			loved.erase(pen_key.substr(2))
			workspace_settings["loved_pens"] = loved
	elif tag_id == "Recent":
		if pen_key.begins_with("s:"):
			var rec: Array = (workspace_settings.get("recent_pens", []) as Array).duplicate()
			rec.erase(pen_key.substr(2))
			workspace_settings["recent_pens"] = rec
	else:
		var added: Dictionary = (workspace_settings.get("cat_tag_added", {}) as Dictionary).duplicate(true)
		if added.has(tag_id):
			var alist: Array = (added[tag_id] as Array).filter(func(k: Variant) -> bool: return str(k) != pen_key)
			if alist.is_empty():
				added.erase(tag_id)
			else:
				added[tag_id] = alist
			workspace_settings["cat_tag_added"] = added
		if _style_naturally_in_cat(pen_key, tag_id):
			var removed: Dictionary = (workspace_settings.get("cat_tag_removed", {}) as Dictionary).duplicate(true)
			var rlist: Array = (removed.get(tag_id, []) as Array).duplicate()
			if not rlist.has(pen_key):
				rlist.append(pen_key)
			removed[tag_id] = rlist
			workspace_settings["cat_tag_removed"] = removed
	_save_aids_later()
	var c := get_active_canvas()
	if tool_popup != null and tool_popup.visible and c != null:
		_feed_tool_panel(c)
		tool_popup._build()
		tool_popup.refit()
	if _tool_windows.has("brushes") and _tool_windows["brushes"].visible:
		_tool_windows["brushes"].sync()


const PEN_EXTRA_ORIGIN_KEYS := ["use_pressure", "min_pressure_scale", "smoothing", "smoothing_algorithm", "end_catchup_strength", "line_cleanup", "fill_opacity", "hold_shape_enabled", "hold_shape_delay", "width_mix"]


func _ensure_clean_pen_baseline(c: InkCanvas) -> void:
	if not _clean_pen_baseline.is_empty() or c == null:
		return
	for k: String in PEN_EXTRA_ORIGIN_KEYS:
		var v: Variant = c.get(k)
		_clean_pen_baseline[k] = v.duplicate(true) if v is Dictionary or v is Array else v


func _current_active_pen_key(c: InkCanvas) -> String:
	if _active_pen_key != "":
		return _active_pen_key
	if _active_tool_preset_id != "":
		return "o:" + _active_tool_preset_id
	if tool_popup != null and tool_popup._origin_own != "":
		return "o:" + tool_popup._origin_own
	if tool_popup != null and tool_popup._origin_name != "":
		return "s:" + tool_popup._origin_name
	if c != null:
		var ci := PenDynamics.style_of(c)
		if ci >= 0:
			return "s:" + str(PenDynamics.STYLES[ci].get("name", ""))
	return ""


func _capture_pen_working_settings(c: InkCanvas) -> Dictionary:
	var st: Dictionary = (_build_preset_dict_from_canvas(c).get("settings", {}) as Dictionary).duplicate(true)
	st.erase("color_index")
	st.erase("color_hex")
	for k: String in PEN_EXTRA_ORIGIN_KEYS:
		if not st.has(k):
			var v: Variant = c.get(k)
			st[k] = v.duplicate(true) if v is Dictionary or v is Array else v
	return st


func _build_clean_pen_origin(key: String, c: InkCanvas) -> Dictionary:
	_ensure_clean_pen_baseline(c)
	var out: Dictionary = _clean_pen_baseline.duplicate(true)
	out.merge(STYLE_KEYS.duplicate(true), true)
	if key.begins_with("s:"):
		var sname := key.substr(2)
		for st: Dictionary in PenDynamics.STYLES:
			if str(st.get("name", "")) == sname:
				for k: String in st:
					var v: Variant = st[k]
					out[k] = v.duplicate(true) if v is Dictionary or v is Array else v
				break
		var overrides_var: Variant = workspace_settings.get("style_overrides", {})
		if overrides_var is Dictionary and (overrides_var as Dictionary).has(key):
			var ov_raw: Variant = (overrides_var as Dictionary)[key]
			if ov_raw is Dictionary:
				var ov: Dictionary = ov_raw
				for k: String in ov:
					var v: Variant = ov[k]
					out[k] = v.duplicate(true) if v is Dictionary or v is Array else v
	elif key.begins_with("o:"):
		var pr: Variant = _find_tool_preset(key.substr(2))
		if pr is Dictionary and (pr as Dictionary).get("settings") is Dictionary:
			var pd: Dictionary = (pr as Dictionary)["settings"]
			for k: String in pd:
				var v: Variant = pd[k]
				out[k] = v.duplicate(true) if v is Dictionary or v is Array else v
	for k: String in ["name", "cat", "also", "tip", "color_index", "color_hex", "pressure_points"]:
		out.erase(k)
	out["pen_look"] = InkBrush.tidy(out.get("pen_look", {}))
	return out


func _sync_dirty_pen_state(c: InkCanvas) -> void:
	if c == null or c.current_tool != InkCanvas.Tool.PEN:
		return
	_ensure_clean_pen_baseline(c)
	var key := _current_active_pen_key(c)
	if key == "":
		return
	_active_pen_key = key
	if tool_popup == null:
		return
	if tool_popup._origin.is_empty():
		var canon := key.substr(2)
		var own := key.substr(2) if key.begins_with("o:") else ""
		if own != "":
			var pr: Variant = _find_tool_preset(own)
			if pr is Dictionary:
				canon = str((pr as Dictionary).get("name", "Pen"))
		tool_popup._take_origin(_build_clean_pen_origin(key, c), canon, own)
	if tool_popup._any_change():
		_dirty_pen_edits[key] = _capture_pen_working_settings(c)
	else:
		_dirty_pen_edits.erase(key)
	tool_popup.dirty_pen_keys = _dirty_pen_edits.keys()
	if tool_popup.visible:
		tool_popup.sync()
	if _tool_windows.has("brushes") and _tool_windows["brushes"].visible:
		_tool_windows["brushes"].sync()


func _override_pen_key(key: String) -> void:
	var c := get_active_canvas()
	if c == null or key == "":
		return
	var settings_to_save: Dictionary
	var used_canvas := false
	if key != _active_pen_key and _dirty_pen_edits.has(key):
		settings_to_save = (_dirty_pen_edits[key] as Dictionary).duplicate(true)
	else:
		settings_to_save = _capture_pen_working_settings(c)
		used_canvas = true
	if key.begins_with("o:"):
		var pid := key.substr(2)
		var arr := _get_tool_presets().duplicate()
		var idx := arr.find_custom(func(p: Variant) -> bool: return p is Dictionary and str(p.get("id", "")) == pid)
		if idx >= 0:
			var old_pd: Dictionary = arr[idx]
			var merged: Dictionary = (old_pd.get("settings", {}) as Dictionary).duplicate(true)
			for k: String in settings_to_save:
				var v: Variant = settings_to_save[k]
				merged[k] = v.duplicate(true) if v is Dictionary or v is Array else v
			old_pd["settings"] = merged
			arr[idx] = old_pd
			workspace_settings["tool_presets"] = arr
			_after_presets_changed()
	elif key.begins_with("s:"):
		var overrides: Dictionary = (workspace_settings.get("style_overrides", {}) as Dictionary).duplicate(true)
		overrides[key] = settings_to_save
		workspace_settings["style_overrides"] = overrides
	_dirty_pen_edits.erase(key)
	if used_canvas:
		_dirty_pen_edits.erase(_active_pen_key)
	if key == _current_active_pen_key(c) and tool_popup != null:
		var canon_name := key.substr(2)
		var own_id := key.substr(2) if key.begins_with("o:") else ""
		if own_id != "":
			var pr: Variant = _find_tool_preset(own_id)
			if pr is Dictionary:
				canon_name = str((pr as Dictionary).get("name", "Pen"))
		tool_popup._take_origin(_build_clean_pen_origin(key, c), canon_name, own_id)
	_save_workspace()
	if tool_popup != null and tool_popup.visible:
		_feed_tool_panel(c)
		tool_popup._build()
		tool_popup.refit()
	if _tool_windows.has("brushes") and _tool_windows["brushes"].visible:
		_tool_windows["brushes"].sync()
	if _assist != null:
		_assist.notify_user("Overrode " + _pen_display_name(key))


func _save_pen_as_new(source_key: String, tag_context: String) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var prev_active := _current_active_pen_key(c)
	var pr := _build_preset_dict_from_canvas(c)
	if pr.is_empty():
		return
	if source_key != "" and source_key != prev_active and _dirty_pen_edits.has(source_key):
		var src_st: Dictionary = (_dirty_pen_edits[source_key] as Dictionary).duplicate(true)
		var cur_st: Dictionary = (pr.get("settings", {}) as Dictionary).duplicate(true)
		cur_st.merge(src_st, true)
		pr["settings"] = cur_st
	var arr := _get_tool_presets().duplicate()
	var base_name := _pen_display_name(source_key) if source_key != "" else (str(tool_popup._origin_name).strip_edges() if tool_popup != null else "")
	if base_name != "":
		base_name = base_name.trim_suffix(" (Custom)") + " (Custom)"
	else:
		base_name = _preset_name_for(pr)
	var existing_names: Array[String] = []
	for ep: Variant in arr:
		if ep is Dictionary:
			existing_names.append(str((ep as Dictionary).get("name", "")))
	var final_name := base_name
	var suffix := 2
	while existing_names.has(final_name):
		final_name = "%s %d" % [base_name, suffix]
		suffix += 1
	pr["name"] = final_name
	arr.append(pr)
	workspace_settings["tool_presets"] = arr
	var pid := str(pr["id"])
	var new_key := "o:" + pid
	if tag_context == "#note_taking" or app_mode() == "notes":
		var pens := _notes_tag_pens()
		if not pens.has(new_key):
			pens.append(new_key)
		_set_notes_tag_pens(pens)
	elif tag_context != "" and not (tag_context in ["All", "Mine", "Favorites", "Recent"]):
		_pen_tag_add(new_key, tag_context)
	_dirty_pen_edits.erase(source_key)
	_dirty_pen_edits.erase(prev_active)
	_dirty_pen_edits.erase(new_key)
	_active_pen_key = new_key
	if source_key != "" and source_key != prev_active:
		_use_pen_settings(c, pr["settings"])
	if tool_popup != null:
		tool_popup._style_was = -1
		tool_popup._take_origin(pr["settings"], final_name, pid)
	_save_workspace()
	if tool_popup != null and tool_popup.visible:
		_feed_tool_panel(c)
		tool_popup._build()
		tool_popup.refit()
	if _tool_windows.has("brushes") and _tool_windows["brushes"].visible:
		_tool_windows["brushes"].sync()
	if _assist != null:
		_assist.notify_user("Saved as " + final_name)


func _revert_pen_key(key: String) -> void:
	var c := get_active_canvas()
	if key == "":
		return
	_dirty_pen_edits.erase(key)
	if c != null and key == _current_active_pen_key(c) and tool_popup != null and not tool_popup._origin.is_empty():
		var orig_copy: Dictionary = tool_popup._origin.duplicate(true)
		_use_pen_settings(c, orig_copy)
		_dirty_pen_edits.erase(key)
	if tool_popup != null:
		tool_popup.dirty_pen_keys = _dirty_pen_edits.keys()
		if tool_popup.visible and c != null:
			_feed_tool_panel(c)
			tool_popup.sync()
	if _tool_windows.has("brushes") and _tool_windows["brushes"].visible:
		_tool_windows["brushes"].sync()


func _activate_pen_key(key: String) -> void:
	var c := get_active_canvas()
	if c == null or key == "":
		return
	_ensure_clean_pen_baseline(c)
	if _active_pen_key != "" and _active_pen_key != key and c.current_tool == InkCanvas.Tool.PEN:
		_sync_dirty_pen_state(c)
	if _active_tool_preset_id != "":
		_exit_tool_preset_mode(c)
	if c.current_tool != InkCanvas.Tool.PEN:
		c._set_tool(InkCanvas.Tool.PEN)
	_ensure_tool_popup()
	var orig_st := _build_clean_pen_origin(key, c)
	var canon_name := key.substr(2)
	var own_id := ""
	if key.begins_with("s:"):
		var used: Array = workspace_settings.get("recent_pens", [])
		if not used.has(canon_name):
			workspace_settings["recent_pens"] = ([canon_name] + used).slice(0, 16)
			tool_popup.recent_pens = workspace_settings["recent_pens"]
		for i in PenDynamics.STYLES.size():
			if str(PenDynamics.STYLES[i].get("name", "")) == canon_name:
				tool_popup._style_was = i
				break
	elif key.begins_with("o:"):
		own_id = key.substr(2)
		var pr: Variant = _find_tool_preset(own_id)
		if pr is Dictionary:
			canon_name = str((pr as Dictionary).get("name", "Pen"))
		tool_popup._style_was = -1
	_active_pen_key = key
	tool_popup._origin_own = own_id
	tool_popup._take_origin(orig_st, canon_name, own_id)
	var apply_st: Dictionary = (_dirty_pen_edits[key] as Dictionary).duplicate(true) if _dirty_pen_edits.has(key) else orig_st
	_use_pen_settings(c, apply_st)
	_feed_tool_panel(c)
	if tool_popup.visible:
		tool_popup.sync()
	if _tool_windows.has("brushes") and _tool_windows["brushes"].visible:
		_tool_windows["brushes"].sync()

func app_mode() -> String:
	var m := str(workspace_settings.get("app_mode", "notes"))
	return m if m in ["notes", "art", "all"] else "notes"


func _item_allowed_in_mode(id: String, mode: String) -> bool:
	if mode == "all":
		return true
	if ToolBox.TOOLS.has(id):
		return ToolBox.allows(id, mode)
	if mode == "notes":
		return not (id in ["tip_left", "tip_right"])
	if mode == "art":
		return not (id in ["highlighter", "hull_highlighter", "vspace", "outline", "shape_coords"])
	return true


func _snapshot_mode_pen_state(c: InkCanvas) -> Dictionary:
	return {
		"brush_size": c.brush_size,
		"pen_look": c.pen_look.duplicate(true),
		"hl_look": c.hl_look.duplicate(true),
		"width_dynamics_mode": c.width_dynamics_mode,
		"width_dynamics_strength": c.width_dynamics_strength,
		"nib_angle_deg": c.nib_angle_deg,
		"stroke_taper_mode": c.stroke_taper_mode,
		"stroke_taper_strength": c.stroke_taper_strength,
		"smoothing": c.smoothing,
		"ink_effect": c.ink_effect,
		"ink_color2": c.ink_color2,
		"use_pressure": c.use_pressure,
		"pen_fill_enabled": c.pen_fill_enabled,
		"line_dashed": c.line_dashed,
		"highlighter_straight_line": c.highlighter_straight_line,
	}


func _restore_mode_pen_state(c: InkCanvas, ps: Dictionary) -> void:
	if ps.has("brush_size"):
		c.brush_size = float(ps["brush_size"])
	for k in ["pen_look", "hl_look", "width_dynamics_mode", "width_dynamics_strength", "nib_angle_deg", "stroke_taper_mode", "stroke_taper_strength", "smoothing", "ink_effect", "ink_color2", "use_pressure", "pen_fill_enabled", "line_dashed", "highlighter_straight_line"]:
		if ps.has(k):
			_store_tool_setting(c, k, ps[k])


func set_app_mode(mode: String, notify := true) -> void:
	if not (mode in ["notes", "art", "all"]):
		mode = "notes"
	var old_mode := app_mode()
	if mode != old_mode:
		var c := get_active_canvas()
		if bool(workspace_settings.get("mode_switch_toolbar", true)):
			var bars: Dictionary = {}
			var raw_bars: Variant = workspace_settings.get("mode_bars", {})
			if raw_bars is Dictionary:
				bars = (raw_bars as Dictionary).duplicate(true)
			var old_snap: Dictionary = _snapshot_tb_edit_state()
			if c != null:
				old_snap["pen_state"] = _snapshot_mode_pen_state(c)
			bars[old_mode] = old_snap
			workspace_settings["mode_bars"] = bars
			if bars.has(mode) and bars[mode] is Dictionary:
				var snap: Dictionary = (bars[mode] as Dictionary).duplicate(true)
				if snap.has("tool_presets"):
					snap["tool_presets"] = _keep_own_presets(snap["tool_presets"])
				_restore_tb_edit_state(snap)
				if c != null and snap.has("pen_state") and snap["pen_state"] is Dictionary:
					_restore_mode_pen_state(c, snap["pen_state"])
				elif mode == "notes" and c != null and (not c.pen_look.is_empty() or c.brush_size > 10.0):
					_restore_mode_pen_state(c, {
						"brush_size": 2.0, "pen_look": {}, "hl_look": {},
						"width_dynamics_mode": int(PenDynamics.Mode.PRESSURE_LINEAR), "width_dynamics_strength": 0.35,
						"stroke_taper_mode": 0, "smoothing": 0.25, "ink_effect": 0,
						"pen_fill_enabled": false, "line_dashed": false,
					})
			elif mode == "art":
				_apply_toolbar_preset("art_studio")
			elif mode == "notes":
				_apply_toolbar_preset("default")
				if c != null and (not c.pen_look.is_empty() or c.brush_size > 10.0):
					_restore_mode_pen_state(c, {
						"brush_size": 2.0, "pen_look": {}, "hl_look": {},
						"width_dynamics_mode": int(PenDynamics.Mode.PRESSURE_LINEAR), "width_dynamics_strength": 0.35,
						"stroke_taper_mode": 0, "smoothing": 0.25, "ink_effect": 0,
						"pen_fill_enabled": false, "line_dashed": false,
					})
		workspace_settings["app_mode"] = mode
		for cv in canvases:
			if cv != null and is_instance_valid(cv):
				cv.app_mode = mode
		if mode == "notes":
			for wid in ["brushes", "reference"]:
				if _tool_windows.has(wid) and _tool_windows[wid].visible:
					_tool_windows[wid].close()
			if not bool(workspace_settings.get("notes_show_layers", false)) and layers_popup != null and layers_popup.visible:
				layers_popup.visible = false
		elif mode == "art":
			for wid in ["calc", "convert", "graph", "elements", "timer", "dice", "laser", "spot", "tape"]:
				if _tool_windows.has(wid) and _tool_windows[wid].visible:
					_tool_windows[wid].close()
			if pdf_outline_popup != null and pdf_outline_popup.visible:
				pdf_outline_popup.visible = false
			if c != null and c.current_tool in [InkCanvas.Tool.HIGHLIGHTER, InkCanvas.Tool.HULL_HIGHLIGHTER, InkCanvas.Tool.VERTICAL_SPACE]:
				c._set_tool(InkCanvas.Tool.PEN)
		if insert_popup != null and insert_popup.visible:
			insert_popup.visible = false
		if _toolbox != null and _toolbox.visible:
			_toolbox.visible = false
		if color_palette_popup != null and color_palette_popup.visible:
			color_palette_popup.app_mode = mode
			color_palette_popup.rebuild()
		if tool_popup != null:
			tool_popup.app_mode = mode
			if tool_popup.visible:
				_show_tool_in_panel(tool_popup.kind)
		if _toolbar_edit_mode:
			_rebuild_toolbar_edit_contents()
		if layouts_popup != null and layouts_popup.visible:
			_refresh_layouts_panel()
		_sync_mode_ui()
		_apply_mode_to_settings()
		_sync_pdf_nav_ui()
		_sync_toolbar()
		_save_workspace()
		if notify and _assist != null:
			_assist.notify_user({"notes": "Note Taking Mode", "art": "Art Mode", "all": "All Tools Mode"}[mode])
	else:
		_sync_mode_ui()
		_apply_mode_to_settings()


func _sync_mode_ui() -> void:
	var m := app_mode()
	for cv in canvases:
		if cv != null and is_instance_valid(cv):
			cv.app_mode = m
			if cv.selection_menu != null and cv.selection_menu.visible:
				cv._update_selection_menu()


func _apply_mode_to_settings() -> void:
	var m := app_mode()
	if settings_popup == null:
		return
	var c := get_active_canvas()
	var has_pdf := c != null and int(c.get_pdf_page_stats().get("count", 0)) > 0
	for i in _dropdown_sections.size():
		if str(_dropdown_sections[i]["title"]) == "PDF & Images":
			var show_pdf := (m != "art") or has_pdf
			(_dropdown_sections[i]["header"] as Control).visible = show_pdf
			if not show_pdf and i == _settings_current:
				_select_settings_page(0)
	if _settings_pages != null:
		_settings_pages.sync()

class_name NoteWorkspace
extends Control

const PDFExporterRes := preload("res://pdf_exporter.gd")

enum ViewMode { TABS, SPLIT }

@export var default_notebook: String = "General"

var current_mode: ViewMode = ViewMode.TABS
var canvases: Array[InkCanvas] = []
var active_tab_idx: int = 0
var split_left_idx: int = -1
var split_right_idx: int = -1
var _recent_tab_idx: int = -1

# Layout & Navigation Nodes
var tab_panel: PanelContainer
var tab_bar_row: HBoxContainer
var tab_center_box: HBoxContainer
var tab_scroll: ScrollContainer
var tab_strip: HBoxContainer
var btn_new_tab: Button
var _top_menus_docked := false
var _single_tab_chip: PanelContainer
var _single_tab_label: Label
var _single_tab_edit: LineEdit
var _top_menu_style_floating: StyleBoxFlat
var _top_menu_style_docked: StyleBoxEmpty
var _tab_pill_map: Array[PanelContainer] = []
var _renaming_tab_idx: int = -1
var _rename_line_edit: LineEdit = null
var _rebuilding_tabs := false

var canvas_area: Control
var split_container: HSplitContainer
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
var btn_pdf_outline: Button
var _add_sel_outline_slot: Control
var btn_add_sel_to_outline: Button
var _outline_thumb_tex_cache: Dictionary = {}
var _top_right_sep: VSeparator
var pdf_outline_popup: PanelContainer
var _pdf_outline_scroll: ScrollContainer
var _pdf_outline_vbox: VBoxContainer
var _pdf_outline_rows: Array = []
var _pdf_outline_hl_idx := -1
var _pdf_outline_ancestor_hl_idx := -1
var _pdf_outline_built_sig: String = ""
var _pdf_outline_cached_vis_rows: int = 0
var _outline_btn_styles_key: String = ""
var _outline_btn_styles_cache: Dictionary = {}
var _pdf_outline_collapsed_by_key: Dictionary = {}
var _pdf_outline_cur_key: String = ""
var _pdf_outline_count_lbl: Label
var _pdf_outline_btn_expand_all: Button
var _pdf_outline_btn_collapse_all: Button
var _pdf_outline_btn_pin: Button
var _pdf_outline_pinned := false
var _pdf_outline_owner_canvas: InkCanvas = null
var _outline_active_tab: String = "pdf"
var _outline_showing_custom := false
var _outline_tab_bar: HBoxContainer
var _outline_tab_pdf_btn: Button
var _outline_tab_custom_btn: Button
var _custom_outline_bar: HBoxContainer
var _custom_outline_title_edit: LineEdit
var _custom_outline_add_btn: Button
var _custom_outline_edit_btn: Button
var _custom_outline_editing := false
var _custom_outline_renaming_idx := -1
var _custom_outline_add_depth := 0
var _custom_outline_add_color: String = ""
var _custom_outline_filter_color: String = ""
var _outline_search_query: String = ""
var _outline_search_bar: HBoxContainer
var _outline_search_edit: LineEdit
var _custom_outline_depth_btn: Button
var _custom_outline_color_btn: Button
var _custom_outline_tag_bar: HBoxContainer
var _custom_outline_edit_bar: HBoxContainer
var _custom_outline_clear_confirm_until_msec := 0
var _co_drag_idx := -1
var _co_drop_idx := -1
var _co_drag_touch_idx := -1
var _co_drag_indicator: ColorRect
var _co_hold_timer: Timer
var _co_hold_candidate_idx := -1
var _co_hold_start_pos := Vector2.ZERO
var _co_hold_touch_idx := -1
var slider_outline_font_size: HSlider
var lbl_outline_font_size_val: Label
var outline_settings_popup: PanelContainer
var slider_ol_quick_font: HSlider
var lbl_ol_quick_font_val: Label
var chk_ol_quick_pin: CheckButton
var chk_ol_show_top_add: CheckButton
var _outline_hdr_hold_timer: Timer
var _outline_hdr_hold_active := false
var _outline_hdr_hold_pos := Vector2.ZERO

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
	"insert",
	"spacer",
	"colors",
	"spacer",
	"sizes"
]
const TOOLBAR_CATALOG: Array[Dictionary] = [
	{"id": "pen", "label": "Pen", "icon": "pen", "cat": "Drawing"},
	{"id": "highlighter", "label": "Highlight", "icon": "highlighter", "cat": "Drawing"},
	{"id": "hull_highlighter", "label": "Area HL", "icon": "lasso_highlighter", "cat": "Drawing"},
	{"id": "eraser", "label": "Eraser", "icon": "eraser", "cat": "Drawing"},
	{"id": "lasso_eraser", "label": "Sel Erase", "icon": "lasso_eraser", "cat": "Drawing"},
	{"id": "dashed", "label": "Dashed", "icon": "dashed", "cat": "Drawing"},
	{"id": "select", "label": "Select", "icon": "lasso", "cat": "Select & Shapes"},
	{"id": "rect_select", "label": "Rect Sel", "icon": "select_square", "cat": "Select & Shapes"},
	{"id": "vspace", "label": "V-Space", "icon": "vertical_space", "cat": "Select & Shapes"},
	{"id": "screenshot", "label": "Snapshot", "icon": "screenshot", "cat": "Utilities"},
	{"id": "text", "label": "Text", "icon": "text", "cat": "Drawing"},
	{"id": "insert", "label": "Insert", "icon": "plus", "cat": "Utilities"},
	{"id": "colors", "label": "Colors", "icon": "highlighter", "cat": "Utilities"},
	{"id": "sizes", "label": "Sizes", "icon": "shape_circle", "cat": "Utilities"}
]
const GROUPABLE_TOOLS: Array[Dictionary] = [
	{"id": "pen", "label": "Pen", "icon": "pen"},
	{"id": "highlighter", "label": "Highlight", "icon": "highlighter"},
	{"id": "hull_highlighter", "label": "Area HL", "icon": "lasso_highlighter"},
	{"id": "eraser", "label": "Eraser", "icon": "eraser"},
	{"id": "lasso_eraser", "label": "Sel Erase", "icon": "lasso_eraser"},
	{"id": "select", "label": "Select", "icon": "lasso"},
	{"id": "rect_select", "label": "Rect Sel", "icon": "select_square"},
	{"id": "vspace", "label": "V-Space", "icon": "vertical_space"},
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
var popup_group_box: VBoxContainer
var popup_group_row: HFlowContainer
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
var btn_add_size_preset: Button
var popup_preset_actions_row: HBoxContainer
var btn_preset_remove: Button
var btn_preset_done: Button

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
var _tabbar_hold_timer: Timer
var _tabbar_hold_active := false
var _tabbar_hold_pos := Vector2.ZERO
var _pdf_outline_grip_bl: Control
var _pdf_outline_grip_br: Control
var _pdf_outline_resizing := false
var _pdf_outline_resize_corner := ""
var _pdf_outline_resize_start_mouse := Vector2.ZERO
var _pdf_outline_resize_start_rect := Rect2()
var _pdf_outline_custom_size := Vector2.ZERO
var _outline_drag_active := false
var _outline_drag_scrolled := false
var _outline_drag_start_y := 0.0
var _outline_drag_start_scroll := 0
var _outline_drag_touch_idx := -1
var _outline_suppress_click_until_msec := 0
var _pal_drag_active := false
var _pal_drag_scrolled := false
var _pal_drag_start_y := 0.0
var _pal_drag_start_scroll := 0
var _pal_drag_touch_idx := -1
var _pal_suppress_click_until_msec := 0
var _syncing_pdf_page_edit := false
var btn_settings: Button
var stamp_popup: PanelContainer
var stamp_grid_vbox: VBoxContainer
var stamp_image_dialog: FileDialog
var tool_preset_buttons: Dictionary = {}
var _active_tool_preset_id: String = ""
var _saved_main_tool_settings: Dictionary = {}
var _last_used_preset_by_kind: Dictionary = {}
var btn_popup_save_preset: Button
var popup_save_preset_row: HBoxContainer
var btn_popup_hide_save_preset: Button
var btn_popup_save_preset_compact: Button
var btn_popup_delete_preset: Button
var popup_grid_box: VBoxContainer
var slider_popup_grid_rows: HSlider
var lbl_popup_grid_rows_val: Label
var slider_popup_grid_cols: HSlider
var lbl_popup_grid_cols_val: Label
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

const UI_FONT_IDS := ["default", "grotesk", "mono", "rounded", "serif"]
const UI_FONT_NAMES := {
	"default": "System Sans",
	"grotesk": "Space Grotesk",
	"mono": "IBM Plex Mono",
	"rounded": "Nunito Rounded",
	"serif": "Lora Editorial"
}
const UI_FONT_PATHS := {
	"grotesk": "res://fonts/SpaceGrotesk.ttf",
	"mono": "res://fonts/IBMPlexMono.ttf",
	"rounded": "res://fonts/Nunito.ttf",
	"serif": "res://fonts/Lora.ttf"
}

const UI_THEME_IDS := ["midnight", "light", "brutalist", "cassette", "retro_8bitdo", "pixel_cute", "terminal", "cyberpunk", "matcha", "nord"]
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
	"light": {
		"name": "Clean Light",
		"is_light": true,
		"whimsy": "light",
		"default_icon_set": "phosphor",
		"default_font": "grotesk",
		"icon_hex": "#1e293b",
		"hud_radius": 10,
		"btn_radius": 6,
		"tab_radius": 8,
		"border_w": 1,
		"shadow_size": 5,
		"shadow_offset": Vector2(0, 2),
		"shadow_color": Color(0.10, 0.16, 0.26, 0.10),
		"hud_bg": Color(0.96, 0.97, 0.99, 0.97),
		"docked_bg": Color(0.94, 0.96, 0.98, 0.99),
		"tab_bg": Color(0.89, 0.92, 0.95, 0.99),
		"tab_active_bg": Color(1.0, 1.0, 1.0, 1.0),
		"tab_inactive_bg": Color(0.84, 0.87, 0.92, 0.92),
		"btn_bg": Color(0.90, 0.92, 0.96, 0.95),
		"btn_hover": Color(0.83, 0.87, 0.93, 1.0),
		"accent": Color(0.16, 0.46, 0.92, 0.95),
		"border": Color(0.12, 0.18, 0.28, 0.18),
		"text": Color(0.10, 0.14, 0.20, 1.0),
		"browser_bg": Color(0.92, 0.94, 0.97, 1.0),
		"sidebar_bg": Color(0.97, 0.98, 0.99, 1.0),
		"panel_bg": Color(0.94, 0.96, 0.98, 1.0),
		"card_bg": Color(1.0, 1.0, 1.0, 0.98)
	},
	"brutalist": {
		"name": "Swiss Brutalist (Sharp)",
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
	"cassette": {
		"name": "Cassette Futurism",
		"is_light": true,
		"whimsy": "cassette",
		"default_icon_set": "lucide",
		"default_font": "mono",
		"icon_hex": "#1e1c18",
		"hud_radius": 2,
		"btn_radius": 2,
		"tab_radius": 2,
		"border_w": 2,
		"shadow_size": 2,
		"shadow_offset": Vector2(2, 2),
		"shadow_color": Color(0.14, 0.13, 0.10, 0.35),
		"hud_bg": Color(0.905, 0.878, 0.822, 0.99),
		"docked_bg": Color(0.885, 0.858, 0.798, 1.0),
		"tab_bg": Color(0.835, 0.805, 0.742, 1.0),
		"tab_active_bg": Color(0.955, 0.935, 0.892, 1.0),
		"tab_inactive_bg": Color(0.81, 0.78, 0.718, 0.96),
		"btn_bg": Color(0.935, 0.912, 0.865, 1.0),
		"btn_hover": Color(0.96, 0.83, 0.72, 1.0),
		"accent": Color(0.91, 0.35, 0.05, 1.0),
		"border": Color(0.20, 0.185, 0.155, 0.88),
		"text": Color(0.12, 0.11, 0.095, 1.0),
		"browser_bg": Color(0.855, 0.828, 0.77, 1.0),
		"sidebar_bg": Color(0.90, 0.875, 0.82, 1.0),
		"panel_bg": Color(0.88, 0.855, 0.80, 1.0),
		"card_bg": Color(0.95, 0.93, 0.885, 1.0)
	},
	"retro_8bitdo": {
		"name": "8BitDo Retro (NES)",
		"is_light": true,
		"whimsy": "retro_8bitdo",
		"default_icon_set": "pixel",
		"default_font": "mono",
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
		"name": "Pixel Forest (8-Bit)",
		"is_light": true,
		"whimsy": "pixel_forest",
		"default_icon_set": "pixel",
		"default_font": "mono",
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
		"name": "Retro CRT (Sharp)",
		"is_light": false,
		"whimsy": "terminal",
		"default_icon_set": "pixel",
		"default_font": "mono",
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
		"is_light": true,
		"icon_hex": "#1e293b",
		"shadow_color": Color(0.08, 0.12, 0.22, 0.12),
		"hud_bg": Color(0.94, 0.955, 0.98, 0.97),
		"docked_bg": Color(0.92, 0.94, 0.97, 0.99),
		"tab_bg": Color(0.87, 0.90, 0.945, 0.99),
		"tab_active_bg": Color(0.99, 0.995, 1.0, 1.0),
		"tab_inactive_bg": Color(0.83, 0.865, 0.92, 0.94),
		"btn_bg": Color(0.88, 0.91, 0.955, 0.96),
		"btn_hover": Color(0.81, 0.86, 0.935, 1.0),
		"accent": Color(0.22, 0.48, 0.88, 0.95),
		"border": Color(0.14, 0.20, 0.34, 0.20),
		"text": Color(0.10, 0.14, 0.22, 1.0),
		"browser_bg": Color(0.90, 0.925, 0.96, 1.0),
		"sidebar_bg": Color(0.955, 0.97, 0.99, 1.0),
		"panel_bg": Color(0.925, 0.945, 0.975, 1.0),
		"card_bg": Color(0.99, 0.995, 1.0, 0.98)
	},
	"light": {
		"is_light": false,
		"icon_hex": "",
		"shadow_color": Color(0.0, 0.0, 0.0, 0.30),
		"hud_bg": Color(0.115, 0.13, 0.16, 0.96),
		"docked_bg": Color(0.10, 0.115, 0.145, 0.99),
		"tab_bg": Color(0.085, 0.10, 0.125, 0.99),
		"tab_active_bg": Color(0.20, 0.24, 0.31, 0.98),
		"tab_inactive_bg": Color(0.125, 0.145, 0.18, 0.92),
		"btn_bg": Color(0.17, 0.195, 0.245, 0.94),
		"btn_hover": Color(0.23, 0.27, 0.34, 1.0),
		"accent": Color(0.36, 0.64, 1.0, 0.95),
		"border": Color(1.0, 1.0, 1.0, 0.15),
		"text": Color(0.94, 0.96, 0.98, 1.0),
		"browser_bg": Color(0.09, 0.10, 0.125, 1.0),
		"sidebar_bg": Color(0.12, 0.135, 0.165, 1.0),
		"panel_bg": Color(0.105, 0.12, 0.145, 1.0),
		"card_bg": Color(0.145, 0.165, 0.20, 0.96)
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
	"cassette": {
		"is_light": false,
		"icon_hex": "#f0e6d2",
		"shadow_color": Color(0.0, 0.0, 0.0, 0.65),
		"hud_bg": Color(0.13, 0.122, 0.108, 0.99),
		"docked_bg": Color(0.11, 0.104, 0.092, 1.0),
		"tab_bg": Color(0.09, 0.084, 0.074, 1.0),
		"tab_active_bg": Color(0.22, 0.20, 0.175, 1.0),
		"tab_inactive_bg": Color(0.14, 0.13, 0.115, 0.96),
		"btn_bg": Color(0.18, 0.168, 0.148, 1.0),
		"btn_hover": Color(0.32, 0.21, 0.12, 1.0),
		"accent": Color(0.98, 0.44, 0.12, 1.0),
		"border": Color(0.76, 0.70, 0.58, 0.65),
		"text": Color(0.94, 0.90, 0.82, 1.0),
		"browser_bg": Color(0.095, 0.09, 0.08, 1.0),
		"sidebar_bg": Color(0.13, 0.122, 0.108, 1.0),
		"panel_bg": Color(0.115, 0.108, 0.095, 1.0),
		"card_bg": Color(0.165, 0.155, 0.138, 1.0)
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
var _toolbox_drag_offset := Vector2.ZERO
var _tab_panel_style: StyleBoxFlat

# Tool / Preset Popup
var tool_popup: PanelContainer
var lbl_popup_title: Label
var popup_size_row: HBoxContainer
var _tool_popup_slider_rows: Array[HBoxContainer] = []
var lbl_popup_size_name: Label
var slider_popup_size: HSlider
var lbl_popup_size_val: Label
var popup_smooth_row: HBoxContainer
var slider_popup_smooth: HSlider
var lbl_popup_smooth_val: Label
var popup_opacity_row: HBoxContainer
var slider_popup_opacity: HSlider
var lbl_popup_opacity_val: Label
var popup_eraser_mode_row: HBoxContainer
var btn_eraser_partial: Button
var btn_eraser_whole: Button
var chk_popup_eraser_hl: CheckButton
var popup_select_box: VBoxContainer
var popup_sel_mode_row: HBoxContainer
var popup_sel_tb_row: HBoxContainer
var btn_sel_mode_lasso: Button
var btn_sel_mode_rect: Button
var btn_sel_mode_vspace: Button
var chk_popup_select_strokes: CheckButton
var chk_popup_select_hl: CheckButton
var chk_popup_select_img: CheckButton
var chk_popup_select_pdf: CheckButton
var btn_sel_sep_rect: Button
var btn_sel_sep_vspace: Button
var popup_lasso_eraser_box: VBoxContainer
var btn_le_partial: Button
var btn_le_whole: Button
var btn_le_lasso: Button
var btn_le_rect: Button
var popup_hull_mode_row: HBoxContainer
var btn_hull_mode_lasso: Button
var btn_hull_mode_rect: Button
var popup_rect_hl_radius_row: HBoxContainer
var slider_popup_rect_hl_radius: HSlider
var lbl_popup_rect_hl_radius_val: Label
var popup_fill_box: VBoxContainer
var chk_popup_fill: CheckButton
var popup_fill_opacity_row: HBoxContainer
var slider_popup_fill_opacity: HSlider
var lbl_popup_fill_opacity_val: Label
var popup_pen_box: VBoxContainer
var chk_popup_pressure: CheckButton
var chk_popup_hold_shape: CheckButton
var btn_popup_pen_adv: Button
var popup_pen_adv_scroll: ScrollContainer
var popup_pen_adv_box: VBoxContainer
var slider_popup_min_pressure: HSlider
var lbl_popup_min_pressure_val: Label
var opt_popup_pressure_curve: OptionButton
var lbl_popup_pressure_curve_desc: Label
var opt_popup_width_mode: OptionButton
var lbl_popup_width_mode_desc: Label
var slider_popup_width_strength: HSlider
var lbl_popup_width_strength_val: Label
var slider_popup_nib_angle: HSlider
var lbl_popup_nib_angle_val: Label
var opt_popup_taper_mode: OptionButton
var lbl_popup_taper_mode_desc: Label
var slider_popup_taper_strength: HSlider
var lbl_popup_taper_strength_val: Label
var opt_popup_smooth_algo: OptionButton
var lbl_popup_smooth_algo_desc: Label
var chk_popup_end_catchup: CheckButton
var slider_popup_hold_delay: HSlider
var lbl_popup_hold_delay_val: Label
var popup_shape_row: HBoxContainer
var popup_arrow_box: VBoxContainer
var slider_popup_arrow_head_size: HSlider
var lbl_popup_arrow_head_size_val: Label
var popup_arrow_style_buttons: Array[Button] = []
var popup_shape_corner_row: HBoxContainer
var slider_popup_shape_corner: HSlider
var lbl_popup_shape_corner_val: Label
var popup_coords_box: VBoxContainer
var popup_coord_mode_buttons: Array[Button] = []
var popup_coord_arrow_buttons: Array[Button] = []
var chk_popup_coord_ticks: CheckButton
var chk_popup_coord_grid: CheckButton
var slider_popup_coord_step: HSlider
var lbl_popup_coord_step_val: Label
var popup_shape_slots_row: HBoxContainer
var btn_shape_slot_add: Button
var btn_shape_slot_rem: Button
var lbl_shape_slot_count: Label
var shape_mode_buttons: Array[Button] = []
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
var chk_dark_mode_invert_images: CheckButton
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
var chk_pressure: CheckButton
var slider_min_pressure: HSlider
var lbl_min_pressure_val: Label
var opt_pressure_curve: OptionButton
var lbl_pressure_curve_desc: Label
var opt_width_mode: OptionButton
var lbl_width_mode_desc: Label
var slider_width_strength: HSlider
var lbl_width_strength_val: Label
var slider_nib_angle: HSlider
var lbl_nib_angle_val: Label
var opt_taper_mode: OptionButton
var lbl_taper_mode_desc: Label
var slider_taper_strength: HSlider
var lbl_taper_strength_val: Label
var opt_smooth_algo: OptionButton
var lbl_smooth_algo_desc: Label
var slider_def_smooth: HSlider
var lbl_def_smooth_val: Label
var chk_end_catchup: CheckButton
var chk_hold_shape: CheckButton
var slider_hold_delay: HSlider
var lbl_hold_delay_val: Label
var chk_dashed_default: CheckButton
var slider_dash_len: HSlider
var lbl_dash_len_val: Label
var slider_dash_gap: HSlider
var lbl_dash_gap_val: Label
var slider_hl_opacity: HSlider
var lbl_hl_opacity_val: Label
var slider_hull_opacity: HSlider
var lbl_hull_opacity_val: Label
var slider_set_rect_hl_radius: HSlider
var lbl_set_rect_hl_radius_val: Label
var slider_set_shape_corner: HSlider
var lbl_set_shape_corner_val: Label

# Eraser & Selection controls
var btn_set_eraser_partial: Button
var btn_set_eraser_whole: Button
var btn_set_le_partial: Button
var btn_set_le_whole: Button
var chk_set_le_rect: CheckButton
var slider_set_eraser_size: HSlider
var lbl_set_eraser_size_val: Label
var chk_eraser_hl: CheckButton
var chk_inverted_whole: CheckButton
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
var chk_touch_multitap: CheckButton
var chk_finger_draw: CheckButton
var slider_ui_scale: HSlider
var lbl_ui_scale_val: Label
var _ui_scale_dragging := false
var _ui_scale_apply_msec: int = -1000
var slider_toolbar_scale: HSlider
var lbl_toolbar_scale_val: Label
var _toolbar_scale_dragging := false

# Nextcloud / WebDAV Sync
var webdav_sync: WebDavSync = null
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
	"auto": "Auto: Separate pages if PDF is imported, else Fit Page",
	"fit": "Fit Page: Single page tightly framing all note content",
	"a4": "A4 Pages: Tiled A4 sheets across note content",
	"pdf_pages_expanded": "Expanded PDF: One page per PDF page, widened sideways to include side notes"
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
	{"id": "blueprint", "name": "Blueprint", "colors": ["0f172a", "0284c7", "e11d48", "f97316"]},
	{"id": "espresso_gold", "name": "Espresso & Gold", "colors": ["1c1410", "7c2d12", "ca8a04", "475569"]},
	{"id": "classic", "name": "Classic", "colors": ["111827", "1e40af", "dc2626", "15803d", "d97706"]},
	{"id": "kyoto_sakura", "name": "Kyoto Sakura", "colors": ["27232c", "e11d74", "fb7185", "4f46e5", "0f766e"]},
	{"id": "botanical", "name": "Botanical", "colors": ["292524", "166534", "c2410c", "a16207", "4d7c0f"]},
	{"id": "sunset_vapor", "name": "Sunset Vapor", "colors": ["1e1b4b", "f43f5e", "fb923c", "facc15", "a855f7", "06b6d4"]},
	{"id": "circuit_signals", "name": "Circuit & Signals", "colors": ["111827", "dc2626", "2563eb", "16a34a", "d97706", "7c3aed"]},
	{"id": "pastel_study", "name": "Pastel Study", "colors": ["334155", "818cf8", "f472b6", "34d399", "fbbf24", "c084fc"]},
	{"id": "tokyo_neon", "name": "Tokyo Night", "colors": ["1a1b26", "7aa2f7", "f7768e", "73daca", "e0af68", "bb9af7"]},
	{"id": "solarized", "name": "Solarized", "colors": ["073642", "268bd2", "2aa198", "859900", "b58900", "cb4b16", "d33682"]},
	{"id": "catppuccin", "name": "Catppuccin Mocha", "colors": ["1e1e2e", "89b4fa", "f38ba8", "a6e3a1", "f9e2af", "fab387", "cba6f7"]},
	{"id": "full_spectrum", "name": "Full Spectrum", "colors": ["111827", "dc2626", "f97316", "eab308", "16a34a", "06b6d4", "2563eb", "9333ea"]},
	{"id": "artist_gouache", "name": "Artist Gouache", "colors": ["1c1917", "b91c1c", "ea580c", "ca8a04", "15803d", "0f766e", "1d4ed8", "6d28d9", "be185d"]}
]

var palette_colors: Array[Color] = [
	Color.BLACK, Color("1f4fd8"), Color("d12f2f"), Color("1c8a3a"), Color("e6a700")
]
var color_palette_popup: PanelContainer
var _color_palette_scroll: ScrollContainer
var _color_palette_list: VBoxContainer
var _pal_creator_box: VBoxContainer
var _pal_creator_name: LineEdit
var _pal_creator_swatches_row: HBoxContainer
var _pal_creator_picker: ColorPicker
var _pal_creator_colors: Array[Color] = []
var _pal_creator_selected_idx: int = 0
var _pal_renaming_idx: int = -1
var _tb_custom_presets_box: VBoxContainer
var _tb_save_preset_name: LineEdit
var _tb_renaming_preset_id: String = ""
var _pal_creator_syncing: bool = false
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
	if OS.get_name() != "Android":
		return 3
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
		"dark_mode_invert_images": false,
		"dark_pdf_contrast": 1.55,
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
		"supersample": 2,
		"canvas_render_scale": 1.0,
		"msaa_level": int(Viewport.MSAA_4X),
		"live_stroke_aa": 1 if (OS.get_name() in ["Android", "iOS"]) else 2,
		"stroke_detail": 2,
		"pdf_quality": 2,
		"pdf_scale_mult": 1.0,
		"pdf_max_zoom_scale": 6.0 if (OS.get_name() in ["Android", "iOS"]) else 12.0,
		"pdf_max_tex_side": 3072 if (OS.get_name() in ["Android", "iOS"]) else 4096,
		"pdf_deep_tiles_enabled": not (OS.get_name() in ["Android", "iOS"]),
		"pdf_preload_pages": 1 if (OS.get_name() in ["Android", "iOS"]) else 2,
		"pdf_cache_mb": 128 if (OS.get_name() in ["Android", "iOS"]) else 192,
		"pdf_worker_threads": 2 if (OS.get_name() in ["Android", "iOS"]) else 3,
		"pdf_zoom_debounce_ms": 140 if (OS.get_name() in ["Android", "iOS"]) else 120,
		"fast_nav_low_res": false,
		"max_fps_cap": 0,
		"vsync_enabled": true,
		"battery_saver_idle": true,
		"idle_fps_limit": 20,
		"raw_stylus_input": true,
		"unload_inactive_tab_pdfs": true,
		"low_end_shaders": false,
		"low_ram_mode": false,
		"smooth_ui_corners": true,
		"ui_theme": "midnight",
		"ui_dark_mode": true,
		"icon_set": "lucide",
		"ui_font": "default",
		"theme_decorations": true,
		"theme_selection_handles": true,
		"ui_scale": 1.0,
		"toolbar_scale": 1.0,
		"outline_popup_w": 0.0,
		"outline_popup_h": 0.0,
		"outline_font_size": 11,
		"tab_compact_mode": false,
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
		"touch_multitap_undo_redo": true,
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
			"touch": InkCanvas.DEFAULT_TOUCH_MENU_ITEMS.duplicate()
		}
	}
	if is_ultra_low:
		def["canvas_render_scale"] = 0.75
		def["supersample"] = 1
		def["msaa_level"] = int(Viewport.MSAA_DISABLED)
		def["stroke_detail"] = 0
		def["pdf_quality"] = 0
		def["pdf_scale_mult"] = 0.70
		def["pdf_max_zoom_scale"] = 3.0
		def["pdf_max_tex_side"] = 1536
		def["pdf_deep_tiles_enabled"] = false
		def["pdf_preload_pages"] = 0
		def["pdf_cache_mb"] = 48
		def["pdf_worker_threads"] = 1
		def["pdf_zoom_debounce_ms"] = 260
		def["fast_nav_low_res"] = true
		def["max_fps_cap"] = 60
		def["idle_fps_limit"] = 12
		def["smooth_ui_corners"] = false
		def["low_end_shaders"] = true
		def["low_ram_mode"] = true
	elif is_low_end:
		def["canvas_render_scale"] = 0.90
		def["supersample"] = 1
		def["msaa_level"] = int(Viewport.MSAA_2X)
		def["stroke_detail"] = 0
		def["pdf_quality"] = 0
		def["pdf_scale_mult"] = 0.80
		def["pdf_max_zoom_scale"] = 4.0
		def["pdf_max_tex_side"] = 2048
		def["pdf_deep_tiles_enabled"] = false
		def["pdf_preload_pages"] = 0
		def["pdf_cache_mb"] = 64
		def["pdf_worker_threads"] = 1
		def["pdf_zoom_debounce_ms"] = 200
		def["fast_nav_low_res"] = true
		def["max_fps_cap"] = 60
		def["idle_fps_limit"] = 15
		def["smooth_ui_corners"] = false
		def["low_end_shaders"] = false
		def["low_ram_mode"] = true
	return def


func _init() -> void:
	workspace_settings = _get_default_settings()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMagnifyGesture or event is InputEventPanGesture:
		if _is_app_unfocused or _is_app_paused:
			_is_app_unfocused = false
			_is_app_paused = false
			for c in canvases:
				if is_instance_valid(c) and c.visible:
					c.set_background_throttled(false)
			_apply_active_fps_and_sleep()
	_note_user_activity()
	if event is InputEventMouseMotion and _tab_drag_idx == -1 and not _tab_bar_scrolling and not _pdf_outline_resizing and not _outline_drag_active and not _grip_pending_drag and not _tabbar_hold_active and not _outline_hdr_hold_active and not _toolbox_dragging and _tb_drag_slot_idx == -1 and not _tb_panel_dragging and _co_drag_idx == -1 and _co_hold_candidate_idx == -1 and _tb_palette_drag_kind.is_empty():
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
	if _co_hold_candidate_idx != -1:
		var is_chmove: bool = (event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _co_hold_touch_idx == -1) or (event is InputEventScreenDrag and event.index == _co_hold_touch_idx)
		var is_chrel: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION and _co_hold_touch_idx == -1) or (event is InputEventScreenTouch and (not event.pressed or event.is_canceled()) and event.index == _co_hold_touch_idx)
		if is_chmove:
			var chpos: Vector2 = (event as InputEventScreenDrag).position if event is InputEventScreenDrag else ((event as InputEventMouseMotion).global_position if (event as InputEventMouseMotion).global_position != Vector2.ZERO else get_global_mouse_position())
			if chpos.distance_to(_co_hold_start_pos) > 8.0:
				if _co_hold_timer != null:
					_co_hold_timer.stop()
				_co_hold_candidate_idx = -1
		elif is_chrel:
			if _co_hold_timer != null:
				_co_hold_timer.stop()
			_co_hold_candidate_idx = -1
	if _co_drag_idx != -1:
		var is_co_move: bool = (event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _co_drag_touch_idx == -1) or (event is InputEventScreenDrag and event.index == _co_drag_touch_idx)
		var is_co_rel: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION and _co_drag_touch_idx == -1) or (event is InputEventScreenTouch and (not event.pressed or event.is_canceled()) and event.index == _co_drag_touch_idx)
		if is_co_move:
			var cgpos: Vector2 = (event as InputEventScreenDrag).position if event is InputEventScreenDrag else ((event as InputEventMouseMotion).global_position if (event as InputEventMouseMotion).global_position != Vector2.ZERO else get_global_mouse_position())
			_update_co_drag_indicator(cgpos)
			get_viewport().set_input_as_handled()
			return
		elif is_co_rel:
			var c_src := _co_drag_idx
			var c_dst := _co_drop_idx
			_co_drag_idx = -1
			_co_drop_idx = -1
			_co_drag_touch_idx = -1
			_outline_suppress_click_until_msec = Time.get_ticks_msec() + 200
			if _co_drag_indicator != null:
				_co_drag_indicator.visible = false
			for rd_var in _pdf_outline_rows:
				var rc_d: Control = (rd_var as Dictionary).get("row", null)
				if rc_d != null and is_instance_valid(rc_d):
					rc_d.modulate.a = 1.0
			var ac_co := get_active_canvas()
			if ac_co != null and c_src >= 0 and c_dst >= 0:
				var moved := ac_co.reorder_custom_outline_entry(c_src, c_dst)
				if moved != c_src:
					_populate_pdf_outline_for_canvas(ac_co)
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
							_position_toolbar_edit_panel(floating_toolbox)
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
							var rx := lp.x / maxf(1.0, canvas_area.size.x)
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
				if not _tab_bar_scrolling and absf(gpos.x - _tab_drag_start.x) > 12.0:
					if _tab_hold_timer != null:
						_tab_hold_timer.stop()
					_tab_bar_scrolling = true
				elif not _tab_bar_scrolling and absf(gpos.y - _tab_drag_start.y) > 12.0:
					if _tab_hold_timer != null:
						_tab_hold_timer.stop()
				if _tab_bar_scrolling and tab_scroll != null:
					tab_scroll.scroll_horizontal = maxi(0, _tab_bar_scroll_start_val - roundi(gpos.x - _tab_drag_start.x))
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

	if _pdf_outline_resizing:
		if event is InputEventMouseMotion:
			if canvas_area != null and pdf_outline_popup != null:
				var delta := canvas_area.get_local_mouse_position() - _pdf_outline_resize_start_mouse
				var new_sz := _pdf_outline_resize_start_rect.size
				var anchor_rx := -1.0
				if _pdf_outline_resize_corner == "bl":
					new_sz = Vector2(_pdf_outline_resize_start_rect.size.x - delta.x, _pdf_outline_resize_start_rect.size.y + delta.y)
					anchor_rx = _pdf_outline_resize_start_rect.end.x
				else:
					new_sz = Vector2(_pdf_outline_resize_start_rect.size.x + delta.x, _pdf_outline_resize_start_rect.size.y + delta.y)
				_apply_outline_popup_size(new_sz, anchor_rx)
				_pdf_outline_custom_size = pdf_outline_popup.size
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_pdf_outline_resizing = false
			if _pdf_outline_custom_size.x >= 220.0 and _pdf_outline_custom_size.y >= 150.0:
				workspace_settings["outline_popup_w"] = _pdf_outline_custom_size.x
				workspace_settings["outline_popup_h"] = _pdf_outline_custom_size.y
			get_viewport().set_input_as_handled()
			return

	if pdf_outline_popup != null and pdf_outline_popup.visible and _pdf_outline_scroll != null and not _pdf_outline_resizing and _co_drag_idx == -1:
		if not _outline_drag_active:
			var is_mouse_press: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION)
			var is_touch_press: bool = (event is InputEventScreenTouch and event.pressed and not event.is_canceled())
			if is_mouse_press or is_touch_press:
				var gpos: Vector2 = (event as InputEventScreenTouch).position if is_touch_press else ((event as InputEventMouseButton).global_position if (event as InputEventMouseButton).global_position != Vector2.ZERO else get_global_mouse_position())
				if _pdf_outline_scroll.get_global_rect().has_point(gpos):
					var vbar := _pdf_outline_scroll.get_v_scroll_bar()
					var on_vbar := (vbar != null and vbar.visible and vbar.get_global_rect().has_point(gpos))
					if not on_vbar:
						_outline_drag_active = true
						_outline_drag_scrolled = false
						_outline_drag_start_y = gpos.y
						_outline_drag_start_scroll = _pdf_outline_scroll.scroll_vertical
						_outline_drag_touch_idx = (event as InputEventScreenTouch).index if is_touch_press else -1
		else:
			var is_mouse_move: bool = (event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _outline_drag_touch_idx == -1)
			var is_touch_move: bool = (event is InputEventScreenDrag and event.index == _outline_drag_touch_idx)
			var is_mouse_rel: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION and _outline_drag_touch_idx == -1)
			var is_touch_rel: bool = (event is InputEventScreenTouch and (not event.pressed or event.is_canceled()) and event.index == _outline_drag_touch_idx)
			if is_mouse_move or is_touch_move:
				var gpos_m: Vector2 = (event as InputEventScreenDrag).position if is_touch_move else ((event as InputEventMouseMotion).global_position if (event as InputEventMouseMotion).global_position != Vector2.ZERO else get_global_mouse_position())
				var dy := gpos_m.y - _outline_drag_start_y
				if not _outline_drag_scrolled and absf(dy) > 7.0:
					_outline_drag_scrolled = true
				if _outline_drag_scrolled:
					_pdf_outline_scroll.scroll_vertical = maxi(0, _outline_drag_start_scroll - roundi(dy))
					get_viewport().set_input_as_handled()
					return
			elif is_mouse_rel or is_touch_rel:
				var did_scroll := _outline_drag_scrolled
				_outline_drag_active = false
				_outline_drag_scrolled = false
				_outline_drag_touch_idx = -1
				if did_scroll:
					_outline_suppress_click_until_msec = Time.get_ticks_msec() + 180
					get_viewport().set_input_as_handled()
					return

	if color_palette_popup != null and color_palette_popup.visible and _color_palette_scroll != null:
		if not _pal_drag_active:
			var is_mouse_press_p: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION)
			var is_touch_press_p: bool = (event is InputEventScreenTouch and event.pressed and not event.is_canceled())
			if is_mouse_press_p or is_touch_press_p:
				var gpos_p: Vector2 = (event as InputEventScreenTouch).position if is_touch_press_p else ((event as InputEventMouseButton).global_position if (event as InputEventMouseButton).global_position != Vector2.ZERO else get_global_mouse_position())
				if _color_palette_scroll.get_global_rect().has_point(gpos_p):
					var vbar_p := _color_palette_scroll.get_v_scroll_bar()
					var on_vbar_p := (vbar_p != null and vbar_p.visible and vbar_p.get_global_rect().has_point(gpos_p))
					if not on_vbar_p:
						_pal_drag_active = true
						_pal_drag_scrolled = false
						_pal_drag_start_y = gpos_p.y
						_pal_drag_start_scroll = _color_palette_scroll.scroll_vertical
						_pal_drag_touch_idx = (event as InputEventScreenTouch).index if is_touch_press_p else -1
		else:
			var is_mouse_move_p: bool = (event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _pal_drag_touch_idx == -1)
			var is_touch_move_p: bool = (event is InputEventScreenDrag and event.index == _pal_drag_touch_idx)
			var is_mouse_rel_p: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION and _pal_drag_touch_idx == -1)
			var is_touch_rel_p: bool = (event is InputEventScreenTouch and (not event.pressed or event.is_canceled()) and event.index == _pal_drag_touch_idx)
			if is_mouse_move_p or is_touch_move_p:
				var gpos_pm: Vector2 = (event as InputEventScreenDrag).position if is_touch_move_p else ((event as InputEventMouseMotion).global_position if (event as InputEventMouseMotion).global_position != Vector2.ZERO else get_global_mouse_position())
				var dy_p := gpos_pm.y - _pal_drag_start_y
				if not _pal_drag_scrolled and absf(dy_p) > 7.0:
					_pal_drag_scrolled = true
				if _pal_drag_scrolled:
					_color_palette_scroll.scroll_vertical = maxi(0, _pal_drag_start_scroll - roundi(dy_p))
					get_viewport().set_input_as_handled()
					return
			elif is_mouse_rel_p or is_touch_rel_p:
				var did_scroll_p := _pal_drag_scrolled
				_pal_drag_active = false
				_pal_drag_scrolled = false
				_pal_drag_touch_idx = -1
				if did_scroll_p:
					_pal_suppress_click_until_msec = Time.get_ticks_msec() + 180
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

	if _outline_hdr_hold_active:
		if event is InputEventMouseMotion:
			if get_global_mouse_position().distance_to(_outline_hdr_hold_pos) > 10.0:
				if _outline_hdr_hold_timer != null:
					_outline_hdr_hold_timer.stop()
				_outline_hdr_hold_active = false
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if _outline_hdr_hold_timer != null:
				_outline_hdr_hold_timer.stop()
			_outline_hdr_hold_active = false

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
			_toolbox_dragging = false
			get_viewport().set_input_as_handled()
			return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F and event.ctrl_pressed:
			toggle_fullscreen()
		elif event.keycode == KEY_ESCAPE:
			if _renaming_tab_idx != -1:
				_cancel_inline_rename()
				get_viewport().set_input_as_handled()
			elif _any_popup_visible():
				_hide_all_popups()
				get_viewport().set_input_as_handled()


func _sync_ios_status_bar() -> void:
	if OS.get_name() != "iOS":
		return
	var fs_on := bool(workspace_settings.get("ios_fullscreen", true))
	var pal := _get_active_theme_def()
	var is_light_ui := bool(pal.get("is_light", false))
	var dark_top := (not is_light_ui) if (tab_panel != null and tab_panel.visible) else bool(workspace_settings.get("dark_mode", false))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs_on else DisplayServer.WINDOW_MODE_WINDOWED)
	IOSBridge.set_status_bar_hidden(fs_on, dark_top)


func toggle_fullscreen() -> void:
	if OS.get_name() == "iOS":
		var next_fs := not bool(workspace_settings.get("ios_fullscreen", true))
		workspace_settings["ios_fullscreen"] = next_fs
		_sync_ios_status_bar()
		_update_safe_area_top_padding()
		if is_inside_tree():
			get_tree().create_timer(0.25).timeout.connect(_update_safe_area_top_padding)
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
	set_process(IOSBridge.is_available())
	if OS.get_name() == "Android":
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)
	UiIcons.apply_smooth_theme(self)
	_setup_ui()
	_load_workspace()
	_is_initializing = false
	_apply_ui_scale(float(workspace_settings.get("ui_scale", 1.0)))
	var tb_sc := clampf(snappedf(float(workspace_settings.get("toolbar_scale", 1.0)), 0.05), 0.50, 2.00)
	workspace_settings["toolbar_scale"] = tb_sc
	_apply_toolbar_sizing()
	_rebuild_toolbox_layout()
	_apply_ui_theme_and_icons()
	_sync_toolbar()
	call_deferred("_setup_webdav_sync")
	_power_timer = Timer.new()
	_power_timer.wait_time = 0.5
	_power_timer.one_shot = false
	_power_timer.timeout.connect(_update_power_state)
	add_child(_power_timer)
	_power_timer.start()
	_last_activity_msec = Time.get_ticks_msec()
	_apply_vsync_setting()
	_apply_active_fps_and_sleep()
	_update_power_state()
	get_tree().root.files_dropped.connect(_on_workspace_files_dropped)


func _process(delta: float) -> void:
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
					c.update_external_hover(true, hpos - grect.position)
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
				_handle_pencil_double_tap(str(ev.get("action", "switch_eraser")))
			"files_picked":
				_handle_ios_files_picked(str(ev.get("tag", "")), ev.get("paths", []))
			"files_dropped":
				var raw_paths: Variant = ev.get("paths", [])
				if raw_paths is Array and not (raw_paths as Array).is_empty():
					var arr := PackedStringArray()
					for p in (raw_paths as Array):
						arr.append(str(p))
					var vp_sz := get_viewport().get_visible_rect().size
					var drop_pos := Vector2(float(ev.get("nx", 0.5)) * vp_sz.x, float(ev.get("ny", 0.5)) * vp_sz.y)
					_on_workspace_files_dropped(arr, drop_pos)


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
			c.import_pdf_file(p)
		else:
			if ext == "pdf":
				c.import_pdf_file(p)
			elif ext in ["png", "jpg", "jpeg", "webp", "bmp", "gif"]:
				image_paths.append(p)
	if not image_paths.is_empty():
		c.import_image_files(image_paths)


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
	var remaining := PackedStringArray()
	var imported_single_np := false
	for raw_entry in files:
		var local_p := _drop_entry_to_local_path(raw_entry)
		if local_p.get_extension().to_lower() == "np" and FileAccess.file_exists(local_p):
			var is_bulk := NPImporter.is_bulk_np(local_p)
			_import_np_as_new_note(local_p)
			if not is_bulk:
				imported_single_np = true
		else:
			remaining.append(raw_entry)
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
	var drop_world: Vector2 = target.to_world(gpos - target.global_position) if target.get_global_rect().has_point(gpos) else target.to_world(target.size * 0.5)
	target.handle_dropped_entries(remaining, drop_world)


func _exit_tree() -> void:
	_save_workspace(true)
	if notes_manager != null:
		notes_manager.wait_pending_writes()
	InkCanvas.wait_all_detached_tasks()
	IOSBridge.shutdown()
	InkCanvas.clear_static_caches()
	UiIcons.clear_cache()
	NoteImage.clear_static_caches()
	NoteText.clear_static_caches()
	PDFImporter.clear_static_caches()


const ACTIVE_SLEEP_USEC := 1000


func _note_user_activity() -> void:
	_last_activity_msec = Time.get_ticks_msec()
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


func _update_power_state() -> void:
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
	var idle_threshold_ms := 8000 if is_mobile else 2500
	if idle_saver and not any_busy and idle_ms >= idle_threshold_ms:
		_is_power_idle = true
		var idle_hz := clampi(int(workspace_settings.get("idle_fps_limit", 20)), 10, 60)
		OS.low_processor_usage_mode = true
		OS.low_processor_usage_mode_sleep_usec = clampi(roundi(1000000.0 / float(idle_hz)), 12000, 50000)
		Engine.max_fps = clampi(int(workspace_settings.get("max_fps_cap", 0)), 0, 240)
		_power_needs_restore = true
	elif _is_power_idle or _power_needs_restore:
		_is_power_idle = false
		_apply_active_fps_and_sleep()


func _notification(what: int) -> void:
	var is_ios := (OS.get_name() == "iOS")
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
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
			if webdav_sync != null and webdav_sync.is_enabled():
				IOSBridge.begin_background_task()
				webdav_sync.start_sync(false)
		elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
			if not is_ios:
				_is_app_unfocused = true
				_update_power_state()
			if webdav_sync != null and webdav_sync.is_enabled():
				IOSBridge.begin_background_task()
				webdav_sync.start_sync(false)
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		IOSBridge.on_app_resumed()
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
	return sm


# ---------------------------------------------------------------- Setup UI

func _setup_ui() -> void:
	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 0)
	add_child(vbox)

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
	tab_panel.gui_input.connect(func(ev: InputEvent): _on_tabbar_empty_gui_input(ev, false))
	vbox.add_child(tab_panel)

	tab_bar_row = HBoxContainer.new()
	tab_bar_row.add_theme_constant_override("separation", 8)
	tab_bar_row.gui_input.connect(func(ev: InputEvent): _on_tabbar_empty_gui_input(ev, false))
	tab_panel.add_child(tab_bar_row)

	tab_center_box = HBoxContainer.new()
	tab_center_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_center_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tab_center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_center_box.add_theme_constant_override("separation", 6)
	tab_center_box.gui_input.connect(func(ev: InputEvent): _on_tabbar_empty_gui_input(ev, false))
	tab_bar_row.add_child(tab_center_box)

	tab_scroll = ScrollContainer.new()
	tab_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_scroll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	tab_scroll.custom_minimum_size = Vector2(0, _get_tab_scroll_height())
	tab_scroll.gui_input.connect(func(ev: InputEvent): _on_tabbar_empty_gui_input(ev, true))
	tab_center_box.add_child(tab_scroll)

	tab_strip = HBoxContainer.new()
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

	_outline_hdr_hold_timer = Timer.new()
	_outline_hdr_hold_timer.one_shot = true
	_outline_hdr_hold_timer.wait_time = 0.40
	_outline_hdr_hold_timer.timeout.connect(func():
		if _outline_hdr_hold_active:
			_outline_hdr_hold_active = false
			_open_outline_settings_popup()
	)
	add_child(_outline_hdr_hold_timer)

	_co_hold_timer = Timer.new()
	_co_hold_timer.one_shot = true
	_co_hold_timer.wait_time = 0.28
	_co_hold_timer.timeout.connect(_on_co_hold_timeout)
	add_child(_co_hold_timer)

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
	canvas_area = Control.new()
	canvas_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_area.clip_contents = true
	canvas_area.resized.connect(_on_canvas_area_resized)
	vbox.add_child(canvas_area)

	split_container = HSplitContainer.new()
	split_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	split_container.drag_started.connect(_on_split_drag_started)
	split_container.dragged.connect(_on_split_dragged)
	split_container.drag_ended.connect(_on_split_drag_ended)
	canvas_area.add_child(split_container)

	notes_manager = NotesManager.new()
	notes_manager.note_opened.connect(_on_note_opened_from_manager)
	notes_manager.new_note_created.connect(_on_new_note_from_manager)
	notes_manager.pdf_note_imported.connect(_on_pdf_note_imported)
	notes_manager.note_renamed.connect(_on_note_renamed_in_manager)
	notes_manager.note_deleted.connect(_on_note_deleted_in_manager)
	notes_manager.note_moved.connect(_on_note_moved_in_manager)
	notes_manager.folder_moved.connect(_on_folder_moved_in_manager)
	notes_manager.folder_deleted.connect(_on_folder_deleted_in_manager)
	notes_manager.local_files_changed.connect(_on_local_files_changed_for_sync)
	notes_manager.sync_requested.connect(func(): _trigger_manual_sync())
	notes_manager.backup_requested.connect(_start_backup_all_notes)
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
	call_deferred("_layout_floating_hud")


func _setup_top_left_menu() -> void:
	_top_menu_style_floating = _make_hud_style(10, 8, 5)
	_top_menu_style_docked = StyleBoxEmpty.new()
	top_left_menu = PanelContainer.new()
	top_left_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	top_left_menu.position = Vector2(12, 12)
	top_left_menu.add_theme_stylebox_override("panel", _top_menu_style_floating)
	canvas_area.add_child(top_left_menu)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	top_left_menu.add_child(h)

	btn_back_notes = Button.new()
	UiIcons.apply_button_icon(btn_back_notes, "arrow_left", 18.0)
	btn_back_notes.custom_minimum_size = Vector2(32, 30)
	btn_back_notes.focus_mode = Control.FOCUS_NONE
	btn_back_notes.tooltip_text = "Notes & Notebooks (Ctrl+O)"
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
	btn_finger_draw.tooltip_text = "Finger Draw Mode: 1-finger draws, 2-finger pans & zooms"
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

	var h := HBoxContainer.new()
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
	edit_pdf_page.tooltip_text = "Current PDF page (edit & press Enter to jump)"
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
	btn_add_sel_to_outline.tooltip_text = "Add selection to Outline"
	btn_add_sel_to_outline.visible = false
	btn_add_sel_to_outline.pressed.connect(_on_add_selection_to_outline_pressed)
	_add_sel_outline_slot.add_child(btn_add_sel_to_outline)

	btn_pdf_outline = Button.new()
	UiIcons.apply_button_icon(btn_pdf_outline, "outline", 18.0)
	btn_pdf_outline.custom_minimum_size = Vector2(32, 30)
	btn_pdf_outline.focus_mode = Control.FOCUS_NONE
	btn_pdf_outline.tooltip_text = "Outline & Bookmarks"
	btn_pdf_outline.visible = false
	btn_pdf_outline.pressed.connect(_toggle_pdf_outline_popup)
	h.add_child(btn_pdf_outline)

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


func _setup_pdf_outline_popup() -> void:
	pdf_outline_popup = PanelContainer.new()
	pdf_outline_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	pdf_outline_popup.visible = false
	pdf_outline_popup.add_theme_stylebox_override("panel", _make_hud_style(10, 10, 10))

	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 4)
	ov.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ov.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pdf_outline_popup.add_child(ov)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	hdr.mouse_filter = Control.MOUSE_FILTER_STOP
	hdr.tooltip_text = "Hold for outline settings"
	hdr.gui_input.connect(_on_outline_hdr_gui_input)
	ov.add_child(hdr)

	var lbl_ot := Label.new()
	lbl_ot.text = "Outline"
	lbl_ot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_ot.mouse_filter = Control.MOUSE_FILTER_STOP
	lbl_ot.tooltip_text = "Hold for outline settings"
	lbl_ot.gui_input.connect(_on_outline_hdr_gui_input)
	lbl_ot.add_theme_font_size_override("font_size", 12)
	hdr.add_child(lbl_ot)

	_pdf_outline_btn_expand_all = Button.new()
	_pdf_outline_btn_expand_all.text = "Expand"
	_pdf_outline_btn_expand_all.flat = false
	_pdf_outline_btn_expand_all.focus_mode = Control.FOCUS_NONE
	_pdf_outline_btn_expand_all.custom_minimum_size = Vector2(0, 20)
	_pdf_outline_btn_expand_all.add_theme_font_size_override("font_size", 10)
	_pdf_outline_btn_expand_all.tooltip_text = "Expand all chapters"
	_pdf_outline_btn_expand_all.pressed.connect(func(): _set_all_pdf_outline_collapsed(false))
	hdr.add_child(_pdf_outline_btn_expand_all)

	_pdf_outline_btn_collapse_all = Button.new()
	_pdf_outline_btn_collapse_all.text = "Collapse"
	_pdf_outline_btn_collapse_all.flat = false
	_pdf_outline_btn_collapse_all.focus_mode = Control.FOCUS_NONE
	_pdf_outline_btn_collapse_all.custom_minimum_size = Vector2(0, 20)
	_pdf_outline_btn_collapse_all.add_theme_font_size_override("font_size", 10)
	_pdf_outline_btn_collapse_all.tooltip_text = "Collapse all chapters"
	_pdf_outline_btn_collapse_all.pressed.connect(func(): _set_all_pdf_outline_collapsed(true))
	hdr.add_child(_pdf_outline_btn_collapse_all)

	_pdf_outline_btn_pin = Button.new()
	UiIcons.apply_button_icon(_pdf_outline_btn_pin, "pin", 13.0)
	_pdf_outline_btn_pin.flat = true
	_pdf_outline_btn_pin.focus_mode = Control.FOCUS_NONE
	_pdf_outline_btn_pin.custom_minimum_size = Vector2(22, 20)
	_pdf_outline_btn_pin.tooltip_text = "Pin outline open"
	_pdf_outline_btn_pin.pressed.connect(func():
		_pdf_outline_pinned = not _pdf_outline_pinned
		_update_pdf_outline_pin_style()
	)
	hdr.add_child(_pdf_outline_btn_pin)
	_update_pdf_outline_pin_style()

	_outline_tab_bar = HBoxContainer.new()
	_outline_tab_bar.add_theme_constant_override("separation", 4)
	_outline_tab_bar.visible = false
	ov.add_child(_outline_tab_bar)

	_outline_tab_pdf_btn = Button.new()
	_outline_tab_pdf_btn.text = "PDF"
	_outline_tab_pdf_btn.focus_mode = Control.FOCUS_NONE
	_outline_tab_pdf_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_outline_tab_pdf_btn.custom_minimum_size = Vector2(0, 24)
	_outline_tab_pdf_btn.add_theme_font_size_override("font_size", 11)
	_outline_tab_pdf_btn.pressed.connect(func():
		_outline_active_tab = "pdf"
		_custom_outline_renaming_idx = -1
		var ac := get_active_canvas()
		if ac != null:
			_populate_pdf_outline_for_canvas(ac)
	)
	_outline_tab_bar.add_child(_outline_tab_pdf_btn)

	_outline_tab_custom_btn = Button.new()
	_outline_tab_custom_btn.text = "Custom"
	_outline_tab_custom_btn.focus_mode = Control.FOCUS_NONE
	_outline_tab_custom_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_outline_tab_custom_btn.custom_minimum_size = Vector2(0, 24)
	_outline_tab_custom_btn.add_theme_font_size_override("font_size", 11)
	_outline_tab_custom_btn.pressed.connect(func():
		_outline_active_tab = "custom"
		_custom_outline_renaming_idx = -1
		var ac := get_active_canvas()
		if ac != null:
			_populate_pdf_outline_for_canvas(ac)
	)
	_outline_tab_bar.add_child(_outline_tab_custom_btn)

	_custom_outline_bar = HBoxContainer.new()
	_custom_outline_bar.add_theme_constant_override("separation", 4)
	_custom_outline_bar.visible = false
	ov.add_child(_custom_outline_bar)

	_custom_outline_title_edit = LineEdit.new()
	_custom_outline_title_edit.placeholder_text = "Bookmark title..."
	_custom_outline_title_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_custom_outline_title_edit.custom_minimum_size = Vector2(0, 24)
	_custom_outline_title_edit.add_theme_font_size_override("font_size", 11)
	_custom_outline_title_edit.text_submitted.connect(func(_t: String): _on_add_custom_outline_pressed())
	_custom_outline_bar.add_child(_custom_outline_title_edit)

	_custom_outline_add_btn = Button.new()
	UiIcons.apply_button_icon(_custom_outline_add_btn, "plus", 13.0)
	_custom_outline_add_btn.focus_mode = Control.FOCUS_NONE
	_custom_outline_add_btn.custom_minimum_size = Vector2(26, 24)
	_custom_outline_add_btn.tooltip_text = "Add bookmark at current view"
	_custom_outline_add_btn.pressed.connect(_on_add_custom_outline_pressed)
	_custom_outline_bar.add_child(_custom_outline_add_btn)

	_custom_outline_edit_btn = Button.new()
	UiIcons.apply_button_icon(_custom_outline_edit_btn, "pen", 13.0)
	_custom_outline_edit_btn.focus_mode = Control.FOCUS_NONE
	_custom_outline_edit_btn.custom_minimum_size = Vector2(26, 24)
	_custom_outline_edit_btn.tooltip_text = "Edit / reorder custom outline"
	_custom_outline_edit_btn.pressed.connect(func():
		_custom_outline_editing = not _custom_outline_editing
		_custom_outline_renaming_idx = -1
		_custom_outline_clear_confirm_until_msec = 0
		var ac := get_active_canvas()
		if ac != null:
			_populate_pdf_outline_for_canvas(ac)
	)
	_custom_outline_bar.add_child(_custom_outline_edit_btn)

	_custom_outline_depth_btn = Button.new()
	_custom_outline_depth_btn.text = "H1"
	_custom_outline_depth_btn.focus_mode = Control.FOCUS_NONE
	_custom_outline_depth_btn.custom_minimum_size = Vector2(26, 24)
	_custom_outline_depth_btn.add_theme_font_size_override("font_size", 10)
	_custom_outline_depth_btn.tooltip_text = "New bookmark heading level (H1 / H2 / H3)"
	_custom_outline_depth_btn.pressed.connect(func():
		_custom_outline_add_depth = (_custom_outline_add_depth + 1) % 3
		_custom_outline_depth_btn.text = "H%d" % (_custom_outline_add_depth + 1)
	)
	_custom_outline_bar.add_child(_custom_outline_depth_btn)

	_custom_outline_color_btn = Button.new()
	_custom_outline_color_btn.text = "●"
	_custom_outline_color_btn.focus_mode = Control.FOCUS_NONE
	_custom_outline_color_btn.custom_minimum_size = Vector2(24, 24)
	_custom_outline_color_btn.add_theme_font_size_override("font_size", 11)
	_custom_outline_color_btn.tooltip_text = "New bookmark color tag (click to cycle)"
	_custom_outline_color_btn.modulate = Color(1, 1, 1, 0.45)
	_custom_outline_color_btn.pressed.connect(func():
		var ci := InkCanvas.CUSTOM_OUTLINE_COLORS.find(_custom_outline_add_color)
		ci = (ci + 1) % InkCanvas.CUSTOM_OUTLINE_COLORS.size()
		_custom_outline_add_color = InkCanvas.CUSTOM_OUTLINE_COLORS[ci]
		if _custom_outline_add_color.is_empty():
			_custom_outline_color_btn.modulate = Color(1, 1, 1, 0.45)
		else:
			_custom_outline_color_btn.modulate = Color.html(_custom_outline_add_color)
	)
	_custom_outline_bar.add_child(_custom_outline_color_btn)

	_outline_search_bar = HBoxContainer.new()
	_outline_search_bar.add_theme_constant_override("separation", 4)
	ov.add_child(_outline_search_bar)

	_outline_search_edit = LineEdit.new()
	_outline_search_edit.placeholder_text = "Filter outline..."
	_outline_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_outline_search_edit.custom_minimum_size = Vector2(0, 22)
	_outline_search_edit.add_theme_font_size_override("font_size", 10)
	_outline_search_edit.text_changed.connect(func(nt: String):
		_outline_search_query = nt.strip_edges().to_lower()
		_refresh_pdf_outline_visibility()
	)
	_outline_search_bar.add_child(_outline_search_edit)

	var btn_srch_clr := Button.new()
	btn_srch_clr.text = "×"
	btn_srch_clr.flat = false
	btn_srch_clr.focus_mode = Control.FOCUS_NONE
	btn_srch_clr.custom_minimum_size = Vector2(20, 22)
	btn_srch_clr.tooltip_text = "Clear filter"
	btn_srch_clr.pressed.connect(func():
		_outline_search_query = ""
		if _outline_search_edit != null:
			_outline_search_edit.text = ""
		_refresh_pdf_outline_visibility()
	)
	_outline_search_bar.add_child(btn_srch_clr)

	_custom_outline_tag_bar = HBoxContainer.new()
	_custom_outline_tag_bar.add_theme_constant_override("separation", 3)
	_custom_outline_tag_bar.visible = false
	ov.add_child(_custom_outline_tag_bar)

	_custom_outline_edit_bar = HBoxContainer.new()
	_custom_outline_edit_bar.add_theme_constant_override("separation", 4)
	_custom_outline_edit_bar.visible = false
	ov.add_child(_custom_outline_edit_bar)

	var b_sort_co := Button.new()
	b_sort_co.text = "Sort by Pos"
	b_sort_co.focus_mode = Control.FOCUS_NONE
	b_sort_co.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_sort_co.add_theme_font_size_override("font_size", 10)
	b_sort_co.pressed.connect(func():
		var ac := get_active_canvas()
		if ac != null:
			ac.sort_custom_outline_by_position()
			_populate_pdf_outline_for_canvas(ac)
	)
	_custom_outline_edit_bar.add_child(b_sort_co)

	var b_clr_co := Button.new()
	b_clr_co.name = "BtnClearOutline"
	b_clr_co.text = "Clear All"
	b_clr_co.focus_mode = Control.FOCUS_NONE
	b_clr_co.modulate = Color(1.0, 0.58, 0.58)
	b_clr_co.add_theme_font_size_override("font_size", 10)
	b_clr_co.pressed.connect(func():
		var now_ms := Time.get_ticks_msec()
		if now_ms > _custom_outline_clear_confirm_until_msec:
			_custom_outline_clear_confirm_until_msec = now_ms + 3000
			b_clr_co.text = "Confirm?"
			return
		_custom_outline_clear_confirm_until_msec = 0
		b_clr_co.text = "Clear All"
		var ac := get_active_canvas()
		if ac != null:
			ac.clear_custom_outline()
			_populate_pdf_outline_for_canvas(ac)
	)
	_custom_outline_edit_bar.add_child(b_clr_co)

	_co_drag_indicator = ColorRect.new()
	_co_drag_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_co_drag_indicator.visible = false
	_co_drag_indicator.z_index = 105
	canvas_area.add_child(_co_drag_indicator)

	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 10
	ov.add_child(sc)
	_pdf_outline_scroll = sc

	var sc_margin := MarginContainer.new()
	sc_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	sc_margin.add_theme_constant_override("margin_left", 0)
	sc_margin.add_theme_constant_override("margin_top", 0)
	sc_margin.add_theme_constant_override("margin_right", 14)
	sc_margin.add_theme_constant_override("margin_bottom", 0)
	sc.add_child(sc_margin)

	_pdf_outline_vbox = VBoxContainer.new()
	_pdf_outline_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pdf_outline_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	_pdf_outline_vbox.add_theme_constant_override("separation", 1)
	sc_margin.add_child(_pdf_outline_vbox)

	var ftr := HBoxContainer.new()
	ftr.add_theme_constant_override("separation", 4)
	ftr.custom_minimum_size = Vector2(0, 18)
	ov.add_child(ftr)

	_pdf_outline_grip_bl = Control.new()
	_pdf_outline_grip_bl.custom_minimum_size = Vector2(22, 18)
	_pdf_outline_grip_bl.mouse_filter = Control.MOUSE_FILTER_STOP
	_pdf_outline_grip_bl.mouse_default_cursor_shape = Control.CURSOR_BDIAGSIZE
	_pdf_outline_grip_bl.tooltip_text = "Drag to resize outline"
	_pdf_outline_grip_bl.draw.connect(func(): _draw_outline_resize_grip(_pdf_outline_grip_bl, "bl"))
	_pdf_outline_grip_bl.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			_start_outline_resize("bl")
			_pdf_outline_grip_bl.accept_event()
	)
	ftr.add_child(_pdf_outline_grip_bl)

	_pdf_outline_count_lbl = Label.new()
	_pdf_outline_count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pdf_outline_count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pdf_outline_count_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pdf_outline_count_lbl.add_theme_font_size_override("font_size", 10)
	ftr.add_child(_pdf_outline_count_lbl)

	_pdf_outline_grip_br = Control.new()
	_pdf_outline_grip_br.custom_minimum_size = Vector2(22, 18)
	_pdf_outline_grip_br.mouse_filter = Control.MOUSE_FILTER_STOP
	_pdf_outline_grip_br.mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
	_pdf_outline_grip_br.tooltip_text = "Drag to resize outline"
	_pdf_outline_grip_br.draw.connect(func(): _draw_outline_resize_grip(_pdf_outline_grip_br, "br"))
	_pdf_outline_grip_br.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			_start_outline_resize("br")
			_pdf_outline_grip_br.accept_event()
	)
	ftr.add_child(_pdf_outline_grip_br)

	canvas_area.add_child(pdf_outline_popup)


func _draw_outline_resize_grip(ctrl: Control, corner: String) -> void:
	if ctrl == null:
		return
	var pal := _get_active_theme_def()
	var col: Color = pal.get("subtext", pal.get("accent", Color(0.55, 0.6, 0.7)))
	col = Color(col.r, col.g, col.b, 0.75)
	var h := ctrl.size.y
	var w := ctrl.size.x
	for k in range(3):
		var d := 4.0 + float(k) * 4.5
		if corner == "bl":
			ctrl.draw_line(Vector2(2.0, h - 2.0 - d), Vector2(2.0 + d, h - 2.0), col, 1.4, true)
		else:
			ctrl.draw_line(Vector2(w - 2.0 - d, h - 2.0), Vector2(w - 2.0, h - 2.0 - d), col, 1.4, true)


func _start_outline_resize(corner: String) -> void:
	if pdf_outline_popup == null or canvas_area == null:
		return
	_pdf_outline_resizing = true
	_pdf_outline_resize_corner = corner
	_pdf_outline_resize_start_mouse = canvas_area.get_local_mouse_position()
	_pdf_outline_resize_start_rect = Rect2(pdf_outline_popup.position, pdf_outline_popup.size)


func _apply_outline_popup_size(target_sz: Vector2, anchor_right_x: float = -1.0) -> void:
	if pdf_outline_popup == null or canvas_area == null:
		return
	var max_w := maxf(240.0, canvas_area.size.x - 16.0)
	var max_h := maxf(180.0, canvas_area.size.y - 32.0)
	var w := clampf(target_sz.x, 220.0, max_w)
	var h := clampf(target_sz.y, 150.0, max_h)
	if _pdf_outline_scroll != null:
		_pdf_outline_scroll.custom_minimum_size = Vector2(maxf(196.0, w - 24.0), maxf(80.0, h - 72.0))
	pdf_outline_popup.custom_minimum_size = Vector2(w, h)
	pdf_outline_popup.size = Vector2(w, h)
	var px := pdf_outline_popup.position.x
	if anchor_right_x >= 0.0:
		px = anchor_right_x - w
	px = clampf(px, 8.0, maxf(8.0, canvas_area.size.x - w - 8.0))
	var py := clampf(pdf_outline_popup.position.y, 8.0, maxf(8.0, canvas_area.size.y - h - 8.0))
	pdf_outline_popup.position = Vector2(px, py)


func _on_co_hold_timeout() -> void:
	if _co_hold_candidate_idx < 0 or _custom_outline_editing:
		_co_hold_candidate_idx = -1
		return
	var idx := _co_hold_candidate_idx
	var touch_i := _co_hold_touch_idx
	var start_p := _co_hold_start_pos
	_co_hold_candidate_idx = -1
	_co_hold_touch_idx = -1
	_outline_drag_active = false
	_outline_drag_scrolled = false
	_co_drag_idx = idx
	_co_drop_idx = idx
	_co_drag_touch_idx = touch_i
	for rd_var in _pdf_outline_rows:
		var rd: Dictionary = rd_var
		if int(rd.get("custom_idx", rd.get("idx", -1))) == idx:
			var rc: Control = rd.get("row", null)
			if rc != null and is_instance_valid(rc):
				rc.modulate.a = 0.45
			break
	_update_co_drag_indicator(start_p if touch_i != -1 else get_global_mouse_position())


func _get_outline_thumb_row_height(ol_fs: int) -> float:
	return maxf(24.0, roundf(30.0 + float(ol_fs - 11) * 2.6))


func _get_outline_btn_styles(pal: Dictionary) -> Dictionary:
	var cache_key := "%s_%d_%d" % [
		str(workspace_settings.get("ui_theme", "midnight")),
		1 if bool(workspace_settings.get("ui_dark_mode", true)) else 0,
		int(pal.get("btn_radius", 6))
	]
	if _outline_btn_styles_key == cache_key and not _outline_btn_styles_cache.is_empty():
		return _outline_btn_styles_cache
	var acc: Color = pal.get("accent", Color(0.42, 0.68, 1.0))
	var txt_col: Color = pal.get("text", Color(0.94, 0.96, 0.98, 1.0))
	var hover_bg: Color = pal.get("btn_hover", Color(0.24, 0.28, 0.36, 1.0))
	var rad := int(pal.get("btn_radius", 6))

	var mk_sb := func(bg: Color, b_col: Color, bl: int, ba: int, ml: int, mr: int, mt: int, mb: int) -> StyleBoxFlat:
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 6, 1.0 if rad > 0 else 0.0)
		sb.bg_color = bg
		sb.border_color = b_col
		sb.set_border_width_all(ba)
		if bl > 0:
			sb.border_width_left = bl
		sb.set_corner_radius_all(rad)
		sb.content_margin_left = ml
		sb.content_margin_right = mr
		sb.content_margin_top = mt
		sb.content_margin_bottom = mb
		return sb

	var st := {
		"row_normal": mk_sb.call(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 4, 4, 2, 2),
		"row_l0_normal": mk_sb.call(Color(txt_col.r, txt_col.g, txt_col.b, 0.065), Color(0, 0, 0, 0), 0, 0, 5, 4, 4, 4),
		"row_hover": mk_sb.call(Color(hover_bg.r, hover_bg.g, hover_bg.b, 0.68), Color(acc.r, acc.g, acc.b, 0.35), 0, 0, 4, 4, 2, 2),
		"row_l0_hover": mk_sb.call(Color(hover_bg.r, hover_bg.g, hover_bg.b, 0.80), Color(acc.r, acc.g, acc.b, 0.45), 0, 0, 5, 4, 4, 4),
		"row_pressed": mk_sb.call(Color(acc.r, acc.g, acc.b, 0.30), acc, 1, 1, 4, 4, 2, 2),
		"row_active_normal": mk_sb.call(Color(acc.r, acc.g, acc.b, 0.24), acc, 3, 0, 6, 4, 2, 2),
		"row_active_hover": mk_sb.call(Color(acc.r, acc.g, acc.b, 0.34), acc, 3, 0, 6, 4, 2, 2),
		"row_active_pressed": mk_sb.call(Color(acc.r, acc.g, acc.b, 0.44), acc, 3, 1, 6, 4, 2, 2),
		"row_ancestor_normal": mk_sb.call(Color(acc.r, acc.g, acc.b, 0.12), Color(acc.r, acc.g, acc.b, 0.65), 2, 0, 6, 4, 3, 3),
		"row_ancestor_hover": mk_sb.call(Color(acc.r, acc.g, acc.b, 0.22), acc, 2, 0, 6, 4, 3, 3),
		"tiny_normal": mk_sb.call(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 2, 2, 1, 1),
		"tiny_hover": mk_sb.call(Color(hover_bg.r, hover_bg.g, hover_bg.b, 0.78), Color(0, 0, 0, 0), 0, 0, 2, 2, 1, 1),
		"tiny_pressed": mk_sb.call(Color(acc.r, acc.g, acc.b, 0.36), acc, 1, 1, 2, 2, 1, 1),
		"tiny_disabled": mk_sb.call(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 2, 2, 1, 1)
	}
	_outline_btn_styles_key = cache_key
	_outline_btn_styles_cache = st
	return st


func _apply_outline_row_btn_style(btn: Button, styles: Dictionary, is_l0_pdf: bool = false, state: String = "normal") -> void:
	if btn == null or not is_instance_valid(btn):
		return
	btn.flat = false
	if state == "active":
		btn.add_theme_stylebox_override("normal", styles["row_active_normal"])
		btn.add_theme_stylebox_override("hover", styles["row_active_hover"])
		btn.add_theme_stylebox_override("pressed", styles["row_active_pressed"])
	elif state == "ancestor":
		btn.add_theme_stylebox_override("normal", styles["row_ancestor_normal"])
		btn.add_theme_stylebox_override("hover", styles["row_ancestor_hover"])
		btn.add_theme_stylebox_override("pressed", styles["row_pressed"])
	elif is_l0_pdf:
		btn.add_theme_stylebox_override("normal", styles["row_l0_normal"])
		btn.add_theme_stylebox_override("hover", styles["row_l0_hover"])
		btn.add_theme_stylebox_override("pressed", styles["row_pressed"])
	else:
		btn.add_theme_stylebox_override("normal", styles["row_normal"])
		btn.add_theme_stylebox_override("hover", styles["row_hover"])
		btn.add_theme_stylebox_override("pressed", styles["row_pressed"])


func _apply_outline_tiny_btn_style(btn: Button, styles: Dictionary) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	btn.flat = false
	btn.add_theme_stylebox_override("normal", styles["tiny_normal"])
	btn.add_theme_stylebox_override("hover", styles["tiny_hover"])
	btn.add_theme_stylebox_override("pressed", styles["tiny_pressed"])
	btn.add_theme_stylebox_override("disabled", styles["tiny_disabled"])


func _update_co_drag_indicator(gpos: Vector2) -> void:
	if _co_drag_indicator == null or _pdf_outline_rows.is_empty():
		_co_drop_idx = -1
		if _co_drag_indicator != null:
			_co_drag_indicator.visible = false
		return
	var best_idx := 0
	var best_dist := INF
	var ind_rect := Rect2()
	for rd_var in _pdf_outline_rows:
		var rd: Dictionary = rd_var
		var row_c: Control = rd.get("row", null)
		if row_c == null or not is_instance_valid(row_c) or not row_c.visible:
			continue
		var r := row_c.get_global_rect()
		var idx: int = int(rd.get("custom_idx", rd.get("idx", 0)))
		var d_top := absf(gpos.y - r.position.y)
		if d_top < best_dist:
			best_dist = d_top
			best_idx = idx
			ind_rect = Rect2(r.position.x, r.position.y - 1.0, r.size.x, 3.0)
		var d_bot := absf(gpos.y - r.end.y)
		if d_bot < best_dist:
			best_dist = d_bot
			best_idx = idx + 1
			ind_rect = Rect2(r.position.x, r.end.y - 1.0, r.size.x, 3.0)
	_co_drop_idx = best_idx
	var pal := _get_active_theme_def()
	_co_drag_indicator.color = pal.get("accent", Color(0.42, 0.68, 1.0))
	var ca_off := canvas_area.global_position if canvas_area != null else Vector2.ZERO
	_co_drag_indicator.position = ind_rect.position - ca_off
	_co_drag_indicator.size = ind_rect.size
	_co_drag_indicator.visible = true


func _refresh_pdf_outline_visibility() -> int:
	var col_map: Dictionary = _pdf_outline_collapsed_by_key.get(_pdf_outline_cur_key, {})
	var q := _outline_search_query
	var color_f := _custom_outline_filter_color if _outline_showing_custom else ""
	var filtering := (not q.is_empty()) or (not color_f.is_empty())
	var vis_cnt := 0

	if filtering:
		var n := _pdf_outline_rows.size()
		var show_arr: Array[bool] = []
		show_arr.resize(n)
		show_arr.fill(false)
		for i in range(n):
			var rd: Dictionary = _pdf_outline_rows[i]
			var title_s := str(rd.get("title", "")).to_lower()
			var r_col := str(rd.get("color", ""))
			var q_ok := q.is_empty() or title_s.contains(q)
			var c_ok := color_f.is_empty() or (r_col == color_f)
			if q_ok and c_ok:
				show_arr[i] = true
				# Reveal ancestors so hierarchy context stays clear
				var cur_d := int(rd["depth"])
				for j in range(i - 1, -1, -1):
					var dj := int((_pdf_outline_rows[j] as Dictionary)["depth"])
					if dj < cur_d:
						show_arr[j] = true
						cur_d = dj
		for i in range(n):
			var rd: Dictionary = _pdf_outline_rows[i]
			var row_ctrl: Control = rd["row"]
			row_ctrl.visible = show_arr[i]
			if show_arr[i]:
				vis_cnt += 1
		if _pdf_outline_count_lbl != null:
			_pdf_outline_count_lbl.text = "%d / %d shown" % [vis_cnt, n]
		return vis_cnt

	var hide_above_depth := -1
	for row_var in _pdf_outline_rows:
		var rd: Dictionary = row_var
		var idx: int = int(rd["idx"])
		var d: int = int(rd["depth"])
		var has_ch: bool = bool(rd["has_children"])
		var row_ctrl: Control = rd["row"]
		var tbtn: Button = rd["toggle_btn"]
		if hide_above_depth != -1 and d <= hide_above_depth:
			hide_above_depth = -1
		var is_vis := (hide_above_depth == -1)
		row_ctrl.visible = is_vis
		if is_vis:
			vis_cnt += 1
		if has_ch:
			var is_col := bool(col_map.get(idx, false))
			if tbtn != null:
				UiIcons.apply_button_icon(tbtn, "chevron_right" if is_col else "chevron_down", 12.0)
			if is_vis and is_col and hide_above_depth == -1:
				hide_above_depth = d
	if _pdf_outline_count_lbl != null and not _pdf_outline_rows.is_empty():
		var unit := "bookmarks" if _outline_showing_custom else "items"
		_pdf_outline_count_lbl.text = "%d %s" % [_pdf_outline_rows.size(), unit]
	_update_pdf_outline_current(false)
	return vis_cnt


func _set_all_pdf_outline_collapsed(collapsed: bool) -> void:
	if _pdf_outline_cur_key.is_empty():
		return
	var col_map: Dictionary = _pdf_outline_collapsed_by_key.get(_pdf_outline_cur_key, {})
	for row_var in _pdf_outline_rows:
		var rd: Dictionary = row_var
		if bool(rd["has_children"]):
			col_map[int(rd["idx"])] = collapsed
	_pdf_outline_collapsed_by_key[_pdf_outline_cur_key] = col_map
	_refresh_pdf_outline_visibility()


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


func _on_outline_hdr_gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_open_outline_settings_popup()
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_outline_hdr_hold_active = true
				_outline_hdr_hold_pos = get_global_mouse_position()
				if _outline_hdr_hold_timer != null:
					_outline_hdr_hold_timer.start()
				accept_event()
			else:
				if _outline_hdr_hold_timer != null:
					_outline_hdr_hold_timer.stop()
				_outline_hdr_hold_active = false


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


func _apply_outline_font_size(sz: int) -> void:
	var cl := clampi(sz, 8, 20)
	workspace_settings["outline_font_size"] = cl
	if slider_outline_font_size != null:
		slider_outline_font_size.set_value_no_signal(float(cl))
	if lbl_outline_font_size_val != null:
		lbl_outline_font_size_val.text = "%dpx" % cl
	if slider_ol_quick_font != null:
		slider_ol_quick_font.set_value_no_signal(float(cl))
	if lbl_ol_quick_font_val != null:
		lbl_ol_quick_font_val.text = "%dpx" % cl
	var row_h := maxf(20.0, float(cl) + 11.0)
	var thumb_h := _get_outline_thumb_row_height(cl)
	var page_fs := maxi(8, cl - 1)
	for rd_var in _pdf_outline_rows:
		var rd: Dictionary = rd_var
		var d: int = int(rd.get("depth", 0))
		var eff_fs := cl if _outline_showing_custom else (mini(22, cl + 2) if d == 0 else (cl if d == 1 else maxi(8, cl - 1)))
		var eff_row_h := row_h if _outline_showing_custom else (row_h + 3.0 if d == 0 else (row_h if d == 1 else maxf(18.0, row_h - 2.0)))
		var tbtn: Button = rd.get("toggle_btn", null)
		if tbtn != null:
			tbtn.custom_minimum_size.y = eff_row_h
		var row_c: Control = rd.get("row", null)
		var title_b: Button = rd.get("title_btn", null)
		if row_c != null:
			for ch in row_c.get_children():
				if ch is Button and ch != tbtn:
					var cb := ch as Button
					cb.add_theme_font_size_override("font_size", eff_fs)
					if cb == title_b and bool(cb.get_meta("is_hw_thumb", false)):
						cb.custom_minimum_size.y = thumb_h
					else:
						cb.custom_minimum_size.y = eff_row_h
				elif ch is Label:
					(ch as Label).add_theme_font_size_override("font_size", page_fs)


func _update_pdf_outline_pin_style() -> void:
	if _pdf_outline_btn_pin == null:
		return
	var pal := _get_active_theme_def()
	var ol_styles := _get_outline_btn_styles(pal)
	var acc: Color = pal.get("accent", Color(0.42, 0.68, 1.0))
	var btn_rad := int(pal.get("btn_radius", 6))
	var bw := int(pal.get("border_w", 1))
	if _pdf_outline_btn_expand_all != null:
		_apply_outline_tiny_btn_style(_pdf_outline_btn_expand_all, ol_styles)
	if _pdf_outline_btn_collapse_all != null:
		_apply_outline_tiny_btn_style(_pdf_outline_btn_collapse_all, ol_styles)
	if _pdf_outline_pinned:
		_pdf_outline_btn_pin.flat = false
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		sb.bg_color = Color(acc.r, acc.g, acc.b, 0.22)
		sb.border_color = acc
		sb.set_border_width_all(maxi(1, bw))
		sb.set_corner_radius_all(btn_rad)
		_pdf_outline_btn_pin.add_theme_stylebox_override("normal", sb)
		_pdf_outline_btn_pin.add_theme_stylebox_override("hover", sb)
		_pdf_outline_btn_pin.add_theme_stylebox_override("pressed", sb)
		_pdf_outline_btn_pin.modulate = Color(1.15, 1.15, 1.15, 1.0)
		_pdf_outline_btn_pin.tooltip_text = "Unpin outline (pinned open)"
	else:
		_apply_outline_tiny_btn_style(_pdf_outline_btn_pin, ol_styles)
		_pdf_outline_btn_pin.modulate = Color(1.0, 1.0, 1.0, 0.72)
		_pdf_outline_btn_pin.tooltip_text = "Pin outline open"


func _update_outline_tab_styles() -> void:
	if _outline_tab_pdf_btn == null or _outline_tab_custom_btn == null:
		return
	var pal := _get_active_theme_def()
	var acc: Color = pal.get("accent", Color(0.42, 0.68, 1.0))
	var rad := int(pal.get("btn_radius", 6))
	for pair in [[_outline_tab_pdf_btn, not _outline_showing_custom], [_outline_tab_custom_btn, _outline_showing_custom]]:
		var b: Button = pair[0]
		var active: bool = bool(pair[1])
		if active:
			var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			sb.bg_color = Color(acc.r, acc.g, acc.b, 0.26)
			sb.border_color = acc
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(rad)
			b.add_theme_stylebox_override("normal", sb)
			b.add_theme_stylebox_override("hover", sb)
			b.add_theme_stylebox_override("pressed", sb)
			b.modulate = Color(1.1, 1.1, 1.1, 1.0)
		else:
			b.remove_theme_stylebox_override("normal")
			b.remove_theme_stylebox_override("hover")
			b.remove_theme_stylebox_override("pressed")
			b.modulate = Color(1.0, 1.0, 1.0, 0.68)
	if _custom_outline_edit_btn != null:
		if _custom_outline_editing:
			var esb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			esb.bg_color = Color(acc.r, acc.g, acc.b, 0.26)
			esb.border_color = acc
			esb.set_border_width_all(1)
			esb.set_corner_radius_all(rad)
			_custom_outline_edit_btn.add_theme_stylebox_override("normal", esb)
			_custom_outline_edit_btn.add_theme_stylebox_override("hover", esb)
			_custom_outline_edit_btn.add_theme_stylebox_override("pressed", esb)
		else:
			_custom_outline_edit_btn.remove_theme_stylebox_override("normal")
			_custom_outline_edit_btn.remove_theme_stylebox_override("hover")
			_custom_outline_edit_btn.remove_theme_stylebox_override("pressed")


func _on_add_custom_outline_pressed() -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var title := _custom_outline_title_edit.text.strip_edges() if _custom_outline_title_edit != null else ""
	if title.is_empty() and c.has_outline_addable_selection():
		c.add_selection_to_custom_outline(_custom_outline_add_depth, _custom_outline_add_color)
	else:
		c.add_custom_outline_entry(title, _custom_outline_add_depth, -1, _custom_outline_add_color)
	if _custom_outline_title_edit != null:
		_custom_outline_title_edit.text = ""
	_outline_active_tab = "custom"
	_populate_pdf_outline_for_canvas(c)


func _on_add_selection_to_outline_pressed() -> void:
	var c := get_active_canvas()
	if c == null or not c.has_outline_addable_selection():
		return
	var added_idx := c.add_selection_to_custom_outline(0)
	if added_idx < 0:
		return
	_outline_active_tab = "custom"
	if pdf_outline_popup != null and pdf_outline_popup.visible:
		_populate_pdf_outline_for_canvas(c)
	if btn_pdf_outline != null:
		btn_pdf_outline.modulate = Color(1.35, 1.35, 1.35, 1.0)
		get_tree().create_timer(0.28).timeout.connect(func():
			if is_instance_valid(btn_pdf_outline):
				btn_pdf_outline.modulate = Color(1.0, 1.0, 1.0, 1.0)
		)


func _get_outline_thumb_texture(b64: String) -> ImageTexture:
	if b64.is_empty():
		return null
	if _outline_thumb_tex_cache.has(b64):
		return _outline_thumb_tex_cache[b64]
	var raw := Marshalls.base64_to_raw(b64)
	if raw.is_empty():
		return null
	var img := Image.new()
	if img.load_png_from_buffer(raw) != OK or img.is_empty():
		return null
	var tex := ImageTexture.create_from_image(img)
	if _outline_thumb_tex_cache.size() > 128:
		_outline_thumb_tex_cache.clear()
	_outline_thumb_tex_cache[b64] = tex
	return tex


func _sync_pdf_nav_ui() -> void:
	if pdf_page_box == null or btn_pdf_outline == null:
		return
	var c := get_active_canvas()
	if c == null:
		pdf_page_box.visible = false
		btn_pdf_outline.visible = false
		if btn_add_sel_to_outline != null:
			btn_add_sel_to_outline.visible = false
		if _top_right_sep != null:
			_top_right_sep.visible = false
		return
	var st := c.get_pdf_page_stats()
	var cnt: int = int(st.get("count", 0))
	var cur: int = int(st.get("current", 0))
	var has_pdf := cnt > 0
	var has_outline := true
	var show_top_add := bool(workspace_settings.get("show_top_add_outline_btn", true))
	var can_add_sel := show_top_add and c.has_outline_addable_selection()
	var slot_want := has_outline and show_top_add
	var vis_changed := (pdf_page_box.visible != has_pdf) or (btn_pdf_outline.visible != has_outline) or (_add_sel_outline_slot != null and _add_sel_outline_slot.visible != slot_want)
	pdf_page_box.visible = has_pdf
	btn_pdf_outline.visible = has_outline
	if _add_sel_outline_slot != null:
		_add_sel_outline_slot.visible = slot_want
	if btn_add_sel_to_outline != null:
		btn_add_sel_to_outline.visible = slot_want
		btn_add_sel_to_outline.disabled = not can_add_sel
		btn_add_sel_to_outline.modulate = Color(1.0, 1.0, 1.0, 1.0) if can_add_sel else Color(1.0, 1.0, 1.0, 0.35)
		if can_add_sel:
			var sk := c.get_outline_selection_kind()
			if sk == "text":
				btn_add_sel_to_outline.tooltip_text = "Add selected text to Outline"
			elif sk == "handwriting":
				btn_add_sel_to_outline.tooltip_text = "Add handwritten title to Outline"
			else:
				btn_add_sel_to_outline.tooltip_text = "Add selection to Outline"
		else:
			btn_add_sel_to_outline.tooltip_text = "Select text or handwriting to add to Outline"
	if _top_right_sep != null:
		_top_right_sep.visible = (has_pdf or has_outline)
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
	if pdf_outline_popup != null and pdf_outline_popup.visible and _pdf_outline_pinned:
		if _pdf_outline_owner_canvas != c:
			_populate_pdf_outline_for_canvas(c)
	if pdf_outline_popup != null and pdf_outline_popup.visible:
		if _outline_showing_custom and _pdf_outline_owner_canvas == c and _pdf_outline_rows.size() != c.get_custom_outline().size():
			_populate_pdf_outline_for_canvas(c)
		_update_pdf_outline_current()
	if vis_changed and top_right_menu != null:
		top_right_menu.reset_size()
		call_deferred("_layout_floating_hud")


func _populate_pdf_outline_for_canvas(c: InkCanvas, force_rebuild: bool = true) -> int:
	var raw_pdf_items := c.get_pdf_outline()
	var has_pdf_ol := not raw_pdf_items.is_empty()
	var use_custom := (not has_pdf_ol) or (_outline_active_tab == "custom")
	var ol_fs_sig := int(workspace_settings.get("outline_font_size", 11))
	var cur_theme_id := str(workspace_settings.get("ui_theme", "midnight"))
	var cur_dark := 1 if bool(workspace_settings.get("ui_dark_mode", true)) else 0
	var build_sig := "%d|%d|%d|%s|%d|%d|%s|%d|%d" % [
		c.get_instance_id(),
		1 if use_custom else 0,
		raw_pdf_items.size(),
		_custom_outline_filter_color if use_custom else "",
		1 if (use_custom and _custom_outline_editing) else 0,
		ol_fs_sig,
		cur_theme_id,
		cur_dark,
		_ui_icon_epoch
	]
	if use_custom:
		var co_sig_arr := c.get_custom_outline()
		build_sig += "|c" + str(co_sig_arr.size())
		for co_s in co_sig_arr:
			build_sig += ";" + str(co_s.get("title", "")) + ":" + str(co_s.get("color", "")) + ":" + str(co_s.get("depth", 0))
	if not force_rebuild and _pdf_outline_owner_canvas == c and _pdf_outline_built_sig == build_sig and not _pdf_outline_rows.is_empty():
		_outline_showing_custom = use_custom
		_update_pdf_outline_current(true)
		return _pdf_outline_cached_vis_rows
	_pdf_outline_built_sig = build_sig
	_pdf_outline_owner_canvas = c
	_pdf_outline_rows.clear()
	for ch in _pdf_outline_vbox.get_children():
		_pdf_outline_vbox.remove_child(ch)
		ch.queue_free()
	var pal := _get_active_theme_def()
	var ol_styles := _get_outline_btn_styles(pal)
	var txt_col: Color = pal.get("text", Color(0.94, 0.96, 0.98, 1.0))
	var sub_col: Color = pal.get("subtext", Color(0.5, 0.55, 0.65))
	var acc_col: Color = pal.get("accent", Color(0.42, 0.68, 1.0))
	_outline_showing_custom = use_custom
	if _outline_tab_bar != null:
		_outline_tab_bar.visible = has_pdf_ol
	if _custom_outline_bar != null:
		_custom_outline_bar.visible = use_custom
	if _custom_outline_edit_bar != null:
		_custom_outline_edit_bar.visible = use_custom and _custom_outline_editing
		var clr_b := _custom_outline_edit_bar.get_node_or_null("BtnClearOutline") as Button
		if clr_b != null and Time.get_ticks_msec() > _custom_outline_clear_confirm_until_msec:
			clr_b.text = "Clear All"
	_update_outline_tab_styles()

	if use_custom:
		_pdf_outline_cur_key = "custom:" + str(c.get_instance_id())
		var co_items := c.get_custom_outline()
		var used_colors: Array[String] = []
		for co_it in co_items:
			var chx := str(co_it.get("color", ""))
			if not chx.is_empty() and not used_colors.has(chx):
				used_colors.append(chx)
		if not _custom_outline_filter_color.is_empty() and not used_colors.has(_custom_outline_filter_color):
			_custom_outline_filter_color = ""
		if _custom_outline_tag_bar != null:
			for ch in _custom_outline_tag_bar.get_children():
				_custom_outline_tag_bar.remove_child(ch)
				ch.queue_free()
			_custom_outline_tag_bar.visible = not used_colors.is_empty()
			if not used_colors.is_empty():
				var b_all := Button.new()
				b_all.text = "All"
				b_all.focus_mode = Control.FOCUS_NONE
				b_all.add_theme_font_size_override("font_size", 9)
				_apply_outline_tiny_btn_style(b_all, ol_styles)
				b_all.modulate = Color(1.2, 1.2, 1.2) if _custom_outline_filter_color.is_empty() else Color(1, 1, 1, 0.55)
				b_all.pressed.connect(func():
					_custom_outline_filter_color = ""
					_populate_pdf_outline_for_canvas(c)
				)
				_custom_outline_tag_bar.add_child(b_all)
				for uc in used_colors:
					var cb_t := Button.new()
					cb_t.text = "●"
					cb_t.focus_mode = Control.FOCUS_NONE
					cb_t.add_theme_font_size_override("font_size", 11)
					_apply_outline_tiny_btn_style(cb_t, ol_styles)
					var col_t := Color.html(uc)
					cb_t.modulate = col_t if _custom_outline_filter_color == uc else Color(col_t.r, col_t.g, col_t.b, 0.52)
					var cap_uc := uc
					cb_t.pressed.connect(func():
						_custom_outline_filter_color = "" if _custom_outline_filter_color == cap_uc else cap_uc
						_populate_pdf_outline_for_canvas(c)
					)
					_custom_outline_tag_bar.add_child(cb_t)
		var has_any_parent_c := false
		var co_has_ch: Array[bool] = []
		co_has_ch.resize(co_items.size())
		for i in range(co_items.size()):
			var has_ch_c := (i + 1 < co_items.size() and int(co_items[i + 1].get("depth", 0)) > int(co_items[i].get("depth", 0)))
			co_has_ch[i] = has_ch_c
			if has_ch_c:
				has_any_parent_c = true
		if not _pdf_outline_collapsed_by_key.has(_pdf_outline_cur_key):
			_pdf_outline_collapsed_by_key[_pdf_outline_cur_key] = {}
		if co_items.is_empty():
			var empty_c := Label.new()
			empty_c.text = "No bookmarks yet — enter a title and press + to mark this spot."
			empty_c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			empty_c.add_theme_font_size_override("font_size", 11)
			empty_c.add_theme_color_override("font_color", sub_col)
			_pdf_outline_vbox.add_child(empty_c)
		else:
			var ol_fs := clampi(int(workspace_settings.get("outline_font_size", 11)), 8, 20)
			var ol_row_h := maxf(22.0, float(ol_fs) + 12.0)
			var ol_thumb_h := _get_outline_thumb_row_height(ol_fs)
			var ol_page_fs := maxi(8, ol_fs - 1)
			var note_has_pdfs := int(c.get_pdf_page_stats().get("count", 0)) > 0
			for i in range(co_items.size()):
				var it: Dictionary = co_items[i]
				var title := str(it.get("title", "Section"))
				var depth := clampi(int(it.get("depth", 0)), 0, 4)
				var tag_col_hex := str(it.get("color", ""))
				var has_ch := co_has_ch[i]
				var row_idx := i

				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 2)
				row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.mouse_filter = Control.MOUSE_FILTER_PASS

				if _custom_outline_editing:
					var grip_b := Button.new()
					UiIcons.apply_button_icon(grip_b, "grip", 11.0)
					grip_b.focus_mode = Control.FOCUS_NONE
					grip_b.custom_minimum_size = Vector2(18, ol_row_h)
					grip_b.mouse_default_cursor_shape = Control.CURSOR_DRAG
					grip_b.tooltip_text = "Drag to reorder"
					_apply_outline_tiny_btn_style(grip_b, ol_styles)
					grip_b.gui_input.connect(func(ev: InputEvent):
						if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION:
							_co_drag_idx = row_idx
							_co_drop_idx = row_idx
							_co_drag_touch_idx = -1
							grip_b.accept_event()
						elif ev is InputEventScreenTouch and ev.pressed and not ev.is_canceled():
							_co_drag_idx = row_idx
							_co_drop_idx = row_idx
							_co_drag_touch_idx = (ev as InputEventScreenTouch).index
							grip_b.accept_event()
					)
					row.add_child(grip_b)

				if depth > 0:
					var sp := Control.new()
					sp.custom_minimum_size = Vector2(float(depth) * 14.0, 0)
					sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
					row.add_child(sp)

				var tbtn: Button = null
				if has_ch:
					tbtn = Button.new()
					tbtn.focus_mode = Control.FOCUS_NONE
					tbtn.mouse_filter = Control.MOUSE_FILTER_PASS
					tbtn.custom_minimum_size = Vector2(20, ol_row_h)
					tbtn.tooltip_text = "Expand / Collapse"
					_apply_outline_tiny_btn_style(tbtn, ol_styles)
					tbtn.pressed.connect(func():
						if _outline_drag_scrolled or Time.get_ticks_msec() <= _outline_suppress_click_until_msec:
							return
						var cm: Dictionary = _pdf_outline_collapsed_by_key.get(_pdf_outline_cur_key, {})
						cm[row_idx] = not bool(cm.get(row_idx, false))
						_pdf_outline_collapsed_by_key[_pdf_outline_cur_key] = cm
						_refresh_pdf_outline_visibility()
					)
					row.add_child(tbtn)
				else:
					var lsp := Control.new()
					lsp.custom_minimum_size = Vector2(20, 0)
					lsp.mouse_filter = Control.MOUSE_FILTER_IGNORE
					row.add_child(lsp)

				if not tag_col_hex.is_empty():
					var dot_r := ColorRect.new()
					dot_r.color = Color.html(tag_col_hex)
					dot_r.custom_minimum_size = Vector2(4, maxf(14.0, ol_row_h - 6.0))
					dot_r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					dot_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
					row.add_child(dot_r)

				var title_btn: Button = null
				var thumb_b64 := str(it.get("thumb_b64", ""))
				var show_thumb := (not thumb_b64.is_empty()) and bool(it.get("show_thumb", true))
				if _custom_outline_renaming_idx == i:
					var re := LineEdit.new()
					re.text = title
					re.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					re.custom_minimum_size = Vector2(0, ol_row_h)
					re.add_theme_font_size_override("font_size", ol_fs)
					re.text_submitted.connect(func(nt: String):
						_custom_outline_renaming_idx = -1
						c.rename_custom_outline_entry(row_idx, nt)
						_populate_pdf_outline_for_canvas(c)
					)
					re.focus_exited.connect(func():
						if _custom_outline_renaming_idx == row_idx:
							_custom_outline_renaming_idx = -1
							_populate_pdf_outline_for_canvas(c)
					)
					row.add_child(re)
					re.call_deferred("grab_focus")
					re.call_deferred("select_all")
				else:
					var thumb_tex: ImageTexture = _get_outline_thumb_texture(thumb_b64) if show_thumb else null
					title_btn = Button.new()
					title_btn.focus_mode = Control.FOCUS_NONE
					title_btn.mouse_filter = Control.MOUSE_FILTER_PASS
					title_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					title_btn.custom_minimum_size = Vector2(0, ol_thumb_h if thumb_tex != null else ol_row_h)
					title_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
					title_btn.clip_text = true
					title_btn.add_theme_font_size_override("font_size", ol_fs)
					_apply_outline_row_btn_style(title_btn, ol_styles, false, "normal")
					if thumb_tex != null:
						title_btn.set_meta("is_hw_thumb", true)
						title_btn.text = ""
						title_btn.tooltip_text = title + " (handwritten — hold to reorder, double-click to rename, right-click to edit)"
						var tr := TextureRect.new()
						tr.texture = thumb_tex
						tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
						tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
						tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
						tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
						tr.offset_left = 4.0
						tr.offset_right = -4.0
						tr.offset_top = 2.0
						tr.offset_bottom = -2.0
						tr.modulate = pal.get("text", Color.WHITE)
						title_btn.add_child(tr)
					else:
						title_btn.text = title
						title_btn.tooltip_text = title + " (hold to reorder, double-click to rename, right-click to edit)"
					title_btn.gui_input.connect(func(ev: InputEvent):
						if ev is InputEventMouseButton:
							var mb := ev as InputEventMouseButton
							if mb.pressed:
								if mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click:
									if _co_hold_timer != null:
										_co_hold_timer.stop()
									_co_hold_candidate_idx = -1
									_custom_outline_renaming_idx = row_idx
									_populate_pdf_outline_for_canvas(c)
								elif mb.button_index == MOUSE_BUTTON_RIGHT:
									_custom_outline_editing = true
									_populate_pdf_outline_for_canvas(c)
								elif mb.button_index == MOUSE_BUTTON_LEFT and mb.device != InputEvent.DEVICE_ID_EMULATION and not _custom_outline_editing and _outline_search_query.is_empty() and _custom_outline_filter_color.is_empty():
									_co_hold_candidate_idx = row_idx
									_co_hold_touch_idx = -1
									_co_hold_start_pos = mb.global_position if mb.global_position != Vector2.ZERO else get_global_mouse_position()
									if _co_hold_timer != null:
										_co_hold_timer.start()
						elif ev is InputEventScreenTouch:
							var st := ev as InputEventScreenTouch
							if st.pressed and not st.is_canceled() and not _custom_outline_editing and _outline_search_query.is_empty() and _custom_outline_filter_color.is_empty():
								_co_hold_candidate_idx = row_idx
								_co_hold_touch_idx = st.index
								_co_hold_start_pos = st.position
								if _co_hold_timer != null:
									_co_hold_timer.start()
					)
					title_btn.pressed.connect(func():
						if _outline_drag_scrolled or Time.get_ticks_msec() <= _outline_suppress_click_until_msec:
							return
						var ac := get_active_canvas()
						if ac == null and is_instance_valid(_pdf_outline_owner_canvas):
							ac = _pdf_outline_owner_canvas
						if ac != null:
							ac.jump_to_custom_outline_entry(row_idx)
						_hide_all_popups()
					)
					row.add_child(title_btn)

				if note_has_pdfs and not _custom_outline_editing:
					var co_pg := c.get_pdf_page_at_world_y(float(it.get("top_y", it.get("cy", 0.0))))
					if co_pg > 0:
						var p_lbl_c := Label.new()
						p_lbl_c.text = "p.%d" % co_pg
						p_lbl_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
						p_lbl_c.add_theme_font_size_override("font_size", ol_page_fs)
						p_lbl_c.add_theme_color_override("font_color", sub_col)
						p_lbl_c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
						row.add_child(p_lbl_c)

				if _custom_outline_editing:
					var mk_tiny := func(txt_or_icon: String, is_icon: bool, tip: String, cb: Callable) -> Button:
						var tb := Button.new()
						tb.focus_mode = Control.FOCUS_NONE
						tb.custom_minimum_size = Vector2(20, ol_row_h)
						tb.tooltip_text = tip
						_apply_outline_tiny_btn_style(tb, ol_styles)
						if is_icon:
							UiIcons.apply_button_icon(tb, txt_or_icon, 12.0)
						else:
							tb.text = txt_or_icon
							tb.add_theme_font_size_override("font_size", 11)
						tb.pressed.connect(cb)
						return tb
					var b_col: Button = mk_tiny.call("●", false, "Cycle color tag", func():
						var ci2 := InkCanvas.CUSTOM_OUTLINE_COLORS.find(tag_col_hex)
						ci2 = (ci2 + 1) % InkCanvas.CUSTOM_OUTLINE_COLORS.size()
						c.set_custom_outline_color(row_idx, InkCanvas.CUSTOM_OUTLINE_COLORS[ci2])
						_populate_pdf_outline_for_canvas(c)
					)
					b_col.modulate = Color.html(tag_col_hex) if not tag_col_hex.is_empty() else Color(1, 1, 1, 0.35)
					row.add_child(b_col)
					var b_sub: Button = mk_tiny.call("plus", true, "Add sub-item below", func():
						var new_i := c.add_custom_outline_entry("Sub-section", clampi(depth + 1, 0, 4), row_idx + 1, tag_col_hex)
						_custom_outline_renaming_idx = new_i
						_populate_pdf_outline_for_canvas(c)
					)
					row.add_child(b_sub)
					if not thumb_b64.is_empty():
						row.add_child(mk_tiny.call("T" if show_thumb else "HW", false, "Toggle handwritten snippet / text title", func():
							c.toggle_custom_outline_thumb(row_idx)
							_populate_pdf_outline_for_canvas(c)
						))
					var b_up: Button = mk_tiny.call("↑", false, "Move up", func():
						c.move_custom_outline_entry(row_idx, -1)
						_populate_pdf_outline_for_canvas(c)
					)
					b_up.disabled = (i == 0)
					row.add_child(b_up)
					var b_dn: Button = mk_tiny.call("↓", false, "Move down", func():
						c.move_custom_outline_entry(row_idx, 1)
						_populate_pdf_outline_for_canvas(c)
					)
					b_dn.disabled = (i == co_items.size() - 1)
					row.add_child(b_dn)
					var b_out: Button = mk_tiny.call("<", false, "Outdent", func():
						c.indent_custom_outline_entry(row_idx, -1)
						_populate_pdf_outline_for_canvas(c)
					)
					b_out.disabled = (depth <= 0)
					row.add_child(b_out)
					var b_in: Button = mk_tiny.call(">", false, "Indent", func():
						c.indent_custom_outline_entry(row_idx, 1)
						_populate_pdf_outline_for_canvas(c)
					)
					b_in.disabled = (depth >= 4)
					row.add_child(b_in)
					row.add_child(mk_tiny.call("pen", true, "Rename", func():
						_custom_outline_renaming_idx = row_idx
						_populate_pdf_outline_for_canvas(c)
					))
					row.add_child(mk_tiny.call("pin", true, "Update position (or recapture selection)", func():
						c.update_custom_outline_entry_pos(row_idx)
						_populate_pdf_outline_for_canvas(c)
					))
					row.add_child(mk_tiny.call("copy", true, "Duplicate bookmark", func():
						c.duplicate_custom_outline_entry(row_idx)
						_populate_pdf_outline_for_canvas(c)
					))
					var b_del: Button = mk_tiny.call("trash", true, "Delete bookmark", func():
						c.remove_custom_outline_entry(row_idx)
						_populate_pdf_outline_for_canvas(c)
					)
					b_del.modulate = Color(1.0, 0.55, 0.55)
					row.add_child(b_del)

				_pdf_outline_vbox.add_child(row)
				_pdf_outline_rows.append({
					"idx": i,
					"page": -1,
					"custom_idx": i,
					"title": title,
					"color": tag_col_hex,
					"title_btn": title_btn,
					"depth": depth,
					"has_children": has_ch,
					"row": row,
					"toggle_btn": tbtn
				})
		if _pdf_outline_btn_expand_all != null:
			_pdf_outline_btn_expand_all.visible = has_any_parent_c
		if _pdf_outline_btn_collapse_all != null:
			_pdf_outline_btn_collapse_all.visible = has_any_parent_c
		if _pdf_outline_count_lbl != null:
			_pdf_outline_count_lbl.text = ("%d bookmarks" % co_items.size()) if not co_items.is_empty() else ""
			_pdf_outline_count_lbl.add_theme_color_override("font_color", sub_col)
		_pdf_outline_hl_idx = -1
		_pdf_outline_ancestor_hl_idx = -1
		_update_pdf_outline_current(true)
		return _refresh_pdf_outline_visibility()

	if _custom_outline_tag_bar != null:
		_custom_outline_tag_bar.visible = false
	var pdf_key := str(c.get_pdf_page_stats().get("pdf_path", ""))
	if pdf_key.is_empty():
		pdf_key = str(c.get_instance_id())
	_pdf_outline_cur_key = "pdf:" + pdf_key
	var raw_items := raw_pdf_items
	var clean_items: Array[Dictionary] = []
	for it_var in raw_items:
		var it: Dictionary = it_var
		var t_str := str(it.get("title", "")).strip_edges()
		if t_str.is_empty():
			continue
		clean_items.append({
			"title": t_str,
			"page": int(it.get("page", -1)),
			"depth": clampi(int(it.get("depth", 0)), 0, 6)
		})
	var has_any_parent := false
	for i in range(clean_items.size()):
		var has_ch := (i + 1 < clean_items.size() and int(clean_items[i + 1]["depth"]) > int(clean_items[i]["depth"]))
		clean_items[i]["has_children"] = has_ch
		if has_ch:
			has_any_parent = true
	if not _pdf_outline_collapsed_by_key.has(pdf_key):
		var init_col := {}
		if clean_items.size() > 30:
			for i in range(clean_items.size()):
				if bool(clean_items[i]["has_children"]):
					init_col[i] = true
		_pdf_outline_collapsed_by_key[pdf_key] = init_col
	if clean_items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No outline in this PDF"
		empty_lbl.add_theme_font_size_override("font_size", 11)
		empty_lbl.add_theme_color_override("font_color", sub_col)
		_pdf_outline_vbox.add_child(empty_lbl)
	else:
		var ol_fs := clampi(int(workspace_settings.get("outline_font_size", 11)), 8, 20)
		var ol_row_h := maxf(20.0, float(ol_fs) + 11.0)
		var ol_page_fs := maxi(8, ol_fs - 1)
		for i in range(clean_items.size()):
			var it := clean_items[i]
			var title := str(it["title"])
			var p_idx := int(it["page"])
			var depth := int(it["depth"])
			var has_ch := bool(it["has_children"])
			var is_l0 := (depth == 0)
			var eff_fs := mini(22, ol_fs + 2) if is_l0 else (ol_fs if depth == 1 else maxi(8, ol_fs - 1))
			var eff_row_h := (ol_row_h + 3.0) if is_l0 else (ol_row_h if depth == 1 else maxf(18.0, ol_row_h - 2.0))
			var eff_txt_col := txt_col if is_l0 else (Color(txt_col.r, txt_col.g, txt_col.b, 0.90) if depth == 1 else txt_col.lerp(sub_col, 0.45 if depth == 2 else 0.65))

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 2)
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.mouse_filter = Control.MOUSE_FILTER_PASS

			if depth > 0:
				var sp := Control.new()
				sp.custom_minimum_size = Vector2(float(depth) * 14.0, 0)
				sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var guide_col := Color(acc_col.r, acc_col.g, acc_col.b, 0.22) if depth == 1 else Color(sub_col.r, sub_col.g, sub_col.b, 0.24)
				for g in range(depth):
					var gline := ColorRect.new()
					gline.color = guide_col
					gline.mouse_filter = Control.MOUSE_FILTER_IGNORE
					gline.set_anchors_preset(Control.PRESET_LEFT_WIDE)
					gline.offset_left = float(g) * 14.0 + 7.0
					gline.offset_right = float(g) * 14.0 + 8.0
					sp.add_child(gline)
				row.add_child(sp)

			var tbtn: Button = null
			if has_ch:
				tbtn = Button.new()
				tbtn.focus_mode = Control.FOCUS_NONE
				tbtn.mouse_filter = Control.MOUSE_FILTER_PASS
				tbtn.custom_minimum_size = Vector2(20, eff_row_h)
				tbtn.tooltip_text = "Expand / Collapse"
				_apply_outline_tiny_btn_style(tbtn, ol_styles)
				var row_idx := i
				tbtn.pressed.connect(func():
					if _outline_drag_scrolled or Time.get_ticks_msec() <= _outline_suppress_click_until_msec:
						return
					var cm: Dictionary = _pdf_outline_collapsed_by_key.get(_pdf_outline_cur_key, {})
					cm[row_idx] = not bool(cm.get(row_idx, false))
					_pdf_outline_collapsed_by_key[_pdf_outline_cur_key] = cm
					_refresh_pdf_outline_visibility()
				)
				row.add_child(tbtn)
			else:
				var lsp := Control.new()
				lsp.custom_minimum_size = Vector2(20, 0)
				lsp.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_child(lsp)

			var title_btn := Button.new()
			title_btn.focus_mode = Control.FOCUS_NONE
			title_btn.mouse_filter = Control.MOUSE_FILTER_PASS
			title_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			title_btn.custom_minimum_size = Vector2(0, eff_row_h)
			title_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			title_btn.clip_text = true
			title_btn.add_theme_font_size_override("font_size", eff_fs)
			title_btn.add_theme_color_override("font_color", eff_txt_col)
			title_btn.add_theme_color_override("font_hover_color", txt_col)
			title_btn.add_theme_color_override("font_pressed_color", txt_col)
			_apply_outline_row_btn_style(title_btn, ol_styles, is_l0, "normal")
			title_btn.text = title
			title_btn.tooltip_text = title + ((" (Page %d)" % (p_idx + 1)) if p_idx >= 0 else "")
			if p_idx >= 0:
				var target_p := p_idx + 1
				title_btn.pressed.connect(func():
					if _outline_drag_scrolled or Time.get_ticks_msec() <= _outline_suppress_click_until_msec:
						return
					var ac := get_active_canvas()
					if ac == null or int(ac.get_pdf_page_stats().get("count", 0)) <= 0:
						if is_instance_valid(_pdf_outline_owner_canvas) and _pdf_outline_owner_canvas.visible:
							ac = _pdf_outline_owner_canvas
					if ac != null:
						ac.jump_to_pdf_page(target_p)
					_hide_all_popups()
				)
			elif has_ch:
				var row_idx2 := i
				title_btn.pressed.connect(func():
					if _outline_drag_scrolled or Time.get_ticks_msec() <= _outline_suppress_click_until_msec:
						return
					var cm: Dictionary = _pdf_outline_collapsed_by_key.get(_pdf_outline_cur_key, {})
					cm[row_idx2] = not bool(cm.get(row_idx2, false))
					_pdf_outline_collapsed_by_key[_pdf_outline_cur_key] = cm
					_refresh_pdf_outline_visibility()
				)
			else:
				title_btn.disabled = true
				title_btn.add_theme_color_override("font_disabled_color", sub_col)
			row.add_child(title_btn)

			if p_idx >= 0:
				var p_lbl := Label.new()
				p_lbl.text = str(p_idx + 1)
				p_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				p_lbl.add_theme_font_size_override("font_size", ol_page_fs)
				p_lbl.add_theme_color_override("font_color", Color(txt_col.r, txt_col.g, txt_col.b, 0.78) if is_l0 else sub_col)
				p_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				row.add_child(p_lbl)

			_pdf_outline_vbox.add_child(row)
			_pdf_outline_rows.append({
				"idx": i,
				"page": p_idx,
				"title": title,
				"color": "",
				"title_btn": title_btn,
				"depth": depth,
				"has_children": has_ch,
				"row": row,
				"toggle_btn": tbtn
			})
	if _pdf_outline_btn_expand_all != null:
		_pdf_outline_btn_expand_all.visible = has_any_parent
	if _pdf_outline_btn_collapse_all != null:
		_pdf_outline_btn_collapse_all.visible = has_any_parent
	if _pdf_outline_count_lbl != null:
		_pdf_outline_count_lbl.text = ("%d items" % clean_items.size()) if not clean_items.is_empty() else ""
		_pdf_outline_count_lbl.add_theme_color_override("font_color", sub_col)
	_pdf_outline_hl_idx = -1
	_pdf_outline_ancestor_hl_idx = -1
	_update_pdf_outline_current(true)
	return _refresh_pdf_outline_visibility()


func _update_pdf_outline_current(reveal: bool = false) -> void:
	if _pdf_outline_rows.is_empty():
		return
	var c := get_active_canvas()
	if c == null or not is_instance_valid(c):
		return
	var best := -1
	if _outline_showing_custom:
		var co_idx := c.get_active_custom_outline_index()
		if co_idx >= 0 and co_idx < _pdf_outline_rows.size():
			best = co_idx
	else:
		var cur_page := int(c.get_pdf_page_stats().get("current", 0))  # 1-based
		for k in range(_pdf_outline_rows.size()):
			var pg := int((_pdf_outline_rows[k] as Dictionary).get("page", -1))
			if pg >= 0 and pg + 1 <= cur_page:
				best = k
	var pal := _get_active_theme_def()
	var ol_styles := _get_outline_btn_styles(pal)
	var anc_idx := -1
	if best >= 0 and not reveal:
		var best_row: Control = (_pdf_outline_rows[best] as Dictionary).get("row", null)
		if best_row != null and not best_row.visible:
			var d_walk := int((_pdf_outline_rows[best] as Dictionary).get("depth", 0))
			for j in range(best - 1, -1, -1):
				var rj: Dictionary = _pdf_outline_rows[j]
				var dj := int(rj.get("depth", 0))
				if dj < d_walk:
					d_walk = dj
					var rcj: Control = rj.get("row", null)
					if rcj != null and rcj.visible:
						anc_idx = j
						break
	if best == _pdf_outline_hl_idx and anc_idx == _pdf_outline_ancestor_hl_idx and not reveal:
		return
	if _pdf_outline_hl_idx >= 0 and _pdf_outline_hl_idx < _pdf_outline_rows.size():
		var old_rd: Dictionary = _pdf_outline_rows[_pdf_outline_hl_idx]
		var old_b: Button = old_rd.get("title_btn", null)
		if old_b != null and is_instance_valid(old_b):
			_apply_outline_row_btn_style(old_b, ol_styles, (not _outline_showing_custom and int(old_rd.get("depth", 0)) == 0), "normal")
	if _pdf_outline_ancestor_hl_idx >= 0 and _pdf_outline_ancestor_hl_idx < _pdf_outline_rows.size():
		var old_ard: Dictionary = _pdf_outline_rows[_pdf_outline_ancestor_hl_idx]
		var old_ab: Button = old_ard.get("title_btn", null)
		if old_ab != null and is_instance_valid(old_ab):
			_apply_outline_row_btn_style(old_ab, ol_styles, (not _outline_showing_custom and int(old_ard.get("depth", 0)) == 0), "normal")
	_pdf_outline_hl_idx = best
	_pdf_outline_ancestor_hl_idx = anc_idx
	if best < 0:
		return
	var best_rd: Dictionary = _pdf_outline_rows[best]
	var hb: Button = best_rd.get("title_btn", null)
	if hb != null and is_instance_valid(hb):
		_apply_outline_row_btn_style(hb, ol_styles, (not _outline_showing_custom and int(best_rd.get("depth", 0)) == 0), "active")
	if anc_idx >= 0 and anc_idx < _pdf_outline_rows.size():
		var anc_rd: Dictionary = _pdf_outline_rows[anc_idx]
		var ab: Button = anc_rd.get("title_btn", null)
		if ab != null and is_instance_valid(ab):
			_apply_outline_row_btn_style(ab, ol_styles, (not _outline_showing_custom and int(anc_rd.get("depth", 0)) == 0), "ancestor")
	if reveal:
		var col_map: Dictionary = _pdf_outline_collapsed_by_key.get(_pdf_outline_cur_key, {})
		var d := int((_pdf_outline_rows[best] as Dictionary)["depth"])
		for j in range(best - 1, -1, -1):
			var dj := int((_pdf_outline_rows[j] as Dictionary)["depth"])
			if dj < d:
				col_map[int((_pdf_outline_rows[j] as Dictionary)["idx"])] = false
				d = dj
		_pdf_outline_collapsed_by_key[_pdf_outline_cur_key] = col_map
		_refresh_pdf_outline_visibility()
		call_deferred("_scroll_outline_to_current")


func _scroll_outline_to_current() -> void:
	if _pdf_outline_scroll == null or _pdf_outline_hl_idx < 0 or _pdf_outline_hl_idx >= _pdf_outline_rows.size():
		return
	var r: Control = (_pdf_outline_rows[_pdf_outline_hl_idx] as Dictionary).get("row", null)
	if r != null and is_instance_valid(r) and r.visible:
		await get_tree().process_frame
		if is_instance_valid(r) and _pdf_outline_scroll != null:
			_pdf_outline_scroll.ensure_control_visible(r)


func _toggle_pdf_outline_popup() -> void:
	if pdf_outline_popup == null:
		_setup_pdf_outline_popup()
		_style_lazy_popup(pdf_outline_popup)
	if pdf_outline_popup == null:
		return
	if pdf_outline_popup.visible:
		pdf_outline_popup.visible = false
		_pdf_outline_resizing = false
		_outline_drag_active = false
		_outline_drag_scrolled = false
		_outline_drag_touch_idx = -1
		return
	_hide_all_popups()
	var c := get_active_canvas()
	if c == null:
		return
	var vis_rows := _populate_pdf_outline_for_canvas(c, false)
	_pdf_outline_cached_vis_rows = vis_rows
	pdf_outline_popup.set_meta("_icon_epoch", _ui_icon_epoch)
	var want_sz := _pdf_outline_custom_size
	if want_sz.x < 220.0 or want_sz.y < 150.0:
		want_sz = Vector2(300.0, clampf(float(vis_rows) * 25.0 + 82.0, 170.0, 400.0))
	_apply_outline_popup_size(want_sz)
	_position_popup_near(pdf_outline_popup, btn_pdf_outline)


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
	btn_drag_grip.tooltip_text = "Drag to move toolbox (hold for toolbar settings)"
	btn_drag_grip.gui_input.connect(_on_grip_drag_input)

	btn_flip_toolbox = Button.new()
	UiIcons.apply_button_icon(btn_flip_toolbox, "flip_vertical", 16.0)
	btn_flip_toolbox.custom_minimum_size = Vector2(28, 30)
	btn_flip_toolbox.focus_mode = Control.FOCUS_NONE
	btn_flip_toolbox.tooltip_text = "Flip Toolbox Horizontal / Vertical"
	btn_flip_toolbox.pressed.connect(_toggle_toolbox_orientation)

	btn_pen = Button.new()
	UiIcons.apply_button_icon(btn_pen, "pen", 20.0)
	btn_pen.custom_minimum_size = Vector2(36, 36)
	btn_pen.focus_mode = Control.FOCUS_NONE
	btn_pen.tooltip_text = "Pen (B) — Click again for size & smoothness"
	btn_pen.pressed.connect(func(): _on_tool_button_pressed(InkCanvas.Tool.PEN, btn_pen, true))

	btn_line = Button.new()
	UiIcons.apply_button_icon(btn_line, "shape_line", 20.0)
	btn_line.custom_minimum_size = Vector2(36, 36)
	btn_line.focus_mode = Control.FOCUS_NONE
	btn_line.tooltip_text = "Line (L) — Hold Shift to snap; click again for shapes & size"
	btn_line.pressed.connect(func(): _on_shape_slot_pressed(0, btn_line))
	shape_slot_buttons = [btn_line]

	btn_dashed = Button.new()
	UiIcons.apply_button_icon(btn_dashed, "dashed", 20.0)
	btn_dashed.custom_minimum_size = Vector2(36, 36)
	btn_dashed.focus_mode = Control.FOCUS_NONE
	btn_dashed.tooltip_text = "Striped / Dashed Strokes & Shapes"
	btn_dashed.pressed.connect(_on_dashed_button_pressed)

	btn_text = Button.new()
	UiIcons.apply_button_icon(btn_text, "text", 20.0)
	btn_text.custom_minimum_size = Vector2(36, 36)
	btn_text.focus_mode = Control.FOCUS_NONE
	btn_text.tooltip_text = "Text (T) — Click or drag to type; click again for size"
	btn_text.pressed.connect(func(): _on_tool_button_pressed(InkCanvas.Tool.TEXT, btn_text, true))

	btn_highlighter = Button.new()
	UiIcons.apply_button_icon(btn_highlighter, "highlighter", 20.0)
	btn_highlighter.custom_minimum_size = Vector2(36, 36)
	btn_highlighter.focus_mode = Control.FOCUS_NONE
	btn_highlighter.tooltip_text = "Highlighter (H) — Click again for size, opacity & smoothness"
	btn_highlighter.pressed.connect(func(): _on_tool_button_pressed(InkCanvas.Tool.HIGHLIGHTER, btn_highlighter, true))

	btn_hull_highlighter = Button.new()
	UiIcons.apply_button_icon(btn_hull_highlighter, "lasso_highlighter", 20.0)
	btn_hull_highlighter.custom_minimum_size = Vector2(36, 36)
	btn_hull_highlighter.focus_mode = Control.FOCUS_NONE
	btn_hull_highlighter.tooltip_text = "Selection Highlighter (G) — Click again for size & opacity"
	btn_hull_highlighter.pressed.connect(func(): _on_tool_button_pressed(InkCanvas.Tool.HULL_HIGHLIGHTER, btn_hull_highlighter, true))

	btn_select = Button.new()
	UiIcons.apply_button_icon(btn_select, "lasso", 20.0)
	btn_select.custom_minimum_size = Vector2(36, 36)
	btn_select.focus_mode = Control.FOCUS_NONE
	btn_select.tooltip_text = "Selection (S) — Click again for options"
	btn_select.pressed.connect(_on_select_main_pressed)

	btn_rect_select = Button.new()
	UiIcons.apply_button_icon(btn_rect_select, "select_square", 20.0)
	btn_rect_select.custom_minimum_size = Vector2(36, 36)
	btn_rect_select.focus_mode = Control.FOCUS_NONE
	btn_rect_select.tooltip_text = "Rectangle Selection — Click again for options"
	btn_rect_select.pressed.connect(_on_rect_select_pressed)

	btn_vspace = Button.new()
	UiIcons.apply_button_icon(btn_vspace, "vertical_space", 20.0)
	btn_vspace.custom_minimum_size = Vector2(36, 36)
	btn_vspace.focus_mode = Control.FOCUS_NONE
	btn_vspace.tooltip_text = "Insert Vertical Space (V) — Drag up/down to shift content below"
	btn_vspace.pressed.connect(_on_vspace_pressed)

	btn_screenshot = Button.new()
	UiIcons.apply_button_icon(btn_screenshot, "screenshot", 20.0)
	btn_screenshot.custom_minimum_size = Vector2(36, 36)
	btn_screenshot.focus_mode = Control.FOCUS_NONE
	btn_screenshot.tooltip_text = "Quick Screenshot (K) — Drag a region to capture and insert as an image"
	btn_screenshot.pressed.connect(func(): _on_tool_button_pressed(InkCanvas.Tool.SCREENSHOT, btn_screenshot, false))

	btn_eraser = Button.new()
	UiIcons.apply_button_icon(btn_eraser, "eraser", 20.0)
	btn_eraser.custom_minimum_size = Vector2(36, 36)
	btn_eraser.focus_mode = Control.FOCUS_NONE
	btn_eraser.tooltip_text = "Eraser (E) — Click again for size & mode"
	btn_eraser.pressed.connect(func(): _on_tool_button_pressed(InkCanvas.Tool.ERASER, btn_eraser, true))

	btn_lasso_eraser = Button.new()
	UiIcons.apply_button_icon(btn_lasso_eraser, "lasso_eraser", 20.0)
	btn_lasso_eraser.custom_minimum_size = Vector2(36, 36)
	btn_lasso_eraser.focus_mode = Control.FOCUS_NONE
	btn_lasso_eraser.tooltip_text = "Selection Eraser (F) — Click again for options"
	btn_lasso_eraser.pressed.connect(func(): _on_tool_button_pressed(InkCanvas.Tool.LASSO_ERASER, btn_lasso_eraser, true))

	btn_insert_plus = Button.new()
	UiIcons.apply_button_icon(btn_insert_plus, "plus", 20.0)
	btn_insert_plus.focus_mode = Control.FOCUS_NONE
	btn_insert_plus.custom_minimum_size = Vector2(36, 36)
	btn_insert_plus.tooltip_text = "Insert Image, PDF, or File"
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
		cb.tooltip_text = "Select color (tap active to edit · hold for palettes)"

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
			"text": true, "dashed": true, "insert": true,
			"colors": true, "sizes": true, "spacer": true
		}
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
	if c == null:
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
	var pts := PackedVector2Array([
		Vector2(w - pad, h - pad - d),
		Vector2(w - pad, h - pad),
		Vector2(w - pad - d, h - pad)
	])
	ctrl.draw_colored_polygon(pts, col)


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
			var sp_lbl := Label.new()
			sp_lbl.text = "─" if vert else "│"
			sp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			sp_lbl.custom_minimum_size = Vector2(28, 16) if vert else Vector2(14, 28)
			sp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			return sp_lbl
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
	return null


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
		rm.tooltip_text = "Remove from toolbar"
		var rs := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		rs.bg_color = Color(0.86, 0.24, 0.24, 0.96)
		rs.set_corner_radius_all(8)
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
			n_items += size_preset_buttons.size() + 1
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
	return _toolbox_dock_edge != "" and (_is_single_tab_hidden() or bool(workspace_settings.get("toolbar_edge_floating", false)))


func _apply_toolbox_style() -> void:
	if floating_toolbox == null:
		return
	if _toolbox_dock_edge == "" or _use_floating_edge_toolbar():
		if _toolbox_style_floating != null:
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
		floating_toolbox.add_child(root_v)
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
		floating_toolbox.add_child(root_h)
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
	var cfg := {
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
	workspace_settings["tool_presets"] = (found.get("tool_presets", []) as Array).duplicate(true)
	var next_items: Array[String] = []
	for v in found.get("toolbar_items", DEFAULT_TOOLBAR_ITEMS):
		next_items.append(str(v))
	_set_toolbar_items(next_items, true)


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
		"swiss_poster":
			target_pal_id = "theme_brutalist"
			new_presets = [
				_make_layout_tool_preset("lp_sw_bold", "Heavy Black", "pen", "pen", "09090b", 0.48, {"brush_size": 5.0, "color_index": 0, "color_hex": "09090b", "smoothing": 0.35}),
				_make_layout_tool_preset("lp_sw_red", "Signal Red", "pen", "pen", "e63946", 0.24, {"brush_size": 2.6, "color_index": 1, "color_hex": "e63946", "smoothing": 0.3}),
				_make_layout_tool_preset("lp_sw_rule", "Klein Rule", "shape", "shape_line", "1d4ed8", 0.22, {"line_shape_mode": "line", "brush_size": 2.4, "color_index": 2, "color_hex": "1d4ed8"}),
				_make_layout_tool_preset("lp_sw_box", "Poster Block", "shape", "shape_rect", "e63946", 0.20, {"line_shape_mode": "rect", "brush_size": 2.2, "color_index": 1, "color_hex": "e63946", "shape_corner_radius": 0.0, "shape_fill_enabled": true, "fill_opacity": 0.16}),
				_make_layout_tool_preset("lp_sw_grid", "Swiss Grid", "shape", "layout_grid", "09090b", 0.14, {"line_shape_mode": "grid", "brush_size": 1.5, "color_index": 0, "color_hex": "09090b", "grid_shape_rows": 4, "grid_shape_cols": 4})
			]
			new_groups = {
				"g1": {"name": "Edit", "tools": ["eraser", "select", "rect_select"], "active": "select"}
			}
			next_items = ["preset:lp_sw_bold", "preset:lp_sw_red", "preset:lp_sw_rule", "preset:lp_sw_box", "preset:lp_sw_grid", "text", "group:g1", "spacer", "colors"]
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
				_make_layout_tool_preset("lp_jrn_pen", "Fountain Pen", "pen", "pen", "2c2620", 0.16, {"brush_size": 1.9, "color_index": 0, "color_hex": "2c2620", "width_dynamics_mode": 4, "stroke_taper_mode": 1, "smoothing": 0.40}),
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
				_make_layout_tool_preset("lp_sk_fine", "Sketch Pen", "pen", "pen", "292524", 0.22, {"brush_size": 2.4, "color_index": 0, "color_hex": "292524", "width_dynamics_mode": 2, "stroke_taper_mode": 1, "smoothing": 0.4}),
				_make_layout_tool_preset("lp_sk_bold", "Bold Ink", "pen", "pen", "292524", 0.50, {"brush_size": 5.2, "color_index": 0, "color_hex": "292524", "smoothing": 0.4}),
				_make_layout_tool_preset("lp_sk_circ", "Filled Circle", "shape", "shape_circle", "166534", 0.22, {"line_shape_mode": "circle", "brush_size": 2.2, "color_index": 1, "color_hex": "166534", "shape_fill_enabled": true, "fill_opacity": 0.22}),
				_make_layout_tool_preset("lp_sk_rect", "Rounded Rect", "shape", "shape_rect_rounded", "c2410c", 0.22, {"line_shape_mode": "rect", "brush_size": 2.2, "color_index": 2, "color_hex": "c2410c", "shape_corner_radius": 16.0, "shape_fill_enabled": true, "fill_opacity": 0.20}),
				_make_layout_tool_preset("lp_sk_tri", "Rounded Tri", "shape", "shape_triangle_rounded", "a16207", 0.22, {"line_shape_mode": "triangle", "brush_size": 2.2, "color_index": 3, "color_hex": "a16207", "shape_corner_radius": 14.0, "shape_fill_enabled": true, "fill_opacity": 0.20}),
				_make_layout_tool_preset("lp_sk_curv", "Spline", "shape", "shape_curve", "292524", 0.22, {"line_shape_mode": "curve", "brush_size": 2.2, "color_index": 0, "color_hex": "292524"})
			]
			next_items = ["preset:lp_sk_fine", "preset:lp_sk_bold", "preset:lp_sk_circ", "preset:lp_sk_rect", "preset:lp_sk_tri", "preset:lp_sk_curv", "eraser", "select", "spacer", "colors", "spacer", "sizes"]
		"comic_ink":
			target_pal_id = "artist_gouache"
			new_presets = [
				_make_layout_tool_preset("lp_cm_gpen", "G-Pen Fine", "pen", "pen", "1c1917", 0.14, {"brush_size": 1.6, "color_index": 0, "color_hex": "1c1917", "width_dynamics_mode": 1, "stroke_taper_mode": 2, "smoothing": 0.35}),
				_make_layout_tool_preset("lp_cm_brush", "Brush Pen", "pen", "pen", "1c1917", 0.46, {"brush_size": 4.8, "color_index": 0, "color_hex": "1c1917", "width_dynamics_mode": 4, "stroke_taper_mode": 2, "smoothing": 0.45}),
				_make_layout_tool_preset("lp_cm_bub", "Bubble Box", "shape", "shape_rect_rounded", "1c1917", 0.20, {"line_shape_mode": "rect", "brush_size": 2.2, "color_index": 0, "color_hex": "1c1917", "shape_corner_radius": 24.0, "shape_fill_enabled": true, "fill_opacity": 0.16}),
				_make_layout_tool_preset("lp_cm_curv", "Spline Ink", "shape", "shape_curve", "1c1917", 0.20, {"line_shape_mode": "curve", "brush_size": 2.0, "color_index": 0, "color_hex": "1c1917"}),
				_make_layout_tool_preset("lp_cm_wash", "Tone Wash", "hull_highlighter", "lasso_highlighter", "0f766e", 0.0, {"hull_highlighter_rect_mode": false, "highlighter_color_index": 5, "color_hex": "0f766e", "hull_highlighter_opacity": 0.26}, 0.26)
			]
			new_groups = {
				"g1": {"name": "Shapes", "tools": ["shape_circle", "shape_rect", "shape_triangle", "shape_arrow"], "active": "shape_circle"},
				"g2": {"name": "Erase & Sel", "tools": ["eraser", "lasso_eraser", "select"], "active": "eraser"}
			}
			next_items = ["preset:lp_cm_gpen", "preset:lp_cm_brush", "preset:lp_cm_bub", "preset:lp_cm_curv", "preset:lp_cm_wash", "group:g1", "group:g2", "spacer", "colors", "spacer", "sizes"]
		"neon_dark":
			target_pal_id = "theme_cyberpunk"
			new_presets = [
				_make_layout_tool_preset("lp_neo_cyan", "Cyber Cyan", "pen", "pen", "06b6d4", 0.18, {"brush_size": 2.0, "color_index": 2, "color_hex": "06b6d4", "smoothing": 0.35}),
				_make_layout_tool_preset("lp_neo_pink", "Hot Magenta", "pen", "pen", "ec4899", 0.26, {"brush_size": 2.6, "color_index": 1, "color_hex": "ec4899", "smoothing": 0.35}),
				_make_layout_tool_preset("lp_neo_hl", "Glow HL", "highlighter", "highlighter", "facc15", 0.55, {"highlighter_size": 26.0, "highlighter_color_index": 4, "color_hex": "facc15", "highlighter_opacity": 0.45}, 0.45),
				_make_layout_tool_preset("lp_neo_box", "Holo Card", "shape", "shape_rect_rounded", "a855f7", 0.20, {"line_shape_mode": "rect", "brush_size": 2.0, "color_index": 3, "color_hex": "a855f7", "shape_corner_radius": 16.0, "shape_fill_enabled": true, "fill_opacity": 0.16}),
				_make_layout_tool_preset("lp_neo_arr", "Laser Arrow", "shape", "shape_arrow", "22c55e", 0.22, {"line_shape_mode": "arrow", "brush_size": 2.2, "color_index": 5, "color_hex": "22c55e"})
			]
			new_groups = {
				"g1": {"name": "Tools", "tools": ["text", "eraser", "select"], "active": "eraser"}
			}
			next_items = ["preset:lp_neo_cyan", "preset:lp_neo_pink", "preset:lp_neo_hl", "preset:lp_neo_box", "preset:lp_neo_arr", "group:g1", "spacer", "colors", "spacer", "sizes"]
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

	workspace_settings["toolbar_groups"] = new_groups
	workspace_settings["tool_presets"] = new_presets
	var pal_cols := _get_palette_colors_by_id(target_pal_id)
	if not pal_cols.is_empty():
		_apply_color_palette_keep_popups(pal_cols)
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
	v.custom_minimum_size = Vector2(330, 0)
	_toolbar_edit_panel.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	hdr.mouse_filter = Control.MOUSE_FILTER_STOP
	hdr.mouse_default_cursor_shape = Control.CURSOR_MOVE
	hdr.tooltip_text = "Drag header to move editor"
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
	lbl.text = "Edit Toolbars"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 14)
	hdr.add_child(lbl)

	_tb_edit_undo_btn = Button.new()
	UiIcons.apply_button_icon(_tb_edit_undo_btn, "undo", 13.0)
	_tb_edit_undo_btn.flat = true
	_tb_edit_undo_btn.focus_mode = Control.FOCUS_NONE
	_tb_edit_undo_btn.tooltip_text = "Undo toolbar change"
	_tb_edit_undo_btn.custom_minimum_size = Vector2(26, 26)
	_tb_edit_undo_btn.pressed.connect(_undo_tb_edit)
	hdr.add_child(_tb_edit_undo_btn)

	_tb_edit_redo_btn = Button.new()
	UiIcons.apply_button_icon(_tb_edit_redo_btn, "redo", 13.0)
	_tb_edit_redo_btn.flat = true
	_tb_edit_redo_btn.focus_mode = Control.FOCUS_NONE
	_tb_edit_redo_btn.tooltip_text = "Redo toolbar change"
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
			_tb_edit_active_tab = cap_tid
			_sync_popup_toolbar_edit_target()
			_rebuild_toolbar_edit_panel()
			_position_toolbar_edit_panel()
		)
		_tb_edit_tab_bar.add_child(tb)

	_tb_edit_main_box = VBoxContainer.new()
	_tb_edit_main_box.add_theme_constant_override("separation", 6)
	v.add_child(_tb_edit_main_box)

	var sub := Label.new()
	sub.text = "Drag to reorder · drag from below onto toolbar · drag off to remove · tap to inspect"
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(330, 0)
	sub.size = Vector2(330, 0)
	sub.add_theme_font_size_override("font_size", 10)
	sub.modulate = Color(1, 1, 1, 0.70)
	_tb_edit_main_box.add_child(sub)

	var preset_flow := HFlowContainer.new()
	preset_flow.custom_minimum_size = Vector2(330, 0)
	preset_flow.add_theme_constant_override("h_separation", 4)
	preset_flow.add_theme_constant_override("v_separation", 4)
	_tb_edit_main_box.add_child(preset_flow)
	var builtin_layouts := [
		["default", "Default", "Balanced default toolbar + Classic (5 colors)"],
		["minimal", "Minimal", "4 core tools + Minimal Trio (3 colors)"],
		["compact_pro", "Compact Pro", "4 smart tool groups (HL, Erasers, Select/Space, Shapes) + Nord Frost (6 colors)"],
		["lecture", "Lecture", "3 ink presets, Yellow & Box HL, Organize group + Classic (5 colors)"],
		["stem", "STEM & EE", "Fine/Red pens, Arrow, Coords, Grid, Formula Box, Dual Erasers + Circuit (6 colors)"],
		["circuit_lab", "Circuit Lab", "Wire/VCC pens, Signal Arrow, IC Block, Scope, 6x6 Grid, Cleanup/Select groups + Cassette (6 colors)"],
		["study", "PDF Study", "Study pen, 4 highlighter presets, Text, Screenshot + Pastel Study (6 colors)"],
		["math_proof", "Math Proofs", "Proof pen, Def/Theorem boxes, Implication, Dashed, Axes + Solarized (7 colors)"],
		["swiss_poster", "Swiss Poster", "Heavy Black, Signal Red, Klein Rule, Sharp Block, Grid, Edit group + Swiss Brutalist (3 colors)"],
		["whiteboard", "Whiteboard", "Chisel/Blue/Red markers, Arrow, Callout HL, Wipe & Arrange groups + Clean Light (4 colors)"],
		["journaling", "Bullet Journal", "Fountain pen, Matcha & Honey HL, 7x5 Habit Grid, Card, Layout group + Warm Matcha (5 colors)"],
		["sketch", "Diagram", "Sketch & Bold pens, Filled shapes, Spline + Botanical (5 colors)"],
		["comic_ink", "Ink & Comic", "G-Pen, Brush Pen, Bubble Box, Spline, Tone Wash, Shapes & Edit groups + Artist Gouache (9 colors)"],
		["neon_dark", "Neon Studio", "Cyber Cyan/Magenta pens, Glow HL, Holo Card, Laser Arrow, Tools group + Neon Cyber (6 colors)"],
		["all", "All Tools", "All tools + Full Spectrum (8 colors)"]
	]
	for pdef in builtin_layouts:
		var pb := Button.new()
		pb.text = str(pdef[1])
		pb.tooltip_text = str(pdef[2])
		pb.focus_mode = Control.FOCUS_NONE
		pb.add_theme_font_size_override("font_size", 10)
		var cap_pid := str(pdef[0])
		pb.pressed.connect(func(): _apply_toolbar_preset(cap_pid))
		preset_flow.add_child(pb)

	_tb_custom_presets_box = VBoxContainer.new()
	_tb_custom_presets_box.add_theme_constant_override("separation", 4)
	_tb_edit_main_box.add_child(_tb_custom_presets_box)

	var save_lay_row := HBoxContainer.new()
	save_lay_row.add_theme_constant_override("separation", 4)
	_tb_edit_main_box.add_child(save_lay_row)
	_tb_save_preset_name = LineEdit.new()
	_tb_save_preset_name.placeholder_text = "Save current layout & palette as..."
	_tb_save_preset_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tb_save_preset_name.add_theme_font_size_override("font_size", 10)
	_tb_save_preset_name.text_submitted.connect(func(t: String):
		_save_current_toolbar_as_preset(t)
		_tb_save_preset_name.text = ""
	)
	save_lay_row.add_child(_tb_save_preset_name)
	var b_save_lay := Button.new()
	UiIcons.apply_button_icon(b_save_lay, "plus", 11.0, "Save Layout")
	b_save_lay.focus_mode = Control.FOCUS_NONE
	b_save_lay.add_theme_font_size_override("font_size", 10)
	b_save_lay.pressed.connect(func():
		_save_current_toolbar_as_preset(_tb_save_preset_name.text)
		_tb_save_preset_name.text = ""
	)
	save_lay_row.add_child(b_save_lay)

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
	v.add_child(_tb_edit_popup_box)

	var ftr := HBoxContainer.new()
	ftr.add_theme_constant_override("separation", 6)
	v.add_child(ftr)
	var b_rst := Button.new()
	b_rst.text = "Reset Default"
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


func _rebuild_toolbar_edit_panel() -> void:
	if _toolbar_edit_add_flow == null:
		return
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
		_reposition_toolbar_edit_panel_if_overlapping()
		return

	if _tb_custom_presets_box != null:
		for ch in _tb_custom_presets_box.get_children():
			_tb_custom_presets_box.remove_child(ch)
			ch.queue_free()
		var custom_layouts := _get_custom_toolbar_presets()
		_tb_custom_presets_box.visible = not custom_layouts.is_empty()
		for cl in custom_layouts:
			var cl_id := str(cl.get("id", ""))
			var cl_name := str(cl.get("name", "Custom Layout"))
			var cl_row := HBoxContainer.new()
			cl_row.add_theme_constant_override("separation", 4)
			if _tb_renaming_preset_id == cl_id:
				var le := LineEdit.new()
				le.text = cl_name
				le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				le.add_theme_font_size_override("font_size", 10)
				var cap_rid := cl_id
				var do_ren := func():
					_tb_renaming_preset_id = ""
					_rename_custom_toolbar_preset(cap_rid, le.text)
				le.text_submitted.connect(func(_t: String): do_ren.call())
				cl_row.add_child(le)
				var b_ok := Button.new()
				b_ok.text = "✓"
				b_ok.focus_mode = Control.FOCUS_NONE
				b_ok.custom_minimum_size = Vector2(22, 22)
				b_ok.pressed.connect(do_ren)
				cl_row.add_child(b_ok)
				var b_cn := Button.new()
				b_cn.text = "×"
				b_cn.flat = true
				b_cn.focus_mode = Control.FOCUS_NONE
				b_cn.custom_minimum_size = Vector2(22, 22)
				b_cn.pressed.connect(func():
					_tb_renaming_preset_id = ""
					_rebuild_toolbar_edit_panel()
				)
				cl_row.add_child(b_cn)
				le.call_deferred("grab_focus")
				le.call_deferred("select_all")
			else:
				var b_app := Button.new()
				var p_cnt := (cl.get("tool_presets", []) as Array).size()
				var c_cnt := (cl.get("palette", []) as Array).size()
				b_app.text = "%s (%d tools · %d cols)" % [cl_name, p_cnt, c_cnt]
				b_app.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b_app.alignment = HORIZONTAL_ALIGNMENT_LEFT
				b_app.focus_mode = Control.FOCUS_NONE
				b_app.add_theme_font_size_override("font_size", 10)
				var cap_aid := cl_id
				b_app.pressed.connect(func(): _apply_custom_toolbar_preset(cap_aid))
				cl_row.add_child(b_app)
				var b_rn := Button.new()
				UiIcons.apply_button_icon(b_rn, "pen", 11.0)
				b_rn.flat = true
				b_rn.focus_mode = Control.FOCUS_NONE
				b_rn.custom_minimum_size = Vector2(22, 22)
				b_rn.tooltip_text = "Rename saved layout"
				b_rn.pressed.connect(func():
					_tb_renaming_preset_id = cap_aid
					_rebuild_toolbar_edit_panel()
				)
				cl_row.add_child(b_rn)
				var b_dl := Button.new()
				b_dl.text = "×"
				b_dl.flat = true
				b_dl.focus_mode = Control.FOCUS_NONE
				b_dl.modulate = Color(1.0, 0.55, 0.55)
				b_dl.custom_minimum_size = Vector2(22, 22)
				b_dl.tooltip_text = "Delete saved layout"
				b_dl.pressed.connect(func(): _delete_custom_toolbar_preset(cap_aid))
				cl_row.add_child(b_dl)
			_tb_custom_presets_box.add_child(cl_row)

	for ch in _toolbar_edit_add_flow.get_children():
		_toolbar_edit_add_flow.remove_child(ch)
		ch.queue_free()
	var items := _get_toolbar_items()
	var cats := ["Drawing", "Select & Shapes", "Utilities"]
	for cat_name in cats:
		var cat_flow := HFlowContainer.new()
		cat_flow.custom_minimum_size = Vector2(330, 0)
		cat_flow.size = Vector2(330, 0)
		cat_flow.add_theme_constant_override("h_separation", 4)
		cat_flow.add_theme_constant_override("v_separation", 4)
		for entry in TOOLBAR_CATALOG:
			if str(entry.get("cat", "Utilities")) != cat_name:
				continue
			var eid := str(entry["id"])
			if items.has(eid):
				continue
			var b := Button.new()
			UiIcons.apply_button_icon(b, str(entry["icon"]), 14.0, str(entry["label"]))
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_size_override("font_size", 11)
			b.tooltip_text = "Click or drag onto toolbar"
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
			b_shape.tooltip_text = "Click or drag onto toolbar"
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
			b_new_preset.tooltip_text = "Save current tool & settings as a separate toolbar button"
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
				bp.tooltip_text = "%s (click or drag onto toolbar)" % str(pr.get("name", "Preset"))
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
				b_del_p.tooltip_text = "Delete preset permanently"
				var cap_pid := pid
				b_del_p.pressed.connect(func():
					_delete_tool_preset(cap_pid)
				)
				row_p.add_child(b_del_p)
				cat_flow.add_child(row_p)
			var b_grp := Button.new()
			UiIcons.apply_button_icon(b_grp, "plus", 13.0, "Group")
			b_grp.focus_mode = Control.FOCUS_NONE
			b_grp.add_theme_font_size_override("font_size", 11)
			b_grp.tooltip_text = "Click or drag onto toolbar to add a collapsible tool group"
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
			b_sp.tooltip_text = "Click or drag onto toolbar"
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
			cur_lbl.text = "In this group:"
			cur_lbl.add_theme_font_size_override("font_size", 10)
			cur_lbl.modulate = Color(1, 1, 1, 0.75)
			_tb_edit_group_box.add_child(cur_lbl)

			var c_ac := get_active_canvas()
			if g_tools.is_empty():
				var emp := Label.new()
				emp.text = "Empty — add tools below."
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
				b_dedup.text = "Remove standalone duplicates (%d)" % dup_ids.size()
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
			add_g_lbl.text = "Add tool to group:"
			add_g_lbl.add_theme_font_size_override("font_size", 10)
			add_g_lbl.modulate = Color(1, 1, 1, 0.75)
			_tb_edit_group_box.add_child(add_g_lbl)

			var g_flow := HFlowContainer.new()
			g_flow.add_theme_constant_override("h_separation", 4)
			g_flow.add_theme_constant_override("v_separation", 4)
			for ge in GROUPABLE_TOOLS:
				var gtid := str(ge["id"])
				if g_tools.has(gtid):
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
			b_srm.modulate = Color(1.0, 0.55, 0.55)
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
						var mb := Button.new()
						UiIcons.apply_button_icon(mb, str(SHAPE_MODE_ICONS.get(sm, "shape_line")), 14.0, str(SHAPE_MODE_NAMES.get(sm, sm)))
						mb.focus_mode = Control.FOCUS_NONE
						mb.add_theme_font_size_override("font_size", 10)
						mb.modulate = Color(1.3, 1.3, 1.3) if str(sh_modes[sh_slot]) == sm else Color(1, 1, 1, 0.7)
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
				_rebuild_toolbar_edit_panel()
				_position_toolbar_edit_panel()
			)
			sc_row.add_child(sc_btn)
		_tb_edit_popup_box.add_child(sc_row)
		var hint_lbl := Label.new()
		if _tb_edit_selection_scope == "all":
			hint_lbl.text = "Editing all selection popups together"
		else:
			hint_lbl.text = "Editing %s popup only (switch to All to edit together)" % str(InkCanvas.SELECTION_POPUP_SCOPE_LABELS.get(_tb_edit_selection_scope, _tb_edit_selection_scope))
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
			sl_lbl.text = "Sliders & controls (click to show/hide):"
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
		var chk_sz := CheckButton.new()
		chk_sz.text = "Show Size Slider"
		chk_sz.focus_mode = Control.FOCUS_NONE
		chk_sz.set_pressed_no_signal(bool(cfg.get("text_show_size", true)))
		chk_sz.toggled.connect(func(on: bool): _set_text_popup_show_size(on))
		_tb_edit_popup_box.add_child(chk_sz)

	var drag_hint := Label.new()
	drag_hint.text = "Drag buttons on the popup to reorder, drag off to remove"
	drag_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	drag_hint.custom_minimum_size = Vector2(330, 0)
	drag_hint.size = Vector2(330, 0)
	drag_hint.add_theme_font_size_override("font_size", 10)
	drag_hint.modulate = Color(1, 1, 1, 0.65)
	_tb_edit_popup_box.add_child(drag_hint)

	var add_lbl := Label.new()
	add_lbl.text = "Add action (click or drag onto popup toolbar):"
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
		var ab := Button.new()
		UiIcons.apply_button_icon(ab, str(entry["icon"]), 13.0, str(entry["label"]))
		ab.focus_mode = Control.FOCUS_NONE
		ab.add_theme_font_size_override("font_size", 10)
		ab.tooltip_text = "Click or drag onto popup toolbar"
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
	b_psp.tooltip_text = "Click or drag onto popup toolbar"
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
		_apply_ui_theme_and_icons()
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
			_rebuild_toolbar_edit_panel()
			var ac_p := get_active_canvas()
			var anchor: Control = floating_toolbox
			if _tb_edit_active_tab != "main" and ac_p != null:
				var p_pnl := ac_p.get_popup_edit_panel(_tb_edit_active_tab)
				if p_pnl != null and p_pnl.visible:
					anchor = p_pnl
			_position_toolbar_edit_panel(anchor)
		else:
			_toolbar_edit_panel.visible = false
	_sync_toolbar()


func _resolve_toolbar_edit_target(target_ctrl: Control = null) -> Control:
	if target_ctrl != null and is_instance_valid(target_ctrl):
		return target_ctrl
	if _tb_edit_active_tab == "main":
		return floating_toolbox
	var ac := get_active_canvas()
	if ac != null:
		return ac.get_popup_edit_panel(_tb_edit_active_tab)
	return floating_toolbox


func _fit_toolbar_edit_panel_size() -> Vector2:
	if _toolbar_edit_panel == null:
		return Vector2.ZERO
	var stk: Array[Node] = [_toolbar_edit_panel]
	while not stk.is_empty():
		var cur: Node = stk.pop_back()
		if cur is Control and cur != _toolbar_edit_panel and not (cur as Control).visible:
			continue
		if cur is HFlowContainer:
			var fc := cur as HFlowContainer
			fc.custom_minimum_size.x = 330.0
			fc.size.x = 330.0
		elif cur is Label:
			var lb := cur as Label
			if lb.autowrap_mode != TextServer.AUTOWRAP_OFF:
				lb.custom_minimum_size.x = 330.0
				lb.size.x = 330.0
		for ch in cur.get_children():
			stk.append(ch)
	var min_sz := _toolbar_edit_panel.get_combined_minimum_size()
	var pop_sz := Vector2(maxf(354.0, min_sz.x), min_sz.y)
	_toolbar_edit_panel.size = pop_sz
	return pop_sz


func _finish_toolbar_edit_panel_fit() -> void:
	_tb_edit_fit_pending = false
	if _toolbar_edit_panel == null or not _toolbar_edit_panel.visible or _tb_panel_dragging or canvas_area == null:
		return
	var prev_h := _toolbar_edit_panel.size.y
	var pop_sz := _fit_toolbar_edit_panel_size()
	var target_ctrl := _resolve_toolbar_edit_target()
	var overlaps := false
	if target_ctrl != null and target_ctrl.is_visible_in_tree():
		var tr := target_ctrl.get_global_rect()
		tr.position -= canvas_area.global_position
		overlaps = InkCanvas._rect_overlap_area(Rect2(_toolbar_edit_panel.position, pop_sz), tr) > 0.0
	if absf(pop_sz.y - prev_h) > 2.0 or overlaps:
		_position_toolbar_edit_panel(target_ctrl, false)


func _reposition_toolbar_edit_panel_if_overlapping() -> void:
	if _toolbar_edit_panel == null or not _toolbar_edit_panel.visible or _tb_panel_dragging or canvas_area == null:
		return
	var pop_sz := _fit_toolbar_edit_panel_size()
	var target_ctrl := _resolve_toolbar_edit_target()
	if target_ctrl == null or not target_ctrl.is_visible_in_tree():
		return
	var area_origin := canvas_area.global_position
	var tr := target_ctrl.get_global_rect()
	tr.position -= area_origin
	if InkCanvas._rect_overlap_area(Rect2(_toolbar_edit_panel.position, pop_sz), tr) > 0.0:
		_position_toolbar_edit_panel(target_ctrl)


func _position_toolbar_edit_panel(target_ctrl: Control = null, schedule_fit: bool = true) -> void:
	if _toolbar_edit_panel == null or canvas_area == null:
		return
	target_ctrl = _resolve_toolbar_edit_target(target_ctrl)
	_toolbar_edit_panel.visible = true
	var pop_sz := _fit_toolbar_edit_panel_size()

	var area_origin := canvas_area.global_position
	var max_x := maxf(8.0, canvas_area.size.x - pop_sz.x - 8.0)
	var max_y := maxf(8.0, canvas_area.size.y - pop_sz.y - 8.0)
	var target_rect := Rect2()
	if target_ctrl != null and target_ctrl.is_visible_in_tree():
		target_rect = target_ctrl.get_global_rect()
		target_rect.position -= area_origin
	var tb_rect := Rect2()
	if floating_toolbox != null and floating_toolbox.is_visible_in_tree() and target_ctrl != floating_toolbox:
		tb_rect = floating_toolbox.get_global_rect()
		tb_rect.position -= area_origin

	if target_rect.size.x <= 0.0 or target_rect.size.y <= 0.0:
		_toolbar_edit_panel.position = Vector2(clampf(12.0, 8.0, max_x), clampf(12.0, 8.0, max_y))
		return

	var gap := 14.0
	var candidates: Array[Vector2] = [
		Vector2(target_rect.position.x + (target_rect.size.x - pop_sz.x) * 0.5, target_rect.end.y + gap),
		Vector2(target_rect.position.x + (target_rect.size.x - pop_sz.x) * 0.5, target_rect.position.y - pop_sz.y - gap),
		Vector2(target_rect.end.x + gap, target_rect.position.y),
		Vector2(target_rect.end.x + gap, target_rect.get_center().y - pop_sz.y * 0.5),
		Vector2(target_rect.position.x - pop_sz.x - gap, target_rect.position.y),
		Vector2(target_rect.position.x - pop_sz.x - gap, target_rect.get_center().y - pop_sz.y * 0.5),
		Vector2(12.0, 12.0),
		Vector2(max_x, 12.0),
		Vector2(12.0, max_y),
		Vector2(max_x, max_y)
	]
	var target_c := target_rect.get_center()
	var best_pos := Vector2(clampf(12.0, 8.0, max_x), clampf(12.0, 8.0, max_y))
	var best_score := INF
	for raw_p in candidates:
		var cp := Vector2(clampf(raw_p.x, 8.0, max_x), clampf(raw_p.y, 8.0, max_y))
		var cand := Rect2(cp, pop_sz)
		var score := InkCanvas._rect_overlap_area(cand, target_rect) * 1000.0 + InkCanvas._rect_overlap_area(cand, tb_rect) * 10.0 + cand.get_center().distance_to(target_c) * 0.01
		if score < best_score:
			best_score = score
			best_pos = cp
	_toolbar_edit_panel.position = best_pos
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
	_set_toolbar_edit_mode(true)
	_sync_popup_toolbar_edit_target()
	_rebuild_toolbar_edit_panel()
	if _toolbar_edit_panel != null and ac != null:
		var p_pnl := ac.get_popup_edit_panel(kind)
		_position_toolbar_edit_panel(p_pnl if (p_pnl != null and p_pnl.visible) else null)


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
			_tb_palette_drag_start = (ev as InputEventScreenTouch).position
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
					gl.text = "Release to remove: %s" % src_id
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
				_toolbox_drag_offset = canvas_area.get_local_mouse_position() - floating_toolbox.position
				if _grip_hold_timer != null:
					_grip_hold_timer.start()
				accept_event()
			else:
				if _grip_hold_timer != null:
					_grip_hold_timer.stop()
				_grip_pending_drag = false
				_toolbox_dragging = false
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
				_toolbox_drag_offset = canvas_area.get_local_mouse_position() - floating_toolbox.position
				accept_event()
			else:
				_toolbox_dragging = false
				accept_event()


func _move_toolbox_to(target_pos: Vector2) -> void:
	if floating_toolbox == null or canvas_area == null:
		return
	_toolbox_has_custom_pos = true
	var lp := canvas_area.get_local_mouse_position()
	var cw := canvas_area.size.x
	var ch := canvas_area.size.y
	var just_undocked := false

	if _toolbox_dock_edge != "":
		var tb_r := Rect2(floating_toolbox.position, floating_toolbox.size)
		var undock := false
		match _toolbox_dock_edge:
			"top":
				undock = lp.y > tb_r.end.y + 44.0
			"bottom":
				undock = lp.y < tb_r.position.y - 44.0
			"left":
				undock = lp.x > tb_r.end.x + 44.0
			"right":
				undock = lp.x < tb_r.position.x - 44.0
		if not undock:
			return
		_toolbox_dock_edge = ""
		_rebuild_toolbox_layout()
		var fl_sz := floating_toolbox.get_combined_minimum_size()
		_toolbox_drag_offset = fl_sz * 0.5
		target_pos = lp - _toolbox_drag_offset
		just_undocked = true

	var tb_sz := floating_toolbox.size
	if tb_sz.x <= 1.0:
		tb_sz = floating_toolbox.get_combined_minimum_size()

	var snap_edge := ""
	if not just_undocked and bool(workspace_settings.get("toolbar_docking_enabled", true)):
		var cx := target_pos.x + tb_sz.x * 0.5
		var cy := target_pos.y + tb_sz.y * 0.5
		var in_center_x := (cw > 1.0 and cx >= cw * 0.30 and cx <= cw * 0.70)
		var in_center_y := (ch > 1.0 and cy >= ch * 0.30 and cy <= ch * 0.70)
		var top_snap_limit := _get_single_tab_dock_top() + 18.0
		if in_center_x and target_pos.y <= top_snap_limit:
			snap_edge = "top"
		elif in_center_x and target_pos.y + tb_sz.y >= ch - 18.0:
			snap_edge = "bottom"
		elif in_center_y and target_pos.x <= 18.0:
			snap_edge = "left"
		elif in_center_y and target_pos.x + tb_sz.x >= cw - 18.0:
			snap_edge = "right"

	if snap_edge != "":
		_toolbox_dock_edge = snap_edge
		toolbox_vertical = (snap_edge == "left" or snap_edge == "right")
		_rebuild_toolbox_layout()
		_layout_floating_hud()
		return

	var max_x := maxf(8.0, cw - tb_sz.x - 8.0)
	var max_y := maxf(8.0, ch - tb_sz.y - 8.0)
	floating_toolbox.position = Vector2(clampf(target_pos.x, 8.0, max_x), clampf(target_pos.y, 8.0, max_y))
	_update_canvas_top_bar_offsets()
	_layout_theme_canvas_badge()


func _toggle_toolbox_orientation() -> void:
	_hide_all_popups()
	if _toolbox_dock_edge != "":
		return
	toolbox_vertical = not toolbox_vertical
	_rebuild_toolbox_layout()
	_sync_toolbar()


func _on_canvas_area_resized() -> void:
	if OS.get_name() in ["iOS", "Android"]:
		_update_safe_area_top_padding()
	var from_ui_scale := (Time.get_ticks_msec() - _ui_scale_apply_msec) < 300
	_layout_floating_hud()
	_clamp_settings_popup_size()
	if not from_ui_scale:
		_hide_all_popups()
	if tabbar_settings_popup != null and tabbar_settings_popup.visible and canvas_area != null:
		var tsz := tabbar_settings_popup.get_combined_minimum_size()
		tabbar_settings_popup.position = Vector2(clampf(tabbar_settings_popup.position.x, 8.0, maxf(8.0, canvas_area.size.x - tsz.x - 8.0)), 8.0)
	if pdf_outline_popup != null and pdf_outline_popup.visible:
		_apply_outline_popup_size(pdf_outline_popup.size)


func _update_top_menus_docking() -> void:
	if tab_panel == null or tab_bar_row == null or tab_center_box == null or canvas_area == null or top_left_menu == null or top_right_menu == null:
		return
	var single_tab := _is_single_tab_hidden()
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
	var should_dock := (needed <= bar_w + 4.0) if _top_menus_docked else (needed <= bar_w - 12.0)
	if single_tab:
		should_dock = false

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
			canvas_area.move_child(top_left_menu, mini(1, canvas_area.get_child_count() - 1))
			canvas_area.add_child(top_right_menu)
			canvas_area.move_child(top_right_menu, mini(2, canvas_area.get_child_count() - 1))
			if _top_menu_style_floating != null:
				top_left_menu.add_theme_stylebox_override("panel", _top_menu_style_floating)
				top_right_menu.add_theme_stylebox_override("panel", _top_menu_style_floating)
			tab_center_box.alignment = BoxContainer.ALIGNMENT_BEGIN
			tab_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tab_scroll.custom_minimum_size = Vector2(0, _get_tab_scroll_height())

	if _top_menus_docked:
		var max_scroll_w := maxf(40.0, bar_w - left_w - right_w - new_btn_w - 32.0)
		tab_scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tab_scroll.custom_minimum_size = Vector2(minf(strip_w + 4.0, max_scroll_w), _get_tab_scroll_height())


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


func _get_active_theme_def() -> Dictionary:
	var tid := str(workspace_settings.get("ui_theme", "midnight"))
	if not UI_THEME_DEFS.has(tid):
		tid = "midnight"
	var base: Dictionary = UI_THEME_DEFS[tid]
	var want_dark := bool(workspace_settings.get("ui_dark_mode", not bool(base.get("is_light", false))))
	var base_is_dark := not bool(base.get("is_light", false))
	if want_dark == base_is_dark or not UI_THEME_VARIANT_OVERRIDES.has(tid):
		return base
	var key := "%s:%d" % [tid, 1 if want_dark else 0]
	if _cached_theme_key == key and not _cached_theme_def.is_empty():
		return _cached_theme_def
	var merged: Dictionary = base.duplicate()
	var ov: Dictionary = UI_THEME_VARIANT_OVERRIDES[tid]
	for k in ov.keys():
		merged[k] = ov[k]
	_cached_theme_key = key
	_cached_theme_def = merged
	return merged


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
	var single := _is_single_tab_hidden()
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

	_update_single_tab_mode()
	_update_top_menus_docking()
	if floating_toolbox != null and _toolbox_root_box != null and _is_toolbox_single_line() != _last_toolbox_single_line:
		_rebuild_toolbox_layout()
	_apply_toolbox_style()

	var single_tab := _is_single_tab_hidden()
	var edge_floating := _use_floating_edge_toolbar()
	var dock_top_y := _get_single_tab_dock_top()
	var top_clearance := (10.0 + _top_safe_inset()) if single_tab else 12.0
	if not single_tab and not edge_floating and _toolbox_dock_edge == "top" and floating_toolbox != null:
		top_clearance = floating_toolbox.get_combined_minimum_size().y + 8.0

	if not _top_menus_docked:
		if top_left_menu != null:
			top_left_menu.reset_size()
			var lx := 12.0 if (single_tab or edge_floating) else ((floating_toolbox.get_combined_minimum_size().x + 8.0) if _toolbox_dock_edge == "left" and floating_toolbox != null else 12.0)
			top_left_menu.position = Vector2(lx, top_clearance)

		if top_right_menu != null:
			top_right_menu.reset_size()
			var tr_sz := top_right_menu.size
			if tr_sz.x <= 1.0:
				tr_sz = top_right_menu.get_combined_minimum_size()
			var rpad := 12.0 if (single_tab or edge_floating) else ((floating_toolbox.get_combined_minimum_size().x + 8.0) if _toolbox_dock_edge == "right" and floating_toolbox != null else 12.0)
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
				floating_toolbox.position = Vector2(cx, cy)
			elif _toolbox_dock_edge == "bottom":
				var cx := clampf((cw - tb_sz.x) * 0.5, 8.0, maxf(8.0, cw - tb_sz.x - 8.0))
				floating_toolbox.position = Vector2(cx, maxf(edge_top_y, ch - tb_sz.y - 8.0))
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
			var px := clampf(floating_toolbox.position.x, 8.0, maxf(8.0, cw - tb_sz.x - 8.0))
			var py := clampf(floating_toolbox.position.y, 8.0, maxf(8.0, ch - tb_sz.y - 8.0))
			floating_toolbox.position = Vector2(px, py)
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
			floating_toolbox.position = Vector2(cx, cy)
	_update_canvas_top_bar_offsets()
	_layout_theme_canvas_badge()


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
	_theme_canvas_badge.position = Vector2(maxf(8.0, rx), maxf(8.0, ry))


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
	tool_popup = PanelContainer.new()
	tool_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	tool_popup.visible = false
	tool_popup.add_theme_stylebox_override("panel", _make_hud_style(8, 10, 8))

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	tool_popup.add_child(pv)

	var popup_hdr := HBoxContainer.new()
	popup_hdr.add_theme_constant_override("separation", 6)
	pv.add_child(popup_hdr)

	lbl_popup_title = Label.new()
	lbl_popup_title.text = "Tool Settings"
	lbl_popup_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	popup_hdr.add_child(lbl_popup_title)

	btn_popup_save_preset_compact = Button.new()
	UiIcons.apply_button_icon(btn_popup_save_preset_compact, "star", 14.0)
	btn_popup_save_preset_compact.custom_minimum_size = Vector2(24, 24)
	btn_popup_save_preset_compact.focus_mode = Control.FOCUS_NONE
	btn_popup_save_preset_compact.tooltip_text = "Save to toolbar (right-click to expand)"
	btn_popup_save_preset_compact.visible = false
	btn_popup_save_preset_compact.pressed.connect(func():
		_save_current_tool_as_preset(true)
	)
	btn_popup_save_preset_compact.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			workspace_settings["compact_save_preset_btn"] = false
			_save_workspace()
			_sync_popup_save_preset_visibility()
			tool_popup.reset_size()
			btn_popup_save_preset_compact.accept_event()
	)
	popup_hdr.add_child(btn_popup_save_preset_compact)

	popup_group_box = VBoxContainer.new()
	popup_group_box.add_theme_constant_override("separation", 4)
	popup_group_box.visible = false
	pv.add_child(popup_group_box)

	popup_group_row = HFlowContainer.new()
	popup_group_row.add_theme_constant_override("h_separation", 4)
	popup_group_row.add_theme_constant_override("v_separation", 4)
	popup_group_box.add_child(popup_group_row)

	# Size row
	popup_size_row = HBoxContainer.new()
	popup_size_row.add_theme_constant_override("separation", 6)
	pv.add_child(popup_size_row)

	lbl_popup_size_name = Label.new()
	lbl_popup_size_name.text = "Size"
	lbl_popup_size_name.custom_minimum_size = Vector2.ZERO
	popup_size_row.add_child(lbl_popup_size_name)

	slider_popup_size = HSlider.new()
	slider_popup_size.focus_mode = Control.FOCUS_NONE
	slider_popup_size.min_value = 0.2
	slider_popup_size.max_value = 25.0
	slider_popup_size.step = 0.1
	slider_popup_size.value = 2.5
	slider_popup_size.custom_minimum_size = Vector2(150, 0)
	slider_popup_size.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider_popup_size.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider_popup_size.value_changed.connect(func(v: float):
		if _syncing_toolbar:
			return
		var c := get_active_canvas()
		if c == null:
			return
		if _popup_mode == "preset":
			var presets := _get_active_presets(c)
			if _popup_preset_idx >= 0 and _popup_preset_idx < presets.size():
				presets[_popup_preset_idx] = v
		if _get_active_preset_group(c) == "pen":
			if _popup_mode == "tool" or (_popup_mode == "preset" and _popup_preset_idx == int(_active_preset_indices.get("pen", -1))):
				c.saved_pen_preset_size = v
		_set_current_tool_size(c, v)
		lbl_popup_size_val.text = _format_size_num(v)
		c._refresh()
		_sync_toolbar()
	)
	popup_size_row.add_child(UiIcons.make_slider_step_button(slider_popup_size, -1.0))
	popup_size_row.add_child(slider_popup_size)
	popup_size_row.add_child(UiIcons.make_slider_step_button(slider_popup_size, 1.0))

	lbl_popup_size_val = Label.new()
	lbl_popup_size_val.text = "2.5"
	lbl_popup_size_val.custom_minimum_size = Vector2(38, 0)
	lbl_popup_size_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	popup_size_row.add_child(lbl_popup_size_val)
	_tool_popup_slider_rows.append(popup_size_row)

	# Smoothness row
	popup_smooth_row = HBoxContainer.new()
	popup_smooth_row.add_theme_constant_override("separation", 6)
	pv.add_child(popup_smooth_row)

	var lbl_sm_name := Label.new()
	lbl_sm_name.text = "Smooth"
	lbl_sm_name.custom_minimum_size = Vector2.ZERO
	popup_smooth_row.add_child(lbl_sm_name)

	slider_popup_smooth = HSlider.new()
	slider_popup_smooth.focus_mode = Control.FOCUS_NONE
	slider_popup_smooth.min_value = 0.0
	slider_popup_smooth.max_value = 1.0
	slider_popup_smooth.step = 0.01
	slider_popup_smooth.value = 0.2
	slider_popup_smooth.custom_minimum_size = Vector2(150, 0)
	slider_popup_smooth.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider_popup_smooth.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider_popup_smooth.value_changed.connect(func(v: float):
		if _syncing_toolbar:
			return
		var c := get_active_canvas()
		if c != null:
			c.smoothing = v
		lbl_popup_smooth_val.text = "%d%%" % roundi(v * 100.0)
	)
	popup_smooth_row.add_child(UiIcons.make_slider_step_button(slider_popup_smooth, -1.0))
	popup_smooth_row.add_child(slider_popup_smooth)
	popup_smooth_row.add_child(UiIcons.make_slider_step_button(slider_popup_smooth, 1.0))

	lbl_popup_smooth_val = Label.new()
	lbl_popup_smooth_val.text = "20%"
	lbl_popup_smooth_val.custom_minimum_size = Vector2(38, 0)
	lbl_popup_smooth_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	popup_smooth_row.add_child(lbl_popup_smooth_val)
	_tool_popup_slider_rows.append(popup_smooth_row)

	# Opacity row
	popup_opacity_row = HBoxContainer.new()
	popup_opacity_row.add_theme_constant_override("separation", 6)
	pv.add_child(popup_opacity_row)

	var lbl_op_name := Label.new()
	lbl_op_name.text = "Opacity"
	lbl_op_name.custom_minimum_size = Vector2.ZERO
	popup_opacity_row.add_child(lbl_op_name)

	slider_popup_opacity = HSlider.new()
	slider_popup_opacity.focus_mode = Control.FOCUS_NONE
	slider_popup_opacity.min_value = 0.05
	slider_popup_opacity.max_value = 1.0
	slider_popup_opacity.step = 0.02
	slider_popup_opacity.value = 0.48
	slider_popup_opacity.custom_minimum_size = Vector2(150, 0)
	slider_popup_opacity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider_popup_opacity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider_popup_opacity.value_changed.connect(func(v: float):
		if _syncing_toolbar:
			return
		var c := get_active_canvas()
		if c != null:
			if _popup_tool == InkCanvas.Tool.HULL_HIGHLIGHTER:
				c.hull_highlighter_opacity = v
			else:
				c.highlighter_opacity = v
		lbl_popup_opacity_val.text = "%d%%" % roundi(v * 100.0)
		_update_active_preset_from_canvas()
	)
	popup_opacity_row.add_child(UiIcons.make_slider_step_button(slider_popup_opacity, -1.0))
	popup_opacity_row.add_child(slider_popup_opacity)
	popup_opacity_row.add_child(UiIcons.make_slider_step_button(slider_popup_opacity, 1.0))

	lbl_popup_opacity_val = Label.new()
	lbl_popup_opacity_val.text = "48%"
	lbl_popup_opacity_val.custom_minimum_size = Vector2(38, 0)
	lbl_popup_opacity_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	popup_opacity_row.add_child(lbl_popup_opacity_val)
	_tool_popup_slider_rows.append(popup_opacity_row)

	# Eraser mode row (Partial vs Whole Stroke)
	popup_eraser_mode_row = HBoxContainer.new()
	popup_eraser_mode_row.add_theme_constant_override("separation", 6)
	popup_eraser_mode_row.visible = false
	pv.add_child(popup_eraser_mode_row)

	var lbl_em := Label.new()
	lbl_em.text = "Mode"
	lbl_em.custom_minimum_size = Vector2(56, 0)
	popup_eraser_mode_row.add_child(lbl_em)

	btn_eraser_partial = Button.new()
	btn_eraser_partial.text = "Partial"
	btn_eraser_partial.focus_mode = Control.FOCUS_NONE
	btn_eraser_partial.pressed.connect(func():
		workspace_settings["eraser_partial"] = true
		_apply_global_setting("eraser_partial", true)
		_sync_toolbar()
	)
	popup_eraser_mode_row.add_child(btn_eraser_partial)

	btn_eraser_whole = Button.new()
	btn_eraser_whole.text = "Stroke"
	btn_eraser_whole.focus_mode = Control.FOCUS_NONE
	btn_eraser_whole.pressed.connect(func():
		workspace_settings["eraser_partial"] = false
		_apply_global_setting("eraser_partial", false)
		_sync_toolbar()
	)
	popup_eraser_mode_row.add_child(btn_eraser_whole)

	chk_popup_eraser_hl = CheckButton.new()
	chk_popup_eraser_hl.text = "Erase Highlights Too"
	chk_popup_eraser_hl.focus_mode = Control.FOCUS_NONE
	chk_popup_eraser_hl.visible = false
	chk_popup_eraser_hl.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["eraser_affects_highlighters"] = on
		_apply_global_setting("eraser_affects_highlighters", on)
		_sync_toolbar()
	)
	pv.add_child(chk_popup_eraser_hl)

	popup_lasso_eraser_box = VBoxContainer.new()
	popup_lasso_eraser_box.add_theme_constant_override("separation", 6)
	popup_lasso_eraser_box.visible = false
	pv.add_child(popup_lasso_eraser_box)

	var le_mode_row := HBoxContainer.new()
	le_mode_row.add_theme_constant_override("separation", 6)
	popup_lasso_eraser_box.add_child(le_mode_row)
	var lbl_lem := Label.new()
	lbl_lem.text = "Mode"
	lbl_lem.custom_minimum_size = Vector2(56, 0)
	le_mode_row.add_child(lbl_lem)
	btn_le_partial = Button.new()
	btn_le_partial.text = "Partial"
	btn_le_partial.focus_mode = Control.FOCUS_NONE
	btn_le_partial.pressed.connect(func():
		workspace_settings["lasso_eraser_partial"] = true
		_apply_global_setting("lasso_eraser_partial", true)
		_sync_toolbar()
	)
	le_mode_row.add_child(btn_le_partial)
	btn_le_whole = Button.new()
	btn_le_whole.text = "Stroke"
	btn_le_whole.focus_mode = Control.FOCUS_NONE
	btn_le_whole.pressed.connect(func():
		workspace_settings["lasso_eraser_partial"] = false
		_apply_global_setting("lasso_eraser_partial", false)
		_sync_toolbar()
	)
	le_mode_row.add_child(btn_le_whole)

	var le_shape_row := HBoxContainer.new()
	le_shape_row.add_theme_constant_override("separation", 6)
	popup_lasso_eraser_box.add_child(le_shape_row)
	var lbl_les := Label.new()
	lbl_les.text = "Shape"
	lbl_les.custom_minimum_size = Vector2(56, 0)
	le_shape_row.add_child(lbl_les)
	btn_le_lasso = Button.new()
	UiIcons.apply_button_icon(btn_le_lasso, "lasso_eraser", 18.0)
	btn_le_lasso.custom_minimum_size = Vector2(36, 30)
	btn_le_lasso.tooltip_text = "Lasso Eraser"
	btn_le_lasso.focus_mode = Control.FOCUS_NONE
	btn_le_lasso.pressed.connect(func():
		workspace_settings["lasso_eraser_rect_mode"] = false
		_apply_global_setting("lasso_eraser_rect_mode", false)
		_sync_toolbar()
	)
	le_shape_row.add_child(btn_le_lasso)
	btn_le_rect = Button.new()
	UiIcons.apply_button_icon(btn_le_rect, "rect_eraser", 18.0)
	btn_le_rect.custom_minimum_size = Vector2(36, 30)
	btn_le_rect.tooltip_text = "Rectangular Selection Eraser"
	btn_le_rect.focus_mode = Control.FOCUS_NONE
	btn_le_rect.pressed.connect(func():
		workspace_settings["lasso_eraser_rect_mode"] = true
		_apply_global_setting("lasso_eraser_rect_mode", true)
		_sync_toolbar()
	)
	le_shape_row.add_child(btn_le_rect)

	popup_select_box = VBoxContainer.new()
	popup_select_box.add_theme_constant_override("separation", 5)
	popup_select_box.visible = false
	pv.add_child(popup_select_box)

	popup_sel_mode_row = HBoxContainer.new()
	popup_sel_mode_row.add_theme_constant_override("separation", 6)
	popup_sel_mode_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	popup_select_box.add_child(popup_sel_mode_row)
	btn_sel_mode_lasso = Button.new()
	UiIcons.apply_button_icon(btn_sel_mode_lasso, "lasso", 18.0)
	btn_sel_mode_lasso.custom_minimum_size = Vector2(36, 30)
	btn_sel_mode_lasso.tooltip_text = "Lasso Selection"
	btn_sel_mode_lasso.focus_mode = Control.FOCUS_NONE
	btn_sel_mode_lasso.pressed.connect(func(): _select_subtool("lasso"))
	popup_sel_mode_row.add_child(btn_sel_mode_lasso)

	btn_sel_mode_rect = Button.new()
	UiIcons.apply_button_icon(btn_sel_mode_rect, "select_square", 18.0)
	btn_sel_mode_rect.custom_minimum_size = Vector2(36, 30)
	btn_sel_mode_rect.tooltip_text = "Rectangle Selection"
	btn_sel_mode_rect.focus_mode = Control.FOCUS_NONE
	btn_sel_mode_rect.pressed.connect(func(): _select_subtool("rect"))
	popup_sel_mode_row.add_child(btn_sel_mode_rect)

	btn_sel_mode_vspace = Button.new()
	UiIcons.apply_button_icon(btn_sel_mode_vspace, "vertical_space", 18.0)
	btn_sel_mode_vspace.custom_minimum_size = Vector2(36, 30)
	btn_sel_mode_vspace.tooltip_text = "Insert Vertical Space (V)"
	btn_sel_mode_vspace.focus_mode = Control.FOCUS_NONE
	btn_sel_mode_vspace.pressed.connect(func(): _select_subtool("vspace"))
	popup_sel_mode_row.add_child(btn_sel_mode_vspace)

	var make_sel_chk := func(icon_name: String, label_txt: String, setting_key: String, def_on: bool) -> CheckButton:
		var chk := CheckButton.new()
		UiIcons.apply_button_icon(chk, icon_name, 16.0, label_txt)
		chk.button_pressed = bool(workspace_settings.get(setting_key, def_on))
		chk.focus_mode = Control.FOCUS_NONE
		chk.toggled.connect(func(on: bool):
			if _syncing_toolbar:
				return
			workspace_settings[setting_key] = on
			_apply_global_setting(setting_key, on)
			_sync_toolbar()
		)
		popup_select_box.add_child(chk)
		return chk

	chk_popup_select_strokes = make_sel_chk.call("pen", "Strokes", "select_strokes", true)
	chk_popup_select_hl = make_sel_chk.call("highlighter", "Highlights", "select_highlights", true)
	chk_popup_select_img = make_sel_chk.call("image", "Images", "select_images", true)
	chk_popup_select_pdf = make_sel_chk.call("file_text", "PDFs", "select_pdfs", true)

	popup_sel_tb_row = HBoxContainer.new()
	popup_sel_tb_row.add_theme_constant_override("separation", 6)
	popup_select_box.add_child(popup_sel_tb_row)
	var lbl_sel_tb := Label.new()
	lbl_sel_tb.text = "Toolbar"
	lbl_sel_tb.custom_minimum_size = Vector2(56, 0)
	popup_sel_tb_row.add_child(lbl_sel_tb)

	btn_sel_sep_rect = Button.new()
	UiIcons.apply_button_icon(btn_sel_sep_rect, "select_square", 15.0, "+")
	btn_sel_sep_rect.custom_minimum_size = Vector2(44, 26)
	btn_sel_sep_rect.focus_mode = Control.FOCUS_NONE
	btn_sel_sep_rect.tooltip_text = "Show Rectangle Selection as a separate toolbar button"
	btn_sel_sep_rect.pressed.connect(func(): _toggle_separate_selection_tool("rect"))
	popup_sel_tb_row.add_child(btn_sel_sep_rect)

	btn_sel_sep_vspace = Button.new()
	UiIcons.apply_button_icon(btn_sel_sep_vspace, "vertical_space", 15.0, "+")
	btn_sel_sep_vspace.custom_minimum_size = Vector2(44, 26)
	btn_sel_sep_vspace.focus_mode = Control.FOCUS_NONE
	btn_sel_sep_vspace.tooltip_text = "Show Vertical Space as a separate toolbar button"
	btn_sel_sep_vspace.pressed.connect(func(): _toggle_separate_selection_tool("vspace"))
	popup_sel_tb_row.add_child(btn_sel_sep_vspace)

	# Selection Highlight mode row (Lasso vs Rectangle)
	popup_hull_mode_row = HBoxContainer.new()
	popup_hull_mode_row.add_theme_constant_override("separation", 6)
	popup_hull_mode_row.visible = false
	pv.add_child(popup_hull_mode_row)

	var lbl_hm := Label.new()
	lbl_hm.text = "Mode"
	lbl_hm.custom_minimum_size = Vector2(56, 0)
	popup_hull_mode_row.add_child(lbl_hm)

	btn_hull_mode_lasso = Button.new()
	UiIcons.apply_button_icon(btn_hull_mode_lasso, "lasso_highlighter", 16.0, "Lasso")
	btn_hull_mode_lasso.focus_mode = Control.FOCUS_NONE
	btn_hull_mode_lasso.pressed.connect(func():
		workspace_settings["hull_highlighter_rect_mode"] = false
		_apply_global_setting("hull_highlighter_rect_mode", false)
		popup_size_row.visible = true
		popup_rect_hl_radius_row.visible = false
		_sync_tool_popup_slider_alignment()
		tool_popup.reset_size()
		_sync_toolbar()
	)
	popup_hull_mode_row.add_child(btn_hull_mode_lasso)

	btn_hull_mode_rect = Button.new()
	UiIcons.apply_button_icon(btn_hull_mode_rect, "shape_rect", 16.0, "Rectangle")
	btn_hull_mode_rect.focus_mode = Control.FOCUS_NONE
	btn_hull_mode_rect.pressed.connect(func():
		workspace_settings["hull_highlighter_rect_mode"] = true
		_apply_global_setting("hull_highlighter_rect_mode", true)
		popup_size_row.visible = false
		popup_rect_hl_radius_row.visible = true
		_sync_tool_popup_slider_alignment()
		tool_popup.reset_size()
		_sync_toolbar()
	)
	popup_hull_mode_row.add_child(btn_hull_mode_rect)

	# Rectangle highlight corner radius row
	popup_rect_hl_radius_row = HBoxContainer.new()
	popup_rect_hl_radius_row.add_theme_constant_override("separation", 6)
	popup_rect_hl_radius_row.visible = false
	pv.add_child(popup_rect_hl_radius_row)

	var lbl_rcr := Label.new()
	lbl_rcr.text = "Corners"
	lbl_rcr.custom_minimum_size = Vector2.ZERO
	popup_rect_hl_radius_row.add_child(lbl_rcr)

	slider_popup_rect_hl_radius = HSlider.new()
	slider_popup_rect_hl_radius.focus_mode = Control.FOCUS_NONE
	slider_popup_rect_hl_radius.min_value = 0.0
	slider_popup_rect_hl_radius.max_value = 200.0
	slider_popup_rect_hl_radius.step = 1.0
	slider_popup_rect_hl_radius.value = 0.0
	slider_popup_rect_hl_radius.custom_minimum_size = Vector2(150, 0)
	slider_popup_rect_hl_radius.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider_popup_rect_hl_radius.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider_popup_rect_hl_radius.value_changed.connect(func(v: float):
		if _syncing_toolbar:
			return
		workspace_settings["rect_highlight_corner_radius"] = v
		_apply_global_setting("rect_highlight_corner_radius", v)
		lbl_popup_rect_hl_radius_val.text = "%d" % roundi(v)
		_sync_toolbar()
	)
	popup_rect_hl_radius_row.add_child(UiIcons.make_slider_step_button(slider_popup_rect_hl_radius, -1.0))
	popup_rect_hl_radius_row.add_child(slider_popup_rect_hl_radius)
	popup_rect_hl_radius_row.add_child(UiIcons.make_slider_step_button(slider_popup_rect_hl_radius, 1.0))

	lbl_popup_rect_hl_radius_val = Label.new()
	lbl_popup_rect_hl_radius_val.text = "0"
	lbl_popup_rect_hl_radius_val.custom_minimum_size = Vector2(38, 0)
	lbl_popup_rect_hl_radius_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	popup_rect_hl_radius_row.add_child(lbl_popup_rect_hl_radius_val)
	_tool_popup_slider_rows.append(popup_rect_hl_radius_row)

	# Xournal++-style Fill Mode section (shared by Pen & Shape popups)
	popup_fill_box = VBoxContainer.new()
	popup_fill_box.add_theme_constant_override("separation", 4)
	popup_fill_box.visible = false
	pv.add_child(popup_fill_box)

	chk_popup_fill = CheckButton.new()
	chk_popup_fill.text = "Fill Shape"
	chk_popup_fill.focus_mode = Control.FOCUS_NONE
	chk_popup_fill.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		var key := "pen_fill_enabled" if _popup_tool == InkCanvas.Tool.PEN else "shape_fill_enabled"
		workspace_settings[key] = on
		_apply_global_setting(key, on)
		popup_fill_opacity_row.visible = on
		_sync_tool_popup_slider_alignment()
		tool_popup.reset_size()
		_sync_toolbar()
	)
	popup_fill_box.add_child(chk_popup_fill)

	popup_fill_opacity_row = HBoxContainer.new()
	popup_fill_opacity_row.add_theme_constant_override("separation", 6)
	popup_fill_opacity_row.visible = false
	popup_fill_box.add_child(popup_fill_opacity_row)

	var lbl_fop := Label.new()
	lbl_fop.text = "Fill Op"
	lbl_fop.custom_minimum_size = Vector2.ZERO
	popup_fill_opacity_row.add_child(lbl_fop)

	slider_popup_fill_opacity = HSlider.new()
	slider_popup_fill_opacity.focus_mode = Control.FOCUS_NONE
	slider_popup_fill_opacity.min_value = 0.05
	slider_popup_fill_opacity.max_value = 1.0
	slider_popup_fill_opacity.step = 0.05
	slider_popup_fill_opacity.value = 0.35
	slider_popup_fill_opacity.custom_minimum_size = Vector2(150, 0)
	slider_popup_fill_opacity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider_popup_fill_opacity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider_popup_fill_opacity.value_changed.connect(func(v: float):
		if _syncing_toolbar:
			return
		workspace_settings["fill_opacity"] = v
		_apply_global_setting("fill_opacity", v)
		lbl_popup_fill_opacity_val.text = "%d%%" % roundi(v * 100.0)
		_update_active_preset_from_canvas()
	)
	popup_fill_opacity_row.add_child(UiIcons.make_slider_step_button(slider_popup_fill_opacity, -1.0))
	popup_fill_opacity_row.add_child(slider_popup_fill_opacity)
	popup_fill_opacity_row.add_child(UiIcons.make_slider_step_button(slider_popup_fill_opacity, 1.0))

	lbl_popup_fill_opacity_val = Label.new()
	lbl_popup_fill_opacity_val.text = "35%"
	lbl_popup_fill_opacity_val.custom_minimum_size = Vector2(38, 0)
	lbl_popup_fill_opacity_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	popup_fill_opacity_row.add_child(lbl_popup_fill_opacity_val)
	_tool_popup_slider_rows.append(popup_fill_opacity_row)

	# Pen Settings section (basic visible by default + Advanced collapsible dropdown; excludes dashed & cursor)
	popup_pen_box = VBoxContainer.new()
	popup_pen_box.add_theme_constant_override("separation", 4)
	popup_pen_box.visible = false
	pv.add_child(popup_pen_box)

	chk_popup_pressure = CheckButton.new()
	chk_popup_pressure.text = "Pen Pressure Sensitivity"
	chk_popup_pressure.focus_mode = Control.FOCUS_NONE
	chk_popup_pressure.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["use_pressure"] = on
		_apply_global_setting("use_pressure", on)
		_sync_toolbar()
	)
	popup_pen_box.add_child(chk_popup_pressure)

	chk_popup_hold_shape = CheckButton.new()
	chk_popup_hold_shape.text = "Hold-to-Shape Recognition"
	chk_popup_hold_shape.focus_mode = Control.FOCUS_NONE
	chk_popup_hold_shape.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["hold_shape_enabled"] = on
		_apply_global_setting("hold_shape_enabled", on)
		_sync_toolbar()
	)
	popup_pen_box.add_child(chk_popup_hold_shape)

	btn_popup_pen_adv = Button.new()
	btn_popup_pen_adv.text = "▸ Advanced Pen Settings"
	btn_popup_pen_adv.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn_popup_pen_adv.focus_mode = Control.FOCUS_NONE
	popup_pen_box.add_child(btn_popup_pen_adv)

	popup_pen_adv_scroll = ScrollContainer.new()
	popup_pen_adv_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	popup_pen_adv_scroll.custom_minimum_size = Vector2(280, 0)
	popup_pen_adv_scroll.visible = false
	popup_pen_box.add_child(popup_pen_adv_scroll)

	popup_pen_adv_box = VBoxContainer.new()
	popup_pen_adv_box.add_theme_constant_override("separation", 4)
	popup_pen_adv_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	popup_pen_adv_scroll.add_child(popup_pen_adv_box)

	btn_popup_pen_adv.pressed.connect(func():
		popup_pen_adv_scroll.visible = not popup_pen_adv_scroll.visible
		btn_popup_pen_adv.text = ("▾ Advanced Pen Settings" if popup_pen_adv_scroll.visible else "▸ Advanced Pen Settings")
		_sync_tool_popup_slider_alignment()
		_fit_pen_adv_scroll_height()
		tool_popup.reset_size()
		if _popup_anchor_btn != null:
			_position_popup_near(tool_popup, _popup_anchor_btn)
	)

	var pr_minp := _add_labeled_slider(popup_pen_adv_box, "Min Pressure", 0.05, 0.9, 0.05, 0.3, func(v: float):
		workspace_settings["min_pressure_scale"] = v
		_apply_global_setting("min_pressure_scale", v)
		lbl_popup_min_pressure_val.text = "%d%%" % roundi(v * 100.0)
		_sync_toolbar()
	)
	slider_popup_min_pressure = pr_minp["slider"]
	lbl_popup_min_pressure_val = pr_minp["val"]
	_tool_popup_slider_rows.append(pr_minp["row"])

	var ppc_row := HBoxContainer.new()
	ppc_row.add_theme_constant_override("separation", 6)
	popup_pen_adv_box.add_child(ppc_row)
	var lbl_ppc := Label.new()
	lbl_ppc.text = "Press. Curve"
	lbl_ppc.custom_minimum_size = Vector2(86, 0)
	ppc_row.add_child(lbl_ppc)
	opt_popup_pressure_curve = OptionButton.new()
	opt_popup_pressure_curve.focus_mode = Control.FOCUS_NONE
	opt_popup_pressure_curve.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(PenDynamics.PRESSURE_CURVE_NAMES.size()):
		opt_popup_pressure_curve.add_item(PenDynamics.PRESSURE_CURVE_NAMES[i], i)
	_set_option_item_tooltips(opt_popup_pressure_curve, PenDynamics.PRESSURE_CURVE_DESCS)
	opt_popup_pressure_curve.item_selected.connect(func(idx: int):
		if _syncing_toolbar:
			return
		workspace_settings["pressure_curve_mode"] = idx
		_apply_global_setting("pressure_curve_mode", idx)
		if lbl_popup_pressure_curve_desc != null:
			lbl_popup_pressure_curve_desc.text = PenDynamics.get_pressure_curve_description(idx)
		_fit_pen_adv_scroll_height()
		tool_popup.reset_size()
		_sync_toolbar()
	)
	ppc_row.add_child(opt_popup_pressure_curve)

	lbl_popup_pressure_curve_desc = _add_popup_desc_label(popup_pen_adv_box, PenDynamics.get_pressure_curve_description(PenDynamics.PressureCurve.BALANCED))

	var pwm_row := HBoxContainer.new()
	pwm_row.add_theme_constant_override("separation", 6)
	popup_pen_adv_box.add_child(pwm_row)
	var lbl_pwm := Label.new()
	lbl_pwm.text = "Width Mode"
	lbl_pwm.custom_minimum_size = Vector2(86, 0)
	pwm_row.add_child(lbl_pwm)
	opt_popup_width_mode = OptionButton.new()
	opt_popup_width_mode.focus_mode = Control.FOCUS_NONE
	opt_popup_width_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(PenDynamics.MODE_NAMES.size()):
		opt_popup_width_mode.add_item(PenDynamics.MODE_NAMES[i], i)
	_set_option_item_tooltips(opt_popup_width_mode, PenDynamics.MODE_DESCS)
	opt_popup_width_mode.item_selected.connect(func(idx: int):
		if _syncing_toolbar:
			return
		workspace_settings["width_dynamics_mode"] = idx
		_apply_global_setting("width_dynamics_mode", idx)
		if lbl_popup_width_mode_desc != null:
			lbl_popup_width_mode_desc.text = PenDynamics.get_description(idx)
		_fit_pen_adv_scroll_height()
		tool_popup.reset_size()
		_sync_toolbar()
	)
	pwm_row.add_child(opt_popup_width_mode)

	lbl_popup_width_mode_desc = _add_popup_desc_label(popup_pen_adv_box, PenDynamics.get_description(PenDynamics.Mode.PRESSURE_LINEAR))

	var pr_ws := _add_labeled_slider(popup_pen_adv_box, "Width Str.", 0.0, 1.0, 0.05, 1.0, func(v: float):
		workspace_settings["width_dynamics_strength"] = v
		_apply_global_setting("width_dynamics_strength", v)
		lbl_popup_width_strength_val.text = "%d%%" % roundi(v * 100.0)
		_sync_toolbar()
	)
	slider_popup_width_strength = pr_ws["slider"]
	lbl_popup_width_strength_val = pr_ws["val"]
	_tool_popup_slider_rows.append(pr_ws["row"])

	var pr_na := _add_labeled_slider(popup_pen_adv_box, "Nib Angle", 0.0, 180.0, 5.0, 45.0, func(v: float):
		workspace_settings["nib_angle_deg"] = v
		_apply_global_setting("nib_angle_deg", v)
		lbl_popup_nib_angle_val.text = "%d°" % roundi(v)
		_sync_toolbar()
	)
	slider_popup_nib_angle = pr_na["slider"]
	lbl_popup_nib_angle_val = pr_na["val"]
	_tool_popup_slider_rows.append(pr_na["row"])

	var ptm_row := HBoxContainer.new()
	ptm_row.add_theme_constant_override("separation", 6)
	popup_pen_adv_box.add_child(ptm_row)
	var lbl_ptm := Label.new()
	lbl_ptm.text = "Tip Taper"
	lbl_ptm.custom_minimum_size = Vector2(86, 0)
	ptm_row.add_child(lbl_ptm)
	opt_popup_taper_mode = OptionButton.new()
	opt_popup_taper_mode.focus_mode = Control.FOCUS_NONE
	opt_popup_taper_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(PenDynamics.TAPER_MODE_NAMES.size()):
		opt_popup_taper_mode.add_item(PenDynamics.TAPER_MODE_NAMES[i], i)
	_set_option_item_tooltips(opt_popup_taper_mode, PenDynamics.TAPER_MODE_DESCS)
	opt_popup_taper_mode.item_selected.connect(func(idx: int):
		if _syncing_toolbar:
			return
		workspace_settings["stroke_taper_mode"] = idx
		_apply_global_setting("stroke_taper_mode", idx)
		if lbl_popup_taper_mode_desc != null:
			lbl_popup_taper_mode_desc.text = PenDynamics.get_taper_description(idx)
		_fit_pen_adv_scroll_height()
		tool_popup.reset_size()
		_sync_toolbar()
	)
	ptm_row.add_child(opt_popup_taper_mode)

	lbl_popup_taper_mode_desc = _add_popup_desc_label(popup_pen_adv_box, PenDynamics.get_taper_description(PenDynamics.TaperMode.NONE))

	var pr_ts := _add_labeled_slider(popup_pen_adv_box, "Taper Str.", 0.0, 1.0, 0.05, 0.5, func(v: float):
		workspace_settings["stroke_taper_strength"] = v
		_apply_global_setting("stroke_taper_strength", v)
		lbl_popup_taper_strength_val.text = "%d%%" % roundi(v * 100.0)
		_sync_toolbar()
	)
	slider_popup_taper_strength = pr_ts["slider"]
	lbl_popup_taper_strength_val = pr_ts["val"]
	_tool_popup_slider_rows.append(pr_ts["row"])

	var psa_row := HBoxContainer.new()
	psa_row.add_theme_constant_override("separation", 6)
	popup_pen_adv_box.add_child(psa_row)
	var lbl_psa := Label.new()
	lbl_psa.text = "Smooth Algo"
	lbl_psa.custom_minimum_size = Vector2(86, 0)
	psa_row.add_child(lbl_psa)
	opt_popup_smooth_algo = OptionButton.new()
	opt_popup_smooth_algo.focus_mode = Control.FOCUS_NONE
	opt_popup_smooth_algo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(StrokeSmoother.ALGO_NAMES.size()):
		opt_popup_smooth_algo.add_item(StrokeSmoother.ALGO_NAMES[i], i)
	_set_option_item_tooltips(opt_popup_smooth_algo, StrokeSmoother.ALGO_DESCS)
	opt_popup_smooth_algo.item_selected.connect(func(idx: int):
		if _syncing_toolbar:
			return
		workspace_settings["smoothing_algorithm"] = idx
		_apply_global_setting("smoothing_algorithm", idx)
		if lbl_popup_smooth_algo_desc != null:
			lbl_popup_smooth_algo_desc.text = StrokeSmoother.get_description(idx)
		_fit_pen_adv_scroll_height()
		tool_popup.reset_size()
		_sync_toolbar()
	)
	psa_row.add_child(opt_popup_smooth_algo)

	lbl_popup_smooth_algo_desc = _add_popup_desc_label(popup_pen_adv_box, StrokeSmoother.get_description(StrokeSmoother.Algorithm.ONE_EURO))

	chk_popup_end_catchup = CheckButton.new()
	chk_popup_end_catchup.text = "Stroke End Catch-Up"
	chk_popup_end_catchup.focus_mode = Control.FOCUS_NONE
	chk_popup_end_catchup.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["stroke_end_catchup"] = on
		_apply_global_setting("stroke_end_catchup", on)
		_sync_toolbar()
	)
	popup_pen_adv_box.add_child(chk_popup_end_catchup)
	_add_popup_desc_label(popup_pen_adv_box, "Bridges smoothing lag on release with a curved tail so strokes don't stop short.")

	var pr_hd := _add_labeled_slider(popup_pen_adv_box, "Hold Delay", 0.15, 1.2, 0.05, 0.45, func(v: float):
		workspace_settings["hold_shape_delay"] = v
		_apply_global_setting("hold_shape_delay", v)
		lbl_popup_hold_delay_val.text = "%.2fs" % v
		_sync_toolbar()
	)
	slider_popup_hold_delay = pr_hd["slider"]
	lbl_popup_hold_delay_val = pr_hd["val"]
	_tool_popup_slider_rows.append(pr_hd["row"])

	# Shape mode row (Line / Rect / Circle / Triangle / Curve)
	popup_shape_row = HBoxContainer.new()
	popup_shape_row.add_theme_constant_override("separation", 4)
	popup_shape_row.visible = false
	pv.add_child(popup_shape_row)

	var lbl_sh := Label.new()
	lbl_sh.text = "Shape"
	lbl_sh.custom_minimum_size = Vector2(56, 0)
	popup_shape_row.add_child(lbl_sh)

	shape_mode_buttons.clear()
	for m_key in SHAPE_MODE_ORDER:
		var sb := Button.new()
		UiIcons.apply_button_icon(sb, str(SHAPE_MODE_ICONS[m_key]), 18.0)
		sb.tooltip_text = str(SHAPE_MODE_NAMES[m_key])
		sb.focus_mode = Control.FOCUS_NONE
		sb.custom_minimum_size = Vector2(32, 30)
		var mode_k: String = m_key
		sb.pressed.connect(func():
			var slots := _get_shape_slot_modes()
			var slot_i := clampi(_active_shape_slot, 0, slots.size() - 1)
			var prev_mode := str(slots[slot_i])
			var c := get_active_canvas()
			var changed := (mode_k != prev_mode) or (c != null and c.line_shape_mode != mode_k)
			slots[slot_i] = mode_k
			workspace_settings["shape_slot_modes"] = slots
			if c != null:
				c.line_shape_mode = mode_k
				c.current_tool = InkCanvas.Tool.LINE
				c._clear_selection()
				c._refresh()
			_save_workspace()
			if changed:
				_hide_all_popups()
				_sync_toolbar()
				return
			lbl_popup_title.text = "%s Settings" % str(SHAPE_MODE_NAMES[mode_k])
			if popup_arrow_box != null:
				popup_arrow_box.visible = (mode_k == "arrow")
			if popup_shape_corner_row != null:
				popup_shape_corner_row.visible = (mode_k == "rect" or mode_k == "triangle")
			if popup_coords_box != null:
				popup_coords_box.visible = (mode_k == "coords")
			if popup_grid_box != null:
				popup_grid_box.visible = (mode_k == "grid")
			if popup_fill_box != null:
				popup_fill_box.visible = (mode_k != "coords")
			if popup_fill_opacity_row != null and c != null:
				popup_fill_opacity_row.visible = (mode_k != "coords" and c.shape_fill_enabled)
			_sync_tool_popup_slider_alignment()
			tool_popup.reset_size()
			_sync_toolbar()
		)
		popup_shape_row.add_child(sb)
		shape_mode_buttons.append(sb)

	# Arrow head size & style controls (visible when Arrow shape is active)
	popup_arrow_box = VBoxContainer.new()
	popup_arrow_box.add_theme_constant_override("separation", 4)
	popup_arrow_box.visible = false
	pv.add_child(popup_arrow_box)

	var ahs_row := HBoxContainer.new()
	ahs_row.add_theme_constant_override("separation", 6)
	popup_arrow_box.add_child(ahs_row)

	var lbl_ahs := Label.new()
	lbl_ahs.text = "Head"
	lbl_ahs.custom_minimum_size = Vector2.ZERO
	ahs_row.add_child(lbl_ahs)

	slider_popup_arrow_head_size = HSlider.new()
	slider_popup_arrow_head_size.focus_mode = Control.FOCUS_NONE
	slider_popup_arrow_head_size.min_value = 0.4
	slider_popup_arrow_head_size.max_value = 2.5
	slider_popup_arrow_head_size.step = 0.1
	slider_popup_arrow_head_size.value = 1.0
	slider_popup_arrow_head_size.custom_minimum_size = Vector2(150, 0)
	slider_popup_arrow_head_size.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider_popup_arrow_head_size.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider_popup_arrow_head_size.value_changed.connect(func(v: float):
		if _syncing_toolbar:
			return
		workspace_settings["arrow_head_scale"] = v
		_apply_global_setting("arrow_head_scale", v)
		lbl_popup_arrow_head_size_val.text = "%.1fx" % v
	)
	ahs_row.add_child(UiIcons.make_slider_step_button(slider_popup_arrow_head_size, -1.0))
	ahs_row.add_child(slider_popup_arrow_head_size)
	ahs_row.add_child(UiIcons.make_slider_step_button(slider_popup_arrow_head_size, 1.0))

	lbl_popup_arrow_head_size_val = Label.new()
	lbl_popup_arrow_head_size_val.text = "1.0x"
	lbl_popup_arrow_head_size_val.custom_minimum_size = Vector2(38, 0)
	lbl_popup_arrow_head_size_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ahs_row.add_child(lbl_popup_arrow_head_size_val)
	_tool_popup_slider_rows.append(ahs_row)

	var ahst_row := HBoxContainer.new()
	ahst_row.add_theme_constant_override("separation", 4)
	popup_arrow_box.add_child(ahst_row)

	var lbl_ahst := Label.new()
	lbl_ahst.text = "Style"
	lbl_ahst.custom_minimum_size = Vector2(56, 0)
	ahst_row.add_child(lbl_ahst)

	popup_arrow_style_buttons.clear()
	for st_id in InkCanvas.ARROW_STYLE_ORDER:
		var ab := Button.new()
		UiIcons.apply_button_icon(ab, str(InkCanvas.ARROW_STYLE_ICONS[st_id]), 18.0)
		ab.tooltip_text = str(InkCanvas.ARROW_STYLE_TOOLTIPS[st_id])
		ab.focus_mode = Control.FOCUS_NONE
		ab.custom_minimum_size = Vector2(34, 30)
		var sid: int = st_id
		ab.pressed.connect(func():
			workspace_settings["arrow_head_style"] = sid
			_apply_global_setting("arrow_head_style", sid)
			_sync_toolbar()
		)
		ahst_row.add_child(ab)
		popup_arrow_style_buttons.append(ab)

	# Shape corner radius row (visible for Rectangle & Triangle)
	popup_shape_corner_row = HBoxContainer.new()
	popup_shape_corner_row.add_theme_constant_override("separation", 6)
	popup_shape_corner_row.visible = false
	pv.add_child(popup_shape_corner_row)

	var lbl_scr := Label.new()
	lbl_scr.text = "Corners"
	lbl_scr.custom_minimum_size = Vector2.ZERO
	popup_shape_corner_row.add_child(lbl_scr)

	slider_popup_shape_corner = HSlider.new()
	slider_popup_shape_corner.focus_mode = Control.FOCUS_NONE
	slider_popup_shape_corner.min_value = 0.0
	slider_popup_shape_corner.max_value = 200.0
	slider_popup_shape_corner.step = 1.0
	slider_popup_shape_corner.value = 0.0
	slider_popup_shape_corner.custom_minimum_size = Vector2(150, 0)
	slider_popup_shape_corner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider_popup_shape_corner.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider_popup_shape_corner.value_changed.connect(func(v: float):
		if _syncing_toolbar:
			return
		workspace_settings["shape_corner_radius"] = v
		_apply_global_setting("shape_corner_radius", v)
		lbl_popup_shape_corner_val.text = "%d" % roundi(v)
		_sync_toolbar()
	)
	popup_shape_corner_row.add_child(UiIcons.make_slider_step_button(slider_popup_shape_corner, -1.0))
	popup_shape_corner_row.add_child(slider_popup_shape_corner)
	popup_shape_corner_row.add_child(UiIcons.make_slider_step_button(slider_popup_shape_corner, 1.0))

	lbl_popup_shape_corner_val = Label.new()
	lbl_popup_shape_corner_val.text = "0"
	lbl_popup_shape_corner_val.custom_minimum_size = Vector2(38, 0)
	lbl_popup_shape_corner_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	popup_shape_corner_row.add_child(lbl_popup_shape_corner_val)
	_tool_popup_slider_rows.append(popup_shape_corner_row)

	# Coordinate system settings (visible when Coordinate System shape is active)
	popup_coords_box = VBoxContainer.new()
	popup_coords_box.add_theme_constant_override("separation", 4)
	popup_coords_box.visible = false
	pv.add_child(popup_coords_box)

	var pcm_row := HBoxContainer.new()
	pcm_row.add_theme_constant_override("separation", 4)
	popup_coords_box.add_child(pcm_row)
	var lbl_pcm := Label.new()
	lbl_pcm.text = "Axes"
	lbl_pcm.custom_minimum_size = Vector2(56, 0)
	pcm_row.add_child(lbl_pcm)
	popup_coord_mode_buttons.clear()
	for ci in range(4):
		var cb := Button.new()
		UiIcons.apply_button_icon(cb, InkCanvas.COORD_MODE_ICONS[ci], 17.0)
		cb.tooltip_text = InkCanvas.COORD_MODE_TOOLTIPS[ci]
		cb.focus_mode = Control.FOCUS_NONE
		cb.custom_minimum_size = Vector2(34, 28)
		var mode_i: int = ci
		cb.pressed.connect(func():
			workspace_settings["coord_axes_mode"] = mode_i
			_apply_global_setting("coord_axes_mode", mode_i)
			_sync_toolbar()
		)
		pcm_row.add_child(cb)
		popup_coord_mode_buttons.append(cb)

	# Square Grid shape settings (visible when Grid shape is active)
	popup_grid_box = VBoxContainer.new()
	popup_grid_box.add_theme_constant_override("separation", 4)
	popup_grid_box.visible = false
	pv.add_child(popup_grid_box)

	var pgr_r := _add_labeled_slider(popup_grid_box, "Rows", 1.0, 24.0, 1.0, 4.0, func(v: float):
		var rv := clampi(roundi(v), 1, 24)
		workspace_settings["grid_shape_rows"] = rv
		_apply_global_setting("grid_shape_rows", rv)
		lbl_popup_grid_rows_val.text = str(rv)
		_sync_toolbar()
	)
	slider_popup_grid_rows = pgr_r["slider"]
	lbl_popup_grid_rows_val = pgr_r["val"]
	_tool_popup_slider_rows.append(pgr_r["row"])

	var pgc_r := _add_labeled_slider(popup_grid_box, "Cols", 1.0, 24.0, 1.0, 4.0, func(v: float):
		var cv := clampi(roundi(v), 1, 24)
		workspace_settings["grid_shape_cols"] = cv
		_apply_global_setting("grid_shape_cols", cv)
		lbl_popup_grid_cols_val.text = str(cv)
		_sync_toolbar()
	)
	slider_popup_grid_cols = pgc_r["slider"]
	lbl_popup_grid_cols_val = pgc_r["val"]
	_tool_popup_slider_rows.append(pgc_r["row"])

	popup_save_preset_row = HBoxContainer.new()
	popup_save_preset_row.add_theme_constant_override("separation", 4)
	pv.add_child(popup_save_preset_row)

	btn_popup_save_preset = Button.new()
	UiIcons.apply_button_icon(btn_popup_save_preset, "star", 14.0, "Save to toolbar")
	btn_popup_save_preset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_popup_save_preset.focus_mode = Control.FOCUS_NONE
	btn_popup_save_preset.add_theme_font_size_override("font_size", 11)
	btn_popup_save_preset.tooltip_text = "Pin this tool & its current settings as its own button in the toolbar"
	btn_popup_save_preset.pressed.connect(func():
		_save_current_tool_as_preset(true)
	)
	popup_save_preset_row.add_child(btn_popup_save_preset)

	btn_popup_hide_save_preset = Button.new()
	UiIcons.apply_button_icon(btn_popup_hide_save_preset, "close", 12.0)
	btn_popup_hide_save_preset.custom_minimum_size = Vector2(24, 24)
	btn_popup_hide_save_preset.focus_mode = Control.FOCUS_NONE
	btn_popup_hide_save_preset.tooltip_text = "Collapse to star icon in top-right"
	btn_popup_hide_save_preset.pressed.connect(func():
		workspace_settings["compact_save_preset_btn"] = true
		_save_workspace()
		_sync_popup_save_preset_visibility()
		tool_popup.reset_size()
	)
	popup_save_preset_row.add_child(btn_popup_hide_save_preset)

	btn_popup_delete_preset = Button.new()
	UiIcons.apply_button_icon(btn_popup_delete_preset, "trash", 14.0, "Remove Preset Tool")
	btn_popup_delete_preset.focus_mode = Control.FOCUS_NONE
	btn_popup_delete_preset.add_theme_font_size_override("font_size", 11)
	btn_popup_delete_preset.tooltip_text = "Delete this custom preset tool from the toolbar"
	btn_popup_delete_preset.visible = false
	btn_popup_delete_preset.pressed.connect(func():
		if not _active_tool_preset_id.is_empty():
			var del_id := _active_tool_preset_id
			_hide_all_popups()
			_delete_tool_preset(del_id)
	)
	pv.add_child(btn_popup_delete_preset)

	var pca_row := HBoxContainer.new()
	pca_row.add_theme_constant_override("separation", 4)
	popup_coords_box.add_child(pca_row)
	var lbl_pca := Label.new()
	lbl_pca.text = "Arrows"
	lbl_pca.custom_minimum_size = Vector2(56, 0)
	pca_row.add_child(lbl_pca)
	popup_coord_arrow_buttons.clear()
	var pca_labels := ["None", "+", "±"]
	for ai in range(3):
		var ab := Button.new()
		ab.text = pca_labels[ai]
		ab.focus_mode = Control.FOCUS_NONE
		ab.custom_minimum_size = Vector2(44, 26)
		var arr_i: int = ai
		ab.pressed.connect(func():
			workspace_settings["coord_arrows"] = arr_i
			_apply_global_setting("coord_arrows", arr_i)
			_sync_toolbar()
		)
		pca_row.add_child(ab)
		popup_coord_arrow_buttons.append(ab)

	var pct_row := HBoxContainer.new()
	pct_row.add_theme_constant_override("separation", 8)
	popup_coords_box.add_child(pct_row)
	chk_popup_coord_ticks = CheckButton.new()
	chk_popup_coord_ticks.text = "Ticks"
	chk_popup_coord_ticks.focus_mode = Control.FOCUS_NONE
	chk_popup_coord_ticks.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["coord_ticks"] = on
		_apply_global_setting("coord_ticks", on)
		_sync_toolbar()
	)
	pct_row.add_child(chk_popup_coord_ticks)

	chk_popup_coord_grid = CheckButton.new()
	chk_popup_coord_grid.text = "Grid"
	chk_popup_coord_grid.focus_mode = Control.FOCUS_NONE
	chk_popup_coord_grid.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["coord_grid"] = on
		_apply_global_setting("coord_grid", on)
		_sync_toolbar()
	)
	pct_row.add_child(chk_popup_coord_grid)

	var pcs_row := HBoxContainer.new()
	pcs_row.add_theme_constant_override("separation", 6)
	popup_coords_box.add_child(pcs_row)
	var lbl_pcs := Label.new()
	lbl_pcs.text = "Step"
	lbl_pcs.custom_minimum_size = Vector2.ZERO
	pcs_row.add_child(lbl_pcs)
	slider_popup_coord_step = HSlider.new()
	slider_popup_coord_step.focus_mode = Control.FOCUS_NONE
	slider_popup_coord_step.min_value = 12.0
	slider_popup_coord_step.max_value = 120.0
	slider_popup_coord_step.step = 2.0
	slider_popup_coord_step.value = 32.0
	slider_popup_coord_step.custom_minimum_size = Vector2(110, 0)
	slider_popup_coord_step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider_popup_coord_step.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider_popup_coord_step.value_changed.connect(func(v: float):
		if _syncing_toolbar:
			return
		workspace_settings["coord_tick_step"] = v
		_apply_global_setting("coord_tick_step", v)
		lbl_popup_coord_step_val.text = "%d" % roundi(v)
	)
	pcs_row.add_child(UiIcons.make_slider_step_button(slider_popup_coord_step, -1.0))
	pcs_row.add_child(slider_popup_coord_step)
	pcs_row.add_child(UiIcons.make_slider_step_button(slider_popup_coord_step, 1.0))
	lbl_popup_coord_step_val = Label.new()
	lbl_popup_coord_step_val.text = "32"
	lbl_popup_coord_step_val.custom_minimum_size = Vector2(38, 0)
	lbl_popup_coord_step_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pcs_row.add_child(lbl_popup_coord_step_val)
	_tool_popup_slider_rows.append(pcs_row)
	var btn_match_grid := Button.new()
	btn_match_grid.text = "Grid"
	btn_match_grid.tooltip_text = "Match tick spacing to current paper grid spacing"
	btn_match_grid.focus_mode = Control.FOCUS_NONE
	btn_match_grid.custom_minimum_size = Vector2(40, 24)
	btn_match_grid.pressed.connect(func():
		var c := get_active_canvas()
		if c == null:
			return
		var gstep := clampf(roundf(c.grid_spacing / 2.0) * 2.0, 12.0, 120.0)
		workspace_settings["coord_tick_step"] = gstep
		_apply_global_setting("coord_tick_step", gstep)
		_sync_toolbar()
	)
	pcs_row.add_child(btn_match_grid)

	# Toolbar shape slot count (+/- for adding/removing shape buttons on toolbar, min 1)
	popup_shape_slots_row = HBoxContainer.new()
	popup_shape_slots_row.add_theme_constant_override("separation", 6)
	popup_shape_slots_row.visible = false
	pv.add_child(popup_shape_slots_row)

	var lbl_sh_tb := Label.new()
	lbl_sh_tb.text = "Toolbar"
	lbl_sh_tb.custom_minimum_size = Vector2(56, 0)
	popup_shape_slots_row.add_child(lbl_sh_tb)

	btn_shape_slot_rem = Button.new()
	UiIcons.apply_button_icon(btn_shape_slot_rem, "minus", 14.0)
	btn_shape_slot_rem.tooltip_text = "Remove a shape button from toolbar"
	btn_shape_slot_rem.focus_mode = Control.FOCUS_NONE
	btn_shape_slot_rem.custom_minimum_size = Vector2(28, 26)
	btn_shape_slot_rem.pressed.connect(func():
		var slots := _get_shape_slot_modes()
		if slots.size() <= 1:
			return
		var rem_idx := clampi(_active_shape_slot, 0, slots.size() - 1)
		slots.remove_at(rem_idx)
		workspace_settings["shape_slot_modes"] = slots
		var items_r := _get_toolbar_items()
		var rm_tag := "shape:%d" % rem_idx
		items_r.erase(rm_tag)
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
		_sync_toolbar()
		_save_workspace()
	)
	popup_shape_slots_row.add_child(btn_shape_slot_rem)

	lbl_shape_slot_count = Label.new()
	lbl_shape_slot_count.text = "1"
	lbl_shape_slot_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_shape_slot_count.custom_minimum_size = Vector2(36, 0)
	popup_shape_slots_row.add_child(lbl_shape_slot_count)

	btn_shape_slot_add = Button.new()
	UiIcons.apply_button_icon(btn_shape_slot_add, "plus", 14.0)
	btn_shape_slot_add.tooltip_text = "Add another shape button to toolbar"
	btn_shape_slot_add.focus_mode = Control.FOCUS_NONE
	btn_shape_slot_add.custom_minimum_size = Vector2(28, 26)
	btn_shape_slot_add.pressed.connect(func():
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
		_sync_toolbar()
		_save_workspace()
	)
	popup_shape_slots_row.add_child(btn_shape_slot_add)

	popup_preset_actions_row = HBoxContainer.new()
	popup_preset_actions_row.add_theme_constant_override("separation", 5)
	popup_preset_actions_row.visible = false
	pv.add_child(popup_preset_actions_row)

	btn_preset_remove = Button.new()
	btn_preset_remove.text = "Remove"
	btn_preset_remove.focus_mode = Control.FOCUS_NONE
	btn_preset_remove.add_theme_font_size_override("font_size", 11)
	btn_preset_remove.custom_minimum_size = Vector2(0, 24)
	btn_preset_remove.modulate = Color(1.0, 0.55, 0.55)
	btn_preset_remove.pressed.connect(_on_size_preset_remove_pressed)
	popup_preset_actions_row.add_child(btn_preset_remove)

	btn_add_size_preset = Button.new()
	UiIcons.apply_button_icon(btn_add_size_preset, "plus", 12.0, "New")
	btn_add_size_preset.focus_mode = Control.FOCUS_NONE
	btn_add_size_preset.add_theme_font_size_override("font_size", 11)
	btn_add_size_preset.custom_minimum_size = Vector2(0, 24)
	btn_add_size_preset.tooltip_text = "Add New Size Preset"
	btn_add_size_preset.pressed.connect(_on_add_size_preset_pressed)
	popup_preset_actions_row.add_child(btn_add_size_preset)

	var p_sp := Control.new()
	p_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	popup_preset_actions_row.add_child(p_sp)

	btn_preset_done = Button.new()
	btn_preset_done.text = "Done"
	btn_preset_done.focus_mode = Control.FOCUS_NONE
	btn_preset_done.add_theme_font_size_override("font_size", 11)
	btn_preset_done.custom_minimum_size = Vector2(0, 24)
	btn_preset_done.pressed.connect(func():
		_hide_all_popups()
		_save_workspace()
	)
	popup_preset_actions_row.add_child(btn_preset_done)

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

	var b_pdf := Button.new()
	UiIcons.apply_button_icon(b_pdf, "file_text", 16.0, "Insert PDF...")
	b_pdf.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_pdf.focus_mode = Control.FOCUS_NONE
	b_pdf.pressed.connect(func():
		_hide_all_popups()
		_on_insert_pdf_into_active_note_pressed()
	)
	iv.add_child(b_pdf)

	var b_any := Button.new()
	UiIcons.apply_button_icon(b_any, "paperclip", 16.0, "Insert File (.pdf/.np/Image)...")
	b_any.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_any.focus_mode = Control.FOCUS_NONE
	b_any.pressed.connect(func():
		_hide_all_popups()
		_open_insert_file_dialog()
	)
	iv.add_child(b_any)

	iv.add_child(HSeparator.new())

	var b_stamps := Button.new()
	UiIcons.apply_button_icon(b_stamps, "star", 16.0, "Stamps (Vector / Image)...")
	b_stamps.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_stamps.focus_mode = Control.FOCUS_NONE
	b_stamps.pressed.connect(func():
		_open_stamp_popup()
	)
	iv.add_child(b_stamps)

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
	btn_color_remove.add_theme_font_size_override("font_size", 11)
	btn_color_remove.custom_minimum_size = Vector2(0, 24)
	btn_color_remove.modulate = Color(1.0, 0.55, 0.55)
	btn_color_remove.pressed.connect(_on_color_popup_remove)
	btn_row.add_child(btn_color_remove)

	btn_add_color = Button.new()
	UiIcons.apply_button_icon(btn_add_color, "plus", 12.0, "New")
	btn_add_color.focus_mode = Control.FOCUS_NONE
	btn_add_color.add_theme_font_size_override("font_size", 11)
	btn_add_color.custom_minimum_size = Vector2(0, 24)
	btn_add_color.tooltip_text = "Add New Color Preset"
	btn_add_color.pressed.connect(_on_add_color_pressed)
	btn_row.add_child(btn_add_color)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_row.add_child(spacer)

	btn_color_confirm = Button.new()
	btn_color_confirm.text = "Add Color"
	btn_color_confirm.focus_mode = Control.FOCUS_NONE
	btn_color_confirm.add_theme_font_size_override("font_size", 11)
	btn_color_confirm.custom_minimum_size = Vector2(0, 24)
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
			_color_bar_hold_pos = (ev as InputEventScreenTouch).position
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


func _save_custom_color_palette(pal_name: String, cols: Array[Color]) -> Dictionary:
	if cols.is_empty():
		return {}
	var existing := _get_custom_color_palettes()
	var clean_name := pal_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Custom %d" % (existing.size() + 1)
	var hex_arr: Array[String] = []
	for c in cols:
		hex_arr.append(c.to_html(false))
	var entry := {"name": clean_name, "colors": hex_arr}
	existing.append(entry)
	var out_arr: Array = []
	for e in existing:
		out_arr.append(e)
	workspace_settings["custom_color_palettes"] = out_arr
	_save_workspace()
	return entry


func _rename_custom_color_palette(idx: int, new_name: String) -> void:
	var existing := _get_custom_color_palettes()
	if idx < 0 or idx >= existing.size():
		return
	var clean := new_name.strip_edges()
	if clean.is_empty():
		return
	existing[idx]["name"] = clean
	var out_arr: Array = []
	for e in existing:
		out_arr.append(e)
	workspace_settings["custom_color_palettes"] = out_arr
	_save_workspace()


func _delete_custom_color_palette(idx: int) -> void:
	var existing := _get_custom_color_palettes()
	if idx < 0 or idx >= existing.size():
		return
	existing.remove_at(idx)
	var out_arr: Array = []
	for e in existing:
		out_arr.append(e)
	workspace_settings["custom_color_palettes"] = out_arr
	_save_workspace()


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
			c.color_index = clampi(c.color_index, 0, max_idx)
			c.highlighter_color_index = clampi(c.highlighter_color_index, 0, max_idx)
	_sync_palette_to_canvases()
	_rebuild_color_buttons(true)
	_sync_toolbar()
	_save_workspace()


func _apply_color_palette(cols: Array[Color]) -> void:
	_apply_color_palette_keep_popups(cols)
	_hide_all_popups()


func _palette_matches_current(hex_arr: Array) -> bool:
	if hex_arr.size() != palette_colors.size():
		return false
	for i in range(hex_arr.size()):
		var tc := Color.html(str(hex_arr[i]))
		if not tc.is_equal_approx(palette_colors[i]):
			return false
	return true


func _setup_color_palette_popup() -> void:
	color_palette_popup = PanelContainer.new()
	color_palette_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	color_palette_popup.visible = false
	color_palette_popup.add_theme_stylebox_override("panel", _make_hud_style(10, 10, 10))

	var root_v := VBoxContainer.new()
	root_v.custom_minimum_size = Vector2(304, 0)
	root_v.add_theme_constant_override("separation", 6)
	color_palette_popup.add_child(root_v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	root_v.add_child(hdr)
	var title := Label.new()
	title.text = "Color Palettes"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 12)
	hdr.add_child(title)
	var b_cls := Button.new()
	b_cls.text = "×"
	b_cls.flat = true
	b_cls.focus_mode = Control.FOCUS_NONE
	b_cls.custom_minimum_size = Vector2(22, 22)
	b_cls.pressed.connect(func(): _hide_all_popups())
	hdr.add_child(b_cls)

	_color_palette_scroll = ScrollContainer.new()
	_color_palette_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_color_palette_scroll.custom_minimum_size = Vector2(304, 0)
	root_v.add_child(_color_palette_scroll)

	_color_palette_list = VBoxContainer.new()
	_color_palette_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_color_palette_list.add_theme_constant_override("separation", 4)
	_color_palette_scroll.add_child(_color_palette_list)

	var ftr := HBoxContainer.new()
	ftr.add_theme_constant_override("separation", 5)
	root_v.add_child(ftr)

	var b_save_cur := Button.new()
	b_save_cur.text = "Save Current"
	b_save_cur.focus_mode = Control.FOCUS_NONE
	b_save_cur.add_theme_font_size_override("font_size", 11)
	b_save_cur.custom_minimum_size = Vector2(0, 24)
	b_save_cur.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_save_cur.pressed.connect(func():
		_save_custom_color_palette("", palette_colors)
		_rebuild_color_palette_list()
	)
	ftr.add_child(b_save_cur)

	var b_new_pal := Button.new()
	UiIcons.apply_button_icon(b_new_pal, "plus", 12.0, "New Palette")
	b_new_pal.focus_mode = Control.FOCUS_NONE
	b_new_pal.add_theme_font_size_override("font_size", 11)
	b_new_pal.custom_minimum_size = Vector2(0, 24)
	b_new_pal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_new_pal.pressed.connect(func():
		if _pal_creator_box.visible:
			_pal_creator_box.visible = false
		else:
			_pal_creator_colors = [Color("111827"), Color("3b82f6"), Color("e11d48"), Color("10b981")]
			_pal_creator_selected_idx = 0
			_pal_creator_name.text = ""
			_pal_creator_box.visible = true
			_rebuild_pal_creator_swatches()
		_fit_color_palette_popup()
	)
	ftr.add_child(b_new_pal)

	_pal_creator_box = VBoxContainer.new()
	_pal_creator_box.visible = false
	_pal_creator_box.add_theme_constant_override("separation", 5)
	root_v.add_child(_pal_creator_box)
	_pal_creator_box.add_child(HSeparator.new())

	_pal_creator_name = LineEdit.new()
	_pal_creator_name.placeholder_text = "Palette name..."
	_pal_creator_name.add_theme_font_size_override("font_size", 11)
	_pal_creator_box.add_child(_pal_creator_name)

	var sw_bar := HBoxContainer.new()
	sw_bar.add_theme_constant_override("separation", 4)
	_pal_creator_box.add_child(sw_bar)

	_pal_creator_swatches_row = HBoxContainer.new()
	_pal_creator_swatches_row.add_theme_constant_override("separation", 4)
	_pal_creator_swatches_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sw_bar.add_child(_pal_creator_swatches_row)

	var b_sw_add := Button.new()
	b_sw_add.text = "+"
	b_sw_add.focus_mode = Control.FOCUS_NONE
	b_sw_add.add_theme_font_size_override("font_size", 11)
	b_sw_add.custom_minimum_size = Vector2(22, 22)
	b_sw_add.tooltip_text = "Add swatch"
	b_sw_add.pressed.connect(func():
		if _pal_creator_colors.size() >= 10:
			return
		var adapt := _should_adapt_color_popup()
		var base_c := _pal_creator_picker.color
		_pal_creator_colors.append(InkCanvas.dark_unadapt_color(base_c) if adapt else base_c)
		_pal_creator_selected_idx = _pal_creator_colors.size() - 1
		_rebuild_pal_creator_swatches()
	)
	sw_bar.add_child(b_sw_add)

	var b_sw_rem := Button.new()
	b_sw_rem.text = "-"
	b_sw_rem.focus_mode = Control.FOCUS_NONE
	b_sw_rem.add_theme_font_size_override("font_size", 11)
	b_sw_rem.custom_minimum_size = Vector2(22, 22)
	b_sw_rem.tooltip_text = "Remove selected swatch"
	b_sw_rem.pressed.connect(func():
		if _pal_creator_colors.size() <= 1:
			return
		_pal_creator_colors.remove_at(clampi(_pal_creator_selected_idx, 0, _pal_creator_colors.size() - 1))
		_pal_creator_selected_idx = clampi(_pal_creator_selected_idx, 0, _pal_creator_colors.size() - 1)
		_rebuild_pal_creator_swatches()
	)
	sw_bar.add_child(b_sw_rem)

	_pal_creator_picker = ColorPicker.new()
	UiIcons.configure_simple_color_picker(_pal_creator_picker, 148, 104, 16)
	_pal_creator_picker.color_changed.connect(func(new_col: Color):
		if _pal_creator_syncing or _pal_creator_colors.is_empty():
			return
		var idx := clampi(_pal_creator_selected_idx, 0, _pal_creator_colors.size() - 1)
		var adapt := _should_adapt_color_popup()
		_pal_creator_colors[idx] = InkCanvas.dark_unadapt_color(new_col) if adapt else new_col
		_rebuild_pal_creator_swatches(false)
	)
	_pal_creator_box.add_child(_pal_creator_picker)

	var cr_btns := HBoxContainer.new()
	cr_btns.add_theme_constant_override("separation", 5)
	_pal_creator_box.add_child(cr_btns)
	var b_cr_cancel := Button.new()
	b_cr_cancel.text = "Cancel"
	b_cr_cancel.focus_mode = Control.FOCUS_NONE
	b_cr_cancel.add_theme_font_size_override("font_size", 11)
	b_cr_cancel.custom_minimum_size = Vector2(0, 24)
	b_cr_cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_cr_cancel.pressed.connect(func():
		_pal_creator_box.visible = false
		_fit_color_palette_popup()
	)
	cr_btns.add_child(b_cr_cancel)
	var b_cr_save := Button.new()
	b_cr_save.text = "Create & Use"
	b_cr_save.focus_mode = Control.FOCUS_NONE
	b_cr_save.add_theme_font_size_override("font_size", 11)
	b_cr_save.custom_minimum_size = Vector2(0, 24)
	b_cr_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_cr_save.pressed.connect(func():
		_save_custom_color_palette(_pal_creator_name.text, _pal_creator_colors)
		_apply_color_palette(_pal_creator_colors)
	)
	cr_btns.add_child(b_cr_save)

	canvas_area.add_child(color_palette_popup)


func _rebuild_pal_creator_swatches(sync_picker: bool = true) -> void:
	if _pal_creator_swatches_row == null:
		return
	for ch in _pal_creator_swatches_row.get_children():
		_pal_creator_swatches_row.remove_child(ch)
		ch.queue_free()
	var pal := _get_active_theme_def()
	var btn_rad := int(pal.get("btn_radius", 6))
	var border_col: Color = pal.get("border", Color(1, 1, 1, 0.14))
	var adapt := _should_adapt_color_popup()
	for i in range(_pal_creator_colors.size()):
		var disp_c := InkCanvas.dark_adapt_color(_pal_creator_colors[i]) if adapt else _pal_creator_colors[i]
		var sb := Button.new()
		sb.focus_mode = Control.FOCUS_NONE
		sb.custom_minimum_size = Vector2(20, 20)
		var st := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 8 if btn_rad > 0 else 1, 1.0 if btn_rad > 0 else 0.0)
		st.bg_color = Color(disp_c.r, disp_c.g, disp_c.b, 1.0)
		st.set_corner_radius_all(mini(btn_rad, 6))
		st.set_border_width_all(1)
		st.border_color = border_col
		sb.add_theme_stylebox_override("normal", st)
		sb.add_theme_stylebox_override("hover", st)
		sb.add_theme_stylebox_override("pressed", st)
		if i == _pal_creator_selected_idx:
			sb.icon = UiIcons.make_swatch_check_icon(st.bg_color, 13.0)
			sb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var ci := i
		sb.pressed.connect(func():
			_pal_creator_selected_idx = ci
			_rebuild_pal_creator_swatches(true)
		)
		_pal_creator_swatches_row.add_child(sb)
	if sync_picker and _pal_creator_picker != null and not _pal_creator_colors.is_empty():
		var sel_i := clampi(_pal_creator_selected_idx, 0, _pal_creator_colors.size() - 1)
		var sel_disp := InkCanvas.dark_adapt_color(_pal_creator_colors[sel_i]) if adapt else _pal_creator_colors[sel_i]
		_pal_creator_syncing = true
		_pal_creator_picker.color = Color(sel_disp.r, sel_disp.g, sel_disp.b, 1.0)
		_pal_creator_syncing = false


func _make_palette_row(pal_name: String, hex_arr: Array, custom_idx: int) -> Control:
	var pal_def := _get_active_theme_def()
	var acc: Color = pal_def.get("accent", Color(0.3, 0.6, 1.0))
	var btn_rad := int(pal_def.get("btn_radius", 6))
	var border_col: Color = pal_def.get("border", Color(1, 1, 1, 0.14))
	var adapt := _should_adapt_color_popup()
	var is_active := _palette_matches_current(hex_arr)

	var outer := HBoxContainer.new()
	outer.add_theme_constant_override("separation", 4)

	var row_btn := Button.new()
	row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_btn.focus_mode = Control.FOCUS_NONE
	row_btn.custom_minimum_size = Vector2(0, 30)
	var rs := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 8 if btn_rad > 0 else 1, 1.0 if btn_rad > 0 else 0.0)
	rs.set_corner_radius_all(btn_rad)
	rs.set_border_width_all(1)
	rs.content_margin_left = 7
	rs.content_margin_right = 7
	rs.content_margin_top = 4
	rs.content_margin_bottom = 4
	if is_active:
		rs.bg_color = Color(acc.r, acc.g, acc.b, 0.24)
		rs.border_color = acc
	else:
		rs.bg_color = Color(1, 1, 1, 0.04)
		rs.border_color = Color(border_col.r, border_col.g, border_col.b, 0.35)
	row_btn.add_theme_stylebox_override("normal", rs)
	var rs_hov := rs.duplicate() as StyleBoxFlat
	rs_hov.bg_color = Color(acc.r, acc.g, acc.b, 0.32 if is_active else 0.15)
	rs_hov.border_color = acc if is_active else border_col
	row_btn.add_theme_stylebox_override("hover", rs_hov)
	row_btn.add_theme_stylebox_override("pressed", rs_hov)

	var inner := HBoxContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 7
	inner.offset_right = -7
	inner.add_theme_constant_override("separation", 4)
	row_btn.add_child(inner)

	var n_lbl := Label.new()
	n_lbl.text = pal_name
	n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n_lbl.add_theme_font_size_override("font_size", 11)
	n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(n_lbl)

	var sw_row := HBoxContainer.new()
	sw_row.add_theme_constant_override("separation", 2)
	sw_row.alignment = BoxContainer.ALIGNMENT_END
	sw_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(sw_row)
	var chip_sz := 10 if hex_arr.size() >= 8 else (11 if hex_arr.size() == 7 else 13)
	for hx in hex_arr:
		var raw_c := Color.html(str(hx))
		var disp_c := InkCanvas.dark_adapt_color(raw_c) if adapt else raw_c
		var chip := Panel.new()
		chip.custom_minimum_size = Vector2(chip_sz, chip_sz)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cs := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 8 if btn_rad > 0 else 1, 1.0 if btn_rad > 0 else 0.0)
		cs.bg_color = Color(disp_c.r, disp_c.g, disp_c.b, 1.0)
		cs.set_corner_radius_all(mini(btn_rad, 4))
		cs.set_border_width_all(1)
		cs.border_color = border_col
		chip.add_theme_stylebox_override("panel", cs)
		sw_row.add_child(chip)

	var cols_cap: Array[Color] = []
	for hx in hex_arr:
		cols_cap.append(Color.html(str(hx)))
	if custom_idx >= 0 and _pal_renaming_idx == custom_idx:
		var le := LineEdit.new()
		le.text = pal_name
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		le.custom_minimum_size = Vector2(0, 28)
		le.add_theme_font_size_override("font_size", 11)
		var ci_r := custom_idx
		var commit_rn := func():
			_rename_custom_color_palette(ci_r, le.text)
			_pal_renaming_idx = -1
			_rebuild_color_palette_list()
		le.text_submitted.connect(func(_t: String): commit_rn.call())
		outer.add_child(le)
		var b_ok := Button.new()
		b_ok.text = "✓"
		b_ok.focus_mode = Control.FOCUS_NONE
		b_ok.custom_minimum_size = Vector2(24, 24)
		b_ok.tooltip_text = "Save name"
		b_ok.pressed.connect(commit_rn)
		outer.add_child(b_ok)
		var b_cn := Button.new()
		b_cn.text = "×"
		b_cn.flat = true
		b_cn.focus_mode = Control.FOCUS_NONE
		b_cn.custom_minimum_size = Vector2(22, 24)
		b_cn.tooltip_text = "Cancel rename"
		b_cn.pressed.connect(func():
			_pal_renaming_idx = -1
			_rebuild_color_palette_list()
		)
		outer.add_child(b_cn)
		le.call_deferred("grab_focus")
		le.call_deferred("select_all")
		return outer

	row_btn.pressed.connect(func():
		if Time.get_ticks_msec() <= _pal_suppress_click_until_msec:
			return
		_apply_color_palette(cols_cap)
	)
	outer.add_child(row_btn)

	if custom_idx >= 0:
		var ci := custom_idx
		var b_ren := Button.new()
		UiIcons.apply_button_icon(b_ren, "pen", 11.0)
		b_ren.flat = true
		b_ren.focus_mode = Control.FOCUS_NONE
		b_ren.custom_minimum_size = Vector2(22, 24)
		b_ren.tooltip_text = "Rename custom palette"
		b_ren.pressed.connect(func():
			if Time.get_ticks_msec() <= _pal_suppress_click_until_msec:
				return
			_pal_renaming_idx = ci
			_rebuild_color_palette_list()
		)
		outer.add_child(b_ren)

		var b_del := Button.new()
		b_del.text = "×"
		b_del.flat = true
		b_del.focus_mode = Control.FOCUS_NONE
		b_del.modulate = Color(1.0, 0.55, 0.55)
		b_del.custom_minimum_size = Vector2(22, 24)
		b_del.tooltip_text = "Delete custom palette"
		b_del.pressed.connect(func():
			if Time.get_ticks_msec() <= _pal_suppress_click_until_msec:
				return
			if _pal_renaming_idx == ci:
				_pal_renaming_idx = -1
			_delete_custom_color_palette(ci)
			_rebuild_color_palette_list()
		)
		outer.add_child(b_del)
	return outer


func _rebuild_color_palette_list() -> void:
	if _color_palette_list == null:
		return
	for ch in _color_palette_list.get_children():
		_color_palette_list.remove_child(ch)
		ch.queue_free()
	for p in PRESET_COLOR_PALETTES:
		_color_palette_list.add_child(_make_palette_row(str(p.get("name", "Palette")), p.get("colors", []), -1))
	var custom_list := _get_custom_color_palettes()
	if not custom_list.is_empty():
		var c_lbl := Label.new()
		c_lbl.text = "Custom"
		c_lbl.add_theme_font_size_override("font_size", 10)
		c_lbl.modulate = Color(1, 1, 1, 0.65)
		_color_palette_list.add_child(c_lbl)
		for ci in range(custom_list.size()):
			var cp: Dictionary = custom_list[ci]
			_color_palette_list.add_child(_make_palette_row(str(cp.get("name", "Custom")), cp.get("colors", []), ci))
	_fit_color_palette_popup()


func _fit_color_palette_popup() -> void:
	if color_palette_popup == null or _color_palette_scroll == null or _color_palette_list == null:
		return
	var ch := _color_palette_list.get_combined_minimum_size().y + 4.0
	_color_palette_scroll.custom_minimum_size = Vector2(252.0, minf(ch, 250.0))
	color_palette_popup.reset_size()
	if color_palette_popup.visible and _color_bar_hold_anchor != null and is_instance_valid(_color_bar_hold_anchor):
		_position_popup_near(color_palette_popup, _color_bar_hold_anchor)


func _open_color_palette_popup(anchor: Control = null) -> void:
	if color_palette_popup == null:
		_setup_color_palette_popup()
		_style_lazy_popup(color_palette_popup)
	if color_palette_popup == null:
		return
	_hide_all_popups()
	var use_anchor: Control = anchor
	if use_anchor == null or not is_instance_valid(use_anchor):
		if not color_buttons.is_empty():
			use_anchor = color_buttons[0]
		else:
			use_anchor = floating_toolbox
	_color_bar_hold_anchor = use_anchor
	if _pal_creator_box != null:
		_pal_creator_box.visible = false
	_rebuild_color_palette_list()
	color_palette_popup.visible = true
	_fit_color_palette_popup()
	if use_anchor != null:
		_position_popup_near(color_palette_popup, use_anchor)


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
		lbl_color_popup_title.text = "Edit Color Preset"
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
	lbl_color_popup_title.text = "Add Color Preset"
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
		target_global = c.text_editor.get_global_rect()
	elif c._has_selection():
		var sr := c._get_selection_screen_rect()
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
	var s := HSlider.new()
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
		if active_c._is_editing_text() or not active_c.selected_strokes.is_empty() or not active_c.selected_texts.is_empty():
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
		elif c.color_index > rm_idx:
			c.color_index -= 1
		if c.highlighter_color_index == rm_idx:
			c.highlighter_color_index = maxi(0, rm_idx - 1)
		elif c.highlighter_color_index > rm_idx:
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

func _make_settings_dropdown(parent: VBoxContainer, title: String, start_open: bool = false) -> VBoxContainer:
	var wrapper := VBoxContainer.new()
	wrapper.add_theme_constant_override("separation", 4)
	parent.add_child(wrapper)

	var header := Button.new()
	header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.focus_mode = Control.FOCUS_NONE
	var h_style := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	h_style.bg_color = Color(1, 1, 1, 0.08)
	h_style.corner_radius_top_left = 6
	h_style.corner_radius_top_right = 6
	h_style.corner_radius_bottom_left = 6
	h_style.corner_radius_bottom_right = 6
	h_style.content_margin_left = 8
	h_style.content_margin_right = 8
	h_style.content_margin_top = 4
	h_style.content_margin_bottom = 4
	header.add_theme_stylebox_override("normal", h_style)
	header.add_theme_stylebox_override("hover", h_style)
	header.add_theme_stylebox_override("pressed", h_style)
	UiIcons.apply_button_icon(header, "chevron_down" if start_open else "chevron_right", 14.0, title)
	wrapper.add_child(header)

	var margin := MarginContainer.new()
	margin.visible = start_open
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 4)
	margin.add_theme_constant_override("margin_top", 2)
	margin.add_theme_constant_override("margin_bottom", 4)
	wrapper.add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	margin.add_child(content)

	var entry := {"wrapper": wrapper, "header": header, "header_style": h_style, "margin": margin, "title": title, "content": content}
	_dropdown_sections.append(entry)

	header.pressed.connect(func():
		var next_open := not margin.visible
		margin.visible = next_open
		UiIcons.apply_button_icon(header, "chevron_down" if next_open else "chevron_right", 14.0, title)
		call_deferred("_clamp_settings_popup_size")
	)
	return content


func _add_setting_hint(parent: VBoxContainer, txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 10)
	l.modulate = Color(1.0, 1.0, 1.0, 0.58)
	parent.add_child(l)
	return l


func _add_popup_desc_label(parent: VBoxContainer, txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(240, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 10)
	l.modulate = Color(1.0, 1.0, 1.0, 0.65)
	parent.add_child(l)
	return l


func _set_option_item_tooltips(opt: OptionButton, descs: Array[String]) -> void:
	if opt == null:
		return
	var pop := opt.get_popup()
	if pop == null:
		return
	for i in range(mini(opt.item_count, descs.size())):
		pop.set_item_tooltip(i, descs[i])


func _fit_pen_adv_scroll_height() -> void:
	if popup_pen_adv_scroll == null or popup_pen_adv_box == null:
		return
	if not popup_pen_adv_scroll.visible:
		popup_pen_adv_scroll.custom_minimum_size.y = 0.0
		return
	var max_h := maxf(180.0, canvas_area.size.y * 0.48) if canvas_area != null else 320.0
	var content_h := popup_pen_adv_box.get_combined_minimum_size().y + 4.0
	popup_pen_adv_scroll.custom_minimum_size.y = minf(content_h, max_h)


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

	var sld := HSlider.new()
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


func _setup_settings_popup() -> void:
	settings_popup = PanelContainer.new()
	settings_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_popup.visible = false
	settings_popup.add_theme_stylebox_override("panel", _make_hud_style(10, 10, 10))

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	settings_popup.add_child(outer)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 6)
	outer.add_child(title_row)

	var title := Label.new()
	title.text = "Settings"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)

	_settings_charm_box = HBoxContainer.new()
	_settings_charm_box.add_theme_constant_override("separation", 3)
	_settings_charm_box.visible = false
	title_row.add_child(_settings_charm_box)

	_settings_accent_bar = TextureRect.new()
	_settings_accent_bar.custom_minimum_size = Vector2(0, 4)
	_settings_accent_bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_settings_accent_bar.stretch_mode = TextureRect.STRETCH_SCALE
	_settings_accent_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_accent_bar.visible = false
	outer.add_child(_settings_accent_bar)

	var b_export_pdf := Button.new()
	UiIcons.apply_button_icon(b_export_pdf, "export_pdf", 16.0, "Export Note as PDF...")
	b_export_pdf.focus_mode = Control.FOCUS_NONE
	b_export_pdf.pressed.connect(_open_export_pdf_popup)
	outer.add_child(b_export_pdf)

	_settings_scroll = ScrollContainer.new()
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_settings_scroll.custom_minimum_size = Vector2(310, 260)
	outer.add_child(_settings_scroll)

	_settings_root_vbox = VBoxContainer.new()
	_settings_root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_root_vbox.add_theme_constant_override("separation", 6)
	_settings_scroll.add_child(_settings_root_vbox)

	# 1. Paper & Grid
	var sec_paper := _make_settings_dropdown(_settings_root_vbox, "Paper & Grid", true)

	chk_dark_mode = CheckButton.new()
	chk_dark_mode.text = "Dark Mode (Invert Paper, Ink & PDFs)"
	chk_dark_mode.focus_mode = Control.FOCUS_NONE
	chk_dark_mode.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["dark_mode"] = on
		_apply_global_setting("dark_mode", on)
		_sync_toolbar()
	)
	sec_paper.add_child(chk_dark_mode)

	chk_dark_mode_invert_images = CheckButton.new()
	chk_dark_mode_invert_images.text = "Darken Non-PDF Images"
	chk_dark_mode_invert_images.focus_mode = Control.FOCUS_NONE
	chk_dark_mode_invert_images.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["dark_mode_invert_images"] = on
		_apply_global_setting("dark_mode_invert_images", on)
	)
	sec_paper.add_child(chk_dark_mode_invert_images)

	var grid_row := HBoxContainer.new()
	grid_row.add_theme_constant_override("separation", 4)
	sec_paper.add_child(grid_row)
	var pattern_names := ["Blank", "Dots", "Lines", "Grid"]
	grid_type_buttons.clear()
	for i in range(4):
		var gb := Button.new()
		gb.text = pattern_names[i]
		gb.focus_mode = Control.FOCUS_NONE
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var g_idx := i
		gb.pressed.connect(func():
			var c := get_active_canvas()
			if c != null:
				c.grid_type = g_idx as InkCanvas.GridType
				c._refresh()
			workspace_settings["grid_type"] = g_idx
			_sync_toolbar()
		)
		grid_row.add_child(gb)
		grid_type_buttons.append(gb)

	var paper_row := HBoxContainer.new()
	paper_row.add_theme_constant_override("separation", 5)
	sec_paper.add_child(paper_row)
	var lbl_pc := Label.new()
	lbl_pc.text = "Paper"
	lbl_pc.custom_minimum_size = Vector2(54, 0)
	paper_row.add_child(lbl_pc)
	var paper_presets := [
		["Cream", Color(0.98, 0.97, 0.94)],
		["White", Color(1.0, 1.0, 1.0)],
		["Gray", Color(0.90, 0.91, 0.93)],
		["Dark", Color(0.14, 0.16, 0.20)],
		["Night", Color(0.06, 0.07, 0.09)]
	]
	for pp in paper_presets:
		var pb := Button.new()
		pb.focus_mode = Control.FOCUS_NONE
		pb.custom_minimum_size = Vector2(22, 22)
		pb.tooltip_text = pp[0]
		var ps := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		ps.bg_color = pp[1]
		ps.corner_radius_top_left = 4
		ps.corner_radius_top_right = 4
		ps.corner_radius_bottom_left = 4
		ps.corner_radius_bottom_right = 4
		ps.border_width_left = 1
		ps.border_width_top = 1
		ps.border_width_right = 1
		ps.border_width_bottom = 1
		ps.border_color = Color(1, 1, 1, 0.35)
		pb.add_theme_stylebox_override("normal", ps)
		pb.add_theme_stylebox_override("hover", ps)
		pb.add_theme_stylebox_override("pressed", ps)
		var pcol: Color = pp[1]
		pb.pressed.connect(func():
			var c := get_active_canvas()
			if c != null:
				c.paper_color = pcol
				c._refresh()
			workspace_settings["paper_color"] = pcol.to_html(false)
			_sync_toolbar()
		)
		paper_row.add_child(pb)

	picker_paper_color = ColorPickerButton.new()
	picker_paper_color.focus_mode = Control.FOCUS_NONE
	picker_paper_color.edit_alpha = false
	picker_paper_color.custom_minimum_size = Vector2(36, 22)
	UiIcons.configure_simple_color_picker(picker_paper_color.get_picker(), 156, 130, 18)
	picker_paper_color.color_changed.connect(func(col: Color):
		if _syncing_toolbar:
			return
		var c := get_active_canvas()
		if c != null:
			c.paper_color = col
			c._refresh()
		workspace_settings["paper_color"] = col.to_html(false)
	)
	paper_row.add_child(picker_paper_color)

	var gcol_row := HBoxContainer.new()
	gcol_row.add_theme_constant_override("separation", 8)
	sec_paper.add_child(gcol_row)
	var lbl_gc := Label.new()
	lbl_gc.text = "Grid Color"
	lbl_gc.custom_minimum_size = Vector2(96, 0)
	gcol_row.add_child(lbl_gc)
	picker_grid_color = ColorPickerButton.new()
	picker_grid_color.focus_mode = Control.FOCUS_NONE
	picker_grid_color.edit_alpha = false
	picker_grid_color.custom_minimum_size = Vector2(48, 22)
	UiIcons.configure_simple_color_picker(picker_grid_color.get_picker(), 156, 130, 18)
	picker_grid_color.color_changed.connect(func(col: Color):
		if _syncing_toolbar:
			return
		var c := get_active_canvas()
		if c != null:
			c.grid_color = Color(col.r, col.g, col.b, c.grid_color.a)
			workspace_settings["grid_color"] = c.grid_color.to_html(true)
			c._refresh()
	)
	gcol_row.add_child(picker_grid_color)

	var r_gop := _add_labeled_slider(sec_paper, "Opacity", 0.05, 1.0, 0.05, 0.45, func(v: float):
		var c := get_active_canvas()
		if c != null:
			c.grid_color.a = v
			workspace_settings["grid_color"] = c.grid_color.to_html(true)
			c._refresh()
		lbl_grid_opacity_val.text = "%d%%" % roundi(v * 100.0)
	)
	slider_grid_opacity = r_gop["slider"]
	lbl_grid_opacity_val = r_gop["val"]

	var r_gden := _add_labeled_slider(sec_paper, "Density", 0.6, 4.0, 0.1, 2.0, func(v: float):
		var sp := clampf(64.0 / maxf(0.1, v), 10.0, 120.0)
		var c := get_active_canvas()
		if c != null:
			c.grid_spacing = sp
			c._refresh()
		workspace_settings["grid_spacing"] = sp
		lbl_grid_density_val.text = "%.1fx" % v
	)
	slider_grid_density = r_gden["slider"]
	lbl_grid_density_val = r_gden["val"]

	var r_gthk := _add_labeled_slider(sec_paper, "Line Weight", 0.5, 3.0, 0.1, 1.0, func(v: float):
		var c := get_active_canvas()
		if c != null:
			c.grid_line_scale = v
			c._refresh()
		workspace_settings["grid_line_scale"] = v
		lbl_grid_thickness_val.text = "%.1fx" % v
	)
	slider_grid_thickness = r_gthk["slider"]
	lbl_grid_thickness_val = r_gthk["val"]

	var pg_row := HBoxContainer.new()
	pg_row.add_theme_constant_override("separation", 4)
	sec_paper.add_child(pg_row)
	var lbl_pg := Label.new()
	lbl_pg.text = "Page Guides"
	lbl_pg.custom_minimum_size = Vector2(96, 0)
	pg_row.add_child(lbl_pg)
	page_guide_buttons.clear()
	for gi in range(3):
		var gb := Button.new()
		gb.text = ["Off", "A4", "Letter"][gi]
		gb.focus_mode = Control.FOCUS_NONE
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var g_val: int = gi
		gb.pressed.connect(func():
			workspace_settings["page_guide_mode"] = g_val
			_apply_global_setting("page_guide_mode", g_val)
			_sync_toolbar()
		)
		pg_row.add_child(gb)
		page_guide_buttons.append(gb)
	_add_setting_hint(sec_paper, "Shows dashed A4 or Letter page breaks on infinite notes for clean homework PDFs.")

	# 2. Drawing & Pen
	var sec_draw := _make_settings_dropdown(_settings_root_vbox, "Drawing & Pen", false)

	chk_pressure = CheckButton.new()
	chk_pressure.text = "Pen Pressure Sensitivity"
	chk_pressure.focus_mode = Control.FOCUS_NONE
	chk_pressure.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["use_pressure"] = on
		_apply_global_setting("use_pressure", on)
	)
	sec_draw.add_child(chk_pressure)

	var r_minp := _add_labeled_slider(sec_draw, "Min Pressure", 0.05, 0.9, 0.05, 0.3, func(v: float):
		workspace_settings["min_pressure_scale"] = v
		_apply_global_setting("min_pressure_scale", v)
		lbl_min_pressure_val.text = "%d%%" % roundi(v * 100.0)
	)
	slider_min_pressure = r_minp["slider"]
	lbl_min_pressure_val = r_minp["val"]

	var pc_row := HBoxContainer.new()
	pc_row.add_theme_constant_override("separation", 6)
	sec_draw.add_child(pc_row)

	var lbl_pcurve := Label.new()
	lbl_pcurve.text = "Press. Curve"
	lbl_pcurve.custom_minimum_size = Vector2(96, 0)
	pc_row.add_child(lbl_pcurve)

	opt_pressure_curve = OptionButton.new()
	opt_pressure_curve.focus_mode = Control.FOCUS_NONE
	opt_pressure_curve.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(PenDynamics.PRESSURE_CURVE_NAMES.size()):
		opt_pressure_curve.add_item(PenDynamics.PRESSURE_CURVE_NAMES[i], i)
	_set_option_item_tooltips(opt_pressure_curve, PenDynamics.PRESSURE_CURVE_DESCS)
	opt_pressure_curve.item_selected.connect(func(idx: int):
		if _syncing_toolbar:
			return
		workspace_settings["pressure_curve_mode"] = idx
		_apply_global_setting("pressure_curve_mode", idx)
		if lbl_pressure_curve_desc != null:
			lbl_pressure_curve_desc.text = PenDynamics.get_pressure_curve_description(idx)
	)
	pc_row.add_child(opt_pressure_curve)

	lbl_pressure_curve_desc = Label.new()
	lbl_pressure_curve_desc.add_theme_font_size_override("font_size", 11)
	lbl_pressure_curve_desc.modulate = Color(1, 1, 1, 0.65)
	lbl_pressure_curve_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_pressure_curve_desc.text = PenDynamics.get_pressure_curve_description(PenDynamics.PressureCurve.BALANCED)
	sec_draw.add_child(lbl_pressure_curve_desc)

	var wm_row := HBoxContainer.new()
	wm_row.add_theme_constant_override("separation", 6)
	sec_draw.add_child(wm_row)

	var lbl_wm := Label.new()
	lbl_wm.text = "Width Mode"
	lbl_wm.custom_minimum_size = Vector2(96, 0)
	wm_row.add_child(lbl_wm)

	opt_width_mode = OptionButton.new()
	opt_width_mode.focus_mode = Control.FOCUS_NONE
	opt_width_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(PenDynamics.MODE_NAMES.size()):
		opt_width_mode.add_item(PenDynamics.MODE_NAMES[i], i)
	_set_option_item_tooltips(opt_width_mode, PenDynamics.MODE_DESCS)
	opt_width_mode.item_selected.connect(func(idx: int):
		if _syncing_toolbar:
			return
		workspace_settings["width_dynamics_mode"] = idx
		_apply_global_setting("width_dynamics_mode", idx)
		if lbl_width_mode_desc != null:
			lbl_width_mode_desc.text = PenDynamics.get_description(idx)
	)
	wm_row.add_child(opt_width_mode)

	lbl_width_mode_desc = Label.new()
	lbl_width_mode_desc.add_theme_font_size_override("font_size", 11)
	lbl_width_mode_desc.modulate = Color(1, 1, 1, 0.65)
	lbl_width_mode_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_width_mode_desc.text = PenDynamics.get_description(PenDynamics.Mode.PRESSURE_LINEAR)
	sec_draw.add_child(lbl_width_mode_desc)

	var r_ws := _add_labeled_slider(sec_draw, "Width Strength", 0.0, 1.0, 0.05, 1.0, func(v: float):
		workspace_settings["width_dynamics_strength"] = v
		_apply_global_setting("width_dynamics_strength", v)
		lbl_width_strength_val.text = "%d%%" % roundi(v * 100.0)
	)
	slider_width_strength = r_ws["slider"]
	lbl_width_strength_val = r_ws["val"]

	var r_na := _add_labeled_slider(sec_draw, "Nib Angle", 0.0, 180.0, 5.0, 45.0, func(v: float):
		workspace_settings["nib_angle_deg"] = v
		_apply_global_setting("nib_angle_deg", v)
		lbl_nib_angle_val.text = "%d°" % roundi(v)
	)
	slider_nib_angle = r_na["slider"]
	lbl_nib_angle_val = r_na["val"]

	var tm_row := HBoxContainer.new()
	tm_row.add_theme_constant_override("separation", 6)
	sec_draw.add_child(tm_row)

	var lbl_tm := Label.new()
	lbl_tm.text = "Tip Taper"
	lbl_tm.custom_minimum_size = Vector2(96, 0)
	tm_row.add_child(lbl_tm)

	opt_taper_mode = OptionButton.new()
	opt_taper_mode.focus_mode = Control.FOCUS_NONE
	opt_taper_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(PenDynamics.TAPER_MODE_NAMES.size()):
		opt_taper_mode.add_item(PenDynamics.TAPER_MODE_NAMES[i], i)
	_set_option_item_tooltips(opt_taper_mode, PenDynamics.TAPER_MODE_DESCS)
	opt_taper_mode.item_selected.connect(func(idx: int):
		if _syncing_toolbar:
			return
		workspace_settings["stroke_taper_mode"] = idx
		_apply_global_setting("stroke_taper_mode", idx)
		if lbl_taper_mode_desc != null:
			lbl_taper_mode_desc.text = PenDynamics.get_taper_description(idx)
	)
	tm_row.add_child(opt_taper_mode)

	lbl_taper_mode_desc = Label.new()
	lbl_taper_mode_desc.add_theme_font_size_override("font_size", 11)
	lbl_taper_mode_desc.modulate = Color(1, 1, 1, 0.65)
	lbl_taper_mode_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_taper_mode_desc.text = PenDynamics.get_taper_description(PenDynamics.TaperMode.NONE)
	sec_draw.add_child(lbl_taper_mode_desc)

	var r_ts := _add_labeled_slider(sec_draw, "Taper Strength", 0.0, 1.0, 0.05, 0.5, func(v: float):
		workspace_settings["stroke_taper_strength"] = v
		_apply_global_setting("stroke_taper_strength", v)
		lbl_taper_strength_val.text = "%d%%" % roundi(v * 100.0)
	)
	slider_taper_strength = r_ts["slider"]
	lbl_taper_strength_val = r_ts["val"]

	var algo_row := HBoxContainer.new()
	algo_row.add_theme_constant_override("separation", 6)
	sec_draw.add_child(algo_row)

	var lbl_algo := Label.new()
	lbl_algo.text = "Smooth Algo"
	lbl_algo.custom_minimum_size = Vector2(96, 0)
	algo_row.add_child(lbl_algo)

	opt_smooth_algo = OptionButton.new()
	opt_smooth_algo.focus_mode = Control.FOCUS_NONE
	opt_smooth_algo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(StrokeSmoother.ALGO_NAMES.size()):
		opt_smooth_algo.add_item(StrokeSmoother.ALGO_NAMES[i], i)
	_set_option_item_tooltips(opt_smooth_algo, StrokeSmoother.ALGO_DESCS)
	opt_smooth_algo.item_selected.connect(func(idx: int):
		if _syncing_toolbar:
			return
		workspace_settings["smoothing_algorithm"] = idx
		_apply_global_setting("smoothing_algorithm", idx)
		if lbl_smooth_algo_desc != null:
			lbl_smooth_algo_desc.text = StrokeSmoother.get_description(idx)
	)
	algo_row.add_child(opt_smooth_algo)

	lbl_smooth_algo_desc = Label.new()
	lbl_smooth_algo_desc.add_theme_font_size_override("font_size", 11)
	lbl_smooth_algo_desc.modulate = Color(1, 1, 1, 0.65)
	lbl_smooth_algo_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_smooth_algo_desc.text = StrokeSmoother.get_description(StrokeSmoother.Algorithm.ONE_EURO)
	sec_draw.add_child(lbl_smooth_algo_desc)

	var r_sm := _add_labeled_slider(sec_draw, "Smoothing", 0.0, 1.0, 0.02, 0.2, func(v: float):
		workspace_settings["smoothing"] = v
		_apply_global_setting("smoothing", v)
		lbl_def_smooth_val.text = "%d%%" % roundi(v * 100.0)
	)
	slider_def_smooth = r_sm["slider"]
	lbl_def_smooth_val = r_sm["val"]

	chk_end_catchup = CheckButton.new()
	chk_end_catchup.text = "Stroke End Catch-Up"
	chk_end_catchup.focus_mode = Control.FOCUS_NONE
	chk_end_catchup.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["stroke_end_catchup"] = on
		_apply_global_setting("stroke_end_catchup", on)
	)
	sec_draw.add_child(chk_end_catchup)
	_add_setting_hint(sec_draw, "Bridges smoothing lag on release with a curved tail so strokes don't stop short.")

	chk_hold_shape = CheckButton.new()
	chk_hold_shape.text = "Hold-to-Shape Recognition"
	chk_hold_shape.focus_mode = Control.FOCUS_NONE
	chk_hold_shape.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["hold_shape_enabled"] = on
		_apply_global_setting("hold_shape_enabled", on)
	)
	sec_draw.add_child(chk_hold_shape)

	var r_hd := _add_labeled_slider(sec_draw, "Hold Delay", 0.15, 1.2, 0.05, 0.45, func(v: float):
		workspace_settings["hold_shape_delay"] = v
		_apply_global_setting("hold_shape_delay", v)
		lbl_hold_delay_val.text = "%.2fs" % v
	)
	slider_hold_delay = r_hd["slider"]
	lbl_hold_delay_val = r_hd["val"]

	chk_dashed_default = CheckButton.new()
	chk_dashed_default.text = "Dashed / Striped New Strokes"
	chk_dashed_default.focus_mode = Control.FOCUS_NONE
	chk_dashed_default.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		var c := get_active_canvas()
		if c != null:
			c.line_dashed = on
			c._refresh()
		_sync_toolbar()
	)
	sec_draw.add_child(chk_dashed_default)

	var r_dlen := _add_labeled_slider(sec_draw, "Dash Length", 0.4, 3.0, 0.1, 1.0, func(v: float):
		workspace_settings["dash_length_scale"] = v
		_apply_global_setting("dash_length_scale", v)
		lbl_dash_len_val.text = "%.1fx" % v
	)
	slider_dash_len = r_dlen["slider"]
	lbl_dash_len_val = r_dlen["val"]

	var r_dgap := _add_labeled_slider(sec_draw, "Dash Gap", 0.4, 3.0, 0.1, 1.0, func(v: float):
		workspace_settings["dash_gap_scale"] = v
		_apply_global_setting("dash_gap_scale", v)
		lbl_dash_gap_val.text = "%.1fx" % v
	)
	slider_dash_gap = r_dgap["slider"]
	lbl_dash_gap_val = r_dgap["val"]

	var r_hlop := _add_labeled_slider(sec_draw, "HL Opacity", 0.05, 1.0, 0.05, 0.48, func(v: float):
		workspace_settings["highlighter_opacity"] = v
		_apply_global_setting("highlighter_opacity", v)
		lbl_hl_opacity_val.text = "%d%%" % roundi(v * 100.0)
	)
	slider_hl_opacity = r_hlop["slider"]
	lbl_hl_opacity_val = r_hlop["val"]

	var r_hullop := _add_labeled_slider(sec_draw, "Box HL Opacity", 0.05, 1.0, 0.05, 0.48, func(v: float):
		workspace_settings["hull_highlighter_opacity"] = v
		_apply_global_setting("hull_highlighter_opacity", v)
		lbl_hull_opacity_val.text = "%d%%" % roundi(v * 100.0)
	)
	slider_hull_opacity = r_hullop["slider"]
	lbl_hull_opacity_val = r_hullop["val"]

	var r_rcr := _add_labeled_slider(sec_draw, "Rect HL Corners", 0.0, 200.0, 1.0, 0.0, func(v: float):
		workspace_settings["rect_highlight_corner_radius"] = v
		_apply_global_setting("rect_highlight_corner_radius", v)
		lbl_set_rect_hl_radius_val.text = "%d" % roundi(v)
		_sync_toolbar()
	)
	slider_set_rect_hl_radius = r_rcr["slider"]
	lbl_set_rect_hl_radius_val = r_rcr["val"]

	var r_scr := _add_labeled_slider(sec_draw, "Shape Corners", 0.0, 200.0, 1.0, 0.0, func(v: float):
		workspace_settings["shape_corner_radius"] = v
		_apply_global_setting("shape_corner_radius", v)
		lbl_set_shape_corner_val.text = "%d" % roundi(v)
		_sync_toolbar()
	)
	slider_set_shape_corner = r_scr["slider"]
	lbl_set_shape_corner_val = r_scr["val"]

	# 3. Eraser & Selection
	var sec_eraser := _make_settings_dropdown(_settings_root_vbox, "Eraser & Selection", false)

	var em_row := HBoxContainer.new()
	em_row.add_theme_constant_override("separation", 6)
	sec_eraser.add_child(em_row)
	var lbl_em2 := Label.new()
	lbl_em2.text = "Eraser Mode"
	lbl_em2.custom_minimum_size = Vector2(96, 0)
	em_row.add_child(lbl_em2)
	btn_set_eraser_partial = Button.new()
	btn_set_eraser_partial.text = "Partial"
	btn_set_eraser_partial.focus_mode = Control.FOCUS_NONE
	btn_set_eraser_partial.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_set_eraser_partial.pressed.connect(func():
		workspace_settings["eraser_partial"] = true
		_apply_global_setting("eraser_partial", true)
		_sync_toolbar()
	)
	em_row.add_child(btn_set_eraser_partial)
	btn_set_eraser_whole = Button.new()
	btn_set_eraser_whole.text = "Stroke"
	btn_set_eraser_whole.focus_mode = Control.FOCUS_NONE
	btn_set_eraser_whole.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_set_eraser_whole.pressed.connect(func():
		workspace_settings["eraser_partial"] = false
		_apply_global_setting("eraser_partial", false)
		_sync_toolbar()
	)
	em_row.add_child(btn_set_eraser_whole)

	var lem_row := HBoxContainer.new()
	lem_row.add_theme_constant_override("separation", 6)
	sec_eraser.add_child(lem_row)
	var lbl_lem2 := Label.new()
	lbl_lem2.text = "Sel. Eraser"
	lbl_lem2.custom_minimum_size = Vector2(96, 0)
	lem_row.add_child(lbl_lem2)
	btn_set_le_partial = Button.new()
	btn_set_le_partial.text = "Partial"
	btn_set_le_partial.focus_mode = Control.FOCUS_NONE
	btn_set_le_partial.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_set_le_partial.pressed.connect(func():
		workspace_settings["lasso_eraser_partial"] = true
		_apply_global_setting("lasso_eraser_partial", true)
		_sync_toolbar()
	)
	lem_row.add_child(btn_set_le_partial)
	btn_set_le_whole = Button.new()
	btn_set_le_whole.text = "Stroke"
	btn_set_le_whole.focus_mode = Control.FOCUS_NONE
	btn_set_le_whole.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_set_le_whole.pressed.connect(func():
		workspace_settings["lasso_eraser_partial"] = false
		_apply_global_setting("lasso_eraser_partial", false)
		_sync_toolbar()
	)
	lem_row.add_child(btn_set_le_whole)

	chk_set_le_rect = CheckButton.new()
	chk_set_le_rect.text = "Rectangular Selection Eraser"
	chk_set_le_rect.focus_mode = Control.FOCUS_NONE
	chk_set_le_rect.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["lasso_eraser_rect_mode"] = on
		_apply_global_setting("lasso_eraser_rect_mode", on)
		_sync_toolbar()
	)
	sec_eraser.add_child(chk_set_le_rect)

	var r_esz := _add_labeled_slider(sec_eraser, "Eraser Size", 4.0, 60.0, 1.0, 14.0, func(v: float):
		workspace_settings["eraser_radius_px"] = v
		_apply_global_setting("eraser_radius_px", v)
		lbl_set_eraser_size_val.text = "%d" % roundi(v)
	)
	slider_set_eraser_size = r_esz["slider"]
	lbl_set_eraser_size_val = r_esz["val"]

	chk_eraser_hl = CheckButton.new()
	chk_eraser_hl.text = "Erase Highlights Too"
	chk_eraser_hl.focus_mode = Control.FOCUS_NONE
	chk_eraser_hl.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["eraser_affects_highlighters"] = on
		_apply_global_setting("eraser_affects_highlighters", on)
		_sync_toolbar()
	)
	sec_eraser.add_child(chk_eraser_hl)

	chk_inverted_whole = CheckButton.new()
	chk_inverted_whole.text = "Stylus Tail Uses Whole Stroke"
	chk_inverted_whole.focus_mode = Control.FOCUS_NONE
	chk_inverted_whole.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["pen_inverted_uses_whole_stroke"] = on
		_apply_global_setting("pen_inverted_uses_whole_stroke", on)
	)
	sec_eraser.add_child(chk_inverted_whole)

	chk_auto_select = CheckButton.new()
	chk_auto_select.text = "Auto-Select Inserted Files"
	chk_auto_select.focus_mode = Control.FOCUS_NONE
	chk_auto_select.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["auto_select_inserted"] = on
		_apply_global_setting("auto_select_inserted", on)
	)
	sec_eraser.add_child(chk_auto_select)

	chk_selection_fill = CheckButton.new()
	chk_selection_fill.text = "Fill Selection Box"
	chk_selection_fill.focus_mode = Control.FOCUS_NONE
	chk_selection_fill.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["selection_fill_enabled"] = on
		_apply_global_setting("selection_fill_enabled", on)
	)
	sec_eraser.add_child(chk_selection_fill)

	var placement_labels := ["None", "Popup", "Top", "Both"]

	var szm_row := HBoxContainer.new()
	szm_row.add_theme_constant_override("separation", 4)
	sec_eraser.add_child(szm_row)
	var lbl_szm := Label.new()
	lbl_szm.text = "Size Slider"
	lbl_szm.custom_minimum_size = Vector2(74, 0)
	szm_row.add_child(lbl_szm)
	sel_size_mode_buttons.clear()
	for i in range(4):
		var b := Button.new()
		b.text = placement_labels[i]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mode_idx := i
		b.pressed.connect(func():
			workspace_settings["selection_size_slider_mode"] = mode_idx
			_apply_global_setting("selection_size_slider_mode", mode_idx)
			_sync_toolbar()
		)
		szm_row.add_child(b)
		sel_size_mode_buttons.append(b)

	var opm_row := HBoxContainer.new()
	opm_row.add_theme_constant_override("separation", 4)
	sec_eraser.add_child(opm_row)
	var lbl_opm := Label.new()
	lbl_opm.text = "HL Opacity"
	lbl_opm.custom_minimum_size = Vector2(74, 0)
	opm_row.add_child(lbl_opm)
	sel_opacity_mode_buttons.clear()
	for i in range(4):
		var b := Button.new()
		b.text = placement_labels[i]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mode_idx := i
		b.pressed.connect(func():
			workspace_settings["selection_opacity_slider_mode"] = mode_idx
			_apply_global_setting("selection_opacity_slider_mode", mode_idx)
			_sync_toolbar()
		)
		opm_row.add_child(b)
		sel_opacity_mode_buttons.append(b)

	var r_rot := _add_labeled_slider(sec_eraser, "Rotate Zone", 12.0, 64.0, 2.0, 28.0, func(v: float):
		workspace_settings["rotate_zone_px"] = v
		_apply_global_setting("rotate_zone_px", v)
		lbl_rotate_zone_val.text = "%dpx" % roundi(v)
	)
	slider_rotate_zone = r_rot["slider"]
	lbl_rotate_zone_val = r_rot["val"]

	var r_min_sel := _add_labeled_slider(sec_eraser, "Min Box Size", 0.0, 140.0, 4.0, 60.0, func(v: float):
		workspace_settings["min_selection_box_px"] = v
		_apply_global_setting("min_selection_box_px", v)
		lbl_min_sel_box_val.text = "%dpx" % roundi(v)
	)
	slider_min_sel_box = r_min_sel["slider"]
	lbl_min_sel_box_val = r_min_sel["val"]

	# 4. PDF & Import
	var sec_pdf := _make_settings_dropdown(_settings_root_vbox, "PDF & Import", false)

	chk_pdf_dual = CheckButton.new()
	chk_pdf_dual.text = "Dual Page Mode (Side by Side)"
	chk_pdf_dual.focus_mode = Control.FOCUS_NONE
	chk_pdf_dual.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["pdf_dual_page"] = on
		var c := get_active_canvas()
		if c != null:
			c.set_pdf_dual_page(on, true)
		_sync_toolbar()
	)
	sec_pdf.add_child(chk_pdf_dual)

	chk_pdf_cover = CheckButton.new()
	chk_pdf_cover.text = "Cover Page Solo (Book Spread)"
	chk_pdf_cover.focus_mode = Control.FOCUS_NONE
	chk_pdf_cover.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["pdf_cover_alone"] = on
		var c := get_active_canvas()
		if c != null:
			c.pdf_cover_alone = on
			if c.pdf_dual_page:
				c.reflow_pdf_pages(true)
	)
	sec_pdf.add_child(chk_pdf_cover)

	chk_pdf_locked = CheckButton.new()
	chk_pdf_locked.text = "Lock PDFs (This Note)"
	chk_pdf_locked.focus_mode = Control.FOCUS_NONE
	chk_pdf_locked.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		var c := get_active_canvas()
		if c != null:
			c.set_pdf_locked(on)
	)
	sec_pdf.add_child(chk_pdf_locked)

	var r_pmr := _add_labeled_slider(sec_pdf, "Right Margin", 0.0, 1.0, 0.05, 0.0, func(v: float):
		workspace_settings["pdf_margin_right"] = v
		lbl_pdf_margin_right_val.text = "%d%%" % roundi(v * 100.0)
		var c := get_active_canvas()
		if c != null:
			c.set_pdf_margins(c.pdf_margin_left, v, c.pdf_margin_bottom, false)
	)
	slider_pdf_margin_right = r_pmr["slider"]
	lbl_pdf_margin_right_val = r_pmr["val"]

	var r_pml := _add_labeled_slider(sec_pdf, "Left Margin", 0.0, 1.0, 0.05, 0.0, func(v: float):
		workspace_settings["pdf_margin_left"] = v
		lbl_pdf_margin_left_val.text = "%d%%" % roundi(v * 100.0)
		var c := get_active_canvas()
		if c != null:
			c.set_pdf_margins(v, c.pdf_margin_right, c.pdf_margin_bottom, false)
	)
	slider_pdf_margin_left = r_pml["slider"]
	lbl_pdf_margin_left_val = r_pml["val"]

	var r_pmb := _add_labeled_slider(sec_pdf, "Bottom Margin", 0.0, 1.0, 0.05, 0.0, func(v: float):
		workspace_settings["pdf_margin_bottom"] = v
		lbl_pdf_margin_bottom_val.text = "%d%%" % roundi(v * 100.0)
		var c := get_active_canvas()
		if c != null:
			c.set_pdf_margins(c.pdf_margin_left, c.pdf_margin_right, v, false)
	)
	slider_pdf_margin_bottom = r_pmb["slider"]
	lbl_pdf_margin_bottom_val = r_pmb["val"]
	_add_setting_hint(sec_pdf, "Expands blank writing space around PDF slides & exercise sheets (included in PDF export).")

	chk_images_locked = CheckButton.new()
	chk_images_locked.text = "Lock Images (This Note)"
	chk_images_locked.focus_mode = Control.FOCUS_NONE
	chk_images_locked.tooltip_text = "Locked images are only selected when they are the only object in the selection"
	chk_images_locked.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		var c := get_active_canvas()
		if c != null:
			c.set_images_locked(on)
	)
	sec_pdf.add_child(chk_images_locked)

	var r_pw := _add_labeled_slider(sec_pdf, "Page Width", 500.0, 1400.0, 25.0, 850.0, func(v: float):
		workspace_settings["pdf_page_width"] = v
		_apply_global_setting("pdf_page_width", v)
		lbl_pdf_width_val.text = "%d" % roundi(v)
	)
	slider_pdf_width = r_pw["slider"]
	lbl_pdf_width_val = r_pw["val"]

	var r_prg := _add_labeled_slider(sec_pdf, "Row Gap", 0.0, 120.0, 5.0, 40.0, func(v: float):
		workspace_settings["pdf_page_gap"] = v
		_apply_global_setting("pdf_page_gap", v)
		lbl_pdf_row_gap_val.text = "%d" % roundi(v)
	)
	slider_pdf_row_gap = r_prg["slider"]
	lbl_pdf_row_gap_val = r_prg["val"]

	var r_pcg := _add_labeled_slider(sec_pdf, "Spread Gap", 0.0, 100.0, 4.0, 28.0, func(v: float):
		workspace_settings["pdf_column_gap"] = v
		_apply_global_setting("pdf_column_gap", v)
		lbl_pdf_col_gap_val.text = "%d" % roundi(v)
	)
	slider_pdf_col_gap = r_pcg["slider"]
	lbl_pdf_col_gap_val = r_pcg["val"]

	var r_ol_fs := _add_labeled_slider(sec_pdf, "Outline Font Size", 8.0, 20.0, 1.0, 11.0, func(v: float):
		_apply_outline_font_size(roundi(v))
	)
	slider_outline_font_size = r_ol_fs["slider"]
	lbl_outline_font_size_val = r_ol_fs["val"]
	lbl_outline_font_size_val.text = "11px"

	var b_reflow := Button.new()
	b_reflow.text = "Reflow PDFs in Current Note"
	b_reflow.focus_mode = Control.FOCUS_NONE
	b_reflow.pressed.connect(func():
		var c := get_active_canvas()
		if c != null:
			c.reflow_pdf_pages(true)
	)
	sec_pdf.add_child(b_reflow)

	# 5. Touch, Stylus & Navigation
	var sec_disp := _make_settings_dropdown(_settings_root_vbox, "Touch, Stylus & Navigation", false)

	chk_hide_cursor = CheckButton.new()
	chk_hide_cursor.text = "Hide OS Cursor Over Canvas"
	chk_hide_cursor.focus_mode = Control.FOCUS_NONE
	chk_hide_cursor.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["hide_os_cursor"] = on
		_apply_global_setting("hide_os_cursor", on)
	)
	sec_disp.add_child(chk_hide_cursor)

	chk_show_pen_tip = CheckButton.new()
	chk_show_pen_tip.text = "Show Pen / Brush Tip Cursor"
	chk_show_pen_tip.focus_mode = Control.FOCUS_NONE
	chk_show_pen_tip.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["show_pen_tip"] = on
		_apply_global_setting("show_pen_tip", on)
	)
	sec_disp.add_child(chk_show_pen_tip)

	chk_pan_inertia = CheckButton.new()
	chk_pan_inertia.text = "Pan Inertia (Smooth Glide)"
	chk_pan_inertia.focus_mode = Control.FOCUS_NONE
	chk_pan_inertia.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["pan_inertia_enabled"] = on
		_apply_global_setting("pan_inertia_enabled", on)
	)
	sec_disp.add_child(chk_pan_inertia)

	var r_decay := _add_labeled_slider(sec_disp, "Glide Friction", 0.5, 8.0, 0.2, 2.6, func(v: float):
		workspace_settings["pan_inertia_decay"] = v
		_apply_global_setting("pan_inertia_decay", v)
		lbl_pan_decay_val.text = "%.1f" % v
	)
	slider_pan_decay = r_decay["slider"]
	lbl_pan_decay_val = r_decay["val"]

	chk_vert_scroll_lock = CheckButton.new()
	chk_vert_scroll_lock.text = "Lock Mostly-Vertical Scroll"
	chk_vert_scroll_lock.focus_mode = Control.FOCUS_NONE
	chk_vert_scroll_lock.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["vertical_scroll_lock_enabled"] = on
		_apply_global_setting("vertical_scroll_lock_enabled", on)
	)
	sec_disp.add_child(chk_vert_scroll_lock)

	var r_vsa := _add_labeled_slider(sec_disp, "Vertical Lock", 5.0, 45.0, 1.0, 22.0, func(v: float):
		workspace_settings["vertical_scroll_lock_angle"] = v
		_apply_global_setting("vertical_scroll_lock_angle", v)
		lbl_vert_scroll_angle_val.text = "%d°" % roundi(v)
	)
	slider_vert_scroll_angle = r_vsa["slider"]
	lbl_vert_scroll_angle_val = r_vsa["val"]

	# 5a. Appearance & Theme
	var sec_theme := _make_settings_dropdown(_settings_root_vbox, "Appearance & Theme", false)

	var theme_row := HBoxContainer.new()
	theme_row.add_theme_constant_override("separation", 8)
	var theme_lbl := Label.new()
	theme_lbl.text = "UI Theme"
	theme_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	theme_lbl.add_theme_font_size_override("font_size", 12)
	theme_row.add_child(theme_lbl)
	opt_ui_theme = OptionButton.new()
	opt_ui_theme.focus_mode = Control.FOCUS_NONE
	for ti in range(UI_THEME_IDS.size()):
		var tid: String = UI_THEME_IDS[ti]
		opt_ui_theme.add_item(str(UI_THEME_DEFS[tid]["name"]), ti)
	opt_ui_theme.item_selected.connect(func(idx: int):
		if _syncing_toolbar:
			return
		var tid: String = UI_THEME_IDS[clampi(idx, 0, UI_THEME_IDS.size() - 1)]
		workspace_settings["ui_theme"] = tid
		var def_ic := str(UI_THEME_DEFS[tid].get("default_icon_set", "lucide"))
		var def_fn := str(UI_THEME_DEFS[tid].get("default_font", "default"))
		workspace_settings["icon_set"] = def_ic
		workspace_settings["ui_font"] = def_fn
		_apply_ui_theme_and_icons()
		_sync_toolbar()
	)
	theme_row.add_child(opt_ui_theme)
	sec_theme.add_child(theme_row)

	chk_ui_dark_mode = CheckButton.new()
	chk_ui_dark_mode.text = "UI Dark Mode"
	chk_ui_dark_mode.button_pressed = bool(workspace_settings.get("ui_dark_mode", true))
	chk_ui_dark_mode.focus_mode = Control.FOCUS_NONE
	chk_ui_dark_mode.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["ui_dark_mode"] = on
		_apply_ui_theme_and_icons()
		_sync_toolbar()
	)
	sec_theme.add_child(chk_ui_dark_mode)

	var icon_row := HBoxContainer.new()
	icon_row.add_theme_constant_override("separation", 8)
	var icon_lbl := Label.new()
	icon_lbl.text = "Icon Set"
	icon_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icon_lbl.add_theme_font_size_override("font_size", 12)
	icon_row.add_child(icon_lbl)
	opt_icon_set = OptionButton.new()
	opt_icon_set.focus_mode = Control.FOCUS_NONE
	for ii in range(UiIcons.ICON_SET_IDS.size()):
		var iid: String = UiIcons.ICON_SET_IDS[ii]
		opt_icon_set.add_item(str(UiIcons.ICON_SET_NAMES.get(iid, iid)), ii)
	opt_icon_set.item_selected.connect(func(idx: int):
		if _syncing_toolbar:
			return
		var iid: String = UiIcons.ICON_SET_IDS[clampi(idx, 0, UiIcons.ICON_SET_IDS.size() - 1)]
		workspace_settings["icon_set"] = iid
		_apply_icon_set_only()
		_sync_toolbar()
	)
	icon_row.add_child(opt_icon_set)
	sec_theme.add_child(icon_row)

	var font_row := HBoxContainer.new()
	font_row.add_theme_constant_override("separation", 8)
	var font_lbl := Label.new()
	font_lbl.text = "UI Font"
	font_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	font_lbl.add_theme_font_size_override("font_size", 12)
	font_row.add_child(font_lbl)
	opt_ui_font = OptionButton.new()
	opt_ui_font.focus_mode = Control.FOCUS_NONE
	for fi in range(UI_FONT_IDS.size()):
		var fid: String = UI_FONT_IDS[fi]
		opt_ui_font.add_item(str(UI_FONT_NAMES.get(fid, fid)), fi)
	opt_ui_font.item_selected.connect(func(idx: int):
		if _syncing_toolbar:
			return
		var fid: String = UI_FONT_IDS[clampi(idx, 0, UI_FONT_IDS.size() - 1)]
		workspace_settings["ui_font"] = fid
		_apply_ui_font_only()
		_sync_toolbar()
	)
	font_row.add_child(opt_ui_font)
	sec_theme.add_child(font_row)

	chk_theme_decorations = CheckButton.new()
	chk_theme_decorations.text = "Show Theme Decorations"
	chk_theme_decorations.button_pressed = bool(workspace_settings.get("theme_decorations", true))
	chk_theme_decorations.focus_mode = Control.FOCUS_NONE
	chk_theme_decorations.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["theme_decorations"] = on
		_apply_theme_decorations_only()
		_sync_toolbar()
	)
	sec_theme.add_child(chk_theme_decorations)

	chk_theme_selection_handles = CheckButton.new()
	chk_theme_selection_handles.text = "Theme Selection Handles"
	chk_theme_selection_handles.button_pressed = bool(workspace_settings.get("theme_selection_handles", true))
	chk_theme_selection_handles.focus_mode = Control.FOCUS_NONE
	chk_theme_selection_handles.tooltip_text = "Match selection box, handles, and cursors to the active UI theme"
	chk_theme_selection_handles.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["theme_selection_handles"] = on
		for c in canvases:
			if is_instance_valid(c):
				c.set_theme_selection_handles(on)
		_sync_toolbar()
		_save_workspace()
	)
	sec_theme.add_child(chk_theme_selection_handles)

	# 5a. Cloud Sync & Backup
	var sec_sync := _make_settings_dropdown(_settings_root_vbox, "Cloud Sync & Backup", false)

	chk_sync_enabled = CheckButton.new()
	chk_sync_enabled.text = "Enable Auto-Sync"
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
	lbl_slf.text = "Sync Notebook"
	lbl_slf.custom_minimum_size = Vector2(96, 0)
	lbl_slf.add_theme_font_size_override("font_size", 12)
	sync_lf_row.add_child(lbl_slf)
	opt_sync_local_folder = OptionButton.new()
	opt_sync_local_folder.focus_mode = Control.FOCUS_NONE
	opt_sync_local_folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_sync_local_folder.tooltip_text = "Choose one notebook/folder to sync with Nextcloud, or All Notebooks"
	opt_sync_local_folder.item_selected.connect(func(_idx: int):
		if not _syncing_toolbar:
			_save_sync_config_from_ui()
	)
	sync_lf_row.add_child(opt_sync_local_folder)
	btn_sync_new_folder = Button.new()
	UiIcons.apply_button_icon(btn_sync_new_folder, "plus", 14.0)
	btn_sync_new_folder.focus_mode = Control.FOCUS_NONE
	btn_sync_new_folder.custom_minimum_size = Vector2(28, 26)
	btn_sync_new_folder.tooltip_text = "Create a new notebook/folder to sync"
	btn_sync_new_folder.pressed.connect(func():
		if notes_manager == null or webdav_sync == null:
			return
		notes_manager.prompt_user("New Notebook / Folder:", "Uni", func(raw_name: String):
			var created := notes_manager.create_folder("", raw_name)
			if created.is_empty():
				return
			var cur := webdav_sync.get_config()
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
		_set_sync_status("Testing connection...", Color(0.75, 0.85, 1.0))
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

	sec_sync.add_child(HSeparator.new())

	btn_backup_all_settings = Button.new()
	UiIcons.apply_button_icon(btn_backup_all_settings, "backup", 16.0, "Backup All Notes (.zip)...")
	btn_backup_all_settings.focus_mode = Control.FOCUS_NONE
	btn_backup_all_settings.tooltip_text = "Save all notebooks, notes, and PDFs into a single .zip archive"
	btn_backup_all_settings.pressed.connect(_start_backup_all_notes)
	sec_sync.add_child(btn_backup_all_settings)

	lbl_backup_status = Label.new()
	lbl_backup_status.text = ""
	lbl_backup_status.visible = false
	lbl_backup_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_backup_status.add_theme_font_size_override("font_size", 11)
	lbl_backup_status.modulate = Color(0.85, 0.88, 0.94, 0.85)
	sec_sync.add_child(lbl_backup_status)

	# 5b. Performance & Graphics (simplified: preset + 5 essential controls)
	var sec_perf := _make_settings_dropdown(_settings_root_vbox, "Performance & Graphics", false)

	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 4)
	sec_perf.add_child(preset_row)
	var lbl_preset := Label.new()
	lbl_preset.text = "Preset"
	lbl_preset.custom_minimum_size = Vector2(72, 0)
	preset_row.add_child(lbl_preset)
	perf_preset_buttons.clear()
	var preset_labels := ["High", "Balanced", "Battery", "Low-End", "Ultra-Low"]
	for pi in range(preset_labels.size()):
		var pb := Button.new()
		pb.text = preset_labels[pi]
		pb.focus_mode = Control.FOCUS_NONE
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.add_theme_font_size_override("font_size", 11)
		var p_idx: int = pi
		pb.pressed.connect(func():
			_apply_performance_preset(p_idx)
		)
		preset_row.add_child(pb)
		perf_preset_buttons.append(pb)

	lbl_perf_preset_desc = _add_setting_hint(sec_perf, "")
	lbl_perf_live_status = Label.new()
	lbl_perf_live_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_perf_live_status.add_theme_font_size_override("font_size", 10)
	lbl_perf_live_status.modulate = Color(0.65, 0.88, 1.0, 0.82)
	sec_perf.add_child(lbl_perf_live_status)

	var ss_row := HBoxContainer.new()
	ss_row.add_theme_constant_override("separation", 4)
	sec_perf.add_child(ss_row)
	var lbl_ss := Label.new()
	lbl_ss.text = "Ink Sharpness"
	lbl_ss.custom_minimum_size = Vector2(96, 0)
	ss_row.add_child(lbl_ss)
	ss_buttons.clear()
	for lv in [1, 2]:
		var sb := Button.new()
		sb.text = "%dx" % int(lv)
		sb.focus_mode = Control.FOCUS_NONE
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var s_lv: int = int(lv)
		sb.pressed.connect(func():
			var ms_lv := int(Viewport.MSAA_4X) if s_lv >= 2 else int(Viewport.MSAA_2X)
			workspace_settings["supersample"] = s_lv
			workspace_settings["msaa_level"] = ms_lv
			for c in canvases:
				c.set_supersample(s_lv)
				c.set_msaa_level(ms_lv)
			_sync_toolbar()
		)
		ss_row.add_child(sb)
		ss_buttons.append(sb)
	_add_setting_hint(sec_perf, "1x uses smooth 2x AA (fast); 2x uses extra sharpness with 4x AA.")

	var laa_row := HBoxContainer.new()
	laa_row.add_theme_constant_override("separation", 4)
	sec_perf.add_child(laa_row)
	var lbl_laa := Label.new()
	lbl_laa.text = "Live Drawing AA"
	lbl_laa.custom_minimum_size = Vector2(96, 0)
	laa_row.add_child(lbl_laa)
	live_aa_buttons.clear()
	var laa_labels := ["Off", "2x", "4x"]
	for li in range(3):
		var lb := Button.new()
		lb.text = laa_labels[li]
		lb.focus_mode = Control.FOCUS_NONE
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l_lv: int = li
		lb.pressed.connect(func():
			workspace_settings["live_stroke_aa"] = l_lv
			for c in canvases:
				c.set_live_stroke_aa(l_lv)
			_sync_toolbar()
			_save_workspace()
		)
		laa_row.add_child(lb)
		live_aa_buttons.append(lb)
	_add_setting_hint(sec_perf, "Smooths strokes & shapes while drawing via a lightweight dedicated pass.")

	var pdfq_row := HBoxContainer.new()
	pdfq_row.add_theme_constant_override("separation", 4)
	sec_perf.add_child(pdfq_row)
	var lbl_pdfq := Label.new()
	lbl_pdfq.text = "PDF Quality"
	lbl_pdfq.custom_minimum_size = Vector2(96, 0)
	pdfq_row.add_child(lbl_pdfq)
	pdf_quality_buttons.clear()
	var pdfq_labels := ["Low", "Med", "High"]
	for qi in range(3):
		var qb := Button.new()
		qb.text = pdfq_labels[qi]
		qb.focus_mode = Control.FOCUS_NONE
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var q_val: int = qi
		qb.pressed.connect(func():
			var is_mob := OS.get_name() in ["Android", "iOS"]
			workspace_settings["pdf_quality"] = q_val
			if q_val == 0:
				workspace_settings["pdf_scale_mult"] = 0.80
				workspace_settings["pdf_max_zoom_scale"] = 4.0
				workspace_settings["pdf_max_tex_side"] = 2048
				workspace_settings["pdf_preload_pages"] = 0
				workspace_settings["pdf_cache_mb"] = 64
				workspace_settings["pdf_worker_threads"] = 1
				workspace_settings["pdf_zoom_debounce_ms"] = 200
				workspace_settings["pdf_deep_tiles_enabled"] = false
			elif q_val == 1:
				workspace_settings["pdf_scale_mult"] = 1.0
				workspace_settings["pdf_max_zoom_scale"] = 6.0 if is_mob else 8.0
				workspace_settings["pdf_max_tex_side"] = 3072
				workspace_settings["pdf_preload_pages"] = 1
				workspace_settings["pdf_cache_mb"] = 160
				workspace_settings["pdf_worker_threads"] = 2
				workspace_settings["pdf_zoom_debounce_ms"] = 140
				workspace_settings["pdf_deep_tiles_enabled"] = not is_mob
			else:
				workspace_settings["pdf_scale_mult"] = 1.0
				workspace_settings["pdf_max_zoom_scale"] = 6.0 if is_mob else 12.0
				workspace_settings["pdf_max_tex_side"] = 3072 if is_mob else 4096
				workspace_settings["pdf_preload_pages"] = 2
				workspace_settings["pdf_cache_mb"] = 256
				workspace_settings["pdf_worker_threads"] = 3
				workspace_settings["pdf_zoom_debounce_ms"] = 120
				workspace_settings["pdf_deep_tiles_enabled"] = not is_mob
			for c in canvases:
				c.set_pdf_quality(q_val)
				c.apply_pdf_perf_settings(workspace_settings)
			_sync_toolbar()
		)
		pdfq_row.add_child(qb)
		pdf_quality_buttons.append(qb)
	_add_setting_hint(sec_perf, "Adjusts PDF sharpness, cache size, preload, and background workers.")

	var r_pmz := _add_labeled_slider(sec_perf, "PDF Max Zoom", 2.0, 12.0, 0.5, 12.0, func(v: float):
		workspace_settings["pdf_max_zoom_scale"] = v
		for c in canvases:
			c.set_pdf_max_zoom_scale(v)
		lbl_pdf_max_zoom_val.text = "%.1fx" % v
		_sync_toolbar()
	)
	slider_pdf_max_zoom = r_pmz["slider"]
	lbl_pdf_max_zoom_val = r_pmz["val"]
	_add_setting_hint(sec_perf, "Zoom level where PDF stops rendering higher resolution.")

	var fps_row := HBoxContainer.new()
	fps_row.add_theme_constant_override("separation", 4)
	sec_perf.add_child(fps_row)
	var lbl_fps := Label.new()
	lbl_fps.text = "FPS Limit"
	lbl_fps.custom_minimum_size = Vector2(72, 0)
	fps_row.add_child(lbl_fps)
	fps_limit_buttons.clear()
	var fps_labels := ["30", "60", "90", "120", "Max"]
	for fi in range(FPS_LIMIT_STEPS.size()):
		var fb := Button.new()
		fb.text = fps_labels[fi]
		fb.focus_mode = Control.FOCUS_NONE
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.add_theme_font_size_override("font_size", 11)
		var f_val: int = FPS_LIMIT_STEPS[fi]
		fb.pressed.connect(func():
			workspace_settings["max_fps_cap"] = f_val
			_is_power_idle = false
			_apply_active_fps_and_sleep()
			_sync_toolbar()
		)
		fps_row.add_child(fb)
		fps_limit_buttons.append(fb)
	_add_setting_hint(sec_perf, "Caps active frame rate. 60 saves substantial mobile battery.")

	chk_vsync = CheckButton.new()
	chk_vsync.text = "VSync"
	chk_vsync.focus_mode = Control.FOCUS_NONE
	chk_vsync.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["vsync_enabled"] = on
		_apply_vsync_setting()
		_apply_active_fps_and_sleep()
		_sync_toolbar()
	)
	sec_perf.add_child(chk_vsync)
	_add_setting_hint(sec_perf, "Syncs frames to display refresh rate (desktop). Turn off if input feels delayed.")

	chk_fast_nav_low_res = CheckButton.new()
	chk_fast_nav_low_res.text = "Fast Pan/Zoom"
	chk_fast_nav_low_res.focus_mode = Control.FOCUS_NONE
	chk_fast_nav_low_res.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["fast_nav_low_res"] = on
		for c in canvases:
			c.set_fast_nav_low_res(on)
		_sync_toolbar()
	)
	sec_perf.add_child(chk_fast_nav_low_res)
	_add_setting_hint(sec_perf, "Show PDF previews while moving; render sharp after stopping.")

	var r_zs := _add_labeled_slider(sec_disp, "Zoom Speed", 1.03, 1.30, 0.01, 1.10, func(v: float):
		workspace_settings["zoom_step_factor"] = v
		_apply_global_setting("zoom_step_factor", v)
		lbl_zoom_step_val.text = "%.2fx" % v
	)
	slider_zoom_step = r_zs["slider"]
	lbl_zoom_step_val = r_zs["val"]

	var r_palm := _add_labeled_slider(sec_disp, "Palm Reject", 0.0, 1000.0, 50.0, 400.0, func(v: float):
		workspace_settings["palm_rejection_ms"] = int(v)
		_apply_global_setting("palm_rejection_ms", int(v))
		lbl_palm_ms_val.text = "%dms" % int(v)
	)
	slider_palm_ms = r_palm["slider"]
	lbl_palm_ms_val = r_palm["val"]

	var r_hm := _add_labeled_slider(sec_disp, "Hold Menu Delay", 0.10, 0.80, 0.02, 0.28, func(v: float):
		workspace_settings["touch_hold_menu_delay"] = v
		_apply_global_setting("touch_hold_menu_delay", v)
		lbl_hold_menu_delay_val.text = "%.2fs" % v
	)
	slider_hold_menu_delay = r_hm["slider"]
	lbl_hold_menu_delay_val = r_hm["val"]

	chk_touch_multitap = CheckButton.new()
	chk_touch_multitap.text = "2-Finger Undo / 3-Finger Redo"
	chk_touch_multitap.focus_mode = Control.FOCUS_NONE
	chk_touch_multitap.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["touch_multitap_undo_redo"] = on
		_apply_global_setting("touch_multitap_undo_redo", on)
	)
	sec_disp.add_child(chk_touch_multitap)

	chk_finger_draw = CheckButton.new()
	chk_finger_draw.text = "Finger Draw Mode (1-Finger Draw)"
	chk_finger_draw.focus_mode = Control.FOCUS_NONE
	chk_finger_draw.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["finger_draw_mode"] = on
		_apply_global_setting("finger_draw_mode", on)
		_sync_toolbar()
	)
	sec_disp.add_child(chk_finger_draw)

	var b_reset_view := Button.new()
	b_reset_view.text = "Reset View (100%)"
	b_reset_view.focus_mode = Control.FOCUS_NONE
	b_reset_view.pressed.connect(func():
		var c := get_active_canvas()
		if c != null:
			c.reset_view()
	)
	sec_disp.add_child(b_reset_view)

	# 6. Toolbar & Workspace
	var sec_ws := _make_settings_dropdown(_settings_root_vbox, "Toolbar & Workspace", false)

	var r_ui_scale := _add_labeled_slider(sec_ws, "Tab Bar & UI Scale", 0.50, 2.00, 0.05, 1.00, func(v: float):
		lbl_ui_scale_val.text = "%d%%" % roundi(v * 100.0)
		if not _ui_scale_dragging:
			_apply_ui_scale(v)
	)
	slider_ui_scale = r_ui_scale["slider"]
	lbl_ui_scale_val = r_ui_scale["val"]
	lbl_ui_scale_val.text = "100%"
	slider_ui_scale.drag_started.connect(func():
		_ui_scale_dragging = true
	)
	slider_ui_scale.drag_ended.connect(func(_changed: bool):
		_ui_scale_dragging = false
		_apply_ui_scale(slider_ui_scale.value)
	)

	var r_toolbar_scale := _add_labeled_slider(sec_ws, "Toolbar Scale", 0.50, 2.00, 0.05, 1.00, func(v: float):
		lbl_toolbar_scale_val.text = "%d%%" % roundi(v * 100.0)
		_apply_toolbar_scale(v)
	)
	slider_toolbar_scale = r_toolbar_scale["slider"]
	lbl_toolbar_scale_val = r_toolbar_scale["val"]
	lbl_toolbar_scale_val.text = "100%"
	slider_toolbar_scale.drag_started.connect(func():
		_toolbar_scale_dragging = true
	)
	slider_toolbar_scale.drag_ended.connect(func(_changed: bool):
		_toolbar_scale_dragging = false
		_apply_toolbar_scale(slider_toolbar_scale.value)
	)

	var b_flip_tb := Button.new()
	b_flip_tb.text = "Flip Toolbox (Horizontal / Vertical)"
	b_flip_tb.focus_mode = Control.FOCUS_NONE
	b_flip_tb.pressed.connect(_toggle_toolbox_orientation)
	sec_ws.add_child(b_flip_tb)

	var line_row := HBoxContainer.new()
	line_row.add_theme_constant_override("separation", 8)
	var line_lbl := Label.new()
	line_lbl.text = "Toolbar Lines"
	line_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_lbl.add_theme_font_size_override("font_size", 12)
	line_row.add_child(line_lbl)
	opt_toolbar_lines = OptionButton.new()
	opt_toolbar_lines.focus_mode = Control.FOCUS_NONE
	opt_toolbar_lines.add_item("Auto (1 Line Docked)", 0)
	opt_toolbar_lines.add_item("1 Line", 1)
	opt_toolbar_lines.add_item("2 Lines", 2)
	opt_toolbar_lines.item_selected.connect(func(idx: int):
		if _syncing_toolbar:
			return
		workspace_settings["toolbar_line_mode"] = idx
		_rebuild_toolbox_layout()
		_sync_toolbar()
	)
	line_row.add_child(opt_toolbar_lines)
	sec_ws.add_child(line_row)

	chk_toolbar_docking = CheckButton.new()
	chk_toolbar_docking.text = "Auto-Dock Toolbar to Edges"
	chk_toolbar_docking.button_pressed = bool(workspace_settings.get("toolbar_docking_enabled", true))
	chk_toolbar_docking.focus_mode = Control.FOCUS_NONE
	chk_toolbar_docking.toggled.connect(func(on: bool):
		workspace_settings["toolbar_docking_enabled"] = on
		if not on and _toolbox_dock_edge != "":
			_toolbox_dock_edge = ""
			toolbox_vertical = false
			_toolbox_has_custom_pos = false
			_rebuild_toolbox_layout()
			_layout_floating_hud()
		_sync_toolbar()
	)
	sec_ws.add_child(chk_toolbar_docking)

	chk_toolbar_edge_floating = CheckButton.new()
	chk_toolbar_edge_floating.text = "Keep Floating Style at Edges"
	chk_toolbar_edge_floating.button_pressed = bool(workspace_settings.get("toolbar_edge_floating", false))
	chk_toolbar_edge_floating.focus_mode = Control.FOCUS_NONE
	chk_toolbar_edge_floating.toggled.connect(func(on: bool):
		workspace_settings["toolbar_edge_floating"] = on
		_apply_toolbox_style()
		_layout_floating_hud()
		_sync_toolbar()
	)
	sec_ws.add_child(chk_toolbar_edge_floating)

	chk_toolbar_auto_fit_dims = CheckButton.new()
	chk_toolbar_auto_fit_dims.text = "Auto-Fit Lines to Screen Size"
	chk_toolbar_auto_fit_dims.button_pressed = bool(workspace_settings.get("toolbar_auto_fit_dimensions", true))
	chk_toolbar_auto_fit_dims.focus_mode = Control.FOCUS_NONE
	chk_toolbar_auto_fit_dims.toggled.connect(func(on: bool):
		workspace_settings["toolbar_auto_fit_dimensions"] = on
		_rebuild_toolbox_layout()
		_layout_floating_hud()
		_sync_toolbar()
	)
	sec_ws.add_child(chk_toolbar_auto_fit_dims)

	var b_edit_tb := Button.new()
	b_edit_tb.text = "Edit Toolbar (Reorder / Add / Remove)"
	b_edit_tb.focus_mode = Control.FOCUS_NONE
	b_edit_tb.pressed.connect(func():
		_hide_all_popups()
		_set_toolbar_edit_mode(true)
	)
	sec_ws.add_child(b_edit_tb)

	var b_reset_tb := Button.new()
	b_reset_tb.text = "Reset Toolbox Position"
	b_reset_tb.focus_mode = Control.FOCUS_NONE
	b_reset_tb.pressed.connect(func():
		_toolbox_dock_edge = ""
		toolbox_vertical = false
		_toolbox_has_custom_pos = false
		_rebuild_toolbox_layout()
		_sync_toolbar()
	)
	sec_ws.add_child(b_reset_tb)

	var b_fs := Button.new()
	b_fs.text = "Toggle Fullscreen (Ctrl+F)"
	b_fs.focus_mode = Control.FOCUS_NONE
	b_fs.pressed.connect(toggle_fullscreen)
	sec_ws.add_child(b_fs)
	_btn_fullscreen = b_fs

	btn_unsplit = Button.new()
	btn_unsplit.text = "Exit Split View"
	btn_unsplit.focus_mode = Control.FOCUS_NONE
	btn_unsplit.visible = false
	btn_unsplit.pressed.connect(func():
		_exit_split_keep(active_tab_idx)
		_hide_all_popups()
	)
	sec_ws.add_child(btn_unsplit)

	# Reorganize controls into cleaner logical sections
	if chk_dark_mode != null and chk_dark_mode.get_parent() != sec_theme:
		chk_dark_mode.reparent(sec_theme)
	if chk_dark_mode_invert_images != null and chk_dark_mode_invert_images.get_parent() != sec_theme:
		chk_dark_mode_invert_images.reparent(sec_theme)
	var r_dpc := _add_labeled_slider(sec_theme, "Dark PDF Crispness", 1.00, 2.20, 0.05, 1.55, func(v: float):
		workspace_settings["dark_pdf_contrast"] = v
		_apply_global_setting("dark_pdf_contrast", v)
		lbl_dark_pdf_contrast_val.text = "%.2f" % v
	)
	slider_dark_pdf_contrast = r_dpc["slider"]
	lbl_dark_pdf_contrast_val = r_dpc["val"]
	_add_setting_hint(sec_theme, "Sharpens dark-mode PDF text edges & reduces glow/fringing (higher = thinner, crisper text).")
	if r_ui_scale.has("row") and (r_ui_scale["row"] as Control).get_parent() != sec_theme:
		(r_ui_scale["row"] as Control).reparent(sec_theme)
	if r_toolbar_scale.has("row") and (r_toolbar_scale["row"] as Control).get_parent() != sec_theme:
		(r_toolbar_scale["row"] as Control).reparent(sec_theme)
	if chk_show_pen_tip != null and chk_show_pen_tip.get_parent() != sec_draw:
		chk_show_pen_tip.reparent(sec_draw)
	if chk_hide_cursor != null and chk_hide_cursor.get_parent() != sec_draw:
		chk_hide_cursor.reparent(sec_draw)

	# Reorder Settings dropdowns cleanly: Appearance -> Paper -> Drawing -> Eraser -> Touch/Nav -> Toolbar -> PDF -> Performance
	var desired_order := [
		"Appearance & Theme",
		"Cloud Sync (Nextcloud / WebDAV)",
		"Paper & Grid",
		"Drawing & Pen",
		"Eraser & Selection",
		"Touch, Stylus & Navigation",
		"Toolbar & Workspace",
		"PDF & Import",
		"Performance & Graphics"
	]
	var pos_i := 0
	for want_title in desired_order:
		for sec_entry in _dropdown_sections:
			if str(sec_entry.get("title", "")) == want_title and sec_entry.has("wrapper"):
				_settings_root_vbox.move_child(sec_entry["wrapper"], pos_i)
				pos_i += 1
				break

	var b_reset_def := Button.new()
	b_reset_def.text = "Reset Settings to Defaults"
	b_reset_def.focus_mode = Control.FOCUS_NONE
	b_reset_def.pressed.connect(_reset_settings_to_defaults)
	sec_ws.add_child(b_reset_def)

	canvas_area.add_child(settings_popup)


func _apply_global_setting(key: String, val) -> void:
	for c in canvases:
		if c == null:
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
				_sync_ios_status_bar()
			"dark_mode_invert_images": c.set_dark_mode_invert_images(bool(val))
			"dark_pdf_contrast": c.set_dark_pdf_contrast(float(val))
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
			"zoom_step_factor": c.zoom_step_factor = float(val)
			"palm_rejection_ms": c.palm_rejection_ms = int(val)
			"touch_hold_menu_delay": c.touch_hold_menu_delay = float(val)
			"finger_draw_mode": c.finger_draw_mode = bool(val)
			"touch_multitap_undo_redo": c.touch_multitap_undo_redo = bool(val)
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
	c.grid_shape_rows = clampi(int(s.get("grid_shape_rows", 4)), 1, 24)
	c.grid_shape_cols = clampi(int(s.get("grid_shape_cols", 4)), 1, 24)
	c.page_guide_mode = clampi(int(s.get("page_guide_mode", 0)), 0, 2)
	if not c.has_pdf_pages():
		c.pdf_margin_left = clampf(float(s.get("pdf_margin_left", 0.0)), 0.0, 1.5)
		c.pdf_margin_right = clampf(float(s.get("pdf_margin_right", 0.0)), 0.0, 1.5)
		c.pdf_margin_bottom = clampf(float(s.get("pdf_margin_bottom", 0.0)), 0.0, 1.5)
	c.hold_shape_enabled = bool(s.get("hold_shape_enabled", true))
	c.hold_shape_delay = float(s.get("hold_shape_delay", 0.45))
	c.dash_length_scale = float(s.get("dash_length_scale", 1.0))
	c.dash_gap_scale = float(s.get("dash_gap_scale", 1.0))
	c.highlighter_opacity = float(s.get("highlighter_opacity", 0.48))
	c.hull_highlighter_opacity = float(s.get("hull_highlighter_opacity", 0.48))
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
	c.selection_fill_enabled = bool(s.get("selection_fill_enabled", false))
	c.select_strokes = bool(s.get("select_strokes", true))
	c.select_highlights = bool(s.get("select_highlights", true))
	c.select_images = bool(s.get("select_images", true))
	c.select_pdfs = bool(s.get("select_pdfs", true))
	c.selection_rect_mode = bool(s.get("selection_rect_mode", false))
	c.set_dark_mode(bool(s.get("dark_mode", false)))
	c.set_dark_mode_invert_images(bool(s.get("dark_mode_invert_images", false)))
	c.set_dark_pdf_contrast(float(s.get("dark_pdf_contrast", 1.55)))
	c.selection_size_slider_mode = int(s.get("selection_size_slider_mode", int(InkCanvas.SliderPlacement.BOTH)))
	c.selection_opacity_slider_mode = int(s.get("selection_opacity_slider_mode", int(InkCanvas.SliderPlacement.BOTH)))
	c.rotate_zone_px = float(s.get("rotate_zone_px", 28.0))
	c.min_selection_box_px = maxf(0.0, float(s.get("min_selection_box_px", 60.0)))
	c.pdf_page_width = float(s.get("pdf_page_width", 850.0))
	c.pdf_page_gap = float(s.get("pdf_page_gap", 40.0))
	c.pdf_column_gap = float(s.get("pdf_column_gap", 28.0))
	c.hide_os_cursor = bool(s.get("hide_os_cursor", true))
	c.show_pen_tip = bool(s.get("show_pen_tip", true))
	c.zoom_step_factor = float(s.get("zoom_step_factor", 1.1))
	c.pan_inertia_enabled = bool(s.get("pan_inertia_enabled", true))
	c.pan_inertia_decay = float(s.get("pan_inertia_decay", 2.6))
	c.vertical_scroll_lock_enabled = bool(s.get("vertical_scroll_lock_enabled", true))
	c.vertical_scroll_lock_angle = float(s.get("vertical_scroll_lock_angle", 22.0))
	c.palm_rejection_ms = int(s.get("palm_rejection_ms", 400))
	c.touch_hold_menu_delay = float(s.get("touch_hold_menu_delay", 0.28))
	var def_finger := (OS.get_name() in ["Android", "iOS"] or (OS.get_name() == "Web" and DisplayServer.is_touchscreen_available()))
	c.finger_draw_mode = bool(s.get("finger_draw_mode", def_finger))
	c.touch_multitap_undo_redo = bool(s.get("touch_multitap_undo_redo", true))
	c.set_supersample(int(s.get("supersample", 2)))
	c.set_canvas_render_scale(float(s.get("canvas_render_scale", 1.0)))
	c.set_msaa_level(int(s.get("msaa_level", int(Viewport.MSAA_4X))))
	var def_laa := 1 if (OS.get_name() in ["Android", "iOS"]) else 2
	c.set_live_stroke_aa(int(s.get("live_stroke_aa", def_laa)))
	c.set_pdf_quality(int(s.get("pdf_quality", 2)))
	c.set_fast_nav_low_res(bool(s.get("fast_nav_low_res", false)))
	c.apply_pdf_perf_settings(s)
	c.apply_popup_toolbar_config(_get_popup_toolbar_config())
	c.set_theme_selection_handles(bool(s.get("theme_selection_handles", true)))


func _apply_performance_preset(preset_idx: int) -> void:
	var is_mob := OS.get_name() in ["Android", "iOS"]
	if preset_idx == 0:
		# High (Full quality)
		workspace_settings["canvas_render_scale"] = 1.0
		workspace_settings["supersample"] = 2
		workspace_settings["msaa_level"] = int(Viewport.MSAA_4X)
		workspace_settings["live_stroke_aa"] = 2
		workspace_settings["stroke_detail"] = 2
		workspace_settings["pdf_quality"] = 2
		workspace_settings["pdf_scale_mult"] = 1.0
		workspace_settings["pdf_max_zoom_scale"] = 6.0 if is_mob else 12.0
		workspace_settings["pdf_max_tex_side"] = 3072 if is_mob else 4096
		workspace_settings["pdf_deep_tiles_enabled"] = not is_mob
		workspace_settings["pdf_preload_pages"] = 2
		workspace_settings["pdf_cache_mb"] = 256
		workspace_settings["pdf_worker_threads"] = 3
		workspace_settings["pdf_zoom_debounce_ms"] = 120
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
		workspace_settings["stroke_detail"] = 1
		workspace_settings["pdf_quality"] = 1
		workspace_settings["pdf_scale_mult"] = 1.0
		workspace_settings["pdf_max_zoom_scale"] = 8.0
		workspace_settings["pdf_max_tex_side"] = 3072
		workspace_settings["pdf_deep_tiles_enabled"] = not is_mob
		workspace_settings["pdf_preload_pages"] = 1
		workspace_settings["pdf_cache_mb"] = 160
		workspace_settings["pdf_worker_threads"] = 2
		workspace_settings["pdf_zoom_debounce_ms"] = 140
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
		workspace_settings["stroke_detail"] = 1
		workspace_settings["pdf_quality"] = 1
		workspace_settings["pdf_scale_mult"] = 0.9
		workspace_settings["pdf_max_zoom_scale"] = 5.0
		workspace_settings["pdf_max_tex_side"] = 2048
		workspace_settings["pdf_deep_tiles_enabled"] = false
		workspace_settings["pdf_preload_pages"] = 1
		workspace_settings["pdf_cache_mb"] = 128
		workspace_settings["pdf_worker_threads"] = 1
		workspace_settings["pdf_zoom_debounce_ms"] = 180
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
		workspace_settings["canvas_render_scale"] = 0.90
		workspace_settings["supersample"] = 1
		workspace_settings["msaa_level"] = int(Viewport.MSAA_2X)
		workspace_settings["live_stroke_aa"] = 1
		workspace_settings["stroke_detail"] = 0
		workspace_settings["pdf_quality"] = 0
		workspace_settings["pdf_scale_mult"] = 0.80
		workspace_settings["pdf_max_zoom_scale"] = 4.0
		workspace_settings["pdf_max_tex_side"] = 2048
		workspace_settings["pdf_deep_tiles_enabled"] = false
		workspace_settings["pdf_preload_pages"] = 0
		workspace_settings["pdf_cache_mb"] = 64
		workspace_settings["pdf_worker_threads"] = 1
		workspace_settings["pdf_zoom_debounce_ms"] = 200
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
		workspace_settings["stroke_detail"] = 0
		workspace_settings["pdf_quality"] = 0
		workspace_settings["pdf_scale_mult"] = 0.70
		workspace_settings["pdf_max_zoom_scale"] = 3.0
		workspace_settings["pdf_max_tex_side"] = 1536
		workspace_settings["pdf_deep_tiles_enabled"] = false
		workspace_settings["pdf_preload_pages"] = 0
		workspace_settings["pdf_cache_mb"] = 48
		workspace_settings["pdf_worker_threads"] = 1
		workspace_settings["pdf_zoom_debounce_ms"] = 260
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
	if is_equal_approx(rs, 0.90) and ss == 1 and ms == int(Viewport.MSAA_2X) and sd == 0 and pq == 0 and fn and fps == 60 and pi and not su and pp == 0 and not les:
		return 3
	if is_equal_approx(rs, 0.75) and ss == 1 and ms == int(Viewport.MSAA_DISABLED) and sd == 0 and pq == 0 and fn and les:
		return 4
	return 5


func _load_ui_font(font_id: String) -> Font:
	if font_id == "default" or not UI_FONT_PATHS.has(font_id):
		return null
	if _font_cache.has(font_id):
		return _font_cache[font_id]
	var fpath := str(UI_FONT_PATHS[font_id])
	if ResourceLoader.exists(fpath):
		var res := load(fpath)
		if res is FontFile:
			var ff := res as FontFile
			ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			ff.hinting = TextServer.HINTING_LIGHT
			ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
			ff.generate_mipmaps = false
			var fv := FontVariation.new()
			fv.base_font = ff
			if font_id in ["grotesk", "rounded", "serif"]:
				fv.variation_opentype = {2003265652: 500}
			_font_cache[font_id] = fv
			return fv
		elif res is Font:
			_font_cache[font_id] = res
			return res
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
	UiIcons.update_theme_corner_detail(theme, detail, (1.2 if smooth_ui and btn_rad > 0 else 0.0))


func _apply_theme_decorations_only() -> void:
	var pal := _get_active_theme_def()
	var show_decor := bool(workspace_settings.get("theme_decorations", true))
	var whimsy := str(pal.get("whimsy", "")) if show_decor else ""
	_update_settings_decorations(whimsy)
	_rebuild_theme_canvas_badge(pal, whimsy)
	if notes_manager != null:
		notes_manager.apply_decorations_only(pal, show_decor)


func _update_settings_decorations(whimsy: String) -> void:
	if _settings_accent_bar != null:
		if whimsy == "cassette":
			_settings_accent_bar.custom_minimum_size = Vector2(0, 4)
			_settings_accent_bar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			_settings_accent_bar.stretch_mode = TextureRect.STRETCH_SCALE
			_settings_accent_bar.texture = UiIcons.make_pixel_charm_icon("cassette_rainbow", 120.0)
			_settings_accent_bar.visible = true
		elif whimsy == "retro_8bitdo":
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
		elif whimsy == "cassette":
			var tr := TextureRect.new()
			tr.texture = UiIcons.make_pixel_charm_icon("cassette_tape", 28.0)
			tr.custom_minimum_size = Vector2(28, 18)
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


func _style_lazy_popup(popup_node: PanelContainer) -> void:
	if popup_node == null:
		return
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
		if sb != null:
			sb.bg_color = hud_bg
			sb.border_color = border_col
			sb.set_border_width_all(bw)
			sb.set_corner_radius_all(hud_rad)
			sb.shadow_size = sh_sz
			sb.shadow_offset = sh_off
			sb.shadow_color = sh_col
	for sec_entry in _dropdown_sections:
		if sec_entry.has("header_style"):
			var hs: StyleBoxFlat = sec_entry["header_style"]
			hs.bg_color = Color(0, 0, 0, 0.055) if is_light else Color(1, 1, 1, 0.08)
			hs.set_corner_radius_all(btn_rad)
	var show_decor := bool(workspace_settings.get("theme_decorations", true))
	var whimsy := str(pal.get("whimsy", "")) if show_decor else ""
	if popup_node == settings_popup:
		_update_settings_decorations(whimsy)
	elif popup_node == color_popup:
		_apply_color_popup_quick_styles()
	elif popup_node == pdf_outline_popup:
		_update_pdf_outline_pin_style()
	UiIcons.refresh_tree_icons(popup_node)
	popup_node.set_meta("_icon_epoch", _ui_icon_epoch)


func _apply_ui_theme_and_icons() -> void:
	if _is_initializing:
		return
	var pal := _get_active_theme_def()
	var is_light := bool(pal.get("is_light", false))
	var icon_hex := str(pal.get("icon_hex", ""))
	var icon_set := str(workspace_settings.get("icon_set", "lucide"))
	var icons_changed := (UiIcons.light_ui_mode != is_light) or (UiIcons.custom_mono_hex != icon_hex) or (UiIcons.current_icon_set != icon_set)
	UiIcons.set_light_ui_mode(is_light, icon_hex)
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
	var aa_sz := 1.2 if (smooth_ui and btn_rad > 0) else 0.0
	var font_id := str(workspace_settings.get("ui_font", "default"))
	if theme == null:
		UiIcons.apply_smooth_theme(self, detail, aa_sz)
		_theme_boxes_initialized = false
		_th_last_detail = detail
		_th_last_aa = aa_sz
	elif _th_last_detail != detail or not is_equal_approx(_th_last_aa, aa_sz):
		UiIcons.update_theme_corner_detail(theme, detail, aa_sz)
		_th_last_detail = detail
		_th_last_aa = aa_sz

	if theme != null:
		if _th_last_font_id != font_id:
			_th_last_font_id = font_id
			theme.default_font = _load_ui_font(font_id)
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
		var btn_bw := bw if (bw > 1 or is_light or hud_rad == 0) else 0
		var btn_press := btn_hover.darkened(0.06) if is_light else btn_hover.lightened(0.08)
		for tn in ["Button", "CheckButton", "OptionButton", "MenuButton"]:
			for state_name in ["normal", "hover", "pressed", "focus"]:
				var sb := theme.get_stylebox(state_name, tn)
				if sb is StyleBoxFlat:
					var sf := sb as StyleBoxFlat
					sf.set_corner_radius_all(btn_rad)
					sf.set_border_width_all(btn_bw)
					sf.border_color = accent_col if (state_name == "hover" or state_name == "pressed") else border_col_t
					if state_name == "normal":
						sf.bg_color = btn_bg
					elif state_name == "hover":
						sf.bg_color = btn_hover
					elif state_name == "pressed":
						sf.bg_color = btn_press
		var sb_pop := theme.get_stylebox("panel", "PopupMenu")
		if sb_pop is StyleBoxFlat:
			var sp := sb_pop as StyleBoxFlat
			sp.bg_color = pal["hud_bg"]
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

		var sharp_widgets := (btn_rad <= 2)
		var w_aa := 1.0 if not sharp_widgets else 0.0
		var sb_rad := 0 if btn_rad == 0 else (2 if btn_rad <= 2 else 5)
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
		_th_sl_track.set_corner_radius_all(btn_rad if btn_rad <= 4 else 4)

		UiIcons.smooth_stylebox(_th_sl_fill, detail, w_aa)
		_th_sl_fill.bg_color = accent_col
		_th_sl_fill.border_color = accent_col
		_th_sl_fill.set_border_width_all(1)
		_th_sl_fill.set_corner_radius_all(btn_rad if btn_rad <= 4 else 4)

		var grab_fill: Color = pal["tab_active_bg"] if is_light else txt_col
		var grab_rad := 0 if btn_rad == 0 else (2 if btn_rad <= 2 else 7)
		var grab_key := "%s|%s|%s|%d" % [grab_fill.to_html(false), accent_col.to_html(false), txt_col.to_html(false), grab_rad]
		if _th_last_grab_key != grab_key:
			_th_last_grab_key = grab_key
			theme.set_icon("grabber", "HSlider", UiIcons.make_slider_grabber(grab_fill, accent_col, grab_rad, false))
			theme.set_icon("grabber_highlight", "HSlider", UiIcons.make_slider_grabber(accent_col, txt_col, grab_rad, true))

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

		UiIcons.smooth_stylebox(_th_le_n, detail, w_aa)
		_th_le_n.bg_color = pal["tab_active_bg"]
		_th_le_n.border_color = border_col_t
		_th_le_n.set_border_width_all(bw)
		_th_le_n.set_corner_radius_all(btn_rad)
		UiIcons.smooth_stylebox(_th_le_f, detail, w_aa)
		_th_le_f.bg_color = pal["tab_active_bg"]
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
		_th_sc_bg.bg_color = Color(pal["tab_inactive_bg"].r, pal["tab_inactive_bg"].g, pal["tab_inactive_bg"].b, 0.45)
		_th_sc_bg.set_corner_radius_all(sb_rad)
		UiIcons.smooth_stylebox(_th_sc_grab, detail, sc_aa)
		_th_sc_grab.bg_color = Color(txt_col.r, txt_col.g, txt_col.b, 0.30)
		_th_sc_grab.set_corner_radius_all(sb_rad)
		UiIcons.smooth_stylebox(_th_sc_grab_h, detail, sc_aa)
		_th_sc_grab_h.bg_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.72)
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
			_th_pe_n.bg_color = pal["tab_active_bg"]
			_th_pe_n.border_color = border_col_t
			_th_pe_n.set_border_width_all(bw)
			_th_pe_n.set_corner_radius_all(btn_rad)
			UiIcons.smooth_stylebox(_th_pe_f, detail, w_aa)
			_th_pe_f.bg_color = pal["tab_active_bg"]
			_th_pe_f.border_color = accent_col
			_th_pe_f.set_border_width_all(maxi(2, bw))
			_th_pe_f.set_corner_radius_all(btn_rad)

	if _tab_drop_indicator != null:
		_tab_drop_indicator.color = pal["accent"]

	for sec_entry in _dropdown_sections:
		if sec_entry.has("header_style"):
			var hs: StyleBoxFlat = sec_entry["header_style"]
			hs.bg_color = Color(0, 0, 0, 0.055) if is_light else Color(1, 1, 1, 0.08)
			hs.set_corner_radius_all(btn_rad)

	var show_decor := bool(workspace_settings.get("theme_decorations", true))
	var whimsy := str(pal.get("whimsy", "")) if show_decor else ""
	_update_settings_decorations(whimsy)
	_rebuild_theme_canvas_badge(pal, whimsy)

	var hud_bg: Color = pal["hud_bg"]
	var border_col: Color = pal["border"]
	for sb in _hud_styles:
		if sb != null:
			sb.bg_color = hud_bg
			sb.border_color = border_col
			sb.set_border_width_all(bw)
			sb.set_corner_radius_all(hud_rad)
			sb.shadow_size = sh_sz
			sb.shadow_offset = sh_off
			sb.shadow_color = sh_col
	if _toolbox_style_docked != null:
		_toolbox_style_docked.bg_color = pal["docked_bg"]
		_toolbox_style_docked.border_color = border_col
	if _tab_panel_style != null:
		_tab_panel_style.bg_color = pal["tab_bg"]
	if _single_tab_chip_style != null:
		_single_tab_chip_style.bg_color = pal["tab_active_bg"]
		_single_tab_chip_style.border_color = pal["accent"]
		_single_tab_chip_style.set_border_width_all(bw)
		_single_tab_chip_style.border_width_bottom = maxi(2, bw)
		_single_tab_chip_style.set_corner_radius_all(hud_rad)
		_single_tab_chip_style.shadow_size = sh_sz
		_single_tab_chip_style.shadow_offset = sh_off
		_single_tab_chip_style.shadow_color = sh_col
	if notes_manager != null:
		notes_manager.apply_ui_theme(pal, show_decor)
	for c in canvases:
		if is_instance_valid(c):
			c.apply_ui_theme(pal, false)
	if not canvases.is_empty():
		_rebuild_tabs_ui()
	for prev in size_preset_previews:
		if prev != null:
			prev.queue_redraw()
	_pdf_outline_built_sig = ""
	if icons_changed:
		_ui_icon_epoch += 1
		UiIcons.refresh_tree_icons(self, true)
	if _pdf_outline_grip_bl != null:
		_pdf_outline_grip_bl.queue_redraw()
	if _pdf_outline_grip_br != null:
		_pdf_outline_grip_br.queue_redraw()
	_apply_color_popup_quick_styles()
	_update_pdf_outline_pin_style()
	if edit_pdf_page != null:
		_update_pdf_page_edit_width(edit_pdf_page.text)
	if tool_popup != null and tool_popup.visible:
		_sync_tool_popup_slider_alignment()
		tool_popup.reset_size()
	_layout_theme_canvas_badge()


func _rebuild_theme_canvas_badge(pal: Dictionary, whimsy: String) -> void:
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
		_theme_canvas_badge_style.bg_color = Color(bg.r, bg.g, bg.b, minf(bg.a, 0.90))
		_theme_canvas_badge_style.border_color = pal["border"]
		_theme_canvas_badge_style.set_border_width_all(bw)
		_theme_canvas_badge_style.set_corner_radius_all(hud_rad)
		_theme_canvas_badge_style.shadow_size = int(pal.get("shadow_size", 0))
		_theme_canvas_badge_style.shadow_offset = pal.get("shadow_offset", Vector2.ZERO)
		_theme_canvas_badge_style.shadow_color = pal.get("shadow_color", Color(0, 0, 0, 0))

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	_theme_canvas_badge_box.add_child(row)

	if whimsy == "retro_8bitdo":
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
	elif whimsy == "cassette":
		var tp := TextureRect.new()
		tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tp.texture = UiIcons.make_pixel_charm_icon("cassette_tape", 34.0)
		tp.custom_minimum_size = Vector2(34, 20)
		tp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(tp)
		var lb := Label.new()
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.text = "C-90"
		lb.add_theme_font_size_override("font_size", 11)
		row.add_child(lb)
		var bar := TextureRect.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.texture = UiIcons.make_pixel_charm_icon("cassette_rainbow", 120.0)
		bar.custom_minimum_size = Vector2(0, 4)
		bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bar.stretch_mode = TextureRect.STRETCH_SCALE
		_theme_canvas_badge_box.add_child(bar)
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


func _apply_runtime_performance_settings(rebuild_strokes: bool = false, full_theme_apply: bool = false) -> void:
	var prev_detail := Stroke.mesh_detail_level
	var new_detail := clampi(int(workspace_settings.get("stroke_detail", 2)), 0, 2)
	Stroke.set_mesh_detail_level(new_detail)
	_apply_vsync_setting()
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
	_sync_toolbar()
	call_deferred("_on_ui_scale_applied")


func _on_ui_scale_applied() -> void:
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
		_apply_outline_popup_size(pdf_outline_popup.size)


func _reset_settings_to_defaults() -> void:
	workspace_settings = _get_default_settings()
	_apply_runtime_performance_settings(true, true)
	for c in canvases:
		_apply_all_settings_to_canvas(c, true)
		c._refresh()
	_apply_ui_scale(float(workspace_settings.get("ui_scale", 1.0)))
	_apply_toolbar_scale(float(workspace_settings.get("toolbar_scale", 1.0)))
	_sync_toolbar()


func _clamp_settings_popup_size() -> void:
	if settings_popup == null or _settings_scroll == null or canvas_area == null:
		return
	var max_w := minf(310.0, maxf(220.0, canvas_area.size.x - 40.0))
	var max_h := maxf(180.0, minf(520.0, canvas_area.size.y - 80.0))
	var content_h := _settings_root_vbox.get_combined_minimum_size().y + 6.0 if _settings_root_vbox != null else max_h
	_settings_scroll.custom_minimum_size = Vector2(max_w, minf(content_h, max_h))
	settings_popup.reset_size()
	if settings_popup.visible and btn_settings != null:
		_position_popup_near(settings_popup, btn_settings)


func _any_popup_visible() -> bool:
	return (
		(tool_popup != null and tool_popup.visible)
		or (insert_popup != null and insert_popup.visible)
		or (color_popup != null and color_popup.visible)
		or (color_palette_popup != null and color_palette_popup.visible)
		or (settings_popup != null and settings_popup.visible)
		or (export_pdf_popup != null and export_pdf_popup.visible)
		or (toolbar_settings_popup != null and toolbar_settings_popup.visible)
		or (outline_settings_popup != null and outline_settings_popup.visible)
		or (tabbar_settings_popup != null and tabbar_settings_popup.visible)
		or (pdf_outline_popup != null and pdf_outline_popup.visible and not _pdf_outline_pinned)
	)


func _hide_all_popups(force_outline: bool = false) -> void:
	_popup_mode = ""
	_popup_preset_idx = -1
	_popup_group_id = ""
	_color_popup_mode = ""
	_color_popup_idx = -1
	_color_popup_anchor = null
	if tool_popup != null:
		tool_popup.visible = false
	if insert_popup != null:
		insert_popup.visible = false
	if stamp_popup != null:
		stamp_popup.visible = false
	if color_popup != null:
		color_popup.visible = false
	if color_palette_popup != null:
		color_palette_popup.visible = false
	_pal_drag_active = false
	_pal_drag_scrolled = false
	_pal_drag_touch_idx = -1
	if settings_popup != null:
		settings_popup.visible = false
	if export_pdf_popup != null:
		export_pdf_popup.visible = false
	if toolbar_settings_popup != null:
		toolbar_settings_popup.visible = false
	if outline_settings_popup != null:
		outline_settings_popup.visible = false
	if tabbar_settings_popup != null:
		tabbar_settings_popup.visible = false
	if pdf_outline_popup != null and (force_outline or not _pdf_outline_pinned):
		pdf_outline_popup.visible = false
	_pdf_outline_resizing = false
	_outline_drag_active = false
	_outline_drag_scrolled = false
	_outline_drag_touch_idx = -1


func _setup_toolbar_settings_popup() -> void:
	toolbar_settings_popup = PanelContainer.new()
	toolbar_settings_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	toolbar_settings_popup.visible = false
	toolbar_settings_popup.add_theme_stylebox_override("panel", _make_hud_style(10, 12, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.custom_minimum_size = Vector2(250, 0)
	toolbar_settings_popup.add_child(v)

	var lbl := Label.new()
	lbl.text = "Toolbar Settings"
	lbl.add_theme_font_size_override("font_size", 13)
	v.add_child(lbl)

	var r_sc := _add_labeled_slider(v, "Toolbar Scale", 0.50, 2.00, 0.05, 1.00, func(val: float):
		lbl_tb_quick_scale_val.text = "%d%%" % roundi(val * 100.0)
		_apply_toolbar_scale(val)
	)
	slider_tb_quick_scale = r_sc["slider"]
	lbl_tb_quick_scale_val = r_sc["val"]
	slider_tb_quick_scale.drag_started.connect(func(): _toolbar_scale_dragging = true)
	slider_tb_quick_scale.drag_ended.connect(func(_changed: bool):
		_toolbar_scale_dragging = false
		_apply_toolbar_scale(slider_tb_quick_scale.value)
	)

	var line_row := HBoxContainer.new()
	line_row.add_theme_constant_override("separation", 8)
	var line_lbl := Label.new()
	line_lbl.text = "Lines"
	line_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_lbl.add_theme_font_size_override("font_size", 12)
	line_row.add_child(line_lbl)
	opt_tb_quick_lines = OptionButton.new()
	opt_tb_quick_lines.focus_mode = Control.FOCUS_NONE
	opt_tb_quick_lines.add_item("Auto (1 Line Docked)", 0)
	opt_tb_quick_lines.add_item("1 Line", 1)
	opt_tb_quick_lines.add_item("2 Lines", 2)
	opt_tb_quick_lines.item_selected.connect(func(idx: int):
		if _syncing_toolbar:
			return
		workspace_settings["toolbar_line_mode"] = idx
		_rebuild_toolbox_layout()
		_sync_toolbar()
	)
	line_row.add_child(opt_tb_quick_lines)
	v.add_child(line_row)

	chk_tb_quick_dock = CheckButton.new()
	chk_tb_quick_dock.text = "Auto-Dock Toolbar to Edges"
	chk_tb_quick_dock.focus_mode = Control.FOCUS_NONE
	chk_tb_quick_dock.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["toolbar_docking_enabled"] = on
		if not on and _toolbox_dock_edge != "":
			_toolbox_dock_edge = ""
			toolbox_vertical = false
			_rebuild_toolbox_layout()
		_sync_toolbar()
	)
	v.add_child(chk_tb_quick_dock)

	chk_tb_quick_edge_float = CheckButton.new()
	chk_tb_quick_edge_float.text = "Float Toolbar at Screen Edges"
	chk_tb_quick_edge_float.focus_mode = Control.FOCUS_NONE
	chk_tb_quick_edge_float.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["toolbar_edge_floating"] = on
		_rebuild_toolbox_layout()
		_layout_floating_hud()
		_sync_toolbar()
	)
	v.add_child(chk_tb_quick_edge_float)

	chk_tb_quick_autofit = CheckButton.new()
	chk_tb_quick_autofit.text = "Auto-Fit Lines to Screen Size"
	chk_tb_quick_autofit.focus_mode = Control.FOCUS_NONE
	chk_tb_quick_autofit.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["toolbar_auto_fit_dimensions"] = on
		_rebuild_toolbox_layout()
		_layout_floating_hud()
		_sync_toolbar()
	)
	v.add_child(chk_tb_quick_autofit)

	var b_edit := Button.new()
	b_edit.text = "Edit Toolbar"
	b_edit.focus_mode = Control.FOCUS_NONE
	b_edit.pressed.connect(func():
		_hide_all_popups()
		_set_toolbar_edit_mode(true)
	)
	v.add_child(b_edit)

	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 6)
	var b_flip := Button.new()
	b_flip.text = "Flip (H / V)"
	b_flip.focus_mode = Control.FOCUS_NONE
	b_flip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_flip.pressed.connect(func():
		_toggle_toolbox_orientation()
	)
	act.add_child(b_flip)
	var b_rst := Button.new()
	b_rst.text = "Reset Position"
	b_rst.focus_mode = Control.FOCUS_NONE
	b_rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_rst.pressed.connect(func():
		_toolbox_dock_edge = ""
		_toolbox_has_custom_pos = false
		toolbox_vertical = false
		_rebuild_toolbox_layout()
		_layout_floating_hud()
		_sync_toolbar()
	)
	act.add_child(b_rst)
	v.add_child(act)
	canvas_area.add_child(toolbar_settings_popup)


func _open_toolbar_settings_popup() -> void:
	if toolbar_settings_popup == null:
		_setup_toolbar_settings_popup()
		_style_lazy_popup(toolbar_settings_popup)
	if toolbar_settings_popup == null or btn_drag_grip == null:
		return
	_hide_all_popups()
	_sync_toolbar()
	_position_popup_near(toolbar_settings_popup, btn_drag_grip)


func _setup_outline_settings_popup() -> void:
	outline_settings_popup = PanelContainer.new()
	outline_settings_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	outline_settings_popup.visible = false
	outline_settings_popup.add_theme_stylebox_override("panel", _make_hud_style(10, 12, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.custom_minimum_size = Vector2(230, 0)
	outline_settings_popup.add_child(v)

	var lbl := Label.new()
	lbl.text = "Outline Settings"
	lbl.add_theme_font_size_override("font_size", 13)
	v.add_child(lbl)

	var r_fs := _add_labeled_slider(v, "Font Size", 8.0, 20.0, 1.0, 11.0, func(val: float):
		_apply_outline_font_size(roundi(val))
	)
	slider_ol_quick_font = r_fs["slider"]
	lbl_ol_quick_font_val = r_fs["val"]
	lbl_ol_quick_font_val.text = "11px"

	chk_ol_quick_pin = CheckButton.new()
	chk_ol_quick_pin.text = "Pin Outline Open"
	chk_ol_quick_pin.focus_mode = Control.FOCUS_NONE
	chk_ol_quick_pin.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		_pdf_outline_pinned = on
		_update_pdf_outline_pin_style()
	)
	v.add_child(chk_ol_quick_pin)

	chk_ol_show_top_add = CheckButton.new()
	chk_ol_show_top_add.text = "Show '+' Button in Top Bar"
	chk_ol_show_top_add.focus_mode = Control.FOCUS_NONE
	chk_ol_show_top_add.button_pressed = bool(workspace_settings.get("show_top_add_outline_btn", true))
	chk_ol_show_top_add.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["show_top_add_outline_btn"] = on
		_save_workspace()
		_sync_pdf_nav_ui()
	)
	v.add_child(chk_ol_show_top_add)

	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 4)
	var b_rst := Button.new()
	b_rst.text = "Reset Size"
	b_rst.focus_mode = Control.FOCUS_NONE
	b_rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_rst.pressed.connect(func():
		_pdf_outline_custom_size = Vector2.ZERO
		workspace_settings["outline_popup_w"] = 0.0
		workspace_settings["outline_popup_h"] = 0.0
		if pdf_outline_popup != null and pdf_outline_popup.visible:
			_apply_outline_popup_size(Vector2(300.0, 360.0))
	)
	act.add_child(b_rst)
	var b_exp := Button.new()
	b_exp.text = "Expand"
	b_exp.focus_mode = Control.FOCUS_NONE
	b_exp.pressed.connect(func(): _set_all_pdf_outline_collapsed(false))
	act.add_child(b_exp)
	var b_col := Button.new()
	b_col.text = "Collapse"
	b_col.focus_mode = Control.FOCUS_NONE
	b_col.pressed.connect(func(): _set_all_pdf_outline_collapsed(true))
	act.add_child(b_col)
	v.add_child(act)
	canvas_area.add_child(outline_settings_popup)


func _open_outline_settings_popup() -> void:
	if outline_settings_popup == null:
		_setup_outline_settings_popup()
		_style_lazy_popup(outline_settings_popup)
	if outline_settings_popup == null or pdf_outline_popup == null:
		return
	var was_open := pdf_outline_popup.visible
	_hide_all_popups()
	if was_open:
		pdf_outline_popup.visible = true
	_sync_toolbar()
	_position_popup_near(outline_settings_popup, pdf_outline_popup)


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
	lbl.text = "Tab Bar Settings"
	lbl.add_theme_font_size_override("font_size", 13)
	v.add_child(lbl)

	var r_sc := _add_labeled_slider(v, "Tab Bar & UI Scale", 0.50, 2.00, 0.05, 1.00, func(val: float):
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

	chk_tab_compact = CheckButton.new()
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

	chk_tab_hide_single = CheckButton.new()
	chk_tab_hide_single.text = "Hide Tab Bar with 1 Note"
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

	chk_tab_show_close = CheckButton.new()
	chk_tab_show_close.text = "Show Close Buttons on Tabs"
	chk_tab_show_close.focus_mode = Control.FOCUS_NONE
	chk_tab_show_close.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["tab_show_close_btn"] = on
		_rebuild_tabs_ui()
	)
	v.add_child(chk_tab_show_close)

	chk_tab_show_rename = CheckButton.new()
	chk_tab_show_rename.text = "Show Rename Buttons on Tabs"
	chk_tab_show_rename.focus_mode = Control.FOCUS_NONE
	chk_tab_show_rename.toggled.connect(func(on: bool):
		if _syncing_toolbar:
			return
		workspace_settings["tab_show_rename_btn"] = on
		_rebuild_tabs_ui()
	)
	v.add_child(chk_tab_show_rename)

	var r_hd := _add_labeled_slider(v, "Tab Hold-to-Drag", 0.10, 0.60, 0.05, 0.25, func(val: float):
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
					_tab_bar_scroll_start_val = tab_scroll.scroll_horizontal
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
	var mode_labels := ["Auto", "Fit Page", "A4 Pages", "Expanded PDF"]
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

	chk_export_pdf_bg = CheckButton.new()
	chk_export_pdf_bg.text = "Include Paper Color & Grid"
	chk_export_pdf_bg.focus_mode = Control.FOCUS_NONE
	chk_export_pdf_bg.button_pressed = true
	ev.add_child(chk_export_pdf_bg)

	chk_export_pdf_border = CheckButton.new()
	chk_export_pdf_border.text = "Add Page Border / Margin"
	chk_export_pdf_border.focus_mode = Control.FOCUS_NONE
	chk_export_pdf_border.button_pressed = true
	ev.add_child(chk_export_pdf_border)

	chk_export_pdf_const_w = CheckButton.new()
	chk_export_pdf_const_w.text = "Constant Page Width"
	chk_export_pdf_const_w.focus_mode = Control.FOCUS_NONE
	chk_export_pdf_const_w.button_pressed = false
	ev.add_child(chk_export_pdf_const_w)

	chk_export_pdf_annotated = CheckButton.new()
	chk_export_pdf_annotated.text = "Export Annotated PDF Pages Only"
	chk_export_pdf_annotated.focus_mode = Control.FOCUS_NONE
	chk_export_pdf_annotated.button_pressed = false
	ev.add_child(chk_export_pdf_annotated)

	chk_export_pdf_light = CheckButton.new()
	chk_export_pdf_light.text = "Force Light Mode Paper on Export"
	chk_export_pdf_light.focus_mode = Control.FOCUS_NONE
	chk_export_pdf_light.button_pressed = true
	ev.add_child(chk_export_pdf_light)

	var pr_row := HBoxContainer.new()
	pr_row.add_theme_constant_override("separation", 6)
	var lbl_pr := Label.new()
	lbl_pr.text = "Page Range"
	lbl_pr.custom_minimum_size = Vector2(90, 0)
	pr_row.add_child(lbl_pr)
	edit_export_pdf_range = LineEdit.new()
	edit_export_pdf_range.placeholder_text = "All (e.g. 1-3, 5)"
	edit_export_pdf_range.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pr_row.add_child(edit_export_pdf_range)
	ev.add_child(pr_row)

	export_pdf_pad_row = HBoxContainer.new()
	export_pdf_pad_row.add_theme_constant_override("separation", 6)
	var lbl_sp := Label.new()
	lbl_sp.text = "Side Padding"
	lbl_sp.custom_minimum_size = Vector2(90, 0)
	export_pdf_pad_row.add_child(lbl_sp)
	slider_export_pdf_side_pad = HSlider.new()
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
	b_save.text = "Choose File & Export..."
	b_save.focus_mode = Control.FOCUS_NONE
	b_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_save.pressed.connect(_open_export_pdf_file_dialog)
	btn_row.add_child(b_save)

	canvas_area.add_child(export_pdf_popup)
	_sync_export_pdf_buttons()


func _sync_export_pdf_buttons() -> void:
	for i in range(export_mode_buttons.size()):
		var active: bool = (_export_pdf_mode == EXPORT_PDF_MODES[i])
		export_mode_buttons[i].modulate = Color(1.35, 1.35, 1.35) if active else Color(1, 1, 1, 0.65)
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


func _open_export_pdf_file_dialog() -> void:
	var c := get_active_canvas()
	if c == null:
		return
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
			var res := PDFExporterRes.export_canvas_to_pdf(active_c, target_path, _get_export_pdf_options())
			if bool(res.get("ok", false)):
				if lbl_export_pdf_status != null:
					lbl_export_pdf_status.text = "Exported %d page(s) to %s" % [int(res["pages"]), target_path.get_file()]
			else:
				if lbl_export_pdf_status != null:
					lbl_export_pdf_status.text = "Export failed: %s" % str(res.get("error", "Unknown error"))
		)
		add_child(export_pdf_dialog)
	var raw_name := (c.current_note if not c.current_note.is_empty() else "note")
	var safe_name := raw_name.replace("/", "_").replace("\\", "_").replace(":", "_") + ".pdf"
	var default_name := safe_name
	if OS.get_name() == "iOS":
		var exp_dir := OS.get_user_data_dir().path_join("Exports")
		if not DirAccess.dir_exists_absolute(exp_dir):
			DirAccess.make_dir_recursive_absolute(exp_dir)
		var out_path := exp_dir.path_join(default_name)
		var res := PDFExporterRes.export_canvas_to_pdf(c, out_path, _get_export_pdf_options())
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
		var res := PDFExporterRes.export_canvas_to_pdf(c, tmp_path, _get_export_pdf_options())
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
	export_pdf_dialog.popup_file_dialog()


func _position_popup_near(popup: Control, anchor_ctrl: Control) -> void:
	if popup != null and int(popup.get_meta("_icon_epoch", -1)) != _ui_icon_epoch:
		UiIcons.refresh_tree_icons(popup)
		popup.set_meta("_icon_epoch", _ui_icon_epoch)
	popup.visible = true
	popup.reset_size()
	var cw := canvas_area.size.x
	var ch := canvas_area.size.y
	var area_origin := canvas_area.global_position
	var ar := anchor_ctrl.get_global_rect()
	ar.position -= area_origin
	var pop_size := popup.get_combined_minimum_size()
	if popup.size.x > pop_size.x:
		pop_size.x = popup.size.x
	if popup.size.y > pop_size.y:
		pop_size.y = popup.size.y

	var px := 8.0
	var py := 8.0
	if toolbox_vertical and floating_toolbox != null and (floating_toolbox.is_ancestor_of(anchor_ctrl) or anchor_ctrl == floating_toolbox):
		px = ar.position.x + ar.size.x + 8.0
		if px + pop_size.x > cw - 8.0:
			px = ar.position.x - pop_size.x - 8.0
		py = ar.position.y + (ar.size.y - pop_size.y) * 0.5
	else:
		px = ar.position.x + (ar.size.x - pop_size.x) * 0.5
		py = ar.position.y + ar.size.y + 8.0
		if py + pop_size.y > ch - 8.0:
			py = ar.position.y - pop_size.y - 8.0

	px = clampf(px, 8.0, maxf(8.0, cw - pop_size.x - 8.0))
	py = clampf(py, 8.0, maxf(8.0, ch - pop_size.y - 8.0))
	popup.position = Vector2(px, py)


func _toggle_insert_popup() -> void:
	if insert_popup == null:
		_setup_insert_popup()
		_style_lazy_popup(insert_popup)
	if insert_popup.visible:
		_hide_all_popups()
		return
	_hide_all_popups()
	_position_popup_near(insert_popup, btn_insert_plus)


func _toggle_settings_popup() -> void:
	if settings_popup == null:
		_setup_settings_popup()
		_style_lazy_popup(settings_popup)
		_populate_sync_ui_from_config()
	if settings_popup.visible:
		_hide_all_popups()
		return
	_hide_all_popups()
	_sync_toolbar()
	_clamp_settings_popup_size()
	_position_popup_near(settings_popup, btn_settings)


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
	if popup_group_row == null:
		return
	for ch in popup_group_row.get_children():
		popup_group_row.remove_child(ch)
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
		popup_group_row.add_child(b_eg)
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
		popup_group_row.add_child(tb)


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
	_hide_all_popups()
	if ct != -1 and ct != InkCanvas.Tool.SCREENSHOT and ct != InkCanvas.Tool.VERTICAL_SPACE:
		_toggle_tool_popup(ct as InkCanvas.Tool, anchor_btn)
		if act_tid.begins_with("shape_"):
			popup_shape_row.visible = false
			popup_shape_slots_row.visible = false
		if ct == InkCanvas.Tool.LASSO_SELECT:
			if popup_sel_mode_row != null:
				popup_sel_mode_row.visible = false
			if popup_sel_tb_row != null:
				popup_sel_tb_row.visible = false
	else:
		lbl_popup_title.text = _get_tool_id_label(act_tid) if not act_tid.is_empty() else str(grp.get("name", "Group"))
		popup_size_row.visible = false
		popup_smooth_row.visible = false
		popup_opacity_row.visible = false
		popup_eraser_mode_row.visible = false
		if popup_lasso_eraser_box != null:
			popup_lasso_eraser_box.visible = false
		chk_popup_eraser_hl.visible = false
		popup_select_box.visible = false
		popup_shape_row.visible = false
		popup_arrow_box.visible = false
		popup_shape_corner_row.visible = false
		if popup_coords_box != null:
			popup_coords_box.visible = false
		popup_shape_slots_row.visible = false
		if popup_preset_actions_row != null:
			popup_preset_actions_row.visible = false
		popup_hull_mode_row.visible = false
		popup_rect_hl_radius_row.visible = false
		popup_fill_box.visible = false
		popup_pen_box.visible = false
	_popup_mode = "group"
	_popup_group_id = gid
	_popup_anchor_btn = anchor_btn
	if popup_group_box != null:
		popup_group_box.visible = true
		_populate_popup_group_row(gid)
	tool_popup.reset_size()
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


func _sync_popup_save_preset_visibility() -> void:
	var can_save := (_popup_mode == "tool" and _active_tool_preset_id.is_empty())
	var is_compact := bool(workspace_settings.get("compact_save_preset_btn", false))
	if popup_save_preset_row != null:
		popup_save_preset_row.visible = (can_save and not is_compact)
	if btn_popup_save_preset_compact != null:
		btn_popup_save_preset_compact.visible = (can_save and is_compact)


func _toggle_tool_popup(tool_type: InkCanvas.Tool, anchor_btn: Button) -> void:
	_ensure_tool_popup()
	if tool_popup.visible and _popup_mode == "tool" and _popup_tool == tool_type and _popup_anchor_btn == anchor_btn:
		_hide_all_popups()
		return

	_hide_all_popups()
	_popup_mode = "tool"
	_popup_tool = tool_type
	_popup_preset_idx = -1
	_popup_anchor_btn = anchor_btn

	var c := get_active_canvas()
	if c == null:
		return
	var spec := _get_tool_size_spec(c)
	var cur_sz := _get_current_tool_size(c)

	if popup_group_box != null:
		popup_group_box.visible = false
	popup_hull_mode_row.visible = false
	popup_rect_hl_radius_row.visible = false
	popup_fill_box.visible = false
	popup_pen_box.visible = false
	popup_arrow_box.visible = false
	popup_shape_corner_row.visible = false
	if popup_coords_box != null:
		popup_coords_box.visible = false
	if popup_sel_mode_row != null:
		popup_sel_mode_row.visible = true
	if popup_sel_tb_row != null:
		popup_sel_tb_row.visible = true
	if popup_grid_box != null:
		popup_grid_box.visible = false
	_sync_popup_save_preset_visibility()
	if btn_popup_delete_preset != null:
		btn_popup_delete_preset.visible = (_popup_mode == "tool" and not _active_tool_preset_id.is_empty())
	popup_shape_slots_row.visible = false
	if popup_preset_actions_row != null:
		popup_preset_actions_row.visible = false
	if popup_lasso_eraser_box != null:
		popup_lasso_eraser_box.visible = false

	match tool_type:
		InkCanvas.Tool.PEN:
			lbl_popup_title.text = "Pen Settings"
			popup_size_row.visible = true
			popup_smooth_row.visible = true
			popup_opacity_row.visible = false
			popup_eraser_mode_row.visible = false
			chk_popup_eraser_hl.visible = false
			popup_select_box.visible = false
			popup_shape_row.visible = false
			popup_fill_box.visible = true
			chk_popup_fill.text = "Fill Stroke"
			popup_fill_opacity_row.visible = c.pen_fill_enabled
			popup_pen_box.visible = true
		InkCanvas.Tool.LINE:
			lbl_popup_title.text = "%s Settings" % str(SHAPE_MODE_NAMES.get(c.line_shape_mode, "Shape"))
			popup_size_row.visible = true
			popup_smooth_row.visible = false
			popup_opacity_row.visible = false
			popup_eraser_mode_row.visible = false
			chk_popup_eraser_hl.visible = false
			popup_select_box.visible = false
			popup_shape_row.visible = true
			popup_arrow_box.visible = (c.line_shape_mode == "arrow")
			popup_shape_corner_row.visible = (c.line_shape_mode == "rect" or c.line_shape_mode == "triangle")
			if popup_coords_box != null:
				popup_coords_box.visible = (c.line_shape_mode == "coords")
			popup_shape_slots_row.visible = true
			popup_fill_box.visible = (c.line_shape_mode != "coords")
			chk_popup_fill.text = "Fill Shape"
			popup_fill_opacity_row.visible = (c.line_shape_mode != "coords" and c.shape_fill_enabled)
		InkCanvas.Tool.TEXT:
			lbl_popup_title.text = "Text Settings"
			popup_size_row.visible = true
			popup_smooth_row.visible = false
			popup_opacity_row.visible = false
			popup_eraser_mode_row.visible = false
			chk_popup_eraser_hl.visible = false
			popup_select_box.visible = false
			popup_shape_row.visible = false
		InkCanvas.Tool.HIGHLIGHTER:
			lbl_popup_title.text = "Highlighter Settings"
			popup_size_row.visible = true
			popup_smooth_row.visible = true
			popup_opacity_row.visible = true
			popup_eraser_mode_row.visible = false
			chk_popup_eraser_hl.visible = false
			popup_select_box.visible = false
			popup_shape_row.visible = false
		InkCanvas.Tool.HULL_HIGHLIGHTER:
			lbl_popup_title.text = "Selection Highlight Settings"
			popup_size_row.visible = not c.hull_highlighter_rect_mode
			popup_rect_hl_radius_row.visible = c.hull_highlighter_rect_mode
			popup_smooth_row.visible = false
			popup_opacity_row.visible = true
			popup_eraser_mode_row.visible = false
			chk_popup_eraser_hl.visible = false
			popup_select_box.visible = false
			popup_shape_row.visible = false
			popup_hull_mode_row.visible = true
		InkCanvas.Tool.ERASER:
			lbl_popup_title.text = "Eraser Settings"
			popup_size_row.visible = true
			popup_smooth_row.visible = false
			popup_opacity_row.visible = false
			popup_eraser_mode_row.visible = true
			chk_popup_eraser_hl.visible = true
			popup_select_box.visible = false
			popup_shape_row.visible = false
		InkCanvas.Tool.LASSO_ERASER:
			lbl_popup_title.text = "Selection Eraser"
			popup_size_row.visible = false
			popup_smooth_row.visible = false
			popup_opacity_row.visible = false
			popup_eraser_mode_row.visible = false
			if popup_lasso_eraser_box != null:
				popup_lasso_eraser_box.visible = true
			chk_popup_eraser_hl.visible = true
			popup_select_box.visible = false
			popup_shape_row.visible = false
		InkCanvas.Tool.LASSO_SELECT:
			lbl_popup_title.text = "Selection Settings"
			popup_size_row.visible = false
			popup_smooth_row.visible = false
			popup_opacity_row.visible = false
			popup_eraser_mode_row.visible = false
			chk_popup_eraser_hl.visible = false
			popup_select_box.visible = true
			popup_shape_row.visible = false
		_:
			_hide_all_popups()
			return

	var op := c.hull_highlighter_opacity if tool_type == InkCanvas.Tool.HULL_HIGHLIGHTER else c.highlighter_opacity
	_syncing_toolbar = true
	lbl_popup_size_name.text = str(spec["label"])
	slider_popup_size.min_value = float(spec["min"])
	slider_popup_size.max_value = float(spec["max"])
	slider_popup_size.step = float(spec["step"])
	slider_popup_size.set_value_no_signal(cur_sz)
	lbl_popup_size_val.text = _format_size_num(cur_sz)

	slider_popup_smooth.set_value_no_signal(c.smoothing)
	lbl_popup_smooth_val.text = "%d%%" % roundi(c.smoothing * 100.0)

	slider_popup_opacity.set_value_no_signal(op)
	lbl_popup_opacity_val.text = "%d%%" % roundi(op * 100.0)
	_syncing_toolbar = false

	_sync_toolbar()
	_sync_tool_popup_slider_alignment()
	_position_popup_near(tool_popup, anchor_btn)


func _toggle_preset_popup(idx: int, anchor_btn: Button, override_pos: Variant = null) -> void:
	_ensure_tool_popup()
	if override_pos == null and tool_popup.visible and _popup_mode == "preset" and _popup_preset_idx == idx:
		_hide_all_popups()
		return

	_hide_all_popups()
	_popup_mode = "preset"
	_popup_preset_idx = idx

	var c := get_active_canvas()
	if c == null:
		return
	var spec := _get_tool_size_spec(c)
	var presets := _get_active_presets(c)
	var cur_val: float = presets[idx]

	lbl_popup_title.text = "Preset %d Size" % (idx + 1)
	popup_size_row.visible = true
	popup_smooth_row.visible = false
	popup_opacity_row.visible = false
	popup_eraser_mode_row.visible = false
	if popup_lasso_eraser_box != null:
		popup_lasso_eraser_box.visible = false
	chk_popup_eraser_hl.visible = false
	popup_select_box.visible = false
	popup_shape_row.visible = false
	popup_arrow_box.visible = false
	popup_shape_corner_row.visible = false
	if popup_coords_box != null:
		popup_coords_box.visible = false
	if popup_sel_mode_row != null:
		popup_sel_mode_row.visible = true
	if popup_sel_tb_row != null:
		popup_sel_tb_row.visible = true
	if popup_grid_box != null:
		popup_grid_box.visible = false
	_sync_popup_save_preset_visibility()
	if btn_popup_delete_preset != null:
		btn_popup_delete_preset.visible = (_popup_mode == "tool" and not _active_tool_preset_id.is_empty())
	popup_shape_slots_row.visible = false
	if popup_group_box != null:
		popup_group_box.visible = false
	popup_hull_mode_row.visible = false
	popup_rect_hl_radius_row.visible = false
	popup_fill_box.visible = false
	popup_pen_box.visible = false
	if popup_preset_actions_row != null:
		popup_preset_actions_row.visible = true
	if btn_preset_remove != null:
		btn_preset_remove.disabled = (presets.size() <= 1)
	if btn_add_size_preset != null:
		btn_add_size_preset.disabled = (presets.size() >= 12)

	_syncing_toolbar = true
	lbl_popup_size_name.text = str(spec["label"])
	slider_popup_size.min_value = float(spec["min"])
	slider_popup_size.max_value = float(spec["max"])
	slider_popup_size.step = float(spec["step"])
	slider_popup_size.set_value_no_signal(cur_val)
	lbl_popup_size_val.text = _format_size_num(cur_val)
	_syncing_toolbar = false
	_sync_tool_popup_slider_alignment()

	if override_pos != null and override_pos is Vector2:
		tool_popup.visible = true
		tool_popup.reset_size()
		var pop_size := tool_popup.get_combined_minimum_size()
		if tool_popup.size.x > pop_size.x:
			pop_size.x = tool_popup.size.x
		if tool_popup.size.y > pop_size.y:
			pop_size.y = tool_popup.size.y
		var ov: Vector2 = override_pos as Vector2
		var px := clampf(ov.x, 8.0, maxf(8.0, canvas_area.size.x - pop_size.x - 8.0))
		var py := clampf(ov.y, 8.0, maxf(8.0, canvas_area.size.y - pop_size.y - 8.0))
		tool_popup.position = Vector2(px, py)
	else:
		_position_popup_near(tool_popup, anchor_btn)


func _sync_tool_popup_slider_alignment() -> void:
	UiIcons.align_slider_rows(_tool_popup_slider_rows, tool_popup, 40.0)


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
		return {"label": "Eraser", "min": 4.0, "max": 60.0, "step": 1.0}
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
			sb = UiIcons.smooth_stylebox(StyleBoxFlat.new(), 8, 1.0)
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
	)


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
			_btn_fullscreen.text = "Fullscreen (Hide Status Bar)" if not fs_on else "Exit Fullscreen (Show Status Bar)"
		elif OS.get_name() == "Android":
			var fs_on := bool(workspace_settings.get("android_fullscreen", true))
			_btn_fullscreen.text = "Fullscreen (Hide System Bars)" if not fs_on else "Exit Fullscreen (Show System Bars)"
		else:
			_btn_fullscreen.text = "Toggle Fullscreen (Ctrl+F)"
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
		pb.tooltip_text = "Size: %s (click again to adjust)" % _format_size_num(pv)
		var is_active := is_equal_approx(current_val, pv) and (active_preset_idx == i or active_preset_idx == -1)
		pb.modulate = Color(1.35, 1.35, 1.35) if is_active else Color(1, 1, 1, 0.72)
		if i < size_preset_previews.size():
			size_preset_previews[i].queue_redraw()

	if tool_popup != null and tool_popup.visible:
		if _popup_mode == "tool":
			slider_popup_size.set_value_no_signal(current_val)
			lbl_popup_size_val.text = _format_size_num(current_val)
			slider_popup_smooth.set_value_no_signal(active_c.smoothing)
			lbl_popup_smooth_val.text = "%d%%" % roundi(active_c.smoothing * 100.0)
			var op := active_c.hull_highlighter_opacity if _popup_tool == InkCanvas.Tool.HULL_HIGHLIGHTER else active_c.highlighter_opacity
			slider_popup_opacity.set_value_no_signal(op)
			lbl_popup_opacity_val.text = "%d%%" % roundi(op * 100.0)
			btn_eraser_partial.modulate = Color(1.35, 1.35, 1.35) if active_c.eraser_partial else Color(1, 1, 1, 0.65)
			btn_eraser_whole.modulate = Color(1.35, 1.35, 1.35) if not active_c.eraser_partial else Color(1, 1, 1, 0.65)
		elif _popup_mode == "preset" and _popup_preset_idx >= 0 and _popup_preset_idx < presets.size():
			var pval: float = presets[_popup_preset_idx]
			slider_popup_size.set_value_no_signal(pval)
			lbl_popup_size_val.text = _format_size_num(pval)

	# Sync Settings popup
	for i in range(grid_type_buttons.size()):
		grid_type_buttons[i].modulate = Color(1.35, 1.35, 1.35) if int(active_c.grid_type) == i else Color(1, 1, 1, 0.65)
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

	if chk_pressure != null:
		chk_pressure.set_pressed_no_signal(active_c.use_pressure)
	if slider_min_pressure != null:
		slider_min_pressure.set_value_no_signal(active_c.min_pressure_scale)
		lbl_min_pressure_val.text = "%d%%" % roundi(active_c.min_pressure_scale * 100.0)
	if opt_pressure_curve != null:
		var pc := clampi(active_c.pressure_curve_mode, 0, PenDynamics.PRESSURE_CURVE_NAMES.size() - 1)
		opt_pressure_curve.select(pc)
		if lbl_pressure_curve_desc != null:
			lbl_pressure_curve_desc.text = PenDynamics.get_pressure_curve_description(pc)
	if opt_width_mode != null:
		var wm := clampi(active_c.width_dynamics_mode, 0, PenDynamics.MODE_NAMES.size() - 1)
		opt_width_mode.select(wm)
		if lbl_width_mode_desc != null:
			lbl_width_mode_desc.text = PenDynamics.get_description(wm)
	if slider_width_strength != null:
		slider_width_strength.set_value_no_signal(active_c.width_dynamics_strength)
		lbl_width_strength_val.text = "%d%%" % roundi(active_c.width_dynamics_strength * 100.0)
	if slider_nib_angle != null:
		slider_nib_angle.set_value_no_signal(active_c.nib_angle_deg)
		lbl_nib_angle_val.text = "%d°" % roundi(active_c.nib_angle_deg)
	if opt_taper_mode != null:
		var tm := clampi(active_c.stroke_taper_mode, 0, PenDynamics.TAPER_MODE_NAMES.size() - 1)
		opt_taper_mode.select(tm)
		if lbl_taper_mode_desc != null:
			lbl_taper_mode_desc.text = PenDynamics.get_taper_description(tm)
	if slider_taper_strength != null:
		slider_taper_strength.set_value_no_signal(active_c.stroke_taper_strength)
		lbl_taper_strength_val.text = "%d%%" % roundi(active_c.stroke_taper_strength * 100.0)
	if opt_smooth_algo != null:
		var sa := clampi(active_c.smoothing_algorithm, 0, StrokeSmoother.ALGO_NAMES.size() - 1)
		opt_smooth_algo.select(sa)
		if lbl_smooth_algo_desc != null:
			lbl_smooth_algo_desc.text = StrokeSmoother.get_description(sa)
	if slider_def_smooth != null:
		slider_def_smooth.set_value_no_signal(active_c.smoothing)
		lbl_def_smooth_val.text = "%d%%" % roundi(active_c.smoothing * 100.0)
	if chk_end_catchup != null:
		chk_end_catchup.set_pressed_no_signal(active_c.stroke_end_catchup)
	if chk_hold_shape != null:
		chk_hold_shape.set_pressed_no_signal(active_c.hold_shape_enabled)
	if slider_hold_delay != null:
		slider_hold_delay.set_value_no_signal(active_c.hold_shape_delay)
		lbl_hold_delay_val.text = "%.2fs" % active_c.hold_shape_delay
	if chk_dashed_default != null:
		chk_dashed_default.set_pressed_no_signal(active_c.line_dashed)
	if slider_dash_len != null:
		slider_dash_len.set_value_no_signal(active_c.dash_length_scale)
		lbl_dash_len_val.text = "%.1fx" % active_c.dash_length_scale
	if slider_dash_gap != null:
		slider_dash_gap.set_value_no_signal(active_c.dash_gap_scale)
		lbl_dash_gap_val.text = "%.1fx" % active_c.dash_gap_scale
	if slider_hl_opacity != null:
		slider_hl_opacity.set_value_no_signal(active_c.highlighter_opacity)
		lbl_hl_opacity_val.text = "%d%%" % roundi(active_c.highlighter_opacity * 100.0)
	if slider_hull_opacity != null:
		slider_hull_opacity.set_value_no_signal(active_c.hull_highlighter_opacity)
		lbl_hull_opacity_val.text = "%d%%" % roundi(active_c.hull_highlighter_opacity * 100.0)
	if slider_set_rect_hl_radius != null:
		slider_set_rect_hl_radius.set_value_no_signal(active_c.rect_highlight_corner_radius)
		lbl_set_rect_hl_radius_val.text = "%d" % roundi(active_c.rect_highlight_corner_radius)
	if slider_popup_rect_hl_radius != null:
		slider_popup_rect_hl_radius.set_value_no_signal(active_c.rect_highlight_corner_radius)
		lbl_popup_rect_hl_radius_val.text = "%d" % roundi(active_c.rect_highlight_corner_radius)
	if slider_set_shape_corner != null:
		slider_set_shape_corner.set_value_no_signal(active_c.shape_corner_radius)
		lbl_set_shape_corner_val.text = "%d" % roundi(active_c.shape_corner_radius)
	if slider_popup_shape_corner != null:
		slider_popup_shape_corner.set_value_no_signal(active_c.shape_corner_radius)
		lbl_popup_shape_corner_val.text = "%d" % roundi(active_c.shape_corner_radius)

	if btn_set_eraser_partial != null:
		btn_set_eraser_partial.modulate = Color(1.35, 1.35, 1.35) if active_c.eraser_partial else Color(1, 1, 1, 0.65)
		btn_set_eraser_whole.modulate = Color(1.35, 1.35, 1.35) if not active_c.eraser_partial else Color(1, 1, 1, 0.65)
	if btn_le_partial != null and btn_le_whole != null:
		btn_le_partial.modulate = Color(1.35, 1.35, 1.35) if active_c.lasso_eraser_partial else Color(1, 1, 1, 0.65)
		btn_le_whole.modulate = Color(1.35, 1.35, 1.35) if not active_c.lasso_eraser_partial else Color(1, 1, 1, 0.65)
	if btn_le_lasso != null and btn_le_rect != null:
		btn_le_lasso.modulate = Color(1.35, 1.35, 1.35) if not active_c.lasso_eraser_rect_mode else Color(1, 1, 1, 0.65)
		btn_le_rect.modulate = Color(1.35, 1.35, 1.35) if active_c.lasso_eraser_rect_mode else Color(1, 1, 1, 0.65)
	if btn_set_le_partial != null and btn_set_le_whole != null:
		btn_set_le_partial.modulate = Color(1.35, 1.35, 1.35) if active_c.lasso_eraser_partial else Color(1, 1, 1, 0.65)
		btn_set_le_whole.modulate = Color(1.35, 1.35, 1.35) if not active_c.lasso_eraser_partial else Color(1, 1, 1, 0.65)
	if chk_set_le_rect != null:
		chk_set_le_rect.set_pressed_no_signal(active_c.lasso_eraser_rect_mode)
	if slider_set_eraser_size != null:
		slider_set_eraser_size.set_value_no_signal(active_c.eraser_radius_px)
		lbl_set_eraser_size_val.text = "%d" % roundi(active_c.eraser_radius_px)
	if chk_eraser_hl != null:
		chk_eraser_hl.set_pressed_no_signal(active_c.eraser_affects_highlighters)
	if chk_popup_eraser_hl != null:
		chk_popup_eraser_hl.set_pressed_no_signal(active_c.eraser_affects_highlighters)
	if chk_popup_select_strokes != null:
		chk_popup_select_strokes.set_pressed_no_signal(active_c.select_strokes)
	if chk_popup_select_hl != null:
		chk_popup_select_hl.set_pressed_no_signal(active_c.select_highlights)
	if chk_popup_select_img != null:
		chk_popup_select_img.set_pressed_no_signal(active_c.select_images)
	if chk_popup_select_pdf != null:
		chk_popup_select_pdf.set_pressed_no_signal(active_c.select_pdfs)
	if btn_sel_mode_lasso != null and btn_sel_mode_rect != null and btn_sel_mode_vspace != null:
		var is_vs := (active_c.current_tool == InkCanvas.Tool.VERTICAL_SPACE)
		var is_rect := (active_c.current_tool == InkCanvas.Tool.LASSO_SELECT and active_c.selection_rect_mode)
		var is_lasso := (active_c.current_tool == InkCanvas.Tool.LASSO_SELECT and not active_c.selection_rect_mode)
		btn_sel_mode_lasso.modulate = Color(1.35, 1.35, 1.35) if is_lasso else Color(1, 1, 1, 0.65)
		btn_sel_mode_rect.modulate = Color(1.35, 1.35, 1.35) if is_rect else Color(1, 1, 1, 0.65)
		btn_sel_mode_vspace.modulate = Color(1.35, 1.35, 1.35) if is_vs else Color(1, 1, 1, 0.65)
	if btn_sel_sep_rect != null:
		var sep_r := bool(workspace_settings.get("separate_rect_select_btn", false))
		btn_sel_sep_rect.text = "−" if sep_r else "+"
		btn_sel_sep_rect.modulate = Color(1.35, 1.35, 1.35) if sep_r else Color(1, 1, 1, 0.72)
	if btn_sel_sep_vspace != null:
		var sep_v := bool(workspace_settings.get("separate_vspace_btn", false))
		btn_sel_sep_vspace.text = "−" if sep_v else "+"
		btn_sel_sep_vspace.modulate = Color(1.35, 1.35, 1.35) if sep_v else Color(1, 1, 1, 0.72)
	if btn_hull_mode_lasso != null and btn_hull_mode_rect != null:
		btn_hull_mode_lasso.modulate = Color(1.35, 1.35, 1.35) if not active_c.hull_highlighter_rect_mode else Color(1, 1, 1, 0.65)
		btn_hull_mode_rect.modulate = Color(1.35, 1.35, 1.35) if active_c.hull_highlighter_rect_mode else Color(1, 1, 1, 0.65)
	if chk_popup_fill != null:
		var fill_on := active_c.pen_fill_enabled if _popup_tool == InkCanvas.Tool.PEN else active_c.shape_fill_enabled
		chk_popup_fill.set_pressed_no_signal(fill_on)
		if popup_fill_opacity_row != null:
			popup_fill_opacity_row.visible = fill_on
	if slider_popup_fill_opacity != null:
		slider_popup_fill_opacity.set_value_no_signal(active_c.fill_opacity)
		lbl_popup_fill_opacity_val.text = "%d%%" % roundi(active_c.fill_opacity * 100.0)
	if slider_popup_arrow_head_size != null:
		slider_popup_arrow_head_size.set_value_no_signal(active_c.arrow_head_scale)
		lbl_popup_arrow_head_size_val.text = "%.1fx" % active_c.arrow_head_scale
	for i in range(popup_arrow_style_buttons.size()):
		popup_arrow_style_buttons[i].modulate = Color(1.35, 1.35, 1.35) if active_c.arrow_head_style == InkCanvas.ARROW_STYLE_ORDER[i] else Color(1, 1, 1, 0.65)
	for i in range(popup_coord_mode_buttons.size()):
		popup_coord_mode_buttons[i].modulate = Color(1.35, 1.35, 1.35) if active_c.coord_axes_mode == i else Color(1, 1, 1, 0.65)
	for i in range(popup_coord_arrow_buttons.size()):
		popup_coord_arrow_buttons[i].modulate = Color(1.35, 1.35, 1.35) if active_c.coord_arrows == i else Color(1, 1, 1, 0.65)
	if chk_popup_coord_ticks != null:
		chk_popup_coord_ticks.set_pressed_no_signal(active_c.coord_ticks)
	if chk_popup_coord_grid != null:
		chk_popup_coord_grid.set_pressed_no_signal(active_c.coord_grid)
	if slider_popup_coord_step != null:
		slider_popup_coord_step.set_value_no_signal(active_c.coord_tick_step)
	if lbl_popup_coord_step_val != null:
		lbl_popup_coord_step_val.text = "%d" % roundi(active_c.coord_tick_step)
	if chk_popup_pressure != null:
		chk_popup_pressure.set_pressed_no_signal(active_c.use_pressure)
	if chk_popup_hold_shape != null:
		chk_popup_hold_shape.set_pressed_no_signal(active_c.hold_shape_enabled)
	if slider_popup_min_pressure != null:
		slider_popup_min_pressure.set_value_no_signal(active_c.min_pressure_scale)
		lbl_popup_min_pressure_val.text = "%d%%" % roundi(active_c.min_pressure_scale * 100.0)
	if opt_popup_pressure_curve != null:
		var ppc := clampi(active_c.pressure_curve_mode, 0, PenDynamics.PRESSURE_CURVE_NAMES.size() - 1)
		opt_popup_pressure_curve.select(ppc)
		if lbl_popup_pressure_curve_desc != null:
			lbl_popup_pressure_curve_desc.text = PenDynamics.get_pressure_curve_description(ppc)
	if opt_popup_width_mode != null:
		var pwm := clampi(active_c.width_dynamics_mode, 0, PenDynamics.MODE_NAMES.size() - 1)
		opt_popup_width_mode.select(pwm)
		if lbl_popup_width_mode_desc != null:
			lbl_popup_width_mode_desc.text = PenDynamics.get_description(pwm)
	if slider_popup_width_strength != null:
		slider_popup_width_strength.set_value_no_signal(active_c.width_dynamics_strength)
		lbl_popup_width_strength_val.text = "%d%%" % roundi(active_c.width_dynamics_strength * 100.0)
	if slider_popup_nib_angle != null:
		slider_popup_nib_angle.set_value_no_signal(active_c.nib_angle_deg)
		lbl_popup_nib_angle_val.text = "%d°" % roundi(active_c.nib_angle_deg)
	if opt_popup_taper_mode != null:
		var ptm := clampi(active_c.stroke_taper_mode, 0, PenDynamics.TAPER_MODE_NAMES.size() - 1)
		opt_popup_taper_mode.select(ptm)
		if lbl_popup_taper_mode_desc != null:
			lbl_popup_taper_mode_desc.text = PenDynamics.get_taper_description(ptm)
	if slider_popup_taper_strength != null:
		slider_popup_taper_strength.set_value_no_signal(active_c.stroke_taper_strength)
		lbl_popup_taper_strength_val.text = "%d%%" % roundi(active_c.stroke_taper_strength * 100.0)
	if opt_popup_smooth_algo != null:
		var psa := clampi(active_c.smoothing_algorithm, 0, StrokeSmoother.ALGO_NAMES.size() - 1)
		opt_popup_smooth_algo.select(psa)
		if lbl_popup_smooth_algo_desc != null:
			lbl_popup_smooth_algo_desc.text = StrokeSmoother.get_description(psa)
	if chk_popup_end_catchup != null:
		chk_popup_end_catchup.set_pressed_no_signal(active_c.stroke_end_catchup)
	if slider_popup_grid_rows != null:
		slider_popup_grid_rows.set_value_no_signal(active_c.grid_shape_rows)
		lbl_popup_grid_rows_val.text = str(active_c.grid_shape_rows)
	if slider_popup_grid_cols != null:
		slider_popup_grid_cols.set_value_no_signal(active_c.grid_shape_cols)
		lbl_popup_grid_cols_val.text = str(active_c.grid_shape_cols)
	if popup_grid_box != null and tool_popup != null and tool_popup.visible and _popup_mode == "tool" and _popup_tool == InkCanvas.Tool.LINE:
		popup_grid_box.visible = (active_c.line_shape_mode == "grid")
	if not _active_tool_preset_id.is_empty():
		_update_active_preset_from_canvas()
	for pid_var in tool_preset_buttons.keys():
		var pid: String = str(pid_var)
		var pb: Button = tool_preset_buttons[pid]
		if is_instance_valid(pb):
			pb.modulate = Color(1.3, 1.3, 1.3) if (_active_tool_preset_id == pid) else Color(1, 1, 1, 0.72)
			var ov := pb.get_node_or_null("PresetVisualOverlay")
			if ov != null:
				ov.queue_redraw()
	for i in range(page_guide_buttons.size()):
		page_guide_buttons[i].modulate = Color(1.35, 1.35, 1.35) if active_c.page_guide_mode == i else Color(1, 1, 1, 0.65)
	if slider_pdf_margin_right != null:
		slider_pdf_margin_right.set_value_no_signal(active_c.pdf_margin_right)
		lbl_pdf_margin_right_val.text = "%d%%" % roundi(active_c.pdf_margin_right * 100.0)
	if slider_pdf_margin_left != null:
		slider_pdf_margin_left.set_value_no_signal(active_c.pdf_margin_left)
		lbl_pdf_margin_left_val.text = "%d%%" % roundi(active_c.pdf_margin_left * 100.0)
	if slider_pdf_margin_bottom != null:
		slider_pdf_margin_bottom.set_value_no_signal(active_c.pdf_margin_bottom)
		lbl_pdf_margin_bottom_val.text = "%d%%" % roundi(active_c.pdf_margin_bottom * 100.0)
	if slider_popup_hold_delay != null:
		slider_popup_hold_delay.set_value_no_signal(active_c.hold_shape_delay)
		lbl_popup_hold_delay_val.text = "%.2fs" % active_c.hold_shape_delay
	if chk_inverted_whole != null:
		chk_inverted_whole.set_pressed_no_signal(active_c.pen_inverted_uses_whole_stroke)
	if chk_auto_select != null:
		chk_auto_select.set_pressed_no_signal(active_c.auto_select_inserted)
	if chk_selection_fill != null:
		chk_selection_fill.set_pressed_no_signal(active_c.selection_fill_enabled)
	if chk_dark_mode != null:
		chk_dark_mode.set_pressed_no_signal(active_c.dark_mode)
	if chk_dark_mode_invert_images != null:
		chk_dark_mode_invert_images.set_pressed_no_signal(active_c.dark_mode_invert_images)
	if slider_dark_pdf_contrast != null:
		slider_dark_pdf_contrast.set_value_no_signal(active_c.dark_pdf_contrast)
		lbl_dark_pdf_contrast_val.text = "%.2f" % active_c.dark_pdf_contrast
	for i in range(sel_size_mode_buttons.size()):
		sel_size_mode_buttons[i].modulate = Color(1.35, 1.35, 1.35) if active_c.selection_size_slider_mode == i else Color(1, 1, 1, 0.65)
	for i in range(sel_opacity_mode_buttons.size()):
		sel_opacity_mode_buttons[i].modulate = Color(1.35, 1.35, 1.35) if active_c.selection_opacity_slider_mode == i else Color(1, 1, 1, 0.65)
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
	if settings_popup != null and settings_popup.visible:
		if slider_pan_decay != null:
			slider_pan_decay.set_value_no_signal(active_c.pan_inertia_decay)
			lbl_pan_decay_val.text = "%.1f" % active_c.pan_inertia_decay
		for i in range(ss_buttons.size()):
			ss_buttons[i].modulate = Color(1.35, 1.35, 1.35) if active_c.supersample == (i + 1) else Color(1, 1, 1, 0.65)
		for i in range(msaa_buttons.size()):
			msaa_buttons[i].modulate = Color(1.35, 1.35, 1.35) if active_c.msaa_level == i else Color(1, 1, 1, 0.65)
		for i in range(live_aa_buttons.size()):
			live_aa_buttons[i].modulate = Color(1.35, 1.35, 1.35) if active_c.live_stroke_aa == i else Color(1, 1, 1, 0.65)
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
			stroke_detail_buttons[i].modulate = Color(1.35, 1.35, 1.35) if cur_sd == i else Color(1, 1, 1, 0.65)
		var cur_pq := int(workspace_settings.get("pdf_quality", 2))
		for i in range(pdf_quality_buttons.size()):
			pdf_quality_buttons[i].modulate = Color(1.35, 1.35, 1.35) if cur_pq == i else Color(1, 1, 1, 0.65)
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
			tb.modulate = Color(1.35, 1.35, 1.35) if int(tb.get_meta("tex_side", 0)) == cur_mts else Color(1, 1, 1, 0.65)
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
			fps_limit_buttons[i].modulate = Color(1.35, 1.35, 1.35) if cur_fps == FPS_LIMIT_STEPS[i] else Color(1, 1, 1, 0.65)
		if chk_fast_nav_low_res != null:
			chk_fast_nav_low_res.set_pressed_no_signal(bool(workspace_settings.get("fast_nav_low_res", false)))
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
		if chk_touch_multitap != null:
			chk_touch_multitap.set_pressed_no_signal(active_c.touch_multitap_undo_redo)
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
	var ol_fs_sync := clampi(int(workspace_settings.get("outline_font_size", 11)), 8, 20)
	if slider_outline_font_size != null:
		slider_outline_font_size.set_value_no_signal(float(ol_fs_sync))
	if lbl_outline_font_size_val != null:
		lbl_outline_font_size_val.text = "%dpx" % ol_fs_sync
	if slider_ol_quick_font != null:
		slider_ol_quick_font.set_value_no_signal(float(ol_fs_sync))
	if lbl_ol_quick_font_val != null:
		lbl_ol_quick_font_val.text = "%dpx" % ol_fs_sync
	if chk_ol_quick_pin != null:
		chk_ol_quick_pin.set_pressed_no_signal(_pdf_outline_pinned)
	if chk_ol_show_top_add != null:
		chk_ol_show_top_add.set_pressed_no_signal(bool(workspace_settings.get("show_top_add_outline_btn", true)))
	if chk_tab_compact != null:
		chk_tab_compact.set_pressed_no_signal(bool(workspace_settings.get("tab_compact_mode", false)))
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
		if active_c.finger_draw_mode:
			var fd_sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
			fd_sb.bg_color = Color(theme_accent.r, theme_accent.g, theme_accent.b, 0.22)
			fd_sb.border_color = theme_accent
			fd_sb.set_border_width_all(2)
			fd_sb.set_corner_radius_all(theme_btn_rad)
			btn_finger_draw.add_theme_stylebox_override("normal", fd_sb)
			btn_finger_draw.add_theme_stylebox_override("hover", fd_sb)
			btn_finger_draw.modulate = Color.WHITE
		else:
			btn_finger_draw.remove_theme_stylebox_override("normal")
			btn_finger_draw.remove_theme_stylebox_override("hover")
			btn_finger_draw.modulate = Color(1, 1, 1, 0.65)
		btn_finger_draw.tooltip_text = "Finger Draw Mode: ON (1-finger draws, 2-finger pan/zoom)" if active_c.finger_draw_mode else "Finger Draw Mode: OFF (Stylus draws, 1-finger pans)"

	if UiIcons.set_tool_colors(active_c._safe_color(active_c.color_index), active_c._safe_color(active_c.highlighter_color_index)):
		UiIcons.refresh_tree_icons(floating_toolbox)

	if btn_unsplit != null:
		btn_unsplit.visible = (current_mode == ViewMode.SPLIT)

	# Highlight active tool buttons
	var group_active := (_active_toolbar_group_id != "")
	var preset_active := not _active_tool_preset_id.is_empty()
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
	btn_pen.modulate = Color(1.3, 1.3, 1.3) if (not preset_active and active_c.current_tool == InkCanvas.Tool.PEN) else Color(1, 1, 1, 0.7)
	for si in range(mini(shape_slot_buttons.size(), shape_cnt)):
		var sb_slot := shape_slot_buttons[si]
		var sm := str(shape_slots[si])
		UiIcons.apply_button_icon(sb_slot, str(SHAPE_MODE_ICONS.get(sm, "shape_line")), tool_icon_px)
		sb_slot.tooltip_text = "%s — Hold Shift to snap; click again for shapes & size" % str(SHAPE_MODE_NAMES.get(sm, "Line"))
		var slot_hl := false if preset_active else ((active_c.current_tool == InkCanvas.Tool.LINE and sm == active_c.line_shape_mode) if group_active else (active_c.current_tool == InkCanvas.Tool.LINE and _active_shape_slot == si))
		sb_slot.modulate = Color(1.3, 1.3, 1.3) if slot_hl else Color(1, 1, 1, 0.7)
	if btn_shape_slot_rem != null and btn_shape_slot_add != null and lbl_shape_slot_count != null:
		btn_shape_slot_rem.disabled = (shape_cnt <= 1)
		btn_shape_slot_add.disabled = false
		lbl_shape_slot_count.text = "%d" % shape_cnt
	for i in range(shape_mode_buttons.size()):
		shape_mode_buttons[i].modulate = Color(1.35, 1.35, 1.35) if active_c.line_shape_mode == SHAPE_MODE_ORDER[i] else Color(1, 1, 1, 0.65)
	btn_text.modulate = Color(1.3, 1.3, 1.3) if (not preset_active and active_c.current_tool == InkCanvas.Tool.TEXT) else Color(1, 1, 1, 0.7)
	btn_eraser.modulate = Color(1.3, 1.3, 1.3) if (not preset_active and active_c.current_tool == InkCanvas.Tool.ERASER) else Color(1, 1, 1, 0.7)
	UiIcons.apply_button_icon(btn_lasso_eraser, "rect_eraser" if active_c.lasso_eraser_rect_mode else "lasso_eraser", tool_icon_px)
	btn_lasso_eraser.modulate = Color(1.3, 1.3, 1.3) if (not preset_active and active_c.current_tool == InkCanvas.Tool.LASSO_ERASER) else Color(1, 1, 1, 0.7)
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
	btn_select.modulate = Color(1.3, 1.3, 1.3) if main_sel_active else Color(1, 1, 1, 0.7)
	if btn_rect_select != null:
		btn_rect_select.modulate = Color(1.3, 1.3, 1.3) if (not preset_active and active_c.current_tool == InkCanvas.Tool.LASSO_SELECT and active_c.selection_rect_mode) else Color(1, 1, 1, 0.7)
	if btn_vspace != null:
		btn_vspace.modulate = Color(1.3, 1.3, 1.3) if (not preset_active and active_c.current_tool == InkCanvas.Tool.VERTICAL_SPACE) else Color(1, 1, 1, 0.7)
	if btn_screenshot != null:
		btn_screenshot.modulate = Color(1.3, 1.3, 1.3) if (not preset_active and active_c.current_tool == InkCanvas.Tool.SCREENSHOT) else Color(1, 1, 1, 0.7)
	btn_highlighter.modulate = Color(1.3, 1.3, 1.3) if (not preset_active and active_c.current_tool == InkCanvas.Tool.HIGHLIGHTER) else Color(1, 1, 1, 0.7)
	var hull_hl_icon := ("rect_highlighter_rounded" if active_c.rect_highlight_corner_radius > 0.5 else "rect_highlighter") if active_c.hull_highlighter_rect_mode else "lasso_highlighter"
	UiIcons.apply_button_icon(btn_hull_highlighter, hull_hl_icon, tool_icon_px)
	btn_hull_highlighter.tooltip_text = ("Rectangle Highlight (G) — Drag filled highlight; click again for mode & opacity" if active_c.hull_highlighter_rect_mode else "Selection Highlighter (G) — Click again for mode, size & opacity")
	btn_hull_highlighter.modulate = Color(1.3, 1.3, 1.3) if (not preset_active and active_c.current_tool == InkCanvas.Tool.HULL_HIGHLIGHTER) else Color(1, 1, 1, 0.7)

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
			gb.tooltip_text = "%s (Empty) — Open Edit Toolbar to add tools" % g_name
			gb.modulate = Color(1, 1, 1, 0.6)
		else:
			UiIcons.apply_button_icon(gb, _get_tool_id_icon(active_c, act_tid), tool_icon_px)
			gb.tooltip_text = "%s: %s — Click again to switch tools" % [g_name, _get_tool_id_label(act_tid)]
			gb.modulate = Color(1.3, 1.3, 1.3) if (not preset_active and _is_toolbar_group_selected(active_c, gid)) else Color(1, 1, 1, 0.7)
		var badge := gb.find_child("GroupBadge", false, false) as Control
		if badge != null:
			badge.queue_redraw()

	var dashed_on := active_c.line_dashed
	if not active_c.selected_strokes.is_empty():
		dashed_on = active_c.selected_strokes[0].is_dashed
	btn_dashed.modulate = Color(1.35, 1.35, 1.35) if dashed_on else Color(1, 1, 1, 0.65)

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
		if show_color_ring and i == active_col_idx:
			style.set_border_width_all(1)
			style.set_expand_margin_all(0.0)
			style.border_color = theme_border
			var sc := style.bg_color
			cb.icon = UiIcons.make_swatch_check_icon(sc, check_px)
			cb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cb.add_theme_color_override("icon_normal_color", Color.WHITE)
			cb.add_theme_color_override("icon_hover_color", Color.WHITE)
			cb.add_theme_color_override("icon_pressed_color", Color.WHITE)
		else:
			style.set_border_width_all(1)
			style.set_expand_margin_all(0.0)
			style.border_color = theme_border
			cb.icon = null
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
	c.tool_shortcut_requested.connect(_on_canvas_tool_shortcut)
	c.pdf_view_changed.connect(_sync_pdf_nav_ui)
	c.popup_toolbar_edit_requested.connect(_on_canvas_popup_toolbar_edit_requested)
	c.popup_toolbar_items_changed.connect(_on_canvas_popup_toolbar_items_changed)
	c.save_stamp_requested.connect(_on_canvas_save_stamp_requested)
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


func _generate_unique_quick_note_title(nb: String) -> String:
	var num := 1
	while true:
		var cand := "Quick Note %d" % num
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
		if dup_tab == -1:
			c.rename_current_note(clean)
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
	_tab_pill_map.clear()
	_rename_line_edit = null
	for ch in tab_strip.get_children():
		tab_strip.remove_child(ch)
		ch.queue_free()

	var compact_tabs := bool(workspace_settings.get("tab_compact_mode", false))
	_update_safe_area_top_padding()
	var sc_h := _get_tab_scroll_height()
	if tab_scroll != null:
		tab_scroll.custom_minimum_size.y = sc_h
	if btn_new_tab != null:
		btn_new_tab.custom_minimum_size = Vector2(26, 26) if compact_tabs else Vector2(38, 36)
		btn_new_tab.add_theme_font_size_override("font_size", 14 if compact_tabs else 16)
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
	var show_ren_btn := bool(workspace_settings.get("tab_show_rename_btn", true))
	var show_cls_btn := bool(workspace_settings.get("tab_show_close_btn", true))
	var tab_font_sz := 13 if compact_tabs else 15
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
		pill.tooltip_text = "%s / %s — Drag onto canvas edge to split" % [c.current_notebook, c.current_note]
		var pal := _get_active_theme_def()
		var tab_rad := int(pal.get("tab_radius", 7))
		var tab_bw := int(pal.get("border_w", 1))
		var ps := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		if is_active:
			ps.bg_color = pal["tab_active_bg"]
			ps.border_color = pal["accent"]
		elif is_left or is_right:
			ps.bg_color = (pal["tab_active_bg"] as Color).lerp(pal["tab_inactive_bg"], 0.4)
			ps.border_color = (pal["accent"] as Color) * Color(1, 1, 1, 0.65)
		else:
			ps.bg_color = pal["tab_inactive_bg"]
			ps.border_color = pal["border"]
		ps.border_width_left = tab_bw
		ps.border_width_top = tab_bw
		ps.border_width_right = tab_bw
		ps.border_width_bottom = maxi(2, tab_bw) if is_active else tab_bw
		ps.corner_radius_top_left = tab_rad
		ps.corner_radius_top_right = tab_rad
		ps.corner_radius_bottom_left = maxi(0, tab_rad - 2) if tab_rad > 0 else 0
		ps.corner_radius_bottom_right = maxi(0, tab_rad - 2) if tab_rad > 0 else 0
		if is_active:
			ps.shadow_size = int(pal.get("shadow_size", 0))
			ps.shadow_offset = pal.get("shadow_offset", Vector2.ZERO)
			ps.shadow_color = pal.get("shadow_color", Color(0, 0, 0, 0))
		ps.content_margin_left = 8 if compact_tabs else 14
		ps.content_margin_right = 5 if compact_tabs else 8
		ps.content_margin_top = 2 if compact_tabs else 6
		ps.content_margin_bottom = 2 if compact_tabs else 6
		pill.add_theme_stylebox_override("panel", ps)

		var hb := HBoxContainer.new()
		hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_theme_constant_override("separation", 4 if compact_tabs else 6)
		pill.add_child(hb)

		if is_left or is_right:
			hb.add_child(UiIcons.make_icon_rect("panel_left" if is_left else "panel_right", 13.0 if compact_tabs else 14.0, pal["accent"]))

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
			lbl_t.text = c.current_note
			lbl_t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lbl_t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			lbl_t.add_theme_font_size_override("font_size", tab_font_sz)
			if compact_tabs:
				lbl_t.custom_minimum_size.x = minf(110.0, lbl_t.get_theme_font("font").get_string_size(c.current_note, HORIZONTAL_ALIGNMENT_LEFT, -1, tab_font_sz).x + 2.0)
				lbl_t.clip_text = true
				lbl_t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			lbl_t.modulate = Color.WHITE if (is_active or is_left or is_right) else Color(1.0, 1.0, 1.0, 0.72)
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
					_tab_bar_scroll_start_val = tab_scroll.scroll_horizontal if tab_scroll != null else 0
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
			canvases[split_right_idx].set_live_resizing(true, full_sz, true)


func _get_collapse_threshold_px(total_w: float) -> float:
	return clampf(total_w * 0.12, 48.0, 120.0)


func _evaluate_split_collapse(offset: int) -> String:
	if current_mode != ViewMode.SPLIT or split_container == null:
		return ""
	if split_left_idx < 0 or split_right_idx < 0 or split_left_idx >= canvases.size() or split_right_idx >= canvases.size():
		return ""
	var total_w := maxf(1.0, split_container.size.x)
	var thresh := _get_collapse_threshold_px(total_w)
	var est_left := total_w * 0.5 + float(offset)
	var est_right := total_w * 0.5 - float(offset)
	var left_w := minf(est_left, canvases[split_left_idx].size.x if canvases[split_left_idx].size.x > 0.0 else est_left)
	var right_w := minf(est_right, canvases[split_right_idx].size.x if canvases[split_right_idx].size.x > 0.0 else est_right)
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
		zone_label = "Split Left"
	elif _tab_drop_zone == "right":
		zone_rect = Rect2(w * 0.5 + 4.0, 8.0, w * 0.5 - 12.0, h - 16.0)
		zone_label = "Split Right"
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
	call_deferred("_update_canvas_top_bar_offsets")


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


func _import_bulk_np_archive(parent_folder: String, np_path: String) -> void:
	if notes_manager == null:
		return
	var res := NPImporter.import_bulk_np(notes_manager, np_path, parent_folder)
	if not bool(res.get("ok", false)):
		return
	var root_folder := str(res.get("root_folder", ""))
	if root_folder != "":
		notes_manager.selected_manager_notebook = root_folder
	notes_manager.refresh_dialog()
	if not notes_manager.visible:
		notes_manager.open_manager()


func _import_np_as_new_note(np_path: String) -> void:
	var nb := NotesManager.DEFAULT_FOLDER
	if notes_manager != null and notes_manager.selected_manager_notebook != "":
		nb = notes_manager.selected_manager_notebook
	elif get_active_canvas() != null and get_active_canvas().current_notebook != "":
		nb = get_active_canvas().current_notebook
	if NPImporter.is_bulk_np(np_path) and notes_manager != null:
		_import_bulk_np_archive(nb, np_path)
		return
	var raw_title := NPImporter.peek_note_title(np_path)
	var title := notes_manager.sanitize_name(raw_title) if notes_manager != null else raw_title.validate_filename().strip_edges()
	if title.is_empty():
		title = "Untitled"
	if notes_manager != null:
		notes_manager.ensure_note_created(nb, title)
	_on_pdf_note_imported(nb, title, np_path)


func _on_pdf_note_imported(nb: String, title: String, pdf_path: String) -> void:
	var is_np := (NotesManager.resolve_import_filename(pdf_path).get_extension().to_lower() == "np" or pdf_path.get_extension().to_lower() == "np")
	if is_np and NPImporter.is_bulk_np(pdf_path) and notes_manager != null:
		_import_bulk_np_archive(nb, pdf_path)
		return
	var final_title := title
	if _find_open_tab(nb, final_title) != -1:
		var n := 2
		while _find_open_tab(nb, "%s (%d)" % [title, n]) != -1:
			n += 1
		final_title = "%s (%d)" % [title, n]
	var idx := _create_canvas_tab(nb, final_title, false)
	var c := canvases[idx]
	c._clear_canvas_for_new_note()
	if is_np:
		var res := NPImporter.import_np_into_canvas(c, pdf_path)
		var cb: Rect2 = res.get("content_bounds", Rect2())
		c.zoom = 0.8
		if cb.has_area():
			c.origin = cb.position - Vector2(40.0, 40.0)
		else:
			c.origin = Vector2.ZERO
	else:
		c.import_pdf_file(pdf_path)
		c.origin = Vector2.ZERO
		c.zoom = 0.8
	c._refresh()
	c.save_notes(true)
	if notes_manager != null:
		notes_manager.mark_note_opened(nb, final_title)
	_activate_tab(idx)


func _on_note_renamed_in_manager(nb: String, old_title: String, new_title: String) -> void:
	for c in canvases:
		if c.current_notebook == nb and c.current_note == old_title:
			c.current_note = new_title
			c.refresh_asset_paths()
	_rebuild_tabs_ui()


func _on_note_deleted_in_manager(nb: String, title: String) -> void:
	var idx := _find_open_tab(nb, title)
	if idx != -1:
		_close_tab(idx, false)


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
		var cfg := webdav_sync.get_config()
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


func _open_insert_image_dialog() -> void:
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
				c.import_image_file(path)
		)
		active_note_image_dialog.files_selected.connect(func(paths: PackedStringArray):
			var c := get_active_canvas()
			if c != null and not paths.is_empty():
				c.import_image_files(paths)
		)
		add_child(active_note_image_dialog)
	active_note_image_dialog.popup_file_dialog()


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
				c.import_pdf_file(path)
		)
		add_child(active_note_pdf_dialog)

	active_note_pdf_dialog.popup_file_dialog()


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
					c.import_pdf_file(path)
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
	active_note_file_dialog.popup_file_dialog()


# ---------------------------------------------------------------- Persistence

# ---------------------------------------------------------------- Nextcloud / WebDAV Sync

func _setup_webdav_sync() -> void:
	if webdav_sync != null:
		return
	webdav_sync = WebDavSync.new()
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
	target_lf = WebDavSync.clean_local_folder(target_lf)
	var prev_syncing := _syncing_toolbar
	_syncing_toolbar = true
	opt_sync_local_folder.clear()
	opt_sync_local_folder.add_item("All Notebooks", 0)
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
	var cfg := webdav_sync.get_config()
	var prev_syncing := _syncing_toolbar
	_syncing_toolbar = true
	if chk_sync_enabled != null:
		chk_sync_enabled.set_pressed_no_signal(bool(cfg.get("enabled", false)))
	if edit_sync_url != null:
		edit_sync_url.text = str(cfg.get("url", ""))
	if edit_sync_folder != null:
		edit_sync_folder.text = str(cfg.get("remote_folder", WebDavSync.DEFAULT_REMOTE_FOLDER))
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
		var ts := webdav_sync.get_last_sync_ts()
		if ts > 0.0:
			var dt := Time.get_datetime_dict_from_unix_time(int(ts))
			_set_sync_status("Last synced %02d:%02d" % [int(dt["hour"]), int(dt["minute"])], Color(0.60, 0.90, 0.70))
		else:
			_set_sync_status("Configured — ready to sync", Color(0.80, 0.88, 0.98))
	else:
		_set_sync_status("Enter Nextcloud WebDAV URL, username, and app password.", Color(0.85, 0.88, 0.94, 0.85))


func _save_sync_config_from_ui() -> void:
	if webdav_sync == null:
		return
	var iv_idx := opt_sync_interval.selected if opt_sync_interval != null else 2
	var iv_sec: int = SYNC_INTERVAL_SECS[clampi(iv_idx, 0, SYNC_INTERVAL_SECS.size() - 1)]
	var cur := webdav_sync.get_config()
	cur["enabled"] = chk_sync_enabled.button_pressed if chk_sync_enabled != null else false
	cur["url"] = edit_sync_url.text.strip_edges() if edit_sync_url != null else ""
	var sel_lf := ""
	if opt_sync_local_folder != null and opt_sync_local_folder.selected >= 0:
		var meta_v: Variant = opt_sync_local_folder.get_item_metadata(opt_sync_local_folder.selected)
		if meta_v != null:
			sel_lf = str(meta_v)
	cur["remote_folder"] = edit_sync_folder.text.strip_edges() if edit_sync_folder != null else WebDavSync.DEFAULT_REMOTE_FOLDER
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
	var cfg := webdav_sync.get_config()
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
	var show_btn := webdav_sync.is_configured()
	var tip := "Sync with Nextcloud / WebDAV"
	if syncing:
		tip = "Syncing with Nextcloud..."
	elif not _sync_status_msg.is_empty():
		tip = "Sync with Nextcloud (%s)" % _sync_status_msg
	notes_manager.set_sync_button_state(show_btn, syncing, tip)
	var cfg := webdav_sync.get_config()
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
		_set_sync_status("Enter URL, username, and app password first.", Color(0.98, 0.68, 0.55))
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
		var dt := Time.get_datetime_dict_from_unix_time(int(res.get("sync_ts", Time.get_unix_time_from_system())))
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
				notes_manager.mark_preview_stale(folder, title)
				for c in canvases:
					if c != null and c.current_notebook == folder and c.current_note == title:
						if not c._is_content_dirty() and c.live == null and not c._is_editing_text():
							c.load_notes()
							c._refresh()
			if notes_manager.visible:
				notes_manager.refresh_dialog(true)
			_sync_suppress_local_event = false
	else:
		_set_sync_status("Sync error: %s" % str(res.get("error", "unknown")), Color(1.0, 0.55, 0.55))
	_update_sync_browser_btn(false)


var _ws_save_mutex := Mutex.new()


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
	if save_all_notes:
		_ws_save_mutex.lock()
		NotesManager.atomic_write_text(WORKSPACE_SAVE_PATH, json_str)
		_ws_save_mutex.unlock()
	else:
		var mtx := _ws_save_mutex
		var p := WORKSPACE_SAVE_PATH
		WorkerThreadPool.add_task(func():
			mtx.lock()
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


func _load_workspace() -> void:
	if not FileAccess.file_exists(WORKSPACE_SAVE_PATH):
		if canvases.is_empty():
			_create_canvas_tab(default_notebook, "Quick Note 1", false, false, false)
			_create_canvas_tab(default_notebook, "Quick Note 2", false, false, false)
			active_tab_idx = 0
		_update_view_mode_layout()
		return

	var parsed = JSON.parse_string(FileAccess.get_file_as_string(WORKSPACE_SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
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
		if not st_in.has("ui_dark_mode"):
			var load_tid := str(workspace_settings.get("ui_theme", "midnight"))
			if UI_THEME_DEFS.has(load_tid):
				workspace_settings["ui_dark_mode"] = not bool(UI_THEME_DEFS[load_tid].get("is_light", false))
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
	var ol_w := float(workspace_settings.get("outline_popup_w", 0.0))
	var ol_h := float(workspace_settings.get("outline_popup_h", 0.0))
	if ol_w >= 220.0 and ol_h >= 150.0:
		_pdf_outline_custom_size = Vector2(ol_w, ol_h)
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


func _run_backup_to_path(dest_path: String) -> Dictionary:
	if notes_manager == null:
		return {"ok": false, "error": "Notes manager unavailable"}
	var res := notes_manager.backup_all_notes_to_zip(dest_path)
	if bool(res.get("ok", false)):
		var fcnt := int(res.get("files", 0))
		var bsz := int(res.get("bytes", 0))
		var fname := dest_path.get_file()
		if fname == "":
			fname = "backup.zip"
		_set_backup_status("Backup saved: %s (%d files, %s)" % [fname, fcnt, _format_bytes(bsz)], false)
	else:
		_set_backup_status("Backup failed: %s" % str(res.get("error", "Unknown error")), true)
	return res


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
		var res := _run_backup_to_path(out_path)
		if bool(res.get("ok", false)) and FileAccess.file_exists(out_path):
			if IOSBridge.is_available():
				IOSBridge.share_file(out_path)
		return
	if OS.get_name() == "Web":
		var tmp_path := "user://_backup_web_tmp.zip"
		var res := notes_manager.backup_all_notes_to_zip(tmp_path)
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
	backup_zip_dialog.popup_file_dialog()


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
	var existing := btn.get_node_or_null("PresetVisualOverlay")
	if existing != null and existing is Control:
		existing.mouse_filter = Control.MOUSE_FILTER_IGNORE
		existing.set_meta("preset", preset)
		existing.queue_redraw()
		return
	var ov := Control.new()
	ov.name = "PresetVisualOverlay"
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.set_meta("preset", preset)
	ov.draw.connect(func():
		var pr: Dictionary = ov.get_meta("preset", {})
		var sz := ov.size
		if sz.x < 8.0 or sz.y < 8.0:
			return
		var pal := _get_active_theme_def()
		var theme_txt: Color = pal.get("text", Color(0.94, 0.96, 1.0) if not UiIcons.light_ui_mode else Color(0.12, 0.14, 0.18))
		var theme_bg: Color = pal.get("panel_bg", Color(0.12, 0.14, 0.18) if not UiIcons.light_ui_mode else Color(0.94, 0.95, 0.97))
		var c_act := get_active_canvas()
		var canvas_dark := (c_act != null and c_act.dark_mode)
		var kind := str(pr.get("tool_kind", "pen"))
		var col_hex := str(pr.get("color", ""))
		var size_frac := clampf(float(pr.get("size_dot", 0.0)), 0.0, 1.0)
		var has_col := not col_hex.is_empty()
		var has_op := pr.has("opacity")
		var op_val := clampf(float(pr.get("opacity", 1.0)), 0.05, 1.0)
		var disp_col: Color = theme_txt
		if has_col:
			var raw_col := Color.html(col_hex)
			if canvas_dark and kind != "highlighter" and kind != "hull_highlighter":
				disp_col = InkCanvas.dark_adapt_color(raw_col)
			else:
				disp_col = raw_col
		var st_d: Variant = pr.get("settings", {})
		var is_dashed_pr := false
		var is_filled_pr := false
		var fill_op_pr := 0.5
		if st_d is Dictionary:
			is_dashed_pr = bool((st_d as Dictionary).get("line_dashed", false))
			is_filled_pr = bool((st_d as Dictionary).get("shape_fill_enabled", false)) or bool((st_d as Dictionary).get("pen_fill_enabled", false))
			fill_op_pr = clampf(float((st_d as Dictionary).get("fill_opacity", 0.5)), 0.15, 1.0)
		if is_filled_pr:
			var btn_rad := int(pal.get("btn_radius", 6))
			var fill_sb := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 8 if btn_rad > 0 else 1, 1.0 if btn_rad > 0 else 0.0)
			fill_sb.bg_color = Color(disp_col.r, disp_col.g, disp_col.b, clampf(fill_op_pr * 0.42, 0.09, 0.24))
			fill_sb.set_corner_radius_all(maxi(0, btn_rad - 2))
			ov.draw_style_box(fill_sb, Rect2(Vector2(2.5, 2.5), sz - Vector2(5.0, 5.0)))
		if is_dashed_pr:
			var dcol := Color(theme_txt.r, theme_txt.g, theme_txt.b, 0.72)
			var dy := sz.y - 4.5
			ov.draw_line(Vector2(4.0, dy), Vector2(6.5, dy), dcol, 1.3, true)
			ov.draw_line(Vector2(8.5, dy), Vector2(11.0, dy), dcol, 1.3, true)
		if has_col or size_frac > 0.01:
			var r := lerpf(2.5, 5.2, size_frac) if size_frac > 0.01 else 3.8
			var dc := Vector2(sz.x - r - 3.5, sz.y - r - 3.5)
			var ring_col := Color(theme_bg.r, theme_bg.g, theme_bg.b, 0.78)
			if absf(disp_col.get_luminance() - theme_bg.get_luminance()) < 0.20:
				ring_col = Color(theme_txt.r, theme_txt.g, theme_txt.b, 0.55)
			if has_op:
				ov.draw_circle(dc, r, Color(theme_bg.r, theme_bg.g, theme_bg.b, 0.9), true, -1.0, true)
				ov.draw_circle(dc, r, Color(disp_col.r, disp_col.g, disp_col.b, clampf(op_val, 0.18, 1.0)), true, -1.0, true)
				ov.draw_arc(dc, r + 0.5, 0.0, TAU, 24, ring_col, 0.9, true)
				ov.draw_arc(dc, r + 0.6, -PI * 0.5, -PI * 0.5 + TAU * op_val, 24, disp_col, 1.35, true)
			else:
				ov.draw_circle(dc, r, disp_col, true, -1.0, true)
				ov.draw_arc(dc, r + 0.4, 0.0, TAU, 24, ring_col, 1.0, true)
	)
	btn.add_child(ov)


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
				_on_tool_preset_button_pressed(cap_pid)
			)
			tool_preset_buttons[pid] = pb
		pb.custom_minimum_size = Vector2(btn_side, btn_side)
		UiIcons.apply_button_icon(pb, str(pr.get("icon", "pen")), tool_icon_px)
		pb.tooltip_text = "%s — Click to activate; click again to edit" % str(pr.get("name", "Tool Preset"))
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
				"stroke_end_catchup": c.stroke_end_catchup, "line_dashed": c.line_dashed,
				"pen_fill_enabled": c.pen_fill_enabled, "fill_opacity": c.fill_opacity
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
				"color_hex": col_hex, "highlighter_opacity": c.highlighter_opacity, "smoothing": c.smoothing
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


func _save_current_tool_as_preset(add_to_toolbar: bool = true) -> void:
	var c := get_active_canvas()
	if c == null:
		return
	var pr := _build_preset_dict_from_canvas(c)
	if pr.is_empty():
		return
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


func _apply_tool_settings_dict(c: InkCanvas, kind: String, st: Dictionary) -> void:
	match kind:
		"pen":
			c.brush_size = clampf(float(st.get("brush_size", c.brush_size)), 0.2, 25.0)
			c.color_index = clampi(int(st.get("color_index", c.color_index)), 0, maxi(0, c.colors.size() - 1))
			c.width_dynamics_mode = int(st.get("width_dynamics_mode", c.width_dynamics_mode))
			c.width_dynamics_strength = float(st.get("width_dynamics_strength", c.width_dynamics_strength))
			c.nib_angle_deg = float(st.get("nib_angle_deg", c.nib_angle_deg))
			c.pressure_curve_mode = int(st.get("pressure_curve_mode", c.pressure_curve_mode))
			c.stroke_taper_mode = int(st.get("stroke_taper_mode", c.stroke_taper_mode))
			c.stroke_taper_strength = float(st.get("stroke_taper_strength", c.stroke_taper_strength))
			c.smoothing_algorithm = int(st.get("smoothing_algorithm", c.smoothing_algorithm))
			c.smoothing = float(st.get("smoothing", c.smoothing))
			c.stroke_end_catchup = bool(st.get("stroke_end_catchup", c.stroke_end_catchup))
			c.line_dashed = bool(st.get("line_dashed", false))
			c.pen_fill_enabled = bool(st.get("pen_fill_enabled", false))
			c.fill_opacity = float(st.get("fill_opacity", c.fill_opacity))
		"highlighter":
			c.highlighter_size = clampf(float(st.get("highlighter_size", c.highlighter_size)), 4.0, 50.0)
			c.highlighter_color_index = clampi(int(st.get("highlighter_color_index", c.highlighter_color_index)), 0, maxi(0, c.colors.size() - 1))
			c.highlighter_opacity = float(st.get("highlighter_opacity", c.highlighter_opacity))
			c.smoothing = float(st.get("smoothing", c.smoothing))
		"hull_highlighter":
			c.hull_highlighter_rect_mode = bool(st.get("hull_highlighter_rect_mode", false))
			c.highlighter_color_index = clampi(int(st.get("highlighter_color_index", c.highlighter_color_index)), 0, maxi(0, c.colors.size() - 1))
			c.hull_highlighter_opacity = float(st.get("hull_highlighter_opacity", c.hull_highlighter_opacity))
			c.hull_highlighter_radius = float(st.get("hull_highlighter_radius", c.hull_highlighter_radius))
			c.rect_highlight_corner_radius = float(st.get("rect_highlight_corner_radius", c.rect_highlight_corner_radius))
		"shape":
			c.line_shape_mode = str(st.get("line_shape_mode", "line"))
			c.brush_size = clampf(float(st.get("brush_size", c.brush_size)), 0.2, 25.0)
			c.color_index = clampi(int(st.get("color_index", c.color_index)), 0, maxi(0, c.colors.size() - 1))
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
			c.color_index = clampi(int(st.get("color_index", c.color_index)), 0, maxi(0, c.colors.size() - 1))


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
	_apply_tool_settings_dict(c, kind, st)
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
					var tool_icon_px := roundf(18.0 * clampf(float(workspace_settings.get("toolbar_scale", 1.0)), 0.7, 1.8))
					UiIcons.apply_button_icon(pb, str(updated.get("icon", "pen")), tool_icon_px)
					_attach_preset_visual_badge(pb, updated)
			return


func _ensure_stamp_popup() -> void:
	if stamp_popup != null:
		return
	stamp_popup = PanelContainer.new()
	stamp_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	stamp_popup.visible = false
	stamp_popup.add_theme_stylebox_override("panel", _make_hud_style(10, 10, 10))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.custom_minimum_size = Vector2(300, 0)
	stamp_popup.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var lbl := Label.new()
	lbl.text = "Stamps"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(lbl)
	var b_x := Button.new()
	b_x.text = "×"
	b_x.focus_mode = Control.FOCUS_NONE
	b_x.pressed.connect(func(): stamp_popup.visible = false)
	hdr.add_child(b_x)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 4)
	vb.add_child(act_row)
	var b_sel := Button.new()
	b_sel.text = "+ From Selection"
	b_sel.add_theme_font_size_override("font_size", 11)
	b_sel.focus_mode = Control.FOCUS_NONE
	b_sel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_sel.pressed.connect(func():
		var c := get_active_canvas()
		if c != null and (not c.selected_strokes.is_empty() or not c.selected_images.is_empty()):
			_on_canvas_save_stamp_requested(c.selected_strokes.duplicate(), c.selected_images.duplicate())
	)
	act_row.add_child(b_sel)
	var b_img := Button.new()
	b_img.text = "+ Image..."
	b_img.add_theme_font_size_override("font_size", 11)
	b_img.focus_mode = Control.FOCUS_NONE
	b_img.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_img.pressed.connect(_open_add_image_stamp_dialog)
	act_row.add_child(b_img)

	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(290, 220)
	vb.add_child(sc)
	stamp_grid_vbox = VBoxContainer.new()
	stamp_grid_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stamp_grid_vbox.add_theme_constant_override("separation", 4)
	sc.add_child(stamp_grid_vbox)
	canvas_area.add_child(stamp_popup)


func _open_add_image_stamp_dialog() -> void:
	if stamp_image_dialog == null:
		stamp_image_dialog = FileDialog.new()
		stamp_image_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		stamp_image_dialog.access = FileDialog.ACCESS_FILESYSTEM
		stamp_image_dialog.use_native_dialog = (OS.get_name() in ["Android", "iOS"])
		stamp_image_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Images"])
		stamp_image_dialog.file_selected.connect(func(path: String):
			var img := Image.load_from_file(ProjectSettings.globalize_path(path))
			if img != null and not img.is_empty():
				var st := StemTools.create_stamp_from_image(path.get_file().get_basename(), img)
				if not st.is_empty():
					var arr := StemTools.load_user_stamps()
					arr.append(st)
					StemTools.save_user_stamps(arr)
					_rebuild_stamp_grid()
		)
		add_child(stamp_image_dialog)
	stamp_image_dialog.popup_file_dialog()


func _open_stamp_popup() -> void:
	_hide_all_popups()
	_ensure_stamp_popup()
	_rebuild_stamp_grid()
	_position_popup_near(stamp_popup, btn_insert_plus if btn_insert_plus != null else btn_settings)


func _rebuild_stamp_grid() -> void:
	if stamp_grid_vbox == null:
		return
	for ch in stamp_grid_vbox.get_children():
		ch.queue_free()
	var list: Array[Dictionary] = StemTools.load_user_stamps()
	if list.is_empty():
		var emp := Label.new()
		emp.text = "No stamps yet. Select strokes or an image and click '+ From Selection' (or '+ Image...')."
		emp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		emp.custom_minimum_size = Vector2(260, 0)
		emp.add_theme_font_size_override("font_size", 11)
		stamp_grid_vbox.add_child(emp)
		return
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	flow.custom_minimum_size = Vector2(276, 0)
	stamp_grid_vbox.add_child(flow)
	var dark_ui := not UiIcons.light_ui_mode
	for st in list:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(76, 76)
		var st_box := StyleBoxFlat.new()
		st_box.bg_color = Color(1, 1, 1, 0.06) if dark_ui else Color(0, 0, 0, 0.05)
		st_box.border_color = Color(1, 1, 1, 0.16) if dark_ui else Color(0, 0, 0, 0.14)
		st_box.set_border_width_all(1)
		st_box.set_corner_radius_all(6)
		card.add_theme_stylebox_override("panel", st_box)

		var holder := Control.new()
		holder.custom_minimum_size = Vector2(72, 72)
		card.add_child(holder)

		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.tooltip_text = str(st.get("name", "Stamp"))
		var st_copy: Dictionary = st
		b.pressed.connect(func():
			var c := get_active_canvas()
			if c != null:
				if str(st_copy.get("kind", "vector")) == "image":
					var im := StemTools.load_stamp_image(st_copy)
					if im != null:
						c.insert_image_stamp(im)
				else:
					var col := c._safe_color(c.color_index)
					var ss := StemTools.instantiate_stamp_strokes(st_copy, c.get_viewport_center_world(), 110.0, col, maxf(1.8, c.brush_size))
					c.insert_strokes_group(ss, true)
			stamp_popup.visible = false
		)
		holder.add_child(b)

		if str(st.get("kind", "vector")) == "image":
			var im := StemTools.load_stamp_image(st)
			if im != null:
				var tr := TextureRect.new()
				tr.texture = ImageTexture.create_from_image(im)
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
				tr.set_anchors_preset(Control.PRESET_FULL_RECT)
				tr.offset_left = 4
				tr.offset_top = 4
				tr.offset_right = -4
				tr.offset_bottom = -4
				holder.add_child(tr)
		else:
			var pv := StemTools.make_vector_stamp_preview_control(st, dark_ui)
			pv.set_anchors_preset(Control.PRESET_FULL_RECT)
			pv.offset_left = 4
			pv.offset_top = 4
			pv.offset_right = -4
			pv.offset_bottom = -4
			holder.add_child(pv)

		var b_del := Button.new()
		b_del.text = "×"
		b_del.add_theme_font_size_override("font_size", 10)
		b_del.focus_mode = Control.FOCUS_NONE
		b_del.custom_minimum_size = Vector2(18, 18)
		b_del.position = Vector2(52, 2)
		var sid := str(st.get("id", ""))
		b_del.pressed.connect(func():
			StemTools.delete_user_stamp(sid)
			_rebuild_stamp_grid()
		)
		holder.add_child(b_del)
		flow.add_child(card)


func _on_canvas_save_stamp_requested(src_strokes: Array, src_images: Array = []) -> void:
	var existing := StemTools.load_user_stamps()
	var added := false
	var typed_s: Array[Stroke] = []
	for s in src_strokes:
		if s is Stroke:
			typed_s.append(s)
	if not typed_s.is_empty():
		var st := StemTools.create_stamp_from_strokes("Stamp %d" % (existing.size() + 1), typed_s)
		if not st.is_empty():
			existing.append(st)
			added = true
	else:
		for im_item in src_images:
			if im_item is NoteImage:
				var ni := im_item as NoteImage
				if not ni.is_pdf_document_page() and ni.texture != null:
					var raw_im: Image = ni.texture.get_image()
					if raw_im != null and not raw_im.is_empty():
						var st_i := StemTools.create_stamp_from_image("Image %d" % (existing.size() + 1), raw_im)
						if not st_i.is_empty():
							existing.append(st_i)
							added = true
							break
	if added:
		StemTools.save_user_stamps(existing)
		_open_stamp_popup()


func _on_canvas_send_to_formula_sheet_requested(bundle: Dictionary) -> void:
	var c := get_active_canvas()
	if c == null or bundle.is_empty() or c.current_notebook.is_empty():
		return
	var nb := c.current_notebook
	var target_note := "Formula Sheet"
	for cv in canvases:
		if cv != null and cv.current_notebook == nb and cv.current_note == target_note:
			cv.append_bundle_below(bundle)
			cv.save_notes(true)
			return
	var nb_dir := notes_manager.get_folder_dir(nb) if notes_manager != null else ("user://notebooks/" + nb)
	if not DirAccess.dir_exists_absolute(nb_dir):
		DirAccess.make_dir_recursive_absolute(nb_dir)
	var note_path := notes_manager.get_note_path(nb, target_note) if notes_manager != null else nb_dir.path_join(target_note + ".json")
	var data: Dictionary = {"strokes": [], "texts": [], "images": []}
	if FileAccess.file_exists(note_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(note_path))
		if parsed is Dictionary:
			data = parsed
	var tmp_c := InkCanvas.new()
	tmp_c.current_notebook = nb
	tmp_c.current_note = target_note
	for sd in data.get("strokes", []):
		if sd is Dictionary:
			var st := Stroke.from_dict(sd)
			tmp_c.strokes.append(st)
			tmp_c.draw_order.append(st)
	for td in data.get("texts", []):
		if td is Dictionary:
			var nt := NoteText.from_dict(td)
			tmp_c.texts.append(nt)
			tmp_c.draw_order.append(nt)
	tmp_c.append_bundle_below(bundle)
	var out_strokes: Array = []
	for s in tmp_c.strokes:
		out_strokes.append(s.to_dict())
	var out_texts: Array = []
	for t in tmp_c.texts:
		out_texts.append(t.to_dict())
	data["strokes"] = out_strokes
	data["texts"] = out_texts
	var f := FileAccess.open(note_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()
	tmp_c.free()

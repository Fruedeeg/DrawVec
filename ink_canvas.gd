class_name InkCanvas
extends Control

enum Tool { PEN, LINE, TEXT, HIGHLIGHTER, HULL_HIGHLIGHTER, ERASER, LASSO_ERASER, LASSO_SELECT, SCREENSHOT, VERTICAL_SPACE }

enum SliderPlacement { NONE, POPUP, TOP, BOTH }

enum GridType { NONE, DOTS, LINES, GRID, ISO, ISO_DOTS, HEX, ENGINEERING, MILLIMETER, SEMI_LOG, LOG_LOG, MUSIC, NOTEBOOK, HANDWRITING, STORYBOARD, POLAR }
const Markdown := preload("res://markdown.gd")
const Practice := preload("res://practice.gd")
const Handwriting := preload("res://handwriting.gd")
const Jobs := preload("res://jobs.gd")
const FineToggle := preload("res://fine_toggle.gd")
const FineSlider := preload("res://fine_slider.gd")
const Papers := preload("res://papers.gd")
const PageMargins := preload("res://page_margins.gd")
const TextPick := preload("res://text_pick.gd")
const Sure := preload("res://sure.gd")
static var CropView: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://crop_view.gd")
const PictureLook := preload("res://picture_look.gd")
const KeptMask := preload("res://kept_mask.gd")
const DarkPages := preload("res://dark_pages.gd")
var ink_viewport: SubViewport
var ink_shown: TextureRect
var ink_layer: Node2D
var _glaze_viewport: SubViewport
var _glaze_parts: Array[Node2D] = []
var _live_mode := 0
var _live_stored := false
var _sel_light_mat: ShaderMaterial
var _sel_dark_mat: ShaderMaterial
var _sel_turns: Array = []               # selected ink and selected glazes, taking turns: the even ones are ink
var _sel_parts: Array[Node2D] = []       # draw what comes after the first turn
var _sel_glaze_viewport: SubViewport     # like _glaze_viewport, for what is selected
var _sel_glaze_parts: Array[Node2D] = []
var _ink_parts: Array[Node2D] = []       # what comes after the first glaze: one for each change
var _ink_plan: Array = []                # for each of them: [is a glaze, entries of _ink_batches]
var _ink_glazed := false

const DEFAULT_LAYER_ID := "layer_1"
enum LayerBlendMode { NORMAL, MULTIPLY, SCREEN, ADD, OVERLAY, DARKEN, LIGHTEN }   # and those in LAYER_BLEND_NAMES that follow
const LAYER_BLEND_NAMES: Array[String] = ["Normal", "Multiply", "Screen", "Add", "Overlay", "Darken", "Lighten",
	"Soft Light", "Hard Light", "Color Dodge", "Color Burn", "Difference", "Hue", "Saturation", "Color", "Luminosity"]
var layers: Array[Dictionary] = []       # bottom-to-top: [{id, name, visible, locked, opacity, blend_mode, clip_below}]
var active_layer_id: String = DEFAULT_LAYER_ID
var _layer_seq: int = 1
var _layers_ver: int = 0
var _layer_idx := {}                     # id -> place in layers
var _stack: LayerStack
signal layers_changed
var picks_layer := false
var fade_layers := 1.0                    # how much is seen of all other layers
signal layer_blocked(reason: String)

@export var grid_type: GridType = GridType.NONE
@export var grid_spacing: float = 32.0
@export var grid_color := Color(0.62, 0.62, 0.66, 0.45)
@export var grid_line_scale: float = 1.0

@export var highlighter_size := 16.0:
	set(v):
		if is_equal_approx(highlighter_size, v):
			return
		highlighter_size = v
		if is_node_ready() and not selected_strokes.is_empty():
			_change_selected_strokes_size(v)
			
@export var paper_color := Color(0.98, 0.97, 0.94)
@export var dark_mode: bool = false
## What pictures do on a dark page. 0: stay, 1: drawings turn dark, 2: all of them do
@export var dark_pictures := 1
@export_range(1.0, 2.2, 0.05) var dark_pdf_contrast: float = 1.55
var pdf_look := {"paper": 0.085, "text": 0.91, "colors": 1.0, "photos": true, "photo_light": 0.9, "clean": true, "ink": 0.15, "tint": "gray"}
var _look_sent := 0
@export var brush_size := 2.5:
	set(v):
		if is_equal_approx(brush_size, v):
			return
		brush_size = v
		if is_node_ready() and not selected_strokes.is_empty():
			_change_selected_strokes_size(v)
var saved_pen_preset_size: float = -1.0
var custom_outline: Array[Dictionary] = []
var _custom_outline_ver: int = 0
var _last_reported_custom_outline_idx: int = -1
var _last_reported_outline_sel: bool = false

@export var text_size := 20.0:
	set(v):
		var clamped := clampf(v, 4.0, 400.0)
		var same := is_equal_approx(text_size, clamped)
		text_size = clamped
		if not is_node_ready():
			return
		if _is_editing_text():
			text_editor.apply_font_size(clamped)
			_update_text_format_menu()
			_refresh()
		elif not selected_texts.is_empty():
			_change_selected_texts_size(clamped)
		elif same:
			return

@export_range(0.0, 1.0) var smoothing := 0.2
@export var smoothing_algorithm: int = StrokeSmoother.Algorithm.ONE_EURO
@export var stroke_end_catchup: bool = true
@export var end_catchup_strength: float = 1.0
## What the pen leaves behind, see ink_brush.gd. Replaced as a whole, never changed in place.
const InkBrush := preload("res://ink_brush.gd")
const Paint := preload("res://paint.gd")
const InkSteps := preload("res://ink_steps.gd")
const LayerStack := preload("res://layer_stack.gd")
const PaperGrain := preload("res://paper_grain.gd")
const BrushCursor := preload("res://brush_cursor.gd")
const PenLooks := preload("res://pen_looks.gd")
var pen_look := {}
var hl_look := {}
## What changes the width in the Own Mix, see PenDynamics.MIX.
var width_mix := {"pressure": 0.7}
@export var line_cleanup: float = 0.5        # evens out small wobbles, 0 = off, 0.5 = usual
@export var width_response: float = 0.5      # how quickly the width follows, 0 = lazy, 1 = at once
@export var stroke_taper_length: float = 1.0
@export var ink_effect: int = PenDynamics.Ink.SOLID
@export var ink_strength: float = 1.0
@export var ink_length: float = 300.0
@export var ink_color2: String = "light"
@export var use_pressure := true
@export var min_pressure_scale := 0.3
@export var pressure_curve_mode: int = PenDynamics.PressureCurve.BALANCED
@export var width_dynamics_mode: int = PenDynamics.Mode.PRESSURE_LINEAR
@export_range(0.0, 1.0) var width_dynamics_strength: float = 1.0
@export_range(0.0, 180.0) var nib_angle_deg: float = 45.0
@export var stroke_taper_mode: int = PenDynamics.TaperMode.NONE
@export_range(0.0, 1.0) var stroke_taper_strength: float = 0.5
@export_range(1, 4) var supersample := 2
@export_range(0.5, 1.0) var canvas_render_scale: float = 1.0
@export_enum("Disabled:0", "2x:1", "4x:2", "8x:3") var msaa_level: int = Viewport.MSAA_4X
@export_enum("Off:0", "2x:1", "4x:2") var live_stroke_aa: int = 2
var live_ink_viewport: SubViewport
var live_ink_layer: Node2D
var live_ink_shown: TextureRect
var _live_ink_mat: ShaderMaterial
var _live_ink_vp_size := Vector2i(2, 2)
@export_enum("Low:0", "Medium:1", "High:2") var pdf_quality: int = 2
@export var fast_nav_low_res := false
@export_range(0.5, 1.0, 0.05) var pdf_scale_mult: float = 1.0
@export_range(2.0, 16.0, 0.5) var pdf_max_zoom_scale: float = 12.0
@export var pdf_max_tex_side: int = 4096
@export var pdf_deep_tiles_enabled: bool = true
@export_range(0, 4) var pdf_preload_pages: int = 2
@export_range(24, 512, 32) var pdf_cache_mb: int = 192
@export_range(1, 4) var pdf_worker_threads: int = 3
@export_range(40, 600, 10) var pdf_zoom_debounce_ms: int = 60
@export var raw_stylus_input: bool = true
@export var unload_inactive_tab_pdfs: bool = true
@export var low_end_shaders: bool = false
@export var low_ram_mode: bool = false
var _tab_hibernated: bool = false
var _hl_active_slots: int = 0
@export var hide_os_cursor := true
@export var show_pen_tip := true
var cursor_style := 0              # 0: the shape of the brush, 1: a circle, 2: a dot
@export var selection_fill_enabled := false
@export var select_strokes := true
@export var select_highlights := true
@export var select_images := true
@export var select_pdfs := true
@export var selection_rect_mode := false
@export var hull_highlighter_rect_mode := false
@export_range(0.0, 50.0) var hull_highlighter_radius := 8.0
@export_range(0.0, 200.0) var rect_highlight_corner_radius := 0.0
@export_range(0.0, 200.0) var shape_corner_radius := 0.0
@export var pen_fill_enabled := false
@export var shape_fill_enabled := false
@export_range(0.05, 1.0) var fill_opacity := 0.35
@export var eraser_radius_px := 14.0
@export var eraser_partial := true
@export var lasso_eraser_partial := false
@export var lasso_eraser_rect_mode := false
@export var eraser_affects_highlighters := true
@export var pen_inverted_uses_whole_stroke := true
@export var auto_select_inserted := true
## What tapping with two or three fingers and holding one still does; "" does nothing. The names
## are those of the workspace's gesture list.
var tap2_action := "undo"
var tap3_action := "redo"
var tap4_action := ""
var tap5_action := ""
var fingers := preload("res://finger_drag.gd").new()    # drags and rests with several fingers
var pen_taps := preload("res://pen_taps.gd").new(self)
var hold_action := "menu"
var left_handed := false                  # menus open away from the writing hand
@export var line_shape_mode: String = "line"   # "line", "arrow", "rect", "circle", "triangle", "curve", "coords", "grid"
@export var grid_shape_rows: int = 4
@export var grid_shape_cols: int = 4
@export var coord_axes_mode: int = 0
@export var coord_arrows: int = 1
@export var coord_ticks: bool = true
@export var coord_grid: bool = false
@export_range(8.0, 200.0) var coord_tick_step: float = 32.0
@export_range(0.35, 3.0) var arrow_head_scale := 1.0
@export var arrow_head_style := 0
@export var line_dashed := false
@export var dash_length_scale := 1.0
@export var dash_gap_scale := 1.0
@export var hold_shape_enabled := true
@export var hold_shape_delay := 0.45:
	set(v):
		hold_shape_delay = clampf(v, 0.15, 2.0)
		if _hold_shape_timer != null:
			_hold_shape_timer.wait_time = hold_shape_delay
@export var zoom_step_factor := 1.1
@export var pan_inertia_enabled := true
@export_range(0.5, 8.0) var pan_inertia_decay := 2.6
@export var vertical_scroll_lock_enabled := true
@export_range(5.0, 45.0) var vertical_scroll_lock_angle := 22.0
@export var palm_rejection_ms := 400
@export var finger_draw_mode := false
@export var touch_hold_menu_delay := 0.28:
	set(v):
		touch_hold_menu_delay = clampf(v, 0.08, 1.5)
		if _touch_hold_timer != null:
			_touch_hold_timer.wait_time = touch_hold_menu_delay
@export var pdf_dual_page := false
@export var pdf_cover_alone := false
const PdfLinks := preload("res://pdf_links.gd")
const NoteLinks := preload("res://note_links.gd")
static var PageOrder: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get:
		if PageOrder == null:
			PageOrder = load("res://page_order.gd")
		return PageOrder
const PdfLook := preload("res://pdf_look.gd")
static var PdfParts: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://pdf_parts.gd")
const PdfTwins := preload("res://pdf_twins.gd")
signal link_followed(was: Vector2, z: float)   # the view before, to go back to
signal note_link_followed(url: String, beside: bool)
signal note_wanted                       # [[ was typed in a text
const Snapper := preload("res://snapper.gd")
var snapper := Snapper.new()
var _drag_no := 0                        # counts drags, so that what to snap to is gathered once for each
var text_pick := TextPick.new()          # text in PDFs: select, mark, find
var margins := PageMargins.new()          # around the pages of a PDF
var pdf_margin_left: float:
	get: return margins.left
	set(v): margins.left = clampf(v, 0.0, PageMargins.MOST)
var pdf_margin_right: float:
	get: return margins.right
	set(v): margins.right = clampf(v, 0.0, PageMargins.MOST)
var pdf_margin_bottom: float:
	get: return margins.bottom
	set(v): margins.bottom = clampf(v, 0.0, PageMargins.MOST)
@export var page_guide_mode: int = 0  # 0=Off, 1=A4, 2=Letter
@export var pdf_locked := false
@export var images_locked := false
@export var pdf_page_width := 850.0
@export var pdf_page_gap := 40.0
@export var pdf_column_gap := 28.0
@export var selection_size_slider_mode: int = SliderPlacement.BOTH
@export var selection_opacity_slider_mode: int = SliderPlacement.BOTH
@export var rotate_zone_px: float = 28.0
@export var min_selection_box_px: float = 60.0
var selection_top_bar_y: float = 14.0
@export_range(0.05, 1.0) var highlighter_opacity := 0.48
@export_range(0.05, 1.0) var hull_highlighter_opacity := 0.48
@export var highlighter_straight_line := false
var app_mode := "notes"
@export var colors: Array[Color] = [
	Color.BLACK, Color("1f4fd8"), Color("d12f2f"), Color("1c8a3a"), Color("e6a700")
]

const Tuning := preload("res://tuning.gd")
const MIN_SPACING := 0.08
const MAX_SPACING := 1.5
const WIDTH_SLOPE := 0.08
const HOLD_SHAPE_DELAY := 0.45

var current_tool := Tool.PEN
var color_index := 0                # Pen color (default: Black)
var highlighter_color_index := 4    # Highlighter / Selection Highlighter color (default: Yellow)

var strokes: Array[Stroke] = []
var images: Array[NoteImage] = []
var texts: Array[NoteText] = []
var draw_order: Array = []
var undo_stack: Array = []
var redo_stack: Array = []

# Active Note Tracking
var current_notebook := "General"
var current_note := "Quick Note"

signal tool_changed
signal tool_shortcut_requested(tool_type: int)
signal pdf_view_changed
signal popup_toolbar_edit_requested(kind: String)
signal popup_toolbar_items_changed(kind: String, items: Array)
signal stamp_placed(world_pos: Vector2)
signal color_picked(col: Color)
signal shortcut_action(id: String)
signal brush_shape_requested
signal save_sticker_requested
signal share_requested(what: String, area: Rect2)   # "selection" or "area"
signal insert_requested(kind: String, world_pos: Vector2)   # "image" or "sticker"
signal send_to_formula_sheet_requested(bundle: Dictionary)
@export var show_internal_toolbar: bool = true
# To this:

		
static var selection_clipboard: Dictionary = {}

# View navigation
# A view that isn't made of numbers shows nothing, can't be scrolled back and can't be saved
# (JSON turns it into null). So it is never taken over.
var origin := Vector2.ZERO:
	set(v):
		if v.is_finite():
			origin = v
var zoom := 1.0:
	set(v):
		if is_finite(v) and v > 0.0:
			zoom = v

# Drawing state
signal pen_down(on: bool)
signal tool_done(what: String)            # "eraser", "highlighter" or "shape" was used once
var live: Stroke = null:
	set(v):
		var was := live != null
		live = v
		if was != (v != null):
			pen_down.emit(v != null)
var live_tip := Vector2.ZERO
var _kin_dist := 0.0
var _kin_dt := 0.0
var _w_low := -1.0                    # first stage of the width filter
# The live stroke as it was sampled. What is drawn is this, evened out (PenDynamics.fair_tail):
# live.points holds the part that is final, the last few points go into its preview.
var _raw_p := PackedVector2Array()
var _raw_w := PackedFloat32Array()
var _raw_tones := PackedByteArray()
var _raw_sense := {}                   # input -> a byte per point of _raw_p
var _sense_now := {}
var _fair_w := PackedFloat32Array()    # widths of live.points before the start taper
var _fair_r := -1
var _live_len_px := 0.0
var _tone := 0.0
var _stroke_began := 0
var start_screen := Vector2.ZERO
var pen_stroke := false
var pressure := 1.0
var _stroke_speed_px := 0.0
var _stroke_accel_px: float = 0.0
var _stroke_angle := 0.0
var _stroke_has_angle := false
var _stroke_curvature: float = 0.0
var _stroke_distance_px: float = 0.0
var _stroke_tilt := Vector2.ZERO
var _stroke_roll: float = 0.0
var _stroke_has_roll: bool = false
var _last_motion_screen := Vector2.ZERO
var _last_motion_usec := 0
var filter := StrokeSmoother.new()
var sampler := CurveSampler.new()
var out_p := PackedVector2Array()
var out_w := PackedFloat32Array()

# Eraser state
var live_erasing := false
var _erase_ops: Array = []
var last_erase_world := Vector2.ZERO

# Lasso state
var lasso_active := false
var lasso_points := PackedVector2Array()
var lasso_press_screen_pos := Vector2.ZERO
var lasso_press_world_pos := Vector2.ZERO
var lasso_dragged := false
var _lasso_erased_strokes: Array = []
var _lasso_erased_texts: Array = []
var _lasso_erased_set: Dictionary = {}
var _lasso_grid: Dictionary = {}
var _lasso_grid_cell: float = 64.0
var _lasso_grid_min := Vector2i.ZERO
var _lasso_grid_max := Vector2i(-1, -1)
var _lasso_pending_erase_mask: int = 0
var _lasso_erase_flush_pending: bool = false
var _pdf_queue: Array[NoteImage] = []
var _pdf_timer: Timer
var _pdf_state: Dictionary = {"mutex": Mutex.new(), "gen": 0, "results": [], "active": 0}
var _pdf_inflight: Dictionary = {}
var _pdf_tile_queue: Array[NoteImage] = []
var _pdf_tile_inflight: Dictionary = {}
# Dark twins of pages, see pdf_twins.gd
var _dark_look := {}                     # the look they are made for
var _dark_stamp := 0                     # its number
var _look_new := 0                       # the number of the look the settings say. Another one: somebody is still trying looks
var _look_timer: Timer
var _light_timer: Timer
var _make_queue: Array[NoteImage] = []   # pages nobody knows yet whether they have a twin
var _light_queue: Array[NoteImage] = []  # dark pages whose light picture is not sharp yet
var _dark_inflight: Dictionary = {}
var _dark_tile_inflight: Dictionary = {}
var _making: Dictionary = {}
var _dark_near := Rect2()                # pages here get their large dark picture right away
var _dark_far := Rect2()                 # and pages out there don't even keep the small one
var _snap_until := 0                     # light pictures stay until then, see _light_pages
var _held_until := 0                     # when to stop waiting for twins, see _light_needed
const STAND_IN := 150                    # that many ms a page waits for its twin before it gets shown the old way, first small
const STAND_IN_SHARP := 500              # and then sharp
var _pdf_task_ids: Array[int] = []
var _last_pdf_update_msec := -10000
var _last_pdf_view_center := Vector2.ZERO
const MAX_PDF_WORKERS := 4
const SMALLEST_PDF_SCALE := 0.3    # pages smaller than this are shown with their preview
var _raw_input_active := false
var _background_throttled := false
var _cached_pdf_pages: Array[NoteImage] = []
var _cached_non_pdf_images: Array[NoteImage] = []
var _pdf_pages_y_sorted := false
var _pdf_max_page_h := 0.0
var _cached_draw_order_size := -1
var _cached_images_size := -1
var _cached_note_is_tall := false
var _note_tall_dirty := true
var _last_pdf_stats_origin := Vector2(INF, INF)
var _last_pdf_stats_zoom := -1.0
var _last_pdf_stats_size := Vector2.ZERO
var _last_pdf_stats_img_count := -1
var _ink_vp_was_empty := false
var _bg_hl_had_content := false

var _img_state: Dictionary = {"mutex": Mutex.new(), "gen": 0, "results": [], "active": 0}
var _img_load_queue: Array[Dictionary] = []
var _img_task_ids: Array[int] = []
const MAX_IMG_WORKERS := 2
static var _detached_asset_tids: Array[int] = []
static var _detached_tids_mutex: Mutex = Mutex.new()
var _skip_ready_load := false
var _deferred_disk_load := false
var _gui_built := false
var _cached_ui_theme_pal: Dictionary = {}
var _cached_ui_theme_refresh_icons := true
var _theme_dirty := false
var _is_disposed := false
var _note_initialized := false

# Line tool state
var line_active := false
var line_start := Vector2.ZERO
var line_end := Vector2.ZERO

# Hold-to-shape state
var _hold_shape_timer: Timer
var _hold_anchor_screen := Vector2.ZERO
var _shape_snapped := false
var _shape_kind := ""
var _shape_origin := Vector2.ZERO
var _shape_base_pts := PackedVector2Array()
var _shape_ref_vec := Vector2.ZERO
var _shape_width := 2.5
var _shape_init_half_size := Vector2.ZERO
var _shape_init_rot := 0.0
var _shape_init_cps := PackedVector2Array()

# Text tool state
var text_drag_active := false
var text_drag_start_screen := Vector2.ZERO
var text_drag_start_world := Vector2.ZERO
var text_drag_cur_world := Vector2.ZERO
var text_editor: RichNoteTextEditor
var editing_text: NoteText = null
var editing_text_is_new := false
var editing_text_orig: Dictionary = {}
var btn_edit_text: Button
var text_format_menu: PanelContainer
var btn_fmt_bold: Button
var btn_fmt_italic: Button
var btn_fmt_underline: Button
var btn_fmt_strike: Button
var slider_fmt_size: HSlider
var lbl_fmt_size: Label
var _syncing_text_menu := false
var _fmt_size_dragging := false
var _sel_slider_dragging := false
var btn_sel_dashed: Button
var btn_sel_pdf_dual: Button
var btn_sel_whole_pdf: Button
var btn_sel_lock_pdf: Button
var btn_sel_lock_img: Button
var btn_sel_crop: Button
var btn_sel_look: Button
var btn_sel_text: Button
var btn_sel_add_more: Button
var btn_sel_arrange_grid: Button
var btn_sel_group: Button
var btn_sel_use_brush: Button = null
var btn_sel_add_outline: Button
var btn_sel_to_formula: Button = null
var btn_sel_color: Button
var _sel_color_swatch_style: StyleBoxFlat
var btn_sel_fill: Button
var btn_sel_same_color: Button
var btn_sel_align_h: Button
var btn_sel_align_v: Button
var btn_sel_reset_rot: Button
var btn_tf_color: Button
var _tf_color_swatch_style: StyleBoxFlat
var btn_tf_font: Button
var _tf_font_popup: PanelContainer
var _tf_font_list: VBoxContainer
var _tf_font_scroll: ScrollContainer
var _tf_font_anchor: Control = null
var btn_touch_color: Button
var _touch_color_swatch_style: StyleBoxFlat
var btn_touch_fill: Button
var _sel_color_popup: PanelContainer
var _sel_color_quick_row: HBoxContainer
var _sel_color_picker: ColorPicker
var _sel_color_popup_mode: String = ""
var _sel_color_anchor: Control = null
var _syncing_sel_color_picker: bool = false
var _last_color_undo_msec: int = -10000
var _sel_action_hbox: HBoxContainer
var _tf_btns_hbox: HBoxContainer
var _tf_size_row: HBoxContainer
var _tm_hbox: HBoxContainer
var _sel_btn_map: Dictionary = {}
var _tf_btn_map: Dictionary = {}
var btn_tf_formula: Button
var btn_tf_markdown: Button
var btn_tf_link: Button
var _tm_btn_map: Dictionary = {}
var _popup_hold_timer: Timer
var _popup_hold_kind: String = ""
var _popup_hold_start: Vector2 = Vector2.ZERO
var _popup_hold_touch_idx: int = -1
var _popup_hold_triggered: bool = false
var _popup_edit_kind: String = ""
var _popup_edit_slots: Array[Dictionary] = []
var _popup_drag_slot_idx: int = -1
var _popup_drag_active: bool = false
var _popup_drag_start: Vector2 = Vector2.ZERO
var _popup_drag_touch_idx: int = -1
var _popup_drop_target_idx: int = -1
var _popup_drag_remove_ready: bool = false
var _popup_drop_indicator: ColorRect
var _popup_drag_ghost: PanelContainer
var theme_selection_handles: bool = true
var _sel_theme_accent: Color = Color(0.2, 0.5, 1.0, 1.0)
var _sel_theme_handle_fill: Color = Color.WHITE
var _sel_theme_sharp: bool = false
var _ui_theme_btn_radius: int = 6
var _ui_theme_border_color: Color = Color(1, 1, 1, 0.14)
var _outline_jump_flash_rect: Rect2 = Rect2()
var _outline_jump_flash_until_msec: int = 0

const CUSTOM_OUTLINE_COLORS: Array[String] = ["", "#38bdf8", "#ef4444", "#f59e0b", "#22c55e", "#a855f7", "#ec4899"]

const DEFAULT_SELECTION_POPUP_ITEMS: Array[String] = [
	"bring_front", "send_back", "drag_duplicate", "delete", "copy", "group", "save_stamp", "use_brush",
	"edit_text", "pdf_dual", "whole_pdf", "lock_pdf", "lock_img", "crop", "look", "to_text", "arrange_grid"
]
const SELECTION_POPUP_SCOPES: Array[String] = ["all", "stroke", "pdf", "image", "text_box"]
const SELECTION_POPUP_SCOPE_LABELS: Dictionary = {
	"all": "All",
	"stroke": "Strokes",
	"pdf": "PDF",
	"image": "Images",
	"text_box": "Text Box"
}
const SELECTION_POPUP_CATALOG: Array[Dictionary] = [
	{"id": "bring_front", "label": "Bring to Front", "icon": "bring_front", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "send_back", "label": "Send to Back", "icon": "send_back", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "bring_forward", "label": "Bring Forward", "icon": "bring_forward", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "send_backward", "label": "Send Backward", "icon": "send_backward", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "drag_duplicate", "label": "Drag a Copy", "icon": "drag_duplicate", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "duplicate", "label": "Duplicate", "icon": "drag_duplicate", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "copy", "label": "Copy", "icon": "copy", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "cut", "label": "Cut", "icon": "scissors", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "delete", "label": "Delete", "icon": "trash", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "color", "label": "Color", "icon": "color_swatch", "scopes": ["stroke", "text_box"]},
	{"id": "fill", "label": "Fill", "icon": "fill_bucket", "scopes": ["stroke"]},
	{"id": "rotate_90", "label": "Rotate 90°", "icon": "rotate_cw", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "rotate_ccw", "label": "Rotate -90°", "icon": "rotate_ccw", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "reset_rotation", "label": "Straighten", "icon": "reset_rotation", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "flip_h", "label": "Flip Horizontal", "icon": "flip_horizontal", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "flip_v", "label": "Flip Vertical", "icon": "flip_vertical", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "align_h", "label": "Align Horizontally", "icon": "align_horizontal", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "align_v", "label": "Align Vertically", "icon": "align_vertical", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "select_same_color", "label": "Same Color", "icon": "select_similar", "scopes": ["stroke", "text_box"]},
	{"id": "edit_text", "label": "Edit Text", "icon": "pen", "scopes": ["text_box"]},
	{"id": "dashed", "label": "Dashed", "icon": "dashed", "scopes": ["stroke"]},
	{"id": "pdf_dual", "label": "Two Pages", "icon": "book_open", "scopes": ["pdf"]},
	{"id": "whole_pdf", "label": "Select PDF", "icon": "select_all_pages", "scopes": ["pdf"]},
	{"id": "lock_pdf", "label": "Lock PDF", "icon": "lock", "scopes": ["pdf"]},
	{"id": "lock_img", "label": "Lock Images", "icon": "lock", "scopes": ["image"]},
	{"id": "crop", "label": "Crop", "icon": "crop", "scopes": ["image"]},
	{"id": "look", "label": "Dark or Original Colors", "icon": "moon", "scopes": ["pdf", "image"]},
	{"id": "to_text", "label": "Handwriting to Text", "icon": "text", "scopes": ["stroke"]},
	{"id": "arrange_grid", "label": "Grid", "icon": "layout_grid", "scopes": ["image"]},
	{"id": "group", "label": "Group / Ungroup", "icon": "group", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "add_outline", "label": "Add to Outline", "icon": "outline", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "save_stamp", "label": "Sticker", "icon": "sticker", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "use_brush", "label": "Use as Brush", "icon": "pen", "scopes": ["stroke"]},
	{"id": "share", "label": "Share as Picture", "icon": "share", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "add_more", "label": "Add to Selection", "icon": "select_add", "scopes": ["stroke", "pdf", "image", "text_box"]},
	{"id": "to_formula", "label": "Formula Sheet", "icon": "file_text", "scopes": ["stroke", "text_box", "image"]}
]
const DEFAULT_TEXT_POPUP_ITEMS: Array[String] = ["bold", "italic", "underline", "strike", "formula", "markdown"]
const TEXT_POPUP_CATALOG: Array[Dictionary] = [
	{"id": "bold", "label": "Bold", "icon": "bold"},
	{"id": "italic", "label": "Italic", "icon": "italic"},
	{"id": "underline", "label": "Underline", "icon": "underline"},
	{"id": "strike", "label": "Strike", "icon": "strikethrough"},
	{"id": "formula", "label": "Formula", "icon": "formula"},
	{"id": "markdown", "label": "Markdown", "icon": "markdown"},
	{"id": "color", "label": "Text Color", "icon": "color_swatch"},
	{"id": "font", "label": "Font", "icon": "font_family"},
	{"id": "clear_format", "label": "Clear Format", "icon": "clear_format"},
	{"id": "select_all", "label": "Select All", "icon": "select_all"},
	{"id": "copy", "label": "Copy", "icon": "copy"},
	{"id": "paste", "label": "Paste", "icon": "paste"},
	{"id": "cut", "label": "Cut", "icon": "scissors"},
	{"id": "delete", "label": "Delete", "icon": "trash"}
]
const DEFAULT_TOUCH_MENU_ITEMS: Array[String] = ["copy", "cut", "duplicate", "paste", "color", "bring_front", "send_back", "share", "to_text", "delete"]
const TOUCH_MENU_CATALOG: Array[Dictionary] = [
	{"id": "copy", "label": "Copy", "icon": "copy"},
	{"id": "cut", "label": "Cut", "icon": "scissors"},
	{"id": "delete", "label": "Delete", "icon": "trash"},
	{"id": "paste", "label": "Paste", "icon": "paste"},
	{"id": "duplicate", "label": "Duplicate", "icon": "drag_duplicate"},
	{"id": "color", "label": "Color", "icon": "color_swatch"},
	{"id": "fill", "label": "Fill", "icon": "fill_bucket"},
	{"id": "flip_h", "label": "Flip Horizontal", "icon": "flip_horizontal"},
	{"id": "flip_v", "label": "Flip Vertical", "icon": "flip_vertical"},
	{"id": "rotate_90", "label": "Rotate 90°", "icon": "rotate_cw"},
	{"id": "bring_front", "label": "Bring to Front", "icon": "bring_front"},
	{"id": "send_back", "label": "Send to Back", "icon": "send_back"},
	{"id": "add_outline", "label": "Add to Outline", "icon": "outline"},
	{"id": "share", "label": "Share as Picture", "icon": "share"},
	{"id": "add_more", "label": "Add to Selection", "icon": "select_add"},
	{"id": "crop", "label": "Crop", "icon": "crop"},
	{"id": "look", "label": "Dark or Original Colors", "icon": "moon"},
	{"id": "to_text", "label": "Handwriting to Text", "icon": "text"},
	{"id": "group", "label": "Group / Ungroup", "icon": "group"},
	{"id": "save_stamp", "label": "Save as Sticker", "icon": "sticker"},
	{"id": "select_same_color", "label": "Select Same Color", "icon": "select_similar"},
	{"id": "same_kind", "label": "Select Everything Like It", "icon": "select_all"}
]
const SELECTION_POPUP_SLIDERS: Array[Dictionary] = [
	{"id": "size", "label": "Size", "scopes": ["all", "stroke", "text_box"]},
	{"id": "opacity", "label": "Opacity", "scopes": ["all", "stroke", "image", "pdf"]},
	{"id": "fill_opacity", "label": "Fill Opacity", "scopes": ["all", "stroke"]},
	{"id": "corner_radius", "label": "Corner Radius", "scopes": ["all", "stroke"]},
	{"id": "arrow_head_size", "label": "Arrow Head Size", "scopes": ["all", "stroke"]},
	{"id": "arrow_head_style", "label": "Arrow Style", "scopes": ["all", "stroke"]},
	{"id": "grid", "label": "Grid Rows / Cols", "scopes": ["all", "stroke"]}
]
var selection_popup_items: Array[String] = DEFAULT_SELECTION_POPUP_ITEMS.duplicate()
var selection_popup_by_scope: Dictionary = {}
var selection_popup_sliders: Dictionary = {}
var _popup_edit_sel_scope: String = "all"
var _last_sel_popup_layout_key: String = ""
var text_popup_items: Array[String] = DEFAULT_TEXT_POPUP_ITEMS.duplicate()
var text_popup_show_size: bool = true
var touch_menu_items: Array[String] = DEFAULT_TOUCH_MENU_ITEMS.duplicate()
var _last_text_size_undo_msec := -10000
var _last_select_text_tap_item: NoteText = null
var _last_select_text_tap_msec: int = -10000
var _last_select_text_tap_screen := Vector2.ZERO
var _last_curve_pt_tap_msec: int = -10000
var _last_curve_pt_tap_stroke: Stroke = null
var _last_curve_pt_tap_idx := -1
var _curve_corner_hold_timer: Timer
var _curve_corner_hold_stroke: Stroke = null
var _curve_corner_hold_idx := -1
var _curve_corner_hold_press_scr := Vector2.ZERO
var _curve_close_snap_pending := false

# Selection state
var selected_strokes: Array[Stroke] = []
var selected_images: Array[NoteImage] = []
var selected_texts: Array[NoteText] = []
var selected_strokes_map: Dictionary = {}
var selected_images_map: Dictionary = {}
var selected_texts_map: Dictionary = {}
const MIN_SELECTION_BOX_SCREEN_PX := 60.0
var selection_rect := Rect2()
var selection_drag_mode := 0
var _selected_grid_line_axis: String = ""
var _selected_grid_line_idx: int = -1
var selection_drag_handle := -1
var selection_drag_start := Vector2.ZERO
var selection_initial_rect := Rect2()
var selection_initial_box_world := Rect2()
var selection_live_box_world := Rect2()
var selection_initial_angle := 0.0
var selection_move_offset := Vector2.ZERO
var selection_orig_strokes_data: Array = []
var selection_orig_images_data: Array = []
var selection_orig_texts_data: Array = []
var _text_live_reflow_active := false
var drag_duplicate_active := false
var _drag_dup_touch_index: int = -1

var selection_transform := Transform2D.IDENTITY
var selection_scale_pivot := Vector2.ZERO
var selection_scale_factor := Vector2.ONE
var selection_rot_pivot := Vector2.ZERO
var selection_rot_angle := 0.0

var _sel_live_base_node: Node2D
var _sel_live_node: Node2D
var _sel_live_bg_node: Node2D
var _sel_live_pdf_node: Node2D
var _sel_live_img_node: Node2D
var _sel_live_ink_node: Node2D
var _sel_live_aa_ink_node: Node2D
var _sel_live_top_hl_node: Node2D
var _sel_live_hl_pools: Dictionary = {"bg": [], "top": []}
var _sel_live_hl_slots: Array[int] = []
var _sel_live_active := false
var _sel_live_ro := Vector2.ZERO
var _sel_live_zoom := 1.0
var _sel_live_aa_translated_fast := false
var _sel_live_aa_rendered_once := false
var _sel_edit_flush_pending := false
var _last_lasso_erase_flush_msec := 0

var vspace_active := false
var vspace_start_y := 0.0
var vspace_cur_y := 0.0

# Touch & Palm Rejection
var active_touches: Dictionary = {}
var touch_last_seen: Dictionary = {}
var _ignored_edge_touches: Dictionary = {}
var _snap_modifier_touches: Dictionary = {}
const IOS_BOTTOM_EDGE_IGNORE_PX := 30.0
var last_pen_time_msec := -100000
var _android_stylus_hover_pos := Vector2(-10000.0, -10000.0)
var _android_stylus_hover_msec: int = -100000
var _android_stylus_hover_pressure: float = 0.0
var last_touch_time_msec := -100000
var single_touch_start_pos := Vector2.ZERO
var single_touch_dragging := false
var touch_drag_selection := false
var touch_drag_handle := -1
var gesture_initial_dist := 0.0
var gesture_initial_zoom := 1.0
var gesture_initial_mid := Vector2.ZERO
var gesture_initial_origin := Vector2.ZERO
var _touch_gesture_max_fingers := 0
var _touch_gesture_start_msec := 0
var _touch_gesture_start_pos: Dictionary = {}
var _touch_gesture_moved := false
var _touch_hold_timer: Timer
var _touch_hold_pos := Vector2.ZERO
var _touch_hold_fired := false
var _hold_slop := Tuning.hold_slop
var _finger_drawing := false
var _finger_draw_touch_idx := -1
var _finger_erase_pending := false
var _finger_erase_start := Vector2.ZERO
var _finger_gesture_lock := false
var _stylus_touch_idx: int = -1
var _stylus_erase_pending := false
var _stylus_erase_start := Vector2.ZERO
var _stylus_has_pressure := false
var _stylus_start_width_provisional: bool = false
var _recent_raw_screen: Array[Vector2] = []
var _stylus_pre_pan_origin := Vector2.ZERO

var pen_inverted := false
var panning := false
var space_down := false
const PAN_VEL_WINDOW_USEC := 95000
const PAN_PAUSE_CUTOFF_USEC := 75000
const PAN_INERTIA_STOP_PX := 12.0
var _pan_samples: Array[Dictionary] = []
var _pan_last_sample_usec: int = 0
var _pan_axis_accum := Vector2.ZERO
var _pan_axis_unlocked_x := false
var _last_reported_pdf_page: int = -1
var _last_reported_pdf_count: int = -1
var _pdf_badge_style_light: StyleBoxFlat
var _pdf_badge_style_dark: StyleBoxFlat
var _pdf_badge_style_themed: StyleBoxFlat
var _pdf_badge_text_color: Color = Color(0.96, 0.97, 0.99, 0.95)
var _pdf_badge_has_theme := false
var _pdf_badge_digit_metrics_cache := {}
var _pdf_badge_size_cache := {}
var _pan_vel_px := Vector2.ZERO
var _pan_inertia_active := false
var cursor_pos := Vector2(-100, -100)
var cursor_inside := false
# How the pen is held while it only hovers, and where it was going.
var _hover_tilt := Vector2.ZERO
var _hover_roll := 0.0
var _hover_has_roll := false
var _hover_dir := 0.0
var _hover_from := Vector2.INF

var hl_composite: ColorRect
var _hl_mat: ShaderMaterial
var _hl_pool: Array[Dictionary] = []  # pooled {vp, layer, strokes} (max 8)
var _live_hl_slot: int = -1
var _live_hl_ref: Stroke = null
var selection_opacity_row: HBoxContainer
var selection_opacity_slider: HSlider
var lbl_selection_opacity: Label
var selection_fill_opacity_row: HBoxContainer
var selection_fill_opacity_slider: HSlider
var lbl_selection_fill_opacity: Label
var _last_fill_op_undo_msec := -10000
var selection_arrow_size_row: HBoxContainer
var selection_arrow_size_slider: HSlider
var lbl_selection_arrow_size: Label
var selection_arrow_style_row: HBoxContainer
var selection_arrow_style_buttons: Array[Button] = []
var _last_arrow_undo_msec := -10000
var selection_corner_radius_row: HBoxContainer
var selection_coord_step_row: HBoxContainer
var selection_corner_radius_slider: HSlider
var lbl_selection_corner_radius: Label
var _last_corner_radius_undo_msec := -10000
var selection_coords_box: VBoxContainer
var selection_coord_mode_buttons: Array[Button] = []
var selection_coord_arrow_buttons: Array[Button] = []
var chk_sel_coord_ticks: CheckButton
var chk_sel_coord_grid: CheckButton
var slider_sel_coord_step: HSlider
var lbl_sel_coord_step: Label
var _last_coords_undo_msec := -10000
const COORD_MODE_ICONS := ["coord_cross", "coord_quad1", "coord_right", "coord_3d"]
const COORD_MODE_TOOLTIPS := ["4-Quadrant Cross Axes", "1st-Quadrant L Axes", "Right-Half (⊢) Axes", "3D XYZ Axes"]
var selection_grid_box: VBoxContainer
var slider_sel_grid_rows: HSlider
var lbl_sel_grid_rows: Label
var slider_sel_grid_cols: HSlider
var lbl_sel_grid_cols: Label
var screenshot_drag_active := false
var shot_shares := false                 # the snapshot tool sends the picture off instead of putting it on the page
var screenshot_start_screen := Vector2.ZERO
var screenshot_cur_screen := Vector2.ZERO
var _screenshot_capturing := false
const ARROW_STYLE_ORDER := [3, 2, 0, 1]
const ARROW_STYLE_ICONS := {
	3: "arrow_head_filled",
	2: "arrow_head_triangle",
	0: "arrow_head_open",
	1: "arrow_head_detached"
}
const ARROW_STYLE_TOOLTIPS := {
	3: "Filled Triangle Head",
	2: "Line Triangle Head",
	0: "Open V Head (Connected)",
	1: "Open V Head (Detached)"
}
var selection_size_row: HBoxContainer
var selection_size_slider: HSlider
var lbl_selection_size: Label
var selection_top_bar: PanelContainer
var top_size_row: HBoxContainer
var top_size_slider: HSlider
var lbl_top_size: Label
var top_opacity_row: HBoxContainer
var top_opacity_slider: HSlider
var lbl_top_opacity: Label
var _syncing_sel_sliders := false
var selection_add := false              # new selections join the ones before
var _sel_kept: Array = []                    # what was selected when a new loop was begun
var _lent := -1                          # the tool to go back to once the pen lets go of a selection
var _hover_select_cursor: String = ""
var _prox_rotate_press_screen := Vector2.ZERO
var _last_opacity_undo_msec := -10000
var _content_dirty := false
var _suppress_exit_save := false
var _saved_state_sig: Dictionary = {}
var _last_saved_origin := Vector2.ZERO
var _last_saved_zoom := 1.0

# Node references
var viewport: SubViewport
var grid_rect: ColorRect
var _grid_mat: ShaderMaterial
var bg_hl_layer: Node2D
var pdf_layer: Node2D
var _pdf_light_mat: ShaderMaterial
var _pdf_dark_mat: ShaderMaterial
var _dark_adapt_mat: ShaderMaterial
var _dark_img_mat: ShaderMaterial
var _light_img_mat: ShaderMaterial
static var _shared_light_img_shader: Shader
var layer: Node2D
var shown: TextureRect
var _ink_light_mat: ShaderMaterial
var _ink_dark_mat: ShaderMaterial
var _hl_dark_mat: ShaderMaterial
var overlay: Node2D
var toolbar_panel: PanelContainer
var selection_menu: PanelContainer
var touch_context_menu: PanelContainer
var btn_touch_copy: Button
var btn_touch_cut: Button
var btn_touch_delete: Button
var btn_touch_paste: Button
var _touch_menu_world_pos := Vector2.ZERO
var lbl_current_note_title: Label

# Cached render batches & coalesced navigation state
var _batches_dirty := true
var _batches_transforming := false
var _ink_batches: Array = []
var _bg_hl_strokes: Array[Stroke] = []
var _mid_hl_strokes: Array[Stroke] = []
var _top_hl_strokes: Array[Stroke] = []
var _ordered_images: Array[NoteImage] = []
var _hl_color_batches: Dictionary = {}
var _detached_selected_strokes: Dictionary = {}
var _detached_selected_ink: Array[Stroke] = []
var _detached_selected_mid_hl: Array[Stroke] = []
var _stroke_to_chunk: Dictionary = {}
var _dynamic_ink_strokes: Dictionary = {}
var _erase_dynamic_strokes: Dictionary = {}
var _erase_dynamic_ink: Array[Stroke] = []
var _erase_dynamic_mid_hl: Array[Stroke] = []
var _batch_build_count := 0

# ---- Chunk rendering. Strokes are merged into chunk meshes; a chunk that was never
# built is triangulated on worker threads, zoomed-out views use simplified meshes, and
# the geometry of chunks not seen recently is dropped again. Frame cost and memory thus
# follow what is on screen, not how long the note is.
const CHUNK_MAX_VERTS := 10000
const CHUNK_SPLIT_VERTS := 1000      # a chunk may be closed early from here on...
const CHUNK_SPLIT_DIST := 600.0      # ...when the next stroke would stretch it past this
# [use below this zoom (physical px per unit), drop points closer than this (units)]
const LOD_LEVELS := [[1e9, 0.0], [0.5, 1.2], [0.2, 3.0], [0.08, 7.5]]
const COLD_STROKES_SYNC_MAX := 6
var _usec_per_vert := 0.6            # measured triangulation cost on this device
var _chunk_draw_serial := 0
var _chunk_draw_t0 := 0
var _chunk_force_sync := false
var _chunk_want: Array = []          # [[distance, chunk, level], ...] wanted by the last draws
var _chunk_pump_pending := false
var _chunk_jobs: Dictionary = {}     # task id -> job
var _chunk_refresh_mask := 0
var _chunk_refresh_pending := false
var _last_chunk_refresh_msec := 0
var _last_chunk_evict_msec := 0
var _built_verts := 0
var _nav_refresh_pending := false
var _last_nav_msec := -10000
var _last_zoom_msec := -10000
var _last_nav_zoom := 0.0
var _live_resizing := false
var _live_resize_extent := Vector2.ZERO
var _live_resize_anchor_right := false
var _live_resize_start_x := 0.0
var _live_resize_start_origin_x := 0.0
var _resize_debounce_timer: Timer
var _pending_localize_images: Array[NoteImage] = []
var _pending_localize_src_dirs: Dictionary = {}
var _bg_save_tasks: Array[int] = []

# Standalone Notes Manager reference
@export var notes_manager: NotesManager
# Active Canvas State (for multi-note workspaces)
signal canvas_activated
signal history_changed
signal zoom_shown(z: float)
signal off_content_changed(off: bool)
signal items_deleted(count: int)
signal shortcut_help_requested
signal quick_menu_requested(local_pos: Vector2)
signal menu_edit_requested(where: Rect2)
signal gesture_requested(action: String, local_pos: Vector2)
signal finger_dragged(what: String, phase: int, px: float, local_pos: Vector2)
signal tab_step_requested(dir: int)
signal tab_close_requested
signal drag_duplicate_moved_global(src_canvas: InkCanvas, global_pos: Vector2)
signal drag_move_moved_global(src_canvas: InkCanvas, global_pos: Vector2, touch_index: int)
var is_active_canvas: bool = true
#var _pdf_queue: Array[NoteImage] = []
#var _pdf_timer: Timer


static var _shared_grid_shader: Shader = null
static var _shared_pdf_light_shader: Shader = null
static var _shared_pdf_dark_shader: Shader = null
static var _shared_dark_adapt_shader: Shader = null
static var _shared_dark_img_shader: Shader = null
static var _shared_km_shader: Shader = null
static var _shared_km_dark_shader: Shader = null
static var _shared_ink_light_shader: Shader = null
static var _shared_ink_dark_shader: Shader = null
static var _shared_mixbox_lut: Texture2D = null


func _ready() -> void:
	
	_pdf_timer = Timer.new()
	_pdf_timer.one_shot = true
	_pdf_timer.wait_time = 0.12
	_pdf_timer.timeout.connect(_update_pdf_pages)
	add_child(_pdf_timer)

	_hold_shape_timer = Timer.new()
	_hold_shape_timer.one_shot = true
	_hold_shape_timer.wait_time = hold_shape_delay
	_hold_shape_timer.timeout.connect(_on_hold_shape_timeout)
	add_child(_hold_shape_timer)

	_touch_hold_timer = Timer.new()
	_touch_hold_timer.one_shot = true
	_touch_hold_timer.wait_time = touch_hold_menu_delay
	_touch_hold_timer.timeout.connect(_on_touch_hold_timeout)
	add_child(_touch_hold_timer)
	fingers.dragged.connect(func(what: String, phase: int, px: float, at: Vector2): finger_dragged.emit(what, phase, px, at))
	fingers.rested.connect(func(what: String, at: Vector2):
		Motion.buzz(12)
		_stop_pan_inertia(true)
		_run_tap(what, to_view(at))
	)

	_resize_debounce_timer = Timer.new()
	_resize_debounce_timer.one_shot = true
	_resize_debounce_timer.wait_time = 0.06
	_resize_debounce_timer.timeout.connect(_commit_viewport_resize)
	add_child(_resize_debounce_timer)

	_popup_hold_timer = Timer.new()
	_popup_hold_timer.one_shot = true
	_popup_hold_timer.wait_time = 0.45
	_popup_hold_timer.timeout.connect(_on_popup_hold_timeout)
	add_child(_popup_hold_timer)

	_curve_corner_hold_timer = Timer.new()
	_curve_corner_hold_timer.one_shot = true
	_curve_corner_hold_timer.wait_time = 0.42
	_curve_corner_hold_timer.timeout.connect(_on_curve_corner_hold_timeout)
	add_child(_curve_corner_hold_timer)

	clip_contents = true
	
	var is_mobile_os := (OS.get_name() == "iOS" or OS.get_name() == "Android")
	Input.use_accumulated_input = (not raw_stylus_input) if is_mobile_os else true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)

	viewport = SubViewport.new()
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.size_2d_override_stretch = true
	viewport.msaa_2d = Viewport.MSAA_DISABLED
	add_child(viewport)

	if _shared_grid_shader == null:
		_shared_grid_shader = Shader.new()
		_shared_grid_shader.code = """
shader_type canvas_item;

uniform vec4 paper_col = vec4(0.98, 0.97, 0.94, 1.0);
uniform vec4 grid_col = vec4(0.62, 0.62, 0.66, 0.45);
uniform int grid_type_u = 0;
uniform float step_world = 32.0;
uniform float line_scale = 1.0;
uniform vec2 view_origin = vec2(0.0);
uniform float view_zoom = 1.0;
uniform vec2 view_size = vec2(1280.0, 800.0);
""" + Papers.SHADER_ALL + """
void fragment() {
	vec2 wp = UV * view_size / max(0.001, view_zoom) + view_origin;
	COLOR = vec4(mix(paper_col.rgb, grid_col.rgb, grid_col.a * paper_lines(grid_type_u, wp, step_world, view_zoom, line_scale)), 1.0);
}
"""
	_grid_mat = ShaderMaterial.new()
	_grid_mat.shader = _shared_grid_shader

	grid_rect = ColorRect.new()
	grid_rect.color = Color.WHITE
	grid_rect.material = _grid_mat
	grid_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport.add_child(grid_rect)

	const DARK_ADAPT_GLSL := """
vec3 _hsl_to_rgb_c(float h, float d, float l_dark) {
	float c = min(d, 1.0 - abs(2.0 * l_dark - 1.0));
	float hp = mod(h * 6.0, 6.0);
	float x = c * (1.0 - abs(mod(hp, 2.0) - 1.0));
	vec3 rgb1 = vec3(0.0);
	if (hp < 1.0) rgb1 = vec3(c, x, 0.0);
	else if (hp < 2.0) rgb1 = vec3(x, c, 0.0);
	else if (hp < 3.0) rgb1 = vec3(0.0, c, x);
	else if (hp < 4.0) rgb1 = vec3(0.0, x, c);
	else if (hp < 5.0) rgb1 = vec3(x, 0.0, c);
	else rgb1 = vec3(c, 0.0, x);
	return clamp(rgb1 + vec3(l_dark - 0.5 * c), 0.0, 1.0);
}

vec3 _dark_adapt_rgb(vec3 rgb) {
	float cmax = max(rgb.r, max(rgb.g, rgb.b));
	float cmin = min(rgb.r, min(rgb.g, rgb.b));
	float d = cmax - cmin;
	float l = 0.5 * (cmax + cmin);
	float l_inv = 1.0 - l;
	float l_dark = mix(0.095, 0.935, l_inv);
	if (d <= 0.0001) {
		return vec3(l_dark);
	}
	float h = 0.0;
	if (cmax == rgb.r) {
		h = (rgb.g - rgb.b) / d + (rgb.g < rgb.b ? 6.0 : 0.0);
	} else if (cmax == rgb.g) {
		h = (rgb.b - rgb.r) / d + 2.0;
	} else {
		h = (rgb.r - rgb.g) / d + 4.0;
	}
	h /= 6.0;
	float lift = d * smoothstep(0.18, 0.40, d) * smoothstep(0.08, 0.45, l_dark) * (1.0 - smoothstep(0.55, 0.85, l_dark)) * 0.14;
	l_dark = min(0.94, l_dark + lift);
	// Violet and blue look darker than their numbers say. What stands out on white has to stand out here as well.
	const vec3 SEEN = vec3(0.299, 0.587, 0.114);
	l_dark += max(0.0, min(0.5, 0.86 - 0.798 * dot(rgb, SEEN)) - dot(_hsl_to_rgb_c(h, d, l_dark), SEEN));
	return _hsl_to_rgb_c(h, d, min(0.94, l_dark));
}
"""

	if _shared_pdf_light_shader == null:
		_shared_pdf_light_shader = Shader.new()
		_shared_pdf_light_shader.code = PdfLook.light_code()
	_pdf_light_mat = ShaderMaterial.new()
	_pdf_light_mat.shader = _shared_pdf_light_shader
	if _shared_pdf_dark_shader == null:
		_shared_pdf_dark_shader = Shader.new()
		_shared_pdf_dark_shader.code = PdfLook.dark_code()
	_pdf_dark_mat = ShaderMaterial.new()
	_pdf_dark_mat.shader = _shared_pdf_dark_shader
	for mat: ShaderMaterial in [_pdf_light_mat, _pdf_dark_mat]:
		mat.set_shader_parameter("fast_mode", 1.0 if low_end_shaders else 0.0)
	for mat: ShaderMaterial in [_pdf_light_mat, _pdf_dark_mat]:
		mat.set_shader_parameter("fringes", 0.0 if OS.get_name() == "iOS" else 1.0)
	_send_pdf_look()

	if _shared_dark_adapt_shader == null:
		_shared_dark_adapt_shader = Shader.new()
		_shared_dark_adapt_shader.code = "shader_type canvas_item;\n" + Paint.code_head() + DARK_ADAPT_GLSL + "void fragment() {\n" + PaperGrain.CODE_FRAGMENT + Paint.CODE_FRAGMENT + Paint.CODE_OVER + """
	vec4 tex = COLOR;
	COLOR = vec4(_dark_adapt_rgb(tex.rgb), tex.a);
}
"""
	_dark_adapt_mat = ShaderMaterial.new()
	_dark_adapt_mat.shader = _shared_dark_adapt_shader
	Paint.dress(_dark_adapt_mat)
	_dark_adapt_mat.set_shader_parameter("turned", true)
	# Pictures share one layer, but not all of them change with a dark page. The ones that do
	# are drawn with a tint no color can have.
	if _shared_dark_img_shader == null:
		_shared_dark_img_shader = Shader.new()
		_shared_dark_img_shader.code = PictureLook.code(DARK_ADAPT_GLSL)
	_dark_img_mat = ShaderMaterial.new()
	_dark_img_mat.shader = _shared_dark_img_shader
	_dark_img_mat.set_shader_parameter("fast_mode", 1.0 if low_end_shaders else 0.0)
	if _shared_light_img_shader == null:
		_shared_light_img_shader = Shader.new()
		_shared_light_img_shader.code = PdfLook.picture_code()
	_light_img_mat = ShaderMaterial.new()
	_light_img_mat.shader = _shared_light_img_shader
	_light_img_mat.set_shader_parameter("fast_mode", 1.0 if low_end_shaders else 0.0)
	_send_pdf_look()

	bg_hl_layer = Node2D.new()
	bg_hl_layer.draw.connect(_draw_bg_highlights)
	viewport.add_child(bg_hl_layer)

	_light_timer = Timer.new()
	_light_timer.one_shot = true
	_light_timer.wait_time = 1.2
	_light_timer.timeout.connect(_want_light)
	add_child(_light_timer)

	margins.setup(self)
	text_pick.setup(self)
	snapper.setup(self)
	text_pick.changed.connect(func(): tool_changed.emit())
	viewport.add_child(margins)

	pdf_layer = Node2D.new()
	pdf_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pdf_layer.draw.connect(_draw_pdf_pages)
	viewport.add_child(pdf_layer)

	layer = Node2D.new()
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	layer.draw.connect(_draw_strokes)
	viewport.add_child(layer)
	
	# Dedicated CanvasGroup with Multiply blend mode so highlighters have
	# zero overlap dots at joins and keep black ink/PDF text razor-sharp

	_turner = Control.new()
	_turner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_turner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_turner)
	_turner.item_rect_changed.connect(func(): _align_to_pixels.call_deferred())
	set_notify_transform(true)

	shown = TextureRect.new()
	shown.texture = viewport.get_texture()
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown.stretch_mode = TextureRect.STRETCH_SCALE
	shown.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_turner.add_child(shown)

	_sel_live_base_node = Node2D.new()
	_sel_live_base_node.visible = false
	_turner.add_child(_sel_live_base_node)

	_sel_live_bg_node = Node2D.new()
	_sel_live_base_node.add_child(_sel_live_bg_node)

	_sel_live_pdf_node = Node2D.new()
	_sel_live_pdf_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sel_live_pdf_node.draw.connect(_draw_sel_live_pdf)
	_sel_live_base_node.add_child(_sel_live_pdf_node)

	_sel_live_img_node = Node2D.new()
	_sel_live_img_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sel_live_img_node.draw.connect(_draw_sel_live_img)
	_sel_live_base_node.add_child(_sel_live_img_node)

	# --- Highlighter SubViewport (transparent background, full-opacity strokes) ---
	# --- Kubelka-Munk Spectral Pigment Mixing Highlighter Composite ---
	const KM_CODE := """
shader_type canvas_item;
render_mode blend_mul;

uniform sampler2D mixbox_lut : filter_linear, repeat_disable;
uniform int active_count = 0;
uniform float fast_blend = 0.0;

uniform sampler2D mask_0 : filter_linear, repeat_disable; uniform vec3 col_0;
uniform sampler2D mask_1 : filter_linear, repeat_disable; uniform vec3 col_1;
uniform sampler2D mask_2 : filter_linear, repeat_disable; uniform vec3 col_2;
uniform sampler2D mask_3 : filter_linear, repeat_disable; uniform vec3 col_3;
uniform sampler2D mask_4 : filter_linear, repeat_disable; uniform vec3 col_4;
uniform sampler2D mask_5 : filter_linear, repeat_disable; uniform vec3 col_5;
uniform sampler2D mask_6 : filter_linear, repeat_disable; uniform vec3 col_6;
uniform sampler2D mask_7 : filter_linear, repeat_disable; uniform vec3 col_7;

vec3 _mixbox_eval_polynomial(vec3 c) {
	float c0 = c[0];
	float c1 = c[1];
	float c2 = c[2];
	float c3 = 1.0 - (c0 + c1 + c2);

	float c00 = c0 * c0;
	float c11 = c1 * c1;
	float c22 = c2 * c2;
	float c01 = c0 * c1;
	float c02 = c0 * c2;
	float c12 = c1 * c2;
	float c33 = c3 * c3;

	return (
		(c0 * c00) * vec3(+0.07717053, +0.02826978, +0.24832992) +
		(c1 * c11) * vec3(+0.95912302, +0.80256528, +0.03561839) +
		(c2 * c22) * vec3(+0.74683774, +0.04868586, +0.00000000) +
		(c3 * c33) * vec3(+0.99518138, +0.99978149, +0.99704802) +
		(c00 * c1) * vec3(+0.04819146, +0.83363781, +0.32515377) +
		(c01 * c1) * vec3(-0.68146950, +1.46107803, +1.06980936) +
		(c00 * c2) * vec3(+0.27058419, -0.15324870, +1.98735057) +
		(c02 * c2) * vec3(+0.80478189, +0.67093710, +0.18424500) +
		(c00 * c3) * vec3(-0.35031003, +1.37855826, +3.68865000) +
		(c0 * c33) * vec3(+1.05128046, +1.97815239, +2.82989073) +
		(c11 * c2) * vec3(+3.21607125, +0.81270228, +1.03384539) +
		(c1 * c22) * vec3(+2.78893374, +0.41565549, -0.04487295) +
		(c11 * c3) * vec3(+3.02162577, +2.55374103, +0.32766114) +
		(c1 * c33) * vec3(+2.95124691, +2.81201112, +1.17578442) +
		(c22 * c3) * vec3(+2.82677043, +0.79933038, +1.81715262) +
		(c2 * c33) * vec3(+2.99691099, +1.22593053, +1.80653661) +
		(c01 * c2) * vec3(+1.87394106, +2.05027182, -0.29835996) +
		(c01 * c3) * vec3(+2.56609566, +7.03428198, +0.62575374) +
		(c02 * c3) * vec3(+4.08329484, -1.40408358, +2.14995522) +
		(c12 * c3) * vec3(+6.00078678, +2.55552042, +1.90739502));
}

mat3 _mixbox_rgb_to_latent(vec3 rgb) {
	rgb = clamp(rgb, 0.0, 1.0);
	float x = rgb.r * 63.0;
	float y = rgb.g * 63.0;
	float z = rgb.b * 63.0;
	float iz = floor(z);
	float iz1 = min(iz + 1.0, 63.0);

	vec2 uv0 = vec2(mod(iz, 8.0) * 64.0 + x + 0.5, floor(iz / 8.0) * 64.0 + y + 0.5) / 512.0;
	vec2 uv1 = vec2(mod(iz1, 8.0) * 64.0 + x + 0.5, floor(iz1 / 8.0) * 64.0 + y + 0.5) / 512.0;

	vec3 c = mix(textureLod(mixbox_lut, uv0, 0.0).rgb, textureLod(mixbox_lut, uv1, 0.0).rgb, z - iz);
	return mat3(c, rgb - _mixbox_eval_polynomial(c), vec3(0.0));
}

vec3 _mixbox_latent_to_rgb(mat3 latent) {
	return clamp(_mixbox_eval_polynomial(latent[0]) + latent[1], 0.0, 1.0);
}
void add_mixbox(float w, vec3 col, inout int hits, inout vec3 first_col, inout float first_w, inout vec3 rgb_sum, inout mat3 latent_sum, inout float total_w, inout float max_op) {
	if (w <= 0.001) return;
	max_op = max(max_op, w);
	total_w += w;
	if (hits == 0) {
		first_col = col;
		first_w = w;
		hits = 1;
		return;
	}
	if (fast_blend > 0.5) {
		if (hits == 1) {
			rgb_sum = first_col * first_w;
		}
		rgb_sum += col * w;
	} else {
		if (hits == 1) {
			latent_sum = first_w * _mixbox_rgb_to_latent(first_col);
		}
		latent_sum += w * _mixbox_rgb_to_latent(col);
	}
	hits += 1;
}

void fragment() {
	mat3 latent_sum = mat3(vec3(0.0), vec3(0.0), vec3(0.0));
	vec3 first_col = vec3(0.0);
	vec3 rgb_sum = vec3(0.0);
	float first_w = 0.0;
	float total_w = 0.0;
	float max_op = 0.0;
	int hits = 0;

	if (active_count > 0) add_mixbox(texture(mask_0, UV).r, col_0, hits, first_col, first_w, rgb_sum, latent_sum, total_w, max_op);
	if (active_count > 1) add_mixbox(texture(mask_1, UV).r, col_1, hits, first_col, first_w, rgb_sum, latent_sum, total_w, max_op);
	if (active_count > 2) add_mixbox(texture(mask_2, UV).r, col_2, hits, first_col, first_w, rgb_sum, latent_sum, total_w, max_op);
	if (active_count > 3) add_mixbox(texture(mask_3, UV).r, col_3, hits, first_col, first_w, rgb_sum, latent_sum, total_w, max_op);
	if (active_count > 4) add_mixbox(texture(mask_4, UV).r, col_4, hits, first_col, first_w, rgb_sum, latent_sum, total_w, max_op);
	if (active_count > 5) add_mixbox(texture(mask_5, UV).r, col_5, hits, first_col, first_w, rgb_sum, latent_sum, total_w, max_op);
	if (active_count > 6) add_mixbox(texture(mask_6, UV).r, col_6, hits, first_col, first_w, rgb_sum, latent_sum, total_w, max_op);
	if (active_count > 7) add_mixbox(texture(mask_7, UV).r, col_7, hits, first_col, first_w, rgb_sum, latent_sum, total_w, max_op);

	if (hits == 0) {
		COLOR = vec4(1.0);
	} else {
		vec3 mixed = (hits == 1) ? first_col : ((fast_blend > 0.5) ? (rgb_sum / total_w) : _mixbox_latent_to_rgb(latent_sum / total_w));
		COLOR = vec4(mix(vec3(1.0), mixed, max_op), 1.0);
	}
}
"""
	if _shared_mixbox_lut == null:
		_shared_mixbox_lut = load("res://addons/mixbox/mixbox_lut.png")
	if _shared_km_shader == null:
		_shared_km_shader = Shader.new()
		_shared_km_shader.code = KM_CODE
	if _shared_km_dark_shader == null:
		_shared_km_dark_shader = Shader.new()
		_shared_km_dark_shader.code = KM_CODE.replace(
			"render_mode blend_mul;",
			"render_mode blend_mix;"
		).replace(
"""	if (hits == 0) {
		COLOR = vec4(1.0);
	} else {
		vec3 mixed = (hits == 1) ? first_col : ((fast_blend > 0.5) ? (rgb_sum / total_w) : _mixbox_latent_to_rgb(latent_sum / total_w));
		COLOR = vec4(mix(vec3(1.0), mixed, max_op), 1.0);
	}""",
"""	if (hits == 0) {
		COLOR = vec4(0.0);
	} else {
		vec3 mixed = (hits == 1) ? first_col : ((fast_blend > 0.5) ? (rgb_sum / total_w) : _mixbox_latent_to_rgb(latent_sum / total_w));
		float lum = dot(mixed, vec3(0.299, 0.587, 0.114));
		vec3 hl_rgb = mix(mixed, vec3(1.0), clamp((0.35 - lum) * 0.65, 0.0, 0.35));
		COLOR = vec4(hl_rgb, clamp(max_op * 0.58, 0.0, 0.62));
		float kept = kept_on > 0.5 ? smoothstep(0.35, 0.65, texture(kept_mask, UV).r) : 0.0;
		if (kept > 0.0) {
			// On a photo it lies like a real marker, so it needs what is below.
			vec3 page = texture(page_below, UV).rgb;
			COLOR = vec4(mix(mix(page, COLOR.rgb, COLOR.a), page * mix(vec3(1.0), mixed, max_op), kept), 1.0);
		}
	}"""
		).replace("void fragment() {", "uniform float kept_on = 0.0;\nuniform sampler2D kept_mask : filter_linear, repeat_disable;\nuniform sampler2D page_below : filter_linear, repeat_disable;\nvoid fragment() {")
	_hl_dark_mat = ShaderMaterial.new()
	_hl_dark_mat.shader = _shared_km_dark_shader
	_hl_dark_mat.set_shader_parameter("mixbox_lut", _shared_mixbox_lut)
	_hl_dark_mat.set_shader_parameter("page_below", viewport.get_texture())
	_hl_dark_mat.set_shader_parameter("fast_blend", 1.0 if low_end_shaders else 0.0)

	_hl_mat = ShaderMaterial.new()
	_hl_mat.shader = _shared_km_shader
	_hl_mat.set_shader_parameter("mixbox_lut", _shared_mixbox_lut)
	_hl_mat.set_shader_parameter("fast_blend", 1.0 if low_end_shaders else 0.0)

	hl_composite = ColorRect.new()
	hl_composite.color = Color.WHITE
	hl_composite.material = _hl_mat
	hl_composite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hl_composite.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hl_composite.visible = false
	_turner.add_child(hl_composite)
	
	ink_viewport = SubViewport.new()
	ink_viewport.transparent_bg = true
	ink_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	ink_viewport.size_2d_override_stretch = true
	ink_viewport.msaa_2d = msaa_level as Viewport.MSAA
	add_child(ink_viewport)

	# Glazes are multiplied with the ink below them. On bare paper there is no ink, so a second
	# picture collects how much light they let through there.
	_glaze_viewport = SubViewport.new()
	_glaze_viewport.disable_3d = true
	_glaze_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_glaze_viewport.size_2d_override_stretch = true
	_glaze_viewport.size = Vector2i(2, 2)
	add_child(_glaze_viewport)
	_glaze_viewport.transparent_bg = true
	# Pale layers are tiny amounts, and hundreds of them have to add up right.
	_glaze_viewport.use_hdr_2d = true
	ink_layer = Node2D.new()
	ink_layer.draw.connect(_draw_ink)
	ink_layer.material = Paint.stored_material()
	ink_viewport.add_child(ink_layer)

	ink_shown = TextureRect.new()
	ink_shown.texture = ink_viewport.get_texture()
	ink_shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ink_shown.stretch_mode = TextureRect.STRETCH_SCALE
	ink_shown.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ink_shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ink_shown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	const SS_RESOLVE_BODY_GLSL := """
	vec4 _ss_sample;
	// While the page moves, the last picture may simply move along, see _carry_ink().
	vec2 _at = UV * moved.xy + moved.zw;
	bool _off = _at.x < 0.0 || _at.y < 0.0 || _at.x > 1.0 || _at.y > 1.0;
	if (ss_factor <= 2.05) {
		_ss_sample = texture(TEXTURE, _at);
	} else {
		float _ss_off = (ss_factor >= 3.5) ? 1.0 : ((ss_factor - 1.0) * 0.333333);
		vec2 _ss_o = TEXTURE_PIXEL_SIZE * _ss_off;
		_ss_sample = 0.25 * (
			texture(TEXTURE, _at + vec2(-_ss_o.x, -_ss_o.y)) +
			texture(TEXTURE, _at + vec2( _ss_o.x, -_ss_o.y)) +
			texture(TEXTURE, _at + vec2(-_ss_o.x,  _ss_o.y)) +
			texture(TEXTURE, _at + vec2( _ss_o.x,  _ss_o.y))
		);
	}
	// The picture holds pigment, see pigment.gd. The stroke being drawn joins it here, so it mixes
	// from the first moment on.
	vec4 _clear = vec4(0.0);
	if (glazed > 0.5) _clear = texture(glazes, _at);
	if (_off) {
		// Beyond its edge there is a coarse picture of what is around, see ink_steps.gd.
		vec2 _far = UV * far_at.xy + far_at.zw;
		bool _none = far_on < 0.5 || _far.x < 0.0 || _far.y < 0.0 || _far.x > 1.0 || _far.y > 1.0;
		_ss_sample = _none ? vec4(0.0) : texture(far_ink, _far);
		_clear = _none || far_on < 1.5 ? vec4(0.0) : texture(far_clear, _far);
	}
	if (live_mode > 0.5) {
		vec4 _live = texture(live_ink, UV);
		if (live_mode > 1.5) {
			_clear = _live + _clear * (1.0 - _live.a);
		} else {
			_ss_sample = _live + _ss_sample * (1.0 - _live.a);
			_clear *= 1.0 - _live.a;
		}
	}
	if (_clear.a > 0.002) {
		vec3 _seen = clear_seen(_clear);
		_ss_sample.rgb *= pigment_clear(_seen);
		// Where nothing else is: as much color on as little paper as gives this light.
		float _least = min(_seen.r, min(_seen.g, _seen.b));
		float _part = (1.0 - _least) * (1.0 - _ss_sample.a);
		if (_least < 0.999) _ss_sample += vec4(pigment((_seen - _least) / (1.0 - _least)) * _part, _part);
	}
	if (_ss_sample.a > 0.0005) _ss_sample.rgb = pigment_color(_ss_sample.rgb / _ss_sample.a) * _ss_sample.a;
"""
	const INK_UNIFORMS := "uniform float ss_factor = 1.0;\nuniform float glazed = 0.0;\nuniform float live_mode = 0.0;\nuniform vec4 moved = vec4(1.0, 1.0, 0.0, 0.0);\nuniform float far_on = 0.0;\nuniform vec4 far_at = vec4(1.0, 1.0, 0.0, 0.0);\nuniform sampler2D far_ink : filter_linear, repeat_disable;\nuniform sampler2D far_clear : filter_linear, repeat_disable;\nuniform sampler2D glazes : filter_linear, repeat_disable;\nuniform sampler2D live_ink : filter_linear, repeat_disable;\nuniform float kept_on = 0.0;\nuniform sampler2D kept_mask : filter_linear, repeat_disable;\n" + Paint.Pigment.CODE
	var ss_body := SS_RESOLVE_BODY_GLSL
	if _shared_ink_light_shader == null:
		_shared_ink_light_shader = Shader.new()
		_shared_ink_light_shader.code = "shader_type canvas_item;\nrender_mode blend_premul_alpha;\n" + INK_UNIFORMS + "void fragment() {\n" + ss_body + "\tCOLOR = _ss_sample;\n}\n"
	_ink_light_mat = ShaderMaterial.new()
	_ink_light_mat.shader = _shared_ink_light_shader
	if _shared_ink_dark_shader == null:
		_shared_ink_dark_shader = Shader.new()
		_shared_ink_dark_shader.code = "shader_type canvas_item;\nrender_mode blend_premul_alpha;\n" + INK_UNIFORMS + DARK_ADAPT_GLSL + "\nvoid fragment() {\n" + ss_body + """	vec4 tex = _ss_sample;
	if (tex.a <= 0.0005) {
		COLOR = vec4(0.0);
	} else {
		vec3 straight = clamp(tex.rgb / tex.a, 0.0, 1.0);
		vec3 adapted = _dark_adapt_rgb(straight);
		// On a photo ink keeps its color, see kept_mask.gd.
		if (kept_on > 0.5) adapted = mix(adapted, straight, smoothstep(0.35, 0.65, texture(kept_mask, UV).r));
		COLOR = vec4(adapted * tex.a, tex.a);
	}
}
"""
	_ink_dark_mat = ShaderMaterial.new()
	_ink_dark_mat.shader = _shared_ink_dark_shader
	ink_shown.material = _ink_light_mat
	_turner.add_child(ink_shown)
	_stack = LayerStack.new(self)
	_stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_turner.add_child(_stack)
	_ensure_layers_valid()
	_steps = InkSteps.new(self)
	RenderingServer.frame_post_draw.connect(_on_frame_shown)
	add_child(_steps)
	_setup_flat_layer()

	live_ink_viewport = SubViewport.new()
	live_ink_viewport.transparent_bg = true
	live_ink_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	live_ink_viewport.size_2d_override_stretch = true
	live_ink_viewport.size = Vector2i(2, 2)
	live_ink_viewport.msaa_2d = _get_live_aa_msaa_enum()
	add_child(live_ink_viewport)

	live_ink_layer = Node2D.new()
	live_ink_layer.draw.connect(_draw_live_ink)
	live_ink_layer.material = Paint.material()
	_held_layer = Node2D.new()
	_held_layer.draw.connect(func() -> void:
		if _live_mode == 2:
			_held_layer.draw_set_transform(-_render_origin() * zoom, 0.0, Vector2(zoom, zoom))
			_draw_held(_held_layer, true)
	)
	live_ink_viewport.add_child(_held_layer)
	live_ink_viewport.add_child(live_ink_layer)

	_sel_live_aa_ink_node = Node2D.new()
	_sel_live_aa_ink_node.visible = false
	_sel_live_aa_ink_node.draw.connect(_draw_sel_live_aa_ink)
	_sel_live_aa_ink_node.material = Paint.material()
	live_ink_viewport.add_child(_sel_live_aa_ink_node)

	live_ink_shown = TextureRect.new()
	live_ink_shown.texture = live_ink_viewport.get_texture()
	live_ink_shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	live_ink_shown.stretch_mode = TextureRect.STRETCH_SCALE
	live_ink_shown.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	live_ink_shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	live_ink_shown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	live_ink_shown.visible = false
	_live_ink_mat = ShaderMaterial.new()
	_live_ink_mat.shader = Shader.new()
	_live_ink_mat.shader.code = "shader_type canvas_item;\nrender_mode blend_premul_alpha;\nvoid fragment() {\n\tCOLOR = texture(TEXTURE, UV);\n}\n"
	live_ink_shown.material = _live_ink_mat
	for m: ShaderMaterial in [_ink_light_mat, _ink_dark_mat]:
		m.set_shader_parameter("live_ink", live_ink_viewport.get_texture())
		m.set_shader_parameter("glazes", _glaze_viewport.get_texture())
	_sel_light_mat = ShaderMaterial.new()
	_sel_light_mat.shader = _shared_ink_light_shader
	_sel_dark_mat = ShaderMaterial.new()
	_sel_dark_mat.shader = _shared_ink_dark_shader
	_turner.add_child(live_ink_shown)

	_sel_live_node = Node2D.new()
	_sel_live_node.visible = false
	_turner.add_child(_sel_live_node)

	_sel_live_ink_node = Node2D.new()
	_sel_live_ink_node.draw.connect(_draw_sel_live_ink)
	_sel_live_node.add_child(_sel_live_ink_node)

	_sel_live_top_hl_node = Node2D.new()
	_sel_live_node.add_child(_sel_live_top_hl_node)

	_apply_dark_mode_materials()
	
	overlay = Node2D.new()
	overlay.draw.connect(_draw_overlay)
	_turner.add_child(overlay)

	# Setup NotesManager if not set in editor
	if notes_manager == null:
		notes_manager = NotesManager.new()
		add_child(notes_manager)

		notes_manager.note_opened.connect(_on_note_opened)
		notes_manager.new_note_created.connect(_on_new_note_created)

	if show_internal_toolbar:
		_ensure_gui_built()
		get_tree().root.files_dropped.connect(_on_files_dropped)
	resized.connect(_on_canvas_resized)
	if visible:
		_commit_viewport_resize()
	else:
		viewport.size = Vector2i(2, 2)
		ink_viewport.size = Vector2i(2, 2)
	if get_viewport() != null:
		get_viewport().msaa_2d = Viewport.MSAA_DISABLED
	if not _skip_ready_load:
		load_notes()
	

func _insert_highlight_in_draw_order(s: Stroke) -> void:
	for i in range(draw_order.size()):
		var item = draw_order[i]
		if (item is Stroke and not item.is_highlighter) or item is NoteText:
			draw_order.insert(i, s)
			return
	draw_order.append(s)


func _get_layer_boundaries() -> Vector2i:
	# x = index of first NoteImage (-1 if none)
	# y = index of last regular (non-highlighter) Stroke or NoteText (-1 if none)
	var first_img := -1
	var last_ink := -1
	for i in range(draw_order.size()):
		var item = draw_order[i]
		if item is NoteImage and first_img == -1:
			first_img = i
		elif (item is Stroke and not item.is_highlighter) or item is NoteText:
			last_ink = i
	return Vector2i(first_img, last_ink)


func _has_selection() -> bool:
	return not (selected_strokes.is_empty() and selected_images.is_empty() and selected_texts.is_empty())


func _is_editing_text() -> bool:
	return editing_text != null and text_editor != null and text_editor.visible


func _is_only_texts_selected() -> bool:
	return selected_strokes.is_empty() and selected_images.is_empty() and not selected_texts.is_empty()


func _find_text_at(wp: Vector2) -> NoteText:
	var pad := 4.0 / zoom
	for i in range(texts.size() - 1, -1, -1):
		if texts[i].has_point(wp, pad) and is_item_editable(texts[i]):
			return texts[i]
	return null


# Everything whose bounds are near wp, in draw_order.
func _items_near(wp: Vector2, r: float) -> Array:
	var area := Rect2(wp, Vector2.ZERO).grow(r)
	var found: Array = []
	for s in _collect_candidate_strokes_in_rect(area, true, true):
		found.append([_find_in_order(s), s])
	for txt in texts:
		if txt.get_bounds().grow(r).has_point(wp):
			found.append([_find_in_order(txt), txt])
	for img in images:
		if img.get_bounds().grow(r).has_point(wp):
			found.append([_find_in_order(img), img])
	if layers.size() > 1:
		for e: Array in found:
			e[0] += get_layer_index(item_layer_id(e[1])) * (draw_order.size() + 1)
	found.sort_custom(func(a, b): return a[0] < b[0])
	var out: Array = []
	for e in found:
		if out.is_empty() or out[-1] != e[1]:
			out.append(e[1])
	return out


func _select_at_click(wp: Vector2) -> void:
	var re_mask := _reattach_detached_selected_strokes()
	if re_mask != 0:
		_refresh_erase_mask(re_mask)
	if not adds_to_selection() and not _cached_pdf_pages.is_empty() and text_pick._taps < 2 and Time.get_ticks_msec() - text_pick._tap_msec > 450 and PdfLinks.tap(self, to_screen(wp)):
		return
	if text_pick.tap(wp):
		return
	var hit_r := 6.0 / zoom
	var txt_pad := 4.0 / zoom
	var near := _items_near(wp, 24.0 / zoom)

	# 1. Highlights explicitly brought to Top (in front of ink)
	if select_highlights:
		for i in range(near.size() - 1, -1, -1):
			var item = near[i]
			if item is Stroke and item.is_highlighter and item.hl_layer > 0 and is_item_editable(item):
				if item.hit_select_click(wp, hit_r):
					_last_select_text_tap_item = null
					selected_strokes = [item]
					selected_images.clear()
					selected_texts.clear()
					_recalculate_selection_bounds()
					return

	# 2. Regular ink strokes & text items (in reverse draw_order)
	for i in range(near.size() - 1, -1, -1):
		var item = near[i]
		if item is Stroke and not item.is_highlighter:
			if select_strokes and is_item_editable(item) and item.hit_select_click(wp, hit_r):
				_last_select_text_tap_item = null
				selected_strokes = [item]
				selected_images.clear()
				selected_texts.clear()
				_recalculate_selection_bounds()
				return
		elif item is NoteText:
			if is_item_editable(item) and item.has_point(wp, txt_pad):
				selected_strokes.clear()
				selected_images.clear()
				selected_texts = [item]
				_recalculate_selection_bounds()
				_register_or_trigger_text_double_tap(item, to_screen(wp))
				return

	# 3. Middle highlights (Mixbox composite layer, above images)
	if select_highlights:
		for i in range(near.size() - 1, -1, -1):
			var item = near[i]
			if item is Stroke and item.is_highlighter and item.hl_layer == 0 and is_item_editable(item):
				if item.hit_select_click(wp, hit_r):
					_last_select_text_tap_item = null
					selected_strokes = [item]
					selected_images.clear()
					selected_texts.clear()
					_recalculate_selection_bounds()
					return

	# 4. Images / PDFs (PDF pages are only selected by lassoing their border, not clicking inside)
	for i in range(near.size() - 1, -1, -1):
		var item = near[i]
		if item is NoteImage and item.has_point(wp):
			if item.is_pdf_document_page():
				continue
			if not select_images or not is_item_editable(item):
				continue
			_last_select_text_tap_item = null
			selected_strokes.clear()
			selected_images = [item]
			selected_texts.clear()
			_recalculate_selection_bounds()
			return

	# 5. Highlights explicitly sent to Bottom (behind images/PDFs)
	if select_highlights:
		for i in range(near.size() - 1, -1, -1):
			var item = near[i]
			if item is Stroke and item.is_highlighter and item.hl_layer < 0 and is_item_editable(item):
				if item.hit_select_click(wp, hit_r):
					_last_select_text_tap_item = null
					selected_strokes = [item]
					selected_images.clear()
					selected_texts.clear()
					_recalculate_selection_bounds()
					return

	_last_select_text_tap_item = null
	_clear_selection()


func _select_shape_or_image_at_tap(wp: Vector2) -> bool:
	_keep_selected()
	var got := _tap_select(wp)
	if not _sel_kept.is_empty():
		_join_kept(true)
	return got


# What a finger may pick up while another tool is in use is set under Touch.
func _tap_select(wp: Vector2) -> bool:
	var re_mask := _reattach_detached_selected_strokes()
	if re_mask != 0:
		_refresh_erase_mask(re_mask)
	var touch_hit_r := 12.0 / zoom
	var near := _items_near(wp, 48.0 / zoom)

	# 1. Shape border or filled/hull shape interior (topmost first)
	for i in range(near.size() - 1, -1, -1):
		var item = near[i]
		if Tuning.tap_shapes > 0.5 and item is Stroke and item.shape_type != "" and is_item_editable(item):
			var hit_border: bool = item.hit_select_click(wp, touch_hit_r)
			var hit_filled: bool = item.shape_type != "coords" and (item.fill_alpha > 0.001 or item.is_hull) and _is_point_on_editable_shape(item, wp)
			if hit_border or hit_filled:
				_last_select_text_tap_item = null
				selected_strokes = [item]
				selected_images.clear()
				selected_texts.clear()
				_recalculate_selection_bounds()
				return true

	# 2. Unlocked non-PDF images (topmost first)
	if not images_locked and Tuning.tap_images > 0.5:
		for i in range(near.size() - 1, -1, -1):
			var item = near[i]
			if item is NoteImage and not item.is_pdf_document_page() and is_item_editable(item) and item.has_point(wp):
				_last_select_text_tap_item = null
				selected_strokes.clear()
				selected_images = [item]
				selected_texts.clear()
				_recalculate_selection_bounds()
				return true

	# Marked text in a PDF: to give it another color or take it away
	if Tuning.tap_marks > 0.5 and not _cached_pdf_pages.is_empty() and text_pick.pick_mark_at(wp):
		selected_strokes.clear()
		selected_images.clear()
		selected_texts.clear()
		_recalculate_selection_bounds()
		return true

	for i in range(near.size() - 1, -1, -1):
		var item = near[i]
		var hit := false
		if Tuning.tap_texts > 0.5 and item is NoteText:
			hit = is_item_editable(item) and item.has_point(wp, 4.0 / zoom)
		elif Tuning.tap_strokes > 0.5 and item is Stroke and item.shape_type == "":
			hit = is_item_editable(item) and item.hit_select_click(wp, touch_hit_r)
		if hit:
			_last_select_text_tap_item = null
			selected_strokes.clear()
			selected_images.clear()
			selected_texts.clear()
			if item is NoteText:
				selected_texts.append(item)
			else:
				selected_strokes.append(item)
			_recalculate_selection_bounds()
			return true

	# 3. Hollow shape interior (topmost first)
	for i in range(near.size() - 1, -1, -1):
		var item = near[i]
		if Tuning.tap_shapes > 0.5 and item is Stroke and item.shape_type != "" and is_item_editable(item) and _is_point_on_editable_shape(item, wp):
			_last_select_text_tap_item = null
			selected_strokes = [item]
			selected_images.clear()
			selected_texts.clear()
			_recalculate_selection_bounds()
			return true

	_last_select_text_tap_item = null
	_clear_selection()
	return false

static func _dispose_ref_arrays_async(old_strokes: Array[Stroke], old_order: Array, old_undo: Array, old_redo: Array, extra_refs: Array = []) -> void:
	if old_strokes.size() >= 1024:
		var tid := WorkerThreadPool.add_task(func():
			old_strokes.clear()
			old_order.clear()
			old_undo.clear()
			old_redo.clear()
			for ex in extra_refs:
				ex.clear()
		)
		_detached_tids_mutex.lock()
		_detached_asset_tids.append(tid)
		_detached_tids_mutex.unlock()
	else:
		old_strokes.clear()
		old_order.clear()
		old_undo.clear()
		old_redo.clear()
		for ex in extra_refs:
			ex.clear()


static func wait_all_detached_tasks() -> void:
	while true:
		_detached_tids_mutex.lock()
		if _detached_asset_tids.is_empty():
			_detached_tids_mutex.unlock()
			return
		var tids := _detached_asset_tids.duplicate()
		_detached_asset_tids.clear()
		_detached_tids_mutex.unlock()
		for tid in tids:
			WorkerThreadPool.wait_for_task_completion(tid)


static func clear_static_caches() -> void:
	_shared_grid_shader = null
	PageMargins.forget()
	_shared_pdf_light_shader = null
	_shared_pdf_dark_shader = null
	_shared_dark_adapt_shader = null
	_shared_dark_img_shader = null
	_shared_light_img_shader = null
	_shared_km_shader = null
	_shared_km_dark_shader = null
	_shared_ink_light_shader = null
	_shared_ink_dark_shader = null
	_shared_mixbox_lut = null
	selection_clipboard.clear()


func _detach_and_dispose_heavy_arrays() -> void:
	_wait_chunk_jobs()
	_end_selection_live_proxy()
	selected_strokes.clear()
	selected_images.clear()
	selected_texts.clear()
	for list: Array in _stack.lists(): for b: Dictionary in list:
		if b.has("mesh"):
			b["mesh"] = null
			b["lods"] = {}
	var old_st := strokes
	var old_do := draw_order
	var old_u := undo_stack
	var old_r := redo_stack
	var extras: Array = [
		_ink_batches, _bg_hl_strokes, _mid_hl_strokes, _top_hl_strokes,
		_ordered_images, _hl_color_batches, _detached_selected_strokes,
		_detached_selected_ink, _detached_selected_mid_hl, _stroke_to_chunk,
		_dynamic_ink_strokes,
		_erase_dynamic_strokes, _erase_dynamic_ink, _erase_dynamic_mid_hl,
	]
	strokes = []
	draw_order = []
	undo_stack = []
	redo_stack = []
	_ink_batches = []
	_ink_blocks_gen = -1
	_bg_hl_strokes = []
	_mid_hl_strokes = []
	_top_hl_strokes = []
	_ordered_images = []
	_hl_color_batches = {}
	_detached_selected_strokes = {}
	_detached_selected_ink = []
	_detached_selected_mid_hl = []
	_stroke_to_chunk = {}
	_dynamic_ink_strokes = {}
	_erase_dynamic_strokes = {}
	_erase_dynamic_ink = []
	_erase_dynamic_mid_hl = []
	_batches_dirty = true
	_stack.reset()
	_dispose_ref_arrays_async(old_st, old_do, old_u, old_r, extras)


func _exit_tree() -> void:
	if not _suppress_exit_save and not _is_disposed:
		save_notes()
	_suppress_exit_save = true
	_is_disposed = true
	_cancel_async_asset_tasks(false)
	if not _pdf_task_ids.is_empty() or not _img_task_ids.is_empty():
		_detached_tids_mutex.lock()
		_detached_asset_tids.append_array(_pdf_task_ids)
		_detached_asset_tids.append_array(_img_task_ids)
		_detached_tids_mutex.unlock()
		_pdf_task_ids.clear()
		_img_task_ids.clear()
	_detach_and_dispose_heavy_arrays()
	for d_map in [_sel_btn_map, _tf_btn_map, _tm_btn_map]:
		for bk in d_map.keys():
			var b: Variant = d_map[bk]
			if b is Node and is_instance_valid(b) and (b as Node).get_parent() == null:
				(b as Node).queue_free()
	if notes_manager == null or not notes_manager.is_inside_tree():
		wait_all_detached_tasks()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_raw_input_active(false)


func _set_raw_input_active(active: bool) -> void:
	var is_mobile_os := (OS.get_name() == "iOS" or OS.get_name() == "Android")
	var want_raw := raw_stylus_input if is_mobile_os else (active and raw_stylus_input)
	if _raw_input_active == want_raw:
		return
	_raw_input_active = want_raw
	Input.use_accumulated_input = not want_raw

func _get_physical_canvas_size(logical_s: Vector2) -> Vector2i:
	var win := get_window()
	var win_scale := win.content_scale_factor if win != null else 1.0
	var eff_scale := win_scale * clampf(canvas_render_scale, 0.5, 1.0)
	return Vector2i(
		maxi(1, roundi(logical_s.x * eff_scale)),
		maxi(1, roundi(logical_s.y * eff_scale))
	)


func _on_canvas_resized() -> void:
	if _turned != 0.0:
		_set_view_turn(_turned, false)
		_refresh()
		return
	if _live_resizing:
		_sync_live_resize_offset()
		return
	if viewport != null and viewport.size.x <= 2:
		_commit_viewport_resize()
		return
	if _resize_debounce_timer != null:
		_resize_debounce_timer.start()


func _sync_live_resize_offset() -> void:
	if not _live_resizing or not _live_resize_anchor_right:
		return
	var off_x := -position.x
	if shown != null:
		shown.position.x = off_x
	if hl_composite != null:
		hl_composite.position.x = off_x
	if ink_shown != null:
		ink_shown.position.x = off_x
	if _stack != null:
		_stack.position.x = off_x
	origin.x = _live_resize_start_origin_x + (position.x - _live_resize_start_x) / zoom
	if _is_editing_text():
		_sync_text_editor_layout()
	if overlay != null:
		overlay.queue_redraw()


func _render_origin() -> Vector2:
	if _live_resizing and _live_resize_anchor_right:
		return Vector2(_live_resize_start_origin_x - _live_resize_start_x / zoom, origin.y)
	return origin


func set_live_resizing(active: bool, max_extent: Vector2 = Vector2.ZERO, anchor_right: bool = false) -> void:
	if _live_resizing == active or active and _turned != 0.0:
		return
	_live_resizing = active
	_flat_invalidate()
	var freeze_nodes: Array[Control] = []
	if shown != null:
		freeze_nodes.append(shown)
	if hl_composite != null:
		freeze_nodes.append(hl_composite)
	if ink_shown != null:
		freeze_nodes.append(ink_shown)
	if _stack != null:
		freeze_nodes.append(_stack)
	if active:
		if _resize_debounce_timer != null:
			_resize_debounce_timer.stop()
		_live_resize_anchor_right = anchor_right
		_live_resize_start_x = position.x
		_live_resize_start_origin_x = origin.x
		var extent := max_extent
		if extent.x <= 1.0 or extent.y <= 1.0:
			var p := get_parent()
			if p is Control and (p as Control).size.x > 1.0 and (p as Control).size.y > 1.0:
				extent = (p as Control).size
			else:
				extent = get_viewport_rect().size
		extent = extent.max(size)
		_live_resize_extent = extent
		var off := Vector2(-position.x if anchor_right else 0.0, 0.0)
		for n in freeze_nodes:
			n.anchor_left = 0.0
			n.anchor_top = 0.0
			n.anchor_right = 0.0
			n.anchor_bottom = 0.0
			n.position = off
			n.size = extent
		if viewport != null:
			var s := Vector2i(maxi(1, roundi(extent.x)), maxi(1, roundi(extent.y)))
			var phys := _get_physical_canvas_size(extent.max(Vector2.ONE))
			var vp_sz := Vector2i(mini(8192, phys.x), mini(8192, phys.y))
			viewport.size = vp_sz
			viewport.size_2d_override = s
			if ink_viewport != null:
				ink_viewport.size = vp_sz
				ink_viewport.size_2d_override = s
			var hl_vp_sz := Vector2i(mini(4096, phys.x), mini(4096, phys.y))
			for i in range(_hl_pool.size()):
				if i < _hl_active_slots:
					var vp: SubViewport = _hl_pool[i]["vp"]
					vp.size = hl_vp_sz
					vp.size_2d_override = s
			if _ink_light_mat != null:
				_ink_light_mat.set_shader_parameter("ss_factor", 1.0)
			if _ink_dark_mat != null:
				_ink_dark_mat.set_shader_parameter("ss_factor", 1.0)
			_refresh()
	else:
		if _live_resize_anchor_right:
			origin.x = _live_resize_start_origin_x + (position.x - _live_resize_start_x) / zoom
		_live_resize_anchor_right = false
		_live_resize_extent = Vector2.ZERO
		for n in freeze_nodes:
			n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_commit_viewport_resize()


func _update_viewport_size() -> void:
	_commit_viewport_resize()


func _commit_viewport_resize() -> void:
	if viewport == null or _tab_hibernated:
		return
	var s := Vector2i(maxi(1, roundi(view_px.x)), maxi(1, roundi(view_px.y)))
	var phys := _get_physical_canvas_size(view_px.max(Vector2.ONE))
	var target_base_vp := Vector2i(mini(8192, phys.x), mini(8192, phys.y))
	var target_ink_vp := _ink_size()
	if viewport.size != target_base_vp:
		viewport.size = target_base_vp
	if viewport.size_2d_override != s:
		viewport.size_2d_override = s
	if ink_viewport != null:
		if ink_viewport.size != target_ink_vp:
			ink_viewport.size = target_ink_vp
			_ink_vp_was_empty = false
		if ink_viewport.size_2d_override != s:
			ink_viewport.size_2d_override = s
			_ink_vp_was_empty = false
	_tell_ink_scale()
	var target_hl := Vector2i(mini(4096, phys.x), mini(4096, phys.y))
	for i in range(_hl_pool.size()):
		var vp: SubViewport = _hl_pool[i]["vp"]
		if i < _hl_active_slots:
			if vp.size != target_hl:
				vp.size = target_hl
			if vp.size_2d_override != s:
				vp.size_2d_override = s
		else:
			if vp.size != Vector2i(2, 2):
				vp.size = Vector2i(2, 2)
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_align_to_pixels()
	_refresh()
	

func _tell_ink_scale() -> void:
	var by := float(ink_viewport.size.x) / maxf(1.0, float(_get_physical_canvas_size(view_px.max(Vector2.ONE)).x))
	for m: ShaderMaterial in [_ink_light_mat, _ink_dark_mat]:
		if m != null:
			m.set_shader_parameter("ss_factor", by)


func set_show_internal_toolbar(enable: bool) -> void:
	show_internal_toolbar = enable
	if toolbar_panel != null:
		toolbar_panel.visible = enable
		
		

static func _hsl_to_rgb_c(h: float, d: float, l_dark: float) -> Color:
	var c := minf(d, 1.0 - absf(2.0 * l_dark - 1.0))
	var hp := fposmod(h * 6.0, 6.0)
	var x := c * (1.0 - absf(fposmod(hp, 2.0) - 1.0))
	var r1 := 0.0
	var g1 := 0.0
	var b1 := 0.0
	if hp < 1.0:
		r1 = c
		g1 = x
	elif hp < 2.0:
		r1 = x
		g1 = c
	elif hp < 3.0:
		g1 = c
		b1 = x
	elif hp < 4.0:
		g1 = x
		b1 = c
	elif hp < 5.0:
		r1 = x
		b1 = c
	else:
		r1 = c
		b1 = x
	var m := l_dark - 0.5 * c
	return Color(clampf(r1 + m, 0.0, 1.0), clampf(g1 + m, 0.0, 1.0), clampf(b1 + m, 0.0, 1.0), 1.0)


static func dark_adapt_color(col: Color) -> Color:
	var cmax := maxf(col.r, maxf(col.g, col.b))
	var cmin := minf(col.r, minf(col.g, col.b))
	var d := cmax - cmin
	var l := 0.5 * (cmax + cmin)
	var l_dark := lerpf(0.095, 0.935, 1.0 - l)
	if d <= 0.0001:
		return Color(l_dark, l_dark, l_dark, col.a)
	var h := 0.0
	if cmax == col.r:
		h = (col.g - col.b) / d + (6.0 if col.g < col.b else 0.0)
	elif cmax == col.g:
		h = (col.b - col.r) / d + 2.0
	else:
		h = (col.r - col.g) / d + 4.0
	h /= 6.0
	var t0 := clampf((l_dark - 0.08) / (0.45 - 0.08), 0.0, 1.0)
	var s0 := t0 * t0 * (3.0 - 2.0 * t0)
	var t1 := clampf((l_dark - 0.55) / (0.85 - 0.55), 0.0, 1.0)
	var s1 := t1 * t1 * (3.0 - 2.0 * t1)
	l_dark = minf(0.94, l_dark + d * smoothstep(0.18, 0.40, d) * s0 * (1.0 - s1) * 0.14)
	# Violet and blue look darker than their numbers say. What stands out on white has to stand out here as well.
	var out := _hsl_to_rgb_c(h, d, l_dark)
	var want := minf(0.5, 0.86 - 0.798 * (0.299 * col.r + 0.587 * col.g + 0.114 * col.b))
	l_dark += maxf(0.0, want - (0.299 * out.r + 0.587 * out.g + 0.114 * out.b))
	out = _hsl_to_rgb_c(h, d, minf(0.94, l_dark))
	return Color(out.r, out.g, out.b, col.a)


static func dark_unadapt_color(disp_col: Color) -> Color:
	var cmax := maxf(disp_col.r, maxf(disp_col.g, disp_col.b))
	var cmin := minf(disp_col.r, minf(disp_col.g, disp_col.b))
	var d_tgt := cmax - cmin
	var l_tgt := 0.5 * (cmax + cmin)
	if d_tgt <= 0.0001:
		var l_raw := clampf(1.0 - (l_tgt - 0.095) / (0.935 - 0.095), 0.0, 1.0)
		return Color(l_raw, l_raw, l_raw, disp_col.a)
	var h := 0.0
	if cmax == disp_col.r:
		h = (disp_col.g - disp_col.b) / d_tgt + (6.0 if disp_col.g < disp_col.b else 0.0)
	elif cmax == disp_col.g:
		h = (disp_col.b - disp_col.r) / d_tgt + 2.0
	else:
		h = (disp_col.r - disp_col.g) / d_tgt + 4.0
	h /= 6.0
	var lo := 0.0
	var hi := 1.0
	for _it in range(16):
		var mid := (lo + hi) * 0.5
		var c_mid := minf(d_tgt, 2.0 * minf(mid, 1.0 - mid))
		var cand := _hsl_to_rgb_c(h, c_mid, mid)
		var adapted := dark_adapt_color(cand)
		var adapted_l := 0.5 * (maxf(adapted.r, maxf(adapted.g, adapted.b)) + minf(adapted.r, minf(adapted.g, adapted.b)))
		if adapted_l > l_tgt:
			lo = mid
		else:
			hi = mid
	var l_res := (lo + hi) * 0.5
	var c_res := minf(d_tgt, 2.0 * minf(l_res, 1.0 - l_res))
	var out := _hsl_to_rgb_c(h, c_res, l_res)
	return Color(out.r, out.g, out.b, disp_col.a)


func _display_color(col: Color) -> Color:
	return dark_adapt_color(col) if dark_mode else col


func _apply_dark_mode_materials() -> void:
	if pdf_layer != null:
		pdf_layer.material = _pdf_dark_mat if dark_mode else _pdf_light_mat
	if layer != null:
		layer.material = _dark_img_mat if dark_mode else _light_img_mat
	if ink_shown != null:
		ink_shown.material = _ink_dark_mat if dark_mode else _ink_light_mat
	if ink_layer != null:
		ink_layer.material = Paint.stored_material(false, dark_mode)
	if _stack != null:
		_stack.soon()
	if text_editor != null:
		text_editor.dark_mode = dark_mode
		text_editor.queue_redraw()
	_sync_sel_live_materials()


func _sync_sel_live_materials() -> void:
	if _sel_live_pdf_node != null:
		_sel_live_pdf_node.material = _pdf_dark_mat if dark_mode else _pdf_light_mat
	if _sel_live_ink_node != null:
		_sel_live_ink_node.material = _dark_adapt_mat if dark_mode else Paint.material()
	if _sel_live_img_node != null:
		_sel_live_img_node.material = _dark_img_mat if dark_mode else _light_img_mat
	if _sel_live_bg_node != null:
		_sel_live_bg_node.material = null
	if _sel_live_top_hl_node != null:
		_sel_live_top_hl_node.material = null
	if _sel_live_active:
		_rebuild_sel_live_hl_groups()
		if not _sel_live_hl_slots.is_empty():
			_refresh_highlighters()


func _ensure_sel_live_hl_group(kind: String, slot: int) -> Dictionary:
	var pool: Array = _sel_live_hl_pools[kind]
	while pool.size() <= slot:
		var idx := pool.size()
		var grp := CanvasGroup.new()
		grp.visible = false
		var lyr := Node2D.new()
		lyr.draw.connect(func(): _draw_sel_live_hl_group_entry(kind, idx))
		grp.add_child(lyr)
		if kind == "bg":
			_sel_live_bg_node.add_child(grp)
		else:
			_sel_live_top_hl_node.add_child(grp)
		pool.append({
			"group": grp,
			"layer": lyr,
			"strokes": [],
			"color": Color.WHITE,
			"opacity": 0.48,
			"active": false,
			"kind": kind
		})
	return pool[slot]


func _clear_sel_live_hl_groups() -> void:
	for kind in ["bg", "top"]:
		var pool: Array = _sel_live_hl_pools[kind]
		for entry_var in pool:
			var entry: Dictionary = entry_var
			entry["active"] = false
			(entry["strokes"] as Array).clear()
			var grp: CanvasGroup = entry["group"]
			if grp != null:
				grp.visible = false
			var lyr: Node2D = entry["layer"]
			if lyr != null:
				lyr.queue_redraw()


func _rebuild_sel_live_hl_groups() -> void:
	_clear_sel_live_hl_groups()
	if not _sel_live_active:
		return
	var buckets: Dictionary = {"bg": {}, "top": {}}
	for s: Stroke in selected_strokes:
		if not s.is_highlighter or s.hl_layer == 0:
			continue
		var kind := "bg" if s.hl_layer < 0 else "top"
		var key := "%s_%.3f" % [s.color.to_html(false), s.opacity]
		var kmap: Dictionary = buckets[kind]
		if not kmap.has(key):
			kmap[key] = {"color": s.color, "opacity": s.opacity, "strokes": []}
		(kmap[key]["strokes"] as Array).append(s)
	for kind in ["bg", "top"]:
		var kmap: Dictionary = buckets[kind]
		var slot := 0
		for key in kmap:
			var b: Dictionary = kmap[key]
			var entry := _ensure_sel_live_hl_group(kind, slot)
			var op := float(b["opacity"])
			entry["strokes"] = b["strokes"]
			entry["color"] = b["color"]
			entry["opacity"] = op
			entry["active"] = true
			var grp: CanvasGroup = entry["group"]
			grp.material = null
			grp.self_modulate = Color(1.0, 1.0, 1.0, op)
			grp.visible = true
			(entry["layer"] as Node2D).queue_redraw()
			slot += 1


func _compute_sel_live_screen_xform() -> Transform2D:
	var ro_cur := _render_origin()
	var w_cur := Transform2D(Vector2(zoom, 0.0), Vector2(0.0, zoom), -ro_cur * zoom)
	var inv_z := 1.0 / maxf(0.0001, _sel_live_zoom)
	var w_cap_inv := Transform2D(Vector2(inv_z, 0.0), Vector2(0.0, inv_z), _sel_live_ro)
	return w_cur * selection_transform * w_cap_inv


func _queue_sel_live_redraw() -> void:
	if _sel_live_pdf_node != null:
		_sel_live_pdf_node.queue_redraw()
	if _sel_live_img_node != null:
		_sel_live_img_node.queue_redraw()
	if _sel_live_ink_node != null:
		_sel_live_ink_node.queue_redraw()
	if _sel_live_aa_ink_node != null:
		_sel_live_aa_ink_node.queue_redraw()
	if _has_sel_live_aa_ink():
		_sync_live_ink_viewport(false)
	for kind in ["bg", "top"]:
		var pool: Array = _sel_live_hl_pools[kind]
		for entry_var in pool:
			var entry: Dictionary = entry_var
			if bool(entry.get("active", false)):
				var lyr: Node2D = entry["layer"]
				if lyr != null:
					lyr.queue_redraw()
	for slot in _sel_live_hl_slots:
		if slot >= 0 and slot < _hl_pool.size():
			var entry: Dictionary = _hl_pool[slot]
			var slyr: Node2D = entry.get("sel_layer", null)
			if slyr != null:
				slyr.transform = Transform2D.IDENTITY
				slyr.queue_redraw()
			var vp: SubViewport = entry.get("vp", null)
			if vp != null:
				vp.render_target_update_mode = SubViewport.UPDATE_ONCE
				_flat_invalidate()


func _update_sel_live_transform() -> void:
	if _sel_live_node == null or not _sel_live_active:
		return
	var screen_xform := _compute_sel_live_screen_xform()
	if _sel_live_base_node != null:
		_sel_live_base_node.transform = screen_xform
	_sel_live_node.transform = screen_xform
	if live_ink_shown != null and live_ink_shown.position != Vector2.ZERO:
		live_ink_shown.position = Vector2.ZERO
	if _sel_live_aa_ink_node != null:
		_sel_live_aa_ink_node.transform = screen_xform
	if _has_sel_live_aa_ink():
		_sync_live_ink_viewport(false)
	for slot in _sel_live_hl_slots:
		if slot >= 0 and slot < _hl_pool.size():
			var entry: Dictionary = _hl_pool[slot]
			var slyr: Node2D = entry.get("sel_layer", null)
			if slyr != null:
				slyr.transform = screen_xform
			var vp: SubViewport = entry.get("vp", null)
			if vp != null:
				vp.render_target_update_mode = SubViewport.UPDATE_ONCE
				_flat_invalidate()


func _refresh_static_selection_layers() -> void:
	if viewport == null:
		return
	_stack.touch_all()
	_stack.soon()
	var need_base := not selected_images.is_empty()
	var need_ink := not selected_texts.is_empty()
	var need_hl := false
	for s in selected_strokes:
		if s.is_highlighter:
			if s.hl_layer < 0:
				need_base = true
			elif s.hl_layer > 0:
				need_ink = true
			else:
				need_hl = true
		else:
			need_ink = true
	if need_base:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_flat_invalidate()
		_queue_base_layers_redraw()
	if need_hl:
		_refresh_highlighters()
	if need_ink and ink_viewport != null:
		ink_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_flat_invalidate()
		_ask_ink()


func _begin_selection_live_proxy() -> void:
	if _sel_live_node == null or not _has_selection():
		return
	_let_go_held()
	_detach_selected_strokes_for_edit()
	_sel_live_active = true
	_sel_live_ro = _render_origin()
	_sel_live_zoom = zoom
	if live_ink_shown != null:
		live_ink_shown.position = Vector2.ZERO
	_sync_sel_live_materials()
	if _sel_live_base_node != null:
		_sel_live_base_node.visible = true
	_sel_live_node.visible = true
	_rebuild_sel_live_hl_groups()
	_queue_sel_live_redraw()
	_update_sel_live_transform()
	_refresh_static_selection_layers()


func _end_selection_live_proxy() -> void:
	if not _sel_live_active:
		return
	_sel_live_active = false
	_stack.soon()
	_sel_live_aa_translated_fast = false
	_sel_live_aa_rendered_once = false
	if live_ink_shown != null:
		live_ink_shown.position = Vector2.ZERO
	_clear_sel_live_hl_groups()
	for slot in _sel_live_hl_slots:
		if slot >= 0 and slot < _hl_pool.size():
			var entry: Dictionary = _hl_pool[slot]
			entry["sel_strokes"] = []
			entry["has_sel"] = false
			var slyr: Node2D = entry.get("sel_layer", null)
			if slyr != null:
				slyr.transform = Transform2D.IDENTITY
				slyr.queue_redraw()
	_sel_live_hl_slots.clear()
	if _sel_live_base_node != null:
		_sel_live_base_node.visible = false
		_sel_live_base_node.transform = Transform2D.IDENTITY
	if _sel_live_node != null:
		_sel_live_node.visible = false
		_sel_live_node.transform = Transform2D.IDENTITY
		_queue_sel_live_redraw()
	if _sel_live_aa_ink_node != null:
		_sel_live_aa_ink_node.visible = false
		_sel_live_aa_ink_node.transform = Transform2D.IDENTITY
		_sel_live_aa_ink_node.queue_redraw()
	_sync_live_ink_viewport()


# Draws every light/dark material once, fully transparent, so their shaders are compiled
# during startup rather than as a hitch on the first dark mode switch.
func prewarm_dark_mode_shaders() -> void:
	if viewport == null or DisplayServer.get_name() == "headless":
		return
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var clear_tex := ImageTexture.create_from_image(img)
	var tmp: Array[Node] = []
	for pair: Array in [
		[viewport, _pdf_light_mat], [viewport, _pdf_dark_mat], [viewport, _dark_adapt_mat], [viewport, _dark_img_mat],
		[self, _ink_light_mat], [self, _ink_dark_mat], [self, _hl_mat], [self, _hl_dark_mat],
	]:
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = clear_tex
		tr.material = pair[1]
		tr.size = Vector2(2, 2)
		(pair[0] as Node).add_child(tr)
		tmp.append(tr)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_flat_invalidate()
	for _i in 3:
		await get_tree().process_frame
	for n in tmp:
		if is_instance_valid(n):
			n.queue_free()


# Dark mode only swaps the materials that present the paper, PDFs and ink. The ink
# viewport itself always holds light-mode colors, so re-rasterizing it is wasted work,
# and hidden tabs do a full _refresh() anyway when they wake up.
func _refresh_dark_mode_only() -> void:
	if viewport == null or _tab_hibernated:
		return
	_let_go_held()
	_update_grid_shader()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_flat_invalidate()
	_queue_base_layers_redraw()
	_refresh_highlighters()
	_sync_live_ink_viewport()
	if overlay != null:
		overlay.queue_redraw()
	_update_selection_menu()
	_update_text_format_menu()


func set_dark_mode(enabled: bool) -> void:
	if dark_mode == enabled:
		return
	dark_mode = enabled
	if not enabled:
		_dark_pages.clear()
	elif _dark_stamp != _look_new:
		_take_look()
	for s: Stroke in strokes:
		if s.has_own_colors() and not s.is_glaze():
			_mark_stroke_chunk_dirty(s)
	_apply_dark_mode_materials()
	_refresh_dark_mode_only()
	if not images.is_empty() and is_inside_tree():
		_update_pdf_pages()
	if is_inside_tree():
		get_tree().call_group("follows_dark_page", "queue_redraw")


func set_dark_pictures(how: int) -> void:
	if dark_pictures == how:
		return
	dark_pictures = how
	_refresh_dark_mode_only()


func set_dark_pdf_contrast(val: float) -> void:
	dark_pdf_contrast = clampf(val, 1.0, 2.2)
	_send_pdf_look()
	if dark_mode:
		_refresh()


## How PDF pages look: "paper", "text", "colors", "photos", "photo_light" in dark mode, "ink" in light mode, "clean" in both
func set_pdf_look(what: String, val: Variant) -> void:
	if pdf_look.get(what) == val:
		return
	pdf_look[what] = val
	_send_pdf_look()
	_refresh()


# The colors a dark page can have: how light (0: as light as set), then two numbers for the color
func _page_tint() -> Color:
	match str(pdf_look["tint"]):
		"warm": return Color(0, 0.003, 0.013)
		"blue": return Color(0, -0.003, -0.018)
		"note":
			var p := dark_adapt_color(paper_color) if paper_color.get_luminance() > 0.45 else paper_color
			var v := PdfLook.oklab(p)
			return Color(maxf(0.01, v.x), v.y, v.z)
	return Color(0, 0, 0)


func _send_pdf_look() -> void:
	if _pdf_light_mat == null or _pdf_dark_mat == null:
		return
	var look := pdf_look.duplicate()
	look["tint"] = _page_tint()
	var now := hash([look, dark_pdf_contrast])
	if now != _look_sent:
		_look_sent = now
		_dark_pages.forget()
	for m: ShaderMaterial in [_pdf_dark_mat, _dark_img_mat, notes_manager._dark_thumb_mat if notes_manager != null else null]:
		if m != null:
			PdfLook.dress(m, look, dark_pdf_contrast)
	_pdf_light_mat.set_shader_parameter("ink", float(pdf_look["ink"]))
	look.erase("ink")
	look["contrast"] = dark_pdf_contrast
	var stamp := PdfTwins.stamp_of(look)
	if stamp == _look_new:
		return
	_look_new = stamp
	if _dark_stamp == 0 or not dark_mode or images.is_empty() or not is_inside_tree():
		_take_look()
		return
	# While somebody tries looks, the shader shows them. It takes the light pictures of the pages.
	if _look_timer == null:
		_look_timer = Timer.new()
		_look_timer.one_shot = true
		_look_timer.wait_time = 0.25
		_look_timer.timeout.connect(_take_look)
		add_child(_look_timer)
	_look_timer.start()
	if not images.is_empty():
		_update_pdf_pages()


# From now on twins are made for the look the settings say.
func _take_look() -> void:
	_dark_look = pdf_look.duplicate()
	_dark_look.erase("ink")
	_dark_look["tint"] = _page_tint()
	_dark_look["contrast"] = dark_pdf_contrast
	_dark_stamp = PdfTwins.stamp_of(_dark_look)
	_look_new = _dark_stamp
	if notes_manager != null:
		notes_manager.set_dark_look(_dark_look, _dark_stamp)
	if dark_mode and is_inside_tree() and not images.is_empty():
		_update_pdf_pages()


# Whether the dark pictures of a page are the ones that count.
func _has_twin(item: NoteImage) -> bool:
	if not dark_mode or _dark_stamp != _look_new or not item.is_pdf_page or item.dark_look == NoteImage.Look.KEEP:
		return false
	var t: Variant = PdfTwins.known(item.pdf_global_path, item.pdf_page_index, _dark_stamp)
	return t is PdfTwins.Twin and (t.parts or not _wants_pdf_tile(item, _exact_pdf_scale(item)))


# Whether nobody knows yet if a page has a twin.
func _twin_unknown(item: NoteImage) -> bool:
	return dark_mode and _dark_stamp == _look_new and item.is_pdf_page and item.dark_look != NoteImage.Look.KEEP and item.pdf_global_path != "" and PdfTwins.known(item.pdf_global_path, item.pdf_page_index, _dark_stamp) == null


# Pictures of another look do not count.
func _dark_scale_of(item: NoteImage) -> float:
	return item.dark_scale if item.dark_stamp == _dark_stamp else 0.0


func _dark_thumb_of(item: NoteImage) -> Texture2D:
	return item.dark_thumb if item.dark_stamp == _dark_stamp else null


func _is_fresh(item: NoteImage) -> bool:
	return item.dark_stamp == _dark_stamp and _dark_stamp == _look_new


# The two lists the page is painted from, split out of _ordered_images again after images
# were added or removed without a full rebuild.
var _img_lists_stale := false


## The PDF pages the way they are read: from top to bottom, next to each other from left to right.
func pages_in_order() -> Array[NoteImage]:
	_ensure_render_batches()
	if _pages_sorted.is_empty() and not _cached_pdf_pages.is_empty():
		_pages_sorted = _cached_pdf_pages.duplicate()
		var fine := true
		for i in range(1, _pages_sorted.size()):
			if not _reads_before(_pages_sorted[i - 1], _pages_sorted[i]):
				fine = false
				break
		if not fine:
			_pages_sorted.sort_custom(_reads_before)
		_page_nos.clear()
		for i in _pages_sorted.size():
			_page_nos[_pages_sorted[i]] = i + 1
	return _pages_sorted


static func _reads_before(a: NoteImage, b: NoteImage) -> bool:
	return a.rect.position.y < b.rect.position.y if absf(a.rect.position.y - b.rect.position.y) > 1.0 else a.rect.position.x < b.rect.position.x


## The number of a page, counted from the first one in the note
func page_no(img: NoteImage) -> int:
	pages_in_order()
	return int(_page_nos.get(img, img.pdf_page_index + 1))


var _pages_sorted: Array[NoteImage] = []
var _page_nos := {}
var _pages_ver := 0                      # goes up when pages are moved, added or removed


func _split_ordered_images() -> void:
	_pages_sorted = []
	_img_lists_stale = false
	_cached_pdf_pages.clear()
	_cached_non_pdf_images.clear()
	_pdf_pages_y_sorted = true
	_pdf_max_page_h = 0.0
	if layers.size() > 1:
		var pics := _ordered_images.filter(func(im: NoteImage) -> bool: return not im.is_pdf_document_page() and _stack.is_main(im))
		for lid: String in _stack.main:
			for im: NoteImage in pics:
				if item_layer_id(im) == lid:
					_cached_non_pdf_images.append(im)
	var prev_y := -INF
	for it: NoteImage in _ordered_images:
		if not it.is_pdf_document_page():
			if layers.size() <= 1:
				_cached_non_pdf_images.append(it)
			continue
		if not is_zero_approx(it.rotation) or it.rect.position.y < prev_y:
			_pdf_pages_y_sorted = false
		prev_y = it.rect.position.y
		_pdf_max_page_h = maxf(_pdf_max_page_h, it.rect.size.y)
		_cached_pdf_pages.append(it)


func _queue_base_layers_redraw() -> void:
	if _img_lists_stale and not _batches_dirty:
		_split_ordered_images()
	if bg_hl_layer != null:
		if not _bg_hl_strokes.is_empty() or _bg_hl_had_content or _batches_dirty:
			bg_hl_layer.queue_redraw()
			_bg_hl_had_content = not _bg_hl_strokes.is_empty()
	if pdf_layer != null:
		pdf_layer.queue_redraw()
		_kept_mask.soon()
	margins.queue_redraw()
	if layer != null:
		layer.queue_redraw()


func _update_grid_shader() -> void:
	if str(pdf_look["tint"]) == "note":
		_send_pdf_look()
	if _grid_mat == null:
		return
	var step := maxf(4.0, grid_spacing)
	var pcol := paper_color
	var gcol := grid_color
	if dark_mode:
		if pcol.get_luminance() > 0.45:
			pcol = dark_adapt_color(pcol)
		if gcol.get_luminance() < 0.45:
			var ag := dark_adapt_color(gcol)
			gcol = Color(ag.r, ag.g, ag.b, clampf(gcol.a, 0.18, 0.75))
	_grid_mat.set_shader_parameter("paper_col", pcol)
	_grid_mat.set_shader_parameter("grid_col", gcol)
	_grid_mat.set_shader_parameter("grid_type_u", int(grid_type))
	_grid_mat.set_shader_parameter("step_world", step)
	_grid_mat.set_shader_parameter("line_scale", grid_line_scale)
	_grid_mat.set_shader_parameter("view_origin", _render_origin())
	_grid_mat.set_shader_parameter("view_zoom", zoom)
	var view_sz := _live_resize_extent if (_live_resizing and _live_resize_extent.x > 1.0 and _live_resize_extent.y > 1.0) else view_px
	_grid_mat.set_shader_parameter("view_size", view_sz.max(Vector2.ONE))


func _invalidate_render_batches() -> void:
	_batches_dirty = true
	_note_tall_dirty = true
	_ink_vp_was_empty = false


func _has_visible_ink(view: Rect2) -> bool:
	if live != null and not live.is_highlighter and not _uses_live_ink_viewport():
		return true
	if strokes.is_empty() and texts.is_empty():
		return false
	_ensure_render_batches()
	if not _erase_dynamic_ink.is_empty() or not _detached_selected_ink.is_empty():
		return true
	var near := _ink_near(view)
	for ni in range(0, near.size(), 2): for ei in range(near[ni], mini(near[ni + 1], _ink_batches.size())):
		var entry: Dictionary = _ink_batches[ei]
		var kind: String = entry["kind"]
		if kind == "mesh":
			if (entry["mesh"] != null or bool(entry.get("dirty", false))) and view.intersects(entry["bounds"] as Rect2):
				return true
		elif kind == "dynamic_stroke":
			var s: Stroke = entry["stroke"]
			if view.intersects(s.bounds):
				return true
		else:
			var txt: NoteText = entry["text"]
			if view.intersects(txt.get_bounds()):
				return true
	for s: Stroke in _top_hl_strokes:
		if view.intersects(s.bounds) and _stack.is_main(s):
			return true
	return false


func _refresh() -> void:
	if viewport == null:
		return
	_shown_zoom = zoom
	_update_grid_shader()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_flat_invalidate()
	_queue_base_layers_redraw()
	_refresh_highlighters()
	if ink_viewport != null:
		var ink_empty := not _has_visible_ink(_visible_world_rect())
		if not ink_empty or not _ink_vp_was_empty:
			ink_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			_flat_invalidate()
			_ask_ink()
			_ink_vp_was_empty = ink_empty
	_stack.touch_all()
	_stack.refresh()
	_sync_live_ink_viewport()
	overlay.queue_redraw()
	if _is_editing_text():
		_sync_text_editor_layout()
	_on_view_changed()
	_update_selection_menu()
	_update_text_format_menu()


func _refresh_navigation() -> void:
	_last_nav_msec = Time.get_ticks_msec()
	if zoom != _last_nav_zoom:
		_last_nav_zoom = zoom
		_last_zoom_msec = _last_nav_msec
	if viewport == null:
		return
	if not _nav_refresh_pending:
		_nav_refresh_pending = true
		_flush_navigation_refresh.call_deferred()


func _flush_navigation_refresh() -> void:
	_nav_refresh_pending = false
	if viewport == null or not is_inside_tree():
		return
	_track_nav_speed()
	if not is_equal_approx(zoom, _shown_zoom):
		_shown_zoom = zoom
		zoom_shown.emit(zoom)
	_update_grid_shader()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_flat_invalidate()
	_queue_base_layers_redraw()
	if _batches_dirty or not _mid_hl_strokes.is_empty() or (hl_composite != null and hl_composite.visible):
		_refresh_highlighters()
	if ink_viewport != null:
		var carried := _carry_ink()
		var ink_empty := not carried and not _has_visible_ink(_pick_ink_area())
		if not carried and (not ink_empty or not _ink_vp_was_empty):
			ink_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			_flat_invalidate()
			_ask_ink()
			_ink_vp_was_empty = ink_empty
	_stack.refresh(true)
	_sync_live_ink_viewport()
	overlay.queue_redraw()
	if _is_editing_text():
		_sync_text_editor_layout()
		_update_text_format_menu()
	if _has_selection():
		_update_selection_menu()
	if touch_context_menu != null and touch_context_menu.visible:
		_hide_touch_context_menu()
	_on_view_changed()


func _refresh_live_stroke() -> void:
	if viewport == null:
		return
	if live != null and live.is_highlighter:
		if not _stack.is_main(live):
			_stack.soon()
		elif _live_hl_ref == live and _live_hl_slot >= 0 and _live_hl_slot < _hl_pool.size() and hl_composite != null and hl_composite.visible and not _batches_dirty:
			var entry: Dictionary = _hl_pool[_live_hl_slot]
			var vp: SubViewport = entry.get("vp", null)
			var lyr: Node2D = entry.get("layer", null)
			if vp != null and lyr != null:
				vp.render_target_update_mode = SubViewport.UPDATE_ONCE
				_flat_invalidate()
				lyr.queue_redraw()
			else:
				_refresh_highlighters()
		else:
			_refresh_highlighters()
	_sync_live_ink_viewport()
	overlay.queue_redraw()


func _get_live_aa_msaa_enum() -> Viewport.MSAA:
	if live_stroke_aa >= 2:
		return Viewport.MSAA_4X
	if live_stroke_aa == 1:
		return Viewport.MSAA_2X
	return Viewport.MSAA_DISABLED


func _uses_live_ink_viewport() -> bool:
	# Brushes that need their own shader can't be drawn on the overlay, whatever is set.
	return (live_stroke_aa > 0 or (live != null and live.has_grit()) or (not _held.is_empty() and _held_mode(null) > 0)) and live_ink_viewport != null and live_ink_shown != null


# Whether the stroke being drawn mixes with the ink it lies on. Plain solid lines just cover it.
func _live_mixes() -> bool:
	return live != null and not live.is_highlighter and (live.has_grit() or (not _held.is_empty() and _held_mode(null) == 1)) and _uses_live_ink_viewport()


# Lets the stroke being drawn take part in the ink picture. 0: no, 1: as paint, 2: as clear ink.
func _set_live_mode(mode: int) -> void:
	if mode == _live_mode:
		return
	_live_mode = mode
	live_ink_viewport.use_hdr_2d = mode == 2
	live_ink_layer.material = Paint.material() if mode == 0 else (Paint.wet_material() if mode == 2 and watch_dry else Paint.stored_material(mode == 2, dark_mode))
	_held_layer.material = Paint.wet_material(true)
	_stack.sync_live()
	if mode > 0:
		_keep_live_area()


func _has_sel_live_aa_ink() -> bool:
	if not _sel_live_active or not _uses_live_ink_viewport() or _sel_live_aa_ink_node == null:
		return false
	if not selected_texts.is_empty():
		return true
	for s: Stroke in selected_strokes:
		if not s.is_highlighter:
			return true
	return false


func set_live_stroke_aa(level: int) -> void:
	var cl := clampi(level, 0, 2)
	if live_stroke_aa == cl:
		return
	live_stroke_aa = cl
	if live_ink_viewport != null:
		live_ink_viewport.msaa_2d = _get_live_aa_msaa_enum()
		if live_stroke_aa == 0:
			if live_ink_shown != null:
				live_ink_shown.visible = false
			if _sel_live_aa_ink_node != null:
				_sel_live_aa_ink_node.visible = false
			live_ink_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			if live_ink_viewport.size != Vector2i(2, 2):
				live_ink_viewport.size = Vector2i(2, 2)
				_live_ink_vp_size = Vector2i(2, 2)
	if _sel_live_active:
		_queue_sel_live_redraw()
		_sync_live_ink_viewport()
	if live != null and not live.is_highlighter:
		_refresh_live_stroke()


func _sync_live_ink_viewport(redraw_live: bool = true) -> void:
	if live == null and _joined != null:
		_leave_wash()
	if live == null and rewet.on:
		rewet.cancel()
	var inked := live != null and not live.is_highlighter
	var need_live := _uses_live_ink_viewport() and (inked or not _held.is_empty())
	var need_sel := _has_sel_live_aa_ink()
	if live_ink_layer != null:
		if live_ink_layer.visible and not need_live:
			live_ink_layer.queue_redraw()
		live_ink_layer.visible = need_live
	if inked and _stack.live_slot < 0 and not _stack.is_main(live):
		_stack.refresh()
	_set_live_mode(maxi(_held_mode(live if inked else null), 1 if inked and _stack.live_slot >= 0 else 0) if need_live and not need_sel else 0)
	if not need_live and not need_sel:
		if live_ink_shown != null:
			live_ink_shown.visible = false
		if _sel_live_aa_ink_node != null:
			_sel_live_aa_ink_node.visible = false
		if live_ink_viewport != null:
			live_ink_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var cur_sz := _live_resize_extent if (_live_resizing and _live_resize_extent.x > 1.0 and _live_resize_extent.y > 1.0) else (view_px if (view_px.x > 1.0 and view_px.y > 1.0) else get_viewport_rect().size)
	var phys := _get_physical_canvas_size(cur_sz.max(Vector2.ONE))
	phys = Vector2i(mini(4096, maxi(2, phys.x)), mini(4096, maxi(2, phys.y)))
	var log_s := Vector2i(maxi(1, roundi(cur_sz.x)), maxi(1, roundi(cur_sz.y)))
	if live_ink_viewport.size != phys or live_ink_viewport.size_2d_override != log_s:
		live_ink_viewport.size = phys
		live_ink_viewport.size_2d_override = log_s
		_live_ink_vp_size = phys
	var want_msaa := _get_live_aa_msaa_enum()
	if live_ink_viewport.msaa_2d != want_msaa:
		live_ink_viewport.msaa_2d = want_msaa
	live_ink_shown.visible = _live_mode == 0
	_stack.sync_live()
	if need_live and not need_sel:
		_keep_live_area()
	else:
		_clip_to(live_ink_shown, Rect2())
	# Selected ink keeps its mixed colors while it moves, so it is held as pigment too.
	# The same goes for a page with photos in the dark, where the ink shader decides about the colors.
	var as_ink := need_sel or dark_mode and _kept_mask.on and _live_mode == 0
	_live_stored = as_ink or _live_mode > 0
	if _live_mode == 0:
		live_ink_layer.material = Paint.stored_material(false, dark_mode) if as_ink else (Paint.material() if live != null and live.has_grit() else null)
	if need_sel:
		_sel_live_aa_ink_node.material = Paint.stored_material(false, dark_mode)
		if _sel_turns.size() > 1:
			for n in _sel_glaze_parts:
				n.transform = _sel_live_aa_ink_node.transform
			_sel_glaze_viewport.size = live_ink_viewport.size
			_sel_glaze_viewport.size_2d_override = live_ink_viewport.size_2d_override
			_sel_glaze_viewport.msaa_2d = live_ink_viewport.msaa_2d
			_sel_glaze_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	live_ink_shown.material = (_sel_dark_mat if dark_mode else _sel_light_mat) if as_ink else _live_ink_mat
	if _sel_live_aa_ink_node != null:
		_sel_live_aa_ink_node.visible = need_sel
	live_ink_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if redraw_live:
		live_ink_layer.queue_redraw()
		_held_layer.queue_redraw()


func _keep_live_area() -> void:
	if _stack.live_slot >= 0 and live != null:
		_clip_to(live_ink_shown, Rect2())
		return
	var area := _live_area()
	if _live_mode > 0:
		if area.has_area():
			_flat_keep(area)
		else:
			_flat_invalidate()
	else:
		_clip_to(live_ink_shown, Rect2((area.position - _render_origin()) * zoom, area.size * zoom).grow(3.0) if area.has_area() else area)


func _draw_live_ink() -> void:
	if not _uses_live_ink_viewport():
		return
	var ro := _render_origin()
	live_ink_layer.draw_set_transform(-ro * zoom, 0.0, Vector2(zoom, zoom))
	if _live_mode != 2:
		_draw_held(live_ink_layer, _live_stored)
	if live == null or live.is_highlighter:
		return
	if rewet.on:
		for e in rewet.looks():
			live_ink_layer.draw_mesh(_shown(e[0]), null, Transform2D.IDENTITY, e[1])
		live_ink_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	live.update_mesh()
	if not live.has_geometry():
		return
	# In the ink picture it gets its dark version with everything else.
	var as_is := _live_stored
	var disp_col := live.color if as_is else _display_color(live.color)
	if live.has_fill_geometry():
		live_ink_layer.draw_mesh(_shown(live.fill_mesh), null, Transform2D.IDENTITY, Color(disp_col.r, disp_col.g, disp_col.b, live.fill_alpha))
	for m: Transform2D in [Transform2D.IDENTITY] + aids.matrices():
		if live.has_fill_geometry() and m != Transform2D.IDENTITY:
			live_ink_layer.draw_mesh(_shown(live.fill_mesh), null, m, Color(disp_col.r, disp_col.g, disp_col.b, live.fill_alpha))
		for e in live.live_draw_list():
			live_ink_layer.draw_mesh(_shown(e[0]), null, m, e[1] if as_is or e.size() > 2 and e[2] else _display_color(e[1]))
	live_ink_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# 1: paper, pictures. 2: highlighters. 4: ink. 8: a layer with a picture of its own.
func _stroke_layer_mask(s: Stroke) -> int:
	if not _stack.is_main(s):
		return 8
	if s.is_highlighter:
		if s.hl_layer < 0:
			return 1
		if s.hl_layer == 0:
			return 2
		return 4
	return 4


# Takes text, or a stroke that is on its own, out of whatever list it is in.
func _drop_entry(item: Object) -> bool:
	var list := _stack.list_of(item)
	for bi in range(list.size() - 1, -1, -1):
		if list[bi].get("stroke") == item or list[bi].get("text") == item:
			list.remove_at(bi)
			_ink_blocks_gen = -1
			_stack.touch(item_layer_id(item))
			return true
	return false


# Puts text or a stroke on top of what is in its layer.
func _add_entry(item: Object) -> void:
	_stack.welcome(item)
	var entry := {"kind": "text", "text": item} if item is NoteText else {"kind": "dynamic_stroke", "stroke": item}
	var list := _stack.list_of(item)
	var at := list.size()
	if layers.size() > 1:
		var lid := item_layer_id(item)
		entry["ly"] = lid
		var mine := get_layer_index(lid)
		while at > 0 and get_layer_index(_stack._layer_of(list[at - 1])) > mine:
			at -= 1
		_stack.touch(lid)
	if at == list.size():
		list.append(entry)
	else:
		list.insert(at, entry)
		_ink_blocks_gen = -1


func _remove_stroke_from_batches(s: Stroke) -> int:
	var mask := _stroke_layer_mask(s)
	if not _stack.of.is_empty():
		var g: Variant = _stack.group_of(s)
		if g != null:
			g["mid"].erase(s)
			_stack.touch(item_layer_id(s))
	if _erase_dynamic_strokes.has(s):
		_erase_dynamic_strokes.erase(s)
		_erase_dynamic_ink.erase(s)
		_erase_dynamic_mid_hl.erase(s)
		_bg_hl_strokes.erase(s)
		_top_hl_strokes.erase(s)
		_mid_hl_strokes.erase(s)
		if not _batches_dirty:
			_cached_draw_order_size = draw_order.size()
		return mask
	if _stroke_to_chunk.has(s):
		var chunk: Dictionary = _stroke_to_chunk[s]
		_stroke_to_chunk.erase(s)
		var ch_strokes: Array = chunk["strokes"]
		ch_strokes.erase(s)
		_touch_chunk(chunk)
		if s.is_highlighter and s.hl_layer == 0:
			_mid_hl_strokes.erase(s)
		if not _batches_dirty:
			_cached_draw_order_size = draw_order.size()
		return mask
	if s.is_highlighter:
		if s.hl_layer < 0:
			_bg_hl_strokes.erase(s)
		elif s.hl_layer > 0:
			_top_hl_strokes.erase(s)
		else:
			_mid_hl_strokes.erase(s)
			_detached_selected_mid_hl.erase(s)
		_detached_selected_strokes.erase(s)
		_detached_selected_ink.erase(s)
		if not _batches_dirty:
			_cached_draw_order_size = draw_order.size()
		return mask
	if _dynamic_ink_strokes.has(s):
		_dynamic_ink_strokes.erase(s)
		_drop_entry(s)
		if not _batches_dirty:
			_cached_draw_order_size = draw_order.size()
		return mask
	if _drop_entry(s):
		if not _batches_dirty:
			_cached_draw_order_size = draw_order.size()
		return mask
	if not _batches_dirty:
		_invalidate_render_batches()
	return mask


# ---- Flattened page. Paper, highlighters and ink are three full-screen layers (two with
# shaders) that would be composited again for every frame, even if only the cursor or the
# pen tip moved. Once the page has been still for a moment they are baked into one image.
var _flat_vp: SubViewport = null
var _dark_pages := DarkPages.new(self)
var _kept_mask := KeptMask.new(self)
var _flat_shown: TextureRect = null
var _flat_parts: Array[Control] = []
var _flat_timer: Timer = null
var _flat_on := false
var _flat_dirty_frame := 0
var _flat_spot := Rect2()          # where the baked image is out of date, on the screen
var _live_seen := Rect2()
var _live_seen_to := 0
var _live_seen_of: Stroke = null


func _flat_invalidate() -> void:
	if _flat_on:
		_flat_on = false
		_flat_spot = Rect2()
		_flat_shown.visible = false
		for n: Control in [shown, hl_composite, ink_shown]:
			n.visibility_layer = 1
			_clip_to(n, Rect2())
	_flat_changed()


# The page changed only here. The baked image stays, and the layers are put together again just in
# this spot, which is all a pen stroke needs.
func _flat_keep(area: Rect2) -> void:
	if not _flat_on:
		_flat_invalidate()
		return
	if area.has_area():
		var at := Rect2((area.position - _render_origin()) * zoom, area.size * zoom).grow(3.0).intersection(Rect2(Vector2.ZERO, view_px))
		if at.has_area() and not _flat_spot.encloses(at):
			# In steps, so that it doesn't change with every move of the pen.
			at = Rect2(at.position.snapped(Vector2(32, 32)) - Vector2(32, 32), Vector2.ZERO).expand(at.end.snapped(Vector2(32, 32)) + Vector2(32, 32))
			var first := not _flat_spot.has_area()
			_flat_spot = at if first else _flat_spot.merge(at)
			for n: Control in [shown, hl_composite, ink_shown]:
				n.visibility_layer = 1
				_clip_to(n, _flat_spot)
	_flat_changed()


static func _clip_to(n: Control, spot: Rect2) -> void:
	RenderingServer.canvas_item_set_custom_rect(n.get_canvas_item(), spot.has_area(), spot)
	RenderingServer.canvas_item_set_clip(n.get_canvas_item(), spot.has_area())


# Where the stroke being drawn is, and those that still wait to join the page. Empty: anywhere.
func _live_area() -> Rect2:
	if not aids.matrices().is_empty():
		return Rect2()
	var out := Rect2()
	for s in _held:
		out = out.merge(s.bounds) if out.has_area() else s.bounds
	if live != null:
		var n := live.points.size()
		var from := maxi(0, _live_seen_to - 200)
		if live != _live_seen_of or live.shape_type != "" or n < _live_seen_to:
			_live_seen_of = live
			_live_seen = Rect2(live.points[0], Vector2.ZERO) if n > 0 else Rect2()
			from = 0
		_live_seen_to = n
		for i in range(from, n):
			_live_seen = _live_seen.expand(live.points[i])
		var all := _live_seen
		for p in live.preview_points():
			all = all.expand(p)
		all = all.grow(live.edge_reach() + 2.0)
		out = out.merge(all) if out.has_area() else all
	if _joined != null:
		out = out.merge(_joined.bounds) if out.has_area() else _joined.bounds
	if rewet.on:
		var b := rewet.bounds()
		if b.has_area():
			out = out.merge(b) if out.has_area() else b
	return out


func _flat_changed() -> void:
	_flat_dirty_frame = Engine.get_process_frames()
	if not _history_check_queued:
		_history_check_queued = true
		_check_history.call_deferred()
	if _flat_timer != null and is_inside_tree():
		_flat_timer.start(Tuning.rest_ms * 0.001)


var _history_check_queued := false
var _history_state := -1
var _shown_zoom := 1.0
var _off_content := false


# Tells the workspace when undo/redo become (un)available, and keeps the history of a long
# session from growing without end.
func _check_history() -> void:
	_history_check_queued = false
	var cap := mini(300, int(Tuning.undo_steps)) if low_ram_mode else int(Tuning.undo_steps)
	while undo_stack.size() > cap:
		undo_stack.pop_front()
	var state := (0 if undo_stack.is_empty() else 1) | (0 if redo_stack.is_empty() else 2)
	if state != _history_state:
		_history_state = state
		history_changed.emit()


# ---- Lower ink resolution while the page moves, only on devices that cannot keep up.
# Weak graphics chips spend most of a panning frame on the supersampled ink image; nobody
# can see that detail in motion. Sharpness returns as soon as the page rests, see ink_steps.gd.
var move_mode := 1                 # 0: always sharp, 1: when the device needs it, 2: always the quick way
var _nav_last_usec := 0
var _nav_last_frame := 0
var _nav_slow_score := 0
var _nav_is_slow := false
var _nav_slow_msec := 0


func _track_nav_speed() -> void:
	if move_mode == 0 or _live_resizing:
		return
	var now := Time.get_ticks_usec()
	var frame := Engine.get_process_frames()
	if frame == _nav_last_frame + 1:
		var ms := float(now - _nav_last_usec) / 1000.0
		var hz := DisplayServer.screen_get_refresh_rate()
		var target := 1000.0 / (hz if hz > 20.0 else 60.0)
		if Engine.max_fps > 0:
			target = maxf(target, 1000.0 / Engine.max_fps)
		_nav_slow_score = clampi(_nav_slow_score + ((3 if ms > 90.0 else 1) if ms > maxf(26.0, target * 1.7) else -1), 0, 8)
		if _nav_slow_score >= 6 and not _nav_is_slow:
			_nav_is_slow = true
			_nav_slow_msec = Time.get_ticks_msec()
	else:
		_nav_slow_score = 0
		if _nav_is_slow and Time.get_ticks_msec() - _nav_slow_msec > 120000:
			_nav_is_slow = false   # try full quality again now and then
	_nav_last_usec = now
	_nav_last_frame = frame


# The page has come to rest.
func _end_nav_quality() -> void:
	_rest_ss_limit = _pick_rest_ss()
	if _carries_ink() or _steps.busy():
		_steps.settle()
		return
	_ink_exact = true
	if ink_viewport.size != _ink_size():
		_commit_viewport_resize()
	else:
		_redraw_ink_picture()


# The size of a sharp ink picture of the screen.
func _ink_size() -> Vector2i:
	var phys := _get_physical_canvas_size(view_px.max(Vector2.ONE))
	var win := get_window()
	var win_scale := win.content_scale_factor if win != null else 1.0
	var ss := float(supersample)
	if supersample <= 2 and win_scale >= 1.5:
		ss = clampf(float(supersample), 1.0, maxf(1.0, 3.0 / maxf(1.0, win_scale * clampf(canvas_render_scale, 0.5, 1.0))))
	if _rest_ss_limit > 0.0:
		ss = minf(ss, _rest_ss_limit)
	var most := 4096 if (OS.get_name() in ["iOS", "Android"]) else 6144
	return Vector2i(mini(most, maxi(1, roundi(float(phys.x) * ss))), mini(most, maxi(1, roundi(float(phys.y) * ss))))


# ---- Keeping up with a lot of paint. Three things cost time on a graphics chip: many layers of
# paint, many pixels, and drawing them again and again. So the finished picture is used for as long
# as possible, and how sharp it is follows from how much there is to draw.

var paint_detail := 1:             # 0: no light on the ridges of paint, for all pages
	set(v):
		paint_detail = v
		Paint.set_detail(float(v))
var fine_pick := true              # brushes that take color along look at several places below them
var fast_lift := 1                 # 0: no, 1: when the device needs it, 2: always. See _hold_stroke()
var _paint_layers := 0.0           # how often paint covers the screen right now
var _carried := false              # the picture on screen is an older one that was moved
var _ink_area := Rect2()           # the part of the page in the ink picture
var _ink_full := true              # a whole new picture has been asked for
var _ink_add: Array[Stroke] = []   # strokes that are drawn into the one there is
var _ink_add_frame := 1 << 60       # when they were
var _ink_drawn_frame := -1         # when the picture was drawn as a whole. Until the frame is over it is only asked for
var _ink_add_node: Node2D = null
var _clear_add_node: Node2D = null
var _ink_touched: Array = []       # parts of the page that got strokes this way
var _ink_exact := false            # the next one shows just the screen, however the page moves
var _ink_outdated := false         # there are finished strokes that are not in it yet
var _moved_to := Vector4(1.0, 1.0, 0.0, 0.0)
var _far_at := Vector4(1.0, 1.0, 0.0, 0.0)
var _steps: InkSteps = null
var _ink_rough := false            # something in it is only a stand-in for ink that is being built
var _plan_ms := 0.0                # how long the processor needs for a whole ink picture
var _view_was := Rect2()
var _view_usec := 0
var _view_move := Vector2.ZERO
var _view_zoom := 0.0
var _ink_drawn_zoom := 0.0
var _ink_drawn_msec := 0
var _ink_frame_ms := 0.0           # how long a new ink picture holds everything up, at most
static var _paint_speed := 2.0        # millions of pixels of paint this device draws in a millisecond, learned
static var _ink_slow := 0          # rises when that takes too long, sinks when it doesn't
var _rest_ss_limit := 0.0          # 0 = full quality
var _held: Array[Stroke] = []      # finished strokes that are still drawn over the ink picture
var _held_layers := 0.0
var _finish_cost := {}             # look of a pen -> microseconds per point, for a finished stroke
var _held_verts := 0
var _held_timer: Timer = null
var _watch_left := 0
var _watch_usec := 0
var _watch_ms := 0.0
var _watch_work := 0.0


# Millions of pixels of paint for one new ink picture, as sharp as it is at rest.
func _ink_work(ss := -1.0) -> float:
	if ink_viewport == null:
		return 0.0
	var phys := _get_physical_canvas_size(view_px.max(Vector2.ONE))
	var px := Vector2(_ink_size()) if ss < 0.0 else Vector2(phys) * ss
	return _paint_layers * px.x * px.y / 1e6


func _is_ink_slow() -> bool:
	return _nav_is_slow or _ink_slow >= 3


# How much of that this device draws within a part of one frame, and in the time a page may take to
# become sharp.
func _work_limit(moving: bool) -> float:
	return _paint_speed * (InkSteps._frame_ms() * 0.45 if moving else 300.0)


func _pick_rest_ss() -> float:
	if move_mode == 0 or supersample <= 1:
		return 0.0
	var most := _work_limit(false)
	# Only back to full sharpness when that clearly fits, or it would go back and forth.
	if _ink_work(supersample) <= most * (0.7 if _rest_ss_limit > 0.0 else 1.0):
		return 0.0
	return 1.4 if _ink_work(1.4) <= most else 1.0


# The whole ink picture will be drawn anew.
func _ask_ink() -> void:
	_ink_full = true
	_steps.stop()
	_steps.far_old = true
	_show_put([])
	if not _ink_add.is_empty():
		_ink_add = []
		_ink_add_node.visible = false
		_clear_add_node.visible = false
		for k: Array in _kept.values():
			(k[1] as Node2D).visible = false
		ink_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		_glaze_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	ink_layer.visible = true
	ink_layer.queue_redraw()


# Which nodes put a finished picture into the one on screen, see ink_steps.gd.
func _show_put(nodes: Array) -> void:
	for n: Node2D in _steps._front:
		n.visible = nodes.has(n)


# Something changed in one part of the page. On a full page only that part is drawn again.
func _ask_ink_in(area: Rect2) -> bool:
	if _live_resizing or not (_carries_ink(true) or _steps.busy()) or _ink_full:
		return false
	return _steps.edit(area)


# Takes over a picture that was drawn in pieces.
func _show_sheet(job: Dictionary, put: Array) -> void:
	var s := Vector2i(maxi(1, roundi(view_px.x)), maxi(1, roundi(view_px.y)))
	var kept := _ink_area
	if ink_viewport.size != job["px"]:
		ink_viewport.size = job["px"]
	ink_viewport.size_2d_override = s
	_glaze_on(job["glazed"])
	if job["glazed"]:
		if _glaze_viewport.size != job["gpx"]:
			_glaze_viewport.size = job["gpx"]
		_glaze_viewport.size_2d_override = s
	_tell_ink_scale()
	for n: Node2D in [ink_layer] + _ink_parts + _glaze_parts:
		n.visible = false
	if _ink_add_node != null:
		_ink_add_node.visible = false
		_clear_add_node.visible = false
	for k: Array in _kept.values():
		(k[1] as Node2D).visible = false
	_ink_add = []
	_ink_drawn_frame = Engine.get_process_frames()
	for vp: SubViewport in [ink_viewport, _glaze_viewport]:
		vp.canvas_transform = Transform2D.IDENTITY
		vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE if vp == ink_viewport or job["glazed"] else SubViewport.UPDATE_DISABLED
	_show_put(put)
	for n: Node2D in put:
		n.queue_redraw()
	_ink_area = job["area"]
	_ink_drawn_zoom = job["zoom"]
	_ink_drawn_msec = Time.get_ticks_msec()
	_ink_full = false
	_ink_vp_was_empty = false
	if not job["fix"]:
		_ink_outdated = false
		_paint_layers = job["plan"]["layers"]
		_ink_entries = job["plan"]["count"]
	_place_ink()
	if job["fix"] and not _carried:
		_flat_keep(job["part"])
	else:
		_flat_invalidate()
	# Strokes that were waiting for it.
	if not _held.is_empty():
		for one in job["has"]:
			if _held.has(one):
				(one as Stroke).later = []
				_held.erase(one)
		if _held.is_empty():
			_held_layers = 0.0
			_held_verts = 0
		elif _held_timer != null:
			_held_timer.start(0.1)
		_sync_live_ink_viewport()


func _show_far_ink(vps: Array) -> void:
	var on := 0.0 if vps.is_empty() else (2.0 if (vps[1] as SubViewport).size.x > 2 else 1.0)
	for m: ShaderMaterial in [_ink_light_mat, _ink_dark_mat]:
		m.set_shader_parameter("far_on", on)
		if on > 0.0:
			m.set_shader_parameter("far_ink", (vps[0] as SubViewport).get_texture())
			m.set_shader_parameter("far_clear", (vps[1] as SubViewport).get_texture())
	_place_ink()


# New strokes that lie on top of everything are simply drawn into the picture there is. However full
# the page is, that costs no more than the strokes themselves.
func _add_to_ink(list: Array[Stroke]) -> bool:
	if list.is_empty() or _ink_full or _ink_drawn_frame == Engine.get_process_frames() or _batches_dirty or _carried or _steps.busy() or ink_viewport.size != _ink_size() or _sel_live_active or _live_resizing or _ink_drawn_zoom != zoom or draw_order.size() < list.size():
		return false
	if not _detached_selected_ink.is_empty() or not _erase_dynamic_ink.is_empty() or not _top_hl_strokes.is_empty() or _is_editing_text() or not _ink_area.is_equal_approx(_visible_world_rect()):
		return false
	var glaze := list[0].is_glaze()
	if glaze and not _ink_glazed:
		return false
	var painted := glaze
	for i in list.size():
		var s := list[i]
		if draw_order[draw_order.size() - list.size() + i] != s or s.is_highlighter or s.hidden or s.is_glaze() != glaze or not s.later.is_empty():
			return false
		painted = painted or s.has_grit()
	if _ink_add_node == null:
		for vp: SubViewport in [ink_viewport, _glaze_viewport]:
			var n := Node2D.new()
			n.draw.connect(_draw_ink_add.bind(n))
			vp.add_child(n)
		_ink_add_node = ink_viewport.get_child(-1)
		_clear_add_node = _glaze_viewport.get_child(-1)
	if _ink_add_frame < Engine.get_process_frames():
		_ink_add = []
	_ink_add_frame = 1 << 60
	if _ink_add.is_empty():
		pass
	elif not _ink_add.is_empty() and _ink_add[0].is_glaze() != glaze:
		return false
	if _ink_add.is_empty():
		for n: Node2D in [ink_layer] + _ink_parts + _glaze_parts:
			n.visible = false
		_show_put([])
	_steps.far_old = true
	var area := list[0].bounds
	var screen := maxf(view_px.x * view_px.y, 1.0)
	for s in list:
		_ink_add.append(s)
		area = area.merge(s.bounds)
		if painted:
			_paint_layers += s.ink_area() * zoom * zoom / screen * (2.0 if glaze else 1.0)
		if _stroke_to_chunk.has(s) and not _ink_touched.has(_stroke_to_chunk[s]):
			_ink_touched.append(_stroke_to_chunk[s])
	painted = painted or _ink_add.any(func(s: Stroke) -> bool: return s.has_grit())
	_ink_add_node.visible = not glaze
	_ink_add_node.material = Paint.stored_material(false, dark_mode) if painted else Paint.stored_plain_material()
	_clear_add_node.visible = _ink_glazed
	_clear_add_node.material = Paint.stored_material(true) if glaze else Paint.cover_material(not painted)
	for n: Node2D in [_ink_add_node, _clear_add_node]:
		if n.visible:
			n.queue_redraw()
	if not glaze:
		_go_on_drawing(ink_viewport)
	if _ink_glazed:
		_go_on_drawing(_glaze_viewport)
	_flat_keep(area)
	return true


var _kept := {}                    # viewport -> [copy, node that puts it back]


# The next frame is drawn on top of what the picture shows now. With smooth edges (MSAA) the graphics
# card may forget everything between two frames, and those in phones and tablets do. Leaving out the
# clearing then shows noise. So the picture is copied first, and put back below what is new.
func _go_on_drawing(vp: SubViewport) -> void:
	if vp.msaa_2d == Viewport.MSAA_DISABLED:
		if _kept.has(vp):
			(_kept[vp][1] as Node2D).visible = false
		vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	if not _kept.has(vp):
		_build_keep_mat()
		# Inside the picture itself, because what is inside is always drawn first.
		var copy := SubViewport.new()
		copy.transparent_bg = true
		copy.disable_3d = true
		copy.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.add_child(copy)
		var take := _put_node(vp)
		copy.add_child(take)
		var put := _put_node(copy)
		vp.add_child(put)
		vp.move_child(put, 0)
		_kept[vp] = [copy, put, take]
	var copy: SubViewport = _kept[vp][0]
	copy.use_hdr_2d = vp.use_hdr_2d
	if copy.size != vp.size:
		copy.size = vp.size
	for n: Node2D in [_kept[vp][1], _kept[vp][2]]:
		n.visible = true
		n.queue_redraw()
	copy.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _build_keep_mat() -> void:
	if _keep_mat == null:
		_keep_mat = ShaderMaterial.new()
		_keep_mat.shader = Shader.new()
		_keep_mat.shader.code = "shader_type canvas_item;\nrender_mode blend_disabled, unshaded;\nvoid fragment() {\n	COLOR = textureLod(TEXTURE, UV, 0.0);\n}\n"


# Draws another picture just as it is.
func _put_node(from: SubViewport) -> Node2D:
	var n := Node2D.new()
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.material = _keep_mat
	n.draw.connect(func() -> void:
		var on := n.get_viewport() as SubViewport
		var all := Vector2(on.size_2d_override if on.size_2d_override.x > 0 else on.size)
		n.draw_texture_rect(from.get_texture(), Rect2(Vector2.ZERO, all), false)
	)
	return n


var _keep_mat: ShaderMaterial


func _draw_ink_add(on: Node2D) -> void:
	on.draw_set_transform(-_render_origin() * zoom, 0.0, Vector2(zoom, zoom))
	for s in _ink_add:
		s.ensure_mesh()
		if s.has_fill_geometry():
			on.draw_mesh(_shown(s.fill_mesh), null, Transform2D.IDENTITY, Color(s.color.r, s.color.g, s.color.b, s.fill_alpha))
		if s.mesh != null:
			on.draw_mesh(_shown(s.mesh), null, Transform2D.IDENTITY, s.color)
		_draw_stroke_extra_colors(on, s, Transform2D.IDENTITY, false)
	_ink_add_frame = Engine.get_process_frames()


func _redraw_ink_picture(area := Rect2()) -> void:
	_stack.soon()
	if ink_viewport == null or (area.has_area() and _ask_ink_in(area)):
		return
	ink_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_flat_invalidate()
	_ask_ink()


# On a page full of ink the picture there is moves along with the page, while a new one is drawn
# bit by bit. The new one shows more than the screen, mostly on the side the page is heading for, so
# there is always ink waiting at the edges.
func _carries_ink(drawing := false) -> bool:
	if move_mode == 0 or _live_resizing or _sel_live_active or (live != null and not drawing):
		return false
	return move_mode == 2 or _is_ink_slow() or _ink_work() > _work_limit(true) or _plan_ms > InkSteps._frame_ms() * 0.4 or _ink_entries > 700


func _carry_ink() -> bool:
	_track_view()
	if _batches_dirty or _ink_drawn_zoom <= 0.0 or (_ink_full and ink_layer.visible) or not _carries_ink():
		return false
	_place_ink()
	_steps.follow()
	return true


# How fast the page moves, in page units and zoom steps per millisecond.
func _track_view() -> void:
	var now := Time.get_ticks_usec()
	var view := _visible_world_rect()
	var ms := (now - _view_usec) / 1000.0
	if ms > 250.0 or _view_was.size.x <= 0.0:
		_view_move = Vector2.ZERO
		_view_zoom = 0.0
	elif ms > 0.5:
		var f := clampf(ms / 60.0, 0.25, 0.8)
		_view_move = _view_move.lerp((view.get_center() - _view_was.get_center()) / ms, f)
		_view_zoom = lerpf(_view_zoom, log(view.size.x / _view_was.size.x) / ms, f)
	else:
		return
	_view_was = view
	_view_usec = now


# The part of the page the next ink picture should show.
func _pick_ink_area() -> Rect2:
	var view := _visible_world_rect()
	if _ink_exact or Time.get_ticks_msec() - _last_nav_msec > 100 or not _carries_ink():
		return view
	# How long until the next one is there, and it should last a while then.
	var ahead := 260.0
	var to := (_view_move * ahead).clamp(-view.size, view.size)
	var out := clampf(exp(_view_zoom * ahead) - 1.0, 0.0, 0.8)
	return view.merge(Rect2(view.position + to, view.size)).grow_individual(view.size.x * (0.05 + out * 0.5), view.size.y * (0.05 + out * 0.5), view.size.x * (0.05 + out * 0.5), view.size.y * (0.05 + out * 0.5))


# Shows the part of the ink picture that belongs on the screen.
func _place_ink() -> void:
	var view := _visible_world_rect()
	var to := Vector4(1.0, 1.0, 0.0, 0.0)
	_carried = not _ink_area.is_equal_approx(view) or _ink_outdated
	if _steps.far_on:
		var far := _steps.far_area
		var at := Vector4(view.size.x / far.size.x, view.size.y / far.size.y, (view.position.x - far.position.x) / far.size.x, (view.position.y - far.position.y) / far.size.y)
		if at != _far_at:
			_far_at = at
			for m: ShaderMaterial in [_ink_light_mat, _ink_dark_mat]:
				m.set_shader_parameter("far_at", at)
	if _carried:
		var k := view.size / _ink_area.size
		var by := (view.position - _ink_area.position) / _ink_area.size
		to = Vector4(k.x, k.y, by.x, by.y)
	if to != _moved_to:
		_moved_to = to
		_set_moved(to)


func _set_moved(to: Vector4) -> void:
	for m: ShaderMaterial in [_ink_light_mat, _ink_dark_mat]:
		m.set_shader_parameter("moved", to)


# A new ink picture is being drawn: from here on the frames show what it costs.
func _note_ink_drawn() -> void:
	_ink_area = _pick_ink_area()
	Paint.set_corner(_ink_area.position)
	_ink_exact = false
	_ink_outdated = false
	_ink_rough = false
	_ink_drawn_zoom = zoom
	_ink_drawn_msec = Time.get_ticks_msec()
	# What the layers draw stays the same, only the picture looks at a larger part of the page.
	var view := _visible_world_rect()
	var part := view.size / _ink_area.size
	var look := Transform2D(Vector2(part.x, 0.0), Vector2(0.0, part.y), (view.position - _ink_area.position) * zoom * part)
	if not look.is_equal_approx(ink_viewport.canvas_transform):
		ink_viewport.canvas_transform = look
		_glaze_viewport.canvas_transform = look
	_place_ink()
	if _watch_left <= 0:
		_watch_left = 3
		_watch_ms = 0.0
		_watch_usec = 0
		get_tree().process_frame.connect(_watch_ink_frame, CONNECT_ONE_SHOT)
	_forget_held()


func _forget_held() -> void:
	if not _held.is_empty():
		for s in _held:
			s.later = []
		_held.clear()
		_held_layers = 0.0
		_held_verts = 0
		_sync_live_ink_viewport()


# What was learned about this device is kept, so the next start is quick from the first moment on.
const SPEED_FILE := "user://device_speed.cfg"
static var _speed_kept := -1.0     # as in the file, 0: there is none


static func _load_speed() -> void:
	if _speed_kept < 0.0:
		var f := ConfigFile.new()
		_speed_kept = clampf(float(f.get_value("paint", "speed", 0.0)), 0.0, 20.0) if f.load(SPEED_FILE) == OK else 0.0
		if _speed_kept > 0.0:
			_paint_speed = maxf(_speed_kept, 0.005)


static func _keep_speed() -> void:
	if absf(_paint_speed - _speed_kept) > _speed_kept * 0.4:
		_speed_kept = _paint_speed
		var f := ConfigFile.new()
		f.set_value("paint", "speed", _paint_speed)
		f.save(SPEED_FILE)


func _watch_ink_frame() -> void:
	if not is_inside_tree():
		_watch_left = 0
		return
	var now := Time.get_ticks_usec()
	if _watch_usec > 0:
		_watch_ms = maxf(_watch_ms, (now - _watch_usec) / 1000.0)
		_watch_left -= 1
	else:
		_watch_work = _ink_work()
	_watch_usec = now
	if _watch_left > 0:
		get_tree().process_frame.connect(_watch_ink_frame, CONNECT_ONE_SHOT)
		return
	_ink_frame_ms = lerpf(_ink_frame_ms, _watch_ms, 0.5)
	var hz := DisplayServer.screen_get_refresh_rate()
	var target := maxf(1000.0 / (hz if hz > 20.0 else 60.0), 1000.0 / Engine.max_fps if Engine.max_fps > 0 else 0.0)
	var slow := _watch_ms > maxf(30.0, target * 2.2)
	_ink_slow = clampi(_ink_slow + ((3 if _watch_ms > 100.0 else 1) if slow else -1), 0, 5)
	if _watch_work > 1.0:
		_paint_speed = clampf(lerpf(_paint_speed, _watch_work / (_watch_ms - 8.0), 0.6) if slow else lerpf(_paint_speed, maxf(_paint_speed, _watch_work / _watch_ms), 0.2), 0.005, 20.0)


# Lifting the pen would mean a whole new ink picture, just for one more stroke. When that takes too
# long, finished strokes stay in the small picture of the stroke being drawn, where they look the
# same, and join the others as soon as the pen rests. 0: plain ink, 1: paint, 2: clear ink.
static func _held_kind(s: Stroke) -> int:
	return 2 if s.is_glaze() else (1 if s.has_grit() else 0)


# How all of them are drawn together, or -1 where that can't work.
func _held_mode(with: Stroke) -> int:
	var mode := _held_kind(with) if with != null else -1
	for s in _held:
		var k := _held_kind(s)
		if mode < 0:
			mode = k
		elif k != mode:
			if k == 2 or mode == 2:
				return -1
			mode = 1
	return maxi(mode, 0)


func _hold_stroke(s: Stroke, mask: int) -> bool:
	if mask != 4 or s == null or s.is_highlighter or _batches_dirty or _sel_live_active or not aids.matrices().is_empty():
		return false
	if _carried and not _steps.busy():
		if not _carries_ink(true):
			return false
		_steps.settle()
	if draw_order.is_empty() or (draw_order[-1] != s and not s.is_glaze()) or live_ink_viewport == null or _live_resizing or _held.has(s):
		return false
	var dries := watch_dry and s.can_flow()
	if _steps.busy():
		# It joins the picture that is on its way.
		if _held_mode(s) < 0:
			return false
		_held.append(s)
		_held_verts += s.cached_tris.size()
		_steps.edit(s.bounds)
		if dries:
			_start_drying()
		_sync_live_ink_viewport()
		overlay.queue_redraw()
		return true
	if fast_lift < 2 and not dries and _held.is_empty() and s.later.is_empty():
		var just: Array[Stroke] = [s]
		if _add_to_ink(just):
			_sync_live_ink_viewport()
			overlay.queue_redraw()
			return true
	if fast_lift == 0 and not dries:
		return false
	if fast_lift == 1 and not dries and s.later.is_empty() and not _held.any(func(o: Stroke) -> bool: return not o.later.is_empty()) and not _is_ink_slow() and _ink_work() < _work_limit(true):
		return false
	if _held_mode(s) < 0:
		return false
	var screen := maxf(view_px.x * view_px.y, 1.0)
	_held_layers += s.ink_area() * zoom * zoom / screen
	_held_verts += s.cached_tris.size()
	_held.append(s)
	if _held.size() > 60 or _held_verts > 60000 or (_held_layers > 0.5 and _held_mode(null) > 0):
		return false
	if _held_timer == null:
		_held_timer = Timer.new()
		_held_timer.one_shot = true
		_held_timer.timeout.connect(_on_held_rest)
		add_child(_held_timer)
	if dries:
		_start_drying()
	_held_timer.start(0.9 if s.later.is_empty() else 0.03)
	_sync_live_ink_viewport()
	overlay.queue_redraw()
	return true


func _on_held_rest() -> void:
	if _held.is_empty():
		return
	var waits := false
	for s in _held:
		if not s.later.is_empty() and _stroke_to_chunk.has(s) and _stroke_to_chunk[s]["dirty"]:
			_want_chunk(_stroke_to_chunk[s], 0)
			waits = true
	if live != null or waits or _dry_from >= 0:
		_held_timer.start(0.12 if waits else 0.6)
		return
	_let_go_held()


func _let_go_held() -> void:
	if not _held.is_empty():
		if _add_to_ink(_held):
			_forget_held()
			return
		var all := _held[0].bounds
		for s in _held:
			all = all.merge(s.bounds)
		_redraw_ink_picture(all)


# A new stroke begins. Clear ink and paint can't share the small picture.
func _make_room_for_live() -> void:
	if live == null or live.is_highlighter:
		return
	if not _held.is_empty() and _held_mode(live) < 0:
		_ink_exact = true
		_redraw_ink_picture()
	elif _carried:
		if _carries_ink(true) or _steps.busy():
			_steps.settle()
			return
		_ink_exact = true
		_redraw_ink_picture()


# The strokes in _held, on whatever shows the stroke being drawn.
func _draw_held(on: CanvasItem, as_is: bool) -> void:
	for s in _held:
		if not s.later.is_empty():
			for e: Array in s.later:
				on.draw_mesh(_shown(e[0]), null, Transform2D.IDENTITY, e[1] if as_is or e.size() > 2 and e[2] else _display_color(e[1]))
			continue
		s.ensure_mesh()
		if not s.has_geometry():
			continue
		var c := s.color if as_is else _display_color(s.color)
		if s.has_fill_geometry():
			on.draw_mesh(_shown(s.fill_mesh), null, Transform2D.IDENTITY, Color(c.r, c.g, c.b, s.fill_alpha))
		on.draw_mesh(_shown(s.mesh), null, Transform2D.IDENTITY, c)
		_draw_stroke_extra_colors(on, s, Transform2D.IDENTITY, not as_is)


# ---- "Is there anything on screen?", asked once each time the page comes to rest.
func _update_off_content() -> void:
	var off := false
	if not draw_order.is_empty() and live == null:
		var view := _visible_world_rect()
		off = not _has_visible_ink(view)
		if off:
			for it: NoteImage in images:
				if view.intersects(it.get_bounds()):
					off = false
					break
		if off:
			for t: NoteText in texts:
				if view.intersects(t.get_bounds()):
					off = false
					break
		if off:
			off = _collect_candidate_strokes_in_rect(view, true, true).is_empty()
	if off != _off_content:
		_off_content = off
		off_content_changed.emit(off)


func is_off_content() -> bool:
	return _off_content


func go_to_nearest_content() -> void:
	var mid := _visible_world_rect().get_center()
	var best := INF
	var target := mid
	for it in draw_order:
		var b: Rect2 = (it as Stroke).bounds if it is Stroke else it.get_bounds()
		var q := mid.clamp(b.position, b.end)
		var d := q.distance_squared_to(mid)
		if d < best:
			best = d
			target = q
	if best < INF:
		_center_view_on(target)


func _center_view_on(world_p: Vector2, z := 0.0) -> void:
	var nz := z if z > 0.0 else zoom
	animate_view_to(world_p - view_px * 0.5 / nz, nz)


func fit_content() -> void:
	var all := Rect2()
	var first := true
	for it in draw_order:
		var b: Rect2 = (it as Stroke).bounds if it is Stroke else it.get_bounds()
		all = b if first else all.merge(b)
		first = false
	if first:
		reset_view()
		return
	var room := (size - Vector2(80, 160)).max(Vector2(80, 80))
	var z := clampf(minf(room.x / maxf(all.size.x, 1.0), room.y / maxf(all.size.y, 1.0)), 0.05, 2.0)
	_center_view_on(all.get_center(), z)
	zoom_shown.emit(z)


func set_zoom_centered(z: float) -> void:
	var nz := clampf(z, 0.02, 90.0)
	_center_view_on(origin + view_px * 0.5 / zoom, nz)
	zoom_shown.emit(nz)


func pan_by_pixels(d: Vector2) -> void:
	_stop_pan_inertia(true)
	origin += d.rotated(-_turned) / zoom
	_refresh_navigation()


func select_all_items(only := "") -> void:
	if draw_order.is_empty():
		return
	_request_tool_shortcut(Tool.LASSO_SELECT)
	_reattach_detached_selected_strokes()
	selected_strokes = []
	for s: Stroke in strokes:
		if is_item_editable(s) and (only == "" or item_layer_id(s) == only):
			selected_strokes.append(s)
	selected_images = []
	for img: NoteImage in images:
		if img.is_pdf_document_page():
			if only == "" and not pdf_locked and select_pdfs:
				selected_images.append(img)
		elif not images_locked and is_item_editable(img) and (only == "" or item_layer_id(img) == only):
			selected_images.append(img)
	selected_texts = []
	for txt: NoteText in texts:
		if is_item_editable(txt) and (only == "" or item_layer_id(txt) == only):
			selected_texts.append(txt)
	_recalculate_selection_bounds()
	_refresh()


var _nudge_msec := 0


# Arrow keys move the selection; a run of key presses is one undo step.
func nudge_selection(d: Vector2) -> void:
	if not _has_selection() or selection_drag_mode != 0:
		return
	_end_selection_live_proxy()
	_detach_selected_strokes_for_edit()
	var now := Time.get_ticks_msec()
	var join: bool = now - _nudge_msec < 800 and not undo_stack.is_empty() and undo_stack[-1].get("nudge", false)
	if join:
		_restore_orig_from_undo(undo_stack.pop_back())
	else:
		_cache_selection_original_data()
	selection_move_offset = d
	_apply_selection_move_offset()
	_record_transform_undo()
	undo_stack[-1]["nudge"] = true
	_nudge_msec = now
	selection_orig_strokes_data.clear()
	selection_orig_images_data.clear()
	selection_orig_texts_data.clear()
	mark_content_dirty()
	_refresh_selection_edit()


func _restore_orig_from_undo(a: Dictionary) -> void:
	selection_orig_strokes_data = a["old_strokes"]
	selection_orig_images_data = a["old_images"]
	selection_orig_texts_data = a["old_texts"]


func _setup_flat_layer() -> void:
	_load_speed()
	_flat_shown = TextureRect.new()
	_flat_shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flat_shown.stretch_mode = TextureRect.STRETCH_SCALE
	_flat_shown.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_flat_shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flat_shown.visible = false
	_flat_shown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_turner.add_child(_flat_shown)
	# Below the layers it stands for, which may still show a spot of their own on it.
	_turner.move_child(_flat_shown, shown.get_index())
	_flat_timer = Timer.new()
	_flat_timer.one_shot = true
	_flat_timer.wait_time = Tuning.rest_ms * 0.001
	_flat_timer.timeout.connect(_bake_flat_layer)
	add_child(_flat_timer)


func _bake_flat_layer() -> void:
	if viewport == null or not visible or _tab_hibernated or _live_resizing:
		return
	# Count frames too: on a slow device one frame can outlast the timer mid-gesture.
	if panning or _pan_inertia_active or live_erasing or _live_mode > 0 or not _chunk_jobs.is_empty() or Engine.get_process_frames() - _flat_dirty_frame < 5 or Time.get_ticks_msec() - _last_nav_msec < 160:
		_flat_timer.start(Tuning.rest_ms * 0.001)
		return
	if _ink_work() > 1.0:
		_keep_speed()
	if _carried or _steps.busy() or (_ink_rough and _chunk_want.is_empty()) or _pick_rest_ss() != _rest_ss_limit or ink_viewport.size != _ink_size():
		_ink_rough = false
		_end_nav_quality()   # redraws sharp, and comes back here afterwards
		_flat_timer.start(Tuning.rest_ms * 0.001)
		return
	# Parts of the page that got new strokes are put in order now, or moving the page would have to do it.
	while not _ink_touched.is_empty():
		var ch: Dictionary = _ink_touched.pop_back()
		if ch["dirty"] and ch["gen"] == _batch_build_count:
			_rebuild_single_chunk(ch)
			_flat_timer.start(Tuning.rest_ms * 0.001 * 0.5)
			return
	_update_off_content()
	_steps.rests()
	_stack.settle()
	if _sel_live_active or _sel_live_base_node.visible:
		return
	if _flat_vp == null:
		_flat_vp = SubViewport.new()
		_flat_vp.size_2d_override_stretch = true
		_flat_vp.disable_3d = true
		_flat_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_flat_vp)
		for src: Control in [shown, hl_composite, ink_shown]:
			var n: Control = TextureRect.new() if src is TextureRect else ColorRect.new()
			if n is TextureRect:
				(n as TextureRect).expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				(n as TextureRect).stretch_mode = TextureRect.STRETCH_SCALE
			n.texture_filter = src.texture_filter
			_flat_vp.add_child(n)
			_flat_parts.append(n)
		_flat_shown.texture = _flat_vp.get_texture()
	var logical := Vector2i(maxi(1, roundi(view_px.x)), maxi(1, roundi(view_px.y)))
	# With all the pixels of the screen, so that it looks no softer than the layers do.
	var win := get_window()
	var phys := Vector2i((view_px.max(Vector2.ONE) * (win.content_scale_factor if win != null else 1.0)).round())
	if _flat_vp.size != phys:
		_flat_vp.size = phys
	if _flat_vp.size_2d_override != logical:
		_flat_vp.size_2d_override = logical
	var srcs: Array[Control] = [shown, hl_composite, ink_shown]
	for i in 3:
		var n := _flat_parts[i]
		n.size = logical
		n.visible = srcs[i].visible
		n.material = srcs[i].material
		if n is TextureRect:
			(n as TextureRect).texture = (srcs[i] as TextureRect).texture
	_flat_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	get_tree().process_frame.connect(_show_flat_layer, CONNECT_ONE_SHOT)


# One frame later the baked image exists; swap it in unless the page changed meanwhile.
func _show_flat_layer() -> void:
	if not is_inside_tree() or _flat_vp == null or not _flat_timer.is_stopped() or _sel_live_active or _live_resizing:
		return
	_flat_on = true
	_flat_spot = Rect2()
	_flat_shown.visible = true
	for n: Control in [shown, hl_composite, ink_shown]:
		n.visibility_layer = 0
		_clip_to(n, Rect2())


func _touch_chunk(ch: Dictionary) -> void:
	ch["dirty"] = true
	ch["ver"] = int(ch["ver"]) + 1
	if not _stack.of.is_empty() and ch.has("ly"):
		_stack.touch(ch["ly"])


# Finds item in a big array, starting from where it was last seen. Native search is the
# fallback, so this stays cheap however long the note is.
static func _index_of(arr: Array, item: Object, hint: int) -> int:
	var n := arr.size()
	if hint >= 0 and hint < n and arr[hint] == item:
		return hint
	if hint >= 0:
		for d in range(1, 17):
			if hint - d >= 0 and hint - d < n and arr[hint - d] == item:
				return hint - d
			if hint + d < n and arr[hint + d] == item:
				return hint + d
	return arr.rfind(item)


func _find_stroke(s: Stroke) -> int:
	s.st_hint = _index_of(strokes, s, s.st_hint)
	return s.st_hint


func _find_in_order(item: Object) -> int:
	if item is Stroke:
		var s: Stroke = item
		s.ord_hint = _index_of(draw_order, s, s.ord_hint)
		return s.ord_hint
	return draw_order.rfind(item)


func _extend_chunk(ch: Dictionary, add: Array) -> bool:
	if ch.get("kind", "") != "mesh" or ch["use_opacity_rgb"] or add.any(func(s: Stroke) -> bool: return s.is_glaze() != ch["glaze"]):
		return false
	var total: int = ch["vert_count"]
	var b: Rect2 = ch["bounds"]
	for s: Stroke in add:
		total += s.cached_tris.size() if not s.cached_tris.is_empty() else maxi(36, s.points.size() * 14)
		b = b.merge(s.bounds) if b.size != Vector2.ZERO else s.bounds
	if total > CHUNK_MAX_VERTS or maxf(b.size.x, b.size.y) > CHUNK_SPLIT_DIST:
		return false
	(ch["strokes"] as Array).append_array(add)
	for s: Stroke in add:
		_stroke_to_chunk[s] = ch
	ch["bounds"] = b
	_grow_ink_block(ch)
	ch["vert_count"] = total
	_touch_chunk(ch)
	return true


# Puts s into the render batches at its place in draw_order. home/ci name the chunk slot
# of a stroke it replaces, if known.
func _insert_stroke_into_batches(s: Stroke, home: Dictionary, ci: int, oi: int) -> int:
	var mask := _stroke_layer_mask(s)
	if _batches_dirty:
		return mask
	if not home.is_empty() and home["gen"] == _batch_build_count:
		_put_in_chunk(s, home, ci)
		if s.is_highlighter:
			_mid_hl_strokes.append(s)
		return mask
	if s.is_highlighter:
		return _append_stroke_to_batches(s)
	_stack.welcome(s)
	var lid := item_layer_id(s)
	var list := _stack.list_of(s)
	_stack.touch(lid)
	# Next to its nearest neighbour below, or failing that above.
	for dir: int in [-1, 1]:
		for k in range(1, 65):
			var i := oi + dir * k
			if i < 0 or i >= draw_order.size():
				break
			var nb: Object = draw_order[i]
			if layers.size() > 1 and item_layer_id(nb) != lid:
				continue
			if nb is Stroke:
				if (nb as Stroke).is_highlighter:
					continue
				if _stroke_to_chunk.has(nb):
					var ch: Dictionary = _stroke_to_chunk[nb]
					_put_in_chunk(s, ch, (ch["strokes"] as Array).rfind(nb) + (1 if dir < 0 else 0))
					return mask
			elif not (nb is NoteText):
				continue
			for bi in range(list.size() - 1, -1, -1):
				var ent: Dictionary = list[bi]
				if ent.get("stroke") == nb or ent.get("text") == nb:
					list.insert(bi + (1 if dir < 0 else 0), {"kind": "dynamic_stroke", "stroke": s, "ly": lid})
					_ink_blocks_gen = -1
					_dynamic_ink_strokes[s] = true
					return mask
	_invalidate_render_batches()
	return mask


func _put_in_chunk(s: Stroke, ch: Dictionary, ci: int) -> void:
	if not s.is_highlighter and s.is_glaze() != ch["glaze"]:
		_invalidate_render_batches()
		return
	var list: Array = ch["strokes"]
	list.insert(clampi(ci, 0, list.size()), s)
	_stroke_to_chunk[s] = ch
	var cb: Rect2 = ch["bounds"]
	ch["bounds"] = s.bounds if cb.size == Vector2.ZERO else cb.merge(s.bounds)
	_grow_ink_block(ch)
	_touch_chunk(ch)


# Replaces strokes sitting at index si (strokes) / oi (draw_order) by others, updating the
# note and its render batches in place. Used for erasing and, reversed, for undoing it.
func _swap_strokes(old_list: Array, new_list: Array, si: int, oi: int) -> int:
	var mask := 0
	var home := {}
	var ci := 0
	if not old_list.is_empty() and not _batches_dirty and _stroke_to_chunk.has(old_list[0]):
		home = _stroke_to_chunk[old_list[0]]
		ci = (home["strokes"] as Array).find(old_list[0])
	for s: Stroke in old_list:
		mask |= _remove_stroke_from_batches(s)
		s.st_hint = si
		s.ord_hint = oi
		var a := _find_stroke(s)
		if a >= 0:
			strokes.remove_at(a)
		var o := _find_in_order(s)
		if o >= 0:
			draw_order.remove_at(o)
	si = clampi(si, 0, strokes.size())
	oi = clampi(oi, 0, draw_order.size())
	for k in new_list.size():
		var s: Stroke = new_list[k]
		strokes.insert(si + k, s)
		draw_order.insert(oi + k, s)
		s.st_hint = si + k
		s.ord_hint = oi + k
	for k in new_list.size():
		mask |= _insert_stroke_into_batches(new_list[k], home, ci + k, oi + k)
	if not _batches_dirty:
		_cached_draw_order_size = draw_order.size()
	return mask


# Removes items from the note and returns the undo steps that put each one back exactly
# where it was, stacking order included.
func _remove_items_as_ops(rm_strokes: Array, rm_images: Array, rm_texts: Array, from_batches: bool = true) -> Array:
	var ops: Array = []
	if rm_strokes.size() > 200:
		# Many at once: one pass over the note beats many single removals.
		var rm := {}
		for s: Stroke in rm_strokes:
			rm[s] = true
			if from_batches:
				_remove_stroke_from_batches(s)
		var st_at: Array = []
		var ord_at: Array = []
		var kept: Array[Stroke] = []
		for i in strokes.size():
			if rm.has(strokes[i]):
				st_at.append([i, strokes[i]])
			else:
				kept.append(strokes[i])
		var kept_order: Array = []
		for i in draw_order.size():
			if rm.has(draw_order[i]):
				ord_at.append([i, draw_order[i]])
			else:
				kept_order.append(draw_order[i])
		strokes = kept
		draw_order = kept_order
		ops.append({"k": "bulk", "st": st_at, "ord": ord_at})
	else:
		for s: Stroke in rm_strokes:
			var si := _find_stroke(s)
			var oi := _find_in_order(s)
			if si < 0 or oi < 0:
				continue
			if from_batches:
				_remove_stroke_from_batches(s)
			strokes.remove_at(si)
			draw_order.remove_at(oi)
			ops.append({"k": "s", "old": [s], "new": [], "i": si, "o": oi})
	for img: NoteImage in rm_images:
		var ii := images.find(img)
		var oi := _find_in_order(img)
		if ii < 0 or oi < 0:
			continue
		images.remove_at(ii)
		draw_order.remove_at(oi)
		_ordered_images.erase(img)
		_img_lists_stale = true
		ops.append({"k": "i", "item": img, "i": ii, "o": oi})
	for txt: NoteText in rm_texts:
		var ti := texts.find(txt)
		var oi := _find_in_order(txt)
		if ti < 0 or oi < 0:
			continue
		texts.remove_at(ti)
		draw_order.remove_at(oi)
		if from_batches:
			_remove_text_from_batches(txt)
		ops.append({"k": "t", "item": txt, "i": ti, "o": oi})
	if not _batches_dirty:
		_cached_draw_order_size = draw_order.size()
		_cached_images_size = images.size()
	return ops


static func _merge_back(arr: Array, entries: Array) -> Array:
	var out: Array = []
	out.resize(arr.size() + entries.size())
	var e := 0
	var a := 0
	for i in out.size():
		if e < entries.size() and entries[e][0] == i:
			out[i] = entries[e][1]
			e += 1
		else:
			out[i] = arr[a]
			a += 1
	return out


func _undo_ops(ops: Array) -> int:
	var mask := 0
	for j in range(ops.size() - 1, -1, -1):
		var op: Dictionary = ops[j]
		match op["k"]:
			"s":
				mask |= _swap_strokes(op["new"], op["old"], op["i"], op["o"])
			"bulk":
				strokes.assign(_merge_back(strokes, op["st"]))
				draw_order = _merge_back(draw_order, op["ord"])
				_invalidate_render_batches()
				mask |= 7
			"i":
				images.insert(mini(op["i"], images.size()), op["item"])
				draw_order.insert(mini(op["o"], draw_order.size()), op["item"])
				_rebuild_ordered_images()
				mask |= 1
			"t":
				var txt: NoteText = op["item"]
				texts.insert(mini(op["i"], texts.size()), txt)
				draw_order.insert(mini(op["o"], draw_order.size()), txt)
				# Text separates the ink below it from the ink above it.
				_invalidate_render_batches()
				mask |= 4
	if not _batches_dirty:
		_cached_draw_order_size = draw_order.size()
		_cached_images_size = images.size()
	return mask


func _redo_ops(ops: Array) -> int:
	var mask := 0
	for op: Dictionary in ops:
		match op["k"]:
			"s":
				mask |= _swap_strokes(op["old"], op["new"], op["i"], op["o"])
			"bulk":
				var rm: Array = []
				for e in op["st"]:
					rm.append(e[1])
				_remove_items_as_ops(rm, [], [])
				mask |= 7
			"i":
				_remove_items_as_ops([], [op["item"]], [])
				mask |= 1
			"t":
				_remove_items_as_ops([], [], [op["item"]])
				mask |= 4
	return mask


func _rebuild_ordered_images() -> void:
	if _batches_dirty:
		return
	_ordered_images.clear()
	_img_lists_stale = true
	for item in draw_order:
		if item is NoteImage:
			_ordered_images.append(item)
			_img_lists_stale = true
	_cached_images_size = images.size()


# ---- Background chunk building

func _lod_level() -> int:
	var win := get_window()
	return _lod_for(zoom * (win.content_scale_factor if win != null else 1.0) * canvas_render_scale)


# How much simpler ink may be where a pixel of the page has that many pixels on the screen.
static func _lod_for(px: float) -> int:
	for l in range(LOD_LEVELS.size() - 1, 0, -1):
		if px < LOD_LEVELS[l][0]:
			return l
	return 0


# Whether a chunk can be drawn as it should be without holding up the frame. If not, it is being built.
func _chunk_ready(ch: Dictionary, level: int, rough_will_do := false) -> bool:
	if level > 0:
		var e: Variant = (ch["lods"] as Dictionary).get(level)
		if e != null and e[1] == ch["ver"]:
			return true
	if not ch["dirty"]:
		if level > 0:
			_want_chunk(ch, level)
		return true
	if rough_will_do:
		_stand_in(ch)
		return _rough_usec <= 3000
	for s: Stroke in ch["strokes"]:
		if s._cold:
			_want_chunk(ch, level)
			return false
	return true


func _begin_chunk_draw() -> void:
	_chunk_draw_serial += 1
	_rough_usec = 0
	_chunk_draw_t0 = Time.get_ticks_usec()


func _sync_build_affordable(verts: int) -> bool:
	return _chunk_force_sync or Time.get_ticks_usec() - _chunk_draw_t0 + verts * _usec_per_vert < (Tuning.build_ms * 1000.0)


# Returns the mesh to draw for a chunk right now, or null. Anything edited is brought up
# to date immediately; geometry that was never on screen may arrive a few frames later.
func _chunk_mesh(ch: Dictionary, level: int) -> ArrayMesh:
	ch["used"] = _chunk_draw_serial
	if level > 0:
		var lods: Dictionary = ch["lods"]
		var e: Variant = lods.get(level)
		if e != null and e[1] == ch["ver"]:
			return e[0]
		if e != null or _sync_build_affordable(int(ch["vert_count"]) / 12):
			lods[level] = [_mesh_from_job(_run_chunk_build(ch["strokes"], level, ch["use_opacity_rgb"], dark_mode)), ch["ver"]]
			return lods[level][0]
		_want_chunk(ch, level)
		if not ch["dirty"]:
			return ch["mesh"]
		_ink_rough = true
		return _stand_in(ch)
	if ch["dirty"]:
		var cold := 0
		for s: Stroke in ch["strokes"]:
			if s._cold:
				cold += 1
				if cold > COLD_STROKES_SYNC_MAX:
					break
		# A few strokes are built right away, but not for many parts of the page in a row.
		if cold > 0 and not _sync_build_affordable(ch["vert_count"] if cold > COLD_STROKES_SYNC_MAX or Time.get_ticks_msec() - _last_nav_msec < 120 else 0):
			_want_chunk(ch, 0)
			_ink_rough = true
			return _stand_in(ch)
		var t0 := Time.get_ticks_usec()
		_rebuild_single_chunk(ch)
		if cold > COLD_STROKES_SYNC_MAX:
			_note_build_cost(Time.get_ticks_usec() - t0, ch["vert_count"])
	return ch["mesh"]


func _note_build_cost(usec: int, verts: int) -> void:
	if verts > 500:
		_usec_per_vert = lerpf(_usec_per_vert, clampf(float(usec) / verts, 0.05, 20.0), 0.3)


# Something to show while the real strokes are being built: the simplified ones, or else just their
# way and color. That is quick, so there is never an empty spot.
func _stand_in(ch: Dictionary) -> ArrayMesh:
	var lods: Dictionary = ch["lods"]
	for l in range(1, LOD_LEVELS.size()):
		if lods.has(l) and lods[l][1] == ch["ver"]:
			return lods[l][0]
	var e: Array = ch.get("rough", [null, -1])
	if e[1] == ch["ver"]:
		return e[0]
	var t0 := Time.get_ticks_usec()
	if _rough_usec > (4000 if _steps != null and not _steps.job.is_empty() else 40000):
		return e[0]
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	for s: Stroke in ch["strokes"]:
		if not s.hidden:
			s.append_rough(verts, cols, ch["use_opacity_rgb"], dark_mode)
	var m := _make_colored_batch_mesh(verts, cols) if not verts.is_empty() else null
	ch["rough"] = [m, ch["ver"]]
	_rough_usec += Time.get_ticks_usec() - t0
	return m


func _want_chunk(ch: Dictionary, level: int) -> void:
	var tag: int = ch["ver"] * 8 + level
	if ch["job"] == tag or ch["want"] == tag:
		return
	ch["want"] = tag
	_chunk_want.append([ch, level])
	if not _chunk_pump_pending:
		_chunk_pump_pending = true
		_pump_chunk_jobs.call_deferred()


var _last_pen_msec := -10000
var _chunk_refresh_area := Rect2()
var _rough_usec := 0


func _pump_chunk_jobs() -> void:
	_chunk_pump_pending = false
	if _chunk_want.is_empty() or _is_disposed or not is_inside_tree():
		return
	var max_jobs := 1 if low_ram_mode else clampi(OS.get_processor_count() - 1, 1, 3)
	if _chunk_jobs.size() >= max_jobs:
		return    # finishing jobs call this again
	# Nearest to the middle of the view first; forget what has scrolled away since.
	var view := _visible_world_rect()
	# Between pen strokes, leave the processor to the pen: build only what is on screen.
	var writing := live != null or Time.get_ticks_msec() - _last_pen_msec < 800
	var ahead := view if writing else _chunk_lookahead_rect(view)
	var center := view.get_center()
	var order: Array = []
	for w: Array in _chunk_want:
		var ch: Dictionary = w[0]
		ch["want"] = -1
		var cb: Rect2 = ch["bounds"]
		if ch["gen"] == _batch_build_count and ahead.intersects(cb):
			order.append([center.distance_squared_to(cb.get_center()) + (0.0 if view.intersects(cb) else 1e12), order.size(), w])
	order.sort()
	_chunk_want = []
	var wi := 0
	while _chunk_jobs.size() < max_jobs and wi < order.size():
		var entries: Array = []
		var verts := 0
		while wi < order.size() and verts < CHUNK_MAX_VERTS:
			var ch: Dictionary = order[wi][2][0]
			var level: int = order[wi][2][1]
			wi += 1
			var tag: int = ch["ver"] * 8 + level
			if ch["job"] == tag:
				continue
			if (level == 0 and not ch["dirty"]) or (level > 0 and ch["lods"].has(level) and ch["lods"][level][1] == ch["ver"]):
				continue
			ch["job"] = tag
			var clones: Array = []
			for s: Stroke in ch["strokes"]:
				clones.append(s.render_clone())
			entries.append({"ch": ch, "tag": tag, "level": level, "clones": clones, "op": ch["use_opacity_rgb"], "out": {}})
			verts += int(ch["vert_count"]) if level == 0 else int(ch["vert_count"]) / 12
		if entries.is_empty():
			break
		var job := {"entries": entries, "usec": 0}
		var dark := dark_mode
		var tid := WorkerThreadPool.add_task(func():
			var t0 := Time.get_ticks_usec()
			for e: Dictionary in entries:
				e["out"] = InkCanvas._run_chunk_build(e["clones"], e["level"], e["op"], dark)
			job["usec"] = Time.get_ticks_usec() - t0
			_on_chunk_job_done.call_deferred(job)
		, false, "ink_chunks")
		job["tid"] = tid
		_chunk_jobs[tid] = job
	for i in range(wi, order.size()):
		_want_chunk(order[i][2][0], order[i][2][1])


func _chunk_lookahead_rect(view: Rect2) -> Rect2:
	var more := 0.5 if low_ram_mode else 1.0
	var out := view.grow_individual(view.size.x * 0.4 * more, view.size.y * more, view.size.x * 0.4 * more, view.size.y * more)
	if Time.get_ticks_msec() - _last_nav_msec < 200:
		# Where the page is heading, much further.
		out = out.merge(Rect2(view.position + (_view_move * 900.0 * more).clamp(view.size * -3.0, view.size * 3.0), view.size))
	return out


# Merges strokes into vertex/colour arrays. Runs on worker threads with clones, or on the
# main thread with the strokes themselves.
static func _run_chunk_build(list: Array, level: int, use_op: bool, dark := false) -> Dictionary:
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	var col_buf := PackedColorArray()
	var uvs := PackedVector2Array()
	var cust := PackedFloat32Array()
	var own := PackedVector2Array()
	var idx := PackedInt32Array()
	var listed := [0]
	var bounds := Rect2()
	var has_b := false
	var min_step: float = LOD_LEVELS[level][1]
	var max_w: float = 1.8 / LOD_LEVELS[level][0] if level > 0 else 0.0
	for s: Stroke in list:
		if s.hidden:
			continue
		var from := verts.size()
		var col := Color(s.opacity, s.opacity, s.opacity, 1.0) if use_op else s.color
		if level > 0 and s.append_lod_tris(verts, min_step, max_w):
			if s.has_tones() and not use_op:
				s.append_lod_cols(cols, min_step)
			else:
				col_buf.resize(verts.size() - from)
				col_buf.fill(col if use_op else s.far_color(dark))
				cols.append_array(col_buf)
		else:
			var tris := s.ensure_tris()
			if tris.is_empty():
				continue
			if not use_op and s.fill_alpha > 0.001 and not s.is_hull:
				var ftris := s.ensure_fill_tris()
				verts.append_array(ftris)
				col_buf.resize(ftris.size())
				col_buf.fill(Color(s.color.r, s.color.g, s.color.b, s.fill_alpha))
				cols.append_array(col_buf)
			verts.append_array(tris)
			col_buf.resize(tris.size())
			col_buf.fill(col)
			cols.append_array(col_buf)
			if not use_op:
				for extra_e in s.cached_extra_color_tris:
					var etris: PackedVector2Array = extra_e["tris"]
					if extra_e.has("cust"):
						_paint_into(verts, cols, uvs, cust, own, idx, listed, extra_e, dark)
						continue
					verts.append_array(etris)
					if extra_e.has("cols"):
						cols.append_array(Stroke.dark_inks(extra_e, true) if dark else extra_e["cols"])
						_grit_into(uvs, extra_e, verts.size())
						continue
					col_buf.resize(etris.size())
					col_buf.fill(extra_e["color"] as Color)
					cols.append_array(col_buf)
		bounds = bounds.merge(s.bounds) if has_b else s.bounds
		has_b = true
	if not idx.is_empty():
		_list_triangles(idx, listed, verts.size())
	return {"verts": verts, "cols": cols, "uvs": uvs, "cust": cust, "own": own, "idx": idx, "bounds": bounds}


func _mesh_from_job(out: Dictionary) -> ArrayMesh:
	return _make_colored_batch_mesh(out["verts"], out["cols"], out["uvs"], out["cust"], out["idx"], out["own"])


func _on_chunk_job_done(job: Dictionary) -> void:
	if not _chunk_jobs.has(job["tid"]):
		return    # already collected by _wait_chunk_jobs()
	WorkerThreadPool.wait_for_task_completion(job["tid"])
	_chunk_jobs.erase(job["tid"])
	if _is_disposed or not is_inside_tree():
		return
	var view := _visible_world_rect()
	for e: Dictionary in job["entries"]:
		var ch: Dictionary = e["ch"]
		if ch["job"] == e["tag"]:
			ch["job"] = -1
		if ch["gen"] != _batch_build_count:
			continue
		if view.intersects(ch["bounds"]):
			_chunk_refresh_mask |= 2 if e["op"] else 4
			_chunk_refresh_area = _chunk_refresh_area.merge(ch["bounds"]) if _chunk_refresh_area.has_area() else ch["bounds"]
		if ch["ver"] * 8 + int(e["level"]) != e["tag"]:
			continue    # edited meanwhile; the next draw asks again
		var out: Dictionary = e["out"]
		if e["level"] > 0:
			ch["lods"][e["level"]] = [_mesh_from_job(out), ch["ver"]]
			continue
		if not ch["dirty"]:
			continue
		ch["mesh"] = _mesh_from_job(out) if not (out["verts"] as PackedVector2Array).is_empty() else null
		ch["dirty"] = false
		ch["used"] = _chunk_draw_serial
		_built_verts += (out["verts"] as PackedVector2Array).size()
		ch["bounds"] = out["bounds"]
		_grow_ink_block(ch)
		ch["vert_count"] = (out["verts"] as PackedVector2Array).size()
		_note_build_cost(job["usec"], ch["vert_count"] * (job["entries"] as Array).size())
		var clones: Array = e["clones"]
		for i in clones.size():
			var s: Stroke = ch["strokes"][i]
			if s._stale:
				s.adopt_geometry(clones[i])
	_pump_chunk_jobs()
	# Re-rendering the ink for every finished job would be wasteful while many are queued.
	if _chunk_jobs.is_empty() or Time.get_ticks_msec() - _last_chunk_refresh_msec >= 60:
		_last_chunk_refresh_msec = Time.get_ticks_msec()
		if not _chunk_refresh_pending:
			_chunk_refresh_pending = true
			_flush_chunk_refresh.call_deferred()


func _flush_chunk_refresh() -> void:
	_chunk_refresh_pending = false
	var m := _chunk_refresh_mask
	_chunk_refresh_mask = 0
	var where := _chunk_refresh_area
	_chunk_refresh_area = Rect2()
	_stack.ink_ready()
	if m & 4:
		if _steps.busy():
			# It waits for them.
			m &= ~4
		elif not _ink_rough:
			m &= ~4
		elif Time.get_ticks_msec() - _last_nav_msec < 100 and _carries_ink():
			# One of the next pictures shows it, a new one just for this would only cost time.
			m &= ~4
			_ink_outdated = true
			_carried = true
	if m != 0 and not _tab_hibernated:
		_refresh_erase_mask(m, where)
	_evict_far_chunks()


func has_pending_chunks() -> bool:
	return not _chunk_jobs.is_empty() or not _chunk_want.is_empty() or _chunk_refresh_pending


func _wait_chunk_jobs() -> void:
	_wash_ready(true)
	for tid in _chunk_jobs:
		WorkerThreadPool.wait_for_task_completion(tid)
		_chunk_jobs[tid]["entries"].clear()   # the message that it is done still holds on to it
	_chunk_jobs.clear()
	_chunk_want.clear()


func _chunk_vert_budget() -> int:
	if low_ram_mode:
		return 500000
	return 1500000 if OS.get_name() in ["Android", "iOS", "Web"] else 4000000


# Keeps geometry memory bounded: beyond the budget, the chunks not drawn for longest lose
# their meshes and triangles (never their simplified versions, which are tiny).
func _evict_far_chunks() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_chunk_evict_msec < 500:
		return
	_last_chunk_evict_msec = now
	if _built_verts <= _chunk_vert_budget():
		return
	var built: Array = []
	var total := 0
	var lists: Array = _stack.lists()
	for key in _hl_color_batches:
		lists.append(_hl_color_batches[key]["chunks"])
	for list: Array in lists:
		for ch: Dictionary in list:
			if ch["kind"] == "mesh" and ch["mesh"] != null:
				total += int(ch["vert_count"])
				built.append(ch)
	_built_verts = total
	var budget := _chunk_vert_budget()
	if total <= budget:
		return
	built.sort_custom(func(a, b): return a["used"] < b["used"])
	var t0 := Time.get_ticks_usec()
	for ch: Dictionary in built:
		if total <= budget * 0.75 or int(ch["used"]) >= _chunk_draw_serial - 8 or Time.get_ticks_usec() - t0 > 2000:
			break
		total -= int(ch["vert_count"])
		_built_verts = total
		ch["mesh"] = null
		ch["dirty"] = true
		for s: Stroke in ch["strokes"]:
			if s != live and not selected_strokes_map.has(s):
				s.evict_geometry()


func _add_erase_dynamic_piece(piece: Stroke) -> int:
	_erase_dynamic_strokes[piece] = true
	if not _batches_dirty:
		_cached_draw_order_size = draw_order.size()
	if piece.is_highlighter:
		if piece.hl_layer < 0:
			_bg_hl_strokes.append(piece)
			return 1
		if piece.hl_layer > 0:
			_top_hl_strokes.append(piece)
			return 4
		_mid_hl_strokes.append(piece)
		_erase_dynamic_mid_hl.append(piece)
		return 2
	_erase_dynamic_ink.append(piece)
	return 4


## area: where on the page something changed, if it is known.
func _refresh_erase_mask(mask: int, area := Rect2()) -> void:
	if viewport == null:
		return
	if mask & 1:
		_stack.touch_all()
	_stack.soon()
	if (mask & 1) != 0:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_flat_invalidate()
		_queue_base_layers_redraw()
	if (mask & 2) != 0:
		_refresh_highlighters()
	if (mask & 4) != 0 and ink_viewport != null and not (area.has_area() and _ask_ink_in(area)):
		ink_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		if mask == 4 and area.has_area() and not _carried:
			_flat_keep(area)
		else:
			_flat_invalidate()
		_ask_ink()
	if live == null and not _has_sel_live_aa_ink() and live_ink_shown != null and (live_ink_shown.visible or _live_mode > 0):
		_sync_live_ink_viewport()
	overlay.queue_redraw()


func _append_stroke_to_batches(s: Stroke) -> int:
	var mask := _stroke_layer_mask(s)
	if _batches_dirty:
		return mask
	_stack.welcome(s)
	var apart: Variant = _stack.group_of(s)
	if apart != null:
		mask = 8
		_stack.touch(item_layer_id(s))
	if s.is_highlighter:
		if s.hl_layer < 0:
			_bg_hl_strokes.append(s)
		elif s.hl_layer > 0:
			_top_hl_strokes.append(s)
		elif apart != null:
			if not apart["mid"].has(s):
				apart["mid"].append(s)
		else:
			if not _mid_hl_strokes.has(s):
				_mid_hl_strokes.append(s)
			var key := s.color.to_html(false)
			if not _hl_color_batches.has(key):
				var chunks: Array = []
				var ub := _append_merged_stroke_chunks([s], chunks, true)
				_hl_color_batches[key] = {"color": s.color, "chunks": chunks, "bounds": ub}
			else:
				var b: Dictionary = _hl_color_batches[key]
				var chunks: Array = b["chunks"]
				var order_ok := true
				for cs: Stroke in _mid_hl_strokes:
					if cs != s and cs.color.to_html(false) == key and cs.opacity > s.opacity + 0.0001:
						order_ok = false
						break
				if not order_ok:
					_invalidate_render_batches()
					return mask
				var added := false
				if not chunks.is_empty():
					var tail: Dictionary = chunks[-1]
					var s_verts := s.cached_tris.size() if not s.cached_tris.is_empty() else maxi(36, s.points.size() * 14)
					if int(tail.get("vert_count", 0)) + s_verts <= 8000:
						(tail["strokes"] as Array).append(s)
						_stroke_to_chunk[s] = tail
						_touch_chunk(tail)
						tail["vert_count"] = int(tail.get("vert_count", 0)) + s_verts
						added = true
				if not added:
					_append_merged_stroke_chunks([s], chunks, true)
				else:
					var tail_b: Rect2 = chunks[-1]["bounds"]
					chunks[-1]["bounds"] = s.bounds if tail_b.size == Vector2.ZERO else tail_b.merge(s.bounds)
				var u_b: Rect2 = b["bounds"]
				b["bounds"] = s.bounds if u_b.size == Vector2.ZERO else u_b.merge(s.bounds)
		_cached_draw_order_size = draw_order.size()
		return mask

	if _dynamic_ink_strokes.has(s) or _stroke_to_chunk.has(s):
		_cached_draw_order_size = draw_order.size()
		return mask
	_add_entry(s)
	_dynamic_ink_strokes[s] = true
	var list := _stack.list_of(s)
	var ly: Variant = list[-1].get("ly")
	var dyn_tail := 0
	for bi in range(list.size() - 1, -1, -1):
		if list[bi]["kind"] == "dynamic_stroke" and list[bi].get("ly") == ly:
			dyn_tail += 1
		else:
			break
	if dyn_tail >= 24:
		var start_i := list.size() - dyn_tail
		var to_merge: Array = []
		for bi in range(start_i, list.size()):
			var ms: Stroke = list[bi]["stroke"]
			_dynamic_ink_strokes.erase(ms)
			to_merge.append(ms)
		list.resize(start_i)
		_ink_blocks_gen = -1
		if start_i == 0 or (ly != null and _stack._layer_of(list[-1]) != ly) or not _extend_chunk(list[-1], to_merge):
			_append_merged_stroke_chunks(to_merge, list, false)
			if ly != null:
				for bi in range(start_i, list.size()):
					list[bi]["ly"] = ly
	_cached_draw_order_size = draw_order.size()
	return mask


func _detach_selected_strokes_for_edit() -> void:
	_ensure_render_batches()
	for s in selected_strokes:
		if _detached_selected_strokes.has(s):
			continue
		if _stroke_to_chunk.has(s):
			var ch: Dictionary = _stroke_to_chunk[s]
			_stroke_to_chunk.erase(s)
			(ch["strokes"] as Array).erase(s)
			_touch_chunk(ch)
			_detached_selected_strokes[s] = ch
		elif _dynamic_ink_strokes.has(s):
			_dynamic_ink_strokes.erase(s)
			_drop_entry(s)
			_detached_selected_strokes[s] = null
		else:
			_detached_selected_strokes[s] = null
		if s.is_highlighter:
			if s.hl_layer == 0:
				_detached_selected_mid_hl.append(s)
		else:
			_detached_selected_ink.append(s)


func _reattach_detached_selected_strokes() -> int:
	if _detached_selected_strokes.is_empty():
		return 0
	var mask := 0
	var keys := _detached_selected_strokes.keys()
	for s_var in keys:
		var s: Stroke = s_var
		if _index_of(strokes, s, s.st_hint) < 0:
			continue
		var orig_ch: Variant = _detached_selected_strokes[s]
		if not s.is_highlighter:
			mask |= 4
			if orig_ch is Dictionary and orig_ch["gen"] == _batch_build_count:
				if not _stroke_to_chunk.has(s):
					(orig_ch["strokes"] as Array).append(s)
					_stroke_to_chunk[s] = orig_ch
					_touch_chunk(orig_ch)
					var cb: Rect2 = orig_ch["bounds"]
					orig_ch["bounds"] = s.bounds if cb.size == Vector2.ZERO else cb.merge(s.bounds)
					_grow_ink_block(orig_ch)
			elif not _stroke_to_chunk.has(s) and not _dynamic_ink_strokes.has(s):
				_append_stroke_to_batches(s)
		elif s.hl_layer == 0:
			mask |= 2
			_append_stroke_to_batches(s)
		else:
			mask |= _stroke_layer_mask(s)
	_detached_selected_strokes.clear()
	_detached_selected_ink.clear()
	_detached_selected_mid_hl.clear()
	return mask


func _schedule_selection_edit() -> void:
	if _sel_edit_flush_pending:
		return
	_sel_edit_flush_pending = true
	_flush_selection_edit.call_deferred()


func _flush_selection_edit() -> void:
	if not _sel_edit_flush_pending:
		return
	_sel_edit_flush_pending = false
	_refresh_selection_edit()


func _refresh_selection_edit() -> void:
	_sel_edit_flush_pending = false
	if viewport == null:
		return
	if (selection_drag_mode != 0 or drag_duplicate_active or vspace_active) and _has_selection() and _sel_live_node != null:
		if not _sel_live_active:
			_begin_selection_live_proxy()
		elif selection_drag_mode == 4 or _text_live_reflow_active:
			_sel_live_ro = _render_origin()
			_sel_live_zoom = zoom
			if _sel_live_base_node != null:
				_sel_live_base_node.transform = Transform2D.IDENTITY
			_sel_live_node.transform = Transform2D.IDENTITY
			if _sel_live_aa_ink_node != null:
				_sel_live_aa_ink_node.transform = Transform2D.IDENTITY
			_queue_sel_live_redraw()
		else:
			_update_sel_live_transform()
		overlay.queue_redraw()
		return
	if _sel_live_active:
		_end_selection_live_proxy()
	_refresh_static_selection_layers()
	overlay.queue_redraw()


func _visible_world_rect() -> Rect2:
	var sz: Vector2
	if _live_resizing and _live_resize_extent.x > 1.0 and _live_resize_extent.y > 1.0:
		sz = _live_resize_extent
	else:
		sz = view_px if view_px.x > 0.0 and view_px.y > 0.0 else get_viewport_rect().size
	return Rect2(_render_origin(), sz / zoom)
	
func _on_view_changed() -> void:
	if images.is_empty():
		return
	var now := Time.get_ticks_msec()
	var throttle_ms := 180 if fast_nav_low_res else 50
	if now - _last_pdf_update_msec >= throttle_ms:
		_update_pdf_pages()
	if _pdf_timer != null:
		_pdf_timer.start()
	
func _on_mouse_entered() -> void:
	cursor_inside = true
	if hide_os_cursor and not _is_editing_text():
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _on_mouse_exited() -> void:
	cursor_inside = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	if live == null and not live_erasing and not lasso_active and not line_active and selection_drag_mode == 0:
		_set_raw_input_active(false)
	overlay.queue_redraw()


## Pages get their pictures from another file now. What is on its way is for the old one.
func forget_page_jobs() -> void:
	var mtx: Mutex = _pdf_state["mutex"]
	mtx.lock()
	_pdf_state["gen"] = int(_pdf_state["gen"]) + 1
	mtx.unlock()
	_pdf_queue.clear()
	_pdf_inflight.clear()
	_pdf_tile_queue.clear()
	_pdf_tile_inflight.clear()
	_forget_dark_jobs()


func _cancel_async_asset_tasks(wait_all: bool = false) -> void:
	var p_mtx: Mutex = _pdf_state["mutex"]
	p_mtx.lock()
	_pdf_state["gen"] = int(_pdf_state["gen"]) + 1
	if wait_all:
		(_pdf_state["results"] as Array).clear()
	p_mtx.unlock()
	_pdf_queue.clear()
	_pdf_inflight.clear()
	_pdf_tile_queue.clear()
	_pdf_tile_inflight.clear()
	_forget_dark_jobs()

	var i_mtx: Mutex = _img_state["mutex"]
	i_mtx.lock()
	_img_state["gen"] = int(_img_state["gen"]) + 1
	if wait_all:
		(_img_state["results"] as Array).clear()
	i_mtx.unlock()
	_img_load_queue.clear()

	if wait_all:
		for tid in _pdf_task_ids:
			WorkerThreadPool.wait_for_task_completion(tid)
		_pdf_task_ids.clear()
		for tid in _img_task_ids:
			WorkerThreadPool.wait_for_task_completion(tid)
		_img_task_ids.clear()
		p_mtx.lock()
		(_pdf_state["results"] as Array).clear()
		_pdf_state["active"] = 0
		p_mtx.unlock()
		i_mtx.lock()
		(_img_state["results"] as Array).clear()
		_img_state["active"] = 0
		i_mtx.unlock()
	else:
		_reap_async_asset_tasks()


func _reap_async_asset_tasks() -> void:
	for i in range(_pdf_task_ids.size() - 1, -1, -1):
		var tid := _pdf_task_ids[i]
		if WorkerThreadPool.is_task_completed(tid):
			_pdf_task_ids.remove_at(i)
			WorkerThreadPool.wait_for_task_completion(tid)
	for i in range(_img_task_ids.size() - 1, -1, -1):
		var tid := _img_task_ids[i]
		if WorkerThreadPool.is_task_completed(tid):
			_img_task_ids.remove_at(i)
			WorkerThreadPool.wait_for_task_completion(tid)
	_detached_tids_mutex.lock()
	for i in range(_detached_asset_tids.size() - 1, -1, -1):
		var tid := _detached_asset_tids[i]
		if WorkerThreadPool.is_task_completed(tid):
			_detached_asset_tids.remove_at(i)
			WorkerThreadPool.wait_for_task_completion(tid)
	_detached_tids_mutex.unlock()


# How many pixels of the screen a point of the page gets right now. A picture of exactly this size is the sharpest there
# can be: every pixel of it lands on one of the screen.
func _exact_pdf_scale(item: NoteImage) -> float:
	var win := get_window()
	var content_sc := win.content_scale_factor if win != null else 1.0
	var render_sc := clampf(canvas_render_scale, 0.5, 1.0)
	var q_mult := clampf(pdf_scale_mult, 0.5, 1.0)
	var phys_w := item.rect.size.x * zoom * content_sc * render_sc * q_mult
	return phys_w / maxf(1.0, item.pdf_base_size.x)


# The whole page in one picture, as long as that is not too large. 0: the preview is enough
func _wanted_pdf_scale(item: NoteImage, twin := false) -> float:
	var exact := _exact_pdf_scale(item)
	var side := maxf(1.0, maxf(item.pdf_base_size.x, item.pdf_base_size.y))
	if exact <= SMALLEST_PDF_SCALE or absf(exact - PDFImporter.THUMB_SCALE) * side < 0.6:
		return 0.0 if (_dark_thumb_of(item) if twin else item.pdf_thumb) != null else PDFImporter.THUMB_SCALE
	var max_scale := float(clampi(pdf_max_tex_side, 1024, PDFImporter.get_max_tex_side())) / side
	if not _wants_pdf_tile(item, exact):
		return minf(exact, max_scale if exact <= max_scale or _has_pdf_tiles(item) else minf(max_scale, clampf(pdf_max_zoom_scale, 2.0, 16.0)))
	# What can be seen gets a sharp part of its own. The page below only shows until that is there: anything that is
	# not too small will do. Where nothing gets sharp while moving, it is seen more often.
	max_scale = minf(minf(max_scale, PDFImporter.best_whole_side() / side), exact)
	var enough := 1.0 if fast_nav_low_res or low_end_shaders else 0.6
	var have := _dark_scale_of(item) if twin else item.pdf_tex_scale
	return have if have >= max_scale * enough * 0.75 else max_scale * enough


func _pdf_scale_needs_update(item: NoteImage, want: float, twin := false) -> bool:
	var have := _dark_scale_of(item) if twin else item.pdf_tex_scale
	if want <= 0.0:
		return have > 0.0
	if have <= 0.0:
		return true
	return absf(have - want) * maxf(item.pdf_base_size.x, item.pdf_base_size.y) > 0.6


func _has_pdf_tiles(item: NoteImage) -> bool:
	return pdf_deep_tiles_enabled and item.is_pdf_page and is_zero_approx(item.rotation) and item.pdf_base_size != Vector2.ZERO and not item.pdf_global_path.is_empty() and PDFImporter.has_parts(item.pdf_global_path, item.pdf_page_index)


# Whether only what can be seen of a page gets drawn sharply: when it is too large as a whole, or most of it is hidden
func _wants_pdf_tile(item: NoteImage, exact: float) -> bool:
	if not _has_pdf_tiles(item):
		return false
	var full := item.pdf_base_size * exact
	var side := maxf(full.x, full.y)
	if side > minf(clampi(pdf_max_tex_side, 1024, PDFImporter.get_max_tex_side()), PDFImporter.best_whole_side()) + 0.5:
		return true
	return side > 1600.0 and viewport != null and full.x * full.y > 3.2 * float(viewport.size.x) * float(viewport.size.y)


func _wanted_pdf_tile(item: NoteImage, view: Rect2) -> Dictionary:
	if not _has_pdf_tiles(item) or item.rect.size.x <= 1.0 or item.rect.size.y <= 1.0 or not item.rect.intersects(view):
		return {}
	var exact := _exact_pdf_scale(item)
	var full := item.pdf_base_size * exact
	if not _wants_pdf_tile(item, exact):
		return {}
	var inter := item.rect.intersection(view)
	if inter.size.x <= 0.5 or inter.size.y <= 0.5:
		return {}
	var vis_uv := Rect2((inter.position - item.rect.position) / item.rect.size, inter.size / item.rect.size).intersection(Rect2(0.0, 0.0, 1.0, 1.0))
	if vis_uv.size.x <= 0.0 or vis_uv.size.y <= 0.0:
		return {}
	var most := float(PDFImporter.get_max_tex_side()) - 2.0
	var vis_px := vis_uv.size * full
	var tile_scale := exact
	if maxf(vis_px.x, vis_px.y) > most:
		# Only with windows larger than any picture may be
		tile_scale = exact * most / maxf(vis_px.x, vis_px.y)
		full *= tile_scale / exact
		vis_px *= tile_scale / exact
	# Some more around it for moving on, above all up and down
	var room := Vector2(0.12, 0.3) if pdf_quality >= 1 and not low_ram_mode else Vector2(0.08, 0.15)
	var pad := (vis_px * room).min((Vector2(most, most) - vis_px).max(Vector2.ZERO) * 0.5) / full
	return {
		"scale": tile_scale, "vis_uv": vis_uv,
		"req_uv": vis_uv.grow_individual(pad.x, pad.y, pad.x, pad.y).intersection(Rect2(0.0, 0.0, 1.0, 1.0)),
		# When less than this is left around what can be seen, the next one is due.
		"need_uv": vis_uv.grow_individual(pad.x * 0.4, pad.y * 0.4, pad.x * 0.4, pad.y * 0.4).intersection(Rect2(0.0, 0.0, 1.0, 1.0))
	}


func _pdf_tile_needs_update(item: NoteImage, req: Dictionary, twin := false) -> bool:
	if req.is_empty():
		return false
	var tile: Texture2D = (item.dark_tile if item.dark_stamp == _dark_stamp else null) if twin else item.pdf_tile_tex
	if tile == null:
		return true
	var sc := float(req["scale"])
	if absf((item.dark_tile_scale if twin else item.pdf_tile_scale) / sc - 1.0) * maxf(tile.get_width(), tile.get_height()) > 0.6:
		return true
	var one := Vector2(1.5, 1.5) / (item.pdf_base_size * sc)
	return not (item.dark_tile_uv if twin else item.pdf_tile_uv_rect).grow_individual(one.x, one.y, one.x, one.y).encloses(req["need_uv"])


# While the page moves, sharp pictures are only made where they pay off: a page that has none, or one that is far from the
# right size by now. Slow devices, and pages that take long, wait until it stands still.
func _pdf_can_wait(item: NoteImage, have: float) -> bool:
	var now := Time.get_ticks_msec()
	if now - _last_nav_msec >= pdf_zoom_debounce_ms:
		return false
	if fast_nav_low_res or low_end_shaders or float(_pdf_state.get("cost", 0.0)) > (400.0 if OS.get_processor_count() > 4 else 110.0):
		return true
	if now - _last_zoom_msec > 60:
		return false
	var by := _exact_pdf_scale(item) / maxf(0.01, have)
	return by < 1.4 and by > 0.5


# The photos of a page are a picture of their own that goes along with the picture of the page.
# Making a texture on a worker thread keeps the hand on the page smooth: large ones take a while to reach the graphics chip.
static func _with_layers(tex: ImageTexture, over: Dictionary) -> ImageTexture:
	if over.has("img"):
		tex.set_meta("photos", [ImageTexture.create_from_image(over["img"]), over["at"]])
	return tex


# For worker threads
static func _page_texture(path: String, page: int, img: Image, scale: float, small: bool) -> ImageTexture:
	if img == null or img.is_empty():
		return null
	var whole := img.get_size()
	var over: Dictionary = PdfParts.layers(path, page, img, func(f: String, p: int, r: Rect2i) -> Image:
		var part := IOSBridge.pdf_render_part(f, p, whole, r) if IOSBridge.is_available() else null
		return part if part != null else PDFImporter.render_page(f, p, scale)
	)
	if small and not img.is_compressed() and not img.has_mipmaps():
		img.generate_mipmaps()
	return _with_layers(ImageTexture.create_from_image(img), over)


# Whether a dark page without a twin so far needs a light picture for the shader now. A twin is mostly there in less time
# than that takes, and nobody likes pages that change their colors. sharp: about the large picture
func _light_needed(item: NoteImage, sharp: bool) -> bool:
	if _dark_thumb_of(item) != null:
		return false
	var now := Time.get_ticks_msec()
	if item.dark_since == 0:
		item.dark_since = now
	var due := item.dark_since + (STAND_IN_SHARP if sharp else STAND_IN)
	if now >= due:
		return true
	_held_until = due if _held_until == 0 else mini(_held_until, due)
	return false


# The dark twins have lists of their own, so that a page can get its light and its dark picture at the same time.
func _forget_dark_jobs() -> void:
	_make_queue.clear()
	_light_queue.clear()
	_dark_inflight.clear()
	_dark_tile_inflight.clear()
	_making.clear()


func _drop_light(item: NoteImage) -> void:
	if item.pdf_tex_scale > 0.0:
		item.texture = item.pdf_thumb if item.pdf_thumb != null else NoteImage.get_pdf_placeholder_texture()
		item.pdf_tex_scale = 0.0
	item.clear_pdf_tile()


# The sharp part of a page that is too large as a whole
func _send_light_tile(tcand: NoteImage, treq: Dictionary) -> void:
	var t_scale := float(treq["scale"])
	var t_uv: Rect2 = treq["req_uv"]
	var t_gp := tcand.pdf_global_path
	var t_page_i := tcand.pdf_page_index
	var t_base_sz := tcand.pdf_base_size
	_pdf_tile_inflight[tcand] = t_scale
	var p_mtx: Mutex = _pdf_state["mutex"]
	p_mtx.lock()
	_pdf_state["active"] = int(_pdf_state["active"]) + 1
	var tg_id := int(_pdf_state["gen"])
	p_mtx.unlock()
	var tpst := _pdf_state
	var ttid := WorkerThreadPool.add_task(func():
		var pmtx: Mutex = tpst["mutex"]
		var tile_res: Dictionary = {}
		pmtx.lock()
		var live_gen := int(tpst["gen"])
		pmtx.unlock()
		var began := Time.get_ticks_usec()
		if tg_id == live_gen:
			tile_res = PDFImporter.render_page_region(t_gp, t_page_i, t_scale, t_base_sz, t_uv)
			var t_img: Image = tile_res.get("img")
			if t_img != null and not t_img.is_empty():
				var whole := Vector2i((t_base_sz * t_scale).round()).max(Vector2i.ONE)
				var corner := Vector2i(((tile_res["uv_rect"] as Rect2).position * Vector2(whole)).round())
				var over: Dictionary = PdfParts.layers(t_gp, t_page_i, t_img, func(f: String, p: int, r: Rect2i) -> Image:
					if IOSBridge.is_available():
						return IOSBridge.pdf_render_part(f, p, whole, Rect2i(corner + r.position, r.size))
					return PDFImporter.render_page_region(f, p, t_scale, t_base_sz, t_uv).get("img")
				, tile_res["uv_rect"])
				tile_res["tex"] = _with_layers(ImageTexture.create_from_image(t_img), over)
		pmtx.lock()
		if tg_id == int(tpst["gen"]):
			(tpst["results"] as Array).append({
				"kind": "tile",
				"item": tcand,
				"tex": tile_res.get("tex"),
				"uv_rect": tile_res.get("uv_rect", Rect2()),
				"scale": float(tile_res.get("scale", t_scale)),
				"gen": tg_id
			})
		tpst["cost"] = lerpf(float(tpst.get("cost", 0.0)), (Time.get_ticks_usec() - began) / 1000.0, 0.4)
		tpst["active"] = maxi(0, int(tpst["active"]) - 1)
		pmtx.unlock()
	)
	_pdf_task_ids.append(ttid)


func _send_light_page(cand: NoteImage, want: float) -> void:
	var small := want == PDFImporter.THUMB_SCALE
	_pdf_inflight[cand] = want
	var p_mtx: Mutex = _pdf_state["mutex"]
	p_mtx.lock()
	_pdf_state["active"] = int(_pdf_state["active"]) + 1
	var g_id := int(_pdf_state["gen"])
	p_mtx.unlock()
	var pst := _pdf_state
	var gp := cand.pdf_global_path
	var page_i := cand.pdf_page_index
	var light := not dark_mode
	var dark := small and not light and cand.dark_look != NoteImage.Look.KEEP and not (cand.dark_thumb != null and _is_fresh(cand))
	var stamp := _dark_stamp
	var look := _dark_look
	var ptid := WorkerThreadPool.add_task(func():
		var pmtx: Mutex = pst["mutex"]
		var out_img: Image = null
		var out_tex: ImageTexture = null
		var fresh: Image = null
		var dark_tex: ImageTexture = null
		pmtx.lock()
		var live_gen := int(pst["gen"])
		pmtx.unlock()
		var began := Time.get_ticks_usec()
		if g_id == live_gen:
			if dark:
				dark_tex = PdfTwins.texture(PdfTwins.preview(gp, page_i, look, stamp, false), true)
			if small:
				out_img = PDFImporter.load_cached_thumb_image(gp, page_i)
				if out_img == null:
					out_img = PDFImporter.render_page(gp, page_i, want)
					if out_img != null and not out_img.is_empty():
						fresh = out_img.duplicate()
			else:
				out_img = PDFImporter.render_page(gp, page_i, want)
			if out_img != null and not out_img.is_empty():
				if small and (light or dark_tex != null) and PdfLook.kept(gp, page_i) == null:
					# Seen for the first time. A light page, or one whose dark twin is there, can be shown before it is known
					# what is on it.
					var with_small: Image = out_img.duplicate()
					with_small.generate_mipmaps()
					var plain := {"kind": "page", "item": cand, "tex": ImageTexture.create_from_image(with_small), "small": true, "scale": want, "gen": g_id, "dark_thumb": dark_tex, "stamp": stamp}
					pmtx.lock()
					(pst["results"] as Array).append(plain)
					pmtx.unlock()
				PdfLook.look_at(gp, page_i, out_img)
				out_tex = _page_texture(gp, page_i, out_img, want, want < 3.0)
		pmtx.lock()
		if g_id == int(pst["gen"]):
			(pst["results"] as Array).append({
				"kind": "page",
				"item": cand,
				"tex": out_tex,
				"small": small,
				"scale": want,
				"gen": g_id,
				"dark_thumb": dark_tex,
				"stamp": stamp
			})
		if not small:
			pst["cost"] = lerpf(float(pst.get("cost", 0.0)), (Time.get_ticks_usec() - began) / 1000.0, 0.4)
		pst["active"] = maxi(0, int(pst["active"]) - 1)
		pmtx.unlock()
		if fresh != null:
			PDFImporter.save_thumb_image(gp, page_i, fresh)    # takes a while, and nobody has to wait for it
	)
	_pdf_task_ids.append(ptid)


# Runs work(result) on a worker thread. What it puts into the result arrives in _process.
func _start_pdf_work(res: Dictionary, work: Callable) -> void:
	var st := _pdf_state
	var mtx: Mutex = st["mutex"]
	mtx.lock()
	st["active"] = int(st["active"]) + 1
	res["gen"] = int(st["gen"])
	mtx.unlock()
	_pdf_task_ids.append(WorkerThreadPool.add_task(func():
		mtx.lock()
		var live: bool = res["gen"] == int(st["gen"])
		mtx.unlock()
		var began := Time.get_ticks_usec()
		if live:
			work.call(res)
		mtx.lock()
		if res["gen"] == int(st["gen"]):
			(st["results"] as Array).append(res)
		if not res.has("free") and not res.get("small", false):
			st["cost"] = lerpf(float(st.get("cost", 0.0)), (Time.get_ticks_usec() - began) / 1000.0, 0.4)
		st["active"] = maxi(0, int(st["active"]) - 1)
		mtx.unlock()
	))


# The same three things for dark twins: a whole page, a part of one, and finding out whether there is one.
func _send_dark_page(item: NoteImage, want: float) -> void:
	var path := item.pdf_global_path
	var page := item.pdf_page_index
	var look := _dark_look
	var stamp := _dark_stamp
	var small := want == PDFImporter.THUMB_SCALE
	_dark_inflight[item] = want
	_start_pdf_work({"kind": "page", "dark": stamp, "item": item, "small": small, "scale": want}, func(res: Dictionary):
		res["tex"] = PdfTwins.texture(PdfTwins.preview(path, page, look, stamp) if small else PdfTwins.whole(path, page, want, look, stamp), want < 3.0)
	)


func _send_dark_tile(item: NoteImage, req: Dictionary) -> void:
	var path := item.pdf_global_path
	var page := item.pdf_page_index
	var look := _dark_look
	var stamp := _dark_stamp
	var scale := float(req["scale"])
	var size := item.pdf_base_size
	var uv: Rect2 = req["req_uv"]
	_dark_tile_inflight[item] = scale
	_start_pdf_work({"kind": "tile", "dark": stamp, "item": item}, func(res: Dictionary):
		var got := PdfTwins.part(path, page, scale, size, uv, look, stamp)
		res["tex"] = PdfTwins.texture(got, false)
		res["uv_rect"] = got.get("uv_rect", Rect2())
		res["scale"] = float(got.get("scale", scale))
	)


func _send_make(item: NoteImage) -> void:
	var path := item.pdf_global_path
	var page := item.pdf_page_index
	var look := _dark_look
	var stamp := _dark_stamp
	_making[item] = true
	var had := _dark_thumb_of(item) != null
	# If the whole page gets shown, its large picture comes along.
	var want := 0.0 if not item.rect.intersects(_dark_near) or _wants_pdf_tile(item, _exact_pdf_scale(item)) or _pdf_can_wait(item, PDFImporter.THUMB_SCALE) else _wanted_pdf_scale(item, true)
	if want == PDFImporter.THUMB_SCALE or _dark_inflight.has(item):
		want = 0.0
	if want > 0.0:
		_dark_inflight[item] = want
	var st := _pdf_state
	_start_pdf_work({"kind": "made", "dark": stamp, "item": item, "small": true, "free": true}, func(res: Dictionary):
		var mtx: Mutex = st["mutex"]
		var tell := func() -> void:
			mtx.lock()
			if res["gen"] == int(st["gen"]):
				(st["results"] as Array).append(res.duplicate())
			mtx.unlock()
		var small: Texture2D = null
		if not had:
			# Somebody was here before: it can be shown while its twin is made.
			small = PdfTwins.texture(PdfTwins.preview(path, page, look, stamp, false), true)
			if small != null:
				res.merge({"kind": "early", "tex": small}, true)
				tell.call()
				res.merge({"kind": "made"}, true)
				res.erase("tex")
		if not PdfTwins.make(path, page, look, stamp, had or small != null) is PdfTwins.Twin:
			return
		res["same"] = had or small != null
		if not res["same"]:
			res["tex"] = PdfTwins.texture(PdfTwins.preview(path, page, look, stamp), true)
		if want <= 0.0:
			return
		tell.call()
		res.merge({"kind": "page", "small": false, "scale": want, "tex": PdfTwins.texture(PdfTwins.whole(path, page, want, look, stamp), want < 3.0)}, true)
	)


# One page after the other finds out whether it has a dark twin. Those that can be seen come first.
func _send_makes(active: int, most: int, view: Rect2, moving: bool) -> int:
	if _make_queue.is_empty() or not _making.is_empty() or active >= most:
		return active
	var at := 0
	for i in _make_queue.size():
		if view.intersects(_make_queue[i].rect):
			at = i
			break
	var seen := view.intersects(_make_queue[at].rect)
	if not seen and (active > 0 or moving and (fast_nav_low_res or low_end_shaders)):
		return active
	if not seen and (_pdf_queue + _pdf_tile_queue).any(func(q: NoteImage) -> bool: return view.intersects(q.rect)):
		return active
	var item := _make_queue[at]
	_make_queue.remove_at(at)
	if not images.has(item) or not _twin_unknown(item):
		return active
	_send_make(item)
	return active + 1


# A dark picture has arrived. Returns whether the page looks different now.
func _take_dark(res: Dictionary, item: NoteImage, view: Rect2) -> bool:
	var stamp := int(res["dark"])
	var kind: String = res["kind"]
	match kind:
		"tile": _dark_tile_inflight.erase(item)
		"made":
			_making.erase(item)
			_update_pdf_pages.call_deferred()
			if res.get("same", false):
				return false
		"early": pass
		_: _dark_inflight.erase(item)
	var tex: ImageTexture = res.get("tex")
	if tex == null or stamp != _dark_stamp or not images.has(item):
		if kind == "made":
			_dark_inflight.erase(item)
			if stamp == _dark_stamp and not _has_twin(item) and not _twin_unknown(item):
				item.clear_dark()
		else:
			_update_pdf_pages.call_deferred()
		return dark_mode
	if item.dark_stamp != stamp:
		item.clear_dark()
		item.dark_stamp = stamp
	item.pdf_last_used_msec = Time.get_ticks_msec()
	var req := _wanted_pdf_tile(item, view)
	if kind == "tile":
		if req.is_empty():
			return false
		item.dark_tile = tex
		item.dark_tile_uv = res["uv_rect"]
		item.dark_tile_scale = float(res["scale"])
	elif res["small"]:
		item.dark_thumb = tex
	else:
		item.dark_tex = tex
		item.dark_scale = float(res["scale"])
	_update_pdf_mem_bytes(item)
	if req.is_empty():
		item.clear_dark_tile()
	if view.intersects(item.rect) and _has_twin(item):
		var want := _wanted_pdf_scale(item, true)
		if want > 0.0 and _pdf_scale_needs_update(item, want, true) and not _pdf_queue.has(item):
			_pdf_queue.append(item)
		if _pdf_tile_needs_update(item, req, true) and not _pdf_tile_queue.has(item):
			_pdf_tile_queue.append(item)
	return dark_mode


# Dark pages that stand still get their light picture as well: it is there at once when somebody turns the light on or
# tries another look, and snapshots are made of it.
func _want_light() -> void:
	if not dark_mode or low_ram_mode or low_end_shaders or _background_throttled or not visible:
		return
	if Time.get_ticks_msec() - _last_nav_msec < 400:
		_light_timer.start()
		return
	var view := _visible_world_rect()
	_light_queue.clear()
	var rng := _find_pdf_page_range(view.position.y, view.end.y)
	for i in range(rng.x, mini(rng.y, _cached_pdf_pages.size())):
		var item := _cached_pdf_pages[i]
		if not item.rect.intersects(view) or not _has_twin(item):
			continue
		if _pdf_scale_needs_update(item, _wanted_pdf_scale(item)):
			_light_queue.append(item)
		if _pdf_tile_needs_update(item, _wanted_pdf_tile(item, view)):
			_light_queue.append(item)
	_update_process_state()


func _send_light_too(item: NoteImage, view: Rect2) -> void:
	if not images.has(item) or not item.rect.intersects(view) or not _has_twin(item):
		return
	var want := _wanted_pdf_scale(item)
	var req := _wanted_pdf_tile(item, view)
	var whole := want > 0.0 and _pdf_scale_needs_update(item, want)
	var need := item.pdf_base_size * want
	if not whole:
		if not _pdf_tile_needs_update(item, req):
			return
		need = item.pdf_base_size * float(req["scale"]) * (req["req_uv"] as Rect2).size
	var bytes := need.x * need.y * 4.0
	for p in _cached_pdf_pages:
		bytes += p.pdf_mem_bytes
	if bytes > clampi(pdf_cache_mb, 24, 512) * 1048576.0:
		return
	if whole and not _pdf_inflight.has(item):
		_send_light_page(item, want)
	elif not whole and not _pdf_tile_inflight.has(item):
		_send_light_tile(item, req)


## Waits until the light pictures of all pages in a part of the note are sharp, for a snapshot of it.
func _light_pages(world: Rect2) -> void:
	if not dark_mode:
		return
	_snap_until = Time.get_ticks_msec() + 4500
	var wait: Array[NoteImage] = []
	for item in _cached_pdf_pages:
		if item.rect.intersects(world) and item.is_pdf_page and (_has_twin(item) or not item.has_light()):
			var want := _wanted_pdf_scale(item)
			if want > 0.0 and _pdf_scale_needs_update(item, want):
				wait.append(item)
				if not _pdf_inflight.has(item):
					_send_light_page(item, want)
			var req := _wanted_pdf_tile(item, _visible_world_rect())
			if _pdf_tile_needs_update(item, req):
				wait.append(item)
				if not _pdf_tile_inflight.has(item):
					_send_light_tile(item, req)
	var until := Time.get_ticks_msec() + 3000
	while is_inside_tree() and Time.get_ticks_msec() < until and wait.any(func(i: NoteImage) -> bool: return _pdf_inflight.has(i) or _pdf_tile_inflight.has(i)):
		_update_process_state()
		await get_tree().process_frame


func _update_pdf_mem_bytes(item: NoteImage) -> void:
	var b := int(PdfTwins.bytes_of(item.dark_tex) * (1.34 if item.dark_scale < 3.0 else 1.0)) + PdfTwins.bytes_of(item.dark_tile)
	if item.pdf_tex_scale > 0.0 and item.texture != null:
		b += item.texture.get_width() * item.texture.get_height() * 4
	if item.pdf_tile_tex != null:
		b += item.pdf_tile_tex.get_width() * item.pdf_tile_tex.get_height() * 4
	for t: Texture2D in [item.texture, item.pdf_tile_tex]:
		if t != null and t.has_meta("photos"):
			var p: Texture2D = t.get_meta("photos")[0]
			b += p.get_width() * p.get_height() * 4
	item.pdf_mem_bytes = b


func _evict_pdf_cache_if_needed(view: Rect2, keep_rect: Rect2) -> bool:
	var evicted := false
	var total_bytes := 0
	var far := _dark_far if dark_mode else keep_rect
	var offscreen_hires: Array[NoteImage] = []
	var src: Array = _cached_pdf_pages if not _cached_pdf_pages.is_empty() else images
	for img_var in src:
		var item: NoteImage = img_var
		if not item.is_pdf_page:
			continue
		if item.dark_thumb != null and not item.rect.intersects(far):
			item.dark_thumb = null    # the disk has it
		if item.pdf_tex_scale <= 0.0 and item.pdf_tile_tex == null and item.dark_tex == null and item.dark_tile == null:
			continue
		if not item.rect.intersects(keep_rect):
			_drop_light(item)
			item.clear_dark(false)
			item.pdf_mem_bytes = 0
			evicted = true
			continue
		if not item.rect.intersects(view) and (item.dark_tex != null or item.dark_tile != null):
			# Both kinds only for what can be seen
			if not dark_mode:
				item.clear_dark(false)
			elif _is_fresh(item):
				_drop_light(item)
			item.pdf_mem_bytes = 0
		if item.pdf_mem_bytes <= 0:
			_update_pdf_mem_bytes(item)
		total_bytes += item.pdf_mem_bytes
		if not item.rect.intersects(view):
			offscreen_hires.append(item)
	var budget_bytes := clampi(pdf_cache_mb, 24, 512) * 1024 * 1024
	# A small device keeps one kind of each page only. For a moment, a snapshot needs the light one as well.
	var one_kind := low_ram_mode
	if Time.get_ticks_msec() < _tight_until:
		budget_bytes = mini(budget_bytes, maxi(24 << 20, budget_bytes / 3))
		one_kind = true
	if (total_bytes > budget_bytes or one_kind) and Time.get_ticks_msec() >= _snap_until:
		# First the pictures of the other mode go: they only make turning the light on or off quicker.
		for item: NoteImage in src:
			if (one_kind or total_bytes > budget_bytes) and item.dark_tex != null and item.pdf_tex_scale > 0.0 and _is_fresh(item):
				total_bytes -= item.pdf_mem_bytes
				if dark_mode and _has_twin(item):
					_drop_light(item)
				elif not dark_mode:
					item.clear_dark(false)
				_update_pdf_mem_bytes(item)
				total_bytes += item.pdf_mem_bytes
	if total_bytes > budget_bytes and not offscreen_hires.is_empty():
		offscreen_hires.sort_custom(func(a: NoteImage, b: NoteImage) -> bool:
			return a.pdf_last_used_msec < b.pdf_last_used_msec
		)
		for item in offscreen_hires:
			if total_bytes <= budget_bytes:
				break
			total_bytes -= item.pdf_mem_bytes
			_drop_light(item)
			item.clear_dark(false)
			item.pdf_mem_bytes = 0
			evicted = true
	return evicted


var _tight_until := 0   # the system ran short of memory: until then less is kept


## Lets go of the sharp pages that can't be seen. tight: the system has asked for memory.
func spare_memory(tight: bool) -> void:
	if _is_disposed or images.is_empty():
		return
	if tight:
		_tight_until = Time.get_ticks_msec() + 300000
	if not visible:
		unload_hires_pdf_textures()
		return
	var view := _visible_world_rect()
	if _evict_pdf_cache_if_needed(view, view):
		_flat_invalidate()
		_queue_base_layers_redraw()


func unload_hires_pdf_textures() -> void:
	_dark_pages.clear()
	_cancel_async_asset_tasks(false)
	for item in images:
		if not item.is_pdf_page:
			continue
		_drop_light(item)
		item.clear_dark()
		item.pdf_mem_bytes = 0
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_flat_invalidate()
		_queue_base_layers_redraw()


func set_tab_hibernated(hibernated: bool) -> void:
	if _tab_hibernated == hibernated:
		return
	_tab_hibernated = hibernated
	_flat_invalidate()
	if hibernated and _flat_vp != null:
		_flat_vp.size = Vector2i(2, 2)
	if hibernated:
		_dark_pages.clear()
		set_background_throttled(true)
		if unload_inactive_tab_pdfs:
			unload_hires_pdf_textures()
		if viewport != null:
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			if viewport.size != Vector2i(2, 2):
				viewport.size = Vector2i(2, 2)
		if ink_viewport != null:
			ink_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			if ink_viewport.size != Vector2i(2, 2):
				ink_viewport.size = Vector2i(2, 2)
		if live_ink_shown != null:
			live_ink_shown.visible = false
		if live_ink_viewport != null:
			live_ink_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			if live_ink_viewport.size != Vector2i(2, 2):
				live_ink_viewport.size = Vector2i(2, 2)
				_live_ink_vp_size = Vector2i(2, 2)
		for entry in _hl_pool:
			var hvp: SubViewport = entry["vp"]
			hvp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			if hvp.size != Vector2i(2, 2):
				hvp.size = Vector2i(2, 2)
	else:
		set_background_throttled(false)
		if _theme_dirty and not _cached_ui_theme_pal.is_empty():
			_theme_dirty = false
			apply_ui_theme(_cached_ui_theme_pal, true)
		_commit_viewport_resize()


func set_background_throttled(on: bool) -> void:
	if not on and _tab_hibernated:
		return
	if _background_throttled == on:
		return
	_background_throttled = on
	if on:
		if _pdf_timer != null:
			_pdf_timer.stop()
		_pdf_queue.clear()
		_pdf_tile_queue.clear()
		_make_queue.clear()
		_light_queue.clear()
		_update_process_state()
	elif visible and is_inside_tree() and not images.is_empty():
		_update_pdf_pages()


func cancel_all_active_inputs() -> void:
	if _stylus_touch_idx != -1:
		force_end_stuck_stylus()
	if _finger_drawing:
		if live != null or line_active or lasso_active or text_drag_active or screenshot_drag_active or vspace_active or live_erasing:
			_finish_finger_draw_at(cursor_pos)
		else:
			_finger_drawing = false
			_finger_draw_touch_idx = -1
	_cancel_live_drawing()
	_cancel_touch_hold()
	fingers.cancel()
	active_touches.clear()
	touch_last_seen.clear()
	_touch_gesture_start_pos.clear()
	_touch_gesture_max_fingers = 0
	_touch_gesture_moved = false
	_snap_modifier_touches.clear()
	_ignored_edge_touches.clear()
	single_touch_dragging = false
	touch_drag_selection = false
	touch_drag_handle = -1
	_finger_drawing = false
	_finger_erase_pending = false
	_finger_gesture_lock = false
	panning = false
	_stop_pan_inertia(true)
	_set_raw_input_active(false)


func recover_pdf_rendering_after_resume() -> void:
	if not is_inside_tree() or images.is_empty():
		return
	var p_mtx: Mutex = _pdf_state["mutex"]
	p_mtx.lock()
	_pdf_state["gen"] = int(_pdf_state["gen"]) + 1
	(_pdf_state["results"] as Array).clear()
	p_mtx.unlock()
	_pdf_inflight.clear()
	_pdf_tile_inflight.clear()
	_pdf_queue.clear()
	_pdf_tile_queue.clear()
	_forget_dark_jobs()
	var ph_tex := NoteImage.get_pdf_placeholder_texture()
	for img: NoteImage in images:
		if img.is_pdf_page and (img.texture == null or img.texture == ph_tex):
			img.pdf_tex_scale = 0.0
	if visible and not _background_throttled:
		_update_pdf_pages()
		var t := get_tree()
		if t != null:
			var timer := t.create_timer(0.45)
			timer.timeout.connect(func():
				if is_instance_valid(self) and is_inside_tree() and visible and not _background_throttled and not images.is_empty():
					_update_pdf_pages()
			)


func _find_pdf_page_range(y_min: float, y_max: float) -> Vector2i:
	var n := _cached_pdf_pages.size()
	if n == 0:
		return Vector2i(0, 0)
	if not _pdf_pages_y_sorted:
		return Vector2i(0, n)
	var l := 0
	var r := n
	var min_pos_y := y_min - _pdf_max_page_h
	while l < r:
		var m := (l + r) >> 1
		if _cached_pdf_pages[m].rect.position.y < min_pos_y:
			l = m + 1
		else:
			r = m
	var lo := l
	l = lo
	r = n
	while l < r:
		var m := (l + r) >> 1
		if _cached_pdf_pages[m].rect.position.y <= y_max:
			l = m + 1
		else:
			r = m
	return Vector2i(lo, l)


func _update_pdf_pages() -> void:
	if not visible or _background_throttled:
		_pdf_queue.clear()
		_pdf_tile_queue.clear()
		_make_queue.clear()
		_light_queue.clear()
		_update_process_state()
		return
	if _pdf_timer != null:
		_pdf_timer.wait_time = float(pdf_zoom_debounce_ms + 5) / 1000.0
	var now_ms := Time.get_ticks_msec()
	_last_pdf_update_msec = now_ms
	_ensure_render_batches()
	var view := _visible_world_rect()
	var c := view.get_center()
	var scroll_delta := c - _last_pdf_view_center
	_last_pdf_view_center = c
	var is_navigating := panning or not active_touches.is_empty() or _pan_inertia_active or (now_ms - _last_nav_msec < maxi(80, pdf_zoom_debounce_ms))
	var preload_n := clampi(pdf_preload_pages, 0, 4)
	var lookahead := Vector2.ZERO
	if preload_n > 0 and not (fast_nav_low_res and is_navigating):
		if _pan_inertia_active and _pan_vel_px.length_squared() > 100.0:
			lookahead = (_pan_vel_px / maxf(0.05, zoom)) * 0.35
		elif scroll_delta.length_squared() > 16.0:
			lookahead = scroll_delta * 2.5
		var max_la := maxf(view.size.x, view.size.y) * (0.45 * float(preload_n))
		if lookahead.length() > max_la:
			lookahead = lookahead.normalized() * max_la
	var margin := 0.0 if preload_n == 0 else minf(maxf(view.size.x, view.size.y) * (0.35 * float(preload_n)), 900.0 * float(preload_n))
	var near := view.grow(margin)
	if lookahead != Vector2.ZERO:
		near = near.merge(Rect2(view.position + lookahead, view.size).grow(margin * 0.5))
	var keep_mult := maxf(0.85, 0.55 + 0.45 * float(preload_n))
	var keep_rect := view.grow(maxf(view.size.x, view.size.y) * keep_mult)
	_dark_near = near
	_dark_far = keep_rect.grow(maxf(view.size.x, view.size.y) * 3.0)
	_held_until = 0
	_pdf_queue.clear()
	_pdf_tile_queue.clear()
	var vis_thumb_q: Array[NoteImage] = []
	var near_thumb_q: Array[NoteImage] = []
	var vis_hires_q: Array[NoteImage] = []
	var near_hires_q: Array[NoteImage] = []
	var vis_tile_q: Array[NoteImage] = []
	var warm_q: Array[NoteImage] = []
	var near_make_q: Array[NoteImage] = []
	var warm_make_q: Array[NoteImage] = []
	_make_queue.clear()
	_light_queue.clear()
	var fell_back := false
	var use_indexed := _pdf_pages_y_sorted and not _cached_pdf_pages.is_empty()
	var scan_list: Array[NoteImage] = []
	if use_indexed:
		var rng := _find_pdf_page_range(near.position.y, near.end.y)
		for idx in range(rng.x, rng.y):
			scan_list.append(_cached_pdf_pages[idx])
		if preload_n > 0:
			var w_lo := maxi(0, rng.x - preload_n * 2)
			var w_hi := mini(_cached_pdf_pages.size(), rng.y + preload_n * 3)
			for idx in range(w_lo, w_hi):
				var witem: NoteImage = _cached_pdf_pages[idx]
				if witem.is_pdf_page and not witem.rect.intersects(near):
					_warm_up(witem, warm_q, warm_make_q)
	else:
		for img_var in _cached_pdf_pages:
			scan_list.append(img_var)
	for item in scan_list:
		if not item.is_pdf_page or item.pdf_base_size == Vector2.ZERO:
			continue
		if item.rect.intersects(near):
			var on_screen := item.rect.intersects(view)
			if on_screen:
				item.pdf_last_used_msec = now_ms
			var twin := _has_twin(item)
			var unknown := not twin and _twin_unknown(item)
			if unknown:
				(_make_queue if on_screen else near_make_q).append(item)
			if not on_screen or not unknown:
				item.dark_since = 0
			var want := _wanted_pdf_scale(item, twin)
			if want <= 0.0:
				if item.pdf_tex_scale > 0.0 or item.pdf_tile_tex != null or item.dark_tex != null or item.dark_tile != null:
					_drop_light(item)
					item.clear_dark(false)
					item.pdf_mem_bytes = 0
					fell_back = true
			elif (_dark_thumb_of(item) if twin else item.pdf_thumb) == null:
				if on_screen:
					if not unknown or _light_needed(item, false):
						vis_thumb_q.append(item)
				elif not unknown:
					near_thumb_q.append(item)
			elif _pdf_scale_needs_update(item, want, twin) and (not unknown or on_screen and _light_needed(item, true)):
				if on_screen:
					vis_hires_q.append(item)
				else:
					near_hires_q.append(item)
			var tile_req := _wanted_pdf_tile(item, view) if on_screen else {}
			if tile_req.is_empty():
				# Zoomed out again: the sharp part stays until the whole page is there.
				if (item.pdf_tile_tex != null or item.dark_tile != null) and not (on_screen and _pdf_scale_needs_update(item, want, twin)):
					item.clear_pdf_tile()
					item.clear_dark_tile()
					_update_pdf_mem_bytes(item)
					if on_screen:
						fell_back = true
			elif _pdf_tile_needs_update(item, tile_req, twin) and (not unknown or _light_needed(item, true)):
				vis_tile_q.append(item)
			if not dark_mode and (item.dark_tex != null or item.dark_tile != null):
				# The dark pictures only stay for somebody who turns the light on and off without going anywhere.
				if want <= 0.0 or _pdf_scale_needs_update(item, want) or not tile_req.is_empty() and _pdf_tile_needs_update(item, tile_req, true):
					item.clear_dark(false)
					_update_pdf_mem_bytes(item)
			if twin and item.dark_tile != null and item.pdf_tile_tex != null and _pdf_tile_needs_update(item, tile_req):
				item.clear_pdf_tile()
				_update_pdf_mem_bytes(item)
			if on_screen and twin and _light_timer != null:
				_light_timer.start()
		elif preload_n > 0:
			_warm_up(item, warm_q, warm_make_q)
	if _evict_pdf_cache_if_needed(view, keep_rect):
		fell_back = true
	if fell_back and viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_flat_invalidate()
		_queue_base_layers_redraw()
	var target_c := c + lookahead * 0.5
	var sort_by_dist := func(a: NoteImage, b: NoteImage) -> bool:
		return a.rect.get_center().distance_squared_to(c) < b.rect.get_center().distance_squared_to(c)
	var sort_by_target := func(a: NoteImage, b: NoteImage) -> bool:
		return a.rect.get_center().distance_squared_to(target_c) < b.rect.get_center().distance_squared_to(target_c)
	vis_thumb_q.sort_custom(sort_by_dist)
	near_thumb_q.sort_custom(sort_by_target)
	vis_hires_q.sort_custom(sort_by_dist)
	near_hires_q.sort_custom(sort_by_target)
	warm_q.sort_custom(sort_by_target)
	_make_queue.sort_custom(sort_by_dist)
	near_make_q.sort_custom(sort_by_target)
	warm_make_q.sort_custom(sort_by_target)
	if not (fast_nav_low_res and is_navigating):
		_make_queue.append_array(near_make_q)
		_make_queue.append_array(warm_make_q)
	_pdf_queue.append_array(vis_thumb_q)
	if not (fast_nav_low_res and is_navigating):
		_pdf_queue.append_array(near_thumb_q)
		_pdf_queue.append_array(vis_hires_q)
		_pdf_tile_queue.append_array(vis_tile_q)
		if preload_n > 0:
			_pdf_queue.append_array(near_hires_q)
			var max_warm := preload_n * 6
			var warm_cap := mini(max_warm, warm_q.size())
			for wi in range(warm_cap):
				_pdf_queue.append(warm_q[wi])
	if is_navigating and _pdf_timer != null:
		_pdf_timer.start()
	_update_process_state()


# Pages a little further away get their small picture, dark ones their twin as well.
func _warm_up(item: NoteImage, small: Array[NoteImage], makes: Array[NoteImage]) -> void:
	if _twin_unknown(item):
		if not low_ram_mode and not low_end_shaders:
			makes.append(item)
	elif _has_twin(item):
		if _dark_thumb_of(item) == null and item.rect.intersects(_dark_far):
			small.append(item)
	elif item.pdf_thumb == null:
		small.append(item)


func _update_process_state() -> void:
	var p_mtx: Mutex = _pdf_state["mutex"]
	p_mtx.lock()
	var pdf_busy := (int(_pdf_state["active"]) > 0) or (not (_pdf_state["results"] as Array).is_empty())
	p_mtx.unlock()
	var i_mtx: Mutex = _img_state["mutex"]
	i_mtx.lock()
	var img_busy := (int(_img_state["active"]) > 0) or (not (_img_state["results"] as Array).is_empty())
	i_mtx.unlock()
	set_process(
		(not _pdf_queue.is_empty())
		or (not _pdf_tile_queue.is_empty())
		or (not _make_queue.is_empty())
		or (not _light_queue.is_empty())
		or pdf_busy
		or (not _img_load_queue.is_empty())
		or img_busy
		or _pan_inertia_active
		or (Time.get_ticks_msec() < _outline_jump_flash_until_msec)
	)


func _reset_pan_samples() -> void:
	_pan_samples.clear()
	_pan_last_sample_usec = Time.get_ticks_usec()
	_pan_axis_accum = Vector2.ZERO
	_pan_axis_unlocked_x = false


func _is_note_taller_than_wide() -> bool:
	if not _note_tall_dirty:
		return _cached_note_is_tall
	_note_tall_dirty = false
	var has_b := false
	var b := Rect2()
	for img in images:
		var ib := img.get_bounds()
		b = ib if not has_b else b.merge(ib)
		has_b = true
	for s in strokes:
		if s.bounds.size != Vector2.ZERO:
			b = s.bounds if not has_b else b.merge(s.bounds)
			has_b = true
	for txt in texts:
		var tb := txt.get_bounds()
		b = tb if not has_b else b.merge(tb)
		has_b = true
	_cached_note_is_tall = has_b and (b.size.y > b.size.x * 1.05)
	return _cached_note_is_tall


func _filter_pan_delta(delta_screen: Vector2) -> Vector2:
	if not vertical_scroll_lock_enabled or delta_screen == Vector2.ZERO or _turned != 0.0:
		return delta_screen
	if not _is_note_taller_than_wide():
		return delta_screen
	_pan_axis_accum += delta_screen
	if _pan_axis_unlocked_x:
		return delta_screen
	var thresh := tan(deg_to_rad(clampf(vertical_scroll_lock_angle, 5.0, 45.0)))
	var ax := absf(_pan_axis_accum.x)
	var ay := absf(_pan_axis_accum.y)
	if ax > 16.0 and ax > ay * thresh:
		_pan_axis_unlocked_x = true
		return delta_screen
	if absf(delta_screen.x) <= absf(delta_screen.y) * thresh or (ay >= 6.0 and ax <= ay * thresh):
		return Vector2(0.0, delta_screen.y)
	return delta_screen


func get_pdf_page_stats() -> Dictionary:
	_ensure_render_batches()
	var pdfs := _cached_pdf_pages
	if pdfs.is_empty():
		return {"count": 0, "current": 0, "pdf_path": ""}
	var view_center := origin + (view_px * 0.5) / maxf(0.01, zoom)
	var best_img: NoteImage = pdfs[0]
	var best_dist := INF
	if _pdf_pages_y_sorted:
		var rng := _find_pdf_page_range(view_center.y, view_center.y)
		var lo := maxi(0, rng.x - 4)
		var hi := mini(pdfs.size(), rng.y + 4)
		for i in range(lo, hi):
			var p: NoteImage = pdfs[i]
			var c := p.rect.get_center()
			var d := absf(c.y - view_center.y) + absf(c.x - view_center.x) * 0.35
			if d < best_dist:
				best_dist = d
				best_img = p
	else:
		for p: NoteImage in pdfs:
			var c := p.rect.get_center()
			var d := absf(c.y - view_center.y) + absf(c.x - view_center.x) * 0.35
			if d < best_dist:
				best_dist = d
				best_img = p
	if PageOrder.is_sheet(best_img):
		# An empty page that was put in: what counts is the PDF around it.
		var all := pages_in_order()
		var at := all.find(best_img)
		for d in range(1, all.size()):
			var o: NoteImage = all[at - d] if at - d >= 0 and not PageOrder.is_sheet(all[at - d]) else all[mini(at + d, all.size() - 1)]
			if not PageOrder.is_sheet(o):
				return {"count": pdfs.size(), "current": at + 1, "pdf_path": ProjectSettings.globalize_path(o.pdf_file() if o.pdf_global_path != "" else _get_note_base_dir() + "/" + o.rel_path), "index": o.pdf_page_index}
	var gp := ""
	if best_img.pdf_global_path != "":
		gp = ProjectSettings.globalize_path(best_img.pdf_file())
	elif best_img.rel_path != "":
		gp = ProjectSettings.globalize_path(_get_note_base_dir() + "/" + best_img.rel_path)
	return {"count": pdfs.size(), "current": page_no(best_img), "pdf_path": gp, "index": best_img.pdf_page_index}


func get_pdf_outline() -> Array:
	var st := get_pdf_page_stats()
	var gp: String = str(st.get("pdf_path", ""))
	if gp.is_empty():
		return []
	return PDFImporter.get_outline(gp)


## The page of a PDF, wherever it is in the note by now, or null
func page_of(path: String, index: int) -> NoteImage:
	for img in pages_in_order():
		if img.pdf_page_index == index and (img.pdf_file() == path or path == "" or img.pdf_global_path == "" and not PageOrder.is_sheet(img)):
			return img
	return null


func jump_to_pdf_page(page_num_1based: int) -> bool:
	var pdfs := pages_in_order()
	return not pdfs.is_empty() and jump_to_page(pdfs[clampi(page_num_1based - 1, 0, pdfs.size() - 1)])


func jump_to_page(target: NoteImage) -> bool:
	if target == null:
		return false
	var z := maxf(0.05, zoom)
	animate_view_to(Vector2(target.rect.get_center().x - (view_px.x * 0.5) / z, target.rect.position.y - 16.0 / z), zoom)
	_check_emit_pdf_view_changed()
	pdf_view_changed.emit()
	return true


func _check_emit_pdf_view_changed() -> void:
	var st := get_pdf_page_stats()
	var cnt: int = int(st["count"])
	var cur: int = int(st["current"])
	var co_idx := get_active_custom_outline_index() if not custom_outline.is_empty() else -1
	if cnt != _last_reported_pdf_count or cur != _last_reported_pdf_page or co_idx != _last_reported_custom_outline_idx:
		_last_reported_pdf_count = cnt
		_last_reported_pdf_page = cur
		_last_reported_custom_outline_idx = co_idx
		pdf_view_changed.emit()


func get_custom_outline() -> Array[Dictionary]:
	return custom_outline


func _serialize_custom_outline() -> Array:
	var out: Array = []
	for it in custom_outline:
		var d := {
			"title": str(it.get("title", "")),
			"cx": float(it.get("cx", 0.0)),
			"cy": float(it.get("cy", 0.0)),
			"top_y": float(it.get("top_y", 0.0)),
			"depth": clampi(int(it.get("depth", 0)), 0, 4)
		}
		var tb := str(it.get("thumb_b64", ""))
		if not tb.is_empty():
			d["thumb_b64"] = tb
		var col_hex := str(it.get("color", ""))
		if not col_hex.is_empty():
			d["color"] = col_hex
		var z_val := float(it.get("zoom", 0.0))
		if z_val > 0.0:
			d["zoom"] = z_val
		if it.has("show_thumb"):
			d["show_thumb"] = bool(it.get("show_thumb", true))
		var r_var: Variant = it.get("rect", null)
		if r_var is Array and (r_var as Array).size() == 4:
			d["rect"] = r_var
		out.append(d)
	return out


func _load_custom_outline(raw: Variant) -> void:
	custom_outline.clear()
	_custom_outline_ver = 0
	_last_reported_custom_outline_idx = -1
	if typeof(raw) != TYPE_ARRAY:
		return
	for it_var in (raw as Array):
		if typeof(it_var) != TYPE_DICTIONARY:
			continue
		var it: Dictionary = it_var
		var title := str(it.get("title", "")).strip_edges()
		var tb := str(it.get("thumb_b64", ""))
		if title.is_empty() and tb.is_empty():
			continue
		var entry := {
			"title": title if not title.is_empty() else "Note",
			"cx": float(it.get("cx", 0.0)),
			"cy": float(it.get("cy", 0.0)),
			"top_y": float(it.get("top_y", it.get("cy", 0.0))),
			"depth": clampi(int(it.get("depth", 0)), 0, 4)
		}
		if not tb.is_empty():
			entry["thumb_b64"] = tb
		var col_hex := str(it.get("color", ""))
		if not col_hex.is_empty():
			entry["color"] = col_hex
		var z_val := float(it.get("zoom", 0.0))
		if z_val > 0.0:
			entry["zoom"] = z_val
		if it.has("show_thumb"):
			entry["show_thumb"] = bool(it.get("show_thumb", true))
		var r_var: Variant = it.get("rect", null)
		if r_var is Array and (r_var as Array).size() == 4:
			entry["rect"] = [float(r_var[0]), float(r_var[1]), float(r_var[2]), float(r_var[3])]
		custom_outline.append(entry)
	_name_outline_from_ink()


func has_outline_addable_selection() -> bool:
	if _is_editing_text() and text_editor != null and text_editor.has_text_selection():
		return true
	return _has_selection()


func get_outline_selection_kind() -> String:
	if _is_editing_text() and text_editor != null and text_editor.has_text_selection():
		return "text"
	if not selected_texts.is_empty() and selected_strokes.is_empty():
		return "text"
	if not selected_strokes.is_empty():
		return "handwriting"
	if not selected_images.is_empty():
		return "image"
	return ""


func _notify_outline_selection_if_changed() -> void:
	var cur := has_outline_addable_selection()
	if cur != _last_reported_outline_sel:
		_last_reported_outline_sel = cur
		pdf_view_changed.emit()


func _render_strokes_outline_thumb_b64(src_strokes: Array[Stroke]) -> String:
	if src_strokes.is_empty():
		return ""
	var use_strokes: Array[Stroke] = []
	for s in src_strokes:
		if not s.is_highlighter and not s.points.is_empty():
			use_strokes.append(s)
	if use_strokes.is_empty():
		for s in src_strokes:
			if not s.points.is_empty():
				use_strokes.append(s)
	if use_strokes.is_empty():
		return ""
	var has_b := false
	var wb := Rect2()
	for s in use_strokes:
		var sb := s.bounds
		if sb.size == Vector2.ZERO and not s.points.is_empty():
			sb = Rect2(s.points[0], Vector2(1.0, 1.0))
			for pt in s.points:
				sb = sb.expand(pt)
		if not has_b:
			wb = sb
			has_b = true
		else:
			wb = wb.merge(sb)
	if not has_b or wb.size.x < 0.01 and wb.size.y < 0.01:
		return ""
	var pad := 4.0
	var target_h := 52.0
	var max_w := 340.0
	var inner_h := target_h - pad * 2.0
	var src_w := maxf(4.0, wb.size.x)
	var src_h := maxf(4.0, wb.size.y)
	var scale := inner_h / src_h
	var draw_w := src_w * scale
	if draw_w > max_w - pad * 2.0:
		scale = (max_w - pad * 2.0) / src_w
		draw_w = src_w * scale
	var draw_h := src_h * scale
	var img_w := clampi(int(ceilf(draw_w + pad * 2.0)), 28, int(max_w))
	var img_h := int(target_h)
	var off_x := pad
	var off_y := (float(img_h) - draw_h) * 0.5
	var img := Image.create(img_w, img_h, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 1.0, 1.0, 0.0))
	for s in use_strokes:
		var pts := s.points
		var ws := s.widths
		var n := pts.size()
		if n == 0:
			continue
		var def_w := 2.2
		if n == 1:
			var p := Vector2((pts[0].x - wb.position.x) * scale + off_x, (pts[0].y - wb.position.y) * scale + off_y)
			var r := clampf((ws[0] if ws.size() > 0 else def_w) * scale * 0.5, 1.0, 4.0)
			_raster_thumb_capsule(img, img_w, img_h, p, p, r)
			continue
		for k in range(n - 1):
			var p0 := Vector2((pts[k].x - wb.position.x) * scale + off_x, (pts[k].y - wb.position.y) * scale + off_y)
			var p1 := Vector2((pts[k + 1].x - wb.position.x) * scale + off_x, (pts[k + 1].y - wb.position.y) * scale + off_y)
			var w0 := ws[k] if k < ws.size() else def_w
			var w1 := ws[k + 1] if (k + 1) < ws.size() else w0
			var r := clampf((w0 + w1) * 0.25 * scale, 1.0, 4.0)
			_raster_thumb_capsule(img, img_w, img_h, p0, p1, r)
	var png := img.save_png_to_buffer()
	if png.is_empty():
		return ""
	return Marshalls.raw_to_base64(png)


func _raster_thumb_capsule(img: Image, w: int, h: int, a: Vector2, b: Vector2, radius: float) -> void:
	var pad_r := radius + 1.2
	var x0 := clampi(int(floorf(minf(a.x, b.x) - pad_r)), 0, w - 1)
	var x1 := clampi(int(ceilf(maxf(a.x, b.x) + pad_r)), 0, w - 1)
	var y0 := clampi(int(floorf(minf(a.y, b.y) - pad_r)), 0, h - 1)
	var y1 := clampi(int(ceilf(maxf(a.y, b.y) + pad_r)), 0, h - 1)
	var ab := b - a
	var ab_len2 := ab.length_squared()
	for py in range(y0, y1 + 1):
		var cy := float(py) + 0.5
		for px in range(x0, x1 + 1):
			var cx := float(px) + 0.5
			var dist: float
			if ab_len2 <= 0.0001:
				dist = Vector2(cx - a.x, cy - a.y).length()
			else:
				var t := clampf(((cx - a.x) * ab.x + (cy - a.y) * ab.y) / ab_len2, 0.0, 1.0)
				var qx := a.x + ab.x * t
				var qy := a.y + ab.y * t
				dist = Vector2(cx - qx, cy - qy).length()
			var cov := clampf(radius + 0.65 - dist, 0.0, 1.0)
			if cov > 0.001:
				var prev := img.get_pixel(px, py)
				if cov > prev.a:
					img.set_pixel(px, py, Color(1.0, 1.0, 1.0, cov))


const CUSTOM_OUTLINE_TOP_FRAC := 0.25


func add_selection_to_custom_outline(depth: int = 0, color_hex: String = "") -> int:
	if not has_outline_addable_selection():
		return -1
	var title := ""
	var thumb_b64 := ""
	var target_rect := Rect2()
	if _is_editing_text() and text_editor != null and text_editor.has_text_selection():
		var r := text_editor.get_selection_range()
		var sub := editing_text.readable(r.x, maxi(r.x, r.y)).strip_edges().replace("\r", " ").replace("\n", " ")
		if sub.length() > 80:
			sub = sub.substr(0, 77) + "..."
		title = sub if not sub.is_empty() else ("Section %d" % (custom_outline.size() + 1))
		target_rect = editing_text.get_bounds()
	elif not selected_texts.is_empty() and selected_strokes.is_empty():
		var raw_t := selected_texts[0].readable(0, selected_texts[0].text.length()).strip_edges()
		var first_ln := raw_t.split("\n")[0].strip_edges() if not raw_t.is_empty() else ""
		if first_ln.length() > 80:
			first_ln = first_ln.substr(0, 77) + "..."
		title = first_ln if not first_ln.is_empty() else ("Section %d" % (custom_outline.size() + 1))
		target_rect = selection_rect if selection_rect.size != Vector2.ZERO else selected_texts[0].get_bounds()
	elif not selected_strokes.is_empty():
		thumb_b64 = _render_strokes_outline_thumb_b64(selected_strokes)
		if not selected_texts.is_empty():
			var raw_t := selected_texts[0].text.strip_edges()
			var first_ln := raw_t.split("\n")[0].strip_edges() if not raw_t.is_empty() else ""
			if first_ln.length() > 80:
				first_ln = first_ln.substr(0, 77) + "..."
			title = first_ln
		if title.is_empty():
			title = "Note %d" % (custom_outline.size() + 1)
		target_rect = selection_rect
	elif not selected_images.is_empty():
		title = "Image %d" % (custom_outline.size() + 1)
		target_rect = selection_rect if selection_rect.size != Vector2.ZERO else selected_images[0].get_bounds()
	var z := maxf(0.05, zoom)
	var vw := view_px.x if view_px.x > 1.0 else 1280.0
	var vh := view_px.y if view_px.y > 1.0 else 800.0
	var cx := target_rect.get_center().x if target_rect.size != Vector2.ZERO else (origin.x + (vw * 0.5) / z)
	var cy := target_rect.get_center().y if target_rect.size != Vector2.ZERO else (origin.y + (vh * 0.5) / z)
	var top_y := target_rect.position.y if target_rect.size != Vector2.ZERO else (origin.y + (vh * CUSTOM_OUTLINE_TOP_FRAC) / z)
	var entry := {
		"title": title,
		"cx": cx,
		"cy": cy,
		"top_y": top_y,
		"depth": clampi(depth, 0, 4),
		"zoom": zoom
	}
	if not color_hex.is_empty():
		entry["color"] = color_hex
	if not thumb_b64.is_empty():
		entry["thumb_b64"] = thumb_b64
		entry["show_thumb"] = true
	if target_rect.size != Vector2.ZERO:
		entry["rect"] = [target_rect.position.x, target_rect.position.y, target_rect.size.x, target_rect.size.y]
	var slot := _outline_slot_for(top_y)
	var ins_idx: int = slot["at"]
	entry["depth"] = clampi(maxi(depth, int(slot["depth"])), 0, 4)
	custom_outline.insert(ins_idx, entry)
	_custom_outline_ver += 1
	mark_content_dirty()
	_last_reported_custom_outline_idx = -1
	pdf_view_changed.emit()
	_read_outline_entry(entry, selected_strokes)
	return ins_idx


# A new entry goes where its spot is on the page, as a sibling of the one before it. Lists the
# user ordered differently keep their order; there it is added at the end.
func _outline_slot_for(top_y: float) -> Dictionary:
	var at := custom_outline.size()
	var last := -INF
	for i in custom_outline.size():
		var y := float(custom_outline[i].get("top_y", 0.0))
		if y < last - 0.5:
			return {"at": custom_outline.size(), "depth": 0}
		last = y
		if y > top_y + 0.5 and at == custom_outline.size():
			at = i
	return {"at": at, "depth": int(custom_outline[at - 1].get("depth", 0)) if at > 0 else 0}


func add_outline_entry_here(entry_title := "") -> int:
	var z := maxf(0.05, zoom)
	var slot := _outline_slot_for(origin.y + (view_px.y * CUSTOM_OUTLINE_TOP_FRAC) / z)
	return add_custom_outline_entry(entry_title, slot["depth"], slot["at"])


## Moves an entry with everything below it in the hierarchy to `to` (an index in the list
## without the moved block) and shifts the whole block to a new depth.
func move_custom_outline_block(from: int, count: int, to: int, depth_delta: int) -> void:
	if from < 0 or from + count > custom_outline.size():
		return
	var block := custom_outline.slice(from, from + count)
	var rest := custom_outline.slice(0, from) + custom_outline.slice(from + count)
	for e in block:
		e["depth"] = clampi(int(e.get("depth", 0)) + depth_delta, 0, 4)
	to = clampi(to, 0, rest.size())
	var next: Array[Dictionary] = []
	next.assign(rest.slice(0, to) + block + rest.slice(to))
	_replace_custom_outline(next)


func _replace_custom_outline(next: Array[Dictionary]) -> void:
	custom_outline = next
	_custom_outline_ver += 1
	mark_content_dirty()
	_last_reported_custom_outline_idx = -1
	pdf_view_changed.emit()


## For undo: the list as it is now, to be handed back to restore_custom_outline().
func copy_custom_outline() -> Array[Dictionary]:
	return custom_outline.duplicate(true)


func restore_custom_outline(copy: Array[Dictionary]) -> void:
	_replace_custom_outline(copy)


func add_custom_outline_entry(title: String = "", depth: int = 0, at_idx: int = -1, color_hex: String = "") -> int:
	var clean := title.strip_edges()
	if clean.is_empty():
		clean = "Section %d" % (custom_outline.size() + 1)
	var z := maxf(0.05, zoom)
	var vw := view_px.x if view_px.x > 1.0 else 1280.0
	var vh := view_px.y if view_px.y > 1.0 else 800.0
	var entry := {
		"title": clean,
		"cx": origin.x + (vw * 0.5) / z,
		"cy": origin.y + (vh * 0.5) / z,
		"top_y": origin.y + (vh * CUSTOM_OUTLINE_TOP_FRAC) / z,
		"depth": clampi(depth, 0, 4),
		"zoom": zoom
	}
	if not color_hex.is_empty():
		entry["color"] = color_hex
	var ins_idx := custom_outline.size()
	if at_idx >= 0 and at_idx < custom_outline.size():
		custom_outline.insert(at_idx, entry)
		ins_idx = at_idx
	else:
		custom_outline.append(entry)
	_custom_outline_ver += 1
	mark_content_dirty()
	_last_reported_custom_outline_idx = -1
	pdf_view_changed.emit()
	return ins_idx


func remove_custom_outline_entry(idx: int) -> void:
	if idx < 0 or idx >= custom_outline.size():
		return
	custom_outline.remove_at(idx)
	_custom_outline_ver += 1
	mark_content_dirty()
	_last_reported_custom_outline_idx = -1
	pdf_view_changed.emit()


func rename_custom_outline_entry(idx: int, new_title: String, clear_thumb: bool = false) -> void:
	if idx < 0 or idx >= custom_outline.size():
		return
	var clean := new_title.strip_edges()
	if clean.is_empty():
		return
	custom_outline[idx]["title"] = clean
	if clear_thumb:
		custom_outline[idx].erase("thumb_b64")
		custom_outline[idx].erase("show_thumb")
	elif custom_outline[idx].has("thumb_b64"):
		custom_outline[idx]["show_thumb"] = false
	_custom_outline_ver += 1
	mark_content_dirty()
	pdf_view_changed.emit()


func set_custom_outline_color(idx: int, color_hex: String) -> void:
	if idx < 0 or idx >= custom_outline.size():
		return
	if color_hex.is_empty():
		custom_outline[idx].erase("color")
	else:
		custom_outline[idx]["color"] = color_hex
	_custom_outline_ver += 1
	mark_content_dirty()
	pdf_view_changed.emit()


func toggle_custom_outline_thumb(idx: int) -> void:
	if idx < 0 or idx >= custom_outline.size():
		return
	if str(custom_outline[idx].get("thumb_b64", "")).is_empty():
		return
	custom_outline[idx]["show_thumb"] = not bool(custom_outline[idx].get("show_thumb", true))
	if not custom_outline[idx]["show_thumb"]:
		var area := _outline_area(custom_outline[idx])
		_read_outline_entry(custom_outline[idx], strokes.filter(func(s: Stroke) -> bool: return area.has_point(s.bounds.get_center())))
	_custom_outline_ver += 1
	mark_content_dirty()
	pdf_view_changed.emit()


func duplicate_custom_outline_entry(idx: int) -> int:
	if idx < 0 or idx >= custom_outline.size():
		return -1
	var copy_d: Dictionary = custom_outline[idx].duplicate(true)
	copy_d["title"] = str(copy_d.get("title", "Section")) + " Copy"
	var ins := idx + 1
	custom_outline.insert(ins, copy_d)
	_custom_outline_ver += 1
	mark_content_dirty()
	_last_reported_custom_outline_idx = -1
	pdf_view_changed.emit()
	return ins


func reorder_custom_outline_entry(from_idx: int, to_idx: int) -> int:
	if from_idx < 0 or from_idx >= custom_outline.size():
		return from_idx
	var dst := clampi(to_idx, 0, custom_outline.size())
	if dst == from_idx or dst == from_idx + 1:
		return from_idx
	var item: Dictionary = custom_outline[from_idx]
	custom_outline.remove_at(from_idx)
	if dst > from_idx:
		dst -= 1
	dst = clampi(dst, 0, custom_outline.size())
	custom_outline.insert(dst, item)
	_custom_outline_ver += 1
	mark_content_dirty()
	_last_reported_custom_outline_idx = -1
	pdf_view_changed.emit()
	return dst


func sort_custom_outline_by_position() -> void:
	if custom_outline.size() < 2:
		return
	var indexed: Array[Dictionary] = []
	for i in range(custom_outline.size()):
		indexed.append({"i": i, "y": float(custom_outline[i].get("top_y", custom_outline[i].get("cy", 0.0))), "d": custom_outline[i]})
	indexed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ya := float(a["y"])
		var yb := float(b["y"])
		if absf(ya - yb) > 0.5:
			return ya < yb
		return int(a["i"]) < int(b["i"])
	)
	var next_arr: Array[Dictionary] = []
	for x in indexed:
		next_arr.append(x["d"])
	custom_outline = next_arr
	_custom_outline_ver += 1
	mark_content_dirty()
	_last_reported_custom_outline_idx = -1
	pdf_view_changed.emit()


func clear_custom_outline() -> void:
	if custom_outline.is_empty():
		return
	custom_outline.clear()
	_custom_outline_ver += 1
	mark_content_dirty()
	_last_reported_custom_outline_idx = -1
	pdf_view_changed.emit()


func get_pdf_page_at_world_y(world_y: float) -> int:
	var src: Array = _cached_pdf_pages if not _cached_pdf_pages.is_empty() else images
	if src.is_empty():
		return 0
	var best_page := 0
	var best_dist := INF
	for img_var in src:
		var img: NoteImage = img_var
		if not img.is_pdf_document_page():
			continue
		var r := img.get_bounds()
		if world_y >= r.position.y - 20.0 and world_y <= r.end.y + 20.0:
			return page_no(img)
		var dist := minf(absf(world_y - r.position.y), absf(world_y - r.end.y))
		if dist < best_dist:
			best_dist = dist
			best_page = page_no(img)
	return best_page


func move_custom_outline_entry(idx: int, delta: int) -> int:
	if idx < 0 or idx >= custom_outline.size() or delta == 0:
		return idx
	var dst := clampi(idx + delta, 0, custom_outline.size() - 1)
	if dst == idx:
		return idx
	var item: Dictionary = custom_outline[idx]
	custom_outline.remove_at(idx)
	custom_outline.insert(dst, item)
	_custom_outline_ver += 1
	mark_content_dirty()
	_last_reported_custom_outline_idx = -1
	pdf_view_changed.emit()
	return dst


func indent_custom_outline_entry(idx: int, delta: int) -> void:
	if idx < 0 or idx >= custom_outline.size() or delta == 0:
		return
	var cur_d := int(custom_outline[idx].get("depth", 0))
	var next_d := clampi(cur_d + delta, 0, 4)
	if next_d == cur_d:
		return
	custom_outline[idx]["depth"] = next_d
	_custom_outline_ver += 1
	mark_content_dirty()
	pdf_view_changed.emit()


func update_custom_outline_entry_pos(idx: int) -> void:
	if idx < 0 or idx >= custom_outline.size():
		return
	var z := maxf(0.05, zoom)
	var vw := view_px.x if view_px.x > 1.0 else 1280.0
	var vh := view_px.y if view_px.y > 1.0 else 800.0
	if has_outline_addable_selection():
		var target_rect := Rect2()
		if _is_editing_text() and text_editor != null and text_editor.has_text_selection():
			target_rect = editing_text.get_bounds()
		elif not selected_texts.is_empty() and selected_strokes.is_empty():
			target_rect = selection_rect if selection_rect.size != Vector2.ZERO else selected_texts[0].get_bounds()
		elif not selected_strokes.is_empty():
			target_rect = selection_rect
			var tb := _render_strokes_outline_thumb_b64(selected_strokes)
			if not tb.is_empty():
				custom_outline[idx]["thumb_b64"] = tb
				custom_outline[idx]["show_thumb"] = true
		elif not selected_images.is_empty():
			target_rect = selection_rect if selection_rect.size != Vector2.ZERO else selected_images[0].get_bounds()
		if target_rect.size != Vector2.ZERO:
			custom_outline[idx]["cx"] = target_rect.get_center().x
			custom_outline[idx]["cy"] = target_rect.get_center().y
			custom_outline[idx]["top_y"] = target_rect.position.y
			custom_outline[idx]["rect"] = [target_rect.position.x, target_rect.position.y, target_rect.size.x, target_rect.size.y]
		else:
			custom_outline[idx]["cx"] = origin.x + (vw * 0.5) / z
			custom_outline[idx]["cy"] = origin.y + (vh * 0.5) / z
			custom_outline[idx]["top_y"] = origin.y + (vh * CUSTOM_OUTLINE_TOP_FRAC) / z
	else:
		custom_outline[idx]["cx"] = origin.x + (vw * 0.5) / z
		custom_outline[idx]["cy"] = origin.y + (vh * 0.5) / z
		custom_outline[idx]["top_y"] = origin.y + (vh * CUSTOM_OUTLINE_TOP_FRAC) / z
	custom_outline[idx]["zoom"] = zoom
	_custom_outline_ver += 1
	mark_content_dirty()
	_last_reported_custom_outline_idx = -1
	pdf_view_changed.emit()


func jump_to_custom_outline_entry(idx: int) -> bool:
	if idx < 0 or idx >= custom_outline.size():
		return false
	var it: Dictionary = custom_outline[idx]
	var z := maxf(0.05, zoom)
	var vw := view_px.x if view_px.x > 1.0 else 1280.0
	var vh := view_px.y if view_px.y > 1.0 else 800.0
	var cx := float(it.get("cx", 0.0))
	var top_y := float(it.get("top_y", it.get("cy", 0.0)))
	var r_var: Variant = it.get("rect", null)
	if r_var is Array and (r_var as Array).size() == 4:
		_outline_jump_flash_rect = Rect2(float(r_var[0]), float(r_var[1]), float(r_var[2]), float(r_var[3]))
	else:
		_outline_jump_flash_rect = Rect2(cx - 80.0 / z, top_y, 160.0 / z, 40.0 / z)
	_outline_jump_flash_until_msec = Time.get_ticks_msec() + 1000
	animate_view_to(Vector2(cx - (vw * 0.5) / z, top_y - (vh * CUSTOM_OUTLINE_TOP_FRAC) / z), zoom)
	_update_process_state()
	_last_reported_custom_outline_idx = idx
	_check_emit_pdf_view_changed()
	pdf_view_changed.emit()
	return true


func get_active_custom_outline_index() -> int:
	if custom_outline.is_empty():
		return -1
	var z := maxf(0.05, zoom)
	var vh := view_px.y if view_px.y > 1.0 else 800.0
	var ref_y := origin.y + (vh * 0.30) / z
	var tol := 40.0 / z
	var best_above := -1
	var best_above_y := -INF
	var best_near := 0
	var best_near_dist := INF
	for i in range(custom_outline.size()):
		var ty := float(custom_outline[i].get("top_y", custom_outline[i].get("cy", 0.0)))
		var d := absf(ty - ref_y)
		if d < best_near_dist:
			best_near_dist = d
			best_near = i
		if ty <= ref_y + tol and ty >= best_above_y:
			best_above_y = ty
			best_above = i
	return best_above if best_above != -1 else best_near


func _record_pan_sample(origin_delta_screen_px: Vector2) -> void:
	var now := Time.get_ticks_usec()
	var prev_t := _pan_last_sample_usec if _pan_last_sample_usec > 0 else (now - 16000)
	_pan_last_sample_usec = now
	_pan_samples.append({"t": now, "prev_t": prev_t, "dp": origin_delta_screen_px})
	while not _pan_samples.is_empty() and (now - int(_pan_samples[0]["t"]) > PAN_VEL_WINDOW_USEC or _pan_samples.size() > 24):
		_pan_samples.remove_at(0)


const Motion := preload("res://motion.gd")
var _cam_tween: Tween = null
var MENU_BTN := Vector2(42, 42) if UiIcons.touch_ui() else Vector2(32, 30)


# Glides the view to a new place. Any touch, scroll or zoom takes over at once, and on a
# device that already struggles with panning the view simply jumps.
func animate_view_to(new_origin: Vector2, new_zoom: float) -> void:
	_stop_pan_inertia(true)
	var mid0 := origin + view_px * 0.5 / zoom
	var mid1 := new_origin + view_px * 0.5 / new_zoom
	var z0 := zoom
	var far := mid0.distance_to(mid1) * minf(z0, new_zoom) > view_px.length() * 6.0
	if not Motion.enabled or _nav_is_slow or far or not is_visible_in_tree() or view_px.x < 2.0:
		origin = new_origin
		zoom = new_zoom
		_refresh()
		return
	_cam_tween = create_tween().set_speed_scale(Motion.speed)
	_cam_tween.tween_method(func(t: float):
		zoom = z0 * pow(new_zoom / z0, t)
		# Moves on screen at an even pace even while the zoom changes.
		var k := t if is_equal_approx(z0, new_zoom) else (1.0 / z0 - 1.0 / zoom) / (1.0 / z0 - 1.0 / new_zoom)
		origin = mid0.lerp(mid1, k) - view_px * 0.5 / zoom
		_refresh_navigation()
	, 0.0, 1.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_callback(func():
		origin = new_origin
		zoom = new_zoom
		_refresh()
	)


func _stop_pan_inertia(clear_samples: bool = true) -> void:
	if _cam_tween != null:
		_cam_tween.kill()
		_cam_tween = null
	_pan_inertia_active = false
	_pan_vel_px = Vector2.ZERO
	if clear_samples:
		_reset_pan_samples()
	_update_process_state()


func _launch_pan_inertia() -> void:
	if not pan_inertia_enabled or _pan_samples.is_empty():
		_reset_pan_samples()
		return
	var now := Time.get_ticks_usec()
	var last_t := int(_pan_samples[-1]["t"])
	if now - last_t > PAN_PAUSE_CUTOFF_USEC:
		_reset_pan_samples()
		return
	while not _pan_samples.is_empty() and (now - int(_pan_samples[0]["t"]) > PAN_VEL_WINDOW_USEC):
		_pan_samples.remove_at(0)
	if _pan_samples.is_empty():
		_reset_pan_samples()
		return
	var first_t := int(_pan_samples[0]["t"])
	var span_start := maxi(int(_pan_samples[0]["prev_t"]), first_t - 20000)
	var span_sec := maxf(0.012, float(now - span_start) / 1000000.0)
	var total_dp := Vector2.ZERO
	for s in _pan_samples:
		total_dp += s["dp"] as Vector2
	var vel := total_dp / span_sec
	var speed := vel.length()
	if speed > Tuning.glide_max:
		vel = vel * (Tuning.glide_max / speed)
		speed = Tuning.glide_max
	_reset_pan_samples()
	if speed >= Tuning.glide_start:
		_pan_vel_px = vel
		_pan_inertia_active = true
		_update_process_state()


func _process(delta: float) -> void:
	if _pan_inertia_active:
		if panning or not active_touches.is_empty() or _stylus_touch_idx != -1 or not pan_inertia_enabled:
			_stop_pan_inertia()
		else:
			var dt := clampf(delta, 0.0001, 0.05)
			var k := maxf(0.5, pan_inertia_decay)
			var factor := exp(-k * dt)
			var step_px := _pan_vel_px * ((1.0 - factor) / k)
			origin += step_px / zoom
			_pan_vel_px *= factor
			_refresh_navigation()
			if _pan_vel_px.length() < PAN_INERTIA_STOP_PX:
				_stop_pan_inertia()

	if _outline_jump_flash_until_msec > 0:
		if Time.get_ticks_msec() < _outline_jump_flash_until_msec:
			if overlay != null:
				overlay.queue_redraw()
		else:
			_outline_jump_flash_until_msec = 0
			if overlay != null:
				overlay.queue_redraw()
			_update_process_state()

	_reap_async_asset_tasks()
	if _held_until > 0 and Time.get_ticks_msec() >= _held_until:
		_update_pdf_pages()
	var uploaded_any := false

	# 1. Drain completed PDF renders (up to 4 thumbs OR at most 1 hi-res page/tile per frame)
	var pdf_done: Array[Dictionary] = []
	var p_mtx: Mutex = _pdf_state["mutex"]
	p_mtx.lock()
	var p_res_arr: Array = _pdf_state["results"]
	var took_hires := false
	var took_thumbs := 0
	var ri := 0
	while ri < p_res_arr.size():
		var cand_res: Dictionary = p_res_arr[ri]
		var is_thumb_cand: bool = cand_res.get("small", false)
		if is_thumb_cand:
			if took_thumbs < 4:
				pdf_done.append(cand_res)
				p_res_arr.remove_at(ri)
				took_thumbs += 1
				continue
		else:
			if not took_hires:
				pdf_done.append(cand_res)
				p_res_arr.remove_at(ri)
				took_hires = true
				continue
		ri += 1
	var cur_pdf_gen := int(_pdf_state["gen"])
	var active_pdf_w := int(_pdf_state["active"])
	p_mtx.unlock()

	var view := _visible_world_rect()
	var is_navigating := panning or not active_touches.is_empty() or _pan_inertia_active or (Time.get_ticks_msec() - _last_nav_msec < 80)

	var now_upload_ms := Time.get_ticks_msec()
	for res in pdf_done:
		var item: NoteImage = res["item"]
		var res_kind := str(res.get("kind", "page"))
		if res.has("dark"):
			if int(res["gen"]) == cur_pdf_gen and _take_dark(res, item, view):
				uploaded_any = true
			continue
		if res_kind == "tile":
			_pdf_tile_inflight.erase(item)
			if int(res["gen"]) != cur_pdf_gen or not images.has(item):
				continue
			var cur_req := _wanted_pdf_tile(item, view)
			if cur_req.is_empty():
				continue
			var tile_tex: ImageTexture = res.get("tex")
			if tile_tex != null:
				item.pdf_tile_tex = tile_tex
				item.pdf_tile_uv_rect = res["uv_rect"]
				item.pdf_tile_scale = float(res["scale"])
				item.pdf_last_used_msec = now_upload_ms
				_update_pdf_mem_bytes(item)
				uploaded_any = true
			elif not _has_pdf_tiles(item):
				_update_pdf_pages.call_deferred()    # then the whole page, as large as it goes
				continue
			if _pdf_tile_needs_update(item, cur_req) and not _pdf_tile_queue.has(item) and not _has_twin(item):
				_pdf_tile_queue.append(item)
			continue
		if _pdf_inflight.get(item) == res["scale"]:
			_pdf_inflight.erase(item)
		if int(res["gen"]) != cur_pdf_gen or not images.has(item):
			continue
		var dark_small: Texture2D = res.get("dark_thumb")
		if dark_small != null and int(res["stamp"]) == _dark_stamp and (item.dark_stamp != _dark_stamp or item.dark_thumb == null):
			if item.dark_stamp != _dark_stamp:
				item.clear_dark()
			item.dark_stamp = _dark_stamp
			item.dark_thumb = dark_small
			uploaded_any = true
		var tex: ImageTexture = res.get("tex")
		if tex != null:
			var rscale := float(res["scale"])
			var is_thumb_res: bool = res["small"]
			if not is_thumb_res or item.pdf_tex_scale <= 0.0 or item.texture == null or item.texture == NoteImage.get_pdf_placeholder_texture():
				item.texture = tex
				item.pdf_tex_scale = 0.0 if is_thumb_res else rscale
				item.pdf_last_used_msec = now_upload_ms
				_update_pdf_mem_bytes(item)
			if is_thumb_res and item.pdf_thumb != tex:
				if item.texture == item.pdf_thumb:
					item.texture = tex
				item.pdf_thumb = tex
			if item.pdf_tile_tex != null and _wanted_pdf_tile(item, view).is_empty():
				item.clear_pdf_tile()
			if view.intersects(item.rect) and not _has_twin(item) and not _twin_unknown(item):
				var cur_want := _wanted_pdf_scale(item)
				if cur_want > 0.0 and _pdf_scale_needs_update(item, cur_want) and not _pdf_queue.has(item):
					_pdf_queue.append(item)
				var cur_treq := _wanted_pdf_tile(item, view)
				if not cur_treq.is_empty() and _pdf_tile_needs_update(item, cur_treq) and not _pdf_tile_queue.has(item):
					_pdf_tile_queue.append(item)
			uploaded_any = true

	# 2. Drain completed deferred non-PDF images (up to 3 per frame)
	var img_done: Array[Dictionary] = []
	var i_mtx: Mutex = _img_state["mutex"]
	i_mtx.lock()
	var i_res_arr: Array = _img_state["results"]
	var take_img := mini(3, i_res_arr.size())
	for _i in range(take_img):
		img_done.append(i_res_arr.pop_front())
	var cur_img_gen := int(_img_state["gen"])
	var active_img_w := int(_img_state["active"])
	i_mtx.unlock()

	for res in img_done:
		var item: NoteImage = res["item"]
		if int(res["gen"]) != cur_img_gen or not images.has(item):
			continue
		var im = res.get("img", null)
		if im is Image and not (im as Image).is_empty():
			item.texture = NoteImage.make_mipmapped_texture(item.cropped(im as Image))
			uploaded_any = true
		else:
			if item.texture == null:
				item.texture = NoteImage.get_pdf_placeholder_texture()
			push_warning("Image asset failed to load (kept in note to prevent data loss): %s" % item.rel_path)

	if uploaded_any:
		var ev_preload_n := clampi(pdf_preload_pages, 0, 4)
		var ev_keep := view.grow(maxf(view.size.x, view.size.y) * maxf(0.85, 0.55 + 0.45 * float(ev_preload_n)))
		_evict_pdf_cache_if_needed(view, ev_keep)
		if viewport != null:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			_flat_invalidate()
			_queue_base_layers_redraw()

	# 3. The sharp parts of pages that are too large as a whole come first, then whole pages. All on worker threads.
	var max_pdf_w := 1 if _background_throttled else clampi(pdf_worker_threads, 1, MAX_PDF_WORKERS)
	var later: Array[NoteImage] = []
	while active_pdf_w < max_pdf_w and not _pdf_tile_queue.is_empty():
		var tcand: NoteImage = _pdf_tile_queue.pop_front()
		var t_dark := _has_twin(tcand)
		if not images.has(tcand) or (_dark_tile_inflight if t_dark else _pdf_tile_inflight).has(tcand):
			continue
		var treq := _wanted_pdf_tile(tcand, view)
		if treq.is_empty() or not _pdf_tile_needs_update(tcand, treq, t_dark):
			continue
		var t_have := maxf(_dark_scale_of(tcand) if t_dark else tcand.pdf_tex_scale, PDFImporter.THUMB_SCALE)
		if (tcand.dark_tile if t_dark else tcand.pdf_tile_tex) != null:
			t_have = tcand.dark_tile_scale if t_dark else tcand.pdf_tile_scale
		if _pdf_can_wait(tcand, t_have) or is_navigating and active_pdf_w > (_making.size() if t_dark else 0):
			later.append(tcand)
			continue
		if t_dark:
			_send_dark_tile(tcand, treq)
			active_pdf_w += 1
			continue
		_send_light_tile(tcand, treq)
		active_pdf_w += 1
	_pdf_tile_queue.append_array(later)
	active_pdf_w = _send_makes(active_pdf_w, max_pdf_w, view, is_navigating)
	var deferred_hires: Array[NoteImage] = []
	if active_pdf_w < max_pdf_w and _pdf_queue.size() > 1:
		# What can be seen first
		var seen: Array[NoteImage] = []
		var ahead: Array[NoteImage] = []
		for q in _pdf_queue:
			(seen if view.intersects(q.rect) else ahead).append(q)
		_pdf_queue = seen + ahead
	while active_pdf_w < max_pdf_w and not _pdf_queue.is_empty():
		var cand: NoteImage = _pdf_queue.pop_front()
		var twin := _has_twin(cand)
		if not images.has(cand) or (_dark_inflight if twin else _pdf_inflight).has(cand):
			continue
		var want := _wanted_pdf_scale(cand, twin)
		if (_dark_thumb_of(cand) if twin else cand.pdf_thumb) == null:
			want = PDFImporter.THUMB_SCALE    # shows something right away; the sharp one comes next
			if active_pdf_w > 0 and active_pdf_w >= max_pdf_w - 1 and not view.intersects(cand.rect):
				deferred_hires.append(cand)
				continue
		elif not _pdf_scale_needs_update(cand, want, twin) or want <= 0.0:
			continue
		elif _pdf_can_wait(cand, maxf(_dark_scale_of(cand) if twin else cand.pdf_tex_scale, PDFImporter.THUMB_SCALE)) or is_navigating and active_pdf_w > (_making.size() if twin else 0):
			deferred_hires.append(cand)
			continue
		elif active_pdf_w > 0 and not view.intersects(cand.rect):
			deferred_hires.append(cand)    # pages ahead one by one, so that they are never in the way
			continue
		if twin:
			_send_dark_page(cand, want)
			active_pdf_w += 1
			continue
		_send_light_page(cand, want)
		active_pdf_w += 1
	if not deferred_hires.is_empty():
		_pdf_queue.append_array(deferred_hires)
	# At rest, dark pages get their light picture too.
	if active_pdf_w == 0 and not is_navigating and _pdf_queue.is_empty() and _pdf_tile_queue.is_empty() and _make_queue.is_empty() and not _light_queue.is_empty():
		_send_light_too(_light_queue.pop_front(), view)

	# 4. Dispatch deferred off-screen image loads (prioritize newly visible ones)
	while active_img_w < MAX_IMG_WORKERS and not _img_load_queue.is_empty():
		var pick_i := 0
		for ji in range(_img_load_queue.size()):
			var jitem: NoteImage = _img_load_queue[ji]["item"]
			if view.intersects(jitem.get_bounds()):
				pick_i = ji
				break
		var ijob: Dictionary = _img_load_queue[pick_i]
		_img_load_queue.remove_at(pick_i)
		var iitem: NoteImage = ijob["item"]
		var ipath := str(ijob["path"])
		if not images.has(iitem):
			continue
		i_mtx.lock()
		_img_state["active"] = int(_img_state["active"]) + 1
		active_img_w = int(_img_state["active"])
		var ig_id := int(_img_state["gen"])
		i_mtx.unlock()
		var ist := _img_state
		var itid := WorkerThreadPool.add_task(func():
			var imtx: Mutex = ist["mutex"]
			var loaded: Image = null
			imtx.lock()
			var live_igen := int(ist["gen"])
			imtx.unlock()
			if ig_id == live_igen:
				loaded = Image.load_from_file(ipath)
				if loaded != null and not loaded.is_empty():
					if not loaded.is_compressed() and not loaded.has_mipmaps():
						loaded.generate_mipmaps()
			imtx.lock()
			if ig_id == int(ist["gen"]):
				(ist["results"] as Array).append({
					"item": iitem,
					"img": loaded,
					"gen": ig_id
				})
			ist["active"] = maxi(0, int(ist["active"]) - 1)
			imtx.unlock()
		)
		_img_task_ids.append(itid)

	_update_process_state()
		
# ---------------------------------------------------------------- Coordinates & Helper

# ---------------------------------------------------------------- Turning the page

## The page can lie at an angle. Everything the canvas works with stays upright: places "on the screen" are
## places on a picture that is large enough to fill the window at any angle and gets turned as a whole.
## Input is turned back where it comes in (_as_view), menus are placed with to_glass().
var _turner: Control
var _turned := 0.0
var _view := Vector2.ZERO
var can_turn := false                    # two fingers may turn the page
var view_px: Vector2:                    # the size of that picture
	get:
		return size if _turned == 0.0 else _view
signal turned_changed(angle: float)
var _turn_timer: Timer
var _glass_at := {}                      # finger: where it really is
var _pinch_angle := 0.0
var _pinch_turn := 0.0
var _pinch_world := Vector2.ZERO
var _pinch_turns := false
const TURN_FROM := 0.14                  # this far two fingers have to turn before the page follows


func turned() -> float:
	return _turned


## From a place in the canvas to one on the upright picture.
func to_view(p: Vector2) -> Vector2:
	return p if _turned == 0.0 else (p - size * 0.5).rotated(-_turned) + _view * 0.5


## And back.
func to_glass(p: Vector2) -> Vector2:
	return p if _turned == 0.0 else (p - _view * 0.5).rotated(_turned) + size * 0.5


func glass_global(p: Vector2) -> Vector2:
	return global_position + to_glass(p)


func from_global(p: Vector2) -> Vector2:
	return to_view(p - global_position)


## The upright box around something on the picture.
func glass_rect(r: Rect2) -> Rect2:
	if _turned == 0.0:
		return r
	var out := Rect2(to_glass(r.position), Vector2.ZERO)
	for p: Vector2 in [r.end, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y)]:
		out = out.expand(to_glass(p))
	return out


func _as_view(event: InputEvent) -> InputEvent:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_glass_at[event.index] = event.position
	if _turned == 0.0:
		return event
	var out := event.xformed_by(Transform2D(-_turned, Vector2.ZERO) * Transform2D(0.0, -size * 0.5))
	if "position" in out:
		out.position += _view * 0.5
	if "tilt" in out:
		out.tilt = event.tilt.rotated(-_turned)
	if out is InputEventPanGesture:
		out.delta = event.delta.rotated(-_turned)
	return out


# keep_mid: the middle of the window stays where it is. busy: in the middle of a turn, with room for any angle, so
# that the pictures don't need a new size each time.
func _set_view_turn(angle: float, busy: bool) -> void:
	var mid := origin + view_px * 0.5 / zoom
	var was := view_px
	angle = wrapf(angle, -PI, PI)
	_turned = 0.0 if absf(angle) < 0.001 else angle
	if _turned == 0.0:
		_turner.pivot_offset = Vector2.ZERO
		_turner.rotation = 0.0
		_turner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		var c := absf(cos(_turned))
		var s := absf(sin(_turned))
		_view = (Vector2.ONE * size.length()).ceil() if busy else Vector2(size.x * c + size.y * s, size.x * s + size.y * c).ceil()
		# On whole pixels, so that a page that stands on its side or its head stays sharp
		_view += Vector2(fposmod(_view.x - size.x, 2.0), fposmod(_view.y - size.y, 2.0)) if not busy else Vector2.ZERO
		_turner.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		_turner.size = _view
		_turner.position = (size - _view) * 0.5
		_turner.pivot_offset = _view * 0.5
		_turner.rotation = _turned
	origin = mid - view_px * 0.5 / zoom
	if view_px != was:
		_flat_invalidate()
		_commit_viewport_resize()
	elif not busy:
		_align_to_pixels()
	var slanted := absf(_turned - roundf(_turned / (PI * 0.5)) * PI * 0.5) > 0.001
	for n: CanvasItem in [shown, _flat_shown]:
		if n != null:
			n.material = _light_img_mat if slanted else null


# The pictures of the canvas have to lie exactly on the pixels of the screen, or everything on them gets blurry. With an
# interface scale of 125 %, for one, the canvas itself starts and ends in the middle of a pixel.
func _align_to_pixels() -> void:
	if _turner == null or viewport == null or _live_resizing or _tab_hibernated or not is_inside_tree() or viewport.size.x <= 2:
		return
	var quarter := roundi(_turned / (PI * 0.5))
	if absf(_turned - quarter * PI * 0.5) > 0.001:
		return
	var win := get_window()
	var by := win.content_scale_factor if win != null else 1.0
	var px := Vector2(viewport.size) / clampf(canvas_render_scale, 0.5, 1.0) / by
	if (px - view_px).abs().x * by > 1.5 or (px - view_px).abs().y * by > 1.5:
		return    # still on its way to a new size
	var at := Vector2.ZERO if quarter == 0 else (size - (px if quarter % 2 == 0 else Vector2(px.y, px.x))) * 0.5
	var there := (_drawn_at() + at) * by
	var shift := at + (there.round() - there) / by
	if quarter == 0:
		if not _turner.size.is_equal_approx(px):
			_turner.set_anchors_preset(Control.PRESET_FULL_RECT)
			_turner.offset_left = 0.0
			_turner.offset_top = 0.0
			_turner.offset_right = px.x - size.x
			_turner.offset_bottom = px.y - size.y
	else:
		_turner.size = px
		_turner.pivot_offset = px * 0.5
		_turner.position = shift + ((px if quarter % 2 == 0 else Vector2(px.y, px.x)) - px) * 0.5
	# Controls get drawn at whole numbers, before the interface scale. This needs parts of them.
	var to := Transform2D(_turner.rotation, Vector2.ZERO).translated_local(-px * 0.5).translated(shift + (px if quarter % 2 == 0 else Vector2(px.y, px.x)) * 0.5)
	RenderingServer.canvas_item_set_transform(_turner.get_canvas_item(), to)


# Where the canvas really gets drawn: every control on the way to it is moved to a whole number.
func _drawn_at() -> Vector2:
	var at := Vector2.ZERO
	var n: Node = self
	while n is Control:
		at += ((n as Control).position + Vector2(0.5, 0.5)).floor() if n.get_viewport().gui_snap_controls_to_pixels else (n as Control).position
		n = n.get_parent()
	return at


## Turns the page to an angle around a place in the canvas. The usual directions catch it.
func turn_to(angle: float, at := Vector2.INF, catch := 0.06) -> void:
	if at == Vector2.INF:
		at = size * 0.5
	var stays := to_world(to_view(at))
	var straight := snappedf(angle, PI * 0.5)
	if absf(angle - straight) < catch:
		if absf(angle_difference(_turned, straight)) > 0.001:
			Motion.buzz(8)
		angle = straight
	_set_view_turn(angle, true)
	origin += stays - to_world(to_view(at))
	_after_turn()


func _after_turn() -> void:
	if _turn_timer == null:
		_turn_timer = Timer.new()
		_turn_timer.one_shot = true
		_turn_timer.wait_time = 0.3
		_turn_timer.timeout.connect(func():
			if _turned != 0.0:
				_set_view_turn(_turned, false)
				_refresh()
				_update_selection_menu()
		)
		add_child(_turn_timer)
	_turn_timer.start()
	_refresh_navigation()
	if _is_editing_text():
		_sync_text_editor_layout()
		_update_text_format_menu()
	_update_selection_menu()
	overlay.queue_redraw()
	turned_changed.emit(_turned)


func straighten() -> void:
	if _turned != 0.0:
		_set_view_turn(0.0, false)
		turned_changed.emit(0.0)


func zoom_to(z: float, at: Vector2) -> void:
	_stop_pan_inertia(true)
	var stays := to_world(at)
	zoom = clampf(z, Tuning.zoom_min, Tuning.zoom_max)
	origin += stays - to_world(at)
	_refresh_navigation()


## Glides to an angle.
func animate_turn(angle: float) -> void:
	if not Motion.enabled:
		turn_to(angle)
		return
	var from := _turned
	var by := angle_difference(from, angle)
	var t := create_tween()
	t.tween_method(func(k: float): turn_to(from + by * k, Vector2.INF, 0.0), 0.0, 1.0, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


# The place that will be kept when the page lies straight again, as after opening the note anew
func _straight_origin() -> Vector2:
	return origin if _turned == 0.0 else origin + (_view - size) * 0.5 / zoom


func to_world(p: Vector2) -> Vector2:
	return p / zoom + origin


func to_screen(p: Vector2) -> Vector2:
	return (p - origin) * zoom


func _pinched(from: float, by: float) -> float:
	if Tuning.zoom_lock > 0.5:
		return from
	var z := clampf(from * pow(by, Tuning.pinch_gain), minf(Tuning.zoom_min, from), maxf(minf(30.0, Tuning.zoom_max), from))
	return 1.0 if absf(log(z)) < Tuning.zoom_catch else z


func _zoom_at(screen_p: Vector2, factor: float) -> void:
	_stop_pan_inertia(true)
	var before := to_world(screen_p)
	zoom = clampf(zoom * factor, minf(Tuning.zoom_min, zoom), maxf(Tuning.zoom_max, zoom))
	origin = before - screen_p / zoom
	_refresh_navigation()


# How wide the line should be right now. A size that follows an input is part of it.
func _target_width() -> float:
	if aids.special == "laser":
		return float(aids.value("laser_size")) / zoom
	var w := _pressed_width()
	if live == null or _links.is_empty():
		return w
	w *= _linked("pen_size", 1.0)
	_wide_now = w / maxf(0.01, live.full_width())
	return w


func _pressed_width() -> float:
	if current_tool == Tool.HIGHLIGHTER:
		if not use_pressure or not pen_stroke or not _stylus_has_pressure:
			return highlighter_size
		return highlighter_size * lerpf(min_pressure_scale, 1.0, clampf(pressure, 0.0, 1.0))
	if not pen_stroke:
		return brush_size
	return PenDynamics.compute_width(
		brush_size,
		width_dynamics_mode,
		_linked("pen_press", width_dynamics_strength),
		_linked("pen_least", min_pressure_scale),
		use_pressure,
		pressure,
		_stylus_has_pressure,
		_stroke_speed_px,
		_stroke_angle,
		_stroke_tilt,
		_linked("pen_nib", nib_angle_deg),
		_stroke_curvature,
		_stroke_accel_px,
		_stroke_distance_px,
		_stroke_roll,
		_stroke_has_roll,
		width_mix
	)


# Settings of the pen that follow an input: setting -> [[input, amount, bend, curve], ...]
var _links := {}
var _links_look := {}                    # the look they come from
var _links_wait := false                 # what counts for the whole stroke isn't settled yet
var _wide_now := 1.0
var _link_seed := 0
var _at_start := {}                      # the same, as they were when the stroke began


func _linked(k: String, v: float) -> float:
	return InkBrush.pushed(k, v, _links[k], _drive) if _links.has(k) else v


# A setting that stays the same for the whole stroke.
func _fixed(k: String, v: float) -> float:
	return v * float(_at_start.get(k, 1.0))


# What an input says right now, 0 to 1.
func _drive(what: String) -> float:
	if InkBrush.INPUTS[what][2]:
		var got: float = _sense_now.get(what, -1.0)
		return got if got >= 0.0 else _sensed(what)
	var full := maxf(0.01, brush_size if live == null else live.full_width())
	return InkBrush.outer_input(what, _links_look, _stroke_distance_px / maxf(zoom, 0.001) / full, _stroke_angle, live_tip, _wide_now, _link_seed)


# Takes over what the inputs say for the settings that can't change on the way. The first moments of a
# stroke are too light and slow to tell, so it is done again a little later.
func _settle_links(first: bool) -> void:
	_at_start.clear()
	for k: String in _links:
		if k in InkBrush.AT_START and k in InkBrush.OF_PEN:
			_at_start[k] = InkBrush.pushed(k, 1.0, _links[k], _drive)
	live.dash_scale = _fixed("pen_dash", dash_length_scale)
	live.gap_scale = _fixed("pen_gap", dash_gap_scale)
	if live.fill_alpha > 0.0:
		live.fill_alpha = _fixed("pen_fill", fill_opacity)
	if first or _joined != null:
		return
	var look := InkBrush.for_stroke(_links_look, _drive)
	if look != live.look and live.look != {}:
		live.look = _with_near(look) if int(look.get("body", 0)) == InkBrush.Body.SKETCH and look.has("web_all") else look
		live._lv = null
		live._dirty = true


func _update_stroke_kinematics(raw_screen: Vector2, tilt_vec: Vector2) -> void:
	var now := Time.get_ticks_usec()
	var dt := clampf(float(now - _last_motion_usec) / 1_000_000.0, 0.0, 0.1)
	_last_motion_usec = now
	var dvec := raw_screen - _last_motion_screen
	var dist := dvec.length()
	# Several samples often arrive at once, with no time between them. Measured one by one
	# that would be a wild mix of standing still and racing, so speed is taken over a stretch.
	_kin_dist += dist if dist > 1.5 else 0.0
	_kin_dt += dt
	if _kin_dt >= 0.012:
		var prev_speed := _stroke_speed_px
		var k := 1.0 - exp(-_kin_dt / 0.045)
		_stroke_speed_px = lerpf(_stroke_speed_px, _kin_dist / _kin_dt, k)
		var inst_accel := clampf((_stroke_speed_px - prev_speed) / _kin_dt, -12000.0, 12000.0)
		_stroke_accel_px = lerpf(_stroke_accel_px, inst_accel, k)
		_kin_dist = 0.0
		_kin_dt = 0.0
	_stroke_distance_px += dist
	if dist > 1.5:
		var ang := dvec.angle()
		if not _stroke_has_angle:
			_stroke_angle = ang
			_stroke_has_angle = true
			_stroke_curvature = lerpf(_stroke_curvature, 0.0, 0.15)
		else:
			var d_ang := absf(angle_difference(_stroke_angle, ang))
			var inst_curv := clampf(d_ang / maxf(dist, 1.5), 0.0, 0.25)
			_stroke_curvature = lerpf(_stroke_curvature, inst_curv, 0.30)
			_stroke_angle = lerp_angle(_stroke_angle, ang, 0.35)
		_last_motion_screen = raw_screen
	else:
		_stroke_curvature = lerpf(_stroke_curvature, 0.0, 0.15)
	var eff_tilt := tilt_vec
	if eff_tilt == Vector2.ZERO and IOSBridge.pencil_active and IOSBridge.pencil_tilt != Vector2.ZERO:
		eff_tilt = IOSBridge.pencil_tilt.rotated(-_turned)
	if eff_tilt != Vector2.ZERO:
		_stroke_tilt = _stroke_tilt.lerp(eff_tilt, 0.4) if _stroke_tilt != Vector2.ZERO else eff_tilt
	if IOSBridge.pencil_active and IOSBridge.pencil_has_roll:
		_stroke_roll = lerp_angle(_stroke_roll, IOSBridge.pencil_roll - _turned, 0.45) if _stroke_has_roll else IOSBridge.pencil_roll - _turned
		_stroke_has_roll = true
	var unsure := _aim_new
	_note_hold(eff_tilt, _stroke_roll, _stroke_has_roll, 0.3)
	if unsure and not _aim_new and live != null:
		# The first points were made before one knew how the pen is held.
		for k: String in ["aim", "barrel"]:
			if _raw_sense.has(k):
				var v := clampi(roundi(_sensed(k) * 255.0), 0, 255)
				for rows: Dictionary in [_raw_sense, live.sense]:
					var row: PackedByteArray = rows[k]
					row.fill(v)
					rows[k] = row
				_sense_now[k] = v / 255.0
				live._lv = null
				live._dirty = true
	if live != null:
		if _sense_now.has("mix_r"):
			_pick_up_color(to_world(raw_screen))
		for k: String in _sense_now:
			var x := _sensed(k)
			if k.begins_with("mix"):
				_sense_now[k] = x
				continue
			var was: float = _sense_now[k]
			_sense_now[k] = x if was < 0.0 or k in ["aim", "barrel"] or k in ["lean", "roll"] and absf(x - was) > 0.5 else lerpf(was, x, 0.35)
	if live != null and not _links_look.is_empty():
		if _links_wait and _raw_p.size() >= 5:
			_links_wait = false
			_settle_links(false)
		if _links.has("pen_smooth"):
			filter.configure(smoothing_algorithm, _linked("pen_smooth", smoothing))
	if live != null and live.tone_kind != 0:
		var p_tone := pressure if (_stylus_has_pressure and use_pressure) else 0.6
		var want := PenDynamics.ink_tone(ink_effect, ink_strength, p_tone, _stroke_speed_px, _stroke_angle, _stroke_tilt, _stroke_distance_px, ink_length)
		var by_length := ink_effect in [PenDynamics.Ink.ALONG, PenDynamics.Ink.RIPPLE, PenDynamics.Ink.RAINBOW, PenDynamics.Ink.MARBLED]
		_tone = want if by_length else lerpf(_tone, want, 0.3)


# Where the pen leans and how far it is turned, for tips that turn with it. Held almost upright, there
# is no telling where it leans, so it keeps the last direction.
var _aim := InkBrush.USUAL_LEAN
var _barrel := 0.0
var _aim_new := false


func _note_hold(tilt: Vector2, roll: float, has_roll: bool, quick: float) -> void:
	var sure := smoothstep(0.06, 0.3, tilt.length())
	if sure > 0.0:
		# A new line begins with the pen as it is held right then.
		_aim = tilt.angle() if _aim_new and sure > 0.5 else lerp_angle(_aim, tilt.angle(), quick * sure)
		_aim_new = false
	# Pencils that can't tell how far they are turned use the way they lean.
	_barrel = roll if has_roll else angle_difference(InkBrush.USUAL_LEAN, _aim)


# What an input for brushes says right now, 0 to 1.
func _sensed(what: String) -> float:
	match what:
		"pressure":
			return clampf(pressure, 0.0, 1.0) if _stylus_has_pressure and use_pressure else 0.6
		"speed":
			return PenDynamics.pen_speed(_stroke_speed_px)
		"tilt":
			return PenDynamics.pen_tilt(_stroke_tilt.length())
		"lean":
			return fposmod(_stroke_tilt.angle() / TAU, 1.0) if _stroke_tilt.length() > 0.02 else 0.0
		"roll":
			return fposmod(_stroke_roll / TAU, 1.0)
		"aim":
			return fposmod(_aim / TAU, 1.0) * 256.0 / 255.0
		"barrel":
			return fposmod(_barrel / TAU, 1.0) * 256.0 / 255.0
		"bend":
			return clampf(_stroke_curvature / 0.06, 0.0, 1.0)
		"time":
			return clampf((Time.get_ticks_msec() - _stroke_began) / 3000.0, 0.0, 1.0)
		"mix_r":
			return _on_brush.r
		"mix_g":
			return _on_brush.g
		"mix_b":
			return _on_brush.b
		"mix_a":
			return _on_brush.a * _wash_a
		"mix2_r":
			return _on_brush2.r
		"mix2_g":
			return _on_brush2.g
		"mix2_b":
			return _on_brush2.b
		"mix2_a":
			return _on_brush2.a * _wash_a
	return 0.5


# What a brush that takes color along carries, and the ink it can cross.
var _on_brush := Color.BLACK              # on its left side
var _on_brush2 := Color.BLACK             # on its right side
var _on_brush_at := Vector2.INF
var _under_brush: Array[Stroke] = []
var _near_brush: Array[Stroke] = []      # those of them in _near_rect
var _near_rect := Rect2()
var wet_time := 1.0                       # how long watercolor stays wet, compared to what its brush says
var watch_dry := true                     # watercolor dries on screen after the pen is lifted
var _wet: Array[Stroke] = []              # strokes that may still be wet
var _wash_jobs := {}                      # task -> [wash, its brush once it is ready]
var rewet := Rewet.new(self)
var _joined: Stroke = null                # the wash that the stroke being drawn ran into
var _wash_a := 1.0                        # how much ink it brings, compared to that wash
var _last_done: Stroke = null             # what the pen drew last
var _dry_from := -1
var _held_layer: Node2D = null
var _press_top := 0.0                     # the most pressure of this stroke so far
var _brush_way := 0.0                     # how far it came in this stroke
var _dirty_look := 0                      # the pen that _on_brush was picked up with


# ---- Wet watercolor

# For every move of the pen, the finger or the mouse: what it does to watercolor at the tip.
func _meet_wet() -> void:
	if rewet.on:
		rewet.step(live_tip, _target_width() * 0.42, _raw_p.size())
		var lift := rewet.to_hide()
		if not lift.is_empty():
			_lift_out(lift)
	elif _joined == null and (not _wet.is_empty() or live.look.has("rewet")):
		_look_for_wash(live_tip, _target_width() * 0.42)


# Whether what is being drawn touches a wash that is still wet. If so, it becomes part of it.
func _look_for_wash(p: Vector2, r: float) -> void:
	if _joined != null or _wet.is_empty() or live == null or not live.can_flow() or not aids.matrices().is_empty() or aids.special != "" or _batches_dirty:
		return
	var now := Time.get_ticks_msec()
	for i in range(_wet.size() - 1, -1, -1):
		var s := _wet[i]
		if s.wet_until < now or _find_stroke(s) < 0:
			s.wet_brush = null
			_wet.remove_at(i)
			continue
		var size_of := s.full_width() / maxf(live.full_width(), 0.01)
		if size_of > 0.35 and size_of < 5.0 and s.can_flow() and _in_scope(s, false) and s.comes_near(p, r):
			_join_wash(s)
			return
	if not live.look.has("rewet"):
		return
	# A wet brush with its own color runs into dried paint as well.
	for s in _under_brush:
		var size_of := s.full_width() / maxf(live.full_width(), 0.01)
		if size_of > 0.35 and size_of < 5.0 and s.can_flow() and _in_scope(s, false) and s.points.size() < Rewet.MOST_POINTS and s.comes_near(p, r):
			_join_wash(s)
			return


func _join_wash(s: Stroke) -> void:
	if s.wet_brush == null or s.wet_brush.fed != s.points.size():
		s.wet_brush = s.brush_so_far()
		s.wet_brush.fed = s.points.size()
	if s.wet_brush.paint == null or not s.wet_brush.paint.field:
		return
	_joined = s
	var ink := maxf(InkBrush.value(s.look, "opacity"), InkBrush.value(live.look, "opacity"))
	var water_only := InkBrush.value(pen_look, "paint") <= 0.0 and InkBrush.value(pen_look, "pick") > 0.0
	_wash_a = InkBrush.value(live.look, "opacity") / ink * (0.22 if water_only else 1.0)
	if InkBrush.value(pen_look, "pick") <= 0.0:
		_on_brush = Color(live.color, 1.0)
		_on_brush2 = _on_brush
		_under_brush.assign([s])
		_near_rect = Rect2()
	var look := s.look.duplicate(true)
	look["opacity"] = ink
	if not look.has("pick"):
		look["pick"] = 0.05
	look.erase("paint")
	live.look = look
	live.look_full = s.full_width()
	live.look_seed = s.look_seed
	live.wash = s.wet_brush
	live.wash_ink = ink
	for k: String in Stroke.MIX:
		var x := clampi(roundi(_sensed(k) * 255.0), 0, 255)
		if not _raw_sense.has(k):
			var row := PackedByteArray()
			row.resize(_raw_p.size())
			row.fill(x)
			_raw_sense[k] = row
			var there := PackedByteArray()
			there.resize(live.points.size())
			there.fill(x)
			live.sense[k] = there
			_sense_now[k] = x / 255.0
		elif k.ends_with("_a"):
			for row: PackedByteArray in [_raw_sense[k], live.sense[k]]:
				for i in row.size():
					row[i] = roundi(row[i] * _wash_a)
	live._lv = null
	live._dirty = true
	_lift_out([s])


# These are drawn with the stroke of the pen from now on, not with the page.
func _lift_out(list: Array) -> void:
	var again := false
	for s: Stroke in list:
		_set_hidden(s, true)
		if _held.has(s):
			s.later = []
			_held.erase(s)
		else:
			again = true
	if again:
		_redraw_ink_picture()


# Water went over some washes: each is replaced by what became of it. One step to undo.
func _wash_over(s: Stroke) -> int:
	var ops := []
	var mask := 4
	var done := rewet.finish(s)
	_last_done = null
	for e: Array in done:
		var old: Stroke = e[0]
		var all: Stroke = e[1]
		var si := strokes.size()
		var oi := draw_order.size()
		if old != null:
			_set_hidden(old, false)
			si = _find_stroke(old)
			oi = _find_in_order(old)
			if si < 0 or oi < 0:
				continue
			old.wet_until = 0
			_wet.erase(old)
		var was: Array = [old] if old != null else []
		ops.append({"k": "s", "old": was, "new": [all], "i": si, "o": oi})
		mask |= _swap_strokes(was, [all], si, oi)
	if ops.is_empty():
		_sync_live_ink_viewport()
		return 0
	undo_stack.append({"type": "ops", "ops": ops})
	redo_stack.clear()
	for op: Dictionary in ops:
		var all: Stroke = op["new"][0]
		if _last_done != null and not _hold_stroke(_last_done, 4):
			_refresh_erase_mask(4, _last_done.bounds)
		_last_done = all
		_keep_wet(all)
	return mask


func _set_hidden(s: Stroke, on: bool) -> void:
	s.hidden = on
	if _stack.on():
		_stack.touch(item_layer_id(s))
		_stack.soon()
	if _stroke_to_chunk.has(s):
		var ch: Dictionary = _stroke_to_chunk[s]
		_touch_chunk(ch)
		if not on:
			# While everything in it was hidden, it had no place on the page.
			ch["bounds"] = (ch["bounds"] as Rect2).merge(s.bounds) if (ch["bounds"] as Rect2).has_area() else s.bounds
			_grow_ink_block(ch)


# The stroke was given up: the wash is itself again.
func _leave_wash() -> void:
	if _joined != null:
		_set_hidden(_joined, false)
		_joined = null
		_wash_a = 1.0
		_redraw_ink_picture()


# Puts the wash with the new stroke in the place of the old one.
func _flow_together(s: Stroke) -> int:
	var old := _joined
	_joined = null
	_wash_a = 1.0
	_set_hidden(old, false)
	var all := old.with_wash(s)
	all.later = s.later if not s.later.is_empty() else s.live_draw_list().duplicate()
	var si := _find_stroke(old)
	var oi := _find_in_order(old)
	if si < 0 or oi < 0:
		return 4
	undo_stack.append({"type": "ops", "ops": [{"k": "s", "old": [old], "new": [all], "i": si, "o": oi}]})
	redo_stack.clear()
	var mask := _swap_strokes([old], [all], si, oi)
	old.wet_until = 0
	_wet.erase(old)
	_last_done = all
	return mask


# From now on others can run into it.
func _keep_wet(s: Stroke) -> void:
	if wet_time <= 0.0 or s == null or not s.can_flow() or s.points.size() > 6000:
		return
	s.wet_until = Time.get_ticks_msec() + int(InkBrush.value(s.look, "stay") * 1000.0 * wet_time)
	_wet.append(s)
	if _wet.size() > 12:
		_wet[0].wet_brush = null
		_wet.remove_at(0)
	# Its brush is made ready to go on while nothing else happens.
	var n := s.points.size()
	var c := s.render_clone()
	c._stale = false
	var got := []
	var tid := WorkerThreadPool.add_task(func() -> void:
		var b := c.brush_so_far()
		b.fed = n
		got.append(b)
		_wash_ready.call_deferred()
	, false, "wash")
	_wash_jobs[tid] = [s, got]


# all: also those still being worked on, before everything is closed.
func _wash_ready(all := false) -> void:
	for tid: int in _wash_jobs.keys():
		var job: Array = _wash_jobs[tid]
		if all or not job[1].is_empty():
			WorkerThreadPool.wait_for_task_completion(tid)
			_wash_jobs.erase(tid)
			if not job[1].is_empty() and not all:
				_take_wet_brush(job[0], job[1][0])


func _take_wet_brush(s: Stroke, b: RefCounted) -> void:
	if s.wet_brush == null and s.points.size() == b.fed and _wet.has(s):
		s.wet_brush = b




func _start_drying() -> void:
	var runs := _dry_from >= 0
	_dry_from = Time.get_ticks_msec()
	Paint.dry_to(1.0)
	if not runs:
		get_tree().process_frame.connect(_dry_some, CONNECT_ONE_SHOT)


func _dry_some() -> void:
	if _held.is_empty() or not is_inside_tree():
		_dry_from = -1
		Paint.dry_to(0.0)
		return
	var t := clampf((Time.get_ticks_msec() - _dry_from) / Tuning.dry_ms, 0.0, 1.0)
	Paint.dry_to(1.0 - t * t * (3.0 - 2.0 * t))
	if _live_mode == 2 and not _tab_hibernated:
		live_ink_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if t < 1.0:
		get_tree().process_frame.connect(_dry_some, CONNECT_ONE_SHOT)
	else:
		_dry_from = -1


func _load_brush(own: Color, paint: float) -> void:
	var fresh := Color(own, 1.0 if paint > 0.0 else 0.0)
	var keep := InkBrush.value(pen_look, "keep") * 0.6
	if keep > 0.0 and paint > 0.0 and _dirty_look == pen_look.hash():
		_on_brush = Color(InkBrush.mix_paint(fresh, _on_brush, keep * _on_brush.a), 1.0)
		_on_brush2 = Color(InkBrush.mix_paint(fresh, _on_brush2, keep * _on_brush2.a), 1.0)
	else:
		_on_brush = fresh
		_on_brush2 = fresh
	_dirty_look = pen_look.hash() if keep > 0.0 else 0
	_brush_way = 0.0
	_press_top = 0.0
	_on_brush_at = Vector2.INF
	_under_brush.clear()
	_near_rect = Rect2()
	var view := _visible_world_rect().grow(brush_size)
	# Oil paint takes along other wet paint, but no dry ink or pencil. Blenders take everything.
	var add := func(s: Stroke) -> void:
		if not s.is_highlighter and view.intersects(s.bounds) and (paint < 0.9 or s.look.has("pick") or s.look.has("relief")):
			_under_brush.append(s)
	if _batches_dirty:
		for i in range(strokes.size() - 1, -1, -1):
			add.call(strokes[i])
		return
	# The page is already sorted into parts, so the size of the note doesn't matter.
	var seen := _stack.seen_lists()
	seen.reverse()
	for parts: Array in seen:
		for i in range(parts.size() - 1, -1, -1):
			var part: Dictionary = parts[i]
			if part["kind"] == "dynamic_stroke":
				add.call(part["stroke"])
			elif part["kind"] == "mesh" and view.intersects(part["bounds"]):
				var list: Array = part["strokes"]
				for k in range(list.size() - 1, -1, -1):
					add.call(list[k])


# The brush moved on: it takes some of the ink below it and gives away some of what it had.
func _pick_up_color(p: Vector2) -> void:
	var look := pen_look
	var pick := _linked("pick", InkBrush.value(look, "pick"))
	var paint := _linked("paint", InkBrush.value(look, "paint"))
	var far := maxf(0.5, _linked("drag", InkBrush.value(look, "drag")) * brush_size)
	if _joined != null and pick <= 0.0:
		# A wet brush always takes a little of the wash along.
		pick = 0.3
		paint = 1.0
		far = brush_size * 4.0
	var way := 0.0 if _on_brush_at == Vector2.INF else p.distance_to(_on_brush_at)
	var first := _on_brush_at == Vector2.INF
	if not first and way < (0.3 if fine_pick else maxf(0.3, brush_size * 0.12)):
		return
	var dir := Vector2.RIGHT if first else (p - _on_brush_at) / way
	_on_brush_at = p
	var t := 1.0 - exp(-way * 3.0 / far)
	if first and paint <= 0.0:
		t = 1.0
	_brush_way += way
	if paint > 0.0:
		# Paint that ran out, or a light touch: the brush only mixes what is there.
		var blend := _linked("blend", InkBrush.value(look, "blend"))
		if blend > 0.0:
			# Paint first, then ease off to blend: what counts is how much lighter it got since.
			_press_top = maxf(_press_top, pressure if _stylus_has_pressure else 0.6)
			var soft := blend * (1.0 - smoothstep(0.35, 0.92, (pressure if _stylus_has_pressure else 0.6) / maxf(_press_top, 0.5)))
			paint = maxf(paint * (1.0 - 0.95 * soft), 0.001)
			pick = lerpf(pick, maxf(pick, 0.85), soft)
		var spend := _linked("spend", InkBrush.value(look, "spend"))
		if spend > 0.0:
			var gone := 1.0 - exp(-pow(_brush_way / (spend * brush_size), 2.0))
			paint = maxf(paint * (1.0 - 0.97 * gone), 0.001)
			pick = lerpf(pick, maxf(pick, 0.7), gone)
	var out := dir.orthogonal() * brush_size
	# Not every hair takes up paint equally fast. With Streaky Color that shows all along the stroke.
	var apart := InkBrush.value(look, "marble") * 0.8
	var t2 := t
	if apart > 0.0 and not (first and paint <= 0.0):
		t2 = 1.0 - exp(-way * 3.0 * (1.0 - apart * 0.75) / far)
		t = 1.0 - exp(-way * 3.0 * (1.0 + apart) / far)
	_on_brush = _soak(_on_brush, [p + out * 0.42, p + out * 0.26, p + out * 0.1] if fine_pick else [p + out * 0.26], t, pick, paint)
	_on_brush2 = _soak(_on_brush2, [p - out * 0.42, p - out * 0.26, p - out * 0.1] if fine_pick else [p - out * 0.26], t2, pick, paint)
	# The two sides of the brush slowly get to know each other.
	var was := _on_brush
	var meet := minf(t, t2) * 0.12 * (1.0 - 0.6 * apart)
	_on_brush = InkBrush.mix_paint(_on_brush, _on_brush2, meet)
	_on_brush2 = InkBrush.mix_paint(_on_brush2, was, meet)


# What one side of the brush carries after passing these places.
func _soak(had: Color, places: Array, t: float, pick: float, paint: float) -> Color:
	var a := 0.0
	var seen := 0.0
	var ink := Color(0, 0, 0, 0)
	for q: Vector2 in places:
		var c := _ink_below(q)
		if c.a > 0.0:
			# More ink in one place has more to say.
			seen += c.a
			ink = c if ink.a <= 0.0 else InkBrush.mix_paint(ink, c, c.a / seen)
			ink.a = 1.0
			# Lines of one drawing usually lie on each other, so there is more than a single one says.
			a += (1.0 - pow(1.0 - minf(c.a, 1.0), 1.7)) / places.size()
	if a > 0.0:
		var k := t * pick
		var left := lerpf(had.a, a, k)
		had = Color(InkBrush.mix_paint(had, ink, clampf(k * a / maxf(left, 0.001), 0.0, 1.0)), left)
	elif paint < 0.15:
		had.a *= 1.0 - 0.45 * t * (1.0 - paint / 0.15)
	# Its own paint keeps flowing.
	if paint > 0.0:
		var k := t * paint * 0.5
		had = Color(InkBrush.mix_paint(had, live.color, k), lerpf(had.a, 1.0, k))
	return had


func _ink_below(p: Vector2) -> Color:
	# Everything that shows there, from the top down until nothing below can shine through.
	var got := Color(0, 0, 0, 0)
	if not _near_rect.has_point(p):
		_near_rect = Rect2(p, Vector2.ZERO).grow(maxf(brush_size * 3.0, 40.0))
		_near_brush.assign(_under_brush.filter(func(s: Stroke) -> bool: return _near_rect.intersects(s.bounds)))
	for s in _near_brush:
		if s.bounds.has_point(p):
			var c := s.ink_at(p)
			if c.a > 0.02:
				got = InkBrush.Paint.Pigment.over(got, c) if got.a > 0.0 else c
				if got.a > 0.94:
					break
	return got


# Gives points added since the last call their tone. Tiny changes are dropped so the stroke
# doesn't fall apart into hundreds of stretches.
func _fill_tones() -> void:
	for k: String in _raw_sense:
		var row: PackedByteArray = _raw_sense[k]
		var had := row.size()
		var all := _raw_p.size()
		var v := clampi(roundi(maxf(0.0, float(_sense_now[k]) if float(_sense_now[k]) >= 0.0 else _sensed(k)) * 255.0), 0, 255)
		var last := int(row[had - 1]) if had > 0 else v
		if had > 0 and k.begins_with("mix") and not k.ends_with("a"):
			# A brush without anything on it has no color to come from.
			var full: PackedByteArray = _raw_sense.get(k.substr(0, k.length() - 1) + "a", PackedByteArray())
			if full.size() >= had and full[had - 1] < 4:
				last = v
				row[had - 1] = v
		row.resize(all)
		var by := v - last
		if absi(by) > 128 and k in ["aim", "barrel", "lean", "roll"]:
			# The short way around.
			by -= signi(by) * 256
		for i in range(had, all):
			row[i] = posmod(roundi(last + by * float(i - had + 1) / (all - had)), 256)
		_raw_sense[k] = row
	var have := _raw_tones.size()
	var n := _raw_p.size()
	if live.tone_kind == 0 or have >= n:
		return
	var to := clampi(roundi(_tone * 255.0), 0, 255)
	var from := int(_raw_tones[have - 1]) if have > 0 else to
	if absi(to - from) < 6:
		to = from
	var wraps := live.tone_kind == Stroke.TONE_HUE and absi(to - from) > 128
	_raw_tones.resize(n)
	for i in range(have, n):
		_raw_tones[i] = to if wraps else roundi(lerpf(from, to, float(i - have + 1) / (n - have)))


func _is_standard_erasing() -> bool:
	return current_tool == Tool.ERASER or pen_inverted


func _normalize_stylus_pressure(raw_p: float) -> float:
	return PenDynamics.map_pressure(raw_p, pressure_curve_mode)


func _is_pen_pressure(p: float) -> bool:
	return p > 0.001 and p < 0.999


# ---------------------------------------------------------------- Save / Load & Notes Integration

func _on_note_opened(nb_name: String, note_title: String) -> void:
	if current_notebook == nb_name and current_note == note_title:
		return
	save_notes()
	current_notebook = nb_name
	current_note = note_title
	load_notes()
#
#func _rebuild_selection_hull() -> void:
	#selection_hull_world.clear()
	#if selected_strokes.is_empty() and selected_images.is_empty():
		#return
#
	#var pts := PackedVector2Array()
	#for s in selected_strokes:
		#var n := s.points.size()
		#if n == 0:
			#continue
		#var step := maxi(1, n / 40)
		#for i in range(0, n, step):
			#var p := s.points[i]
			#var r := s.widths[i] * 0.5
			#pts.append(Vector2(p.x - r, p.y - r))
			#pts.append(Vector2(p.x + r, p.y - r))
			#pts.append(Vector2(p.x + r, p.y + r))
			#pts.append(Vector2(p.x - r, p.y + r))
		#var lp := s.points[n - 1]
		#var lr := s.widths[n - 1] * 0.5
		#pts.append(Vector2(lp.x - lr, lp.y - lr))
		#pts.append(Vector2(lp.x + lr, lp.y + lr))
#
	#for img in selected_images:
		#for c in img.get_corners():
			#pts.append(c)
#
	#if pts.size() < 3:
		#return
#
	#var hull := Geometry2D.convex_hull(pts)
	#if hull.size() >= 2 and hull[0].is_equal_approx(hull[hull.size() - 1]):
		#hull.resize(hull.size() - 1)
	#if hull.size() < 3:
		#return
#
	#var expand_world := maxf(4.0, 14.0 / zoom)
	#var expanded := Geometry2D.offset_polygon(hull, expand_world, Geometry2D.JOIN_ROUND)
	#if not expanded.is_empty() and expanded[0].size() >= 3:
		#selection_hull_world = expanded[0]
	#else:
		#selection_hull_world = hull
		#
func _on_new_note_created(nb_name: String, note_title: String) -> void:
	save_notes()
	current_notebook = nb_name
	current_note = note_title
	_clear_canvas_for_new_note()
	save_notes()


func _cancel_live_drawing() -> void:
	pen_taps.drop()
	_cancel_touch_hold()
	if _hold_shape_timer != null:
		_hold_shape_timer.stop()
	_shape_snapped = false
	_shape_kind = ""
	live = null
	if live_ink_shown != null:
		live_ink_shown.visible = false
		_set_live_mode(0)
	if live_ink_viewport != null:
		live_ink_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	line_active = false
	text_drag_active = false
	screenshot_drag_active = false
	_cancel_vspace_drag()
	if selection_drag_mode == 0 and not drag_duplicate_active and not vspace_active:
		_end_selection_live_proxy()
	if live_erasing:
		_end_erase()
	aids.done()
	lasso_active = false
	_lasso_pending_erase_mask = 0
	_lasso_erase_flush_pending = false
	_commit_lasso_erased_to_undo()
	_stylus_touch_idx = -1
	_stylus_erase_pending = false
	_finger_drawing = false
	_finger_draw_touch_idx = -1
	_finger_erase_pending = false
	_set_raw_input_active(false)


func _cancel_touch_hold() -> void:
	if _touch_hold_timer != null:
		_touch_hold_timer.stop()


func _run_tap(action: String, at: Vector2) -> bool:
	if action == "":
		return false
	gesture_initial_dist = 0.0
	match action:
		"undo": undo()
		"redo": redo()
		_: gesture_requested.emit(action, at)
	return true


func _on_touch_hold_timeout() -> void:
	if active_touches.size() != 1:
		return
	var cur_pos: Vector2 = active_touches.values()[0]
	if _touch_hold_pos.distance_to(cur_pos) > _hold_slop:
		return
	if hold_action == "" and not _has_selection() and current_tool != Tool.LASSO_SELECT:
		return
	Motion.buzz(12)
	_stop_pan_inertia(true)

	_touch_hold_fired = true
	_finger_drawing = false
	_finger_erase_pending = false
	_cancel_live_drawing()
	if selection_drag_mode != 0:
		selection_drag_mode = 0
		selection_drag_handle = -1
		selection_live_box_world = Rect2()
		selection_transform = Transform2D.IDENTITY
		selection_orig_strokes_data.clear()
		selection_orig_images_data.clear()
		selection_orig_texts_data.clear()
		_end_selection_live_proxy()
	touch_drag_selection = false
	touch_drag_handle = -1

	if current_tool == Tool.LASSO_SELECT and not _has_selection():
		_select_at_click(to_world(_touch_hold_pos))

	_show_touch_context_menu(_touch_hold_pos)
	_refresh()


# ---------------------------------------------------------------- Handwriting that can be searched, see handwriting.gd

var ink_words: Array = []
var _ink_read: Array = []                # the state of the page that was looked at last
var _ink_reading := false
var _ink_turn := 0


func _take_ink_words(path: String, saved: Variant) -> void:
	var aside: Variant = Handwriting.set_aside(path)
	ink_words = aside if aside is Array else Handwriting.tidy(saved)
	_name_outline_from_ink.call_deferred()
	_ink_read = []
	_ink_turn += 1


func _ink_state() -> Array:
	return [strokes.size(), undo_stack.size(), redo_stack.size(), strokes.back().get_instance_id() if not strokes.is_empty() else 0, hash(undo_stack.back().get("type", "")) if not undo_stack.is_empty() else 0]


## Called while nobody writes: reads the ink that is new. Where nothing can read it, it only keeps the places right.
func read_handwriting() -> void:
	if _ink_reading or _is_disposed or _deferred_disk_load or notes_manager == null or is_interacting() or not (Handwriting.can() or not ink_words.is_empty()):
		return
	var state := _ink_state()
	if state == _ink_read or _autosave_running:
		return
	_ink_read = state
	_ink_reading = true
	_ink_turn += 1
	var turn := _ink_turn
	# A few strokes in each frame, so that a full page does not make the app stutter.
	var all := strokes.duplicate()
	var ink: Array = []
	for i in range(0, all.size(), 800):
		if i > 0:
			await get_tree().process_frame
			if turn != _ink_turn or _is_disposed or not is_inside_tree() or _ink_state() != state:
				_ink_reading = false
				if turn == _ink_turn:
					_ink_read = []
				return
		ink.append_array(Handwriting.ink_of(all.slice(i, i + 800)))
	var known := ink_words.duplicate()
	var me: WeakRef = weakref(self)
	Jobs.run(func() -> void:
		var got: Variant = Handwriting.update(ink, known, func() -> bool:
			var c: Variant = me.get_ref()
			return c != null and c._ink_turn == turn
		)
		(func() -> void:
			var c: Variant = me.get_ref()
			if c != null:
				c._on_ink_read(turn, got)
		).call_deferred()
	)


func _on_ink_read(turn: int, got: Variant) -> void:
	_ink_reading = false
	if turn != _ink_turn or got == null or _is_disposed or notes_manager == null:
		return
	ink_words = got
	_name_outline_from_ink()
	var path := notes_manager.get_note_path(current_notebook, current_note)
	# Opening a note must not make it a changed one. What was read waits beside it until it is saved for another reason.
	if not _is_content_dirty() and FileAccess.file_exists(path):
		Handwriting.put_aside(path, got)
	notes_manager.forget_text_of(path)


## Puts typed text in the place of the selected handwriting.
func handwriting_to_text() -> void:
	var list: Array = selected_strokes.filter(func(s: Stroke) -> bool: return is_item_editable(s))
	var ink := Handwriting.ink_of(list)
	if ink.is_empty() or not Handwriting.can():
		_say_later("There is no handwriting in the selection")
		return
	var parts := Handwriting.blocks(ink)
	var turn := [_ink_state()]
	var me: WeakRef = weakref(self)
	Jobs.run(func() -> void:
		var got: Array = []
		for b: Dictionary in parts:
			var lines: Variant = Handwriting.read(b)
			if lines is Array and not (lines as Array).is_empty():
				got.append([b, lines])
		(func() -> void:
			var c: Variant = me.get_ref()
			if c != null and not c._is_disposed and turn[0] == c._ink_state():
				c._put_text_for_ink(got)
		).call_deferred()
	)


# ---- Handwriting in the outline is shown as it is. Its text is what was read, for "Show Text" and for finding it there.

static func _is_unread_entry(e: Dictionary) -> bool:
	var t := str(e.get("title", ""))
	return str(e.get("thumb_b64", "")) != "" and (t == "Note" or t.begins_with("Note ") and t.substr(5).is_valid_int())


static func _outline_area(e: Dictionary) -> Rect2:
	var r: Variant = e.get("rect")
	return Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])).grow(2.0) if r is Array and (r as Array).size() == 4 else Rect2()


func _name_outline_entry(thumb: String, text: String) -> bool:
	var t := text.strip_edges()
	if t.length() > 80:
		t = t.left(77) + "..."
	var any := false
	if t != "":
		for e: Dictionary in custom_outline:
			if str(e.get("thumb_b64", "")) == thumb and _is_unread_entry(e):
				e["title"] = t
				any = true
	if any:
		_custom_outline_ver += 1
		pdf_view_changed.emit()
	return any


## Gives handwriting in the outline the text that is known by now. Nothing the user did, so the note does not count as changed.
func _name_outline_from_ink() -> void:
	for e: Dictionary in custom_outline.duplicate():
		if _is_unread_entry(e):
			_name_outline_entry(str(e["thumb_b64"]), Handwriting.words_in(ink_words, _outline_area(e)))


# Reads it at once, without waiting for a pause.
func _read_outline_entry(e: Dictionary, list: Array) -> void:
	if not _is_unread_entry(e):
		return
	var thumb := str(e["thumb_b64"])
	if _name_outline_entry(thumb, Handwriting.words_in(ink_words, _outline_area(e))) or not Handwriting.can():
		return
	var parts := Handwriting.blocks(Handwriting.ink_of(list))
	parts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["y"] < b["y"])
	var me: WeakRef = weakref(self)
	Jobs.run(func() -> void:
		var words := PackedStringArray()
		for b: Dictionary in parts:
			var lines: Variant = Handwriting.read(b)
			if lines is Array:
				for l: Array in lines:
					for w: Array in l:
						words.append(w[0])
		(func() -> void:
			var c: Variant = me.get_ref()
			if c != null and not c._is_disposed and c._name_outline_entry(thumb, " ".join(words)):
				c.mark_content_dirty()
		).call_deferred()
	)


func _can_read_selection() -> bool:
	return app_mode != "art" and Handwriting.can() and selected_strokes.any(func(s: Stroke) -> bool: return not s.is_highlighter and s.shape_type == "" and not s.look.has("tape"))


func _put_text_for_ink(got: Array) -> void:
	if got.is_empty():
		_say_later("This handwriting could not be read")
		return
	var step := {"type": "partial_erase", "old_strokes": strokes.duplicate(), "old_order": draw_order.duplicate(), "old_texts": texts.duplicate()}
	_clear_selection()
	var new_texts: Array[NoteText] = []
	for e: Array in got:
		var b: Dictionary = e[0]
		var lines := PackedStringArray()
		var tall := 0.0
		for l: Array in e[1]:
			lines.append(" ".join(l.map(func(w: Array) -> String: return w[0])))
			tall += float(l[0][1].size.y)
		var ink_color := Color.BLACK
		for x: Array in b["ink"]:
			ink_color = Color((x[3] as Stroke).color, 1.0)
			strokes.erase(x[3])
			draw_order.erase(x[3])
		var t := NoteText.new()
		t.position = Vector2(b["x"], b["y"])
		t.font_size = clampf(snappedf(tall / (e[1] as Array).size() * 0.72, 0.5), 8.0, 200.0)
		t.color = ink_color
		t.layer_id = _open_layer_id()
		var st := NoteText.make_style(t.font_size, t.color)
		st["text"] = "\n".join(lines)
		t.set_runs([st])
		texts.append(t)
		draw_order.append(t)
		new_texts.append(t)
	step["new_strokes"] = strokes.duplicate()
	step["new_order"] = draw_order.duplicate()
	step["new_texts"] = texts.duplicate()
	undo_stack.append(step)
	redo_stack.clear()
	_invalidate_render_batches()
	mark_content_dirty()
	selected_texts.assign(new_texts)
	_set_tool_quietly(Tool.LASSO_SELECT)
	_recalculate_selection_bounds()
	_refresh()
	tool_changed.emit()


func _clear_canvas_for_new_note() -> void:
	ink_words = []
	_ink_read = []
	_ink_turn += 1
	_cancel_async_asset_tasks(false)
	_stop_pan_inertia()
	_cancel_text_edit()
	_cancel_live_drawing()
	_clear_selection()
	_detach_and_dispose_heavy_arrays()
	images.clear()
	_lost_items.clear()
	texts.clear()
	custom_outline.clear()
	_custom_outline_ver = 0
	_last_reported_custom_outline_idx = -1
	_note_initialized = true
	pdf_locked = false
	images_locked = false
	saved_pen_preset_size = -1.0
	custom_outline.clear()
	_custom_outline_ver = 0
	_last_reported_custom_outline_idx = -1
	_reset_layers_default()
	straighten()
	origin = Vector2.ZERO
	zoom = Tuning.new_zoom
	_content_dirty = true
	_saved_state_sig.clear()
	_last_saved_origin = Vector2.ZERO
	_last_saved_zoom = 1.0
	_invalidate_render_batches()
	_update_title_label()
	_refresh()
	_update_process_state()


func mark_content_dirty() -> void:
	_content_dirty = true
	_note_initialized = true


func _capture_state_sig() -> Dictionary:
	return {
		"undo_sz": undo_stack.size(),
		"redo_sz": redo_stack.size(),
		"undo_top": undo_stack[-1] if not undo_stack.is_empty() else null,
		"order_sz": draw_order.size(),
		"st_sz": strokes.size(),
		"im_sz": images.size(),
		"tx_sz": texts.size(),
		"gt": int(grid_type),
		"gs": grid_spacing,
		"gc": grid_color,
		"gls": grid_line_scale,
		"pc": paper_color,
		"pdp": pdf_dual_page,
		"pml": pdf_margin_left,
		"pmr": pdf_margin_right,
		"pmb": pdf_margin_bottom,
		"pmx": margins.key(),
		"pgm": page_guide_mode,
		"pca": pdf_cover_alone,
		"plk": pdf_locked,
		"ilk": images_locked,
		"pps": saved_pen_preset_size,
		"co_v": _custom_outline_ver,
		"co_n": custom_outline.size(),
		"ly_v": _layers_ver,
		"ly_n": layers.size(),
		"ly_a": active_layer_id
	}


func _is_content_dirty() -> bool:
	return _content_dirty or _capture_state_sig() != _saved_state_sig


static func _item_to_snapshot(item: Object) -> Dictionary:
	if item is Stroke:
		return {"t": "s", "d": (item as Stroke).to_fast_dict()}
	if item is NoteImage:
		return {"t": "i", "d": (item as NoteImage).to_dict()}
	return {"t": "t", "d": (item as NoteText).to_dict()}


## Pictures and pages whose file is not there, for instance because the sync has only brought the note so far.
## They can't be shown, but they stay in the note: saving it must not remove them for good.
var _lost_items: Array[Dictionary] = []   # {"at": place in draw_order, "d": what the note says about it}
signal wants_to_say(text: String)


func _keep_lost(at: int, d: Variant) -> void:
	if d is Dictionary and str((d as Dictionary).get("rel_path", "")) != "":
		_lost_items.append({"at": at, "d": d})


# Takes out a picture that can't be read, and keeps it in the note
func _lose(item: NoteImage) -> void:
	var at := draw_order.find(item)
	for e in _lost_items:
		if int(e["at"]) > at:
			e["at"] = int(e["at"]) - 1
	_lost_items.append({"at": at, "d": item.to_dict()})
	_lost_items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])
	images.erase(item)
	draw_order.erase(item)


## Whether a file that was missing is there by now
func found_lost() -> bool:
	var base := _get_note_base_dir()
	return _lost_items.any(func(e: Dictionary) -> bool: return FileAccess.file_exists(base + "/" + str(e["d"].get("rel_path", ""))))


func _build_fast_snapshot() -> Dictionary:
	var n_items := draw_order.size()
	var items_out := []
	items_out.resize(n_items)
	if n_items >= 1024:
		var chunk := 512
		var nchunks := (n_items + chunk - 1) / chunk
		var gid := WorkerThreadPool.add_group_task(func(ci: int):
			for i in range(ci * chunk, mini(n_items, (ci + 1) * chunk)):
				items_out[i] = _item_to_snapshot(draw_order[i])
		, nchunks, -1, true)
		WorkerThreadPool.wait_for_group_task_completion(gid)
	else:
		for i in range(n_items):
			items_out[i] = _item_to_snapshot(draw_order[i])
	return _snapshot_from_items(items_out)


func _snapshot_from_items(items_out: Array) -> Dictionary:
	for i in range(_lost_items.size() - 1, -1, -1):
		var e: Dictionary = _lost_items[i]
		items_out.insert(clampi(int(e["at"]), 0, items_out.size()), {"t": "i", "d": e["d"]})
	var out := {
		"version": 4,
		"notebook": current_notebook,
		"title": current_note,
		"view_origin": _straight_origin(),
		"view_zoom": zoom,
		"view_size": (size if size.x > 1.0 and size.y > 1.0 else Vector2(1280.0, 800.0)),
		"items": items_out,
		"grid_type": int(grid_type),
		"grid_spacing": grid_spacing,
		"grid_color": grid_color,
		"grid_line_scale": grid_line_scale,
		"paper_color": paper_color,
		"pdf_dual_page": pdf_dual_page,
		"pdf_margin_left": pdf_margin_left,
		"pdf_margin_right": pdf_margin_right,
		"pdf_margin_bottom": pdf_margin_bottom,
		"pdf_look": margins.to_dict(),
		"page_guide_mode": page_guide_mode,
		"pdf_cover_alone": pdf_cover_alone,
		"pdf_locked": pdf_locked,
		"images_locked": images_locked,
		"pen_preset_size": saved_pen_preset_size,
		"custom_outline": _serialize_custom_outline(),
		"layers": _serialize_layers(),
		"active_layer_id": active_layer_id,
		"textures": _textures_in(items_out)
	}
	var practice: Array = Practice.days(strokes)
	if not practice.is_empty():
		out["practice"] = practice           # for the notes browser
	if not ink_words.is_empty():
		out["ink_words"] = ink_words
	var links := {}
	for t: NoteText in texts:
		if t.fine:
			for r: Dictionary in t.runs:
				if r.has("link") and NoteLinks.is_one(str(r["link"])):
					links[str(r["link"]).get_slice("#", 0)] = true
	if not links.is_empty():
		out["links"] = links.keys()
	return out


## The selected strokes in black on nothing, for a tip of one's own. Null if there are none.
func selection_picture() -> Image:
	var list: Array = selected_strokes.filter(func(s: Stroke) -> bool: return not s.hidden)
	if list.is_empty():
		return null
	var area: Rect2 = list[0].bounds
	for s: Stroke in list:
		area = area.merge(s.bounds)
	area = area.grow(maxf(area.size.x, area.size.y) * 0.03 + 1.0)
	var k := 768.0 / maxf(area.size.x, area.size.y)
	var vp := SubViewport.new()
	vp.size = Vector2i((area.size * k).ceil()).max(Vector2i(8, 8))
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var n := Node2D.new()
	n.material = Paint.material()
	n.draw.connect(func():
		n.draw_set_transform(-area.position * k, 0.0, Vector2(k, k))
		for s: Stroke in list:
			s.ensure_mesh()
			if s.has_fill_geometry():
				n.draw_mesh(s.fill_mesh, null, Transform2D.IDENTITY, Color(s.color, s.fill_alpha))
			if s.mesh != null:
				n.draw_mesh(s.mesh, null, Transform2D.IDENTITY, s.color)
			_draw_stroke_extra_colors(n, s, Transform2D.IDENTITY, false)
	)
	vp.add_child(n)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img


# The papers and tips of one's own that are used here go along with the note.
static func _textures_in(items: Array) -> Dictionary:
	var ids := {}
	for it: Dictionary in items:
		if it["t"] == "s" and (it["d"] as Dictionary).has("lk"):
			for id: String in PaperGrain.Own.used_by(it["d"]["lk"]):
				ids[id] = true
	return PaperGrain.Own.packed(ids.keys()) if not ids.is_empty() else {}


func _update_title_label() -> void:
	if lbl_current_note_title != null:
		lbl_current_note_title.text = "%s / %s" % [current_notebook, current_note]
	if notes_manager != null:
		notes_manager.set_current_active(current_notebook, current_note)


signal autosave_state_changed(state: String)   # "saving", "saved"

const AUTOSAVE_SLICE_USEC := 2500
var _autosave_running := false
var _autosave_job: Dictionary = {}
var _autosave_unannounced := false
var _last_autosave_msec := 0


func is_interacting() -> bool:
	return live != null or live_erasing or line_active or lasso_active or panning or _pan_inertia_active \
			or selection_drag_mode != 0 or vspace_active or drag_duplicate_active or text_drag_active \
			or screenshot_drag_active or not active_touches.is_empty()


# Saves in the background without ever blocking the app: the note is collected a little
# per frame (pausing while the pen is down) and written by a worker thread.
func autosave() -> void:
	if _autosave_running or _is_disposed or _deferred_disk_load or notes_manager == null:
		return
	var typing := _is_editing_text()
	if not (_is_content_dirty() or typing and _typed) or is_interacting():
		return
	var path := notes_manager.get_note_path(current_notebook, current_note)
	if notes_manager._has_pending_write(path) or (draw_order.is_empty() and undo_stack.is_empty() and not typing and _typed_in != current_notebook + "/" + current_note):
		return
	_autosave_running = true
	autosave_state_changed.emit("saving")
	_flush_pending_localize_images()
	var source := draw_order.duplicate()
	if typing:
		if editing_text_is_new:
			source.append(editing_text)
		_typed = false
		_typing_saved = true
	var items: Array = []
	items.resize(source.size())
	_autosave_job = {"path": path, "sig": _capture_state_sig(), "flagged": _content_dirty, "source": source, "items": items, "i": 0}
	_content_dirty = false
	_autosave_step()


func _autosave_step() -> void:
	if not _autosave_running or _is_disposed or not is_inside_tree():
		return
	var job := _autosave_job
	var source: Array = job["source"]
	var i: int = job["i"]
	# Only additions may have happened since the start; anything that changed existing
	# items could leave the snapshot half old, half new.
	if i > 0 and (notes_manager.get_note_path(current_notebook, current_note) != job["path"] or not _only_added_since(job["sig"])):
		_content_dirty = true
		_autosave_running = false
		_autosave_job = {}
		autosave_state_changed.emit("")
		return
	if i == 0 or not is_interacting():
		var items: Array = job["items"]
		var t0 := Time.get_ticks_usec()
		while i < source.size() and Time.get_ticks_usec() - t0 < AUTOSAVE_SLICE_USEC:
			items[i] = _item_to_snapshot(source[i]) if source[i] != editing_text else _typed_so_far()
			i += 1
		job["i"] = i
	if i < source.size():
		get_tree().process_frame.connect(_autosave_step, CONNECT_ONE_SHOT)
		return
	_autosave_running = false
	_autosave_job = {}
	if _typing_saved:
		job["items"] = (job["items"] as Array).filter(func(d: Dictionary) -> bool: return not d.is_empty())
	_note_initialized = true
	_saved_state_sig = job["sig"]
	_last_autosave_msec = Time.get_ticks_msec()
	_autosave_unannounced = true
	notes_manager.clear_note_view(current_notebook, current_note)
	notes_manager.schedule_note_write_from_snapshot(job["path"], _snapshot_from_items(job["items"]), current_notebook, current_note, true)
	autosave_state_changed.emit("saved")


# Text that is being typed is saved as well, without closing it.
var _typed := false          # since it was saved last
var _typing_saved := false   # the file has an unfinished state of it
var _typed_in := ""          # the note whose file may have text that was given up afterwards
var _typing_left: Dictionary = {}


## The text being typed as it would be if it were finished now. Empty if there is nothing in it.
func _typed_so_far() -> Dictionary:
	if editing_text == null or editing_text.text.strip_edges().is_empty():
		return {}
	var copy := NoteText.from_dict(editing_text.to_dict())
	if text_editor.as_source:
		var st := NoteText.make_style(copy.font_size, copy.color, false, false, false, false, copy.font_id)
		copy.set_runs(Markdown.parse(copy.text, st)["runs"])
	else:
		copy.close_sources()
	copy.recalculate_size()
	return _item_to_snapshot(copy)


func _typing_ended() -> void:
	_typed = false
	if _typing_saved:
		_typing_saved = false
		_typed_in = current_notebook + "/" + current_note
		_content_dirty = true


## The app goes to the background: the text is finished, and opened again at the same place afterwards.
func leave_typing() -> void:
	_typing_left = {}
	if _is_editing_text():
		_typing_left = {"text": editing_text, "caret": text_editor.sel_caret, "anchor": text_editor.sel_anchor}
		_commit_text_edit()


func take_up_typing() -> void:
	var was := _typing_left
	_typing_left = {}
	if was.is_empty() or not visible or _is_editing_text() or not texts.has(was["text"]):
		return
	_begin_edit_text(was["text"])
	if _is_editing_text():
		var most := editing_text.text.length()
		text_editor.sel_caret = mini(int(was["caret"]), most)
		text_editor.sel_anchor = mini(int(was["anchor"]), most)
		text_editor.typing_style = editing_text.style_for_typing(text_editor.sel_caret)
		text_editor.queue_redraw()


func _say_later(text: String) -> void:
	wants_to_say.emit(text)


func _only_added_since(sig: Dictionary) -> bool:
	if _content_dirty:
		return false
	var n0: int = sig["undo_sz"]
	if undo_stack.size() < n0 or (n0 > 0 and undo_stack[n0 - 1] != sig["undo_top"]):
		return false
	for u in range(n0, undo_stack.size()):
		if undo_stack[u]["type"] != "add_stroke":
			return false
	return true


func save_notes(async_write: bool = false) -> void:
	if _is_disposed or _deferred_disk_load:
		return
	if _autosave_running:
		# A full save supersedes the half-collected one.
		_autosave_running = false
		_autosave_job = {}
		_content_dirty = true
	if _is_editing_text():
		_commit_text_edit()
	_flush_pending_localize_images()
	_wait_bg_save_tasks()
	if notes_manager == null:
		return
	var path := notes_manager.get_note_path(current_notebook, current_note)
	if not _note_initialized and FileAccess.file_exists(path):
		return
	var dir_path := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir_path):
		DirAccess.make_dir_recursive_absolute(dir_path)

	notes_manager.ensure_note_created(current_notebook, current_note)
	if not _is_content_dirty() and FileAccess.file_exists(path) and not notes_manager._has_pending_write(path):
		if origin != _last_saved_origin or not is_equal_approx(zoom, _last_saved_zoom):
			var vsz := size if size.x > 1.0 and size.y > 1.0 else Vector2(1280.0, 800.0)
			notes_manager.set_note_view(current_notebook, current_note, _straight_origin(), zoom, vsz)
			_last_saved_origin = origin
			_last_saved_zoom = zoom
		if _autosave_unannounced:
			_autosave_unannounced = false
			notes_manager.local_files_changed.emit()
		return

	_autosave_unannounced = false
	_note_initialized = true
	var fast_snap := _build_fast_snapshot()
	var snap_items: Array = fast_snap.get("items", [])
	if snap_items.is_empty() and undo_stack.is_empty() and FileAccess.file_exists(path) and _typed_in != current_notebook + "/" + current_note:
		# An empty page may still get another paper or an outline, but it must not replace one with something on it.
		if NotesManager.has_items(path):
			push_warning("Blocked accidental empty overwrite of non-empty note: %s" % path)
			return
	_content_dirty = false
	_saved_state_sig = _capture_state_sig()
	_last_saved_origin = origin
	_last_saved_zoom = zoom
	notes_manager.clear_note_view(current_notebook, current_note)

	if async_write:
		notes_manager.schedule_note_write_from_snapshot(path, fast_snap, current_notebook, current_note)
		return
	notes_manager.wait_pending_writes(path)
	var ncdir := notes_manager._note_cache_dir()
	if not DirAccess.dir_exists_absolute(ncdir):
		DirAccess.make_dir_recursive_absolute(ncdir)
	if not NotesManager.write_note_files_from_snapshot(path, notes_manager.get_note_cache_path(path), fast_snap):
		_content_dirty = true
		notes_manager.note_write_failed.emit(path)
	notes_manager.mark_preview_stale(current_notebook, current_note)
	notes_manager.local_files_changed.emit()
	
func open_note(nb_name: String, note_title: String) -> void:
	if current_notebook == nb_name and current_note == note_title:
		return
	save_notes()
	current_notebook = nb_name
	current_note = note_title
	load_notes()
func ensure_loaded_from_disk() -> bool:
	if not _deferred_disk_load:
		return false
	_deferred_disk_load = false
	load_notes()
	return true


func load_notes() -> void:
	_typed_in = ""
	_deferred_disk_load = false
	_autosave_running = false
	if notes_manager == null:
		return
	var path := notes_manager.get_note_path(current_notebook, current_note)
	notes_manager.wait_pending_writes(path)
	if not FileAccess.file_exists(path):
		_clear_canvas_for_new_note()
		return

	var json_mtime := int(FileAccess.get_modified_time(path))
	var json_size := NotesManager._get_file_length(path)
	var cache_path := notes_manager.get_note_cache_path(path)
	var cached_snap: Dictionary = {}
	var cache_ver := 0
	if FileAccess.file_exists(cache_path):
		var cf := FileAccess.open(cache_path, FileAccess.READ)
		if cf != null:
			var raw_var = cf.get_var(false)
			cf.close()
			if typeof(raw_var) == TYPE_DICTIONARY:
				var cd: Dictionary = raw_var
				var magic := str(cd.get("magic", ""))
				if magic == NotesManager.NOTE_CACHE_MAGIC and int(cd.get("json_mtime", -1)) == json_mtime and int(cd.get("json_size", -1)) == json_size:
					cached_snap = cd
					cache_ver = 2

	var parsed: Dictionary = {}
	if cache_ver == 0:
		var parsed_raw: Variant = NotesManager.read_json(FileAccess.get_file_as_bytes(path))
		if not NotesManager.is_note(parsed_raw):
			var got := NotesManager.rescue(path)
			if got.is_empty():
				_say_later.call_deferred("This note is damaged and there is no earlier version. The file was set aside.")
				_clear_canvas_for_new_note()
				return
			parsed_raw = got["note"]
			_say_later.call_deferred("This note was damaged. This is how it was %s." % got["when"])
		parsed = parsed_raw
		NotesManager.fit_header(parsed)
		if NotesManager.drop_broken_items(parsed) > 0:
			NotesManager.set_aside(path)
			_say_later.call_deferred("Parts of this note could not be read. The file was set aside.")
		PaperGrain.Own.take_in(parsed.get("textures"))

	_cancel_async_asset_tasks(false)
	_stop_pan_inertia()
	_cancel_text_edit()
	_cancel_live_drawing()
	_clear_selection()
	_detach_and_dispose_heavy_arrays()
	images.clear()
	_lost_items.clear()
	texts.clear()
	custom_outline.clear()
	_custom_outline_ver = 0
	_last_reported_custom_outline_idx = -1
	_note_initialized = true

	var base_dir := _get_note_base_dir()
	var pending_imgs: Array[Dictionary] = []
	var pdf_pages_list: Array[NoteImage] = []

	if cache_ver == 2:
		grid_type = clampi(int(cached_snap.get("grid_type", GridType.NONE)), 0, GridType.size() - 1) as GridType
		grid_spacing = clampf(float(cached_snap.get("grid_spacing", 32.0)), 10.0, 120.0)
		var gc_val = cached_snap.get("grid_color", Color(0.62, 0.62, 0.66, 0.45))
		grid_color = gc_val if gc_val is Color else Color.html(str(gc_val))
		grid_line_scale = clampf(float(cached_snap.get("grid_line_scale", 1.0)), 0.4, 4.0)
		var pc_val = cached_snap.get("paper_color", Color(0.985, 0.985, 0.975, 1.0))
		paper_color = pc_val if pc_val is Color else Color.html(str(pc_val))
		pdf_dual_page = bool(cached_snap.get("pdf_dual_page", pdf_dual_page))
		margins.read(cached_snap)
		page_guide_mode = clampi(int(cached_snap.get("page_guide_mode", page_guide_mode)), 0, 2)
		pdf_cover_alone = bool(cached_snap.get("pdf_cover_alone", pdf_cover_alone))
		pdf_locked = bool(cached_snap.get("pdf_locked", false))
		images_locked = bool(cached_snap.get("images_locked", false))
		saved_pen_preset_size = float(cached_snap.get("pen_preset_size", -1.0))
		_take_ink_words(path, cached_snap.get("ink_words"))
		_load_custom_outline(cached_snap.get("custom_outline", []))
		_load_layers(cached_snap.get("layers", []), str(cached_snap.get("active_layer_id", "")))
		origin = cached_snap.get("view_origin", Vector2.ZERO)
		zoom = clampf(float(cached_snap.get("view_zoom", 1.0)), 0.02, 90.0)

		var s_pts: PackedVector2Array = cached_snap.get("s_pts", PackedVector2Array())
		var s_ws: PackedFloat32Array = cached_snap.get("s_ws", PackedFloat32Array())
		var s_offs: PackedInt32Array = cached_snap.get("s_offs", PackedInt32Array())
		var s_cnts: PackedInt32Array = cached_snap.get("s_cnts", PackedInt32Array())
		var s_cols: PackedColorArray = cached_snap.get("s_cols", PackedColorArray())
		var s_bnds: PackedFloat32Array = cached_snap.get("s_bnds", PackedFloat32Array())
		var s_flags: PackedInt32Array = cached_snap.get("s_flags", PackedInt32Array())
		var s_ops: PackedFloat32Array = cached_snap.get("s_ops", PackedFloat32Array())
		var s_extras: Dictionary = cached_snap.get("s_extras", {})
		var img_arr: Array = cached_snap.get("imgs", [])
		var txt_arr: Array = cached_snap.get("txts", [])
		var order_t: PackedByteArray = cached_snap.get("order_t", PackedByteArray())

		var n_st := s_offs.size()
		var decoded_strokes: Array = []
		decoded_strokes.resize(n_st)
		var decode_dvbin2_range := func(a: int, b: int):
			for si in range(a, b):
				var cnt := s_cnts[si]
				if cnt <= 0:
					continue
				var off := s_offs[si]
				var s := Stroke.new()
				s.points = s_pts.slice(off, off + cnt)
				s.widths = s_ws.slice(off, off + cnt)
				s.color = s_cols[si]
				var bi := si * 4
				s.bounds = Rect2(s_bnds[bi], s_bnds[bi + 1], s_bnds[bi + 2], s_bnds[bi + 3])
				var flg := s_flags[si]
				s.is_highlighter = (flg & 1) != 0
				s.is_hull = (flg & 2) != 0
				s.is_dashed = (flg & 4) != 0
				s.hl_layer = ((flg >> 4) & 3) - 1
				s.opacity = s_ops[si]
				if (flg & 8) != 0:
					var ex: Dictionary = s_extras.get(si, {})
					s.dash_scale = float(ex.get("ds", 1.0))
					s.gap_scale = float(ex.get("gs", 1.0))
					s.fill_alpha = clampf(float(ex.get("fa", 0.0)), 0.0, 1.0)
					s.group_id = str(ex.get("gid", ""))
					s.layer_id = str(ex.get("ly", ""))
					s.read_tones(ex)
					s.shape_type = str(ex.get("st", ""))
					if s.shape_type != "":
						s.curve_closed = bool(ex.get("cc", false))
						s.curve_corner_flags = ex.get("ccf", PackedByteArray())
						s.grid_rows = clampi(int(ex.get("gr", 4)), 1, 24)
						s.grid_cols = clampi(int(ex.get("gc", 4)), 1, 24)
						s.grid_row_fracs = ex.get("grf", PackedFloat32Array())
						s.grid_col_fracs = ex.get("gcf", PackedFloat32Array())
						s.grid_line_styles = ex.get("gls", {})
						s.shape_center = ex.get("sc", Vector2.ZERO)
						s.shape_half_size = ex.get("sh", Vector2.ZERO)
						s.shape_rotation = float(ex.get("sr", 0.0))
						s.shape_corner_radius = float(ex.get("scr", 0.0))
						s.arrow_head_scale = clampf(float(ex.get("ahs", 1.0)), 0.35, 3.5)
						s.arrow_head_style = clampi(int(ex.get("ahy", 0)), 0, 7)
						s.shape_control_points = ex.get("scp", PackedVector2Array())
						if s.shape_type == "coords":
							s.coord_axes_mode = clampi(int(ex.get("cam", 0)), 0, 3)
							s.coord_arrows = clampi(int(ex.get("car", 1)), 0, 2)
							s.coord_ticks = bool(ex.get("ctk", true))
							s.coord_grid = bool(ex.get("cgr", false))
							s.coord_tick_step = clampf(float(ex.get("cts", 32.0)), 8.0, 200.0)
							var cof_ex: Variant = ex.get("cof", Vector2.ZERO)
							if cof_ex is Vector2:
								s.coord_origin_frac = cof_ex
				s._stale = true
				s._cold = true
				decoded_strokes[si] = s
		if n_st >= 1024:
			var chunk := 512
			var nchunks := (n_st + chunk - 1) / chunk
			var gid := WorkerThreadPool.add_group_task(func(ci: int):
				var a := ci * chunk
				decode_dvbin2_range.call(a, mini(n_st, a + chunk))
			, nchunks, -1, true)
			WorkerThreadPool.wait_for_group_task_completion(gid)
		else:
			decode_dvbin2_range.call(0, n_st)

		var si_cur := 0
		var ii_cur := 0
		var ti_cur := 0
		for ot in order_t:
			if ot == 0:
				if si_cur < n_st:
					var s_obj = decoded_strokes[si_cur]
					if s_obj is Stroke:
						(s_obj as Stroke).st_hint = strokes.size()
						strokes.append(s_obj)
						draw_order.append(s_obj)
				si_cur += 1
			elif ot == 1:
				if ii_cur < img_arr.size():
					var img := NoteImage.from_dict(img_arr[ii_cur], base_dir, true)
					if img != null:
						images.append(img)
						draw_order.append(img)
						if img.is_pdf_page:
							pdf_pages_list.append(img)
						elif img.texture == null and img.rel_path != "":
							pending_imgs.append({"item": img, "path": base_dir + "/" + img.rel_path})
					else:
						_keep_lost(draw_order.size(), img_arr[ii_cur])
				ii_cur += 1
			elif ot == 2:
				if ti_cur < txt_arr.size():
					var txt := NoteText.from_dict(txt_arr[ti_cur])
					if txt != null:
						texts.append(txt)
						draw_order.append(txt)
				ti_cur += 1
	else:
		grid_type = clampi(int(parsed.get("grid_type", GridType.NONE)), 0, GridType.size() - 1) as GridType
		grid_spacing = clampf(float(parsed.get("grid_spacing", 32.0)), 10.0, 120.0)
		if parsed.has("grid_color"):
			grid_color = Color.html(str(parsed.get("grid_color")))
		else:
			grid_color.a = clampf(float(parsed.get("grid_opacity", 0.45)), 0.05, 1.0)
		grid_line_scale = clampf(float(parsed.get("grid_line_scale", 1.0)), 0.4, 4.0)
		if parsed.has("paper_color"):
			paper_color = Color.html(str(parsed.get("paper_color")))
		pdf_dual_page = bool(parsed.get("pdf_dual_page", pdf_dual_page))
		margins.read(parsed)
		page_guide_mode = clampi(int(parsed.get("page_guide_mode", page_guide_mode)), 0, 2)
		pdf_cover_alone = bool(parsed.get("pdf_cover_alone", pdf_cover_alone))
		pdf_locked = bool(parsed.get("pdf_locked", false))
		images_locked = bool(parsed.get("images_locked", false))
		saved_pen_preset_size = float(parsed.get("pen_preset_size", -1.0))
		_take_ink_words(path, parsed.get("ink_words"))
		_load_custom_outline(parsed.get("custom_outline", []))
		_load_layers(parsed.get("layers", []), str(parsed.get("active_layer_id", "")))

		if parsed.has("view") and typeof(parsed["view"]) == TYPE_DICTIONARY:
			var v: Dictionary = parsed["view"]
			origin = Vector2(NotesManager.num(v.get("origin_x"), 0.0), NotesManager.num(v.get("origin_y"), 0.0))
			zoom = clampf(NotesManager.num(v.get("zoom"), 1.0), 0.02, 90.0)
			if Tuning.open_at > 0.5:
				origin = Vector2.ZERO
				zoom = Tuning.new_zoom

		if parsed.has("items"):
			var items_arr: Array = parsed["items"]
			var stroke_jobs: Array[Dictionary] = []
			for it in items_arr:
				if it["t"] == "s":
					stroke_jobs.append(it["d"])
			var decoded_strokes: Array = []
			decoded_strokes.resize(stroke_jobs.size())
			if stroke_jobs.size() >= 200:
				var sgid := WorkerThreadPool.add_group_task(func(si: int):
					decoded_strokes[si] = Stroke.from_dict(stroke_jobs[si])
				, stroke_jobs.size(), -1, true)
				WorkerThreadPool.wait_for_group_task_completion(sgid)
			else:
				for si in range(stroke_jobs.size()):
					decoded_strokes[si] = Stroke.from_dict(stroke_jobs[si])

			var si_cur := 0
			for it in items_arr:
				if it["t"] == "s":
					var s = decoded_strokes[si_cur]
					si_cur += 1
					if s != null:
						s._cold = true
						s.st_hint = strokes.size()
						strokes.append(s)
						draw_order.append(s)
				elif it["t"] == "i":
					var img := NoteImage.from_dict(it["d"], base_dir, true)
					if img != null:
						images.append(img)
						draw_order.append(img)
						if img.is_pdf_page:
							pdf_pages_list.append(img)
						elif img.texture == null and img.rel_path != "":
							pending_imgs.append({"item": img, "path": base_dir + "/" + img.rel_path})
					else:
						_keep_lost(draw_order.size(), it["d"])
				elif it["t"] == "t":
					var txt := NoteText.from_dict(it["d"])
					if txt != null:
						texts.append(txt)
						draw_order.append(txt)

		if json_size >= 0:
			var warm_snap := _build_fast_snapshot()
			notes_manager.schedule_note_cache_write(path, warm_snap)

	if (cached_snap if cache_ver == 2 else parsed).get("pdf_look", {}).is_empty():
		_guess_margin_room()
	_margins_were = margins.key()

	var saved_view := notes_manager.get_note_view(current_notebook, current_note)
	if not saved_view.is_empty():
		origin = Vector2(float(saved_view.get("x", origin.x)), float(saved_view.get("y", origin.y)))
		zoom = clampf(float(saved_view.get("z", zoom)), 0.02, 90.0)

	var init_view := _visible_world_rect().grow(600.0)

	# 1. Pre-load cached PDF disk thumbnails only for initially nearby pages (cap 16); rest stream via _update_pdf_pages()
	if not pdf_pages_list.is_empty():
		var thumb_view := init_view.grow(maxf(init_view.size.x, init_view.size.y) * 1.0)
		var vis_pdf: Array[NoteImage] = []
		var mtime_by_pdf := {}
		for pitem in pdf_pages_list:
			if thumb_view.intersects(pitem.get_bounds()):
				vis_pdf.append(pitem)
				var gp := pitem.pdf_global_path
				if not mtime_by_pdf.has(gp):
					var gp_abs := ProjectSettings.globalize_path(gp)
					mtime_by_pdf[gp] = int(FileAccess.get_modified_time(gp_abs)) if FileAccess.file_exists(gp_abs) else 0
				if vis_pdf.size() >= 16:
					break
		var npdf := vis_pdf.size()
		if npdf > 0:
			var cached_thumbs: Array = []
			cached_thumbs.resize(npdf)
			var dark_thumbs: Array = []
			dark_thumbs.resize(npdf)
			var look := _dark_look if dark_mode else {}
			var stamp := _dark_stamp
			if npdf >= 2:
				var pgid := WorkerThreadPool.add_group_task(func(pi: int):
					var pitem := vis_pdf[pi]
					var mt := int(mtime_by_pdf.get(pitem.pdf_global_path, -1))
					var im := PDFImporter.load_cached_thumb_image(pitem.pdf_global_path, pitem.pdf_page_index, mt)
					if im != null and not im.is_empty():
						if not im.is_compressed() and not im.has_mipmaps():
							im.generate_mipmaps()
						cached_thumbs[pi] = im
					if not look.is_empty() and pitem.dark_look != NoteImage.Look.KEEP:
						dark_thumbs[pi] = PdfTwins.texture(PdfTwins.preview(pitem.pdf_global_path, pitem.pdf_page_index, look, stamp, false), true)
				, npdf, -1, true)
				WorkerThreadPool.wait_for_group_task_completion(pgid)
			else:
				var pitem0 := vis_pdf[0]
				var mt0 := int(mtime_by_pdf.get(pitem0.pdf_global_path, -1))
				var im0 := PDFImporter.load_cached_thumb_image(pitem0.pdf_global_path, pitem0.pdf_page_index, mt0)
				if im0 != null and not im0.is_empty():
					if not im0.is_compressed() and not im0.has_mipmaps():
						im0.generate_mipmaps()
					cached_thumbs[0] = im0
				if not look.is_empty() and pitem0.dark_look != NoteImage.Look.KEEP:
					dark_thumbs[0] = PdfTwins.texture(PdfTwins.preview(pitem0.pdf_global_path, pitem0.pdf_page_index, look, stamp, false), true)
			for pi in range(npdf):
				if dark_thumbs[pi] != null:
					vis_pdf[pi].dark_thumb = dark_thumbs[pi]
					vis_pdf[pi].dark_stamp = stamp
				var cim = cached_thumbs[pi]
				if cim is Image and not (cim as Image).is_empty():
					var ttex := ImageTexture.create_from_image(cim as Image)
					vis_pdf[pi].pdf_thumb = ttex
					vis_pdf[pi].texture = ttex

	# 2. Decode initially visible non-PDF images now, defer off-screen ones to background queue
	if not pending_imgs.is_empty():
		var vis_imgs: Array[Dictionary] = []
		for entry in pending_imgs:
			var pitem: NoteImage = entry["item"]
			if init_view.intersects(pitem.get_bounds()):
				vis_imgs.append(entry)
			else:
				pitem.texture = NoteImage.get_pdf_placeholder_texture()
				_img_load_queue.append(entry)

		if vis_imgs.size() == 1:
			var entry: Dictionary = vis_imgs[0]
			var item: NoteImage = entry["item"]
			var im := Image.load_from_file(str(entry["path"]))
			if im != null and not im.is_empty():
				item.texture = NoteImage.make_mipmapped_texture(item.cropped(im))
			else:
				_lose(item)
		elif vis_imgs.size() >= 2:
			var n_imgs := vis_imgs.size()
			var decoded: Array = []
			decoded.resize(n_imgs)
			var gid := WorkerThreadPool.add_group_task(func(ti: int):
				var p_str: String = vis_imgs[ti]["path"]
				var im := Image.load_from_file(p_str)
				if im != null and not im.is_empty():
					if not im.is_compressed() and not im.has_mipmaps():
						im.generate_mipmaps()
					decoded[ti] = im
			, n_imgs, -1, true)
			WorkerThreadPool.wait_for_group_task_completion(gid)
			for ii in range(n_imgs):
				var item: NoteImage = vis_imgs[ii]["item"]
				var im = decoded[ii]
				if im is Image and not (im as Image).is_empty():
					item.texture = NoteImage.make_mipmapped_texture(item.cropped(im as Image))
				else:
					_lose(item)

	if not _lost_items.is_empty():
		var n_lost := _lost_items.size()
		_say_later.call_deferred("%d %s not on this device yet" % [n_lost, "picture is" if n_lost == 1 else "pictures or pages are"])
	_content_dirty = false
	_saved_state_sig = _capture_state_sig()
	_last_saved_origin = origin
	_last_saved_zoom = zoom
	_invalidate_render_batches()
	_update_title_label()
	_refresh()
	if not pdf_pages_list.is_empty():
		_update_pdf_pages()
	else:
		_update_process_state()


# ---------------------------------------------------------------- Input & Gestures

func _input(event: InputEvent) -> void:
	if _handle_popup_toolbar_input(event):
		return
	if _sel_color_popup != null and _sel_color_popup.visible:
		var dismiss_check: bool = (
			(event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION)
			or (event is InputEventScreenTouch and event.pressed and not event.is_canceled())
		)
		if dismiss_check:
			var gp: Vector2 = (event as InputEventScreenTouch).position if event is InputEventScreenTouch else ((event as InputEventMouseButton).global_position if (event as InputEventMouseButton).global_position != Vector2.ZERO else get_global_mouse_position())
			var inside_pop := _sel_color_popup.get_global_rect().has_point(gp)
			var inside_anc := _sel_color_anchor != null and is_instance_valid(_sel_color_anchor) and _sel_color_anchor.is_visible_in_tree() and _sel_color_anchor.get_global_rect().has_point(gp)
			if not inside_pop and not inside_anc:
				_hide_sel_color_popup()
	if _tf_font_popup != null and _tf_font_popup.visible:
		var dismiss_fp: bool = (
			(event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION)
			or (event is InputEventScreenTouch and event.pressed and not event.is_canceled())
		)
		if dismiss_fp:
			var gp_f: Vector2 = (event as InputEventScreenTouch).position if event is InputEventScreenTouch else ((event as InputEventMouseButton).global_position if (event as InputEventMouseButton).global_position != Vector2.ZERO else get_global_mouse_position())
			var inside_fp := _tf_font_popup.get_global_rect().has_point(gp_f)
			var inside_fanc := _tf_font_anchor != null and is_instance_valid(_tf_font_anchor) and _tf_font_anchor.is_visible_in_tree() and _tf_font_anchor.get_global_rect().has_point(gp_f)
			if not inside_fp and not inside_fanc:
				_hide_tf_font_popup()

	if drag_duplicate_active:
		if event is InputEventMouseMotion:
			if event.device == InputEvent.DEVICE_ID_EMULATION:
				return
			if not selected_strokes.is_empty() and _detached_selected_strokes.is_empty():
				_ensure_render_batches()
				_detach_selected_strokes_for_edit()
			var gpos: Vector2 = event.global_position if event.global_position != Vector2.ZERO else event.position
			if not get_global_rect().has_point(gpos):
				drag_duplicate_moved_global.emit(self, gpos)
				if not drag_duplicate_active:
					get_viewport().set_input_as_handled()
					return
			var wp := to_world(from_global(gpos))
			selection_move_offset = _snapped_move(wp - selection_drag_start)
			selection_transform = Transform2D.IDENTITY.translated(selection_move_offset)
			selection_rect.position = selection_initial_rect.position + selection_move_offset
			_schedule_selection_edit()
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if event.device == InputEvent.DEVICE_ID_EMULATION:
				return
			_finish_drag_duplicate()
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventScreenDrag:
			if _drag_dup_touch_index != -1 and event.index != _drag_dup_touch_index:
				return
			if not selected_strokes.is_empty() and _detached_selected_strokes.is_empty():
				_ensure_render_batches()
				_detach_selected_strokes_for_edit()
			var gpos: Vector2 = event.position
			if not get_global_rect().has_point(gpos):
				drag_duplicate_moved_global.emit(self, gpos)
				if not drag_duplicate_active:
					get_viewport().set_input_as_handled()
					return
			var wp := to_world(from_global(event.position))
			selection_move_offset = _snapped_move(wp - selection_drag_start)
			selection_transform = Transform2D.IDENTITY.translated(selection_move_offset)
			selection_rect.position = selection_initial_rect.position + selection_move_offset
			_schedule_selection_edit()
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventScreenTouch and (not event.pressed or event.is_canceled()):
			if _drag_dup_touch_index != -1 and event.index != _drag_dup_touch_index:
				return
			_finish_drag_duplicate()
			get_viewport().set_input_as_handled()
			return

	elif selection_drag_mode == 1 and _has_selection():
		if event is InputEventMouseMotion:
			if event.device != InputEvent.DEVICE_ID_EMULATION:
				var gpos: Vector2 = event.global_position if event.global_position != Vector2.ZERO else event.position
				if not get_global_rect().has_point(gpos):
					drag_move_moved_global.emit(self, gpos, -1)
					if selection_drag_mode == 0:
						get_viewport().set_input_as_handled()
						return
		elif event is InputEventScreenDrag:
			var matches_touch: bool = (
				(_stylus_touch_idx != -1 and event.index == _stylus_touch_idx)
				or (_finger_drawing and event.index == _finger_draw_touch_idx)
				or (touch_drag_selection and active_touches.has(event.index))
			)
			if matches_touch and not get_global_rect().has_point(event.position):
				drag_move_moved_global.emit(self, event.position, event.index)
				if selection_drag_mode == 0:
					get_viewport().set_input_as_handled()
					return

	if event is InputEventScreenTouch:
		if not event.pressed or event.is_canceled():
			if _stylus_touch_idx != -1 and event.index == _stylus_touch_idx:
				last_pen_time_msec = Time.get_ticks_msec()
				_end_stylus_touch(from_global(event.position))
				_stylus_touch_idx = -1
				get_viewport().set_input_as_handled()
				return
			if _finger_drawing and event.index == _finger_draw_touch_idx and (event.is_canceled() or not get_global_rect().has_point(event.position)):
				active_touches.erase(event.index)
				touch_last_seen.erase(event.index)
				_finish_finger_draw_at(from_global(event.position))
				if active_touches.is_empty():
					_finger_gesture_lock = false
				get_viewport().set_input_as_handled()
				return
			active_touches.erase(event.index)
			touch_last_seen.erase(event.index)
			if active_touches.size() < 2:
				gesture_initial_dist = 0.0


## How hard the pen is pressed right now, as it reports it.
static var pen_pressure := 0.0
static var pen_pressure_msec := -10000


## What the pen does while it draws, 0 to 1, before any curve. -1: nothing.
func live_input(k: String) -> float:
	if live == null:
		return -1.0
	return clampf(_stroke_speed_px / Tuning.speed_full, 0.0, 1.0) if k == "speed" else clampf(_stroke_tilt.length() * Tuning.tilt_gain, 0.0, 1.0)


static func note_pressure(raw: float) -> void:
	if raw > 0.0 and raw < 0.9999:
		pen_pressure = raw
		pen_pressure_msec = Time.get_ticks_msec()


func _gui_input(event: InputEvent) -> void:
	event = _as_view(event)
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		note_pressure(event.pressure)
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		return

	if event is InputEventMouseMotion:
		if OS.get_name() == "Android" or _is_pen_pressure(event.pressure) or event.pen_inverted or event.tilt.length_squared() > 0.0001:
			_android_stylus_hover_pos = event.position
			_android_stylus_hover_msec = Time.get_ticks_msec()
			_android_stylus_hover_pressure = event.pressure

	if IOSBridge.is_available() and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		IOSBridge.poll_udp_now()

	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		canvas_activated.emit()
	elif not is_active_canvas and event is InputEventMouseMotion and (_is_pen_pressure(event.pressure) or event.pen_inverted):
		canvas_activated.emit()

	if event is InputEventMouseMotion:
		if _is_pen_pressure(event.pressure) or event.pen_inverted:
			last_pen_time_msec = Time.get_ticks_msec()

	if stamp_tex != null and _stamp_input(event):
		accept_event()
		return
	if picks_layer and _pick_layer(event):
		accept_event()
		return
	if aids.input(event):
		accept_event()
		return
	if text_pick.wants_input() and text_pick.input(event):
		accept_event()
		return

	if event is InputEventScreenTouch:
		_handle_screen_touch(event)
		accept_event()
		return
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event)
		accept_event()
		return
	elif event is InputEventPanGesture:
		_stop_pan_inertia(true)
		origin += event.delta * 8.0 / zoom
		_refresh_navigation()
		return
	elif event is InputEventMagnifyGesture:
		if Tuning.zoom_lock < 0.5:
			_zoom_at(event.position, event.factor)
		return

	if not active_touches.is_empty() or Time.get_ticks_msec() - last_touch_time_msec < 50:
		if event is InputEventMouseMotion:
			if not _is_pen_pressure(event.pressure):
				return

	if event is InputEventMouseMotion:
		_on_motion(event)
	elif event is InputEventMouseButton:
		var pen_like: bool = event.button_index == MOUSE_BUTTON_LEFT and not panning
		if pen_like and event.pressed:
			pen_taps.down(event.position)
		if pen_like and not event.pressed and pen_taps.fired:
			pen_taps.fired = false
			return
		_on_button(event)
		if pen_like and not event.pressed:
			pen_taps.up(event.position)


const Keymap := preload("res://keymap.gd")
const Rewet := preload("res://rewet.gd")
const PageAids := preload("res://page_aids.gd")
var aids := PageAids.new(self)


## Gives strokes other looks, as one step to undo. list: [[stroke, old look, new look], ...]
func change_looks(list: Array) -> void:
	if list.is_empty():
		return
	undo_stack.append({"type": "look_change", "list": list})
	redo_stack.clear()
	_refresh_erase_mask(_set_looks(list, 2))


func _set_looks(list: Array, which: int) -> int:
	var mask := 0
	for e: Array in list:
		var s: Stroke = e[0]
		s.look = e[which]
		s._stale = true
		s._reset_incremental_bake()
		mask |= _mark_stroke_chunk_dirty(s)
	return mask


## Puts finished things on the page and selects them. at is added to their places.
func insert_items(new_strokes: Array, new_texts: Array, at: Vector2) -> void:
	_clear_selection()
	var gid := "g_%d_%d" % [Time.get_ticks_usec(), randi() % 100000] if new_strokes.size() + new_texts.size() > 1 else ""
	selected_strokes = []
	selected_texts = []
	selected_images = []
	for s: Stroke in new_strokes:
		s.group_id = gid
		s.layer_id = _open_layer_id()
		s.translate(at)
		s.finalize()
		strokes.append(s)
		draw_order.append(s)
		selected_strokes.append(s)
	for t: NoteText in new_texts:
		t.group_id = gid
		t.layer_id = _open_layer_id()
		t.position += at
		texts.append(t)
		draw_order.append(t)
		selected_texts.append(t)
	_set_tool_quietly(Tool.LASSO_SELECT)
	_recalculate_selection_bounds()
	undo_stack.append({"type": "paste_selection", "strokes": new_strokes.duplicate(), "images": [], "texts": new_texts.duplicate()})
	redo_stack.clear()
	_invalidate_render_batches()
	_refresh()
	tool_changed.emit()


## Adds finished things without selecting them. One step to undo.
func add_items(new_strokes: Array[Stroke], new_texts: Array[NoteText]) -> void:
	var gid := "g_%d_%d" % [Time.get_ticks_usec(), randi() % 100000] if new_strokes.size() + new_texts.size() > 1 else ""
	for s in new_strokes:
		s.group_id = gid
		s.layer_id = _open_layer_id()
		strokes.append(s)
		draw_order.append(s)
	for t in new_texts:
		t.group_id = gid
		t.layer_id = _open_layer_id()
		texts.append(t)
		draw_order.append(t)
	undo_stack.append({"type": "paste_selection", "strokes": new_strokes.duplicate(), "images": [], "texts": new_texts.duplicate()})
	redo_stack.clear()
	_invalidate_render_batches()
	_refresh()


func _set_tool_quietly(t: Tool) -> void:
	aids.special = ""
	current_tool = t


## The selected ink as the shape of a brush, or "" if it can't be one.
func selection_as_shape() -> String:
	var all := PackedVector2Array()
	for detail in [0.0, 0.5, 1.5]:
		all.clear()
		for s in selected_strokes:
			if s.is_highlighter:
				continue
			var n := _clone_stroke(s)
			if n.shape_type == "" and detail > 0.0:
				var ps := PackedVector2Array()
				var ws := PackedFloat32Array()
				for i in _rdp_simplify_indices(n.points, detail * n.widths[0] * 0.3):
					ps.append(n.points[i])
					ws.append(n.widths[i])
				n.points = ps
				n.widths = ws
				n._stale = true
			n.ensure_tris()
			if n.cached_extra_color_tris.any(func(e: Dictionary) -> bool: return e.has("cust")):
				# Painted strokes have no outline of their own, only the plain line does.
				n.look = {}
				n.cached_extra_color_tris = []
				n._stale = true
			all.append_array(n.ensure_tris())
			for e in n.cached_extra_color_tris:
				all.append_array(e["tris"])
			if n.fill_alpha > 0.001:
				all.append_array(n.ensure_fill_tris())
		if all.size() <= 1800:
			break
	return InkBrush.pack_art(all)


## The topmost ink at a place.
func stroke_at(wp: Vector2) -> Stroke:
	var near := _items_near(wp, 12.0 / zoom)
	for i in range(near.size() - 1, -1, -1):
		if near[i] is Stroke and not near[i].is_highlighter and near[i].hit_select_click(wp, 2.0 / zoom):
			return near[i]
	return null


# The copies that symmetry makes of a finished stroke. They belong to it when undoing.
func _add_copies(s: Stroke) -> int:
	var extra := aids.mirrored(s)
	if extra.is_empty():
		return 0
	undo_stack[-1] = {"type": "paste_selection", "quiet": true, "strokes": [s] + extra, "images": [], "texts": []}
	var mask := 0
	for n: Stroke in extra:
		n.layer_id = s.layer_id
		strokes.append(n)
		if n.is_highlighter:
			_insert_highlight_in_draw_order(n)
		else:
			draw_order.append(n)
		mask |= _append_stroke_to_batches(n)
	return mask


# ---- Stamping: while a sticker is ready, each tap puts one down where the finger lets go.

var stamp_tex: Texture2D = null
var stamp_size := Vector2(100, 100)
var _stamp_at := Vector2.INF
var _stamp_first: InputEventScreenTouch = null


func set_stamp(tex: Texture2D, world_size := Vector2(100, 100)) -> void:
	stamp_tex = tex
	stamp_size = world_size
	_stamp_at = Vector2.INF
	_stamp_first = null
	if tex != null:
		_clear_selection()
	overlay.queue_redraw()


func _stamp_input(ev: InputEvent) -> bool:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if _stamp_first == null and active_touches.is_empty():
				_stamp_first = ev.duplicate()
				_stamp_at = ev.position
				overlay.queue_redraw()
				return true
			if _stamp_first != null:
				# A second finger means moving the page: the first one was never a tap.
				var first := _stamp_first
				_stamp_first = null
				_stamp_at = Vector2.INF
				overlay.queue_redraw()
				_handle_screen_touch(first)
			return false
		if _stamp_first == null or ev.index != _stamp_first.index:
			return false
		_stamp_first = null
		_stamp_at = Vector2.INF
		if not ev.is_canceled() and Rect2(Vector2.ZERO, view_px).has_point(ev.position):
			stamp_placed.emit(to_world(ev.position))
		overlay.queue_redraw()
		return true
	if ev is InputEventScreenDrag:
		if _stamp_first == null or ev.index != _stamp_first.index:
			return false
		_stamp_at = ev.position
		overlay.queue_redraw()
		return true
	if not active_touches.is_empty() or _stamp_first != null:
		return ev is InputEventMouse
	if ev is InputEventMouseMotion:
		if panning or space_down:
			return false
		_stamp_at = ev.position
		overlay.queue_redraw()
		return true
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not space_down:
		if ev.pressed:
			stamp_placed.emit(to_world(ev.position))
		return true
	return false


func _handle_screen_touch(e: InputEventScreenTouch) -> void:
	last_touch_time_msec = Time.get_ticks_msec()
	if e.pressed and not e.is_canceled():
		_stop_pan_inertia(false)

	if _stylus_touch_idx != -1:
		if e.index == _stylus_touch_idx:
			if not e.pressed or e.is_canceled():
				last_pen_time_msec = Time.get_ticks_msec()
				_end_stylus_touch(e.position)
				_stylus_touch_idx = -1
				_snap_modifier_touches.clear()
				return
			force_end_stuck_stylus()
		else:
			var stale_stylus := false
			if e.pressed and not e.is_canceled() and IOSBridge.is_available():
				var ios_age := (Time.get_ticks_msec() - IOSBridge.pencil_last_msec) if IOSBridge.pencil_last_msec > 0 else 999999
				if IOSBridge.is_pencil_touch_near(glass_global(e.position), get_viewport_rect().size) or (not IOSBridge.pencil_active and ios_age > 120 and ios_age < 2000):
					stale_stylus = true
			if stale_stylus:
				force_end_stuck_stylus()
			else:
				# Simultaneous finger held while stylus draws/edits a shape acts as Shift/Snap modifier.
				if e.pressed and not e.is_canceled():
					if line_active or _shape_snapped or selection_drag_mode == 3 or selection_drag_mode == 4:
						_snap_modifier_touches[e.index] = true
						_reapply_active_shape_snap()
				else:
					if _snap_modifier_touches.has(e.index):
						_snap_modifier_touches.erase(e.index)
						_reapply_active_shape_snap()
				return

	if e.pressed and not e.is_canceled() and IOSBridge.is_available():
		var vp_sz := get_viewport_rect().size
		if IOSBridge.is_pencil_touch_near(glass_global(e.position), vp_sz):
			last_pen_time_msec = Time.get_ticks_msec()
			_cancel_touch_hold()
			_snap_modifier_touches.clear()
			if not active_touches.is_empty():
				for tidx in active_touches.keys():
					if tidx != e.index:
						_snap_modifier_touches[tidx] = true
			active_touches.clear()
			touch_last_seen.clear()
			_finger_drawing = false
			_finger_erase_pending = false
			_finger_gesture_lock = false
			_stylus_touch_idx = e.index
			_begin_stylus_touch(e.position, IOSBridge.pencil_pressure)
			return

	if e.pressed and not e.is_canceled() and OS.get_name() == "Android":
		var hover_age := Time.get_ticks_msec() - _android_stylus_hover_msec
		if hover_age <= 350 and e.position.distance_to(_android_stylus_hover_pos) <= 72.0:
			last_pen_time_msec = Time.get_ticks_msec()
			_cancel_touch_hold()
			_snap_modifier_touches.clear()
			if not active_touches.is_empty():
				for tidx in active_touches.keys():
					if tidx != e.index:
						_snap_modifier_touches[tidx] = true
			active_touches.clear()
			touch_last_seen.clear()
			_finger_drawing = false
			_finger_erase_pending = false
			_finger_gesture_lock = false
			_stylus_touch_idx = e.index
			_begin_stylus_touch(e.position, _android_stylus_hover_pressure if _android_stylus_hover_pressure > 0.0 else 0.5)
			return

	if _snap_modifier_touches.has(e.index):
		if not e.pressed or e.is_canceled():
			_snap_modifier_touches.erase(e.index)
			_reapply_active_shape_snap()
		return

	if _ignored_edge_touches.has(e.index):
		if not e.pressed or e.is_canceled():
			_ignored_edge_touches.erase(e.index)
		return
	if e.pressed and not e.is_canceled() and OS.get_name() == "iOS":
		var vp_h := get_viewport_rect().size.y
		var gy := glass_global(e.position).y
		if vp_h > 100.0 and gy >= vp_h - IOS_BOTTOM_EDGE_IGNORE_PX:
			_ignored_edge_touches[e.index] = true
			return

	if Time.get_ticks_msec() - last_pen_time_msec < palm_rejection_ms:
		if _finger_drawing or live != null:
			_cancel_live_drawing()
		_cancel_touch_hold()
		fingers.cancel()
		active_touches.clear()
		touch_last_seen.clear()
		_touch_gesture_max_fingers = 0
		_touch_gesture_start_pos.clear()
		_touch_gesture_moved = false
		_finger_drawing = false
		_finger_erase_pending = false
		_finger_gesture_lock = false
		return

	if finger_draw_mode or current_tool == Tool.SCREENSHOT or screenshot_drag_active:
		_handle_finger_draw_touch(e)
		return

	_cancel_live_drawing()

	if e.pressed and not e.is_canceled():
		active_touches[e.index] = e.position
		touch_last_seen[e.index] = Time.get_ticks_msec()
		if active_touches.size() == 1:
			_touch_gesture_max_fingers = 1
			_touch_gesture_start_msec = Time.get_ticks_msec()
			fingers.cancel()
			_touch_gesture_start_pos.clear()
			_touch_gesture_moved = false
			_touch_hold_fired = false
			_touch_hold_pos = e.position
		else:
			_cancel_touch_hold()
		_touch_gesture_start_pos[e.index] = e.position
		_touch_gesture_max_fingers = maxi(_touch_gesture_max_fingers, active_touches.size())

		single_touch_dragging = true
		if touch_context_menu != null and touch_context_menu.visible:
			_hide_touch_context_menu()

		if active_touches.size() == 1:
			_reset_pan_samples()
			single_touch_start_pos = e.position
			_stylus_pre_pan_origin = origin
			single_touch_dragging = false
			touch_drag_selection = false
			touch_drag_handle = -1
			_text_live_reflow_active = false

			var has_selection := _has_selection()
			if has_selection:
				if selection_drag_mode == 0:
					_recompute_selection_rect_only()
				var wp := to_world(e.position)
				var sh := _get_selected_editable_shape()
				if sh != null:
					var sh_idx := _hit_shape_handle(sh, e.position)
					if sh_idx != -1:
						_selected_grid_line_axis = ""
						_selected_grid_line_idx = -1
						touch_drag_handle = sh_idx
						selection_drag_mode = 4
						selection_drag_handle = sh_idx
						selection_drag_start = wp
						selection_initial_rect = selection_rect
						_cache_selection_original_data()
						_handle_curve_insert_handle_press(sh, sh_idx)
						touch_drag_handle = selection_drag_handle
						if sh.shape_type == "curve" and sh_idx < sh.shape_control_points.size():
							_start_curve_corner_hold(sh, sh_idx, e.position)
						_update_selection_menu()
					elif sh.shape_type == "grid" and not _hit_grid_interior_line(sh, e.position).is_empty():
						var ghit := _hit_grid_interior_line(sh, e.position)
						_selected_grid_line_axis = str(ghit["axis"])
						_selected_grid_line_idx = int(ghit["index"])
						sh.ensure_explicit_grid_fracs()
						var gh_id := (1000 if _selected_grid_line_axis == "row" else 2000) + _selected_grid_line_idx
						touch_drag_handle = gh_id
						selection_drag_mode = 4
						selection_drag_handle = gh_id
						selection_drag_start = wp
						selection_initial_rect = selection_rect
						_cache_selection_original_data()
						_update_selection_menu()
						_sync_popup_color_swatches()
						overlay.queue_redraw()
					elif _is_point_on_editable_shape(sh, wp):
						_selected_grid_line_axis = ""
						_selected_grid_line_idx = -1
						touch_drag_selection = true
						selection_drag_mode = 1
						selection_drag_start = wp
						selection_initial_rect = selection_rect
						selection_move_offset = Vector2.ZERO
						_cache_selection_original_data()
						_update_selection_menu()
					elif _is_in_selection_rotate_zone(e.position):
						touch_drag_handle = -2
						selection_drag_mode = 3
						selection_drag_handle = -2
						selection_drag_start = wp
						selection_initial_rect = selection_rect
						selection_rot_pivot = sh.shape_center
						selection_initial_angle = (wp - selection_rot_pivot).angle()
						_cache_selection_original_data()
						_update_selection_menu()
				else:
					var handle_idx := _hit_selection_handle(e.position)
					if handle_idx != -1:
						touch_drag_handle = handle_idx
						if handle_idx == 8:
							selection_drag_mode = 3
							selection_drag_handle = 8
							selection_drag_start = wp
							selection_initial_rect = selection_rect
							selection_rot_pivot = selection_rect.get_center()
							selection_initial_angle = (wp - selection_rot_pivot).angle()
						else:
							selection_drag_mode = 2
							selection_drag_handle = handle_idx
							selection_drag_start = wp
							selection_initial_rect = selection_rect
							selection_initial_box_world = _get_selection_box_world_rect()
							selection_live_box_world = selection_initial_box_world
						_cache_selection_original_data()
						_update_selection_menu()
					elif _get_selection_screen_rect().has_point(e.position):
						touch_drag_selection = true
						selection_drag_mode = 1
						selection_drag_start = wp
						selection_initial_rect = selection_rect
						selection_move_offset = Vector2.ZERO
						_cache_selection_original_data()
						_update_selection_menu()
					elif _is_in_selection_rotate_zone(e.position):
						touch_drag_handle = -2
						selection_drag_mode = 3
						selection_drag_handle = -2
						selection_drag_start = wp
						selection_initial_rect = selection_rect
						selection_rot_pivot = selection_rect.get_center()
						selection_initial_angle = (wp - selection_rot_pivot).angle()
						_cache_selection_original_data()
						_update_selection_menu()

			if touch_drag_handle == -1 and _touch_hold_timer != null:
				_hold_slop = Tuning.hold_slop if not touch_drag_selection else Tuning.drag_start + 2.0
				_touch_hold_timer.start(touch_hold_menu_delay if not touch_drag_selection else 0.45)

		elif active_touches.size() >= 2:
			if _finger_drawing and not _finger_gesture_lock and e.index != _finger_draw_touch_idx and (line_active or _shape_snapped or selection_drag_mode == 3 or selection_drag_mode == 4):
				active_touches.erase(e.index)
				touch_last_seen.erase(e.index)
				_snap_modifier_touches[e.index] = true
				_reapply_active_shape_snap()
				return
			_stop_pan_inertia(true)
			_cancel_touch_hold()
			touch_drag_selection = false
			touch_drag_handle = -1
			_text_live_reflow_active = false
			if selection_drag_mode != 0:
				selection_drag_mode = 0
				selection_drag_handle = -1
				selection_live_box_world = Rect2()
				selection_transform = Transform2D.IDENTITY
				selection_orig_strokes_data.clear()
				selection_orig_images_data.clear()
				selection_orig_texts_data.clear()
				_end_selection_live_proxy()
				_refresh()
			_finger_landed()
			_begin_pinch()
	else:
		_cancel_touch_hold()
		var was_dragging := single_touch_dragging
		if _touch_gesture_start_pos.has(e.index) and e.position.distance_to(_touch_gesture_start_pos[e.index]) > Tuning.tap_move:
			_touch_gesture_moved = true
		active_touches.erase(e.index)
		touch_last_seen.erase(e.index)
		if _finger_left():
			return

		if _touch_hold_fired:
			if active_touches.is_empty():
				_touch_hold_fired = false
			return

		if touch_drag_selection or touch_drag_handle != -1:
			var tap_edit_txt: NoteText = null
			if touch_drag_selection and selection_drag_mode == 1 and not _text_live_reflow_active and e.position.distance_to(single_touch_start_pos) <= Tuning.drag_start and _is_only_texts_selected() and selected_texts.size() == 1:
				selection_transform = Transform2D.IDENTITY
				tap_edit_txt = selected_texts[0]
			if _text_live_reflow_active:
				_text_live_reflow_active = false
				_recalculate_selection_bounds()
				_record_transform_undo()
			elif selection_drag_mode == 4:
				_cancel_curve_corner_hold()
				_commit_curve_close_snap_if_pending()
				_recalculate_selection_bounds()
				_record_transform_undo()
			elif selection_transform != Transform2D.IDENTITY:
				_commit_selection_transform()
				_record_transform_undo()

			selection_drag_mode = 0
			selection_drag_handle = -1
			selection_live_box_world = Rect2()
			touch_drag_selection = false
			touch_drag_handle = -1
			_text_live_reflow_active = false
			selection_orig_strokes_data.clear()
			selection_orig_images_data.clear()
			selection_orig_texts_data.clear()
			_end_selection_live_proxy()
			if tap_edit_txt != null and _register_or_trigger_text_double_tap(tap_edit_txt, e.position):
				return
			_update_selection_menu()
			_refresh()
			return

		if active_touches.is_empty():
			var max_f := _touch_gesture_max_fingers
			var elapsed := Time.get_ticks_msec() - _touch_gesture_start_msec
			var moved := _touch_gesture_moved
			_touch_gesture_max_fingers = 0
			_touch_gesture_start_pos.clear()
			_touch_gesture_moved = false
			if e.is_canceled():
				_stop_pan_inertia(true)
				if was_dragging and max_f <= 1:
					origin = _stylus_pre_pan_origin
					_refresh_navigation()
				return
			if max_f >= 2 and not moved and elapsed <= Tuning.tap_ms and _run_tap([tap2_action, tap3_action, tap4_action, tap5_action][clampi(max_f, 2, 5) - 2], e.position):
				return
			if max_f <= 1 and not was_dragging and e.position.distance_to(single_touch_start_pos) <= Tuning.drag_start:
				_handle_touch_tap(e.position)
			elif was_dragging and max_f == 1:
				_launch_pan_inertia()
			else:
				_reset_pan_samples()

		if active_touches.size() >= 2:
			_begin_pinch()
		else:
			gesture_initial_dist = 0.0

	_refresh()


# Where the first two fingers really are, whatever the page does below them
func _two_fingers() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: Variant in active_touches.keys().slice(0, 2):
		out.append(_glass_at.get(i, to_glass(active_touches[i])))
	return out


# Two fingers move, zoom and, where that is on, turn the page.
func _pinch_moved() -> void:
	if gesture_initial_dist <= 1.0:
		return
	var g := _two_fingers()
	var dist := maxf(10.0, g[0].distance_to(g[1]))
	var mid := (g[0] + g[1]) * 0.5
	if absf(dist - gesture_initial_dist) > 8.0 or mid.distance_to(gesture_initial_mid) > 10.0:
		_touch_gesture_moved = true
	zoom = _pinched(gesture_initial_zoom, dist / gesture_initial_dist)
	if can_turn and dist > 70.0:
		var by := angle_difference(_pinch_angle, (g[1] - g[0]).angle())
		if not _pinch_turns and absf(by) > TURN_FROM:
			_pinch_turns = true
			_touch_gesture_moved = true
			_pinch_angle += TURN_FROM * signf(by)
			by -= TURN_FROM * signf(by)
		if _pinch_turns:
			var to := _pinch_turn + by
			var straight := snappedf(to, PI * 0.5)
			if absf(to - straight) < 0.07:
				if absf(angle_difference(_turned, straight)) > 0.001:
					Motion.buzz(8)
				to = straight
			_set_view_turn(to, true)
			for i: Variant in active_touches:
				if _glass_at.has(i):
					active_touches[i] = to_view(_glass_at[i])
	origin = _pinch_world - to_view(mid) / zoom
	_stop_pan_inertia(true)
	if _pinch_turns:
		_after_turn()
	else:
		_refresh_navigation()


# Two fingers start to move the page. Each time a finger comes or goes it starts anew.
func _begin_pinch() -> void:
	var g := _two_fingers()
	var p1 := g[0]
	var p2 := g[1]
	_pinch_angle = (p2 - p1).angle()
	_pinch_turn = _turned
	_pinch_turns = false
	gesture_initial_dist = maxf(10.0, p1.distance_to(p2))
	gesture_initial_zoom = zoom
	gesture_initial_mid = (p1 + p2) * 0.5
	gesture_initial_origin = origin
	_pinch_world = to_world(to_view(gesture_initial_mid))


# One more finger landed. Fingers never land at once, so what the first two did in between is taken back.
func _finger_landed() -> void:
	var n := active_touches.size()
	if n >= 3 and gesture_initial_dist > 1.0 and Time.get_ticks_msec() - _touch_gesture_start_msec < 350:
		zoom = gesture_initial_zoom
		origin = gesture_initial_origin
		_refresh_navigation()
	var mid := Vector2.ZERO
	for p: Vector2 in active_touches.values():
		mid += p / n
	fingers.down(n, to_glass(mid), get_tree(), touch_hold_menu_delay + 0.1)


# True when a gesture with several fingers keeps the movement for itself.
func _fingers_took(e: InputEventScreenDrag) -> bool:
	var was_free := fingers._free
	if fingers.moved(e.relative.rotated(_turned)):
		if fingers.kind != "":
			_touch_gesture_moved = true
			_cancel_live_drawing()
		return true
	if fingers._free and not was_free and active_touches.size() >= 2:
		_begin_pinch()
	return false


# A finger left. True while the gesture still has the others.
func _finger_left() -> bool:
	if not fingers.up(active_touches.size()):
		return false
	gesture_initial_dist = 0.0
	if active_touches.is_empty():
		_touch_gesture_max_fingers = 0
		_touch_gesture_start_pos.clear()
		_touch_gesture_moved = false
		_touch_hold_fired = false
		_finger_drawing = false
		_finger_erase_pending = false
		_finger_gesture_lock = false
		_reset_pan_samples()
	return true


func _handle_screen_drag(e: InputEventScreenDrag) -> void:
	last_touch_time_msec = Time.get_ticks_msec()

	if _stylus_touch_idx != -1:
		if e.index == _stylus_touch_idx:
			var drag_has_native_stylus := e.pen_inverted or (e.tilt.length_squared() > 0.0001) or (OS.get_name() != "Android" and _is_pen_pressure(e.pressure))
			var ios_pencil_age := (Time.get_ticks_msec() - IOSBridge.pencil_last_msec) if IOSBridge.pencil_last_msec > 0 else 999999
			if IOSBridge.is_available() and not drag_has_native_stylus and not IOSBridge.pencil_active and ios_pencil_age > 120 and ios_pencil_age < 2000:
				force_end_stuck_stylus()
			else:
				last_pen_time_msec = Time.get_ticks_msec()
				var p := e.pressure if e.pressure > 0.0 else (IOSBridge.pencil_pressure if IOSBridge.pencil_active else 0.5)
				pen_inverted = e.pen_inverted
				_drag_stylus_touch(e.position, p, e.tilt)
				return
		else:
			return

	if _ignored_edge_touches.has(e.index) or _snap_modifier_touches.has(e.index):
		return

	var is_screen_stylus := e.pen_inverted or (e.tilt.length_squared() > 0.0001) or (IOSBridge.is_available() and IOSBridge.is_pencil_touch_near(glass_global(e.position), get_viewport_rect().size))
	if not is_screen_stylus and OS.get_name() != "Android":
		is_screen_stylus = _is_pen_pressure(e.pressure)
	elif not is_screen_stylus and OS.get_name() == "Android":
		var st_p: Vector2 = _touch_gesture_start_pos.get(e.index, e.position)
		if (Time.get_ticks_msec() - _android_stylus_hover_msec <= 450) and (st_p.distance_to(_android_stylus_hover_pos) <= 72.0 or e.position.distance_to(_android_stylus_hover_pos) <= 72.0):
			is_screen_stylus = true
	if not finger_draw_mode and active_touches.size() <= 1 and is_screen_stylus:
		last_pen_time_msec = Time.get_ticks_msec()
		pen_inverted = e.pen_inverted
		var panned := false
		if active_touches.size() <= 1 and not origin.is_equal_approx(_stylus_pre_pan_origin):
			origin = _stylus_pre_pan_origin
			panned = true
		var start_p: Vector2 = _touch_gesture_start_pos.get(e.index, e.position)
		_touch_gesture_start_pos.clear()
		_touch_gesture_max_fingers = 0
		_touch_gesture_moved = false
		_cancel_touch_hold()
		active_touches.clear()
		touch_last_seen.clear()
		single_touch_dragging = false
		touch_drag_selection = false
		touch_drag_handle = -1
		_stylus_touch_idx = e.index
		var p0 := e.pressure if e.pressure > 0.0 else (IOSBridge.pencil_pressure if IOSBridge.pencil_active else 0.5)
		_begin_stylus_touch(start_p, p0)
		_drag_stylus_touch(e.position, p0, e.tilt)
		if panned:
			_refresh_navigation()
		else:
			_refresh_live_stroke()
		return

	if Time.get_ticks_msec() - last_pen_time_msec < palm_rejection_ms:
		_cancel_touch_hold()
		active_touches.clear()
		touch_last_seen.clear()
		_finger_drawing = false
		_finger_erase_pending = false
		return

	var now := Time.get_ticks_msec()
	active_touches[e.index] = e.position
	touch_last_seen[e.index] = now
	if _touch_gesture_start_pos.has(e.index) and e.position.distance_to(_touch_gesture_start_pos[e.index]) > Tuning.tap_move:
		_touch_gesture_moved = true
	if _touch_hold_pos.distance_to(e.position) > _hold_slop:
		_cancel_touch_hold()

	var stale_touches: Array = []
	for idx in active_touches.keys():
		if idx != e.index:
			if now - touch_last_seen.get(idx, 0) > 200:
				stale_touches.append(idx)
	for idx in stale_touches:
		active_touches.erase(idx)
		touch_last_seen.erase(idx)

	if _touch_hold_fired:
		return     # the menu is open; the finger that opened it is still resting there
	if _touch_gesture_max_fingers >= 2 and _fingers_took(e):
		return
	if finger_draw_mode or current_tool == Tool.SCREENSHOT or screenshot_drag_active:
		_handle_finger_draw_drag(e)
		return

	single_touch_dragging = true
	if touch_context_menu != null and touch_context_menu.visible:
		_hide_touch_context_menu()

	if active_touches.size() == 1:
		single_touch_dragging = true

		if touch_drag_selection and selection_drag_mode == 1:
			_detach_selected_strokes_for_edit()
			var wp := to_world(e.position)
			selection_move_offset = _snapped_move(wp - selection_drag_start)
			selection_transform = Transform2D.IDENTITY.translated(selection_move_offset)
			selection_rect.position = selection_initial_rect.position + selection_move_offset
			_schedule_selection_edit()
		elif touch_drag_handle != -1:
			_handle_lasso_select_motion(e.position)
		else:
			# A finger that rests is never quite still; that must not end the hold.
			var hold_left := _touch_hold_timer.time_left if _touch_hold_timer != null else 0.0
			_cancel_live_drawing()
			if hold_left > 0.0:
				_touch_hold_timer.start(hold_left)
			var pd := _filter_pan_delta(e.relative)
			origin -= pd / zoom
			if _touch_gesture_max_fingers <= 1:
				_record_pan_sample(-pd)
			else:
				_reset_pan_samples()
			_refresh_navigation()

	elif active_touches.size() >= 2:
		touch_drag_selection = false
		touch_drag_handle = -1
		_cancel_live_drawing()

		_pinch_moved()


func _handle_finger_draw_touch(e: InputEventScreenTouch) -> void:
	if e.pressed and not e.is_canceled():
		active_touches[e.index] = e.position
		touch_last_seen[e.index] = Time.get_ticks_msec()
		if active_touches.size() == 1:
			_touch_gesture_max_fingers = 1
			_touch_gesture_start_msec = Time.get_ticks_msec()
			fingers.cancel()
			_touch_gesture_start_pos.clear()
			_touch_gesture_moved = false
			_touch_hold_fired = false
			_touch_hold_pos = e.position
		else:
			_cancel_touch_hold()
		_touch_gesture_start_pos[e.index] = e.position
		_touch_gesture_max_fingers = maxi(_touch_gesture_max_fingers, active_touches.size())

		if touch_context_menu != null and touch_context_menu.visible:
			_hide_touch_context_menu()

		if active_touches.size() == 1 and not _finger_gesture_lock:
			if _is_editing_text():
				_commit_text_edit()
				if current_tool == Tool.TEXT:
					var hit_txt := _find_text_at(to_world(e.position))
					if hit_txt != null:
						_begin_edit_text(hit_txt)
					_refresh()
					return

			_finger_drawing = true
			_finger_draw_touch_idx = e.index
			_finger_erase_pending = false
			cursor_pos = e.position
			if _touch_hold_timer != null and current_tool != Tool.SCREENSHOT and current_tool != Tool.VERTICAL_SPACE and current_tool != Tool.TEXT:
				# While the finger draws, only one that truly rests opens the menu, a little later.
				_hold_slop = Tuning.drag_start + 2.0
				_touch_hold_timer.start(maxf(0.5, touch_hold_menu_delay * 1.6))

			if _lend_selection(e.position):
				_cancel_touch_hold()
			elif current_tool == Tool.LINE or (current_tool == Tool.HULL_HIGHLIGHTER and hull_highlighter_rect_mode):
				_begin_line(e.position)
				_refresh_live_stroke()
			elif current_tool == Tool.TEXT:
				_begin_text_drag(e.position)
				overlay.queue_redraw()
			elif current_tool == Tool.SCREENSHOT:
				_begin_screenshot_drag(e.position)
				overlay.queue_redraw()
			elif current_tool == Tool.VERTICAL_SPACE:
				_begin_vspace_drag(e.position)
			elif current_tool == Tool.LASSO_SELECT:
				_handle_lasso_select_press(e.position)
				if _touch_hold_timer != null:
					_hold_slop = Tuning.hold_slop
					if selection_drag_mode == 0 or selection_drag_mode == 1:
						_touch_hold_timer.start(touch_hold_menu_delay if selection_drag_mode == 0 else 0.45)
					else:
						_cancel_touch_hold()
				overlay.queue_redraw()
			elif current_tool == Tool.LASSO_ERASER or current_tool == Tool.HULL_HIGHLIGHTER:
				_begin_lasso(e.position)
				overlay.queue_redraw()
			elif _is_standard_erasing():
				_finger_erase_pending = true
				_finger_erase_start = e.position
				overlay.queue_redraw()
			else:
				_begin_stroke(e.position)
				pen_stroke = true
				pressure = 0.75
				_add_control(to_world(start_screen), _target_width())
				_hold_anchor_screen = e.position
				if hold_shape_enabled and _hold_shape_timer != null:
					_hold_shape_timer.start()
				_refresh_live_stroke()

		elif active_touches.size() >= 2:
			if _finger_drawing and not _finger_gesture_lock and e.index != _finger_draw_touch_idx and (line_active or _shape_snapped or selection_drag_mode == 3 or selection_drag_mode == 4):
				active_touches.erase(e.index)
				touch_last_seen.erase(e.index)
				_snap_modifier_touches[e.index] = true
				_reapply_active_shape_snap()
				return
			_stop_pan_inertia(true)
			_cancel_touch_hold()
			_finger_drawing = false
			_finger_erase_pending = false
			_finger_gesture_lock = true
			_cancel_live_drawing()
			if selection_drag_mode != 0:
				selection_drag_mode = 0
				selection_drag_handle = -1
				selection_live_box_world = Rect2()
				selection_transform = Transform2D.IDENTITY
				selection_orig_strokes_data.clear()
				selection_orig_images_data.clear()
				selection_orig_texts_data.clear()
				_end_selection_live_proxy()
			_finger_landed()
			_begin_pinch()
			_refresh()
	else:
		_cancel_touch_hold()
		if _touch_gesture_start_pos.has(e.index) and e.position.distance_to(_touch_gesture_start_pos[e.index]) > Tuning.tap_move:
			_touch_gesture_moved = true
		active_touches.erase(e.index)
		touch_last_seen.erase(e.index)
		if _finger_left():
			return

		if _touch_hold_fired:
			if active_touches.is_empty():
				_touch_hold_fired = false
				_finger_drawing = false
				_finger_erase_pending = false
				_finger_gesture_lock = false
			return

		if _finger_drawing and e.index == _finger_draw_touch_idx and not _finger_gesture_lock:
			_finish_finger_draw_at(e.position)

		if active_touches.is_empty():
			var max_f := _touch_gesture_max_fingers
			var elapsed := Time.get_ticks_msec() - _touch_gesture_start_msec
			var moved := _touch_gesture_moved
			_touch_gesture_max_fingers = 0
			_touch_gesture_start_pos.clear()
			_touch_gesture_moved = false
			_finger_drawing = false
			_finger_erase_pending = false
			_finger_gesture_lock = false
			_reset_pan_samples()
			if max_f >= 2 and not moved and elapsed <= Tuning.tap_ms and _run_tap([tap2_action, tap3_action, tap4_action, tap5_action][clampi(max_f, 2, 5) - 2], e.position):
				return
		elif active_touches.size() >= 2:
			_begin_pinch()
		else:
			gesture_initial_dist = 0.0


func _handle_finger_draw_drag(e: InputEventScreenDrag) -> void:
	if touch_context_menu != null and touch_context_menu.visible:
		_hide_touch_context_menu()

	if active_touches.size() == 1 and _finger_drawing and not _finger_gesture_lock and e.index == _finger_draw_touch_idx:
		cursor_pos = e.position
		if line_active:
			_update_line(e.position)
			_refresh_live_stroke()
		elif text_drag_active:
			text_drag_cur_world = to_world(e.position)
			overlay.queue_redraw()
		elif screenshot_drag_active:
			_update_screenshot_drag(e.position)
		elif vspace_active:
			_update_vspace_drag(e.position)
		elif current_tool == Tool.LASSO_SELECT and selection_drag_mode != 0:
			_handle_lasso_select_motion(e.position)
		elif lasso_active:
			_update_lasso_point(e.position)
		elif _finger_erase_pending:
			if e.position.distance_to(_finger_erase_start) > 4.0:
				_finger_erase_pending = false
				var m0 := _begin_erase(_finger_erase_start)
				var cur_w := to_world(e.position)
				var m1 := _erase_sweep(last_erase_world, cur_w)
				last_erase_world = cur_w
				_refresh_erase_mask(m0 | m1)
			else:
				overlay.queue_redraw()
		elif live_erasing:
			var cur_w := to_world(e.position)
			var mask := _erase_sweep(last_erase_world, cur_w)
			last_erase_world = cur_w
			_refresh_erase_mask(mask)
		elif live != null:
			var p := e.pressure if e.pressure > 0.0 else (IOSBridge.pencil_pressure if IOSBridge.pencil_active else -1.0)
			_extend_finger_stroke(e.position, p, e.tilt)
			if live != null:
				_refresh_live_stroke()
	elif active_touches.size() >= 2:
		_cancel_touch_hold()
		_finger_drawing = false
		_finger_erase_pending = false
		_finger_gesture_lock = true
		_cancel_live_drawing()

		_pinch_moved()


# With another tool in hand, what a finger selected can still be moved, turned and resized by the pen.
# For as long as it holds on, the selection tool takes over.
func _lend_selection(screen_p: Vector2) -> bool:
	_unlend()
	if not _has_selection() or current_tool == Tool.LASSO_SELECT or aids.special != "" or not _on_selection(screen_p):
		return false
	_lent = current_tool
	current_tool = Tool.LASSO_SELECT
	_handle_lasso_select_press(screen_p)
	overlay.queue_redraw()
	return true


func _unlend() -> void:
	if _lent >= 0:
		current_tool = _lent as Tool
		_lent = -1


func _on_selection(screen_p: Vector2) -> bool:
	var sh := _get_selected_editable_shape()
	if sh != null:
		return _hit_shape_handle(sh, screen_p) != -1 or _is_point_on_editable_shape(sh, to_world(screen_p)) or _is_in_selection_rotate_zone(screen_p)
	return _hit_selection_handle(screen_p) != -1 or _get_selection_screen_rect().has_point(screen_p) or _is_in_selection_rotate_zone(screen_p)


func _begin_stylus_touch(screen_p: Vector2, raw_pressure: float) -> void:
	note_pressure(raw_pressure)
	pen_taps.down(screen_p)
	if touch_context_menu != null and touch_context_menu.visible:
		_hide_touch_context_menu()
	if _is_editing_text():
		_commit_text_edit()
		if current_tool == Tool.TEXT:
			var hit_txt := _find_text_at(to_world(screen_p))
			if hit_txt != null:
				_begin_edit_text(hit_txt, to_world(screen_p))
			_refresh()
			return

	_stylus_erase_pending = false
	cursor_inside = true
	cursor_pos = screen_p
	if _lend_selection(screen_p):
		return

	if current_tool == Tool.LINE or (current_tool == Tool.HULL_HIGHLIGHTER and hull_highlighter_rect_mode):
		_begin_line(screen_p)
		_refresh_live_stroke()
	elif current_tool == Tool.TEXT:
		_begin_text_drag(screen_p)
		overlay.queue_redraw()
	elif current_tool == Tool.SCREENSHOT:
		_begin_screenshot_drag(screen_p)
		overlay.queue_redraw()
	elif current_tool == Tool.VERTICAL_SPACE:
		_begin_vspace_drag(screen_p)
	elif current_tool == Tool.LASSO_SELECT:
		_handle_lasso_select_press(screen_p)
		overlay.queue_redraw()
	elif current_tool == Tool.LASSO_ERASER or current_tool == Tool.HULL_HIGHLIGHTER:
		_begin_lasso(screen_p)
		overlay.queue_redraw()
	elif _is_standard_erasing():
		var mask := _begin_erase(screen_p)
		_refresh_erase_mask(mask)
	else:
		_begin_stroke(screen_p)
		pen_stroke = true
		_stylus_start_width_provisional = true
		var w0: float
		if raw_pressure > 0.0:
			_stylus_has_pressure = true
			pressure = _normalize_stylus_pressure(raw_pressure)
			w0 = _target_width()
		else:
			_stylus_has_pressure = false
			pressure = 0.25
			if current_tool == Tool.HIGHLIGHTER:
				w0 = (highlighter_size * lerpf(min_pressure_scale, 1.0, 0.25)) if use_pressure else highlighter_size
			elif use_pressure:
				w0 = PenDynamics.compute_width(
					brush_size,
					width_dynamics_mode,
					width_dynamics_strength,
					min_pressure_scale,
					true,
					0.25,
					true,
					_stroke_speed_px,
					_stroke_angle,
					_stroke_tilt,
					nib_angle_deg,
					_stroke_curvature,
					_stroke_accel_px,
					_stroke_distance_px,
					_stroke_roll,
					_stroke_has_roll
				)
			else:
				w0 = _target_width()
		_add_control(to_world(start_screen), w0 if aids.special != "laser" else _target_width())
		_hold_anchor_screen = screen_p
		if hold_shape_enabled and _hold_shape_timer != null:
			_hold_shape_timer.start()
		_refresh_live_stroke()


func _drag_stylus_touch(screen_p: Vector2, raw_pressure: float, input_tilt: Vector2 = Vector2.ZERO) -> void:
	note_pressure(raw_pressure)
	pen_taps.moved(screen_p)
	if pen_taps.fired:
		return
	if touch_context_menu != null and touch_context_menu.visible:
		_hide_touch_context_menu()
	cursor_inside = true
	cursor_pos = screen_p
	if line_active:
		_update_line(screen_p)
		_refresh_live_stroke()
	elif text_drag_active:
		text_drag_cur_world = to_world(screen_p)
		overlay.queue_redraw()
	elif screenshot_drag_active:
		_update_screenshot_drag(screen_p)
	elif vspace_active:
		_update_vspace_drag(screen_p)
	elif current_tool == Tool.LASSO_SELECT and selection_drag_mode != 0:
		_handle_lasso_select_motion(screen_p)
	elif lasso_active:
		_update_lasso_point(screen_p)
	elif _stylus_erase_pending:
		if screen_p.distance_to(_stylus_erase_start) > 4.0:
			_stylus_erase_pending = false
			var m0 := _begin_erase(_stylus_erase_start)
			var cur_w := to_world(screen_p)
			var m1 := _erase_sweep(last_erase_world, cur_w)
			last_erase_world = cur_w
			_refresh_erase_mask(m0 | m1)
		else:
			overlay.queue_redraw()
	elif live_erasing:
		var cur_w := to_world(screen_p)
		var mask := _erase_sweep(last_erase_world, cur_w)
		last_erase_world = cur_w
		_refresh_erase_mask(mask)
	elif live != null:
		_extend_finger_stroke(screen_p, raw_pressure, input_tilt)
		if live != null:
			_refresh_live_stroke()


func _end_stylus_touch(screen_p: Vector2) -> void:
	if pen_taps.fired:
		pen_taps.fired = false
		return
	_end_stylus(screen_p)
	_unlend()
	pen_taps.up(screen_p)


func _end_stylus(screen_p: Vector2) -> void:
	if line_active:
		var mask := _end_line(screen_p)
		_refresh_erase_mask(mask)
	elif text_drag_active:
		_end_text_drag(screen_p)
		_refresh()
	elif screenshot_drag_active:
		_end_screenshot_drag(screen_p)
	elif vspace_active:
		_end_vspace_drag(screen_p)
	elif current_tool == Tool.LASSO_SELECT:
		_handle_lasso_select_release(screen_p)
	elif current_tool == Tool.LASSO_ERASER and lasso_active:
		_finish_lasso_erase()
	elif current_tool == Tool.HULL_HIGHLIGHTER and lasso_active:
		_finish_hull_highlight()
		_refresh_erase_mask(2)
	elif _stylus_erase_pending:
		_stylus_erase_pending = false
		var mask := _begin_erase(screen_p)
		_end_erase()
		_refresh_erase_mask(mask)
	elif live_erasing:
		_end_erase()
		_refresh()
	elif live != null:
		var mask := _end_stroke(screen_p)
		if not _hold_stroke(_last_done, mask):
			_refresh_erase_mask(mask, _last_done.bounds if _last_done != null and aids.matrices().is_empty() else Rect2())
	if IOSBridge.is_available():
		cursor_inside = IOSBridge.hover_active
		if overlay != null:
			overlay.queue_redraw()


func has_stuck_stylus() -> bool:
	return _stylus_touch_idx != -1


func force_end_stuck_stylus() -> void:
	if _stylus_touch_idx == -1:
		return
	last_pen_time_msec = Time.get_ticks_msec()
	_end_stylus_touch(cursor_pos)
	_stylus_touch_idx = -1


func _finish_finger_draw_at(screen_p: Vector2) -> void:
	_finish_finger(screen_p)
	_unlend()


func _finish_finger(screen_p: Vector2) -> void:
	_finger_drawing = false
	_finger_draw_touch_idx = -1
	if line_active:
		var mask := _end_line(screen_p)
		_refresh_erase_mask(mask)
	elif text_drag_active:
		_end_text_drag(screen_p)
		_refresh()
	elif screenshot_drag_active:
		_end_screenshot_drag(screen_p)
	elif vspace_active:
		_end_vspace_drag(screen_p)
	elif current_tool == Tool.LASSO_SELECT:
		_handle_lasso_select_release(screen_p)
	elif current_tool == Tool.LASSO_ERASER and lasso_active:
		_finish_lasso_erase()
	elif current_tool == Tool.HULL_HIGHLIGHTER and lasso_active:
		_finish_hull_highlight()
		_refresh_erase_mask(2)
	elif _finger_erase_pending:
		_finger_erase_pending = false
		var mask := _begin_erase(screen_p)
		_end_erase()
		_refresh_erase_mask(mask)
	elif live_erasing:
		_end_erase()
		_refresh()
	elif live != null:
		var mask := _end_stroke(screen_p)
		if not _hold_stroke(_last_done, mask):
			_refresh_erase_mask(mask, _last_done.bounds if _last_done != null and aids.matrices().is_empty() else Rect2())
	if IOSBridge.is_available():
		cursor_inside = IOSBridge.hover_active
		if overlay != null:
			overlay.queue_redraw()


func _record_raw_screen_point(raw: Vector2) -> void:
	if _recent_raw_screen.is_empty() or raw.distance_to(_recent_raw_screen[_recent_raw_screen.size() - 1]) >= 1.5:
		_recent_raw_screen.append(raw)
		if _recent_raw_screen.size() > 40:
			_recent_raw_screen.remove_at(0)


# The rest of the way from the smoothed tip to the pen. The strength says how much of it is
# drawn: 1 ends exactly under the pen, 0.5 halfway.
func _build_curved_tail_screen(tip_screen: Vector2, raw_end_screen: Vector2) -> PackedVector2Array:
	var full := _full_tail_screen(tip_screen, raw_end_screen)
	var s := clampf(end_catchup_strength, 0.0, 1.0)
	if s >= 0.995 or full.is_empty():
		return full
	var total := 0.0
	var a := tip_screen
	for p in full:
		total += a.distance_to(p)
		a = p
	var left := total * s
	var out := PackedVector2Array()
	a = tip_screen
	for p in full:
		var l := a.distance_to(p)
		if l >= left:
			if left > 0.5:
				out.append(a.lerp(p, left / l))
			break
		out.append(p)
		left -= l
		a = p
	return out


func _full_tail_screen(tip_screen: Vector2, raw_end_screen: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var end_p := raw_end_screen
	if not _recent_raw_screen.is_empty():
		var last_raw := _recent_raw_screen[_recent_raw_screen.size() - 1]
		if end_p.distance_to(last_raw) > 24.0:
			end_p = last_raw
	var gap_px := end_p.distance_to(tip_screen)
	if gap_px <= 1.0 or gap_px >= 420.0:
		return out
	var n_raw := _recent_raw_screen.size()
	if n_raw >= 2:
		var best_i := n_raw - 1
		var best_d := tip_screen.distance_to(_recent_raw_screen[best_i])
		for i in range(n_raw - 2, -1, -1):
			var d := tip_screen.distance_to(_recent_raw_screen[i])
			if d < best_d:
				best_d = d
				best_i = i
			elif best_d < 12.0 and d > best_d + 24.0:
				break
		var tail_raw: Array[Vector2] = []
		for k in range(best_i + 1, n_raw):
			tail_raw.append(_recent_raw_screen[k])
		if tail_raw.is_empty() or end_p.distance_to(tail_raw[tail_raw.size() - 1]) > 1.5:
			tail_raw.append(end_p)
		if tail_raw.size() >= 2:
			var start_offset := tip_screen - _recent_raw_screen[best_i]
			var cnt := tail_raw.size()
			out.resize(cnt)
			for k in range(cnt):
				var t := float(k + 1) / float(cnt)
				# Raw input jitters; average the points between, but end where the pen is.
				var q := tail_raw[k]
				if k > 0 and k < cnt - 1:
					q = tail_raw[k - 1] * 0.25 + q * 0.5 + tail_raw[k + 1] * 0.25
				out[k] = q + start_offset * pow(1.0 - t, 1.5)
			return out
	if gap_px <= 24.0:
		out.append(end_p)
	return out


func _extend_finger_stroke(raw: Vector2, input_pressure: float = -1.0, input_tilt: Vector2 = Vector2.ZERO) -> void:
	raw = aids.along(raw)
	if _shape_snapped:
		_update_snapped_shape(raw)
		return
	var had_pressure_before := _stylus_has_pressure
	_record_raw_screen_point(raw)
	_update_stroke_kinematics(raw, input_tilt)
	if input_pressure > 0.0:
		var norm_p := _normalize_stylus_pressure(input_pressure)
		if not _stylus_has_pressure:
			pressure = norm_p
			_stylus_has_pressure = true
		else:
			pressure = lerpf(pressure, norm_p, Tuning.pressure_smooth)
	if hold_shape_enabled and _hold_shape_timer != null:
		if raw.distance_to(_hold_anchor_screen) > Tuning.shape_still:
			_hold_anchor_screen = raw
			_hold_shape_timer.start()
		elif _hold_shape_timer.is_stopped():
			_hold_shape_timer.start()

	var p := raw
	if smoothing > 0.01:
		p = filter.filter(raw)
	live_tip = to_world(p)

	var got_first_pressure := (not had_pressure_before and _stylus_has_pressure)
	var ready_for_cp1 := (sampler.cp.size() == 1 and to_screen(sampler.last_control()).distance_to(p) >= Tuning.point_dist)
	if _stylus_start_width_provisional and (got_first_pressure or ready_for_cp1):
		if _stylus_has_pressure or not use_pressure:
			if sampler.cp.size() <= 2 and _raw_p.size() <= 4:
				var real_w0 := _target_width()
				_w_low = -1.0
				for i in range(sampler.cw.size()):
					sampler.cw[i] = real_w0
				sampler._prev_w = real_w0
				live.widths.fill(real_w0 * (_start_taper(0.0) if _live_tapers() else 1.0))
				_raw_w.fill(real_w0)
				_fair_w.fill(real_w0)
				live._reset_incremental_bake()
				live._dirty = true
			_stylus_start_width_provisional = false
		elif sampler.cp.size() >= 3:
			_stylus_start_width_provisional = false
	_meet_wet()

	if not sampler.cp.is_empty() and to_screen(sampler.last_control()).distance_to(p) >= Tuning.point_dist:
		var pw := to_world(p)
		_add_control(pw, _next_width(sampler.last_control().distance_to(pw)))

	_show_live_end(p, raw)


func _hide_touch_context_menu(keep_color_popup: bool = false) -> void:
	if _popup_edit_kind == "touch":
		return
	if touch_context_menu != null:
		touch_context_menu.visible = false
	if not keep_color_popup and _sel_color_popup_mode == "touch":
		_hide_sel_color_popup()


func _has_pasteable_clipboard() -> bool:
	if not selection_clipboard.is_empty():
		return true
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		if DisplayServer.clipboard_has_image():
			return true
		return DisplayServer.clipboard_has()     # asking for the text itself would show iOS's paste notice
	return false


## What a long press on the page offers when nothing is selected.
func _touch_btn(text: String, id: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		_hide_touch_context_menu()
		run_selection_action(id)
	)
	return b


## What can be done with the selection, from any menu
func run_selection_action(id: String, at := Vector2.ZERO) -> void:
	match id:
		"copy": copy_selection()
		"cut": cut_selection()
		"delete": _delete_selection()
		"paste": paste(at)
		"duplicate": duplicate_selection()
		"color": _toggle_sel_color_popup("selection", selection_menu)
		"fill": toggle_selected_fill()
		"flip_h": flip_selection(true)
		"flip_v": flip_selection(false)
		"rotate_90": rotate_selection_90(true)
		"bring_front", "send_back":
			if _sel_btn_map.has(id):
				(_sel_btn_map[id] as Button).pressed.emit()
		"add_outline": add_selection_to_custom_outline(0)
		"share": share_requested.emit("selection", Rect2())
		"add_more":
			selection_add = not selection_add
			tool_changed.emit()
			_update_selection_menu()
		"crop": crop_selected_image()
		"look": toggle_dark_look()
		"to_text": handwriting_to_text()
		"group": group_or_ungroup_selection()
		"save_stamp": save_sticker_requested.emit()
		"select_same_color": select_same_color_as_selection()
		"same_kind": select_same_kind()


## Everything of the kinds that are selected now: handwriting, highlights, shapes, pictures, text
func select_same_kind() -> void:
	var kinds := {}
	for s in selected_strokes:
		kinds["hl" if s.is_highlighter else ("shape" if s.shape_type != "" else "ink")] = true
	var im := not selected_images.is_empty()
	var tx := not selected_texts.is_empty()
	selected_strokes.assign(strokes.filter(func(s: Stroke) -> bool: return is_item_editable(s) and kinds.has("hl" if s.is_highlighter else ("shape" if s.shape_type != "" else "ink"))))
	if im:
		selected_images.assign(images.filter(func(i: NoteImage) -> bool: return not i.is_pdf_document_page() and is_item_editable(i)))
	if tx:
		selected_texts.assign(texts.filter(func(t: NoteText) -> bool: return is_item_editable(t)))
	_recalculate_selection_bounds()
	overlay.queue_redraw()


# The menu of a selection as a list, next to the finger
func _show_selection_list(screen_p: Vector2) -> void:
	var at := to_world(screen_p)
	var items: Array = []
	var red: Array = []
	for id in touch_menu_items:
		if id == "spacer":
			if not items.is_empty() and not items[-1].is_empty():
				items.append([])
			continue
		var ok := true
		match id:
			"paste": ok = _has_pasteable_clipboard()
			"color", "select_same_color": ok = not selected_strokes.is_empty() or not selected_texts.is_empty()
			"fill": ok = _has_fillable_strokes_selected()
			"add_outline": ok = app_mode != "art" and has_outline_addable_selection()
			"crop": ok = selected_images.size() == 1 and selected_strokes.is_empty() and selected_texts.is_empty() and not selected_images[0].is_pdf_document_page()
			"look": ok = dark_mode and not selected_images.is_empty()
			"to_text": ok = _can_read_selection()
			"group": ok = selected_strokes.size() + selected_images.size() + selected_texts.size() > 1 or bool(_get_selection_group_state()["any_grouped"])
		if not ok:
			continue
		var name_ := id
		var icon := ""
		for e in TOUCH_MENU_CATALOG:
			if e["id"] == id:
				name_ = e["label"]
				icon = e["icon"]
		if id == "group":
			name_ = "Ungroup" if bool(_get_selection_group_state()["all_same_group"]) else "Group"
		elif id == "look":
			var dark := looks_dark(selected_images[0])
			name_ = "Original Colors" if dark else "Dark Colors"
			icon = "sun" if dark else "moon"
		elif id == "add_more" and selection_add:
			name_ = "Stop Adding to Selection"
		elif id == "delete":
			red = [[], ["!delete", icon, name_]]
			continue
		items.append([id, icon, name_])
	items.append_array(red)
	if items.is_empty():
		return
	var s := preload("res://popup_sheet.gd").open(self, Rect2(glass_global(screen_p), Vector2.ZERO), _cached_ui_theme_pal, items, [], "", "", null, 1 if left_handed else -1)
	s.chosen.connect(run_selection_action.bind(at))


var page_menu_items: Array[String] = ["paste", "paste_sys", "words", "image", "sticker", "all"]
var page_menu_names := {}                # id: [icon, name] of everything else that can be in there


func _show_page_menu(screen_p: Vector2) -> void:
	var at := to_world(screen_p)
	var items: Array = []
	var own := not selection_clipboard.is_empty()
	var sys_img := DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) and DisplayServer.clipboard_has_image()
	var sys_txt := not sys_img and DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) and DisplayServer.clipboard_has()
	var word := text_pick.word_at(at)
	for id in page_menu_items:
		match id:
			"paste":
				if own:
					items.append(["paste", "paste", "Paste"])
			"paste_sys":
				if sys_img or sys_txt:
					items.append(["paste_sys", "image" if sys_img else "text", "Paste %s%s" % ["Image" if sys_img else "Text", " from Clipboard" if own else ""]])
			"words":
				if word.x >= 0:
					items.append(["words", "select_text", "Select Text"])
			"image": items.append(["image", "image", "Insert Image..."])
			"sticker": items.append(["sticker", "sticker", "Stickers..."])
			"all":
				if not strokes.is_empty() or not images.is_empty() or not texts.is_empty():
					items.append(["all", "select_all", "Select All"])
			_:
				if page_menu_names.has(id):
					items.append([id, page_menu_names[id][0], page_menu_names[id][1]])
	if items.is_empty():
		# With nothing in it there would be nothing to hold on to for changing that.
		items.append(["edit_menu", "settings", "Edit This Menu..."])
	var s := preload("res://popup_sheet.gd").open(self, Rect2(glass_global(screen_p), Vector2.ZERO), _cached_ui_theme_pal, items, [], "", "", null, 1 if left_handed else -1)
	s.on_hold = func(where: Rect2): menu_edit_requested.emit(where)
	s.chosen.connect(func(id: String):
		match id:
			"edit_menu": menu_edit_requested.emit(Rect2(glass_global(screen_p), Vector2.ZERO))
			"paste": paste_selection(at)
			"paste_sys": paste_clipboard_image(at)
			"all": select_all_items()
			"words":
				text_pick.pick_word(word)
			_: insert_requested.emit(id, at)
	)


## A small bar of buttons in the look of the other menus: [icon, text, what it does]
func make_bar(list: Array) -> PanelContainer:
	_ensure_gui_built()
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.theme = theme
	p.z_index = 5
	var look: StyleBox = text_format_menu.get_theme_stylebox("panel") if text_format_menu != null else null
	if look != null:
		p.add_theme_stylebox_override("panel", look)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	p.add_child(row)
	for e: Array in list:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(38, 38 if UiIcons.touch_ui() else 32)
		UiIcons.apply_button_icon(b, e[0], 16.0, e[1])
		b.pressed.connect(e[2])
		row.add_child(b)
	p.visible = false
	add_child(p)
	return p


## Pictures and PDFs on a dark page: dark like the page, or with the colors they have. A PDF changes as a whole.
func toggle_dark_look() -> void:
	if selected_images.is_empty():
		return
	var keep := looks_dark(selected_images[0])
	var docs := {}
	for img in selected_images:
		if img.is_pdf_document_page():
			docs[img.get_pdf_group_key()] = true
	var list: Array = []
	for img in images:
		var pdf := img.is_pdf_document_page()
		if docs.has(img.get_pdf_group_key()) if pdf else selected_images_map.has(img):
			var to := NoteImage.Look.KEEP if keep else (NoteImage.Look.AS_SET if pdf else NoteImage.Look.LIKE_PAGE)
			if img.dark_look != to:
				list.append([img, img.dark_look, to])
	if list.is_empty():
		return
	undo_stack.append({"type": "dark_look", "list": list})
	redo_stack.clear()
	_take_dark_look(list, 2)
	_update_selection_menu()


func _take_dark_look(list: Array, which: int) -> void:
	for k: Array in list:
		(k[0] as NoteImage).dark_look = k[which]
	pdf_layer.queue_redraw()
	get_tree().call_group("follows_dark_page", "queue_redraw")
	_refresh_pictures()


# ---------------------------------------------------------------- Cropping

func crop_selected_image() -> void:
	for img in selected_images:
		if not img.is_pdf_document_page() and img.texture != null:
			_clear_selection()
			CropView.open(self, img)
			return


func crop_image(img: NoteImage, part: Rect2, rect: Rect2, whole: Texture2D) -> void:
	if part.size.x > 0.999 and part.size.y > 0.999:
		part = Rect2(0, 0, 1, 1)
	if part.is_equal_approx(img.crop):
		return
	var was := [img.crop, img.rect, img.texture]
	img.crop = part
	img.rect = rect
	img.texture = NoteImage.part_of(whole, part) if img.is_cropped() or whole.has_meta("parts") else whole
	undo_stack.append({"type": "crop", "image": img, "old": was, "new": [img.crop, img.rect, img.texture]})
	redo_stack.clear()
	mark_content_dirty()
	_pictures_changed()


func _take_crop(img: NoteImage, k: Array) -> void:
	img.crop = k[0]
	img.rect = k[1]
	img.texture = k[2]


func _show_touch_context_menu(screen_p: Vector2) -> void:
	_ensure_gui_built()
	if touch_context_menu == null:
		return
	var has_sel := _has_selection()
	if not has_sel:
		touch_context_menu.visible = false
		if hold_action == "menu":
			_show_page_menu(screen_p)
		elif hold_action != "":
			_run_tap(hold_action, screen_p)
		return
	if Tuning.hold_list > 0.5:
		touch_context_menu.visible = false
		_show_selection_list(screen_p)
		return
	var has_paste := _has_pasteable_clipboard()

	_touch_menu_world_pos = to_world(screen_p)
	var any_vis := false
	for item_id in touch_menu_items:
		if item_id == "spacer":
			continue
		var btn: Button = _tm_btn_map.get(item_id, null)
		if btn == null:
			continue
		var vis := false
		if item_id == "paste":
			vis = has_paste
		elif item_id == "color":
			vis = has_sel and (not selected_strokes.is_empty() or not selected_texts.is_empty())
			if vis and _touch_color_swatch_style != null:
				_set_color_swatch_display(_touch_color_swatch_style, _get_active_popup_color("touch"))
		elif item_id == "fill":
			vis = has_sel and _has_fillable_strokes_selected()
		elif item_id == "add_outline":
			vis = has_sel and app_mode != "art"
		else:
			vis = has_sel
		btn.visible = vis
		if vis:
			any_vis = true
	if not any_vis:
		touch_context_menu.visible = false
		return

	touch_context_menu.visible = true
	touch_context_menu.reset_size()
	var m_sz := touch_context_menu.size
	if m_sz.x <= 1.0:
		m_sz = touch_context_menu.get_combined_minimum_size()
	# Above the finger, and on the side the hand isn't on.
	var lean := 0.78 if not left_handed else 0.22
	screen_p = to_glass(screen_p)
	var px := clampf(screen_p.x - m_sz.x * lean, 10.0, maxf(10.0, size.x - m_sz.x - 10.0))
	var py := screen_p.y - m_sz.y - 16.0
	if py < 10.0:
		py = screen_p.y + 18.0
	py = clampf(py, 10.0, maxf(10.0, size.y - m_sz.y - 10.0))
	touch_context_menu.position = Vector2(px, py)


var double_action := ""                   # two quick taps with one finger
var _tapped_at := Vector2.INF
var _tapped_msec := 0


func _handle_touch_tap(screen_p: Vector2) -> void:
	if double_action != "" and not finger_draw_mode and not _is_editing_text():
		var now := Time.get_ticks_msec()
		if now - _tapped_msec < 340 and _tapped_at.distance_to(screen_p) < 40.0:
			_tapped_msec = 0
			_run_tap(double_action, screen_p)
			return
		_tapped_msec = now
		_tapped_at = screen_p
	if _is_editing_text():
		_commit_text_edit()
		if current_tool == Tool.TEXT:
			var hit_txt := _find_text_at(to_world(screen_p))
			if hit_txt != null:
				_begin_edit_text(hit_txt)
		_refresh()
		return

	if touch_context_menu != null and touch_context_menu.visible:
		_hide_touch_context_menu()
		return
	if aids.flip_tape(to_world(screen_p)):
		return

	if not _has_selection() and not texts.is_empty() and NoteLinks.tap(self, screen_p):
		return
	if current_tool == Tool.TEXT:
		var wp := to_world(screen_p)
		var existing := _find_text_at(wp)
		if existing != null:
			_begin_edit_text(existing, wp)
		else:
			_begin_new_text(wp, 0.0)
		_refresh()
		return

	if not _has_selection() and not _cached_pdf_pages.is_empty() and PdfLinks.tap(self, screen_p):
		return
	if current_tool == Tool.LASSO_SELECT:
		_select_at_click(to_world(screen_p))
	elif current_tool != Tool.SCREENSHOT and current_tool != Tool.VERTICAL_SPACE:
		_select_shape_or_image_at_tap(to_world(screen_p))
	_refresh()


func _on_button(e: InputEventMouseButton) -> void:
	cursor_pos = e.position
	if e.pressed:
		_stop_pan_inertia(false)
		_hide_touch_context_menu()
	match e.button_index:
		MOUSE_BUTTON_LEFT:
			if e.pressed:
				if not space_down and not _is_editing_text() and _lend_selection(e.position):
					return
				if e.is_command_or_control_pressed() and not _cached_pdf_pages.is_empty() and PdfLinks.tap(self, e.position):
					return
				if e.is_command_or_control_pressed() and not _is_editing_text() and NoteLinks.tap(self, e.position):
					return
				if _is_editing_text():
					_commit_text_edit()
					if current_tool == Tool.TEXT:
						var hit_txt := _find_text_at(to_world(e.position))
						if hit_txt != null:
							_begin_edit_text(hit_txt, to_world(e.position))
						_refresh()
						return
				if space_down:
					panning = true
					_reset_pan_samples()
				elif current_tool == Tool.LINE or (current_tool == Tool.HULL_HIGHLIGHTER and hull_highlighter_rect_mode):
					_begin_line(e.position)
					_refresh_live_stroke()
					return
				elif current_tool == Tool.TEXT:
					_begin_text_drag(e.position)
				elif current_tool == Tool.SCREENSHOT:
					_begin_screenshot_drag(e.position)
					overlay.queue_redraw()
					return
				elif current_tool == Tool.VERTICAL_SPACE:
					_begin_vspace_drag(e.position)
					return
				elif current_tool == Tool.LASSO_SELECT:
					if e.double_click:
						var hit_txt := _find_text_at(to_world(e.position))
						if hit_txt != null:
							_clear_selection()
							_begin_edit_text(hit_txt, to_world(e.position))
							_refresh()
							return
					_handle_lasso_select_press(e.position)
					overlay.queue_redraw()
					return
				elif current_tool == Tool.LASSO_ERASER or current_tool == Tool.HULL_HIGHLIGHTER:
					_begin_lasso(e.position)
					overlay.queue_redraw()
					return
				elif _is_standard_erasing():
					var mask := _begin_erase(e.position)
					_refresh_erase_mask(mask)
					return
				else:
					_begin_stroke(e.position)
					overlay.queue_redraw()
					return
			else:
				if panning:
					panning = false
					_launch_pan_inertia()
				elif line_active:
					var mask := _end_line(e.position)
					_refresh_erase_mask(mask)
					return
				elif text_drag_active:
					_end_text_drag(e.position)
				elif screenshot_drag_active:
					_end_screenshot_drag(e.position)
					return
				elif vspace_active:
					_end_vspace_drag(e.position)
					return
				elif current_tool == Tool.LASSO_SELECT:
					_handle_lasso_select_release(e.position)
					_unlend()
					return
				elif current_tool == Tool.LASSO_ERASER and lasso_active:
					_finish_lasso_erase()
					return
				elif current_tool == Tool.HULL_HIGHLIGHTER and lasso_active:
					_finish_hull_highlight()
				elif live_erasing:
					_end_erase()
				elif live != null:
					var mask := _end_stroke(e.position)
					if not _hold_stroke(_last_done, mask):
						_refresh_erase_mask(mask, _last_done.bounds if _last_done != null and aids.matrices().is_empty() else Rect2())
					return
		MOUSE_BUTTON_RIGHT:
			if Tuning.right_pans > 0.5:
				panning = e.pressed
				if panning:
					_reset_pan_samples()
				else:
					_launch_pan_inertia()
			elif e.pressed and live == null and not lasso_active and selection_drag_mode == 0:
				if _has_selection() and not _get_selection_screen_rect().has_point(e.position):
					_clear_selection()
				if not _has_selection():
					_select_at_click(to_world(e.position)) if current_tool == Tool.LASSO_SELECT else _select_shape_or_image_at_tap(to_world(e.position))
				_show_touch_context_menu(e.position)
		MOUSE_BUTTON_MIDDLE:
			panning = e.pressed
			if panning:
				_reset_pan_samples()
			else:
				_launch_pan_inertia()
		MOUSE_BUTTON_WHEEL_UP:
			if e.pressed:
				_wheel(e, 1.0)
			return
		MOUSE_BUTTON_WHEEL_DOWN:
			if e.pressed:
				_wheel(e, -1.0)
			return
	_refresh()


func _wheel(e: InputEventMouseButton, dir: float) -> void:
	if e.alt_pressed and can_turn:
		turn_to(_turned + deg_to_rad(5.0) * dir, to_glass(e.position), 0.03)
		return
	if e.is_command_or_control_pressed() != (Tuning.wheel_zooms > 0.5 and not e.shift_pressed):
		_zoom_at(e.position, zoom_step_factor if dir > 0.0 else 1.0 / maxf(1.01, zoom_step_factor))
	elif e.shift_pressed:
		origin -= Vector2(dir * Tuning.wheel_px, 0).rotated(-_turned) / zoom
		_refresh_navigation()
	else:
		origin.y -= dir * Tuning.wheel_px / zoom
		_refresh_navigation()


# Takes note of how the pen is held and moves. True if the cursor has to turn.
func _note_hover(pos: Vector2, tilt: Vector2, roll := 0.0, has_roll := false) -> bool:
	var turned := absf(angle_difference(_hover_roll, roll)) > 0.01 or _hover_tilt.distance_squared_to(tilt) > 0.0001
	_hover_tilt = tilt
	_hover_roll = roll
	_hover_has_roll = has_roll
	if _hover_from == Vector2.INF or pos.distance_to(_hover_from) > 260.0:
		_hover_from = pos
	var way := pos - _hover_from
	if way.length() > 3.0:
		_hover_dir = lerp_angle(_hover_dir, way.angle(), clampf(way.length() / 26.0, 0.12, 0.6))
		_hover_from = pos
	return turned


# The pen as the cursor sees it.
func _cursor_pose() -> Dictionary:
	if live == null:
		_note_hold(_hover_tilt, _hover_roll, _hover_has_roll, 0.4)
		return {"dir": _hover_dir, "tilt": _hover_tilt, "roll": _hover_roll, "has_roll": _hover_has_roll, "aim": _aim, "barrel": _barrel}
	if _stroke_has_angle:
		_hover_dir = _stroke_angle
	return {"dir": _hover_dir, "tilt": _stroke_tilt, "roll": _stroke_roll, "has_roll": _stroke_has_roll, "pressure": _sensed("pressure"), "speed": _sensed("speed"), "aim": _aim, "barrel": _barrel}


func _draw_brush_cursor(at: Vector2) -> void:
	var marks := current_tool == Tool.HIGHLIGHTER
	var ink := _display_color(_safe_color(highlighter_color_index if marks else color_index))
	var look := hl_look if marks else pen_look
	var width := highlighter_size if marks else brush_size
	var px := width * zoom
	var contrast := Color(1, 1, 1, 0.55) if dark_mode else Color(0, 0, 0, 0.45)
	ink.a *= Tuning.cursor_alpha
	contrast.a *= Tuning.cursor_alpha
	if cursor_style == 2:
		overlay.draw_circle(at, 3.2, contrast, true, -1.0, true)
		overlay.draw_circle(at, 2.2, ink, true, -1.0, true)
		return
	var st := {} if marks else {"mode": width_dynamics_mode, "strength": width_dynamics_strength, "nib_deg": nib_angle_deg, "least": min_pressure_scale, "mix": width_mix, "width": brush_size}
	if cursor_style == 1:
		look = {}
		st = {}
	var pose := _cursor_pose()
	var shaped := BrushCursor.has_shape(look, st)
	if live != null and not shaped:
		px = _target_width() * zoom
	var lies := not shaped and BrushCursor.lies_down(look, pose)
	if px < 7.0 and not shaped and not lies:
		# Too thin for an outline.
		overlay.draw_circle(at, maxf(1.0, px * 0.5), ink, true, -1.0, true)
		overlay.draw_arc(at, maxf(1.0, px * 0.5) + 0.5, 0.0, TAU, 24, contrast, 1.0, true)
		return
	if shaped:
		px = maxf(px, 9.0)
	BrushCursor.draw(overlay, at, BrushCursor.outlines(look, st, pose, px), ink, px, dark_mode, live != null)


func update_external_hover(active: bool, local_pos: Vector2, tilt := Vector2.ZERO, roll := 0.0, has_roll := false) -> void:
	if _stylus_touch_idx != -1 or live != null or live_erasing or _stylus_erase_pending or _finger_drawing or _finger_erase_pending or line_active or lasso_active or text_drag_active:
		return
	var moved := (cursor_inside != active) or (active and cursor_pos.distance_squared_to(local_pos) > 0.25)
	cursor_inside = active
	if active:
		cursor_pos = local_pos
		moved = _note_hover(local_pos, tilt, roll, has_roll) or moved
	else:
		_hover_from = Vector2.INF
	if moved and overlay != null:
		overlay.queue_redraw()


func _on_motion(e: InputEventMouseMotion) -> void:
	pen_taps.moved(e.position)
	cursor_inside = true
	cursor_pos = e.position
	pen_inverted = e.pen_inverted
	if live == null:
		_note_hover(e.position, e.tilt)
	var prev_hover_cursor := _hover_select_cursor

	if current_tool == Tool.LASSO_SELECT and selection_drag_mode == 0:
		var sh := _get_selected_editable_shape()
		if sh != null:
			var sh_idx := _hit_shape_handle(sh, e.position)
			if sh_idx != -1:
				if ((sh.shape_type == "rect" or sh.shape_type == "coords" or sh.shape_type == "grid") and sh_idx == 8) or (sh.shape_type == "circle" and sh_idx == 5):
					_hover_select_cursor = "rotate"
					mouse_default_cursor_shape = Control.CURSOR_CROSS
				else:
					_hover_select_cursor = "handle"
					mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			elif sh.shape_type == "grid" and not _hit_grid_interior_line(sh, e.position).is_empty():
				var ghit := _hit_grid_interior_line(sh, e.position)
				_hover_select_cursor = "handle"
				mouse_default_cursor_shape = Control.CURSOR_VSIZE if str(ghit["axis"]) == "row" else Control.CURSOR_HSIZE
			elif _is_point_on_editable_shape(sh, to_world(e.position)):
				_hover_select_cursor = "move"
				mouse_default_cursor_shape = Control.CURSOR_MOVE
			elif _is_in_selection_rotate_zone(e.position):
				_hover_select_cursor = "rotate"
				mouse_default_cursor_shape = Control.CURSOR_CROSS
			else:
				_hover_select_cursor = ""
				mouse_default_cursor_shape = Control.CURSOR_ARROW
		else:
			var handle_idx := _hit_selection_handle(e.position)
			if handle_idx != -1:
				if handle_idx == 8:
					_hover_select_cursor = "rotate"
					mouse_default_cursor_shape = Control.CURSOR_CROSS
				else:
					_hover_select_cursor = "handle"
					match handle_idx:
						0, 2: mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
						1, 3: mouse_default_cursor_shape = Control.CURSOR_BDIAGSIZE
						4, 6: mouse_default_cursor_shape = Control.CURSOR_VSIZE
						5, 7: mouse_default_cursor_shape = Control.CURSOR_HSIZE
			elif _has_selection() and _get_selection_screen_rect().has_point(e.position):
				_hover_select_cursor = "move"
				mouse_default_cursor_shape = Control.CURSOR_MOVE
			elif _is_in_selection_rotate_zone(e.position):
				_hover_select_cursor = "rotate"
				mouse_default_cursor_shape = Control.CURSOR_CROSS
			else:
				_hover_select_cursor = ""
				mouse_default_cursor_shape = Control.CURSOR_ARROW
	elif current_tool == Tool.TEXT:
		_hover_select_cursor = ""
		mouse_default_cursor_shape = Control.CURSOR_IBEAM
	elif current_tool == Tool.SCREENSHOT:
		_hover_select_cursor = ""
		mouse_default_cursor_shape = Control.CURSOR_CROSS
	elif current_tool == Tool.VERTICAL_SPACE:
		_hover_select_cursor = ""
		mouse_default_cursor_shape = Control.CURSOR_VSIZE
	else:
		_hover_select_cursor = ""
		mouse_default_cursor_shape = Control.CURSOR_ARROW

	if panning:
		var pd := _filter_pan_delta(e.relative)
		origin -= pd / zoom
		_record_pan_sample(-pd)
		_refresh_navigation()
	elif line_active:
		_update_line(e.position)
		_refresh_live_stroke()
	elif text_drag_active:
		text_drag_cur_world = to_world(e.position)
		overlay.queue_redraw()
	elif screenshot_drag_active:
		_update_screenshot_drag(e.position)
	elif vspace_active:
		_update_vspace_drag(e.position)
	elif current_tool == Tool.LASSO_SELECT and selection_drag_mode != 0:
		_handle_lasso_select_motion(e.position)
	elif lasso_active:
		_update_lasso_point(e.position)
	elif live_erasing:
		var cur_w := to_world(e.position)
		var mask := _erase_sweep(last_erase_world, cur_w)
		last_erase_world = cur_w
		_refresh_erase_mask(mask)
	elif live != null:
		_extend_stroke(e)
		if live != null:
			_refresh_live_stroke()
	else:
		var need_cursor_redraw := show_pen_tip or _hover_select_cursor != "" or _hover_select_cursor != prev_hover_cursor or (_stylus_touch_idx != -1)
		if need_cursor_redraw:
			overlay.queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	# Only the focused, active canvas receives keyboard shortcuts
	if not is_active_canvas or not is_visible_in_tree():
		return

	if _is_editing_text():
		return

	var k := event as InputEventKey
	if k == null:
		return
	if k.keycode == KEY_SPACE:
		space_down = k.pressed
		return
	if k.keycode == KEY_SHIFT and (line_active or _shape_snapped or selection_drag_mode == 3 or selection_drag_mode == 4):
		_reapply_active_shape_snap()
		return
	if not k.pressed:
		return
	var means := Keymap.read(k)
	if means[0] != "":
		if not k.echo:
			shortcut_action.emit(means[0])
		get_viewport().set_input_as_handled()
		return
	k = means[1]
	if k == null:
		return

	if k.keycode == KEY_ESCAPE:
		if touch_context_menu != null and touch_context_menu.visible:
			_hide_touch_context_menu()
			get_viewport().set_input_as_handled()
			return
		if line_active:
			line_active = false
			live = null
			_refresh()
			get_viewport().set_input_as_handled()
			return
		if text_drag_active:
			text_drag_active = false
			_refresh()
			get_viewport().set_input_as_handled()
			return
		if vspace_active:
			_cancel_vspace_drag()
			get_viewport().set_input_as_handled()
			return
		if screenshot_drag_active:
			_cancel_live_drawing()
			overlay.queue_redraw()
			get_viewport().set_input_as_handled()
			return

	if k.is_command_or_control_pressed():
		match k.keycode:
			
			
			KEY_O:
				if notes_manager != null:
					notes_manager.open_manager()
				get_viewport().set_input_as_handled()
				return
			KEY_N:
				if notes_manager != null:
					notes_manager.prompt_user("New Note Name:", "Untitled Note", func(title: String):
						_on_new_note_created(current_notebook, title)
					)
				get_viewport().set_input_as_handled()
				return
			KEY_Z:
				if k.shift_pressed:
					redo()
				else:
					undo()
				get_viewport().set_input_as_handled()
				return
			KEY_Y:
				redo()
				get_viewport().set_input_as_handled()
				return
			KEY_S:
				save_notes(true)
				get_viewport().set_input_as_handled()
				return
			KEY_C:
				if text_pick.has():
					text_pick.copy()
				else:
					copy_selection()
				get_viewport().set_input_as_handled()
				return
			KEY_X:
				cut_selection()
				get_viewport().set_input_as_handled()
				return
			KEY_V:
				if k.shift_pressed:
					paste_clipboard_image()
				else:
					paste()
				get_viewport().set_input_as_handled()
				return
			KEY_D:
				duplicate_selection()
				get_viewport().set_input_as_handled()
				return
			KEY_R:
				rotate_selection_90(true)
				get_viewport().set_input_as_handled()
				return
			KEY_A:
				select_all_items()
				get_viewport().set_input_as_handled()
				return
			KEY_0, KEY_KP_0:
				set_zoom_centered(1.0)
				get_viewport().set_input_as_handled()
				return
			KEY_9, KEY_KP_9:
				fit_content()
				get_viewport().set_input_as_handled()
				return
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				set_zoom_centered(zoom * 1.25)
				get_viewport().set_input_as_handled()
				return
			KEY_MINUS, KEY_KP_SUBTRACT:
				set_zoom_centered(zoom / 1.25)
				get_viewport().set_input_as_handled()
				return
			KEY_TAB:
				tab_step_requested.emit(-1 if k.shift_pressed else 1)
				get_viewport().set_input_as_handled()
				return
			KEY_W:
				tab_close_requested.emit()
				get_viewport().set_input_as_handled()
				return

	match k.keycode:
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
			var dir := Vector2(int(k.keycode == KEY_RIGHT) - int(k.keycode == KEY_LEFT), int(k.keycode == KEY_DOWN) - int(k.keycode == KEY_UP))
			if _has_selection():
				nudge_selection(dir * (Tuning.nudge_big if k.shift_pressed else Tuning.nudge) / zoom)
			else:
				pan_by_pixels(dir * Tuning.key_px)
			get_viewport().set_input_as_handled()
			return
		KEY_PAGEUP, KEY_PAGEDOWN:
			pan_by_pixels(Vector2(0, size.y * Tuning.page_part * (1.0 if k.keycode == KEY_PAGEDOWN else -1.0)))
			get_viewport().set_input_as_handled()
			return
		KEY_Q:
			if not k.echo:
				quick_menu_requested.emit(cursor_pos)
			get_viewport().set_input_as_handled()
			return
		KEY_F1:
			shortcut_help_requested.emit()
			get_viewport().set_input_as_handled()
			return
		KEY_G:
			_request_tool_shortcut(Tool.HULL_HIGHLIGHTER)
		KEY_H:
			_request_tool_shortcut(Tool.HIGHLIGHTER)
		KEY_B:
			_request_tool_shortcut(Tool.PEN)
		KEY_L:
			_request_tool_shortcut(Tool.LINE)
		KEY_T:
			_request_tool_shortcut(Tool.TEXT)
		KEY_K:
			_request_tool_shortcut(Tool.SCREENSHOT)
		KEY_V:
			_request_tool_shortcut(Tool.VERTICAL_SPACE)
		KEY_ESCAPE:
			if screenshot_drag_active:
				_cancel_live_drawing()
				overlay.queue_redraw()
			elif text_pick.has():
				text_pick.clear()
			elif _has_selection() and selection_drag_mode == 0:
				_clear_selection()
		KEY_E:
			if current_tool == Tool.ERASER:
				_request_tool_shortcut(Tool.PEN)
			else:
				_request_tool_shortcut(Tool.ERASER)
		KEY_F:
			_request_tool_shortcut(Tool.LASSO_ERASER)
		KEY_S:
			_request_tool_shortcut(Tool.LASSO_SELECT)
		KEY_DELETE, KEY_BACKSPACE:
			if text_pick.has():
				text_pick.put("remove")
			elif _has_selection():
				_delete_selection()
		KEY_BRACKETLEFT:
			if current_tool == Tool.ERASER:
				eraser_radius_px = maxf(0.5, eraser_radius_px - (2.0 if eraser_radius_px > 6.0 else 0.5))
			elif _is_highlighter_tool():
				highlighter_size = maxf(4.0, highlighter_size - 2.0)
			elif current_tool == Tool.TEXT or _is_only_texts_selected():
				text_size = maxf(8.0, text_size - 2.0)
			else:
				brush_size = maxf(0.5, brush_size - 0.5)
			tool_changed.emit()
		KEY_BRACKETRIGHT:
			if current_tool == Tool.ERASER:
				eraser_radius_px = minf(100.0, eraser_radius_px + (2.0 if eraser_radius_px >= 6.0 else 0.5))
			elif _is_highlighter_tool():
				highlighter_size = minf(50.0, highlighter_size + 2.0)
			elif current_tool == Tool.TEXT or _is_only_texts_selected():
				text_size = minf(96.0, text_size + 2.0)
			else:
				brush_size = minf(40.0, brush_size + 0.5)
			tool_changed.emit()
		KEY_HOME:
			_stop_pan_inertia(true)
			origin = Vector2.ZERO
			zoom = 1.0
		#KEY_ESCAPE:
			#_hide_opacity_popup()
		_:
			var num_idx := int(k.keycode) - int(KEY_1)
			if num_idx >= 0 and num_idx < colors.size():
				set_active_color_index(num_idx)


	get_viewport().set_input_as_handled()
	_refresh()


# ---------------------------------------------------------------- Strokes

# On a dark page the pens show the colors that ink has there. A photo or a page with its own colors shows ink the way it
# is stored. So what is written there gets stored in the color of the pen, unless nobody could see it.
func _ink_for(at: Vector2, c: Color) -> Color:
	if not dark_mode or not _kept_mask.on:
		return c
	var below := _kept_mask.light_at(at)
	if below < 0.0:
		return c
	var seen := dark_adapt_color(c)
	var far := func(x: Color) -> float: return absf(x.get_luminance() - below)
	return seen if far.call(seen) > 0.22 or far.call(seen) > far.call(c) else c


func _begin_stroke(screen_p: Vector2) -> void:
	if not _check_active_layer_drawable():
		return
	screen_p = aids.start(screen_p)
	_last_pen_msec = Time.get_ticks_msec()
	_set_raw_input_active(true)
	if _has_selection() or text_pick.has():
		_clear_selection()
	live = Stroke.new()
	live.layer_id = active_layer_id
	live.is_highlighter = (current_tool == Tool.HIGHLIGHTER)
	live.is_dashed = line_dashed
	live.dash_scale = dash_length_scale
	live.gap_scale = dash_gap_scale
	live.fill_alpha = fill_opacity if (not live.is_highlighter and pen_fill_enabled) else 0.0

	if live.is_highlighter:
		live.opacity = highlighter_opacity
	_raw_p.clear()
	_raw_w.clear()
	_raw_tones.clear()
	_raw_sense = {}
	_sense_now = {}
	_fair_w.clear()
	_fair_r = -1
	_live_len_px = 0.0
	_tone = 0.0

	live.color = _safe_color(highlighter_color_index) if live.is_highlighter else _ink_for(to_world(screen_p), _safe_color(color_index))
	if not live.is_highlighter and ink_effect != PenDynamics.Ink.SOLID and ink_strength > 0.01:
		live.tone_kind = Stroke.TONE_HUE if ink_effect == PenDynamics.Ink.RAINBOW else Stroke.TONE_BLEND
		live.color2 = PenDynamics.second_color(live.color, ink_color2)
	var look: Dictionary = hl_look if live.is_highlighter else pen_look
	_links = {}
	_links_look = {}
	_links_wait = false
	_at_start.clear()
	_wide_now = 1.0
	if (look.has("by") or look.has("idle") or look.has("more")) and aids.special != "laser":
		_link_seed = randi() & 1023
		_links_look = look
		for k: String in look.get("by", {}):
			if k in InkBrush.OF_PEN or k in InkBrush.OF_MIXING:
				_links[k] = look["by"][k]
		_links_wait = true
		look = InkBrush.for_stroke(look, func(what: String) -> float: return 0.5 if InkBrush.INPUTS[what][2] else _drive(what))
	if not look.is_empty():
		live.look = _with_near(look) if int(look.get("body", 0)) == InkBrush.Body.SKETCH and look.has("web_all") else look
		live.look_seed = randi() & 1023
		live.look_full = highlighter_size if live.is_highlighter else brush_size
		live.on_dark = dark_mode and not _live_mixes()
		live.color2 = PenDynamics.second_color(live.color, ink_color2)
		for k in InkBrush.channels(look):
			live.sense[k] = PackedByteArray()
			_raw_sense[k] = PackedByteArray()
			_sense_now[k] = -1.0
		if _sense_now.has("mix_r"):
			_load_brush(live.color, InkBrush.value(look, "paint"))
			rewet.start(_under_brush if layers.size() <= 1 else _under_brush.filter(_in_scope.bind(false)))
			if InkBrush.value(look, "paint") <= 0.0:
				# What lies right under the tip is on the brush from the start.
				_pick_up_color(to_world(screen_p))
	if aids.special == "laser":
		aids.dress_laser(live)
		_raw_sense = {}
		_sense_now = {}
	_make_room_for_live()
	start_screen = screen_p
	live_tip = to_world(screen_p)
	pen_stroke = finger_draw_mode or (Time.get_ticks_msec() - _android_stylus_hover_msec <= 350 and screen_p.distance_to(_android_stylus_hover_pos) <= 32.0)
	_stylus_has_pressure = false
	_stylus_start_width_provisional = false
	_recent_raw_screen.clear()
	_recent_raw_screen.append(screen_p)
	pressure = 1.0
	_stroke_speed_px = 420.0     # an ordinary pace, or every fast stroke would start as a blob
	_kin_dist = 0.0
	_kin_dt = 0.0
	_w_low = -1.0
	_stroke_accel_px = 0.0
	_stroke_angle = 0.0
	_stroke_has_angle = false
	_stroke_curvature = 0.0
	_stroke_distance_px = 0.0
	_stroke_tilt = Vector2.ZERO
	_stroke_roll = 0.0
	_stroke_has_roll = false
	_aim_new = true
	_last_motion_screen = screen_p
	_last_motion_usec = Time.get_ticks_usec()
	_stroke_began = Time.get_ticks_msec()
	_shape_snapped = false
	_shape_kind = ""
	_hold_anchor_screen = screen_p
	if _hold_shape_timer != null:
		_hold_shape_timer.stop()

	if not _links.is_empty():
		_settle_links(true)
		for k: String in _links:
			for e: Array in _links[k]:
				if InkBrush.INPUTS[e[0]][2] and not _sense_now.has(e[0]):
					# Only to have it evened out, it isn't written down.
					_sense_now[e[0]] = -1.0
	var adaptive_spacing := clampf(Tuning.curve_step / zoom, MIN_SPACING, MAX_SPACING)
	sampler.reset(adaptive_spacing)

	filter.configure(smoothing_algorithm, smoothing)
	filter.reset(screen_p)


# How far (in px) a change of width is spread out along the stroke.
func _width_reach() -> float:
	if not live.is_highlighter and PenDynamics.has_pattern(width_dynamics_mode):
		return 0.0
	var size_px := (highlighter_size if live.is_highlighter else brush_size) * zoom
	return clampf(size_px * 1.1, 5.0, 18.0) * pow(4.0, 1.0 - 2.0 * _linked("pen_react", width_response))


# The width follows pressure, speed and angle, but only ever in a soft curve: sensors jitter,
# and every jump would show as a lump in the line.
func _next_width(d_world: float) -> float:
	var lw := sampler.last_width()
	var want := _target_width()
	var reach := _width_reach()
	if reach <= 0.0:
		var max_step := PenDynamics.width_slope_for_mode(width_dynamics_mode) * pow(6.0, width_response * 2.0 - 1.0) * brush_size * d_world
		return clampf(want, lw - max_step, lw + max_step)
	if _w_low < 0.0:
		_w_low = lw
	var k := 1.0 - exp(-d_world * zoom / (reach * 0.55))
	_w_low = lerpf(_w_low, want, k)
	return lerpf(lw, _w_low, k)


func _add_control(p: Vector2, w: float) -> void:
	out_p.clear()
	out_w.clear()
	sampler.add(p, w, out_p, out_w)
	_add_live_points()


# Takes over out_p/out_w. Everything that can no longer change goes into the live stroke, so the
# line on screen is already the finished one and nothing moves when the pen is lifted.
func _add_live_points() -> void:
	_append_raw(_raw_p, _raw_w)
	_fill_tones()
	if _fair_r < 0 and _raw_p.size() >= 7:
		_fair_r = PenDynamics.fair_radius(_raw_p, _width_reach() * line_cleanup * 2.0, 1.0 / maxf(zoom, 0.01))
	var ready := 1 if _fair_r < 0 else _raw_p.size() - PenDynamics.fair_lag(_fair_r, _fair_passes())
	_settle_live(maxi(1, ready))


func _append_raw(ps: PackedVector2Array, ws: PackedFloat32Array) -> void:
	for i in out_p.size():
		if ps.is_empty() or out_p[i].distance_squared_to(ps[ps.size() - 1]) >= Stroke.MIN_SEG * Stroke.MIN_SEG:
			ps.append(out_p[i])
			ws.append(out_w[i])


# The stroke from its first open point to the end, evened out. extra: with out_p/out_w after it.
func _fair_rest(extra: bool) -> Array:
	var from := live.points.size()
	var rad := maxi(_fair_r, 0)
	var passes := _fair_passes()
	var first := maxi(0, from - 2 * maxi(rad, passes))
	var ps := _raw_p.slice(first)
	var ws := _raw_w.slice(first)
	if extra:
		_append_raw(ps, ws)
	if _fair_r < 0 and first == 0:
		rad = PenDynamics.fair_radius(ps, _width_reach() * line_cleanup * 2.0, 1.0 / maxf(zoom, 0.01))
	return PenDynamics.fair_tail(ps, ws, first, from, rad, passes, 3.0 * line_cleanup * line_cleanup / maxf(zoom, 0.01))


# Without smoothing the line stays exactly where the pen was.
func _fair_passes() -> int:
	return PenDynamics.fair_passes(line_cleanup) if smoothing > 0.01 else 0


# Makes the first `count` points of the live stroke final.
func _settle_live(count: int) -> void:
	var from := live.points.size()
	count = mini(count, _raw_p.size())
	if count <= from:
		return
	var t := _fair_rest(false)
	var ps: PackedVector2Array = t[0]
	var ws: PackedFloat32Array = t[1]
	var tapers := _live_tapers()
	for i in count - from:
		if tapers and not live.points.is_empty():
			_live_len_px += live.last_point().distance_to(ps[i]) * zoom
		live.points.append(ps[i])
		live.widths.append(ws[i] * (_start_taper(_live_len_px) if tapers else 1.0))
		_fair_w.append(ws[i])
	if live.tone_kind != 0:
		live.tones.append_array(_raw_tones.slice(from, count))
	for k: String in _raw_sense:
		live.sense[k].append_array((_raw_sense[k] as PackedByteArray).slice(from, count))
	live._dirty = true


func _live_tapers() -> bool:
	return aids.special != "laser" and not live.is_highlighter and stroke_taper_mode != PenDynamics.TaperMode.NONE and _fixed("pen_taper", stroke_taper_strength) > 0.01


func _start_taper(len_px: float) -> float:
	return PenDynamics.live_start_taper(stroke_taper_mode, _fixed("pen_taper", stroke_taper_strength), _fixed("pen_taper_len", stroke_taper_length), len_px)


# Shows the open end of the stroke: up to the smoothed pen position p and on to the real one.
func _show_live_end(p: Vector2, raw: Vector2) -> void:
	out_p.clear()
	out_w.clear()
	sampler.preview(out_p, out_w)
	if not sampler.cp.is_empty():
		var tip_w := sampler.last_width()
		if live_tip.distance_to(sampler.last_control()) > 0.0001:
			out_p.append(live_tip)
			out_w.append(tip_w)
		if stroke_end_catchup and end_catchup_strength > 0.01 and smoothing > 0.01 and filter.uses_end_catchup():
			for tp in _build_curved_tail_screen(p, raw):
				var tw := to_world(tp)
				if out_p.is_empty() or tw.distance_to(out_p[out_p.size() - 1]) > 0.0001:
					out_p.append(tw)
					out_w.append(tip_w)
	var t := _fair_rest(true)
	var ws: PackedFloat32Array = t[1]
	if _live_tapers():
		var ps: PackedVector2Array = t[0]
		var len_px := _live_len_px
		for i in ws.size():
			if i > 0:
				len_px += ps[i - 1].distance_to(ps[i]) * zoom
			ws[i] *= _start_taper(len_px)
	live.set_preview(t[0], ws)


func _extend_stroke(e: InputEventMouseMotion) -> void:
	var raw := aids.along(e.position)
	if _shape_snapped:
		_update_snapped_shape(raw)
		return
	_record_raw_screen_point(raw)
	_update_stroke_kinematics(raw, e.tilt)

	if sampler.cp.is_empty():
		if _is_pen_pressure(e.pressure) or e.pen_inverted or finger_draw_mode:
			pen_stroke = true
			_stylus_has_pressure = _is_pen_pressure(e.pressure)
			pressure = PenDynamics.map_pressure(e.pressure, pressure_curve_mode) if e.pressure > 0.0 else Tuning.finger_pressure
			_add_control(to_world(start_screen), _target_width())
			if live != null and live.is_highlighter and highlighter_straight_line:
				_shape_snapped = true
				_shape_kind = "line"
				_shape_origin = to_world(start_screen)
				_shape_width = _target_width()
				_shape_base_pts = PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
				_shape_ref_vec = Vector2.ZERO
				live.shape_type = "line"
				live.is_dashed = false
				_update_snapped_shape(raw)
				return
			_hold_anchor_screen = raw
			if hold_shape_enabled and _hold_shape_timer != null:
				_hold_shape_timer.start()
		else:
			live = null
			panning = true
			var pd := _filter_pan_delta(e.relative)
			origin -= pd / zoom
			_refresh_navigation()
			return
	elif pen_stroke:
		if e.pressure > 0.0:
			if _is_pen_pressure(e.pressure):
				_stylus_has_pressure = true
			pressure = lerpf(pressure, PenDynamics.map_pressure(e.pressure, pressure_curve_mode), Tuning.pressure_smooth)
		if hold_shape_enabled and _hold_shape_timer != null:
			if raw.distance_to(_hold_anchor_screen) > Tuning.shape_still:
				_hold_anchor_screen = raw
				_hold_shape_timer.start()
			elif _hold_shape_timer.is_stopped():
				_hold_shape_timer.start()

	var p := raw
	if smoothing > 0.01:
		p = filter.filter(raw)
	live_tip = to_world(p)
	_meet_wet()

	if to_screen(sampler.last_control()).distance_to(p) >= Tuning.point_dist:
		var pw := to_world(p)
		_add_control(pw, _next_width(sampler.last_control().distance_to(pw)))

	_show_live_end(p, raw)


# Works out how the finished stroke looks, or lets that happen in the background when it takes long.
func _finish_live() -> void:
	var on_dark := live.on_dark
	# A dot, or a line that became a shape right away, has points that never went the usual way.
	for k: String in _raw_sense:
		var row: PackedByteArray = live.sense.get(k, PackedByteArray())
		if row.is_empty():
			row.resize(live.points.size())
			row.fill(clampi(roundi(_sensed(k) * 255.0), 0, 255))
			live.sense[k] = row
	if rewet.on:
		return
	if _joined != null:
		# Worked out as a whole, together with what it ran into.
		live.later = live.live_draw_list().duplicate()
		return
	live.seal_look()
	_trim_near(live)
	var kind := live.look.hash()
	var n := live.points.size()
	if fast_lift > 0 and n > 40 and n * float(_finish_cost.get(kind, 70.0)) > 14000.0 and live.has_look() and live.fill_alpha <= 0.001 and live.shape_type == "" \
			and not live.is_highlighter and not on_dark and aids.special == "" and aids.matrices().is_empty() and _uses_live_ink_viewport() and _held_mode(live) >= 0:
		live.finalize_later()
		return
	var t0 := Time.get_ticks_usec()
	live.finalize()
	if n > 20 and live.has_look():
		_finish_cost[kind] = lerpf(_finish_cost.get(kind, 70.0), float(Time.get_ticks_usec() - t0) / n, 0.5)


func _end_stroke(screen_p: Vector2) -> int:
	screen_p = aids.along(screen_p)
	_last_pen_msec = Time.get_ticks_msec()
	_set_raw_input_active(false)
	if _hold_shape_timer != null:
		_hold_shape_timer.stop()
	if screen_p.distance_to(start_screen) < 5.0 and _stroke_distance_px < 8.0 and current_tool == Tool.HIGHLIGHTER and Tuning.hl_text > 0.5 and not _cached_pdf_pages.is_empty() and text_pick.pick_mark_at(to_world(start_screen)):
		# A tap on marked text selects it, to give it another color or take it away.
		aids.done()
		live = null
		_sync_live_ink_viewport()
		return 0
	if not pen_stroke:
		_shape_snapped = false
		_shape_kind = ""
		live = null
		_sync_live_ink_viewport()
		return 0

	var tapped := _raw_p.is_empty() or Rect2(to_world(start_screen), Vector2.ZERO).grow(2.5 / zoom).has_point(live_tip) and _stroke_distance_px < 6.0
	if tapped and Tuning.stray_ms > 0.0 and not _shape_snapped and Time.get_ticks_msec() - _stroke_began < Tuning.stray_ms:
		aids.done()
		live = null
		_sync_live_ink_viewport()
		return 0
	if Tuning.scribble_erase > 0.5 and not _shape_snapped and current_tool == Tool.PEN and aids.special == "" and aids.matrices().is_empty():
		var gone := _scribble_away()
		if gone > 0:
			return gone
	if _shape_snapped:
		live.clear_preview()
		_finish_live()
		_shape_snapped = false
		_shape_kind = ""
	else:
		live.clear_preview()
		if sampler.cp.is_empty():
			live.add_point(to_world(start_screen), _target_width())
		else:
			if to_screen(sampler.last_control()).distance_to(to_screen(live_tip)) >= 0.5:
				_add_control(live_tip, sampler.last_width())
			if stroke_end_catchup and end_catchup_strength > 0.01 and smoothing > 0.01 and filter.uses_end_catchup():
				var tail_scr := _build_curved_tail_screen(to_screen(live_tip), screen_p)
				# The width carries on where the pen was heading instead of freezing.
				var end_w := sampler.last_width()
				var to_w := clampf(_target_width(), end_w * 0.55, end_w * 1.25)
				for ti in tail_scr.size():
					var tp := tail_scr[ti]
					var tw := to_world(tp)
					if to_screen(sampler.last_control()).distance_to(tp) >= Tuning.point_dist * 0.6:
						_add_control(tw, lerpf(end_w, to_w, float(ti + 1) / tail_scr.size()))
			out_p.clear()
			out_w.clear()
			sampler.finish(out_p, out_w)
			_append_raw(_raw_p, _raw_w)
			_fill_tones()
			_settle_live(_raw_p.size())
			# From here the whole stroke is known: drop the provisional start taper.
			live.widths = _fair_w.duplicate()
			PenDynamics.fair_tones(live, _width_reach(), 1.0 / maxf(zoom, 0.01))
			if filter.is_post_algorithm() and smoothing > 0.01 and live.points.size() >= 3:
				var smoothed := filter.post_smooth(live.points, live.widths, 1.0 / maxf(zoom, 0.01))
				live.points = smoothed["points"]
				live.widths = smoothed["widths"]
				live.fit_tones()
				live._dirty = true
			if not live.is_highlighter and stroke_taper_mode != PenDynamics.TaperMode.NONE and _fixed("pen_taper", stroke_taper_strength) > 0.01:
				live.widths = PenDynamics.apply_stroke_taper(live.points, live.widths, stroke_taper_mode, _fixed("pen_taper", stroke_taper_strength), 1.0 / maxf(zoom, 0.01), _fixed("pen_taper_len", stroke_taper_length))
				live._dirty = true
		if tapped and Tuning.dot_size != 1.0 and not live.is_highlighter:
			for i in live.widths.size():
				live.widths[i] *= Tuning.dot_size
			live._dirty = true
		_finish_live()
	aids.done()
	if aids.special == "laser":
		aids.keep_laser(live)
		live = null
		_sync_live_ink_viewport()
		return 0
	if live.is_highlighter:
		tool_done.emit.call_deferred("highlighter")
		var lines: Array[Rect2] = []
		if not _cached_pdf_pages.is_empty():
			lines = text_pick.under_stroke(live)
		if not lines.is_empty():
			live = null
			_sync_live_ink_viewport()
			text_pick.mark_rects(lines)
			return 0
	var committed := live
	_last_done = committed
	if rewet.on:
		live = null
		return _wash_over(committed)
	if _joined != null:
		live = null
		var changed := _flow_together(committed)
		_keep_wet(_last_done)
		return changed
	strokes.append(committed)
	if committed.is_highlighter:
		_insert_highlight_in_draw_order(committed)
	else:
		draw_order.append(committed)
		committed.ord_hint = draw_order.size() - 1
	committed.st_hint = strokes.size() - 1
	undo_stack.append({"type": "add_stroke", "stroke": committed})
	redo_stack.clear()
	live = null
	_keep_wet(committed)
	_sync_live_ink_viewport()
	return _append_stroke_to_batches(committed) | _add_copies(committed)


# ---------------------------------------------------------------- Hold-to-Shape (QuickShape)

func _on_hold_shape_timeout() -> void:
	if not hold_shape_enabled or live == null or not pen_stroke or _shape_snapped:
		return
	_recognize_and_snap_shape()


func _resample_path(pts: PackedVector2Array, count: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	if pts.size() < 2 or count < 2:
		return pts.duplicate()
	var cum := PackedFloat32Array()
	cum.resize(pts.size())
	cum[0] = 0.0
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
		cum[i] = total
	if total < 0.0001:
		return pts.duplicate()

	out.resize(count)
	var src_i := 0
	for k in range(count):
		var target_d := total * float(k) / float(count - 1)
		while src_i + 1 < pts.size() - 1 and cum[src_i + 1] < target_d:
			src_i += 1
		var seg_len := cum[src_i + 1] - cum[src_i]
		var t := (target_d - cum[src_i]) / seg_len if seg_len > 0.0001 else 0.0
		out[k] = pts[src_i].lerp(pts[src_i + 1], clampf(t, 0.0, 1.0))
	return out


func _build_ellipse_points(rx: float, ry: float, angle: float, segs: int = 64) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(segs + 1)
	var cs := cos(angle)
	var sn := sin(angle)
	for i in range(segs + 1):
		var a := TAU * float(i) / float(segs)
		var lx := cos(a) * rx
		var ly := sin(a) * ry
		pts[i] = Vector2(lx * cs - ly * sn, lx * sn + ly * cs)
	return pts


func _build_rect_points(hw: float, hh: float, angle: float) -> PackedVector2Array:
	var corners := [
		Vector2(-hw, -hh),
		Vector2(hw, -hh),
		Vector2(hw, hh),
		Vector2(-hw, hh),
		Vector2(-hw, -hh)
	]
	var pts := PackedVector2Array()
	pts.resize(5)
	for i in range(5):
		pts[i] = corners[i].rotated(angle)
	return pts


func _apply_snapped_shape_points(origin_w: Vector2, rel_pts: PackedVector2Array, w: float) -> void:
	var world_pts := PackedVector2Array()
	world_pts.resize(rel_pts.size())
	var ws := PackedFloat32Array()
	ws.resize(rel_pts.size())
	for i in range(rel_pts.size()):
		world_pts[i] = origin_w + rel_pts[i]
		ws[i] = w
	live.clear_preview()
	live.points = world_pts
	live.widths = ws
	live.clear_tones()
	live.flatten_sense()
	live._dirty = true


func _try_detect_arrow_oriented(pts: PackedVector2Array, avg_w: float) -> Dictionary:
	var n := pts.size()
	if n < 5:
		return {}
	var p0 := pts[0]
	var dists := PackedFloat32Array()
	dists.resize(n)
	var global_max_d := 0.0
	var global_max_i := 0
	for i in range(n):
		var d_i := p0.distance_to(pts[i])
		dists[i] = d_i
		if d_i > global_max_d:
			global_max_d = d_i
			global_max_i = i
	if global_max_d < maxf(22.0 / zoom, avg_w * 2.5):
		return {}

	var drop_thresh := maxf(4.5 / zoom, global_max_d * 0.055)
	var tip_idx := -1
	for i in range(2, n - 2):
		if dists[i] >= global_max_d * 0.82:
			var has_drop := false
			for j in range(i + 1, n):
				if dists[j] <= dists[i] - drop_thresh:
					has_drop = true
					break
			if has_drop:
				tip_idx = i
				break
	if tip_idx == -1 and global_max_i >= 2 and global_max_i <= n - 3:
		tip_idx = global_max_i
	if tip_idx < 2 or tip_idx > n - 3:
		return {}

	var rough_len := dists[tip_idx]
	if rough_len < maxf(22.0 / zoom, avg_w * 2.5):
		return {}
	# Reject closed shapes (circle, rect, triangle)
	if p0.distance_to(pts[n - 1]) < rough_len * 0.25:
		return {}

	var rough_dir := (pts[tip_idx] - p0) / rough_len
	var rough_perp := Vector2(-rough_dir.y, rough_dir.x)
	var head_start_idx := tip_idx
	for i in range(1, tip_idx + 1):
		var rel := pts[i] - p0
		var along := rel.dot(rough_dir)
		var side := rel.dot(rough_perp)
		if along > rough_len * 0.45 and absf(side) > maxf(5.0 / zoom, rough_len * 0.08):
			head_start_idx = i
			break

	# Refine tip over the head region near the shaft axis
	var best_tip := pts[tip_idx]
	var best_tip_along := rough_len
	var axis_tol := maxf(6.0 / zoom, rough_len * 0.08)
	for i in range(head_start_idx, n):
		var rel := pts[i] - p0
		var along := rel.dot(rough_dir)
		var side := rel.dot(rough_perp)
		if absf(side) <= axis_tol and along > best_tip_along:
			best_tip_along = along
			best_tip = pts[i]

	var shaft_len := p0.distance_to(best_tip)
	if shaft_len < maxf(22.0 / zoom, avg_w * 2.5):
		return {}
	if p0.distance_to(pts[n - 1]) < shaft_len * 0.25:
		return {}

	var dir_a := (best_tip - p0) / shaft_len
	var perp_a := Vector2(-dir_a.y, dir_a.x)

	# Forgiving shaft straightness allowing pre-tip veer
	var shaft_end_idx := head_start_idx
	if shaft_end_idx >= 2:
		var shaft_path_len := 0.0
		var shaft_max_dev := 0.0
		for i in range(1, shaft_end_idx + 1):
			shaft_path_len += pts[i - 1].distance_to(pts[i])
			var cp := Geometry2D.get_closest_point_to_segment(pts[i], p0, best_tip)
			shaft_max_dev = maxf(shaft_max_dev, cp.distance_to(pts[i]))
		if shaft_max_dev > maxf(shaft_len * 0.18, 16.0 / zoom):
			return {}
		if shaft_path_len > shaft_len * 1.48:
			return {}
		if (pts[shaft_end_idx] - p0).dot(dir_a) < shaft_len * 0.72:
			return {}

	# Head geometry over head_start_idx .. n - 1
	var head_path_len := 0.0
	var head_max_dist := 0.0
	var min_along := 0.0
	var max_along := 0.0
	var min_side := 0.0
	var max_side := 0.0
	for i in range(head_start_idx, n):
		if i > head_start_idx:
			head_path_len += pts[i - 1].distance_to(pts[i])
		var rel := pts[i] - best_tip
		head_max_dist = maxf(head_max_dist, rel.length())
		var along := rel.dot(dir_a)
		var side := rel.dot(perp_a)
		min_along = minf(min_along, along)
		max_along = maxf(max_along, along)
		min_side = minf(min_side, side)
		max_side = maxf(max_side, side)

	var min_wing := maxf(3.0 / zoom, shaft_len * 0.04)
	var min_back := maxf(4.5 / zoom, shaft_len * 0.055)
	if head_max_dist > maxf(shaft_len * 0.78, 36.0 / zoom):
		return {}
	if min_along < -shaft_len * 0.78 or min_along > -min_back:
		return {}
	if max_along > maxf(14.0 / zoom, shaft_len * 0.25):
		return {}
	if head_path_len < maxf(10.0 / zoom, shaft_len * 0.10) or head_path_len > shaft_len * 2.4:
		return {}
	if max_side < min_wing or min_side > -min_wing:
		return {}
	var big_w := maxf(max_side, -min_side)
	var small_w := minf(max_side, -min_side)
	if big_w > maxf(shaft_len * 0.65, 32.0 / zoom):
		return {}
	if small_w < big_w * 0.18:
		return {}

	return {"tail": p0, "tip": best_tip}


# A bent line with a head at its end, drawn in one go: [start, tip, middle]
func _detect_bent_arrow(raw: PackedVector2Array, avg_w: float) -> Array:
	var pts := _resample_path(raw, 96)
	var n := pts.size()
	if n < 40:
		return []
	# The tip is where the pen turns back for the first time.
	var tip := -1
	for i in range(int(n * 0.4), n - 4):
		var a := (pts[i] - pts[i - 4]).normalized()
		var b := (pts[mini(i + 4, n - 1)] - pts[i]).normalized()
		if a.dot(b) < -0.2:
			tip = i
			for k in range(i + 1, mini(i + 4, n - 4)):
				if (pts[k] - pts[k - 4]).normalized().dot((pts[k + 4] - pts[k]).normalized()) < a.dot(b):
					tip = k
			break
	if tip < 0:
		return []
	var step := pts[0].distance_to(pts[1])
	var shaft := step * tip
	var rest := step * (n - 1 - tip)
	if shaft * zoom < 40.0 or rest < maxf(shaft * 0.08, avg_w * 1.5) or rest > shaft * 1.3:
		return []
	var dir := (pts[tip] - pts[maxi(0, tip - 8)]).normalized()
	var side := Vector2(-dir.y, dir.x)
	var low := 0.0
	var high := 0.0
	for i in range(tip, n):
		var r := pts[i] - pts[tip]
		if r.length() > shaft * 0.5 or r.dot(dir) > shaft * 0.12:
			return []
		low = minf(low, r.dot(side))
		high = maxf(high, r.dot(side))
	var least := maxf(3.0 / zoom, shaft * 0.03)
	if high < least or low > -least:
		return []
	# One even bend, not a wave or a spiral
	var p0 := pts[0]
	var p1 := pts[tip]
	var mid := pts[tip / 2]
	if p0.distance_to(p1) < shaft * 0.45:
		return []
	var ctl := 2.0 * mid - (p0 + p1) * 0.5
	var off := 0.0
	for i in tip + 1:
		var t := i / float(tip)
		off = maxf(off, pts[i].distance_to(p0.lerp(ctl, t).lerp(ctl.lerp(p1, t), t)))
	return [p0, p1, mid] if off < maxf(shaft * 0.14, 8.0 / zoom) else []


func _detect_hand_drawn_arrow(raw_pts: PackedVector2Array, avg_w: float) -> Dictionary:
	var fwd := _try_detect_arrow_oriented(raw_pts, avg_w)
	if not fwd.is_empty():
		return fwd
	var rev_pts := PackedVector2Array()
	rev_pts.resize(raw_pts.size())
	var last_i := raw_pts.size() - 1
	for i in range(raw_pts.size()):
		rev_pts[i] = raw_pts[last_i - i]
	return _try_detect_arrow_oriented(rev_pts, avg_w)


func _recognize_and_snap_shape() -> void:
	_drag_no += 1
	var raw_pts := PackedVector2Array()
	for p in live.points:
		raw_pts.append(p)
	if live._lv != null:
		raw_pts.append_array(live._lv.pv)
	if raw_pts.size() < 3 and sampler.cp.size() >= 2:
		raw_pts = sampler.cp.duplicate()
	if raw_pts.size() < 3:
		return

	var path_len := 0.0
	for i in range(1, raw_pts.size()):
		path_len += raw_pts[i - 1].distance_to(raw_pts[i])

	var w_sum := 0.0
	var w_cnt := 0
	for w in live.widths:
		w_sum += w
		w_cnt += 1
	if live._lv != null:
		for w in live._lv.pw:
			w_sum += w
			w_cnt += 1
	var avg_w := (w_sum / float(w_cnt)) if w_cnt > 0 else _target_width()
	avg_w = maxf(0.5, avg_w)

	if path_len < maxf(24.0 / zoom, avg_w * 1.5):
		return

	var res := _resample_path(raw_pts, 48)
	var mn := res[0]
	var mx := res[0]
	for p in res:
		mn = mn.min(p)
		mx = mx.max(p)
	var bbox := Rect2(mn, mx - mn)
	var diag := bbox.size.length()
	if diag < 12.0 / zoom:
		return

	# 1. Hand-drawn Arrow test (run before Straight Line test; supports multiple drawing styles & reversed order)
	var arrow_det := _detect_hand_drawn_arrow(raw_pts, avg_w)
	if not arrow_det.is_empty():
		var tail_pt: Vector2 = arrow_det["tail"]
		var tip_pt: Vector2 = arrow_det["tip"]
		var d_a := tip_pt - tail_pt
		var shaft_len := d_a.length()
		var ang_a := d_a.angle()
		var snapped_card_a := snappedf(ang_a, PI * 0.5)
		if shaft_len * zoom >= 24.0 and absf(wrapf(ang_a - snapped_card_a, -PI, PI)) <= deg_to_rad(Tuning.straighten):
			tip_pt = tail_pt + Vector2.from_angle(snapped_card_a) * shaft_len
		_shape_snapped = true
		_shape_kind = "arrow"
		_shape_origin = tail_pt
		_shape_width = avg_w
		_shape_ref_vec = tip_pt - tail_pt
		live.is_dashed = line_dashed
		live.dash_scale = dash_length_scale
		live.gap_scale = dash_gap_scale
		live.shape_type = "arrow"
		live.arrow_head_scale = arrow_head_scale
		live.arrow_head_style = arrow_head_style & 7
		live.shape_control_points = PackedVector2Array([tail_pt, tip_pt])
		live.shape_half_size = Vector2.ZERO
		live.clear_preview()
		live.rebuild_shape_geometry(avg_w, false)
		live._dirty = true
		_refresh()
		return

	var bent := _detect_bent_arrow(raw_pts, avg_w)
	if not bent.is_empty():
		_shape_snapped = true
		_shape_kind = "arrow"
		_shape_origin = bent[0]
		_shape_width = avg_w
		_shape_ref_vec = bent[1] - bent[0]
		live.is_dashed = line_dashed
		live.dash_scale = dash_length_scale
		live.gap_scale = dash_gap_scale
		live.shape_type = "arrow"
		live.arrow_head_scale = arrow_head_scale
		live.arrow_head_style = arrow_head_style & 7
		live.shape_control_points = PackedVector2Array(bent)
		live.shape_half_size = Vector2.ZERO
		live.clear_preview()
		live.rebuild_shape_geometry(avg_w, false)
		live._dirty = true
		_refresh()
		return

	# 1b. Straight line test
	var p0 := raw_pts[0]
	var p1 := raw_pts[raw_pts.size() - 1]
	var chord := p0.distance_to(p1)
	var max_dev := 0.0
	for p in res:
		var cp := Geometry2D.get_closest_point_to_segment(p, p0, p1)
		max_dev = maxf(max_dev, cp.distance_to(p))

	if chord >= maxf(20.0 / zoom, path_len * (1.0 - 0.14 * Tuning.shape_loose)) and max_dev <= maxf(chord * Tuning.line_bend, 100.0 * Tuning.line_bend / zoom) * Tuning.shape_loose:
		var d := p1 - p0
		var ang := d.angle()
		var snapped_card := snappedf(ang, PI * 0.5)
		if chord * zoom >= 24.0 and absf(wrapf(ang - snapped_card, -PI, PI)) <= deg_to_rad(Tuning.straighten):
			p1 = p0 + Vector2.from_angle(snapped_card) * chord
		_shape_snapped = true
		_shape_kind = "line"
		_shape_origin = p0
		_shape_width = avg_w
		_shape_base_pts = PackedVector2Array([Vector2.ZERO, p1 - p0])
		_shape_ref_vec = p1 - p0
		live.is_dashed = line_dashed
		live.dash_scale = dash_length_scale
		live.gap_scale = dash_gap_scale
		live.shape_type = "line"
		live.shape_center = (p0 + p1) * 0.5
		live.shape_half_size = Vector2.ZERO
		live.shape_rotation = (p1 - p0).angle()
		_apply_snapped_shape_points(p0, _shape_base_pts, avg_w)
		_refresh()
		return

	# 2. Closed shape test (Circle/Ellipse vs Square/Rectangle vs Triangle vs Polygon/Mixed)
	var close_gap := p0.distance_to(p1)
	if close_gap > maxf(diag * 0.45, 42.0 / zoom) or path_len < diag * 1.7:
		var open_mixed := _detect_polygon_or_mixed_shape(raw_pts, diag, path_len, false)
		if not open_mixed.is_empty():
			var mcps: PackedVector2Array = open_mixed["cps"]
			var mcf: PackedByteArray = open_mixed["corners"]
			_snap_live_to_curve(mcps, avg_w, mcps[mcps.size() - 1], false, mcf)
			return
		var fitted_cps := _fit_adaptive_curve_control_points(raw_pts, avg_w, diag, path_len, chord)
		if fitted_cps.size() >= 3:
			_snap_live_to_curve(fitted_cps, avg_w, fitted_cps[fitted_cps.size() - 1], false)
		return

	var c := Vector2.ZERO
	for p in res:
		c += p
	c /= float(res.size())

	# PCA axis estimation
	var cov_xx := 0.0
	var cov_xy := 0.0
	var cov_yy := 0.0
	for p in res:
		var rel := p - c
		cov_xx += rel.x * rel.x
		cov_xy += rel.x * rel.y
		cov_yy += rel.y * rel.y
	var pca_ang := 0.5 * atan2(2.0 * cov_xy, cov_xx - cov_yy)

	# 2a. Circle & Ellipse fit
	var u := Vector2.from_angle(pca_ang)
	var v := Vector2(-u.y, u.x)
	var min_u := INF
	var max_u := -INF
	var min_v := INF
	var max_v := -INF
	for p in res:
		var rel := p - c
		var pu := rel.dot(u)
		var pv := rel.dot(v)
		min_u = minf(min_u, pu)
		max_u = maxf(max_u, pu)
		min_v = minf(min_v, pv)
		max_v = maxf(max_v, pv)

	var rx := 0.5 * (max_u - min_u)
	var ry := 0.5 * (max_v - min_v)
	var ec := c + u * (0.5 * (min_u + max_u)) + v * (0.5 * (min_v + max_v))

	var r_sum := 0.0
	for p in res:
		r_sum += p.distance_to(ec)
	var r_mean := r_sum / float(res.size())

	var c_err_sq := 0.0
	for p in res:
		var diff := p.distance_to(ec) - r_mean
		c_err_sq += diff * diff
	var err_circle := sqrt(c_err_sq / float(res.size())) / maxf(1.0, r_mean)

	var err_ellipse := INF
	if rx >= 2.0 and ry >= 2.0:
		var e_err_sq := 0.0
		for p in res:
			var rel := p - ec
			var du := rel.dot(u) / rx
			var dv := rel.dot(v) / ry
			var d_el := sqrt(du * du + dv * dv) - 1.0
			e_err_sq += d_el * d_el
		err_ellipse = sqrt(e_err_sq / float(res.size()))

	var oval_is_circle := (minf(rx, ry) / maxf(0.001, maxf(rx, ry)) >= 0.82)
	var err_oval := err_circle if oval_is_circle else minf(err_circle, err_ellipse)

	# 2b. Square & Rectangle fit across candidate orientations
	var cand_angles: Array[float] = []
	for ai in range(18):
		cand_angles.append(deg_to_rad(float(ai) * 5.0))
	cand_angles.append(fposmod(pca_ang, PI * 0.5))

	var best_rect_err := INF
	var best_theta := 0.0
	var best_w := 0.0
	var best_h := 0.0
	var best_rc := c

	for theta in cand_angles:
		var cs := cos(-theta)
		var sn := sin(-theta)
		var rmin_x := INF
		var rmax_x := -INF
		var rmin_y := INF
		var rmax_y := -INF
		for p in res:
			var rel := p - c
			var lx := rel.x * cs - rel.y * sn
			var ly := rel.x * sn + rel.y * cs
			rmin_x = minf(rmin_x, lx)
			rmax_x = maxf(rmax_x, lx)
			rmin_y = minf(rmin_y, ly)
			rmax_y = maxf(rmax_y, ly)

		var rw := rmax_x - rmin_x
		var rh := rmax_y - rmin_y
		if rw < 4.0 or rh < 4.0:
			continue

		var sq_sum := 0.0
		for p in res:
			var rel := p - c
			var lx := rel.x * cs - rel.y * sn
			var ly := rel.x * sn + rel.y * cs
			var sd := minf(minf(absf(lx - rmin_x), absf(rmax_x - lx)), minf(absf(ly - rmin_y), absf(rmax_y - ly)))
			sq_sum += sd * sd
		var err_r := sqrt(sq_sum / float(res.size())) / maxf(1.0, minf(rw, rh) * 0.5)
		if err_r < best_rect_err:
			best_rect_err = err_r
			best_theta = theta
			best_w = rw
			best_h = rh
			var mid_local := Vector2(0.5 * (rmin_x + rmax_x), 0.5 * (rmin_y + rmax_y))
			best_rc = c + mid_local.rotated(theta)

	# 2c. Triangle fit (max-area 3-corner search + refinement)
	var v0 := res[0]
	var best_d0 := -1.0
	for p in res:
		var dc := p.distance_squared_to(c)
		if dc > best_d0:
			best_d0 = dc
			v0 = p
	var v1 := res[0]
	var best_d1 := -1.0
	for p in res:
		var d1 := p.distance_squared_to(v0)
		if d1 > best_d1:
			best_d1 = d1
			v1 = p
	var v2 := res[0]
	var best_a2 := -1.0
	for p in res:
		var a2 := absf((v1 - v0).cross(p - v0))
		if a2 > best_a2:
			best_a2 = a2
			v2 = p
	var best_a0 := -1.0
	for p in res:
		var a0 := absf((v2 - v1).cross(p - v1))
		if a0 > best_a0:
			best_a0 = a0
			v0 = p

	var err_tri := INF
	var e01 := v0.distance_to(v1)
	var e12 := v1.distance_to(v2)
	var e20 := v2.distance_to(v0)
	var min_edge := minf(e01, minf(e12, e20))
	if min_edge >= maxf(8.0 / zoom, diag * 0.2):
		var a_tri0 := absf((v1 - v0).angle_to(v2 - v0))
		var a_tri1 := absf((v2 - v1).angle_to(v0 - v1))
		var a_tri2 := absf((v0 - v2).angle_to(v1 - v2))
		var min_ang := minf(a_tri0, minf(a_tri1, a_tri2))
		if min_ang >= deg_to_rad(18.0):
			var t_sq := 0.0
			for p in res:
				var d_ab := p.distance_to(Geometry2D.get_closest_point_to_segment(p, v0, v1))
				var d_bc := p.distance_to(Geometry2D.get_closest_point_to_segment(p, v1, v2))
				var d_ca := p.distance_to(Geometry2D.get_closest_point_to_segment(p, v2, v0))
				var md := minf(d_ab, minf(d_bc, d_ca))
				t_sq += md * md
			err_tri = sqrt(t_sq / float(res.size())) / maxf(1.0, r_mean)

	var oval_ok := err_oval <= 0.16
	var rect_ok := best_rect_err <= 0.14
	var tri_ok := err_tri <= 0.14
	if not oval_ok and not rect_ok and not tri_ok:
		var poly_det := _detect_polygon_or_mixed_shape(raw_pts, diag, path_len, true)
		if not poly_det.is_empty():
			var pcps: PackedVector2Array = poly_det["cps"]
			var pcf: PackedByteArray = poly_det["corners"]
			_snap_live_to_curve(pcps, avg_w, pcps[pcps.size() - 1], true, pcf)
			return
		var fitted_closed := _fit_adaptive_curve_control_points(raw_pts, avg_w, diag, path_len, chord)
		if fitted_closed.size() >= 3:
			if fitted_closed.size() >= 4 and fitted_closed[0].distance_to(fitted_closed[fitted_closed.size() - 1]) <= maxf(diag * 0.18, 22.0 / zoom):
				fitted_closed.remove_at(fitted_closed.size() - 1)
			_snap_live_to_curve(fitted_closed, avg_w, fitted_closed[fitted_closed.size() - 1], true)
		return

	if tri_ok and (not oval_ok or err_tri < err_oval) and (not rect_ok or err_tri < best_rect_err * 0.94):
		var tri_c := (v0 + v1 + v2) / 3.0
		_shape_snapped = true
		_shape_kind = "triangle"
		_shape_origin = tri_c
		_shape_width = avg_w
		_shape_init_rot = 0.0
		_shape_init_cps = PackedVector2Array([v0, v1, v2])
		live.is_dashed = line_dashed
		live.dash_scale = dash_length_scale
		live.gap_scale = dash_gap_scale
		live.shape_type = "triangle"
		live.shape_center = tri_c
		live.shape_half_size = Vector2.ZERO
		live.shape_rotation = 0.0
		live.shape_control_points = _shape_init_cps.duplicate()
		_shape_base_pts = PackedVector2Array([v0 - tri_c, v1 - tri_c, v2 - tri_c, v0 - tri_c])
		_shape_ref_vec = live_tip - tri_c
		_apply_snapped_shape_points(tri_c, _shape_base_pts, avg_w)
		_refresh()
		return

	# Slight bias toward circle when both fit tightly and aspect is round, else pick lower error
	var choose_oval := oval_ok and (not rect_ok or err_oval <= best_rect_err)
	if choose_oval:
		_shape_snapped = true
		_shape_kind = "circle"
		_shape_origin = ec
		_shape_width = avg_w
		live.is_dashed = line_dashed
		live.dash_scale = dash_length_scale
		live.gap_scale = dash_gap_scale
		live.shape_type = "circle"
		live.shape_center = ec
		if oval_is_circle:
			_shape_init_half_size = Vector2(r_mean, r_mean)
			_shape_init_rot = 0.0
			_shape_base_pts = _build_ellipse_points(r_mean, r_mean, 0.0, 64)
		else:
			_shape_init_half_size = Vector2(rx, ry)
			_shape_init_rot = pca_ang
			_shape_base_pts = _build_ellipse_points(rx, ry, pca_ang, 64)
		live.shape_half_size = _shape_init_half_size
		live.shape_rotation = _shape_init_rot
		_shape_ref_vec = live_tip - ec
		_apply_snapped_shape_points(ec, _shape_base_pts, avg_w)
		_refresh()
	else:
		# Snap near-axis-aligned rectangles to clean 0°
		var snap_0 := snappedf(best_theta, PI * 0.5)
		if absf(wrapf(best_theta - snap_0, -PI, PI)) <= deg_to_rad(8.0):
			best_theta = snap_0
		if minf(best_w, best_h) / maxf(0.001, maxf(best_w, best_h)) >= 0.85:
			var side := (best_w + best_h) * 0.5
			best_w = side
			best_h = side
		_shape_snapped = true
		_shape_kind = "rect"
		_shape_origin = best_rc
		_shape_width = avg_w
		_shape_init_half_size = Vector2(best_w * 0.5, best_h * 0.5)
		_shape_init_rot = best_theta
		live.is_dashed = line_dashed
		live.dash_scale = dash_length_scale
		live.gap_scale = dash_gap_scale
		live.shape_type = "rect"
		live.shape_center = best_rc
		live.shape_half_size = _shape_init_half_size
		live.shape_rotation = _shape_init_rot
		_shape_base_pts = _build_rect_points(best_w * 0.5, best_h * 0.5, best_theta)
		_shape_ref_vec = live_tip - best_rc
		_apply_snapped_shape_points(best_rc, _shape_base_pts, avg_w)
		_refresh()


func _smooth_polyline_preserve_ends(pts: PackedVector2Array, passes: int = 6) -> PackedVector2Array:
	var n := pts.size()
	if n < 3 or passes <= 0:
		return pts.duplicate()
	var cur := pts.duplicate()
	var nxt := PackedVector2Array()
	nxt.resize(n)
	const LAMBDA := 0.5
	const MU := -0.52
	for _p in range(passes):
		nxt[0] = cur[0]
		nxt[n - 1] = cur[n - 1]
		for i in range(1, n - 1):
			var mid := 0.5 * (cur[i - 1] + cur[i + 1])
			nxt[i] = cur[i] + LAMBDA * (mid - cur[i])
		cur[0] = nxt[0]
		cur[n - 1] = nxt[n - 1]
		for i in range(1, n - 1):
			var mid := 0.5 * (nxt[i - 1] + nxt[i + 1])
			cur[i] = nxt[i] + MU * (mid - nxt[i])
	return cur


func _make_uniform_knot_indices(n_res: int, count: int) -> PackedInt32Array:
	var c := clampi(count, 2, n_res)
	var out := PackedInt32Array()
	out.resize(c)
	out[0] = 0
	for i in range(1, c - 1):
		out[i] = roundi(float(i) * float(n_res - 1) / float(c - 1))
	out[c - 1] = n_res - 1
	return out


func _max_spline_error(res_pts: PackedVector2Array, indices: PackedInt32Array, min_idx_gap: int) -> float:
	var max_d := 0.0
	for s in range(indices.size() - 1):
		var ev := _eval_spline_span_error(res_pts, indices, s, min_idx_gap)
		max_d = maxf(max_d, float(ev["max_dist"]))
	return max_d


func _eval_spline_span_error(res_pts: PackedVector2Array, indices: PackedInt32Array, span_idx: int, min_idx_gap: int) -> Dictionary:
	var n_idx := indices.size()
	var i_a := indices[span_idx]
	var i_b := indices[span_idx + 1]
	var cps := PackedVector2Array()
	cps.resize(n_idx)
	for k in range(n_idx):
		cps[k] = res_pts[indices[k]]
	var sp := Stroke.solve_natural_spline(cps)

	const SPAN_SUBDIV := 16
	var span_poly := PackedVector2Array()
	span_poly.resize(SPAN_SUBDIV + 1)
	for k in range(SPAN_SUBDIV + 1):
		span_poly[k] = Stroke.eval_natural_spline_span(cps, sp, span_idx, float(k) / float(SPAN_SUBDIV))

	var max_dist := 0.0
	var split_dist := 0.0
	var worst_idx := -1
	var sum_sq := 0.0
	var cnt := 0
	for j in range(i_a + 1, i_b):
		var pt := res_pts[j]
		var md_sq := INF
		for k in range(SPAN_SUBDIV):
			var cp := Geometry2D.get_closest_point_to_segment(pt, span_poly[k], span_poly[k + 1])
			md_sq = minf(md_sq, pt.distance_squared_to(cp))
		var md := sqrt(md_sq)
		sum_sq += md_sq
		cnt += 1
		if md > max_dist:
			max_dist = md
		if j - i_a >= min_idx_gap and i_b - j >= min_idx_gap and md > split_dist:
			split_dist = md
			worst_idx = j

	return {
		"max_dist": max_dist,
		"split_dist": split_dist,
		"worst_idx": worst_idx,
		"sum_sq": sum_sq,
		"count": cnt
	}


func _insert_sorted_index(indices: PackedInt32Array, val: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(indices.size() + 1)
	var inserted := false
	var w := 0
	for i in range(indices.size()):
		if not inserted and val < indices[i]:
			out[w] = val
			w += 1
			inserted = true
		out[w] = indices[i]
		w += 1
	if not inserted:
		out[w] = val
	return out


func _fit_adaptive_curve_control_points(raw_pts: PackedVector2Array, avg_w: float, diag: float, path_len: float, chord: float) -> PackedVector2Array:
	var n_res := clampi(roundi(path_len / maxf(2.0, avg_w * 0.6)), 64, 240)
	var res_raw := _resample_path(raw_pts, n_res)
	var res_smooth := _smooth_polyline_preserve_ends(res_raw, 6)
	n_res = res_smooth.size()
	if n_res < 4:
		return PackedVector2Array()

	var curve_scale := maxf(diag, path_len * 0.25)

	# 1. Compact 3-point quadratic Bezier evaluated geometrically along its sampled curve
	if chord >= diag * 0.25:
		var q_p0 := raw_pts[0]
		var q_p2 := raw_pts[raw_pts.size() - 1]
		var q_num := Vector2.ZERO
		var q_den := 0.0
		for ri in range(1, n_res - 1):
			var t := float(ri) / float(n_res - 1)
			var u_q := 1.0 - t
			var w_q := 2.0 * u_q * t
			q_num += w_q * (res_smooth[ri] - (u_q * u_q) * q_p0 - (t * t) * q_p2)
			q_den += w_q * w_q
		if q_den > 1e-6 and curve_scale > 1e-3:
			var q_p1 := q_num / q_den
			if q_p1.distance_to(0.5 * (q_p0 + q_p2)) <= maxf(diag * 2.0, path_len * 0.9):
				const Q_SUBDIV := 32
				var q_poly := PackedVector2Array()
				q_poly.resize(Q_SUBDIV + 1)
				for qi in range(Q_SUBDIV + 1):
					q_poly[qi] = Stroke.eval_quad_bezier(q_p0, q_p1, q_p2, float(qi) / float(Q_SUBDIV))
				var q_sq := 0.0
				var max_quad_dev := 0.0
				for ri in range(n_res):
					var pt := res_smooth[ri]
					var best_sq := INF
					for qi in range(Q_SUBDIV):
						var cp := Geometry2D.get_closest_point_to_segment(pt, q_poly[qi], q_poly[qi + 1])
						best_sq = minf(best_sq, pt.distance_squared_to(cp))
					var d := sqrt(best_sq)
					q_sq += best_sq
					max_quad_dev = maxf(max_quad_dev, d)
				var err_quad := sqrt(q_sq / float(n_res)) / curve_scale
				var quad_max_cap := maxf(curve_scale * 0.075, maxf(avg_w * 2.0, 9.0 / zoom))
				if err_quad <= 0.055 and max_quad_dev <= quad_max_cap:
					return PackedVector2Array([q_p0, q_p1, q_p2])

	# 2. C2 Natural Cubic Spline fit (smooth continuous curvature, minimal knots, zero straight-leg kinks)
	var tol := clampf(curve_scale * 0.015, maxf(avg_w * 0.65, 2.5 / zoom), maxf(avg_w * 1.8, 7.0 / zoom))
	var max_cps := clampi(roundi(path_len / maxf(55.0 / zoom, avg_w * 13.0)) + 4, 6, 16)
	var min_idx_gap := clampi(roundi(float(n_res) / float(max_cps * 3)), 3, 7)

	# Prefer clean evenly spaced C2 splines (4..7 knots) whenever within tolerance
	var indices := PackedInt32Array()
	for u_count in [4, 5, 6, 7]:
		if u_count <= max_cps and u_count <= n_res:
			var u_idx := _make_uniform_knot_indices(n_res, u_count)
			if _max_spline_error(res_smooth, u_idx, min_idx_gap) <= tol:
				indices = u_idx
				break

	if indices.is_empty():
		# Seed 4 initial knots on main path bends via furthest chord deviation
		indices = PackedInt32Array([0, n_res - 1])
		for _seed in range(2):
			var best_j := -1
			var best_d := -1.0
			var widest_s := -1
			var widest_span := 0
			for s in range(indices.size() - 1):
				var i_a := indices[s]
				var i_b := indices[s + 1]
				if i_b - i_a > widest_span:
					widest_span = i_b - i_a
					widest_s = s
				var pa := res_smooth[i_a]
				var pb := res_smooth[i_b]
				for j in range(i_a + min_idx_gap, i_b - min_idx_gap + 1):
					var cp := Geometry2D.get_closest_point_to_segment(res_smooth[j], pa, pb)
					var d := res_smooth[j].distance_squared_to(cp)
					if d > best_d:
						best_d = d
						best_j = j
			if best_j == -1 and widest_s != -1 and widest_span >= min_idx_gap * 2:
				best_j = int((indices[widest_s] + indices[widest_s + 1]) / 2)
			if best_j != -1:
				indices = _insert_sorted_index(indices, best_j)

		# Iterative worst-span knot insertion until within error tolerance or max_cps reached
		while indices.size() < max_cps:
			var best_err := 0.0
			var best_idx := -1
			for s in range(indices.size() - 1):
				var ev := _eval_spline_span_error(res_smooth, indices, s, min_idx_gap)
				var sd := float(ev["split_dist"])
				var wi := int(ev["worst_idx"])
				if wi != -1 and sd > best_err:
					best_err = sd
					best_idx = wi
			if best_idx == -1 or best_err <= tol:
				break
			indices = _insert_sorted_index(indices, best_idx)

		# Local redundant-knot pruning to keep control handles minimal and smooth
		var k := indices.size() - 2
		while k >= 1 and indices.size() > 4:
			var trial := indices.duplicate()
			trial.remove_at(k)
			var local_max := 0.0
			var s_from := maxi(0, k - 2)
			var s_to := mini(trial.size() - 2, k)
			for s in range(s_from, s_to + 1):
				var ev := _eval_spline_span_error(res_smooth, trial, s, min_idx_gap)
				local_max = maxf(local_max, float(ev["max_dist"]))
			if local_max <= tol * 1.15:
				indices = trial
			k -= 1

		# Prefer uniform spacing for superior roundness if equal/fewer knots also stay accurate
		if indices.size() >= 6:
			for u_cnt in [indices.size() - 1, indices.size()]:
				if u_cnt >= 4 and u_cnt <= n_res:
					var u_idx := _make_uniform_knot_indices(n_res, u_cnt)
					if _max_spline_error(res_smooth, u_idx, min_idx_gap) <= tol * 1.1:
						indices = u_idx
						break

	var total_sq := 0.0
	var total_cnt := 0
	for s in range(indices.size() - 1):
		var ev := _eval_spline_span_error(res_smooth, indices, s, min_idx_gap)
		total_sq += float(ev["sum_sq"])
		total_cnt += int(ev["count"])
	var rms := sqrt(total_sq / float(maxi(1, total_cnt)))
	if rms > maxf(tol * 2.0, curve_scale * 0.10):
		return PackedVector2Array()

	var cps := PackedVector2Array()
	cps.resize(indices.size())
	for i in range(indices.size()):
		cps[i] = res_smooth[indices[i]]
	cps[0] = raw_pts[0]
	cps[cps.size() - 1] = raw_pts[raw_pts.size() - 1]
	return cps


func _rdp_simplify_indices(pts: PackedVector2Array, eps: float) -> PackedInt32Array:
	var n := pts.size()
	if n <= 2:
		var triv := PackedInt32Array()
		for i in range(n):
			triv.append(i)
		return triv
	var keep := PackedByteArray()
	keep.resize(n)
	keep.fill(0)
	keep[0] = 1
	keep[n - 1] = 1
	var stack: Array[Vector2i] = [Vector2i(0, n - 1)]
	var eps_sq := eps * eps
	while not stack.is_empty():
		var seg: Vector2i = stack.pop_back()
		var a := seg.x
		var b := seg.y
		if b - a <= 1:
			continue
		var pa := pts[a]
		var pb := pts[b]
		var best_d_sq := -1.0
		var best_i := -1
		for i in range(a + 1, b):
			var cp := Geometry2D.get_closest_point_to_segment(pts[i], pa, pb)
			var d_sq := pts[i].distance_squared_to(cp)
			if d_sq > best_d_sq:
				best_d_sq = d_sq
				best_i = i
		if best_i != -1 and best_d_sq > eps_sq:
			keep[best_i] = 1
			stack.append(Vector2i(a, best_i))
			stack.append(Vector2i(best_i, b))
	var out := PackedInt32Array()
	for i in range(n):
		if keep[i] != 0:
			out.append(i)
	return out


func _local_corner_angle(pts: PackedVector2Array, pt_idx: int, n_len: int, closed: bool, win: int = 2) -> float:
	if n_len < 5:
		return 0.0
	var i_prev := (pt_idx - win + n_len) % n_len if closed else maxi(0, pt_idx - win)
	var i_next := (pt_idx + win) % n_len if closed else mini(n_len - 1, pt_idx + win)
	var p_cur := pts[pt_idx]
	var v1 := p_cur - pts[i_prev]
	var v2 := pts[i_next] - p_cur
	if v1.length_squared() < 1e-4 or v2.length_squared() < 1e-4:
		return 0.0
	return acos(clampf(v1.normalized().dot(v2.normalized()), -1.0, 1.0))


func _polyline_rms(rpts: PackedVector2Array, sampled: PackedVector2Array) -> float:
	if rpts.is_empty() or sampled.size() < 2:
		return INF
	var sum_sq := 0.0
	for p in rpts:
		var md_sq := INF
		for s_i in range(sampled.size() - 1):
			var cp := Geometry2D.get_closest_point_to_segment(p, sampled[s_i], sampled[s_i + 1])
			md_sq = minf(md_sq, p.distance_squared_to(cp))
		sum_sq += md_sq
	return sqrt(sum_sq / float(rpts.size()))


func _detect_polygon_or_mixed_shape(raw_pts: PackedVector2Array, diag: float, path_len: float, is_closed: bool) -> Dictionary:
	if raw_pts.size() < 4 or diag < 14.0 / maxf(0.1, zoom):
		return {}
	var rpts := _resample_path(raw_pts, 64)
	var n_r := rpts.size()
	if n_r < 6:
		return {}
	var inv_z := 1.0 / maxf(0.1, zoom)
	var eps := clampf(diag * 0.042, 3.5 * inv_z, 22.0 * inv_z)
	var min_straight_len := maxf(diag * 0.14, 18.0 * inv_z)
	if is_closed:
		var ctr := Vector2.ZERO
		for p in rpts:
			ctr += p
		ctr /= float(n_r)
		var far_i := 0
		var far_d := -1.0
		for i in range(n_r):
			var d := rpts[i].distance_squared_to(ctr)
			if d > far_d:
				far_d = d
				far_i = i
		var loop_pts := PackedVector2Array()
		loop_pts.resize(n_r + 1)
		for i in range(n_r):
			loop_pts[i] = rpts[(far_i + i) % n_r]
		loop_pts[n_r] = loop_pts[0]
		var idx := _rdp_simplify_indices(loop_pts, eps)
		if idx.size() >= 2 and idx[idx.size() - 1] == n_r:
			idx.remove_at(idx.size() - 1)
		var min_v_dist := maxf(diag * 0.08, 12.0 * inv_z)
		var changed := true
		while changed and idx.size() > 3:
			changed = false
			for i in range(idx.size()):
				var j := (i + 1) % idx.size()
				if loop_pts[idx[i]].distance_to(loop_pts[idx[j]]) < min_v_dist:
					idx.remove_at(j)
					changed = true
					break
		changed = true
		while changed and idx.size() > 3:
			changed = false
			var m := idx.size()
			for i in range(m):
				var p_prev := loop_pts[idx[(i + m - 1) % m]]
				var p_cur := loop_pts[idx[i]]
				var p_next := loop_pts[idx[(i + 1) % m]]
				var d1 := (p_cur - p_prev).normalized()
				var d2 := (p_next - p_cur).normalized()
				if d1.length_squared() > 0.001 and d2.length_squared() > 0.001:
					var turn := acos(clampf(d1.dot(d2), -1.0, 1.0))
					if turn < deg_to_rad(16.0):
						idx.remove_at(i)
						changed = true
						break
		var vc := idx.size()
		if vc < 3 or vc > 14:
			return {}
		var verts := PackedVector2Array()
		verts.resize(vc)
		for i in range(vc):
			verts[i] = loop_pts[idx[i]]
		var edge_straight: Array[bool] = []
		edge_straight.resize(vc)
		for i in range(vc):
			var ia := idx[i]
			var ib := idx[(i + 1) % vc]
			var pa := verts[i]
			var pb := verts[(i + 1) % vc]
			var elen := pa.distance_to(pb)
			var max_edev := 0.0
			var k := ia
			while k != ib:
				var cp := Geometry2D.get_closest_point_to_segment(loop_pts[k], pa, pb)
				max_edev = maxf(max_edev, loop_pts[k].distance_to(cp))
				k = (k + 1) % n_r
			edge_straight[i] = (elen >= min_straight_len and max_edev <= minf(elen * 0.06, maxf(elen * 0.045, 3.5 * inv_z)))
		var corners := PackedByteArray()
		corners.resize(vc)
		for i in range(vc):
			var local_turn := _local_corner_angle(loop_pts, idx[i], n_r, true, 2)
			var prev_e := edge_straight[(i + vc - 1) % vc]
			var next_e := edge_straight[i]
			corners[i] = 1 if ((prev_e and next_e and local_turn >= deg_to_rad(32.0)) or ((prev_e or next_e) and local_turn >= deg_to_rad(52.0))) else 0
		var sampled := Stroke.sample_curve_control_points(verts, true, corners)
		if sampled.size() < 4:
			return {}
		var rms := _polyline_rms(rpts, sampled)
		if rms > maxf(diag * 0.075, 11.0 * inv_z):
			return {}
		return {"cps": verts, "closed": true, "corners": corners}
	else:
		var idx := _rdp_simplify_indices(rpts, eps)
		var vc := idx.size()
		if vc < 3 or vc > 12:
			return {}
		var verts := PackedVector2Array()
		verts.resize(vc)
		for i in range(vc):
			verts[i] = rpts[idx[i]]
		verts[0] = raw_pts[0]
		verts[vc - 1] = raw_pts[raw_pts.size() - 1]
		var edge_straight: Array[bool] = []
		edge_straight.resize(vc - 1)
		for i in range(vc - 1):
			var ia := idx[i]
			var ib := idx[i + 1]
			var pa := verts[i]
			var pb := verts[i + 1]
			var elen := pa.distance_to(pb)
			var max_edev := 0.0
			for k in range(ia + 1, ib):
				var cp := Geometry2D.get_closest_point_to_segment(rpts[k], pa, pb)
				max_edev = maxf(max_edev, rpts[k].distance_to(cp))
			edge_straight[i] = (elen >= min_straight_len and max_edev <= minf(elen * 0.055, maxf(elen * 0.04, 3.2 * inv_z)))
		var corners := PackedByteArray()
		corners.resize(vc)
		corners.fill(0)
		var sharp_count := 0
		for i in range(1, vc - 1):
			var local_turn := _local_corner_angle(rpts, idx[i], n_r, false, 2)
			var macro_d1 := (verts[i] - verts[i - 1]).normalized()
			var macro_d2 := (verts[i + 1] - verts[i]).normalized()
			var macro_turn := acos(clampf(macro_d1.dot(macro_d2), -1.0, 1.0))
			if local_turn >= deg_to_rad(52.0) and macro_turn >= deg_to_rad(45.0) and (edge_straight[i - 1] or edge_straight[i]):
				corners[i] = 1
				sharp_count += 1
		if sharp_count == 0:
			return {}
		if edge_straight[0] and corners[1] != 0:
			corners[0] = 1
		if edge_straight[vc - 2] and corners[vc - 2] != 0:
			corners[vc - 1] = 1
		var sampled := Stroke.sample_curve_control_points(verts, false, corners)
		var smooth_sampled := Stroke.sample_curve_control_points(verts, false)
		if sampled.size() < 3:
			return {}
		var rms := _polyline_rms(rpts, sampled)
		var smooth_rms := _polyline_rms(rpts, smooth_sampled)
		if rms > maxf(diag * 0.05, 8.5 * inv_z) or rms >= smooth_rms * 0.88:
			return {}
		return {"cps": verts, "closed": false, "corners": corners}


func _snap_live_to_curve(cps: PackedVector2Array, w: float, ref_end: Vector2, closed: bool = false, corner_flags: PackedByteArray = PackedByteArray()) -> void:
	_shape_snapped = true
	_shape_kind = "curve"
	_shape_width = w
	_shape_init_rot = 0.0
	_shape_init_cps = cps.duplicate()
	var sum_c := Vector2.ZERO
	for cp in cps:
		sum_c += cp
	live.shape_center = sum_c / float(cps.size())
	if closed or cps[0].distance_to(ref_end) < maxf(12.0 / zoom, 20.0):
		_shape_origin = live.shape_center
		_shape_ref_vec = live_tip - _shape_origin
	else:
		_shape_origin = cps[0]
		_shape_ref_vec = ref_end - _shape_origin
	live.is_dashed = line_dashed
	live.dash_scale = dash_length_scale
	live.gap_scale = dash_gap_scale
	live.shape_type = "curve"
	live.shape_control_points = cps.duplicate()
	live.curve_closed = closed
	live.curve_corner_flags = corner_flags.duplicate()
	live.shape_half_size = Vector2.ZERO
	live.shape_rotation = 0.0
	var sampled := Stroke.sample_curve_control_points(cps, closed, corner_flags)
	_shape_base_pts.resize(sampled.size())
	for i in range(sampled.size()):
		_shape_base_pts[i] = sampled[i] - _shape_origin
	_apply_snapped_shape_points(_shape_origin, _shape_base_pts, w)
	_refresh()


func _update_snapped_shape(screen_p: Vector2) -> void:
	if live == null or not _shape_snapped:
		return
	var wp := to_world(screen_p)
	live_tip = wp
	if _shape_kind == "line" or _shape_kind == "arrow":
		var p1 := wp
		var d := p1 - _shape_origin
		var len_d := d.length()
		if len_d > 0.001 and _is_shape_snap_active():
			var ang := d.angle()
			p1 = _shape_origin + Vector2.from_angle(snappedf(ang, deg_to_rad(Tuning.snap_deg))) * len_d
		elif live.is_highlighter and highlighter_straight_line and len_d * zoom >= 18.0:
			var ang := d.angle()
			var snapped_card := snappedf(ang, PI * 0.5)
			if absf(wrapf(ang - snapped_card, -PI, PI)) <= deg_to_rad(Tuning.straighten):
				p1 = _shape_origin + Vector2.from_angle(snapped_card) * len_d
		if not _is_shape_snap_active() and Snapper.on():
			snapper.gather(_drag_no)
			p1 = snapper.point(p1, false)
		if _shape_kind == "arrow":
			var was := live.shape_control_points
			live.shape_control_points = PackedVector2Array([_shape_origin, p1])
			if was.size() > 2:
				live.shape_control_points.append(_bend_along(was, _shape_origin, p1))
			live.clear_preview()
			live.rebuild_shape_geometry(_shape_width, false)
			live._dirty = true
		else:
			live.shape_center = (_shape_origin + p1) * 0.5
			live.shape_rotation = (p1 - _shape_origin).angle()
			_apply_snapped_shape_points(_shape_origin, PackedVector2Array([Vector2.ZERO, p1 - _shape_origin]), _shape_width)
	else:
		var ref_len := _shape_ref_vec.length()
		var cur_vec := wp - _shape_origin
		var cur_len := cur_vec.length()
		if ref_len > 1.0 and cur_len > 1.0:
			var scale_ratio := clampf(cur_len / ref_len, 0.1, 10.0)
			var rot_diff := _shape_ref_vec.angle_to(cur_vec)
			var target_rot := wrapf(_shape_init_rot + rot_diff, -PI, PI)
			if _is_shape_snap_active():
				target_rot = wrapf(snappedf(target_rot, deg_to_rad(Tuning.snap_deg)), -PI, PI)
				rot_diff = wrapf(target_rot - _shape_init_rot, -PI, PI)
			live.shape_rotation = target_rot
			if _shape_kind == "triangle" or _shape_kind == "curve":
				var next_cps := PackedVector2Array()
				next_cps.resize(_shape_init_cps.size())
				var sum_c := Vector2.ZERO
				for i in range(_shape_init_cps.size()):
					next_cps[i] = _shape_origin + (_shape_init_cps[i] - _shape_origin).rotated(rot_diff) * scale_ratio
					sum_c += next_cps[i]
				live.shape_control_points = next_cps
				if not next_cps.is_empty():
					live.shape_center = sum_c / float(next_cps.size())
				live.clear_preview()
				live.rebuild_shape_geometry(_shape_width, false)
				live._dirty = true
			else:
				live.shape_half_size = _shape_init_half_size * scale_ratio
				live.clear_preview()
				live.rebuild_shape_geometry(_shape_width, false)
				live._dirty = true


# Where the middle of a bent arrow goes when its ends move: the bend keeps its form.
static func _bend_along(was: PackedVector2Array, p0: Vector2, p1: Vector2) -> Vector2:
	var d := was[1] - was[0]
	if d.length_squared() < 0.0001:
		return (p0 + p1) * 0.5
	var r := (was[2] - was[0]) / d.length()
	var to := p1 - p0
	return p0 + r.rotated(to.angle() - d.angle()) * to.length()


# ---------------------------------------------------------------- Line Tool

func _is_shape_snap_active() -> bool:
	return Input.is_key_pressed(KEY_SHIFT) or not _snap_modifier_touches.is_empty()


func _reapply_active_shape_snap() -> void:
	if line_active:
		_update_line(cursor_pos)
		overlay.queue_redraw()
	elif _shape_snapped:
		_update_snapped_shape(cursor_pos)
		_refresh()
	elif selection_drag_mode == 3 or selection_drag_mode == 4:
		_handle_lasso_select_motion(cursor_pos)


func _on_lines(wp: Vector2) -> Vector2:
	if current_tool != Tool.LINE or aids.special != "" or aids.tools.any():
		return wp
	snapper.gather(_drag_no)
	return snapper.point(wp, Tuning.shape_snap > 0.5)


func _compute_line_end(raw_world: Vector2) -> Vector2:
	if not _is_shape_snap_active():
		return raw_world
	var d := raw_world - line_start
	var len_d := d.length()
	if len_d < 0.001:
		return raw_world
	var snapped_ang := snappedf(d.angle(), deg_to_rad(Tuning.snap_deg))
	return line_start + Vector2.from_angle(snapped_ang) * len_d


func _apply_direct_shape_geometry(target: Stroke, p0: Vector2, p1: Vector2, mode: String, w: float) -> void:
	target.shape_type = mode
	var snap_on := _is_shape_snap_active()
	if mode == "rect" or mode == "circle":
		var span := p1 - p0
		if snap_on:
			var side := maxf(absf(span.x), absf(span.y))
			span = Vector2((1.0 if span.x >= 0.0 else -1.0) * side, (1.0 if span.y >= 0.0 else -1.0) * side)
		var end_pt := p0 + span
		var mn := p0.min(end_pt)
		var mx := p0.max(end_pt)
		target.shape_center = (mn + mx) * 0.5
		target.shape_half_size = (mx - mn) * 0.5
		target.shape_rotation = 0.0
		target.rebuild_shape_geometry(w, false)
	elif mode == "triangle":
		var span := p1 - p0
		if snap_on:
			var side := maxf(absf(span.x), absf(span.y) / 0.8660254)
			span = Vector2((1.0 if span.x >= 0.0 else -1.0) * side, (1.0 if span.y >= 0.0 else -1.0) * side * 0.8660254)
		var end_pt := p0 + span
		var mn := p0.min(end_pt)
		var mx := p0.max(end_pt)
		var top_v := Vector2((mn.x + mx.x) * 0.5, mn.y)
		var bot_r := Vector2(mx.x, mx.y)
		var bot_l := Vector2(mn.x, mx.y)
		if end_pt.y < p0.y:
			top_v = Vector2((mn.x + mx.x) * 0.5, mx.y)
			bot_r = Vector2(mx.x, mn.y)
			bot_l = Vector2(mn.x, mn.y)
		target.shape_control_points = PackedVector2Array([top_v, bot_r, bot_l])
		target.shape_rotation = 0.0
		target.rebuild_shape_geometry(w, false)
	elif mode == "curve":
		var d := p1 - p0
		var l := d.length()
		var mid := (p0 + p1) * 0.5
		var perp := Vector2(-d.y, d.x).normalized() if l > 0.001 else Vector2.UP
		var bend := 0.0 if snap_on else l * 0.2
		target.shape_control_points = PackedVector2Array([p0, mid + perp * bend, p1])
		target.shape_rotation = 0.0
		target.rebuild_shape_geometry(w, false)
	elif mode == "arrow":
		target.shape_control_points = PackedVector2Array([p0, p1])
		if arrow_head_style & 8 != 0 and not snap_on:
			target.shape_control_points.append((p0 + p1) * 0.5 + (p1 - p0).orthogonal() * 0.2)
		target.rebuild_shape_geometry(w, false)
	elif mode == "coords":
		var span := p1 - p0
		if snap_on:
			var side := maxf(absf(span.x), absf(span.y))
			span = Vector2((1.0 if span.x >= 0.0 else -1.0) * side, (1.0 if span.y >= 0.0 else -1.0) * side)
		var end_pt := p0 + span
		var mn := p0.min(end_pt)
		var mx := p0.max(end_pt)
		target.shape_center = (mn + mx) * 0.5
		target.shape_half_size = (mx - mn) * 0.5
		target.shape_rotation = 0.0
		target.coord_axes_mode = clampi(coord_axes_mode, 0, 3)
		target.coord_arrows = clampi(coord_arrows, 0, 2)
		target.coord_ticks = coord_ticks
		target.coord_grid = coord_grid
		target.coord_tick_step = clampf(coord_tick_step, 8.0, 200.0)
		target.coord_origin_frac = Stroke.default_coord_origin_frac(target.coord_axes_mode)
		target.rebuild_shape_geometry(w, false)
	elif mode == "grid":
		var span := p1 - p0
		if snap_on:
			var side := maxf(absf(span.x), absf(span.y))
			span = Vector2((1.0 if span.x >= 0.0 else -1.0) * side, (1.0 if span.y >= 0.0 else -1.0) * side)
		var end_pt := p0 + span
		var mn := p0.min(end_pt)
		var mx := p0.max(end_pt)
		target.shape_center = (mn + mx) * 0.5
		target.shape_half_size = (mx - mn) * 0.5
		target.shape_rotation = 0.0
		target.grid_rows = clampi(grid_shape_rows, 1, 24)
		target.grid_cols = clampi(grid_shape_cols, 1, 24)
		target.rebuild_shape_geometry(w, false)
	else:
		target.points = PackedVector2Array([p0, p1])
		target.widths = PackedFloat32Array([w, w])
		target.shape_center = (p0 + p1) * 0.5
		target.shape_rotation = (p1 - p0).angle()
		target._recalculate_bounds()
		target._stale = true
		target._reset_incremental_bake()
	target._dirty = true


func _begin_line(screen_p: Vector2) -> void:
	if not _check_active_layer_drawable():
		return
	screen_p = aids.start(screen_p)
	if _has_selection():
		_clear_selection()
	line_active = true
	_drag_no += 1
	line_start = _on_lines(to_world(screen_p))
	line_end = line_start
	live = Stroke.new()
	live.layer_id = active_layer_id
	var is_rect_hl := (current_tool == Tool.HULL_HIGHLIGHTER and hull_highlighter_rect_mode)
	if aids.special == "tape":
		aids.dress_tape(live)
		_apply_direct_shape_geometry(live, line_start, line_end, "line", float(aids.value("tape_size")))
	elif is_rect_hl:
		live.is_highlighter = true
		live.is_hull = true
		live.is_dashed = false
		live.opacity = hull_highlighter_opacity
		live.fill_alpha = 0.0
		live.shape_corner_radius = rect_highlight_corner_radius
		live.color = _safe_color(highlighter_color_index)
		_apply_direct_shape_geometry(live, line_start, line_end, "rect", 1.0)
	else:
		live.is_highlighter = false
		live.is_dashed = line_dashed
		live.dash_scale = dash_length_scale
		live.gap_scale = dash_gap_scale
		live.fill_alpha = 0.22 if (line_shape_mode == "coords" and coord_grid) else (fill_opacity if (shape_fill_enabled and line_shape_mode != "line" and line_shape_mode != "coords") else 0.0)
		live.arrow_head_scale = arrow_head_scale
		live.arrow_head_style = arrow_head_style & 7
		live.shape_corner_radius = shape_corner_radius if (line_shape_mode == "rect" or line_shape_mode == "triangle") else 0.0
		live.color = _ink_for(line_start, _safe_color(color_index))
		_apply_direct_shape_geometry(live, line_start, line_end, line_shape_mode, brush_size)


func _update_line(screen_p: Vector2) -> void:
	var raw_w := _on_lines(to_world(aids.along(screen_p)))
	var is_rect_hl := (live != null and live.is_highlighter and live.is_hull)
	var eff_mode := "rect" if is_rect_hl else ("line" if aids.special == "tape" else line_shape_mode)
	line_end = _compute_line_end(raw_w) if (eff_mode == "line" or eff_mode == "arrow") else raw_w
	if live != null:
		_apply_direct_shape_geometry(live, line_start, line_end, eff_mode, 1.0 if is_rect_hl else (float(aids.value("tape_size")) if aids.special == "tape" else brush_size))
		if is_rect_hl:
			_refresh_live_stroke()


func _end_line(screen_p: Vector2) -> int:
	if not line_active or live == null:
		line_active = false
		live = null
		return 0
	var is_rect_hl := (live.is_highlighter and live.is_hull)
	var eff_mode := "rect" if is_rect_hl else ("line" if aids.special == "tape" else line_shape_mode)
	var raw_w := _on_lines(to_world(aids.along(screen_p)))
	aids.done()
	line_end = _compute_line_end(raw_w) if (eff_mode == "line" or eff_mode == "arrow") else raw_w
	line_active = false
	if to_screen(line_start).distance_to(to_screen(line_end)) < (6.0 if aids.special == "tape" else 1.5):
		live = null
		_sync_live_ink_viewport()
		if aids.special == "tape":
			aids.flip_tape(to_world(screen_p))
		if is_rect_hl:
			_refresh_highlighters()
		return 0
	_apply_direct_shape_geometry(live, line_start, line_end, eff_mode, 1.0 if is_rect_hl else (float(aids.value("tape_size")) if aids.special == "tape" else brush_size))
	live.finalize()
	if aids.special != "tape":
		tool_done.emit.call_deferred("highlighter" if is_rect_hl else "shape")
	var committed := live
	strokes.append(committed)
	if committed.is_highlighter:
		_insert_highlight_in_draw_order(committed)
	else:
		draw_order.append(committed)
	undo_stack.append({"type": "add_stroke", "stroke": committed})
	redo_stack.clear()
	live = null
	_sync_live_ink_viewport()
	var mask := _append_stroke_to_batches(committed) | _add_copies(committed)
	if not committed.is_highlighter and committed.shape_type == "curve":
		selected_strokes = [committed]
		selected_images.clear()
		selected_texts.clear()
		current_tool = Tool.LASSO_SELECT
		_recalculate_selection_bounds()
		tool_changed.emit()
	return mask


# ---------------------------------------------------------------- Text Tool

func _begin_text_drag(screen_p: Vector2) -> void:
	text_drag_active = true
	text_drag_start_screen = screen_p
	text_drag_start_world = to_world(screen_p)
	text_drag_cur_world = text_drag_start_world


func _end_text_drag(screen_p: Vector2) -> void:
	if not text_drag_active:
		return
	text_drag_active = false
	text_drag_cur_world = to_world(screen_p)
	if screen_p.distance_to(text_drag_start_screen) <= Tuning.drag_start:
		var existing := _find_text_at(text_drag_start_world)
		if existing != null:
			_begin_edit_text(existing, text_drag_start_world)
		else:
			_begin_new_text(text_drag_start_world, 0.0)
	else:
		var mn := text_drag_start_world.min(text_drag_cur_world)
		var sz := (text_drag_cur_world - text_drag_start_world).abs()
		var wrap_w := maxf(60.0 / zoom, sz.x)
		_begin_new_text(mn, wrap_w)


func _begin_new_text(world_pos: Vector2, wrap_w: float = 0.0) -> void:
	if not _check_active_layer_drawable():
		return
	if _is_editing_text():
		_commit_text_edit()
	_clear_selection()
	editing_text = NoteText.create(world_pos, "", text_size, _safe_color(color_index), wrap_w)
	editing_text.layer_id = active_layer_id
	editing_text_is_new = true
	editing_text_orig = {}
	_open_text_editor()


func _register_or_trigger_text_double_tap(txt: NoteText, screen_p: Vector2) -> bool:
	if txt == null or current_tool != Tool.LASSO_SELECT:
		_last_select_text_tap_item = null
		return false
	var now := Time.get_ticks_msec()
	if _last_select_text_tap_item == txt and (now - _last_select_text_tap_msec <= 400) and screen_p.distance_to(_last_select_text_tap_screen) <= 28.0:
		_last_select_text_tap_item = null
		_last_select_text_tap_msec = -10000
		_begin_edit_text(txt, to_world(screen_p))
		return true
	_last_select_text_tap_item = txt
	_last_select_text_tap_msec = now
	_last_select_text_tap_screen = screen_p
	return false


func _begin_edit_text(item: NoteText, caret_world_pos: Vector2 = Vector2.INF) -> void:
	if item == null:
		return
	if _is_editing_text():
		if editing_text == item:
			return
		_commit_text_edit()
	_clear_selection()
	editing_text = item
	editing_text_is_new = false
	editing_text_orig = {
		"runs": item.clone_runs(),
		"color": item.color,
		"font_size": item.font_size,
		"font_id": item.font_id,
		"max_width": item.max_width
	}
	text_size = item.font_size
	_open_text_editor(caret_world_pos)
	tool_changed.emit()


func _open_text_editor(caret_world_pos: Vector2 = Vector2.INF) -> void:
	if text_editor == null or editing_text == null:
		return
	text_editor.paper_color = paper_color
	text_editor.dark_mode = dark_mode
	_sync_text_editor_theme()
	text_editor.widest = view_px.x / maxf(zoom, 0.01) * 0.9
	text_editor.begin_edit(editing_text, zoom, caret_world_pos)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_sync_text_editor_layout()
	text_editor.show_virtual_keyboard()
	_update_text_format_menu()
	_refresh()


func _sync_text_editor_layout() -> void:
	if not _is_editing_text():
		return
	text_editor.view_zoom = zoom
	text_editor.paper_color = paper_color
	var scr := to_screen(editing_text.position)
	text_editor.position = scr - text_editor.pad
	text_editor.size = text_editor.get_preferred_screen_size(view_px)
	text_editor.queue_redraw()


func _on_text_editor_changed() -> void:
	if not _is_editing_text():
		return
	_typed = true
	_sync_text_editor_layout()
	_update_text_format_menu()
	tool_changed.emit()


func _on_text_editor_selection_changed() -> void:
	if not _is_editing_text():
		return
	_update_text_format_menu()
	tool_changed.emit()


func _commit_text_edit() -> void:
	if editing_text == null:
		return
	var item := editing_text
	var is_new := editing_text_is_new
	var orig := editing_text_orig
	_typing_ended()

	editing_text = null
	editing_text_is_new = false
	editing_text_orig = {}
	if text_editor != null:
		text_editor.settle()
		text_editor.end_edit()
	if text_format_menu != null:
		text_format_menu.visible = false
	if _sel_color_popup_mode == "text":
		_hide_sel_color_popup()
	_hide_tf_font_popup()

	if cursor_inside and hide_os_cursor:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	var has_content := not item.text.strip_edges().is_empty()
	if is_new:
		if has_content:
			item.recalculate_size()
			texts.append(item)
			draw_order.append(item)
			undo_stack.append({"type": "add_text", "text": item})
			redo_stack.clear()
	else:
		if not has_content:
			# Cleared existing text: remove it with undo support
			var idx := texts.find(item)
			if idx != -1:
				item.color = orig.get("color", item.color)
				item.font_size = float(orig.get("font_size", item.font_size))
				item.max_width = float(orig.get("max_width", item.max_width))
				item.set_runs(orig.get("runs", []))
				texts.remove_at(idx)
				draw_order.erase(item)
				undo_stack.append({
					"type": "lasso_erase",
					"strokes": [],
					"images": [],
					"texts": [[idx, item]]
				})
				redo_stack.clear()
		else:
			item.recalculate_size()
			var old_runs: Array = orig.get("runs", [])
			var new_runs := item.clone_runs()
			var changed :bool = (
				old_runs.size() != new_runs.size()
				or item.color != orig.get("color", Color.BLACK)
				or not is_equal_approx(item.font_size, float(orig.get("font_size", item.font_size)))
				or not is_equal_approx(item.max_width, float(orig.get("max_width", item.max_width)))
			)
			if not changed:
				for i in range(new_runs.size()):
					if str(old_runs[i].get("text", "")) != str(new_runs[i].get("text", "")) or not NoteText.styles_equal(old_runs[i], new_runs[i]):
						changed = true
						break
			if changed:
				undo_stack.append({
					"type": "edit_text",
					"text": item,
					"old_runs": old_runs,
					"new_runs": new_runs,
					"old_color": orig.get("color", item.color),
					"new_color": item.color,
					"old_size": float(orig.get("font_size", item.font_size)),
					"new_size": item.font_size,
					"old_max_w": float(orig.get("max_width", item.max_width)),
					"new_max_w": item.max_width
				})
				redo_stack.clear()
	_invalidate_render_batches()
	_refresh()
	tool_changed.emit()


func _cancel_text_edit() -> void:
	if editing_text != null and not editing_text_is_new and not editing_text_orig.is_empty():
		editing_text.color = editing_text_orig.get("color", editing_text.color)
		editing_text.font_size = float(editing_text_orig.get("font_size", editing_text.font_size))
		editing_text.font_id = str(editing_text_orig.get("font_id", editing_text.font_id))
		editing_text.max_width = float(editing_text_orig.get("max_width", editing_text.max_width))
		editing_text.set_runs(editing_text_orig.get("runs", []))
	_typing_ended()
	editing_text = null
	editing_text_is_new = false
	editing_text_orig = {}
	if text_editor != null:
		text_editor.end_edit()
	if text_format_menu != null:
		text_format_menu.visible = false
	if _sel_color_popup_mode == "text":
		_hide_sel_color_popup()
	_hide_tf_font_popup()
	if cursor_inside and hide_os_cursor:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


# ---------------------------------------------------------------- Erasers

func _should_partial_erase() -> bool:
	return eraser_partial and not (pen_inverted and pen_inverted_uses_whole_stroke)


func _begin_erase(screen_p: Vector2) -> int:
	if layers.size() > 1 and not _check_active_layer_drawable():
		return 0
	_set_raw_input_active(true)
	live_erasing = true
	_erase_ops = []
	last_erase_world = to_world(screen_p)
	return _erase_at(last_erase_world)


# On the screen.
func _eraser_px() -> float:
	var r := eraser_radius_px * (zoom if Tuning.eraser_on_page > 0.5 else 1.0)
	if Tuning.eraser_press > 0.5 and live_erasing and Time.get_ticks_msec() - pen_pressure_msec < 200:
		r *= lerpf(0.4, 2.0, PenDynamics.pen_pressure(pen_pressure))
	return r


func _erase_sweep(a: Vector2, b: Vector2) -> int:
	var r := _eraser_px() / zoom
	var dist := a.distance_to(b)
	var is_point := dist <= 1e-4
	var steps := 1 if is_point else maxi(1, ceili(dist / maxf(0.5, r * 0.5)))
	var sweep_rect := Rect2(a.min(b), (b - a).abs()).grow(r + 4.0)
	var partial := _should_partial_erase()
	var mask := 0
	var only_active := layers.size() > 1 and not (Tuning.layers_erase > 0.5)
	for s in _collect_candidate_strokes_in_rect(sweep_rect, true, eraser_affects_highlighters):
		if not is_item_editable(s) or (only_active and item_layer_id(s) != active_layer_id):
			continue
		var hit := false
		var pieces: Array = []
		if partial:
			pieces = [s]
			for step_idx in range(1, steps + 1):
				var wp := b if is_point else a.lerp(b, float(step_idx) / float(steps))
				var next: Array = []
				for ps: Stroke in pieces:
					var res := ps.erase_circle(wp, r)
					if bool(res["changed"]):
						hit = true
						next.append_array(res["pieces"])
					else:
						next.append(ps)
				pieces = next
				if pieces.is_empty():
					break
		else:
			for step_idx in range(1, steps + 1):
				if s.hit(b if is_point else a.lerp(b, float(step_idx) / float(steps)), r):
					hit = true
					break
		if not hit:
			continue
		var si := _find_stroke(s)
		var oi := _find_in_order(s)
		if si < 0 or oi < 0:
			continue
		mask |= _swap_strokes([s], pieces, si, oi)
		_erase_ops.append({"k": "s", "old": [s], "new": pieces, "i": si, "o": oi})
	return mask


func _erase_at(world_p: Vector2) -> int:
	return _erase_sweep(world_p, world_p)


# A tight scribble with the pen over some ink takes the ink away instead of adding to it.
func _scribble_away() -> int:
	var pts := live.points
	if pts.size() < 12:
		return 0
	var box := Rect2(pts[0], Vector2.ZERO)
	var way := 0.0
	for i in range(1, pts.size()):
		box = box.expand(pts[i])
		way += pts[i].distance_to(pts[i - 1])
	var across := box.size.length()
	if across * zoom < 14.0 or way < across * Tuning.scribble_tight:
		return 0
	# Back and forth, and not round and round.
	var most := 0
	for axis in 2:
		var least := box.size[axis] * 0.3
		var turns := 0
		var dir := 0.0
		var far := pts[0][axis]
		for p in pts:
			var d := p[axis] - far
			if dir == 0.0:
				if absf(d) > least:
					dir = signf(d)
					far = p[axis]
			elif d * dir > 0.0:
				far = p[axis]
			elif absf(d) > least:
				dir = -dir
				far = p[axis]
				turns += 1
		most = maxi(most, turns)
	if most < 5:
		return 0
	var hull := Geometry2D.convex_hull(pts)
	var hit: Array[Stroke] = []
	for s in _collect_candidate_strokes_in_rect(box, true, false):
		if not is_item_editable(s) or not _in_scope(s, Tuning.layers_erase > 0.5) or s.points.is_empty():
			continue
		var step := maxi(1, s.points.size() / 40)
		var n := 0
		var inside := 0
		for i in range(0, s.points.size(), step):
			n += 1
			inside += int(Geometry2D.is_point_in_polygon(s.points[i], hull))
		if inside * 10 >= n * 6:
			hit.append(s)
	if hit.is_empty():
		return 0
	var ops := []
	var mask := 0
	for s in hit:
		var si := _find_stroke(s)
		var oi := _find_in_order(s)
		if si >= 0 and oi >= 0:
			mask |= _swap_strokes([s], [], si, oi)
			ops.append({"k": "s", "old": [s], "new": [], "i": si, "o": oi})
	undo_stack.append({"type": "ops", "ops": ops})
	redo_stack.clear()
	aids.done()
	live = null
	_last_done = null
	_let_go_held()
	_sync_live_ink_viewport()
	mark_content_dirty()
	return mask


func _end_erase() -> void:
	_set_raw_input_active(false)
	live_erasing = false
	if not _erase_ops.is_empty():
		undo_stack.append({"type": "ops", "ops": _erase_ops})
		redo_stack.clear()
		tool_done.emit("eraser")
	_erase_ops = []


func _build_lasso_erase_grid() -> void:
	_lasso_grid.clear()
	_lasso_grid_cell = maxf(16.0, 64.0 / zoom)
	var inv := 1.0 / _lasso_grid_cell
	var vis := _visible_world_rect().grow(64.0 / zoom)
	_lasso_grid_min = Vector2i(floori(vis.position.x * inv), floori(vis.position.y * inv))
	_lasso_grid_max = Vector2i(floori(vis.end.x * inv), floori(vis.end.y * inv))

	var insert_item := func(obj: Variant, b: Rect2):
		if not is_item_editable(obj):
			return
		if not _in_scope(obj, (Tuning.layers_erase > 0.5)):
			return
		if not vis.intersects(b):
			return
		var x0 := maxi(_lasso_grid_min.x, floori(b.position.x * inv))
		var x1 := mini(_lasso_grid_max.x, floori(b.end.x * inv))
		var y0 := maxi(_lasso_grid_min.y, floori(b.position.y * inv))
		var y1 := mini(_lasso_grid_max.y, floori(b.end.y * inv))
		for cy in range(y0, y1 + 1):
			for cx in range(x0, x1 + 1):
				var key := Vector2i(cx, cy)
				if not _lasso_grid.has(key):
					_lasso_grid[key] = [obj]
				else:
					(_lasso_grid[key] as Array).append(obj)

	for g: Dictionary in _stack.groups:
		for s: Stroke in g["mid"]:
			insert_item.call(s, s.bounds)
	for list: Array in _stack.lists(): for entry: Dictionary in list:
		var kind: String = entry["kind"]
		if kind == "mesh":
			if not vis.intersects(entry["bounds"]):
				continue
			for s: Stroke in entry["strokes"]:
				insert_item.call(s, s.bounds)
		elif kind == "dynamic_stroke":
			var s: Stroke = entry["stroke"]
			insert_item.call(s, s.bounds)
		else:
			var txt: NoteText = entry["text"]
			insert_item.call(txt, txt.get_bounds())

	for key in _hl_color_batches:
		var hb: Dictionary = _hl_color_batches[key]
		if not vis.intersects(hb["bounds"]):
			continue
		for ch in hb["chunks"]:
			if not vis.intersects(ch["bounds"]):
				continue
			for s: Stroke in ch["strokes"]:
				insert_item.call(s, s.bounds)

	for s: Stroke in _bg_hl_strokes:
		insert_item.call(s, s.bounds)
	for s: Stroke in _top_hl_strokes:
		insert_item.call(s, s.bounds)


func _flush_lasso_erase_visuals() -> void:
	_lasso_erase_flush_pending = false
	var m := _lasso_pending_erase_mask
	if m != 0:
		var now_ms := Time.get_ticks_msec()
		if lasso_active and (now_ms - _last_lasso_erase_flush_msec) < 32:
			overlay.queue_redraw()
			return
		_lasso_pending_erase_mask = 0
		_last_lasso_erase_flush_msec = now_ms
		_refresh_erase_mask(m)
	else:
		overlay.queue_redraw()


func _schedule_lasso_erase_refresh(mask: int) -> void:
	_lasso_pending_erase_mask |= mask
	if not _lasso_erase_flush_pending:
		_lasso_erase_flush_pending = true
		_flush_lasso_erase_visuals.call_deferred()


func _commit_lasso_erased_to_undo(extra_strokes: Array[Stroke] = [], extra_images: Array[NoteImage] = [], extra_texts: Array[NoteText] = []) -> void:
	var rm_set: Dictionary = _lasso_erased_set.duplicate()
	for s in extra_strokes:
		rm_set[s] = true
	for img in extra_images:
		rm_set[img] = true
	for txt in extra_texts:
		rm_set[txt] = true
	if rm_set.is_empty():
		_lasso_grid.clear()
		_lasso_erased_set.clear()
		_lasso_erased_strokes.clear()
		_lasso_erased_texts.clear()
		return

	var st: Array = []
	st.append_array(_lasso_erased_strokes)
	st.append_array(extra_strokes)
	var tx: Array = []
	tx.append_array(_lasso_erased_texts)
	tx.append_array(extra_texts)
	var ops := _remove_items_as_ops(st, extra_images, tx, false)
	if not ops.is_empty():
		undo_stack.append({"type": "ops", "ops": ops})
		redo_stack.clear()

	_lasso_grid.clear()
	_lasso_erased_set.clear()
	_lasso_erased_strokes.clear()
	_lasso_erased_texts.clear()


func _begin_lasso(screen_p: Vector2) -> void:
	if (current_tool == Tool.LASSO_ERASER or current_tool == Tool.HULL_HIGHLIGHTER) and layers.size() > 1 and not _check_active_layer_drawable():
		return
	text_pick.warm()
	_set_raw_input_active(true)
	lasso_active = true
	var wp := to_world(screen_p)
	lasso_points = [wp]
	lasso_press_screen_pos = screen_p
	lasso_press_world_pos = wp
	lasso_dragged = false
	_lasso_erased_set.clear()
	_lasso_erased_strokes.clear()
	_lasso_erased_texts.clear()
	_lasso_grid.clear()
	_lasso_pending_erase_mask = 0
	_lasso_erase_flush_pending = false
	if current_tool == Tool.LASSO_ERASER and not lasso_eraser_partial and not lasso_eraser_rect_mode:
		lasso_dragged = true
		if not _detached_selected_strokes.is_empty():
			var rm := _reattach_detached_selected_strokes()
			if rm != 0:
				_refresh_erase_mask(rm)
		_ensure_render_batches()
		_build_lasso_erase_grid()
		var m := _lasso_erase_live_segment(wp, wp)
		if m != 0:
			_schedule_lasso_erase_refresh(m)
	elif current_tool == Tool.LASSO_ERASER:
		lasso_dragged = true


func _update_lasso_point(screen_p: Vector2) -> void:
	if not lasso_dragged and screen_p.distance_to(lasso_press_screen_pos) > Tuning.drag_start:
		lasso_dragged = true
	var wp := to_world(screen_p)
	if (current_tool == Tool.LASSO_SELECT and selection_rect_mode) or (current_tool == Tool.LASSO_ERASER and lasso_eraser_rect_mode):
		lasso_points = [lasso_press_world_pos, wp]
		overlay.queue_redraw()
		return
	if lasso_points.is_empty() or lasso_points[lasso_points.size() - 1].distance_squared_to(wp) * zoom * zoom >= 20.25:
		var has_prev := not lasso_points.is_empty()
		var prev_wp := lasso_points[lasso_points.size() - 1] if has_prev else wp
		lasso_points.append(wp)
		if current_tool == Tool.LASSO_ERASER and has_prev and not lasso_eraser_partial and not lasso_eraser_rect_mode:
			var m := _lasso_erase_live_segment(prev_wp, wp)
			_schedule_lasso_erase_refresh(m)
		else:
			overlay.queue_redraw()


func _lasso_erase_live_segment(a: Vector2, b: Vector2) -> int:
	if _lasso_grid.is_empty():
		return 0
	var r := 4.0 / zoom
	var sweep_rect := Rect2(a.min(b), (b - a).abs()).grow(r + 2.0)
	var inv := 1.0 / _lasso_grid_cell
	var x0 := maxi(_lasso_grid_min.x, floori(sweep_rect.position.x * inv))
	var x1 := mini(_lasso_grid_max.x, floori(sweep_rect.end.x * inv))
	var y0 := maxi(_lasso_grid_min.y, floori(sweep_rect.position.y * inv))
	var y1 := mini(_lasso_grid_max.y, floori(sweep_rect.end.y * inv))
	if x0 > x1 or y0 > y1:
		return 0

	var visited: Dictionary = {}
	var mask := 0
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var bucket = _lasso_grid.get(Vector2i(cx, cy), null)
			if bucket == null:
				continue
			for obj in bucket:
				if _lasso_erased_set.has(obj) or visited.has(obj):
					continue
				visited[obj] = true
				if obj is Stroke:
					var s: Stroke = obj
					if s.is_highlighter and not eraser_affects_highlighters:
						continue
					if s.hits_segment(a, b, r, sweep_rect):
						_lasso_erased_set[s] = true
						_lasso_erased_strokes.append(s)
						mask |= _remove_stroke_from_batches(s)
				elif obj is NoteText:
					var txt: NoteText = obj
					if txt.get_bounds().intersects(sweep_rect):
						var hit_txt := txt.has_point(a, r) or txt.has_point(b, r)
						if not hit_txt:
							for k in range(1, 4):
								if txt.has_point(a.lerp(b, float(k) * 0.25), r):
									hit_txt = true
									break
						if hit_txt:
							_lasso_erased_set[txt] = true
							_lasso_erased_texts.append(txt)
							_drop_entry(txt)
							mask |= 4
	return mask


func _simplify_lasso_polygon(pts: PackedVector2Array, eps: float) -> PackedVector2Array:
	var n := pts.size()
	if n <= 16 or eps <= 0.0:
		return pts
	var eps_sq := eps * eps
	var keep := PackedByteArray()
	keep.resize(n)
	keep[0] = 1
	keep[n - 1] = 1
	var stack: Array[int] = [0, n - 1]
	while not stack.is_empty():
		var e_idx: int = stack.pop_back()
		var s_idx: int = stack.pop_back()
		if e_idx - s_idx <= 1:
			continue
		var a := pts[s_idx]
		var b := pts[e_idx]
		var ab := b - a
		var ab_len_sq := ab.length_squared()
		var best_dist_sq := -1.0
		var best_idx := -1
		for idx in range(s_idx + 1, e_idx):
			var d_sq: float
			if ab_len_sq < 1e-8:
				d_sq = pts[idx].distance_squared_to(a)
			else:
				var t := clampf((pts[idx] - a).dot(ab) / ab_len_sq, 0.0, 1.0)
				d_sq = pts[idx].distance_squared_to(a + ab * t)
			if d_sq > best_dist_sq:
				best_dist_sq = d_sq
				best_idx = idx
		if best_dist_sq > eps_sq and best_idx != -1:
			keep[best_idx] = 1
			stack.append(s_idx)
			stack.append(best_idx)
			stack.append(best_idx)
			stack.append(e_idx)
	var out := PackedVector2Array()
	for i in range(n):
		if keep[i] != 0:
			out.append(pts[i])
	return out if out.size() >= 3 else pts


func _collect_candidate_strokes_in_rect(query_rect: Rect2, include_regular: bool, include_highlights: bool) -> Array[Stroke]:
	var out: Array[Stroke] = []
	if strokes.size() >= 128:
		_ensure_render_batches()
		if include_regular:
			for list: Array in _stack.lists(): for entry: Dictionary in list:
				var kind: String = entry["kind"]
				if kind == "mesh":
					if not (entry["bounds"] as Rect2).intersects(query_rect):
						continue
					for s: Stroke in entry["strokes"]:
						if s.bounds.intersects(query_rect):
							out.append(s)
				elif kind == "dynamic_stroke":
					var s: Stroke = entry["stroke"]
					if s.bounds.intersects(query_rect):
						out.append(s)
			for s: Stroke in _detached_selected_ink:
				if s.bounds.intersects(query_rect):
					out.append(s)
			for s: Stroke in _erase_dynamic_ink:
				if s.bounds.intersects(query_rect):
					out.append(s)
		if include_highlights:
			for key in _hl_color_batches:
				for ch: Dictionary in _hl_color_batches[key]["chunks"]:
					if (ch["bounds"] as Rect2).intersects(query_rect):
						for s: Stroke in ch["strokes"]:
							if s.bounds.intersects(query_rect):
								out.append(s)
			for hl_arr: Array in [_bg_hl_strokes, _top_hl_strokes, _detached_selected_mid_hl, _erase_dynamic_mid_hl] + _stack.groups.map(func(g: Dictionary) -> Array: return g["mid"]):
				for s: Stroke in hl_arr:
					if s.bounds.intersects(query_rect):
						out.append(s)
		return out
	for s in strokes:
		if s.is_highlighter:
			if not include_highlights:
				continue
		elif not include_regular:
			continue
		if s.bounds.intersects(query_rect):
			out.append(s)
	return out


func _strokes_touching_polygon(cands: Array[Stroke], poly: PackedVector2Array, pb: Rect2) -> Array[Stroke]:
	var out: Array[Stroke] = []
	var n := cands.size()
	if n == 0:
		return out
	if n < 48 or OS.get_processor_count() < 2:
		for s in cands:
			if s.touches_polygon(poly, pb):
				out.append(s)
		return out
	# Read-only geometry tests run across worker threads (strokes are not mutated meanwhile).
	var flags: Array = []
	flags.resize(n)
	var chunk := 16
	var groups := ceili(float(n) / float(chunk))
	var job := func(g: int) -> void:
		var lo := g * chunk
		var hi := mini(n, lo + chunk)
		for i in range(lo, hi):
			flags[i] = (cands[i] as Stroke).touches_polygon(poly, pb)
	var tid := WorkerThreadPool.add_group_task(job, groups, -1, true, "lasso_polygon_scan")
	WorkerThreadPool.wait_for_group_task_completion(tid)
	for i in range(n):
		if flags[i]:
			out.append(cands[i])
	return out


func _finish_lasso_erase() -> void:
	_set_raw_input_active(false)
	lasso_active = false
	var mask := _lasso_pending_erase_mask
	_lasso_pending_erase_mask = 0
	_lasso_erase_flush_pending = false

	var test_poly := PackedVector2Array()
	var lasso_bounds := Rect2()
	if lasso_eraser_rect_mode:
		if lasso_points.size() >= 2:
			var r_min := lasso_points[0].min(lasso_points[lasso_points.size() - 1])
			var r_max := lasso_points[0].max(lasso_points[lasso_points.size() - 1])
			var r := Rect2(r_min, r_max - r_min)
			if r.size.x >= 1.0 or r.size.y >= 1.0:
				lasso_bounds = r
				test_poly = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	elif lasso_points.size() >= 3:
		test_poly = _simplify_lasso_polygon(lasso_points, 4.0 / maxf(0.1, zoom))
		var l_min := test_poly[0]
		var l_max := test_poly[0]
		for p in test_poly:
			l_min = l_min.min(p)
			l_max = l_max.max(p)
		lasso_bounds = Rect2(l_min, l_max - l_min)

	if lasso_eraser_partial:
		var partial_mask := 0
		if test_poly.size() >= 3:
			if not _detached_selected_strokes.is_empty():
				_reattach_detached_selected_strokes()
			var ops: Array = []
			var only_active := layers.size() > 1 and not (Tuning.layers_erase > 0.5)
			for s in _collect_candidate_strokes_in_rect(lasso_bounds, true, eraser_affects_highlighters):
				if not is_item_editable(s) or (only_active and item_layer_id(s) != active_layer_id):
					continue
				var res := s.erase_polygon(test_poly, lasso_bounds)
				if not bool(res["changed"]):
					continue
				var si := _find_stroke(s)
				var oi := _find_in_order(s)
				if si < 0 or oi < 0:
					continue
				partial_mask |= _swap_strokes([s], res["pieces"], si, oi)
				ops.append({"k": "s", "old": [s], "new": res["pieces"], "i": si, "o": oi})
			var rm_imgs: Array = []
			for img in images:
				if not img.is_pdf_document_page() and is_item_editable(img) and (not only_active or item_layer_id(img) == active_layer_id) and img.get_bounds().intersects(lasso_bounds) and img.is_fully_inside_polygon(test_poly):
					rm_imgs.append(img)
					partial_mask |= 1
			var rm_txts: Array = []
			for txt in texts:
				if not is_item_editable(txt) or (only_active and item_layer_id(txt) != active_layer_id):
					continue
				var tb := txt.get_bounds()
				if tb.intersects(lasso_bounds) \
						and Geometry2D.is_point_in_polygon(tb.position, test_poly) \
						and Geometry2D.is_point_in_polygon(Vector2(tb.end.x, tb.position.y), test_poly) \
						and Geometry2D.is_point_in_polygon(tb.end, test_poly) \
						and Geometry2D.is_point_in_polygon(Vector2(tb.position.x, tb.end.y), test_poly):
					rm_txts.append(txt)
					partial_mask |= 4
			ops.append_array(_remove_items_as_ops([], rm_imgs, rm_txts))
			if not ops.is_empty():
				undo_stack.append({"type": "ops", "ops": ops})
				redo_stack.clear()
				mark_content_dirty()

		lasso_points.clear()
		_lasso_grid.clear()
		_lasso_erased_set.clear()
		_lasso_erased_strokes.clear()
		_lasso_erased_texts.clear()
		if partial_mask != 0:
			_refresh_erase_mask(partial_mask)
		else:
			overlay.queue_redraw()
		return

	var extra_strokes: Array[Stroke] = []
	var extra_images: Array[NoteImage] = []
	var extra_texts: Array[NoteText] = []

	if test_poly.size() >= 3:
		var cand_rect := _collect_candidate_strokes_in_rect(lasso_bounds, true, eraser_affects_highlighters)
		if not lasso_eraser_rect_mode and lasso_points.size() >= 3:
			# Sweep the closing edge live so no remaining unerased stroke crosses test_poly;
			# then any remaining stroke intersecting lasso_bounds is either 100% inside or 100% outside.
			mask |= _lasso_erase_live_segment(lasso_points[lasso_points.size() - 1], lasso_points[0])
			for s in cand_rect:
				if _lasso_erased_set.has(s) or s.points.is_empty():
					continue
				if Geometry2D.is_point_in_polygon(s.points[0], test_poly):
					extra_strokes.append(s)
					mask |= _remove_stroke_from_batches(s)
		else:
			var erase_pre: Array[Stroke] = []
			for s in cand_rect:
				if _lasso_erased_set.has(s):
					continue
				erase_pre.append(s)
			for s in _strokes_touching_polygon(erase_pre, test_poly, lasso_bounds):
				extra_strokes.append(s)
				mask |= _remove_stroke_from_batches(s)

		for img in images:
			if img.is_pdf_document_page():
				continue
			if img.get_bounds().intersects(lasso_bounds) and img.is_fully_inside_polygon(test_poly):
				extra_images.append(img)
				_ordered_images.erase(img)
				_img_lists_stale = true
				mask |= 1

		for txt in texts:
			if _lasso_erased_set.has(txt):
				continue
			if txt.get_bounds().intersects(lasso_bounds) and txt.is_touched_by_polygon(test_poly):
				extra_texts.append(txt)
				_drop_entry(txt)
				mask |= 4

	_commit_lasso_erased_to_undo(extra_strokes, extra_images, extra_texts)
	lasso_points.clear()
	_refresh_erase_mask(mask)


# ---------------------------------------------------------------- Lasso Selection & Transform

func _update_selection_maps() -> void:
	selected_strokes_map.clear()
	for s in selected_strokes:
		selected_strokes_map[s] = true
	selected_images_map.clear()
	for img in selected_images:
		selected_images_map[img] = true
	selected_texts_map.clear()
	for txt in selected_texts:
		selected_texts_map[txt] = true
	if Tuning.layers_follow > 0.5 and layers.size() > 1 and _has_selection():
		_follow_selection.call_deferred()


# Whatever was selected, its layer is the one to go on with.
func _follow_selection() -> void:
	var lid := ""
	for item: Object in _selected_items():
		var its := item_layer_id(item)
		if lid != "" and its != lid:
			return
		lid = its
	if lid != "":
		set_active_layer(lid)


func _cache_selection_original_data() -> void:
	_drag_no += 1
	selection_orig_strokes_data.clear()
	for s in selected_strokes:
		selection_orig_strokes_data.append({
			"stroke": s,
			"points": s.points.duplicate(),
			"widths": s.widths.duplicate(),
			"shape_type": s.shape_type,
			"shape_center": s.shape_center,
			"shape_half_size": s.shape_half_size,
			"shape_rotation": s.shape_rotation,
			"shape_corner_radius": s.shape_corner_radius,
			"arrow_head_scale": s.arrow_head_scale,
			"shape_control_points": s.shape_control_points.duplicate(),
			"curve_closed": s.curve_closed,
			"curve_corner_flags": s.curve_corner_flags.duplicate(),
			"coord_origin_frac": s.coord_origin_frac,
			"grid_rows": s.grid_rows,
			"grid_cols": s.grid_cols,
			"grid_row_fracs": s.grid_row_fracs.duplicate(),
			"grid_col_fracs": s.grid_col_fracs.duplicate(),
			"grid_line_styles": s.duplicate_grid_line_styles()
		})
	selection_orig_images_data.clear()
	for img in selected_images:
		selection_orig_images_data.append({
			"image": img,
			"rect": img.rect,
			"rotation": img.rotation
		})
	selection_orig_texts_data.clear()
	for txt in selected_texts:
		selection_orig_texts_data.append({
			"text": txt,
			"position": txt.position,
			"font_size": txt.font_size,
			"runs": txt.clone_runs(),
			"max_width": txt.max_width,
			"rotation": txt.rotation
		})


static func _is_inside(st: Stroke, poly: PackedVector2Array) -> bool:
	for i in range(0, st.points.size(), maxi(1, st.points.size() / 200)):
		if not Geometry2D.is_point_in_polygon(st.points[i], poly):
			return false
	return true


# Lines the moved things up with others, and with the grid where that is wanted.
func _snapped_move(by: Vector2) -> Vector2:
	if not Snapper.on():
		snapper.clear()
		return by
	if _snap_box_for != _drag_no:
		_snap_box_for = _drag_no
		_snap_box = _true_box()
	snapper.gather(_drag_no, _moved_things())
	return by + snapper.box(Rect2(_snap_box.position + by, _snap_box.size), Tuning.move_snap > 0.5)


var _snap_box := Rect2()
var _snap_box_for := -1


# Around what is selected, without the width of the lines and the room for the handles.
func _true_box() -> Rect2:
	var out := Rect2()
	var first := true
	var boxes: Array[Rect2] = []
	for s in selected_strokes:
		var pts := s.arrow_line() if s.shape_type == "arrow" else s.points
		if pts.is_empty():
			continue
		var r := Rect2(pts[0], Vector2.ZERO)
		for i in range(0, pts.size(), maxi(1, pts.size() / 300)):
			r = r.expand(pts[i])
		boxes.append(r)
	for i in selected_images:
		boxes.append(i.get_bounds())
	for t in selected_texts:
		boxes.append(t.get_bounds())
	for r in boxes:
		out = r if first else out.merge(r)
		first = false
	return selection_initial_rect if first else out


func _moved_things() -> Dictionary:
	var out := {}
	for list: Array in [selected_strokes, selected_images, selected_texts]:
		for it: Object in list:
			out[it] = true
	return out


func _apply_selection_move_offset() -> void:
	if selection_move_offset == Vector2.ZERO:
		return
	var delta := selection_move_offset
	selection_move_offset = Vector2.ZERO
	for s in selected_strokes:
		s.translate(delta)
	for img in selected_images:
		img.translate(delta)
	for txt in selected_texts:
		txt.translate(delta)
	_recalculate_selection_bounds()


func _get_selected_editable_shape() -> Stroke:
	if selected_strokes.size() != 1 or not selected_images.is_empty() or not selected_texts.is_empty():
		return null
	var s := selected_strokes[0]
	if s.shape_type == "":
		return null
	if s.shape_type == "line" and s.points.size() != 2:
		return null
	if s.shape_type == "arrow" and s.shape_control_points.size() < 2 and s.points.size() < 2:
		return null
	return s


func _get_shape_handles_screen(s: Stroke, xform: Transform2D = Transform2D.IDENTITY) -> Array[Vector2]:
	var handles: Array[Vector2] = []
	if s.shape_type == "line":
		handles.append(to_screen(xform * s.points[0]))
		handles.append(to_screen(xform * s.points[1]))
	elif s.shape_type == "arrow":
		var ap0 := s.shape_control_points[0] if s.shape_control_points.size() >= 2 else s.points[0]
		var ap1 := s.shape_control_points[1] if s.shape_control_points.size() >= 2 else s.points[1]
		handles.append(to_screen(xform * ap0))
		handles.append(to_screen(xform * ap1))
		var ad := ap1 - ap0
		var alen := ad.length()
		if alen * zoom >= 18.0:
			var adir := ad / alen
			var aperp := Vector2(-adir.y, adir.x)
			var aw := s.widths[0] if not s.widths.is_empty() else 2.5
			var abase := minf(maxf(6.0, aw * 5.2), maxf(10.0, alen * 0.38))
			var ahead := minf(abase * clampf(s.arrow_head_scale, 0.35, 3.5), alen * 0.85)
			var alw := ap1 - adir * ahead + aperp * (ahead * 0.48)
			if s.shape_control_points.size() >= 3:
				# On a bent arrow the wings follow the end of the line.
				alw = s.points[s._arrow_shaft_n(s.points.size())]
			handles.append(to_screen(xform * alw))
			handles.append(to_screen(xform * (s.shape_control_points[2] if s.shape_control_points.size() >= 3 else (ap0 + ap1) * 0.5)))
	elif s.shape_type == "rect" or s.shape_type == "coords" or s.shape_type == "grid":
		var c := s.shape_center
		var hw := s.shape_half_size.x
		var hh := s.shape_half_size.y
		var rot := s.shape_rotation
		var corners := [
			Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh)
		]
		var edges := [
			Vector2(0.0, -hh), Vector2(hw, 0.0), Vector2(0.0, hh), Vector2(-hw, 0.0)
		]
		for pt in corners:
			handles.append(to_screen(xform * (c + pt.rotated(rot))))
		for pt in edges:
			handles.append(to_screen(xform * (c + pt.rotated(rot))))
		var center_scr := to_screen(xform * c)
		var right_scr := to_screen(xform * (c + Vector2(hw, 0.0).rotated(rot)))
		var arm_dir := (right_scr - center_scr).normalized()
		if arm_dir.length_squared() < 0.001:
			arm_dir = Vector2.from_angle(rot)
		handles.append(right_scr + arm_dir * 25.0)
		if s.shape_type == "coords" and s.coord_axes_mode != 3:
			handles.append(to_screen(xform * s.get_coord_origin_world()))
		elif s.shape_type == "rect" and minf(hw, hh) * zoom >= 14.0:
			var max_cr := minf(hw, hh)
			var pad_w := minf(16.0, hw * zoom * 0.28) / maxf(0.1, zoom)
			var min_inset := minf(pad_w, max_cr * 0.45)
			var max_vis_inset := maxf(min_inset + 1.0 / maxf(0.1, zoom), minf(max_cr, hw - pad_w))
			var cr_t := clampf(s.shape_corner_radius, 0.0, max_cr) / maxf(0.001, max_cr)
			var inset := lerpf(min_inset, max_vis_inset, cr_t)
			handles.append(to_screen(xform * (c + Vector2(-hw + inset, -hh).rotated(rot))))
	elif s.shape_type == "circle":
		var c := s.shape_center
		var rx := s.shape_half_size.x
		var ry := s.shape_half_size.y
		var rot := s.shape_rotation
		var pts := [
			Vector2(rx, 0.0), Vector2(-rx, 0.0), Vector2(0.0, ry), Vector2(0.0, -ry),
			Vector2(rx * 0.70710678, ry * 0.70710678)
		]
		for pt in pts:
			handles.append(to_screen(xform * (c + pt.rotated(rot))))
		var center_scr := to_screen(xform * c)
		var right_scr := to_screen(xform * (c + Vector2(rx, 0.0).rotated(rot)))
		var arm_dir := (right_scr - center_scr).normalized()
		if arm_dir.length_squared() < 0.001:
			arm_dir = Vector2.from_angle(rot)
		handles.append(right_scr + arm_dir * 25.0)
	elif s.shape_type == "triangle" and s.shape_control_points.size() >= 3:
		for i in range(3):
			handles.append(to_screen(xform * s.shape_control_points[i]))
		var c_scr := to_screen(xform * s.shape_center)
		var v0_scr := handles[0]
		var arm_dir := (v0_scr - c_scr).normalized()
		if arm_dir.length_squared() < 0.001:
			arm_dir = Vector2.UP
		handles.append(v0_scr + arm_dir * 25.0)
		var v0_t := s.shape_control_points[0]
		var v1_t := s.shape_control_points[1]
		var v2_t := s.shape_control_points[2]
		var edge01 := v1_t - v0_t
		var edge02 := v2_t - v0_t
		var max_cr_t := s.get_max_corner_radius()
		if edge01.length_squared() > 0.001 and edge02.length_squared() > 0.001 and max_cr_t * zoom >= 12.0:
			var u1_t := edge01.normalized()
			var u2_t := edge02.normalized()
			var half_a_t := acos(clampf(u1_t.dot(u2_t), -0.9999, 0.9999)) * 0.5
			var tan_h_t := maxf(0.05, tan(half_a_t))
			var max_tan_t := max_cr_t / tan_h_t
			var min_tan_t := minf(18.0 / maxf(0.1, zoom), max_tan_t * 0.45)
			var cur_tan_t := maxf(min_tan_t, clampf(s.shape_corner_radius, 0.0, max_cr_t) / tan_h_t)
			handles.append(to_screen(xform * (v0_t + u1_t * cur_tan_t)))
	elif s.shape_type == "curve" and s.shape_control_points.size() >= 3:
		var n := s.shape_control_points.size()
		if n == 3 and not s.curve_closed and not s.has_any_curve_corner():
			var p0 := s.shape_control_points[0]
			var p1 := s.shape_control_points[1]
			var p2 := s.shape_control_points[2]
			handles.append(to_screen(xform * p0))
			handles.append(to_screen(xform * Stroke.eval_quad_bezier(p0, p1, p2, 0.5)))
			handles.append(to_screen(xform * p2))
			handles.append(to_screen(xform * Stroke.eval_quad_bezier(p0, p1, p2, 0.25)))
			handles.append(to_screen(xform * Stroke.eval_quad_bezier(p0, p1, p2, 0.75)))
		else:
			for i in range(n):
				handles.append(to_screen(xform * s.shape_control_points[i]))
			var seg_cnt := n if s.curve_closed else (n - 1)
			for s_i in range(seg_cnt):
				handles.append(to_screen(xform * Stroke.eval_curve_midpoint(s.shape_control_points, s.curve_closed, s.curve_corner_flags, s_i)))
	return handles


func _hit_shape_handle(s: Stroke, screen_p: Vector2) -> int:
	var handles := _get_shape_handles_screen(s)
	var best_idx := -1
	var best_dist := 14.0 * maxf(1.0, Tuning.handle_size)
	for i in range(handles.size()):
		var d := screen_p.distance_to(handles[i])
		if d <= best_dist:
			best_dist = d
			best_idx = i
	return best_idx


func _hit_grid_interior_line(s: Stroke, screen_p: Vector2) -> Dictionary:
	if s == null or s.shape_type != "grid":
		return {}
	var wp := to_world(screen_p)
	var lp := (wp - s.shape_center).rotated(-s.shape_rotation)
	var hw := maxf(8.0, s.shape_half_size.x)
	var hh := maxf(8.0, s.shape_half_size.y)
	var edge_margin := 8.0 / maxf(0.1, zoom)
	# Must be strictly inside the outer rectangle so outer border drags the whole grid
	if absf(lp.x) > hw - edge_margin or absf(lp.y) > hh - edge_margin:
		return {}
	var tol_w := 8.0 / maxf(0.1, zoom)
	var best_d := tol_w
	var best := {}
	var rfs := s.get_grid_row_fracs()
	for i in range(rfs.size()):
		var y := lerpf(-hh, hh, clampf(rfs[i], 0.01, 0.99))
		var d := absf(lp.y - y)
		if d <= best_d:
			best_d = d
			best = {"axis": "row", "index": i}
	var cfs := s.get_grid_col_fracs()
	for i in range(cfs.size()):
		var x := lerpf(-hw, hw, clampf(cfs[i], 0.01, 0.99))
		var d := absf(lp.x - x)
		if d <= best_d:
			best_d = d
			best = {"axis": "col", "index": i}
	return best


func _is_point_on_editable_shape(s: Stroke, wp: Vector2) -> bool:
	var pad := 10.0 / zoom
	if s.shape_type == "line" or s.shape_type == "arrow" or s.shape_type == "coords":
		return s.hit_select_click(wp, pad)
	elif s.shape_type == "rect" or s.shape_type == "grid":
		var lp := (wp - s.shape_center).rotated(-s.shape_rotation)
		return Rect2(-s.shape_half_size, s.shape_half_size * 2.0).grow(pad).has_point(lp)
	elif s.shape_type == "circle":
		var lp := (wp - s.shape_center).rotated(-s.shape_rotation)
		var rx := s.shape_half_size.x + pad
		var ry := s.shape_half_size.y + pad
		return (lp.x * lp.x) / (rx * rx) + (lp.y * lp.y) / (ry * ry) <= 1.0
	elif s.shape_type == "triangle":
		if s.hit_select_click(wp, pad):
			return true
		if s.shape_control_points.size() >= 3:
			return Geometry2D.is_point_in_polygon(wp, s.shape_control_points)
	elif s.shape_type == "curve":
		if s.hit_select_click(wp, pad):
			return true
		if s.curve_closed and s.points.size() >= 3:
			return Geometry2D.is_point_in_polygon(wp, s.points)
		return false
	return false


func _is_in_selection_rotate_zone(screen_p: Vector2) -> bool:
	if not _has_selection():
		return false
	var wp := to_world(screen_p)
	var max_view_zone := maxf(16.0, minf(view_px.x, view_px.y) * 0.18)
	var zone := clampf(rotate_zone_px * zoom, 6.0, max_view_zone)
	var sh := _get_selected_editable_shape()
	if sh != null:
		if _hit_shape_handle(sh, screen_p) != -1 or _is_point_on_editable_shape(sh, wp):
			return false
		if sh.shape_type == "rect" or sh.shape_type == "coords" or sh.shape_type == "grid":
			var lp := (wp - sh.shape_center).rotated(-sh.shape_rotation)
			var dx := maxf(0.0, absf(lp.x) - sh.shape_half_size.x)
			var dy := maxf(0.0, absf(lp.y) - sh.shape_half_size.y)
			return Vector2(dx, dy).length() * zoom <= (10.0 + zone)
		elif sh.shape_type == "circle":
			var lp := (wp - sh.shape_center).rotated(-sh.shape_rotation)
			var rx := sh.shape_half_size.x + (10.0 + zone) / zoom
			var ry := sh.shape_half_size.y + (10.0 + zone) / zoom
			return (lp.x * lp.x) / (rx * rx) + (lp.y * lp.y) / (ry * ry) <= 1.0
		elif (sh.shape_type == "line" or sh.shape_type == "arrow") and sh.points.size() >= 2:
			var a := to_screen(sh.points[0])
			var b := to_screen(sh.shape_control_points[1] if sh.shape_type == "arrow" and sh.shape_control_points.size() > 1 else sh.points[1])
			var closest := Geometry2D.get_closest_point_to_segment(screen_p, a, b)
			return screen_p.distance_to(closest) <= (10.0 + zone)
		elif sh.shape_type == "triangle" or sh.shape_type == "curve":
			return sh.hit_select_click(wp, (10.0 + zone) / zoom)
		return false

	var sr := _get_selection_screen_rect()
	if _hit_selection_handle(screen_p) != -1 or sr.has_point(screen_p):
		return false
	var dx := maxf(sr.position.x - screen_p.x, maxf(0.0, screen_p.x - (sr.position.x + sr.size.x)))
	var dy := maxf(sr.position.y - screen_p.y, maxf(0.0, screen_p.y - (sr.position.y + sr.size.y)))
	var dist_px := Vector2(dx, dy).length()
	return dist_px > 0.0 and dist_px <= zone


func _start_curve_corner_hold(sh: Stroke, idx: int, screen_p: Vector2) -> void:
	if _curve_corner_hold_timer == null:
		return
	_curve_corner_hold_stroke = sh
	_curve_corner_hold_idx = idx
	_curve_corner_hold_press_scr = screen_p
	_curve_corner_hold_timer.start()


func _cancel_curve_corner_hold() -> void:
	if _curve_corner_hold_timer != null:
		_curve_corner_hold_timer.stop()
	_curve_corner_hold_stroke = null
	_curve_corner_hold_idx = -1


func _on_curve_corner_hold_timeout() -> void:
	var sh := _curve_corner_hold_stroke
	var idx := _curve_corner_hold_idx
	_curve_corner_hold_stroke = null
	_curve_corner_hold_idx = -1
	if sh == null or sh.shape_type != "curve" or idx < 0 or idx >= sh.shape_control_points.size():
		return
	if selection_drag_mode != 4 or _get_selected_editable_shape() != sh:
		return
	_detach_selected_strokes_for_edit()
	if selection_orig_strokes_data.is_empty():
		_cache_selection_original_data()
	if sh.shape_control_points.size() == 3 and not sh.curve_closed and not sh.has_any_curve_corner():
		var p0 := sh.shape_control_points[0]
		var p1 := sh.shape_control_points[1]
		var p2 := sh.shape_control_points[2]
		sh.shape_control_points[1] = Stroke.eval_quad_bezier(p0, p1, p2, 0.5)
	sh.toggle_curve_corner(idx)
	sh.rebuild_shape_geometry(-1.0, true)
	_recalculate_selection_bounds()
	_record_transform_undo()
	selection_drag_mode = 0
	selection_drag_handle = -1
	touch_drag_handle = -1
	_curve_close_snap_pending = false
	selection_orig_strokes_data.clear()
	selection_orig_images_data.clear()
	selection_orig_texts_data.clear()
	_end_selection_live_proxy()
	_invalidate_render_batches()
	mark_content_dirty()
	_update_selection_menu()
	_refresh_selection_edit()


func _commit_curve_close_snap_if_pending() -> void:
	if not _curve_close_snap_pending:
		return
	_curve_close_snap_pending = false
	var sh := _get_selected_editable_shape()
	if sh == null or sh.shape_type != "curve" or sh.curve_closed:
		return
	var n := sh.shape_control_points.size()
	if n < 3:
		return
	if n == 3 and not sh.has_any_curve_corner():
		var p0 := sh.shape_control_points[0]
		var p1 := sh.shape_control_points[1]
		var p2 := sh.shape_control_points[2]
		sh.shape_control_points[1] = Stroke.eval_quad_bezier(p0, p1, p2, 0.5)
	sh.curve_closed = true
	if n >= 4 and (selection_drag_handle == 0 or selection_drag_handle == n - 1):
		sh.shape_control_points.remove_at(selection_drag_handle)
		if selection_drag_handle < sh.curve_corner_flags.size():
			sh.curve_corner_flags.remove_at(selection_drag_handle)
	sh.ensure_curve_corner_flags()
	sh.rebuild_shape_geometry(-1.0, true)


func _handle_curve_insert_handle_press(sh: Stroke, sh_idx: int) -> void:
	if sh.shape_type != "curve" or sh_idx < sh.shape_control_points.size():
		return
	var n := sh.shape_control_points.size()
	if n == 3 and not sh.curve_closed and not sh.has_any_curve_corner():
		var p0 := sh.shape_control_points[0]
		var p1 := sh.shape_control_points[1]
		var p2 := sh.shape_control_points[2]
		var q25 := Stroke.eval_quad_bezier(p0, p1, p2, 0.25)
		var q50 := Stroke.eval_quad_bezier(p0, p1, p2, 0.5)
		var q75 := Stroke.eval_quad_bezier(p0, p1, p2, 0.75)
		if sh_idx == 3:
			sh.shape_control_points = PackedVector2Array([p0, q25, q50, p2])
			selection_drag_handle = 1
		else:
			sh.shape_control_points = PackedVector2Array([p0, q50, q75, p2])
			selection_drag_handle = 2
	else:
		var max_seg := (n - 1) if sh.curve_closed else (n - 2)
		var seg := clampi(sh_idx - n, 0, max_seg)
		var mid_pt := Stroke.eval_curve_midpoint(sh.shape_control_points, sh.curve_closed, sh.curve_corner_flags, seg)
		var next_i := (seg + 1) % n if sh.curve_closed else (seg + 1)
		var new_corner: int = 1 if (sh.is_curve_corner(seg) and sh.is_curve_corner(next_i)) else 0
		var ins_idx := seg + 1
		sh.shape_control_points.insert(ins_idx, mid_pt)
		if sh.has_any_curve_corner() or new_corner != 0:
			sh.ensure_curve_corner_flags()
			sh.curve_corner_flags.remove_at(sh.curve_corner_flags.size() - 1)
			sh.curve_corner_flags.insert(ins_idx, new_corner)
		selection_drag_handle = ins_idx
	sh.rebuild_shape_geometry(-1.0, false)


func _handle_lasso_select_press(screen_p: Vector2) -> void:
	var wp := to_world(screen_p)

	if _has_selection():
		if selection_drag_mode == 0:
			_recompute_selection_rect_only()
		var sh := _get_selected_editable_shape()
		if sh != null:
			var sh_idx := _hit_shape_handle(sh, screen_p)
			if sh_idx != -1:
				if sh.shape_type == "curve" and sh_idx < sh.shape_control_points.size() and sh.shape_control_points.size() > 3:
					var now_ms := Time.get_ticks_msec()
					if _last_curve_pt_tap_stroke == sh and _last_curve_pt_tap_idx == sh_idx and (now_ms - _last_curve_pt_tap_msec) <= 420:
						_last_curve_pt_tap_stroke = null
						_last_curve_pt_tap_idx = -1
						_last_curve_pt_tap_msec = -10000
						_detach_selected_strokes_for_edit()
						_cache_selection_original_data()
						sh.shape_control_points.remove_at(sh_idx)
						if sh_idx < sh.curve_corner_flags.size():
							sh.curve_corner_flags.remove_at(sh_idx)
						if sh.shape_control_points.size() == 3 and not sh.curve_closed and not sh.has_any_curve_corner():
							var p0 := sh.shape_control_points[0]
							var pm := sh.shape_control_points[1]
							var p2 := sh.shape_control_points[2]
							sh.shape_control_points[1] = 2.0 * pm - 0.5 * (p0 + p2)
						sh.rebuild_shape_geometry(-1.0, true)
						_recalculate_selection_bounds()
						_record_transform_undo()
						selection_orig_strokes_data.clear()
						selection_orig_images_data.clear()
						selection_orig_texts_data.clear()
						var re_m := _reattach_detached_selected_strokes()
						_update_selection_menu()
						if re_m != 0:
							_refresh_erase_mask(re_m)
						else:
							_refresh()
						return
					_last_curve_pt_tap_msec = now_ms
					_last_curve_pt_tap_stroke = sh
					_last_curve_pt_tap_idx = sh_idx
				else:
					_last_curve_pt_tap_stroke = null
					_last_curve_pt_tap_idx = -1
				selection_drag_mode = 4
				selection_drag_handle = sh_idx
				selection_drag_start = wp
				selection_initial_rect = selection_rect
				_cache_selection_original_data()
				_handle_curve_insert_handle_press(sh, sh_idx)
				if sh.shape_type == "curve" and sh_idx < sh.shape_control_points.size():
					_start_curve_corner_hold(sh, sh_idx, screen_p)
				_update_selection_menu()
				return
			if sh.shape_type == "grid":
				var ghit := _hit_grid_interior_line(sh, screen_p)
				if not ghit.is_empty():
					_selected_grid_line_axis = str(ghit["axis"])
					_selected_grid_line_idx = int(ghit["index"])
					sh.ensure_explicit_grid_fracs()
					selection_drag_mode = 4
					selection_drag_handle = (1000 if _selected_grid_line_axis == "row" else 2000) + _selected_grid_line_idx
					selection_drag_start = wp
					selection_initial_rect = selection_rect
					_cache_selection_original_data()
					_update_selection_menu()
					_sync_popup_color_swatches()
					overlay.queue_redraw()
					return
			if _is_point_on_editable_shape(sh, wp):
				_selected_grid_line_axis = ""
				_selected_grid_line_idx = -1
				selection_drag_mode = 1
				selection_drag_start = wp
				selection_initial_rect = selection_rect
				selection_move_offset = Vector2.ZERO
				_cache_selection_original_data()
				_update_selection_menu()
				_sync_popup_color_swatches()
				overlay.queue_redraw()
				return
			if _is_in_selection_rotate_zone(screen_p):
				selection_drag_mode = 3
				selection_drag_handle = -2
				selection_drag_start = wp
				selection_initial_rect = selection_rect
				selection_rot_pivot = sh.shape_center
				selection_initial_angle = (wp - selection_rot_pivot).angle()
				_prox_rotate_press_screen = screen_p
				_cache_selection_original_data()
				_update_selection_menu()
				return
		else:
			var handle_idx := _hit_selection_handle(screen_p)
			if handle_idx != -1:
				if handle_idx == 8:
					selection_drag_mode = 3
					selection_drag_handle = 8
					selection_drag_start = wp
					selection_initial_rect = selection_rect
					selection_rot_pivot = selection_rect.get_center()
					selection_initial_angle = (wp - selection_rot_pivot).angle()
					_cache_selection_original_data()
				else:
					selection_drag_mode = 2
					selection_drag_handle = handle_idx
					selection_drag_start = wp
					selection_initial_rect = selection_rect
					selection_initial_box_world = _get_selection_box_world_rect()
					selection_live_box_world = selection_initial_box_world
					_cache_selection_original_data()
				_update_selection_menu()
				return

			if _get_selection_screen_rect().has_point(screen_p):
				selection_drag_mode = 1
				selection_drag_start = wp
				selection_initial_rect = selection_rect
				selection_move_offset = Vector2.ZERO
				_cache_selection_original_data()
				_update_selection_menu()
				return

			if _is_in_selection_rotate_zone(screen_p):
				selection_drag_mode = 3
				selection_drag_handle = -2
				selection_drag_start = wp
				selection_initial_rect = selection_rect
				selection_rot_pivot = selection_rect.get_center()
				selection_initial_angle = (wp - selection_rot_pivot).angle()
				_prox_rotate_press_screen = screen_p
				_cache_selection_original_data()
				_update_selection_menu()
				return

	_keep_selected()
	_clear_selection()
	text_pick.warm()
	_set_raw_input_active(true)
	lasso_active = true
	lasso_points = [wp]
	lasso_press_screen_pos = screen_p
	lasso_press_world_pos = wp
	lasso_dragged = false

# Handles that are places on the page, in contrast to those for turning, rounding or the size of an arrowhead
func _snaps_handle() -> bool:
	if not Snapper.on() or _is_shape_snap_active():
		return false
	if selection_drag_mode == 2:
		return selection_initial_rect.size.x > 0.0 and is_zero_approx(selection_transform.get_rotation())
	if selection_drag_mode != 4:
		return false
	var sh := _get_selected_editable_shape()
	if sh == null:
		return false
	match sh.shape_type:
		"line", "arrow": return selection_drag_handle in [0, 1]
		"rect", "grid", "coords": return selection_drag_handle < 8 and is_zero_approx(sh.shape_rotation)
		"triangle": return selection_drag_handle < 3
		"curve": return selection_drag_handle in [0, sh.shape_control_points.size() - 1]
	return false


func _handle_lasso_select_motion(screen_p: Vector2) -> void:
	var wp := to_world(screen_p)
	if selection_drag_mode != 0:
		_detach_selected_strokes_for_edit()
	if _snaps_handle():
		snapper.gather(_drag_no, _moved_things())
		wp = snapper.point(wp, Tuning.shape_snap > 0.5)
	elif selection_drag_mode != 1:
		snapper.clear()

	if selection_drag_mode == 4:
		if _curve_corner_hold_stroke != null and screen_p.distance_to(_curve_corner_hold_press_scr) > 6.0:
			_cancel_curve_corner_hold()
		if wp.distance_to(selection_drag_start) * zoom > 4.0:
			_last_curve_pt_tap_stroke = null
			_last_curve_pt_tap_idx = -1
		var sh := _get_selected_editable_shape()
		if sh == null or selection_orig_strokes_data.is_empty():
			return
		var orig: Dictionary = selection_orig_strokes_data[0]
		if sh.shape_type == "line" or sh.shape_type == "arrow":
			if sh.shape_type == "arrow" and selection_drag_handle == 3:
				# The middle: bends the arrow, or makes it straight again.
				var ends := sh.shape_control_points
				var straight := Geometry2D.get_closest_point_to_segment(wp, ends[0], ends[1]).distance_to(wp) * zoom < 6.0
				sh.shape_control_points = PackedVector2Array([ends[0], ends[1]]) if straight else PackedVector2Array([ends[0], ends[1], wp])
				sh.rebuild_shape_geometry(-1.0, false)
			elif sh.shape_type == "arrow" and selection_drag_handle == 2:
				var orig_cp: PackedVector2Array = orig.get("shape_control_points", PackedVector2Array())
				var ap0 := orig_cp[0] if orig_cp.size() >= 2 else (sh.shape_control_points[0] if sh.shape_control_points.size() >= 2 else sh.points[0])
				var ap1 := orig_cp[1] if orig_cp.size() >= 2 else (sh.shape_control_points[1] if sh.shape_control_points.size() >= 2 else sh.points[1])
				var ad := ap1 - ap0
				var alen := ad.length()
				if alen > 0.001:
					var adir := ad / alen
					var aperp := Vector2(-adir.y, adir.x)
					var aw := sh.widths[0] if not sh.widths.is_empty() else 2.5
					var abase := minf(maxf(6.0, aw * 5.2), maxf(10.0, alen * 0.38))
					var wing_vec := -adir + aperp * 0.48
					var new_hlen := (wp - ap1).dot(wing_vec) / maxf(0.001, wing_vec.length_squared())
					sh.arrow_head_scale = clampf(new_hlen / maxf(1.0, abase), 0.35, 3.0)
					if selection_arrow_size_slider != null:
						selection_arrow_size_slider.set_value_no_signal(sh.arrow_head_scale)
					if lbl_selection_arrow_size != null:
						lbl_selection_arrow_size.text = "%.1fx" % sh.arrow_head_scale
				sh.rebuild_shape_geometry(-1.0, false)
			else:
				var opp_idx := 1 if selection_drag_handle == 0 else 0
				var opp_pt := (sh.shape_control_points[opp_idx] if (sh.shape_type == "arrow" and sh.shape_control_points.size() >= 2) else sh.points[opp_idx])
				var end_pt := wp
				var d := end_pt - opp_pt
				var len_d := d.length()
				var snap_on := _is_shape_snap_active()
				if len_d > 0.001 and snap_on:
					var ang := d.angle()
					end_pt = opp_pt + Vector2.from_angle(snappedf(ang, deg_to_rad(Tuning.snap_deg))) * len_d
				if sh.shape_type == "arrow":
					if sh.shape_control_points.size() < 2:
						sh.shape_control_points = PackedVector2Array([sh.points[0], sh.points[1]])
					sh.shape_control_points[selection_drag_handle] = end_pt
					var cp0: PackedVector2Array = orig.get("shape_control_points", PackedVector2Array())
					if cp0.size() >= 3 and sh.shape_control_points.size() >= 3:
						sh.shape_control_points[2] = _bend_along(cp0, sh.shape_control_points[0], sh.shape_control_points[1])
				else:
					sh.points[selection_drag_handle] = end_pt
					sh.shape_center = (sh.points[0] + sh.points[1]) * 0.5
					sh.shape_rotation = (sh.points[1] - sh.points[0]).angle()
				sh.rebuild_shape_geometry(-1.0, false)
		elif sh.shape_type == "rect" or sh.shape_type == "coords" or sh.shape_type == "grid":
			var c0: Vector2 = orig["shape_center"]
			var hs0: Vector2 = orig["shape_half_size"]
			var rot: float = float(orig["shape_rotation"])
			var snap_on := _is_shape_snap_active()
			if sh.shape_type == "rect" and selection_drag_handle == 9:
				var lp_cr := (wp - c0).rotated(-rot)
				var hw_cr := maxf(2.0, hs0.x)
				var max_cr := minf(hw_cr, maxf(2.0, hs0.y))
				var pad_w := minf(16.0, hw_cr * zoom * 0.28) / maxf(0.1, zoom)
				var min_inset := minf(pad_w, max_cr * 0.45)
				var max_vis_inset := maxf(min_inset + 1.0 / maxf(0.1, zoom), minf(max_cr, hw_cr - pad_w))
				var edge_dist := lp_cr.x + hw_cr
				if edge_dist <= min_inset + 2.0 / maxf(0.1, zoom):
					sh.shape_corner_radius = 0.0
				else:
					var cr_t := clampf((edge_dist - min_inset) / maxf(0.001, max_vis_inset - min_inset), 0.0, 1.0)
					sh.shape_corner_radius = cr_t * max_cr
				if selection_corner_radius_slider != null:
					selection_corner_radius_slider.max_value = max_cr
					selection_corner_radius_slider.set_value_no_signal(sh.shape_corner_radius)
				if lbl_selection_corner_radius != null:
					lbl_selection_corner_radius.text = "%d" % roundi(sh.shape_corner_radius)
			elif sh.shape_type == "grid" and selection_drag_handle >= 1000:
				var lp_g := (wp - c0).rotated(-rot)
				var hw_g := maxf(8.0, hs0.x)
				var hh_g := maxf(8.0, hs0.y)
				sh.ensure_explicit_grid_fracs()
				if selection_drag_handle >= 2000:
					var cidx := selection_drag_handle - 2000
					if cidx >= 0 and cidx < sh.grid_col_fracs.size():
						sh.grid_col_fracs[cidx] = clampf((lp_g.x + hw_g) / (hw_g * 2.0), 0.03, 0.97)
				else:
					var ridx := selection_drag_handle - 1000
					if ridx >= 0 and ridx < sh.grid_row_fracs.size():
						sh.grid_row_fracs[ridx] = clampf((lp_g.y + hh_g) / (hh_g * 2.0), 0.03, 0.97)
			elif sh.shape_type == "coords" and selection_drag_handle == 9:
				var lp := (wp - c0).rotated(-rot)
				var hw := maxf(8.0, hs0.x)
				var hh := maxf(8.0, hs0.y)
				if snap_on:
					var stp := maxf(8.0, sh.coord_tick_step)
					lp.x = snappedf(lp.x, stp)
					lp.y = snappedf(lp.y, stp)
				else:
					var tol := 8.0 / maxf(0.1, zoom)
					if absf(lp.x) <= tol:
						lp.x = 0.0
					elif absf(lp.x + hw) <= tol:
						lp.x = -hw
					elif absf(lp.x - hw) <= tol:
						lp.x = hw
					if absf(lp.y) <= tol:
						lp.y = 0.0
					elif absf(lp.y + hh) <= tol:
						lp.y = -hh
					elif absf(lp.y - hh) <= tol:
						lp.y = hh
				sh.coord_origin_frac = Vector2(clampf(lp.x / hw, -1.0, 1.0), clampf(lp.y / hh, -1.0, 1.0))
			elif selection_drag_handle == 8:
				var start_ang := (selection_drag_start - c0).angle()
				var diff := (wp - c0).angle() - start_ang
				var target_rot := wrapf(rot + diff, -PI, PI)
				if snap_on:
					target_rot = wrapf(snappedf(target_rot, deg_to_rad(Tuning.snap_deg)), -PI, PI)
				sh.shape_rotation = target_rot
			else:
				var lp := (wp - c0).rotated(-rot)
				var min_x := -hs0.x
				var max_x := hs0.x
				var min_y := -hs0.y
				var max_y := hs0.y
				match selection_drag_handle:
					0:
						min_x = minf(lp.x, max_x - 8.0)
						min_y = minf(lp.y, max_y - 8.0)
						if snap_on:
							var side := maxf(max_x - min_x, max_y - min_y)
							min_x = max_x - side
							min_y = max_y - side
					1:
						max_x = maxf(lp.x, min_x + 8.0)
						min_y = minf(lp.y, max_y - 8.0)
						if snap_on:
							var side := maxf(max_x - min_x, max_y - min_y)
							max_x = min_x + side
							min_y = max_y - side
					2:
						max_x = maxf(lp.x, min_x + 8.0)
						max_y = maxf(lp.y, min_y + 8.0)
						if snap_on:
							var side := maxf(max_x - min_x, max_y - min_y)
							max_x = min_x + side
							max_y = min_y + side
					3:
						min_x = minf(lp.x, max_x - 8.0)
						max_y = maxf(lp.y, min_y + 8.0)
						if snap_on:
							var side := maxf(max_x - min_x, max_y - min_y)
							min_x = max_x - side
							max_y = min_y + side
					4:
						min_y = minf(lp.y, max_y - 8.0)
						if snap_on:
							var side := max_y - min_y
							min_x = -0.5 * side
							max_x = 0.5 * side
					5:
						max_x = maxf(lp.x, min_x + 8.0)
						if snap_on:
							var side := max_x - min_x
							min_y = -0.5 * side
							max_y = 0.5 * side
					6:
						max_y = maxf(lp.y, min_y + 8.0)
						if snap_on:
							var side := max_y - min_y
							min_x = -0.5 * side
							max_x = 0.5 * side
					7:
						min_x = minf(lp.x, max_x - 8.0)
						if snap_on:
							var side := max_x - min_x
							min_y = -0.5 * side
							max_y = 0.5 * side
				var mid_local := Vector2(0.5 * (min_x + max_x), 0.5 * (min_y + max_y))
				sh.shape_center = c0 + mid_local.rotated(rot)
				sh.shape_half_size = Vector2(0.5 * (max_x - min_x), 0.5 * (max_y - min_y))
			sh.rebuild_shape_geometry(-1.0, false)
		elif sh.shape_type == "circle":
			var c0: Vector2 = orig["shape_center"]
			var hs0: Vector2 = orig["shape_half_size"]
			var rot: float = float(orig["shape_rotation"])
			var snap_on := _is_shape_snap_active()
			if selection_drag_handle == 5:
				var start_ang := (selection_drag_start - c0).angle()
				var diff := (wp - c0).angle() - start_ang
				var target_rot := wrapf(rot + diff, -PI, PI)
				if snap_on:
					target_rot = wrapf(snappedf(target_rot, deg_to_rad(Tuning.snap_deg)), -PI, PI)
				sh.shape_rotation = target_rot
			elif selection_drag_handle == 4:
				var r0_dist := maxf(4.0, selection_drag_start.distance_to(c0))
				var ratio := maxf(0.1, wp.distance_to(c0) / r0_dist)
				if snap_on:
					var rad := maxf(4.0, maxf(hs0.x, hs0.y) * ratio)
					sh.shape_half_size = Vector2(rad, rad)
				else:
					sh.shape_half_size = Vector2(maxf(4.0, hs0.x * ratio), maxf(4.0, hs0.y * ratio))
			else:
				var lp := (wp - c0).rotated(-rot)
				if selection_drag_handle in [0, 1]:
					sh.shape_half_size.x = maxf(4.0, absf(lp.x))
					if snap_on:
						sh.shape_half_size.y = sh.shape_half_size.x
				else:
					sh.shape_half_size.y = maxf(4.0, absf(lp.y))
					if snap_on:
						sh.shape_half_size.x = sh.shape_half_size.y
			sh.rebuild_shape_geometry(-1.0, false)
		elif sh.shape_type == "triangle":
			var c0: Vector2 = orig["shape_center"]
			var cps0: PackedVector2Array = orig["shape_control_points"]
			if selection_drag_handle == 3:
				var start_ang := (selection_drag_start - c0).angle()
				var diff := (wp - c0).angle() - start_ang
				if _is_shape_snap_active():
					diff = snappedf(diff, deg_to_rad(Tuning.snap_deg))
				for k in range(3):
					sh.shape_control_points[k] = c0 + (cps0[k] - c0).rotated(diff)
			elif selection_drag_handle == 4 and cps0.size() >= 3:
				var v0_t := cps0[0]
				var edge01 := cps0[1] - v0_t
				var edge02 := cps0[2] - v0_t
				var max_cr_t := sh.get_max_corner_radius()
				if edge01.length_squared() > 0.001 and edge02.length_squared() > 0.001 and max_cr_t > 0.5:
					var u1_t := edge01.normalized()
					var u2_t := edge02.normalized()
					var half_a_t := acos(clampf(u1_t.dot(u2_t), -0.9999, 0.9999)) * 0.5
					var tan_h_t := maxf(0.05, tan(half_a_t))
					var max_tan_t := max_cr_t / tan_h_t
					var min_tan_t := minf(18.0 / maxf(0.1, zoom), max_tan_t * 0.45)
					var proj_t := (wp - v0_t).dot(u1_t)
					sh.shape_corner_radius = 0.0 if proj_t <= min_tan_t + 2.0 / maxf(0.1, zoom) else clampf(proj_t * tan_h_t, 0.0, max_cr_t)
					if selection_corner_radius_slider != null:
						selection_corner_radius_slider.max_value = max_cr_t
						selection_corner_radius_slider.set_value_no_signal(sh.shape_corner_radius)
					if lbl_selection_corner_radius != null:
						lbl_selection_corner_radius.text = "%d" % roundi(sh.shape_corner_radius)
			elif selection_drag_handle >= 0 and selection_drag_handle < 3:
				sh.shape_control_points[selection_drag_handle] = wp
			sh.rebuild_shape_geometry(-1.0, false)
		elif sh.shape_type == "curve":
			var n_cp := sh.shape_control_points.size()
			_curve_close_snap_pending = false
			if n_cp == 3 and not sh.curve_closed and not sh.has_any_curve_corner() and selection_drag_handle == 1:
				sh.shape_control_points[1] = 2.0 * wp - 0.5 * (sh.shape_control_points[0] + sh.shape_control_points[2])
			elif selection_drag_handle >= 0 and selection_drag_handle < n_cp:
				var target_wp := wp
				if not sh.curve_closed and n_cp >= 3 and (selection_drag_handle == 0 or selection_drag_handle == n_cp - 1):
					var opp_i := (n_cp - 1) if selection_drag_handle == 0 else 0
					var opp_pt := sh.shape_control_points[opp_i]
					if to_screen(wp).distance_to(to_screen(opp_pt)) <= 16.0:
						target_wp = opp_pt
						_curve_close_snap_pending = true
				sh.shape_control_points[selection_drag_handle] = target_wp
			sh.rebuild_shape_geometry(-1.0, false)
		selection_rect = sh.bounds.grow(1.0 / zoom)
		_schedule_selection_edit()
		return

	if selection_drag_mode == 1:
		if selection_orig_strokes_data.size() != selected_strokes.size():
			# The selection changed under the finger: carry on with the box around all of it.
			_recompute_selection_rect_only()
			selection_initial_rect = selection_rect
			_cache_selection_original_data()
		selection_move_offset = _snapped_move(wp - selection_drag_start)
		selection_transform = Transform2D.IDENTITY.translated(selection_move_offset)
		selection_rect.position = selection_initial_rect.position + selection_move_offset
		_schedule_selection_edit()

	elif selection_drag_mode == 2:
		var r0 := selection_initial_rect
		var b0 := selection_initial_box_world if (selection_initial_box_world.size.x > 0.0 and selection_initial_box_world.size.y > 0.0) else r0
		if _is_only_texts_selected() and selected_texts.size() == 1 and selection_drag_handle in [4, 5, 6, 7] and not selection_orig_texts_data.is_empty():
			var txt: NoteText = selected_texts[0]
			if is_zero_approx(txt.rotation):
				var orig_pos: Vector2 = selection_orig_texts_data[0]["position"]
				if selection_drag_handle == 5 or selection_drag_handle == 7:
					var new_w := maxf(24.0, (r0.size.x + (wp.x - (b0.position.x + b0.size.x))) if selection_drag_handle == 5 else (r0.size.x + (b0.position.x - wp.x)))
					txt.max_width = new_w
					txt.recalculate_size()
					txt.position = Vector2(r0.position.x, orig_pos.y) if selection_drag_handle == 5 else Vector2(r0.position.x + r0.size.x - txt.size.x, orig_pos.y)
				else:
					var target_h := maxf(txt.font_size, (r0.size.y + (b0.position.y - wp.y)) if selection_drag_handle == 4 else (r0.size.y + (wp.y - (b0.position.y + b0.size.y))))
					txt.reflow_to_height(target_h)
					txt.position = Vector2(orig_pos.x, orig_pos.y) if selection_drag_handle == 6 else Vector2(orig_pos.x, r0.position.y + r0.size.y - txt.size.y)
				_text_live_reflow_active = true
				selection_live_box_world = Rect2()
				selection_transform = Transform2D.IDENTITY
				selection_rect = txt.get_bounds()
				_schedule_selection_edit()
				return

		var w0 := maxf(1.0, b0.size.x)
		var h0 := maxf(1.0, b0.size.y)
		var pivot := Vector2.ZERO
		var scale_factor := Vector2.ONE

		if selection_drag_handle in [0, 1, 2, 3]:
			var h0_pos := Vector2.ZERO
			match selection_drag_handle:
				0:
					h0_pos = b0.position
					pivot = b0.position + b0.size
				1:
					h0_pos = Vector2(b0.position.x + b0.size.x, b0.position.y)
					pivot = Vector2(b0.position.x, b0.position.y + b0.size.y)
				2:
					h0_pos = b0.position + b0.size
					pivot = b0.position
				3:
					h0_pos = Vector2(b0.position.x, b0.position.y + b0.size.y)
					pivot = Vector2(b0.position.x + b0.size.x, b0.position.y)

			var v0 := h0_pos - pivot
			var v := wp - pivot
			var uniform_scale: float = maxf(0.05, v.dot(v0) / maxf(0.0001, v0.dot(v0)))
			scale_factor = Vector2(uniform_scale, uniform_scale)
		elif selection_drag_handle == 4:
			pivot = Vector2(b0.position.x, b0.position.y + b0.size.y)
			scale_factor = Vector2(1.0, maxf(0.05, (b0.position.y + b0.size.y - wp.y) / h0))
		elif selection_drag_handle == 5:
			pivot = b0.position
			scale_factor = Vector2(maxf(0.05, (wp.x - b0.position.x) / w0), 1.0)
		elif selection_drag_handle == 6:
			pivot = b0.position
			scale_factor = Vector2(1.0, maxf(0.05, (wp.y - b0.position.y) / h0))
		elif selection_drag_handle == 7:
			pivot = Vector2(b0.position.x + b0.size.x, b0.position.y)
			scale_factor = Vector2(maxf(0.05, (b0.position.x + b0.size.x - wp.x) / w0), 1.0)

		selection_scale_pivot = pivot
		selection_scale_factor = scale_factor
		selection_transform = Transform2D.IDENTITY.translated(pivot) * Transform2D.IDENTITY.scaled(scale_factor) * Transform2D.IDENTITY.translated(-pivot)

		var p_min := pivot + (r0.position - pivot) * scale_factor
		var p_max := pivot + (r0.position + r0.size - pivot) * scale_factor
		selection_rect = Rect2(p_min.min(p_max), (p_max - p_min).abs())
		var b_min := pivot + (b0.position - pivot) * scale_factor
		var b_max := pivot + (b0.position + b0.size - pivot) * scale_factor
		selection_live_box_world = Rect2(b_min.min(b_max), (b_max - b_min).abs())
		_schedule_selection_edit()

	elif selection_drag_mode == 3:
		var pivot := selection_rot_pivot
		var cur_vec := wp - pivot
		if cur_vec.length_squared() > 0.001:
			var angle_diff := cur_vec.angle() - selection_initial_angle
			if _is_shape_snap_active():
				if selected_strokes.size() == 1 and selected_images.is_empty() and selected_texts.is_empty() and (selected_strokes[0].shape_type == "rect" or selected_strokes[0].shape_type == "circle"):
					var sh_r := selected_strokes[0]
					var snapped_abs := snappedf(wrapf(sh_r.shape_rotation + angle_diff, -PI, PI), deg_to_rad(Tuning.snap_deg))
					angle_diff = wrapf(snapped_abs - sh_r.shape_rotation, -PI, PI)
				else:
					angle_diff = snappedf(angle_diff, deg_to_rad(Tuning.snap_deg))
			else:
				angle_diff = Snapper.turn(angle_diff)

			selection_rot_pivot = pivot
			selection_rot_angle = angle_diff
			selection_transform = Transform2D.IDENTITY.translated(pivot) * Transform2D.IDENTITY.rotated(angle_diff) * Transform2D.IDENTITY.translated(-pivot)
			selection_rect = _transform_rect(selection_initial_rect, selection_transform)
			_schedule_selection_edit()

func _transform_rect(r: Rect2, xform: Transform2D) -> Rect2:
	var c0 := xform * r.position
	var c1 := xform * Vector2(r.position.x + r.size.x, r.position.y)
	var c2 := xform * (r.position + r.size)
	var c3 := xform * Vector2(r.position.x, r.position.y + r.size.y)
	var mn := c0.min(c1).min(c2).min(c3)
	var mx := c0.max(c1).max(c2).max(c3)
	return Rect2(mn, mx - mn)


func _commit_selection_transform() -> void:
	if selection_drag_mode == 1 and selection_move_offset != Vector2.ZERO:
		for s in selected_strokes:
			s.translate(selection_move_offset)
		for img in selected_images:
			img.translate(selection_move_offset)
		for txt in selected_texts:
			txt.translate(selection_move_offset)
	elif selection_drag_mode == 2 and selection_scale_factor != Vector2.ONE:
		for s in selected_strokes:
			s.scale_around(selection_scale_pivot, selection_scale_factor)
		for img in selected_images:
			img.scale_around(selection_scale_pivot, selection_scale_factor)
		for txt in selected_texts:
			txt.scale_around(selection_scale_pivot, selection_scale_factor)
	elif selection_drag_mode == 3 and not is_zero_approx(selection_rot_angle):
		for s in selected_strokes:
			s.rotate_around(selection_rot_pivot, selection_rot_angle)
		for img in selected_images:
			img.rotate_around(selection_rot_pivot, selection_rot_angle)
		for txt in selected_texts:
			txt.rotate_around(selection_rot_pivot, selection_rot_angle)

	selection_transform = Transform2D.IDENTITY
	selection_move_offset = Vector2.ZERO
	selection_scale_factor = Vector2.ONE
	selection_rot_angle = 0.0
	selection_live_box_world = Rect2()
	_recalculate_selection_bounds()
	
func rotate_selection_90(clockwise: bool = true) -> void:
	if not _has_selection():
		return

	_detach_selected_strokes_for_edit()
	_cache_selection_original_data()
	var pivot := selection_rect.get_center()
	var angle := deg_to_rad(90.0 if clockwise else -90.0)

	for s in selected_strokes:
		s.rotate_around(pivot, angle)

	for img in selected_images:
		img.rotate_around(pivot, angle)

	for txt in selected_texts:
		txt.rotate_around(pivot, angle)

	_recalculate_selection_bounds()
	_record_transform_undo()
	_refresh_selection_edit()


func flip_selection(horizontal: bool) -> void:
	if not _has_selection():
		return
	_detach_selected_strokes_for_edit()
	_cache_selection_original_data()
	var pivot := selection_rect.get_center()
	var sx := -1.0 if horizontal else 1.0
	var sy := 1.0 if horizontal else -1.0
	for s in selected_strokes:
		s.flip_around(pivot, horizontal)
	for img in selected_images:
		var ic := img.rect.get_center()
		var new_ic := Vector2(pivot.x + (ic.x - pivot.x) * sx, pivot.y + (ic.y - pivot.y) * sy)
		img.rect.position = new_ic - img.rect.size * 0.5
		img.rotation = wrapf(-img.rotation, -PI, PI)
	for txt in selected_texts:
		var tc := txt.get_center()
		var new_tc := Vector2(pivot.x + (tc.x - pivot.x) * sx, pivot.y + (tc.y - pivot.y) * sy)
		txt.position += new_tc - tc
		txt.rotation = wrapf(-txt.rotation, -PI, PI)
	_recalculate_selection_bounds()
	_record_transform_undo()
	_reattach_detached_selected_strokes()
	_refresh_selection_edit()


func align_selection(horizontal: bool) -> void:
	var n := selected_strokes.size() + selected_images.size() + selected_texts.size()
	if n < 2:
		return
	_detach_selected_strokes_for_edit()
	_cache_selection_original_data()
	var target_c := selection_rect.get_center()
	for s in selected_strokes:
		var sc := s.bounds.get_center()
		var delta := Vector2(target_c.x - sc.x, 0.0) if horizontal else Vector2(0.0, target_c.y - sc.y)
		if not delta.is_zero_approx():
			s.translate(delta)
	for img in selected_images:
		var ic := img.rect.get_center()
		var delta := Vector2(target_c.x - ic.x, 0.0) if horizontal else Vector2(0.0, target_c.y - ic.y)
		if not delta.is_zero_approx():
			img.rect.position += delta
	for txt in selected_texts:
		var tc := txt.get_center()
		var delta := Vector2(target_c.x - tc.x, 0.0) if horizontal else Vector2(0.0, target_c.y - tc.y)
		if not delta.is_zero_approx():
			txt.position += delta
	_recalculate_selection_bounds()
	_record_transform_undo()
	_reattach_detached_selected_strokes()
	_refresh_selection_edit()


func _has_rotated_selection() -> bool:
	for img in selected_images:
		if not is_zero_approx(img.rotation):
			return true
	for txt in selected_texts:
		if not is_zero_approx(txt.rotation):
			return true
	for s in selected_strokes:
		if s.shape_type != "" and not is_zero_approx(s.shape_rotation):
			return true
	return false


func reset_selection_rotation() -> void:
	if not _has_rotated_selection():
		return
	_detach_selected_strokes_for_edit()
	_cache_selection_original_data()
	for s in selected_strokes:
		if s.shape_type != "" and not is_zero_approx(s.shape_rotation):
			s.rotate_around(s.shape_center, -s.shape_rotation)
			s.shape_rotation = 0.0
	for img in selected_images:
		if not is_zero_approx(img.rotation):
			img.rotation = 0.0
	for txt in selected_texts:
		if not is_zero_approx(txt.rotation):
			txt.rotation = 0.0
	_recalculate_selection_bounds()
	_record_transform_undo()
	_reattach_detached_selected_strokes()
	_refresh_selection_edit()


func _is_stroke_fillable(s: Stroke) -> bool:
	return s != null and not s.is_highlighter and not s.is_hull and s.shape_type != "line" and s.shape_type != "arrow" and s.shape_type != "coords"


func _has_fillable_strokes_selected() -> bool:
	for s in selected_strokes:
		if _is_stroke_fillable(s):
			return true
	return false


func toggle_selected_fill() -> void:
	var targets: Array[Stroke] = []
	var any_filled := false
	for s in selected_strokes:
		if _is_stroke_fillable(s):
			targets.append(s)
			if s.fill_alpha > 0.001:
				any_filled = true
	if targets.is_empty():
		return
	_detach_selected_strokes_for_edit()
	var target_alpha := 0.0 if any_filled else clampf(fill_opacity, 0.05, 1.0)
	var old_ops: Array = []
	for s in targets:
		old_ops.append({"stroke": s, "fill_alpha": s.fill_alpha})
		s.fill_alpha = target_alpha
		s._stale = true
	undo_stack.append({
		"type": "fill_opacity_change",
		"strokes": targets.duplicate(),
		"old_ops": old_ops,
		"new_fill_alpha": target_alpha
	})
	_last_fill_op_undo_msec = -10000
	redo_stack.clear()
	_refresh_selection_edit()
	tool_changed.emit()


func step_selection_order(forward: bool) -> void:
	if not _has_selection():
		return
	var old_order := draw_order.duplicate()
	if forward:
		for i in range(draw_order.size() - 2, -1, -1):
			var cur = draw_order[i]
			var nxt = draw_order[i + 1]
			var cur_sel := selected_strokes_map.has(cur) or selected_images_map.has(cur) or selected_texts_map.has(cur)
			var nxt_sel := selected_strokes_map.has(nxt) or selected_images_map.has(nxt) or selected_texts_map.has(nxt)
			if cur_sel and not nxt_sel:
				draw_order[i] = nxt
				draw_order[i + 1] = cur
	else:
		for i in range(1, draw_order.size()):
			var cur = draw_order[i]
			var prv = draw_order[i - 1]
			var cur_sel := selected_strokes_map.has(cur) or selected_images_map.has(cur) or selected_texts_map.has(cur)
			var prv_sel := selected_strokes_map.has(prv) or selected_images_map.has(prv) or selected_texts_map.has(prv)
			if cur_sel and not prv_sel:
				draw_order[i] = prv
				draw_order[i - 1] = cur
	if draw_order == old_order:
		return
	strokes.clear()
	images.clear()
	texts.clear()
	for item in draw_order:
		if item is Stroke:
			strokes.append(item)
		elif item is NoteImage:
			images.append(item)
		elif item is NoteText:
			texts.append(item)
	_update_selection_maps()
	undo_stack.append({
		"type": "reorder",
		"old_order": old_order,
		"new_order": draw_order.duplicate(),
		"old_hl": [],
		"new_hl": []
	})
	redo_stack.clear()
	_invalidate_render_batches()
	_refresh()


static func _colors_close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.03 and absf(a.g - b.g) < 0.03 and absf(a.b - b.b) < 0.03


func select_same_color_as_selection() -> void:
	var ref_col := Color.BLACK
	var has_ref := false
	var include_texts := not selected_texts.is_empty() or select_strokes
	if not selected_strokes.is_empty():
		ref_col = selected_strokes[0].color
		has_ref = true
	elif not selected_texts.is_empty():
		ref_col = selected_texts[0].color
		has_ref = true
	if not has_ref:
		return
	_reattach_detached_selected_strokes()
	selected_strokes.clear()
	selected_images.clear()
	selected_texts.clear()
	for s in strokes:
		if s.is_highlighter and not select_highlights:
			continue
		if not s.is_highlighter and not select_strokes:
			continue
		if _colors_close(s.color, ref_col):
			selected_strokes.append(s)
	if include_texts:
		for txt in texts:
			if _colors_close(txt.color, ref_col):
				selected_texts.append(txt)
	_update_selection_maps()
	_recalculate_selection_bounds()
	_update_selection_menu()
	_refresh()


func _record_transform_undo() -> void:
	if selection_orig_strokes_data.is_empty() and selection_orig_images_data.is_empty() and selection_orig_texts_data.is_empty():
		return
	var cur_strokes_data: Array = []
	for s in selected_strokes:
		cur_strokes_data.append({
			"stroke": s,
			"points": s.points.duplicate(),
			"widths": s.widths.duplicate(),
			"shape_type": s.shape_type,
			"shape_center": s.shape_center,
			"shape_half_size": s.shape_half_size,
			"shape_rotation": s.shape_rotation,
			"shape_corner_radius": s.shape_corner_radius,
			"arrow_head_scale": s.arrow_head_scale,
			"shape_control_points": s.shape_control_points.duplicate(),
			"curve_closed": s.curve_closed,
			"curve_corner_flags": s.curve_corner_flags.duplicate(),
			"coord_origin_frac": s.coord_origin_frac,
			"grid_rows": s.grid_rows,
			"grid_cols": s.grid_cols,
			"grid_row_fracs": s.grid_row_fracs.duplicate(),
			"grid_col_fracs": s.grid_col_fracs.duplicate(),
			"grid_line_styles": s.duplicate_grid_line_styles()
		})
	var cur_images_data: Array = []
	for img in selected_images:
		cur_images_data.append({
			"image": img,
			"rect": img.rect,
			"rotation": img.rotation
		})
	var cur_texts_data: Array = []
	for txt in selected_texts:
		cur_texts_data.append({
			"text": txt,
			"position": txt.position,
			"font_size": txt.font_size,
			"runs": txt.clone_runs(),
			"max_width": txt.max_width,
			"rotation": txt.rotation
		})

	undo_stack.append({
		"type": "transform",
		"old_strokes": selection_orig_strokes_data.duplicate(true),
		"old_images": selection_orig_images_data.duplicate(true),
		"old_texts": selection_orig_texts_data.duplicate(true),
		"new_strokes": cur_strokes_data,
		"new_images": cur_images_data,
		"new_texts": cur_texts_data
	})
	redo_stack.clear()


func adds_to_selection() -> bool:
	return selection_add or Input.is_key_pressed(KEY_SHIFT)


func _keep_selected() -> void:
	_sel_kept = [selected_strokes.duplicate(), selected_images.duplicate(), selected_texts.duplicate()] if adds_to_selection() and _has_selection() else []


# Puts what was selected before and what was picked now together. Tapping something again takes it out.
func _join_kept(tapped: bool, inside := false) -> void:
	if _sel_kept.is_empty():
		return
	var now: Array = [selected_strokes.duplicate(), selected_images.duplicate(), selected_texts.duplicate()]
	var empty: bool = now.all(func(l: Array) -> bool: return l.is_empty())
	var kept := _sel_kept
	_sel_kept = []
	if text_pick.has() or empty and tapped and not inside:
		return
	for i in 3:
		var there := {}
		for it: Object in kept[i]:
			there[it] = true
		for it: Object in now[i]:
			if there.has(it) and tapped:
				kept[i].erase(it)
			elif not there.has(it):
				kept[i].append(it)
	selected_strokes.assign(kept[0])
	selected_images.assign(kept[1])
	selected_texts.assign(kept[2])
	if _has_selection():
		_recalculate_selection_bounds()
	else:
		_clear_selection()
	overlay.queue_redraw()


func _handle_lasso_select_release(screen_p: Vector2) -> void:
	var loop := lasso_active
	var inside := selection_drag_mode == 1 and adds_to_selection() and screen_p.distance_to(to_screen(selection_drag_start)) <= Tuning.drag_start
	if inside:
		_keep_selected()
	_lasso_released(screen_p)
	if inside:
		_select_at_click(to_world(screen_p))
		_join_kept(true, true)
	elif loop:
		_join_kept(not lasso_dragged)
	snapper.clear()


func _lasso_released(screen_p: Vector2) -> void:
	if selection_drag_mode != 0:
		if selection_drag_mode == 3 and selection_drag_handle == -2 and selection_transform == Transform2D.IDENTITY and screen_p.distance_to(_prox_rotate_press_screen) <= Tuning.drag_start:
			selection_drag_mode = 0
			selection_drag_handle = -1
			selection_orig_strokes_data.clear()
			selection_orig_images_data.clear()
			selection_orig_texts_data.clear()
			_end_selection_live_proxy()
			_select_at_click(to_world(screen_p))
			overlay.queue_redraw()
			return
		var tap_edit_txt: NoteText = null
		if selection_drag_mode == 1 and not _text_live_reflow_active and _is_only_texts_selected() and selected_texts.size() == 1 and screen_p.distance_to(to_screen(selection_drag_start)) <= Tuning.drag_start:
			selection_transform = Transform2D.IDENTITY
			tap_edit_txt = selected_texts[0]
		if _text_live_reflow_active:
			_text_live_reflow_active = false
			_recalculate_selection_bounds()
			_record_transform_undo()
		elif selection_drag_mode == 4:
			_cancel_curve_corner_hold()
			_commit_curve_close_snap_if_pending()
			_recalculate_selection_bounds()
			_record_transform_undo()
		elif selection_transform != Transform2D.IDENTITY:
			_commit_selection_transform()
			_record_transform_undo()

		selection_drag_mode = 0
		selection_drag_handle = -1
		selection_live_box_world = Rect2()
		selection_orig_strokes_data.clear()
		selection_orig_images_data.clear()
		selection_orig_texts_data.clear()
		_end_selection_live_proxy()
		if tap_edit_txt != null and _register_or_trigger_text_double_tap(tap_edit_txt, screen_p):
			return
		_update_selection_menu()
		_refresh_selection_edit()
		return

	if not lasso_active:
		return
	lasso_active = false
	_set_raw_input_active(false)

	# 1. Stationary click
	# A loop that ends just where it began is no click.
	var around := Rect2(lasso_press_world_pos, Vector2.ZERO)
	for p in lasso_points:
		around = around.expand(p)
	if not lasso_dragged or (screen_p.distance_to(lasso_press_screen_pos) <= Tuning.drag_start and (selection_rect_mode or around.size.length() * zoom < 24.0)):
		lasso_points.clear()
		_select_at_click(lasso_press_world_pos)
		overlay.queue_redraw()
		return

	# 2. Lasso or rectangle dragged
	var min_pts := 2 if selection_rect_mode else 3
	if lasso_points.size() < min_pts:
		lasso_points.clear()
		overlay.queue_redraw()
		return

	var re_mask := _reattach_detached_selected_strokes()
	var sel_poly := PackedVector2Array()
	if selection_rect_mode:
		var end_wp := to_world(screen_p)
		var r_min := lasso_press_world_pos.min(end_wp)
		var r_max := lasso_press_world_pos.max(end_wp)
		sel_poly = PackedVector2Array([
			r_min,
			Vector2(r_max.x, r_min.y),
			r_max,
			Vector2(r_min.x, r_max.y)
		])
	else:
		sel_poly = _simplify_lasso_polygon(lasso_points, 2.5 / zoom)
	var l_min := sel_poly[0]
	var l_max := sel_poly[0]
	for p in sel_poly:
		l_min = l_min.min(p)
		l_max = l_max.max(p)
	var lasso_bounds := Rect2(l_min, l_max - l_min)

	var sel_pre: Array[Stroke] = _collect_candidate_strokes_in_rect(lasso_bounds, select_strokes, select_highlights)
	var sel_editable: Array[Stroke] = []
	for s: Stroke in sel_pre:
		if is_item_editable(s) and _in_scope(s, (Tuning.layers_select > 0.5)):
			sel_editable.append(s)
	var cand_strokes: Array[Stroke] = _strokes_touching_polygon(sel_editable, sel_poly, lasso_bounds)

	var cand_texts: Array[NoteText] = []
	for txt in texts:
		if is_item_editable(txt) and _in_scope(txt, (Tuning.layers_select > 0.5)) and txt.get_bounds().intersects(lasso_bounds) and txt.is_touched_by_polygon(sel_poly):
			cand_texts.append(txt)

	var cand_images: Array[NoteImage] = []
	for img in images:
		if img.is_pdf_document_page():
			if pdf_locked or not select_pdfs:
				continue
		elif not select_images or not is_item_editable(img) or not _in_scope(img, (Tuning.layers_select > 0.5)):
			continue
		if _image_interacts_with_lasso(img, sel_poly, lasso_bounds):
			cand_images.append(img)
	if Tuning.lasso_inside > 0.5:
		cand_strokes = cand_strokes.filter(func(s: Stroke) -> bool: return _is_inside(s, sel_poly))
		cand_texts = cand_texts.filter(func(t: NoteText) -> bool: return t.is_fully_inside_polygon(sel_poly))
		cand_images = cand_images.filter(func(im: NoteImage) -> bool: return im.is_fully_inside_polygon(sel_poly))

	selected_strokes.clear()
	selected_images.clear()
	selected_texts.clear()

	if _lasso_means_text(cand_strokes, cand_texts, cand_images, sel_poly):
		var ink := cand_strokes.any(func(s: Stroke) -> bool: return not s.is_highlighter)
		if text_pick.pick_in(sel_poly, lasso_points if not selection_rect_mode else PackedVector2Array(), 3 if ink else 1):
			lasso_points.clear()
			_recalculate_selection_bounds()
			if re_mask != 0:
				_refresh_erase_mask(re_mask)
			overlay.queue_redraw()
			return

	if cand_strokes.is_empty() and cand_texts.is_empty():
		if images_locked:
			var pdf_only: Array[NoteImage] = []
			var non_pdf_only: Array[NoteImage] = []
			for img in cand_images:
				if img.is_pdf_document_page():
					pdf_only.append(img)
				else:
					non_pdf_only.append(img)
			if pdf_only.is_empty() and non_pdf_only.size() == 1:
				selected_images = non_pdf_only
			else:
				selected_images = pdf_only
		else:
			selected_images = cand_images
	else:
		selected_strokes = cand_strokes
		selected_texts = cand_texts
		for img in cand_images:
			if images_locked and not img.is_pdf_document_page():
				continue
			var only_inside := _is_selection_only_inside_image(img, sel_poly)
			if not only_inside:
				selected_images.append(img)

	lasso_points.clear()
	_recalculate_selection_bounds()
	if re_mask != 0:
		_refresh_erase_mask(re_mask)
	else:
		overlay.queue_redraw()


# A loop around text in a PDF, and not around something that was put there. Ink that is only grazed doesn't count.
func _lasso_means_text(st: Array[Stroke], tx: Array[NoteText], im: Array[NoteImage], poly: PackedVector2Array) -> bool:
	if Tuning.lasso_text < 0.5 or _cached_pdf_pages.is_empty() or not tx.is_empty():
		return false
	for s in st:
		if s.is_highlighter:
			if s.is_hull and not text_pick.is_mark(s):
				return false
		elif _is_inside(s, poly):
			return false
	for i in im:
		if not i.is_pdf_document_page() or i.is_fully_inside_polygon(poly):
			return false
	return true


func _is_selection_only_inside_image(img: NoteImage, poly: PackedVector2Array) -> bool:
	if poly.is_empty():
		return false
	var img_bounds := img.get_bounds()
	for p in poly:
		if not img_bounds.has_point(p) or not img.has_point(p):
			return false
	var corners := img.get_corners()
	for i in range(4):
		var c1 = corners[i]
		var c2 = corners[(i + 1) % 4]
		var c_rect := Rect2(c1.min(c2), (c2 - c1).abs())
		for j in range(poly.size()):
			var p1 = poly[j]
			var p2 = poly[(j + 1) % poly.size()]
			var p_rect := Rect2(p1.min(p2), (p2 - p1).abs())
			if c_rect.intersects(p_rect):
				if Geometry2D.segment_intersects_segment(c1, c2, p1, p2) != null:
					return false
	return true
	
func _finish_hull_highlight() -> void:
	_set_raw_input_active(false)
	lasso_active = false
	if lasso_points.size() < 3:
		lasso_points.clear()
		_refresh()
		return

	var hull_poly := _simplify_lasso_polygon(lasso_points, 2.5 / maxf(0.1, zoom))
	var l_min := hull_poly[0]
	var l_max := hull_poly[0]
	for p in hull_poly:
		l_min = l_min.min(p)
		l_max = l_max.max(p)
	var lasso_bounds := Rect2(l_min, l_max - l_min)

	# 1. Find regular (non-highlighter) strokes & texts touched by the lasso
	var hull_pre: Array[Stroke] = _collect_candidate_strokes_in_rect(lasso_bounds, true, false)
	var cand_strokes: Array[Stroke] = _strokes_touching_polygon(hull_pre, hull_poly, lasso_bounds)

	var cand_texts: Array[NoteText] = []
	for txt in texts:
		if txt.get_bounds().intersects(lasso_bounds) and txt.is_touched_by_polygon(hull_poly):
			cand_texts.append(txt)

	# 2. Find images interacting with the lasso (same inside-image rule as lasso select)
	var cand_images: Array[NoteImage] = []
	for img in images:
		if _image_interacts_with_lasso(img, lasso_points, lasso_bounds):
			cand_images.append(img)

	var target_images: Array[NoteImage] = []
	if cand_strokes.is_empty() and cand_texts.is_empty():
		target_images = cand_images
	else:
		for img in cand_images:
			if not _is_selection_only_inside_image(img, lasso_points):
				target_images.append(img)

	lasso_points.clear()

	if cand_strokes.is_empty() and cand_texts.is_empty() and target_images.all(func(i: NoteImage) -> bool: return i.is_pdf_document_page() and not i.is_fully_inside_polygon(hull_poly)) and text_pick.mark_in(hull_poly, PackedVector2Array()):
		return
	if cand_strokes.is_empty() and cand_texts.is_empty() and target_images.is_empty():
		overlay.queue_redraw()
		return

	# 3. Collect point cloud with stroke thickness padding
	var pts := PackedVector2Array()
	for s in cand_strokes:
		var n := s.points.size()
		if n == 0:
			continue
		var step := maxi(1, n / 40)
		for i in range(0, n, step):
			var p := s.points[i]
			var r := s.widths[i] * 0.5
			pts.append(Vector2(p.x - r, p.y - r))
			pts.append(Vector2(p.x + r, p.y - r))
			pts.append(Vector2(p.x + r, p.y + r))
			pts.append(Vector2(p.x - r, p.y + r))
		var lp := s.points[n - 1]
		var lr := s.widths[n - 1] * 0.5
		pts.append(Vector2(lp.x - lr, lp.y - lr))
		pts.append(Vector2(lp.x + lr, lp.y + lr))

	for txt in cand_texts:
		for c in txt.get_corners():
			pts.append(c)

	for img in target_images:
		for c in img.get_corners():
			pts.append(c)

	if pts.size() < 3:
		overlay.queue_redraw()
		return

	# 4. Compute convex hull & expand outward with rounded corners
	var hull := Geometry2D.convex_hull(pts)
	if hull.size() >= 2 and hull[0].is_equal_approx(hull[hull.size() - 1]):
		hull.resize(hull.size() - 1)
	if hull.size() < 3:
		_refresh()
		return

	var expand_world := maxf(0.0, hull_highlighter_radius)
	var final_poly: PackedVector2Array = hull
	if expand_world >= 0.25:
		var expanded := Geometry2D.offset_polygon(hull, expand_world, Geometry2D.JOIN_ROUND)
		if not expanded.is_empty() and expanded[0].size() >= 3:
			final_poly = expanded[0]

	# 5. Add permanent highlight polygon to the note
	var hl := Stroke.new()
	hl.layer_id = active_layer_id
	hl.color = _safe_color(highlighter_color_index)
	hl.opacity = hull_highlighter_opacity
	hl.is_highlighter = true
	hl.is_hull = true
	hl.points = final_poly
	hl.widths.resize(final_poly.size())
	hl.widths.fill(1.0)
	hl.finalize()

	strokes.append(hl)
	_insert_highlight_in_draw_order(hl)
	undo_stack.append({"type": "add_stroke", "stroke": hl})
	redo_stack.clear()
	_invalidate_render_batches()
	_refresh()
	

func _image_interacts_with_lasso(img: NoteImage, poly: PackedVector2Array, poly_bounds: Rect2 = Rect2()) -> bool:
	if poly_bounds.size != Vector2.ZERO and not img.get_bounds().intersects(poly_bounds):
		return false
	if img.is_pdf_document_page():
		return img.border_intersects_polygon(poly) or img.is_fully_inside_polygon(poly)
	if _is_selection_only_inside_image(img, poly):
		return true
	return img.is_touched_by_polygon(poly)


func _get_selection_screen_rect() -> Rect2:
	if selection_drag_mode == 2 and not _text_live_reflow_active and selection_live_box_world.size.x > 0.0 and selection_live_box_world.size.y > 0.0:
		return Rect2(to_screen(selection_live_box_world.position), selection_live_box_world.size * zoom)
	var sr := Rect2(to_screen(selection_rect.position), selection_rect.size * zoom)
	var min_px := maxf(0.0, min_selection_box_px)
	if sr.size.x < min_px:
		var cx := sr.position.x + sr.size.x * 0.5
		sr.position.x = cx - min_px * 0.5
		sr.size.x = min_px
	if sr.size.y < min_px:
		var cy := sr.position.y + sr.size.y * 0.5
		sr.position.y = cy - min_px * 0.5
		sr.size.y = min_px
	return sr


func _get_selection_box_world_rect() -> Rect2:
	var sr := _get_selection_screen_rect()
	return Rect2(to_world(sr.position), sr.size / zoom)


func _get_selection_handles_screen() -> Array[Vector2]:
	var r := _get_selection_screen_rect()
	var tl := r.position
	var tr := Vector2(r.position.x + r.size.x, r.position.y)
	var br := r.position + r.size
	var bl := Vector2(r.position.x, r.position.y + r.size.y)

	var top_mid := Vector2(r.position.x + r.size.x * 0.5, r.position.y)
	var right_mid := Vector2(r.position.x + r.size.x, r.position.y + r.size.y * 0.5)
	var bot_mid := Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y)
	var left_mid := Vector2(r.position.x, r.position.y + r.size.y * 0.5)
	var rot_handle := right_mid + Vector2(25.0, 0.0)

	return [tl, tr, br, bl, top_mid, right_mid, bot_mid, left_mid, rot_handle]


func _hit_selection_handle(screen_p: Vector2) -> int:
	var r := _get_selection_screen_rect()
	var raw_sr := Rect2(to_screen(selection_rect.position), selection_rect.size * zoom)
	var base_r := minf(12.0, maxf(6.0, minf(r.size.x, r.size.y) * 0.22))
	var pad_x := raw_sr.size.x + 1.0 < r.size.x
	var pad_y := raw_sr.size.y + 1.0 < r.size.y
	var gap_x := maxf(0.0, (r.size.x - raw_sr.size.x) * 0.5)
	var gap_y := maxf(0.0, (r.size.y - raw_sr.size.y) * 0.5)
	var handles = _get_selection_handles_screen()
	var best_idx := -1
	var best_dist := INF
	for i in range(handles.size()):
		var max_r := 12.0 if i == 8 else base_r
		if i in [4, 6] and pad_y:
			max_r = minf(max_r, maxf(6.0, gap_y - 1.5))
		elif i in [5, 7] and pad_x:
			max_r = minf(max_r, maxf(6.0, gap_x - 1.5))
		elif i in [0, 1, 2, 3] and (pad_x or pad_y):
			max_r = minf(max_r, maxf(6.0, Vector2(gap_x if pad_x else 0.0, gap_y if pad_y else 0.0).length() - 1.5))
		var d := screen_p.distance_to(handles[i])
		if d <= max_r and d < best_dist:
			best_dist = d
			best_idx = i
	return best_idx


func _recompute_selection_rect_only() -> void:
	if not _has_selection():
		selection_rect = Rect2()
		return
	if selected_strokes.size() <= 150:
		for s in selected_strokes:
			s._recalculate_bounds()
	var has_bounds := false
	var r := Rect2()
	for s in selected_strokes:
		if not has_bounds:
			r = s.bounds
			has_bounds = true
		else:
			r = r.merge(s.bounds)
	for img in selected_images:
		var img_bounds := img.get_bounds()
		if not has_bounds:
			r = img_bounds
			has_bounds = true
		else:
			r = r.merge(img_bounds)
	for txt in selected_texts:
		var txt_bounds := txt.get_bounds()
		if not has_bounds:
			r = txt_bounds
			has_bounds = true
		else:
			r = r.merge(txt_bounds)
	selection_rect = r.grow(1.0 / zoom)
	if not selection_rect.is_finite():
		selection_rect = Rect2(get_viewport_center_world(), Vector2.ONE)


func _expand_selection_for_groups() -> void:
	var gids := {}
	for s in selected_strokes:
		if not s.group_id.is_empty():
			gids[s.group_id] = true
	for img in selected_images:
		if not img.group_id.is_empty():
			gids[img.group_id] = true
	for txt in selected_texts:
		if not txt.group_id.is_empty():
			gids[txt.group_id] = true
	if gids.is_empty():
		return
	var s_set := {}
	for s in selected_strokes:
		s_set[s] = true
	for s in strokes:
		if not s.group_id.is_empty() and gids.has(s.group_id) and not s_set.has(s):
			selected_strokes.append(s)
			s_set[s] = true
	var i_set := {}
	for img in selected_images:
		i_set[img] = true
	for img in images:
		if not img.group_id.is_empty() and gids.has(img.group_id) and not i_set.has(img):
			selected_images.append(img)
			i_set[img] = true
	var t_set := {}
	for txt in selected_texts:
		t_set[txt] = true
	for txt in texts:
		if not txt.group_id.is_empty() and gids.has(txt.group_id) and not t_set.has(txt):
			selected_texts.append(txt)
			t_set[txt] = true


func _get_selection_group_state() -> Dictionary:
	var total := selected_strokes.size() + selected_images.size() + selected_texts.size()
	var any_grouped := false
	var single_gid := ""
	var all_same_group := (total > 0)
	var first := true
	for s in selected_strokes:
		if not s.group_id.is_empty():
			any_grouped = true
		if first:
			single_gid = s.group_id
			first = false
		elif s.group_id != single_gid:
			all_same_group = false
	for img in selected_images:
		if not img.group_id.is_empty():
			any_grouped = true
		if first:
			single_gid = img.group_id
			first = false
		elif img.group_id != single_gid:
			all_same_group = false
	for txt in selected_texts:
		if not txt.group_id.is_empty():
			any_grouped = true
		if first:
			single_gid = txt.group_id
			first = false
		elif txt.group_id != single_gid:
			all_same_group = false
	if single_gid.is_empty():
		all_same_group = false
	return {"total": total, "any_grouped": any_grouped, "all_same_group": all_same_group, "gid": single_gid}


func group_or_ungroup_selection() -> void:
	var st := _get_selection_group_state()
	var total: int = int(st["total"])
	if total == 0:
		return
	var do_ungroup: bool = bool(st["all_same_group"]) or (total == 1 and bool(st["any_grouped"]))
	if not do_ungroup and total < 2:
		return
	var new_gid := "" if do_ungroup else ("g_%d_%d" % [Time.get_ticks_usec(), randi() % 100000])
	var changes: Array = []
	for s in selected_strokes:
		if s.group_id != new_gid:
			changes.append({"obj": s, "old": s.group_id, "new": new_gid})
			s.group_id = new_gid
	for img in selected_images:
		if img.group_id != new_gid:
			changes.append({"obj": img, "old": img.group_id, "new": new_gid})
			img.group_id = new_gid
	for txt in selected_texts:
		if txt.group_id != new_gid:
			changes.append({"obj": txt, "old": txt.group_id, "new": new_gid})
			txt.group_id = new_gid
	if changes.is_empty():
		return
	undo_stack.append({"type": "group_objects", "changes": changes})
	redo_stack.clear()
	mark_content_dirty()
	_update_selection_menu()
	_refresh()


func _remap_cloned_group_ids(new_strokes: Array[Stroke], new_images: Array[NoteImage], new_texts: Array[NoteText]) -> void:
	var remap := {}
	for s in new_strokes:
		if not s.group_id.is_empty():
			if not remap.has(s.group_id):
				remap[s.group_id] = "g_%d_%d" % [Time.get_ticks_usec(), randi() % 100000]
			s.group_id = str(remap[s.group_id])
	for img in new_images:
		if not img.group_id.is_empty():
			if not remap.has(img.group_id):
				remap[img.group_id] = "g_%d_%d" % [Time.get_ticks_usec(), randi() % 100000]
			img.group_id = str(remap[img.group_id])
	for txt in new_texts:
		if not txt.group_id.is_empty():
			if not remap.has(txt.group_id):
				remap[txt.group_id] = "g_%d_%d" % [Time.get_ticks_usec(), randi() % 100000]
			txt.group_id = str(remap[txt.group_id])


func _recalculate_selection_bounds() -> void:
	# A box left over from an interrupted drag must not stand in for the new selection.
	if selection_drag_mode != 2:
		selection_live_box_world = Rect2()
	_expand_selection_for_groups()
	_update_selection_maps()
	if not _has_selection():
		selection_rect = Rect2()
		_update_selection_menu()
		tool_changed.emit()
		return
	_recompute_selection_rect_only()
	_update_selection_menu()
	tool_changed.emit()
	#_rebuild_selection_hull()


func _clear_selection() -> void:
	_end_selection_live_proxy()
	text_pick.clear()
	_hide_touch_context_menu()
	if _sel_color_popup_mode == "selection":
		_hide_sel_color_popup()
	_text_live_reflow_active = false
	selection_live_box_world = Rect2()
	var re_mask := _reattach_detached_selected_strokes()
	_selected_grid_line_axis = ""
	_selected_grid_line_idx = -1
	selected_strokes.clear()
	selected_images.clear()
	selected_texts.clear()
	#selection_hull_world.clear()
	_update_selection_maps()
	selection_rect = Rect2()
	_update_selection_menu()
	if re_mask != 0:
		_refresh_erase_mask(re_mask)
	else:
		overlay.queue_redraw()


func _delete_selection() -> void:
	var gs_del := _get_selected_grid()
	if gs_del != null and not _selected_grid_line_axis.is_empty() and _selected_grid_line_idx >= 0:
		_cache_selection_original_data()
		gs_del.ensure_explicit_grid_fracs()
		if _selected_grid_line_axis == "row" and _selected_grid_line_idx < gs_del.grid_row_fracs.size():
			gs_del.remove_grid_line_style_and_shift("row", _selected_grid_line_idx)
			gs_del.grid_row_fracs.remove_at(_selected_grid_line_idx)
			gs_del.grid_rows = maxi(1, gs_del.grid_row_fracs.size() + 1)
		elif _selected_grid_line_axis == "col" and _selected_grid_line_idx < gs_del.grid_col_fracs.size():
			gs_del.remove_grid_line_style_and_shift("col", _selected_grid_line_idx)
			gs_del.grid_col_fracs.remove_at(_selected_grid_line_idx)
			gs_del.grid_cols = maxi(1, gs_del.grid_col_fracs.size() + 1)
		gs_del.rebuild_shape_geometry(-1.0, true)
		_record_transform_undo()
		selection_orig_strokes_data.clear()
		selection_orig_images_data.clear()
		selection_orig_texts_data.clear()
		_selected_grid_line_axis = ""
		_selected_grid_line_idx = -1
		_invalidate_render_batches()
		mark_content_dirty()
		_update_selection_menu()
		_refresh()
		return
	var del_mask := 0
	for s in selected_strokes:
		del_mask |= _stroke_layer_mask(s)
	if not selected_images.is_empty():
		del_mask |= 1
	if not selected_texts.is_empty():
		del_mask |= 4
	var gone := selected_strokes.size() + selected_images.size() + selected_texts.size()
	var ops := _remove_items_as_ops(selected_strokes, selected_images, selected_texts)
	undo_stack.append({"type": "ops", "ops": ops})
	redo_stack.clear()
	items_deleted.emit(gone)
	_detached_selected_strokes.clear()
	_detached_selected_ink.clear()
	_detached_selected_mid_hl.clear()
	_clear_selection()
	_refresh_erase_mask(del_mask)
	tool_changed.emit()


# ---------------------------------------------------------------- Z-Order & Color
func bring_selection_to_top() -> void:
	if not _has_selection():
		return
	var old_order := draw_order.duplicate()
	var old_hl: Array = []
	var new_hl: Array = []

	var kept_order: Array = []
	var moved_order: Array = []
	for item in old_order:
		if selected_strokes_map.has(item) or selected_images_map.has(item) or selected_texts_map.has(item):
			moved_order.append(item)
		else:
			kept_order.append(item)
	kept_order.append_array(moved_order)
	draw_order = kept_order

	if not selected_strokes_map.is_empty():
		var kept_s: Array[Stroke] = []
		for s in strokes:
			if not selected_strokes_map.has(s):
				kept_s.append(s)
		for s in selected_strokes:
			kept_s.append(s)
		strokes = kept_s
	else:
		for s in selected_strokes:
			strokes.erase(s)
			strokes.append(s)
	for s in selected_strokes:
		if s.is_highlighter:
			old_hl.append({"stroke": s, "layer": s.hl_layer})
			s.hl_layer = mini(1, s.hl_layer + 1)
			new_hl.append({"stroke": s, "layer": s.hl_layer})
	if not selected_images_map.is_empty():
		var kept_i: Array[NoteImage] = []
		for img in images:
			if not selected_images_map.has(img):
				kept_i.append(img)
		for img in selected_images:
			kept_i.append(img)
		images = kept_i
	if not selected_texts_map.is_empty():
		var kept_t: Array[NoteText] = []
		for txt in texts:
			if not selected_texts_map.has(txt):
				kept_t.append(txt)
		for txt in selected_texts:
			kept_t.append(txt)
		texts = kept_t

	undo_stack.append({
		"type": "reorder",
		"old_order": old_order,
		"new_order": draw_order.duplicate(),
		"old_hl": old_hl,
		"new_hl": new_hl
	})
	redo_stack.clear()
	_invalidate_render_batches()
	_refresh()


func send_selection_to_bottom() -> void:
	if not _has_selection():
		return
	var old_order := draw_order.duplicate()
	var old_hl: Array = []
	var new_hl: Array = []

	var to_move: Array = []
	for item in old_order:
		if selected_strokes_map.has(item) or selected_images_map.has(item) or selected_texts_map.has(item):
			to_move.append(item)
	draw_order = to_move + draw_order.filter(func(it: Variant) -> bool:
		return not (selected_strokes_map.has(it) or selected_images_map.has(it) or selected_texts_map.has(it))
	)

	var min_hl_layer := -1 if not images.is_empty() else 0
	if not selected_strokes_map.is_empty():
		var front_s: Array[Stroke] = []
		for j in range(selected_strokes.size() - 1, -1, -1):
			front_s.append(selected_strokes[j])
		for s in strokes:
			if not selected_strokes_map.has(s):
				front_s.append(s)
		strokes = front_s
	else:
		for s in selected_strokes:
			strokes.erase(s)
			strokes.insert(0, s)
	for s in selected_strokes:
		if s.is_highlighter:
			old_hl.append({"stroke": s, "layer": s.hl_layer})
			s.hl_layer = maxi(min_hl_layer, s.hl_layer - 1)
			new_hl.append({"stroke": s, "layer": s.hl_layer})
	if not selected_images_map.is_empty():
		var front_i: Array[NoteImage] = []
		for j in range(selected_images.size() - 1, -1, -1):
			front_i.append(selected_images[j])
		for img in images:
			if not selected_images_map.has(img):
				front_i.append(img)
		images = front_i
	if not selected_texts_map.is_empty():
		var front_t: Array[NoteText] = []
		for j in range(selected_texts.size() - 1, -1, -1):
			front_t.append(selected_texts[j])
		for txt in texts:
			if not selected_texts_map.has(txt):
				front_t.append(txt)
		texts = front_t

	undo_stack.append({
		"type": "reorder",
		"old_order": old_order,
		"new_order": draw_order.duplicate(),
		"old_hl": old_hl,
		"new_hl": new_hl
	})
	redo_stack.clear()
	_invalidate_render_batches()
	_refresh()


func _has_selected_grid_line() -> bool:
	return _get_selected_grid() != null and not _selected_grid_line_axis.is_empty() and _selected_grid_line_idx >= 0


func _change_selected_strokes_color(new_col: Color, coalesce: bool = false) -> void:
	if _has_selected_grid_line():
		var gs := _get_selected_grid()
		_detach_selected_strokes_for_edit()
		var now_g := Time.get_ticks_msec()
		var can_coal_g: bool = (coalesce and not undo_stack.is_empty() and undo_stack[-1]["type"] == "transform" and now_g - _last_color_undo_msec < 800)
		if not can_coal_g:
			_cache_selection_original_data()
		gs.set_grid_line_color(_selected_grid_line_axis, _selected_grid_line_idx, new_col)
		gs.rebuild_shape_geometry(-1.0, true)
		if can_coal_g and undo_stack[-1].has("new_strokes") and (undo_stack[-1]["new_strokes"] as Array).size() == 1 and undo_stack[-1]["new_strokes"][0]["stroke"] == gs:
			undo_stack[-1]["new_strokes"][0]["grid_line_styles"] = gs.duplicate_grid_line_styles()
			mark_content_dirty()
		else:
			_record_transform_undo()
			selection_orig_strokes_data.clear()
			selection_orig_images_data.clear()
			selection_orig_texts_data.clear()
		_last_color_undo_msec = now_g
		redo_stack.clear()
		_sync_popup_color_swatches()
		_invalidate_render_batches()
		_refresh_selection_edit()
		return
	if selected_strokes.is_empty() and selected_texts.is_empty():
		return
	_detach_selected_strokes_for_edit()
	var now := Time.get_ticks_msec()
	var can_coalesce := false
	if coalesce and not undo_stack.is_empty() and undo_stack[-1]["type"] == "color_change" and now - _last_color_undo_msec < 800:
		var top: Dictionary = undo_stack[-1]
		var prev_sc: Array = top.get("old_colors", [])
		var prev_tc: Array = top.get("old_text_colors", [])
		if prev_sc.size() == selected_strokes.size() and prev_tc.size() == selected_texts.size():
			can_coalesce = true
			for i in range(selected_strokes.size()):
				if prev_sc[i]["stroke"] != selected_strokes[i]:
					can_coalesce = false
					break
			if can_coalesce:
				for i in range(selected_texts.size()):
					if prev_tc[i]["text"] != selected_texts[i]:
						can_coalesce = false
						break
	var old_colors: Array = []
	var old_text_colors: Array = []
	for s in selected_strokes:
		if not can_coalesce:
			old_colors.append({"stroke": s, "color": s.color})
		s.color = new_col
		if s.has_tones() or s.has_look():
			s._stale = true
	for txt in selected_texts:
		if not can_coalesce:
			old_text_colors.append({"text": txt, "color": txt.color, "runs": txt.clone_runs()})
		txt.color = new_col
		txt.apply_format_to_range(0, txt.text.length(), {"color": new_col})
	if can_coalesce:
		undo_stack[-1]["new_color"] = new_col
		mark_content_dirty()
	else:
		undo_stack.append({
			"type": "color_change",
			"old_colors": old_colors,
			"old_text_colors": old_text_colors,
			"new_color": new_col
		})
	_last_color_undo_msec = now
	redo_stack.clear()
	_sync_popup_color_swatches()
	_refresh_selection_edit()


func _change_selected_texts_size(new_size: float) -> void:
	if selected_texts.is_empty():
		return
	var clamped_size := clampf(new_size, 4.0, 400.0)
	var now := Time.get_ticks_msec()

	var coalesce: bool = (
		not undo_stack.is_empty()
		and undo_stack[-1]["type"] == "text_size_change"
		and undo_stack[-1]["texts"] == selected_texts
		and now - _last_text_size_undo_msec < 600
	)

	var old_sizes: Array = []
	if not coalesce:
		for txt in selected_texts:
			old_sizes.append({"text": txt, "size": txt.font_size, "runs": txt.clone_runs()})

	for txt in selected_texts:
		txt.apply_format_to_range(0, txt.text.length(), {"size": clamped_size})

	if coalesce:
		undo_stack[-1]["new_size"] = clamped_size
		mark_content_dirty()
	else:
		undo_stack.append({
			"type": "text_size_change",
			"texts": selected_texts.duplicate(),
			"old_sizes": old_sizes,
			"new_size": clamped_size
		})

	_last_text_size_undo_msec = now
	redo_stack.clear()
	_recalculate_selection_bounds()
	_refresh()

var _last_size_undo_msec := -10000

func _has_resizable_strokes_selected() -> bool:
	for s in selected_strokes:
		if not s.is_hull:
			return true
	return false


func _has_any_highlights_selected() -> bool:
	for s in selected_strokes:
		if s.is_highlighter:
			return true
	return false


func _has_non_highlight_strokes_selected() -> bool:
	for s in selected_strokes:
		if not s.is_highlighter and not s.is_hull:
			return true
	return false


func _get_selected_highlight_opacity() -> float:
	for s in selected_strokes:
		if s.is_highlighter:
			return s.opacity
	return highlighter_opacity


func _get_selected_stroke_size() -> float:
	if _has_selected_grid_line():
		return _get_selected_grid().get_grid_line_width(_selected_grid_line_axis, _selected_grid_line_idx)
	var skip_hl := _has_non_highlight_strokes_selected()
	for s in selected_strokes:
		if not s.is_hull and (not skip_hl or not s.is_highlighter):
			var wmax := 0.0
			for w in s.widths:
				wmax = maxf(wmax, w)
			if wmax > 0.01:
				return wmax
	return highlighter_size if _is_only_highlights_selected() else brush_size


func _change_selected_strokes_size(new_size: float) -> void:
	if _has_selected_grid_line():
		var gs := _get_selected_grid()
		_detach_selected_strokes_for_edit()
		var clamped_g := maxf(0.2, new_size)
		var now_gs := Time.get_ticks_msec()
		var can_coal_gs: bool = (not undo_stack.is_empty() and undo_stack[-1]["type"] == "transform" and now_gs - _last_size_undo_msec < 600 and undo_stack[-1].has("new_strokes") and (undo_stack[-1]["new_strokes"] as Array).size() == 1 and undo_stack[-1]["new_strokes"][0]["stroke"] == gs)
		if not can_coal_gs:
			_cache_selection_original_data()
		gs.set_grid_line_width(_selected_grid_line_axis, _selected_grid_line_idx, clamped_g)
		gs.rebuild_shape_geometry(-1.0, true)
		if can_coal_gs:
			undo_stack[-1]["new_strokes"][0]["grid_line_styles"] = gs.duplicate_grid_line_styles()
			mark_content_dirty()
		else:
			_record_transform_undo()
			selection_orig_strokes_data.clear()
			selection_orig_images_data.clear()
			selection_orig_texts_data.clear()
		_last_size_undo_msec = now_gs
		redo_stack.clear()
		_invalidate_render_batches()
		_refresh_selection_edit()
		return
	if not _has_resizable_strokes_selected():
		return
	_detach_selected_strokes_for_edit()
	var clamped_size := maxf(0.2, new_size)
	var now := Time.get_ticks_msec()
	var skip_hl := _has_non_highlight_strokes_selected()
	var targets: Array[Stroke] = []
	for s in selected_strokes:
		if not s.is_hull and (not skip_hl or not s.is_highlighter):
			targets.append(s)
	if targets.is_empty():
		return

	# Coalesce rapid slider drags / bracket key presses into one undo step
	var coalesce : bool = (
		not undo_stack.is_empty()
		and undo_stack[-1]["type"] == "size_change"
		and undo_stack[-1]["strokes"] == targets
		and now - _last_size_undo_msec < 600
	)

	var old_widths: Array = []
	if not coalesce:
		for s in targets:
			old_widths.append({"stroke": s, "widths": s.widths.duplicate()})

	var new_widths: Array = []
	for s in targets:
		var wmax := 0.0
		for w in s.widths:
			wmax = maxf(wmax, w)
		if wmax > 0.01:
			var scale := clamped_size / wmax
			for i in range(s.widths.size()):
				s.widths[i] = maxf(0.2, s.widths[i] * scale)
		else:
			for i in range(s.widths.size()):
				s.widths[i] = clamped_size

		if s.shape_type == "arrow" or s.shape_type == "coords":
			s.rebuild_shape_geometry(-1.0, false)
		else:
			s._recalculate_bounds()
			s._stale = true
		new_widths.append({"stroke": s, "widths": s.widths.duplicate()})

	if coalesce:
		undo_stack[-1]["new_widths"] = new_widths
		mark_content_dirty()
	else:
		undo_stack.append({
			"type": "size_change",
			"strokes": targets.duplicate(),
			"old_widths": old_widths,
			"new_widths": new_widths
		})

	_last_size_undo_msec = now
	redo_stack.clear()
	_recompute_selection_rect_only()
	_refresh_selection_edit()
	

# ---------------------------------------------------------------- Drag Duplicate

func _start_drag_duplicate(start_global_pos: Vector2 = Vector2.INF) -> void:
	if not _has_selection():
		return

	_ensure_render_batches()
	var re_mask := _reattach_detached_selected_strokes()
	if re_mask != 0:
		_refresh_erase_mask(re_mask)
	var new_strokes: Array[Stroke] = []
	for s in selected_strokes:
		var cloned := _clone_stroke(s)
		strokes.append(cloned)
		draw_order.append(cloned)
		new_strokes.append(cloned)
		_detached_selected_strokes[cloned] = null
		if not cloned.is_highlighter:
			_detached_selected_ink.append(cloned)
		elif cloned.hl_layer < 0:
			_bg_hl_strokes.append(cloned)
		elif cloned.hl_layer > 0:
			_top_hl_strokes.append(cloned)
		else:
			_detached_selected_mid_hl.append(cloned)

	var new_images: Array[NoteImage] = []
	for img in selected_images:
		var cloned := _clone_image(img)
		images.append(cloned)
		draw_order.append(cloned)
		_ordered_images.append(cloned)
		_img_lists_stale = true
		new_images.append(cloned)

	var new_texts: Array[NoteText] = []
	for txt in selected_texts:
		var cloned := _clone_text(txt)
		texts.append(cloned)
		draw_order.append(cloned)
		_add_entry(cloned)
		new_texts.append(cloned)

	_remap_cloned_group_ids(new_strokes, new_images, new_texts)
	if not _batches_dirty:
		_cached_draw_order_size = draw_order.size()
		_cached_images_size = images.size()
	selected_strokes = new_strokes
	selected_images = new_images
	selected_texts = new_texts
	_update_selection_maps()

	drag_duplicate_active = true
	selection_drag_mode = 1
	var local_p := from_global(start_global_pos) if start_global_pos != Vector2.INF else to_view(get_local_mouse_position())
	var wp := to_world(local_p)
	selection_drag_start = wp
	selection_initial_rect = selection_rect
	selection_move_offset = Vector2.ZERO
	selection_transform = Transform2D.IDENTITY
	_update_selection_menu()
	_refresh_selection_edit()


func _extract_selection_payload(touch_idx: int) -> Dictionary:
	# Bulk-remove selected items with set filtering. Per-item Array.erase() on huge
	# notes/selections is O(selection * note_size) and becomes noticeably janky.
	var sel_strokes_set: Dictionary = {}
	for s in selected_strokes:
		sel_strokes_set[s] = true
	var sel_images_set: Dictionary = {}
	for img in selected_images:
		sel_images_set[img] = true
	var sel_texts_set: Dictionary = {}
	for txt in selected_texts:
		sel_texts_set[txt] = true

	var has_offset := selection_move_offset != Vector2.ZERO
	var out_strokes: Array[Stroke] = []
	for s in selected_strokes:
		if has_offset:
			s.translate(selection_move_offset)
		_detached_selected_strokes.erase(s)
		_erase_dynamic_strokes.erase(s)
		out_strokes.append(s)
	var out_images: Array[NoteImage] = []
	for img in selected_images:
		if has_offset:
			img.translate(selection_move_offset)
		_pending_localize_src_dirs.erase(img)
		out_images.append(img)
	var out_texts: Array[NoteText] = []
	for txt in selected_texts:
		if has_offset:
			txt.translate(selection_move_offset)
		out_texts.append(txt)

	if not sel_strokes_set.is_empty():
		var kept_strokes: Array[Stroke] = []
		for s in strokes:
			if not sel_strokes_set.has(s):
				kept_strokes.append(s)
		strokes = kept_strokes
		var kept_ink: Array[Stroke] = []
		for s in _detached_selected_ink:
			if not sel_strokes_set.has(s):
				kept_ink.append(s)
		_detached_selected_ink = kept_ink
		var kept_mid: Array[Stroke] = []
		for s in _detached_selected_mid_hl:
			if not sel_strokes_set.has(s):
				kept_mid.append(s)
		_detached_selected_mid_hl = kept_mid
		var kept_ed_ink: Array[Stroke] = []
		for s in _erase_dynamic_ink:
			if not sel_strokes_set.has(s):
				kept_ed_ink.append(s)
		_erase_dynamic_ink = kept_ed_ink
		var kept_ed_mid: Array[Stroke] = []
		for s in _erase_dynamic_mid_hl:
			if not sel_strokes_set.has(s):
				kept_ed_mid.append(s)
		_erase_dynamic_mid_hl = kept_ed_mid
		var kept_bg: Array[Stroke] = []
		for s in _bg_hl_strokes:
			if not sel_strokes_set.has(s):
				kept_bg.append(s)
		_bg_hl_strokes = kept_bg
		var kept_top: Array[Stroke] = []
		for s in _top_hl_strokes:
			if not sel_strokes_set.has(s):
				kept_top.append(s)
		_top_hl_strokes = kept_top

	if not sel_images_set.is_empty():
		var kept_imgs: Array[NoteImage] = []
		for img in images:
			if not sel_images_set.has(img):
				kept_imgs.append(img)
		images = kept_imgs
		var kept_ord_imgs: Array[NoteImage] = []
		for img in _ordered_images:
			if not sel_images_set.has(img):
				kept_ord_imgs.append(img)
		_ordered_images = kept_ord_imgs
		_img_lists_stale = true
		var kept_pending_imgs: Array[NoteImage] = []
		for img in _pending_localize_images:
			if not sel_images_set.has(img):
				kept_pending_imgs.append(img)
		_pending_localize_images = kept_pending_imgs

	if not sel_texts_set.is_empty():
		var kept_texts: Array[NoteText] = []
		for txt in texts:
			if not sel_texts_set.has(txt):
				kept_texts.append(txt)
		texts = kept_texts
		for txt in sel_texts_set:
			_drop_entry(txt)

	if not sel_strokes_set.is_empty() or not sel_images_set.is_empty() or not sel_texts_set.is_empty():
		var kept_order: Array = []
		for item in draw_order:
			if item is Stroke:
				if not sel_strokes_set.has(item):
					kept_order.append(item)
			elif item is NoteImage:
				if not sel_images_set.has(item):
					kept_order.append(item)
			elif item is NoteText:
				if not sel_texts_set.has(item):
					kept_order.append(item)
			else:
				kept_order.append(item)
		draw_order = kept_order

	var payload_rect := selection_rect
	drag_duplicate_active = false
	_drag_dup_touch_index = -1
	selection_drag_mode = 0
	selection_drag_handle = -1
	touch_drag_selection = false
	touch_drag_handle = -1
	_stylus_touch_idx = -1
	_stylus_erase_pending = false
	_finger_drawing = false
	_finger_draw_touch_idx = -1
	active_touches.clear()
	touch_last_seen.clear()
	selection_transform = Transform2D.IDENTITY
	selection_move_offset = Vector2.ZERO
	selection_orig_strokes_data.clear()
	selection_orig_images_data.clear()
	selection_orig_texts_data.clear()
	_end_selection_live_proxy()
	_clear_selection()
	_refresh_selection_edit()
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_flat_invalidate()
		_queue_base_layers_redraw()
	if ink_viewport != null:
		ink_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_flat_invalidate()
		_ask_ink()
	_refresh_highlighters()
	overlay.queue_redraw()
	_update_selection_menu()
	return {
		"strokes": out_strokes,
		"images": out_images,
		"texts": out_texts,
		"rect": payload_rect,
		"source": _note_key(),
		"source_base_dir": _get_note_base_dir(),
		"source_zoom": zoom,
		"touch_index": touch_idx
	}


func detach_drag_duplicate_payload() -> Dictionary:
	return _extract_selection_payload(_drag_dup_touch_index)


func _snapshot_erase_indices(items: Array, master: Array, clone_fn: Callable) -> Array:
	var indexed: Array = []
	if items.is_empty() or master.is_empty():
		return indexed
	var pos_map: Dictionary = {}
	for mi in range(master.size()):
		pos_map[master[mi]] = mi
	for it in items:
		var idx: int = int(pos_map.get(it, -1))
		if idx != -1:
			indexed.append([idx, clone_fn.call(it)])
	indexed.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	for k in range(indexed.size()):
		indexed[k][0] = int(indexed[k][0]) - k
	return indexed


func detach_drag_move_payload(touch_idx: int = -1) -> Dictionary:
	if not _has_selection():
		return {}
	_ensure_render_batches()
	_detach_selected_strokes_for_edit()
	var erased_strokes := _snapshot_erase_indices(selected_strokes, strokes, _clone_stroke)
	var erased_imgs := _snapshot_erase_indices(selected_images, images, _clone_image)
	var erased_texts := _snapshot_erase_indices(selected_texts, texts, _clone_text)
	undo_stack.append({
		"type": "lasso_erase",
		"strokes": erased_strokes,
		"images": erased_imgs,
		"texts": erased_texts
	})
	redo_stack.clear()
	return _extract_selection_payload(touch_idx)


func accept_drag_duplicate_payload(payload: Dictionary, global_pos: Vector2) -> void:
	_ensure_render_batches()
	var re_mask := _reattach_detached_selected_strokes()
	if re_mask != 0:
		_refresh_erase_mask(re_mask)
	var wp := to_world(from_global(global_pos))
	var payload_rect: Rect2 = payload.get("rect", Rect2())
	var delta := wp - payload_rect.get_center()
	var cross_note: bool = str(payload.get("source", "")) != _note_key()
	var src_zoom := float(payload.get("source_zoom", zoom))
	var scale_ratio := clampf(src_zoom / maxf(0.001, zoom), 0.02, 50.0)
	var do_scale := cross_note and not is_equal_approx(scale_ratio, 1.0)
	var scale_vec := Vector2(scale_ratio, scale_ratio)

	var new_strokes: Array[Stroke] = []
	for s: Stroke in payload.get("strokes", []):
		if delta != Vector2.ZERO:
			s.translate(delta)
		if do_scale:
			s.scale_around(wp, scale_vec)
			s.ensure_mesh()
		strokes.append(s)
		draw_order.append(s)
		new_strokes.append(s)
		_detached_selected_strokes[s] = null
		if not s.is_highlighter:
			_detached_selected_ink.append(s)
		elif s.hl_layer < 0:
			_bg_hl_strokes.append(s)
		elif s.hl_layer > 0:
			_top_hl_strokes.append(s)
		else:
			_detached_selected_mid_hl.append(s)

	var src_base_dir := str(payload.get("source_base_dir", ""))
	var new_images: Array[NoteImage] = []
	for img: NoteImage in payload.get("images", []):
		if cross_note:
			if not _pending_localize_images.has(img):
				_pending_localize_images.append(img)
			if src_base_dir != "":
				_pending_localize_src_dirs[img] = src_base_dir
		if delta != Vector2.ZERO:
			img.translate(delta)
		if do_scale:
			img.scale_around(wp, scale_vec)
		images.append(img)
		draw_order.append(img)
		_ordered_images.append(img)
		_img_lists_stale = true
		new_images.append(img)

	var new_texts: Array[NoteText] = []
	for txt: NoteText in payload.get("texts", []):
		if delta != Vector2.ZERO:
			txt.translate(delta)
		if do_scale:
			txt.scale_around(wp, scale_vec)
		texts.append(txt)
		draw_order.append(txt)
		_add_entry(txt)
		new_texts.append(txt)

	_remap_cloned_group_ids(new_strokes, new_images, new_texts)
	if not _batches_dirty:
		_cached_draw_order_size = draw_order.size()
		_cached_images_size = images.size()
	selected_strokes = new_strokes
	selected_images = new_images
	selected_texts = new_texts
	current_tool = Tool.LASSO_SELECT
	_update_selection_maps()
	_recalculate_selection_bounds()

	drag_duplicate_active = true
	_drag_dup_touch_index = int(payload.get("touch_index", -1))
	selection_drag_mode = 1
	selection_drag_start = wp
	selection_initial_rect = selection_rect
	selection_move_offset = Vector2.ZERO
	selection_transform = Transform2D.IDENTITY
	_update_selection_menu()
	_refresh_selection_edit()


func _finish_drag_duplicate() -> void:
	if not drag_duplicate_active:
		return
	drag_duplicate_active = false
	_drag_dup_touch_index = -1

	if selection_transform != Transform2D.IDENTITY:
		_commit_selection_transform()

	if not _pending_localize_images.is_empty():
		call_deferred("_flush_pending_localize_images")

	undo_stack.append({
		"type": "paste_selection",
		"strokes": selected_strokes.duplicate(),
		"images": selected_images.duplicate(),
		"texts": selected_texts.duplicate()
	})
	redo_stack.clear()

	selection_drag_mode = 0
	selection_drag_handle = -1
	selection_orig_strokes_data.clear()
	selection_orig_images_data.clear()
	selection_orig_texts_data.clear()

	_end_selection_live_proxy()
	_update_selection_menu()
	_refresh_selection_edit()


# ---------------------------------------------------------------- Copy, Paste, Duplicate
func cycle_grid_type() -> void:
	grid_type = ((int(grid_type) + 1) % GridType.size()) as GridType
	_refresh()
	tool_changed.emit()
	
func _clone_stroke(s: Stroke) -> Stroke:
	var cloned := Stroke.new()
	cloned.color = s.color
	cloned.opacity = s.opacity
	cloned.hl_layer = s.hl_layer
	cloned.is_highlighter = s.is_highlighter
	cloned.is_hull = s.is_hull
	cloned.is_dashed = s.is_dashed
	cloned.dash_scale = s.dash_scale
	cloned.gap_scale = s.gap_scale
	cloned.fill_alpha = s.fill_alpha
	cloned.shape_type = s.shape_type
	cloned.shape_center = s.shape_center
	cloned.shape_half_size = s.shape_half_size
	cloned.shape_rotation = s.shape_rotation
	cloned.shape_corner_radius = s.shape_corner_radius
	cloned.arrow_head_scale = s.arrow_head_scale
	cloned.arrow_head_style = s.arrow_head_style
	cloned.shape_control_points = s.shape_control_points.duplicate()
	cloned.curve_closed = s.curve_closed
	cloned.curve_corner_flags = s.curve_corner_flags.duplicate()
	cloned.coord_axes_mode = s.coord_axes_mode
	cloned.coord_arrows = s.coord_arrows
	cloned.coord_ticks = s.coord_ticks
	cloned.coord_grid = s.coord_grid
	cloned.coord_tick_step = s.coord_tick_step
	cloned.coord_origin_frac = s.coord_origin_frac
	cloned.grid_rows = s.grid_rows
	cloned.grid_cols = s.grid_cols
	cloned.grid_row_fracs = s.grid_row_fracs.duplicate()
	cloned.grid_col_fracs = s.grid_col_fracs.duplicate()
	cloned.grid_line_styles = s.duplicate_grid_line_styles()
	cloned.group_id = s.group_id
	cloned.layer_id = s.layer_id
	cloned.points = s.points.duplicate()
	cloned.widths = s.widths.duplicate()
	cloned.copy_tones_from(s)
	cloned.copy_look_from(s)
	if not s._stale and not s._dirty and not s.cached_tris.is_empty() and s.cached_extra_color_tris.is_empty():
		# Reuse the source's triangulation; copy packed arrays so transforms on the clone
		# cannot mutate the original stroke's cached geometry (packed arrays alias on assign).
		cloned.cached_tris = s.cached_tris.duplicate()
		cloned.cached_fill_tris = s.cached_fill_tris.duplicate()
		cloned.bounds = s.bounds
		cloned.ensure_mesh()
	else:
		cloned.finalize()
	return cloned


func toggle_selected_dashed() -> void:
	if selected_strokes.is_empty():
		return
	_detach_selected_strokes_for_edit()
	var targets: Array[Stroke] = []
	for s in selected_strokes:
		if not s.is_hull:
			targets.append(s)
	if targets.is_empty():
		return
	var next_val := not targets[0].is_dashed
	var old_states: Array = []
	for s in targets:
		old_states.append({"stroke": s, "dashed": s.is_dashed})
		s.is_dashed = next_val
		s._stale = true
	undo_stack.append({
		"type": "dash_change",
		"old_states": old_states,
		"new_dashed": next_val
	})
	redo_stack.clear()
	_refresh_selection_edit()
	tool_changed.emit()
	
	

func _is_only_highlights_selected() -> bool:
	if not selected_images.is_empty() or not selected_texts.is_empty() or selected_strokes.is_empty():
		return false
	for s in selected_strokes:
		if not s.is_highlighter:
			return false
	return true


func _change_selected_highlights_opacity(new_op: float) -> void:
	var hl_targets: Array[Stroke] = []
	for s in selected_strokes:
		if s.is_highlighter:
			hl_targets.append(s)
	if hl_targets.is_empty():
		return
	_detach_selected_strokes_for_edit()
	var clamped := clampf(new_op, 0.05, 1.0)
	var now := Time.get_ticks_msec()

	var coalesce: bool = (
		not undo_stack.is_empty()
		and undo_stack[-1]["type"] == "opacity_change"
		and undo_stack[-1]["strokes"] == hl_targets
		and now - _last_opacity_undo_msec < 600
	)

	var old_ops: Array = []
	if not coalesce:
		for s in hl_targets:
			old_ops.append({"stroke": s, "opacity": s.opacity})

	for s in hl_targets:
		s.opacity = clamped

	if coalesce:
		undo_stack[-1]["new_opacity"] = clamped
		mark_content_dirty()
	else:
		undo_stack.append({
			"type": "opacity_change",
			"strokes": hl_targets.duplicate(),
			"old_ops": old_ops,
			"new_opacity": clamped
		})

	_last_opacity_undo_msec = now
	redo_stack.clear()
	_refresh_selection_edit()


func _has_arrows_selected() -> bool:
	for s in selected_strokes:
		if s.shape_type == "arrow":
			return true
	return false


var btn_arrow_both: Button
var btn_arrow_bent: Button


func _menu_btn(icon: String, tip: String, what: Callable) -> Button:
	var b := Button.new()
	UiIcons.apply_button_icon(b, icon, 18.0)
	b.custom_minimum_size = MENU_BTN
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	if what.is_valid():
		b.pressed.connect(what)
	return b


func _arrow_is_bent() -> bool:
	return selected_strokes.any(func(s: Stroke) -> bool: return s.shape_type == "arrow" and s.shape_control_points.size() >= 3)


func _get_selected_arrow_head_scale() -> float:
	for s in selected_strokes:
		if s.shape_type == "arrow":
			return s.arrow_head_scale
	return arrow_head_scale


func _get_selected_arrow_head_style() -> int:
	for s in selected_strokes:
		if s.shape_type == "arrow":
			return s.arrow_head_style
	return arrow_head_style & 7


# `bend`: 1 makes them curved, 0 straight, -1 leaves them. Styles go without the bit for both ends.
func _change_selected_arrows_head(new_scale: float, new_style: int, both := -1, bend := -1) -> void:
	var targets: Array[Stroke] = []
	for s in selected_strokes:
		if s.shape_type == "arrow":
			targets.append(s)
	if targets.is_empty():
		return
	_detach_selected_strokes_for_edit()
	var now := Time.get_ticks_msec()
	var coalesce: bool = (
		not undo_stack.is_empty()
		and undo_stack[-1]["type"] == "arrow_head_change"
		and undo_stack[-1]["strokes"] == targets
		and now - _last_arrow_undo_msec < 600
	)
	var old_states: Array = []
	if not coalesce:
		for s in targets:
			old_states.append({"stroke": s, "scale": s.arrow_head_scale, "style": s.arrow_head_style, "cps": s.shape_control_points.duplicate()})
	var new_states: Array = []
	for s in targets:
		if new_scale > 0.0:
			s.arrow_head_scale = clampf(new_scale, 0.35, 3.0)
		if new_style >= 0:
			s.arrow_head_style = clampi(new_style, 0, 3) | (s.arrow_head_style & 4)
		if both >= 0:
			s.arrow_head_style = s.arrow_head_style & 3 | both * 4
		var ends := s.shape_control_points
		if bend == 0:
			s.shape_control_points = PackedVector2Array([ends[0], ends[1]])
		elif bend == 1 and ends.size() == 2:
			s.shape_control_points = PackedVector2Array([ends[0], ends[1], (ends[0] + ends[1]) * 0.5 + (ends[1] - ends[0]).orthogonal() * 0.2])
		s.rebuild_shape_geometry(-1.0, false)
		new_states.append({"stroke": s, "scale": s.arrow_head_scale, "style": s.arrow_head_style, "cps": s.shape_control_points.duplicate()})
	if coalesce:
		undo_stack[-1]["new_states"] = new_states
		mark_content_dirty()
	else:
		undo_stack.append({
			"type": "arrow_head_change",
			"strokes": targets.duplicate(),
			"old_states": old_states,
			"new_states": new_states
		})
	_last_arrow_undo_msec = now
	redo_stack.clear()
	_recalculate_selection_bounds()
	_refresh_selection_edit()


func _has_coords_selected() -> bool:
	for s in selected_strokes:
		if s.shape_type == "coords":
			return true
	return false


func _get_selected_coords() -> Stroke:
	for s in selected_strokes:
		if s.shape_type == "coords":
			return s
	return null


func _change_selected_coords(patch: Dictionary) -> void:
	var targets: Array[Stroke] = []
	for s in selected_strokes:
		if s.shape_type == "coords":
			targets.append(s)
	if targets.is_empty():
		return
	_detach_selected_strokes_for_edit()
	var now := Time.get_ticks_msec()
	var coalesce: bool = (
		patch.size() == 1
		and patch.has("tick_step")
		and not undo_stack.is_empty()
		and undo_stack[-1]["type"] == "coords_change"
		and undo_stack[-1]["strokes"] == targets
		and now - _last_coords_undo_msec < 600
	)
	var old_states: Array = []
	if not coalesce:
		for s in targets:
			old_states.append({
				"stroke": s,
				"axes_mode": s.coord_axes_mode,
				"arrows": s.coord_arrows,
				"ticks": s.coord_ticks,
				"grid": s.coord_grid,
				"tick_step": s.coord_tick_step,
				"origin_frac": s.coord_origin_frac
			})
	var new_states: Array = []
	for s in targets:
		if patch.has("axes_mode"):
			var nm := clampi(int(patch["axes_mode"]), 0, 3)
			s.coord_axes_mode = nm
			s.coord_origin_frac = Stroke.default_coord_origin_frac(nm)
		if patch.has("arrows"):
			s.coord_arrows = clampi(int(patch["arrows"]), 0, 2)
		if patch.has("ticks"):
			s.coord_ticks = bool(patch["ticks"])
		if patch.has("grid"):
			s.coord_grid = bool(patch["grid"])
		if patch.has("tick_step"):
			s.coord_tick_step = clampf(float(patch["tick_step"]), 8.0, 200.0)
		s.rebuild_shape_geometry(-1.0, false)
		new_states.append({
			"stroke": s,
			"axes_mode": s.coord_axes_mode,
			"arrows": s.coord_arrows,
			"ticks": s.coord_ticks,
			"grid": s.coord_grid,
			"tick_step": s.coord_tick_step,
			"origin_frac": s.coord_origin_frac
		})
	if coalesce:
		undo_stack[-1]["new_states"] = new_states
		mark_content_dirty()
	else:
		undo_stack.append({
			"type": "coords_change",
			"strokes": targets.duplicate(),
			"old_states": old_states,
			"new_states": new_states
		})
	_last_coords_undo_msec = now
	redo_stack.clear()
	_recalculate_selection_bounds()
	_refresh_selection_edit()


func _has_filled_strokes_selected() -> bool:
	for s in selected_strokes:
		if not s.is_highlighter and not s.is_hull and s.fill_alpha > 0.001 and s.shape_type != "line" and s.shape_type != "coords":
			return true
	return false


func _get_selected_fill_opacity() -> float:
	for s in selected_strokes:
		if not s.is_highlighter and not s.is_hull and s.fill_alpha > 0.001 and s.shape_type != "line":
			return s.fill_alpha
	return fill_opacity


func _change_selected_fill_opacity(new_op: float) -> void:
	var targets: Array[Stroke] = []
	for s in selected_strokes:
		if not s.is_highlighter and not s.is_hull and s.fill_alpha > 0.001 and s.shape_type != "line":
			targets.append(s)
	if targets.is_empty():
		return
	_detach_selected_strokes_for_edit()
	var clamped := clampf(new_op, 0.05, 1.0)
	var now := Time.get_ticks_msec()
	var coalesce: bool = (
		not undo_stack.is_empty()
		and undo_stack[-1]["type"] == "fill_opacity_change"
		and undo_stack[-1]["strokes"] == targets
		and now - _last_fill_op_undo_msec < 600
	)
	var old_ops: Array = []
	if not coalesce:
		for s in targets:
			old_ops.append({"stroke": s, "fill_alpha": s.fill_alpha})
	for s in targets:
		s.fill_alpha = clamped
		s._stale = true
	if coalesce:
		undo_stack[-1]["new_fill_alpha"] = clamped
		mark_content_dirty()
	else:
		undo_stack.append({
			"type": "fill_opacity_change",
			"strokes": targets.duplicate(),
			"old_ops": old_ops,
			"new_fill_alpha": clamped
		})
	_last_fill_op_undo_msec = now
	redo_stack.clear()
	_refresh_selection_edit()


func _has_corner_radius_shapes_selected() -> bool:
	for s in selected_strokes:
		if s.shape_type == "rect" or s.shape_type == "triangle":
			return true
	return false


func _get_selected_corner_radius() -> float:
	for s in selected_strokes:
		if s.shape_type == "rect" or s.shape_type == "triangle":
			return s.shape_corner_radius
	return shape_corner_radius


func _get_selected_max_corner_radius() -> float:
	var max_r := 0.0
	for s in selected_strokes:
		if s.shape_type == "rect" or s.shape_type == "triangle":
			max_r = maxf(max_r, s.get_max_corner_radius())
	if max_r <= 0.0:
		return 48.0
	return clampf(ceilf(max_r), 12.0, 2000.0)


func _change_selected_corner_radius(new_r: float) -> void:
	var targets: Array[Stroke] = []
	for s in selected_strokes:
		if s.shape_type == "rect" or s.shape_type == "triangle":
			targets.append(s)
	if targets.is_empty():
		return
	_detach_selected_strokes_for_edit()
	var max_cr := maxf(48.0, _get_selected_max_corner_radius())
	var clamped := clampf(new_r, 0.0, max_cr)
	var now := Time.get_ticks_msec()
	var coalesce: bool = (
		not undo_stack.is_empty()
		and undo_stack[-1]["type"] == "corner_radius_change"
		and undo_stack[-1]["strokes"] == targets
		and now - _last_corner_radius_undo_msec < 600
	)
	var old_radii: Array = []
	if not coalesce:
		for s in targets:
			old_radii.append({"stroke": s, "radius": s.shape_corner_radius})
	for s in targets:
		s.shape_corner_radius = clamped
		s.rebuild_shape_geometry(-1.0, false)
	if coalesce:
		undo_stack[-1]["new_radius"] = clamped
		mark_content_dirty()
	else:
		undo_stack.append({
			"type": "corner_radius_change",
			"strokes": targets.duplicate(),
			"old_radii": old_radii,
			"new_radius": clamped
		})
	_last_corner_radius_undo_msec = now
	redo_stack.clear()
	_recalculate_selection_bounds()
	_refresh_selection_edit()
	
func _clone_image(img: NoteImage) -> NoteImage:
	var cloned := NoteImage.new()
	cloned.texture = img.texture
	cloned.rel_path = img.rel_path
	cloned.is_pdf_page = img.is_pdf_page
	cloned.pdf_doc_id = img.pdf_doc_id
	cloned.pdf_page_index = img.pdf_page_index
	cloned.pdf_base_size = img.pdf_base_size
	cloned.pdf_thumb = img.pdf_thumb
	cloned.pdf_global_path = img.pdf_global_path
	cloned.pdf_turn = img.pdf_turn
	cloned._pdf_file = img._pdf_file
	cloned.pdf_tex_scale = img.pdf_tex_scale
	cloned.dark_thumb = img.dark_thumb
	cloned.dark_tex = img.dark_tex
	cloned.dark_scale = img.dark_scale
	cloned.dark_stamp = img.dark_stamp
	cloned.rect = img.rect
	cloned.rotation = img.rotation
	cloned.group_id = img.group_id
	cloned.layer_id = img.layer_id
	cloned.dark_look = img.dark_look
	cloned.crop = img.crop
	cloned.snap = img.snap
	cloned.night_look = img.night_look
	cloned.night = img.night
	return cloned

func _clone_text(txt: NoteText) -> NoteText:
	var cloned := NoteText.new()
	cloned.position = txt.position
	cloned.font_size = txt.font_size
	cloned.color = txt.color
	cloned.font_id = txt.font_id
	cloned.rotation = txt.rotation
	cloned.max_width = txt.max_width
	cloned.group_id = txt.group_id
	cloned.layer_id = txt.layer_id
	cloned.fine = txt.fine
	cloned.set_runs(txt.clone_runs())
	return cloned


func _note_key() -> String:
	return current_notebook + "/" + current_note
	
func copy_selection() -> void:
	if not _has_selection():
		return

	var copied_strokes: Array[Stroke] = []
	for s in selected_strokes:
		copied_strokes.append(_clone_stroke(s))

	var copied_images: Array[NoteImage] = []
	for img in selected_images:
		copied_images.append(_clone_image(img))

	var copied_texts: Array[NoteText] = []
	for txt in selected_texts:
		copied_texts.append(_clone_text(txt))

	selection_clipboard = {
		"strokes": copied_strokes,
		"images": copied_images,
		"texts": copied_texts,
		"rect": selection_rect,
		"paste_count": 0,
		"source": _note_key()
	}

## Writes an image's pixels into THIS note's assets as WebP and makes it a plain image item
func _wait_bg_save_tasks() -> void:
	_finish_snaps()
	if _bg_save_tasks.is_empty():
		return
	for tid in _bg_save_tasks:
		WorkerThreadPool.wait_for_task_completion(tid)
	_bg_save_tasks.clear()


func _flush_pending_localize_images() -> void:
	for bi in range(_bg_save_tasks.size() - 1, -1, -1):
		var tid := _bg_save_tasks[bi]
		if WorkerThreadPool.is_task_completed(tid):
			WorkerThreadPool.wait_for_task_completion(tid)
			_bg_save_tasks.remove_at(bi)
	if _pending_localize_images.is_empty():
		return
	var pending := _pending_localize_images.duplicate()
	var src_dirs := _pending_localize_src_dirs.duplicate()
	_pending_localize_images.clear()
	_pending_localize_src_dirs.clear()
	for img in pending:
		if images.has(img):
			_localize_image(img, str(src_dirs.get(img, "")))


func _localize_image(item: NoteImage, source_base_dir: String = "") -> void:
	if not item.is_pdf_page and item.rel_path != "" and source_base_dir != "":
		var src_abs := source_base_dir.path_join(item.rel_path)
		if FileAccess.file_exists(src_abs):
			var assets_dir := _get_note_assets_dir()
			if not DirAccess.dir_exists_absolute(assets_dir):
				DirAccess.make_dir_recursive_absolute(assets_dir)
			var ext := item.rel_path.get_extension().to_lower()
			if ext.is_empty():
				ext = "webp"
			var fname := "paste_%d_%d.%s" % [Time.get_ticks_msec(), randi() % 100000, ext]
			if DirAccess.copy_absolute(src_abs, assets_dir + "/" + fname) == OK:
				item.rel_path = _get_note_assets_rel_dir() + "/" + fname
				if item.night_look != 0:
					DirAccess.copy_absolute(NoteImage.night_path(src_abs), NoteImage.night_path(assets_dir + "/" + fname))
				return

	item.night = null
	item.night_look = 0
	var image: Image = null
	if item.is_pdf_page:
		if item.has_light() and (item.dark_scale <= item.pdf_tex_scale or item.pdf_global_path == ""):
			image = item.texture.get_image()
		elif item.pdf_global_path != "":
			var scale := 2.0
			var base := item.pdf_base_size
			if base.x > 0.0:
				scale = minf(1700.0 / base.x,
					float(PDFImporter.MAX_TEX_SIDE) / maxf(base.x, base.y))
			image = PDFImporter.render_page(item.pdf_global_path, item.pdf_page_index, scale)
	elif item.texture != null:
		image = item.texture.get_image()

	if image == null or image.is_empty():
		return

	var assets_dir := _get_note_assets_dir()
	if not DirAccess.dir_exists_absolute(assets_dir):
		DirAccess.make_dir_recursive_absolute(assets_dir)

	var fname := "paste_%d_%d.webp" % [Time.get_ticks_msec(), randi() % 100000]
	var dst_abs := assets_dir + "/" + fname
	if not item.has_light() or item.is_pdf_page and item.dark_scale > item.pdf_tex_scale:
		item.texture = NoteImage.make_mipmapped_texture(image)
	item.clear_dark()
	item.crop = Rect2(0, 0, 1, 1)
	item.snap = Rect2()
	item.rel_path = _get_note_assets_rel_dir() + "/" + fname
	item.is_pdf_page = false
	item.pdf_thumb = null
	item.pdf_global_path = ""
	item.pdf_turn = 0
	item._pdf_file = ""
	item.pdf_base_size = Vector2.ZERO
	item.pdf_tex_scale = 0.0
	_img_lists_stale = true

	var img_copy := image
	var tid := WorkerThreadPool.add_task(func(): img_copy.save_webp(dst_abs, false, 0.9))
	_bg_save_tasks.append(tid)

func cut_selection() -> void:
	if not _has_selection():
		return
	copy_selection()
	_delete_selection()


func paste(override_world_center: Variant = null) -> void:
	if not selection_clipboard.is_empty():
		paste_selection(override_world_center)
	else:
		paste_clipboard_image(override_world_center)


func paste_selection(override_world_center: Variant = null) -> void:
	if selection_clipboard.is_empty():
		return

	var cross_note: bool = selection_clipboard.get("source", "") != _note_key()
	if str(selection_clipboard.get("last_dest", "")) != _note_key():
		selection_clipboard["paste_count"] = 0
		selection_clipboard["last_dest"] = _note_key()

	selection_clipboard["paste_count"] += 1
	var paste_count: int = selection_clipboard["paste_count"]
	var orig_rect: Rect2 = selection_clipboard["rect"]
	var orig_center: Vector2 = orig_rect.get_center()

	var target_center: Vector2
	if override_world_center != null and override_world_center is Vector2:
		target_center = override_world_center
	elif cross_note:
		var view_center := to_world(view_px * 0.5)
		target_center = view_center + Vector2.ONE * Tuning.copy_shift * float(paste_count - 1) / zoom
	elif cursor_inside:
		target_center = to_world(cursor_pos)
		if target_center.distance_to(orig_center) * zoom < 20.0:
			target_center = orig_center + Vector2.ONE * Tuning.copy_shift * float(paste_count) / zoom
	else:
		target_center = orig_center + Vector2.ONE * Tuning.copy_shift * float(paste_count) / zoom

	var delta: Vector2 = target_center - orig_center

	var paste_lid := _open_layer_id()
	var new_strokes: Array[Stroke] = []
	for s: Stroke in selection_clipboard["strokes"]:
		var cloned := _clone_stroke(s)
		if not paste_lid.is_empty():
			cloned.layer_id = paste_lid
		cloned.translate(delta)
		strokes.append(cloned)
		draw_order.append(cloned)
		new_strokes.append(cloned)
	
	var new_images: Array[NoteImage] = []
	for img: NoteImage in selection_clipboard["images"]:
		var cloned := _clone_image(img)
		if not cloned.is_pdf_document_page() and not paste_lid.is_empty():
			cloned.layer_id = paste_lid
		if cross_note:
			_localize_image(cloned)
		cloned.translate(delta)
		images.append(cloned)
		draw_order.append(cloned)
		new_images.append(cloned)

	var new_texts: Array[NoteText] = []
	for txt: NoteText in selection_clipboard.get("texts", []):
		var cloned := _clone_text(txt)
		if not paste_lid.is_empty():
			cloned.layer_id = paste_lid
		cloned.translate(delta)
		texts.append(cloned)
		draw_order.append(cloned)
		new_texts.append(cloned)

	_remap_cloned_group_ids(new_strokes, new_images, new_texts)
	if not _batches_dirty:
		_cached_draw_order_size = draw_order.size()
		_cached_images_size = images.size()
	selected_strokes = new_strokes
	selected_images = new_images
	selected_texts = new_texts
	current_tool = Tool.LASSO_SELECT
	_recalculate_selection_bounds()

	undo_stack.append({
		"type": "paste_selection",
		# Copies: the live selection uses these very arrays and empties them on deselect.
		"strokes": new_strokes.duplicate(),
		"images": new_images.duplicate(),
		"texts": new_texts.duplicate()
	})
	redo_stack.clear()
	if new_images.is_empty() and new_texts.is_empty() and not _batches_dirty:
		var add_mask := 0
		for ns in new_strokes:
			_append_stroke_to_batches(ns)
			add_mask |= _stroke_layer_mask(ns)
		_cached_draw_order_size = draw_order.size()
		_refresh_erase_mask(add_mask)
	else:
		_invalidate_render_batches()
		_refresh()


func duplicate_selection() -> void:
	if not _has_selection():
		return

	var offset := Vector2.ONE * Tuning.copy_shift / zoom
	var new_strokes: Array[Stroke] = []
	for s in selected_strokes:
		var cloned := _clone_stroke(s)
		cloned.translate(offset)
		strokes.append(cloned)
		draw_order.append(cloned)
		new_strokes.append(cloned)

	var new_images: Array[NoteImage] = []
	for img in selected_images:
		var cloned := _clone_image(img)
		cloned.translate(offset)
		images.append(cloned)
		draw_order.append(cloned)
		new_images.append(cloned)

	var new_texts: Array[NoteText] = []
	for txt in selected_texts:
		var cloned := _clone_text(txt)
		cloned.translate(offset)
		texts.append(cloned)
		draw_order.append(cloned)
		new_texts.append(cloned)

	_remap_cloned_group_ids(new_strokes, new_images, new_texts)
	if not _batches_dirty:
		_cached_draw_order_size = draw_order.size()
		_cached_images_size = images.size()
	selected_strokes = new_strokes
	selected_images = new_images
	selected_texts = new_texts
	current_tool = Tool.LASSO_SELECT
	_recalculate_selection_bounds()

	undo_stack.append({
		"type": "paste_selection",
		# Copies: the live selection uses these very arrays and empties them on deselect.
		"strokes": new_strokes.duplicate(),
		"images": new_images.duplicate(),
		"texts": new_texts.duplicate()
	})
	redo_stack.clear()
	if new_images.is_empty() and new_texts.is_empty() and not _batches_dirty:
		var add_mask := 0
		for ns in new_strokes:
			_append_stroke_to_batches(ns)
			add_mask |= _stroke_layer_mask(ns)
		_cached_draw_order_size = draw_order.size()
		_refresh_erase_mask(add_mask)
	else:
		_invalidate_render_batches()
		_refresh()

# A tool preset keeps the color it was saved with, also when that color is no longer in the
# palette. These two "indices" stand for the preset's own ink.
const PRESET_PEN_INK := 100001
const PRESET_HL_INK := 100002
var preset_pen_ink := Color.BLACK
var preset_hl_ink := Color.YELLOW


## The palette index of a color, or one of the two above if the palette does not have it.
func color_index_for_preset(hex: String, fallback: int, highlighter: bool) -> int:
	if hex.is_empty() or not Color.html_is_valid(hex):
		return clampi(fallback, 0, maxi(0, colors.size() - 1))
	var want := Color.html(hex)
	if fallback >= 0 and fallback < colors.size() and colors[fallback].to_html(false) == want.to_html(false):
		return fallback
	for i in colors.size():
		if colors[i].to_html(false) == want.to_html(false):
			return i
	if highlighter:
		preset_hl_ink = want
		return PRESET_HL_INK
	preset_pen_ink = want
	return PRESET_PEN_INK


func _safe_color(idx: int) -> Color:
	if idx == PRESET_PEN_INK:
		return preset_pen_ink
	if idx == PRESET_HL_INK:
		return preset_hl_ink
	if colors.is_empty():
		return Color.BLACK
	return colors[clampi(idx, 0, colors.size() - 1)]


func set_palette(new_colors: Array[Color]) -> void:
	if new_colors.is_empty():
		return
	colors = new_colors.duplicate()
	if color_index != PRESET_PEN_INK:
		color_index = clampi(color_index, 0, colors.size() - 1)
	if highlighter_color_index != PRESET_HL_INK:
		highlighter_color_index = clampi(highlighter_color_index, 0, colors.size() - 1)
	_refresh()


func set_supersample(level: int) -> void:
	var cl := clampi(level, 1, 4)
	if supersample == cl:
		return
	supersample = cl
	if viewport != null:
		_update_viewport_size()


func set_canvas_render_scale(sc: float) -> void:
	var cl := clampf(sc, 0.5, 1.0)
	if is_equal_approx(canvas_render_scale, cl):
		return
	canvas_render_scale = cl
	NoteText.coarse = 1.0 / cl
	if viewport != null:
		_update_viewport_size()
	if not images.is_empty():
		_update_pdf_pages()


func set_pdf_quality(level: int) -> void:
	var cl := clampi(level, 0, 2)
	if pdf_quality == cl:
		return
	pdf_quality = cl
	if not images.is_empty():
		_update_pdf_pages()


func set_fast_nav_low_res(on: bool) -> void:
	fast_nav_low_res = on


func set_pdf_scale_mult(v: float) -> void:
	var cl := clampf(v, 0.5, 1.5)
	if is_equal_approx(pdf_scale_mult, cl):
		return
	pdf_scale_mult = cl
	if not images.is_empty():
		_update_pdf_pages()


func set_pdf_max_zoom_scale(v: float) -> void:
	var cl := clampf(v, 2.0, 16.0)
	if is_equal_approx(pdf_max_zoom_scale, cl):
		return
	pdf_max_zoom_scale = cl
	if not images.is_empty():
		_update_pdf_pages()


func set_pdf_max_tex_side(side: int) -> void:
	var cl := clampi(side, 1024, PDFImporter.get_max_tex_side())
	if pdf_max_tex_side == cl:
		return
	pdf_max_tex_side = cl
	if not images.is_empty():
		_update_pdf_pages()


func set_pdf_deep_tiles_enabled(on: bool) -> void:
	if pdf_deep_tiles_enabled == on:
		return
	pdf_deep_tiles_enabled = on
	if not on:
		for item in images:
			if item.pdf_tile_tex != null or item.dark_tile != null:
				item.clear_pdf_tile()
				item.clear_dark_tile()
				_update_pdf_mem_bytes(item)
		if viewport != null:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			_flat_invalidate()
			_queue_base_layers_redraw()
	if not images.is_empty():
		_update_pdf_pages()


func set_pdf_preload_pages(n: int) -> void:
	var cl := clampi(n, 0, 4)
	if pdf_preload_pages == cl:
		return
	pdf_preload_pages = cl
	if not images.is_empty():
		_update_pdf_pages()


func set_pdf_cache_mb(mb: int) -> void:
	var cl := clampi(mb, 64, 512)
	if pdf_cache_mb == cl:
		return
	pdf_cache_mb = cl
	if not images.is_empty():
		_update_pdf_pages()


func set_pdf_worker_threads(n: int) -> void:
	pdf_worker_threads = clampi(n, 1, MAX_PDF_WORKERS)


func set_pdf_zoom_debounce_ms(ms: int) -> void:
	var cl := clampi(ms, 40, 600)
	pdf_zoom_debounce_ms = cl
	if _pdf_timer != null:
		_pdf_timer.wait_time = float(cl) / 1000.0


func set_raw_stylus_input(on: bool) -> void:
	raw_stylus_input = on
	var is_mobile_os := (OS.get_name() == "iOS" or OS.get_name() == "Android")
	if is_mobile_os:
		_raw_input_active = on
		Input.use_accumulated_input = not on
	elif not on:
		_set_raw_input_active(false)


func set_unload_inactive_tab_pdfs(on: bool) -> void:
	unload_inactive_tab_pdfs = on


func apply_pdf_perf_settings(s: Dictionary) -> void:
	var need_pdf := false
	var sm := clampf(float(s.get("pdf_scale_mult", pdf_scale_mult)), 0.5, 1.0)
	if not is_equal_approx(pdf_scale_mult, sm):
		pdf_scale_mult = sm
		need_pdf = true
	var mz := clampf(float(s.get("pdf_max_zoom_scale", pdf_max_zoom_scale)), 2.0, 16.0)
	if not is_equal_approx(pdf_max_zoom_scale, mz):
		pdf_max_zoom_scale = mz
		need_pdf = true
	var mts := clampi(int(s.get("pdf_max_tex_side", pdf_max_tex_side)), 1024, PDFImporter.get_max_tex_side())
	if pdf_max_tex_side != mts:
		pdf_max_tex_side = mts
		need_pdf = true
	var dt := bool(s.get("pdf_deep_tiles_enabled", pdf_deep_tiles_enabled))
	if pdf_deep_tiles_enabled != dt:
		pdf_deep_tiles_enabled = dt
		need_pdf = true
	var pp := clampi(int(s.get("pdf_preload_pages", pdf_preload_pages)), 0, 4)
	if pdf_preload_pages != pp:
		pdf_preload_pages = pp
		need_pdf = true
	var cm := clampi(int(s.get("pdf_cache_mb", pdf_cache_mb)), 24, 512)
	if pdf_cache_mb != cm:
		pdf_cache_mb = cm
		need_pdf = true
	pdf_worker_threads = clampi(int(s.get("pdf_worker_threads", pdf_worker_threads)), 1, MAX_PDF_WORKERS)
	set_pdf_zoom_debounce_ms(int(s.get("pdf_zoom_debounce_ms", pdf_zoom_debounce_ms)))
	set_raw_stylus_input(bool(s.get("raw_stylus_input", raw_stylus_input)))
	unload_inactive_tab_pdfs = bool(s.get("unload_inactive_tab_pdfs", unload_inactive_tab_pdfs))
	var next_low_shaders := bool(s.get("low_end_shaders", low_end_shaders))
	var next_low_ram := bool(s.get("low_ram_mode", low_ram_mode))
	low_ram_mode = next_low_ram
	if low_end_shaders != next_low_shaders:
		low_end_shaders = next_low_shaders
		var fm := 1.0 if low_end_shaders else 0.0
		if _pdf_light_mat != null:
			_pdf_light_mat.set_shader_parameter("fast_mode", fm)
		for m: ShaderMaterial in [_dark_img_mat, _light_img_mat]:
			if m != null:
				m.set_shader_parameter("fast_mode", fm)
		if _pdf_dark_mat != null:
			_pdf_dark_mat.set_shader_parameter("fast_mode", fm)
		if _hl_mat != null:
			_hl_mat.set_shader_parameter("fast_blend", fm)
		if _hl_dark_mat != null:
			_hl_dark_mat.set_shader_parameter("fast_blend", fm)
		_queue_base_layers_redraw()
		if viewport != null:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			_flat_invalidate()
	if need_pdf and visible and not images.is_empty():
		_update_pdf_pages()
	elif need_pdf:
		_pending_perf_pdf_update = true


func get_perf_status_summary() -> String:
	var pdf_cnt := 0
	var hires_cnt := 0
	var tile_cnt := 0
	var total_bytes := 0
	for item in images:
		if not item.is_pdf_page:
			continue
		pdf_cnt += 1
		if item.pdf_tex_scale > 0.0 or item.dark_scale > 0.0:
			hires_cnt += 1
		if item.pdf_tile_tex != null or item.dark_tile != null:
			tile_cnt += 1
		total_bytes += item.pdf_mem_bytes
	if pdf_cnt == 0:
		return "Strokes: %d | Texts: %d" % [strokes.size(), texts.size()]
	var mb := float(total_bytes) / (1024.0 * 1024.0)
	return "PDF: %d/%d hi-res, %d tile(s), %.1f/%d MB" % [hires_cnt, pdf_cnt, tile_cnt, mb, pdf_cache_mb]


var _pending_perf_viewport_resize := false
var _pending_perf_refresh := false
var _pending_perf_pdf_update := false


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_align_to_pixels()
	elif what == NOTIFICATION_VISIBILITY_CHANGED:
		if not visible:
			_set_raw_input_active(false)
			if _pdf_timer != null:
				_pdf_timer.stop()
			if unload_inactive_tab_pdfs and not images.is_empty():
				unload_hires_pdf_textures()
			return
		if is_inside_tree():
			if _pending_perf_viewport_resize:
				_pending_perf_viewport_resize = false
				_pending_perf_refresh = false
				_commit_viewport_resize()
			elif _pending_perf_refresh:
				_pending_perf_refresh = false
				_refresh()
			if _pending_perf_pdf_update or (unload_inactive_tab_pdfs and not images.is_empty()):
				_pending_perf_pdf_update = false
				if not images.is_empty():
					_update_pdf_pages()


func apply_performance_settings(r_scale: float, ss: int, msaa: int, pdf_q: int, fast_nav: bool, inertia: bool, rebuild_strokes: bool) -> void:
	var need_vp := false
	var need_ref := false
	var need_pdf := false
	var cl_rs := clampf(r_scale, 0.5, 1.0)
	if not is_equal_approx(canvas_render_scale, cl_rs):
		canvas_render_scale = cl_rs
		NoteText.coarse = 1.0 / cl_rs
		need_vp = true
		need_pdf = not images.is_empty()
	var cl_ss := clampi(ss, 1, 4)
	if supersample != cl_ss:
		supersample = cl_ss
		need_vp = true
	var cl_ms := clampi(msaa, 0, 3)
	if msaa_level != cl_ms:
		msaa_level = cl_ms
		var msaa_enum := cl_ms as Viewport.MSAA
		if viewport != null:
			viewport.msaa_2d = Viewport.MSAA_DISABLED
		if ink_viewport != null:
			ink_viewport.msaa_2d = msaa_enum
		var hl_msaa := mini(cl_ms, int(Viewport.MSAA_2X)) as Viewport.MSAA
		for entry in _hl_pool:
			var vp: SubViewport = entry["vp"]
			vp.msaa_2d = hl_msaa
		if visible and get_viewport() != null:
			get_viewport().msaa_2d = Viewport.MSAA_DISABLED
		need_ref = true
	var cl_pq := clampi(pdf_q, 0, 2)
	if pdf_quality != cl_pq:
		pdf_quality = cl_pq
		need_pdf = not images.is_empty()
	fast_nav_low_res = fast_nav
	pan_inertia_enabled = inertia
	if rebuild_strokes and not strokes.is_empty() and strokes.size() <= 400:
		for s in strokes:
			if s != null:
				s._stale = true
				s._mesh_dirty = true
				s.mesh = null
		_batches_dirty = true
		need_ref = true
	if not visible:
		if need_vp:
			_pending_perf_viewport_resize = true
		if need_ref:
			_pending_perf_refresh = true
		if need_pdf:
			_pending_perf_pdf_update = true
		return
	if need_vp and viewport != null:
		_commit_viewport_resize()
	elif need_ref:
		_refresh()
	if need_pdf and not images.is_empty():
		_update_pdf_pages()


func apply_ui_theme(pal: Dictionary, refresh_icons: bool = true) -> void:
	_cached_ui_theme_pal = pal
	_cached_ui_theme_refresh_icons = refresh_icons
	if not visible:
		_theme_dirty = true
		return
	_theme_dirty = false
	var hud_bg: Color = pal.get("hud_bg", Color(0.12, 0.14, 0.18, 0.95))
	var border_col: Color = pal.get("border", Color(1, 1, 1, 0.14))
	var rad := int(pal.get("hud_radius", 8))
	var btn_rad := int(pal.get("btn_radius", 5))
	var txt_col: Color = pal.get("text", Color(0.96, 0.97, 0.99, 0.95))
	var bw := int(pal.get("border_w", 1))
	var sh_sz := int(pal.get("shadow_size", 0))
	var sh_off: Vector2 = pal.get("shadow_offset", Vector2.ZERO)
	var sh_col: Color = pal.get("shadow_color", Color(0, 0, 0, 0))
	var badge_rad := mini(btn_rad, 6)
	_pdf_badge_style_themed = UiIcons.smooth_stylebox(StyleBoxFlat.new(), 12 if badge_rad > 0 else 1, 1.0 if badge_rad > 0 else 0.0)
	_pdf_badge_style_themed.bg_color = Color(hud_bg.r, hud_bg.g, hud_bg.b, clampf(hud_bg.a, 0.86, 0.96))
	_pdf_badge_style_themed.border_color = border_col
	_pdf_badge_style_themed.set_border_width_all(maxi(1, bw))
	_pdf_badge_style_themed.set_corner_radius_all(badge_rad)
	_pdf_badge_text_color = txt_col
	_pdf_badge_has_theme = true
	_pdf_badge_digit_metrics_cache.clear()
	_sel_theme_accent = pal.get("accent", Color(0.2, 0.5, 1.0, 1.0))
	var fill_cand: Color = pal.get("tab_active_bg", Color.WHITE)
	fill_cand.a = 1.0
	var acc_lum := 0.299 * _sel_theme_accent.r + 0.587 * _sel_theme_accent.g + 0.114 * _sel_theme_accent.b
	var fill_lum := 0.299 * fill_cand.r + 0.587 * fill_cand.g + 0.114 * fill_cand.b
	if absf(fill_lum - acc_lum) < 0.28:
		fill_cand = Color(0.10, 0.12, 0.16, 1.0) if acc_lum > 0.55 else Color.WHITE
	_sel_theme_handle_fill = fill_cand
	_sel_theme_sharp = (btn_rad == 0)
	_ui_theme_btn_radius = btn_rad
	_ui_theme_border_color = border_col
	for sw_st in [_sel_color_swatch_style, _tf_color_swatch_style, _touch_color_swatch_style]:
		if sw_st != null:
			sw_st.set_corner_radius_all(mini(btn_rad, 8))
			sw_st.set_border_width_all(1)
			sw_st.border_color = border_col
			UiIcons.smooth_stylebox(sw_st, 8 if btn_rad > 0 else 1, 1.0 if btn_rad > 0 else 0.0)
	_sync_text_editor_theme()
	if overlay != null:
		overlay.queue_redraw()
	for pc_var in [selection_menu, text_format_menu, selection_top_bar, touch_context_menu, _sel_color_popup, _tf_font_popup]:
		var pc := pc_var as PanelContainer
		if pc == null:
			continue
		var sb: StyleBox = pc.get_theme_stylebox("panel")
		if sb is StyleBoxFlat:
			var sf := sb as StyleBoxFlat
			sf.bg_color = pal.get("menu_bg", hud_bg)
			sf.border_color = border_col
			sf.set_border_width_all(bw)
			sf.set_corner_radius_all(rad)
			sf.shadow_size = sh_sz
			sf.shadow_offset = sh_off
			sf.shadow_color = sh_col
		if refresh_icons:
			UiIcons.refresh_tree_icons(pc)
	if selection_menu != null and selection_menu.visible:
		_sync_selection_popup_slider_alignment()
		selection_menu.reset_size()


func rebuild_strokes_for_detail() -> void:
	if strokes.is_empty() or strokes.size() > 400:
		return
	for s in strokes:
		if s != null:
			s._stale = true
			s._mesh_dirty = true
			s.mesh = null
	_batches_dirty = true
	_refresh()


func set_msaa_level(level: int) -> void:
	var cl := clampi(level, 0, 3)
	if msaa_level == cl:
		return
	msaa_level = cl
	var msaa_enum := cl as Viewport.MSAA
	if viewport != null:
		viewport.msaa_2d = Viewport.MSAA_DISABLED
	if ink_viewport != null:
		ink_viewport.msaa_2d = msaa_enum
	var hl_msaa := mini(cl, int(Viewport.MSAA_2X)) as Viewport.MSAA
	for entry in _hl_pool:
		var vp: SubViewport = entry["vp"]
		vp.msaa_2d = hl_msaa
	if get_viewport() != null:
		get_viewport().msaa_2d = Viewport.MSAA_DISABLED
	_refresh()


func reset_view() -> void:
	animate_view_to(Vector2.ZERO, 1.0)


func rename_current_note(new_title: String) -> bool:
	if notes_manager == null:
		return false
	if _is_editing_text():
		_commit_text_edit()
	save_notes()
	# The browser knows what belongs to a note: pictures, preview, earlier versions, pin. It tells the workspace, which
	# tells every tab that shows the note.
	var now := notes_manager.rename_note(current_notebook, current_note, new_title)
	if now == "":
		return false
	if current_note != now:
		current_note = now
		refresh_asset_paths()
	_update_title_label()
	return true


## The note has another name or place now, and so has the folder with its pictures.
func refresh_asset_paths() -> void:
	var folder := notes_manager.get_note_assets_dir(current_notebook, current_note).get_file() if notes_manager != null else ""
	for img in _every_image():
		var was: String = img.rel_path
		img.rel_path = _rebased(was, folder)
		if img.rel_path != was and img.pdf_doc_id.begins_with(was.get_slice("/", 0) + "/"):
			img.pdf_doc_id = folder + img.pdf_doc_id.substr(was.get_slice("/", 0).length())
		if img.is_pdf_page and img.rel_path != "":
			img.set_pdf_file(ProjectSettings.globalize_path(_get_note_base_dir() + "/" + img.rel_path))
	for e in _lost_items:
		e["d"]["rel_path"] = _rebased(str(e["d"].get("rel_path", "")), folder)
	_update_title_label()


func _rebased(path: String, folder: String) -> String:
	var was := path.get_slice("/", 0)
	if folder == "" or was == folder or not was.ends_with("_assets") or not path.contains("/"):
		return path
	var now := folder + path.substr(was.length())
	return now if FileAccess.file_exists(_get_note_base_dir() + "/" + now) else path


# Also those that were deleted and can come back with Undo
func _every_image() -> Array:
	var found := {}
	for img in images:
		found[img] = true
	var todo: Array = undo_stack + redo_stack
	var depth := 0
	while not todo.is_empty() and depth < 4:
		var next: Array = []
		for v: Variant in todo:
			if v is NoteImage:
				found[v] = true
			elif v is Dictionary:
				for w: Variant in (v as Dictionary).values():
					if w is NoteImage or w is Dictionary or w is Array:
						next.append(w)
			elif v is Array and not (v as Array).is_empty() and (v[0] is NoteImage or v[0] is Dictionary or v[0] is Array):
				next.append_array(v)
		todo = next
		depth += 1
	return found.keys()


func _is_highlighter_tool() -> bool:
	return current_tool == Tool.HIGHLIGHTER or current_tool == Tool.HULL_HIGHLIGHTER


func _find_palette_color_index(col: Color) -> int:
	for i in range(colors.size()):
		if colors[i].is_equal_approx(col):
			return i
	return -1


func get_active_color_index() -> int:
	if _is_editing_text():
		var st := text_editor.get_active_style()
		var c: Color = st.get("color", editing_text.color)
		var found := _find_palette_color_index(c)
		return found if found != -1 else color_index
	if text_pick.has():
		return text_pick.color_index()
	if _is_only_texts_selected():
		var found := _find_palette_color_index(selected_texts[0].color)
		return found if found != -1 else color_index
	return highlighter_color_index if _is_highlighter_tool() else color_index


func set_active_color_index(idx: int) -> void:
	if idx < 0 or idx >= colors.size():
		return
	if _is_editing_text():
		color_index = idx
		text_editor.apply_color(colors[idx])
		_sync_text_editor_layout()
		_update_text_format_menu()
		text_editor.grab_focus()
	elif text_pick.has():
		text_pick.take_color(idx)
	elif not selected_strokes.is_empty() or not selected_texts.is_empty():
		_change_selected_strokes_color(colors[idx])
	elif _is_highlighter_tool():
		highlighter_color_index = idx
	else:
		color_index = idx
		if current_tool != Tool.PEN and current_tool != Tool.LINE and current_tool != Tool.TEXT:
			_set_tool(Tool.PEN)
	_refresh()
	tool_changed.emit()
	

# ---------------------------------------------------------------- Image Pasting
func _get_note_base_dir() -> String:
	if notes_manager != null:
		return notes_manager.get_note_path(current_notebook, current_note).get_base_dir()
	return "user://notebooks/" + current_notebook


func _get_note_assets_dir() -> String:
	if notes_manager != null:
		return notes_manager.get_note_assets_dir(current_notebook, current_note)
	return _get_note_base_dir() + "/" + current_note.validate_filename() + "_assets"


func _get_note_assets_rel_dir() -> String:
	if notes_manager != null:
		return notes_manager.sanitize_name(current_note).validate_filename() + "_assets"
	return current_note.validate_filename() + "_assets"
	
func paste_clipboard_image(override_world_center: Variant = null) -> void:
	var img: Image = null
	var clip_text := ""
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		if DisplayServer.clipboard_has_image():
			img = DisplayServer.clipboard_get_image()
		elif DisplayServer.clipboard_get() != "":
			clip_text = DisplayServer.clipboard_get().strip_edges()
		if clip_text.begins_with("data:"):
			var wpos_data: Vector2 = override_world_center if (override_world_center != null and override_world_center is Vector2) else to_world(cursor_pos if cursor_inside else view_px * 0.5)
			if _import_data_uri(clip_text, wpos_data):
				return
		var local_clip := _uri_to_local_path(clip_text)
		if local_clip != "" and FileAccess.file_exists(local_clip):
			var fbytes := FileAccess.get_file_as_bytes(local_clip)
			img = _decode_image_from_buffer(fbytes, "", local_clip)
			if img == null or img.is_empty():
				img = Image.load_from_file(local_clip)

	var dst_world: Vector2 = override_world_center if (override_world_center != null and override_world_center is Vector2) else to_world(cursor_pos if cursor_inside else view_px * 0.5)
	if img != null and not img.is_empty():
		_add_image(img, dst_world)
	elif not clip_text.is_empty():
		var world_pos := dst_world
		var txt_item := NoteText.create(world_pos, clip_text, text_size, _safe_color(color_index), 0.0)
		var got := NoteText.Markdown.parse(clip_text, NoteText.make_style(text_size, txt_item.color)) if Tuning.md_paste > 0.5 or NoteLinks.has_some(clip_text) else {}
		if got.get("styled", false):
			txt_item.fine = true
			txt_item.set_runs(got["runs"])
		# Long lines are wrapped, and the text moves left when it would stick out of the screen.
		var most := minf(text_size * 38.0, maxf(view_px.x / zoom * 0.9, text_size * 8.0))
		if txt_item.size.x > most:
			txt_item.max_width = most
			txt_item.recalculate_size()
		var view_right := to_world(view_px).x - 16.0 / zoom
		if txt_item.position.x + txt_item.size.x > view_right:
			txt_item.position.x = maxf(to_world(Vector2(16.0, 0.0)).x, view_right - txt_item.size.x)
		txt_item.layer_id = _open_layer_id()
		texts.append(txt_item)
		draw_order.append(txt_item)
		selected_strokes.clear()
		selected_images.clear()
		selected_texts = [txt_item]
		current_tool = Tool.LASSO_SELECT
		_recalculate_selection_bounds()
		undo_stack.append({"type": "add_text", "text": txt_item})
		redo_stack.clear()
		_invalidate_render_batches()
		_refresh()


static func _buffer_is_pdf(buf: PackedByteArray) -> bool:
	return buf.size() >= 5 and buf[0] == 0x25 and buf[1] == 0x50 and buf[2] == 0x44 and buf[3] == 0x46 and buf[4] == 0x2D


static func _is_ascii_text_prefix(buf: PackedByteArray) -> bool:
	var n := mini(32, buf.size())
	for i in range(n):
		var b := buf[i]
		if b == 0 or b >= 0x80:
			return false
	return n > 0


static func _buffer_looks_html(buf: PackedByteArray) -> bool:
	if not _is_ascii_text_prefix(buf):
		return false
	var head := buf.slice(0, mini(512, buf.size())).get_string_from_ascii().strip_edges().to_lower()
	return head.begins_with("<!doctype") or head.begins_with("<html") or head.contains("<head") or head.contains("<meta ")


static func _convert_unsupported_image_buffer_to_png(buf: PackedByteArray) -> PackedByteArray:
	if buf.is_empty():
		return PackedByteArray()
	if OS.get_name() in ["Android", "iOS", "Web"]:
		return PackedByteArray()
	var cache_dir := OS.get_cache_dir()
	if cache_dir.is_empty():
		return PackedByteArray()
	var stamp := "%d_%d" % [Time.get_ticks_usec(), randi() % 100000]
	var in_path := cache_dir.path_join("drawvec_drop_in_%s" % stamp)
	var out_path := cache_dir.path_join("drawvec_drop_out_%s.png" % stamp)
	var fa := FileAccess.open(in_path, FileAccess.WRITE)
	if fa == null:
		return PackedByteArray()
	fa.store_buffer(buf)
	fa.close()

	var converted := PackedByteArray()
	var out_arr := []
	var rc := OS.execute("ffmpeg", PackedStringArray(["-y", "-loglevel", "error", "-i", in_path, "-frames:v", "1", out_path]), out_arr, true)
	if rc == OK and FileAccess.file_exists(out_path):
		converted = FileAccess.get_file_as_bytes(out_path)
	if converted.is_empty():
		var py_code := "import sys; from PIL import Image; Image.open(sys.argv[1]).convert('RGBA').save(sys.argv[2], 'PNG')"
		rc = OS.execute("python3", PackedStringArray(["-c", py_code, in_path, out_path]), out_arr, true)
		if rc == OK and FileAccess.file_exists(out_path):
			converted = FileAccess.get_file_as_bytes(out_path)

	if FileAccess.file_exists(in_path):
		DirAccess.remove_absolute(in_path)
	if FileAccess.file_exists(out_path):
		DirAccess.remove_absolute(out_path)
	return converted


static func _decode_image_from_buffer(buf: PackedByteArray, content_type: String = "", hint_path: String = "") -> Image:
	if buf.is_empty() or _buffer_is_pdf(buf) or _buffer_looks_html(buf):
		return null
	var img := Image.new()
	var ct := content_type.to_lower()
	var clean_hint := hint_path.split("?")[0].split("#")[0]
	var ext := clean_hint.get_extension().to_lower()

	# Magic-byte detection first
	if buf.size() >= 8 and buf[0] == 0x89 and buf[1] == 0x50 and buf[2] == 0x4E and buf[3] == 0x47:
		if img.load_png_from_buffer(buf) == OK and not img.is_empty():
			return img
	if buf.size() >= 3 and buf[0] == 0xFF and buf[1] == 0xD8 and buf[2] == 0xFF:
		if img.load_jpg_from_buffer(buf) == OK and not img.is_empty():
			return img
	if buf.size() >= 12 and buf[0] == 0x52 and buf[1] == 0x49 and buf[2] == 0x46 and buf[3] == 0x46 and buf[8] == 0x57 and buf[9] == 0x45 and buf[10] == 0x42 and buf[11] == 0x50:
		if img.load_webp_from_buffer(buf) == OK and not img.is_empty():
			return img
	if buf.size() >= 2 and buf[0] == 0x42 and buf[1] == 0x4D:
		if img.load_bmp_from_buffer(buf) == OK and not img.is_empty():
			return img
	if buf.size() >= 4 and buf[0] == 0xAB and buf[1] == 0x4B and buf[2] == 0x54 and buf[3] == 0x58:
		if img.load_ktx_from_buffer(buf) == OK and not img.is_empty():
			return img
	if ct.contains("svg") or ext == "svg":
		if img.load_svg_from_buffer(buf, 2.0) == OK and not img.is_empty():
			return img
	if _is_ascii_text_prefix(buf):
		var head_str := buf.slice(0, mini(512, buf.size())).get_string_from_ascii().strip_edges().to_lower()
		if head_str.contains("<svg"):
			if img.load_svg_from_buffer(buf, 2.0) == OK and not img.is_empty():
				return img
	if ext == "tga":
		if img.load_tga_from_buffer(buf) == OK and not img.is_empty():
			return img

	# Generic native fallbacks, then external PNG conversion (e.g. AVIF / GIF / ICO)
	for try_fn in [
		Callable(img, "load_png_from_buffer"),
		Callable(img, "load_jpg_from_buffer"),
		Callable(img, "load_webp_from_buffer"),
		Callable(img, "load_bmp_from_buffer")
	]:
		if try_fn.call(buf) == OK and not img.is_empty():
			return img

	var png_buf := _convert_unsupported_image_buffer_to_png(buf)
	if not png_buf.is_empty() and img.load_png_from_buffer(png_buf) == OK and not img.is_empty():
		return img
	return null


static func _resolve_relative_url(cand: String, base_url: String) -> String:
	var u := cand.strip_edges().replace("&amp;", "&")
	if u.is_empty() or u.begins_with("javascript:"):
		return ""
	if u.begins_with("http://") or u.begins_with("https://") or u.begins_with("data:"):
		return u
	var scheme_idx := base_url.find("://")
	if scheme_idx == -1:
		return u
	var scheme := base_url.substr(0, scheme_idx)
	if u.begins_with("//"):
		return scheme + ":" + u
	var after_scheme := scheme_idx + 3
	var slash_idx := base_url.find("/", after_scheme)
	var origin_url := base_url if slash_idx == -1 else base_url.substr(0, slash_idx)
	if u.begins_with("/"):
		return origin_url + u
	var last_slash := base_url.rfind("/")
	var base_dir := origin_url + "/" if last_slash <= scheme_idx + 2 else base_url.substr(0, last_slash + 1)
	return base_dir + u


static func _extract_wrapped_image_url(url: String) -> String:
	var q_idx := url.find("?")
	if q_idx == -1:
		return ""
	var query := url.substr(q_idx + 1).split("#")[0]
	for pair in query.split("&"):
		var eq := pair.find("=")
		if eq == -1:
			continue
		var k := pair.substr(0, eq).to_lower()
		if k == "imgurl" or k == "mediaurl":
			var v := pair.substr(eq + 1).uri_decode().strip_edges()
			if v.begins_with("http://") or v.begins_with("https://"):
				return v
	return ""


static func _extract_image_url_from_html(html: String, base_url: String) -> String:
	var patterns := [
		"(?is)<meta[^>]+(?:property|name)=[\"'](?:og:image(?::secure_url)?|twitter:image(?::src)?)[\"'][^>]+content=[\"']([^\"']+)[\"']",
		"(?is)<meta[^>]+content=[\"']([^\"']+)[\"'][^>]+(?:property|name)=[\"'](?:og:image(?::secure_url)?|twitter:image(?::src)?)[\"']",
		"(?is)<link[^>]+rel=[\"']image_src[\"'][^>]+href=[\"']([^\"']+)[\"']",
		"(?is)<img[^>]+(?:src|data-src)=[\"']([^\"']+)[\"']"
	]
	for pat in patterns:
		var rx := RegEx.new()
		if rx.compile(pat) == OK:
			var m := rx.search(html)
			if m != null:
				var resolved := _resolve_relative_url(m.get_string(1), base_url)
				if not resolved.is_empty():
					return resolved
	return ""


static func _uri_to_local_path(entry: String) -> String:
	var s := entry.strip_edges()
	if s.begins_with("http://") or s.begins_with("https://") or s.begins_with("data:"):
		return ""
	if s.begins_with("file://localhost"):
		s = s.trim_prefix("file://localhost")
	elif s.begins_with("file://"):
		s = s.trim_prefix("file://")
	if not FileAccess.file_exists(s):
		var decoded := s.uri_decode()
		if FileAccess.file_exists(decoded):
			return decoded
	return s


func _decode_data_uri_bytes(uri: String) -> Dictionary:
	var comma := uri.find(",")
	if comma == -1:
		return {}
	var header := uri.substr(5, comma - 5).to_lower()
	var payload := uri.substr(comma + 1)
	var is_base64 := header.contains(";base64")
	var mime := header.split(";")[0]
	var bytes: PackedByteArray
	if is_base64:
		var clean_b64 := payload.strip_edges().replace("\r", "").replace("\n", "")
		bytes = Marshalls.base64_to_raw(clean_b64)
	else:
		bytes = payload.uri_decode().to_utf8_buffer()
	return {"bytes": bytes, "mime": mime}


func _import_data_uri(uri: String, world_pos: Vector2) -> bool:
	var parsed := _decode_data_uri_bytes(uri)
	if parsed.is_empty():
		return false
	var prep := _prepare_decoded_image(parsed["bytes"], "", str(parsed["mime"]))
	if prep.is_empty():
		return false
	_add_image(prep["img"], world_pos, "", bool(prep["resized"]))
	return true


func _import_image_from_url(url: String, world_pos: Vector2, depth: int = 0) -> void:
	var wrapped := _extract_wrapped_image_url(url) if depth == 0 else ""
	if not wrapped.is_empty():
		_import_image_from_url(wrapped, world_pos, depth + 1)
		return
	if not is_inside_tree():
		return
	var req := HTTPRequest.new()
	req.use_threads = true
	req.max_redirects = 8
	req.timeout = 15.0
	add_child(req)
	req.request_completed.connect(func(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray):
		req.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 400 or body.is_empty():
			return
		var ct := ""
		for h in headers:
			var hl := h.to_lower()
			if hl.begins_with("content-type:"):
				ct = hl.substr(13).strip_edges()
				break
		if _buffer_is_pdf(body) or ct.contains("application/pdf"):
			var cache_dir := OS.get_cache_dir()
			if not cache_dir.is_empty():
				var tmp_pdf := cache_dir.path_join("drawvec_drop_%d.pdf" % Time.get_ticks_usec())
				var fa := FileAccess.open(tmp_pdf, FileAccess.WRITE)
				if fa != null:
					fa.store_buffer(body)
					fa.close()
					import_pdf_here(tmp_pdf)
					DirAccess.remove_absolute(tmp_pdf)
			return
		var img := _decode_image_from_buffer(body, ct, url)
		if img != null and not img.is_empty():
			_add_image(img, world_pos)
			return
		if depth == 0 and (ct.contains("text/html") or _buffer_looks_html(body)):
			var html := body.get_string_from_utf8()
			var extracted := _extract_image_url_from_html(html, url)
			if not extracted.is_empty():
				if extracted.begins_with("data:"):
					_import_data_uri(extracted, world_pos)
				else:
					_import_image_from_url(extracted, world_pos, 1)
	)
	var clean_url := url.strip_edges().replace(" ", "%20")
	var req_headers := PackedStringArray([
		"User-Agent: Mozilla/5.0 (X11; Linux x86_64; rv:128.0) Gecko/20100101 Firefox/128.0",
		"Accept: image/png, image/webp, image/jpeg, image/bmp, image/svg+xml, */*;q=0.5"
	])
	var err := req.request(clean_url, req_headers)
	if err != OK:
		req.queue_free()


static func _resize_and_mipmap_image(img: Image) -> bool:
	if img == null or img.is_empty():
		return false
	var resized := false
	if not img.is_compressed():
		var w := img.get_width()
		var h := img.get_height()
		var max_d := maxi(w, h)
		if max_d > int(Tuning.image_max):
			var sc := float(int(Tuning.image_max)) / float(max_d)
			img.resize(maxi(1, roundi(float(w) * sc)), maxi(1, roundi(float(h) * sc)), Image.INTERPOLATE_BILINEAR)
			resized = true
		if not img.has_mipmaps():
			img.generate_mipmaps()
	return resized


static func _prepare_decoded_image(bytes: PackedByteArray, path_hint: String, mime: String = "") -> Dictionary:
	var img := _decode_image_from_buffer(bytes, mime, path_hint)
	if (img == null or img.is_empty()) and path_hint != "":
		img = Image.load_from_file(path_hint)
	if img == null or img.is_empty():
		return {}
	var resized := _resize_and_mipmap_image(img)
	return {"img": img, "resized": resized}


func _save_or_copy_image_asset(img: Image, source_path: String, was_resized: bool, seq_idx: int = 0, is_opaque: bool = false) -> String:
	var assets_dir := _get_note_assets_dir()
	if not DirAccess.dir_exists_absolute(assets_dir):
		DirAccess.make_dir_recursive_absolute(assets_dir)
	var stamp := "%d_%d_%d" % [Time.get_unix_time_from_system(), Time.get_ticks_usec() % 100000, seq_idx]
	var src_ext := source_path.get_extension().to_lower()
	if source_path != "" and not was_resized and src_ext in ["jpg", "jpeg", "png", "webp"] and FileAccess.file_exists(source_path):
		var fname := "img_%s.%s" % [stamp, src_ext]
		var full_path := assets_dir + "/" + fname
		if DirAccess.copy_absolute(source_path, full_path) == OK:
			return _get_note_assets_rel_dir() + "/" + fname
	var has_alpha := false if is_opaque else (img.detect_alpha() != Image.ALPHA_NONE)
	var fname := "img_%s.%s" % [stamp, "webp" if has_alpha else "jpg"]
	var full_path := assets_dir + "/" + fname
	var img_copy: Image = img.duplicate()
	var tid := WorkerThreadPool.add_task(func():
		# Under a temporary name first: a snapshot dragged to another note right away must
		# not pick up a half-written file.
		var tmp := full_path.get_basename() + ".part." + full_path.get_extension()
		if (img_copy.save_webp(tmp, false, 0.85) if has_alpha else img_copy.save_jpg(tmp, 0.88)) == OK:
			DirAccess.rename_absolute(tmp, full_path)
	)
	_bg_save_tasks.append(tid)
	return _get_note_assets_rel_dir() + "/" + fname


func _create_note_image_item(img: Image, world_pos: Vector2, source_path: String = "", was_resized: bool = false, seq_idx: int = 0, world_size: Vector2 = Vector2.ZERO, is_opaque: bool = false) -> NoteImage:
	var item := NoteImage.create_from_image(img, world_pos, 400.0 / zoom)
	if world_size.x > 0.0 and world_size.y > 0.0:
		item.rect = Rect2(world_pos - world_size * 0.5, world_size)
	item.rel_path = _save_or_copy_image_asset(img, source_path, was_resized, seq_idx, is_opaque)
	if not item.is_pdf_document_page():
		item.layer_id = _open_layer_id()
	images.append(item)

	var first_stroke_idx := -1
	for idx in range(draw_order.size()):
		if draw_order[idx] is Stroke or draw_order[idx] is NoteText:
			first_stroke_idx = idx
			break
	if first_stroke_idx != -1:
		draw_order.insert(first_stroke_idx, item)
	else:
		draw_order.append(item)
	return item


func _arrange_images_in_grid(img_list: Array[NoteImage], anchor_center: Vector2, target_row_h: float, gap: float) -> void:
	var n := img_list.size()
	if n == 0:
		return
	var row_h_base := maxf(24.0, target_row_h)
	var ars: Array[float] = []
	var nat_ws: Array[float] = []
	var total_w := 0.0
	for item in img_list:
		item.rotation = 0.0
		var ar := item.rect.size.x / maxf(1.0, item.rect.size.y)
		if (item.rect.size.x <= 1.0 or item.rect.size.y <= 1.0) and item.texture != null:
			ar = float(item.texture.get_width()) / maxf(1.0, float(item.texture.get_height()))
		ar = clampf(ar, 0.15, 8.0)
		ars.append(ar)
		var nw := row_h_base * ar
		nat_ws.append(nw)
		total_w += nw

	if n == 1:
		var single_sz := Vector2(row_h_base * ars[0], row_h_base)
		img_list[0].rect = Rect2(anchor_center - single_sz * 0.5, single_sz)
		return

	var num_rows := maxi(1, mini(n, roundi(sqrt(total_w / maxf(1.0, row_h_base * 1.55)))))
	var ideal_row_w := total_w / float(num_rows)
	var rows: Array = []
	var cur_row: Array[int] = []
	var cur_w := 0.0
	for i in range(n):
		if not cur_row.is_empty() and (cur_w + nat_ws[i] * 0.5 > ideal_row_w) and rows.size() < num_rows - 1:
			rows.append(cur_row)
			cur_row = []
			cur_w = 0.0
		cur_row.append(i)
		cur_w += nat_ws[i]
	if not cur_row.is_empty():
		rows.append(cur_row)

	var row_heights: Array[float] = []
	var row_widths: Array[float] = []
	var total_h := 0.0
	for r_idx in range(rows.size()):
		var row: Array[int] = rows[r_idx]
		var sum_ar := 0.0
		var sum_nat := 0.0
		for idx in row:
			sum_ar += ars[idx]
			sum_nat += nat_ws[idx]
		var is_last := (r_idx == rows.size() - 1)
		var row_h := row_h_base
		if not is_last or sum_nat >= ideal_row_w * 0.65:
			var avail_w := maxf(40.0, ideal_row_w - float(maxi(0, row.size() - 1)) * gap)
			row_h = clampf(avail_w / maxf(0.1, sum_ar), row_h_base * 0.65, row_h_base * 1.45)
		var rw := sum_ar * row_h + float(maxi(0, row.size() - 1)) * gap
		row_heights.append(row_h)
		row_widths.append(rw)
		total_h += row_h
	total_h += float(maxi(0, rows.size() - 1)) * gap

	var y_cursor := anchor_center.y - total_h * 0.5
	for r_idx in range(rows.size()):
		var row: Array[int] = rows[r_idx]
		var row_h := row_heights[r_idx]
		var x_cursor := anchor_center.x - row_widths[r_idx] * 0.5
		for idx in row:
			var iw := ars[idx] * row_h
			img_list[idx].rect = Rect2(Vector2(x_cursor, y_cursor), Vector2(iw, row_h))
			x_cursor += iw + gap
		y_cursor += row_h + gap


func _commit_added_images_batch(decoded_entries: Array, target_w: Vector2) -> void:
	if decoded_entries.is_empty():
		return
	var added: Array[NoteImage] = []
	for k in range(decoded_entries.size()):
		var e: Dictionary = decoded_entries[k]
		var item := _create_note_image_item(e["img"], target_w, str(e.get("src", "")), bool(e.get("resized", false)), k)
		added.append(item)

	if added.size() >= 2:
		_arrange_images_in_grid(added, target_w, 260.0 / zoom, 16.0 / zoom)

	if auto_select_inserted:
		var re_mask := _reattach_detached_selected_strokes()
		if re_mask != 0:
			_refresh_erase_mask(re_mask)
		selected_strokes.clear()
		selected_texts.clear()
		selected_images = added
		current_tool = Tool.LASSO_SELECT
		_update_selection_maps()
		_recalculate_selection_bounds()
	else:
		_clear_selection()

	if added.size() == 1:
		undo_stack.append({"type": "add_image", "image": added[0]})
	else:
		undo_stack.append({"type": "paste_selection", "strokes": [], "images": added.duplicate(), "texts": []})
	redo_stack.clear()
	_invalidate_render_batches()
	_refresh()


func import_image_file(img_path: String, override_world_pos: Variant = null) -> void:
	import_image_files(PackedStringArray([img_path]), override_world_pos)


func import_image_files(img_paths: PackedStringArray, override_world_pos: Variant = null) -> void:
	var raw_jobs: Array = []
	for p in img_paths:
		var gp := ProjectSettings.globalize_path(_uri_to_local_path(p))
		if FileAccess.file_exists(gp):
			var bytes := FileAccess.get_file_as_bytes(gp)
			raw_jobs.append({"path": gp, "bytes": bytes, "mime": ""})
	if raw_jobs.is_empty():
		return

	var decoded_results: Array = []
	decoded_results.resize(raw_jobs.size())
	if raw_jobs.size() >= 2:
		var grp_id := WorkerThreadPool.add_group_task(func(idx: int):
			var job: Dictionary = raw_jobs[idx]
			var prep := _prepare_decoded_image(job["bytes"], str(job["path"]), str(job["mime"]))
			if not prep.is_empty():
				decoded_results[idx] = {"img": prep["img"], "resized": prep["resized"], "src": str(job["path"])}
		, raw_jobs.size())
		WorkerThreadPool.wait_for_group_task_completion(grp_id)
	else:
		var job: Dictionary = raw_jobs[0]
		var prep := _prepare_decoded_image(job["bytes"], str(job["path"]), str(job["mime"]))
		if not prep.is_empty():
			decoded_results[0] = {"img": prep["img"], "resized": prep["resized"], "src": str(job["path"])}

	var valid_decoded: Array = []
	for entry in decoded_results:
		if entry is Dictionary and not (entry as Dictionary).is_empty():
			valid_decoded.append(entry)
	if valid_decoded.is_empty():
		return
	var target_w: Vector2 = override_world_pos if (override_world_pos != null and override_world_pos is Vector2) else to_world(cursor_pos if cursor_inside else view_px * 0.5)
	_commit_added_images_batch(valid_decoded, target_w)


func handle_dropped_entries(files: PackedStringArray, override_world_pos: Variant = null) -> void:
	var base_world: Vector2 = override_world_pos if (override_world_pos != null and override_world_pos is Vector2) else to_world(cursor_pos if cursor_inside else view_px * 0.5)
	var raw_image_jobs: Array = []
	var pdf_paths: Array[String] = []
	var remote_urls: Array[String] = []

	for raw_entry in files:
		var s := raw_entry.strip_edges()
		if s.is_empty() or s.begins_with("#"):
			continue
		if s.begins_with("data:"):
			var parsed := _decode_data_uri_bytes(s)
			if not parsed.is_empty():
				raw_image_jobs.append({"bytes": parsed["bytes"], "path": "", "mime": str(parsed["mime"])})
		elif s.begins_with("http://") or s.begins_with("https://"):
			remote_urls.append(s)
		else:
			var local_path := ProjectSettings.globalize_path(_uri_to_local_path(s))
			var ext := local_path.get_extension().to_lower()
			if ext == "pdf":
				pdf_paths.append(local_path)
			elif FileAccess.file_exists(local_path):
				var bytes := FileAccess.get_file_as_bytes(local_path)
				if _buffer_is_pdf(bytes):
					pdf_paths.append(local_path)
				else:
					raw_image_jobs.append({"bytes": bytes, "path": local_path, "mime": ""})

	for pdf_p in pdf_paths:
		import_pdf_here(pdf_p)

	if not raw_image_jobs.is_empty():
		var decoded_results: Array = []
		decoded_results.resize(raw_image_jobs.size())
		if raw_image_jobs.size() >= 2:
			var grp_id := WorkerThreadPool.add_group_task(func(idx: int):
				var job: Dictionary = raw_image_jobs[idx]
				var prep := _prepare_decoded_image(job["bytes"], str(job["path"]), str(job["mime"]))
				if not prep.is_empty():
					decoded_results[idx] = {"img": prep["img"], "resized": prep["resized"], "src": str(job["path"])}
			, raw_image_jobs.size())
			WorkerThreadPool.wait_for_group_task_completion(grp_id)
		else:
			var job: Dictionary = raw_image_jobs[0]
			var prep := _prepare_decoded_image(job["bytes"], str(job["path"]), str(job["mime"]))
			if not prep.is_empty():
				decoded_results[0] = {"img": prep["img"], "resized": prep["resized"], "src": str(job["path"])}
		var valid_decoded: Array = []
		for entry in decoded_results:
			if entry is Dictionary and not (entry as Dictionary).is_empty():
				valid_decoded.append(entry)
		if not valid_decoded.is_empty():
			_commit_added_images_batch(valid_decoded, base_world)

	for u_idx in range(remote_urls.size()):
		var target_w := base_world + Vector2(24.0, 24.0) * float(u_idx) / zoom
		_import_image_from_url(remote_urls[u_idx], target_w, 0)


func _on_files_dropped(files: PackedStringArray) -> void:
	handle_dropped_entries(files)

## Imports an array of page images stacked or side-by-side inside the note
func _layout_pdf_group(pages: Array[NoteImage], start_y: float, center_x: float) -> void:
	if pages.is_empty():
		return
	var target_w := clampf(pdf_page_width, 300.0, 2000.0)
	var row_gap := clampf(pdf_page_gap, 0.0, 200.0)
	var col_gap := clampf(pdf_column_gap, 0.0, 200.0)
	var cur_y := start_y
	# Room for the margins, as much as the pages that are there already have.
	if not images.any(func(im: NoteImage) -> bool: return im.is_pdf_document_page() and not im in pages):
		margins.laid = margins.now_laid()
		_margins_were = margins.key()
	var m := margins.laid

	var heights: Array[float] = []
	for p in pages:
		var aspect := 1.414
		if p.pdf_base_size.x > 0.0:
			aspect = p.pdf_base_size.y / p.pdf_base_size.x
		elif p.rect.size.x > 0.0:
			aspect = p.rect.size.y / p.rect.size.x
		heights.append(target_w * aspect)

	if not pdf_dual_page or pages.size() == 1:
		for i in range(pages.size()):
			var h := heights[i]
			cur_y += h * m.z
			pages[i].rect = Rect2(center_x - target_w * 0.5, cur_y, target_w, h)
			cur_y += h * (1.0 + m.w) + row_gap
		return

	var i := 0
	if pdf_cover_alone and pages.size() > 1:
		var h0 := heights[0]
		cur_y += h0 * m.z
		pages[0].rect = Rect2(center_x - target_w * 0.5, cur_y, target_w, h0)
		cur_y += h0 * (1.0 + m.w) + row_gap
		i = 1

	while i < pages.size():
		if i + 1 < pages.size():
			var hl := heights[i]
			var hr := heights[i + 1]
			cur_y += maxf(hl, hr) * m.z
			pages[i].rect = Rect2(center_x - col_gap * 0.5 - target_w, cur_y, target_w, hl)
			pages[i + 1].rect = Rect2(center_x + col_gap * 0.5 + target_w * (m.x + m.y), cur_y, target_w, hr)
			cur_y += maxf(hl, hr) * (1.0 + m.w) + row_gap
			i += 2
		else:
			var hs := heights[i]
			cur_y += hs * m.z
			pages[i].rect = Rect2(center_x - col_gap * 0.5 - target_w, cur_y, target_w, hs)
			cur_y += hs * (1.0 + m.w) + row_gap
			i += 1


func set_pdf_margins(left_f: float, right_f: float, bottom_f: float, _reflow_existing: bool = false) -> void:
	pdf_margin_left = left_f
	pdf_margin_right = right_f
	pdf_margin_bottom = bottom_f
	margins_changed()


var _margin_turn := 0
var _margins_were: Array = []            # before the change that is going on, for undo


## Shows new margins at once. The pages make room once the slider has come to rest.
func margins_changed() -> void:
	mark_content_dirty()
	_refresh()
	_margin_turn += 1
	if not is_inside_tree() or margins.now_laid().is_equal_approx(margins.laid):
		return
	var turn := _margin_turn
	var note := _note_key()
	await get_tree().create_timer(0.35).timeout
	if turn == _margin_turn and note == _note_key() and is_inside_tree():
		make_room_for_margins()


# Notes saved before margins were part of them don't say whether their pages are apart already.
func _guess_margin_room() -> void:
	margins.laid = Vector4.ZERO
	var want := margins.now_laid()
	var by_key := {}
	for img in images:
		if img.is_pdf_document_page():
			by_key.get_or_add(img.get_pdf_group_key(), []).append(img)
	var seen := false
	for k: String in by_key:
		var rows: Array = _pdf_group_now(by_key[k])["rows"]
		for i in rows.size():
			for j in range(1, rows[i].size()):
				var a: Rect2 = rows[i][j - 1]["from"]
				var b: Rect2 = rows[i][j]["from"]
				seen = true
				if b.position.x - a.end.x < want.y * a.size.x + want.x * b.size.x - 1.0:
					return
			if i > 0:
				seen = true
				if (rows[i][0]["from"] as Rect2).position.y - _row_end(rows[i - 1]) < want.w * _row_tall(rows[i - 1]) + want.z * _row_tall(rows[i]) - 1.0:
					return
	if seen:
		margins.laid = want


func make_room_for_margins() -> void:
	if has_pdf_pages() and not margins.now_laid().is_equal_approx(margins.laid):
		reflow_pdf_pages(true, true)


# back and forth between the margins before and after pages made room
func _take_margins(k: Array) -> void:
	margins.left = k[0]
	margins.right = k[1]
	margins.top = k[2]
	margins.bottom = k[3]
	margins.room = k[9]
	margins.laid = k[10]
	_margins_were = margins.key()


# All pages that can be seen with their margins; on: what to draw with
func _draw_margins(on: Node2D) -> void:
	_ensure_render_batches()
	var ro := _render_origin()
	var view := _visible_world_rect()
	var z := zoom
	var at := func(p: Vector2) -> Vector2: return (p - ro) * z
	margins.update_look(z, dark_mode)
	var moving := selection_drag_mode != 0 and selection_transform != Transform2D.IDENTITY
	var rng := _find_pdf_page_range(view.position.y - _pdf_max_page_h * margins.bottom, view.end.y + _pdf_max_page_h * margins.top)
	for i in range(rng.x, rng.y):
		var img := _cached_pdf_pages[i]
		var held := selected_images_map.has(img)
		if _sel_live_active and held or not is_zero_approx(img.rotation):
			continue
		var r := img.rect
		if moving and held:
			if not is_zero_approx(selection_transform.get_rotation()):
				continue
			r = _transform_rect(r, selection_transform)
		if view.intersects(margins.around(r)):
			margins.paint_page(on, r, view, at, z)


func has_pdf_pages() -> bool:
	for img in images:
		if img.is_pdf_document_page():
			return true
	return false


func set_pdf_dual_page(enabled: bool, reflow_existing: bool = true) -> void:
	pdf_dual_page = enabled
	if reflow_existing:
		reflow_pdf_pages(true)
	else:
		_refresh()


func set_images_locked(locked: bool) -> void:
	if images_locked == locked:
		return
	images_locked = locked
	mark_content_dirty()
	_update_selection_menu()
	tool_changed.emit()


func set_pdf_locked(locked: bool) -> void:
	if pdf_locked == locked:
		return
	pdf_locked = locked
	if locked and not selected_images.is_empty():
		var kept: Array[NoteImage] = []
		var removed := false
		for img in selected_images:
			if img.is_pdf_document_page():
				removed = true
			else:
				kept.append(img)
		if removed:
			if kept.is_empty() and selected_strokes.is_empty() and selected_texts.is_empty():
				_clear_selection()
			else:
				selected_images = kept
				_update_selection_maps()
				_recalculate_selection_bounds()
				_update_selection_menu()
				_refresh_selection_edit()
				if overlay != null:
					overlay.queue_redraw()
	mark_content_dirty()
	tool_changed.emit()


# Lays the PDF pages out again after a change of width, gap or pages per row.
# Everything on, beside and below a page goes with it and keeps its size next
# to it; room for pages between the PDF pages stays.
# only_margins: the pages stay as they are and just make room for the margins.
func reflow_pdf_pages(record_undo: bool = true, only_margins := false) -> void:
	var by_key: Dictionary = {}
	for img in images:
		if img.is_pdf_document_page():
			var key := img.get_pdf_group_key()
			if not by_key.has(key):
				by_key[key] = []
			by_key[key].append(img)
	if by_key.is_empty():
		_refresh()
		return
	var groups: Array[Dictionary] = []
	for key: String in by_key:
		groups.append(_pdf_group_now(by_key[key]))
	groups.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["area"].position.y < b["area"].position.y)

	# whose is what
	var things: Array = []          # [stroke, picture, text or outline entry, its page]
	for s in strokes:
		things.append([s, _pdf_page_for(groups, s.bounds)])
	for img in images:
		if not img.is_pdf_document_page():
			things.append([img, _pdf_page_for(groups, img.get_bounds())])
	for txt in texts:
		things.append([txt, _pdf_page_for(groups, txt.get_bounds())])
	var see := origin + view_px * 0.5 / maxf(0.001, zoom)
	var see_page := _pdf_page_for(groups, Rect2(see, Vector2.ZERO), false)
	var marks: Array = []
	for e in custom_outline:
		marks.append([e, _pdf_page_for(groups, Rect2(float(e.get("cx", 0.0)), float(e.get("top_y", e.get("cy", 0.0))) + 1.0, 0.0, 0.0), false)])

	var want := margins.now_laid()
	for i in groups.size():
		var g := groups[i]
		var area: Rect2 = g["area"]
		var y := area.position.y
		var above: Dictionary = {}
		for j in i:
			var end := (groups[j]["area"] as Rect2).end.y
			if end <= area.position.y + 1.0 and (above.is_empty() or end > (above["area"] as Rect2).end.y):
				above = groups[j]
		if not above.is_empty():
			var last: Dictionary = above["pages"][-1]
			y = (last["to"] as Rect2).position.y + (y - (last["from"] as Rect2).position.y) * float(last["k"])
			y += (want.w - margins.laid.w) * (last["to"] as Rect2).size.y + (want.z - margins.laid.z) * _row_tall(g["rows"][0])
		if only_margins:
			_spread_pdf_group(g, y, want - margins.laid)
		else:
			_place_pdf_group(g, y, want)
	margins.laid = want

	var img_records: Array = []
	for g in groups:
		for pg: Dictionary in g["pages"]:
			if not (pg["from"] as Rect2).is_equal_approx(pg["to"]):
				(pg["img"] as NoteImage).rect = pg["to"]
				img_records.append({"image": pg["img"], "old_rect": pg["from"], "new_rect": pg["to"]})
	var margins_before := _margins_were
	_margins_were = margins.key()
	if img_records.is_empty():
		mark_content_dirty()
		_refresh()
		return
	var moved: Array = []
	for t: Array in things + marks:
		var pg: Dictionary = t[1]
		var p0: Vector2 = pg["from"].position
		var p1: Vector2 = pg["to"].position
		if p0.is_equal_approx(p1) and is_equal_approx(float(pg["k"]), 1.0):
			continue
		var m := [t[0], p0, p1, float(pg["k"])]
		_move_with_page(m, false)
		moved.append(m)
	origin = (see_page["to"] as Rect2).position + (see - (see_page["from"] as Rect2).position) * float(see_page["k"]) - view_px * 0.5 / maxf(0.001, zoom)

	if record_undo:
		undo_stack.append({"type": "pdf_layout", "images": img_records, "moved": moved, "margins": [margins_before if margins_before.size() == _margins_were.size() else _margins_were, _margins_were]})
		redo_stack.clear()
	mark_content_dirty()
	_recalculate_selection_bounds()
	_invalidate_render_batches()
	_refresh()


# m: [what, where its page was, where it is now, how much larger]
func _move_with_page(m: Array, back: bool) -> void:
	var from: Vector2 = m[2] if back else m[1]
	var to: Vector2 = m[1] if back else m[2]
	var k: float = 1.0 / float(m[3]) if back else float(m[3])
	if m[0] is Dictionary:
		var e: Dictionary = m[0]
		e["cx"] = to.x + (float(e.get("cx", 0.0)) - from.x) * k
		for key in ["cy", "top_y"]:
			if e.has(key):
				e[key] = to.y + (float(e[key]) - from.y) * k
		if e.has("rect"):
			var r: Array = e["rect"]
			e["rect"] = [to.x + (r[0] - from.x) * k, to.y + (r[1] - from.y) * k, r[2] * k, r[3] * k]
		_custom_outline_ver += 1
		return
	if not is_equal_approx(k, 1.0):
		m[0].scale_around(from, Vector2(k, k))
	m[0].translate(to - from)


# The pages of one PDF from top to bottom, with the rows they are in now.
func _pdf_group_now(imgs: Array) -> Dictionary:
	var pages: Array[Dictionary] = []
	var area: Rect2 = imgs[0].rect
	var widths: Array[float] = []
	for img: NoteImage in imgs:
		pages.append({"img": img, "from": img.rect, "k": 1.0, "reach": 0.0, "side": 0.0, "extra": 0.0})
		area = area.merge(img.rect)
		widths.append(img.rect.size.x)
	widths.sort()
	pages.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: Vector2 = a["from"].position
		var pb: Vector2 = b["from"].position
		return pa.y < pb.y if absf(pa.y - pb.y) > 1.0 else pa.x < pb.x)
	var rows: Array = []
	var tops: PackedFloat32Array = []
	for pg in pages:
		var r: Rect2 = pg["from"]
		if not rows.is_empty():
			var before: Rect2 = rows[-1][-1]["from"]
			if absf(before.position.y - r.position.y) <= 1.0 and r.position.x >= before.end.x - 1.0:
				rows[-1].append(pg)
				continue
		rows.append([pg])
		tops.append(r.position.y)
	# the gap between pages that nothing was put between
	var gap := INF
	for i in rows.size() - 1:
		var d := tops[i + 1] - _row_end(rows[i]) - _margin_between(rows, i)
		if d >= -0.5:
			gap = minf(gap, d)
	if gap > 200.0:
		gap = clampf(pdf_page_gap, 0.0, 200.0)
	gap = maxf(gap, 0.0)
	var reach: PackedFloat32Array = []        # from where on things belong to a row, its upper margin included
	for i in rows.size():
		reach.append(tops[i] - margins.laid.z * _row_tall(rows[i]))
	return {"pages": pages, "rows": rows, "tops": tops, "from": reach, "area": area, "gap": gap, "usual": widths[widths.size() / 2]}


func _row_tall(row: Array) -> float:
	var h := 0.0
	for pg: Dictionary in row:
		h = maxf(h, (pg["from"] as Rect2).size.y)
	return h


# How much of the space below row i belongs to margins
func _margin_between(rows: Array, i: int) -> float:
	return margins.laid.w * _row_tall(rows[i]) + margins.laid.z * _row_tall(rows[i + 1])


# Moves the pages of a PDF apart by what the margins have grown (or together again).
func _spread_pdf_group(g: Dictionary, y: float, more: Vector4) -> void:
	var rows: Array = g["rows"]
	var by := y - float(g["tops"][0])
	for i in rows.size():
		if i > 0:
			by += more.w * _row_tall(rows[i - 1]) + more.z * _row_tall(rows[i])
		var dx := 0.0
		for j in rows[i].size():
			var pg: Dictionary = rows[i][j]
			var r: Rect2 = pg["from"]
			if j > 0:
				dx += more.y * (rows[i][j - 1]["from"] as Rect2).size.x + more.x * r.size.x
			pg["k"] = 1.0
			pg["to"] = Rect2(r.position + Vector2(dx, by), r.size)


func _row_end(row: Array) -> float:
	var y := -INF
	for pg: Dictionary in row:
		y = maxf(y, (pg["from"] as Rect2).end.y)
	return y


# The page that something belongs to: the one it is on, beside or below.
func _pdf_page_for(groups: Array[Dictionary], what: Rect2, note_reach := true) -> Dictionary:
	var c := what.get_center()
	var g := groups[0]
	if groups.size() > 1:
		var best := Vector2(INF, INF)
		for o in groups:
			var a: Rect2 = o["area"]
			var d := Vector2(maxf(0.0, maxf(a.position.y - 20.0 - c.y, c.y - a.end.y)), maxf(0.0, maxf(a.position.x - c.x, c.x - a.end.x)))
			if d < best:
				best = d
				g = o
	var tops: PackedFloat32Array = g["from"]
	var row: Array = g["rows"][maxi(0, tops.bsearch(c.y + minf(20.0, float(g["gap"]) * 0.5), false) - 1)]
	var pg: Dictionary = row[0]
	for i in range(1, row.size()):
		if (row[i]["from"] as Rect2).position.x - 8.0 - margins.laid.x * (row[i]["from"] as Rect2).size.x <= c.x:
			pg = row[i]
	if note_reach:
		var r: Rect2 = pg["from"]
		pg["side"] = maxf(pg["side"], what.end.x - r.end.x - margins.laid.y * r.size.x)
		if c.y > r.end.y:
			pg["reach"] = maxf(pg["reach"], what.end.y - r.end.y - margins.laid.w * r.size.y)
	return pg


# Room between two rows that is more than usual goes with the page that something was written under.
func _note_extras(g: Dictionary) -> void:
	var rows: Array = g["rows"]
	for i in rows.size() - 1:
		var extra := float(g["tops"][i + 1]) - _row_end(rows[i]) - float(g["gap"]) - _margin_between(rows, i)
		if extra > 1.0:
			var at: Dictionary = rows[i][-1]
			for pg: Dictionary in rows[i]:
				if pg["reach"] > at["reach"]:
					at = pg
				if pg["reach"] > float(g["gap"]):
					pg["extra"] = extra
			at["extra"] = extra


# g with "two" in it: the pages were put in another order (see page_order.gd) and keep their size.
func _place_pdf_group(g: Dictionary, y: float, want := Vector4.ZERO) -> void:
	var pages: Array[Dictionary] = g["pages"]
	var rows: Array = g["rows"]
	var same := g.has("two")
	var two: bool = g.get("two", pdf_dual_page) and pages.size() > 1
	var cover: bool = g.get("cover", pdf_cover_alone) and pages.size() > 1
	var target: float = g["usual"] if same else clampf(pdf_page_width, 300.0, 2000.0)
	var row_gap: float = g["gap"] if same else clampf(pdf_page_gap, 0.0, 200.0)
	var col_gap := clampf(pdf_column_gap, 0.0, 200.0)
	if not same:
		_note_extras(g)
	var center: float = (rows[0][0]["from"] as Rect2).get_center().x
	for row: Array in rows:
		if row.size() > 1:
			center = (row[0].get("was", row[0]["from"]) as Rect2).end.x + col_gap * 0.5
			break
	for pg in pages:
		var r: Rect2 = pg["from"]
		if same:
			pg["k"] = target * float(pg["rel"]) / maxf(1.0, r.size.x)
			pg["to"] = Rect2(Vector2.ZERO, r.size * float(pg["k"]))
			continue
		# much wider or narrower pages stay so
		var rel := r.size.x / float(g["usual"])
		if absf(rel - 1.0) < 0.25:
			rel = 1.0
		var base: Vector2 = (pg["img"] as NoteImage).pdf_base_size
		var w := target * rel
		pg["k"] = w / maxf(1.0, r.size.x)
		var tall := r.size.y / maxf(1.0, r.size.x)
		if base.x > 0.0 and absf(base.y / base.x - tall) > 0.02:   # was stretched
			tall = base.y / base.x
		pg["to"] = Rect2(0.0, 0.0, w, w * tall)
	var i := 0
	while i < pages.size():
		var left := pages[i]
		var a: Rect2 = left["to"]
		var h := a.size.y * (1.0 + want.w) + float(left["extra"]) * float(left["k"])
		var pair := two and not (i == 0 and cover) and i + 1 < pages.size()
		if i > 0:
			y += want.z * (maxf(a.size.y, (pages[i + 1]["to"] as Rect2).size.y) if pair else a.size.y)
		if not two or (i == 0 and cover):
			a.position = Vector2(center - a.size.x * 0.5, y)
			i += 1
		else:
			a.position = Vector2(center - col_gap * 0.5 - a.size.x, y)
			if i + 1 < pages.size():
				var right := pages[i + 1]
				var b: Rect2 = right["to"]
				var side := float(left["side"]) * float(left["k"])
				b.position = Vector2(center + col_gap * 0.5 + (side + 20.0 if side > 20.0 else 0.0) + want.y * a.size.x + want.x * b.size.x, y)
				right["to"] = b
				h = maxf(h, b.size.y * (1.0 + want.w) + float(right["extra"]) * float(right["k"]))
			i += 2
		left["to"] = a
		y += h + row_gap


func import_pdf_pages(pages: Array[Image]) -> void:
	if pages.is_empty():
		return

	# Determine Y position: if content already exists, place below it
	var start_y := 0.0
	if not draw_order.is_empty():
		var max_y := -999999.0
		var has_content := false
		for item in draw_order:
			if item is Stroke:
				max_y = maxf(max_y, item.bounds.position.y + item.bounds.size.y)
				has_content = true
			elif item is NoteImage:
				var b = item.get_bounds()
				max_y = maxf(max_y, b.position.y + b.size.y)
				has_content = true
			elif item is NoteText:
				var tb = item.get_bounds()
				max_y = maxf(max_y, tb.position.y + tb.size.y)
				has_content = true
		if has_content:
			start_y = max_y + 60.0

	var target_w := clampf(pdf_page_width, 300.0, 2000.0)
	var doc_id := "pdf_pages_%d_%d" % [Time.get_unix_time_from_system(), randi() % 10000]
	var new_page_items: Array[NoteImage] = []

	for i in range(pages.size()):
		var img := pages[i]
		var aspect := float(img.get_height()) / float(maxi(1, img.get_width()))
		var page_h := target_w * aspect

		var note_img := NoteImage.create_from_image(img, Vector2.ZERO, maxf(target_w, page_h))
		note_img.pdf_doc_id = doc_id
		note_img.pdf_page_index = i
		note_img.pdf_base_size = Vector2(float(img.get_width()), float(img.get_height()))
		note_img.rect = Rect2(0.0, 0.0, target_w, page_h)

		images.append(note_img)
		draw_order.append(note_img)
		new_page_items.append(note_img)

	_layout_pdf_group(new_page_items, start_y, 0.0)

	if auto_select_inserted and not pdf_locked:
		selected_strokes.clear()
		selected_texts.clear()
		selected_images = new_page_items
		_recalculate_selection_bounds()
	else:
		_clear_selection()

	undo_stack.append({
		"type": "paste_selection",
		"strokes": [],
		"images": new_page_items.duplicate(),
		"texts": []
	})
	redo_stack.clear()
	_invalidate_render_batches()
	_refresh()
	
func _add_image(img: Image, world_pos: Vector2, source_path: String = "", was_resized: bool = false, world_size: Vector2 = Vector2.ZERO, force_select: bool = false, skip_mipmap: bool = false, is_opaque: bool = false) -> void:
	var prep_resized := was_resized
	if not was_resized and not skip_mipmap and img != null and not img.is_empty():
		prep_resized = _resize_and_mipmap_image(img)
	var item := _create_note_image_item(img, world_pos, source_path, prep_resized, 0, world_size, is_opaque)

	if auto_select_inserted or force_select:
		selected_strokes.clear()
		selected_texts.clear()
		selected_images = [item]
		current_tool = Tool.LASSO_SELECT
		_recalculate_selection_bounds()
		tool_changed.emit()
	else:
		_clear_selection()
	undo_stack.append({"type": "add_image", "image": item})
	redo_stack.clear()
	_invalidate_render_batches()
	_refresh()


func _begin_vspace_drag(screen_p: Vector2) -> void:
	_clear_selection()
	vspace_active = true
	vspace_start_y = to_world(screen_p).y
	vspace_cur_y = vspace_start_y
	selected_strokes.clear()
	selected_images.clear()
	selected_texts.clear()
	for s in strokes:
		if s.bounds.position.y >= vspace_start_y:
			selected_strokes.append(s)
	for txt in texts:
		if txt.get_bounds().position.y >= vspace_start_y:
			selected_texts.append(txt)
	for img in images:
		if not img.is_pdf_document_page() and img.get_bounds().position.y >= vspace_start_y:
			selected_images.append(img)
	_update_selection_maps()
	if not selected_strokes.is_empty():
		_detach_selected_strokes_for_edit()
	selection_drag_mode = 1
	selection_move_offset = Vector2.ZERO
	selection_transform = Transform2D.IDENTITY
	_update_selection_menu()
	overlay.queue_redraw()


func _update_vspace_drag(screen_p: Vector2) -> void:
	if not vspace_active:
		return
	vspace_cur_y = to_world(screen_p).y
	var dy := vspace_cur_y - vspace_start_y
	selection_move_offset = Vector2(0.0, dy)
	selection_transform = Transform2D.IDENTITY.translated(selection_move_offset)
	_schedule_selection_edit()
	overlay.queue_redraw()


func _end_vspace_drag(screen_p: Vector2) -> void:
	if not vspace_active:
		return
	vspace_cur_y = to_world(screen_p).y
	var dy := vspace_cur_y - vspace_start_y
	var v_strokes := selected_strokes.duplicate()
	var v_images := selected_images.duplicate()
	var v_texts := selected_texts.duplicate()
	var moved := absf(dy) >= 1.0 and (not v_strokes.is_empty() or not v_images.is_empty() or not v_texts.is_empty())
	if moved:
		var delta := Vector2(0.0, dy)
		for s: Stroke in v_strokes:
			s.translate(delta)
		for img: NoteImage in v_images:
			img.translate(delta)
		for txt: NoteText in v_texts:
			txt.translate(delta)
		undo_stack.append({
			"type": "vertical_space",
			"delta": delta,
			"strokes": v_strokes,
			"images": v_images,
			"texts": v_texts
		})
		redo_stack.clear()
		mark_content_dirty()
	_reattach_detached_selected_strokes()
	vspace_active = false
	selection_drag_mode = 0
	selection_transform = Transform2D.IDENTITY
	selection_move_offset = Vector2.ZERO
	_end_selection_live_proxy()
	_clear_selection()
	if moved:
		_invalidate_render_batches()
	_refresh()


func _cancel_vspace_drag() -> void:
	if not vspace_active:
		return
	_reattach_detached_selected_strokes()
	vspace_active = false
	selection_drag_mode = 0
	selection_transform = Transform2D.IDENTITY
	selection_move_offset = Vector2.ZERO
	_end_selection_live_proxy()
	_clear_selection()
	_refresh()


func _begin_screenshot_drag(screen_p: Vector2) -> void:
	var clamped := screen_p.clamp(Vector2.ZERO, view_px)
	screenshot_drag_active = true
	screenshot_start_screen = clamped
	screenshot_cur_screen = clamped


func _update_screenshot_drag(screen_p: Vector2) -> void:
	screenshot_cur_screen = screen_p.clamp(Vector2.ZERO, view_px)
	overlay.queue_redraw()


func _end_screenshot_drag(screen_p: Vector2) -> void:
	screenshot_cur_screen = screen_p.clamp(Vector2.ZERO, view_px)
	screenshot_drag_active = false
	overlay.queue_redraw()
	var sel_pos := screenshot_start_screen.min(screenshot_cur_screen).floor().clamp(Vector2.ZERO, view_px)
	var sel_end := screenshot_start_screen.max(screenshot_cur_screen).ceil().clamp(Vector2.ZERO, view_px)
	var sel_r := Rect2(sel_pos, sel_end - sel_pos)
	if sel_r.size.x < 8.0 or sel_r.size.y < 8.0 or _screenshot_capturing:
		return
	var more := sel_r
	if Tuning.snap_more > 0.5:
		var room := maxf(sel_r.size.x, sel_r.size.y) * Tuning.snap_room
		more = sel_r.grow(room).intersection(Rect2(Vector2.ZERO, view_px))
		more = Rect2(more.position.ceil(), more.end.floor() - more.position.ceil())
	if shot_shares:
		shot_shares = false
		share_requested.emit("area", Rect2(to_world(sel_r.position), sel_r.size / zoom))
		return
	_capture_and_insert_screenshot(more, sel_r)


func _build_light_mode_hl_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _shared_km_shader
	mat.set_shader_parameter("mixbox_lut", _shared_mixbox_lut)
	if hl_composite != null and hl_composite.material is ShaderMaterial:
		var src_mat := hl_composite.material as ShaderMaterial
		var cnt := int(src_mat.get_shader_parameter("active_count"))
		mat.set_shader_parameter("active_count", cnt)
		for i in range(mini(8, cnt)):
			mat.set_shader_parameter("mask_%d" % i, src_mat.get_shader_parameter("mask_%d" % i))
			mat.set_shader_parameter("col_%d" % i, src_mat.get_shader_parameter("col_%d" % i))
	return mat


func _draw_light_mode_capture_base(node: Node2D, sel_origin: Vector2, world_rect: Rect2) -> void:
	_ensure_render_batches()
	var ro := _render_origin()
	var base_off := -ro * zoom - sel_origin
	node.draw_set_transform(base_off, 0.0, Vector2(zoom, zoom))
	for s: Stroke in _bg_hl_strokes:
		if world_rect.intersects(s.bounds):
			s.ensure_mesh()
			if s.has_geometry():
				node.draw_mesh(s.mesh, null, Transform2D.IDENTITY, Color(s.color.r, s.color.g, s.color.b, s.opacity))
	for img: NoteImage in _ordered_images:
		if not img.is_pdf_document_page():
			continue
		if world_rect.intersects(img.get_bounds()) and img.texture != null:
			if is_zero_approx(img.rotation):
				node.draw_texture_rect(img.texture, img.rect, false)
				if img.pdf_tile_tex != null:
					var part := img.pdf_tile_uv_rect
					node.draw_texture_rect(img.pdf_tile_tex, Rect2(img.rect.position + part.position * img.rect.size, part.size * img.rect.size), false)
			else:
				node.draw_set_transform((img.rect.get_center() - ro) * zoom - sel_origin, img.rotation, Vector2(zoom, zoom))
				node.draw_texture_rect(img.texture, Rect2(-img.rect.size * 0.5, img.rect.size), false)
				node.draw_set_transform(base_off, 0.0, Vector2(zoom, zoom))
	for img: NoteImage in _ordered_images:
		if img.is_pdf_document_page():
			continue
		if world_rect.intersects(img.get_bounds()) and img.texture != null:
			if is_zero_approx(img.rotation):
				node.draw_texture_rect(img.texture, img.rect, false)
			else:
				node.draw_set_transform((img.rect.get_center() - ro) * zoom - sel_origin, img.rotation, Vector2(zoom, zoom))
				node.draw_texture_rect(img.texture, Rect2(-img.rect.size * 0.5, img.rect.size), false)
				node.draw_set_transform(base_off, 0.0, Vector2(zoom, zoom))


## What the screen shows in `sel_r`, put together from the layers of the page in a viewport of its own.
## It is there once a frame was drawn. In dark mode it is the light page all the same, except as_seen.
func _screen_part(sel_r: Rect2, shown: Rect2, as_seen := false) -> SubViewport:
	var turned := dark_mode and not as_seen
	var sx := float(viewport.size.x) / maxf(1.0, view_px.x)
	var sy := float(viewport.size.y) / maxf(1.0, view_px.y)
	var raw_w := maxf(2.0, sel_r.size.x * sx)
	var raw_h := maxf(2.0, sel_r.size.y * sy)
	var max_cap_side := 1536.0 if (OS.get_name() == "iOS" or OS.get_name() == "Android") else 2048.0
	# The room around it doesn't cost the snapshot itself any sharpness.
	var max_side := maxf(shown.size.x * sx, shown.size.y * sy)
	var k := (max_cap_side / max_side) if max_side > max_cap_side else 1.0
	var out_w := maxi(2, roundi(raw_w * k))
	var out_h := maxi(2, roundi(raw_h * k))
	var world_rect := Rect2(to_world(sel_r.position), sel_r.size / zoom)

	var cap_vp := SubViewport.new()
	cap_vp.size = Vector2i(out_w, out_h)
	cap_vp.size_2d_override = Vector2i(maxi(1, roundi(sel_r.size.x)), maxi(1, roundi(sel_r.size.y)))
	cap_vp.size_2d_override_stretch = true
	cap_vp.transparent_bg = false
	cap_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

	if turned:
		var cap_grid_mat := ShaderMaterial.new()
		cap_grid_mat.shader = _shared_grid_shader
		cap_grid_mat.set_shader_parameter("paper_col", paper_color)
		cap_grid_mat.set_shader_parameter("grid_col", grid_color)
		cap_grid_mat.set_shader_parameter("grid_type_u", int(grid_type))
		cap_grid_mat.set_shader_parameter("step_world", maxf(4.0, grid_spacing))
		cap_grid_mat.set_shader_parameter("line_scale", grid_line_scale)
		cap_grid_mat.set_shader_parameter("view_origin", _render_origin())
		cap_grid_mat.set_shader_parameter("view_zoom", zoom)
		cap_grid_mat.set_shader_parameter("view_size", view_px.max(Vector2.ONE))
		var cap_grid := ColorRect.new()
		cap_grid.color = Color.WHITE
		cap_grid.material = cap_grid_mat
		cap_grid.position = -sel_r.position
		cap_grid.size = view_px
		cap_vp.add_child(cap_grid)

		if margins.any():
			var cap_margins := Node2D.new()
			var cap_mat: ShaderMaterial = margins.own_material()
			margins.update_look(zoom, false, cap_mat)
			cap_margins.material = cap_mat
			var cap_at := func(p: Vector2) -> Vector2: return (p - _render_origin()) * zoom - sel_r.position
			cap_margins.draw.connect(func():
				for pi: NoteImage in _cached_pdf_pages:
					if is_zero_approx(pi.rotation) and world_rect.intersects(margins.around(pi.rect)):
						margins.paint_page(cap_margins, pi.rect, world_rect, cap_at, zoom)
			)
			cap_vp.add_child(cap_margins)

		var cap_base_node := Node2D.new()
		cap_base_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		cap_base_node.draw.connect(func(): _draw_light_mode_capture_base(cap_base_node, sel_r.position, world_rect))
		cap_vp.add_child(cap_base_node)
		cap_base_node.queue_redraw()
	else:
		var cap_base := TextureRect.new()
		cap_base.texture = viewport.get_texture()
		cap_base.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cap_base.stretch_mode = TextureRect.STRETCH_SCALE
		cap_base.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		cap_base.position = -sel_r.position
		cap_base.size = view_px
		cap_vp.add_child(cap_base)

	if hl_composite != null and hl_composite.visible:
		var cap_hl := ColorRect.new()
		cap_hl.color = Color.WHITE
		cap_hl.material = _build_light_mode_hl_material() if turned else hl_composite.material
		cap_hl.position = -sel_r.position
		cap_hl.size = view_px
		cap_vp.add_child(cap_hl)

	if ink_shown != null and ink_viewport != null:
		var cap_ink := TextureRect.new()
		cap_ink.texture = ink_viewport.get_texture()
		cap_ink.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cap_ink.stretch_mode = TextureRect.STRETCH_SCALE
		cap_ink.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		cap_ink.material = _ink_dark_mat if as_seen and dark_mode else _ink_light_mat
		cap_ink.position = -sel_r.position
		cap_ink.size = view_px
		cap_vp.add_child(cap_ink)
	return cap_vp


## A part of the page as a picture, taken from the screen. Null if it can't be had.
func picture_from_screen(world: Rect2) -> Image:
	if viewport == null or view_px.x <= 1.0:
		return null
	if _ink_rough:
		_chunk_force_sync = true
		_refresh()
		await RenderingServer.frame_post_draw
		_chunk_force_sync = false
	await _light_pages(world)
	var r := Rect2(to_screen(world.position), world.size * zoom)
	var vp := _screen_part(r, r)
	var px := vp.size
	add_child(vp)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return null
	var got: Array = []
	var asked := false
	var rd := RenderingServer.get_rendering_device()
	if rd != null:
		var t := RenderingServer.texture_get_rd_texture(vp.get_texture().get_rid())
		if t.is_valid() and rd.texture_get_format(t).format == RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM:
			asked = rd.texture_get_data_async(t, 0, func(data: PackedByteArray): got.append(data)) == OK
	var n := 0
	while asked and got.is_empty() and n < 30 and is_inside_tree():
		n += 1
		await get_tree().process_frame
	var im: Image = null
	if not got.is_empty() and (got[0] as PackedByteArray).size() == px.x * px.y * 4:
		im = Image.create_from_data(px.x, px.y, false, Image.FORMAT_RGBA8, got[0])
	elif is_instance_valid(vp):
		im = vp.get_texture().get_image()
	if is_instance_valid(vp):
		vp.queue_free()
	return im


## How many pixels of the screen one unit of the page has.
func sharpness() -> float:
	return zoom * float(viewport.size.x) / maxf(1.0, view_px.x) if viewport != null else zoom


# Takes `sel_r` of the screen, but shows only `shown` of it.
func _capture_and_insert_screenshot(sel_r: Rect2, shown: Rect2) -> void:
	if _ink_rough:
		# Some ink here is still being built. Ink elsewhere on the page can take its time.
		_chunk_force_sync = true
		_refresh()
		await RenderingServer.frame_post_draw
		_chunk_force_sync = false
	await _light_pages(Rect2(to_world(sel_r.position), sel_r.size / zoom))
	if viewport == null or view_px.x <= 1.0 or view_px.y <= 1.0:
		return
	_screenshot_capturing = true
	var world_rect := Rect2(to_world(sel_r.position), sel_r.size / zoom)
	var cap_vp := _screen_part(sel_r, shown)
	var out_w := cap_vp.size.x
	var out_h := cap_vp.size.y
	add_child(cap_vp)
	# In dark mode a second one, the way it looks right now: no guess could turn all of it dark like the page is.
	var night_vp: SubViewport = null
	if dark_mode and _dark_stamp == _look_new:
		night_vp = _screen_part(sel_r, shown, true)
		add_child(night_vp)
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
	_screenshot_capturing = false
	_snap_until = 0
	if not is_inside_tree() or not is_instance_valid(cap_vp):
		return
	# It is on the page right away, straight from the graphics card. The picture itself is fetched, made
	# smaller for far zooms and saved in the background.
	var fresh: Texture2D = cap_vp.get_texture()
	fresh.set_meta("parts", [])
	var item := NoteImage.new()
	item.rect = Rect2(world_rect.position + Vector2(14.0, 14.0) / zoom, world_rect.size)
	item.snap = Rect2((shown.position - sel_r.position) / sel_r.size, shown.size / sel_r.size)
	if shown != sel_r:
		item.crop = item.snap
		item.rect = Rect2(item.rect.position + item.snap.position * item.rect.size, item.snap.size * item.rect.size)
	item.texture = NoteImage.part_of(fresh, item.crop)
	item.rel_path = _get_note_assets_rel_dir() + "/img_%d_%d.jpg" % [Time.get_unix_time_from_system(), Time.get_ticks_usec() % 10000000]
	item.layer_id = _open_layer_id()
	var at := 0
	while at < draw_order.size() and draw_order[at] is NoteImage:
		at += 1
	images.append(item)
	draw_order.insert(at, item)
	_snap_jobs.append({"vp": cap_vp, "tex": fresh, "path": _get_note_assets_dir().path_join(item.rel_path.get_file()), "size": Vector2i(out_w, out_h)})
	_fetch_snap(_snap_jobs[-1])
	if is_instance_valid(night_vp):
		var seen: Texture2D = night_vp.get_texture()
		seen.set_meta("parts", [])
		item.night = NoteImage.part_of(seen, Rect2(0, 0, 1, 1))
		item.night_look = night_id()
		_snap_jobs.append({"vp": night_vp, "tex": seen, "path": NoteImage.night_path(_snap_jobs[-1]["path"]), "size": night_vp.size})
		_fetch_snap(_snap_jobs[-1])
	_clear_selection()
	selected_images = [item]
	_update_selection_maps()
	current_tool = Tool.LASSO_SELECT
	_recalculate_selection_bounds()
	tool_changed.emit()
	undo_stack.append({"type": "add_image", "image": item})
	redo_stack.clear()
	mark_content_dirty()
	_pictures_changed()


## Only pictures changed. The ink stays as it is, which matters on full pages.
func _pictures_changed() -> void:
	_note_tall_dirty = true
	if _batches_dirty:
		_refresh()
		return
	_rebuild_ordered_images()
	_cached_draw_order_size = draw_order.size()
	_refresh_erase_mask(1)
	_update_selection_menu()


# ---- Snapshots on their way from the graphics card

var _snap_jobs: Array = []


func _fetch_snap(job: Dictionary) -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd != null:
		var t := RenderingServer.texture_get_rd_texture((job["tex"] as Texture2D).get_rid())
		if t.is_valid() and rd.texture_get_format(t).format == RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM:
			# Without waiting for the graphics card
			if rd.texture_get_data_async(t, 0, _snap_fetched.bind(job)) == OK:
				return
	_snap_fetched(PackedByteArray(), job)


func _snap_fetched(data: PackedByteArray, job: Dictionary) -> void:
	if job.has("img") or not _snap_jobs.has(job):
		return
	var s: Vector2i = job["size"]
	if data.size() == s.x * s.y * 4:
		job["data"] = data
	else:
		job["img"] = _read_snap(job)
	job["task"] = WorkerThreadPool.add_task(_prepare_snap.bind(job))
	_bg_save_tasks.append(job["task"])


func _read_snap(job: Dictionary) -> Image:
	var im: Image = null
	if is_instance_valid(job["vp"]):
		im = (job["tex"] as Texture2D).get_image()
	if im == null or im.is_empty():
		im = Image.create((job["size"] as Vector2i).x, (job["size"] as Vector2i).y, false, Image.FORMAT_RGBA8)
		im.fill(paper_color)
	return im


# In the background: the smaller versions for far zooms, then the file.
func _prepare_snap(job: Dictionary) -> void:
	var im: Image = job.get("img")
	if im == null:
		var s: Vector2i = job["size"]
		im = Image.create_from_data(s.x, s.y, false, Image.FORMAT_RGBA8, job["data"])
		job.erase("data")
	var file := im.duplicate() as Image
	im.generate_mipmaps()
	job["img"] = im
	_snap_arrived.call_deferred(job)
	_write_snap(file, job["path"])


static func _write_snap(im: Image, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := path.get_basename() + ".part.jpg"
	if im.save_jpg(tmp, 0.88) == OK:
		DirAccess.rename_absolute(tmp, path)


# From now on the snapshot is a picture like any other.
func _snap_arrived(job: Dictionary) -> void:
	if not _snap_jobs.has(job):
		return
	_snap_jobs.erase(job)
	var old: Texture2D = job["tex"]
	var tex := ImageTexture.create_from_image(job["img"])
	for part: AtlasTexture in old.get_meta("parts", []):
		part.atlas = tex
	old.remove_meta("parts")
	if is_instance_valid(job["vp"]):
		(job["vp"] as Node).queue_free()
	if is_inside_tree():
		_refresh_erase_mask(1)


# Before the note is saved or left, every snapshot has to be a file.
func _finish_snaps() -> void:
	for job: Dictionary in _snap_jobs.duplicate():
		if not job.has("task"):
			_snap_fetched(PackedByteArray(), job)


func arrange_selected_images_in_grid() -> void:
	if selected_images.size() < 2:
		return
	var old_images: Array = []
	var hs: Array[float] = []
	for img in selected_images:
		old_images.append({
			"image": img,
			"rect": img.rect,
			"rotation": img.rotation
		})
		hs.append(maxf(24.0, img.rect.size.y))
	hs.sort()
	var target_h := hs[hs.size() / 2]
	var anchor := selection_rect.get_center() if selection_rect.has_area() else selected_images[0].rect.get_center()
	var gap := clampf(target_h * 0.06, 8.0 / zoom, 32.0 / zoom)
	_arrange_images_in_grid(selected_images, anchor, target_h, gap)

	var new_images: Array = []
	for img in selected_images:
		new_images.append({
			"image": img,
			"rect": img.rect,
			"rotation": img.rotation
		})

	undo_stack.append({
		"type": "transform",
		"old_strokes": [],
		"old_images": old_images,
		"old_texts": [],
		"new_strokes": [],
		"new_images": new_images,
		"new_texts": []
	})
	redo_stack.clear()
	_recalculate_selection_bounds()
	_invalidate_render_batches()
	_refresh()


func select_whole_pdf_for_selection() -> void:
	if pdf_locked:
		return
	var doc_keys := {}
	for img in selected_images:
		if img.is_pdf_document_page():
			doc_keys[img.get_pdf_group_key()] = true
	if doc_keys.is_empty():
		return

	var re_mask := _reattach_detached_selected_strokes()
	if re_mask != 0:
		_refresh_erase_mask(re_mask)
	selected_strokes.clear()
	selected_texts.clear()
	var whole_pdf_images: Array[NoteImage] = []
	for img in images:
		if img.is_pdf_document_page() and doc_keys.has(img.get_pdf_group_key()):
			whole_pdf_images.append(img)
	selected_images = whole_pdf_images
	_update_selection_maps()
	_recalculate_selection_bounds()
	_update_selection_menu()
	_refresh_selection_edit()
	if overlay != null:
		overlay.queue_redraw()


# ---------------------------------------------------------------- Undo / Redo
static func _is_same_file(a: String, b: String) -> bool:
	return NotesManager._get_file_length(a) == NotesManager._get_file_length(b) and FileAccess.get_md5(a) == FileAccess.get_md5(b)


## Imports a PDF and goes to its first page. In a note with something in it, the pages come below everything else, where
## nobody would see them.
func import_pdf_here(path: String) -> void:
	var was_empty := draw_order.is_empty()
	var had := undo_stack.size()
	import_pdf_file(path)
	if undo_stack.size() > had:
		show_new_pages(undo_stack[-1].get("images", []), was_empty)


## The whole width of the first row of pages, in the middle of the window
func show_new_pages(pages: Array, at_once := true) -> void:
	if pages.is_empty() or view_px.x < 2.0:
		return
	var row: Rect2 = pages[0].rect
	for i in range(1, mini(4, pages.size())):
		if absf(pages[i].rect.position.y - row.position.y) < 2.0:
			row = row.merge(pages[i].rect)
	var fits := clampf((view_px.x - 24.0) / maxf(1.0, row.size.x), 0.05, 1.0)
	var z := fits if at_once else minf(zoom, fits) if zoom > fits or zoom < fits * 0.4 else zoom
	var to := Vector2(row.get_center().x - view_px.x * 0.5 / z, row.position.y - minf(90.0, view_px.y * 0.12) / z)
	if at_once:
		zoom = z
		origin = to
		_refresh()
		_update_pdf_pages()
	else:
		animate_view_to(to, z)


func import_pdf_file(pdf_source_path: String) -> void:
	var global_source := ProjectSettings.globalize_path(pdf_source_path)
	if not FileAccess.file_exists(global_source):
		return

	var assets_dir := _get_note_assets_dir()
	if not DirAccess.dir_exists_absolute(assets_dir):
		DirAccess.make_dir_recursive_absolute(assets_dir)

	var pdf_filename := NotesManager.resolve_import_filename(pdf_source_path).validate_filename().strip_edges()
	if pdf_filename.is_empty():
		pdf_filename = "imported.pdf"
	if pdf_filename.get_extension().to_lower() != "pdf":
		pdf_filename += ".pdf"
	var dest_pdf := assets_dir + "/" + pdf_filename
	var global_dest_pdf := ProjectSettings.globalize_path(dest_pdf)
	if global_source.simplify_path() != global_dest_pdf.simplify_path():
		# Another PDF of the same name must not take the place of one that is in the note already.
		var n := 2
		while FileAccess.file_exists(global_dest_pdf) and not _is_same_file(global_source, global_dest_pdf):
			pdf_filename = "%s (%d).pdf" % [dest_pdf.get_file().get_basename(), n]
			global_dest_pdf = ProjectSettings.globalize_path(assets_dir + "/" + pdf_filename)
			n += 1
		dest_pdf = assets_dir + "/" + pdf_filename
		if not FileAccess.file_exists(global_dest_pdf) and DirAccess.copy_absolute(global_source, global_dest_pdf) != OK:
			DirAccess.remove_absolute(global_dest_pdf)
			wants_to_say.emit("Can't copy this PDF into the note")
			return

	var rel_pdf := _get_note_assets_rel_dir() + "/" + pdf_filename

	# Determine Y position below existing content
	var start_y := 0.0
	if not draw_order.is_empty():
		var max_y := -999999.0
		var has_content := false
		for item in draw_order:
			if item is Stroke:
				max_y = maxf(max_y, item.bounds.position.y + item.bounds.size.y)
				has_content = true
			elif item is NoteImage:
				var b = item.get_bounds()
				max_y = maxf(max_y, b.position.y + b.size.y)
				has_content = true
			elif item is NoteText:
				var tb = item.get_bounds()
				max_y = maxf(max_y, tb.position.y + tb.size.y)
				has_content = true
		if has_content:
			start_y = max_y + 60.0

	var target_w := clampf(pdf_page_width, 300.0, 2000.0)
	var new_page_items: Array[NoteImage] = []
	var doc_id := rel_pdf + "_" + str(Time.get_unix_time_from_system())

	if PDFImporter.is_pdfium_available():
		var sizes := PDFImporter.get_all_page_sizes(global_dest_pdf)
		var placeholder_tex := NoteImage.get_pdf_placeholder_texture()
		for i in range(sizes.size()):
			var psize: Vector2 = sizes[i]
			if psize.x <= 0.0 or psize.y <= 0.0:
				continue
			var page_h := target_w * psize.y / maxf(1.0, psize.x)

			var item := NoteImage.new()
			item.is_pdf_page = true
			item.pdf_page_index = i
			item.pdf_doc_id = doc_id
			item.rel_path = rel_pdf
			item.pdf_global_path = global_dest_pdf
			item.pdf_base_size = psize
			item.pdf_thumb = null
			item.texture = placeholder_tex
			item.rect = Rect2(0.0, 0.0, target_w, page_h)

			images.append(item)
			draw_order.append(item)
			new_page_items.append(item)
	else:
		# Fallback if PDFium plugin is not yet enabled
		var pages := PDFImporter.fallback_render_pdf_to_images(dest_pdf)
		for i in range(pages.size()):
			var img := pages[i]
			var aspect := float(img.get_height()) / float(maxi(1, img.get_width()))
			var page_h := target_w * aspect
			
			# Save page as WebP
			var page_name := "page_%04d.webp" % (i + 1)
			img.save_webp(assets_dir + "/" + page_name, false, 0.85)

			var item := NoteImage.create_from_image(img, Vector2.ZERO, maxf(target_w, page_h))
			item.pdf_page_index = i
			item.pdf_doc_id = doc_id
			item.pdf_base_size = Vector2(float(img.get_width()), float(img.get_height()))
			item.rect = Rect2(0.0, 0.0, target_w, page_h)
			item.rel_path = _get_note_assets_rel_dir() + "/" + page_name

			images.append(item)
			draw_order.append(item)
			new_page_items.append(item)

	_layout_pdf_group(new_page_items, start_y, 0.0)

	if auto_select_inserted and not pdf_locked:
		selected_strokes.clear()
		selected_texts.clear()
		selected_images = new_page_items
		_recalculate_selection_bounds()
	else:
		_clear_selection()

	undo_stack.append({"type": "paste_selection", "strokes": [], "images": new_page_items.duplicate(), "texts": []})
	redo_stack.clear()
	_invalidate_render_batches()
	_refresh()
	if is_inside_tree() and not new_page_items.is_empty():
		_update_pdf_pages()

func _erase_from_back(arr: Array, target: Variant) -> void:
	for i in range(arr.size() - 1, -1, -1):
		if arr[i] == target:
			arr.remove_at(i)
			return


func _remove_text_from_batches(txt: NoteText) -> void:
	if _batches_dirty:
		return
	_drop_entry(txt)


func _mark_stroke_chunk_dirty(s: Stroke) -> int:
	var mask := _stroke_layer_mask(s)
	if _batches_dirty:
		return mask
	if _stroke_to_chunk.has(s):
		var ch: Dictionary = _stroke_to_chunk[s]
		_touch_chunk(ch)
		var cb: Rect2 = ch["bounds"]
		ch["bounds"] = s.bounds if cb.size == Vector2.ZERO else cb.merge(s.bounds)
		_grow_ink_block(ch)
	elif _detached_selected_strokes.has(s):
		pass
	elif s.is_highlighter and s.hl_layer != 0:
		pass
	else:
		_invalidate_render_batches()
	return mask


func _filter_remove_set(rm_set: Dictionary, do_strokes: bool, do_images: bool, do_texts: bool) -> void:
	if rm_set.is_empty():
		return
	if do_strokes:
		var kept_strokes: Array[Stroke] = []
		for s in strokes:
			if not rm_set.has(s):
				kept_strokes.append(s)
		strokes = kept_strokes
	if do_images:
		var kept_images: Array[NoteImage] = []
		for img in images:
			if not rm_set.has(img):
				kept_images.append(img)
		images = kept_images
	if do_texts:
		var kept_texts: Array[NoteText] = []
		for txt in texts:
			if not rm_set.has(txt):
				kept_texts.append(txt)
		texts = kept_texts
	var kept_order: Array = []
	for item in draw_order:
		if not rm_set.has(item):
			kept_order.append(item)
	draw_order = kept_order
	if not _batches_dirty:
		_cached_draw_order_size = draw_order.size()
		_cached_images_size = images.size()


func can_undo() -> bool:
	return text_editor.can_undo() or not undo_stack.is_empty() if _is_editing_text() else not undo_stack.is_empty()


func can_redo() -> bool:
	return text_editor.can_redo() if _is_editing_text() else not redo_stack.is_empty()


# Where things lie in the order of drawing: [[place, thing], ...]. Undo takes them out, and Redo has to put them back
# exactly there: a picture that was under the ink must not come back on top of it.
func _places_of(things: Array) -> Array:
	var left := {}
	for o in things:
		left[o] = true
	var out: Array = []
	var i := draw_order.size() - 1
	while i >= 0 and not left.is_empty():
		if left.erase(draw_order[i]):
			out.append([i, draw_order[i]])
		i -= 1
	out.reverse()
	return out


# These things were just added at the end. True if they had to go somewhere else.
func _put_at(places: Array) -> bool:
	var from := draw_order.size() - places.size()
	if places.is_empty() or from < 0:
		return false
	var fits := true
	for i in places.size():
		fits = fits and places[i][0] == from + i and draw_order[from + i] == places[i][1]
	if fits:
		return false
	draw_order.resize(from)
	for p: Array in places:
		draw_order.insert(mini(p[0], draw_order.size()), p[1])
	return true


func undo() -> void:
	if _is_editing_text():
		if text_editor.undo():
			return
		_commit_text_edit()
	if live != null or live_erasing or vspace_active or undo_stack.is_empty():
		return
	var a: Dictionary = undo_stack.pop_back()
	var mask := 0
	var need_full_rebuild := false
	match a["type"]:
		"dark_look":
			_take_dark_look(a["list"], 1)
		"crop":
			_take_crop(a["image"], a["old"])
			_clear_selection()
			mask |= 1
		"add_stroke":
			var s: Stroke = a["stroke"]
			a["places"] = _places_of([s])
			_erase_from_back(strokes, s)
			_erase_from_back(draw_order, s)
			mask |= _remove_stroke_from_batches(s)
		"add_image":
			var img: NoteImage = a["image"]
			a["places"] = _places_of([img])
			_erase_from_back(images, img)
			_erase_from_back(draw_order, img)
			_erase_from_back(_ordered_images, img)
			_img_lists_stale = true
			mask |= 1
		"add_text":
			var txt: NoteText = a["text"]
			a["places"] = _places_of([txt])
			_erase_from_back(texts, txt)
			_erase_from_back(draw_order, txt)
			_remove_text_from_batches(txt)
			selected_texts.erase(txt)
			_recalculate_selection_bounds()
			mask |= 4
		"edit_text":
			var txt: NoteText = a["text"]
			txt.color = a["old_color"]
			txt.font_size = a["old_size"]
			txt.max_width = a.get("old_max_w", txt.max_width)
			if a.has("old_runs"):
				txt.set_runs(a["old_runs"])
			else:
				txt.text = a.get("old_str", txt.text)
				txt.recalculate_size()
			_recalculate_selection_bounds()
			mask |= 4
		"ops":
			_clear_selection()
			mask |= _undo_ops(a["ops"])
		"erase_strokes":
			var items: Array = a["items"]
			for j in range(items.size() - 1, -1, -1):
				var s: Stroke = items[j][1]
				strokes.insert(items[j][0], s)
				draw_order.append(s)
				mask |= _append_stroke_to_batches(s)
		"partial_erase":
			strokes.assign(a["old_strokes"])
			draw_order = (a["old_order"] as Array).duplicate()
			if a.has("old_images"):
				images.assign(a["old_images"])
			if a.has("old_texts"):
				texts.assign(a["old_texts"])
			_clear_selection()
			need_full_rebuild = true
		"lasso_erase":
			var st_items: Array = a["strokes"]
			for j in range(st_items.size() - 1, -1, -1):
				var s: Stroke = st_items[j][1]
				strokes.insert(st_items[j][0], s)
				draw_order.append(s)
				mask |= _append_stroke_to_batches(s)
			var img_items: Array = a["images"]
			for j in range(img_items.size() - 1, -1, -1):
				var img: NoteImage = img_items[j][1]
				images.insert(img_items[j][0], img)
				draw_order.append(img)
				if not _batches_dirty:
					_ordered_images.append(img)
					_img_lists_stale = true
				mask |= 1
			var txt_items: Array = a.get("texts", [])
			for j in range(txt_items.size() - 1, -1, -1):
				var txt: NoteText = txt_items[j][1]
				texts.insert(txt_items[j][0], txt)
				draw_order.append(txt)
				if not _batches_dirty:
					_add_entry(txt)
				mask |= 4
		"transform":
			var s_data: Array = a["old_strokes"]
			for item in s_data:
				var s: Stroke = item["stroke"]
				s.points = item["points"].duplicate()
				s.widths = item["widths"].duplicate()
				if item.has("shape_type"):
					s.shape_type = item["shape_type"]
					s.shape_center = item["shape_center"]
					s.shape_half_size = item["shape_half_size"]
					s.shape_rotation = item["shape_rotation"]
					if item.has("shape_corner_radius"):
						s.shape_corner_radius = float(item["shape_corner_radius"])
					if item.has("arrow_head_scale"):
						s.arrow_head_scale = float(item["arrow_head_scale"])
					if item.has("shape_control_points"):
						s.shape_control_points = item["shape_control_points"].duplicate()
					if item.has("curve_closed"):
						s.curve_closed = bool(item["curve_closed"])
					if item.has("curve_corner_flags"):
						s.curve_corner_flags = (item["curve_corner_flags"] as PackedByteArray).duplicate()
					if item.has("coord_origin_frac"):
						s.coord_origin_frac = item["coord_origin_frac"]
					if item.has("grid_rows"):
						s.grid_rows = int(item["grid_rows"])
					if item.has("grid_cols"):
						s.grid_cols = int(item["grid_cols"])
					if item.has("grid_row_fracs"):
						s.grid_row_fracs = (item["grid_row_fracs"] as PackedFloat32Array).duplicate()
					if item.has("grid_col_fracs"):
						s.grid_col_fracs = (item["grid_col_fracs"] as PackedFloat32Array).duplicate()
					if item.has("grid_line_styles"):
						var gls_u: Dictionary = item["grid_line_styles"]
						s.grid_line_styles = {}
						for k_u in gls_u.keys():
							var v_u: Variant = gls_u[k_u]
							s.grid_line_styles[str(k_u)] = (v_u as Dictionary).duplicate() if v_u is Dictionary else v_u
				s.finalize()
				mask |= _mark_stroke_chunk_dirty(s)
			var i_data: Array = a["old_images"]
			for item in i_data:
				var img: NoteImage = item["image"]
				img.rect = item["rect"]
				img.rotation = item.get("rotation", 0.0)
			if not i_data.is_empty():
				mask |= 1
			var t_data: Array = a.get("old_texts", [])
			for item in t_data:
				var txt: NoteText = item["text"]
				txt.position = item["position"]
				txt.font_size = item["font_size"]
				txt.max_width = item.get("max_width", 0.0)
				txt.rotation = item.get("rotation", 0.0)
				if item.has("runs"):
					txt.set_runs(item["runs"])
				else:
					txt.recalculate_size()
			if not t_data.is_empty():
				mask |= 4
			_recalculate_selection_bounds()
		"group_objects":
			for ch in a["changes"]:
				ch["obj"].group_id = str(ch["old"])
			_update_selection_menu()
		"paste_selection":
			var st_arr: Array = a["strokes"]
			var im_arr: Array = a["images"]
			var tx_arr: Array = a.get("texts", [])
			a["places"] = _places_of(st_arr + im_arr + tx_arr)
			var rm_set: Dictionary = {}
			for s in st_arr:
				rm_set[s] = true
				mask |= _remove_stroke_from_batches(s)
			for img in im_arr:
				rm_set[img] = true
				_erase_from_back(_ordered_images, img)
				_img_lists_stale = true
				mask |= 1
			for txt in tx_arr:
				rm_set[txt] = true
				_remove_text_from_batches(txt)
				mask |= 4
			_filter_remove_set(rm_set, not st_arr.is_empty(), not im_arr.is_empty(), not tx_arr.is_empty())
			_clear_selection()
		"reorder":
			draw_order = (a["old_order"] as Array).duplicate()
			strokes.clear()
			images.clear()
			texts.clear()
			for h in a.get("old_hl", []):
				h["stroke"].hl_layer = h["layer"]
			for item in draw_order:
				if item is Stroke:
					strokes.append(item)
				elif item is NoteImage:
					images.append(item)
				elif item is NoteText:
					texts.append(item)
			_update_selection_maps()
			need_full_rebuild = true
		"color_change":
			for item in a["old_colors"]:
				var s: Stroke = item["stroke"]
				s.color = item["color"]
				if s.has_tones() or s.has_look():
					s._stale = true
				if s.is_highlighter and s.hl_layer == 0:
					need_full_rebuild = true
				else:
					mask |= _mark_stroke_chunk_dirty(s)
			var old_tcols: Array = a.get("old_text_colors", [])
			for item in old_tcols:
				var txt: NoteText = item["text"]
				txt.color = item["color"]
				if item.has("runs"):
					txt.set_runs(item["runs"])
			if not old_tcols.is_empty():
				mask |= 4
		"size_change":
			for item in a["old_widths"]:
				var s: Stroke = item["stroke"]
				s.widths = item["widths"].duplicate()
				if s.shape_type == "arrow" or s.shape_type == "coords":
					s.rebuild_shape_geometry(-1.0, false)
				else:
					s._recalculate_bounds()
					s._stale = true
				mask |= _mark_stroke_chunk_dirty(s)
			_recalculate_selection_bounds()
		"text_size_change":
			for item in a["old_sizes"]:
				var txt: NoteText = item["text"]
				txt.font_size = item["size"]
				if item.has("runs"):
					txt.set_runs(item["runs"])
				else:
					txt.recalculate_size()
			_recalculate_selection_bounds()
			mask |= 4
		"look_change":
			mask |= _set_looks(a["list"], 1)
		"opacity_change":
			for item in a["old_ops"]:
				item["stroke"].opacity = item["opacity"]
			need_full_rebuild = true
		"dash_change":
			for item in a["old_states"]:
				var s: Stroke = item["stroke"]
				s.is_dashed = item["dashed"]
				s._stale = true
				mask |= _mark_stroke_chunk_dirty(s)
		"arrow_head_change":
			for item in a["old_states"]:
				var s: Stroke = item["stroke"]
				s.arrow_head_scale = float(item["scale"])
				s.arrow_head_style = int(item["style"])
				if item.has("cps"):
					s.shape_control_points = (item["cps"] as PackedVector2Array).duplicate()
				s.rebuild_shape_geometry(-1.0, false)
				mask |= _mark_stroke_chunk_dirty(s)
			_recalculate_selection_bounds()
		"fill_opacity_change":
			for item in a["old_ops"]:
				var s: Stroke = item["stroke"]
				s.fill_alpha = float(item["fill_alpha"])
				s._stale = true
				mask |= _mark_stroke_chunk_dirty(s)
		"corner_radius_change":
			for item in a["old_radii"]:
				var s: Stroke = item["stroke"]
				s.shape_corner_radius = float(item["radius"])
				s.rebuild_shape_geometry(-1.0, false)
				if s.is_highlighter:
					need_full_rebuild = true
				else:
					mask |= _mark_stroke_chunk_dirty(s)
			_recalculate_selection_bounds()
		"coords_change":
			for item in a["old_states"]:
				var s: Stroke = item["stroke"]
				s.coord_axes_mode = int(item["axes_mode"])
				s.coord_arrows = int(item["arrows"])
				s.coord_ticks = bool(item["ticks"])
				s.coord_grid = bool(item["grid"])
				s.coord_tick_step = float(item["tick_step"])
				s.coord_origin_frac = item["origin_frac"]
				s.rebuild_shape_geometry(-1.0, false)
				mask |= _mark_stroke_chunk_dirty(s)
			_recalculate_selection_bounds()
		"page_order":
			PageOrder.turn_back(self, a, true)
			need_full_rebuild = true
		"pdf_layout":
			for item in a["images"]:
				item["image"].rect = item["old_rect"]
			for m: Array in a["moved"]:
				_move_with_page(m, true)
			if a.has("margins"):
				_take_margins(a["margins"][0])
			_recalculate_selection_bounds()
			need_full_rebuild = true
		"vertical_space":
			var v_delta: Vector2 = a["delta"]
			for s: Stroke in a["strokes"]:
				s.translate(-v_delta)
			for img: NoteImage in a["images"]:
				img.translate(-v_delta)
			for txt: NoteText in a["texts"]:
				txt.translate(-v_delta)
			_clear_selection()
			need_full_rebuild = true
		"layers_state":
			_clear_selection()
			_restore_layers_snapshot(a["old"])
			if (a["old"] as Dictionary).has("order"):
				need_full_rebuild = true
			else:
				_show_layers()

	redo_stack.append(a)
	mark_content_dirty()
	if need_full_rebuild or _batches_dirty:
		_invalidate_render_batches()
		_refresh()
	else:
		_refresh_erase_mask(mask)
		_update_selection_menu()
		_update_text_format_menu()


func redo() -> void:
	if _is_editing_text():
		text_editor.redo()
		return
	if live != null or live_erasing or vspace_active or redo_stack.is_empty():
		return
	var a: Dictionary = redo_stack.pop_back()
	var mask := 0
	var need_full_rebuild := false
	match a["type"]:
		"dark_look":
			_take_dark_look(a["list"], 2)
		"crop":
			_take_crop(a["image"], a["new"])
			_clear_selection()
			mask |= 1
		"add_stroke":
			var s: Stroke = a["stroke"]
			strokes.append(s)
			draw_order.append(s)
			mask |= _append_stroke_to_batches(s)
			need_full_rebuild = _put_at(a.get("places", []))
		"add_image":
			var img: NoteImage = a["image"]
			images.append(img)
			draw_order.append(img)
			if not _batches_dirty:
				_ordered_images.append(img)
				_img_lists_stale = true
			mask |= 1
			need_full_rebuild = _put_at(a.get("places", []))
		"add_text":
			var txt: NoteText = a["text"]
			texts.append(txt)
			draw_order.append(txt)
			if not _batches_dirty:
				_add_entry(txt)
			mask |= 4
			need_full_rebuild = _put_at(a.get("places", []))
		"edit_text":
			var txt: NoteText = a["text"]
			txt.color = a["new_color"]
			txt.font_size = a["new_size"]
			txt.max_width = a.get("new_max_w", txt.max_width)
			if a.has("new_runs"):
				txt.set_runs(a["new_runs"])
			else:
				txt.text = a.get("new_str", txt.text)
				txt.recalculate_size()
			_recalculate_selection_bounds()
			mask |= 4
		"ops":
			_clear_selection()
			mask |= _redo_ops(a["ops"])
		"erase_strokes":
			var rm_set: Dictionary = {}
			for it in a["items"]:
				var s: Stroke = it[1]
				rm_set[s] = true
				mask |= _remove_stroke_from_batches(s)
			_filter_remove_set(rm_set, true, false, false)
		"partial_erase":
			strokes.assign(a["new_strokes"])
			draw_order = (a["new_order"] as Array).duplicate()
			if a.has("new_images"):
				images.assign(a["new_images"])
			if a.has("new_texts"):
				texts.assign(a["new_texts"])
			_clear_selection()
			need_full_rebuild = true
		"lasso_erase":
			var st_items: Array = a["strokes"]
			var img_items: Array = a["images"]
			var txt_items: Array = a.get("texts", [])
			var rm_set: Dictionary = {}
			for it in st_items:
				var s: Stroke = it[1]
				rm_set[s] = true
				mask |= _remove_stroke_from_batches(s)
			for it in img_items:
				var img: NoteImage = it[1]
				rm_set[img] = true
				_erase_from_back(_ordered_images, img)
				_img_lists_stale = true
				mask |= 1
			for it in txt_items:
				var txt: NoteText = it[1]
				rm_set[txt] = true
				_remove_text_from_batches(txt)
				mask |= 4
			_filter_remove_set(rm_set, not st_items.is_empty(), not img_items.is_empty(), not txt_items.is_empty())
		"transform":
			var s_data: Array = a["new_strokes"]
			for item in s_data:
				var s: Stroke = item["stroke"]
				s.points = item["points"].duplicate()
				s.widths = item["widths"].duplicate()
				if item.has("shape_type"):
					s.shape_type = item["shape_type"]
					s.shape_center = item["shape_center"]
					s.shape_half_size = item["shape_half_size"]
					s.shape_rotation = item["shape_rotation"]
					if item.has("shape_corner_radius"):
						s.shape_corner_radius = float(item["shape_corner_radius"])
					if item.has("arrow_head_scale"):
						s.arrow_head_scale = float(item["arrow_head_scale"])
					if item.has("shape_control_points"):
						s.shape_control_points = item["shape_control_points"].duplicate()
					if item.has("curve_closed"):
						s.curve_closed = bool(item["curve_closed"])
					if item.has("curve_corner_flags"):
						s.curve_corner_flags = (item["curve_corner_flags"] as PackedByteArray).duplicate()
					if item.has("coord_origin_frac"):
						s.coord_origin_frac = item["coord_origin_frac"]
					if item.has("grid_rows"):
						s.grid_rows = int(item["grid_rows"])
					if item.has("grid_cols"):
						s.grid_cols = int(item["grid_cols"])
					if item.has("grid_row_fracs"):
						s.grid_row_fracs = (item["grid_row_fracs"] as PackedFloat32Array).duplicate()
					if item.has("grid_col_fracs"):
						s.grid_col_fracs = (item["grid_col_fracs"] as PackedFloat32Array).duplicate()
					if item.has("grid_line_styles"):
						var gls_u: Dictionary = item["grid_line_styles"]
						s.grid_line_styles = {}
						for k_u in gls_u.keys():
							var v_u: Variant = gls_u[k_u]
							s.grid_line_styles[str(k_u)] = (v_u as Dictionary).duplicate() if v_u is Dictionary else v_u
				s.finalize()
				mask |= _mark_stroke_chunk_dirty(s)
			var i_data: Array = a["new_images"]
			for item in i_data:
				var img: NoteImage = item["image"]
				img.rect = item["rect"]
				img.rotation = item.get("rotation", 0.0)
			if not i_data.is_empty():
				mask |= 1
			var t_data: Array = a.get("new_texts", [])
			for item in t_data:
				var txt: NoteText = item["text"]
				txt.position = item["position"]
				txt.font_size = item["font_size"]
				txt.max_width = item.get("max_width", 0.0)
				txt.rotation = item.get("rotation", 0.0)
				if item.has("runs"):
					txt.set_runs(item["runs"])
				else:
					txt.recalculate_size()
			if not t_data.is_empty():
				mask |= 4
			_recalculate_selection_bounds()
		"group_objects":
			for ch in a["changes"]:
				ch["obj"].group_id = str(ch["new"])
			_update_selection_menu()
		"paste_selection":
			for s in a["strokes"]:
				strokes.append(s)
				draw_order.append(s)
				mask |= _append_stroke_to_batches(s)
			for img in a["images"]:
				images.append(img)
				draw_order.append(img)
				if not _batches_dirty:
					_ordered_images.append(img)
					_img_lists_stale = true
				mask |= 1
			for txt in a.get("texts", []):
				texts.append(txt)
				draw_order.append(txt)
				if not _batches_dirty:
					_add_entry(txt)
				mask |= 4
			need_full_rebuild = _put_at(a.get("places", []))
			if not a.has("quiet"):
				selected_strokes.assign(a["strokes"])
				selected_images.assign(a["images"])
				selected_texts.assign(a.get("texts", []))
				_recalculate_selection_bounds()
		"reorder":
			draw_order = (a["new_order"] as Array).duplicate()
			strokes.clear()
			images.clear()
			texts.clear()
			for h in a.get("new_hl", []):
				h["stroke"].hl_layer = h["layer"]
			for item in draw_order:
				if item is Stroke:
					strokes.append(item)
				elif item is NoteImage:
					images.append(item)
				elif item is NoteText:
					texts.append(item)
			_update_selection_maps()
			need_full_rebuild = true
		"color_change":
			var new_col: Color = a["new_color"]
			for item in a["old_colors"]:
				var s: Stroke = item["stroke"]
				s.color = new_col
				if s.has_tones() or s.has_look():
					s._stale = true
				if s.is_highlighter and s.hl_layer == 0:
					need_full_rebuild = true
				else:
					mask |= _mark_stroke_chunk_dirty(s)
			var old_tcols: Array = a.get("old_text_colors", [])
			for item in old_tcols:
				var txt: NoteText = item["text"]
				txt.color = new_col
				txt.apply_format_to_range(0, txt.text.length(), {"color": new_col})
			if not old_tcols.is_empty():
				mask |= 4
		"size_change":
			for item in a["new_widths"]:
				var s: Stroke = item["stroke"]
				s.widths = item["widths"].duplicate()
				if s.shape_type == "arrow" or s.shape_type == "coords":
					s.rebuild_shape_geometry(-1.0, false)
				else:
					s._recalculate_bounds()
					s._stale = true
				mask |= _mark_stroke_chunk_dirty(s)
			_recalculate_selection_bounds()
		"text_size_change":
			for item in a["old_sizes"]:
				var txt: NoteText = item["text"]
				txt.apply_format_to_range(0, txt.text.length(), {"size": a["new_size"]})
			_recalculate_selection_bounds()
			mask |= 4
		"look_change":
			mask |= _set_looks(a["list"], 2)
		"opacity_change":
			for item in a["old_ops"]:
				item["stroke"].opacity = a["new_opacity"]
			need_full_rebuild = true
		"dash_change":
			for item in a["old_states"]:
				var s: Stroke = item["stroke"]
				s.is_dashed = a["new_dashed"]
				s._stale = true
				mask |= _mark_stroke_chunk_dirty(s)
		"arrow_head_change":
			for item in a["new_states"]:
				var s: Stroke = item["stroke"]
				s.arrow_head_scale = float(item["scale"])
				s.arrow_head_style = int(item["style"])
				if item.has("cps"):
					s.shape_control_points = (item["cps"] as PackedVector2Array).duplicate()
				s.rebuild_shape_geometry(-1.0, false)
				mask |= _mark_stroke_chunk_dirty(s)
			_recalculate_selection_bounds()
		"fill_opacity_change":
			for item in a["old_ops"]:
				var s: Stroke = item["stroke"]
				s.fill_alpha = float(a["new_fill_alpha"])
				s._stale = true
				mask |= _mark_stroke_chunk_dirty(s)
		"corner_radius_change":
			var new_r: float = float(a["new_radius"])
			for item in a["old_radii"]:
				var s: Stroke = item["stroke"]
				s.shape_corner_radius = new_r
				s.rebuild_shape_geometry(-1.0, false)
				if s.is_highlighter:
					need_full_rebuild = true
				else:
					mask |= _mark_stroke_chunk_dirty(s)
			_recalculate_selection_bounds()
		"coords_change":
			for item in a["new_states"]:
				var s: Stroke = item["stroke"]
				s.coord_axes_mode = int(item["axes_mode"])
				s.coord_arrows = int(item["arrows"])
				s.coord_ticks = bool(item["ticks"])
				s.coord_grid = bool(item["grid"])
				s.coord_tick_step = float(item["tick_step"])
				s.coord_origin_frac = item["origin_frac"]
				s.rebuild_shape_geometry(-1.0, false)
				mask |= _mark_stroke_chunk_dirty(s)
			_recalculate_selection_bounds()
		"page_order":
			PageOrder.turn_back(self, a, false)
			need_full_rebuild = true
		"pdf_layout":
			for item in a["images"]:
				item["image"].rect = item["new_rect"]
			for m: Array in a["moved"]:
				_move_with_page(m, false)
			if a.has("margins"):
				_take_margins(a["margins"][1])
			_recalculate_selection_bounds()
			need_full_rebuild = true
		"vertical_space":
			var v_delta: Vector2 = a["delta"]
			for s: Stroke in a["strokes"]:
				s.translate(v_delta)
			for img: NoteImage in a["images"]:
				img.translate(v_delta)
			for txt: NoteText in a["texts"]:
				txt.translate(v_delta)
			_clear_selection()
			need_full_rebuild = true
		"layers_state":
			_clear_selection()
			_restore_layers_snapshot(a["new"])
			if (a["new"] as Dictionary).has("order"):
				need_full_rebuild = true
			else:
				_show_layers()

	undo_stack.append(a)
	mark_content_dirty()
	if need_full_rebuild or _batches_dirty:
		_invalidate_render_batches()
		_refresh()
	else:
		_refresh_erase_mask(mask)
		_update_selection_menu()
		_update_text_format_menu()


# ---------------------------------------------------------------- Rendering
func _make_colored_batch_mesh(verts: PackedVector2Array, cols: PackedColorArray, uvs := PackedVector2Array(), cust := PackedFloat32Array(), idx := PackedInt32Array(), own := PackedVector2Array()) -> ArrayMesh:
	var m := ArrayMesh.new()
	if verts.is_empty():
		return m
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	if not uvs.is_empty():
		uvs.resize(verts.size())
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	if not cust.is_empty():
		cust.resize(verts.size() * 4)
		arrays[Mesh.ARRAY_CUSTOM0] = cust
		if not idx.is_empty():
			arrays[Mesh.ARRAY_INDEX] = idx
		if not own.is_empty():
			own.resize(verts.size())
		Paint.turn_page()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Paint.Mesher.own_into(arrays, own))
		return m
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


# Adds paint to a batch. Tiles of a field share corners and need a list of triangles; as soon as a
# batch has one, all of it does.
static func _paint_into(verts: PackedVector2Array, cols: PackedColorArray, uvs: PackedVector2Array, cust: PackedFloat32Array, own: PackedVector2Array, idx: PackedInt32Array, listed: Array, e: Dictionary, dark: bool) -> void:
	var tris: PackedVector2Array = e["tris"]
	var at := verts.size()
	if e["idx"] != null:
		_list_triangles(idx, listed, at)
		# Lists for tiles are ready-made for every place in steps of a tile.
		at = ceili(at / float(Paint.CORNERS)) * Paint.CORNERS
		verts.resize(at)
		cols.resize(at)
		var runs: PackedByteArray = e["runs"]
		for no in tris.size() / Paint.CORNERS:
			Paint.list_runs(idx, at / Paint.CORNERS + no, runs, no * (Paint.SIDE - 1) * 2)
		listed[0] = at + tris.size()
	verts.append_array(tris)
	cols.append_array(Stroke.dark_inks(e, true) if dark else e["cols"])
	uvs.resize(at)
	uvs.append_array(e["uvs"])
	cust.resize(at * 4)
	cust.append_array(e["cust"])
	if e.has("own"):
		own.resize(at)
		own.append_array(e["own"])


static func _list_triangles(idx: PackedInt32Array, listed: Array, till: int) -> void:
	if till > int(listed[0]):
		idx.append_array(PackedInt32Array(range(int(listed[0]), till)))
	listed[0] = till


## Paper grain for the ink of a batch, one entry per corner. Empty as long as nothing in it needs one.
static func _grit_into(uvs: PackedVector2Array, e: Dictionary, total: int) -> void:
	# total: corners in the batch so far, those of this part included.
	var grit: Vector2 = e.get("grit", Vector2.ZERO)
	if grit == Vector2.ZERO:
		return
	var n := (e["tris"] as PackedVector2Array).size()
	uvs.resize(total - n)
	uvs.append_array(PaperGrain.spread(grit, n))


func _append_merged_stroke_chunks(stroke_list: Array, out_chunks: Array, use_opacity_rgb: bool, max_verts: int = CHUNK_MAX_VERTS) -> Rect2:
	var total_bounds := Rect2()
	var has_total := false
	var chunk_est_verts := 0
	var chunk_bounds := Rect2()
	var chunk_strokes: Array = []
	var has_chunk := false
	var glazes := false

	for s_var in stroke_list:
		var s: Stroke = s_var
		if s.points.is_empty():
			continue
		if s.bounds.size == Vector2.ZERO:
			s._recalculate_bounds()
		var est_v := s.cached_tris.size() if not s.cached_tris.is_empty() else maxi(36, s.points.size() * 14)

		var is_glaze := not use_opacity_rgb and s.is_glaze()
		var split := chunk_est_verts + est_v > max_verts or is_glaze != glazes
		if not split and chunk_est_verts >= CHUNK_SPLIT_VERTS:
			# Keep chunks spatially compact so off-screen ones can be skipped.
			var grown := chunk_bounds.merge(s.bounds).size
			split = maxf(grown.x, grown.y) > CHUNK_SPLIT_DIST
		if split and not chunk_strokes.is_empty():
			var ch := {
				"kind": "mesh",
				"mesh": null,
				"bounds": chunk_bounds,
				"strokes": chunk_strokes,
				"dirty": true,
				"use_opacity_rgb": use_opacity_rgb,
				"glaze": glazes,
				"vert_count": chunk_est_verts,
				"ver": 0,
				"gen": _batch_build_count,
				"lods": {},
				"used": 0,
				"job": -1,
				"want": -1
			}
			for cs in chunk_strokes:
				_stroke_to_chunk[cs] = ch
			out_chunks.append(ch)
			chunk_est_verts = 0
			chunk_bounds = Rect2()
			chunk_strokes = []
			has_chunk = false

		glazes = is_glaze
		chunk_est_verts += est_v
		chunk_strokes.append(s)

		if not has_chunk:
			chunk_bounds = s.bounds
			has_chunk = true
		else:
			chunk_bounds = chunk_bounds.merge(s.bounds)

		if not has_total:
			total_bounds = s.bounds
			has_total = true
		else:
			total_bounds = total_bounds.merge(s.bounds)

	if not chunk_strokes.is_empty():
		var ch := {
			"kind": "mesh",
			"mesh": null,
			"bounds": chunk_bounds,
			"strokes": chunk_strokes,
			"dirty": true,
			"use_opacity_rgb": use_opacity_rgb,
			"glaze": glazes,
			"vert_count": chunk_est_verts,
			"ver": 0,
			"gen": _batch_build_count,
			"lods": {},
			"used": 0,
			"job": -1,
			"want": -1
		}
		for cs in chunk_strokes:
			_stroke_to_chunk[cs] = ch
		out_chunks.append(ch)
	return total_bounds


func _rebuild_single_chunk(chunk: Dictionary) -> void:
	chunk["dirty"] = false
	var st_list: Array = chunk.get("strokes", [])
	if st_list.is_empty():
		chunk["mesh"] = null
		chunk["bounds"] = Rect2()
		_grow_ink_block(chunk)
		chunk["vert_count"] = 0
		return

	var stale_strokes: Array[Stroke] = []
	for s_var in st_list:
		var s: Stroke = s_var
		if not s.hidden and (s._stale or s._dirty or (s.cached_tris.is_empty() and not s.points.is_empty())):
			stale_strokes.append(s)
	if stale_strokes.size() >= 6 and OS.get_processor_count() > 1:
		var gid := WorkerThreadPool.add_group_task(func(ti: int):
			stale_strokes[ti].ensure_tris()
		, stale_strokes.size(), -1, true)
		WorkerThreadPool.wait_for_group_task_completion(gid)
	else:
		for s in stale_strokes:
			s.ensure_tris()

	var use_op: bool = bool(chunk.get("use_opacity_rgb", false))
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	var col_buf := PackedColorArray()
	var uvs := PackedVector2Array()
	var cust := PackedFloat32Array()
	var own := PackedVector2Array()
	var idx := PackedInt32Array()
	var listed := [0]
	var u_bounds := Rect2()
	var has_b := false
	for s_var in st_list:
		var s: Stroke = s_var
		if s.hidden:
			continue
		var tris := s.ensure_tris()
		if tris.is_empty() and s.has_geometry():
			var arr := s.mesh.surface_get_arrays(0)
			if not arr.is_empty() and arr[Mesh.ARRAY_VERTEX] is PackedVector2Array:
				tris = arr[Mesh.ARRAY_VERTEX]
		if tris.is_empty():
			continue
		if not use_op and s.fill_alpha > 0.001 and not s.is_hull:
			var ftris := s.ensure_fill_tris()
			if not ftris.is_empty():
				var fcol := Color(s.color.r, s.color.g, s.color.b, s.fill_alpha)
				var f_sz := ftris.size()
				verts.append_array(ftris)
				col_buf.resize(f_sz)
				col_buf.fill(fcol)
				cols.append_array(col_buf)
		var col := Color(s.opacity, s.opacity, s.opacity, 1.0) if use_op else s.color
		var add_sz := tris.size()
		verts.append_array(tris)
		col_buf.resize(add_sz)
		col_buf.fill(col)
		cols.append_array(col_buf)
		if not use_op and not s.cached_extra_color_tris.is_empty():
			for extra_e in s.cached_extra_color_tris:
				var etris: PackedVector2Array = extra_e["tris"]
				if etris.is_empty():
					continue
				if extra_e.has("cust"):
					_paint_into(verts, cols, uvs, cust, own, idx, listed, extra_e, dark_mode)
					continue
				verts.append_array(etris)
				if extra_e.has("cols"):
					cols.append_array(Stroke.dark_inks(extra_e, true) if dark_mode else extra_e["cols"])
					_grit_into(uvs, extra_e, verts.size())
					continue
				col_buf.resize(etris.size())
				col_buf.fill(extra_e["color"] as Color)
				cols.append_array(col_buf)
		_stroke_to_chunk[s] = chunk
		if not has_b:
			u_bounds = s.bounds
			has_b = true
		else:
			u_bounds = u_bounds.merge(s.bounds)
	if not idx.is_empty():
		_list_triangles(idx, listed, verts.size())
	chunk["mesh"] = _make_colored_batch_mesh(verts, cols, uvs, cust, idx, own) if not verts.is_empty() else null
	chunk["bounds"] = u_bounds
	_grow_ink_block(chunk)
	_built_verts += verts.size()
	chunk["vert_count"] = verts.size()
	for s_var in st_list:
		var s: Stroke = s_var
		if s != live and not selected_strokes_map.has(s) and not _detached_selected_strokes.has(s):
			s.release_standalone_meshes(false)


func _ensure_render_batches() -> void:
	if not _batches_dirty and _cached_draw_order_size == draw_order.size() and _cached_images_size == images.size():
		return
	_batches_dirty = false
	_img_lists_stale = false
	_cached_draw_order_size = draw_order.size()
	_cached_images_size = images.size()
	_batch_build_count += 1
	_detached_selected_strokes.clear()
	_detached_selected_ink.clear()
	_detached_selected_mid_hl.clear()
	_stroke_to_chunk.clear()
	_dynamic_ink_strokes.clear()
	_erase_dynamic_strokes.clear()
	_erase_dynamic_ink.clear()
	_erase_dynamic_mid_hl.clear()
	_ink_batches.clear()
	_bg_hl_strokes.clear()
	_mid_hl_strokes.clear()
	_top_hl_strokes.clear()
	_ordered_images.clear()
	_pages_sorted = []
	_cached_pdf_pages.clear()
	_cached_non_pdf_images.clear()
	_pdf_pages_y_sorted = true
	_pdf_max_page_h = 0.0
	_hl_color_batches.clear()

	if layers.size() > 1 or _uses_multi_layer_render():
		_build_layered_batches()
		return
	_stack.reset()
	var ink_run: Array = []
	var hl_buckets: Dictionary = {}
	var prev_pdf_y := -INF
	var max_pdf_h := 0.0

	var ord_i := -1
	for item in draw_order:
		ord_i += 1
		if not _lasso_erased_set.is_empty() and _lasso_erased_set.has(item):
			continue
		if item is Stroke:
			var s: Stroke = item
			s.ord_hint = ord_i
			if s.is_highlighter:
				if s.hl_layer < 0:
					_bg_hl_strokes.append(s)
				elif s.hl_layer > 0:
					_top_hl_strokes.append(s)
				else:
					_mid_hl_strokes.append(s)
					var key := s.color.to_html(false)
					if not hl_buckets.has(key):
						hl_buckets[key] = {"color": s.color, "strokes": []}
					hl_buckets[key]["strokes"].append(s)
			else:
				ink_run.append(s)
		elif item is NoteText:
			if not ink_run.is_empty():
				_append_merged_stroke_chunks(ink_run, _ink_batches, false)
				ink_run.clear()
			_ink_batches.append({"kind": "text", "text": item})
		elif item is NoteImage:
			_ordered_images.append(item)
			if item.is_pdf_document_page():
				if not is_zero_approx(item.rotation) or item.rect.position.y < prev_pdf_y:
					_pdf_pages_y_sorted = false
				prev_pdf_y = item.rect.position.y
				if item.rect.size.y > max_pdf_h:
					max_pdf_h = item.rect.size.y
				_cached_pdf_pages.append(item)
			else:
				_cached_non_pdf_images.append(item)

	_pdf_max_page_h = max_pdf_h

	if not ink_run.is_empty():
		_append_merged_stroke_chunks(ink_run, _ink_batches, false)
		ink_run.clear()

	_fill_highlight_batches(hl_buckets)


# The same for a page with layers: each on its own first, see layer_stack.gd.
func _build_layered_batches() -> void:
	var sorted := {}
	for ly: Dictionary in layers:
		sorted[ly["id"]] = []
	var i := -1
	for item: Object in draw_order:
		i += 1
		if not _lasso_erased_set.is_empty() and _lasso_erased_set.has(item):
			continue
		if item is Stroke:
			(item as Stroke).ord_hint = i
			if item.is_highlighter:
				if item.hl_layer < 0:
					_bg_hl_strokes.append(item)
				elif item.hl_layer > 0:
					_top_hl_strokes.append(item)
		elif item is NoteImage:
			_ordered_images.append(item)
			if item.is_pdf_document_page():
				continue
		(sorted[item_layer_id(item)] as Array).append(item)
	_stack.build(sorted)


# Highlighters in the usual picture are kept by color.
func _rebuild_mid_highlights(list: Array[Stroke]) -> void:
	_mid_hl_strokes = list
	_hl_color_batches.clear()
	var buckets := {}
	for st in list:
		var key := st.color.to_html(false)
		if not buckets.has(key):
			buckets[key] = {"color": st.color, "strokes": []}
		buckets[key]["strokes"].append(st)
	_fill_highlight_batches(buckets)


func _fill_highlight_batches(hl_buckets: Dictionary) -> void:
	for key in hl_buckets:
		var b: Dictionary = hl_buckets[key]
		var st_list: Array = b["strokes"]
		st_list.sort_custom(func(a: Stroke, c: Stroke): return a.opacity < c.opacity)
		var chunks: Array = []
		var u_bounds := _append_merged_stroke_chunks(st_list, chunks, true)
		_hl_color_batches[key] = {
			"color": b["color"],
			"chunks": chunks,
			"bounds": u_bounds
		}


func _draw_bg_highlights() -> void:
	_ensure_render_batches()
	var ro := _render_origin()
	bg_hl_layer.draw_set_transform(-ro * zoom, 0.0, Vector2(zoom, zoom))
	var view := _visible_world_rect()
	var is_transforming := (selection_drag_mode != 0 and selection_transform != Transform2D.IDENTITY)
	for s: Stroke in _bg_hl_strokes:
		if (_sel_live_active and selected_strokes_map.has(s)) or not _stack.is_main(s):
			continue
		var is_selected := is_transforming and selected_strokes_map.has(s)
		var sb := _transform_rect(s.bounds, selection_transform) if is_selected else s.bounds
		if view.intersects(sb):
			s.ensure_mesh()
			if s.has_geometry():
				var xform := selection_transform if is_selected else Transform2D.IDENTITY
				var c := _display_color(s.color) if dark_mode else s.color
				bg_hl_layer.draw_mesh(s.mesh, null, xform, Color(c.r, c.g, c.b, s.opacity))


# Photos keep their colors and the paper of scans gets white. page: where its picture was drawn, part: which part of it that is
func _draw_pdf_photos(ci: CanvasItem, img: NoteImage, tex: Texture2D, page: Rect2, part := Rect2(0, 0, 1, 1)) -> void:
	if not img.is_pdf_page:
		return
	var list: Variant = PdfLook.kept(img.pdf_global_path, img.pdf_page_index)
	var photos: bool = pdf_look["photos"] if dark_mode else float(pdf_look["ink"]) > 0.0
	var ts := tex.get_size()
	for k: Array in (list if list != null else []):
		var code := (k[1] as Color).r
		if not (dark_mode if code > 6.5 else (photos if code > 1.5 else pdf_look["clean"])):
			continue
		if k[1] == PdfLook.LIT:
			PdfLook.draw_lit(ci, k, tex, page, part)
			continue
		var on := (k[0] as Rect2).intersection(part)
		if not on.has_area():
			continue
		var a := ((on.position - part.position) / part.size * ts).round()
		var b := ((on.end - part.position) / part.size * ts).round()
		if k[1] == PdfLook.WHOLE and dark_mode:
			a = (a - Vector2.ONE * 2.0).max(Vector2.ZERO)
			b = (b + Vector2.ONE * 2.0).min(ts)
		if b.x > a.x and b.y > a.y:
			ci.draw_texture_rect_region(tex, Rect2(page.position + a / ts * page.size, (b - a) / ts * page.size), Rect2(a, b - a), PdfLook.mark(k) if dark_mode or k[1] != PdfLook.WHOLE else PdfLook.KEEP)
	# On a light page the difference would be too small to see, but not the edge of it.
	if dark_mode and photos and tex.has_meta("photos"):
		var over: Array = tex.get_meta("photos")
		var at: Rect2 = over[1]
		var os: Vector2 = over[0].get_size()
		ci.draw_texture_rect_region(over[0], Rect2(page.position + (at.position - part.position) / part.size * page.size, at.size / part.size * page.size), Rect2(Vector2.ZERO, os * 0.5), Color(PdfLook.LAYERS.r, PdfLook.glare_at(img.pdf_global_path, img.pdf_page_index, at), 0, 1))


func _draw_pdf_tex_snapped(img: NoteImage, tex: Texture2D, world_rect: Rect2, ro: Vector2, phys_scale: Vector2, part := Rect2(0, 0, 1, 1), twin := false) -> void:
	var dst_pos := (world_rect.position - ro) * zoom
	var dst_sz := world_rect.size * zoom
	var phys_pos := dst_pos * phys_scale
	var phys_sz := dst_sz * phys_scale
	var tex_sz := tex.get_size()
	var to := Rect2(dst_pos, dst_sz)
	if absf(tex_sz.x - phys_sz.x) <= 4.0 and absf(tex_sz.y - phys_sz.y) <= 4.0:
		to = Rect2(phys_pos.round() / phys_scale, tex_sz / phys_scale)
	elif not (panning or not active_touches.is_empty() or _pan_inertia_active or (Time.get_ticks_msec() - _last_nav_msec < 80)):
		to.position = phys_pos.round() / phys_scale
	_draw_page(pdf_layer, img, tex, to, to.size.x * phys_scale.x, part, twin)


# Far smaller than the large picture of a page, its preview looks better: that one comes with smaller copies of itself.
func _fitting_picture(img: NoteImage, wide: float) -> Texture2D:
	if img.pdf_thumb != null and img.pdf_tex_scale > PDFImporter.THUMB_SCALE and img.texture.get_width() > wide * 2.6 and img.pdf_thumb.get_width() > wide * 0.8:
		return img.pdf_thumb
	return img.texture


## What to show of a page: [a picture, whether it is dark already]. As long as only one of the two is sharp, it is that one.
func _shown_page(img: NoteImage, wide: float) -> Array:
	var light := _fitting_picture(img, wide)
	if not dark_mode or img.dark_stamp == 0 or img.dark_look == NoteImage.Look.KEEP:
		return [light, false]
	var dark := img.dark_tex if img.dark_tex != null else img.dark_thumb
	if dark == null:
		return [light, false]
	if img.dark_thumb != null and dark.get_width() > wide * 2.6 and img.dark_thumb.get_width() > wide * 0.8:
		dark = img.dark_thumb
	var enough := minf(dark.get_width(), wide) * (1.3 if _is_fresh(img) else 0.75)
	if minf(light.get_width(), wide) > enough and PdfLook.kept(img.pdf_global_path, img.pdf_page_index) != null:
		return [light, false]
	return [dark, true]


## The same for its sharp part: [picture, which part of the page, whether it is dark], or nothing.
func _shown_tile(img: NoteImage) -> Array:
	var light := [img.pdf_tile_tex, img.pdf_tile_uv_rect, false] if img.pdf_tile_tex != null else []
	if not dark_mode or img.dark_stamp == 0 or img.dark_look == NoteImage.Look.KEEP:
		return light
	var fresh := _is_fresh(img)
	if img.dark_tile == null:
		return light if not fresh or img.pdf_tile_scale > img.dark_scale * 1.3 else []
	if not light.is_empty() and img.pdf_tile_scale > img.dark_tile_scale * (1.3 if fresh else 0.75):
		return light
	return [img.dark_tile, img.dark_tile_uv, true]


func _draw_page(ci: CanvasItem, img: NoteImage, tex: Texture2D, to: Rect2, wide: float, part := Rect2(0, 0, 1, 1), twin := false) -> void:
	if twin:
		ci.draw_texture_rect(tex, to, false, PdfLook.READY)
		# Places of it that are not dark yet
		for r: Array in tex.get_meta("rest", []):
			var at: Rect2 = r[1]
			var on := Rect2(to.position + (at.position - part.position) / part.size * to.size, at.size / part.size * to.size)
			ci.draw_texture_rect(r[0], on, false, PdfLook.page(r[0].get_width() / at.size.x))
			_draw_pdf_photos(ci, img, r[0], on, at)
		return
	if dark_mode and img.dark_look == NoteImage.Look.KEEP:
		ci.draw_texture_rect(tex, to, false, Color(PdfLook.KEEP.r, 0.4, 0, 1))
		return
	if dark_mode:
		# A page whose twin is on its way is not worth keeping.
		var done := _dark_pages.of(img, tex, part, wide) if _dark_stamp == _look_new and PdfTwins.known(img.pdf_global_path, img.pdf_page_index, _dark_stamp) is bool else null
		if done != null:
			ci.draw_texture_rect(done, to, false, PdfLook.READY)
			return
	ci.draw_texture_rect(tex, to, false, PdfLook.page(tex.get_width() / part.size.x) if dark_mode else Color.WHITE)
	_draw_pdf_photos(ci, img, tex, to, part)


func _draw_pdf_pages() -> void:
	_ensure_render_batches()
	var ro := _render_origin()
	pdf_layer.draw_set_transform(-ro * zoom, 0.0, Vector2(zoom, zoom))
	var view := _visible_world_rect()
	var is_transforming := (selection_drag_mode != 0 and selection_transform != Transform2D.IDENTITY)
	var world_xform := Transform2D.IDENTITY.scaled(Vector2(zoom, zoom))
	world_xform.origin = -ro * zoom
	var phys_scale := Vector2.ONE
	if viewport != null and viewport.size_2d_override.x > 0 and viewport.size_2d_override.y > 0:
		phys_scale = Vector2(
			float(viewport.size.x) / float(viewport.size_2d_override.x),
			float(viewport.size.y) / float(viewport.size_2d_override.y)
		)
	var rng := _find_pdf_page_range(view.position.y, view.end.y)
	for pi in range(rng.x, rng.y):
		var img: NoteImage = _cached_pdf_pages[pi]
		if _sel_live_active and selected_images_map.has(img):
			continue
		var is_selected := is_transforming and selected_images_map.has(img)
		var raw_bounds := img.get_bounds()
		var img_bounds := _transform_rect(raw_bounds, selection_transform) if is_selected else raw_bounds
		if view.intersects(img_bounds) and img.texture != null:
			if is_selected:
				var img_xform := Transform2D(img.rotation, img.rect.get_center())
				pdf_layer.draw_set_transform_matrix(world_xform * selection_transform * img_xform)
				var shown_p := _shown_page(img, img.rect.size.x * zoom * phys_scale.x)
				_draw_page(pdf_layer, img, shown_p[0], Rect2(-img.rect.size * 0.5, img.rect.size), img.rect.size.x * zoom * phys_scale.x, Rect2(0, 0, 1, 1), shown_p[1])
				_draw_link_boxes(img)
				pdf_layer.draw_set_transform(-ro * zoom, 0.0, Vector2(zoom, zoom))
			elif is_zero_approx(img.rotation):
				pdf_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				var sharp := Rect2()    # where the page is hidden below its sharp part
				var tile := _shown_tile(img)
				if not tile.is_empty():
					sharp = Rect2(img.rect.position + tile[1].position * img.rect.size, tile[1].size * img.rect.size)
				if not sharp.grow(1.0 / zoom).encloses(view.intersection(img.rect)):
					var whole := _shown_page(img, img.rect.size.x * zoom * phys_scale.x)
					_draw_pdf_tex_snapped(img, whole[0], img.rect, ro, phys_scale, Rect2(0, 0, 1, 1), whole[1])
				if not tile.is_empty() and sharp.has_area():
					var uv_r: Rect2 = tile[1]
					var tile_world := Rect2(
						img.rect.position + Vector2(uv_r.position.x * img.rect.size.x, uv_r.position.y * img.rect.size.y),
						Vector2(uv_r.size.x * img.rect.size.x, uv_r.size.y * img.rect.size.y)
					)
					if view.intersects(tile_world):
						_draw_pdf_tex_snapped(img, tile[0], tile_world, ro, phys_scale, uv_r, tile[2])
				pdf_layer.draw_set_transform((img.rect.get_center() - ro) * zoom, 0.0, Vector2(zoom, zoom))
				_draw_link_boxes(img)
				pdf_layer.draw_set_transform(-ro * zoom, 0.0, Vector2(zoom, zoom))
			else:
				pdf_layer.draw_set_transform((img.rect.get_center() - ro) * zoom, img.rotation, Vector2(zoom, zoom))
				var shown_p := _shown_page(img, img.rect.size.x * zoom * phys_scale.x)
				_draw_page(pdf_layer, img, shown_p[0], Rect2(-img.rect.size * 0.5, img.rect.size), img.rect.size.x * zoom * phys_scale.x, Rect2(0, 0, 1, 1), shown_p[1])
				_draw_link_boxes(img)
				pdf_layer.draw_set_transform(-ro * zoom, 0.0, Vector2(zoom, zoom))


# The boxes a PDF wants around its links. The PDF renderers leave them out. Drawn around the middle of the page.
func _draw_link_boxes(img: NoteImage) -> void:
	if Tuning.link_boxes < 0.5 or not img.is_pdf_page or img.pdf_global_path == "" or img.rect.size.x * zoom < 260.0:
		return
	var got: Variant = PdfLinks.soon(img.pdf_global_path, img.pdf_page_index, _refresh_erase_mask.bind(1))
	if got == null:
		return
	for l: Array in got:
		if l[3] <= 0.0:
			continue
		var u: Rect2 = l[0]
		var w := maxf(l[3] * img.rect.size.x, 0.8 / zoom)
		pdf_layer.draw_rect(Rect2((u.position - Vector2(0.5, 0.5)) * img.rect.size, u.size * img.rect.size), l[4], false, w)


## A number for how dark pages look. Snapshots keep it, so it must not change with the version of the app.
func night_id() -> int:
	var keys := pdf_look.keys()
	keys.sort()
	var s := "%.3f" % dark_pdf_contrast
	for k: String in keys:
		if k != "ink" and k != "clean" and k != "tint":
			var v: Variant = pdf_look[k]
			s += "|%s=%s" % [k, "%.3f" % float(v) if v is float or v is int or v is bool else str(v)]
	var tint := _page_tint()
	s += "|%.3f,%.3f,%.3f" % [tint.r, tint.g, tint.b]
	return maxi(1, s.hash())


## Is there a dark version of a picture that fits the page as it looks now?
func has_night(img: NoteImage) -> bool:
	return dark_mode and img.night_look != 0 and (img.dark_look == NoteImage.Look.AS_SET and dark_pictures > 0 or img.dark_look == NoteImage.Look.LIKE_PAGE) and img.night_look == night_id()


## How a picture gets dark, see PictureLook. Empty: not at all
func picture_list(img: NoteImage) -> Array:
	var how := img.dark_look
	var list: Array = []
	if has_night(img):
		if img.night == null:
			img.ask_night(_get_note_base_dir(), _refresh_pictures)
		return [[PictureLook.ALL, PdfLook.READY if img.night != null else PictureLook.PAGE]]
	if dark_mode and how != NoteImage.Look.KEEP:
		if how == NoteImage.Look.LIKE_INK:
			list = [[PictureLook.ALL, PictureLook.INK]]
		elif how == NoteImage.Look.LIKE_PAGE or dark_pictures > 0:
			var known: Variant = PictureLook.of(img.texture, _refresh_pictures)
			# Until somebody has looked at it, a snapshot counts as a part of a page.
			list = known if known is Array else [[PictureLook.ALL, PictureLook.PAGE]] if img.snap.has_area() else []
			if list.is_empty() and (how == NoteImage.Look.LIKE_PAGE or dark_pictures > 1):
				list = [[PictureLook.ALL, PictureLook.PAGE]]
	elif dark_mode:
		PictureLook.of(img.texture, _refresh_pictures)    # to know whether it is solid
	return list


func _draw_picture(ci: CanvasItem, img: NoteImage, rect: Rect2) -> void:
	var list := picture_list(img)
	if list.is_empty():
		# Stickers and drawings with clear parts stay the way they are, photos get a little calmer.
		var photo := dark_mode and img.dark_look == NoteImage.Look.AS_SET and dark_pictures > 0 and PictureLook.is_solid(img.texture)
		ci.draw_texture_rect(img.texture, rect, false, Color(PdfLook.KEEP.r, PictureLook.glare(img.texture), 0, 1) if photo else Color.WHITE)
	elif list[0][1] == PdfLook.READY:
		var s := img.night.get_size()
		ci.draw_texture_rect_region(img.night, rect, Rect2(img.crop.position * s, img.crop.size * s))
	else:
		PictureLook.draw(ci, img.texture, rect, list)


## Is a picture or a page shown darker than it is?
func looks_dark(img: NoteImage) -> bool:
	if img.dark_look != NoteImage.Look.AS_SET or img.is_pdf_document_page():
		return img.dark_look != NoteImage.Look.KEEP
	if has_night(img):
		return true
	var known: Variant = PictureLook.of(img.texture, _refresh_pictures) if img.texture != null else null
	return dark_pictures == 2 or dark_pictures == 1 and known is Array and not known.is_empty()


func _refresh_pictures() -> void:
	if dark_mode and is_inside_tree():
		if layer != null:
			layer.queue_redraw()
		if _stack != null:
			_stack.soon()
		if _sel_live_img_node != null:
			_sel_live_img_node.queue_redraw()
		_refresh()


func _draw_strokes() -> void:
	_ensure_render_batches()
	var ro := _render_origin()
	layer.draw_set_transform(-ro * zoom, 0.0, Vector2(zoom, zoom))
	var view := _visible_world_rect()

	var is_transforming := (selection_drag_mode != 0 and selection_transform != Transform2D.IDENTITY)
	var world_xform := Transform2D.IDENTITY.scaled(Vector2(zoom, zoom))
	world_xform.origin = -ro * zoom

	# Non-PDF images (PDF pages render in pdf_layer)
	for img: NoteImage in _cached_non_pdf_images:
		if _sel_live_active and selected_images_map.has(img):
			continue
		var is_selected := is_transforming and selected_images_map.has(img)
		var raw_bounds := img.get_bounds()
		var img_bounds := _transform_rect(raw_bounds, selection_transform) if is_selected else raw_bounds

		if view.intersects(img_bounds) and img.texture != null:
			if is_selected:
				var img_xform := Transform2D(img.rotation, img.rect.get_center())
				layer.draw_set_transform_matrix(world_xform * selection_transform * img_xform)
				_draw_picture(layer, img, Rect2(-img.rect.size * 0.5, img.rect.size))
				layer.draw_set_transform(-ro * zoom, 0.0, Vector2(zoom, zoom))
			elif is_zero_approx(img.rotation):
				_draw_picture(layer, img, img.rect)
			else:
				layer.draw_set_transform((img.rect.get_center() - ro) * zoom, img.rotation, Vector2(zoom, zoom))
				_draw_picture(layer, img, Rect2(-img.rect.size * 0.5, img.rect.size))
				layer.draw_set_transform(-ro * zoom, 0.0, Vector2(zoom, zoom))


func _draw_note_text(txt: NoteText, world_xform: Transform2D, is_selected: bool, target_canvas: CanvasItem = null, use_dark_adapt: bool = false) -> void:
	if txt.text.is_empty():
		return
	var item_xform := Transform2D(txt.rotation, txt.get_center())
	var total_xform := (world_xform * selection_transform * item_xform) if is_selected else (world_xform * item_xform)
	var win := get_window()
	var dpi_scale := maxf(1.0, win.content_scale_factor if win != null else 1.0)
	var eff_scale := maxf(total_xform.x.length(), total_xform.y.length()) * dpi_scale
	var hs := txt.size * 0.5
	var tgt: CanvasItem = target_canvas if target_canvas != null else ink_layer
	txt.draw_rich(tgt, total_xform, -hs, eff_scale, world_xform, use_dark_adapt)


func _draw_sel_live_hl_group_entry(kind: String, idx: int) -> void:
	if not _sel_live_active:
		return
	var pool: Array = _sel_live_hl_pools[kind]
	if idx < 0 or idx >= pool.size():
		return
	var entry: Dictionary = pool[idx]
	if not bool(entry.get("active", false)):
		return
	var lyr: Node2D = entry["layer"]
	if lyr == null:
		return
	lyr.draw_set_transform(-_sel_live_ro * _sel_live_zoom, 0.0, Vector2(_sel_live_zoom, _sel_live_zoom))
	var c: Color = entry["color"]
	var col := _display_color(c) if dark_mode else c
	var draw_col := Color(col.r, col.g, col.b, 1.0)
	for s: Stroke in entry["strokes"]:
		s.ensure_mesh()
		if s.has_geometry():
			lyr.draw_mesh(s.mesh, null, Transform2D.IDENTITY, draw_col)


func _draw_sel_live_pdf() -> void:
	if not _sel_live_active or _sel_live_pdf_node == null:
		return
	_sel_live_pdf_node.draw_set_transform(-_sel_live_ro * _sel_live_zoom, 0.0, Vector2(_sel_live_zoom, _sel_live_zoom))
	for img: NoteImage in selected_images:
		if img.texture == null:
			continue
		if not img.is_pdf_document_page():
			continue
		var shown_p := _shown_page(img, img.rect.size.x * _sel_live_zoom)
		if is_zero_approx(img.rotation):
			_draw_page(_sel_live_pdf_node, img, shown_p[0], img.rect, img.rect.size.x * _sel_live_zoom, Rect2(0, 0, 1, 1), shown_p[1])
		else:
			_sel_live_pdf_node.draw_set_transform((img.rect.get_center() - _sel_live_ro) * _sel_live_zoom, img.rotation, Vector2(_sel_live_zoom, _sel_live_zoom))
			_draw_page(_sel_live_pdf_node, img, shown_p[0], Rect2(-img.rect.size * 0.5, img.rect.size), img.rect.size.x * _sel_live_zoom, Rect2(0, 0, 1, 1), shown_p[1])
			_sel_live_pdf_node.draw_set_transform(-_sel_live_ro * _sel_live_zoom, 0.0, Vector2(_sel_live_zoom, _sel_live_zoom))


func _draw_sel_live_img() -> void:
	if not _sel_live_active or _sel_live_img_node == null:
		return
	_sel_live_img_node.draw_set_transform(-_sel_live_ro * _sel_live_zoom, 0.0, Vector2(_sel_live_zoom, _sel_live_zoom))
	for img: NoteImage in selected_images:
		if img.texture == null:
			continue
		if img.is_pdf_document_page():
			continue
		if is_zero_approx(img.rotation):
			_draw_picture(_sel_live_img_node, img, img.rect)
		else:
			_sel_live_img_node.draw_set_transform((img.rect.get_center() - _sel_live_ro) * _sel_live_zoom, img.rotation, Vector2(_sel_live_zoom, _sel_live_zoom))
			_draw_picture(_sel_live_img_node, img, Rect2(-img.rect.size * 0.5, img.rect.size))
			_sel_live_img_node.draw_set_transform(-_sel_live_ro * _sel_live_zoom, 0.0, Vector2(_sel_live_zoom, _sel_live_zoom))


func _draw_stroke_extra_colors(ci: CanvasItem, s: Stroke, xform: Transform2D, adapt_dark: bool = false, as_is := false) -> void:
	if s.extra_color_meshes.is_empty():
		return
	for em in s.extra_color_meshes:
		if em.has("from"):
			var turned: bool = not adapt_dark and em["from"].get("lift", false)
			ci.draw_mesh(_shown(Stroke.dark_mesh(em, turned) if dark_mode and not as_is and (adapt_dark or turned) else em["mesh"]), null, xform, Color.WHITE)
			continue
		var ec: Color = _display_color(em["color"]) if adapt_dark else (em["color"] as Color)
		ci.draw_mesh(_shown(em["mesh"]), null, xform, ec)


func _draw_sel_live_ink() -> void:
	if not _sel_live_active or _sel_live_ink_node == null or _has_sel_live_aa_ink():
		return
	_sel_live_ink_node.draw_set_transform(-_sel_live_ro * _sel_live_zoom, 0.0, Vector2(_sel_live_zoom, _sel_live_zoom))
	var world_xform := Transform2D(Vector2(_sel_live_zoom, 0.0), Vector2(0.0, _sel_live_zoom), -_sel_live_ro * _sel_live_zoom)
	for s: Stroke in selected_strokes:
		if not s.is_highlighter:
			s.ensure_mesh()
			if s.has_geometry():
				if s.has_fill_geometry():
					_sel_live_ink_node.draw_mesh(s.fill_mesh, null, Transform2D.IDENTITY, Color(s.color.r, s.color.g, s.color.b, s.fill_alpha))
				_sel_live_ink_node.draw_mesh(s.mesh, null, Transform2D.IDENTITY, s.color)
				_draw_stroke_extra_colors(_sel_live_ink_node, s, Transform2D.IDENTITY, false)
	for txt: NoteText in selected_texts:
		if _is_editing_text() and txt == editing_text:
			continue
		_draw_note_text(txt, world_xform, false, _sel_live_ink_node)


func _draw_sel_live_aa_ink() -> void:
	if not _has_sel_live_aa_ink():
		return
	_sel_live_aa_ink_node.draw_set_transform(-_sel_live_ro * _sel_live_zoom, 0.0, Vector2(_sel_live_zoom, _sel_live_zoom))
	var world_xform := Transform2D(Vector2(_sel_live_zoom, 0.0), Vector2(0.0, _sel_live_zoom), -_sel_live_ro * _sel_live_zoom)
	_sel_turns = [[]]
	for s: Stroke in selected_strokes:
		if not s.is_highlighter:
			if s.is_glaze() != (_sel_turns.size() % 2 == 0):
				_sel_turns.append([])
			_sel_turns[-1].append(s)
	var glazed := _sel_turns.size() > 1
	while _sel_parts.size() < _sel_turns.size() - 1:
		var n := Node2D.new()
		var no := _sel_parts.size() + 1
		n.draw.connect(func(): _draw_sel_turn(n, no))
		_sel_live_aa_ink_node.add_child(n)
		_sel_parts.append(n)
	for i in _sel_parts.size():
		# The even ones are clear ink, which has a picture of its own.
		_sel_parts[i].visible = i + 1 < _sel_turns.size() and i % 2 == 1
		if _sel_parts[i].visible:
			_sel_parts[i].material = Paint.stored_material(false, dark_mode)
			_sel_parts[i].queue_redraw()
	if glazed:
		if _sel_glaze_viewport == null:
			_sel_glaze_viewport = SubViewport.new()
			_sel_glaze_viewport.disable_3d = true
			_sel_glaze_viewport.size_2d_override_stretch = true
			add_child(_sel_glaze_viewport)
			_sel_glaze_viewport.transparent_bg = true
			_sel_glaze_viewport.use_hdr_2d = true
			for m: ShaderMaterial in [_sel_light_mat, _sel_dark_mat]:
				m.set_shader_parameter("glazes", _sel_glaze_viewport.get_texture())
		while _sel_glaze_parts.size() < _sel_turns.size() - 1:
			var n := Node2D.new()
			var no := _sel_glaze_parts.size() + 1
			n.draw.connect(func(): _draw_sel_turn(n, no))
			_sel_glaze_viewport.add_child(n)
			_sel_glaze_parts.append(n)
		for i in _sel_glaze_parts.size():
			_sel_glaze_parts[i].visible = i + 1 < _sel_turns.size()
			_sel_glaze_parts[i].transform = _sel_live_aa_ink_node.transform
			_sel_glaze_parts[i].material = Paint.stored_material(true) if i % 2 == 0 else Paint.cover_material()
			_sel_glaze_parts[i].queue_redraw()
		_sync_live_ink_viewport.call_deferred(false)
	elif _sel_glaze_viewport != null:
		_sel_glaze_viewport.size = Vector2i(2, 2)
	for m: ShaderMaterial in [_sel_light_mat, _sel_dark_mat]:
		m.set_shader_parameter("glazed", 1.0 if glazed else 0.0)
	_draw_sel_turn(_sel_live_aa_ink_node, 0)
	for txt: NoteText in selected_texts:
		if _is_editing_text() and txt == editing_text:
			continue
		_draw_note_text(txt, world_xform, false, _sel_live_aa_ink_node)


func _draw_sel_turn(on: Node2D, turn: int) -> void:
	if turn >= _sel_turns.size():
		return
	on.draw_set_transform(-_sel_live_ro * _sel_live_zoom, 0.0, Vector2(_sel_live_zoom, _sel_live_zoom))
	for s: Stroke in _sel_turns[turn]:
		s.ensure_mesh()
		if s.has_geometry():
			if s.has_fill_geometry():
				on.draw_mesh(s.fill_mesh, null, Transform2D.IDENTITY, Color(s.color, s.fill_alpha))
			on.draw_mesh(s.mesh, null, Transform2D.IDENTITY, s.color)
			_draw_stroke_extra_colors(on, s, Transform2D.IDENTITY, false)


func _draw_ink() -> void:
	var t0 := Time.get_ticks_usec()
	_ink_full = false
	var was := [_ink_area, _ink_drawn_zoom, ink_viewport.canvas_transform, _ink_glazed, _paint_layers]
	_note_ink_drawn()
	_ensure_render_batches()
	_plan_ink()
	if Time.get_ticks_msec() - _last_nav_msec < 100 and was[1] > 0.0 and _held.is_empty() and _carries_ink() and _ink_work() > _work_limit(true) * 1.5:
		# So much ink came into view that it takes more than a frame.
		for vp: SubViewport in [ink_viewport, _glaze_viewport]:
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			vp.canvas_transform = was[2]
		_glaze_on(was[3])
		_ink_area = was[0]
		_ink_drawn_zoom = was[1]
		ink_layer.visible = false
		_ink_outdated = true
		_place_ink()
		_steps.follow()
		return
	_ink_touched.clear()
	_ink_drawn_frame = Engine.get_process_frames()
	_draw_ink_part(ink_layer, 0)
	_plan_ms = lerpf(_plan_ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.5)


# Glazes are multiplied with what is below them and everything else covers it. One layer can only do
# one of the two, so the ink is split where it changes. Parts: [is a glaze, entries of _ink_batches,
# needs the paint shader, their bounds, all bounds together, how often paint covers each].
func _plan_ink() -> void:
	var plan := _start_plan(_ink_area)
	_go_on_plan(plan)
	_ink_plan = plan["parts"]
	_paint_layers = plan["layers"]
	_ink_entries = plan["count"]
	_glaze_on(plan["glazed"])
	if plan["glazed"]:
		# Its edges come soft from the shader, so it gets by with the pixels of the screen.
		var least := Vector2i(_get_physical_canvas_size(view_px.max(Vector2.ONE)))
		var want := Vector2i(mini(ink_viewport.size.x, least.x), mini(ink_viewport.size.y, least.y))
		if _glaze_viewport.size != want:
			_glaze_viewport.size = want
		_glaze_viewport.size_2d_override = ink_viewport.size_2d_override
	for k in 2:
		var parts := _glaze_parts if k == 1 else _ink_parts
		while parts.size() < _ink_plan.size() - 1:
			var n := Node2D.new()
			n.draw.connect(_draw_ink_part.bind(n, parts.size() + 1))
			(_glaze_viewport if k == 1 else ink_viewport).add_child(n)
			parts.append(n)
	var inks: Array = [ink_layer]
	inks.append_array(_ink_parts)
	var clears: Array = [null]
	clears.append_array(_glaze_parts)
	var covered := _dress_plan(plan, inks, clears)
	for n: Node2D in _ink_parts + (_glaze_parts if plan["glazed"] else [] as Array[Node2D]):
		if n.visible:
			n.queue_redraw()
	if plan["glazed"]:
		# Clear ink has soft edges by itself. Only plain ink that lies on it needs help with that.
		_glaze_viewport.msaa_2d = mini(ink_viewport.msaa_2d, Viewport.MSAA_2X) as Viewport.MSAA if covered else Viewport.MSAA_DISABLED
		_glaze_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _glaze_on(on: bool) -> void:
	if on != _ink_glazed:
		_ink_glazed = on
		for m: ShaderMaterial in [_ink_light_mat, _ink_dark_mat]:
			m.set_shader_parameter("glazed", 1.0 if on else 0.0)
		if not on:
			_glaze_viewport.size = Vector2i(2, 2)


# Gives the layers of a picture what they need for a plan. Returns whether plain ink lies on glazes.
func _dress_plan(plan: Dictionary, inks: Array, clears: Array) -> bool:
	var parts: Array = plan["parts"]
	var n_parts := parts.size()
	for i in inks.size():
		var n: Node2D = inks[i]
		n.visible = i < n_parts and not parts[i][0]
		if n.visible:
			n.material = Paint.stored_material(false, dark_mode) if parts[i][2] else Paint.stored_plain_material()
	# From the first glaze on: glazes, and what lies on them and hides them.
	var on_top := false
	var covered := false
	for i in maxi(clears.size(), n_parts):
		on_top = on_top or (i < n_parts and parts[i][0])
		if i > 0 and i < n_parts:
			covered = covered or (parts[i - 1][0] and not parts[i][0] and not (parts[i][1] as Array).is_empty() and not parts[i][2])
		if i < clears.size() and clears[i] != null:
			var n: Node2D = clears[i]
			n.visible = on_top and i < n_parts
			if n.visible:
				n.material = Paint.stored_material(true) if parts[i][0] else Paint.cover_material(not parts[i][2])
	return covered


# Sorts what lies in a part of the page into layers. This can be done bit by bit: in a page with
# thousands of parts even that takes a while.
func _start_plan(view: Rect2, of_list: Variant = null, g: Variant = null) -> Dictionary:
	_ensure_render_batches()
	var apart := of_list != null
	return {"parts": [[false, [], false, [], Rect2(), []]], "view": view, "glazed": false, "layers": 0.0, "count": 0, "at": 0, "g": g,
		"list": of_list if apart else _ink_batches, "near": PackedInt32Array([0, of_list.size()]) if apart else _ink_near(view),
		"ahead": _chunk_lookahead_rect(view), "gen": _batch_build_count}


func _go_on_plan(plan: Dictionary, most_usec := 0) -> bool:
	var t0 := Time.get_ticks_usec()
	var view: Rect2 = plan["view"]
	var near: PackedInt32Array = plan["near"]
	var list: Array = plan["list"]
	var parts: Array = plan["parts"]
	var is_transforming := (selection_drag_mode != 0 and selection_transform != Transform2D.IDENTITY)
	var ahead: Rect2 = plan["ahead"]
	# Reading ahead must not push out what is on screen on low-memory devices.
	var read_ahead := _lod_level() == 0 and _built_verts < _chunk_vert_budget() * 0.6
	var layers: float = plan["layers"]
	var count: int = plan["count"]
	var on_screen := maxf(view.get_area(), 0.001)
	var glazed: bool = plan["glazed"]
	var bi: int = plan["at"]
	while bi < near.size():
		if most_usec > 0 and Time.get_ticks_usec() - t0 > most_usec:
			break
		for ei in range(near[bi], mini(near[bi + 1], list.size())):
			var entry: Dictionary = list[ei]
			var kind: String = entry["kind"]
			var is_mesh := kind == "mesh"
			var one: Stroke = entry["stroke"] if kind == "dynamic_stroke" else null
			var b: Rect2 = entry["bounds"] if is_mesh else (one.bounds if one != null else (entry["text"] as NoteText).get_bounds())
			var moves: bool = is_transforming and not is_mesh and (selected_strokes_map.has(one) if one != null else selected_texts_map.has(entry["text"]))
			if not moves and not view.intersects(b):
				if read_ahead and is_mesh and entry["dirty"] and ahead.intersects(b):
					# About to scroll into view: get it ready in the background.
					_want_chunk(entry, 0)
				continue
			count += 1
			var glaze := false
			if is_mesh:
				glaze = entry["glaze"]
			elif one != null:
				glaze = one.is_glaze()
			glazed = glazed or glaze
			# Plain ink has a shader of its own that costs next to nothing.
			var painted := glaze or _is_painted(entry)
			var lies := 0.0
			if painted:
				var seen := view.intersection(b)
				if seen.has_area():
					lies = (one.ink_area() if one != null else _paint_area(entry)) / b.get_area() * (2.0 if glaze else 1.0)
					layers += lies * seen.get_area() / on_screen
			# Every part takes a turn of the graphics chip. Ink that touches nothing in the later parts may
			# just as well be drawn earlier, together with its own kind.
			var last: Array = parts[-1]
			if moves:
				b = Rect2(-1e6, -1e6, 2e6, 2e6)
			elif last[0] != glaze or last[2] != painted:
				var at := parts.size() - 1
				for back in 12:
					var p: Array = parts[at]
					if (p[0] == glaze and p[2] == painted) or at == 0 or _part_touches(p, b):
						break
					at -= 1
				if parts[at][0] == glaze and parts[at][2] == painted:
					last = parts[at]
			if glaze != last[0] or (painted != last[2] and not (last[1] as Array).is_empty() and parts.size() < 16):
				last = [glaze, [], painted, [], b, []]
				parts.append(last)
			last[4] = (last[4] as Rect2).merge(b) if not (last[1] as Array).is_empty() else b
			(last[1] as Array).append(entry)
			last[2] = last[2] or painted
			(last[3] as Array).append(b)
			(last[5] as Array).append(lies)
		bi += 2
	plan["at"] = bi
	plan["layers"] = layers
	plan["count"] = count
	plan["glazed"] = glazed
	if bi < near.size():
		return false
	if parts[-1][0]:
		# Whatever is drawn last belongs on top.
		parts.append([false, [], false, [], Rect2(), []])
	if not parts[-1][2] and (_detached_selected_ink + _erase_dynamic_ink).any(func(s: Stroke) -> bool: return s.has_grit() and is_same(_stack.group_of(s), plan["g"])):
		parts[-1][2] = true
	return true


# ---- Which entries of _ink_batches are near a part of the page, without asking each of them. They
# are looked at in blocks, so it doesn't matter how long a note is.
const INK_BLOCK := 48
var _ink_blocks: Array = []        # [bounds, always look inside]
var _ink_blocks_n := 0
var _ink_blocks_gen := -1
var _ink_entries := 0              # how many are in the picture on screen


func _sync_ink_blocks() -> void:
	var n := _ink_batches.size()
	if _ink_blocks_gen != _batch_build_count or n < _ink_blocks_n:
		_ink_blocks.clear()
		_ink_blocks_n = 0
		_ink_blocks_gen = _batch_build_count
	for i in range(_ink_blocks_n, n):
		var bi := i / INK_BLOCK
		if bi >= _ink_blocks.size():
			_ink_blocks.append([Rect2(), false])
		var entry: Dictionary = _ink_batches[i]
		var block: Array = _ink_blocks[bi]
		if entry["kind"] == "mesh":
			entry["block"] = block
			_grow_ink_block(entry)
		else:
			block[1] = true
	_ink_blocks_n = n


func _grow_ink_block(entry: Dictionary) -> void:
	var block: Array = entry.get("block", [])
	if not block.is_empty():
		var b: Rect2 = entry["bounds"]
		if b.has_area():
			block[0] = (block[0] as Rect2).merge(b) if (block[0] as Rect2).has_area() else b


# From, to, from, to ...
func _ink_near(view: Rect2) -> PackedInt32Array:
	_sync_ink_blocks()
	var wide := _chunk_lookahead_rect(view)
	var out := PackedInt32Array()
	for i in _ink_blocks.size():
		var block: Array = _ink_blocks[i]
		if block[1] or wide.intersects(block[0]):
			out.append(i * INK_BLOCK)
			out.append((i + 1) * INK_BLOCK)
	return out


static func _part_touches(part: Array, b: Rect2) -> bool:
	if not (part[4] as Rect2).intersects(b):
		return false
	for r: Rect2 in part[3]:
		if r.intersects(b):
			return true
	return false


# Whether any stroke in a part of the page needs more than a color.
static func _is_painted(entry: Dictionary) -> bool:
	if entry["kind"] == "dynamic_stroke":
		return (entry["stroke"] as Stroke).has_grit()
	if entry["kind"] != "mesh":
		return false
	var of: Array = entry.get("painted", [-1, false])
	if of[0] != entry["ver"]:
		of = [entry["ver"], (entry["strokes"] as Array).any(func(s: Stroke) -> bool: return s.has_grit())]
		entry["painted"] = of
	return of[1]


# How much of the page the paint in a chunk covers, counting every layer.
static func _paint_area(entry: Dictionary) -> float:
	var of: Array = entry.get("area", [-1, 0.0])
	if of[0] != entry["ver"]:
		var sum := 0.0
		for s: Stroke in entry["strokes"]:
			sum += s.ink_area()
		of = [entry["ver"], sum]
		entry["area"] = of
	return of[1]


func _draw_ink_part(on: Node2D, part: int) -> void:
	if part >= _ink_plan.size():
		return
	if part == 0:
		_begin_chunk_draw()
	_draw_plan_part(on, _ink_plan[part][1], part == _ink_plan.size() - 1, _ink_area, zoom, _render_origin(), _lod_level())


# Ink that was worked out in the background can take the place of what was drawn just before, within
# the same frame. What was drawn has to stay until the frame is on the screen, or there is a hole.
var _in_frame: Array[Mesh] = []


func _shown(m: Mesh) -> Mesh:
	_in_frame.append(m)
	return m


func _on_frame_shown() -> void:
	if not _in_frame.is_empty():
		_in_frame.clear()


func _draw_plan_part(on: Node2D, entries: Array, is_last: bool, view: Rect2, at_zoom: float, ro: Vector2, level: int, g: Variant = null) -> void:
	on.draw_set_transform(-ro * at_zoom, 0.0, Vector2(at_zoom, at_zoom))
	var is_transforming := (selection_drag_mode != 0 and selection_transform != Transform2D.IDENTITY)
	var world_xform := Transform2D.IDENTITY.scaled(Vector2(at_zoom, at_zoom))
	world_xform.origin = -ro * at_zoom

	# 1. Regular ink strokes & text items (in draw_order)
	for entry: Dictionary in entries:
		var kind: String = entry["kind"]
		if kind == "mesh":
			var b: Rect2 = entry["bounds"]
			if view.intersects(b):
				var m := _chunk_mesh(entry, level)
				if m != null:
					on.draw_mesh(_shown(m), null, Transform2D.IDENTITY, Color.WHITE)
		elif kind == "dynamic_stroke":
			var s: Stroke = entry["stroke"]
			if s.hidden:
				continue
			if _sel_live_active and selected_strokes_map.has(s):
				continue
			var is_selected := is_transforming and selected_strokes_map.has(s)
			var stroke_bounds := _transform_rect(s.bounds, selection_transform) if is_selected else s.bounds
			if view.intersects(stroke_bounds):
				s.ensure_mesh()
				if s.has_geometry():
					var xform := selection_transform if is_selected else Transform2D.IDENTITY
					if s.has_fill_geometry():
						on.draw_mesh(_shown(s.fill_mesh), null, xform, Color(s.color.r, s.color.g, s.color.b, s.fill_alpha))
					on.draw_mesh(_shown(s.mesh), null, xform, s.color)
					_draw_stroke_extra_colors(on, s, xform, false)
		else:
			var txt: NoteText = entry["text"]
			if _is_editing_text() and txt == editing_text:
				continue
			if _sel_live_active and selected_texts_map.has(txt):
				continue
			var is_selected := is_transforming and selected_texts_map.has(txt)
			var raw_bounds := txt.get_bounds()
			var txt_bounds := _transform_rect(raw_bounds, selection_transform) if is_selected else raw_bounds
			if view.intersects(txt_bounds):
				_draw_note_text(txt, world_xform, is_selected, on)

	if not is_last:
		return
	var layered := _stack.on()
	if not _sel_live_active:
		for s: Stroke in _detached_selected_ink:
			if layered and not is_same(_stack.group_of(s), g):
				continue
			var is_selected := is_transforming and selected_strokes_map.has(s)
			var stroke_bounds := _transform_rect(s.bounds, selection_transform) if is_selected else s.bounds
			if view.intersects(stroke_bounds):
				s.ensure_mesh()
				if s.has_geometry():
					var xform := selection_transform if is_selected else Transform2D.IDENTITY
					if s.has_fill_geometry():
						on.draw_mesh(_shown(s.fill_mesh), null, xform, Color(s.color.r, s.color.g, s.color.b, s.fill_alpha))
					on.draw_mesh(_shown(s.mesh), null, xform, s.color)
					_draw_stroke_extra_colors(on, s, xform, false)

	for s: Stroke in _erase_dynamic_ink:
		if layered and not is_same(_stack.group_of(s), g):
			continue
		if view.intersects(s.bounds):
			s.ensure_mesh()
			if s.has_geometry():
				if s.has_fill_geometry():
					on.draw_mesh(_shown(s.fill_mesh), null, Transform2D.IDENTITY, Color(s.color.r, s.color.g, s.color.b, s.fill_alpha))
				on.draw_mesh(_shown(s.mesh), null, Transform2D.IDENTITY, s.color)
				_draw_stroke_extra_colors(on, s, Transform2D.IDENTITY, false)

	# 2. Highlights explicitly brought to Top (in front of ink)
	for s: Stroke in _top_hl_strokes:
		if (_sel_live_active and selected_strokes_map.has(s)) or (layered and not is_same(_stack.group_of(s), g)):
			continue
		var is_selected := is_transforming and selected_strokes_map.has(s)
		var sb := _transform_rect(s.bounds, selection_transform) if is_selected else s.bounds
		if view.intersects(sb):
			s.ensure_mesh()
			if s.has_geometry():
				var xform := selection_transform if is_selected else Transform2D.IDENTITY
				on.draw_mesh(_shown(s.mesh), null, xform, Color(s.color.r, s.color.g, s.color.b, s.opacity))


func _ensure_hl_pool_slot(slot: int) -> void:
	var target_logical := _live_resize_extent if (_live_resizing and _live_resize_extent.x > 1.0 and _live_resize_extent.y > 1.0) else view_px
	var slot_s := Vector2i(maxi(1, roundi(target_logical.x)), maxi(1, roundi(target_logical.y)))
	var slot_phys := _get_physical_canvas_size(target_logical.max(Vector2.ONE))
	var target_hl := Vector2i(mini(4096, slot_phys.x), mini(4096, slot_phys.y))
	while _hl_pool.size() <= slot:
		var idx := _hl_pool.size()
		var vp := SubViewport.new()
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.msaa_2d = mini(msaa_level, int(Viewport.MSAA_2X)) as Viewport.MSAA
		vp.size = target_hl
		vp.size_2d_override = slot_s
		vp.size_2d_override_stretch = true
		add_child(vp)

		var lyr := Node2D.new()
		vp.add_child(lyr)
		lyr.draw.connect(func(): _draw_hl_slot(idx))

		var sel_lyr := Node2D.new()
		vp.add_child(sel_lyr)
		sel_lyr.draw.connect(func(): _draw_hl_slot_sel(idx))

		_hl_pool.append({"vp": vp, "layer": lyr, "sel_layer": sel_lyr, "strokes": [], "sel_strokes": [], "has_sel": false, "chunks": [], "live": null})
	var slot_vp: SubViewport = _hl_pool[slot]["vp"]
	if slot_vp.size != target_hl:
		slot_vp.size = target_hl
	if slot_vp.size_2d_override != slot_s:
		slot_vp.size_2d_override = slot_s


func _refresh_highlighters() -> void:
	if hl_composite == null:
		return
	_ensure_render_batches()
	var view := _visible_world_rect()
	var is_transforming := (selection_drag_mode != 0 and selection_transform != Transform2D.IDENTITY)
	var has_live_hl: bool = (live != null and live.is_highlighter)
	var live_key: String = live.color.to_html(false) if has_live_hl else ""
	var slot := 0
	var active_hl_mat: ShaderMaterial = _hl_dark_mat if (dark_mode and _hl_dark_mat != null) else _hl_mat
	if active_hl_mat != null and hl_composite.material != active_hl_mat:
		hl_composite.material = active_hl_mat

	_sel_live_hl_slots.clear()
	_live_hl_slot = -1
	_live_hl_ref = null
	var sel_buckets: Dictionary = {}
	var sel_screen_xform := _compute_sel_live_screen_xform() if _sel_live_active else Transform2D.IDENTITY
	var dyn_buckets: Dictionary = {}
	if _sel_live_active:
		for s: Stroke in _detached_selected_mid_hl:
			var skey := s.color.to_html(false)
			if not sel_buckets.has(skey):
				sel_buckets[skey] = {"color": s.color, "strokes": []}
			(sel_buckets[skey]["strokes"] as Array).append(s)
		for skey in sel_buckets:
			var sl: Array = sel_buckets[skey]["strokes"]
			if sl.size() > 1:
				sl.sort_custom(func(a: Stroke, c: Stroke): return a.opacity < c.opacity)
	else:
		for s: Stroke in _detached_selected_mid_hl:
			var is_selected := is_transforming and selected_strokes_map.has(s)
			var stroke_bounds := _transform_rect(s.bounds, selection_transform) if is_selected else s.bounds
			if view.intersects(stroke_bounds):
				var dkey := s.color.to_html(false)
				if not dyn_buckets.has(dkey):
					dyn_buckets[dkey] = {"color": s.color, "strokes": []}
				dyn_buckets[dkey]["strokes"].append(s)
	for s: Stroke in _erase_dynamic_mid_hl:
		if view.intersects(s.bounds):
			var dkey := s.color.to_html(false)
			if not dyn_buckets.has(dkey):
				dyn_buckets[dkey] = {"color": s.color, "strokes": []}
			dyn_buckets[dkey]["strokes"].append(s)
	for dkey in dyn_buckets:
		var dl: Array = dyn_buckets[dkey]["strokes"]
		if dl.size() > 1:
			dl.sort_custom(func(a: Stroke, c: Stroke): return a.opacity < c.opacity)

	var consumed_dyn: Dictionary = {}
	var consumed_sel: Dictionary = {}
	var live_consumed := false

	for key in _hl_color_batches:
		var b: Dictionary = _hl_color_batches[key]
		var chunks: Array = b["chunks"]
		# Do not eagerly rebuild every dirty chunk here: huge notes would pay for all
		# off-screen highlights on every refresh. Chunks rebuild lazily in _draw_hl_slot
		# only when they are actually visible.
		var u_bounds: Rect2 = b["bounds"]
		var matches_dyn: bool = dyn_buckets.has(key)
		var matches_sel: bool = _sel_live_active and sel_buckets.has(key)
		var matches_live: bool = has_live_hl and key == live_key
		if not view.intersects(u_bounds) and not matches_dyn and not matches_live and not matches_sel:
			continue
		if slot >= 8:
			break
		_ensure_hl_pool_slot(slot)
		var entry: Dictionary = _hl_pool[slot]
		entry["chunks"] = chunks
		entry["strokes"] = dyn_buckets[key]["strokes"] if matches_dyn else []
		entry["sel_strokes"] = sel_buckets[key]["strokes"] if matches_sel else []
		entry["has_sel"] = matches_sel
		entry["live"] = live if matches_live else null
		if matches_dyn:
			consumed_dyn[key] = true
		if matches_sel:
			consumed_sel[key] = true
			_sel_live_hl_slots.append(slot)
		if matches_live:
			live_consumed = true
			_live_hl_slot = slot
			_live_hl_ref = live

		var slyr: Node2D = entry["sel_layer"]
		slyr.transform = sel_screen_xform if matches_sel else Transform2D.IDENTITY
		slyr.queue_redraw()
		var vp: SubViewport = entry["vp"]
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_flat_invalidate()
		entry["layer"].queue_redraw()

		var col: Color = b["color"]
		active_hl_mat.set_shader_parameter("mask_%d" % slot, vp.get_texture())
		active_hl_mat.set_shader_parameter("col_%d" % slot, Vector3(col.r, col.g, col.b))
		slot += 1

	for key in dyn_buckets:
		if consumed_dyn.has(key):
			continue
		if slot >= 8:
			break
		var db: Dictionary = dyn_buckets[key]
		var matches_sel: bool = _sel_live_active and sel_buckets.has(key)
		var matches_live: bool = has_live_hl and key == live_key
		if matches_sel:
			consumed_sel[key] = true
		if matches_live:
			live_consumed = true
			_live_hl_slot = slot
			_live_hl_ref = live
		_ensure_hl_pool_slot(slot)
		var entry: Dictionary = _hl_pool[slot]
		entry["chunks"] = []
		entry["strokes"] = db["strokes"]
		entry["sel_strokes"] = sel_buckets[key]["strokes"] if matches_sel else []
		entry["has_sel"] = matches_sel
		entry["live"] = live if matches_live else null
		if matches_sel:
			_sel_live_hl_slots.append(slot)

		var slyr: Node2D = entry["sel_layer"]
		slyr.transform = sel_screen_xform if matches_sel else Transform2D.IDENTITY
		slyr.queue_redraw()
		var vp: SubViewport = entry["vp"]
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_flat_invalidate()
		entry["layer"].queue_redraw()

		var col: Color = db["color"]
		active_hl_mat.set_shader_parameter("mask_%d" % slot, vp.get_texture())
		active_hl_mat.set_shader_parameter("col_%d" % slot, Vector3(col.r, col.g, col.b))
		slot += 1

	for key in sel_buckets:
		if consumed_sel.has(key):
			continue
		if slot >= 8:
			break
		var sb: Dictionary = sel_buckets[key]
		var matches_live: bool = has_live_hl and key == live_key
		if matches_live:
			live_consumed = true
			_live_hl_slot = slot
			_live_hl_ref = live
		_ensure_hl_pool_slot(slot)
		var entry: Dictionary = _hl_pool[slot]
		entry["chunks"] = []
		entry["strokes"] = []
		entry["sel_strokes"] = sb["strokes"]
		entry["has_sel"] = true
		entry["live"] = live if matches_live else null
		_sel_live_hl_slots.append(slot)

		var slyr: Node2D = entry["sel_layer"]
		slyr.transform = sel_screen_xform
		slyr.queue_redraw()
		var vp: SubViewport = entry["vp"]
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_flat_invalidate()
		entry["layer"].queue_redraw()

		var col: Color = sb["color"]
		active_hl_mat.set_shader_parameter("mask_%d" % slot, vp.get_texture())
		active_hl_mat.set_shader_parameter("col_%d" % slot, Vector3(col.r, col.g, col.b))
		slot += 1

	if has_live_hl and not live_consumed and slot < 8:
		_ensure_hl_pool_slot(slot)
		var entry: Dictionary = _hl_pool[slot]
		entry["chunks"] = []
		entry["strokes"] = []
		entry["sel_strokes"] = []
		entry["has_sel"] = false
		entry["live"] = live
		_live_hl_slot = slot
		_live_hl_ref = live
		var slyr: Node2D = entry["sel_layer"]
		slyr.transform = Transform2D.IDENTITY
		slyr.queue_redraw()
		var vp: SubViewport = entry["vp"]
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_flat_invalidate()
		entry["layer"].queue_redraw()
		active_hl_mat.set_shader_parameter("mask_%d" % slot, vp.get_texture())
		active_hl_mat.set_shader_parameter("col_%d" % slot, Vector3(live.color.r, live.color.g, live.color.b))
		slot += 1

	_hl_active_slots = slot
	for i in range(slot, _hl_pool.size()):
		var unused_entry: Dictionary = _hl_pool[i]
		unused_entry["chunks"] = []
		unused_entry["strokes"] = []
		unused_entry["sel_strokes"] = []
		unused_entry["has_sel"] = false
		unused_entry["live"] = null
		var uvp: SubViewport = unused_entry["vp"]
		uvp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if uvp.size != Vector2i(2, 2):
			uvp.size = Vector2i(2, 2)
	active_hl_mat.set_shader_parameter("active_count", slot)
	hl_composite.visible = (slot > 0)


func _draw_hl_slot_sel(slot: int) -> void:
	if not _sel_live_active or slot < 0 or slot >= _hl_pool.size():
		return
	var entry: Dictionary = _hl_pool[slot]
	var sel_strokes: Array = entry.get("sel_strokes", [])
	if sel_strokes.is_empty():
		return
	var slyr: Node2D = entry["sel_layer"]
	slyr.draw_set_transform(-_sel_live_ro * _sel_live_zoom, 0.0, Vector2(_sel_live_zoom, _sel_live_zoom))
	for s: Stroke in sel_strokes:
		s.ensure_mesh()
		if s.has_geometry():
			var op_col := Color(s.opacity, s.opacity, s.opacity, 1.0)
			slyr.draw_mesh(s.mesh, null, Transform2D.IDENTITY, op_col)


func _draw_hl_slot(slot: int) -> void:
	var entry: Dictionary = _hl_pool[slot]
	var lyr: Node2D = entry["layer"]
	var ro := _render_origin()
	lyr.draw_set_transform(-ro * zoom, 0.0, Vector2(zoom, zoom))
	var view := _visible_world_rect()
	var is_transforming := (selection_drag_mode != 0 and selection_transform != Transform2D.IDENTITY)

	_begin_chunk_draw()
	var level := _lod_level()
	var chunks: Array = entry.get("chunks", [])
	for c in chunks:
		if not view.intersects(c["bounds"]):
			continue
		var m := _chunk_mesh(c, level)
		if m != null:
			lyr.draw_mesh(_shown(m), null, Transform2D.IDENTITY, Color.WHITE)

	for s: Stroke in entry["strokes"]:
		if not (is_transforming and selected_strokes_map.has(s)) and not view.intersects(s.bounds):
			continue
		var op_col := Color(s.opacity, s.opacity, s.opacity, 1.0)
		if s == live:
			_draw_live_hl(lyr, live)
		else:
			s.ensure_mesh()
			if s.has_geometry():
				var is_selected := is_transforming and selected_strokes_map.has(s)
				var xform := selection_transform if is_selected else Transform2D.IDENTITY
				lyr.draw_mesh(_shown(s.mesh), null, xform, op_col)

	var live_hl: Variant = entry.get("live", null)
	if live_hl != null and live_hl is Stroke:
		var ls: Stroke = live_hl
		_draw_live_hl(lyr, ls)


func _draw_live_hl(lyr: Node2D, s: Stroke) -> void:
	var op_col := Color(s.opacity, s.opacity, s.opacity, 1.0)
	s.update_mesh()
	for m: Transform2D in [Transform2D.IDENTITY] + aids.matrices():
		for e in s.live_draw_list():
			if (e[1] as Color).a > 0.01:
				lyr.draw_mesh(_shown(e[0]), null, m, op_col)


func _get_badge_digit_metrics(f: Font, fsz: int) -> Vector2:
	var key := "%d_%d" % [f.get_instance_id(), fsz]
	if _pdf_badge_digit_metrics_cache.has(key):
		return _pdf_badge_digit_metrics_cache[key]
	var ts := TextServerManager.get_primary_interface()
	if ts != null:
		for rid in f.get_rids():
			var glyph_idx := ts.font_get_glyph_index(rid, fsz, ord("0"), 0)
			if glyph_idx != 0:
				var gsz := ts.font_get_glyph_size(rid, Vector2i(fsz, 0), glyph_idx)
				var goff := ts.font_get_glyph_offset(rid, Vector2i(fsz, 0), glyph_idx)
				if gsz.y > 0.5:
					var res := Vector2(goff.y, gsz.y)
					_pdf_badge_digit_metrics_cache[key] = res
					return res
	var cap_h := maxf(float(fsz) * 0.68, f.get_ascent(fsz) * 0.72)
	var fb := Vector2(-cap_h, cap_h)
	_pdf_badge_digit_metrics_cache[key] = fb
	return fb


# The number on every page: which corner, how large and whether it grows with the page is up to the settings.
func _draw_page_numbers(f: Font, box: StyleBox, col: Color, view: Rect2) -> void:
	var in_margin := Tuning.pn_edge > 0.5 and margins.any()
	var more := _pdf_max_page_h if in_margin else 0.0
	var rng := _find_pdf_page_range(view.position.y - more * margins.bottom, view.end.y + more * margins.top)
	var k := Tuning.pn_size * (zoom if Tuning.pn_grow > 0.5 else 1.0)
	if 11.0 * k < 3.0:
		return
	# Large numbers are drawn from a few fixed sizes, so that zooming doesn't make new letters all the time.
	var fsz := roundi(11.0 * k)
	if fsz > 24:
		for s: int in NoteText.RASTER_STEPS:
			fsz = s
			if s >= 11.0 * k:
				break
	var soft := 11.0 * k / fsz
	var dm := _get_badge_digit_metrics(f, fsz)
	var place := roundi(Tuning.pn_place)
	var screen := Rect2(Vector2.ZERO, view_px)
	for i in range(rng.x, rng.y):
		var img: NoteImage = _cached_pdf_pages[i]
		if img.rect.size.x * zoom < 64.0:
			continue
		var on := margins.around(img.rect) if in_margin and is_zero_approx(img.rotation) else img.rect
		if not view.intersects(on):
			continue
		var t := str(page_no(img))
		var key := "%d:%d:%s" % [f.get_instance_id(), fsz, t]
		if not _pdf_badge_size_cache.has(key):
			if _pdf_badge_size_cache.size() > 256:
				_pdf_badge_size_cache.clear()
			_pdf_badge_size_cache[key] = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
		var u := fsz / 11.0                  # one unit of the usual size
		var bh := maxf(18.0 * u, ceilf(dm.y + 8.0 * u))
		var bw := maxf(bh, ceilf((_pdf_badge_size_cache[key] as Vector2).x) + 10.0 * u)
		var bs := Vector2(bw, bh) * soft
		var a := to_screen(on.position)
		var e := to_screen(on.end)
		var off := 6.0 * k
		var p := Vector2(e.x - bs.x - off, e.y - bs.y - off)
		match (place - 1) % 3:
			1: p.x = (a.x + e.x - bs.x) * 0.5
			2: p.x = a.x + off
		if place > 3:
			p.y = a.y + off
		if not screen.intersects(Rect2(p, bs)):
			continue
		overlay.draw_set_transform(p, 0.0, Vector2(soft, soft))
		overlay.draw_style_box(box, Rect2(0.0, 0.0, bw, bh))
		overlay.draw_string(f, Vector2(0.0, bh * 0.5 - (dm.x + dm.y * 0.5)), t, HORIZONTAL_ALIGNMENT_CENTER, bw, fsz, col)
	overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_overlay() -> void:
	if stamp_tex != null and _stamp_at != Vector2.INF:
		var ss := stamp_size * zoom
		overlay.draw_texture_rect(stamp_tex, Rect2(_stamp_at - ss * 0.5, ss), false, Color(1, 1, 1, 0.75))
	aids.draw(overlay)
	if lasso_active and not _sel_kept.is_empty():
		for list: Array in _sel_kept:
			for it: Object in list.slice(0, 200):
				var r: Rect2 = it.bounds if it is Stroke else it.get_bounds()
				overlay.draw_rect(Rect2(to_screen(r.position), r.size * zoom).grow(2.0), _get_sel_accent(0.55), false, 1.0)
	if line_active or _shape_snapped or selection_drag_mode != 0:
		snapper.draw(overlay)
	if text_pick.has() or lasso_active or not text_pick.hits.is_empty():
		text_pick.draw(overlay)
		text_pick.place_bar()
	if _last_pdf_stats_origin != origin or _last_pdf_stats_zoom != zoom or _last_pdf_stats_size != view_px or _last_pdf_stats_img_count != images.size():
		_last_pdf_stats_origin = origin
		_last_pdf_stats_zoom = zoom
		_last_pdf_stats_size = view_px
		_last_pdf_stats_img_count = images.size()
		_check_emit_pdf_view_changed()
	# Subtle page number badge at bottom-right of each visible PDF page
	var view_ov := _visible_world_rect()
	var f_badge: Font = get_theme_default_font()
	if f_badge == null:
		f_badge = ThemeDB.fallback_font
	# A4 / Letter page-break guides on infinite canvases (world-locked position & dash phase)
	if page_guide_mode > 0 and _cached_pdf_pages.is_empty():
		var ro_pg := _render_origin()
		var pg_w := 595.28 if page_guide_mode == 1 else 612.0
		var pg_h := 841.89 if page_guide_mode == 1 else 792.0
		var c0 := int(floor(view_ov.position.x / pg_w))
		var c1 := int(ceil(view_ov.end.x / pg_w))
		var r0 := int(floor(view_ov.position.y / pg_h))
		var r1 := int(ceil(view_ov.end.y / pg_h))
		if (c1 - c0) * (r1 - r0) <= 64:
			var guide_col := Color(0.55, 0.65, 0.85, 0.38) if dark_mode else Color(0.28, 0.38, 0.58, 0.32)
			var dash_period := 18.0
			var dash_len := 10.0
			var start_dx := fposmod(-ro_pg.x * zoom, dash_period) - dash_period
			var start_dy := fposmod(-ro_pg.y * zoom, dash_period) - dash_period
			for r_i in range(r0, r1 + 1):
				var sy := (float(r_i) * pg_h - ro_pg.y) * zoom
				var dx := start_dx
				while dx < view_px.x:
					var x0 := maxf(0.0, dx)
					var x1 := minf(view_px.x, dx + dash_len)
					if x1 > x0:
						overlay.draw_line(Vector2(x0, sy), Vector2(x1, sy), guide_col, 1.0, true)
					dx += dash_period
			for c_i in range(c0, c1 + 1):
				var sx := (float(c_i) * pg_w - ro_pg.x) * zoom
				var dy := start_dy
				while dy < view_px.y:
					var y0 := maxf(0.0, dy)
					var y1 := minf(view_px.y, dy + dash_len)
					if y1 > y0:
						overlay.draw_line(Vector2(sx, y0), Vector2(sx, y1), guide_col, 1.0, true)
					dy += dash_period
			if f_badge != null and pg_w * zoom > 90.0:
				var pg_tag := "A4" if page_guide_mode == 1 else "Letter"
				for r_i in range(r0, r1):
					for c_i in range(c0, c1):
						if r_i >= 0 and c_i >= 0:
							var p_tl := (Vector2(float(c_i) * pg_w, float(r_i) * pg_h) - ro_pg) * zoom
							var lbl_p := "%s %d" % [pg_tag, r_i + 1] if c_i == 0 else "%s %d.%d" % [pg_tag, r_i + 1, c_i + 1]
							overlay.draw_string(f_badge, p_tl + Vector2(8, 16), lbl_p, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, guide_col)
	if f_badge != null:
		if _pdf_badge_style_light == null:
			_pdf_badge_style_light = StyleBoxFlat.new()
			_pdf_badge_style_light.bg_color = Color(0.10, 0.12, 0.16, 0.72)
			_pdf_badge_style_light.border_color = Color(1.0, 1.0, 1.0, 0.18)
			_pdf_badge_style_light.set_border_width_all(1)
			_pdf_badge_style_light.set_corner_radius_all(UiIcons.soft(5))
		if _pdf_badge_style_dark == null:
			_pdf_badge_style_dark = StyleBoxFlat.new()
			_pdf_badge_style_dark.bg_color = Color(0.92, 0.94, 0.98, 0.78)
			_pdf_badge_style_dark.border_color = Color(0.0, 0.0, 0.0, 0.20)
			_pdf_badge_style_dark.set_border_width_all(1)
			_pdf_badge_style_dark.set_corner_radius_all(UiIcons.soft(5))
		var b_style := _pdf_badge_style_themed if (_pdf_badge_has_theme and _pdf_badge_style_themed != null) else (_pdf_badge_style_dark if dark_mode else _pdf_badge_style_light)
		var b_txt_col := _pdf_badge_text_color if (_pdf_badge_has_theme and _pdf_badge_style_themed != null) else (Color(0.10, 0.12, 0.16, 0.95) if dark_mode else Color(0.96, 0.97, 0.99, 0.95))
		if Tuning.pn_place > 0.5:
			_draw_page_numbers(f_badge, b_style, b_txt_col, view_ov)

	# Brief pulse highlight when jumping to a custom outline bookmark
	if _outline_jump_flash_until_msec > 0:
		var rem_ms := _outline_jump_flash_until_msec - Time.get_ticks_msec()
		if rem_ms > 0 and _outline_jump_flash_rect.size != Vector2.ZERO:
			var t_fade := clampf(float(rem_ms) / 750.0, 0.0, 1.0)
			var tl_s := to_screen(_outline_jump_flash_rect.position)
			var br_s := to_screen(_outline_jump_flash_rect.end)
			var f_rect := Rect2(tl_s, (br_s - tl_s).max(Vector2(24.0, 18.0))).grow(8.0)
			var fsb := StyleBoxFlat.new()
			var fac := _get_sel_accent(1.0)
			fsb.bg_color = Color(fac.r, fac.g, fac.b, 0.18 * t_fade)
			fsb.border_color = Color(fac.r, fac.g, fac.b, 0.90 * t_fade)
			fsb.set_border_width_all(2)
			fsb.set_corner_radius_all(0 if (theme_selection_handles and _sel_theme_sharp) else 8)
			overlay.draw_style_box(fsb, f_rect)

	if live != null and not live.is_highlighter and not _uses_live_ink_viewport():
		live.update_mesh()
		if live.has_geometry():
			overlay.draw_set_transform(-origin * zoom, 0.0, Vector2(zoom, zoom))
			var disp_col := _display_color(live.color)
			if live.has_fill_geometry():
				overlay.draw_mesh(live.fill_mesh, null, Transform2D.IDENTITY, Color(disp_col.r, disp_col.g, disp_col.b, live.fill_alpha))
			for m: Transform2D in [Transform2D.IDENTITY] + aids.matrices():
				if live.has_fill_geometry() and m != Transform2D.IDENTITY:
					overlay.draw_mesh(live.fill_mesh, null, m, Color(disp_col.r, disp_col.g, disp_col.b, live.fill_alpha))
				for e in live.live_draw_list():
					overlay.draw_mesh(e[0], null, m, e[1] if e.size() > 2 and e[2] else _display_color(e[1]))
			overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if live != null and not _shape_snapped and smoothing > 0.01 and (smoothing_algorithm == StrokeSmoother.Algorithm.PULLED_STRING or smoothing_algorithm == StrokeSmoother.Algorithm.ADAPTIVE_STRING):
		var tip_s := to_screen(live_tip)
		if tip_s.distance_to(cursor_pos) > 1.5:
			overlay.draw_line(tip_s, cursor_pos, _get_sel_accent(0.55), 1.2, true)
			overlay.draw_circle(tip_s, 3.0, _get_sel_accent(0.85))

	if _shape_snapped and live != null:
		if (_shape_kind == "line" or _shape_kind == "arrow") and live.points.size() >= 2:
			var p0 := to_screen(live.points[0])
			var p1 := to_screen(live.shape_control_points[1] if _shape_kind == "arrow" else live.points[live.points.size() - 1])
			_draw_sel_handle_dot(p0, 3.5, 1.5, 0.9)
			_draw_sel_handle_dot(p1, 3.5, 1.5, 0.9)
		else:
			var sc := to_screen(_shape_origin)
			var st := to_screen(live_tip)
			_draw_sel_handle_dot(sc, 3.0, 1.5, 0.9)
			_draw_sel_handle_dot(st, 3.5, 1.5, 0.9)

	if line_active:
		if line_shape_mode == "line":
			var p0 := to_screen(line_start)
			var p1 := to_screen(line_end)
			_draw_sel_handle_dot(p0, 3.0, 1.5, 0.9)
			_draw_sel_handle_dot(p1, 3.0, 1.5, 0.9)
			if Input.is_key_pressed(KEY_SHIFT) and p0.distance_to(p1) > 4.0:
				var f := ThemeDB.fallback_font
				if f != null:
					var deg := roundi(rad_to_deg((line_end - line_start).angle()))
					var lbl := "%d°" % deg
					overlay.draw_string(f, p1 + Vector2(12, -10), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, _get_sel_accent(0.95))
		elif live != null:
			var sh_handles := _get_shape_handles_screen(live)
			for h in sh_handles:
				_draw_sel_handle_dot(h, 3.0, 1.5, 0.85)

	if text_drag_active:
		var s0 := to_screen(text_drag_start_world)
		var s1 := to_screen(text_drag_cur_world)
		if s0.distance_to(s1) > Tuning.drag_start:
			var drag_r := Rect2(s0.min(s1), (s1 - s0).abs())
			overlay.draw_rect(drag_r, _get_sel_accent(0.08), true)
			overlay.draw_rect(drag_r, _get_sel_accent(0.85), false, 1.5)

	if screenshot_drag_active:
		var sel_r := Rect2(screenshot_start_screen.min(screenshot_cur_screen), (screenshot_cur_screen - screenshot_start_screen).abs()).intersection(Rect2(Vector2.ZERO, view_px))
		var dim_col := Color(0.0, 0.0, 0.0, 0.28)
		if sel_r.position.y > 0.0:
			overlay.draw_rect(Rect2(0.0, 0.0, view_px.x, sel_r.position.y), dim_col, true)
		if sel_r.end.y < view_px.y:
			overlay.draw_rect(Rect2(0.0, sel_r.end.y, view_px.x, view_px.y - sel_r.end.y), dim_col, true)
		if sel_r.position.x > 0.0 and sel_r.size.y > 0.0:
			overlay.draw_rect(Rect2(0.0, sel_r.position.y, sel_r.position.x, sel_r.size.y), dim_col, true)
		if sel_r.end.x < view_px.x and sel_r.size.y > 0.0:
			overlay.draw_rect(Rect2(sel_r.end.x, sel_r.position.y, view_px.x - sel_r.end.x, sel_r.size.y), dim_col, true)
		if sel_r.size.x > 1.0 and sel_r.size.y > 1.0:
			overlay.draw_rect(sel_r, _get_sel_accent(0.95), false, 2.0)
			var hf := _get_sel_handle_fill()
			overlay.draw_rect(sel_r.grow(-1.5), Color(hf.r, hf.g, hf.b, 0.9), false, 1.0)
			var bl := minf(12.0, minf(sel_r.size.x, sel_r.size.y) * 0.35)
			var bc := Color(hf.r, hf.g, hf.b, 0.98)
			overlay.draw_line(sel_r.position, sel_r.position + Vector2(bl, 0), bc, 2.5)
			overlay.draw_line(sel_r.position, sel_r.position + Vector2(0, bl), bc, 2.5)
			overlay.draw_line(Vector2(sel_r.end.x, sel_r.position.y), Vector2(sel_r.end.x - bl, sel_r.position.y), bc, 2.5)
			overlay.draw_line(Vector2(sel_r.end.x, sel_r.position.y), Vector2(sel_r.end.x, sel_r.position.y + bl), bc, 2.5)
			overlay.draw_line(Vector2(sel_r.position.x, sel_r.end.y), Vector2(sel_r.position.x + bl, sel_r.end.y), bc, 2.5)
			overlay.draw_line(Vector2(sel_r.position.x, sel_r.end.y), Vector2(sel_r.position.x, sel_r.end.y - bl), bc, 2.5)
			overlay.draw_line(sel_r.end, sel_r.end + Vector2(-bl, 0), bc, 2.5)
			overlay.draw_line(sel_r.end, sel_r.end + Vector2(0, -bl), bc, 2.5)
			var f_dim := ThemeDB.fallback_font
			if f_dim != null and sel_r.size.x >= 8.0 and sel_r.size.y >= 8.0:
				var d_txt := "%d × %d" % [roundi(sel_r.size.x), roundi(sel_r.size.y)]
				var tsz := f_dim.get_string_size(d_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
				var lp := Vector2(clampf(sel_r.end.x - tsz.x - 10.0, 6.0, maxf(6.0, view_px.x - tsz.x - 14.0)), clampf(sel_r.end.y + 18.0, 18.0, maxf(18.0, view_px.y - 8.0)))
				overlay.draw_rect(Rect2(lp.x - 4.0, lp.y - 12.0, tsz.x + 8.0, 16.0), Color(0.08, 0.10, 0.14, 0.82), true)
				overlay.draw_string(f_dim, lp, d_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.95))

	if lasso_active and (lasso_dragged or current_tool == Tool.LASSO_ERASER or current_tool == Tool.HULL_HIGHLIGHTER) and lasso_points.size() > 1:
		var col: Color
		if current_tool == Tool.LASSO_ERASER:
			col = Color(0.9, 0.25, 0.25, 0.8)
		elif current_tool == Tool.HULL_HIGHLIGHTER:
			var hc := _safe_color(highlighter_color_index)
			col = Color(hc.r, hc.g, hc.b, 0.85)
		else:
			col = _get_sel_accent(0.85)
		if (current_tool == Tool.LASSO_SELECT and selection_rect_mode) or (current_tool == Tool.LASSO_ERASER and lasso_eraser_rect_mode):
			var s0 := to_screen(lasso_points[0])
			var s1 := to_screen(lasso_points[lasso_points.size() - 1])
			var sel_r := Rect2(s0.min(s1), (s1 - s0).abs())
			var fill_c := Color(0.9, 0.25, 0.25, 0.08) if current_tool == Tool.LASSO_ERASER else _get_sel_accent(0.08)
			overlay.draw_rect(sel_r, fill_c, true)
			overlay.draw_rect(sel_r, col, false, 2.0)
		else:
			overlay.draw_set_transform(-origin * zoom, 0.0, Vector2(zoom, zoom))
			overlay.draw_polyline(lasso_points, col, 2.0 / zoom, lasso_points.size() <= 96)
			overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if vspace_active:
		var y0_s := to_screen(Vector2(0.0, vspace_start_y)).y
		var y1_s := to_screen(Vector2(0.0, vspace_cur_y)).y
		var dy_w := vspace_cur_y - vspace_start_y
		var top_y := minf(y0_s, y1_s)
		var band_h := absf(y1_s - y0_s)
		var band_col := _get_sel_accent(0.14) if dy_w >= 0.0 else Color(0.92, 0.45, 0.22, 0.14)
		var line_col := _get_sel_accent(0.85) if dy_w >= 0.0 else Color(0.92, 0.45, 0.22, 0.85)
		if band_h > 0.5:
			overlay.draw_rect(Rect2(0.0, top_y, view_px.x, band_h), band_col, true)
		overlay.draw_line(Vector2(0.0, y0_s), Vector2(view_px.x, y0_s), Color(line_col.r, line_col.g, line_col.b, 0.45), 1.5, true)
		overlay.draw_line(Vector2(0.0, y1_s), Vector2(view_px.x, y1_s), line_col, 2.0, true)
		var f_vs := ThemeDB.fallback_font
		if f_vs != null:
			var v_txt := ("%+d px" % roundi(dy_w)) if dy_w >= 0.0 else ("%d px" % roundi(dy_w))
			var tsz := f_vs.get_string_size(v_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var bx := clampf(cursor_pos.x + 14.0, 8.0, maxf(8.0, view_px.x - tsz.x - 16.0))
			var by := clampf(y1_s - 8.0, 18.0, maxf(18.0, view_px.y - 8.0))
			overlay.draw_rect(Rect2(bx - 5.0, by - 12.0, tsz.x + 10.0, 17.0), Color(0.08, 0.10, 0.14, 0.85), true)
			overlay.draw_string(f_vs, Vector2(bx, by), v_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.95))

	if _has_selection() and not vspace_active:
		var sh := _get_selected_editable_shape()
		if sh != null and not drag_duplicate_active:
			var acc := _get_sel_accent(0.95)
			var sh_xform := selection_transform if (selection_drag_mode != 0 and selection_transform != Transform2D.IDENTITY) else Transform2D.IDENTITY
			var handles := _get_shape_handles_screen(sh, sh_xform)
			if (sh.shape_type == "line" or sh.shape_type == "arrow") and handles.size() >= 2:
				if sh.shape_control_points.size() < 3 or sh.shape_type == "line":
					overlay.draw_line(handles[0], handles[1], _get_sel_accent(0.45), 1.5, true)
				if handles.size() >= 4:
					_draw_sel_handle_dot(handles[3], 3.2, 1.5, 0.95)
				_draw_sel_handle_dot(handles[0], 4.5, 1.8, 0.95)
				_draw_sel_handle_dot(handles[1], 4.5, 1.8, 0.95)
				if sh.shape_type == "arrow" and handles.size() >= 3:
					overlay.draw_circle(handles[2], 3.9, _get_sel_handle_fill(), true, -1.0, true)
					overlay.draw_arc(handles[2], 3.9, 0.0, TAU, 18, acc, 1.5, true)
					overlay.draw_circle(handles[2], 1.45, acc, true, -1.0, true)
					if selection_drag_mode == 4 and selection_drag_handle == 2:
						var f_ah := ThemeDB.fallback_font
						if f_ah != null:
							overlay.draw_string(f_ah, handles[2] + Vector2(10, -8), "%.1fx" % sh.arrow_head_scale, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, acc)
				if selection_drag_mode == 4 and selection_drag_handle < 2 and _is_shape_snap_active():
					var f := ThemeDB.fallback_font
					if f != null:
						var deg := roundi(rad_to_deg((to_world(handles[1]) - to_world(handles[0])).angle()))
						overlay.draw_string(f, handles[selection_drag_handle] + Vector2(12, -10), "%d°" % deg, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, acc)
			elif (sh.shape_type == "rect" or sh.shape_type == "coords" or sh.shape_type == "grid") and handles.size() >= 9:
				var poly_scr := PackedVector2Array([handles[0], handles[1], handles[2], handles[3], handles[0]])
				overlay.draw_polyline(poly_scr, _get_sel_accent(0.75), 1.5, true)
				overlay.draw_line(handles[5], handles[8], _get_sel_accent(0.80), 1.5, true)
				for i in range(4, 8):
					_draw_sel_handle_dot(handles[i], 3.0, 1.5, 0.95)
				for i in range(4):
					_draw_sel_handle_dot(handles[i], 3.5, 1.5, 0.95)
				_draw_sel_rot_handle(handles[8], 4.0)
				if sh.shape_type == "coords" and handles.size() >= 10:
					overlay.draw_circle(handles[9], 4.5, Color(0.96, 0.56, 0.14))
					overlay.draw_arc(handles[9], 4.5, 0.0, TAU, 16, Color.WHITE, 1.5, true)
				elif sh.shape_type == "rect" and handles.size() >= 10:
					overlay.draw_circle(handles[9], 3.9, _get_sel_handle_fill(), true, -1.0, true)
					overlay.draw_arc(handles[9], 3.9, 0.0, TAU, 18, acc, 1.5, true)
					overlay.draw_circle(handles[9], 1.45, acc, true, -1.0, true)
					if selection_drag_mode == 4 and selection_drag_handle == 9:
						var f_cr := ThemeDB.fallback_font
						if f_cr != null:
							overlay.draw_string(f_cr, handles[9] + Vector2(10, -8), "R %d" % roundi(sh.shape_corner_radius), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, acc)
				if sh.shape_type == "grid" and not _selected_grid_line_axis.is_empty() and _selected_grid_line_idx >= 0:
					var hw_o := maxf(8.0, sh.shape_half_size.x)
					var hh_o := maxf(8.0, sh.shape_half_size.y)
					var gl_a := Vector2.ZERO
					var gl_b := Vector2.ZERO
					var gl_ok := false
					if _selected_grid_line_axis == "row":
						var rfs_o := sh.get_grid_row_fracs()
						if _selected_grid_line_idx < rfs_o.size():
							var y_o := lerpf(-hh_o, hh_o, clampf(rfs_o[_selected_grid_line_idx], 0.01, 0.99))
							gl_a = to_screen(sh_xform * (sh.shape_center + Vector2(-hw_o, y_o).rotated(sh.shape_rotation)))
							gl_b = to_screen(sh_xform * (sh.shape_center + Vector2(hw_o, y_o).rotated(sh.shape_rotation)))
							gl_ok = true
					elif _selected_grid_line_axis == "col":
						var cfs_o := sh.get_grid_col_fracs()
						if _selected_grid_line_idx < cfs_o.size():
							var x_o := lerpf(-hw_o, hw_o, clampf(cfs_o[_selected_grid_line_idx], 0.01, 0.99))
							gl_a = to_screen(sh_xform * (sh.shape_center + Vector2(x_o, -hh_o).rotated(sh.shape_rotation)))
							gl_b = to_screen(sh_xform * (sh.shape_center + Vector2(x_o, hh_o).rotated(sh.shape_rotation)))
							gl_ok = true
					if gl_ok:
						overlay.draw_line(gl_a, gl_b, acc, 2.5, true)
						_draw_sel_handle_dot(gl_a.lerp(gl_b, 0.5), 4.0, 1.5, 1.0)
				if ((selection_drag_mode == 4 and selection_drag_handle == 8) or selection_drag_mode == 3) and _is_shape_snap_active():
					var f := ThemeDB.fallback_font
					if f != null:
						var cur_rot := wrapf(sh.shape_rotation + (selection_rot_angle if selection_drag_mode == 3 else 0.0), -PI, PI)
						var deg := roundi(rad_to_deg(cur_rot))
						overlay.draw_string(f, handles[8] + Vector2(12, -10), "%d°" % deg, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, acc)
			elif sh.shape_type == "circle" and handles.size() >= 6:
				var ell_scr := PackedVector2Array()
				var segs := 48
				ell_scr.resize(segs + 1)
				var cs := cos(sh.shape_rotation)
				var sn := sin(sh.shape_rotation)
				for k in range(segs + 1):
					var a := TAU * float(k) / float(segs)
					var lx := cos(a) * sh.shape_half_size.x
					var ly := sin(a) * sh.shape_half_size.y
					ell_scr[k] = to_screen(sh_xform * (sh.shape_center + Vector2(lx * cs - ly * sn, lx * sn + ly * cs)))
				overlay.draw_polyline(ell_scr, _get_sel_accent(0.75), 1.5, true)
				var sc := to_screen(sh_xform * sh.shape_center)
				_draw_sel_handle_dot(sc, 3.0, 1.5, 0.95)
				overlay.draw_line(handles[0], handles[5], _get_sel_accent(0.80), 1.5, true)
				for i in range(4):
					_draw_sel_handle_dot(handles[i], 3.2, 1.5, 0.95)
				_draw_sel_handle_dot(handles[4], 4.0, 1.8, 0.95)
				_draw_sel_rot_handle(handles[5], 4.0)
			elif sh.shape_type == "triangle" and handles.size() >= 4:
				var tri_scr := PackedVector2Array([handles[0], handles[1], handles[2], handles[0]])
				overlay.draw_polyline(tri_scr, _get_sel_accent(0.75), 1.5, true)
				overlay.draw_line(handles[0], handles[3], _get_sel_accent(0.80), 1.5, true)
				for i in range(3):
					_draw_sel_handle_dot(handles[i], 3.8, 1.8, 0.95)
				_draw_sel_rot_handle(handles[3], 4.0)
				if handles.size() >= 5:
					overlay.draw_circle(handles[4], 3.9, _get_sel_handle_fill(), true, -1.0, true)
					overlay.draw_arc(handles[4], 3.9, 0.0, TAU, 18, acc, 1.5, true)
					overlay.draw_circle(handles[4], 1.45, acc, true, -1.0, true)
					if selection_drag_mode == 4 and selection_drag_handle == 4:
						var f_tcr := ThemeDB.fallback_font
						if f_tcr != null:
							overlay.draw_string(f_tcr, handles[4] + Vector2(10, -8), "R %d" % roundi(sh.shape_corner_radius), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, acc)
			elif sh.shape_type == "curve" and handles.size() >= 3:
				var n_cp := sh.shape_control_points.size()
				var poly_scr := PackedVector2Array()
				poly_scr.resize(sh.points.size())
				for k in range(sh.points.size()):
					poly_scr[k] = to_screen(sh_xform * sh.points[k])
				if poly_scr.size() >= 2:
					overlay.draw_polyline(poly_scr, _get_sel_accent(0.45), 1.4, true)
				for i in range(n_cp):
					if sh.is_curve_corner(i):
						var hp_c := handles[i]
						var d_rad := 5.2
						var diam := PackedVector2Array([
							hp_c + Vector2(0.0, -d_rad), hp_c + Vector2(d_rad, 0.0),
							hp_c + Vector2(0.0, d_rad), hp_c + Vector2(-d_rad, 0.0)
						])
						overlay.draw_colored_polygon(diam, _get_sel_handle_fill())
						diam.append(diam[0])
						overlay.draw_polyline(diam, _get_sel_accent(0.98), 1.8, true)
					else:
						_draw_sel_handle_dot(handles[i], 4.2, 1.8, 0.95)
				if _curve_close_snap_pending and selection_drag_mode == 4 and not sh.curve_closed and n_cp >= 3:
					var snap_i := (n_cp - 1) if selection_drag_handle == 0 else 0
					if snap_i >= 0 and snap_i < handles.size():
						overlay.draw_arc(handles[snap_i], 10.5, 0.0, TAU, 24, _get_sel_accent(0.95), 2.0, true)
				for i in range(n_cp, handles.size()):
					var hp := handles[i]
					var plus_fill := _get_sel_handle_fill()
					if theme_selection_handles and _sel_theme_sharp:
						overlay.draw_rect(Rect2(hp - Vector2(5.5, 5.5), Vector2(11.0, 11.0)), _get_sel_accent(0.95), true)
					else:
						overlay.draw_circle(hp, 5.5, _get_sel_accent(0.95))
					overlay.draw_line(hp + Vector2(-2.5, 0), hp + Vector2(2.5, 0), plus_fill, 1.3, true)
					overlay.draw_line(hp + Vector2(0, -2.5), hp + Vector2(0, 2.5), plus_fill, 1.3, true)
		else:
			var raw_sr := Rect2(to_screen(selection_rect.position), selection_rect.size * zoom)
			var sr := _get_selection_screen_rect()
			if selection_drag_mode != 3 and not drag_duplicate_active:
				if selection_fill_enabled:
					overlay.draw_rect(sr, _get_sel_accent(0.12), true)
				if raw_sr.size.x + 1.0 < sr.size.x or raw_sr.size.y + 1.0 < sr.size.y:
					if raw_sr.size.x >= 2.0 and raw_sr.size.y >= 2.0:
						overlay.draw_rect(raw_sr, _get_sel_accent(0.06), true)
					overlay.draw_rect(raw_sr, _get_sel_accent(0.38), false, 1.25)
				overlay.draw_rect(sr, _get_sel_accent(0.92), false, 2.0)
				var handles = _get_selection_handles_screen()

				overlay.draw_line(handles[5], handles[8], _get_sel_accent(0.82), 1.5, true)

				for i in range(4, 8):
					_draw_sel_handle_dot(handles[i], 2.5, 1.5, 1.0)

				for i in range(4):
					_draw_sel_handle_dot(handles[i], 3.0, 1.5, 1.0)

				_draw_sel_rot_handle(handles[8], 4.0)

	if (cursor_inside or live != null) and not _is_editing_text() and current_tool == Tool.LASSO_SELECT and (_hover_select_cursor == "rotate" or selection_drag_mode == 3):
		var rot_pos := cursor_pos if hide_os_cursor else (cursor_pos + Vector2(14.0, -14.0))
		_draw_rotate_cursor_icon(rot_pos)
	elif (cursor_inside or live_erasing or _finger_erase_pending) and _is_standard_erasing() and not _is_editing_text():
		var eraser_col := Color(1, 1, 1, 0.8) if dark_mode else Color(0, 0, 0, 0.7)
		overlay.draw_arc(cursor_pos, _eraser_px(), 0.0, TAU, 32, eraser_col, 1.5, true)
		if not _finger_erase_pending:
			PenLooks.draw(overlay, cursor_pos, eraser_col, _hover_tilt, left_handed, live_erasing, "eraser")
	elif (cursor_inside or live != null) and show_pen_tip and (live == null or Tuning.cursor_writing > 0.5) and not _is_editing_text():
		var tip_pos := cursor_pos
		var contrast_col := Color(1, 1, 1, 0.55) if dark_mode else Color(0, 0, 0, 0.45)
		if current_tool in [Tool.PEN, Tool.HIGHLIGHTER] and not aids.special in ["laser", "gauge", "spot", "pick"]:
			_draw_brush_cursor(tip_pos)
			if PenLooks.kind != "":
				var marks := current_tool == Tool.HIGHLIGHTER
				PenLooks.draw(overlay, tip_pos, _display_color(_safe_color(highlighter_color_index if marks else color_index)), _stroke_tilt if live != null else _hover_tilt, left_handed, live != null, "marker" if marks else "pen")
		elif current_tool == Tool.PEN:
			var pen_w := _target_width() if live != null else brush_size
			var tip_r := maxf(1.0, pen_w * 0.5 * zoom)
			overlay.draw_circle(tip_pos, tip_r, _display_color(_safe_color(color_index)))
			overlay.draw_arc(tip_pos, tip_r + 0.5, 0.0, TAU, 24, contrast_col, 1.0, true)
		elif current_tool == Tool.LINE:
			var lc := _display_color(_safe_color(color_index))
			var arm := 8.0
			var cross_col := Color(1, 1, 1, 0.75) if dark_mode else Color(0, 0, 0, 0.75)
			overlay.draw_line(cursor_pos + Vector2(-arm, 0), cursor_pos + Vector2(arm, 0), cross_col, 1.5, true)
			overlay.draw_line(cursor_pos + Vector2(0, -arm), cursor_pos + Vector2(0, arm), cross_col, 1.5, true)
			overlay.draw_circle(cursor_pos, maxf(1.5, brush_size * 0.5 * zoom), lc)
		elif current_tool == Tool.TEXT:
			var tc := _get_sel_accent(0.95) if theme_selection_handles else _display_color(_safe_color(color_index))
			var hh := clampf(text_size * 0.45 * zoom, 7.0, 18.0)
			var serif := 4.0
			overlay.draw_line(cursor_pos + Vector2(0, -hh), cursor_pos + Vector2(0, hh), tc, 1.5, true)
			overlay.draw_line(cursor_pos + Vector2(-serif, -hh), cursor_pos + Vector2(serif, -hh), tc, 1.5, true)
			overlay.draw_line(cursor_pos + Vector2(-serif, hh), cursor_pos + Vector2(serif, hh), tc, 1.5, true)
		elif current_tool == Tool.HULL_HIGHLIGHTER:
			var hc := _safe_color(highlighter_color_index)
			overlay.draw_circle(cursor_pos, 3.0, Color(hc.r, hc.g, hc.b, 0.85))
		elif current_tool == Tool.SCREENSHOT:
			var arm := 9.0
			var sc := _get_sel_accent(0.92) if theme_selection_handles else (Color(1.0, 1.0, 1.0, 0.85) if dark_mode else Color(0.10, 0.12, 0.16, 0.85))
			overlay.draw_line(cursor_pos + Vector2(-arm, 0), cursor_pos + Vector2(-3.0, 0), sc, 1.5, true)
			overlay.draw_line(cursor_pos + Vector2(3.0, 0), cursor_pos + Vector2(arm, 0), sc, 1.5, true)
			overlay.draw_line(cursor_pos + Vector2(0, -arm), cursor_pos + Vector2(0, -3.0), sc, 1.5, true)
			overlay.draw_line(cursor_pos + Vector2(0, 3.0), cursor_pos + Vector2(0, arm), sc, 1.5, true)
		elif current_tool == Tool.VERTICAL_SPACE:
			if not vspace_active:
				var gc := _get_sel_accent(0.45)
				var dash_x := 0.0
				while dash_x < view_px.x:
					overlay.draw_line(Vector2(dash_x, cursor_pos.y), Vector2(minf(view_px.x, dash_x + 8.0), cursor_pos.y), gc, 1.2, true)
					dash_x += 14.0
				var ac := _get_sel_accent(0.92)
				overlay.draw_line(cursor_pos + Vector2(0, -10.0), cursor_pos + Vector2(0, 10.0), ac, 1.6, true)
				overlay.draw_line(cursor_pos + Vector2(-3.5, -6.5), cursor_pos + Vector2(0, -10.0), ac, 1.6, true)
				overlay.draw_line(cursor_pos + Vector2(3.5, -6.5), cursor_pos + Vector2(0, -10.0), ac, 1.6, true)
				overlay.draw_line(cursor_pos + Vector2(-3.5, 6.5), cursor_pos + Vector2(0, 10.0), ac, 1.6, true)
				overlay.draw_line(cursor_pos + Vector2(3.5, 6.5), cursor_pos + Vector2(0, 10.0), ac, 1.6, true)
		elif current_tool == Tool.LASSO_SELECT:
			if _hover_select_cursor == "move" or selection_drag_mode == 1:
				var arm := 6.5
				var mc := _get_sel_accent(0.95)
				overlay.draw_line(cursor_pos + Vector2(-arm, 0), cursor_pos + Vector2(arm, 0), mc, 1.6, true)
				overlay.draw_line(cursor_pos + Vector2(0, -arm), cursor_pos + Vector2(0, arm), mc, 1.6, true)
				overlay.draw_circle(cursor_pos, 2.0, _get_sel_handle_fill())
			elif _hover_select_cursor == "handle" or selection_drag_mode in [2, 4]:
				_draw_sel_rot_handle(cursor_pos, 4.0)
			else:
				var arm := 6.0
				var sc := _get_sel_accent(0.92)
				overlay.draw_line(cursor_pos + Vector2(-arm, 0), cursor_pos + Vector2(-2.0, 0), sc, 1.5, true)
				overlay.draw_line(cursor_pos + Vector2(2.0, 0), cursor_pos + Vector2(arm, 0), sc, 1.5, true)
				overlay.draw_line(cursor_pos + Vector2(0, -arm), cursor_pos + Vector2(0, -2.0), sc, 1.5, true)
				overlay.draw_line(cursor_pos + Vector2(0, 2.0), cursor_pos + Vector2(0, arm), sc, 1.5, true)
				overlay.draw_circle(cursor_pos, 1.8, sc)
		else:
			overlay.draw_circle(cursor_pos, 2, _get_sel_accent(0.85))


func _draw_rotate_cursor_icon(pos: Vector2) -> void:
	var r := 8.0
	var start_a := -PI * 0.75
	var end_a := PI * 0.65
	var col := _get_sel_accent(0.98)
	var fill_c := _get_sel_handle_fill()
	overlay.draw_arc(pos, r, start_a, end_a, 18, Color(fill_c.r, fill_c.g, fill_c.b, 0.85), 3.2, true)
	overlay.draw_arc(pos, r, start_a, end_a, 18, col, 1.8, true)
	var tip := pos + Vector2.from_angle(end_a) * r
	var tang := Vector2.from_angle(end_a + PI * 0.5)
	var radial := Vector2.from_angle(end_a)
	var tri := PackedVector2Array([
		tip + tang * 4.2,
		tip - tang * 1.5 + radial * 3.4,
		tip - tang * 1.5 - radial * 3.4
	])
	overlay.draw_colored_polygon(tri, col)


# ---------------------------------------------------------------- GUI Toolbar & Options Menu

func _request_tool_shortcut(t: Tool) -> void:
	if tool_shortcut_requested.get_connections().is_empty():
		_set_tool(t)
	else:
		tool_shortcut_requested.emit(int(t))


func _set_tool(t: Tool) -> void:
	_lent = -1
	if _is_editing_text():
		_commit_text_edit()
	_cancel_live_drawing()
	_hide_touch_context_menu()
	#canvas_activated.emit()
	current_tool = t
	shot_shares = false
	aids.special = ""
	if text_pick.on:
		text_pick.set_on(false)
	if stamp_tex != null:
		set_stamp(null)
	_clear_selection()
	_refresh()
	tool_changed.emit()
	if t == Tool.SCREENSHOT:
		# The menu of a selection is needed right after the snapshot.
		_ensure_gui_built.call_deferred()


func _sync_text_editor_theme() -> void:
	if text_editor != null:
		text_editor.set_selection_theme(theme_selection_handles, _sel_theme_accent, _sel_theme_handle_fill, _sel_theme_sharp)


func set_theme_selection_handles(on: bool) -> void:
	if theme_selection_handles == on:
		return
	theme_selection_handles = on
	_sync_text_editor_theme()
	if overlay != null:
		overlay.queue_redraw()


func _get_sel_accent(alpha: float = 1.0) -> Color:
	var c := _sel_theme_accent if theme_selection_handles else Color(0.2, 0.5, 1.0, 1.0)
	return Color(c.r, c.g, c.b, alpha)


func _get_sel_handle_fill() -> Color:
	return _sel_theme_handle_fill if theme_selection_handles else Color.WHITE


func _draw_sel_handle_dot(pos: Vector2, r: float, border_w: float = 1.5, border_alpha: float = 1.0) -> void:
	r *= Tuning.handle_size
	var fill_c := _get_sel_handle_fill()
	var bord_c := _get_sel_accent(border_alpha)
	if theme_selection_handles and _sel_theme_sharp:
		var sr := Rect2(pos - Vector2(r, r), Vector2(r * 2.0, r * 2.0))
		overlay.draw_rect(sr, fill_c, true)
		overlay.draw_rect(sr, bord_c, false, border_w)
	else:
		overlay.draw_circle(pos, r, fill_c)
		overlay.draw_arc(pos, r, 0.0, TAU, 16, bord_c, border_w, true)


func _draw_sel_rot_handle(pos: Vector2, r: float) -> void:
	r *= Tuning.handle_size
	var acc := _get_sel_accent(1.0)
	var fill_c := _get_sel_handle_fill()
	if theme_selection_handles and _sel_theme_sharp:
		var sr := Rect2(pos - Vector2(r, r), Vector2(r * 2.0, r * 2.0))
		overlay.draw_rect(sr, acc, true)
		var ir := maxf(1.5, r * 0.45)
		overlay.draw_rect(Rect2(pos - Vector2(ir, ir), Vector2(ir * 2.0, ir * 2.0)), fill_c, true)
	else:
		overlay.draw_circle(pos, r, acc)
		overlay.draw_circle(pos, maxf(1.5, r * 0.5), fill_c)


var _chosen_box: StyleBoxFlat
var _chosen_for: Dictionary = {}


# The same look for "this is on" as everywhere else in the app.
func _mark_chosen(b: Button, on: bool) -> void:
	if b == null or _cached_ui_theme_pal.is_empty():
		return
	if _chosen_box == null or not is_same(_chosen_for, _cached_ui_theme_pal):
		_chosen_for = _cached_ui_theme_pal
		if _chosen_box == null:
			_chosen_box = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		preload("res://ui_themes.gd").shape_choice(_chosen_box, _cached_ui_theme_pal)
	b.modulate = Color(1, 1, 1, 1.0 if on or str(_cached_ui_theme_pal.get("btn_style", "")) == "pop" else 0.8)
	for st in ["normal", "hover", "pressed"]:
		if on:
			b.add_theme_stylebox_override(st, _chosen_box)
		elif b.has_theme_stylebox_override(st) and b.get_theme_stylebox(st) == _chosen_box:
			b.remove_theme_stylebox_override(st)


func _update_text_format_menu() -> void:
	_notify_outline_selection_if_changed()
	if not _gui_built:
		if _popup_edit_kind == "text" or _is_editing_text():
			_ensure_gui_built()
		else:
			return
	if text_format_menu == null:
		return
	if _popup_edit_kind == "text":
		text_format_menu.visible = true
		return
	if not _is_editing_text():
		text_format_menu.visible = false
		if _sel_color_popup_mode == "text":
			_hide_sel_color_popup()
		_hide_tf_font_popup()
		return

	text_format_menu.visible = true
	var st := text_editor.get_active_style()
	var is_b := bool(st.get("bold", false))
	var is_i := bool(st.get("italic", false))
	var is_u := bool(st.get("underline", false))
	var is_s := bool(st.get("strike", false))
	var sz := float(st.get("size", editing_text.font_size))
	var t_col: Color = st.get("color", editing_text.color)
	if btn_tf_font != null:
		btn_tf_font.tooltip_text = "Font: %s" % NoteText.get_font_preset_name(str(st.get("font", "")))
	if _tf_color_swatch_style != null:
		_set_color_swatch_display(_tf_color_swatch_style, _display_color(t_col))

	_mark_chosen(btn_fmt_bold, is_b)
	_mark_chosen(btn_fmt_italic, is_i)
	_mark_chosen(btn_fmt_underline, is_u)
	_mark_chosen(btn_fmt_strike, is_s)
	_mark_chosen(btn_tf_formula, st.has("raw"))
	_mark_chosen(btn_tf_markdown, text_editor.as_source)
	btn_tf_markdown.tooltip_text = "Done with Markdown" if text_editor.as_source else ("Show Markdown" if text_editor.has_markdown() else "Read as Markdown")
	var link := text_editor.link_here()
	btn_tf_link.visible = link != ""
	btn_tf_link.tooltip_text = "Open " + link

	_syncing_text_menu = true
	slider_fmt_size.set_value_no_signal(clampf(sz, slider_fmt_size.min_value, slider_fmt_size.max_value))
	lbl_fmt_size.text = "%d" % roundi(sz)
	_syncing_text_menu = false

	if _fmt_size_dragging:
		return

	text_format_menu.reset_size()
	var menu_size := text_format_menu.size
	if menu_size.x <= 1.0:
		menu_size = text_format_menu.get_combined_minimum_size()

	var ed_rect := glass_rect(Rect2(text_editor.position, text_editor.size))
	var px := ed_rect.position.x + (ed_rect.size.x - menu_size.x) * 0.5
	var py := ed_rect.position.y - menu_size.y - 8.0
	if py < 8.0:
		py = ed_rect.position.y + ed_rect.size.y + 8.0

	px = clampf(px, 8.0, maxf(8.0, size.x - menu_size.x - 8.0))
	py = clampf(py, 8.0, maxf(8.0, size.y - menu_size.y - 8.0))
	text_format_menu.position = Vector2(px, py)
	if _sel_color_popup != null and _sel_color_popup.visible and _sel_color_popup_mode == "text" and _sel_color_anchor != null and is_instance_valid(_sel_color_anchor):
		_position_sel_color_popup("text", _sel_color_anchor)
	if _tf_font_popup != null and _tf_font_popup.visible and _tf_font_anchor != null and is_instance_valid(_tf_font_anchor):
		_position_tf_font_popup(_tf_font_anchor)


func _format_sel_size(v: float) -> String:
	return str(roundi(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


func _on_selection_size_slider_changed(v: float) -> void:
	_syncing_sel_sliders = true
	var lbl_txt := _format_sel_size(v)
	if selection_size_slider != null:
		selection_size_slider.set_value_no_signal(v)
	if lbl_selection_size != null:
		lbl_selection_size.text = lbl_txt
	if top_size_slider != null:
		top_size_slider.set_value_no_signal(v)
	if lbl_top_size != null:
		lbl_top_size.text = lbl_txt
	_syncing_sel_sliders = false
	_change_selected_strokes_size(v)


func _on_selection_opacity_slider_changed(v: float) -> void:
	_syncing_sel_sliders = true
	var lbl_txt := "%d%%" % roundi(v * 100.0)
	if selection_opacity_slider != null:
		selection_opacity_slider.set_value_no_signal(v)
	if lbl_selection_opacity != null:
		lbl_selection_opacity.text = lbl_txt
	if top_opacity_slider != null:
		top_opacity_slider.set_value_no_signal(v)
	if lbl_top_opacity != null:
		lbl_top_opacity.text = lbl_txt
	_syncing_sel_sliders = false
	_change_selected_highlights_opacity(v)


func _update_selection_menu() -> void:
	_notify_outline_selection_if_changed()
	if not _gui_built:
		var need_sel_gui := (_popup_edit_kind == "selection") or (_has_selection() and selection_drag_mode == 0 and not lasso_active and not drag_duplicate_active and not vspace_active and not _is_editing_text())
		if need_sel_gui:
			_ensure_gui_built()
		else:
			return
	if selection_menu == null:
		return
	if _popup_edit_kind == "selection":
		selection_menu.visible = true
		return

	var has_selection := _has_selection()
	if not has_selection or Tuning.sel_popup < 0.5 or selection_drag_mode != 0 or lasso_active or drag_duplicate_active or vspace_active or _is_editing_text():
		selection_menu.visible = false
		if _sel_color_popup_mode == "selection":
			_hide_sel_color_popup()
		if selection_top_bar != null:
			selection_top_bar.visible = false
		return

	selection_menu.visible = true
	var cur_sel_scope := get_active_selection_popup_scope()
	var active_items := get_selection_popup_items_for_scope(cur_sel_scope)
	var lkey := cur_sel_scope + ":" + ",".join(active_items)
	if _last_sel_popup_layout_key != lkey:
		_last_sel_popup_layout_key = lkey
		_rebuild_single_popup_row(_sel_action_hbox, _sel_btn_map, active_items, "")
	if btn_sel_color != null:
		var has_col_target := not selected_strokes.is_empty() or not selected_texts.is_empty()
		btn_sel_color.visible = active_items.has("color") and has_col_target
		if btn_sel_color.visible and _sel_color_swatch_style != null:
			_set_color_swatch_display(_sel_color_swatch_style, _get_active_popup_color("selection"))
	if btn_sel_fill != null:
		var can_fill := _has_fillable_strokes_selected()
		btn_sel_fill.visible = active_items.has("fill") and can_fill
		if btn_sel_fill.visible:
			var any_f := false
			for s in selected_strokes:
				if _is_stroke_fillable(s) and s.fill_alpha > 0.001:
					any_f = true
					break
			_mark_chosen(btn_sel_fill, any_f)
	if btn_sel_add_more != null:
		_mark_chosen(btn_sel_add_more, selection_add)
	if btn_sel_same_color != null:
		btn_sel_same_color.visible = active_items.has("select_same_color") and (not selected_strokes.is_empty() or not selected_texts.is_empty())
	var sel_count := selected_strokes.size() + selected_images.size() + selected_texts.size()
	if btn_sel_use_brush != null:
		btn_sel_use_brush.visible = app_mode != "notes" and active_items.has("use_brush") and not selected_strokes.is_empty() and selected_images.is_empty() and selected_texts.is_empty()
	if btn_sel_align_h != null:
		btn_sel_align_h.visible = active_items.has("align_h") and sel_count >= 2
	if btn_sel_align_v != null:
		btn_sel_align_v.visible = active_items.has("align_v") and sel_count >= 2
	if btn_sel_reset_rot != null:
		btn_sel_reset_rot.visible = active_items.has("reset_rotation") and _has_rotated_selection()
	if btn_edit_text != null:
		btn_edit_text.visible = active_items.has("edit_text") and (selected_texts.size() == 1 and selected_strokes.is_empty() and selected_images.is_empty())
	if btn_sel_dashed != null:
		var has_non_hull_stroke := false
		for s in selected_strokes:
			if not s.is_hull:
				has_non_hull_stroke = true
				break
		var want_dashed := active_items.has("dashed") and has_non_hull_stroke
		btn_sel_dashed.visible = want_dashed
		if want_dashed:
			_mark_chosen(btn_sel_dashed, selected_strokes[0].is_dashed)
	if btn_sel_pdf_dual != null:
		var has_pdf_sel := false
		var non_pdf_count := 0
		for img in selected_images:
			if img.is_pdf_document_page():
				has_pdf_sel = true
			else:
				non_pdf_count += 1
		btn_sel_pdf_dual.visible = active_items.has("pdf_dual") and has_pdf_sel
		if btn_sel_pdf_dual.visible:
			UiIcons.apply_button_icon(btn_sel_pdf_dual, "file_text" if pdf_dual_page else "book_open", 16.0, "Single Page" if pdf_dual_page else "Dual Page")
			_mark_chosen(btn_sel_pdf_dual, pdf_dual_page)
		if btn_sel_whole_pdf != null:
			btn_sel_whole_pdf.visible = active_items.has("whole_pdf") and has_pdf_sel
		if btn_sel_lock_pdf != null:
			btn_sel_lock_pdf.visible = active_items.has("lock_pdf") and has_pdf_sel and not pdf_locked
		if btn_sel_crop != null:
			btn_sel_crop.visible = active_items.has("crop") and selected_images.size() == 1 and non_pdf_count == 1
		if btn_sel_text != null:
			btn_sel_text.visible = active_items.has("to_text") and _can_read_selection()
		if btn_sel_look != null:
			btn_sel_look.visible = active_items.has("look") and dark_mode and not selected_images.is_empty()
			if btn_sel_look.visible:
				var dark := looks_dark(selected_images[0])
				UiIcons.apply_button_icon(btn_sel_look, "sun" if dark else "moon", 18.0)
				btn_sel_look.tooltip_text = "Original Colors" if dark else "Dark Colors"
		if btn_sel_lock_img != null:
			btn_sel_lock_img.visible = active_items.has("lock_img") and (non_pdf_count > 0)
			if btn_sel_lock_img.visible:
				UiIcons.apply_button_icon(btn_sel_lock_img, "unlock" if images_locked else "lock", 18.0)
				btn_sel_lock_img.tooltip_text = "Unlock Images" if images_locked else "Lock Images"
		if btn_sel_arrange_grid != null:
			btn_sel_arrange_grid.visible = active_items.has("arrange_grid") and (selected_images.size() >= 2 and non_pdf_count > 0)
	elif btn_sel_arrange_grid != null:
		btn_sel_arrange_grid.visible = active_items.has("arrange_grid") and (selected_images.size() >= 2)
	if btn_sel_add_outline != null:
		btn_sel_add_outline.visible = app_mode != "art" and active_items.has("add_outline") and has_outline_addable_selection()
	if btn_sel_to_formula != null:
		btn_sel_to_formula.visible = app_mode != "art" and active_items.has("to_formula") and (not selected_strokes.is_empty() or not selected_texts.is_empty() or not selected_images.is_empty())
	if btn_sel_group != null:
		var gst := _get_selection_group_state()
		var g_tot: int = int(gst["total"])
		var g_any: bool = bool(gst["any_grouped"])
		var g_all: bool = bool(gst["all_same_group"])
		btn_sel_group.visible = active_items.has("group") and (g_tot >= 2 or g_any)
		if btn_sel_group.visible:
			var show_ungroup := g_all or (g_tot == 1 and g_any)
			UiIcons.apply_button_icon(btn_sel_group, "ungroup" if show_ungroup else "group", 18.0)
			btn_sel_group.tooltip_text = "Ungroup" if show_ungroup else "Group"
			_mark_chosen(btn_sel_group, show_ungroup)

	var has_size := _has_resizable_strokes_selected()
	var only_hl := _is_only_highlights_selected()
	var has_hl := _has_any_highlights_selected()
	var show_size_popup := has_size and (selection_size_slider_mode == SliderPlacement.POPUP or selection_size_slider_mode == SliderPlacement.BOTH)
	var show_size_top := has_size and (selection_size_slider_mode == SliderPlacement.TOP or selection_size_slider_mode == SliderPlacement.BOTH)
	var show_op_popup := has_hl and (selection_opacity_slider_mode == SliderPlacement.POPUP or selection_opacity_slider_mode == SliderPlacement.BOTH)
	var show_op_top := has_hl and (selection_opacity_slider_mode == SliderPlacement.TOP or selection_opacity_slider_mode == SliderPlacement.BOTH)

	_syncing_sel_sliders = true
	if has_size:
		var cur_sz := _get_selected_stroke_size()
		var min_sz := 4.0 if only_hl else 0.2
		var max_sz := maxf(50.0 if only_hl else 25.0, cur_sz)
		var step_sz := 1.0 if only_hl else 0.1
		var sz_txt := _format_sel_size(cur_sz)
		for sld in [selection_size_slider, top_size_slider]:
			if sld != null:
				sld.min_value = min_sz
				sld.max_value = max_sz
				sld.step = step_sz
				sld.set_value_no_signal(cur_sz)
		if lbl_selection_size != null:
			lbl_selection_size.text = sz_txt
		if lbl_top_size != null:
			lbl_top_size.text = sz_txt
	if has_hl:
		var op := _get_selected_highlight_opacity()
		var op_txt := "%d%%" % roundi(op * 100.0)
		for sld in [selection_opacity_slider, top_opacity_slider]:
			if sld != null:
				sld.set_value_no_signal(op)
		if lbl_selection_opacity != null:
			lbl_selection_opacity.text = op_txt
		if lbl_top_opacity != null:
			lbl_top_opacity.text = op_txt
	var has_fill := _has_filled_strokes_selected()
	if has_fill:
		var fop := _get_selected_fill_opacity()
		if selection_fill_opacity_slider != null:
			selection_fill_opacity_slider.set_value_no_signal(fop)
		if lbl_selection_fill_opacity != null:
			lbl_selection_fill_opacity.text = "%d%%" % roundi(fop * 100.0)
	var has_arrow := _has_arrows_selected()
	if has_arrow:
		var ah_sc := _get_selected_arrow_head_scale()
		var ah_st := _get_selected_arrow_head_style()
		if selection_arrow_size_slider != null:
			selection_arrow_size_slider.set_value_no_signal(ah_sc)
		if lbl_selection_arrow_size != null:
			lbl_selection_arrow_size.text = "%.1fx" % ah_sc
		for i in range(selection_arrow_style_buttons.size()):
			_mark_chosen(selection_arrow_style_buttons[i], ah_st & 3 == ARROW_STYLE_ORDER[i])
		if btn_arrow_both != null:
			_mark_chosen(btn_arrow_both, ah_st >= 4)
			_mark_chosen(btn_arrow_bent, _arrow_is_bent())
	var has_cr := _has_corner_radius_shapes_selected()
	if has_cr:
		var cr_val := _get_selected_corner_radius()
		var max_cr := _get_selected_max_corner_radius()
		var disp_cr := minf(cr_val, max_cr)
		if selection_corner_radius_slider != null:
			selection_corner_radius_slider.max_value = max_cr
			selection_corner_radius_slider.set_value_no_signal(disp_cr)
		if lbl_selection_corner_radius != null:
			lbl_selection_corner_radius.text = "%d" % roundi(disp_cr)
	var has_coords := _has_coords_selected()
	if has_coords:
		var cs := _get_selected_coords()
		if cs != null:
			for i in range(selection_coord_mode_buttons.size()):
				_mark_chosen(selection_coord_mode_buttons[i], cs.coord_axes_mode == i)
			for i in range(selection_coord_arrow_buttons.size()):
				_mark_chosen(selection_coord_arrow_buttons[i], cs.coord_arrows == i)
			if chk_sel_coord_ticks != null:
				chk_sel_coord_ticks.set_pressed_no_signal(cs.coord_ticks)
			if chk_sel_coord_grid != null:
				chk_sel_coord_grid.set_pressed_no_signal(cs.coord_grid)
			if slider_sel_coord_step != null:
				slider_sel_coord_step.set_value_no_signal(cs.coord_tick_step)
			if lbl_sel_coord_step != null:
				lbl_sel_coord_step.text = "%d" % roundi(cs.coord_tick_step)
	_syncing_sel_sliders = false

	var sl_size := is_selection_popup_slider_enabled("size")
	var sl_op := is_selection_popup_slider_enabled("opacity")
	var sl_fill := is_selection_popup_slider_enabled("fill_opacity")
	var sl_ah := is_selection_popup_slider_enabled("arrow_head_size")
	var sl_ast := is_selection_popup_slider_enabled("arrow_head_style")
	var sl_cr := is_selection_popup_slider_enabled("corner_radius")
	var sl_grid := is_selection_popup_slider_enabled("grid")
	if selection_size_row != null:
		selection_size_row.visible = show_size_popup and sl_size
	if selection_opacity_row != null:
		selection_opacity_row.visible = show_op_popup and sl_op
	if selection_fill_opacity_row != null:
		selection_fill_opacity_row.visible = has_fill and sl_fill
	if selection_arrow_size_row != null:
		selection_arrow_size_row.visible = has_arrow and sl_ah
	if selection_arrow_style_row != null:
		selection_arrow_style_row.visible = has_arrow and sl_ast
	if selection_corner_radius_row != null:
		selection_corner_radius_row.visible = has_cr and sl_cr
	if selection_coords_box != null:
		selection_coords_box.visible = has_coords
	var sel_grid := _get_selected_grid()
	if selection_grid_box != null:
		selection_grid_box.visible = (sel_grid != null) and sl_grid
		if sel_grid != null:
			if slider_sel_grid_rows != null:
				slider_sel_grid_rows.set_value_no_signal(sel_grid.grid_rows)
			if lbl_sel_grid_rows != null:
				lbl_sel_grid_rows.text = str(sel_grid.grid_rows)
			if slider_sel_grid_cols != null:
				slider_sel_grid_cols.set_value_no_signal(sel_grid.grid_cols)
			if lbl_sel_grid_cols != null:
				lbl_sel_grid_cols.text = str(sel_grid.grid_cols)
	if top_size_row != null:
		top_size_row.visible = show_size_top and sl_size
	if top_opacity_row != null:
		top_opacity_row.visible = show_op_top and sl_op
	if selection_top_bar != null:
		selection_top_bar.visible = ((show_size_top and sl_size) or (show_op_top and sl_op))
	_sync_selection_popup_slider_alignment()

	if _sel_slider_dragging:
		return

	if selection_top_bar != null and selection_top_bar.visible:
		selection_top_bar.reset_size()
		var bar_size := selection_top_bar.size
		if bar_size.x <= 1.0:
			bar_size = selection_top_bar.get_combined_minimum_size()
		var top_px := clampf((size.x - bar_size.x) * 0.5, 10.0, maxf(10.0, size.x - bar_size.x - 10.0))
		var top_py := clampf(selection_top_bar_y, 10.0, maxf(10.0, size.y - bar_size.y - 10.0))
		selection_top_bar.position = Vector2(top_px, top_py)

	selection_menu.reset_size()
	
	var flat := _get_selection_screen_rect()
	var sr := glass_rect(flat)
	var handle_pts: Array[Vector2] = []
	var sh_m := _get_selected_editable_shape()
	if sh_m != null:
		var sh_handles := _get_shape_handles_screen(sh_m)
		for hp in sh_handles:
			hp = to_glass(hp)
			handle_pts.append(hp)
			sr = sr.expand(hp)
	else:
		var rot_pt := to_glass(Vector2(flat.end.x + 28.0, flat.get_center().y))
		handle_pts.append(rot_pt)
		sr = sr.expand(rot_pt)
	var avoid_sr := sr.grow(10.0)

	var menu_size := selection_menu.size
	if menu_size.x <= 1.0:
		menu_size = selection_menu.get_combined_minimum_size()

	var max_x := maxf(10.0, size.x - menu_size.x - 10.0)
	var max_y := maxf(10.0, size.y - menu_size.y - 10.0)
	var gap := 12.0
	var cx := clampf(avoid_sr.position.x + (avoid_sr.size.x - menu_size.x) * 0.5, 10.0, max_x)
	var cy := clampf(avoid_sr.position.y + (avoid_sr.size.y - menu_size.y) * 0.5, 10.0, max_y)
	var candidates: Array[Vector2] = [
		Vector2(cx, avoid_sr.end.y + gap),
		Vector2(cx, avoid_sr.position.y - menu_size.y - gap),
		Vector2(avoid_sr.end.x + gap, cy),
		Vector2(avoid_sr.position.x - menu_size.x - gap, cy)
	]
	var chosen := Vector2(cx, clampf(avoid_sr.end.y + gap, 10.0, max_y))
	var best_score := INF
	for cand in candidates:
		var clamped := Vector2(clampf(cand.x, 10.0, max_x), clampf(cand.y, 10.0, max_y))
		var r_cand := Rect2(clamped, menu_size)
		var handle_hits := 0
		for hp in handle_pts:
			if r_cand.grow(8.0).has_point(hp):
				handle_hits += 1
		var inter := r_cand.intersection(avoid_sr)
		var overlap_area := (inter.size.x * inter.size.y) if (inter.size.x > 0.0 and inter.size.y > 0.0) else 0.0
		var oob_pen := absf(cand.x - clamped.x) + absf(cand.y - clamped.y)
		var score := float(handle_hits) * 1000000.0 + overlap_area + oob_pen * 40.0
		if score < best_score:
			best_score = score
			chosen = clamped
			if handle_hits == 0 and overlap_area <= 0.1 and oob_pen <= 0.1:
				break

	selection_menu.position = chosen
	if _sel_color_popup != null and _sel_color_popup.visible and _sel_color_popup_mode == "selection" and _sel_color_anchor != null and is_instance_valid(_sel_color_anchor):
		_position_sel_color_popup("selection", _sel_color_anchor)


func _on_drag_dup_button_input(event: InputEvent, btn: Control = null) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_drag_dup_touch_index = -1
		var mb := event as InputEventMouseButton
		var gpos: Vector2 = (btn.global_position + mb.position) if btn != null else get_global_mouse_position()
		_start_drag_duplicate(gpos)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and event.pressed and not event.is_canceled():
		var st := event as InputEventScreenTouch
		_drag_dup_touch_index = st.index
		var gpos: Vector2 = (btn.global_position + st.position) if btn != null else (global_position + get_local_mouse_position())
		_start_drag_duplicate(gpos)
		get_viewport().set_input_as_handled()
		
func _on_del_button_input(event: InputEvent, b: Button) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
	elif not (event is InputEventScreenTouch and event.pressed):
		return
	_delete_selection()


func _ensure_gui_built() -> void:
	if _gui_built:
		return
	_gui_built = true
	_setup_gui()
	if not _cached_ui_theme_pal.is_empty():
		apply_ui_theme(_cached_ui_theme_pal, _cached_ui_theme_refresh_icons)


func _setup_gui() -> void:
	# Floating selection menu
	selection_menu = PanelContainer.new()
	Motion.attach_popup.call_deferred(selection_menu)
	selection_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	selection_menu.visible = false
	
	
	var m_style := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	m_style.bg_color = Color(0.12, 0.14, 0.17, 0.95)
	m_style.corner_radius_bottom_left = 6
	m_style.corner_radius_bottom_right = 6
	m_style.corner_radius_top_left = 6
	m_style.corner_radius_top_right = 6
	m_style.content_margin_left = 6
	m_style.content_margin_right = 6
	m_style.content_margin_top = 4
	m_style.content_margin_bottom = 4
	selection_menu.add_theme_stylebox_override("panel", m_style)

	var m_hbox := HBoxContainer.new()
	var m_vbox := VBoxContainer.new()
	m_vbox.add_theme_constant_override("separation", 4)
	selection_menu.add_child(m_vbox)

	#var m_hbox := HBoxContainer.new()
	m_hbox.add_theme_constant_override("separation", 6)
	m_hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	m_vbox.add_child(m_hbox)

	# ... (keep b_top, b_bottom, b_drag_dup, b_del, b_rot added to m_hbox as before) ...

	# Size slider row (visible when non-hull strokes/lines/shapes are selected and placement includes POPUP)
	selection_size_row = HBoxContainer.new()
	selection_size_row.add_theme_constant_override("separation", 4)
	selection_size_row.visible = false
	m_vbox.add_child(selection_size_row)

	var l_sz := Label.new()
	l_sz.text = "Size"
	l_sz.custom_minimum_size = Vector2.ZERO
	selection_size_row.add_child(l_sz)

	selection_size_slider = FineSlider.new()
	selection_size_slider.focus_mode = Control.FOCUS_NONE
	selection_size_slider.min_value = 0.2
	selection_size_slider.max_value = 25.0
	selection_size_slider.step = 0.1
	selection_size_slider.value = 2.5
	selection_size_slider.custom_minimum_size = Vector2(148, 0)
	selection_size_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selection_size_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	selection_size_slider.drag_started.connect(func(): _sel_slider_dragging = true)
	selection_size_slider.drag_ended.connect(func(_vc: bool):
		_sel_slider_dragging = false
		_update_selection_menu()
	)
	selection_size_slider.value_changed.connect(func(v: float):
		if _syncing_sel_sliders:
			return
		_on_selection_size_slider_changed(v)
	)
	selection_size_row.add_child(UiIcons.make_slider_step_button(selection_size_slider, -1.0))
	selection_size_row.add_child(selection_size_slider)
	selection_size_row.add_child(UiIcons.make_slider_step_button(selection_size_slider, 1.0))

	lbl_selection_size = Label.new()
	lbl_selection_size.text = "2.5"
	lbl_selection_size.custom_minimum_size = Vector2(32, 0)
	lbl_selection_size.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	selection_size_row.add_child(lbl_selection_size)

	# Opacity slider row (visible ONLY when only highlights/hulls are selected and placement includes POPUP)
	selection_opacity_row = HBoxContainer.new()
	selection_opacity_row.add_theme_constant_override("separation", 4)
	selection_opacity_row.visible = false
	m_vbox.add_child(selection_opacity_row)

	var l_op := Label.new()
	l_op.text = "Opacity"
	l_op.custom_minimum_size = Vector2.ZERO
	selection_opacity_row.add_child(l_op)

	selection_opacity_slider = FineSlider.new()
	selection_opacity_slider.focus_mode = Control.FOCUS_NONE
	selection_opacity_slider.min_value = 0.05
	selection_opacity_slider.max_value = 1.0
	selection_opacity_slider.step = 0.01
	selection_opacity_slider.value = 0.48
	selection_opacity_slider.custom_minimum_size = Vector2(148, 0)
	selection_opacity_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selection_opacity_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	selection_opacity_slider.drag_started.connect(func(): _sel_slider_dragging = true)
	selection_opacity_slider.drag_ended.connect(func(_vc: bool):
		_sel_slider_dragging = false
		_update_selection_menu()
	)
	selection_opacity_slider.value_changed.connect(func(v: float):
		if _syncing_sel_sliders:
			return
		_on_selection_opacity_slider_changed(v)
	)
	selection_opacity_row.add_child(UiIcons.make_slider_step_button(selection_opacity_slider, -1.0))
	selection_opacity_row.add_child(selection_opacity_slider)
	selection_opacity_row.add_child(UiIcons.make_slider_step_button(selection_opacity_slider, 1.0))

	lbl_selection_opacity = Label.new()
	lbl_selection_opacity.text = "48%"
	lbl_selection_opacity.custom_minimum_size = Vector2(32, 0)
	lbl_selection_opacity.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	selection_opacity_row.add_child(lbl_selection_opacity)

	# Fill Opacity slider row (visible when any filled stroke/shape is selected)
	selection_fill_opacity_row = HBoxContainer.new()
	selection_fill_opacity_row.add_theme_constant_override("separation", 4)
	selection_fill_opacity_row.visible = false
	m_vbox.add_child(selection_fill_opacity_row)

	var l_fop := Label.new()
	l_fop.text = "Fill"
	l_fop.custom_minimum_size = Vector2.ZERO
	selection_fill_opacity_row.add_child(l_fop)

	selection_fill_opacity_slider = FineSlider.new()
	selection_fill_opacity_slider.focus_mode = Control.FOCUS_NONE
	selection_fill_opacity_slider.min_value = 0.05
	selection_fill_opacity_slider.max_value = 1.0
	selection_fill_opacity_slider.step = 0.05
	selection_fill_opacity_slider.value = 0.35
	selection_fill_opacity_slider.custom_minimum_size = Vector2(148, 0)
	selection_fill_opacity_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selection_fill_opacity_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	selection_fill_opacity_slider.drag_started.connect(func(): _sel_slider_dragging = true)
	selection_fill_opacity_slider.drag_ended.connect(func(_vc: bool):
		_sel_slider_dragging = false
		_update_selection_menu()
	)
	selection_fill_opacity_slider.value_changed.connect(func(v: float):
		if _syncing_sel_sliders:
			return
		lbl_selection_fill_opacity.text = "%d%%" % roundi(v * 100.0)
		_change_selected_fill_opacity(v)
	)
	selection_fill_opacity_row.add_child(UiIcons.make_slider_step_button(selection_fill_opacity_slider, -1.0))
	selection_fill_opacity_row.add_child(selection_fill_opacity_slider)
	selection_fill_opacity_row.add_child(UiIcons.make_slider_step_button(selection_fill_opacity_slider, 1.0))

	lbl_selection_fill_opacity = Label.new()
	lbl_selection_fill_opacity.text = "35%"
	lbl_selection_fill_opacity.custom_minimum_size = Vector2(32, 0)
	lbl_selection_fill_opacity.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	selection_fill_opacity_row.add_child(lbl_selection_fill_opacity)

	# Arrow head size & style rows (visible when an arrow is selected)
	selection_arrow_size_row = HBoxContainer.new()
	selection_arrow_size_row.add_theme_constant_override("separation", 4)
	selection_arrow_size_row.visible = false
	m_vbox.add_child(selection_arrow_size_row)

	var l_ah := Label.new()
	l_ah.text = "Head"
	l_ah.custom_minimum_size = Vector2.ZERO
	selection_arrow_size_row.add_child(l_ah)

	selection_arrow_size_slider = FineSlider.new()
	selection_arrow_size_slider.focus_mode = Control.FOCUS_NONE
	selection_arrow_size_slider.min_value = 0.4
	selection_arrow_size_slider.max_value = 2.5
	selection_arrow_size_slider.step = 0.1
	selection_arrow_size_slider.value = 1.0
	selection_arrow_size_slider.custom_minimum_size = Vector2(148, 0)
	selection_arrow_size_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selection_arrow_size_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	selection_arrow_size_slider.drag_started.connect(func(): _sel_slider_dragging = true)
	selection_arrow_size_slider.drag_ended.connect(func(_vc: bool):
		_sel_slider_dragging = false
		_update_selection_menu()
	)
	selection_arrow_size_slider.value_changed.connect(func(v: float):
		if _syncing_sel_sliders:
			return
		lbl_selection_arrow_size.text = "%.1fx" % v
		_change_selected_arrows_head(v, -1)
	)
	selection_arrow_size_row.add_child(UiIcons.make_slider_step_button(selection_arrow_size_slider, -1.0))
	selection_arrow_size_row.add_child(selection_arrow_size_slider)
	selection_arrow_size_row.add_child(UiIcons.make_slider_step_button(selection_arrow_size_slider, 1.0))

	lbl_selection_arrow_size = Label.new()
	lbl_selection_arrow_size.text = "1.0x"
	lbl_selection_arrow_size.custom_minimum_size = Vector2(32, 0)
	lbl_selection_arrow_size.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	selection_arrow_size_row.add_child(lbl_selection_arrow_size)

	selection_arrow_style_row = HBoxContainer.new()
	Tuning.btn_row(selection_arrow_style_row)
	selection_arrow_style_row.visible = false
	m_vbox.add_child(selection_arrow_style_row)

	var l_ahs := Label.new()
	l_ahs.text = "Style"
	l_ahs.custom_minimum_size = Vector2.ZERO
	selection_arrow_style_row.add_child(l_ahs)

	selection_arrow_style_buttons.clear()
	for st_id in ARROW_STYLE_ORDER:
		var ab := Button.new()
		UiIcons.apply_button_icon(ab, str(ARROW_STYLE_ICONS[st_id]), 18.0)
		ab.tooltip_text = str(ARROW_STYLE_TOOLTIPS[st_id])
		ab.focus_mode = Control.FOCUS_NONE
		ab.custom_minimum_size = Vector2(32, 28)
		var sid: int = st_id
		ab.pressed.connect(func():
			_change_selected_arrows_head(-1.0, sid)
			_update_selection_menu()
		)
		selection_arrow_style_row.add_child(ab)
		selection_arrow_style_buttons.append(ab)

	btn_arrow_both = _menu_btn("shape_arrow_both", "Head at Both Ends", func():
		_change_selected_arrows_head(-1.0, -1, 0 if _get_selected_arrow_head_style() >= 4 else 1)
		_update_selection_menu()
	)
	btn_arrow_bent = _menu_btn("shape_arrow_bent", "Curved", func():
		_change_selected_arrows_head(-1.0, -1, -1, 0 if _arrow_is_bent() else 1)
		_update_selection_menu()
	)
	for ab: Button in [btn_arrow_both, btn_arrow_bent]:
		ab.custom_minimum_size = Vector2(32, 28)
		selection_arrow_style_row.add_child(ab)

	# Corner radius slider row (visible when Rectangle, Triangle, or Highlight Rectangle is selected)
	selection_corner_radius_row = HBoxContainer.new()
	selection_corner_radius_row.add_theme_constant_override("separation", 4)
	selection_corner_radius_row.visible = false
	m_vbox.add_child(selection_corner_radius_row)

	var l_scr := Label.new()
	l_scr.text = "Corners"
	l_scr.custom_minimum_size = Vector2.ZERO
	selection_corner_radius_row.add_child(l_scr)

	selection_corner_radius_slider = FineSlider.new()
	selection_corner_radius_slider.focus_mode = Control.FOCUS_NONE
	selection_corner_radius_slider.min_value = 0.0
	selection_corner_radius_slider.max_value = 48.0
	selection_corner_radius_slider.step = 1.0
	selection_corner_radius_slider.value = 0.0
	selection_corner_radius_slider.custom_minimum_size = Vector2(148, 0)
	selection_corner_radius_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selection_corner_radius_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	selection_corner_radius_slider.drag_started.connect(func(): _sel_slider_dragging = true)
	selection_corner_radius_slider.drag_ended.connect(func(_vc: bool):
		_sel_slider_dragging = false
		_update_selection_menu()
	)
	selection_corner_radius_slider.value_changed.connect(func(v: float):
		if _syncing_sel_sliders:
			return
		lbl_selection_corner_radius.text = "%d" % roundi(v)
		_change_selected_corner_radius(v)
	)
	selection_corner_radius_row.add_child(UiIcons.make_slider_step_button(selection_corner_radius_slider, -1.0))
	selection_corner_radius_row.add_child(selection_corner_radius_slider)
	selection_corner_radius_row.add_child(UiIcons.make_slider_step_button(selection_corner_radius_slider, 1.0))

	lbl_selection_corner_radius = Label.new()
	lbl_selection_corner_radius.text = "0"
	lbl_selection_corner_radius.custom_minimum_size = Vector2(32, 0)
	lbl_selection_corner_radius.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	selection_corner_radius_row.add_child(lbl_selection_corner_radius)

	# Coordinate system controls (visible when a Coordinate System shape is selected)
	selection_coords_box = VBoxContainer.new()
	selection_coords_box.add_theme_constant_override("separation", 4)
	selection_coords_box.visible = false
	m_vbox.add_child(selection_coords_box)

	var cm_row := HBoxContainer.new()
	cm_row.add_theme_constant_override("separation", 4)
	selection_coords_box.add_child(cm_row)
	var l_cm := Label.new()
	l_cm.text = "Axes"
	l_cm.custom_minimum_size = Vector2(44, 0)
	cm_row.add_child(l_cm)
	selection_coord_mode_buttons.clear()
	for ci in range(4):
		var cb := Button.new()
		UiIcons.apply_button_icon(cb, COORD_MODE_ICONS[ci], 16.0)
		cb.tooltip_text = COORD_MODE_TOOLTIPS[ci]
		cb.focus_mode = Control.FOCUS_NONE
		cb.custom_minimum_size = Vector2(30, 26)
		var mode_i: int = ci
		cb.pressed.connect(func():
			_change_selected_coords({"axes_mode": mode_i})
			_update_selection_menu()
		)
		cm_row.add_child(cb)
		selection_coord_mode_buttons.append(cb)

	selection_grid_box = VBoxContainer.new()
	selection_grid_box.add_theme_constant_override("separation", 4)
	selection_grid_box.visible = false
	m_vbox.add_child(selection_grid_box)

	var gr_row := HBoxContainer.new()
	gr_row.add_theme_constant_override("separation", 6)
	selection_grid_box.add_child(gr_row)
	var l_gr := Label.new()
	l_gr.text = "Rows"
	l_gr.custom_minimum_size = Vector2(44, 0)
	gr_row.add_child(l_gr)
	slider_sel_grid_rows = FineSlider.new()
	slider_sel_grid_rows.min_value = 1
	slider_sel_grid_rows.max_value = 24
	slider_sel_grid_rows.step = 1
	slider_sel_grid_rows.value = 4
	slider_sel_grid_rows.custom_minimum_size = Vector2(110, 0)
	slider_sel_grid_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider_sel_grid_rows.focus_mode = Control.FOCUS_NONE
	slider_sel_grid_rows.value_changed.connect(func(v: float):
		if _syncing_sel_sliders:
			return
		var rv := clampi(roundi(v), 1, 24)
		lbl_sel_grid_rows.text = str(rv)
		_change_selected_grid(rv, -1)
	)
	gr_row.add_child(UiIcons.make_slider_step_button(slider_sel_grid_rows, -1.0))
	gr_row.add_child(slider_sel_grid_rows)
	gr_row.add_child(UiIcons.make_slider_step_button(slider_sel_grid_rows, 1.0))
	lbl_sel_grid_rows = Label.new()
	lbl_sel_grid_rows.text = "4"
	lbl_sel_grid_rows.custom_minimum_size = Vector2(26, 0)
	gr_row.add_child(lbl_sel_grid_rows)

	var gc_row := HBoxContainer.new()
	gc_row.add_theme_constant_override("separation", 6)
	selection_grid_box.add_child(gc_row)
	var l_gc := Label.new()
	l_gc.text = "Cols"
	l_gc.custom_minimum_size = Vector2(44, 0)
	gc_row.add_child(l_gc)
	slider_sel_grid_cols = FineSlider.new()
	slider_sel_grid_cols.min_value = 1
	slider_sel_grid_cols.max_value = 24
	slider_sel_grid_cols.step = 1
	slider_sel_grid_cols.value = 4
	slider_sel_grid_cols.custom_minimum_size = Vector2(110, 0)
	slider_sel_grid_cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider_sel_grid_cols.focus_mode = Control.FOCUS_NONE
	slider_sel_grid_cols.value_changed.connect(func(v: float):
		if _syncing_sel_sliders:
			return
		var cv := clampi(roundi(v), 1, 24)
		lbl_sel_grid_cols.text = str(cv)
		_change_selected_grid(-1, cv)
	)
	gc_row.add_child(UiIcons.make_slider_step_button(slider_sel_grid_cols, -1.0))
	gc_row.add_child(slider_sel_grid_cols)
	gc_row.add_child(UiIcons.make_slider_step_button(slider_sel_grid_cols, 1.0))
	lbl_sel_grid_cols = Label.new()
	lbl_sel_grid_cols.text = "4"
	lbl_sel_grid_cols.custom_minimum_size = Vector2(26, 0)
	gc_row.add_child(lbl_sel_grid_cols)

	var ca_row := HBoxContainer.new()
	Tuning.btn_row(ca_row)
	selection_coords_box.add_child(ca_row)
	var l_ca := Label.new()
	l_ca.text = "Arrows"
	l_ca.custom_minimum_size = Vector2(44, 0)
	ca_row.add_child(l_ca)
	selection_coord_arrow_buttons.clear()
	var ca_labels := ["None", "+", "±"]
	for ai in range(3):
		var ab := Button.new()
		ab.text = ca_labels[ai]
		ab.focus_mode = Control.FOCUS_NONE
		ab.custom_minimum_size = Vector2(38, 24)
		var arr_i: int = ai
		ab.pressed.connect(func():
			_change_selected_coords({"arrows": arr_i})
			_update_selection_menu()
		)
		ca_row.add_child(ab)
		selection_coord_arrow_buttons.append(ab)

	var ct_row := HBoxContainer.new()
	ct_row.add_theme_constant_override("separation", 8)
	selection_coords_box.add_child(ct_row)
	chk_sel_coord_ticks = FineToggle.new()
	chk_sel_coord_ticks.text = "Ticks"
	chk_sel_coord_ticks.focus_mode = Control.FOCUS_NONE
	chk_sel_coord_ticks.toggled.connect(func(on: bool):
		if _syncing_sel_sliders:
			return
		_change_selected_coords({"ticks": on})
		_update_selection_menu()
	)
	ct_row.add_child(chk_sel_coord_ticks)

	chk_sel_coord_grid = FineToggle.new()
	chk_sel_coord_grid.text = "Grid"
	chk_sel_coord_grid.focus_mode = Control.FOCUS_NONE
	chk_sel_coord_grid.toggled.connect(func(on: bool):
		if _syncing_sel_sliders:
			return
		_change_selected_coords({"grid": on})
		_update_selection_menu()
	)
	ct_row.add_child(chk_sel_coord_grid)

	var cs_row := HBoxContainer.new()
	Tuning.btn_row(cs_row)
	selection_coords_box.add_child(cs_row)
	selection_coord_step_row = cs_row
	var l_cs := Label.new()
	l_cs.text = "Step"
	l_cs.custom_minimum_size = Vector2.ZERO
	cs_row.add_child(l_cs)
	slider_sel_coord_step = FineSlider.new()
	slider_sel_coord_step.focus_mode = Control.FOCUS_NONE
	slider_sel_coord_step.min_value = 12.0
	slider_sel_coord_step.max_value = 120.0
	slider_sel_coord_step.step = 2.0
	slider_sel_coord_step.value = 32.0
	slider_sel_coord_step.custom_minimum_size = Vector2(140, 0)
	slider_sel_coord_step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider_sel_coord_step.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider_sel_coord_step.drag_started.connect(func(): _sel_slider_dragging = true)
	slider_sel_coord_step.drag_ended.connect(func(_vc: bool):
		_sel_slider_dragging = false
		_update_selection_menu()
	)
	slider_sel_coord_step.value_changed.connect(func(v: float):
		if _syncing_sel_sliders:
			return
		lbl_sel_coord_step.text = "%d" % roundi(v)
		_change_selected_coords({"tick_step": v})
	)
	cs_row.add_child(UiIcons.make_slider_step_button(slider_sel_coord_step, -1.0))
	cs_row.add_child(slider_sel_coord_step)
	cs_row.add_child(UiIcons.make_slider_step_button(slider_sel_coord_step, 1.0))
	lbl_sel_coord_step = Label.new()
	lbl_sel_coord_step.text = "32"
	lbl_sel_coord_step.custom_minimum_size = Vector2(32, 0)
	lbl_sel_coord_step.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	cs_row.add_child(lbl_sel_coord_step)
	
	#m_hbox.add_theme_constant_override("separation", 6)
	#selection_menu.add_child(m_hbox)

	var b_top := Button.new()
	UiIcons.apply_button_icon(b_top, "bring_front", 18.0)
	b_top.custom_minimum_size = MENU_BTN
	b_top.focus_mode = Control.FOCUS_NONE
	b_top.tooltip_text = "Bring to Front"
	b_top.pressed.connect(bring_selection_to_top)
	m_hbox.add_child(b_top)

	var b_bottom := Button.new()
	UiIcons.apply_button_icon(b_bottom, "send_back", 18.0)
	b_bottom.custom_minimum_size = MENU_BTN
	b_bottom.focus_mode = Control.FOCUS_NONE
	b_bottom.tooltip_text = "Send to Back"
	b_bottom.pressed.connect(send_selection_to_bottom)
	m_hbox.add_child(b_bottom)

	var b_drag_dup := Button.new()
	UiIcons.apply_button_icon(b_drag_dup, "drag_duplicate", 18.0)
	b_drag_dup.custom_minimum_size = MENU_BTN
	b_drag_dup.focus_mode = Control.FOCUS_NONE
	b_drag_dup.tooltip_text = "Drag to Duplicate"
	b_drag_dup.gui_input.connect(_on_drag_dup_button_input.bind(b_drag_dup))
	m_hbox.add_child(b_drag_dup)
	
	var b_del := Button.new()
	UiIcons.apply_button_icon(b_del, "trash", 18.0)
	b_del.custom_minimum_size = MENU_BTN
	b_del.focus_mode = Control.FOCUS_NONE
	b_del.tooltip_text = "Delete"
	b_del.gui_input.connect(_on_del_button_input.bind(b_del))
	Sure.red(b_del)
	m_hbox.add_child(b_del)
	
	var b_sel_copy := Button.new()
	UiIcons.apply_button_icon(b_sel_copy, "copy", 18.0)
	b_sel_copy.custom_minimum_size = MENU_BTN
	b_sel_copy.focus_mode = Control.FOCUS_NONE
	b_sel_copy.tooltip_text = "Copy (Ctrl+C)"
	b_sel_copy.pressed.connect(copy_selection)
	m_hbox.add_child(b_sel_copy)

	btn_edit_text = Button.new()
	UiIcons.apply_button_icon(btn_edit_text, "pen", 18.0)
	btn_edit_text.custom_minimum_size = MENU_BTN
	btn_edit_text.focus_mode = Control.FOCUS_NONE
	btn_edit_text.tooltip_text = "Edit Text (Double-click)"
	btn_edit_text.visible = false
	btn_edit_text.pressed.connect(func():
		if selected_texts.size() == 1:
			_begin_edit_text(selected_texts[0])
	)
	m_hbox.add_child(btn_edit_text)

	btn_sel_dashed = Button.new()
	UiIcons.apply_button_icon(btn_sel_dashed, "dashed", 18.0)
	btn_sel_dashed.custom_minimum_size = MENU_BTN
	btn_sel_dashed.focus_mode = Control.FOCUS_NONE
	btn_sel_dashed.tooltip_text = "Dashed"
	btn_sel_dashed.visible = false
	btn_sel_dashed.pressed.connect(toggle_selected_dashed)
	m_hbox.add_child(btn_sel_dashed)

	btn_sel_pdf_dual = Button.new()
	UiIcons.apply_button_icon(btn_sel_pdf_dual, "book_open", 16.0, "Dual Page")
	btn_sel_pdf_dual.focus_mode = Control.FOCUS_NONE
	btn_sel_pdf_dual.tooltip_text = "Two-Page View"
	btn_sel_pdf_dual.visible = false
	btn_sel_pdf_dual.pressed.connect(func():
		set_pdf_dual_page(not pdf_dual_page, true)
		tool_changed.emit()
	)
	m_hbox.add_child(btn_sel_pdf_dual)

	btn_sel_whole_pdf = Button.new()
	UiIcons.apply_button_icon(btn_sel_whole_pdf, "select_all_pages", 16.0, "Select PDF")
	btn_sel_whole_pdf.focus_mode = Control.FOCUS_NONE
	btn_sel_whole_pdf.tooltip_text = "Select Whole PDF"
	btn_sel_whole_pdf.visible = false
	btn_sel_whole_pdf.pressed.connect(select_whole_pdf_for_selection)
	m_hbox.add_child(btn_sel_whole_pdf)

	btn_sel_lock_pdf = Button.new()
	UiIcons.apply_button_icon(btn_sel_lock_pdf, "lock", 16.0, "Lock PDF")
	btn_sel_lock_pdf.focus_mode = Control.FOCUS_NONE
	btn_sel_lock_pdf.tooltip_text = "Lock PDFs (unlock in Settings)"
	btn_sel_lock_pdf.visible = false
	btn_sel_lock_pdf.pressed.connect(func(): set_pdf_locked(true))
	m_hbox.add_child(btn_sel_lock_pdf)

	btn_sel_lock_img = Button.new()
	btn_sel_lock_img.custom_minimum_size = MENU_BTN
	UiIcons.apply_button_icon(btn_sel_lock_img, "lock", 18.0)
	btn_sel_lock_img.focus_mode = Control.FOCUS_NONE
	btn_sel_lock_img.tooltip_text = "Lock Images"
	btn_sel_lock_img.visible = false
	btn_sel_lock_img.pressed.connect(func(): set_images_locked(not images_locked))
	m_hbox.add_child(btn_sel_lock_img)

	btn_sel_crop = Button.new()
	btn_sel_crop.custom_minimum_size = MENU_BTN
	UiIcons.apply_button_icon(btn_sel_crop, "crop", 18.0)
	btn_sel_crop.focus_mode = Control.FOCUS_NONE
	btn_sel_crop.tooltip_text = "Crop"
	btn_sel_crop.visible = false
	btn_sel_crop.pressed.connect(crop_selected_image)
	m_hbox.add_child(btn_sel_crop)

	btn_sel_text = Button.new()
	btn_sel_text.custom_minimum_size = MENU_BTN
	UiIcons.apply_button_icon(btn_sel_text, "text", 18.0)
	btn_sel_text.focus_mode = Control.FOCUS_NONE
	btn_sel_text.tooltip_text = "Handwriting to Text"
	btn_sel_text.visible = false
	btn_sel_text.pressed.connect(handwriting_to_text)
	m_hbox.add_child(btn_sel_text)
	btn_sel_look = Button.new()
	btn_sel_look.custom_minimum_size = MENU_BTN
	UiIcons.apply_button_icon(btn_sel_look, "moon", 18.0)
	btn_sel_look.focus_mode = Control.FOCUS_NONE
	btn_sel_look.tooltip_text = "Dark Colors"
	btn_sel_look.visible = false
	btn_sel_look.pressed.connect(toggle_dark_look)
	m_hbox.add_child(btn_sel_look)

	btn_sel_arrange_grid = Button.new()
	UiIcons.apply_button_icon(btn_sel_arrange_grid, "layout_grid", 16.0, "Grid")
	btn_sel_arrange_grid.focus_mode = Control.FOCUS_NONE
	btn_sel_arrange_grid.tooltip_text = "Arrange in Grid"
	btn_sel_arrange_grid.visible = false
	btn_sel_arrange_grid.pressed.connect(arrange_selected_images_in_grid)
	m_hbox.add_child(btn_sel_arrange_grid)

	btn_sel_add_outline = Button.new()
	btn_sel_add_outline.custom_minimum_size = MENU_BTN
	UiIcons.apply_button_icon(btn_sel_add_outline, "outline", 18.0)
	btn_sel_add_outline.focus_mode = Control.FOCUS_NONE
	btn_sel_add_outline.tooltip_text = "Add to Outline"
	btn_sel_add_outline.pressed.connect(func():
		add_selection_to_custom_outline(0)
	)
	m_hbox.add_child(btn_sel_add_outline)

	var btn_sel_cut := Button.new()
	UiIcons.apply_button_icon(btn_sel_cut, "scissors", 18.0)
	btn_sel_cut.custom_minimum_size = MENU_BTN
	btn_sel_cut.focus_mode = Control.FOCUS_NONE
	btn_sel_cut.tooltip_text = "Cut (Ctrl+X)"
	btn_sel_cut.pressed.connect(cut_selection)

	var btn_sel_dup := Button.new()
	UiIcons.apply_button_icon(btn_sel_dup, "drag_duplicate", 18.0)
	btn_sel_dup.custom_minimum_size = MENU_BTN
	btn_sel_dup.focus_mode = Control.FOCUS_NONE
	btn_sel_dup.tooltip_text = "Duplicate (Ctrl+D)"
	btn_sel_dup.pressed.connect(duplicate_selection)

	var btn_sel_rot90 := Button.new()
	UiIcons.apply_button_icon(btn_sel_rot90, "rotate_cw", 18.0)
	btn_sel_rot90.custom_minimum_size = MENU_BTN
	btn_sel_rot90.focus_mode = Control.FOCUS_NONE
	btn_sel_rot90.tooltip_text = "Rotate 90° (Ctrl+R)"
	btn_sel_rot90.pressed.connect(func(): rotate_selection_90(true))

	var btn_sel_rot_ccw := Button.new()
	UiIcons.apply_button_icon(btn_sel_rot_ccw, "rotate_ccw", 18.0)
	btn_sel_rot_ccw.custom_minimum_size = MENU_BTN
	btn_sel_rot_ccw.focus_mode = Control.FOCUS_NONE
	btn_sel_rot_ccw.tooltip_text = "Rotate -90°"
	btn_sel_rot_ccw.pressed.connect(func(): rotate_selection_90(false))

	var btn_sel_flip_h := Button.new()
	UiIcons.apply_button_icon(btn_sel_flip_h, "flip_horizontal", 18.0)
	btn_sel_flip_h.custom_minimum_size = MENU_BTN
	btn_sel_flip_h.focus_mode = Control.FOCUS_NONE
	btn_sel_flip_h.tooltip_text = "Flip Horizontal"
	btn_sel_flip_h.pressed.connect(func(): flip_selection(true))

	var btn_sel_flip_v := Button.new()
	UiIcons.apply_button_icon(btn_sel_flip_v, "flip_vertical", 18.0)
	btn_sel_flip_v.custom_minimum_size = MENU_BTN
	btn_sel_flip_v.focus_mode = Control.FOCUS_NONE
	btn_sel_flip_v.tooltip_text = "Flip Vertical"
	btn_sel_flip_v.pressed.connect(func(): flip_selection(false))

	var btn_sel_step_up := Button.new()
	UiIcons.apply_button_icon(btn_sel_step_up, "bring_forward", 18.0)
	btn_sel_step_up.custom_minimum_size = MENU_BTN
	btn_sel_step_up.focus_mode = Control.FOCUS_NONE
	btn_sel_step_up.tooltip_text = "Bring Forward"
	btn_sel_step_up.pressed.connect(func(): step_selection_order(true))

	var btn_sel_step_down := Button.new()
	UiIcons.apply_button_icon(btn_sel_step_down, "send_backward", 18.0)
	btn_sel_step_down.custom_minimum_size = MENU_BTN
	btn_sel_step_down.focus_mode = Control.FOCUS_NONE
	btn_sel_step_down.tooltip_text = "Send Backward"
	btn_sel_step_down.pressed.connect(func(): step_selection_order(false))

	var sel_col_info := _create_color_swatch_button(MENU_BTN, 18.0, "Change Color")
	btn_sel_color = sel_col_info["btn"]
	_sel_color_swatch_style = sel_col_info["style"]
	btn_sel_color.pressed.connect(func(): _toggle_sel_color_popup("selection", btn_sel_color))

	btn_sel_fill = Button.new()
	UiIcons.apply_button_icon(btn_sel_fill, "fill_bucket", 18.0)
	btn_sel_fill.custom_minimum_size = MENU_BTN
	btn_sel_fill.focus_mode = Control.FOCUS_NONE
	btn_sel_fill.tooltip_text = "Toggle Fill"
	btn_sel_fill.pressed.connect(toggle_selected_fill)

	btn_sel_same_color = Button.new()
	UiIcons.apply_button_icon(btn_sel_same_color, "select_similar", 18.0)
	btn_sel_same_color.custom_minimum_size = MENU_BTN
	btn_sel_same_color.focus_mode = Control.FOCUS_NONE
	btn_sel_same_color.tooltip_text = "Select Same Color"
	btn_sel_same_color.pressed.connect(select_same_color_as_selection)

	btn_sel_align_h = Button.new()
	UiIcons.apply_button_icon(btn_sel_align_h, "align_horizontal", 18.0)
	btn_sel_align_h.custom_minimum_size = MENU_BTN
	btn_sel_align_h.focus_mode = Control.FOCUS_NONE
	btn_sel_align_h.tooltip_text = "Align Horizontally"
	btn_sel_align_h.pressed.connect(func(): align_selection(true))

	btn_sel_align_v = Button.new()
	UiIcons.apply_button_icon(btn_sel_align_v, "align_vertical", 18.0)
	btn_sel_align_v.custom_minimum_size = MENU_BTN
	btn_sel_align_v.focus_mode = Control.FOCUS_NONE
	btn_sel_align_v.tooltip_text = "Align Vertically"
	btn_sel_align_v.pressed.connect(func(): align_selection(false))

	btn_sel_reset_rot = Button.new()
	UiIcons.apply_button_icon(btn_sel_reset_rot, "reset_rotation", 18.0)
	btn_sel_reset_rot.custom_minimum_size = MENU_BTN
	btn_sel_reset_rot.focus_mode = Control.FOCUS_NONE
	btn_sel_reset_rot.tooltip_text = "Straighten"
	btn_sel_reset_rot.pressed.connect(reset_selection_rotation)

	var btn_sel_save_stamp := Button.new()
	btn_sel_save_stamp.custom_minimum_size = MENU_BTN
	UiIcons.apply_button_icon(btn_sel_save_stamp, "sticker", 18.0)
	btn_sel_save_stamp.focus_mode = Control.FOCUS_NONE
	btn_sel_save_stamp.tooltip_text = "Save as Sticker"
	btn_sel_save_stamp.pressed.connect(func(): save_sticker_requested.emit())

	btn_sel_use_brush = Button.new()
	btn_sel_use_brush.custom_minimum_size = MENU_BTN
	UiIcons.apply_button_icon(btn_sel_use_brush, "pen", 18.0)
	btn_sel_use_brush.focus_mode = Control.FOCUS_NONE
	btn_sel_use_brush.tooltip_text = "Use as Brush"
	btn_sel_use_brush.pressed.connect(func(): brush_shape_requested.emit())

	btn_sel_group = Button.new()
	btn_sel_group.custom_minimum_size = MENU_BTN
	UiIcons.apply_button_icon(btn_sel_group, "group", 18.0)
	btn_sel_group.focus_mode = Control.FOCUS_NONE
	btn_sel_group.tooltip_text = "Group"
	btn_sel_group.visible = false
	btn_sel_group.pressed.connect(group_or_ungroup_selection)

	btn_sel_to_formula = Button.new()
	btn_sel_to_formula.custom_minimum_size = MENU_BTN
	UiIcons.apply_button_icon(btn_sel_to_formula, "file_text", 18.0)
	btn_sel_to_formula.focus_mode = Control.FOCUS_NONE
	btn_sel_to_formula.tooltip_text = "Add to Formula Sheet"
	btn_sel_to_formula.pressed.connect(func():
		var bundle := export_selection_bundle()
		if not bundle.is_empty():
			send_to_formula_sheet_requested.emit(bundle)
	)

	btn_sel_add_more = _menu_btn("select_add", "Add to Selection", func():
		selection_add = not selection_add
		tool_changed.emit()
		_update_selection_menu()
	)
	_sel_action_hbox = m_hbox
	_sel_btn_map = {
		"bring_front": b_top,
		"send_back": b_bottom,
		"bring_forward": btn_sel_step_up,
		"send_backward": btn_sel_step_down,
		"drag_duplicate": b_drag_dup,
		"duplicate": btn_sel_dup,
		"copy": b_sel_copy,
		"cut": btn_sel_cut,
		"delete": b_del,
		"color": btn_sel_color,
		"fill": btn_sel_fill,
		"rotate_90": btn_sel_rot90,
		"rotate_ccw": btn_sel_rot_ccw,
		"reset_rotation": btn_sel_reset_rot,
		"flip_h": btn_sel_flip_h,
		"flip_v": btn_sel_flip_v,
		"align_h": btn_sel_align_h,
		"align_v": btn_sel_align_v,
		"select_same_color": btn_sel_same_color,
		"edit_text": btn_edit_text,
		"dashed": btn_sel_dashed,
		"pdf_dual": btn_sel_pdf_dual,
		"whole_pdf": btn_sel_whole_pdf,
		"lock_pdf": btn_sel_lock_pdf,
		"lock_img": btn_sel_lock_img,
		"crop": btn_sel_crop,
		"look": btn_sel_look,
		"to_text": btn_sel_text,
		"arrange_grid": btn_sel_arrange_grid,
		"group": btn_sel_group,
		"add_outline": btn_sel_add_outline,
		"save_stamp": btn_sel_save_stamp,
		"use_brush": btn_sel_use_brush,
		"to_formula": btn_sel_to_formula,
		"share": _menu_btn("share", "Share as Picture", func(): share_requested.emit("selection", Rect2())),
		"add_more": btn_sel_add_more
	}

	# Inline WYSIWYG rich text editor for Text Tool
	text_editor = RichNoteTextEditor.new()
	text_editor.visible = false
	text_editor.content_changed.connect(_on_text_editor_changed)
	text_editor.selection_changed.connect(_on_text_editor_selection_changed)
	text_editor.commit_requested.connect(_commit_text_edit)
	text_editor.wants_note.connect(note_wanted.emit)
	text_editor.note_link.connect(func(url: String) -> void:
		_commit_text_edit()
		note_link_followed.emit(url, false)
	)
	_sync_text_editor_theme()
	_turner.add_child(text_editor)

	# Floating formatting popup while editing text (Bold, Italic, Underline, Strike, Size)
	text_format_menu = PanelContainer.new()
	Motion.attach_popup.call_deferred(text_format_menu)
	text_format_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	text_format_menu.visible = false
	text_format_menu.add_theme_stylebox_override("panel", m_style.duplicate())

	var tf_vbox := VBoxContainer.new()
	tf_vbox.add_theme_constant_override("separation", 4)
	text_format_menu.add_child(tf_vbox)

	var tf_btns := HBoxContainer.new()
	Tuning.btn_row(tf_btns)
	tf_btns.alignment = BoxContainer.ALIGNMENT_BEGIN
	tf_vbox.add_child(tf_btns)

	btn_fmt_bold = Button.new()
	UiIcons.apply_button_icon(btn_fmt_bold, "bold", 16.0)
	btn_fmt_bold.focus_mode = Control.FOCUS_NONE
	btn_fmt_bold.tooltip_text = "Bold (Ctrl+B)"
	btn_fmt_bold.custom_minimum_size = Vector2(30, 28)
	btn_fmt_bold.pressed.connect(func():
		if _is_editing_text():
			text_editor.toggle_format("bold")
			text_editor.grab_focus()
	)
	tf_btns.add_child(btn_fmt_bold)

	btn_fmt_italic = Button.new()
	UiIcons.apply_button_icon(btn_fmt_italic, "italic", 16.0)
	btn_fmt_italic.focus_mode = Control.FOCUS_NONE
	btn_fmt_italic.tooltip_text = "Italic (Ctrl+I)"
	btn_fmt_italic.custom_minimum_size = Vector2(30, 28)
	btn_fmt_italic.pressed.connect(func():
		if _is_editing_text():
			text_editor.toggle_format("italic")
			text_editor.grab_focus()
	)
	tf_btns.add_child(btn_fmt_italic)

	btn_fmt_underline = Button.new()
	UiIcons.apply_button_icon(btn_fmt_underline, "underline", 16.0)
	btn_fmt_underline.focus_mode = Control.FOCUS_NONE
	btn_fmt_underline.tooltip_text = "Underline (Ctrl+U)"
	btn_fmt_underline.custom_minimum_size = Vector2(30, 28)
	btn_fmt_underline.pressed.connect(func():
		if _is_editing_text():
			text_editor.toggle_format("underline")
			text_editor.grab_focus()
	)
	tf_btns.add_child(btn_fmt_underline)

	btn_fmt_strike = Button.new()
	UiIcons.apply_button_icon(btn_fmt_strike, "strikethrough", 16.0)
	btn_fmt_strike.focus_mode = Control.FOCUS_NONE
	btn_fmt_strike.tooltip_text = "Strikethrough"
	btn_fmt_strike.custom_minimum_size = Vector2(30, 28)
	btn_fmt_strike.pressed.connect(func():
		if _is_editing_text():
			text_editor.toggle_format("strike")
			text_editor.grab_focus()
	)
	tf_btns.add_child(btn_fmt_strike)

	btn_tf_formula = Button.new()
	UiIcons.apply_button_icon(btn_tf_formula, "formula", 16.0)
	btn_tf_formula.focus_mode = Control.FOCUS_NONE
	btn_tf_formula.tooltip_text = "Formula in LaTeX. Edits the one at the cursor"
	btn_tf_formula.custom_minimum_size = Vector2(30, 28)
	btn_tf_formula.pressed.connect(func():
		if _is_editing_text():
			text_editor.edit_formula()
			text_editor.grab_focus()
	)

	btn_tf_markdown = Button.new()
	UiIcons.apply_button_icon(btn_tf_markdown, "markdown", 16.0)
	btn_tf_markdown.focus_mode = Control.FOCUS_NONE
	btn_tf_markdown.tooltip_text = "Show Markdown"
	btn_tf_markdown.custom_minimum_size = Vector2(30, 28)
	btn_tf_markdown.pressed.connect(func():
		if _is_editing_text():
			text_editor.toggle_source()
			text_editor.grab_focus()
	)

	var tf_size_row := HBoxContainer.new()
	tf_size_row.add_theme_constant_override("separation", 6)
	tf_vbox.add_child(tf_size_row)

	var btn_tf_copy := Button.new()
	UiIcons.apply_button_icon(btn_tf_copy, "copy", 16.0)
	btn_tf_copy.focus_mode = Control.FOCUS_NONE
	btn_tf_copy.tooltip_text = "Copy Text"
	btn_tf_copy.custom_minimum_size = Vector2(30, 28)
	btn_tf_copy.pressed.connect(func():
		if _is_editing_text():
			text_editor.copy_text(0, editing_text.text.length())
			text_editor.grab_focus()
	)

	var btn_tf_cut := Button.new()
	UiIcons.apply_button_icon(btn_tf_cut, "scissors", 16.0)
	btn_tf_cut.focus_mode = Control.FOCUS_NONE
	btn_tf_cut.tooltip_text = "Cut Text Box"
	btn_tf_cut.custom_minimum_size = Vector2(30, 28)
	btn_tf_cut.pressed.connect(func():
		if _is_editing_text():
			var t_ref := editing_text
			_commit_text_edit()
			selected_texts = [t_ref]
			selected_texts_map = {t_ref: true}
			cut_selection()
	)

	var btn_tf_del := Button.new()
	UiIcons.apply_button_icon(btn_tf_del, "trash", 16.0)
	btn_tf_del.focus_mode = Control.FOCUS_NONE
	btn_tf_del.tooltip_text = "Delete Text Box"
	btn_tf_del.custom_minimum_size = Vector2(30, 28)
	Sure.guard(btn_tf_del, func():
		if _is_editing_text():
			var t_ref := editing_text
			_commit_text_edit()
			selected_texts = [t_ref]
			selected_texts_map = {t_ref: true}
			_delete_selection()
	)

	var tf_col_info := _create_color_swatch_button(Vector2(30, 28), 16.0, "Text Color")
	btn_tf_color = tf_col_info["btn"]
	_tf_color_swatch_style = tf_col_info["style"]
	btn_tf_color.pressed.connect(func(): _toggle_sel_color_popup("text", btn_tf_color))

	btn_tf_font = Button.new()
	UiIcons.apply_button_icon(btn_tf_font, "font_family", 16.0)
	btn_tf_font.focus_mode = Control.FOCUS_NONE
	btn_tf_font.tooltip_text = "Font"
	btn_tf_font.custom_minimum_size = Vector2(30, 28)
	btn_tf_font.pressed.connect(func(): _toggle_tf_font_popup(btn_tf_font))

	var btn_tf_clear_fmt := Button.new()
	UiIcons.apply_button_icon(btn_tf_clear_fmt, "clear_format", 16.0)
	btn_tf_clear_fmt.focus_mode = Control.FOCUS_NONE
	btn_tf_clear_fmt.tooltip_text = "Clear Formatting"
	btn_tf_clear_fmt.custom_minimum_size = Vector2(30, 28)
	btn_tf_clear_fmt.pressed.connect(func():
		if _is_editing_text():
			text_editor.clear_formatting()
			text_editor.grab_focus()
	)

	var btn_tf_sel_all := Button.new()
	UiIcons.apply_button_icon(btn_tf_sel_all, "select_all", 16.0)
	btn_tf_sel_all.focus_mode = Control.FOCUS_NONE
	btn_tf_sel_all.tooltip_text = "Select All (Ctrl+A)"
	btn_tf_sel_all.custom_minimum_size = Vector2(30, 28)
	btn_tf_sel_all.pressed.connect(func():
		if _is_editing_text():
			text_editor.select_all_text()
			text_editor.grab_focus()
	)

	var btn_tf_paste := Button.new()
	UiIcons.apply_button_icon(btn_tf_paste, "paste", 16.0)
	btn_tf_paste.focus_mode = Control.FOCUS_NONE
	btn_tf_paste.tooltip_text = "Paste Text (Ctrl+V)"
	btn_tf_paste.custom_minimum_size = Vector2(30, 28)
	btn_tf_paste.pressed.connect(func():
		if _is_editing_text():
			text_editor.paste_clipboard_text()
			text_editor.grab_focus()
	)

	_tf_btns_hbox = tf_btns
	_tf_size_row = tf_size_row
	_tf_btn_map = {
		"bold": btn_fmt_bold,
		"italic": btn_fmt_italic,
		"underline": btn_fmt_underline,
		"strike": btn_fmt_strike,
		"formula": btn_tf_formula,
		"markdown": btn_tf_markdown,
		"color": btn_tf_color,
		"font": btn_tf_font,
		"clear_format": btn_tf_clear_fmt,
		"select_all": btn_tf_sel_all,
		"copy": btn_tf_copy,
		"paste": btn_tf_paste,
		"cut": btn_tf_cut,
		"delete": btn_tf_del
	}

	var l_fsz := Label.new()
	l_fsz.text = "Size"
	tf_size_row.add_child(l_fsz)

	slider_fmt_size = FineSlider.new()
	slider_fmt_size.min_value = 8.0
	slider_fmt_size.max_value = 96.0
	slider_fmt_size.step = 1.0
	slider_fmt_size.value = 20.0
	slider_fmt_size.focus_mode = Control.FOCUS_NONE
	slider_fmt_size.custom_minimum_size = Vector2(105, 0)
	slider_fmt_size.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider_fmt_size.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider_fmt_size.drag_started.connect(func(): _fmt_size_dragging = true)
	slider_fmt_size.drag_ended.connect(func(_vc: bool):
		_fmt_size_dragging = false
		_update_text_format_menu()
	)
	slider_fmt_size.value_changed.connect(func(v: float):
		if _syncing_text_menu or not _is_editing_text():
			return
		lbl_fmt_size.text = "%d" % roundi(v)
		text_editor.apply_font_size(v)
		_sync_text_editor_layout()
		_update_text_format_menu()
		tool_changed.emit()
	)
	tf_size_row.add_child(UiIcons.make_slider_step_button(slider_fmt_size, -1.0))
	tf_size_row.add_child(slider_fmt_size)
	tf_size_row.add_child(UiIcons.make_slider_step_button(slider_fmt_size, 1.0))

	lbl_fmt_size = Label.new()
	lbl_fmt_size.text = "20"
	lbl_fmt_size.custom_minimum_size = Vector2(32, 0)
	lbl_fmt_size.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tf_size_row.add_child(lbl_fmt_size)

	btn_tf_link = Button.new()
	btn_tf_link.text = "Open Link"
	btn_tf_link.focus_mode = Control.FOCUS_NONE
	btn_tf_link.visible = false
	btn_tf_link.pressed.connect(func():
		if _is_editing_text():
			var url := text_editor.link_here()
			if NoteLinks.is_one(url):
				_commit_text_edit()
				note_link_followed.emit(url, false)
			else:
				RichNoteTextEditor.open_link(url)
	)
	tf_vbox.add_child(btn_tf_link)

	add_child(text_format_menu)

	add_child(selection_menu)

	# Top-center floating slider bar (Size & Highlight Opacity when TOP / BOTH enabled)
	selection_top_bar = PanelContainer.new()
	selection_top_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	selection_top_bar.visible = false
	var tb_style := m_style.duplicate()
	tb_style.content_margin_left = 10
	tb_style.content_margin_right = 10
	tb_style.content_margin_top = 6
	tb_style.content_margin_bottom = 6
	selection_top_bar.add_theme_stylebox_override("panel", tb_style)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 12)
	selection_top_bar.add_child(top_hbox)

	top_size_row = HBoxContainer.new()
	top_size_row.add_theme_constant_override("separation", 6)
	top_size_row.visible = false
	top_hbox.add_child(top_size_row)

	var lt_sz := Label.new()
	lt_sz.text = "Size"
	top_size_row.add_child(lt_sz)

	top_size_slider = FineSlider.new()
	top_size_slider.focus_mode = Control.FOCUS_NONE
	top_size_slider.min_value = 0.2
	top_size_slider.max_value = 25.0
	top_size_slider.step = 0.1
	top_size_slider.value = 2.5
	top_size_slider.custom_minimum_size = Vector2(110, 0)
	top_size_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_size_slider.drag_started.connect(func(): _sel_slider_dragging = true)
	top_size_slider.drag_ended.connect(func(_vc: bool):
		_sel_slider_dragging = false
		_update_selection_menu()
	)
	top_size_slider.value_changed.connect(func(v: float):
		if _syncing_sel_sliders:
			return
		_on_selection_size_slider_changed(v)
	)
	top_size_row.add_child(UiIcons.make_slider_step_button(top_size_slider, -1.0))
	top_size_row.add_child(top_size_slider)
	top_size_row.add_child(UiIcons.make_slider_step_button(top_size_slider, 1.0))

	lbl_top_size = Label.new()
	lbl_top_size.text = "2.5"
	lbl_top_size.custom_minimum_size = Vector2(36, 0)
	lbl_top_size.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top_size_row.add_child(lbl_top_size)

	top_opacity_row = HBoxContainer.new()
	top_opacity_row.add_theme_constant_override("separation", 6)
	top_opacity_row.visible = false
	top_hbox.add_child(top_opacity_row)

	var lt_op := Label.new()
	lt_op.text = "Opacity"
	top_opacity_row.add_child(lt_op)

	top_opacity_slider = FineSlider.new()
	top_opacity_slider.focus_mode = Control.FOCUS_NONE
	top_opacity_slider.min_value = 0.05
	top_opacity_slider.max_value = 1.0
	top_opacity_slider.step = 0.01
	top_opacity_slider.value = 0.48
	top_opacity_slider.custom_minimum_size = Vector2(130, 0)
	top_opacity_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_opacity_slider.drag_started.connect(func(): _sel_slider_dragging = true)
	top_opacity_slider.drag_ended.connect(func(_vc: bool):
		_sel_slider_dragging = false
		_update_selection_menu()
	)
	top_opacity_slider.value_changed.connect(func(v: float):
		if _syncing_sel_sliders:
			return
		_on_selection_opacity_slider_changed(v)
	)
	top_opacity_row.add_child(UiIcons.make_slider_step_button(top_opacity_slider, -1.0))
	top_opacity_row.add_child(top_opacity_slider)
	top_opacity_row.add_child(UiIcons.make_slider_step_button(top_opacity_slider, 1.0))

	lbl_top_opacity = Label.new()
	lbl_top_opacity.text = "48%"
	lbl_top_opacity.custom_minimum_size = Vector2(36, 0)
	lbl_top_opacity.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top_opacity_row.add_child(lbl_top_opacity)

	add_child(selection_top_bar)

	touch_context_menu = PanelContainer.new()
	Motion.attach_popup.call_deferred(touch_context_menu)
	touch_context_menu.visible = false
	touch_context_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	var tm_sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	tm_sb.bg_color = Color(0.14, 0.14, 0.16, 0.94)
	tm_sb.set_corner_radius_all(UiIcons.soft(8))
	tm_sb.content_margin_left = 6
	tm_sb.content_margin_right = 6
	tm_sb.content_margin_top = 4
	tm_sb.content_margin_bottom = 4
	touch_context_menu.add_theme_stylebox_override("panel", tm_sb)

	var tm_hbox := HBoxContainer.new()
	Tuning.btn_row(tm_hbox)
	tm_hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	touch_context_menu.add_child(tm_hbox)

	btn_touch_copy = Button.new()
	btn_touch_copy.text = "Copy"
	btn_touch_copy.focus_mode = Control.FOCUS_NONE
	btn_touch_copy.pressed.connect(func():
		copy_selection()
		_hide_touch_context_menu()
	)
	tm_hbox.add_child(btn_touch_copy)

	btn_touch_cut = Button.new()
	btn_touch_cut.text = "Cut"
	btn_touch_cut.focus_mode = Control.FOCUS_NONE
	btn_touch_cut.pressed.connect(func():
		cut_selection()
		_hide_touch_context_menu()
	)
	tm_hbox.add_child(btn_touch_cut)

	btn_touch_delete = Button.new()
	btn_touch_delete.text = "Delete"
	btn_touch_delete.focus_mode = Control.FOCUS_NONE
	Sure.guard(btn_touch_delete, func():
		_delete_selection()
		_hide_touch_context_menu()
	)
	tm_hbox.add_child(btn_touch_delete)

	btn_touch_paste = Button.new()
	btn_touch_paste.text = "Paste"
	btn_touch_paste.focus_mode = Control.FOCUS_NONE
	btn_touch_paste.pressed.connect(func():
		paste(_touch_menu_world_pos)
		_hide_touch_context_menu()
	)
	tm_hbox.add_child(btn_touch_paste)

	var btn_touch_dup := Button.new()
	btn_touch_dup.text = "Duplicate"
	btn_touch_dup.focus_mode = Control.FOCUS_NONE
	btn_touch_dup.pressed.connect(func():
		duplicate_selection()
		_hide_touch_context_menu()
	)

	var btn_touch_front := Button.new()
	btn_touch_front.text = "Front"
	btn_touch_front.focus_mode = Control.FOCUS_NONE
	btn_touch_front.pressed.connect(func():
		bring_selection_to_top()
		_hide_touch_context_menu()
	)

	var btn_touch_back := Button.new()
	btn_touch_back.text = "Back"
	btn_touch_back.focus_mode = Control.FOCUS_NONE
	btn_touch_back.pressed.connect(func():
		send_selection_to_bottom()
		_hide_touch_context_menu()
	)

	var btn_touch_outline := Button.new()
	btn_touch_outline.text = "Outline"
	btn_touch_outline.focus_mode = Control.FOCUS_NONE
	btn_touch_outline.pressed.connect(func():
		add_selection_to_custom_outline(0)
		_hide_touch_context_menu()
	)

	var tm_col_info := _create_color_swatch_button(Vector2(30, 28), 16.0, "Change Color")
	btn_touch_color = tm_col_info["btn"]
	_touch_color_swatch_style = tm_col_info["style"]
	btn_touch_color.pressed.connect(func():
		var anc := touch_context_menu
		_toggle_sel_color_popup("touch", anc)
		_hide_touch_context_menu(true)
	)

	btn_touch_fill = Button.new()
	btn_touch_fill.text = "Fill"
	btn_touch_fill.focus_mode = Control.FOCUS_NONE
	btn_touch_fill.pressed.connect(func():
		toggle_selected_fill()
		_hide_touch_context_menu()
	)

	var btn_touch_flip_h := Button.new()
	btn_touch_flip_h.text = "Flip H"
	btn_touch_flip_h.focus_mode = Control.FOCUS_NONE
	btn_touch_flip_h.pressed.connect(func():
		flip_selection(true)
		_hide_touch_context_menu()
	)

	var btn_touch_flip_v := Button.new()
	btn_touch_flip_v.text = "Flip V"
	btn_touch_flip_v.focus_mode = Control.FOCUS_NONE
	btn_touch_flip_v.pressed.connect(func():
		flip_selection(false)
		_hide_touch_context_menu()
	)

	var btn_touch_rot90 := Button.new()
	btn_touch_rot90.text = "Rotate"
	btn_touch_rot90.focus_mode = Control.FOCUS_NONE
	btn_touch_rot90.pressed.connect(func():
		rotate_selection_90(true)
		_hide_touch_context_menu()
	)

	_tm_hbox = tm_hbox
	_tm_btn_map = {
		"share": _touch_btn("Share", "share"), "add_more": _touch_btn("Add More", "add_more"), "crop": _touch_btn("Crop", "crop"), "look": _touch_btn("Colors", "look"), "group": _touch_btn("Group", "group"),
		"save_stamp": _touch_btn("Sticker", "save_stamp"), "select_same_color": _touch_btn("Same Color", "select_same_color"), "same_kind": _touch_btn("Same Kind", "same_kind"),
		"copy": btn_touch_copy,
		"cut": btn_touch_cut,
		"delete": btn_touch_delete,
		"paste": btn_touch_paste,
		"duplicate": btn_touch_dup,
		"color": btn_touch_color,
		"fill": btn_touch_fill,
		"flip_h": btn_touch_flip_h,
		"flip_v": btn_touch_flip_v,
		"rotate_90": btn_touch_rot90,
		"bring_front": btn_touch_front,
		"send_back": btn_touch_back,
		"add_outline": btn_touch_outline
	}

	_rebuild_popup_toolbar_layouts()

	# Floating inline color picker popup (shared by Selection, Text Format, and Touch menus)
	_sel_color_popup = PanelContainer.new()
	Motion.attach_popup.call_deferred(_sel_color_popup)
	_sel_color_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_sel_color_popup.visible = false
	_sel_color_popup.z_index = 115
	var cp_style := m_style.duplicate() as StyleBoxFlat
	cp_style.content_margin_left = 6
	cp_style.content_margin_right = 6
	cp_style.content_margin_top = 6
	cp_style.content_margin_bottom = 6
	_sel_color_popup.add_theme_stylebox_override("panel", cp_style)
	var cp_vbox := VBoxContainer.new()
	cp_vbox.add_theme_constant_override("separation", 6)
	_sel_color_popup.add_child(cp_vbox)
	_sel_color_quick_row = HBoxContainer.new()
	_sel_color_quick_row.add_theme_constant_override("separation", 5)
	_sel_color_quick_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cp_vbox.add_child(_sel_color_quick_row)
	_sel_color_picker = ColorPicker.new()
	UiIcons.configure_simple_color_picker(_sel_color_picker, 148, 126, 18)
	_sel_color_picker.color_changed.connect(func(col: Color):
		if _syncing_sel_color_picker:
			return
		_refresh_sel_color_quick_checks(col)
		if _sel_color_popup_mode == "text":
			if _is_editing_text():
				var store_tc := dark_unadapt_color(col) if dark_mode else col
				text_editor.apply_color(store_tc)
				_sync_text_editor_layout()
				_update_text_format_menu()
				_sync_popup_color_swatches()
				tool_changed.emit()
		elif _sel_color_popup_mode == "selection" or _sel_color_popup_mode == "touch":
			var is_hl_sel := (not selected_strokes.is_empty() and selected_strokes[0].is_highlighter)
			var store_sc := dark_unadapt_color(col) if (dark_mode and not is_hl_sel) else col
			_change_selected_strokes_color(store_sc, true)
			_sync_popup_color_swatches()
			tool_changed.emit()
	)
	cp_vbox.add_child(_sel_color_picker)
	add_child(_sel_color_popup)

	# Floating font family picker popup for Text Format menu
	_tf_font_popup = PanelContainer.new()
	Motion.attach_popup.call_deferred(_tf_font_popup)
	_tf_font_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_tf_font_popup.visible = false
	_tf_font_popup.z_index = 115
	var fp_style := m_style.duplicate() as StyleBoxFlat
	fp_style.content_margin_left = 6
	fp_style.content_margin_right = 6
	fp_style.content_margin_top = 6
	fp_style.content_margin_bottom = 6
	_tf_font_popup.add_theme_stylebox_override("panel", fp_style)
	_tf_font_list = VBoxContainer.new()
	_tf_font_list.add_theme_constant_override("separation", 3)
	_tf_font_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tf_font_scroll = ScrollContainer.new()
	_tf_font_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tf_font_scroll.add_child(_tf_font_list)
	_tf_font_popup.add_child(_tf_font_scroll)
	preload("res://touch_scroll.gd").attach(_tf_font_scroll).mouse = true
	add_child(_tf_font_popup)

	_popup_drop_indicator = ColorRect.new()
	_popup_drop_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_drop_indicator.visible = false
	_popup_drop_indicator.z_index = 120
	add_child(_popup_drop_indicator)

	_popup_drag_ghost = PanelContainer.new()
	_popup_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_drag_ghost.visible = false
	_popup_drag_ghost.z_index = 130
	var pg_sb := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 6)
	pg_sb.bg_color = Color(0.12, 0.14, 0.18, 0.94)
	pg_sb.border_color = Color(1, 1, 1, 0.25)
	pg_sb.set_border_width_all(1)
	pg_sb.set_corner_radius_all(UiIcons.soft(6))
	pg_sb.content_margin_left = 8
	pg_sb.content_margin_right = 8
	pg_sb.content_margin_top = 4
	pg_sb.content_margin_bottom = 4
	_popup_drag_ghost.add_theme_stylebox_override("panel", pg_sb)
	var pg_lbl := Label.new()
	pg_lbl.name = "GhostLabel"
	pg_lbl.add_theme_font_size_override("font_size", 11)
	_popup_drag_ghost.add_child(pg_lbl)
	add_child(_popup_drag_ghost)

	add_child(touch_context_menu)


static func _sanitize_popup_items(raw: Variant, catalog: Array[Dictionary], defaults: Array[String]) -> Array[String]:
	var valid := {}
	for entry in catalog:
		valid[str(entry["id"])] = true
	var out: Array[String] = []
	var seen := {}
	if raw is Array:
		for v in (raw as Array):
			var sid := str(v)
			if sid == "spacer":
				out.append(sid)
			elif valid.has(sid) and not seen.has(sid):
				seen[sid] = true
				out.append(sid)
	else:
		out = defaults.duplicate()
	var has_btn := false
	for x in out:
		if x != "spacer":
			has_btn = true
			break
	if not has_btn and not defaults.is_empty():
		out.append(defaults[0])
	return out


static func get_selection_catalog_for_scope(scope: String) -> Array[Dictionary]:
	if scope.is_empty() or scope == "all":
		return SELECTION_POPUP_CATALOG
	var out: Array[Dictionary] = []
	for entry in SELECTION_POPUP_CATALOG:
		var sc_arr: Array = entry.get("scopes", [])
		if sc_arr.has(scope):
			out.append(entry)
	return out


static func get_default_selection_items_for_scope(scope: String) -> Array[String]:
	if scope.is_empty() or scope == "all":
		return DEFAULT_SELECTION_POPUP_ITEMS.duplicate()
	var valid := {}
	for entry in get_selection_catalog_for_scope(scope):
		valid[str(entry["id"])] = true
	var out: Array[String] = []
	for id in DEFAULT_SELECTION_POPUP_ITEMS:
		if valid.has(id):
			out.append(id)
	if out.is_empty():
		var cat := get_selection_catalog_for_scope(scope)
		if not cat.is_empty():
			out.append(str(cat[0]["id"]))
	return out


static func filter_selection_items_for_scope(items: Array[String], scope: String) -> Array[String]:
	if scope.is_empty() or scope == "all":
		return items.duplicate()
	var valid := {}
	for entry in get_selection_catalog_for_scope(scope):
		valid[str(entry["id"])] = true
	var out: Array[String] = []
	for id in items:
		if id == "spacer":
			if not out.is_empty() and out[out.size() - 1] != "spacer":
				out.append(id)
		elif valid.has(id):
			out.append(id)
	while not out.is_empty() and out[out.size() - 1] == "spacer":
		out.remove_at(out.size() - 1)
	if out.is_empty():
		return get_default_selection_items_for_scope(scope)
	return out


func get_active_selection_popup_scope() -> String:
	if not _has_selection():
		return "all"
	var has_st := not selected_strokes.is_empty()
	var has_tx := not selected_texts.is_empty()
	var has_pdf := false
	var has_img := false
	for img in selected_images:
		if img.is_pdf_document_page():
			has_pdf = true
		else:
			has_img = true
	if has_pdf and not has_st and not has_tx and not has_img:
		return "pdf"
	if has_img and not has_st and not has_tx and not has_pdf:
		return "image"
	if has_tx and not has_st and not has_pdf and not has_img:
		return "text_box"
	if has_st and not has_tx and not has_pdf and not has_img:
		return "stroke"
	return "all"


func get_selection_popup_items_for_scope(scope: String) -> Array[String]:
	if scope.is_empty() or scope == "all":
		return selection_popup_items
	if selection_popup_by_scope.has(scope):
		return selection_popup_by_scope[scope]
	return filter_selection_items_for_scope(selection_popup_items, scope)


func is_selection_popup_slider_enabled(slider_id: String) -> bool:
	return bool(selection_popup_sliders.get(slider_id, true))


func apply_popup_toolbar_config(cfg: Dictionary) -> void:
	if cfg.has("selection"):
		selection_popup_items = _sanitize_popup_items(cfg["selection"], SELECTION_POPUP_CATALOG, DEFAULT_SELECTION_POPUP_ITEMS)
	if cfg.has("selection_scopes"):
		var next_sc := {}
		var raw_sc: Variant = cfg["selection_scopes"]
		if raw_sc is Dictionary:
			for sc_key_var in (raw_sc as Dictionary).keys():
				var sc_key := str(sc_key_var)
				if sc_key == "all" or not SELECTION_POPUP_SCOPES.has(sc_key):
					continue
				next_sc[sc_key] = _sanitize_popup_items((raw_sc as Dictionary)[sc_key_var], get_selection_catalog_for_scope(sc_key), get_default_selection_items_for_scope(sc_key))
		selection_popup_by_scope = next_sc
	if cfg.has("selection_sliders"):
		var raw_sl: Variant = cfg["selection_sliders"]
		var next_sl := {}
		if raw_sl is Dictionary:
			for k in (raw_sl as Dictionary).keys():
				next_sl[str(k)] = bool((raw_sl as Dictionary)[k])
		selection_popup_sliders = next_sl
	else:
		selection_popup_sliders = {}
	if cfg.has("text"):
		text_popup_items = _sanitize_popup_items(cfg["text"], TEXT_POPUP_CATALOG, DEFAULT_TEXT_POPUP_ITEMS)
	if cfg.has("text_show_size"):
		text_popup_show_size = bool(cfg["text_show_size"])
	if cfg.has("touch"):
		touch_menu_items = _sanitize_popup_items(cfg["touch"], TOUCH_MENU_CATALOG, DEFAULT_TOUCH_MENU_ITEMS)
	_last_sel_popup_layout_key = ""
	_rebuild_popup_toolbar_layouts()
	if selection_menu != null and selection_menu.visible:
		_update_selection_menu()
	if text_format_menu != null and text_format_menu.visible:
		_update_text_format_menu()


func _get_popup_items_for_kind(kind: String) -> Array[String]:
	if kind == "text":
		return text_popup_items
	if kind == "touch":
		return touch_menu_items
	return get_selection_popup_items_for_scope(_popup_edit_sel_scope)


func get_popup_edit_panel(kind: String) -> PanelContainer:
	if not kind.is_empty():
		_ensure_gui_built()
	if kind == "selection":
		return selection_menu
	if kind == "text":
		return text_format_menu
	if kind == "touch":
		return touch_context_menu
	return null


func _get_popup_hbox_for_kind(kind: String) -> HBoxContainer:
	if kind == "selection":
		return _sel_action_hbox
	if kind == "text":
		return _tf_btns_hbox
	if kind == "touch":
		return _tm_hbox
	return null


func _get_popup_btn_map_for_kind(kind: String) -> Dictionary:
	if kind == "selection":
		return _sel_btn_map
	if kind == "text":
		return _tf_btn_map
	if kind == "touch":
		return _tm_btn_map
	return {}


func _is_point_on_popup_slider_or_dragdup(kind: String, gpos: Vector2) -> bool:
	var panel := get_popup_edit_panel(kind)
	if panel == null:
		return false
	for sld_var in [selection_size_slider, selection_opacity_slider, selection_fill_opacity_slider, selection_arrow_size_slider, selection_corner_radius_slider, slider_sel_coord_step, slider_fmt_size]:
		var sld := sld_var as Control
		if sld != null and sld.is_visible_in_tree() and panel.is_ancestor_of(sld) and sld.get_global_rect().grow(6.0).has_point(gpos):
			return true
	if kind == "selection" and _sel_btn_map.has("drag_duplicate"):
		var dd := _sel_btn_map["drag_duplicate"] as Control
		if dd != null and dd.is_visible_in_tree() and dd.get_global_rect().has_point(gpos):
			return true
	return false


func _on_popup_hold_timeout() -> void:
	if _popup_hold_kind.is_empty() or not _popup_edit_kind.is_empty():
		return
	var k := _popup_hold_kind
	_popup_hold_triggered = true
	popup_toolbar_edit_requested.emit(k)


func _handle_popup_toolbar_input(event: InputEvent) -> bool:
	# 1. Active drag-to-reorder / drag-off-to-remove on a popup toolbar being edited
	if _popup_drag_slot_idx != -1 and not _popup_edit_kind.is_empty():
		var is_move: bool = (event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _popup_drag_touch_idx == -1) or (event is InputEventScreenDrag and event.index == _popup_drag_touch_idx)
		var is_rel: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION and _popup_drag_touch_idx == -1) or (event is InputEventScreenTouch and (not event.pressed or event.is_canceled()) and event.index == _popup_drag_touch_idx)
		if is_move:
			var gpos: Vector2 = (event as InputEventScreenDrag).position if event is InputEventScreenDrag else ((event as InputEventMouseMotion).global_position if (event as InputEventMouseMotion).global_position != Vector2.ZERO else get_global_mouse_position())
			if not _popup_drag_active and gpos.distance_to(_popup_drag_start) > 6.0:
				_popup_drag_active = true
				for sl in _popup_edit_slots:
					if int(sl["idx"]) == _popup_drag_slot_idx and is_instance_valid(sl["node"]):
						(sl["node"] as Control).modulate.a = 0.45
			if _popup_drag_active:
				_update_popup_reorder_indicator(gpos)
			get_viewport().set_input_as_handled()
			return true
		elif is_rel:
			var src_i := _popup_drag_slot_idx
			var dst_i := _popup_drop_target_idx
			var rm_ready := _popup_drag_remove_ready
			var was_drag := _popup_drag_active
			var kind := _popup_edit_kind
			_popup_drag_slot_idx = -1
			_popup_drag_active = false
			_popup_drop_target_idx = -1
			_popup_drag_remove_ready = false
			_popup_drag_touch_idx = -1
			if _popup_drop_indicator != null:
				_popup_drop_indicator.visible = false
			if _popup_drag_ghost != null:
				_popup_drag_ghost.visible = false
			for sl in _popup_edit_slots:
				if is_instance_valid(sl["node"]):
					(sl["node"] as Control).modulate.a = 1.0
			if was_drag and rm_ready:
				_remove_popup_item_at(kind, src_i)
			elif was_drag and dst_i != -1:
				_reorder_popup_item(kind, src_i, dst_i)
			get_viewport().set_input_as_handled()
			return true
		return false

	# 2. Long-press anywhere on a visible popup toolbar to start editing it
	if not _popup_edit_kind.is_empty():
		return false
	var is_press: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION) or (event is InputEventScreenTouch and event.pressed and not event.is_canceled())
	if is_press:
		var gpos: Vector2 = (event as InputEventScreenTouch).position if event is InputEventScreenTouch else ((event as InputEventMouseButton).global_position if (event as InputEventMouseButton).global_position != Vector2.ZERO else get_global_mouse_position())
		for k in ["selection", "text", "touch"]:
			var pnl := get_popup_edit_panel(k)
			if pnl != null and pnl.is_visible_in_tree() and pnl.get_global_rect().has_point(gpos):
				if not _is_point_on_popup_slider_or_dragdup(k, gpos):
					_popup_hold_kind = k
					_popup_hold_start = gpos
					_popup_hold_touch_idx = (event as InputEventScreenTouch).index if event is InputEventScreenTouch else -1
					_popup_hold_triggered = false
					if _popup_hold_timer != null:
						_popup_hold_timer.start()
				break
		return false
	if _popup_hold_kind != "" or _popup_hold_triggered:
		var is_move2: bool = (event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _popup_hold_touch_idx == -1) or (event is InputEventScreenDrag and event.index == _popup_hold_touch_idx)
		var is_rel2: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION and _popup_hold_touch_idx == -1) or (event is InputEventScreenTouch and (not event.pressed or event.is_canceled()) and event.index == _popup_hold_touch_idx)
		if is_move2:
			var gpos2: Vector2 = (event as InputEventScreenDrag).position if event is InputEventScreenDrag else ((event as InputEventMouseMotion).global_position if (event as InputEventMouseMotion).global_position != Vector2.ZERO else get_global_mouse_position())
			if gpos2.distance_to(_popup_hold_start) > 10.0:
				if _popup_hold_timer != null:
					_popup_hold_timer.stop()
				_popup_hold_kind = ""
		elif is_rel2:
			if _popup_hold_timer != null:
				_popup_hold_timer.stop()
			var was_trig := _popup_hold_triggered
			_popup_hold_kind = ""
			_popup_hold_touch_idx = -1
			_popup_hold_triggered = false
			if was_trig:
				get_viewport().set_input_as_handled()
				return true
	return false


func set_popup_toolbar_edit_mode(kind: String, sel_scope: String = "all") -> void:
	if not kind.is_empty():
		_ensure_gui_built()
		_hide_sel_color_popup()
		_hide_tf_font_popup()
	var norm_scope := sel_scope if (kind == "selection" and SELECTION_POPUP_SCOPES.has(sel_scope)) else "all"
	if _popup_edit_kind == kind and _popup_edit_sel_scope == norm_scope:
		if not kind.is_empty():
			_rebuild_popup_toolbar_layouts([kind])
		return
	var prev_kind := _popup_edit_kind
	_popup_edit_kind = kind
	_popup_edit_sel_scope = norm_scope
	_popup_drag_slot_idx = -1
	_popup_drag_active = false
	_popup_drop_target_idx = -1
	_popup_drag_remove_ready = false
	_popup_drag_touch_idx = -1
	if _popup_hold_timer != null:
		_popup_hold_timer.stop()
	_popup_hold_kind = ""
	_popup_hold_triggered = false
	if _popup_drop_indicator != null:
		_popup_drop_indicator.visible = false
	if _popup_drag_ghost != null:
		_popup_drag_ghost.visible = false
	var affected: Array[String] = []
	for k in [prev_kind, kind]:
		if not k.is_empty() and not affected.has(k):
			affected.append(k)
	_rebuild_popup_toolbar_layouts(affected)
	if not prev_kind.is_empty() and prev_kind != kind:
		if prev_kind == "selection":
			_update_selection_menu()
		elif prev_kind == "text":
			_update_text_format_menu()
		elif prev_kind == "touch":
			_hide_touch_context_menu()
	if not kind.is_empty():
		var pnl := get_popup_edit_panel(kind)
		if pnl != null:
			var was_vis := pnl.visible
			pnl.visible = true
			pnl.reset_size()
			var m_sz := pnl.get_combined_minimum_size()
			if not was_vis or pnl.position.x < 4.0 or pnl.position.y < 4.0 or pnl.position.y + m_sz.y > size.y:
				var px := maxf(12.0, (size.x - m_sz.x) * 0.5)
				var py := clampf(selection_top_bar_y + 12.0, 12.0, maxf(12.0, size.y - m_sz.y - 12.0))
				pnl.position = Vector2(px, py)


func get_popup_edit_drop_info(kind: String, gpos: Vector2) -> Dictionary:
	var pnl := get_popup_edit_panel(kind)
	if pnl == null or not pnl.is_visible_in_tree():
		return {"over": false, "idx": -1, "indicator_rect": Rect2()}
	var pr := pnl.get_global_rect().grow(36.0)
	if not pr.has_point(gpos):
		return {"over": false, "idx": -1, "indicator_rect": Rect2()}
	var items := _get_popup_items_for_kind(kind)
	if _popup_edit_kind != kind or _popup_edit_slots.is_empty():
		var r_end := pnl.get_global_rect()
		return {"over": true, "idx": items.size(), "indicator_rect": Rect2(r_end.end.x - 4.0, r_end.position.y + 4.0, 3.0, maxf(18.0, r_end.size.y - 8.0))}
	var best_idx := 0
	var best_dist := INF
	var ind_rect := Rect2()
	for sl in _popup_edit_slots:
		var node: Control = sl["node"]
		if not is_instance_valid(node):
			continue
		var r := node.get_global_rect()
		var idx: int = int(sl["idx"])
		var d_before := absf(gpos.x - r.position.x)
		if d_before < best_dist:
			best_dist = d_before
			best_idx = idx
			ind_rect = Rect2(r.position.x - 2.0, r.position.y, 3.0, r.size.y)
		var d_after := absf(gpos.x - r.end.x)
		if d_after < best_dist:
			best_dist = d_after
			best_idx = idx + 1
			ind_rect = Rect2(r.end.x - 1.0, r.position.y, 3.0, r.size.y)
	return {"over": true, "idx": best_idx, "indicator_rect": ind_rect}


func _update_popup_reorder_indicator(gpos: Vector2) -> void:
	var pnl := get_popup_edit_panel(_popup_edit_kind)
	if _popup_drop_indicator == null or pnl == null or _popup_edit_slots.is_empty():
		return
	var items := _get_popup_items_for_kind(_popup_edit_kind)
	var src_id := items[_popup_drag_slot_idx] if (_popup_drag_slot_idx >= 0 and _popup_drag_slot_idx < items.size()) else ""
	_popup_drag_remove_ready = false
	var pr := pnl.get_global_rect().grow(54.0)
	if not pr.has_point(gpos):
		_popup_drag_remove_ready = true
		_popup_drop_target_idx = -1
		_popup_drop_indicator.visible = false
		if _popup_drag_ghost != null:
			var gl := _popup_drag_ghost.get_node_or_null("GhostLabel") as Label
			if gl != null:
				gl.text = "Release to remove: %s" % src_id
				gl.modulate = Color(1.0, 0.45, 0.45)
			_popup_drag_ghost.position = (gpos - global_position) + Vector2(12, 12)
			_popup_drag_ghost.visible = true
		return
	var best_idx := 0
	var best_dist := INF
	var ind_rect := Rect2()
	for sl in _popup_edit_slots:
		var node: Control = sl["node"]
		if not is_instance_valid(node):
			continue
		var r := node.get_global_rect()
		var idx: int = int(sl["idx"])
		var d_before := absf(gpos.x - r.position.x)
		if d_before < best_dist:
			best_dist = d_before
			best_idx = idx
			ind_rect = Rect2(r.position.x - 2.0, r.position.y, 3.0, r.size.y)
		var d_after := absf(gpos.x - r.end.x)
		if d_after < best_dist:
			best_dist = d_after
			best_idx = idx + 1
			ind_rect = Rect2(r.end.x - 1.0, r.position.y, 3.0, r.size.y)
	_popup_drop_target_idx = best_idx
	_popup_drop_indicator.color = _get_sel_accent(0.95)
	_popup_drop_indicator.position = ind_rect.position - global_position
	_popup_drop_indicator.size = ind_rect.size
	_popup_drop_indicator.visible = true
	if _popup_drag_ghost != null:
		var gl2 := _popup_drag_ghost.get_node_or_null("GhostLabel") as Label
		if gl2 != null:
			gl2.text = src_id
			gl2.modulate = Color.WHITE
		_popup_drag_ghost.position = (gpos - global_position) + Vector2(12, 12)
		_popup_drag_ghost.visible = true


func _remove_popup_item_at(kind: String, idx: int) -> void:
	var next_arr := _get_popup_items_for_kind(kind).duplicate()
	if idx < 0 or idx >= next_arr.size():
		return
	var rm_id: String = str(next_arr[idx])
	if rm_id != "spacer":
		var non_sp := 0
		for x in next_arr:
			if x != "spacer":
				non_sp += 1
		if non_sp <= 1:
			return
	next_arr.remove_at(idx)
	if kind == "selection" and _popup_edit_sel_scope != "all":
		selection_popup_by_scope[_popup_edit_sel_scope] = next_arr
		_last_sel_popup_layout_key = ""
		_rebuild_popup_toolbar_layouts()
		popup_toolbar_items_changed.emit("selection:" + _popup_edit_sel_scope, next_arr)
	else:
		apply_popup_toolbar_config({kind: next_arr})
		popup_toolbar_items_changed.emit(kind, next_arr)


func _reorder_popup_item(kind: String, from_idx: int, to_idx: int) -> void:
	var next_arr := _get_popup_items_for_kind(kind).duplicate()
	if from_idx < 0 or from_idx >= next_arr.size():
		return
	var dst := clampi(to_idx, 0, next_arr.size())
	if dst == from_idx or dst == from_idx + 1:
		return
	var mv: String = str(next_arr[from_idx])
	next_arr.remove_at(from_idx)
	if dst > from_idx:
		dst -= 1
	next_arr.insert(clampi(dst, 0, next_arr.size()), mv)
	if kind == "selection" and _popup_edit_sel_scope != "all":
		selection_popup_by_scope[_popup_edit_sel_scope] = next_arr
		_last_sel_popup_layout_key = ""
		_rebuild_popup_toolbar_layouts()
		popup_toolbar_items_changed.emit("selection:" + _popup_edit_sel_scope, next_arr)
	else:
		apply_popup_toolbar_config({kind: next_arr})
		popup_toolbar_items_changed.emit(kind, next_arr)


func _wrap_popup_edit_slot(kind: String, slot_idx: int, item_id: String, inner: Control, can_remove: bool) -> PanelContainer:
	var acc := _get_sel_accent(1.0)
	var wrap := PanelContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	wrap.mouse_default_cursor_shape = Control.CURSOR_MOVE
	wrap.tooltip_text = "Drag to reorder (%s)" % item_id
	var ws := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 6)
	ws.bg_color = Color(acc.r, acc.g, acc.b, 0.14 if item_id != "spacer" else 0.08)
	ws.border_color = Color(acc.r, acc.g, acc.b, 0.72)
	ws.set_border_width_all(1)
	ws.set_corner_radius_all(UiIcons.soft(5))
	ws.content_margin_left = 2
	ws.content_margin_right = 2
	ws.content_margin_top = 2
	ws.content_margin_bottom = 2
	wrap.add_theme_stylebox_override("panel", ws)

	var host := Control.new()
	host.mouse_filter = Control.MOUSE_FILTER_PASS
	wrap.add_child(host)

	var mc := MarginContainer.new()
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.add_theme_constant_override("margin_top", 4)
	mc.add_theme_constant_override("margin_right", 4)
	host.add_child(mc)

	inner.visible = true
	if not inner.has_meta("_orig_mf"):
		inner.set_meta("_orig_mf", int(inner.mouse_filter))
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.add_child(inner)
	var min_sz := inner.get_combined_minimum_size() + Vector2(6, 6)
	host.custom_minimum_size = Vector2(maxf(20.0, min_sz.x), maxf(24.0, min_sz.y))

	if can_remove:
		var rm := Button.new()
		rm.text = "×"
		rm.focus_mode = Control.FOCUS_NONE
		rm.mouse_filter = Control.MOUSE_FILTER_STOP
		rm.custom_minimum_size = Vector2(14, 14)
		rm.size = Vector2(14, 14)
		rm.add_theme_font_size_override("font_size", 10)
		rm.tooltip_text = "Remove from popup"
		var rs := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 6)
		rs.bg_color = Color(0.86, 0.24, 0.24, 0.96)
		rs.set_corner_radius_all(UiIcons.soft(7))
		rs.content_margin_left = 0
		rs.content_margin_right = 0
		rs.content_margin_top = 0
		rs.content_margin_bottom = 0
		rm.add_theme_stylebox_override("normal", rs)
		rm.add_theme_stylebox_override("hover", rs)
		rm.add_theme_stylebox_override("pressed", rs)
		rm.add_theme_color_override("font_color", Color.WHITE)
		rm.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		rm.offset_left = -13
		rm.offset_right = 1
		rm.offset_top = -1
		rm.offset_bottom = 13
		var cap_k := kind
		var cap_i := slot_idx
		rm.pressed.connect(func(): _remove_popup_item_at(cap_k, cap_i))
		host.add_child(rm)

	var drag_i := slot_idx
	wrap.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION:
			_popup_drag_slot_idx = drag_i
			_popup_drag_touch_idx = -1
			_popup_drag_active = false
			_popup_drop_target_idx = drag_i
			_popup_drag_start = (ev as InputEventMouseButton).global_position if (ev as InputEventMouseButton).global_position != Vector2.ZERO else get_global_mouse_position()
			wrap.accept_event()
		elif ev is InputEventScreenTouch and ev.pressed and not ev.is_canceled():
			_popup_drag_slot_idx = drag_i
			_popup_drag_touch_idx = (ev as InputEventScreenTouch).index
			_popup_drag_active = false
			_popup_drop_target_idx = drag_i
			_popup_drag_start = (ev as InputEventScreenTouch).position
			wrap.accept_event()
	)
	return wrap


func _rebuild_single_popup_row(hbox: HBoxContainer, btn_map: Dictionary, items: Array[String], kind: String = "") -> void:
	if hbox == null:
		return
	var btn_vals := btn_map.values()
	var is_editing := (not kind.is_empty() and _popup_edit_kind == kind)
	if is_editing:
		_popup_edit_slots.clear()
	for bv in btn_vals:
		var ctrl_b := bv as Control
		if ctrl_b != null and ctrl_b.get_parent() != null:
			ctrl_b.get_parent().remove_child(ctrl_b)
		if ctrl_b != null and not is_editing and ctrl_b.has_meta("_orig_mf"):
			ctrl_b.mouse_filter = int(ctrl_b.get_meta("_orig_mf", Control.MOUSE_FILTER_STOP)) as Control.MouseFilter
			ctrl_b.remove_meta("_orig_mf")
	var children := hbox.get_children()
	for ch in children:
		hbox.remove_child(ch)
		if not btn_vals.has(ch):
			ch.queue_free()
	var non_sp := 0
	for x in items:
		if x != "spacer":
			non_sp += 1
	for i in range(items.size()):
		var id := items[i]
		var inner: Control = null
		if id == "spacer":
			var sep := VSeparator.new()
			if is_editing:
				sep.custom_minimum_size = Vector2(10, 22)
			inner = sep
		elif btn_map.has(id):
			inner = btn_map[id]
		if inner == null:
			continue
		if is_editing:
			var can_rm := (id == "spacer") or (non_sp > 1)
			var slot_wrap := _wrap_popup_edit_slot(kind, i, id, inner, can_rm)
			hbox.add_child(slot_wrap)
			_popup_edit_slots.append({"idx": i, "id": id, "node": slot_wrap})
		else:
			hbox.add_child(inner)


func _sync_selection_popup_slider_alignment() -> void:
	UiIcons.align_slider_rows([
		selection_size_row,
		selection_opacity_row,
		selection_fill_opacity_row,
		selection_arrow_size_row,
		selection_corner_radius_row,
		selection_coord_step_row
	], selection_menu, 38.0)


# Pass the affected kinds to rebuild only those popups; empty rebuilds all of them.
func _rebuild_popup_toolbar_layouts(only_kinds: Array[String] = []) -> void:
	if not _gui_built:
		return
	var all := only_kinds.is_empty()
	if all or only_kinds.has("selection"):
		var sel_layout_items := get_selection_popup_items_for_scope(_popup_edit_sel_scope if _popup_edit_kind == "selection" else get_active_selection_popup_scope())
		_rebuild_single_popup_row(_sel_action_hbox, _sel_btn_map, sel_layout_items, "selection")
		_last_sel_popup_layout_key = ""
	if all or only_kinds.has("text"):
		_rebuild_single_popup_row(_tf_btns_hbox, _tf_btn_map, text_popup_items, "text")
	if all or only_kinds.has("touch"):
		_rebuild_single_popup_row(_tm_hbox, _tm_btn_map, touch_menu_items, "touch")
	if _tf_size_row != null:
		_tf_size_row.visible = text_popup_show_size


func _create_color_swatch_button(min_sz: Vector2, swatch_sz: float, tip: String) -> Dictionary:
	var btn := Button.new()
	btn.custom_minimum_size = min_sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.tooltip_text = tip
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(cc)
	var sw := Panel.new()
	sw.custom_minimum_size = Vector2(swatch_sz, swatch_sz)
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 8 if _ui_theme_btn_radius > 0 else 1, 1.0 if _ui_theme_btn_radius > 0 else 0.0)
	sb.set_corner_radius_all(mini(_ui_theme_btn_radius, 8))
	sb.set_border_width_all(1)
	sb.bg_color = Color.WHITE
	sb.border_color = _ui_theme_border_color
	sb.set_expand_margin_all(0.0)
	sw.add_theme_stylebox_override("panel", sb)
	cc.add_child(sw)
	return {"btn": btn, "swatch": sw, "style": sb}


func _set_color_swatch_display(style: StyleBoxFlat, col: Color) -> void:
	var c := Color(col.r, col.g, col.b, 1.0)
	style.bg_color = c
	style.set_border_width_all(1)
	style.border_color = _ui_theme_border_color
	style.set_corner_radius_all(mini(_ui_theme_btn_radius, 8))
	UiIcons.smooth_stylebox(style, 8 if _ui_theme_btn_radius > 0 else 1, 1.0 if _ui_theme_btn_radius > 0 else 0.0)


func _sync_popup_color_swatches() -> void:
	if _sel_color_swatch_style != null and (not selected_strokes.is_empty() or not selected_texts.is_empty()):
		_set_color_swatch_display(_sel_color_swatch_style, _get_active_popup_color("selection"))
	if _touch_color_swatch_style != null and (not selected_strokes.is_empty() or not selected_texts.is_empty()):
		_set_color_swatch_display(_touch_color_swatch_style, _get_active_popup_color("touch"))
	if _tf_color_swatch_style != null and _is_editing_text():
		_set_color_swatch_display(_tf_color_swatch_style, _get_active_popup_color("text"))


func _get_active_popup_color(mode: String) -> Color:
	if mode == "text" and _is_editing_text():
		var st := text_editor.get_active_style()
		var tc: Color = st.get("color", editing_text.color)
		return _display_color(tc)
	if not selected_strokes.is_empty():
		if _has_selected_grid_line():
			return _display_color(_get_selected_grid().get_grid_line_color(_selected_grid_line_axis, _selected_grid_line_idx))
		var s := selected_strokes[0]
		return s.color if s.is_highlighter else _display_color(s.color)
	if not selected_texts.is_empty():
		return _display_color(selected_texts[0].color)
	return _safe_color(color_index)


func _hide_sel_color_popup() -> void:
	if _sel_color_popup != null:
		_sel_color_popup.visible = false
	_sel_color_popup_mode = ""
	_sel_color_anchor = null


func _refresh_sel_color_quick_checks(cur_disp: Color) -> void:
	if _sel_color_quick_row == null:
		return
	for ch in _sel_color_quick_row.get_children():
		if not (ch is Button):
			continue
		var q_btn := ch as Button
		var sb := q_btn.get_theme_stylebox("normal") as StyleBoxFlat
		if sb == null:
			continue
		if _colors_close(sb.bg_color, cur_disp):
			q_btn.icon = UiIcons.make_swatch_check_icon(sb.bg_color, 16.0)
			q_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q_btn.add_theme_color_override("icon_normal_color", Color.WHITE)
			q_btn.add_theme_color_override("icon_hover_color", Color.WHITE)
			q_btn.add_theme_color_override("icon_pressed_color", Color.WHITE)
		else:
			q_btn.icon = null


func _toggle_sel_color_popup(mode: String, anchor_btn: Control) -> void:
	if _sel_color_popup == null:
		return
	if _sel_color_popup.visible and _sel_color_popup_mode == mode:
		_hide_sel_color_popup()
		return
	_hide_tf_font_popup()
	_sel_color_popup_mode = mode
	_sel_color_anchor = anchor_btn
	for ch in _sel_color_quick_row.get_children():
		_sel_color_quick_row.remove_child(ch)
		ch.queue_free()
	var is_hl_sel := (mode != "text" and not selected_strokes.is_empty() and selected_strokes[0].is_highlighter)
	var cur_col := _get_active_popup_color(mode)
	var cur_disp := cur_col if is_hl_sel else cur_col
	for i in range(colors.size()):
		var raw_c: Color = colors[i]
		var disp_c := raw_c if is_hl_sel else _display_color(raw_c)
		var q_btn := Button.new()
		q_btn.custom_minimum_size = Vector2(24, 24)
		q_btn.focus_mode = Control.FOCUS_NONE
		var q_sb := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 8 if _ui_theme_btn_radius > 0 else 1, 1.0 if _ui_theme_btn_radius > 0 else 0.0)
		q_sb.bg_color = Color(disp_c.r, disp_c.g, disp_c.b, 1.0)
		q_sb.set_corner_radius_all(_ui_theme_btn_radius)
		q_sb.set_border_width_all(1)
		q_sb.border_color = _ui_theme_border_color
		q_sb.set_expand_margin_all(0.0)
		q_btn.add_theme_stylebox_override("normal", q_sb)
		q_btn.add_theme_stylebox_override("hover", q_sb)
		q_btn.add_theme_stylebox_override("pressed", q_sb)
		var cap_c := raw_c
		var cap_mode := mode
		q_btn.pressed.connect(func():
			if cap_mode == "text":
				if _is_editing_text():
					text_editor.apply_color(cap_c)
					_sync_text_editor_layout()
					_update_text_format_menu()
					tool_changed.emit()
			else:
				_change_selected_strokes_color(cap_c, false)
				tool_changed.emit()
			_hide_sel_color_popup()
		)
		_sel_color_quick_row.add_child(q_btn)
	_refresh_sel_color_quick_checks(cur_disp)
	_syncing_sel_color_picker = true
	_sel_color_picker.color = Color(cur_col.r, cur_col.g, cur_col.b, 1.0)
	_syncing_sel_color_picker = false
	_position_sel_color_popup(mode, anchor_btn)


static func _rect_overlap_area(a: Rect2, b: Rect2) -> float:
	if a.size.x <= 0.0 or a.size.y <= 0.0 or b.size.x <= 0.0 or b.size.y <= 0.0:
		return 0.0
	var inter := a.intersection(b)
	if inter.size.x <= 0.0 or inter.size.y <= 0.0:
		return 0.0
	return inter.size.x * inter.size.y


func _position_sel_color_popup(mode: String, anchor_btn: Control) -> void:
	_sel_color_popup.visible = true
	_sel_color_popup.reset_size()
	var pop_sz := _sel_color_popup.size
	var min_sz := _sel_color_popup.get_combined_minimum_size()
	pop_sz = Vector2(maxf(pop_sz.x, min_sz.x), maxf(pop_sz.y, min_sz.y))
	_sel_color_popup.size = pop_sz

	var target_rect := Rect2()
	var menu_rect := Rect2()
	if mode == "text" and _is_editing_text() and text_editor != null:
		target_rect = glass_rect(Rect2(text_editor.position, text_editor.size))
		if text_format_menu != null and text_format_menu.visible:
			menu_rect = Rect2(text_format_menu.position, text_format_menu.size)
	elif _has_selection():
		target_rect = glass_rect(_get_selection_screen_rect())
		if mode == "selection" and selection_menu != null and selection_menu.visible:
			menu_rect = Rect2(selection_menu.position, selection_menu.size)

	var ar := anchor_btn.get_global_rect()
	ar.position -= global_position
	var anchor_c := ar.get_center()
	var gap := 10.0
	var max_x := maxf(8.0, size.x - pop_sz.x - 8.0)
	var max_y := maxf(8.0, size.y - pop_sz.y - 8.0)

	var avoid_boxes: Array[Rect2] = []
	if target_rect.size.x > 0.0 and target_rect.size.y > 0.0:
		if menu_rect.size.x > 0.0 and menu_rect.size.y > 0.0:
			avoid_boxes.append(target_rect.merge(menu_rect))
		avoid_boxes.append(target_rect)
	else:
		avoid_boxes.append(ar)

	var candidates: Array[Vector2] = []
	for box in avoid_boxes:
		candidates.append(Vector2(box.end.x + gap, ar.position.y))
		candidates.append(Vector2(box.end.x + gap, box.position.y))
		candidates.append(Vector2(box.position.x - pop_sz.x - gap, ar.position.y))
		candidates.append(Vector2(box.position.x - pop_sz.x - gap, box.position.y))
		candidates.append(Vector2(box.position.x + (box.size.x - pop_sz.x) * 0.5, box.position.y - pop_sz.y - gap))
		candidates.append(Vector2(box.position.x + (box.size.x - pop_sz.x) * 0.5, box.end.y + gap))

	var best_pos := Vector2(clampf(ar.position.x, 8.0, max_x), clampf(ar.end.y + gap, 8.0, max_y))
	var best_score := INF
	for raw_p in candidates:
		var cp := Vector2(clampf(raw_p.x, 8.0, max_x), clampf(raw_p.y, 8.0, max_y))
		var cand := Rect2(cp, pop_sz)
		var score := _rect_overlap_area(cand, target_rect) * 100.0 + _rect_overlap_area(cand, menu_rect) * 10.0 + cand.get_center().distance_to(anchor_c) * 0.01
		if score < best_score:
			best_score = score
			best_pos = cp
	_sel_color_popup.position = best_pos


func _hide_tf_font_popup() -> void:
	if _tf_font_popup != null:
		_tf_font_popup.visible = false
	_tf_font_anchor = null


func _rebuild_tf_font_popup_list() -> void:
	if _tf_font_list == null:
		return
	for ch in _tf_font_list.get_children():
		_tf_font_list.remove_child(ch)
		ch.queue_free()
	var active_fid := ""
	if _is_editing_text():
		active_fid = str(text_editor.get_active_style().get("font", editing_text.font_id))
	var presets := NoteText.get_available_font_presets()
	var acc := _sel_theme_accent
	var btn_rad := mini(_ui_theme_btn_radius, 8)
	for preset in presets:
		var p_id := str(preset.get("id", ""))
		var p_name := str(preset.get("name", "Font"))
		var p_preview := str(preset.get("preview", "Aa Bb 123"))
		var is_act := (p_id == active_fid)
		var btn := Button.new()
		btn.text = "%s%s  —  %s" % ["✓ " if is_act else "", p_name, p_preview]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(210, 30)
		btn.set_meta("font_id", p_id)
		var pf := NoteText.get_styled_font(false, false, p_id)
		if pf != null:
			btn.add_theme_font_override("font", pf)
		btn.add_theme_font_size_override("font_size", 14)
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 8 if btn_rad > 0 else 1, 1.0 if btn_rad > 0 else 0.0)
		sb.set_corner_radius_all(btn_rad)
		sb.set_border_width_all(1)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		if is_act:
			sb.bg_color = Color(acc.r, acc.g, acc.b, 0.28)
			sb.border_color = acc
		else:
			sb.bg_color = Color(1, 1, 1, 0.04)
			sb.border_color = Color(_ui_theme_border_color.r, _ui_theme_border_color.g, _ui_theme_border_color.b, 0.35)
		btn.add_theme_stylebox_override("normal", sb)
		var sb_hov := sb.duplicate() as StyleBoxFlat
		sb_hov.bg_color = Color(acc.r, acc.g, acc.b, 0.34 if is_act else 0.16)
		sb_hov.border_color = acc if is_act else _ui_theme_border_color
		btn.add_theme_stylebox_override("hover", sb_hov)
		btn.add_theme_stylebox_override("pressed", sb_hov)
		var cap_fid := p_id
		btn.pressed.connect(func():
			if _is_editing_text():
				text_editor.apply_font(cap_fid)
				_sync_text_editor_layout()
				_update_text_format_menu()
				text_editor.grab_focus()
				tool_changed.emit()
			_hide_tf_font_popup()
		)
		_tf_font_list.add_child(btn)


func _position_tf_font_popup(anchor_btn: Control) -> void:
	_tf_font_popup.visible = true
	var need := _tf_font_list.get_combined_minimum_size()
	_tf_font_scroll.custom_minimum_size = Vector2(need.x + 14.0, minf(need.y, maxf(160.0, size.y * 0.45)))
	for b: Node in _tf_font_list.get_children():
		if b is Button and (b as Button).text.begins_with("✓"):
			_tf_font_scroll.set_deferred("scroll_vertical", int((b as Button).position.y))
	_tf_font_popup.reset_size()
	var pop_sz := _tf_font_popup.size
	var min_sz := _tf_font_popup.get_combined_minimum_size()
	pop_sz = Vector2(maxf(pop_sz.x, min_sz.x), maxf(pop_sz.y, min_sz.y))
	_tf_font_popup.size = pop_sz

	var target_rect := Rect2()
	var menu_rect := Rect2()
	if _is_editing_text() and text_editor != null:
		target_rect = glass_rect(Rect2(text_editor.position, text_editor.size))
		if text_format_menu != null and text_format_menu.visible:
			menu_rect = Rect2(text_format_menu.position, text_format_menu.size)

	var ar := anchor_btn.get_global_rect()
	ar.position -= global_position
	var anchor_c := ar.get_center()
	var gap := 10.0
	var max_x := maxf(8.0, size.x - pop_sz.x - 8.0)
	var max_y := maxf(8.0, size.y - pop_sz.y - 8.0)

	var avoid_boxes: Array[Rect2] = []
	if target_rect.size.x > 0.0 and target_rect.size.y > 0.0:
		if menu_rect.size.x > 0.0 and menu_rect.size.y > 0.0:
			avoid_boxes.append(target_rect.merge(menu_rect))
		avoid_boxes.append(target_rect)
	else:
		avoid_boxes.append(ar)

	var candidates: Array[Vector2] = []
	for box in avoid_boxes:
		candidates.append(Vector2(box.end.x + gap, ar.position.y))
		candidates.append(Vector2(box.end.x + gap, box.position.y))
		candidates.append(Vector2(box.position.x - pop_sz.x - gap, ar.position.y))
		candidates.append(Vector2(box.position.x - pop_sz.x - gap, box.position.y))
		candidates.append(Vector2(box.position.x + (box.size.x - pop_sz.x) * 0.5, box.position.y - pop_sz.y - gap))
		candidates.append(Vector2(box.position.x + (box.size.x - pop_sz.x) * 0.5, box.end.y + gap))

	var best_pos := Vector2(clampf(ar.position.x, 8.0, max_x), clampf(ar.end.y + gap, 8.0, max_y))
	var best_score := INF
	for raw_p in candidates:
		var cp := Vector2(clampf(raw_p.x, 8.0, max_x), clampf(raw_p.y, 8.0, max_y))
		var cand := Rect2(cp, pop_sz)
		var score := _rect_overlap_area(cand, target_rect) * 100.0 + _rect_overlap_area(cand, menu_rect) * 10.0 + cand.get_center().distance_to(anchor_c) * 0.01
		if score < best_score:
			best_score = score
			best_pos = cp
	_tf_font_popup.position = best_pos


func _toggle_tf_font_popup(anchor_btn: Control) -> void:
	if _tf_font_popup == null:
		return
	if _tf_font_popup.visible:
		_hide_tf_font_popup()
		return
	_hide_sel_color_popup()
	_tf_font_anchor = anchor_btn
	_rebuild_tf_font_popup_list()
	_position_tf_font_popup(anchor_btn)


# ---------------------------------------------------------------- Stamps, Grid Shape & Formula Sheet Helpers

func _get_selected_grid() -> Stroke:
	if selected_strokes.size() == 1 and selected_images.is_empty() and selected_texts.is_empty() and selected_strokes[0].shape_type == "grid":
		return selected_strokes[0]
	return null


func _change_selected_grid(new_rows: int, new_cols: int) -> void:
	var gs := _get_selected_grid()
	if gs == null:
		return
	if new_rows >= 1:
		gs.grid_rows = clampi(new_rows, 1, 24)
		gs.grid_row_fracs.clear()
		gs.clear_grid_line_styles_for_axis("row")
	if new_cols >= 1:
		gs.grid_cols = clampi(new_cols, 1, 24)
		gs.grid_col_fracs.clear()
		gs.clear_grid_line_styles_for_axis("col")
	_selected_grid_line_axis = ""
	_selected_grid_line_idx = -1
	gs.rebuild_shape_geometry(-1.0, true)
	_invalidate_render_batches()
	mark_content_dirty()
	_refresh()


func get_viewport_center_world() -> Vector2:
	return origin + (view_px * 0.5) / maxf(0.05, zoom)


## Everything that is selected, in stacking order, as a sticker.
func make_sticker_from_selection(sticker_name: String) -> Dictionary:
	if not _has_selection():
		return {}
	_reattach_detached_selected_strokes()
	_update_selection_maps()
	var items: Array = []
	var rect := Rect2()
	for it in draw_order:
		if selected_strokes_map.has(it) or selected_images_map.has(it) or selected_texts_map.has(it):
			var b: Rect2 = (it as Stroke).bounds if it is Stroke else it.get_bounds()
			rect = b if items.is_empty() else rect.merge(b)
			items.append(it)
	return StemTools.create_sticker(sticker_name, items, rect)


## Places a sticker the way paste does (one undo step, images copied into this note) and
## leaves it selected, ready to be moved or resized. Its parts stay together as a group.
func insert_sticker(st: Dictionary, world_center: Vector2, keep_selected := true) -> bool:
	var tool_was := current_tool
	var c := StemTools.instantiate_sticker(st)
	var r: Rect2 = c["rect"]
	if c["strokes"].is_empty() and c["images"].is_empty() and c["texts"].is_empty():
		return false
	# Original size, unless it would be larger than the screen or too small to grab.
	var room := view_px * 0.7 / zoom
	var f := minf(1.0, minf(room.x / maxf(1.0, r.size.x), room.y / maxf(1.0, r.size.y)))
	if maxf(r.size.x, r.size.y) * f * zoom < 48.0:
		f = 48.0 / zoom / maxf(1.0, maxf(r.size.x, r.size.y))
	var gid := ""
	if c["strokes"].size() + c["images"].size() + c["texts"].size() > 1:
		gid = "g_%d_%d" % [Time.get_ticks_usec(), randi() % 100000]
	for arr: Array in [c["strokes"], c["images"], c["texts"]]:
		for o in arr:
			if not is_equal_approx(f, 1.0):
				o.scale_around(r.get_center(), Vector2(f, f))
			o.group_id = gid
	var keep := selection_clipboard
	selection_clipboard = {
		"strokes": c["strokes"], "images": c["images"], "texts": c["texts"],
		"rect": Rect2(r.get_center() - r.size * f * 0.5, r.size * f), "paste_count": 0, "source": "sticker"
	}
	_clear_selection()
	paste_selection(world_center)
	selection_clipboard = keep
	if not keep_selected:
		_clear_selection()
		current_tool = tool_was
		_refresh()
	mark_content_dirty()
	tool_changed.emit()
	return true


## Draws a sticker into a small picture with the same renderer the page uses.
func render_sticker_thumb(st: Dictionary, px := 176) -> Image:
	var c := StemTools.instantiate_sticker(st)
	var r: Rect2 = c["rect"]
	if r.size.x <= 0.0 and r.size.y <= 0.0 or DisplayServer.get_name() == "headless":
		return null
	var z := float(px - 12) / maxf(4.0, maxf(r.size.x, r.size.y))
	var off := Vector2(px, px) * 0.5 - r.get_center() * z
	var vp := SubViewport.new()
	vp.size = Vector2i(px, px)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var n := Node2D.new()
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	n.material = Paint.material()
	n.draw.connect(func():
		var xf := Transform2D(Vector2(z, 0), Vector2(0, z), off)
		for img: NoteImage in c["images"]:
			n.draw_set_transform_matrix(xf * Transform2D(img.rotation, img.rect.get_center()))
			n.draw_texture_rect(img.texture, Rect2(-img.rect.size * 0.5, img.rect.size), false)
		n.draw_set_transform_matrix(xf)
		for hl in [true, false]:
			for s: Stroke in c["strokes"]:
				if s.is_highlighter != hl:
					continue
				s.ensure_mesh()
				if not s.has_geometry():
					continue
				if s.has_fill_geometry():
					n.draw_mesh(s.fill_mesh, null, Transform2D.IDENTITY, Color(s.color, s.fill_alpha))
				n.draw_mesh(s.mesh, null, Transform2D.IDENTITY, Color(s.color, s.opacity if hl else 1.0))
				_draw_stroke_extra_colors(n, s, Transform2D.IDENTITY, false, true)
		for t: NoteText in c["texts"]:
			_draw_note_text(t, xf, false, n)
	)
	vp.add_child(n)
	add_child(vp)
	await RenderingServer.frame_post_draw
	var out: Image = null
	if is_instance_valid(vp):
		out = vp.get_texture().get_image()
		vp.queue_free()
	return out


func export_selection_bundle() -> Dictionary:
	if selected_strokes.is_empty() and selected_texts.is_empty():
		return {}
	var has_b := false
	var b := Rect2()
	for s in selected_strokes:
		b = s.bounds if not has_b else b.merge(s.bounds)
		has_b = true
	for t in selected_texts:
		b = t.get_bounds() if not has_b else b.merge(t.get_bounds())
		has_b = true
	if not has_b:
		return {}
	var s_arr: Array = []
	for s in selected_strokes:
		s_arr.append(s.to_dict())
	var t_arr: Array = []
	for t in selected_texts:
		t_arr.append(t.to_dict())
	return {
		"origin_x": b.position.x,
		"origin_y": b.position.y,
		"w": b.size.x,
		"h": b.size.y,
		"strokes": s_arr,
		"texts": t_arr
	}


func append_bundle_below(bundle: Dictionary) -> void:
	if bundle.is_empty():
		return
	var max_y := 40.0
	for s in strokes:
		max_y = maxf(max_y, s.bounds.end.y + 32.0)
	for t in texts:
		max_y = maxf(max_y, t.get_bounds().end.y + 32.0)
	var delta := Vector2(40.0 - float(bundle.get("origin_x", 0.0)), max_y - float(bundle.get("origin_y", 0.0)))
	for sd in bundle.get("strokes", []):
		if sd is Dictionary:
			var st := Stroke.from_dict(sd)
			st.translate(delta)
			st.layer_id = _open_layer_id()
			strokes.append(st)
			if st.is_highlighter:
				_insert_highlight_in_draw_order(st)
			else:
				draw_order.append(st)
	for td in bundle.get("texts", []):
		if td is Dictionary:
			var nt := NoteText.from_dict(td)
			nt.translate(delta)
			nt.layer_id = _open_layer_id()
			texts.append(nt)
			draw_order.append(nt)
	_invalidate_render_batches()
	mark_content_dirty()
	_refresh()


# A sketch that connects to other lines: takes along where the latest lines of its kind are.
func _with_near(look: Dictionary) -> Dictionary:
	var list := PackedVector2Array()
	var step: float = maxf(brush_size * 1.2, InkBrush.value(look, "web") * brush_size / 14.0)
	var seen := 0
	for i in range(strokes.size() - 1, -1, -1):
		var s: Stroke = strokes[i] as Stroke
		seen += 1
		if seen > 400 or list.size() >= 420:
			break
		if s == null or int(s.look.get("body", -1)) != InkBrush.Body.SKETCH:
			continue
		var last := Vector2.INF
		for p in s.points:
			if p.distance_to(last) > step:
				list.append(p)
				last = p
	var out := look.duplicate()
	out.erase("near")
	if list.is_empty():
		return out
	out["near"] = InkBrush.pack_near(list)
	return out


# Keeps only the places close enough to matter, so notes stay small.
func _trim_near(s: Stroke) -> void:
	if not s.look.has("near") or s.points.is_empty():
		return
	var far := InkBrush.value(s.look, "web") * s.full_width()
	var kept := PackedVector2Array()
	var box := Rect2(s.points[0], Vector2.ZERO)
	for p in s.points:
		box = box.expand(p)
	box = box.grow(far)
	for q in InkBrush.unpack_near(s.look["near"]):
		if not box.has_point(q):
			continue
		for p in s.points:
			if p.distance_to(q) < far * 1.1:
				kept.append(q)
				break
	s.look = s.look.duplicate()
	if kept.is_empty():
		s.look.erase("near")
	else:
		s.look["near"] = InkBrush.pack_near(kept)


# ---------------------------------------------------------------- Canvas Layers

func _default_layer() -> Dictionary:
	return {
		"id": DEFAULT_LAYER_ID,
		"name": "Layer 1",
		"visible": true,
		"locked": false,
		"opacity": 1.0,
		"blend_mode": int(LayerBlendMode.NORMAL),
		"clip_below": false,
	}


func _reset_layers_default() -> void:
	layers = [_default_layer()]
	active_layer_id = DEFAULT_LAYER_ID
	_layer_seq = 1
	_layers_ver += 1
	if _stack != null:
		_stack.reset()
	layers_changed.emit()


func _ensure_layers_valid() -> void:
	if layers.is_empty():
		layers = [_default_layer()]
		active_layer_id = DEFAULT_LAYER_ID
		_layer_seq = 1
		return
	layers[0]["clip_below"] = false
	if get_layer_index(active_layer_id) < 0:
		active_layer_id = str(layers[-1]["id"])


# Layers from a file can have anything in them.
func _tidy_layers() -> void:
	var seen_ids := {}
	var max_num := 1
	for i in layers.size():
		var raw: Dictionary = layers[i]
		var lid := str(raw.get("id", "")).strip_edges()
		if lid.is_empty() or seen_ids.has(lid):
			_layer_seq += 1
			lid = "layer_%d" % _layer_seq
		seen_ids[lid] = true
		if lid.begins_with("layer_"):
			var tail := lid.substr(6)
			if tail.is_valid_int():
				max_num = maxi(max_num, int(tail))
		var nm := str(raw.get("name", "")).strip_edges()
		if nm.is_empty():
			nm = "Layer %d" % (i + 1)
		layers[i] = {
			"id": lid,
			"name": nm,
			"visible": bool(raw.get("visible", true)),
			"locked": bool(raw.get("locked", false)),
			"opacity": clampf(float(raw.get("opacity", 1.0)), 0.0, 1.0),
			"blend_mode": clampi(int(raw.get("blend_mode", 0)), 0, LAYER_BLEND_NAMES.size() - 1),
			"clip_below": (false if i == 0 else bool(raw.get("clip_below", false))),
			"tag": str(raw.get("tag", "")),
		}
	_layer_seq = maxi(_layer_seq, max_num)


func _serialize_layers() -> Array[Dictionary]:
	_ensure_layers_valid()
	var out: Array[Dictionary] = []
	for ly: Dictionary in layers:
		var one := ly.duplicate()
		if str(one.get("tag", "")) == "":
			one.erase("tag")
		out.append(one)
	return out


func _load_layers(raw_layers: Variant, raw_active: String) -> void:
	layers.clear()
	if raw_layers is Array and not (raw_layers as Array).is_empty():
		for item in (raw_layers as Array):
			if item is Dictionary:
				layers.append((item as Dictionary).duplicate())
	active_layer_id = raw_active
	_tidy_layers()
	_ensure_layers_valid()
	_layers_ver += 1
	layers_changed.emit()


func get_layer_index(lid: String) -> int:
	var at: int = _layer_idx.get(lid, -1)
	if at >= 0 and at < layers.size() and layers[at]["id"] == lid:
		return at
	for i in layers.size():
		if layers[i]["id"] == lid:
			_layer_idx[lid] = i
			return i
	return -1


func get_layer(lid: String) -> Dictionary:
	var idx := get_layer_index(lid)
	return layers[idx] if idx >= 0 else {}


func get_active_layer() -> Dictionary:
	_ensure_layers_valid()
	var idx := get_layer_index(active_layer_id)
	if idx < 0:
		idx = layers.size() - 1
		active_layer_id = str(layers[idx]["id"])
	return layers[idx]


func item_layer_id(item: Object) -> String:
	if item == null or layers.is_empty():
		return DEFAULT_LAYER_ID
	if item is NoteImage and (item as NoteImage).is_pdf_document_page():
		return ""
	if layers.size() == 1:
		return layers[0]["id"]
	var lid := ""
	if item is Stroke:
		lid = (item as Stroke).layer_id
	elif item is NoteImage:
		lid = (item as NoteImage).layer_id
	elif item is NoteText:
		lid = (item as NoteText).layer_id
	if not lid.is_empty() and get_layer_index(lid) >= 0:
		return lid
	# From before there were layers.
	return DEFAULT_LAYER_ID if get_layer_index(DEFAULT_LAYER_ID) >= 0 else str(layers[0]["id"])


func is_layer_visible(lid: String) -> bool:
	var idx := get_layer_index(lid)
	if idx < 0:
		return true
	if not bool(layers[idx]["visible"]):
		return false
	# A clipped layer is hidden if its base non-clipped layer below is hidden.
	if bool(layers[idx]["clip_below"]):
		for j in range(idx - 1, -1, -1):
			if not bool(layers[j]["clip_below"]):
				return bool(layers[j]["visible"])
	return true


func is_layer_locked(lid: String) -> bool:
	var ly := get_layer(lid)
	return bool(ly.get("locked", false)) if not ly.is_empty() else false


func is_active_layer_drawable() -> bool:
	var al := get_active_layer()
	return bool(al.get("visible", true)) and not bool(al.get("locked", false))


func _check_active_layer_drawable() -> bool:
	var al := get_active_layer()
	if bool(al.get("locked", false)):
		layer_blocked.emit("%s is locked" % al["name"])
		return false
	if not bool(al.get("visible", true)):
		layer_blocked.emit("%s is hidden" % al["name"])
		return false
	return true


func is_item_visible(item: Object) -> bool:
	if item is NoteImage and (item as NoteImage).is_pdf_document_page():
		return true
	return is_layer_visible(item_layer_id(item))


func is_item_editable(item: Object) -> bool:
	if item is NoteImage and (item as NoteImage).is_pdf_document_page():
		return not pdf_locked
	var lid := item_layer_id(item)
	return is_layer_visible(lid) and not is_layer_locked(lid)


func get_layer_item_count(lid: String) -> int:
	var n := 0
	for item in draw_order:
		if item is NoteImage and (item as NoteImage).is_pdf_document_page():
			continue
		if item_layer_id(item) == lid:
			n += 1
	return n


func get_layer_items(lid: String) -> Array:
	var out: Array = []
	for item in draw_order:
		if item is NoteImage and (item as NoteImage).is_pdf_document_page():
			continue
		if item_layer_id(item) == lid:
			out.append(item)
	return out


func _uses_multi_layer_render() -> bool:
	if layers.is_empty():
		return false
	if layers.size() > 1:
		return true
	var l0: Dictionary = layers[0]
	return (not bool(l0.get("visible", true))) \
		or (float(l0.get("opacity", 1.0)) < 0.999) \
		or (int(l0.get("blend_mode", 0)) != 0) \
		or bool(l0.get("clip_below", false))


func _capture_layers_snapshot(include_items: bool = false) -> Dictionary:
	var snap := {
		"layers": _serialize_layers(),
		"active": active_layer_id,
	}
	if include_items:
		snap["order"] = draw_order.duplicate()
		snap["strokes"] = strokes.duplicate()
		snap["images"] = images.duplicate()
		snap["texts"] = texts.duplicate()
		var item_lids := {}
		for item in draw_order:
			if item is Stroke:
				item_lids[item] = (item as Stroke).layer_id
			elif item is NoteImage and not (item as NoteImage).is_pdf_document_page():
				item_lids[item] = (item as NoteImage).layer_id
			elif item is NoteText:
				item_lids[item] = (item as NoteText).layer_id
		snap["item_lids"] = item_lids
	return snap


func _restore_layers_snapshot(snap: Dictionary) -> void:
	var raw_lys: Variant = snap.get("layers", [])
	layers.clear()
	if raw_lys is Array:
		for ly_v in (raw_lys as Array):
			if ly_v is Dictionary:
				layers.append((ly_v as Dictionary).duplicate())
	active_layer_id = str(snap.get("active", DEFAULT_LAYER_ID))
	_ensure_layers_valid()
	if snap.has("order"):
		draw_order = (snap["order"] as Array).duplicate()
		strokes.assign(snap.get("strokes", []))
		images.assign(snap.get("images", []))
		texts.assign(snap.get("texts", []))
	if snap.has("item_lids"):
		var lids: Dictionary = snap["item_lids"]
		for obj in lids.keys():
			var lid := str(lids[obj])
			if obj is Stroke:
				(obj as Stroke).layer_id = lid
			elif obj is NoteImage:
				(obj as NoteImage).layer_id = lid
			elif obj is NoteText:
				(obj as NoteText).layer_id = lid
	_layers_ver += 1
	layers_changed.emit()


func _commit_layers_change(old_snap: Dictionary, include_items: bool = false, clear_sel: bool = false) -> void:
	_layers_ver += 1
	undo_stack.append({"type": "layers_state", "old": old_snap, "new": _capture_layers_snapshot(include_items)})
	redo_stack.clear()
	if clear_sel:
		_clear_selection()
	mark_content_dirty()
	_show_layers(include_items)


## The layers changed. items: which things are in them as well, so everything has to be sorted anew.
func _show_layers(items := false) -> void:
	if items or _batches_dirty:
		_invalidate_render_batches()
		_refresh()
	elif _stack.regroup():
		_refresh()
	else:
		_stack.refresh()
	layers_changed.emit()


# What new things are put on.
func _open_layer_id() -> String:
	if is_active_layer_drawable():
		return active_layer_id
	for i in range(layers.size() - 1, -1, -1):
		if is_layer_visible(layers[i]["id"]) and not layers[i]["locked"]:
			return layers[i]["id"]
	return active_layer_id


func _in_scope(item: Object, all: bool) -> bool:
	return all or layers.size() <= 1 or item_layer_id(item) == active_layer_id


static func _put_on_layer(item: Object, lid: String) -> void:
	item.set("layer_id", lid)


func _prune_selection_for_layer_state() -> void:
	if not _has_selection():
		return
	var keep_s: Array[Stroke] = []
	for s: Stroke in selected_strokes:
		if is_item_editable(s):
			keep_s.append(s)
	var keep_i: Array[NoteImage] = []
	for img: NoteImage in selected_images:
		if img.is_pdf_document_page() or is_item_editable(img):
			keep_i.append(img)
	var keep_t: Array[NoteText] = []
	for txt: NoteText in selected_texts:
		if is_item_editable(txt):
			keep_t.append(txt)
	if keep_s.size() != selected_strokes.size() or keep_i.size() != selected_images.size() or keep_t.size() != selected_texts.size():
		selected_strokes = keep_s
		selected_images = keep_i
		selected_texts = keep_t
		_recalculate_selection_bounds()


func _next_layer_name(prefix: String = "Layer") -> String:
	var n := layers.size() + 1
	while true:
		var cand := "%s %d" % [prefix, n]
		var taken := false
		for ly: Dictionary in layers:
			if str(ly["name"]) == cand:
				taken = true
				break
		if not taken:
			return cand
		n += 1
	return "Layer"


func set_active_layer(lid: String) -> void:
	if get_layer_index(lid) < 0 or active_layer_id == lid:
		return
	if live != null and _stack.live_slot >= 0:
		return
	active_layer_id = lid
	_layers_ver += 1
	_show_layers()
	_sync_live_ink_viewport()


## Goes one layer up (1) or down (-1).
func step_layer(dir: int) -> void:
	var to := clampi(get_layer_index(active_layer_id) + dir, 0, layers.size() - 1)
	set_active_layer(layers[to]["id"])


# The next tap only says which layer to go to.
func _pick_layer(event: InputEvent) -> bool:
	if not (event is InputEventMouseButton or event is InputEventScreenTouch):
		return event is InputEventScreenDrag
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
		return false
	if not event.pressed:
		picks_layer = false
		var lid := layer_at(to_world(event.position))
		if lid == "":
			layer_blocked.emit("Nothing there")
		else:
			set_active_layer(lid)
			layer_blocked.emit(str(get_layer(lid)["name"]))
	return true


## The layer of whatever is on top there.
func layer_at(wp: Vector2) -> String:
	var near := _items_near(wp, 8.0 / zoom)
	for i in range(near.size() - 1, -1, -1):
		var item: Object = near[i]
		if (item is NoteImage and item.is_pdf_document_page()) or not is_item_visible(item):
			continue
		if item is Stroke and not item.hit(wp, 6.0 / zoom):
			continue
		return item_layer_id(item)
	return ""


func select_layer_items(lid: String) -> void:
	if get_layer(lid).is_empty() or is_layer_locked(lid) or not is_layer_visible(lid):
		layer_blocked.emit("Layer is locked or hidden")
		return
	set_active_layer(lid)
	select_all_items(lid)


## What is selected gets a layer of its own, right above the one it comes from.
func layer_from_selection() -> void:
	if not _has_selection():
		return
	var old_snap := _capture_layers_snapshot(true)
	var top := 0
	for item: Object in _selected_items():
		top = maxi(top, get_layer_index(item_layer_id(item)))
	var ly := _new_layer("")
	layers.insert(top + 1, ly)
	active_layer_id = ly["id"]
	for item: Object in _selected_items():
		_put_on_layer(item, ly["id"])
	_commit_layers_change(old_snap, true, false)


func _selected_items() -> Array:
	var out: Array = []
	out.append_array(selected_strokes)
	out.append_array(selected_texts)
	for img in selected_images:
		if not img.is_pdf_document_page():
			out.append(img)
	return out


func set_layer_tag(lid: String, hex: String) -> void:
	var idx := get_layer_index(lid)
	if idx < 0 or str(layers[idx].get("tag", "")) == hex:
		return
	var old_snap := _capture_layers_snapshot(false)
	layers[idx]["tag"] = hex
	_commit_layers_change(old_snap)


func show_all_layers() -> void:
	var old_snap := _capture_layers_snapshot(false)
	var any := false
	for ly: Dictionary in layers:
		any = any or not ly["visible"]
		ly["visible"] = true
	if any:
		_commit_layers_change(old_snap)


func _new_layer(custom_name: String) -> Dictionary:
	_layer_seq += 1
	while get_layer_index("layer_%d" % _layer_seq) >= 0:
		_layer_seq += 1
	var ly := _default_layer()
	ly["id"] = "layer_%d" % _layer_seq
	ly["name"] = custom_name.strip_edges() if custom_name.strip_edges() != "" else _next_layer_name("Layer")
	return ly


func add_layer(above_active: bool = true, custom_name: String = "") -> String:
	_ensure_layers_valid()
	var old_snap := _capture_layers_snapshot(false)
	var new_ly := _new_layer(custom_name)
	var cur := get_layer_index(active_layer_id)
	# Not between a layer and what is clipped to it.
	if above_active and not bool(layers[cur]["clip_below"]):
		while cur + 1 < layers.size() and bool(layers[cur + 1]["clip_below"]):
			cur += 1
	layers.insert(cur + int(above_active), new_ly)
	active_layer_id = new_ly["id"]
	_ensure_layers_valid()
	_commit_layers_change(old_snap)
	return active_layer_id


func delete_layer(lid: String) -> bool:
	_ensure_layers_valid()
	var idx := get_layer_index(lid)
	if idx < 0 or layers.size() <= 1:
		return false
	var old_snap := _capture_layers_snapshot(true)
	var rm_set := {}
	for item in draw_order:
		if item is NoteImage and (item as NoteImage).is_pdf_document_page():
			continue
		if item_layer_id(item) == lid:
			rm_set[item] = true
	if not rm_set.is_empty():
		_filter_remove_set(rm_set, true, true, true)
	layers.remove_at(idx)
	if active_layer_id == lid:
		active_layer_id = str(layers[clampi(idx - 1, 0, layers.size() - 1)]["id"])
	_ensure_layers_valid()
	_commit_layers_change(old_snap, true, true)
	return true


func duplicate_layer(lid: String) -> String:
	_ensure_layers_valid()
	var idx := get_layer_index(lid)
	if idx < 0:
		return ""
	var old_snap := _capture_layers_snapshot(true)
	var src: Dictionary = layers[idx]
	_layer_seq += 1
	var new_id := "layer_%d" % _layer_seq
	while get_layer_index(new_id) >= 0:
		_layer_seq += 1
		new_id = "layer_%d" % _layer_seq
	var copy_ly := {
		"id": new_id,
		"name": str(src["name"]) + " Copy",
		"visible": bool(src["visible"]),
		"locked": false,
		"opacity": float(src["opacity"]),
		"blend_mode": int(src["blend_mode"]),
		"clip_below": bool(src["clip_below"]),
		"tag": str(src.get("tag", "")),
	}
	var new_strokes: Array[Stroke] = []
	var new_images: Array[NoteImage] = []
	var new_texts: Array[NoteText] = []
	var src_order := draw_order.duplicate()
	for item in src_order:
		if item is NoteImage and (item as NoteImage).is_pdf_document_page():
			continue
		if item_layer_id(item) != lid:
			continue
		if item is Stroke:
			var cs := _clone_stroke(item as Stroke)
			cs.layer_id = new_id
			strokes.append(cs)
			draw_order.append(cs)
			new_strokes.append(cs)
		elif item is NoteImage:
			var ci := _clone_image(item as NoteImage)
			ci.layer_id = new_id
			images.append(ci)
			draw_order.append(ci)
			new_images.append(ci)
		elif item is NoteText:
			var ct := _clone_text(item as NoteText)
			ct.layer_id = new_id
			texts.append(ct)
			draw_order.append(ct)
			new_texts.append(ct)
	_remap_cloned_group_ids(new_strokes, new_images, new_texts)
	layers.insert(idx + 1, copy_ly)
	active_layer_id = new_id
	_ensure_layers_valid()
	_commit_layers_change(old_snap, true)
	return new_id


func rename_layer(lid: String, new_name: String) -> void:
	var idx := get_layer_index(lid)
	var clean := new_name.strip_edges()
	if idx < 0 or clean.is_empty() or str(layers[idx]["name"]) == clean:
		return
	var old_snap := _capture_layers_snapshot(false)
	layers[idx]["name"] = clean
	_commit_layers_change(old_snap, false)


func set_layer_visible(lid: String, vis: bool) -> void:
	var idx := get_layer_index(lid)
	if idx < 0 or bool(layers[idx]["visible"]) == vis:
		return
	var old_snap := _capture_layers_snapshot(false)
	layers[idx]["visible"] = vis
	_prune_selection_for_layer_state()
	_commit_layers_change(old_snap, false)


func set_layer_locked(lid: String, locked: bool) -> void:
	var idx := get_layer_index(lid)
	if idx < 0 or bool(layers[idx]["locked"]) == locked:
		return
	var old_snap := _capture_layers_snapshot(false)
	layers[idx]["locked"] = locked
	_prune_selection_for_layer_state()
	_commit_layers_change(old_snap, false)


func set_layer_opacity(lid: String, op: float, commit_undo: bool = true, undo_from: float = -1.0) -> void:
	var idx := get_layer_index(lid)
	if idx < 0:
		return
	var clamped := clampf(op, 0.0, 1.0)
	if not commit_undo:
		layers[idx]["opacity"] = clamped
		_layers_ver += 1
		mark_content_dirty()
		_show_layers()
		return
	var prev := float(layers[idx]["opacity"]) if undo_from < 0.0 else clampf(undo_from, 0.0, 1.0)
	if is_equal_approx(prev, clamped):
		return
	var old_snap := _capture_layers_snapshot(false)
	old_snap["layers"][idx]["opacity"] = prev
	layers[idx]["opacity"] = clamped
	_commit_layers_change(old_snap, false)


func set_layer_blend_mode(lid: String, mode: int) -> void:
	var idx := get_layer_index(lid)
	var clamped := clampi(mode, 0, LAYER_BLEND_NAMES.size() - 1)
	if idx < 0 or int(layers[idx]["blend_mode"]) == clamped:
		return
	var old_snap := _capture_layers_snapshot(false)
	layers[idx]["blend_mode"] = clamped
	_commit_layers_change(old_snap, false)


func set_layer_clip_below(lid: String, clip: bool) -> void:
	var idx := get_layer_index(lid)
	if idx <= 0 or bool(layers[idx]["clip_below"]) == clip:
		return
	var old_snap := _capture_layers_snapshot(false)
	layers[idx]["clip_below"] = clip
	_commit_layers_change(old_snap, false)


func move_layer(from_idx: int, to_idx: int) -> void:
	_ensure_layers_valid()
	if from_idx < 0 or from_idx >= layers.size():
		return
	var target := clampi(to_idx, 0, layers.size() - 1)
	if from_idx == target:
		return
	var old_snap := _capture_layers_snapshot(false)
	var moved: Dictionary = layers.pop_at(from_idx)
	layers.insert(target, moved)
	_ensure_layers_valid()
	_commit_layers_change(old_snap, false)


func merge_layer_down(lid: String) -> bool:
	_ensure_layers_valid()
	var idx := get_layer_index(lid)
	if idx <= 0:
		return false
	var target_id := str(layers[idx - 1]["id"])
	var old_snap := _capture_layers_snapshot(true)
	var lower_items: Array = []
	var upper_items: Array = []
	var other_items: Array = []
	for item in draw_order:
		if item is NoteImage and (item as NoteImage).is_pdf_document_page():
			other_items.append(item)
			continue
		var il := item_layer_id(item)
		if il == target_id:
			lower_items.append(item)
		elif il == lid:
			if item is Stroke:
				(item as Stroke).layer_id = target_id
			elif item is NoteImage:
				(item as NoteImage).layer_id = target_id
			elif item is NoteText:
				(item as NoteText).layer_id = target_id
			upper_items.append(item)
		else:
			other_items.append(item)
	draw_order = other_items + lower_items + upper_items
	strokes.clear()
	images.clear()
	texts.clear()
	for item in draw_order:
		if item is Stroke:
			strokes.append(item)
		elif item is NoteImage:
			images.append(item)
		elif item is NoteText:
			texts.append(item)
	layers.remove_at(idx)
	active_layer_id = target_id
	_ensure_layers_valid()
	_commit_layers_change(old_snap, true, true)
	return true


func flatten_layers() -> bool:
	_ensure_layers_valid()
	if layers.size() <= 1 and bool(layers[0]["visible"]) and is_equal_approx(float(layers[0]["opacity"]), 1.0) and int(layers[0]["blend_mode"]) == 0:
		return false
	var old_snap := _capture_layers_snapshot(true)
	var keep_order: Array = []
	for item in draw_order:
		if item is NoteImage and (item as NoteImage).is_pdf_document_page():
			keep_order.append(item)
	for ly: Dictionary in layers:
		var lid := str(ly["id"])
		if not is_layer_visible(lid):
			continue
		for item in draw_order:
			if item is NoteImage and (item as NoteImage).is_pdf_document_page():
				continue
			if item_layer_id(item) == lid:
				if item is Stroke:
					(item as Stroke).layer_id = DEFAULT_LAYER_ID
				elif item is NoteImage:
					(item as NoteImage).layer_id = DEFAULT_LAYER_ID
				elif item is NoteText:
					(item as NoteText).layer_id = DEFAULT_LAYER_ID
				keep_order.append(item)
	draw_order = keep_order
	strokes.clear()
	images.clear()
	texts.clear()
	for item in draw_order:
		if item is Stroke:
			strokes.append(item)
		elif item is NoteImage:
			images.append(item)
		elif item is NoteText:
			texts.append(item)
	layers = [_default_layer()]
	active_layer_id = DEFAULT_LAYER_ID
	_layer_seq = 1
	_commit_layers_change(old_snap, true, true)
	return true


func clear_layer(lid: String) -> bool:
	var ly := get_layer(lid)
	if ly.is_empty():
		return false
	if bool(ly.get("locked", false)):
		layer_blocked.emit("%s is locked" % ly["name"])
		return false
	var rm_set := {}
	for item in draw_order:
		if item is NoteImage and (item as NoteImage).is_pdf_document_page():
			continue
		if item_layer_id(item) == lid:
			rm_set[item] = true
	if rm_set.is_empty():
		return false
	var old_snap := _capture_layers_snapshot(true)
	_filter_remove_set(rm_set, true, true, true)
	_commit_layers_change(old_snap, true, true)
	return true


func solo_layer(lid: String) -> void:
	if get_layer_index(lid) < 0 or layers.size() <= 1:
		return
	var only_this := true
	for ly: Dictionary in layers:
		var is_this := (str(ly["id"]) == lid)
		if bool(ly["visible"]) != is_this:
			only_this = false
			break
	var old_snap := _capture_layers_snapshot(false)
	for ly: Dictionary in layers:
		ly["visible"] = true if only_this else (str(ly["id"]) == lid)
	_prune_selection_for_layer_state()
	_commit_layers_change(old_snap, false)


func move_selection_to_layer(lid: String) -> bool:
	if not _has_selection():
		return false
	var ly := get_layer(lid)
	if ly.is_empty():
		return false
	if bool(ly.get("locked", false)):
		layer_blocked.emit("%s is locked" % ly["name"])
		return false
	var old_snap := _capture_layers_snapshot(true)
	var changed := false
	for s: Stroke in selected_strokes:
		if s.layer_id != lid:
			s.layer_id = lid
			changed = true
	for img: NoteImage in selected_images:
		if not img.is_pdf_document_page() and img.layer_id != lid:
			img.layer_id = lid
			changed = true
	for txt: NoteText in selected_texts:
		if txt.layer_id != lid:
			txt.layer_id = lid
			changed = true
	if not changed:
		return false
	_commit_layers_change(old_snap, true, false)
	return true


# ---------------------------------------------------------------- How layers look, see layer_stack.gd

## The code both layer shaders have in common: what they need, and how a layer becomes a color.
static func layer_shader_parts() -> Array:
	const LAYER_DARK_GLSL := """
vec3 _l_hsl_to_rgb(float h, float d, float l_dark) {
	float c = min(d, 1.0 - abs(2.0 * l_dark - 1.0));
	float hp = mod(h * 6.0, 6.0);
	float x = c * (1.0 - abs(mod(hp, 2.0) - 1.0));
	vec3 rgb1 = vec3(0.0);
	if (hp < 1.0) rgb1 = vec3(c, x, 0.0);
	else if (hp < 2.0) rgb1 = vec3(x, c, 0.0);
	else if (hp < 3.0) rgb1 = vec3(0.0, c, x);
	else if (hp < 4.0) rgb1 = vec3(0.0, x, c);
	else if (hp < 5.0) rgb1 = vec3(x, 0.0, c);
	else rgb1 = vec3(c, 0.0, x);
	return clamp(rgb1 + vec3(l_dark - 0.5 * c), 0.0, 1.0);
}
vec3 _l_dark_adapt(vec3 rgb) {
	float cmax = max(rgb.r, max(rgb.g, rgb.b));
	float cmin = min(rgb.r, min(rgb.g, rgb.b));
	float d = cmax - cmin;
	float l = 0.5 * (cmax + cmin);
	float l_dark = mix(0.095, 0.935, 1.0 - l);
	if (d <= 0.0001) return vec3(l_dark);
	float h = 0.0;
	if (cmax == rgb.r) h = (rgb.g - rgb.b) / d + (rgb.g < rgb.b ? 6.0 : 0.0);
	else if (cmax == rgb.g) h = (rgb.b - rgb.r) / d + 2.0;
	else h = (rgb.r - rgb.g) / d + 4.0;
	h /= 6.0;
	float lift = d * smoothstep(0.18, 0.40, d) * smoothstep(0.08, 0.45, l_dark) * (1.0 - smoothstep(0.55, 0.85, l_dark)) * 0.14;
	l_dark = min(0.94, l_dark + lift);
	const vec3 SEEN = vec3(0.299, 0.587, 0.114);
	l_dark += max(0.0, min(0.5, 0.86 - 0.798 * dot(rgb, SEEN)) - dot(_l_hsl_to_rgb(h, d, l_dark), SEEN));
	return _l_hsl_to_rgb(h, d, min(0.94, l_dark));
}
"""
	const LAYER_UNIFORMS := """
uniform float glazed = 0.0;
uniform float live_mode = 0.0;
uniform float layer_opacity = 1.0;
uniform float dark_on = 0.0;
uniform float kept_on = 0.0;
uniform sampler2D kept_mask : filter_linear, repeat_disable;
uniform float clip_on = 0.0;
uniform sampler2D glazes : filter_linear, repeat_disable;
uniform sampler2D live_ink : filter_linear, repeat_disable;
uniform sampler2D clip_tex : filter_linear, repeat_disable;
uniform sampler2D clip_clear : filter_linear, repeat_disable;
uniform float clip_glazed = 0.0;
uniform sampler2D clip_under : filter_linear, repeat_disable;
uniform float clip_has_under = 0.0;
uniform sampler2D under_tex : filter_linear, repeat_disable;
uniform float has_under = 0.0;
"""
	const LAYER_RESOLVE := """
	vec4 _ls = texture(TEXTURE, UV);
	vec4 _lclear = vec4(0.0);
	if (glazed > 0.5) _lclear = texture(glazes, UV);
	if (live_mode > 0.5) {
		vec4 _lv = texture(live_ink, UV);
		if (live_mode > 1.5) {
			_lclear = _lv + _lclear * (1.0 - _lv.a);
		} else {
			_ls = _lv + _ls * (1.0 - _lv.a);
			_lclear *= 1.0 - _lv.a;
		}
	}
	if (_lclear.a > 0.002) {
		vec3 _seen = clear_seen(_lclear);
		_ls.rgb *= pigment_clear(_seen);
		float _least = min(_seen.r, min(_seen.g, _seen.b));
		float _part = (1.0 - _least) * (1.0 - _ls.a);
		if (_least < 0.999) _ls += vec4(pigment((_seen - _least) / (1.0 - _least)) * _part, _part);
	}
	if (_ls.a > 0.0005) _ls.rgb = pigment_color(_ls.rgb / _ls.a) * _ls.a;
	if (dark_on > 0.5 && _ls.a > 0.0005) {
		vec3 _own = clamp(_ls.rgb / _ls.a, 0.0, 1.0);
		vec3 _turned = _l_dark_adapt(_own);
		if (kept_on > 0.5) _turned = mix(_turned, _own, smoothstep(0.35, 0.65, texture(kept_mask, UV).r));
		_ls.rgb = _turned * _ls.a;
	}
	if (has_under > 0.5) _ls += texture(under_tex, UV) * (1.0 - _ls.a);
	float _clip_a = 1.0;
	if (clip_on > 0.5) {
		_clip_a = texture(clip_tex, UV).a;
		if (clip_has_under > 0.5) _clip_a = 1.0 - (1.0 - _clip_a) * (1.0 - texture(clip_under, UV).a);
		if (clip_glazed > 0.5) _clip_a = 1.0 - (1.0 - _clip_a) * (1.0 - texture(clip_clear, UV).a);
	}
	float _k = clamp(layer_opacity * _clip_a, 0.0, 1.0);
"""
	return [LAYER_UNIFORMS + Paint.Pigment.CODE + LAYER_DARK_GLSL, LAYER_RESOLVE]


func draw_highlight(n: Node2D, s: Stroke) -> void:
	if _sel_live_active and selected_strokes_map.has(s):
		return
	var turned := selection_drag_mode != 0 and selection_transform != Transform2D.IDENTITY and selected_strokes_map.has(s)
	if not _visible_world_rect().intersects(_transform_rect(s.bounds, selection_transform) if turned else s.bounds):
		return
	s.ensure_mesh()
	if s.has_geometry():
		n.draw_set_transform(-_render_origin() * zoom, 0.0, Vector2(zoom, zoom))
		n.draw_mesh(_shown(s.mesh), null, selection_transform if turned else Transform2D.IDENTITY, Color(_display_color(s.color), 1.0))


func draw_image_item(n: Node2D, img: NoteImage) -> void:
	if img.texture == null or (_sel_live_active and selected_images_map.has(img)):
		return
	var turned := selection_drag_mode != 0 and selection_transform != Transform2D.IDENTITY and selected_images_map.has(img)
	var b := img.get_bounds()
	if not _visible_world_rect().intersects(_transform_rect(b, selection_transform) if turned else b):
		return
	var to_screen := Transform2D(Vector2(zoom, 0.0), Vector2(0.0, zoom), -_render_origin() * zoom)
	n.draw_set_transform_matrix(to_screen * (selection_transform if turned else Transform2D.IDENTITY) * Transform2D(img.rotation, img.rect.get_center()))
	_draw_picture(n, img, Rect2(-img.rect.size * 0.5, img.rect.size))

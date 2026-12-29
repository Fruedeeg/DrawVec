extends RefCounted
## The windows for opening and saving files. The one of the system wherever there is one (on Linux through
## the desktop portal), otherwise the built-in one in the colors of the theme.

const Tuning := preload("res://tuning.gd")
const UiThemes := preload("res://ui_themes.gd")

static var _last := ""                   # the folder used last, for both kinds


static func has_system() -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)


## Shows a file dialog. Phones and tablets decide themselves, by what was set on it.
static func open(d: FileDialog, pal: Dictionary) -> void:
	if not OS.has_feature("mobile"):
		d.use_native_dialog = has_system() and Tuning.sys_files > 0.5
		if d.title == "" or d.title in ["Save a File", "Open a File", "Open File(s)", "Open a Directory", "Open a File or Directory"]:
			d.title = {FileDialog.FILE_MODE_SAVE_FILE: "Save", FileDialog.FILE_MODE_OPEN_DIR: "Choose a Folder"}.get(d.file_mode, "Open")
		if not d.has_meta("file_box"):
			d.set_meta("file_box", true)
			d.file_selected.connect(func(p: String): _last = p.get_base_dir())
			d.dir_selected.connect(func(p: String): _last = p)
			d.files_selected.connect(func(all: PackedStringArray):
				if not all.is_empty():
					_last = all[0].get_base_dir())
		# Not the folder of the app, where it would start otherwise.
		var to := _last if _last != "" and DirAccess.dir_exists_absolute(_last) else OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
		if to == "" or not DirAccess.dir_exists_absolute(to):
			to = OS.get_environment("HOME")
		if to != "" and DirAccess.dir_exists_absolute(to):
			var name := d.current_file
			d.current_dir = to
			d.current_file = name
		if not d.use_native_dialog:
			dress(d, pal)
			var win := d.get_tree().root.get_visible_rect().size
			d.min_size = Vector2i(minf(520.0, win.x - 40.0), minf(360.0, win.y - 80.0))
			d.popup_centered(Vector2i(minf(880.0, win.x - 60.0), minf(600.0, win.y - 100.0)))
			return
	d.popup_file_dialog()


static func _box(col: Color, rad: int, pad: float, rim := Color.TRANSPARENT, bw := 0) -> StyleBoxFlat:
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.bg_color = col
	sb.set_corner_radius_all(rad)
	sb.set_content_margin_all(pad)
	if bw > 0:
		sb.border_color = rim
		sb.set_border_width_all(bw)
	return sb


## Gives a dialog window the colors of the theme.
static func dress(d: Window, pal: Dictionary) -> void:
	var txt := Color(pal.get("text", Color.WHITE), 1.0)
	var acc := Color(pal.get("accent", Color.SKY_BLUE), 1.0)
	var back := Color(pal.get("win_bg", pal.get("hud_bg", Color(0.12, 0.14, 0.18))), 1.0)
	var rad := mini(int(pal.get("btn_radius", 6)), 10)
	var big := mini(int(pal.get("hud_radius", 10)), 14)
	var line := maxi(1, int(pal.get("border_w", 1)))
	var rim := Color(pal.get("border", Color(txt, 0.2)))
	var light := back.get_luminance() > 0.5
	var well := back.lerp(Color.WHITE if light else Color.BLACK, 0.55 if light else 0.22)
	var dim := Color(txt, 0.45)
	var on_acc := Color(0.1, 0.12, 0.16) if acc.get_luminance() > 0.62 else Color.WHITE
	var t := Theme.new()

	# The window itself: a frame with a title
	var frame := _box(back, big, 0.0, rim, line)
	frame.expand_margin_top = 38.0
	frame.expand_margin_left = line
	frame.expand_margin_right = line
	frame.expand_margin_bottom = line
	frame.shadow_color = Color(0, 0, 0, 0.3)
	frame.shadow_size = 14
	for k: String in ["embedded_border", "embedded_unfocused_border"]:
		t.set_stylebox(k, "Window", frame)
	t.set_color("title_color", "Window", txt)
	t.set_constant("title_height", "Window", 38)
	t.set_constant("close_h_offset", "Window", 28)
	t.set_constant("close_v_offset", "Window", 27)
	var cross := _tinted(UiIcons.get_icon("close", 16.0), txt)
	t.set_icon("close", "Window", cross)
	t.set_icon("close_pressed", "Window", cross)
	var inside := _box(back, 0, 12.0)
	inside.corner_radius_bottom_left = big
	inside.corner_radius_bottom_right = big
	t.set_stylebox("panel", "AcceptDialog", inside)
	t.set_constant("buttons_separation", "AcceptDialog", 10)

	t.set_color("font_color", "Label", txt)
	for kind: String in ["Button", "OptionButton", "MenuButton", "FlatButton"]:
		for k: String in ["font_color", "font_hover_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_focus_color"]:
			t.set_color(k, kind, txt)
		for k: String in ["font_pressed_color", "font_hover_pressed_color", "icon_pressed_color", "icon_hover_pressed_color"]:
			t.set_color(k, kind, txt)
		for k: String in ["font_disabled_color", "icon_disabled_color"]:
			t.set_color(k, kind, Color(txt, 0.3))
		var flat := kind == "FlatButton"
		t.set_stylebox("normal", kind, _box(Color.TRANSPARENT if flat else UiThemes.shade(pal, 1.4), rad, 6.0))
		t.set_stylebox("hover", kind, _box(UiThemes.shade(pal, 1.8, true), rad, 6.0))
		t.set_stylebox("pressed", kind, _box(Color(acc, 0.34), rad, 6.0))
		t.set_stylebox("disabled", kind, _box(Color.TRANSPARENT if flat else Color(txt, 0.05), rad, 6.0))
		t.set_stylebox("focus", kind, StyleBoxEmpty.new())

	t.set_stylebox("normal", "LineEdit", _box(well, rad, 6.0, Color(txt, 0.22), 1))
	t.set_stylebox("read_only", "LineEdit", _box(well, rad, 6.0, Color(txt, 0.12), 1))
	t.set_stylebox("focus", "LineEdit", _box(Color.TRANSPARENT, rad, 6.0, acc, 2))
	t.set_color("font_color", "LineEdit", txt)
	t.set_color("font_selected_color", "LineEdit", on_acc)
	t.set_color("selection_color", "LineEdit", acc)
	t.set_color("caret_color", "LineEdit", txt)
	t.set_color("font_placeholder_color", "LineEdit", dim)

	t.set_stylebox("panel", "ItemList", _box(well, rad, 6.0, Color(txt, 0.14), 1))
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("cursor", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("cursor_unfocused", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("hovered", "ItemList", _box(Color(txt, 0.08), rad, 4.0))
	for k: String in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		t.set_stylebox(k, "ItemList", _box(Color(acc, 0.34), rad, 4.0))
	for k: String in ["font_color", "font_hovered_color", "font_hovered_selected_color", "font_selected_color"]:
		t.set_color(k, "ItemList", txt)
	t.set_color("guide_color", "ItemList", Color.TRANSPARENT)
	t.set_constant("v_separation", "ItemList", 7)

	t.set_color("folder_icon_color", "FileDialog", acc.lerp(txt, 0.15))
	t.set_color("file_icon_color", "FileDialog", Color(txt, 0.75))
	t.set_color("file_disabled_color", "FileDialog", Color(txt, 0.3))
	for k: String in ["HSplitContainer", "VSplitContainer", "SplitContainer"]:
		t.set_stylebox("split_bar_background", k, StyleBoxEmpty.new())
		t.set_constant("separation", k, 10)
	for k: String in ["HSeparator", "VSeparator"]:
		var ln := StyleBoxLine.new()
		ln.color = Color(txt, 0.16)
		ln.vertical = k == "VSeparator"
		t.set_stylebox("separator", k, ln)
	d.theme = t
	if d is AcceptDialog:
		var ok: Button = (d as AcceptDialog).get_ok_button()
		ok.add_theme_stylebox_override("normal", _box(acc, rad, 6.0))
		ok.add_theme_stylebox_override("hover", _box(acc.lerp(on_acc, 0.12), rad, 6.0))
		for k: String in ["font_color", "font_hover_color", "font_focus_color"]:
			ok.add_theme_color_override(k, on_acc)
		ok.custom_minimum_size.x = 110
		if d is ConfirmationDialog:
			(d as ConfirmationDialog).get_cancel_button().custom_minimum_size.x = 110


# The close mark of a window can't be tinted, so it needs an image of its own.
static func _tinted(tex: Texture2D, col: Color) -> Texture2D:
	var img := tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		return tex
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			img.set_pixel(x, y, Color(col, img.get_pixel(x, y).a))
	var out := ImageTexture.create_from_image(img)
	out.set_size_override(Vector2i(tex.get_size()))
	return out

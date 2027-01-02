extends Control
## Shows that the app is working. A job that makes the user wait gets a card with a progress
## bar (and a way out); things that load by themselves get a small turning ring in the corner.
## Both appear only when it takes noticeably long.

const Tuning := preload("res://tuning.gd")

const DELAY := 0.25              # shorter jobs come and go without a card
const RING_DELAY := 0.45

var pal: Dictionary = {}
var speed := 1.0
var cancelled := false
var active := false

var _card: PanelContainer
var _title: Label
var _detail: Label
var _bar: ProgressBar
var _cancel: Button
var _since := 0
var _frac := -1.0
var _spin := 0.0
var _ring: Control
var _ring_text := ""
var _ring_since := 0
var _ring_wanted := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 400
	set_process(false)
	set_process_input(false)


func _ready() -> void:
	set_process(active or _ring_wanted)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring = Control.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.visible = false
	_ring.draw.connect(_draw_ring)
	add_child(_ring)


# ---------------------------------------------------------------- A job the user waits for

func begin(title: String, can_cancel := true) -> void:
	_build_card()
	active = true
	cancelled = false
	_since = Time.get_ticks_msec()
	_title.text = title
	_cancel.visible = can_cancel
	_cancel.disabled = false
	_cancel.text = "Cancel"
	step(-1.0, "")
	_card.visible = false
	move_to_front()
	set_process(true)
	set_process_input(true)


## done: 0..1, or below 0 while there is no telling how long it takes.
func step(done: float, detail := "") -> void:
	_frac = done
	_bar.visible = true
	_bar.indeterminate = done < 0.0
	if done >= 0.0:
		_bar.value = clampf(done, 0.0, 1.0) * 100.0
	_detail.text = detail


## Lets a frame through so the card moves. Returns false once the user has cancelled.
func tick(done: float, detail := "") -> bool:
	step(done, detail)
	await get_tree().process_frame
	return not cancelled


## For work that blocks: puts the card on screen before it starts.
func show_now(detail := "") -> void:
	step(-1.0, detail)
	_since = 0
	for i in 3:
		await get_tree().process_frame


func finish() -> void:
	active = false
	if _card != null:
		_card.visible = false
	queue_redraw()
	set_process(_ring_wanted)
	set_process_input(false)


func _build_card() -> void:
	if _card == null:
		_card = PanelContainer.new()
		_card.mouse_filter = Control.MOUSE_FILTER_STOP
		_card.custom_minimum_size.x = 340
		add_child(_card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		_card.add_child(v)
		_title = Label.new()
		_title.add_theme_font_size_override("font_size", 16)
		v.add_child(_title)
		_bar = ProgressBar.new()
		_bar.show_percentage = false
		_bar.custom_minimum_size.y = 8
		v.add_child(_bar)
		var row := HBoxContainer.new()
		v.add_child(row)
		_detail = Label.new()
		_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_detail.clip_text = true
		_detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_detail.add_theme_font_size_override("font_size", 13)
		_detail.modulate.a = 0.7
		row.add_child(_detail)
		_cancel = Button.new()
		_cancel.focus_mode = Control.FOCUS_NONE
		_cancel.custom_minimum_size = Vector2(84, 36)
		row.add_child(_cancel)
	var acc := Color(pal.get("accent", Color(0.42, 0.68, 1.0)), 1.0)
	var txt: Color = pal.get("text", Color.WHITE)
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.bg_color = Color(pal.get("hud_bg", Color(0.12, 0.14, 0.18)), 1.0)
	sb.border_color = pal.get("border", Color(1, 1, 1, 0.14))
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(int(pal.get("hud_radius", 10)))
	sb.set_content_margin_all(16)
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 16
	_card.add_theme_stylebox_override("panel", sb)
	for e in [["background", Color(txt, 0.14)], ["fill", acc]]:
		var b := UiIcons.smooth_stylebox(StyleBoxFlat.new())
		b.bg_color = e[1]
		b.set_corner_radius_all(UiIcons.soft(4))
		_bar.add_theme_stylebox_override(e[0], b)


# While a job runs nothing else may be touched: the canvas reads input on its own, so it is
# stopped here, before anything else sees it.
func _input(ev: InputEvent) -> void:
	if not active:
		return
	if ev is InputEventMouseButton or ev is InputEventScreenTouch:
		if ev.pressed and _card.visible and _cancel.visible and _cancel.get_global_rect().grow(6).has_point(ev.position):
			_ask_cancel()
	elif ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE and _cancel.visible:
		_ask_cancel()
	get_viewport().set_input_as_handled()


func _ask_cancel() -> void:
	cancelled = true
	_cancel.disabled = true
	_cancel.text = "Stopping"


func _process(dt: float) -> void:
	_spin = fposmod(_spin + dt * 5.0 * maxf(0.5, speed), TAU)
	if active and not _card.visible and Time.get_ticks_msec() - _since > DELAY * 1000.0:
		_card.visible = true
		_card.modulate.a = 0.0
		create_tween().tween_property(_card, "modulate:a", 1.0, 0.12)
		queue_redraw()
	if active and _card.visible:
		_card.reset_size()
		_card.position = ((size - _card.size) * Vector2(0.5, 0.42)).round()
	var show_ring := _ring_wanted and not active and Time.get_ticks_msec() - _ring_since > RING_DELAY * 1000.0
	if _ring.visible != show_ring:
		_ring.visible = show_ring
	if show_ring:
		_ring.queue_redraw()


func _draw() -> void:
	if active and _card != null and _card.visible:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.28))


# ---------------------------------------------------------------- Things loading on their own

func set_loading(on: bool, text := "") -> void:
	_ring_text = text
	if on == _ring_wanted:
		return
	_ring_wanted = on
	_ring_since = Time.get_ticks_msec()
	if not on:
		_ring.visible = false
	elif not active:
		move_to_front()
	set_process(active or on)


func place_ring(at: Vector2) -> void:
	_ring.position = at


func _draw_ring() -> void:
	var acc := Color(pal.get("accent", Color(0.42, 0.68, 1.0)), 1.0)
	var txt: Color = pal.get("text", Color.WHITE)
	var kind := roundi(Tuning.load_mark)
	# It comes slowly, so short waits show nothing at all.
	var a := clampf((Time.get_ticks_msec() - _ring_since - RING_DELAY * 1000.0) / 500.0, 0.0, 1.0)
	if kind == 2:
		var w := get_parent_area_size().x
		var at := fposmod(_spin / TAU + 0.0001 * Time.get_ticks_msec(), 1.0)
		var y := 48.0 - 1.0
		_ring.draw_rect(Rect2(-14.0 + (w + w * 0.2) * at - w * 0.2, y - 1.0, w * 0.2, 2.0), Color(acc, 0.55 * a))
		return
	if kind < 3:
		var ink := Color(0.5, 0.52, 0.56)
		_ring.draw_arc(Vector2(8, 26), 6.0, 0, TAU, 24, Color(ink, 0.16 * a), 1.6, true)
		_ring.draw_arc(Vector2(8, 26), 6.0, _spin, _spin + 1.7, 12, Color(ink, 0.6 * a), 1.6, true)
		return
	var f := get_theme_font("font", "Label")
	var tw := f.get_string_size(_ring_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x if _ring_text != "" else 0.0
	var w := 34.0 + (tw + 10.0 if tw > 0.0 else 0.0)
	var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	sb.bg_color = Color(pal.get("hud_bg", Color(0.12, 0.14, 0.18)), 0.8 * a)
	sb.set_corner_radius_all(17)
	_ring.draw_style_box(sb, Rect2(0, 0, w, 34))
	_ring.draw_arc(Vector2(17, 17), 7.5, 0, TAU, 28, Color(txt, 0.16 * a), 2.0, true)
	_ring.draw_arc(Vector2(17, 17), 7.5, _spin, _spin + 1.9, 14, Color(acc, 0.8 * a), 2.0, true)
	if tw > 0.0:
		_ring.draw_string(f, Vector2(33, 22), _ring_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(txt, 0.75 * a))

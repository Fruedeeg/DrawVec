extends Node
## Finger and Pencil scrolling for a ScrollContainer, with momentum.
## Godot only scrolls when the finger lands on an empty spot; here a drag may start on any
## button, slider or label. Once it is clearly a scroll, the control underneath is released
## without being triggered, and a slider that was touched gets its old value back.
## Every ScrollContainer gets one by itself, see note_workspace._on_any_node_added. A container that
## handles its input alone has the meta "own_scroll".

const Tuning := preload("res://tuning.gd")
const START_DIST_SLIDER := 16.0
const MIN_FLING := 90.0
const MAX_FLING := 5200.0

var scroll: ScrollContainer
var manual := false              # true: the owner feeds track()/release() itself
var mouse := false               # true: dragging with the mouse scrolls as well

var _down := false
var _touch_idx := -1
var _scrolling := false
var _rejected := false
var _start := Vector2.ZERO
var _start_scroll := 0
var _slider: Slider = null
var _slider_value := 0.0
var _vel := 0.0
var _last_y := 0.0
var _last_x := 0.0
var _last_usec := 0
var _fling := 0.0
var _pos := 0.0
var _side := false               # scrolling sideways
var _by_mouse := false           # pressed with a mouse, or with a pen, which looks like one on a computer
var _both := false               # can go both ways, so the first movement decides


static func attach(sc: ScrollContainer, p_manual := false) -> Node:
	if sc.has_node("TouchScroll"):
		var has: Node = sc.get_node("TouchScroll")
		if p_manual:
			has.manual = true
			has.set_process_input(false)
		return has
	var n: Node = new()
	n.name = "TouchScroll"
	n.scroll = sc
	n.manual = p_manual
	sc.add_child(n, false, Node.INTERNAL_MODE_BACK)
	return n


func _ready() -> void:
	set_process(false)
	set_process_input(not manual)


func is_scrolling() -> bool:
	return _scrolling


func is_flinging() -> bool:
	return _fling != 0.0


func stop() -> void:
	_fling = 0.0
	set_process(false)


func _input(event: InputEvent) -> void:
	if scroll == null or not scroll.is_visible_in_tree():
		_down = false
		_by_mouse = false
		if _scrolling:
			_scrolling = false
			if scroll != null:
				scroll.propagate_notification(Control.NOTIFICATION_SCROLL_END)
		return
	if event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		_mouse_input(event)
	elif Input.emulate_mouse_from_touch:
		# The emulated mouse stream reaches the controls first, so follow that one.
		if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press(event.position)
			else:
				_release()
		elif event is InputEventMouseMotion and event.device == InputEvent.DEVICE_ID_EMULATION:
			_move(event.position)
		elif event is InputEventScreenDrag and _scrolling:
			get_viewport().set_input_as_handled()
	else:
		if event is InputEventScreenTouch:
			if event.pressed and not _down:
				_touch_idx = event.index
				_press(event.position)
			elif not event.pressed and event.index == _touch_idx:
				_release()
		elif event is InputEventScreenDrag and event.index == _touch_idx:
			_move(event.position)


func _mouse_input(event: InputEventMouse) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press(event.position)
			_by_mouse = _down
		elif _by_mouse:
			_by_mouse = false
			_release()
	elif event is InputEventMouseMotion and _by_mouse:
		# A mouse reports no pressure, or all of it.
		var pen: bool = event.pressure > 0.0 and event.pressure < 0.9999 and not scroll.has_meta("pen_drags")
		if mouse or pen or _scrolling:
			_move(event.position)


func _range(side: bool) -> float:
	var bar: ScrollBar = scroll.get_h_scroll_bar() if side else scroll.get_v_scroll_bar()
	var mode := scroll.horizontal_scroll_mode if side else scroll.vertical_scroll_mode
	return 0.0 if mode == ScrollContainer.SCROLL_MODE_DISABLED else maxf(0.0, bar.max_value - bar.page)


func _press(p: Vector2) -> void:
	_down = false
	_by_mouse = false
	_scrolling = false
	if not scroll.get_global_rect().has_point(p):
		return
	for bar: ScrollBar in [scroll.get_v_scroll_bar(), scroll.get_h_scroll_bar()]:
		if bar.visible and bar.get_global_rect().grow(4.0).has_point(p):
			return
	var down := _range(false) > 0.0
	var across := _range(true) > 0.0
	if not down and not across:
		return
	if _keeps(scroll, p):
		return
	if _fling != 0.0:
		# This touch only stops the list; it must not press what happens to be there.
		get_viewport().set_input_as_handled()
	track_begin(p)
	_both = down and across
	_side = across and not down
	_start_scroll = _now()
	_down = true
	_rejected = false
	_slider = _slider_at(scroll, p)
	if _slider != null:
		_slider_value = _slider.value
	for ob: OptionButton in scroll.find_children("*", "OptionButton", true, false):
		ob.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE


# Something to draw on, like a curve, keeps every drag for itself.
func _keeps(root: Node, p: Vector2) -> bool:
	for ch in root.get_children():
		if ch is Control and (ch as Control).visible:
			if ch.has_meta("no_scroll") and (ch as Control).get_global_rect().has_point(p):
				return true
			if ch is ScrollContainer and (ch as Control).get_global_rect().has_point(p):
				var sb := (ch as ScrollContainer).get_v_scroll_bar()
				if sb != null and sb.max_value > sb.page:
					return true
			if _keeps(ch, p):
				return true
	return false


func _slider_at(root: Node, p: Vector2) -> Slider:
	for ch in root.get_children():
		if ch is Control and (ch as Control).visible:
			if ch is Slider and (ch as Control).get_global_rect().has_point(p):
				return ch
			var s := _slider_at(ch, p)
			if s != null:
				return s
	return null


func _move(p: Vector2) -> void:
	if not _down or _rejected:
		return
	if not _scrolling:
		var d := (p - _start).abs()
		if _both and maxf(d.x, d.y) > Tuning.list_start:
			_side = d.x > d.y and _slider == null
			_start_scroll = _now()
		var along := d.x if _side else d.y
		var off := d.y if _side else d.x
		if off > Tuning.list_start and off > along or _side and _slider != null:
			_rejected = true      # a slider or a gesture the other way
			return
		if along < (START_DIST_SLIDER if _slider != null else Tuning.list_start) or along < off * 1.2:
			return
		_scrolling = true
		_start = p
		scroll.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)
		if is_instance_valid(_slider) and _slider.value != _slider_value:
			_slider.value = _slider_value
	track(p)
	get_viewport().set_input_as_handled()


func _release() -> void:
	if not _down:
		return
	_down = false
	if _scrolling:
		scroll.propagate_notification(Control.NOTIFICATION_SCROLL_END)
		release()


## For owners that decide themselves what is a scroll and what is not.
func track_begin(p: Vector2) -> void:
	stop()
	_scrolling = false
	_start = p
	_side = false
	_start_scroll = _now()
	_vel = 0.0
	_last_y = p.y
	_last_x = p.x
	_last_usec = Time.get_ticks_usec()


func _now() -> int:
	return scroll.scroll_horizontal if _side else scroll.scroll_vertical


func _go(v: float) -> void:
	if _side:
		scroll.scroll_horizontal = maxi(0, roundi(v))
	else:
		scroll.scroll_vertical = maxi(0, roundi(v))


func track(p: Vector2) -> void:
	_scrolling = true
	_go(_start_scroll - (p.x - _start.x if _side else p.y - _start.y))
	var now := Time.get_ticks_usec()
	var dt := float(now - _last_usec) / 1000000.0
	if dt > 0.0005:
		_vel = lerpf(_vel, (_last_x - p.x if _side else _last_y - p.y) / dt, clampf(dt * 28.0, 0.15, 0.9))
		_last_y = p.y
		_last_x = p.x
		_last_usec = now


func release() -> void:
	_scrolling = false
	# A finger that rested before lifting does not throw the list. On slow devices a frame
	# can take that long by itself.
	var rest := maxf(70000.0, get_process_delta_time() * 2.5e6)
	if float(Time.get_ticks_usec() - _last_usec) > rest or absf(_vel) < MIN_FLING:
		return
	_fling = clampf(_vel, -MAX_FLING, MAX_FLING)
	_pos = _now()
	set_process(true)


func _process(delta: float) -> void:
	if _fling == 0.0:
		set_process(false)
		return
	var dt := minf(delta, 0.05)
	_pos += _fling * dt
	_fling *= exp(-Tuning.list_friction * dt)
	var top := _range(_side)
	_go(clampf(_pos, 0.0, top))
	if _pos <= 0.0 or _pos >= top or absf(_fling) < 14.0:
		stop()

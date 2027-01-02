extends PanelContainer
## Practising with tape: goes from one covered answer to the next. What was known comes back after a longer and longer
## break, what was not known comes back in the same round. How it went is kept with the tape itself ("box" and "due" in
## its look), so it moves, copies and syncs with the note.

const Motion := preload("res://motion.gd")
const PageAids := preload("res://page_aids.gd")

## Days until an answer is asked for again, after it was known once, twice and so on
const BREAKS := [1, 3, 7, 16, 35, 90, 180]
const NEAR := 1.3                        # tape on lines closer than this many heights belongs to one answer

signal closed
signal next_asked(folder: String, title: String)

static var mixed := false

var c: Control
var _row: HBoxContainer
var _count: Label
var _say: Label
var _show_it: Button
var _again: Button
var _knew: Button
var _once_more: Button
var _onward: Button
var next_note := Callable()               # () -> [folder, title, how many] of another note with something due, or empty
var _mix: Button
var _ring: Control
var _todo: Array = []                    # the answers still to come, each a list of tapes
var _now: Array = []
var _open := false                       # the answer is uncovered
var _known := 0
var _missed := {}                        # first tape of each answer that was not known in this round
var _asked := 0
var _ahead := false                      # practising what is not due yet
var _seen_view := []


# ---------------------------------------------------------------- What is asked when

## The day it is, counted from 1970. A day ends at three in the morning, for those who study late.
static func today() -> int:
	return int(floorf((Time.get_unix_time_from_system() + Time.get_time_zone_from_system()["bias"] * 60.0) / 86400.0 - 0.125))


static func due_of(s: Stroke) -> int:
	return int(s.look.get("due", 0))


## The answers of a page full of tape: pieces on lines right below each other belong together. In reading order.
static func answers(tapes: Array) -> Array:
	var list := tapes.filter(func(s: Stroke) -> bool: return s.points.size() > 1)
	list.sort_custom(func(a: Stroke, b: Stroke) -> bool: return a.bounds.position.y < b.bounds.position.y)
	var group := PackedInt32Array()
	group.resize(list.size())
	for i in list.size():
		group[i] = i
	for i in list.size():
		var a: Stroke = list[i]
		var tall: float = a.widths[0]
		for j in range(i + 1, list.size()):
			var b: Stroke = list[j]
			if b.bounds.position.y > a.bounds.end.y + tall * NEAR:
				break
			if _belong(a, b):
				var from := group[j]
				var to := group[i]
				if from != to:
					for k in list.size():
						if group[k] == from:
							group[k] = to
	var by := {}
	var out: Array = []
	for i in list.size():
		if not by.has(group[i]):
			by[group[i]] = []
			out.append(by[group[i]])
		by[group[i]].append(list[i])
	# Beside each other counts as one line, read from the left.
	out.sort_custom(func(a: Array, b: Array) -> bool:
		var p: Rect2 = a[0].bounds
		var q: Rect2 = b[0].bounds
		if absf(p.get_center().y - q.get_center().y) < minf(p.size.y, q.size.y) * 0.5:
			return p.position.x < q.position.x
		return p.get_center().y < q.get_center().y
	)
	return out


# Lines of one answer are about as thick, lie below each other and share a good part of their width.
# The color tells answers apart that are close to each other.
static func _belong(a: Stroke, b: Stroke) -> bool:
	var wa: float = a.widths[0]
	var wb: float = b.widths[0]
	if a.color.to_html(false) != b.color.to_html(false) or maxf(wa, wb) > minf(wa, wb) * 1.5:
		return false
	var p := a.bounds
	var q := b.bounds
	if p.size.y > wa * 2.0 or q.size.y > wb * 2.0:
		return false                         # slanted or upright tape stands for itself
	var apart := absf(p.get_center().y - q.get_center().y)
	var over := minf(p.end.x, q.end.x) - maxf(p.position.x, q.position.x)
	return apart > wa * 0.5 and apart < wa * (1.0 + NEAR * 0.5) and over > 0.3 * minf(p.size.x, q.size.x)


## For the file of the note: the day each answer is due, 0 for those that were never asked.
## Empty as long as nobody practised here.
static func days(strokes: Array) -> Array:
	var tapes: Array = []
	for s: Stroke in strokes:
		if not s.look.is_empty() and s.look.has("tape") and not s.hidden:
			tapes.append(s)
	if tapes.is_empty() or not tapes.any(func(s: Stroke) -> bool: return due_of(s) > 0):
		return []
	return answers(tapes).map(func(a: Array) -> int: return due_of(a[0]))


## How many of them are to be asked today
static func count_due(list: Array) -> int:
	var t := today()
	return list.filter(func(d: Variant) -> bool: return int(d) <= t).size()


static func in_days(n: int) -> String:
	if n <= 0:
		return "today"
	if n == 1:
		return "tomorrow"
	if n < 14:
		return "in %d days" % n
	return "in %d weeks" % roundi(n / 7.0) if n < 60 else "in %d months" % roundi(n / 30.0)


# ---------------------------------------------------------------- The bar

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	add_child(_row)
	_count = Label.new()
	_count.custom_minimum_size.x = 62
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.modulate.a = 0.7
	_row.add_child(_count)
	_say = Label.new()
	_row.add_child(_say)
	_again = _button("rotate_ccw", "Not Yet", "Ask again in this round (1)", grade.bind(false))
	_show_it = _button("eye", "Show Answer", "Or tap the tape (Space)", reveal)
	_knew = _button("check", "Knew It", "(2 or Space)", grade.bind(true))
	_once_more = _button("rotate_cw", "Practice All", "Also what is not due yet", func(): _begin(true))
	_onward = _button("chevron_right", "Next Note", "", func() -> void:
		var n: Array = next_note.call()
		if not n.is_empty():
			next_asked.emit(n[0], n[1])
	)
	_mix = _button("swap", "", "Mixed order", func():
		mixed = _mix.button_pressed
		if not _now.is_empty():
			_order()
			_tell()
	)
	_mix.toggle_mode = true
	_button("close", "", "Close (Esc)", close)
	_ring = Control.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_ring)


func _button(icon: String, text: String, tip: String, what: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(40 if text == "" else 112, 40)
	b.tooltip_text = tip
	UiIcons.apply_button_icon(b, icon, 16.0, text)
	b.pressed.connect(what)
	_row.add_child(b)
	return b


func _ready() -> void:
	set_process(visible)


func open(canvas: Control) -> void:
	if c != null and c != canvas:
		_leave()
	c = canvas
	if _ring.get_parent() == null:
		get_parent().add_child(_ring)
		get_parent().move_child(_ring, get_index())
	_mix.set_pressed_no_signal(mixed)
	visible = true
	_ring.visible = true
	_begin(false)
	set_process(true)
	Motion.fade_in(self, Motion.NORMAL, 0.25)


func close() -> void:
	if not visible:
		return
	visible = false
	set_process(false)
	_leave()
	closed.emit()


func _exit_tree() -> void:
	if _ring != null and is_instance_valid(_ring) and _ring.get_parent() == null:
		_ring.free()


func _leave() -> void:
	_todo = []
	_now = []
	if is_instance_valid(_ring):
		_ring.visible = false
	c = null


func _tapes() -> Array:
	return c.aids.tapes().filter(func(s: Stroke) -> bool: return not s.hidden)


func _alive() -> bool:
	return c != null and is_instance_valid(c) and not c._is_disposed


func _begin(everything: bool) -> void:
	_known = 0
	_asked = 0
	_missed = {}
	_ahead = everything
	_now = []
	_todo = []
	if not _alive():
		return
	var all := answers(_tapes())
	var t := today()
	for a: Array in all:
		if everything or due_of(a[0]) <= t:
			_todo.append(a)
	if not _todo.is_empty():
		_turn(_tapes(), true)
		_order()
		_next()
	else:
		_tell()


func _order() -> void:
	if mixed:
		_todo.shuffle()
	else:
		var place := {}
		var all := answers(_tapes())
		for i in all.size():
			place[all[i][0]] = i
		_todo.sort_custom(func(a: Array, b: Array) -> bool:
			var x: int = place.get(a[0], 0) + (100000 if _missed.has(a[0]) else 0)
			return x < int(place.get(b[0], 0)) + (100000 if _missed.has(b[0]) else 0)
		)


# Covering and uncovering is not something to undo here, and neither is how well it went.
func _turn(list: Array, covers: bool) -> void:
	var change: Array = []
	for s: Stroke in list:
		if PageAids.is_tape(s) and (int(s.look["tape"]) == 1) != covers:
			change.append([s, s.look, PageAids.turned(s, covers)])
	_wear(change)


func _wear(change: Array) -> void:
	if change.is_empty():
		return
	c._refresh_erase_mask(c._set_looks(change, 2))
	c._content_dirty = true


# Tape that was removed in the meantime is not asked for.
func _still_there(a: Array) -> Array:
	return a.filter(func(s: Stroke) -> bool: return c.strokes.has(s) and PageAids.is_tape(s))


func _next() -> void:
	_open = false
	_now = []
	while not _todo.is_empty() and _now.is_empty():
		_now = _still_there(_todo.pop_front())
	if not _now.is_empty():
		_asked += 1
		_turn(_now, true)
		_go()
	else:
		c.save_notes(true)
	_tell()


func reveal() -> void:
	if _now.is_empty() or _open:
		return
	_turn(_now, false)
	_open = true
	_tell()


func grade(good: bool) -> void:
	if _now.is_empty() or not _open or not _alive():
		return
	var s: Stroke = _now[0]
	var box := int(s.look.get("box", 0))
	var t := today()
	var due := due_of(s)
	if not good:
		box = 0
		due = t
		_missed[s] = true
		_todo.append(_now)
	else:
		_known += 1
		if _missed.has(s):
			# Known at the second try: back tomorrow.
			due = t + BREAKS[0]
			box = 1
			_missed.erase(s)
		elif due <= t:
			due = t + BREAKS[mini(box, BREAKS.size() - 1)]
			box = mini(box + 1, BREAKS.size())
	_wear(_now.map(func(x: Stroke) -> Array: return [x, x.look, PageAids.turned(x, true, box, due)]))
	_next()


func _tell() -> void:
	var asking := not _now.is_empty()
	_show_it.visible = asking and not _open
	_again.visible = asking and _open
	_knew.visible = asking and _open
	_mix.visible = asking
	_count.visible = asking
	_say.visible = not asking
	var n: Array = next_note.call() if not asking and next_note.is_valid() else []
	_onward.visible = not n.is_empty()
	if _onward.visible:
		_onward.text = "Next: %s (%d)" % [str(n[1]).left(24), n[2]]
	_once_more.visible = not asking and _alive() and not _tapes().is_empty()
	if asking:
		_count.text = "%d left" % (_todo.size() + 1)
		if _open:
			var s: Stroke = _now[0]
			var box := int(s.look.get("box", 0))
			if _missed.has(s):
				_knew.tooltip_text = "Comes back tomorrow (2 or Space)"
			elif due_of(s) <= today():
				_knew.tooltip_text = "Comes back %s (2 or Space)" % in_days(BREAKS[mini(box, BREAKS.size() - 1)])
			else:
				_knew.tooltip_text = "Stays due %s (2 or Space)" % in_days(due_of(s) - today())
	elif _alive():
		var all := answers(_tapes())
		if all.is_empty():
			_say.text = "Cover answers with tape first, then practice them here"
		else:
			var soon := 1 << 40
			for a: Array in all:
				soon = mini(soon, due_of(a[0]))
			_say.text = ("Well done. " if _known > 0 else "") + "Nothing left for today, the next comes back %s" % in_days(soon - today())
	_place.call_deferred()


func _place() -> void:
	if not visible or not _alive() or get_parent() == null:
		return
	reset_size()
	var room: Control = get_parent()
	var w := get_combined_minimum_size()
	var left: float = c.global_position.x - room.global_position.x
	position = Vector2(clampf(left + (c.size.x - w.x) * 0.5, 8.0, maxf(8.0, room.size.x - w.x - 8.0)), maxf(8.0, room.size.y - w.y - lift)).round()
	_ring.queue_redraw()


var lift := 24.0                         # room at the lower edge, for a toolbar that is there


func _box_of(list: Array) -> Rect2:
	var r: Rect2 = list[0].bounds
	for s: Stroke in list:
		r = r.merge(s.bounds)
	return r


func _go() -> void:
	var r := _box_of(_now)
	var see := Rect2(c.origin, c.view_px / c.zoom).grow_individual(-24.0 / c.zoom, -c.view_px.y * 0.2 / c.zoom, -24.0 / c.zoom, -c.view_px.y * 0.25 / c.zoom)
	if see.encloses(r):
		return
	var to: Vector2 = c.origin
	if r.position.x < see.position.x or r.end.x > see.end.x:
		to.x = r.get_center().x - c.view_px.x * 0.5 / c.zoom
	to.y = r.get_center().y - c.view_px.y * 0.45 / c.zoom
	c.animate_view_to(to, c.zoom)


func _process(_d: float) -> void:
	if not visible:
		set_process(false)
		return
	if not _alive() or not c.visible:
		close()
		return
	if not _now.is_empty():
		if not _open and _now.any(func(s: Stroke) -> bool: return int(s.look.get("tape", 1)) == 2):
			# Somebody tapped the tape itself.
			reveal()
			_open = true
			_tell()
		elif _still_there(_now).is_empty():
			_next()
	var view := [c.origin, c.zoom, c.global_position, c.size]
	if view != _seen_view:
		if _seen_view.is_empty() or view[3] != _seen_view[3] or view[2] != _seen_view[2]:
			_place()
		_seen_view = view
		_ring.queue_redraw()


func _draw_ring() -> void:
	if _now.is_empty() or not _alive():
		return
	_ring.position = c.global_position - (get_parent() as Control).global_position
	_ring.size = c.size
	_ring.clip_contents = true
	var r := _box_of(_now).grow(5.0 / c.zoom)
	var a: Vector2 = c.to_screen(r.position)
	var b: Vector2 = c.to_screen(r.end)
	var k: float = c.size.x / maxf(1.0, c.view_px.x)
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = ring
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.anti_aliasing = true
	_ring.draw_style_box(box, Rect2(a * k, (b - a) * k))


var ring := Color("3b82f6")


func _unhandled_key_input(ev: InputEvent) -> void:
	key(ev)


## Returns whether the key was for practising.
func key(ev: InputEvent) -> bool:
	if not visible or not _alive() or c._is_editing_text() or not ev is InputEventKey or not ev.pressed or ev.echo or ev.is_command_or_control_pressed() or ev.alt_pressed:
		return false
	match ev.keycode:
		KEY_ESCAPE:
			close()
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			if _now.is_empty():
				return false
			if _open:
				grade(true)
			else:
				reveal()
		KEY_1, KEY_KP_1:
			if not _open:
				return false
			grade(false)
		KEY_2, KEY_KP_2:
			if not _open:
				return false
			grade(true)
		_:
			return false
	get_viewport().set_input_as_handled()
	return true

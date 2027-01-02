extends RefCounted
## Tapping twice with the pen, and holding it still on the page. Both leave no mark behind:
## what the pen drew, rubbed out or let go of on the way is taken back first.

const Motion := preload("res://motion.gd")
const TAP_MS := 260                      # a longer touch is a short line, not a tap
const BETWEEN_MS := 320
const NEAR := 16.0                       # closer than the two dots of an umlaut in most hands
const QUIET_MS := 300                    # dots set while writing come sooner than this after the last letter
const STILL := 8.0

var c: InkCanvas
var twice := ""                          # what tapping twice does, "" for nothing
var rest := ""                           # what holding still does
var rest_s := 0.5
var fired := false                       # holding did something: the rest of this touch counts for nothing

var _on := false
var _no := 0
var _at := Vector2.ZERO
var _msec := 0
var _frame := 0
var _far := 0.0
var _quiet := false
var _lift := -10000
var _was := {}                           # what there was to undo and redo before this touch
var _first := {}                         # the first of two taps


func _init(canvas: InkCanvas) -> void:
	c = canvas


func down(p: Vector2) -> void:
	fired = false
	_on = false
	if twice == "" and rest == "" or c._is_editing_text() or c.space_down or c._has_selection() and c._on_selection(p):
		_first = {}
		return
	_on = true
	_no += 1
	_at = p
	_msec = Time.get_ticks_msec()
	_frame = Engine.get_process_frames()
	_far = 0.0
	_quiet = _msec - _lift >= QUIET_MS
	_was = {"undo": c.undo_stack.back() if not c.undo_stack.is_empty() else null, "redo": c.redo_stack.duplicate()}
	if rest != "" and c.is_inside_tree():
		c.get_tree().create_timer(rest_s).timeout.connect(_rested.bind(_no))


func moved(p: Vector2) -> void:
	if _on:
		_far = maxf(_far, p.distance_to(_at))


## After the canvas has finished whatever the touch did
func up(p: Vector2) -> void:
	var now := Time.get_ticks_msec()
	moved(p)
	# A frame that takes long (the first use of a tool) must not turn a tap into a long touch.
	var brief := now - _msec < TAP_MS or now - _msec < 700 and Engine.get_process_frames() - _frame < 8
	var tap := _on and brief and _far < STILL and twice != "" and c.current_tool != c.Tool.TEXT and c.selection_drag_mode == 0
	_on = false
	if tap and not _first.is_empty() and _msec - int(_first["msec"]) < BETWEEN_MS and p.distance_to(_first["at"]) < NEAR:
		var was: Dictionary = _first["was"]
		_first = {}
		_lift = -10000
		_take_back(was)
		c._run_tap(twice, p)
		return
	_first = {"at": p, "msec": now, "was": _was} if tap and _quiet else {}
	_lift = now


## The touch was broken off, by a second finger for example.
func drop() -> void:
	_on = false


func _rested(no: int) -> void:
	if not is_instance_valid(c) or not c.is_inside_tree() or not c.is_visible_in_tree():
		return
	if no != _no or not _on or _far > STILL or c.selection_drag_mode != 0 and not c.vspace_active or c._shape_snapped:
		return
	_on = false
	_first = {}
	_lift = -10000
	fired = true
	var idx := c._stylus_touch_idx
	c._cancel_live_drawing()
	c._stylus_touch_idx = idx            # still down: its lifting is waited for
	_take_back(_was)
	Motion.buzz(12)
	c._run_tap(rest, _at)
	c._refresh()


func _take_back(was: Dictionary) -> void:
	for i in 3:
		if c.undo_stack.is_empty() or was["undo"] != null and is_same(c.undo_stack.back(), was["undo"]):
			break
		c.undo()
	c.redo_stack.assign(was["redo"])

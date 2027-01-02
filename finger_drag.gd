extends RefCounted
## Gestures with several fingers: dragging three or four of them does what was chosen for it, and so does
## resting two or more. Two fingers that move belong to moving and zooming, this never touches those.

## Continuous things a drag can change. The amount is counted in pixels.
const DRAGS := [["", "Move and Zoom"], ["size", "Tool Size"], ["opacity", "Opacity"], ["zoom", "Zoom"], ["turn", "Rotate Canvas"], ["scroll", "Scroll Fast"], ["undo", "Undo and Redo"], ["color", "Next Color"], ["preset", "Next Size Preset"],
	["tip", "Tip Angle"], ["layer", "Next Layer"], ["tab", "Next Note"], ["page", "Next Page"]]
const KEYS := {"gesture_drag3_h": "size", "gesture_drag3_v": "", "gesture_drag4_h": "", "gesture_drag4_v": "", "gesture_drag5_h": "", "gesture_drag5_v": "", "gesture_rest2": "", "gesture_rest3": "", "gesture_rest4": ""}

signal dragged(what: String, phase: int, px: float, at: Vector2)     # phase: 0 begins, 1 goes on, 2 ends
signal rested(what: String, at: Vector2)

var chosen := KEYS.duplicate()
var count := 0                           # fingers of this gesture
var kind := ""                           # what is going on, "rest" while resting fingers have done their thing
var _free := false                       # decided: this one moves the page
var _way := Vector2.ZERO                 # how far the fingers went, on average
var _across := true
var _at := Vector2.ZERO
var _turn := 0                           # which touch this is, for timers that come late


func _drag(axis: String) -> String:
	return str(chosen.get("gesture_drag%d_%s" % [clampi(count, 3, 5), axis], ""))


func down(n: int, at: Vector2, tree: SceneTree, hold: float) -> void:
	if n < 2:
		cancel()
		return
	if kind != "":
		return
	count = n
	_at = at
	_way = Vector2.ZERO
	_free = false
	_turn += 1
	var what := str(chosen.get("gesture_rest%d" % n, ""))
	if what == "":
		return
	var mine := _turn
	tree.create_timer(maxf(0.35, hold)).timeout.connect(func():
		if _turn == mine and kind == "" and not _free and _way.length() < 9.0:
			kind = "rest"
			rested.emit(what, _at)
	)


## Whether the gesture keeps this movement for itself.
func moved(by: Vector2) -> bool:
	if kind == "rest":
		return true
	if count < 2 or _free:
		return false
	_way += by / count
	if kind != "":
		dragged.emit(kind, 1, _way.x if _across else -_way.y, _at)
		return true
	if count < 3 or (_drag("h") == "" and _drag("v") == ""):
		return false
	if _way.length() < 14.0:
		return true
	_across = absf(_way.x) >= absf(_way.y)
	kind = _drag("h" if _across else "v")
	if kind == "":
		_free = true
		return false
	_way = Vector2.ZERO
	dragged.emit(kind, 0, 0.0, _at)
	return true


## A finger was lifted, left: how many still rest. True as long as the gesture is not over for all of them.
func up(left: int) -> bool:
	_turn += 1
	if kind == "":
		count = left
		if left < 2:
			_way = Vector2.ZERO
			_free = false
		return false
	if left == 0:
		cancel()
	return true


func cancel() -> void:
	_turn += 1
	var was := kind
	kind = ""
	count = 0
	_free = false
	if was != "" and was != "rest":
		dragged.emit(was, 2, _way.x if _across else -_way.y, _at)

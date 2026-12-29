extends Container
## A titled group of settings that can be folded down to its title.

signal folded_changed

var box: VBoxContainer                   # the title first, then the settings
var look: StyleBoxFlat
var title := ""
var folds := false
var folded := false:
	set(v):
		folded = v
		_mark()
		update_minimum_size()
		queue_sort()
var _head: Button


func setup(name_: String, sb: StyleBoxFlat, can_fold: bool) -> void:
	title = name_
	look = sb
	folds = can_fold and name_ != ""
	clip_contents = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.minimum_size_changed.connect(update_minimum_size)
	add_child(box)
	if not folds:
		return
	_head = Button.new()
	_head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_head.focus_mode = Control.FOCUS_NONE
	_head.set_meta("small", true)
	_head.set_meta("fold", true)
	_head.add_theme_font_size_override("font_size", 14)
	_head.add_theme_constant_override("h_separation", 8)
	_head.custom_minimum_size.y = 34 if UiIcons.touch_ui() else 28
	for st in ["normal", "hover", "pressed"]:
		_head.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_head.pressed.connect(func():
		folded = not folded
		folded_changed.emit()
	)
	box.add_child(_head)
	_mark()


func _mark() -> void:
	if _head != null:
		UiIcons.apply_button_icon(_head, "chevron_right" if folded else "chevron_down", 13.0, title)
		_head.modulate.a = 0.85 if folded else 1.0


func _edge() -> Vector2:
	return look.get_minimum_size() if look != null else Vector2.ZERO


func _get_minimum_size() -> Vector2:
	if box == null:
		return Vector2.ZERO
	var m := box.get_combined_minimum_size()
	if folded and _head != null:
		# Just high enough that nothing of what is below the title shows.
		return Vector2(m.x + _edge().x, _head.get_combined_minimum_size().y + 8.0)
	return m + _edge()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN and box != null:
		var at := Vector2(look.content_margin_left, look.content_margin_top) if look != null else Vector2.ZERO
		if folded:
			at.y = 4.0
		fit_child_in_rect(box, Rect2(at, Vector2(size.x - _edge().x, maxf(box.get_combined_minimum_size().y, size.y - _edge().y))))
	elif what == NOTIFICATION_DRAW and look != null:
		draw_style_box(look, Rect2(Vector2.ZERO, size))

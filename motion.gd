extends RefCounted
## One place for all interface motion, so everything in the app moves the same way:
## short, eased out, and never in the way of the next tap. `enabled` is the user's
## "Animations" setting; with it off every call jumps straight to the end state.

const Tuning := preload("res://tuning.gd")
const QUICK := 0.11
const NORMAL := 0.17
const SLOW := 0.26

static var enabled := true
static var haptics := true          # "Vibrate on Touch"
static var speed := 1.0             # from the "Animation Speed" slider


static func _fresh_tween(c: Node, key: String) -> Tween:
	var meta := "_motion_" + key
	if c.has_meta(meta):
		var old: Variant = c.get_meta(meta)
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	var tw := c.create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_speed_scale(speed)
	c.set_meta(meta, tw)
	return tw


## Moves a number from one value to another, for things that draw themselves.
static func run(c: Node, key: String, from: float, to: float, step: Callable) -> void:
	_fresh_tween(c, key).tween_method(step, from, to, NORMAL)


## Makes a floating panel pop in from its button whenever it becomes visible.
static func attach_popup(p: Control) -> void:
	if p == null or p.has_meta("_motion_popup"):
		return
	p.set_meta("_motion_popup", true)
	p.set_meta("_motion_shown", p.visible)
	p.visibility_changed.connect(func():
		var was: bool = p.get_meta("_motion_shown", false)
		p.set_meta("_motion_shown", p.visible)
		if p.visible and not was and p.is_visible_in_tree():
			pop_in(p)
	)


## Where the next pop_in() should grow from, in global coordinates.
static func set_origin(p: Control, global_point: Vector2) -> void:
	p.set_meta("_motion_origin", global_point)


static func pop_in(p: Control) -> void:
	if not enabled:
		p.scale = Vector2.ONE
		p.modulate.a = 1.0
		return
	p.modulate.a = 0.0
	var tw := _fresh_tween(p, "pop")
	tw.tween_callback(func():
		# Laid out by now, so the pivot can sit at the edge nearest to the button.
		if p.has_meta("_motion_origin"):
			var g: Vector2 = p.get_meta("_motion_origin")
			p.pivot_offset = (g - p.global_position).clamp(Vector2.ZERO, p.size)
		else:
			p.pivot_offset = p.size * 0.5
		p.scale = Vector2(0.95, 0.95)
	)
	tw.tween_property(p, "modulate:a", 1.0, QUICK)
	tw.parallel().tween_property(p, "scale", Vector2.ONE, NORMAL)


static func fade_in(c: CanvasItem, dur := NORMAL, from := 0.0) -> void:
	if not enabled:
		c.modulate.a = 1.0
		return
	c.modulate.a = from
	_fresh_tween(c, "fade").tween_property(c, "modulate:a", 1.0, dur)


## Press feedback for cards and tiles: they give a little under the finger.
static func press(c: Control, down: bool) -> void:
	if not enabled:
		c.scale = Vector2.ONE
		return
	c.pivot_offset = c.size * 0.5
	_fresh_tween(c, "press").tween_property(c, "scale", Vector2.ONE * (1.0 - 0.03 * Tuning.ui_press) if down else Vector2.ONE, QUICK if down else NORMAL)


static func slide_in_x(c: Control, from_offset: float) -> void:
	if not enabled:
		return
	var x := c.position.x
	c.position.x = x + from_offset
	c.modulate.a = 0.0
	var tw := _fresh_tween(c, "slide")
	tw.tween_property(c, "position:x", x, NORMAL)
	tw.parallel().tween_property(c, "modulate:a", 1.0, NORMAL)


## Lets a control that was just moved to its new place travel there from where it was.
static func glide_from(c: Control, old_pos: Vector2) -> void:
	if not enabled:
		return
	var to := c.position
	c.position = old_pos
	_fresh_tween(c, "glide").tween_property(c, "position", to, SLOW)


static func is_gliding(c: Control) -> bool:
	var t: Variant = c.get_meta("_motion_glide") if c.has_meta("_motion_glide") else null
	return t is Tween and is_instance_valid(t) and (t as Tween).is_running()


static func stop_glide(c: Control) -> void:
	if c.has_meta("_motion_glide"):
		var t: Variant = c.get_meta("_motion_glide")
		if t is Tween and (t as Tween).is_valid():
			(t as Tween).kill()



static func buzz(ms := 12) -> void:
	if haptics:
		Input.vibrate_handheld(maxi(1, roundi(ms * Tuning.buzz)))

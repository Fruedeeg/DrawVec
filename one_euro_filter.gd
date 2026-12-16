class_name OneEuroFilter
extends RefCounted

var min_cutoff := 1.2    # Hz; lower = stronger smoothing at slow speeds
var beta := 0.04         # higher = less latency when moving fast
var d_cutoff := 1.0

var _x := Vector2.ZERO
var _dx := Vector2.ZERO
var _has := false
var _last_time_usec := 0


func reset(p: Vector2) -> void:
	_x = p
	_dx = Vector2.ZERO
	_has = true
	_last_time_usec = Time.get_ticks_usec()


func _alpha(cutoff: float, dt: float) -> float:
	var tau := 1.0 / (TAU * maxf(cutoff, 0.0001))
	return 1.0 / (1.0 + tau / dt)


func filter(p: Vector2) -> Vector2:
	if not _has:
		reset(p)
		return p

	var now := Time.get_ticks_usec()
	var dt := clampf(float(now - _last_time_usec) / 1_000_000.0, 0.001, 0.05)
	_last_time_usec = now

	var dx := (p - _x) / dt
	_dx = _dx.lerp(dx, _alpha(d_cutoff, dt))
	var speed := _dx.length()
	var cutoff := min_cutoff + beta * speed
	_x = _x.lerp(p, _alpha(cutoff, dt))
	return _x

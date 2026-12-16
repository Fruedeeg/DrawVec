class_name CurveSampler
extends RefCounted

const MIN_DIST := 0.0001

var spacing := 1.0
var cp := PackedVector2Array()
var cw := PackedFloat32Array()

var _emit := Vector2.ZERO
var _prev := Vector2.ZERO
var _prev_w := 0.0


func reset(new_spacing: float) -> void:
	spacing = maxf(0.05, new_spacing)
	cp.clear()
	cw.clear()


func last_control() -> Vector2:
	return cp[cp.size() - 1]


func last_width() -> float:
	return cw[cw.size() - 1]


func add(p: Vector2, w: float, out_p: PackedVector2Array, out_w: PackedFloat32Array) -> void:
	cp.append(p)
	cw.append(w)
	var n := cp.size()
	if n == 1:
		_emit = p
		_prev = p
		_prev_w = w
		out_p.append(p)
		out_w.append(w)
	elif n >= 3:
		_segment(n - 3, n - 2, out_p, out_w)


func preview(out_p: PackedVector2Array, out_w: PackedFloat32Array) -> void:
	var n := cp.size()
	if n < 2:
		return
	var s_emit := _emit
	var s_prev := _prev
	var s_prev_w := _prev_w
	_segment(n - 2, n - 1, out_p, out_w)
	_append_end(out_p, out_w)
	_emit = s_emit
	_prev = s_prev
	_prev_w = s_prev_w


func finish(out_p: PackedVector2Array, out_w: PackedFloat32Array) -> void:
	var n := cp.size()
	if n >= 2:
		_segment(n - 2, n - 1, out_p, out_w)
		_append_end(out_p, out_w)


func _append_end(out_p: PackedVector2Array, out_w: PackedFloat32Array) -> void:
	var end := last_control()
	if _emit.distance_to(end) > MIN_DIST:
		out_p.append(end)
		out_w.append(last_width())
		_emit = end


func _segment(i1: int, i2: int, out_p: PackedVector2Array, out_w: PackedFloat32Array) -> void:
	var p1 := cp[i1]
	var p2 := cp[i2]
	var p0 := cp[i1 - 1] if i1 > 0 else 2.0 * p1 - p2
	var p3 := cp[i2 + 1] if i2 + 1 < cp.size() else 2.0 * p2 - p1

	var t0 := 0.0
	var t1 := t0 + sqrt(maxf(p1.distance_to(p0), MIN_DIST))
	var t2 := t1 + sqrt(maxf(p2.distance_to(p1), MIN_DIST))
	var t3 := t2 + sqrt(maxf(p3.distance_to(p2), MIN_DIST))

	var steps := maxi(3, ceili(p1.distance_to(p2) / (spacing * 0.5)))
	for i in range(1, steps + 1):
		var f := float(i) / float(steps)
		var t := lerpf(t1, t2, f)
		var a1 := p0 * ((t1 - t) / (t1 - t0)) + p1 * ((t - t0) / (t1 - t0))
		var a2 := p1 * ((t2 - t) / (t2 - t1)) + p2 * ((t - t1) / (t2 - t1))
		var a3 := p2 * ((t3 - t) / (t3 - t2)) + p3 * ((t - t2) / (t3 - t2))
		var b1 := a1 * ((t2 - t) / (t2 - t0)) + a2 * ((t - t0) / (t2 - t0))
		var b2 := a2 * ((t3 - t) / (t3 - t1)) + a3 * ((t - t1) / (t3 - t1))
		var q := b1 * ((t2 - t) / (t2 - t1)) + b2 * ((t - t1) / (t2 - t1))
		_advance(q, lerpf(cw[i1], cw[i2], f), out_p, out_w)


func _advance(q: Vector2, wq: float, out_p: PackedVector2Array, out_w: PackedFloat32Array) -> void:
	while _emit.distance_to(q) >= spacing:
		var a := q - _prev
		var b := _prev - _emit
		var aa := a.dot(a)
		if aa < 0.000000001:
			break
		var ab := a.dot(b)
		var disc := ab * ab - aa * (b.dot(b) - spacing * spacing)
		if disc < 0.0:
			break
		var t := clampf((-ab + sqrt(disc)) / aa, 0.0, 1.0)
		var e := _prev + a * t
		var we := lerpf(_prev_w, wq, t)
		out_p.append(e)
		out_w.append(we)
		_emit = e
		_prev = e
		_prev_w = we
	_prev = q
	_prev_w = wq

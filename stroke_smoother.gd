class_name StrokeSmoother
extends RefCounted

enum Algorithm {
	ONE_EURO,
	EMA,
	PULLED_STRING,
	MOVING_AVG,
	SPRING,
	POST_CHAIKIN,
}

const ALGO_NAMES: Array[String] = [
	"One-Euro (Adaptive)",
	"Weighted (EMA)",
	"Pulled String",
	"Moving Average",
	"Spring Mass",
	"Post-Smooth",
]

const ALGO_DESCS: Array[String] = [
	"Adaptive: smooth when slow, low-lag when fast.",
	"Classic exponential inertia smoothing.",
	"Virtual string pulls the brush tip for crisp curves.",
	"Gaussian-weighted sliding window removes jitter.",
	"Critically-damped spring physics for fluid arcs.",
	"Zero lag while drawing; smooths stroke on release.",
]

var algorithm: int = Algorithm.ONE_EURO
var strength: float = 0.2

var _one_euro := OneEuroFilter.new()
var _pos := Vector2.ZERO
var _vel := Vector2.ZERO
var _has := false
var _last_time_usec := 0
var _history: Array[Vector2] = []


static func get_description(algo: int) -> String:
	if algo >= 0 and algo < ALGO_DESCS.size():
		return ALGO_DESCS[algo]
	return ""


func configure(algo: int, new_strength: float) -> void:
	algorithm = clampi(algo, 0, ALGO_NAMES.size() - 1)
	strength = clampf(new_strength, 0.0, 1.0)
	_one_euro.min_cutoff = lerpf(12.0, 1.4, strength)
	_one_euro.beta = lerpf(0.25, 0.06, strength)
	_one_euro.d_cutoff = 2.0


func reset(p: Vector2) -> void:
	_pos = p
	_vel = Vector2.ZERO
	_has = true
	_last_time_usec = Time.get_ticks_usec()
	_history.clear()
	_history.append(p)
	_one_euro.reset(p)


func uses_end_catchup() -> bool:
	return algorithm != Algorithm.PULLED_STRING and algorithm != Algorithm.POST_CHAIKIN


func filter(raw: Vector2) -> Vector2:
	if not _has:
		reset(raw)
		return raw
	if strength <= 0.01 or algorithm == Algorithm.POST_CHAIKIN:
		_pos = raw
		return raw

	var now := Time.get_ticks_usec()
	var dt := clampf(float(now - _last_time_usec) / 1_000_000.0, 0.001, 0.05)
	_last_time_usec = now

	match algorithm:
		Algorithm.ONE_EURO:
			_pos = _one_euro.filter(raw)
			return _pos
		Algorithm.EMA:
			var base_alpha := lerpf(0.85, 0.08, strength)
			var alpha := 1.0 - pow(1.0 - base_alpha, dt * 60.0)
			_pos = _pos.lerp(raw, clampf(alpha, 0.01, 1.0))
			return _pos
		Algorithm.PULLED_STRING:
			var radius := lerpf(2.0, 48.0, strength)
			var dist := raw.distance_to(_pos)
			if dist > radius:
				_pos = raw + (_pos - raw) / dist * radius
			return _pos
		Algorithm.MOVING_AVG:
			var max_win := clampi(roundi(lerpf(2.0, 16.0, strength)), 2, 16)
			_history.append(raw)
			while _history.size() > max_win:
				_history.remove_at(0)
			var count := _history.size()
			var sigma := maxf(1.0, float(count) * 0.45)
			var acc := Vector2.ZERO
			var w_sum := 0.0
			for i in range(count):
				var age := float(count - 1 - i)
				var w := exp(-0.5 * (age / sigma) * (age / sigma))
				acc += _history[i] * w
				w_sum += w
			_pos = acc / maxf(w_sum, 0.0001)
			return _pos
		Algorithm.SPRING:
			var k := lerpf(900.0, 90.0, strength)
			var d := 2.0 * sqrt(k)
			var steps := clampi(ceili(dt / 0.004), 1, 16)
			var sub_dt := dt / float(steps)
			for _i in range(steps):
				var accel := (raw - _pos) * k - _vel * d
				_vel += accel * sub_dt
				_pos += _vel * sub_dt
			return _pos
	return raw


func post_smooth(pts: PackedVector2Array, ws: PackedFloat32Array) -> Dictionary:
	var n := pts.size()
	if n < 3 or strength <= 0.01:
		return {"points": pts, "widths": ws}
	var out_p := pts.duplicate()
	var out_w := ws.duplicate()
	var passes := clampi(roundi(lerpf(1.0, 8.0, strength)), 1, 8)
	var alpha := lerpf(0.25, 0.55, strength)
	for _pass in range(passes):
		var nxt := out_p.duplicate()
		for i in range(1, n - 1):
			var avg := (out_p[i - 1] + out_p[i + 1]) * 0.5
			nxt[i] = out_p[i].lerp(avg, alpha)
		out_p = nxt
	return {"points": out_p, "widths": out_w}

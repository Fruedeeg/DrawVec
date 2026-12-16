class_name StrokeSmoother
extends RefCounted

enum Algorithm {
	ONE_EURO,
	EMA,
	PULLED_STRING,
	MOVING_AVG,
	SPRING,
	POST_CHAIKIN,
	KALMAN,
	SAVITZKY_GOLAY,
	DOUBLE_EXP,
	POST_TAUBIN,
	POST_RDP_CORNER,
}

const ALGO_NAMES: Array[String] = [
	"One-Euro (Adaptive)",
	"Weighted (EMA)",
	"Pulled String",
	"Moving Average",
	"Spring Mass",
	"Post-Smooth (Laplacian)",
	"Kalman Filter (2D)",
	"Savitzky-Golay (Poly)",
	"Holt Double-Exp",
	"Post-Taubin (No Shrink)",
	"Post-RDP Corner Fit",
]

const ALGO_DESCS: Array[String] = [
	"Adaptive: smooth when slow, low-lag when fast.",
	"Classic exponential inertia smoothing.",
	"Virtual string pulls the brush tip for crisp curves.",
	"Gaussian-weighted sliding window removes jitter.",
	"Critically-damped spring physics for fluid arcs.",
	"Zero lag while drawing; smooths stroke on release.",
	"2D constant-velocity Kalman estimator cancels hand tremor.",
	"Local quadratic polynomial preserves peaks & loops.",
	"Trend-compensated Holt filter reduces rubber-band lag.",
	"Zero-lag shrink-free Taubin λ|μ smoothing on release.",
	"Ramer-Douglas-Peucker keeps sharp corners & smooths curves.",
]

var algorithm: int = Algorithm.ONE_EURO
var strength: float = 0.2

var _one_euro := OneEuroFilter.new()
var _pos := Vector2.ZERO
var _vel := Vector2.ZERO
var _trend := Vector2.ZERO
var _has := false
var _last_time_usec := 0
var _history: Array[Vector2] = []

# Separable 2x2 covariance [pos, vel] per axis for 2D Kalman filter
var _kx := Vector2.ZERO   # x = pos, y = vel
var _ky := Vector2.ZERO
var _px := Vector3(1.0, 0.0, 100.0)   # (p00, p01, p11)
var _py := Vector3(1.0, 0.0, 100.0)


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
	_trend = Vector2.ZERO
	_has = true
	_last_time_usec = Time.get_ticks_usec()
	_history.clear()
	_history.append(p)
	_kx = Vector2(p.x, 0.0)
	_ky = Vector2(p.y, 0.0)
	_px = Vector3(1.0, 0.0, 100.0)
	_py = Vector3(1.0, 0.0, 100.0)
	_one_euro.reset(p)


func is_post_algorithm() -> bool:
	return (
		algorithm == Algorithm.POST_CHAIKIN
		or algorithm == Algorithm.POST_TAUBIN
		or algorithm == Algorithm.POST_RDP_CORNER
	)


func uses_end_catchup() -> bool:
	return algorithm != Algorithm.PULLED_STRING and not is_post_algorithm()


func _kalman_step(state: Vector2, cov: Vector3, z: float, dt: float, q_var: float, r_var: float) -> Dictionary:
	# Predict: F = [[1, dt], [0, 1]]
	var xp := state.x + state.y * dt
	var xv := state.y
	var q_pos := q_var * dt * dt * dt * 0.25
	var q_pv := q_var * dt * dt * 0.5
	var q_vel := q_var * dt
	var np00 := cov.x + 2.0 * dt * cov.y + dt * dt * cov.z + q_pos
	var np01 := cov.y + dt * cov.z + q_pv
	var np11 := cov.z + q_vel

	# Update: H = [1, 0]
	var innov := z - xp
	var s_cov := maxf(np00 + r_var, 0.0001)
	var k0 := np00 / s_cov
	var k1 := np01 / s_cov
	var nx := xp + k0 * innov
	var nv := xv + k1 * innov
	var out_cov := Vector3(
		maxf(0.0, (1.0 - k0) * np00),
		(1.0 - k0) * np01,
		maxf(0.0, np11 - k1 * np01)
	)
	return {"state": Vector2(nx, nv), "cov": out_cov}


func _savitzky_golay(raw: Vector2) -> Vector2:
	var target_win := 5
	if strength >= 0.7:
		target_win = 9
	elif strength >= 0.35:
		target_win = 7
	_history.append(raw)
	while _history.size() > target_win:
		_history.remove_at(0)
	var n := _history.size()
	if n < 5:
		if n <= 1:
			return raw
		var avg := Vector2.ZERO
		for pt in _history:
			avg += pt
		return avg / float(n)

	var weights: Array[float]
	var norm := 1.0
	if n >= 9:
		weights = [-21.0, 14.0, 39.0, 54.0, 59.0, 54.0, 39.0, 14.0, -21.0]
		norm = 231.0
	elif n >= 7:
		weights = [-2.0, 3.0, 6.0, 7.0, 6.0, 3.0, -2.0]
		norm = 21.0
	else:
		weights = [-3.0, 12.0, 17.0, 12.0, -3.0]
		norm = 35.0
	var offset := n - weights.size()
	var acc := Vector2.ZERO
	for i in range(weights.size()):
		acc += _history[offset + i] * weights[i]
	return acc / norm


func filter(raw: Vector2) -> Vector2:
	if not _has:
		reset(raw)
		return raw
	if strength <= 0.01 or is_post_algorithm():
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
		Algorithm.KALMAN:
			var q_var := 25.0
			var r_var := lerpf(0.05, 80.0, strength * strength)
			var rx := _kalman_step(_kx, _px, raw.x, dt, q_var, r_var)
			var ry := _kalman_step(_ky, _py, raw.y, dt, q_var, r_var)
			_kx = rx["state"]
			_px = rx["cov"]
			_ky = ry["state"]
			_py = ry["cov"]
			_pos = Vector2(_kx.x, _ky.x)
			return _pos
		Algorithm.SAVITZKY_GOLAY:
			_pos = _savitzky_golay(raw)
			return _pos
		Algorithm.DOUBLE_EXP:
			var a := 1.0 - pow(1.0 - lerpf(0.75, 0.14, strength), dt * 60.0)
			var g := 1.0 - pow(1.0 - lerpf(0.60, 0.12, strength), dt * 60.0)
			var prev_s := _pos
			var s_new := raw * a + (_pos + _trend) * (1.0 - a)
			_trend = (s_new - prev_s) * g + _trend * (1.0 - g)
			_pos = s_new
			return _pos + _trend * lerpf(0.0, 0.35, 1.0 - strength * 0.5)
	return raw


func post_smooth(pts: PackedVector2Array, ws: PackedFloat32Array, world_px_size: float = 1.0) -> Dictionary:
	var n := pts.size()
	if n < 3 or strength <= 0.01:
		return {"points": pts, "widths": ws}

	match algorithm:
		Algorithm.POST_CHAIKIN:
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
		Algorithm.POST_TAUBIN:
			var out_p := pts.duplicate()
			var out_w := ws.duplicate()
			var cycles := clampi(roundi(lerpf(1.0, 8.0, strength)), 1, 8)
			var lam := lerpf(0.25, 0.48, strength)
			var mu := -1.04 * lam
			for _cyc in range(cycles):
				var p1 := out_p.duplicate()
				for i in range(1, n - 1):
					var avg := (out_p[i - 1] + out_p[i + 1]) * 0.5
					p1[i] = out_p[i] + (avg - out_p[i]) * lam
				var p2 := p1.duplicate()
				for i in range(1, n - 1):
					var avg2 := (p1[i - 1] + p1[i + 1]) * 0.5
					p2[i] = p1[i] + (avg2 - p1[i]) * mu
				out_p = p2
			return {"points": out_p, "widths": out_w}
		Algorithm.POST_RDP_CORNER:
			var eps := lerpf(0.35, 3.2, strength) * maxf(0.01, world_px_size)
			return _post_rdp_corner_fit(pts, ws, eps)
	return {"points": pts, "widths": ws}


func _rdp_keep_indices(pts: PackedVector2Array, eps: float) -> PackedInt32Array:
	var n := pts.size()
	var keep := PackedByteArray()
	keep.resize(n)
	keep.fill(0)
	keep[0] = 1
	keep[n - 1] = 1

	var stack: Array[Vector2i] = [Vector2i(0, n - 1)]
	while not stack.is_empty():
		var seg: Vector2i = stack.pop_back()
		var s_idx := seg.x
		var e_idx := seg.y
		if e_idx - s_idx <= 1:
			continue
		var a := pts[s_idx]
		var b := pts[e_idx]
		var ab := b - a
		var ab_len_sq := ab.length_squared()
		var max_d := -1.0
		var best_i := -1
		for i in range(s_idx + 1, e_idx):
			var d := 0.0
			if ab_len_sq < 0.000001:
				d = pts[i].distance_to(a)
			else:
				var t := clampf((pts[i] - a).dot(ab) / ab_len_sq, 0.0, 1.0)
				d = pts[i].distance_to(a + ab * t)
			if d > max_d:
				max_d = d
				best_i = i
		if max_d > eps and best_i != -1:
			keep[best_i] = 1
			stack.append(Vector2i(s_idx, best_i))
			stack.append(Vector2i(best_i, e_idx))

	var indices := PackedInt32Array()
	for i in range(n):
		if keep[i] != 0:
			indices.append(i)
	return indices


func _post_rdp_corner_fit(pts: PackedVector2Array, ws: PackedFloat32Array, eps: float) -> Dictionary:
	# Light pre-denoise (non-shrinking Taubin) removes micro-jitter while preserving true sharp corners
	var pre_pts := pts.duplicate()
	var n_pre := pre_pts.size()
	var pre_passes := clampi(roundi(lerpf(1.0, 3.0, strength)), 1, 3)
	for _p in range(pre_passes):
		var t1 := pre_pts.duplicate()
		for i in range(1, n_pre - 1):
			var vm1 := pre_pts[i] - pre_pts[maxi(0, i - 2)]
			var vm2 := pre_pts[mini(n_pre - 1, i + 2)] - pre_pts[i]
			if vm1.length_squared() > 0.0001 and vm2.length_squared() > 0.0001 and absf(vm1.angle_to(vm2)) > deg_to_rad(65.0):
				var v1 := pre_pts[i] - pre_pts[i - 1]
				var v2 := pre_pts[i + 1] - pre_pts[i]
				if v1.length_squared() > 0.0001 and v2.length_squared() > 0.0001 and absf(v1.angle_to(v2)) > deg_to_rad(65.0):
					continue
			t1[i] = pre_pts[i].lerp((pre_pts[i - 1] + pre_pts[i + 1]) * 0.5, 0.48)
		pre_pts = t1

	var kept_idx := _rdp_keep_indices(pre_pts, eps)
	if kept_idx.size() < 2:
		return {"points": pre_pts, "widths": ws}

	var k_pts := PackedVector2Array()
	var k_ws := PackedFloat32Array()
	for idx in kept_idx:
		k_pts.append(pre_pts[idx])
		k_ws.append(ws[idx] if idx < ws.size() else (ws[ws.size() - 1] if not ws.is_empty() else 2.5))

	var m := k_pts.size()
	if m == 2:
		return {"points": k_pts, "widths": k_ws}

	# Detect intentional sharp corners (> 58 deg turn on non-micro segments)
	var corner_thresh := deg_to_rad(58.0)
	var min_corner_leg := eps * 1.5
	var span_starts: Array[int] = [0]
	for i in range(1, m - 1):
		var v1 := k_pts[i] - k_pts[i - 1]
		var v2 := k_pts[i + 1] - k_pts[i]
		var l1 := v1.length()
		var l2 := v2.length()
		if l1 >= min_corner_leg and l2 >= min_corner_leg:
			if absf(v1.angle_to(v2)) > corner_thresh:
				span_starts.append(i)
	span_starts.append(m - 1)

	var out_p := PackedVector2Array()
	var out_w := PackedFloat32Array()
	for si in range(span_starts.size() - 1):
		var a := span_starts[si]
		var b := span_starts[si + 1]
		var sub_p := PackedVector2Array()
		var sub_w := PackedFloat32Array()
		for j in range(a, b + 1):
			sub_p.append(k_pts[j])
			sub_w.append(k_ws[j])
		if sub_p.size() >= 3:
			for _iter in range(2):
				var np := PackedVector2Array([sub_p[0]])
				var nw := PackedFloat32Array([sub_w[0]])
				for j in range(sub_p.size() - 1):
					var p0 := sub_p[j]
					var p1 := sub_p[j + 1]
					var w0 := sub_w[j]
					var w1 := sub_w[j + 1]
					if j > 0:
						np.append(p0.lerp(p1, 0.25))
						nw.append(lerpf(w0, w1, 0.25))
					if j + 1 < sub_p.size() - 1:
						np.append(p0.lerp(p1, 0.75))
						nw.append(lerpf(w0, w1, 0.75))
				np.append(sub_p[sub_p.size() - 1])
				nw.append(sub_w[sub_w.size() - 1])
				sub_p = np
				sub_w = nw
		for j in range(sub_p.size()):
			if not out_p.is_empty() and j == 0:
				continue
			out_p.append(sub_p[j])
			out_w.append(sub_w[j])
	return {"points": out_p, "widths": out_w}

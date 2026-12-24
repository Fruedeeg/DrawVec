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
	ALPHA_BETA_GAMMA,
	ADAPTIVE_STRING,
	BILATERAL_STREAM,
	POST_CHAIKIN_TRUE,
	POST_BILATERAL_CURVE,
	POST_VISVALINGAM,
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
	"Alpha-Beta-Gamma (Accel)",
	"Adaptive Elastic String",
	"Bilateral Corner-Safe",
	"Post-Chaikin Subdivision",
	"Post-Bilateral (Edge-Safe)",
	"Post-Visvalingam (Clean Fit)",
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
	"3-state position, velocity & acceleration tracker; stays tight on loops and curves with low lag.",
	"Dynamic leash widens when drawing slowly for steady curves and shrinks when writing fast.",
	"Edge-preserving real-time filter that removes tremor while keeping sharp turns crisp.",
	"Zero-lag while drawing; applies corner-safe quadratic B-spline subdivision on release.",
	"Zero-lag while drawing; curvature-aware smoothing on release keeps corners razor sharp.",
	"Zero-lag while drawing; removes tiny-area jitter triangles and refits smooth curves on release.",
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

# State for Alpha-Beta-Gamma & Adaptive Elastic String
var _abg_vel := Vector2.ZERO
var _abg_acc := Vector2.ZERO
var _str_speed := 0.0
var _str_last_raw := Vector2.ZERO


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
	_abg_vel = Vector2.ZERO
	_abg_acc = Vector2.ZERO
	_str_speed = 0.0
	_str_last_raw = p
	_one_euro.reset(p)


func is_post_algorithm() -> bool:
	return (
		algorithm == Algorithm.POST_CHAIKIN
		or algorithm == Algorithm.POST_TAUBIN
		or algorithm == Algorithm.POST_RDP_CORNER
		or algorithm == Algorithm.POST_CHAIKIN_TRUE
		or algorithm == Algorithm.POST_BILATERAL_CURVE
		or algorithm == Algorithm.POST_VISVALINGAM
	)


func uses_end_catchup() -> bool:
	return (
		algorithm != Algorithm.PULLED_STRING
		and algorithm != Algorithm.ADAPTIVE_STRING
		and not is_post_algorithm()
	)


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
	var dt := clampf(float(now - _last_time_usec) / 1_000_000.0, 0.001, 0.15)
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
		Algorithm.ALPHA_BETA_GAMMA:
			if raw.distance_to(_pos) > 250.0:
				_pos = raw
				_abg_vel = Vector2.ZERO
				_abg_acc = Vector2.ZERO
				return _pos
			var xp := _pos + _abg_vel * dt + _abg_acc * (0.5 * dt * dt)
			var vp := _abg_vel + _abg_acc * dt
			var r := raw - xp
			var base_a := lerpf(0.78, 0.24, strength)
			var alpha := clampf(1.0 - pow(1.0 - base_a, dt * 60.0), 0.05, 0.92)
			var beta := alpha * alpha * 0.55
			var gamma := clampf(alpha * alpha * alpha * 0.12, 0.0, 0.25)
			_pos = xp + r * alpha
			_abg_vel = vp + r * (beta / dt)
			_abg_acc = _abg_acc + r * (2.0 * gamma / (dt * dt))
			var max_acc := 18000.0
			if _abg_acc.length_squared() > max_acc * max_acc:
				_abg_acc = _abg_acc.normalized() * max_acc
			return _pos
		Algorithm.ADAPTIVE_STRING:
			var inst_spd := raw.distance_to(_str_last_raw) / dt
			_str_last_raw = raw
			_str_speed = lerpf(_str_speed, inst_spd, 0.32)
			var base_r := lerpf(4.0, 52.0, strength)
			var speed_t := smoothstep(120.0, 1400.0, _str_speed)
			var radius := lerpf(base_r, base_r * 0.22, speed_t)
			var dist := raw.distance_to(_pos)
			if dist > radius:
				_pos = raw + (_pos - raw) / dist * radius
			return _pos
		Algorithm.BILATERAL_STREAM:
			var max_win := clampi(roundi(lerpf(5.0, 13.0, strength)), 5, 13)
			_history.append(raw)
			while _history.size() > max_win:
				_history.remove_at(0)
			var count := _history.size()
			if count < 2:
				_pos = raw
				return raw
			var sigma_t := maxf(1.2, float(count) * 0.5)
			var sigma_s := lerpf(6.0, 26.0, strength)
			var inv_2t := 0.5 / (sigma_t * sigma_t)
			var inv_2s := 0.5 / (sigma_s * sigma_s)
			var acc := Vector2.ZERO
			var w_sum := 0.0
			for i in range(count):
				var age := float(count - 1 - i)
				var d_sq := _history[i].distance_squared_to(raw)
				var w := exp(-age * age * inv_2t - d_sq * inv_2s)
				acc += _history[i] * w
				w_sum += w
			_pos = acc / maxf(w_sum, 0.0001)
			return _pos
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
		Algorithm.POST_CHAIKIN_TRUE:
			return _post_chaikin_true(pts, ws, maxf(0.01, world_px_size))
		Algorithm.POST_BILATERAL_CURVE:
			return _post_bilateral_curve(pts, ws)
		Algorithm.POST_VISVALINGAM:
			var px := maxf(0.01, world_px_size)
			var area_eps := lerpf(0.4, 9.5, strength * strength) * (px * px)
			return _post_visvalingam(pts, ws, area_eps, px)
	return {"points": pts, "widths": ws}


func _post_chaikin_true(pts: PackedVector2Array, ws: PackedFloat32Array, world_px_size: float) -> Dictionary:
	var n := pts.size()
	if n < 3:
		return {"points": pts, "widths": ws}
	var corner_thresh := deg_to_rad(70.0)
	var min_leg := 2.0 * world_px_size
	var span_starts: Array[int] = [0]
	for i in range(1, n - 1):
		var v1 := pts[i] - pts[i - 1]
		var v2 := pts[i + 1] - pts[i]
		if v1.length() >= min_leg and v2.length() >= min_leg and absf(v1.angle_to(v2)) > corner_thresh:
			span_starts.append(i)
	span_starts.append(n - 1)

	var base_passes := clampi(roundi(lerpf(1.0, 3.0, strength)), 1, 3)
	if n > 1200:
		base_passes = 1
	elif n > 600:
		base_passes = mini(base_passes, 2)

	var out_p := PackedVector2Array()
	var out_w := PackedFloat32Array()
	var has_ws := ws.size() == n
	for si in range(span_starts.size() - 1):
		var a := span_starts[si]
		var b := span_starts[si + 1]
		var sub_p := PackedVector2Array()
		var sub_w := PackedFloat32Array()
		for j in range(a, b + 1):
			sub_p.append(pts[j])
			sub_w.append(ws[j] if has_ws else 2.5)
		if sub_p.size() >= 3:
			for _pass in range(base_passes):
				var np := PackedVector2Array([sub_p[0]])
				var nw := PackedFloat32Array([sub_w[0]])
				var sm := sub_p.size()
				for j in range(sm - 1):
					var p0 := sub_p[j]
					var p1 := sub_p[j + 1]
					var w0 := sub_w[j]
					var w1 := sub_w[j + 1]
					if j > 0:
						np.append(p0.lerp(p1, 0.25))
						nw.append(lerpf(w0, w1, 0.25))
					if j + 1 < sm - 1:
						np.append(p0.lerp(p1, 0.75))
						nw.append(lerpf(w0, w1, 0.75))
				np.append(sub_p[sm - 1])
				nw.append(sub_w[sm - 1])
				sub_p = np
				sub_w = nw
		for j in range(sub_p.size()):
			if not out_p.is_empty() and j == 0:
				continue
			out_p.append(sub_p[j])
			out_w.append(sub_w[j])
	return {"points": out_p, "widths": out_w}


func _post_bilateral_curve(pts: PackedVector2Array, ws: PackedFloat32Array) -> Dictionary:
	var n := pts.size()
	if n < 3:
		return {"points": pts, "widths": ws}
	var cur := pts.duplicate()
	var passes := clampi(roundi(lerpf(1.0, 6.0, strength)), 1, 6)
	var sigma_ang := lerpf(0.32, 0.68, strength)
	var inv_2ang := 0.5 / (sigma_ang * sigma_ang)
	var inv_2idx := 0.5 / 1.8
	for _pass in range(passes):
		var tangents := PackedFloat32Array()
		tangents.resize(n)
		for i in range(n):
			var prev_i := maxi(0, i - 1)
			var next_i := mini(n - 1, i + 1)
			var d := cur[next_i] - cur[prev_i]
			tangents[i] = d.angle() if d.length_squared() > 0.000001 else (tangents[i - 1] if i > 0 else 0.0)
		var nxt := cur.duplicate()
		for i in range(1, n - 1):
			var v_prev := cur[i] - cur[i - 1]
			var v_next := cur[i + 1] - cur[i]
			var turn_here := absf(v_prev.angle_to(v_next)) if (v_prev.length_squared() > 0.0001 and v_next.length_squared() > 0.0001) else 0.0
			if turn_here > deg_to_rad(72.0):
				continue
			var acc := Vector2.ZERO
			var w_sum := 0.0
			var lo := maxi(0, i - 2)
			var hi := mini(n - 1, i + 2)
			var ti := tangents[i]
			for j in range(lo, hi + 1):
				var di := float(j - i)
				var da := absf(angle_difference(ti, tangents[j]))
				var w := exp(-(di * di) * inv_2idx - (da * da) * inv_2ang)
				acc += cur[j] * w
				w_sum += w
			nxt[i] = cur[i].lerp(acc / maxf(w_sum, 0.0001), 0.72)
		cur = nxt
	return {"points": cur, "widths": ws}


func _vw_tri_area(a: Vector2, b: Vector2, c: Vector2) -> float:
	return 0.5 * absf((b - a).cross(c - a))


func _vw_heap_pop_sift(heap_i: PackedInt32Array, heap_a: PackedFloat32Array) -> void:
	var n := heap_i.size()
	if n <= 1:
		heap_i.clear()
		heap_a.clear()
		return
	var last := n - 1
	heap_i[0] = heap_i[last]
	heap_a[0] = heap_a[last]
	heap_i.resize(last)
	heap_a.resize(last)
	var pos := 0
	while true:
		var left := (pos << 1) + 1
		var right := left + 1
		var smallest := pos
		if left < last and heap_a[left] < heap_a[smallest]:
			smallest = left
		if right < last and heap_a[right] < heap_a[smallest]:
			smallest = right
		if smallest != pos:
			var ti := heap_i[pos]
			var ta := heap_a[pos]
			heap_i[pos] = heap_i[smallest]
			heap_a[pos] = heap_a[smallest]
			heap_i[smallest] = ti
			heap_a[smallest] = ta
			pos = smallest
		else:
			break


func _post_visvalingam(pts: PackedVector2Array, ws: PackedFloat32Array, area_eps: float, world_px_size: float) -> Dictionary:
	var n := pts.size()
	if n < 3:
		return {"points": pts, "widths": ws}

	var prev_i := PackedInt32Array()
	var next_i := PackedInt32Array()
	var removed := PackedByteArray()
	var cur_area := PackedFloat32Array()
	var corner_lock := PackedByteArray()
	prev_i.resize(n)
	next_i.resize(n)
	removed.resize(n)
	removed.fill(0)
	cur_area.resize(n)
	cur_area.fill(INF)
	corner_lock.resize(n)
	corner_lock.fill(0)

	var corner_thresh := deg_to_rad(72.0)
	var min_leg := 2.0 * world_px_size
	var heap_i := PackedInt32Array()
	var heap_a := PackedFloat32Array()

	for i in range(n):
		prev_i[i] = i - 1
		next_i[i] = i + 1 if i + 1 < n else -1
	for i in range(1, n - 1):
		var v1 := pts[i] - pts[i - 1]
		var v2 := pts[i + 1] - pts[i]
		if v1.length() >= min_leg and v2.length() >= min_leg and absf(v1.angle_to(v2)) > corner_thresh:
			corner_lock[i] = 1
			continue
		var ar := _vw_tri_area(pts[i - 1], pts[i], pts[i + 1])
		cur_area[i] = ar
		if ar < area_eps:
			heap_i.append(i)
			heap_a.append(ar)
			var pos := heap_i.size() - 1
			while pos > 0:
				var par := (pos - 1) >> 1
				if heap_a[pos] < heap_a[par]:
					var ti := heap_i[par]
					var ta := heap_a[par]
					heap_i[par] = heap_i[pos]
					heap_a[par] = heap_a[pos]
					heap_i[pos] = ti
					heap_a[pos] = ta
					pos = par
				else:
					break

	while not heap_i.is_empty():
		var idx := heap_i[0]
		var ar := heap_a[0]
		_vw_heap_pop_sift(heap_i, heap_a)
		if removed[idx] != 0 or corner_lock[idx] != 0:
			continue
		if absf(ar - cur_area[idx]) > 0.000001:
			continue
		if ar >= area_eps:
			break
		var pi := prev_i[idx]
		var ni := next_i[idx]
		if pi < 0 or ni < 0:
			continue
		removed[idx] = 1
		next_i[pi] = ni
		prev_i[ni] = pi
		# Recompute neighbors
		for nb in [pi, ni]:
			var nb_p := prev_i[nb]
			var nb_n := next_i[nb]
			if nb_p >= 0 and nb_n >= 0 and corner_lock[nb] == 0:
				var new_ar := maxf(ar, _vw_tri_area(pts[nb_p], pts[nb], pts[nb_n]))
				cur_area[nb] = new_ar
				if new_ar < area_eps:
					heap_i.append(nb)
					heap_a.append(new_ar)
					var pos := heap_i.size() - 1
					while pos > 0:
						var par := (pos - 1) >> 1
						if heap_a[pos] < heap_a[par]:
							var ti := heap_i[par]
							var ta := heap_a[par]
							heap_i[par] = heap_i[pos]
							heap_a[par] = heap_a[pos]
							heap_i[pos] = ti
							heap_a[pos] = ta
							pos = par
						else:
							break

	var has_ws := ws.size() == n
	var k_pts := PackedVector2Array()
	var k_ws := PackedFloat32Array()
	var cur := 0
	while cur >= 0:
		k_pts.append(pts[cur])
		k_ws.append(ws[cur] if has_ws else 2.5)
		cur = next_i[cur]

	var m := k_pts.size()
	if m < 3:
		return {"points": k_pts, "widths": k_ws}

	# One light quadratic subdivision pass respecting sharp corners
	var out_p := PackedVector2Array([k_pts[0]])
	var out_w := PackedFloat32Array([k_ws[0]])
	for j in range(m - 1):
		var p0 := k_pts[j]
		var p1 := k_pts[j + 1]
		var w0 := k_ws[j]
		var w1 := k_ws[j + 1]
		var is_c0 := false
		var is_c1 := false
		if j > 0:
			var a0 := p0 - k_pts[j - 1]
			var b0 := p1 - p0
			if a0.length_squared() > 0.0001 and b0.length_squared() > 0.0001 and absf(a0.angle_to(b0)) > corner_thresh:
				is_c0 = true
		if j + 1 < m - 1:
			var a1 := p1 - p0
			var b1 := k_pts[j + 2] - p1
			if a1.length_squared() > 0.0001 and b1.length_squared() > 0.0001 and absf(a1.angle_to(b1)) > corner_thresh:
				is_c1 = true
		if j > 0:
			if is_c0:
				out_p.append(p0)
				out_w.append(w0)
			else:
				out_p.append(p0.lerp(p1, 0.25))
				out_w.append(lerpf(w0, w1, 0.25))
		if j + 1 < m - 1 and not is_c1:
			out_p.append(p0.lerp(p1, 0.75))
			out_w.append(lerpf(w0, w1, 0.75))
	out_p.append(k_pts[m - 1])
	out_w.append(k_ws[m - 1])
	return {"points": out_p, "widths": out_w}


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

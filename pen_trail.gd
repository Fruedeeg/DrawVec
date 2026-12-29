extends Control
## What falls off the pen while it draws: sparks, leaves, crumbs of a pencil. Only for the eyes, none of
## it gets into the note. Sleeps while there is nothing to see.

const More := preload("res://more_themes.gd")
const Skins := preload("res://control_skins.gd")
const MOST := 90

## kind: [how often per 100 px, life, fall, spread, size]
const HOW := {"pixels": [7, 0.55, 90, 26, 3.4], "sparks": [9, 0.38, 220, 120, 1.6], "stars": [4, 0.9, 8, 16, 4.2], "snow": [4, 1.3, 26, 14, 3.6], "petals": [2.6, 1.3, 38, 24, 5.5], "leaves": [2.4, 1.4, 44, 26, 6.0], "bubbles": [3.5, 1.1, -34, 16, 4.6],
	"crumbs": [9, 0.45, 130, 18, 1.3], "dust": [7, 0.8, -7, 13, 2.2], "puffs": [3, 0.5, -10, 20, 6.0], "steam": [2.6, 1.2, -30, 6, 5.0], "blocks": [5, 0.6, 260, 60, 4.6], "glyphs": [4, 0.8, 42, 8, 9.0], "beams": [5, 0.3, 0, 8, 9.0],
	"embers": [6, 0.95, -52, 22, 3.0], "spores": [4, 1.2, -18, 20, 4.0], "laser": [6, 0.26, 0, 6, 11.0], "sakura": [3.0, 1.4, 32, 30, 5.2], "gear_sparks": [6, 0.48, 160, 80, 3.4], "stardust": [5.5, 0.9, -4, 20, 3.8], "ping_trail": [2.0, 0.65, 0, 0, 14.0], "halftone": [5.0, 0.55, 24, 24, 4.4],
	"gold_foil": [5.0, 1.0, 28, 22, 4.6], "star_swirls": [3.2, 0.9, 0, 14, 8.0], "dot_burst": [4.5, 0.75, -10, 32, 5.2], "sacred_rings": [2.5, 0.9, 0, 6, 12.0]}

var kind := ""
var much := 1.0
var pal: Dictionary = {}
var _bits: Array = []                    # [at, way, age, life, turn, color, seed]
var _last := Vector2.INF
var _rest := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


## The pen is here and draws in this color. Global coordinates.
func here(p: Vector2, ink: Color) -> void:
	if kind == "" or much <= 0.0 or not HOW.has(kind):
		return
	p -= global_position
	if _last == Vector2.INF:
		_last = p
		return
	var how: Array = HOW[kind]
	var way := p - _last
	_rest += way.length() * how[0] / 100.0 * much
	while _rest >= 1.0:
		_rest -= 1.0
		if _bits.size() < MOST:
			var out := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 0.4)) * float(how[3])
			_bits.append([_last.lerp(p, _rng.randf()), out - way.normalized() * 14.0, 0.0, how[1] * _rng.randf_range(0.7, 1.25), _rng.randf_range(-3, 3), ink, _rng.randi() % 1000])
	_last = p
	if not _bits.is_empty() and not is_processing():
		set_process(true)


func lift() -> void:
	_last = Vector2.INF
	_rest = 0.0


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	var fall: float = HOW[kind][2] if HOW.has(kind) else 0.0
	var left: Array = []
	for b: Array in _bits:
		b[2] += delta
		if b[2] < b[3]:
			b[1] = Vector2(b[1].x * (1.0 - 1.6 * delta), b[1].y * (1.0 - 1.2 * delta) + fall * delta * 1.6)
			b[0] += b[1] * delta
			left.append(b)
	_bits = left
	queue_redraw()
	if _bits.is_empty():
		set_process(false)


func _draw() -> void:
	if not HOW.has(kind):
		return
	var s0: float = HOW[kind][4]
	var u := More.px()
	var acc := Color(Color(pal.get("accent", Color.SKY_BLUE)), 1.0)
	var inks: Array = pal.get("inks", [])
	for b: Array in _bits:
		var t: float = b[2] / b[3]
		var a := 1.0 - t * t
		var c := Color(b[5], a)
		var p: Vector2 = b[0]
		var no: int = b[6]
		match kind:
			"pixels":
				var q := roundf(u * (2.0 if t < 0.5 else 1.0))
				draw_rect(Rect2((p / u).round() * u, Vector2(q, q)), c)
			"blocks":
				var q := maxf(1.0, s0 * (1.0 - t * 0.5))
				var k: Color = inks[2 + no % maxi(1, inks.size() - 2)] if inks.size() > 3 else Color(b[5])
				draw_rect(Rect2((p / u).round() * u, Vector2(q, q)), Color(k, a))
			"sparks":
				draw_line(p, p - (b[1] as Vector2) * 0.045, Color(Color(b[5]).lightened(0.35).lerp(Color("fff2a0"), 0.5 if no % 2 == 0 else 0.0), a), s0, true)
			"stars":
				Skins._star(self, p, s0 * (1.0 - t * 0.6) * (0.7 + (no % 5) * 0.12), s0 * 0.32 * (1.0 - t * 0.6), 4, Color(Color(b[5]).lerp([Color("2bd8a8"), Color("8f7cff"), Color("ff6ac0")][no % 3], 0.75), a), b[4] * t)
			"snow":
				for i in 3:
					var d := Vector2.from_angle(b[4] * t + i * PI / 3.0) * s0
					draw_line(p - d, p + d, Color(Color("7fb4d8"), a), 1.0, true)
			"petals", "leaves":
				draw_set_transform(p + Vector2(5.0 * sin(b[2] * 5.0 + no), 0), b[4] * (0.6 + t))
				var k := Color(b[5]).lerp([Color("ff9ab5"), Color("ffd56b"), Color("b9a2f0")][no % 3] if kind == "petals" else [Color("6fae54"), Color("c98a2e"), Color("8cc063")][no % 3], 0.8)
				Skins._leaf(self, s0 * (0.7 + 0.1 * (no % 5)), Color(k, a))
				draw_set_transform(Vector2.ZERO)
			"bubbles":
				var r := s0 * (0.5 + (no % 7) * 0.12)
				draw_circle(p, r, Color(b[5], 0.16 * a), true, -1.0, true)
				draw_arc(p, r, 0, TAU, 18, Color(Color(b[5]).lightened(0.2), a), 1.1, true)
				draw_circle(p - Vector2(r, r) * 0.35, r * 0.2, Color(1, 1, 1, a), true, -1.0, true)
			"crumbs", "dust":
				draw_circle(p, s0 * (0.5 + (no % 4) * 0.2) * (1.0 if kind == "crumbs" else 1.0 + t), Color(b[5], a * (0.8 if kind == "crumbs" else 0.35)), true, -1.0, true)
			"puffs":
				var r := s0 * (0.4 + t)
				draw_circle(p, r, Color(1, 1, 1, 0.8 * a), true, -1.0, true)
				draw_arc(p, r, 0, TAU, 16, Color(0.1, 0.1, 0.12, a), 1.6, true)
			"steam":
				var q := PackedVector2Array()
				for i in 6:
					q.append(p + Vector2(2.4 * sin(i * 1.3 + b[2] * 6.0), -i * 2.6))
				draw_polyline(q, Color(0.5, 0.42, 0.36, 0.5 * a), 1.8, true)
			"glyphs":
				draw_char(ThemeDB.fallback_font, p, "01<>/#"[no % 6], 10, c)
			"beams":
				var d: Vector2 = (b[1] as Vector2).normalized() * s0 * (1.0 + t)
				draw_line(p, p + d, Color(Color(b[5]).lerp(acc, 0.6).lightened(0.2), a), 2.0 * (1.0 - t), true)
			"embers":
				draw_circle(p, s0 * (1.1 - t * 0.6), Color(Color("ffad42").lerp(Color("ff4422"), t), a), true, -1.0, true)
			"spores":
				draw_circle(p, s0 * (0.6 + 0.3 * sin(t * 9.0 + no)), Color(Color("3ef0d8"), a * 0.65), true, -1.0, true)
			"laser":
				var dl: Vector2 = (b[1] as Vector2).normalized() * s0
				draw_line(p - dl * 0.5, p + dl * 0.5, Color(Color("ff2e9c").lerp(Color("2be8ff"), float(no % 2)), a), 2.4 * (1.0 - t * 0.5), true)
			"sakura":
				draw_set_transform(p + Vector2(6.0 * sin(b[2] * 4.5 + no), 0), b[4] + t * 1.4)
				Skins._leaf(self, s0 * 0.9, Color(Color("ffb7c5").lerp(Color("ffd9e2"), float(no % 2) * 0.5), a))
				draw_set_transform(Vector2.ZERO)
			"gear_sparks":
				draw_rect(Rect2(p - Vector2.ONE * s0 * 0.4, Vector2.ONE * s0 * 0.8), Color(Color("e8ba62"), a))
			"stardust":
				Skins._star(self, p, s0 * (1.0 - t * 0.5), s0 * 0.28, 4, Color(Color("fff0b8").lerp(Color("9ad0ff"), float(no % 3) * 0.4), a), b[4] * t)
			"ping_trail":
				draw_arc(p, 3.0 + s0 * t, 0, TAU, 20, Color(acc, a * 0.7), 1.4, true)
			"halftone":
				draw_circle(p, s0 * (1.0 - t * 0.5), Color(Color(b[5]).lerp(acc, 0.35), a), true, -1.0, true)
			"gold_foil":
				draw_set_transform(p, b[4] + t * 2.0)
				draw_rect(Rect2(-s0 * 0.5, -s0 * 0.35, s0, s0 * 0.7), Color(Color("f0c44d").lerp(Color("fff2a8"), float(no % 2) * 0.5), a))
				draw_set_transform(Vector2.ZERO)
			"star_swirls":
				draw_arc(p, s0 * (0.4 + t * 0.8), t * 3.0 + no, t * 3.0 + no + PI * 1.4, 16, Color(Color("f6d052").lerp(Color("5892e8"), float(no % 2) * 0.6), a), 2.0, true)
			"dot_burst":
				draw_circle(p, s0 * (1.1 - t * 0.7), Color([Color("ffdc3a"), Color("ff3ca8"), Color("141414"), Color("30e8d0")][no % 4], a), true, -1.0, true)
			"sacred_rings":
				draw_arc(p, s0 * (0.3 + t * 1.0), 0, TAU, 24, Color(acc, a * 0.75), 1.4, true)

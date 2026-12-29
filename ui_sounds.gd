extends Node
## Small sounds for buttons, windows and the pen. They are made here from a few waves and some noise, so
## there are no files. Off until switched on in the settings.

const RATE := 22050
## kind -> what -> [shape, from Hz, to Hz, seconds, loudness, noise]
const SETS := {
	"soft": {"tap": ["sine", 520, 420, 0.05, 0.35, 0.0], "open": ["sine", 300, 460, 0.10, 0.25, 0.0], "on": ["sine", 440, 660, 0.07, 0.3, 0.0]},
	"click": {"tap": ["noise", 2600, 900, 0.018, 0.55, 1.0], "open": ["noise", 1400, 700, 0.035, 0.4, 0.9], "on": ["noise", 3200, 1800, 0.022, 0.6, 1.0]},
	"wood": {"tap": ["tri", 340, 190, 0.045, 0.6, 0.25], "open": ["tri", 220, 150, 0.08, 0.5, 0.25], "on": ["tri", 520, 300, 0.05, 0.55, 0.2]},
	"glass": {"tap": ["bell", 1720, 1700, 0.22, 0.22, 0.0], "open": ["bell", 1180, 1180, 0.34, 0.2, 0.0], "on": ["bell", 2210, 2200, 0.28, 0.22, 0.0]},
	"paper": {"tap": ["noise", 5200, 2600, 0.035, 0.22, 1.0], "open": ["noise", 2600, 6400, 0.16, 0.25, 1.0], "on": ["noise", 6000, 3000, 0.05, 0.25, 1.0]},
	"type": {"tap": ["noise", 3400, 500, 0.03, 0.8, 0.8], "open": ["bell", 2480, 2480, 0.40, 0.22, 0.0], "on": ["noise", 2600, 400, 0.045, 0.8, 0.7]},
	"chip": {"tap": ["square", 660, 660, 0.045, 0.2, 0.0], "open": ["square", 392, 988, 0.12, 0.18, 0.0], "on": ["square", 988, 1318, 0.11, 0.2, 0.0]},
	"pop": {"tap": ["sine", 380, 980, 0.05, 0.5, 0.0], "open": ["sine", 240, 760, 0.10, 0.45, 0.0], "on": ["sine", 520, 1300, 0.07, 0.5, 0.0]},
	"scifi": {"tap": ["sine", 1240, 1180, 0.05, 0.25, 0.0], "open": ["square", 220, 880, 0.16, 0.10, 0.0], "on": ["sine", 880, 1760, 0.10, 0.28, 0.0]},
	"brass": {"tap": ["tri", 420, 290, 0.06, 0.42, 0.12], "open": ["bell", 620, 580, 0.26, 0.30, 0.05], "on": ["tri", 740, 520, 0.07, 0.38, 0.10]},
	"water": {"tap": ["sine", 340, 780, 0.08, 0.38, 0.05], "open": ["sine", 220, 620, 0.16, 0.30, 0.08], "on": ["sine", 480, 1120, 0.10, 0.34, 0.04]},
	"synth": {"tap": ["square", 520, 1040, 0.05, 0.18, 0.0], "open": ["tri", 260, 780, 0.18, 0.28, 0.0], "on": ["square", 660, 1320, 0.09, 0.16, 0.0]},
	"chime": {"tap": ["bell", 1480, 1480, 0.24, 0.20, 0.0], "open": ["bell", 988, 1318, 0.32, 0.22, 0.0], "on": ["bell", 1976, 1976, 0.26, 0.20, 0.0]}
}

var kind := ""
var volume := 0.5
var pen := false                         # the scratching of the pen
var _made := {}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _scratch: AudioStreamPlayer
var _loud := 0.0


static func wave(how: Array) -> AudioStreamWAV:
	var n := int(RATE * float(how[3]))
	var data := PackedByteArray()
	data.resize(n * 2)
	var ph := 0.0
	var low := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in n:
		var t := i / float(n)
		var hz := lerpf(how[1], how[2], t)
		ph += hz / RATE
		var v := 0.0
		match str(how[0]):
			"sine": v = sin(ph * TAU)
			"tri": v = 4.0 * absf(fposmod(ph, 1.0) - 0.5) - 1.0
			"square": v = 1.0 if fposmod(ph, 1.0) < (0.5 if t < 0.5 else 0.25) else -1.0
			"bell": v = sin(ph * TAU) * 0.6 + sin(ph * TAU * 2.76) * 0.28 * (1.0 - t) + sin(ph * TAU * 5.4) * 0.14 * pow(1.0 - t, 4.0)
		var k := clampf(TAU * hz / RATE, 0.02, 1.0)
		low += (rng.randf_range(-1, 1) - low) * k
		v = lerpf(v, low * 1.6, float(how[5]))
		var env := minf(1.0, i / 40.0) * pow(1.0 - t, 2.2)
		data.encode_s16(i * 2, int(clampf(v * env * float(how[4]), -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	return s


static func scratch(rough: float) -> AudioStreamWAV:
	var n := RATE
	var v := PackedFloat32Array()
	v.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var low := 0.0
	var lower := 0.0
	for i in n:
		var x := rng.randf_range(-1, 1)
		low += (x - low) * rough
		lower += (low - lower) * 0.08
		v[i] = (low - lower) * (0.75 + 0.25 * sin(i * TAU * 7.0 / n))
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		# The end flows into the beginning.
		var f := clampf((i - (n - 2000)) / 2000.0, 0.0, 1.0)
		data.encode_s16(i * 2, int(clampf(lerpf(v[i], v[maxi(0, i - (n - 2000))], f) * 0.6, -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = n - 2000
	return s


func play(what: String) -> void:
	if kind == "" or volume <= 0.0 or not SETS.has(kind) or DisplayServer.get_name() == "headless":
		return
	var key := kind + what
	if not _made.has(key):
		_made[key] = wave(SETS[kind][what])
	if _voices.is_empty():
		for i in 4:
			var p := AudioStreamPlayer.new()
			add_child(p)
			_voices.append(p)
	var p := _voices[_next]
	_next = (_next + 1) % _voices.size()
	p.stream = _made[key]
	p.volume_db = linear_to_db(volume)
	p.pitch_scale = randf_range(0.97, 1.03)
	p.play()


## The pen moves this fast over the page, in pixels per second. 0 when it is lifted.
func writes(fast: float) -> void:
	if not pen or volume <= 0.0 or DisplayServer.get_name() == "headless":
		if _scratch != null and _scratch.playing:
			_scratch.stop()
		return
	if fast <= 0.0 and _scratch == null:
		return
	if _scratch == null:
		_scratch = AudioStreamPlayer.new()
		add_child(_scratch)
	var key := "scratch" + kind
	if not _made.has(key):
		_made[key] = scratch({"chip": 0.9, "soft": 0.2, "glass": 0.75, "wood": 0.35, "paper": 0.55}.get(kind, 0.45))
	if _scratch.stream != _made[key]:
		_scratch.stream = _made[key]
	_loud = lerpf(_loud, clampf(fast / 900.0, 0.0, 1.0), 0.5)
	if fast <= 0.0:
		_loud = 0.0
		_scratch.stop()
		return
	_scratch.volume_db = linear_to_db(maxf(0.0001, volume * _loud * 0.6))
	_scratch.pitch_scale = 0.8 + 0.5 * _loud
	if not _scratch.playing:
		_scratch.play()


func quiet() -> void:
	for p in _voices:
		p.stop()
	writes(0.0)

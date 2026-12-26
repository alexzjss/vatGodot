extends RefCounted

class Biquad:
	var b0 := 1.0
	var b1 := 0.0
	var b2 := 0.0
	var a1 := 0.0
	var a2 := 0.0
	var z1 := 0.0
	var z2 := 0.0

	func setup(kind: String, hz: float, q: float, rate: int) -> void:
		var w := TAU * clampf(hz, 1, rate * 0.49) / rate
		var c := cos(w)
		var alpha := sin(w) / (2.0 * q)
		var scale := 1.0 / (1.0 + alpha)
		a1 = -2.0 * c * scale
		a2 = (1.0 - alpha) * scale
		match kind:
			"lowpass":
				b0 = (1.0 - c) * 0.5 * scale
				b1 = 2.0 * b0
				b2 = b0
			"highpass":
				b0 = (1.0 + c) * 0.5 * scale
				b1 = -2.0 * b0
				b2 = b0
			_:
				b0 = alpha * scale
				b1 = 0
				b2 = -b0

	func step(sample: float) -> float:
		var output := b0 * sample + z1
		z1 = b1 * sample - a1 * output + z2
		z2 = b2 * sample - a2 * output
		return output


class Voice:
	var start: int
	var length: int
	var age := 0
	var kind: String
	var wave: String
	var duration: float
	var attack: float
	var release: float
	var volume: float
	var wet: float
	var f0: float
	var f1: float
	var vib: float
	var q: float
	var sweep: String
	var phase := PackedFloat64Array()
	var detune := PackedFloat64Array()
	var pcm := PackedFloat32Array()
	var filters: Array[Biquad] = []
	var weights := PackedFloat64Array()
	var rng: RandomNumberGenerator

	func sample(rate: int) -> float:
		var t := float(age) / rate
		var raw := 0.0
		if kind == "pluck":
			raw = pcm[age]
		elif kind == "noise":
			raw = rng.randf_range(-1, 1)
			if age % 16 == 0:
				filters[0].setup(sweep, f0 * pow(f1 / f0, minf(1, t / duration)), q, rate)
		else:
			var glide := duration if kind == "tone" else 0.07
			var freq := f0 * pow(f1 / f0, minf(1, t / glide))
			if vib != 0:
				freq += f1 * vib * sin(TAU * 5.6 * t) * minf(1, t / minf(duration, 0.35))
			for i in phase.size():
				var p := phase[i]
				match wave:
					"sawtooth": raw += 2.0 * p - 1.0
					"square": raw += 1.0 if p < 0.5 else -1.0
					"triangle": raw += 1.0 - 4.0 * absf(p - 0.5)
					_: raw += sin(TAU * p)
				phase[i] = fposmod(p + freq * detune[i] / rate, 1.0)
		if not filters.is_empty():
			var filtered := 0.0
			for i in filters.size():
				filtered += filters[i].step(raw) * weights[i]
			raw = filtered
		var gain := volume
		if attack > 0 and t < attack:
			gain *= t / attack
		elif kind == "noise" or kind == "tone":
			if volume > 0:
				gain *= pow(0.0008 / volume, clampf((t - attack) / maxf(0.00001, duration - attack), 0, 1))
		elif release > 0 and t > duration:
			gain *= maxf(0, 1.0 - (t - duration) / release)
		age += 1
		return raw * gain


var sample_rate: int
var cursor := 0
var _voices: Array[Voice] = []
var _rng := RandomNumberGenerator.new()
var _strings: Dictionary = {}
var _delay := PackedFloat32Array()
var _tap_l: int
var _tap_r: int
var _tap_feedback: int


func _init(rate: int = 44100, rng_seed: int = -1) -> void:
	sample_rate = maxi(1000, rate)
	if rng_seed < 0:
		_rng.randomize()
	else:
		_rng.seed = rng_seed
	_tap_l = roundi(sample_rate * 0.043)
	_tap_r = roundi(sample_rate * 0.061)
	_tap_feedback = roundi(sample_rate * 0.089)
	_delay.resize(_tap_feedback + 1)


static func hz(note: float) -> float:
	return 440.0 * pow(2.0, (note - 69.0) / 12.0)


func _note(kind: String, dur: float, vol: float, o: Dictionary) -> Voice:
	var v := Voice.new()
	v.kind = kind
	v.start = cursor + maxi(0, roundi(float(o.get("at", 0)) * sample_rate))
	v.duration = maxf(dur, 1.0 / sample_rate)
	v.volume = vol
	v.wet = float(o.get("wet", 0))
	return v


func _filter(v: Voice, kind: String, freq: float, q: float, weight: float = 1.0) -> void:
	var filter := Biquad.new()
	filter.setup(kind, freq, q, sample_rate)
	v.filters.append(filter)
	v.weights.append(weight)


func _oscillators(v: Voice, cents: Array) -> void:
	v.phase.resize(cents.size())
	for detuning in cents:
		v.detune.append(pow(2.0, float(detuning) / 1200.0))


func voice(freq: float, dur: float, vol: float, o: Dictionary = {}) -> void:
	var v := _note("voice", dur, vol, o)
	v.attack = float(o.get("att", 0.02))
	v.release = float(o.get("rel", 0.1))
	v.length = ceili((v.duration + v.release) * sample_rate)
	v.f1 = maxf(1, freq)
	v.f0 = maxf(1, freq * float(o.get("bend", 1)))
	v.vib = float(o.get("vib", 0))
	v.wave = o.get("type", "sawtooth")
	_oscillators(v, o.get("detune", [0]))
	if o.has("bp"):
		for band: Array in o.bp:
			_filter(v, "bandpass", band[0], band[1], band[2])
	elif float(o.get("lp", 0)) > 0:
		_filter(v, "lowpass", o.lp, 0.70710678)
	_voices.append(v)


func tone(f0: float, f1: float, dur: float, vol: float, wave: String = "sine", o: Dictionary = {}) -> void:
	var v := _note("tone", dur, vol, o)
	v.attack = float(o.get("a", 0.003))
	v.length = ceili((v.duration + 0.03) * sample_rate)
	v.f0 = maxf(1, f0)
	v.f1 = maxf(12, f1)
	v.wave = wave
	_oscillators(v, [0])
	_voices.append(v)


func noise(dur: float, vol: float, f0: float, f1: float, o: Dictionary = {}) -> void:
	var v := _note("noise", dur, vol, o)
	v.attack = float(o.get("a", 0.002))
	v.rng = _rng
	v.length = ceili((v.duration + 0.03) * sample_rate)
	v.f0 = maxf(1, f0)
	v.f1 = maxf(30, f1)
	v.q = maxf(0.01, float(o.get("Q", 1)))
	v.sweep = o.get("type", "bandpass")
	_filter(v, v.sweep, v.f0, v.q)
	_voices.append(v)


func pluck(note: int, vol: float, o: Dictionary = {}) -> void:
	var dur := float(o.get("dur", 1))
	var bright := float(o.get("bright", 0.5))
	var key := Vector3(note, bright, dur)
	var v := _note("pluck", dur, vol, o)
	v.wet = float(o.get("wet", 0.15))
	if not _strings.has(key):
		var size := maxi(2, roundi(sample_rate / hz(note)))
		var ring := PackedFloat32Array()
		ring.resize(size)
		var p := 0.0
		for i in size:
			p += (_rng.randf_range(-1, 1) - p) * (0.25 + bright * 0.75)
			ring[i] = p
		var pcm := PackedFloat32Array()
		pcm.resize(maxi(1, roundi(sample_rate * dur)))
		for i in pcm.size():
			var j := i % size
			var value := ring[j]
			pcm[i] = value * (1.0 - float(i) / pcm.size())
			ring[j] = (value * (0.5 + bright * 0.3) + ring[(j + 1) % size] * (0.5 - bright * 0.3)) * 0.995
		_strings[key] = pcm
	v.pcm = _strings[key]
	v.length = v.pcm.size()
	_voices.append(v)


func render(count: int) -> PackedVector2Array:
	var pcm := PackedVector2Array()
	pcm.resize(maxi(0, count))
	for i in pcm.size():
		var dry := 0.0
		var wet := 0.0
		for j in range(_voices.size() - 1, -1, -1):
			var v := _voices[j]
			if cursor < v.start:
				continue
			var value := v.sample(sample_rate)
			dry += value
			wet += v.wet * value
			if v.age >= v.length:
				_voices.remove_at(j)
		var left := _delay[posmod(cursor - _tap_l, _delay.size())]
		var right := _delay[posmod(cursor - _tap_r, _delay.size())]
		_delay[cursor % _delay.size()] = wet + _delay[posmod(cursor - _tap_feedback, _delay.size())] * 0.72
		pcm[i] = Vector2(dry + 0.33 * left, dry + 0.33 * right)
		cursor += 1
	return pcm


static func render_tone(freq: float, dur: float, rate: int = 44100) -> PackedVector2Array:
	var synth := new(rate, 0)
	if dur > 0:
		synth.tone(freq, freq, dur, 0.3)
	return synth.render(roundi(dur * synth.sample_rate))


func taiko(at: float, v: float = 0.7, f: float = 98) -> void:
	tone(f * 1.5, f * 0.55, 0.42, v, "sine", {"at": at, "wet": 0.35})
	noise(0.07, v * 0.45, 900, 220, {"at": at, "type": "lowpass", "wet": 0.3})


func snare(at: float, v: float = 0.3) -> void:
	noise(0.18, v, 2400, 1100, {"at": at, "Q": 0.5, "wet": 0.15})
	tone(230, 150, 0.09, v * 0.7, "triangle", {"at": at})


func tick(at: float, v: float = 0.1, f: float = 1900) -> void:
	tone(f, f * 0.8, 0.03, v, "square", {"at": at})
	noise(0.015, v, 4200, 3600, {"at": at, "Q": 4})


func anvil(at: float, v: float = 0.1) -> void:
	for pair: Array in [[523, 1], [1397, 0.7], [2489, 0.45]]:
		tone(pair[0], pair[0] * 0.99, 0.5, v * pair[1], "triangle", {"at": at, "wet": 0.4})
	noise(0.04, v, 5000, 3000, {"at": at, "Q": 1})


func brass(note: int, dur: float, vol: float, at: float) -> void:
	voice(hz(note), dur, vol, {"at": at, "att": 0.05, "rel": 0.2, "lp": 2200, "detune": [-9, 0, 9], "wet": 0.3})


func choir(note: int, dur: float, vol: float, at: float) -> void:
	voice(hz(note), dur, vol * 3.2, {"at": at, "att": 0.25, "rel": 0.5, "bp": [[700, 6, 1], [1150, 7, 0.6], [2700, 8, 0.25]], "detune": [-12, -4, 4, 12], "vib": 0.006, "wet": 0.6})


func organ(note: int, dur: float, vol: float, at: float) -> void:
	voice(hz(note), dur, vol * 0.5, {"at": at, "type": "square", "att": 0.02, "lp": 1800, "detune": [-4, 4], "wet": 0.4})
	voice(hz(note + 12), dur, vol, {"at": at, "type": "sine", "att": 0.02, "wet": 0.4})


func flute(note: int, dur: float, vol: float, at: float) -> void:
	voice(hz(note), dur, vol, {"at": at, "type": "sine", "att": 0.08, "rel": 0.18, "vib": 0.018, "bend": 0.94, "wet": 0.5})
	noise(minf(dur, 0.5), vol * 0.5, hz(note) * 2, hz(note) * 2, {"at": at, "Q": 9, "a": 0.03, "wet": 0.3})


func bell_note(note: int, dur: float, vol: float, at: float) -> void:
	for pair: Array in [[1, 1], [2.76, 0.35], [5.4, 0.12]]:
		var freq := hz(note) * float(pair[0])
		tone(freq, freq * 0.997, maxf(0.6, dur * 1.6) / pow(pair[0], 0.4), vol * pair[1], "sine", {"at": at, "wet": 0.7})


func rise(f0: float, f1: float, dur: float, vol: float, at: float = 0) -> void:
	voice(f1, dur, vol, {"at": at, "att": dur * 0.8, "rel": 0.06, "bend": f0 / f1, "lp": 4200, "detune": [-15, 15], "wet": 0.4})


func ping(partials: Array, vol: float, dur: float, o: Dictionary = {}) -> void:
	for pair: Array in partials:
		tone(pair[0], pair[0] * 0.996, dur * _rng.randf_range(0.8, 1.2), pair[1] * vol, o.get("type", "sine"), {"at": o.get("at", 0), "wet": o.get("wet", 0.5)})

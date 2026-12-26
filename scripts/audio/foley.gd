extends Node

const Bank := preload("res://scripts/audio/audio_bank.gd")

var bus: StringName = &"Master"
var enabled := true
var _cache: Dictionary = {}
var _last: Dictionary = {}
var _voices: Array[Dictionary] = []
var _serial := 0


func _ready() -> void:
	set_process(false)


func take(group: String, requested: int = -1) -> int:
	var count: int = Bank.BANK.get(group, 0)
	if count == 0:
		return -1
	var index := requested % count if requested >= 0 else randi_range(0, count - 1)
	if requested < 0 and count > 1 and index == _last.get(group, -1):
		index = (index + 1) % count
	_last[group] = index
	return index


func recording(group: String, index: int) -> AudioStreamMP3:
	var path := Bank.path(group, index)
	if path.is_empty():
		return null
	if not _cache.has(path):
		if not ResourceLoader.exists(path, "AudioStreamMP3"):
			return null
		var stream := load(path) as AudioStreamMP3
		if stream == null:
			return null
		_cache[path] = stream
	return _cache[path]


static func timing(length: float, rate: float, options: Dictionary) -> Dictionary:
	var full := length / rate
	var at := float(options.get("at", 0))
	var ends := float(options.get("ends", 0))
	var duration := float(options.get("dur", 0))
	var skip := 0.0
	var loop: bool = options.get("loop", false)
	if ends != 0:
		var room := ends - at
		if room <= 0:
			return {}
		if full <= room:
			at = ends - full
		else:
			skip = (full - room) * rate
	var remaining := full - skip / rate
	var length_out := (duration if duration > 0 else 1.0) if loop else minf(duration if duration > 0 else full, remaining)
	var release := minf(length_out * 0.35, 0.25)
	return {"at": at, "skip": skip, "len": length_out,
		"up": minf(float(options.get("att", 0)), length_out - release),
		"release": release if loop or length_out < remaining - 0.01 else 0.0}


func play(group: String, options: Dictionary = {}) -> bool:
	if not enabled or not is_inside_tree():
		return false
	var stream := recording(group, take(group, int(options.get("i", -1))))
	if stream == null:
		return false
	var steady: bool = options.get("steady", false)
	var rate := clampf(float(options.get("rate", 1)) * (1.0 if steady else randf_range(0.96, 1.04)), 0.3, 3.0)
	var schedule := timing(stream.get_length(), rate, options)
	if schedule.is_empty():
		return false
	var loop: bool = options.get("loop", false)
	if loop:
		stream = stream.duplicate() as AudioStreamMP3
		stream.loop = true
	var target := StringName(options.get("out", bus))
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.pitch_scale = rate
	voice.bus = target
	var lowpass: AudioEffectLowPassFilter
	var lp := float(options.get("lp", 0))
	var wet := float(options.get("wet", 0))
	var effect_bus := &""
	if lp > 0 or wet > 0:
		_serial += 1
		effect_bus = StringName("VAT Foley %d:%d" % [get_instance_id(), _serial])
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, effect_bus)
		AudioServer.set_bus_send(index, target)
		if lp > 0:
			lowpass = AudioEffectLowPassFilter.new()
			lowpass.cutoff_hz = lp
			lowpass.resonance = 0.5
			AudioServer.add_bus_effect(index, lowpass)
		if wet > 0:
			AudioServer.add_bus_effect(index, reverb(wet))
		voice.bus = effect_bus
	add_child(voice)
	_voices.append({"player": voice, "bus": effect_bus, "filter": lowpass, "lp": lp,
		"lp1": float(options.get("lp1", 0)), "vol": float(options.get("vol", 0.5)),
		"age": -float(schedule.at), "start": randf() * stream.get_length() * 0.5 if loop and not steady else schedule.skip,
		"len": INF if steady else schedule.len, "up": schedule.up, "release": schedule.release,
		"started": false, "wet": wet})
	set_process(true)
	_advance(_voices.back(), 0.0)
	return true


static func reverb(wet: float) -> AudioEffectReverb:
	var effect := AudioEffectReverb.new()
	effect.room_size = 0.72
	effect.damping = 0.32
	effect.dry = 1.0
	effect.wet = wet * 0.33
	return effect


func _advance(state: Dictionary, delta: float) -> bool:
	state.age += delta
	var age: float = state.age
	if age < 0:
		return false
	var player: AudioStreamPlayer = state.player
	if age >= float(state.len):
		if player.playing:
			player.stop()
		return age >= float(state.len) + (2.2 if state.wet > 0 else 0.0)
	var gain: float = state.vol
	if age < float(state.up):
		gain *= age / float(state.up)
	if state.release > 0 and age > float(state.len) - float(state.release):
		gain *= (float(state.len) - age) / float(state.release)
	player.volume_linear = maxf(gain, 0)
	if state.filter != null and state.lp1 > 0:
		state.filter.cutoff_hz = state.lp * pow(state.lp1 / state.lp, minf(1, age / maxf(0.02, state.len)))
	if not state.started:
		state.started = true
		player.play(state.start)
	return false


func _process(delta: float) -> void:
	for index in range(_voices.size() - 1, -1, -1):
		var state := _voices[index]
		if _advance(state, delta):
			_discard(state)
			_voices.remove_at(index)
	if _voices.is_empty():
		set_process(false)


func _discard(state: Dictionary) -> void:
	var player: AudioStreamPlayer = state.player
	player.stop()
	player.stream = null
	player.queue_free()
	if state.bus != &"":
		var index := AudioServer.get_bus_index(state.bus)
		if index >= 0:
			AudioServer.remove_bus(index)


func _exit_tree() -> void:
	for state in _voices:
		_discard(state)
	_voices.clear()


func noise(dur: float, vol: float, f0: float, f1: float, options: Dictionary = {}) -> bool:
	var kind: String = options.get("type", "bandpass")
	var q := float(options.get("Q", 1))
	var at := float(options.get("at", 0))
	var attack := float(options.get("a", 0.002))
	var o := {"at": at, "wet": options.get("wet", 0)}
	var hi := maxf(f0, f1)
	var v := minf(1, vol * 1.5)
	if dur >= 2.5:
		return play("wind", o.merged({"vol": v * 1.3, "dur": dur, "att": minf(attack, dur * 0.6), "loop": true, "lp": clampf(f0 * 4, 500, 12000), "lp1": clampf(f1 * 4, 500, 12000)}))
	if dur <= 0.09:
		if q >= 4:
			return play("spark", o.merged({"vol": v, "dur": maxf(0.08, dur * 2), "rate": 1.2}))
		if f0 >= 4000:
			return play("cut", o.merged({"vol": v * 0.8, "dur": 0.12, "rate": 1.3}))
		return play("knock", o.merged({"vol": v, "dur": 0.18, "rate": clampf(f0 / 1800, 0.7, 1.6)}))
	if attack >= dur * 0.4:
		if f1 > f0 * 1.5:
			play("swell", o.merged({"vol": v * 0.7, "ends": at + dur, "rate": 1.2}))
			return play("wind", o.merged({"vol": v, "dur": dur, "att": dur * 0.8, "loop": true, "lp": clampf(f0 * 3, 400, 9000), "lp1": clampf(f1 * 3, 400, 12000)}))
		return play("wind", o.merged({"vol": v * 1.2, "dur": dur, "att": dur * 0.7, "loop": true, "lp": clampf(f0 * 4, 400, 9000), "lp1": clampf(f1 * 4, 400, 9000)}))
	if kind == "lowpass" or hi <= 500:
		if dur > 0.35:
			return play("rock", o.merged({"vol": v, "rate": clampf(0.9 - dur * 0.2, 0.5, 0.85), "dur": dur * 1.4, "lp": clampf(hi * 5, 500, 6000)}))
		return play("thud", o.merged({"vol": v, "rate": 0.85, "lp": clampf(hi * 6, 700, 7000)}))
	if q >= 5:
		return play("spark", o.merged({"vol": v, "dur": dur * 1.2}))
	var short := dur < 0.3
	return play("swish" if short else "whoosh", o.merged({"vol": v * 1.1, "rate": clampf((0.2 if short else 0.5) / dur, 0.55, 1.5) * (0.85 if f1 < f0 else 1.0), "dur": dur * 1.3, "lp": clampf(hi * 3, 1500, 16000)}))


func tone(f0: float, f1: float, dur: float, vol: float, kind: String = "sine", options: Dictionary = {}) -> bool:
	if f0 <= 0:
		return false
	var at := float(options.get("at", 0))
	var attack := float(options.get("a", 0.003))
	var o := {"at": at, "wet": options.get("wet", 0)}
	var v := minf(1, vol * 1.4)
	var ratio := f1 / f0
	if f0 < 200 and ratio <= 1.1:
		if attack >= dur * 0.25 or (dur > 1 and kind == "sawtooth"):
			if dur > 1.8:
				return play("wind", o.merged({"vol": v, "dur": dur, "att": attack, "loop": true, "lp": 420}))
			return play("growl", o.merged({"vol": v * 0.9, "rate": 0.7, "dur": dur * 1.2, "att": minf(attack, dur * 0.5)}))
		if dur < 0.35:
			return play("thud", o.merged({"vol": v, "rate": clampf(f0 / 130, 0.6, 1.2), "lp": 1600}))
		return play("boom", o.merged({"vol": v * 0.9, "rate": clampf(f0 / 110, 0.5, 0.95), "dur": maxf(0.5, dur * 1.3), "lp": 1800}))
	if ratio > 1.4:
		return play("swell", o.merged({"vol": v * 1.1, "ends": at + dur, "rate": clampf(sqrt(ratio), 1, 1.8), "att": dur * 0.3}))
	if ratio < 0.67:
		if f0 < 600:
			return play("thud", o.merged({"vol": v, "rate": clampf(f0 / 220, 0.6, 1.4)}))
		return play("whoosh", o.merged({"vol": v, "rate": 0.8, "dur": dur * 1.3}))
	if dur < 0.1:
		return play("tap", o.merged({"vol": v, "rate": clampf(f0 / 600, 0.8, 2)}))
	return play("bell", o.merged({"vol": v * 0.9, "rate": clampf(f0 / 660, 0.4, 2.6), "dur": maxf(1, dur * 1.5), "att": attack if attack > 0.1 else 0.0, "i": 0}))

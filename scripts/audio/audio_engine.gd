extends Node

const Foley := preload("res://scripts/audio/foley.gd")
const Synth := preload("res://scripts/audio/synth.gd")
const Score := preload("res://scripts/audio/score.gd")
const RATE := 32000
const BUFFER := 0.14
const TELLS := false

var vol := {"sfx": 0.8, "music": 0.55}
var theme := ""
var level := -1
var beat := 0
var storm := false
var gore := false
var muted := false
var _next := 0.1
var _foley: Foley
var _synth: Synth
var _output: AudioStreamGeneratorPlayback
var _buses: Dictionary = {}
var _running := false


func _ready() -> void:
	set_process(false)


func start() -> void:
	if _running or not is_inside_tree():
		return
	_running = true
	if DisplayServer.get_name() == "headless":
		return
	var master := _bus("mix", &"Master")
	var compressor := AudioEffectCompressor.new()
	compressor.threshold = -14
	compressor.ratio = 5
	AudioServer.add_bus_effect(AudioServer.get_bus_index(master), compressor)
	var music_bus := _bus("music", master)
	var sfx_bus := _bus("sfx", master)
	_apply_volume("music")
	_apply_volume("sfx")
	set_muted(muted)
	_foley = Foley.new()
	_foley.bus = sfx_bus
	add_child(_foley)
	ambience()
	_synth = Synth.new(RATE)
	var player := AudioStreamPlayer.new()
	var stream := AudioStreamGenerator.new()
	stream.mix_rate_mode = AudioStreamGenerator.MIX_RATE_CUSTOM
	stream.mix_rate = RATE
	stream.buffer_length = BUFFER
	player.stream = stream
	player.bus = music_bus
	add_child(player)
	player.play()
	_output = player.get_stream_playback() as AudioStreamGeneratorPlayback
	set_process(_output != null)
	_process(0)


func _bus(key: String, target: StringName) -> StringName:
	var name_out := StringName("VAT %d %s" % [get_instance_id(), key])
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, name_out)
	AudioServer.set_bus_send(index, target)
	_buses[key] = name_out
	return name_out


func _exit_tree() -> void:
	for key in ["music", "sfx", "mix"]:
		var index := AudioServer.get_bus_index(_buses.get(key, &""))
		if index >= 0:
			AudioServer.remove_bus(index)


func set_volume(key: String, value: float) -> void:
	if vol.has(key):
		vol[key] = clampf(value, 0, 1)
		_apply_volume(key)


func _apply_volume(key: String) -> void:
	var index := AudioServer.get_bus_index(_buses.get(key, &""))
	if index >= 0:
		AudioServer.set_bus_volume_linear(index, vol[key])


func set_muted(value: bool) -> void:
	muted = value
	var index := AudioServer.get_bus_index(_buses.get("mix", &""))
	if index >= 0:
		AudioServer.set_bus_mute(index, value)


func music(next_level: int) -> void:
	if next_level > 0 and level < 1:
		beat = 0
	level = clampi(next_level, -1, 4)


func exploration(battle: int, zone: String) -> void:
	theme = "wildfight" if battle > 0 else ("wildhollow" if zone in ["hollow", "infinity"] else "wild")
	music(battle if battle > 0 else 1)


func _process(_delta: float) -> void:
	if _output != null:
		var count := _output.get_frames_available()
		if count > 0:
			_output.push_buffer(render_music(_synth, count))


func render_music(synth: Synth, count: int) -> PackedVector2Array:
	var now := float(synth.cursor) / synth.sample_rate
	var through := now + float(maxi(0, count)) / synth.sample_rate
	var sixteenth := 15.0 / Score.bpm(level, theme)
	while _next < through:
		Score.seq(synth, beat, _next - now, level, sixteenth, theme)
		beat += 1
		_next += sixteenth
	return synth.render(count)


func ambience() -> void:
	p("wind", {"i": 0, "vol": 0.09, "loop": true, "steady": true})


func p(group: String, options: Dictionary = {}) -> bool:
	return _foley != null and _foley.play(group, options)


func tone(f0: float, f1: float, dur: float, v: float = 0.3, kind: String = "sine", options: Dictionary = {}) -> void:
	if options.get("out") == &"music":
		if _synth != null:
			_synth.tone(f0, f1, dur, v, kind, options)
	elif _foley != null:
		_foley.tone(f0, f1, dur, v, kind, options)


func noise(dur: float, v: float, f0: float, f1: float, options: Dictionary = {}) -> void:
	if options.get("out") == &"music":
		if _synth != null:
			_synth.noise(dur, v, f0, f1, options)
	elif _foley != null:
		_foley.noise(dur, v, f0, f1, options)


func feedback(kind: StringName) -> void:
	match kind:
		&"light_hit": hit(false, "Lightning")
		&"heavy_hit": hit(true, "Lightning")
		&"perfect":
			parry()
			elem("Lightning", "swing")
		&"guard": guard()
		&"hurt": hurt()
		&"break": break_()


func swing(heavy: bool = false) -> void:
	p("whoosh" if heavy else "swish", {"vol": 0.75 if heavy else 0.45, "rate": 0.85 if heavy else 1.05})
	if heavy:
		p("blade", {"vol": 0.35, "rate": 0.9, "at": 0.04})


func hit(heavy: bool = false, element: String = "", bare: bool = false) -> void:
	if bare:
		p("punch", {"vol": 1, "rate": 0.9 if heavy else 1.05})
		p("thud", {"vol": 0.6 if heavy else 0.35, "rate": 1.1})
	else:
		p("cut", {"vol": 0.8 if heavy else 0.6, "rate": 0.85 if heavy else 1.0})
		p("knock", {"vol": 0.65 if heavy else 0.4, "at": 0.006})
	if heavy:
		p("thud", {"vol": 0.9, "rate": 0.7, "wet": 0.4})
		p("flesh", {"vol": 0.3, "rate": 0.9, "at": 0.02})
		p("knock" if bare else "clash", {"vol": 0.25, "rate": 0.8, "at": 0.03, "wet": 0.5})
	elem(element, "heavy" if heavy else "hit")


func elem(element: String, kind: String = "hit") -> void:
	var big := kind == "power"
	var heavy := kind == "heavy"
	var v := float({"swing": 0.5, "hit": 0.75, "heavy": 1, "dash": 0.6, "power": 1}.get(kind, 0))
	match element:
		"Lightning":
			p("volt", {"vol": 0.7 * v, "dur": 0.9 if big else (0.45 if heavy else 0.22), "rate": 1.3 if kind == "dash" else 1.0})
			if heavy or big: p("thunder", {"vol": 0.45 * v, "dur": 1.8 if big else 0.55, "rate": 1.25, "wet": 0.3})
			if big: p("volt", {"vol": 0.4 * v, "at": 0.18, "rate": 0.75, "dur": 0.7, "wet": 0.4})
		"Wind":
			p("gust", {"vol": 0.7 * v, "rate": 0.8 if heavy or big else 1.15, "dur": 1.4 if big else 0.5})
			if heavy: p("swish", {"vol": 0.4 * v, "rate": 0.8, "at": 0.07})
			if big:
				p("gust", {"vol": 0.55 * v, "at": 0.15, "rate": 0.6, "wet": 0.5})
				p("wind", {"vol": 0.9 * v, "dur": 1.5, "att": 0.5, "loop": true, "lp": 900, "lp1": 6000})
		"Corrosion":
			if kind != "swing": p("bubble", {"vol": 0.55 * v, "dur": 1.2 if big else 0.35, "rate": 0.9})
			p("hiss", {"vol": (0.25 if kind == "swing" else 0.4) * v, "dur": 1.3 if big else (0.7 if heavy else 0.3), "rate": 0.8, "at": 0.02})
			if heavy or big: p("flesh", {"vol": 0.55 * v, "rate": 0.65})
			if big: p("water", {"vol": 0.4 * v, "rate": 0.55, "at": 0.12, "wet": 0.4})
		"Fire", "Light":
			p("flame", {"vol": 0.7 * v, "dur": 1.2 if big else 0.4, "rate": 1.2 if kind == "dash" else 0.9})
			if heavy or big: p("fire", {"vol": 0.6 * v, "rate": 0.85, "wet": 0.3})
			if big: p("boom", {"vol": 0.4 * v, "rate": 0.7, "at": 0.05, "dur": 1})


func zap(v: float = 0.7) -> void:
	p("spark", {"vol": 0.38 * v, "dur": 0.35})
	p("spark", {"vol": 0.22 * v, "rate": 1.4, "at": 0.06, "dur": 0.2})


func parry(fin: bool = false) -> void:
	p("clash", {"vol": 1.0 if fin else 0.85, "rate": 0.9 if fin else 1.05, "wet": 0.35})
	p("clang", {"vol": 0.7 if fin else 0.35, "wet": 0.5})
	p("thud", {"vol": 0.7 if fin else 0.35, "rate": 0.6 if fin else 1.0})
	if fin:
		p("gong", {"vol": 0.25, "rate": 1.4, "at": 0.03, "wet": 0.6})
		p("whoosh", {"vol": 0.35, "rate": 0.7, "at": 0.08})


func guard() -> void:
	p("guard", {"vol": 0.85})
	p("thud", {"vol": 0.35, "rate": 1.1})


func tell(red: bool) -> void:
	if not TELLS:
		return
	if red:
		for at: float in [0.0, 0.13]:
			p("gong", {"vol": 0.4, "rate": 0.9, "at": at, "dur": 0.2})
	else:
		p("chime", {"vol": 0.35, "rate": 1.4})


func dodge(perfect: bool = false) -> void:
	p("swish", {"vol": 0.5, "rate": 0.7})
	p("cloth", {"vol": 0.45, "dur": 0.25})
	if perfect:
		p("swell", {"vol": 0.25, "rate": 1.8, "ends": 0.22})
		p("chime", {"vol": 0.3, "at": 0.18, "wet": 0.9})


func hurt() -> void:
	p("punch", {"vol": 0.9, "rate": 0.75})
	p("thud", {"vol": 0.8, "rate": 0.65})
	p("flesh", {"vol": 0.35, "rate": 0.85})


func punch() -> void:
	p("swish", {"vol": 0.4, "rate": 0.8})
	p("punch", {"vol": 0.9, "at": 0.05})


func boom(big: float = 1) -> void:
	p("boom", {"vol": minf(1, 0.55 + 0.25 * big), "rate": clampf(1.15 - big * 0.25, 0.55, 1.15), "dur": 1.6 * big, "wet": 0.5})
	p("thud", {"vol": 0.7, "rate": 0.6})
	p("rock", {"vol": 0.4 * minf(1.5, big), "rate": 0.75, "at": 0.08, "wet": 0.6})
	if big >= 1.5: p("blast", {"vol": 0.6, "wet": 0.6})


func wave() -> void:
	p("swell", {"vol": 0.35, "rate": 1.6, "ends": 0.14})
	p("whoosh", {"vol": 0.7, "rate": 0.7, "at": 0.1, "wet": 0.4})
	p("boom", {"vol": 0.35, "rate": 0.9, "at": 0.12, "dur": 0.7})


func thunder(v: float = 1) -> void:
	p("spark", {"vol": 0.5 * v, "rate": 0.8, "dur": 0.3})
	p("thunder", {"vol": minf(1, 0.7 * v), "dur": 2.4, "wet": 0.3})
	p("boom", {"vol": 0.3 * v, "rate": 0.7, "at": 0.02, "dur": 0.8})


func splash(v: float = 1) -> void:
	p("water", {"vol": 0.45 * v, "rate": 0.8})
	p("flesh", {"vol": 0.4 * v, "at": 0.02})
	p("thud", {"vol": 0.25 * v, "rate": 1.1, "lp": 900})


func glass(v: float = 1) -> void:
	if gore:
		splash(v * 0.8)
	elif storm:
		thunder(v * 0.7)
	else:
		p("glass", {"vol": minf(0.8, 0.4 * v), "wet": 0.4})
		if v > 1: p("glass", {"vol": 0.35, "rate": 0.75, "at": 0.06, "wet": 0.5})


func vanish() -> void:
	p("swell", {"vol": 0.2, "rate": 1.8, "ends": 0.09})
	p("swish", {"vol": 0.4, "rate": 0.65, "at": 0.07, "wet": 0.5})
	p("cloth", {"vol": 0.3, "at": 0.02, "dur": 0.2})


func roar() -> void:
	p("roar", {"vol": 0.9, "rate": 0.9, "dur": 2.6, "wet": 0.5})
	p("roar", {"vol": 0.45, "rate": 0.65, "at": 0.08, "dur": 2.2, "wet": 0.6})
	boom(1.2)


func break_() -> void:
	p("rock", {"vol": 0.7, "wet": 0.5})
	p("glass", {"vol": 0.55, "rate": 0.8, "wet": 0.5})
	p("clang", {"vol": 0.4, "rate": 0.7, "wet": 0.6})
	boom(0.8)


func aura() -> void:
	p("swell", {"vol": 0.4, "rate": 1.1, "ends": 0.9, "wet": 0.4})
	p("wind", {"vol": 0.7, "dur": 1.1, "att": 0.6, "loop": true, "lp": 500, "lp1": 6000})
	for i in 4:
		p("spark", {"vol": 0.2, "at": i * 0.18 + randf() * 0.05, "dur": 0.2})


func crackle(k: float = 0) -> void:
	p("spark", {"vol": 0.2 + k * 0.2, "rate": 0.9 + k * 0.4, "at": randf() * 0.1, "dur": 0.3})
	p("wind", {"vol": 0.25 + k * 0.25, "dur": 0.4, "att": 0.15, "loop": true, "lp": 700 + k * 3000})


func ultimate() -> void:
	aura()
	p("unsheathe", {"vol": 0.4, "at": 0.65, "wet": 0.7})
	p("gong", {"vol": 0.55, "rate": 0.7, "at": 0.75, "wet": 0.6})
	p("blast", {"vol": 0.8, "at": 0.75, "wet": 0.6})
	p("boom", {"vol": 0.7, "rate": 0.55, "at": 0.75})


func cut() -> void:
	p("unsheathe", {"vol": 0.7, "rate": 1.1})
	p("swish", {"vol": 0.4, "rate": 0.8, "at": 0.08})
	p("thud", {"vol": 0.4, "rate": 0.6, "at": 0.12})


func footfall(v: float = 1) -> void:
	p("step", {"vol": 0.4 * v, "rate": randf_range(0.85, 1.05)})


func land(k: float = 0.5) -> void:
	p("thud", {"vol": 0.3 + k * 0.5, "rate": 1.15 - k * 0.45})
	p("step", {"vol": 0.4 + k * 0.3, "rate": 0.75})
	if k > 0.6: p("rock", {"vol": 0.25, "at": 0.03, "dur": 0.6})


func heartbeat() -> void:
	p("heart", {"vol": 0.8})


func sting(kind: String) -> void:
	if _synth == null:
		return
	match kind:
		"vs":
			_synth.taiko(0, 0.9, 62)
			_chord([50, 57, 62], 0, 0.25, 0.07)
			_synth.taiko(0.3, 1, 55)
			_chord([46, 58, 65], 0.3, 1, 0.08)
			_synth.noise(1.4, 0.2, 6000, 3000, {"at": 0.3, "type": "highpass", "wet": 0.6})
		"phase":
			for at: float in [0.0, 0.16, 0.32]:
				_synth.taiko(at, 0.5 + at, 80)
			_synth.taiko(0.5, 1, 55)
			for note: int in [60, 63, 66]:
				_synth.choir(note, 1.1, 0.05, 0.5)
			_chord([48, 54], 0.5, 1, 0.07)
		"win":
			for pair: Array in [[60, 0], [64, 0.16], [67, 0.32]]:
				_chord([pair[0]], pair[1], 0.12, 0.09)
			_chord([60, 67, 72, 76], 0.5, 1.4, 0.06)
			_synth.taiko(0.5, 0.9, 65)
		_:
			for pair: Array in [[55, 0], [51, 0.35], [48, 0.7]]:
				_chord([pair[0], pair[0] - 12], pair[1], 1.4 if pair[1] > 0.5 else 0.3, 0.07)
			_synth.taiko(0.7, 0.8, 50)


func _chord(notes: Array, at: float, dur: float, v: float) -> void:
	for note: int in notes:
		_synth.brass(note, dur, v, at)


func ui(k: int = 0) -> void:
	if k == 1:
		p("unsheathe", {"vol": 0.3, "rate": 1.25, "dur": 0.35, "i": 0})
		p("tap", {"vol": 0.35, "i": 0})
	elif k != 0:
		p("page", {"vol": 0.12, "dur": 0.25})
	else:
		p("tap", {"vol": 0.22, "rate": 1.5, "i": 1})


func toll() -> void:
	p("gong", {"vol": 0.8, "rate": 0.42, "wet": 0.9, "i": 0})
	p("bell", {"vol": 0.25, "rate": 0.4, "wet": 0.9, "i": 0})


func bell() -> void:
	p("bell", {"vol": 0.8, "rate": 0.55, "wet": 0.8, "i": 0})
	p("gong", {"vol": 0.3, "rate": 0.7, "wet": 0.8, "i": 1})

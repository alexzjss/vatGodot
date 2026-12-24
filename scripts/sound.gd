class_name Snd
extends Node
# effects from a small pool of players, and one theme at a time that fades into the next.  Use: Snd.play("hit"), Snd.music("cronos", 2)

const VOICES := 14
static var sfx_volume := 0.8
static var music_volume := 0.55
static var _one: Snd
static var _cache := {}

var pool: Array[AudioStreamPlayer] = []
var next := 0
var deck: Array[AudioStreamPlayer] = []
var live := 0
var playing := ""
var last := {}   # name -> time it was last started, so a crowd of blows does not stack into noise

static func _me() -> Snd:
	if _one == null or not is_instance_valid(_one):
		_one = Snd.new()
		_one.process_mode = Node.PROCESS_MODE_ALWAYS
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_one)
	return _one

func _init() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = -60.0
		add_child(p)
		deck.append(p)

static func _stream(n: String) -> AudioStream:
	if not _cache.has(n):
		var path := "res://assets/audio/%s.ogg" % n
		_cache[n] = load(path) if ResourceLoader.exists(path) else null
	return _cache[n]

static func play(n: String, volume := 1.0, pitch := 0.06) -> void:
	var s := _me()
	if not s.is_inside_tree():
		return
	var now := Time.get_ticks_msec()
	if now - int(s.last.get(n, -1000)) < 55:
		return
	s.last[n] = now
	var stream := _stream(n)
	if stream == null:
		return
	var p := s.pool[s.next]
	s.next = (s.next + 1) % VOICES
	p.stream = stream
	p.volume_db = linear_to_db(maxf(0.001, volume * sfx_volume))
	p.pitch_scale = 1.0 + randf_range(-pitch, pitch)
	p.play()

## theme: a boss id (or "menu"); level: the phase, 1 to 3
static func music(theme: String, level := 1) -> void:
	var s := _me()
	theme = {"sata": "shade", "mamonwild": "mamon"}.get(theme, theme)
	var name := "music_menu" if theme == "menu" else "music_%s_%d" % [theme, clampi(level, 1, 3)]
	if theme != "menu" and _stream(name) == null:
		name = "music_base_%d" % clampi(level, 1, 3)
	if name == s.playing:
		return
	if not s.is_inside_tree():
		(func(): Snd.music(theme, level)).call_deferred()
		return
	var stream := _stream(name)
	if stream == null:
		return
	s.playing = name
	(stream as AudioStreamOggVorbis).loop = true
	s.live = 1 - s.live
	var p := s.deck[s.live]
	p.stream = stream
	p.volume_db = -30.0
	p.play()

static func hush() -> void:
	var s := _me()
	s.playing = ""
	s.live = 1 - s.live
	s.deck[s.live].stop()

func _process(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, 0.05)
	for i in 2:
		var p := deck[i]
		var want := linear_to_db(maxf(0.001, music_volume)) if i == live and playing != "" else -60.0
		p.volume_db = move_toward(p.volume_db, want, real * 45.0)
		if p.volume_db <= -59.0 and i != live and p.playing:
			p.stop()

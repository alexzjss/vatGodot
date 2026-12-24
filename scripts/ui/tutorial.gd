class_name Tutorial
extends CanvasLayer
# Um tutorial curto, jogado: Cronos fica parado (só ataca nas lições de esquiva e parry), ninguém cai,
# e cada lição avança quando o jogador faz o que ela pede.

## [key, title, text, how many times]
const STEPS := [
	["move", "Movimento", "Ande com {move}. Gire a câmera com {camera}.", 6],
	["light", "Golpes leves", "Chegue perto de Cronos e acerte com {light}. Aperte em sequência.", 3],
	["launch", "Lançar", "Aperte {light}, {light} e então {heavy} para jogá-lo para o alto.", 1],
	["air", "Combo aéreo", "Lance de novo ({light} {light} {heavy}) e siga batendo no ar com {light}.", 2],
	["dodge", "Esquiva", "Ele vai atacar. Aperte {dodge} na hora do golpe.", 2],
	["parry", "Parry", "Quando o brilho for dourado, aperte {parry} um instante antes do golpe.", 1],
	["skill", "Habilidade", "Use uma habilidade com {skill} ou {skill2}. Ela também cancela um golpe que acertou.", 1],
	["swap", "Troca", "Troque de herói com {swap}.", 1],
	["ult", "Supremo", "Sua barra está cheia. Solte o supremo com {ult}.", 1],
]

var game: Game
var step := 0
var got := 0.0
var done := false
var cheer := 0.0        # seconds left of the "Boa!" between lessons
var card: Art
var _from := {}         # counters when the lesson started
var _at := Vector3.ZERO
var _swing := ""        # the foe's attack already counted as dodged
var _since := 0
var _wait := 1.5
var t := 0.0

class Art extends Control:
	var tut: Tutorial

	func _draw() -> void:
		var s := size
		var come := 1.0 - pow(1.0 - clampf(tut.t * 4.0, 0.0, 1.0), 3.0)
		if tut.game.paused:
			return
		if tut.done:
			draw_rect(Rect2(Vector2.ZERO, s), Color(UiKit.INK, 0.6))
			UiKit.stroke(self, Vector2(s.x * 0.12, s.y * 0.5), Vector2(s.x * 0.12 + s.x * 0.76 * come, s.y * 0.44), 120.0, UiKit.RED)
			UiKit.text(self, "TUTORIAL COMPLETO", Vector2(0, s.y * 0.49), 130, UiKit.PAPER, UiKit.title(), HORIZONTAL_ALIGNMENT_CENTER, s.x)
			var hints: Array = [[Prompts.key("restart"), "voltar ao menu"]]
			UiKit.hints(self, Vector2((s.x - UiKit.hints_width(hints, 30)) * 0.5, s.y * 0.66), hints, 30)
			return
		var d: Array = Tutorial.STEPS[tut.step]
		var w := 900.0
		var at := Vector2(s.x * 0.5 - w * 0.5, 176 - (1.0 - come) * 60.0)
		UiKit.slab(self, at, w, 140, Color(UiKit.INK, 0.86 * come), 0.3)
		UiKit.stroke(self, at + Vector2(20, -4), at + Vector2(w * 0.7, -4), 14.0, UiKit.RED)
		UiKit.text(self, "LIÇÃO %d/%d" % [tut.step + 1, Tutorial.STEPS.size()], at + Vector2(58, 36), 22, UiKit.GOLD)
		var count := "" if d[0] == "move" else "%d/%d" % [mini(int(tut.got), d[3]), d[3]]
		UiKit.text(self, count, at + Vector2(w - 170, 36), 26, UiKit.PAPER, null, HORIZONTAL_ALIGNMENT_RIGHT, 160)
		UiKit.text(self, d[1], at + Vector2(52, 82), 48, UiKit.PAPER, UiKit.title())
		UiKit.text(self, tut.filled(d[2]), at + Vector2(42, 122), 27, UiKit.PAPER)
		UiKit.slab(self, at + Vector2(12, 140), (w - 30) * clampf(tut.got / float(d[3]), 0.0, 1.0), 7, UiKit.GOLD, 0.3)
		if tut.cheer > 0.0:
			UiKit.text(self, "BOA!", Vector2(0, 430), 96, Color(UiKit.GOLD, clampf(tut.cheer * 3.0, 0.0, 1.0)), UiKit.title(), HORIZONTAL_ALIGNMENT_CENTER, s.x)

static func setup() -> Dictionary:
	return {"queue": ["cronos"], "index": 0, "arena": "courtyard", "hero": 0, "mode": "tutorial", "menu": false}

func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	card = Art.new()
	card.tut = self
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	_begin()

func filled(text: String) -> String:
	for a: String in Prompts.KEYS:
		text = text.replace("{%s}" % a, Prompts.key(a))
	return text

func key() -> String:
	return "" if done else str(STEPS[step][0])

func _count(names: Array) -> int:
	var n := 0
	for k: String in names:
		n += int(game.log_events.get(k, 0))
	return n

const EVENTS := {"light": ["hit_l1", "hit_l2", "hit_l3", "hit_l4"], "launch": ["hit_launch"], "air": ["hit_air"], "parry": ["parried"], "ult": ["ultimate"]}

func _begin() -> void:
	got = 0.0
	t = 0.0
	_wait = 1.2
	_swing = ""
	_since = game.active
	_at = game.heroes[game.active].position
	_from = game.log_events.duplicate()
	if key() == "ult":
		for h in game.heroes:
			h.energy = 100.0

func _advance() -> void:
	step += 1
	Snd.play("parry", 0.7, 0.0)
	cheer = 0.9
	if step >= STEPS.size():
		step = STEPS.size() - 1
		done = true
		t = 0.0
		Snd.play("win", 0.8, 0.0)
	else:
		_begin()

## keeps the sparring harmless: nobody falls, allies stand back, the foe waits to be told
func _calm() -> void:
	var b := game.boss
	b.wait = 999.0
	b.hp = maxf(b.hp, b.max_hp * 0.6)
	for i in game.heroes.size():
		var h := game.heroes[i]
		h.hp = h.max_hp
		# the one in play too: on a swap his head must not act before this runs again
		h.think = 999.0
		if i != game.active:
			h.wish = Vector3.ZERO
	if key() in ["skill", "launch", "air"]:
		game.heroes[game.active].energy = 100.0

func _process(dt: float) -> void:
	card.queue_redraw()
	if game.paused:
		return
	t += dt
	cheer -= dt
	_calm()
	if done:
		return
	var me := game.heroes[game.active]
	var k := key()
	match k:
		"move":
			var moved := Vector2(me.position.x - _at.x, me.position.z - _at.z).length()
			_at = me.position
			if me.st == "move":
				got += moved
		"dodge", "parry":
			_provoke(dt, me, k)
		"skill":
			if me.st == "skill" and game.ult_t < 0.0:
				got = 1.0
		"swap":
			if game.active != _since:
				got = 1.0
		"ult":
			if game.ult_t < 0.0 and me.energy < 100.0 and _count(["ultimate"]) == int(_from.get("ultimate", 0)):
				me.energy = 100.0
	if k == "dodge":
		if me.st == "dodge" and game.boss.st == "attack" and _swing == "open":
			_swing = "taken"
			got += 1.0
	elif EVENTS.has(k):
		var before := 0
		for n: String in EVENTS[k]:
			before += int(_from.get(n, 0))
		got = _count(EVENTS[k]) - before
	# the ultimate finishes before the card of the end comes up
	if got >= float(STEPS[step][3]) and game.ult_t < 0.0:
		_advance()

## in the lessons of defence the foe swings every few seconds, once the hero is near enough
func _provoke(dt: float, me: Hero, k: String) -> void:
	var b := game.boss
	if b.st != "idle":
		return
	_wait -= dt
	var d := b.flat(me.position).length()
	if _wait > 0.0 or d > 3.4 + b.radius:
		return
	var pick := _attack_for(b, k)
	if pick == "":
		return
	_wait = 2.2
	_swing = "open"
	b.target = me
	b.start(pick)

## a plain swing in front of him: one that can be parried, when the lesson asks for it
func _attack_for(b: Boss, k: String) -> String:
	for n: String in b.attacks:
		var a: Dictionary = b.attacks[n]
		var hits: Array = a.get("hits", [])
		if hits.is_empty() or a.has("leap") or a.has("proj") or a.has("fan") or a.has("rings") or a.get("center", 0):
			continue
		var x: Dictionary = hits[0]
		if (k == "parry" and x.get("kind", "p") != "p") or float(x.get("t", 0.0)) < 0.3:
			continue
		return n
	return ""

func _input(e: InputEvent) -> void:
	if done and t > 0.8 and not e.is_echo() and (e.is_action_pressed("restart") or e.is_action_pressed("menu") or e.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()
		game.leave("menu")

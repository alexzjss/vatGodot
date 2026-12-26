extends "task_base.gd"

const CINZAS := [
	[&"", "Um campo de cinzas sob a lua vermelha. Estátuas de bestas fazem uma roda, com uma fênix no meio.", 5.5],
	[&"", "Entre as cinzas, pedras de meteoro refinadas: as Pedras Primevas. Cada um assume uma cor."],
	[&"mikhail", "Roxo.", 2.6, &"outfit"],
	[&"shinkai", "Laranja. Combina comigo.", 3.0, &"outfit"],
	[&"thomas", "Metade de cada. Claro.", 3.0, &"outfit"],
	[&"", "Alguma coisa se descola do corpo de Mikhail. O Trovão Branco sai dele e fica de pé nas cinzas.", 5.5, &"trovao_emerges"],
	[&"thomas", "Ele estava aí dentro esse tempo todo?"],
	[&"", "No alto, um navio pirata atravessa a névoa. Alguém está de pé na proa.", 0.0, &"bell"],
]
const CONVES := [
	[&"", "O navio voador do capitão Jack Ward vira o transporte do grupo.", 4.5],
	[&"jackward", "Todos a bordo. Daqui pra frente, vocês andam no meu navio."],
	[&"", "A bordo estão Alice e Mona Aristmongard, guardiã de um Codex."],
	[&"", "Mais tarde, o grupo cai numa caverna, e a água amortece a queda.", 4.5],
]
const DUELO := {"boss": &"trovao2", "arena": &"cavernaMemorias", "task": &"Duelo",
	"retry": "Tentar de novo a partir da caverna"}

var next_leg := {}
var advance := false
var charge := false
var _beats: Array
var _beat := -1
var _age := 0.0
var _held := 0.0
var _released := false
var _leaving := false


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	var ashes := id == &"Cinzas"
	_beats = CINZAS if ashes else CONVES
	var destination := {"boss": &"cinzeiro", "arena": &"navioVoador", "task": &"Conves",
		"last": true, "to": DUELO} if ashes else DUELO
	next_leg = data.get("to", destination).duplicate(true)
	advance = false
	charge = false
	_beat = -1
	_age = 0.0
	_held = 0.0
	_released = false
	_leaving = false
	hud.cinematic = true
	set_objective(&"scene", {"beat": _beat, "total": _beats.size()})


func _on_step(dt: float) -> void:
	if _beat < 0:
		_next_beat()
	_age += dt
	if _leaving:
		if _age > 0.8:
			emit_feedback(&"shift", next_leg)
			finish(&"exit")
		return
	if not charge:
		_released = true
	_held = _held + dt if charge and _released else 0.0
	hud.skip = clampf(_held / 0.8, 0.0, 1.0)
	var beat: Array = _beats[_beat]
	var duration: float = beat[2] if beat.size() >= 3 else 0.0
	if duration <= 0.0:
		duration = maxf(2.8, 1.4 + beat[1].length() * 0.055)
	if _held >= 0.8:
		_leave()
	elif _age > duration or (advance and _age > 0.35):
		_next_beat()
	advance = false


func _next_beat() -> void:
	if _beat + 1 >= _beats.size():
		_leave()
		return
	_beat += 1
	_age = 0.0
	var beat: Array = _beats[_beat]
	set_objective(&"scene", {"beat": _beat, "total": _beats.size()})
	hud.dialogue = {"speaker": beat[0], "line": beat[1]}
	emit_feedback(&"dialogue", hud.dialogue)
	if beat.size() > 3:
		var payload := {"actor": beat[0], "outfit": &"primeva"} if beat[3] == &"outfit" else {}
		emit_feedback(beat[3], payload)


func _leave() -> void:
	_leaving = true
	_age = 0.0
	hud.erase("dialogue")
	hud.skip = 0.0
	set_objective(&"scene", {"beat": _beat, "total": _beats.size(), "leaving": true})

extends "side_encounter.gd"

const PATH := "res://assets/data/coliseum.json"

var _catalog := {}
var _round := -1
var _intro := 0.0
var _seal := -1.0


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	_catalog = load_data(PATH)
	var order: Array = _catalog.get("order", [])
	_round = order.find(String(boss_id))
	_seal = -1.0
	if _round < 0:
		finish(&"invalid")
		return
	var fighter: Dictionary = _catalog.fighters[boss_id]
	_intro = (7.6 if boss_id == StringName(_catalog.final) else 3.1) if data.has("leg") else 0.0
	hud.cinematic = _intro > 0.0
	hud.bare_hands = true
	if player.has("kit"):
		var kit: Dictionary = player.kit
		kit.weapon = &"bare"
		for category in ["skills", "acc"]:
			var slots: Array = kit.get(category, [])
			for i in slots.size():
				if slots[i] in _catalog.barred[category]:
					slots[i] = null
	set_objective(&"bout", {"round": _round + 1, "opponent": boss_id, "ring": fighter.ring,
		"rounds": _catalog.bouts.size(), "final": boss_id == StringName(_catalog.final)})


func _on_step(dt: float) -> void:
	if _step_exit(dt):
		return
	if _seal >= 0.0:
		_seal += dt
		if _seal >= 8.6:
			hud.seal = fposmod(_seal - 8.6, 1.15 * 1.2 + .5) / 1.15
		return
	if player.get("hp", 1.0) <= 0.0:
		finish(&"defeat")
	elif _intro > 0.0:
		_intro = maxf(0.0, _intro - dt)
		hud.cinematic = _intro > 0.0


func strike_seal() -> bool:
	var timing: float = hud.get("seal", 0.0)
	if is_finished() or _outro >= 0.0 or timing <= .62 or timing >= 1.18:
		return false
	hud.erase("seal")
	_begin_exit(8.4)
	return true


func on_kill(target: StringName, details := {}) -> void:
	if is_finished() or _outro >= 0.0 or _intro > 0.0 or _seal >= 0.0 or target != boss_id:
		return
	super.on_kill(target, details)
	if boss_id == StringName(_catalog.final):
		_seal = 0.0
		hud.cinematic = true
		return
	var leg := {}
	if context.get("mode") != &"duel":
		var challenger: StringName = StringName(_catalog.order[_round + 1])
		leg = {"boss": challenger, "arena": &"colosseum", "task": &"Bout",
			"retry": "Tentar de novo: a luta com %s" % _catalog.fighters[challenger].name}
	_begin_exit(5.4, leg)

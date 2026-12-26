extends "res://scripts/combat/duel_state.gd"

var fighters: Array[Boss] = []
var cleared := 0


func _init(data: Dictionary, duel: Dictionary, descriptor: Dictionary, catalog: Catalog, roster_data: Dictionary) -> void:
	super(data, duel, {}, descriptor, catalog, roster_data)
	radius = 100000.0
	trio.arena_radius = radius
	var kinds: Array = descriptor.enemies
	boss.finished.disconnect(_finish)
	for i in kinds.size():
		var enemy := boss if i == 0 else Boss.new()
		if i != 0:
			if not enemy.setup(catalog, StringName(kinds[i]), hash([descriptor.encounter_id, i])):
				continue
			enemy.feedback.connect(_boss_feedback)
		enemy.finished.connect(_enemy_finished)
		enemy.receive_hit = _receive_boss_hit
		enemy.mode = &"wild"
		enemy.squad = true
		enemy.arena_radius = radius
		enemy.max_hp = maxf(1.0, roundf(enemy.max_hp * float(descriptor.multiplier)))
		enemy.hp = enemy.max_hp
		var angle := 1.0 + float(i) / kinds.size() * TAU
		var spacing := 5.5 if descriptor.get("ambush", false) else (1.8 if descriptor.get("tight", false) else 3.4)
		if kinds.size() > 1 or descriptor.get("ambush", false):
			enemy.position = Vector3(sin(angle), 0, cos(angle)) * spacing
		else:
			enemy.position = Vector3.ZERO
		var facing := player_position - enemy.position
		enemy.yaw = atan2(facing.x, facing.z)
		enemy.wait += i * 0.5
		fighters.append(enemy)
	select_target()
	_sync_party()


func select_target() -> void:
	var best := INF
	for enemy in fighters:
		if enemy.dead or enemy.over:
			continue
		var distance := Boss.flat_distance(player_position, enemy.position)
		if distance < best:
			best = distance
			boss = enemy
	_target.id = boss.id
	_sync_target()


func _step_opponents(active: Dictionary, allies: Array[Dictionary]) -> void:
	var target := boss
	for enemy in fighters:
		if result != &"":
			break
		boss = enemy
		_target.id = enemy.id
		super(active, allies)
	boss = target
	select_target()


func _enemy_finished(outcome: StringName) -> void:
	if outcome == &"victory":
		cleared += 1
		if cleared == fighters.size():
			_finish(&"victory")

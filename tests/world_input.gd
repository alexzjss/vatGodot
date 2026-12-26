extends SceneTree

const Wild = preload("res://scenes/world/wild.tscn")
const Dungeons = preload("res://scripts/world/dungeons.gd")
const Data = preload("res://scripts/world/data.gd")
const Travel = preload("res://scripts/world/travel.gd")
const Road = preload("res://scripts/world/road.gd")
var world: Node3D
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _at(at: Vector3) -> void:
	world._place(at, PI)
	world.nearby = world._choices(world.player.position, false)
	world.option_index = 0


func _interact(key: String, id: String = "") -> bool:
	for i in world.nearby.size():
		var option: Dictionary = world.nearby[i]
		if option.key == key and (id.is_empty() or option.get("id", "") == id):
			world.option_index = i
			_key(KEY_E)
			return true
	return false


func _check(ok: bool, title: String) -> void:
	print("OK: " if ok else "FALHA: ", title)
	failures += int(not ok)


func _run() -> void:
	world = Wild.instantiate()
	world.persistent = false
	world.terrain_radius = 0
	root.add_child(world)
	world.set_physics_process(false)
	var task = world.task
	var horse_at: Vector3 = task.horses.list.back().at
	_at(horse_at)
	_check(_interact("mount") and task.travel.mounted, "E monta o cavalo")
	_check(_interact("dismount") and not task.travel.mounted, "E desmonta o cavalo")
	_at(horse_at + Vector3.RIGHT * 3.0)
	_key(KEY_H)
	_check(task.horses.called >= 0, "H chama o cavalo")
	_at(Data.point(Road.camp("start").at))
	task.state.flask = 0
	task.allies.members.mikhail.hp = 0.4
	_check(_interact("camp", "start") and task.state.flask == task.state.flasks
		and task.allies.members.mikhail.hp == 1.0, "E descansa, recupera o trio e reabastece o frasco")
	_key(KEY_3)
	task.state.items.append("botas")
	world.tool_index = world._current_tools().find("botas")
	_key(KEY_J)
	_check(task.hero == "mikhail" and task.travel.iron, "3 troca herói e J equipa Botas de Ferro")
	_key(KEY_J)
	var water := Vector3.INF
	for z in range(800, 1401, 5):
		for x in range(-300, 301, 5):
			if Travel.water_at(x, z) > 2.0:
				water = Vector3(x, 0, z)
				break
		if water.is_finite():
			break
	if water.is_finite():
		_at(water)
		world.simulate(1.0 / 120.0, Vector3.ZERO)
		_key(KEY_J)
		_check(task.travel.swimming and not task.travel.can_be_hit() and not task.travel.iron,
			"Água funda ativa nado, impede dano e bloqueia J")
	else:
		_check(false, "Ponto de água funda encontrado")
	task.travel.swimming = false
	for id: String in Dungeons.DUNGEONS:
		_at(task.entrance(id))
		if id == "d_bunker":
			_check(_interact("cut") and task.state.flags.get("cut", false), "E examina o corte da Velha Árvore")
		var prerequisite: String = task.ENTRY_FLAGS.get(id, "")
		if not prerequisite.is_empty():
			var tool: String = {"e_tomb": "teia", "e_ice": "picareta", "e_lift": "raio"}[prerequisite]
			var hero_key: Key = {"teia": KEY_2, "picareta": KEY_3, "raio": KEY_1}[tool]
			_key(hero_key)
			world.tool_index = world._current_tools().find(tool)
			world._update_camera(1.0)
			_key(KEY_J)
			_check(task.secrets.has(prerequisite), "J usa %s e abre %s" % [tool, id])
			_at(task.entrance(id))
		var entered := _interact("enter", id)
		_check(entered and task.zone == id, "E entra em " + id)
		if task.zone == id:
			_at(Data.point(Dungeons.DUNGEONS[id].out))
			_check(_interact("leave") and task.zone == "land", "E sai de " + id)
	print("Entrada roteirizada: ", failures, " falha(s).")
	quit(failures)

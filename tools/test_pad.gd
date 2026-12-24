extends SceneTree
# só com o controle (eventos de botão e analógico simulados): todas as telas do menu e a luta.
# godot --headless --path . --fixed-fps 60 --script tools/test_pad.gd

const PROGRESS := "user://progresso_controle.json"
var failed := 0

func _initialize() -> void:
	_run()

func _wait(n: int) -> void:
	for i in n:
		# the boss stays put: what is tested is the pad
		var g: Game = _find(Game) as Game if current_scene else null
		if g and g.boss:
			g.boss.wait = 999.0
		await process_frame

func _check(what: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _button(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)

func _tap(b: JoyButton, frames := 4) -> void:
	_button(b, true)
	await _wait(frames)
	_button(b, false)
	await _wait(2)

func _axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)

func _find(type: Variant) -> Node:
	for c in current_scene.get_children():
		if is_instance_of(c, type) and not c.is_queued_for_deletion():
			return c
	return null

func _menu() -> Menu:
	return _find(Menu)

func _focus() -> String:
	var f := root.gui_get_focus_owner()
	return (f as Button).text if f is Button else "(nada)"

## walks down with the d-pad to the button that starts so, and presses A
func _go(begins: String) -> bool:
	for i in 70:
		if _focus().begins_with(begins):
			await _tap(JOY_BUTTON_A)
			await _wait(3)
			return true
		await _tap(JOY_BUTTON_DPAD_DOWN, 2)
	# not below: up then
	for i in 70:
		if _focus().begins_with(begins):
			await _tap(JOY_BUTTON_A)
			await _wait(3)
			return true
		await _tap(JOY_BUTTON_DPAD_UP, 2)
	return false

## every button of the page can be reached from the one in focus
func _reachable(page: String) -> void:
	await _wait(3)
	var start := root.gui_get_focus_owner()
	if start == null:
		_check("%s: tem foco ao abrir" % page, false)
		return
	var seen := {start: true}
	var queue: Array = [start]
	while not queue.is_empty():
		var c: Control = queue.pop_front()
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			var n := c.find_valid_focus_neighbor(side)
			if n and not seen.has(n):
				seen[n] = true
				queue.append(n)
	var lost: Array = []
	for b: Button in _menu().box.find_children("*", "Button", true, false):
		if not b.disabled and not seen.has(b):
			lost.append(b.text.get_slice("\n", 0))
	_check("%s: todos os botões alcançáveis %s" % [page, lost if lost else ""], lost.is_empty())

func _screens() -> void:
	await _reachable("menu")
	_check("A abre o duelo", await _go("Duelo") and _menu().head.text == "DUELO")
	await _reachable("duelo")
	await _tap(JOY_BUTTON_B)
	await _wait(3)
	_check("B volta ao menu", _menu().head.text.begins_with("VÍNCULOS"))
	await _go("Herói")
	_check("trocar de herói mantém o foco (%s)" % _focus(), _focus().begins_with("Herói"))
	await _go("Opções")
	await _reachable("opções")
	await _go("Música")
	_check("mudar uma opção mantém o foco (%s)" % _focus(), _focus().begins_with("Música"))
	await _go("Dificuldade")
	_check("a dificuldade muda (%s)" % _focus(), _focus().ends_with("Difícil"))
	await _go("Dificuldade")
	await _go("Dificuldade")
	await _tap(JOY_BUTTON_B)
	await _wait(3)
	await _go("Campanha")
	await _reachable("campanha")
	await _tap(JOY_BUTTON_B)
	await _wait(3)
	await _go("Equipe")
	await _reachable("equipe")
	await _go("Equipamento")
	await _reachable("equipamento")
	await _go("Arma")
	await _reachable("lista de armas")
	await _tap(JOY_BUTTON_B)
	await _wait(3)
	_check("B sai da lista", _menu().head.text.begins_with("EQUIPAR"))
	await _tap(JOY_BUTTON_B)
	await _wait(3)
	await _go("Árvore")
	await _reachable("árvore")
	await _tap(JOY_BUTTON_B)
	await _wait(3)
	await _go("Atributos")
	await _reachable("atributos")
	for i in 3:
		await _tap(JOY_BUTTON_B)
		await _wait(3)
	_check("B volta até o menu principal (%s)" % _menu().head.text.get_slice("\n", 0), _menu().head.text.begins_with("VÍNCULOS"))

func _fresh(g: Game) -> Hero:
	g.boss.wait = 999.0
	# the other two stand still, or one of them lets off an ultimate in the middle of a press
	for o: Hero in g.heroes:
		o.think = 999.0
		o.energy = 0.0
		o.wish = Vector3.ZERO
	var h := g.heroes[g.active]
	h.set_state("idle")
	h.buffer = ""
	h.energy = 100.0
	h.kit.cools.clear()
	return h

func _fight() -> void:
	seed(7)
	await _go("Duelo")
	await _go("Cronos")
	await _wait(200)
	var g: Game = _find(Game)
	_check("A começa a luta", g != null)
	if g == null:
		return
	var me := _fresh(g)
	var at := me.position
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(20)
	_check("analógico esquerdo anda", me.position.distance_to(at) > 1.0)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	var yaw := g.cam_yaw
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _wait(20)
	_check("analógico direito gira a câmera", g.cam_yaw - yaw > 0.3)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	for t: Array in [[JOY_BUTTON_X, "attack", "l1", "X leve"], [JOY_BUTTON_Y, "attack", "heavy", "Y pesado"], [JOY_BUTTON_A, "dodge", "", "A esquiva"],
			[JOY_BUTTON_B, "parry", "parry", "B apara"], [JOY_BUTTON_LEFT_SHOULDER, "parry", "parry", "LB apara"], [JOY_BUTTON_RIGHT_SHOULDER, "skill", "", "RB habilidade 1"],
			[JOY_BUTTON_DPAD_DOWN, "", "", "baixo solta o supremo"]]:
		await _wait(80)
		me = _fresh(g)
		await _tap(t[0])
		if t[1] == "":
			_check(t[3], g.ult_t >= 0.0 or g.log_events.get("ultimate", 0) > 0)
			await _wait(200)
		else:
			_check("%s (%s %s %s)" % [t[3], me.st, me.move, me.kit.key], me.st == t[1] and (t[2] == "" or me.move == t[2]))
	for t: Array in [[JOY_AXIS_TRIGGER_LEFT, 1, "LT habilidade 2"]]:
		await _wait(80)
		me = _fresh(g)
		_axis(t[0], 1.0)
		await _wait(4)
		_check("%s (%s %s)" % [t[2], me.st, me.kit.key], me.st == "skill" and me.kit.key == me.kit.skill_at(t[1]))
		_axis(t[0], 0.0)
	await _wait(80)
	me = _fresh(g)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(4)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_check("RT com o 3º espaço fechado não faz nada", me.st == "idle")
	_fresh(g)
	var was := g.active
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	_check("direcional troca de herói (ativo=%d fim=%s)" % [g.active, g.over], g.active != was)
	await _tap(JOY_BUTTON_START)
	_check("Start pausa", g.paused and Engine.time_scale == 0.0)
	await _tap(JOY_BUTTON_START)
	_check("Start volta", not g.paused and Engine.time_scale == 1.0)
	# he shrugs blows off while turning a phase
	for i in 600:
		if g.boss.st == "die":
			break
		g.boss.take(g.boss.max_hp * 2.0, true, "light")
		await _wait(1)
	await _wait(200)
	_check("vitória (fim=%s chefe=%s vida=%d)" % [g.over, g.boss.st, g.boss.hp], g.over == "win")
	await _tap(JOY_BUTTON_START)
	await _wait(20)
	_check("Start no fim volta ao menu", _menu() != null)
	await _go("Duelo")
	await _go("Cronos")
	await _wait(60)
	g = _find(Game)
	for h: Hero in g.heroes:
		h.hp = 0.0
		h.set_state("down", "die")
	await _wait(120)
	await _tap(JOY_BUTTON_START)
	await _wait(30)
	var again: Game = _find(Game)
	_check("Start na derrota recomeça a luta", again != null and again != g and again.over == "")
	await _tap(JOY_BUTTON_START)
	await _tap(JOY_BUTTON_BACK)
	await _wait(20)
	_check("Select na pausa volta ao menu", _menu() != null and Engine.time_scale == 1.0)

func _run() -> void:
	if FileAccess.file_exists(PROGRESS):
		DirAccess.remove_absolute(PROGRESS)
	Progress.path = PROGRESS
	Progress.forget()
	var keep := FileAccess.get_file_as_bytes(Settings.PATH)
	change_scene_to_file("res://main.tscn")
	await _wait(20)
	Settings.values.difficulty = 1
	_menu().main_menu()
	await _wait(3)
	await _screens()
	await _fight()
	if keep.is_empty():
		DirAccess.remove_absolute(Settings.PATH)
	else:
		FileAccess.open(Settings.PATH, FileAccess.WRITE).store_buffer(keep)
	DirAccess.remove_absolute(PROGRESS)
	print("falhas: ", failed)
	quit(failed)

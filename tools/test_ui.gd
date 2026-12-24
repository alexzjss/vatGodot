extends SceneTree
# abertura, botões de controle, menu, transição, pausa e o tutorial jogado do começo ao fim.
# godot --headless --path . --fixed-fps 60 --script tools/test_ui.gd

var failed := 0

func _initialize() -> void:
	_run()

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _check(what: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _find(type: Variant) -> Node:
	for c in current_scene.get_children():
		if is_instance_of(c, type) and not c.is_queued_for_deletion():
			return c
	return null

func _child(of: Node, type: Variant) -> Node:
	for c in of.get_children():
		if is_instance_of(c, type) and not c.is_queued_for_deletion():
			return c
	return null

func _event(e: InputEvent) -> void:
	Input.parse_input_event(e)
	await _wait(3)
	var up := e.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await _wait(3)

func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	await _event(e)

func _pad(button: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = true
	await _event(e)

## presses the button of a box whose text starts so
func _press(box: Node, begins: String) -> bool:
	for c in box.get_children():
		if c is Button and (c as Button).text.begins_with(begins) and not c.disabled:
			c.pressed.emit()
			return true
	return false

func _focus_text() -> String:
	var f := root.gui_get_focus_owner()
	return (f as Button).text if f is Button else ""

func _run() -> void:
	Progress.path = "user://progresso_teste_ui.json"
	Progress.forget()
	change_scene_to_file("res://main.tscn")
	await _wait(30)
	await _title_and_menu()
	await _pause()
	await _tutorial()
	DirAccess.remove_absolute(Progress.path)
	print("falhas: ", failed)
	quit(failed)

func _title_and_menu() -> void:
	var menu: Menu = _find(Menu)
	var title: TitleScreen = _child(menu, TitleScreen)
	_check("o jogo abre na tela de título", title != null)
	await _key(KEY_ENTER)
	await _wait(40)
	_check("um botão fecha o título sem apertar o menu atrás", _child(menu, TitleScreen) == null and menu.head.text.begins_with("VÍNCULOS"))
	_check("o menu começa com o foco na campanha (%s)" % _focus_text(), _focus_text() == "Campanha")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check("controle anda no menu (%s)" % _focus_text(), _focus_text() == "Duelo" and Prompts.pad)
	_check("as dicas passam a ser do controle", Prompts.key("light") == "X" and Transition.tip(4).contains("X então"))
	await _pad(JOY_BUTTON_A)
	_check("A confirma", menu.head.text == "DUELO")
	await _pad(JOY_BUTTON_B)
	_check("B volta", menu.head.text.begins_with("VÍNCULOS"))
	await _key(KEY_SHIFT)
	_check("uma tecla devolve as dicas do teclado", not Prompts.pad and Prompts.key("light") == "J")
	_press(menu.box, "Opções")
	var flash: int = Settings.values.flash
	await _wait(2)
	var b: Button = menu.box.get_child(2)
	b.grab_focus()
	b.pressed.emit()
	await _wait(2)
	_check("mudar uma opção mantém o foco nela (%s)" % _focus_text(), _focus_text().begins_with("Clarões"))
	Settings.values.flash = flash
	Settings.save_file()
	_press(menu.box, "Voltar")
	await _wait(2)
	# the curtain, seen as on a screen
	Transition.instant = false
	menu._fight(["cronos"], "", "duel")
	await _wait(10)
	_check("a transição cobre antes de trocar", Transition.busy() and _find(Menu) != null)
	for i in 900:
		if not Transition.busy():
			break
		await process_frame
	_check("depois da tela de carregamento vem a luta", not Transition.busy() and _find(Game) != null and _find(Menu) == null)
	Transition.instant = null

func _pause() -> void:
	var game: Game = _find(Game)
	var menu: PauseMenu = _child(game, PauseMenu)
	await _wait(200)
	_check("sem pausa o menu fica escondido", menu != null and not menu.visible)
	await _key(KEY_ESCAPE)
	_check("Esc abre a pausa (%s)" % _focus_text(), game.paused and menu.visible and _focus_text() == "Continuar")
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_check("abre a lista de golpes", menu.page == "moves" and MoveList.rows("shinkai").size() > 14)
	await _key(KEY_E)
	_check("E passa para o próximo herói", menu.hero == 1)
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	_check("LB volta um herói", menu.hero == 0 and Prompts.pad)
	await _key(KEY_ESCAPE)
	_check("Esc volta à pausa sem retomar", menu.page == "root" and game.paused and _focus_text() == "Lista de golpes")
	_press(menu.box, "Opções")
	await _wait(2)
	_check("opções dentro da pausa", menu.page == "options" and menu.box.get_child_count() == Settings.ROWS.size() + 1)
	await _pad(JOY_BUTTON_B)
	_check("B volta das opções", menu.page == "root")
	await _pad(JOY_BUTTON_B)
	_check("B na pausa retoma", not game.paused and Engine.time_scale > 0.0 and not menu.visible)
	await _pad(JOY_BUTTON_START)
	_press(menu.box, "Continuar")
	await _wait(3)
	_check("Start pausa e Continuar retoma", not game.paused and Engine.time_scale > 0.0)
	await _key(KEY_ESCAPE)
	_press(menu.box, "Reiniciar")
	await _wait(20)
	var again: Game = _find(Game)
	_check("Reiniciar monta a luta de novo", again != null and again != game and not again.paused and Engine.time_scale == 1.0)
	await _wait(10)
	await _key(KEY_ESCAPE)
	_press(_child(again, PauseMenu).box, "Sair")
	await _wait(20)
	var home: Menu = _find(Menu)
	_check("Sair leva ao menu, sem a tela de título", home != null and _child(home, TitleScreen) == null and Engine.time_scale == 1.0)

var game: Game
var tut: Tutorial

## the hero in play, put face to face with the foe
func _near(gap := 1.6) -> Hero:
	var me := game.heroes[game.active]
	var b := game.boss
	me.position = b.position + Vector3(0, 0, gap + b.radius - 0.5)
	me.position.y = 0.0
	me.yaw = PI
	return me

func _until(test: Callable, frames: int) -> bool:
	for i in frames:
		if test.call():
			return true
		await process_frame
	return test.call()

func _string(me: Hero, presses: Array, gap := 14) -> void:
	for a: String in presses:
		me.press(a)
		await _wait(gap)

func _tutorial() -> void:
	var menu: Menu = _find(Menu)
	_check("o menu tem o tutorial", _press(menu.box, "Tutorial"))
	await _wait(200)
	game = _find(Game)
	tut = game.tutorial if game else null
	_check("o tutorial começa", tut != null and tut.key() == "move")
	if tut == null:
		return
	var e := InputEventKey.new()
	e.physical_keycode = KEY_S
	e.pressed = true
	Input.parse_input_event(e)
	await _until(func(): return tut.key() != "move", 200)
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	_check("andar conclui a lição de movimento", tut.key() == "light")
	for i in 4:
		if tut.key() != "light":
			break
		var me := _near()
		await _wait(30)
		await _string(me, ["light", "light"], 16)
	_check("três golpes leves", tut.key() == "launch")
	for i in 4:
		if tut.key() != "launch":
			break
		await _wait(80)
		var me := _near()
		await _string(me, ["light", "light", "heavy"], 16)
		await _wait(30)
	_check("lançar", tut.key() == "air")
	for i in 5:
		if tut.key() != "air":
			break
		await _until(func(): return not game.boss.airborne(), 200)
		await _wait(60)
		game.boss.juggle_cd = 0.0
		var me := _near()
		await _string(me, ["light", "light", "heavy"], 16)
		await _until(func(): return me.st == "air", 60)
		for k in 4:
			await _wait(14)
			me.press("light")
	_check("combo aéreo", tut.key() == "dodge")
	await _until(func(): return not game.boss.airborne(), 200)
	for i in 1500:
		if tut.key() != "dodge":
			break
		var me := game.heroes[game.active]
		if game.boss.st == "idle" and me.st in ["idle", "move"]:
			_near(2.0)
		if game.boss.st == "attack" and game.boss.threat_to(me).x >= 0.0 and game.boss.threat_to(me).x < 0.15:
			me.press("dodge")
		await process_frame
	_check("esquivar de dois ataques", tut.key() == "parry")
	for i in 1800:
		if tut.key() != "parry":
			break
		var me := game.heroes[game.active]
		if game.boss.st == "idle" and me.st in ["idle", "move"]:
			_near(2.0)
		var threat := game.boss.threat_to(me)
		if threat.x >= 0.0 and threat.x < 0.1 and me.st in ["idle", "move"]:
			me.press("parry")
		await process_frame
	_check("aparar um ataque", tut.key() == "skill")
	for i in 600:
		if tut.key() != "skill":
			break
		if i % 40 == 0:
			_near(2.0).press("skill")
		await process_frame
	_check("usar uma habilidade", tut.key() == "swap")
	await _wait(100)
	await _key(KEY_TAB)
	_check("trocar de herói", tut.key() == "ult")
	await _wait(100)
	for i in 600:
		if tut.done:
			break
		if i % 40 == 0:
			_near(2.0).press("ult")
		await process_frame
	_check("o supremo encerra o tutorial", tut.done)
	_check("ninguém caiu e a luta não acabou", game.over == "" and game.alive_count() == 3 and game.boss.hp > 0.0)
	await _wait(70)
	await _key(KEY_ENTER)
	await _wait(20)
	_check("Enter volta ao menu", _find(Menu) != null and _find(Game) == null)

extends SceneTree

const ProgressChecks := preload("res://tests/progress_checks.gd")
const GearChecks := preload("res://tests/gear_checks.gd")
const MenuChecks := preload("res://tests/menu_checks.gd")
const Ink := preload("res://scripts/ui/ink_prompt.gd")
const Flask := preload("res://scripts/ui/flask_widget.gd")
const Binds := preload("res://scripts/progress/binds.gd")
const GearData := preload("res://scripts/progress/gear.gd")
const Store := preload("res://scripts/progress/save_service.gd")
const Icons := preload("res://scripts/ui/item_icons.gd")
const Wild := preload("res://scripts/progress/wild_save.gd")
const Options := preload("res://scripts/progress/options_store.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	ProgressChecks.run(_check)
	GearChecks.run(_check)
	MenuChecks.run(root, _check)
	var previous := Store.base_dir
	Store.base_dir = "user://test_hud_%d/" % Time.get_ticks_usec()
	Binds.load_binds()
	_check_atomic_save()
	_check_missing_attribute()
	_check_explore_return()
	await _check_ink()
	await _check_flask()
	await _check_hud()
	await _check_escape_capture()
	for key in [GearData.KEY, Binds.KEY, Options.KEY]:
		Store.erase(key)
	DirAccess.remove_absolute(Store.base_dir)
	Store.base_dir = previous
	Binds.load_binds()
	print("Interface, progressão e saves: %d falha(s)." % failures)
	quit(1 if failures else 0)


func _check_atomic_save() -> void:
	var path := Store.base_dir.path_join("atomic.json")
	Store.write_json("atomic", {"value": 1})
	var pending := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	pending.store_string('{"value":')
	pending.close()
	_check(Store.read_json("atomic", {}).get("value") == 1, "gravação interrompida não altera o save anterior")
	var result := Store.write_json("atomic", {"value": 2})
	_check(result == OK and Store.read_json("atomic", {}).get("value") == 2 and not FileAccess.file_exists(path + ".tmp"), "gravação substitui save e remove temporário")
	Store.erase("atomic")
	DirAccess.make_dir_absolute(path)
	result = Store.write_json("atomic", {"value": 3})
	_check(result != OK and not FileAccess.file_exists(path + ".tmp"), "falha ao renomear remove o temporário")
	DirAccess.remove_absolute(path)


func _check_missing_attribute() -> void:
	var equip: Control = load("res://scripts/ui/equip_panel.gd").new()
	equip.mode = "camp"
	var state := Wild.load_save()
	state.souls = 1000
	state.at.shinkai.erase("power")
	_check(not equip.raise_attribute("power") and state.souls == 1000 and not state.at.shinkai.has("power"), "atributo ausente não gasta almas")
	state.at.erase("shinkai")
	_check(not equip.raise_attribute("power") and state.souls == 1000, "herói sem atributos não gasta almas")
	equip.free()


func _check_explore_return() -> void:
	var front: CanvasLayer = load("res://scripts/ui/front.gd").new()
	root.add_child(front)
	var selection := {"mode": &"campaign", "hero": "shinkai", "boss": &"orion", "stage": &"courtyard",
		"chapter": "tutorial", "back": &"story"}
	front.open_screen(&"chars", selection)
	front.panel.select_hero("thomas")
	front._explore()
	_check(front.screen == &"camp" and front.panel.hero_id == "thomas", "Explorar usa o herói selecionado")
	front._go_back()
	selection.hero = "thomas"
	_check(front.screen == &"chars" and front.panel.hero_id == "thomas" and front._opts == selection, "voltar de Explorar restaura a seleção do encontro")
	front.free()


func _check_ink() -> void:
	var ink := Ink.new()
	root.add_child(ink)
	ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ink.hit(true)
	_check(ink.kind == Ink.Kind.HIT and ink.hit_ok, "tinta permite julgar uma cena sem anel ativo")
	ink.clear()
	ink.show_ring("Apare", 0.75, Color.SKY_BLUE)
	_check(ink.kind == Ink.Kind.RING and ink.caption == "Apare" and ink.progress == 0.75, "anel de tinta recebe texto e progresso")
	await process_frame
	ink.hit(true)
	_check(ink.kind == Ink.Kind.HIT and ink.hit_ok and ink.caption.is_empty(), "acerto troca o anel por respingo")
	await create_timer(0.5).timeout
	_check(ink.kind == Ink.Kind.NONE, "respingo de acerto desaparece sozinho")
	ink.show_bar("Choque", 0.7, Color.SKY_BLUE, Color.INDIAN_RED)
	_check(ink.kind == Ink.Kind.BAR and is_equal_approx(ink.ratio, 0.7) and ink.left_color == Color.SKY_BLUE and ink.right_color == Color.INDIAN_RED, "barra de tinta separa os pigmentos pelo domínio")
	await process_frame
	ink.hit(false)
	_check(ink.kind == Ink.Kind.HIT and not ink.hit_ok, "falha fragmenta a tinta")
	await create_timer(0.6).timeout
	_check(ink.kind == Ink.Kind.NONE, "respingo de falha desaparece sozinho")
	ink.show_bar("Trava", 3.0, Color.WHITE, Color.BLACK)
	_check(ink.ratio == 1.0, "barra limita o domínio")
	ink.clear()
	_check(ink.kind == Ink.Kind.NONE and ink.caption.is_empty() and not ink.is_processing(), "limpar remove interação e animação")
	ink.queue_free()


func _check_flask() -> void:
	var flask := Flask.new()
	root.add_child(flask)
	_check(flask.charges.text == "1 / 1" and flask.glyph.text == Binds.LABELS.kb.flask, "frasco começa com uma dose e mostra o vínculo")
	flask.set_flask(2, 3, true)
	_check(flask.charges.text == "2 / 3" and flask.drinking, "frasco mostra doses e sinaliza o uso")
	await process_frame
	flask.set_flask(-1, 0)
	flask.set_device("ps")
	_check(flask.charges.text == "0 / 1" and not flask.drinking and flask.glyph.text == Binds.LABELS.ps.flask, "frasco vazio limita contagem e troca o glifo")
	await process_frame
	flask.queue_free()


func _check_hud() -> void:
	var hud: CanvasLayer = load("res://scripts/ui/duel_hud.gd").new()
	root.add_child(hud)
	_check(hud.ink is Ink and hud.flask is Flask and hud.skill_slots.get_child_count() == 4, "HUD contém tinta, frasco, três técnicas e supremo")
	GearData.equip("thomas", "skills", "incons", 0)
	hud.set_hero("thomas")
	var kit: Dictionary = GearData.loadout("thomas")
	var items: Array = kit.skills + [kit.ult]
	var correct := true
	for i in range(items.size()):
		var item: Dictionary = GearData.ITEMS[items[i]]
		correct = correct and hud._slot_icons[i].texture == Icons.texture_for(item.get("icon", items[i]))
	_check(correct and hud._hero_name.text == "THOMAS" and hud._slot_glyphs[3].text == Binds.LABELS.kb.ult, "HUD exibe o equipamento do herói ativo e o glifo do supremo")
	hud.set_hero("desconhecido")
	_check(hud._slot_icons[0].texture == Icons.texture_for("none"), "HUD mantém um espaço vazio sem equipamento")
	hud.set_hero("thomas")
	hud.show_overlay("Pausa", true)
	var captions := []
	for button in hud.panel.get_children():
		if button is Button:
			captions.append(button.text)
	_check(captions == ["Continuar", "Ver equipamento", "Controles", "Opções", "Voltar ao menu"], "pausa mostra as cinco escolhas na ordem")
	hud.controls_button.pressed.emit()
	_check(hud._front.screen == &"controls" and hud._front.panel != null, "pausa abre Controles")
	var scroll: ScrollContainer = hud._front.panel.rows.get_parent()
	_check(scroll.follow_focus, "lista de controles rola junto com o foco")
	Binds.rebind("kb", "slot0", 0, "KeyU")
	Binds.rebind("kb", "flask", 0, "F6")
	hud._front._go_back()
	_check(hud.overlay.visible and hud.controls_button.has_focus() and hud._slot_glyphs[0].text == "U" and hud.flask.glyph.text == "F6", "volta de Controles atualiza glifos e restaura foco")
	hud.options_button.pressed.emit()
	_check(hud._front.screen == &"options" and not hud.overlay.visible, "pausa abre Opções")
	hud._front._go_back()
	hud.loadout_button.pressed.emit()
	_check(hud._front.screen == &"equip" and hud._front.panel.mode == "view" and hud._front.panel.hero_id == "thomas", "pausa abre equipamento do herói em consulta")
	hud.hide_overlay()
	_check(hud._front == null and not hud.overlay.visible, "retomar fecha a sobreposição e a subtela")
	hud.queue_free()
	await process_frame


func _check_escape_capture() -> void:
	Options.set_option("sfx", 0.5)
	var duel: Node = (load("res://scenes/combat/duel.tscn") as PackedScene).instantiate()
	root.add_child(duel)
	_check(duel.audio != null and is_equal_approx(duel.audio.volume_db, linear_to_db(0.5)), "duelo aplica volume de efeitos ao iniciar")
	duel.paused = true
	duel.hud.show_overlay("Pausa", true)
	duel.hud.controls_button.pressed.emit()
	var controls: Control = duel.hud._front.panel
	controls.start_capture("light", 0)
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	Input.parse_input_event(escape)
	Input.flush_buffered_events()
	await physics_frame
	await physics_frame
	_check(is_instance_valid(controls) and not controls.listening and duel.paused and is_instance_valid(duel.hud._front), "Esc cancela só a captura sem fechar Controles nem retomar o duelo")
	var release := InputEventKey.new()
	release.physical_keycode = KEY_ESCAPE
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	duel.hud._front._go_back()
	duel.hud.options_button.pressed.emit()
	Options.set_option("sfx", 0.0)
	duel.hud._front._go_back()
	_check(duel.audio.volume_db == -80.0, "sair das Opções silencia os efeitos quando o volume é zero")
	Options.set_option("sfx", 0.25)
	duel.hud.resume.pressed.emit()
	_check(is_equal_approx(duel.audio.volume_db, linear_to_db(0.25)), "retomar o duelo reaplica o volume salvo")
	duel.queue_free()
	await process_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: " + message)
	else:
		failures += 1
		push_error("Falhou: " + message)

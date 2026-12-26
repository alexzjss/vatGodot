extends RefCounted

const Store := preload("res://scripts/progress/save_service.gd")
const Wild := preload("res://scripts/progress/wild_save.gd")
const Binds := preload("res://scripts/progress/binds.gd")
const Options := preload("res://scripts/progress/options_store.gd")


static func run(root: Node, check: Callable) -> void:
	var previous := Store.base_dir
	Store.base_dir = "user://test_menus_%d/" % Time.get_ticks_usec()
	var front: CanvasLayer = load("res://scripts/ui/front.gd").new()
	root.add_child(front)
	front.open_screen(&"chars", {"hero": "thomas"})
	check.call(front.panel.hero_id == "thomas" and front.panel.mode == "view", "seleção abre a ficha do herói")
	front.open_screen(&"story")
	front._chapter("tutorial")
	front._pick_stage()
	front._go_back()
	front._go_back()
	check.call(front.screen == &"story", "voltar do cenário preserva a navegação da História")
	front.open_screen(&"stage")
	check.call(front.confirm.text.begins_with("Pátio"), "seletor de cenário")
	front.open_screen(&"equip", {"mode": "view", "team": []})
	check.call(front.panel.hero_id == "shinkai" and not front.panel.raise_attribute("power"), "ficha vazia usa o trio e não gasta no modo de consulta")
	front.open_screen(&"options")
	front._toggle(false, "flash")
	check.call(int(Options.load_options().flash) == 0, "opções gravadas pela tela")
	front.open_screen(&"controls")
	var controls: Control = front.panel
	controls.start_capture("light", 0)
	var event := InputEventKey.new()
	event.pressed = true
	event.physical_keycode = KEY_F5
	controls._input(event)
	check.call(controls.listening, "captura recusa tecla reservada")
	event.physical_keycode = KEY_F6
	controls._input(event)
	check.call(not controls.listening and Binds.LABELS.kb.light == "F6" and "F6" in front.tips.text, "captura atualiza dicas e teclado")
	front.open_screen(&"loading", {"party": []})
	var loading: Control = front.panel
	for i in range(4):
		loading.next_tip.pressed.emit()
	check.call(loading.title.text == "Aparada perfeita" and Binds.LABELS.kb.parry in loading.body.text and "{" not in loading.body.text, "dica de carregamento troca e resolve os vínculos")
	front.open_screen(&"camp", {"standalone": true, "page": "forge"})
	var camp: Control = front.panel
	check.call(_material_labels_fit(camp), "ferraria mantém materiais em uma linha por ícone")
	check.call(camp._pages.is_empty() and not camp.forge("katana", 1) and not camp.craft("frasco"), "ferraria avulsa recusa custos e receitas ausentes")
	var state := Wild.load_save()
	state.souls = 300
	state.mats.steel = 3
	state.mats.frost = 1
	state.recipes.append("frasco")
	check.call(camp.forge("katana", 1) and camp.craft("frasco"), "ferraria melhora arma e fabrica consumível")
	var persisted: Dictionary = Store.read_json(Wild.KEY, {})
	check.call(int(persisted.plus.katana) == 1 and int(persisted.use.frasco) == 1 and int(persisted.souls) == 200, "ferraria persiste níveis, consumíveis e custo")
	front.open_screen(&"camp", {"page": "gear"})
	camp = front.panel
	check.call(camp._pages.size() == 5 and not camp._equip.learn_skill("art3") and camp._equip.learn_skill("art2") and camp._equip.raise_attribute("power"), "fogueira inclui ficha e valida pré-requisitos e compras")
	camp.select_page("rest")
	check.call(_material_labels_fit(camp), "fogueira mantém materiais em uma linha por ícone")
	camp.select_page("pack")
	camp.select_page("map")
	state.camps.append("V-N06")
	check.call(not camp.travel_to("desconhecido") and camp.travel_to("V-N06") and Wild.load_save().camp == "V-N06", "viagem seleciona somente acampamento descoberto")
	root.remove_child(front)
	front.free()
	for key in [Options.KEY, Binds.KEY, Wild.KEY]:
		Store.erase(key)
	DirAccess.remove_absolute(Store.base_dir)
	Store.base_dir = previous
	Binds.load_binds()
	Binds.apply_to_input_map()


static func _material_labels_fit(camp: Control) -> bool:
	var materials := 0
	for label in camp.find_children("*", "Label", true, false):
		if "   ×" not in label.text:
			continue
		if label.autowrap_mode != TextServer.AUTOWRAP_OFF or label.get_minimum_size().x <= 0.0:
			return false
		materials += 1
	return materials == camp.MATS.size()

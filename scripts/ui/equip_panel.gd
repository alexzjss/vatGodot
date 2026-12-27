class_name EquipPanel
extends Control

const UI := preload("res://scripts/ui/menu_ui.gd")
const Galaxy := preload("res://scripts/ui/galaxia.gd")
const GearData := preload("res://scripts/progress/gear.gd")
const Wild := preload("res://scripts/progress/wild_save.gd")
const Icons := preload("res://scripts/ui/item_icons.gd")
const TABS := ["Atributos", "Arma", "Técnicas", "Acessórios", "Trajes", "Habilidades", "Perfil"]
const ATTR := {
	"power": ["Força", "Cada golpe fica 4% mais forte e gasta a guarda mais depressa."],
	"vigor": ["Vigor", "7% mais vida."],
	"agility": ["Agilidade", "Golpes e passos mais rápidos, e esquivas que gastam menos fôlego."],
	"spirit": ["Espírito", "6% mais aura a cada golpe, e tiros mais fortes."],
}
const TREE := {
	"art2": ["Segunda Arte", "Abre um segundo espaço de habilidade.", 1, "", ""],
	"art3": ["Terceira Arte", "Abre o terceiro espaço de habilidade.", 2, "art2", ""],
	"might": ["Mão Pesada", "Golpes 10% mais fortes.", 1, "", ""],
	"breaker": ["Quebra-Guarda", "Golpes gastam a guarda 25% mais depressa.", 1, "might", ""],
	"grit": ["Couro Grosso", "14% mais vida.", 1, "", ""],
	"stand": ["Último Fôlego", "Uma vez entre descansos, um golpe fatal o deixa de pé.", 2, "grit", ""],
	"bond": ["Ombro a Ombro", "Enquanto você joga com outro, ele bate 40% mais forte e sofre um terço a menos de dano.", 1, "", ""],
	"entrance": ["Entrada Triunfal", "Assumir o controle dele numa luta arremessa quem estiver por perto.", 1, "bond", ""],
	"thunder": ["Trovão em Resposta", "Uma aparada perfeita faz cair raios nos inimigos ao redor.", 2, "might", "shinkai"],
	"rot": ["O Que Fica Para Trás", "Quem ele derruba deixa uma poça de ácido.", 2, "might", "thomas"],
	"tail": ["Vento a Favor", "Quem ele derruba devolve aura e um pouco de vida.", 2, "might", "mikhail"],
}

signal progress_changed
signal closed
signal hero_changed(id: String)

var mode := "normal"
var team: Array = Wild.TEAM
var hero_id := "shinkai"
var tab := 0
var standalone := true
var galaxy: Control
var detail: VBoxContainer
var heading: Label
var tabs: VBoxContainer
var picker: HBoxContainer
var _slot := ""
var _index := 0
var _tabs: Array[Button] = []


func _ready() -> void:
	team = team.filter(func(id: Variant) -> bool: return GearData.HEROES.has(id))
	if team.is_empty():
		team = Wild.TEAM
	if not hero_id in team:
		hero_id = team[0]
	galaxy = Galaxy.new()
	add_child(galaxy)
	UI.rect(galaxy, 0.20, 0, 0.76, 1)
	var layout := UI.box(self, false, 12)
	UI.rect(layout, 0.015, 0.02, 0.99, 0.98)
	var header := UI.box(layout, true)
	heading = UI.label(header, "", 39)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	picker = UI.box(header, true)
	for id in team:
		UI.button(picker, GearData.HEROES[id].name, select_hero.bind(id), UI.asset("fighters/%s/face.webp" % id))
	if standalone:
		UI.button(picker, "Voltar", func() -> void: closed.emit())
	var columns := UI.box(layout, true, 18)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	tabs = UI.box(columns)
	tabs.custom_minimum_size.x = 220
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in range(TABS.size()):
		_tabs.append(UI.button(tabs, TABS[i], select_tab.bind(i)))
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	spacer.mouse_filter = MOUSE_FILTER_IGNORE
	columns.add_child(spacer)
	var panel := UI.box(columns)
	panel.custom_minimum_size.x = 465
	detail = UI.scroll(panel)
	select_tab(tab)
	_tabs[tab].grab_focus()


func select_hero(id: String) -> void:
	if id in team:
		hero_id = id
		select_tab(tab)
		hero_changed.emit(id)


func select_tab(index: int) -> void:
	tab = clampi(index, 0, TABS.size() - 1)
	_slot = ""
	_refresh()


func back() -> bool:
	if _slot.is_empty():
		return false
	select_tab(tab)
	_tabs[tab].grab_focus()
	return true


func _refresh() -> void:
	UI.clear(detail)
	var state := Wild.load_save()
	var kit: Dictionary = _gear(GearData.loadout.bind(hero_id))
	var hero: Dictionary = GearData.HEROES[hero_id]
	var level := hero_level(state, hero_id)
	heading.text = "%s   /   Nível %d" % [hero.name, level]
	galaxy.show_hero(hero_id, kit.outfit)
	for i in range(_tabs.size()):
		_tabs[i].text = ("›   " if i == tab else "") + TABS[i]
	UI.label(detail, TABS[tab], 35)
	if not _slot.is_empty():
		_choices(kit)
		return
	match tab:
		0:
			for key in ATTR:
				var value: int = state.at.get(hero_id, {}).get(key, 0)
				_words("%s   %d" % [ATTR[key][0], value], 27)
				_words(ATTR[key][1])
				if mode == "camp" and state.at.has(hero_id):
					var cost := _attribute_cost(state, hero_id)
					UI.button(detail, "Aumentar   ·   %d almas" % cost, raise_attribute.bind(key)).disabled = int(state.souls) < cost
			if mode == "camp":
				UI.label(detail, "%d almas" % state.souls, 22)
		1:
			_equipped("weapon", kit.weapon)
		2:
			for i in range(GearData.ROOM.skills):
				_equipped("skills", kit.skills[i], i)
			_equipped("ult", kit.ult)
		3:
			for i in range(GearData.ROOM.acc):
				_equipped("acc", kit.acc[i], i)
		4:
			_equipped("outfit", kit.outfit)
		5:
			_tree(state)
		6:
			_words(hero.line, 28)
			_words(hero.passive, 24)


func _words(message: String, font_size: int = 22) -> void:
	var text := UI.label(detail, message, font_size)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _equipped(slot: String, id: Variant, index: int = 0) -> void:
	var item: Dictionary = GearData.ITEMS.get(id, {})
	var title: String = item.get("name", "Vazio")
	var open := slot != "skills" or mode != "camp" or index < _arts()
	if not open:
		title = "Espaço fechado"
	var icon := Icons.texture_for(item.get("icon", id if id != null else "none"))
	if mode != "view" and open:
		UI.button(detail, "%s   ·   Trocar" % title, _choose.bind(slot, index), icon)
	else:
		UI.button(detail, title, func() -> void: pass, icon).disabled = true
	if item.has("text"):
		_words(item.text)
	if slot == "weapon":
		if GearData.forged(id) != null:
			_words("Forja de Sindri")
		var plus := int(Wild.load_save().plus.get(id, 0)) if mode == "camp" else GearData.forge_level(id)
		UI.weapon_card(detail, GearData.weapon_stats(id, plus, hero_id))


func _choose(slot: String, index: int) -> void:
	_slot = slot
	_index = index
	_refresh()


func _choices(kit: Dictionary) -> void:
	UI.button(detail, "Voltar à ficha", select_tab.bind(tab)).grab_focus()
	var choices: Array = _gear(GearData.choices.bind(hero_id, _slot))
	var current: Variant = kit[_slot][_index] if GearData.ROOM.has(_slot) else kit[_slot]
	if _slot == "acc":
		UI.button(detail, "Esvaziar espaço", _equip.bind(null), Icons.texture_for("none"))
	for id in choices:
		var item: Dictionary = GearData.ITEMS[id]
		var button := UI.button(detail, item.name, _equip.bind(id), Icons.texture_for(item.get("icon", id), 64, current == id))
		button.tooltip_text = item.get("text", "")
		if _slot == "outfit":
			button.focus_entered.connect(galaxy.show_hero.bind(hero_id, id))
			button.mouse_entered.connect(galaxy.show_hero.bind(hero_id, id))


func _equip(id: Variant) -> void:
	if mode != "view":
		_gear(GearData.equip.bind(hero_id, _slot, id, _index))
	select_tab(tab)
	_tabs[tab].grab_focus()


func _gear(action: Callable) -> Variant:
	if mode != "camp" or GearData.BOON.gear is Dictionary:
		return action.call()
	var state := Wild.load_save()
	var old := GearData.BOON
	var tools := {"shinkai": ["rifle", "pistola", null], "thomas": ["escopeta", "teia", "sal"], "mikhail": ["rifle", "hook", "picareta"]}
	if hero_id in Wild.TEAM and not state.gear.has(hero_id):
		var kit: Dictionary = GearData.GEAR[hero_id].start.duplicate(true)
		kit.skills = [kit.skills[0], null, null]
		kit.acc = tools[hero_id]
		state.gear[hero_id] = kit
	GearData.BOON = old.duplicate()
	GearData.BOON.gear = state.gear
	GearData.BOON["has"] = func(id: String) -> bool: return id in state.items
	GearData.BOON.save = Wild.save
	var result: Variant = action.call()
	GearData.BOON = old
	return result


static func hero_level(state: Dictionary, id: String) -> int:
	var level := 1
	for value in state.at.get(id, {}).values():
		level += int(value)
	return level


static func _attribute_cost(state: Dictionary, id: String) -> int:
	return roundi(60.0 * pow(1.17, hero_level(state, id) - 1) / 5.0) * 5


func raise_attribute(key: String) -> bool:
	var state := Wild.load_save()
	var attributes: Variant = state.at.get(hero_id)
	if mode != "camp" or not attributes is Dictionary or not ATTR.has(key) or not attributes.has(key):
		return false
	var cost := _attribute_cost(state, hero_id)
	if int(state.souls) < cost:
		return false
	state.souls -= cost
	attributes[key] += 1
	_save_progress()
	return true


func _arts() -> int:
	var learned: Array = Wild.load_save().skills.get(hero_id, [])
	return 1 + int("art2" in learned) + int("art3" in learned)


func _tree(state: Dictionary) -> void:
	UI.label(detail, "%d pontos" % state.pts, 23)
	for key in TREE:
		var node: Array = TREE[key]
		if not node[4].is_empty() and node[4] != hero_id:
			continue
		var reason := _skill_reason(state, key)
		UI.label(detail, node[0], 27)
		_words(node[1])
		var price := "%d ponto(s)" % node[2]
		if mode == "camp" and state.skills.has(hero_id):
			UI.button(detail, "Aprender   ·   " + price if reason.is_empty() else reason, learn_skill.bind(key)).disabled = not reason.is_empty()
		else:
			_words(reason if not reason.is_empty() else price)


func _skill_reason(state: Dictionary, key: String) -> String:
	var node: Array = TREE[key]
	var learned: Array = state.skills.get(hero_id, [])
	if key in learned:
		return "Aprendido"
	if not node[3].is_empty() and not node[3] in learned:
		return "Depois de " + TREE[node[3]][0]
	return "Pontos insuficientes" if int(state.pts) < int(node[2]) else ""


func learn_skill(key: String) -> bool:
	var state := Wild.load_save()
	if mode != "camp" or not state.skills.has(hero_id) or not TREE.has(key):
		return false
	var node: Array = TREE[key]
	if (not node[4].is_empty() and node[4] != hero_id) or not _skill_reason(state, key).is_empty():
		return false
	state.pts -= node[2]
	state.skills[hero_id].append(key)
	_save_progress()
	return true


func _save_progress() -> void:
	Wild.save()
	progress_changed.emit()
	_refresh()
	_tabs[tab].grab_focus()

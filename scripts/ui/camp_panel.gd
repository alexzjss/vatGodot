class_name CampPanel
extends Control

const UI := preload("res://scripts/ui/menu_ui.gd")
const GearData := preload("res://scripts/progress/gear.gd")
const Wild := preload("res://scripts/progress/wild_save.gd")
const Icons := preload("res://scripts/ui/item_icons.gd")
const Marks := preload("res://scripts/ui/marks.gd")
const Equip := preload("res://scripts/ui/equip_panel.gd")
const Galaxy := preload("res://scripts/ui/galaxia.gd")
const PAGES := {"rest": ["Fogueira", "camp"], "gear": ["Personagens", "hero"],
	"forge": ["Ferraria", "forge"], "map": ["Mapa", "map"], "pack": ["Mochila", "bag"]}
const MATS := {"steel": "Aço velho", "bone": "Osso de cova", "frost": "Coração de gelo",
	"horn": "Chifre de demônio", "amber": "Âmbar dourado"}
const STEPS := [{"steel": 3, "souls": 100}, {"steel": 5, "souls": 220}, {"steel": 7, "bone": 3, "souls": 420},
	{"steel": 9, "frost": 2, "amber": 1, "souls": 700}, {"steel": 12, "horn": 3, "amber": 2, "souls": 1100}]
const MAKE := {"geada": {"frost": 5, "steel": 6, "souls": 400}, "chifre": {"horn": 5, "steel": 6, "souls": 600}}
const BREW := {"frasco": {"frost": 1}, "oleo": {"bone": 2}, "isca": {"horn": 1, "bone": 1}}
const CAMPS := {"start": "O Acampamento na Montanha", "farm": "Fazenda Snape, portão leste",
	"castle": "Pé do Castelo Salazar", "snow": "A Cidade Soterrada, estrada oeste", "city": "Diante da Cidade Murada",
	"tree": "O Portão Fechado", "tower": "Diante da Torre do Feiticeiro", "hunt": "A Fogueira dos Caçadores",
	"shrine": "O Anel da Pedra Azul"}

signal closed
signal travel_requested(camp_id: String)

var page := "rest"
var standalone := false
var hero_id := "shinkai"
var _use_only := false
var _wallet: Label
var _content: Control
var _pages := {}
var _equip: Control
var _details: VBoxContainer
var _preview: Control
var _selected := ""
var _degree := 0


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color("#18161b")
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var layout := UI.box(self)
	UI.rect(layout, 0.04, 0.04, 0.96, 0.95)
	var header := UI.box(layout, true)
	_wallet = UI.label(header, "", 30)
	_wallet.size_flags_horizontal = SIZE_EXPAND_FILL
	UI.button(header, "Voltar", func() -> void: closed.emit())
	if not standalone:
		var navigation := UI.box(layout, true)
		for id in PAGES:
			_pages[id] = UI.button(navigation, "", select_page.bind(id))
			_pages[id].size_flags_horizontal = SIZE_EXPAND_FILL
	_content = Control.new()
	_content.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(_content)
	select_page(page if PAGES.has(page) else "rest")
	if not standalone:
		_pages[page].grab_focus()


func back() -> bool:
	return is_instance_valid(_equip) and _equip.back()


func select_page(id: String) -> void:
	if not PAGES.has(id):
		return
	page = id
	_update_wallet()
	_equip = null
	UI.clear(_content)
	for key in _pages:
		_pages[key].text = ("›   " if key == page else "") + PAGES[key][0]
		_pages[key].icon = Marks.texture_for(PAGES[key][1], 48, key == page)
	if page == "gear":
		_equip = Equip.new()
		_equip.mode = "camp"
		_equip.hero_id = hero_id
		_equip.standalone = false
		_equip.progress_changed.connect(_update_wallet)
		_equip.hero_changed.connect(func(id: String) -> void: hero_id = id)
		_content.add_child(_equip)
		_equip.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		return
	var layout := UI.box(_content)
	layout.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	match page:
		"rest": _rest(layout)
		"forge": _forge(layout)
		"map": _map(layout)
		"pack": _pack(layout)


func _update_wallet() -> void:
	var state := Wild.load_save()
	_wallet.text = "%s   /   %s     ·     %d almas     ·     %d pontos" % [PAGES[page][0], _camp_name(state.camp), state.souls, state.pts]


func _rest(layout: VBoxContainer) -> void:
	var state := Wild.load_save()
	UI.label(layout, "À luz da fogueira", 45)
	var party := UI.box(layout, true)
	for id in Wild.TEAM:
		var words := "%s   /   Nível %d" % [GearData.HEROES[id].name, Equip.hero_level(state, id)]
		if standalone:
			UI.label(party, words)
		else:
			UI.button(party, words, _pick_hero.bind(id), UI.asset("fighters/%s/face.webp" % id))
	var hours := UI.box(layout, true)
	var time := float(state.time)
	var hour := "Noite" if time < 0.22 or time > 0.84 else ("Manhã" if time < 0.45 else ("Dia" if time < 0.66 else "Anoitecer"))
	UI.label(hours, "Hora: " + hour)
	for option in [["Manhã", 0.32], ["Anoitecer", 0.74], ["Noite", 0.92]]:
		UI.button(hours, option[0], _wait_at.bind(option[1]))
	UI.label(layout, "Frascos: %d/%d" % [state.flask, state.flasks])
	_materials(UI.box(layout, true), state)


func _wait_at(time: float) -> void:
	Wild.load_save().time = time
	Wild.save()
	select_page("rest")


func _pick_hero(id: String) -> void:
	hero_id = id
	select_page("gear")


func _forge(layout: VBoxContainer) -> void:
	var state := Wild.load_save()
	_materials(UI.box(layout, true), state)
	var columns := UI.box(layout, true, 16)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	_preview = Galaxy.new()
	_preview.hero_id = hero_id
	_preview.size_flags_horizontal = SIZE_EXPAND_FILL
	_preview.custom_minimum_size.x = 300
	columns.add_child(_preview)
	var catalog := UI.box(columns)
	catalog.custom_minimum_size.x = 630
	var types := UI.box(catalog, true)
	UI.button(types, "Armas", _category.bind(false))
	UI.button(types, "Uso único", _category.bind(true))
	var list := UI.scroll(catalog)
	var items: Array = BREW.keys() if _use_only else _weapons(state)
	for key in items:
		var item: Dictionary = GearData.ITEMS[key]
		var row := UI.box(list, true, 4)
		var name := UI.label(row, item.name, 21)
		name.size_flags_horizontal = SIZE_EXPAND_FILL
		if _use_only:
			_forge_entry(row, key, 0, "×%d" % state.use.get(key, 0), state.recipes.has(key))
		else:
			for degree in range(STEPS.size() + 1):
				_forge_entry(row, key, degree, "+%d" % degree, degree <= int(state.plus.get(key, 0)))
	var detail := UI.box(columns)
	detail.custom_minimum_size.x = 400
	_details = UI.scroll(detail)
	if not items.has(_selected):
		_selected = items[0]
		_degree = int(state.plus.get(_selected, 0)) if not _use_only else 0
	_show_recipe(_selected, _degree)


func _forge_entry(row: Control, id: String, degree: int, caption: String, reached: bool) -> void:
	var entry := UI.button(row, caption, _show_recipe.bind(id, degree), Icons.texture_for(id, 40, reached))
	entry.focus_entered.connect(_show_recipe.bind(id, degree))
	entry.tooltip_text = GearData.ITEMS[id].name


func _category(use_only: bool) -> void:
	_use_only = use_only
	select_page("forge")


func _show_recipe(id: String, degree: int) -> void:
	_selected = id
	_degree = degree
	UI.clear(_details)
	var state := Wild.load_save()
	var item: Dictionary = GearData.ITEMS[id]
	var cost := {}
	var reason := ""
	var verb := "Fabricar"
	UI.label(_details, item.name + ("   +%d" % degree if not _use_only else ""), 29)
	_words(_details, item.get("text", ""))
	if _use_only:
		cost = BREW[id]
		if not state.recipes.has(id):
			reason = "Falta a receita."
		elif int(state.use.get(id, 0)) >= _capacity(state):
			reason = "Não cabe mais."
		_words(_details, "Uso único   ·   No bornal %d/%d" % [state.use.get(id, 0), _capacity(state)])
	else:
		var bearer := _bearer(id)
		_preview.show_hero(bearer)
		UI.weapon_card(_details, GearData.weapon_stats(id, degree, bearer))
		var current := int(state.plus.get(id, 0))
		if MAKE.has(id) and not state.items.has(id):
			cost = MAKE[id]
			verb = "Forjar"
			if degree != 0:
				reason = "Forje a arma primeiro."
		elif degree == current + 1:
			cost = STEPS[current]
			verb = "Melhorar para +%d" % degree
		elif degree > current + 1:
			reason = "Antes, o grau +%d." % (current + 1)
		elif degree == current and current < STEPS.size():
			cost = STEPS[current]
			verb = "Melhorar para +%d" % (current + 1)
		else:
			reason = "Grau já alcançado."
		if not standalone and state.camp != "start" and not cost.is_empty():
			reason = "A forja fica no acampamento da montanha."
	for material in cost:
		var words := "%s   ·   %d / %d" % [MATS.get(material, "Almas"), _held(state, material), cost[material]]
		_words(_details, words)
	if reason.is_empty() and not _afford(state, cost):
		reason = "Falta material."
	if not reason.is_empty():
		_words(_details, reason)
	if not cost.is_empty():
		UI.button(_details, verb, _craft_selected).disabled = not reason.is_empty()


func _craft_selected() -> void:
	var success := craft(_selected) if _use_only else forge(_selected, _degree)
	if success:
		_degree = int(Wild.load_save().plus.get(_selected, 0)) if not _use_only else 0
		select_page("forge")


func forge(id: String, degree: int) -> bool:
	var state := Wild.load_save()
	if not _weapons(state).has(id) or (not standalone and state.camp != "start"):
		return false
	if MAKE.has(id) and not state.items.has(id):
		if degree != 0 or not _pay(state, MAKE[id]):
			return false
		state.items.append(id)
	else:
		var current := int(state.plus.get(id, 0))
		if current < 0 or current >= STEPS.size() or degree not in [current, current + 1] or not _pay(state, STEPS[current]):
			return false
		state.plus[id] = current + 1
	Wild.save()
	return true


func craft(id: String) -> bool:
	var state := Wild.load_save()
	var count := int(state.use.get(id, 0))
	if not BREW.has(id) or not state.recipes.has(id) or count >= _capacity(state) or not _pay(state, BREW[id]):
		return false
	state.use[id] = count + 1
	Wild.save()
	return true


func _weapons(state: Dictionary) -> Array:
	var weapons := []
	for id in Wild.TEAM:
		var saved: Dictionary = state.gear.get(id, {})
		var held: String = saved.get("weapon", GearData.GEAR[id].start.weapon)
		for key in GearData.GEAR[id].items:
			var item: Dictionary = GearData.ITEMS[key]
			if item.kind != "weapon" or weapons.has(key) or MAKE.has(key):
				continue
			if item.get("prop") == "bare" and key != held:
				continue
			if key == held or state.items.has(key) or GearData.choices(id, "weapon").has(key):
				weapons.append(key)
	weapons.append_array(MAKE.keys())
	return weapons


func _bearer(id: String) -> String:
	var state := Wild.load_save()
	for hero in Wild.TEAM:
		if state.gear.get(hero, {}).get("weapon", GearData.GEAR[hero].start.weapon) == id:
			return hero
	for hero in Wild.TEAM:
		if id in GearData.GEAR[hero].items:
			return hero
	return hero_id


func _map(layout: VBoxContainer) -> void:
	var state := Wild.load_save()
	UI.label(layout, "Mapa e viagem   /   Acampamentos acesos", 38)
	var list := UI.scroll(layout)
	if state.camps.is_empty():
		_words(list, "Nenhum acampamento descoberto.")
	for id in state.camps:
		var caption := _camp_name(id) + ("   ·   Aqui" if id == state.camp else "   ›")
		UI.button(list, caption, travel_to.bind(id), Marks.texture_for("travel")).disabled = id == state.camp


func travel_to(id: String) -> bool:
	var state := Wild.load_save()
	if id == state.camp or not state.camps.has(id):
		return false
	state.camp = id
	Wild.save()
	if is_inside_tree():
		select_page(page)
	travel_requested.emit(id)
	return true


func _pack(layout: VBoxContainer) -> void:
	var state := Wild.load_save()
	var columns := UI.box(layout, true)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	var stock := UI.box(columns)
	stock.size_flags_horizontal = SIZE_EXPAND_FILL
	UI.label(stock, "Materiais", 32)
	_materials(stock, state)
	UI.label(stock, "Consumíveis   /   Uso único", 32)
	if state.use.values().all(func(count: Variant) -> bool: return int(count) <= 0):
		_words(stock, "Nenhum consumível no bornal.")
	for key in BREW:
		if int(state.use.get(key, 0)) > 0:
			_icon_row(stock, key, "%s   ×%d" % [GearData.ITEMS[key].name, state.use[key]])
	var journal := UI.scroll(columns)
	UI.label(journal, "Relíquias", 32)
	_list(journal, state.relics, "Nenhuma relíquia.")
	UI.label(journal, "Anotações", 32)
	_list(journal, state.notes, "Nenhuma anotação.")


func _list(parent: Control, values: Array, empty: String) -> void:
	if values.is_empty():
		_words(parent, empty)
	for value in values:
		_words(parent, str(value))


func _materials(parent: Control, state: Dictionary) -> void:
	for key in MATS:
		_icon_row(parent, "mat:" + key, "%s   ×%d" % [MATS[key], state.mats.get(key, 0)], TextServer.AUTOWRAP_OFF)


func _icon_row(parent: Control, id: String, caption: String, wrap := TextServer.AUTOWRAP_WORD_SMART) -> void:
	var row := UI.box(parent, true, 5)
	var image := UI.portrait(row, "")
	image.texture = Icons.texture_for(id)
	image.custom_minimum_size = Vector2(32, 32)
	UI.label(row, caption, 22).autowrap_mode = wrap


func _words(parent: Control, words: String) -> void:
	UI.label(parent, words, 22).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


static func _camp_name(id: String) -> String:
	return CAMPS.get(id, id)


static func _capacity(state: Dictionary) -> int:
	return 4 if state.bornal else 2


static func _held(state: Dictionary, key: String) -> int:
	return int(state.souls if key == "souls" else state.mats.get(key, 0))


static func _afford(state: Dictionary, cost: Dictionary) -> bool:
	return cost.keys().all(func(key: String) -> bool: return _held(state, key) >= int(cost[key]))


static func _pay(state: Dictionary, cost: Dictionary) -> bool:
	if not _afford(state, cost):
		return false
	for key in cost:
		if key == "souls":
			state.souls -= cost[key]
		else:
			state.mats[key] = _held(state, key) - int(cost[key])
	return true

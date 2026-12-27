extends RefCounted

const Store := preload("res://scripts/progress/save_service.gd")
const Campaign := preload("res://scripts/progress/campaign_progress.gd")
const Wild := preload("res://scripts/progress/wild_save.gd")
const Hunts := preload("res://scripts/progress/hunts_save.gd")
const Options := preload("res://scripts/progress/options_store.gd")
const Bindings := preload("res://scripts/progress/binds.gd")


static func run(check: Callable) -> void:
	var base_dir := Store.base_dir
	Store.base_dir = "user://test_saves_%d_%d/" % [OS.get_process_id(), Time.get_ticks_usec()]
	_saves(check)
	_progress(check)
	_binds(check)
	for key in ["record", Campaign.KEY, Campaign.RANK_KEY, Campaign.TRICKSTER_KEY, Wild.KEY,
			Hunts.KEY, Options.KEY, Bindings.KEY]:
		Store.erase(key)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Store.base_dir))
	Store.base_dir = base_dir
	Bindings.load_binds()


static func _saves(check: Callable) -> void:
	check.call(not Store.exists("record") and Store.read_json("record", {}) == {}, "save ausente")
	var payload := {"list": ["shinkai"], "enabled": true}
	var wrote := Store.write_json("record", payload)
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(Store.base_dir + "record.json"))
	check.call(wrote == OK and raw is Dictionary and raw.schema_version == 1 and raw.data == payload
		and Store.read_json("record") == payload, "save JSON versionado")
	var versioned := {"schema_version": 2, "name": "cronos"}
	Store.write_json("record", versioned)
	var loaded: Dictionary = Store.read_json("record", {})
	check.call(loaded.size() == 2 and loaded.get("schema_version") == 2
		and loaded.get("name") == versioned.name and Store.exists("record"), "save já versionado")
	var file := FileAccess.open(Store.base_dir + "record.json", FileAccess.WRITE)
	file.store_string("{incompleto")
	file.close()
	check.call(Store.read_json("record", payload) == payload
		and Store.write_json("../record", {}) == ERR_INVALID_PARAMETER, "save inválido usa fallback ou recusa a chave")
	check.call(Store.erase("record") == OK and not Store.exists("record"), "remoção de save")


static func _progress(check: Callable) -> void:
	var chapters := [{"id": "hudson", "foe": "hudson"}, {"id": "lesson", "foe": "cronos", "tutorial": true},
		{"id": "scene"}, {"id": "cronos", "foe": "cronos"}]
	check.call(Campaign.cleared().is_empty() and Campaign.ranks().is_empty()
		and not Campaign.beaten(chapters) and not Campaign.trickster_seen(), "campanha nova")
	Campaign.clear("hunts")
	Campaign.clear("hudson")
	check.call(Campaign.cleared() == ["hunts"] + Campaign.HUNTS and not Campaign.beaten(chapters), "migração das seis caçadas")
	Campaign.clear("cronos")
	Campaign.rate("cronos", 1)
	Campaign.rate("cronos", 3)
	Campaign.rate("cronos", 2)
	Campaign.mark_trickster_seen()
	check.call(Campaign.beaten(chapters) and Campaign.ranks().cronos == 3
		and Campaign.trickster_seen(), "fim da campanha, recorde de ranking e Trickster")
	Campaign.clear("shadow")
	check.call(Campaign.beaten([{"id": "other", "foe": "other"}]), "Shadow também encerra a campanha")

	var blank := Wild.blank()
	check.call(blank.at.keys() == Wild.TEAM and blank.skills.keys() == Wild.TEAM
		and blank.drop == null and blank.flaskBase == 1 and blank.pts == 2, "mundo aberto novo")
	Store.write_json(Wild.KEY, {"v": 1, "camp": "V-N05", "camps": ["start", "V-N05", "V-N06"],
		"relics": ["Frozen lark", "Outro"], "flasks": 6, "flask": 4,
		"at": {"shinkai": {"power": 1}}, "skills": {"shinkai": ["skill"]}, "mats": {"bone": 3}})
	var world := Wild.load_save()
	check.call(world.camp == "V-N06" and world.camps == ["start", "V-N06"]
		and world.relics == ["Cotovia congelada", "Outro"] and world.flasks == 3 and world.flask == 3
		and world.flaskBase == 1 and world.at.thomas == blank.at.thomas
		and world.at.shinkai.size() == 1 and world.at.shinkai.power == 1
		and world.skills.shinkai == ["skill"] and world.mats.bone == 3 and world.mats.steel == 2,
		"migrações de acampamento, relíquias e frasco")
	world.souls = 84
	Wild.save()
	check.call(Store.read_json(Wild.KEY).souls == 84 and Wild.wipe() == blank
		and Store.read_json(Wild.KEY) == JSON.parse_string(JSON.stringify(blank)), "persistência e reinício do mundo aberto")

	check.call(Hunts.progress() == {"done": [], "spared": []}, "mural de caçadas vazio")
	Hunts.close("hudson", true)
	Hunts.close("mine", true)
	check.call(Hunts.progress() == {"done": ["hudson", "mine"], "spared": ["hudson", "mine"]}, "mural registra criaturas poupadas")
	Hunts.close("hudson", false)
	check.call(Hunts.progress() == {"done": ["hudson", "mine"], "spared": ["mine"]}, "mural atualiza desfecho sem duplicar")
	Hunts.wipe()
	check.call(not Store.exists(Hunts.KEY), "reinício do mural")

	check.call(Options.load_options() == Options.DEFAULTS, "opções padrão")
	Options.save_options({"hero": "mikhail"})
	Options.set_option("sfx", 0.25)
	var options := Options.load_options()
	check.call(options.hero == "mikhail" and options.sfx == 0.25 and options.quality == "Auto",
		"opções gravadas com preenchimento de padrões")
	check.call(Options.reset() == Options.DEFAULTS and not Store.exists(Options.KEY), "reinício das opções")


static func _binds(check: Callable) -> void:
	var layout := Bindings.load_binds()
	check.call(layout.kb.light == ["Mouse0", "KeyJ", null]
		and Bindings.pads(4) == ["parry", "aim"] and Bindings.LABELS.kb.move == "WASD"
		and Bindings.LABELS.ps.slots == "R1 + □ △ ○", "controles e dicas padrão")
	check.call(_mouse(&"light", MOUSE_BUTTON_LEFT) and _mouse(&"heavy", MOUSE_BUTTON_RIGHT)
		and _mouse(&"parry", MOUSE_BUTTON_MIDDLE) and _key(&"pause_game", KEY_ESCAPE)
		and _axis(&"move_forward", JOY_AXIS_LEFT_Y, -1) and _axis(&"look_right", JOY_AXIS_RIGHT_X, 1)
		and _axis(&"grab", JOY_AXIS_TRIGGER_RIGHT, 1) and _key(&"jump", KEY_SPACE)
		and _key(&"sprint", KEY_SHIFT),
		"InputMap recebe teclado, mouse e controle e preserva os analógicos")
	check.call(not Bindings.bindable("kb", "Escape") and not Bindings.bindable("pad", 20)
		and not Bindings.unbind("kb", "dodge", 0) and not Bindings.unbind("pad", "invalid", 0),
		"recusa teclas reservadas, posições inválidas e a remoção do último vínculo")
	var swap := Bindings.rebind("kb", "dodge", 0, "KeyJ")
	check.call(swap == {"from": "light", "empty": false} and _key(&"dodge", KEY_J)
		and not _key(&"light", KEY_J) and _key(&"light", KEY_F), "remapeamento troca vínculos no InputMap")
	check.call(Bindings.unbind("kb", "light", 0) and not _mouse(&"light", MOUSE_BUTTON_LEFT),
		"remoção atualiza o InputMap")
	var emptied := Bindings.rebind("kb", "light", 2, "KeyH")
	check.call(emptied == {"from": "flask", "empty": true}
		and InputMap.action_get_events(&"flask").any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton)
		and not _key(&"flask", KEY_H) and _key(&"light", KEY_H), "troca a partir de uma posição vazia")
	var shared := Bindings.rebind("pad", "aim", 0, 1)
	check.call(shared == {"from": null, "empty": false} and Bindings.pads(1) == ["parry", "aim"],
		"mira compartilha botão com ação que tem alternativa")
	var moved := Bindings.rebind("pad", "aim", 0, 2)
	check.call(moved == {"from": "light", "empty": true} and Bindings.pads(2) == ["aim"]
		and Bindings.pads(1) == ["parry"], "mira troca botão se não houver alternativa")
	Bindings.restore("kb")
	layout = Bindings.load_binds()
	check.call(layout.kb.light == ["Mouse0", "KeyJ", null] and layout.pad.aim == [2, null],
		"restauração por dispositivo e recarga do remapeamento gravado")
	Store.write_json(Bindings.KEY, {"kb": {"dodge": ["Space", "ShiftLeft"], "parry": ["KeyF", "KeyL"],
		"pause": ["Escape"], "light": ["KeyW", "Mouse0"]}, "pad": {"jump": [10, 1.5]}})
	layout = Bindings.load_binds()
	check.call(layout.kb.jump == ["Space", null, null] and layout.kb.dodge == ["KeyF", null, null]
		and layout.kb.parry == [null, "KeyL", null] and layout.kb.light == [null, "Mouse0", null]
		and layout.pad.jump == [10, null] and Bindings.LABELS.kb.pause == "Esc", "migração e sanitização dos controles")


static func _key(action: StringName, key: Key) -> bool:
	return InputMap.action_get_events(action).any(func(e: InputEvent) -> bool:
		return e is InputEventKey and e.physical_keycode == key)


static func _mouse(action: StringName, button: MouseButton) -> bool:
	return InputMap.action_get_events(action).any(func(e: InputEvent) -> bool:
		return e is InputEventMouseButton and e.button_index == button)


static func _axis(action: StringName, axis: JoyAxis, direction: float) -> bool:
	return InputMap.action_get_events(action).any(func(e: InputEvent) -> bool:
		return e is InputEventJoypadMotion and e.axis == axis and e.axis_value == direction)

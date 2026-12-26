extends RefCounted

const Store := preload("res://scripts/progress/save_service.gd")
const Campaign := preload("res://scripts/progress/campaign_progress.gd")
const Equipment := preload("res://scripts/progress/gear.gd")
const Icons := preload("res://scripts/ui/item_icons.gd")
const Marks := preload("res://scripts/ui/marks.gd")


static func run(check: Callable) -> void:
	var base_dir := Store.base_dir
	Store.base_dir = "user://test_gear_%d_%d/" % [OS.get_process_id(), Time.get_ticks_usec()]
	_equipment(check)
	for key in [Equipment.KEY, Equipment.SINDRI_KEY, Campaign.KEY]:
		Store.erase(key)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Store.base_dir))
	Store.base_dir = base_dir
	_icons(check)


static func _equipment(check: Callable) -> void:
	check.call(Equipment.ITEMS.size() == 89 and Equipment.GEAR.keys() == ["kaizerluz", "shinkai", "thomas", "mikhail"]
		and Equipment.ITEMS.canhaoG.aimed and Equipment.ITEMS.disparo.cool == 0
		and Equipment.ITEMS.rifle.head == 185 and Equipment.ITEMS.escudo.chip == 0.12
		and Equipment.ITEMS.lancaserp.live == "serpent" and Equipment.ITEMS.frasco.kind == "use", "catálogo de equipamento e skills")
	check.call(Equipment.loadout("kaizerluz").weapon == "aurora" and Equipment.loadout("unknown") == null
		and Equipment.loadout("thomas").acc == ["escopeta", null, null], "kits iniciais e lutador desconhecido")
	var result: Dictionary = Equipment.equip("shinkai", "skills", "indra", 1)
	check.call(result.skills == ["manto", "indra", "passo"] and Equipment.loadout("shinkai") == result,
		"equipar troca os slots e grava o kit")
	result = Equipment.equip("shinkai", "acc", null)
	check.call(result.acc == [null, null, null] and Equipment.loadout("shinkai").acc == result.acc,
		"esvaziar um espaço de acessório")
	check.call(Equipment.equip("shinkai", "skills", "indra", 3).skills == result.skills
		and Equipment.equip("shinkai", "weapon", "maul").weapon == "katana"
		and Equipment.equip("shinkai", "weapon", "osso").weapon == "katana"
		and Equipment.equip("shinkai", "weapon", null).weapon == "katana", "equipar rejeita espaços, itens ou desbloqueios inválidos")
	Store.write_json(Equipment.KEY, {"shinkai": {"skills": ["indra", "indra", "chute", "manto"],
		"weapon": "drill", "ult": "nonexistent"}})
	check.call(Equipment.loadout("shinkai").skills == ["indra", null, null]
		and Equipment.loadout("shinkai").ult == "thousand", "save de equipamento normaliza escolhas inválidas e duplicadas")

	Campaign.clear("pecado")
	check.call(Equipment.choices("thomas", "weapon").has("lancaserp")
		and not Equipment.choices("mikhail", "weapon").has("kazerehai"), "desbloqueio por capítulo")
	check.call(Equipment.forged("katana") == null, "forja de Sindri ainda fechada")
	Equipment.forjar()
	check.call(Equipment.forged("katana") == Equipment.SINDRI.katana and Equipment.forged("maul") == null
		and Store.exists(Equipment.SINDRI_KEY), "forja de Sindri persistida")
	var fighting := Equipment.fighting_as("shinkai", false, "katana")
	check.call(fighting.light == [18, 18, 21, 35] and is_equal_approx(fighting.post, 1.1)
		and Equipment.lent("mikhail", 0) == "alice", "bônus de combate de Sindri e skill da forma")
	check.call(Equipment.weapon_stats("katana") == {"damage": 29, "speed": 71, "reach": 43, "guard": 38, "charged": 26}
		and Equipment.weapon_stats("drill", 2) == {"damage": 70, "speed": 42, "reach": 90, "guard": 67, "charged": 69}
		and Equipment.weapon_stats("escudo").is_empty(), "barras das armas e melhoria de forja iguais à origem")

	var overlay := {}
	var calls := [0]
	var original_boon := Equipment.BOON.duplicate()
	Equipment.BOON.gear = overlay
	Equipment.BOON["has"] = func(id: String) -> bool: return id == "osso"
	Equipment.BOON.save = func() -> void: calls[0] += 1
	Equipment.BOON.forge = func(id: String) -> int: return 2 if id == "osso" else 0
	Equipment.equip("shinkai", "weapon", "osso")
	check.call(overlay.get("shinkai", {}).get("weapon") == "osso" and calls[0] == 1
		and Equipment.forge_level("osso") == 2 and Equipment.loadout("shinkai").weapon == "osso",
		"BOON desbloqueia, grava e consulta forja apenas no mundo aberto")
	Equipment.BOON.assign(original_boon)
	check.call(Equipment.loadout("shinkai").weapon == "drill" and Equipment.forge_level("osso") == 0,
		"retorno ao equipamento do duelo sem contaminar o save")


static func _icons(check: Callable) -> void:
	var ids := Equipment.ITEMS.keys() + ["steel", "bone", "frost", "horn", "amber"]
	var fingerprints := {}
	var bad: Array = []
	for item in ids:
		var texture := Icons.texture_for(item, 32)
		if texture == null or texture.get_size() != Vector2(32, 32):
			bad.append(item)
			continue
		var fingerprint := texture.get_image().get_data()
		if fingerprints.has(fingerprint):
			bad.append([item, fingerprints[fingerprint]])
		fingerprints[fingerprint] = item
	check.call(bad.is_empty() and fingerprints.size() == ids.size(), "94 desenhos distintos rasterizados a 32 px: %s" % [bad])
	var normal := Icons.texture_for("katana")
	var selected := Icons.texture_for("katana", 64, true)
	check.call(normal != null and normal == Icons.texture_for("katana") and selected != normal
		and _is_inverted(normal, selected), "ícone tem cache por tamanho e estado e inverte só preto e branco")
	check.call(Icons.texture_for("invalid") == Icons.texture_for("none") and Icons.texture_for("katana", 0) == null
		and Icons.texture_for("mat_steel") == Icons.texture_for("steel"), "ícone desconhecido, tamanho inválido e prefixo de material")
	var valid := true
	for id in Marks.ART:
		var mark := Marks.texture_for(id)
		valid = valid and mark != null and mark.get_size() == Vector2(48, 48)
	check.call(valid and Marks.texture_for("bag") == Marks.texture_for("pack")
		and Marks.texture_for("invalid") == Marks.texture_for("play")
		and _is_inverted(Marks.texture_for("forge"), Marks.texture_for("forge", 48, true)),
		"marcas do menu, aliases, fallback e estado selecionado")


static func _is_inverted(normal: ImageTexture, selected: ImageTexture) -> bool:
	if normal == null or selected == null:
		return false
	var a := normal.get_image().get_data()
	var b := selected.get_image().get_data()
	for i in range(0, a.size(), 4):
		if a[i + 3] != b[i + 3]:
			return false
		if a[i + 3] == 0:
			continue
		if a[i] not in [0, 255] or a[i] != a[i + 1] or a[i] != a[i + 2]:
			return false
		if b[i] != 255 - a[i] or b[i] != b[i + 1] or b[i] != b[i + 2]:
			return false
	return true

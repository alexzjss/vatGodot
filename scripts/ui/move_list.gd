class_name MoveList
extends Object
# A lista de golpes de um herói, montada do que ele tem equipado agora. Cada linha: [botões, nome, texto].

static func rows(id: String) -> Array:
	var k := func(a: String) -> String: return Prompts.key(a)
	var out: Array = [["", "BÁSICO", ""],
		[k.call("light") + " ×4", "Sequência", "Quatro golpes leves encadeados."],
		[k.call("heavy"), "Golpe pesado", "Lento, forte, gasta mais a guarda."],
		["%s %s %s" % [k.call("light"), k.call("light"), k.call("heavy")], "Lançar", "Joga o inimigo para o alto e sobe junto."],
		[k.call("light") + " no ar", "Combo aéreo", "Continua a sequência lá em cima."],
		[k.call("heavy") + " no ar", "Derrubar", "Crava o inimigo no chão."],
		[k.call("heavy") + " (ele no ar)", "Perseguir", "Voa até um inimigo já lançado."],
		[k.call("dodge"), "Esquiva", "Cancela golpes. No ar, troca de lado."],
		[k.call("parry"), "Parry", "No tempo certo contra o brilho dourado."],
		[k.call("light") + " após parry", "Contra-ataque", "Um golpe muito mais forte."],
		[k.call("light") + " guarda quebrada", "Execução", "O maior dano de um golpe só."]]
	out.append(["", "HABILIDADES", ""])
	for i in Progress.slots(id):
		var s := Progress.equipped(id, "skills", i)
		if s != "":
			var d: Dictionary = Catalog.SKILLS[s]
			out.append([k.call(["skill", "skill2", "skill3"][i]), "%s  (aura %d)" % [d.name, d.cost], d.text])
	for i in 3:
		var a := Progress.equipped(id, "acc", i)
		if a != "" and Catalog.ACCS[a].get("tool", false):
			out.append([k.call("tool"), str(Catalog.ACCS[a].name), Catalog.ACCS[a].text])
	var u := Progress.equipped(id, "ult")
	out.append([k.call("ult"), str(Catalog.ULTS[u].name), "Supremo (barra cheia). " + str(Catalog.ULTS[u].text)])
	if id != "thomas":
		out.append([k.call("awaken"), "Despertar", "Muda de forma (aura cheia, ou uma vez por luta com pouca vida)."])
	out.append(["", "EQUIPE", ""])
	out.append([k.call("swap"), "Trocar de herói", "Os outros dois lutam sozinhos."])
	var w: Dictionary = Catalog.WEAPONS[Progress.equipped(id, "weapon")]
	out.append(["Arma", str(w.name), w.text])
	return out

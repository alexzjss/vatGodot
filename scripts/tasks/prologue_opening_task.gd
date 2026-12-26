extends "task_base.gd"

const CITY := {"boss": &"voidwolf", "arena": &"dominoStreet", "task": &"Walk", "last": true,
	"walked": true, "road": {"place": "Domino City", "title": "Fim do expediente", "bell": 8,
		"lines": [[40, &"ekklai", "A cidade está cheia hoje."],
			[4, &"shinkai", "O sino. Ele só toca para quem tem a nossa idade."],
			[-12, &"mizu", "Para onde foi todo mundo?"],
			[-26, &"ekklai", "Então vamos. Pela ponte."]]},
	"to": {"boss": &"voidwolf", "arena": &"ponte", "task": &"Walk", "last": true,
		"road": {"place": "A ponte de corda", "title": "Sobre as folhas vermelhas",
			"lines": [[26, &"ekklai", "Não olha para baixo."], [-24, &"mizu", "Do outro lado começa a floresta."]]},
		"to": {"boss": &"voidwolf", "arena": &"cogumelos", "task": &"Meet",
			"retry": "Tentar de novo a partir do Lobo do Void",
			"to": {"boss": &"redfury", "arena": &"trilhaCogumelos", "task": &"Walk", "last": true,
				"road": {"place": "Floresta de cogumelos", "title": "O recife que virou floresta",
					"golem": true,
					"lines": [[30, &"mizu", "Dizem que isto era um recife de coral, antes da cúpula."],
						[2, &"ekklai", "Aquele ali é enorme. E parece com medo da gente."],
						[-30, &"shinkai", "Alguma coisa está nos seguindo."]]},
				"to": {"boss": &"redfury", "arena": &"cachoeira", "task": &"Meet",
					"retry": "Tentar de novo a partir do Red Fury",
					"to": {"boss": &"nsblade", "arena": &"subidaArvore", "task": &"Walk", "last": true,
						"road": {"place": "A árvore gigante", "title": "A subida por dentro",
							"lines": [[34, &"ekklai", "Escada dentro de um tronco. Nunca vi uma árvore assim."],
								[-26, &"mizu", "Aquele cogumelo é dourado."],
								[-32, &"shinkai", "Que cheiro é esse? Enxofre."]]},
						"to": {"boss": &"nsblade", "arena": &"arvore", "task": &"Night",
							"retry": "Tentar de novo a partir do Nightslasher"}}}}}}}

var scene_finished := false
var next_leg := {}
var _began := false


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	_began = false
	scene_finished = was_walked(&"pro_star")
	next_leg = {}
	hud.cinematic = true
	set_objective(&"opening", {"state": &"pending"})


func _on_step(_dt: float) -> void:
	if not _began:
		_began = true
		if not scene_finished:
			emit_feedback(&"set_walked", {"id": &"pro_star"})
			emit_feedback(&"scene", {"id": &"pro_star"})
			set_objective(&"opening", {"state": &"playing"})
	if scene_finished:
		next_leg = CITY.duplicate(true)
		set_objective(&"opening", {"state": &"done"})
		emit_feedback(&"shift", next_leg)
		finish(&"exit")

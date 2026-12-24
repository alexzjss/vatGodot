extends Task
# the Shadow of Evil in a house that is falling down: fire, wind and thunder die before they reach it (no skills,
# no supreme), pieces of ceiling come down, and the walls burn

var roof_t := 6.0
var burn_t := 0.0

func begin() -> void:
	label = "A BARREIRA"
	goal = "Só punhos e aço: cuidado com o teto e com as paredes em chamas"

func seal(_what: String) -> String:
	return "A BARREIRA ENGOLE"

func run(dt: float) -> void:
	note = "Habilidade e supremo não passam"
	roof_t -= dt
	if roof_t < 0.0 and not boss.st in ["die", "phase"]:
		roof_t = [7.0, 5.0, 3.5][boss.phase]
		var me: Hero = game.heroes[game.active]
		game.hazards.zone(me.position + me.wish * 3.0, {"r": 1.8, "delay": 1.1, "dmg": 14.0, "col": "fire"})
		if boss.phase > 1:
			game.hazards.zone(random_spot(), {"r": 1.8, "delay": 1.1, "dmg": 14.0, "col": "fire"})
	burn_t -= dt
	var me: Hero = game.heroes[game.active]
	if burn_t <= 0.0 and Vector2(me.position.x, me.position.z).length() > game.arena.radius - 1.7:
		burn_t = 0.8
		burn(me, 6.0)
		var f := fx()
		f.position = me.position
		f.pillar(0.6, Color(1.0, 0.45, 0.1), 1.8)
		f.die(0.2, 0.1)

extends Task
# Mamon does not fight to win. He wants to see whether you are worth coming back for, and leaves when he has
# seen enough

func begin() -> void:
	label = "O DESPREZO"
	goal = "Faça-o levar você a sério: apare e bata pesado"
	meter_color = Color(1.0, 0.3, 0.3)
	k = 0.0

func _gain(v: float) -> void:
	if complete:
		return
	k = minf(1.0, k + v)
	if k >= 1.0:
		win()
		say("JÁ CHEGA. AINDA NÃO ESTÁ MADURO", meter_color, 3.0)
		boss.hp = 0.0
		boss.atk = ""
		boss.set_state("die", "die", 0.1)

## he does not fall: he leaves
func floor_hp() -> float:
	return 0.0 if complete else boss.max_hp * 0.15

func parried(_h: Hero, _x: Dictionary) -> void:
	_gain(0.1)

func took(dmg: float, heavy: bool, clip: String) -> void:
	_gain(dmg / 14000.0 + (0.012 if heavy else 0.0) + (0.04 if clip in ["exec", "ult"] else 0.0))

func hero_hit(_h: Hero, _x: Dictionary) -> void:
	k = maxf(0.0, k - 0.04)

func run(_dt: float) -> void:
	note = "Entediado" if k < 0.35 else "Curioso" if k < 0.7 else "Interessado"

class_name Balance
extends Object
# Dificuldade e ajuste fino de cada chefe. Multiplica a vida calculada em boss.gd e o dano que os
# golpes dele tiram em game.gd. Medido com tools/test_balance.gd; ajuste a tabela e meça de novo.

## [vida, dano] por dificuldade: Fácil, Normal, Difícil
const LEVELS := [[0.75, 0.6], [1.0, 1.0], [1.2, 1.35]]

## chefe: [vida, dano] sobre o Normal; quem não está aqui fica em [1, 1]
const BOSS := {
	"cronos": [1.35, 0.80], "omega": [0.85, 0.70], "trovao": [0.95, 0.80], "ritual": [0.90, 0.80],
	"azazel": [1.05, 1.45], "guardian": [1.25, 0.80], "crono": [1.15, 1.15], "mamon": [1.00, 0.80],
	"square": [1.50, 1.85], "one": [1.05, 1.00], "mamonfury": [1.05, 0.75], "blackring": [0.80, 0.90],
	"reaper": [1.10, 0.90], "shade": [1.10, 0.90], "eclipse": [1.60, 1.85], "camp": [1.55, 2.00],
	"hooded": [1.35, 1.50], "x09": [1.15, 0.95], "depths": [1.25, 1.15], "akademia": [1.50, 1.45],
	"headmaster": [1.30, 1.95], "engine": [0.95, 1.25], "lancer": [1.55, 2.00], "cultist": [1.60, 1.20],
	"castle": [1.55, 1.80], "muster": [1.60, 1.50], "bruce": [1.60, 1.00], "agouro": [1.55, 1.40],
	"alkor": [1.50, 1.50], "claw": [1.60, 2.00], "trent": [0.95, 1.00], "fallen": [1.55, 1.10],
	"trickster": [1.60, 1.80], "wendigo": [1.60, 0.95], "frogman": [1.45, 1.15], "primordial": [1.50, 0.80],
	"royal": [1.55, 1.65], "headsman": [1.55, 1.05], "sirius": [1.00, 1.25], "colray": [1.60, 0.80],
	"colkung": [1.60, 0.90], "colallan": [1.60, 1.00], "colconnor": [1.60, 1.30], "colbowie": [1.60, 1.10],
	"colclint": [1.60, 1.15], "colgracie": [1.60, 0.95], "colazrael": [1.20, 1.05], "gadreel": [1.05, 0.85],
	"redgiant": [0.90, 0.75], "procession": [1.45, 1.90], "marksman": [1.15, 1.10],
}

static func hp(id: String) -> float:
	return float(LEVELS[Settings.values.difficulty][0]) * float(BOSS.get(id, [1.0, 1.0])[0])

static func damage(id: String) -> float:
	return float(LEVELS[Settings.values.difficulty][1]) * float(BOSS.get(id, [1.0, 1.0])[1])

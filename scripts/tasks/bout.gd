extends Task
# the Tournament of the Coliseum: one against one, inside the ring, nothing in anybody's hands

const RING := 8.0
var knockdowns := 0
var was_broken := false

func begin() -> void:
	label = "TORNEIO: MÃOS NUAS"
	goal = "Um contra um, sem armas: quebre a guarda para derrubar"
	game.arena.radius = RING + 1.2
	var rim := MeshInstance3D.new()
	var m := TorusMesh.new()
	m.inner_radius = RING - 0.08
	m.outer_radius = RING + 0.08
	m.rings = 128
	rim.mesh = m
	rim.material_override = Fx.glow(GOLD, 2.0)
	rim.scale.y = 0.3
	add_child(rim)
	for i in game.heroes.size():
		var h: Hero = game.heroes[i]
		for n in ["weapon_pivot", "sheath_pivot"]:
			var w: Node3D = h.fig.find_child(n, true, false)
			if w:
				w.visible = false
		h.pivot = null
		if i != game.active:
			h.benched = true
			h.visible = false
			h.hp = 0.0
			h.st = "down"
	for n in ["weapon_pivot", "sheath_pivot"]:
		var w: Node3D = boss.fig.find_child(n, true, false)
		if w:
			w.visible = false

func filter(dmg: float, _heavy: bool, _clip: String) -> float:
	return dmg * 1.35    # alone in the ring

func run(_dt: float) -> void:
	var down_ := boss.st == "broken"
	if down_ and not was_broken:
		knockdowns += 1
		say("QUEDA!", GOLD, 1.2)
	was_broken = down_
	k = boss.posture / 100.0
	note = "Quedas: %d" % knockdowns

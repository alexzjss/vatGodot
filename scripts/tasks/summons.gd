extends Task
# the Dark Enemy is quiet and patient, and whenever he can he is behind you. Turn your back long enough and you
# find out

var back := 0.0

func begin() -> void:
	label = "VIGÍLIA"
	goal = "Não dê as costas"
	meter_color = Color(1.0, 0.2, 0.25)

func run(dt: float) -> void:
	var me: Hero = game.heroes[game.active]
	var d := me.flat(boss.position)
	var behind := d.length() < 9.0 and me.forward().dot(d.normalized()) < -0.25 and boss.ready_for_hits()
	back = clampf(back + dt * (0.6 if behind else -1.2), 0.0, 1.0)
	k = back
	note = "Ele está às suas costas" if behind else ""
	if back >= 1.0:
		back = 0.0
		game.note("from_behind")
		boss._blink(inside(me.position - me.forward() * 1.8))
		var f := fx()
		f.position = me.position
		f.disc(1.4, RED, 0.55)
		f.die(0.15, 0.55)
		Snd.play("tell_red")
		say("NAS SUAS COSTAS!", RED, 1.0)
		game.hazards.zone(me.position, {"r": 1.4, "delay": 0.55, "dmg": 20.0, "col": "shade"})

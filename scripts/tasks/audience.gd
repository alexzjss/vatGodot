extends Task
# Sirius in his throne room: a hand that throws whoever it closes on out of the window. Climb back

var grab_t := 13.0
var at := Vector3.ZERO
var wait := -1.0

func begin() -> void:
	label = "A JANELA"
	goal = "Não deixe que ele o alcance: quem ele agarra vai pela janela"
	meter_color = RED

func run(dt: float) -> void:
	var me: Hero = game.heroes[game.active]
	if wait >= 0.0:
		wait -= dt
		k = 1.0 - wait / 1.2
		if wait < 0.0:
			if me.alive() and me.position.distance_to(at) < 1.7 and not me.st in ["dodge", "skill"]:
				_throw(me)
			grab_t = rng.randf_range(13.0, 18.0)
		return
	k = -1.0
	grab_t -= dt
	if grab_t < 0.0 and not boss.st in ["intro", "phase", "die"]:
		wait = 1.2
		at = me.position
		if boss.st == "idle":
			boss._blink(inside(at - me.forward() * 2.0))
			boss.wait = boss.t + 2.0
		var f := fx()
		f.position = at
		f.disc(1.6, RED, wait)
		f.die(0.2, wait)
		Snd.play("tell_red")
		say("A MÃO DELE: ESQUIVE!", RED, 1.2)

func _throw(h: Hero) -> void:
	game.note("thrown_out")
	say("PELA JANELA! SUBA DE VOLTA", RED, 1.6)
	Snd.play("boom")
	game.shake = 1.0
	h.position = around(0.0, game.arena.radius - 1.6) + Vector3(0, 5.0, 0)
	h.vel = Vector3.ZERO
	burn(h, 24.0)
	h.mercy = 1.5
	h.set_state("hurt", "hurt")

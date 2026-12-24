extends SceneTree
# plays every battle objective to the end with heroes that cannot die: first until the objective's own event has
# happened (the bell thrown, the chain pulled, the civilian saved...), then until the battle is won.
# godot --headless --path . --fixed-fps 60 --script tools/test_tasks.gd [-- id id ...]

const LIMIT := 20000

var game: Game
var task: Task
var id := ""
var i := 0

## what must have happened for each objective to count as done
func event() -> bool:
	var e := game.log_events
	var b := game.boss
	match id:
		"camp": return task.tower_hp > 0.0 and task.killed > 3
		"square": return task.saved > 0
		"procession": return e.has("shot_turned") and task.killed > 3
		"akademia", "castle", "muster": return task.cleared
		"one": return e.has("beam_back")
		"hooded": return b.hp < b.max_hp and e.has("knife")
		"azazel": return e.has("bell_thrown")
		"reaper": return e.has("salt")
		"ritual": return e.has("chant_broken")
		"guardian": return task.pulled == 4
		"alkor": return e.has("starved")
		"headmaster": return task.taken and not task.sealed
		"engine": return task.freed == 3 and e.has("rod")
		"gadreel": return e.has("roots_cut")
		"redgiant": return task.complete
		"agouro": return e.has("thread_cut")
		"claw": return e.has("disarmed") and e.has("rearmed")
		"eclipse": return e.has("door_down")
		"x09": return task.bonds == 0
		"depths": return e.has("fell")
		"shade": return task.seal("ult") != ""
		"mamonfury": return task.ring_r < game.arena.radius - 1.5
		"blackring": return e.has("from_behind")
		"crono": return e.has("seal_broken")
		"mamon": return task.complete
		"trovao": return e.has("dragon_down")
		"trent": return e.has("choked")
		"fallen": return e.has("shell_broken")
		"royal": return not task.axe_alive()
		"sirius": return e.has("thrown_out")
		"marksman": return task.complete
		"trickster": return task.note != ""
		"wendigo": return task.done.has("relit")
		"primordial": return task.done.has("relit")
		"frogman": return task.done.has("dry")
		_: return true   # the tournament: winning is the objective

func stand(h: Hero, at: Vector3, from: Vector3) -> void:
	var d := from - at
	d.y = 0.0
	h.position = at + (d.normalized() if d.length() > 0.05 else Vector3.BACK) * 1.3
	var to := h.flat(at)
	h.yaw = atan2(to.x, to.z)

func blow(h: Hero) -> void:
	game.strike(h, 200.0, true, "heavy")

func drive(seen: bool) -> void:
	var h: Hero = game.heroes[game.active]
	var b := game.boss
	for x: Hero in game.heroes:
		if not x.benched:
			x.hp = x.max_hp
	var behind := b.position - b.forward() * 4.0
	var want: Variant = task.want(h)
	var live := task.live_targets()
	var every := 10
	var strike_boss := true
	var idle_spot := behind
	if not seen:
		match id:
			"hooded":
				strike_boss = false
				if task.hostage:
					h.parry_t = 0.0
					if game.log_events.has("parried"):
						game.note("knife")
			"ritual": strike_boss = b.st == "scene"
			"one":
				strike_boss = false
				h.parry_t = 0.0
			"reaper":
				strike_boss = false
				for s in task.salts:
					if s.hp > 0 and i % 60 == 0:
						h.position = s.p
						game.boss_hits(h, {"kind": "r", "dmg": 5.0})
						return
			"crono":
				strike_boss = b.st == "attack" and task.writing != ""
				if b.st == "idle" and i % 90 == 0:
					b.target = h
					b.start("bind" if b.attacks.has("bind") else "carve")
			"sirius", "shade", "trickster", "mamonfury": every = 240
			"blackring":
				# run away from him, with the back turned
				Input.action_press("down")
				if h.position.distance_to(b.position) > 8.0 or h.position.distance_to(b.position) < 5.5:
					h.position = task.inside(b.position + Vector3(0, 0, 6.5 if b.position.z < 3.0 else -6.5))
				return
			"depths":
				if i % 120 == 0:
					h.position = Vector3(game.arena.radius - 1.2, 0, 0)
					return
				strike_boss = false
			"trent": strike_boss = task.breathing >= 0.0
			"claw":
				every = 30
				if task.grip <= 0.0 and task.cool <= 0.0:
					task.take(h)
			"alkor", "agouro", "gadreel": every = 8
			"x09":
				strike_boss = false
				var best: Variant = null
				for c in task.chains:
					var mid: Vector3 = (c.a + c.b) * 0.5
					if c.rest <= 0.0 and (best == null or mid.distance_to(b.position) < best.distance_to(b.position)):
						best = mid
				if best != null and b.st == "idle":
					h.position = task.inside(best + (best - b.position).normalized() * 2.5, 1.4)
					return
				return
			"wendigo", "primordial":
				strike_boss = false
				for f: TaskTarget in task.fires:
					if not f.lit:
						task.done["dark"] = true
						h.position = f.position + Vector3(0.8, 0, 0)
						return
				if task.done.has("dark"):
					task.done["relit"] = true
				return
			"frogman":
				strike_boss = false
				var spot: Variant = task.want(h)
				if spot != null:
					h.position = spot
				if task.humming > 2.3 and task.on_deck(h):
					task.done["dry"] = true
				return
	if id == "procession":
		h.parry_t = 0.0
		if not task.shot.is_empty():
			h.position = task.shot.at
			return
	if id == "azazel" and b.st == "die":
		h.position = task.exit_at
		return
	if id == "sirius" and not seen and task.wait >= 0.0:
		h.position = task.at
		h.st = "idle"
		return
	if id == "one" and task.prey:
		h.position = task.prey.position + Vector3(0.9, 0, 0)
		h.parry_t = 0.0
		return
	if not live.is_empty() and (want != null or task.solo or live.any(func(o): return o is TaskTarget and o.priority)):
		var best: Node3D = null
		for o in live:
			if best == null or (want != null and o.position.distance_to(want) < best.position.distance_to(want)):
				best = o
		stand(h, best.position, h.position)
		if i % every == 0:
			blow(h)
	elif not task.solo and strike_boss:
		stand(h, b.position, idle_spot)
		if i % every == 0:
			blow(h)
	else:
		h.position = task.inside(b.position + Vector3(0, 0, 6), 2.0)

func _initialize() -> void:
	_run()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var ids: Array = args if not args.is_empty() else Task.FILES.keys()
	var bad: Array = []
	for foe: String in ids:
		id = foe
		seed(int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 1)
		Game.setup = {"queue": [id], "index": 0, "arena": "", "hero": 0, "mode": "campaign", "menu": false}
		game = Game.new()
		root.add_child(game)
		await process_frame
		await process_frame
		task = game.task
		var seen := false
		i = 0
		while i < LIMIT and game.over == "":
			i += 1
			if not seen:
				seen = event()
				if seen:
					Input.action_release("down")
				# the boss must not fall before the objective has had its chance
				if not seen and not task.solo and not id in ["redgiant", "mamon", "marksman", "guardian"]:
					game.boss.hp = maxf(game.boss.hp, game.boss.max_hp * 0.5)
			drive(seen)
			game.ult_t = -1.0
			await process_frame
		seen = seen or event()
		Input.action_release("down")
		var ok := seen and game.over == "win"
		if not ok:
			bad.append(id)
			print("   chefe: %s hp=%.0f guarda=%.0f  medidor=%.2f" % [game.boss.st, game.boss.hp, game.boss.posture, task.k])
		print("%-12s %s  objetivo=%s fim=%s quadros=%d  [%s | %s]" % [id, "OK  " if ok else "FALHOU", seen, game.over, i, task.label, task.note])
		Engine.time_scale = 1.0
		game.queue_free()
		await process_frame
	print("%d de %d objetivos cumpridos; falharam: %s" % [ids.size() - bad.size(), ids.size(), bad])
	quit(0 if bad.is_empty() else 1)

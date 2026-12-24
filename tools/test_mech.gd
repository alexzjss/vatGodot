extends SceneTree
# makes every boss perform every one of its special attacks once, with the heroes unable to die.  godot --headless --path . --fixed-fps 60 --script tools/test_mech.gd

func _initialize() -> void:
	_run()

func _run() -> void:
	var bosses: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/bosses.json"))
	var args := OS.get_cmdline_user_args()
	var ids: Array = args if not args.is_empty() else bosses.keys()
	var total := 0
	var silent: Array = []
	var missing: Array = []
	for id: String in ids:
		Game.setup = {"queue": [id], "index": 0, "arena": "courtyard", "hero": 0, "mode": "duel", "menu": false}
		var game := Game.new()
		root.add_child(game)
		await process_frame
		await process_frame
		var B: Boss = game.boss
		B.signature = []
		for k: String in bosses[id].attacks:
			var plan := Mechanics.timeline(id, k, bosses[id].attacks[k], bosses[id].tune)
			if plan.is_empty():
				if bosses[id].attacks[k].has("cues"):
					missing.append(id + "." + k)
				continue
			if not B.attacks.has(k):
				silent.append(id + "." + k)
				continue
			B.target = game.heroes[0]
			B.phase = 2
			B.start(k)
			total += 1
			for i in 560:
				for h: Hero in game.heroes:
					h.hp = 100.0
				B.hp = B.max_hp
				B.posture = 0.0
				B.juggle_cd = 99.0
				game.ult_t = -1.0
				await process_frame
				if B.st != "attack":
					break
		print(id, " ", game.log_events.keys().filter(func(x): return x.begins_with("m_")).map(func(x): return x.substr(2)))
		game.queue_free()
		await process_frame
	print("ataques especiais executados: ", total)
	print("sem animação (ficaram de fora): ", silent)
	print("com cue no jogo web e sem tradução: ", missing)
	quit()

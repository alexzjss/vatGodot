extends SceneTree
# O computador luta contra cada chefe até vencer ou perder, várias vezes no mesmo processo, e mede:
# vitórias, duração, vida que sobrou, quadros caros, nós que ficaram, quem saiu da arena ou travou.
# godot --headless --path . --fixed-fps 60 --script tools/test_balance.gd -- [--dif=0|1|2] [--seeds=3] [--base=1000] [--only=a,b] [--cap=21600]

const PROGRESS := "user://progresso_balanco.json"

var dif := 1
var seeds := 3
var cap := 21600
var only: PackedStringArray = []
var base := 1000

func _initialize() -> void:
	_run()

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dif="):
			dif = int(a.trim_prefix("--dif="))
		elif a.begins_with("--seeds="):
			seeds = int(a.trim_prefix("--seeds="))
		elif a.begins_with("--base="):
			base = int(a.trim_prefix("--base="))
		elif a.begins_with("--cap="):
			cap = int(a.trim_prefix("--cap="))
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
	if FileAccess.file_exists(PROGRESS):
		DirAccess.remove_absolute(PROGRESS)
	Progress.path = PROGRESS
	Progress.forget()
	Settings.values["difficulty"] = dif
	var bosses: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/bosses.json"))
	var ids: Array = Array(only) if not only.is_empty() else bosses.keys()
	await process_frame
	var base_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var won := 0
	var fights := 0
	var worst_ms := 0.0
	var spikes := 0
	var total_frames := 0
	var peak_nodes := 0
	print("chefe vitorias tempo_s(vit) vida_time% chefe_resta%(derr) max_ataque_parado_s problemas")
	for id: String in ids:
		var W := 0
		var times: Array = []
		var lefts: Array = []
		var rests: Array = []
		var bad := {}
		var quiet_max := 0.0
		for s in seeds:
			seed(base + s * 77 + hash(id) % 1000)
			Engine.time_scale = 1.0
			Game.setup = {"queue": [id], "index": 0, "arena": "", "hero": s % 3, "mode": "duel", "menu": false}
			var g := Game.new()
			root.add_child(g)
			g.bot = true
			for h: Hero in g.heroes:
				h.driven = false
			var B: Boss = g.boss
			var n := 0
			var last_st := ""
			var st_t := 0
			var quiet := 0
			var unseen := 0
			var held := [0, 0, 0]
			var busy := [0, 0, 0]
			var last_t := [0.0, 0.0, 0.0]
			var before := Time.get_ticks_usec()
			while g.over == "" and n < cap:
				await process_frame
				n += 1
				var now := Time.get_ticks_usec()
				var ms := (now - before) / 1000.0
				before = now
				if n > 2:
					worst_ms = maxf(worst_ms, ms)
					spikes += int(ms > 8.0)
				if n % 30 == 0:
					peak_nodes = maxi(peak_nodes, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
				# the boss
				var out := Vector2(B.position.x, B.position.z).length() - g.arena.radius
				if out > -0.4:
					bad["chefe_fora %.1f %s" % [snappedf(out, 0.5), B.st]] = true
				if not B.position.is_finite():
					bad["chefe_nan"] = true
				if B.position.y > 9.0:
					bad["chefe_no_ceu"] = true
				var key := B.st + B.atk
				st_t = st_t + 1 if key == last_st else 0
				last_st = key
				if st_t == 900:
					bad["chefe_travado " + key] = true
				quiet = 0 if B.st != "idle" or g.ult_t >= 0.0 else quiet + 1
				quiet_max = maxf(quiet_max, quiet / 60.0)
				# one frame of it is normal (a parry that breaks the guard after the boss has stepped)
				unseen = unseen + 1 if B.hidden and B.st != "attack" and g.ult_t < 0.0 else 0
				if unseen == 30:
					bad["chefe_sumido " + B.st] = true
				# the heroes
				for i in 3:
					var h: Hero = g.heroes[i]
					var o := Vector2(h.position.x, h.position.z).length() - g.arena.radius
					if o > -0.4 and h.alive():
						bad["heroi_fora %.1f %s %s" % [snappedf(o, 0.5), h.st, h.kit.key if h.st == "skill" else h.move]] = true
					if not h.position.is_finite() or h.position.y > 9.0 or h.position.y < -0.2:
						bad["heroi_altura %s" % h.st] = true
					held[i] = held[i] + 1 if h.st == "held" else 0
					if held[i] == 420:
						bad["agarrao_nao_solta"] = true
					busy[i] = busy[i] + 1 if h.st not in ["idle", "move", "down", "held"] and h.t >= last_t[i] else 0
					last_t[i] = h.t
					if busy[i] == 900:
						bad["heroi_travado %s %s" % [h.st, h.move]] = true
			fights += 1
			total_frames += n
			var team := 0.0
			for h: Hero in g.heroes:
				team += h.hp / h.max_hp / 3.0
			if g.over == "win":
				W += 1
				won += 1
				times.append(n / 60.0)
				lefts.append(team * 100.0)
			else:
				rests.append(B.hp / B.max_hp * 100.0)
				if g.over == "":
					bad["sem_fim"] = true
			g.queue_free()
			await process_frame
			await process_frame
		print("%s %d/%d %s %s %s %.1f %s" % [id, W, seeds, _mean(times), _mean(lefts), _mean(rests), quiet_max, " ; ".join(bad.keys().slice(0, 5))])
	for i in 90:
		await process_frame
	Engine.time_scale = 1.0
	var left := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - base_nodes
	print("TOTAL dificuldade=%d vitorias=%d/%d quadros=%d pior_quadro_ms=%.1f quadros>8ms=%d pico_nos=%d nos_sobrando=%d orfaos=%d" % [dif, won, fights, total_frames, worst_ms, spikes, peak_nodes, left, int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))])
	if FileAccess.file_exists(PROGRESS):
		DirAccess.remove_absolute(PROGRESS)
	quit()

func _mean(a: Array) -> String:
	if a.is_empty():
		return "-"
	var s := 0.0
	for v in a:
		s += v
	return str(int(round(s / a.size())))

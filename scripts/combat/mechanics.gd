class_name Mechanics
extends RefCounted
# what each attack of the web game does beyond the swing: a list of [time, what, options].
# Times and numbers are the web game's; the shapes are retold with the patterns in hazards.gd.

## bosses that share the moves of another
const SAME := {"sirius": "one", "engine": "engine", "fallen": "trent", "headsman": "trent", "lancer": "trent", "cultist": "trent", "wild": "trent",
	# the open world borrows the bodies and the moves of others
	"w_wraith": "square", "w_hollow": "hooded", "w_rime": "camp", "w_frozen": "muster", "w_fiend": "muster", "w_butcher": "trent", "w_keeper": "trent",
	"w_knight": "royal", "w_antler": "claw", "w_demon": "claw", "w_lord": "royal", "sata": "shade", "mamonwild": "mamon"}
const TUNE_OF := {"sirius": "one", "fallen": "trent"}

static func _z(t: float, at: String, extra := {}) -> Array:
	var o := {"at": at}
	o.merge(extra, true)
	return [t, "zone", o]

static func _op(t: float, what: String, o := {}) -> Array:
	return [t, what, o]

static func _many(times: Array, what: String, o := {}) -> Array:
	return times.map(func(t): return [float(t), what, o.duplicate()])

## the blade that folds space: a cut through the hero, drawn a moment before
static func _fold(t: float, hit: float, off: float, dmg: float) -> Array:
	return [t, "lines", {"through": "foe", "angles": [off], "w": 1.2, "len": 18.0, "delay": hit - t, "dmg": dmg, "col": "white", "blink": true}]

## cue times of the data as a plain list
static func _cues(a: Dictionary) -> Array:
	return a.get("cues", []).map(func(c): return float(c[0]))

static func timeline(id: String, atk: String, a: Dictionary, T: Dictionary) -> Array:
	var out: Array = []
	var key: String = id + "." + atk
	var tn := func(n: String, extra := {}) -> Dictionary:
		var o: Dictionary = (T.get(n, {}) if T.get(n) is Dictionary else {}).duplicate()
		o.merge(extra, true)
		return o
	var cue := _cues(a)
	# attacks written for the fighters drawn by code carry their own list (tools/creatures.mjs)
	out.append_array(a.get("plan", []).map(func(p): return [float(p[0]), str(p[1]), (p[2] as Dictionary).duplicate()]))
	# ---- what the data itself describes ----
	for t in a.get("rifts", []):
		out.append(_z(t, "foe", tn.call("rift", {"col": "white", "lead": 0.22})))
	if a.has("lanes"):
		var L: Dictionary = a.lanes
		for i in int(L.n):
			out.append(_op(L.t + i * L.gap, "lines", tn.call("lane", {"through": "foe", "angles": [i * 2.4], "col": "white"})))
	for t in a.get("dives", []):
		out.append(_op(t, "lines", tn.call("dive", {"through": "foe", "from_boss": true, "col": "bolt"})))
	if a.has("bolts"):
		var B: Dictionary = a.bolts
		for i in int(B.n):
			out.append(_op(B.t + i * B.gap, "lines", tn.call("bolt", {"through": "foe", "from_boss": true, "col": "bolt"})))
	for t in a.get("serpents", []):
		out.append(_op(t, "shots", {"v": 11.0, "dmg": 11.0, "turn": 1.15, "col": "shade", "size": 1.4}))
	if a.has("breath"):
		out.append(_op(a.breath[1], "cone", {"r": 7.0, "a": 30.0, "delay": 0.15, "dmg": 16.0, "col": "frost"}))
	# ---- what each fight does by hand ----
	var who: String = SAME.get(id, id)
	match who + "." + atk:
		"omega.mirror":
			out.append(_op(2.4, "shots", {"around": 4, "v": 9.0, "dmg": 16.0, "hold": 1.2, "col": "white", "size": 1.6}))
			out.append(_op(3.8, "shots", {"around": 4, "v": 11.0, "dmg": 16.0, "hold": 0.9, "col": "white", "size": 1.6}))
		"azazel.roots":
			for t in cue: out.append(_z(t, "foe", tn.call("root", {"col": "blood", "lead": 0.55})))
		"azazel.hunt":
			out.append(_op(0.7, "shots", tn.call("vein", {"yaws": [-0.6, 0.0, 0.6], "col": "blood", "low": true, "life": 3.4})))
		"azazel.choke", "reaper.choke", "headmaster.choke":
			out.append(_op(0.12, "grab", {"reach": 14.0, "delay": 1.0, "drain": 5.0, "slam": 12.0, "hold": 3.2, "col": "blood"}))
		"azazel.choir":
			for i in 13:
				out.append(_z(1.1 + i * 0.42, "foe", tn.call("root", {"col": "blood", "lead": 0.5})))
				if i % 2: out.append(_z(1.1 + i * 0.42, "foe", tn.call("root", {"col": "blood", "spread": 2.6})))
		"guardian.slam":
			out.append(_z(0.2, "front", tn.call("slam", {"reach": 3.1, "delay": 1.02, "col": "rock"})))
		"guardian.twice":
			out.append(_z(0.2, "front", tn.call("slam", {"reach": 3.1, "delay": 1.02, "col": "rock"})))
			out.append(_z(1.3, "front", tn.call("slam", {"reach": 3.1, "delay": 0.78, "col": "rock"})))
			out.append(_op(2.08, "ring", {"v": 10.5, "max": 16.0, "col": "rock"}))
		"guardian.crack":
			out.append(_op(0.7, "lines", {"forward": true, "angles": [0.0], "w": 1.5, "len": 9.6, "delay": 0.42, "dmg": 19.0, "col": "rock"}))
		"guardian.fissure":
			out.append(_op(0.22, "trail", tn.call("fissure", {"n": 9, "gap": 1.7, "step": 0.07, "angles": [0.0, -0.42, 0.42], "col": "rock"})))
		"guardian.storm":
			for i in cue.size(): out.append(_z(cue[i], "foe", tn.call("bolt", {"n": 2 if i % 2 else 1, "spread": 3.4, "col": "bolt", "lead": 0.35})))
		"guardian.tide":
			out.append(_op(0.3, "sweep", tn.call("tide", {"col": "frost"})))
		"guardian.gale":
			out.append(_op(0.4, "pull", {"time": 1.3, "v": 4.6, "col": "frost"}))
			out.append(_z(1.62, "front", {"reach": 1.6, "r": 4.4, "delay": 1.02, "dmg": 24.0, "col": "rock"}))
		"guardian.wrath":
			for t in [1.1, 1.55, 2.6, 3.05, 3.5]: out.append(_z(t, "foe", tn.call("bolt", {"n": 2, "spread": 3.4, "col": "bolt", "lead": 0.35})))
			out.append(_op(1.5, "sweep", tn.call("tide", {"col": "frost"})))
		"crono.fold": out.append(_fold(0.2, 0.92, 0.5, 15.0))
		"crono.folds", "engine.folds":
			out.append_array([_fold(0.18, 0.9, 0.7, 9.0), _fold(0.66, 1.34, -0.7, 9.0), _fold(1.34, 2.06, 1.57, 15.0)])
		"engine.fold": out.append(_fold(0.2, 0.92, 0.5, 15.0))
		"crono.away":
			out.append(_op(0.24, "away"))
			out.append(_fold(0.52, 1.24, -0.5, 15.0))
		"crono.siege", "engine.siege":
			out.append_array([_fold(0.16, 0.86, 1.2, 8.0), _fold(0.54, 1.24, -1.2, 8.0), _fold(0.92, 1.62, 2.4, 8.0), _fold(1.3, 2.0, -2.4, 8.0), _fold(1.98, 2.74, 0.0, 16.0)])
		"crono.gust":
			for t in [0.62, 1.02, 1.62]: out.append(_op(t, "shots", tn.call("gust", {"col": "white", "size": 1.3})))
		"crono.flame":
			out.append(_op(0.2, "spiral", tn.call("flame", {"n": 9, "step": 0.08, "col": "gold"})))
		"crono.bind":
			out.append(_op(0.2, "grab", {"reach": 30.0, "delay": 1.0, "drain": 2.0, "slam": 10.0, "hold": 2.2, "col": "gold"}))
		"crono.carve":
			out.append(_op(0.2, "pool", {"r": 3.4, "life": 7.0, "dps": 6.0, "col": "gold"}))
		"crono.glare":
			out.append(_op(1.04, "ring", tn.call("glare", {"col": "white"})))
			out.append(_op(1.1, "dark", {"time": 1.4}))
		"crono.six":
			for i in 6: out.append(_op(0.85 + i * 0.52, "lines", tn.call("ray", {"through": "foe", "angles": [[0, 5, 1, 4, 2, 3][i] * PI / 6.0], "col": "gold"})))
			out.append(_fold(4.02, 4.76, 0.5, 17.0))
		"mamon.flick":
			for t in [0.52, 0.82]: out.append(_op(t, "shots", tn.call("toss", {"col": "blood", "size": 0.8})))
			out.append(_op(1.34, "shots", {"v": 17.0, "dmg": 14.0, "col": "blood", "size": 1.7}))
		"mamon.net":
			out.append(_op(0.46, "lines", tn.call("net", {"through": "foe", "angles": [-0.6, 0.6], "col": "blood"})))
			out.append(_op(1.14, "lines", tn.call("net", {"through": "foe", "angles": [0.0, 1.57], "col": "blood"})))
		"mamon.flame":
			out.append(_op(0.3, "lines", {"through": "foe", "from_boss": true, "w": 2.0, "delay": 0.8, "dmg": 20.0, "col": "fire"}))
		"mamon.altar":
			for i in 10: out.append(_op(0.62 + i * 0.38, "scatter", {"n": 5, "r": 1.7, "delay": 0.9, "dmg": 13.0, "col": "blood"}))
		"one.grab":
			out.append(_op(0.95, "grab", {"reach": 3.4, "delay": 0.12, "drain": 6.0, "slam": 16.0, "hold": 2.6, "col": "blood"}))
		"one.gaze":
			for t in [0.85, 1.35, 1.85]: out.append(_op(t, "lines", {"through": "foe", "from_boss": true, "w": 0.7, "delay": 0.3, "dmg": 14.0, "col": "blood"}))
		"one.sweep":
			out.append(_op(0.1, "lines", {"through": "foe", "angles": [1.57, 1.9, 1.25], "w": 1.0, "delay": 0.9, "dmg": 14.0, "col": "blood"}))
		"one.cross":
			out.append(_op(0.2, "lines", {"through": "foe", "angles": [0.78, -0.78], "w": 1.2, "delay": 0.8, "dmg": 16.0, "col": "blood"}))
		"mamonfury.roots":
			out.append(_op(0.52, "trail", tn.call("roots", {"n": 10, "gap": 1.6, "angles": [0.0, -0.45, 0.45], "col": "blood"})))
		"mamonfury.snare":
			out.append(_op(0.5, "grab", {"reach": 30.0, "delay": 0.85, "drain": 4.0, "slam": 16.0, "hold": 2.6, "col": "blood"}))
		"mamonfury.pyre":
			for t in cue.slice(1): out.append(_z(t, "foe", tn.call("pyre", {"col": "fire", "spread": 2.0, "lead": 0.25})))
		"blackring.shroud":
			out.append(_op(0.14, "vanish"))
			out.append(_op(1.08, "appear", {"behind": true}))
		"blackring.beam":
			out.append(_op(0.4, "lines", tn.call("beam", {"through": "foe", "from_boss": true, "col": "shade"})))
		"blackring.eclipse":
			out.append(_op(0.62, "dark", {"time": 4.4}))
			out.append(_op(0.7, "vanish"))
			for t in [1.2, 2.0, 2.75, 3.45]: out.append(_z(t, "behind", {"r": 1.5, "delay": 0.62, "dmg": 14.0, "col": "shade"}))
			out.append(_op(4.9, "appear", {"behind": true}))
		"reaper.rows":
			for t in cue: out.append(_op(t, "trail", tn.call("row", {"n": 13, "gap": 1.15, "col": "blood"})))
		"reaper.cage":
			out.append(_z(0.42, "foe", tn.call("cage", {"col": "blood"})))
		"reaper.chairs":
			for t in cue: out.append(_op(t, "shots", tn.call("chair", {"around": 2, "hold": 0.5, "col": "rock", "size": 1.8})))
		"reaper.feast":
			for i in 9: out.append(_op(0.95 + i * 0.52, "shots", {"yaws": [i * 0.3, i * 0.3 + PI / 2, i * 0.3 + PI, i * 0.3 + PI * 1.5], "v": 8.0, "dmg": 11.0, "col": "blood", "life": 2.4, "world": true}))
		"shade.combo": out.append(_op(1.7, "echo", tn.call("echo")))
		"shade.lunge": out.append(_op(0.96, "echo", tn.call("echo")))
		"shade.flurry": out.append(_op(2.14, "echo", tn.call("echo")))
		"shade.sink":
			out.append(_op(0.16, "vanish"))
			out.append(_op(1.22, "appear", {"behind": true}))
			out.append(_op(1.66, "echo", tn.call("echo")))
		"shade.night":
			out.append(_op(0.62, "dark", {"time": 4.2}))
		"x09.hurl":
			out.append(_op(1.04, "shots", tn.call("rock", {"col": "rock", "size": 2.4})))
		"x09.roar", "claw.roar":
			out.append(_op(a.cues[0][0], "ring", {"v": 10.0, "max": 13.0, "dmg": 11.0, "col": "blood"}))
		"x09.charge":
			out.append(_op(0.04, "charge", tn.call("ram", {"times": 1})))
		"x09.hunt":
			out.append(_op(0.04, "charge", tn.call("ram", {"times": 3})))
		"claw.clutch":
			out.append(_op(0.26, "grab", {"reach": 6.0, "delay": 0.7, "drain": 5.0, "slam": 12.0, "hold": 2.4, "col": "blood"}))
		"depths.grasp":
			out.append(_op(0.05, "grab", {"reach": 7.0, "delay": 1.0, "drain": 4.0, "slam": 12.0, "hold": 3.6, "col": "shade"}))
		"headmaster.spikes":
			for i in cue.size():
				out.append(_z(cue[i], "foe", tn.call("spike", {"col": "blood", "lead": 0.55})))
				if i % 2: out.append(_z(cue[i], "foe", tn.call("spike", {"col": "blood", "spread": 2.6})))
		"headmaster.pyre":
			out.append(_op(0.72, "shots", tn.call("pyre", {"yaws": [-0.7, 0.7], "col": "fire", "size": 1.8, "life": 3.4})))
		"headmaster.hurl":
			out.append(_z(0.2, "foe", tn.call("hurl", {"col": "rock"})))
		"headmaster.deluge":
			for t in cue:
				out.append(_z(t, "foe", tn.call("deluge", {"col": "blood", "spread": 1.0, "lead": 0.9})))
				out.append(_z(t, "foe", tn.call("deluge", {"col": "blood", "spread": 6.0})))
		"engine.cogs":
			for t in cue: out.append(_op(t, "shots", tn.call("cog", {"col": "gold", "size": 1.5})))
		"engine.grind":
			out.append(_op(0.2, "lines", tn.call("grind", {"through": "foe", "from_boss": true, "col": "gold"})))
		"engine.rain":
			for t in cue: out.append(_z(t, "foe", tn.call("rain", {"col": "gold", "spread": 3.0})))
		"bruce.knives":
			for t in cue: out.append(_op(t, "shots", tn.call("knife", {"col": "white", "size": 0.6})))
		"bruce.spread":
			for t in cue: out.append(_op(t, "shots", tn.call("knife", {"yaws": [-0.5, -0.25, 0.0, 0.25, 0.5], "col": "white", "size": 0.6})))
		"bruce.smoke", "bruce.twice":
			for i in cue.size(): out.append(_op(cue[i], "appear" if i % 2 else "vanish", {"behind": true}))
			out.append(_op(cue[-1] + 0.4, "appear", {"behind": true}))
		"bruce.signal":
			out.append(_op(0.16, "lines", tn.call("volley", {"through": "foe", "angles": [0.0, 1.05, -1.05], "col": "fire"})))
		"agouro.feathers":
			for t in cue: out.append(_op(t, "shots", {"yaws": [-0.4, -0.2, 0.0, 0.2, 0.4], "v": 13.0, "dmg": float(T.get("quill", 9)), "col": "shade", "size": 0.6}))
		"agouro.flock":
			for i in cue.size(): out.append(_op(cue[i], "lines", tn.call("lane", {"through": "foe", "angles": [i * 1.1], "col": "shade"})))
		"agouro.storm":
			for i in cue.size(): out.append(_op(cue[i], "lines", tn.call("lane", {"through": "foe", "angles": [i * 2.4, i * 2.4 + 1.57], "col": "shade"})))
		"alkor.bolts":
			for t in cue.slice(1): out.append(_op(t, "shots", tn.call("bolt", {"col": "bolt"})))
		"alkor.stars":
			out.append(_op(0.56, "shots", tn.call("star", {"yaws": [0.0], "col": "gold"})))
			out.append(_op(0.92, "shots", tn.call("star", {"yaws": [-0.35, 0.0, 0.35], "col": "gold"})))
		"alkor.moons":
			out.append(_op(0.72, "shots", {"yaws": [-0.9, 0.9], "v": 11.0, "dmg": 13.0, "col": "white", "size": 2.0, "back": true, "life": 2.6}))
		"alkor.sigils":
			for i in 4: out.append(_z(0.9 + i * 0.12, "foe", tn.call("sigil", {"col": "shade", "lead": 0.1 + i * 0.22, "spread": 0.6 * i})))
		"alkor.drink":
			out.append(_op(3.4, "heal", {"part": 0.04}))
		"trent.arrows":
			out.append(_op(0.3, "shots", {"yaws": [-0.45, -0.15, 0.15, 0.45], "v": 18.0, "dmg": 11.0, "col": "frost", "size": 0.7}))
		"trent.rain":
			for t in cue: out.append(_z(t, "foe", tn.call("rain", {"col": "frost", "n": 3, "spread": 3.0})))
		"trent.hail":
			out.append(_op(0.55, "shots", {"yaws": [0.0, 0.9, 1.8, 2.7, 3.6, 4.5, 5.4], "v": 15.0, "dmg": 11.0, "col": "frost", "world": true}))
		"trickster.yank":
			out.append(_op(0.3, "pull", {"time": 0.55, "v": 7.0, "col": "gold"}))
		"wendigo.pierce":
			out.append(_z(0.9, "front", {"reach": 2.6, "r": 1.8, "delay": 0.35, "dmg": 18.0, "col": "frost"}))
		"wendigo.howl":
			out.append(_op(0.5, "ring", {"v": 9.0, "max": 14.0, "dmg": 10.0, "col": "frost"}))
		"frogman.zap":
			for t in cue: out.append(_z(t, "foe", {"r": 1.5, "delay": 0.8, "dmg": 13.0, "col": "bolt", "lead": 0.3}))
		"frogman.pounce":
			out.append(_z(0.4, "foe", {"r": 2.6, "delay": 0.74, "dmg": 16.0, "col": "green"}))
		"primordial.breath":
			out.append(_op(0.92, "cone", {"r": 9.5, "a": 22.0, "delay": 0.5, "dmg": 16.0, "col": "frost"}))
		"primordial.troop", "primordial.herd":
			for i in 3: out.append(_op(0.5 + i * 0.4, "sweep" if atk == "herd" and i == 0 else "shots", {"around": 2, "hold": 0.6, "v": 12.0, "delay": 1.0, "dmg": 12.0, "col": "frost", "size": 1.8}))
		"colray.gale":
			out.append(_op(0.76, "shots", {"v": 14.0, "dmg": 10.0, "col": "white", "size": 1.8}))
		"colray.cyclone":
			out.append(_op(0.5, "pull", {"time": 0.5, "v": 5.0, "col": "white"}))
			out.append(_op(1.02, "ring", {"v": 9.0, "max": 6.0, "dmg": 12.0, "col": "white"}))
		"colazrael.skyfall":
			for t in cue: out.append(_z(t, "foe", {"r": 1.6, "delay": 0.75, "dmg": 14.0, "col": "shade", "lead": 0.3}))
		"colazrael.current":
			out.append(_op(0.72, "sweep", {"v": 11.0, "delay": 0.9, "dmg": 14.0, "col": "shade"}))
		"gadreel.ray":
			out.append(_op(0.3, "lines", tn.call("ray", {"through": "foe", "from_boss": true, "angles": [-0.34, 0.0, 0.34], "col": "gold"})))
		"gadreel.roots":
			for t in cue: out.append(_z(t, "foe", tn.call("spike", {"col": "blood", "lead": 0.6})))
		"gadreel.lash":
			for t in cue: out.append(_op(t, "cone", {"r": 6.5, "a": 80.0, "delay": 0.55, "dmg": 15.0, "col": "blood"}))
		"gadreel.snare":
			out.append(_op(0.2, "grab", {"reach": 30.0, "delay": 0.95, "drain": 4.0, "slam": 14.0, "hold": 2.6, "col": "blood"}))
		"gadreel.cage":
			out.append(_op(0.5, "circle", {"n": 9, "around": 3.0, "r": 1.1, "delay": 1.0, "dmg": 13.0, "col": "gold"}))
			out.append(_z(1.2, "foe", {"r": 2.3, "delay": 1.0, "dmg": 15.0, "col": "gold", "lead": 0.0}))
		"marksman.shot":
			out.append(_op(0.3, "lines", {"through": "foe", "from_boss": true, "w": 0.5, "delay": 0.9, "dmg": 20.0, "col": "gold"}))
		"marksman.volley":
			for t in cue: out.append(_op(t, "lines", {"through": "foe", "from_boss": true, "w": 0.5, "delay": 0.55, "dmg": 13.0, "col": "gold"}))
		"marksman.shades":
			for t in [0.4, 0.8, 1.2]: out.append(_z(t, "foe", tn.call("rift", {"col": "shade", "lead": 0.25})))
		"hooded.still":
			for t in cue: out.append(_op(t, "scatter", tn.call("still", {"n": 4, "near": true, "col": "shade"})))
		"hooded.many":
			out.append(_op(0.52, "ring", {"v": 12.0, "max": 5.0, "dmg": 15.0, "delay": 0.5, "col": "shade"}))
		"hooded.slits":
			out.append(_op(0.3, "lines", {"through": "foe", "angles": [0.0, 1.05, -1.05], "w": 0.8, "delay": 1.0, "dmg": 13.0, "col": "blood"}))
		"eclipse.crush":
			out.append(_z(1.24, "front", {"reach": 3.0, "r": 3.0, "delay": 0.4, "dmg": 18.0, "col": "frost"}))
		"eclipse.quake":
			out.append(_op(1.22, "ring", {"v": 10.0, "max": 14.0, "dmg": 12.0, "col": "frost"}))
		"eclipse.breath":
			out.append(_op(0.34, "cone", tn.call("breath", {"r": 9.5, "a": 24.0, "delay": 0.55, "col": "frost"})))
		"eclipse.drive":
			out.append(_op(2.28, "lines", {"through": "foe", "from_boss": true, "w": 2.3, "delay": 0.45, "dmg": 16.0, "col": "frost"}))
		"eclipse.charge":
			out.append(_op(0.04, "charge", tn.call("run", {"times": 1})))
		"camp.plant":
			out.append(_z(0.74, "front", {"reach": 2.2, "r": 2.4, "delay": 0.4, "dmg": 14.0, "col": "rock"}))
		"cronos.rewind":
			out.append(_op(0.35, "heal", {"part": 0.03}))
		"cronos.dial":
			out.append(_op(1.0, "beams", {"n": 2, "time": 4.5, "speed": [0.82, -0.52], "len": [15.0, 9.5]}))
		"redgiant.cleave":
			out.append(_op(1.2, "ring", {"v": 11.0, "max": 15.0, "dmg": 12.0, "col": "blood"}))
	return out

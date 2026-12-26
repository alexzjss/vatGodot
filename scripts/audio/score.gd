extends RefCounted

const Synth := preload("res://scripts/audio/synth.gd")
const TUNES := {
	"hero": [[12, null, null, 14, 15, null, 19, null], [20, null, 19, null, 16, null, 12, null]],
	"clock": [[19, 19, null, 15, 19, null, 22, null], [24, null, 22, 19, 15, null, 12, null]],
	"chant": [[12, null, 13, null, 12, null, null, null], [15, null, 13, 12, 8, null, null, null]],
	"fanfare": [[12, 12, 19, null, 17, 19, 24, null], [22, null, 19, null, 17, 19, 15, null]],
	"snake": [[12, 13, 16, 13, 12, null, 8, null], [7, 8, 12, null, 13, null, 12, null]],
	"proud": [[24, null, null, 23, 24, null, 19, null], [20, null, 19, 17, 19, null, null, null]],
	"lull": [[24, null, 19, null, 22, null, 19, null], [20, null, null, 19, 15, null, null, null]],
	"devil": [[18, null, null, null, 19, null, 18, null], [12, null, 18, null, 13, null, null, null]],
}
const OST := [0, 0, 12, 0, "x", 0, 12, 0, 7, 0, 12, 0, "x", 0, 7, 0]
const BASE := {"bpm": [140, 148, 156], "roots": [48, 44, 51, 46, 48, 44, 41, 43], "thirds": [3, 4, 4, 4, 3, 4, 3, 4]}
const ALIASES := {"sick_thomas": "sick_mikhail", "sick_shinkai": "sick_mikhail", "mamonfury": "mamon", "blackring": "shade", "headmaster": "azazel", "engine": "cronos"}
const THEMES := {
	"akademia": {"bpm": [132, 142, 152], "roots": [46, 45, 41, 43, 46, 48, 41, 45], "thirds": [3, 4, 4, 3, 3, 4, 4, 4], "drums": "clock", "lead": "flute", "tune": "chant", "chant": 1},
	"procession": {"bpm": [112, 124, 136], "roots": [50, 43, 46, 45, 50, 53, 48, 45], "thirds": [3, 3, 4, 4, 3, 4, 4, 4], "drums": "march", "tune": "fanfare", "pad": "low"},
	"marksman": {"bpm": [138, 150, 162], "roots": [45, 41, 46, 44, 45, 50, 43, 44], "thirds": [3, 4, 4, 4, 3, 3, 4, 4], "drums": "clock", "lead": "harp", "tune": "devil"},
	"cronos": {"bpm": [138, 146, 156], "roots": [50, 46, 43, 45, 50, 46, 41, 45], "thirds": [3, 4, 3, 4, 3, 4, 4, 4], "drums": "clock", "tune": "clock", "toll": 1},
	"crono": {"bpm": [150, 158, 168], "roots": [52, 48, 45, 47, 52, 48, 50, 47], "thirds": [3, 4, 3, 4, 3, 4, 4, 4], "drums": "clock", "lead": "harp", "tune": "clock", "arp": 1},
	"omega": {"bpm": [140, 150, 160], "roots": [48, 44, 41, 43, 48, 51, 44, 43], "thirds": [3, 4, 3, 4, 3, 4, 4, 4]},
	"ritual": {"bpm": [126, 138, 152], "roots": [45, 46, 45, 43, 45, 46, 48, 46], "thirds": [3, 4, 3, 3, 3, 4, 4, 4], "drums": "tribal", "lead": "flute", "tune": "snake", "chant": 1},
	"trovao": {"bpm": [148, 158, 170], "roots": [52, 48, 55, 50, 52, 48, 45, 47], "thirds": [3, 4, 4, 4, 3, 4, 3, 4], "drums": "gallop", "tune": "fanfare", "crash": 2},
	"castle": {"bpm": [116, 126, 136], "roots": [45, 41, 46, 40, 45, 41, 38, 40], "thirds": [3, 4, 4, 4, 3, 4, 3, 4], "drums": "march", "lead": "organ", "tune": "proud", "pad": "low"},
	"muster": {"bpm": [124, 132, 140], "roots": [45, 48, 41, 43, 45, 48, 50, 40], "thirds": [3, 3, 4, 4, 3, 3, 3, 4], "drums": "march", "lead": "organ", "tune": "proud", "pad": "low"},
	"agouro": {"bpm": [134, 150, 160], "roots": [40, 40, 43, 42, 40, 47, 45, 42], "thirds": [3, 3, 4, 4, 3, 3, 4, 4], "drums": "march", "lead": "organ", "tune": "devil", "pad": "low"},
	"alkor": {"bpm": [126, 138, 150], "roots": [45, 44, 41, 40, 45, 48, 46, 40], "thirds": [3, 4, 4, 4, 3, 4, 4, 4], "drums": "march", "lead": "organ", "tune": "devil", "pad": "low"},
	"bruce": {"bpm": [138, 150, 158], "roots": [38, 46, 41, 45, 38, 46, 43, 45], "thirds": [3, 4, 4, 4, 3, 4, 3, 4], "drums": "march", "lead": "organ", "tune": "proud", "pad": "low"},
	"claw": {"bpm": [128, 142, 150], "roots": [45, 46, 45, 41, 45, 46, 48, 40], "thirds": [3, 4, 3, 4, 3, 4, 3, 4], "drums": "tribal", "lead": "organ", "tune": "devil", "pad": "low"},
	"dummy": {"bpm": [96, 96, 96], "roots": [48, 53, 45, 55, 48, 53, 50, 55], "thirds": [4, 4, 3, 4, 4, 4, 3, 4], "lead": "harp", "calm": 1},
	"guardian": {"bpm": [112, 122, 134], "roots": [46, 42, 44, 41, 46, 42, 39, 41], "thirds": [3, 4, 4, 4, 3, 4, 3, 4], "drums": "heavy", "tune": "chant", "pad": "low"},
	"mamon": {"bpm": [132, 140, 150], "roots": [50, 46, 43, 45, 50, 53, 46, 45], "thirds": [3, 4, 3, 4, 3, 4, 4, 4], "lead": "organ", "tune": "proud", "arp": 1},
	"eclipse": {"bpm": [108, 112, 120], "roots": [43, 39, 41, 38, 43, 46, 41, 38], "thirds": [3, 4, 4, 4, 3, 4, 3, 4], "drums": "heavy", "tune": "chant", "pad": "low"},
	"camp": {"bpm": [124, 132, 140], "roots": [43, 46, 41, 48, 43, 39, 46, 38], "thirds": [3, 4, 4, 3, 3, 4, 4, 4], "drums": "march", "tune": "fanfare", "pad": "low"},
	"hooded": {"bpm": [116, 128, 144], "roots": [38, 41, 37, 45, 38, 34, 36, 37], "thirds": [3, 3, 4, 3, 3, 4, 3, 4], "drums": "clock", "tune": "chant"},
	"square": {"bpm": [120, 132, 144], "roots": [48, 53, 43, 48, 45, 53, 50, 43], "thirds": [3, 3, 4, 3, 4, 3, 4, 4], "drums": "march", "tune": "fanfare", "pad": "low"},
	"one": {"bpm": [144, 154, 164], "roots": [48, 55, 57, 53, 48, 55, 53, 55], "thirds": [4, 4, 3, 4, 4, 4, 4, 4], "drums": "march", "tune": "fanfare", "dark": [48, 49, 48, 46, 48, 49, 51, 49], "crash": 2},
	"trent": {"bpm": [138, 148, 160], "roots": [48, 48, 44, 46, 48, 51, 44, 43], "thirds": [3, 3, 4, 4, 3, 4, 4, 4], "drums": "march", "tune": "proud", "pad": "low", "toll": 1},
	"wyrm": {"bpm": [150, 160, 172], "roots": [50, 46, 53, 48, 50, 46, 43, 45], "thirds": [3, 4, 4, 4, 3, 4, 3, 4], "drums": "gallop", "tune": "fanfare", "crash": 2},
	"fallen": {"bpm": [134, 146, 160], "roots": [48, 44, 41, 43, 48, 49, 44, 43], "thirds": [3, 4, 3, 4, 3, 4, 4, 4], "drums": "heavy", "lead": "organ", "tune": "proud", "dark": [48, 49, 48, 44, 48, 49, 51, 43], "crash": 2},
	"kansas": {"bpm": [76, 84, 92], "roots": [45, 45, 46, 45, 45, 45, 44, 45], "thirds": [3, 3, 4, 3, 3, 3, 3, 3], "drums": "heart", "lead": "box", "tune": "lull", "calm": 1},
	"reaper": {"bpm": [92, 108, 132], "roots": [45, 46, 45, 51, 45, 46, 44, 45], "thirds": [3, 4, 3, 3, 3, 4, 3, 3], "drums": "heart", "lead": "box", "tune": "lull"},
	"azazel": {"bpm": [120, 132, 148], "roots": [43, 49, 43, 44, 43, 49, 51, 44], "thirds": [3, 3, 3, 4, 3, 3, 3, 4], "drums": "heavy", "lead": "organ", "tune": "devil", "chant": 1},
	"shade": {"bpm": [134, 146, 158], "roots": [47, 48, 47, 45, 47, 48, 50, 48], "thirds": [3, 4, 3, 3, 3, 4, 4, 4], "drums": "tribal", "lead": "flute", "tune": "devil", "echo": 1},
	"wild": {"bpm": [72, 72, 72], "roots": [45, 48, 41, 43, 45, 50, 48, 40], "thirds": [3, 4, 4, 4, 3, 3, 4, 3], "drums": "heart", "lead": "flute", "tune": "lull", "calm": 1},
	"wildfight": {"bpm": [124, 132, 144], "roots": [45, 41, 43, 40, 45, 48, 43, 44], "thirds": [3, 4, 4, 3, 3, 4, 4, 4], "drums": "tribal", "tune": "proud"},
	"wildhollow": {"bpm": [84, 84, 84], "roots": [42, 43, 42, 45, 42, 49, 48, 43], "thirds": [3, 4, 3, 3, 3, 3, 4, 4], "drums": "heart", "lead": "organ", "tune": "chant", "calm": 1, "chant": 1},
	"sata": {"bpm": [138, 150, 164], "roots": [42, 43, 45, 43, 42, 49, 48, 43], "thirds": [3, 4, 3, 4, 3, 3, 4, 4], "drums": "tribal", "lead": "flute", "tune": "devil", "chant": 1},
	"mamonwild": {"bpm": [134, 146, 160], "roots": [40, 41, 40, 46, 40, 43, 41, 47], "thirds": [3, 4, 3, 3, 3, 4, 4, 4], "drums": "heavy", "lead": "organ", "tune": "devil", "chant": 1},
	"hunts": {"bpm": [80, 80, 80], "roots": [45, 53, 48, 43, 45, 53, 50, 52], "thirds": [3, 4, 4, 4, 3, 4, 3, 4], "drums": "heart", "lead": "harp", "tune": "lull", "calm": 1},
	"wendigo": {"bpm": [128, 138, 150], "roots": [43, 44, 43, 41, 43, 44, 46, 44], "thirds": [3, 4, 3, 3, 3, 4, 4, 4], "drums": "tribal", "lead": "flute", "tune": "devil", "chant": 1},
	"serpent": {"bpm": [120, 132, 146], "roots": [45, 46, 50, 48, 45, 46, 43, 44], "thirds": [3, 4, 3, 4, 3, 4, 4, 4], "drums": "tribal", "lead": "harp", "tune": "snake", "arp": 1},
	"thunder": {"bpm": [140, 150, 162], "roots": [50, 46, 53, 48, 50, 46, 43, 45], "thirds": [3, 4, 4, 4, 3, 4, 3, 4], "drums": "gallop", "tune": "proud", "crash": 2},
	"frogman": {"bpm": [126, 138, 150], "roots": [41, 42, 41, 46, 41, 42, 39, 40], "thirds": [3, 4, 3, 3, 3, 4, 4, 4], "drums": "heavy", "tune": "snake", "pad": "low"},
	"piasa": {"bpm": [142, 152, 164], "roots": [47, 43, 50, 45, 47, 43, 40, 42], "thirds": [3, 4, 4, 4, 3, 4, 3, 4], "drums": "gallop", "tune": "fanfare", "crash": 2},
	"primordial": {"bpm": [116, 128, 142], "roots": [40, 41, 40, 38, 40, 41, 43, 41], "thirds": [3, 4, 3, 3, 3, 4, 4, 4], "drums": "march", "tune": "chant", "pad": "low", "toll": 1},
	"raven": {"bpm": [146, 156, 170], "roots": [46, 47, 46, 42, 46, 47, 49, 47], "thirds": [3, 4, 3, 4, 3, 4, 4, 4], "drums": "heavy", "lead": "organ", "tune": "devil", "crash": 2},
	"cell": {"bpm": [92, 108, 108], "roots": [45, 45, 44, 45, 43, 43, 44, 45], "thirds": [3, 3, 3, 3, 3, 4, 3, 3], "drums": "heart", "lead": "box", "tune": "lull"},
	"sick_mikhail": {"bpm": [128, 140, 140], "roots": [45, 45, 44, 45, 43, 43, 44, 45], "thirds": [3, 3, 3, 3, 3, 4, 3, 3], "drums": "tribal", "lead": "flute", "tune": "lull"},
}


static func theme(id: String) -> Dictionary:
	return THEMES.get(ALIASES.get(id, id), BASE)


static func bpm(level: int, id: String) -> int:
	return 72 if level < 1 or level > 3 else int(theme(id).bpm[level - 1])


static func _lead(a: Synth, kind: String, m: int, d: float, v: float, at: float) -> void:
	match kind:
		"choir": a.choir(m, d, v * 0.6, at)
		"flute": a.flute(m, d, v, at)
		"organ": a.organ(m, d, v, at)
		"bell": a.bell_note(m, d, v, at)
		"box": a.bell_note(m + 12, 0.3, v * 0.8, at)
		"harp":
			a.pluck(m, v * 4, {"at": at, "bright": 0.8, "dur": 1.2, "wet": 0.4})
			a.pluck(m + 12, v * 2, {"at": at + 0.03, "bright": 0.6, "dur": 0.8, "wet": 0.4})
		_: a.brass(m, d, v, at)


static func _drums(a: Synth, kind: String, at: float, st: int, level: int) -> void:
	match kind:
		"epic":
			if st == 0: a.taiko(at, 0.85, 70)
			if st == 10 or (level > 1 and st in [6, 14]) or (level == 3 and st % 4 == 2): a.taiko(at, 0.45, 92)
			if st in [4, 12]: a.snare(at, 0.14 if level == 1 else 0.26)
		"gallop":
			if st % 4 == 0: a.taiko(at, 0.5 if st % 8 != 0 else 0.8, 78)
			if st % 4 in [2, 3]: a.taiko(at, 0.2 if level == 1 else 0.32, 130)
			if level > 1 and st in [4, 12]: a.snare(at, 0.24)
		"march":
			if st in [0, 8]: a.taiko(at, 0.7, 66)
			if st in [0, 4, 6, 8, 12, 14, 15]: a.snare(at, 0.1 if st % 4 != 0 else 0.22)
			if level > 1 and st % 2 != 0: a.snare(at, 0.05)
			if level == 3 and st == 10: a.taiko(at, 0.5, 90)
		"clock":
			if st % (1 if level == 3 else 2) == 0: a.tick(at, 0.09 if st % 4 == 0 else 0.045, 2100 if st % 4 < 2 else 1500)
			if st == 0 or (level > 1 and st == 8): a.taiko(at, 0.75, 72)
			if level > 1 and st in [6, 11, 14]: a.taiko(at, 0.35, 110)
		"heavy":
			if st == 0: a.taiko(at, 1, 55)
			if st == 8: a.anvil(at, 0.07 if level == 1 else 0.12)
			if level > 1 and st in [3, 11]: a.taiko(at, 0.55, 70)
			if level == 3 and st % 4 == 2: a.taiko(at, 0.35, 100)
		"tribal":
			if st in [0, 3, 8, 11]: a.taiko(at, 0.4 if st % 8 != 0 else 0.75, 80)
			if st in [6, 14] or (level > 1 and st in [2, 5, 10, 13]): a.taiko(at, 0.24, 160)
			if level == 3 and st % 2 != 0: a.tick(at, 0.04, 900)
		"heart":
			if st in [0, 3]: a.tone(72, 38, 0.3, 0.4 if st != 0 else 0.65, "sine", {"at": at})
			if level > 1 and st in [8, 11]: a.tone(72, 38, 0.3, 0.35, "sine", {"at": at})
			if level == 3 and st % 2 == 0: a.tick(at, 0.03, 700)


static func seq(a: Synth, n: int, at: float, level: int, s: float, id: String) -> void:
	if level < 0:
		return
	var bar := n >> 4
	var st := n % 16
	var i := bar % 8
	var t := BASE if level in [0, 4] else theme(id)
	var r: int = t.get("dark", t.roots)[i] if level == 3 else t.roots[i]
	var th: int = t.thirds[i]
	if level in [0, 4]:
		if st == 0:
			for k: int in [0, 7, 12 + th]:
				a.choir(r + 12 + k, s * 15, 0.045 if level == 4 else 0.032, at)
			a.voice(Synth.hz(r - 12), s * 15, 0.09, {"at": at, "type": "triangle", "att": 0.6})
		if st % 4 == 0:
			a.pluck(r + 24 + [0, 7, 12, th + 12][st >> 2], 0.14, {"at": at, "bright": 0.3, "dur": 2.2, "wet": 0.6})
		if level == 4 and st % 8 == 0:
			a.brass(r + 24 + (7 if st != 0 else 12), s * 7, 0.07, at)
			a.taiko(at, 0.6, 65)
		return
	_drums(a, t.get("drums", "epic"), at, st, level)
	var calm := bool(t.get("calm", false))
	if calm:
		if st == 0:
			a.voice(Synth.hz(r - 12), s * 15, 0.08, {"at": at, "type": "triangle", "att": 0.8, "rel": 0.8})
			if i % 2 == 0 or level > 1:
				a.choir(r + 12 + (6 if level > 1 else 0), s * 14, 0.016, at)
		if level > 1 and st % 4 == 2:
			a.pluck(r + 24 + [0, th, 7, th][st >> 2], 0.1, {"at": at, "bright": 0.3, "dur": 1.6, "wet": 0.6})
	else:
		var offset: Variant = t.get("ost", OST)[st]
		var k := th if offset is String else int(offset)
		if level > 1 or st % 2 == 0:
			a.voice(Synth.hz(r + 12 + k), s * 0.7, 0.075 if st % 4 == 0 else 0.048, {"at": at, "lp": 2600, "att": 0.012, "rel": 0.05, "detune": [-10, 10], "wet": 0.15})
		if st == 0:
			a.voice(Synth.hz(r - 12), s * 14, 0.12, {"at": at, "lp": 260, "att": 0.05})
		if bar % 4 == 3 and st > 7:
			a.snare(at, 0.05 + (st - 8) * 0.03)
		if st == 0:
			for c: int in [0, th, 7]:
				if t.get("pad", "choir") == "low":
					a.brass(r + 12 + c, s * 12, 0.022 if level == 1 else 0.032, at)
				else:
					a.choir(r + 24 + c, s * 14, 0.022 if level == 1 else 0.034, at)
	if t.get("toll", false) and st == 0 and bar % 2 == 0:
		a.bell_note(r + 12, 2, 0.12, at)
	if t.get("arp", false) and (level > 1 or i > 3) and st % 2 == 1:
		a.pluck(r + 24 + [0, th, 7, 12][(st >> 1) % 4], 0.09, {"at": at, "bright": 0.9, "dur": 0.5})
	if t.get("chant", false) and (st == 8 or (level == 3 and st == 12)):
		a.choir(r + (12 if st == 8 else 13), s * 3, 0.05, at)
	var note: Variant = null if st % 2 != 0 else TUNES[t.get("tune", "hero")][bar % 2][st >> 1]
	if note != null and (level > 1 or i > 3 or calm):
		var lead: String = t.get("lead", "brass")
		var m := r + 12 + int(note)
		var d := s * 3.5
		_lead(a, lead, m, d, 0.085, at)
		if level == 3 and not calm: _lead(a, lead, m + 12, d, 0.045, at)
		if t.get("echo", false): _lead(a, lead, m, d, 0.03, at + s * 3)
	if st == 0 and bar % (int(t.crash) * 2 if t.has("crash") else 4) == 0 and not calm:
		a.noise(1.6, 0.18, 6000, 3000, {"at": at, "type": "highpass", "wet": 0.6})

class_name Kit
extends RefCounted
# O que um herói carrega para a luta e o que isso muda: a arma (números e modelo), as habilidades nos
# três espaços, a ferramenta, os bônus, a árvore e os atributos. hero.gd chama por aqui.

var hero: Hero
var id := ""
var weapon := {}
var weapon_id := ""
var ult := ""
var cur := {}            # the skill or tool being acted out
var key := ""
var hit_i := 0
var ev_i := 0
var charged := 0.0
var free := false        # cancelled into: the move starts at once
var cools := {}
var buffs := {}
var seeds := 0
var sick := 0
var sick_t := 0.0
var stored := 0
var absorbing := 0.0
var spent := {}          # once per fight
var stood := false
var slips := 0
var dashed := false      # one air dash per juggle
var bounced := false
var answered := false
var forms: Awaken
var tools: Tools
var extra := 0           # cortes a mais de Azrael
var rolls := 0           # suplex encadeado
var holding := false     # o inimigo está nos braços dele
var dropped := false
var misses := 0          # Alice: um em cada dois

func _init(h: Hero) -> void:
	hero = h
	id = h.id
	weapon_id = Progress.equipped(id, "weapon")
	weapon = Catalog.WEAPONS[weapon_id]
	ult = Progress.equipped(id, "ult")
	_numbers()
	Outfit.wear(h.fig, id, Progress.equipped(id, "outfit"))
	_model()
	for a: String in accs():
		if a in ["rifle", "picareta"]:
			h.clips = Style.put(h.fig, h.clips, id + "_" + a)
	forms = Awaken.new(self)
	tools = Tools.new(self)
	h.max_hp = 100.0 * (1.0 + 0.07 * Progress.attr(id, "vigor") + 0.06 * Progress.data().relics.size() + (0.14 if knows("grit") else 0.0))
	h.hp = h.max_hp
	h.energy = 40.0

func knows(node: String) -> bool:
	return Progress.knows(id, node)

func on(b: String) -> bool:
	return buffs.get(b, 0.0) > 0.0

# ---- arma ----
func _numbers() -> void:
	var base: Dictionary = Catalog.WEAPONS[Catalog.START[id].weapon]
	if weapon_id == Catalog.START[id].weapon:
		return
	var S: Dictionary = hero.stats.duplicate(true)
	S.light = weapon.light.map(func(v): return float(v))
	S.heavy = [float(weapon.heavy), 0.4, 0.62]
	hero.stats = S

func _model() -> void:
	if weapon_id == Catalog.START[id].weapon or hero.pivot == null:
		return
	# the weapon's own way of fighting, with its own timing
	hero.clips = Style.put(hero.fig, hero.clips, id + "_" + weapon_id)
	var S := Style.data(id + "_" + weapon_id)
	if not S.is_empty():
		hero.stats.hits = S.hits
		hero.stats.cancel = S.cancel
		hero.stats.heavy = [float(weapon.heavy), float(S.heavy[1]), float(S.heavy[2])]
	if weapon.mesh == "":
		return
	for mi: MeshInstance3D in hero.fig.find_children("sheath*", "MeshInstance3D", true, false):
		mi.visible = false
	var held := weapon_mesh()
	if held == null:
		return
	if weapon.mesh == "bare":
		held.visible = false
		return
	put_model(held, weapon.mesh)

func weapon_mesh() -> MeshInstance3D:
	if hero.pivot == null:
		return null
	var found := hero.pivot.find_children("*", "MeshInstance3D", true, false)
	return found[0] if not found.is_empty() else null

## the material of a weapon built from vertex colours, with its ink line
func steel() -> ShaderMaterial:
	var mat: ShaderMaterial = weapon_mesh().get_surface_override_material(0).duplicate()
	mat.set_shader_parameter("use_map", false)
	var line: ShaderMaterial = mat.next_pass.duplicate()
	line.set_shader_parameter("smooth_from_uv", true)
	line.set_shader_parameter("width", 0.0035)
	mat.next_pass = line
	return mat

## a model of assets/weapons in place of what is in his hand
func put_model(mi: MeshInstance3D, model: String) -> void:
	var scene: Node = load("res://assets/weapons/%s.glb" % model).instantiate()
	var src: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var mat := steel()
	mi.mesh = src.mesh
	mi.set_surface_override_material(0, mat)
	scene.free()

func trail_color() -> Color:
	if on("indra"):
		return Color(0.55, 0.75, 1.0)
	if forms.on():
		return forms.form.color
	return weapon.get("color", hero.color)

# ---- números ----
func power() -> float:
	var m := (1.0 + 0.04 * Progress.attr(id, "power")) * (1.0 + 0.08 * Progress.plus(weapon_id))
	if forms.on():
		m *= float(Catalog.AWAKE.dmg)
	if knows("might"):
		m *= 1.1
	if on("indra"):
		m *= 1.25
	if on("incons"):
		m *= 1.3
	if on("dandelion"):
		m *= 1.2
	if on("clareza") and hero.game.boss.st == "attack":
		m *= 1.35
	if knows("frenzy"):
		m *= 1.0 + minf(0.3, hero.game.combo * 0.01)
	if knows("bond") and not hero.driven:
		m *= 1.4
	return minf(m, 2.6)

func haste() -> float:
	var base: Dictionary = Catalog.WEAPONS[Catalog.START[id].weapon]
	var m: float = float(weapon.rate) / float(base.rate) * (1.0 + 0.012 * Progress.attr(id, "agility"))
	if on("manto"):
		m *= 1.12
	if on("dandelion"):
		m *= 1.15
	if forms.on():
		m *= float(Catalog.AWAKE.rate)
	return minf(m, 1.55)

func run() -> float:
	return (1.2 if forms.is_("prateada") else 1.0) * (1.3 if on("manto") else 1.0) * (1.15 if on("dandelion") else 1.0) * (1.0 + 0.012 * Progress.attr(id, "agility"))

## how far his blows reach, over his own weapon's
func reach() -> float:
	var base: Dictionary = Catalog.WEAPONS[Catalog.START[id].weapon]
	return float(weapon.range) / float(base.range) + (0.13 if on("indra") else 0.0)

## a blow of his before it lands
func damage(dmg: float) -> float:
	return dmg * power() * hero.game.field.vuln()

func parry_window() -> float:
	return 0.24 * (1.35 if "escudo" in accs() else 1.0) * (1.5 if on("clareza") else 1.0)

func dodge_safe() -> float:
	return 0.32 * maxf(1.45 if on("cintila") else 1.0, 1.6 if forms.is_("prateada") else 1.0)

## true while nothing can reach him because of what he is doing
func guards() -> bool:
	if hero.st != "skill":
		return false
	if cur.is_empty():
		return true
	var w: Array = cur.get("inv", [0.0, 0.0])
	return hero.t >= w[0] and hero.t <= w[1]

func taken() -> float:
	var m: float = hero.game.field.weak()
	if "escudo" in accs():
		m *= 0.85
	if knows("bond") and not hero.driven:
		m *= 0.67
	return m

func accs() -> Array:
	return [0, 1, 2].map(func(i): return Progress.equipped(id, "acc", i))

func skill_at(i: int) -> String:
	var lent := forms.lent(i) if forms else ""
	if lent != "":
		return lent
	return Progress.equipped(id, "skills", i) if i < Progress.slots(id) else ""

# ---- o relógio ----
func step(dt: float) -> void:
	for k in cools:
		cools[k] -= dt
	for k: String in buffs:
		var before: float = buffs[k]
		buffs[k] = before - dt
		if k == "dandelion" and before > 0.0 and buffs[k] <= 0.0:
			_bloom()
	absorbing -= dt
	forms.step(dt)
	tools.step(dt)
	if holding and (hero.st != "skill" or key != "suplex"):
		_drop(hero.game.boss)
	if hero.st != "skill":
		cur = {}
	if hero.position.y < 0.05 and hero.game.boss.st != "air":
		dashed = false
		bounced = false
	if hero.st != "dodge":
		answered = false
	if hero.st == "down":
		return
	hero.energy = minf(100.0, hero.energy + dt * (8.0 if hero.game.field.domain > 0.0 else 1.8))
	if sick > 0:
		hero.hp = maxf(5.0, hero.hp - 0.18 * sick * dt)
		sick_t += dt
		if sick_t > 8.0:
			sick_t = 0.0
			sick -= 1
	if on("indra") and randf() < dt * 14.0 and hero.pivot:
		var p := hero.pivot.global_position
		AFx.at(hero.game).bolt(p, p + hero.pivot.global_basis.y.normalized() * 1.1, Color(0.4, 0.65, 1.0), hero.game.cam.position, 0.008, 0.12, 1)
		hero.game.get_child(hero.game.get_child_count() - 1).die(0.1)
	if on("incons") and randf() < dt * 10.0:
		_fx(hero.position + Vector3(0, 1.0, 0)).burst(Color(0.75, 0.75, 0.9), 0.5, 5).die(0.3)

# ---- usar ----
## slot 0..2; cancelling: pressed while a blow was still swinging
func use(slot: int, cancelling := false) -> bool:
	var k := skill_at(slot)
	if k == "":
		return false
	var d: Dictionary = Catalog.SKILLS[k]
	if k == "dente" and on("dente"):
		_close_garden()
		return true
	if k == "dandelion" and on("dandelion"):
		buffs.dandelion = 0.0
		_bloom()
		return true
	if k == "absorve" and stored >= 3:
		stored = 0
		_cast("descarga", {"name": "Descarga", "clip": "area", "inv": [0.1, 0.7], "ev": [[0.34, "discharge"]], "hits": [[0.36, 260, 24, "blast", 5.6]]})
		return true
	var cost := price(k, cancelling)
	if cools.get(k, 0.0) > 0.0 or spent.has(k):
		return _refuse("RECARREGANDO" if not spent.has(k) else "JÁ USADA")
	if hero.energy < cost:
		return _refuse("SEM AURA")
	if d.get("team", false) and hero.game.alive_count() < 3:
		return _refuse("FALTA A EQUIPE")
	hero.energy -= cost
	cools[k] = float(d.cool)
	if d.get("once", false):
		spent[k] = true
	if cancelling:
		_fx(hero.position + Vector3(0, 1.1, 0)).shock(Color.WHITE, 0.2, 1.8, 0.18, 0.0).die(0.2)
		Snd.play("cut", 0.6)
	if d.has("sick"):
		sick = mini(5, sick + 1)
		sick_t = 0.0
	_cast(k, d)
	return true

func price(k: String, cancelling := false) -> float:
	return float(Catalog.SKILLS[k].cost) * (0.65 if cancelling and knows("flow") else 1.0)

func _refuse(why: String) -> bool:
	if hero.driven:
		hero.game.field.say(why, Color(0.7, 0.66, 0.8))
		Snd.play("ui", 0.6, 0.0)
	return false

func _cast(k: String, d: Dictionary) -> void:
	var g: Game = hero.game
	key = k
	cur = d
	extra = 0
	rolls = 0
	dropped = false
	hit_i = 0
	ev_i = 0
	charged = 0.0
	hero.face(hero.flat(g.boss.position), 1.0, 60.0)
	hero.set_state("skill", d.clip, 0.05)
	hero.struck = false
	if d.has("name"):
		if hero.driven and not d.get("quick", false):
			g.field.say(str(d.name).to_upper(), hero.color, id.to_upper())
		g.note("skill_" + k)
	if not d.get("quick", false) and not d.get("support", false):
		Snd.play("aura", 0.6)
		var f := _fx(hero.position)
		f.shock(hero.color, 0.3, 2.2, 0.3).rush(Vector3.UP, hero.color, 14, 0.7)
		f.die(0.35, 0.05)

func _fx(p: Vector3) -> AFx:
	return AFx.at(hero.game, p)

## the "skill" state, every frame
func act(dt: float, boss: Boss, to: Vector3) -> void:
	if cur.is_empty():
		if hero.t >= 0.8:
			hero.set_state("idle")
		return
	var t := hero.t
	if key == "rifle":
		return    # tools.step conducts the aim
	if key == "suplex":
		_suplex(dt, boss, to)
		return
	if key == "azrael" and extra < 4 and t > 0.91 and t < 1.06 and (hero.buffer == "light" or not hero.driven and randf() < 0.5):
		# one more: the clock of the move goes back to just before the fifth cut
		extra += 1
		hero.buffer = ""
		hero.t = 0.83
		hero.fig.anim.seek(0.83, true)
		hit_i = 4
		ev_i = 4
		t = hero.t
	# held to charge: the body waits at the drawn moment
	if cur.has("hold") and hero.driven and t >= cur.hold and charged < 1.0 and Input.is_action_pressed(_button()):
		charged += dt
		hero.t = cur.hold
		hero.fig.anim.speed_scale = 0.0
		if randf() < dt * 30.0:
			_fx(hero.position + Vector3(0, 1.2, 0) + hero.forward() * 0.5).burst(hero.color, 0.3 + charged * 0.5, 8).die(0.2)
		return
	if cur.has("dash"):
		var d: Array = cur.dash
		if t >= d[0] and t <= d[1] and to.length() > d[2]:
			hero.position += to.normalized() * minf(float(d[3]) * dt, to.length() - float(d[2]))
	var ev: Array = cur.get("ev", [])
	while ev_i < ev.size() and t >= ev[ev_i][0]:
		var e: Array = ev[ev_i]
		ev_i += 1
		_event(e[1], boss, to)
	var hits: Array = cur.get("hits", [])
	while hit_i < hits.size() and t >= hits[hit_i][0]:
		var h: Array = hits[hit_i]
		hit_i += 1
		if hero.flat(boss.position).length() - (boss.radius - 0.5) <= float(h[4]):
			var m := 1.0 + 0.12 * sick if key == "chute" else 1.0
			hit(float(h[1]) * m, float(h[2]), h[3])
			if key == "chute":
				hero.game.field.add_dot(3.2 * sick, 6.0, Color(1.0, 0.3, 0.25))
			if key == "tentaculo" and hit_i == hits.size():
				_drag(boss, 1.6)
	# cancels: once the last blow has gone, anything may follow
	var last := 0.0
	if not hits.is_empty():
		last = hits[-1][0]
	elif not ev.is_empty():
		last = ev[-1][0]
	var b := hero.buffer
	if b != "" and t >= last + 0.08 and not cur.get("support", false):
		if b == "dodge":
			hero.buffer = ""
			hero.dodge(hero.wish)
			return
		if t >= last + 0.16 and b != "parry":
			_leave(boss)
			hero._act(boss, to)
			return
	if t >= float(cur.get("end", hero.length(cur.clip))):
		_leave(boss)

func _leave(boss: Boss) -> void:
	cur = {}
	if boss.airborne() and boss.st == "air" and hero.flat(boss.position).length() < 5.0:
		_rise(boss)
	else:
		hero.set_state("idle")

func _button() -> String:
	for i in 3:
		if skill_at(i) == key:
			return ["skill", "skill2", "skill3"][i]
	return "tool"

## a blow of a skill, however far it came from
func hit(dmg: float, post: float, react: String) -> void:
	var g: Game = hero.game
	var boss: Boss = g.boss
	var solo: bool = g.task != null and g.task.solo   # waves without a boss: the blow goes to whoever is near
	if not solo and not boss.ready_for_hits():
		return
	var heavy := react in ["heavy", "blast", "break", "launch"]
	g.strike(hero, dmg * (1.0 + 0.5 * charged) * hero.damage_scale, heavy, "launch" if react == "launch" else "blast" if react == "blast" else "skill")
	if solo:
		return
	if boss.st not in ["broken", "die"]:
		boss.posture += post * 0.35 * g.field.post()
		if boss.posture >= 100.0 and boss.st != "air":
			boss.stagger()
	if react == "blast":
		_fx(boss.position * Vector3(1, 0, 1)).shock(hero.color, 0.4, 3.6).crack(2.6, hero.color).die(0.5, 0.1)

## every blow that landed, from the game
func landed(heavy: bool, clip: String) -> void:
	var g: Game = hero.game
	var boss: Boss = g.boss
	var p := boss.position + Vector3(0, 1.2, 0)
	if forms.is_("dourada") and not heavy and (clip.begins_with("l") or clip == "air"):
		_twice(float(hero.stats.light[0]) * 0.6)
	if on("dandelion") and clip != "bloom":
		seeds = mini(12, seeds + 1)
	var post: float = float(weapon.post) / float(Catalog.WEAPONS[Catalog.START[id].weapon].post) * (1.25 if knows("breaker") else 1.0) * (1.0 + 0.03 * Progress.attr(id, "power")) * g.field.post()
	if post > 1.0 and boss.st not in ["broken", "die", "air"]:
		boss.posture = minf(100.0, boss.posture + (post - 1.0) * (6.0 if heavy else 2.0))
		if boss.posture >= 100.0:
			boss.stagger()
	hero.energy = minf(100.0, hero.energy + 0.06 * Progress.attr(id, "spirit") * (6.0 if heavy else 3.0))
	if heavy and clip in ["heavy", "launch", "l4", "riposte", "slam"]:
		if on("indra"):
			var f := _fx(Vector3.ZERO)
			f.bolt(p + Vector3(randf_range(-1, 1), 8, randf_range(-1, 1)), p, Color(0.4, 0.65, 1.0), g.cam.position, 0.025, 0.35, 3)
			f.die(0.3, 0.06)
			Snd.play("hit_bolt")
			boss.take(24.0 * hero.damage_scale, false, "bolt")
		if id == "thomas" and boss.st not in ["broken", "die"]:
			boss.posture = minf(99.0, boss.posture + 5.0)
		if knows("rot") and cools.get("rot", 0.0) <= 0.0:
			cools.rot = 6.0
			_acid_pool(boss.position, 1.8, 5.0, 14.0)
	if clip == "launch":
		if g.field.inside(g.field.garden):
			boss.air_v *= 1.3
		if knows("tail"):
			hero.energy = minf(100.0, hero.energy + 12.0)
			hero.hp = minf(hero.max_hp, hero.hp + hero.max_hp * 0.04)

# ---- o que acontece com ele ----
## a perfect parry
func parried() -> void:
	var g: Game = hero.game
	var boss: Boss = g.boss
	if on("clareza"):
		slips = 1
	var dmg := 0.0
	if id == "shinkai":
		dmg += 40.0
	if knows("thunder"):
		dmg += 110.0
	if on("cintila"):
		dmg += 34.0
		buffs.cintila += 1.5
	if dmg > 0.0:
		var p := boss.position + Vector3(0, 1.2, 0)
		var f := _fx(Vector3.ZERO)
		f.bolt(p + Vector3(0.5, 8, 0.3), p, hero.color, g.cam.position, 0.03, 0.35, 4)
		f.die(0.35, 0.08)
		boss.take(dmg * power(), true, "bolt")

## a blow went through him while he dodged
func dodged() -> void:
	if forms.is_("prateada"):
		hero.game.field.late = 0.9    # a foe who misses loses his turn
	if answered or not on("cintila"):
		return
	answered = true
	buffs.cintila += 1.5
	var g: Game = hero.game
	var p := g.boss.position + Vector3(0, 1.2, 0)
	var f := _fx(Vector3.ZERO)
	f.bolt(hero.position + Vector3(0, 1.1, 0), p, hero.color, g.cam.position, 0.02, 0.3, 2)
	f.die(0.25)
	g.boss.take(34.0 * power(), false, "bolt")

## true when this blow never touches him
func avoid(x: Dictionary) -> bool:
	if forms.changing:
		return true
	if on("alice"):
		misses += 1
		if misses % 2 == 1:
			_miss()
			return true
	if absorbing > 0.0:
		absorbing = 0.0
		stored = mini(3, stored + 1)
		hero.mercy = 0.6
		var f := _fx(hero.position + Vector3(0, 1.1, 0))
		f.burst(Color(0.5, 0.75, 1.0), 1.0).shock(hero.color, 0.3, 2.0, 0.25, 0.0)
		f.die(0.3, 0.05)
		Snd.play("guard")
		hero.game.announce("CARGA %d/3" % stored, hero.color, 0.8)
		return true
	if slips > 0 and on("clareza") and hero.st != "skill":
		slips -= 1
		hero.dodge(hero.flat(hero.game.boss.position).rotated(Vector3.UP, PI * 0.6))
		hero.game.note("slip")
		return true
	return false

## after a blow got through; returns true when he does not flinch from it
func steady() -> bool:
	return on("incons")

func stand() -> bool:
	if stood or not knows("stand"):
		return false
	stood = true
	hero.hp = 1.0
	hero.mercy = 1.5
	hero.game.announce("ÚLTIMA RESISTÊNCIA", hero.color, 1.4)
	_fx(hero.position).shock(hero.color, 0.4, 4.0).die(0.6)
	Snd.play("phase", 0.7)
	return true

## control was just handed to him
func entered() -> void:
	if not knows("entrance") or cools.get("entrance", 0.0) > 0.0:
		return
	cools.entrance = 8.0
	var f := _fx(hero.position)
	f.shock(hero.color, 0.5, 5.0, 0.4).crack(3.0, hero.color)
	f.die(0.6, 0.1)
	Snd.play("boom", 0.7)
	if hero.flat(hero.game.boss.position).length() < 5.0:
		hit(60.0, 30.0, "heavy")

func dodging() -> void:
	if not on("manto"):
		return
	var g: Game = hero.game
	var at := hero.position
	var f := _fx(at)
	for i in 3:
		f.bolt(Vector3(randf_range(-0.2, 0.2), 0, 0), Vector3(randf_range(-0.2, 0.2), 1.9, 0), hero.color, g.cam.position - at, 0.012, 0.18, 1)
	g.field.add(f, func(_dt: float, t: float) -> bool:
		if t > 0.25 and g.boss.ready_for_hits() and Vector2(g.boss.position.x - at.x, g.boss.position.z - at.z).length() < 2.3 + g.boss.radius:
			_fx(at).burst(hero.color, 1.4).shock(hero.color, 0.3, 2.6).die(0.4)
			Snd.play("hit_bolt")
			hit(45.0, 6.0, "heavy")
			return false
		return t < 1.4)

# ---- ar ----
## from the ground after a foe in the air
func chase() -> void:
	var g: Game = hero.game
	g.afterimage(hero)
	_rise(g.boss)
	g.note("chase")
	var f := _fx(hero.position)
	f.rush(Vector3.UP, hero.color, 20, 0.6).die(0.3)

func _rise(boss: Boss) -> void:
	var away := -hero.flat(boss.position).normalized()
	var p := boss.position + away * (boss.radius + 0.7)
	hero.position = Vector3(p.x, maxf(0.4, boss.position.y), p.z)
	hero.face(hero.flat(boss.position), 1.0, 60.0)
	hero.set_state("air", "air1", 0.05)
	hero.struck = false
	hero.combo = 0

## dodge in the air: a dash to the other side of him, and the string starts over
func air_dash() -> bool:
	var boss: Boss = hero.game.boss
	if dashed or not boss.airborne():
		return false
	dashed = true
	hero.game.afterimage(hero)
	var side := hero.flat(boss.position).normalized()
	hero.position = boss.position + side * (boss.radius + 0.7)
	hero.face(hero.flat(boss.position), 1.0, 60.0)
	hero.set_state("air", "air1", 0.03)
	hero.struck = false
	hero.combo = 0
	boss.air_v = 3.0
	hero.game.note("air_dash")
	return true

func air_hits() -> int:
	return 7 if knows("aerial") else 3

func slammed() -> void:
	if not knows("bounce") or bounced:
		return
	var boss: Boss = hero.game.boss
	if boss.st in ["die", "phase"]:
		return
	bounced = true
	boss.position.y = 0.05
	boss.air_v = 8.0
	boss.set_state("air", "recoil")
	hero.game.announce("QUIQUE!", hero.color, 0.7)
	_fx(boss.position * Vector3(1, 0, 1)).shock(hero.color, 0.5, 4.5).crack(3.5, hero.color).die(0.7, 0.1)

# ---- ferramentas ----
func next_tool() -> String:
	for k: String in accs():
		if k != "" and Catalog.ACCS[k].get("tool", false) and not (k == "picareta" and tools and not tools.axe.is_empty()):
			if cools.get(k, 0.0) <= 0.0:
				return k
	return ""

func tool_() -> bool:
	var k := next_tool()
	if k == "":
		return _refuse("SEM FERRAMENTA")
	var d: Dictionary = Catalog.ACCS[k]
	cools[k] = float(d.cool)
	if k == "rifle":
		_cast(k, {"name": d.name, "clip": d.clip, "support": true})
		tools.start_rifle()
		return true
	_cast(k, {"name": d.name, "clip": d.clip, "inv": [0.0, 0.1], "ev": [[0.28, "tool_" + k]], "end": 0.6})
	return true

# ---- o que o computador escolhe ----
func think(to: Vector3) -> String:
	if forms.ready() and (forms.low() or randf() < 0.3):
		return "awaken"
	if randf() < 0.12 and next_tool() != "":
		return "tool"
	if randf() > 0.45:
		return ""
	var i := randi() % Progress.slots(id)
	var k := skill_at(i)
	if k == "" or cools.get(k, 0.0) > 0.0 or spent.has(k) or hero.energy < price(k) or k == "absorve":
		return ""
	if on(k) or (Catalog.SKILLS[k].has("hits") and to.length() > 3.0):
		return ""
	return ["skill", "skill2", "skill3"][i]

# ---- cada habilidade ----
func _buff(k: String) -> void:
	buffs[k] = float(Catalog.SKILLS[key].buff)

func _aura(color: Color) -> void:
	var f := _fx(hero.position)
	f.pillar(1.0, color, 2.6)
	f.shock(color, 0.4, 3.5).burst(color, 1.0)
	f.die(0.35, 0.1)

func _drag(boss: Boss, gap: float) -> void:
	if boss.radius > 0.8 or boss.st == "die":
		return
	var p := hero.position + hero.forward() * gap
	boss.position.x = p.x
	boss.position.z = p.z

func _acid_pool(at: Vector3, r: float, time: float, dps: float) -> void:
	var g: Game = hero.game
	var f := _fx(at * Vector3(1, 0, 1))
	f.pool(r, Color(0.4, 1.0, 0.15))
	var tick := [0.0]
	g.field.add(f, func(dt: float, t: float) -> bool:
		tick[0] -= dt
		if tick[0] <= 0.0:
			tick[0] = 0.5
			_fx(f.position + Vector3(randf_range(-r, r) * 0.6, 0.1, randf_range(-r, r) * 0.6)).burst(Color(0.45, 1.0, 0.2), 0.3, 6).die(0.3)
			if Vector2(g.boss.position.x - f.position.x, g.boss.position.z - f.position.z).length() < r + g.boss.radius and g.boss.st not in ["die", "intro"]:
				g.boss.hp = maxf(1.0, g.boss.hp - dps * 0.5)
				if g.boss.st not in ["broken", "air"]:
					g.boss.posture = minf(99.0, g.boss.posture + 2.0)
		return t < time)

func _ray(color: Color, width: float, dmg: float, post: float, react: String) -> void:
	var g: Game = hero.game
	var a := hero.position + Vector3(0, 1.2, 0) + hero.forward() * 0.6
	var b := g.boss.position + Vector3(0, 1.1, 0)
	var f := _fx(Vector3.ZERO)
	f.beam(a, b + (b - a).normalized() * 3.0, width * (1.0 + charged * 0.6), color)
	f.die(0.35, 0.22)
	_fx(a).burst(color, 1.0).die(0.3)
	g.lines = 1.0
	g.shake = maxf(g.shake, 0.6)
	Snd.play("boom", 0.8)
	Snd.play("hit_bolt", 0.8)
	hit(dmg, post, react)

## the pair of ticks every ray keeps after it lands
func _ray_tail(dmg: float, n: int, color: Color) -> void:
	var g: Game = hero.game
	var done := [0]
	g.field.add(null, func(_dt: float, t: float) -> bool:
		if t > 0.1 * (done[0] + 1):
			done[0] += 1
			if g.boss.ready_for_hits():
				_fx(g.boss.position + Vector3(0, 1.1, 0)).burst(color, 0.7, 14).die(0.2)
				g.strike(hero, dmg * hero.damage_scale, false, "skill")
		return done[0] < n)

func _bloom() -> void:
	var g: Game = hero.game
	var n := seeds
	seeds = 0
	if n <= 0 or not g.boss.ready_for_hits():
		return
	var p := g.boss.position + Vector3(0, 1.2, 0)
	var f := _fx(p)
	for i in n:
		f.bolt(Vector3.ZERO, Vector3(randf_range(-2, 2), randf_range(-1, 1.6), randf_range(-2, 2)), hero.color, g.cam.position - p, 0.012, 0.15, 0)
	f.burst(hero.color, 2.0).die(0.4, 0.1)
	g.announce("FLORESCE ×%d" % n, hero.color, 1.0)
	g.strike(hero, 14.0 * n * hero.damage_scale, true, "bloom")

func _close_garden() -> void:
	var g: Game = hero.game
	buffs.dente = 0.0
	var z := g.field.garden
	if z.is_empty():
		return
	z.left = 0.0
	var f := _fx(z.pos)
	f.tornado(hero.color, 2.2, 4.0).shock(hero.color, float(z.r), 0.4).die(0.6, 0.25)
	Snd.play("boom")
	if Vector2(g.boss.position.x - z.pos.x, g.boss.position.z - z.pos.z).length() < float(z.r) and g.boss.ready_for_hits():
		if g.boss.radius <= 0.8:
			g.boss.position = Vector3(z.pos.x, g.boss.position.y, z.pos.z)
		g.boss.juggle_cd = 0.0
		hit(110.0, 10.0, "launch")

func _event(e: String, boss: Boss, to: Vector3) -> void:
	var g: Game = hero.game
	var chest := hero.position + Vector3(0, 1.1, 0)
	var target := boss.position + Vector3(0, 1.1, 0)
	var floor_ := hero.position * Vector3(1, 0, 1)
	var fwd := hero.forward()
	var near := hero.flat(boss.position).length() - boss.radius
	match e:
		"indra":
			_buff("indra")
			_aura(Color(0.35, 0.6, 1.0))
			var f := _fx(Vector3.ZERO)
			f.bolt(chest + Vector3(0, 8, 0), chest, Color(0.4, 0.65, 1.0), g.cam.position, 0.03, 0.4, 4)
			f.die(0.3, 0.1)
			Snd.play("hit_bolt")
		"manto":
			_buff("manto")
			_aura(hero.color)
		"cintila":
			_buff("cintila")
			_aura(Color(1.0, 0.95, 0.6))
		"incons":
			_buff("incons")
			_aura(Color(0.85, 0.85, 1.0))
			g.lines = 1.0
		"clareza":
			_buff("clareza")
			slips = 1
			_aura(Color(0.95, 1.0, 1.0))
		"dandelion":
			_buff("dandelion")
			seeds = 0
			var f := _fx(floor_)
			f.tornado(hero.color, 1.1, 2.4).die(0.5, 0.2)
		"passo", "poisonleap":
			var dir := hero.wish.normalized() if hero.wish.length() > 0.2 else to.normalized()
			var from := hero.position
			g.afterimage(hero)
			hero.position += dir * (5.6 if e == "passo" else 6.4)
			hero.slide(0.0)
			var crossed := Geometry3D.get_closest_point_to_segment(boss.position * Vector3(1, 0, 1), from * Vector3(1, 0, 1), hero.position * Vector3(1, 0, 1)).distance_to(boss.position * Vector3(1, 0, 1)) < boss.radius + 1.0
			hero.face(hero.flat(boss.position), 1.0, 60.0)
			if e == "passo":
				var f := _fx(Vector3.ZERO)
				f.bolt(from + Vector3(0, 1, 0), hero.position + Vector3(0, 1, 0), hero.color, g.cam.position, 0.03, 0.25, 3)
				f.die(0.25, 0.05)
				Snd.play("hit_bolt", 0.5)
				if crossed:
					hit(44.0, 6.0, "")
			else:
				_acid_pool(from, 1.5, 4.0, 10.0)
				if crossed:
					g.field.add_dot(12.0, 4.0, Color(0.5, 1.0, 0.2))
		"through":
			var dir := hero.flat(boss.position).normalized()
			var from := chest
			g.afterimage(hero)
			var p := boss.position + dir * (boss.radius + 1.7)
			hero.position.x = p.x
			hero.position.z = p.z
			hero.slide(0.0)
			hero.face(hero.flat(boss.position), 1.0, 60.0)
			var f := _fx(Vector3.ZERO)
			f.bolt(from, hero.position + Vector3(0, 1.1, 0), hero.color, g.cam.position, 0.04, 0.3, 4)
			f.die(0.3, 0.08)
			_fx(target).crescent(hero.color, 1.8, hero.yaw, randf_range(-1, 1), 0.5, 4.0).die(0.25, 0.08)
			g.lines = 1.0
			Snd.play("cut")
			hit(85.0, 10.0, "heavy")
		"pull":
			var f := _fx(floor_)
			f.shock(hero.color, 6.0, 0.6, 0.3).die(0.35)
			if near < 6.0:
				_drag(boss, 1.8)
		"circle":
			boss.juggle_cd = 0.0
			var f := _fx(chest)
			for i in 3:
				f.crescent(hero.color, 3.0 + i * 0.5, i * 2.1, randf_range(-0.15, 0.15), 0.6, 4.4)
			f.die(0.35, 0.08)
			_fx(floor_).shock(hero.color, 0.5, 5.5).crack(4.0, hero.color).die(0.6, 0.1)
			Snd.play("boom")
		"lance", "beam_gold":
			if e == "lance":
				_ray(hero.color, 0.2, 90.0, 12.0, "break")
				var done := [0]
				g.field.add(null, func(_dt: float, t: float) -> bool:
					if t > 0.45 * (done[0] + 1):
						done[0] += 1
						var p := g.boss.position + Vector3(0, 1.2, 0)
						var f := _fx(Vector3.ZERO)
						f.bolt(p + Vector3(randf_range(-2, 2), 9, randf_range(-2, 2)), p, hero.color, g.cam.position, 0.035, 0.45, 3)
						f.die(0.3, 0.05)
						Snd.play("hit_bolt", 0.7)
						if g.boss.ready_for_hits():
							g.strike(hero, 40.0 * hero.damage_scale, true, "skill")
					return done[0] < 3)
			else:
				_ray(Color(1.0, 0.75, 0.15), 0.42, 120.0, 14.0, "blast")
				_ray_tail(22.0, 5, Color(1.0, 0.8, 0.2))
		"beam":
			_ray(hero.color, 0.4, 110.0, 13.0, "blast")
			_ray_tail(18.0, 5, hero.color)
		"beam_ice":
			_ray(Color(0.55, 0.9, 1.0), 0.38, 90.0, 12.0, "break")
			_ray_tail(18.0, 4, Color(0.6, 0.9, 1.0))
			g.field.frozen = 2.5
			var f := _fx(boss.position * Vector3(1, 0, 1))
			f.pool(2.2, Color(0.55, 0.9, 1.0))
			var done := [false]
			g.field.add(f, func(_dt: float, t: float) -> bool:
				if t > 1.6 and not done[0]:
					done[0] = true
					f.pillar(2.0, Color(0.6, 0.92, 1.0), 3.0)
					Snd.play("glass")
					if Vector2(g.boss.position.x - f.position.x, g.boss.position.z - f.position.z).length() < 2.6 + g.boss.radius:
						hit(100.0, 12.0, "blast")
				return t < 2.0)
		"aurashot":
			_ray(Color(1.0, 0.4, 0.2), 0.3, 120.0, 16.0, "blast")
		"sickarc":
			var f := _fx(chest)
			f.crescent(Color(1.0, 0.25, 0.3), 2.8, hero.yaw, 0.6, 0.7).crescent(Color(0.6, 0.05, 0.25), 2.3, hero.yaw, 0.4, 0.5)
			f.die(0.3, 0.08)
		"slamfx":
			var f := _fx(boss.position * Vector3(1, 0, 1))
			f.shock(Color(1.0, 0.35, 0.25), 0.5, 5.0).crack(4.2, Color(1.0, 0.4, 0.25), 10).die(0.7, 0.2)
			g.shake = 1.0
			Snd.play("break")
		"acid":
			var f := _fx(chest + fwd * 1.2)
			f.burst(Color(0.5, 1.0, 0.2), 2.0).rush(fwd, Color(0.5, 1.0, 0.2))
			f.die(0.35, 0.08)
			g.lines = 1.0
		"rastro":
			var dir := hero.flat(boss.position).normalized()
			var length_ := hero.flat(boss.position).length() + 1.5
			var from := floor_
			var done := [0]
			var last_i := int(length_ / 1.3)
			boss.juggle_cd = 0.0
			g.field.add(null, func(_dt: float, t: float) -> bool:
				if t > 0.06 * done[0]:
					done[0] += 1
					var p: Vector3 = from + dir * (done[0] * 1.3)
					var f := _fx(p)
					f.pillar(0.8, Color(0.45, 1.0, 0.2), 1.8)
					f.die(0.3, 0.12)
					Snd.play("cut", 0.4)
					if done[0] == last_i - 1 and Vector2(g.boss.position.x - p.x, g.boss.position.z - p.z).length() < 2.5 + g.boss.radius:
						hit(150.0, 14.0, "launch")
				return done[0] < last_i)
		"melt":
			var f := _fx(floor_)
			f.shock(Color(0.45, 1.0, 0.2), 0.5, 5.5).burst(Color(0.5, 1.0, 0.2), 2.5)
			f.die(0.6, 0.2)
			_acid_pool(hero.position, 4.2, 7.0, 45.0)
			g.shake = 0.8
			Snd.play("boom")
			if near < 4.2:
				hit(100.0, 14.0, "blast")
		"hound":
			var from := hero.position
			var dir := hero.flat(boss.position).normalized()
			var shadow := _fx(from)
			shadow.pool(0.8, Color(0.55, 0.35, 1.0)).pillar(0.6, Color(0.55, 0.35, 1.0), 2.0)
			var bitten := [false]
			g.field.add(shadow, func(_dt: float, t: float) -> bool:
				if t > 0.45 and not bitten[0]:
					bitten[0] = true
					var f := _fx(Vector3.ZERO)
					f.beam(from + Vector3(0, 1, 0), g.boss.position + Vector3(0, 1.1, 0), 0.07, Color(0.55, 0.35, 1.0))
					f.die(0.25, 0.05)
					hit(60.0, 6.0, "")
				return t < 0.7)
			g.afterimage(hero)
			var back := hero.wish.length() > 0.2 and hero.wish.dot(dir) < -0.3
			var p := from - dir * 9.0 if back else boss.position + dir * (boss.radius + 1.1)
			hero.position.x = p.x
			hero.position.z = p.z
			hero.slide(0.0)
			hero.face(hero.flat(boss.position), 1.0, 60.0)
			hero.riposte_t = 1.2
		"windblade":
			var f := _fx(chest)
			f.crescent(hero.color, 1.1, 0.0, 0.0, 0.5, 2.8)
			Snd.play("swing_heavy")
			var state := {"v": hero.flat(boss.position).normalized() * 27.0, "out": true, "hits": 0}
			g.field.add(f, func(dt: float, t: float) -> bool:
				var goal: Vector3 = (g.boss.position if state.out else hero.position) + Vector3(0, 1.1, 0)
				var d: Vector3 = goal - f.position
				state.v = state.v.lerp(d.normalized() * 27.0, 1.0 - exp(-7.0 * dt))
				f.position += state.v * dt
				f.rotation.y = atan2(state.v.x, state.v.z)
				f.rotation.z += dt * 2.0
				if state.out and d.length() < 1.0 + g.boss.radius:
					state.out = false
					hit(62.0, 6.0, "")
					state.v = state.v.rotated(Vector3.UP, 1.6)
					state.hits = 1
				elif not state.out and state.hits == 1 and f.position.distance_to(g.boss.position + Vector3(0, 1.1, 0)) < 0.9 + g.boss.radius and t > 0.6:
					state.hits = 2
					hit(62.0, 6.0, "heavy")
				return t < 2.2 and (state.out or d.length() > 0.9))
		"gale":
			var f := _fx(floor_ + fwd * 1.2)
			f.tornado(hero.color, 1.1, 3.0)
			Snd.play("boom", 0.6)
			boss.juggle_cd = 0.0
			var state := {"dir": fwd, "caught": false}
			g.field.add(f, func(dt: float, t: float) -> bool:
				if hero.wish.length() > 0.2:
					state.dir = state.dir.slerp(hero.wish.normalized(), 1.0 - exp(-3.0 * dt))
				f.position += state.dir * 13.0 * dt
				if not state.caught and g.boss.ready_for_hits() and Vector2(g.boss.position.x - f.position.x, g.boss.position.z - f.position.z).length() < 1.9 + g.boss.radius:
					state.caught = true
					hit(90.0, 10.0, "launch")
				elif state.caught and g.boss.radius <= 0.8 and g.boss.st == "air":
					g.boss.position.x = f.position.x
					g.boss.position.z = f.position.z
				return t < (1.0 if state.caught else 1.2) and Vector2(f.position.x, f.position.z).length() < g.arena.radius - 1.0)
		"whip":
			var f := _fx(chest)
			var tilt: float = [0.25, -0.35, 1.0][(ev_i - 1) % 3]
			f.crescent(hero.color, 6.0, hero.yaw, tilt, 0.5, 1.6).crescent(Color.WHITE, 5.5, hero.yaw, tilt, 0.15, 1.6)
			f.die(0.28, 0.06)
			Snd.play("swing_heavy")
		"spin":
			var f := _fx(chest)
			for i in 4:
				f.crescent(hero.color, 2.4 + i * 0.3, i * 1.7, randf_range(-0.3, 0.3), 0.45, 4.6)
			f.die(0.3, 0.1)
			_fx(floor_).tornado(hero.color, 1.6, 2.6).die(0.4, 0.15)
			Snd.play("swing_heavy")
		"cyclone":
			var f := _fx(chest)
			f.rush(fwd, hero.color, 34, 0.9)
			for i in 4:
				f.crescent(hero.color if i % 2 else Color.WHITE, 0.7 + i * 0.35, hero.yaw, PI / 2.0, 0.2, 5.5)
			f.die(0.35, 0.08)
			var w := _fx(boss.position * Vector3(1, 0, 1))
			w.tornado(hero.color, 1.7, 4.2).die(0.6, 0.4)
			g.lines = 1.0
			Snd.play("boom")
		"field":
			_buff("dente")
			var r := 5.5
			g.field.garden = {"pos": floor_, "r": r, "left": float(Catalog.SKILLS.dente.buff)}
			var f := _fx(floor_)
			f.pool(r, Color(0.25, 0.9, 0.7))
			var zone := g.field.garden
			var tick := [0.0]
			g.field.add(f, func(dt: float, _t: float) -> bool:
				tick[0] -= dt
				if tick[0] <= 0.0:
					tick[0] = 0.2
					var a := randf() * TAU
					var s := _fx(zone.pos + Vector3(cos(a), 0, sin(a)) * randf() * r)
					s.streak(Vector3.ZERO, Vector3(0, randf_range(0.4, 1.0), 0), Color(0.8, 1.0, 0.95))
					s.die(0.5)
				return zone.left > 0.0)
		"tsukuyomi":
			g.field.domain = 24.0
			g.dark = 0.0
			var f := _fx(floor_)
			f.shock(Color(0.6, 0.3, 1.0), 0.5, 20.0, 0.9).shock(Color(1.0, 0.2, 0.35), 0.3, 14.0, 1.2)
			f.die(1.2, 0.2)
			var moon := _fx(Vector3(0, 9, 0))
			moon.orb(7.0, Color(0.8, 0.1, 0.3))
			g.field.add(moon, func(_dt: float, _t: float) -> bool: return g.field.domain > 0.0)
			g.announce("MUNDO DO TSUKUYOMI", Color(0.75, 0.45, 1.0), 2.0)
			Snd.play("bell")
			Snd.play("phase", 0.7)
		"absorb":
			absorbing = 0.3
			_fx(floor_).shock(hero.color, 1.4, 0.4, 0.28, 1.0).die(0.3)
		"discharge":
			var f := _fx(Vector3.ZERO)
			for i in 12:
				var a := TAU * i / 12.0
				f.bolt(chest, floor_ + Vector3(sin(a) * 5.4, 0.1, cos(a) * 5.4), hero.color, g.cam.position, 0.03, 0.4, 1)
			f.die(0.45, 0.1)
			_fx(floor_).shock(Color.WHITE, 0.4, 7.0).crack(4.6, hero.color, 12).die(0.7, 0.15)
			g.shake = 0.9
			Snd.play("boom")
			Snd.play("hit_bolt")
		"pair":
			var side := 1.0
			for o: Hero in g.heroes:
				if o == hero or not o.alive():
					continue
				var away := -hero.flat(boss.position).normalized().rotated(Vector3.UP, side * 1.9)
				side = -1.0
				g.afterimage(o)
				o.position = boss.position * Vector3(1, 0, 1) + away * (boss.radius + 1.5)
				o.face(o.flat(boss.position), 1.0, 60.0)
				o.kit._cast("pair", {"clip": cur.clip, "inv": [0.0, 1.0], "support": true})
		"cross":
			var i := 0
			for o: Hero in g.heroes:
				var f := _fx(target)
				f.crescent(o.color, 2.6, hero.yaw, -0.9 + i * 0.9 + randf_range(-0.2, 0.2), 0.45, 3.0)
				f.die(0.25, 0.06)
				i += 1
			Snd.play("cut")
		"duo":
			for o: Hero in g.heroes:
				var f := _fx(Vector3.ZERO)
				f.beam(o.position + Vector3(0, 1.3, 0), target, 0.16, o.color)
				f.die(0.35, 0.15)
			_fx(boss.position * Vector3(1, 0, 1)).shock(Color.WHITE, 0.5, 8.0, 0.5).crack(5.0, hero.color, 12).die(0.8, 0.2)
			g.lines = 1.0
			g.shake = 1.0
			Snd.play("boom")
		"tool_picareta":
			tools.throw_axe()
		"azrael":
			var fin := false
			_azrael(chest, fin)
		"azraelEnd":
			_azrael(chest, true)
		"alice":
			_buff("alice")
			misses = 0
			g.field.late = 2.0
			_aura(Color(0.85, 0.87, 1.0))
			var f := _fx(floor_)
			f.tornado(Color(0.75, 0.75, 1.0), 2.4, 4.0).die(0.6, 0.3)
			Snd.play("bell")
		"tool_hook", "tool_teia":
			var f := _fx(Vector3.ZERO)
			f.beam(chest, target, 0.03, Color(0.6, 0.85, 1.0) if e == "tool_teia" else Color(0.8, 0.75, 0.65))
			f.die(0.2, 0.08)
			Snd.play("swing")
			if e == "tool_teia" and boss.radius <= 0.8 and boss.st in ["air", "broken", "recoil"]:
				_drag(boss, 1.4)
				hit(30.0, 6.0, "")
			elif boss.airborne():
				chase()
			else:
				g.afterimage(hero)
				var p := boss.position - hero.flat(boss.position).normalized() * (boss.radius + 1.0)
				hero.position.x = p.x
				hero.position.z = p.z
		"tool_sal":
			g.field.salt = {"pos": floor_, "r": 4.0, "left": 14.0}
			var f := _fx(floor_)
			f.pool(4.0, Color(0.9, 0.9, 0.85))
			var zone := g.field.salt
			g.field.add(f, func(_dt: float, _t: float) -> bool: return zone.left > 0.0)
			Snd.play("glass", 0.5)

# ---- formas ----
func awaken() -> bool:
	return forms.start()

## Forma Dourada: the light blow comes again a moment later
func _twice(dmg: float) -> void:
	var g: Game = hero.game
	var done := [false]
	g.field.add(null, func(_dt: float, t: float) -> bool:
		if t < 0.09:
			return true
		if g.boss.ready_for_hits():
			var p := g.boss.position + Vector3(0, 1.1, 0)
			var f := _fx(Vector3.ZERO)
			f.bolt(hero.position + Vector3(0, 1.2, 0), p, Color(1.0, 0.8, 0.25), g.cam.position, 0.012, 0.16, 2)
			f.die(0.18)
			g.strike(hero, dmg * hero.damage_scale, false, "double")
		return false)

func _azrael(chest: Vector3, fin: bool) -> void:
	var f := _fx(chest)
	var tilt: float = [0.6, -0.5, 0.15, -1.1, 0.9][ev_i % 5] if not fin else 1.5
	var gold := Color(1.0, 0.78, 0.2)
	f.crescent(gold, 5.0 if fin else 3.8, hero.yaw, tilt, 0.34 if fin else 0.22, 3.0).crescent(Color.WHITE, 3.6 if fin else 2.7, hero.yaw, tilt, 0.14, 3.0)
	f.die(0.26, 0.06)
	Snd.play("swing_heavy" if fin else "swing", 0.8)
	hero.vel += hero.forward() * 3.0
	if fin:
		_fx(hero.game.boss.position * Vector3(1, 0, 1)).shock(gold, 0.3, 6.0, 0.45).crack(4.5, gold).die(0.7, 0.15)
		hero.game.lines = 1.0
		hero.game.shake = 0.9
		Snd.play("boom")

## Alice: the blow goes wide and the wind cuts back
func _miss() -> void:
	var g: Game = hero.game
	var p := g.boss.position + Vector3(0, 1.2, 0)
	g.afterimage(hero)
	hero.mercy = 0.6
	var f := _fx(p)
	f.crescent(Color(0.85, 0.87, 1.0), 2.0, randf() * TAU, randf_range(-1, 1), 0.3, 4.0)
	f.die(0.25, 0.05)
	g.boss.take(32.0 * power(), false, "bolt")
	g.note("miss")
	g.announce("PASSOU AO LARGO", Color(0.85, 0.87, 1.0), 0.6)

# ---- suplex ----
## grabs, lifts over the shoulder and drives into the floor; light on the landing rolls into another, up to three
func _suplex(dt: float, boss: Boss, to: Vector3) -> void:
	var g: Game = hero.game
	var t := hero.t
	if not holding and not dropped:
		var d: Array = cur.dash
		if t <= d[1] and to.length() > d[2]:
			hero.position += to.normalized() * minf(float(d[3]) * dt, to.length() - float(d[2]))
		if t >= 0.2:
			if hero.flat(boss.position).length() - (boss.radius - 0.5) <= 3.2 and boss.ready_for_hits() and boss.st != "die":
				holding = true
				boss.st = "held"
				boss.atk = ""
				boss.fig.anim.play("recoil" if boss.clips.has("recoil") else "idle", 0.1)
			elif t >= 0.55:
				dropped = true
	var big := boss.radius > 0.8
	if holding:
		# a blow may have taken him out of the grip
		if boss.st != "held":
			holding = false
			dropped = true
		else:
			var k := clampf((t - 0.2) / 0.35, 0.0, 1.0)
			var a := k * k * (3.0 - 2.0 * k) * PI
			boss.air_v = 0.0
			if not big:
				var p := hero.position + hero.forward() * cos(a) * 1.0
				boss.position = Vector3(p.x, sin(a) * 1.2, p.z)
		if holding and t >= 0.55:
			var again := rolls < 2 and (hero.buffer == "light" or not hero.driven and randf() < 0.5)
			hit(170.0 if rolls == 0 and not again else 110.0, 30.0 if not again else 14.0, "skill")
			_event("slamfx", boss, to)
			if again and boss.st == "held":
				rolls += 1
				hero.buffer = ""
				sick = mini(5, sick + 1)
				sick_t = 0.0
				hero.yaw += PI
				hero.fig.rotation.y = hero.yaw
				hero.t = 0.16
				hero.fig.anim.seek(0.16, true)
				g.announce(["DE NOVO", "E MAIS UMA"][rolls - 1], Color(1.0, 0.35, 0.3), 0.8)
				g.note("suplex_chain")
			else:
				_drop(boss)
	if hero.t >= float(cur.get("end", hero.length(cur.clip))):
		_leave(boss)

## lets go: he bounces off the floor and can be chased
func _drop(boss: Boss) -> void:
	holding = false
	dropped = true
	if boss.st != "held":
		return
	boss.position.y = maxf(0.05, boss.position.y)
	boss.air_v = 4.0
	boss.set_state("air", "recoil")

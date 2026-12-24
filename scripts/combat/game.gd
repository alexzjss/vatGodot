class_name Game
extends Node3D
# the fight: input, camera, the loud answers to every event, and the start and end of it

const ROSTER := [["shinkai", Color(0.35, 0.65, 1.0)], ["mikhail", Color(0.25, 1.0, 0.8)], ["thomas", Color(0.55, 1.0, 0.2)]]
const PINK := Color(1.0, 0.18, 0.4)
const GOLD := Color(1.0, 0.72, 0.2)

var arena: Arena
var cam: Camera3D
var hud: Hud
var overlay: ShaderMaterial
var heroes: Array[Hero] = []
var boss: Boss
var hazards: Hazards
var task: Task          # the objective of this battle, if it has one
var dark := 0.0         # seconds the lights stay out
var active := 0
var cam_yaw := 0.0
var shake := 0.0
var lines := 0.0
var hold := 0          # frames of hit-stop left
var slow := 0.0        # seconds of slow motion left
var combo := 0
var combo_t := 0.0
var call_text := ""
var call_color := Color.WHITE
var call_t := 0.0
var ult_t := -1.0
var ult_hero: Hero
var over := ""
var over_t := 0.0
var paused := false
var log_events := {}
var field := Field.new(self)   # what skills leave behind, and the reward (scripts/progress)

## what to fight: set by the menu before the scene is made
static var setup := {"queue": ["cronos"], "index": 0, "arena": "courtyard", "hero": 0, "mode": "duel", "menu": true}
var bosses := {}
var tutorial: Tutorial
var story: StoryDirector

# test harness
var bot := false
var primed := false   # test: everyone starts with the ultimate ready
var frame := 0
var frames := 0
var snaps: Array = []

func _ready() -> void:
	setup["menu"] = false
	Settings.apply(get_viewport())
	for a in OS.get_cmdline_user_args():
		if a == "--bot":
			bot = true
		elif a == "--ult":
			primed = true
		elif a.begins_with("--frames="):
			frames = int(a.trim_prefix("--frames="))
		elif a.begins_with("--snap="):
			for n in a.trim_prefix("--snap=").split(","):
				snaps.append(int(n))
		elif a.begins_with("--seed="):
			seed(int(a.trim_prefix("--seed=")))
		elif a.begins_with("--foe="):
			setup = {"queue": [a.trim_prefix("--foe=")], "index": 0, "arena": "", "hero": 0, "mode": "duel"}
	_bind()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/fighters.json"))
	bosses = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/bosses.json"))
	# a chapter part with nobody of its own stands for the run of fights after it
	while bosses[setup.queue[setup.index]].get("gauntlet", false):
		var at: int = setup.index
		setup.queue = setup.queue.slice(0, at) + bosses[setup.queue[at]].then + setup.queue.slice(at + 1)
	var foe: String = setup.queue[setup.index]
	var info: Dictionary = bosses[foe]
	arena = Stage.make(info.arena if setup.arena == "" or setup.mode == "campaign" else setup.arena)
	add_child(arena)
	cam = Camera3D.new()
	cam.fov = 55
	add_child(cam)
	for i in ROSTER.size():
		var h := Hero.new()
		add_child(h)
		h.build(ROSTER[i][0], ROSTER[i][1], self, data[ROSTER[i][0]])
		h.position = Vector3([0.0, -2.0, 2.0][i], 0, 4.5)
		h.yaw = PI
		heroes.append(h)
		if primed:
			h.energy = 100.0
	boss = Boss.new()
	add_child(boss)
	hazards = Hazards.new(self)
	boss.build(self, info, foe)
	boss.position = Vector3(0, 0, -3.0)
	_control(setup.hero)
	task = Task.make(foe)
	if task:
		add_child(task)
		task.setup_task(self, foe)
	var layer := CanvasLayer.new()
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay = ShaderMaterial.new()
	overlay.shader = preload("res://shaders/anime.gdshader")
	rect.material = overlay
	layer.add_child(rect)
	hud = Hud.new()
	hud.game = self
	layer.add_child(hud)
	var pause_menu := PauseMenu.new()   # scripts/ui
	pause_menu.game = self
	add_child(pause_menu)
	if setup.mode == "tutorial":
		tutorial = Tutorial.new()
		tutorial.game = self
		add_child(tutorial)
	Snd.music(foe, 1)
	_camera(10.0)
	story = StoryDirector.new()
	story.game = self
	add_child(story)
	if not story.open_fight():
		_intro()
	if not snaps.is_empty():
		RenderingServer.render_loop_enabled = false

func _intro() -> void:
	boss.set_state("intro", "intro")
	var name_ := Story.boss_name(str(boss.get_meta("id")), boss.title).to_upper()
	announce(task.label if task and task.solo else name_, Color(1.0, 0.85, 0.7), 2.4)
	Snd.play("vs", 0.8, 0.0)

func _bind() -> void:
	var map := {
		"up": [KEY_W, KEY_UP, [JOY_AXIS_LEFT_Y, -1.0]], "down": [KEY_S, KEY_DOWN, [JOY_AXIS_LEFT_Y, 1.0]],
		"left": [KEY_A, KEY_LEFT, [JOY_AXIS_LEFT_X, -1.0]], "right": [KEY_D, KEY_RIGHT, [JOY_AXIS_LEFT_X, 1.0]],
		"cam_left": [[JOY_AXIS_RIGHT_X, -1.0]], "cam_right": [[JOY_AXIS_RIGHT_X, 1.0]],
		"light": [KEY_J, "m1", "b%d" % JOY_BUTTON_X], "heavy": [KEY_K, KEY_E, "b%d" % JOY_BUTTON_Y],
		"dodge": [KEY_SPACE, KEY_SHIFT, "b%d" % JOY_BUTTON_A], "parry": [KEY_L, "m2", "b%d" % JOY_BUTTON_B, "b%d" % JOY_BUTTON_LEFT_SHOULDER],
		"skill": [KEY_Q, "b%d" % JOY_BUTTON_RIGHT_SHOULDER], "skill2": [KEY_F, [JOY_AXIS_TRIGGER_LEFT, 1.0]],
		"skill3": [KEY_G, [JOY_AXIS_TRIGGER_RIGHT, 1.0]], "tool": [KEY_H, "b%d" % JOY_BUTTON_DPAD_UP], "awaken": [KEY_X, "b%d" % JOY_BUTTON_RIGHT_STICK], "ult": [KEY_V, KEY_R, "b%d" % JOY_BUTTON_DPAD_DOWN],
		"swap": [KEY_TAB, KEY_C, "b%d" % JOY_BUTTON_DPAD_RIGHT, "b%d" % JOY_BUTTON_DPAD_LEFT],
		"pause": [KEY_ESCAPE, KEY_P, "b%d" % JOY_BUTTON_START], "restart": [KEY_ENTER, "b%d" % JOY_BUTTON_START], "menu": [KEY_BACKSPACE, KEY_M, "b%d" % JOY_BUTTON_BACK],
	}
	for action: String in map:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for k in map[action]:
			var e: InputEvent
			if k is int:
				e = InputEventKey.new()
				e.physical_keycode = k
			elif k is Array:
				e = InputEventJoypadMotion.new()
				e.axis = k[0]
				e.axis_value = k[1]
			elif k.begins_with("m"):
				e = InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT if k == "m1" else MOUSE_BUTTON_RIGHT
			else:
				e = InputEventJoypadButton.new()
				e.button_index = int(k.substr(1))
			InputMap.action_add_event(action, e)

func _control(i: int) -> void:
	heroes[active].driven = false
	active = i
	heroes[i].driven = not bot
	heroes[i].damage_scale = 1.0
	for k in heroes.size():
		if k != i:
			heroes[k].damage_scale = 0.5

func swap() -> void:
	for n in range(1, 3):
		var i := (active + n) % 3
		if heroes[i].alive():
			_control(i)
			announce(heroes[i].id.to_upper(), heroes[i].color, 0.8)
			heroes[i].kit.entered()
			return

func _unhandled_input(e: InputEvent) -> void:
	if story.blocking or (story.waiting and e.is_action_pressed("restart")):
		return
	if over != "":
		if e.is_action_pressed("restart") and over_t > 1.0:
			setup["retry"] = over == "lose"

			if over == "win" and setup.index + 1 < setup.queue.size():
				leave("next")
			elif over == "win":
				leave("menu")
			else:
				leave("again")
		elif e.is_action_pressed("menu"):
			leave("menu")
		return
	if e.is_action_pressed("pause"):
		set_paused(not paused)
		return
	if paused and e.is_action_pressed("menu"):
		leave("menu")
		return
	if paused or bot:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if heroes[active].kit.tools.aiming:
			heroes[active].kit.tools.nudge(e.relative)
		else:
			cam_yaw = clampf(cam_yaw + e.relative.x * 0.004, -PI, PI)
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if e.is_action_pressed("swap"):
		swap()
	for a in ["light", "heavy", "dodge", "parry", "skill", "skill2", "skill3", "tool", "ult", "awaken"]:
		# a trigger is an axis: only the moment it crosses counts
		if e is InputEventJoypadMotion and not Input.is_action_just_pressed(a):
			continue
		if e.is_action_pressed(a):
			heroes[active].press(a)

func set_paused(on: bool) -> void:
	paused = on
	Engine.time_scale = 0.0 if on else 1.0
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## out of this fight, behind the curtain: "next" opponent, this one "again", or to the "menu"
func leave(where: String) -> void:
	if setup.mode == "world":   # the open world's own fight: back to where he was standing
		get_parent().finish("fled" if over == "" else over)
		return
	if Transition.busy():
		return
	if where == "again":
		setup["retry"] = true
	var tree := get_tree()
	var card := {}
	if where == "next":
		var info: Dictionary = bosses[setup.queue[setup.index + 1]]
		card = {"title": Story.boss_name(setup.queue[setup.index + 1], str(info.name)), "sub": Story.boss_title(setup.queue[setup.index + 1], str(info.get("title", ""))), "tip": Transition.tip()}
	Transition.go(func():
		Engine.time_scale = 1.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if where == "next":
			setup.index += 1
		elif where == "menu":
			setup["menu"] = true
			TitleScreen.seen = true
		tree.reload_current_scene(), card)

func alive_count() -> int:
	return heroes.filter(func(h): return h.alive()).size()

## Cronos favours whoever is being played, but not always
func pick_target() -> Hero:
	var up := heroes.filter(func(h): return h.alive())
	if up.is_empty():
		return null
	if heroes[active].alive() and randf() < 0.45:
		return heroes[active]
	return up.pick_random()

func _process(dt: float) -> void:
	frame += 1
	_harness()
	if paused:
		hud.queue_redraw()
		return
	if story.blocking:
		lines = maxf(0.0, lines - dt * 2.2)
		overlay.set_shader_parameter("lines", lines)
		return
	call_t -= dt
	combo_t -= dt
	if combo_t <= 0.0:
		combo = 0
	if hold > 0:
		hold -= 1
		Engine.time_scale = 0.06 if hold > 0 else 1.0
	elif slow > 0.0:
		slow -= dt / maxf(Engine.time_scale, 0.01)
		Engine.time_scale = 0.3 if slow > 0.0 else 1.0
	if ult_t >= 0.0:
		_ultimate(dt)
	else:
		var me := heroes[active]
		if me.driven:
			var v := Input.get_vector("left", "right", "up", "down")
			var f := -cam.global_basis.z
			f.y = 0.0
			f = f.normalized()
			me.wish = (f * -v.y + f.cross(Vector3.UP) * v.x).limit_length(1.0)
		for h in heroes:
			h.step(dt)
		field.step(dt)
		if not task or not task.solo:
			boss.step(dt * field.rate())
			field.after_boss()
		if over == "":
			hazards.step(dt)
			if task:
				task.step(dt)
		dark = maxf(0.0, dark - dt)
		if not me.alive() and alive_count() > 0:
			swap()
		_camera(dt)
	lines = maxf(0.0, lines - dt * 2.2)
	overlay.set_shader_parameter("lines", lines)
	var solo := task != null and task.solo
	if over == "" and (task.complete if solo else boss.st == "die" and (not task or task.may_win())):
		_end("win")
	elif over == "" and (alive_count() == 0 or (task and task.failed)):
		_end("lose")
	if over != "":
		over_t = 0.0 if story.waiting else over_t + dt
		if over == "lose":
			boss.fig.anim.speed_scale = 1.0
	hud.queue_redraw()

func _camera(dt: float) -> void:
	if field.camera(cam):
		return
	var me := heroes[active]
	var to := boss.position - me.position
	to.y = 0.0
	if bot:
		cam_yaw += dt * 0.12
	else:
		cam_yaw += Input.get_axis("cam_left", "cam_right") * dt * 2.4
		cam_yaw = lerpf(cam_yaw, 0.0, 1.0 - exp(-0.6 * dt))
	var dir := (to.normalized() if to.length() > 0.2 else me.forward()).rotated(Vector3.UP, -cam_yaw - 0.24)
	var back := clampf(4.6 + to.length() * 0.35, 4.6, 8.0) + boss.tall * 2.1
	var want := me.position - dir * back + Vector3(0, 2.15 + me.position.y * 0.6 + to.length() * 0.08 + boss.tall * 0.55, 0)
	var flat := Vector2(want.x, want.z)
	var edge := arena.radius + 0.7 + boss.tall * 1.8
	if flat.length() > edge:
		flat = flat.normalized() * edge
		want.x = flat.x
		want.z = flat.y
	cam.position = cam.position.lerp(want, 1.0 - exp(-10.0 * dt))
	var at := me.position.lerp(boss.position, 0.42) + Vector3(0, 1.15 + boss.tall * 0.4, 0)
	cam.look_at(at, Vector3.UP)
	shake = maxf(0.0, shake - dt * 2.8)
	cam.h_offset = randf_range(-1, 1) * shake * shake * 0.22
	cam.v_offset = randf_range(-1, 1) * shake * shake * 0.22
	RenderingServer.global_shader_parameter_set("focus_point", heroes[active].position + Vector3(0, 1.0, 0))

# ---- what happens when blows meet ----
func note(k: String) -> void:
	log_events[k] = log_events.get(k, 0) + 1

func announce(text: String, color: Color, time := 1.4) -> void:
	call_text = text
	call_color = color
	call_t = time

func _fx() -> Fx:
	var f := Fx.new()
	add_child(f)
	return f

func _burst(p: Vector3, color: Color, size: float) -> void:
	_fx().impact_burst(p, color, cam.position, size).die(0.16, 0.05)

func strike(h: Hero, dmg: float, heavy: bool, clip: String) -> void:
	if task:
		task.attacker = h
		if task.strike(h, h.kit.damage(dmg), heavy, clip):
			return
	var done := boss.take(h.kit.damage(dmg), heavy, clip)
	if done <= 0.0:
		return
	note("hit_" + clip)
	h.kit.landed(heavy, clip)
	Snd.play("hit_bolt" if h.id == "shinkai" and heavy else "hit_heavy" if heavy else "hit")
	combo += 1
	combo_t = 2.0
	h.energy = minf(100.0, h.energy + (6.0 if heavy else 3.0))
	var p := boss.position + Vector3(randf_range(-0.2, 0.2), randf_range(0.9, 1.5), randf_range(-0.2, 0.2))
	_burst(p, h.color, 0.62 if heavy else 0.34)
	shake = maxf(shake, 0.55 if heavy else 0.25)
	if heavy:
		hold = maxi(hold, 7)
		lines = maxf(lines, 0.5)
	else:
		hold = maxi(hold, 3)
	if clip == "launch":
		announce("LANÇADO!", h.color, 0.7)
		_fx().ring(boss.position * Vector3(1, 0, 1), 0.8, h.color).die(0.6)
	if heavy or clip == "slam":
		arena.strike_ground(boss.position, 1.1 if clip == "slam" else 0.55, h.color)
	if clip == "slam":
		_fx().ring(boss.position * Vector3(1, 0, 1), 1.3, h.color).die(0.8, 0.2)
		shake = 1.0
	if clip == "exec":
		announce("EXECUÇÃO", PINK, 1.2)
		slow = 0.7
		lines = 1.0

## returns true when the blow is used up (taken or parried)
func boss_hits(h: Hero, x: Dictionary) -> bool:
	if h.st == "held" and x.kind == "p":
		x = {"kind": "r", "dmg": x.dmg}
	if h.st == "down" or (h.st == "dodge" and h.t < h.kit.dodge_safe()):
		if h.st == "dodge":
			note("dodged")
			h.kit.dodged()
		return false
	if h.kit.guards() or ult_t >= 0.0:
		return false
	if task and task.wards(h, x):
		return true
	var p := h.position + Vector3(0, 1.25, 0) + h.forward() * 0.45
	if x.kind == "p" and h.parry_t <= h.kit.parry_window():
		note("parried")
		Snd.play("parry")
		h.parry_t = 9.0
		h.set_state("parry", "parryHit", 0.02)
		h.riposte_t = 1.0
		h.energy = minf(100.0, h.energy + 14.0)
		_burst(p, GOLD, 0.8)
		hold = 10
		lines = 0.7
		shake = 0.5
		announce("APARADO!", GOLD, 0.7)
		h.kit.parried()
		if not x.has("from"):   # (blows of the objective do not wear down the boss)
			boss.posture += 24.0
			if boss.posture >= 100.0:
				boss.stagger()
		if task:
			task.parried(h, x)
		return true
	if h.kit.avoid(x):
		return true
	note("hero_hit")
	Snd.play("hurt")
	h.hurt(float(x.dmg) * 1.5 * h.kit.taken() * Balance.damage(str(boss.get_meta("id"))), x.get("from", boss.position))
	if task:
		task.hero_hit(h, x)
	_burst(p, PINK, 0.5)
	shake = maxf(shake, 0.6)
	hold = maxi(hold, 4)
	if not h.alive():
		announce(h.id.to_upper() + " CAIU", PINK, 1.6)
	return true

func boss_swing(b: Boss, x: Dictionary) -> void:
	Snd.play("boom" if x.kind == "r" else "swing_heavy", 0.7)
	if x.kind == "r":
		_fx().ring(b.position * Vector3(1, 0, 1), float(x.s.r) * 0.75, PINK).die(0.7)
		arena.strike_ground(b.position, 1.0)
		shake = maxf(shake, 0.8)

func glint(b: Actor, foot: bool, hand: String) -> void:
	Snd.play("tell", 0.55)
	var p := b.fig.bone_position(("ft" if foot else "ha") + hand)
	_fx().star(p, GOLD, cam.position).die(0.2, 0.1)

func danger(p: Vector3, r: float, time: float) -> Node3D:
	Snd.play("tell_red", 0.5)
	var f := _fx()
	f.position = Vector3(p.x, 0, p.z)
	f.disc(r, Color(1.0, 0.06, 0.12), time)
	f.die(0.2, time)
	return f

func shockwave(p: Vector3) -> Node3D:
	var f := _fx()
	f.position = Vector3(p.x, 0, p.z)
	f.wave(PINK)
	return f

func orb(p: Vector3, size: float) -> Node3D:
	var f := _fx()
	f.position = p
	f.orb(size, PINK)
	return f

func vanish_burst(p: Vector3) -> void:
	Snd.play("vanish", 0.6)
	_burst(p + Vector3(0, 1.1, 0), PINK, 0.6)

func afterimage(h: Hero) -> void:
	Snd.play("dodge", 0.6)
	var f := _fx()
	for i in 14:
		var from := h.position + Vector3(randf_range(-0.3, 0.3), randf_range(0.2, 1.7), randf_range(-0.3, 0.3))
		f.streak(from, h.vel.normalized() * randf_range(0.5, 1.4), h.color)
	f.die(0.28)

func phase_burst(b: Boss) -> void:
	Snd.play("roar")
	Snd.play("phase", 0.8)
	Snd.music(str(b.get_meta("id")), b.phase + 1)
	hazards.clear()
	dark = 0.0
	_fx().ring(b.position * Vector3(1, 0, 1), 2.6, PINK).die(1.2, 0.3)
	arena.strike_ground(b.position, 1.5)
	for h in heroes:
		if h.alive():
			h.vel = (h.position - b.position).normalized() * 14.0
	announce(Story.phase_name(str(b.get_meta("id")), b.phase, str(b.phase_names[b.phase])).to_upper() if b.phase < b.phase_names.size() else "FÚRIA", PINK, 2.2)
	story.phase(b.phase + 1)
	lines = 1.0
	shake = 1.0

func skill_burst(h: Hero) -> void:
	var f := _fx()
	var p := boss.position + Vector3(0, 1.1, 0)
	if h.id == "shinkai":
		f.bolt(p + Vector3(0.4, 7, 0), p, h.color, cam.position, 0.02, 0.3, 4)
		f.bolt(h.position + Vector3(0, 1.0, 0), p, h.color, cam.position, 0.008, 0.2, 2)
	f.ring(h.position * Vector3(1, 0, 1), 1.0, h.color)
	f.die(0.35, 0.08)
	lines = 0.8

func ultimate(h: Hero) -> void:
	Snd.play("ultimate")
	if ult_t >= 0.0 or not (boss.ready_for_hits() or (task and task.solo)):
		return
	note("ultimate")
	ult_t = 0.0
	ult_hero = h
	Engine.time_scale = 1.0
	hold = 0
	h.position = boss.position + (h.position - boss.position).normalized() * 2.0
	h.position.y = 0.0
	h.face(h.flat(boss.position), 1.0, 60.0)
	var u: Dictionary = Catalog.ULTS[h.kit.ult]
	if u.get("team", false) and alive_count() < 3:
		u = Catalog.ULTS[Catalog.START[h.id].ult]
		h.kit.ult = Catalog.START[h.id].ult
	h.set_state("skill", u.clips[0], 0.1)
	for o in heroes:
		o.visible = o == h
		o.edges.clear()
		if o.trail:
			o.trail.queue_free()
			o.trail = null
	announce(str(u.name).to_upper(), h.color, 2.6)

## three cuts of the camera, then everything lands at once
func _ultimate(dt: float) -> void:
	var h := ult_hero
	var before := ult_t
	ult_t += dt
	var f := h.forward()
	var side := f.cross(Vector3.UP)
	var chest := h.position + Vector3(0, 1.3, 0)
	lines = 0.6
	if ult_t < 0.55:
		cam.position = chest + f * (1.5 - ult_t * 0.5) + side * 0.5 + Vector3(0, 0.1, 0)
		cam.look_at(chest + Vector3(0, 0.15, 0), Vector3.UP)
	elif ult_t < 1.1:
		cam.position = chest - f * 1.6 + side * (1.6 - (ult_t - 0.55)) + Vector3(0, -0.7, 0)
		cam.look_at(boss.position + Vector3(0, 1.4, 0), Vector3.UP)
		if before < 0.55:
			h.set_state("skill", Catalog.ULTS[h.kit.ult].clips[1], 0.05)
	else:
		cam.position = boss.position + side * 5.2 + Vector3(0, 1.6, 0) - f * 1.0
		cam.look_at(boss.position + Vector3(0, 1.4, 0), Vector3.UP)
	if ult_t >= 1.1:
		for o in heroes:
			o.visible = true
	for k in 6:
		var at := 1.25 + k * 0.13
		if before < at and ult_t >= at:
			var p := boss.position + Vector3(0, 1.2, 0)
			var fx := _fx()
			var a := randf() * TAU
			var dir := Vector3(cos(a), randf_range(-0.4, 0.8), sin(a)).normalized()
			var across := dir.cross(Vector3.UP).normalized()
			var edges_ := []
			for i in 12:
				var u := i / 11.0
				var q := p + (across * cos(u * PI) + dir * sin(u * PI)) * 2.0
				edges_.append([p.lerp(q, 0.55), q])
			fx.arc(edges_, h.color, 3.0)
			fx.bolt(p + Vector3(randf_range(-2, 2), 7, randf_range(-2, 2)), p, h.color, cam.position, 0.02, 0.35, 3)
			fx.die(0.35, 0.08)
			_burst(p + dir * 0.3, h.color, 0.55)
			shake = 0.8
	cam.h_offset = randf_range(-1, 1) * shake * 0.08
	cam.v_offset = randf_range(-1, 1) * shake * 0.08
	shake = maxf(0.0, shake - dt * 2.8)
	if ult_t >= 2.2:
		ult_t = -1.0
		if task:
			task.attacker = h
			task.ult(h)
		var done := boss.take(h.kit.damage(Catalog.ULTS[h.kit.ult].dmg), true, "ult")
		field.ult_landed(h, h.kit.ult)
		combo += int(done > 0.0) * 6
		combo_t = 2.0
		_fx().ring(boss.position * Vector3(1, 0, 1), 2.0, h.color).die(0.9, 0.2)
		arena.strike_ground(boss.position, 1.5, h.color)
		h.set_state("idle")
		boss.position.y = 0.0
		if boss.st == "attack":
			boss.rest(0.8)

func _end(result: String) -> void:
	over = result
	Snd.hush()
	Snd.play(result, 0.9, 0.0)
	hazards.clear()
	field.end(result)
	dark = 0.0
	for h in heroes:
		h.release()
	over_t = 0.0
	Engine.time_scale = 1.0
	hold = 0
	slow = 1.0 if result == "win" else 0.0
	story.close_fight(result)

func _harness() -> void:
	if primed and frame == 160:
		ultimate(heroes[0])
	if not snaps.is_empty():
		get_viewport().disable_3d = frame < int(snaps[0]) - 3
		var next: int = snaps[0]
		if frame == next - 3:
			RenderingServer.render_loop_enabled = true
		if frame == next:
			_snap(next)
			snaps.pop_front()
	if frames > 0 and frame >= frames:
		print("frames=%d boss_hp=%d/%d phase=%d over=%s heroes=%s" % [frame, boss.hp, boss.max_hp, boss.phase, over, heroes.map(func(h): return int(h.hp))])
		print("events=", log_events)
		get_tree().quit()

func _snap(n: int) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://build")
	get_viewport().get_texture().get_image().save_png("res://build/play_%d.png" % n)
	if snaps.is_empty() and frames == 0:
		get_tree().quit()
	else:
		RenderingServer.render_loop_enabled = false

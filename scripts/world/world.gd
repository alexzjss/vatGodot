class_name World
extends Node3D
# the open world: the three heroes walk it, the leader steered and the others following; a free camera;
# things to find, camps to rest at, bands that roam and the great ones that wait. A fight is played by Game (see trip.gd).

const RUN := 7.5
const SPRINT := 12.5
const MAP_SCRIPT := "res://scripts/world/map.gd"

## the great ones: id, the opponents that may play it (first one present in bosses.json), name, line, place (x, z), life, arena
const PHASES := {"sata": ["Satã", "O Senhor Ajoelhado", "Armadura Negra"], "mamonwild": ["Mamon", "Dois Dedos", "Tudo Dele"]}
const GREAT := [
	["keeper", ["w_keeper", "headsman"], "O Coveiro", "Ele ainda está contando", Vector2(-92, -196), 5200.0, "crypt"],
	["knight", ["w_knight", "royal"], "O Cavaleiro Congelado", "Jurado a um rei que ninguém lembra", Vector2(246, -28), 5800.0, "snow"],
	["antler", ["w_antler", "claw"], "O Galhado", "Conte as árvores de novo", Vector2(-130, 172), 5400.0, "blackwood"],
	["sata", ["sata", "reaper"], "Satã", "Ele deixou o fogo aceso", Vector2(-227, 250), 8200.0, "abyss"],
	["mamonwild", ["mamonwild", "mamon"], "Mamon", "Toque o sino, e ele vem", Vector2(250, -230), 9000.0, "summit"],
	["lord", ["w_lord", "sirius"], "O Senhor do Castelo Sem Fim", "Ele esperava três", Vector2(-30, 962), 10500.0, "hall"],
]

var data := {}
var opponents := {}
var state := {}
var land := WorldLand.new()
var scenery: WorldScenery
var foes: WorldFoes
var hud: WorldHud
var map: Control
var cam: Camera3D
var lamp: OmniLight3D           # a soft light that goes with the party, for the passage and the night side of hills
var party: Array[Fighter] = []
var yaws := [0.0, 0.0, 0.0]
var trail: Array[Vector3] = []
var at := Vector3.ZERO          # where the leader stands
var cam_yaw := 0.0              # 0 looks north
var cam_pitch := 0.28
var cam_dist := 6.5
var cam_now := 6.5
var grace := 2.0                # seconds in which nobody may start a fight
var pending := {}               # the fight about to begin
var pending_t := 0.0
var marks: Array = []           # things to use: {id, kind, at, label, reach, node}
var great: Array = []           # {id, foe, name, line, at, hp, arena, node}
var near := {}                  # the thing within reach
var menu_box: Control
var region := ""
var clock := 0.0
var autosave := 30.0
var _seen_sent := false

func _ready() -> void:
	name = "World"
	Settings.apply(get_viewport())
	data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/world.json"))
	opponents = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/bosses.json"))
	state = WorldSave.read()
	_bind()
	land.load_world(data)
	scenery = WorldScenery.new()
	add_child(scenery)
	scenery.build(data, land)
	cam = Camera3D.new()
	cam.fov = 58
	cam.far = 2600.0
	add_child(cam)
	for i in Game.ROSTER.size():
		var f := Fighter.make(Game.ROSTER[i][0], Game.ROSTER[i][1])
		add_child(f)
		party.append(f)
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.72, 0.5)
	lamp.light_energy = 0.9
	lamp.omni_range = 11.0
	add_child(lamp)
	foes = WorldFoes.new()
	add_child(foes)
	foes.setup(self, data.groups)
	_place_marks()
	_place_great()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = WorldHud.new()
	hud.world = self
	layer.add_child(hud)
	if ResourceLoader.exists(MAP_SCRIPT):
		var script: GDScript = load(MAP_SCRIPT)
		if script != null and script.can_instantiate():
			map = script.new()
			layer.add_child(map)
			map.setup(data)
	var start: Array = data.camps.start.at
	var saved: Array = state.pos
	if saved.size() == 2:
		teleport(Vector3(saved[0], 0, saved[1]), float(state.cam))
	else:
		teleport(Vector3(start[0], 0, start[1]), float(data.camps.start.yaw) + PI)
	Snd.music("menu")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _bind() -> void:
	var keys := {
		"w_up": [KEY_W, KEY_UP, [JOY_AXIS_LEFT_Y, -1.0]], "w_down": [KEY_S, KEY_DOWN, [JOY_AXIS_LEFT_Y, 1.0]],
		"w_left": [KEY_A, KEY_LEFT, [JOY_AXIS_LEFT_X, -1.0]], "w_right": [KEY_D, KEY_RIGHT, [JOY_AXIS_LEFT_X, 1.0]],
		"w_cam_left": [[JOY_AXIS_RIGHT_X, -1.0]], "w_cam_right": [[JOY_AXIS_RIGHT_X, 1.0]],
		"w_cam_up": [[JOY_AXIS_RIGHT_Y, -1.0]], "w_cam_down": [[JOY_AXIS_RIGHT_Y, 1.0]],
		"w_run": [KEY_SHIFT, "b%d" % JOY_BUTTON_RIGHT_SHOULDER, "b%d" % JOY_BUTTON_LEFT_STICK],
		"w_use": [KEY_E, KEY_ENTER, "b%d" % JOY_BUTTON_A],
		"w_swap": [KEY_TAB, KEY_C, "b%d" % JOY_BUTTON_DPAD_RIGHT, "b%d" % JOY_BUTTON_DPAD_LEFT],
		"w_map": [KEY_M, "b%d" % JOY_BUTTON_BACK],
		"w_pause": [KEY_ESCAPE, KEY_P, "b%d" % JOY_BUTTON_START],
		"w_back": [KEY_BACKSPACE, "b%d" % JOY_BUTTON_B],
	}
	for action: String in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for k in keys[action]:
			var e: InputEvent
			if k is int:
				e = InputEventKey.new()
				e.physical_keycode = k
			elif k is Array:
				e = InputEventJoypadMotion.new()
				e.axis = k[0]
				e.axis_value = k[1]
			else:
				e = InputEventJoypadButton.new()
				e.button_index = int(k.substr(1))
			InputMap.action_add_event(action, e)

# ---- what stands in the world ----
func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, land.height(x, z), z)

func _glow(color: Color, energy := 2.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color * energy
	return m

func _light(parent: Node3D, color: Color, y: float, reach: float, energy: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.position.y = y
	l.omni_range = reach
	l.light_energy = energy
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70.0
	l.distance_fade_length = 20.0
	parent.add_child(l)

func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 260.0
	parent.add_child(mi)
	return mi

func _mark(id: String, kind: String, pos: Vector3, label: String, reach := 3.0) -> Dictionary:
	var node := Node3D.new()
	node.position = pos
	add_child(node)
	var m := {"id": id, "kind": kind, "at": pos, "label": label, "reach": reach, "node": node}
	marks.append(m)
	return m

func _place_marks() -> void:
	var flame := ShaderMaterial.new()
	flame.shader = preload("res://shaders/flame.gdshader")
	flame.set_shader_parameter("hot", Color(1.0, 0.82, 0.35))
	flame.set_shader_parameter("cold", Color(0.95, 0.18, 0.05))
	var fire := QuadMesh.new()
	fire.size = Vector2(0.9, 1.5)
	for id: String in data.camps:
		var c: Dictionary = data.camps[id]
		var yaw := float(c.yaw)
		var hearth := _ground(c.at[0] - sin(yaw) * 3.0, c.at[1] - cos(yaw) * 3.0)
		var m := _mark(id, "camp", hearth, "Descansar — " + WorldTexts.CAMPS.get(id, "Acampamento"), 3.6)
		_mesh(m.node, fire, flame, Vector3(0, 0.65, 0))
		_light(m.node, Color(1.0, 0.5, 0.2), 1.4, 11.0, 2.6)
	var gem := SphereMesh.new()
	gem.radius = 0.16
	gem.height = 0.46
	gem.radial_segments = 4
	gem.rings = 1
	var gold := _glow(Color(1.0, 0.75, 0.3))
	for l: Dictionary in data.loot:
		if str(l.id) in state.loot:
			continue
		var m := _mark(str(l.id), "loot", land.free_spot(_ground(l.at[0], l.at[1])), "Ler" if l.give.has("note") else "Pegar", 2.4)
		m.give = l.give
		_mesh(m.node, gem, gold, Vector3(0, 0.6, 0))
		_light(m.node, Color(1.0, 0.7, 0.3), 0.7, 3.5, 1.2)
	var cyan := _glow(Color(0.35, 0.8, 1.0))
	for id: String in data.spots:
		if not WorldTexts.SPOTS.has(id):
			continue
		var p: Array = data.spots[id]
		var m := _mark(id, "spot", land.free_spot(_ground(p[0], p[1])), "Examinar", 3.2)
		for i in 3:
			_mesh(m.node, gem, cyan, Vector3(sin(i * 2.1) * 0.35, 1.1 + i * 0.25, cos(i * 2.1) * 0.35)).scale = Vector3.ONE * 0.35

func _place_great() -> void:
	for g: Array in GREAT:
		var foe := ""
		for id: String in g[1]:
			if opponents.has(id) and ResourceLoader.exists("res://assets/fighters/%s.glb" % id):
				foe = id
				break
		# nobody to play it yet: that place stays empty
		if foe == "":
			continue
		var p := land.free_spot(_ground(g[4].x, g[4].y), 1.2)
		var b := {"id": g[0], "foe": foe, "name": g[2], "line": g[3], "at": p, "hp": g[5], "arena": g[6], "node": null}
		great.append(b)
		if g[0] in state.bosses:
			continue
		_wake(b)

func _wake(b: Dictionary) -> void:
	var node := Node3D.new()
	node.position = b.at
	add_child(node)
	var f := Fighter.make(b.foe, Color(1.0, 0.22, 0.42))
	f.scale = Vector3.ONE * 1.35
	node.add_child(f)
	var beam := CylinderMesh.new()
	beam.top_radius = 0.25
	beam.bottom_radius = 0.7
	beam.height = 60.0
	beam.cap_top = false
	beam.cap_bottom = false
	var m := _glow(Color(1.0, 0.18, 0.35), 1.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color.a = 0.16
	_mesh(node, beam, m, Vector3(0, 33.0, 0)).visibility_range_end = 900.0
	var ring := TorusMesh.new()
	ring.inner_radius = 2.0
	ring.outer_radius = 2.25
	_mesh(node, ring, _glow(Color(1.0, 0.18, 0.35)), Vector3(0, 0.15, 0)).scale.y = 0.1
	var label := Label3D.new()
	label.text = str(b.name).to_upper()
	label.position.y = 3.6
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 96
	label.pixel_size = 0.005
	label.outline_size = 28
	label.modulate = Color(1.0, 0.82, 0.55)
	label.outline_modulate = Color(0.06, 0.0, 0.08)
	label.visibility_range_end = 60.0
	node.add_child(label)
	_light(node, Color(1.0, 0.25, 0.4), 2.5, 9.0, 2.0)
	b.node = node

# ---- the party ----
func teleport(to: Vector3, yaw: float) -> void:
	at = _ground(to.x, to.z)
	cam_yaw = yaw
	cam_now = cam_dist
	trail = [at]
	var back := Vector3(sin(yaw), 0, cos(yaw))
	var k := 0
	for i in party.size():
		var p := at
		if i != int(state.leader):
			k += 1
			p = land.walk(at, back * 1.3 * k + back.cross(Vector3.UP) * (0.9 if k == 1 else -0.9))
		party[i].position = p
		yaws[i] = yaw + PI
		party[i].rotation.y = yaws[i]
	scenery.grass_at = Vector2(1e9, 0)
	_camera(1.0, true)

func swap_leader() -> void:
	state.leader = (int(state.leader) + 1) % party.size()
	at = party[state.leader].position
	trail = [at]
	hud.toast(str(Game.ROSTER[state.leader][0]).capitalize() + " vai à frente", 1.6)
	Snd.play("ui_ok", 0.5, 0.0)

## push: where the player wants to go, relative to the camera (length up to 1)
func walk(push: Vector2, fast: bool, dt: float) -> void:
	var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var wish := (fwd * -push.y + fwd.cross(Vector3.UP) * push.x).limit_length(1.0)
	var lead := int(state.leader)
	var before := at
	if wish.length() > 0.1:
		at = land.walk(at, wish * (SPRINT if fast else RUN) * dt)
		yaws[lead] = lerp_angle(yaws[lead], atan2(wish.x, wish.z), 1.0 - exp(-14.0 * dt))
	party[lead].position = at
	_animate(lead, Vector2(at.x - before.x, at.z - before.z).length() / maxf(dt, 0.001))
	if trail.is_empty() or trail[-1].distance_to(at) > 0.5:
		trail.append(at)
		if trail.size() > 24:
			trail.pop_front()
	var k := 0
	for i in party.size():
		if i == lead:
			continue
		k += 1
		var f := party[i]
		# the point of the leader's path this far behind them
		var want := at
		var left := 1.9 * k
		for n in range(trail.size() - 1, -1, -1):
			var d := want.distance_to(trail[n])
			if d >= left:
				want = want.lerp(trail[n], left / d)
				break
			left -= d
			want = trail[n]
		var to := want - f.position
		to.y = 0.0
		var was := f.position
		if f.position.distance_to(at) > 16.0:
			f.position = at
		elif to.length() > 0.35 and f.position.distance_to(at) > 1.4:
			f.position = land.walk(f.position, to.normalized() * minf(to.length(), (SPRINT + 2.0) * dt * clampf(to.length(), 0.3, 1.0)))
			yaws[i] = lerp_angle(yaws[i], atan2(to.x, to.z), 1.0 - exp(-10.0 * dt))
		_animate(i, Vector2(f.position.x - was.x, f.position.z - was.z).length() / maxf(dt, 0.001))

func _animate(i: int, speed: float) -> void:
	var f := party[i]
	f.rotation.y = yaws[i]
	var want := "run" if speed > 1.0 else "idle"
	if f.anim.current_animation != want and f.anim.has_animation(want):
		f.anim.play(want, 0.18)
	f.anim.speed_scale = clampf(speed / RUN, 0.55, 1.5) if speed > 1.0 else 1.0

func _camera(dt: float, snap := false) -> void:
	var pivot := at + Vector3(0, 1.55, 0)
	var dir := Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch))
	var reach := cam_dist
	for i in range(1, 17):
		var p := pivot + dir * cam_dist * i / 16.0
		if p.y < land.height(p.x, p.z) + 0.35 or land.inside(p.x, p.z, p.y - 0.4, 0.15):
			reach = maxf(1.4, cam_dist * (i - 1) / 16.0)
			break
	cam_now = reach if snap or reach < cam_now else lerpf(cam_now, reach, 1.0 - exp(-3.0 * dt))
	var want := pivot + dir * cam_now
	want.y = maxf(want.y, land.height(want.x, want.z) + 0.4)
	cam.position = want
	lamp.position = at + Vector3(0, 3.2, 0) + Vector3(dir.x, 0, dir.z) * 1.5
	cam.look_at(pivot + Vector3(0, 0.15, 0), Vector3.UP)
	RenderingServer.global_shader_parameter_set("focus_point", at + Vector3(0, 1.0, 0))

# ---- every frame ----
## nothing moves while something is being read, chosen or looked up
func held() -> bool:
	return menu_box != null or not hud.page.is_empty() or (map != null and map.is_full())

func _process(dt: float) -> void:
	clock += dt
	hud.step(dt)
	if not pending.is_empty():
		pending_t -= dt
		if pending_t <= 0.0:
			fight(pending)
		return
	var stop := held()
	grace -= dt
	var push := Vector2.ZERO
	if not stop:
		push = Input.get_vector("w_left", "w_right", "w_up", "w_down")
		cam_yaw = wrapf(cam_yaw - Input.get_axis("w_cam_left", "w_cam_right") * dt * 2.6, -PI, PI)
		cam_pitch = clampf(cam_pitch + Input.get_axis("w_cam_up", "w_cam_down") * dt * 1.6, -0.25, 1.15)
		walk(push, Input.is_action_pressed("w_run"), dt)
	_camera(dt)
	scenery.update_grass(at)
	if not stop:
		_roam(dt)
		_reach()
		_region()
		autosave -= dt
		if autosave <= 0.0:
			save()
	else:
		hud.prompt = ""
	for m: Dictionary in marks:
		if m.kind == "loot":
			m.node.rotation.y = clock * 1.6
	_tell_map()

func _near_camp() -> bool:
	for m: Dictionary in marks:
		if m.kind == "camp" and Vector2(at.x - m.at.x, at.z - m.at.z).length() < 12.0:
			return true
	return false

func _roam(dt: float) -> void:
	var caught := foes.step(dt, at, grace > 0.0 or _near_camp())
	if not caught.is_empty():
		ambush(foes.spec(caught))

func _reach() -> void:
	near = {}
	var best := 1e9
	for m: Dictionary in marks:
		var d := Vector2(at.x - m.at.x, at.z - m.at.z).length()
		if d < m.reach and d < best and absf(at.y - m.at.y) < 3.0:
			best = d
			near = m
	for b: Dictionary in great:
		if b.node == null:
			continue
		var to: Vector3 = at - b.at
		var d := Vector2(to.x, to.z).length()
		if d < 14.0:
			b.node.get_child(0).rotation.y = atan2(to.x, to.z)
		if d < 5.5 and d < best + 2.0 and absf(to.y) < 3.0:
			best = d
			near = {"kind": "boss", "boss": b, "label": "Desafiar " + b.name}
	hud.prompt = "" if near.is_empty() else "[E] / (A)   " + str(near.label)

## names the places as they are walked into
func _region() -> void:
	var here := ""
	for id: String in data.places:
		var p: Dictionary = data.places[id]
		if Vector2(at.x - p.x, at.z - p.z).length() < float(p.r) + 12.0:
			here = id
	if here != "" and here != region:
		hud.banner(WorldTexts.PLACES.get(here, here), WorldTexts.LINES.get(here, ""))
		if found("place:" + here):
			save()
	region = here
	for id: String in data.camps:
		var c: Array = data.camps[id].at
		if Vector2(at.x - c[0], at.z - c[1]).length() < 30.0:
			found("camp:" + id)
	for id: String in data.spots:
		var p: Array = data.spots[id]
		if Vector2(at.x - p[0], at.z - p[1]).length() < 14.0:
			found("spot:" + id)

## true the first time
func found(id: String) -> bool:
	if id in state.found:
		return false
	state.found.append(id)
	return true

func map_state() -> Dictionary:
	var list := []
	for b: Dictionary in great:
		list.append({"id": b.id, "pos": b.at, "done": b.id in state.bosses, "name": b.name})
	var out := {"found": state.found, "cleared": state.cleared + state.bosses, "bosses": list, "player_yaw": float(yaws[int(state.leader)]) + PI}
	if not _seen_sent:
		out.seen = state.seen
	return out

func _tell_map() -> void:
	if map == null:
		return
	map.update_state(at, cam.rotation.y, map_state())
	_seen_sent = true

func save() -> void:
	autosave = 30.0
	state.pos = [snappedf(at.x, 0.01), snappedf(at.z, 0.01)]
	state.cam = cam_yaw
	if map != null and map.has_method("get_seen"):
		state.seen = map.get_seen()
	WorldSave.write(state)

# ---- doing things ----
func use() -> void:
	if near.is_empty():
		return
	match near.kind:
		"camp":
			rest(near.id)
		"loot":
			_take(near)
		"spot":
			var text: Array = WorldTexts.SPOTS[near.id]
			read(text[0], text[1])
			if near.id == "lookout":
				for id: String in data.places:
					found("place:" + id)
				save()
		"boss":
			var b: Dictionary = near.boss
			ambush({"id": b.id, "kind": "boss", "foe": b.foe, "name": b.name, "hp": b.hp, "arena": b.arena, "phases": PHASES.get(b.id, [])}, b.line)

func read(title: String, text: String) -> void:
	hud.page = [title, text]
	hud.prompt = ""
	Snd.play("ui", 0.6, 0.0)

func _take(m: Dictionary) -> void:
	var give: Dictionary = m.give
	var got := []
	if give.has("souls"):
		state.souls = int(state.souls) + int(give.souls)
		got.append("%d almas" % int(give.souls))
	for k: String in give.get("mats", {}):
		state.mats[k] = int(state.mats.get(k, 0)) + int(give.mats[k])
		got.append("%d de %s" % [int(give.mats[k]), WorldTexts.MATS.get(k, k)])
	if give.has("relic"):
		state.relics.append(give.relic)
		got.append("relíquia: " + WorldTexts.RELICS.get(give.relic, give.relic))
	if give.has("seed"):
		state.seeds = int(state.seeds) + int(give.seed)
		got.append("uma semente do cantil")
	if give.has("pts"):
		state.points = int(state.points) + int(give.pts)
		got.append("%d ponto de árvore" % int(give.pts))
	if give.has("note"):
		state.notes.append(give.note)
		var text: Array = WorldTexts.NOTES.get(give.note, ["Um bilhete", "A tinta se apagou."])
		read(text[0], text[1])
	if not got.is_empty():
		hud.toast("Você pegou " + ", ".join(got))
		Snd.play("ui_ok", 0.7, 0.0)
	state.loot.append(m.id)
	m.node.queue_free()
	marks.erase(m)
	near = {}
	save()

## resting puts the bands that come back on their feet again
func rest(id: String) -> void:
	state.camp = id
	if id not in state.camps:
		state.camps.append(id)
	found("camp:" + id)
	var stays := foes.groups.filter(func(g): return g.once).map(func(g): return g.id)
	state.cleared = state.cleared.filter(func(g): return g in stays)
	save()
	Snd.play("aura", 0.6, 0.0)
	var items := []
	for other: String in state.camps:
		if other != id:
			items.append(["Viajar: " + WorldTexts.CAMPS.get(other, other), _travel.bind(other)])
	items.append(["Levantar", close_menu])
	open_menu(WorldTexts.CAMPS.get(id, "Acampamento"), "Jogo salvo. Os bandos voltaram a rondar.", items)

func _travel(id: String) -> void:
	close_menu()
	var c: Dictionary = data.camps[id]
	teleport(Vector3(c.at[0], 0, c.at[1]), float(c.yaw) + PI)
	state.camp = id
	for g: Dictionary in foes.groups:
		foes.free_bodies(g)
	hud.black = 1.0
	grace = 2.0
	save()

# ---- menus ----
func open_menu(title: String, note: String, items: Array) -> void:
	close_menu(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu_box = ColorRect.new()
	menu_box.color = Color(0.02, 0.0, 0.05, 0.6)
	menu_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.get_parent().add_child(menu_box)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_box.add_child(centre)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(720, 0)
	box.add_theme_constant_override("separation", 8)
	centre.add_child(box)
	for row: Array in [[title, 48, Color(1.0, 0.82, 0.5)], [note, 22, Color(0.85, 0.8, 0.95)]]:
		var l := Label.new()
		l.text = row[0]
		l.add_theme_font_size_override("font_size", row[1])
		l.add_theme_color_override("font_color", row[2])
		l.add_theme_color_override("font_outline_color", Color(0.04, 0.0, 0.07))
		l.add_theme_constant_override("outline_size", 8)
		box.add_child(l)
	var first: Button = null
	for item: Array in items:
		var b := Button.new()
		b.text = item[0]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 26)
		b.pressed.connect(func():
			Snd.play("ui_ok", 0.5, 0.0)
			(item[1] as Callable).call())
		b.mouse_entered.connect(b.grab_focus)
		box.add_child(b)
		if first == null:
			first = b
	first.grab_focus()

func close_menu(recapture := true) -> void:
	if menu_box != null:
		menu_box.queue_free()
		menu_box = null
		if recapture:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func pause_menu() -> void:
	var items := [["Continuar", close_menu]]
	if map != null:
		items.append(["Mapa", func():
			close_menu()
			map.toggle_full()])
	items.append(["Salvar e voltar ao menu", leave])
	items.append(["Recomeçar a jornada", func():
		open_menu("RECOMEÇAR?", "Tudo o que foi achado e vencido no mundo aberto se perde.", [["Não, continuar", close_menu], ["Sim, recomeçar", restart]])])
	open_menu("PAUSA", "Almas %d   Relíquias %d   Sementes %d" % [int(state.souls), state.relics.size(), int(state.seeds)], items)

func leave() -> void:
	save()
	Game.setup.menu = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_parent().add_child(Menu.new())
	queue_free()

func restart() -> void:
	WorldSave.write(WorldSave.fresh())
	var again := World.new()
	var home := get_parent()
	home.remove_child(self)
	home.add_child(again)
	queue_free()

func _unhandled_input(e: InputEvent) -> void:
	if not pending.is_empty():
		return
	if map != null and map.is_full():
		if e.is_action_pressed("w_map") or e.is_action_pressed("w_pause") or e.is_action_pressed("w_back"):
			map.toggle_full()
		return
	if menu_box != null:
		if e.is_action_pressed("w_pause") or e.is_action_pressed("w_back"):
			close_menu()
		return
	if not hud.page.is_empty():
		if e.is_action_pressed("w_use") or e.is_action_pressed("w_back") or e.is_action_pressed("w_pause"):
			hud.page = []
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw = wrapf(cam_yaw - e.relative.x * 0.004, -PI, PI)
		cam_pitch = clampf(cam_pitch + e.relative.y * 0.003, -0.25, 1.15)
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = maxf(3.5, cam_dist - 0.6)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = minf(12.0, cam_dist + 0.6)
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if e.is_action_pressed("w_use"):
		use()
	elif e.is_action_pressed("w_swap"):
		swap_leader()
	elif e.is_action_pressed("w_map"):
		if map != null:
			map.toggle_full()
		else:
			hud.toast("O mapa ainda não está disponível")
	elif e.is_action_pressed("w_pause"):
		pause_menu()

# ---- fights ----
## the moment before: a flash and the name, then the fight
func ambush(spec: Dictionary, line := "") -> void:
	if not pending.is_empty():
		return
	if not spec.has("arena"):
		spec.arena = arena_at(at)
	pending = spec
	pending_t = 0.9
	hud.flash = 1.0
	hud.prompt = ""
	hud.banner(str(spec.name).to_upper(), line, 1.0)
	Snd.play("vs", 0.8, 0.0)
	save()

func arena_at(p: Vector3) -> String:
	for row: Array in [["farm", "village"], ["castle", "keep"], ["snow", "snow"], ["city", "city"], ["tree", "crypt"], ["tower", "courtyard"], ["oak", "woods"], ["shrine", "styx"]]:
		var place: Dictionary = data.places[row[0]]
		if Vector2(p.x - place.x, p.z - place.z).length() < float(place.r) + 30.0:
			return row[1]
	return "heights" if p.z > 500.0 else "bloodwood"

func fight(spec: Dictionary) -> WorldTrip:
	pending = {}
	var trip := WorldTrip.new()
	trip.begin(self, spec)
	return trip

func came_back(spec: Dictionary, result: String) -> void:
	_seen_sent = false
	cam.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Snd.music("menu")
	hud.black = 1.0
	hud.flash = 0.0
	hud.title_t = 0.0
	grace = 4.0
	for g: Dictionary in foes.groups:
		foes.free_bodies(g)
	match result:
		"win":
			var souls := int(float(spec.hp) / 20.0)
			state.souls = int(state.souls) + souls
			if spec.kind == "boss":
				state.bosses.append(spec.id)
				for b: Dictionary in great:
					if b.id == spec.id and b.node != null:
						b.node.queue_free()
						b.node = null
				hud.banner("VITÓRIA", "%s foi vencido. +%d almas" % [spec.name, souls])
			else:
				state.cleared.append(spec.id)
				hud.toast("Bando derrotado. +%d almas" % souls)
		"lose":
			var c: Dictionary = data.camps[state.camp if data.camps.has(state.camp) else "start"]
			teleport(Vector3(c.at[0], 0, c.at[1]), float(c.yaw) + PI)
			hud.banner("OS TRÊS CAÍRAM", "Vocês acordam junto à fogueira.")
		_:
			teleport(at, cam_yaw)
			hud.toast("Vocês fugiram")
	save()

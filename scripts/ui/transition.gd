class_name Transition
extends CanvasLayer
# Troca de cena atrás de cortes de tinta, com tela de carregamento quando há uma luta a montar.
# Use: Transition.go(func(): ..., {"title": ..., "sub": ..., "tip": ..., "load": [caminhos]})
# Sem tela (testes), a troca é imediata.

const COVER := 0.24

## null: decided by the display; a test sets false to see it run headless
static var instant: Variant = null
static var _one: Transition

var art: Art
var k := 0.0            # 0 clear, 1 covered
var stage := ""         # "", cover, load, swap, reveal
var change: Callable
var card := {}
var shown := 0.0        # seconds the loading card has been up
var frames := 0
var held: Array = []    # resources fetched ahead, kept until the new scene has them
var progress := 0.0

class Art extends Control:
	var t: Transition

	func _draw() -> void:
		var s := size
		if t.stage == "":
			return
		var n := 7
		for i in n:
			var d := clampf(t.k * 1.5 - i * 0.5 / n, 0.0, 1.0)
			var e := d * d * (3.0 - 2.0 * d)
			var h := s.y / n + 2.0
			var w := (s.x + h * 1.2) * e
			var left := i % 2 == 0
			if t.stage == "reveal":
				left = not left
			var x := -h * 0.6 if left else s.x + h * 0.6 - w
			UiKit.slab(self, Vector2(x - h * 0.3, i * h - 1.0), w, h, UiKit.INK, 0.6)
			if e > 0.02 and e < 0.98:
				UiKit.slab(self, Vector2(x + (w if left else -34.0) - h * 0.3, i * h - 1.0), 34, h, UiKit.RED, 0.6)
		if t.card.is_empty() or t.k < 0.98:
			return
		var time := Time.get_ticks_msec() * 0.001
		var mid := Vector2(s.x * 0.78, s.y * 0.42)
		for i in 24:
			var an := TAU * i / 24.0 + time * 0.25
			draw_colored_polygon(PackedVector2Array([mid + Vector2.from_angle(an) * 120.0, mid + Vector2.from_angle(an - 0.04) * 520.0, mid + Vector2.from_angle(an + 0.04) * 520.0]), Color(UiKit.RED, 0.12))
		for i in 4:
			var an := TAU * i / 4.0 + time * 1.6
			UiKit.stroke(self, mid + Vector2.from_angle(an) * 92.0, mid + Vector2.from_angle(an + 1.2) * 92.0, 22.0, UiKit.GOLD if i % 2 == 0 else UiKit.RED)
		UiKit.stroke(self, Vector2(-30, s.y * 0.5), Vector2(s.x * 0.7, s.y * 0.465), 34.0, UiKit.RED)
		UiKit.text(self, str(t.card.get("title", "")), Vector2(110, s.y * 0.44), 130, UiKit.PAPER, UiKit.title())
		UiKit.text(self, str(t.card.get("sub", "")), Vector2(118, s.y * 0.565), 40, UiKit.GOLD)
		if t.card.has("tip"):
			UiKit.text(self, "DICA", Vector2(118, s.y * 0.79), 26, UiKit.RED)
			draw_multiline_string(UiKit.body(), Vector2(118, s.y * 0.79 + 40), str(t.card.tip), HORIZONTAL_ALIGNMENT_LEFT, s.x * 0.6, 30, -1, UiKit.PAPER)
		UiKit.text(self, "CARREGANDO" + ".".repeat(1 + int(time * 3.0) % 3), Vector2(s.x - 470, s.y - 78), 30, UiKit.PAPER)
		UiKit.slab(self, Vector2(s.x - 470, s.y - 62), 390, 12, Color(1, 1, 1, 0.15))
		UiKit.slab(self, Vector2(s.x - 470, s.y - 62), 390 * t.progress, 12, UiKit.GOLD)

static func busy() -> bool:
	return _one != null and is_instance_valid(_one) and _one.stage != ""

static func node() -> Transition:
	if _one == null or not is_instance_valid(_one):
		_one = Transition.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(_one)
	return _one

static func go(to: Callable, info := {}) -> void:
	if busy():
		return
	var skip: bool = instant if instant != null else DisplayServer.get_name() == "headless"
	if skip:
		to.call()
		return
	var me := node()
	me.change = to
	me.card = info
	me.k = 0.0
	me.shown = 0.0
	me.progress = 0.0
	me.held.clear()
	me.stage = "cover"
	Snd.play("swing_heavy", 0.6, 0.0)

func _init() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	art = Art.new()
	art.t = self
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)

func _process(dt: float) -> void:
	if stage == "":
		return
	# the fight may have stopped or slowed the clock: this runs on the wall's
	var real := minf(dt / maxf(Engine.time_scale, 0.001), 0.05) if Engine.time_scale > 0.0 else 1.0 / 60.0
	art.mouse_filter = Control.MOUSE_FILTER_STOP
	match stage:
		"cover":
			k = minf(1.0, k + real / COVER)
			if k >= 1.0:
				stage = "load"
				for p: String in card.get("load", []):
					if ResourceLoader.exists(p):
						ResourceLoader.load_threaded_request(p)
		"load":
			shown += real
			var done := 0.0
			var paths: Array = card.get("load", []).filter(func(p): return ResourceLoader.exists(p))
			for p: String in paths:
				var part: Array = []
				var st := ResourceLoader.load_threaded_get_status(p, part)
				done += 1.0 if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS else float(part[0])
			progress = maxf(progress, 0.9 * (done / maxf(1.0, paths.size())))
			if done >= paths.size() and shown >= (0.6 if not card.is_empty() else 0.0):
				for p: String in paths:
					held.append(ResourceLoader.load_threaded_get(p))
				progress = 1.0
				stage = "swap"
				frames = 0
		"swap":
			# one drawn frame with the bar full, then the heavy work, then two to let it settle
			frames += 1
			if frames == 2:
				change.call()
			elif frames >= 4:
				stage = "reveal"
		"reveal":
			k = maxf(0.0, k - real / COVER)
			if k <= 0.0:
				stage = ""
				card = {}
				held.clear()
				art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.queue_redraw()

# nothing is pressed through the curtain
func _input(e: InputEvent) -> void:
	if stage != "" and stage != "reveal" and not e is InputEventMouseMotion:
		get_viewport().set_input_as_handled()

# ---- o que a tela de carregamento mostra ----
const TIPS := [
	"Brilho dourado se apara com {parry}. Círculo vermelho se esquiva com {dodge}.",
	"Um golpe que acerta cancela direto numa habilidade: {skill}, {skill2} ou {skill3}.",
	"Depois de dois golpes leves, {heavy} lança o inimigo para o alto. Continue no ar com {light}.",
	"No ar, {dodge} troca de lado e recomeça a sequência.",
	"Gaste a guarda do chefe até quebrar: {light} então executa.",
	"A barra cheia libera o supremo: {ult}.",
	"Troque de herói com {swap} quando a vida estiver baixa.",
	"A lista de golpes fica na pausa ({pause}).",
]

static func tip(i := -1) -> String:
	var t: String = TIPS[randi() % TIPS.size() if i < 0 else i % TIPS.size()]
	for a: String in Prompts.KEYS:
		t = t.replace("{%s}" % a, Prompts.key(a))
	return t

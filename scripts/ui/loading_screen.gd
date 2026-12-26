class_name LoadingScreen
extends Control

const UI := preload("res://scripts/ui/menu_ui.gd")
const Bindings := preload("res://scripts/progress/binds.gd")
const Wild := preload("res://scripts/progress/wild_save.gd")
const GearData := preload("res://scripts/progress/gear.gd")
const Icons := preload("res://scripts/ui/item_icons.gd")
const TIPS := [
	["A primeira esquiva", "A primeira esquiva é a que mais protege. Espere um segundo antes da próxima."],
	["Fôlego", "Cada esquiva seguida gasta mais estamina e protege menos."],
	["Golpes atrasados", "Alguns chefes seguram o golpe para pegar a esquiva adiantada. Espere o braço descer."],
	["Fuga demais", "Esquive o tempo todo e o chefe começa a perseguir você."],
	["Aparada perfeita", "Aperte {parry} logo antes do impacto para uma aparada perfeita."],
	["Quebra de guarda", "Apare várias vezes para encher a barra sob a vida dele. Cheia, a guarda quebra."],
	["Combos", "{light} é o golpe rápido, {heavy} o pesado. Os combos misturam os dois."],
	["A pausa no golpe", "{light}, {light}, uma pausa e {light}: o terceiro golpe muda."],
	["Passar a vez", "No meio de uma finalização, chame um parceiro: ele assume e continua o combo."],
	["Travar a mira", "{lock} trava a mira no oponente, ou solta."],
	["Aura", "Segure {charge} para carregar aura quando sobrar fôlego."],
	["O supremo", "O supremo exige o Zênite: com a aura cheia, segure {charge} e golpeie com {ult} antes que acabe."],
	["Seus botões", "Todos os botões podem ser trocados em Controles."],
	["Batalhas longas", "Perdeu uma batalha longa? Dá para tentar de novo da fase em que parou."],
]

var party: Array = Wild.TEAM
var tip_index := 0
var device := "kb"
var title: Label
var body: Label
var next_tip: Button
var _angle := 0.0


func _ready() -> void:
	var saved := Wild.load_save()
	var status := UI.box(self)
	UI.rect(status, 0.67, 0.10, 0.96, 0.42)
	var level := 1
	var hero: String = party[0] if not party.is_empty() else ""
	var attrs: Dictionary = saved.at.get(hero, {})
	for value in attrs.values():
		level += int(value)
	UI.label(status, "FRASCOS  %d/%d   ·   NÍVEL  %d" % [saved.flask, saved.flasks, level], 26, UI.INK)
	UI.label(status, "%d pontos   ·   %d almas" % [saved.pts, saved.souls], 22, UI.INK)
	var logo := UI.portrait(self, UI.LOGO)
	UI.rect(logo, 0.04, 0.68, 0.20, 0.92)
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; void fragment() { COLOR.rgb = vec3(dot(COLOR.rgb, vec3(0.299, 0.587, 0.114))); }"
	var material := ShaderMaterial.new()
	material.shader = shader
	logo.material = material
	for i in range(party.size()):
		var kit: Variant = GearData.loadout(party[i])
		if kit == null:
			continue
		var weapon := UI.portrait(self, "")
		weapon.texture = Icons.silhouette_for(GearData.ITEMS[kit.weapon].get("icon", kit.weapon))
		UI.rect(weapon, 0.11 + i * 0.10, 0.29, 0.23 + i * 0.10, 0.49)
	title = UI.label(self, "", 44, UI.INK)
	UI.rect(title, 0.42, 0.41, 0.94, 0.51)
	body = UI.label(self, "", 30)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.rect(body, 0.42, 0.53, 0.93, 0.71)
	next_tip = UI.button(self, "", advance_tip)
	UI.rect(next_tip, 0.42, 0.74, 0.60, 0.82)
	next_tip.grab_focus()
	_render_tip()


func advance_tip() -> void:
	tip_index = (tip_index + 1) % TIPS.size()
	_render_tip()


func _render_tip() -> void:
	var hints: Dictionary = Bindings.LABELS.get(device, Bindings.LABELS.kb)
	title.text = TIPS[tip_index][0]
	body.text = String(TIPS[tip_index][1]).format(hints)
	next_tip.text = ("Próxima dica   " + str(hints.get("confirm", ""))).strip_edges()


func _input(event: InputEvent) -> void:
	var from := UI.device(event, device)
	if from != device:
		device = from
		_render_tip()


func _process(delta: float) -> void:
	_angle = fmod(_angle + delta * 5.0, TAU)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0b0a0d"))
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, size.y * 0.50)), UI.PAPER)
	var center := size * Vector2(0.94, 0.90)
	for i in range(8):
		var theta := i * TAU / 8.0
		var alpha := (cos(theta - _angle) + 1.0) * 0.43 + 0.14
		draw_circle(center + Vector2.from_angle(theta) * 18.0, 3.8, Color(0.92, 0.88, 0.77, alpha))

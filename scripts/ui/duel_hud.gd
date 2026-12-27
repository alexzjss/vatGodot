extends CanvasLayer

const Defeat := preload("res://scripts/ui/gameover_screen.gd")
const Front := preload("res://scripts/ui/front.gd")
const Ink := preload("res://scripts/ui/ink_prompt.gd")
const Flask := preload("res://scripts/ui/flask_widget.gd")
const UI := preload("res://scripts/ui/menu_ui.gd")
const GearData := preload("res://scripts/progress/gear.gd")
const Items := preload("res://scripts/ui/item_icons.gd")
const Binds := preload("res://scripts/progress/binds.gd")
const Wild := preload("res://scripts/progress/wild_save.gd")
const PAD_SLOTS := ["light", "heavy", "parry"]

signal resume_requested
signal options_closed

var bars: Array[ProgressBar] = []
var phase: Label
var feedback: Label
var overlay: CenterContainer
var panel: VBoxContainer
var heading: Label
var resume: Button
var back: Button
var react_time := 0.0
var loadout_button: Button
var controls_button: Button
var options_button: Button
var defeat: Control
var ink: Ink
var flask: Flask
var skill_slots: HBoxContainer
var hero_id := "shinkai"
var objective_label: Label
var device := "kb"
var _hero_name: Label
var _slot_glyphs: Array[Label] = []
var _slot_icons: Array[TextureRect] = []
var _front: CanvasLayer
var _return_focus: Button


func _ready() -> void:
	var root := MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	root.add_theme_constant_override(&"margin_left", 48)
	root.add_theme_constant_override(&"margin_right", 48)
	root.add_theme_constant_override(&"margin_top", 36)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var row := HBoxContainer.new()
	root.add_child(row)
	var left := _column(row, false)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var right := _column(row, true)
	_hero_name = _label(left, "", 26)
	bars.append(_meter(left, Color("#9a3847"), 18))
	bars.append(_meter(left, Color("#688872"), 8))
	bars.append(_meter(left, Color("#647fa9"), 8))
	phase = _label(right, "CRONOS", 26)
	phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bars.append(_meter(right, Color("#9a3847"), 18))
	bars.append(_meter(right, Color("#caaa74"), 8))
	feedback = _label(left, "", 21)
	_build_combat_widgets()
	overlay = CenterContainer.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	panel = VBoxContainer.new()
	overlay.add_child(panel)
	heading = _label(panel, "", 44)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resume = Button.new()
	resume.text = "Continuar"
	panel.add_child(resume)
	resume.pressed.connect(func() -> void: resume_requested.emit())
	loadout_button = Button.new()
	loadout_button.text = "Ver equipamento"
	loadout_button.pressed.connect(_open.bind(&"equip", true))
	panel.add_child(loadout_button)
	controls_button = Button.new()
	controls_button.text = "Controles"
	controls_button.pressed.connect(_open.bind(&"controls", true))
	panel.add_child(controls_button)
	options_button = Button.new()
	options_button.text = "Opções"
	options_button.pressed.connect(_open.bind(&"options", true))
	panel.add_child(options_button)
	back = Button.new()
	back.text = "Voltar ao mundo" if Session.return_route == &"world" else "Voltar ao menu"
	back.pressed.connect(Session.return_after_encounter)
	panel.add_child(back)
	overlay.hide()


func _build_combat_widgets() -> void:
	var bottom := HBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_constant_override(&"separation", 18)
	add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bottom.offset_left = 48
	bottom.offset_top = -142
	flask = Flask.new()
	bottom.add_child(flask)
	if Session.encounter.get("mode") == &"wild":
		var saved := Wild.load_save()
		flask.set_flask(saved.flask, saved.flasks)
	skill_slots = HBoxContainer.new()
	skill_slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skill_slots.add_theme_constant_override(&"separation", 12)
	bottom.add_child(skill_slots)
	for i in range(GearData.ROOM.skills + 1):
		var slot := VBoxContainer.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.custom_minimum_size.x = 72
		skill_slots.add_child(slot)
		var icon := UI.portrait(slot, "")
		icon.custom_minimum_size = Vector2(64, 64)
		_slot_icons.append(icon)
		var glyph := _label(slot, "", 20)
		glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		glyph.add_theme_color_override(&"font_outline_color", Color("#0c0910"))
		glyph.add_theme_constant_override(&"outline_size", 6)
		_slot_glyphs.append(glyph)
	var party: Array = Session.encounter.get("party", [])
	set_hero(party[0] if not party.is_empty() else hero_id)
	ink = Ink.new()
	add_child(ink)
	ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func set_hero(id: String) -> void:
	hero_id = id
	if _hero_name == null:
		return
	var profile: Dictionary = GearData.HEROES.get(id, {})
	_hero_name.text = String(profile.get("name", id)).to_upper()
	var kit: Variant = GearData.loadout(id)
	for i in range(_slot_icons.size()):
		var item_id: Variant = null
		if kit != null:
			item_id = kit.skills[i] if i < GearData.ROOM.skills else kit.ult
		var item: Dictionary = GearData.ITEMS.get(item_id, {})
		_slot_icons[i].texture = Items.texture_for(item.get("icon", item_id if item_id != null else "none"))
		_slot_icons[i].modulate.a = 1.0 if item_id != null else 0.45
	_refresh_glyphs()


func update_objectives(objectives: Dictionary) -> void:
	if objectives.is_empty() and objective_label == null:
		return
	if objective_label == null:
		objective_label = Label.new()
		objective_label.add_theme_font_size_override(&"font_size", 24)
		add_child(objective_label)
		objective_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		objective_label.position = Vector2(48, 235)
	var lines := PackedStringArray()
	for key in objectives:
		var item: Dictionary = objectives[key]
		var caption := String(item.get("label", item.get("title", key)))
		if item.has("remaining"):
			caption += "  ·  %s" % item.remaining
		elif item.has("progress"):
			caption += "  ·  %d%%" % roundi(float(item.progress) * 100.0)
		lines.append(caption)
	objective_label.text = "\n".join(lines)
	objective_label.visible = not lines.is_empty()


func _input(event: InputEvent) -> void:
	var next := UI.device(event, device)
	if next != device:
		device = next
		_refresh_glyphs()


func _refresh_glyphs() -> void:
	var labels: Dictionary = Binds.LABELS[device]
	for i in range(_slot_glyphs.size()):
		var glyph: String = labels.get("ult", "")
		if i < GearData.ROOM.skills:
			if device in ["xbox", "ps"]:
				glyph = "%s + %s" % [labels.get("skill", "–"), labels.get(PAD_SLOTS[i], "–")]
			elif device == "touch":
				glyph = "%s %d" % [labels.get("slots", ""), i + 1]
			else:
				glyph = labels.get("slot%d" % i, "")
		_slot_glyphs[i].text = glyph
	flask.set_device(device)


func update_values(fight: RefCounted, dt: float) -> void:
	if hero_id != String(fight.active_hero_id):
		set_hero(String(fight.active_hero_id))
	var values := [fight.player_hp, fight.stamina, fight.aura, fight.boss_hp, fight.posture]
	var maxima := [fight.player_max, fight.rules.stamina.max, 100.0, fight.boss_max, fight.tune.boss.posture]
	for i in bars.size():
		bars[i].max_value = maxima[i]
		bars[i].value = values[i]
	var name_: String = fight.boss.entry.get("name", String(fight.boss.id))
	var phases := ["I", "II", "III", "IV"]
	var step: int = fight.phase
	phase.text = "%s  ·  %s" % [name_.to_upper(), phases[step] if step < phases.size() else str(step + 1)]
	if fight.boss.id == &"dummy":
		phase.text = "TREINO  ·  O boneco nunca revida"
	react_time = maxf(0, react_time - dt)
	if react_time <= 0:
		feedback.text = ""


func react(kind: StringName) -> void:
	match kind:
		&"perfect": feedback.text = "Aparo perfeito"
		&"break": feedback.text = "Postura quebrada"
		&"guard": feedback.text = "Defesa"
		_: return
	react_time = 0.85


func show_overlay(title: String, can_resume: bool) -> void:
	heading.text = title
	resume.visible = can_resume
	loadout_button.visible = can_resume
	controls_button.visible = can_resume
	options_button.visible = can_resume
	overlay.show()
	if can_resume:
		resume.grab_focus()
	else:
		back.grab_focus()


func blocks_pause_toggle() -> bool:
	if not is_instance_valid(_front) or _front.screen != &"controls":
		return false
	var controls: Control = _front.panel
	return controls.consume_capture_cancelled() or controls.listening


func hide_overlay() -> void:
	if is_instance_valid(_front):
		remove_child(_front)
		_front.queue_free()
		_front = null
	_refresh_glyphs()
	overlay.hide()


func show_defeat(hero_id: String) -> void:
	ink.clear()
	defeat = Defeat.new()
	defeat.hero_id = hero_id
	defeat.retry_requested.connect(Session.retry_encounter)
	defeat.equipment_requested.connect(_open.bind(&"equip", false))
	defeat.menu_requested.connect(Session.return_after_encounter)
	add_child(defeat)
	defeat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back = defeat.back_button


func _open(screen: StringName, view: bool) -> void:
	_return_focus = {&"equip": loadout_button, &"controls": controls_button, &"options": options_button}[screen]
	overlay.hide()
	if is_instance_valid(defeat):
		defeat.hide()
	_front = Front.new()
	_front.layer = layer + 1
	add_child(_front)
	var party: Array = Session.encounter.get("party", [hero_id])
	_front.open_screen(screen, {"view": view, "team": party, "hero": hero_id, "close": _close_front})


func _close_front() -> void:
	var closed_options: bool = _front.screen == &"options"
	remove_child(_front)
	_front.queue_free()
	_front = null
	if is_instance_valid(defeat):
		defeat.show()
		defeat.equip_button.grab_focus()
	else:
		overlay.show()
		_return_focus.grab_focus()
	set_hero(hero_id)
	if closed_options:
		options_closed.emit()


func _column(row: HBoxContainer, right: bool) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 370
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	if right:
		col.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(col)
	return col


func _label(parent: Control, value: String, font_size: int) -> Label:
	var node := Label.new()
	node.text = value
	node.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(node)
	return node


func _meter(parent: Control, color: Color, height: int) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.show_percentage = false
	meter.custom_minimum_size.y = height
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#302a30")
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	meter.add_theme_stylebox_override(&"background", bg)
	meter.add_theme_stylebox_override(&"fill", fill)
	parent.add_child(meter)
	return meter

extends CanvasLayer

signal resume_requested

var bars: Array[ProgressBar] = []
var hero_name: Label
var phase: Label
var feedback: Label
var overlay: CenterContainer
var panel: VBoxContainer
var heading: Label
var resume: Button
var back: Button
var react_time := 0.0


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
	hero_name = _label(left, "SHINKAI", 26)
	bars.append(_meter(left, Color("#9a3847"), 18))
	bars.append(_meter(left, Color("#688872"), 8))
	bars.append(_meter(left, Color("#647fa9"), 8))
	phase = _label(right, "CRONOS", 26)
	phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bars.append(_meter(right, Color("#9a3847"), 18))
	bars.append(_meter(right, Color("#caaa74"), 8))
	feedback = _label(left, "", 21)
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
	back = Button.new()
	back.text = "Voltar ao menu"
	back.pressed.connect(get_node("/root/Session").show_menu)
	panel.add_child(back)
	overlay.hide()


func update_values(fight: RefCounted, dt: float) -> void:
	hero_name.text = String(fight.active_hero_id).to_upper()
	var values := [fight.player_hp, fight.stamina, fight.aura, fight.boss_hp, fight.posture]
	var maxima := [fight.player_max, fight.rules.stamina.max, 100.0, fight.boss_max, fight.tune.boss.posture]
	for i in bars.size():
		bars[i].max_value = maxima[i]
		bars[i].value = values[i]
	var name_: String = fight.boss.entry.get("name", String(fight.boss.id))
	var phases := ["I", "II", "III", "IV"]
	var step: int = fight.phase
	phase.text = "%s  ·  %s" % [name_.to_upper(), phases[step] if step < phases.size() else str(step + 1)]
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
	overlay.show()
	if can_resume:
		resume.grab_focus()
	else:
		back.grab_focus()


func hide_overlay() -> void:
	overlay.hide()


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

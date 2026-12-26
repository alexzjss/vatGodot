extends RefCounted

const PAPER := Color("#ece1c7")
const INK := Color("#171419")
const GOLD := Color("#c7a574")
const LOGO := "src/ui/art/logo.webp"


static func asset(path: String) -> Texture2D:
	var full := Session.ASSETS + path
	return load(full) as Texture2D if ResourceLoader.exists(full, "Texture2D") else null


static func rect(node: Control, left: float, top: float, right: float, bottom: float) -> void:
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	node.anchor_left = left
	node.anchor_top = top
	node.anchor_right = right
	node.anchor_bottom = bottom


static func portrait(parent: Node, path: String) -> TextureRect:
	var node := TextureRect.new()
	node.texture = asset(path)
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


static func font(italic: bool = false) -> Font:
	var style := "italic" if italic else "normal"
	var path := Session.ASSETS + "fonts/eb-garamond/eb-garamond-latin-600-%s.woff2" % style
	return load(path) as Font if ResourceLoader.exists(path, "Font") else ThemeDB.fallback_font


static func box(parent: Node, horizontal: bool = false, separation: int = 10) -> BoxContainer:
	var node: BoxContainer = HBoxContainer.new() if horizontal else VBoxContainer.new()
	node.add_theme_constant_override(&"separation", separation)
	parent.add_child(node)
	return node


static func label(parent: Node, words: String, font_size: int = 24, color: Color = PAPER) -> Label:
	var node := Label.new()
	node.text = words
	node.add_theme_font_override(&"font", font())
	node.add_theme_font_size_override(&"font_size", font_size)
	node.add_theme_color_override(&"font_color", color)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


static func button(parent: Node, words: String, run: Callable, icon: Texture2D = null) -> Button:
	var node := Button.new()
	node.text = words
	node.icon = icon
	node.add_theme_constant_override(&"icon_max_width", 44)
	node.custom_minimum_size.y = 44
	node.add_theme_font_override(&"font", font())
	node.add_theme_font_size_override(&"font_size", 25)
	node.add_theme_color_override(&"font_color", PAPER)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.09, 0.07, 0.09, 0.87)
	normal.set_content_margin_all(9)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.bg_color = Color(0.28, 0.21, 0.16, 0.96)
	focus.border_color = GOLD
	focus.set_border_width_all(1)
	for state in [&"normal", &"disabled", &"pressed"]:
		node.add_theme_stylebox_override(state, normal)
	for state in [&"focus", &"hover"]:
		node.add_theme_stylebox_override(state, focus)
	node.pressed.connect(run)
	parent.add_child(node)
	return node


static func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


static func scroll(parent: Node) -> VBoxContainer:
	var frame := ScrollContainer.new()
	frame.follow_focus = true
	frame.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(frame)
	var rows := box(frame)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return rows


static func device(event: InputEvent, current: String) -> String:
	if event is InputEventJoypadButton and event.pressed:
		var joy := Input.get_joy_name(event.device).to_lower()
		return "ps" if "playstation" in joy or "dualsense" in joy or "dualshock" in joy else "xbox"
	if (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
		return "kb"
	if event is InputEventScreenTouch and event.pressed:
		return "touch"
	return current


static func weapon_card(parent: Node, stats: Dictionary) -> void:
	for key in stats:
		var bar := ProgressBar.new()
		label(parent, {"damage": "Dano", "speed": "Velocidade", "reach": "Alcance",
			"guard": "Postura", "charged": "Carregado"}.get(key, key), 20)
		bar.value = stats[key]
		bar.show_percentage = false
		bar.custom_minimum_size.y = 8
		parent.add_child(bar)

extends CanvasLayer

var confirm: Button
var trio: Button
var art: TextureRect


func _ready() -> void:
	var page := ColorRect.new()
	page.color = Color("#141218")
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(page)
	art = TextureRect.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	var is_title := Session.route == &"title"
	_load_art(art, "fighters/shinkai/splash.webp" if is_title else "fighters/menu.webp")
	art.modulate = Color("#b4a7a4") if is_title else Color("#ddd1ba")
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.04, 0.045, 0.35)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var logo := TextureRect.new()
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	logo.anchor_left = 0.25 if is_title else 0.06
	logo.anchor_right = 0.75 if is_title else 0.36
	logo.anchor_top = 0.16 if is_title else 0.07
	logo.anchor_bottom = 0.44 if is_title else 0.25
	_load_art(logo, "src/ui/art/logo.webp")
	add_child(logo)
	confirm = Button.new()
	confirm.name = &"Confirm"
	confirm.text = "Pressione para começar" if is_title else "Duelo solo   ›"
	confirm.add_theme_font_size_override(&"font_size", 38)
	confirm.flat = true
	confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirm.anchor_left = 0.34 if is_title else 0.68
	confirm.anchor_right = 0.66 if is_title else 0.92
	confirm.anchor_top = 0.78 if is_title else 0.43
	confirm.anchor_bottom = 0.87 if is_title else 0.55
	confirm.pressed.connect(Session.show_menu if is_title else Session.start_duel)
	add_child(confirm)
	if is_title:
		confirm.grab_focus()
	else:
		trio = Button.new()
		trio.name = &"Trio"
		trio.text = "Duelo em trio   ›"
		trio.add_theme_font_size_override(&"font_size", 38)
		trio.flat = true
		trio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		trio.anchor_left = 0.62
		trio.anchor_right = 0.98
		trio.anchor_top = 0.62
		trio.anchor_bottom = 0.74
		trio.pressed.connect(Session.start_trio_duel)
		add_child(trio)
		trio.grab_focus()
		var detail := Label.new()
		detail.text = "Shinkai × Cronos · Pátio em ruínas"
		detail.add_theme_font_size_override(&"font_size", 24)
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		detail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		detail.anchor_left = 0.62
		detail.anchor_right = 0.98
		detail.anchor_top = 0.54
		detail.anchor_bottom = 0.58
		add_child(detail)


func _load_art(view: TextureRect, path: String) -> void:
	if ResourceLoader.exists(Session.ASSETS + path):
		view.texture = load(Session.ASSETS + path)

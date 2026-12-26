extends RefCounted

const ASSETS := "res://assets/generated/"
const FONT_FILES := {
	&"title": "grenze-gotisch/grenze-gotisch-latin-600-normal.woff2",
	&"words": "eb-garamond/eb-garamond-latin-500-normal.woff2",
	&"narration": "eb-garamond/eb-garamond-latin-500-italic.woff2",
	&"label": "barlow-condensed/barlow-condensed-latin-600-normal.woff2",
}


static func font(kind: StringName) -> Font:
	var path: String = ASSETS + "fonts/" + FONT_FILES[kind]
	return load(path) as Font if ResourceLoader.exists(path, "FontFile") else ThemeDB.fallback_font


static func texture(path: String) -> Texture2D:
	if not path.is_empty() and ResourceLoader.exists(ASSETS + path, "Texture2D"):
		return load(ASSETS + path) as Texture2D
	return null


static func label(text: String, kind: StringName, points: int) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_override(&"font", font(kind))
	result.add_theme_font_size_override(&"font_size", points)
	result.add_theme_color_override(&"font_color", Color("#f1eadd"))
	return result


static func button(text: String, action: Callable, points := 27) -> Button:
	var result := Button.new()
	result.text = text
	result.add_theme_font_override(&"font", font(&"label"))
	result.add_theme_font_size_override(&"font_size", points)
	result.pressed.connect(action)
	return result


static func place(control: Control, left: float, top: float, right: float, bottom: float) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.anchor_left = left
	control.anchor_top = top
	control.anchor_right = right
	control.anchor_bottom = bottom

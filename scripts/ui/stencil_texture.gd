extends RefCounted

const MEDAL := """
<circle cx="48" cy="48" r="46" fill="#ffffff" stroke="#000000" stroke-width="3"/>
<circle cx="48" cy="48" r="42.6" fill="none" stroke="#000000" stroke-width="1" stroke-dasharray="40 5 70 9 22 4"/>
<path fill="#000000" d="M12 30l4-6 5-3-4 5zM25 17l4-4 9-2-5 3zM67 82l7-5 3-1-4 5zM77 75l5-5 2-5-1 7zM17 72l3 3 6 3-2 1zM83 29l3 5-1 3zM39 86l5 1-2 1z"/>
"""


static func draw(art: String, transform: String, size: int, selected: bool) -> ImageTexture:
	if size <= 0:
		return null
	var content := MEDAL + '<g transform="%s">%s</g>' % [transform, art]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 96 96" fill="none">%s</svg>' % [size, size, content]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK:
		return null
	image.convert(Image.FORMAT_RGBA8)
	var pixels := image.get_data()
	for i in range(0, pixels.size(), 4):
		var tone := 255 if pixels[i] >= 128 else 0
		if selected:
			tone = 255 - tone
		pixels[i] = tone
		pixels[i + 1] = tone
		pixels[i + 2] = tone
	return ImageTexture.create_from_image(Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, pixels))

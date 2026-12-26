class_name UiMarks
extends RefCounted

const Stencil := preload("res://scripts/ui/stencil_texture.gd")
const DRAWING := "translate(9.6 9.6) scale(1.6)"
const ALIASES := {"bag": "pack", "hero": "heroes", "sword": "gear", "arrow": "level"}

# Caminhos vetoriais das marcas de src/ui/marks.js.
const ART := {
	"level": """
<path d="M24 4 42 23H31v9H17v-9H6zM17 37h14v7H17z"/>
""",
	"tree": """
<circle cx="24" cy="8" r="6"/>
<circle cx="10" cy="36" r="6"/>
<circle cx="38" cy="36" r="6"/>
<path d="M24 12v12L10 36M24 24l14 12" fill="none" stroke="#000000" stroke-width="3.6"/>
""",
	"gear": """
<path d="M43 4 40 17 20 36l-8-8L31 8z"/>
<path d="m7 25 16 16-3 3-6-5-7 6-4-4 6-7-5-6z"/>
""",
	"forge": """
<path d="M5 13h30v6c6 0 8-2 8-6h2c0 10-6 15-14 15l-2 6 7 10H10l7-10-2-7C9 26 5 20 5 13z"/>
""",
	"travel": """
<path fill-rule="evenodd" d="M24 3c9 0 15 7 15 15 0 11-15 27-15 27S9 29 9 18C9 10 15 3 24 3zm0 9a6 6 0 1 0 .1 0z"/>
""",
	"map": """
<path d="m4 10 12-5 16 6 12-5v32l-12 5-16-6-12 5zm12 0v22l16 6V16z"/>
""",
	"pack": """
<path fill-rule="evenodd" d="M16 10c0-9 16-9 16 0v2c8 2 11 8 11 18v11c0 2-2 3-4 3H9c-2 0-4-1-4-3V30c0-10 3-16 11-18zm4 1h8c0-4-8-4-8 0zm-7 17v5h22v-5z"/>
""",
	"morning": """
<circle cx="24" cy="30" r="10"/>
<path d="M4 40h40M24 6v9M7 16l7 6M41 16l-7 6" fill="none" stroke="#000000" stroke-width="3.6" stroke-linecap="round"/>
""",
	"dusk": """
<path d="M12 33a12 12 0 0 1 24 0z"/>
<path d="M4 37h40M10 43h28M24 8v11M19 14l5 6 5-6" fill="none" stroke="#000000" stroke-width="3.6" stroke-linecap="round"/>
""",
	"night": """
<path d="M30 4C16 6 6 16 7 27c1 12 13 18 24 16 6-1 10-4 13-8-12 3-24-4-24-16 0-7 4-12 10-15z"/>
<circle cx="37" cy="13" r="4"/>
""",
	"up": """
<path d="M10 4h20v8h-5V9H15v30h10v-3h5v8H10zM29 15l13 9-13 9v-6H20v-6h9z"/>
""",
	"back": """
<path d="M20 8 4 23l16 15v-9h9c7 0 11 3 13 11 3-17-6-24-22-24z"/>
""",
	"play": """
<path d="M11 6 41 24 11 42z"/>
""",
	"restart": """
<path d="M24 7a17 17 0 1 1-16 23l6-2a11 11 0 1 0 3-12l5 5H6V5l6 6a17 17 0 0 1 12-4z"/>
""",
	"heroes": """
<circle cx="17" cy="15" r="8"/>
<path d="M3 42c0-20 28-20 28 0z"/>
<circle cx="35" cy="18" r="6"/>
<path d="M33 29c9-1 13 5 13 13H35c0-6-1-10-2-13z"/>
""",
	"home": """
<path d="M3 23 24 5l21 18h-7v19H28V30h-8v12H10V23z"/>
""",
	"controls": """
<path fill-rule="evenodd" d="M14 12h20c9 0 13 22 9 26-3 3-8-3-11-7H16c-3 4-8 10-11 7-4-4 0-26 9-26zm0 6v4h-4v4h4v4h4v-4h4v-4h-4v-4zm18 1a3 3 0 1 0 .1 0zm5 6a3 3 0 1 0 .1 0z"/>
""",
	"options": """
<path fill-rule="evenodd" d="m21 3-1 6-5 2-5-4-5 6 4 5-2 5-5 1v7l6 1 2 4-3 6 6 5 5-4 4 2 1 5h7l1-6 4-2 5 3 5-6-4-5 2-5 5-1v-7l-6-1-2-4 3-5-6-5-5 4-4-2-1-5zm3 14a7 7 0 1 1-.1 0z"/>
""",
	"story": """
<path d="M4 9c8-4 14-3 19 2v30c-5-4-11-5-19-2zm40 0c-8-4-14-3-19 2v30c5-4 11-5 19-2z"/>
""",
	"wild": """
<path d="M3 41 17 14l8 14 5-8 15 21z"/>
<circle cx="36" cy="10" r="5"/>
""",
	"duel": """
<path d="m6 5 9 1 20 23 4-3 3 3-5 5 6 7-4 4-7-6-5 5-3-3 3-4L7 15zm36 0-9 1-8 9 6 7 10-8zM13 26l9 9 3-2 3 4-3 3-5-5-7 7-4-4 6-7-5-5 3-3z"/>
""",
	"training": """
<path fill-rule="evenodd" d="M24 3a21 21 0 1 1-.1 0zm0 6a15 15 0 1 0 .1 0zm0 7a8 8 0 1 1-.1 0z"/>
""",
	"ending": """
<path d="m24 3 6 14 15 1-12 10 4 16-13-9-13 9 4-16L3 18l15-1z"/>
""",
	"shake": """
<path d="M15 8h18v32H15zM4 15l5 5-5 5 5 5M44 15l-5 5 5 5-5 5" stroke="#000000" stroke-width="3" fill="none"/>
""",
	"flash": """
<path d="M29 3 9 27h12l-4 18 22-27H26z"/>
""",
	"camera": """
<path d="M4 14h9l4-6h14l4 6h9v27H4zm20 5a8 8 0 1 0 .1 0z" fill-rule="evenodd"/>
""",
	"rumble": """
<path d="M17 6h14v36H17zM4 16h4v16H4zm7-5h3v26h-3zm29 5h4v16h-4zm-6-5h3v26h-3z"/>
""",
	"sound": """
<path d="M5 17h9l12-11v36L14 31H5z"/>
<path d="M32 16c5 4 5 12 0 16M37 9c10 8 10 22 0 30" fill="none" stroke="#000000" stroke-width="3.6" stroke-linecap="round"/>
""",
	"music": """
<path d="M18 8 42 3v29a7 6 0 1 1-4-5V13l-16 3v21a7 6 0 1 1-4-5z"/>
""",
	"screen": """
<path fill-rule="evenodd" d="M3 7h42v28H3zm5 5v18h32V12zM16 39h16v5H16z"/>
""",
	"lock": """
<path fill-rule="evenodd" d="M14 20v-6c0-14 20-14 20 0v6h4v24H10V20zm5 0h10v-6c0-7-10-7-10 0z"/>
""",
	"power": """
<path d="M10 42 6 28l5-3 3 6V9h6v14h2V5h6v18h2V8h6v17h2V13h5v18l-7 13H16z"/>
""",
	"vigor": """
<path d="M24 43C4 30 3 20 5 14c4-10 15-9 19-1 4-8 15-9 19 1 2 6 1 16-19 29z"/>
""",
	"agility": """
<path d="M44 5C25 6 14 16 12 31L5 43l5 2 7-10c14 0 22-8 22-12h-9l12-6z"/>
""",
	"spirit": """
<path d="M25 3c2 10 14 14 14 27 0 9-7 15-15 15S9 39 9 30c0-7 4-11 7-14 0 5 2 7 4 8-1-9 1-15 5-21z"/>
""",
	"souls": """
<path d="M24 3c10 12 15 19 15 27a15 15 0 0 1-30 0c0-8 5-15 15-27z"/>
""",
	"note": """
<path fill-rule="evenodd" d="M9 4h22l9 9v31H9zm6 14v4h19v-4zm0 9v4h19v-4zm0 9v3h12v-3z"/>
""",
	"camp": """
<path d="M25 3c2 9 10 13 10 23 0 6-5 10-11 10-7 0-12-4-12-10 0-5 3-10 7-13-1 4 0 7 2 9-1-7 2-14 4-19zM9 37l30 6-1 4-30-6zM39 37 9 43l1 4 30-6z"/>
<path fill="#ffffff" d="M24 23c5 5 6 10 0 10-4 0-4-5 0-10z"/>
""",
	"shield": """
<path fill-rule="evenodd" d="M24 4 43 9v12c0 10-7 20-19 24C12 41 5 31 5 21V9zm0 5L10 13v9c0 8 5 15 14 19zm4 7v16l8-8z"/>
""",
}

static var _cache := {}


static func texture_for(mark_id: String, size: int = 48, selected: bool = false) -> ImageTexture:
	if size <= 0:
		return null
	var id: String = ALIASES.get(mark_id, mark_id)
	if not ART.has(id):
		id = "play"
	var key := Vector2i(size, int(selected))
	var variants: Dictionary = _cache.get_or_add(id, {})
	if not variants.has(key):
		variants[key] = Stencil.draw('<g fill="#000000">%s</g>' % ART[id], DRAWING, size, selected)
	return variants[key]

class_name Stage
extends Arena
# any arena of the game: the captured geometry, a sky and lights picked for its place, air full of things

var place := ""
# sky top, sky middle, horizon, fill light, moon strength, drifting motes
const MOODS := {
	"snow": [Color(0.03, 0.06, 0.12), Color(0.16, 0.25, 0.42), Color(0.55, 0.68, 0.85), Color(0.45, 0.55, 0.75), 1.3, Color(0.85, 0.92, 1.0)],
	"fire": [Color(0.04, 0.005, 0.01), Color(0.24, 0.03, 0.02), Color(0.75, 0.22, 0.05), Color(0.55, 0.28, 0.25), 0.9, Color(1.0, 0.35, 0.08)],
	"wood": [Color(0.005, 0.015, 0.02), Color(0.03, 0.08, 0.09), Color(0.12, 0.24, 0.2), Color(0.25, 0.4, 0.42), 1.2, Color(0.55, 1.0, 0.5)],
	"night": [Color(0.012, 0.01, 0.05), Color(0.10, 0.045, 0.19), Color(0.42, 0.10, 0.20), Color(0.34, 0.32, 0.6), 1.2, Color(0.4, 0.6, 1.0)],
	"dusk": [Color(0.04, 0.03, 0.10), Color(0.30, 0.12, 0.22), Color(0.95, 0.5, 0.22), Color(0.55, 0.42, 0.5), 1.4, Color(1.0, 0.7, 0.35)],
}
const PLACES := {
	"snow": ["icemine", "warcamp", "bridge", "heights", "snow", "dakota"],
	"fire": ["blaze", "den", "abyss", "redcoliseum", "throne", "hexspire", "parlor"],
	"wood": ["bloodwood", "blackwood", "woods", "swamp", "hudson", "mine", "cliffs"],
	"dusk": ["colosseum", "city", "kai", "roofs", "village", "camp", "gate", "pass", "stadium", "akademia"],
}

static func make(arena_name: String) -> Arena:
	if arena_name == "courtyard" or not FileAccess.file_exists("res://assets/arenas/%s.glb" % arena_name):
		return Arena.new()
	var s := Stage.new()
	s.place = arena_name
	return s

func _ready() -> void:
	rng.seed = hash(place)
	var mood := "night"
	for m: String in PLACES:
		if place in PLACES[m]:
			mood = m
	var c: Array = MOODS[mood]
	sky_top = c[0]
	sky_mid = c[1]
	sky_low = c[2]
	ambient = c[3]
	ambient_energy = 0.5
	moon_energy = c[4]
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/arenas.json"))
	radius = clampf(float(index.get(place, {}).get("radius", 13.0)), 8.0, 15.0)
	_sky()
	var model: Node3D = load("res://assets/arenas/%s.glb" % place).instantiate()
	add_child(model)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/stage.gdshader")
	mat.set_shader_parameter("ambient", ambient)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
	for i in 5:
		var a := TAU * (i + 0.3) / 5.0
		var l := OmniLight3D.new()
		l.position = Vector3(sin(a), 0, cos(a)) * (radius - 1.0) + Vector3(0, 2.6, 0)
		l.light_color = c[5].lerp(Color(1.0, 0.55, 0.25), 0.6 if i % 2 == 0 else 0.0)
		l.light_energy = 2.0
		l.omni_range = 9.0
		add_child(l)
		flickers.append([l, l.light_energy, rng.randf() * 9.0])
	sparks(Vector3(0, 1.5, 0), 300, c[5], Vector3(radius, 2.5, radius), 0.4, 7.0, 0.020)

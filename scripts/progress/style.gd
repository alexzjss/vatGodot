class_name Style
extends Object
# As animações de cada arma: o jogo web troca o estilo de luta junto com a arma, e tools/styles.mjs
# grava esses golpes, com a empunhadura certa, em assets/styles. Aqui eles tomam o lugar dos do herói.

static var _data := {}

static func data(key: String) -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/styles.json"))
	return _data.get(key, {})

## the clips of `key` (hero_weapon or hero_tool) over the ones this fighter has; his library is copied first,
## because every fighter made from the same model shares it
static func put(fig: Fighter, clips: Dictionary, key: String) -> Dictionary:
	var info := data(key)
	if info.is_empty():
		return clips
	var scene: Node = load("res://assets/styles/%s.glb" % key).instantiate()
	var from: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	var old := fig.anim.get_animation_library("")
	var lib := AnimationLibrary.new()
	for n in old.get_animation_list():
		lib.add_animation(n, old.get_animation(n))
	var out := clips.duplicate()
	for n in from.get_animation_list():
		var a := from.get_animation(n)
		if str(n) in ["idle", "run", "walk"]:
			a.loop_mode = Animation.LOOP_LINEAR
		if lib.has_animation(n):
			lib.remove_animation(n)
		lib.add_animation(n, a)
		out[str(n)] = info.clips.get(str(n), a.length)
	var playing := fig.anim.current_animation
	fig.anim.stop()
	fig.anim.remove_animation_library("")
	fig.anim.add_animation_library("", lib)
	if playing != "":
		fig.anim.play(playing)
	scene.free()
	return out

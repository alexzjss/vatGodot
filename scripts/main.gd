extends Node3D
# entry: the menu, a fight straight away (--foe= / --bot) or a posed scene for stills (--shot=)

func _ready() -> void:
	Pad.bind()
	Settings.load_file()
	Settings.apply(get_viewport())
	var fight: bool = not Game.setup.menu
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			var s := Showcase.new()
			s.shot = a.trim_prefix("--shot=")
			add_child(s)
			return
		if a.begins_with("--foe=") or a == "--bot":
			fight = true
	add_child(Game.new() if fight else Menu.new())

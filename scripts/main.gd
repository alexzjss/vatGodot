extends Node3D
# entry: the fight, or a posed scene for stills (--shot=wide|duel|hero|boss)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			var s := Showcase.new()
			s.shot = a.trim_prefix("--shot=")
			add_child(s)
			return
	add_child(Game.new())

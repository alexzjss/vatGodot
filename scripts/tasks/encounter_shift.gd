extends RefCounted

const REVIVE := 0.3


func shift(current: Dictionary, leg: Dictionary) -> Dictionary:
	var boss := StringName(leg.get("boss", current.get("boss", "")))
	var arena := StringName(leg.get("arena", ""))
	var hero: Dictionary = current.get("player", {})
	if boss == &"" or arena == &"" or hero.is_empty() or hero.get("max_hp", 0.0) < 1.0 or int(leg.get("at", 0)) < 0:
		return {}
	var next := current.duplicate(true)
	var checkpoint := leg.duplicate(true)
	checkpoint.boss = boss
	checkpoint.arena = arena
	if leg.has("mark"):
		next.mark = checkpoint.mark
	elif not leg.get("last", false):
		next.mark = checkpoint.duplicate(true)
	var player: Dictionary = next.player
	player.hp = clampf(player.hp, 1.0, player.max_hp)
	player.hp_ghost = player.hp
	player.position = Vector3(0.0, 0.0, 4.5)
	player.velocity = Vector3.ZERO
	player.yaw = PI
	var drop: bool = leg.get("drop", false) != false
	player.altitude = 13.0 if drop else 0.0
	player.vertical_speed = 0.0
	player.state = &"plunge" if drop else &"move"
	var changed := boss != StringName(current.get("boss", ""))
	var revived: Array[StringName] = []
	if changed or leg.get("next_bout", false):
		for ally: Dictionary in next.get("allies", []):
			if not ally.get("fell", false) or ally.get("story_removed", false):
				continue
			ally.hp = maxf(1.0, roundf(ally.max_hp * REVIVE))
			ally.fell = false
			revived.append(StringName(ally.id))
			next.get("down", []).erase(ally.id)
	next.merge({"boss": boss, "arena": arena, "leg": checkpoint, "phase": int(leg.get("at", 0)),
		"state": &"fight", "result": &"", "cinematic": true, "locked": true, "fated": false,
		"hitstop": 0.0, "hazards": [], "pending_input": {}, "revived": revived,
		"replace_boss": changed, "reset_tower": leg.has("task")}, true)
	return next

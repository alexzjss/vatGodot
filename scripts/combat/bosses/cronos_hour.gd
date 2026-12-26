extends RefCounted

var past: Array[Dictionary] = []
var past_time := 0.0
var turned := false
var owed := 0.0
var regained := 0.0


func reset() -> void:
	past.clear()
	past_time = 0.0
	turned = false
	owed = 0.0
	regained = 0.0


func before_step(boss, dt: float) -> void:
	if boss.phase != boss.final_phase() or turned or boss.last_stand.pending or boss.last_stand.used or boss.over or boss.cinematic:
		return
	var settings: Dictionary = boss.settings.TUNE.rewind
	past_time -= dt
	if past_time <= 0.0:
		past_time = 0.1
		past.append({"hp": boss.hp, "position": boss.position})
		if past.size() > settings.back * 10:
			past.pop_front()
	var lost: float = past[0].hp - boss.hp if not past.is_empty() else 0.0
	if boss.state == &"idle" and boss.hp < settings.at * boss.max_hp and lost > settings.least:
		turned = true
		owed = minf(settings.most, lost)
		regained = 0.0
		boss.start_attack(&"rewind")


func after_step(boss) -> void:
	if boss.state != &"attack" or boss.attack_id != &"rewind" or boss.over:
		return
	boss.velocity = Vector3.ZERO
	var end: float = boss.settings.TUNE.rewind.end
	var health := owed * smoothstep(0.5, end, boss.attack_time)
	if boss.attack_time < end:
		boss.hp = minf(boss.max_hp, boss.hp + health - regained)
		regained = health
	elif regained >= 0.0:
		regained = -1.0
		boss.publish(&"rewind_completed")


func interruptible(boss) -> bool:
	return boss.state == &"attack" and boss.attack_id == &"rewind" and boss.attack_time > 0.35 and boss.attack_time < boss.settings.TUNE.rewind.end


func stop(boss) -> void:
	boss.hp = maxf(1.0, boss.hp - maxf(0.0, regained))
	regained = -1.0
	boss.cut_attack()
	boss.set_state(&"recoil")
	boss.velocity = -boss.facing() * 6.0
	boss.posture = minf(99.0, boss.posture + boss.settings.TUNE.rewind.posture)
	boss.publish(&"rewind_interrupted")

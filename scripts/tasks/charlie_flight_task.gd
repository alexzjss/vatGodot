extends "task_base.gd"

const WING_HP := 1050.0
const LANDING_TIME := 5.5
const RIDE_TIME := 24.0
const BUSY := [&"broken", &"exec", &"execDown", &"scene", &"clash", &"rush", &"held"]
const READY := [&"move", &"attack", &"heavy", &"dodge", &"parry", &"charge", &"art", &"hurt", &"fall"]

var boss := {}
var player := {}
var stage := &"wing"
var wing_hp := WING_HP
var wing_max := WING_HP
var arena_y := 0.0
var scale := 1.0
var left := 0.0
var _age := 0.0
var _beaten := false


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	boss = {}
	player = {}
	stage = &"wing"
	wing_hp = WING_HP
	wing_max = WING_HP
	arena_y = 0.0
	scale = 1.0
	left = 0.0
	_age = 0.0
	_beaten = false
	_update_objective()


func on_damage(target: StringName, amount: float, details := {}) -> void:
	super.on_damage(target, amount, details)
	if is_finished() or amount <= 0.0 or stage != &"wing":
		return
	if target == &"charlie" or (target == &"trovao" and boss.get("mounted", false)
		and details.get("applied", true)):
		wing_hp = maxf(0.0, wing_hp - amount)
		_update_objective()


func on_kill(target: StringName, details := {}) -> void:
	super.on_kill(target, details)
	if target == &"trovao" and not is_finished():
		finish(&"victory")


func mount() -> bool:
	if stage != &"felled" or is_finished() or context.get("cinematic", false):
		return false
	var player_at: Vector3 = player.get("position", Vector3.ZERO)
	var boss_at: Vector3 = boss.get("position", Vector3.ZERO)
	if Vector2(player_at.x - boss_at.x, player_at.z - boss_at.z).length() >= 6.5:
		return false
	left = RIDE_TIME
	_beaten = false
	_enter(&"climb")
	return true


func _on_step(dt: float) -> void:
	_age += dt
	var boss_state: StringName = boss.get("state", &"idle")
	match stage:
		&"wing":
			if wing_hp <= 0.0 and boss.get("ridden", false) and boss.get("mounted", false) and boss.get("mount", 0.0) >= 1.0 and not boss.get("invulnerable", false) and not context.get("cinematic", false) and boss_state in [&"idle", &"attack", &"recoil"]:
				_enter(&"felled")
		&"felled":
			if _age > LANDING_TIME and not context.get("cinematic", false):
				_recover(0.55)
		&"climb":
			scale = lerpf(1.0, 4.6, smoothstep(0.75, 1.9, _age))
			arena_y = -58.0 * pow(smoothstep(0.8, 3.0, _age), 1.4)
			if _age > 3.3:
				_enter(&"ride")
		&"ride":
			if not context.get("cinematic", false) and not context.get("duel_busy", false):
				left = maxf(0.0, left - dt)
				_beaten = _beaten or boss.get("hp", INF) <= 1.5
				if (left <= 0.0 or _beaten) and boss_state not in BUSY and boss.get("altitude", 0.0) < 0.1 and player.get("altitude", 0.0) < 0.1 and player.get("state", &"move") in READY:
					_enter(&"fall")
		&"fall":
			scale = lerpf(4.6, 1.0, smoothstep(0.4, 1.6, _age))
			arena_y = -58.0 * (1.0 - smoothstep(0.25, 1.6, _age))
			if _age >= 2.1 and boss.get("altitude", 0.0) <= 0.0 and player.get("altitude", 0.0) <= 0.0:
				_recover(1.0)
				if _beaten:
					emit_feedback(&"rider_yield")
	_update_objective()


func _recover(hp_fraction: float) -> void:
	wing_max = minf(WING_HP * 2.0, wing_max * 1.25)
	wing_hp = wing_max * hp_fraction
	_enter(&"wing")


func _enter(next: StringName) -> void:
	stage = next
	_age = 0.0
	emit_feedback(&"charlie_stage", {"stage": stage})
	_update_objective()


func _update_objective() -> void:
	var riding := stage in [&"climb", &"ride", &"fall"]
	hud.cinematic = stage in [&"climb", &"fall"]
	set_objective(&"charlie", {"label": "Charlie", "stage": stage,
		"progress": left / RIDE_TIME if riding else wing_hp / wing_max,
		"arena_y": arena_y, "scale": scale, "arena_radius": 5.2 if stage == &"ride" else 0.0})

class_name Actor
extends Node3D
# what heroes and bosses share: a body, a state with its own clock, knockback and arena walls

var fig: Fighter
var game: Node
var st := "idle"
var move := ""   # the animation of the present state; the player forgets it once it ends
var t := 0.0
var vel := Vector3.ZERO
var yaw := 0.0
var hp := 100.0
var max_hp := 100.0
var clips := {}

func setup(id: String, rim: Color, g: Node, info: Dictionary) -> void:
	game = g
	clips = info.clips
	fig = Fighter.make(id, rim)
	add_child(fig)

func length(n: String) -> float:
	return float(clips.get(n, 0.5))

func set_state(s: String, clip := "", blend := 0.07, speed := 1.0) -> void:
	st = s
	t = 0.0
	if clip != "" and fig.anim.has_animation(clip):
		move = clip
		if fig.anim.current_animation == clip:
			fig.anim.stop(true)
		fig.anim.play(clip, blend, speed)

func loop(n: String, speed := 1.0) -> void:
	if fig.anim.current_animation != n and fig.anim.has_animation(n):
		fig.anim.play(n, 0.18)
	fig.anim.speed_scale = speed

func flat(to: Vector3) -> Vector3:
	var d := to - position
	d.y = 0.0
	return d

func face(dir: Vector3, dt: float, rate := 16.0) -> void:
	if dir.length_squared() > 0.001:
		yaw = lerp_angle(yaw, atan2(dir.x, dir.z), 1.0 - exp(-rate * dt))
	fig.rotation.y = yaw

func forward() -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))

func slide(dt: float) -> void:
	position += vel * dt
	vel *= exp(-9.0 * dt)
	var d := Vector2(position.x, position.z)
	if d.length() > game.arena.radius - 1.2:
		d = d.normalized() * (game.arena.radius - 1.2)
		position.x = d.x
		position.z = d.y

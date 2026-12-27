extends RefCounted

const Land = preload("res://scripts/world/land.gd")
const Jump = preload("res://scripts/world/jump.gd")
const ROAM = {"trot": 5.5, "run": 9.0, "far_blur": 0.4}
const SWIM = {"from": 1.15, "to": 1.0, "speed": 2.4, "fast": 3.6}
const RIDE = {"walk": 9.5, "gallop": 15.5, "turn": 2.7, "jump": 9.0, "seat": 1.38}
const GLIDE = {"fall": 4.5, "ahead": 14.0, "speed": [11.0, 16.0, 6.5], "sink": [2.3, 6.0, 1.4], "turn": 1.9}

var swimming := false
var mounted := false
var iron := false
var gliding := false
var yaw := 0.0
var pace := 0.0
var horizontal := Vector3.ZERO
var vertical := 0.0
var coil := 0.0


static func water_at(x: float, z: float, zone: String = "land") -> float:
	return maxf(0.0, Land.WATER - Land.floor(x, z)) if zone == "land" and Land.wet(x, z) > 0.0 else 0.0


func water_check(depth: float, altitude: float) -> void:
	if swimming and (depth < SWIM.to or iron):
		swimming = false
	elif not swimming and not iron and not mounted and depth > SWIM.from and altitude <= depth - 0.9 and vertical <= 0:
		swimming = true
		gliding = false
		vertical = 0.0


func can_attack() -> bool:
	return not swimming and not mounted


func can_be_hit() -> bool:
	return not swimming


func step(dt: float, wish: Vector3, running: bool, grounded: bool, depth: float,
		jumping: bool, altitude: float, water_ahead: Callable, glide: bool = false, ahead_fall: float = 0.0) -> Vector3:
	water_check(depth, altitude)
	var moving := wish.length_squared() > 0.06
	var want := atan2(wish.x, wish.z) if moving else yaw
	if mounted:
		if moving:
			var old := yaw
			yaw = rotate_toward(yaw, want, RIDE.turn * (0.7 if pace > 11 else 1.0) * dt)
			if absf(angle_difference(old, want)) > 2.2:
				pace = lerpf(pace, 2.0, 1 - exp(-4.0 * dt))
		var top := (float(RIDE.gallop) if running else RIDE.walk * minf(1.0, wish.length())) if moving else 0.0
		pace = lerpf(pace, top, 1.0 - exp(-(1.5 if top > pace else 2.8) * dt))
		var direction := Vector3(sin(yaw), 0, cos(yaw))
		if grounded and water_ahead.call(direction * 1.6) > 0.95:
			pace = 0.0
		horizontal = direction * pace
	elif swimming:
		yaw = rotate_toward(yaw, want, 4 * dt)
		horizontal = horizontal.lerp(wish * (SWIM.fast if running else SWIM.speed), 1.0 - exp(-2.4 * dt))
		return horizontal
	else:
		if not gliding and glide and not grounded and altitude > 0.4 and vertical < -3.5 and maxf(altitude, ahead_fall) > GLIDE.fall:
			gliding = true
			pace = maxf(GLIDE.speed[0] * 0.7, horizontal.length())
		if gliding and grounded:
			gliding = false
		if gliding:
			var off := angle_difference(yaw, want)
			var grade := 2 if absf(off) > 2.4 else (1 if moving else 0)
			yaw = rotate_toward(yaw, want, GLIDE.turn * dt)
			pace = lerpf(pace, GLIDE.speed[grade], 1 - exp(-2.2 * dt))
			vertical = lerpf(vertical, -GLIDE.sink[grade], 1 - exp(-3.5 * dt))
			horizontal = Vector3(sin(yaw), 0, cos(yaw)) * pace
			return horizontal + Vector3.UP * vertical
		yaw = rotate_toward(yaw, want, 10 * dt)
		var speed: float = 3.0 if iron else (ROAM.run if running else ROAM.trot)
		var wade := 1.0 - 0.4 * clampf((depth - 0.25) / 0.9, 0, 1)
		horizontal = wish.limit_length() * speed * wade
	if grounded:
		vertical = 0.0
		if not iron and jumping and coil == 0.0:
			coil = Jump.COIL
		if coil > 0.0:
			coil = maxf(0.0, coil - dt)
			if coil == 0:
				vertical = RIDE.jump if mounted else Jump.UP
	else:
		coil = 0.0
		vertical = Jump.gravity(vertical, dt)
	return horizontal + Vector3.UP * vertical

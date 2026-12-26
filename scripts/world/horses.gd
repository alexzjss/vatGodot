extends RefCounted

const Data = preload("res://scripts/world/data.gd")
const Land = preload("res://scripts/world/land.gd")
const Travel = preload("res://scripts/world/travel.gd")
const LOST = Data.HORSES
const REACH = 2.3

var list: Array[Dictionary] = []
var ridden := -1
var called := -1
var last := -1


func _init() -> void:
	for i in LOST.size():
		var point: Array = LOST[i]
		list.append({"at": Vector3(point[0], Land.floor(point[0], point[1]), point[1]), "yaw": i * 2.4})


func near(p: Vector3) -> int:
	var closest := -1
	var distance := REACH
	for i in list.size():
		if i == ridden:
			continue
		var at: Vector3 = list[i].at
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d < distance:
			distance = d
			closest = i
	return closest


func call_horse(p: Vector3) -> bool:
	if ridden >= 0 or last < 0 or Travel.water_at(p.x, p.z) > 0.95:
		return false
	called = last
	return true


func mount(index: int, p: Vector3) -> bool:
	if ridden >= 0 or index < 0 or index != near(p) or Travel.water_at(p.x, p.z) > 0.95:
		return false
	ridden = index
	last = index
	called = -1
	return true


func dismount(p: Vector3, yaw: float) -> Vector3:
	if ridden < 0:
		return p
	list[ridden].at = p
	list[ridden].yaw = yaw
	ridden = -1
	return p + Vector3(cos(yaw), 0, -sin(yaw)) * 1.1


func step(dt: float, p: Vector3, yaw: float) -> void:
	if ridden >= 0:
		list[ridden].at = p
		list[ridden].yaw = yaw
		return
	if called < 0:
		return
	var at: Vector3 = list[called].at
	var goal := Vector3(p.x, at.y, p.z)
	var direction := (goal - at).normalized()
	var next := at.move_toward(goal, 9.5 * dt)
	if at.distance_to(goal) < REACH or Travel.water_at(next.x, next.z) > 0.95:
		called = -1
		return
	next.y = Land.floor(next.x, next.z)
	list[called].at = next
	list[called].yaw = atan2(direction.x, direction.z)

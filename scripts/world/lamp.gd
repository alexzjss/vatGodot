extends RefCounted

const REACH = 6.5
const PICKUP = 3.2
const COST = 0.0

var placed: Variant = null
var at := Vector3.ZERO
var on := false


func carried(hero: String, equipment: Array) -> bool:
	return hero == "thomas" and equipment.has("lampiao")


func use(hero: String, equipment: Array, p: Vector3) -> bool:
	if not carried(hero, equipment):
		return false
	if placed != null:
		if Vector2(p.x - placed.x, p.z - placed.z).length() > PICKUP:
			return false
		placed = null
	else:
		placed = p
	step(hero, equipment, p)
	return true


func home() -> void:
	placed = null
	on = false


func step(hero: String, equipment: Array, p: Vector3) -> void:
	at = p if placed == null else placed
	on = placed != null or carried(hero, equipment)


func lit(p: Vector3) -> bool:
	return on and Vector2(p.x - at.x, p.z - at.z).length() < REACH - 0.3

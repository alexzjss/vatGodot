extends "res://scripts/world/chapterspots_data.gd"

const Great = preload("res://scripts/world/great.gd")
const Regions = preload("res://scripts/world/regions.gd")

const HOURS := {"pro-shinkai": 0.47, "door": 0.92, "norte": 0.62, "sol": 0.45,
	"vale": 0.97, "pecado": 0.93, "serraria": 0.70, "venganza": 0.55, "ouroboros": 0.98}


static func at_bunker(id: String) -> bool:
	return id in BUNKER


static func start(id: String, zone: String, bunker: String) -> Vector3:
	if id == "pro-shinkai":
		var well: Dictionary = Great.DOMINO.well
		return Vector3(well.x, 0, well.z + 4.6) if zone == "domino" else Vector3.INF
	if zone != "land":
		return Vector3.INF
	if at_bunker(id):
		var cut: Dictionary = Regions.SPOTS.cut
		return Vector3(cut.x + 5.0, 0, cut.z + 3.0) if id == bunker else Vector3.INF
	var spot: Dictionary = CHAPTER_SPOTS.get(id, {})
	return Vector3(spot.x, 0, spot.z) if not spot.is_empty() else Vector3.INF


static func destination(id: String) -> Vector3:
	var spot: Dictionary = CHAPTER_SPOTS.get(id, {})
	return Vector3(spot.x, 0, spot.z) if not spot.is_empty() else Vector3.INF

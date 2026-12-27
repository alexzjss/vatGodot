extends RefCounted

const TINT := {
	"shinkai": "#d98b3a", "thomas": "#7fa85c", "mikhail": "#6f9fd0",
	"azazel": "#a8362c", "mamon": "#a8362c", "azrael": "#d9d2c2",
	"alfa": "#d9d2c2", "trovao": "#d8c27a", "duque": "#b9a4cf",
	"kaizerluz": "#e2a83c", "orion": "#9a6cff",
}


static func tint_of(who: StringName) -> Color:
	return Color(TINT.get(String(who).to_lower(), "#cdbfa8"))


static func brush(canvas: CanvasItem, points: PackedVector2Array, width: float, color: Color, seed_value: int, strands := 12) -> void:
	if points.size() < 2:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for strand in strands:
		var line := PackedVector2Array()
		var off := rng.randf_range(-0.50, 0.50) * width
		var start := rng.randi_range(0, points.size() / 6)
		var end := points.size() - rng.randi_range(0, points.size() / 6)
		for i in range(start, end):
			var direction := points[mini(points.size() - 1, i + 1)] - points[maxi(0, i - 1)]
			line.append(points[i] + direction.normalized().orthogonal() * (off + rng.randf_range(-0.06, 0.06) * width))
		var tint := color
		tint.a *= rng.randf_range(0.44, 0.93)
		canvas.draw_polyline(line, tint, maxf(1, width * rng.randf_range(0.07, 0.29)), true)

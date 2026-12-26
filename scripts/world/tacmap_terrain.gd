extends Node3D

const Land = preload("res://scripts/world/land.gd")
const Globe = preload("res://scripts/world/globe.gd")
const Lands = preload("res://scripts/world/lands.gd")
const Great = preload("res://scripts/world/great.gd")

const SEA := Color("#1f2830")
const WORLD := Rect2(Globe.WORLD.x0, Globe.WORLD.z0,
	Globe.WORLD.x1 - Globe.WORLD.x0, Globe.WORLD.z1 - Globe.WORLD.z0)
const ROOT_GRID := Vector2i(8, 4)
const KEEP := 110
const PALETTES := {
	"vento": [Color8(86, 88, 58), Color8(112, 102, 70), Color8(96, 84, 66)],
	"metal": [Color8(66, 78, 54), Color8(90, 90, 66), Color8(80, 74, 62)],
	"agua": [Color8(54, 80, 58), Color8(74, 90, 62), Color8(76, 80, 66)],
	"terra": [Color8(122, 100, 70), Color8(104, 76, 54), Color8(102, 76, 58)],
	"natureza": [Color8(60, 80, 46), Color8(86, 92, 52), Color8(86, 80, 58)],
	"fogo": [Color8(78, 58, 48), Color8(56, 46, 44), Color8(72, 48, 42)],
	"gelo": [Color8(160, 170, 176), Color8(190, 196, 202), Color8(120, 124, 132)],
}
const CHART := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 deep : source_color = vec4(0.122, 0.157, 0.188, 1.0);
uniform vec4 shelf : source_color = vec4(0.204, 0.275, 0.306, 1.0);
uniform vec4 coast : source_color = vec4(0.588, 0.643, 0.627, 1.0);
uniform vec4 lake : source_color = vec4(0.157, 0.243, 0.29, 1.0);
uniform sampler2D visited : filter_linear, repeat_disable;
uniform float fog_strength = 0.0;
uniform vec4 frame;
varying vec2 at;
varying vec2 water;
void vertex() {
	at = VERTEX.xz;
	water = UV;
}
void fragment() {
	float detail = sin(at.x * 0.17 + sin(at.y * 0.08)) * sin(at.y * 0.22) * 0.025;
	vec3 land = COLOR.rgb * (1.0 + detail);
	if (water.x < 0.0) {
		float d = -water.x;
		float off = abs(d - round(d / 85.0) * 85.0);
		float aa = max(fwidth(d), 1.0);
		float line = (1.0 - smoothstep(2.0, aa + 2.0, off)) * min(1.0, 48.0 / aa);
		float contour = step(42.5, d) * line * 0.28 * (1.0 - smoothstep(0.0, 700.0, d));
		land = mix(deep.rgb, shelf.rgb, 1.0 - smoothstep(0.0, 520.0, d));
		land = mix(land, coast.rgb, max(contour, 0.7 * (1.0 - smoothstep(1.0, aa + 5.0, d))));
	} else if (water.y < 0.0) {
		land = lake.rgb;
	}
	float known = texture(visited, (at - frame.xy) / frame.zw).r;
	ALBEDO = land * (1.0 - fog_strength * 0.62 * (1.0 - known));
}
"""

@export_range(4, 64) var subdivisions := 16
@export_range(0, 6) var detail_levels := 5
@export_range(1, 32) var tiles_per_frame := 2

var volumes: Node3D
var ready_tiles := 0
var _material: ShaderMaterial
var _tiles := {}
var _visible: Array[Dictionary] = []
var _wanted: Array[Vector3i] = []
var _clock := 0


func _ready() -> void:
	var shader := Shader.new()
	shader.code = CHART
	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter("frame", Vector4(WORLD.position.x, WORLD.position.y, WORLD.size.x, WORLD.size.y))
	var white := Image.create_empty(1, 1, false, Image.FORMAT_L8)
	white.fill(Color.WHITE)
	_material.set_shader_parameter("visited", ImageTexture.create_from_image(white))
	volumes = Great.map_volumes()
	add_child(volumes)


static func ground_height(x: float, z: float) -> float:
	return Land.ground(x, z)


static func surface_height(x: float, z: float) -> float:
	return maxf(0.0, ground_height(x, z) - Land.WATER)


static func coast_distance(x: float, z: float) -> float:
	return Globe.inland(x, z) if Globe.outside(x, z) else 200.0


static func _muted(color: Color, amount: float) -> Color:
	var gray := color.r * 0.3 + color.g * 0.55 + color.b * 0.15
	return Color(gray, gray, gray).lerp(color, 0.72) * Color(amount, amount, amount)


static func _palette(x: float, z: float) -> Array:
	var nation := Globe.nation_at(x, z) if Globe.outside(x, z) else "natureza"
	if nation != "natureza" or not Globe.outside(x, z):
		return PALETTES.get(nation, PALETTES.natureza)
	var skins := Lands.land_at(x, z)
	var colors := [Color.BLACK, Color.BLACK, Color.BLACK]
	var ids := Lands.TERRAS.keys()
	for i in skins.n:
		var land: Dictionary = Lands.TERRAS[ids[skins.i[i]]]
		var low := _muted(Color(land.skin[0]), 0.66)
		var high := _muted(Color(land.skin[1]), 0.66)
		for c in 3:
			colors[c] += [low, high, _muted(Color(land.skin[1]), 0.8)][c] * skins.w[i]
	for c in 3:
		colors[c].a = 1.0
	return colors


static func _color(x: float, z: float, y: float, coast: float, normal: Vector3, spacing: float) -> Color:
	if coast < 0.0 or y < Land.WATER:
		return SEA
	var palette := _palette(x, z)
	var grain := Land.vn(x / (spacing * 1.7), z / (spacing * 1.7)) - 0.5
	var color: Color = palette[0].lerp(palette[1], smoothstep(0.4, 0.66, Land.fbm(x * 0.006, z * 0.006)))
	color = color.lerp(palette[2], smoothstep(20, 46, y))
	color = color.lerp(Color8(128, 121, 110), smoothstep(52, 90, y))
	var wood := smoothstep(0.24, 0.5, Land.wood(x, z)) * (1.0 - smoothstep(48, 66, y))
	var snow := maxf(Land.cold(x, z), smoothstep(68, 96, y))
	color = color.lerp(Color8(62, 78, 74) if snow > 0.5 else Color8(30, 48, 32), wood * (0.7 + grain * 0.5))
	var slope := 1.0 - normal.y
	color = color.lerp(Color8(96, 90, 82), smoothstep(0.2, 0.52, slope) * 0.8)
	color = color.lerp(Color8(208, 214, 220), smoothstep(0.3, 0.85, snow - slope * 0.65) * 0.95)
	if Globe.outside(x, z):
		color = color.lerp(Color8(134, 122, 94), 0.7 * (1.0 - smoothstep(0, maxf(14, spacing * 3), coast)))
	var lit := normal.dot(Vector3(-0.55, 0.58, -0.6)) - 0.58
	color *= Color(1, 1, 1) * clampf(1.0 + lit * 0.85, 0.5, 1.5)
	var road := Land.road(x, z)
	var half := maxf(road.w * 0.5, spacing * 0.55)
	color = color.lerp(Color8(178, 162, 128), (1.0 - smoothstep(half * 0.6, half + spacing * 0.6, road.d)) * (0.45 if spacing > 20 else 0.85))
	var fleck := grain * 16.0 / 255.0
	return Color(clampf(color.r + fleck, 0, 1), clampf(color.g + fleck, 0, 1), clampf(color.b + fleck, 0, 1))


static func sample_tile(rect: Rect2, segments: int) -> Dictionary:
	segments = maxi(1, segments)
	var stride := segments + 1
	var count := stride * stride
	var ground := PackedFloat32Array()
	ground.resize(count)
	var vertices := PackedVector3Array()
	vertices.resize(count)
	var coast := PackedVector2Array()
	coast.resize(count)
	var colors := PackedColorArray()
	colors.resize(count)
	var indices := PackedInt32Array()
	var step := rect.size / segments
	for j in stride:
		for i in stride:
			var p := rect.position + Vector2(i, j) * step
			var idx := j * stride + i
			var y := ground_height(p.x, p.y)
			ground[idx] = y
			vertices[idx] = Vector3(p.x, maxf(0.0, y - Land.WATER), p.y)
			coast[idx] = Vector2(coast_distance(p.x, p.y), y - Land.WATER)
	for j in stride:
		for i in stride:
			var n := j * stride + i
			var left := ground[j * stride + maxi(0, i - 1)]
			var right := ground[j * stride + mini(segments, i + 1)]
			var top := ground[maxi(0, j - 1) * stride + i]
			var bottom := ground[mini(segments, j + 1) * stride + i]
			var spacing := maxf(step.x, step.y)
			var normal := Vector3((left - right) * 2.2 / step.x, 2, (top - bottom) * 2.2 / step.y).normalized()
			colors[n] = _color(vertices[n].x, vertices[n].z, ground[n], coast[n].x, normal, spacing)
			if j < segments and i < segments:
				indices.append_array([n, n + 1, n + stride, n + 1, n + stride + 1, n + stride])
	return {"ground": ground, "vertices": vertices, "coast": coast, "colors": colors, "indices": indices}


func _build(key: Vector3i) -> void:
	var rect := _rect(key)
	var tile := sample_tile(rect, subdivisions)
	var vertices: PackedVector3Array = tile.vertices.duplicate()
	var uv: PackedVector2Array = tile.coast.duplicate()
	var colors: PackedColorArray = tile.colors.duplicate()
	var indices: PackedInt32Array = tile.indices.duplicate()
	var stride := subdivisions + 1
	for edge in 4:
		var first := vertices.size()
		var rim := PackedInt32Array()
		for i in stride:
			var n: int = [i, i * stride + subdivisions, subdivisions * stride + i, i * stride][edge]
			rim.append(n)
			vertices.append(vertices[n] - Vector3.UP * 180)
			uv.append(uv[n])
			colors.append(colors[n])
		for i in subdivisions:
			indices.append_array([rim[i], rim[i + 1], first + i, first + i, rim[i + 1], first + i + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	if key.z == 0:
		ready_tiles += 1
	tile.merge({"node": node, "bounds": mesh.get_aabb(), "used": _clock})
	_tiles[key] = tile


static func _rect(key: Vector3i) -> Rect2:
	var size := WORLD.size / (Vector2(ROOT_GRID) * (1 << key.z))
	return Rect2(WORLD.position + Vector2(key.x, key.y) * size, size)


func _walk(key: Vector3i, eye: Vector3) -> void:
	if not _tiles.has(key):
		_wanted.append(key)
		return
	var tile: Dictionary = _tiles[key]
	tile.used = _clock
	var rect := _rect(key)
	var nearest := Vector2(eye.x, eye.z).clamp(rect.position, rect.end)
	var distance := Vector3(eye.x - nearest.x, eye.y - tile.bounds.end.y * scale.y, eye.z - nearest.y).length()
	if key.z < detail_levels and distance < rect.size.x * 1.25:
		var children: Array[Vector3i] = []
		for i in 4:
			var child := Vector3i(key.x * 2 + (i & 1), key.y * 2 + (i >> 1), key.z + 1)
			children.append(child)
			if not _tiles.has(child):
				_wanted.append(child)
			else:
				_tiles[child].used = _clock
		if children.all(func(child: Vector3i) -> bool: return _tiles.has(child)):
			for child in children:
				_walk(child, eye)
			return
	tile.node.visible = true
	_visible.append(tile)


func update_tiles(eye: Vector3) -> void:
	_clock += 1
	_wanted.clear()
	for tile in _visible:
		tile.node.visible = false
	_visible.clear()
	for j in ROOT_GRID.y:
		for i in ROOT_GRID.x:
			_walk(Vector3i(i, j, 0), eye)
	_wanted.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
		if a.z != b.z:
			return a.z < b.z
		var p := Vector2(eye.x, eye.z)
		return _rect(a).get_center().distance_squared_to(p) < _rect(b).get_center().distance_squared_to(p))
	for i in mini(_wanted.size(), tiles_per_frame):
		var key := _wanted[i]
		_build(key)
		if key.z == 0:
			_tiles[key].node.visible = true
			_visible.append(_tiles[key])
	if _tiles.size() > KEEP:
		var keys := _tiles.keys()
		keys.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return _tiles[a].used < _tiles[b].used)
		for key: Vector3i in keys:
			if _tiles.size() <= KEEP:
				break
			if key.z > 0 and _tiles[key].used != _clock:
				_tiles[key].node.queue_free()
				_tiles.erase(key)


func chart_height(at: Vector2) -> float:
	for tile in _visible:
		var bounds: AABB = tile.bounds
		var uv := (at - Vector2(bounds.position.x, bounds.position.z)) / Vector2(bounds.size.x, bounds.size.z)
		if uv.x < 0 or uv.x > 1 or uv.y < 0 or uv.y > 1:
			continue
		var cell := uv * subdivisions
		var i := mini(floori(cell.x), subdivisions - 1)
		var j := mini(floori(cell.y), subdivisions - 1)
		var u := cell.x - i
		var v := cell.y - j
		var stride := subdivisions + 1
		var n := j * stride + i
		var pts: PackedVector3Array = tile.vertices
		var a := pts[n + 1].y
		var b := pts[n + stride].y
		if u + v <= 1.0:
			var y := pts[n].y
			return y + (a - y) * u + (b - y) * v
		var y := pts[n + stride + 1].y
		return y + (b - y) * (1.0 - u) + (a - y) * (1.0 - v)
	return surface_height(at.x, at.y)


func pick(origin: Vector3, direction: Vector3) -> Variant:
	var from := to_local(origin)
	var ray := (global_basis.inverse() * direction).normalized()
	var closest := INF
	var hit: Variant = null
	for tile in _visible:
		var bounds: AABB = tile.bounds
		if bounds.intersects_ray(from, ray) == null:
			continue
		var pts: PackedVector3Array = tile.vertices
		var indices: PackedInt32Array = tile.indices
		for i in range(0, indices.size(), 3):
			var point: Variant = Geometry3D.ray_intersects_triangle(from, ray, pts[indices[i]], pts[indices[i + 1]], pts[indices[i + 2]])
			if point != null:
				var distance := from.distance_squared_to(point)
				if distance < closest:
					closest = distance
					hit = to_global(point)
	return hit


func set_fog(seen: Variant, strength: float, cell: float) -> void:
	_material.set_shader_parameter("fog_strength", 0.0 if seen == null else clampf(strength, 0, 1))
	if seen == null:
		return
	var size := Vector2i(1024, 506)
	var chart := Image.create_empty(size.x, size.y, false, Image.FORMAT_L8)
	var ratio := Vector2(size) / WORLD.size
	for key in seen:
		var parts := String(key).split(",")
		if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
			continue
		var from := Vector2i(((Vector2(parts[0].to_int(), parts[1].to_int()) * cell - WORLD.position) * ratio).floor()) - Vector2i.ONE
		var rect := Rect2i(from, Vector2i((Vector2.ONE * cell * ratio).ceil()) + Vector2i(3, 3))
		var visible := rect.intersection(Rect2i(Vector2i.ZERO, size))
		if visible.has_area():
			chart.fill_rect(visible, Color.WHITE)
	_material.set_shader_parameter("visited", ImageTexture.create_from_image(chart))

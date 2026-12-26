extends Control

signal marker_selected(id: StringName, marker: Dictionary)
signal fast_travel_requested(id: StringName, at: Vector3)
signal tab_changed(id: StringName)
signal close_requested

const Terrain = preload("res://scripts/world/tacmap_terrain.gd")
const Land = preload("res://scripts/world/land.gd")
const Lands = preload("res://scripts/world/lands.gd")
const Globe = preload("res://scripts/world/globe.gd")
const MIN_DISTANCE := 320.0
const MAX_DISTANCE := 75000.0
const FOV := 34.0
const FONT_FILE := "res://assets/generated/fonts/barlow-condensed/barlow-condensed-latin-700-normal.woff2"
const INK := Color("#e8edf0")
const YELLOW := Color("#f2c21a")
const MARKS := {"mission": Color("#c0392b"), "won": Color("#8d969c"), "soon": Color("#5a636b"),
	"main": YELLOW, "place": Color("#9fb4c0"), "port": Color("#c9d2d8"),
	"camp": Color("#8fe0a0"), "drop": Color("#ffd27a")}
const DEFAULT_TABS := [
	{"id": &"all", "text": "Mapa"},
	{"id": &"history", "text": "História", "layers": [&"history"]},
	{"id": &"world", "text": "Mundo aberto", "layers": [&"world"]},
]
const ATLAS_ROUTES := [
	[false, [[-37, -7], [-45, 8], [-62, 18], [-80, 24]]],
	[false, [[-75, 35], [-50, 30], [-32, 20], [-18, 15]]],
	[false, [[-16, 22], [-20, 34], [-13, 42], [-6, 46]]],
	[false, [[-73, 39], [-42, 18], [-22, -8], [-4, -34], [22, -44], [52, -28], [72, -4], [78, 9]]],
	[true, [[-95, 68], [-60, 82], [10, 83], [70, 78], [95, 70]]],
	[false, [[-166, 65], [-180, 66]]],
	[false, [[180, 66], [172, 65]]],
]
const HAZE := """
shader_type canvas_item;
void fragment() {
	vec2 p = UV - vec2(0.5);
	float edge = smoothstep(0.39, 0.72, length(p));
	float clouds = smoothstep(0.45, 0.70, abs(p.x) + abs(p.y) * 0.58);
	float drift = 0.5 + 0.25 * sin(p.x * 16.0 + sin(p.y * 18.0) - TIME * 0.055)
		+ 0.15 * sin(p.y * 49.0 + p.x * 38.0);
	COLOR = vec4(mix(vec3(0.034, 0.045, 0.054), vec3(0.53, 0.61, 0.66), clouds * drift),
		edge * 0.46 + clouds * drift * 0.14);
}
"""

class ChartOverlay extends Control:
	var paint: Callable

	func _draw() -> void:
		if paint.is_valid():
			paint.call(self)


@onready var terrain: Terrain = $View/Viewport/World/Terrain
@onready var camera: Camera3D = $View/Viewport/World/Camera
@onready var world_view: SubViewport = $View/Viewport

var tab: StringName = &"all"
var center := Vector2.ZERO
var distance := 50000.0
var yaw := 0.0
var pitch := 1.05
var selected: StringName
var region_id := ""
var player_point: Variant = null
var player_yaw := 0.0
var player_screen := Vector2.INF
var player_heading := 0.0
var show_names := true
var show_markers := true

var _layers := {}
var _region_layers := {}
var _kinds: Array = []
var _tabs: Array = DEFAULT_TABS.duplicate(true)
var _tab_bar: HBoxContainer
var _overlay: ChartOverlay
var _font: Font
var _mission: Label
var _mission_description: Label
var _region: Label
var _region_detail: Label
var _selection: Label
var _selection_detail: Label
var _travel: Button
var _zoom: HSlider
var _zoom_label: Label
var _loading: Label
var _mission_text := ""
var _mission_detail := ""
var _drag := 0
var _drag_start := Vector2.ZERO
var _dragged := false
var _double_click := false
var _hits := []
var _icons := []
var _plates := []
var _route_node: MeshInstance3D
var _routes := []
var _selected_layer: StringName
var _placed := false
var _fog: Variant = null
var _fog_strength := 1.0
var _fog_cell := 36.0


func _ready() -> void:
	_font = load(FONT_FILE) if ResourceLoader.exists(FONT_FILE) else null
	if _font == null:
		var condensed := SystemFont.new()
		condensed.font_stretch = 75
		condensed.font_weight = 700
		_font = condensed
	_make_hud()
	_make_geography()
	terrain.set_fog(_fog, _fog_strength, _fog_cell)
	_rebuild_routes()
	if not _placed:
		frame_world()
	_refresh_tab_bar()
	_refresh_card()
	_refresh_mission()
	_refresh_region()
	_update_camera()
	resized.connect(_update_camera)


func _process(_dt: float) -> void:
	if not is_visible_in_tree():
		return
	terrain.update_tiles(camera.position)
	_loading.visible = terrain.ready_tiles < Terrain.ROOT_GRID.x * Terrain.ROOT_GRID.y
	_loading.text = "LEVANTANDO O RELEVO    %d%%" % roundi(100.0 * terrain.ready_tiles / (Terrain.ROOT_GRID.x * Terrain.ROOT_GRID.y))
	_layout_marks()


## O anfitrião fornece somente as camadas; coordenadas e rumos são do mundo (+Z no yaw zero).
## Marca: {id, x, z, kind, name, rank?, num?, detail?, travel_id?}; id é único na camada.
func set_markers(layer: StringName, items: Array) -> void:
	var index := {}
	for value in items:
		if not value is Dictionary or not _has_coordinates(value) or not value.has("id"):
			continue
		var kind := String(value.get("kind", "place"))
		var id := StringName(value.id)
		if id == &"" or not MARKS.has(kind):
			continue
		var marker: Dictionary = value.duplicate(true)
		marker.id = id
		marker.kind = kind
		index[id] = marker
	_layers[layer] = index
	_refresh_card()


## Placa: {x, z, text, near?, far?, big?, num?, tone?}.
func set_region_labels(layer: StringName, items: Array) -> void:
	var list := []
	for value in items:
		if value is Dictionary and value.has("text") and _has_coordinates(value):
			list.append(value.duplicate(true))
	_region_layers[layer] = list


func set_tabs(items: Array) -> void:
	var list := []
	for item in items:
		if item is Dictionary and item.has("id") and item.has("text"):
			list.append(item.duplicate(true))
	_tabs = list if not list.is_empty() else DEFAULT_TABS.duplicate(true)
	if not _tabs.any(func(item: Dictionary) -> bool: return item.id == tab):
		set_tab(_tabs[0].id)
	_refresh_tab_bar()


func set_tab(id: StringName) -> bool:
	if not _tabs.any(func(item: Dictionary) -> bool: return item.id == id):
		return false
	if tab != id:
		tab = id
		_refresh_tab_bar()
		_refresh_card()
		tab_changed.emit(tab)
	return true


func set_filter(kinds: Array) -> void:
	_kinds = kinds.duplicate()
	_refresh_card()


func set_mission(title: String, detail: String = "") -> void:
	_mission_text = title
	_mission_detail = detail
	_refresh_mission()


func set_player(at: Variant, heading: float = 0.0) -> void:
	player_point = at if at is Vector3 and at.is_finite() else null
	player_yaw = heading
	region_id = Land.region(at.x, at.z) if player_point != null else ""
	if player_point == null:
		player_screen = Vector2.INF
	_refresh_region()


func set_fog(seen: Variant, strength: float = 1.0, cell: float = 36.0) -> void:
	_fog = seen.duplicate() if seen is Dictionary else null
	_fog_strength = strength
	_fog_cell = maxf(1.0, cell)
	if is_node_ready():
		terrain.set_fog(_fog, _fog_strength, _fog_cell)


## Traçados adicionais: {points: PackedVector2Array, color?, dashed?}.
func set_routes(routes: Array) -> void:
	_routes = routes.duplicate(true)
	if is_node_ready():
		_rebuild_routes()


func visible_marker_ids() -> Array:
	var ids := []
	for entry: Dictionary in _eligible():
		ids.append(entry.id)
	return ids


func select_marker(id: StringName, focus: bool = false) -> bool:
	for marker: Dictionary in _eligible():
		if marker.id != id:
			continue
		_choose(marker, focus)
		return true
	return false


func request_travel() -> bool:
	var entry := _get_selection()
	if entry.is_empty() or String(entry.get("travel_id", "")).is_empty():
		return false
	var at := Vector3(entry.x, Land.floor(entry.x, entry.z), entry.z)
	fast_travel_requested.emit(StringName(entry.travel_id), at)
	return true


func frame_world() -> void:
	var aspect := size.x / maxf(1, size.y)
	var width := Terrain.WORLD.size.x * 0.9
	var aim := Terrain.WORLD.get_center() - Vector2(900, 0)
	look(aim, width / (2 * tan(deg_to_rad(FOV * 0.5)) * maxf(1.0, aspect)), 0.0, 1.05)


func look(at: Vector2, meters: float, heading: float = 0.0, elevation: float = 1.05) -> void:
	center = at.clamp(Terrain.WORLD.position, Terrain.WORLD.end)
	distance = clampf(meters, MIN_DISTANCE, MAX_DISTANCE)
	yaw = wrapf(heading, -PI, PI)
	pitch = clampf(elevation, 0.5, 1.5)
	_placed = true
	if is_node_ready():
		_update_camera()


func orbit(amount: Vector2) -> void:
	look(center, distance, yaw + amount.x, pitch + amount.y)


func pan(delta: Vector2) -> void:
	var meters := distance * 2.0 * tan(deg_to_rad(FOV * 0.5)) / maxf(1.0, size.y)
	var movement := Vector2(delta.x, delta.y / sin(pitch)).rotated(-yaw)
	look(center - movement * meters, distance, yaw, pitch)


func zoom(factor: float, screen: Vector2 = Vector2.INF) -> void:
	if not is_node_ready() or factor <= 0.0:
		return
	var anchor: Variant = _plane_hit(screen, _focus_y()) if screen.is_finite() else null
	look(center, distance * factor, yaw, pitch)
	if anchor != null:
		var after: Variant = _plane_hit(screen, anchor.y)
		if after != null:
			look(center + Vector2(anchor.x - after.x, anchor.z - after.z), distance, yaw, pitch)


## Os pontos públicos usam metros absolutos de Land; a escala vertical é apenas da apresentação.
func world_to_screen(at: Vector3) -> Vector2:
	return _project(Vector3(at.x, (at.y - Land.WATER) * terrain.scale.y, at.z))


func screen_to_world(screen: Vector2, height: float) -> Variant:
	var point: Variant = _plane_hit(screen, (height - Land.WATER) * terrain.scale.y)
	return null if point == null else Vector3(point.x, height, point.z)


func screen_to_surface(screen: Vector2) -> Variant:
	var p := _camera_pixel(screen)
	var hit: Variant = terrain.pick(camera.project_ray_origin(p), camera.project_ray_normal(p))
	return null if hit == null else Vector3(hit.x, hit.y / terrain.scale.y + Land.WATER, hit.z)


func _camera_pixel(screen: Vector2) -> Vector2:
	return screen * Vector2(world_view.size) / size.max(Vector2.ONE)


func _project(point: Vector3) -> Vector2:
	if camera.is_position_behind(point):
		return Vector2.INF
	return camera.unproject_position(point) * size / Vector2(world_view.size).max(Vector2.ONE)


func _plane_hit(screen: Vector2, y: float) -> Variant:
	var p := _camera_pixel(screen)
	var ray := camera.project_ray_normal(p)
	if absf(ray.y) < 1e-6:
		return null
	var from := camera.project_ray_origin(p)
	var along := (y - from.y) / ray.y
	return from + ray * along if along >= 0.0 else null


func _focus_y() -> float:
	return Terrain.surface_height(center.x, center.y) * terrain.scale.y * clampf(1 - distance / 20000, 0, 1)


func _update_camera() -> void:
	if not is_node_ready():
		return
	var stretch := 0.95 + 2.3 * clampf(log(distance / 900.0) / log(45000.0 / 900.0), 0, 1)
	terrain.scale.y = stretch
	var lift := _focus_y()
	var range_xz := cos(pitch) * distance
	var aim := Vector3(center.x, lift, center.y)
	camera.position = aim + Vector3(sin(yaw) * range_xz, sin(pitch) * distance, cos(yaw) * range_xz)
	camera.near = maxf(5.0, distance * 0.06)
	camera.far = distance * 5.0 + 6000
	camera.look_at(aim)
	var level := log(MAX_DISTANCE / distance) / log(MAX_DISTANCE / MIN_DISTANCE)
	_zoom.set_value_no_signal(level)
	_zoom_label.text = "%.1f×" % maxf(1, 50000 / distance)
	_layout_marks()


static func _has_coordinates(entry: Dictionary) -> bool:
	return (entry.get("x") is int or entry.get("x") is float) and (entry.get("z") is int or entry.get("z") is float) and is_finite(entry.x) and is_finite(entry.z)


func _layer_allowed(layer: StringName) -> bool:
	for item: Dictionary in _tabs:
		if item.id == tab:
			return not item.has("layers") or layer in item.layers
	return false


func _eligible() -> Array:
	var marks := []
	for layer: StringName in _layers:
		if not _layer_allowed(layer):
			continue
		for value: Dictionary in _layers[layer].values():
			if not _kinds.is_empty() and value.kind not in _kinds:
				continue
			var entry := value.duplicate()
			entry.layer = layer
			marks.append(entry)
	return marks


func _get_selection() -> Dictionary:
	if selected == &"" or not _layer_allowed(_selected_layer):
		return {}
	var marker: Dictionary = _layers.get(_selected_layer, {}).get(selected, {})
	return marker if not marker.is_empty() and (_kinds.is_empty() or marker.kind in _kinds) else {}


func _choose(marker: Dictionary, focus: bool) -> void:
	selected = marker.id
	_selected_layer = marker.layer
	if focus:
		look(Vector2(marker.x, marker.z), minf(distance, marker.get("at", 1800.0)), yaw, pitch)
	_refresh_card()
	marker_selected.emit(selected, marker.duplicate(true))


func _refresh_card() -> void:
	var entry := _get_selection()
	if entry.is_empty():
		selected = &""
		_selected_layer = &""
	if not is_node_ready():
		return
	_selection.get_parent().visible = not entry.is_empty()
	_selection.text = String(entry.get("name", "")).to_upper()
	_selection_detail.text = entry.get("detail", "")
	_selection_detail.visible = not _selection_detail.text.is_empty()
	_travel.visible = not String(entry.get("travel_id", "")).is_empty()


func _refresh_region() -> void:
	if not is_node_ready():
		return
	_region.get_parent().visible = not region_id.is_empty()
	_region.text = String(Globe.NAMES.get(region_id, Land.NAMES.get(region_id, region_id))).to_upper()
	if player_point == null:
		_region_detail.text = ""
	else:
		var ll := Globe.lonlat(player_point.x, player_point.z)
		_region_detail.text = "%+.2f°   /   %+.2f°" % [ll.y, ll.x]


func _refresh_mission() -> void:
	if not is_node_ready():
		return
	_mission.get_parent().visible = not _mission_text.is_empty()
	_mission.text = _mission_text.to_upper()
	_mission_description.text = _mission_detail
	_mission_description.visible = not _mission_detail.is_empty()


func _make_geography() -> void:
	var labels := []
	for nation: String in Globe.NATION:
		var sum := Vector2.ZERO
		var count := 0
		for place: Dictionary in Globe.PLACES:
			if place.nacao == nation:
				sum += Vector2(place.x, place.z)
				count += 1
		if count > 0:
			var at := sum / count
			labels.append({"x": at.x, "z": at.y, "text": Globe.NATION[nation].nome, "near": 8500, "big": true})
	for land: Dictionary in Lands.TERRAS.values():
		labels.append({"x": land.at[0][0], "z": land.at[0][1], "text": land.name, "near": 1500, "far": 13000})
	for ll in [Vector2(-140, -12), Vector2(-30, 30), Vector2(-18, -38), Vector2(80, -30), Vector2(165, 25)]:
		var at := Globe.at(ll.x, ll.y)
		labels.append({"x": at.x, "z": at.y, "text": "MAR ABERTO", "near": 9000, "sea": true})
	set_region_labels(&"geography", labels)


func _rebuild_routes() -> void:
	if is_instance_valid(_route_node):
		_route_node.queue_free()
	var mesh := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	var barrier := PackedVector2Array()
	for row: Array in Land.BARRIER:
		barrier.append(Vector2(row[0], row[1]))
	var lines := [{"points": barrier, "color": Color("#a877e8")}]
	for route: Array in ATLAS_ROUTES:
		var points := PackedVector2Array()
		for p: Array in route[1]:
			points.append(Globe.at(p[0], p[1]))
		lines.append({"points": _smooth_route(points), "color": Color("#8b73a6") if route[0] else Color("#75858e"),
			"dashed": route[0]})
	lines.append_array(_routes)
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	for line in lines:
		if not line is Dictionary or not line.get("points") is PackedVector2Array:
			continue
		var points: PackedVector2Array = line.points
		var tone: Color = line.get("color", INK)
		var distance := 0.0
		for i in range(1, points.size()):
			var a := points[i - 1]
			var b := points[i]
			var length := a.distance_to(b)
			var steps := maxi(1, ceili(length / 110.0))
			for j in steps:
				if line.get("dashed", false) and fposmod(distance + length * (j + 0.5) / steps, 190.0) >= 110.0:
					continue
				for k in [j, j + 1]:
					var p := a.lerp(b, float(k) / steps)
					mesh.surface_set_color(tone)
					mesh.surface_add_vertex(Vector3(p.x, Terrain.surface_height(p.x, p.y) + 5, p.y))
			distance += length
	mesh.surface_end()
	_route_node = MeshInstance3D.new()
	_route_node.mesh = mesh
	_route_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	terrain.add_child(_route_node)


static func _smooth_route(points: PackedVector2Array) -> PackedVector2Array:
	var line := PackedVector2Array([points[0]])
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var before := points[i - 2] if i > 1 else a * 2 - b
		var after := points[i + 1] if i + 1 < points.size() else b * 2 - a
		var t0 := sqrt(before.distance_to(a))
		var t1 := sqrt(a.distance_to(b))
		var t2 := sqrt(b.distance_to(after))
		var m0 := ((a - before) / t0 - (b - before) / (t0 + t1) + (b - a) / t1) * t1
		var m1 := ((b - a) / t1 - (after - a) / (t1 + t2) + (after - b) / t2) * t1
		for j in range(1, 25):
			var t := j / 24.0
			var t_sq := t * t
			var t_cube := t_sq * t
			line.append(a * (2 * t_cube - 3 * t_sq + 1) + m0 * (t_cube - 2 * t_sq + t)
				+ b * (3 * t_sq - 2 * t_cube) + m1 * (t_cube - t_sq))
	return line


func _plate_style(color: Color, edge: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_border_width_all(1)
	box.border_color = edge
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 5
	box.content_margin_bottom = 5
	return box


func _label(points: int, color: Color = INK) -> Label:
	var text := Label.new()
	text.add_theme_font_override("font", _font)
	text.add_theme_font_size_override("font_size", points)
	text.add_theme_color_override("font_color", color)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return text


func _button(title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_stylebox_override("normal", _plate_style(Color("#192027b2"), Color("#51606b")))
	button.add_theme_stylebox_override("hover", _plate_style(Color("#38444de3"), INK))
	button.add_theme_stylebox_override("pressed", _plate_style(Color("#51492edb"), YELLOW))
	button.pressed.connect(action)
	return button


func _dock(node: Control, preset: Control.LayoutPreset, offset: Vector2, extent: Vector2) -> void:
	add_child(node)
	node.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_KEEP_SIZE)
	node.offset_left = offset.x
	node.offset_top = offset.y
	node.offset_right = offset.x + extent.x
	node.offset_bottom = offset.y + extent.y


func _panel(parent: Control) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _plate_style(Color("#1a222ad2"), Color("#566671")))
	parent.add_child(panel)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(content)
	return content


func _make_hud() -> void:
	var haze := ColorRect.new()
	haze.mouse_filter = MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = HAZE
	var haze_material := ShaderMaterial.new()
	haze_material.shader = shader
	haze.material = haze_material
	add_child(haze)
	haze.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_overlay = ChartOverlay.new()
	_overlay.mouse_filter = MOUSE_FILTER_IGNORE
	_overlay.paint = _paint_overlay
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_tab_bar = HBoxContainer.new()
	_tab_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_tab_bar.mouse_filter = MOUSE_FILTER_IGNORE
	_dock(_tab_bar, PRESET_CENTER_TOP, Vector2(-280, 18), Vector2(560, 38))
	var back := _button("ESC   VOLTAR", func() -> void: close_requested.emit())
	_dock(back, PRESET_TOP_LEFT, Vector2(22, 18), Vector2(122, 34))
	var left := VBoxContainer.new()
	left.mouse_filter = MOUSE_FILTER_IGNORE
	_dock(left, PRESET_TOP_LEFT, Vector2(24, 106), Vector2(296, 0))
	var mission := _panel(left)
	mission.add_child(_label(15, YELLOW))
	var heading: Label = mission.get_child(0)
	heading.text = "MISSÃO"
	_mission = _label(27)
	_mission.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission.add_child(_mission)
	_mission_description = _label(19, Color("#c1cbd0"))
	_mission_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission.add_child(_mission_description)
	var selection := _panel(left)
	_selection = _label(25)
	_selection.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	selection.add_child(_selection)
	_selection_detail = _label(18, Color("#c1cbd0"))
	_selection_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	selection.add_child(_selection_detail)
	_travel = _button("VIAGEM RÁPIDA", request_travel)
	selection.add_child(_travel)
	var right := VBoxContainer.new()
	right.mouse_filter = MOUSE_FILTER_IGNORE
	_dock(right, PRESET_BOTTOM_RIGHT, Vector2(-310, -95), Vector2(286, 66))
	var region := _panel(right)
	_region = _label(25)
	_region.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_region.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	region.add_child(_region)
	_region_detail = _label(16, Color("#c1cbd0"))
	_region_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	region.add_child(_region_detail)
	var bottom := VBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.mouse_filter = MOUSE_FILTER_IGNORE
	_dock(bottom, PRESET_CENTER_BOTTOM, Vector2(-240, -84), Vector2(480, 74))
	var hint := _label(16, Color("#c1cbd0"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.text = "C  CENTRAR    ·    G  NOMES    ·    V  MARCAS    ·    R  NORTE / 3D"
	bottom.add_child(hint)
	var zoom_row := HBoxContainer.new()
	zoom_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_child(zoom_row)
	zoom_row.add_child(_button("−", func() -> void: zoom(1.35)))
	_zoom = HSlider.new()
	_zoom.max_value = 1
	_zoom.step = 0.001
	_zoom.custom_minimum_size = Vector2(154, 24)
	_zoom.value_changed.connect(func(value: float) -> void: look(center, MAX_DISTANCE * pow(MIN_DISTANCE / MAX_DISTANCE, value), yaw, pitch))
	zoom_row.add_child(_zoom)
	zoom_row.add_child(_button("+", func() -> void: zoom(1.0 / 1.35)))
	_zoom_label = _label(19)
	_zoom_label.custom_minimum_size.x = 56
	_zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	zoom_row.add_child(_zoom_label)
	_loading = _label(22)
	_loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dock(_loading, PRESET_CENTER, Vector2(-180, -18), Vector2(360, 36))


func _refresh_tab_bar() -> void:
	if not is_node_ready():
		return
	for child in _tab_bar.get_children():
		_tab_bar.remove_child(child)
		child.queue_free()
	var choices := ButtonGroup.new()
	for item: Dictionary in _tabs:
		var id := StringName(item.id)
		var button := _button(String(item.text).to_upper(), func() -> void: set_tab(id))
		button.toggle_mode = true
		button.button_group = choices
		button.set_pressed_no_signal(id == tab)
		_tab_bar.add_child(button)


func _chart_point(at: Vector2) -> Vector2:
	return _project(Vector3(at.x, terrain.chart_height(at) * terrain.scale.y, at.y))


func _on_chart(at: Vector2) -> bool:
	return at.is_finite() and Rect2(Vector2.ZERO, size).grow(24).has_point(at)


func _layout_marks() -> void:
	if not is_instance_valid(_overlay):
		return
	_hits.clear()
	_icons.clear()
	_plates.clear()
	var reserved: Array[Rect2] = []
	player_screen = Vector2.INF
	if player_point != null:
		var xz := Vector2(player_point.x, player_point.z)
		var point := _chart_point(xz)
		if _on_chart(point):
			player_screen = point
			var lead := Vector2(sin(player_yaw), cos(player_yaw)) * 20
			var next := _project(Vector3(xz.x + lead.x, terrain.chart_height(xz) * terrain.scale.y, xz.y + lead.y))
			player_heading = (next - point).angle() + PI * 0.5 if next.is_finite() else 0.0
			reserved.append(Rect2(point - Vector2(19, 19), Vector2(38, 38)))
	var active: Array = []
	var rank := 0 if distance > 22000 else (1 if distance > 8000 else 2)
	if show_markers:
		for item: Dictionary in _eligible():
			var chosen: bool = item.id == selected and item.layer == _selected_layer
			if item.get("rank", 1) > rank and not chosen:
				continue
			var p := _chart_point(Vector2(item.x, item.z))
			if not _on_chart(p):
				continue
			item.p = p
			item.chosen = chosen
			active.append(item)
			_icons.append(item)
			var rect := Rect2(p - Vector2(13, 13), Vector2(26, 26))
			_hits.append({"rect": rect, "marker": item})
			reserved.append(rect)
	active.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _priority(a) < _priority(b))
	for item: Dictionary in active:
		var title := String(item.get("name", "")).to_upper()
		if title.is_empty():
			continue
		if item.has("num"):
			title = "%s  %s" % [item.num, title]
		var p: Vector2 = item.p
		var w := _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 14
		for offset: Vector2 in [Vector2(17, -12), Vector2(-17 - w, -12), Vector2(-w * 0.5, 18), Vector2(-w * 0.5, -42)]:
			var r := Rect2(p + offset, Vector2(w, 26))
			if _free(r, reserved):
				_plates.append({"rect": r, "text": title, "size": 17, "color": YELLOW if item.chosen else INK})
				_hits.append({"rect": r, "marker": item})
				reserved.append(r)
				break
	if show_names:
		for layer: StringName in _region_layers:
			if layer != &"geography" and not _layer_allowed(layer):
				continue
			for label: Dictionary in _region_layers[layer]:
				if distance < label.get("near", 0) or distance >= label.get("far", INF):
					continue
				var p := _chart_point(Vector2(label.x, label.z))
				if not _on_chart(p):
					continue
				var point_size := 24 if label.get("big", false) else 18
				var title := String(label.text).to_upper()
				if label.has("num"):
					title = "%s  %s" % [label.num, title]
				var w := _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size).x + 20
				for offset: float in [-15.0, 18.0]:
					var r := Rect2(p + Vector2(-w * 0.5, offset), Vector2(w, point_size + 9))
					if _free(r, reserved):
						_plates.append({"rect": r, "text": title, "size": point_size,
							"color": Color("#91adbf") if label.get("sea", false) else INK,
							"bare": label.get("sea", false)})
						reserved.append(r)
						break
	_overlay.queue_redraw()


static func _priority(item: Dictionary) -> int:
	return 0 if item.chosen else (1 if item.kind == "main" else (2 if item.kind == "mission" else 3))


static func _free(rect: Rect2, reserved: Array[Rect2]) -> bool:
	return not reserved.any(func(r: Rect2) -> bool: return r.intersects(rect))


func _paint_overlay(canvas: Control) -> void:
	for item: Dictionary in _icons:
		_paint_icon(canvas, item.p, item.kind, item.chosen)
	for plate: Dictionary in _plates:
		var rect: Rect2 = plate.rect
		if not plate.get("bare", false):
			canvas.draw_rect(rect, Color("#151b21da"))
			canvas.draw_line(rect.position, rect.position + Vector2(0, rect.size.y), plate.color, 2)
		canvas.draw_string(_font, rect.position + Vector2(8, (rect.size.y + _font.get_ascent(plate.size) - _font.get_descent(plate.size)) * 0.5),
			plate.text, HORIZONTAL_ALIGNMENT_LEFT, -1, plate.size, plate.color)
	if player_screen.is_finite():
		var badge := PackedVector2Array()
		for i in 6:
			badge.append(player_screen + Vector2.from_angle(i * TAU / 6) * 18)
		canvas.draw_colored_polygon(badge, Color("#3e9edc56"))
		badge.append(badge[0])
		canvas.draw_polyline(badge, Color("#bfe6ff"), 1.5, true)
		var arrow := PackedVector2Array()
		for p: Vector2 in [Vector2(0, -14), Vector2(10, 10), Vector2(0, 4), Vector2(-10, 10)]:
			arrow.append(player_screen + p.rotated(player_heading))
		canvas.draw_colored_polygon(arrow, Color("#2ea8f5"))
		arrow.append(arrow[0])
		canvas.draw_polyline(arrow, INK, 1.5, true)
	_paint_compass(canvas)


func _paint_icon(canvas: Control, at: Vector2, kind: String, chosen: bool) -> void:
	var tone: Color = YELLOW if chosen else MARKS[kind]
	if kind in ["mission", "won", "soon"]:
		var pin := PackedVector2Array()
		for i in 21:
			pin.append(at + Vector2.from_angle(2.1 + i * (TAU - 1.06) / 20) * 10 - Vector2(0, 4))
		pin.append(at + Vector2(0, 13))
		canvas.draw_colored_polygon(pin, Color("#dfe5e6") if kind == "mission" else Color("#929aa1"))
		pin.append(pin[0])
		canvas.draw_polyline(pin, tone, 2.0, true)
		canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-5, -8), at + Vector2(5, -8), at + Vector2(0, 0)]), Color("#39414a"))
		return
	canvas.draw_circle(at, 12, Color("#0e1216d2"), true, -1.0, true)
	for i in 8:
		canvas.draw_arc(at, 12, i * TAU / 8, i * TAU / 8 + 0.58, 6, tone, 1.6, true)
	match kind:
		"camp":
			canvas.draw_polyline(PackedVector2Array([at + Vector2(-6, 5), at + Vector2(0, -6), at + Vector2(6, 5), at + Vector2(-6, 5)]), tone, 1.5, true)
		"port":
			canvas.draw_line(at + Vector2(0, -6), at + Vector2(0, 6), tone, 2, true)
			canvas.draw_arc(at, 5, 0, PI, 10, tone, 1.5, true)
		"drop":
			canvas.draw_line(at - Vector2(5, 0), at + Vector2(5, 0), tone, 3, true)
			canvas.draw_line(at - Vector2(0, 6), at + Vector2(0, 6), tone, 3, true)
		"main":
			canvas.draw_arc(at, 6, 0, TAU, 20, tone, 1.6, true)
			canvas.draw_circle(at, 2, tone)
		_:
			canvas.draw_circle(at, 3.5, Color("#7fd0f5"), true, -1, true)


func _paint_compass(canvas: Control) -> void:
	var point := Vector2(size.x - 72, 76)
	canvas.draw_circle(point, 34, Color("#10182090"), true, -1, true)
	canvas.draw_arc(point, 34, 0, TAU, 44, Color("#9aa5ae"), 1, true)
	canvas.draw_arc(point, 17, 0, TAU, 32, Color("#70808f"), 1, true)
	var names := ["N", "L", "S", "O"]
	for i in 4:
		var direction := Vector2.UP.rotated(i * TAU / 4 + yaw)
		canvas.draw_line(point + direction * 25, point + direction * 34, INK, 1.5, true)
		var at := point + direction * 43 - Vector2(4, -5)
		canvas.draw_string(_font, at, names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
	var needle := PackedVector2Array()
	for p: Vector2 in [Vector2(0, -23), Vector2(-4, -13), Vector2(4, -13)]:
		needle.append(point + p.rotated(yaw))
	canvas.draw_colored_polygon(needle, INK)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button: int = event.button_index
		if event.pressed:
			match button:
				MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
					zoom(0.8 if button == MOUSE_BUTTON_WHEEL_UP else 1.25, event.position)
				MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
					_drag = button
					_drag_start = event.position
					_dragged = false
					_double_click = event.double_click
					grab_focus()
				_:
					return
		elif _drag == button:
			if _drag == MOUSE_BUTTON_LEFT and not _dragged:
				for hit: Dictionary in _hits:
					if hit.rect.has_point(event.position):
						_choose(hit.marker, _double_click)
						break
			_drag = 0
		accept_event()
	elif event is InputEventMouseMotion and _drag:
		_dragged = _dragged or _drag_start.distance_to(event.position) > 4.0
		if _dragged:
			if _drag == MOUSE_BUTTON_RIGHT:
				orbit(Vector2(-event.relative.x * 0.006, event.relative.y * 0.005))
			else:
				pan(event.relative)
		accept_event()
	elif event is InputEventMagnifyGesture:
		zoom(1.0 / event.factor, event.position)
		accept_event()
	elif event is InputEventPanGesture:
		pan(-event.delta * 12)
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or event.is_echo() or not event is InputEventKey:
		return
	match event.physical_keycode:
		KEY_ESCAPE:
			close_requested.emit()
		KEY_C:
			if player_point != null:
				look(Vector2(player_point.x, player_point.z), minf(distance, 1300), yaw, pitch)
			else:
				frame_world()
		KEY_G:
			show_names = not show_names
		KEY_V:
			show_markers = not show_markers
		KEY_R:
			look(center, distance, 0.0, 0.95 if pitch > 1.45 else 1.5)
		KEY_EQUAL, KEY_KP_ADD:
			zoom(0.8)
		KEY_MINUS, KEY_KP_SUBTRACT:
			zoom(1.25)
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
			pan({KEY_LEFT: Vector2(38, 0), KEY_RIGHT: Vector2(-38, 0),
				KEY_UP: Vector2(0, 38), KEY_DOWN: Vector2(0, -38)}[event.physical_keycode])
		_:
			return
	get_viewport().set_input_as_handled()

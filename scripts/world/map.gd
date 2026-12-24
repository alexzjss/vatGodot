extends Control
# Bússola, minimapa e mapa do mundo aberto, tudo desenhado por código.
# Coordenadas do jogo web (e do mundo exportado): x cresce para o leste, z para o sul; o norte (-z) fica em cima.
# camera_yaw é o rotation.y de uma Camera3D da Godot: 0 olha para o norte, positivo vira para o oeste.
#
# IDs de ponto de interesse aceitos em state.found:
#   lugares      "farm" ou "place:farm"      (chaves de world.places)
#   acampamentos "camp_farm" ou "camp:farm"  (chaves de world.camps)
#   pontos       "spot_forge" ou "spot:forge" (chaves de world.spots)
# A chave sozinha ("farm") revela tudo o que tem esse nome.
# state.cleared: ids de world.groups / chefes já vencidos.
# Opcionais: state.seen (células "i,j" de CELL metros já vistas; ver get_seen()), state.player_yaw.

const CELL := 36.0          # lado das células da névoa, como no jogo web
const FOG_PX := 12.0        # metros por pixel da textura de névoa
const RADAR := 130.0        # metros do centro à borda do minimapa

const INK := Color(0.035, 0.012, 0.07)
const GOLD := Color(1.0, 0.78, 0.36)
const PAPER := Color(0.96, 0.91, 0.84)
const CRIMSON := Color(1.0, 0.18, 0.28)
const VIOLET := Color(0.72, 0.38, 1.0)
const CYAN := Color(0.38, 0.86, 1.0)

const PLACE_NAMES := {"start": "Mirante", "farm": "Fazenda Snape", "castle": "Castelo Salazar", "snow": "Cidade Soterrada",
	"city": "Cidade Murada", "tree": "Cemitério Dourado", "tower": "Torre do Feiticeiro", "oak": "Árvore Antiga", "shrine": "Pedra Azul"}
const CAMP_NAMES := {"start": "Acampamento da Montanha", "farm": "Portão leste da fazenda", "castle": "Sopé do castelo",
	"snow": "Estrada oeste da neve", "city": "Diante da muralha", "tree": "Portão fechado", "tower": "Diante da torre",
	"hunt": "Fogueira dos caçadores", "shrine": "Anel da Pedra Azul"}
const SPOT_NAMES := {"forge": "Forja", "lookout": "Vigia", "fire": "Poço em chamas", "barn": "Celeiro", "hatch": "Alçapão",
	"gate": "Portão da cidade", "plaza": "Praça", "stone": "Luz azul", "lift": "Elevador"}
const BOSS_NAMES := {"keeper": "O Coveiro", "w_keeper": "O Coveiro", "knight": "O Cavaleiro Congelado",
	"w_knight": "O Cavaleiro Congelado", "antler": "O Galhado", "w_antler": "O Galhado", "sata": "Satã",
	"mamonwild": "Mamon", "mamon": "Mamon"}

var full := false

var _world: Dictionary = {}
var _n := 280
var _nz := 500
var _step := 4.0
var _water := 12.6
var _min := Vector2(-560, -560)   # canto noroeste em (x, z)
var _ext := Vector2(1120, 2000)
var _chart: ImageTexture
var _fog: ImageTexture
var _fog_img: Image
var _fog_dirty := false
var _seen: Dictionary = {}        # "i,j" -> true
var _pois: Array = []             # {id, kind, key, name, at: Vector2}
var _great: Array = []            # {id, at: Vector2}
var _found: Dictionary = {}
var _cleared: Dictionary = {}
var _bosses: Array = []           # {id, name, at: Vector2, done}
var _pos := Vector2(0, 420)
var _head := 0.0                  # rumo da câmera: 0 norte, horário
var _face := 0.0
var _t := 0.0
var _font: Font
var _bold: Font

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_fonts()

func _fonts() -> void:
	if _font:
		return
	_font = ThemeDB.fallback_font
	var v := FontVariation.new()
	v.base_font = _font
	v.variation_embolden = 0.8
	v.spacing_glyph = 1
	_bold = v

func _process(delta: float) -> void:
	_t += delta
	if is_visible_in_tree():
		queue_redraw()

# ---------------------------------------------------------------- API

func setup(world: Dictionary) -> void:
	_world = world
	_n = int(world.get("n", 280))
	_nz = int(world.get("nz", 500))
	_step = float(world.get("step", 4))
	_water = float(world.get("water", 12.6))
	var half := _n * _step * 0.5
	_min = Vector2(-half, -half)
	_ext = Vector2(_n * _step, _nz * _step)
	_pois.clear()
	_great.clear()
	_seen.clear()
	_found.clear()
	_cleared.clear()
	_bosses.clear()
	var places: Dictionary = world.get("places", {})
	for k: String in places:
		var p: Dictionary = places[k]
		_pois.append({"id": k, "kind": "place", "key": k, "name": PLACE_NAMES.get(k, k.capitalize()),
			"at": Vector2(p.get("x", 0), p.get("z", 0)), "r": float(p.get("r", 40))})
	var camps: Dictionary = world.get("camps", {})
	for k: String in camps:
		var at: Variant = (camps[k] as Dictionary).get("at")
		if at != null:
			_pois.append({"id": "camp_" + k, "kind": "camp", "key": k, "name": CAMP_NAMES.get(k, "Acampamento"), "at": _v2(at), "r": 30.0})
	var spots: Dictionary = world.get("spots", {})
	for k: String in spots:
		_pois.append({"id": "spot_" + k, "kind": "spot", "key": k, "name": SPOT_NAMES.get(k, k.capitalize()), "at": _v2(spots[k]), "r": 20.0})
	for g: Dictionary in world.get("groups", []):
		if g.get("great", false) and g.has("at"):
			_great.append({"id": str(g.get("id", "")), "at": _v2(g["at"])})
	_build_chart()
	_fog_img = Image.create_empty(ceili(_ext.x / FOG_PX), ceili(_ext.y / FOG_PX), false, Image.FORMAT_RGBA8)
	for y in _fog_img.get_height():
		for x in _fog_img.get_width():
			_fog_img.set_pixel(x, y, _fog_color(x, y))
	_fog = ImageTexture.create_from_image(_fog_img)
	queue_redraw()

func update_state(player_pos: Vector3, camera_yaw: float, state: Dictionary) -> void:
	_pos = Vector2(player_pos.x, player_pos.z)
	_head = wrapf(-camera_yaw, -PI, PI)
	_face = wrapf(-float(state["player_yaw"]), -PI, PI) if state.has("player_yaw") else _head
	for c: Variant in state.get("seen", []):
		var s := str(c).split(",")
		if s.size() == 2:
			_see(int(s[0]), int(s[1]))
	var ci := floori(_pos.x / CELL)
	var cj := floori(_pos.y / CELL)
	for a in range(-2, 3):
		for b in range(-2, 3):
			if a * a + b * b <= 5:
				_see(ci + a, cj + b)
	var found: Dictionary = {}
	for id: Variant in state.get("found", []):
		found[str(id)] = true
	if found.hash() != _found.hash():
		_found = found
		for p: Dictionary in _pois:
			if _is_found(p):
				_reveal(p["at"], float(p["r"]) + 30.0)
	_cleared.clear()
	for id: Variant in state.get("cleared", []):
		_cleared[str(id)] = true
	_bosses.clear()
	for b: Variant in state.get("bosses", []):
		if not (b is Dictionary) or not b.has("pos"):
			continue
		var id := str(b.get("id", ""))
		_bosses.append({"id": id, "name": str(b.get("name", BOSS_NAMES.get(id, "Chefe do mundo"))), "at": _v2(b["pos"]),
			"done": bool(b.get("done", false)) or _cleared.has(id)})
	if _fog_dirty and _fog:
		_fog_dirty = false
		_fog.update(_fog_img)
	queue_redraw()

func toggle_full() -> void:
	full = not full
	queue_redraw()

func is_full() -> bool:
	return full

func get_seen() -> Array:
	return _seen.keys()

# ---------------------------------------------------------------- dados

func _v2(v: Variant) -> Vector2:
	if v is Vector3:
		return Vector2(v.x, v.z)
	if v is Vector2:
		return v
	if v is Array and v.size() >= 2:
		return Vector2(v[0], v[v.size() - 1])
	if v is Dictionary:
		return Vector2(v.get("x", 0), v.get("z", 0))
	return Vector2.ZERO

func _is_found(p: Dictionary) -> bool:
	return _found.has(p["id"]) or _found.has(p["key"]) or _found.has("%s:%s" % [p["kind"], p["key"]])

func _revealed(at: Vector2) -> bool:
	return _seen.has("%d,%d" % [floori(at.x / CELL), floori(at.y / CELL)])

func _reveal(at: Vector2, r: float) -> void:
	var n := ceili(r / CELL)
	var ci := floori(at.x / CELL)
	var cj := floori(at.y / CELL)
	for a in range(-n, n + 1):
		for b in range(-n, n + 1):
			if Vector2(a, b).length() * CELL <= r + CELL * 0.5:
				_see(ci + a, cj + b)

func _see(i: int, j: int) -> void:
	var key := "%d,%d" % [i, j]
	if _seen.has(key) or _fog_img == null:
		return
	_seen[key] = true
	# clareira redonda e de borda macia em volta da célula
	var mid := (Vector2(i + 0.5, j + 0.5) * CELL - _min) / FOG_PX
	var out := CELL * 1.25 / FOG_PX
	for y in range(maxi(0, floori(mid.y - out)), mini(_fog_img.get_height(), ceili(mid.y + out))):
		for x in range(maxi(0, floori(mid.x - out)), mini(_fog_img.get_width(), ceili(mid.x + out))):
			var c := _fog_img.get_pixel(x, y)
			var a := 0.97 * smoothstep(out * 0.5, out, mid.distance_to(Vector2(x + 0.5, y + 0.5)))
			if a < c.a:
				c.a = a
				_fog_img.set_pixel(x, y, c)
	_fog_dirty = true

func _fog_color(x: int, y: int) -> Color:
	var k := _fbm(x * 0.09, y * 0.09)
	return Color(0.06, 0.035, 0.12).lerp(Color(0.22, 0.15, 0.34), smoothstep(0.25, 0.7, k)) * Color(1, 1, 1, 0.97)

# o mesmo ruído do jogo web, para a neve cair no mesmo lugar
func _h2(x: int, y: int) -> float:
	var n := (x * 374761393 + y * 668265263) & 0xffffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
	return float(n ^ (n >> 16)) / 4294967295.0

func _vn(x: float, y: float) -> float:
	var i := floori(x)
	var j := floori(y)
	var f := x - i
	var g := y - j
	var u := f * f * (3.0 - 2.0 * f)
	return lerpf(lerpf(_h2(i, j), _h2(i + 1, j), u), lerpf(_h2(i, j + 1), _h2(i + 1, j + 1), u), g * g * (3.0 - 2.0 * g))

func _fbm(x: float, y: float) -> float:
	var s := 0.0
	var a := 0.5
	for o in 4:
		s += a * _vn(x, y)
		x = x * 2.03 + 17.1
		y = y * 2.03 + 9.2
		a *= 0.5
	return s

func _cold(x: float, z: float) -> float:
	if x + (z - 60.0) * 0.18 < 100.0 or z > 360.0 or z < -200.0:
		return 0.0
	return clampf(smoothstep(150.0, 235.0, x + (z - 60.0) * 0.18 + (_fbm(x * 0.02, z * 0.02) - 0.5) * 60.0)
		* smoothstep(-150.0, -60.0, z + (_fbm(x * 0.03 + 9.0, z * 0.03) - 0.5) * 50.0) * smoothstep(330.0, 250.0, z), 0.0, 1.0)

func _beyond(x: float, z: float, b: Array) -> float:
	if b.size() < 2 or z < 840.0 or x > 90.0:
		return -1000.0
	for i in range(1, b.size()):
		if z >= b[i - 1][1] and z <= b[i][1]:
			return lerpf(b[i - 1][0], b[i][0], (z - b[i - 1][1]) / (b[i][1] - b[i - 1][1])) - x
	return -1000.0

# só há água perto do rio e dos lagos; outros baixios são terra seca
func _wet(p: Vector2) -> bool:
	for l: Array in _world.get("lakes", []):
		if l.size() > 2 and p.distance_to(Vector2(l[0], l[1])) < float(l[2]) + 9.0:
			return true
	var river: Array = _world.get("river", [])
	for i in range(1, river.size()):
		var a := Vector2(river[i - 1][0], river[i - 1][1])
		var b := Vector2(river[i][0], river[i][1])
		if p.y > 800.0 and p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < maxf(float(river[i - 1][2]), float(river[i][2])) + 7.0:
			return true
	return false

func _build_chart() -> void:
	var w := _n
	var h := _nz
	var heights := PackedFloat32Array()
	var f := FileAccess.open("res://assets/world/heights.bin", FileAccess.READ)
	if f:
		heights = f.get_buffer(f.get_length()).to_float32_array()
	var has := heights.size() >= (w + 1) * (h + 1)
	var barrier: Array = _world.get("barrier", [])
	var data := PackedByteArray()
	data.resize(w * h * 3)
	for j in h:
		for i in w:
			var x := _min.x + (i + 0.5) * _step
			var z := _min.y + (j + 0.5) * _step
			var g := 15.0
			var slope := 0.0
			if has:
				var k := j * (w + 1) + i
				g = (heights[k] + heights[k + 1] + heights[k + w + 1] + heights[k + w + 2]) * 0.25
				# luz vinda do noroeste
				slope = (heights[k + w + 2] - heights[k]) / _step
			var c := Color(0.36, 0.29, 0.36)
			c = c.lerp(Color(0.50, 0.40, 0.42), clampf((g - 14.0) / 40.0, 0.0, 1.0))
			c = c.lerp(Color(0.66, 0.58, 0.66), clampf((g - 55.0) / 70.0, 0.0, 1.0))
			c = c.lerp(Color(0.80, 0.84, 0.96), _cold(x, z) * 0.85)
			c = c.lerp(Color(0.92, 0.9, 0.98), clampf((g - 120.0) / 60.0, 0.0, 1.0))
			if slope > 0.0:
				c = c.lerp(Color(0.07, 0.03, 0.13), minf(0.72, slope * 0.75))
			else:
				c = c.lerp(Color(1.0, 0.84, 0.66), minf(0.45, -slope * 0.5))
			if has and fposmod(g, 12.0) < 0.9:
				c = c.lerp(INK, 0.28)
			if g < 0.0:
				c = c.lerp(Color(0.10, 0.05, 0.19), clampf(-g / 16.0, 0.0, 1.0))
			elif g < _water + 0.2 and _wet(Vector2(x, z)):
				c = Color(0.16, 0.36, 0.60)
			var b := _beyond(x, z, barrier)
			if b > -6.0:
				c = c.lerp(Color(0.30, 0.08, 0.46), 0.5)
			var p := (j * w + i) * 3
			data[p] = int(clampf(c.r, 0, 1) * 255)
			data[p + 1] = int(clampf(c.g, 0, 1) * 255)
			data[p + 2] = int(clampf(c.b, 0, 1) * 255)
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGB8, data)
	# as matas: cada árvore exportada vira uma mancha
	var copies: Dictionary = _world.get("copies", {})
	for name: String in copies:
		if not name.begins_with("tree"):
			continue
		for m: Array in copies[name]:
			if m.size() < 12:
				continue
			var cx := int((float(m[9]) - _min.x) / _step)
			var cz := int((float(m[11]) - _min.y) / _step)
			for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
				var q := Vector2i(cx, cz) + d
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h:
					img.set_pixelv(q, img.get_pixelv(q).lerp(Color(0.07, 0.17, 0.19), 0.6 if d == Vector2i.ZERO else 0.3))
	_chart = ImageTexture.create_from_image(img)

# ---------------------------------------------------------------- desenho

func _draw() -> void:
	if _chart == null:
		return
	_fonts()
	var u := minf(size.y / 1080.0, size.x / 1920.0 * 1.25)
	if full:
		_draw_full(u)
	else:
		_draw_compass(u)
		_draw_mini(u)

func _text(at: Vector2, s: String, px: float, color: Color, centre := true, bold := true) -> void:
	var f := _bold if bold else _font
	var fs := maxi(8, int(round(px)))
	var p := at
	if centre:
		p.x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(3, int(fs * 0.34)), Color(INK, color.a))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)

func _poly(at: Vector2, pts: Array, s: float, fill: Color, line := 2.0) -> void:
	var p := PackedVector2Array()
	for q: Vector2 in pts:
		p.append(at + q * s)
	draw_colored_polygon(p, fill)
	p.append(p[0])
	draw_polyline(p, Color(INK, fill.a), maxf(1.0, line), true)

## um só desenhista de ícones, para o mapa, o minimapa, a bússola e a legenda
func _icon(kind: String, at: Vector2, s: float) -> void:
	var line := s * 0.2
	match kind:
		"place":
			_poly(at, [Vector2(0, -1.15), Vector2(1, 0), Vector2(0, 1.15), Vector2(-1, 0)], s, GOLD, line)
			_poly(at, [Vector2(0, -0.45), Vector2(0.4, 0), Vector2(0, 0.45), Vector2(-0.4, 0)], s, PAPER, line * 0.5)
		"camp":
			_poly(at, [Vector2(0, -1.1), Vector2(0.55, -0.3), Vector2(0.75, 0.35), Vector2(0.4, 0.85), Vector2(-0.4, 0.85), Vector2(-0.75, 0.35), Vector2(-0.3, -0.15), Vector2(-0.25, -0.6)], s, Color(1.0, 0.46, 0.14), line)
			_poly(at, [Vector2(0, -0.1), Vector2(0.34, 0.4), Vector2(0, 0.72), Vector2(-0.34, 0.4)], s, Color(1.0, 0.9, 0.55), 1.0)
		"spot":
			_poly(at, [Vector2(0, -0.7), Vector2(0.7, 0), Vector2(0, 0.7), Vector2(-0.7, 0)], s, CYAN, line)
		"unknown":
			draw_circle(at, s * 0.95, Color(INK, 0.9), true, -1.0, true)
			draw_arc(at, s * 0.95, 0, TAU, 24, Color(VIOLET, 0.85), maxf(1.0, s * 0.16), true)
			_text(at + Vector2(0, s * 0.5), "?", s * 1.45, Color(0.86, 0.76, 1.0))
		"boss", "dead":
			var dead := kind == "dead"
			var col := Color(0.45, 0.42, 0.5) if dead else CRIMSON
			if not dead:
				var k := 0.5 + 0.5 * sin(_t * 4.0)
				draw_circle(at, s * (1.45 + 0.35 * k), Color(CRIMSON, 0.30 - 0.18 * k), true, -1.0, true)
			_poly(at, [Vector2(-1.2, -1.15), Vector2(-0.55, -0.6), Vector2(0, -0.8), Vector2(0.55, -0.6), Vector2(1.2, -1.15), Vector2(0.95, 0.15), Vector2(0.45, 0.55), Vector2(0.4, 1.05), Vector2(-0.4, 1.05), Vector2(-0.45, 0.55), Vector2(-0.95, 0.15)], s, col, line)
			for e in [-1.0, 1.0]:
				draw_circle(at + Vector2(e * 0.38, 0.02) * s, s * 0.22, INK)
			if dead:
				draw_line(at + Vector2(-1, -1) * s, at + Vector2(1, 1) * s, PAPER, line, true)
				draw_line(at + Vector2(1, -1) * s, at + Vector2(-1, 1) * s, PAPER, line, true)
		"great":
			_poly(at, [Vector2(0, -1), Vector2(0.9, 0.7), Vector2(-0.9, 0.7)], s, VIOLET, line)
			draw_circle(at + Vector2(0, s * 0.2), s * 0.18, PAPER)

func _arrow(at: Vector2, heading: float, s: float) -> void:
	var p: Array = []
	for q: Vector2 in [Vector2(0, -1.3), Vector2(0.85, 0.9), Vector2(0, 0.45), Vector2(-0.85, 0.9)]:
		p.append(q.rotated(heading))
	_poly(at, p, s * 1.18, INK, 1.0)
	_poly(at, p, s, PAPER, 2.0)

func _cone(at: Vector2, r: float) -> void:
	var pts := PackedVector2Array([at])
	var cols := PackedColorArray([Color(1.0, 0.85, 0.55, 0.45)])
	for i in 9:
		var a := _head + lerpf(-0.6, 0.6, i / 8.0)
		pts.append(at + Vector2(sin(a), -cos(a)) * r)
		cols.append(Color(1.0, 0.85, 0.55, 0.0))
	draw_polygon(pts, cols)

## estradas, rios, lagos, barreira e passagem, projetados por `to` e cortados em `clip`
func _ways(to: Callable, ppm: float, clip: PackedVector2Array) -> void:
	for l: Array in _world.get("lakes", []):
		if l.size() < 3:
			continue
		var c: Vector2 = to.call(Vector2(l[0], l[1]))
		var circle := PackedVector2Array()
		for i in 28:
			circle.append(c + Vector2.from_angle(TAU * i / 28.0) * float(l[2]) * ppm)
		for piece in Geometry2D.intersect_polygons(circle, clip):
			draw_colored_polygon(piece, Color(0.18, 0.46, 0.74))
			draw_polyline(piece, Color(CYAN, 0.6), 1.0, true)
	_line(_world.get("river", []), to, clip, Color(0.24, 0.55, 0.82), maxf(2.0, 9.0 * ppm))
	for r: Dictionary in _world.get("roads", []):
		var w := maxf(1.6, float(r.get("w", 3.2)) * ppm * 1.3)
		_line(r.get("p", []), to, clip, Color(INK, 0.75), w + 2.2)
		_line(r.get("p", []), to, clip, Color(0.93, 0.72, 0.48), w)
	var pass_line: Array = _world.get("pass", [])
	for i in range(1, pass_line.size()):
		var a := Vector2(pass_line[i - 1][0], pass_line[i - 1][1])
		var b := Vector2(pass_line[i][0], pass_line[i][1])
		_line([[a.x, a.y], [a.lerp(b, 0.55).x, a.lerp(b, 0.55).y]], to, clip, Color(PAPER, 0.8), 2.0)
	var barrier: Array = _world.get("barrier", [])
	var glow := 0.25 + 0.12 * sin(_t * 2.5)
	_line(barrier, to, clip, Color(VIOLET, glow), maxf(6.0, 26.0 * ppm))
	_line(barrier, to, clip, Color(0.9, 0.7, 1.0), maxf(2.0, 6.0 * ppm))

func _line(points: Array, to: Callable, clip: PackedVector2Array, color: Color, width: float) -> void:
	if points.size() < 2:
		return
	var p := PackedVector2Array()
	for q: Array in points:
		p.append(to.call(Vector2(q[0], q[1])))
	for piece in Geometry2D.intersect_polyline_with_polygon(p, clip):
		if piece.size() > 1:
			draw_polyline(piece, color, width, true)

func _place_name() -> String:
	var best := "Ermos"
	var score := 1.0
	for p: Dictionary in _pois:
		if p["kind"] != "place" or not (_is_found(p) or _revealed(p["at"])):
			continue
		var k: float = _pos.distance_to(p["at"]) / (float(p["r"]) + 30.0)
		if k < score:
			score = k
			best = p["name"]
	return best

# ---- bússola ----

func _draw_compass(u: float) -> void:
	var w := 720.0 * u
	var cx := size.x * 0.5
	var y := 22.0 * u
	var h := 44.0 * u
	var span := deg_to_rad(75.0)     # para cada lado
	var k := (w * 0.5) / span
	# faixa que some nas pontas
	for side in [-1.0, 1.0]:
		var a := Vector2(cx, y)
		var b := Vector2(cx + side * w * 0.56, y)
		draw_polygon(PackedVector2Array([a, b, b + Vector2(0, h), a + Vector2(0, h)]),
			PackedColorArray([Color(INK, 0.82), Color(INK, 0.0), Color(INK, 0.0), Color(INK, 0.82)]))
		for dy: float in [0.0, h]:
			draw_polyline_colors(PackedVector2Array([a + Vector2(0, dy), b + Vector2(0, dy)]),
				PackedColorArray([GOLD, Color(GOLD, 0.0)]), maxf(1.0, 2.0 * u), true)
	var names := {0: "N", 45: "NE", 90: "L", 135: "SE", 180: "S", 225: "SO", 270: "O", 315: "NO"}
	for deg in range(0, 360, 15):
		var rel := wrapf(deg_to_rad(deg) - _head, -PI, PI)
		if absf(rel) > span:
			continue
		var x := cx + rel * k
		var fade := clampf((span - absf(rel)) / (span * 0.3), 0.0, 1.0)
		if names.has(deg):
			var main := deg % 90 == 0
			_text(Vector2(x, y + h * 0.7), names[deg], (28.0 if main else 19.0) * u, Color(CRIMSON if deg == 0 else (PAPER if main else GOLD), fade))
		else:
			draw_line(Vector2(x, y + h * 0.34), Vector2(x, y + h * 0.66), Color(PAPER, 0.55 * fade), maxf(1.0, 2.0 * u))
	_poly(Vector2(cx, y - 2.0 * u), [Vector2(-1, -0.8), Vector2(1, -0.8), Vector2(0, 0.8)], 9.0 * u, GOLD, 2.0 * u)
	# marcadores pelo rumo; o mais perto do centro diz o nome e a distância
	var marks: Array = []
	for p: Dictionary in _pois:
		if p["kind"] != "spot" and _is_found(p) and _pos.distance_to(p["at"]) < 650.0:
			marks.append([p["kind"], p["at"], p["name"], PAPER])
	for b: Dictionary in _bosses:
		if not b["done"]:
			marks.append(["boss", b["at"], b["name"], Color(1.0, 0.55, 0.58)])
	var best: Array = []
	var best_rel := 0.14
	for m: Array in marks:
		var d: Vector2 = m[1] - _pos
		var dist := d.length()
		if dist < 8.0:
			continue
		var rel := wrapf(atan2(d.x, -d.y) - _head, -PI, PI)
		if absf(rel) > span:
			continue
		_icon(m[0], Vector2(cx + rel * k, y + h + 12.0 * u), (10.0 if m[0] == "boss" else 8.0) * u)
		if absf(rel) < best_rel:
			best_rel = absf(rel)
			best = [m[2], dist, m[3], cx + rel * k]
	if not best.is_empty():
		_text(Vector2(best[3], y + h + 44.0 * u), "%s  ·  %d m" % [best[0], int(best[1])], 19.0 * u, best[2])

# ---- minimapa ----

func _draw_mini(u: float) -> void:
	var r := 132.0 * u
	var c := Vector2(size.x - r - 34.0 * u, r + 34.0 * u)
	var ppm := r / RADAR
	var to := func(p: Vector2) -> Vector2: return c + (p - _pos) * ppm
	var clip := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 64:
		var p := c + Vector2.from_angle(TAU * i / 64.0) * r
		clip.append(p)
		uvs.append((_pos + (p - c) / ppm - _min) / _ext)
	draw_circle(c, r + 9.0 * u, Color(INK, 0.9), true, -1.0, true)
	draw_polygon(clip, PackedColorArray([Color.WHITE]), uvs, _chart)
	_ways(to, ppm, clip)
	draw_polygon(clip, PackedColorArray([Color(1, 1, 1, 0.85)]), uvs, _fog)
	_cone(c, r * 0.62)
	for p: Dictionary in _pois:
		var at: Vector2 = to.call(p["at"])
		if at.distance_to(c) > r - 10.0 * u:
			continue
		if _is_found(p):
			_icon(p["kind"], at, 9.0 * u)
		elif p["kind"] == "place":
			_icon("unknown", at, 10.0 * u)
	for g: Dictionary in _great:
		var at: Vector2 = to.call(g["at"])
		if not _cleared.has(g["id"]) and _revealed(g["at"]) and at.distance_to(c) < r - 10.0 * u and not _is_boss_near(g["at"]):
			_icon("great", at, 9.0 * u)
	for b: Dictionary in _bosses:
		var at: Vector2 = to.call(b["at"])
		# chefe vivo e longe fica preso à borda, para apontar o caminho
		if at.distance_to(c) > r:
			if b["done"]:
				continue
			at = c + (at - c).normalized() * r
		_icon("dead" if b["done"] else "boss", at, 10.0 * u)
	draw_arc(c, r, 0, TAU, 96, GOLD, maxf(2.0, 3.5 * u), true)
	draw_arc(c, r + 7.0 * u, 0, TAU, 96, Color(VIOLET, 0.7), maxf(1.0, 2.0 * u), true)
	for i in 4:
		var d := Vector2.from_angle(TAU * i / 4.0 - PI / 2)
		_poly(c + d * (r + 3.0 * u), [Vector2(0, -1).rotated(TAU * i / 4.0), Vector2(0.7, 0).rotated(TAU * i / 4.0), Vector2(0, 1).rotated(TAU * i / 4.0), Vector2(-0.7, 0).rotated(TAU * i / 4.0)], 9.0 * u, GOLD, 2.0 * u)
	_text(c + Vector2(0, -r + 24.0 * u), "N", 22.0 * u, CRIMSON)
	_arrow(c, _face, 12.0 * u)
	_text(c + Vector2(0, r + 34.0 * u), _place_name(), 23.0 * u, PAPER)

func _is_boss_near(at: Vector2) -> bool:
	for b: Dictionary in _bosses:
		if at.distance_to(b["at"]) < 30.0:
			return true
	return false

# ---- mapa inteiro ----

func _panel(rect: Rect2, u: float) -> void:
	draw_rect(rect, Color(INK, 0.94))
	draw_rect(rect, GOLD, false, maxf(2.0, 3.0 * u))
	draw_rect(rect.grow(7.0 * u), Color(VIOLET, 0.55), false, maxf(1.0, 1.5 * u))
	for p: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		_poly(p, [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)], 11.0 * u, GOLD, 2.0 * u)

func _draw_full(u: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.0, 0.045, 0.88))
	# riscos diagonais de fundo, ao estilo anime
	for i in 7:
		var x := size.x * (i / 6.0)
		draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 30.0 * u * (1 + i % 3), 0),
			Vector2(x - size.y * 0.45 + 30.0 * u * (1 + i % 3), size.y), Vector2(x - size.y * 0.45, size.y)]), Color(VIOLET, 0.045))
	var mh := size.y - 90.0 * u
	var mw := mh * _ext.x / _ext.y
	var side := 430.0 * u
	var gap := 70.0 * u
	var map := Rect2(((size.x - mw - gap - side) * 0.5), 45.0 * u, mw, mh)
	_panel(map, u)
	var ppm := mw / _ext.x
	var to := func(p: Vector2) -> Vector2: return map.position + (p - _min) * ppm
	var clip := PackedVector2Array([map.position, Vector2(map.end.x, map.position.y), map.end, Vector2(map.position.x, map.end.y)])
	draw_texture_rect(_chart, map, false)
	_ways(to, ppm, clip)
	draw_texture_rect(_fog, map, false)
	_map_marks(map, to, u)
	# coluna da direita
	var x := map.end.x + gap
	var y := map.position.y
	_text(Vector2(x, y + 52.0 * u), "MAPA DO MUNDO", 46.0 * u, GOLD, false)
	draw_line(Vector2(x, y + 70.0 * u), Vector2(x + side, y + 70.0 * u), CRIMSON, maxf(2.0, 4.0 * u))
	_text(Vector2(x, y + 108.0 * u), "Você está em: " + _place_name(), 23.0 * u, PAPER, false, false)
	var total := 0
	var found := 0
	for p: Dictionary in _pois:
		if p["kind"] == "place":
			total += 1
			found += 1 if _is_found(p) else 0
	_text(Vector2(x, y + 142.0 * u), "Locais descobertos: %d/%d" % [found, total], 23.0 * u, PAPER, false, false)
	var beaten := 0
	for b: Dictionary in _bosses:
		beaten += 1 if b["done"] else 0
	if not _bosses.is_empty():
		_text(Vector2(x, y + 176.0 * u), "Chefes derrotados: %d/%d" % [beaten, _bosses.size()], 23.0 * u, PAPER, false, false)
	var legend := Rect2(x, y + 215.0 * u, side, 590.0 * u)
	_panel(legend, u)
	_text(legend.position + Vector2(28, 44) * u, "LEGENDA", 27.0 * u, GOLD, false)
	var rows := [["you", "Você e a direção da câmera"], ["place", "Local descoberto"], ["unknown", "Local desconhecido"],
		["camp", "Acampamento"], ["spot", "Ponto de interesse"], ["boss", "Chefe do mundo"], ["dead", "Chefe derrotado"],
		["great", "Inimigo poderoso"], ["road", "Estrada"], ["water", "Água"], ["wall", "Barreira violeta"], ["fog", "Região inexplorada"]]
	for i in rows.size():
		var at := legend.position + Vector2(44, 88.0 + i * 42.0) * u
		match rows[i][0]:
			"you": _arrow(at, 0.0, 11.0 * u)
			"road": draw_line(at - Vector2(18, -5) * u, at + Vector2(18, -5) * u, Color(0.93, 0.72, 0.48), 5.0 * u, true)
			"water": draw_circle(at, 12.0 * u, Color(0.18, 0.46, 0.74), true, -1.0, true)
			"wall": draw_line(at - Vector2(18, -5) * u, at + Vector2(18, -5) * u, VIOLET, 6.0 * u, true)
			"fog": draw_rect(Rect2(at - Vector2(16, 11) * u, Vector2(32, 22) * u), Color(0.22, 0.15, 0.34))
			_: _icon(rows[i][0], at, 12.0 * u)
		_text(legend.position + Vector2(80, 96.0 + i * 42.0) * u, rows[i][1], 21.0 * u, PAPER, false, false)
	# rosa dos ventos
	var o := Vector2(x + side * 0.5, map.end.y - 80.0 * u)
	for i in 4:
		var a := TAU * i / 4.0
		_poly(o, [Vector2(0, -1).rotated(a), Vector2(0.2, -0.2).rotated(a), Vector2.ZERO, Vector2(-0.2, -0.2).rotated(a)], (58.0 if i == 0 else 44.0) * u, CRIMSON if i == 0 else GOLD, 2.0 * u)
	_text(o + Vector2(0, -66.0 * u), "N", 24.0 * u, PAPER)

func _map_marks(map: Rect2, to: Callable, u: float) -> void:
	var taken: Array[Rect2] = []   # ícones e nomes já postos
	var names: Array = []          # [ponto, nome, cor, tamanho]
	var marks: Array = []          # [tipo, ponto, tamanho, nome, cor]
	for b: Dictionary in _bosses:
		marks.append(["dead" if b["done"] else "boss", b["at"], 12.0, b["name"], Color(0.7, 0.68, 0.74) if b["done"] else Color(1.0, 0.5, 0.55)])
	for kind: String in ["place", "camp", "great", "spot"]:
		if kind == "great":
			for g: Dictionary in _great:
				if not _cleared.has(g["id"]) and _revealed(g["at"]) and not _is_boss_near(g["at"]):
					marks.append(["great", g["at"], 9.0, "", PAPER])
			continue
		for p: Dictionary in _pois:
			if p["kind"] != kind:
				continue
			if _is_found(p):
				marks.append([kind, p["at"], {"place": 12.0, "camp": 9.0, "spot": 7.0}[kind], p["name"] if kind == "place" else "", PAPER])
			elif kind == "place":
				marks.append(["unknown", p["at"], 11.0, "", PAPER])
	for m: Array in marks:
		var s: float = m[2] * u
		var home: Vector2 = to.call(m[1])
		var at := home
		# afasta o ícone até achar um canto livre
		for i in 17:
			if i > 0:
				at = home + Vector2.from_angle(PI * 0.5 + i * TAU / 8.0) * s * (2.0 if i < 9 else 3.4)
			var box := Rect2(at - Vector2(s, s), Vector2(s, s) * 2.0)
			if not taken.any(func(o: Rect2) -> bool: return o.intersects(box.grow(-s * 0.25))):
				break
		taken.append(Rect2(at - Vector2(s, s), Vector2(s, s) * 2.0))
		if at.distance_to(home) > 1.0:
			draw_line(home, at, Color(PAPER, 0.5), 1.0, true)
		_icon(m[0], at, s)
		if m[3] != "":
			names.append([at, m[3], m[4], s])
	var me: Vector2 = to.call(_pos)
	_cone(me, 55.0 * u)
	draw_arc(me, (20.0 + 6.0 * fmod(_t, 1.0)) * u, 0, TAU, 32, Color(PAPER, 1.0 - fmod(_t, 1.0)), 2.0 * u, true)
	_arrow(me, _face, 11.0 * u)
	taken.append(Rect2(me - Vector2(13, 13) * u, Vector2(26, 26) * u))
	var fs := maxi(8, int(round(18.0 * u)))
	for n: Array in names:
		var at: Vector2 = n[0]
		var s: float = n[3]
		var sz := _bold.get_string_size(n[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var tries := [Vector2(-sz.x * 0.5, s + 2.0 * u), Vector2(-sz.x * 0.5, -s - sz.y), Vector2(s + 5.0 * u, -sz.y * 0.5),
			Vector2(-s - 5.0 * u - sz.x, -sz.y * 0.5), Vector2(-sz.x * 0.5, s + sz.y), Vector2(-sz.x * 0.5, -s - sz.y * 2.0)]
		var rect := Rect2()
		for o: Vector2 in tries:
			rect = Rect2(at + o, sz)
			rect.position.x = clampf(rect.position.x, map.position.x + 4.0, map.end.x - sz.x - 4.0)
			rect.position.y = clampf(rect.position.y, map.position.y + 2.0, map.end.y - sz.y - 2.0)
			if not taken.any(func(t: Rect2) -> bool: return t.intersects(rect.grow(-2.0))):
				break
		taken.append(rect)
		_text(rect.position + Vector2(0, _bold.get_ascent(fs)), n[1], fs, n[2], false)

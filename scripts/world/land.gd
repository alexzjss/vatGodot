class_name WorldLand
extends RefCounted
# the lie of the open world: how high the ground is (as it is drawn) and what stops a walker

const CELL := 8.0
const MAX_SLOPE := 1.15     # metres up (or down) per metre that legs can manage
const WET_Z := 800.0        # water only lies in the far south: low ground elsewhere is dry
const BOUNDS := Rect2(-545.0, -890.0, 1090.0, 2320.0)

var n := 280
var nz := 500
var step := 4.0
var half := 560.0
var water := 12.6
var floor_y := 60.0
var heights := PackedFloat32Array()
var barrier: Array = []
var grid := {}              # Vector2i cell -> solids that reach into it

func load_world(data: Dictionary, path := "res://assets/world/heights.bin") -> void:
	n = int(data.n)
	nz = int(data.nz)
	step = float(data.step)
	half = n * step / 2.0
	water = float(data.water)
	floor_y = float(data.floor)
	barrier = data.barrier
	heights = FileAccess.get_file_as_bytes(path).to_float32_array()
	grid.clear()
	for o: Array in data.solids:
		var ex: float
		var ez: float
		if int(o[0]) == 0:
			ex = o[3]
			ez = o[3]
		else:
			ex = absf(o[3] * o[5]) + absf(o[4] * o[6])
			ez = absf(o[3] * o[6]) + absf(o[4] * o[5])
		for i in range(floori((o[1] - ex) / CELL), floori((o[1] + ex) / CELL) + 1):
			for j in range(floori((o[2] - ez) / CELL), floori((o[2] + ez) / CELL) + 1):
				var k := Vector2i(i, j)
				if not grid.has(k):
					grid[k] = []
				grid[k].append(o)

## every cell is two triangles, cut from (0, 1) to (1, 0)
func height(x: float, z: float) -> float:
	var w := n + 1
	var u := clampf((x + half) / step, 0.0, n - 0.0001)
	var v := clampf((z + half) / step, 0.0, nz - 0.0001)
	var i := int(u)
	var j := int(v)
	var a := u - i
	var b := v - j
	var k := j * w + i
	var q := heights[k + 1]
	var r := heights[k + w]
	if a + b <= 1.0:
		return heights[k] + (q - heights[k]) * a + (r - heights[k]) * b
	var s := heights[k + w + 1]
	return s + (r - s) * (1.0 - a) + (q - s) * (1.0 - b)

## more than 0: past the wall of violet air in the south
func beyond(x: float, z: float) -> float:
	if z < 840.0 or x > 90.0 or barrier.is_empty():
		return -1000.0
	for i in range(1, barrier.size()):
		var a: Array = barrier[i - 1]
		var b: Array = barrier[i]
		if z >= a[1] and z <= b[1]:
			return lerpf(a[0], b[0], (z - a[1]) / (b[1] - a[1])) - x
	if z < barrier[0][1]:
		return barrier[0][0] - x - (barrier[0][1] - z) * 1.5
	return -1000.0

## may a walker go from a to b (both on the ground)
func can_step(a: Vector3, b: Vector3) -> bool:
	if not BOUNDS.has_point(Vector2(b.x, b.z)) or beyond(b.x, b.z) > 0.0:
		return false
	var d := Vector2(b.x - a.x, b.z - a.z).length()
	if d < 0.0001:
		return true
	if b.z > WET_Z and height(b.x, b.z) < water - 1.8:
		return false
	# look a little ahead too, so that short steps do not creep up a wall
	var far := maxf(d, 0.6)
	var dir := Vector3(b.x - a.x, 0, b.z - a.z) / d
	return absf(height(a.x + dir.x * far, a.z + dir.z * far) - height(a.x, a.z)) / far <= MAX_SLOPE

func _near(x: float, z: float) -> Array:
	return grid.get(Vector2i(floori(x / CELL), floori(z / CELL)), [])

## is this point inside something solid
func inside(x: float, z: float, y: float, r := 0.25) -> bool:
	for o: Array in _near(x, z):
		var dx: float = x - o[1]
		var dz: float = z - o[2]
		if int(o[0]) == 0:
			if y <= o[4] and o[3] >= 0.7 and dx * dx + dz * dz < (o[3] + r) * (o[3] + r):
				return true
		elif y <= o[7] and absf(dx * o[5] - dz * o[6]) < o[3] + r and absf(dx * o[6] + dz * o[5]) < o[4] + r:
			return true
	return false

## pushes a body of radius r out of every solid it overlaps
func push_out(p: Vector3, r: float) -> Vector3:
	for o: Array in _near(p.x, p.z):
		var dx: float = p.x - o[1]
		var dz: float = p.z - o[2]
		if int(o[0]) == 0:
			var reach: float = o[3] + r
			var d := sqrt(dx * dx + dz * dz)
			if p.y <= o[4] and d < reach and d > 0.0001:
				p.x = o[1] + dx / d * reach
				p.z = o[2] + dz / d * reach
			continue
		if p.y > o[7]:
			continue
		var c: float = o[5]
		var s: float = o[6]
		var u := dx * c - dz * s
		var v := dx * s + dz * c
		var hw: float = o[3] + r
		var hd: float = o[4] + r
		if absf(u) >= hw or absf(v) >= hd:
			continue
		if hw - absf(u) < hd - absf(v):
			u = hw if u >= 0.0 else -hw
		else:
			v = hd if v >= 0.0 else -hd
		p.x = o[1] + u * c + v * s
		p.z = o[2] - u * s + v * c
	return p

## the nearest place to p that is not inside something solid
func free_spot(p: Vector3, r := 0.4) -> Vector3:
	p.y = height(p.x, p.z)
	if not inside(p.x, p.z, p.y, r):
		return p
	for ring in range(1, 24):
		for i in 16:
			var q := p + Vector3(sin(TAU * i / 16.0), 0, cos(TAU * i / 16.0)) * ring * 0.5
			q.y = height(q.x, q.z)
			if not inside(q.x, q.z, q.y, r) and absf(q.y - p.y) < 2.0:
				return q
	return p

## one frame of walking: slides along what it cannot cross, and stays on the ground
func walk(from: Vector3, move: Vector3, r := 0.4) -> Vector3:
	var parts := maxi(1, ceili(move.length() / 0.3))
	var p := from
	p.y = height(p.x, p.z)
	for i in parts:
		var m := move / parts
		var q := p
		for t: Vector3 in [m, Vector3(m.x, 0, 0), Vector3(0, 0, m.z)]:
			if t.length_squared() > 0.0 and can_step(p, p + t):
				q = p + t
				break
		q.y = height(q.x, q.z)
		q = push_out(q, r)
		if not can_step(p, q):
			q = p
		q.y = height(q.x, q.z)
		p = q
	return p

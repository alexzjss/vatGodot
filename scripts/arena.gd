class_name Arena
extends Node3D

const R := 13.0
var stone: Shader = preload("res://shaders/stone.gdshader")
var rng := RandomNumberGenerator.new()
var flickers: Array = []
var floaters: Array = []
var time := 0.0
var radius := R
var place := "courtyard"
## the look of this place (scripts/arena_themes.gd)
var theme: Dictionary = {}
var life: ArenaLife
var react: ArenaReact
var sky_mat: ShaderMaterial
var floor_mat_stage: ShaderMaterial   # the painted floor of a captured arena, which lights up under a blow
var shock := Vector4(0, 0, 9, 0)
var lamps_surge := 0.0
var sky_top := Color(0.012, 0.010, 0.050)
var sky_mid := Color(0.10, 0.045, 0.19)
var sky_low := Color(0.42, 0.10, 0.20)
var ambient := Color(0.30, 0.27, 0.55)
var ambient_energy := 0.3
var moon_energy := 1.1

func _ready() -> void:
	rng.seed = 7
	theme = ArenaThemes.of(place)
	_sky()
	_floor()
	_wall()
	_columns()
	_tower()
	_braziers()
	_banners()
	_debris()
	_air()
	_dress()

func _mat(a: Color, b: Color, scale: float, extra := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = stone
	m.set_shader_parameter("stone_a", a)
	m.set_shader_parameter("stone_b", b)
	m.set_shader_parameter("scale", scale)
	for k in extra:
		m.set_shader_parameter(k, extra[k])
	return m

func _glow_mat(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c * e
	return m

func _put(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, parent: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

func _cyl(top: float, bot: float, h: float, seg := 24) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bot
	c.height = h
	c.radial_segments = seg
	return c

func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 128
	t.ring_segments = 8
	return t

func _sky() -> void:
	var env := Environment.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = preload("res://shaders/stage_sky.gdshader")
	sky_mat.set_shader_parameter("top", sky_top)
	sky_mat.set_shader_parameter("mid", sky_mid)
	sky_mat.set_shader_parameter("low", sky_low)
	for k in ["moon_size", "stars", "clouds", "wind", "horizon", "aurora", "comet", "meteors", "cavern", "accent"]:
		sky_mat.set_shader_parameter(k, theme[k])
	sky_mat.set_shader_parameter("moon_color", theme.moon)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = ambient_energy
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.85
	env.glow_enabled = Settings.values.quality > 0
	env.glow_intensity = 0.6
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.0
	env.ssao_enabled = Settings.values.quality > 0
	env.ssao_radius = 0.8
	env.ssao_intensity = 2.5
	env.ssr_enabled = Settings.values.quality > 1
	env.volumetric_fog_enabled = Settings.values.quality > 0
	env.volumetric_fog_density = theme.fog_density
	env.volumetric_fog_albedo = theme.fog
	env.volumetric_fog_emission = (theme.fog as Color) * 0.025
	env.volumetric_fog_length = 70.0
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = theme.light
	moon.light_energy = moon_energy
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 45.0
	moon.light_volumetric_fog_energy = 1.4
	moon.rotation_degrees = Vector3(-38, 152, 0)
	add_child(moon)
	var key := DirectionalLight3D.new()
	key.light_color = theme.back
	key.light_energy = 0.45
	key.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	key.rotation_degrees = Vector3(-28, -35, 0)
	add_child(key)

func _floor() -> void:
	var floor_mat := _mat(Color(0.12, 0.11, 0.17), Color(0.27, 0.22, 0.27), 0.95, {"wet": 0.85, "moss_amount": 0.30})
	_put(_cyl(R + 0.6, R + 0.6, 0.4, 96), floor_mat, Vector3(0, -0.2, 0))
	var out := _mat(Color(0.06, 0.055, 0.09), Color(0.12, 0.10, 0.14), 0.5, {"moss_amount": 0.55})
	_put(_cyl(60, 60, 0.4, 64), out, Vector3(0, -0.45, 0))
	# the clock set into the floor
	var gold := _glow_mat(Color(1.0, 0.48, 0.16), 1.5)
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color(0.32, 0.20, 0.09)
	bronze.metallic = 0.85
	bronze.roughness = 0.35
	for r in [3.2, 6.4, 6.75, 11.6]:
		var t := _put(_torus(r - 0.05, r + 0.05), gold if r == 6.4 else bronze, Vector3(0, 0.0, 0))
		t.scale.y = 0.18
	for i in 60:
		var a := TAU * i / 60.0
		var big := i % 5 == 0
		var len_ := 0.9 if big else 0.28
		var p := Vector3(sin(a), 0, cos(a)) * (6.0 - len_ * 0.5)
		_put(_box(Vector3(0.13 if big else 0.04, 0.012, len_)), gold if big else bronze, p + Vector3(0, 0.008, 0), Vector3(0, a, 0))

func _wall() -> void:
	var brick := _mat(Color(0.15, 0.12, 0.19), Color(0.26, 0.19, 0.24), 1.25, {"bricks": true, "moss_amount": 0.38})
	var cap := _mat(Color(0.22, 0.19, 0.25), Color(0.32, 0.27, 0.30), 0.8, {"moss_amount": 0.25})
	var n := 44
	for i in n:
		var a := TAU * i / n
		var p := Vector3(sin(a), 0, cos(a)) * (R + 0.9)
		var broken := rng.randf() < 0.22
		var h := rng.randf_range(0.35, 0.8) if broken else 1.25
		_put(_box(Vector3(TAU * (R + 0.9) / n * 1.01, h, 0.6)), brick, p + Vector3(0, h * 0.5, 0), Vector3(0, a, 0))
		if not broken:
			_put(_box(Vector3(TAU * (R + 0.9) / n * 0.92, 0.18, 0.82)), cap, p + Vector3(0, h + 0.09, 0), Vector3(0, a, 0))

func _columns() -> void:
	var st := _mat(Color(0.17, 0.14, 0.22), Color(0.29, 0.23, 0.28), 1.4, {"bricks": true, "moss_amount": 0.4})
	var trim := _mat(Color(0.25, 0.21, 0.27), Color(0.36, 0.29, 0.31), 1.0, {"moss_amount": 0.2})
	for i in 14:
		var a := TAU * (i + 0.5) / 14.0
		var p := Vector3(sin(a), 0, cos(a)) * (R + 2.6)
		var h := rng.randf_range(2.0, 4.0) if i % 3 == 1 else 6.2
		_put(_box(Vector3(1.25, 0.5, 1.25)), trim, p + Vector3(0, 0.25, 0), Vector3(0, a, 0))
		_put(_cyl(0.40, 0.50, h, 14), st, p + Vector3(0, 0.5 + h * 0.5, 0))
		for k in int(h / 2.0):
			_put(_cyl(0.56, 0.56, 0.16, 14), trim, p + Vector3(0, 1.6 + k * 2.0, 0))
		if h > 5.0:
			_put(_box(Vector3(1.3, 0.45, 1.3)), trim, p + Vector3(0, h + 0.7, 0), Vector3(0, a, 0))
			# a pointed arch towards the neighbour
			for k in 9:
				var u := (k + 0.5) / 9.0
				var a2 := a + TAU / 14.0 * u
				if (i + 1) % 3 == 1 and u > 0.45:
					continue
				var rr := R + 2.6
				var y := h + 0.75 + (1.0 - absf(u - 0.5) * 2.0) * 1.5
				var slope := (1.0 if u < 0.5 else -1.0) * 0.75
				_put(_box(Vector3(TAU * rr / 14.0 / 9.0 * 1.45, 0.42, 0.7)), st, Vector3(sin(a2) * rr, y, cos(a2) * rr), Vector3(0, a2, slope * 0.62))

func _tower() -> void:
	var st := _mat(Color(0.07, 0.055, 0.11), Color(0.13, 0.09, 0.15), 0.55, {"bricks": true, "moss_amount": 0.2})
	var roof := StandardMaterial3D.new()
	roof.albedo_color = Color(0.035, 0.02, 0.055)
	roof.roughness = 0.7
	var lit := _glow_mat(Color(1.0, 0.56, 0.20), 2.2)
	var base := Vector3(-13.0, 0, -31.0)
	_put(_box(Vector3(7.5, 17, 6)), st, base + Vector3(0, 8.5, 0))
	_put(_box(Vector3(8.4, 0.8, 6.8)), st, base + Vector3(0, 17.2, 0))
	_put(_cyl(0.0, 5.6, 9.0, 4), roof, base + Vector3(0, 22.0, 0), Vector3(0, PI / 4, 0))
	var face := base + Vector3(0, 13.0, 3.1)
	_put(_cyl(2.5, 2.5, 0.1, 48), _glow_mat(Color(1.0, 0.72, 0.42), 1.15), face, Vector3(PI / 2, 0, 0))
	var dark := _glow_mat(Color(0.07, 0.02, 0.05), 1.0)
	_put(_torus(2.45, 2.75), roof, face + Vector3(0, 0, 0.1), Vector3(PI / 2, 0, 0))
	for i in 12:
		var a := TAU * i / 12.0
		_put(_box(Vector3(0.14, 0.45, 0.05)), dark, face + Vector3(sin(a) * 2.0, cos(a) * 2.0, 0.09), Vector3(0, 0, -a))
	_put(_box(Vector3(0.18, 1.9, 0.05)), dark, face + Vector3(0.0, 0.85, 0.14))
	_put(_box(Vector3(0.24, 1.3, 0.05)), dark, face + Vector3(-0.5, 0.3, 0.16), Vector3(0, 0, 1.05))
	# the rest of the dead city
	for i in 46:
		var a := TAU * i / 46.0 + rng.randf() * 0.08
		var d := rng.randf_range(26.0, 48.0)
		var p := Vector3(sin(a) * d, 0, cos(a) * d)
		var s := Vector3(rng.randf_range(2.5, 6.0), rng.randf_range(2.5, 10.0), rng.randf_range(2.5, 5.0))
		_put(_box(s), st, p + Vector3(0, s.y * 0.5, 0), Vector3(0, a, 0))
		if rng.randf() < 0.55:
			_put(_cyl(0.0, s.x * 0.72, rng.randf_range(2.0, 5.0), 4), roof, p + Vector3(0, s.y + 1.4, 0), Vector3(0, a + PI / 4, 0))
		for k in rng.randi_range(0, 4):
			var w := Vector3(rng.randf_range(-s.x, s.x) * 0.35, rng.randf_range(1.0, s.y * 0.9), -s.z * 0.5 - 0.03)
			_put(_box(Vector3(0.22, 0.5, 0.04)), lit, p + Vector3(0, w.y, 0) + Basis(Vector3.UP, a) * Vector3(w.x, 0, w.z))

func flame(parent: Node, pos: Vector3, size: float, hot := Color(1.0, 0.82, 0.35), cold := Color(0.95, 0.18, 0.05)) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/flame.gdshader")
	m.set_shader_parameter("hot", hot)
	m.set_shader_parameter("cold", cold)
	var q := QuadMesh.new()
	q.size = Vector2(size, size * 1.7)
	_put(q, m, pos + Vector3(0, size * 0.7, 0), Vector3.ZERO, parent)

func sparks(pos: Vector3, amount: int, color: Color, spread: Vector3, rise: float, life: float, size: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.visibility_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 20, 40))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = spread
	pm.direction = Vector3.UP
	pm.spread = 35.0
	pm.initial_velocity_min = rise * 0.4
	pm.initial_velocity_max = rise
	pm.gravity = Vector3(0, 0.15, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 2.5
	pm.scale_min = 0.4
	pm.scale_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.15, 1))
	curve.add_point(Vector2(1, 0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size * 1.6)
	var m := _glow_mat(color, 4.0)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 1.2
	m.distance_fade_max_distance = 4.5
	q.material = m
	p.draw_pass_1 = q
	p.position = pos
	add_child(p)
	return p

func _braziers() -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.05, 0.04, 0.055)
	iron.metallic = 0.8
	iron.roughness = 0.4
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var p := Vector3(sin(a), 0, cos(a)) * (R - 0.7)
		_put(_cyl(0.07, 0.22, 1.1, 8), iron, p + Vector3(0, 0.55, 0))
		_put(_cyl(0.42, 0.22, 0.32, 10), iron, p + Vector3(0, 1.22, 0))
		_put(_torus(0.40, 0.48), iron, p + Vector3(0, 1.38, 0))
		flame(self, p + Vector3(0, 1.3, 0), 0.75)
		flame(self, p + Vector3(0.12, 1.3, 0.05), 0.45)
		sparks(p + Vector3(0, 1.6, 0), 26, Color(1.0, 0.42, 0.10), Vector3(0.25, 0.1, 0.25), 1.6, 2.4, 0.028)
		var l := OmniLight3D.new()
		l.position = p * 0.96 + Vector3(0, 2.1, 0)
		l.light_color = Color(1.0, 0.46, 0.16)
		l.light_energy = 3.2
		l.omni_range = 8.5
		l.shadow_enabled = i % 2 == 0
		l.light_volumetric_fog_energy = 2.2
		add_child(l)
		flickers.append([l, l.light_energy, rng.randf() * 9.0])

func _banners() -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/banner.gdshader")
	for i in [1, 2, 4, 5, 7, 8, 10, 11, 12, 13]:
		var a: float = TAU * (i + 0.5) / 14.0
		var q := PlaneMesh.new()
		q.size = Vector2(1.25, 3.6)
		q.subdivide_depth = 24
		q.subdivide_width = 8
		q.orientation = PlaneMesh.FACE_Z
		var p := Vector3(sin(a), 0, cos(a)) * (R + 1.95)
		_put(q, m, p + Vector3(0, 4.0, 0), Vector3(0, a + PI, 0))

func _debris() -> void:
	var st := _mat(Color(0.15, 0.12, 0.2), Color(0.28, 0.22, 0.28), 2.2, {"moss_amount": 0.2})
	var glow := _glow_mat(Color(0.95, 0.2, 0.42), 2.4)
	for i in 34:
		var a := rng.randf() * TAU
		var rock := SphereMesh.new()
		var s := rng.randf_range(0.12, 0.7)
		rock.radius = s
		rock.height = s * 1.5
		rock.radial_segments = 6
		rock.rings = 3
		var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(R + 3.5, R + 12.0) + Vector3(0, rng.randf_range(3.0, 10.0), 0)
		var mi := _put(rock, st, p, Vector3(rng.randf() * 3, rng.randf() * 3, rng.randf() * 3))
		floaters.append([mi, p, rng.randf() * TAU])
	# rubble lying round the edge
	for i in 90:
		var a := rng.randf() * TAU
		var s := Vector3(rng.randf_range(0.08, 0.4), rng.randf_range(0.05, 0.22), rng.randf_range(0.08, 0.35))
		var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(R - 1.2, R + 0.5)
		_put(_box(s), st, p + Vector3(0, s.y * 0.3, 0), Vector3(rng.randf() * 0.4, rng.randf() * 3, rng.randf() * 0.4))

func _air() -> void:
	sparks(Vector3(0, 0.8, 0), 320, Color(1.0, 0.36, 0.10), Vector3(12, 1.0, 12), 0.5, 7.0, 0.020)
	sparks(Vector3(0, 2.5, 0), 140, Color(0.35, 0.55, 1.0), Vector3(12, 2.0, 12), 0.15, 9.0, 0.016)

## weather, living things and the answer of the ground, the same for every arena
func _dress() -> void:
	for w: String in theme.weather:
		add_child(ArenaWeather.make(w, radius, theme.accent))
	life = ArenaLife.new()
	add_child(life)
	life.setup(self, theme.life)
	react = ArenaReact.new()
	react.kind = theme.react
	add_child(react)

## a lamp that flickers like a flame
func lamp(pos: Vector3, color: Color, energy: float, reach: float, parent: Node = self) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	parent.add_child(l)
	flickers.append([l, energy, rng.randf() * 9.0])
	return l

func sky_flash(k: float) -> void:
	sky_mat.set_shader_parameter("flash", k)

## a heavy blow reached the floor at `pos`; power 0.5 (a strong hit) to 1.5 (an ultimate)
func strike_ground(pos: Vector3, power: float, _color := Color.WHITE) -> void:
	if react == null:
		return
	react.strike(pos, power)
	life.startle(power)
	lamps_surge = maxf(lamps_surge, minf(power, 1.0))
	shock = Vector4(pos.x, pos.z, 0.0, power)

func _process(dt: float) -> void:
	time += dt
	lamps_surge = maxf(0.0, lamps_surge - dt * 2.5)
	for f in flickers:
		f[0].light_energy = f[1] * (0.85 + 0.15 * sin(time * 9.0 + f[2]) + 0.08 * sin(time * 23.0 + f[2] * 3.0) + lamps_surge * 0.5)
	for f in floaters:
		f[0].position = f[1] + Vector3(0, sin(time * 0.6 + f[2]) * 0.35, 0)
		f[0].rotate_y(dt * 0.12)
	if floor_mat_stage and shock.z < 1.0:
		shock.z += dt
		floor_mat_stage.set_shader_parameter("shock", shock)

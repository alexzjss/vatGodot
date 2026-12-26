class_name VfxPower
extends RefCounted

const TYPES := [
	&"lightning", &"fire", &"wind", &"water", &"poison", &"smoke", &"mist", &"gust",
	&"slash", &"arc", &"crescent", &"burst", &"hit_mark", &"blast", &"ring", &"shockwave",
	&"beam", &"ray", &"pillar", &"wall", &"ground_hazard", &"scar", &"crack",
	&"dome", &"shield", &"orb", &"aura", &"rasen", &"wave", &"gyre", &"tornado", &"bolt",
	&"rush", &"storm", &"glint", &"ground_flash", &"light_hit", &"heavy_hit", &"hurt", &"perfect", &"guard", &"break",
	&"embers", &"serpent", &"tentacle", &"splash", &"pool", &"sparks", &"star", &"pane", &"glass",
	&"flames", &"wisp", &"puff", &"dust_ring", &"chunks", &"speed_lines",
	&"arco", &"chao", &"feixe", &"choque", &"cruz", &"fagulha",
	&"stormblade", &"horse_fire", &"hex_shield", &"snow_burst", &"lance_aura",
	&"shatter", &"flame_chain", &"void_orbs", &"cloak", &"threads", &"bolt_step",
]

const DEFAULT_COLORS := {
	&"fire": Color("#ff7328"), &"wind": Color("#a7dfd7"), &"water": Color("#5eb9ff"),
	&"poison": Color("#9bbc53"), &"smoke": Color("#737b85"), &"mist": Color("#b7cfdf"),
	&"perfect": Color("#ffb638"), &"guard": Color("#98b6ee"), &"break": Color("#ff636c"),
	&"hurt": Color("#ff8157"), &"heavy_hit": Color("#ff9861"), &"light_hit": Color("#edd4a2"),
	&"horse_fire": Color("#ff6b27"), &"flame_chain": Color("#ff7824"),
	&"snow_burst": Color("#cbe8ff"), &"void_orbs": Color("#9268e7"), &"cloak": Color("#5a57b7"),
}

const LONG_DARK := [&"beam", &"ray", &"feixe", &"storm"]
const SHORT_DARK := [&"blast", &"rush", &"bolt_step"]

var gust_origin := Vector3.ZERO
var gust_strength := 0.0


func warm(parent: Node3D) -> Array[VfxReal.Effect]:
	var instances: Array[VfxReal.Effect] = []
	for i in TYPES.size():
		var effect := create(TYPES[i], {"seed": i})
		effect.name = TYPES[i]
		effect.position = Vector3(float(i % 8 - 4) * 1.2, floorf(float(i) / 8.0) * 0.8, 0.0)
		parent.add_child(effect)
		instances.append(effect)
	return instances


func create(kind: StringName, options := {}) -> VfxReal.Effect:
	if not TYPES.has(kind):
		return null
	var default_duration := 0.40 if kind in [&"light_hit", &"heavy_hit", &"hurt", &"perfect", &"guard", &"break"] else 0.65
	if kind in [&"smoke", &"mist", &"ground_hazard", &"scar", &"crack"]:
		default_duration = 1.2
	var effect := VfxReal.Effect.new(float(options.get("duration", default_duration)))
	var aim: Vector3 = options.get("target", Vector3(0.0, 1.5, -2.0))
	var tint: Color = options.get("color", DEFAULT_COLORS.get(kind, Color("#6ca3ff")))
	var size := maxf(0.02, float(options.get("size", 1.0)))
	var seed := int(options.get("seed", 1))
	var zero := Vector3.ZERO
	var floor_pos := Vector3.UP * 0.045
	var profile := VfxReal.Profile
	var ink := VfxTinta.Profile
	var forward := VfxFormas.horizontal(aim)
	var hot := tint.lerp(Color.WHITE, 0.8)
	match kind:
		&"lightning", &"bolt":
			VfxReal.lightning(effect, zero, aim, tint, size * 0.11, seed)
		&"fire", &"wind", &"water", &"poison", &"smoke", &"mist", &"gust", &"embers", &"splash", &"flames", &"wisp", &"puff":
			var profiles := {&"fire": profile.FIRE, &"wind": profile.WIND, &"water": profile.WATER,
				&"poison": profile.POISON, &"smoke": profile.SMOKE, &"mist": profile.MIST, &"gust": profile.WIND,
				&"embers": profile.FIRE, &"splash": profile.WATER, &"flames": profile.FIRE, &"wisp": profile.FIRE, &"puff": profile.SMOKE}
			var drift := VfxFormas.horizontal(aim) * 2.5 if kind in [&"wind", &"gust", &"water"] else Vector3.UP * 0.8
			VfxReal.plume(effect, profiles[kind], zero, drift, tint, size * (2.0 if kind == &"mist" else 1.0), seed)
		&"slash", &"arc", &"crescent", &"arco":
			VfxFormas.slash(effect, zero, forward, size, tint)
		&"cruz":
			VfxFormas.slash(effect, zero, forward, size, tint)
			VfxFormas.slash(effect, zero, forward.cross(Vector3.UP), size, tint)
		&"beam", &"ray", &"feixe":
			VfxFormas.beam(effect, zero, aim, size * 0.48, tint)
			VfxReal.lightning(effect, zero, aim, tint, size * 0.06, seed)
		&"pillar", &"chao", &"wall":
			var count := 5 if kind == &"wall" else 1
			for i in count:
				VfxFormas.pillar(effect, forward * (i - count / 2.0 + 0.5) * size, size * 0.65, size * 2.8, tint)
		&"ring", &"shockwave", &"ground_flash", &"ground_hazard", &"scar", &"crack", &"pool", &"dust_ring":
			var persistent := kind in [&"ground_hazard", &"scar", &"crack", &"pool"]
			VfxFormas.disk(effect, ink.HAZARD if persistent else ink.RING, floor_pos,
				size * 2.0, tint, 1.05 if persistent else 2.2)
		&"light_hit", &"heavy_hit", &"hurt", &"perfect", &"guard", &"break", &"fagulha", &"choque", &"glint", &"hit_mark", &"sparks", &"star":
			var count := 12
			var speed := 7.0
			match kind:
				&"heavy_hit", &"perfect": count = 22
				&"guard": count = 8
				&"break": count = 30
				&"glint", &"star": count = 1
			if kind in [&"heavy_hit", &"break", &"perfect"]:
				speed = 9.0
				var mark := VfxFormas.card(effect, ink.BURST, zero, Vector2.ONE * size, tint, Vector3.ZERO, 1.4)
				mark.rotation.y = atan2(forward.x, forward.z)
			effect.attach(VfxReal.QUAD, VfxReal.material_for(profile.SPARK, tint, hot, true, seed),
				zero, Vector3.ONE * size * 0.48, Vector3.ZERO, 1.3)
			VfxReal.sparks(effect, zero, tint, hot, seed, count, speed)
		&"hex_shield":
			VfxFormas.hex_shield(effect, zero, size, tint, seed)
		&"dome", &"shield", &"orb", &"void_orbs":
			var count := 3 if kind == &"void_orbs" else 1
			for i in count:
				var sphere := SphereMesh.new()
				sphere.radial_segments = 16 if kind == &"hex_shield" else 32
				sphere.rings = 8 if kind == &"hex_shield" else 16
				var at := Vector3.RIGHT * (i - count / 2.0 + 0.5) * size
				effect.attach(sphere, VfxReal.material_for(profile.WIND, tint, hot, false, seed + i),
					at, Vector3.ONE * size, Vector3.UP * 0.45, 1.22)
		&"wave", &"gyre", &"tornado", &"rasen", &"aura", &"rush", &"cloak", &"lance_aura":
			var count := 4 if kind in [&"tornado", &"rasen"] else 2
			for i in count:
				var center := Vector3.UP * float(i) * size * 0.41
				VfxFormas.disk(effect, ink.RING, center + floor_pos, size * (1.4 + i * 0.25), tint, 1.32)
				VfxReal.plume(effect, profile.WIND, center, forward * 0.75 + Vector3.UP, tint, size, seed + i, 3)
		&"stormblade", &"threads", &"bolt_step", &"storm", &"speed_lines":
			var count := 4 if kind == &"storm" else 2
			for i in count:
				var shift := Vector3.RIGHT * (i - count / 2.0 + 0.5) * size * 0.32
				VfxReal.lightning(effect, shift, aim + shift, tint, size * 0.09, seed + i * 11)
			if kind == &"bolt_step":
				VfxFormas.disk(effect, ink.RING, floor_pos, size, tint, 2.0)
		&"horse_fire", &"flame_chain", &"serpent", &"tentacle":
			var count := 9 if kind in [&"flame_chain", &"serpent", &"tentacle"] else 3
			for i in count:
				var t := float(i) / float(count - 1)
				var sweep := forward.cross(Vector3.UP) * sin(t * TAU) * size * 0.65
				var p := profile.FIRE if kind in [&"horse_fire", &"flame_chain"] else profile.POISON
				VfxReal.plume(effect, p, aim * t + sweep, Vector3.UP * 1.7, tint, size, seed + i, 4)
		&"pane", &"glass", &"chunks", &"shatter":
			VfxFormas.shards(effect, zero, size, tint, seed, kind != &"pane")
		&"snow_burst", &"burst", &"blast":
			var p := profile.MIST if kind == &"snow_burst" else profile.SMOKE
			VfxReal.plume(effect, p, zero, Vector3.UP * 0.8, tint, size * 1.7, seed)
			VfxReal.sparks(effect, zero, tint, hot, seed, 18, 6.0)
			VfxFormas.disk(effect, ink.RING, floor_pos, size * 2.0, tint, 2.8)
	effect.darken = clampf(float(options.get("darken",
		0.52 if kind in LONG_DARK else (0.22 if kind in SHORT_DARK else 0.0))), 0.0, 1.0)
	return effect


func push_gust(origin: Vector3, strength: float) -> void:
	gust_origin = origin
	gust_strength = clampf(strength, 0.0, 1.0)


func step(delta: float) -> void:
	gust_strength *= exp(-4.2 * maxf(delta, 0.0))
	if gust_strength < 0.05:
		gust_strength = 0.0


func blow(at: Vector3) -> Vector3:
	var offset := at - gust_origin
	offset.y = 0.0
	var distance := offset.length()
	var force := gust_strength * minf(1.0, distance * 2.0) / (1.0 + distance * 0.16)
	return offset.normalized() * force + Vector3.UP * force * 0.35


func lens_distort(_at: Vector3, _strength := 1.0) -> void:
	pass

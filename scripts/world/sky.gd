extends RefCounted

const Data = preload("res://scripts/world/structures_data.gd")
const TerrainNoise = preload("res://scripts/world/noise.gd")
const Ambience = preload("res://scripts/world/ambience.gd")


static func hour(time: float) -> Dictionary:
	var t := fposmod(time, 1.0)
	var i := 1
	while Data.DAYS[i][0] < t:
		i += 1
	var from: Array = Data.DAYS[i - 1]
	var to: Array = Data.DAYS[i]
	var weight := TerrainNoise.smooth(from[0], to[0], t)
	var light := {}
	for key: String in from[1]:
		var color: Array = []
		for channel in 3:
			color.append(lerpf(from[1][key][channel], to[1][key][channel], weight))
		light[key] = color
	return light


static func dark(time: float) -> float:
	var t := fposmod(time, 1.0)
	return maxf(TerrainNoise.smooth(0.76, 0.87, t), 1.0 - TerrainNoise.smooth(0.20, 0.30, t))


static func _color(rgb: Array) -> Color:
	return Color(rgb[0], rgb[1], rgb[2])


static func build(x: float, z: float, time: float) -> Node3D:
	var world := Node3D.new()
	world.name = "Ceu"
	var ambient := WorldEnvironment.new()
	var environment := Environment.new()
	var palette := hour(time)
	var climate := Ambience.climate(x, z, time)
	var horizon := ProceduralSkyMaterial.new()
	horizon.sky_top_color = _color(palette.top)
	horizon.sky_horizon_color = _color(palette.hor)
	horizon.ground_horizon_color = horizon.sky_horizon_color
	horizon.ground_bottom_color = _color(palette.deep)
	var dome := Sky.new()
	dome.sky_material = horizon
	environment.sky = dome
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = _color(palette.shade)
	environment.ambient_light_energy = 0.8
	environment.fog_enabled = true
	environment.fog_light_color = _color(palette.fog)
	environment.fog_density = 0.0006 * climate.mist
	ambient.environment = environment
	world.add_child(ambient)
	var sun := DirectionalLight3D.new()
	sun.light_color = _color(palette.sun)
	sun.rotation = Vector3(deg_to_rad(-38.0), TAU * time, 0)
	sun.light_energy = lerpf(1.0, 0.22, dark(time))
	sun.shadow_enabled = true
	world.add_child(sun)
	return world

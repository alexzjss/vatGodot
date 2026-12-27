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
	var dome := Sky.new()
	dome.sky_material = ProceduralSkyMaterial.new()
	environment.sky = dome
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.fog_enabled = true
	ambient.environment = environment
	world.add_child(ambient)
	var sun := DirectionalLight3D.new()
	update_light(environment, sun, time, climate.mist, 0.0)
	sun.shadow_enabled = true
	world.add_child(sun)
	if DisplayServer.get_name() != "headless":
		var rig := SkyRig.new()
		rig.name = "Exterior"
		world.add_child(rig)
		var materials := ArtMaterials.new()
		rig.build({"id": "wild", "sky": {"is_interior": false, "zenith": palette.top,
			"horizon": palette.hor, "has_stars": dark(time) > 0.5, "has_moon": dark(time) > 0.5,
			"ridge_height": 0.13}}, materials)
		update_dome(rig, sun, time)
	return world


static func update_light(env: Environment, sun: DirectionalLight3D, time: float, mist: float, rain: float) -> void:
	var palette := hour(time)
	var night := dark(time)
	var horizon := env.sky.sky_material as ProceduralSkyMaterial
	horizon.sky_top_color = _color(palette.top).linear_to_srgb()
	horizon.sky_horizon_color = _color(palette.hor).linear_to_srgb()
	horizon.ground_horizon_color = horizon.sky_horizon_color
	horizon.ground_bottom_color = _color(palette.deep).linear_to_srgb()
	env.ambient_light_color = _color(palette.shade).linear_to_srgb().lerp(Color.WHITE, 0.46 * (1.0 - night))
	env.ambient_light_energy = lerpf(0.85, 0.34, night)
	env.fog_light_color = _color(palette.fog).linear_to_srgb()
	env.fog_density = 0.0006 * mist + rain * 0.004
	sun.light_color = _color(palette.sun).linear_to_srgb()
	sun.rotation = Vector3(deg_to_rad(-38.0), TAU * time, 0)
	sun.light_energy = lerpf(1.15, 0.20, night)


static func update_dome(rig: SkyRig, sun: DirectionalLight3D, time: float) -> void:
	var palette := hour(time)
	var material := rig.dome.material_override as ShaderMaterial
	material.set_shader_parameter(&"zenith", Vector3(palette.top[0], palette.top[1], palette.top[2]))
	material.set_shader_parameter(&"horizon", Vector3(palette.hor[0], palette.hor[1], palette.hor[2]))
	material.set_shader_parameter(&"sun_direction", sun.transform.basis.z)
	material.set_shader_parameter(&"sun_color", Vector3(palette.sun[0], palette.sun[1], palette.sun[2]))
	material.set_shader_parameter(&"has_sun", dark(time) <= 0.5)
	material.set_shader_parameter(&"has_stars", dark(time) > 0.5)
	material.set_shader_parameter(&"has_moon", dark(time) > 0.5)


static func update_scenery(materials: ArtMaterials, sun: DirectionalLight3D, time: float, rain: float,
		mist := 0.0, distance_scale := 1.0) -> void:
	var palette := hour(time)
	materials.set_stage({
		"lights": [
			{"role": "sun", "direction": -sun.transform.basis.z, "color": Vector3(palette.sun[0], palette.sun[1], palette.sun[2])},
			{"role": "shade", "color": palette.shade}, {"role": "deep", "color": palette.deep},
		],
		"fog": {"color": palette.fog, "near": 34.0, "far": lerpf(480.0, 130.0, maxf(rain, mist * 0.65)) * distance_scale,
			"strength": lerpf(0.45, 0.80, mist)},
	})

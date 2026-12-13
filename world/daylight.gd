extends RefCounted
const Terrain := preload("res://world/terrain.gd")
const Car := preload("res://simulation/car.gd")
const DAY := 1200.0
var rate := 1.0
var seconds := 505.0
var night := 0.0
var sunset := 0.0
var water := ShaderMaterial.new()
var lamps: Array[OmniLight3D] = []
var headlights: Array[SpotLight3D] = []
var refresh := 0.0

func setup(game: Node) -> void:
	water.shader = preload("res://art/ocean.gdshader")
	var ocean := PlaneMesh.new()
	ocean.size = Vector2(9400,7600)
	water.set_shader_parameter("coastmap",ImageTexture.create_from_image(Terrain.shore))
	ocean.material = water
	game.island.water.mesh = ocean
	for i in 10:
		var bulb := OmniLight3D.new()
		bulb.omni_range = 10.5
		bulb.omni_attenuation = 1.15
		bulb.light_energy = 2.25
		bulb.visible = false
		game.scene.add_child(bulb)
		lamps.append(bulb)
	for i in 6:
		var light := SpotLight3D.new()
		light.spot_angle = 27.0
		light.spot_range = 15.0
		light.light_color = Color("fff2cc")
		light.light_energy = 4.0
		light.visible = false
		game.scene.add_child(light)
		headlights.append(light)
	update(game,0)

func update(game: Node,dt: float) -> void:
	seconds = fposmod(seconds+dt*rate,DAY)
	var height := -cos(TAU*seconds/DAY)
	night = 1-smoothstep(-0.31,0.08,height)
	sunset = 1-smoothstep(0.0,0.45,absf(height-0.075))
	var sunlight := Color.WHITE.lerp(Color("ffb77c"),sunset).lerp(Color("8b85de"),night)
	game.sun.light_color = sunlight
	game.sun.light_energy = lerpf(1.0,0.52,night)
	game.sun.rotation_degrees = Vector3(-22-31*maxf(height,0.0)-20*night,seconds*0.13-102,0)
	water.set_shader_parameter("sunset",sunset)
	water.set_shader_parameter("night",night)
	game.street_material.set_shader_parameter("night",night)
	game.fleet.material.set_shader_parameter("night",night)
	water.set_shader_parameter("time_of_day",seconds)
	refresh -= dt
	if refresh <= 0:
		refresh = 0.35
		var near: Array[Vector3] = []
		var focus := Vector3(game.pos.x,0,game.pos.y)
		if night > 0.08:
			for p: Vector3 in game.island.lamps:
				if p.distance_squared_to(focus) < 1350:
					near.append(p)
			near.sort_custom(func(a: Vector3,b: Vector3) -> bool: return a.distance_squared_to(focus) < b.distance_squared_to(focus))
		for i in lamps.size():
			lamps[i].visible = i < near.size()
			if i < near.size():
				lamps[i].position = near[i]
				var pier := absf(near[i].x)<167 and near[i].z< -94 and near[i].z> -137
				lamps[i].light_color = Color("63ffcc") if pier else (Color("ff82af") if near[i].y < 3.9 else Color("ffe295"))
				lamps[i].light_energy = 2.25*night
	var drivers: Array[Car] = []
	if night > 0.08:
		if game.riding:
			drivers.append(game.riding)
		for car: Car in game.cars:
			if car != game.riding and not car.pilot.is_empty() and car.pos.distance_squared_to(game.pos) < 880:
				drivers.append(car)
				if drivers.size() >= 3:
					break
	for j in headlights.size():
		var i := j>>1
		var light := headlights[j]
		light.visible = i < drivers.size()
		if light.visible:
			var car := drivers[i]
			light.position = car.position+car.transform.basis*Vector3(-0.62 if j%2 else 0.62,0.86,car.half_axis+car.radius)
			light.rotation = Vector3(-0.17,car.heading+PI,0)
			light.light_energy = 4.0*night

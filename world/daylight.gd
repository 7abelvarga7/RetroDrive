extends RefCounted
const Terrain := preload("res://world/terrain.gd")
const Car := preload("res://simulation/car.gd")
const DAY := 1200.0
var rate := 1.0
var seconds := 505.0
var night := 0.0
var sunset := 0.0
var skybox := PanoramaSkyMaterial.new()
var water := ShaderMaterial.new()
var lamps: Array[OmniLight3D] = []
var headlights: Array[SpotLight3D] = []
var refresh := 0.0
var selected: Array[Vector3] = []

func setup(game: Node) -> void:
	water.shader = preload("res://art/ocean.gdshader")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.sky = Sky.new()
	skybox.panorama = load("res://assets/sky/PSX_Daysky_HDRI/DAYSKY.hdr")
	skybox.filter = false
	env.sky.sky_material = skybox
	game.camera.environment = env
	water.set_shader_parameter("horizon",skybox.panorama)
	var ocean := PlaneMesh.new()
	ocean.size = Vector2(9400,7600)
	water.set_shader_parameter("coastmap",ImageTexture.create_from_image(Terrain.shore))
	ocean.material = water
	game.island.water.mesh = ocean
	# Reserve one of the eight GL omni slots for the weather beacon.
	for i in 7:
		var bulb := OmniLight3D.new()
		bulb.omni_range = 10.5
		bulb.omni_attenuation = 1.15
		bulb.light_energy = 0.0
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
	game.camera.environment.background_energy_multiplier = lerpf(0.88,0.025,night)*(1-0.45*game.weather.rain)
	game.camera.environment.background_color = sunlight
	game.fleet.catalog.daylight(night,sunset,seconds,game.weather.rain)
	game.sun.light_color = sunlight
	game.sun.light_energy = lerpf(1.0,0.52,night)
	# Keep shadow texels stable while the daylight palette changes.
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
		selected.clear()
		for p in near:
			if p not in selected: selected.append(p)
			if selected.size()==lamps.size(): break
	# A slot retains its light until it has faded. Never teleport a lit bulb.
	var waiting := selected.duplicate()
	for lamp in lamps:
		if lamp.visible: waiting.erase(lamp.position)
	for lamp in lamps:
		if lamp.visible and lamp.position not in selected:
			lamp.light_energy = move_toward(lamp.light_energy,0,dt*10)
			if lamp.light_energy>0: continue
			lamp.visible = false
		if not lamp.visible and not waiting.is_empty():
			var point: Vector3 = waiting.pop_front()
			lamp.position = point
			var pier := absf(point.x)<167 and point.z< -94 and point.z> -137
			lamp.light_color = Color("63ffcc") if pier else (Color("ff82af") if point.y < 3.9 else Color("ffe295"))
			lamp.visible = true
		if lamp.visible:
			lamp.light_energy = move_toward(lamp.light_energy,2.25*night,dt*9)
	align_headlights(game)

func align_headlights(game: Node) -> void:
	var drivers: Array[Car] = []
	if night > 0.08:
		if game.riding:
			drivers.append(game.riding)
		var nearby: Array[Car] = []
		for car: Car in game.cars:
			if car!=game.riding and not car.pilot.is_empty() and car.visible and car.pos.distance_squared_to(game.pos)<1600:
				nearby.append(car)
		nearby.sort_custom(func(a: Car,b: Car) -> bool: return a.pos.distance_squared_to(game.pos)<b.pos.distance_squared_to(game.pos))
		for car in nearby:
			if drivers.size()>=3: break
			drivers.append(car)
	for j in headlights.size():
		var i := j>>1
		var light := headlights[j]
		light.visible = i < drivers.size()
		if light.visible:
			var car := drivers[i]
			var offset := car.radius*0.60*(-1 if j%2 else 1)
			light.position = car.position+car.transform.basis*Vector3(offset,0.71,car.half_axis+car.radius-0.35)
			light.rotation = Vector3(-0.205,car.heading+PI,0)
			var fade := 1.0-smoothstep(25,40,car.pos.distance_to(game.pos)) if car!=game.riding else 1.0
			light.light_energy = 4.0*night*fade

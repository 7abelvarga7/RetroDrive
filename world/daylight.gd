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
var holders: Array[Car] = [null,null,null]
var brightness := PackedFloat32Array([0,0,0])
var refresh := 0.0
var selected: Array[Vector3] = []
var lamp_grid := {}
const LIGHT_CELL := 40.0
var pools := MultiMeshInstance3D.new()
var pool_material := ShaderMaterial.new()
var pool_cell := Vector2i.MAX
var beams := MultiMeshInstance3D.new()
var beam_material := ShaderMaterial.new()

func _color(game: Node,point: Vector3) -> Color:
	var pier := absf(point.x)<167 and point.z< -94 and point.z> -137
	var tone := Color("63ffcc") if pier else (Color("ff82af") if point.y<3.9 else Color("ffe295"))
	return game.regions.neighborhoods.entry_colors.get(point,tone)

# The broad pavement light never competes for GL's seven local lamp slots.
# Update a single instance buffer only when entering another 40 m cell.
func _pools(game: Node) -> void:
	pools.visible = night>0.001
	if not pools.visible: return
	pool_material.set_shader_parameter("night",night)
	pool_material.set_shader_parameter("focus",game.pos)
	var cell := Vector2i((game.pos/LIGHT_CELL).floor())
	if cell==pool_cell: return
	pool_cell = cell
	var points: Array[Vector3] = []
	for x in range(cell.x-2,cell.x+3):
		for z in range(cell.y-2,cell.y+3):
			points.append_array(lamp_grid.get(Vector2i(x,z),[]))
	var batch := pools.multimesh
	if batch.instance_count<points.size():
		batch.visible_instance_count = -1
		batch.instance_count = maxi(64,points.size()*2)
	batch.visible_instance_count = points.size()
	for i in points.size():
		var point := points[i]
		var width := 8.6 if game.regions.neighborhoods.entry_colors.has(point) else 15.4
		var origin := Vector3(point.x,Terrain.floor_level(Vector2(point.x,point.z))+0.08 if Terrain.Heartland.outside(Vector2(point.x,point.z)) else 0.08,point.z)
		if game.riding and game.riding.dynamics: origin.y = point.y-5.72
		batch.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(width,3.4,width)),origin))
		batch.set_instance_color(i,_color(game,point))

func _setup_volume(game: Node,node: MultiMeshInstance3D,material: ShaderMaterial) -> void:
	material.shader = preload("res://art/lamp_pool.gdshader")
	material.render_priority = 101
	var volume := BoxMesh.new()
	volume.material = material
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	node.multimesh.mesh = volume
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.scene.add_child(node)

# All moving traffic keeps a short throw on the road even when another
# pair of headlights is closer. Only the long throw needs spotlights.
func _spill(game: Node,drivers: Array[Car]) -> void:
	beams.visible = not drivers.is_empty()
	if not beams.visible: return
	beam_material.set_shader_parameter("focus",game.pos)
	beam_material.set_shader_parameter("night",night)
	var batch := beams.multimesh
	if drivers.size()>batch.instance_count:
		batch.visible_instance_count = -1
		batch.instance_count = drivers.size()*2
	var i := 0
	for car in drivers:
		var lens := Car.Fleet.lens(car.kind)
		var at := car.transform*Vector3(0,0.04,lens.z)
		var dir := car.forward()
		var reach := 8.4
		if not car.upper_deck and not car.circuit:
			reach = minf(reach,beam_range(game.island,Vector2(at.x,at.z),dir))
		if reach<0.48: continue
		var width := 1.3+car.radius+0.42*reach
		var pose := Transform3D(car.basis*Basis.from_scale(Vector3(width,2,reach)),at+car.basis.z*reach*0.5)
		batch.set_instance_transform(i,pose)
		batch.set_instance_color(i,Color("e9d3a8"))
		i+=1
	batch.visible_instance_count = i

func setup(game: Node) -> void:
	for point: Vector3 in game.island.lamps:
		var cell := Vector2i((Vector2(point.x,point.z)/LIGHT_CELL).floor())
		if not lamp_grid.has(cell): lamp_grid[cell] = []
		lamp_grid[cell].append(point)
	_setup_volume(game,pools,pool_material)
	_setup_volume(game,beams,beam_material)
	beam_material.set_shader_parameter("road_beam",true)
	beams.multimesh.instance_count = 48
	beams.multimesh.visible_instance_count = 0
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
	ocean.size = Terrain.Heartland.HALF*2+Vector2(1280,1280)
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
	var sunrise := seconds<DAY/2
	var low := Color("ffcb98") if sunrise else Color("ff8b9a")
	var sunlight := Color("fff9e7").lerp(low,sunset).lerp(Color("9184e4"),night)
	game.camera.environment.background_energy_multiplier = lerpf(0.88,0.025,night)*(1-0.45*game.weather.rain)
	game.camera.environment.background_color = sunlight
	game.fleet.catalog.daylight(night,sunset,game.clock,game.weather.rain)
	game.sun.light_color = sunlight
	game.sun.light_energy = lerpf(1.0,0.52,night)*(1-0.22*game.weather.rain+game.weather.flash*0.19)
	# Keep shadow texels stable while the daylight palette changes.
	water.set_shader_parameter("sunset",sunset)
	water.set_shader_parameter("night",night)
	game.street_material.set_shader_parameter("night",night)
	game.fleet.material.set_shader_parameter("night",night)
	water.set_shader_parameter("time_of_day",seconds)
	_pools(game)
	refresh -= dt
	if refresh <= 0:
		refresh = 0.35
		var near: Array[Vector3] = []
		var focus := Vector3(game.pos.x,Terrain.floor_level(game.pos) if Terrain.Heartland.outside(game.pos) else 0.0,game.pos.y)
		if game.riding and game.riding.dynamics: focus.y = game.riding.position.y
		if night > 0.08:
			var cell := Vector2i((game.pos/LIGHT_CELL).floor())
			for x in range(cell.x-1,cell.x+2):
				for z in range(cell.y-1,cell.y+2):
					for p: Vector3 in lamp_grid.get(Vector2i(x,z),[]):
						if p.distance_squared_to(focus)<1350: near.append(p)
			var rank := {}
			for point in near:
				rank[point] = point.distance_to(focus)-(3.2 if point in selected else 0.0)
			near.sort_custom(func(a: Vector3,b: Vector3) -> bool: return rank[a]<rank[b])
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
			lamp.light_energy = move_toward(lamp.light_energy,0,dt*2.65)
			if lamp.light_energy>0: continue
			lamp.visible = false
		if not lamp.visible and not waiting.is_empty():
			var point: Vector3 = waiting.pop_front()
			lamp.position = point
			lamp.light_color = _color(game,point)
			lamp.omni_range = 6.2 if game.regions.neighborhoods.entry_colors.has(point) else 10.5
			lamp.visible = true
		if lamp.visible:
			lamp.light_energy = move_toward(lamp.light_energy,night,dt*2.55)
	align_headlights(game,dt)

# Clip the spill against solid facades using the existing spatial index.
# Use the parcel's actual orientation, rather than its larger axis-aligned bounds.
static func beam_range(island: Node,origin: Vector2,dir: Vector2) -> float:
	var reach := 15.0
	# add_wall indexes each solid one 16 m cell past its bounds. Every
	# facade within a 15 m beam is already in the lamp's own bucket.
	var key := Vector2i((origin/16).floor())
	for rect: Rect2 in island.cells.get(key,[]):
		if origin.distance_squared_to(origin.clamp(rect.position,rect.end))>reach*reach+0.001: continue
		var p := origin
		var v := dir
		var box := rect
		if island.oriented.has(rect):
			var entry: Array = island.oriented[rect]
			p = entry[0]*origin
			v = entry[0].basis_xform(dir)
			box = entry[1]
		if minf(box.size.x,box.size.y)<1.5: continue
		if absf(v.x)<0.00001: v.x = 0.00001
		if absf(v.y)<0.00001: v.y = 0.00001
		var a := (box.position-p)/v
		var b := (box.end-p)/v
		var start := maxf(minf(a.x,b.x),minf(a.y,b.y))
		var end := minf(maxf(a.x,b.x),maxf(a.y,b.y))
		if end>=maxf(start,0): reach = minf(reach,maxf(0.35,start+0.64))
	return reach

# Keep the nearest pairs stable when traffic is almost tied. Each replacement
# fades at the old car first, so an illuminated cone never jumps across a lane.
func align_headlights(game: Node,dt := 0.0) -> void:
	var drivers: Array[Car] = []
	var nearby: Array[Car] = []
	if night > 0.08:
		if game.riding and game.riding.visible and not game.riding.wreck and not game.riding.flying and game.riding.category!="boat":
			drivers.append(game.riding)
		var scores := {}
		for car: Car in game.cars:
			if car!=game.riding and not car.pilot.is_empty() and not car.wreck and not car.flying and car.category!="boat" and car.visible and car.pos.distance_squared_to(game.pos)<1600:
				nearby.append(car)
				scores[car] = car.pos.distance_to(game.pos)-(2.5 if car in holders else 0.0)
		nearby.sort_custom(func(a: Car,b: Car) -> bool: return scores[a]<scores[b])
		for car in nearby:
			if drivers.size()>=3: break
			drivers.append(car)
		if not drivers.is_empty() and drivers[0]==game.riding:
			nearby.append(game.riding)
	_spill(game,nearby)
	var pending := drivers.duplicate()
	var step := dt*6.0 if dt>0 else 1.0
	for i in holders.size():
		var current := holders[i]
		if not is_instance_valid(current) or current.wreck or not current.visible or current.pilot=="" or current==game.riding or (i==0 and not drivers.is_empty() and drivers[0]==game.riding) or night<=0.08:
			holders[i] = null
			brightness[i] = 0
		elif current in drivers:
			pending.erase(current)
			brightness[i] = minf(1,brightness[i]+step)
		else:
			brightness[i] = maxf(0,brightness[i]-step)
			if brightness[i]<=0: holders[i] = null
	for i in holders.size():
		if not holders[i] and not pending.is_empty():
			holders[i] = pending.pop_front()
			brightness[i] = 1.0 if holders[i]==game.riding else minf(1,step)
	for j in headlights.size():
		var i := j>>1
		var light := headlights[j]
		light.visible = holders[i]!=null
		if light.visible:
			var car := holders[i]
			var mount := Car.Fleet.lens(car.kind)
			if j%2: mount.x *= -1
			if car.category=="bike" and j%2:
				light.hide()
				continue
			light.transform = car.transform*Transform3D(Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,-0.29),mount)
			var origin := Vector2(light.position.x,light.position.z)
			var direction := Vector2(-light.basis.z.x,-light.basis.z.z).normalized()
			var reach := 15.0 if car.upper_deck or car.circuit else beam_range(game.island,origin,direction)
			light.spot_range = reach
			light.spot_angle = 32 if car.category=="bike" else 29
			# The visible near-field taper overlaps the projected light's first pool.
			if light.get_child_count():
				var shaft := light.get_child(0) as MeshInstance3D
				var length := minf(4.7,reach*0.83)
				shaft.scale = Vector3(length*0.24,length,length*0.135)
				shaft.position.z = -length*0.5
			var fade := 1.0-smoothstep(25,40,car.pos.distance_to(game.pos)) if car!=game.riding else 1.0
			fade *= brightness[i]
			light.light_energy = (5.9 if car.category=="bike" else 3.25)*night*fade*0.88
			if light.get_child_count():
				var mist := light.get_child(0) as MeshInstance3D
				mist.visible = night*fade>0.02 and not (game.view.active and game.view.mode==1 and car==game.riding)
				var glow := mist.material_override as StandardMaterial3D
				glow.albedo_color = Color(1,0.83,0.54,0.22*night*fade)

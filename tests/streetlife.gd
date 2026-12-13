extends RefCounted
const Game := preload("res://main.gd")
const Facade := preload("res://world/frontage.gd")
const Geometry := preload("res://art/geometry.gd")
const Foliage := preload("res://art/foliage.gd")

func verify(g: Game,check: Callable) -> void:
	_cast(g,check)
	_stroll(g,check)
	_pass_queue(g,check)
	_rejoin(g,check)
	_bumpers(g,check)
	_classics(g,check)
	_traffic(g,check)
	_streets(g,check)
	_buildings(g,check)
	_lamps(g,check)
	_crowds(g,check)
	_train(g,check)

func _cast(g: Game,check: Callable) -> void:
	var hero := g.People.rig_for(g.player)
	var partner := g.People.rig_for(g.life.other)
	check.call(hero.body_name=="man_2" and partner.body_name=="woman_1","both playable rigs")
	check.call(g.missions.brian.has_node("Civilian") and g.missions.dale.has_node("Civilian"),"animated story cast")
	var extra := g.people.cast_member(0)
	g.scene.add_child(extra)
	g.People.style_actor(extra,16,23,1)
	g.People.pose(extra,g.pos,Vector2.LEFT,4.7,1.0)
	var changed := g.People.rig_for(extra)
	for rig in [hero,partner,changed]:
		var nodes := rig.skeleton.find_children("*","MeshInstance3D",true,false) as Array
		var visible := nodes.filter(func(n: Node3D) -> bool: return n.visible)
		check.call(visible.size()==1 and nodes.size()>=5,"one visible surface for body and clothes "+rig.body_name)
		var mesh: ArrayMesh = visible[0].mesh
		var data := mesh.surface_get_arrays(0)
		var count: int = data[Mesh.ARRAY_VERTEX].size()
		check.call(count>3000 and mesh.get_surface_count()==1 and data[Mesh.ARRAY_COLOR].size()==count and data[Mesh.ARRAY_TEX_UV].size()==count and data[Mesh.ARRAY_BONES].size()==count*4 and data[Mesh.ARRAY_WEIGHTS].size()==count*4,"stitched atlas and skin weights "+rig.body_name)
	check.call(changed.body_name==partner.body_name and changed.playing=="run" and changed.worn.hair.name=="woman_hair_bob","hero switch and barber")
	g.People.pose(extra,g.pos,Vector2.UP,0,1.1,false,true)
	check.call(changed.playing=="death","knockdown pose")
	extra.free()
	for role in ["police","street","visitor","beach"]:
		var first := g.people.civilian(15,role)
		var second := g.people.civilian(15,role)
		g.scene.add_child(first)
		g.scene.add_child(second)
		var a := g.People.rig_for(first)
		var b := g.People.rig_for(second)
		var mesh_a: MeshInstance3D = a.skeleton.find_children("*","MeshInstance3D",true,false)[0]
		var mesh_b: MeshInstance3D = b.skeleton.find_children("*","MeshInstance3D",true,false)[0]
		check.call(mesh_a.mesh==mesh_b.mesh and a.skeleton!=b.skeleton and a.player!=b.player and a.worn.size()>=4,"shared geometry, independent animation "+role)
		first.queue_free()
		second.queue_free()
	var old := g.pos
	var night := g.daylight.night
	g.daylight.night = 1
	g.pos = Vector2(-40,4)
	for kind in ["rio","lagoon","breeze","coral","vela","atv","roadster","convertible"]:
		var car := g.spawn(kind,g.pos,0.91,2)
		car.pilot = "traffic"
		g.people.drivers(g)
		check.call(car.driver and car.driver.visible and g.People.rig_for(car.driver).playing=="sit","visible traffic driver "+kind)
		car.pilot = "player"
		g.riding = car
		car.tilt = 0.079
		car.pitch = -0.08
		car.sync()
		g.people.drivers(g)
		var local := car.transform.affine_inverse()*g.player.transform
		check.call(not car.driver.visible and g.player.visible and hero.playing=="sit" and local.origin.is_equal_approx(g.People.SEATS[kind]),"one seated driver on bank "+kind)
		if kind in ["rio","coral"]:
			var sk := hero.skeleton
			var hand := (car.global_transform.affine_inverse()*sk.global_transform*sk.get_bone_global_pose(sk.find_bone("LeftHand"))).origin
			var grip := Vector3(0.41,1.31,0.35) if kind=="rio" else Vector3(0.514,0.86,0.29)
			check.call(hand.distance_to(grip)<0.045,"hand meets control "+kind)
		g.daylight.align_headlights(g)
		var left := g.daylight.headlights[0]
		var lens := g.fleet.lens(kind)
		check.call(left.visible and left.position.distance_to(car.transform*lens)<0.001 and -left.basis.z.dot(car.basis.z)>0.9,"light follows chassis "+kind)
		check.call(g.daylight.headlights[1].visible==(car.category!="bike"),"correct beam count "+kind)
		if kind=="coral":
			var before := car.heading
			g.motor_pool.original = before
			g.motor_pool.shop = true
			g.motor_pool.preview(g,0.75)
			var seat: Vector3 = g.People.SEATS[kind]
			check.call(car.heading==before and absf(car.rotation.y-before)>0.5 and g.player.position.distance_to(car.transform*seat)<0.001 and left.position.distance_to(car.transform*lens)<0.001,"turntable rotates driver and lights together")
			g.motor_pool.shop_key(g,KEY_ESCAPE)
			check.call(is_equal_approx(car.rotation.y,before) and g.player.position.distance_to(car.transform*seat)<0.001 and left.position.distance_to(car.transform*lens)<0.001,"shop exit restores pose")
		g.leave()
		check.call(g.player.visible and hero.playing!="sit" and g.player.basis.is_equal_approx(Basis.IDENTITY),"standing after exit "+kind)
		g.cars.erase(car)
		car.mesh = null
		car.free()
		g.pos = Vector2(-40,4)
	g.pos = old
	g.People.pose(g.player,old,g.facing,0,g.clock)
	g.daylight.night = night
	g.daylight.align_headlights(g)

func _stroll(g: Game,check: Callable) -> void:
	var old := g.pos
	var anchor := g.life.routine
	var state := g.life.stroll.state
	var inactive: Dictionary = g.life.heroes[1-g.life.current]
	var saved := inactive.duplicate(true)
	g.pos = Vector2(576,0)
	inactive.pos = Vector2(580.8,1)
	inactive.upper = true
	g.life.routine = inactive.pos
	var positions := {}
	var widths := {}
	var pauses := 0
	var safe := true
	for i in 360:
		var p: Vector2 = inactive.pos
		g.life._wander(g,0.1)
		var at: Vector2 = inactive.pos
		if p==at: pauses+=1
		positions[Vector2i(at)] = true
		widths[roundi(g.life.pace*10)] = true
		if absf(at.x-576)>4.92 or absf(g.life.other.position.y-6.08)>0.01: safe = false
	check.call(safe and positions.size()>=8 and widths.size()>=3 and pauses>12,"off-duty hero stops and changes pace on the correct deck")
	g.life.heroes[1-g.life.current] = saved
	g.life.routine = anchor
	g.life.stroll.state = state
	g.life.other.hide()
	g.life.other.set_meta("gesture","")
	var car := g.spawn("taxi",Vector2(571.82,9),0,3)
	g.riding = car
	car.pilot = "player"
	g.leave()
	check.call(g.on_flyover and g.pos.x>car.pos.x+car.radius and g.player.position.y>6,"use unobstructed door at flyover rail")
	g.cars.erase(car)
	car.mesh = null
	car.free()
	g.on_flyover = false
	g.pos = old
	g.People.pose(g.player,old,g.facing,0,g.clock)

func _pass_queue(g: Game,check: Callable) -> void:
	var driver := Game.Car.new()
	var van := Game.Car.new()
	var traffic := Game.Car.new()
	driver.setup(g.fleet,"taxi",Vector2(-12,-2),PI/2,3)
	van.setup(g.fleet,"van",Vector2(4,-2),PI/2,2)
	traffic.setup(g.fleet,"sedan",Vector2(-20,-6),PI/2,3)
	traffic.velocity = Vector2.RIGHT*12
	traffic.pilot = "traffic"
	driver.path = PackedVector2Array([Vector2(40,-2),Vector2(70,-2)])
	driver.pilot = "traffic"
	var cars: Array[Game.Car] = [driver,van,traffic]
	var dt := 1.0/60
	for i in 240:
		g.traffic.steer(driver,dt,cars,10.0,false,[],g.island)
		driver.tick(dt)
		driver.sync()
	check.call(driver.bypass.is_empty() and driver.velocity.length()<0.1 and driver.pos.x< -1.7,"hold behind van with fast traffic beside it")
	cars.erase(traffic)
	for i in 40:
		g.traffic.steer(driver,dt,cars,0.0,false,[],g.island)
		driver.tick(dt)
	check.call(driver.bypass.is_empty() and driver.velocity.is_zero_approx(),"no bypass on red or during a scheduled stop")
	var gap := INF
	var signals := {}
	var paved := true
	for i in 680:
		g.traffic.steer(driver,dt,cars,10.0,false,[],g.island)
		driver.tick(dt)
		driver.sync()
		signals[g.weather.indicator(driver)] = true
		var a := driver.forward()*driver.half_axis
		var b := van.forward()*van.half_axis
		var points := Geometry2D.get_closest_points_between_segments(driver.pos-a,driver.pos+a,van.pos-b,van.pos+b)
		gap = minf(gap,points[0].distance_to(points[1])-driver.radius-van.radius)
		if absf(driver.pos.y)+driver.radius>8: paved = false
		if driver.pos.x>29: break
	check.call(paved and gap>0.01 and driver.pos.x>29 and absf(driver.pos.y+2)<0.4 and driver.bypass.is_empty(),"pass a parked van from a standstill and merge clear of its bumper")
	check.call(signals.has(1.0) and signals.has(-1.0) and g.weather.indicator(driver)==0,"signal out and back, cancel on the straight")
	for car in [driver,van,traffic]:
		car.mesh = null
		car.free()

func _rejoin(g: Game,check: Callable) -> void:
	for index in range(12,20):
		var actor := g.traffic.walkers[index].duplicate()
		var start: Vector2 = actor.pos
		var visible: bool = actor.sprite.visible
		actor.sprite.hide()
		var distance := 0.0
		actor.fear = 0.79
		actor.escape = Vector2.RIGHT
		for i in 180:
			g.traffic._walk(g,actor,1.0/30)
			distance = maxf(distance,start.distance_to(actor.pos))
		check.call(distance>0.4 and actor.pos.distance_to(start)<0.08 and not actor.has("trail") and actor.has("seat"),"resume local activity after a scare "+str(index))
		actor.sprite.visible = visible
	var stranded := {"pos":Vector2(571.1,5),"upper":true}
	var safe := g.traffic._walk_step(g,stranded,Vector2.LEFT)
	check.call(safe.x>=571.08-0.0001 and stranded.upper,"flyover rail holds an exiting pedestrian")

func _bumpers(g: Game,check: Callable) -> void:
	var trees := Foliage.new()
	var key := Vector2i(5,-10)
	var trunk := Vector2(11.94,-12.09)
	var basis := Foliage.plant_basis("royal",7.0)
	trees.register(key,"royal",[Transform3D(basis,Vector3(trunk.x,0,trunk.y)+basis.y*0.5)])
	for kind in ["taxi","van","metro","scooter"]:
		var size: Array = g.fleet.SPECS[kind]
		var width: float = size[0]*0.49
		var length: float = size[1]*0.5
		var precise := true
		for i in 16:
			var axis := Vector2.from_angle(i*PI/8)
			for end: float in [-1,1]:
				var p := trunk+axis*end*(length+0.06)+axis.orthogonal()*width*0.74
				var push := trees.chassis(p,axis,length,width)-p
				if push.dot(axis)*end<0.28 or absf(push.dot(axis.orthogonal()))>0.002: precise = false
				var clear := trunk+axis*length*0.4+axis.orthogonal()*(width+0.4)
				if trees.chassis(clear,axis,length,width)!=clear: precise = false
		check.call(precise,"front and rear tree stops across cell seams "+kind)
	trees.unregister(key)
	check.call(trees.chassis(trunk,Vector2.DOWN,2.4,1.1)==trunk,"unloaded palms leave no collision")

func _classics(g: Game,check: Callable) -> void:
	for kind in ["taxi","van","pickup","limo","rally","cruiser","roadster","convertible"]:
		var mesh := g.fleet.model(kind,3)
		var bounds := mesh.get_aabb()
		var count := mesh.surface_get_array_len(0)
		check.call(mesh.get_surface_count()==1 and count>1800 and absf(bounds.position.y)<0.02 and bounds.size.y>0.9,"grounded single surface chassis "+kind)
		var detachable := true
		for part in 4:
			var next := g.fleet.model(kind,3,part+1).surface_get_array_len(0)
			var piece := g.fleet.model(kind,3,0,part).surface_get_array_len(0)
			if count-next!=piece or piece<=0: detachable = false
			count = next
		check.call(detachable,"body panels separate without losing trim "+kind)

func _traffic(g: Game,check: Callable) -> void:
	var route := g.stream.walking_route(g,Vector2(8,-502),Vector2(28,-502))
	var safe := true
	var turned := false
	for i in route.size():
		if not g.stream._walk_clear(g,route[i-1],route[i]): safe = false
		if absf(route[i].y-route[0].y)>0.5: turned = true
	check.call(route.size()>4 and turned and safe,"clear multi-leg walking circuit")
	var npc := {"pos":route[0],"next":route[1],"last":route[0],"speed":1.55,"index":1,"route":route,
		"sprite":g.traffic.walkers[0].sprite,"fear":0.0,"down":0.0}
	var stops := 0
	var min_speed := INF
	var max_speed := 0.0
	var legs := 0
	for tick in 1800:
		var speed := g.traffic._stride(npc,0.1)
		if speed<0.1: stops+=1
		elif speed>0.8:
			min_speed = minf(min_speed,speed)
			max_speed = maxf(max_speed,speed)
		npc.pos = npc.pos.move_toward(npc.next,speed*0.1)
		if npc.pos==npc.next:
			g.traffic._arrive(npc)
			legs+=1
	check.call(stops>0 and max_speed-min_speed>0.42 and legs>10,"pedestrians pause, vary speed and continue")
	var paths := 0
	var blocked := 0
	for a: Vector2 in g.traffic.sidewalks:
		for b: Vector2 in g.traffic.sidewalks[a]:
			if b<a: continue
			paths+=1
			var n := ceili(a.distance_to(b)*3)
			for j in n:
				var p := a.lerp(b,float(j)/n)
				if g.island.resolve(p,0.26,Vector2.INF)!=p:
					blocked+=1
					break
	check.call(paths>=82 and blocked==0,"local sidewalk clearance")
	var signals := g.traffic.junctions
	check.call(signals.axes.size()==signals.points.size() and signals.points.size()==88,"no signals on missing approaches")

func _streets(g: Game,check: Callable) -> void:
	var limo := g.fleet.catalog._read("stretch-limousine")
	var clear := true
	for part: Array in limo:
		if "redcarpet" in part[3]: clear = false
	check.call(clear and g.fleet.model("sable",1).get_aabb().size.x>2.16,"limo body defines width without display carpet")
	var car := Game.Car.new()
	car.setup(g.fleet,"lilac",Vector2(576,-87),0,2)
	car.pos.y = 0
	for angle in 12:
		car.heading = angle*PI/6
		car.sync()
		if car.position.y<6: clear = false
	check.call(clear,"turning keeps vehicle above the flyover")
	car.setup(g.fleet,"lilac",Vector2(576,0),PI/2,2)
	car.heading = 0
	car.sync()
	check.call(car.position.y<0.2,"lower lane remains below flyover")
	car.mesh = null
	car.free()
	var samples := 0
	var error := 0.0
	for path: PackedVector2Array in g.Terrain.routes:
		for i in range(1,path.size(),3):
			var start := g.Terrain.deck(path[i-1])
			var end := g.Terrain.deck(path[i])
			if maxf(start,end)<0.35: continue
			var a := path[i-1]-g.Terrain._edge(path,i-1)*6.4
			var b := path[i]-g.Terrain._edge(path,i)*6.4
			var c := path[i]+g.Terrain._edge(path,i)*6.4
			var p := a*0.31+b*0.51+c*0.18
			var deck := lerpf(start,end,0.69)
			error = maxf(error,deck-g.Terrain.floor_level(p))
			samples+=1
	check.call(samples>150 and error<0.012,"no sinking on sloped deck triangles")
	var wall := Rect2(20,6,4,3)
	g.island.add_wall(wall)
	check.call(g.daylight.beam_range(g.island,Vector2(22,0),Vector2.DOWN)<7.0,"facade limits headlight range")
	g.island.remove_wall(wall)

func _buildings(g: Game,check: Callable) -> void:
	for roof: Vector2 in g.regions.ROOFS:
		var terrace := false
		for part: Array in g.stream.regions.shapes[g.regions.cell(roof)]:
			var at: Vector3 = part[0]
			var size: Vector3 = part[1]
			if Vector2(at.x,at.z)!=roof or size.x<22 or size.z<18: continue
			if is_equal_approx(at.y+size.y*0.5,g.regions.TERRACE): terrace = true
		check.call(terrace,"continuous solid floor under rooftop walk "+str(roof))
	for kind in ["home","garage","shop","hotel"]:
		var shapes := {}
		var paints := {}
		for i in 25:
			var address := Vector2(50+i*20,-512)
			var row := [Transform2D(0,address),kind,i,3,false]
			var mesh := Geometry.new()
			var facade := Facade.new()
			facade.bake(mesh,[],row)
			var local := mesh.points.duplicate()
			for j in local.size(): local[j]-=Vector3(address.x,0,address.y)
			shapes[hash(local)] = true
			paints[hash(mesh.colors)] = true
			if i==0:
				var again := Geometry.new()
				Facade.new().bake(again,[],row)
				check.call(again.points==mesh.points and again.colors==mesh.colors,"stable address "+kind)
		check.call(shapes.size()>15 and paints.size()>21,"varied buildings "+kind)
	var safe := true
	var count := 0
	for node: Node in g.island.get_children():
		if not node is MultiMeshInstance3D: continue
		var multi: MultiMesh = node.multimesh
		var kind: Variant = g.island.vegetation.meshes.find_key(multi.mesh)
		if kind not in Foliage.TREES: continue
		for i in multi.instance_count:
			var xf := multi.get_instance_transform(i)
			var foot := xf.origin-xf.basis.y*0.5
			var p := Vector2(foot.x,foot.z)
			if absf(xf.basis.y.y-xf.basis.y.length())>0.001: safe = false
			for wall: Rect2 in g.island.cells.get(Vector2i((p/16).floor()),[]):
				if minf(wall.size.x,wall.size.y)<3: continue
				if p.distance_to(p.clamp(wall.position,wall.end))+0.001<Foliage.setback(kind,xf.basis.x.length()): safe = false
			count+=1
	check.call(count>50 and safe,"upright trees and clearance from roofs")

func _lamps(g: Game,check: Callable) -> void:
	# A lamp in the air can pass the overall bounding-box test. Check the
	# surface immediately behind each lens, including the wing and spare.
	for kind: String in g.fleet.registry:
		var spec: Dictionary = g.fleet.registry[kind]
		if spec.type in ["plane","boat","heli"]: continue
		var faces := g.fleet.model(kind,1).get_faces()
		for rear in [false,true]:
			var light := g.fleet.lens(kind,rear)
			var ray := Vector3.BACK*(-1 if rear else 1)
			var seated := false
			for j in range(0,faces.size(),3):
				if Geometry3D.segment_intersects_triangle(light+ray*0.055,light-ray*0.118,faces[j],faces[j+1],faces[j+2])!=null:
					seated = true
					break
			check.call(seated,"lamp connects to actual body "+kind+(" rear" if rear else " front"))
	var layout := g.regions.neighborhoods
	var aligned := true
	var colors := {}
	var count := 0
	for rows: Array in layout.parcels.values():
		for parcel: Array in rows:
			if parcel[1] not in ["garage","shop","hotel"]: continue
			var frame: Transform2D = parcel[0]
			var key := Facade.address(frame.origin)
			var style := Facade.facade_style(key,parcel[2])
			var lamp := frame*Vector2(Facade.entry_x(parcel[1],key,style),5.47)
			var point := Vector3(lamp.x,2.38,lamp.y)
			if not layout.entry_colors.has(point): aligned = false
			else: colors[layout.entry_colors[point]] = true
			var cell := Vector2i((lamp/g.daylight.LIGHT_CELL).floor())
			if point not in g.daylight.lamp_grid.get(cell,[]): aligned = false
			count+=1
	check.call(aligned and count>350 and colors.size()>=5,"varied lamp colors at actual shop entrances")

func _crowds(g: Game,check: Callable) -> void:
	var ai := g.traffic
	ai.index_cars(g.cars)
	var valid := true
	for actor in g.cars:
		var local := ai.near_cars(actor.pos)
		for car in g.cars:
			if actor.pos.distance_squared_to(car.pos)<=324 and car not in local: valid = false
	check.call(valid,"nearby traffic includes every candidate across grid edges")
	var signals := ai.junctions
	check.call(not signals.approach(Vector2(50,60),Vector2.UP) and signals.approach(Vector2(50,60),Vector2.DOWN),"T signal faces approaching traffic")
	check.call(not signals.crossing_leg(Vector2(44,65.85),Vector2(56,65.85)) and signals.crossing_leg(Vector2(44,54.15),Vector2(56,54.15)),"outside kerb stays on sidewalk")
	var crossing := {"last":Vector2(44,-9.5),"next":Vector2(44,9.5),"pos":Vector2(44,-9.39),"crossing":true}
	var time := signals.time
	signals.tick(29.1)
	check.call(not signals.wait_to_cross(crossing),"finish crossing after release interval")
	signals.tick(time)
	var bus := Game.Car.new()
	bus.setup(g.fleet,"metro",Vector2.ZERO,0,1)
	bus.velocity = Vector2.DOWN*6
	var npc := {"sprite":g.player,"pos":Vector2(0,7.9),"fear":0.0,"down":0.0}
	bus.position.y = g.player.position.y
	ai._reaction(npc,bus)
	npc.fear = 0.5
	ai._reaction(npc,bus)
	check.call(npc.fear<=0.6 and npc.down==0,"approaching traffic cannot lock a pedestrian in a cower")
	ai.crossing_now.append(Vector2(0,5.5))
	check.call(ai._street_speed(bus,10.0)==0,"yield to walker in front of bus")
	ai.crossing_now.clear()
	bus.mesh = null
	bus.free()
	var species := {}
	for tile: Color in g.island.vegetation.tiles.values(): species[tile] = true
	var grouped := true
	for node: Node in g.stream.active.values():
		if node.get_child_count()>2: grouped = false
	check.call(grouped and species.size()==Foliage.HEIGHTS.size(),"one vegetation batch per cell with a distinct tile per species")

func _train(g: Game,check: Callable) -> void:
	var stream := g.stream
	var prior := Vector3(stream.rail_progress,stream.rail_speed,stream.rail_dwell)
	stream.rail_progress = 0
	stream.rail_speed = 6.5
	stream.rail_dwell = 0
	stream._train_pose()
	var stops := {}
	var smooth := true
	var attached := true
	var open := false
	for frame in 5400:
		var previous := stream.rail.transform
		var speed := stream.rail_speed
		stream._advance_train(1.0/60)
		if previous.origin.distance_to(stream.rail.position)>0.32 or previous.basis.z.angle_to(stream.rail.basis.z)>0.018 or absf(speed-stream.rail_speed)>0.26:
			smooth = false
		if stream.rail_dwell>0:
			stops[stream.rail_progress] = true
			if stream.rail_speed!=0: smooth = false
		if stream.doors[1].position.z>0.01:
			if stream.rail_speed>0: smooth = false
			open = true
		if frame%7==0:
			for i in 2:
				var track := g.regions.track(stream.rail_progress+(4.45 if i==0 else -4.45))
				var bogie := stream.rail.transform*stream.bogies[i].transform
				if Vector2(bogie.origin.x,bogie.origin.z).distance_to(track.origin)>0.002 or Vector2(bogie.basis.z.x,bogie.basis.z.z).dot(track.x)<0.9999: attached = false
	check.call(smooth and stops.size()==4 and open,"one lap with four station stops and no door motion in transit")
	check.call(attached,"both train bogies track the guideway independently")
	stream.rail_progress = prior.x
	stream.rail_speed = prior.y
	stream.rail_dwell = prior.z
	stream._train_pose()

extends Node3D
const Regions := preload("res://world/regions.gd")
const Geometry := preload("res://art/geometry.gd")
var regions := Regions.new()
var active := {}
var pool: Array[Node3D] = []
var pending := {}
var wanted := {}
var radius := 1
var center := Vector2i.MAX
var surface: Material
const Foliage := preload("res://art/foliage.gd")
var vegetation: Foliage
var rail := MeshInstance3D.new()
var rail_progress := 0.0
var aboard := false
var reptiles: Array[MeshInstance3D] = []
var key_groups := {}
var landmarks := preload("res://world/landmarks.gd").new()
var district_id := 0
var town_name := ""
var ramp := -1
var moored: Node
var highway: Array[Node] = []
var next_traffic := 0.0
var parked := {}
var vacant_until := {}
var parking_time := 0.0
const PUBLIC_CARS := ["solace","sedan","kite","altair","compact","cascade","pickup","strata",
	"vela","taxi","ion","summit","suv","talon","mistral","regent","lowrider","pulse","van","wagon",
	"coral","bayline","sierra","orbit","dune","arrow","lilac","pearl","lagoon","sable","rio","breeze"]

var neighbours := {}
var visitors: Array[Node] = []
var pedestrians: Array[Dictionary] = []

func populate(game: Node,id: int) -> void:
	district_id = id
	for vehicle: Node in visitors:
		_release(game,vehicle)
	visitors.clear()
	for npc: Dictionary in pedestrians:
		game.traffic.walkers.erase(npc)
		npc.sprite.queue_free()
	pedestrians.clear()
	if town_name!="":
		_market(game)
		return
	if id == 0: return
	var c: Vector2 = Regions.districts[id].center
	for side in [-1,1]:
		var path: PackedVector2Array = game.traffic.rounded(Regions.lane(id,side))
		for i in 4:
			var index := i*9
			var p := path[index-1].lerp(path[index],0.46)
			var car: Node = game.spawn(PUBLIC_CARS[(id*3+i*7+side*4)%PUBLIC_CARS.size()],p,atan2(path[index].x-p.x,path[index].y-p.y),i)
			car.path = path
			car.cursor = index
			car.pilot = "traffic"
			visitors.append(car)
		for i in 8:
			var start := c+Vector2(i*26-94,10*side)
			var end := start+Vector2(20,0)
			if not _walk_clear(game,start,end): continue
			var sprite: Sprite3D = game.people.civilian(i+3)
			game.scene.add_child(sprite)
			var npc := {"pos":start,"sprite":sprite,"last":start,"next":end,"patrol":true,"fear":0.0,"down":0.0,"speed":1.6}
			geometry_pose(game,npc)
			game.traffic.walkers.append(npc)
			pedestrians.append(npc)

func geometry_pose(game: Node,npc: Dictionary) -> void:
	game.People.pose(npc.sprite,npc.pos,Vector2.RIGHT,1,game.clock)


class Job:
	var parts: Array
	var geometry := Geometry.new()
	var key: Vector2i
	var plots: Array
	var trees: Array
	var groups := {}
	var task: int
	func _ramp(at: Vector2) -> void:
		var p := Vector3(at.x,0,at.y)
		var a := p+Vector3(-4,0.065,2.5)
		var b := p+Vector3(4,1.68,2.5)
		var width := Vector3(0,0,5)
		var lo := Vector3(a.x,-0.04,a.z)
		var hi := Vector3(b.x,-0.04,b.z)
		geometry.face(a,b,b-width,a-width,Color("dd7638"))
		geometry.face(lo,hi,b,a,Regions.GLASS)
		geometry.face(hi-width,lo-width,a-width,b-width,Regions.GLASS)
		geometry.face(hi,hi-width,b-width,b,Regions.GLASS)
		for z: float in [-2.32,2.32]:
			for j in 10:
				var offset := Vector3(0,0.038,z-2.5)
				geometry.beam(a.lerp(b,j*0.1)+offset,a.lerp(b,(j+1)*0.1)+offset,0.19,Regions.GLASS if j%2 else Regions.LEMON)
		for j in [0.31,0.54,0.77]:
			var tip := a.lerp(b,j)-width*0.5+Vector3.UP*0.047
			for side: float in [-1,1]:
				geometry.beam(tip,tip+Vector3(-0.86,-0.174,side*1.56),0.19,Regions.LEMON)

	func prepare() -> void:
		var poses := []
		for ramp_at: Vector2 in Regions.RAMPS:
			if Regions.cell(ramp_at)==key: _ramp(ramp_at)
		Regions.Terrain.bake(key,geometry,poses,Regions.streets)
		Regions.streets.bake(key,geometry,poses)
		Regions.neighborhoods.bake(key,geometry,poses)
		for part: Array in parts:
			geometry.box(part[0],part[1],part[2],part[3],part[4])
		poses.append_array(trees)
		var roots := PackedVector2Array()
		for row: Array in poses:
			var p: Vector2 = row[0]
			var kind: String = row[2]
			var margin := 2.8 if kind in ["pine","palm","leaf","flame"] else 1.4
			if Regions.streets.on_grid(p,margin) or Regions.Terrain.road_distance(p)<6.4+margin: continue
			if row.size()<4 and Regions.neighborhoods.occupied(p,margin*0.58): continue
			var inside := false
			for plot: Rect2 in plots:
				if plot.grow(margin*0.7).has_point(p):
					inside = true
					break
			if inside: continue
			var y := Regions.Terrain.sample(p)
			if y< -0.035: continue
			if kind in Foliage.TREES:
				if p.x>441 and p.x<711 and p.y> -117 and p.y<21 and (minf(absf(p.x-446),absf(p.x-706))<4 or minf(absf(p.y+112),absf(p.y-16))<4): continue
				var crowded := false
				for root in roots:
					if p.distance_squared_to(root)<10:
						crowded = true
						break
				if crowded: continue
				roots.append(p)
			if row.size()<4 and kind=="umbrella" and y<0.04:
				var sand := Vector3(p.x,y+0.022,p.y)
				var towel := Color("ff8062") if p.x>0 else Color("47d8c9")
				geometry.box(sand,Vector3(1.72,0.03,3.23),towel)
				for z: float in [-1.26,1.26]:
					geometry.box(sand+Vector3(0,0.022,z),Vector3(1.71,0.025,0.16),Color("fff0bd"))
				geometry.box(sand+Vector3(0.53,0.23,0.8),Vector3(0.62,0.47,0.46),Color("eb553f"))
				geometry.box(sand+Vector3(0.53,0.48,0.8),Vector3(0.64,0.11,0.49),Color("fff0bd"))
			var height: float = Foliage.HEIGHTS[kind]*row[1]
			var basis := Basis.from_euler(Vector3(-0.61548,PI/4,0)).scaled(Vector3.ONE*height)
			var origin := Vector3(p.x,y+0.06,p.y)+basis.y*0.5
			if not groups.has(kind): groups[kind] = []
			groups[kind].append(Transform3D(basis,origin))

func setup(game: Node) -> void:
	surface = game.street_material
	vegetation = game.island.vegetation
	for r: Rect2 in regions.obstacles:
		var c := r.get_center()
		game.island.solid(c.x,c.y,r.size.x,r.size.y)
	for rect: Rect2 in Regions.neighborhoods.walls:
		game.island.add_wall(rect,Regions.neighborhoods.walls[rect])
	game.island.lamps.append_array(regions.lamps)
	landmarks.build(game)
	var m := Geometry.new()
	m.box(Vector3.ZERO,Vector3(2.6,2.6,13),Regions.CONCRETE)
	m.box(Vector3.UP*0.3,Vector3(2.66,1.1,13.2),Regions.GLASS)
	m.box(Vector3.DOWN*0.54,Vector3(2.69,0.35,13.24),Regions.LIT)
	for i in range(-5,6,2):
		m.box(Vector3(0,0.3,i),Vector3(2.73,1.1,0.13),Regions.TEAL)
	for end: float in [-1,1]:
		m.box(Vector3(0,0.22,end*6.58),Vector3(2.51,1.22,0.5),Regions.GLASS,Basis.IDENTITY,Vector2(0.89,0.58))
		for side: float in [-1,1]:
			m.box(Vector3(side*0.82,-0.43,end*6.74),Vector3(0.44,0.21,0.23),Regions.LIT if end<0 else Color(1,0.94,0.68,0.22))
			m.box(Vector3(side*1.328,0.31,end*3.6),Vector3(0.11,1.86,1.35),Regions.TEAL)
			m.box(Vector3(side*1.39,0.4,end*3.6),Vector3(0.04,0.84,0.92),Regions.GLASS)
		m.box(Vector3(0,1.37,end*3),Vector3(1.73,0.24,2.15),Color("8195a7"))
	rail.mesh = m.build(surface)
	add_child(rail)
	m = Geometry.new()
	m.box(Vector3.ZERO,Vector3(0.92,0.5,2.7),Color("3b6339"),Basis.IDENTITY,Vector2(0.72,0.63))
	m.box(Vector3(0,0,1.42),Vector3(0.64,0.35,1.18),Color("507735"))
	for x in [-0.25,0.25]:
		m.box(Vector3(x,0.21,1.35),Vector3.ONE*0.1,Regions.LIT)
	var gator := m.build(surface)
	for i in 6:
		var animal := MeshInstance3D.new()
		animal.mesh = gator
		add_child(animal)
		reptiles.append(animal)
	focus(game.pos,true)

func focus(p: Vector2,sync := false,window := 1) -> void:
	var next := Regions.cell(p)
	if next != center or window != radius:
		radius = window
		center = next
		wanted.clear()
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				wanted[center+Vector2i(x,z)] = true
		for key: Vector2i in active.keys():
			if not wanted.has(key):
				var old: Node3D = active[key]
				vegetation.unregister(key)
				old.hide()
				var surface_node := old.get_child(0) as MeshInstance3D
				var old_mesh := surface_node.mesh
				if old_mesh: surface_node.mesh = null
				for i in range(1,old.get_child_count()):
					(old.get_child(i) as MultiMeshInstance3D).multimesh = null
				pool.append(old)
				active.erase(key)
		for key: Vector2i in key_groups:
			# The original island's long road and sand strips span several cells.
			key_groups[key].visible = wanted.has(key) or (absf(p.x)<395 and absf(p.y)<300 and (key.x in [0,-1] or key.y in [0,-1]))
		for key: Vector2i in wanted:
			if active.has(key) or pending.has(key): continue
			var job := Job.new()
			job.key = key
			job.parts = regions.shapes.get(key,[])
			job.plots = landmarks.footprints
			job.trees = regions.trees.get(key,[])
			job.task = WorkerThreadPool.add_task(job.prepare)
			pending[key] = job
	for key: Vector2i in pending.keys():
		var job: Job = pending[key]
		if sync or WorkerThreadPool.is_task_completed(job.task):
			WorkerThreadPool.wait_for_task_completion(job.task)
			pending.erase(key)
			if wanted.has(key):
				_install(key,job.geometry,job.groups)
				if not sync: break

func _install(key: Vector2i,geometry: Geometry,groups: Dictionary) -> void:
	var node: Node3D
	if pool.is_empty():
		node = Node3D.new()
		add_child(node)
		node.add_child(MeshInstance3D.new())
	else:
		node = pool.pop_back()
	node.show()
	active[key] = node
	var surface_node: MeshInstance3D = node.get_child(0)
	if not geometry.indices.is_empty(): surface_node.mesh = geometry.build(surface)
	var slot := 0
	for kind: String in groups:
		vegetation.register(key,kind,groups[kind])
		slot += 1
		if node.get_child_count()<=slot:
			var batch := MultiMeshInstance3D.new()
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			node.add_child(batch)
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = vegetation.mesh_for(kind)
		multi.instance_count = groups[kind].size()
		for i in multi.instance_count: multi.set_instance_transform(i,groups[kind][i])
		(node.get_child(slot) as MultiMeshInstance3D).multimesh = multi

func _exit_tree() -> void:
	for job: Job in pending.values():
		WorkerThreadPool.wait_for_task_completion(job.task)
	pending.clear()

func transit(game: Node) -> bool:
	if game.riding: return false
	if aboard:
		aboard = false
		game.player.show()
		var at := Vector2(rail.position.x,rail.position.z)
		var nearest: Vector2 = Regions.RAIL[0]
		for p: Vector2 in Regions.RAIL:
			if p.distance_to(at)<nearest.distance_to(at): nearest = p
		game.pos = game.island.resolve(at,0.32,nearest)
		return true
	for i in Regions.RAIL.size():
		var station: Vector2 = Regions.RAIL[i]
		if station.distance_to(game.pos)<6:
			rail_progress = Regions.station_distance(i)
			aboard = true
			game.player.hide()
			return true
	return false

func update(game: Node,dt: float) -> void:
	focus(game.pos,false,2 if game.layers.tall else 1)
	var id := Regions.district(game.pos)
	var market := Regions.Terrain.town(game.pos)
	if id != district_id or market!=town_name:
		town_name = market
		populate(game,id)
	parking_time += dt
	next_traffic -= dt
	if next_traffic<=0:
		next_traffic = 0.48
		_frontages(game)
		_coastal_traffic(game)
	var to_stop := INF
	for i in 4:
		to_stop = minf(to_stop,absf(wrapf(rail_progress-Regions.station_distance(i),-Regions.LAP*0.5,Regions.LAP*0.5)))
	rail_progress = fposmod(rail_progress+dt*lerpf(6.5,19,smoothstep(4,30,to_stop)),Regions.LAP)
	var pose := Regions.track(rail_progress)
	var heading := atan2(pose.x.x,pose.x.y)
	rail.position = Vector3(pose.origin.x,9.72,pose.origin.y)
	rail.rotation.y = heading
	if aboard: game.pos = pose.origin
	for i in reptiles.size():
		var x: float = -795+i*83+sin(game.clock*0.64+i)*17
		var pos := Vector2(x,Regions.river(x)+sin(game.clock+i)*7)
		var animal := reptiles[i]
		animal.position = game.ground(pos)
		animal.rotation.y = PI/2 if cos(game.clock*0.64+i)>0 else -PI/2
		if not game.riding and game.pos.distance_to(pos)<2 and game.knocked_down<=0:
			game.hurt(12)
			game.knocked_down = 1.0

func _market(game: Node) -> void:
	var c: Vector2 = Regions.Terrain.towns[town_name]
	for p: Vector2 in regions.villages.bays[town_name]:
		var occupied := false
		for parked: Node in game.cars:
			if parked.pos.distance_squared_to(p)<16:
				occupied = true
				break
		if occupied: continue
		if vacant_until.has(p): continue
		var models := ["pickup","ion","kite","offroad","cascade","solace","regent","mistral"]
		var car: Node = game.spawn(models[visitors.size()+posmod(int(c.x),4)],p,0,visitors.size()+3)
		visitors.append(car)
	for side: float in [-1,1]:
		var corners := PackedVector2Array()
		for d: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			corners.append(c+d*(55+side*2))
		if side<0: corners.reverse()
		var path: PackedVector2Array = game.traffic.rounded(corners)
		for i in 3:
			var idx := i*12+5
			var dir := path[idx]-path[idx-1]
			var car: Node = game.spawn(PUBLIC_CARS[posmod(int(c.x)+i*7+int(side)*5,PUBLIC_CARS.size())],path[idx-1],atan2(dir.x,dir.y),i)
			car.path = path
			car.cursor = idx
			car.pilot = "traffic"
			visitors.append(car)
		# Choose a complete stretch of sidewalk. A route can cross the town at any
		# angle, so testing just its ends used to put walkers in the middle of a lane.
		var placed := 0
		for offset: int in [0,55,-55]:
			for j in 12:
				var t := Vector2.RIGHT if j<6 else Vector2.DOWN
				var a := c+t*(j%6*17-50)+t.orthogonal()*(offset+side*6.32)
				var b := a+t*12
				if not _walk_clear(game,a,b): continue
				var sprite: Sprite3D = game.people.civilian(j+5,"visitor")
				game.scene.add_child(sprite)
				var npc := {"pos":a,"sprite":sprite,"last":a,"next":b,"patrol":true,"fear":0.0,"down":0.0,"speed":1.45}
				game.traffic.walkers.append(npc)
				pedestrians.append(npc)
				geometry_pose(game,npc)
				placed+=1
				if placed==6: break
			if placed==6: break

func _walk_clear(game: Node,a: Vector2,b: Vector2) -> bool:
	for i in 9:
		var p := a.lerp(b,i/8.0)
		if Regions.streets.on_grid(p,0.4) or Regions.Terrain.road_distance(p)<7.25: return false
		if game.island.resolve(p,0.32,Vector2.INF)!=p: return false
	return true

func _release(game: Node,actor: Node) -> void:
	if not is_instance_valid(actor) or actor==game.riding or actor.pilot=="player" or actor==game.motor_pool.hitch: return
	game.cars.erase(actor)
	if DisplayServer.get_name()=="headless": actor.mesh = null
	actor.queue_free()

# Mix the route segment and direction independently. A fixed offset between
# start and index previously made the 20-car table repeat every five cars.
static func coastal_model(at: Vector2,side: int) -> String:
	var seed_id := hash(Vector3i(roundi(at.x),roundi(at.y),side))
	return PUBLIC_CARS[posmod(seed_id,PUBLIC_CARS.size())]

func _coastal_traffic(game: Node) -> void:
	var p: Vector2 = game.pos
	var dock := -1
	var best := 130.0*130.0
	for i in regions.villages.landings.size():
		var d := p.distance_squared_to(regions.villages.landings[i][0])
		if d<best:
			dock = i
			best = d
	if dock!=ramp:
		_release(game,moored)
		ramp = dock
		moored = null
		if dock>=0:
			var row: Array = regions.villages.landings[dock]
			for boat: Node in game.cars:
				if boat.category=="boat" and boat.pos.distance_squared_to(row[0])<20:
					return
			moored = game.spawn(["jetski","speedboat","airboat","submarine"][dock%4],row[0],row[1],dock%6)
	for i in range(highway.size()-1,-1,-1):
		var actor: Node = highway[i]
		if not is_instance_valid(actor) or actor==game.riding or actor.pilot!="coast":
			highway.remove_at(i)
		elif actor.pos.distance_squared_to(p)>180*180 or actor.pos.distance_to(actor.path[-1])<1:
			_release(game,actor)
			highway.remove_at(i)
	if not Regions.Terrain.sections.has(center) or highway.size()>=4: return
	var closest := 53.0*53.0
	var index := 0
	var road := PackedVector2Array()
	for row: Array in Regions.Terrain.sections[center]:
		var points: PackedVector2Array = Regions.Terrain.routes[row[0]]
		var d := p.distance_squared_to(points[row[1]])
		if d<closest:
			closest = d
			index = row[1]
			road = points
	if road.is_empty(): return
	for side: int in [-1,1]:
		var start := index-22*side
		if start<0 or start>=road.size() or p.distance_to(road[start])<53 or game.layers.tall: continue
		var clear := true
		for car: Node in game.cars:
			if car.pos.distance_squared_to(road[start])<34*34:
				clear = false
				break
		if not clear or highway.size()>=4: continue
		var lane := PackedVector2Array()
		for k in range(start,clampi(start+135*side,-1,road.size()),side):
			lane.append(road[k]-Regions.Terrain._edge(road,k)*3*side)
		if lane.size()<14: continue
		var dir := lane[1]-lane[0]
		var model := coastal_model(road[start],side)
		for other: Node in highway:
			if other.kind==model:
				model = PUBLIC_CARS[(PUBLIC_CARS.find(model)+7)%PUBLIC_CARS.size()]
		var actor: Node = game.spawn(model,lane[0],atan2(dir.x,dir.y),posmod(hash(road[start]),8))
		actor.pilot = "coast"
		actor.cursor = 1
		actor.path = lane
		actor.velocity = dir.normalized()*12
		highway.append(actor)

# Parked stock belongs to the neighbourhood only until it is used.
func claim(car: Node) -> void:
	var bay: Variant = parked.find_key(car)
	if bay!=null:
		parked.erase(bay)
		vacant_until[bay] = parking_time+180.0
	if visitors.has(car):
		visitors.erase(car)
		if car.pilot=="" and town_name!="":
			for point: Vector2 in regions.villages.bays[town_name]:
				if car.pos.distance_squared_to(point)<9: vacant_until[point] = parking_time+180.0
	highway.erase(car)
	if car==moored: moored = null

func _frontages(game: Node) -> void:
	var focus: Vector2 = game.pos
	# Wait three simulation minutes AND a departure. Looking at an empty
	# bay indefinitely must never materialize a car in front of the player.
	for bay: Vector2 in vacant_until.keys():
		if parking_time>=vacant_until[bay] and focus.distance_squared_to(bay)>135*135:
			vacant_until.erase(bay)
	for at: Vector2 in parked.keys():
		var car: Node = parked[at]
		if not is_instance_valid(car) or car==game.riding or car==game.motor_pool.hitch or car.pilot!="":
			parked.erase(at)
		elif focus.distance_squared_to(car.pos)>115*115:
			_release(game,car)
			parked.erase(at)
	for at: Vector2 in neighbours.keys():
		if focus.distance_squared_to(at)>95*95:
			var npc: Dictionary = neighbours[at]
			game.traffic.walkers.erase(npc)
			npc.sprite.queue_free()
			neighbours.erase(at)
	if parked.size()>=12 and neighbours.size()>=8: return
	var candidates: Array = []
	for key: Vector2i in active:
		for row: Array in Regions.neighborhoods.parking.get(key,[]):
			if focus.distance_squared_to(row[0])<80*80: candidates.append(row)
	candidates.sort_custom(func(a: Array,b: Array) -> bool: return focus.distance_squared_to(a[0])<focus.distance_squared_to(b[0]))
	for row: Array in candidates:
		var p: Vector2 = row[0]
		var serial: int = row[2]
		if neighbours.size()<8 and not neighbours.has(p) and serial%3:
			var dir := Vector2(sin(row[1]),cos(row[1]))
			var walk := dir.orthogonal()
			var at: Vector2 = row[4]
			var end := at+walk*8.5
			if _walk_clear(game,at,end):
				var sprite: Sprite3D = game.people.civilian(serial%35+1)
				game.scene.add_child(sprite)
				var npc := {"pos":at,"last":at,"next":end,"patrol":true,"sprite":sprite,"speed":1.2,"fear":0.0,"down":0.0}
				game.traffic.walkers.append(npc)
				neighbours[p] = npc
				geometry_pose(game,npc)
		if parked.size()>=12 or parked.has(p) or vacant_until.has(p) or p.distance_squared_to(focus)<53*53 or game.layers.tall: continue
		var clear := true
		for car: Node in game.cars:
			if car.pos.distance_squared_to(p)<18:
				clear = false
				break
		if not clear: continue
		var variety := posmod(hash(Vector2i(p.round())),1000003)
		var model: String = PUBLIC_CARS[variety%PUBLIC_CARS.size()]
		if row[3]==4 and variety%4==1: model = "offroad"
		if row[3]==3 and variety%5==1: model = "pickup" if variety%2 else "summit"
		parked[p] = game.spawn(model,p,row[1],(variety/23)%8)

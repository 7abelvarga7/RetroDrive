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
var rail_speed := 6.5
var rail_dwell := 0.0
var bogies: Array[MeshInstance3D] = []
var doors: Array[MeshInstance3D] = []
const WHEELBASE := 8.9
const DWELL := 2.4
var spare_cars: Array[Node] = []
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
	"coral","bayline","sierra","orbit","dune","arrow","lilac","pearl","lagoon","sable","rio","breeze","sunliner","surf","parcel"]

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
		game.traffic.recycle(npc.sprite)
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
			var car: Node = _vehicle(game,PUBLIC_CARS[(id*3+i*7+side*4)%PUBLIC_CARS.size()],p,atan2(path[index].x-p.x,path[index].y-p.y),i)
			car.path = path
			car.cursor = index
			car.pilot = "traffic"
			visitors.append(car)
		for i in 8:
			var start := c+Vector2(i*26-94,10*side)
			if id==3 and i==0: start = Vector2(-48,-312+side*2)
			var end := start+Vector2(20,0)
			if not _walk_clear(game,start,end): continue
			var sprite: Sprite3D = game.traffic.acquire(game,i+3,"police" if id==3 and i==0 else ("visitor" if id==1 else "street"))
			var npc := {"pos":start,"sprite":sprite,"last":start,"next":end,"patrol":true,"fear":0.0,"down":0.0,"speed":1.6}
			geometry_pose(game,npc)
			game.traffic.walkers.append(npc)
			pedestrians.append(npc)

# Extend a frontage to the next clear corner. Walk back via a different
# pavement edge, adding a side street or plaza detour when space permits.
func walking_route(game: Node,a: Vector2,b: Vector2) -> PackedVector2Array:
	var t := a.direction_to(b)
	var lane := PackedVector2Array([a,a.lerp(b,0.43),b])
	for i in 4:
		var p := lane[-1]+t*5.5
		if not _walk_clear(game,lane[-1],p): break
		lane.append(p)
	for i in 3:
		var p := lane[0]-t*5.5
		if not _walk_clear(game,lane[0],p): break
		lane.insert(0,p)
	var path := lane.duplicate()
	var side := t.orthogonal()
	if hash(Vector2i(a.round()))%2: side = -side
	for i in range(lane.size()-1,-1,-1):
		var found := false
		var offset := 1.14+posmod(hash(lane[i]),46)*0.01
		for width: float in [4.8,-4.8,offset,-offset,0.58,-0.58]:
			var q := lane[i]+side*width
			var after := lane[maxi(i-1,0)]
			if _walk_clear(game,path[-1],q) and _walk_clear(game,q,after):
				path.append(q)
				found = true
				break
		if not found and path[-1]!=lane[i]:
			path.append(lane[i])
	if path[-1]==path[0]: path.resize(path.size()-1)
	return path

func geometry_pose(game: Node,npc: Dictionary) -> void:
	npc.route = walking_route(game,npc.last,npc.next)
	if posmod(hash(npc.pos),2): npc.route.reverse()
	npc.index = (npc.route.find(npc.last)+1)%npc.route.size()
	npc.next = npc.route[npc.index]
	npc.speed = 1.08+posmod(hash(npc.pos),84)*0.01
	game.People.pose(npc.sprite,npc.pos,npc.next-npc.pos,npc.speed,game.clock)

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
			var margin := 2.8 if kind in Foliage.TREES else 1.4
			if Regions.streets.on_grid(p,margin) or Regions.Terrain.road_distance(p)<6.4+margin: continue
			if row.size()<4 and Regions.neighborhoods.occupied(p,margin*0.58): continue
			var clearance := margin*0.7
			if kind in Foliage.TREES:
				clearance = Foliage.setback(kind,Foliage.HEIGHTS[kind]*row[1])
				if not Regions.neighborhoods.canopy_clear(p,clearance): continue
			elif not Regions.neighborhoods.driveway_clear(p): continue
			var inside := false
			for plot: Rect2 in plots:
				if plot.grow(clearance).has_point(p):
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
			var basis := Foliage.plant_basis(kind,height)
			var origin := Vector3(p.x,y+0.06,p.y)+basis.y*0.5
			if not groups.has(kind): groups[kind] = []
			groups[kind].append(Transform3D(basis,origin))

func setup(game: Node) -> void:
	surface = game.street_material
	vegetation = game.island.vegetation
	var outer := Regions.Terrain.frontier
	outer.install_passes(game.island,surface,game.island)
	game.island.lamps.append_array(outer.lights)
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
			m.box(Vector3(side*1.351,0.03,end*3.6),Vector3(0.04,2.03,1.48),Color("192441"))
			m.box(Vector3(side*1.391,1.04,end*3.6),Vector3(0.11,0.09,1.31),Regions.LEMON)
			m.box(Vector3(side*1.38,-1.01,end*3.6),Vector3(0.19,0.10,1.49),Regions.TEAL)
			m.box(Vector3(side*1.34,0.58,end*1.72),Vector3(0.035,0.26,2.11),Color("38658a"))
		m.box(Vector3(0,1.37,end*3),Vector3(1.73,0.24,2.15),Color("8195a7"))
	rail.mesh = m.build(surface)
	add_child(rail)
	# Each door leaf shares its mesh and motion with the other three
	# corresponding leaves. The coach remains a single rigid body.
	for direction: float in [-1,1]:
		m = Geometry.new()
		for side: float in [-1,1]:
			for end: float in [-1,1]:
				var z := end*3.6+direction*0.352
				m.box(Vector3(side*1.413,0.025,z),Vector3(0.076,1.94,0.684),Regions.TEAL)
				m.box(Vector3(side*1.46,0.39,z),Vector3(0.029,0.85,0.48),Regions.GLASS)
				m.box(Vector3(side*1.464,-0.5,z),Vector3(0.031,0.18,0.62),Regions.LEMON)
		var leaf := MeshInstance3D.new()
		leaf.mesh = m.build(surface)
		rail.add_child(leaf)
		doors.append(leaf)
	m = Geometry.new()
	m.box(Vector3.ZERO,Vector3(1.88,0.29,1.77),Regions.GLASS)
	for side: float in [-1,1]:
		m.box(Vector3(side*0.775,-0.18,0),Vector3(0.34,0.41,1.52),Color("29314a"))
		for end: float in [-1,1]:
			m.box(Vector3(side*0.94,-0.11,end*0.46),Vector3(0.17,0.30,0.34),Color("627492"))
	var chassis := m.build(surface)
	for i in 2:
		var bogie := MeshInstance3D.new()
		bogie.mesh = chassis
		rail.add_child(bogie)
		bogies.append(bogie)
	_train_pose()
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
				_unload_plots(key)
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

var installed_walls := {}
func _unload_plots(key: Vector2i) -> void:
	var island: Node = vegetation.grove.host
	for rect: Rect2 in installed_walls.get(key,[]): island.remove_wall(rect)
	installed_walls.erase(key)

func _install(key: Vector2i,geometry: Geometry,groups: Dictionary) -> void:
	for row: Array in Regions.Terrain.frontier.plots.get(key,[]):
		var d: Vector2 = row[1]
		var xf := Transform2D(d.angle(),row[0])
		var box := Rect2(-7.1,-5.7,14.2,11.4)
		var rect := xf*box
		vegetation.grove.host.add_wall(rect,[xf.affine_inverse(),box])
		if not installed_walls.has(key): installed_walls[key] = []
		installed_walls[key].append(rect)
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
	if not groups.is_empty():
		if node.get_child_count()==1:
			var batch := MultiMeshInstance3D.new()
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			node.add_child(batch)
		(node.get_child(1) as MultiMeshInstance3D).multimesh = vegetation.region_batch(key,groups)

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
			rail_dwell = DWELL
			rail_speed = 0
			_train_pose()
			aboard = true
			game.player.hide()
			return true
	return false

const Course := preload("res://racing/courses.gd")
const Festival := preload("res://racing/festival.gd")
const Outer := preload("res://world/heartland.gd")
var venue_id := -1
var loaners: Array[Node] = []
var road_guests: Array[Dictionary] = []

func _motorpark(g: Node) -> void:
	var at := Outer.venue(g.pos,285)
	if at==venue_id: return
	if g.island.motorpark:
		for car: Node in loaners:
			if is_instance_valid(car) and not car.get_meta("claimed",false): _release(g,car)
		loaners.clear()
		for actor: Dictionary in road_guests:
			g.traffic.walkers.erase(actor)
			g.traffic.recycle(actor.sprite)
		road_guests.clear()
		g.race._dispose(g.island.motorpark)
		g.island.motorpark = null
	venue_id = at
	if at<0: return
	var course := Course.new()
	course.practice(at)
	var arena := Festival.new()
	arena.permanent = true
	var origin := Outer.gate(at)
	arena.position = Vector3(origin.x,1.0,origin.y)
	add_child(arena)
	arena.build(g,course)
	g.island.motorpark = arena
	for i in 3:
		var p := origin+Vector2(-3.3+i*3.4,-143)
		var vacant := true
		for other in g.cars:
			if other.pos.distance_squared_to(p)<9: vacant = false
		if not vacant: continue
		var car := _vehicle(g,["rally","coupe","supercar"][i],p,PI,i+at)
		car.set_meta("claimed",false)
		loaners.append(car)
	for i in 6:
		var first := origin+Vector2(20.3+i%2*1.52,-138+i*4)
		var end := first+Vector2(0,22+i*1.7)
		var actor := g.traffic.acquire(g,at*6+i,"visitor") as Sprite3D
		var npc := {"pos":first,"sprite":actor,"last":first,"next":end,"patrol":true,"fear":0.0,"down":0.0,"speed":1.17+i*0.1}
		geometry_pose(g,npc)
		g.traffic.walkers.append(npc)
		road_guests.append(npc)

func update(game: Node,dt: float) -> void:
	_motorpark(game)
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
	_advance_train(dt)
	if aboard: game.pos = Vector2(rail.position.x,rail.position.z)
	for i in reptiles.size():
		var x: float = -795+i*83+sin(game.clock*0.64+i)*17
		var pos := Vector2(x,Regions.river(x)+sin(game.clock+i)*7)
		var animal := reptiles[i]
		animal.position = game.ground(pos)
		animal.rotation.y = PI/2 if cos(game.clock*0.64+i)>0 else -PI/2
		if not game.riding and game.pos.distance_to(pos)<2 and game.knocked_down<=0:
			game.hurt(12)
			game.knocked_down = 1.0

func _advance_train(dt: float) -> void:
	if rail_dwell>0.0:
		rail_dwell = maxf(0,rail_dwell-dt)
	elif dt>0:
		var remaining := Regions.LAP
		var station := 0.0
		for i in Regions.RAIL.size():
			var at := Regions.station_distance(i)
			var distance := fposmod(at-rail_progress,Regions.LAP)
			if distance>0.0 and distance<remaining:
				station = at
				remaining = distance
		# Approach each platform on a braking curve, then pull away from
		# rest. Integrating the mean velocity avoids a final lurch.
		var target := minf(19.0,sqrt(2.0*3.6*remaining))
		var speed := move_toward(rail_speed,target,dt*(4.0 if target<rail_speed else 3.0))
		var distance := (rail_speed+speed)*0.5*dt
		if distance>=remaining:
			rail_progress = station
			rail_speed = 0.0
			rail_dwell = DWELL
		else:
			rail_progress = fposmod(rail_progress+distance,Regions.LAP)
			rail_speed = speed
	_train_pose()

func _train_pose() -> void:
	# The running gear pivots independently on the guideway. The cabin
	# follows the chord, so it eases into and out of every bend.
	var front := Regions.track(rail_progress+WHEELBASE*0.5)
	var back := Regions.track(rail_progress-WHEELBASE*0.5)
	var centerline := (front.origin+back.origin)*0.5
	var axis := front.origin-back.origin
	rail.position = Vector3(centerline.x,9.94,centerline.y)
	rail.rotation.y = atan2(axis.x,axis.y)
	var openness := smoothstep(0.10,0.57,minf(rail_dwell,DWELL-rail_dwell))
	for i in 2:
		var track := front if i==0 else back
		bogies[i].position = rail.transform.inverse()*Vector3(track.origin.x,8.52,track.origin.y)
		bogies[i].rotation.y = atan2(track.x.x,track.x.y)-rail.rotation.y
		doors[i].position.z = (-0.62 if i==0 else 0.62)*openness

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
		var car: Node = _vehicle(game,models[visitors.size()+posmod(int(c.x),4)],p,0,visitors.size()+3)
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
			var car: Node = _vehicle(game,PUBLIC_CARS[posmod(int(c.x)+i*7+int(side)*5,PUBLIC_CARS.size())],path[idx-1],atan2(dir.x,dir.y),i)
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
				var sprite: Sprite3D = game.traffic.acquire(game,j+5,"visitor")
				var npc := {"pos":a,"sprite":sprite,"last":a,"next":b,"patrol":true,"fear":0.0,"down":0.0,"speed":1.45}
				game.traffic.walkers.append(npc)
				pedestrians.append(npc)
				geometry_pose(game,npc)
				placed+=1
				if placed==6: break
			if placed==6: break

func _walk_clear(game: Node,a: Vector2,b: Vector2) -> bool:
	# Include reserved bays even before a parked car streams in.
	var low := Regions.cell(a.min(b)-Vector2.ONE*3.25)
	var high := Regions.cell(a.max(b)+Vector2.ONE*3.25)
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			if _crosses_bay(Vector2i(x,z),a,b): return false
	var steps := maxi(1,ceili(a.distance_to(b)/0.48))
	for i in steps+1:
		var p := a.lerp(b,float(i)/steps)
		if Regions.streets.on_grid(p,0.4) or Regions.Terrain.road_distance(p)<7.25: return false
		if game.island.resolve(p,0.32,Vector2.INF)!=p: return false
	return true

func _bays(key: Vector2i) -> Array:
	if Regions.Terrain.frontier.parking.has(key): return Regions.Terrain.frontier.parking[key]
	return Regions.neighborhoods.parking.get(key,[])

func _crosses_bay(key: Vector2i,a: Vector2,b: Vector2) -> bool:
	for row: Array in _bays(key):
		var bay: Vector2 = row[0]
		if bay.distance_squared_to(a)>900: continue
		var axle := Vector2(sin(row[1]),cos(row[1]))*1.64
		var near := Geometry2D.get_closest_points_between_segments(a,b,bay-axle,bay+axle)
		if near[0].distance_squared_to(near[1])<1.93: return true
	return false

func _vehicle(game: Node,kind: String,at: Vector2,angle: float,tint: int) -> Node:
	if spare_cars.is_empty() or game.fleet.registry[kind].type=="boat":
		return game.spawn(kind,at,angle,tint)
	var actor: Node = spare_cars.pop_back()
	actor.setup(game.fleet,kind,at,angle,tint)
	actor.show()
	game.cars.append(actor)
	return actor

func _release(game: Node,actor: Node) -> void:
	if not is_instance_valid(actor) or actor==game.riding or actor.pilot=="player" or actor==game.motor_pool.hitch: return
	game.cars.erase(actor)
	if spare_cars.size()<16 and actor.category!="boat" and actor.health==100 and actor.fuse<0 and not actor.wreck:
		actor.hide()
		actor.pilot = ""
		actor.path = PackedVector2Array()
		actor.cursor = 0
		actor.velocity = Vector2.ZERO
		actor.cooldown = 0
		actor.stuck = 0
		actor.spring = 0
		actor.bounce = 0
		actor.tilt = 0
		actor.pitch = 0
		actor.mods.clear()
		actor.trunk.clear()
		if actor.collider: actor.collider.collision_layer = 0
		spare_cars.append(actor)
		return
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
			moored = _vehicle(game,["jetski","speedboat","airboat","submarine","skipper","rescue"][dock%6],row[0],row[1],dock%6)
	for i in range(highway.size()-1,-1,-1):
		var actor: Node = highway[i]
		if not is_instance_valid(actor) or actor==game.riding or actor.pilot!="coast":
			highway.remove_at(i)
		elif actor.pos.distance_squared_to(p)>180*180 or actor.pos.distance_to(actor.path[-1])<1:
			_release(game,actor)
			highway.remove_at(i)
	var remote := Regions.Terrain.frontier.road_cells.has(center)
	if remote and Regions.Terrain.Heartland.venue(p,32)>=0: return
	if not (remote or Regions.Terrain.sections.has(center)) or highway.size()>=4: return
	var closest := 53.0*53.0
	var index := 0
	var road := PackedVector2Array()
	var candidates: Array = Regions.Terrain.frontier.road_cells[center] if remote else Regions.Terrain.sections[center]
	for row: Array in candidates:
		var points: PackedVector2Array = Regions.Terrain.frontier.roads[row[0]] if remote else Regions.Terrain.routes[row[0]]
		var d := p.distance_squared_to(points[row[1]])
		if d<closest:
			closest = d
			index = row[1]
			road = points
	if road.is_empty(): return
	for side: int in [-1,1]:
		var start := index-(9 if remote else 22)*side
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
		var actor: Node = _vehicle(game,model,lane[0],atan2(dir.x,dir.y),posmod(hash(road[start]),8))
		actor.pilot = "coast"
		actor.cursor = 1
		actor.path = lane
		actor.velocity = dir.normalized()*12
		highway.append(actor)

# Parked stock belongs to the neighbourhood only until it is used.
func claim(car: Node) -> void:
	if car in loaners: car.set_meta("claimed",true)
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
			game.traffic.recycle(npc.sprite)
			neighbours.erase(at)
	if parked.size()>=12 and neighbours.size()>=8: return
	var candidates: Array = []
	for key: Vector2i in active:
		for row: Array in _bays(key):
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
				var sprite: Sprite3D = game.traffic.acquire(game,serial%35+1)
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
		parked[p] = _vehicle(game,model,p,row[1],(variety/23)%8)

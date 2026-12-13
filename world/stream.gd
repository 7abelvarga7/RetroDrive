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
var pine: Mesh
var leaves: Mesh
var rail := MeshInstance3D.new()
var rail_progress := 0.0
var aboard := false
var reptiles: Array[MeshInstance3D] = []
var key_groups := {}
var district_id := 0
var visitors: Array[Node] = []
var pedestrians: Array[Dictionary] = []

func populate(game: Node,id: int) -> void:
	district_id = id
	for vehicle: Node in visitors:
		if not is_instance_valid(vehicle) or vehicle == game.riding or vehicle.pilot == "player": continue
		game.cars.erase(vehicle)
		if DisplayServer.get_name()=="headless": vehicle.mesh = null
		vehicle.queue_free()
	visitors.clear()
	for npc: Dictionary in pedestrians:
		game.traffic.walkers.erase(npc)
		npc.sprite.queue_free()
	pedestrians.clear()
	if id == 0: return
	var c: Vector2 = Regions.districts[id].center
	for side in [-1,1]:
		var path: PackedVector2Array = game.traffic.rounded(Regions.lane(id,side))
		for i in 4:
			var index := i*9
			var p := path[index-1].lerp(path[index],0.46)
			var car: Node = game.spawn(["taxi","suv","van","compact"][i],p,atan2(path[index].x-p.x,path[index].y-p.y),i)
			car.path = path
			car.cursor = index
			car.pilot = "traffic"
			visitors.append(car)
		for i in 8:
			var start := c+Vector2(i*26-94,10*side)
			var end := start+Vector2(20,0)
			var sprite: Sprite3D = game.people.spawn(i+3)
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
	var poses := []
	var task: int
	func prepare() -> void:
		Regions.Terrain.bake(key,geometry,poses)
		for part: Array in parts:
			geometry.box(part[0],part[1],part[2],part[3],part[4])

func setup(game: Node) -> void:
	surface = game.street_material
	leaves = game.island.vegetation.meshes.palm
	for r: Rect2 in regions.obstacles:
		var c := r.get_center()
		game.island.solid(c.x,c.y,r.size.x,r.size.y)
	game.island.lamps.append_array(regions.lamps)
	var m := Geometry.new()
	m.box(Vector3.UP*2,Vector3(0.6,4,0.6),Color("804c44"))
	for i in 3:
		m.box(Vector3.UP*(3+i*1.6),Vector3(5-i,4,5-i),Color("205954").lightened(i*0.09),Basis(Vector3.UP,i),Vector2(0.08,0.08))
	pine = m.build(surface)
	m = Geometry.new()
	m.box(Vector3.ZERO,Vector3(2.6,2.6,13),Regions.CONCRETE)
	m.box(Vector3.UP*0.3,Vector3(2.66,1.1,13.2),Regions.GLASS)
	m.box(Vector3.DOWN*0.54,Vector3(2.69,0.35,13.24),Regions.LIT)
	for i in range(-5,6,2):
		m.box(Vector3(0,0.3,i),Vector3(2.73,1.1,0.13),Regions.TEAL)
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
				old.hide()
				var surface_node := old.get_child(0) as MeshInstance3D
				var old_mesh := surface_node.mesh
				if old_mesh: surface_node.mesh = null
				(old.get_child(1) as MultiMeshInstance3D).multimesh = null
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
			job.task = WorkerThreadPool.add_task(job.prepare)
			pending[key] = job
	for key: Vector2i in pending.keys():
		var job: Job = pending[key]
		if sync or WorkerThreadPool.is_task_completed(job.task):
			WorkerThreadPool.wait_for_task_completion(job.task)
			pending.erase(key)
			if wanted.has(key):
				_install(key,job.geometry,job.poses)
				if not sync: break

func _install(key: Vector2i,geometry: Geometry,poses: Array) -> void:
	var node: Node3D
	if pool.is_empty():
		node = Node3D.new()
		add_child(node)
		node.add_child(MeshInstance3D.new())
		node.add_child(MultiMeshInstance3D.new())
	else:
		node = pool.pop_back()
	node.show()
	active[key] = node
	var surface_node: MeshInstance3D = node.get_child(0)
	if not geometry.indices.is_empty(): surface_node.mesh = geometry.build(surface)
	poses.append_array(regions.trees.get(key,[]))
	if poses.is_empty(): return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = pine if poses[0][2] == 4 else leaves
	multi.instance_count = poses.size()
	for i in poses.size():
		var p: Vector2 = poses[i][0]
		var origin := Vector3(p.x,Regions.Terrain.height(p),p.y)
		var basis := Basis.IDENTITY.scaled(Vector3.ONE*float(poses[i][1]))
		if multi.mesh == leaves:
			basis = Basis.from_euler(Vector3(-0.61548,PI/4,0))*basis.scaled(Vector3.ONE*7)
			origin += basis.y*0.5
		multi.set_instance_transform(i,Transform3D(basis,origin))
	(node.get_child(1) as MultiMeshInstance3D).multimesh = multi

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
			rail_progress = [0,260,388,648][i]
			aboard = true
			game.player.hide()
			return true
	return false

func update(game: Node,dt: float) -> void:
	focus(game.pos,false,2 if game.layers.tall else 1)
	var id := Regions.district(game.pos)
	if id != district_id: populate(game,id)
	rail_progress = fposmod(rail_progress+dt*19,776)
	var distance := rail_progress
	for i in 4:
		var a: Vector2 = Regions.RAIL[i]
		var b: Vector2 = Regions.RAIL[(i+1)%4]
		if distance <= a.distance_to(b):
			var p := a.move_toward(b,distance)
			rail.position = game.ground(p)+Vector3.UP*9.65
			rail.rotation.y = atan2(b.x-a.x,b.y-a.y)
			if aboard: game.pos = p
			break
		distance -= a.distance_to(b)
	for i in reptiles.size():
		var x: float = -795+i*83+sin(game.clock*0.64+i)*17
		var pos := Vector2(x,Regions.river(x)+sin(game.clock+i)*7)
		var animal := reptiles[i]
		animal.position = game.ground(pos)
		animal.rotation.y = PI/2 if cos(game.clock*0.64+i)>0 else -PI/2
		if not game.riding and game.pos.distance_to(pos)<2 and game.knocked_down<=0:
			game.hurt(12)
			game.knocked_down = 1.0

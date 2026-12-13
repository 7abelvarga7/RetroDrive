extends RefCounted
const Car := preload("res://simulation/car.gd")
const People := preload("res://art/people.gd")
const Island := preload("res://world/island.gd")
const Junctions := preload("res://simulation/junctions.gd")
const Regions := preload("res://world/regions.gd")
var junctions := Junctions.new()
var spare: Array[Sprite3D] = []
var recovery := 0.0
var allow_diner_stops := false
var fearful := false
var dining: Array[Car] = []
var routes: Array[PackedVector2Array] = []
var sidewalks := {}
var walkers: Array[Dictionary] = []
var crossing_now := PackedVector2Array()
var rng := RandomNumberGenerator.new()

# Cut each intersection corner with a quadratic Bezier arc tangent to both lanes.
static func rounded(corners: PackedVector2Array, radius := 6.0, loop := true) -> PackedVector2Array:
	var path := PackedVector2Array()
	for i in corners.size():
		var pivot := corners[i]
		if not loop and (i == 0 or i == corners.size()-1):
			path.append(pivot)
			continue
		var cut := minf(radius,0.49*minf(pivot.distance_to(corners[i-1]),pivot.distance_to(corners[(i+1)%corners.size()])))
		var start := pivot+pivot.direction_to(corners[i-1])*cut
		var end := pivot+pivot.direction_to(corners[(i+1)%corners.size()])*cut
		for j in 9:
			var t := float(j)/8
			path.append(start.lerp(pivot,t).lerp(pivot.lerp(end,t),t))
	return path

func link(a: Vector2,b: Vector2) -> void:
	for p: Vector2 in [a,b]:
		if not sidewalks.has(p):
			sidewalks[p] = []
		var next := a if p == b else b
		if not sidewalks[p].has(next):
			sidewalks[p].append(next)

func _init() -> void:
	rng.seed = 1967
	for s in [-1.0,1.0]:
		for lane in [2.0,6.0]:
			var left := -152.2 if lane == 6 else -52.2
			var right := 152.2 if lane == 6 else 52.2
			var corners := PackedVector2Array([Vector2(left,-s*lane),Vector2(right,-s*lane),Vector2(right,s*62.2),Vector2(left,s*62.2)])
			if s < 0:
				corners.reverse()
			routes.append(rounded(corners))
	for x in Island.CROSS:
		for side in [-1.0,1.0]:
			var sx: float = x+side*6
			for z in [-60,0,60]:
				var w := 9.5 if z == 0 else 5.85
				link(Vector2(sx,z-w),Vector2(sx,z+w))
				for sign_z in [-1,1]:
					var sz: float = z+sign_z*w
					if x < 150 and side > 0:
						link(Vector2(sx,sz),Vector2(sx+88,sz))
					link(Vector2(sx,sz),Vector2(x-side*6,sz))
			link(Vector2(sx,-54.15),Vector2(sx,-9.5))
			link(Vector2(sx,54.15),Vector2(sx,9.5))

func populate(game: Node) -> void:
	for k in routes.size():
		var path := routes[k]
		for i in 4:
			var index := i*9
			var start := path[index-1].lerp(path[index],0.22+0.14*k)
			var dir := start.direction_to(path[index])
			var car: Car = game.spawn(["bayline","ion","coral","taxi","dune","cascade","orbit","altair","strata","regent","lilac","pulse","sierra","arrow","vela","ambulance","summit","garbage","talon","van"][(k*4+i)%20],start,atan2(dir.x,dir.y),i+k)
			car.path = path
			car.cursor = index
			car.pilot = "traffic"
	var nodes := sidewalks.keys()
	for i in 40:
		var a: Vector2 = nodes[(i*7)%nodes.size()]
		var b: Vector2 = sidewalks[a][rng.randi()%sidewalks[a].size()]
		var sprite: Sprite3D = acquire(game,i+1,"visitor" if i<5 or i in [18,19] else ("beach" if i<12 or i in [16,17] else "street"))
		var p := a.lerp(b,rng.randf())
		if a.distance_to(b)<=20: p = a
		walkers.append({"sprite":sprite,"pos":p,"last":a,"next":b,"fear":0.0,"down":0.0,"speed":rng.randf_range(1.1,2.1)})
		sprite.visible = p.distance_squared_to(game.pos)<1800
		if i in range(12,20):
			var seat: Vector2 = [Vector2(-95,25.05),Vector2(105,25.05),Vector2(-84,-11.9),Vector2(84,11.9),
				Vector2(-32,Island.south(-31)-8),Vector2(32,Island.south(33)-8),Vector2(-18,-16),Vector2(-16.7,-16)][i-12]
			if i>=18: walkers.back().chat = Vector2.RIGHT if i==18 else Vector2.LEFT
			walkers.back().pos = seat
			walkers.back().seat = true
			sprite.set_meta("gesture","sit")
			p = seat
		People.pose(sprite,p,b-a,1.0,0.0)

	junctions.setup(game)
	junctions.deploy(game)

func acquire(game: Node,id: int,role := "street") -> Sprite3D:
	for actor in spare:
		if actor.get_meta("role")==role and actor.get_meta("variant")==id:
			spare.erase(actor)
			actor.show()
			return actor
	var actor: Sprite3D = game.people.civilian(id,role)
	game.scene.add_child(actor)
	return actor

func recycle(actor: Sprite3D) -> void:
	actor.hide()
	actor.set_meta("gesture","")
	if spare.size()<24: spare.append(actor)
	else: actor.queue_free()

func eject(game: Node,car: Car) -> void:
	var side := car.forward().orthogonal()
	var p: Vector2 = game.island.resolve(car.pos+side*(car.radius+0.7),0.24,car.pos)
	var actor := acquire(game,20+car.tint%8)
	walkers.append({"pos":p,"last":p,"next":p+side*7,"patrol":true,"sprite":actor,"ttl":9.0,
		"fear":1.5,"escape":side,"down":0.0,"speed":2.2,"resist":0.57 if car.tint%4==1 else 0.0})
	People.pose(actor,p,side,4.8,game.clock)
	car.door_open = false
	car.dwell = 0.0

# The longest steering lookahead is 18 m. Rebuild once after streaming,
# before cars move. Keep distant cars available for long predictive bypasses.
const BLOCK := 20.0
var blocks := {}
var neighbours := {}
var local_pool: Array[Array] = []
var pool_used := 0

func _bucket() -> Array[Car]:
	if pool_used == local_pool.size():
		var bucket: Array[Car] = []
		local_pool.append(bucket)
	pool_used += 1
	return local_pool[pool_used-1]

func index_cars(cars: Array[Car]) -> void:
	for i in pool_used: local_pool[i].clear()
	pool_used = 0
	blocks.clear()
	neighbours.clear()
	for car in cars:
		var cell := Vector2i((car.pos/BLOCK).floor())
		if not blocks.has(cell): blocks[cell] = _bucket()
		blocks[cell].append(car)

func near_cars(pos: Vector2) -> Array[Car]:
	var cell := Vector2i((pos/BLOCK).floor())
	if neighbours.has(cell): return neighbours[cell]
	var around := _bucket()
	for x in range(cell.x-1,cell.x+2):
		for y in range(cell.y-1,cell.y+2):
			var key := Vector2i(x,y)
			if blocks.has(key): around.append_array(blocks[key])
	neighbours[cell] = around
	return around

static func _bypass(car: Car,obstacle: Car,cars: Array[Car]) -> Vector2:
	var f := car.forward()
	for side in [f.orthogonal(),-f.orthogonal()]:
		var pass_at: Vector2 = obstacle.pos+side*(car.radius+obstacle.radius+0.7)
		if not Regions.streets.on_grid(pass_at) and not (absf(pass_at.x)<155 and absf(pass_at.y)<7): continue
		var clear := true
		for other in cars:
			if other==car or other==obstacle: continue
			if Geometry2D.get_closest_point_to_segment(pass_at,other.pos,other.pos+other.velocity*1.2).distance_to(pass_at)<4.8:
				clear = false
				break
		if clear: return car.pos.direction_to(pass_at+f*0.4)
	return Vector2.ZERO

static func steer(car: Car, dt: float, cars: Array[Car], target_speed: float, loop := true, nearby: Array[Car] = []) -> void:
	var obeying_stop := target_speed<0.5
	var path := car.path
	if path.is_empty() or car.wreck or car.health <= 0:
		return
	var look := clampf(1.25+car.velocity.length()*0.16,1.25,3.8)
	for j in path.size():
		if not loop and car.cursor == path.size()-1:
			target_speed = minf(target_speed,car.pos.distance_to(path[-1])*1.9)
			break
		if car.pos.distance_to(path[car.cursor]) > look:
			break
		car.cursor = (car.cursor+1)%path.size()
	var dir := car.pos.direction_to(path[car.cursor])
	# Brake before tight bends so fast chase cars can track the same sampled arcs.
	var next := (car.cursor+1)%path.size()
	if car.pilot!="coast" and (loop or next>0) and path[car.cursor].distance_squared_to(path[next]) < 10:
		var to_curve := maxf(0,car.pos.distance_to(path[car.cursor])-look)
		target_speed = minf(target_speed,sqrt(6.2*6.2+16*to_curve))
	var f := car.forward()
	# Scripted chases intentionally close the gap for contact beats.
	var ambient := car.pilot in ["traffic","coast","line","response"]
	var candidates := cars if nearby.is_empty() else nearby
	for other in candidates:
		if other == car or other.altitude > 1.5 or absf(other.position.y-car.position.y)>2.3:
			continue
		var d := other.pos-car.pos
		if d.length_squared() > (324 if ambient else 100):
			continue
		var range_ahead := d.dot(f)
		if other.pilot == "traffic" and range_ahead > 0 and absf(f.dot(other.forward())) < 0.5:
			var closing := other.velocity-car.velocity
			var time := clampf(-d.dot(closing)/maxf(0.01,closing.length_squared()),0,0.95)
			if (d+closing*time).length_squared() < 13 and car.get_instance_id() > other.get_instance_id():
				target_speed = 0
		if not ambient:
			if range_ahead>0 and absf(d.cross(f))<1.95:
				target_speed = minf(target_speed,maxf(0,(range_ahead-5.4)*2.1))
		elif range_ahead>0 and absf(d.cross(f))<car.radius+other.radius+0.18:
			if other.wreck and range_ahead<12:
				var around := _bypass(car,other,cars)
				if around!=Vector2.ZERO:
					dir = around
					target_speed = minf(target_speed,4.0)
					continue
			var length := car.half_axis+car.radius+other.radius+other.half_axis*absf(f.dot(other.forward()))
			var gap := maxf(0,range_ahead-length-0.86)
			var lead := maxf(0,other.velocity.dot(f))
			target_speed = minf(target_speed,minf(gap*2.1,sqrt(lead*lead+20.0*gap)))
	var delta := wrapf(atan2(dir.x,dir.y)-car.heading,-PI,PI)
	if absf(delta) > 0.19:
		target_speed = minf(target_speed,5.2)
	car.blocked_time = car.blocked_time+dt if ambient and not obeying_stop and target_speed<0.45 and car.velocity.length()<0.6 else 0.0
	car.stuck = car.stuck+dt if (not ambient or target_speed>0.5) and car.velocity.length()<0.42 else 0.0
	if car.stuck > 3.0 and loop:
		car.cursor = (car.cursor+1)%path.size()
		car.stuck = 0
		car.velocity = -f*2.5
		return
	car.heading += clampf(delta,-dt*1.88,dt*1.88)
	car.brakes = target_speed<car.velocity.length()-0.08 or target_speed<0.1
	var accel := 14.0 if target_speed < car.velocity.length() else 8.0
	var speed := move_toward(car.velocity.length(),target_speed,accel*dt)
	car.velocity = car.forward()*speed

# Pace and stops belong to a walker, independent of traffic's route RNG.
func _stride(npc: Dictionary,dt: float) -> float:
	if npc.has("destination"): return npc.speed
	if not npc.has("rhythm"):
		var rhythm := RandomNumberGenerator.new()
		rhythm.seed = hash([npc.last,npc.next,npc.sprite.get_meta("variant",0)])
		npc.rhythm = rhythm
		npc.pace = npc.speed
		npc.stride = npc.speed
		npc.pause = 0.0
		npc.activity = ""
		npc.change_in = rhythm.randf_range(1.2,4.5)
	var rng_walk: RandomNumberGenerator = npc.rhythm
	npc.pause = maxf(0,npc.pause-dt)
	npc.change_in -= dt
	if npc.fear>0 or npc.down>0:
		npc.pause = 0.0
		npc.change_in = 3.0
	if npc.change_in<=0:
		npc.change_in = rng_walk.randf_range(3.1,7.9)
		npc.pace = clampf(npc.speed*rng_walk.randf_range(0.68,1.28),0.85,2.35)
		if not npc.has("destination") and not npc.has("ttl") and not npc.has("seat"):
			var safe: bool = npc.has("route") or (npc.last.distance_to(npc.next)>20 and npc.pos.distance_to(npc.next)>3)
			if safe and rng_walk.randf()<0.34:
				npc.pause = rng_walk.randf_range(0.9,3.1)
				npc.activity = "wave" if rng_walk.randf()<0.18 else "idle"
				npc.look = npc.pos.direction_to(npc.next).rotated(rng_walk.randf_range(-1.36,1.36))
	var target: float = 0 if npc.pause>0 else npc.pace
	if npc.has("route") and npc.pos.distance_to(npc.next)<0.85: target *= 0.76
	npc.stride = move_toward(npc.stride,target,dt*2.65)
	return npc.stride

# Let walkers meeting on the pavement pass on the right. Offset only
# towards walkable space, and stay on the centreline through crossings.
func _pass(game: Node,npc: Dictionary,dir: Vector2) -> Vector2:
	if npc.has("destination") or npc.has("ttl") or npc.has("seat"): return dir
	if not npc.has("route") and npc.last.distance_to(npc.next)<20: return dir
	if npc.pos.distance_squared_to(npc.next)<1.5: return dir
	var side := dir.orthogonal()
	for other in walkers:
		if other==npc or not other.sprite.visible or other.down>0: continue
		var delta: Vector2 = other.pos-npc.pos
		if delta.length_squared()>2.7 or absf(delta.dot(side))>0.58: continue
		if delta.dot(dir)<0.07: continue
		if delta.dot(side)>0.15: side = -side
		var q: Vector2 = npc.pos+side*0.43+dir*0.46
		if game.island.resolve(q,0.33,Vector2.INF)!=q: return dir
		if npc.has("route"):
			if Regions.streets.on_grid(q,0.42) or Regions.Terrain.road_distance(q)<7.25: return dir
		elif Geometry2D.get_closest_point_to_segment(q,npc.last,npc.next).distance_to(q)>0.79:
			return dir
		return (dir+side*0.65).normalized()
	return dir

func _arrive(npc: Dictionary) -> void:
	var previous: Vector2 = npc.last
	npc.erase("crossing")
	npc.last = npc.next
	if npc.has("route"):
		npc.index = (npc.index+1)%npc.route.size()
		npc.next = npc.route[npc.index]
		var after: Vector2 = npc.route[(npc.index+1)%npc.route.size()]
		var incoming: Vector2 = previous.direction_to(npc.last)
		if incoming.dot(npc.last.direction_to(npc.next))<0.4 and npc.rhythm.randf()<0.44:
			npc.pause = npc.rhythm.randf_range(0.7,2.6)
			npc.activity = "idle"
			npc.look = incoming.lerp(npc.last.direction_to(npc.next),0.42)
		# Only skip collinear intermediate points on the same checked stretch.
		if npc.last.direction_to(npc.next).dot(npc.next.direction_to(after))>0.99999 and npc.rhythm.randf()<0.6:
			npc.index = (npc.index+1)%npc.route.size()
			npc.next = after
	elif npc.has("ttl"):
		npc.next = npc.pos+npc.escape*6
	else:
		var choices: Array = sidewalks[npc.last].duplicate()
		if choices.size()>1: choices.erase(previous)
		npc.next = choices[npc.rhythm.randi()%choices.size()]

func _street_speed(car: Car,speed: float) -> float:
	var limit := junctions.cap(car,speed)
	if limit<=0: return 0
	var forward := car.forward()
	# A walker already in the road retains priority through a signal
	# change. This also covers the unsignalled outer corners.
	for person: Vector2 in crossing_now:
		var diff := person-car.pos
		if diff.length_squared()>400 or absf(diff.cross(forward))>car.radius+0.83: continue
		var ahead := diff.dot(forward)
		if ahead>0:
			var gap := maxf(0,ahead-car.radius-car.half_axis-1.28)
			limit = minf(limit,sqrt(18*gap))
	return limit

func _reaction(npc: Dictionary,car: Car) -> bool:
	var diff: Vector2 = npc.pos-car.pos
	if diff.length_squared()>70 or car.velocity.length_squared()<8: return false
	if absf(car.position.y-npc.sprite.position.y)>1.6: return false
	var direction := car.velocity.normalized()
	if diff.dot(direction)<=0 or absf(diff.cross(direction))>car.radius+0.49: return false
	# Use the nearest point of the chassis, not a bus-length circle.
	var axis := car.forward()
	var on_body := axis*clampf(diff.dot(axis),-car.half_axis,car.half_axis)
	var hit := diff.distance_to(on_body)<car.radius+0.23
	if npc.fear<=0:
		npc.escape = direction.orthogonal()*(1 if diff.dot(direction.orthogonal())>0 else -1)
		npc.fear = 0.8
	# A continuing threat must not restart the cower animation every tick.
	if hit or diff.dot(direction)-car.half_axis-car.radius<car.velocity.length()*0.48:
		npc.fear = minf(npc.fear,0.59)
	if hit: npc.down = 4.5
	return hit

func update(game: Node,dt: float) -> void:
	junctions.tick(game.clock)
	if not game.riding and game.health<100 and game.health>0 and game.wanted.stars==0 and game.pos.distance_squared_to(Vector2(252,-575))<42:
		recovery += dt*12
		game.health = mini(100,game.health+int(recovery))
		recovery -= int(recovery)
	for i in range(walkers.size()-1,-1,-1):
		var actor := walkers[i]
		if not actor.has("ttl"): continue
		actor.ttl -= dt
		if actor.ttl<=0 and actor.pos.distance_squared_to(game.pos)>1800 and actor!=game.sandbox.witness:
			recycle(actor.sprite)
			walkers.remove_at(i)
	crossing_now.clear()
	for walker in walkers:
		if walker.get("crossing",false) and not walker.get("off_shift",false):
			crossing_now.append(walker.pos)
	index_cars(game.cars)
	for car: Car in game.cars:
		if car.pilot == "ferry":
			if absf(car.pos.x)>245:
				car.heading = -signf(car.pos.x)*PI/2
			car.velocity = car.forward()*6
			if car.pos.distance_squared_to(game.pos)<900 and fmod(game.clock,0.15)<dt:
				game.effects.puff(car.position-car.transform.basis.z*3,Color("d5ffff"),0.46)
		elif car.pilot=="coast":
			steer(car,dt,game.cars,junctions.cap(car,14.0),false,near_cars(car.pos))
		elif car.pilot=="line":
			steer(car,dt,game.cars,_street_speed(car,junctions.bus_speed(car,dt)),true,near_cars(car.pos))
		elif car.pilot=="response":
			steer(car,dt,game.cars,junctions.cap(car,10.5),true,near_cars(car.pos))
		elif car.pilot == "diner":
			steer(car,dt,game.cars,6.0,false,near_cars(car.pos))
			if car.pos.distance_to(car.path[-1]) < 0.6:
				car.pilot = ""
		elif car.pilot == "traffic":
			if game.sandbox.chaos>0 and absf(car.pos.y)<8:
				car.velocity = car.forward()*17
			elif game.sandbox.red and absf(car.pos.y)<8 and absf(absf(wrapf(car.pos.x,-50,50))-40)<1.5:
				car.velocity = Vector2.ZERO
			else:
				steer(car,dt,game.cars,_street_speed(car,10.2),true,near_cars(car.pos))
	for npc: Dictionary in walkers:
		var sprite: Sprite3D = npc.sprite
		var distance: float = npc.pos.distance_squared_to(game.pos)
		if distance>1800 or not npc.has("off_shift"):
			npc.off_shift = game.daylight.night>0.68 and sprite.get_meta("role","")!="police" and int(sprite.get_meta("variant",0))%3==1 and not npc.has("ttl")
		sprite.visible = distance<1800 and not npc.off_shift
		var dir: Vector2 = npc.pos.direction_to(npc.next)
		var speed := _stride(npc,dt)
		npc.down = maxf(0,npc.down-dt)
		npc.fear = maxf(0,npc.fear-dt)
		if sprite.visible and npc.down <= 0:
			for car in near_cars(npc.pos):
				if _reaction(npc,car):
					if car==game.riding: game.hit_pedestrian()
					break
		if fearful and npc.pos.distance_squared_to(game.pos) < 36:
			npc.fear = 1.25
			npc.escape = game.pos.direction_to(npc.pos)
		if npc.fear > 0:
			dir = npc.escape
			speed = 5.4
		var action := ""
		if npc.down>0 or npc.fear>0:
			npc.erase("seat")
			npc.erase("chat")
		npc.greeting = maxf(0,npc.get("greeting",0.0)-dt)
		if npc.down > 0:
			speed = 0
			action = "hit" if npc.down>4.25 else "death"
			if npc.down>4.5: action = "hit"
			if npc.down>4.18 and npc.has("escape"):
				npc.pos = game.island.resolve(npc.pos+npc.escape*dt*2.4,0.24,npc.pos)
		elif npc.get("resist",0)>0:
			npc.resist -= dt
			if npc.pos.distance_squared_to(game.pos)<6.25:
				speed = 0
				dir = npc.pos.direction_to(game.pos)
				action = "attack"
			else: npc.resist = 0.0
		elif npc.fear > 0.61 and npc.fear<0.81:
			action = "cower"
			speed = 0
		elif npc.greeting>0 and npc.fear<=0:
			dir = npc.pos.direction_to(game.pos)
			speed = 0
			action = "wave"
		elif npc.has("chat"):
			speed = 0
			dir = npc.chat
			action = "talk" if fmod(game.clock+dir.x*1.6,5.0)<4.1 else "wave"
		elif npc.has("seat"):
			speed = 0
			dir = Vector2.UP
			action = "sit"
		elif npc.fear<=0 and npc.has("destination") and npc.pos.distance_to(npc.next)<0.25:
			action = "wave" if int(game.clock+sprite.get_instance_id()%9)%12<2 else "talk"
		elif not npc.has("destination") and npc.pause>0 and npc.fear<=0 and speed<0.1:
			dir = npc.look
			action = npc.activity
		if npc.down<=0 and npc.fear<=0 and not npc.has("patrol") and not npc.has("destination") and not npc.has("seat") and not npc.has("ttl") and junctions.crossing_leg(npc.last,npc.next):
			if junctions.wait_to_cross(npc):
				speed = 0
			else:
				npc.crossing = true
				speed = maxf(speed,2.45)
			action = ""
		if sprite.visible: sprite.set_meta("gesture",action)
		var before: Vector2 = npc.pos
		if sprite.visible and speed>0 and npc.fear<=0 and npc.down<=0:
			dir = _pass(game,npc,dir)
		var travel := speed*dt
		if npc.fear<=0: travel = minf(travel,npc.pos.distance_to(npc.next))
		if travel>0: npc.pos = game.island.resolve(before+dir*travel,0.24,before)
		# Rejoin the pavement after dodging a car instead of pushing into a wall.
		if npc.has("route") and npc.fear<=0 and travel>0.001:
			var progress: float = before.distance_to(npc.next)-npc.pos.distance_to(npc.next)
			npc.stalled = npc.get("stalled",0.0)+dt if progress<travel*0.15 else 0.0
			if npc.stalled>0.72:
				npc.stalled = 0.0
				var best := INF
				for i in npc.route.size():
					var point: Vector2 = npc.route[i]
					var d := before.distance_squared_to(point)
					if d<best and point!=npc.next and game.stream._walk_clear(game,before,point):
						best = d
						npc.index = i
				npc.next = npc.route[npc.index]
		if npc.down<=0 and npc.fear<=0 and npc.pos.distance_to(npc.next)<0.18:
			if npc.has("destination"):
				dir = Vector2.DOWN
			elif not npc.has("seat"):
				_arrive(npc)
		if sprite.visible:
			var realized := before.distance_to(npc.pos)/maxf(0.001,dt)
			People.pose(sprite,npc.pos,dir,realized,game.clock,false,npc.down>0)


func open_beaches(game: Node) -> void:
	if allow_diner_stops:
		return
	allow_diner_stops = true
	# Pull the next two drivers out of the loop into the reserved diner bays.
	for car: Car in game.cars:
		if car.pilot != "traffic" or car.health <= 0 or dining.size() >= 2:
			continue
		var x := -14.0 if dining.is_empty() else -10.0
		car.pos = Vector2(x-22,-6)
		car.heading = PI/2
		car.path = rounded(PackedVector2Array([car.pos,Vector2(x,-6),Vector2(x,-20)]),5,false)
		car.cursor = 1
		car.pilot = "diner"
		dining.append(car)
	for i in 12:
		var npc := walkers[i]
		var start := Vector2(-7+i*2,-10)
		var end := Vector2(-7+i*2,-23)
		if i>=5:
			start = Vector2(-60+(i-5)*20,88)
			end = start+Vector2(2,10)
		npc.pos = start
		npc.next = end
		npc.erase("rhythm")
		npc.destination = end
		npc.speed = 2.8

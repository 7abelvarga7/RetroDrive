extends RefCounted
const Car := preload("res://simulation/car.gd")
const People := preload("res://art/people.gd")
const Island := preload("res://world/island.gd")
var allow_diner_stops := false
var fearful := false
var dining: Array[Car] = []
var routes: Array[PackedVector2Array] = []
var sidewalks := {}
var walkers: Array[Dictionary] = []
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
		var sprite: Sprite3D = game.people.civilian(i+1,"visitor" if i<5 else ("beach" if i<12 else "street"))
		game.scene.add_child(sprite)
		var p := a.lerp(b,rng.randf())
		walkers.append({"sprite":sprite,"pos":p,"last":a,"next":b,"fear":0.0,"down":0.0,"speed":rng.randf_range(1.1,2.1)})
		sprite.visible = p.distance_squared_to(game.pos)<1800
		if i in [12,13]:
			var seat := Vector2(-95 if i==12 else 105,25.05)
			walkers.back().pos = seat
			walkers.back().seat = true
			sprite.set_meta("gesture","sit")
			p = seat
		People.pose(sprite,p,b-a,1.0,0.0)

static func steer(car: Car, dt: float, cars: Array[Car], target_speed: float, loop := true) -> void:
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
	var ambient := car.pilot in ["traffic","coast"]
	for other in cars:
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
			var length := car.half_axis+car.radius+other.radius+other.half_axis*absf(f.dot(other.forward()))
			var gap := maxf(0,range_ahead-length-0.86)
			var lead := maxf(0,other.velocity.dot(f))
			target_speed = minf(target_speed,minf(gap*2.1,sqrt(lead*lead+20.0*gap)))
	var delta := wrapf(atan2(dir.x,dir.y)-car.heading,-PI,PI)
	if absf(delta) > 0.19:
		target_speed = minf(target_speed,5.2)
	car.blocked_time = car.blocked_time+dt if ambient and target_speed<0.45 and car.velocity.length()<0.6 else 0.0
	car.stuck = car.stuck+dt if (not ambient or target_speed>0.5) and car.velocity.length()<0.42 else 0.0
	if car.stuck > 3.0 and loop:
		car.cursor = (car.cursor+1)%path.size()
		car.stuck = 0
		car.velocity = -f*2.5
		return
	car.heading += clampf(delta,-dt*1.88,dt*1.88)
	var accel := 14.0 if target_speed < car.velocity.length() else 8.0
	var speed := move_toward(car.velocity.length(),target_speed,accel*dt)
	car.velocity = car.forward()*speed

func update(game: Node,dt: float) -> void:
	for car: Car in game.cars:
		if car.pilot == "ferry":
			if absf(car.pos.x)>245:
				car.heading = -signf(car.pos.x)*PI/2
			car.velocity = car.forward()*6
			if car.pos.distance_squared_to(game.pos)<900 and fmod(game.clock,0.15)<dt:
				game.effects.puff(car.position-car.transform.basis.z*3,Color("d5ffff"),0.46)
		elif car.pilot=="coast":
			steer(car,dt,game.cars,14.0,false)
		elif car.pilot == "diner":
			steer(car,dt,game.cars,6.0,false)
			if car.pos.distance_to(car.path[-1]) < 0.6:
				car.pilot = ""
		elif car.pilot == "traffic":
			if game.sandbox.chaos>0 and absf(car.pos.y)<8:
				car.velocity = car.forward()*17
			elif game.sandbox.red and absf(car.pos.y)<8 and absf(absf(wrapf(car.pos.x,-50,50))-40)<1.5:
				car.velocity = Vector2.ZERO
			else:
				steer(car,dt,game.cars,10.2)
	for npc: Dictionary in walkers:
		var sprite: Sprite3D = npc.sprite
		sprite.visible = npc.pos.distance_squared_to(game.pos) < 1800
		var dir: Vector2 = npc.pos.direction_to(npc.next)
		var speed: float = npc.speed
		npc.down = maxf(0,npc.down-dt)
		npc.fear = maxf(0,npc.fear-dt)
		if sprite.visible and npc.down <= 0:
			for car: Car in game.cars:
				if car.position.y-npc.sprite.position.y > 1.6 or car.velocity.length_squared() < 8:
					continue
				var diff: Vector2 = npc.pos-car.pos
				if diff.length_squared() > 70:
					continue
				var f := car.velocity.normalized()
				if absf(diff.cross(f)) < 1.65 and diff.dot(f) > 0:
					npc.fear = 0.8
					npc.escape = f.orthogonal()*(1 if diff.dot(f.orthogonal()) > 0 else -1)
					if diff.length() < car.half_axis+car.radius+0.2:
						npc.down = 4.5
						if car == game.riding:
							game.hit_pedestrian()
		if fearful and npc.pos.distance_squared_to(game.pos) < 36:
			npc.fear = 1.25
			npc.escape = game.pos.direction_to(npc.pos)
		if npc.fear > 0:
			dir = npc.escape
			speed = 5.4
		var action := ""
		if npc.down>0 or npc.fear>0: npc.erase("seat")
		if npc.down > 0:
			speed = 0
			action = "hit" if npc.down>4.25 else "death"
			if npc.down>4.5: action = "hit"
			if npc.down>4.18 and npc.has("escape"):
				npc.pos = game.island.resolve(npc.pos+npc.escape*dt*2.4,0.24,npc.pos)
		elif npc.fear > 0.61 and npc.fear<0.81:
			action = "cower"
			speed = 0
		elif npc.has("seat"):
			speed = 0
			dir = Vector2.UP
			action = "sit"
		elif npc.fear<=0 and npc.has("destination") and npc.pos.distance_to(npc.next)<0.25:
			action = "wave" if int(game.clock+sprite.get_instance_id()%9)%12<2 else "talk"
		elif npc.fear<=0 and not npc.has("destination") and sprite.has_meta("role"):
			# A short greeting on a sidewalk, never on a crossing.
			var phase := fmod(game.clock+float(sprite.get_meta("variant"))*3.8,34.0)
			if phase<1.6 and absf(npc.pos.y)>9 and absf(wrapf(npc.pos.x,-50,50))<37:
				speed = 0
				action = "wave" if sprite.get_meta("role")=="visitor" else "idle"
		if sprite.visible: sprite.set_meta("gesture",action)
		npc.pos = game.island.resolve(npc.pos+dir*speed*dt,0.24,npc.pos)
		if npc.pos.distance_to(npc.next) < 0.25:
			if npc.has("patrol"):
				var old: Vector2 = npc.last
				npc.last = npc.next
				npc.next = old
			elif npc.has("destination"):
				speed = 0.0
				dir = Vector2.DOWN
			else:
				var choices: Array = sidewalks[npc.next].duplicate()
				if choices.size() > 1:
					choices.erase(npc.last)
				npc.last = npc.next
				npc.next = choices[rng.randi()%choices.size()]
		if sprite.visible:
			People.pose(sprite,npc.pos,dir,speed,game.clock,false,npc.down > 0)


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
		npc.destination = end
		npc.speed = 2.8

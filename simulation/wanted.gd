extends RefCounted
const Car := preload("res://simulation/car.gd")
const People := preload("res://art/people.gd")
const Island := preload("res://world/island.gd")
const LEVELS := [1,20,48,87,141,206]
var lost_lock := false
var points := 0.0
var stars: int:
	get:
		var value := 0
		for threshold: int in LEVELS:
			if points >= threshold:
				value += 1
		return value
var quiet := 0.0
var arrest := 0.0
var dispatch := 0.0
var units: Array[Dictionary] = []
var streets := AStar2D.new()

func _init() -> void:
	for i in 4:
		for j in 3:
			var id := i*3+j
			streets.add_point(id,Vector2(Island.CROSS[i],(j-1)*60))
			if i > 0:
				streets.connect_points(id,id-3)
			if j > 0:
				streets.connect_points(id,id-1)

func report(amount: float) -> void:
	points = minf(256,points+amount)
	quiet = 12.0

func raise_stars(count: int) -> void:
	var target := clampi(stars+count,1,6)
	report(maxf(0,LEVELS[target-1]-points))

func clear(game: Node) -> void:
	for unit: Dictionary in units:
		_retire(game,unit)
	units.clear()
	points = 0
	lost_lock = false
	quiet = 0
	arrest = 0
	dispatch = 0

func _retire(game: Node,unit: Dictionary) -> void:
	unit.actor.queue_free()
	if unit.car != game.riding:
		game.cars.erase(unit.car)
		unit.car.queue_free()

func _spawn(game: Node) -> void:
	var road := Vector2(clampf(game.pos.x,-149,149),clampf(roundf(game.pos.y/60)*60,-60,60))
	var offset := (1.0 if units.size()%2 else -1.0)*32.0
	road.x += offset if absf(road.x+offset) < 152 else -offset
	if absf(game.pos.x)>277 or absf(game.pos.y)>170:
		road = game.stream.regions.navigator.nearest(game.pos+Vector2(offset,0))
		if road.distance_to(game.pos)<21:
			road = game.stream.regions.navigator.nearest(game.pos+Vector2(0,offset))
		if road.distance_to(game.pos)>102 or not Island.land(road): return

	var flank := units.size()%3
	var kind := "swat" if stars >= 4 else "cruiser"
	if stars>=2 and flank==1: kind = "interceptor"
	if stars>=3 and flank==2: kind = "patrol4"
	var car: Car = game.spawn(kind,road,0,0)
	car.pilot = "patrol"
	var actor: Sprite3D = game.people.civilian(99,"police")
	game.scene.add_child(actor)
	actor.visible = false
	units.append({"car":car,"flank":flank,"actor":actor,"pos":road,"out":false,"delay":1.05,"hp":4 if stars>=4 else 2,"route":0.0,"goal":road})
	game.audio.play("siren",-13)

func update(game: Node,dt: float) -> void:
	lost_lock = stars > 0 and game.story != null and game.story.off_spline_zone(game.pos)
	if game.sandbox.stun>0: return
	if lost_lock:
		arrest = 0
		for u in units:
			u.car.velocity = u.car.velocity.move_toward(Vector2.ZERO,dt*16)
			u.route = 0
		if stars < 6:
			points = maxf(0,points-dt*6)
			if stars == 0:
				clear(game)
		return
	if stars == 0 and units.is_empty():
		return
	var close := false
	dispatch -= dt
	quiet -= dt
	var airborne: bool = game.riding != null and game.riding.altitude > 1.6
	for i in range(units.size()-1,-1,-1):
		var u := units[i]
		var car: Car = u.car
		if u.get("rope",0)>0:
			u.rope -= dt*6
			People.pose(u.actor,u.pos,Vector2.DOWN,0,game.clock)
			u.actor.position.y += u.rope
			continue
		var d: float = u.pos.distance_to(game.pos)
		if car.wreck or car == game.riding or u.hp <= 0 or d > 115 or stars == 0:
			_retire(game,u)
			units.remove_at(i)
			continue
		close = close or (d < 22 and not airborne)
		if not u.out:
			u.pos = car.pos
			if d < (12 if stars > 2 else 8) and not airborne and (not game.riding or game.riding.velocity.length() < 5):
				u.out = true
				u.actor.visible = true
				car.pilot = ""
				u.pos += car.forward().orthogonal()*1.65
			else:
				_pursue(game,car,u,dt)
			continue
		if d > 24:
			u.out = false
			u.actor.visible = false
			car.pilot = "patrol"
			continue
		var dir: Vector2 = u.pos.direction_to(game.pos)
		u.facing = dir
		var shoot: bool = stars >= 3 and d < 13 and not airborne and game.clear_path(u.pos,game.pos)
		var speed := 0.0 if shoot else 4.2+stars*0.37
		u.pos = game.island.resolve(u.pos+dir*speed*dt,0.32,u.pos)
		u.actor.set_meta("gesture","attack" if not shoot and d<1.45 and not game.riding else "")
		People.pose(u.actor,u.pos,dir,speed,game.clock,shoot)
		u.delay -= dt
		if shoot and u.delay <= 0:
			u.delay = 1.45-stars*0.085
			game.combat.trail(game,u.pos,game.pos)
			if game.riding:
				game.riding.damage(3 if game.riding.mods.has("ARMORED GLASS") else 8)
			else:
				game.hurt(6+stars)
		if d < 1.75 and not airborne:
			if game.riding and game.riding.velocity.length() > 4:
				u.hp = 0
				report(35)
			elif stars < 3 or (game.health<35 and not game.riding):
				arrest += dt*2.2
				if arrest > 1.0:
					game.end_run("BOOKED")
	arrest = maxf(arrest-dt*0.7,0)
	if quiet < 0 and not close and stars < 6:
		points = maxf(0,points-dt*3.0)
	if stars == 0:
		clear(game)
	elif units.size() < stars and dispatch <= 0:
		dispatch = 0.9 if stars == 6 else 3.4
		_spawn(game)

func _pursue(game: Node,car: Car,u: Dictionary,dt: float) -> void:
	u.route -= dt
	if u.route <= 0:
		u.route = 0.35
		u.goal = game.pos
		if stars>=2 and game.riding and u.flank!=0 and car.pos.distance_to(game.pos)<40:
			var f: Vector2 = game.riding.forward()
			var aim: Vector2 = game.pos+game.riding.velocity.limit_length(14)*0.72
			aim += f.orthogonal()*(2.1 if u.flank==1 else -2.1)
			if Island.land(aim) and game.clear_path(car.pos,aim): u.goal = aim
		if absf(game.pos.x)>277 or absf(game.pos.y)>170:
			if car.pos.distance_to(game.pos)>20:
				var road: PackedVector2Array = game.stream.regions.navigator.route(car.pos,game.pos)
				for p: Vector2 in road:
					if p.distance_to(car.pos)>9:
						u.goal = p
						break
		elif not game.clear_path(car.pos,game.pos):
			var route := streets.get_point_path(streets.get_closest_point(car.pos),streets.get_closest_point(game.pos))
			for point: Vector2 in route:
				if point.distance_to(car.pos) > 5:
					u.goal = point
					break
	var dir: Vector2 = car.pos.direction_to(u.goal)
	car.heading = rotate_toward(car.heading,atan2(dir.x,dir.y),dt*2.85)
	var speed := minf(12+stars*2.35,3+car.pos.distance_to(game.pos)*1.4)
	car.velocity = car.velocity.move_toward(car.forward()*speed,dt*16)

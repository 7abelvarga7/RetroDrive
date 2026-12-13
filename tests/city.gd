extends RefCounted

const Game := preload("res://main.gd")

func verify(game: Game,check: Callable) -> void:
	for sound: String in ["scrape","glass"]:
		var stream := game.audio.synth(sound)
		check.call(stream.get_length()>0.2 and stream.get_length()<0.5 and stream.loop_mode==AudioStreamWAV.LOOP_DISABLED,"bounded impact "+sound)
	var signals := game.traffic.junctions
	var safe := signals.centers.size()==27
	for t in range(380):
		var phase := t*0.1
		var east := signals.aspect(phase,true)
		var north := signals.aspect(phase,false)
		if east>0 and north>0: safe = false
		if phase>=26 and (east or north): safe = false
	check.call(safe and signals.aspect(10,true)==1 and signals.aspect(14,false)==2,"signal clearance and pedestrian phase")
	var crossing := {"pos":Vector2.ZERO,"last":Vector2.ZERO,"next":Vector2(0,19)}
	signals.tick(2)
	check.call(signals.wait_to_cross(crossing),"pedestrians hold at the kerb")
	signals.tick(28)
	check.call(not signals.wait_to_cross(crossing),"crossing release")
	var buses := 0
	for actor: Game.Car in game.cars:
		if actor.pilot!="line": continue
		buses += 1
		check.call(actor.kind=="metro" and actor.stop_list.size()==3 and actor.collider!=null,"service bus")
		var trip := Game.Car.new()
		trip.setup(game.fleet,"metro",actor.pos,actor.heading,actor.tint)
		trip.path = actor.path
		trip.cursor = actor.cursor
		trip.pilot = actor.pilot
		trip.stop_list = actor.stop_list.duplicate()
		var alone: Array[Game.Car] = [trip]
		var stops := {}
		var waited := false
		for frame in 3600:
			var dt := 0.05
			signals.tick(frame*dt)
			var v := signals.cap(trip,signals.bus_speed(trip,dt))
			game.traffic.steer(trip,dt,alone,v)
			trip.tick(dt)
			if trip.door_open and trip.velocity.is_zero_approx():
				stops[trip.stop_index] = trip.pos.distance_to(trip.stop_list[trip.stop_index-1])<1.4
			if trip.velocity.is_zero_approx() and not trip.door_open and v==0: waited = true
		check.call(stops.size()==3 and not stops.values().has(false) and waited,"three real dwells and red-light stop on each loop")
		trip.mesh = null
		trip.free()
	check.call(buses==2,"two bus loops")
	signals.tick(game.clock)
	var map := game.hud.map
	var gps := game.life.gps
	map.resize_map(true)
	map.atlas = false
	for name: String in signals.STOPS:
		var p: Vector2 = signals.STOPS[name]
		map.navigate(map.local(p)+Vector2.ONE,MOUSE_BUTTON_LEFT)
		check.call(game.life.gps==p and game.island.resolve(p,0.38,Vector2.INF)==p,"clear local bus stop "+name)
	map.resize_map(false)
	game.life.gps = gps
	for p: Vector2 in game.Terrain.PROMENADES:
		check.call(is_equal_approx(game.Terrain.floor_level(p),0.96) and game.Terrain.promenade(p+Vector2(13,0))<0.6,"walkable promenade and ramps")
	var summit := 0.0
	var error := 0.0
	for path: PackedVector2Array in game.Terrain.routes:
		for p in path:
			if p.y> -1440 or p.x<120 or p.x>423: continue
			var h := game.Terrain.floor_level(p)
			summit = maxf(summit,h)
			error = maxf(error,absf(h-game.Terrain.deck(p)))
	check.call(summit>19 and error<0.02,"Pinecrest drive height matches deck")
	var designs := {}
	for kind: String in ["royal","coconut","banyan","jacaranda","citrus","hedge","palmetto","dune"]:
		var im := game.island.vegetation.sprite(kind)
		designs[hash(im.get_data())] = true
	check.call(designs.size()==8,"distinct vegetation designs")
	# Covers the camera-facing central crown used in the rendered test.
	var canopy := game.island.vegetation.sprite("banyan")
	var opaque := true
	for x in range(34,63):
		for y in range(24,49):
			if canopy.get_pixel(x,y).a!=1: opaque = false
	check.call(opaque,"solid banyan leaf mask")
	var sprite := game.traffic.acquire(game,85,"visitor")
	sprite.set_meta("gesture","death")
	game.traffic.recycle(sprite)
	var next := game.traffic.acquire(game,85,"visitor")
	check.call(sprite==next and next.visible and next.get_meta("gesture")=="","clean actor reuse")
	game.traffic.recycle(next)
	var vehicle: Node = game.stream._vehicle(game,"surf",Vector2(20,-6),0,1)
	vehicle.velocity = Vector2.RIGHT*8
	game.stream._release(game,vehicle)
	var reused: Node = game.stream._vehicle(game,"parcel",Vector2(-20,-6),0,1)
	check.call(reused==vehicle and reused.velocity.is_zero_approx() and reused.kind=="parcel" and reused.collider.collision_layer==1,"streaming car reuse")
	game.stream._release(game,reused)

func impact(game: Game,check: Callable) -> void:
	# A sideways slide used to thread a pole through the gaps in a long chassis.
	var coach := Game.Car.new()
	coach.setup(game.fleet,"metro",Vector2(-23,-6),0,1)
	var stem := Rect2(coach.pos+Vector2(0.92,1.55),Vector2(0.14,0.14))
	game.island.add_wall(stem)
	check.call(game._resolve_chassis(coach,coach.pos-Vector2(0.7,0)).x<coach.pos.x-0.2,"bus side contacts a narrow post")
	game.island.remove_wall(stem)
	coach.mesh = null
	coach.free()
	var lots := game.stream.landmarks
	check.call(lots.fragile.size()>45,"street props in physical grid")
	var item: Dictionary = lots.fragile.front()
	var probe := Game.Car.new()
	probe.setup(game.fleet,"ion",item.center,0,0)
	game.pos = item.center
	probe.pos = game.pos-Vector2.DOWN*probe.half_axis
	probe.sync()
	probe.velocity = Vector2.DOWN*11
	lots.strike(game,probe,probe.pos-Vector2.DOWN*0.17)
	check.call(not item.node.visible and item.body.collision_layer==0 and not game.island.solids.has(item.walls[0]),"prop removed from both collision systems")
	game.effects.update(4)
	var old: MeshInstance3D = game.effects.pool.back()
	game.effects.puff(Vector3.ZERO,Color.WHITE,1)
	check.call(game.effects.live.back().node==old and old.visible,"debris recycled")
	game.traffic.eject(game,probe)
	var witness: Dictionary = game.traffic.walkers.back()
	check.call(witness.has("ttl") and witness.fear>0 and witness.pos!=probe.pos,"ejected driver flees")
	probe.mesh = null
	probe.free()

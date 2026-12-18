extends SceneTree
# Longer deterministic survey. Run separately from the short boot suite.
const Game := preload("res://main.gd")
const Route := preload("res://racing/courses.gd")
const DT := 1.0/60
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,reason: String) -> void:
	if not ok:
		push_error(reason)
		failures += 1

func survey(g: Game) -> void:
	var land := Game.Terrain.frontier
	var steepest := 0.0
	var count := 0
	var blocked := 0
	for i in land.HUB.size():
		var marker: Vector2 = land.HUB[i]
		g.pos = marker
		g.stream.focus(marker,true)
		g.stream.update(g,0.0)
		var venue: Node3D = g.island.motorpark
		check(venue!=null and i==g.stream.venue_id,Route.NAMES[i])
		if not venue: continue
		var route: Route = venue.route
		for j in range(0,int(route.total),3):
			if venue.blocks(land.gate(i)+route.at(j),1.25): blocked += 1
		for point in land.roads[-10+i]:
			if g.island.resolve(point,1.15,Vector2.INF)!=point: blocked += 1
	for path in land.roads:
		var y := Game.Terrain.floor_level(path[0])
		for j in range(1,path.size()):
			var p := path[j]
			var next := Game.Terrain.floor_level(p)
			steepest = maxf(steepest,absf(next-y)/path[j-1].distance_to(p))
			y = next
			if Game.Terrain.sample(p)>y+0.02 or g.island.resolve(p,1.12,Vector2.INF)!=p:
				blocked += 1
			count += 1
	print("Highlands road samples ",count," maximum grade ",snappedf(steepest*100,0.1),"% blocked ",blocked)
	check(steepest<0.13 and blocked==0,"Highland route clearance")

func time_trials(g: Game) -> void:
	var r := g.race
	r.open(g)
	r.amount = 5
	r.laps = 1
	var completed := 0
	var count := Route.NAMES.size()+Route.CITIES.size()
	for id in count:
		r.choice = id
		r._preview()
		if id>=Route.NAMES.size():
			var n := Route.cols(id-Route.NAMES.size())
			r.nodes = PackedInt32Array([0,1,2,2+n,2+2*n,1+2*n,2*n,n])
			check(r.route.streets(id-Route.NAMES.size(),r.nodes),"test loop")
		r.start(g)
		var first := PackedFloat32Array()
		for level in r.Pilot.LEVELS:
			r.level = level
			r._grid(g)
			r.state = r.RUN
			var finished := 0
			var best := INF
			# Leave the player's car parked at the start to exercise passing.
			for i in maxi(14500,ceili(r.route.total/(9*DT))):
				for row in r.racers:
					if not row.id or row.finish>0: continue
					r._rival(row,DT)
					if row.s>=r.route.total:
						row.finish = (i+1)*DT
						finished += 1
						best = minf(best,row.finish)
				if finished==5: break
			completed += finished
			first.append(snappedf(best,0.01))
			check(finished==5,"unfinished rivals on course %d tier %d"%[id,level])
		for k in range(1,first.size()):
			check(first[k]<first[k-1],"tier order on course %d at level %d"%[id,k+1])
		print(Route.NAMES[id] if id<Route.NAMES.size() else Route.CITIES[id-Route.NAMES.size()]," first lap seconds ",first)
		r.leave(g)
	print("Rivals finished ",completed," / ",count*5*r.Pilot.LEVELS)

func run() -> void:
	var game: Game = preload("res://main.tscn").instantiate()
	game.testing = true
	game.family = true
	root.add_child(game)
	game.set_physics_process(false)
	survey(game)
	time_trials(game)
	game.free()
	quit(1 if failures else 0)

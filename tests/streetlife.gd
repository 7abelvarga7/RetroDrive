extends RefCounted
const Game := preload("res://main.gd")
const Facade := preload("res://world/frontage.gd")
const Geometry := preload("res://art/geometry.gd")
const Foliage := preload("res://art/foliage.gd")

func verify(g: Game,check: Callable) -> void:
	_cast(g,check)
	_traffic(g,check)
	_streets(g,check)
	_buildings(g,check)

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
	check.call(changed.body_name==partner.body_name and changed.playing=="run" and changed.worn.hair.name=="woman_hair_bob","hero switch and barber")
	g.People.pose(extra,g.pos,Vector2.UP,0,1.1,false,true)
	check.call(changed.playing=="death","knockdown pose")
	extra.free()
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

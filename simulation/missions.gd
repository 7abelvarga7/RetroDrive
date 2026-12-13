extends RefCounted
const Language := preload("res://ui/language.gd")
const Car := preload("res://simulation/car.gd")
const Island := preload("res://world/island.gd")
const Traffic := preload("res://simulation/traffic.gd")
const People := preload("res://art/people.gd")
const Geometry := preload("res://art/geometry.gd")
enum Stage {BRIAN, DALE, CHASE, CARGO, PIER, DROP, DONE}
const GRAVITY := 12.0
const TARGET_RADIUS := 7.0
var stage := Stage.BRIAN
var cash := 500.0
var lines: Array = []
var speaker := ""
var message := ""
var rams := 0
var deliveries := 0
var alert := ""
var alert_args: Array = []
var notice := 0.0
var last_hit := -1.0
var wait := 0.0
var van: Car
var plane: Car
var brian: Sprite3D
var dale: Sprite3D
var jason: Sprite3D
var cargo: MeshInstance3D
var target: MeshInstance3D
var parcels: Array[Dictionary] = []
var stalled := 0.0

func setup(game: Node) -> void:
	brian = game.people.cast_member(24)
	dale = game.people.cast_member(7)
	jason = game.people.cast_member(12)
	for actor in [brian,dale,jason]:
		game.scene.add_child(actor)
	People.pose(brian,Island.BRIAN,Vector2.DOWN,0,0)
	People.pose(dale,Island.DALE-Vector2(2,0),Vector2.LEFT,0,0)
	People.pose(jason,Island.PARK+Vector2(2,0),Vector2.DOWN,0,0)
	prepare_cargo(game)
	van = game.spawn("icecream",Island.DALE,PI,0)
	target = MeshInstance3D.new()
	var mark := Geometry.new()
	for angle in [0,PI/2]:
		mark.box(Vector3(0,0.065,0),Vector3(1.5,0.08,12),Color("f43b49"),Basis(Vector3.UP,angle))
	target.position = game.ground(Island.BEACH)
	target.mesh = mark.build(game.fleet.material)
	game.scene.add_child(target)

func prepare_cargo(game: Node) -> void:
	for car: Car in game.cars:
		if car.kind == "seaplane":
			plane = car
	cargo = MeshInstance3D.new()
	var parcel := Geometry.new()
	parcel.box(Vector3(0,0.5,0),Vector3(1.2,1,1),Color("c58047"))
	parcel.box(Vector3(0,0.5,0),Vector3(0.23,1.04,1.04),Color("ffe2a1"))
	parcel.box(Vector3(0,0.5,0),Vector3(1.24,1.04,0.23),Color("ffe2a1"))
	cargo.mesh = parcel.build(game.fleet.material)
	cargo.position = game.ground(Island.PARK)
	game.scene.add_child(cargo)

func waypoint() -> Vector2:
	match stage:
		Stage.BRIAN: return Island.BRIAN
		Stage.DALE,Stage.CHASE: return van.pos
		Stage.CARGO: return Island.PARK
		Stage.PIER: return plane.pos
		Stage.DROP: return Island.BEACH
	return Vector2.INF

func objective() -> String:
	match stage:
		Stage.BRIAN: return "PAST DUE  /  MEET BRIAN AT DOT'S DINER"
		Stage.DALE: return "CONFRONT DALE BY THE ICE CREAM VAN"
		Stage.CHASE: return Language.get_text("RAM DALE'S VAN  %d/4") % rams
		Stage.CARGO: return "SPECIAL DELIVERY  /  TRAILER PARK PICKUP"
		Stage.PIER: return "BOARD THE SEAPLANE AT THE NORTH PIER"
		Stage.DROP: return Language.get_text("DROP CARGO ON THE BEACH X  %d/2") % deliveries
	return "KEY LENTO  /  FREE ROAM"

func near(game: Node) -> bool:
	return stage in [Stage.BRIAN,Stage.DALE,Stage.CARGO] and game.pos.distance_to(waypoint()) < 5.4

func say(game: Node,dialogue: Array) -> void:
	lines = dialogue.duplicate()
	advance(game)

func advance(game: Node) -> void:
	if lines.is_empty():
		message = ""
		speaker = ""
		return
	var line: Array = lines.pop_front()
	speaker = line[0]
	message = line[1]
	game.audio.play("ring",-17)
	game.audio.motor(false,0)

func interact(game: Node) -> bool:
	if message != "":
		advance(game)
		return true
	if not near(game):
		return false
	match stage:
		Stage.BRIAN:
			stage = Stage.DALE
			say(game,[["BRIAN","Dale's three months late on rent. Heard his jingle over by the gas station."],
				["JASON","The ice cream guy? I'll bring back the cash before your coffee gets cold."]])
		Stage.DALE:
			stage = Stage.CHASE
			dale.visible = false
			van.pilot = "dale"
			van.path = game.traffic.routes[3]
			van.cursor = 9
			last_hit = -1.0
			say(game,[["JASON","Dale! Brian wants his rent."],["BRIAN","He's making a run for it! Get alongside and bump the van four times."]])
		Stage.CARGO:
			stage = Stage.PIER
			cargo.visible = false
			say(game,[["JASON","Two crates of party supplies. The beach road's packed."],
				["BRIAN","Take my floatplane from the north pier. Drop both crates on the red X."]])
	return true

func impact(game: Node,a: Car,b: Car,speed: float) -> void:
	if stage != Stage.CHASE or game.clock-last_hit < 0.65 or speed < 3.5:
		return
	if not ((a == van and b == game.riding) or (b == van and a == game.riding)):
		return
	last_hit = game.clock
	rams += 1
	game.audio.play("ring")
	if rams >= 4:
		cash += 500
		stage = Stage.CARGO
		van.pilot = ""
		say(game,[["BRIAN","Cash in the glove box! Here's your $500 cut."],["BRIAN","One more job. Your cargo is waiting at the trailer park."]])

func notify(game: Node,text: String,args: Array = []) -> void:
	notice = 2.4
	alert = text
	alert_args = args
	game.audio.play("ring")

static func landing(at: Vector2,v: Vector2,height: float) -> Vector2:
	return at+v*sqrt(2*height/GRAVITY)

func drop(game: Node) -> void:
	if stage != Stage.DROP or game.riding != plane or wait > 0:
		return
	if plane.altitude < 2.0:
		notify(game,"GAIN ALTITUDE WITH SHIFT")
		return
	var parcel := MeshInstance3D.new()
	parcel.mesh = cargo.mesh
	parcel.position = game.ground(plane.pos)+Vector3.UP*plane.altitude
	game.scene.add_child(parcel)
	parcels.append({"node":parcel,"start":plane.pos,"v":plane.velocity,"height":plane.altitude,"t":0.0})
	wait = 0.22
	game.audio.play("pop",-14)

func update(game: Node,dt: float) -> void:
	wait = maxf(0,wait-dt)
	notice = maxf(0,notice-dt)
	if plane.wreck and game.riding != plane and stage != Stage.DONE:
		game.cars.erase(plane)
		plane.queue_free()
		plane = game.spawn("seaplane",Island.PLANE,0)
	if stage in [Stage.BRIAN,Stage.DALE] and van.wreck:
		game.cars.erase(van)
		van.queue_free()
		van = game.spawn("icecream",Island.DALE,PI,0)
	if stage == Stage.CHASE:
		if van.wreck:
			retry(game)
			return
		if van.cursor == 9 and van.pos.y > -5 and van.pos.x < 90:
			van.heading = rotate_toward(van.heading,PI,dt*2)
			van.velocity = van.velocity.move_toward(Vector2.UP*9,dt*12)
		else:
			Traffic.steer(van,dt,game.cars,11.8)
		if van.velocity.length() < 1.5:
			stalled += dt
			if stalled > 4.5:
				van.velocity = van.forward()*-5
				van.cursor = (van.cursor+1)%van.path.size()
				stalled = 0
		else:
			stalled = 0
	if stage == Stage.PIER and game.riding == plane:
		stage = Stage.DROP
		notify(game,"W TO ACCELERATE  /  SHIFT TO CLIMB")
	if stage == Stage.DROP and game.riding != plane:
		stage = Stage.PIER
	update_parcels(game,dt)

func update_parcels(game: Node,dt: float) -> void:
	for i in range(parcels.size()-1,-1,-1):
		var p := parcels[i]
		p.t += dt
		var duration := sqrt(2.0*float(p.height)/GRAVITY)
		var elapsed := minf(p.t,duration)
		var at: Vector2 = p.start+p.v*elapsed
		p.node.position = game.ground(at)+Vector3.UP*(p.height-0.5*GRAVITY*elapsed*elapsed)
		p.node.rotation.y += dt*3
		if elapsed >= duration:
			parcels.remove_at(i)
			p.node.queue_free()
			on_landing(game,at)

func on_landing(game: Node,at: Vector2) -> void:
	if stage == Stage.DONE:
		return
	if at.distance_to(Island.BEACH) <= TARGET_RADIUS:
		deliveries += 1
		notify(game,"RIGHT ON TARGET!")
		if deliveries >= 2:
			cash += 1000
			stage = Stage.DONE
			say(game,[["JASON","Both crates landed. The party's on!"],["BRIAN","That was worth $1000. Keep the keys and enjoy the island."]])
	else:
		notify(game,"MISSED! CIRCLE BACK AND TRY AGAIN")

func retry(game: Node) -> void:
	if stage in [Stage.DALE,Stage.CHASE]:
		game.cars.erase(van)
		van.queue_free()
		van = game.spawn("icecream",Island.DALE,PI,0)
		dale.visible = true
		stage = Stage.DALE
		rams = 0
	if stage in [Stage.PIER,Stage.DROP]:
		for p in parcels:
			p.node.queue_free()
		parcels.clear()
		plane.pos = Island.PLANE
		plane.altitude = 0
		plane.heading = 0
		plane.velocity = Vector2.ZERO
		plane.sync()
		stage = Stage.PIER
	message = ""
	lines.clear()

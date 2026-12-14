extends "res://simulation/missions.gd"

const Props := preload("res://src/missions/weight_of_no_chains/props.gd")
const Combat := preload("res://simulation/combat.gd")
const TITLE := "THE WEIGHT OF NO CHAINS"
const START := Vector2(-103,74)
const PIER_VAN := Vector2(-4,-101)
const HAUL := Vector2(-63,91)
const GRID := Vector2(-122,-4)
const FINALE := Vector2(64,89)
const ALL_GATES := 15
enum Beat {LEDGER, FOLLOW, LEDGER_CHOICE, SMASH, DECOY, IMPOUND, DEACON, FLIGHT,
	HAULER, SMASH_GATES, PICKUP, RACE, RECKONING, FINAL_CHOICE, CROWN, HANDOFF,
	BURN, DAWN, RECEIPT, CHANGE, FREE}

var script_lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://src/missions/weight_of_no_chains/story.json"))
var beat := Beat.LEDGER
var ledger := ""
var ending := ""
var profile_writer: Callable
var save_path := "user://weight_of_no_chains.json"
var broken := 0
var supplied := 0
var disabled := false
var alarm := false
var loiter := 0.0
var warned := false
var jingle := 0.0
var last_pos := Vector2.ZERO
var progress := 0.0
var hud_opacity := 1.0
var patrol_delay := 0.0
var roadblock: Car
var pickup: Car
var junk: Car
var hauler: Car
var vic: Car
var props: Props
var cast := {}
var paintwork: MeshInstance3D
var pending_dawn := false
var beat_cops: Array[Sprite3D] = []
var garage_open: bool:
	get: return ledger == "fudge" and beat >= Beat.IMPOUND
var choosing: bool:
	get: return beat in [Beat.LEDGER_CHOICE,Beat.FINAL_CHOICE] and message.is_empty()
var peaceful: bool:
	get: return beat in [Beat.DAWN,Beat.RECEIPT,Beat.CHANGE]

func setup(game: Node) -> void:
	prepare_cargo(game)
	props = Props.new()
	cargo.visible = false
	game.scene.add_child(props)
	props.setup(game.street_material)
	game.island.solid(-75,39,9,5)
	for id in [24,7,16,12,30,99]:
		var sprite: Sprite3D = game.people.cast_member(id)
		game.scene.add_child(sprite)
		cast[id] = sprite
	brian = cast[24]
	dale = cast[7]
	_actor(24,Props.BOOTH)
	_actor(7,PIER_VAN+Vector2(-2,0))
	_actor(16,Props.GARAGE)
	_actor(12,Props.BARGE)
	_actor(30,Vector2(121,-26))
	_actor(99,Vector2(5,25))
	for i in 2:
		var officer: Sprite3D = game.people.cast_member(99)
		game.scene.add_child(officer)
		officer.visible = false
		beat_cops.append(officer)
	pickup = game.spawn("pickup",Vector2(-100,74),PI,2)
	van = game.spawn("icecream",Vector2(-91,14),PI,0)
	junk = game.spawn("sedan",Vector2(0,-120),PI,7)
	hauler = game.spawn("tow",HAUL,PI/2,2)
	vic = game.spawn("supercar",Vector2(128,-23),PI/2,7)
	restore(game)

func _actor(id: int,p: Vector2) -> void:
	cast[id].visible = true
	People.pose(cast[id],p,Vector2.DOWN,0,0)

func save() -> void:
	if save_path.is_empty():
		return
	var data := {"v":1,"beat":Beat.keys()[beat],"ledger":ledger,"ending":ending,
		"cash":cash,"gates":broken,"drops":supplied,"disabled":disabled,"alarm":alarm}
	if profile_writer.is_valid():
		if not profile_writer.call(data):
			notice = 4
			alert = "CHECKPOINT WRITE FAILED"
			alert_args = []
		return
	var temp := save_path+".tmp"
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))
		file.close()
		if DirAccess.rename_absolute(temp,save_path) == OK:
			return
	notice = 4
	alert = "CHECKPOINT WRITE FAILED"
	alert_args = []

func restore(game: Node) -> void:
	if not save_path.is_empty() and FileAccess.file_exists(save_path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
		if data is Dictionary and data.get("v") == 1 and Beat.has(data.get("beat","")):
			beat = Beat[data.beat]
			cash = clampf(float(data.get("cash",500)),0,999999999)
			ledger = str(data.get("ledger",""))
			ending = str(data.get("ending",""))
			broken = int(data.get("gates",0)) & ALL_GATES
			supplied = int(data.get("drops",0)) & 7
			disabled = data.get("disabled",false)
			alarm = data.get("alarm",false)
	retry(game)

func _go(next: Beat) -> void:
	beat = next
	stalled = 0
	progress = 0
	save()

func _talk(game: Node,key: String) -> void:
	say(game,script_lines[key])

func _reset_car(car: Car,p: Vector2,angle: float,tint: int) -> void:
	car.material_override = null
	car.health = 100
	car.fuse = -1
	car.wreck = false
	car.lost = 0
	car.pilot = ""
	car.altitude = 0
	car.velocity = Vector2.ZERO
	car.spring = 0
	car.bounce = 0
	car.pitch = 0
	car.tilt = 0
	car.cooldown = 0
	car.setup(car.fleet,car.kind,p,angle,tint)

func _spawn_at(game: Node,p: Vector2) -> void:
	if game.riding:
		game.leave()
	game.pos = p
	game.focus = game.ground(p)
	game.player.visible = true
	People.pose(game.player,p,Vector2.DOWN,0,0)
	game.follow(0)

func _seat(game: Node,car: Car) -> void:
	game.riding = car
	game.player.visible = false
	car.pilot = "player"
	game.pos = car.pos
	game.focus = game.ground(car.pos)
	game.follow(0)

func _lighting(game: Node,time: float) -> void:
	game.daylight.seconds = time
	game.daylight.refresh = 0
	game.daylight.update(game,0)

func _refresh(game: Node) -> void:
	for i in Props.GATES.size():
		props.gates[i].visible = (broken & (1<<i)) == 0
	for i in 3:
		props.pads[i].visible = beat == Beat.FLIGHT and (supplied & (1<<i)) == 0
	for boat in props.boats:
		boat.visible = beat == Beat.FLIGHT
	props.drone.visible = beat in [Beat.FOLLOW,Beat.LEDGER_CHOICE,Beat.DECOY,Beat.SMASH]
	props.key.visible = beat == Beat.IMPOUND
	props.eye.visible = not disabled and beat <= Beat.IMPOUND
	props.expired.visible = beat == Beat.RACE
	props.fire.visible = ending == "anchor" and beat >= Beat.DAWN and beat < Beat.CHANGE
	props.counter.visible = beat in [Beat.CHANGE,Beat.FREE]
	game.traffic.fearful = ending == "crown"
	if broken == ALL_GATES:
		game.traffic.open_beaches(game)
	stage = Stage.DROP if beat == Beat.FLIGHT else Stage.DONE

func retry(game: Node) -> void:
	pending_dawn = false
	message = ""
	lines.clear()
	notice = 0
	wait = 0
	stalled = 0
	progress = 0
	loiter = 0
	hud_opacity = 1
	for parcel in parcels:
		parcel.node.queue_free()
	parcels.clear()
	_clear_block(game)
	if beat == Beat.FOLLOW:
		beat = Beat.LEDGER
	if beat == Beat.RACE:
		beat = Beat.PICKUP
	if beat == Beat.SMASH_GATES:
		beat = Beat.HAULER
	if beat == Beat.RECEIPT:
		beat = Beat.DAWN
	var start := START
	_reset_car(pickup,Vector2(-100,74),PI,2)
	_reset_car(plane,Island.PLANE,0,0)
	match beat:
		Beat.LEDGER:
			_reset_car(van,Vector2(-91,14),PI,0)
		Beat.LEDGER_CHOICE,Beat.SMASH,Beat.DECOY:
			start = Vector2(3,-99)
			_reset_car(pickup,Vector2(0,-99),PI,2)
			_reset_car(van,PIER_VAN,PI,0)
			_reset_car(junk,Vector2(0,-120),PI,7)
		Beat.IMPOUND:
			start = Vector2(21,44)
			if alarm:
				game.wanted.raise_stars(5)
		Beat.DEACON,Beat.FLIGHT:
			start = Vector2(0,-110)
			_lighting(game,875)
		Beat.HAULER:
			start = HAUL+Vector2(0,-2)
			_reset_car(hauler,HAUL,PI/2,2)
		Beat.PICKUP:
			_grid(game)
			start = GRID+Vector2(0,-2)
		Beat.RECKONING,Beat.FINAL_CHOICE,Beat.HANDOFF:
			_crash_scene(game)
			start = Vector2(48,-104)
		Beat.CROWN:
			start = Props.BOOTH
			_alone(game)
		Beat.BURN:
			start = Props.BARREL+Vector2(2,0)
			_lighting(game,1100)
		Beat.DAWN:
			_start_dawn(game)
		Beat.CHANGE:
			_stinger(game)
			start = Props.DINER+Vector2(0,2)
		Beat.FREE:
			start = Props.DINER+Vector2(0,2) if ending=="anchor" else Props.BOOTH
			if ending == "anchor":
				_reset_car(pickup,Vector2(-4,-15),PI/2,10)
				_repaint()
	if beat != Beat.DAWN:
		_spawn_at(game,start)
	_refresh(game)

func waypoint() -> Vector2:
	match beat:
		Beat.LEDGER: return Props.BOOTH
		Beat.FOLLOW: return van.pos
		Beat.SMASH: return van.pos
		Beat.DECOY: return junk.pos
		Beat.IMPOUND: return Props.KEY if disabled or alarm else Props.SENSOR
		Beat.DEACON: return Props.BARGE
		Beat.FLIGHT:
			if plane.pilot != "player": return plane.pos
			return closest_drop(plane.pos)
		Beat.HAULER: return hauler.pos
		Beat.SMASH_GATES:
			var next := Vector2.INF
			for i in Props.GATES.size():
				if broken & (1<<i): continue
				if last_pos.distance_squared_to(Props.GATES[i]) < last_pos.distance_squared_to(next):
					next = Props.GATES[i]
			return next
		Beat.PICKUP: return pickup.pos
		Beat.RACE: return vic.pos
		Beat.RECKONING,Beat.HANDOFF: return Props.BRIDGE+Vector2(0,4)
		Beat.BURN: return Props.BARREL
	return Vector2.INF

func closest_drop(p: Vector2) -> Vector2:
	var result := Vector2.INF
	for i in 3:
		if (supplied & (1<<i)) == 0 and p.distance_squared_to(Props.DROPS[i]) < p.distance_squared_to(result):
			result = Props.DROPS[i]
	return result

func objective() -> String:
	match beat:
		Beat.LEDGER: return "1A  /  DRIVE TO BRIAN AT LOW TIDE"
		Beat.FOLLOW: return "FOLLOW DALE TO THE NORTH PIER"
		Beat.LEDGER_CHOICE: return "BRIAN'S LEDGER  /  CHOOSE"
		Beat.SMASH: return "TOTAL THE ICE CREAM VAN"
		Beat.DECOY: return "PUSH THE SEDAN OFF THE PIER"
		Beat.IMPOUND: return "1B  /  TAKE THE BRIDGE KEY" if disabled or alarm else "1B  /  OFF THE SPLINE  /  BAGEL THE EYE"
		Beat.DEACON: return "1C  /  FIND DEACON AT THE NORTH PIER"
		Beat.FLIGHT:
			if plane.pilot != "player": return "BOARD THE SEAPLANE"
			return Language.get_text("SUNSET AIRLIFT  /  %d OF 3 BEACHES")%_count(supplied)
		Beat.HAULER: return "LAND AND BOARD A TOW OR GARBAGE TRUCK"
		Beat.SMASH_GATES: return Language.get_text("BREAK THE FENCES AND TOLLS  /  %d OF 4")%_count(broken)
		Beat.PICKUP: return "1D  /  BOARD JASON'S YELLOW PICKUP"
		Beat.RACE: return "TAIL VIC'S BUGATTI TO NORTH BRIDGE"
		Beat.RECKONING,Beat.FINAL_CHOICE: return "THE TWILIGHT RECKONING  /  REACH VIC"
		Beat.CROWN: return "TAKE THE CROWN  /  E  LEAVE THE BOOTH"
		Beat.HANDOFF: return "E  /  HAND VIC TO THE BEAT COPS"
		Beat.BURN: return "BURN BRIAN'S LEDGER IN THE BEACH BARREL"
		Beat.DAWN: return "THE UN-TRACKED DAWN  /  DRIVE THE COAST"
		Beat.CHANGE: return "EXACT CHANGE AT DOT'S DINER"
	return "KEY LENTO  /  FREE ROAM"

func _count(bits: int) -> int:
	var n := 0
	for i in 4:
		if bits & (1<<i): n += 1
	return n

func near(game: Node) -> bool:
	if beat == Beat.CROWN: return true
	if garage_open and game.pos.distance_to(Props.GARAGE) < 4 and not peaceful:
		return game.riding!=null or game.nearest()==null
	# Don't consume the entry key just to ask the player to bring this car.
	if beat==Beat.LEDGER and game.pos.distance_to(waypoint())<5.4 and not game.riding and game.nearest():
		return false
	if beat == Beat.IMPOUND: return game.pos.distance_to(Props.KEY) < 3
	return beat in [Beat.LEDGER,Beat.DEACON,Beat.RECKONING,Beat.HANDOFF,Beat.BURN] and game.pos.distance_to(waypoint()) < 5.4

func interact(game: Node) -> bool:
	if message != "":
		advance(game)
		return true
	if not near(game):
		return false
	if garage_open and game.pos.distance_to(Props.GARAGE)<4 and not peaceful:
		if game.riding:
			var car: Car = game.riding
			_reset_car(car,car.pos,car.heading,car.tint)
			car.pilot = "player"
			notify(game,"MARI  /  REPAIRED")
		else:
			notify(game,"MARI  /  BRING A VEHICLE FOR REPAIRS")
		return true
	match beat:
		Beat.LEDGER:
			if not game.riding:
				notify(game,"BRING A CAR TO FOLLOW DALE")
				return true
			_go(Beat.FOLLOW)
			van.pilot = "dale"
			van.path = Traffic.rounded(PackedVector2Array([van.pos,Vector2(-91,-6),Vector2(-50,-6),Vector2(-50,-62),Vector2(0,-62),Vector2(0,-96),PIER_VAN]),5,false)
			van.cursor = 1
			_talk(game,"ledger")
		Beat.IMPOUND:
			if not (disabled or alarm):
				notify(game,"SENSOR ACTIVE  /  SELECT 9 AND TOSS A BAGEL")
			elif game.riding:
				notify(game,"STEP OUT TO COLLECT THE KEY")
				game.leave()
			else:
				_go(Beat.DEACON)
				_clear_block(game)
				_talk(game,"key")
		Beat.DEACON:
			game.wanted.clear(game)
			_lighting(game,878)
			_reset_car(plane,Island.PLANE,0,0)
			_go(Beat.FLIGHT)
			_talk(game,"sunset")
		Beat.RECKONING:
			_go(Beat.FINAL_CHOICE)
			_talk(game,"reckoning")
		Beat.CROWN:
			_go(Beat.FREE)
		Beat.HANDOFF:
			_go(Beat.BURN)
			cast[30].visible = false
			for cop in beat_cops: cop.visible = false
			_reset_car(pickup,Vector2(52,-100),0,2)
			_talk(game,"handoff")
		Beat.BURN:
			_go(Beat.DAWN)
			pending_dawn = true
			_talk(game,"dawn")
	_refresh(game)
	return true

func choose(game: Node,key: Key) -> void:
	if not choosing: return
	if beat == Beat.LEDGER_CHOICE:
		if key == KEY_1:
			ledger = "smash"
			_go(Beat.SMASH)
			notify(game,"RAM THE VAN UNTIL IT IS TOTALED")
		elif key == KEY_2:
			ledger = "fudge"
			_go(Beat.DECOY)
			notify(game,"PUSH NORTH  /  WATCH THE DRONE")
	elif key == KEY_A:
		ending = "crown"
		cash = 9999999
		_go(Beat.CROWN)
		_alone(game)
		_talk(game,"crown")
	elif key == KEY_B:
		ending = "anchor"
		_go(Beat.HANDOFF)
		_officers()
	_refresh(game)

func can_board(car: Car) -> bool:
	if (car == van and beat != Beat.FREE) or car == junk or car == roadblock:
		return false
	if car == vic and beat != Beat.FREE:
		return false
	return true

func impact(game: Node,a: Car,b: Car,speed: float) -> void:
	if game.riding != a and game.riding != b: return
	var other := b if a == game.riding else a
	if beat == Beat.SMASH and other == van:
		van.damage(speed*4.5)
	if beat == Beat.DECOY and other == junk:
		junk.velocity = Vector2(0,-maxf(speed,7.5))

func _finish_ledger(game: Node) -> void:
	if ledger == "smash":
		cash += 400
		game.wanted.raise_stars(2)
		_talk(game,"collected")
	else:
		_talk(game,"fudged")
	# The two conversations share the same advance and pause path.
	lines.append_array(script_lines.lockdown)
	_go(Beat.IMPOUND)
	_refresh(game)

func off_spline_zone(p: Vector2) -> bool:
	if beat != Beat.IMPOUND and beat != Beat.DEACON: return false
	for area: Rect2 in Props.ALLEYS:
		if area.has_point(p): return true
	return false

func short_sensor(game: Node) -> void:
	if beat == Beat.IMPOUND and not disabled and not alarm:
		disabled = true
		props.eye.visible = false
		game.combat.marker = 0.3
		notify(game,"ERR: NON-MONETIZABLE PROJECTILE")
		notice = 3.8
		save()

func _clear_block(game: Node) -> void:
	if is_instance_valid(roadblock):
		game.cars.erase(roadblock)
		roadblock.queue_free()
	roadblock = null

func _lockdown(game: Node,dt: float) -> void:
	var p: Vector2 = game.pos
	var nearby := p.distance_squared_to(Props.SENSOR)<15*15
	if nearby and not game.riding and not disabled and not alarm and game.combat.armed:
		alarm = true
		game.wanted.raise_stars(5)
		notify(game,"BRIGGS  /  FIVE STAR ALERT")
		save()
	var standing: bool = not game.riding and p.distance_squared_to(last_pos)<0.0001
	var leisure := p.distance_to(Props.DINER)<13 or p.y>88
	loiter = loiter+dt if standing and leisure else 0.0
	if not warned and loiter >= 3:
		warned = true
		game.wanted.raise_stars(1)
		notify(game,"ANOMALOUS LOITERING (+1 STAR)")
	if off_spline_zone(p):
		_clear_block(game)
		return
	if roadblock and roadblock.pos.distance_to(p)>80:
		_clear_block(game)
	if game.riding and not roadblock and absf(p.y)<9 and absf(game.riding.velocity.x)>4:
		var direction := signf(game.riding.velocity.x)
		var ahead := 70.0
		for x in Island.CROSS:
			var d: float = (x-p.x)*direction
			if d>15 and d<ahead: ahead = d
		if ahead<70:
			var lane := clampf(p.y+game.riding.velocity.y*0.6,-5,5)
			roadblock = game.spawn("swat",Vector2(p.x+direction*ahead,lane),0)
			notify(game,"SWAT  /  JUNCTION BLOCKED")

func _follow(game: Node,dt: float) -> void:
	jingle -= dt
	if jingle <= 0 and van.pos.distance_to(game.pos)<40:
		game.audio.play("jingle",-13,0.8+van.velocity.length()*0.035)
		jingle = 1.62
	if van.health <= 0:
		_reset_car(van,PIER_VAN,PI,0)
	if van.pos.distance_to(PIER_VAN) < 2.3:
		van.velocity = Vector2.ZERO
		van.pilot = ""
		if game.pos.distance_to(van.pos) < 10:
			_go(Beat.LEDGER_CHOICE)
			_talk(game,"pier")
	else:
		Traffic.steer(van,dt,game.cars,12.5,false)
		stalled = stalled+dt if van.velocity.length() < 1.0 else 0.0
		if stalled > 5:
			# Rejoin the marked pier if a wreck blocks the single-lane approach.
			_reset_car(van,PIER_VAN,PI,0)
			notify(game,"DALE IS WAITING AT THE PIER")

func _flight(game: Node,dt: float) -> void:
	patrol_delay = maxf(0,patrol_delay-dt)
	if plane.wreck and not game.riding:
		_reset_car(plane,Island.PLANE,0,0)
	if game.riding != plane: return
	for i in props.boats.size():
		var boat := props.boats[i]
		var side := -1.0 if i == 0 else 1.0
		var x := clampf(plane.pos.x+plane.velocity.x*0.6,-150,150)
		var dest := Vector3(x,0,side*(Island.coast(x)+4))
		boat.position = boat.position.move_toward(dest,dt*12)
		var d := plane.pos.distance_to(Vector2(boat.position.x,boat.position.z))
		if d < 16 and plane.altitude < 4 and patrol_delay == 0:
			patrol_delay = 1.7
			game.audio.play("siren",-13)
			notify(game,"PATROL BOAT  /  CLIMB ABOVE 4M")
			plane.damage(7)

func on_landing(game: Node,at: Vector2) -> void:
	if beat != Beat.FLIGHT: return
	for i in Props.DROPS.size():
		if at.distance_to(Props.DROPS[i]) > TARGET_RADIUS: continue
		if (supplied & (1<<i)) != 0:
			notify(game,"ALREADY SUPPLIED")
			return
		supplied |= 1<<i
		if supplied == 7:
			_go(Beat.HAULER)
			_talk(game,"truck")
		else:
			save()
			notify(game,"DELIVERED  /  %d OF 3",[_count(supplied)])
		_refresh(game)
		return
	notify(game,"MISSED  /  CIRCLE BACK")

func gate_contact(game: Node,car: Car,previous: Vector2) -> void:
	if car != game.riding or car.kind == "seaplane" or broken == ALL_GATES:
		return
	for i in Props.GATES.size():
		if broken & (1<<i): continue
		var offset: Vector2 = car.pos-Props.GATES[i]
		if offset.length_squared()>60: continue
		var axis := Vector2.DOWN if i<2 else Vector2.RIGHT
		var nose := car.forward()*car.half_axis
		var extent := car.radius+0.46+absf(nose.dot(axis))
		var half_width := 4.0 if i<2 else 1.72
		if absf(offset.cross(axis))>half_width+car.radius+absf(nose.cross(axis)) or absf(offset.dot(axis))>extent:
			continue
		var impact_speed := absf(car.velocity.dot(axis))
		if beat == Beat.SMASH_GATES and car.kind in ["tow","garbage"] and impact_speed>=9:
			breach(game,i)
			return
		if offset.dot(axis)*car.velocity.dot(axis)<0:
			car.pos = previous
			car.velocity -= axis*car.velocity.dot(axis)*1.25
			notify(game,"HEAVY TRUCK  /  HIT ABOVE 33 KM/H" if beat==Beat.SMASH_GATES else "TOLL CLOSED  /  USE OUTER LANES")

func _grid(game: Node) -> void:
	_lighting(game,1100)
	_reset_car(pickup,GRID,PI/2,2)
	_reset_car(vic,GRID+Vector2(12,0),PI/2,7)
	cast[30].visible = false

func _race(game: Node,dt: float) -> void:
	if game.riding != pickup or pickup.wreck or vic.wreck:
		_go(Beat.PICKUP)
		_grid(game)
		notify(game,"REGROUP AT THE START")
		return
	var gap := pickup.pos.distance_to(vic.pos)
	var speed := clampf(24.0-gap*0.45,6.0,20.0)
	Traffic.steer(vic,dt,game.cars,speed,false)
	stalled = stalled+dt if vic.velocity.length()<0.65 else 0.0
	if gap>67 or stalled>6:
		_go(Beat.PICKUP)
		game.leave()
		_grid(game)
		_spawn_at(game,GRID+Vector2(0,-2))
		notify(game,"LOST VIC  /  BOARD TO RACE AGAIN")
		return
	if vic.pos.distance_to(Props.BRIDGE)<3.7:
		vic.velocity = Vector2.ZERO
		vic.pilot = ""
		vic.damage(110)
		game.audio.play("impact")
		notify(game,"TOLL PASS EXPIRED")
		_go(Beat.RECKONING)
		cast[30].visible = true
		_actor(30,Props.BRIDGE+Vector2(-3,5))
		props.expired.rotation.z = 0.2

func _crash_scene(game: Node) -> void:
	_lighting(game,1090)
	_reset_car(vic,Props.BRIDGE+Vector2(0,2),PI,7)
	vic.damage(90)
	_actor(30,Props.BRIDGE+Vector2(-3,5))
	if beat == Beat.HANDOFF: _officers()

func _officers() -> void:
	for i in 2:
		beat_cops[i].visible = true
		People.pose(beat_cops[i],Props.BRIDGE+Vector2(-4+i*2,6.5),Vector2.UP,0,0)

func _alone(game: Node) -> void:
	game.wanted.clear(game)
	_spawn_at(game,Props.BOOTH)
	_lighting(game,1130)
	brian.visible = false
	for npc: Dictionary in game.traffic.walkers:
		if npc.pos.distance_to(Props.BOOTH)<16:
			npc.pos = npc.next

func _start_dawn(game: Node) -> void:
	game.wanted.clear(game)
	_lighting(game,311)
	if game.riding: game.leave()
	_reset_car(pickup,FINALE,PI/2,10)
	_seat(game,pickup)
	last_pos = pickup.pos
	game.health = 100
	game.combat.slot = 0
	_refresh(game)

func _repaint() -> void:
	_reset_car(van,Vector2(-7,-17),PI/2,0)
	_actor(7,van.pos+Vector2(0,1.65))
	if is_instance_valid(paintwork):
		return
	var stripe := Geometry.new()
	stripe.box(Vector3(0,1.45,-1.1),Vector3(2.24,0.48,2.52),Props.TEAL)
	stripe.box(Vector3(0,1.8,-1.1),Vector3(2.25,0.12,2.52),Props.CORAL)
	paintwork = MeshInstance3D.new()
	if DisplayServer.get_name()!="headless": paintwork.mesh = stripe.build(props.mat)
	van.add_child(paintwork)

func _stinger(game: Node) -> void:
	_lighting(game,473)
	hud_opacity = 1
	_spawn_at(game,Props.DINER+Vector2(0,2))
	_reset_car(pickup,Vector2(-4,-13),PI/2,10)
	_repaint()
	_actor(16,Props.DINER+Vector2(-1,-1))
	_actor(12,Props.DINER+Vector2(0.3,-1))
	_actor(24,Props.DINER+Vector2(1.7,-1))
	_refresh(game)
	_talk(game,"change")

func advance(game: Node) -> void:
	super.advance(game)
	if not message.is_empty(): return
	if pending_dawn:
		pending_dawn = false
		_start_dawn(game)
	elif beat == Beat.CHANGE:
		cash = snappedf(cash-1.06,0.01)
		_go(Beat.FREE)
		notify(game,"EXACT CHANGE  /  ISLAND UNLOCKED")

func update(game: Node,dt: float) -> void:
	wait = maxf(0,wait-dt)
	notice = maxf(0,notice-dt)
	if not parcels.is_empty():
		update_parcels(game,dt)
		if not message.is_empty(): return
	if props.key.visible: props.key.rotate_y(dt*2)
	if props.drone.visible:
		props.drone.position.y = sin(game.clock*3)*0.17
	match beat:
		Beat.FOLLOW: _follow(game,dt)
		Beat.SMASH:
			if van.wreck:
				_finish_ledger(game)
		Beat.DECOY:
			if junk.pos.y < -124.5 or (junk.pos.y < -113 and absf(junk.pos.x)>1.98):
				game.effects.puff(junk.position,Props.LIGHT,1.5)
				junk.visible = false
				junk.pos = Vector2(-310,-201)
				junk.velocity = Vector2.ZERO
				_finish_ledger(game)
		Beat.IMPOUND: _lockdown(game,dt)
		Beat.FLIGHT: _flight(game,dt)
		Beat.HAULER:
			if game.riding and game.riding.kind in ["tow","garbage"]:
				_go(Beat.SMASH_GATES)
				game.wanted.raise_stars(4)
		Beat.SMASH_GATES:
			if not game.riding or game.riding.kind not in ["tow","garbage"]:
				_go(Beat.HAULER)
				if hauler.wreck: _reset_car(hauler,HAUL,PI/2,2)
		Beat.PICKUP:
			if game.riding == pickup:
				_go(Beat.RACE)
				vic.pilot = "vic"
				vic.path = Traffic.rounded(PackedVector2Array([vic.pos,Vector2(50,-4),Vector2(50,-114)]),9,false)
				vic.cursor = 1
				_refresh(game)
				_talk(game,"race")
		Beat.RACE: _race(game,dt)
		Beat.DAWN:
			progress += minf(game.pos.distance_to(last_pos),dt*36)
			hud_opacity = clampf(1-progress/46,0,1)
			if progress >= 78:
				_go(Beat.RECEIPT)
		Beat.RECEIPT:
			progress += dt
			if progress > 6.5:
				_go(Beat.CHANGE)
				_stinger(game)
	last_pos = game.pos

func breach(game: Node,i: int) -> void:
	if beat != Beat.SMASH_GATES or broken & (1<<i): return
	broken |= 1<<i
	game.audio.play("boom",-10)
	game.shake = 4
	for j in 8:
		var debris: Vector3 = game.ground(Props.GATES[i])+Vector3.UP
		game.effects.particle(game.effects.cube(Props.CORAL if j%2 else Props.WHITE),debris,Vector3(randf_range(-5,5),4+j*0.4,randf_range(-5,5)),1.6,true,Vector3(0.64,0.42,0.55))
	_refresh(game)
	if broken == ALL_GATES:
		game.wanted.clear(game)
		_go(Beat.PICKUP)
		_grid(game)
		_talk(game,"twilight")
	else:
		save()
		notify(game,"LANE OPEN")

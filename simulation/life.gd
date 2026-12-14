extends RefCounted
const Language := preload("res://ui/language.gd")
const Geometry := preload("res://art/geometry.gd")
const APPS := ["CHIRP","GPS","RADIO","DELIVERY","CONTRACTS","CAMPAIGN","SKILLS","PROPERTIES"]
const STATIONS := ["OFF","NEON FM","COAST ROCK","TALK 88"]
const VENUES := {"SAFEHOUSE":Vector2(-103,70),"24/7":Vector2(-120,-25),"AMMU-MART":Vector2(-16,-25),"CLOTHING":Vector2(-31,-25),"BARBER":Vector2(31,-25),"DOT'S DINER":Vector2(0,-25),"LOW TIDE":Vector2(-100,23),"BANK":Vector2(80,-23),"AUTO SHOP":Vector2(-75,45),"TAXI DEPOT":Vector2(416,14),"AIRBOAT DOCK":Vector2(-631,65),"CLUB":Vector2(480,-50),"CENTRAL BANK":Vector2(544,-50),"RUSTY'S":Vector2(-80,-24)}
const BUSINESSES := ["AUTO SHOP","TAXI DEPOT","AIRBOAT DOCK","CLUB"]
const ROOM := Vector2(4550,-3600)
const SKILLS := ["DRIVING","SHOOTING","STAMINA","FLYING","STEALTH"]
var heroes := [{"name":"JASON","id":0,"pos":Vector2(-103,74),"hp":100,"look":0,"hair":0,"armor":0,"skills":[0,0,0,0,0]},{"name":"MARI","id":16,"pos":Vector2(-74,44),"hp":100,"look":0,"hair":0,"armor":0,"skills":[0,0,0,0,0]}]
var current := 0
var other: Sprite3D
var phone := false
var app := 0
var option := 0
var station := 0
var feed := ["WELCOME TO LEONIDA"]
var owned := {}
var discovered := [0]
var income := 0.0
var defense := ""
var attacked := 0
var inside := ""
var door := Vector2.ZERO
var interior := MeshInstance3D.new()
var enclosure := MeshInstance3D.new()
var clerk: Sprite3D
var tab := 0
var prior := 0
var gps := Vector2.INF
var filter := 0
var heat := 0
var last_beat := -1
var last_stunt := false
var stroll := RandomNumberGenerator.new()
var destination := Vector2.INF
var rest := 0.0
var pace := 1.4
var routine := Vector2(-75,44):
	set(value):
		routine = value
		destination = Vector2.INF
		rest = 0.0
var pay_timer := 0.0
var appearance := ""
var service_car: Node
var captions := ""

func setup(g: Node) -> void:
	stroll.seed = 197905
	other = g.people.cast_member(16)
	other.hide()
	g.scene.add_child(other)
	if g.story and not g.story.peaceful: g.story.cast[16].hide()
	g.scene.add_child(interior)
	interior.add_child(enclosure)
	enclosure.hide()
	enclosure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shell := Geometry.new()
	shell.box(Vector3(0,4.08,0),Vector3(18,0.16,15),Color("cbb6a0"))
	shell.box(Vector3(8.8,2,0),Vector3(0.4,4,15),Color("977991"))
	shell.box(Vector3(0,2,7.2),Vector3(18,4,0.45),Color("977991"))
	for x in [-5,0,5]:
		shell.box(Vector3(x,3.97,0),Vector3(2.4,0.075,0.65),Color(1,0.91,0.68,0.33))
		shell.box(Vector3(x,1.35,6.95),Vector3(2.5,2.69,0.14),Color("382944"))
		for side in [-1,1]:
			shell.box(Vector3(x+side*0.59,1.54,6.85),Vector3(1.07,1.93,0.1),Color("377287"))
			shell.box(Vector3(x+side*0.59,1.18,6.78),Vector3(1.15,0.075,0.08),Color("ffbc67"))
	for z in [-4,0,4]:
		shell.box(Vector3(8.56,1.86,z),Vector3(0.1,1.66,2.59),Color("423647"))
		for i in 5:
			shell.box(Vector3(8.49,1.29+i*0.29,z),Vector3(0.04,0.26,2.34),Color("ff956e").lerp(Color("367d9a"),i*0.25))
	if DisplayServer.get_name()!="headless": enclosure.mesh = shell.build(g.street_material)
	interior.hide()
	clerk = g.people.cast_member(25)
	g.scene.add_child(clerk)
	clerk.hide()
	heroes[0].pos = g.pos
	outfit(g)

func post(line: String) -> void:
	feed.push_front(line)
	if feed.size()>24: feed.pop_back()

func outfit(g: Node) -> void:
	appearance = g.sandbox.disguise
	for i in 2:
		var actor: Sprite3D = g.player if i==current else other
		var hero: Dictionary = heroes[i]
		var style := int(hero.look)
		if i==current and not appearance.is_empty():
			style = 23 if appearance=="VALET JACKET" else 99
		g.People.style_actor(actor,hero.id,style,hero.hair)
		if actor.visible:
			g.People.pose(actor,g.pos if i==current else hero.pos,g.facing if i==current else Vector2.DOWN,0,g.clock)
			if i==current and g.on_flyover: actor.position.y = g.Terrain.flyover(g.pos)+0.08
			elif i!=current and hero.get("upper",false): actor.position.y = g.Terrain.flyover(hero.pos)+0.08

func remember(g: Node) -> void:
	var hero: Dictionary = heroes[current]
	hero.pos = door if inside!="" else g.pos
	hero.upper = g.on_flyover
	hero.hp = g.health
	hero.armor = g.sandbox.armor

func switch(g: Node) -> void:
	if g.sandbox.prison or g.stream.aboard or g.motor_pool.air_time>0 or g.layers.roof.is_finite(): return
	if inside!="": exit_room(g)
	if g.riding:
		if g.riding.altitude>0.5: return
		g.leave()
	remember(g)
	routine = g.pos
	current = 1-current
	var hero: Dictionary = heroes[current]
	g.pos = hero.pos
	g.health = int(hero.hp)
	g.sandbox.armor = int(hero.armor)
	g.sandbox.disguise = ""
	g.knocked_down = 0
	g._cancel_entry()
	g.sandbox.crouch = false
	g.player.show()
	other.hide()
	other.set_meta("gesture","")
	g.on_flyover = hero.get("upper",false)
	outfit(g)
	g.focus = g.ground(g.pos)
	g.follow(0)
	g.stream.focus(g.pos,true)
	g.missions.notify(g,hero.name)

func entrance(g: Node) -> String:
	if g.motor_pool.air_time>0 or g.riding or g.layers.roof.is_finite(): return ""
	for name: String in VENUES:
		if g.pos.distance_to(VENUES[name])<3.7: return name
	return ""

func enter(g: Node,name: String) -> void:
	inside = name
	g.sandbox.swim = false
	g.combat.aiming = false
	door = g.pos
	var m := Geometry.new()
	var paint: Color = [Color("267278"),Color("cc675e"),Color("76509c")][VENUES.keys().find(name)%3]
	m.box(Vector3(0,-0.18,0),Vector3(18,0.36,15),paint)
	for i in range(-8,9):
		for j in range(-7,8):
			if (i+j)%2==0: m.box(Vector3(i,0,j),Vector3(1,0.025,1),paint.lightened(0.14))
	m.box(Vector3(0,2,-7),Vector3(18,4,0.4),paint.darkened(0.3))
	m.box(Vector3(-8.7,2,0),Vector3(0.5,4,14),paint.darkened(0.2))
	m.box(Vector3(0,0.67,-2.7),Vector3(10,1.32,1.3),Color("cc9865"))
	m.box(Vector3(0,1.53,-2.7),Vector3(1.2,0.46,0.8),Color("28304c"))
	for i in 7:
		var x := i*2-6
		m.box(Vector3(x,2,-6.68),Vector3(1.6,2.8,0.33),Color("272844"))
		for j in 4:
			m.box(Vector3(x,1+j*0.6,-6.41),Vector3(1.32,0.19,0.22),Color.from_hsv(fmod(i*0.35+j*0.21,1.0),0.7,1))
	if name=="SAFEHOUSE":
		m.box(Vector3(0,2,-6),Vector3(6,3,0.3),Color("284944"))
		for i in 6: m.box(Vector3(i-2.5,2+sin(i)*0.6,-5.75),Vector3(0.78,0.74,0.1),Color("ffeccc"))
	if name in ["DOT'S DINER","LOW TIDE","RUSTY'S","CLUB"]:
		for i in [-4,-2,0,2,4]:
			m.box(Vector3(i,0.55,-1.65),Vector3(0.22,1.1,0.22),Color("282444"))
			m.box(Vector3(i,1,-1.65),Vector3(0.8,0.23,0.8),Color("ff9658"))
			m.box(Vector3(i,1.42,-2.45),Vector3(0.5,0.07,0.48),Color("fff4c8"))
		if name=="CLUB":
			for x in range(-4,5):
				for z in range(0,6): m.box(Vector3(x,0.04,z),Vector3(0.94,0.05,0.94),Color.from_hsv(fposmod((x+z)*0.17,1),0.8,1,0.22))
	if name in ["BANK","CENTRAL BANK"]:
		m.box(Vector3(4,2.2,-5.74),Vector3(4.8,4.4,0.92),Color("566473"))
		for i in 6:
			m.box(Vector3(4,2.2,-5.22),Vector3(2,0.14,0.15),Color("f2d585"),Basis(Vector3.BACK,i*PI/6))
	if name in ["CLOTHING","BARBER"]:
		for i in [-6,-3,3,6]:
			m.box(Vector3(i,2.2,-5.2),Vector3(2.2,3.2,0.4),Color("f4db9e"))
			m.box(Vector3(i,2.2,-4.97),Vector3(2,3,0.1),Color("86dbdb"))
	if DisplayServer.get_name()!="headless": interior.mesh = m.build(g.street_material)
	interior.position = g.ground(ROOM)
	interior.show()
	clerk.show()
	g.People.pose(clerk,ROOM-Vector2(0,4),Vector2.DOWN,0,0)
	g.pos = ROOM+Vector2(0,4)
	g.focus = g.ground(ROOM)
	g.stream.focus(ROOM,true)

func exit_room(g: Node) -> void:
	g.pos = door
	g.focus = g.ground(door)
	g.stream.focus(door,true)
	inside = ""
	interior.hide()
	clerk.hide()

func purchase(g: Node,name: String) -> void:
	if owned.has(name): return
	if g.missions.cash<400:
		g.missions.notify(g,"NEED $400")
		return
	g.missions.cash -= 400
	owned[name] = true
	post(name)
	g.missions.notify(g,"PROPERTY ACQUIRED")

func counter(g: Node) -> void:
	if g.pos.distance_to(ROOM+Vector2(0,-2))>4:
		g.missions.notify(g,"WALK TO THE COUNTER")
		return
	if inside==defense:
		if g.wanted.stars>0:
			g.missions.notify(g,"LOSE THE HEAT")
			return
		defense = ""
		g.missions.cash += 200
		post("BUSINESS SAVED")
		return
	if inside=="SAFEHOUSE":
		if not owned.has(inside): purchase(g,inside)
		elif g.campaign.side<0 and g.campaign.available(g) and g.campaign.chapters[g.campaign.index].has("heist") and g.campaign.step==0:
			g.campaign.active = true
			g.campaign.planning = true
		else: g.missions.notify(g,"USE PHONE DELIVERY")
		return
	if inside in BUSINESSES:
		if not owned.has(inside): purchase(g,inside)
		else: g.missions.notify(g,"BUSINESS OPEN")
		return
	if inside in ["CLOTHING","BARBER"]:
		var hero: Dictionary = heroes[current]
		if inside=="CLOTHING": hero.look = (int(hero.look)+1)%36
		else: hero.hair = (int(hero.hair)+1)%4
		outfit(g)
	elif inside in ["BANK","CENTRAL BANK"]:
		g.missions.notify(g,"USE THE ATM OUTSIDE")
	elif g.missions.cash>=15:
		g.missions.cash -= 15
		var item := "BODY ARMOR" if inside=="AMMU-MART" else ("MEDKIT" if inside=="24/7" else "COFFEE")
		g.sandbox.inventory[item] += 1
		g.missions.notify(g,item)

func register(g: Node) -> void:
	if inside not in ["24/7","BANK","CENTRAL BANK"] or pay_timer>0 or g.pos.distance_to(ROOM)>4: return
	pay_timer = 120
	g.missions.cash += 300
	post("REGISTER RAID")
	exit_room(g)
	g.wanted.raise_stars(2)

func train(skill: int,amount: float) -> void:
	var values: Array = heroes[current].skills
	values[skill] = minf(100,values[skill]+amount)

# Sample a whole walk once, then only check passing traffic near the next
# step. This keeps the off-duty hero local without bouncing against a wall.
func _walk_to(g: Node,old: Vector2,upper: bool) -> Vector2:
	for attempt in 8:
		var target := routine+Vector2.from_angle(stroll.randf()*TAU)*stroll.randf_range(2.1,7.8)
		if upper:
			target.x = clampf(target.x,571.12,580.88)
			target.y = clampf(target.y,-87.5,87.5)
		elif g.Terrain.street(target) or g.Terrain.road_distance(target)<5.0: continue
		if old.distance_squared_to(target)<4 or not g._foot_space(target,upper): continue
		var clear := true
		if not upper:
			var steps := ceili(old.distance_to(target)/0.42)
			for i in range(1,steps):
				var point := old.lerp(target,float(i)/steps)
				if g.island.resolve(point,0.34,Vector2.INF)!=point:
					clear = false
					break
		if clear: return target
	return Vector2.INF

func _wander(g: Node,dt: float) -> void:
	var inactive: Dictionary = heroes[1-current]
	var upper: bool = inactive.get("upper",false)
	var old: Vector2 = inactive.pos
	rest = maxf(0,rest-dt)
	if rest<=0:
		if not destination.is_finite():
			destination = _walk_to(g,old,upper)
			pace = stroll.randf_range(1.08,1.98)
		if destination.is_finite():
			var point := old.move_toward(destination,pace*dt)
			if g._car_clear(point,upper,g.traffic.near_cars(point)): inactive.pos = point
			else: destination = Vector2.INF
		if not destination.is_finite() or inactive.pos==destination:
			destination = Vector2.INF
			rest = stroll.randf_range(0.7,3.9)
	other.visible = inactive.pos.distance_squared_to(g.pos)<1521
	if other.visible:
		var direction: Vector2 = inactive.pos-old
		var greet: bool = rest>1.8 and old.distance_squared_to(g.pos)<24 and not g.riding and upper==g.on_flyover
		other.set_meta("gesture","wave" if greet else "")
		g.People.pose(other,inactive.pos,old.direction_to(g.pos) if greet else direction,direction.length()/maxf(dt,0.001),g.clock)
		if upper: other.position.y = g.Terrain.flyover(inactive.pos)+0.08

func update(g: Node,dt: float) -> void:
	_wander(g,dt)
	if defense!="" and VENUES[defense].distance_to(g.pos)<25 and not gps.is_finite():
		gps = VENUES[defense]
	if appearance!=g.sandbox.disguise: outfit(g)
	if g.story and g.story.beat!=last_beat:
		g.story.cast[16].hide()
		last_beat = g.story.beat
		if last_beat in [g.story.Beat.IMPOUND,g.story.Beat.CROWN,g.story.Beat.HANDOFF,g.story.Beat.FREE]:
			post(g.story.objective())
	if g.wanted.stars>heat:
		post("POLICE ALERT")
	heat = g.wanted.stars
	if g.riding:
		train(3 if g.riding.flying else 0,g.riding.velocity.length()*dt*0.012)
		if not g.riding.flying and g.riding.altitude>0.5:
			if not last_stunt:
				post("STUNT JUMP")
				g.missions.cash += 45
			last_stunt = true
		else: last_stunt = false
	elif g.sandbox.crouch: train(4,dt*0.23)
	elif g.running(): train(2,dt*0.32)
	pay_timer = maxf(0,pay_timer-dt)
	income += dt
	if income>=90:
		income -= 90
		for name: String in BUSINESSES:
			if owned.has(name) and defense!=name:
				g.missions.cash += 150
				attacked += 1
				if attacked%4==0 and defense=="":
					defense = name
					post("PROTECT YOUR BUSINESS")
	var region: int = g.regions.district(g.pos)
	if not discovered.has(region): discovered.append(region)
	if gps.distance_to(g.pos)<5: gps = Vector2.INF

func choices(g: Node) -> Array:
	match app:
		0: return feed
		1: return ["WAYPOINT"]+g.Terrain.towns.keys()+g.regions.grammar.landmarks.keys()
		2: return STATIONS
		3:
			var cars: Array = []
			for row: Dictionary in g.motor_pool.garage: cars.append(row.kind)
			return ["EMPTY GARAGE"] if cars.is_empty() else cars
		4:
			var names: Array = []
			for event: Array in g.campaign.encounters: names.append(event[0])
			return names
		5: return ["RESUME STORY","FREE ROAM"]
		6: return SKILLS
	return VENUES.keys()

func phone_key(g: Node,key: Key) -> void:
	if key in [KEY_ESCAPE,KEY_P]:
		phone = false
		return
	if key in [KEY_UP,KEY_DOWN]:
		app = posmod(app+(1 if key==KEY_DOWN else -1),APPS.size())
		option = g.campaign.offer if app==4 and g.campaign.offer>=0 else 0
	var options := choices(g)
	if key in [KEY_LEFT,KEY_RIGHT]:
		option = posmod(option+(1 if key==KEY_RIGHT else -1),options.size())
	if key!=KEY_ENTER: return
	phone = false
	match app:
		1:
			if g.Terrain.towns.has(options[option]):
				gps = g.Terrain.towns[options[option]]
			elif option>0:
				var p: Array = g.regions.grammar.landmarks[options[option]]
				gps = Vector2(p[0],p[1])
			g.hud.map.resize_map(true)
			g.hud.map.atlas = true
		2: station = option
		3:
			if g.riding or g.stream.aboard or g.layers.roof.is_finite():
				g.missions.notify(g,"DELIVERY ON FOOT ONLY")
				return
			if g.motor_pool.garage.is_empty() or not owned.has("SAFEHOUSE"):
				g.missions.notify(g,"BUY A SAFEHOUSE FIRST")
				return
			var car: Dictionary = g.motor_pool.garage[option]
			var at := Vector2.INF
			for i in 16:
				var p: Vector2 = g.pos+Vector2.from_angle(i*PI/8)*5
				var sea: bool = g.Fleet.registry[car.kind].type=="boat"
				if sea!=g.Island.land(p) and (sea or g.island.resolve(p,1.8,g.pos).is_equal_approx(p)):
					at = p
					break
			if not at.is_finite():
				g.missions.notify(g,"NO DELIVERY SPACE")
				return
			if is_instance_valid(service_car) and service_car!=g.riding:
				g.cars.erase(service_car)
				service_car.queue_free()
			service_car = g.spawn(car.kind,at,0,int(car.paint))
			g.motor_pool.apply(service_car,car)
		4: g.campaign.contract(g,option)
		5:
			if option==0: g.campaign.start(g)
			else:
				g.campaign.active = false
				g.campaign.stop_side(g)
		7: gps = VENUES[options[option]]

func draw(hud: Control) -> void:
	var g: Node = hud.game
	var choices_now := choices(g)
	hud.panel(Rect2(350,12,270,336),hud.INK)
	hud.draw_rect(Rect2(358,20,254,32),Color("345e6a"))
	hud.font.text(hud,Vector2(371,31),heroes[current].name,hud.CREAM,2)
	hud.font.text(hud,Vector2(530,33),STATIONS[station],hud.GOLD)
	for i in APPS.size():
		var y := 68+i*22
		if i==app: hud.draw_rect(Rect2(364,y-6,242,19),Color("265a55"))
		hud.font.text(hud,Vector2(377,y),APPS[i],hud.GOLD if i==app else hud.CREAM)
	var display := Language.get_text(choices_now[option])
	if app==6: display += "  %d"%heroes[current].skills[option]
	if app==7 and owned.has(choices_now[option]): display += " +"
	hud.font.text(hud,Vector2(485,249),display.left(40),hud.CREAM,1,true)
	hud.font.text(hud,Vector2(485,269),"<  %d / %d  >"%[option+1,choices_now.size()],hud.GOLD,1,true)
	hud.font.text(hud,Vector2(485,298),"DPAD   A   B" if hud.game.pad.active else "ARROWS   ENTER   P",hud.CREAM,1,true)
	if defense!="": hud.font.text(hud,Vector2(485,322),defense,Color("ff6577"),1,true)

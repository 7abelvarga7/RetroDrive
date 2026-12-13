extends RefCounted
const Terrain := preload("res://world/terrain.gd")
const Car := preload("res://simulation/car.gd")
const Geometry := preload("res://art/geometry.gd")
const ATMS := [Vector2(80,-24),Vector2(544,-18)]
const YARD := Vector2(554,-1100)
const PANEL := Vector2(489,-1107)
const EXIT := Vector2(457,-1100)
var gear: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
var inventory := {}
var menu := false
var selection := 0
var armor := 0
var disguise := ""
var crouch := false
var coffee := 0.0
var unlocked := false
var swim := false
var stroke := 0.0
var fires: Array[Dictionary] = []
var incident := 0.0
var witness := {}
var call_time := 0.0
var jammer := 0.0
var stun := 0.0
var spike := MeshInstance3D.new()
var cooldown := 0.0
var prison := false
var release := false
var response: Car
var assistance := {}
var timer := 0.0
var signals: Array[MeshInstance3D] = []
var chaos := 0.0
var hack_delay := 0.0
var chopper: Car
var rappel := 0.0
var id_car: Car
var signal_clock := 0.0
var red := false

func _init() -> void:
	for row: Dictionary in gear:
		inventory[row.name] = int(row.stock)

func setup(g: Node) -> void:
	var m := Geometry.new()
	for i in range(-7,8):
		m.box(Vector3(i*0.5,0.16,0),Vector3(0.35,0.35,0.38),Color("ec5361"),Basis.IDENTITY,Vector2(0.04,0.04))
	spike.mesh = m.build(g.fleet.material)
	spike.hide()
	g.scene.add_child(spike)
	for x in g.Island.CROSS:
		var signal_light := MeshInstance3D.new()
		signal_light.position = Vector3(x+5,3,8)
		signal_light.mesh = g.effects.cube(Color("68ea95"))
		signal_light.scale = Vector3(0.44,0.65,0.44)
		g.scene.add_child(signal_light)
		signals.append(signal_light)
	for p: Vector2 in ATMS+[PANEL]:
		m = Geometry.new()
		m.box(Vector3.UP,Vector3(1.12,2,0.8),Color("263357"))
		m.box(Vector3(0,1.37,0.42),Vector3(0.9,0.6,0.1),Color(0.14,1,0.72,0.1))
		var atm := MeshInstance3D.new()
		atm.mesh = m.build(g.fleet.material)
		atm.position = g.ground(p)
		g.scene.add_child(atm)

func report(g: Node,amount: float) -> void:
	if g.story and g.story.peaceful: return
	if jammer>0: return
	if not g.story or g.wanted.stars>0:
		g.wanted.report(amount)
		return
	if witness.is_empty():
		var best := 26.0
		if crouch: best -= 6+float(g.life.heroes[g.life.current].skills[4])*0.07+(4 if g.life.current==1 else 0)
		for npc: Dictionary in g.traffic.walkers:
			if npc.get("off_shift",false): continue
			var d: float = npc.pos.distance_to(g.pos)
			if d<best and npc.down<=0 and g.clear_path(npc.pos,g.pos):
				witness = npc
				best = d
		if witness.is_empty(): return
		call_time = 4
		id_car = g.riding
	incident += amount

func lose_id(g: Node) -> void:
	if not witness.is_empty(): g.missions.notify(g,"CALL CANCELLED")
	witness = {}
	call_time = 0
	incident = 0
	id_car = null
	if g.wanted.stars in [1,2,3,4,5]:
		g.wanted.points = maxf(0,g.wanted.points-15)

func gadget(g: Node,row: Dictionary,p: Vector2,target: Variant) -> void:
	g.audio.play("pop")
	g.effects.puff(g.ground(p)+Vector3.UP,Color("ffffb9"),0.8)
	match row.mode:
		"fire": ignite(p)
		"jam":
			jammer = 12
			lose_id(g)
			return
		"flash":
			stun = 4
			for npc: Dictionary in g.traffic.walkers:
				if npc.pos.distance_to(p)<7: npc.down = 4
			g.weather.flash = 0.8
			return
		"hook":
			if target is Car:
				target.velocity = target.pos.direction_to(g.pos)*12
			elif g.Island.land(p):
				g.pos = g.island.resolve(p,0.34,g.pos)
			return
		"blast","emp":
			for car: Car in g.cars:
				if car.pos.distance_to(p)>9: continue
				if row.mode=="emp": car.disabled = 7
				else: car.damage(row.power)
			if row.mode=="blast":
				g.audio.play("boom")
				g.shake = 4
				ignite(p)
				for npc: Dictionary in g.traffic.walkers+g.wanted.units:
					if npc.pos.distance_to(p)<6:
						if npc.has("hp"): npc.hp = 0
						else: npc.down = 6
	report(g,24)

func ignite(at: Vector2) -> void:
	if fires.size()<15:
		fires.append({"pos":at,"life":9.0,"spread":false})

func quench(at: Vector2) -> void:
	for fire in fires:
		if fire.pos.distance_to(at)<8: fire.life = 0

func use_item(g: Node) -> void:
	var name: String = gear[selection].name
	if inventory.get(name,0)<=0: return
	menu = false
	match name:
		"BODY ARMOR": armor = 100
		"MEDKIT": g.health = mini(100,g.health+60)
		"DINER FOOD":
			g.health = mini(100,g.health+22)
			coffee = 20
		"COFFEE": coffee = 48
		"PARACHUTE":
			if g.riding and g.riding.flying: g.motor_pool.bail(g)
			return
		"LOCKPICKS": unlocked = true
		"HACKING DONGLE":
			if hack_delay>0: return
			for atm: Vector2 in ATMS:
				if atm.distance_to(g.pos)<6:
					g.missions.cash += 180
					hack_delay = 15 if g.life.current==1 else 30
					g.missions.notify(g,"ATM +180")
					return
			chaos = 16
			hack_delay = 13 if g.life.current==1 else 26
			g.missions.notify(g,"SIGNALS OVERRIDDEN")
			return
		"FUEL CAN": ignite(g.pos+g.facing*4)
		"SECURITY JACKET","VALET JACKET":
			disguise = name if name!=disguise else ""
			g.missions.notify(g,name if disguise!="" else "OFF")
			return
	inventory[name] -= 1
	g.missions.notify(g,name)

func menu_key(g: Node,key: Key) -> void:
	if key in [KEY_I,KEY_ESCAPE]: menu = false
	if key in [KEY_UP,KEY_DOWN]: selection = posmod(selection+(1 if key==KEY_DOWN else -1),gear.size())
	if key==KEY_ENTER: use_item(g)
	if key==KEY_T and g.riding:
		var name: String = gear[selection].name
		var bag: Dictionary = g.riding.trunk
		if bag.has(name):
			inventory[name] += int(bag[name])
			bag.erase(name)
		elif inventory[name]>0:
			bag[name] = inventory[name]
			inventory[name] = 0

func draw(hud: Control) -> void:
	var g: Node = hud.game
	hud.panel(Rect2(160,30,320,302),hud.INK)
	hud.font.text(hud,Vector2(185,47),"INVENTORY",hud.GOLD,2)
	for i in gear.size():
		var name: String = gear[i].name
		var y := 84+i*21
		hud.font.text(hud,Vector2(185,y),name,hud.GOLD if i==selection else hud.CREAM)
		var trunk := int(g.riding.trunk.get(name,0)) if g.riding else 0
		hud.font.text(hud,Vector2(400,y),"%d / %d"%[inventory[name],trunk],hud.CREAM)
	hud.font.text(hud,Vector2(185,306),"A  USE   X  TRUNK   B  CLOSE" if hud.game.pad.active else "ENTER   USE     T   TRUNK     I   CLOSE",hud.GOLD)

func police(g: Node,dt: float) -> void:
	if call_time>0:
		call_time -= dt
		if witness.down>0 or jammer>0 or id_car!=g.riding or not is_instance_valid(witness.sprite):
			lose_id(g)
		elif call_time<=0:
			g.wanted.report(incident)
			witness = {}
			incident = 0
	cooldown = maxf(0,cooldown-dt)
	if g.wanted.stars<3:
		spike.hide()
	elif g.riding and not g.riding.flying and g.riding.category!="boat" and not g.wanted.lost_lock:
		var car: Car = g.riding
		if cooldown<=0 and car.velocity.length()>9:
			spike.position = g.ground(car.pos+car.forward()*19)
			spike.rotation.y = car.heading
			spike.show()
			cooldown = 14
		if spike.visible and spike.position.distance_to(car.position)<3.6:
			car.puncture()
			spike.hide()
	if g.wanted.stars>=5 and not g.wanted.lost_lock:
		if not is_instance_valid(chopper):
			chopper = g.spawn("policeheli",g.pos+Vector2(26,0),0)
			chopper.pilot = "air"
			chopper.altitude = 13
		chopper.pos = chopper.pos.move_toward(g.pos+Vector2.from_angle(g.clock)*7,dt*24)
		g.weather.search.show()
		g.weather.search.position = chopper.position
		g.weather.search.look_at(g.ground(g.pos+Vector2.from_angle(g.clock*2)*3))
		rappel -= dt
		if rappel<=0 and chopper.pos.distance_to(g.pos)<10 and g.wanted.units.size()<=g.wanted.stars:
			g.wanted._spawn(g)
			var cop: Dictionary = g.wanted.units[-1]
			cop.out = true
			cop.pos = chopper.pos
			cop.rope = 12.0
			cop.actor.show()
			rappel = 10
	elif is_instance_valid(chopper):
		g.weather.search.hide()
		g.cars.erase(chopper)
		chopper.queue_free()
		chopper = null

func incarcerate(g: Node) -> void:
	if g.riding: g.leave()
	g.wanted.clear(g)
	prison = true
	release = false
	g.health = 100
	g.pos = YARD
	g.player.show()
	g.focus = g.ground(g.pos)
	g.stream.focus(g.pos,true)
	g.missions.notify(g,"PRISON BREAK  /  E AT THE PANEL")

func prison_action(g: Node) -> void:
	if g.pos.distance_to(PANEL)<5:
		release = true
		g.missions.notify(g,"RUN TO THE WEST GATE")
	if release and g.pos.distance_to(EXIT)<6:
		prison = false
		g.wanted.raise_stars(2)
		g.missions.notify(g,"ESCAPED")

func respond(g: Node,dt: float) -> void:
	if not is_instance_valid(response):
		timer -= dt
		if timer>0: return
		timer = 0.4
		assistance = {}
		for car: Car in g.cars:
			if car.pos.distance_to(g.pos)>55: continue
			if car.wreck and car.visible and car!=g.missions.van and (not g.story or car not in [g.story.pickup,g.story.vic,g.story.hauler]) and car.pilot=="":
				assistance = {"kind":"tow","pos":car.pos,"target":car}
				break
		for npc: Dictionary in g.traffic.walkers:
			if npc.down>1 and npc.pos.distance_to(g.pos)<44:
				assistance = {"kind":"ambulance","pos":npc.pos,"target":npc}
				break
		if not fires.is_empty(): assistance = {"kind":"firetruck","pos":fires[0].pos}
		if assistance.is_empty(): return
		response = g.spawn(assistance.kind,assistance.pos+Vector2(12,0),-PI/2)
		response.pilot = "response"
		timer = 9
	timer -= dt
	if response==g.riding:
		response = null
		return
	var pos: Vector2 = assistance.pos
	response.velocity = response.pos.direction_to(pos)*7
	if response.pos.distance_to(pos)<4:
		match assistance.kind:
			"ambulance": assistance.target.down = 0
			"firetruck": quench(pos)
			"tow":
				if is_instance_valid(assistance.target) and assistance.target.wreck:
					assistance.target.pos = Vector2(-990,520)
					assistance.target.hide()
		timer = 0
	if timer<=0 or response.wreck:
		g.cars.erase(response)
		response.queue_free()
		response = null

func update(g: Node,dt: float) -> void:
	for key in ["jammer","stun","coffee","hack_delay","chaos"]:
		if get(key)>0: set(key,maxf(0,get(key)-dt))
	police(g,dt)
	if prison and not release: g.pos = g.pos.clamp(Vector2(468,-1170),Vector2(584,-1030))
	signal_clock += dt
	var stop := fmod(signal_clock,12)>8 and chaos<=0
	if stop!=red:
		red = stop
		for lamp in signals: lamp.mesh = g.effects.cube(Color("ff4050") if red else Color("54ffbc"))
	respond(g,dt)
	for i in range(fires.size()-1,-1,-1):
		var fire := fires[i]
		fire.life -= dt*(1+g.weather.rain)
		if fire.life<=0:
			fires.remove_at(i)
			continue
		if not fire.spread and fire.life<7.8:
			fire.spread = true
			ignite(fire.pos+Vector2.from_angle(g.clock)*2.6)
		if fmod(fire.life,0.12)<dt:
			g.effects.puff(g.ground(fire.pos)+Vector3.UP*0.45,Color("ff7032"),1.05)
			for car: Car in g.cars:
				if car.pos.distance_squared_to(fire.pos)<10: car.damage(3)
			if g.pos.distance_to(fire.pos)<2: g.hurt(2)

func move(g: Node,walk: Vector2,speed: float,dt: float) -> void:
	var next: Vector2 = g.pos+walk*speed*dt
	swim = not g.Island.land(g.pos) and g.motor_pool.air_time<=0
	if swim: next = g.pos+walk*minf(speed,3.1)*dt
	if g.motor_pool.air_time>0:
		g.pos = next
	elif g.Island.land(next):
		g.pos = g.island.resolve(next,0.32,g.pos)
	else:
		g.pos = next.clamp(-Terrain.LIMIT,Terrain.LIMIT)
	swim = not g.Island.land(g.pos) and g.motor_pool.air_time<=0
	if swim:
		stroke -= dt
		if stroke<=0:
			stroke = 0.31
			if walk!=Vector2.ZERO: g.audio.play("splash",-23)
			g.effects.puff(g.ground(g.pos-walk*0.55),Color("cfffff"),0.37)

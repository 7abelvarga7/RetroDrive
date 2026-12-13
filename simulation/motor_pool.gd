extends RefCounted
const Car := preload("res://simulation/car.gd")
const Geometry := preload("res://art/geometry.gd")
const SHOPS := [Vector2(-75,43),Vector2(525,14)]
const MODS := ["ENGINE","TURBO","ARMOR","DRIFT TIRES","HYDRAULICS","ARMORED GLASS","NITRO","PAINT","UNDERGLOW"]
const WRECKS := [Vector2(-72,156),Vector2(130,145),Vector2(212,-84),
	Vector2(562,-348),Vector2(-773,459),Vector2(-1124,-816),Vector2(-1960,800),
	Vector2(-1515,1724),Vector2(1612,735),Vector2(2702,617),Vector2(2065,-217),
	Vector2(512,-1347),Vector2(-90,1851),Vector2(2180,-527),Vector2(3498,670),Vector2(-2402,-921)]
var garage: Array = []
var treasure := 0
var shop := false
var selection := 0
var original := 0.0
var hitch: Car
var tension := 0.0
var loot: Array[MeshInstance3D] = []
var cables := MeshInstance3D.new()
var diving := false
var depth := 0.0
var use_delay := 0.0
var jump_speed := 0.0
var air_time := 0.0
var canopy := MeshInstance3D.new()
var stolen := {}
var underglow := OmniLight3D.new()

func setup(g: Node) -> void:
	for kind: String in g.Fleet.registry:
		var entry: Dictionary = g.Fleet.registry[kind]
		if entry.has("spawn"):
			var p := Vector2(entry.spawn[0],entry.spawn[1])
			g.spawn(kind,p,0,int(entry.style)%8)
	g.spawn("prop",Vector2(-590,-174),PI/2)
	var m := Geometry.new()
	m.box(Vector3.ZERO,Vector3(0.07,0.07,1),Color("493a40"))
	if DisplayServer.get_name()!="headless": cables.mesh = m.build(g.fleet.material)
	cables.hide()
	g.scene.add_child(cables)
	g.scene.add_child(underglow)
	underglow.omni_range = 3
	underglow.light_color = Color("25ffd6")
	underglow.light_energy = 3
	underglow.hide()
	m = Geometry.new()
	m.box(Vector3(0,2.7,0),Vector3(4.5,1,2.3),Color("f66155"),Basis.IDENTITY,Vector2(0.5,0.6))
	for i in [-1,1]:
		m.beam(Vector3(i*2,2.4,0),Vector3.ZERO,0.06,Color.WHITE)
	if DisplayServer.get_name()!="headless": canopy.mesh = m.build(g.fleet.material)
	g.scene.add_child(canopy)
	canopy.hide()
	for p: Vector2 in WRECKS:
		m = Geometry.new()
		m.box(Vector3.ZERO,Vector3(2,0.6,4),Color("48687c"))
		m.box(Vector3.UP,Vector3(1,1,1),Color("ffd35a"))
		var chest := MeshInstance3D.new()
		if DisplayServer.get_name()!="headless": chest.mesh = m.build(g.fleet.material)
		g.scene.add_child(chest)
		chest.position = g.ground(p)-Vector3.UP*4.4
		chest.hide()
		loot.append(chest)

func at_shop(p: Vector2) -> bool:
	for shop_pos: Vector2 in SHOPS:
		if p.distance_to(shop_pos)<7: return true
	return false

func open(g: Node) -> void:
	if not g.riding or not at_shop(g.pos):
		g.missions.notify(g,"DRIVE TO MARI OR METRO CUSTOMS")
		return
	shop = true
	original = g.riding.heading
	g.riding.velocity = Vector2.ZERO
	g.audio.motor(false,0)

# The turntable affects presentation only. The physics heading stays parked.
func preview(g: Node,dt: float) -> void:
	g.riding.rotation.y += dt*0.9
	g.people.drivers(g)
	g.daylight.align_headlights(g)
	g.weather.lamps(g,g.clock)

func snapshot(car: Car) -> Dictionary:
	return {"kind":car.kind,"paint":car.tint,"mods":car.mods.duplicate(),"trunk":car.trunk.duplicate()}

func apply(car: Car,record: Dictionary) -> void:
	car.mods = record.mods.duplicate()
	car.trunk = record.trunk.duplicate()
	car.tint = int(record.paint)
	car.mesh = car.fleet.model(car.kind,car.tint,car.lost)

func shop_key(g: Node,key: Key) -> void:
	var car: Car = g.riding
	if key in [KEY_ESCAPE,KEY_G]:
		car.heading = original
		car.sync()
		preview(g,0)
		shop = false
	elif key in [KEY_UP,KEY_DOWN]:
		selection = posmod(selection+(1 if key==KEY_DOWN else -1),MODS.size())
	elif key == KEY_ENTER:
		var mod: String = MODS[selection]
		var price := 75 if g.life.current==1 else 100
		if g.missions.cash<price or (car.mods.has(mod) and mod!="PAINT"): return
		g.missions.cash -= price
		car.mods[mod] = true
		if mod=="PAINT":
			car.tint = 16+(car.tint+1)%8
			car.mesh = g.fleet.model(car.kind,car.tint,car.lost)
			g.sandbox.lose_id(g)
		store_car(car)

func store_car(car: Car) -> void:
	var record := snapshot(car)
	for i in garage.size():
		if garage[i].kind==car.kind:
			garage[i] = record
			return
	garage.append(record)

func draw(hud: Control) -> void:
	var g: Node = hud.game
	hud.panel(Rect2(14,30,179,291),hud.INK)
	hud.font.text(hud,Vector2(28,45),"METRO CUSTOMS" if g.pos.x>0 else "MARI'S AUTO",hud.GOLD,2)
	for i in MODS.size():
		var label: String = MODS[i]
		var y := 84+i*20
		hud.font.text(hud,Vector2(29,y),label,hud.GOLD if i==selection else hud.CREAM)
		if g.riding.mods.has(label): hud.font.text(hud,Vector2(169,y),"+",hud.GOLD)
	hud.font.text(hud,Vector2(29,268),("$%d  /  A $%d" if g.pad.active else "$%d  /  ENTER $%d")%[g.missions.cash,75 if g.life.current==1 else 100],hud.CREAM)
	hud.font.text(hud,Vector2(29,294),"DPAD    B" if hud.game.pad.active else "UP/DOWN    ESC",hud.GOLD)

func hook(g: Node,car: Car) -> bool:
	if is_instance_valid(hitch):
		hitch = null
		cables.hide()
		return true
	var best := 10.0
	for candidate: Car in g.cars:
		if candidate==car or candidate.pilot!="": continue
		if car.kind=="semi" and candidate.kind not in ["trailer","tanker"]: continue
		var d := candidate.pos.distance_to(car.pos)
		if d<best:
			hitch = candidate
			best = d
	return is_instance_valid(hitch)

func action(g: Node) -> void:
	var car: Car = g.riding
	if not car or use_delay>0: return
	use_delay = 0.45
	match car.kind:
		"tow","semi":
			if g.story and g.story.beat==g.story.Beat.SMASH_GATES and car.kind=="tow":
				for i in 4:
					if car.pos.distance_to(g.story.Props.GATES[i])<6 and not (g.story.broken & (1<<i)):
						g.story.breach(g,i)
						return
			g.missions.notify(g,"HITCH" if hook(g,car) else "NO LOAD IN RANGE")
		"firetruck","brush":
			g.audio.play("spray",-14)
			var target := car.pos+car.forward()*8
			g.sandbox.quench(target)
			for i in 16:
				var v: Vector3 = g.ground(car.forward())*18+Vector3(randf_range(-2,2),2,randf_range(-2,2))
				g.effects.particle(g.effects.cube(Color("65daff")),car.position+Vector3.UP*3,v,0.7,true,Vector3.ONE*0.27)
			for other: Car in g.cars:
				if other.pos.distance_to(target)<7: other.extinguish()
			for npc: Dictionary in g.traffic.walkers:
				if npc.pos.distance_to(target)<6:
					npc.down = 2
					npc.pos += car.forward()*2
		"ambulance","medic","news":
			g.audio.play("siren")
			for npc: Dictionary in g.traffic.walkers:
				if npc.pos.distance_to(car.pos)>13: continue
				if car.kind in ["ambulance","medic"]: npc.down = 0
				else:
					npc.fear = 2
					npc.escape = car.pos.direction_to(npc.pos)
		"submarine": diving = not diving
		"jet":
			var point := car.pos+car.forward()*24
			g.effects.particle(g.effects.cube(Color("ff7523")),car.position,g.ground(car.forward())*60-Vector3.UP*car.altitude*2.5,0.4,false,Vector3.ONE*0.65)
			g.audio.play("boom")
			for other: Car in g.cars:
				if point.distance_to(other.pos)<8: other.damage(120)
			g.wanted.report(45)
		"policeheli":
			g.weather.search.visible = not g.weather.search.visible
		_:
			if car.mods.has("HYDRAULICS") or car.kind=="lowrider":
				g.audio.play("hydraulic",-13)
				car.bounce = 12
			elif car.category in ["bike","quad"]:
				car.pitch = -0.65

func bail(g: Node) -> void:
	var car: Car = g.riding
	var p := car.pos
	air_time = maxf(0.5,car.altitude/4)
	car.altitude = 0
	g.leave()
	g.pos = p
	canopy.show()

func update(g: Node,dt: float) -> void:
	use_delay = maxf(0,use_delay-dt)
	var car: Car = g.riding
	underglow.visible = car != null and car.mods.has("UNDERGLOW")
	if underglow.visible: underglow.position = car.position+Vector3.UP*0.4
	if air_time>0:
		air_time -= dt
		canopy.position = g.ground(g.pos)+Vector3.UP*(air_time*4+1)
		if air_time<=0:
			canopy.hide()
			g.sandbox.swim = not g.Island.land(g.pos)
	if not car or car.kind!="submarine": diving = false
	depth = move_toward(depth,4 if diving else 0,dt*3)
	g.ink.set_shader_parameter("dive",depth/4)
	g.daylight.water.set_shader_parameter("depth_offset",depth*1.25)
	for i in loot.size():
		loot[i].visible = depth>2 and not (treasure & (1<<i))
		if loot[i].visible and g.pos.distance_to(WRECKS[i])<5:
			treasure |= 1<<i
			g.missions.cash += 650
			g.missions.notify(g,"SALVAGE +650")
	if not car:
		hitch = null
		cables.hide()
		return
	if car.kind=="policeheli" and g.weather.search.visible:
		g.weather.search.position = car.position+Vector3.UP*3
		g.weather.search.look_at(g.ground(car.pos+Vector2.from_angle(g.clock)*10))
	if is_instance_valid(hitch):
		var target := car.pos-car.forward()*(car.half_axis+hitch.half_axis+3)
		hitch.pos = hitch.pos.move_toward(target,dt*38)
		hitch.heading = lerp_angle(hitch.heading,car.heading,dt*4)
		hitch.velocity = Vector2.ZERO
		hitch.sync()
		cables.show()
		cables.position = (car.position+hitch.position)*0.5+Vector3.UP
		if car.position.distance_to(hitch.position)>0.2:
			cables.look_at(hitch.position+Vector3.UP)
			cables.scale.z = car.position.distance_to(hitch.position)
	if car.flying: return
	if car.altitude<=0:
		for ramp: Vector2 in g.regions.RAMPS:
			if absf(car.pos.y-ramp.y)<2.6 and absf(car.pos.x-ramp.x)<3 and car.velocity.x>9:
				jump_speed = 9
				car.altitude = 0.1
	if car.altitude>0:
		jump_speed -= dt*16
		car.altitude = maxf(0,car.altitude+jump_speed*dt)

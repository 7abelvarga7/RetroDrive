extends RefCounted
# Keep the original arc's top-level fields so its checkpoint migration stays authoritative.
var path := "user://saves/leonida.json"
var enabled := false
var elapsed := 0.0
var pending := {}
var last_step := -1

func prepare(g: Node) -> void:
	if not g.story or not g.story.save_path.begins_with("user://"): return
	if FileAccess.file_exists(path):
		pending = read(g)
		if pending.is_empty():
			g.missions.notify(g,"SAVE INVALID")
			return
		g.story.save_path = path
	enabled = true

func setup(g: Node) -> void:
	if not enabled: return
	if not pending.is_empty(): apply(g,pending)
	pending = {}
	g.story.save_path = path
	g.story.profile_writer = write.bind(g)

func snapshot(g: Node) -> Dictionary:
	var life: RefCounted = g.life
	var c: RefCounted = g.campaign
	var sim: RefCounted = g.sandbox
	life.remember(g)
	var heroes: Array = life.heroes.duplicate(true)
	for hero: Dictionary in heroes:
		var p: Vector2 = hero.pos
		hero.pos = [p.x,p.y]
	var ride := {}
	if g.riding and g.riding.health>0 and g.story.beat==g.story.Beat.FREE:
		ride = g.motor_pool.snapshot(g.riding)
		ride.merge({"heading":g.riding.heading,"upper":g.riding.upper_deck,"hp":g.riding.health,"height":g.riding.altitude,"flat":g.riding.flat})
		if not g.riding.mods.is_empty(): g.motor_pool.store_car(g.riding)
	return {"version":1,"heroes":heroes,"current":life.current,"owned":life.owned,"defense":life.defense,
		"gps":[life.gps.x,life.gps.y] if life.gps.is_finite() else [],"feed":life.feed,"station":life.station,"districts":life.discovered,"income":life.income,"attacked":life.attacked,
		"fleet":g.motor_pool.garage,"salvage":g.motor_pool.treasure,"ride":ride,
		"inventory":sim.inventory,"disguise":sim.disguise,"coffee":sim.coffee,
		"jail":sim.prison,"release":sim.release,"heat":g.wanted.points,"slot":g.combat.slot,
		"day":g.daylight.seconds,"weather":g.weather.mode,"rooftop":g.layers.roof.is_finite(),
		"campaign":{"index":c.index,"step":c.step,"active":c.active,"approach":c.approach,
			"crew":c.crew,"gear":c.gear,"quiet":c.quiet,"side":c.side,"leg":c.leg,"timer":c.timer}}

func write(arc: Dictionary,g: Node) -> bool:
	var temp := path+".tmp"
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir())!=OK: return false
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if not file: return false
	arc.profile = snapshot(g)
	file.store_string(JSON.stringify(arc))
	file.flush()
	var ok := file.get_error()==OK
	file.close()
	elapsed = 0
	return ok and DirAccess.rename_absolute(temp,path)==OK

func read(g: Node) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not raw is Dictionary or raw.get("v")!=1 or not g.story.Beat.has(raw.get("beat","")): return {}
	if not raw.get("profile") is Dictionary: return {}
	var data: Dictionary = raw.profile
	if data.get("version")!=1 or int(data.get("current",-1)) not in [0,1]: return {}
	for key in ["owned","inventory","campaign","ride"]:
		if not data.get(key) is Dictionary: return {}
	for key in ["heroes","feed","fleet","districts"]:
		if not data.get(key) is Array: return {}
	if data.heroes.size()!=2 or data.feed.is_empty(): return {}
	for h in data.heroes:
		if not h is Dictionary or not h.get("pos") is Array or h.pos.size()!=2: return {}
		if not h.get("skills") is Array or h.skills.size()!=5: return {}
		for key in ["hp","look","hair","armor","id","name"]:
			if not h.has(key): return {}
	var campaign: Dictionary = data.campaign
	var idx := int(campaign.get("index",-1))
	if idx<0 or idx>g.campaign.chapters.size(): return {}
	if idx<g.campaign.chapters.size() and (campaign.get("step",-1)<0 or campaign.step>=g.campaign.chapters[idx].steps.size()): return {}
	if campaign.get("side",-1)>=g.campaign.encounters.size(): return {}
	for car in data.fleet+([data.ride] if not data.ride.is_empty() else []):
		if not car is Dictionary or not g.Fleet.registry.has(car.get("kind","")): return {}
		if not car.get("mods") is Dictionary or not car.get("trunk") is Dictionary or not car.has("paint"): return {}
	return data

func apply(g: Node,data: Dictionary) -> void:
	var life: RefCounted = g.life
	var sim: RefCounted = g.sandbox
	var c: RefCounted = g.campaign
	for i in 2:
		var hero: Dictionary = life.heroes[i]
		var h: Dictionary = data.heroes[i]
		hero.pos = Vector2(h.pos[0],h.pos[1])
		hero.upper = h.get("upper",false)
		var driving := i==int(data.current) and not (data.ride as Dictionary).is_empty()
		if not driving or data.ride.get("height",0)<0.5:
			hero.pos = g.island.safe_return(hero.pos,2.7 if driving else 0.35)
		for key in ["hp","look","hair","armor"]: hero[key] = int(h[key])
		hero.skills = h.skills.duplicate()
	life.current = int(data.current)
	var actor: Dictionary = life.heroes[life.current]
	g.on_flyover = actor.upper
	life.routine = life.heroes[1-life.current].pos
	life.feed = data.feed
	life.owned = data.owned
	life.discovered = data.districts.map(func(id: float) -> int: return int(id))
	if data.get("gps") is Array and data.gps.size()==2 and typeof(data.gps[0]) in [TYPE_FLOAT,TYPE_INT] and typeof(data.gps[1]) in [TYPE_FLOAT,TYPE_INT]:
		life.gps = Vector2(data.gps[0],data.gps[1]).clamp(-g.Terrain.LIMIT,g.Terrain.LIMIT)
	life.station = clampi(int(data.get("station",0)),0,3)
	life.defense = str(data.get("defense",""))
	life.income = float(data.get("income",0))
	life.attacked = int(data.get("attacked",0))
	g.motor_pool.garage = data.fleet
	g.motor_pool.treasure = int(data.get("salvage",0))
	sim.armor = actor.armor
	sim.coffee = float(data.get("coffee",0))
	sim.disguise = str(data.get("disguise",""))
	sim.crouch = false # Stance is a temporary input, including on older saves.
	for item: String in sim.inventory:
		sim.inventory[item] = maxi(0,int(data.inventory.get(item,sim.inventory[item])))
	life.outfit(g)
	g.health = clampi(actor.hp,1,100)
	g.combat.slot = clampi(int(data.get("slot",0)),0,g.Combat.NAMES.size()-1)
	g.combat.page = g.combat.slot/g.Combat.PAGE_SIZE
	g.weather.mode = clampi(int(data.get("weather",0)),0,2)
	if data.get("jail",false):
		sim.incarcerate(g)
		sim.release = data.get("release",false)
	elif g.story.beat==g.story.Beat.FREE:
		g.pos = actor.pos
		g.daylight.seconds = float(data.get("day",550))
		if data.get("rooftop",false):
			for p: Vector2 in g.layers.ROOFS:
				if p.distance_to(g.pos)<16: g.layers.roof = p
		if not data.ride.is_empty(): restore_ride(g,data.ride)
		if data.get("heat",0)>0: g.wanted.report(float(data.heat))
	var state: Dictionary = data.campaign
	for key in ["index","step","approach","crew"]: c.set(key,int(state.get(key,0)))
	for key in ["gear","quiet","active"]: c.set(key,state.get(key,false))
	c.active = c.active and c.available(g)
	if state.get("side",-1)>=0:
		c.contract(g,int(state.side))
		c.timer = float(state.get("timer",240))
		c.leg = clampi(int(state.get("leg",0)),0,c.route.size()-1)

func restore_ride(g: Node,ride: Dictionary) -> void:
	var car: Node
	for candidate: Node in g.cars:
		if candidate.kind==ride.kind and candidate.pilot=="" and candidate.pos.distance_to(g.pos)<3:
			car = candidate
			break
	if not car: car = g.spawn(ride.kind,g.pos,0,int(ride.paint))
	g.motor_pool.apply(car,ride)
	g.atelier.equip(car)
	car.pos = g.pos
	car.heading = float(ride.get("heading",0))
	car.upper_deck = ride.get("upper",absf(cos(car.heading))>0.66 and g.Terrain.flyover(car.pos)>0)
	car.health = float(ride.get("hp",100))
	car.altitude = float(ride.get("height",0))
	car.flat = ride.get("flat",false)
	car.sync()
	g.story._seat(g,car)

func update(g: Node,dt: float) -> void:
	if not enabled: return
	elapsed += dt
	var step: int = g.campaign.index*100+g.campaign.step
	if elapsed>=15 or (last_step>=0 and step!=last_step): g.story.save()
	last_step = step

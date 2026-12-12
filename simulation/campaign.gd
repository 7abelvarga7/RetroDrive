extends RefCounted
const HOME := Vector2(-103,70)
const Language := preload("res://ui/language.gd")
var chapters: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign.json"))
var encounters: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/encounters.json"))
var index := 0
var step := 0
var active := false
var planning := false
var quiet := false
var crew := 0
var approach := -1
var gear := false
var side := -1
var leg := 0
var timer := 0.0
var random_delay := 30.0
var offer := -1
var route: Array[Vector2] = []
var suspect: Node
var victim := {}
var gate := MeshInstance3D.new()

func setup(g: Node) -> void:
	var m := preload("res://art/geometry.gd").new()
	for x in [-2,2]:
		m.box(Vector3(x,1.6,0),Vector3(0.14,3.2,0.14),Color("ffce53"))
	m.box(Vector3(0,3.2,0),Vector3(4,0.2,0.2),Color(0.14,1,0.84,0.07))
	if DisplayServer.get_name()!="headless": gate.mesh = m.build(g.fleet.material)
	gate.hide()
	g.scene.add_child(gate)

func available(g: Node) -> bool:
	return g.story!=null and g.story.beat==g.story.Beat.FREE and index<chapters.size()

func start(g: Node) -> void:
	if not available(g):
		g.missions.notify(g,"FINISH ACT 1" if index<chapters.size() else "CAMPAIGN COMPLETE")
		return
	if side>=0: stop_side(g)
	active = true
	var row: Dictionary = chapters[index]
	g.missions.say(g,[[row.speaker,row.line]])

func point() -> Vector2:
	if side>=0 and leg<route.size(): return route[leg]
	if not active or index>=chapters.size(): return Vector2.INF
	var row: Array = chapters[index].steps[step]
	return Vector2(row[1],row[2])

func title() -> String:
	if side>=0:
		return "%s  %d/%d  %ds"%[Language.get_text(encounters[side][0]),leg+1,route.size(),ceili(timer)]
	var row: Dictionary = chapters[index]
	var target: Array = row.steps[step]
	return Language.get_text("ACT %d / %s / %s")%[row.act,Language.get_text(row.title),Language.get_text(target[0])]

static func payout(gross: int,member: int) -> int:
	return gross*(80 if member==0 else 65)/100

func plan_key(g: Node,key: Key) -> void:
	match key:
		KEY_ESCAPE: planning = false
		KEY_LEFT,KEY_RIGHT: quiet = not quiet
		KEY_UP,KEY_DOWN: crew = 1-crew
		KEY_ENTER:
			planning = false
			if g.life.inside!="": g.life.exit_room(g)
			approach = 1 if quiet else 0
			step = 1
			if not quiet:
				var depot := point()
				var found := false
				for car: Node in g.cars:
					if car.kind=="armored" and car.pos.distance_to(depot)<10 and car.health>0:
						found = true
				if not found: g.spawn("armored",depot,0)
			g.missions.notify(g,"COLLECT A DISGUISE AT THE DEPOT" if quiet else "TAKE THE ARMORED VAN")

func board(hud: Control) -> void:
	hud.panel(Rect2(104,66,432,222),Color("193637"))
	hud.font.text(hud,Vector2(320,85),chapters[index].title,hud.GOLD,2,true)
	hud.font.text(hud,Vector2(320,120),"QUIET  /  VALET PAPERS" if quiet else "LOUD  /  ARMORED VAN",hud.CREAM,1,true)
	hud.font.text(hud,Vector2(320,148),"DEACON   20%" if crew==0 else "MARI   35%   LOWER HEAT",hud.CREAM,1,true)
	hud.font.text(hud,Vector2(320,180),"$%d"%payout(10000*int(chapters[index].heist),crew),hud.GOLD,2,true)
	hud.font.text(hud,Vector2(320,222),"LEFT/RIGHT   PLAN     UP/DOWN   CREW",hud.CREAM,1,true)
	hud.font.text(hud,Vector2(320,254),"ENTER   CONFIRM",hud.GOLD,1,true)

func interact(g: Node) -> bool:
	if not active or g.pos.distance_to(point())>7: return false
	var row: Dictionary = chapters[index]
	var task: String = row.steps[step][3]
	var car: Node = g.riding
	match task:
		"board":
			if not g.life.owned.has("SAFEHOUSE"):
				g.life.purchase(g,"SAFEHOUSE")
				if not g.life.owned.has("SAFEHOUSE"): return true
			planning = true
			return true
		"prep":
			if not quiet and (not car or car.kind!="armored"):
				if not car and g.nearest(): return false
				g.missions.notify(g,"TAKE THE ARMORED VAN")
				return true
			if quiet: g.sandbox.disguise = "VALET JACKET"
			gear = true
		"vault":
			if not gear: return true
			if quiet and (g.sandbox.disguise.is_empty() or not g.sandbox.crouch):
				g.missions.notify(g,"CROUCH IN DISGUISE")
				return true
			if not quiet and (not car or car.kind!="armored"):
				if not car and g.nearest(): return false
				g.missions.notify(g,"TAKE THE ARMORED VAN")
				return true
			g.wanted.raise_stars(maxi(1,(2 if quiet else 5)-crew))
			g.life.post("THE ARCHIVE IS OPEN")
		"escape":
			if not car:
				if g.nearest(): return false
				g.missions.notify(g,"BRING A VEHICLE")
				return true
			g.wanted.clear(g)
		"roof":
			if not g.layers.roof.is_finite(): return false
		"stealth":
			if g.sandbox.disguise.is_empty() and not g.sandbox.crouch:
				g.wanted.raise_stars(2)
				g.missions.notify(g,"USE A DISGUISE OR CROUCH")
				return true
		"plane","boat","air","road","fast","jump":
			var ok := car!=null
			if ok:
				match task:
					"plane": ok = car.flying and car.altitude<1
					"air": ok = car.flying and car.altitude>4
					"boat": ok = car.category=="boat"
					"road": ok = not car.flying and car.category!="boat"
					"fast": ok = car.velocity.length()>12
					"jump": ok = car.altitude>0.15 and not car.flying
			if not ok:
				if not car or (car and car.altitude<0.5): return false
				g.missions.notify(g,task.to_upper())
				return true
	step += 1
	if step>=row.steps.size():
		var pay := payout(10000*int(row.heist),crew) if row.has("heist") else 650
		g.missions.cash += pay
		g.life.post(row.title)
		g.missions.notify(g,"+ $%d"%pay)
		index += 1
		step = 0
		active = false
		approach = -1
		gear = false
		g.wanted.clear(g)
		if index<chapters.size(): start(g)
	else:
		g.missions.notify(g,row.steps[step][3].to_upper())
	return true

func stop_side(g: Node) -> void:
	if is_instance_valid(suspect) and suspect!=g.riding:
		g.cars.erase(suspect)
		suspect.queue_free()
	suspect = null
	victim = {}
	route.clear()
	side = -1
	gate.hide()

func contract(g: Node,id: int) -> void:
	stop_side(g)
	active = false
	offer = -1
	side = id
	leg = 0
	timer = 240
	var row: Array = encounters[id]
	var p := Vector2(row[1],row[2])
	route.append(p)
	match row[3]:
		"taxi","courier": route.append(Vector2(0,-14) if p.x<0 else Vector2(525,14))
		"race":
			var c: Vector2 = g.regions.districts[g.regions.district(p)].center
			route.append_array([c+Vector2(-125,0),c+Vector2(-125,125),c+Vector2(125,125),c+Vector2(125,0)] if p.x>320 or p.y<-800 else [Vector2(-50,0),Vector2(-50,60),Vector2(150,60),p])
		"boat":
			for i in 6:
				var x := p.x-24*(i+1)
				route.append(Vector2(x,g.regions.river(x)))
		"air": route.append_array([Vector2(-576,-174),Vector2(576,0),p])
		"fire": g.sandbox.ignite(p)
		"vigilante": suspect = g.spawn("muscle",p,PI/2,4)
		"medic":
			victim = g.traffic.walkers[17]
			victim.pos = p
			victim.down = timer
	g.missions.notify(g,row[3].to_upper())

func update(g: Node,dt: float) -> void:
	if side<0:
		if active and g.riding and g.pos.distance_to(point())<7:
			var task: String = chapters[index].steps[step][3]
			if (task=="fast" and g.riding.velocity.length()>12) or (task=="jump" and g.riding.altitude>0.15 and not g.riding.flying):
				interact(g)
		random_delay -= dt
		if random_delay<=0 and not active:
			random_delay = 70
			offer = randi()%encounters.size()
			g.life.post(encounters[offer][0])
			g.missions.notify(g,"CHIRP  /  NEW CONTRACT")
		return
	timer -= dt
	if timer<=0:
		stop_side(g)
		g.missions.notify(g,"TIME UP")
		return
	var kind: String = encounters[side][3]
	var d: float = point().distance_to(g.pos)
	gate.position = g.ground(point())
	gate.visible = d<50
	var car: Node = g.riding
	if d>9: return
	match kind:
		"taxi":
			if not car or car.kind!="taxi": return
		"medic":
			if not car or car.kind!="ambulance": return
			victim.down = 0
		"fire":
			if not car or car.kind!="firetruck": return
			g.sandbox.quench(point())
			g.motor_pool.action(g)
		"vigilante":
			if is_instance_valid(suspect) and suspect.health>45: return
		"repair":
			if not car or car.kind!="tow": return
		"race","boat","air":
			if not car: return
			if kind=="air" and (not car.flying or car.altitude<3): return
			if kind=="boat" and car.category!="boat": return
			if kind=="race" and (car.flying or car.category=="boat"): return
			if leg==0: timer = 72 if kind!="air" else 135
	leg += 1
	if leg==route.size():
		g.life.post(encounters[side][0])
		g.missions.cash += 420
		g.missions.notify(g,"+ $420")
		stop_side(g)

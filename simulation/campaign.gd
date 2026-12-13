extends RefCounted
const TASKS := {"board":"PLAN AT THE SAFEHOUSE","prep":"PREP AT THE DEPOT","vault":"ENTER THE VAULT","escape":"DRIVE THROUGH THE EXIT","finish":"DELIVER THE RECORDS","stealth":"CROUCH OR WEAR A DISGUISE","fast":"CROSS AT 44 KM/H","jump":"JUMP THE RAMP TO THE EAST","plane":"LAND THE PLANE","boat":"BRING A BOAT","air":"FLY ABOVE 4 M","road":"BRING A ROAD VEHICLE","meet":"MEET THE CONTACT","roof":"USE THE LIFT ON FOOT"}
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
var passenger: Sprite3D
var last_victim := Vector2.ZERO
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
	passenger = g.people.cast_member(22)
	passenger.hide()
	g.scene.add_child(passenger)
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

func hint() -> String:
	var task: String = chapters[index].steps[step][3]
	if task=="prep" or task=="vault":
		if not quiet: return "TAKE THE ARMORED VAN"
		if task=="vault": return "CROUCH IN DISGUISE"
		return "COLLECT A DISGUISE AT THE DEPOT"
	return TASKS[task]

func restart_job(g: Node) -> void:
	if not active: return
	step = 0
	gear = false
	approach = -1
	var first: Array = chapters[index].steps[0]
	if first[3]=="boat":
		var target := point()
		for craft: Node in g.cars:
			if craft.kind=="airboat" and craft.health>0 and craft.pos.distance_to(target)<20: return
		g.spawn("airboat",target,0,3)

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
	hud.font.text(hud,Vector2(320,254),"A  CONFIRM   B  BACK" if hud.game.pad.active else "ENTER   CONFIRM",hud.GOLD,1,true)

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
				if car or g.nearest(): return false
				g.missions.notify(g,"TAKE THE ARMORED VAN")
				return true
			if quiet:
				g.sandbox.disguise = "VALET JACKET"
				g.sandbox.inventory["VALET JACKET"] = maxi(1,g.sandbox.inventory["VALET JACKET"])
			gear = true
		"vault":
			if not gear: return true
			if quiet and car: return false
			if quiet and (g.sandbox.disguise.is_empty() or not g.sandbox.crouch):
				g.missions.notify(g,"CROUCH IN DISGUISE")
				return true
			if not quiet and (not car or car.kind!="armored"):
				if car or g.nearest(): return false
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
			if car: return false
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
		g.missions.notify(g,hint())
	return true

func stop_side(g: Node) -> void:
	if is_instance_valid(suspect) and suspect!=g.riding:
		g.cars.erase(suspect)
		suspect.queue_free()
	suspect = null
	passenger.hide()
	if not victim.is_empty():
		victim.down = 0
		victim.pos = last_victim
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
	if row.size()>4:
		timer = 900
		var path: PackedVector2Array = g.Terrain.routes[int(row[4])]
		for i in range(30 if row[3]=="race" else 0,path.size()-12,30 if row[3]=="race" else 112):
			route.append(path[i])
		route.append(path[-1])
		g.missions.notify(g,row[0])
		return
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
			last_victim = victim.pos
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
	passenger.visible = d<42 and leg==0 and kind in ["taxi","courier","repair"]
	if passenger.visible: g.People.pose(passenger,point()+Vector2(1,2),Vector2.DOWN,0,g.clock)
	if kind=="fire" and d<40 and fmod(timer,1.5)<dt: g.sandbox.ignite(point())
	if kind=="medic": victim.down = 2
	var car: Node = g.riding
	if d>(28 if kind=="air" else 9): return
	match kind:
		"taxi":
			if not car or car.kind!="taxi" or car.velocity.length()>2: return
			if leg==0: g.missions.notify(g,"PASSENGER ABOARD")
		"medic":
			if not car or car.kind not in ["ambulance","medic"]: return
			victim.down = 0
		"fire":
			if not car or car.kind not in ["firetruck","brush"]: return
			g.sandbox.quench(point())
			g.motor_pool.action(g)
		"vigilante":
			if is_instance_valid(suspect) and suspect.health>45: return
		"repair":
			if not car or car.kind!="tow": return
		"race","boat","air":
			if not car: return
			if kind=="air" and (not car.flying or car.altitude<4): return
			if kind=="boat" and car.category!="boat": return
			if kind=="race" and (car.flying or car.category=="boat"): return
			if leg==0:
				timer = 72 if kind!="air" else 135
				if encounters[side].size()>4:
					var distance := 0.0
					for i in range(1,route.size()): distance += route[i-1].distance_to(route[i])
					timer = 55+distance/(22 if kind=="air" else 13)
	leg += 1
	if leg==route.size():
		g.life.post(encounters[side][0])
		var long_run: bool = encounters[side].size()>4
		g.missions.cash += 1800 if long_run else 420
		g.missions.notify(g,"+ $1800" if long_run else "+ $420")
		stop_side(g)

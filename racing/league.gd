extends RefCounted
# Driver data shares the Grand Prix config. IDs are local slots, never paths.
const Route := preload("res://racing/courses.gd")
const SLOTS := 6
const PLACEMENTS := 5
const Pilot := preload("res://racing/pilot.gd")
const ORIGINAL_CAP := 2000
const POINTS_PER_LEVEL := 10
const CEILING := ORIGINAL_CAP+Pilot.EXTRA*POINTS_PER_LEVEL
const RANKS := [["BRONZE","BRONZ"],["SILVER","EZÜST"],["GOLD","ARANY"],["PLATINUM","PLATINA"],
	["DIAMOND","GYÉMÁNT"],["MASTER","MESTER"],["ELITE","ELIT"],["CHAMPION","BAJNOK"]]
const DISCIPLINES := [["ROAD","ORSZÁGÚT"],["FORMULA","FORMULA"],["RALLY","RALI"]]
const CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789- ÁÉÍÓÖŐÚÜŰ"
var active := 0
var ranked := false
var manual := 99
var casual_count := 3
var slot := 0
var naming := false
var name_edit := ""
var letter := 0
var duplicate := false
var delta := 0
var old_rank := 0
var pending := false
var last_result := 0
var warning := false
var config: ConfigFile

static func section(id: int) -> String:
	return "driver_"+str(id) if id else "grid"

func driver(id: int) -> String:
	if id<=0 or id>SLOTS: return ""
	var value: Variant = config.get_value(section(id),"driver","")
	return value.left(10) if value is String else ""

func number(key: String,id := -1,initial := 0) -> int:
	var value: Variant = config.get_value(section(active if id<0 else id),key,initial)
	return value if value is int else initial

func put(key: String,value: Variant) -> void:
	config.set_value(section(active),key,value)

func points(id := -1) -> int:
	return clampi(number("rating",id,1000),0,CEILING)

static func discipline(index: int) -> int:
	if index in Route.Book.OFF_ROAD: return 2
	return 1 if Route.Book.GRID[index]=="formula" else 0

static func tier(rating: int) -> int:
	return mini(7,rating/250)

static func rank_name(rating: int,lang: int) -> String:
	var name: String = RANKS[tier(rating)][lang]
	return name if tier(rating)==7 else name+" "+["III","II","I"][mini(2,rating%250*3/250)]

static func progress(rating: int) -> float:
	var start := tier(rating)*250
	var stop := CEILING if tier(rating)==RANKS.size()-1 else start+250
	return inverse_lerp(start,stop,rating)

# Preserve the old rating-to-level relationship up to 2,000 points.
# The additional 100 levels extend the Champion range.
static func level_for(rating: int) -> int:
	if rating<=ORIGINAL_CAP:
		return roundi(maxi(0,rating)*float(Pilot.ORIGINAL-1)/ORIGINAL_CAP)
	return mini(Pilot.LEVELS-1,Pilot.ORIGINAL-1+roundi(float(rating-ORIGINAL_CAP)/POINTS_PER_LEVEL))

static func rating_for(level: int) -> float:
	if level<Pilot.ORIGINAL: return level*ORIGINAL_CAP/float(Pilot.ORIGINAL-1)
	return ORIGINAL_CAP+(level+1-Pilot.ORIGINAL)*POINTS_PER_LEVEL

func skill(index: int,id := -1) -> int:
	var bonus := clampi(number("form"+str(discipline(index)),id),-150,150)
	return level_for(points(id)+bonus)

func signin(r: RefCounted,id: int) -> void:
	config = r.config
	active = id if not driver(id).is_empty() else 0
	config.set_value("grid","active",active)
	ranked = false
	pending = false
	warning = false
	manual = clampi(number("skill300")-1,-1,Pilot.LEVELS-1)
	if manual<0: manual = clampi(number("skill200")-1,-1,Pilot.ORIGINAL-1)
	if manual<0:
		# Preserve the old endpoints and place each saved band on the new scale.
		manual = roundi((clampi(number("skill"),1,25)-1)*199.0/24) if number("skill")>0 else 99
	casual_count = clampi(number("opponents",-1,3),0,5)
	r.level = manual
	r.amount = casual_count
	r.ghost.enabled = config.get_value(section(active),"ghost",true)!=false

func open(g: Node,r: RefCounted) -> void:
	config = r.config
	signin(r,number("active",0))
	# A closed game after the green light counts once, just like leaving
	# from pause. No write is needed during the simulation itself.
	if active and number("started")>0:
		pending = true
		finish(r,true)
		warning = true
		r._persist(g)

func create(id: int,label: String) -> bool:
	var clean := label.strip_edges().to_upper()
	if id<1 or id>SLOTS or not driver(id).is_empty() or clean.is_empty() or clean.length()>10: return false
	for ch in clean:
		if not CHARS.contains(ch): return false
	for other in range(1,SLOTS+1):
		if driver(other)==clean: return false
	config.set_value(section(id),"driver",clean)
	return true

func switch_mode(r: RefCounted,on: bool) -> void:
	if ranked==on: return
	if on:
		manual = r.level
		casual_count = r.amount
		r.amount = 5
		r.level = skill(r.choice)
	else:
		r.amount = casual_count
		r.level = manual
	ranked = on
	r._best()

func green(g: Node,r: RefCounted) -> void:
	if not ranked or pending: return
	pending = true
	put("started",r.choice+1)
	r._persist(g)

# Treat each of the five opponents as a head-to-head result. Adjust by
# expected score, margin and a small incident cost. Early races converge
# faster. Track-specific form is capped at fifteen levels either way.
func finish(r: RefCounted,retired := false) -> void:
	if not pending: return
	pending = false
	var track := clampi(number("started")-1,0,Route.NAMES.size()-1)
	put("started",0)
	var total := number("races")
	var current := points()
	old_rank = tier(current)
	var key := "form"+str(discipline(track))
	var strength := current+number(key)
	var place := 6
	var margin := -1.0
	var opponents := skill(track)
	if not retired:
		opponents = r.level
		place = r.standings().find(r.racers[0])+1
		var distance: float = r.route.total*r.laps
		var lead := -1.0
		for row: Dictionary in r.racers:
			if row.id==0: continue
			var relative: float = (r.timer-row.finish)/r.timer if row.finish>0 else row.s/distance-1.0
			lead = maxf(lead,relative)
		margin = clampf(-lead*6.0,-1.0,1.0)
	var expected := 0.0
	for i in 5:
		var rival := rating_for(opponents)+(2-i)*32
		expected += 0.2/(1.0+pow(10,(rival-strength)/380.0))
	var score := (6-place)/5.0
	var scale := 285.0 if total<PLACEMENTS else (125.0 if total<15 else 87.0)
	var change := roundi(scale*(score-expected+0.20*margin))
	if retired: change = -50
	else:
		change -= mini(12,r.resets*4)
		if place==1: change = maxi(4,change)
		if place>=4: change = mini(-3,change)
		if place<=3: change = maxi(2,change)
	var rating := clampi(current+change,0,CEILING)
	delta = rating-current
	last_result = 0 if retired else place
	put("rating",rating)
	put(key,clampi(roundi(number(key)*0.84+change*0.32),-150,150))
	put("races",total+1)
	put("peak",maxi(rating,number("peak",-1,1000)))
	put("wins",number("wins")+int(place==1))
	put("podiums",number("podiums")+int(place<=3))
	put("streak",number("streak")+1 if place==1 else 0)
	put("dnf",number("dnf")+int(retired))
	put("clean",number("clean")+int(not retired and not r.resets and not r.hit_wall))
	var recent := results(active)
	recent.push_front([track,last_result,opponents+1,delta,rating])
	recent.resize(mini(6,recent.size()))
	put("recent",recent)

func results(id: int) -> Array:
	var recent: Variant = config.get_value(section(id),"recent",[])
	var copy := []
	if recent is Array:
		for item: Variant in recent:
			if item is Array and item.size()==5 and item.all(func(n: Variant) -> bool: return n is int) and item[0]>=0 and item[0]<Route.NAMES.size():
				copy.append(item)
	return copy

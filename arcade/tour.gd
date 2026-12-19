extends RefCounted
# The same itinerary drives street navigation, the route preview, race logic
# and the stamp book. All progress is attached to a local Grand Prix driver.
const Route := preload("res://racing/courses.gd")
const Land := preload("res://world/heartland.gd")
enum {PACE,RELAY,BANK,SLALOM,PARK}
const TITLES := ["COAST KICK","KEY LENTO EXPRESS","MANGO MINUTE","RUNWAY 09","TIDAL BASIN",
	"DUST DEVIL","SWAMP FREIGHT","CANOPY RUN","SOLAR ECLIPSE","THE QUARRY",
	"CRANE CHASE","NIGHT MAIL","BIG TOP","BELLA FINALE","FREE PORT"]
const TOUR := ["SOUTH COAST","HIGH COUNTRY","CITY LIGHTS"]
const HUES := [Color("56efd3"),Color("ffb64f"),Color("ff79aa")]
# IDs 10-12 are neighbourhoods in the street grid.
const SITES := [0,10,1,3,8,2,12,5,9,2,6,11,7,4,6]
const RULE := [PACE,RELAY,BANK,SLALOM,PARK, SLALOM,RELAY,BANK,PACE,PARK, PACE,RELAY,SLALOM,BANK,PARK]
const BALL := [0,1,2,4,0,3,2,4,0,2,3,0,1,3,3]
const SECTORS := [9,8,11,10,8,13,9,12,15,10,13,10,14,15,12]
const LAPS := [1,1,1,1,0,1,1,1,2,0,2,1,1,2,0]
const CLUB := [0,2,6]
const MATCHES := [4,6,1]
const GP := 15
const AIR := 18
const PER_PAGE := 5
var slot := 0
var driver := ""
var stamps := 0
var page := 0
var pace := 3
var index := 0
var route: Route
var pin := -1

static func destination(id: int) -> Vector2:
	var site: int = SITES[id]
	return Land.gate(site) if site<10 else Route.pin(site-10,0)

static func place(id: int) -> String:
	var site: int = SITES[id]
	return Route.NAMES[site] if site<10 else Route.CITIES[site-10]

static func road(id: int) -> Route:
	var course := Route.new()
	var site: int = SITES[id]
	if site<10: course.practice(site)
	else:
		var city := site-10
		var pins: Array = [[0,1,2,3,7,11,10,9,8,4],[0,1,2,5,8,7,4,3],[0,1,4,5,8,7,6,3]][city]
		course.streets(city,PackedInt32Array(pins),32.0)
	return course

func pinned(g: Node) -> bool:
	return pin==index and g.life.gps==destination(index)

func sync_driver(g: Node) -> void:
	var r: RefCounted = g.race
	if not r.active and not g.testing and FileAccess.file_exists(r.FILE): r.config.load(r.FILE)
	var id: Variant = r.config.get_value("grid","active",0)
	slot = clampi(id,0,6) if id is int else 0
	var name: Variant = r.config.get_value("driver_"+str(slot),"driver","")
	driver = name.left(10) if name is String else ""
	if driver.is_empty(): slot = 0
	var section := "driver_"+str(slot) if slot else "grid"
	stamps = int(r.config.get_value(section,"tour",0)) & ((1<<21)-1)

func stamp(g: Node,bit: int) -> void:
	if bit<0 or has(bit): return
	stamps |= 1<<bit
	g.race.config.set_value("driver_"+str(slot) if slot else "grid","tour",stamps)
	g.race._persist(g)

func has(bit: int) -> bool:
	return bool(stamps & (1<<bit))

func stars(group: int) -> int:
	var n := int(has(GP+group))+int(has(AIR+group))
	for i in PER_PAGE: n += int(has(group*PER_PAGE+i))
	return n

func select(id: int) -> void:
	index = posmod(id,TITLES.size())
	page = index/PER_PAGE
	route = road(index)

func enter(g: Node,cfg: ConfigFile,from_site := -1) -> void:
	sync_driver(g)
	var id := clampi(int(cfg.get_value("tour",str(slot),0)),0,TITLES.size()-1)
	pace = clampi(int(cfg.get_value("tour","pace"+str(slot),3)),1,7)
	var site: int = from_site if from_site in range(10) else g.stream.venue_id
	if site>=0 and SITES.has(site) and SITES[id]!=site: id = SITES.find(site)
	if from_site<0 and pinned(g): id = pin
	elif from_site<0:
		for i in TITLES.size():
			if g.pos.distance_to(destination(i))<52:
				if destination(id)!=destination(i): id = i
				break
	select(id)

func store(cfg: ConfigFile) -> void:
	cfg.set_value("tour",str(slot),index)
	cfg.set_value("tour","pace"+str(slot),pace)

func key() -> String:
	return "jet-1-%d-%d-%d"%[slot,index,pace if RULE[index]!=PARK else 0]

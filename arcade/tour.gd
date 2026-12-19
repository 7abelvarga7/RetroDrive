extends RefCounted
# The same itinerary drives street navigation, the route preview, race logic
# and the stamp book. All progress is attached to a local Grand Prix driver.
const Route := preload("res://racing/courses.gd")
const Land := preload("res://world/heartland.gd")
enum {PACE,RELAY,BANK,SLALOM,PARK}
const TITLES := ["COAST KICK","KEY LENTO EXPRESS","MANGO MINUTE","RUNWAY 09","TIDAL BASIN",
	"DUST DEVIL","SWAMP FREIGHT","CANOPY RUN","SOLAR ECLIPSE","THE QUARRY",
	"CRANE CHASE","NIGHT MAIL","BIG TOP","BELLA FINALE","FREE PORT","MIDNIGHT CROWN"]
const TOUR := ["SOUTH COAST","HIGH COUNTRY","CITY LIGHTS"]
const HUES := [Color("56efd3"),Color("ffb64f"),Color("ff79aa")]
# IDs 10-12 are neighbourhoods in the street grid.
const SITES := [0,10,1,3,8,2,12,5,9,2,6,11,7,4,6,4]
const RULE := [PACE,RELAY,BANK,SLALOM,PARK, SLALOM,RELAY,BANK,PACE,PARK, PACE,RELAY,SLALOM,BANK,PARK,PACE]
const BALL := [0,1,2,4,0,3,2,4,0,2,3,0,1,3,3,0]
const SECTORS := [9,8,11,10,8,13,9,12,15,10,13,10,14,15,12,18]
const LAPS := [1,1,1,1,0,1,1,1,2,0,2,1,1,2,0,2]
const CLUB := [0,2,6]
const MATCHES := [4,6,1]
const GP := 15
const AIR := 18
const PER_PAGE := 5
const JETS := 15
const CITY := 21
const FINAL := 24
const ORDER := [0,1,21,2,4,18,3,15, 5,22,6,9,7,19,8,16, 10,11,23,14,12,20,13,17, FINAL]
const CITY_PINS := [[0,1,2,3,7,11,10,9,8,4],[0,1,2,5,8,7,4,3],[0,1,4,5,8,7,6,3]]
const RACE_PACE := [0,39,74,108,149,190,224]
const AIR_PACE := [1,5,9,13,17,21,25]
const CITY_NAMES := ["LENTO LIGHTS","GLADES RUN","PORT CIRCUIT"]
const CITY_ORDER := [0,2,1]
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
	if id==JETS:
		# Two long approaches, a switchback across the harbour and the crown.
		course._bake(PackedVector2Array([Vector2.ZERO,Vector2(198,0),Vector2(274,85),Vector2(212,178),
			Vector2(66,178),Vector2(66,278),Vector2(-28,340),Vector2(-122,278),Vector2(-122,164),
			Vector2(-239,211),Vector2(-317,142),Vector2(-219,0)]),54.0)
	elif site<10: course.practice(site)
	else:
		var city := site-10
		var pins: Array = CITY_PINS[city]
		course.streets(city,PackedInt32Array(pins),32.0)
	return course

func pinned(g: Node) -> bool:
	return pin==index and g.life.gps==destination(index)

func sync_driver(g: Node) -> void:
	var r: RefCounted = g.race
	r.load_config(g)
	slot = r.storage.number(r.config,"grid","active",0,0,6)
	var name: Variant = r.config.get_value("driver_"+str(slot),"driver","")
	driver = name.left(10) if name is String else ""
	if driver.is_empty(): slot = 0
	var section := "driver_"+str(slot) if slot else "grid"
	var data: Variant = r.config.get_value(section,"tour",0)
	stamps = data & ((1<<(FINAL+1))-1) if data is int and data>=0 else 0

func stamp(g: Node,bit: int) -> void:
	if bit<0 or bit>FINAL or has(bit) or (bit==FINAL and not unlocked()): return
	stamps |= 1<<bit
	g.race.config.set_value("driver_"+str(slot) if slot else "grid","tour",stamps)
	g.race._persist(g)

func has(bit: int) -> bool:
	return bool(stamps & (1<<bit))

func stars(group: int) -> int:
	var n := int(has(GP+group))+int(has(AIR+group))
	for i in PER_PAGE: n += int(has(group*PER_PAGE+i))
	return n

func unlocked() -> bool:
	return (stamps & ((1<<FINAL)-1))==(1<<FINAL)-1

func total() -> int:
	var n := 0
	for bit: int in ORDER: n += int(has(bit))
	return n

func next_stop(after := -1) -> int:
	for i in ORDER.size():
		var k := posmod(after+1+i,ORDER.size())
		if not has(ORDER[k]) and (k<FINAL or unlocked()): return k
	return FINAL

func crown() -> void:
	index = JETS
	page = 2
	route = road(index)

func select(id: int) -> void:
	index = posmod(id,JETS)
	page = index/PER_PAGE
	route = road(index)

func enter(g: Node,cfg: ConfigFile,from_site := -1) -> void:
	sync_driver(g)
	var id := preload("res://simulation/driver_store.gd").number(cfg,"tour",str(slot),0,0,JETS-1)
	pace = preload("res://simulation/driver_store.gd").number(cfg,"tour","pace"+str(slot),3,1,7)
	var site: int = from_site if from_site in range(10) else g.stream.venue_id
	if site>=0 and SITES.has(site) and SITES[id]!=site: id = SITES.find(site)
	if from_site<0 and pin<JETS and pinned(g): id = pin
	elif from_site<0:
		for i in JETS:
			if g.pos.distance_to(destination(i))<52:
				if destination(id)!=destination(i): id = i
				break
	select(id)

func store(cfg: ConfigFile) -> void:
	if index==JETS: return
	cfg.set_value("tour",str(slot),index)
	cfg.set_value("tour","pace"+str(slot),pace)

func key() -> String:
	return "jet-1-%d-%d-%d"%[slot,index,pace if RULE[index]!=PARK else 0]

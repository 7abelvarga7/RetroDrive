extends RefCounted
# The book launches the existing event controllers. They own the simulation,
# timing, input and records. Only their temporary menu choices are scoped here.
const Tour := preload("res://arcade/tour.gd")
const Jet := preload("res://arcade/rush_board.gd")
const Air := preload("res://arcade/board.gd")
const Save := preload("res://simulation/driver_store.gd")
const Garage := preload("res://arcade/garage.gd")
const INK := Color("111329")
const PANEL := Color("212443")
const SOFT := Color("b8bfde")
const PAPER := Color("fff4df")
const GOLD := Color("ffbf58")
const TEAL := Color("56efd3")
const PINK := Color("ff79aa")
enum {NONE,MODES,PROFILE,SHOP,OPTIONS,STAGE}
enum {BOOK,DRIVE,STREETS,RALLY,GRID,ARENA,BUILD,DRIVERS,SETTINGS,EXIT}
const MENU := [["WORLD TOUR","VILÁGTÚRA"],["TOUR DRIVE","TÚRAÚT"],["DRIVE","VEZETÉS"],["JET RALLY","JET RALLY"],
	["GRAND PRIX","GRAND PRIX"],["AFTERBURN","AFTERBURN"],["GARAGE","GARÁZS"],
	["DRIVERS","PILÓTÁK"],["SETTINGS","BEÁLLÍTÁSOK"],["EXIT","KILÉPÉS"]]
const DESCRIPTIONS := [
	["25 STOPS   /   ONE CHAMPIONSHIP","25 ÁLLOMÁS   /   EGY BAJNOKSÁG"],
	["JUMP AND SHOOT ON THE ISLAND ROADS","UGRÁSOK ÉS LÖVÉSEK A SZIGETEK ÚTJAIN"],
	["EXPLORE THE ISLANDS AND PRACTICE CIRCUITS","FEDEZD FEL A SZIGETEKET ÉS A PÁLYÁKAT"],
	["ROCKET CARS   /   RACES AND FREESTYLE","RAKÉTAAUTÓK   /   VERSENY ÉS SZABAD JÁTÉK"],
	["RANKED   /   CASUAL   /   TRACK BUILDER","RANGLISTA   /   SZABAD   /   PÁLYAÉPÍTŐ"],
	["BALL ARENAS   /   TRAINING AND REPLAYS","ARÉNÁK   /   EDZÉS ÉS VISSZAJÁTSZÁS"],
	["CUSTOMIZE YOUR TOUR CAR","ALAKÍTSD ÁT A TÚRAAUTÓDAT"],
	["SWITCH PROFILES AND REVIEW YOUR STATS","PROFILVÁLTÁS ÉS STATISZTIKÁK"],
	["LANGUAGE   /   DISPLAY   /   MODE 2","NYELV   /   KIJELZŐ   /   MÓD 2"],
	["CLOSE LEONIDA","JÁTÉK BEZÁRÁSA"]]
var active := false
var stage := -1
var origin := NONE
var selection := 0
var item := BOOK
var book := false
var confirm := false
var pace := 3
var slot := -1
var hu := 0
var preview := Garage.new()
const Card := preload("res://ui/tour_card.gd")
var card: Card
var chart: Tour.Route
var snapshot := {}
var pinned := -1
var elapsed := 0.0

func t(en: String,magyar: String) -> String:
	return magyar if hu else en

func detach() -> void:
	origin = NONE
	stage = -1
	snapshot.clear()

func tracking(g: Node) -> bool:
	return pinned>=0 and g.life.gps==Tour.destination(_site(Tour.ORDER[pinned]))

func at_pin(g: Node) -> bool:
	# The street navigator clears the route within five metres of arrival.
	# Keep the event accessible at its gate even after the route disappears.
	if pinned<0 or (g.life.gps.is_finite() and not tracking(g)): return false
	return g.pos.distance_squared_to(Tour.destination(_site(Tour.ORDER[pinned])))<90*90

func pin_title() -> String:
	return t("WORLD TOUR","VILÁGTÚRA")+"   /   "+_name(Tour.ORDER[pinned])

func open(g: Node,keep := false) -> void:
	if active or g.race.active or g.arcade.active or g.atelier.active: return
	var tour: Tour = g.arcade.tour
	tour.sync_driver(g)
	hu = g.Language.selected
	if slot!=tour.slot:
		slot = tour.slot
		pace = Save.number(g.arcade.config,"world","pace"+str(slot),3,1,7)
		selection = tour.next_stop()
		if tracking(g): g.life.gps = Vector2.INF
		pinned = -1
		if g.tour_drive.stop>=0: g.tour_drive.stop = selection
	if not keep:
		item = BOOK
		book = tracking(g) or at_pin(g)
		selection = pinned if book else tour.next_stop()
	active = true
	g.scene.hide()
	confirm = false
	detach()
	g.settings.active = false
	g.hud.map.resize_map(false)
	g.combat.wheel = false
	g._cancel_entry()
	g.view.release()
	g.audio.motor(false,0)
	g.pad.quarantine()
	g.guard_street_input()
	preview.slot = slot
	preview.load_from(g.arcade.config,true)
	if not book: preview.open(g)
	_select(selection)
	g.hud.queue_redraw()

func _close(g: Node,where := NONE) -> void:
	active = false
	g.scene.show()
	origin = where
	preview.close()
	g.pad.quarantine()
	g.guard_street_input()
	if where==NONE:
		if g.tour_drive.driving(g) and g.tour_drive.owner!=slot:
			g.tour_drive.flow.clear()
			g.hot.clear()
			g.tour_drive.rebuild(g)
		g.view.sync_mouse(g)
	g.hud.queue_redraw()

func _launch(g: Node,mode: int) -> void:
	match mode:
		BOOK:
			preview.close()
			book = true
			_select(selection)
		DRIVE: g.tour_drive.request(g,selection)
		STREETS:
			if g.tour_drive.temporary:
				g.Drive.resume_story = true
				g.get_tree().reload_current_scene.call_deferred()
			else: _close(g)
		RALLY,ARENA:
			_close(g,MODES)
			if mode==RALLY: g.arcade.jet(g)
			else: g.arcade.open(g)
		GRID,DRIVERS:
			_close(g,PROFILE if mode==DRIVERS else MODES)
			g.race.open(g)
			if mode==DRIVERS: g.race.drivers.show(g.race)
		BUILD:
			_close(g,SHOP)
			g.arcade.open(g)
			g.arcade.key(g,KEY_F8)
		SETTINGS:
			_close(g,OPTIONS)
			g.settings.selection = 0
			g.settings.handle(g,KEY_ESCAPE)
		EXIT: confirm = true

func _site(bit: int) -> int:
	if bit<Tour.JETS: return bit
	if bit<Tour.AIR: return Tour.SITES.find(Tour.CLUB[bit-Tour.GP])
	if bit<Tour.CITY: return (bit-Tour.AIR)*5+4
	if bit<Tour.FINAL: return Tour.SITES.find(10+Tour.CITY_ORDER[bit-Tour.CITY])
	return Tour.JETS

func _select(i: int) -> void:
	selection = posmod(i,Tour.ORDER.size())
	var bit: int = Tour.ORDER[selection]
	chart = null
	card = null
	if not book: return
	if bit>=Tour.GP and bit<Tour.AIR:
		chart = Tour.Route.new()
		chart.venue(Tour.CLUB[bit-Tour.GP])
	elif bit>=Tour.CITY and bit<Tour.FINAL:
		var city: int = Tour.CITY_ORDER[bit-Tour.CITY]
		chart = Tour.Route.new()
		chart.streets(city,PackedInt32Array(Tour.CITY_PINS[city]))
	elif (bit<Tour.GP or bit==Tour.FINAL) and Tour.RULE[_site(bit)]!=Tour.PARK: chart = Tour.road(_site(bit))
	card = Card.new(bit,_site(bit),chart,hu)

func _fixed(bit: int) -> bool:
	return (bit<Tour.GP and Tour.RULE[bit]==Tour.PARK) or bit==Tour.AIR+1

func _navigate(g: Node) -> void:
	var bit: int = Tour.ORDER[selection]
	if bit==Tour.FINAL and not g.arcade.tour.unlocked(): return
	pinned = selection
	var id := _site(bit)
	# A street race and a rally can share a gate. Keep the book's exact
	# event on the map and in the active car without moving the player.
	if g.tour_drive.stop>=0: g.tour_drive.stop = selection
	g.arcade.tour.pin = -1
	if id<Tour.JETS: g.arcade.tour.select(id)
	g.life.gps = Tour.destination(id)
	_close(g)

func start(g: Node) -> void:
	var a: RefCounted = g.arcade
	var r: RefCounted = g.race
	var bit: int = Tour.ORDER[selection]
	if bit==Tour.FINAL and not a.tour.unlocked(): return
	stage = bit
	_close(g,STAGE)
	if bit<Tour.GP or bit==Tour.FINAL or (bit>=Tour.AIR and bit<Tour.CITY):
		snapshot = {"choice":a.choice,"level":a.level,"kind":a.kind}
		a.open(g)
		if bit>=Tour.AIR and bit<Tour.CITY:
			a.choice = Tour.MATCHES[bit-Tour.AIR]
			a.level = Tour.AIR_PACE[pace-1]
		else:
			a.jet(g)
			if bit==Tour.FINAL: a.tour.crown()
			else: a.tour.select(bit)
			a.tour.pace = pace
		a.start(g)
	else:
		snapshot = {"choice":r.choice,"model":r.model,"laps":r.laps,"town":r.town,"nodes":r.nodes.duplicate(),"amount":r.amount,"level":r.level}
		r.open(g)
		r.model = r.GARAGE.size()
		r.shore_build = preview.live
		r.amount = 3 if bit>=Tour.CITY else 5
		r.laps = 1
		r.level = Tour.RACE_PACE[pace-1]
		if bit>=Tour.CITY:
			r.town = Tour.CITY_ORDER[bit-Tour.CITY]
			r.choice = Tour.Route.NAMES.size()+r.town
			r.nodes = PackedInt32Array(Tour.CITY_PINS[r.town])
			r.route = Tour.Route.new()
			r.route.streets(r.town,r.nodes)
			r._best()
		else:
			r.choice = Tour.CLUB[bit-Tour.GP]
			r._preview()
		r.start(g)
	watch(g)

func can_advance(g: Node) -> bool:
	if stage<0 or not g.arcade.tour.has(stage): return false
	var a: RefCounted = g.arcade
	return g.race.state==g.race.FINISH or a.state==a.RESULT or (a.state==a.PAUSED and a.run.rush and a.run.rush.park)

func advance(g: Node) -> void:
	if not can_advance(g) or (g.arcade.state==g.arcade.RESULT and g.arcade.result_time<0.42): return
	var last := stage==Tour.FINAL
	var road: bool = g.tour_drive.from_road
	var next: int = g.arcade.tour.next_stop(selection)
	_return(g)
	if road:
		if not last: g.tour_drive.travel(g,next)
		return
	if last:
		g.audio.play("ui",-14,1.45)
		return
	_select(next)
	start(g)

func _return(g: Node) -> void:
	var a: RefCounted = g.arcade
	var r: RefCounted = g.race
	if a.active: a.leave(g)
	if r.site: r.leave(g)
	r.state = r.OFF
	if origin==STAGE:
		var session: RefCounted = r if snapshot.has("laps") else a
		for k in snapshot: session.set(k,snapshot[k])
		if session==r: r.shore_build = a.garage.live
	var back: bool = g.tour_drive.from_road
	var service: bool = origin==SHOP and g.tour_drive.stop>=0 and g.riding==g.tour_drive.car
	g.tour_drive.from_road = false
	open(g,true)
	if back or service:
		_close(g)
		if service: g.tour_drive.rebuild(g)
		g.view.sync_mouse(g)

func watch(g: Node) -> void:
	if origin==NONE or active or g.atelier.active or g.settings.running: return
	if origin in [PROFILE,STAGE] and g.race.state==g.race.HUB:
		_return(g)
	elif origin in [SHOP,STAGE] and g.arcade.state==g.arcade.HUB:
		_return(g)
	elif not g.arcade.active and not g.race.active and not g.settings.active:
		_return(g)

func button(g: Node,id: int) -> void:
	if not book and not confirm and id==JOY_BUTTON_RIGHT_SHOULDER:
		key(g,KEY_F7)
		return
	var mapping := {JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_START:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,
		JOY_BUTTON_X:KEY_F8,JOY_BUTTON_Y:KEY_N,JOY_BUTTON_LEFT_STICK:KEY_F5,JOY_BUTTON_BACK:KEY_F2,
		JOY_BUTTON_LEFT_SHOULDER:KEY_Q,JOY_BUTTON_RIGHT_SHOULDER:KEY_E,JOY_BUTTON_RIGHT_STICK:KEY_M}
	if g.pad.ARROWS.has(id): key(g,g.pad.ARROWS[id])
	elif mapping.has(id): key(g,mapping[id])

func key(g: Node,k: Key) -> void:
	if not active: return
	g.audio.play("ui",-21)
	if confirm:
		if k in [KEY_ENTER,KEY_KP_ENTER]:
			if g.story and g.progress.enabled and g.outcome.is_empty(): g.story.save()
			if not g.testing: g.get_tree().quit()
		confirm = false
		return
	if k in [KEY_ESCAPE,KEY_BACKSPACE,KEY_F12]:
		if book:
			book = false
			preview.open(g)
		else: _close(g)
	elif k==KEY_F7:
		g.pad.quarantine()
		g.pad.layout.start_pedals()
	elif k==KEY_F5: g.tour_drive.request(g,selection)
	elif k==KEY_F8: _launch(g,BUILD)
	elif k==KEY_F2: _launch(g,DRIVERS)
	elif k==KEY_N:
		book = true
		_select(g.arcade.tour.next_stop())
		start(g)
	elif k in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
		var move := 1 if k in [KEY_DOWN,KEY_S] else -1
		if book: _select(selection+move)
		else: item = posmod(item+move,MENU.size())
	elif k in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]:
		if book: start(g)
		else: _launch(g,item)
	elif book:
		if k in [KEY_Q,KEY_PAGEUP,KEY_E,KEY_PAGEDOWN]:
			_select(posmod(selection/8+(-1 if k in [KEY_Q,KEY_PAGEUP] else 1),4)*8)
		elif k in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:
			if _fixed(Tour.ORDER[selection]): return
			pace = clampi(pace+(-1 if k in [KEY_LEFT,KEY_A] else 1),1,7)
			g.arcade.config.set_value("world","pace"+str(slot),pace)
			g.arcade._save(g)
		elif k==KEY_M: _navigate(g)

func input(g: Node,event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		key(g,event.keycode)
		return
	if not event is InputEventMouse: return
	var p: Vector2 = g.pixels.get_mouse_position()/g.view.factor
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			key(g,KEY_ESCAPE)
			return
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			key(g,KEY_UP if event.button_index==MOUSE_BUTTON_WHEEL_UP else KEY_DOWN)
			return
	if confirm:
		if click: key(g,KEY_ENTER if Rect2(192,182,124,39).has_point(p) else KEY_ESCAPE)
		return
	if click and p.y<39 and p.x>440: key(g,KEY_F2)
	elif not book:
		if click and Rect2(99,41,146,29).has_point(p): key(g,KEY_F7)
		elif Rect2(23,72,230,240).has_point(p):
			item = int(p.y-72)/24
			if click: key(g,KEY_ENTER)
		elif click and Rect2(272,249,335,50).has_point(p): key(g,KEY_F8)
	elif click and p.y>=325: key(g,KEY_ESCAPE)
	elif click and p.y>=43 and p.y<73: _select(clampi(int(p.x-20)/150,0,3)*8)
	elif Rect2(21,83,265,224).has_point(p):
		var idx := selection/8*8+int(p.y-83)/28
		if idx<=Tour.FINAL:
			if selection!=idx: _select(idx)
			if click: key(g,KEY_ENTER)
	elif click and p.x>=300:
		if p.y>=276:
			if p.x<415: key(g,KEY_F8)
			elif p.x<507: key(g,KEY_M)
			else: key(g,KEY_ENTER)
		elif p.y>=242: key(g,KEY_LEFT if p.x<462 else KEY_RIGHT)

func tick(g: Node,dt: float) -> void:
	elapsed += dt
	if preview.view: preview.tick(g,dt)

func prompt(g: Node,pad: bool,pause := false) -> String:
	var go := ("X" if pad else "R") if pause else ("A" if pad else "ENTER")
	go += t("  RETRY    ","  ÚJRA    ")
	if can_advance(g):
		var next := _name(Tour.ORDER[g.arcade.tour.next_stop(selection)])
		if stage==Tour.FINAL: next = t("CHAMPION","BAJNOK")
		go += ("Y" if pad else "N")+"  "+next+"    "
	return go+("B" if pad else ("BACKSPACE" if pause else "ESC"))+t("  TOUR","  TÚRA")

func _name(bit: int) -> String:
	if bit<Tour.GP or bit==Tour.FINAL: return Tour.TITLES[_site(bit)]
	if bit<Tour.AIR: return Tour.Route.NAMES[Tour.CLUB[bit-Tour.GP]]
	if bit<Tour.CITY: return Air.Match.TITLES[Tour.MATCHES[bit-Tour.AIR]]
	return Tour.CITY_NAMES[bit-Tour.CITY]

func _type(bit: int) -> String:
	if bit==Tour.FINAL: return t("GRAND FINAL","NAGYDÖNTŐ")
	if bit<Tour.GP: return Jet.RULES[Tour.RULE[bit]][hu]
	if bit<Tour.AIR: return "GRAND PRIX"
	if bit<Tour.CITY: return t("ARENA","ARÉNA")
	return t("STREET RACE","UTCAI VERSENY")

func _goal(bit: int) -> String:
	if bit==Tour.FINAL: return t("Beat the rival. Two laps, five balls.","Győzd le a riválist. Két kör, öt labda.")
	if bit<Tour.GP:
		if Tour.RULE[bit]==Tour.PARK: return t("Score 1000 in freestyle. Pause to leave.","Érj el 1000 pontot. Kilépés a szünetből.")
		return Jet.BRIEF[Tour.RULE[bit]][hu]
	if bit>=Tour.AIR and bit<Tour.CITY: return Air.GOALS[Tour.MATCHES[bit-Tour.AIR]][hu]
	return t("Finish in the top three in one lap.","Egy kör alatt végezz a dobogón.")

func _text(h: Control,x: int,y: int,s: String,color := PAPER,k := 1,center := false) -> void:
	h.font.text(h,Vector2(x,y),s,color,k,center)

func _rect(h: Control,x: int,y: int,w: int,height: int,color: Color) -> void:
	h.draw_rect(Rect2(x,y,w,height),color)

func _bay(h: Control) -> void:
	# Banded twilight, a striped sun reflected across the inlet, bridge
	# cables and two depth layers of illuminated waterfront.
	for y in range(38,188,3):
		var f := float(y-38)/150
		var c := Color("39316b").lerp(Color("f76387"),minf(1,f*1.52))
		_rect(h,223,y,417,3,c.lerp(GOLD,maxf(0,(f-0.65)/0.35)))
	for y in range(-47,48):
		if y>0 and (y%8)<int(y/13)+1: continue
		var w := roundi(sqrt(2304-y*y))
		_rect(h,492-w,109+y,w*2,1,Color("fff1a3").lerp(Color("ff9856"),(y+48)/96.0))
	for j in 2:
		var col := [Color("935078"),Color("49385e")][j] as Color
		for i in 35:
			var x := 224+i*12+j*4
			var y := 144+15*j-((i*479+j*51)%41)
			if i in range(17,26): y += 16
			_rect(h,x,y,10+(i%6),183-y,col)
			if i%4==0: _rect(h,x+4,y-8,2,9,col)
			for k in range(4,177-y,6):
				if k%7>1: _rect(h,x+2+(k%2)*2,y+k,4,2,Color("ffb977") if (k+i)%3 else PINK)
	_rect(h,226,180,414,66,Color("423969"))
	for i in 95:
		_rect(h,248+(i*137+int(elapsed*3))%382,182+(i*53)%48,8+i%17,1,Color("635086"))
	for i in 13:
		_rect(h,455+(i*43)%31,181+i*3,39-i*2,1,Color("ff937e").lerp(Color("483767"),i/13.0))
	for x in [323,592]:
		_rect(h,x-3,104,7,90,INK)
		_rect(h,x-2,100,4,3,PINK)
		for j in range(-7,8):
			h.draw_line(Vector2(x,111),Vector2(x+j*13,165),INK,1)
	_rect(h,225,164,421,5,INK)
	_rect(h,225,163,421,1,GOLD)
	h.draw_colored_polygon(PackedVector2Array([Vector2(220,220),Vector2(640,212),Vector2(640,329),Vector2(220,329)]),PANEL)
	for j in 4:
		h.draw_line(Vector2(369+j*69,216),Vector2(230+j*130,307),Color("37365a"),2)
	_rect(h,0,38,245,290,INK)
	h.draw_colored_polygon(PackedVector2Array([Vector2(244,38),Vector2(279,38),Vector2(244,294)]),INK)
	if preview.view and DisplayServer.get_name()!="headless":
		h.draw_texture_rect(preview.view.get_texture(),Rect2(267,61,356,223),false)

func _bar(h: Control,x: int,y: int,tour: Tour) -> void:
	for i in Tour.ORDER.size():
		var ink: Color = GOLD if i==Tour.FINAL else Tour.HUES[i/8]
		_rect(h,x+12*i,y,9,5,ink if tour.has(Tour.ORDER[i]) else Color("444866"))

func draw(h: Control) -> void:
	var g: Node = h.game
	var pad: bool = g.pad.active
	var tour: Tour = g.arcade.tour
	_rect(h,0,0,640,360,INK)
	if g.pad.layout.configuring():
		g.pad.layout.draw(h)
		return
	if not book: _bay(h)
	for i in 3:
		var x := 21+i*8
		h.draw_line(Vector2(x,25),Vector2(x+5,10),[TEAL,GOLD,PINK][i],5)
	_text(h,58,11,"LEONIDA",PAPER,2)
	_text(h,168,15,t("WORLD TOUR","VILÁGTÚRA") if book else "THE WEIGHT OF NO CHAINS",TEAL)
	var driver := tour.driver if slot else t("GUEST","VENDÉG")
	_text(h,447,15,("VIEW" if pad else "F2")+"  "+driver,GOLD)
	_text(h,570,15,"%02d/25"%tour.total(),PAPER)
	if book: _draw_book(h,tour,pad)
	else:
		_text(h,27,53,t("TOUR HQ","KÖZPONT"),SOFT)
		_text(h,106,53,"F7 / RB  "+t("LT + CAMERA","LT + KAMERA"),GOLD)
		for i in MENU.size():
			var y := 72+i*24
			if item==i:
				_rect(h,21,y,221,23,TEAL)
				_rect(h,17,y,3,24,TEAL)
				_text(h,219,y+5,">",INK,2)
			_text(h,30,y+8,"%02d"%(i+1),INK if item==i else SOFT)
			var label: String = MENU[i][hu]
			if i==STREETS: label = t("FREE DRIVE","SZABAD VEZETÉS") if g.family and not g.tour_drive.temporary else t("STORY","TÖRTÉNET")
			_text(h,58 if label.length()<14 else 47,y+5,label,INK if item==i else PAPER,2)
		_rect(h,276,255,339,65,INK)
		_rect(h,276,255,4,65,TEAL)
		_text(h,298,265,("X" if pad else "F8")+"  "+str(preview.live.spec[1]).to_upper(),TEAL)
		var caption: String = DESCRIPTIONS[item][hu]
		if item==BOOK:
			if tour.has(Tour.FINAL): caption = t("WORLD CHAMPION   /   ICE TRAIL","VILÁGBAJNOK   /   JÉGCSÍK")
			elif tour.total(): caption = t("NEXT   /   ","KÖVETKEZŐ   /   ")+_name(Tour.ORDER[tour.next_stop()])
		_text(h,298,282,caption,PAPER)
		_bar(h,298,302,tour)
		var footer := ("A  SELECT    L3  TOUR DRIVE    Y  CONTINUE    X  GARAGE    B  DRIVE" if pad else "ENTER  SELECT    F5  TOUR DRIVE    N  CONTINUE    F8  GARAGE    ESC  DRIVE")
		if hu: footer = "A  INDÍTÁS    L3  TÚRAÚT    Y  TOVÁBB    X  GARÁZS    B  VEZETÉS" if pad else "ENTER  INDÍTÁS    F5  TÚRAÚT    N  TOVÁBB    F8  GARÁZS    ESC  VEZETÉS"
		_text(h,320,340,footer,PAPER,1,true)
	if g.arcade.storage.restored or g.race.storage.restored:
		_rect(h,0,327,640,33,INK)
		_text(h,320,340,t("SAVE RESTORED FROM BACKUP","MENTÉS VISSZAÁLLÍTVA"),GOLD,1,true)
	if g.arcade.save_error or g.race.save_error:
		_rect(h,0,327,640,33,INK)
		_text(h,320,340,t("SAVE FAILED   /   PROGRESS IS TEMPORARY","SIKERTELEN MENTÉS   /   IDEIGLENES HALADÁS"),PINK,1,true)
	if confirm:
		_rect(h,0,0,640,360,Color("0c0b21c9"))
		_rect(h,173,129,294,103,PANEL)
		_rect(h,173,129,294,3,GOLD)
		_text(h,320,151,t("EXIT LEONIDA?","KILÉPSZ?"),PAPER,2,true)
		_rect(h,192,182,124,39,GOLD)
		_text(h,254,198,("A" if pad else "ENTER")+t("  EXIT","  KILÉPÉS"),INK,1,true)
		_text(h,381,198,("B" if pad else "ESC")+t("  CANCEL","  MÉGSE"),PAPER,1,true)

func _draw_book(h: Control,tour: Tour,pad: bool) -> void:
	var page := selection/8
	var bit: int = Tour.ORDER[selection]
	var accent: Color = Tour.HUES[page] if page<3 else GOLD
	var locked := bit==Tour.FINAL and not tour.unlocked()
	for i in 4:
		var name: String = Tour.TOUR[i] if i<3 else t("THE CROWN","KORONA")
		var x := 20+150*i
		_rect(h,x,43,146,28,accent if page==i else PANEL)
		_text(h,x+73,54,name,INK if i==page else SOFT,1,true)
	for i in mini(8,Tour.ORDER.size()-8*page):
		var idx := 8*page+i
		var id: int = Tour.ORDER[idx]
		var y := 83+28*i
		var tint := INK if idx==selection else PAPER
		_rect(h,21,y,265,25,accent if idx==selection else PANEL)
		_text(h,30,y+9,"%02d"%(idx+1),tint)
		_text(h,53,y+9,_name(id),tint)
		_text(h,174,y+9,_type(id),INK if idx==selection else SOFT)
		_rect(h,266,y+8,9,9,INK)
		if tour.has(id): _rect(h,268,y+10,5,5,accent)
	if page==3:
		_text(h,154,134,t("CHAMPION","BAJNOK") if tour.has(bit) else t("TOUR FINAL","DÖNTŐ"),GOLD,2,true)
		_text(h,154,165,t("Collect all 24 stamps","Gyűjts 24 pecsétet") if locked else t("All districts clear","Minden régió kész"),PAPER,1,true)
		if tour.has(bit):
			_text(h,154,283,t("ICE TRAIL UNLOCKED","JÉGCSÍK FELOLDVA"),TEAL,1,true)
		for i in 3:
			_text(h,42,197+i*33,Tour.TOUR[i],Tour.HUES[i])
			for j in 8: _rect(h,140+j*16,197+i*33,12,8,Tour.HUES[i] if tour.has(Tour.ORDER[i*8+j]) else PANEL)
	_rect(h,299,83,319,222,PANEL)
	_rect(h,299,83,319,3,accent)
	_text(h,459,98,_name(bit),PAPER,2,true)
	_text(h,459,120,_type(bit)+"   /   "+Tour.place(_site(bit)),accent,1,true)
	if card: card.draw(h,accent,elapsed)
	_text(h,459,223,_goal(bit),PAPER,1,true)
	var fixed := _fixed(bit)
	var speed := t("FIXED CHALLENGE","RÖGZÍTETT FELADAT") if fixed else "<    "+t("PACE","TEMPÓ")+"   %d/7   "%pace+str(Jet.LEVEL[pace-1])+"    >"
	_text(h,459,251,speed,GOLD,1,true)
	_text(h,359,286,("X" if pad else "F8")+t("  GARAGE","  GARÁZS"),PAPER,1,true)
	_text(h,460,286,("R3" if pad else "M")+"  GPS",SOFT if locked else PAPER,1,true)
	_rect(h,509,276,109,29,SOFT if locked else accent)
	_text(h,563,286,t("LOCKED","ZÁRVA") if locked else ("A" if pad else "ENTER")+t("  START","  RAJT"),INK,1,true)
	_bar(h,306,314,tour)
	var help := "L3  TOUR DRIVE   LB RB  REGION   DPAD  EVENT / PACE   Y  CONTINUE   B  HQ" if pad else "F5  TOUR DRIVE   Q E  REGION   ARROWS  EVENT / PACE   N  CONTINUE   ESC  HQ"
	if hu: help = "L3  TÚRAÚT   LB RB  RÉGIÓ   DPAD  FUTAM / TEMPÓ   Y  TOVÁBB   B  MENÜ" if pad else "F5  TÚRAÚT   Q E  RÉGIÓ   NYILAK  FUTAM / TEMPÓ   N  TOVÁBB   ESC  MENÜ"
	_text(h,320,340,help,PAPER,1,true)

extends RefCounted
const Language := preload("res://ui/language.gd")
const Route := preload("res://racing/courses.gd")
const DARK := Color("18172e")
const PANEL := Color("282544")
const MINT := Color("5ee3cc")
const PINK := Color("fa6598")
const WHITE := Color("fff3dc")
const GOLD := Color("ffbf52")

static func words(en: String,hu: String) -> String:
	return hu if Language.selected==1 else en

static func clock(t: float) -> String:
	var cs := roundi(t*100)
	return "%02d:%02d.%02d"%[cs/6000,cs/100%60,cs%100]

static func location(city: int,i: int) -> Vector2:
	var n := Route.cols(city)
	return Vector2(220+(i%n-(n-1)*0.5)*104,175+(i/n-1)*82)

func _text(h: Control,x: float,y: float,s: String,c := WHITE,scale := 1,center := false) -> void:
	h.font.text(h,Vector2(x,y),s,c,scale,center)

func _chart(h: Control,r: RefCounted,rect: Rect2,large: bool) -> void:
	var track: Route = r.route
	if track.total<=0: return
	var fit := rect.size/track.bounds.size
	var scale := minf(fit.x,fit.y)
	var origin := rect.get_center()-track.bounds.get_center()*scale
	var line := PackedVector2Array()
	# Keep points closer than two screen pixels on long courses. Colour
	# mixed sections to match the elevation strip and the road surface.
	var spacing := maxi(1,floori(1.75/(scale*track.step)))
	var colors := PackedColorArray()
	for i in range(0,track.points.size(),spacing):
		line.append(origin+track.points[i]*scale)
		if track.competition:
			var surface := track.surfaces[i]
			colors.append(_surface_color(surface))
	line.append(line[0])
	h.draw_polyline(line,DARK,9 if large else 5)
	if colors.is_empty(): h.draw_polyline(line,MINT,4 if large else 2)
	else:
		colors.append(colors[0])
		h.draw_polyline_colors(line,colors,4 if large else 2)
	if large:
		if track.competition:
			for i: int in track.conditions.ramps:
				var p := origin+track.points[i]*scale
				h.draw_circle(p,2.4,PINK)
		h.draw_circle(line[0],6,DARK)
		h.draw_circle(line[0],4,GOLD)
		var d := track.dir(0)
		var n := d.orthogonal()
		var p := line[0]+d*11
		h.draw_colored_polygon(PackedVector2Array([p+d*6,p+n*4,p-n*4]),WHITE)
	else:
		if r.amount==0 and r.ghost.visible:
			var shade: Vector2 = origin+r.ghost.pin*scale
			h.draw_circle(shade,4.0,DARK)
			h.draw_circle(shade,2.7,WHITE)
		for i in range(r.racers.size()-1,-1,-1):
			var row: Dictionary = r.racers[i]
			if row.finish>0: continue
			var dot: Vector2 = origin+row.car.pos*scale
			h.draw_circle(dot,4.5,DARK)
			h.draw_circle(dot,3 if i else 4,PINK if i else GOLD)

func _surface_color(surface: int) -> Color:
	if surface==Route.Book.TARMAC: return MINT
	if surface==Route.Book.WET: return Color("698cff")
	return Color(Route.Book.ROAD[surface]).lightened(0.35)

func _grid(h: Control,area: Rect2,accent: Color) -> void:
	for i in 12:
		var y := area.position.y+floorf(area.size.y*i/12)
		var lower := area.position.y+floorf(area.size.y*(i+1)/12)
		h.draw_rect(Rect2(area.position.x,y,area.size.x,lower-y),PANEL.lerp(accent,0.023+i*0.012))
	var wire := PANEL.lerp(accent,0.22)
	for i in range(1,14):
		var x := area.position.x+roundf(area.size.x*i/14)
		h.draw_line(Vector2(x,area.position.y),Vector2(x,area.end.y),wire)
	for i in range(1,9):
		var y := area.position.y+roundf(area.size.y*i/9)
		h.draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),wire)

func _editor(h: Control,r: RefCounted,pad: bool) -> void:
	var tint: Color = [MINT,Color("ff966e"),Color("92d36b")][r.town]
	_grid(h,Rect2(18,56,407,238),tint)
	var n := Route.cols(r.town)
	# City blocks between the selectable road segments.
	for row in 2:
		for col in n-1:
			var start := location(r.town,row*n+col)+Vector2(12,12)
			h.draw_rect(Rect2(start,Vector2(80,58)),Color("262643"))
			for j in 6:
				var p := start+Vector2(4+j%3*25,4+j/3*27)
				var stamp := posmod(hash(Vector2i(col*10+row,r.town*10+j)),6)
				if stamp==0:
					h.draw_rect(Rect2(p,Vector2(20,21)),Color("355052"))
					for k in 3: h.draw_circle(p+Vector2(5+5*k,5+5*k),3,Color("47746c"))
				else:
					h.draw_rect(Rect2(p,Vector2(20,18)),Color("3b3853"))
					h.draw_rect(Rect2(p+Vector2(1,1),Vector2(18,4+stamp*2)),PANEL.lerp(tint,0.19))
					h.draw_rect(Rect2(p+Vector2(2,2),Vector2(4,3)),Color("706480"))
	for i in 3:
		h.draw_line(location(r.town,i*n),location(r.town,i*n+n-1),Color("675c7b"),12)
	for i in n: h.draw_line(location(r.town,i),location(r.town,2*n+i),Color("675c7b"),12)
	for i in r.nodes.size():
		if i: h.draw_line(location(r.town,r.nodes[i-1]),location(r.town,r.nodes[i]),MINT,6)
	if Route.valid(r.town,r.nodes):
		h.draw_dashed_line(location(r.town,r.nodes[-1]),location(r.town,r.nodes[0]),GOLD,3,7)
	for i in n*3:
		var p := location(r.town,i)
		var id: int = r.nodes.find(i)
		if r.cursor==i: h.draw_circle(p,19,WHITE)
		h.draw_circle(p,15,DARK)
		h.draw_circle(p,11,(GOLD if id==0 else MINT) if id>=0 else Color("73638c"))
		if id>=0: _text(h,p.x,p.y-3,str(id+1),DARK,1,true)
	_text(h,444,78,Route.CITIES[r.town],MINT,2)
	_text(h,444,123,words("LINK ADJACENT STREETS","KÖSD ÖSSZE A SZOMSZÉDOS"))
	_text(h,444,139,words("AND RETURN TO PIN 1","PONTOKAT ÉS TÉRJ VISSZA"))
	_text(h,444,155,words("MINIMUM 4 PINS","AZ 1. PONTHOZ  /  MIN. 4 PONT"))
	_text(h,444,193,("A" if pad else "ENTER")+words("    ADD PIN","    ÚJ PONT"),MINT)
	_text(h,444,214,("X" if pad else "BACKSPACE")+words("    UNDO","    VISSZA"),WHITE)
	_text(h,444,235,("Y" if pad else "SPACE")+words("    SAVE LOOP","    MENTÉS"),GOLD)
	if r.invalid: _text(h,444,269,words("CHECK CONNECTION","HIBÁS ÚTVONAL"),PINK)
	_text(h,320,323,words("GOLD LINE   CLOSE LOOP     /     ESC OR B   CANCEL","ARANY VONAL   KÖR BEZÁRÁSA     /     ESC VAGY B   MÉGSE"),GOLD,1,true)

const Pilot := preload("res://racing/pilot.gd")
const SKILL_RECT := Rect2(22,195,Pilot.LEVELS,23)
const BANDS := [
	["VERY SLOW ROOKIE","LASSÚ ÚJONC"],["ROOKIE","ÚJONC"],["BEGINNER","KEZDŐ"],["LEARNER","TANULÓ"],
	["NOVICE","ÚJ VERSENYZŐ"],["SUNDAY","HÉTVÉGI"],["LOCAL","HELYI"],["STREET","UTCAI"],
	["AMATEUR","AMATŐR"],["SPRINT","SPRINT"],["TOURING","TÚRA"],["CLUB","KLUB"],["CLUB PLUS","KLUB PLUSZ"],
	["REGIONAL","TERÜLETI"],["EXPERT","SZAKÉRTŐ"],["NATIONAL","ORSZÁGOS"],["SEMI PRO","FÉLPROFI"],
	["PRO","PROFI"],["PRO PLUS","PROFI PLUSZ"],["ELITE","ELIT"],["MASTER","MESTER"],["ACE","ÁSZ"],
	["CHAMPION","BAJNOK"],["SUPER PRO","SZUPERPROFI"],["GRANDMASTER","NAGYMESTER"]]
const EXTRA_BANDS := [
	["WORLD CLASS","VILÁGKLASSZIS"],["WORLD CHAMPION","VILÁGBAJNOK"],["LEGEND","LEGENDA"],
	["ALL-TIME GREAT","ÖRÖK LEGENDA"],["IMMORTAL","HALHATATLAN"],["SUPERHUMAN","EMBERFELETTI"],
	["RELENTLESS","KÍMÉLETLEN"],["UNSTOPPABLE","MEGÁLLÍTHATATLAN"],["INVINCIBLE","LEGYŐZHETETLEN"],
	["BEYOND LIMITS","HATÁROKON TÚL"]]
const FINAL := ["IMPOSSIBLE","LEHETETLEN"]

static func skill_at(x: float) -> int:
	return clampi(floori((x-SKILL_RECT.position.x)*Pilot.LEVELS/SKILL_RECT.size.x),0,Pilot.LEVELS-1)

static func skill_name(level: int) -> String:
	if level==Pilot.LEVELS-1: return FINAL[Language.selected]
	if level>=Pilot.ORIGINAL: return EXTRA_BANDS[(level-Pilot.ORIGINAL)/Pilot.EXTRA_STEPS][Language.selected]
	return BANDS[level/Pilot.STEPS][Language.selected]

func _difficulty(h: Control,level: int,sel: bool,ranked: bool) -> void:
	var ink := DARK if sel else GOLD
	var label := "%03d/%d  %s"%[level+1,Pilot.LEVELS,skill_name(level)]
	_text(h,218,198,(label if ranked else "< "+label+" >"),ink,1,true)
	# A full row gives each level one selectable pixel at 640×360.
	var x := SKILL_RECT.position.x
	h.draw_rect(Rect2(x-1,209,SKILL_RECT.size.x+2,7),DARK)
	for i in BANDS.size()+EXTRA_BANDS.size():
		var size := Pilot.STEPS if i<BANDS.size() else Pilot.EXTRA_STEPS
		var start := i*size if i<BANDS.size() else Pilot.ORIGINAL+(i-BANDS.size())*size
		var t := float(start)/Pilot.LEVELS
		var tint := MINT.lerp(GOLD,t*2) if t<=0.5 else GOLD.lerp(PINK,2*t-1)
		h.draw_rect(Rect2(x+start,210,size-1,5),Color("484360"))
		var width := clampi(level-start+1,0,size-1)
		if width>0: h.draw_rect(Rect2(x+start,210,width,5),tint)
	h.draw_rect(Rect2(x+level,208,1,9),WHITE)

func _hub(h: Control,r: RefCounted,pad: bool) -> void:
	var l: RefCounted = r.league
	var street: bool = not r.route.competition
	var title: String = r.title()
	var rows := [words("CIRCUIT","PÁLYA"),words("VEHICLE","JÁRMŰ"),words("RIVALS","ELLENFELEK"),
		words("DIFFICULTY","NEHÉZSÉG"),words("LAPS","KÖRÖK"),words("ROUTE EDITOR","ÚTVONALTERV"),words("START RACE","VERSENY INDÍTÁSA"),
		words("GARAGE","GARÁZS"),words("CIRCUIT BUILDER","PÁLYAÉPÍTŐ"),words("DRIVER","VERSENYZŐ"),words("MODE","MÓD")]
	var name: String = l.driver(l.active) if l.active else words("GUEST","VENDÉG")
	if l.active: name += "   %d RP"%l.points()
	if l.ranked: rows[3] = words("AUTO LEVEL","AUTO SZINT")
	var settings := [title,r.car_title(),str(r.amount) if r.amount else words("TIME TRIAL","IDŐFUTAM"),
		"",str(r.laps),Route.CITIES[r.town],">>>",("X" if pad else "F8")+words("   TUNE","   TUNING"),("Y" if pad else "F7")+words("   BUILD","   ÉPÍTÉS"),
		name,words("COMPETITIVE","RANGSOROLT") if l.ranked else words("CASUAL","SZABAD")]
	if l.ranked:
		settings[2] = "5   "+words("FIXED","RÖGZÍTETT")
		settings[5] = words("CASUAL","SZABAD")
		settings[8] = settings[5]
	for row: int in r.MENU_ORDER.size():
		var i: int = r.MENU_ORDER[row]
		var y := 51+row*24
		var sel: bool = r.selection==i
		h.draw_rect(Rect2(18,y,308,22),MINT if sel else (Color("383154") if i>=6 else PANEL))
		if i>=6: h.draw_rect(Rect2(18,y,3,22),GOLD if i==6 else PINK)
		_text(h,30,y+(3 if i==3 else 7),rows[i],DARK if sel else WHITE)
		if i==3:
			_difficulty(h,r.level,sel,l.ranked)
			continue
		_text(h,218,y+7,("< %s >"%settings[i]) if (i<6 or i==10) and not (l.ranked and i in [2,5]) else settings[i],DARK if sel else GOLD,1,true)
	h.draw_rect(Rect2(338,60,283,240),PANEL)
	_text(h,480,76,words("STREET RACE","UTCAI VERSENY") if street else (words("CUSTOM ","SAJÁT ")+title if r.route.custom else "%02d / %d   %s"%[r.choice+1,Route.NAMES.size(),title]),WHITE,1,true)
	var tint := MINT if street else Color(Route.ACCENT[r.route.index])
	_grid(h,Rect2(346,93,267,154),tint)
	_chart(h,r,Rect2(366,107,225,129) if street else Rect2(366,98,225,94),true)
	if not street:
		var track: Route = r.route
		for k in 124:
			var index := k*track.levels.size()/124
			var rise := 3+roundi(19*(track.levels[index]-track.low)/maxf(1,track.high-track.low))
			var shade := _surface_color(track.surfaces[index])
			h.draw_rect(Rect2(355+k*2,226-rise,2,rise),shade)
			h.draw_rect(Rect2(355+k*2,226-rise,2,2),GOLD if track.tunnels[index] else tint)
		_text(h,480,233,"%s   /   +%d M"%[Route.Book.CLASS[track.index][Language.selected],track.climb],WHITE,1,true)
	if r.route.total<=0:
		_text(h,480,164,words("DRAW YOUR FIRST ROUTE","TERVEZD MEG AZ ÚTVONALAT"),MINT,1,true)
	else:
		_text(h,480,254,"%d M   X %d    /    %.2f KM"%[r.route.total,r.laps,r.laps*r.route.total/1000],MINT,1,true)
		_text(h,480,275,words("BEST  ","REKORD  ")+(clock(r.record) if r.record>0 else "--:--.--"),GOLD,1,true)
	var footer := ""
	if not street:
		var count: int = r.route.conditions.ramps.size()
		footer = "%d "%count+words("RAMPS","RÁMPA") if count else "%d "%r.route.districts.regions.size()+words("DISTRICTS","SZAKASZ")
	if r.amount==0:
		footer += ("     RB  " if pad else "     G  ")+words("GHOST ","SZELLEM ")+(words("ON","BE") if r.ghost.enabled else words("OFF","KI"))
	_text(h,480,291,footer,PINK,1,true)
	var guide := ("VIEW" if pad else "F2")+words("  PROFILES    ","  PROFILOK    ")+("R3" if pad else "F3")+words("  MODE    ","  MÓD    ")+("LB" if pad else "PGDN")+words("  NEXT PAGE","  KÖVETKEZŐ OLDAL")
	if r.selection==3 and not l.ranked:
		guide = ("LB / RB" if pad else "Q / E")+words("   STEP 8      LEFT / RIGHT   STEP 1","   8 SZINT      BAL / JOBB   1 SZINT")
		if not pad: guide += words("     HOME / END   MIN / MAX","     HOME / END   MIN / MAX")
	elif l.ranked:
		guide = words("RANKED   /   5 RIVALS    QUIT OR RESTART AFTER GO COUNTS AS A LOSS","RANGSOROLT   /   5 ELLENFÉL    RAJT UTÁNI KILÉPÉS VAGY ÚJRAKEZDÉS VERESÉG")
		_text(h,480,306,l.rank_name(l.points(),Language.selected) if l.number("races")>=5 else words("PLACEMENTS ","BESOROLÁS ")+str(l.number("races"))+"/5",MINT,1,true)
	elif r.selection==10 and not l.active: guide = words("SIGN IN FOR RANKED RACING   /   CASUAL LEVEL IS YOUR CHOICE","RANGSOROLT FUTAMHOZ LÉPJ BE   /   SZABAD MÓDBAN TE VÁLASZTASZ SZINTET")
	if l.warning: guide = words("PREVIOUS RACE RETIRED   /   ","ELŐZŐ FUTAM FELADVA   /   ")+"%+d RP"%l.delta
	_text(h,320,327,guide,GOLD,1,true)


func _engine(h: Control) -> void:
	var road: Node = h.game.audio.road
	var car: Node = h.game.riding
	var reverse: bool = car.velocity.dot(car.forward())< -0.5
	var gear := "R" if reverse else (str(road.gear) if road.cylinders else "D")
	h.draw_rect(Rect2(525,39,105,14),DARK)
	_text(h,531,41,gear,GOLD)
	if car.dynamics:
		var d: RefCounted = car.dynamics
		h.draw_rect(Rect2(525,53,105,14),DARK)
		var name: String = Route.Book.SURFACE[d.surface][Language.selected]
		if not d.contact and d.airborne>0.065: name = words("AIR","LEVEGŐ")
		elif d.off_track>0.42: name = words("RUNOFF","BUKÓTÉR")
		elif d.deposit[d.deposit.max_axis_index()]>0.4:
			if d.surface==Route.Book.WET: name = words("WATER","VÍZ")
			elif d.surface==Route.Book.SNOW: name = words("ICE","JÉG")
		_text(h,577,55,"%s  %+.0f%%"%[name,d.grade*100],MINT if d.contact else GOLD,1,true)
		# Keep the gear row and next-surface warning unobstructed.
		var cross: float = d.wind.dot(-car.forward().orthogonal())
		if d.draft>0.3 or absf(cross)>6.4:
			var status := words("DRAFT","SZÉLÁRNYÉK") if d.draft>0.3 else "%s %d KM/H"%[">>>" if cross>0 else "<<<",roundi(3.6*absf(cross))]
			h.draw_rect(Rect2(525,83,105,14),DARK)
			_text(h,577,85,status,MINT if d.draft>0.3 else GOLD,1,true)
	var fill := clampi(roundi((road.RPM-780)/460),0,12)
	if car.dynamics: fill = clampi(roundi(car.dynamics.box.rpm*12),0,12)
	for i in 12:
		var color := MINT if i<8 else (GOLD if i<10 else PINK)
		h.draw_rect(Rect2(544+i*6.6,42,5,5),color if i<fill else Color("423f56"))

func _corner(h: Control,r: RefCounted,s: float) -> void:
	var car: Node = h.game.riding
	var speed: float = car.velocity.length()
	var bend: Vector3 = r.route.next_bend(s)
	if bend.x>clampf(speed*4.05,31,288) or bend.x>r.route.total*r.laps-s: return
	var target := sqrt(23.0*float(car.tune.get("grip",1.0))/maxf(bend.z,0.001))
	var stop := maxf(0,speed*speed-target*target)/(38.0*float(car.tune.get("brakes",1.0)))
	if car.dynamics:
		var track: Route = r.route
		var k := track.station(s+bend.x)
		var mu: float = car.dynamics.coefficient(track.surfaces[k])
		var lat := maxf(1.0,9.81*(mu*0.84-track.banks[k]*signf(bend.y)))
		target = sqrt(lat/maxf(bend.z-0.8*mu*car.dynamics.aero,0.001))
		var grip: float = car.dynamics.coefficient(car.dynamics.surface)
		var brake := minf(0.81*grip*9.81,car.dynamics.max_brake)+track.grade(s)*9.81
		stop = maxf(0,speed*speed-target*target)/(2*maxf(1.0,brake))
	var warning := speed>target+2 and bend.x<stop+speed*0.42
	var tint := PINK if warning else (GOLD if absf(bend.y)>1.24 else MINT)
	h.draw_rect(Rect2(263,48,114,27),DARK)
	var count := clampi(ceili(absf(bend.y)*1.48),1,3)
	var side := signf(bend.y)
	for i in count:
		var p := Vector2(286+side*(i-(count-1)*0.5)*9,61)
		h.draw_line(p+Vector2(-3*side,-6),p+Vector2(3*side,0),tint,3)
		h.draw_line(p+Vector2(3*side,0),p+Vector2(-3*side,6),tint,3)
	_text(h,340,58,words("BRAKE","FÉKEZZ") if warning else "%d M"%maxi(0,roundi(bend.x)),tint,1,true)

func draw(h: Control,r: RefCounted) -> void:
	var pad: bool = h.game.pad.active
	if r.state==r.PROFILE:
		r.drivers.draw(h,r.league,pad)
		return
	if r.state==r.BUILD:
		r.builder.draw(h,pad)
		return
	if r.state in [r.HUB,r.EDIT]:
		h.draw_rect(Rect2(0,0,640,360),DARK)
		_text(h,20,22,"LEONIDA",MINT,2)
		_text(h,118,22,"GRAND PRIX",WHITE,2)
		if r.state==r.HUB: _text(h,369,26,("L3" if pad else "F1")+" JET RALLY",MINT)
		for i in 6:
			var x := 263+i*16
			h.draw_rect(Rect2(x,22,12,12),DARK.lerp(PINK,0.25+i*0.05))
			h.draw_rect(Rect2(x,22 if i%2 else 28,12,6),Color("513657"))
		_text(h,566,26,words("01   /   SETUP","01   /   MENÜ") if r.state==r.HUB else words("02   /   CITY","02   /   VÁROS"),GOLD,1,true)
		h.draw_rect(Rect2(20,46,600,2),PINK)
		if r.save_error: _text(h,320,341,words("SAVE FAILED","SIKERTELEN MENTÉS"),PINK,1,true)
		if r.state==r.EDIT: _editor(h,r,pad)
		else: _hub(h,r,pad)
		return
	var order: Array = r.standings()
	var place := order.find(r.racers[0])+1
	var lap := mini(r.laps,r.laps_done+1)
	if r.route.competition and not r.route.tunnels[r.route.station(r.racers[0].s)]:
		h.game.weather.draw(h,h.game.clock)
	if r.state==r.FINISH:
		r.ceremony.draw(h,r,order,pad)
		return
	if r.state==r.PAUSE:
		h.draw_rect(Rect2(0,0,640,360),Color("15102cb0"))
		h.draw_rect(Rect2(144,43,352,274),PANEL)
		h.draw_rect(Rect2(144,43,352,4),MINT)
		var caption := words("PAUSED","SZÜNET")
		_text(h,320,65,caption+"   "+clock(r.timer),GOLD,2,true)
		if r.amount:
			_text(h,320,86,words("DIFFICULTY","NEHÉZSÉG")+"  %03d / %d   %s"%[r.level+1,Pilot.LEVELS,skill_name(r.level)],MINT,1,true)
		for i in order.size():
			var row: Dictionary = order[i]
			var who: String = r.DRIVERS[row.id] if row.id else words("YOU","TE")
			var c := MINT if not row.id else WHITE
			_text(h,175,105+20*i,"%d.  %s"%[i+1,who],c)
			_text(h,392,105+20*i,clock(row.finish) if row.finish else "%d M"%maxf(0,r.route.total*r.laps-row.s),c)
		if r.league.ranked and r.league.pending: _text(h,320,242,words("QUIT OR RESTART COUNTS AS A LOSS","KILÉPÉS VAGY ÚJRAKEZDÉS VERESÉG"),PINK,1,true)
		_text(h,320,270,("A" if pad else "ENTER")+words("  RESUME     ","  FOLYTATÁS     ")+("Y" if pad else "R")+words("  RESTART","  ÚJRA"),GOLD,1,true)
		_text(h,320,289,("X" if pad else "BACKSPACE")+words("  QUIT RACE","  VERSENY FELADÁSA"),WHITE,1,true)
		return
	r.ceremony.arrivals(h,r,order)
	h.draw_rect(Rect2(10,9,217,30),DARK)
	if r.draft_return.is_empty():
		_text(h,19,20,"%d/%d   %s %d/%d    %s"%[place,order.size(),words("LAP","KÖR"),lap,r.laps,clock(r.timer)],MINT)
	else: _text(h,19,20,words("TEST DRIVE","PRÓBAKÖR")+"   /   "+("B" if pad else "ESC")+words("  EDIT","  SZERKESZTÉS"),MINT)
	h.draw_rect(Rect2(525,9,105,30),DARK)
	_text(h,578,17,"%d KM/H"%roundi(h.game.riding.velocity.length()*3.6),WHITE,2,true)
	h.draw_rect(Rect2(10,254,123,96),Color("19152ce9"))
	_chart(h,r,Rect2(21,264,101,76),false)
	var s: float = r.racers[0].s
	_engine(h)
	if r.route.competition and r.state==r.RUN:
		_region(h,r,s)
		var change: Vector2 = r.route.next_surface(s)
		if change.x<clampf(r.racers[0].speed*4.5,50,260) and change.x<r.route.total*r.laps-s:
			var surface := int(change.y)
			var label: String = Route.Book.SURFACE[surface][Language.selected]
			h.draw_rect(Rect2(525,68,105,14),DARK)
			_text(h,577,70,"> %s %d M"%[label,ceili(change.x)],_surface_color(surface),1,true)
	var tip := words("WRONG WAY","ROSSZ IRÁNY") if h.game.riding.forward().dot(r.route.dir(s))<0 else ""
	if r.state==r.GRID: tip = str(ceili(r.countdown))
	elif r.timer<0.82: tip = words("GO!","RAJT!")
	elif tip=="": _corner(h,r,s)
	if r.last_lap>0 and r.timer-r.lap_start<3.2:
		h.draw_rect(Rect2(10,40,141,20),DARK)
		_text(h,18,47,words("LAP  ","KÖR  ")+clock(r.last_lap),GOLD)
	if r.amount==0 and r.state==r.RUN and r.draft_return.is_empty():
		var margin: float = r.ghost.delta
		if is_finite(margin):
			var accent := MINT if margin<=0 else PINK
			h.draw_rect(Rect2(10,65,123,20),DARK)
			_text(h,18,71,words("GHOST  ","SZELLEM  ")+"%+.2f S"%margin,accent)
		if r.timer-r.ghost.split_at<3.0:
			h.draw_rect(Rect2(10,87,123,20),DARK)
			_text(h,18,93,"S%d    "%(1+(r.ghost.sector-1)%3)+clock(r.ghost.split),WHITE)
	if tip:
		h.draw_rect(Rect2(244,49,152,33),DARK)
		_text(h,320,59,tip,GOLD,2,true)
	h.draw_rect(Rect2(176,329,288,21),DARK)
	var keys := ("RT/LT  Y  L3  START" if pad else "W/S  R  F4  ESC")
	var action := words("   DRIVE RESET VIEW PAUSE","   GÁZ ÚJRA NÉZET SZÜNET") if r.draft_return.is_empty() else words("   DRIVE RESET VIEW EDIT","   GÁZ ÚJRA NÉZET ÉPÍTŐ")
	_text(h,320,336,keys+action,WHITE,1,true)

func _region(h: Control,r: RefCounted,s: float) -> void:
	var road: Route = r.route
	var at := fposmod(s,road.total)
	var idx := road.districts.section(at)
	var info := ""
	var shade := MINT
	if at-road.districts.starts[idx]<maxf(60,r.racers[0].speed*3.4):
		info = "%02d  "%(idx+1)+road.districts.NAMES[road.districts.regions[idx]][Language.selected]
	for peak: int in road.conditions.ramps:
		var d := peak*road.step-at
		if d<0 or d>clampf(r.racers[0].speed*4.3,75,260): continue
		var types := [words("TABLETOP","ASZTAL"),words("STEP DOWN","LÉPCSŐ"),words("DOUBLE","DUPLA")]
		info = "%s   %d M"%[types[road.conditions.ramps[peak]],ceili(d)]
		shade = GOLD
		break
	if not info.is_empty():
		h.draw_rect(Rect2(10,233,123,18),DARK)
		_text(h,71,238,info,shade,1,true)

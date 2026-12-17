extends RefCounted
const Story := preload("res://orbit/serial.gd")
const Family := preload("res://orbit/family.gd")
const Planet := preload("res://orbit/planet.gd")
const Parts := preload("res://orbit/parts.gd")
const INK := Color("18162bf3")
const DENIM := Color("333053")
const MINT := Color("75f4e3")
const GOLD := Color("ffcb69")
const CORAL := Color("ff7972")
const PAPER := Color("fff3dc")
const HU_SLOT := ["Fülke","Szárny","Turbina","Térhajtómű","Fényezés","Vonzás","Pajzs","Impulzus","Rögzítő"]
const HU_OPTION := [["Buborék","Felmérő"],["Sárkány","Delta"],["Utazó","Sprint"],["Alap","Örvény"],
	["Korall","Lagúna","Szőlő","Citrom"],["Rövid","Hosszú"],["Könnyű","Nehéz"],["Szimpla","Dupla"],["Alap","Stabil"]]
const HU_HINT := ["A felmérő emeli a kamerát","A delta gyorsabban fordul","A sprint növeli a csúcssebességet",
	"Az örvény rövidíti az utat","A hajó és a csíkok színe","A hosszú 18 méterről is felvesz",
	"A nehéz takarékosabb, de lassít","A dupla két réteget bont","A stabil gyorsítja a leszállást"]

func t(en: String,hu: String) -> String:
	return Story.t(en,hu)

func box(h: Control,x: int,y: int,w: int,d: int,c := INK) -> void:
	h.draw_rect(Rect2(x,y,w,d),c)

func label(h: Control,x: int,y: int,s: String,c := PAPER,k := 1,centre := false) -> void:
	h.font.text(h,Vector2(x,y),s,c,k,centre)

func paragraph(h: Control,x: int,y: int,s: String,limit: int,c := PAPER) -> void:
	var line := ""
	for word in s.split(" "):
		if line.length()+1+word.length()>limit:
			label(h,x,y,line,c)
			line = ""
			y += 13
		line += (" " if line!="" else "")+word
	label(h,x,y,line,c)

func bar(h: Control,s: String) -> void:
	var w := s.length()*6+24
	box(h,320-w/2,329,w,22)
	label(h,320,337,s,PAPER,1,true)

func _chart(h: Control,a: RefCounted,pad: bool) -> void:
	box(h,0,0,640,360,Color("14142afd"))
	for i in 152:
		var dot := Vector2(fposmod(i*193.37,640),fposmod(i*72.716+i*i,356))
		h.draw_circle(dot,0.44+0.41*absf(sin(i)),DENIM)
	label(h,38,25,"ORBIT  /  "+t("STAR MAIL","CSILLAGPOSTA"),PAPER,2)
	label(h,473,29,t("PILOT","PILÓTA")+"   "+Family.NAMES[a.chosen],MINT)
	var path := PackedVector2Array()
	for i in 10: path.append(Vector2(62+(i/5)*301+(i%2)*17,79+39*(i%5)))
	h.draw_polyline(path,DENIM,2)
	for i in 10:
		var pos := path[i]
		var y := int(pos.y)
		var x := int(pos.x)
		var chosen: bool = a.episode==i
		if chosen: box(h,x-20,y-16,253,32,DENIM)
		var col := Color(Planet.BIOMES[i][2])
		h.draw_circle(pos,10,col)
		h.draw_circle(pos+Vector2(-2,1),8,col.darkened(0.35))
		h.draw_line(pos+Vector2(-13,4),pos+Vector2(12,-5),Color(Planet.BIOMES[i][4]),2)
		if chosen: h.draw_arc(pos,14,a.time,a.time+5.1,24,MINT,1.5)
		label(h,x+25,y-9,"%02d   "%(i+1)+Story.PLANETS[i],GOLD if chosen else PAPER)
		label(h,x+25,y+4,Story.title(i),MINT if chosen else Color("aba5c7"))
		if a.mask&(1<<i): label(h,x+211,y-3,"*",MINT,2)
		for j in 3:
			var done: bool = (a.stamps&(1<<(3*i+j)))!=0
			box(h,x+205+6*j,y+9,4,3,GOLD if done else Color("524b68"))
	box(h,30,267,580,46)
	label(h,44,274,t("LANDING ORDERS","FELADAT"),GOLD)
	paragraph(h,44,290,Story.job(a.episode),91)
	bar(h,("DPAD  /  A  " if pad else "WASD  /  ENTER  ")+t("BRIEFING","ELIGAZÍTÁS")+("   X " if pad else "   F ")+t("SURVEY","FELDERÍTÉS")+("   B  " if pad else "   ESC  ")+t("HOME","OTTHON"))

func _build(h: Control,a: RefCounted,pad: bool) -> void:
	var hu := Story.Lang.selected==1
	box(h,14,14,247,302)
	box(h,14,14,247,3,MINT)
	label(h,28,30,t("SHIPYARD","HAJÓGYÁR"),MINT,2)
	for i in 9:
		var pick: int = a.parts.items[i]
		var y := 62+i*20
		if a.slot==i: box(h,20,y-6,235,17,DENIM)
		label(h,28,y,HU_SLOT[i] if hu else Parts.SLOTS[i],GOLD if a.slot==i else PAPER)
		var s: String = HU_OPTION[i][pick] if hu else Parts.OPTIONS[i][pick]
		label(h,181,y,("< "+s+" >") if i==a.slot else s,MINT,1,true)
	paragraph(h,28,249,HU_HINT[a.slot] if hu else Parts.HINTS[a.slot],36)
	label(h,28,289,"%d M/S   %.1f S   %d M   %.2f RAD/S"%[a.parts.speed(),a.parts.transit_time(),a.parts.reach(),a.parts.turn()],GOLD)
	bar(h,("DPAD   A  " if pad else "WASD   ENTER  ")+t("SAVE + CHART","MENTÉS + TÉRKÉP")+("   B  " if pad else "   ESC  ")+t("SAVE + HOME","MENTÉS + OTTHON"))

func _dialogue(h: Control,a: RefCounted,pad: bool) -> void:
	var who: int = a.speaker()
	var chat: bool = a.state==a.CHAT
	var color := Color(Family.TOP[who]).lightened(0.38)
	if not chat:
		box(h,0,0,640,25)
		label(h,20,10,"%02d   %s   /   %s"%[a.episode+1,Story.PLANETS[a.episode],Story.title(a.episode)],GOLD)
		if a.state==a.END: label(h,514,10,t("DELIVERED","KÉZBESÍTVE"),MINT)
	box(h,25,253,590,70)
	box(h,25,253,4,70,color)
	label(h,43,264,Family.NAMES[who],color)
	var s: String = a.chat if chat else Story.LINES[a.episode][a.page][Story.Lang.selected+1]
	paragraph(h,43,281,s,91)
	if not chat and a.page==4 and a.episode==9:
		for i in 2:
			var option := t("CANCEL DELIVERY","SZÁLLÍTÁS TÖRLÉSE") if i==0 else t("OPEN POST OFFICE","POSTA NYITÁSA")
			box(h,83+i*243,220,231,23,DENIM if a.choice==i else INK)
			label(h,199+i*243,228,("< "+option+" >") if a.choice==i else option,GOLD if a.choice==i else PAPER,1,true)
	bar(h,("A  " if pad else "ENTER  /  ")+t("CONTINUE","TOVÁBB"))

func _arrow(h: Control,v: Vector2,offset := "") -> void:
	var dir := v.normalized()
	if dir.is_zero_approx(): dir = Vector2.UP
	var x := Vector2(320,180)+dir*Vector2(197,92)
	var side := dir.orthogonal()
	h.draw_colored_polygon(PackedVector2Array([x+dir*11,x-dir*9+side*9,x-dir*9-side*9]),INK)
	h.draw_colored_polygon(PackedVector2Array([x+dir*8,x-dir*7+side*6,x-dir*7-side*6]),GOLD)
	h.font.text(h,x+Vector2(0,14),"%d M"%ceili(v.length())+offset,PAPER,1,true,true)

func _meter(h: Control,life: float,power: float) -> void:
	box(h,483,10,146,37)
	for i in 2:
		var q := power if i else life
		label(h,492,17+i*15,("EN " if i else "HP ")+str(ceili(q)))
		box(h,537,16+i*15,83,7,DENIM)
		box(h,537,16+i*15,roundi(clampf(q,0,100)*0.83),7,MINT if i else CORAL)

func _field(h: Control,a: RefCounted,pad: bool) -> void:
	var m: RefCounted = a.mission
	box(h,11,10,451,40)
	label(h,19,17,Story.PLANETS[m.id]+"   /   "+m.status(),GOLD)
	if m.status()!="%02d / %02d"%[m.count,m.total]: label(h,382,17,"%02d / %02d"%[m.count,m.total],MINT)
	label(h,19,33,Story.job(m.id))
	_meter(h,a.hp,a.charge)
	if m.id==9 and m.ripple.visible:
		h.font.text(h,Vector2(320,66),t("JUMP OR SHIELD THE RED WAVE","UGORJ VAGY VÉDD KI A PIROS HULLÁMOT"),CORAL,1,true,true)
	if m.icon.visible: _arrow(h,(m.waypoint-a.p).rotated(-a.yaw))
	if m.id==2:
		for i in 4:
			box(h,250+i*36,58,32,19,GOLD if m.note==i and m.waiting>0 else INK)
			label(h,266+i*36,64,str(i+1),INK if m.note==i and m.waiting>0 else PAPER,1,true)
	if a.radio>0:
		var line: Array = Story.LINES[m.id][2]
		box(h,51,277,538,44)
		label(h,62,283,Family.NAMES[line[0]],MINT)
		paragraph(h,62,296,line[Story.Lang.selected+1],85)
	else:
		var mode: String = [t("ROVER","JÁRÓ"),t("BIKE","MOTOR"),t("GLIDER","SIKLÓ"),Family.NAMES[a.chosen]][posmod(a.mount,4)]
		h.font.text(h,Vector2(18,308),mode+"  /  "+str(roundi(a.speed.length()*3.6))+" KM/H   %.2f G"%a.world.gravity,GOLD,1,false,true)
	var verb := t("HOLD PULSE","TARTSD NYOMVA")
	if m.id==2: verb = t("PLAY","LEJÁTSZÁS")
	if m.id==6: verb = t("CATCH","ELKAP")
	if m.id==8: verb = "PING"
	bar(h,("X " if pad else "F ")+verb+("   A " if pad else "   SPACE ")+t("JUMP","UGRÁS")+("   Y / RB " if pad else "   E / TAB ")+t("RIDE / SWAP","JÁRMŰ / VÁLTÁS")+("   B " if pad else "   SHIFT ")+t("BOOST","TURBÓ")+("   LB " if pad else "   CTRL ")+t("SHIELD","PAJZS"))

func draw(h: Control,a: RefCounted) -> void:
	var pad: bool = h.game.pad.active
	if a.flash>0: h.draw_rect(Rect2(3,3,634,354),Color(CORAL,a.flash*1.5),false,6)
	match a.state:
		a.HOME:
			box(h,11,11,229,37)
			label(h,20,17,"LEONIDA   /   ORBIT",MINT)
			label(h,20,32,Family.NAMES[a.chosen]+"   "+t("AT HOME","OTTHON"),GOLD)
			var perk := [t("CHARGE","TÖLTÉS"),t("JUMP","UGRÁS"),t("SPRINT","FUTÁS"),t("CALF","BORJÚ"),"HP",t("PULSE","IMPULZUS")]
			label(h,169,32,"+ "+perk[a.chosen],MINT)
			if a.ending>=0:
				box(h,431,11,197,23)
				label(h,441,18,t("POST OFFICE OPEN","A POSTA NYITVA") if a.ending else t("NO MAIL TODAY","MA NINCS POSTA"))
			if h.game.family:
				var guest: Variant = h.game.player.get_meta("tourist",false)
				var swap := t("VISIT CITY","VÁROS") if not guest or guest.who!=a.chosen else t("RESTORE DRIVER","SOFŐR VISSZA")
				box(h,11,52,157,17)
				label(h,20,57,("RB   " if pad else "TAB   ")+swap,MINT)
			if a.friend>=0: h.font.text(h,Vector2(320,306),("A   " if pad else "E   ")+Family.NAMES[a.friend],GOLD,1,true,true)
			bar(h,("Y " if pad else "M ")+t("CHART","TÉRKÉP")+("    X " if pad else "    B ")+t("SHIPYARD","HAJÓGYÁR")+("    LB " if pad else "    Q ")+t("SWITCH","VÁLTÁS")+("    A " if pad else "    E ")+t("USE","HASZNÁLAT")+("    START " if pad else "    ESC ")+t("PAUSE","SZÜNET"))
		a.BUILD: _build(h,a,pad)
		a.CHART: _chart(h,a,pad)
		a.BRIEF,a.END,a.CHAT: _dialogue(h,a,pad)
		a.FLY:
			var f: Node3D = a.flight
			_meter(h,a.ship.hull,a.ship.energy)
			box(h,11,10,318,37)
			label(h,21,17,Story.PLANETS[a.episode]+"  /  "+t("BONUS RINGS","BÓNUSZGYŰRŰK")+"   %d / 4"%f.salvaged,GOLD)
			label(h,21,32,t("FLY THROUGH THE BIG PORTAL","REPÜLJ ÁT A NAGY KAPUN"),MINT)
			if f.warp>0:
				bar(h,t("ENTERING ORBIT","PÁLYÁRA ÁLLÁS"))
				box(h,220,319,int(200*f.warp/a.parts.transit_time()),4,MINT)
			else:
				var dv: Vector3 = f.target-a.ship.position
				_arrow(h,Vector2(dv.x,dv.z).rotated(a.ship.heading-f.look.x),("  %+d M"%roundi(dv.y)) if absf(dv.y)>8 else "")
				var head := t("COURSE HOLD","IRÁNYTARTÁS") if f.assist else t("ALIGN","IRÁNYBA")
				h.font.text(h,Vector2(24,60),("Y  " if pad else "TAB  ")+head,MINT if f.assist else PAPER,1,false,true)
				if f.warning>0: h.font.text(h,Vector2(320,269),t("INCOMING / SHIELD","VESZÉLY / PAJZS"),CORAL,1,true,true)
				bar(h,("RT LT " if pad else "W S ")+t("DRIVE","GÁZ")+("   LS " if pad else "   A D ")+t("TURN","FORDUL")+("   A RB " if pad else "   E Q ")+t("UP DOWN","FEL LE")+("   B " if pad else "   SHIFT ")+t("BOOST","TURBÓ")+("   X " if pad else "   F ")+t("PULSE","IMPULZUS")+("   LB " if pad else "   CTRL ")+t("SHIELD","PAJZS"))
		a.LAND: bar(h,Story.PLANETS[a.episode]+"   /   %.2f G"%a.world.gravity)
		a.FIELD:
			if a.survey: _survey(h,a,pad)
			else: _field(h,a,pad)
		a.FAIL,a.PAUSE:
			box(h,107,121,426,121)
			var failed: bool = a.state==a.FAIL
			label(h,320,137,t("ROUTE LOST","ÚTVONAL ELVESZETT") if failed else "ORBIT",GOLD,2,true)
			if failed:
				label(h,320,180,("A " if pad else "ENTER ")+t("RETRY","ÚJRA")+("    B " if pad else "    ESC ")+t("HOME","OTTHON"),MINT,1,true)
			else:
				label(h,320,177,("A " if pad else "ENTER ")+t("RESUME","FOLYTATÁS")+("    X " if pad else "    F ")+t("HOME","OTTHON")+("    Y " if pad else "    E ")+t("CITY","VÁROS"),MINT,1,true)
				if a.resume in [a.FIELD,a.FLY]: label(h,320,204,("RB " if pad else "TAB ")+t("RESTART LEG","SZAKASZ ÚJRA"),PAPER,1,true)

func _survey(h: Control,a: RefCounted,pad: bool) -> void:
	var s: RefCounted = a.survey
	box(h,11,11,322,37)
	label(h,20,17,Story.PLANETS[a.episode]+"   /   "+t("SURVEY","FELDERÍTÉS")+"   %d / 3"%s.found,GOLD)
	if s.flying:
		label(h,20,33,"%d M   %d KM/H   "%[roundi(s.height),roundi(absf(a.ship.speed)*3.6)]+t("LAND BELOW 10 M","LESZÁLLÁS 10 M ALATT"),MINT)
		_meter(h,a.ship.hull,a.ship.energy)
	else: label(h,20,33,Family.NAMES[a.chosen]+"   /   %.2f G"%a.world.gravity,MINT)
	if s.current>=0: _arrow(h,s.sight.rotated(-a.yaw))
	if s.left>0: h.font.text(h,Vector2(320,306),s.message,GOLD,1,true,true)
	var line := ("X " if pad else "F ")+t("SCAN","MINTA")
	if s.flying:
		line += ("   Y " if pad else "   E ")+t("LAND","LESZÁLLÁS")+("    A / LB " if pad else "    SPACE / CTRL ")+t("UP / DOWN","FEL / LE")+("    B " if pad else "    SHIFT ")+t("BOOST","TURBÓ")
	else:
		line += ("    Y " if pad else "    E ")+t("CALL SHIP","HAJÓ HÍVÁSA")+("    RB " if pad else "    TAB ")+t("SWAP VEHICLE","JÁRMŰVÁLTÁS")
	bar(h,line+("    START " if pad else "    ESC ")+t("MENU","MENÜ"))

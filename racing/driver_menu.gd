extends RefCounted
const League := preload("res://racing/league.gd")
const Route := League.Route
const Lang := preload("res://ui/language.gd")
const INK := Color("16162b")
const PANEL := Color("292844")
const WHITE := Color("fff3dc")
const GOLD := Color("ffbf52")
const PINK := Color("fa6598")
const MINT := Color("5ee3cc")
const TINT := ["da986c","bfcadf","ffbd4a","7ce5cd","75beff","b197ff","fb7397","ffda65"]
const KEYS := League.CHARS
var requested := false

func show(r: RefCounted,for_ranked := false) -> void:
	var l: League = r.league
	requested = for_ranked
	l.slot = maxi(1,l.active)
	l.naming = false
	r.dragging_skill = false
	r.state = r.PROFILE

func _choose(g: Node,r: RefCounted) -> void:
	var l: League = r.league
	if l.naming:
		if not l.create(l.slot,l.name_edit):
			l.duplicate = true
			return
	elif l.slot and l.driver(l.slot).is_empty():
		l.naming = true
		l.name_edit = ""
		l.letter = 0
		l.duplicate = false
		return
	var ranked := l.ranked or requested
	if l.ranked: l.switch_mode(r,false)
	l.signin(r,l.slot)
	if l.active and ranked: r._mode(true)
	r._persist(g)
	r._best()
	r.state = r.HUB

func input(g: Node,r: RefCounted,event: InputEvent) -> void:
	var l: League = r.league
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var p: Vector2 = g.pixels.get_mouse_position()/g.view.factor
		if not l.naming and Rect2(20,66,201,245).has_point(p):
			l.slot = floori((p.y-66)/35)
		elif l.naming and Rect2(253,137,360,112).has_point(p):
			l.duplicate = false
			var letter := floori((p.x-253)/30)+12*floori((p.y-137)/28)
			if letter<KEYS.length(): l.name_edit = (l.name_edit+KEYS[letter]).left(10)
			else: l.name_edit = l.name_edit.left(-1)
		elif Rect2(239,264,376,43).has_point(p) or Rect2(20,321,426,35).has_point(p):
			_choose(g,r)
		elif p.y>=321:
			if l.naming: l.naming = false
			else: r.state = r.HUB
		return
	if not event is InputEventKey or not event.pressed or event.echo: return
	var k: int = event.keycode
	if k==KEY_ESCAPE:
		if l.naming: l.naming = false
		else: r.state = r.HUB
	elif l.naming:
		l.duplicate = false
		if k==KEY_ENTER and g.pad.active:
			if l.letter<KEYS.length(): l.name_edit = (l.name_edit+KEYS[l.letter]).left(10)
			else: l.name_edit = l.name_edit.left(-1)
		elif k==KEY_ENTER or (g.pad.active and k==KEY_Y): _choose(g,r)
		elif k==KEY_BACKSPACE or (g.pad.active and k==KEY_X): l.name_edit = l.name_edit.left(-1)
		elif k in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
			l.letter = posmod(l.letter+{KEY_LEFT:-1,KEY_RIGHT:1,KEY_UP:-12,KEY_DOWN:12}[k],48)
		elif event.unicode>0:
			var ch := String.chr(event.unicode).to_upper()
			if KEYS.contains(ch): l.name_edit = (l.name_edit+ch).left(10)
	elif k in [KEY_DOWN,KEY_S,KEY_UP,KEY_W]:
		l.slot = posmod(l.slot+(-1 if k in [KEY_UP,KEY_W] else 1),League.SLOTS+1)
	elif k==KEY_ENTER: _choose(g,r)

func draw(h: Control,l: League,pad: bool) -> void:
	var lang := Lang.selected
	var hu := lang==1
	var f: RefCounted = h.font
	h.draw_rect(Rect2(0,0,640,360),INK)
	f.text(h,Vector2(20,20),"VERSENYZŐK" if hu else "DRIVER PROFILES",MINT,2)
	f.text(h,Vector2(513,24),"HELYI PROFILOK" if hu else "ON THIS DEVICE",WHITE,1,true)
	for i in League.RANKS.size():
		h.draw_rect(Rect2(20+i*75,45,73,4),Color(TINT[i]))
	for i in League.SLOTS+1:
		var p := Vector2(20,66+i*35)
		var sel := i==l.slot
		var text := l.driver(i)
		if not i: text = "VENDÉG" if hu else "GUEST"
		elif text.is_empty(): text = "+ ÚJ PROFIL" if hu else "+ NEW DRIVER"
		h.draw_rect(Rect2(p,Vector2(201,32)),MINT if sel else PANEL)
		f.text(h,p+Vector2(10,12),"%02d   "%i+text,INK if sel else WHITE)
		if l.active==i: f.text(h,p+Vector2(151,12),"AKTÍV" if hu else "ACTIVE",INK if sel else MINT)
	for stripe in 9:
		h.draw_rect(Rect2(237,66+stripe*27,383,27),PANEL.lerp(INK,0.035*stripe))
	if l.naming:
		f.text(h,Vector2(257,80),"NÉV" if hu else "NAME",WHITE)
		f.text(h,Vector2(428,96),l.name_edit+"-",MINT,2,true)
		if l.duplicate: f.text(h,Vector2(428,119),"ADJ MEG EGY ÚJ NEVET" if hu else "ENTER A UNIQUE NAME",PINK,1,true)
		for j in 48:
			var p := Vector2(253+j%12*30,137+j/12*28)
			var on := l.letter==j
			h.draw_rect(Rect2(p,Vector2(27,25)),GOLD if on else INK)
			var ch := KEYS[j] if j<KEYS.length() else "<"
			f.text(h,p+Vector2(13,9),"..." if ch==" " else ch,INK if on else WHITE,1,true)
		f.text(h,Vector2(428,279),("Y   " if pad else "ENTER   ")+("LÉTREHOZÁS" if hu else "CREATE DRIVER"),GOLD,1,true)
	elif not l.slot or l.driver(l.slot).is_empty():
		f.text(h,Vector2(428,99),"RANGLISTA" if hu else "RANKED RACING",GOLD,2,true)
		var notes := ["5 BESOROLÓ FUTAM   /   8 LIGA","KÜLÖN SZINT RALI, FORMULA ÉS ORSZÁGÚT","A MENTETT PÁLYÁK ÉS AZ AUTÓK KÖZÖSEK","VENDÉGKÉNT CSAK SZABAD FUTAM"] if hu else ["5 PLACEMENT RACES   /   8 RANKS","SEPARATE ROAD, FORMULA AND RALLY FORM","CIRCUITS AND GARAGE SHARED ON THIS DEVICE","GUEST DRIVERS RACE CASUAL ONLY"]
		for i in notes.size(): f.text(h,Vector2(428,148+i*25),notes[i],WHITE,1,true)
		f.text(h,Vector2(428,279),("VENDÉG" if hu else "PLAY AS GUEST") if not l.slot else ("+ ÚJ PROFIL" if hu else "+ NEW DRIVER"),MINT,1,true)
	else: _card(h,l,l.slot,lang,Vector2(237,66))
	var choose := ("A  BETŰ    X  TÖRLÉS    Y  MENTÉS" if hu else "A  LETTER    X  DELETE    Y  SAVE") if l.naming and pad else (("A" if pad else "ENTER")+("  VÁLASZTÁS" if hu else "  SELECT"))
	f.text(h,Vector2(43,333),choose,GOLD)
	f.text(h,Vector2(486,333),("B" if pad else "ESC")+("  VISSZA" if hu else "  BACK"),WHITE)

func _card(h: Control,l: League,id: int,lang: int,p: Vector2) -> void:
	var f: RefCounted = h.font
	var hu := lang==1
	var rating := l.points(id)
	var rank := League.tier(rating)
	var tone := Color(TINT[rank])
	var races := l.number("races",id)
	var label := League.rank_name(rating,lang) if races>=5 else ("BESOROLÁS " if hu else "PLACEMENT ")+str(races)+"/5"
	f.text(h,p+Vector2(16,14),label,tone,2)
	f.text(h,p+Vector2(294,17),"%d RP"%rating,WHITE)
	h.draw_rect(Rect2(p+Vector2(16,38),Vector2(350,5)),INK)
	h.draw_rect(Rect2(p+Vector2(16,38),Vector2(350*League.progress(rating),5)),tone)
	f.text(h,p+Vector2(16,56),("FUTAM %d   GYŐZELEM %d   DOBOGÓ %d   CSÚCS %d" if hu else "RACES %d   WINS %d   PODIUMS %d   PEAK %d")%[races,l.number("wins",id),l.number("podiums",id),l.number("peak",id,1000)],WHITE)
	f.text(h,p+Vector2(16,74),("SOROZAT %d   TISZTA %d   FELADVA %d" if hu else "STREAK %d   CLEAN %d   RETIRED %d")%[l.number("streak",id),l.number("clean",id),l.number("dnf",id)],WHITE)
	for i in 3:
		f.text(h,p+Vector2(16+i*121,96),League.DISCIPLINES[i][lang]+"  %d/%d"%[l.skill([0,10,11][i],id)+1,League.Pilot.LEVELS],MINT)
	f.text(h,p+Vector2(16,120),"UTOLSÓ FUTAMOK            HELY    SZINT     RP" if hu else "RECENT RACES              PLACE   LEVEL     RP",GOLD)
	var j := 0
	for entry: Array in l.results(id):
		var y := 139+j*16
		f.text(h,p+Vector2(16,y),Route.NAMES[entry[0]],WHITE)
		f.text(h,p+Vector2(172,y),str(entry[1]) if entry[1] else "DNF",WHITE)
		f.text(h,p+Vector2(220,y),str(entry[2]),WHITE)
		f.text(h,p+Vector2(280,y),"%+d"%entry[3],MINT if entry[3]>=0 else PINK)
		j += 1

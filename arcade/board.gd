extends RefCounted
const Match := preload("res://arcade/round.gd")
const School := preload("res://arcade/school.gd")
const Venue := preload("res://arcade/venue.gd")
const Kit := Venue.Kit
const Lang := preload("res://ui/language.gd")
const INK := Color("141429")
const PANEL := Color("201f3c")
const SOFT := Color("b4b1da")
const PAPER := Color("fff3db")
const MINT := Kit.MINT
const GOLD := Kit.GOLD
const ROSE := Kit.ROSE
const GOALS := [
	["KEEP THE BALL IN THE AIR. BEAT YOUR TOUCH STREAK.","TARTSD A LABDÁT A LEVEGŐBEN. DÖNTSD MEG A REKORDOD."],
	["SCORE IN THE PINK GOAL. FIRST TO 3 OR LEAD AT TIME.","LŐJ A RÓZSASZÍN KAPUBA. 3 GÓL VAGY ELŐNY A VÉGÉN."],
	["GUIDE THE HEAVY CORE THROUGH SIX ZONES IN ORDER.","VEZESD A NEHÉZ LABDÁT SORBAN A HAT ZÓNÁBA."],
	["HIT ALL SIX BULLSEYES ON THE FAR WALL WITH THE BALL.","TALÁLD EL A TÚLSÓ FAL HAT CÉLTÁBLÁJÁT A LABDÁVAL."],
	["BEAT YOUR RIVAL THROUGH 20 GATES OVER TWO LAPS.","GYŐZD LE A RIVÁLIST KÉT KÖRÖN ÁT. 20 KAPU."],
	["DEFEND THE MINT GOAL. STOP 7 OF 10 SHOTS.","VÉDD A ZÖLD KAPUT. HÁRÍTS 10 LÖVÉSBŐL HETET."],
	["SMASH ALL 18 CRYSTALS WITH THE HEAVY BALL.","TÖRD ÖSSZE MIND A 18 KRISTÁLYT A NEHÉZ LABDÁVAL."],
	["DROP THE ORBIT BALL THROUGH THE HOOP THREE TIMES.","EJTSD A LABDÁT HÁROMSZOR A GYŰRŰBE FELÜLRŐL."],
	["SINK EACH BALL IN THE POCKET OF ITS OWN COLOUR.","JUTTASD A LABDÁKAT AZ AZONOS SZÍNŰ LYUKAKBA."],
	["FLY THROUGH 12 GOLD GATES BEFORE TIME RUNS OUT.","REPÜLJ ÁT 12 ARANY KAPUN AZ IDŐ LEJÁRTA ELŐTT."]]
const TIPS := [
	["NO CLOCK. UNLIMITED BOOST. TRY A WALL LAUNCH.","NINCS IDŐKORLÁT. PRÓBÁLD KI A FALRÓL UGRÁST."],
	["APPROACH LOW. JUMP JUST BEFORE THE HIT TO SHOOT.","A LAPOS LÖVÉSHEZ KÖZVETLENÜL ÜTÉS ELŐTT UGORJ."],
	["USE SHORT TAPS AND GO WIDE BEFORE EACH TURN.","FINOMAN ÉRINTSD. NAGY ÍVBEN KÖZELÍTS A KANYARHOZ."],
	["USE THE BLUE LAUNCH PAD FOR THE TOP ROW.","A KÉK UGRATÓVAL CÉLOZD MEG A FELSŐ SORT."],
	["BLUE PADS LAUNCH YOU. GOLD PADS REFILL BOOST.","A KÉK MEGDOB. AZ ARANY VISSZATÖLTI A TURBÓT."],
	["MATCH THE INCOMING ANGLE. JUMP FOR HIGH SHOTS.","FORDULJ A LABDA FELÉ. A MAGAS LÖVÉSHEZ UGORJ."],
	["LINE UP TWO ROWS WITH ONE FLIP INTO THE CORE.","EGY SZALTÓVAL AKÁR KÉT SORT IS ELSÖPÖRHETSZ."],
	["ROLL IT ONTO A BLUE PAD OR LOB IT YOURSELF.","GURÍTSD KÉK UGRATÓRA VAGY EMELD ÁT TE MAGAD."],
	["POCKETS PULL NEARBY MATCHING BALLS TOWARDS THEM.","A LYUKAK MAGUKHOZ HÚZZÁK A MEGFELELŐ LABDÁT."],
	["PULL BACK IN THE AIR. FEATHER UNLIMITED BOOST.","HÚZD HÁTRA A KART. ADAGOLD A VÉGTELEN TURBÓT."]]
const ALERT := {"STUNT":["AIR GATE","LÉGI KAPU"],"RESET":["FLIP RESET","ÚJ SZALTÓ"],"GOAL":["GOAL!","GÓL!"],"RIVAL":["RIVAL SCORES","ELLENFÉL GÓLJA"],"SAVE":["SAVED!","VÉDÉS!"],
	"MISS":["BEATEN","GÓLT KAPTÁL"],"NEXT":["NEXT GOAL WINS","ARANYGÓL"],"AIR":["AERIAL","LÉGI ÉRINTÉS"],
	"POCKET":["POCKET!","TALÁLAT!"],"DUNK":["SWISH!","KOSÁR!"],"FLIP":["FLIP HIT","SZALTÓ"],
	"GATE":["CHECKPOINT","KAPU"],"CHAIN":["JUGGLE","DEKÁZÁS"],"BREAK":["SHATTER","TÖRÉS"]}
var jet := preload("res://arcade/rush_board.gd").new()
var hu := 0

func t(en: String,hungarian: String) -> String:
	return hungarian if hu else en

func rect(h: Control,x: float,y: float,w: float,height: float,c: Color) -> void:
	h.draw_rect(Rect2(x,y,w,height),c)

func label(h: Control,x: float,y: float,s: String,c := PAPER,k := 1,center := false) -> void:
	h.font.text(h,Vector2(x,y),s,c,k,center,true)

func stamp(ms: int) -> String:
	return "%d:%02d.%02d"%[ms/60000,ms/1000%60,ms/10%100]

# Pixel bands, a striped setting sun and two layers of the Leonida skyline.
# Leave the left of the banner dark for both languages and the longest title.
func _horizon(h: Control,id: int,accent: Color) -> void:
	var field := Color(Venue.FIELD[id])
	var sky := Color(Venue.SKY[id])
	var dusk := field.lerp(INK,0.58)
	var glow := field.lerp(sky,0.52)
	for i in 9:
		var y := 62+i*6
		var shade := dusk.lerp(glow,i/8.0)
		rect(h,247,y,363,5 if i==8 else 6,shade)
		rect(h,247,y,203,5 if i==8 else 6,shade.lerp(INK,0.62))
		for j in 4:
			rect(h,450+j*6,y,6,5 if i==8 else 6,shade.lerp(INK,0.50-j*0.13))
	var x := 554+(id*7)%13
	var sun := Vector2(x,89)
	h.draw_circle(sun,22,accent.lerp(sky,0.42))
	h.draw_circle(sun,19,accent.lerp(PAPER,0.33))
	for i in 4:
		rect(h,x-22,89+i*5,44,i*0.6+1,glow.lerp(field,0.23))
	for i in 14:
		var height := 5+(i*11+id*3)%17
		var left := 470+i*10
		rect(h,left,115-height,10,height,field.lerp(INK,0.32))
		if i%4==0: rect(h,left+4,109-height,1,6,SOFT)
	for i in 23:
		var height := 3+(i*7+id*5)%13
		var left := 462+6*i
		rect(h,left,115-height,5,height,INK)
		if height>8: rect(h,left+1,117-height,2,2,accent)

func _hub(h: Control,a: RefCounted,pad: bool) -> void:
	var id: int = a.choice
	var accent := Color(Venue.PAINT[id])
	rect(h,0,0,640,360,Color("101025ed"))
	rect(h,19,18,602,324,INK)
	rect(h,19,18,602,3,accent)
	label(h,32,31,"AFTERBURN",PAPER,3)
	if not a.lesson: label(h,211,39,("VIEW" if pad else "F1")+"   JET RALLY  >",accent)
	label(h,408,39,("L3" if pad else "F9")+("   "+t("EVENTS","ESEMÉNYEK") if a.lesson else "   "+t("SCHOOL","ISKOLA")),GOLD)
	if not a.lesson:
		rect(h,510,30,99,23,PANEL)
		label(h,519,39,("R3" if pad else "F8")+"  "+t("GARAGE","GARÁZS"),MINT)
	if a.lesson:
		_school(h,a,pad)
		return
	for i in 10:
		var y := 62+i*25
		rect(h,29,y,208,23,accent if id==i else PANEL)
		var color := INK if i==id else SOFT
		h.font.text(h,Vector2(39,y+8),"%02d"%(i+1),color)
		h.font.text(h,Vector2(65,y+8),Match.TITLES[i],INK if id==i else PAPER)
		if i in [1,4,5]: h.font.text(h,Vector2(195,y+8),"VS",color)
		if id==i: h.font.text(h,Vector2(218,y+8),">",INK)
	rect(h,247,62,363,248,PANEL)
	_horizon(h,id,accent)
	label(h,263,73,Match.TITLES[id],PAPER,2)
	var group := t("FREE PLAY","SZABAD JÁTÉK") if id==0 else (t("RIVAL","RIVÁLIS") if id in [1,4] else t("CHALLENGE","KIHÍVÁS"))
	if Match.TIMES[id]>0: group += "  /  %d S"%Match.TIMES[id]
	if Match.KINDS[id]>=0: group += "  /  "+Match.Orb.NAMES[a.kind if id in [0,1] else Match.KINDS[id]]
	if id in [0,1]: group += "  /  "+Match.Orb.TRAIT[a.kind][hu]
	label(h,263,98,group,accent)
	label(h,263,130,GOALS[id][hu])
	label(h,263,148,TIPS[id][hu],SOFT)
	rect(h,261,165,334,1,Color("444362"))
	if id in [1,4,5]:
		label(h,263,177,t("DIFFICULTY","NEHÉZSÉG"),SOFT)
		for j in 25: rect(h,377+j*5,176,4,9,accent if j<a.level else INK)
		label(h,548,177,"< %02d / 25 >"%a.level,accent,1,true)
	elif id==0:
		label(h,263,177,t("BALL","LABDA"),SOFT)
		label(h,518,177,"< "+Match.Orb.NAMES[a.kind]+" >",accent,1,true)
	else:
		label(h,263,177,t("GOLD  /  SILVER","ARANY  /  EZÜST"),SOFT)
		label(h,496,177,"%d S  /  %d S"%[Match.GOLD[id],Match.SILVER[id]],GOLD)
	label(h,263,202,"LB / RB" if pad else "Q / E",SOFT)
	var style := "SHORE" if a.garage.live.values[1] else "PRECISION"
	label(h,337,202,"< "+a.garage.live.spec[1].to_upper()+" >   "+style,MINT)
	label(h,263,227,t("BEST","REKORD"),SOFT)
	var value := "-"
	if a.best>0: value = str(a.best) if id in [0,5] else stamp(a.best)
	value += ["","   "+t("BRONZE","BRONZ"),"   "+t("SILVER","EZÜST"),"   "+t("GOLD","ARANY")][a.badge]
	label(h,332,227,value,GOLD)
	if id in [0,1]:
		rect(h,469,220,126,21,INK)
		h.draw_circle(Vector2(478,230),4,Match.Orb.TINT[a.kind])
		label(h,488,227,("START " if pad else "T  ")+Match.Orb.NAMES[a.kind]+"  %d/5"%(a.kind+1),Match.Orb.TINT[a.kind])
	rect(h,261,245,334,1,Color("444362"))
	_controls(h,pad,259)
	rect(h,261,291,334,17,accent)
	h.font.text(h,Vector2(428,296),("A" if pad else "ENTER")+"    "+t("PLAY","INDÍTÁS"),INK,1,true)
	var instructions := ("X" if pad else "F3")+t("   SETUP     ","   BEÁLLÍTÁSOK     ")+("DPAD" if pad else t("ARROWS","NYILAK"))
	instructions += t("   EVENT / LEVEL     ","   ESEMÉNY / SZINT     ")+("B" if pad else "ESC")+t("   LEAVE","   KILÉPÉS")
	label(h,320,323,instructions if not a.save_error else t("COULD NOT SAVE RECORD","SIKERTELEN MENTÉS"),PAPER,1,true)

var tools := preload("res://ui/afterburn.gd").new()

func _controls(h: Control,pad: bool,y: int,x := 428) -> void:
	var c = h.game.arcade.controls
	var drive := "RT/LT" if pad else tools.shortcut(c,c.FORWARD,false)+"/"+tools.shortcut(c,c.REVERSE,false)
	var row1 := drive+t(" DRIVE   "," GÁZ/FÉK   ")+tools.shortcut(c,c.JUMP,pad)+t(" JUMP   "," UGRÁS   ")+tools.shortcut(c,c.BOOST,pad)+t(" BOOST   "," TURBÓ   ")+tools.shortcut(c,c.CAM,pad)+" CAM"
	var row2 := tools.shortcut(c,c.SLIDE,pad)+t(" SLIDE/ROLL   "," CSÚSZÁS/ORSÓ   ")+tools.shortcut(c,c.LEFT_ROLL,pad)+"/"+tools.shortcut(c,c.RIGHT_ROLL,pad)+t(" ROLL   "," ORSÓ   ")+tools.shortcut(c,c.REAR,pad)+t(" REAR"," HÁTRA")
	label(h,x,y,row1.left(55),PAPER,1,true)
	label(h,x,y+15,row2.left(55),SOFT,1,true)

func _radar(h: Control,r: Match) -> void:
	var center := Vector2(53,293)
	var scale := minf(43/r.depth,40/r.width)
	var ext := Vector2(r.width,r.depth)*scale
	h.draw_rect(Rect2(center-ext,2*ext),Color("12132bda"))
	h.draw_rect(Rect2(center-ext,2*ext),SOFT,false,1)
	h.draw_line(center-Vector2(ext.x,0),center+Vector2(ext.x,0),Color("544c6f"))
	if r.mode in [Match.DUEL,Match.SAVE,Match.LAB]:
		for side in [-1,1]:
			rect(h,center.x-r.goal_w*scale,center.y+ext.y*side-1,2*r.goal_w*scale,2,ROSE if side<0 else MINT)
	for i in r.marks.size():
		if r.park or r.cleared[i]: continue
		var m := r.marks[i]
		var col := SOFT
		if r.mode==Match.POOL: col = Match.Orb.TINT[r.balls[i].kind]
		h.draw_circle(center+Vector2(m.x,m.z)*scale,1.8,col)
	if r.park:
		for i in r.park.points.size():
			var gate: Vector3 = r.park.points[i]
			if i>=r.park.index: h.draw_circle(center+Vector2(gate.x,gate.z)*scale,3 if i==r.park.index else 1.65,GOLD if i==r.park.index else MINT)
	if r.mode!=Match.LAB or (r.school and not r.ball().live):
		var p := r.target()
		h.draw_circle(center+Vector2(p.x,p.z)*scale,4.0,GOLD,false,1.2)
	for b in r.balls:
		if b.live: h.draw_circle(center+Vector2(b.p.x,b.p.z)*scale,2.4,Match.Orb.TINT[b.kind])
	for c in [r.bot,r.player]:
		if not c: continue
		var point := center+Vector2(c.p.x,c.p.z)*scale
		var dir := Vector2(c.face().x,c.face().z).normalized()
		if dir.is_zero_approx(): dir = Vector2.UP
		var side := dir.orthogonal()
		h.draw_colored_polygon(PackedVector2Array([point+dir*5,point+side*3-dir*3,point-side*3-dir*3]),PAPER if c==r.player else ROSE)

func _pointer(h: Control,a: RefCounted,point: Vector3,tint: Color,title: String) -> void:
	var camera: Camera3D = a.arena.cam
	var screen := camera.unproject_position(point)/float(h.game.view.factor)
	var delta := screen-Vector2(320,180)
	if camera.is_position_behind(point): delta *= -1
	elif absf(delta.x)<292 and absf(delta.y)<135: return
	if not delta.is_finite() or delta.length()<1: delta = Vector2.DOWN
	var dir := delta.normalized()
	var p := Vector2(320,180)+dir*minf(264/maxf(0.01,absf(dir.x)),110/maxf(0.01,absf(dir.y)))
	var s := dir.orthogonal()*5
	h.draw_colored_polygon(PackedVector2Array([p+dir*10,p+s,p-s]),tint)
	label(h,p.x,p.y-13,title,tint,1,true)

func draw(h: Control,a: RefCounted) -> void:
	hu = int(Lang.selected==1)
	var pad: bool = a.pad_hints and h.game.pad.active
	if h.game.pad.layout.configuring():
		h.game.pad.layout.draw(h)
		return
	if a.state==a.GARAGE:
		a.garage.draw(h,self,pad)
		return
	if a.state==a.SETUP:
		tools.settings(h,self,a.controls,pad)
		return
	if a.state==a.PLAY: a.arena.guide.draw(h,a.arena.cam,Vector3.ZERO)
	if a.rush_menu:
		jet.draw(h,self,a,pad)
		return
	if a.state==a.HUB:
		_hub(h,a,pad)
		return
	var r: Match = a.run
	var c := r.player
	var id := r.mode
	var title: String = Match.TITLES[id]
	var str_score := "%02d / %02d"%[r.score,Match.GOALS[id]]
	if r.school: title = School.TITLE[a.lesson][hu]
	elif id==Match.LAB and not r.marks.is_empty(): title += "   "+t("RINGS ","GYŰRŰ ")+str(r.rings)
	if r.school:
		str_score = "%d / %d"%[r.score,r.school.count]
		if a.lesson==School.SLALOM and r.school.drift>=0.15: str_score += "  +"
	elif id==Match.DUEL: str_score = "%d - %d"%[r.score,r.against]
	elif id==Match.LAB: str_score = "%d  /  %d"%[r.chain,maxi(a.best,r.best_chain)]
	elif id==Match.SAVE: title += "   %02d/10"%mini(10,r.attempt+1)
	elif id==Match.SPRINT: title = ("1ST" if r.score>=r.against else "2ND")+"   "+t("LAP","KÖR")+" %d/2"%mini(2,1+r.score/10)
	if r.park:
		title = t("BUILD","ÉPÍTÉS") if r.park.editing else (t("MY COURSE","SAJÁT PÁLYA") if r.park.custom else "SHORE RUN")
		str_score = "%d / 24"%r.park.points.size() if r.park.editing else "%d / %d"%[r.park.index,r.park.points.size()]
	if r.finished:
		_results(h,a,r,pad)
		return
	rect(h,12,12,158,43,Color("14142bea"))
	rect(h,12,12,3,43,MINT)
	label(h,24,20,title,MINT)
	label(h,24,34,str_score,PAPER,2)
	var limit: int = School.LIMIT[a.lesson] if r.school else Match.TIMES[id]
	var elapsed := maxf(0,limit-r.time) if limit>0 else r.time
	if r.park:
		elapsed = r.park.ticks/120.0
		if not r.park.editing and not r.park.finished: _pointer(h,a,r.target(),GOLD,t("GATE","KAPU"))
		if r.park.best and not r.park.editing:
			label(h,320,46,t("BEST  ","REKORD  ")+stamp(roundi(r.park.best*1000.0/120)),MINT,1,true)
		if r.park.finished:
			label(h,320,93,t("NEW RECORD","ÚJ REKORD") if r.park.improved else t("FINISH","CÉL"),GOLD,3,true)
	rect(h,254,12,132,28,Color("14142be8"))
	label(h,320,19,t("OVERTIME","RÁADÁS") if r.sudden else stamp(roundi(elapsed*1000)),ROSE if elapsed<(1 if r.school else 10) and limit else GOLD,2,true)
	rect(h,485,12,143,28,Color("14142be8"))
	var tracking := t("BALL CAM","LABDAKAMERA") if r.ball() and r.ball().live else t("GATE CAM","KAPUKAMERA")
	label(h,556,22,tools.shortcut(a.controls,a.controls.CAM,pad)+"  "+(tracking if a.lock else t("CAR CAM","AUTÓKAMERA")),PAPER,1,true)
	_radar(h,r)
	var center := Vector2(576,295)
	h.draw_circle(center,40,Color("14142be6"))
	for i in 25:
		var theta := 2.45+i*4.52/24
		var n := Vector2.from_angle(theta)
		h.draw_line(center+n*31,center+n*38,GOLD if c.fuel>4*i else Color("443c61"),4)
	label(h,576,286,"%03d"%ceili(c.fuel),PAPER,2,true)
	label(h,576,305,t("BOOST","TURBÓ"),GOLD,1,true)
	label(h,576,335,"%d KM/H"%roundi(c.v.length()*3.6/(1.0 if c.shore else Match.Car.Profile.S)),PAPER,1,true)
	if not c.grounded:
		label(h,576,237,t("DODGE","SZALTÓ") if c.dodge>0 else t("IN AIR","REPÜLÉS"),MINT,1,true)
		rect(h,544,247,64*clampf(c.dodge/1.25,0,1),3,MINT)
	if r.ball() and r.ball().live: _pointer(h,a,r.ball().p,Kit.ICE,t("BALL","LABDA"))
	if id!=Match.LAB or (r.school and not r.ball().live): _pointer(h,a,r.target(),GOLD,t("TARGET","CÉL"))
	var prompt: String = GOALS[id][hu]
	if r.school:
		prompt = School.AIM[a.lesson][hu]+"    "+("VIEW" if pad else "BACKSPACE")+t("  RETRY","  ÚJRA")
		if a.lesson==School.SLALOM:
			rect(h,24,49,126,2,SOFT)
			rect(h,24,49,126*minf(1,r.school.drift/0.15),2,GOLD)
	elif id==Match.LAB:
		prompt = Match.Orb.NAMES[r.ball().kind]+"   "+tools.shortcut(a.controls,a.controls.LOB,pad)+" / "+tools.shortcut(a.controls,a.controls.CYCLE,pad)+t("   LOB / BALL","   EMELÉS / LABDA")
	elif id==Match.POOL:
		prompt = Match.Orb.NAMES[r.ball().kind]+"    "+tools.shortcut(a.controls,a.controls.CYCLE,pad)+t("   SWITCH BALL","   LABDAVÁLTÁS")
	elif r.time>8 and id not in [Match.DUEL,Match.SAVE]:
		prompt = ("START" if pad else "ESC")+t("  PAUSE","  SZÜNET")
	if id==Match.LAB and not r.school:
		var toggle := "L3" if pad else "F1"
		if r.park:
			var cycle: String = tools.shortcut(a.controls,a.controls.CYCLE,pad)
			if r.park.editing:
				prompt = tools.shortcut(a.controls,a.controls.BALL_RESET,pad)+t("  PLACE   ","  KAPU   ")+tools.shortcut(a.controls,a.controls.LOB,pad)+t("  UNDO   ","  VISSZA   ")+cycle+t("  SAVE AND RACE","  MENTÉS ÉS RAJT")
				if r.park.rejected: prompt = t("3 TO 24 GATES   /   MINIMUM GAP 8 M   /   KEEP CLEAR OF WALLS","3-24 KAPU   /   LEGALÁBB 8 M TÁVOLSÁG   /   KERÜLD A FALAT")
			else:
				prompt = cycle+(t("  SHORE RUN","  SHORE RUN") if r.park.custom else t("  BUILD","  ÉPÍTÉS"))+"    "+tools.shortcut(a.controls,a.controls.CAR_RESET,pad)+t("  RETRY","  ÚJRA")
			prompt += "    "+toggle+t("  EXIT","  KILÉPÉS")
		elif not a.tape_session and not a.training.recording:
			prompt += "    "+toggle+"  SHORE RUN"
	rect(h,312-3*prompt.length(),328,16+6*prompt.length(),18,Color("14142bda"))
	label(h,320,334,prompt,PAPER,1,true)
	if r.countdown>0:
		label(h,320,106,str(ceili(r.countdown)),GOLD,5,true)
		label(h,320,153,School.TIP[a.lesson][hu] if r.school else TIPS[id][hu],PAPER,1,true)
	elif r.notice_time>0 and ALERT.has(r.notice):
		var msg: String = ALERT[r.notice][hu]
		if r.notice=="CHAIN": msg += "  X%d"%r.chain
		if r.notice=="GATE" and r.score>0 and r.splits.size()>=r.score and a.best_splits.size()>=r.score:
			var diff: float = r.splits[r.score-1]-a.best_splits[r.score-1]
			msg += "  %+.2f S"%diff
		label(h,320,69+pow(1-r.notice_time/1.1,3)*7,msg,r.notice_color,2,true)
	if a.debug:
		tools.inspect(h,self,a)
		if a.state==a.PAUSED:
			label(h,320,201,t("PAUSED  /  F8 STEP   ESC RESUME","SZÜNET  /  F8 LÉPTETÉS   ESC TOVÁBB"),GOLD,1,true)
			return
	if a.state==a.PAUSED:
		rect(h,0,0,640,360,Color("121128bc"))
		rect(h,132,79,376,207,INK)
		rect(h,132,79,376,3,MINT)
		label(h,320,97,School.TITLE[a.lesson][hu] if r.school else Match.TITLES[id],MINT,2,true)
		label(h,320,123,School.AIM[a.lesson][hu] if r.school else GOALS[id][hu],PAPER,1,true)
		label(h,320,139,School.TIP[a.lesson][hu] if r.school else TIPS[id][hu],SOFT,1,true)
		_controls(h,pad,164,320)
		label(h,320,199,t("JUMP AGAIN WITH A DIRECTION TO FLIP. NEUTRAL TO DOUBLE.","UGORJ MÉG EGYSZER IRÁNNYAL A SZALTÓHOZ. ÜRESEN DUPLA."),GOLD,1,true)
		var hint := "F5  "+t("TELEMETRY","TELEMETRIA")
		if id==0 and not r.school: hint += "    "+tools.shortcut(a.controls,a.controls.CAR_RESET,pad)+" / "+tools.shortcut(a.controls,a.controls.BALL_RESET,pad)+t("  CAR / BALL RESET","  AUTÓ / LABDA VISSZA")
		elif not r.school: hint += "    "+tools.shortcut(a.controls,a.controls.CAR_RESET,pad)+t("  RECOVER / NO RECORD","  MENTÉS / NINCS REKORD")
		label(h,320,216,hint,SOFT,1,true)
		label(h,320,250,t("A  RESUME   X  RETRY   B  EVENT LIST","A  TOVÁBB   X  ÚJRA   B  ESEMÉNYEK") if pad else t("ENTER  RESUME   R  RETRY   BACKSPACE  EVENT LIST","ENTER  TOVÁBB   R  ÚJRA   BACKSPACE  ESEMÉNYEK"),PAPER,1,true)

func _results(h: Control,a: RefCounted,r: Match,pad: bool) -> void:
	var age: float = a.result_time
	var u := clampf(age*2,0,1)
	var color := GOLD if r.won else ROSE
	rect(h,0,0,640,34*u,INK)
	rect(h,0,360-34*u,640,34*u,INK)
	if age<0.24: return
	var y := 55-64*pow(1-u,3)
	rect(h,141,y,358,111,Color("17162bf1"))
	rect(h,141,y,358,3,color)
	label(h,320,y+13,School.TITLE[a.lesson][hu] if r.school else Match.TITLES[r.mode],SOFT,1,true)
	var msg := t("WINNER","GYŐZTES") if r.won else t("TRY AGAIN","PRÓBÁLD ÚJRA")
	if r.won and r.mode not in [1,4]: msg = t("CLEARED","TELJESÍTVE")
	if r.mode==4 and not r.won: msg = "2ND" if hu==0 else "2. HELY"
	label(h,320,y+31,msg,color,3,true)
	var stats := stamp(roundi(r.time*1000))
	if r.school: stats += "    %d / %d"%[r.score,r.school.count]
	elif r.mode==1: stats += "    %d - %d"%[r.score,r.against]
	else: stats += "    %d / %d"%[r.score,10 if r.mode==5 else Match.GOALS[r.mode]]
	label(h,320,y+65,stats,PAPER,2,true)
	if age>0.63:
		var medal: String = ["",t("BRONZE","BRONZ"),t("SILVER","EZÜST"),t("GOLD","ARANY")][r.medal]
		if r.assisted: medal = t("RECOVERY USED / NO RECORD","MENTÉS MIATT NINCS REKORD")
		if r.fresh: medal += "   "+t("NEW BEST","ÚJ REKORD")
		label(h,320,y+92,medal if r.won else (School.TIP[a.lesson][hu] if r.school else TIPS[r.mode][hu]),color,1,true)
	if r.won:
		for i in 44:
			var p := Vector2(18+(i*87)%603+sin(i+age*3)*11,fmod(age*(45+i%14*4)+13*i,355))
			if p.y<35 or p.y>322 or (p.x>130 and p.x<510 and p.y<175): continue
			rect(h,p.x,p.y,2+i%4,3,[MINT,GOLD,ROSE,PAPER][i%4])
	if h.game.home.stage>=0:
		label(h,320,13,"WORLD TOUR   %d/25"%a.tour.total(),MINT,1,true)
		label(h,320,338,h.game.home.prompt(h.game,pad),PAPER,1,true)
	else: label(h,320,338,t("A  RETRY     B  EVENT LIST","A  ÚJRA     B  ESEMÉNYEK") if pad else t("ENTER  RETRY     ESC  EVENT LIST","ENTER  ÚJRA     ESC  ESEMÉNYEK"),PAPER,1,true)

func _school(h: Control,a: RefCounted,pad: bool) -> void:
	var id: int = a.lesson
	var accent := Color(Venue.PAINT[id])
	var medals := [PANEL,Color("d59065"),Color("c2d2ec"),GOLD]
	for i in range(1,School.TITLE.size()):
		var y := 62+(i-1)*50
		var medal := clampi(int(a.config.get_value("medal","school-v4-%d-%d"%[i,a.body],0)),0,3)
		rect(h,29,y,208,47,accent if id==i else PANEL)
		var ink := INK if i==id else PAPER
		label(h,40,y+11,"%02d   "%i+School.TITLE[i][hu],ink)
		label(h,40,y+29,"%02d S"%School.LIMIT[i],ink if i==id else SOFT)
		for j in 3:
			rect(h,163+j*19,y+26,15,9,INK)
			if j<medal: rect(h,165+j*19,y+28,11,5,medals[medal])
	rect(h,247,62,363,248,PANEL)
	_horizon(h,id,accent)
	label(h,263,73,School.TITLE[id][hu],PAPER,2)
	label(h,263,97,t("DRIVING SCHOOL","VEZETÉSI ISKOLA")+"  /  %02d S"%School.LIMIT[id],accent)
	label(h,263,130,School.AIM[id][hu])
	label(h,263,148,School.TIP[id][hu],SOFT)
	rect(h,261,165,334,1,Color("444362"))
	label(h,263,177,t("GOLD  /  SILVER","ARANY  /  EZÜST"),SOFT)
	label(h,455,177,"%.2f S  /  %.2f S"%[School.GOLD[id],School.SILVER[id]],GOLD)
	label(h,263,202,"LB / RB" if pad else "Q / E",SOFT)
	label(h,390,202,"< "+Match.Car.NAMES[a.body]+" >",MINT)
	label(h,263,227,t("BEST","REKORD"),SOFT)
	label(h,390,227,stamp(a.best) if a.best else "-",medals[a.badge] if a.badge else SOFT)
	rect(h,261,245,334,1,Color("444362"))
	_controls(h,pad,259)
	rect(h,261,291,334,17,accent)
	h.font.text(h,Vector2(428,296),("A" if pad else "ENTER")+"    "+t("PLAY","INDÍTÁS"),INK,1,true)
	var hint := ("X" if pad else "F3")+t("   SETUP     ","   BEÁLLÍTÁSOK     ")+("DPAD" if pad else t("ARROWS","NYILAK"))
	hint += t("   DRILL / CAR     ","   GYAKORLAT / AUTÓ     ")+("B" if pad else "ESC")+t("   EVENTS","   ESEMÉNYEK")
	label(h,320,323,hint if not a.save_error else t("COULD NOT SAVE RECORD","SIKERTELEN MENTÉS"),PAPER,1,true)

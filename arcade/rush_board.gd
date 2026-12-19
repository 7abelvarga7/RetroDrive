extends RefCounted
const Tour := preload("res://arcade/tour.gd")
const Orb := preload("res://arcade/orb.gd")
const Match := preload("res://arcade/round.gd")
const INK := Color("12132a")
const GLASS := Color("14142ce9")
const PLUM := Color("252544")
const WHITE := Color("fff4db")
const MUTED := Color("b7bad5")
const GOLD := Color("ffc153")
const PINK := Color("ff6c95")
const SKY := Color("61d5ff")
const MINT := Color("57f4d0")
const RULES := [["PACE DUEL","PÁRBAJ"],["BALL RELAY","VÁLTÓ"],["TIME BANK","IDŐBANK"],["SLALOM","SZLALOM"],["FREESTYLE","SZABAD"]]
const BRIEF := [
	["Beat the pace car. Rings slow it down.","Előzd meg az autót. A gyűrű lassítja."],
	["Shoot ahead, then chase your ball.","Lődd előre a labdát, majd érd utol."],
	["Each gate buys time. Chain rings for more.","Minden kapu időt ad. Építs sorozatot."],
	["Cut across lanes and launch through blue.","Válts sávot és ugrass át a kék gyűrűn."],
	["Free boost. Fly through blue, shoot pink.","Végtelen turbó. Kék autóval, rózsaszín labdával."]]
const NOTICE := {"RETRY":["TRY THE SHOT AGAIN","PRÓBÁLD ÚJRA"],"AIR":["AIR RING","LÉGI GYŰRŰ"],"ROCKET":["POWER SHOT","ERŐLÖVÉS"],"GOAL":["GOAL","GÓL"],"LINE":["CLEAN LINE","TISZTA ÍV"],"GATE":["GATE","KAPU"],"STAMP":["TOUR STAMP","PECSÉT"],"HIT":["TOUCH","ÉRINTÉS"],"RESET":["FLIP RESET","ÚJ SZALTÓ"]}
const LEVEL := ["CRUISE","ROOKIE","SPORT","PRO","ELITE","MASTER","APEX"]

func click(a: RefCounted,g: Node,p: Vector2) -> void:
	if p.y<49: a.key(g,KEY_F1 if p.x<450 else KEY_F8)
	elif p.x<266:
		if p.y<80: a.key(g,KEY_PAGEUP if p.x<140 else KEY_PAGEDOWN)
		elif p.y<230:
			a.tour.select(a.tour.page*5+floori((p.y-80)/30))
			a.preview()
		elif p.y<258: a.key(g,KEY_F6)
		elif p.y<290: a.key(g,KEY_F9)
		elif p.y<320: a.key(g,KEY_M)
		else: a.key(g,KEY_F3)
	elif p.y>=288: a.key(g,KEY_ENTER)
	elif p.y>=258: a.key(g,KEY_Q if p.x<447 else KEY_E)
	elif p.y>=225: a.key(g,KEY_LEFT if p.x<447 else KEY_RIGHT)

func _map(h: Control,b: RefCounted,t: Tour,box: Rect2,r: RefCounted = null) -> void:
	var road := t.route
	var mid := road.bounds.get_center()
	var scale := minf(box.size.x/road.bounds.size.x,box.size.y/road.bounds.size.y)
	var origin := box.get_center()
	var hue: Color = Tour.HUES[t.page]
	var path := PackedVector2Array()
	var n := 110 if r else 200
	for i in n+1: path.append(origin+(road.at(road.total*i/n)-mid)*scale)
	h.draw_polyline(path,INK,7 if not r else 4)
	h.draw_polyline(path,hue,3 if not r else 2)
	if not r:
		for i in Tour.SECTORS[t.index]:
			var p := origin+(road.at(road.total*(i+1)/Tour.SECTORS[t.index])-mid)*scale
			h.draw_circle(p,3.8,INK)
			h.draw_circle(p,2.1,WHITE)
	h.draw_rect(Rect2(path[0]-Vector2(3,3),Vector2(6,6)),GOLD)
	if r:
		if r.bot: h.draw_circle(origin+(road.at(r.rush.ghost_s)-mid)*scale,3,PINK)
		var dest := origin+(road.at(r.rush.spacing*(r.score+1))-mid)*scale
		h.draw_circle(dest,3,GOLD)
		var car := origin+Vector2(r.player.p.x,r.player.p.z)*scale
		h.draw_circle(car,4,INK)
		h.draw_circle(car,2.7,WHITE)
	else:
		var dot := origin+(road.at(h.game.arcade.clock*89)-mid)*scale
		h.draw_circle(dot,4.4,INK)
		h.draw_circle(dot,2.9,PINK)

func _menu(h: Control,b: RefCounted,a: RefCounted,pad: bool) -> void:
	var t: Tour = a.tour
	var id := t.index
	var rule: int = Tour.RULE[id]
	var hue: Color = Tour.HUES[t.page]
	var score := t.stars(t.page)
	var name: String = t.driver if t.slot else b.t("GUEST","VENDÉG")
	b.rect(h,0,0,640,360,Color("101126f9"))
	b.rect(h,0,0,640,4,hue)
	for i in 4:
		var p := Vector2(18+i*9,39)
		h.draw_colored_polygon(PackedVector2Array([p,p+Vector2(9,-21),p+Vector2(15,-21),p+Vector2(6,0)]),hue.lerp(INK,i*0.17))
	b.label(h,70,21,"JET RALLY",WHITE,3)
	b.label(h,258,26,"LEONIDA  /  "+name,hue)
	b.label(h,513,26,("R3" if pad else "F8")+"  "+b.t("GARAGE","GARÁZS"),GOLD)
	b.rect(h,18,53,242,24,PLUM)
	b.label(h,30,62,"<  0%d   %s  >"%[t.page+1,Tour.TOUR[t.page]],hue)
	b.label(h,215,62,"%d/7"%score,GOLD)
	for i in 5:
		var index := t.page*5+i
		var sel := index==id
		var y := 80+i*30
		var c := INK if sel else WHITE
		b.rect(h,18,y,242,27,hue if sel else PLUM)
		b.label(h,28,y+10,"%02d"%(index+1),c if sel else MUTED)
		b.label(h,53,y+10,Tour.TITLES[index],c)
		if t.has(index): b.label(h,235,y+10,"*",INK if sel else GOLD,2)
	for i in 2:
		var y := 231+i*29
		var key := ("Y" if pad else "F6") if not i else ("L3" if pad else "F9")
		var title: String = Tour.Route.NAMES[Tour.CLUB[t.page]] if not i else Match.TITLES[Tour.MATCHES[t.page]]
		var has := t.has((Tour.AIR if i else Tour.GP)+t.page)
		b.rect(h,18,y,242,26,PLUM.darkened(0.18))
		b.label(h,28,y+9,key,GOLD)
		b.label(h,53,y+9,("AIR" if i else "GP")+"  /  "+title,WHITE)
		if has: b.label(h,235,y+9,"*",GOLD,2)
	b.label(h,23,301,("M   GPS    " if not pad else "START  GPS   ")+b.t("7 STAMPS FOR A TRAIL","7 PECSÉT A CSÍKÉRT"),GOLD)
	b.rect(h,274,53,348,173,PLUM)
	for j in 17: b.rect(h,278+21*j,55,1,132,Color("323253"))
	for j in 6: b.rect(h,275,68+21*j,345,1,Color("323253"))
	b.label(h,286,65,Tour.place(id),hue)
	b.label(h,544,65,RULES[rule][b.hu],WHITE)
	if rule==Tour.PARK:
		for j in 3:
			var p := Vector2(365+j*83,127)
			h.draw_arc(p,24+j*2,0,TAU,32,[SKY,PINK,GOLD][j],3)
			h.draw_circle(p+Vector2.from_angle(a.clock*2+j)*16,5,WHITE)
	else: _map(h,b,t,Rect2(320,86,255,86))
	var best := "---"
	if a.best: best = str(a.best) if rule==Tour.PARK else b.stamp(a.best)
	b.label(h,286,179,Orb.NAMES[Tour.BALL[id]]+"  /  "+("%d M"%roundi(t.route.total*Tour.LAPS[id]/2.1) if rule!=Tour.PARK else "1000 PT"),MUTED)
	b.label(h,496,179,b.t("BEST ","REKORD ")+best,GOLD)
	b.rect(h,274,193,348,36,PLUM.darkened(0.32))
	b.label(h,286,200,BRIEF[rule][b.hu],WHITE)
	b.label(h,286,214,b.t("Pink gate? Hit the ball through first.","Rózsaszín kapu? Lődd át előbb a labdát.") if rule!=Tour.PARK else b.t("Reach 1000 points for your tour stamp.","1000 pontért jár a pecsét."),PINK)
	b.rect(h,274,232,348,24,PLUM)
	b.label(h,287,241,b.t("PACE","TEMPÓ"),MUTED)
	b.label(h,480,241,("<   %s   %d/7   >"%[LEVEL[t.pace-1],t.pace]) if rule!=Tour.PARK else b.t("NO CLOCK","IDŐKORLÁT NÉLKÜL"),WHITE,1,true)
	b.rect(h,274,259,348,25,PLUM)
	b.label(h,287,268,"LB/RB" if pad else "Q/E",MUTED)
	b.label(h,480,268,"<   "+a.garage.live.spec[1].to_upper()+"   >",WHITE,1,true)
	b.rect(h,274,289,348,30,hue)
	b.label(h,448,298,("A" if pad else "ENTER")+"   "+b.t("DRIVE","RAJT"),INK,2,true)
	b.label(h,20,338,("X  " if pad else "F3  ")+b.t("CONTROLS","VEZÉRLÉS"),MUTED)
	b.label(h,315,338,b.t("UP/DOWN   EVENT    LEFT/RIGHT   PACE","FEL/LE   FUTAM    BAL/JOBB   TEMPÓ"),MUTED,1,true)
	b.label(h,512,338,("B" if pad else "ESC")+"   AFTERBURN",GOLD)
	if a.save_error or h.game.race.save_error: b.label(h,414,26,"SAVE!",PINK)

func draw(h: Control,b: RefCounted,a: RefCounted,pad: bool) -> void:
	if a.state==a.HUB:
		_menu(h,b,a,pad)
		return
	var r: Match = a.run
	var t: Tour = a.tour
	var q: RefCounted = r.rush
	var hue: Color = Tour.HUES[t.page]
	var boost := roundi(r.player.fuel)
	var title := "JET RALLY   /   "+str(Tour.TITLES[t.index])
	if a.state in [a.PAUSED,a.RESULT]:
		_overlay(h,b,a,pad,title)
		return
	b.rect(h,10,9,230,41,GLASS)
	b.rect(h,10,9,3,41,hue)
	b.label(h,21,17,title,hue)
	var left: String = "%d PT   /   X%d"%[q.points,maxi(1,q.chain)] if q.park else "%02d/%02d   "%[r.score,q.count]+b.stamp(roundi(1000*r.time))
	b.label(h,21,31,left,WHITE,2)
	b.rect(h,475,9,155,41,GLASS)
	var metric: String = b.t("TIME LEFT","HÁTRAVAN")
	var value: String = "%.1f S"%maxf(0,q.remaining)
	if q.park:
		metric = b.t("COMBO","KOMBÓ")
		value = "%.1f S"%q.combo_time
	elif r.bot:
		metric = b.t("PACE CAR","ELLENFÉL")
		var gap := roundi((q.progress-q.ghost_s)/Match.SCALE)
		value = "%+d M"%gap
	b.label(h,487,17,metric,MUTED)
	b.label(h,487,31,value,PINK if (r.bot and q.progress<q.ghost_s) or (not q.park and not r.bot and q.remaining<8) else GOLD,2)
	if not q.park:
		b.rect(h,10,237,118,92,GLASS)
		_map(h,b,t,Rect2(21,247,96,72),r)
		var aim: Vector3 = q.target(r)
		var label: String = b.t("GATE","KAPU")
		var goal_color: Color = SKY if q.current(r)==q.SKY else GOLD
		if r.ball().live:
			aim = r.ball().p
			label = b.t("BALL","LABDA")
			goal_color = PINK
		b._pointer(h,a,aim,goal_color,label)
		var distance := roundi(maxf(0,(r.score+1)*q.spacing-q.progress)/Match.SCALE)
		var cue: String = [b.t("GATE","KAPU"),b.t("BLUE LAUNCH","KÉK UGRATÓ"),b.t("SHOOT","LŐJ"),b.t("CUT IN","KANYAR")][q.current(r)]
		if q.hit: cue = b.t("DRIVE THROUGH","HAJTS ÁT")
		if q.warning>0: cue = b.t("MISSED BALL","KIMARADT LABDA")
		if q.wrong>0.3: cue = b.t("TURN AROUND","FORDULJ MEG")
		b.rect(h,244,10,152,20,GLASS)
		b.label(h,320,17,cue+"  %d M"%distance,goal_color,1,true)
		var effect: String = ""
		if q.flow>0: effect = b.t("FREE BOOST","INGYEN TURBÓ")+"  %.1f"%q.flow
		elif q.carving: effect = b.t("DRIFT + BOOST","DRIFT + TURBÓ")
		elif q.drafting: effect = b.t("DRAFT + BOOST","SZÉLÁRNYÉK + TURBÓ")
		elif q.disruption>0: effect = b.t("RIVAL SLOWED","RIVÁLIS LASSÍT")
		if not effect.is_empty():
			b.rect(h,498,258,132,22,GLASS)
			b.label(h,564,265,effect,hue,1,true)
		var line: float = 620.0*r.score/q.count
		b.rect(h,10,55,620,2,GLASS)
		b.rect(h,10,55,line,2,hue)
	elif r.ball().live:
		b._pointer(h,a,r.ball().p,PINK,b.t("BALL","LABDA"))
		b.rect(h,10,285,123,42,GLASS)
		b.label(h,20,294,Orb.NAMES[r.ball().kind],PINK)
		b.label(h,20,310,b.t("STAMP","PECSÉT")+"  "+("OK" if q.ready else "1000 PT"),GOLD)
	b.rect(h,498,284,132,44,GLASS)
	b.label(h,509,292,"%03d"%boost,GOLD,2)
	b.label(h,555,298,"%03d KM/H"%roundi(r.player.v.length()*3.6/Match.SCALE),WHITE)
	b.rect(h,508,313,112,6,PLUM)
	b.rect(h,508,313,1.12*boost,6,GOLD if not r.player.boosting else hue)
	if r.countdown>0:
		b.rect(h,286,106,68,51,GLASS)
		b.label(h,320,119,str(ceili(r.countdown)),GOLD,4,true)
		b.rect(h,138,270,354,39,GLASS)
		b.label(h,315,279,BRIEF[q.rule][b.hu],WHITE,1,true)
		b.label(h,315,294,b.t("PINK   SHOOT FIRST    BLUE   USE THE JUMP PAD","RÓZSASZÍN   LŐJ ELŐBB    KÉK   UGRATÓ"),PINK,1,true)
	elif r.notice_time>0 and NOTICE.has(r.notice):
		var msg: String = NOTICE[r.notice][b.hu]
		if q.chain>1 and (q.park or r.notice!="GOAL"): msg += "  X"+str(q.chain)
		b.label(h,320,79,msg,r.notice_color,2,true)
	elif not q.park and a.best_splits.size()>=r.score and r.score>0:
		var delta: float = r.splits[r.score-1]-a.best_splits[r.score-1]
		b.label(h,320,79,"%+.2f S"%delta,MINT if delta<0 else PINK,1,true)
	var controls := "A JUMP    B BOOST    X SLIDE    Y CAM    R3 RESET" if pad else "SPACE JUMP    SHIFT BOOST    CTRL SLIDE    TAB CAM    R RESET"
	if b.hu: controls = "A UGRÁS    B TURBÓ    X FÉK    Y KAMERA    R3 VISSZA" if pad else "SPACE UGRÁS    SHIFT TURBÓ    CTRL FÉK    TAB KAMERA    R VISSZA"
	if q.park and int(r.time*0.25)%2:
		controls = ("LEFT / UP / RIGHT" if pad else "T / F / G")+b.t("   BALL / RECALL / LOB","   LABDA / VISSZA / EMELÉS")
	if q.park and q.ready and h.game.home.stage>=0:
		controls = ("START   Y" if pad else "ESC   N")+b.t("   NEXT STAGE    /    KEEP DRIVING FOR A HIGHER SCORE","   TOVÁBB    /    FOLYTASD A REKORDÉRT")
	b.rect(h,0,335,640,25,GLASS)
	b.label(h,320,344,controls,MUTED,1,true)

func _overlay(h: Control,b: RefCounted,a: RefCounted,pad: bool,title: String) -> void:
	var r: Match = a.run
	var q: RefCounted = r.rush
	var pause: bool = a.state==a.PAUSED
	var hue := MINT if r.won or pause else PINK
	b.rect(h,0,0,640,360,Color("14142c6a"))
	b.rect(h,137,64,366,231,GLASS)
	b.rect(h,137,64,366,4,hue)
	b.label(h,320,83,title,WHITE,1,true)
	var verdict: String = b.t("PAUSED","SZÜNET")
	if not pause: verdict = b.t("FINISH","CÉL") if r.won else (b.t("PACE CAR WINS","ELLENFÉL NYERT") if r.bot else b.t("TIME UP","LEJÁRT"))
	if q.id==Tour.JETS and r.won: verdict = b.t("CHAMPION","BAJNOK")
	b.label(h,320,110,verdict,hue,3,true)
	b.label(h,320,149,str(q.points)+" PT" if q.park else b.stamp(roundi(r.time*1000)),WHITE,2,true)
	var recap: String = b.t("GOALS %d    RINGS %d    BEST CHAIN %d","GÓL %d    GYŰRŰ %d    SOROZAT %d")%[q.shots,q.crowns,r.best_chain]
	if q.park: recap = b.t("BEST CHAIN %d   /   BEST %d PT","SOROZAT %d   /   REKORD %d PT")%[r.best_chain,maxi(a.best,q.points)]
	b.label(h,320,178,recap,MUTED,1,true)
	var reward := "%s   %d/7"%[Tour.TOUR[q.group],a.tour.stars(q.group)]
	if a.tour.stars(q.group)==7: reward += b.t(" TRAIL"," CSÍK")
	if h.game.home.stage>=0: reward = "WORLD TOUR   %d/25"%a.tour.total()
	if r.won and q.id==Tour.JETS: reward = b.t("ICE TRAIL UNLOCKED","JÉGCSÍK FELOLDVA")
	if r.won: reward += "    "+[["","BRONZE","SILVER","GOLD"],["","BRONZ","EZÜST","ARANY"]][b.hu][r.medal]
	if r.fresh: reward += b.t("   NEW BEST","   ÚJ REKORD")
	b.label(h,320,197,reward,GOLD,1,true)
	b.rect(h,156,217,328,1,PLUM)
	var action := "A" if pad else "ENTER"
	var retry := "X" if pad else "R"
	var exit_key := "B" if pad else "BACKSPACE"
	var next := "Y" if pad else "N"
	b.label(h,320,238,action+"   "+(b.t("RESUME","FOLYTATÁS") if pause else b.t("RETRY","ÚJRA")),WHITE,2,true)
	if h.game.home.stage>=0:
		b.label(h,320,272,h.game.home.prompt(h.game,pad,pause),MUTED,1,true)
		return
	b.label(h,320,272,((retry+b.t("  RESTART","  ÚJRA")) if pause else (next+b.t("  NEXT","  KÖVETKEZŐ")))+"     "+exit_key+b.t("  TOUR","  TÚRA"),MUTED,1,true)

extends RefCounted
# Photo finish clock is separate from the player's frozen time. The field
# continues to race behind the presentation and crosses the same timing line.
const DURATION := 3.25
const Board := preload("res://racing/board.gd")
var elapsed := 0.0
var race_time := 0.0
var previous_mode := -1
var last_chime := -10.0

func reset(g: Node) -> void:
	if previous_mode>=0:
		g.view._select(g,previous_mode)
		previous_mode = -1
	elapsed = 0.0
	race_time = 0.0
	last_chime = -10.0

func begin(g: Node,r: RefCounted) -> void:
	race_time = r.timer
	r.timer = r.racers[0].finish
	previous_mode = g.view.mode
	g.view._select(g,2)
	g.audio.motor(false,0)
	var winner: bool = r.standings()[0].id==0
	g.audio.play("jingle" if winner else "ring",-10,1.08 if winner else 0.92)
	_camera(g,r)

func stamp(g: Node,row: Dictionary,before: float,line: float,end: float,dt: float) -> void:
	if row.finish>0 or row.s<line: return
	var t := clampf((line-before)/maxf(0.0001,row.s-before),0,1)
	row.finish = maxf(0.00001,end-dt*(1.0-t))
	row.age = 0.0
	row.roll = maxf(0,row.s-line)
	if row.id and end-last_chime>0.32:
		g.audio.play("ui",-14,1.32)
		last_chime = end

# Ease off past the chequered line. Finished cars have left the scoring
# and contact lists, but remain in the shot until clear of the grandstand.
func coast(r: RefCounted,row: Dictionary,dt: float,real_dt: float) -> void:
	row.age += real_dt
	if not row.car.visible: return
	row.speed = move_toward(row.speed,11.0,dt*9.0)
	row.roll += row.speed*dt
	if row.roll>88 and (row.id!=0 or elapsed>=DURATION):
		row.car.hide()
		return
	var f: Vector2 = r.route.dir(row.roll)
	var car: Node = row.car
	car.heading = lerp_angle(car.heading,atan2(f.x,f.y),1.0-exp(-dt*12.0))
	car.velocity = f*row.speed
	car.pos = r.route.at(row.roll)+r.route.side(row.roll)*row.lane
	car.tilt = move_toward(car.tilt,0.0,dt)
	car.pitch = move_toward(car.pitch,0.0,dt)
	if car.dynamics: car.dynamics.seat(car,row.roll,row.lane,dt)
	car.sync()

func tick(g: Node,r: RefCounted,dt: float) -> void:
	if elapsed>DURATION+6 and r.racers.all(func(row: Dictionary) -> bool: return row.finish>0 and not row.car.visible):
		return
	elapsed += dt
	# All entrants share the same slow-motion clock during the tracking shot.
	var step := dt*lerpf(0.22,1.0,smoothstep(1.7,DURATION,elapsed))
	race_time += step
	for row in r.racers:
		if row.finish>0:
			coast(r,row,step,dt)
		else:
			var before: float = row.s
			r._rival(row,step)
			stamp(g,row,before,r.route.total*r.laps,race_time,step)
			row.car.sync()
	g.pos = r.racers[0].car.pos
	g.clock += step
	_camera(g,r)
	g.daylight.update(g,step)
	g.weather.lamps(g,g.clock)

func _camera(g: Node,r: RefCounted) -> void:
	var player: Dictionary = r.racers[0]
	var lens: Camera3D = g.camera
	var side: Vector2 = r.route.side(0)
	var ahead: Vector2 = r.route.dir(0)
	var spot: Vector2
	var aim: Vector2
	var height: float
	if elapsed<DURATION:
		# Low front three-quarter tracking shot, rising into a rear follow.
		var t := smoothstep(0.0,DURATION,elapsed)
		var arc := lerpf(0.48,2.77,t)
		var rail := -1.0 if player.lane>0 else 1.0
		ahead = r.route.dir(player.roll)
		side = r.route.side(player.roll)
		spot = r.route.at(player.roll+cos(arc)*7.0)+side*(player.lane+rail*sin(arc)*minf(4.5,r.route.width-0.4))
		aim = player.car.pos+ahead*(0.5+t*1.6)
		height = 1.25+t*2.85
		lens.fov = lerpf(52,62,t)
	else:
		# Finish-line broadcast camera. Aim slightly to the right of the
		# crossing so the leaderboard occupies the clear side of the shot.
		spot = r.route.at(10)+side*(r.route.width-0.64)
		aim = r.route.at(-1)-side*4.6
		height = 3.8
		lens.fov = 63
	var level: float = player.car.position.y if r.route.competition and elapsed<DURATION else 0.0
	lens.position = Vector3(spot.x,height+level,spot.y)
	g.focus = Vector3(aim.x,level+0.78,aim.y)
	lens.look_at(g.focus)
	g.island.vegetation.set_eye(true,lens.position)

static func place(rank: int) -> String:
	if rank==1: return Board.words("WINNER","GYŐZTES")
	return Board.words(str(rank)+("ND" if rank==2 else ("RD" if rank==3 else "TH")),str(rank)+". HELY")

func _name(row: Dictionary,r: RefCounted) -> String:
	if row.id: return r.DRIVERS[row.id]
	return r.league.driver(r.league.active) if r.league.active else Board.words("YOU","TE")

func _checks(h: Control,p: Vector2,columns: int,cell: int,ink: Color) -> void:
	for i in columns:
		for j in 3:
			if (i+j)%2==0: h.draw_rect(Rect2(p+Vector2(i,j)*cell,Vector2.ONE*cell),ink)

# Short arrival cards leave the road visible if a rival finishes first.
func arrivals(h: Control,r: RefCounted,order: Array) -> void:
	var next := 0
	for i in range(order.size()-1,-1,-1):
		var row: Dictionary = order[i]
		if not row.finish or row.age>3.1: continue
		var amount := smoothstep(0,0.24,row.age)*(1.0-smoothstep(2.62,3.1,row.age))
		var x := 633-roundi(166*amount)
		var y := 44+next*20
		var tint := Board.GOLD if i==0 else Board.MINT
		h.draw_rect(Rect2(x,y,163,18),Board.DARK)
		_checks(h,Vector2(x+4,y+3),3,4,tint)
		h.font.text(h,Vector2(x+20,y+6),place(i+1),tint)
		h.font.text(h,Vector2(x+74,y+6),_name(row,r),Board.WHITE)
		h.font.text(h,Vector2(x+113,y+6),Board.clock(row.finish),Board.WHITE)
		next += 1

func _streamers(h: Control,t: float) -> void:
	# Two bursts of paper, deterministic across redraws. Gravity in screen
	# space and a rotating face keep the strips readable at pixel scale.
	for i in 84:
		var age := t-(i%7)*0.064-0.18
		if age<=0: continue
		var dx := 54+(i*137)%281
		var x := 17+dx*age+8*sin(i+age*4)
		var y := 264-(236+(i*73)%189)*age+146*age*age
		if y>323 or y<34: continue
		if i%2: x = 640-x
		var point := Vector2(x,y).round()
		var arm := Vector2.from_angle(i+age*4.0)*(1.8+1.6*absf(sin(i+age*6)))
		h.draw_line(point-arm,point+arm,[Board.GOLD,Board.PINK,Board.MINT,Board.WHITE][i%4],2)

func draw(h: Control,r: RefCounted,order: Array,pad: bool) -> void:
	var rank := order.find(r.racers[0])+1
	var tint := Board.GOLD if rank==1 else Board.MINT
	var title := place(rank) if r.amount else Board.words("TIME TRIAL","IDŐFUTAM")
	var t := elapsed
	if t<DURATION:
		var bar := roundi(32*smoothstep(0,0.24,t))
		h.draw_rect(Rect2(0,0,640,bar),Board.DARK)
		h.draw_rect(Rect2(0,360-bar,640,bar),Board.DARK)
		if rank<=3 and r.amount: _streamers(h,t)
		var x := roundi(320-465*pow(1.0-smoothstep(0.06,0.52,t),2))
		var y := 47
		h.draw_rect(Rect2(x-171,y,342,58),Board.DARK)
		h.draw_rect(Rect2(x-171,y+55,342,3),tint)
		_checks(h,Vector2(x-161,y+16),4,7,tint)
		_checks(h,Vector2(x+133,y+16),4,7,tint)
		h.font.text(h,Vector2(x,y+12),title,tint,3,true)
		h.font.text(h,Vector2(x,y+40),Board.clock(r.timer)+"   /   "+r.car_title(),Board.WHITE,1,true)
		h.font.text(h,Vector2(320,12),r.title(),Board.WHITE,1,true)
		_feed(h,r,order)
		h.font.text(h,Vector2(320,340),("A" if pad else "ENTER")+Board.words("   SKIP","   ÁTUGRÁS"),Board.WHITE,1,true)
		return
	h.draw_rect(Rect2(0,0,640,34),Board.DARK)
	h.draw_rect(Rect2(0,322,640,38),Board.DARK)
	_checks(h,Vector2(19,8),6,6,tint)
	h.font.text(h,Vector2(69,10),"GRAND PRIX",Board.WHITE,2)
	h.font.text(h,Vector2(551,13),Board.words("DIFFICULTY","NEHÉZSÉG")+"  %03d/%d"%[r.level+1,Board.Pilot.LEVELS],Board.GOLD,1,true)
	if r.league.ranked:
		var l: RefCounted = r.league
		var lang := Board.Language.selected
		var raced: int = l.number("races")
		var tier: int = l.tier(l.points())
		var badge: String = l.rank_name(l.points(),lang) if raced>=5 else Board.words("PLACEMENT ","BESOROLÁS ")+str(raced)+"/5"
		h.draw_rect(Rect2(17,61,285,164),Color("18172ef2"))
		h.draw_rect(Rect2(17,61,285,4),Board.MINT)
		var heading := Board.words("COMPETITIVE","RANGSOROLT")
		if raced==5: heading = Board.words("RANK ASSIGNED","BESOROLVA")
		elif raced>5 and tier>l.old_rank: heading = Board.words("PROMOTED","ELŐLÉPTETÉS")
		elif raced>5 and tier<l.old_rank: heading = Board.words("RELEGATED","VISSZASOROLÁS")
		h.font.text(h,Vector2(159,79),heading+"   /   "+l.driver(l.active),Board.WHITE,1,true)
		h.font.text(h,Vector2(159,104),badge,Board.GOLD,2,true)
		h.font.text(h,Vector2(159,134),"%d RP    %+d"%[l.points(),l.delta],Board.MINT if l.delta>=0 else Board.PINK,2,true)
		h.draw_rect(Rect2(39,162,240,6),Board.PANEL)
		h.draw_rect(Rect2(39,162,240*l.progress(l.points()),6),Board.MINT)
		h.font.text(h,Vector2(159,181),Board.words("NEXT LEVEL   ","KÖVETKEZŐ SZINT   ")+"%d / %d"%[l.skill(r.choice)+1,Board.Pilot.LEVELS],Board.WHITE,1,true)
		var note := Board.words("CLEAN FINISH","TISZTA FUTAM") if not r.hit_wall and not r.resets else Board.words("RESETS  ","VISSZAÁLLÍTÁS  ")+str(r.resets)
		h.font.text(h,Vector2(159,203),Board.words("SAVE FAILED","SIKERTELEN MENTÉS") if r.save_error else note,Board.GOLD,1,true)
	var x := 329+roundi(340*(1.0-smoothstep(DURATION,DURATION+0.38,t)))
	h.draw_rect(Rect2(x,46,298,264),Color("18172ef2"))
	h.draw_rect(Rect2(x,46,298,4),tint)
	h.font.text(h,Vector2(x+15,63),title,tint,2)
	h.font.text(h,Vector2(x+226,67),Board.clock(r.timer),Board.WHITE)
	for i in order.size():
		var row: Dictionary = order[i]
		var y := 91+i*29
		var slide := smoothstep(0,0.25,t-DURATION-0.04*i)
		var start := x+9+roundi((1.0-slide)*305)
		var accent := Board.GOLD if i==0 else Board.MINT
		var who := _name(row,r)
		var bg := Board.PANEL if row.id else Board.MINT
		if row.finish: bg = bg.lerp(accent,0.38*(1.-smoothstep(0,0.75,row.age)))
		var ink := Board.WHITE if row.id else Board.DARK
		h.draw_rect(Rect2(start,y,280,25),bg)
		h.font.text(h,Vector2(start+7,y+9),place(i+1) if row.finish else str(i+1),ink if not row.id else accent)
		h.font.text(h,Vector2(start+63,y+9),who,ink)
		var info := Board.clock(row.finish) if row.finish else "%d M"%ceili(maxf(0,r.route.total*r.laps-row.s))
		h.font.text(h,Vector2(start+139,y+9),info,ink)
		if i and row.finish:
			h.font.text(h,Vector2(start+213,y+9),"+%.2f"%(row.finish-order[0].finish),ink)
		elif row.finish: _checks(h,Vector2(start+240,y+5),5,5,ink)
	if r.amount==0:
		var msg := Board.words("GHOST SAVED","SZELLEM MENTVE") if r.ghost.fresh else Board.words("BEST GHOST","LEGJOBB SZELLEM")
		if r.ghost.fault: msg = Board.words("SAVE FAILED","SIKERTELEN MENTÉS")
		elif not r.ghost.valid: msg = Board.words("RESET / NO GHOST","ÚJRA / NINCS SZELLEM")
		elif r.ghost.best>0: msg += "   "+Board.clock(r.ghost.best)
		h.font.text(h,Vector2(x+149,139),msg,Board.MINT,1,true)
		h.font.text(h,Vector2(x+149,162),Board.words("LAST LAP   ","UTOLSÓ KÖR   ")+Board.clock(r.last_lap),Board.WHITE,1,true)
		var n: int = r.ghost.sectors.size()
		for j in mini(3,n):
			var i := n-mini(n,3)+j
			var y := 189+23*j
			var gap: float = r.ghost.comparison[i]
			h.draw_rect(Rect2(x+31,y-5,236,17),Board.PANEL)
			h.font.text(h,Vector2(x+42,y),"S%d"%(1+i%3),Board.GOLD)
			h.font.text(h,Vector2(x+87,y),Board.clock(r.ghost.sectors[i]),Board.WHITE)
			if is_finite(gap):
				h.font.text(h,Vector2(x+187,y),"%+.2f S"%gap,Board.PINK if gap>0 else Board.MINT)
	if r.personal_best: h.font.text(h,Vector2(x+149,282),Board.words("PERSONAL BEST","ÚJ REKORD"),Board.PINK,1,true)
	_feed(h,r,order)
	if h.game.home.stage>=0:
		h.font.text(h,Vector2(320,15),"WORLD TOUR   %d/25"%h.game.arcade.tour.total(),Board.MINT,1,true)
		h.font.text(h,Vector2(320,338),h.game.home.prompt(h.game,pad),Board.WHITE,1,true)
	else: h.font.text(h,Vector2(320,338),("A" if pad else "ENTER")+Board.words("  RETRY     ","  ÚJRA     ")+("B" if pad else "ESC")+Board.words("  SETUP","  MENÜ"),Board.WHITE,1,true)

func _feed(h: Control,r: RefCounted,order: Array) -> void:
	for i in range(order.size()-1,-1,-1):
		var row: Dictionary = order[i]
		if not row.id or not row.finish or row.age>=3.0: continue
		var p := Vector2(18-roundi(305*(1.-smoothstep(0,0.22,row.age))),264)
		h.draw_rect(Rect2(p,Vector2(284,43)),Board.DARK)
		_checks(h,p+Vector2(7,11),3,7,Board.MINT)
		h.font.text(h,p+Vector2(39,14),place(i+1)+"  "+_name(row,r),Board.WHITE,2)
		return

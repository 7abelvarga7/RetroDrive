extends Control
const Language := preload("res://ui/language.gd")
const Lettering := preload("res://ui/type.gd")
const Combat := preload("res://simulation/combat.gd")
const INK := Lettering.INK
const GOLD := Lettering.GOLD
const CREAM := Lettering.CREAM
const Portrait := preload("res://ui/portraits.gd")
const Minimap := preload("res://ui/map.gd")
const Car := preload("res://simulation/car.gd")
var portraits := {}
var profiler := false
var map := Minimap.new()
var font := Lettering.new()
var game: Node

func setup(parent: Node) -> void:
	game = parent
	for who: String in Portrait.CAST:
		portraits[who] = Portrait.make(who)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(640,360)
	game.pixels.add_child(self)
	map.setup(parent)

func _draw() -> void:
	if game.home.active:
		map.visible = false
		self_modulate.a = 1.0
		game.home.draw(self)
		return
	if game.arcade.active:
		map.visible = false
		self_modulate.a = 1.0
		game.arcade.board.draw(self,game.arcade)
		return
	if game.atelier.active:
		map.visible = false
		self_modulate.a = 1.0
		game.atelier.draw(self)
		return
	if game.race.active:
		map.visible = false
		self_modulate.a = 1.0
		game.race.board.draw(self,game.race)
		return
	var story = game.story
	var fade: float = story.hud_opacity if story and story.beat == story.Beat.DAWN else 1.0
	self_modulate.a = fade if not game.settings.active else 1.0
	map.modulate.a = fade
	map.visible = game.outcome == "" and not game.combat.wheel and not game.settings.active
	if game.life.phone or game.campaign.planning:
		map.visible = false
		if game.life.phone: game.life.draw(self)
		else: game.campaign.board(self)
		return
	if game.sandbox.menu:
		map.visible = false
		game.sandbox.draw(self)
		return
	if game.motor_pool.shop:
		map.visible = false
		game.motor_pool.draw(self)
		return
	if game.settings.active:
		game.settings.draw(self)
		return
	if story and story.beat == story.Beat.RECEIPT:
		map.visible = false
		receipt(clampf(story.progress/1.6,0,1))
		return
	if story and story.choosing:
		map.visible = false
		choice(story.beat == story.Beat.LEDGER_CHOICE)
		return
	map.queue_redraw()
	if map.large and map.visible:
		draw_rect(Rect2(0,0,640,360),Color(0.05,0.035,0.13,0.7))
		font.text(self,Vector2(320,10),"LS  CURSOR   RS  PAN   LB/RB  ZOOM   A  GPS   X  CLEAR   Y  MAP   DOWN  FILTER   B  CLOSE" if game.pad.active else "SPACE  KEY LENTO   WHEEL  ZOOM   ARROWS  PAN   CLICK  GPS   V  FILTER   M  CLOSE",GOLD,1,true)
		if not game.family:
			font.text(self,Vector2(320,342),game.objective(),CREAM,1,true)
		return
	if game.family and game.life.gps.is_finite(): _navigator()
	if game.tour_drive.driving(game):
		game.hot.draw(self)
		game.tour_drive.draw(self)
		return
	var outer := preload("res://world/heartland.gd")
	if outer.outside(game.pos) and game.life.inside=="" and game.outcome=="":
		var park: int = game.stream.venue_id
		var region: String = outer.DISTRICTS[outer.zone(game.pos)]
		if park>=0:
			region = game.race.Route.NAMES[park]+"  /  "+("START + X" if game.pad.active else "F6")+"  GRAND PRIX"
		if park>=0: region += "    "+("START + L3  JET RALLY" if game.pad.active else "F1  JET RALLY")
		panel(Rect2(10,246,region.length()*6+12,14),INK)
		font.text(self,Vector2(16,251),region,GOLD if park<0 else Color("72ebd1"))
	game.hot.draw(self)
	var rally: RefCounted = game.arcade.tour
	if game.home.at_pin(game):
		var title: String = game.home._name(rally.ORDER[game.home.pinned])+"   /   "+("START + R3" if game.pad.active else "F12")+game.home.t("   WORLD TOUR","   VILÁGTÚRA")
		panel(Rect2(10,226,title.length()*6+12,16),INK)
		font.text(self,Vector2(16,231),title,GOLD)
	elif rally.pinned(game) and game.pos.distance_squared_to(game.life.gps)<55*55:
		var title: String = rally.TITLES[rally.index]+"   /   "+("START + L3" if game.pad.active else "F1")+"   JET RALLY"
		panel(Rect2(10,226,title.length()*6+12,16),INK)
		font.text(self,Vector2(16,231),title,GOLD)
	if game.family:
		var tip := "WALK TO A STOPPED CAR"
		var car: Car = null if game.riding else game.nearest()
		if car:
			tip = ("Y   " if game.pad.active else "E   ")+(Language.get_text("ENTER %s")%Language.get_text(car.kind)).to_upper()
		if not game.riding:
			tip = Language.get_text(tip)+("    START + X  GRAND PRIX" if game.pad.active else "    F6  GRAND PRIX")
		if game.riding:
			tip = "Y  EXIT    RT/LT  DRIVE    A  BRAKE" if game.pad.active else "E  EXIT    W/S  DRIVE    SPACE  BRAKE"
			panel(Rect2(496,9,134,28),INK)
			font.text(self,Vector2(564,16),"%d KM/H"%roundi(game.riding.velocity.length()*3.6),CREAM,2,true)
		var w := maxi(274,tip.length()*6+14)
		panel(Rect2(320-w*0.5,328,w,24),INK)
		font.text(self,Vector2(320,336),tip,CREAM,1,true)
		return
	if game.outcome != "":
		draw_rect(Rect2(0,154,640,52),Color(0.06,0.04,0.12,0.8))
		font.text(self,Vector2(320,162),game.outcome,Color("f65860"),3,true,true)
		font.text(self,Vector2(320,192),"A  RETURN" if game.pad.active else "ENTER TO RETURN",CREAM,1,true)
		return
	if game.combat.wheel:
		draw_rect(Rect2(0,0,640,360),Color(0.05,0.04,0.15,0.5))
		draw_circle(Combat.CENTER,141,Color("55d1bb"))
		draw_circle(Combat.CENTER,138,INK)
		for i in Combat.PAGE_SIZE:
			var c := Combat.sector_center(i)
			var slot: int = i+game.combat.page*Combat.PAGE_SIZE
			var selected: bool = slot == game.combat.slot
			draw_rect(Rect2(c.round()-Vector2(29,10),Vector2(58,20)),GOLD if selected else Color("473457"))
			font.text(self,c-Vector2(0,3),"BAGEL" if slot == Combat.BAGEL else Combat.NAMES[slot],INK if selected else CREAM,1,true)
		font.text(self,Vector2(320,162),Combat.NAMES[game.combat.slot],GOLD,1,true)
		font.text(self,Vector2(320,187),"RELEASE LB" if game.pad.active else "RELEASE TAB",CREAM,1,true)
		font.text(self,Vector2(320,207),("RB  %d/3" if game.pad.active else "Q  %d/3")%(game.combat.page+1),GOLD,1,true)
		return
	game.weather.draw(self,game.clock)
	status()
	if story:
		if story.beat == story.Beat.LEDGER and game.clock<5 and not game.riding:
			draw_rect(Rect2(170,48,300,46),Color("211b33ea"))
			draw_rect(Rect2(170,48,300,2),Color("55d1bb"))
			font.text(self,Vector2(320,58),story.TITLE,CREAM,2,true,true)
			font.text(self,Vector2(320,79),"BRIAN'S LEDGER & ZERO-FRICTION HIGHWAY",GOLD,1,true,true)
		if game.wanted.lost_lock and int(game.clock*4)%3 != 0:
			font.text(self,Vector2(320,97),"NAV-MESH MISSING",Color("63ffcf"),1,true,true)
		if story.beat == story.Beat.CROWN:
			font.text(self,Vector2(320,85),"LOW TIDE    /    OCCUPANCY 1",GOLD,1,true,true)
	if game.missions.message != "":
		dialogue()
		return
	guide()
	if game.view.active and not game.riding and not game.stream.aboard and game.knocked_down<=0:
		draw_rect(Rect2(318,178,4,4),INK)
		draw_rect(Rect2(319,179,2,2),CREAM)
	if game.combat.aiming:
		var p: Vector2 = game.pad.pointer(game).round()
		var hit: bool = game.combat.marker > 0
		for i in 4:
			var dir := Vector2.from_angle(PI*i/2+(PI/4 if hit else 0.0))
			draw_line(p+dir*3,p+dir*7,Color("ff454a") if hit else CREAM,1)

func panel(rect: Rect2,color: Color) -> void:
	draw_rect(rect.grow(2),INK)
	draw_rect(rect,color)

func _navigator() -> void:
	var total := map.gps_distance()
	var nav := map.guidance
	var hu := Language.selected==1
	var wrong := game.riding!=null and not map.direct and nav.wrong_way(game.riding.velocity)
	var aim := 0.0
	var caption := "GPS"
	var tint := Color("7bfbe1")
	var distance := total
	if total<8:
		caption = "CÉL" if hu else "ARRIVED"
	elif wrong:
		caption = "FORDULJ MEG" if hu else "TURN BACK"
		aim = PI
		tint = GOLD
	elif not map.direct and nav.next>=0:
		aim = nav.turn
		distance = nav.metres
		caption = ("JOBBRA" if hu else "RIGHT") if aim>0 else ("BALRA" if hu else "LEFT")
		if absf(aim)>2.35: caption = "HAJTŰ" if hu else "HAIRPIN"
		if distance<25: tint = GOLD
	elif map.directions.size()<2: caption = "ÚTVONAL NINCS" if hu else "NO ROAD ROUTE"
	else: caption = "CÉL" if hu else "DESTINATION"
	# Keep route guidance above the lap timer and event prompts.
	var y := 169 if game.family or game.home.at_pin(game) or game.arcade.tour.pinned(game) else 216
	panel(Rect2(11,y,127,30),Color("19182dee"))
	draw_rect(Rect2(11,y,3,30),tint)
	var center := Vector2(32,y+15)
	if total<8: draw_circle(center,7,tint,false,3)
	else:
		var head := Vector2.UP.rotated(aim)
		var start := center+Vector2.DOWN*(3 if head.y<0.5 else -5)
		var end := start+head*9
		draw_line(start+Vector2.DOWN*7,start,tint,3)
		draw_line(start,end,tint,3)
		draw_colored_polygon(PackedVector2Array([end+head*5,end+head.orthogonal()*5-head*2,end-head.orthogonal()*5-head*2]),tint)
	font.text(self,Vector2(50,y+5),caption,tint)
	font.text(self,Vector2(50,y+18),nav.distance(distance),CREAM)
	if not game.family and not map.direct and nav.next>=0 and not wrong and total>8:
		font.text(self,Vector2(104,336),"GPS  "+nav.distance(total),Color("7bfbe1"),1,false,true)

func status() -> void:
	if game.stream.town_name!="":
		font.text(self,Vector2(12,254),game.stream.town_name,GOLD,1,false,true)
	if game.life.gps.is_finite():
		_navigator()
	var title := Language.get_text(game.objective())
	panel(Rect2(10,10,title.length()*6+14,19),INK)
	font.text(self,Vector2(17,16),title,CREAM)
	draw_rect(Rect2(506,6,129,83),Color("1d173da9"))
	draw_rect(Rect2(506,6,2,83),Color("52dec2"))
	var hp: int = game.health
	panel(Rect2(531,11,98,8),Color("592d44"))
	draw_rect(Rect2(531,11,roundi(0.98*hp),8),Color("f44e55"))
	draw_rect(Rect2(531,11,roundi(0.98*hp),2),Color("ff9583"))
	font.text(self,Vector2(516,11),"+",Color("ff676b"),1,false,true)
	var amount: float = game.missions.cash
	var money := "$9,999,999" if amount==9999999 else "$%d" % amount
	if not is_equal_approx(amount,roundf(amount)):
		money = "$%.2f" % amount
		if Language.selected == 1:
			money = money.replace(".", ",")
	font.text(self,Vector2(630-money.length()*12,25),money,Color("b6f688"),2,false,true)
	var name_label := Language.get_text(Combat.NAMES[game.combat.slot])
	if game.riding:
		var vehicle_title: String = game.riding.shore_setup.spec[1].to_upper() if game.riding.shore_setup else Language.get_text(game.riding.kind)
		name_label = "%s %d%%" % [vehicle_title,ceili(game.riding.health)]
		font.text(self,Vector2(514,78),"%3d KM/H"%roundi(game.riding.velocity.length()*3.6),Color("64e5cb"))
	elif game.sandbox.crouch and not game.stream.aboard and game.life.inside=="":
		var button := "RB" if game.pad.active else "C"
		font.text(self,Vector2(514,78),button+" "+Language.get_text("STAND UP"),Color("64e5cb"))
	font.text(self,Vector2(629-name_label.length()*6,44),name_label,CREAM,1,false,true)
	for i in 6:
		var center := Vector2(547+i*15,62)
		var star := PackedVector2Array()
		for j in 10:
			star.append((center+Vector2.from_angle(j*PI/5-PI/2)*(6 if j%2==0 else 3)).round())
		draw_colored_polygon(star,GOLD if i<game.wanted.stars else Color("7e6a78"))
		star.append(star[0])
		draw_polyline(star,INK,1)
	if game.wanted.arrest > 0:
		draw_rect(Rect2(529,73,game.wanted.arrest*100,3),Color("ff505d"))
	var hour := int(game.daylight.seconds*1.2)
	font.text(self,Vector2(598,78),"%02d:%02d" % [hour/60,hour%60],CREAM,1,false,true)
	if profiler:
		panel(Rect2(10,36,168,17),INK)
		font.text(self,Vector2(15,41),Language.get_text("%d FPS   %d DRAWS") % [Engine.get_frames_per_second(),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)],GOLD)
	if game.sandbox.call_time>0:
		var at: Vector2 = screen_point(game.ground(game.sandbox.witness.pos)+Vector3.UP*2.65)
		font.text(self,at,"911  %.1f"%game.sandbox.call_time,GOLD,1,true,true)
	if game.sandbox.armor>0:
		draw_rect(Rect2(530,21,game.sandbox.armor,2),Color("73deff"))
	if game.life.station==3 and game.life.captions!="" and not game.missions.message:
		font.text(self,Vector2(320,308),game.life.captions,GOLD,1,true,true)
	if game.campaign.active and game.missions.notice<=0 and game.life.inside=="":
		font.text(self,Vector2(19,61 if profiler else 38),game.campaign.hint(),GOLD,1,false,true)
	if game.missions.notice > 0:
		var alert := Language.get_text(game.missions.alert)
		if not game.missions.alert_args.is_empty():
			alert = alert % game.missions.alert_args
		font.text(self,Vector2(320,38),alert,GOLD,1,true,true)

# Keep the keyboard translations intact, then substitute whole control labels.
func pad_prompt(message: String) -> String:
	if not game.pad.active: return message
	if message=="": return ""
	var bindings := {"E":"Y","H":"LEFT","G":"RIGHT","F":"X","V":"LEFT","B":"RIGHT",
		"SPACE":"A","SZÓKÖZ":"A","CTRL":"RS","SHIFT":"RS" if game.riding else "A",
		"WASD":"LT/RT" if game.riding else "LS","TAB":"LB","M":"VIEW","ESC":"START"}
	var words := message.split(" ")
	for i in words.size():
		var word := words[i].trim_suffix(":")
		if bindings.has(word) and (i==0 or words[i-1]==""):
			words[i] = bindings[word]+(":" if words[i].ends_with(":") else "")
	return " ".join(words)

# Perspective projection is undefined in the camera plane. Pin targets
# behind the player to the correct edge instead of mirroring them ahead.
func screen_point(at: Vector3) -> Vector2:
	var camera: Camera3D = game.camera
	if game.view.active:
		var relative := camera.to_local(at)
		if relative.z>=-camera.near:
			var side := Vector2(relative.x,maxf(relative.z,0.1))
			return Vector2(320,180)+side.normalized()*640
	return camera.unproject_position(at)/game.view.factor

func guide() -> void:
	var goal: Vector2 = game.goal()
	if game.sandbox.prison: goal = game.sandbox.EXIT if game.sandbox.release else game.sandbox.PANEL
	if goal.is_finite():
		var pt: Vector2 = screen_point(game.ground(goal)+Vector3.UP*2.75)
		var dir := (pt-Vector2(320,180)).normalized()
		if not Rect2(24,61,592,248).has_point(pt):
			pt = Vector2(320,180)+dir/maxf(absf(dir.x)/292.0,absf(dir.y)/115.0)
		else:
			pt.y += roundi(sin(game.clock*4)*2.5)
			dir = Vector2.DOWN
		if pt.y < 102 and pt.x > 482:
			pt.y = 108
		elif pt.y < 113 and game.story and game.story.beat == game.story.Beat.LEDGER and game.clock<5 and not game.riding:
			pt.y = 113
		if pt.x < 110 and pt.y > 260:
			pt.y = 254
		pt = pt.round()
		var side := dir.orthogonal()
		var tri := PackedVector2Array([pt+dir*6,pt-dir*3+side*6,pt-dir*3-side*6])
		draw_colored_polygon(tri,GOLD)
		tri.append(tri[0])
		draw_polyline(tri,INK,1)
		var label := "%dM" % roundi(game.pos.distance_to(goal))
		font.text(self,pt-Vector2(0,14),label,CREAM,1,true,true)
	var prompt := ""
	var can_board: bool = not game.riding and not game.sandbox.prison and game.life.inside=="" and game.motor_pool.air_time<=0 and game.knocked_down<=0 and not (game.story and game.story.peaceful)
	var nearby: Car = game.nearest() if can_board else null
	var entry := ""
	if nearby:
		if game.story and game.story.beat==game.story.Beat.LEDGER and nearby==game.story.pickup:
			entry = "E   ENTER YELLOW PICKUP     M   MAP     ESC   PAUSE"
		else:
			entry = Language.get_text("E   ENTER %s") % Language.get_text(nearby.kind).to_upper()
	if game.missions.near(game):
		prompt = "E   INTERACT"
	elif game.riding:
		prompt = "E   EXIT     SPACE   HANDBRAKE"
		if game.story and game.story.peaceful:
			prompt = ""
		if game.riding == game.missions.plane and game.missions.stage==game.Missions.Stage.DROP:
			prompt = "SHIFT   CLIMB    CTRL   DESCEND    SPACE   DROP"
			var car: Car = game.riding
			if car.altitude > 1:
				var landing: Vector2 = game.missions.landing(car.pos,car.velocity,car.altitude)
				var pt: Vector2 = screen_point(game.ground(landing))
				var target: Vector2 = game.story.closest_drop(landing) if game.story else game.Island.BEACH
				var good := landing.distance_to(target)<=7.0
				draw_arc(pt,6,0,TAU,16,Color("79ff8e") if good else CREAM,1)
				draw_line(pt-Vector2(3,0),pt+Vector2(3,0),INK,1)
	elif nearby:
		prompt = entry
	elif game.story and game.story.beat == game.story.Beat.IMPOUND and not game.story.disabled and not game.story.alarm:
		prompt = "9  DINER BAGEL    AIM AT THE RED LENS    LEFT CLICK  TOSS"
	elif game.clock < 16:
		prompt = "WASD MOVE    SHIFT RUN    TAB WHEEL    M MAP    ESC PAUSE"
	for station: Vector2 in game.regions.RAIL:
		if not game.riding and game.pos.distance_to(station)<6: prompt = "E   BOARD MONORAIL"
	if game.riding and game.motor_pool.at_shop(game.pos): prompt = "G   CUSTOMS"
	if game.sandbox.swim and not nearby: prompt = "WASD   SWIM     E   BOARD"
	var venue: String = game.life.entrance(game)
	if venue!="" and not game.missions.near(game) and not nearby: prompt = "H   "+Language.get_text(venue)
	if game.layers.roof.is_finite(): prompt = "E   LIFT"
	for roof: Vector2 in game.layers.ROOFS:
		if not game.riding and game.pos.distance_to(roof+Vector2(0,14))<4: prompt = "E   LIFT"
	if game.riding and game.riding.flying and game.missions.stage!=game.Missions.Stage.DROP:
		prompt = "SHIFT   CLIMB    CTRL   DESCEND    E   EXIT"
	if game.riding and game.riding.category=="boat":
		prompt = "F   DIVE     E   EXIT" if game.riding.kind=="submarine" else "WASD   BOAT    E   EXIT"
	if game.campaign.side>=0:
		var service: String = game.campaign.encounters[game.campaign.side][3]
		var help := {"taxi":"STOP IN A TAXI","repair":"BRING A TOW TRUCK","medic":"BRING AN AMBULANCE","fire":"BRING A FIRETRUCK","vigilante":"STOP THE SUSPECT","boat":"BRING A BOAT","air":"FLY ABOVE 4 M"}
		if help.has(service): prompt = help[service]
	if game.campaign.active and game.pos.distance_to(game.campaign.point())<7:
		prompt = "E   INTERACT"
	if game.sandbox.prison: prompt = "E  PANEL / WEST EXIT    B  BAIL $500"
	if game.life.inside!="": prompt = "F   COUNTER    V   REGISTER    E   EXIT"
	if game.stream.aboard: prompt = "E   LEAVE MONORAIL"
	if game.pad.active and prompt.begins_with("9  "):
		prompt = "LB  BAGEL    RS  AIM    RT  TOSS"
	var shared := nearby!=null and prompt!=entry
	prompt = pad_prompt(Language.get_text(prompt))
	if shared:
		var direct := Language.get_text("F   ENTER %s") % Language.get_text(nearby.kind).to_upper()
		if game.pad.active:
			if prompt.begins_with("Y ") or prompt.begins_with("Y:"): prompt = "LEFT"+prompt.substr(1)
			prompt += "    Y"+pad_prompt(direct).substr(1)
		else: prompt += "    "+direct
	if prompt != "":
		panel(Rect2(313-prompt.length()*3,327,prompt.length()*6+14,19),INK)
		font.text(self,Vector2(320,333),prompt,CREAM,1,true)

func dialogue() -> void:
	var name_tag: String = game.missions.speaker
	panel(Rect2(107,274,465,68),CREAM)
	panel(Rect2(170,262,58,16),GOLD)
	font.text(self,Vector2(199,267),name_tag,INK,1,true)
	panel(Rect2(116,283,50,50),INK)
	draw_texture_rect(portraits[name_tag],Rect2(116,283,50,50),false)
	var line := ""
	var y := 287
	for word: String in Language.get_text(game.missions.message).split(" "):
		if line.length()+word.length() > 63:
			font.text(self,Vector2(177,y),line,INK)
			line = ""
			y += 13
		line += word+" "
	font.text(self,Vector2(177,y),line,INK)
	var next := "E / ENTER  >"
	if game.story and game.story.beat == game.story.Beat.CHANGE and game.missions.lines.is_empty():
		next = "E  PAY $1.06"
	if game.pad.active: next = "A  >" if next.begins_with("E /") else "A  PAY $1.06"
	font.text(self,Vector2(480,327),next,Color("95504a"))

func choice(ledger: bool) -> void:
	draw_rect(Rect2(0,0,640,360),Color("18132793"))
	panel(Rect2(116,102,408,156),INK)
	draw_rect(Rect2(116,102,408,4),Color("48ceb1"))
	var title := "BRIAN'S LEDGER" if ledger else "THE TWILIGHT RECKONING"
	font.text(self,Vector2(320,121),title,CREAM,2,true)
	var labels := ["1   SMASH AND COLLECT","2   FUDGE THE LEDGER"] if ledger else ["A   TAKE THE CROWN","B   DROP THE ANCHOR"]
	var notes := ["Total the van.  $400 and two stars.","Push the junk sedan off the pier.  Unlock Mari's garage."] if ledger else ["Own every lane and every debt.","Turn Vic in. Burn the ledger. Drive home."]
	for i in 2:
		var y := 150+48*i
		draw_rect(Rect2(130,y,380,41),Color("483650") if i==0 else Color("22464c"))
		var label := Language.get_text(labels[i])
		if ledger and game.pad.active: label = ("A" if i==0 else "B")+label.substr(1)
		font.text(self,Vector2(140,y+8),label,GOLD if i==0 else Color("67f5d3"))
		font.text(self,Vector2(140,y+24),notes[i],CREAM)

func receipt(alpha: float) -> void:
	draw_rect(Rect2(204,86,232,122),Color(0.11,0.07,0.2,alpha))
	draw_rect(Rect2(206,88,228,118),Color(CREAM,alpha))
	var tint := Color(INK,alpha)
	font.text(self,Vector2(320,100),"LOW TIDE",tint,2,true)
	font.text(self,Vector2(320,124),"THE UN-TRACKED DAWN",tint,1,true)
	draw_line(Vector2(222,140),Vector2(418,140),tint,1)
	for i in 3:
		var entries := ["LANE STATUS: UN-OPTIMIZED","DEBT LEDGER: BURNED","STATUS: ACTUALLY HOME"]
		font.text(self,Vector2(225,151+i*16),entries[i],tint)

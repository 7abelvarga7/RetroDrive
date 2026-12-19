extends RefCounted
const School := preload("res://arcade/school.gd")
var school: School
const Car := preload("res://arcade/chassis.gd")
const Orb := preload("res://arcade/orb.gd")
const Rival := preload("res://arcade/rival.gd")
enum {LAB,DUEL,RELAY,BANK,SPRINT,SAVE,SMASH,DUNK,POOL,FLIGHT}
const TITLES := ["THE HANGAR","TIDELINE DUEL","MANGO RELAY","PINBALL PIER","SUNSET CIRCUIT","LAST LIGHT","GLASSWORKS","MOONSHOT","PRISM POOL","CLOUD RUN"]
const SIZES := [Vector2(38,51),Vector2(41,58),Vector2(28,57),Vector2(31,38),Vector2(48,64),
	Vector2(33,43),Vector2(34,52),Vector2(32,44),Vector2(37,39),Vector2(45,68)]
const TIMES := [0,150,110,120,0,0,85,120,140,95]
const GOALS := [0,3,6,6,20,7,18,3,3,12]
const GOLD := [0,70,42,49,32,10,35,38,55,32]
const SILVER := [0,112,70,81,49,9,55,75,90,54]
const KINDS := [0,0,2,3,-1,0,2,4,0,-1]
# Pitch, goal mouth and pad distances use the same metre as the car.
const SCALE := Car.Profile.S
var full_pitch := false
var goal_w := 12.0
var goal_h := 8.5
const HOOP := Vector3(0,6,-32)
const RIM := 6.5
const STEP := Car.Profile.STEP
signal feedback(sound: String,volume: float,pitch: float,at: Vector3,tint: Color)
var world := Car.Surface.new()
var scored := false
var mode: int
var level: int
var width: float
var depth: float
var roof := 31.0
var player: Car
var bot: Car
var pilot := Rival.new()
var balls: Array[Orb] = []
var selected := 0
var pads: Array[Vector3] = []
var springs: Array[Vector3] = []
var bumpers: Array[Vector3] = []
const BUMPER := Car.Surface.BUMPER
var recharge := PackedFloat32Array()
var marks: Array[Vector3] = []
var cleared := PackedByteArray()
var start := Vector3.ZERO
var score := 0
var against := 0
var time := 0.0
var countdown := 0.0
var delay := 0.0
var shot_time := 0.0
var attempt := 0
var sudden := false
var finished := false
var won := false
var notice := ""
var notice_time := 0.0
var notice_color := Color.WHITE
var touches := 0
var best_chain := 0
var chain := 0
var rush: RefCounted
var park: RefCounted
var rings := 0
var ring_lock := 0.0
var splits := PackedFloat32Array()
var record := 0
var medal := 0
var fresh := false
var noise_time := 0.0
var highlight := Vector3.ZERO
var recovery := 0.0
var assisted := false
var home := Vector3.ZERO

func _init(id: int,skill: int,body: int,kind := 0,compact := false) -> void:
	mode = id
	level = skill
	width = SIZES[id].x
	depth = SIZES[id].y
	full_pitch = mode==DUEL or (mode==LAB and not compact)
	if full_pitch:
		width = 40.96*SCALE
		depth = 51.2*SCALE
		roof = 20.48*SCALE
		goal_w = 8.92755*SCALE
		goal_h = 6.42775*SCALE
	player = Car.new(body)
	pilot.skill = (level-1)/24.0
	if mode in [DUEL,SPRINT]:
		bot = Car.new(0)
	start = Vector3(0,0,depth*0.57)
	if full_pitch:
		start.z = 38.4*SCALE
		# Six full cells around the perimeter and 28 smaller ones in
		# staggered lanes. No small pad directly under the kickoff cars.
		for x in [-1,1]:
			for z in [-1,0,1]:
				pads.append(Vector3(x*(30.7 if z else 35.8),0,z*40.9)*SCALE)
		for z in [-1,1]:
			for x in [-1,1]:
				for lane: Vector2 in [Vector2(7,8),Vector2(23,11),Vector2(10,21),Vector2(29,25),Vector2(17,34),Vector2(9,43)]:
					pads.append(Vector3(x*lane.x,0,z*lane.y)*SCALE)
			for d in [14,29]: pads.append(Vector3(0,0,z*d)*SCALE)
	else:
		for side: int in [-1,1]:
			for z in [-0.73,0.0,0.73]:
				pads.append(Vector3(side*(width-10),0,depth*z))
			for z in [-0.36,0.36]:
				pads.append(Vector3(width*side*0.32,0,depth*z))
	match mode:
		LAB:
			if not full_pitch:
				springs.assign([Vector3(-19,0,-14),Vector3(19,0,14)])
				marks.assign([Vector3(-19,10,-33),Vector3(19,10,33)])
		RELAY:
			start.z = 49
			marks.assign([Vector3(0,0,24),Vector3(-10,0,6),Vector3(8,0,-10),
				Vector3(0,0,-34),Vector3(-16,0,-10),Vector3(14,0,22)])
		BANK:
			for x in [-16,0,16]:
				for y in [4.1,13.2]: marks.append(Vector3(x,y,-depth+0.18))
			springs.append(Vector3(0,0,-15))
			bumpers.assign([Vector3(-13,0,-6),Vector3(13,0,-6),Vector3(-19,0,15),Vector3(19,0,15)])
		SPRINT:
			start = Vector3(-33,0,11)
			marks.assign([Vector3(-29,2.4,-12),Vector3(-27,6.6,-40),Vector3(-10,2.4,-51),Vector3(17,2.4,-47),
				Vector3(30,2.4,-26),Vector3(27,2.4,1),Vector3(17,6.6,26),Vector3(4,2.4,47),Vector3(-20,2.4,46),Vector3(-29,2.4,26)])
			springs.assign([Vector3(-28,0,-24),Vector3(23,0,12)])
			pads.append_array([Vector3(-29,0,6),Vector3(0,0,-51),Vector3(30,0,-17),Vector3(-12,0,47)])
		SAVE: start.z = depth-11
		SMASH:
			start.z = 42
			for at: Vector3 in [Vector3(0,0,8),Vector3(-14,0,-26),Vector3(14,0,-26)]:
				for row in 3:
					for j in row+1: marks.append(at+Vector3((j-row*0.5)*3.2,1.5,-row*3.6))
		DUNK:
			start.z = 19
			springs.assign([Vector3(0,0,-13),Vector3(-17,0,-20),Vector3(17,0,-20)])
		POOL:
			marks.assign([Vector3(-21,0,-25),Vector3(21,0,-25),Vector3(0,0,28)])
			start = Vector3(0,0,13)
			bumpers.assign([Vector3(-16,0,8),Vector3(16,0,8)])
		FLIGHT:
			start = Vector3(0,0,58)
			marks.assign([Vector3(0,6,33),Vector3(0,13,7),Vector3(8,18,-20),Vector3(21,12,-43),
				Vector3(28,5,-11),Vector3(24,13,18),Vector3(16,17,45),Vector3(-16,9,43),
				Vector3(-23,6,12),Vector3(-27,16,-14),Vector3(-12,21,-40),Vector3(5,8,-53)])
			springs.assign([Vector3(0,0,45),Vector3(26,0,-1),Vector3(-24,0,1)])
	player.world = world
	if bot: bot.world = world
	recharge.resize(pads.size())
	cleared.resize(marks.size())
	if KINDS[id]>=0: balls.append(Orb.new(kind if id in [LAB,DUEL] else KINDS[id],Vector3.ZERO))
	if id==POOL:
		balls.append(Orb.new(Orb.FOAM,Vector3.ZERO))
		balls.append(Orb.new(Orb.CORE,Vector3.ZERO))
	for b in balls:
		b.world = world
		b.goals = mode in [DUEL,SAVE,LAB]
		b.goal_size = Vector2(goal_w,goal_h)
	reset_serve()
	countdown = 0.0 if mode==LAB else 2.45

func reset_serve() -> void:
	scored = false
	player.spawn(start)
	if bot:
		if mode==DUEL:
			# Mirror the two grid slots and alternate the kickoff angle.
			var shift: float = [0,-14,10,-8,16][(score+against)%5]
			var kick := start+Vector3.RIGHT*shift
			var yaw := atan2(kick.x,kick.z)
			player.spawn(kick,yaw)
			bot.spawn(-kick,PI+yaw)
			player.fuel = 33
			bot.fuel = 33
			recharge.fill(0)
			pilot.setting_up = false
			pilot.stall = 0
			pilot.shot_x = 0
		else: bot.spawn(start+Vector3.RIGHT*8)
		pilot.decision = 0
		pilot.reversing = 0
		pilot.locked = 0
	if not balls.is_empty(): balls[0].reset(Vector3.ZERO)
	match mode:
		LAB: balls[0].reset(Vector3.ZERO if full_pitch else start+Vector3.FORWARD*12)
		RELAY: balls[0].reset(start+Vector3.FORWARD*7)
		SMASH: balls[0].reset(start+Vector3.FORWARD*10)
		POOL:
			for i in 3: balls[i].reset([Vector3(-11,0,-7),Vector3(11,0,-7),Vector3(0,0,-5)][i])
		SAVE:
			shot_time = 0
			var x: float = [-4,6,-7,4,0,-8,8,2,-6,9][attempt%10]
			var from := Vector3(sin(attempt*2.35)*20,3,-17)
			var end := Vector3(x*(0.6+pilot.skill*0.46),2.3+fmod(attempt*2.76,4.2),depth)
			var t := lerpf(3.2,1.33,pilot.skill)
			balls[0].reset(from,(end-from)/t+Vector3.UP*0.5*Orb.GRAVITY[0]*t)
			home = end

func ball() -> Orb:
	return balls[selected] if not balls.is_empty() else null

func switch_ball() -> void:
	if mode==LAB:
		balls[0] = Orb.new((ball().kind+1)%Orb.NAMES.size(),Vector3.ZERO)
		ball().world = world
		ball().goals = true
		ball().goal_size = Vector2(goal_w,goal_h)
		reset_serve()
		chain = 0
	elif mode==POOL:
		for i in balls.size():
			selected = (selected+1)%balls.size()
			if ball().live: break

func serve_lab() -> void:
	if mode!=LAB: return
	var dir := player.face().slide(Vector3.UP).normalized()
	if dir.is_zero_approx(): dir = Vector3.FORWARD
	var pos := player.p+dir*16
	pos.x = clampf(pos.x,-width+6,width-6)
	pos.z = clampf(pos.z,-depth+4,depth-4)
	pos.y = 3
	ball().reset(pos,(player.p-pos).slide(Vector3.UP)*0.82+Vector3.UP*10)
	chain = 0

func gate(index: int) -> Vector3:
	return marks[posmod(index,marks.size())]

func flat(a: Vector3,b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

func recover() -> void:
	if finished or countdown>0 or delay>0 or recovery>0: return
	assisted = mode!=LAB
	if mode in [DUEL,SAVE]:
		# Recovery never rewinds the opponent, shot clock or ball.
		var fuel := player.fuel
		player.spawn(start)
		player.fuel = fuel
	elif mode==LAB:
		reset_serve()
		chain = 0
	elif mode in [SPRINT,FLIGHT]:
		var aim := gate(score)
		var prev := start if score==0 else gate(score-1)
		var dir := (aim-prev).slide(Vector3.UP).normalized()
		player.spawn(prev,atan2(-dir.x,-dir.z))
		time += 2
	elif mode==RELAY:
		var prev := start+Vector3.FORWARD*7 if not score else gate(score-1)
		var dir := (marks[score]-prev).normalized()
		var pos := prev-dir*6
		pos.x = clampf(pos.x,-width+7,width-7)
		player.spawn(pos,atan2(-dir.x,-dir.z))
		ball().reset(pos+dir*6)
		time += 2
	elif mode==POOL:
		player.spawn(start)
		time += 2
	else:
		reset_serve()
		time += 2
	recovery = 0.35

func target() -> Vector3:
	if rush: return rush.target(self)
	if park: return park.points[park.index] if not park.editing and not park.finished else player.p+player.face()*10
	if school and not ball().live: return gate(mini(score,marks.size()-1))
	match mode:
		SPRINT,FLIGHT,RELAY: return gate(score)
		DUEL: return Vector3(0,4,-depth)
		DUNK: return HOOP
		POOL: return marks[selected]
		SAVE: return home
		BANK,SMASH:
			var best := INF
			var pos := Vector3.ZERO
			for i in marks.size():
				if cleared[i]: continue
				var d := marks[i].distance_to(ball().p)
				if d<best:
					best = d
					pos = marks[i]
			return pos
	return ball().p

func notify(text: String,at: Vector3,color := Color("58f7da"),sound := "ring") -> void:
	notice = text
	notice_color = color
	notice_time = 1.1
	highlight = at
	feedback.emit(sound,-14.0,1.0+0.055*(score%7),at,color)

func _finish(success: bool) -> void:
	finished = true
	won = success
	highlight = player.p
	if success:
		medal = 1
		if mode==SAVE: medal = 3 if score==10 else (2 if score>=9 else 1)
		elif time<=GOLD[mode]: medal = 3
		elif time<=SILVER[mode]: medal = 2
		record = score if mode==SAVE else maxi(1,roundi(time*1000))
	notify("FINISH" if success else "TIME",player.p,Color("ffc353") if success else Color("ff6476"),"jingle" if success else "impact")

func _power(c: Car) -> void:
	if c.p.y>3.53 or (c.fuel>=100 and springs.is_empty()): return
	for i in pads.size():
		if recharge[i]>0 or c.fuel>=100: continue
		var large := full_pitch and i<6
		var reach := (2.08 if large else 1.44)*SCALE if full_pitch else 2.35
		if flat(pads[i],c.p)>reach or c.p.y>(1.68 if large else 1.65)*SCALE: continue
		recharge[i] = (10.0 if large else 4.0) if full_pitch else 4.2
		c.fuel = minf(100,c.fuel+((100 if large else 12) if full_pitch else 54))
		if c==player: feedback.emit("ui",-14,1.4,c.p,Color("ffbb32"))
	if c.pad_lock<=0:
		for pos in springs:
			if flat(pos,c.p)<3.9:
				c.launch(17.5 if mode!=SPRINT else 13.0)
				if c==player: feedback.emit("hydraulic",-18,1.3,c.p,Color("54dfff"))
				break

func _gate_pass(c: Car,index: int) -> bool:
	var goal := gate(index)
	if mode==SPRINT: return flat(c.p,goal)<6.7 and absf(c.p.y-goal.y)<4.4
	return goal.distance_to(c.p)<5.4

func _goal(b: Orb,dir: int) -> bool:
	if scored: return false
	if dir*b.p.z<depth+b.radius or dir*b.prev.z>=depth+b.radius: return false
	var t := inverse_lerp(dir*b.prev.z,dir*b.p.z,depth+b.radius)
	var point := b.prev.lerp(b.p,t)
	if point.y+b.radius>=goal_h or absf(point.x)+b.radius>=goal_w: return false
	scored = true
	return true

func _resolve(b: Orb) -> void:
	match mode:
		DUEL:
			if _goal(b,-1) or _goal(b,1):
				if b.p.z<0:
					score += 1
					notify("GOAL",b.p,Color("53f7cd"),"jingle")
				else:
					against += 1
					notify("RIVAL",b.p,Color("ff5273"),"impact")
				delay = 1.28
				if score==3 or against==3 or sudden: _finish(score>against)
		SAVE:
			shot_time += STEP
			var missed := _goal(b,1)
			if missed or shot_time>4.5 or (b.last==0 and (b.v.z<0 or absf(b.p.x)>14)):
				attempt += 1
				if missed:
					against += 1
					notify("MISS",b.p,Color("ff637b"),"impact")
				else:
					score += 1
					notify("SAVE",b.p)
				delay = 1
				if attempt>=10: _finish(score>=7)
		BANK,SMASH:
			for i in marks.size():
				if cleared[i]: continue
				var d := (b.p-marks[i]).abs()
				var hit := d.x<6.2 and d.y<4.2 and d.z<b.radius+0.12
				if mode==SMASH:
					hit = (d-Vector3.ONE*1.5).max(Vector3.ZERO).length()<b.radius and b.v.length()>3.5
				if hit:
					cleared[i] = 1
					score += 1
					notify("BREAK",marks[i],Color("ffce56"),"glass")
					if mode==SMASH: b.v *= 0.94
		RELAY:
			if flat(b.p,marks[score])<5.4 and b.p.y<6:
				cleared[score] = 1
				score += 1
				notify("GATE",b.p)
		DUNK:
			var dist := flat(b.p,HOOP)
			if b.prev.y>HOOP.y and b.p.y<=HOOP.y and dist<RIM-b.radius*0.6:
				score += 1
				notify("DUNK",b.p,Color("ffd44e"),"jingle")
				delay = 1
			elif dist>0.1:
				var nearest := HOOP+(b.p-HOOP).slide(Vector3.UP).normalized()*RIM
				var gap := b.p.distance_to(nearest)-b.radius-0.24
				b.reflect(nearest.direction_to(b.p),gap)
		POOL:
			var i := balls.find(b)
			var to := (marks[i]-b.p).slide(Vector3.UP)
			if to.length()<10 and b.p.y<4: b.v += to.normalized()*26*STEP
			if to.length()<4.5 and b.p.y<4:
				b.live = false
				cleared[i] = 1
				notify("POCKET",b.p,Orb.TINT[b.kind])
				score += 1
				if selected==i and score<3: switch_ball()

# Rounded contact at the bumper cap keeps an aerial shot above it clear.
func _bumper(p: Vector3,post: Vector3) -> Vector3:
	return p-(post+Vector3.UP*clampf(p.y,0.0,1.8))

func _deflect(c: Car) -> void:
	for post in bumpers:
		var offset := _bumper(c.p,post)
		var n := offset.normalized()
		if n.is_zero_approx(): n = Vector3.RIGHT
		var pen := BUMPER+c.extent(n)-offset.length()
		if pen<=0: continue
		c.p += n*pen
		# There are no driven wheel contacts on a rounded post. Give a
		# perfectly vertical landing a downhill tangent to roll off along.
		if n.y>0.8 and c.v.slide(Vector3.UP).length_squared()<4:
			var away := n.slide(Vector3.UP)
			if away.length_squared()<0.0001: away = c.face().slide(Vector3.UP)
			if away.length_squared()<0.0001: away = Vector3.RIGHT
			c.v += away.normalized()*2.2
		var speed := -c.v.dot(n)
		if speed>0: c.v += n*speed*1.35
		if speed>4: feedback.emit("impact",-16,1.45,c.p,Color("ffaa58"))

func _orb(b: Orb) -> void:
	b.step(STEP,width,depth,roof,player,bot)
	for post in bumpers:
		var offset := _bumper(b.p,post)
		var n := offset.normalized()
		var gap := offset.length()-BUMPER-b.radius
		if gap>=0: continue
		var speed := -b.v.dot(n)
		b.reflect(n,gap)
		if speed>0:
			b.v += n*(minf(8,speed*0.52) if mode==BANK else speed*0.28)
			b.v = b.v.limit_length(Car.Profile.MAX_BALL)
			feedback.emit("ring",-17,1.49,b.p,Color("e274fe"))
	if b.pad_lock<=0 and b.p.y<=b.radius+0.35:
		for pos in springs:
			if flat(pos,b.p)>4.4: continue
			b.v.y = 15.0
			b.pad_lock = 0.8
			if mode==DUNK:
				var t := 1.6
				b.v = (HOOP-b.p)/t+Vector3.UP*0.5*Orb.GRAVITY[b.kind]*t
				b.v.y += 1
			break
	if mode==LAB and b.floor_hit: chain = 0
	var power := b.impacts.x
	if power>1.5:
		touches += 1
		chain += 1
		best_chain = maxi(chain,best_chain)
		if mode==LAB and not school and not rush: score = best_chain
		if mode==LAB and not rush and chain>1: notify("CHAIN",b.p)
		elif player.kick>0: notify("FLIP",b.p,Color("ffcf59"),"impact")
		elif player.air>0.29: notify("AIR",b.p,Color("59ffe1"),"ring")
		else: feedback.emit("impact",clampf(-25+power*0.35,-24,-10),1.2,b.p,Color("fff1ba"))
	if player.reset_touch: notify("RESET",b.p,Color("fb95ff"))
	if bot and b.impacts.y>3: feedback.emit("impact",-19,0.87,b.p,Color("ff7189"))
	if b.bounce>4 and time>noise_time:
		noise_time = time+0.12
		feedback.emit("pop",-22,0.82,b.p,Color.TRANSPARENT)
	if not rush: _resolve(b)

func _bump() -> void:
	var delta := bot.p-player.p
	if delta.length_squared()>22: return
	var n := delta.normalized()
	if n.is_zero_approx(): n = Vector3.RIGHT
	var overlap := player.extent(n)+bot.extent(n)-delta.length()
	if overlap<=0: return
	# Separating axes prevent phantom impacts when passing side by side.
	for axis in [player.frame.x,player.frame.z,bot.frame.x,bot.frame.z]:
		var d := player.extent(axis)+bot.extent(axis)-absf(delta.dot(axis))
		if d<=0: return
		if d<overlap:
			n = axis*signf(delta.dot(axis))
			overlap = d
	player.p -= n*overlap*0.5
	bot.p += n*overlap*0.5
	var push := maxf((player.v-bot.v).dot(n),0)*0.66
	player.v -= n*push
	bot.v += n*push
	if push>5: feedback.emit("impact",-16,0.81,player.p,Color("ffad47"))

func step() -> void:
	if finished: return
	notice_time = maxf(0,notice_time-STEP)
	recovery = maxf(0,recovery-STEP)
	if delay>0:
		# Let the cars complete their arcs during the goal banner. Ball
		# contacts and scoring stay off until the next serve.
		for car: Car in [player,bot]:
			if not car: continue
			car.buffer = 0
			car.boost = false
			car.step(STEP,width,depth,roof)
			if not bumpers.is_empty(): _deflect(car)
		delay = maxf(0,delay-STEP)
		if delay<=0:
			reset_serve()
			countdown = 1.0
		return
	if countdown>0:
		var old := ceili(countdown)
		countdown = maxf(0,countdown-STEP)
		if ceili(countdown)!=old: feedback.emit("ui",-14,1.8 if countdown==0 else 0.98,player.p,Color.TRANSPARENT)
		return
	time += STEP
	for i in pads.size(): recharge[i] = maxf(0,recharge[i]-STEP)
	if rush:
		rush.tick(self)
		return
	var free := mode in [LAB,FLIGHT,SAVE]
	player.step(STEP,width,depth,roof,free)
	if player.pressed: feedback.emit("hydraulic",-20,1.6 if player.flip>0 else 1.12,player.p,Color("cee9fa"))
	if player.landed>7: feedback.emit("impact",-22,0.83,player.p,Color.TRANSPARENT)
	_power(player)
	if not bumpers.is_empty(): _deflect(player)
	if bot:
		if mode==DUEL: pilot.duel(bot,ball(),STEP,time,width,depth,player)
		else: pilot.circuit(bot,gate(against),gate(against+1),STEP)
		bot.step(STEP,width,depth,roof)
		_power(bot)
		_bump()
		bot.v = bot.v.limit_length(Car.MAX_SPEED)
	player.v = player.v.limit_length(Car.MAX_SPEED)
	if park: return
	if mode==LAB and not school:
		ring_lock = maxf(0,ring_lock-STEP)
		for p in marks:
			if ring_lock<=0 and p.distance_to(player.p)<5.4 and absf(p.z-player.p.z)<0.42:
				ring_lock = 1.0
				rings += 1
				notify("STUNT",p,Color("ffcc5e"))
	if mode in [SPRINT,FLIGHT]:
		if _gate_pass(player,score):
			splits.append(time)
			score += 1
			player.fuel = minf(player.fuel+25,100)
			notify("GATE",player.p)
		if bot and _gate_pass(bot,against): against += 1
	for i in balls.size():
		if not balls[i].live: continue
		_orb(balls[i])
		for j in i:
			if balls[j].live: balls[i].bump(balls[j])
	for b in balls: b.v = b.v.limit_length(Car.Profile.MAX_BALL)
	if school:
		school.tick(self)
		return
	if mode==LAB and (_goal(ball(),1) or _goal(ball(),-1)):
		notify("GOAL",ball().p)
		ball().reset(Vector3.ZERO)
		scored = false
		chain = 0
	if finished or mode==LAB: return
	if mode not in [DUEL,SAVE] and score>=GOALS[mode]: _finish(true)
	elif mode==SPRINT and against>=GOALS[mode]: _finish(false)
	elif TIMES[mode]>0 and time>=TIMES[mode]:
		if mode==DUEL:
			if score==against:
				if not sudden: notify("NEXT",player.p)
				sudden = true
			else: _finish(score>against)
		else: _finish(false)

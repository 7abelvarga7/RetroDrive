extends RefCounted
# One continuous run. The same checkpoint may be won on the ground, by
# vaulting through its crown, or by shooting the live ball ahead of the car.
const Tour := preload("res://arcade/tour.gd")
const Controls := preload("res://simulation/afterburn/controls.gd")
const Orb := preload("res://arcade/orb.gd")
const Car := Orb.Car
const DT := Car.Profile.STEP
const UP := Vector3.UP
const TRACK := 10.0
const HOOP := 4.2
const MINT := Color("58f8d7")
const PINK := Color("ff6098")
const GOLD := Color("ffcc58")
enum {SPRINT,SKY,STRIKE,WEAVE}
var route: Tour.Route
var id: int
var group: int
var rule: int
var park: bool
var pace: int
var sectors: int
var count: int
var spacing: float
var types := PackedByteArray()
var nodes := PackedVector3Array()
var rings := PackedVector3Array()
var progress := 0.0
var orb_s := 0.0
var ghost_s := 0.0
var ghost_v := 0.0
var ghost_time := 0.0
var jam := 0.0
var just_reset := false
var disruption := 0.0
var target_speed := 0.0
var par := 0.0
var remaining := 0.0
var flow := 0.0
var drafting := false
var carving := false
var chain := 0
var crowns := 0
var shots := 0
var hit := false
var fired := false
var warning := 0.0
var wrong := 0.0
var shot_age := 0.0
var ready := false
var points := 0
var combo_time := 0.0
var park_locks := PackedFloat32Array()
var stamp := false
var scene := preload("res://arcade/rush_venue.gd").new()

func at(s: float,lane := 0.0,y := 0.0) -> Vector3:
	var p := route.at(s)-route.bounds.get_center()+route.side(s)*lane
	return Vector3(p.x,y,p.y)

func facing(s: float) -> Vector3:
	var d := route.dir(s)
	return Vector3(d.x,0,d.y)

func yaw(s: float) -> float:
	var d := facing(s)
	return atan2(-d.x,-d.z)

func project(p: Vector3,s: float) -> float:
	return route.project(Vector2(p.x,p.z)+route.bounds.get_center(),s)

func _init(r: RefCounted,t: Tour) -> void:
	id = t.index
	group = t.page
	pace = t.pace
	route = t.route
	rule = Tour.RULE[id]
	park = rule==Tour.PARK
	sectors = Tour.SECTORS[id]
	spacing = route.total/sectors
	count = sectors*maxi(1,Tour.LAPS[id])
	r.pads.clear()
	r.springs.clear()
	r.bumpers.clear()
	r.marks.clear()
	r.cleared.clear()
	r.balls.clear()
	r.width = 750
	r.depth = 750
	r.roof = 54
	r.countdown = 0 if park else 2.45
	var ball := Orb.new(Tour.BALL[id],Vector3.ZERO)
	ball.world = r.world
	r.balls.append(ball)
	if park:
		_park(r)
	else:
		_course(r)
	r.recharge.resize(r.pads.size())
	r.recharge.fill(0)

func _course(r: RefCounted) -> void:
	target_speed = [11.0,15.0,19.5,23.0,26.8,31.0,36.0][pace-1]
	if rule in [Tour.RELAY,Tour.BANK]: target_speed *= 0.87
	par = spacing*count/target_speed
	remaining = par if rule!=Tour.BANK else par*0.34
	for i in sectors:
		var s := (i+1)*spacing
		var type := SPRINT
		if id==Tour.JETS: type = [SKY,WEAVE,STRIKE,SPRINT,SKY,STRIKE][i%6]
		elif rule==Tour.RELAY: type = STRIKE if i%3!=1 else SKY
		elif (i+group)%4==2 or i==sectors-1: type = STRIKE
		elif rule==Tour.SLALOM: type = SKY if i%3==1 else WEAVE
		elif i%2==0: type = SKY
		elif rule==Tour.BANK: type = WEAVE
		types.append(type)
		nodes.append(at(s))
		var lane := 0.0
		if type==WEAVE: lane = 5.0 if i%2 else -5.0
		var y := 6.7 if type==SKY else (2.8 if type==STRIKE else 2.1)
		rings.append(at(s,lane,y))
		if type==SKY: r.springs.append(at(s-14))
		r.pads.append(at(s-spacing*0.55,0 if i%3==0 else (3 if i%2 else -3)))
		r.pads.append(at(s-25,5.3 if i%2 else -5.3))
	r.start = at(0)
	r.player.spawn(r.start,yaw(0))
	r.player.fuel = 66
	if rule==Tour.PACE:
		r.bot = Car.new(0)
		r.bot.spawn(at(0,3.8),yaw(0))
	_ready_shot(r)

func _park(r: RefCounted) -> void:
	r.width = 57+group*6
	r.depth = 83-group*5
	r.roof = 42
	r.start = Vector3(0,0,r.depth*0.65)
	r.player.spawn(r.start)
	for i in sectors:
		var angle := TAU*i/sectors
		var dir := Vector3(sin(angle),0,-cos(angle))
		var p := dir*Vector3(r.width-15,0,r.depth-18)
		if group==1 and i%2: p *= 0.59
		if group==2: p.x *= cos(angle)
		var sky := (i+group)%3==1
		nodes.append(p)
		rings.append(p+UP*(8.4 if sky else 3.1))
		types.append(SKY if sky else STRIKE)
		if sky: r.springs.append(p-dir*12)
		elif group!=0: r.bumpers.append(p+dir*6.8)
	park_locks.resize(sectors)
	r.ball().reset(Vector3(0,3,14))
	if group==2:
		for side in [-1,1]:
			var extra := Orb.new(1 if side<0 else 4,Vector3(side*14,3,-8))
			extra.world = r.world
			r.balls.append(extra)

func current(r: RefCounted) -> int:
	return types[r.score%sectors]

func target(r: RefCounted) -> Vector3:
	return rings[r.score%sectors]

func _ready_shot(r: RefCounted) -> void:
	# The final changes shot weight as you cross each sector.
	if id==Tour.JETS and current(r)==STRIKE:
		var replacement := Orb.new([0,2,3,1,4,0][(r.score/3)%6],Vector3.ZERO)
		replacement.world = r.world
		r.balls[0] = replacement
	var b: Orb = r.ball()
	hit = false
	fired = false
	shot_age = 0
	b.live = current(r)==STRIKE
	if not b.live: return
	orb_s = (r.score+1)*spacing-minf(spacing*0.60,38)
	b.reset(at(orb_s))

func _respot(r: RefCounted) -> void:
	var c: Car = r.player
	var s := maxf(r.score*spacing,minf(progress,(r.score+1)*spacing-16))
	if current(r)==STRIKE and not hit:
		_ready_shot(r)
		s = minf(s,orb_s-9)
	progress = s
	just_reset = true
	var fuel := c.fuel
	c.spawn(at(s),yaw(s))
	c.fuel = maxf(fuel,35)
	chain = 0
	wrong = 0
	warning = 0
	jam = 0
	flow = 0

func actions(a: RefCounted,pressed: int) -> void:
	var r: RefCounted = a.run
	if r.countdown>0 or r.recovery>0: return
	if pressed & (1<<Controls.CAR_RESET):
		if park: r.player.spawn(r.start)
		else: _respot(r)
		a.arena.snap = true
		r.recovery = 0.45
	if park and pressed & (1<<Controls.CYCLE):
		if r.balls.size()>1: r.selected = (r.selected+1)%r.balls.size()
		else:
			var b := Orb.new((r.ball().kind+1)%5,Vector3(0,3,14))
			b.world = r.world
			r.balls[0] = b
	if pressed & ((1<<Controls.BALL_RESET)|(1<<Controls.LOB)):
		if park:
			var c: Car = r.player
			var d := c.face().slide(UP).normalized()
			var p := (c.p+d*12).clamp(Vector3(-r.width+9,3,-r.depth+6),Vector3(r.width-9,3,r.depth-6))
			r.ball().reset(p,UP*16.0-d*3.0 if pressed & (1<<Controls.LOB) else Vector3.ZERO)
		elif current(r)==STRIKE and not hit:
			_respot(r)
			a.arena.snap = true

# A visible non-contact pace car. It plans before turns and must accelerate
# from each apex. Its pace is independent of the player's position.
func _ghost(r: RefCounted) -> void:
	if not r.bot or ghost_time>0: return
	var c: Car = r.bot
	c.snap_pose()
	var d := facing(ghost_s)
	var turn := d.signed_angle_to(facing(ghost_s+8+ghost_v*0.48),UP)
	var speed := target_speed*1.16/(1+absf(turn)*0.45)
	disruption = maxf(0,disruption-DT)
	if disruption>0: speed *= 0.45
	ghost_v = move_toward(ghost_v,speed,DT*(21 if speed>ghost_v else 32))
	ghost_s += ghost_v*DT
	c.steer = clampf(-turn*2,-1,1)
	c.boosting = speed>ghost_v+3 or ghost_v>36
	c.p = at(ghost_s,3.8*cos(ghost_s*0.018),c.half.y)
	c.frame = Basis(UP,yaw(ghost_s))
	c.v = (c.p-c.prev)/DT
	c.wheels.integrate(c,DT)
	r.against = floori(ghost_s/spacing)
	if ghost_s>=count*spacing: ghost_time = r.time

func _rail(o: RefCounted,s: float,extent: float,ball: bool) -> float:
	s = project(o.p,s)
	var p := at(s)
	var n := facing(s).cross(UP)
	var x: float = (o.p-p).dot(n)
	if absf(x)>TRACK-extent:
		n *= signf(x)
		o.p -= n*(absf(x)-TRACK+extent)
		var speed: float = o.v.dot(n)
		if speed>0:
			o.v -= n*speed*(1.60 if ball else 1.08)
			if not ball and speed>8: chain = 0
		if not ball and o.grounded and o.gas>0.1 and o.face().dot(n)>0.1:
			# Let the tyres catch along the barrier instead of deadlocking
			# the nose against it on the exit from a jump.
			var turn: float = o.face().signed_angle_to(facing(s),UP)
			o.frame = o.frame.rotated(UP,clampf(turn,-3.3*DT,3.3*DT)).orthonormalized()
	return s

func _strike(r: RefCounted,goal: float) -> void:
	var b: Orb = r.ball()
	b.step(DT,r.width,r.depth,r.roof,r.player)
	orb_s = _rail(b,orb_s,b.radius,true)
	if b.impacts.x>0.65:
		shot_age = 0
		fired = true
		r.touches += 1
		r.feedback.emit("impact",-14,1.25,b.p,GOLD)
	# A charged ball follows the magnetic rails around a bend. It still
	# needs a driving hit, and a bad angle can bank it back at the driver.
	if fired:
		shot_age += DT
		var d := facing(orb_s)
		var speed := b.v.dot(d)
		if speed>1.0:
			var aim := b.p.direction_to(at(orb_s+minf(13,goal-orb_s+3),0,b.p.y))
			var lateral := b.v.slide(UP)
			b.v += (aim*lateral.length()-lateral)*minf(1,DT*5.4)
		if orb_s>=goal and speed>0:
			hit = true
			b.live = false
			shots += 1
			var clean := b.p.distance_to(target(r))<HOOP-b.radius*0.4
			if clean and shot_age<1.6:
				_bonus(r,b.p,1.6,"ROCKET")
			else: _bonus(r,b.p,0.7,"GOAL")
	if not hit and (progress>orb_s+5 or orb_s<goal-spacing-3 or orb_s>goal+3):
		warning += DT
		if warning>1.65:
			_respot(r)
			r.notify("RETRY",r.player.p,PINK,"ui")
	else: warning = 0

func _bonus(r: RefCounted,p: Vector3,value: float,name: String) -> void:
	r.player.fuel = minf(100,r.player.fuel+30)
	if rule!=Tour.PACE: remaining += value
	else: disruption += value
	r.notify(name,p,GOLD,"jingle")

func _cross(r: RefCounted) -> void:
	var i: int = r.score%sectors
	var crown: bool = r.player.p.distance_to(rings[i])<HOOP and (types[i]!=SKY or r.player.p.y>3.1)
	if crown or hit:
		chain += 1
		# Three consecutive clean gates open a short unlimited-boost window.
		if chain%3==0: flow = 2.4
		r.best_chain = maxi(chain,r.best_chain)
		if crown and not hit:
			crowns += 1
			_bonus(r,r.player.p,0.65+0.15*mini(chain,5),"AIR" if types[i]==SKY else "LINE")
	else:
		chain = 0
		r.notify("GATE",nodes[i])
	r.player.fuel = minf(100,r.player.fuel+14)
	r.score += 1
	r.splits.append(r.time)
	if rule==Tour.BANK: remaining += par*0.59/count
	if r.score>=count:
		_finish(r,true)
	else: _ready_shot(r)

func _finish(r: RefCounted,success: bool) -> void:
	r._finish(success)
	if not success: return
	r.record = maxi(1,roundi(r.time*1000))
	r.medal = 3 if r.time<=par*0.8 and crowns>=count/3 else (2 if r.time<=par else 1)

func _score(r: RefCounted,p: Vector3,value: int,name: String) -> void:
	chain = mini(8,chain+1)
	combo_time = 5.5
	points += value*chain
	r.best_chain = maxi(chain,r.best_chain)
	r.notify(name,p,GOLD,"jingle")
	if points>=1000 and not ready:
		ready = true
		r.notify("STAMP",p,MINT,"jingle")

func _freestyle(r: RefCounted) -> void:
	combo_time = maxf(0,combo_time-DT)
	if combo_time<=0: chain = 0
	if not r.bumpers.is_empty(): r._deflect(r.player)
	for i in r.balls.size():
		var b: Orb = r.balls[i]
		r._orb(b)
		for j in i: b.bump(r.balls[j])
		if b.impacts.x>2: _score(r,b.p,90 if r.player.air>0.16 or r.player.kick>0 else 30,"AIR" if r.player.air>0.16 else "HIT")
	for i in sectors:
		park_locks[i] = maxf(0,park_locks[i]-DT)
		if park_locks[i]>0: continue
		var p := rings[i]
		var normal := p.slide(UP).normalized()
		for o: RefCounted in [r.player] if types[i]==SKY else r.balls:
			if p.distance_to(o.p)>HOOP: continue
			if (o.p-p).dot(normal)*(o.prev-p).dot(normal)>0 or absf(o.v.dot(normal))<1: continue
			_score(r,p,250 if types[i]==SKY else 400,"AIR" if types[i]==SKY else "GOAL")
			park_locks[i] = 4
			r.score += 1
			break

# Draft only in the wake of a nearby rival on the same piece of road.
# A slide has to move forward at speed to earn boost. A stationary donut
# or repeated wall contact cannot charge the tank.
func _recharge(r: RefCounted) -> void:
	var c: Car = r.player
	var forward := c.v.dot(facing(progress))
	var trail := ghost_s-progress
	drafting = r.bot!=null and trail>2.8 and trail<17 and forward>9 and absf((c.p-r.bot.p).dot(r.bot.frame.x))<3.6
	carving = c.grounded and c.sliding and forward>12 and absf(c.v.dot(c.frame.x))>3 and absf(c.steer)>0.26
	if drafting or carving: c.fuel = minf(100,c.fuel+DT*(26 if carving else 17))

func tick(r: RefCounted) -> void:
	var c: Car = r.player
	flow = maxf(0,flow-DT)
	var fuel := c.fuel
	c.step(DT,r.width,r.depth,r.roof,park or flow>0)
	if flow>0: c.fuel = fuel
	if c.pressed: r.feedback.emit("hydraulic",-20,1.35,c.p,MINT)
	if c.landed>7: r.feedback.emit("impact",-23,0.88,c.p,Color.TRANSPARENT)
	r._power(c)
	if park:
		_freestyle(r)
		return
	_ghost(r)
	progress = _rail(c,progress,1.0,false)
	_recharge(r)
	var goal: float = (r.score+1)*spacing
	if current(r)==STRIKE and not hit: _strike(r,goal)
	if progress>=goal and (current(r)!=STRIKE or hit): _cross(r)
	if r.finished: return
	wrong = wrong+DT if progress<goal-spacing-10 or c.v.dot(facing(progress))<-3 else 0.0
	jam = jam+DT if c.gas>0.25 and c.v.length_squared()<1.44 else 0
	if wrong>3.0 or jam>1.3: _respot(r)
	if rule==Tour.PACE:
		if ghost_time>0: _finish(r,false)
	else:
		remaining -= DT
		if remaining<=0: _finish(r,false)

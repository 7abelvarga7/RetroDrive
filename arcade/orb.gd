extends RefCounted
const Car := preload("res://arcade/chassis.gd")
const Profile := Car.Profile
const Surface := Car.Surface
var world: Surface
var goals := false
var goal_size := Vector2.ZERO
var previous_frame := Basis.IDENTITY
var contacts := 0
var base_impulse := 0.0
var correction := 0.0
var impacts := Vector2.ZERO
var exhausted := 0
enum {PULSE,FOAM,CORE,COMET,ORBIT}
const NAMES := ["PULSE","FOAM","CORE","COMET","ORBIT"]
const TINT := [Color("ffba43"),Color("52eece"),Color("e081ff"),Color("ff644a"),Color("95ccff")]
const TRAIT := [["STANDARD","ALAP"],["LIGHT","KÖNNYŰ"],["HEAVY","NEHÉZ"],["HIGH BOUNCE","RUGALMAS"],["LOW GRAVITY","LEBEGŐ"]]
const MASSES := [Profile.BALL,12.0,60.0,24.0,18.0]
const SIZE := [Profile.RADIUS,2.1,1.48,1.36,1.68]
const SPIN_CAP := 6.0
# Ball-only impulse multiplier against relative centre speed (m/s).
# Fit to https://www.smish.dev/rocket_league/ball_simulation_3/
const SHOT := [Vector2(0,0.65),Vector2(4.6,0.55),Vector2(23,0.30)]
const BOUNCE := [0.60,0.70,0.39,0.89,0.56]
const GRAVITY := [Profile.G,9.0,19.5,14.4,10.0]
const POWER := [1.0,1.10,0.76,1.17,0.96]
var kind: int
var radius: float
var mass: float
var p := Vector3.ZERO
var v := Vector3.ZERO
var spin := Vector3.ZERO
var frame := Basis.IDENTITY
var last := -1
var floor_hit := false
var bounce := 0.0
var live := true
var pad_lock := 0.0
var prev := Vector3.ZERO

func _init(type: int,at: Vector3) -> void:
	kind = type
	radius = SIZE[type]
	mass = MASSES[type]
	reset(at)

func reset(at: Vector3,velocity := Vector3.ZERO) -> void:
	p = at
	p.y = maxf(radius,p.y)
	prev = p
	v = velocity
	spin = Vector3.ZERO
	frame = Basis.IDENTITY
	previous_frame = frame
	contacts = 0
	base_impulse = 0
	correction = 0
	impacts = Vector2.ZERO
	bounce = 0
	floor_hit = false
	last = -1
	pad_lock = 0
	live = true

func reflect(n: Vector3,gap: float) -> void:
	if gap>0: return
	p -= n*gap
	var approach := -v.dot(n)
	if approach<0: return
	if kind==PULSE:
		# Friction acts at the contact point. At roll without slip the
		# linear and rotational terms cancel, including along a bank.
		# https://www.smish.dev/rocket_league/ball_simulation_1/
		var slip := v.slide(n)+radius*n.cross(spin)
		var friction := -slip*0.285*minf(1,2*approach/maxf(slip.length(),0.00001))
		var rebound: float = BOUNCE[kind] if approach>0.25*Profile.S else 0.0
		v += n*approach*(1+rebound)+friction
		spin = (spin-n.cross(friction)*(2.5/radius)).limit_length(SPIN_CAP)
		bounce = maxf(bounce,approach)
		if n.y>0.85: floor_hit = true
		return
	var roll := n.cross(v)/radius
	var slow := approach<1.6
	v += n*approach*(1.0 if slow else 1.0+BOUNCE[kind])
	v += (spin.cross(n)*radius-v.slide(n))*(0.012 if slow else 0.095)
	spin = spin.lerp(roll,0.12 if slow else 0.45)
	bounce = maxf(bounce,approach)
	if n.y>0.85:
		floor_hit = true
		if slow: v *= 0.995 if kind==CORE else 0.9978

func _wall(pos: Vector3,width: float,depth: float,roof: float) -> Vector4:
	var s := Surface.sample(pos,width,roof)
	var end := depth-absf(pos.z)
	var into_field := Vector3(0,0,-signf(pos.z))
	if goals and absf(pos.x)<goal_size.x and pos.y<goal_size.y:
		# Closest point on the frame, including oblique glances at a post.
		# Continue the side and upper faces through the short goal tunnel.
		var side := goal_size.x-absf(pos.x)
		var bar := goal_size.y-pos.y
		var rim := Vector3(-signf(pos.x)*side,0,0) if side<bar else Vector3.DOWN*bar
		rim += into_field*maxf(0,end)
		end += radius*2+1.25
		if rim.length()<minf(s.w,end):
			var n := rim.normalized()
			s = Vector4(n.x,n.y,n.z,rim.length())
	if end<s.w: s = Vector4(0,0,into_field.z,end)
	s.w -= radius
	return s

func _box_gap(car: Car,at: Vector3,t: float) -> float:
	var rot := car.previous_frame.slerp(car.frame,t)
	var local := rot.transposed()*(at-car.prev.lerp(car.p,t))-car.offset
	return (local-local.clamp(-car.half,car.half)).length()-radius

# Conservative advancement also catches a glancing pass with both ends
# outside the rounded corner. The denominator bounds relative motion.
func _toi(car: Car,id: int,move: Vector3,start: float) -> float:
	var travel := car.prev.distance_to(car.p)*(1-start)
	var lever := car.half.length()+car.offset.length()
	var reach := move.length()+travel
	if p.distance_squared_to(car.p)>pow(radius+lever+reach+0.05,2):
		contacts &= ~(1<<id)
		return 2.0
	# Include the swept corners of a dodging car, even during a late bounce.
	var angle := car.previous_frame.get_rotation_quaternion().angle_to(car.frame.get_rotation_quaternion())
	reach = maxf(0.00001,reach+angle*lever*(1-start))
	var t := 0.0
	for i in 12:
		var gap := _box_gap(car,p+move*t,lerpf(start,1,t))
		if i==0 and gap>0.04: contacts &= ~(1<<id)
		if gap<0.0001: return t
		t += gap/reach
		if t>1: return 2.0
	if _box_gap(car,p+move,1)<0: return 1.0
	return 2.0

func step(dt: float,width: float,depth: float,ceiling: float,one: Car = null,two: Car = null) -> void:
	prev = p
	previous_frame = frame
	floor_hit = false
	bounce = 0
	base_impulse = 0
	correction = 0
	impacts = Vector2.ZERO
	pad_lock = maxf(0,pad_lock-dt)
	v.y -= GRAVITY[kind]*dt
	if kind!=PULSE: v += spin.cross(v).limit_length(520)*0.004*dt
	v = (v*exp(-dt*0.03056)).limit_length(Profile.MAX_BALL)
	var start := 0.0
	var visited := 0
	for attempt in 6:
		var move := v*dt*(1-start)
		var time := 1.0
		var owner := -1
		var end := _wall(p+move,width,depth,ceiling)
		if end.w<0:
			var lo := 0.0
			var hi := 1.0
			var begin := _wall(p,width,depth,ceiling)
			if begin.w>0.00001:
				for k in 11:
					var mid := (lo+hi)*0.5
					if _wall(p+move*mid,width,depth,ceiling).w>0: lo = mid
					else: hi = mid
				time = hi
			else: time = 0
			owner = 2
		if world and world.near_fixture(p):
			var safe := world.sweep(p,move,radius)
			if safe<time:
				time = safe
				owner = 3
		for i in 2:
			var car := one if i==0 else two
			if not car or visited & (1<<i): continue
			var t := _toi(car,i,move,start)
			if t<=time:
				time = t
				owner = i
		p += move*time
		start += time*(1-start)
		if owner<0: break
		if owner<2:
			visited |= 1<<owner
			impacts[owner] = touch(one if owner==0 else two,owner,start)
		else:
			var field := _wall(p,width,depth,ceiling)
			if owner==3:
				var d := Vector3.INF
				for f in world.fixtures:
					var from := p-f-Vector3.UP*clampf(p.y,0,1.8)
					if from.length_squared()<d.length_squared(): d = from
				var norm := d.normalized()
				field = Vector4(norm.x,norm.y,norm.z,d.length()-radius-Surface.BUMPER)
			var n := Vector3(field.x,field.y,field.z)
			var speed := -v.dot(n)
			reflect(n,minf(field.w,0))
			if owner==3 and speed>0:
				v += n*(minf(8,speed*0.52) if kind==COMET else speed*0.28)
			# Leave more than one float32 position unit of clearance. If
			# the ball starts exactly against the end wall, a later floor
			# impact can otherwise select that same wall at t=0 forever.
			if owner==2 and field.w<=0.00001:
				p += n*0.00005
		v = v.limit_length(Profile.MAX_BALL)
		if start>=0.99999: break
		if attempt==5: exhausted += 1
	if kind!=PULSE: spin *= exp(-0.3*dt)
	else: spin = spin.limit_length(SPIN_CAP)
	if spin.length_squared()>0.0001:
		frame = (Basis(spin.normalized(),spin.length()*dt)*frame).orthonormalized()

# Change in relative velocity at contact from one unit of impulse.
# A supported car transmits the downward component into the tyres.
func _effect(j: Vector3,n: Vector3,rot: Basis,arm: Vector3,car: Car) -> Vector3:
	var dv := (j+2.5*j.slide(n))/mass
	if car.grounded and n.dot(rot.y)>0:
		return dv+j.slide(rot.y)/Profile.MASS
	var angular := rot*((rot.transposed()*arm.cross(j))*car.inverse_inertia)
	return dv+j/Profile.MASS+angular.cross(arm)

func touch(car: Car,id: int,t := 1.0) -> float:
	var rot := car.previous_frame.slerp(car.frame,t)
	var origin := car.prev.lerp(car.p,t)
	var local := rot.transposed()*(p-origin)-car.offset
	var nearest := local.clamp(-car.half,car.half)
	var from_body := rot*(local-nearest)
	var dist := from_body.length()
	if dist>radius+0.001:
		if dist>radius+0.04: contacts &= ~(1<<id)
		return 0
	var n := from_body/dist if dist>0.0001 else Vector3.UP
	var fresh := not (contacts & (1<<id))
	contacts |= 1<<id
	if fresh and not car.grounded and car.air>0.14 and car.flip<=0 and p.y>radius+0.35:
		if local.y< -car.half.y and car.wheels.on_ball(car,p,radius,origin,rot):
			car.dodge = 1.25
			car.release_charge = true
			car.reset_touch = true
	p += n*maxf(0,radius-dist)
	var arm := rot*(nearest+car.offset)
	var period := 0.56 if car.shore else Car.FLIP_TIME
	var angular := rot*(car.spin+car.axis*TAU/period if car.flip>0 else car.spin)
	var rel := car.v+angular.cross(arm)-v-spin.cross(-n*radius)
	var closing := rel.dot(n)
	if closing<=0: return 0
	var inv := 1.0/mass+1.0/Profile.MASS
	var cross := rot.transposed()*arm.cross(n)
	if not car.grounded: inv += cross.dot(cross*car.inverse_inertia)
	# Body contact and the extra ball-only shot are separate. Using
	# wall restitution here too robbed the car of momentum at kickoff.
	var restitution: float = BOUNCE[kind]*smoothstep(1.0,7.0,closing) if fresh and kind!=PULSE else 0.0
	var impulse := closing*(1+restitution)/inv
	var tangent := (rel.slide(n)*mass*0.19).limit_length(impulse*0.23)
	if kind==PULSE:
		var response := Basis(_effect(Vector3.RIGHT,n,rot,arm,car),
			_effect(Vector3.UP,n,rot,arm,car),_effect(Vector3.BACK,n,rot,arm,car))
		# A hard strike still needs a little separation at the bumper.
		# Fade this out for catches and repeated roof contact.
		var recoil := 0.045*smoothstep(32,55,closing/Profile.S) if fresh else 0.0
		var solution := response.inverse()*(rel+n*(closing*recoil))
		impulse = maxf(0,solution.dot(n))
		# Re-solve normal speed after limiting friction. A supported car
		# has a different effective mass vertically and horizontally.
		var slide := solution.slide(n)
		if slide.length()>impulse*0.285:
			var ratio := slide.normalized()*0.285
			impulse = closing*(1+recoil)/maxf(0.00001,n.dot(response*(n+ratio)))
			tangent = ratio*impulse
		else: tangent = slide
	base_impulse += impulse
	var extra := 0.0
	var aim := n
	if fresh and kind==PULSE:
		var relative := minf(Profile.MAX_BALL,car.v.distance_to(v))
		var away := p-origin
		away.y *= 0.35
		var forward := -rot.z
		aim = (away-forward*away.dot(forward)*0.35).normalized()
		extra = relative*Profile.sample(SHOT,relative/Profile.S)*smoothstep(0.35,2.1,closing)
		correction += extra*mass
	elif fresh and closing>3:
		var nose := maxf(0,car.face().dot(n))
		var lever := clampf(1-absf(nearest.x)/car.half.x,0,1)
		extra = minf(9.0,closing*(0.05+0.10*nose*lever)+minf(car.kick*14,5))
		if car.body==2: extra += minf(2,closing*0.07)
		extra *= POWER[kind]
		correction += extra*mass
	var force := n*impulse+tangent
	v = (v+force/mass+aim*extra).limit_length(Profile.MAX_BALL)
	spin = (spin-n.cross(tangent)*2.5/(radius*mass)).limit_length(SPIN_CAP if kind==PULSE else 17)
	if car.grounded and force.dot(rot.y)>0: force = force.slide(rot.y)
	car.v = (car.v-force/Profile.MASS).limit_length(Profile.MAX_SPEED)
	if not car.grounded:
		car.spin = (car.spin-(rot.transposed()*arm.cross(force))*car.inverse_inertia).limit_length(Profile.MAX_SPIN)
	last = id
	return impulse/mass+extra if fresh else 0

func bump(other: RefCounted) -> void:
	var delta: Vector3 = other.p-p
	var gap: float = radius+other.radius-delta.length()
	if gap<=0: return
	var n := delta.normalized() if delta.length_squared()>0.001 else Vector3.RIGHT
	var share: float = other.mass/(mass+other.mass)
	p -= n*gap*share
	other.p += n*gap*(1-share)
	var response := maxf(0,(v-other.v).dot(n))*1.70
	v -= n*response*share
	other.v += n*response*(1-share)

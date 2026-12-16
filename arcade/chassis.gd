extends RefCounted
# Local -Z is the nose. Positions are hull centres, not the mesh pivot.
# All movement, including the opponent, runs in two 120 Hz steps per frame.
const NAMES := ["MANTA","TALON","PICKUP"]
const HALF := [Vector3(0.89,0.414,1.24),Vector3(1.04,0.59,2.27),Vector3(1.08,0.83,2.36)]
const CURVE := 6.0
const MAX_SPEED := 48.3
const GRAVITY := 13.65
const FLIP_TIME := 0.62
var travel := 0.0
var body := 0
var half: Vector3
var p := Vector3.ZERO
var v := Vector3.ZERO
var frame := Basis.IDENTITY
var spin := Vector3.ZERO
var grounded := true
var fuel := 100.0
var boosting := false
var sliding := false
var air := 0.0
var grace := 0.0
var hold := 0.0
var dodge := 0.0
var flip := 0.0
var axis := Vector3.ZERO
var steer := 0.0
var buffer := 0.0
var kick := 0.0
var upside := 0.0
var landed := 0.0
var reset_lock := 0.0
var reset_touch := false
var pad_lock := 0.0
var pressed := false
var gas := 0.0
var stick := Vector2.ZERO
var roll := 0.0
var boost := false
var slide := false
var jump := false

func _init(type := 0) -> void:
	body = type
	half = HALF[body]

func spawn(at: Vector3,heading := 0.0) -> void:
	p = at
	p.y = half.y
	v = Vector3.ZERO
	frame = Basis(Vector3.UP,heading)
	spin = Vector3.ZERO
	grounded = true
	air = 0
	grace = 0.08
	buffer = 0
	hold = 0
	dodge = 0
	flip = 0
	upside = 0
	kick = 0
	steer = 0
	landed = 0
	reset_lock = 0
	reset_touch = false
	fuel = 100
	pad_lock = 0
	pressed = false
	sliding = false
	boosting = false

func face() -> Vector3:
	return -frame.z

func jump_tap() -> void:
	buffer = 0.115

func launch(speed: float) -> void:
	v.y = speed
	grounded = false
	dodge = 1.65
	air = 0
	grace = 0
	hold = 0
	pad_lock = 0.55

func _jump() -> void:
	if grounded or grace>0:
		v = v.slide(frame.y)+frame.y*6.14
		grounded = false
		grace = 0
		air = 0
		hold = 0.20
		dodge = 1.48
	elif dodge>0 and air>0.065:
		hold = 0
		dodge = 0
		spin = Vector3.ZERO
		if stick.length()<0.34:
			v += frame.y*6.14
		else:
			var dir := stick.normalized()
			var thrust := frame*Vector3(dir.x,0,dir.y)
			axis = Vector3(dir.y,0,-dir.x)
			flip = FLIP_TIME
			kick = 0.42
			v += thrust*10.5
			if v.y<0: v.y *= 0.28
	else: return
	buffer = 0
	pressed = true

func _road(dt: float) -> void:
	var front := face()
	var along := v.dot(front)
	var speed := absf(along)
	var braking := gas*along < -0.1
	var max_turn := lerpf(3.55,1.53,clampf(speed/38,0,1))
	if body==0: max_turn *= 1.09
	if body==2: max_turn *= 0.92
	sliding = slide and speed>3
	var turn := -steer*max_turn*clampf(v.length()*0.32,0.28,1.0)
	if sliding: turn *= 1.52
	if along < -0.4: turn = -turn
	frame = frame.rotated(frame.y,turn*dt).orthonormalized()
	front = face()
	var lateral := v.dot(frame.x)
	v -= frame.x*lateral*(1.0-exp(-dt*(1.45 if sliding else 13.0)))
	var pedal := 1.0 if boosting else gas
	if absf(pedal)<0.02:
		v -= front*clampf(along,-6.8*dt,6.8*dt)
	elif braking and not boosting:
		v += front*pedal*73.5*dt
	else:
		var limit := (31.5 if body==1 else 29.4) if pedal>0 else 15.0
		if speed<limit: v += front*pedal*(33.6-29.8*speed/limit)*dt
		elif not boosting: v -= front*signf(along)*5.5*dt
	# Gravity on a bank or a wall still acts along its tangent.
	v += Vector3.DOWN.slide(frame.y)*GRAVITY*dt

func _aerial(dt: float) -> void:
	air += dt
	sliding = false
	if not jump: hold = 0
	if hold>0:
		v += frame.y*30.6*dt
		hold -= dt
	if flip>0:
		var step := minf(dt,flip)
		# Counter-pitch arrests a forward/backward flip for a faster recovery.
		if axis.x*stick.y < -0.7 and flip<0.39:
			flip = 0
		else:
			frame = (frame*Basis(axis,step*TAU/FLIP_TIME)).orthonormalized()
			flip -= step
	else:
		var aim := Vector3(stick.y*4.9,-stick.x*3.9,-roll*5.9)
		if slide and is_zero_approx(roll):
			aim.z = -stick.x*5.9
			aim.y = 0
		spin = spin.lerp(aim,1.0-exp(-dt*(10 if body!=2 else 8)))
		if spin.length_squared()>0.00001:
			frame = (frame*Basis(spin.normalized(),spin.length()*dt)).orthonormalized()
	v += (Vector3.DOWN*GRAVITY+face()*gas*2.35)*dt

# Distance to the side bank is measured along the inner quarter-circle.
# Ball and tyres query the same surface the stadium draws.
static func bank(pos: Vector3,width: float) -> Vector4:
	var u := absf(pos.x)-width+CURVE
	if u<=0: return Vector4(0,1,0,pos.y)
	if pos.y>=CURVE: return Vector4(-signf(pos.x),0,0,width-absf(pos.x))
	var d := Vector2(u,pos.y-CURVE)
	var n := -d.normalized()
	return Vector4(n.x*signf(pos.x),n.y,0,CURVE-d.length())

func extent(n: Vector3) -> float:
	var local := (frame.transposed()*n).abs()
	return local.dot(half)

func _surface(dt: float,width: float,depth: float,ceiling: float) -> void:
	var surface := bank(p,width)
	var n := Vector3(surface.x,surface.y,0)
	var contact := half.y if grounded else extent(n)
	var gap := surface.w-contact
	var incoming := v.dot(n)
	var was := grounded
	grounded = false
	if gap<=0.045 and incoming<=0.45 and (air>0.065 or was or v.y<=0):
		# Dodge into the ground just as the wheels meet it to carry the
		# horizontal impulse without completing a full somersault.
		if flip>FLIP_TIME-0.085 and incoming<0 and frame.y.dot(n)>0.82:
			flip = 0
		if frame.y.dot(n)>0.50 and flip<=0:
			if not was:
				landed = -incoming
				v = v.slide(n)
			var transport := Basis(Quaternion(frame.y,n))
			frame = (transport*frame).orthonormalized()
			v = (transport*v).slide(n)
			p += n*(half.y-surface.w)
			grounded = true
			grace = 0.08
			dodge = 0
			hold = 0
			air = 0
			reset_lock = 0
			spin = Vector3.ZERO
			upside = 0
		elif gap<=0:
			p -= n*gap
			v -= n*minf(0,incoming)*1.17
			upside += dt
			if flip<=0 and (upside>0.13 or jump):
				var side := frame.z.cross(n)
				if side.length()<0.01: side = -frame.x
				var right := -side.normalized()
				frame = frame.slerp(Basis(right,n,right.cross(n)),1.0-exp(-13*dt))
	elif gap<0: p -= n*gap
	if was and not grounded: dodge = 1.48
	var end := depth-extent(Vector3.BACK)
	if absf(p.z)>end:
		p.z = signf(p.z)*end
		if v.z*p.z>0: v.z *= -0.28
	var roof := ceiling-extent(Vector3.UP)
	if p.y>roof:
		p.y = roof
		v.y = minf(0.0,-0.25*v.y)
		grounded = false
		dodge = 1.48

func step(dt: float,width: float,depth: float,ceiling: float,unlimited := false) -> void:
	pressed = false
	reset_lock = maxf(0,reset_lock-dt)
	reset_touch = false
	landed = 0
	steer = move_toward(steer,stick.x,dt*9.5)
	grace = maxf(0,grace-dt)
	kick = maxf(0,kick-dt)
	pad_lock = maxf(0,pad_lock-dt)
	dodge = maxf(0,dodge-dt)
	if buffer>0:
		_jump()
		buffer -= dt
	boosting = boost and (unlimited or fuel>0)
	if grounded: _road(dt)
	else: _aerial(dt)
	if boosting:
		v += face()*dt*(20.8 if grounded else 22.2)
		if not unlimited: fuel = maxf(0,fuel-33.3*dt)
	elif grounded and not boost and fuel<30:
		fuel = minf(30,fuel+dt*6.2)
	v = v.limit_length(MAX_SPEED)
	if grounded: travel += v.dot(face())*dt
	p += v*dt
	_surface(dt,width,depth,ceiling)

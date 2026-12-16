extends RefCounted
# Compact setup snapshot. Only bounded integers cross the config/tape boundary.
const Catalog := preload("res://arcade/shore_catalog.gd")
enum {CAR,DRIVE,CAMERA,COLOR,ACCENT,RIM,PET,FUR,POWER,GEARS,BRAKES,STEER,RESPONSE,TRACTION,AERO,AIR}
const INITIAL := [3,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0]
const PALETTE := ["","32e6c6","ff6954","ffd859","62bcff","bb81fd","ff74ad","fff2db","536991","292839","80e277","d38958","38b6af","ef3349","ffe3ae","93a6c1"]
const LIMITS := [29,1,1,15,15,15,11,15,5,5,5,5,5,5,5,5]
var values: Array
var spec: Array
var acceleration: float
var cruise: float
var brake: float
var grip: float
var agility: float
var response: float
var low: float
var high: float
var downforce: float

static func valid(data: Variant) -> bool:
	if not data is Array or data.size()!=INITIAL.size(): return false
	for i in INITIAL.size():
		if not data[i] is int or data[i]>(LIMITS[i]) or data[i]<(-5 if i>=POWER else 0): return false
	return true

func _init(data: Array = INITIAL) -> void:
	values = (data if valid(data) else INITIAL).duplicate()
	spec = Catalog.CARS[values[CAR]]
	# Compress the road speed range into the stadium's 48.3 m/s safety cap.
	# Keep the lighter karts responsive without giving them a 3x launch.
	acceleration = clampf(float(spec[Catalog.ENGINE])/maxf(0.68*spec[Catalog.MASS]+320,600),13,40)*factor(POWER)
	cruise = clampf((17+0.29*spec[Catalog.LIMIT])*factor(GEARS),15,46)
	brake = clampf(float(spec[Catalog.BRAKE])/maxf(730,spec[Catalog.MASS]),14,32)*factor(BRAKES)*1.6
	grip = float(spec[Catalog.GRIP])*factor(TRACTION)
	agility = clampf(1.0+(1000-spec[Catalog.MASS])*0.00027,0.8,1.22)*factor(AIR)
	low = deg_to_rad(spec[Catalog.LOCK])*factor(STEER)
	high = deg_to_rad(spec[Catalog.FAST])*factor(STEER)
	response = float(spec[Catalog.RESPONSE])*factor(RESPONSE)
	downforce = float(spec[Catalog.LOAD])*factor(AERO)

func color(which: int,base: Color) -> Color:
	var i: int = values[which]
	return Color(PALETTE[i]) if i else base

func factor(which: int) -> float:
	return 1.0+0.05*values[which]

func key_suffix() -> String:
	# Presentation-only edits never invalidate a lap time.
	if not values[DRIVE]: return ""
	return "-sd%d-"%values[CAR]+"".join(values.slice(POWER).map(func(v: int) -> String: return "%02d"%(v+5)))

func angle(speed: float) -> float:
	return lerpf(low,high,clampf(absf(speed)/31.0,0,1))

func drive(c: RefCounted,dt: float) -> void:
	var along: float = c.v.dot(c.face())
	var speed := absf(along)
	c.sliding = c.slide and speed>1.5
	c.drift = move_toward(c.drift,float(c.sliding),7.5*dt)
	var target := signf(c.stick.x)*pow(absf(c.stick.x),1.24)
	c.rack = move_toward(c.rack,target,dt*(13.0 if absf(target)>absf(c.rack) else 17.5))
	c.steer = lerpf(c.steer,c.rack,1.0-exp(-dt*response*2.15))
	var angle_now: float = angle(speed)*c.steer
	var turn := -clampf(along,-28,28)*tan(angle_now)/maxf(2.26,c.half.z*1.17)
	turn = clampf(turn,-2.45,2.45)*(1.0+c.drift*0.52)
	c.frame = c.frame.rotated(c.frame.y,turn*dt).orthonormalized()
	c.spin = Vector3(0,turn,0)
	var front: Vector3 = c.face()
	var side: float = c.v.dot(c.frame.x)
	var load := 1.0+downforce*minf(1,speed*speed/1600)*0.065
	var strength := grip*load*lerpf(13.0,1.02,c.drift)
	var limit := grip*load*lerpf(49,6,c.drift)*dt
	c.v -= c.frame.x*clampf(side*(1.0-exp(-dt*strength)),-limit,limit)
	var pedal: float = 1.0 if c.boosting else c.gas
	if absf(pedal)<0.012 or along*pedal<0:
		var decel := brake*absf(pedal) if along*pedal<0 else lerpf(3.9,brake*0.68,c.drift)
		c.v -= front*signf(along)*minf(speed,decel*dt)
	else:
		var cap := cruise*(0.43 if pedal<0 else 1.0)
		var force := acceleration*absf(pedal)*lerpf(1,0.56,clampf(speed/cap,0,1))
		c.v += front*signf(pedal)*clampf(cap-speed,0,force*dt)
		if speed>cap and not c.boosting:
			c.v -= front*signf(along)*minf(speed-cap,4.2*dt)
	c.v += (Vector3.DOWN*c.GRAVITY+c.wheels.force).slide(c.frame.y)*dt

func fly(c: RefCounted,dt: float) -> void:
	c.air += dt
	c.sliding = false
	if c.hold>0 and c.jump:
		c.v += c.frame.y*12.0*minf(dt,c.hold)
		c.hold = maxf(0,c.hold-dt)
	else: c.hold = 0
	var input := Vector3(c.stick.y,-c.stick.x,-c.roll)
	if c.slide:
		if not c.slide_lock and is_zero_approx(c.roll): input.z = -c.stick.x
		input.y = 0
	# Angular inertia allows a player to catch or cancel the dodge by hand.
	c.flip = maxf(0,c.flip-dt)
	var drag := 0.88 if input.length_squared()>0.01 else 1.6
	c.spin = (c.spin*exp(-drag*dt)+input.limit_length(1)*11.0*agility*dt).limit_length(6.5)
	if c.spin.length_squared()>0.000001:
		c.frame = (c.frame*Basis(c.spin.normalized(),c.spin.length()*dt)).orthonormalized()
	c.v += (Vector3.DOWN*c.GRAVITY+c.face()*c.gas*1.4)*dt

func launch(c: RefCounted) -> void:
	if c.grounded or c.grace>0:
		# Use the local normal on sidewalls to launch back into the field.
		var up: Vector3 = c.frame.y
		var lift := (0.83*Vector3.UP+0.17*up).normalized() if up.y>0.65 else up
		c.v += lift*6.2
		c.detach = 0.075
		c.grounded = false
		c.grace = 0
		c.hold = 0.19
		c.dodge = 1
		c.air = 0
		c.spin = Vector3.ZERO
	elif c.dodge>0:
		c.hold = 0
		c.dodge = 0
		c.v.y += 3.6
		if c.dodge_input.length_squared()>=0.13 or absf(c.roll)>0.2:
			var dir: Vector2 = c.dodge_input.normalized()
			if dir.is_zero_approx(): dir.x = signf(c.roll)
			c.v += c.frame*Vector3(dir.x,0,dir.y)*4.6
			c.spin = (c.spin+Vector3(dir.y,0,-dir.x)*6.25*agility).limit_length(6.5)
			c.flip = 0.34
			c.kick = 0.42
	else: return
	c.buffer = 0
	c.pressed = true

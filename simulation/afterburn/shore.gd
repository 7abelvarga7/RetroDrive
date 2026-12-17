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
	# Preserve the road loan and Grand Prix conversions. The stadium uses
	# the raw engine, gearing and mass below, with the arena speed cap.
	acceleration = clampf(float(spec[Catalog.ENGINE])/maxf(0.68*spec[Catalog.MASS]+320,600),13,40)*factor(POWER)
	cruise = clampf((17+0.29*spec[Catalog.LIMIT])*factor(GEARS),15,46)
	brake = clampf(float(spec[Catalog.BRAKE])/maxf(730,spec[Catalog.MASS]),14,32)*factor(BRAKES)*1.6
	grip = float(spec[Catalog.GRIP])*factor(TRACTION)
	agility = (0.73 if spec[Catalog.ID]=="muscle" else 1.0)*factor(AIR)
	low = deg_to_rad(spec[Catalog.LOCK])*factor(STEER)
	high = deg_to_rad(spec[Catalog.FAST])*factor(STEER)
	response = float(spec[Catalog.RESPONSE])*factor(RESPONSE)
	downforce = float(spec[Catalog.LOAD])*factor(AERO)

func color(which: int,base: Color) -> Color:
	var i: int = values[which]
	return Color(PALETTE[i]) if i else base

func factor(which: int) -> float:
	return 1.0+0.05*values[which]

func key_suffix(arena := true) -> String:
	# Presentation-only edits never invalidate a lap time.
	if not values[DRIVE]: return ""
	return ("-sd2-%d-" if arena else "-sd%d-")%values[CAR]+"".join(values.slice(POWER).map(func(v: int) -> String: return "%02d"%(v+5)))

# WorldCraft uses a positive left steering input. LEONIDA stores right
# positive and converts when applying yaw, roll and directional impulses.
const GRAVITY := 9.8
const SIDE_TIME := {"sprint":0.095,"rally":0.14,"drifter":0.15}

func angle(speed: float) -> float:
	var reverse := speed< -0.5
	var assist := 24.0 if spec[Catalog.ID]=="muscle" else 32.0
	var slow := deg_to_rad(25)*factor(STEER) if reverse else low
	var fast := deg_to_rad(7)*factor(STEER) if spec[Catalog.ID]=="muscle" else high
	return lerpf(slow,fast,minf(1,absf(speed)/(9.0 if reverse else assist)))

func steering(c: RefCounted,dt: float) -> void:
	var target := signf(c.stick.x)*pow(absf(c.stick.x),1.24)
	c.rack = move_toward(c.rack,target,dt*(17.5 if absf(target)<0.04 else 13.0))
	var lock := angle(c.v.dot(c.face()))
	var centre := 2.2 if spec[Catalog.ID]=="drifter" else 1.5
	c.steer_angle = move_toward(c.steer_angle,c.rack*lock,response*dt*(centre if absf(c.rack)<0.05 else 1.0))
	c.steer = clampf(c.steer_angle/lock,-1,1)
	c.v *= maxf(0,1.0-dt*(0.02+0.5*c.v.length()/spec[Catalog.MASS]))

func drive(c: RefCounted,dt: float) -> void:
	var along: float = c.v.dot(c.face())
	var speed := absf(along)
	c.sliding = c.slide and speed>2.5
	c.drift = move_toward(c.drift,float(c.sliding),7.5*dt)
	var turn := -along*tan(c.steer_angle)/maxf(2.26,c.half.z*1.17)
	turn = clampf(turn,-2.45,2.45)*(1.0+c.drift*0.52)
	c.frame = c.frame.rotated(c.frame.y,turn*dt).orthonormalized()
	c.spin = Vector3(0,turn,0)
	var front: Vector3 = c.face()
	var side: float = c.v.dot(c.frame.x)
	var load := GRAVITY+downforce*speed*speed/float(spec[Catalog.MASS])
	var rear := 0.12 if spec[Catalog.ID]=="drifter" else 0.22
	var lateral := -side*lerpf(1,rear,c.drift)/float(SIDE_TIME.get(spec[Catalog.ID],0.12))
	var pedal: float = c.gas
	var braking: bool = (c.slide and absf(pedal)<0.05) or along*pedal< -0.5
	var longitudinal := -along*0.22
	if braking:
		longitudinal -= signf(along)*float(spec[Catalog.BRAKE])*factor(BRAKES)/spec[Catalog.MASS]
		longitudinal = clampf(longitudinal,-speed/dt,speed/dt)
	else:
		var cap := (9.0 if pedal<0 else float(spec[Catalog.LIMIT]))*factor(GEARS)
		var engine: float = float(spec[Catalog.ENGINE])*factor(POWER)/spec[Catalog.MASS]
		longitudinal += engine*pedal*(0.55 if pedal<0 else 1.0)*clampf((cap-speed)/4,0,1)
	# Combined tyre force on the contact plane, including banked walls.
	var force := Vector2(lateral,longitudinal).limit_length(grip*load)
	c.v += (c.frame.x*force.x+front*force.y)*dt
	c.v += (Vector3.DOWN*GRAVITY+c.wheels.force).slide(c.frame.y)*dt

func fly(c: RefCounted,dt: float) -> void:
	c.air += dt
	c.sliding = false
	if c.hold>0 and c.jump:
		c.v += Vector3.UP*12.0*minf(dt,c.hold)
		c.hold = maxf(0,c.hold-dt)
	else: c.hold = 0
	var input := Vector3(c.stick.y,-c.rack,-c.roll)
	if c.slide:
		input.z = clampf(c.rack-c.roll,-1,1)
		input.y = 0
	c.flip = maxf(0,c.flip-dt)
	var drag := 1.6 if absf(input.x)+absf(input.y)+absf(input.z)<0.18 else 0.88
	c.spin = (c.spin*exp(-(drag+0.8)*dt)+input*11.0*agility*dt).limit_length(6.5)
	if c.spin.length_squared()>0.000001:
		c.frame = (c.frame*Basis(c.spin.normalized(),c.spin.length()*dt)).orthonormalized()
	c.v += Vector3.DOWN*GRAVITY*dt

func launch(c: RefCounted) -> void:
	var up: Vector3 = c.frame.y
	var lift := (0.83*Vector3.UP+0.17*up).normalized()
	if c.grounded or c.grace>0:
		# Wall jumps need a normal impulse to clear the arena's curve.
		c.v += (lift if up.y>0.65 else up)*6.2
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
		c.v += lift*3.6
		var dir := Vector2(-c.rack,c.dodge_input.y)
		if dir.length_squared()>c.threshold*c.threshold or absf(c.roll)>0.2:
			var thrust := dir.limit_length(1)
			c.v += c.frame*Vector3(thrust.x,0,thrust.y)*4.6
			c.spin = (c.spin+Vector3(dir.y,0,-dir.x-c.roll)*2.35*agility).limit_length(6.5)
			c.flip = 0.30
			c.kick = 0.42
	else: return
	c.buffer = 0
	c.pressed = true

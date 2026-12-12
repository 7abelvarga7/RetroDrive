extends MeshInstance3D
const Fleet := preload("res://art/fleet.gd")

signal fragment(car: MeshInstance3D, index: int)
signal burst(car: MeshInstance3D)
signal puff(at: Vector3, color: Color, size: float)
var kind: String
var tint: int
var fleet: Fleet
var pos: Vector2
var velocity := Vector2.ZERO
var heading := 0.0
var health := 100.0
var lost := 0
var fuse := -1.0
var wreck := false
var altitude := 0.0
var speed_limit: float
var radius: float
var half_axis: float
var spring := 0.0
var bounce := 0.0
var tilt := 0.0
var skid_sound := 0.0
var pitch := 0.0
var slide := 0.0
var exhaust := 0.0
var pilot := ""
var path := PackedVector2Array()
var cursor := 0
var cooldown := 0.0
var stuck := 0.0

func setup(bank: Fleet, model: String, at: Vector2, angle: float, paint: int) -> void:
	fleet = bank
	kind = model
	pos = at
	heading = angle
	tint = paint
	var spec: Array = Fleet.SPECS[kind]
	radius = spec[0]*0.49
	half_axis = spec[1]*0.5-radius
	speed_limit = spec[3]
	mesh = fleet.model(kind,tint)
	sync()

func forward() -> Vector2:
	return Vector2(sin(heading),cos(heading))

func drive(dt: float, pedal: float, steer: float, drift: bool, lift := 0.0) -> void:
	if wreck or fuse >= 0:
		return
	skid_sound = maxf(0,skid_sound-dt)
	var nose := forward()
	var speed := nose.dot(velocity)
	var plane := kind == "seaplane"
	var heavy := kind in ["tow","garbage","swat","ambulance"]
	var grip := 2.15 if drift else (3.5 if plane else 13.5)
	var previous_speed := speed
	var turn := (1.23 if plane else 2.32) * (1.35 if drift else 1.0)
	turn *= clampf(absf(speed)/4.0,0,1) * (1.0-0.28*absf(speed)/speed_limit)
	heading -= steer*turn*signf(speed)*dt
	var accel := 17.0 if speed*pedal < 0 else 9.8
	if speed*pedal >= 0:
		accel *= 0.84 if heavy else (1.48 if kind == "supercar" else 1.19)
	var sideways := velocity - nose*speed
	if drift:
		speed = move_toward(speed,0,dt*10)
	elif pedal != 0:
		speed = move_toward(speed,speed_limit*pedal*(0.4 if pedal < 0 else 1.0),accel*dt)
	else:
		speed = move_toward(speed,0,dt*3.0)
	velocity = (nose*speed + sideways).lerp(forward()*speed,1-exp(-grip*dt))
	tilt = lerpf(tilt,steer*turn*(0.095 if plane else 0.055),1-exp(-dt*9))
	pitch = lerpf(pitch,clampf((previous_speed-speed)*0.25,-0.055,0.073),1-exp(-dt*7))
	if plane:
		var goal := altitude + lift*9*dt if speed > 7 else 0.0
		altitude = move_toward(altitude,clampf(goal,0,13),dt*8)
	elif drift and absf(speed) > 5:
		slide -= dt
		if slide <= 0:
			slide = 0.065
			puff.emit(position-transform.basis.z*half_axis+Vector3.UP*0.25,Color("ded5c6"),0.32)

func damage(amount: float) -> void:
	if wreck or amount <= 0:
		return
	health = maxf(0,health-amount)
	bounce = minf(3.4,amount*0.11)
	if kind != "seaplane":
		while lost < 4 and health <= 80-lost*20:
			fragment.emit(self,lost)
			lost += 1
			mesh = fleet.model(kind,tint,lost)
	if health <= 0 and fuse < 0:
		fuse = 2.0

func tick(dt: float) -> void:
	cooldown = maxf(0,cooldown-dt)
	if wreck:
		return
	if pilot.is_empty():
		tilt = move_toward(tilt,0,dt)
		pitch = move_toward(pitch,0,dt)
	if pilot.is_empty() or fuse >= 0:
		velocity = velocity.move_toward(Vector2.ZERO,dt*7)
	pos += velocity*dt
	bounce -= (spring*90+bounce*9)*dt
	spring += bounce*dt
	if health <= 48:
		exhaust -= dt
		if exhaust <= 0:
			exhaust = 0.09
			var source := position+Vector3.UP+transform.basis.z*half_axis
			puff.emit(source,Color("453f59"),0.48)
			if health <= 16:
				puff.emit(source,Color("ff6b21"),0.72)
	if fuse >= 0:
		fuse -= dt
		if fuse <= 0:
			wreck = true
			velocity = Vector2.ZERO
			pilot = ""
			burst.emit(self)
			var matte := StandardMaterial3D.new()
			matte.albedo_color = Color("342942")
			material_override = matte

func sync() -> void:
	position = Vector3(pos.x,0.08+altitude+spring,pos.y)
	rotation = Vector3(spring*0.45+pitch,heading,tilt)

func sleeping() -> bool:
	return wreck or (pilot.is_empty() and velocity == Vector2.ZERO and tilt == 0 and pitch == 0 and health > 48 and cooldown <= 0.0 and absf(bounce)+absf(spring) < 0.001)

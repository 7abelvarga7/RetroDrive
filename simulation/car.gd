extends MeshInstance3D
const Terrain := preload("res://world/terrain.gd")
const Fleet := preload("res://art/fleet.gd")

signal fragment(car: MeshInstance3D, index: int)
signal burst(car: MeshInstance3D)
signal puff(at: Vector3, color: Color, size: float)
var category := ""
var mods := {}
var trunk := {}
var disabled := 0.0
var flat := false
var door_open := false
var flying := false
var driver: Sprite3D
var rotor: MeshInstance3D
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
const Dynamics := preload("res://racing/dynamics.gd")
var dynamics: Dynamics
var circuit := false
var shore_setup: RefCounted
var steering_input := 0.0
var slide_weight := 0.0
# Multipliers are independent of the existing save-game parts inventory.
var tune := {}
var trim: MeshInstance3D
var finish := -1

var wheel_paint: ShaderMaterial
var travel := 0.0
var lock_angle := 0.0
var last_heading := 0.0

func finish_id() -> int:
	return tint if finish<0 else finish
var protected_ride := false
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
var upper_deck := false
var pilot := ""
var path := PackedVector2Array()
var cursor := 0
var cooldown := 0.0
var stuck := 0.0
var blocked_time := 0.0
var bypass := PackedVector2Array()
var passing_id := 0
var pass_side := 0.0
var next_gap_check := 0.0
var laden := 1.0
var slip_factor := 1.0
var brakes := false
var dwell := 0.0
var stop_index := 0
var stop_list := PackedVector2Array()
var collider: AnimatableBody3D

func setup(bank: Fleet, model: String, at: Vector2, angle: float, paint: int) -> void:
	if driver:
		driver.free()
		driver = null
	tune.clear()
	shore_setup = null
	steering_input = 0
	slide_weight = 0
	dynamics = null
	circuit = false
	finish = -1
	if trim:
		trim.free()
		trim = null
	if wheel_paint:
		set_surface_override_material(0,null)
		wheel_paint = null
	travel = 0
	lock_angle = 0
	last_heading = angle
	fleet = bank
	kind = model
	category = Fleet.registry[kind].type
	laden = float(Fleet.registry[kind].get("mass",1.0))
	slip_factor = float(Fleet.registry[kind].get("drift",1.0))
	blocked_time = 0
	bypass.clear()
	passing_id = 0
	pass_side = 0.0
	next_gap_check = 0.0
	brakes = false
	dwell = 0.0
	stop_index = 0
	stop_list.clear()
	flying = category in ["plane","heli"]
	flat = false
	disabled = 0
	door_open = false
	if category == "heli" and not rotor and DisplayServer.get_name()!="headless":
		var blades := preload("res://art/geometry.gd").new()
		for i in 2:
			blades.box(Vector3.ZERO,Vector3(10,0.1,0.27),Fleet.INK,Basis(Vector3.UP,i*PI/2))
		rotor = MeshInstance3D.new()
		rotor.mesh = blades.build(bank.material)
		rotor.position.y = 3.14
		add_child(rotor)
	pos = at
	heading = angle
	upper_deck = Terrain.flyover(at)>0 and absf(cos(angle))>0.66
	tint = paint
	var spec: Array = Fleet.SPECS[kind]
	radius = spec[0]*0.49
	half_axis = spec[1]*0.5-radius
	speed_limit = spec[3]
	if collider:
		collider.free()
		collider = null
	if Fleet.registry[kind].has("model") or kind=="metro":
		collider = AnimatableBody3D.new()
		collider.sync_to_physics = false
		var shape := CollisionShape3D.new()
		var body := BoxShape3D.new()
		body.size = Vector3(spec[0]*0.97,spec[2],spec[1]*0.99)
		shape.shape = body
		shape.position.y = spec[2]*0.5
		collider.add_child(shape)
		add_child(collider)
	mesh = fleet.model(kind,tint)
	sync()

func forward() -> Vector2:
	return Vector2(sin(heading),cos(heading))

func drive(dt: float, pedal: float, steer: float, drift: bool, lift := 0.0, boost := false, bonus := 0.0) -> void:
	if wreck or fuse >= 0:
		return
	skid_sound = maxf(0,skid_sound-dt)
	if dynamics:
		dynamics.drive(self,dt,pedal,steer,drift)
		return
	var nose := forward()
	var speed := nose.dot(velocity)
	var plane := flying
	var road_input := pilot=="player" and not plane and category!="boat"
	if not road_input: pedal *= 1.0+bonus
	var heavy := laden>1.25 or kind in ["tow","garbage","swat","ambulance"]
	brakes = drift or (speed*pedal< -0.3)
	var grip := 2.15/slip_factor if drift else (3.5 if plane else 13.5)
	if mods.has("DRIFT TIRES"): grip *= 0.72
	if category=="boat": grip = 3.6
	if circuit: grip *= 1.28
	grip *= float(tune.get("grip",1.0))
	if road_input:
		# Low-speed precision and smooth return to centre, even on digital keys.
		var shaped := signf(steer)*pow(absf(steer),1.24)
		steering_input = move_toward(steering_input,shaped,dt*(13.0 if absf(shaped)>absf(steering_input) else 17.5))
		steer = steering_input
		slide_weight = move_toward(slide_weight,float(drift),7.5*dt)
		grip = lerpf(13.5,2.15/slip_factor,slide_weight)*float(tune.get("grip",1.0))
		if mods.has("DRIFT TIRES"): grip *= 0.72
		if circuit: grip *= 1.28
		if shore_setup and shore_setup.values[1]: grip *= 1.0+shore_setup.downforce*0.05*minf(1,speed*speed/1600)
	var previous_speed := speed
	var turn := (1.23 if plane else 2.32) * (1.35 if drift else 1.0)
	turn *= float(Fleet.registry[kind].steer)
	turn *= float(tune.get("steer",1.0))
	var gearing := float(tune.get("gears",1.0))*(1.46 if circuit else 1.0)
	turn *= clampf(absf(speed)/4.0,0,1) * (1.0-0.28*absf(speed)/(speed_limit*gearing))
	var response := float(tune.get("response",15.0))
	lock_angle = lerpf(lock_angle,steer*0.46,1.0-exp(-response*dt))
	var rack := lock_angle/0.46 if road_input and not circuit else steer
	heading -= rack*turn*signf(speed)*dt
	var accel := 17.0 if speed*pedal < 0 else 9.8
	if speed*pedal >= 0:
		accel *= 0.84 if heavy else (1.48 if kind == "supercar" else 1.19)
	accel *= float(Fleet.registry[kind].accel)
	if mods.has("TURBO"): accel *= 1.45
	var limit := speed_limit*(1.25 if mods.has("ENGINE") else 1.0)
	if circuit: accel *= 1.30
	accel *= float(tune.get("brakes",1.0)) if brakes else float(tune.get("engine",1.0))
	limit *= gearing
	if mods.has("NITRO") and boost:
		limit *= 1.5
		accel *= 2.3
	if not circuit and not plane and category!="boat" and Terrain.height(pos)>0.1 and Terrain.road_distance(pos)>7.1 and Terrain.Heartland.venue(pos)<0:
		var slope := clampf((Terrain.height(pos+nose)-Terrain.height(pos-nose))*0.5,-1,1)
		var traction := 0.9 if kind in ["offroad","dirtbike","atv","monster","buggy"] else 0.67
		speed -= slope*dt*7.8
		limit *= traction
		grip *= traction
	if flat:
		limit *= 0.45
		heading += dt*speed*0.08
		grip = 1.1
	# Keep longitudinal slope forces out of the lateral slip component.
	var sideways := velocity - nose*previous_speed
	if drift and (not road_input or absf(pedal)<0.05):
		speed = move_toward(speed,0,dt*10)
	elif pedal!=0 and road_input:
		# Triggers meter torque. Feathering the gas at road speed must
		# never brake the car down to a fraction of its top speed.
		var cap := limit*(1.0+bonus)*(0.4 if pedal<0 else 1.0)
		var rate := accel*minf(1,absf(pedal))
		if speed*pedal<0:
			speed = move_toward(speed,0,rate*dt)
		else:
			if absf(speed)>cap: rate = 3.0
			speed = move_toward(speed,signf(pedal)*cap,rate*dt)
	elif pedal != 0:
		speed = move_toward(speed,limit*pedal*(0.4 if pedal < 0 else 1.0),accel*dt)
	else:
		speed = move_toward(speed,0,dt*3.0)
	velocity = (nose*speed + sideways).lerp(forward()*speed,1-exp(-grip*dt))
	tilt = lerpf(tilt,steer*turn*float(tune.get("roll",1.0))*(0.095 if plane else 0.055),1-exp(-dt*9))
	pitch = lerpf(pitch,clampf((previous_speed-speed)*0.25,-0.055,0.073),1-exp(-dt*7))
	if plane:
		var goal := altitude + lift*9*dt if speed > 7 or category=="heli" else 0.0
		altitude = move_toward(altitude,clampf(goal,0,13),dt*8)
	elif drift and absf(speed) > 5:
		slide -= dt
		if slide <= 0:
			slide = 0.065
			puff.emit(position-transform.basis.z*half_axis+Vector3.UP*0.25,Color("ded5c6"),0.32)

func puncture() -> void:
	if flying or category=="boat" or flat: return
	flat = true
	bounce = 2
	heading += 0.14
	puff.emit(position,Fleet.GOLD,0.42)

func extinguish() -> void:
	if not wreck and health<=48:
		fuse = -1
		health = 49

func damage(amount: float) -> void:
	if protected_ride or wreck or amount <= 0:
		return
	health = maxf(0,health-amount*(0.56 if mods.has("ARMOR") else 1.0))
	bounce = minf(3.4,amount*0.11)
	if category in ["car","truck","exotic"]:
		while lost < 4 and health <= 80-lost*20:
			fragment.emit(self,lost)
			lost += 1
			mesh = fleet.model(kind,finish_id(),lost)
	if health <= 0 and fuse < 0:
		fuse = 2.0

func tick(dt: float) -> void:
	if disabled>0:
		disabled -= dt
		velocity = Vector2.ZERO
	cooldown = maxf(0,cooldown-dt)
	if wreck:
		return
	if pilot.is_empty():
		tilt = move_toward(tilt,0,dt)
		pitch = move_toward(pitch,0,dt)
	if pilot.is_empty() or fuse >= 0:
		velocity = velocity.move_toward(Vector2.ZERO,dt*7)
	if rotor: rotor.rotate_y(dt*27)
	if flat and velocity.length()>3:
		slide -= dt
		if slide<=0:
			slide = 0.13
			puff.emit(position+transform.basis.x*radius,Fleet.GOLD,0.26)
	pos += velocity*dt
	bounce -= (spring*90+bounce*9*float(tune.get("damper",1.0)))*dt/laden
	spring += bounce*dt
	if health <= 48:
		exhaust -= dt
		if exhaust <= 0:
			exhaust = 0.09
			var source := position+Vector3.UP+transform.basis.z*half_axis
			puff.emit(source,Color("453f59"),0.48)
			if health <= 16:
				puff.emit(source+Vector3.UP,Color("ffb41e"),0.16)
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

func _surface(at: Vector2) -> float:
	if upper_deck: return Terrain.flyover(Vector2(576,at.y))+0.08
	return Terrain.floor_level(at,true)

func _wheels() -> void:
	if not mesh or not mesh.has_meta("axles") or wreck: return
	var step := pos-Vector2(position.x,position.z)
	var distance := step.dot(forward())
	if absf(distance)<3.0: travel += distance
	if not circuit and pilot!="player" and absf(distance)>0.001:
		var curve := angle_difference(last_heading,heading)/distance
		lock_angle = lerpf(lock_angle,clampf(-curve*(radius+half_axis)*1.21,-0.48,0.48),0.28)
	last_heading = heading
	if not wheel_paint:
		if not dynamics and absf(travel)<0.001 and absf(lock_angle)<0.001: return
		wheel_paint = mesh.surface_get_material(0).duplicate()
		wheel_paint.set_shader_parameter("rolling",true)
		set_surface_override_material(0,wheel_paint)
	if dynamics:
		wheel_paint.set_shader_parameter("suspension",true)
		wheel_paint.set_shader_parameter("spin_angles",dynamics.rotation)
		wheel_paint.set_shader_parameter("compression",dynamics.suspension)
		wheel_paint.set_shader_parameter("locks",dynamics.locks)
		wheel_paint.set_shader_parameter("braking",brakes)
	wheel_paint.set_shader_parameter("travel_steer",Vector2(travel,lock_angle))
	wheel_paint.set_shader_parameter("night",fleet.material.get_shader_parameter("night"))

func sync() -> void:
	_wheels()
	if dynamics:
		upper_deck = false
		position = Vector3(pos.x,dynamics.ride,pos.y)
		rotation = Vector3(dynamics.pitch,heading,dynamics.roll)
		return
	if circuit:
		upper_deck = false
		position = Vector3(pos.x,0.095+spring,pos.y)
		rotation = Vector3(spring*0.45+pitch,heading,tilt)
		return
	# Choose the flyover at its ramps. Steering or spinning on the span must
	# never switch level with the east-west traffic passing underneath.
	var ramp := Terrain.flyover(pos)
	if ramp<=0 or flying or category=="boat": upper_deck = false
	elif ramp<0.6 and absf(forward().y)>0.55: upper_deck = true
	var level := 0.08 if category=="boat" else _surface(pos)
	var slope := Vector2.ZERO
	if (level>0.13 or upper_deck) and altitude<0.3:
		var reach := clampf((half_axis+radius)*0.62,0.56,2.9)
		var along := forward()*reach
		var side := forward().orthogonal()*radius*0.8
		var front := _surface(pos+along)
		var rear := _surface(pos-along)
		slope.x = clampf(atan((rear-front)/(2*reach)),-0.39,0.39)
		slope.y = clampf(atan((_surface(pos+side)-_surface(pos-side))/(1.6*radius)),-0.23,0.23)
		level = maxf(level,minf(level+0.21,(rear+front)*0.5))
	position = Vector3(pos.x,level+altitude+spring,pos.y)
	rotation = Vector3(spring*0.45+pitch+slope.x,heading,tilt+slope.y)

func sleeping() -> bool:
	return wreck or (disabled<=0 and pilot.is_empty() and velocity == Vector2.ZERO and tilt == 0 and pitch == 0 and health > 48 and cooldown <= 0.0 and absf(bounce)+absf(spring) < 0.001)

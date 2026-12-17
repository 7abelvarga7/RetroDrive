extends RefCounted
# Local -Z is the nose. Positions are hull centres, not the mesh pivot.
# All movement, including the opponent, runs in two 120 Hz steps per frame.
const Profile := preload("res://simulation/afterburn/profile.gd")
const Surface := preload("res://simulation/afterburn/surface.gd")
const Wheels := preload("res://simulation/afterburn/wheels.gd")
const NAMES := ["MANTA","TALON","PICKUP"]
const HALF := [Vector3(0.89,0.414,1.239),Vector3(1.04,0.59,2.27),Vector3(1.08,0.83,2.36)]
const CURVE := Surface.R
const MAX_SPEED := Profile.MAX_SPEED
const GRAVITY := Profile.G
const FLIP_TIME := 0.62
const Shore := preload("res://simulation/afterburn/shore.gd")
var setup: Shore
var shore: Shore
var rack := 0.0
var steer_angle := 0.0
var world: Surface
var wheels := Wheels.new()
var prev := Vector3.ZERO
var previous_frame := Basis.IDENTITY
var offset := Vector3.ZERO
var inverse_inertia := Vector3.ZERO
var detach := 0.0
var hold_ticks := 0
var release_charge := false
var dodge_input := Vector2.ZERO
var threshold := 0.70
var drift := 0.0
var slide_lock := false
var impact := 0.0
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
	offset = Vector3(0,0.042,-0.052) if body==0 else Vector3.ZERO
	inverse_inertia = Profile.inertia_inv(half)
	wheels.configure(body)

func install(snapshot: Array) -> void:
	setup = Shore.new(snapshot)
	shore = setup if setup.values[Shore.DRIVE] else null
	threshold = sqrt(0.13) if shore else 0.70

func spawn(at: Vector3,heading := 0.0) -> void:
	p = at
	p.y = half.y
	v = Vector3.ZERO
	frame = Basis(Vector3.UP,heading)
	spin = Vector3.ZERO
	prev = p
	previous_frame = frame
	grounded = true
	wheels = Wheels.new()
	wheels.configure(body)
	wheels.mask = 15
	travel = 0
	drift = 0
	detach = 0
	release_charge = false
	hold_ticks = 0
	impact = 0
	air = 0
	grace = 0.08
	buffer = 0
	hold = 0
	dodge = 0
	flip = 0
	upside = 0
	kick = 0
	steer = 0
	rack = 0
	steer_angle = 0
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

func jump_tap(direction := Vector2.INF) -> void:
	dodge_input = stick if direction==Vector2.INF else direction
	buffer = 0.115 if shore else Profile.STEP

func box_center() -> Vector3:
	return p+frame*offset

func snap_pose() -> void:
	prev = p
	previous_frame = frame

func launch(speed: float) -> void:
	v.y = speed
	grounded = false
	detach = 0.06
	release_charge = true
	dodge = 1.25
	air = 0
	grace = 0
	hold = 0
	pad_lock = 0.55

func _jump() -> void:
	buffer = 0
	if grounded or (grace>0 and not release_charge):
		v += frame.y*Profile.JUMP
		grounded = false
		detach = 0.065
		grace = 0
		air = 0
		hold_ticks = 24
		hold = 0.20
		release_charge = false
		dodge = 1.25
	elif dodge>0:
		hold_ticks = 0
		hold = 0
		release_charge = false
		dodge = 0
		spin = Vector3.ZERO
		if dodge_input.length()<threshold:
			v += frame.y*Profile.JUMP
		else:
			var dir := dodge_input.normalized()
			var thrust := frame*Vector3(dir.x,0,dir.y)
			axis = Vector3(dir.y,0,-dir.x)
			flip = FLIP_TIME
			kick = 0.42
			var speed := absf(v.dot(face()))/MAX_SPEED
			var factor := lerpf(1.0,1.0+speed*0.68,dir.x*dir.x)
			if dir.y>0: factor += dir.y*speed*0.34
			v += thrust*5.0*Profile.S*factor
			if v.y<0: v.y *= 0.28
	else: return
	pressed = true

func _road(dt: float) -> void:
	var along := v.dot(face())
	var speed := absf(along)
	sliding = slide and speed>2
	drift = move_toward(drift,float(sliding),dt*(9 if sliding else 4))
	var turn := -steer*along*Profile.curvature(speed)*(1.0+drift*0.6)
	if body==2: turn *= 0.91
	frame = frame.rotated(frame.y,turn*dt).orthonormalized()
	spin = Vector3(0,turn,0)
	# Aggregate wheel loads act at their own lever arms. Surface constraint
	# absorbs normal support while asymmetry changes angular momentum.
	var angular := (frame.transposed()*wheels.torque)*Profile.MASS*inverse_inertia
	spin += angular.limit_length(22)*dt
	var front := face()
	var lateral := v.dot(frame.x)
	var max_grip := lerpf(105,13,drift)
	var grip := clampf(lateral*(1.0-exp(-dt*lerpf(34,1.5,drift))),-max_grip*dt,max_grip*dt)
	v -= frame.x*grip
	var pedal := 1.0 if boosting else gas
	if absf(pedal)<0.01:
		v -= front*clampf(along,-Profile.COAST*dt,Profile.COAST*dt)
	elif pedal*along<0:
		v -= front*signf(along)*minf(speed,Profile.BRAKE*dt)
	else:
		var ratio := 1.07 if body==1 else 1.0
		var amount := absf(pedal)*Profile.drive(speed/ratio)*dt
		v += front*signf(pedal)*clampf(Profile.CRUISE*ratio-speed,0,amount)
	v += (Vector3.DOWN*GRAVITY+wheels.force).slide(frame.y)*dt
	if wheels.mask!=15 and spin.length_squared()>0.0001:
		var tilt := Vector3(spin.x,0,spin.z)
		if tilt.length_squared()>0.00001: frame = (frame*Basis(tilt.normalized(),tilt.length()*dt)).orthonormalized()

func _aerial(dt: float) -> void:
	air += dt
	sliding = false
	if hold_ticks>0:
		if jump or hold_ticks>21:
			v += frame.y*Profile.HOLD*dt
			if hold_ticks>21: v -= frame.y*Profile.STICK*dt
			hold_ticks -= 1
		else: hold_ticks = 0
		hold = hold_ticks*Profile.STEP
	var input := Vector3(stick.y,-stick.x,-roll)
	if slide:
		if not slide_lock and is_zero_approx(roll): input.z = -stick.x
		input.y = 0
	if flip>0:
		# Cancel only the pitch component. Independent roll remains available.
		if axis.x*stick.y< -0.5 and flip<FLIP_TIME-0.085:
			axis.x = 0
			spin.x = 0
			if absf(axis.z)<0.05: flip = 0
		if flip>0:
			var step := minf(dt,flip)
			var angle := TAU*step/FLIP_TIME
			frame = frame*Basis(axis.normalized(),angle*axis.length())
			flip -= step
			input.x = 0
			input.y = 0
	var damping := Profile.DAMP*Vector3(1-absf(input.x),1-absf(input.y),1)
	spin = (spin+(Profile.TORQUE*input-damping*spin)*dt).limit_length(Profile.MAX_SPIN)
	if spin.length_squared()>0.000001: frame = frame*Basis(spin.normalized(),spin.length()*dt)
	frame = frame.orthonormalized()
	var throttle := 1.0 if boosting else gas
	v += (Vector3.DOWN*GRAVITY+face()*throttle*Profile.AIR*(0.5 if throttle<0 else 1.0))*dt

func extent(n: Vector3) -> float:
	return (frame.transposed()*n).abs().dot(half)

func _surface(dt: float,width: float,depth: float,ceiling: float) -> void:
	var surface := Surface.sample(p,width,ceiling)
	var n := Vector3(surface.x,surface.y,0)
	var incoming := v.dot(n)
	var was := grounded
	var alignment := frame.y.dot(n)
	var gap := surface.w-(half.y if was else extent(n))
	var support := wheels.mask!=0 and (wheels.mask & (wheels.mask-1))!=0
	# Lose adhesion progressively as the surface turns overhead.
	if -n.y*GRAVITY>minf(GRAVITY,0.262*v.length_squared())+0.0001: support = false
	# At walking speed a vertical wall cannot supply tyre load. Release it
	# even with the brake held so gravity can take us down to the bank.
	if absf(n.y)<0.18 and v.slide(n).length_squared()<9: support = false
	var allowed := detach<=0 and alignment>0.61 and support
	grounded = false
	if gap<=0.06 and incoming<=0.42 and allowed:
		if flip>FLIP_TIME-0.085 and incoming<0 and alignment>0.82:
			flip = 0
		if flip<=0:
			if not was:
				landed = maxf(0,-incoming)
				if shore and slide: drift = maxf(0.78,drift)
				v = v.slide(n)
				# Carry the landing load into the suspension instead of
				# overwriting the rotation of the wheel mesh.
				wheels.rate = Vector4.ONE*minf(6,landed)
				wheels.compression += Vector4.ONE*minf(0.13,landed*0.009)
			if wheels.support.dot(n)>0.9: n = n.lerp(wheels.support,0.19).normalized()
			var transport := Basis(Quaternion(frame.y,n))
			frame = (transport*frame).orthonormalized()
			if was and alignment>0.93: v = transport*v
			v = v.slide(n)
			p += n*(half.y-surface.w)
			grounded = true
			grace = 0.08 if shore else 0.065
			dodge = 0
			hold = 0
			hold_ticks = 0
			release_charge = false
			air = 0
			spin = Vector3.ZERO
			upside = 0
	if not grounded and gap<0:
		p -= n*gap
		v -= n*minf(0,incoming)*1.17
		impact = maxf(impact,-incoming)
		upside += dt
		# A tilted hull can balance on a bumper beyond the suspension travel.
		# Rotate through the entire unsupported arc, even after the roof is
		# upright. Never right in free flight or glue the car to the ceiling.
		if n.y>0.15 and flip<=0 and detach<=0 and (upside>0.10 or jump):
			var axis_world := frame.y.cross(n)
			var angle := frame.y.angle_to(n)
			if axis_world.length_squared()<0.000001: axis_world = frame.z
			var settle := 1.0-exp(-14.0*dt)
			frame = frame.rotated(axis_world.normalized(),angle*settle).orthonormalized()
			spin.x *= 1.0-settle
			spin.z *= 1.0-settle
			p += n*(extent(n)-surface.w+gap)
	elif not grounded and gap>0.025:
		upside = 0
	if was and not grounded:
		dodge = 1.25
		release_charge = true
	var end := depth-extent(Vector3.BACK)
	if absf(p.z)>end:
		p.z = signf(p.z)*end
		if v.z*p.z>0:
			impact = maxf(impact,absf(v.z))
			v.z *= -0.28

func step(dt: float,width: float,depth: float,ceiling: float,unlimited := false) -> void:
	snap_pose()
	pressed = false
	reset_touch = false
	impact = 0
	landed = 0
	if shore: shore.steering(self,dt)
	else: steer = stick.x
	detach = maxf(0,detach-dt)
	grace = maxf(0,grace-dt)
	kick = maxf(0,kick-dt)
	pad_lock = maxf(0,pad_lock-dt)
	wheels.probe(self,width,ceiling,dt)
	if buffer>0:
		if shore:
			shore.launch(self)
			buffer = maxf(0,buffer-dt)
		else: _jump()
	if not shore and hold_ticks<=0 and not release_charge and not pressed:
		dodge = maxf(0,dodge-dt)
		if dodge<0.00001: dodge = 0
	boosting = boost and (unlimited or fuel>0)
	if grounded:
		if shore: shore.drive(self,dt)
		else: _road(dt)
		travel += v.dot(face())*dt
	elif shore: shore.fly(self,dt)
	else: _aerial(dt)
	if boosting:
		var force := Profile.BOOST if grounded else Profile.THRUST
		v += face()*dt*(55.0 if shore else force)
		if not unlimited: fuel = maxf(0,fuel-(33.0 if shore else 33.3)*dt)
	elif shore and grounded:
		fuel = minf(100,fuel+2*dt)
	v = v.limit_length(MAX_SPEED)
	wheels.integrate(self,dt)
	var move := v*dt
	if world and world.near_fixture(p):
		var fraction := world.sweep(box_center(),move,0,Surface.SOLID,frame,half)
		# Continue to the contact; the analytic cap resolves its normal.
		if fraction<1: move *= minf(1,fraction+0.012)
	p += move
	_surface(dt,width,depth,ceiling)
	v = v.limit_length(MAX_SPEED)

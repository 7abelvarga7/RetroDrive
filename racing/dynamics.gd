extends RefCounted
# SI units, local forward and driver-right. Clockwise yaw decreases Godot Y.
# Wheel order matches the axle shader: front right, front left, rear right, rear left.
const Course := preload("res://racing/courses.gd")
const Book := Course.Book
const G := 9.81
var road: Course
var progress := 0.0
var lane := 0.0
var last_floor := 0.0
var ride := 0.0
var pitch := 0.0
var roll := 0.0
var yaw_rate := 0.0
var lift_rate := 0.0
var last_velocity := Vector2.ZERO
var incline := Vector2.ZERO
var surge := 0.0
var sway := 0.0
var suspension := Vector4.ZERO
var rotation := Vector4.ZERO
var locks := Vector4.ZERO
var heights := Vector4.ZERO
var traction := Vector4.ONE
var radii := Vector4.ONE*0.34
var half_track := 0.78
var axle := 1.4
var cg := 0.53
var front_drive := 0.0
var aero := 0.00062
var rubber := 1.0
var formula := false
var dirt := false
var travel := 0.085
var normal := 1.0
var slip := 0.0
var contact := true
var surface := 0
var grade := 0.0
var crossfall := 0.0
var power := 0.0
var top := 0.0
var max_brake := 0.0
var gear := 1
var shift_time := 0.0
var steer_ratio := 1.0
var grip := 1.0
var damping := 1.0
var wheelbase := 2.8
var load := Vector4.ONE*0.25

func setup(c: Node,track: Course) -> void:
	road = track
	formula = c.kind=="formula" and not c.shore_setup
	dirt = c.kind in ["rally","offroad","pickup","buggy"]
	cg = 0.29 if formula else (0.7 if c.kind in ["pickup","offroad"] else 0.49)
	front_drive = 0.44 if dirt else (0.92 if c.kind=="hatchback" else 0.0)
	aero = 0.00385 if formula else (0.00098 if c.kind in ["supercar","talon"] else 0.00038)
	if c.shore_setup and c.shore_setup.values[1]: aero += c.shore_setup.downforce*0.00014
	travel = 0.048 if formula else (0.145 if dirt else 0.085)
	rubber = 1.24 if formula else (0.94 if dirt else 1.0)
	half_track = c.radius*0.86
	axle = (c.radius+c.half_axis)*0.62
	if c.mesh and c.mesh.has_meta("race_hubs"):
		var hubs: Array = c.mesh.get_meta("race_hubs")
		if hubs.size()==4:
			var front := 0.0
			var rear := 0.0
			for hub: Vector4 in hubs:
				var i := (0 if hub.z>0 else 2)+(1 if hub.x>0 else 0)
				radii[i] = hub.w
				front = maxf(front,hub.z)
				rear = minf(rear,hub.z)
			if front-rear>1.3: axle = (front-rear)*0.5
			half_track = maxf(0.5,absf(hubs[0].x))
	wheelbase = axle*2
	var spec: Dictionary = c.Fleet.registry[c.kind]
	top = c.speed_limit*1.46*float(c.tune.get("gears",1.0))
	power = (9.1 if dirt else 10.1)*float(spec.accel)*float(c.tune.get("engine",1.0))
	if track.index==17 and c.kind=="muscle":
		# Long final drive and superspeedway engine package.
		top *= 1.65
		power *= 1.53
		aero = 0.00115
	max_brake = (26.5 if formula else 15.5)*float(c.tune.get("brakes",1.0))
	steer_ratio = float(spec.steer)*float(c.tune.get("steer",1.0))
	grip = float(c.tune.get("grip",1.0))
	damping = float(c.tune.get("damper",1.0))

func coefficient(kind: int) -> float:
	var loose := kind in [Book.SAND,Book.GRAVEL,Book.SNOW,Book.CLAY]
	var tyre := (1.18 if dirt else (0.58 if formula else 0.83)) if loose else rubber
	return Book.MU[kind]*tyre*grip

# Contact plane from the actual heading, including driving backwards or sideways.
func seat(c: Node,s: float,x: float,dt: float) -> void:
	progress = s
	lane = x
	var centre := road.station(s)
	surface = road.surfaces[centre]
	var forward: Vector2 = c.forward()
	var along := road.dir(s)
	var f := forward.dot(along)
	var h := along.cross(forward)
	var floor_y := 0.0
	for i in 4:
		var z := axle if i<2 else -axle
		var side := half_track if i%2==0 else -half_track
		var dist := s+z*f-side*h
		var across := x+z*h+side*f
		var station := road.station(dist)
		var material := road.surfaces[station]
		heights[i] = road.road(dist,across)
		var edge := smoothstep(road.width-1.55,road.width-0.32,absf(across))
		traction[i] = coefficient(material)*(1-0.36*edge)
		floor_y += heights[i]*0.25
	grade = (heights.x+heights.y-heights.z-heights.w)/(4*axle)
	crossfall = (heights.x+heights.z-heights.y-heights.w)/(4*half_track)
	var target := floor_y+0.009
	if dt<=0:
		ride = target
		lift_rate = c.velocity.dot(forward)*grade+c.velocity.dot(-forward.orthogonal())*crossfall
		pitch = -atan(grade)
		roll = -atan(crossfall)
		normal = 1
		suspension = Vector4.ZERO
		contact = true
	else:
		# Follow long gradients without bobbing. The tyres can push up on
		# compression but cannot pull a car over a convex crest.
		var speed: float = c.velocity.dot(forward)
		var speed2: float = c.velocity.length_squared()
		var gravity := G+aero*speed2
		# Longitudinal braking changes vertical speed on a constant grade
		# without unloading the suspension. Only changes of plane contribute
		# to the crest/valley response for a car in contact.
		if contact: lift_rate += (c.velocity-last_velocity).dot(incline)
		var road_rate := (target-last_floor)/dt
		var compression := clampf(target-ride-lift_rate*dt,-travel*1.2,travel)
		var spring_force := gravity+compression*285+(road_rate-lift_rate)*14*damping
		contact = ride+lift_rate*dt-target<travel and spring_force>0
		normal = lerpf(normal,clampf(spring_force/gravity,0,2.1) if contact else 0.0,1.0-exp(-dt*23))
		lift_rate += (clampf(spring_force,0,gravity*3.1) if contact else 0.0)*dt-gravity*dt
		ride += lift_rate*dt
		if ride<target-travel*0.46:
			ride = target-travel*0.46
			lift_rate = maxf(lift_rate,minf(road_rate,7.5))
		var t := 1.0-exp(-dt*16*damping)
		var flex := float(c.tune.get("roll",1.0))*cg
		pitch = lerpf(pitch,-atan(grade)-clampf(surge*0.003*flex,-0.032,0.026),t)
		roll = lerpf(roll,-atan(crossfall)+clampf(sway*0.005*flex,-0.046,0.046),t)
		for i in 4:
			var z := axle if i<2 else -axle
			var side := half_track if i%2==0 else -half_track
			suspension[i] = clampf(heights[i]-ride+0.009+z*sin(pitch)+side*sin(roll),-travel,travel)
			var ground_speed := (speed-side*yaw_rate)*cos(locks[i])
			ground_speed += (c.velocity.dot(-forward.orthogonal())+z*yaw_rate)*sin(locks[i])
			if i>1: ground_speed *= 1-c.slide_weight*0.94
			rotation[i] = fposmod(rotation[i]+dt*ground_speed/radii[i],TAU)
	last_floor = target
	last_velocity = c.velocity
	incline = forward*grade-forward.orthogonal()*crossfall

# Support of the rotated body along a track axis. Rounded bumper corners
# allow close overtakes while keeping long noses inside the outside rail.
static func extent(c: Node,axis: Vector2) -> float:
	var cosine := absf(axis.dot(c.forward()))
	var sine := sqrt(maxf(0,1.0-cosine*cosine))
	return 0.19+(c.radius-0.15)*sine+(c.radius+c.half_axis-0.15)*cosine

func wall(c: Node,axis: Vector2,impact: float) -> void:
	if impact<=0: return
	var normal_speed := axis.dot(c.velocity)
	var tangent: Vector2 = c.velocity-axis*normal_speed
	# Scraping loses speed in proportion to impact, independent of tick rate.
	c.velocity = tangent.move_toward(Vector2.ZERO,impact*0.19)-axis*normal_speed*0.09
	yaw_rate *= 1.0-smoothstep(1,14,impact)*0.84

func lock_limit(speed: float) -> float:
	# Rack travel falls with speed. Leave enough countersteer for a slide.
	return clampf(0.54*steer_ratio/(1.0+speed*speed*0.00205),0.065,0.62)

func drive(c: Node,dt: float,pedal: float,steer: float,drift: bool) -> void:
	var nose: Vector2 = c.forward()
	var right := -nose.orthogonal()
	var v: float = c.velocity.dot(nose)
	var u: float = c.velocity.dot(right)
	var speed := absf(v)
	var input := clampf(steer,-1,1)
	if c.pilot=="player": input = signf(input)*pow(absf(input),1.25)
	c.steering_input = move_toward(c.steering_input,input,dt*(6.4 if absf(input)>0.01 else 9.6))
	var lock := lock_limit(speed)
	c.lock_angle = lerpf(c.lock_angle,c.steering_input*lock,1.0-exp(-dt*float(c.tune.get("response",18.0))))
	var angle: float = c.lock_angle
	var ack := tan(angle)*half_track/wheelbase
	locks.x = atan(tan(angle)/(1-ack))
	locks.y = atan(tan(angle)/(1+ack))
	c.slide_weight = move_toward(c.slide_weight,float(drift),dt*8.0)
	var braking := v*pedal<0 and absf(pedal)>0.01
	c.brakes = braking or drift
	var cap := top if pedal>=0 else minf(13,top*0.34)
	# Use the same five gear intervals as engine audio. Hysteresis prevents
	# repeated shifts when riding the limiter or braking through a corner.
	shift_time = maxf(0,shift_time-dt)
	var span := top/5.0
	var target_gear := clampi(1+int(maxf(v,0)/span),1,5)
	if not shift_time and (target_gear>gear or (target_gear<gear and v<(gear-1.14)*span)):
		shift_time = 0.055 if formula else 0.135
		gear = target_gear
	var torque := 0.32 if shift_time>0 else 1.0
	var drive_force := torque*power*pedal*minf(1,21.0/maxf(1,speed))*clampf((cap-speed)/4,0,1)
	if braking: drive_force = -signf(v)*max_brake*absf(pedal)
	elif pedal<0: drive_force *= 0.54
	var grip_load := G+aero*speed*speed
	var front := clampf(0.52-surge*cg/(wheelbase*G),0.25,0.77)
	var outer := clampf(0.5-sway*cg/(2*half_track*G),0.16,0.84)
	load = Vector4(front*outer,front*(1-outer),(1-front)*outer,(1-front)*(1-outer))
	var rear_grip: float = 1.0-0.72*c.slide_weight
	var forward_force := 0.0
	var side_force := 0.0
	var moment := 0.0
	slip = 0
	for i in 4:
		var z := axle if i<2 else -axle
		var side := half_track if i%2==0 else -half_track
		var delta := locks[i]
		var cs := cos(delta)
		var sn := sin(delta)
		var vx := v-side*yaw_rate
		var vy := u+z*yaw_rate
		var lateral := vy*cs-vx*sn
		var longitudinal := vx*cs+vy*sn
		var slip_angle := atan2(lateral,maxf(absf(longitudinal),8.0))
		var capacity := grip_load*normal*traction[i]*load[i] if contact else 0.0
		var share := (0.62 if braking else front_drive)
		var fx := drive_force*(share if i<2 else 1-share)*0.5
		if i>=2 and drift: fx = -signf(v)*minf(speed*5.0,capacity*0.87)
		var fy := -slip_angle*load[i]*(112.0 if i<2 else 128.0*rear_grip)
		# Combined friction circle. Braking and turning share each tyre's load.
		if not drift:
			# ABS and traction control reserve lateral force on a loaded tyre.
			var reserve := minf(absf(fy),capacity*0.94)
			var remaining := sqrt(maxf(0,capacity*capacity-reserve*reserve))
			fx = clampf(fx,-remaining,remaining)
		var demand := sqrt(fx*fx+fy*fy)
		var limit := minf(1,capacity/maxf(0.0001,demand))
		slip = maxf(slip,1.0-limit)
		var along := (fx*cs-fy*sn)*limit
		var across := (fy*cs+fx*sn)*limit
		forward_force += along
		side_force += across
		moment += z*across-side*along
	var drag := (0.00115 if formula else 0.00136)*v*speed
	var grade_force := G*grade/sqrt(1+grade*grade)
	var ax := forward_force-drag-(grade_force if contact else 0.0)
	var ay := side_force-(G*crossfall if contact else 0.0)
	surge = lerpf(surge,forward_force,1.0-exp(-12*dt))
	sway = lerpf(sway,side_force,1.0-exp(-12*dt))
	var next := v+ax*dt
	next = move_toward(next,0,Book.DRAG[surface]*dt+(0.72*dt if absf(pedal)<0.02 else 0.0))
	if braking and next*v<0: next = 0
	var across := u+ay*dt
	if drift and contact and absf(pedal)<0.02 and speed<0.7:
		next = move_toward(next,0,dt*6.8)
		across = move_toward(across,0,dt*4.8)
	var inertia := 0.72*axle*axle+0.42*half_track*half_track
	yaw_rate = clampf(yaw_rate+moment*dt/inertia,-2.5,2.5)
	if contact and not drift:
		# Stability assist damps excess yaw under trail braking.
		var limit_yaw := grip_load*(traction.x+traction.y)*0.5/maxf(speed,5)
		var request := clampf(tan(angle)*v/wheelbase,-limit_yaw,limit_yaw)
		yaw_rate = lerpf(yaw_rate,request,1.0-exp(-dt*5.0))
	if speed<6 and contact:
		# Near rest the dynamic slip equations become singular. Blend into
		# no-slip bicycle kinematics, including signed reverse steering.
		var w := (1.0-smoothstep(1,6,speed))*(1-exp(-32*dt))
		yaw_rate = lerpf(yaw_rate,tan(angle)*v/wheelbase,w)
		across = lerpf(across,yaw_rate*axle,w)
	c.heading -= yaw_rate*dt
	c.velocity = nose*next+right*across
	if c.velocity.length_squared()<0.00001: c.velocity = Vector2.ZERO

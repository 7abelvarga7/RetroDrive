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
var resistance := Vector4.ZERO
var compound := Vector4i.ZERO
var deposit := Vector4.ZERO
var support := Vector4.ONE
var off_track := 0.0
var kerb := 0.0
var draft := 0.0
var wind := Vector2.ZERO
var landing := 0.0
var airborne := 0.0
var scrape := 0.0
var impact_side := 0.0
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
var box := preload("res://racing/transmission.gd").new()
var wheel_slip := Vector4.ZERO
var wheel_speed := Vector4.ZERO
var spin := 0.0
var loose := false
var pressure_drag := 0.00136
var steer_ratio := 1.0
var grip := 1.0
var damping := 1.0
var corner_stiffness := 1.0
var stability := 0.0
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
	box.setup(c.kind,top)
	pressure_drag = 0.00115 if formula else (0.00166 if c.kind in ["offroad","pickup"] else 0.00136)
	# A taller rear plane trades straight-line drag for high-speed grip.
	var plane := float(c.tune.get("wing",0))
	aero += plane*(0.00029 if formula else 0.00018)
	pressure_drag += plane*0.000067
	max_brake = (26.5 if formula else 15.5)*float(c.tune.get("brakes",1.0))
	steer_ratio = float(spec.steer)*float(c.tune.get("steer",1.0))
	grip = float(c.tune.get("grip",1.0))
	damping = float(c.tune.get("damper",1.0))
	corner_stiffness = float(c.tune.get("corner_stiffness",1.0))
	stability = float(c.tune.get("stability",0.0))

func coefficient(kind: int) -> float:
	var unpaved := Book.loose(kind) or kind==Book.SNOW
	var tyre := (1.18 if dirt else (0.58 if formula else 0.83)) if unpaved else rubber
	return Book.MU[kind]*tyre*grip

# Contact plane from the actual heading, including driving backwards or sideways.
func seat(c: Node,s: float,x: float,dt: float) -> void:
	progress = s
	lane = x
	var centre := road.station(s)
	surface = road.surfaces[centre]
	loose = Book.loose(surface) or surface==Book.SNOW
	kerb = 0
	off_track = 0
	var fraction := s/road.step-floorf(s/road.step)
	wind = road.conditions.wind[centre].lerp(road.conditions.wind[(centre+1)%road.points.size()],fraction)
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
		var t := dist/road.step
		var station := posmod(floori(t),road.points.size())
		t -= floorf(t)
		var material := road.surfaces[station]
		heights[i] = road.contact_y(station,t,across)
		var offset := absf(across)-road.width
		var edge := smoothstep(-1.55,-0.32,offset)
		var outside := smoothstep(-0.05,0.42,offset)
		var amount := road.conditions.depth(station,t,across)
		var fade := 0.0
		var drag := float(Book.DRAG[material])+0.62*edge
		if amount>0:
			# A tyre can displace shallow water at low speed. Deeper
			# standing water unloads the tread progressively at speed.
			var hydro := smoothstep(13,44,absf(c.velocity.dot(forward))) if material==Book.WET else 1.0
			fade = amount*Course.Conditions.GRIP_LOSS[material]*hydro
			drag += amount*Course.Conditions.RESISTANCE[material]*(0.44+0.9*hydro)
		var mu := coefficient(material)*(1-0.36*edge)*(1-fade)
		if outside>0:
			var trap := road.conditions.trap
			drag = lerpf(drag,0.55 if trap==Book.TARMAC else 2.85+Book.DRAG[trap],outside)
			mu = lerpf(mu,coefficient(trap)*(0.81 if trap==Book.TARMAC else 0.62),outside)
			if outside>0.5: material = trap
		traction[i] = mu
		resistance[i] = drag
		compound[i] = material
		deposit[i] = amount
		off_track = maxf(off_track,outside)
		kerb = maxf(kerb,edge*(1-outside))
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
		support = Vector4.ONE
		landing = 0
		airborne = 0
		scrape = 0
	else:
		# Follow long gradients without bobbing. The tyres can push up on
		# compression but cannot pull a car over a convex crest.
		var speed: float = c.velocity.dot(forward)
		var head := speed-wind.dot(forward)
		var gravity := G+aero*head*head*(1-0.085*draft)
		var grounded := contact
		landing = move_toward(landing,0,dt*14)
		scrape = move_toward(scrape,0,dt*21)
		# Longitudinal braking changes vertical speed on a constant grade
		# without unloading the suspension. Only changes of plane contribute
		# to the crest/valley response for a car in contact.
		if contact: lift_rate += (c.velocity-last_velocity).dot(incline)
		var road_rate := (target-last_floor)/dt
		var compression := clampf(target-ride-lift_rate*dt,-travel*1.2,travel)
		var spring_force := gravity+compression*285+(road_rate-lift_rate)*14*damping
		contact = ride+lift_rate*dt-target<travel and spring_force>0
		if not contact:
			airborne += dt
		else:
			if not grounded and airborne>0.06:
				landing = maxf(landing,clampf(road_rate-lift_rate,0,12))
				# Scrub some of the horizontal speed on a hard landing.
				c.velocity *= 1.0-0.075*smoothstep(2.5,9,landing)
			airborne = 0
		normal = lerpf(normal,clampf(spring_force/gravity,0,2.1) if contact else 0.0,1.0-exp(-dt*23))
		lift_rate += (clampf(spring_force,0,gravity*3.1) if contact else 0.0)*dt-gravity*dt
		ride += lift_rate*dt
		if ride<target-travel*0.46:
			ride = target-travel*0.46
			lift_rate = maxf(lift_rate,minf(road_rate,7.5))
		var t := 1.0-exp(-dt*16*damping)
		var flex := float(c.tune.get("roll",1.0))*cg
		if contact:
			pitch = lerpf(pitch,-atan(grade)-clampf(surge*0.003*flex,-0.032,0.026),t)
			roll = lerpf(roll,-atan(crossfall)+clampf(sway*0.005*flex,-0.046,0.046),t)
		else:
			pitch = move_toward(pitch,0.09,dt*0.14)
		for i in 4:
			var z := axle if i<2 else -axle
			var side := half_track if i%2==0 else -half_track
			var stroke := heights[i]-ride+0.009+z*sin(pitch)+side*sin(roll)
			suspension[i] = clampf(stroke,-travel,travel)
			support[i] = smoothstep(-travel*1.14,-travel*0.68,stroke) if contact else 0
			var ground_speed := (speed-side*yaw_rate)*cos(locks[i])
			ground_speed += (c.velocity.dot(-forward.orthogonal())+z*yaw_rate)*sin(locks[i])
			if support[i]>0.05:
				wheel_speed[i] = ground_speed+wheel_slip[i]
			else:
				wheel_speed[i] = move_toward(wheel_speed[i],0,dt*(12.0 if c.brakes else 0.45))
			if i>1: wheel_speed[i] *= 1-c.slide_weight*0.94
			rotation[i] = fposmod(rotation[i]+dt*wheel_speed[i]/radii[i],TAU)
	last_floor = target
	last_velocity = c.velocity
	incline = forward*grade-forward.orthogonal()*crossfall

# Support of the rotated body along a track axis. Rounded bumper corners
# allow close overtakes while keeping long noses inside the outside rail.
static func extent(c: Node,axis: Vector2) -> float:
	var cosine := absf(axis.dot(c.forward()))
	var sine := sqrt(maxf(0,1.0-cosine*cosine))
	return 0.19+(c.radius-0.15)*sine+(c.radius+c.half_axis-0.15)*cosine

# Measure to the rail, including taper. The projected car footprint uses
# the rail normal, so the outside front corner touches before the door.
func clearance(c: Node,s: float,x: float,side: Vector2) -> float:
	if absf(x)<road.width-c.radius-c.half_axis-0.8:
		return road.width-extent(c,side)
	var direction := signf(x)
	var taper := (road.rail(s+2,x)-road.rail(s-2,x))*0.25
	var outward := direction*side-side.orthogonal()*taper
	return road.rail(s,x)-extent(c,outward.normalized())*outward.length()

func barrier(c: Node,s: float,x: float,side: Vector2) -> float:
	var taper := (road.rail(s+2,x)-road.rail(s-2,x))*0.25
	var outward := (signf(x)*side-side.orthogonal()*taper).normalized()
	var impact := outward.dot(c.velocity)
	if impact>0:
		impact_side = signf(x)
		wall(c,outward,impact)
	return impact

func wall(c: Node,axis: Vector2,impact: float) -> void:
	if impact<=0: return
	var normal_speed := axis.dot(c.velocity)
	var tangent: Vector2 = c.velocity-axis*normal_speed
	# Scraping loses speed in proportion to impact, independent of tick rate.
	var soft := off_track>0.5 and road.conditions.trap!=Book.TARMAC
	scrape = maxf(scrape,impact)
	c.velocity = tangent.move_toward(Vector2.ZERO,impact*(0.32 if soft else 0.19))-axis*normal_speed*(0.04 if soft else 0.09)
	yaw_rate *= 1.0-smoothstep(1,14,impact)*0.84

# The wake follows the leading car in world space. A nearby car across a
# hairpin, a stationary car, or an opponent already past the line gives no tow.
func wake(c: Node,field: Array[Dictionary],s: float,dt: float) -> void:
	var strength := 0.0
	if c.velocity.length_squared()>225:
		for row in field:
			if row.car==c or row.finish>0 or row.speed<15: continue
			var distance := wrapf(row.s-s,-road.total*0.5,road.total*0.5)
			if distance<3.4 or distance>49: continue
			var nose: Vector2 = row.car.forward()
			if nose.dot(c.forward())<0.92: continue
			var to_lead: Vector2 = row.car.pos-c.pos
			if nose.dot(to_lead)<2: continue
			var cross := absf(nose.cross(to_lead))
			var behind := 1-smoothstep(0.65,2.1+distance*0.036,cross)
			strength = maxf(strength,behind*(1-smoothstep(6,49,distance))*smoothstep(15,35,row.speed))
	draft = lerpf(draft,strength,1.0-exp(-dt*(3.7 if strength>draft else 6.8)))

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
	var drive_force := power*box.update(dt,v,pedal,contact,spin)
	if braking: drive_force = -signf(v)*max_brake*absf(pedal)
	var head := v-nose.dot(wind)
	var grip_load := G+aero*head*head*(1-0.085*draft)
	# A wing loads the contact patches as speed builds. Stiffness grows
	# sublinearly, so the tyres can use that load without enormous slip.
	var rigidity := sqrt(grip_load/G)
	# Aerodynamic load acts at the floor. Mechanical weight transfer acts
	# through the centre of mass. A diagonal bump twists the contact plane
	# and takes load from the two opposing hubs without creating extra grip.
	var front := clampf(0.52-surge*cg/(wheelbase*grip_load),0.25,0.77)
	var outer := clampf(0.5-sway*cg/(2*half_track*grip_load),0.16,0.84)
	load = Vector4(front*outer,front*(1-outer),(1-front)*outer,(1-front)*(1-outer))
	var twist := (heights.x-heights.y-heights.z+heights.w)*0.043/travel
	twist = clampf(twist,-minf(load.x,load.w),minf(load.y,load.z))
	load += Vector4(twist,-twist,-twist,twist)
	load *= support
	var bearing := load.dot(Vector4.ONE)
	# Remaining wheels take up part of the load until the body settles.
	if bearing>0.01: load /= maxf(bearing,0.73)
	var bias := clampf(0.48*front+0.52*(0.565 if formula else 0.63),0.53,0.73)
	var share := bias if braking else front_drive
	var excess := 0.0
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
		var sensitivity := clampf(1.0-(load[i]*4.0-1)*0.078,0.9,1.08)
		var capacity := grip_load*normal*traction[i]*load[i]*sensitivity if contact else 0.0
		var fx := drive_force*(share if i<2 else 1-share)*0.5
		if i>=2 and drift: fx = -signf(v)*minf(speed*5.0,capacity*0.87)
		# Progressive shoulder and breakaway. A loose surface needs a
		# larger slip angle to build lateral force than a slick on asphalt.
		var stiffness := (132.0 if i<2 else 151.0*rear_grip)*clampf(traction[i],0.56*corner_stiffness,1.54*corner_stiffness)
		var demand_y := -slip_angle*load[i]*stiffness*rigidity
		var ratio := demand_y/maxf(0.0001,capacity)
		var fy := capacity*sin(1.44*atan(ratio/1.44))
		# Brake modulation and traction control share a friction circle
		# with the cornering force. Each tyre has its own residual slip.
		var request := fx
		if not drift:
			var reserve := minf(absf(fy),capacity*0.94)
			var remaining := sqrt(maxf(0,capacity*capacity-reserve*reserve))
			fx = clampf(fx,-remaining,remaining)
		var demand := sqrt(fx*fx+fy*fy)
		var limit := minf(1,capacity/maxf(0.0001,demand))
		var loss := (request-fx*limit)/maxf(0.05,absf(request))
		var tread := loss*(minf(speed*0.13,3.8) if braking else (2.2 if compound[i] in [Book.TARMAC,Book.WET] else 4.4))
		wheel_slip[i] = lerpf(wheel_slip[i],tread,1-exp(-dt*22))
		excess += absf(wheel_slip[i])*(front_drive if i<2 else 1-front_drive)*0.5
		slip = maxf(slip,maxf(absf(loss),smoothstep(1.42,4,absf(ratio))))
		# Per-wheel rolling drag also creates a yaw moment when only
		# one side enters the gravel. The wheel cannot pull past rest.
		# Ploughing resistance dies away at walking speed, so even a
		# low-clearance rear-drive car can crawl back out under power.
		var drag_factor := 0.11+0.89*smoothstep(0,10,absf(longitudinal))
		var rolling := resistance[i]*drag_factor*load[i]*signf(longitudinal) if contact else 0.0
		var along := (fx*cs-fy*sn)*limit-rolling*cs
		var across := (fy*cs+fx*sn)*limit-rolling*sn
		forward_force += along
		side_force += across
		moment += z*across-side*along
	spin = excess
	var drag := pressure_drag*head*absf(head)*(1-0.31*draft)
	var crosswind := wind.dot(right)-u
	var shove := crosswind*(absf(crosswind)+absf(head)*0.46)*(0.0013+cg*0.002)
	if speed<3 and contact:
		drag *= speed/3
		shove *= speed/3
	var grade_force := G*grade/sqrt(1+grade*grade)
	var ax := forward_force-drag-(grade_force if contact else 0.0)
	var ay := side_force+shove-(G*crossfall if contact else 0.0)
	surge = lerpf(surge,forward_force,1.0-exp(-12*dt))
	sway = lerpf(sway,side_force,1.0-exp(-12*dt))
	var next := v+ax*dt
	if contact and absf(pedal)<0.02:
		next = move_toward(next,0,dt*box.engine_brake)
	if braking and next*v<0: next = 0
	var across := u+ay*dt
	if drift and contact and absf(pedal)<0.02 and speed<0.7:
		next = move_toward(next,0,dt*6.8)
		across = move_toward(across,0,dt*4.8)
	var inertia := 0.72*axle*axle+0.42*half_track*half_track
	yaw_rate = clampf(yaw_rate+moment*dt/inertia,-2.5,2.5)
	if contact and not drift:
		# Stability assist damps excess yaw under trail braking.
		var limit_yaw := grip_load*(traction.x*support.x+traction.y*support.y)*0.5/maxf(speed,5)
		var request := clampf(tan(angle)*v/wheelbase,-limit_yaw,limit_yaw)
		yaw_rate = lerpf(yaw_rate,request,1.0-exp(-dt*(5.0+10.0*stability)))
	if speed<6 and contact:
		# Near rest the dynamic slip equations become singular. Blend into
		# no-slip bicycle kinematics, including signed reverse steering.
		var w := (1.0-smoothstep(1,6,speed))*(1-exp(-32*dt))
		yaw_rate = lerpf(yaw_rate,tan(angle)*v/wheelbase,w)
		across = lerpf(across,yaw_rate*axle,w)
	c.heading -= yaw_rate*dt
	c.velocity = nose*next+right*across
	if c.velocity.length_squared()<0.00001: c.velocity = Vector2.ZERO

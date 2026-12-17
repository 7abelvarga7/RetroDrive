extends RefCounted
const Profile := preload("res://simulation/afterburn/profile.gd")
const Surface := preload("res://simulation/afterburn/surface.gd")
var heading := Vector3.FORWARD
var bearing := Vector3.FORWARD
var yaw := 0.0
var orbit := Vector2.ZERO
var pitch := 0.0
var bank := 0.0
var boom := 0.0
var mix := 0.0
var rear := false
var shake := 0.0
var spin_time := 0.0
var options: Dictionary
var pace := 0.0
var reverse_mix := 0.0
var vertical_fov := 65.0
const Shore := preload("res://simulation/afterburn/shore.gd")

func update(cam: Camera3D,c: RefCounted,pose: Transform3D,target: Vector3,lock: bool,look: Vector2,dt: float,snap: bool,celebrate: float) -> void:
	var o := options
	var chase: bool = c.setup!=null and c.setup.values[Shore.CAMERA]==1
	if snap: cam.near = 0.20 if chase else 0.08
	var model: int = c.setup.values[Shore.CAR] if chase else 0
	var board := model==8
	var kart := Shore.Catalog.small(model) and not board
	var face := -pose.basis.z
	var flat := face.slide(Vector3.UP)
	var velocity: Vector3 = c.v.slide(Vector3.UP)
	var travel := velocity.normalized()
	if chase:
		if snap:
			reverse_mix = 0
			pace = 0
		if flat.length_squared()>0.001 and (pose.basis.y.y>=0.25 or snap):
			heading = flat.normalized()
		pace = lerpf(pace,minf(velocity.length()/50,1),1.0-exp(-4.0*dt))
	elif flat.length()>0.17 and (c.grounded or (c.flip<=0 and velocity.length()>1.1) or snap):
		heading = flat.normalized()
		if velocity.length()>1.1 and travel.dot(heading)>0.1:
			heading = heading.lerp(travel,0.22 if c.grounded else 0.53).normalized()
	var delta := target-pose.origin
	var horizontal := delta.slide(Vector3.UP)
	var d := horizontal.length()
	if d>1.3: bearing = horizontal.normalized()
	elif snap: bearing = heading
	var response := 1.0-exp(-dt*(5+19*float(o.stiffness)))
	if chase: response = 1.0-exp(-dt*(2.5+10*float(o.stiffness)))
	var transition := 1.0-exp(-dt*5.0*float(o.transition))
	if snap:
		response = 1
		transition = 1
		orbit = Vector2.ZERO
		boom = 0
		shake = 0
	mix = lerpf(mix,float(lock),transition)
	if chase:
		var step := dt*float(o.swivel)/5.0
		orbit.x = clampf(orbit.x+look.x*2.5*step,-2.5,2.5) if absf(look.x)>0.15 else move_toward(orbit.x,0,dt*0.5)
		orbit.y = clampf(orbit.y-look.y*1.8*step,-1.2,3.5) if absf(look.y)>0.15 else move_toward(orbit.y,0,dt*0.45)
		reverse_mix = move_toward(reverse_mix,float(rear),dt/0.12)
	else:
		orbit = orbit.lerp(Vector2(PI,0) if rear else look*Vector2(2.84,1.02),1-exp(-dt*float(o.swivel)*2.6))
	var desired := atan2(-heading.x,-heading.z)
	desired = lerp_angle(desired,atan2(-bearing.x,-bearing.z),mix)
	# Keep the last upright car bearing independent of player orbit.
	# Both orbit and rear view enter the same damped yaw as steering.
	if chase: desired += orbit.x+PI*reverse_mix
	var tilt := clampf(atan2(delta.y-0.8,d+3.1),-0.54,1.04)
	var desired_pitch := deg_to_rad(o.pitch)+tilt*mix
	if snap:
		yaw = desired
		pitch = desired_pitch
	else:
		yaw = wrapf(yaw+wrapf(desired-yaw,-PI,PI)*response,-PI,PI)
		pitch = lerpf(pitch,desired_pitch,response)
	var view_yaw := yaw if chase else yaw-orbit.x
	var forward := Vector3.FORWARD.rotated(Vector3.UP,view_yaw+1.18*minf(celebrate,2.1))
	var right := forward.cross(Vector3.UP)
	var angle := clampf(pitch-(0.0 if chase else orbit.y),-1.23,1.18)
	var dir := forward.rotated(right,angle)
	var lean := -asin(clampf(pose.basis.y.dot(right),-1,1))
	if o.horizon: lean = lean*0.30 if c.grounded else 0.0
	bank = lerpf(bank,0.0 if chase else lean,response)
	var up := Vector3.UP.rotated(forward,bank)
	var pivot := pose.origin+up*Profile.S*float(o.height)
	if chase:
		pivot = pose.origin+up*(1.02 if kart else 0.90)
	if c.world:
		# When inverted, the usual upward pivot would be outside the roof.
		# Keep both ends of the boom on the playable side before casting.
		var gap := Surface.sample(pivot,c.world.width,c.world.roof)
		if gap.w<0.44: pivot += Vector3(gap.x,gap.y,0)*(0.44-gap.w)
		pivot.z = clampf(pivot.z,-c.world.depth+0.38,c.world.depth-0.38)
	var length := Profile.S*float(o.distance)+minf(celebrate,1.5)
	var aim_offset := dir*3.0
	if chase:
		var distance := (5.7 if board else (6.5 if kart else 7.5))*float(o.distance)/2.7+1.25*pace
		var height := (2.55 if board else (2.95 if kart else 3.60))*float(o.height)+0.28*pace+orbit.y
		var incline := atan2(height,distance)-deg_to_rad(o.pitch+4)-tilt*mix
		dir = forward.rotated(right,clampf(-incline,-1.24,1.14))
		aim_offset = forward.rotated(right,clampf(tilt*mix,-0.5,1.1))*(2.0+1.55*pace)
		length = Vector2(distance,height).length()+minf(celebrate,1.5)
	var offset := -dir*length
	var allowed := length
	if c.world:
		if chase:
			allowed = c.world.chase_clearance(pivot,offset,right)
		else:
			var clip: float = c.world.sweep(pivot,offset,0.26,Surface.CAMERA)
			if clip<1: allowed = maxf(0.7,length*clip-0.12)
	if snap or allowed<boom: boom = allowed
	else: boom = lerpf(boom,allowed,1-exp(-dt*(7.0 if chase else 5.5)))
	var eye := pivot-dir*boom
	# Keep the lens on the playable side of the curved floor, including
	# during a close overhead crossover when looking nearly straight up.
	if c.world:
		var s := Surface.sample(eye,c.world.width,c.world.roof)
		if s.w<0.44: eye += Vector3(s.x,s.y,0)*(0.44-s.w)
		eye.z = clampf(eye.z,-c.world.depth+0.38,c.world.depth-0.38)
	spin_time += dt
	shake = move_toward(shake,0,dt*0.64)
	if o.shake: eye += up*shake*sin(101*spin_time)
	cam.position = eye
	var aim := pivot+aim_offset
	if boom<length*0.65: aim = aim.lerp(pose.origin+dir,0.43)
	if d<6 and lock: aim.y += clampf(delta.y*0.18,-0.5,1.1)*mix
	var gaze := (aim-eye).normalized()
	var focus := (pose.origin-eye).normalized()
	# Retain the hood even when the boom retracts against the sideboard.
	var limit := atan(tan(deg_to_rad(float(o.fov)*0.5))*9.0/16.0)*0.80
	var separation := gaze.angle_to(focus)
	if separation>limit and separation<PI-0.01:
		gaze = gaze.slerp(focus,1.0-limit/separation).normalized()
	if absf(gaze.dot(up))>0.999: up = right.cross(gaze).normalized()
	cam.look_at(eye+gaze,up)
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	var fov := float(o.fov)+float(o.speed_fov)*5*smoothstep(Profile.CRUISE,Profile.MAX_SPEED,c.v.length())
	if chase:
		# Shore Drive specified vertical FOV. LEONIDA holds horizontal FOV.
		var vertical := lerpf(65,73,pace)+(4 if c.boosting else 0)
		vertical_fov = vertical if snap else lerpf(vertical_fov,vertical,1.0-exp(-dt*5))
		cam.fov = clampf(rad_to_deg(2*atan(tan(deg_to_rad(vertical_fov)*0.5)*16/9))+float(o.fov)-110,70,121)
	else:
		cam.fov = lerpf(cam.fov,fov,response)

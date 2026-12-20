extends RefCounted
const Profile := preload("res://simulation/afterburn/profile.gd")
const Surface := preload("res://simulation/afterburn/surface.gd")
const Shore := preload("res://simulation/afterburn/shore.gd")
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
var tracking := false
var turn_sign := 1.0

func update(cam: Camera3D,c: RefCounted,pose: Transform3D,target: Vector3,lock: bool,look: Vector2,dt: float,snap: bool,celebrate: float) -> void:
	var chase: bool = c.setup!=null and c.setup.values[Shore.CAMERA]==1
	var flat := -pose.basis.z.slide(Vector3.UP)
	var velocity: Vector3 = c.v.slide(Vector3.UP)
	if snap:
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.near = 0.20 if chase else 0.08
		heading = flat.normalized() if flat.length_squared()>0.03 else Vector3.FORWARD
		bearing = heading
		yaw = atan2(-heading.x,-heading.z)
		orbit = Vector2.ZERO
		reverse_mix = 0
		turn_sign = 1
		mix = float(lock)
		pace = 0
		bank = 0
		boom = 0
		shake = 0
	# Neither the projected nose crossing the vertical nor an air roll
	# can turn the car camera around. Keep the last driveable heading
	# during a flip. In long aerials gently follow deliberate changes in
	# flight direction, never the lateral component of a collision.
	if flat.length_squared()>0.045 and pose.basis.y.y>0.23 and c.flip<=0:
		if c.grounded or chase:
			heading = flat.normalized()
		elif c.air>0.32 and velocity.length()>4*Profile.S and c.boosting:
			var travel := velocity.normalized()
			if travel.dot(flat.normalized())>0.78 and travel.dot(heading)>-0.8:
				heading = heading.lerp(travel,1.0-exp(-3*dt)).normalized()
	if chase:
		_shore(cam,c,pose,target,lock,look,dt,snap,celebrate)
		return
	var o := options
	var stiffness := float(o.stiffness)
	var response := 1.0-exp(-dt*lerpf(9,43,stiffness))
	var transition := float(o.transition)
	var speed := clampf(c.v.length()/Profile.MAX_SPEED,0,1)
	pace = speed if snap else lerpf(pace,speed,1.0-exp(-7*dt))
	if lock!=tracking:
		tracking = lock
		if lock: bearing = heading
	mix = move_toward(mix,float(lock),dt*4.8*transition)
	var delta := target-pose.origin
	var horizontal := delta.slide(Vector3.UP)
	var d := horizontal.length()
	# Ignore tiny horizontal deltas during overhead crossovers. A single
	# steering target avoids lerping between two discontinuous angles.
	if lock and d>maxf(0.65*Profile.S,absf(delta.y)*0.12):
		bearing = horizontal/d
	var desired := atan2(-heading.x,-heading.z)
	if lock: desired = atan2(-bearing.x,-bearing.z)
	var error := wrapf(desired-yaw,-PI,PI)
	if absf(error)>PI-0.09:
		error = turn_sign*absf(error)
	elif absf(error)>0.05: turn_sign = signf(error)
	var switching := (lock and mix<1) or (not lock and mix>0)
	var rate := (9.5*transition if switching else 12.5) if lock or switching else 16.0
	var follow := 1.0-exp(-dt*(24 if lock and not switching else 17)) if lock or switching else response
	yaw = desired if snap else wrapf(yaw+clampf(error*follow,-rate*dt,rate*dt),-PI,PI)
	var manual := look*Vector2(2.82,1.02)
	orbit = orbit.move_toward(manual,dt*(1.21*float(o.swivel) if look.length_squared()>0 else 13.5))
	reverse_mix = move_toward(reverse_mix,float(rear),dt/0.115)
	var forward := Vector3.FORWARD.rotated(Vector3.UP,yaw-orbit.x+PI*reverse_mix+1.18*minf(celebrate,2.1))
	var right := forward.cross(Vector3.UP)
	var lean := -asin(clampf(pose.basis.y.dot(right),-1,1))
	bank = 0.0 if o.horizon else lerpf(bank,lean,response)
	var up := Vector3.UP.rotated(forward,bank)
	# Scale boom and pitch from forward speed along the current viewing
	# axis. Reverse compresses the boom without reversing the heading.
	var along := clampf(c.v.dot(forward)/Profile.MAX_SPEED,-1,1)
	var stretch := (1.0-stiffness)*along
	var height := Profile.S*float(o.height)
	if lock and c.grounded:
		var low := 1.0-smoothstep(1.5,3.8,absf(delta.y)/Profile.S)
		height += Profile.S*0.48*low*mix*(1.0-smoothstep(1.6,6.6,d/Profile.S))
	var pivot := _inside(pose.origin+up*height,c.world)
	var length := Profile.S*maxf(1.65,float(o.distance)+stretch*1.14)+minf(celebrate,1.5)
	var desired_pitch := deg_to_rad(float(o.pitch)+stretch*2)
	if lock:
		var elevation := atan2(target.y-pivot.y,maxf(d,0.12))
		desired_pitch = clampf(elevation+deg_to_rad(o.pitch)*0.5,-0.83,1.22)
	pitch = desired_pitch if snap else lerpf(pitch,desired_pitch,1.0-exp(-dt*(15 if lock else 18)))
	var angle := clampf(lerpf(pitch,deg_to_rad(o.pitch),reverse_mix)-orbit.y,-1.23,1.22)
	var dir := forward.rotated(right,angle)
	var allowed := length
	if c.world:
		var clip: float = c.world.sweep(pivot,-dir*length,0.26,Surface.CAMERA)
		if clip<1: allowed = maxf(0.32,length*clip-0.10)
	# Snap out of an obstruction, then extend smoothly. Speed changes
	# away from walls must not cause an abrupt zoom when braking.
	if snap: boom = allowed
	else: boom = minf(allowed if allowed<length else INF,lerpf(boom,allowed,1-exp(-8*dt)))
	var eye := _inside(pivot-dir*boom,c.world)
	var aim := pivot+dir*Profile.S
	if lock and not rear and absf(error)<0.45 and orbit.length()<0.1:
		# The floor can displace the eye from its ideal arc. Re-aim
		# vertically so a high ball remains on screen without yaw noise.
		var projected := (target-eye).dot(forward)
		if projected>0.01:
			aim.y = lerpf(aim.y,eye.y+(target.y-eye.y)*(aim-eye).dot(forward)/projected,mix*0.75)
	var lens := float(o.fov)
	if o.speed_fov:
		lens += 5.0*pace+5.0*smoothstep(0.94,1.0,pace)
	cam.fov = lens if snap else lerpf(cam.fov,lens,1-exp(-dt*7))
	_place(cam,c,pose.origin,eye,aim,dir,up,right,dt)

func _inside(point: Vector3,world: Surface) -> Vector3:
	if not world: return point
	var gap := Surface.sample(point,world.width,world.roof)
	if gap.w<0.44: point += Vector3(gap.x,gap.y,0)*(0.44-gap.w)
	point.z = clampf(point.z,-world.depth+0.38,world.depth-0.38)
	return point

func _place(cam: Camera3D,c: RefCounted,center: Vector3,eye: Vector3,aim: Vector3,dir: Vector3,up: Vector3,right: Vector3,dt: float) -> void:
	spin_time += dt
	shake = move_toward(shake,0,dt*0.64)
	if options.shake: eye = _inside(eye+up*shake*sin(101*spin_time),c.world)
	var gaze := eye.direction_to(aim)
	var focus := eye.direction_to(center)
	if gaze.is_zero_approx(): gaze = dir
	# When the boom retracts, keep the car on screen. Use a defined
	# fallback axis even for opposing views against the ceiling.
	if not focus.is_zero_approx():
		var limit := atan(tan(deg_to_rad(cam.fov*0.5))*9.0/16.0)*0.80
		var separation := gaze.angle_to(focus)
		if separation>limit:
			var axis := focus.cross(gaze).normalized()
			gaze = focus.rotated(right if axis.is_zero_approx() else axis,limit)
	if absf(gaze.dot(up))>0.999:
		up = right.cross(gaze).normalized()
		if up.is_zero_approx(): up = Vector3.BACK
	cam.position = eye
	cam.look_at(eye+gaze,up)

# Explicit road-camera option. Its orbit, lens and suspension height are
# isolated from the arena defaults and its orbit releases promptly too.
func _shore(cam: Camera3D,c: RefCounted,pose: Transform3D,target: Vector3,lock: bool,look: Vector2,dt: float,snap: bool,celebrate: float) -> void:
	var o := options
	var model: int = c.setup.values[Shore.CAR]
	var board := model==8
	var kart := Shore.Catalog.small(model) and not board
	pace = lerpf(pace,minf(c.v.slide(Vector3.UP).length()/50,1),1.0-exp(-4.0*dt))
	var delta := target-pose.origin
	var horizontal := delta.slide(Vector3.UP)
	if lock and horizontal.length()>1.3: bearing = horizontal.normalized()
	var response := 1.0-exp(-dt*(2.5+10*float(o.stiffness)))
	var transition := 1.0-exp(-dt*5.0*float(o.transition))
	mix = lerpf(mix,float(lock),transition)
	var step := dt*float(o.swivel)/5.0
	orbit.x = clampf(orbit.x+look.x*2.5*step,-2.5,2.5) if absf(look.x)>0.15 else move_toward(orbit.x,0,dt*11)
	orbit.y = clampf(orbit.y-look.y*1.8*step,-1.2,3.5) if absf(look.y)>0.15 else move_toward(orbit.y,0,dt*10)
	reverse_mix = move_toward(reverse_mix,float(rear),dt/0.12)
	var desired := atan2(-heading.x,-heading.z)
	if mix>0: desired = lerp_angle(desired,atan2(-bearing.x,-bearing.z),mix)
	desired += orbit.x+PI*reverse_mix
	yaw = desired if snap else lerp_angle(yaw,desired,response)
	var forward := Vector3.FORWARD.rotated(Vector3.UP,yaw+1.18*minf(celebrate,2.1))
	var right := forward.cross(Vector3.UP)
	var pivot := _inside(pose.origin+Vector3.UP*(1.02 if kart else 0.90),c.world)
	var distance := (5.7 if board else (6.5 if kart else 7.5))*float(o.distance)/2.7+1.25*pace
	var height := (2.55 if board else (2.95 if kart else 3.60))*float(o.height)+0.28*pace+orbit.y
	var tilt := clampf(atan2(delta.y-0.8,horizontal.length()+3.1),-0.54,1.04)
	var incline := atan2(height,distance)-deg_to_rad(o.pitch+4)-tilt*mix
	var dir := forward.rotated(right,clampf(-incline,-1.24,1.14))
	var aim := pivot+forward.rotated(right,clampf(tilt*mix,-0.5,1.1))*(2.0+1.55*pace)
	var length := Vector2(distance,height).length()+minf(celebrate,1.5)
	var allowed: float = c.world.chase_clearance(pivot,-dir*length,right) if c.world else length
	boom = allowed if snap or allowed<boom else lerpf(boom,allowed,1-exp(-dt*7))
	var vertical := lerpf(65,73,pace)+(4 if c.boosting else 0)
	vertical_fov = vertical if snap else lerpf(vertical_fov,vertical,1.0-exp(-dt*5))
	cam.fov = clampf(rad_to_deg(2*atan(tan(deg_to_rad(vertical_fov)*0.5)*16/9))+float(o.fov)-110,70,121)
	_place(cam,c,pose.origin,_inside(pivot-dir*boom,c.world),aim,dir,Vector3.UP,right,dt)

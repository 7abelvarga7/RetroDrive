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

func update(cam: Camera3D,c: RefCounted,pose: Transform3D,target: Vector3,lock: bool,look: Vector2,dt: float,snap: bool,celebrate: float) -> void:
	var o := options
	var face := -pose.basis.z
	var flat := face.slide(Vector3.UP)
	var velocity: Vector3 = c.v.slide(Vector3.UP)
	var travel := velocity.normalized()
	if flat.length()>0.17 and (c.grounded or (c.flip<=0 and velocity.length()>1.1) or snap):
		heading = flat.normalized()
		if velocity.length()>1.1 and travel.dot(heading)>0.1:
			heading = heading.lerp(travel,0.22 if c.grounded else 0.53).normalized()
	var delta := target-pose.origin
	var horizontal := delta.slide(Vector3.UP)
	var d := horizontal.length()
	if d>1.3: bearing = horizontal.normalized()
	elif snap: bearing = heading
	var response := 1.0-exp(-dt*(5+19*float(o.stiffness)))
	var transition := 1.0-exp(-dt*5.0*float(o.transition))
	if snap:
		response = 1
		transition = 1
		orbit = Vector2.ZERO
		boom = 0
		shake = 0
	mix = lerpf(mix,float(lock),transition)
	orbit = orbit.lerp(Vector2(PI,0) if rear else look*Vector2(2.84,1.02),1-exp(-dt*float(o.swivel)*2.6))
	var desired := atan2(-heading.x,-heading.z)
	desired = lerp_angle(desired,atan2(-bearing.x,-bearing.z),mix)
	var tilt := clampf(atan2(delta.y-0.8,d+3.1),-0.54,1.04)
	var desired_pitch := deg_to_rad(o.pitch)+tilt*mix
	if snap:
		yaw = desired
		pitch = desired_pitch
	else:
		yaw = lerp_angle(yaw,desired,response)
		pitch = lerpf(pitch,desired_pitch,response)
	var forward := Vector3.FORWARD.rotated(Vector3.UP,yaw-orbit.x+1.18*minf(celebrate,2.1))
	var right := forward.cross(Vector3.UP)
	var angle := clampf(pitch-orbit.y,-1.23,1.18)
	var dir := forward.rotated(right,angle)
	var lean := -asin(clampf(pose.basis.y.dot(right),-1,1))
	if o.horizon: lean = lean*0.30 if c.grounded else 0.0
	bank = lerpf(bank,lean,response)
	var up := Vector3.UP.rotated(forward,bank)
	var pivot := pose.origin+up*Profile.S*float(o.height)
	if c.world:
		# When inverted, the usual upward pivot would be outside the roof.
		# Keep both ends of the boom on the playable side before casting.
		var gap := Surface.sample(pivot,c.world.width,c.world.roof)
		if gap.w<0.44: pivot += Vector3(gap.x,gap.y,0)*(0.44-gap.w)
		pivot.z = clampf(pivot.z,-c.world.depth+0.38,c.world.depth-0.38)
	var length := Profile.S*float(o.distance)+minf(celebrate,1.5)
	var offset := -dir*length
	var clip: float = c.world.sweep(pivot,offset,0.26,Surface.CAMERA) if c.world else 1.0
	var allowed := maxf(0.7,length*clip-0.12 if clip<1 else length)
	if snap or allowed<boom: boom = allowed
	else: boom = lerpf(boom,allowed,1-exp(-dt*5.5))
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
	var aim := pivot+dir*3.0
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
	cam.fov = lerpf(cam.fov,fov,response)

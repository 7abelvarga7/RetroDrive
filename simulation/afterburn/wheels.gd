extends RefCounted
const Surface := preload("res://simulation/afterburn/surface.gd")
const Profile := preload("res://simulation/afterburn/profile.gd")
const TRAVEL := 0.20
var hubs := PackedVector3Array()
var points := PackedVector3Array()
var normals := PackedVector3Array()
var surface_velocity := PackedVector3Array()
var lengths := Vector4.ZERO
var compression := Vector4.ZERO
var rate := Vector4.ZERO
var angles := Vector4.ZERO
var rpm := Vector4.ZERO
var lock := Vector4.ZERO
var radii := Vector4.ONE
var mask := 0
var support := Vector3.UP
var force := Vector3.ZERO
var torque := Vector3.ZERO

func configure(body: int,scale := Vector3.ONE) -> void:
	var x: float = [0.71,0.9682,0.94554][body]
	var z: float = [0.815,1.42141,1.519][body]
	var r: float = [0.314,0.325,0.412][body]
	x *= scale.x
	z *= scale.z
	r *= scale.y
	radii = Vector4.ONE*r
	hubs.clear()
	for i in 4:
		hubs.append(Vector3(x if i%2==0 else -x,r,-z if i<2 else z))
	points.resize(4)
	normals.resize(4)
	surface_velocity.resize(4)

func probe(c: RefCounted,width: float,roof: float,dt: float) -> void:
	mask = 0
	support = Vector3.ZERO
	force = Vector3.ZERO
	torque = Vector3.ZERO
	for i in 4:
		var arm: Vector3 = c.frame*(hubs[i]-Vector3.UP*c.half.y)
		var hub: Vector3 = c.p+arm
		var field := Surface.sample(hub,width,roof)
		var n := Vector3(field.x,field.y,0)
		var alignment: float = n.dot(c.frame.y)
		var gap := (field.w-radii[i])/maxf(0.12,alignment)
		# Second projection of the suspension ray improves tangency on banks.
		if gap<TRAVEL and alignment>0.5 and absf(n.x)>0.001:
			field = Surface.sample(hub-c.frame.y*gap,width,roof)
			n = Vector3(field.x,field.y,0)
			gap += (field.w-radii[i])/maxf(0.12,n.dot(c.frame.y))
		normals[i] = n
		lengths[i] = gap+radii[i]
		points[i] = hub-c.frame.y*gap-n*radii[i]
		surface_velocity[i] = Vector3.ZERO # All current arena surfaces are static.
		var old := compression[i]
		compression[i] = clampf(-gap,-TRAVEL,TRAVEL)
		rate[i] = clampf((compression[i]-old)/dt,-6,6)
		if gap>TRAVEL or alignment<0.56 or c.detach>0: continue
		mask |= 1<<i
		support += n
		var load := clampf(122*compression[i]+8*rate[i],-4,17)*0.25
		force += n*load
		torque += arm.cross(n*load)
	support = support.normalized()

func integrate(c: RefCounted,dt: float) -> void:
	var omega: Vector3 = c.frame*c.spin
	for i in 4:
		var steering: float = c.steer if i<2 else 0
		var angle := steering*lerpf(0.50,0.19,minf(1,c.v.length()/Profile.MAX_SPEED))
		if c.shore: angle = c.steer_angle if i<2 else 0.0
		lock[i] = angle*(1.0+signf(hubs[i].x)*steering*0.11)
		if mask & (1<<i):
			var vel: Vector3 = c.v+omega.cross(points[i]-c.p)-surface_velocity[i]
			var forward: Vector3 = c.face().rotated(c.frame.y,-lock[i])
			rpm[i] = vel.dot(forward)/radii[i]
			if i>=2 and c.sliding: rpm[i] *= 0.18
		else: rpm[i] *= exp(-dt*1.53)
		angles[i] = fposmod(angles[i]+rpm[i]*dt,TAU)

func on_ball(c: RefCounted,center: Vector3,r: float,origin := Vector3.INF,rot := Basis.IDENTITY) -> bool:
	# The flat collision box stops the ball before the outer wheels reach
	# its curved surface. Account for this gap at a centred underside hit,
	# especially on long wheelbases and the smaller practice balls.
	if origin==Vector3.INF:
		origin = c.p
		rot = c.frame
	var local := rot.transposed()*(center-origin)
	var centred: Vector3 = c.offset-Vector3.UP*(c.half.y+r)
	for i in 4:
		var hub: Vector3 = hubs[i]-Vector3.UP*c.half.y
		var reach := maxf(r+radii[i]+TRAVEL,hub.distance_to(centred))+0.065
		if hub.distance_squared_to(local)>reach*reach: return false
	return true

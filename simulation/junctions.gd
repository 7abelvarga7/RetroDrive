extends RefCounted
const Geometry := preload("res://art/geometry.gd")
const CYCLE := 38.0
const RED := Color("ff304d")
const AMBER := Color("ffb237")
const GREEN := Color("43ffb3")
const OFF := Color("392f44")
const STOPS := {"LUNA":Vector2(-84,-10),"MAMBO":Vector2(-28,-10),"EAST BEACH":Vector2(104,66),
	"CORAL":Vector2(84,10),"MARKET":Vector2(28,10),"WEST BEACH":Vector2(-104,-66)}
var centers: Array[Vector2] = []
var lamps := MultiMeshInstance3D.new()
var points: Array[Vector3] = []
var axes: Array[bool] = []

static func bend(p: Vector2) -> bool:
	return absf(p.x)==150 and absf(p.y)==60

static func approach(p: Vector2,incoming: Vector2) -> bool:
	# The two outer lanes turn together. On a T the missing arm has no signal.
	if bend(p): return false
	return absf(p.x)>150 or absf(p.y)!=60 or incoming.y*p.y>=0
var time := 0.0
var state := -1

func setup(g: Node) -> void:
	for x in [-150,-50,50,150]:
		for z in [-60,0,60]: centers.append(Vector2(x,z))
	for district: int in [1,3]:
		var c: Vector2 = g.regions.districts[district].center
		for x in [-128,0,128]:
			for z in [-128,0,128]:
				if district==1 and x==0: continue # grade-separated crossing
				centers.append(c+Vector2(x,z))
	var geo := Geometry.new()
	var poles := StaticBody3D.new()
	var post_shape := BoxShape3D.new()
	post_shape.size = Vector3(0.14,3,0.14)
	g.scene.add_child(poles)
	for p in centers:
		var width := road_half(p)
		for corner: Vector2 in [Vector2(1,1),Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1)]:
			var on_x := corner.x*corner.y>0
			var into := Vector2(-corner.x,0) if on_x else Vector2(0,-corner.y)
			if not approach(p,into): continue
			axes.append(on_x)
			var q := p+corner*(width+Vector2(2.1,2.04))
			var origin := Vector3(q.x,0,q.y)
			var stem := CollisionShape3D.new()
			stem.position = origin+Vector3.UP*1.5
			stem.shape = post_shape
			poles.add_child(stem)
			g.island.add_wall(Rect2(q-Vector2.ONE*0.07,Vector2.ONE*0.14))
			var housing := origin+Vector3.UP*3.44
			var size := Vector3(0.46,1.32,0.68) if on_x else Vector3(0.68,1.32,0.46)
			geo.box(origin+Vector3.UP*1.5,Vector3(0.14,3,0.14),Color("453959"))
			geo.box(housing,size,Color("29273b"))
			geo.box(housing+Vector3.UP*0.71,size*Vector3(1.2,0.07,1.2),Color("db9c55"))
			points.append(housing)
	var posts := MeshInstance3D.new()
	posts.mesh = geo.build(g.street_material)
	g.scene.add_child(posts)
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1
	mat.metallic_specular = 0
	box.material = mat
	m.mesh = box
	m.instance_count = points.size()*3
	lamps.multimesh = m
	lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.scene.add_child(lamps)
	tick(0)

static func road_half(at: Vector2) -> Vector2:
	if absf(at.x)<=150 and absf(at.y)<=60: return Vector2(4.5,8 if at.y==0 else 4.5)
	return Vector2(6,8 if at.y in [0.0,-512.0] else 6)

# A common clock serves every visible lens, stop line and crosswalk.
static func aspect(clock: float,horizontal: bool) -> int:
	var t := fposmod(clock,CYCLE)
	if not horizontal: t -= 14
	if t<0 or t>=12: return 0
	return 2 if t<10 else 1

func tick(clock: float) -> void:
	time = clock
	var code := aspect(clock,true)*3+aspect(clock,false)
	if code==state: return
	state = code
	for i in points.size():
		var axis := axes[i]
		for j in 3:
			var idx := i*3+j
			var size := Vector3(0.52,0.235,0.28) if axis else Vector3(0.28,0.235,0.52)
			lamps.multimesh.set_instance_transform(idx,Transform3D(Basis.from_scale(size),points[i]+Vector3.UP*(1-j)*0.37))
			lamps.multimesh.set_instance_color(idx,[RED,AMBER,GREEN][j] if j==aspect(time,axis) else OFF)

# A turning lane can cross two other lanes before it reaches its exit.
# Sweep the next rounded corner against the full spine of a stopped car.
# Only inspect the short samples of this bend and its first outbound stretch.
static func turn_blocked(car: Node,other: Node,center: Vector2) -> bool:
	var path: PackedVector2Array = car.path
	if path.is_empty() or path[car.cursor].distance_squared_to(center)>12.0*12.0: return false
	var axis: Vector2 = other.forward()*other.half_axis
	var spacing: float = car.radius+other.radius+0.58
	var a: Vector2 = car.pos
	for i in mini(11,path.size()):
		var b := path[(car.cursor+i)%path.size()]
		var outbound := i>0 and a.distance_squared_to(b)>10
		if outbound: b = a.move_toward(b,7.5+2.0*(car.half_axis+car.radius))
		var pts := Geometry2D.get_closest_points_between_segments(a,b,other.pos-axis,other.pos+axis)
		if pts[0].distance_squared_to(pts[1])<spacing*spacing: return true
		if outbound: break
		a = b
	return false

# Reserve enough space beyond the far crosswalk to clear the tail,
# measured in the incoming lane so an adjacent queue does not block it.
static func exit_blocked(car: Node,center: Vector2,f: Vector2,half: float,nearby: Array) -> bool:
	var far_edge := half+2.86
	var room: float = far_edge+2*(car.half_axis+car.radius)+1.2
	for other: Node in nearby:
		if other==car or not other.visible or absf(other.position.y-car.position.y)>2.3: continue
		var d: Vector2 = other.pos-center
		var axis: Vector2 = other.forward()
		var cross_span: float = other.radius+other.half_axis*absf(axis.cross(f))
		var along: float = other.radius+other.half_axis*absf(axis.dot(f))
		var ahead := d.dot(f)
		if ahead+along<=-far_edge or ahead-along>=room: continue
		if other.velocity.length_squared()<6.25 and turn_blocked(car,other,center): return true
		if absf((other.pos-car.pos).cross(f))>car.radius+cross_span+0.28: continue
		if absf(axis.dot(f))<0.66:
			# Cross traffic still clearing after the previous green.
			if absf(ahead)<half+along: return true
		elif axis.dot(f)>0.0 and other.velocity.dot(f)<2.4:
			return true
	return false

func cap(car: Node,speed: float,traffic: RefCounted = null) -> float:
	var f: Vector2 = car.forward()
	var horizontal := absf(f.x)>0.91
	if not horizontal and absf(f.y)<0.91: return speed
	var light := aspect(time,horizontal)
	if light==2 and not traffic: return speed
	for p in centers:
		var delta: Vector2 = p-car.pos
		if delta.length_squared()>1156 or not approach(p,f): continue
		var half := road_half(p)
		if absf(delta.cross(f))>(half.y if horizontal else half.x)+0.6: continue
		var extent := half.x if horizontal else half.y
		var gap: float = delta.dot(f)-extent-car.half_axis-car.radius-2.86
		if gap< -0.9: continue
		if light==2:
			if gap>16: continue
			if not exit_blocked(car,p,f,extent,traffic.near_cars(p+f*extent)): continue
		# Only a moving vehicle too close to brake may finish on amber.
		# A tiny negative gap from settling at the line must not release a queue.
		elif light==1 and car.velocity.length_squared()>2.25 and gap<car.velocity.length_squared()/26:
			if not traffic or not exit_blocked(car,p,f,extent,traffic.near_cars(p+f*extent)): return speed
		return minf(speed,sqrt(15*maxf(0,gap)))
	return speed

static func crossing_leg(a: Vector2,b: Vector2) -> bool:
	# The short links around the outside of a bend or a T stay on the
	# pavement. Only the inner arms actually cross the carriageway.
	if a.distance_squared_to(b)>400: return false
	return absf(a.x)<=150 if a.x==b.x else absf(a.y)<=60

func wait_to_cross(npc: Dictionary) -> bool:
	if npc.has("destination") or npc.has("patrol") or npc.has("seat") or npc.get("crossing",false): return false
	if not crossing_leg(npc.last,npc.next) or npc.pos.distance_to(npc.last)>0.36: return false
	# Only release a new crossing with enough clearance for the slowest walker.
	var phase := fposmod(time,CYCLE)
	return phase<27 or phase>28.95

func deploy(g: Node) -> void:
	for side in [-1,1]:
		var path: PackedVector2Array = g.traffic.routes[3 if side==1 else 1]
		# Reserve the night-race grid and its two approach lanes.
		var start := Vector2(-98*side,-6*side)
		var bus: Node = g.spawn("metro",start,PI*0.5*side,3)
		bus.path = path
		bus.cursor = 9 if side==1 else 27
		bus.pilot = "line"
		for stop: Vector2 in [Vector2(-84,-6),Vector2(-28,-6),Vector2(104,62.2)]:
			bus.stop_list.append(stop*side)
	for row in [["interceptor",-37,-308],["patrol4",-26,-308],["brush",-170,-304],
			["medic",260,-575],["parcel",-118,-44],["surf",124,-90],["sunliner",109,-90]]:
		g.spawn(row[0],Vector2(row[1],row[2]),PI/2 if row[2]==-44 else PI,0)
	# Patrol and medical circuits run on the Port's existing lane splines.
	for duty in [["interceptor",-1,9],["medic",1,9],["brush",-1,27]]:
		var path: PackedVector2Array = g.traffic.rounded(g.regions.lane(3,duty[1]))
		var point: int = duty[2]
		var start := path[point-1].lerp(path[point],0.15)
		var nose := start.direction_to(path[point])
		var unit: Node = g.spawn(duty[0],start,atan2(nose.x,nose.y),0)
		unit.pilot = "response"
		unit.path = path
		unit.cursor = point

func bus_speed(car: Node,dt: float) -> float:
	if car.dwell>0:
		car.dwell = maxf(0,car.dwell-dt)
		car.door_open = car.dwell>0
		return 0
	var delta: Vector2 = car.stop_list[car.stop_index]-car.pos
	var ahead := delta.dot(car.forward())
	if absf(delta.y)>1.8 or ahead>15 or ahead< -2: return 9
	if ahead<0.32:
		car.dwell = 3.25
		car.stop_index = (car.stop_index+1)%car.stop_list.size()
		return 0
	return minf(9,sqrt(10*ahead))

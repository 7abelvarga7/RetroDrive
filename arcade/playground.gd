extends RefCounted
# Build by driving. The marked course, personal course and free practice
# all share the Hangar's springs, wall transitions and fixed physics tick.
const Kit := preload("res://arcade/workshop.gd")
const Controls := preload("res://simulation/afterburn/controls.gd")
const Geo := Kit.Geo
const DT := Controls.Profile.STEP
const MAX_GATES := 24
const TOUR := [Vector3(0,1.4,11),Vector3(-12,1.4,1),Vector3(-19,1.4,-12),
	Vector3(-19,7.5,-32),Vector3(5,1.4,-41),Vector3(24,1.4,-25),
	Vector3(14,1.4,-10),Vector3(23,1.4,4),Vector3(26,1.4,32),Vector3(0,1.4,41)]
var points := PackedVector3Array()
var custom := false
var editing := false
var finished := false
var started := false
var index := 0
var ticks := 0
var best := 0
var improved := false
var rejected := 0
var moving: Array[Dictionary] = []
var gates: Array[MeshInstance3D] = []
var crown: MeshInstance3D
var ghost_gate: MeshInstance3D
var ground: ArrayMesh
var flight: ArrayMesh

static func admissible(p: Vector3,previous: Vector3) -> bool:
	return p.is_finite() and absf(p.x)<=34 and absf(p.z)<=47 and p.y>=0.3 and p.y<=23 and p.distance_squared_to(previous)>=64

func _key(a: RefCounted) -> String:
	return "course-v4-%d-%d"%[hash(points),a.body]+a.garage.live.key_suffix()

func setup(a: RefCounted) -> void:
	var r: RefCounted = a.run
	var yard: Node = a.arena
	ground = _ring(yard.paint,true)
	flight = _ring(yard.paint,false)
	for i in MAX_GATES:
		var frame: MeshInstance3D = yard.piece(ground)
		gates.append(frame)
	crown = yard.piece(_ring(yard.paint,false,true))
	ghost_gate = yard.piece(ground)
	# Mono-mesh cone, drum and three-tyre stack templates shared by all props.
	var shapes := [_prop(0,yard.paint),_prop(1,yard.paint),_prop(2,yard.paint)]
	for i in 12:
		var at: Vector3 = [Vector3(-5,0,11),Vector3(5,0,11),Vector3(-17,0,1),Vector3(-7,0,1),
			Vector3(24,0,-12),Vector3(5,0,-10),Vector3(13,0,4),Vector3(30,0,5),
			Vector3(-24,0,-13),Vector3(-14,0,-13),Vector3(-4,0,41),Vector3(4,0,41)][i]
		var item: Node3D = yard.piece(shapes[i/4])
		moving.append({"node":item,"home":at,"velocity":Vector3.ZERO,"mass":[5,48,32][i/4]})
	var saved: Variant = a.config.get_value("playground","gates",PackedVector3Array())
	if saved is PackedVector3Array and saved.size()>=3 and saved.size()<=MAX_GATES:
		var last: Vector3 = r.start
		for point: Vector3 in saved:
			if not admissible(point,last):
				points.clear()
				break
			points.append(point)
			last = point
	custom = not points.is_empty()
	if not custom: points = PackedVector3Array(TOUR)
	reset(a)

func reset(a: RefCounted) -> void:
	var r: RefCounted = a.run
	r.delay = 0
	r.countdown = 0
	r.time = 0
	r.player.spawn(r.start)
	r.ball().live = false
	r.notice_time = 0
	r.rings = 0
	a.arena.snap = true
	a.lock = false
	started = false
	finished = false
	improved = false
	index = 0
	ticks = 0
	rejected = 0
	var record: Variant = a.config.get_value("playground",_key(a),0)
	best = maxi(0,record) if record is int else 0
	for prop in moving:
		prop.node.position = prop.home
		prop.node.rotation = Vector3.ZERO
		prop.velocity = Vector3.ZERO
	_rebuild(a)

func _rebuild(a: RefCounted) -> void:
	var r: RefCounted = a.run
	var last: Vector3 = r.start
	for i in MAX_GATES:
		var mesh := gates[i]
		mesh.visible = i<points.size()
		if not mesh.visible: continue
		var p := points[i]
		mesh.mesh = ground if p.y<3 else flight
		mesh.position = p
		var dir := p-last
		mesh.rotation.y = atan2(dir.x,dir.z)
		last = p
	ghost_gate.visible = editing
	crown.visible = not editing
	for m in a.arena.marks: m.hide()

func actions(a: RefCounted,pressed: int) -> void:
	if pressed & (1<<Controls.CAR_RESET):
		reset(a)
		return
	if pressed & (1<<Controls.CYCLE):
		if editing:
			if points.size()<3:
				rejected = 100
				return
			custom = true
			a.config.set_value("playground","gates",points.duplicate())
			editing = false
		else:
			if custom:
				custom = false
				points = PackedVector3Array(TOUR)
			else:
				editing = true
				points.clear()
		reset(a)
		return
	if not editing: return
	if pressed & (1<<Controls.LOB):
		if not points.is_empty(): points.resize(points.size()-1)
		_rebuild(a)
	if pressed & (1<<Controls.BALL_RESET):
		var p: Vector3 = a.run.player.p
		p.y = maxf(1.4,p.y)
		if points.size()>=MAX_GATES or not admissible(p,a.run.start if points.is_empty() else points[-1]):
			rejected = 100
			return
		points.append(p)
		_rebuild(a)
		a.run.notify("GATE",p)

func tick(a: RefCounted) -> bool:
	var r: RefCounted = a.run
	var c: RefCounted = r.player
	rejected = maxi(0,rejected-1)
	for prop in moving: _contact(c,prop)
	if editing or finished: return false
	if not started:
		started = c.v.length_squared()>0.03
		if not started: return false
	ticks += 1
	var delta: Vector3 = c.p-points[index]
	if delta.length_squared()>4.2*4.2: return false
	r.notify("GATE",points[index])
	index += 1
	if index<points.size(): return false
	finished = true
	r.notify("FINISH",points[-1],Kit.GOLD,"jingle")
	if not best or ticks<best:
		improved = true
		best = ticks
		a.config.set_value("playground",_key(a),ticks)
	return improved

func present(r: RefCounted) -> void:
	for i in points.size(): gates[i].visible = editing or i>=index
	crown.visible = not editing and not finished
	if crown.visible:
		crown.position = points[index]
		crown.rotation.y = gates[index].rotation.y
		crown.scale = Vector3.ONE*(1.09+0.03*sin(r.time*5))
	if editing:
		ghost_gate.position = r.player.p
		ghost_gate.position.y = maxf(1.4,ghost_gate.position.y)
		ghost_gate.rotation.y = atan2(r.player.face().x,r.player.face().z)
		ghost_gate.mesh = ground if ghost_gate.position.y<3 else flight

func _contact(c: RefCounted,prop: Dictionary) -> void:
	var item: Node3D = prop.node
	var v: Vector3 = prop.velocity
	var d: Vector3 = item.position+Vector3.UP*0.48-c.p
	if d.length_squared()<14:
		var local: Vector3 = c.frame.transposed()*d
		var edge: Vector3 = local.clamp(-c.half,c.half)
		var gap := local-edge
		if gap.length_squared()<0.45*0.45:
			var n: Vector3 = c.frame*gap.normalized() if gap.length_squared()>0.00001 else c.face()
			var strength := maxf(0,(c.v-v).dot(n))
			v += n*(strength*1.12)+Vector3.UP*minf(4.2,strength*0.24)
			c.v -= n*minf(1.8,strength*prop.mass/1100.0)
			item.position += n*(0.46-gap.length())
	if v.length_squared()<0.0001 and item.position.y==0: return
	v.y -= 14*DT
	item.position += v*DT
	if item.position.y<=0:
		item.position.y = 0
		v.y = -0.29*v.y if v.y< -1.4 else 0
		v = v.move_toward(Vector3.ZERO,DT*6)
	if absf(item.position.x)>31:
		item.position.x = signf(item.position.x)*31
		v.x *= -0.44
	if absf(item.position.z)>48:
		item.position.z = signf(item.position.z)*48
		v.z *= -0.44
	item.rotate_y(DT*v.length()*0.32)
	prop.velocity = v

func _ring(mat: Material,low: bool,active := false) -> ArrayMesh:
	var geo := Geo.new()
	var tint := Kit.lit(Kit.GOLD if active else Kit.MINT)
	if low:
		for s in [-1,1]:
			geo.box(Vector3(s*4.2,1.02,0),Vector3(0.23,4.84,0.27),tint)
			for i in 4:
				geo.box(Vector3(s*4.2,i-0.8,0),Vector3(0.25,0.35,0.31),Kit.INK)
		geo.box(Vector3(0,3.54,0),Vector3(8.65,0.23,0.28),tint)
	else: Kit.ring(geo,Vector3.ZERO,Vector3.RIGHT,Vector3.UP,4.2,0.18,tint,32,active)
	return geo.build(mat)

func _prop(id: int,mat: Material) -> ArrayMesh:
	var geo := Geo.new()
	if id==0:
		geo.box(Vector3.UP*0.044,Vector3(0.72,0.088,0.72),Kit.INK)
		for j in 3:
			var w := 0.58-0.146*j
			geo.box(Vector3.UP*(0.21+0.25*j),Vector3(w,0.25,w),Kit.ICE if j==1 else Color("ff6725"),Basis.IDENTITY,Vector2.ONE*(w-0.146)/w)
	else:
		for j in 3:
			var color := Kit.INK if id==2 else Color("3d7187")
			var y := 0.17+j*0.32
			Kit.ring(geo,Vector3.UP*y,Vector3.RIGHT,Vector3.BACK,0.32,0.31,color,12)
			Kit.ring(geo,Vector3.UP*(y+0.098),Vector3.RIGHT,Vector3.BACK,0.47,0.038,Kit.GOLD if id==2 else Kit.ICE,12)
		if id==1: geo.box(Vector3.UP*0.91,Vector3(0.54,0.08,0.54),Kit.ICE)
	return geo.build(mat)

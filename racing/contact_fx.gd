extends Node3D
# A single batch of small, palette-coloured chips, spray and sparks for the
# entire field. Keep cosmetic randomness separate from the driving model.
const Course := preload("res://racing/courses.gd")
const Book := Course.Book
const Car := preload("res://simulation/car.gd")
const Geo := preload("res://art/geometry.gd")
const CAP := 176
const SHADES := ["aaa1a6","cfac87","f6c577","a4cde9","ecf4ff","b46a4b","734335","847675"]
var road: Course
var rng := RandomNumberGenerator.new()
var debris := MultiMesh.new()
var cones := MultiMesh.new()
var starts := PackedVector3Array()
var stations := PackedFloat32Array()
var struck := {}
var flakes := PackedVector3Array()
var velocities := PackedVector3Array()
var lifetime := PackedFloat32Array()
var sizes := PackedFloat32Array()
var slopes := PackedVector2Array()
var tint := PackedColorArray()
var live := 0
var next := 0
var delay := 0.0
var sound_lock := 0.0
var haptic_lock := 0.0

func _batch(mesh: Mesh,buffer: MultiMesh,length: int,colors: bool) -> void:
	var node := MultiMeshInstance3D.new()
	buffer.transform_format = MultiMesh.TRANSFORM_3D
	buffer.use_colors = colors
	buffer.mesh = mesh
	buffer.instance_count = length
	node.multimesh = buffer
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func build(layout: Course,material: Material) -> void:
	road = layout
	var chip := Geo.new()
	chip.box(Vector3.ZERO,Vector3(1,0.68,1.3),Color.WHITE)
	_batch(chip.build(material),debris,CAP,true)
	flakes.resize(CAP)
	velocities.resize(CAP)
	lifetime.resize(CAP)
	sizes.resize(CAP)
	slopes.resize(CAP)
	tint.resize(CAP)
	# Soft markers sit on the inside kerb. A clipped cone can tumble
	# across the road, but never becomes an invisible solid obstruction.
	road.read_bends()
	var last := -100.0
	for bend in road.corners:
		if bend.x<100 or bend.x>road.total-100 or bend.x-last<110: continue
		var x := signf(bend.y)*(road.width-1.08)
		if road.tunnels[road.station(bend.x)]: continue
		for i in 3:
			var s := bend.x+(i-1)*5.5
			var p := road.at(s)+road.side(s)*x
			starts.append(Vector3(p.x,road.road(s,x),p.y))
			stations.append(s)
		last = bend.x
	var marker := Geo.new()
	var orange := Color("fb652d")
	marker.box(Vector3(0,0.045,0),Vector3(0.52,0.09,0.52),Color("2e2739"))
	marker.box(Vector3(0,0.21,0),Vector3(0.38,0.27,0.38),orange,Basis.IDENTITY,Vector2.ONE*0.68)
	marker.box(Vector3(0,0.43,0),Vector3(0.26,0.18,0.26),Color("fff3db"),Basis.IDENTITY,Vector2.ONE*0.68)
	marker.box(Vector3(0,0.61,0),Vector3(0.18,0.19,0.18),orange,Basis.IDENTITY,Vector2.ONE*0.45)
	_batch(marker.build(material),cones,starts.size(),false)
	clear()

func clear() -> void:
	live = 0
	next = 0
	delay = 0
	sound_lock = 0
	haptic_lock = 0
	lifetime.fill(0)
	debris.visible_instance_count = 0
	rng.seed = 419+road.index
	struck.clear()
	for i in starts.size():
		cones.set_instance_transform(i,Transform3D(Basis.IDENTITY,starts[i]))

func _hit(car: Car,s: float) -> bool:
	var d := car.dynamics
	if absf(d.lane)<road.width-5 or car.velocity.length_squared()<3: return false
	var along := car.forward()
	var at := fposmod(s,road.total)
	var i := stations.bsearch(at-7)
	while i<stations.size() and stations[i]<at+7:
		if not struck.has(i):
			var point := starts[i]
			var delta := Vector2(point.x,point.z)-car.pos
			if absf(delta.cross(along))<car.radius+0.14 and absf(delta.dot(along))<car.radius+car.half_axis+0.16 and d.ride<point.y+0.65:
				var push := car.velocity.limit_length(42)*0.34+delta.normalized()*1.7
				struck[i] = {"p":point,"v":Vector3(push.x,push.length()*0.32,push.y),
					"s":stations[i],"age":0.0,"axis":Vector3(push.y,0,-push.x).normalized()}
				return true
		i += 1
	return false

func _tumble(dt: float) -> void:
	for i: int in struck:
		var obj: Dictionary = struck[i]
		if obj.is_empty(): continue
		obj.age += dt
		var v: Vector3 = obj.v
		v.y -= 9.81*dt
		var p: Vector3 = obj.p+v*dt
		var xz := Vector2(p.x,p.z)
		var s := road.project(xz,obj.s)
		var side := road.side(s)
		var x := side.dot(xz-road.at(s))
		var limit := road.rail(s,x)-0.25
		if absf(x)>limit:
			xz -= side*(x-signf(x)*limit)
			p.x = xz.x
			p.z = xz.y
			v = v.bounce(Vector3(side.x,0,side.y))*0.48
		var floor_y := road.road(s,x)+minf(obj.age*1.6,0.22)
		if p.y<floor_y:
			p.y = floor_y
			v.y = -v.y*0.29
			v *= exp(-dt*5.2)
		obj.v = v
		obj.p = p
		obj.s = s
		var angle := lerpf(obj.age*9.5,TAU*2.25,smoothstep(1.0,1.55,obj.age))
		cones.set_instance_transform(i,Transform3D(Basis(obj.axis,angle),p))
		if obj.age>1.8: obj.clear()

func _emit(origin: Vector3,v: Vector3,life: float,size_m: float,color: Color,incline: Vector2) -> void:
	flakes[next] = origin
	velocities[next] = v
	lifetime[next] = life
	sizes[next] = size_m
	slopes[next] = incline
	tint[next] = color
	next = (next+1)%CAP

func _spray(car: Car) -> void:
	var d := car.dynamics
	if not d.contact or car.velocity.length_squared()<36: return
	var nose := car.forward()
	var side := -nose.orthogonal()
	if d.scrape>1.4:
		var wall := car.pos+d.impact_side*road.side(d.progress)*(car.radius+0.08)
		for j in 3:
			var scatter := car.velocity*rng.randf_range(0.07,0.37)
			_emit(Vector3(wall.x,d.ride+0.32,wall.y),Vector3(scatter.x,rng.randf_range(0.3,2.4),scatter.y),0.23,0.079,Color("ffbd482a"),d.incline)
	for i in range(2,4):
		if d.support[i]<0.16: continue
		var surface := d.compound[i]
		if surface==Book.TARMAC and d.slip<0.44 and car.slide_weight<0.2: continue
		var water := surface==Book.WET
		var scale := smoothstep(4,32,car.velocity.length())
		var strength := scale*(0.68+d.deposit[i]+0.38*d.slip)
		if surface==Book.TARMAC: strength *= 0.44
		var sign_x := 1.0 if i==2 else -1.0
		var edge := car.pos-nose*d.axle+side*d.half_track*sign_x
		var count := 1+int(strength*(3 if water else 2))
		var color := Color(SHADES[surface])
		for j in count:
			var lift := rng.randf_range(0.7,1.27)+strength*rng.randf_range(0.3,1.69)
			var kick := side*sign_x*rng.randf_range(0.12,2.1)-nose*rng.randf_range(0.2,2.8)
			kick += car.velocity*rng.randf_range(0.02,0.22)+d.wind*0.18
			var size_m := rng.randf_range(0.055,0.145)*(1.3 if water or surface==Book.SNOW else 1.0)
			_emit(Vector3(edge.x,d.heights[i]+0.09,edge.y),Vector3(kick.x,lift,kick.y),
				minf(0.64,0.19*lift),size_m,color.lightened(rng.randf()*0.12),d.incline)

func _fall(dt: float) -> void:
	live = 0
	for i in CAP:
		if lifetime[i]<=0: continue
		lifetime[i] -= dt
		var v := velocities[i]
		v.y -= 9.81*dt
		velocities[i] = v
		var down := Vector2(v.x,v.z).dot(slopes[i])
		flakes[i] += (v+Vector3.UP*down)*dt
		var side := sizes[i]*clampf(lifetime[i]*10,0.08,1.0)
		var pose := Basis(Vector3.FORWARD,i+lifetime[i]*7.0).scaled(Vector3.ONE*side)
		debris.set_instance_transform(live,Transform3D(pose,flakes[i]))
		debris.set_instance_color(live,tint[i])
		live += 1
	debris.visible_instance_count = live

func tick(g: Node,field: Array[Dictionary],dt: float) -> void:
	delay -= dt
	sound_lock -= dt
	haptic_lock -= dt
	var player: Car = field[0].car
	var hit := false
	for row in field:
		if row.finish>0: continue
		var car: Car = row.car
		if _hit(car,row.s) and row.id==0: hit = true
		if delay<=0 and car.pos.distance_squared_to(player.pos)<10000:
			_spray(car)
	if delay<=0: delay = 1.0/32
	_tumble(dt)
	_fall(dt)
	var d := player.dynamics
	var puddle := d.surface==Book.WET and d.deposit[d.deposit.max_axis_index()]>0.42
	if sound_lock<=0 and (hit or d.landing>2.65 or (puddle and d.contact and player.velocity.length()>10)):
		if hit: g.audio.play("impact",-21,1.34)
		elif d.landing>2.65: g.audio.play("impact",-19,0.72)
		else: g.audio.play("splash",-22,1.16)
		sound_lock = 0.42
	if g.pad.active and haptic_lock<=0 and d.contact and player.velocity.length()>5:
		var amount := maxf(maxf(d.kerb*0.18,d.scrape*0.037),maxf(d.landing*0.068,0.22 if hit else 0))
		if amount>0.08 and Input.get_connected_joypads().has(g.pad.device):
			Input.start_joy_vibration(g.pad.device,clampf(amount,0,0.44),minf(amount*0.55,0.25),0.065)
			haptic_lock = 0.092

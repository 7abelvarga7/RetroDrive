extends RefCounted
# Grounded, full-volume silhouettes shared by street cells and trackside groves.
const Geo := preload("res://art/geometry.gd")
const CROWNS := {"flame":"ec6139","jacaranda":"ab66af","citrus":"98bd48","leaf":"73aa51","banyan":"548f56"}
var records := {}
var batches := {}
var host: Node3D
var paint: Material
var cell := Vector2i.MAX
var dirty := true

static func _ring(p: Vector3,r: float,y: float,angle: float) -> Vector3:
	return p+Vector3(r*cos(angle),y,r*sin(angle))

static func _bulb(g: Geo,p: Vector3,r: float,h: float,color: Color,cone := false) -> void:
	var steps := 7
	for i in steps:
		var a := i*TAU/steps
		var b := (i+1)*TAU/steps
		var one := _ring(p,r,0,a)
		var two := _ring(p,r,0,b)
		var tip := p+Vector3.UP*h
		var bottom := p-Vector3.UP*h*(0.17 if cone else 0.76)
		var shade := color.lightened(0.06) if i%3==0 else color
		g.face(bottom,one,two,bottom,color.darkened(0.33))
		if cone: g.face(one,tip,two,one,shade)
		else:
			var u := _ring(p,r*0.72,h*0.69,a)
			var v := _ring(p,r*0.72,h*0.69,b)
			g.face(one,u,v,two,shade)
			g.face(u,tip,v,u,shade.lightened(0.12))

static func model(kind: String,mat: Material) -> ArrayMesh:
	var g := Geo.new()
	var palm := kind in ["royal","palm","coconut"]
	var top := 0.81 if palm else 0.64
	var last := Vector3.DOWN*0.013
	for i in 7:
		var t := float(i+1)/7
		var next := Vector3(0.084*t*t if palm else 0.0,t*top,0)
		var w := lerpf(0.078,0.038,t) if palm else lerpf(0.096,0.065,t)
		var bark := Color("b4744d") if palm else Color("895845")
		g.beam(last-Vector3.UP*0.004,next,w,bark.darkened(0.17 if i%2 else 0))
		if palm: g.box(next,Vector3(w*1.11,0.013,w*1.11),Color("664342"))
		last = next
	if palm:
		for i in 12:
			var angle := i*2.39996
			var dir := Vector3(cos(angle),0,sin(angle))
			var side := dir.cross(Vector3.UP)
			var reach := 0.39 if i%2 else 0.29
			var green := Color("65a643") if i%2 else Color("a4bf50")
			if kind=="royal": green = green.lerp(Color("147061"),0.36)
			var prev := last
			var wide := side*0.01
			for j in 5:
				var t := (j+1)*0.2
				var arch := (0.45 if i%2 else 0.57)*t-(0.70 if i%2 else 0.49)*t*t
				var end := last+dir*t*reach+Vector3.UP*arch
				var width := side*(0.004+sin(t*PI)*0.056)
				var tint := green.darkened(t*0.33)
				# Fold both sides down along the length of the leaf.
				for s: int in [-1,1]:
					var u := prev+wide*s-Vector3.UP*wide.length()*0.49
					var v := end+width*s-Vector3.UP*width.length()*0.49
					g.face(prev,end,v,u,tint if s>0 else tint.darkened(0.18))
					g.face(u,v,end,prev,tint.darkened(0.34))
				prev = end
				wide = width
			if i<4: _bulb(g,last+dir*0.041-Vector3.UP*0.027,0.034,0.037,Color("977137"))
	elif kind=="pine":
		for i in 5:
			_bulb(g,Vector3.UP*(0.25+i*0.13),0.29-i*0.043,0.28,Color("22605a").lightened(0.041*i),true)
	else:
		var tint := Color(CROWNS.get(kind,"77a74c"))
		for i in 5:
			var angle := i*TAU/5.0
			var branch := Vector3(cos(angle)*0.189,0.62+(i%3)*0.042,sin(angle)*0.189)
			g.beam(Vector3.UP*0.35,branch,0.044,Color("795048"))
			_bulb(g,branch,0.218,0.197,tint.darkened((i%3)*0.073))
		_bulb(g,Vector3.UP*0.787,0.293,0.219,tint.lightened(0.09))
		if kind=="citrus":
			for i in 11:
				_bulb(g,_ring(Vector3.ZERO,0.356,0.60+i%3*0.063,i*2.4),0.024,0.024,Color("ffa137"))
	return g.build(mat)

static func place(kind: String,parent: Node3D,mat: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = model(kind,mat)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(node)
	return node

static func fill(node: MultiMeshInstance3D,poses: Array) -> void:
	var m := node.multimesh
	if m.instance_count<poses.size():
		m.visible_instance_count = -1
		m.instance_count = poses.size()+8
	m.visible_instance_count = poses.size()
	for i in poses.size(): m.set_instance_transform(i,poses[i])

func add(key: Vector2i,kind: String,poses: Array) -> void:
	if not records.has(key): records[key] = []
	for pose: Transform3D in poses:
		var p := pose.origin-pose.basis.y*0.5
		var yaw := posmod(hash(Vector2i(p.x*10,p.z*10)),360)*PI/180
		var xf := Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*pose.basis.x.length()),p)
		records[key].append([kind,xf])
	dirty = true

func show_near(enabled: bool,eye: Vector3) -> void:
	if not host: return
	if not enabled:
		for node: MultiMeshInstance3D in batches.values(): node.hide()
		cell = Vector2i.MAX
		return
	var current := Vector2i(floori(eye.x/12),floori(eye.z/12))
	if not dirty and current==cell: return
	cell = current
	dirty = false
	var seen := {}
	for group: Array in records.values():
		for row: Array in group:
			var xf: Transform3D = row[1]
			if eye.distance_squared_to(xf.origin)>149*149: continue
			if not seen.has(row[0]): seen[row[0]] = []
			seen[row[0]].append(xf)
	for kind: String in seen:
		if not batches.has(kind): batches[kind] = place(kind,host,paint)
		fill(batches[kind],seen[kind])
	for kind: String in batches:
		batches[kind].visible = seen.has(kind)

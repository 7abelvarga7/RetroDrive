extends Node3D
const Route := preload("res://racing/courses.gd")
const Geo := preload("res://art/geometry.gd")
const Grove := preload("res://art/grove.gd")
const WHITE := Color("fff3db")
const STEEL := Color("343448")
const GLASS := Color("205178")
const LIGHT := Color("fff4bd28")
const SPECIES := ["royal","citrus","palm","leaf","jacaranda","pine","flame","banyan","coconut","leaf"]
var geo := Geo.new()
var rng := RandomNumberGenerator.new()
var route: Route
var accent: Color
var lamps := {}
var trees := {}
var lots: Array[Vector3] = []
var style := 0
var permanent := false
var marker: MeshInstance3D
var base_y := 0.0
var roofs: Node3D
var barriers := {}

func _solid(p: Vector2,angle: float,w: float,d: float) -> void:
	var xf := Transform2D(angle,p)
	var shape := Rect2(-w/2,-d/2,w,d)
	var box := (xf*shape).grow(2.4)
	var entry := [xf.affine_inverse(),shape]
	for x in range(floori(box.position.x/12),floori(box.end.x/12)+1):
		for z in range(floori(box.position.y/12),floori(box.end.y/12)+1):
			var k := Vector2i(x,z)
			if not barriers.has(k): barriers[k] = []
			barriers[k].append(entry)

func blocks(at: Vector2,radius: float) -> bool:
	var p := at-Vector2(position.x,position.z)
	var k := Vector2i((p/12).floor())
	if not barriers.has(k): return false
	for entry: Array in barriers[k]:
		var local: Vector2 = entry[0]*p
		var shape: Rect2 = entry[1]
		if local.distance_squared_to(local.clamp(shape.position,shape.end))<radius*radius: return true
	return false

static func xyz(p: Vector2,h := 0.0) -> Vector3:
	return Vector3(p.x,h,p.y)

func _surface(a: float,b: float,x: float,y: float,h: float,color: Color) -> void:
	var start := route.at(a)
	var end := route.at(b)
	var da := route.side(a)
	var db := route.side(b)
	geo.face(xyz(start+da*x,h),xyz(start+da*y,h),xyz(end+db*y,h),xyz(end+db*x,h),color)

func _block(p: Vector2,y: float,w: float,h: float,d: float,c: Color,angle := 0.0,taper := 1.0) -> void:
	geo.box(xyz(p,y+base_y),Vector3(w,h,d),c,Basis(Vector3.UP,-angle),Vector2.ONE*taper)
	if (permanent or h>1.55) and y-h*0.5<0.24 and y+h*0.5>0.34: _solid(p,angle,w,d)

func _start() -> void:
	var width := route.width
	var d := route.dir(0)
	var a := d.angle()
	var side := route.side(0)
	var p := route.at(0)
	var n := roundi(width*2.7)
	for i in n:
		for j in 3:
			var off := (i+0.5)*width*2/n-width
			_block(p+side*off+d*(j-1)*0.66,0.102,0.66,0.016,width*2/n,WHITE if (i+j)%2 else STEEL,a)
	for sign_id: int in [-1,1]:
		var post := p+side*(width+0.52)*sign_id
		_block(post,2.9,0.65,5.8,0.62,STEEL,a)
		_block(post,2.9,0.69,4.6,0.68,accent,a)
	_block(p,5.88,0.8,1.3,width*2+2,STEEL,a)
	_block(p,5.37,0.91,0.13,width*2+2,accent,a)
	for i in 9:
		_block(p+side*(i-4)*0.85,5.98,0.9,0.48,0.56,LIGHT if i%2 else accent,a)

func _rail(a: float,b: float,side: int,index: int) -> void:
	if permanent and side<0 and a<18: return
	var x := (route.width+0.48)*side
	var u := route.at(a)+route.side(a)*x
	var v := route.at(b)+route.side(b)*x
	var angle := (v-u).angle()
	if route.city<0:
		_block((u+v)/2,0.41,u.distance_to(v)+0.09,0.88,0.47,accent if index%4<2 else WHITE,angle,0.88)
		_block((u+v)/2,0.93,u.distance_to(v)+0.06,0.14,0.38,STEEL,angle)
	var bend := route.dir(a-9).angle_to(route.dir(a+9))
	if absf(bend)>0.26 and bend*side<0 and index%2==0:
		# Arrowboards on the outside of bends point towards the apex.
		var aim := -route.side(a)*side
		var forward := route.dir(a)
		var rot := forward.angle()
		_block(u,1.58,0.12,1.5,1.61,STEEL,rot)
		var mid := xyz(u-forward*0.12,1.58)
		for y in [-0.48,0.48]:
			geo.beam(mid-xyz(aim*0.33,y),mid+xyz(aim*0.33),0.19,LIGHT)
	elif index%16==(0 if side==1 else 8) and route.city<0:
		var head := u-route.side(a)*side*1.35
		_block(u,3.35,0.14,6.7,0.14,STEEL)
		geo.beam(xyz(u,6.64),xyz(head,6.64),0.17,STEEL)
		_block(head,6.5,1.29,0.19,0.56,LIGHT,angle)
		var cell := Vector2i((head/float(preload("res://world/daylight.gd").LIGHT_CELL)).floor())
		if not lamps.has(cell): lamps[cell] = []
		lamps[cell].append(xyz(head,5.8))
	elif index%10==3:
		_block(u,1.6,0.078,3.2,0.078,STEEL)
		_block(u+route.dir(a)*0.46,2.67,1,1.1,0.078,accent,angle)
		_block(u+route.dir(a)*0.46,2.45,1.04,0.18,0.105,WHITE,angle)

func _stand(p: Vector2,d: Vector2,n: Vector2) -> void:
	for row in 4:
		var c := p+n*(row-1.5)
		var h := 0.79+row*0.57
		_block(c,h/2,11,h,1,STEEL if row%2 else WHITE,d.angle())
		for j in 13:
			if rng.randf()<0.23: continue
			var seat := c+d*(j-6)*0.79
			_block(seat,h+0.42,0.46,0.84,0.48,[accent,WHITE,GLASS,Color("d65353"),Color("ffb03d")][rng.randi()%5],d.angle())
			_block(seat,h+0.98,0.32,0.34,0.32,Color("c68a66"))
	for x in [-5,5]: _block(p+d*x+n*1.72,2.6,0.22,5.2,0.22,STEEL)
	_block(p,5.28,12.2,0.29,5.4,accent,d.angle())

func _landmark(p: Vector2,a: float) -> void:
	var paint := WHITE.lerp(accent,rng.randf_range(0.13,0.72))
	var d := Vector2.from_angle(a)
	var n := -d.orthogonal()
	match style:
		0,4,8:
			var floors := rng.randi_range(2,5) if style!=0 else rng.randi_range(4,9)
			for i in floors:
				var level := 1.5+i*3.0
				_block(p,level,10,3,7,paint,a)
				_block(p,level+0.1,10.06,1.51,7.06,GLASS,a)
				for x in [-4,0,4]: _block(p+d*x,level,0.37,2.8,7.12,WHITE,a)
				_block(p,level+1.4,10.9,0.33,7.9,accent if i==0 else WHITE,a)
			if style==4: _block(p,floors*3+1,11,2,8,Color("a34840"),a,0.39)
			else: _block(p,floors*3+0.62,3,1.2,2,STEEL,a)
		1,5:
			_block(p,2,9,4,6,Color("b35445") if style==1 else Color("865540"),a)
			_block(p,4.87,10,1.95,7,STEEL,a,0.48)
			for x in [-2.9,0,2.9]:
				_block(p+d*x,1.56,2,3,6.1,WHITE,a)
				_block(p+d*x,1.52,1.72,2.8,6.22,GLASS,a)
			for m in 4: _block(p+n*4+d*m,0.62,0.96,1.25,1.1,Color("dfae63"),a)
		2:
			var h := rng.randf_range(4,18)
			for i in 5: _block(p,h*(i+0.5)/5,11-i,h*0.205,10-i,Color("bc5941").lightened(i%2*0.27),a+i*0.07,0.91)
		3:
			_block(p,4.6,5.5,9.2,5.5,WHITE,a,0.61)
			_block(p,9,7,1.4,7,accent,a)
			_block(p,10.42,7,1.54,7,GLASS,a,1.21)
			_block(p,11.44,8.7,0.5,8.7,WHITE,a)
			_block(p,13.43,0.12,3.9,0.12,STEEL)
			_block(p,15.51,0.29,0.28,0.28,LIGHT)
		6:
			for i in 3:
				for j in rng.randi_range(1,4):
					var bin := p+n*(i-1)*2.65
					_block(bin,1.27+j*2.56,10,2.53,2.6,[Color("c55641"),GLASS,accent,Color("469881")][rng.randi()%4],a)
					for x in [-4.7,4.7]: _block(bin+d*x,1.27+j*2.56,0.13,2.52,2.65,STEEL,a)
		7:
			# Illuminated midway wheels with hanging cars and angled supports.
			var center := xyz(p,9.7+base_y)
			for sign_id: int in [-1,1]:
				geo.beam(xyz(p+d*4*sign_id,base_y),center,0.49,accent)
			for i in 16:
				var v := Vector2.from_angle(i*TAU/16)*7
				var w := Vector2.from_angle((i+1)*TAU/16)*7
				var rim := center+xyz(d*v.x,v.y)
				geo.beam(center,rim,0.1,WHITE)
				geo.beam(rim,center+xyz(d*w.x,w.y),0.27,LIGHT)
				geo.box(rim-Vector3.UP*0.45,Vector3(1.13,1.09,1.28),accent if i%2 else GLASS)
		9:
			_block(p,10,1.48,20,1.48,WHITE,a,0.51)
			var hub := xyz(p,20+base_y)
			for i in 3:
				var v := Vector2.from_angle(i*TAU/3+a)*9
				geo.beam(hub,hub+xyz(d*v.x,v.y),0.49,WHITE)
			for i in 4:
				_block(p+d*(i-1.5)*2.5+n*3,1.04,2.35,0.23,4,GLASS,a)

func _free(p: Vector2,r: float) -> bool:
	if absf(p.x-10)<13+r and p.y<0: return false
	if not route.clear_of_road(p,r): return false
	for lot in lots:
		if p.distance_squared_to(Vector2(lot.x,lot.z))<(lot.y+r)*(lot.y+r): return false
	lots.append(xyz(p,r))
	return true

func _grounds() -> void:
	var area := route.bounds.grow(62 if permanent else 180)
	_block(area.get_center(),-0.18,area.size.x,0.32,area.size.y,Color(route.GROUND[style]))
	for i in range(0,int(route.total),17):
		for sign_id: int in [-1,1]:
			var n := route.side(i)*sign_id
			var d := route.dir(i)
			var p := route.at(i)+n*rng.randf_range(15.6,19.1)
			if i%119==0 and _free(p,6.3): _stand(p,d,n)
			var outskirts := route.at(i)+n*rng.randf_range(23,54)
			if i%34==0 and _free(outskirts,8.9): _landmark(outskirts,d.angle())
			if i%51==0 and _free(p,4):
				_block(p,1.44,5.4,2.9,4.4,WHITE,d.angle())
				_block(p,2.3,5.64,1.07,4.5,GLASS,d.angle())
				_block(p,3.44,6.2,1.18,5,accent,d.angle(),0.55)
			for j in 4:
				var at := route.at(i)+n*rng.randf_range(11,42)+d*rng.randf_range(-8,8)
				if not _free(at,2.4): continue
				var kind: String = SPECIES[style] if j!=2 else ("pine" if style==5 else "leaf")
				kind += ":"+str((j+i)%3)
				if not trees.has(kind): trees[kind] = []
				var size := rng.randf_range(4.5,9.1) if style!=2 else rng.randf_range(2.6,4.1)
				_solid(at,0.0,0.46,0.46)
				trees[kind].append(Transform3D(Basis(Vector3.UP,i*1.0).scaled(Vector3.ONE*size),xyz(at)))
			if i%34==0 and _free(p+n*2,2.5):
				for j in 5: _block(p+n*2+d*(j-2)*0.87,0.5,0.9,1,1.2,Color("529359"),d.angle(),0.74)

func build(g: Node,track: Route) -> void:
	route = track
	if track.competition:
		roofs = Node3D.new()
		add_child(roofs)
		roofs.visible = g.view.active
		accent = Color(route.ACCENT[route.index])
		rng.seed = 7510+route.index+route.scenery_seed*5303
		preload("res://racing/landscape.gd").new().build(self,g.street_material)
		return
	style = route.index%10
	accent = Color(route.ACCENT[style])
	rng.seed = 7510+style
	if route.city<0: _grounds()
	var w := route.width
	for i in route.points.size():
		var a := i*route.step
		var b := (i+1)*route.step
		if route.city<0:
			_surface(a,b,-w,w,0.026,Color("545365"))
			for j in [-1,1]:
				var lo := w-0.98 if j==1 else -w
				_surface(a,b,lo,lo+0.98,0.035,WHITE if i%4<2 else accent)
				_surface(a,b,(w-1.25)*j-0.07,(w-1.25)*j+0.07,0.039,WHITE)
			if i%6<2: _surface(a,b,-0.062,0.062,0.035,Color("c6bcc2"))
		if i%2==0:
			for side in [-1,1]: _rail(a,minf(route.total,b+route.step),side,i/2)
	_start()
	if permanent:
		# A single non-colliding timing marker follows the next sector.
		var sign := Geo.new()
		for j in [-1,1]:
			var edge: float = j*(w-0.7)
			sign.box(Vector3(0,1.1,edge),Vector3(0.22,2.1,0.22),Color("5af9c7"))
			for dx in [-2,0,2]:
				sign.beam(Vector3(dx-1,0.13,j*1.35),Vector3(dx,0.13,0),0.19,Color("65ffe5"))
		marker = MeshInstance3D.new()
		marker.mesh = sign.build(g.street_material)
		marker.hide()
		add_child(marker)
		_block(Vector2(10,-8),0.015,13.7,0.04,3,Color("515366"))
		_block(Vector2(5,-145),0.019,26,0.045,19,Color("797381"))
		for i in 5: _block(Vector2(-5+i*3.4,-143),0.05,0.12,0.012,6.1,WHITE)
	var mesh := MeshInstance3D.new()
	mesh.mesh = geo.build(g.street_material)
	add_child(mesh)
	geo = null
	for kind: String in trees:
		Grove.fill(Grove.place(kind,self,g.street_material),trees[kind])
	trees.clear()

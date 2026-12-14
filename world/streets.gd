extends RefCounted
# One map of actual street footprints for driving, planting, crossings and the atlas.
const Terrain := preload("res://world/terrain.gd")
const Geometry := preload("res://art/geometry.gd")
const CREAM := Color("ffe8b9")
const INK := Color("34324c")
const ASPHALT := Color("655d6d")
const BULB := Color(1,0.86,0.56,0.15)
var roads: Array[Rect2] = []
var index := {}
var sections := {}
var lamps: Array[Vector3] = []

func _init(districts: Array,bridges: Array,prison: Rect2) -> void:
	for b: Rect2 in bridges:
		if b.position.x==261:
			_add(Vector2(269.5,0),17,false,16,"bridge")
			_add(Vector2(309,0),22,false,16,"bridge")
		else:
			_add(b.get_center(),maxf(b.size.x,b.size.y),b.size.y>b.size.x,minf(b.size.x,b.size.y),"bridge")
	for id in range(1,5):
		var c: Vector2 = districts[id].center
		var r: Vector2 = districts[id].extent
		for n in [-128,0,128]:
			_add(c+Vector2(0,n),r.x*2,false,16 if n==0 else 12,"trail" if id in [2,4] else "city")
			_add(c+Vector2(n,0),r.y*2,true,12,"trail" if id==4 else "city")
	for z in [-706,-330]: _add(Vector2(50,z),600,false,28,"strip")
	_add(Vector2(-576,-174),380,false,19,"strip")
	_add(prison.get_center()-Vector2(12,0),136,false,12,"service")
	for c: Vector2 in Terrain.towns.values():
		for n in [-55,0,55]:
			_add(c+Vector2(0,n),122,false,10,"market")
			_add(c+Vector2(n,0),122,true,10,"market")
	# Markings and fixtures are decided after both arms of each junction exist.
	for bucket: Array in sections.values():
		for row: Array in bucket:
			var p: Vector2 = row[0]
			var side: Vector2 = row[1].orthogonal()
			var half: float = row[2]
			var number: int = row[3]
			var type: String = row[4]
			var j: int = row[5]
			var crossing := on_grid(p,1.8,number) or Terrain.road_distance(p)<8.5
			row.append(crossing)
			var pole := p+side*(half-0.48 if type=="bridge" else half+0.6)*(-1 if (j/7)%2 else 1)
			if j%7!=2 or type=="strip" or crossing or on_grid(pole,1.0,number) or Terrain.road_distance(pole)<7.2:
				pole = Vector2.INF
			if pole.is_finite():
				lamps.append(Vector3(pole.x,4.25,pole.y))
			row.append(pole)

func _add(p: Vector2,length: float,vertical: bool,width: float,type: String) -> void:
	var axis := Vector2.DOWN if vertical else Vector2.RIGHT
	var span := axis*length+axis.orthogonal().abs()*width
	var rect := Rect2(p-span/2,span)
	var number := roads.size()
	roads.append(rect)
	var lo := Vector2i(((rect.position-Vector2.ONE*14)/32).floor())
	var hi := Vector2i(((rect.end+Vector2.ONE*14)/32).floor())
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var k := Vector2i(x,z)
			if not index.has(k): index[k] = []
			index[k].append(number)
	var count := ceili(length/4)
	for i in count:
		var a := p+axis*length*((i+0.5)/count-0.5)
		var key := Vector2i((a/128).floor())
		if not sections.has(key): sections[key] = []
		sections[key].append([a,axis,width/2,number,type,i,length/count])

func on_grid(p: Vector2,margin := 0.0,omit := -1) -> bool:
	var k := Vector2i((p/32).floor())
	if index.has(k):
		for id: int in index[k]:
			if id!=omit and roads[id].grow(margin).has_point(p): return true
	return false

func _paint(g: Geometry,p: Vector2,t: Vector2,h: float,length: float,width: float,col: Color) -> void:
	var a := Vector3(p.x,h,p.y)
	var u := Vector3(t.x,0,t.y)*length*0.5
	var v := Vector3(-t.y,0,t.x)*width*0.5
	g.face(a-u+v,a+u+v,a+u-v,a-u-v,col)

static func lamp(g: Geometry,p: Vector2,side: Vector2,y := 0.0) -> void:
	var a := Vector3(p.x,y,p.y)
	var arm := Vector3(side.x,0,side.y)
	g.box(a+Vector3.UP*2.28,Vector3(0.17,4.56,0.17),INK)
	g.box(a+Vector3.UP*0.33,Vector3(0.34,0.66,0.34),Color("615771"))
	g.beam(a+Vector3.UP*4.49,a+arm*1.46+Vector3.UP*4.49,0.15,INK)
	g.box(a+Vector3.UP*4.36+arm*1.3,Vector3(0.58,0.22,0.58),BULB)

# A low, painted traffic circle ties the six arms at South Light together.
# Nothing protrudes into the coastal spline or the bus route.
func _south_light(g: Geometry,center: Vector2) -> void:
	var asphalt := Color("655d6d")
	var hub := Vector3(center.x,0,center.y)
	for i in 48:
		var a := Vector3(cos(i*TAU/48),0,sin(i*TAU/48))
		var b := Vector3(cos((i+1)*TAU/48),0,sin((i+1)*TAU/48))
		var base := hub+Vector3.UP*0.026
		g.face(base,base+b*15.3,base+a*15.3,base,Color("e7d4ae"))
		base = hub+Vector3.UP*0.144
		g.face(base,base+b*12.8,base+a*12.8,base,asphalt)
		base += Vector3.UP*0.014
		g.face(base,base+b*3.75,base+a*3.75,base,Color("a88069"))
		g.face(base+a*3.75,base+b*3.75,base+b*4.2,base+a*4.2,CREAM if i%4<2 else Color("f5b553"))
		if i%3!=0:
			g.face(base+a*8.21,base+b*8.21,base+b*8.42,base+a*8.42,CREAM)
	for i in 4:
		var radial := Vector2.from_angle(PI*(0.25+i*0.5))
		var heading := radial.orthogonal()
		var at := center+radial*6.16
		_paint(g,at,heading,0.169,2.4,0.3,CREAM)
		for side: float in [-1,1]:
			var wing := (heading+radial*side*0.72).normalized()
			_paint(g,at+heading*1.22-wing*0.58,wing,0.177,1.26,0.28,CREAM)

func bake(key: Vector2i,g: Geometry,poses: Array) -> void:
	var junction: Vector2 = Terrain.towns["SOUTH LIGHT"]
	if Vector2i((junction/128).floor())==key: _south_light(g,junction)
	for row: Array in sections.get(key,[]):
		var p: Vector2 = row[0]
		var t: Vector2 = row[1]
		var side := t.orthogonal()
		var half: float = row[2]
		var id: int = row[3]
		var type: String = row[4]
		var j: int = row[5]
		var length: float = row[6]
		var crossing: bool = row[7]
		var pole: Vector2 = row[8]
		var trail := type=="trail"
		var runway := type=="strip"
		var bridge := type=="bridge" or not Terrain.dry(p)
		var y := 0.031 if runway else (0.046 if t.y else 0.039)
		var color := Color("b38a65") if trail else (Color("706d7b") if runway else ASPHALT)
		_paint(g,p,t,y,length,half*2,color)
		# Continue sidewalks beneath the junction. The asphalt masks the
		# interior and the two perpendicular strips meet at all four corners.
		var cells := ceili(roads[id].get_area()/(half*2*4))
		var threshold := mini(j,cells-1-j)
		if runway:
			_paint(g,p,t,0.016,length+(8.0 if threshold==0 else 0.01),2*half+3.8,Color("a69d8b"))
			if threshold==0:
				var into := t if j==0 else -t
				for wing: float in [-1,1]:
					var chevron := (into+side*wing*2.3).normalized()
					_paint(g,p-into*3.65+side*wing*2,chevron,0.027,4.4,0.38,Color("ffcb69"))
		elif not bridge:
			var end := threshold==0
			var walk := Color("e1be8b") if trail else Color("dfccb4")
			_paint(g,p,t,0.019 if t.y else 0.015,length+(5.2 if end else 0.01),2*half+5.27,walk)
		if pole.is_finite(): lamp(g,pole,(p-pole).normalized())
		if not crossing and not bridge and not runway and type!="market" and j%14==5:
			var post := p-side*(half+2.92)
			var next := post+t*length*7.0
			if _clear(post) and _clear(next) and _clear(post.lerp(next,0.5)) and roads[id].grow(4).has_point(next):
				_utility(g,post,next,side)
		if crossing: continue
		var stop := not runway and (on_grid(p+t*length,1.8,id) or on_grid(p-t*length,1.8,id))
		if stop and not bridge:
			var count := floori((half*2-1.0)/0.85)
			for k in count:
				_paint(g,p+side*((k-(count-1)*0.5)*0.85),t,y+0.012,2.0,0.41,CREAM)
		elif not trail and (j%2==0 if runway else (j%2==0 or half>=8)):
			if half>=8 and not runway:
				for s: float in [-0.17,0.17]: _paint(g,p+side*s,t,y+0.013,length,0.12,Color("ffc253"))
				if j%2==0:
					for s: float in [-4,4]: _paint(g,p+side*s,t,y+0.012,3,0.13,CREAM)
			else:
				_paint(g,p,t,y+0.012,3.6,0.51 if runway else 0.16,CREAM if runway else Color("ffca68"))
		for sign_x: float in [-1,1]:
			var normal := side*sign_x
			var edge := p+normal*half
			if on_grid(edge,1.8,id) or Terrain.road_distance(edge)<8.3: continue
			if bridge:
				_paint(g,edge-normal*0.36,t,y+0.008,length,0.13,CREAM)
				var a := Vector3(edge.x,0,edge.y)
				var along := Vector3(t.x,0,t.y)
				g.box(a-Vector3.UP*0.15,along*length+Vector3(0.25,0.38,0.25),Color("71677b"))
				g.box(a+Vector3.UP*0.37,Vector3(0.24,0.84,0.24),INK)
				g.beam(a+Vector3.UP*0.69-along*length/2,a+Vector3.UP*0.69+along*length/2,0.14,CREAM)
				g.box(a+Vector3.UP*0.82,Vector3(0.22,0.14,0.22),BULB)
			elif runway:
				_paint(g,edge-normal*0.95,t,y+0.01,length,0.22,CREAM)
				if j%3==0: g.box(Vector3(edge.x,0.12,edge.y),Vector3(0.4,0.24,0.4),BULB)
				if threshold in [3,4,5]:
					for k in floori((half-3.0)/1.5):
						_paint(g,p+normal*(2.5+1.5*k),t,y+0.01,length,0.75,CREAM)
				elif threshold in [11,12,13,21,22]:
					_paint(g,p+normal*half*0.53,t,y+0.011,length,1.65 if threshold<14 else 0.83,CREAM)
			else:
				_paint(g,edge-normal*0.18,t,y+0.008,length,0.13,CREAM)
				if on_grid(edge+normal*1.4,1.85,id) or Terrain.road_distance(edge+normal*1.4)<8.4: continue
				var foot := edge+normal*1.32
				_paint(g,foot,t,0.028,length,2.62,Color("e1be8b") if trail else Color("dfccb4"))
				_paint(g,edge+normal*0.16,t,0.035,length,0.3,Color("fff0ca"))
				if j%2: _paint(g,foot+t*1.95,t,0.037,0.065,2.5,Color("b6a395"))
				if stop:
					var approach := 1.0 if on_grid(p+t*length,1.8,id) else -1.0
					if sign_x==approach: continue
					var post := edge+normal*0.67
					g.box(Vector3(post.x,1,post.y),Vector3(0.09,2,0.09),INK)
					g.box(Vector3(post.x,1.91,post.y),Vector3(0.65,0.65,0.1),Color("ed433e"),Basis(Vector3.UP,atan2(t.x,t.y))*Basis(Vector3.BACK,PI/4))
				elif j%4==1:
					poses.append([edge+normal*3.7,0.98,Terrain.tree_kind(Terrain.zone(p),j+id)])
				elif j%5==1:
					var hydrant := Vector3(edge.x,0.49,edge.y)+Vector3(normal.x,0,normal.y)*0.46
					g.box(hydrant,Vector3(0.33,0.92,0.33),Color("e94c44"))
					g.box(hydrant,Vector3(0.64,0.21,0.35),Color("c53943"))
					g.box(hydrant+Vector3.UP*0.47,Vector3(0.4,0.12,0.4),CREAM)

func _clear(p: Vector2) -> bool:
	return not on_grid(p,0.6) and Terrain.dry(p) and Terrain.road_distance(p)>7.1

func _utility(g: Geometry,p: Vector2,q: Vector2,side: Vector2) -> void:
	var u := Vector3(side.x,0,side.y)
	var a := Vector3(p.x,5.66,p.y)
	var b := Vector3(q.x,5.66,q.y)
	for end in [a,b]:
		g.box(end-Vector3.UP*2.71,Vector3(0.22,5.9,0.22),Color("794b44"))
		g.beam(end-u*0.76,end+u*0.76,0.12,Color("cb9259"))
	for offset: float in [-0.56,0.56]:
		var start := a+u*offset
		var middle := (a+b)*0.5+u*offset-Vector3.UP*0.67
		g.beam(start,middle,0.105,INK)
		g.beam(middle,b+u*offset,0.105,INK)

# Join the spline shoulders with the same edge normals as the carriageway.
# Taper to gravel in the passes. Stop the trim before each intersecting road.
func shoulder(g: Geometry,path: PackedVector2Array,i: int,id: int,mountain: bool,h: float,junction: bool) -> void:
	var a := path[i-1]
	var b := path[i]
	var u := Terrain._edge(path,i-1)
	var v := Terrain._edge(path,i)
	var mid := (a+b)*0.5
	var market := not Terrain.town(mid,94).is_empty()
	var width := 8.75 if market else (7.58 if mountain else 7.28)
	var color := Color("e7d4ae") if market else (Color("cfa777") if mountain else Color("b9ae96"))
	for side: float in [-1,1]:
		var p := mid+(u+v)*side*width*0.5
		if not Terrain.dry(p): continue
		var l := minf(side*width,side*6.38)
		var r := maxf(side*width,side*6.38)
		g.face(Vector3(a.x+u.x*l,0.023,a.y+u.y*l),Vector3(b.x+v.x*l,0.023,b.y+v.y*l),
			Vector3(b.x+v.x*r,0.023,b.y+v.y*r),Vector3(a.x+u.x*r,0.023,a.y+u.y*r),color)
		if i%3==0 and market and not junction and not on_grid(p,3.0) and Terrain.road_distance(p,id,i)>8.35:
			_paint(g,a+u*side*7.55,u,0.036,2.28,0.09,Color("bca891"))
	if junction: return
	# Restrict the yield marking to the approaching lane at a fork.
	for step in [-1,1]:
		var k := clampi(i+int(step),0,path.size()-1)
		if Terrain.road_distance(path[k],id,k)>9.0: continue
		var dir: Vector2 = (b-a).normalized()*step
		var sign_at := mid-dir.orthogonal()*(width+0.48)
		if on_grid(sign_at,1.0) or Terrain.road_distance(sign_at)<7 or not Terrain.dry(sign_at): continue
		_paint(g,mid-dir.orthogonal()*2.9,dir,h+0.021,0.26,4.85,CREAM)
		var base := Vector3(sign_at.x,0,sign_at.y)
		var rotation := Basis(Vector3.UP,atan2(dir.x,dir.y))*Basis(Vector3.BACK,PI/4)
		g.box(base+Vector3.UP,Vector3(0.11,2,0.11),INK)
		g.box(base+Vector3.UP*2,Vector3(0.96,0.96,0.1),INK,rotation)
		g.box(base+Vector3.UP*2,Vector3(0.79,0.79,0.14),Color("ffbc42"),rotation)

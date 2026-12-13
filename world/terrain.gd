extends RefCounted
# A read-only atlas supplies the same shoreline to the renderer, map and physics.
# Only the active cells contain triangles. A vertex always belongs to the world grid.
const Geometry := preload("res://art/geometry.gd")
const HALF := Vector2(4096,3072)
const LIMIT := HALF-Vector2(48,48)
const SIZE := Vector2i(2048,1536)
const SEA := -0.23
const STEP := 4
const COLORS := [Color("307c89"),Color("8eb25b"),Color("788f46"),Color("a4ab73"),Color("518562"),Color("9ac963")]
const CORE := [Rect2(),Rect2(320,-224,512,448),Rect2(-832,-224,512,448),Rect2(-270,-768,640,512),Rect2(-270,-1352,640,504)]
static var zones := Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_R8)
static var shore := Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_R8)
static var chart := Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGB8)
static var grades := Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_R8)
static var foothills: Image
static var relief: Image
static var routes: Array[PackedVector2Array] = []
static var towns := {}
static var sections := {}
static var nearby := {}
static var noise := FastNoiseLite.new()

static func river(x: float) -> float:
	if x< -600:
		var bend := 63.0+21*sin(x*0.016+1.06)+10*sin(x*0.041)
		return lerpf(bend,66.0+24.0*sin(x*0.02625),smoothstep(-920,-800,x))
	var f := smoothstep(-600,-435,x)
	return lerpf(66.0+24.0*sin(x*0.02625),69.0+19.0*cos(0.017*x)+11*sin(0.031*x+1.31),f)

static func width(x: float) -> float:
	return 16+3*sin(x*0.043)+10*smoothstep(840,1070,absf(x))

static func _static_init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/archipelago.json"))
	noise.seed = 4069
	noise.frequency = 0.009
	noise.fractal_octaves = 3
	chart.fill(COLORS[0])
	for row: Array in data.islands:
		var pts := _curve(row[1],true)
		for i in pts.size():
			var p := pts[i]
			var wave := 6.0 if p.length()<900 else 26.0
			pts[i] += Vector2(noise.get_noise_2dv(p*1.9),noise.get_noise_2dv(p*1.9+Vector2(440,90)))*wave
		_fill(pts,row[0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 956
	for row: Array in data.keys:
		for k in 13:
			var center := Vector2(row[0]+row[2]*rng.randf_range(-1,1),row[1]+row[3]*rng.randf_range(-1,1))
			var pts := PackedVector2Array()
			var radius := rng.randf_range(12,69)
			var angle := rng.randf_range(-1,1)
			for i in 18:
				pts.append(center+(Vector2.from_angle(i*TAU/18)*Vector2(1,0.51)).rotated(angle)*radius*rng.randf_range(0.72,1.24))
			if absf(center.x)>350 or absf(center.y)>296: _fill(pts,5)
	for side in [-1,1]:
		var bank := PackedVector2Array()
		for x in range(-1216,-264,4):
			bank.append(Vector2(x,side*river(x*side)-width(x*side)))
		for x in range(-268,-1220,-4):
			bank.append(Vector2(x,side*river(x*side)+width(x*side)))
		_fill(bank,0)
	for name: String in data.towns:
		var pair: Array = data.towns[name]
		var p := Vector2(pair[0],pair[1])
		towns[name] = p
		_level(p,24)
	for row: Array in data.routes:
		var path := _curve(row,false)
		routes.append(path)
		for i in path.size():
			_level(path[i],6)
			if i==0: continue
			var a := path[i-1]
			var b := path[i]
			var key := Vector2i(((a+b)/256).floor())
			if not sections.has(key): sections[key] = []
			var segment := [routes.size()-1,i]
			sections[key].append(segment)
			for x in range(floori((minf(a.x,b.x)-15)/32),floori((maxf(a.x,b.x)+15)/32)+1):
				for y in range(floori((minf(a.y,b.y)-15)/32),floori((maxf(a.y,b.y)+15)/32)+1):
					var k := Vector2i(x,y)
					if not nearby.has(k): nearby[k] = []
					nearby[k].append([a,b])
	relief = shore.duplicate()
	_blur(relief,16)
	foothills = grades.duplicate()
	_blur(foothills,32)
	_blur(grades,8)
	_blur(shore,4)
	_cartography()

static func _cartography() -> void:
	# Contours and shallows are baked once. The rotating minimap draws one texture.
	for y in range(1,SIZE.y-1,4):
		for x in range(1,SIZE.x-1,4):
			var q := Vector2i(x,y)
			var id := zones.get_pixelv(q).r8
			var color: Color = COLORS[id]
			if id==0:
				var tide := relief.get_pixelv(q).r
				if tide<0.03: continue
				color = color.lerp(Color("41b7ae"),smoothstep(0,0.53,tide))
			else:
				var h := _vertex(q)
				if h>5:
					color = color.lerp(Color("f8e3af"),minf(0.86,floorf(h/6)*0.105))
				elif shore.get_pixelv(q).r<0.82: color = Color("edc588")
				else: continue
			chart.fill_rect(Rect2i(q-Vector2i.ONE,Vector2i.ONE*4),color)
	for width_px in [5,3]:
		for path: PackedVector2Array in routes:
			for p: Vector2 in path:
				var q := Vector2i(((p+HALF)/STEP).round())
				chart.fill_rect(Rect2i(q-Vector2i.ONE*(width_px/2),Vector2i.ONE*width_px),Color("59516a") if width_px==5 else Color("f8dfad"))

static func _blur(img: Image,factor: int) -> void:
	img.resize(SIZE.x/factor,SIZE.y/factor,Image.INTERPOLATE_TRILINEAR)
	img.resize(SIZE.x,SIZE.y,Image.INTERPOLATE_BILINEAR)

static func _level(p: Vector2,r: int) -> void:
	grades.fill_rect(Rect2i(Vector2i((p+HALF)/STEP)-Vector2i.ONE*r,Vector2i.ONE*(2*r+1)),Color.WHITE)

static func _curve(row: Array,loop: bool) -> PackedVector2Array:
	var knots := PackedVector2Array()
	for pair: Array in row: knots.append(Vector2(pair[0],pair[1]))
	var result := PackedVector2Array()
	var n := knots.size()
	for i in range(n if loop else n-1):
		var a := knots[i]
		var b := knots[(i+1)%n]
		var start := knots[i-1] if loop or i>0 else a
		var finish := knots[(i+2)%n] if loop or i+2<n else b
		var count := ceili(a.distance_to(b)/(9 if loop else 3.5))
		for j in count:
			result.append(a.cubic_interpolate(b,start,finish,float(j)/count))
	if not loop: result.append(knots[-1])
	return result

# Scan convert concave outlines, including tidal inlets and negative lake rings.
static func _fill(points: PackedVector2Array,id: int) -> void:
	var rows := {}
	for i in points.size():
		var a := (points[i-1]+HALF)/STEP
		var b := (points[i]+HALF)/STEP
		for y in range(ceili(minf(a.y,b.y)),ceili(maxf(a.y,b.y))):
			if not rows.has(y): rows[y] = []
			rows[y].append(ceili(lerpf(a.x,b.x,(y-a.y)/(b.y-a.y))))
	for y: int in rows:
		var cuts: Array = rows[y]
		cuts.sort()
		for j in range(1,cuts.size(),2):
			var span := Rect2i(cuts[j-1],y,cuts[j]-cuts[j-1],1)
			if span.size.x==0: continue
			zones.fill_rect(span,Color8(id,0,0))
			shore.fill_rect(span,Color.WHITE if id else Color.BLACK)
			chart.fill_rect(span,COLORS[id])

static func road_distance(p: Vector2) -> float:
	var best := 225.0
	var key := Vector2i((p/32).floor())
	if nearby.has(key):
		for row: Array in nearby[key]:
			best = minf(best,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,row[0],row[1])))
	return sqrt(best)

static func town(p: Vector2,reach := 145.0) -> String:
	if absf(p.x)<290 and absf(p.y)<540: return ""
	for name: String in towns:
		if p.distance_squared_to(towns[name]) < reach*reach: return name
	return ""

static func street(p: Vector2) -> bool:
	var name := town(p,91)
	if name.is_empty(): return false
	var d: Vector2 = (p-towns[name]).abs()
	return maxf(d.x,d.y)<61 and (minf(d.x,d.y)<5.0 or minf(absf(d.x-55),absf(d.y-55))<5.0)

static func zone(p: Vector2) -> int:
	if absf(p.x)>=HALF.x-8 or absf(p.y)>=HALF.y-8: return 0
	return zones.get_pixelv(Vector2i(((p+HALF)/STEP).round())).r8

static func _vertex(q: Vector2i) -> float:
	var id := zones.get_pixelv(q).r8
	if not id: return SEA*2
	var p := Vector2(q*STEP)-HALF
	var edge := smoothstep(0.45,0.98,relief.get_pixelv(q).r)
	var grade := 1.0-smoothstep(0.015,0.50,grades.get_pixelv(q).r)
	var t := 1.0
	if id<5:
		var core: Rect2 = CORE[id]
		t = smoothstep(8,124,p.distance_to(p.clamp(core.position,core.end)))
		if id==4:
			if p.x>400 and p.y>-1300: return 0
			# Forested ridges between the established rally roads.
			var dx := absf(wrapf(p.x-50,-64,64))
			var dz := absf(wrapf(p.y+1100,-64,64))
			t = maxf(t,0.26*smoothstep(13,63,minf(dx,dz))*smoothstep(920,1010,-p.y))
	if t==0 or grade==0 or edge==0: return 0
	var n := noise.get_noise_2dv(p*0.42)
	var hills := (0.56+0.5*n+noise.get_noise_2dv(p*1.5)*0.09)
	var amplitude: float = [0,24,5,14,96,10][id]
	var level := t*edge*amplitude*hills*hills
	# Keep the graded shoulder drivable where the pass cuts into the ridge.
	var pass_height := 1.0-smoothstep(0.0,0.29,foothills.get_pixelv(q).r)
	return grade*lerpf(minf(level,6),level,pass_height*grade)

static func sample(p: Vector2) -> float:
	if absf(p.x)>HALF.x-8 or absf(p.y)>HALF.y-8: return SEA*2
	if absf(p.x)<270 and p.y>-176 and p.y<215: return SEA*2
	var uv := (p+HALF)/STEP
	var q := Vector2i(uv)
	var f := uv-Vector2(q)
	var x := _vertex(q+Vector2i.RIGHT)
	var z := _vertex(q+Vector2i.DOWN)
	if f.x+f.y<=1: return _vertex(q)*(1-f.x-f.y)+x*f.x+z*f.y
	return _vertex(q+Vector2i.ONE)*(f.x+f.y-1)+x*(1-f.y)+z*(1-f.x)

static func height(p: Vector2) -> float:
	return maxf(0,sample(p))

static func deck(p: Vector2) -> float:
	if absf(p.x)>=HALF.x-8 or absf(p.y)>=HALF.y-8: return 0.0
	var uv := (p+HALF)/STEP
	var q := Vector2i(uv)
	var f := uv-Vector2(q)
	var north := lerpf(relief.get_pixelv(q).r,relief.get_pixelv(q+Vector2i.RIGHT).r,f.x)
	var south := lerpf(relief.get_pixelv(q+Vector2i.DOWN).r,relief.get_pixelv(q+Vector2i.ONE).r,f.x)
	return 3.7*(1.0-smoothstep(0.04,0.48,lerpf(north,south,f.y)))

static func floor_level(p: Vector2) -> float:
	var base := height(p)
	if base>0 or not nearby.has(Vector2i((p/32).floor())): return base
	if road_distance(p)>6.4: return base
	return deck(p)

static func dry(p: Vector2) -> bool:
	return sample(p)>=SEA

static func bake(key: Vector2i,geo: Geometry,poses: Array) -> void:
	var origin := key*32+SIZE/2
	if origin.x<0 or origin.y<0 or origin.x+32>=SIZE.x or origin.y+32>=SIZE.y: return
	# No land or roads are needed in cells wholly inside the original town.
	if key in [Vector2i(0,0),Vector2i(-1,0),Vector2i(-1,-1),Vector2i(0,-1)]: return
	var start := geo.points.size()
	for y in 33:
		for x in 33:
			var q := origin+Vector2i(x,y)
			var p := Vector2(q*STEP)-HALF
			var level := _vertex(q)
			geo.points.append(Vector3(p.x,level,p.y))
			var color := Color("f4d28e")
			if level>=0:
				var biome := zones.get_pixelv(q).r8
				var beach := smoothstep(0.58,0.96,shore.get_pixelv(q).r)
				var tint: Color = COLORS[biome]
				if biome==2: color = Color("998747")
				if biome==4:
					color = Color("a9a291")
					tint = tint.lerp(Color("c3ba95"),smoothstep(21,52,level))
				tint = tint.lightened(0.11+0.11*noise.get_noise_2dv(p*2))
				color = color.lerp(tint,beach)
			geo.colors.append(color)
			geo.normals.append(Vector3.UP)
			if x==0 or y==0: continue
			var a := geo.points.size()-2
			var A := geo.points[a]
			var B := geo.points[a+1]
			var C := geo.points[a-32]
			var D := geo.points[a-33]
			if maxf(maxf(A.y,B.y),maxf(C.y,D.y))<SEA: continue
			geo.indices.append_array(PackedInt32Array([a,a-32,a+1,a,a-33,a-32]))
			geo.normals[a] = (B-A).cross(C-A).normalized()
	if geo.indices.is_empty():
		geo.points.resize(start)
		geo.normals.resize(start)
		geo.colors.resize(start)
	else:
		_grove(key,geo,poses)
	if sections.has(key):
		for pair: Array in sections[key]: _pave(geo,routes[pair[0]],pair[1],pair[0])

static func _grove(key: Vector2i,geo: Geometry,poses: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 81667+key.x*113+key.y
	for i in 172:
		var p := Vector2(key)*128+Vector2(rng.randf(),rng.randf())*128
		var id := zone(p)
		if id==0 or (id<5 and CORE[id].grow(6).has_point(p)): continue
		if id==4 and p.x>400 and p.y>-1300: continue
		if grades.get_pixelv(Vector2i((p+HALF)/STEP)).r>0.24 or road_distance(p)<8: continue
		var level := sample(p)
		if level<0: continue
		var scale := rng.randf_range(0.5,1.65)
		var field := noise.get_noise_2dv(p*1.4)
		if i<85 and field> -0.23 and level<48:
			poses.append([p,scale,id])
		elif i<128:
			var rock := level>27 or field< -0.24
			var color := Color("998e84") if rock else Color("5d953c")
			if id==2: color = Color("a5b245")
			geo.box(Vector3(p.x,level,p.y),Vector3(1.8,1.35,1.55)*scale,color,Basis(Vector3.UP,i),Vector2(0.48,0.54))

static func _edge(path: PackedVector2Array,i: int) -> Vector2:
	return (path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized().orthogonal()

static func _pave(geo: Geometry,path: PackedVector2Array,i: int,id: int) -> void:
	var a := path[i-1]
	var b := path[i]
	var u := _edge(path,i-1)
	var v := _edge(path,i)
	var y := 0.072+id*0.004
	var bridge := not dry(a)
	var rise := deck(a)
	var end := deck(b)
	var paint := Color("837a88") if bridge else Color("605b6a")
	if id in [6,7] and not bridge: paint = Color("b58c65")
	for row in [[-6.4,6.4,paint],[-5.66,-5.49,Color("fff1be")],[5.49,5.66,Color("fff1be")],[-0.10,0.10,Color("ffc759")]]:
		if i%3==0 and row[0]==-0.10: continue
		var h := y if row[0]==-6.4 else y+0.016
		var c: Vector2 = a+u*row[0]
		var d: Vector2 = b+v*row[0]
		var e: Vector2 = b+v*row[1]
		var f: Vector2 = a+u*row[1]
		geo.face(Vector3(c.x,h+rise,c.y),Vector3(d.x,h+end,d.y),Vector3(e.x,h+end,e.y),Vector3(f.x,h+rise,f.y),row[2])
	if bridge:
		for sign_x: float in [-6.18,6.18]:
			var c := a+u*sign_x
			var d := b+v*sign_x
			geo.beam(Vector3(c.x,0.62+rise,c.y),Vector3(d.x,0.62+end,d.y),0.15,Color("d4c6ae"))
			geo.beam(Vector3(c.x,rise-0.17,c.y),Vector3(d.x,end-0.17,d.y),0.4,Color("71687a"))
			if i%3==0:
				geo.box(Vector3(c.x,rise*0.5-0.31,c.y),Vector3(0.48,2+rise,0.48),Color("736878"))
				geo.box(Vector3(c.x,rise+0.73,c.y),Vector3(0.26,0.14,0.26),Color(1,0.68,0.19,0.34))
	elif i%5==0 and town(a,95).is_empty():
		var verge := a+u*(7.5 if i%2==0 else -7.5)
		geo.box(Vector3(verge.x,0.52,verge.y),Vector3(0.14,1.04,0.14),Color("fcf2da"))
		geo.box(Vector3(verge.x,0.89,verge.y),Vector3(0.16,0.21,0.16),Color("ff765d"))
		if i%15==0:
			var at := verge+u*signf((verge-a).dot(u))*3.6
			geo.box(Vector3(at.x,0.62,at.y),Vector3(2.4,1.4,1.8),Color("517941"),Basis(Vector3.UP,i),Vector2(0.53,0.36))

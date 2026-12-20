extends RefCounted
# A read-only atlas supplies the same shoreline to the renderer, map and physics.
# Only the active cells contain triangles. A vertex always belongs to the world grid.
const Geometry := preload("res://art/geometry.gd")
const HALF := Vector2(4096,3072)
const Heartland := preload("res://world/heartland.gd")
const LIMIT := Heartland.HALF-Vector2(48,48)
static var frontier := Heartland.new()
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
static var slopes := PackedFloat32Array()
static var routes: Array[PackedVector2Array] = []
static var towns := {}
static var sections := {}
static var nearby := {}
static var docks: Array[Dictionary] = []
static var dock_cells := {}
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
	var road_segments: Array[Array] = []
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
			# Adjacent lookup cells share the same immutable deck geometry.
			var span := [a,b,routes.size()-1,i]
			road_segments.append(span)
			sections[key].append(segment)
			for x in range(floori((minf(a.x,b.x)-15)/32),floori((maxf(a.x,b.x)+15)/32)+1):
				for y in range(floori((minf(a.y,b.y)-15)/32),floori((maxf(a.y,b.y)+15)/32)+1):
					var k := Vector2i(x,y)
					if not nearby.has(k): nearby[k] = []
					nearby[k].append(span)
	relief = shore.duplicate()
	_blur(relief,16)
	foothills = grades.duplicate()
	_blur(foothills,32)
	_blur(grades,8)
	# Remove grid-aligned corners in the coverage field before intersecting
	# the land triangles with the water plane. Sampling and physics share it.
	_blur(shore,4)
	_blur(shore,2)
	_grade_hills()
	# Index exactly the two triangles used by _pave. An arch has one elevation
	# across its width, even where the coastline changes abruptly underneath.
	for row: Array in road_segments:
		var a: Vector2 = row[0]
		var b: Vector2 = row[1]
		var h0 := deck(a)
		var h1 := deck(b)
		row.append(Vector2(h0,h1))
		if maxf(h0,h1)<=0: continue
		var path: PackedVector2Array = routes[row[2]]
		var u := _edge(path,row[3]-1)*6.4
		var v := _edge(path,row[3])*6.4
		var tri := Transform2D(b-v-a+u,b+v-a+u,a-u)
		var other := Transform2D(b+v-a+u,2*u,a-u)
		if absf(tri.determinant())>0.0001 and absf(other.determinant())>0.0001:
			row.append(tri.affine_inverse())
			row.append(other.affine_inverse())
	_launches()
	_cartography()

static func _launches() -> void:
	# Public launch ramps are placed alongside open spans, outside traffic lanes.
	for path: PackedVector2Array in routes:
		var last := Vector2.INF
		for i in range(8,path.size()-10,5):
			var p := path[i]
			if p.distance_squared_to(last)<180000 or dry(p) or not dry(path[i-8]): continue
			var u := _edge(path,i)
			var berth := p+u*11
			if not _clear_water(berth) or not _clear_water(berth+u*16): continue
			var pier := p+u*7.77
			var dock := {"pier":pier,"normal":u,"height":deck(p),"berth":berth}
			docks.append(dock)
			var key := Vector2i((pier/32).floor())
			for x in range(-1,2):
				for z in range(-1,2):
					var cell := key+Vector2i(x,z)
					if not dock_cells.has(cell): dock_cells[cell] = []
					dock_cells[cell].append(dock)
			last = p

static func _clear_water(p: Vector2) -> bool:
	if road_distance(p)<9: return false
	for i in 8:
		if dry(p+Vector2.from_angle(i*PI/4)*3.5): return false
	return true

static func pier_height(p: Vector2) -> float:
	var key := Vector2i((p/32).floor())
	if dock_cells.has(key):
		for dock: Dictionary in dock_cells[key]:
			var delta: Vector2 = p-dock.pier
			if absf(delta.dot(dock.normal))<=1.7 and absf(delta.cross(dock.normal))<=4.2:
				return dock.height+0.07
	return -1.0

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

static func road_distance(p: Vector2,omit_route := -1,segment := 0) -> float:
	var best := 225.0
	if maxf(absf(p.x),absf(p.y))>2440:
		best = minf(best,frontier.contact(p).x**2)
	var key := Vector2i((p/32).floor())
	if nearby.has(key):
		for row: Array in nearby[key]:
			if row[2]==omit_route and absi(row[3]-segment)<18: continue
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

# Bound the rise from every road, lake and cove before streaming. Two distance
# passes at 8 m spacing keep neighbouring cells and wheel contact in agreement.
static func _grade_hills() -> void:
	var w := SIZE.x/2
	var h := SIZE.y/2
	var rise := 4.72
	slopes.resize(w*h)
	var mask := zones.get_data()
	for y in range(1,h-1):
		for x in range(1,w-1):
			var id := mask[y*4*w+x*2]
			if not id: continue
			var q := Vector2i(x*2,y*2)
			if shore.get_pixelv(q).r<0.73: continue
			var i := y*w+x
			slopes[i] = minf(_raw_height(q,id),minf(slopes[i-1],slopes[i-w])+rise)
	for i in range(w*(h-1)-1,w,-1):
		if slopes[i]>rise:
			slopes[i] = minf(slopes[i],minf(slopes[i+1],slopes[i+w])+rise)

static func _vertex(q: Vector2i) -> float:
	var id := zones.get_pixelv(q).r8
	var pos := Vector2(q*STEP)-HALF
	if maxf(absf(pos.x),absf(pos.y))>2440 and shore.get_pixelv(q).r>0.67 and frontier.contact(pos).x<14: return 0
	# Interpolate a continuous waterline, instead of alternating triangles of
	# constant sea floor and constant beach at the four-metre mask resolution.
	var cover := shore.get_pixelv(q).r
	if cover<0.73:
		var edge_height := SEA*2.0*clampf((0.73-cover)/0.46,0,1)
		return edge_height
	if not id: return 0.0
	var w := SIZE.x/2
	var i := (q.y/2)*w+q.x/2
	if not q.x%2 and not q.y%2: return slopes[i]
	if not q.y%2: return (slopes[i]+slopes[i+1])*0.5
	if not q.x%2: return (slopes[i]+slopes[i+w])*0.5
	return (slopes[i]+slopes[i+1]+slopes[i+w]+slopes[i+w+1])*0.25

static func _raw_height(q: Vector2i,id: int) -> float:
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
			t = maxf(t,0.13*smoothstep(27,63,minf(dx,dz))*smoothstep(920,1010,-p.y))
	if t==0 or grade==0 or edge==0: return 0
	var n := noise.get_noise_2dv(p*0.42)
	var hills := (0.59+0.45*n+noise.get_noise_2dv(p*0.94)*0.045)
	var amplitude: float = [0,24,5,14,96,10][id]
	var level := t*edge*amplitude*hills*hills
	# Keep the graded shoulder drivable where the pass cuts into the ridge.
	var pass_height := 1.0-smoothstep(0.0,0.38,foothills.get_pixelv(q).r)
	return grade*lerpf(minf(level,3.2),level,pass_height*grade*grade)

static func sample(p: Vector2) -> float:
	if Heartland.outside(p): return frontier.sample(p)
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
	if Heartland.outside(p): return frontier.contact(p).y
	if absf(p.x)>=HALF.x-8 or absf(p.y)>=HALF.y-8: return 0.0
	var uv := (p+HALF)/STEP
	var q := Vector2i(uv)
	var f := uv-Vector2(q)
	var north := lerpf(relief.get_pixelv(q).r,relief.get_pixelv(q+Vector2i.RIGHT).r,f.x)
	var south := lerpf(relief.get_pixelv(q+Vector2i.DOWN).r,relief.get_pixelv(q+Vector2i.ONE).r,f.x)
	# A stepped climb across the two hairpins. The terrain and A* routes
	# use the very same control points as the centreline painted below.
	var grade := 0.0
	if p.x>120 and p.x<423 and p.y< -1440 and p.y> -1850:
		grade = 19.5*smoothstep(1440,1760,-p.y)*(1.-smoothstep(1760,1850,-p.y))
		grade *= smoothstep(120,186,p.x)*(1.-smoothstep(345,423,p.x))
	var arch := 3.7*(1.0-smoothstep(0.04,0.48,lerpf(north,south,f.y)))
	return maxf(grade,arch)

const PROMENADES := [Vector2(-125,94),Vector2(132,94)]
static func promenade(p: Vector2) -> float:
	for center: Vector2 in PROMENADES:
		var q := (p-center).abs()
		if q.x>15 or q.y>4.8: continue
		var rise := minf(1.0,minf((15-q.x)/4.0,(4.8-q.y)/3.0))
		if q.x<2.1 and q.y>1.8: rise = floorf(rise*6)/6
		return rise*0.96
	return 0.0

static func flyover(p: Vector2) -> float:
	if absf(p.x-576)<5.65: return clampf((88-absf(p.y))*0.15,0,6)
	return 0

static func floor_level(p: Vector2,tires := false) -> float:
	var clearance := 0.08 if tires else 0.0
	if absf(p.x)<164 and p.y>89 and p.y<99:
		var walk := promenade(p)
		if walk>0: return walk+clearance
	if maxf(absf(p.x),absf(p.y))>2440:
		var edge := frontier.contact(p)
		if edge.x<7.2: return edge.y+(0.109 if tires else 0.065)
		if Heartland.outside(p):
			if Heartland.venue(p)>=0: return 1.0+clearance
			return height(p)+clearance
	var base := height(p)+clearance
	var key := Vector2i((p/32).floor())
	if not nearby.has(key): return base
	var pier := pier_height(p)
	if pier>=0: return pier+clearance
	for row: Array in nearby[key]:
		var lift: float = 0.078+row[2]*0.004 if tires else 0
		if row.size()<7:
			if lift>base and Geometry2D.get_closest_point_to_segment(p,row[0],row[1]).distance_squared_to(p)<40.96:
				base = lift
			continue
		var uv: Vector2 = row[5]*p
		var t := uv.x+uv.y
		if uv.x< -0.0001 or uv.y< -0.0001 or t>1.0001:
			uv = row[6]*p
			if uv.x< -0.0001 or uv.y< -0.0001 or uv.x+uv.y>1.0001: continue
			t = uv.x
		var heights: Vector2 = row[4]
		base = maxf(base,lerpf(heights.x,heights.y,clampf(t,0,1))+lift)
	return base

static func dry(p: Vector2) -> bool:
	return sample(p)>=SEA

static func bake(key: Vector2i,geo: Geometry,poses: Array,streets: RefCounted = null) -> void:
	frontier.bake(key,geo,poses)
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
			if level>=0 and zones.get_pixelv(q).r8!=0:
				var biome := zones.get_pixelv(q).r8
				var beach := smoothstep(0.58,0.96,shore.get_pixelv(q).r)
				var tint: Color = COLORS[biome]
				if biome==2: color = Color("998747")
				if biome==4:
					color = Color("a9a291")
					tint = tint.lerp(Color("c3ba95"),smoothstep(21,52,level))
				var patch := noise.get_noise_2dv(p*2.7)
				tint = tint.lightened(0.095+0.13*patch)
				if patch< -0.29: tint = tint.lerp(Color("657c41"),0.17)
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
	# Central differences have the same result on both sides of a streaming seam.
	# Use the vertices already baked except for the one-cell halo.
	for j in 1089:
		var n := start+j
		if geo.points[n].y<=0: continue
		var x := j%33
		var z := j/33
		var q := origin+Vector2i(x,z)
		var left := geo.points[n-1].y if x else _vertex(q+Vector2i.LEFT)
		var right := geo.points[n+1].y if x<32 else _vertex(q+Vector2i.RIGHT)
		var up := geo.points[n-33].y if z else _vertex(q+Vector2i.UP)
		var down := geo.points[n+33].y if z<32 else _vertex(q+Vector2i.DOWN)
		geo.normals[n] = Vector3(left-right,STEP*2,up-down).normalized()
	if geo.indices.is_empty():
		geo.points.resize(start)
		geo.normals.resize(start)
		geo.colors.resize(start)
	else:
		_grove(key,poses)
	if sections.has(key):
		for pair: Array in sections[key]: _pave(geo,routes[pair[0]],pair[1],pair[0],streets)

static func _grove(key: Vector2i,poses: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 81667+key.x*113+key.y
	for i in 320:
		var p := Vector2(key)*128+Vector2(rng.randf(),rng.randf())*128
		var id := zone(p)
		if id==0 or (id==4 and p.x>400 and p.y>-1300): continue
		var urban: bool = id<5 and CORE[id].has_point(p)
		if urban and i%3==0: continue
		var edge := shore.get_pixelv(Vector2i(((p+HALF)/STEP).round())).r
		var field := noise.get_noise_2dv(p*1.4)
		var kind := "grass"
		if edge<0.79 and id in [1,5]:
			kind = "umbrella" if i%4==0 else ("coconut" if i%2 else "dune")
		elif id==2 and edge<0.94:
			kind = "reeds"
		elif i%3==0:
			kind = "bush"
		elif i%3==1 and field> -0.42:
			kind = tree_kind(id,i)
		var scale := rng.randf_range(0.78,1.2) if urban else rng.randf_range(0.72,1.38)
		poses.append([p,scale,kind])
		if not urban and kind in ["pine","leaf","palm"] and i%2==0:
			poses.append([p+Vector2.from_angle(i)*3.2,0.92,"bush"])
		if kind in ["bush","grass","reeds"]:
			for j in 2:
				poses.append([p+Vector2.from_angle(i+j*1.7)*(1.2+j*0.6),scale*0.81,"reeds" if kind=="reeds" else "grass"])

static func tree_kind(id: int,i: int) -> String:
	if id==4: return "leaf" if i%5==0 else "pine"
	if id==2: return "palm" if i%4==0 else "leaf"
	if id==5: return "coconut" if i%3 else "banyan"
	if i%7==0: return "jacaranda"
	if i%6==0: return "citrus"
	if i%4==0: return "royal"
	if i%3==0: return "banyan"
	if i%5==0: return "flame"
	return "leaf" if i%2 else "palm"

static func _edge(path: PackedVector2Array,i: int) -> Vector2:
	return (path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized().orthogonal()

static func _pave(geo: Geometry,path: PackedVector2Array,i: int,id: int,streets: RefCounted) -> void:
	var a := path[i-1]
	var b := path[i]
	var u := _edge(path,i-1)
	var v := _edge(path,i)
	var y := 0.072+id*0.004
	var mid := (a+b)*0.5
	var junction: bool = road_distance(mid,id,i)<9.0 or (streets!=null and streets.on_grid(mid,2.0))
	var rise := deck(a)
	var end := deck(b)
	var bridge := not dry(mid) or maxf(rise,end)>0.1
	var paint := Color("655d6d")
	if bridge:
		# Closed deck with a shaded fascia and an arched rib between piers.
		for side: float in [-1,1]:
			var edge_a := a+u*side*6.35
			var edge_b := b+v*side*6.35
			var top := Vector3(edge_a.x,rise+y,edge_a.y)
			var far := Vector3(edge_b.x,end+y,edge_b.y)
			var shelf := Vector3.DOWN*0.49
			geo.face(top,far,far+shelf,top+shelf,Color("7d7883"))
			geo.face(far,top,top+shelf,far+shelf,Color("7d7883"))
			if minf(rise,end)>1.35:
				var rib_a := top+shelf*1.1+Vector3.DOWN*pow(cos((i-1)*PI/6),4)*1.28
				var rib_b := far+shelf*1.1+Vector3.DOWN*pow(cos(i*PI/6),4)*1.28
				geo.beam(rib_a,rib_b,0.29,Color("bfb3a5"))
				if i%6==0:
					geo.box(rib_b-Vector3.UP*end*0.5,Vector3(0.82,end+0.65,0.82),Color("70697a"))
				else:
					geo.beam(far,rib_b,0.13,Color("af9b8a"))
	var mountain := id in [6,7] and not bridge and town(mid,90).is_empty()
	if mountain: paint = Color("b58c65")
	for row in [[-6.4,6.4,paint],[-5.66,-5.49,Color("fff1be")],[5.49,5.66,Color("fff1be")],[-0.10,0.10,Color("ffc759")]]:
		if row[0]!=-6.4:
			if junction or (i%3==0 and row[0]==-0.10): continue
			var stripe := mid+(u+v)*0.5*float(row[0])
			if road_distance(stripe,id,i)<8 or (streets!=null and streets.on_grid(stripe,1.7)): continue
		var h := y if row[0]==-6.4 else y+0.021
		var c: Vector2 = a+u*row[0]
		var d: Vector2 = b+v*row[0]
		var e: Vector2 = b+v*row[1]
		var f: Vector2 = a+u*row[1]
		geo.face(Vector3(c.x,h+rise,c.y),Vector3(d.x,h+end,d.y),Vector3(e.x,h+end,e.y),Vector3(f.x,h+rise,f.y),row[2])
	if streets!=null and not bridge and maxf(rise,end)<0.04:
		streets.shoulder(geo,path,i,id,mountain,y,junction)
	if junction: return
	if bridge:
		for sign_x: float in [-6.18,6.18]:
			var c := a+u*sign_x
			var d := b+v*sign_x
			if road_distance((c+d)*0.5,id,i)<5.4: continue
			if sign_x>0 and pier_height(mid+(u+v)*3.9)>=0: continue
			geo.beam(Vector3(c.x,0.62+rise,c.y),Vector3(d.x,0.62+end,d.y),0.15,Color("d4c6ae"))
			geo.beam(Vector3(c.x,rise-0.17,c.y),Vector3(d.x,end-0.17,d.y),0.4,Color("71687a"))
			if i%3==0:
				geo.box(Vector3(c.x,rise*0.5-0.31,c.y),Vector3(0.48,2+rise,0.48),Color("736878"))
				geo.box(Vector3(c.x,rise+0.73,c.y),Vector3(0.26,0.14,0.26),Color(1,0.68,0.19,0.34))
	elif i%5==0 and town(a,95).is_empty():
		var verge := a+u*(7.5 if i%2==0 else -7.5)
		if not dry(verge) or road_distance(verge)<7 or (streets!=null and streets.on_grid(verge,1)): return
		geo.box(Vector3(verge.x,0.52,verge.y),Vector3(0.14,1.04,0.14),Color("fcf2da"))
		geo.box(Vector3(verge.x,0.89,verge.y),Vector3(0.16,0.21,0.16),Color("ff765d"))

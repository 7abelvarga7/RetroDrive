extends RefCounted
# Outside the original island atlas the landscape is sampled on demand.
# The topology and heights are read-only by the time the first cell job runs.
const Geo := preload("res://art/geometry.gd")
const Course := preload("res://racing/courses.gd")
const Homes := preload("res://world/highland_homes.gd")
const HALF := Vector2(12800,9856)
# Worker threads index these shared buffers simultaneously. Godot 4.3's
# read-only Array subscript uses shared scratch storage for nested values.
# Build packed tables once and never resize or mutate them during streaming.
static var HUB := PackedVector2Array([Vector2(10100,2120),Vector2(5040,6600),Vector2(-9700,-5100),
	Vector2(2680,-7480),Vector2(-4500,6210),Vector2(-4700,-7430),Vector2(9680,-4880),
	Vector2(-9710,2650),Vector2(60,7620),Vector2(-10600,-860)])
const DISTRICTS := ["SEA GARDENS","SUN ORCHARD","OXIDE CANYON","ALTO PLATEAU","CYPRESS VALE",
	"CEDAR SUMMIT","EAST FJORD","LANTERN MARSH","PEARL LAGOON","COPPER STEPPE"]
static var COLORS := PackedColorArray([Color("76ae79"),Color("aebc50"),Color("c88053"),Color("90ad86"),Color("89a453"),Color("427d65"),Color("6a9c92"),Color("598b60"),Color("e7c283"),Color("be9a65")])
var species := [["coconut","royal","flame"],["citrus","leaf","banyan"],["yucca","juniper","yucca"],
	["pine","leaf","aspen"],["cypress","jacaranda","citrus"],["pine","fir","aspen"],
	["pine","banyan","flame"],["banyan","cypress","leaf"],["palm","coconut","royal"],["juniper","yucca","leaf"]]
static var TUNNELS := PackedVector2Array([Vector2(-7530,-7580),Vector2(-2580,-7110),Vector2(540,-7110),Vector2(6070,-7240)])
const HUE := Color("fbda8a")
const WHITE := Color("faf1d8")
const BASE := Color("515366")
const RAIL := Color("797685")
const SEA := Color("307c89")
const STEP := 8
var noise := FastNoiseLite.new()
var coast := preload("res://world/coastline.gd").new()
var roads: Array[PackedVector2Array] = []
var road_cells := {}
var lookup := {}
var plots := {}
var parking := {}
var tunnels := {}
var lights: Array[Vector3] = []
var stations := {}
var atlas: Image
var km := 0.0
var passes := PackedFloat32Array()

func _init() -> void:
	noise.seed = 7561
	noise.frequency = 0.0014
	noise.fractal_octaves = 3
	for i in HUB.size(): stations[Course.NAMES[i]] = HUB[i]
	# Four direct causeways meet existing town street grids.
	_link([[-226,2544],[-226,3200],[60,3860],[60,4950],[-400,5500],[70,5940],[60,7620]])
	_link([[3289,-172],[4110,-172],[4900,30],[5240,650],[6900,480],[8020,1320],[8720,2120],[10100,2120]])
	_link([[-3100,-946],[-4350,-946],[-5110,-1290],[-5660,-580],[-6800,-720],[-7550,-1250],[-8850,-860],[-10600,-860]])
	_link([[870,-2622],[870,-3500],[1340,-4050],[870,-4510],[1910,-5150],[1460,-5500],[2470,-5920],[2270,-6810],[2680,-7480]])
	# Outer coastal loop. Junctions are exact route endpoints.
	_link([[10100,2120],[10900,2120],[11320,3270],[10460,4080],[10890,5150],[10200,5970],[7940,6630],[6610,6110],[5040,6600]])
	_link([[5040,6600],[4100,6600],[3270,7540],[2080,7740],[1100,7620],[60,7620]])
	_link([[60,7620],[-880,7620],[-1880,6930],[-2820,7300],[-3610,6210],[-4500,6210]])
	_link([[-4500,6210],[-6200,6210],[-7080,5490],[-8320,5960],[-8780,4660],[-10470,4200],[-10510,2650],[-9710,2650]])
	_link([[-9710,2650],[-8850,2650],[-8530,1390],[-9670,890],[-9870,-860],[-10600,-860]])
	_link([[-10600,-860],[-11130,-1720],[-10080,-2440],[-10990,-3820],[-10590,-5100],[-9700,-5100]])
	_link([[-9700,-5100],[-9440,-6360],[-8310,-7580],[-6950,-7580],[-5910,-6840],[-4700,-7430]])
	_link([[-4700,-7430],[-3990,-7110],[-1810,-7110],[-990,-8090],[-220,-7110],[1450,-7110],[2680,-7480]])
	_link([[2680,-7480],[4360,-8140],[5350,-7240],[6870,-7240],[7980,-7890],[9050,-6300],[8840,-4880],[9680,-4880]])
	_link([[9680,-4880],[10770,-4880],[10290,-3220],[11430,-1840],[9940,-680],[9660,870],[10100,2120]])
	# Inland passes, descending switchbacks, coastal spurs and plateaux.
	_link([[-9700,-5100],[-8080,-4960],[-7070,-5750],[-6120,-5260],[-6720,-4820],[-5590,-4190],[-7150,-3800],[-5500,-3280],[-6330,-2430],[-5660,-580]])
	_link([[-4700,-7430],[-5390,-7430],[-5440,-5980],[-4240,-5610],[-4520,-4830],[-3090,-4490],[-2010,-5070],[-680,-4100],[870,-4510]])
	_link([[9680,-4880],[7780,-4880],[7030,-5400],[5530,-4100],[5950,-3570],[4750,-3180],[5770,-2190],[4860,-1180],[4900,30]])
	_link([[-9710,2650],[-8270,2650],[-6750,1290],[-5370,1640],[-5550,3230],[-4330,4210],[-3000,3800],[-840,4460],[60,4950]])
	_link([[5040,6600],[5730,4920],[4710,4040],[3800,4680],[2160,3800],[60,3860]])
	_link([[5040,6600],[4460,6600],[4470,8060],[6200,8810],[7450,7930],[9650,8250],[10500,7430],[10200,5970]])
	_link([[-4500,6210],[-5180,6210],[-5330,7380],[-6640,8300],[-8040,7140],[-9880,7850],[-11180,6100],[-10470,4200]])
	for p: Vector2 in HUB: _link([p,p+Vector2(10,11),p+Vector2(10,151)])
	coast.build(HALF,HUB,TUNNELS,noise)
	_carve()
	_plan()
	_chart()

static func outside(p: Vector2) -> bool:
	return absf(p.x)>=4096 or absf(p.y)>=3072

static func zone(p: Vector2) -> int:
	var nearest := INF
	var id := 0
	for i in HUB.size():
		var d := p.distance_squared_to(HUB[i])
		if d<nearest:
			id = i
			nearest = d
	return id

static func gate(id: int) -> Vector2:
	return HUB[id]+Vector2(0,160)

static func venue(p: Vector2,extra := 0.0) -> int:
	var i := zone(p)
	var q := p-gate(i)
	if q.x>=-310-extra and q.x<=438+extra and q.y>=-95-extra and q.y<=411+extra: return i
	return -1

static func bore(p: Vector2) -> bool:
	if p.y> -6800: return false
	for center: Vector2 in TUNNELS:
		var q := (p-center).abs()
		if q.x<=160 and q.y<=8.6: return true
	return false

func _link(anchors: Array) -> void:
	var line := Curve2D.new()
	line.bake_interval = 3.0
	for i in anchors.size():
		if anchors[i] is Array: anchors[i] = Vector2(anchors[i][0],anchors[i][1])
	line.add_point(anchors[0])
	for j in range(1,anchors.size()-1):
		var p: Vector2 = anchors[j]
		var a: Vector2 = anchors[j-1]
		var b: Vector2 = anchors[j+1]
		var r := minf(170.0,0.28*minf(a.distance_to(p),b.distance_to(p)))
		# Anchor shared junctions on a straight tangent.
		if p in [Vector2(-5660,-580),Vector2(870,-4510),Vector2(4900,30),Vector2(60,4950),Vector2(60,3860),Vector2(10200,5970),Vector2(-10470,4200),Vector2(-5180,6210)]:
			line.add_point(p)
		else:
			var u := p.direction_to(a)*r
			var v := p.direction_to(b)*r
			line.add_point(p+u,Vector2.ZERO,-u*2/3)
			line.add_point(p+v,-v*2/3)
	line.add_point(anchors[-1])
	var length := line.get_baked_length()
	km += length*0.001
	var path := PackedVector2Array()
	var count := ceili(length/9.5)
	for j in count+1: path.append(line.sample_baked(length*j/count))
	path[-1] = anchors[-1]
	# Keep exact common nodes for the navigator.
	for v: Vector2 in anchors:
		var k := roundi(line.get_closest_offset(v)*count/length)
		if path[k].distance_to(v)<5.2: path[k] = v
	var id := roads.size()
	roads.append(path)
	for i in range(1,path.size()):
		var a := path[i-1]
		var b := path[i]
		var key := Vector2i(((a+b)/256).floor())
		if not road_cells.has(key): road_cells[key] = []
		var segment := [id,i,a,b,_grade(a),_grade(b)]
		road_cells[key].append(segment)
		for x in range(floori((minf(a.x,b.x)-44)/32),floori((maxf(a.x,b.x)+44)/32)+1):
			for y in range(floori((minf(a.y,b.y)-44)/32),floori((maxf(a.y,b.y)+44)/32)+1):
				var cell := Vector2i(x,y)
				if not lookup.has(cell): lookup[cell] = []
				lookup[cell].append(segment)

func contact(p: Vector2) -> Vector2:
	var key := Vector2i((p/32).floor())
	var best := 44.0*44.0
	var h := 0.0
	if lookup.has(key):
		for row: Array in lookup[key]:
			var a: Vector2 = row[2]
			var delta: Vector2 = row[3]-a
			var t := clampf((p-a).dot(delta)/delta.length_squared(),0,1)
			var d := (p-a-delta*t).length_squared()
			if d<best:
				best = d
				h = lerpf(row[4],row[5],t)
	return Vector2(sqrt(best),h)

func _plan() -> void:
	for key: Vector2i in road_cells:
		for row: Array in road_cells[key]:
			var p: Vector2 = row[2]
			if not outside(p) or venue(p,14)>=0: continue
			var i: int = row[1]
			var d: Vector2 = p.direction_to(row[3])
			if i%6==0 and not bore(p):
				var lamp: Vector2 = p+d.orthogonal()*(8 if i%12 else -8)
				lights.append(Vector3(lamp.x,row[4]+5.0,lamp.y))
			if i%3!=0 or bore(p) or coverage(p)<0.80: continue
			var region := zone(p)
			var center: Vector2 = HUB[region]
			var busy := p.distance_to(center)<1080 or i%164<57
			if not busy and i%21: continue
			for side: int in [-1,1]:
				var home := p+d.orthogonal()*side*22.0
				if not outside(home) or venue(home,16)>=0 or contact(home).x<20 or coverage(home)<0.92: continue
				if absf(_grade(home+d*7)-_grade(home-d*7))>1.3: continue
				var cell := Vector2i((home/128).floor())
				var crowded := false
				for x in range(cell.x-1,cell.x+2):
					for y in range(cell.y-1,cell.y+2):
						for plot: Array in plots.get(Vector2i(x,y),[]):
							if home.distance_squared_to(plot[0])<24*24: crowded = true
				if crowded: continue
				if not plots.has(cell): plots[cell] = []
				var serial := posmod(hash(home),1000003)
				var axis := d*side
				var facing := -axis.orthogonal()
				var door := (serial%3-1)*3.76
				var offset := 3.34 if door<=0 else -3.34
				var bay := home+facing*10.47+axis*offset
				var foot := home+facing*13.85+axis*5.2
				var access := serial%5!=0 and contact(bay).x>10 and contact(foot).x>7.72
				plots[cell].append([home,axis,region,serial,offset if access else 0.0])
				if access:
					var here := Vector2i((bay/128).floor())
					if not parking.has(here): parking[here] = []
					var paint_id := 4 if region in [2,3,5,9] else 3
					parking[here].append([bay,atan2(facing.x,facing.y),serial,paint_id,foot])

func coverage(p: Vector2) -> float:
	return smoothstep(-66,92,coast.distance_at(p))

# Climate boundaries drift with relief. Keep navigation and station
# ownership anchored to the surveyed hubs, independently of vegetation.
func _climate(p: Vector2) -> Vector2:
	var scale := p*0.29
	return p+Vector2(noise.get_noise_2dv(scale),noise.get_noise_2dv(scale+Vector2(3220,960)))*1480.0

func _biome_color(p: Vector2) -> Color:
	var q := _climate(p)
	var first := 0
	var second := 0
	var nearest := INF
	var other := INF
	for i in HUB.size():
		var d := q.distance_squared_to(HUB[i])
		if d<nearest:
			other = nearest
			second = first
			nearest = d
			first = i
		elif d<other:
			other = d
			second = i
	var mix_weight := 0.5*(1.0-smoothstep(0,1230,sqrt(other)-sqrt(nearest)))
	return COLORS[first].lerp(COLORS[second],mix_weight)

func _grade(p: Vector2) -> float:
	if not outside(p): return 0.0
	var ridge := smoothstep(3280,6900,-p.y)
	var rise := 0.5+0.24*sin(p.x*0.00128+sin(p.y*0.00069))+0.23*cos(p.y*0.00116)
	var base := lerpf(3.2+rise*12.0,28+rise*154,ridge)
	var outer := smoothstep(0,840,maxf(absf(p.x)-4096,absf(p.y)-3072))
	# Blend against the nearest *edge*, independent of biome boundaries.
	var flat := 2100.0
	for center: Vector2 in HUB:
		var q := p-center
		if absf(q.x)<2660 and absf(q.y)<2820:
			flat = minf(flat,q.distance_to(q.clamp(Vector2(-465,-8),Vector2(554,710))))
	return lerpf(1.0,base,smoothstep(0,2100,flat))*outer

# Sparse road samples carve a continuous valley around the surveyed grade.
# A coarse field handles distant slopes, exact projection handles tyre contact.
const STRIDE := 403
func _carve() -> void:
	passes.resize(STRIDE*311)
	passes.fill(300.0*300.0)
	for path in roads:
		for i in range(0,path.size(),3):
			var q := (path[i]+HALF)/64+Vector2.ONE
			for y in range(maxi(0,roundi(q.y)-5),mini(311,roundi(q.y)+6)):
				for x in range(maxi(0,roundi(q.x)-5),mini(STRIDE,roundi(q.x)+6)):
					var slot := x+y*STRIDE
					passes[slot] = minf(passes[slot],q.distance_squared_to(Vector2(x,y))*4096)
	for i in passes.size(): passes[i] = sqrt(passes[i])

func _distance(p: Vector2) -> float:
	var q := ((p+HALF)/64+Vector2.ONE).clamp(Vector2.ZERO,Vector2(401,309))
	var index := floori(q.x)+floori(q.y)*STRIDE
	var f := q-q.floor()
	return lerpf(lerpf(passes[index],passes[index+1],f.x),lerpf(passes[index+STRIDE],passes[index+STRIDE+1],f.x),f.y)

func _height(p: Vector2) -> float:
	var road := contact(p)
	var pad := venue(p,15)>=0
	if pad: return 0.96
	var cover := coverage(p)
	var h := _grade(p)
	var ridge := smoothstep(3180,6020,-p.y)
	var rough := noise.get_noise_2dv(p*1.83)
	var ridge_height := (1.-absf(rough))*maxf(0,0.54+noise.get_noise_2dv(p*0.36))
	var pad_center: Vector2 = HUB[zone(p)]
	var apron := p.distance_to(p.clamp(pad_center+Vector2(-330,42),pad_center+Vector2(458,592)))
	var distance := _distance(p)
	var extra := minf(269,lerpf(19,318,ridge)*ridge_height*ridge_height)
	var peak := minf(extra,maxf(0,(distance-39)*0.86))*smoothstep(41,166,distance)
	var natural := (h+peak)*cover
	var land := lerpf(-1.6,natural,smoothstep(0.06,0.57,cover))
	land = lerpf(0.96,land,smoothstep(0,226,apron))
	if road.x<44:
		var shoulder := smoothstep(25,44,road.x)
		if cover<0.56: shoulder = smoothstep(12,44,road.x)
		var deck := road.y-0.115
		# Causeways have open water below their beams.
		if cover<0.24 and not bore(p): deck = lerpf(-1.6,deck,smoothstep(0.03,0.24,cover))
		land = lerpf(deck,land,shoulder)
	# Keep the entire triangle strip beneath the paved tunnel flat.
	if p.y< -6870:
		for center: Vector2 in TUNNELS:
			var q := (p-center).abs()
			if q.x>=185 or q.y>=108 or q.y<=16: continue
			var crest := _ridge(p.x-center.x)
			var side := smoothstep(16,27,q.y)*(1.-smoothstep(27,108,q.y))
			land = lerpf(land,maxf(land,h+crest*0.76+rough*3.0),side)
	return land

static func _ridge(x: float) -> float:
	var peak := maxf(0,cos(x*PI/320.0))
	return (15.5+peak*(39+6.6*sin(x/25)+4*cos(x/12)))*(1.-smoothstep(160,185,absf(x)))

func sample(p: Vector2) -> float:
	var a := (p/STEP).floor()*STEP
	var f := (p-a)/STEP
	var u := _height(a+Vector2(STEP,0))
	var v := _height(a+Vector2(0,STEP))
	if f.x+f.y<=1: return _height(a)*(1-f.x-f.y)+u*f.x+v*f.y
	return _height(a+Vector2.ONE*STEP)*(f.x+f.y-1)+u*(1-f.y)+v*(1-f.x)

func _chart() -> void:
	# A relief chart with shelf depths, tidal flats, sand and hill shading.
	# Bake once, rather than recalculating noise each time the map opens.
	atlas = Image.create(400,308,false,Image.FORMAT_RGB8)
	atlas.fill(SEA)
	for y in 308:
		for x in 400:
			var p := Vector2(x+0.5,y+0.5)*64-HALF
			if not outside(p): continue
			var d := coast.distance_at(p)
			var c := SEA
			if d< -14:
				c = SEA.lerp(Color("5cbab0"),0.84*smoothstep(-370,-14,d))
			else:
				var n := noise.get_noise_2dv(p*0.76)
				c = _biome_color(p)
				var h := _grade(p)
				if p.y< -3560:
					h += (1.0-absf(n))*maxf(0,noise.get_noise_2dv(p*0.39)+0.36)*100
					c = c.lerp(Color("d4c3a0"),smoothstep(68,182,h)*0.82)
					c = c.lerp(Color("f1eada"),smoothstep(168,256,h))
				var shade := noise.get_noise_2dv((p+Vector2(72,40))*0.76)-n
				c = c.lightened(n*0.13+shade*(0.1+smoothstep(45,180,h)*0.45))
				c = Color("efd293").lerp(c,smoothstep(-14,102,d))
			atlas.set_pixel(x,y,c)

func _point(p: Vector2,h: float) -> Vector3:
	return Vector3(p.x,h,p.y)

func _ribbon(geo: Geo,a: Vector3,b: Vector3,u: Vector3,v: Vector3,x: float,y: float,lift: float,c: Color) -> void:
	var dy := Vector3.UP*lift
	geo.face(a+u*x+dy,a+u*y+dy,b+v*y+dy,b+v*x+dy,c)

func _pave(geo: Geo,row: Array) -> void:
	var road: PackedVector2Array = roads[row[0]]
	var i: int = row[1]
	var a := _point(row[2],row[4]+0.066)
	var b := _point(row[3],row[5]+0.066)
	var u := _point(-road[maxi(0,i-2)].direction_to(road[i]).orthogonal(),0)
	var v := _point(-road[i-1].direction_to(road[mini(i+1,road.size()-1)]).orthogonal(),0)
	var middle := (a+b)*0.5
	var mid := Vector2(middle.x,middle.z)
	var raised := coverage(mid)<0.42
	var offset := 0.002*(int(row[0])%9)
	_ribbon(geo,a,b,u,v,-7.21,7.21,offset,BASE)
	for side: int in [-1,1]:
		var edge := 6.14*side
		_ribbon(geo,a,b,u,v,edge-0.09,edge+0.09,0.024+offset,WHITE)
		var bar := -7.17 if side<0 else 6.62
		_ribbon(geo,a,b,u,v,bar,bar+0.54,0.02+offset,RAIL)
		if raised:
			var start := a+u*7.01*side
			var end := b+v*7.01*side
			geo.beam(start+Vector3.UP*0.62,end+Vector3.UP*0.62,0.18,WHITE)
			geo.beam(start-Vector3.UP*0.72,start+Vector3.UP*0.69,0.28,RAIL)
			geo.beam(start-Vector3.UP*0.28,end-Vector3.UP*0.28,0.68,RAIL)
			if not i%3: geo.box(Vector3(start.x,(start.y-2)*0.5,start.z),Vector3(0.82,start.y+2,1.3),RAIL)
	_ribbon(geo,a,a.lerp(b,0.59),u,u.lerp(v,0.59),-0.10,0.10,0.03+offset,HUE)
	if bore(mid):
		for sign_id: int in [-1,1]:
			var foot := middle+u*7.43*sign_id
			geo.box(foot+Vector3.UP*3.4,Vector3(a.distance_to(b)+0.04,7.1,0.77),Color("50495b"))
			geo.box(foot+Vector3.UP*1.14,Vector3(a.distance_to(b),0.38,0.85),HUE)
			geo.box(foot+Vector3.UP*4.74-u*sign_id*0.52,Vector3(3.21,0.27,0.32),Color("ffefb925"))
	elif i%6==0 and outside(mid) and venue(mid,14)<0:
		var side := 1 if i%12 else -1
		var base := a-u*8*side
		geo.beam(base-Vector3.UP*0.38,base+Vector3.UP*5.44,0.146,BASE)
		geo.beam(base+Vector3.UP*5.44,base+Vector3.UP*5.44+u*1.8*side,0.126,BASE)
		geo.box(base+Vector3.UP*5.31+u*1.65*side,Vector3(0.78,0.18,0.68),Color("fcebad29"))
	elif i%9==2 and outside(mid):
		var post := a+u*7.82
		geo.beam(post-Vector3.UP*0.42,post+Vector3.UP*2.35,0.12,RAIL)
		var rot := Basis(Vector3.UP,atan2(u.x,u.z))
		geo.box(post+Vector3.UP*2.12,Vector3(0.12,1.22,2.4),Color("067c78"),rot)
		for j in 3: geo.box(post+Vector3.UP*(1.85+0.25*j),Vector3(0.16,0.10,1.36+j*0.34),WHITE,rot)

func install_passes(parent: Node3D,mat: Material,island: Node) -> void:
	var roof := Geo.new()
	for c: Vector2 in TUNNELS:
		for side in [-1,1]: island.solid(c.x,c.y+side*7.47,320,0.86)
		var previous := PackedVector3Array()
		for i in 41:
			var x := i*8-160
			var ring := PackedVector3Array()
			for offset: float in [-30,-19,-10,0,10,19,30]:
				var p := c+Vector2(x,offset)
				var h := _grade(p)+_ridge(x)*(1.-0.74*pow(absf(offset)/30,2))
				ring.append(_point(p,h+noise.get_noise_2dv(p*13.4)*3.2))
			for j in range(1,ring.size()):
				var a := ring[j-1]
				var b := ring[j]
				var stone := Color("7e7776").lerp(Color("87956c"),absf(j-3.5)*0.25)
				if i>0: roof.face(previous[j-1],previous[j],b,a,stone.lightened(0.06*sin(i)))
				if i in [0,40]:
					var floor_y := _grade(c+Vector2(x,0))+6.88
					var low_a := Vector3(a.x,floor_y,a.z)
					var low_b := Vector3(b.x,floor_y,b.z)
					if not i: roof.face(low_a,low_b,b,a,stone)
					else: roof.face(low_b,low_a,a,b,stone)
			previous = ring
		for i in 40:
			var a := c+Vector2(-160+i*8,0)
			var b := a+Vector2(8,0)
			var h0 := _grade(a)+6.65
			var h1 := _grade(b)+6.65
			var center := _point((a+b)*0.5,(h0+h1)*0.5)
			roof.box(center,Vector3(8.13,0.96,16.9),Color("423e50"))
			# Sloping rock outside the retaining walls. Leave the portal open.
			for side: int in [-1,1]:
				roof.box(center+Vector3(0,1.8,side*13.6),Vector3(8.06,17.1,11.38),Color("746e72"),Basis.IDENTITY,Vector2(1.0,0.84))
			if i in [0,39]:
				roof.box(center,Vector3(8.16,1.62,18.3),RAIL)
				roof.box(center+Vector3.UP*0.31,Vector3(8.32,0.61,14.7),HUE)
			for side: int in [-1,1]:
				var foot := center+Vector3(0,-0.16,side*6.37)
				roof.beam(foot-Vector3(4,0,0),foot+Vector3(4,0,0),0.37,WHITE)
				roof.box(center+Vector3(0,-0.55,side*4.08),Vector3(3.4,0.18,0.32),Color("fff0bc20"))
			if i%2==0: island.lamps.append(center-Vector3.UP*1.64)
	var shell := MeshInstance3D.new()
	shell.layers = 1<<17
	shell.mesh = roof.build(mat)
	parent.add_child(shell)

func bake(key: Vector2i,geo: Geo,plants: Array) -> void:
	for row: Array in road_cells.get(key,[]): _pave(geo,row)
	var start := Vector2(key*128)
	if not outside(start+Vector2(64,64)): return
	if absf(start.x)>HALF.x or absf(start.y)>HALF.y: return
	var biome := zone(_climate(start+Vector2.ONE*64))
	var initial := geo.points.size()
	for j in 17:
		for i in 17:
			var p := start+Vector2(i,j)*STEP
			var h := _height(p)
			var base := _biome_color(p)
			var shape := noise.get_noise_2dv(p*5.4)
			var tint := base.lerp(Color("80766c"),smoothstep(134,228,h))
			tint = tint.lerp(Color("edeae4"),smoothstep(219,274,h+shape*24))
			tint = Color("e9cf97").lerp(tint,smoothstep(-0.2,1.74,h))
			geo.points.append(_point(p,h))
			geo.colors.append(tint.lightened(shape*0.14))
			geo.normals.append(Vector3.UP)
			if not i or not j: continue
			var n := geo.points.size()-1
			if maxf(maxf(h,geo.points[n-1].y),maxf(geo.points[n-17].y,geo.points[n-18].y))< -0.23: continue
			geo.indices.append_array(PackedInt32Array([n-1,n-17,n,n-1,n-18,n-17]))
	for j in 17:
		for i in 17:
			var idx := initial+j*17+i
			var v := geo.points[idx]
			var p := Vector2(v.x,v.z)
			var west := geo.points[idx-1].y if i else _height(p-Vector2(8,0))
			var east := geo.points[idx+1].y if i<16 else _height(p+Vector2(8,0))
			var north := geo.points[idx-17].y if j else _height(p-Vector2(0,8))
			var south := geo.points[idx+17].y if j<16 else _height(p+Vector2(0,8))
			geo.normals[idx] = Vector3(west-east,16,north-south).normalized()
	var homes := Homes.new()
	for plot: Array in plots.get(key,[]):
		homes.build(geo,plot,sample(plot[0])+0.07)
		# Follow the grade across a paved drive and the front path.
		var dir: Vector2 = -plot[1].orthogonal()
		var walk: Vector2 = plot[0]+dir*13.85
		var porch: Vector2 = plot[0]+dir*6.8+plot[1]*((plot[3]%3-1)*3.76)
		for track in 2:
			if track and not plot[4]: continue
			var w := 1.86 if track else 0.78
			var a: Vector2 = plot[0]+dir*6.28+plot[1]*plot[4] if track else porch
			var b := a+dir*(8.68 if track else 7.24)
			var mat := Color("958786") if track else Color("e6c6a5")
			var u: Vector2 = a-plot[1]*w
			var v: Vector2 = a+plot[1]*w
			var end_l: Vector2 = b-plot[1]*w
			var end_r: Vector2 = b+plot[1]*w
			geo.face(_point(v,sample(v)+0.048),_point(u,sample(u)+0.048),_point(end_l,sample(end_l)+0.048),_point(end_r,sample(end_r)+0.048),mat)
		var begin: Vector2 = walk-plot[1]*9.7
		var end: Vector2 = walk+plot[1]*9.7
		var flank := _point(dir,0)
		_ribbon(geo,_point(begin,sample(begin)),_point(end,sample(end)),flank,flank,-0.73,0.73,0.064,Color("d4c3b4"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var palette: Array = species[biome]
	for i in (214 if biome in [5,7,4] else 147):
		var p := start+Vector2(rng.randf(),rng.randf())*128
		if venue(p,8)>=0 or coverage(p)<0.32 or contact(p).x<11: continue
		var occupied := false
		for x in range(key.x-1,key.x+2):
			for y in range(key.y-1,key.y+2):
				for plot: Array in plots.get(Vector2i(x,y),[]):
					var gap: Vector2 = p-plot[0]
					if gap.length_squared()<14*14 or (absf(gap.dot(plot[1]))<12 and gap.dot(-plot[1].orthogonal())>0 and gap.length_squared()<20*20): occupied = true
		if occupied: continue
		var grove := noise.get_noise_2dv(p*14)
		if i%7==0:
			var h := sample(p)
			if h<=0: continue
			var scale := rng.randf_range(0.55,2.8)
			var color := Color("9a877b") if biome!=2 else Color("be5f42")
			geo.box(_point(p,h-0.18*scale),Vector3(1.54,1.19,1.26)*scale,color,Basis(Vector3.UP,scale),Vector2(0.58,0.74))
		elif grove> -0.06 and i%3:
			plants.append([p,rng.randf_range(0.71,1.62),palette[rng.randi()%3]])
		else: plants.append([p,rng.randf_range(0.7,1.55),["bush","dune","grass","palmetto"][i%4]])

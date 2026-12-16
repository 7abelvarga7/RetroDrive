extends RefCounted
# Each venue has its own racing line, environment, race hour, verge and kerbs.
const NAMES := ["CORAL PROMENADE","MANGO ESTATE","RED MESA","AERO CLUB","PALAZZO VECCHIO",
	"PINE RIDGE","PORT MERIDIAN","CARNIVAL BAY","LAGUNA PALMS","SOLAR VALLEY"]
const HOURS := [1040,540,970,730,870,490,1010,1110,630,925]
const GROUND := ["d8b27f","8eb65b","ce835f","86a67a","caaa87","689668","98919a","647967","f0cf93","c7b068"]
const ACCENT := ["24dfd3","ffc353","ff664c","3988df","ee826c","85d563","ef9d39","fa599b","5acafa","ffc43c"]
const LINES := [
	[0,0, 130,0, 205,50, 205,133, 140,190, -65,190, -142,120, -142,44, -90,0],
	[0,0, 95,0, 196,75, 196,155, 124,204, 65,175, 65,88, -12,88, -12,210, -114,210, -175,111, -115,0],
	[0,0, 183,0, 213,53, 166,105, 78,92, 48,155, 180,198, 180,275, -68,275, -145,185, -50,115, -165,60, -125,0],
	[0,0, 300,0, 352,54, 323,122, 224,122, 177,72, 90,72, 25,155, -139,155, -207,75, -165,0],
	[0,0, 93,0, 93,80, 207,80, 207,206, 132,206, 132,147, 17,147, 17,242, -90,242, -90,130, -166,130, -166,0],
	[0,0, 120,0, 210,87, 140,151, 221,218, 125,310, -50,310, -140,228, -58,170, 45,211, 69,133, -110,87, -101,0],
	[0,0, 217,0, 217,85, 100,85, 100,178, 246,178, 246,260, -36,260, -125,190, -125,120, -15,120, -15,62, -164,62, -164,0],
	[0,0, 97,0, 149,51, 222,51, 267,139, 188,218, 92,132, 22,202, -46,132, -138,212, -217,119, -165,41, -92,0],
	[0,0, 185,0, 290,98, 290,206, 170,310, 73,310, 29,242, 113,205, 176,122, 72,88, -112,228, -193,166, -193,70, -120,0],
	[0,0, 230,0, 319,66, 206,156, 335,242, 208,338, 42,338, -35,254, 117,211, 95,113, -22,113, -145,270, -230,186, -230,52, -155,0]]
const CITIES := ["KEY LENTO","PORT LEONIDA","GLADES"]
const CENTERS := [Vector2.ZERO,Vector2(50,-512),Vector2(-576,0)]
var points := PackedVector2Array()
# Distance to apex, signed bend angle and peak curvature.
var corners := PackedVector3Array()
var total := 0.0
var step := 1.0
var bounds := Rect2()
var width := 7.4
var city := -1
var index := 0

static func cols(town: int) -> int:
	return 4 if town==0 else 3

static func pin(town: int,id: int) -> Vector2:
	var n := cols(town)
	return CENTERS[town]+Vector2(id%n-(n-1)*0.5,id/n-1)*(Vector2(100,60) if town==0 else Vector2(128,128))

static func adjacent(town: int,a: int,b: int) -> bool:
	return a!=b and pin(town,a).distance_to(pin(town,b))<= (100.1 if town==0 else 128.1)

static func valid(town: int,ids: PackedInt32Array) -> bool:
	if town<0 or town>=CITIES.size() or ids.size()<4 or ids.size()>cols(town)*3: return false
	for i in ids.size():
		if ids[i]<0 or ids[i]>=cols(town)*3 or ids.find(ids[i])!=i or not adjacent(town,ids[i-1],ids[i]): return false
	return true

func venue(id: int) -> void:
	index = id
	city = -1
	width = 7.4
	var plan := PackedVector2Array()
	for i in range(0,LINES[id].size(),2): plan.append(Vector2(LINES[id][i],LINES[id][i+1]))
	_bake(plan,37.0)

func streets(town: int,ids: PackedInt32Array) -> bool:
	if not valid(town,ids): return false
	index = 10+town
	city = town
	width = 3.65
	var plan := PackedVector2Array()
	var longest := -1.0
	var first := 0
	for i in ids.size():
		var length := pin(town,ids[i-1]).distance_to(pin(town,ids[i]))
		if length>longest:
			longest = length
			first = i
	plan.append(pin(town,ids[first-1]).lerp(pin(town,ids[first]),0.5))
	for i in ids.size(): plan.append(pin(town,ids[(i+first)%ids.size()]))
	_bake(plan,9.0)
	return true

func _bake(plan: PackedVector2Array,radius: float) -> void:
	var path := Curve2D.new()
	path.bake_interval = 0.7
	path.add_point(plan[0])
	for i in range(1,plan.size()):
		var p := plan[i]
		var a := plan[i-1]
		var b := plan[(i+1)%plan.size()]
		var r := minf(radius,minf(p.distance_to(a),p.distance_to(b))*0.43)
		# Quadratic corner, with tangent straights at both joins.
		var u := p.direction_to(a)*r
		var v := p.direction_to(b)*r
		path.add_point(p+u,Vector2.ZERO,-u*2/3)
		path.add_point(p+v,-v*2/3)
	path.add_point(plan[0])
	total = path.get_baked_length()
	points.resize(ceili(total/1.6))
	step = total/points.size()
	bounds = Rect2(plan[0],Vector2.ZERO)
	for i in points.size():
		points[i] = path.sample_baked(i*step)
		bounds = bounds.expand(points[i])
	corners.clear()

func read_bends() -> void:
	if not corners.is_empty(): return
	var total_angle := 0.0
	var peak := 0.0
	var apex := 0.0
	for i in points.size()+1:
		var s := i*step
		var change := dir(s-step*0.5).angle_to(dir(s+step*0.5)) if i<points.size() else 0.0
		if absf(change)<0.004 or change*total_angle<0:
			if absf(total_angle)>0.34:
				corners.append(Vector3(apex,total_angle,peak))
			total_angle = 0
			peak = 0
		if absf(change)<0.004: continue
		total_angle += change
		var curvature := absf(dir(s-4).angle_to(dir(s+4)))/8.0
		if curvature>peak:
			apex = s
			peak = curvature

func next_bend(s: float) -> Vector3:
	read_bends()
	if corners.is_empty(): return Vector3(INF,0,0)
	var pos := fposmod(s-2,total)
	var index := corners.bsearch(Vector3(pos,-INF,-INF))
	var bend := corners[index%corners.size()]
	bend.x = fposmod(bend.x-pos,total)-2
	return bend

func at(s: float) -> Vector2:
	var t := fposmod(s,total)/step
	var i := floori(t)%points.size()
	return points[i].lerp(points[(i+1)%points.size()],t-floorf(t))

func dir(s: float) -> Vector2:
	return at(s-1.6).direction_to(at(s+1.6))

func side(s: float) -> Vector2:
	return -dir(s).orthogonal()

# Only the travelled section can earn distance, even across a tight hairpin.
func project(p: Vector2,s: float) -> float:
	var best := INF
	var progress := s
	var start := floori(s/step)
	for j in range(start-5,start+6):
		var a := points[posmod(j,points.size())]
		var ab := points[posmod(j+1,points.size())]-a
		var t := clampf((p-a).dot(ab)/ab.length_squared(),0,1)
		var d := p.distance_squared_to(a+ab*t)
		if d<best:
			best = d
			progress = (j+t)*step
	return progress

func clear_of_road(p: Vector2,r: float) -> bool:
	var distance := pow(width+r+0.9,2)
	for i in range(0,points.size(),4):
		if p.distance_squared_to(points[i])<distance: return false
	return true

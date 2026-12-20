extends RefCounted
# Each venue has its own racing line, environment, race hour, verge and kerbs.
const Expansion := preload("res://racing/expansion.gd")
const Book := preload("res://racing/roadbook.gd")
const NAMES := ["CORAL PROMENADE","MANGO ESTATE","RED MESA","AERO CLUB","PALAZZO VECCHIO",
	"PINE RIDGE","PORT MERIDIAN","CARNIVAL BAY","LAGUNA PALMS","SOLAR VALLEY",
	"APEX INTERNATIONAL","COPPER BAJA","FROSTLINE","SUNSEA DUNES","NEON QUAYS",
	"SUMMIT PASS","CYPRESS CROSS","MARLIN SPEEDWAY","IRON PIT","CROWN ENDURANCE",
	"SAPPHIRE GP","DEVIL'S WASH","POLAR SWITCH","BELLA NOTTE","BLACKWATER",
	"SKYLINE 300","TWIN CALDERA","BREAKWATER GT","TIMBERLINE","SUNSET TWELVE"]
const HOURS := [1040,540,970,730,870,490,1010,1110,630,925,805,945,545,1020,1140,960,748,1070,906,1027,754,1005,493,1150,646,912,973,1070,477,1029]
const GROUND := ["d8b27f","8eb65b","ce835f","86a67a","caaa87","689668","98919a","647967","f0cf93","c7b068","769850","b48052","c1d5e0","e1b671","62617b","50745c","7c9344","729556","a2735c","778352",
	"589665","c59761","b7d3de","998589","517a4f","639073","ab6c4a","70958e","688448","cba077"]
const ACCENT := ["24dfd3","ffc353","ff664c","3988df","ee826c","85d563","ef9d39","fa599b","5acafa","ffc43c","ef414a","ffbd43","62baff","e25b3c","ff52bc","a6e057","53ebc5","e64040","ffc14c","bd85ff",
	"27bbff","ff693c","36cbd9","f85481","d5e256","ef593a","fdb642","44eecc","e87a35","b188ff"]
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
const Design := preload("res://racing/track_design.gd")
const RISE := {2:1.82,5:1.74,9:2.08,10:1.85,15:1.81,19:2.08,20:1.93,22:1.32,27:1.85,29:1.31}
var custom := false
var scenery_seed := 0
var districts := preload("res://racing/regions.gd").new()
var height_mode := 1
var custom_ramps := false
var competition := false
var levels := PackedFloat32Array()
var banks := PackedFloat32Array()
var surfaces := PackedByteArray()
var tunnels := PackedByteArray()
var climb := 0.0
var low := 0.0
var high := 0.0
var points := PackedVector2Array()
# Distance to apex, signed bend angle and peak curvature.
var corners := PackedVector3Array()
var changes := PackedInt32Array()
const Conditions := preload("res://racing/conditions.gd")
var conditions := Conditions.new()
var ruts := PackedFloat32Array()
var lips := PackedFloat32Array()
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

func practice(id: int) -> void:
	competition = false
	index = id
	city = -1
	width = 7.4
	var plan := PackedVector2Array()
	for i in range(0,LINES[id].size(),2): plan.append(Vector2(LINES[id][i],LINES[id][i+1]))
	_bake(plan,37.0)

func construct(design: Design) -> void:
	custom = true
	competition = true
	index = Design.THEMES[design.theme]
	scenery_seed = 1+design.seed_id
	height_mode = design.relief
	custom_ramps = design.ramps
	city = -1
	width = Book.WIDTH[index]
	_bake(design.plan(),Book.TURN[index])
	_profile()

func venue(id: int) -> void:
	custom = false
	scenery_seed = 0
	competition = true
	index = id
	city = -1
	width = Book.WIDTH[id]
	var plan := PackedVector2Array()
	if id<LINES.size():
		plan.append(Vector2.ZERO)
		var extension: Array = Book.EXT[id]
		for j in range(0,extension.size(),2):
			plan.append(Vector2(extension[j],extension[j+1]))
		for j in range(2,LINES[id].size(),2):
			plan.append(Vector2(LINES[id][j],LINES[id][j+1])*float(Book.SCALE[id]))
	else:
		var plan_data: Array = Book.EXTRA[id-LINES.size()] if id<Expansion.EDGES.size() else Expansion.PLANS[id-Expansion.EDGES.size()]
		for j in range(0,plan_data.size(),2):
			plan.append(Vector2(plan_data[j],plan_data[j+1]))
	var radius: float = Book.TURN[id]
	if id<Expansion.EDGES.size():
		plan = Expansion.extend(plan,id)
		radius *= 1.64 if id==17 else 1.23
	_bake(plan,radius)
	_profile()

func streets(town: int,ids: PackedInt32Array,radius := 9.0) -> bool:
	if not valid(town,ids): return false
	competition = false
	index = NAMES.size()+town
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
	_bake(plan,radius)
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
		if competition:
			# A constant-radius circular fillet between tangent straights.
			# Keep some straight at the join even on a switchback.
			var dir_in := a.direction_to(p)
			var dir_out := p.direction_to(b)
			var bend := dir_in.angle_to(dir_out)
			if absf(bend)<0.02: continue
			var tangent := tan(absf(bend)*0.5)
			r = minf(radius,minf(p.distance_to(a),p.distance_to(b))*0.46/tangent)
			var start := p-dir_in*r*tangent
			var arc := dir_in.orthogonal()*signf(bend)*r
			var steps := ceili(r*absf(bend)/2.0)
			for k in steps+1:
				path.add_point(start-arc+arc.rotated(bend*k/steps))
			continue
		# Quadratic corner, with tangent straights at both joins.
		var u := p.direction_to(a)*r
		var v := p.direction_to(b)*r
		path.add_point(p+u,Vector2.ZERO,-u*2/3)
		path.add_point(p+v,-v*2/3)
	path.add_point(plan[0])
	total = path.get_baked_length()
	points.resize(ceili(total/(2.0 if competition else 1.6)))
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

func _profile() -> void:
	districts.bake(index,total,scenery_seed)
	var count := points.size()
	levels.resize(count)
	banks.resize(count)
	surfaces.resize(count)
	tunnels.resize(count)
	climb = 0
	low = 0
	high = 0
	var stations: Array = Book.HEIGHTS[index]
	var curves := PackedFloat32Array()
	curves.resize(count)
	lips.resize(count)
	ruts.resize(count)
	changes.clear()
	var relief := PackedFloat32Array()
	relief.resize(count)
	for i in count:
		surfaces[i] = Book.surface(index,float(i)/count)
		match surfaces[i]:
			Book.ROCK: relief[i] = 1.24
			Book.MUD: relief[i] = 1.07
			Book.SAND: relief[i] = 0.92
			Book.GRAVEL,Book.CLAY: relief[i] = 0.7
			Book.SNOW: relief[i] = 0.36
	# Scale custom routes by their lap length. Even short city templates
	# can be turned into mountain passes without a cliff at the grid.
	var relief_scale: float = RISE.get(index,1.0)
	if custom:
		var peak := maxf(1,stations.max()-stations.min())
		relief_scale = total*[0.0004,0.008,0.017,0.029][height_mode]/peak
	for i in count:
		if surfaces[i]!=surfaces[i-1]: changes.append(i)
		var s := i*step
		var u := s/total
		var t := u*(stations.size()-1)
		var j := floori(t)
		var fade := smoothstep(56,158,minf(s,total-s))
		var y := cubic_interpolate(stations[j],stations[j+1],stations[maxi(0,j-1)],stations[mini(j+2,stations.size()-1)],t-j)
		# Ease corrugations and changing crossfall through each material seam.
		# Geometry, tyres, suspension and AI see exactly the same profile.
		var rough := 0.0
		for k in range(-6,7): rough += relief[(i+k+count)%count]*(7-absi(k))/49.0
		if index<Expansion.EDGES.size() and not custom: y *= 1.48
		y *= relief_scale
		y += (sin(s*0.134)*0.117+sin(s*0.323)*0.019)*rough
		levels[i] = y*fade
		tunnels[i] = int(Book.covered(index,u))
		ruts[i] = rough*fade*(0.027+0.016*sin(s*0.19))
		lips[i] = 0.023 if rough>0.42 else (0.054+0.013*cos(PI*i))
		var sweep := dir(s-25).angle_to(dir(s+25))/50.0
		curves[i] = sweep
		var bank := clampf(-sweep*(95 if index==17 else 5.3),-0.31 if index==17 else -0.082,0.31 if index==17 else 0.082)
		banks[i] = fade*(bank*(1.0-0.35*rough)+rough*(0.012*sin(s*0.163)+0.006*cos(s*0.282)))
		if (custom_ramps if custom else index in Book.OFF_ROAD) and rough>0.24:
			# Built-up outside of dirt corners, with a shallower inside lip.
			banks[i] += fade*clampf(-sweep*4.8,-0.064,0.064)*minf(1,rough)
	if custom or RISE.has(index):
		var steep := 0.0
		for i in count: steep = maxf(steep,absf(levels[i]-levels[i-1])/step)
		var limit := 0.168 if custom else 0.19
		if steep>limit:
			for i in count: levels[i] *= limit/steep
	conditions = Conditions.new()
	conditions.bake(index,width,step,surfaces,tunnels,curves,levels,int(custom_ramps) if custom else -1)
	for i in count:
		low = minf(low,levels[i])
		high = maxf(high,levels[i])
		climb += maxf(0,levels[i]-levels[i-1])

# Distance and material at the next tyre transition, wrapping the line.
func next_surface(s: float) -> Vector2:
	if changes.is_empty(): return Vector2(INF,0)
	var j := changes.bsearch(station(s)+1)%changes.size()
	var k := changes[j]
	return Vector2(fposmod(k*step-s,total),surfaces[k])

func station(s: float) -> int:
	return posmod(floori(s/step),points.size())

func elevation(s: float,x := 0.0) -> float:
	if not competition: return 0
	var t := s/step
	var i := posmod(floori(t),points.size())
	var j := (i+1)%points.size()
	return lerpf(levels[i]+x*banks[i],levels[j]+x*banks[j],t-floorf(t))

func rail(s: float,side_sign: float) -> float:
	return width+conditions.extra(s,side_sign) if competition else width

# Piecewise linear sections match the rendered control points. The outside
# face descends again into the gravel trap instead of forming a step.
func profile(i: int,t: float,x: float) -> float:
	var j := (i+1)%points.size()
	var across := absf(x)
	if across>width-1.6:
		var shape := clampf(minf((across-width+1.6)/0.72,(width-across)/0.88),0,1)
		return lerpf(lips[i],lips[j],t)*shape
	var rut := lerpf(ruts[i],ruts[j],t)
	return -rut*minf(1,(width-1.6-across)/(width-3.33))

func contact_y(i: int,t: float,x: float) -> float:
	var j := (i+1)%points.size()
	return lerpf(levels[i]+x*banks[i],levels[j]+x*banks[j],t)+profile(i,t,x)+0.026

func road(s: float,x: float) -> float:
	if not competition: return 0.026
	var t := s/step
	return contact_y(posmod(floori(t),points.size()),t-floorf(t),x)

func grade(s: float) -> float:
	return (elevation(s+3)-elevation(s-3))/6.0

func sample(s: float,x: float,h: float) -> Vector3:
	var p := at(s)+side(s)*x
	return Vector3(p.x,elevation(s,x)+h,p.y)

extends RefCounted

const Terrain := preload("res://world/terrain.gd")
const IDS := ["key","vice","glades","port","ridge"]
const PRISON := Rect2(448,-1200,160,200)
const BRIDGES := [Rect2(261,-8,59,16),Rect2(-320,-8,59,16),Rect2(44,-256,12,99),Rect2(44,-848,12,80),Rect2(370,-1106,78,12)]
const RAIL := [Vector2(446,16),Vector2(706,16),Vector2(706,-112),Vector2(446,-112)]
const RAMPS := [Vector2(-78,-1100),Vector2(178,-1100),Vector2(50,-972),Vector2(673,128)]
const ROAD := Color("655d71")
const TEAL := Color("23d6cc")
const LEMON := Color("ffe0a2")
const LIT := Color(1,0.43,0.31,0.12)
const GLASS := Color("254467")
const CONCRETE := Color("dbccc0")
const VIOLET := Color("925895")
static var districts: Array[Dictionary] = read_data()

static var streets := preload("res://world/streets.gd").new(districts,BRIDGES,PRISON)

static func read_data() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in IDS:
		var row: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/districts/"+id+".json"))
		row.center = Vector2(row.center[0],row.center[1])
		row.extent = Vector2(row.extent[0],row.extent[1])
		row.bounds = Rect2(row.center-row.extent,row.extent*2)
		result.append(row)
	return result

static func district(p: Vector2) -> int:
	if PRISON.has_point(p) or BRIDGES[4].has_point(p): return 4
	for i in range(1,districts.size()):
		if districts[i].bounds.has_point(p): return i
	return 0

static func river(x: float) -> float:
	return Terrain.river(x)

static func channel(p: Vector2) -> bool:
	if p.x < -1216 or p.x >= -268: return false
	return absf(p.y-river(p.x))<Terrain.width(p.x) or absf(p.y+river(-p.x))<Terrain.width(-p.x)

static func land(p: Vector2) -> bool:
	for rect: Rect2 in BRIDGES:
		if rect.has_point(p): return true
	return Terrain.dry(p) or Terrain.road_distance(p)<6.4 or streets.on_grid(p) or Terrain.pier_height(p)>=0

static func underpass(p: Vector2) -> bool:
	if channel(p): return true
	return (absf(p.x)>268 or p.y< -164 or p.y>134) and not Terrain.dry(p)

static func deck(p: Vector2) -> float:
	return Terrain.flyover(p)

# CPU descriptions are immutable while jobs are running.
static var grammar: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/blocks.json"))
static var neighborhoods := preload("res://world/neighborhoods.gd").new()
var navigator := preload("res://world/navigation.gd").new()
var villages := preload("res://world/settlements.gd").new()
var shapes := {}
var trees := {}
var obstacles: Array[Rect2] = []
var lamps: Array[Vector3] = []
var random := RandomNumberGenerator.new()

static func cell(p: Vector2) -> Vector2i:
	return Vector2i((p/128).floor())

func box(p: Vector2,y: float,w: float,h: float,d: float,color: Color,rot := Basis.IDENTITY,taper := Vector2.ONE) -> void:
	var key := cell(p)
	if not shapes.has(key): shapes[key] = []
	shapes[key].append([Vector3(p.x,y,p.y),Vector3(w,h,d),color,rot,taper])

func wall(p: Vector2,w: float,h: float,d: float,color: Color) -> void:
	box(p,h*0.5,w,h,d,color)
	obstacles.append(Rect2(p-Vector2(w,d)*0.5,Vector2(w,d)))

func _init() -> void:
	random.seed = 1991
	lamps.append_array(streets.lamps)
	_city()
	_swamp()
	_port()
	_ridge()
	_blocks()
	villages.layout(self)
	if neighborhoods.count==0: neighborhoods.layout(self)
	lamps.append_array(neighborhoods.lighting)

const Frontage := preload("res://world/frontage.gd")
const ROOFS := [Vector2(544,-64),Vector2(608,-64)]
const TERRACE := 22.4
const LEDGE := Vector2(11,9)
const MARQUEES := [Color(0.21,0.92,0.86,0.31),Color(1,0.55,0.27,0.36),
	Color(0.99,0.4,0.62,0.38),Color(0.52,0.79,1,0.32),Color(1,0.82,0.46,0.38)]

func _tower(p: Vector2,paint: Color,i: int,j: int) -> void:
	var h := random.randi_range(2,9)*3.0
	var terrace := p in ROOFS
	if terrace: h = 18
	var address := Frontage.address(p)
	paint = Frontage.wash(paint,address)
	var style := address%4
	var light: Color = MARQUEES[(address/17)%MARQUEES.size()]
	var stone := paint.lightened(0.29)
	var lobby := 0 if terrace else (address/7)%3-1
	var span := 11.2+style*1.72
	wall(p,26,h,22,paint)
	box(p,h+0.15,26.35,0.3,22.35,stone)
	if terrace:
		# The entire launch zone has one solid surface at the hero's foot height.
		box(p,(h+TERRACE-0.3)/2,22,TERRACE-h-0.3,18,paint)
		box(p,TERRACE-0.16,LEDGE.x*2+0.1,0.32,LEDGE.y*2+0.1,CONCRETE)
		for sign_x: float in [-1,1]:
			for sign_z: float in [-1,1]:
				box(p+Vector2(10.8*sign_x,8.81*sign_z),TERRACE-0.17,0.61,0.22,0.62,light)
	elif style==0:
		for x in [-6,6]:
			box(p+Vector2(x,0),h+1.3,9.5,2.1,15,stone)
			box(p+Vector2(x,0),h+2.44,8.3,0.26,13.6,GLASS)
	elif style==1:
		for tier in 3:
			box(p,h+1+tier*1.31,20-tier*4,1.4,16-tier*3,stone if tier%2==0 else GLASS)
	else:
		var penthouse := p+Vector2(-4 if style==2 else 4,-2)
		box(penthouse,h+1.48,15,2.52,12,GLASS)
		box(penthouse,h+2.86,15.4,0.27,12.4,stone)
		for z in [-6,0,6]:
			box(p+Vector2(8 if style==2 else -8,z),h+0.83,4,1.15,4.2,CONCRETE)
	var pane_h := 1.38+style*0.18
	for floor_no in int(h/3):
		var y := 1.8+floor_no*3
		for side: float in [-1,1]:
			for k in 8:
				var code := posmod(k*13+i*17+floor_no*7+int(side)+j*3,11)
				var pane := GLASS if code<5 else (Color(1,0.72,0.38,0.63) if code<9 else Color(0.48,0.81,0.92,0.68))
				if floor_no>0 or k-lobby not in [3,4] or side<0:
					box(p+Vector2(k*3-10.5,side*11.04),y,2.65-style*0.15,pane_h,0.15,pane)
				box(p+Vector2(13.04*side,k*2.5-8.75),y,0.15,pane_h,2.18,pane)
			if style==1 and floor_no%2==1:
				box(p+Vector2(0,side*11.14),y-1.27,25.64,0.22,0.51,stone)
	if style in [2,3]:
		for x in [-12,12]:
			box(p+Vector2(x,11.14),h*0.5,0.39,h,0.48,stone)
	var entrance := p+Vector2(3*lobby,0)
	box(entrance+Vector2(0,12.12),3.23,span,0.44,2.34,GLASS)
	box(entrance+Vector2(0,12.12),3.51,span+0.24,0.14,2.48,stone)
	box(entrance+Vector2(0,13.32),3.23,span-0.42,0.17,0.1,light)
	box(entrance+Vector2(0,11.19),1.5,5.8,3,0.43,GLASS)
	for side: float in [-1,1]:
		box(entrance+Vector2(side*(span/2-0.73),12.76),1.51,0.32,3.02,0.32,CONCRETE)
		box(entrance+Vector2(side*1.27,11.49),1.33,2.36,2.66,0.19,Color("497488"))

# The meshes, train and boarding points share one arc-length parameter.
const TURN := 15.0
const ARC := TURN*PI/2
const LAP := 776.0-8*TURN+4*ARC

static func station_distance(index: int) -> float:
	var d := ARC*0.5
	for j in index:
		d += RAIL[j].distance_to(RAIL[(j+1)%4])-2*TURN+ARC
	return d

static func track(distance: float) -> Transform2D:
	var d := fposmod(distance,LAP)
	for i in 4:
		var corner: Vector2 = RAIL[i]
		var incoming: Vector2 = RAIL[i-1].direction_to(corner)
		var outgoing := corner.direction_to(RAIL[(i+1)%4])
		if d<ARC:
			var angle := d/TURN
			var center := corner+(outgoing-incoming)*TURN
			var dir := incoming*cos(angle)+outgoing*sin(angle)
			return Transform2D(dir.angle(),center-dir.orthogonal()*TURN)
		d -= ARC
		var length := corner.distance_to(RAIL[(i+1)%4])-TURN*2
		if d<length:
			return Transform2D(outgoing.angle(),corner+outgoing*(TURN+d))
		d -= length
	return Transform2D(0,RAIL[0]+Vector2.UP*TURN)

func _pier(p: Vector2,offset: Vector2) -> void:
	var base := p+offset
	var span := offset.abs()
	if streets.on_grid(base,0.32) or Terrain.road_distance(base)<7.1: return
	box(base,3.72,0.86,7.44,0.86,CONCRETE)
	box(base,0.45,1.14,0.9,1.14,GLASS)
	box(p+offset*0.5,7.43,span.x+1.35,0.61,span.y+1.35,GLASS)
	box(base,6.82,1.12,0.58,1.12,TEAL)

func _city() -> void:
	for i in 4:
		var a: Vector2 = RAIL[i]
		var b: Vector2 = RAIL[(i+1)%4]
		var t := a.direction_to(b)
		var start := station_distance(i)-ARC*0.5
		for j in 12:
			var at := track(start+ARC*(j+0.5)/12.0)
			var rot := Basis(Vector3.UP,atan2(at.x.x,at.x.y))
			box(at.origin,8,1.13,0.65,ARC/12+0.12,CONCRETE,rot)
			box(at.origin,8.35,0.41,0.09,ARC/12+0.06,GLASS,rot)
		var length := a.distance_to(b)-2*TURN
		var center := (a+b)*0.5
		box(center,8,absf(t.x)*length+absf(t.y)*1.13,0.65,absf(t.y)*length+absf(t.x)*1.13,CONCRETE)
		box(center,8.35,absf(t.x)*length+absf(t.y)*0.41,0.09,absf(t.y)*length+absf(t.x)*0.41,GLASS)
		for j in range(7,int(length),22):
			var p := a+t*(TURN+j)
			_pier(p,Vector2(signf(a.x-576)*5.6,0) if t.y else Vector2.ZERO)
		var outward := Vector2(signf(a.x-576),0)
		var base := a+outward*5.7
		var south := 1.0 if a.y>0 else -1.0
		var platform := a-outward*0.36-Vector2(0,south*3)
		box(platform,7.78,13.6,0.57,8.1,TEAL)
		box(platform,8.07,13.3,0.09,7.9,CONCRETE)
		box(base,4,1.86,8,2.1,GLASS)
		box(base+Vector2(0,1.09),2.25,1.43,4.5,0.18,TEAL)
		for j in [1,3,5,7]: box(base,j,1.94,0.18,2.18,CONCRETE)
		for part: float in [-1.5,1.5]:
			box(base+Vector2(0,part),9.44,0.21,2.84,0.21,GLASS)
		box(base,10.91,3.84,0.29,5.4,TEAL)
		box(base,10.72,3.57,0.12,5.11,LEMON)
		_pier(a+Vector2(0,-south*4),outward*5.6)
	for z in range(-88,88,4):
		var a := deck(Vector2(576,z))
		var b := deck(Vector2(576,z+4))
		box(Vector2(576,z+2),(a+b)*0.5-0.12,11.3,0.36,sqrt(16+(a-b)*(a-b)),ROAD,Basis(Vector3.RIGHT,atan((a-b)/4)))
		var pitch := Basis(Vector3.RIGHT,atan((a-b)/4))
		var length := Vector2(4,a-b).length()
		for side in [-1,1]:
			box(Vector2(576+side*5.47,z+2),(a+b)*0.5+0.23,0.34,0.34,length+0.02,CONCRETE,pitch)
			box(Vector2(576+side*4.94,z+2),(a+b)*0.5+0.081,0.14,0.02,length,LEMON,pitch)
		if z%8==0: box(Vector2(576,z+2),(a+b)*0.5+0.081,0.14,0.02,length*0.82,LEMON,pitch)
		if z%16 == 0 and abs(z)>10:
			box(Vector2(572,z),a/2,0.7,maxf(a,0.1),1,CONCRETE)

func _swamp() -> void:
	for i in 10:
		var p := Vector2(-790+i*48,0)
		p.y = river(p.x)-26
		if streets.on_grid(p,7) or Terrain.road_distance(p)<13: continue
		for x in [-4,4]:
			for z in [-3,3]:
				box(p+Vector2(x,z),1,0.35,2,0.35,Color("613d39"))
		var paint: Color = [Color("c6765c"),Color("679e99"),Color("d09d67"),Color("9394b8"),Color("b77b84")][i%5]
		var roof: Color = [Color("417a82"),Color("8d5054"),Color("485778")][i%3]
		var door := -2.32 if i%2 else 2.32
		box(p,3.6,10,3.8,8,paint)
		obstacles.append(Rect2(p-Vector2(5,4),Vector2(10,8)))
		box(p,6,11.35,1.34,9.5,roof,Basis.IDENTITY,Vector2(0.92 if i%3 else 0.37,0.22 if i%3 else 0.88))
		box(p+Vector2(door,4),2.97,1.46,2.58,0.19,GLASS)
		box(p+Vector2(door,4.1),3.51,1.18,0.93,0.09,Color(1,0.74,0.44,0.61))
		for column in 2+i%3:
			var x := -door+(column-(1+i%3)*0.5)*1.11
			box(p+Vector2(x,4),3.7,0.97,1.36,0.18,GLASS)
			box(p+Vector2(x,4.1),3.7,0.79,1.15,0.08,LEMON)
		box(p+Vector2(0,4.68),1.58,10.19,0.26,1.5,Color("9e725f"))
		if i%2:
			box(p+Vector2(0,4.86),4.74,10.54,0.18,2.01,roof)
			for x in [-4.7,4.7]: box(p+Vector2(x,5.2),3.1,0.16,3.14,0.16,CONCRETE)
		for step in 6:
			box(p+Vector2(door,5.52+step*0.386),1.46-step*0.238,2.12,0.25,0.39,Color("b78b65"))
		box(p+Vector2(door,11.78),0.1,3,0.24,8.48,Color("c4966e"))

func _port() -> void:
	for i in 7:
		if i == 3: continue
		var p := Vector2(-205+i*85,-664)
		wall(p,42,9,32,Color("668aa6"))
		box(p,10,44,2,35,CONCRETE,Basis.IDENTITY,Vector2(0.8,0.93))
		box(p+Vector2(0,-16),4,32,8,0.24,GLASS)
		for x in [-18,18]:
			box(p+Vector2(x,-16.3),4.2,1.2,8.4,0.4,LEMON)
			box(p+Vector2(x,-16.68),7.5,1.2,0.44,0.45,LIT)
		for x in range(-14,15,4):
			box(p+Vector2(x,16.1),5.7,3.15,1.66,0.18,GLASS)
			box(p+Vector2(x,-16.2),4,0.14,8,0.18,CONCRETE)
		for x in [-12,0,12]: box(p+Vector2(x,0),10.7,2.2,1,21,Color("92deeb"))
	for x in [-218,-163,-116,-32,94,140,212,290]:
		for z in [-603,-567,-477,-430]:
			var p := Vector2(x,z)
			# Keep the turning aisle clear, with a separate outlined loading pad.
			box(p+Vector2(8,0),0.006,25,0.032,23,Color("898590"))
			for dx in [-3,19]:
				box(p+Vector2(dx,0),0.028,0.18,0.01,21,LEMON)
				for dz in [-9,9]:
					box(p+Vector2(dx,dz),0.54,0.29,1.08,0.29,LEMON)
					box(p+Vector2(dx,dz),0.71,0.31,0.21,0.31,GLASS)
			var light := p+Vector2(-3,-9)
			box(light,2.92,0.15,5.84,0.15,GLASS)
			box(light,5.82,1.6,0.27,0.56,Color(1,0.79,0.4,0.2))
			lamps.append(Vector3(light.x,5.7,light.y))
			for j in 5:
				var at := p+Vector2(j*4,0)
				var color: Color = [TEAL,VIOLET,Color("e9614b"),GLASS][random.randi()%4]
				var h := 2.8 if (x+z+j)%3==0 else 5.6
				wall(at,3.2,h,14,color)
				for yd in [0.17,h-0.17,h*0.5]:
					box(at,yd,3.29,0.11,14.09,color.lightened(0.24))
				for dx in [-1.14,0,1.14]:
					box(at+Vector2(dx,0),h*0.5,0.09,h-0.2,14.18,CONCRETE)
				box(at+Vector2(0.56,0),h-0.66,0.7,0.47,14.25,LEMON)
				for dz in range(-6,7,2):
					box(at+Vector2(0,dz),h*0.5,3.27,h+0.055,0.14,color.darkened(0.19))
	for z in range(-617,-388,45):
		if streets.on_grid(Vector2(-248,z),7): continue
		var p := Vector2(344,z)
		wall(p,2,18,2,LEMON)
		box(p,18,44,1,1,LEMON)
		box(p+Vector2(15,0),14,0.14,8,0.14,GLASS)
		box(p+Vector2(15,0),9,5,3,3,LIT)
		var tank := Vector2(-248,z)
		obstacles.append(Rect2(tank-Vector2.ONE*5.6,Vector2.ONE*11.2))
		_storage_tank(tank,posmod(z/45,4))

func _storage_tank(p: Vector2,index: int) -> void:
	var paint := CONCRETE.lerp(Color("8193a1"),0.17*index)
	var stripe: Color = [TEAL,LEMON,Color("ef6146"),Color("519ab3")][index]
	# Apothem of the ten-sided drum. Bands and handrail follow the perimeter.
	var radius := 5.91
	var span := 2*radius*tan(PI/10)
	for j in 5:
		var axis := Basis(Vector3.UP,j*PI/5)
		box(p,4,2*radius,8,span,paint,axis)
		for h: float in [0.31,2.34,5.94,7.84]:
			box(p,h,2*radius+0.13,0.49 if h==5.94 else 0.123,span+0.056,stripe if h==5.94 else GLASS,axis)
		box(p,8.09,2*radius+0.24,0.19,span+0.09,paint.lightened(0.11),axis)
	for j in 10:
		var yaw := j*TAU/10
		var edge := p+Vector2(cos(yaw),-sin(yaw))*(radius-0.43)
		box(edge,8.94,0.085,0.11,span-0.24,LEMON,Basis(Vector3.UP,yaw))
		box(edge,8.52,0.093,0.81,0.093,GLASS)
	for dx in [-0.46,0.46]:
		box(p+Vector2(dx,radius+0.19),4.55,0.105,9.1,0.11,LEMON)
	for j in 20: box(p+Vector2(0,radius+0.19),0.4+j*0.44,0.96,0.078,0.1,GLASS)
	box(p,8.35,2,0.53,2,GLASS)
	box(p,8.64,2.2,0.16,2.2,stripe)
	for i in 2:
		box(p+Vector2(2.56+i*0.83,-1.2),8.63,0.36,1.03,0.36,GLASS)
		box(p+Vector2(2.56+i*0.83,-1.2),9.17,0.47,0.18,0.47,LIT)

func _ridge() -> void:
	for side in [-1,1]:
		wall(Vector2(528,-1100+side*75),130,6,2,GLASS)
		wall(Vector2(590,-1100+side*37),2,6,76,GLASS)
		wall(Vector2(464,-1100+side*43),2,6,64,GLASS)
		for x in [464,590]:
			var p := Vector2(x,-1100+side*75)
			box(p,6,6,12,6,CONCRETE)
			box(p,12,8,1,8,LIT)
		for x in [489,530,566]:
			wall(Vector2(x,-1100+side*38),23,6,34,Color("958e88"))
			for i in 6:
				box(Vector2(x-9+i*3,-1100+side*20.9),3,1,2,0.2,GLASS)

func _blocks() -> void:
	for rule: Dictionary in grammar.rules:
		for i in int(rule.repeat[0]):
			for j in int(rule.repeat[1]):
				var p := Vector2(rule.origin[0]+i*rule.step[0],rule.origin[1]+j*rule.step[1])
				var color := Color(rule.palette[(i+j*3)%rule.palette.size()])
				match rule.kind:
					"suburb","yard":
						if streets.on_grid(p,10) or Terrain.road_distance(p)<14: continue
						for area in obstacles:
							if area.grow(11).has_point(p):
								p = Vector2.INF
								break
						if not p.is_finite() or Terrain.height(p)>0.02: continue
						var style := posmod(hash(Vector2i(p)),7)
						var paint := preload("res://world/frontage.gd").wash(color,style*233)
						var frontage := (style%3-1)*4.6
						var roof: Color = [GLASS,Color("af5146"),Color("498e8b"),Color("866982")][style%4]
						wall(p,15,4,10,paint)
						box(p,4,15.9,0.3,10.9,CONCRETE)
						var taper := Vector2(0.91,0.95)
						if rule.kind=="suburb": taper = Vector2(0.93,0.12) if style%2 else Vector2(0.12,0.87)
						box(p,4.92,16.2,1.92,11.2,roof,Basis.IDENTITY,taper)
						for x in [-4.6,0,4.6]:
							var door: bool = is_equal_approx(x,frontage)
							box(p+Vector2(x,5),1.32 if door else 2,2 if door else 2.95,2.64 if door else 1.78,0.22,GLASS if door else LIT)
							box(p+Vector2(x,5.19),2.95,3.29,0.19,0.42,CONCRETE)
						box(p+Vector2(frontage,5.72),3.21,4.08,0.22,1.77,roof)
					"beach":
						if streets.on_grid(p,3) or Terrain.road_distance(p)<10 or not Terrain.dry(p): continue
						box(p,1.3,0.13,2.6,0.13,GLASS)
						box(p,2.6,4,0.8,4,color,Basis(Vector3.UP,i),Vector2(0.18,0.18))
						box(p+Vector2(2,2),0.06,1.3,0.08,2.8,color)
					"swamp":
						p.y = river(p.x)+14
						if streets.on_grid(p,3): continue
						for k in 8:
							box(p+Vector2(k*0.3,0),0.5,0.13,random.randf_range(0.7,1.7),0.11,color,Basis(Vector3.BACK,0.25*sin(k)))
					"city":
						if j==3 or p.distance_to(Vector2(382,66))<40: continue
						if absf(p.y)==128: p.y += signf(p.y)*26
						_tower(p,color,i,j)
	# Vehicle courts and covered forecourts between the two central avenues.
	for row in [[389,14,62,LEMON],[500,138,72,TEAL],[-45,-499,58,LEMON]]:
		var center := Vector2(row[0],row[1])
		var width: int = row[2]
		box(center,0.024,width,0.04,10,Color("8c8792"))
		for x in range(-width/2+2,width/2,6):
			box(center+Vector2(x,1),0.05,0.1,0.01,6,CONCRETE)
			box(center+Vector2(x,4),0.13,1.2,0.17,0.24,row[3])
	for p: Vector2 in [Vector2(525,24),Vector2(416,25)]:
		var paint := TEAL if p.x==525 else LEMON
		wall(p+Vector2(0,5),18,4.6,10,GLASS)
		box(p,4.8,20,0.25,4,paint)
		for x in [-8,0,8]:
			box(p+Vector2(x,0),2.4,0.34,4.8,0.34,CONCRETE)
		for z in [1,2,3]:
			box(p+Vector2(0,-0.15),z,15.6,0.15,0.18,LIT)
	for p: Vector2 in [Vector2(-631,58),Vector2(-576,-186),Vector2(-63,-490)]:
		for x in [-3,3]: box(p+Vector2(x,0),1.82,0.23,3.64,0.23,GLASS)
	var stadium := Vector2(382,66)
	for i in 24:
		var angle := TAU*i/24
		box(stadium+Vector2.from_angle(angle)*24,3.5,7,7,7,CONCRETE,Basis(Vector3.UP,-angle))
		box(stadium+Vector2.from_angle(angle)*24,7,7,0.7,7,TEAL,Basis(Vector3.UP,-angle))
	box(stadium,0.1,30,0.1,35,Color("47a16a"))
	for i in range(-12,13,4): box(stadium+Vector2(0,i),0.17,30,0.04,0.15,LEMON)
	for p: Vector2 in [Vector2(544,-64),Vector2(608,-64)]:
		box(p,22.1,23,0.4,19,GLASS)
		for x in [-2,2]: box(p+Vector2(x,0),22.34,0.6,0.1,6,LEMON)
		box(p,22.34,4,0.1,0.6,LEMON)
		box(p+Vector2(8,0),23,5,0.24,4,LIT,Basis(Vector3.BACK,0.32))
	for i in 8:
		box(Vector2(723+4*i,77),2.6,1,5.2,1,TEAL)
	box(Vector2(736,77),5.5,35,1,5,VIOLET)
	for x in [536,540,544,548,552]:
		box(Vector2(x,-52),3,1,6,1,CONCRETE)
	box(Vector2(544,-52),6.4,21,1,3,LEMON)
	for z in [-7,7]: wall(Vector2(655,z),46,5,1,GLASS)
	box(Vector2(655,0),5.3,46,0.7,15,CONCRETE)
	for x in range(634,679,5): box(Vector2(x,0),4.86,0.4,0.12,11,LIT)

static func lane(id: int,side: int) -> PackedVector2Array:
	var c: Vector2 = districts[id].center
	var path := PackedVector2Array()
	# Westbound traffic passes underneath. The second circuit climbs the flyover.
	if id==1 and side<0:
		for p in [Vector2(2,125),Vector2(2,-125),Vector2(-125,-125),Vector2(-125,125)]:
			path.append(c+p)
	else:
		for p in [Vector2(-125,-3),Vector2(125,-3),Vector2(125,125),Vector2(-125,125)]:
			path.append(c+p*side)
	return path

static func elevation(p: Vector2,vertical: bool) -> float:
	if vertical: return deck(p)
	return 0

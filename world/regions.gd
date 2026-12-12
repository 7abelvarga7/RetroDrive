extends RefCounted

const IDS := ["key","vice","glades","port","ridge"]
const PRISON := Rect2(448,-1200,160,200)
const BRIDGES := [Rect2(261,-8,59,16),Rect2(-320,-8,59,16),Rect2(44,-256,12,99),Rect2(44,-848,12,80),Rect2(370,-1106,78,12)]
const RAIL := [Vector2(446,16),Vector2(706,16),Vector2(706,-112),Vector2(446,-112)]
const RAMPS := [Vector2(-78,-1100),Vector2(178,-1100),Vector2(50,-972),Vector2(704,128)]
const ROAD := Color("655d71")
const TEAL := Color("23d6cc")
const LEMON := Color("ffe0a2")
const LIT := Color(1,0.43,0.31,0.12)
const GLASS := Color("254467")
const CONCRETE := Color("dbccc0")
const VIOLET := Color("925895")
static var districts: Array[Dictionary] = read_data()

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
	return 66+roundf(3*sin(floorf(x/8)*0.21))*8

static func channel(p: Vector2) -> bool:
	if p.x < -832 or p.x >= -320: return false
	return absf(p.y-river(p.x)) < 13 or absf(p.y+river(-p.x)) < 13

static func land(p: Vector2) -> bool:
	for rect: Rect2 in BRIDGES:
		if rect.has_point(p): return true
	if PRISON.has_point(p): return true
	var id := district(p)
	return id > 0 and (id != 2 or not channel(p) or absf(wrapf(p.x+576,-64,64)) < 6)

static func deck(p: Vector2) -> float:
	if absf(p.x-576)<5.6:
		return clampf((88-absf(p.y))*0.15,0,6)
	return 0

# CPU descriptions are immutable while jobs are running.
static var grammar: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/blocks.json"))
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

func road(p: Vector2,length: float,vertical: bool,width := 12.0,dirt := false) -> void:
	var axis := Vector2.DOWN if vertical else Vector2.RIGHT
	var span := Vector2(width,8) if vertical else Vector2(8,width)
	var count := roundi(length/8)
	for j in count:
		var at := p+axis*((j+0.5)*length/count-length/2)
		var size := span+axis*(length/count-8)
		box(at,0.008 if vertical else 0.002,size.x,0.072,size.y,Color("b28358") if dirt else ROAD)
		if not dirt:
			box(at,0.056 if vertical else 0.051,0.15 if vertical else 4,0.006,4 if vertical else 0.15,LEMON)
		if j%5 == 0:
			var pole := at+axis.orthogonal()*(width/2+0.6)
			box(pole,2.2,0.14,4.4,0.14,GLASS)
			box(pole,4.36,0.65,0.22,0.65,Color(1,0.87,0.5,0.18))
			lamps.append(Vector3(pole.x,4.3,pole.y))

func _init() -> void:
	random.seed = 1991
	for bridge: Rect2 in BRIDGES:
		var vertical := bridge.size.y>bridge.size.x
		if bridge.position.x==261:
			road(Vector2(269.5,0),17,false,16)
			road(Vector2(309,0),22,false,16)
			continue
		road(bridge.get_center(),maxf(bridge.size.x,bridge.size.y),vertical,minf(bridge.size.x,bridge.size.y))
	for id in range(1,5):
		var row := districts[id]
		var c: Vector2 = row.center
		var r: Vector2 = row.extent
		for x in range(int(-r.x),int(r.x),8):
			var p := c+Vector2(x+4,0)
			if id == 2:
				var north := -river(-p.x)
				var south := river(p.x)
				for segment in [[-r.y,north-13],[north+13,south-13],[south+13,r.y]]:
					box(p+Vector2(0,(segment[0]+segment[1])/2),-0.45,8,0.9,segment[1]-segment[0],Color(row.color))
			else:
				for offset in [-0.5,0.5]:
					box(p+Vector2(0,r.y*offset),-0.45,8,0.9,r.y,Color(row.color))
			for side in [-1,1]:
				box(p+Vector2(0,(r.y-3)*side),0,8,0.03,6,Color("eace93"))
		for n in [-128,0,128]:
			road(c+Vector2(0,n),r.x*2,false,16 if n==0 else 12,id==4 or id==2)
			road(c+Vector2(n,0),r.y*2,true,12,id==4)
		for i in 330:
			var p := c+Vector2(random.randf_range(15,r.x-8)*(-1 if i%2 else 1),random.randf_range(15,r.y-8)*(-1 if i%3 else 1))
			if not land(p) or absf(wrapf(p.x-c.x,-64,64))<12 or absf(wrapf(p.y-c.y,-64,64))<12: continue
			if id == 3 or id == 1 and i%4: continue
			var key := cell(p)
			if not trees.has(key): trees[key] = []
			trees[key].append([p,random.randf_range(0.65,1.45),id])
	_city()
	_swamp()
	_port()
	_ridge()
	_blocks()

func _tower(p: Vector2,paint: Color,i: int,_j: int) -> void:
	var h := random.randi_range(2,9)*3.0
	if p in [Vector2(544,-64),Vector2(608,-64)]: h = 18
	wall(p,26,h,22,paint)
	box(p,h+1,21,2,17,paint.lightened(0.15))
	box(p,h+2.5,12,1,10,GLASS)
	for floor_no in int(h/3):
		var y := 1.8+floor_no*3
		for side in [-1,1]:
			box(p+Vector2(0,side*11),y,24,1.65,0.1,GLASS)
			box(p+Vector2(13*side,0),y,0.1,1.65,20,GLASS)
			for k in 8:
				if (k+i+floor_no*5)%3 == 0: continue
				var glow := Color(1,0.8,0.43,0.62) if k%2 else Color(0.42,0.93,1,0.61)
				box(p+Vector2(k*3-10.5,side*11.09),y,2.15,1.33,0.08,glow)
				box(p+Vector2(13.09*side,k*2.5-8.75),y,0.08,1.33,1.8,glow)
	for k in 3:
		box(p+Vector2(0,11.8),3.1+k*0.32,24-k*2,0.2,1.8,LIT if k%2 else Color(0.23,1,0.93,0.07))
	box(p+Vector2(0,11.36),1.45,4,2.9,0.28,GLASS)

func _city() -> void:
	for i in 4:
		var a: Vector2 = RAIL[i]
		var b: Vector2 = RAIL[(i+1)%4]
		var v := b-a
		var mid := (a+b)*0.5
		box(mid,8,absf(v.x)+1,0.65,absf(v.y)+1,CONCRETE)
		for j in range(0,int(v.length()),22):
			box(a+v.normalized()*j,4,0.7,8,0.7,GLASS)
		box(a,7.8,8,0.5,8,TEAL)
	for z in range(-88,88,4):
		var a := deck(Vector2(576,z))
		var b := deck(Vector2(576,z+4))
		box(Vector2(576,z+2),(a+b)*0.5-0.12,11.3,0.36,sqrt(16+(a-b)*(a-b)),ROAD,Basis(Vector3.RIGHT,atan((a-b)/4)))
		if z%16 == 0 and abs(z)>10:
			box(Vector2(572,z),a/2,0.7,maxf(a,0.1),1,CONCRETE)

func _swamp() -> void:
	for i in 10:
		var p := Vector2(-790+i*48,0)
		p.y = river(p.x)-26
		if absf(wrapf(p.x+576,-64,64))<14: continue
		for x in [-4,4]:
			for z in [-3,3]:
				box(p+Vector2(x,z),1,0.35,2,0.35,Color("613d39"))
		box(p,3.6,10,3.8,8,Color("bb754d"))
		obstacles.append(Rect2(p-Vector2(5,4),Vector2(10,8)))
		box(p,6,12,1.3,10,TEAL,Basis.IDENTITY,Vector2(0.83,0.23))
		box(p+Vector2(0,4),3.6,4,1,0.18,LEMON)
		box(p+Vector2(0,11),0.1,3,0.24,10,Color("c4966e"))
	road(Vector2(-576,-174),380,false,19)
	for x in range(-744,-400,12):
		box(Vector2(x,-183),0.18,0.4,0.24,0.4,LIT)

func _port() -> void:
	for z in [-706,-330]:
		road(Vector2(50,z),600,false,28)
		for x in range(-240,350,10):
			for side in [-13,13]:
				box(Vector2(x,z+side),0.21,0.5,0.24,0.5,LIT)
	for i in 7:
		if i == 3: continue
		var p := Vector2(-205+i*85,-660)
		wall(p,42,9,32,Color("668aa6"))
		box(p,10,44,2,35,CONCRETE,Basis.IDENTITY,Vector2(0.8,0.93))
		box(p+Vector2(0,-16),4,32,8,0.24,GLASS)
	for x in [-218,-163,-116,-32,94,140,212,290]:
		for z in [-603,-567,-477,-430]:
			var p := Vector2(x,z)
			for j in 5:
				var at := p+Vector2(j*4,0)
				wall(at,3.2,5.6,14,[TEAL,VIOLET,Color("e9614b"),GLASS][random.randi()%4])
				for yd in [1,3,5]:
					box(at,yd,3.24,0.15,14.1,CONCRETE)
	for z in range(-636,-388,45):
		var p := Vector2(344,z)
		box(p,9,2,18,2,LEMON)
		box(p,18,44,1,1,LEMON)
		box(p+Vector2(15,0),14,0.14,8,0.14,GLASS)
		box(p+Vector2(15,0),9,5,3,3,LIT)
		var tank := Vector2(-248,z)
		for j in 5:
			box(tank,4,12,8,4,CONCRETE,Basis(Vector3.UP,j*PI/5))
		box(tank,6,12.1,0.5,5,LIT)

func _ridge() -> void:
	for x in [-200,-130,-15,108,265,325]:
		for z in [-1290,-1166,-1037,-902]:
			var p := Vector2(x,z)
			var h := random.randf_range(10,32)
			box(p,h/2,62,h,54,Color("77797b"),Basis.IDENTITY,Vector2(0.31,0.31))
			box(p,h,21,1,18,Color("a4b977"))
			obstacles.append(Rect2(p-Vector2(31,27),Vector2(62,54)))
	for p: Vector2 in RAMPS:
		box(p,0.81,8.2,0.28,5,Color("ee9541"),Basis(Vector3.BACK,0.21))
		for x in [-2,0,2]:
			box(p+Vector2(x,0),0.96+x*0.21,0.55,0.1,5.05,LEMON,Basis(Vector3.BACK,0.21))
	box(PRISON.get_center(),-0.5,160,1,200,Color("bdb393"))
	road(PRISON.get_center(),160,false)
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
						if absf(wrapf(p.x-50,-64,64))<19: continue
						for area in obstacles:
							if area.grow(11).has_point(p):
								p = Vector2.INF
								break
						if not p.is_finite(): continue
						wall(p,15,4,10,color)
						box(p,5,17,2,12,GLASS,Basis.IDENTITY,Vector2(0.93,0.26 if rule.kind=="suburb" else 0.95))
						for x in [-5,0,5]:
							box(p+Vector2(x,5),2,2,2.2,0.22,LEMON)
					"beach":
						box(p,1.3,0.13,2.6,0.13,GLASS)
						box(p,2.6,4,0.8,4,color,Basis(Vector3.UP,i),Vector2(0.18,0.18))
						box(p+Vector2(2,2),0.06,1.3,0.08,2.8,color)
					"swamp":
						p.y = river(p.x)+14
						for k in 8:
							box(p+Vector2(k*0.3,0),0.5,0.13,random.randf_range(0.7,1.7),0.11,color,Basis(Vector3.BACK,0.25*sin(k)))
					"city":
						if j==3: continue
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

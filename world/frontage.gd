extends RefCounted
# Local +Z always faces the road. The foundation fits the parcel's collision box.
const Geometry := preload("res://art/geometry.gd")
const Streets := preload("res://world/streets.gd")
const Letters := preload("res://art/letters.gd")
const Terrain := preload("res://world/terrain.gd")
const WALL := [Color("ffbe8b"),Color("8accc0"),Color("e69588"),Color("ffdf94"),Color("8aa9cc"),Color("fff1c9")]
const ROOF := [Color("c75e43"),Color("327c79"),Color("586285"),Color("a04751")]
const TRIM := [Color("ee5365"),Color("00b8bb"),Color("fa8d37"),Color("9165c7"),Color("4199d4")]
const SIGNS := [[],["MAMBO","LUNA","ORBIT","FLORA"],["GATOR","JAX","TIKI","REED"],["PORT 7","DOCK","RICO","NOVA"],["SUMMIT","PINES","ALTO","RIDGE"],["MANGO","OLA","CORAL","SUNSET"]]
const CREAM := Color("fff0ca")
const INK := Color("2b2643")
const GLASS := Color("304d67")
const LIGHT := Color(1,0.79,0.39,0.62)
const WALK := Color("dfc89e")
const WOOD := Color("93614c")
var g: Geometry
var frame: Transform2D
var rot: Basis
var seed_id: int
var biome: int
var plants: Array

func _pos(x: float,y: float,z: float) -> Vector3:
	var p := frame*Vector2(x,z)
	return Vector3(p.x,y,p.y)

func _box(x: float,y: float,z: float,w: float,h: float,d: float,c: Color,taper := Vector2.ONE) -> void:
	g.box(_pos(x,y,z),Vector3(w,h,d),c,rot,taper)

func _pave(x: float,z: float,w: float,d: float,h: float,c: Color) -> void:
	g.face(_pos(x-w/2,h,z+d/2),_pos(x+w/2,h,z+d/2),_pos(x+w/2,h,z-d/2),_pos(x-w/2,h,z-d/2),c)

func _plant(x: float,z: float,kind: String,scale: float) -> void:
	plants.append([frame*Vector2(x,z),scale,kind,true])

func bake(geo: Geometry,poses: Array,parcel: Array) -> void:
	g = geo
	plants = poses
	frame = parcel[0]
	rot = Basis(Vector3.UP,-frame.get_rotation())
	var kind: String = parcel[1]
	seed_id = posmod(hash(Vector2i(frame.origin.round())),999983)
	biome = parcel[3]
	var highway: bool = parcel[4]
	var paint: Color = WALL[(seed_id/3)%WALL.size()]
	var accent: Color = TRIM[(seed_id/7)%TRIM.size()]
	var shop := kind in ["shop","garage","hotel"]
	if highway:
		_pave(0,11.34,16.7,2.04,0.033,WALK)
		for x in [-6,-2,2,6]: _pave(x,11.34,0.088,2.0,0.04,Color("b99d83"))
		if shop or parcel[2]%2: Streets.lamp(g,frame*Vector2(-6.92,10.5),frame.y)
	if shop:
		_store(kind,paint,accent)
	else:
		_home(kind,paint,ROOF[(seed_id/5)%4])
	# Place tall canopies near the frontage, away from roof ridges.
	_plant(-7.85,6.85,Terrain.tree_kind(biome,seed_id),1.02)
	_plant(7.89,-3.1,Terrain.tree_kind(biome,seed_id+1),0.81)
	for i in 4: _plant(-7.2+i*0.22,2.2+i*1.24,"bush",0.76+0.13*(i%2))

func _home(kind: String,paint: Color,roof: Color) -> void:
	var stilt := kind=="stilt"
	var rustic := kind=="lodge" or stilt
	if rustic: paint = Color("b36c4b") if seed_id%2 else Color("e19759")
	var base := 1.1 if stilt else 0.29
	_pave(5.8,5,3.47,11.52,0.042,Color("b59d86") if rustic else WALK)
	_pave(-1.25,8.1,1.52,5.42,0.044,WALK)
	if stilt:
		for x in [-5.6,-1.25,3.1]:
			for z in [-4,4]: _box(x,0.56,z,0.42,1.24,0.42,WOOD)
	else: _box(-1.25,0.14,0,9.6,0.31,9.08,Color("897279"))
	_box(-1.25,base+1.54,0,9.5,3.08,9,paint)
	for i in 5:
		_box(-1.25,base+0.38+i*0.55,0,9.54,0.057,9.04,paint.darkened(0.15))
	for x in [-4.3,1.8]:
		_box(x,base+1.72,0,1.88,1.48,9.10,CREAM)
		_box(x,base+1.72,0,1.64,1.27,9.16,LIGHT if seed_id%3 else GLASS)
		_box(x,base+1.72,0,0.1,1.38,9.22,INK)
		_box(x,base+1.83,0,1.68,0.1,9.24,INK)
	for z in [-2,1.8]:
		_box(-1.25,base+1.74,z,9.61,1.23,1.6,GLASS)
		_box(-1.25,base+1.12,z,9.78,0.12,1.85,CREAM)
	_box(-1.25,base+1.18,4.58,1.26,2.36,0.22,roof.darkened(0.24))
	_box(-0.84,base+1.15,4.73,0.12,0.12,0.12,LIGHT)
	_box(-1.25,base+3.12,0,10.4,0.23,9.85,CREAM)
	_box(-1.25,base+4.17,0,10.52,2.08,9.93,roof,Vector2(0.79,0.05))
	_box(1.55,base+4.63,-1.6,0.87,1.86,0.9,WOOD)
	_box(-1.25,base+2.71,5.29,4.3,0.27,1.65,roof)
	for x in [-3.1,0.6]: _box(x,base+1.36,5.9,0.15,2.62,0.15,CREAM)
	_box(-1.25,base*0.5,5.32,4,base,1.73,WOOD if rustic else CREAM)
	for j in (4 if stilt else 1):
		_box(-1.25,base*(0.4-j*0.1),6.36+j*0.37,1.95,base*(0.8-j*0.2),0.38,WALK)
	for x in [2.1,3.1,-4.5,-5.5]: _plant(x,5.42,"bush",0.88)
	_plant(-5,8.75,Terrain.tree_kind(biome,seed_id+2),0.9)
	_box(3.1,0.61,9.8,0.14,1.22,0.14,WOOD)
	_box(3.1,1.25,9.8,0.43,0.39,0.63,TRIM[seed_id%TRIM.size()])
	_box(3.35,1.5,9.77,0.07,0.45,0.16,Color("ed3b42"))
	for k in 5: _box(8.04,0.59,-4+k*1.9,0.17,1.18,0.17,CREAM)
	for y in [0.47,0.97]: _box(8.04,y,-0.2,0.12,0.14,7.8,CREAM)

func _store(kind: String,paint: Color,accent: Color) -> void:
	var garage := kind=="garage"
	var floors := 1+seed_id%3 if kind=="hotel" else 0
	var h := 3.8+floors*3.06
	_pave(0,7.22,12.8,6.56,0.046,Color("a69b91") if not garage else Color("87818a"))
	for x in [-5.85,-1.95,1.95,5.85]: _pave(x,8.0,0.11,4.69,0.055,CREAM)
	_box(0,h/2,0,12,h,9,paint)
	_box(0,0.25,0,12.13,0.5,9.13,accent)
	_box(0,h,0,12.6,0.31,9.6,accent)
	_box(0,h+0.21,0,12.13,0.18,9.13,Color("a58881"))
	for x in [-3.9,-2.3]:
		_box(x,h+0.57,-1.9,1.43,0.66,1.7,INK)
		_box(x,h+0.91,-1.9,1.21,0.12,1.46,Color("998885"))
	for i in floors+1:
		var y := 1.81+3.06*i
		_box(0,y,0,12.08,1.57,6,GLASS)
		for z in [-2,0,2]: _box(0,y,z,12.18,1.61,0.2,paint)
		for x in [-3.86,0,3.86]:
			_box(x,y,0,3.18,1.86,9.12,GLASS if (seed_id+i+int(x))%3 else LIGHT)
			_box(x,y+0.59,0,3.2,0.14,9.2,CREAM)
		if i>0:
			_box(0,y-1.29,4.92,11.94,0.23,1.19,CREAM)
			_box(0,y-0.48,5.42,11.94,0.13,0.16,accent)
			for x in [-5,0,5]: _box(x,y-0.88,5.42,0.13,0.8,0.13,CREAM)
	_box(0,1.28,4.67,1.66,2.55,0.26,INK)
	_box(0,1.61,4.82,1.47,1.64,0.06,Color("54929e"))
	if garage:
		for x in [-3.74,3.74]:
			_box(x,1.56,4.66,4.12,3.12,0.15,Color("7b8397"))
			for j in 6: _box(x,0.32+j*0.47,4.78,4.1,0.08,0.13,GLASS)
	else:
		for i in 13: _box(i*0.91-5.46,2.78,5.12,0.91,0.32,1.4,CREAM if i%2 else accent)
	var brand: String = SIGNS[biome][(seed_id/11)%4]
	_sign(brand,3.67,accent)
	_box(6.81,0.64,2.4,1.17,1.28,1.95,Color("24776a"))
	_box(6.81,1.33,2.4,1.34,0.17,2.14,INK)

func gateway(geo: Geometry,poses: Array,at: Transform2D,title: String) -> void:
	g = geo
	plants = poses
	frame = at
	rot = Basis(Vector3.UP,-frame.get_rotation())
	var edge := title.length()*0.42
	for x: float in [-edge,edge]:
		_box(x,1.49,0,0.21,3.07,0.23,WOOD)
		_plant(x,0.52,"bush",0.94)
	_box(0,3.76,0,edge*2+0.44,0.12,0.35,CREAM)
	for side: float in [-1,1]:
		frame = Transform2D(at.x*side,at.y*side,at.origin-at.y*4.72*side)
		rot = Basis(Vector3.UP,-frame.get_rotation())
		_sign(title,2.85,Color("42dbbb"))

func _sign(brand: String,y: float,accent: Color) -> void:
	var width := float(brand.length())*0.96
	_box(0,y,4.91,width+0.85,1.52,0.33,INK)
	_box(0,y+0.7,5.1,width+0.85,0.105,0.08,accent)
	var color := Color(accent.lerp(CREAM,0.74),0.06)
	for i in brand.length():
		for column in 5:
			var bits := Letters.column(brand[i],column)
			var start := -1
			for j in 8:
				if bits&(1<<j):
					if start<0: start = j
				elif start>=0:
					var x := (i*6+column)*0.16-width/2+0.14
					var bottom := y+0.56-j*0.16
					var top := y+0.56-start*0.16
					g.face(_pos(x-0.08,bottom,5.18),_pos(x+0.08,bottom,5.18),_pos(x+0.08,top,5.18),_pos(x-0.08,top,5.18),color)
					start = -1

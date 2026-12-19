extends RefCounted
# Local +Z always faces the road. The foundation fits the parcel's collision box.
const Geometry := preload("res://art/geometry.gd")
const Streets := preload("res://world/streets.gd")
const Letters := preload("res://art/letters.gd")
const Terrain := preload("res://world/terrain.gd")
static var WALL := PackedColorArray([Color("ffbe8b"),Color("8accc0"),Color("e69588"),Color("ffdf94"),Color("8aa9cc"),Color("fff1c9")])
static var ROOF := PackedColorArray([Color("c75e43"),Color("327c79"),Color("586285"),Color("a04751")])
static var TRIM := PackedColorArray([Color("ee5365"),Color("00b8bb"),Color("fa8d37"),Color("9165c7"),Color("4199d4")])
# Streaming workers share these names. Keep the table flat and packed
# to avoid concurrent indexing of nested constant Arrays in Godot 4.3.
static var SIGNS := PackedStringArray(["MAMBO","LUNA","ORBIT","FLORA","GATOR","JAX","TIKI","REED",
	"PORT 7","DOCK","RICO","NOVA","SUMMIT","PINES","ALTO","RIDGE","MANGO","OLA","CORAL","SUNSET"])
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
var style: int
var mirror: float
static var EXTRA_NAMES := PackedStringArray(["CALYPSO","CAFE","BONGO","SALSA","SUN","MARINA","SURF","RIO"])
static var GARAGES := PackedStringArray(["RPM","TURBO","PISTON","DELTA","NITRO","AXEL","RADIAL","VELO"])
static var STONE := PackedColorArray([Color("597087"),Color("96585b"),Color("468581"),Color("c08d71"),Color("77728b")])

static func wash(base: Color,key: int) -> Color:
	return Color.from_hsv(fposmod(base.h+((key/23)%11-5)*0.006,1.0),
		clampf(base.s+((key/53)%9-4)*0.024,0.11,0.89),clampf(base.v-0.009*(key%10),0.43,1.0))

static func facade_style(key: int,serial: int) -> int:
	return posmod(key/17+serial*3,8)

# Generate both the facade mesh and the street light from a single address.
static func address(at: Vector2) -> int:
	return posmod(hash(Vector2i(at.round())),999983)

static func entry_x(kind: String,key: int,variant: int) -> float:
	var side := -1.0 if key%2 else 1.0
	if kind=="garage": return 0.0 if variant%3==0 else -3.92*side
	if kind in ["shop","hotel"]: return side*[0.0,2.62,3.92,1.35][variant%4]
	return -1.25+side*(0.34+0.54*(variant%4))

static func entry_light(kind: String,key: int,variant: int) -> Color:
	if kind not in ["shop","hotel","garage"]: return Color("ffcf87")
	var tint: Color = TRIM[(key/7+variant)%TRIM.size()]
	return tint.lerp(CREAM,0.38)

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
	seed_id = address(frame.origin)
	biome = parcel[3]
	var highway: bool = parcel[4]
	style = facade_style(seed_id,parcel[2])
	mirror = -1.0 if seed_id%2 else 1.0
	var paint := wash(WALL[(seed_id/3+parcel[2])%WALL.size()],seed_id)
	var accent := wash(TRIM[(seed_id/7+style)%TRIM.size()],seed_id/19)
	var shop := kind in ["shop","garage","hotel"]
	if highway:
		_pave(0,11.34,16.7,2.04,0.033,WALK)
		for x in [-6,-2,2,6]: _pave(x,11.34,0.088,2.0,0.04,Color("b99d83"))
		if shop or parcel[2]%2: Streets.lamp(g,frame*Vector2(-6.92,10.5),frame.y)
	if shop:
		_store(kind,paint,accent)
	else:
		_home(kind,paint,wash(ROOF[(seed_id/5)%4],seed_id/3))
	_yard(shop,accent)
	_street_life(shop,accent)
	# Place tall canopies near the frontage, away from roof ridges.
	_plant(-7.36,8.13,Terrain.tree_kind(biome,seed_id),0.88)
	if not shop and style%3==1: _plant(6.28,-5.89,Terrain.tree_kind(biome,seed_id+1),0.82)
	for i in 4: _plant(-7.2+i*0.22,2.2+i*1.24,"bush",0.76+0.13*(i%2))

# Detail stays in the parcel mesh. Leave the driveway, footpath and
# registered parking spot open, even on a mirrored frontage.
func _yard(shop: bool,accent: Color) -> void:
	var side := 1 if seed_id%2 else -1
	var trim := Color("676079")
	if not shop:
		for n in 4:
			_plant(-6.0+n*0.91,-5.83,"hedge",0.85+0.12*(n%2))
		# Back garden terrace, a sunshade, ceramic planters, hose and storage.
		_pave(0,-6.05,5.4,2.85,0.046,Color("c5896b"))
		for i in 7: _pave(-2.4+i*0.8,-6.05,0.025,2.84,0.054,WOOD)
		if seed_id%3:
			for x in [-2.32,2.32]:
				_box(x,1.23,-7.06,0.13,2.46,0.13,WOOD)
			for n in 8: _box(-2.25+n*0.64,2.53,-5.98,0.64,0.15,2.87,CREAM if n%2 else accent)
		_box(0,0.43,-6,0.26,0.86,0.26,WOOD)
		_box(0,0.88,-6,1.7,0.1,0.89,CREAM)
		for x in [-1.27,1.27]:
			_box(x,0.26,-6,0.48,0.52,0.54,accent)
			_box(x*1.16,0.7,-6,0.09,0.52,0.53,accent)
		_box(-5.57,0.33,6.49,0.75,0.66,0.71,Color("c76449"),Vector2(1.25,1.25))
		_plant(-5.57,6.49,"palmetto",1.34)
		_box(3.42,0.47,7.76,0.57,0.94,0.64,trim)
		_box(3.42,0.99,7.76,0.66,0.14,0.71,GLASS)
	else:
		# Delivery court, stacked inventory and air handling along the back wall.
		_pave(0,-6.95,13.6,2.3,0.038,Color("8a8091"))
		for n in 5:
			_box((-5+n*0.82)*side,0.43,-7,0.79,0.83,0.76,WOOD if n%2 else trim)
			_box((-5+n*0.82)*side,0.84,-7,0.09,0.04,0.78,CREAM)
		for i in 3:
			_box((3.7+i*0.88)*side,1.32,-6.16,0.09,2.64,0.14,trim)
			_box((3.7+i*0.88)*side,2.66,-6.02,0.11,0.15,0.44,CREAM)
	for i in 3:
		_plant(-7.7+i*0.54,8.4+(i%2)*0.42,"dune" if biome==5 else "palmetto",0.73)

# Address-seeded scenes sit beside the facade or on the back terrace.
# Never put loose decoration in a reserved parking bay or front path.
func _street_life(shop: bool,accent: Color) -> void:
	var variant := (seed_id/71)%6
	if shop:
		var x := 5.21*mirror
		# Wall-mounted fittings and glass-fronted vending cabinets.
		match variant:
			0,1:
				_box(x,1.04,5.08,1.05,2.08,0.65,accent)
				_box(x,1.28,5.43,0.84,1.33,0.09,GLASS)
				for i in 4:
					_box(x-0.09,0.86+i*0.26,5.51,0.49,0.12,0.08,CREAM if i%2 else LIGHT)
				_box(x,0.4,5.43,0.56,0.23,0.1,INK)
			2,3:
				_box(x,1.46,4.84,1.28,1.58,0.14,CREAM)
				_box(x,1.47,4.93,1.1,1.4,0.07,accent)
				for i in 4: _box(x,1.08+i*0.21,4.99,0.61+0.12*(i%2),0.065,0.05,CREAM)
			_:
				_box(x,0.39,5.12,1.24,0.72,0.83,WOOD,Vector2(1.13,1.17))
				_plant(x,5.12,"palmetto",1.58)
		if seed_id%3==0:
			_box(-6.19,2.87,-1.7,0.52,0.77,1.51,CREAM)
			for i in 5: _box(-6.47,2.65+i*0.11,-1.7,0.05,0.05,1.14,INK)
		return
	match variant:
		0,1:
			# Backyard clothes line.
			for x in [-2.46,2.46]: _box(x,1.04,-8.19,0.085,2.08,0.085,WOOD)
			_box(0,2.06,-8.19,4.93,0.046,0.046,INK)
			for i in 5:
				var drop := 0.62+posmod(seed_id+i,4)*0.12
				_box(-1.83+i*0.92,2.08-drop/2,-8.19,0.72,drop,0.063,WALL[(seed_id+i)%WALL.size()])
		2,3:
			# Raised kitchen gardens with staggered crops.
			for j in 2:
				var z := -5.38-j*1.17
				_box(-4.52,0.21,z,2.58,0.39,0.91,WOOD)
				_box(-4.52,0.41,z,2.4,0.08,0.76,INK)
				for i in 4:
					_box(-5.41+i*0.6,0.61,z,0.39,0.4,0.44,Color("79ab49") if i%2 else Color("4a8246"),Vector2(0.75,0.8))
		_:
			# Striped sun lounger and cooler.
			for i in 8: _box(-4.35,0.39,-5.24-i*0.27,0.75,0.15,0.27,accent if i%2 else CREAM)
			for z in [-5.47,-6.94]: _box(-4.35,0.17,z,0.69,0.34,0.14,INK)
			_box(-3.39,0.26,-5.49,0.62,0.51,0.45,accent)
			_box(-3.39,0.55,-5.49,0.68,0.11,0.51,CREAM)

func _home(kind: String,paint: Color,roof: Color) -> void:
	var stilt := kind=="stilt"
	var rustic := kind=="lodge" or stilt
	if rustic: paint = paint.lerp(wash(Color("ba724e"),seed_id),0.58)
	var door := entry_x(kind,seed_id,style)
	var porch := minf(3.05+(seed_id/31)%5*0.52,2*(4.45-absf(door+1.25)))
	var base := 1.1 if stilt else 0.29
	_pave(5.8,5,3.47,11.52,0.042,Color("b59d86") if rustic else WALK)
	_pave(door,8.1,1.52,5.42,0.044,WALK)
	if stilt:
		for x in [-5.6,-1.25,3.1]:
			for z in [-4,4]: _box(x,0.56,z,0.42,1.24,0.42,WOOD)
	else: _box(-1.25,0.14,0,9.6,0.31,9.08,Color("897279"))
	_box(-1.25,base+1.54,0,9.5,3.08,9,paint)
	if rustic or style%2:
		for i in 5: _box(-1.25,base+0.38+i*0.55,0,9.54,0.057,9.04,paint.darkened(0.15))
	else:
		_box(-1.25,base+0.28,0,9.64,0.56,9.13,paint.darkened(0.2))
		for x in [-5.92,3.42]: _box(x,base+1.56,0,0.36,3.1,9.15,CREAM)
	for side: float in [-1,1]:
		var edge := -1.25+side*4.58
		var space := absf(edge-door)-1.02
		var count := 2 if space>4.0 else 1
		for i in count:
			var x := edge-side*(i+0.5)*space/count
			var w := minf(2.18,space/count-0.43)
			_box(x,base+1.73,0,w,1.5,9.12,CREAM)
			_box(x,base+1.73,0,w-0.19,1.29,9.21,LIGHT if (seed_id+i)%3 else GLASS)
			_box(x,base+1.73,0,0.092,1.36,9.26,INK)
			if (seed_id/29+i)%3==0 and w>=1.2:
				_box(x,base+0.95,4.89,w,0.26,0.46,WOOD)
				_box(x,base+1.14,4.89,w-0.06,0.22,0.42,Color("629348"))
				for k in 4: _box(x+w*(k-1.5)*0.22,base+1.31,4.89,0.14,0.14,0.15,TRIM[(k+seed_id)%5])
			if style in [1,3,4,7]:
				for s in [-1,1]: _box(x+s*w/2,base+1.73,4.62,0.21,1.49,0.1,roof)
			else: _box(x,base+1.01,4.66,w+0.11,0.15,0.29,CREAM)
	for i in 2+style%2:
		var z := -2.62+(i+0.25)*(5.9/(2+style%2))
		_box(-1.25,base+1.74,z,9.61,1.23,1.58,GLASS)
		_box(-1.25,base+1.12,z,9.78,0.12,1.82,CREAM)
	_box(door,base+1.18,4.58,1.26,2.36,0.22,roof.darkened(0.24))
	_box(door,base+1.74,4.71,0.84,0.73,0.06,LIGHT)
	_box(door+0.43,base+1.15,4.73,0.12,0.12,0.12,CREAM)
	_box(door,base+2.39,4.75,0.56,0.16,0.22,LIGHT)
	var eave := base+3.12
	_box(-1.25,eave,0,10.4,0.23,9.85,CREAM)
	if style in [2,5,7]:
		# A recessed upper floor with a terrace or a separate rear gable.
		var x := -1.25+mirror*1.35
		_box(x,eave+1.25,-0.8,6.11,2.55,6.86,paint.lightened(0.11))
		for dx in [-1.46,1.46]:
			_box(x+dx,eave+1.37,-0.8,1.9,1.34,6.98,GLASS if dx<0 else LIGHT)
			_box(x+dx,eave+1.37,-0.8,0.13,1.35,7.06,CREAM)
		_box(x,eave+3.09,-0.8,6.9,1.34,7.58,roof,Vector2(0.94,0.06) if style==2 else Vector2(0.12,0.78))
		for n in 6: _box(x-2.88+n*1.15,eave+0.58,4.29,0.1,1.04,0.1,WOOD)
		_box(x,eave+1.08,4.29,6.08,0.15,0.15,roof)
	else:
		var pitch := 1.24+0.23*(seed_id%6)
		var taper: Vector2 = [Vector2(0.86,0.04),Vector2(0.06,0.89),Vector2(0.48,0.16),Vector2(0.31,0.52)][style%4]
		_box(-1.25,eave+pitch*0.5,0,10.52,pitch,9.93,roof,taper)
		if style!=4:
			_box(-1.25+mirror*2.44,eave+pitch*0.63,-1.52,0.87,pitch+0.54,0.9,WOOD)
			_box(-1.25+mirror*2.44,eave+pitch*1.13+0.27,-1.52,1.07,0.19,1.12,CREAM)
	_box(door,base+2.77,5.32,porch+0.27,0.48 if style%2 else 0.23,1.93,roof,Vector2(0.68,0.5) if style%2 else Vector2.ONE)
	for side in [-1,1]: _box(door+side*(porch*0.5-0.14),base+1.31,5.95,0.16,2.62,0.16,CREAM)
	_box(door,base*0.5,5.32,porch,base,1.73,WOOD if rustic else CREAM)
	for j in (4 if stilt else 1):
		_box(door,base*(0.4-j*0.1),6.36+j*0.37,1.95,base*(0.8-j*0.2),0.38,WALK)
	for x in [2.1,3.1,-4.5,-5.5]:
		if absf(x-door)>porch/2+0.41: _plant(x,5.42,"bush",0.88)
	if style%3: _plant(-5.73,9.36,Terrain.tree_kind(biome,seed_id+2),0.78)
	_box(3.1,0.61,9.8,0.14,1.22,0.14,WOOD)
	_box(3.1,1.25,9.8,0.43,0.39,0.63,TRIM[seed_id%TRIM.size()])
	_box(3.35,1.5,9.77,0.07,0.45,0.16,Color("ed3b42"))
	for k in 5: _box(8.04,0.59,-4+k*1.9,0.17,1.18,0.17,CREAM)
	for y in [0.47,0.97]: _box(8.04,y,-0.2,0.12,0.14,7.8,CREAM)

func _store(kind: String,paint: Color,accent: Color) -> void:
	var garage := kind=="garage"
	var floors := 1+seed_id%3 if kind=="hotel" else 0
	var h := 3.84+floors*3.06+0.16*(seed_id%4)
	var stone: Color = STONE[(seed_id/41)%STONE.size()]
	var entrance := entry_x(kind,seed_id,style)
	_pave(0,7.22,12.8,6.56,0.046,Color("a69b91") if not garage else Color("87818a"))
	for x in [-5.85,-1.95,1.95,5.85]: _pave(x,8.0,0.11,4.69,0.055,CREAM)
	_box(0,h/2,0,12,h,9,paint)
	_box(0,0.25,0,12.13,0.5,9.13,stone)
	_box(0,h,0,12.6,0.31,9.6,accent)
	_box(0,h+0.21,0,12.13,0.18,9.13,stone.lerp(CREAM,0.36))
	match style%4:
		0: # Vented workshop and roof monitors.
			for x in [-3.55,0,3.55]:
				_box(x,h+0.59,0,2.25,0.66,6.74,stone,Vector2(0.58,0.95))
				_box(x,h+0.94,0,1.22,0.12,6.12,GLASS)
		1:
			_box(-2.12*mirror,h+1.02,-1.32,6.8,1.69,4.4,paint.darkened(0.21))
			_box(-2.12*mirror,h+1.93,-1.32,7.08,0.19,4.72,CREAM)
			_box(-2.12*mirror,h+1.12,0.92,5.8,0.75,0.12,GLASS)
		2:
			_box(0,h+1.06,-0.26,12.49,1.62,9.18,stone,Vector2(0.83,0.09))
			_box(0,h+1.89,-0.26,10.64,0.15,0.68,CREAM)
		3:
			for side in [-1,1]: _box(side*5.89,h+0.52,0,0.24,0.55,9.1,paint)
			for i in 1+(seed_id/53)%3:
				var x := mirror*(4.18-i*1.79)
				_box(x,h+0.57,-1.91,1.43,0.66,1.7,INK)
				_box(x,h+0.91,-1.91,1.21,0.12,1.46,CREAM)
	for i in floors+1:
		var y := 1.81+3.06*i
		var n := 2+style%3
		for j in n:
			var z := (j+0.5)*7.46/n-3.73
			_box(0,y,z,12.12,1.58,7.46/n-0.43,LIGHT if (j+seed_id+i)%4==0 else GLASS)
			_box(0,y+0.81,z,12.32,0.12,7.46/n-0.31,accent)
		for x in [-3.86,0,3.86]:
			_box(x,y,0 if i else -4.52,3.18,1.76,9.12 if i else 0.12,GLASS if (seed_id+i+int(x))%3 else LIGHT)
		if i>0:
			var balcony := 0.0 if style%2 else 2.1*mirror
			var width := 11.93 if style%2 else 7.7
			_box(balcony,y-1.29,4.92,width,0.23,1.19,CREAM)
			_box(balcony,y-0.48,5.42,width,0.13,0.16,accent)
			for s in [-1,0,1]: _box(balcony+s*width*0.47,y-0.88,5.42,0.13,0.8,0.13,CREAM)
	for side: float in [-1,1]:
		var width := 4.63-side*entrance
		var x := entrance+side*(1.0+width*0.5)
		if garage and width>3:
			var shutter := stone.lerp(CREAM,0.47)
			_box(x,1.52,4.63,width,3.04,0.19,shutter)
			for j in 5: _box(x,0.3+j*0.57,4.76,width,0.064,0.09,stone)
			if style%2:
				for n in 4: _box(x+width*(n-1.5)*0.23,2.11,4.83,width*0.19,0.44,0.07,GLASS)
		elif width>0.81:
			_box(x,1.53,4.64,width,1.98,0.17,LIGHT if (seed_id+int(side))%3 else GLASS)
			for j in range(1,ceili(width/1.7)):
				_box(x-width/2+j*width/ceili(width/1.7),1.55,4.76,0.113,2.04,0.12,CREAM)
			_box(x,0.56,4.79,width,0.16,0.34,accent)
	_box(entrance,1.28,4.67,1.66,2.55,0.26,INK)
	_box(entrance,1.61,4.82,1.47,1.64,0.06,Color("54929e"))
	_box(entrance+0.52,1.21,4.91,0.084,0.49,0.09,CREAM)
	_box(entrance,2.48,4.87,1.31,0.123,0.18,Color(entry_light(kind,seed_id,style),0.30))
	if not garage:
		if style%3==0:
			for i in 13: _box(i*0.91-5.46,2.78,5.12,0.91,0.32,1.4,CREAM if i%2 else accent)
		elif style%3==1:
			_box(entrance,2.79,5.31,3.82,0.24,1.92,accent)
			_box(entrance,2.71,6.25,3.84,0.14,0.11,CREAM)
		else:
			_box(0,2.85,5.08,11.8,0.37,1.3,stone,Vector2(0.96,0.67))
			_box(0,2.71,5.76,11.8,0.115,0.13,Color(accent,0.13))
	var brand: String = SIGNS[(biome-1)*4+(seed_id/11)%4] if seed_id%3 else EXTRA_NAMES[(seed_id/13)%8]
	if garage: brand = GARAGES[(seed_id/11)%8]
	var where := clampf(entrance*0.76,-2.04,2.04)
	if style>=4 and floors==0:
		_box(where,h+0.48,4.45,brand.length()*0.96+1.18,1.51,0.49,paint)
		_sign(brand,h+0.49,accent,where)
	else: _sign(brand,3.82,accent,where)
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

func _sign(brand: String,y: float,accent: Color,offset := 0.0) -> void:
	var width := float(brand.length())*0.96
	_box(offset,y,4.91,width+0.85,1.52,0.33,INK)
	_box(offset,y+0.7,5.1,width+0.85,0.105,0.08,accent)
	var color := Color(accent.lerp(CREAM,0.74),0.06)
	for i in brand.length():
		for column in 5:
			var bits := Letters.column(brand[i],column)
			var start := -1
			for j in 8:
				if bits&(1<<j):
					if start<0: start = j
				elif start>=0:
					var x := offset+(i*6+column)*0.16-width/2+0.14
					var bottom := y+0.56-j*0.16
					var top := y+0.56-start*0.16
					g.face(_pos(x-0.08,bottom,5.18),_pos(x+0.08,bottom,5.18),_pos(x+0.08,top,5.18),_pos(x-0.08,top,5.18),color)
					start = -1

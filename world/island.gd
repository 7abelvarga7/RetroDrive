extends Node3D
const Language := preload("res://ui/language.gd")
const Geometry := preload("res://art/geometry.gd")
const Facade := preload("res://world/frontage.gd")
const Trees := preload("res://art/foliage.gd")
const FontBits := preload("res://art/letters.gd")
const SAND := Color("f2d18b")
const LAWN := Color("83ad55")
const ROAD := Color("665f6a")
const LOT := Color("c0af98")
const CREAM := Color("fff1d3")
const YELLOW := Color("fbc654")
const WOOD := Color("98634e")
const STEEL := Color("343349")
const AQUA := Color("329d9b")
const RED := Color("ee5045")
const INK := Color("28233b")
const CROSS := [-150,-50,50,150]
const PIER := Vector2(0,-120)
const PLANE := Vector2(4,-120)
const BEACH := Vector2(92,99)
const PARK := Vector2(-104,74)
const BRIAN := Vector2(-10,-22)
const DALE := Vector2(69,15)
const START := Vector2(-8,-19)
const STORES := ["FUEL","RUSTY'S","THRIFT","PAWN","DOT'S DINER","VIDEO","LAUNDRY","BANK","LUX AUTO","LOW TIDE","POLICE","GAS"]
var chunks := {}
var sign_specs: Array[Dictionary] = []
var sign_meshes: Dictionary = {}
var sign_material: Material
var solids: Array[Rect2] = []
var cells := {}
var oriented := {}
var parking: Array[Dictionary] = []
var lamps: Array[Vector3] = []
var vegetation := Trees.new()
var rng := RandomNumberGenerator.new()
var water := MeshInstance3D.new()
var motorpark: Node3D

func batch(x: float,z: float) -> Geometry:
	var id := Vector2i(floori(x/36),floori(z/36))
	if not chunks.has(id):
		chunks[id] = Geometry.new()
	return chunks[id]

func block(x: float,y: float,z: float,w: float,h: float,d: float,c: Color) -> void:
	batch(x,z).box(Vector3(x,y,z),Vector3(w,h,d),c)

func paving(x: float,z: float,w: float,d: float,y: float,col: Color) -> void:
	batch(x,z).face(Vector3(x-w/2,y,z+d/2),Vector3(x+w/2,y,z+d/2),Vector3(x+w/2,y,z-d/2),Vector3(x-w/2,y,z-d/2),col)

func solid(x: float,z: float,w: float,d: float) -> void:
	add_wall(Rect2(x-w/2,z-d/2,w,d))

func remove_wall(rect: Rect2) -> void:
	oriented.erase(rect)
	solids.erase(rect)
	var start := Vector2i((rect.position/16).floor())
	var end := Vector2i((rect.end/16).floor())
	for i in range(start.x-1,end.x+2):
		for j in range(start.y-1,end.y+2):
			var key := Vector2i(i,j)
			if cells.has(key): cells[key].erase(rect)

func add_wall(rect: Rect2,local: Array = []) -> void:
	if not local.is_empty(): oriented[rect] = local
	solids.append(rect)
	var start := Vector2i((rect.position/16).floor())
	var end := Vector2i((rect.end/16).floor())
	for i in range(start.x-1,end.x+2):
		for j in range(start.y-1,end.y+2):
			var cell := Vector2i(i,j)
			if not cells.has(cell):
				cells[cell] = []
			cells[cell].append(rect)

# A free-roam save may predate a newly built block. Retain its coordinates
# unless the saved position is now inside a wall added by the expansion.
func safe_return(p: Vector2,radius: float) -> Vector2:
	var key := Vector2i((p/16).floor())
	for rect: Rect2 in cells.get(key,[]):
		if not oriented.has(rect) or not rect.grow(radius).has_point(p): continue
		var local: Array = oriented[rect]
		var xf: Transform2D = local[0]
		var bounds: Rect2 = local[1]
		if not bounds.grow(radius).has_point(xf*p): continue
		var door := xf.affine_inverse()*Vector2(0,9.6)
		if resolve(door,radius,Vector2.INF)==door: return door
		for step in 16:
			var at := p+Vector2.from_angle(step*TAU/16)*12
			if resolve(at,radius,Vector2.INF)==at: return at
	return p

static func coast(x: float) -> float:
	return 110.0 + sin(x*0.055)*4+cos(x*0.11)*2-maxf(0,absf(x)-157)*1.86

static func south(x: float) -> float:
	# Crescent headlands and pockets of sand along the inhabited key.
	var coves := 9*sin(x*0.043)+4*sin(x*0.128)+13*exp(-pow((x-64)/25,2))
	return maxf(coast(x)+coves,104.0-2*maxf(0,absf(x)-155))

static func cay(x: float) -> float:
	var f := clampf((absf(x)-250.0)/23.0,-1,1)
	return 8.0+(21+4*sin(0.17*x))*sqrt(1.0-f*f)

static func north_radius(dx: float) -> float:
	return (13.2+sin(dx*0.51)+cos(dx*0.24))*sqrt(maxf(0.0,1.0-dx*dx/484.0))

const Regions := preload("res://world/regions.gd")
static func land(p: Vector2) -> bool:
	if (absf(p.x)>=260 or p.y < -156 or p.y>155) and Regions.land(p): return true
	if Rect2(44,-144,12,84).has_point(p) or absf(p.y+153)<north_radius(p.x-50):
		return true
	return (absf(p.x)<204 and p.y> -coast(p.x) and p.y<south(p.x)) or (absf(p.x) < 268 and absf(p.y) < 8.0) or (absf(p.x)>227 and absf(p.x)<273 and absf(p.y)<cay(p.x)) or (absf(p.y) < 126 and absf(p.x-roundf(p.x/36)*36) <= 2 and absf(p.x) <= 146 and p.y < -91)

func resolve(p: Vector2, radius: float, previous: Vector2) -> Vector2:
	var result := resolve_walls(p,radius,previous)
	if result==previous and p!=previous: return previous
	return vegetation.resolve(result,radius,previous)

func resolve_walls(p: Vector2,radius: float,previous: Vector2) -> Vector2:
	if not land(p) or (motorpark and motorpark.blocks(p,radius)):
		return previous
	var key := Vector2i((p/16).floor())
	if cells.has(key):
		for rect: Rect2 in cells[key]:
			var delta := p - p.clamp(rect.position,rect.end)
			# Only transform candidates that touch the enclosing rectangle.
			if delta.length_squared()>radius*radius+0.001: continue
			if oriented.has(rect):
				var record: Array = oriented[rect]
				var xf: Transform2D = record[0]
				var bounds: Rect2 = record[1]
				var q := xf*p
				delta = xf.basis_xform_inv(q-q.clamp(bounds.position,bounds.end))
			if delta.length_squared() < radius*radius:
				if delta == Vector2.ZERO:
					return previous
				p += delta.normalized()*(radius-delta.length())
	return p

func build(mat: Material,stream: Node) -> void:
	rng.seed = 1979
	_coastline()
	_roads()
	_shops()
	_homes()
	_shore()
	_north_bridge()
	_local_detail(mat)
	_regional_signs()
	preload("res://world/streetscape.gd").bake(self)
	for key: Vector2i in chunks:
		var mesh := MeshInstance3D.new()
		mesh.mesh = chunks[key].build(mat)
		var cell := Regions.cell(Vector2(key)*36+Vector2(18,18))
		if not stream.key_groups.has(cell):
			var group := Node3D.new()
			stream.key_groups[cell] = group
			add_child(group)
		stream.key_groups[cell].add_child(mesh)
	chunks.clear()
	vegetation.bake(self)
	sign_material = mat
	refresh_signs()

func _coastline() -> void:
	water.position.y = -0.23
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	for x in range(-204,204,2):
		var l := south(x)
		var r := south(x+2)
		var m := batch(x,0)
		var a := coast(x)
		var b := coast(x+2)
		m.face(Vector3(x,0,l),Vector3(x+2,0,r),Vector3(x+2,0,-b),Vector3(x,0,-a),SAND)
		m.face(Vector3(x,0.008,l-19),Vector3(x+2,0.008,r-19),Vector3(x+2,0.008,19-b),Vector3(x,0.008,19-a),LAWN)
		m.face(Vector3(x,0.012,l),Vector3(x+2,0.012,r),Vector3(x+2,0.012,r-3),Vector3(x,0.012,l-3),Color("dba475"))
		m.face(Vector3(x,0.021,l),Vector3(x+2,0.021,r),Vector3(x+2,0.021,r-0.24),Vector3(x,0.021,l-0.24),CREAM)
		m.beam(Vector3(x,-0.06,-a),Vector3(x+2,-0.06,-b),0.25,CREAM)
		for j in 3:
			var pos := Vector3(x+j*0.61,0.019,l-4-fposmod(x*1.14+j*6.75,5))
			m.box(pos,Vector3(0.24,0.01,0.13),Color("f9e2a9") if j%2 else Color("deb27e"))
	for side in [-1.0,1.0]:
		for i in range(-23,23,2):
			var x: float = side*250+i
			var a := cay(x)
			var b := cay(x+2)
			batch(x,0).face(Vector3(x,0,a),Vector3(x+2,0,b),Vector3(x+2,0,-b),Vector3(x,0,-a),SAND)
		for i in 12:
			vegetation.plant("palm",Vector2(side*rng.randf_range(236,265),rng.randf_range(10,20)*(1 if i%2 else -1)))
		for s in [-1.0,1.0]:
			block(218*side,0.35,8.15*s,32,0.54,0.22,CREAM)
			for i in 6:
				block((204+i*5)*side,-0.16,8.15*s,0.35,1.77,0.35,STEEL)
		block(218*side,-0.14,0,34,0.28,16.3,LOT)

func _roads() -> void:
	for z in [-60,0,60]:
		var hw: bool = z == 0
		var length := 522 if hw else 309
		var width := 16 if hw else 9
		paving(0,z,length,width,0.041,ROAD)
		for x in range(-150,151,100):
			# Wrap both pavements around the block. At the four outer bends
			# the original short strips stopped before they met each other.
			var deep := 21.6 if hw else 14.28
			paving(x,z,14.24,deep,0.031,Color("e7d4ae"))
			if not hw:
				paving(x,z,9,9,0.046,ROAD)
				if absi(x)==150:
					for n in 3:
						var a := PI*0.5*(n+0.5)/3
						var q := Vector2(x,z)+Vector2(signi(x)*(cos(a)*4.2-3.88),signi(z)*(sin(a)*4.2-3.88))
						batch(x,z).box(Vector3(q.x,0.056,q.y),Vector3(1.62,0.01,0.14),YELLOW,Basis(Vector3.UP,PI*0.5-a*signi(z)*signi(x)))
		for x in range(-258 if hw else -150,259 if hw else 151,6):
			if absf(absf(x)-50)<6 or absf(absf(x)-150)<6:
				continue
			if hw:
				for side in [-1,1]:
					paving(x,z+side*4,3,0.14,0.054,CREAM)
					paving(x,z+side*0.2,6,0.12,0.054,YELLOW)
			else:
				paving(x,z,3,0.14,0.054,YELLOW)
		for i in 3:
			var cx := -100+i*100
			for side in [-1,1]:
				var line: float = z+side*(9.55 if hw else 5.86)
				paving(cx,line,90,2.42,0.034,Color("e7d4ae"))
				paving(cx,z+side*(7.82 if hw else 4.35),89,0.13,0.054,CREAM)
				for k in 4:
					var x := cx-36+24*k
					_lamp(x,line+side*0.85)
					if hw:
						_pole(x,line+side*1.62,k<3)
					if not hw or k%2:
						vegetation.plant("royal" if hw else "palm",Vector2(x+3,line+side*2.45),rng.randf_range(0.8,1.1))
	for x in CROSS:
		paving(x,0,9,120,0.043,ROAD)
		paving(x,0,13.98,118,0.029,Color("e7d4ae"))
		for z in [-31,31]:
			for side in [-1,1]:
				paving(x+side*5.84,z,2.4,46,0.034,Color("e7d4ae"))
			for i in 7:
				paving(x,z-18+i*6,0.14,3,0.054,YELLOW)
		# Crosswalks follow the same three arms as the sidewalk graph.
		for end: int in [-1,1]:
			for i in 9:
				if absi(x)<150: paving(x-4+i,end*54.15,0.45,1.44,0.058,CREAM)
				for side: int in [-1,1]:
					if absi(x+side*6)<150: paving(x+side*6,end*60-4+i,1.42,0.45,0.058,CREAM)
		for z in [-9,9]:
			for i in 9:
				paving(x-4+i,z,0.48,1.56,0.058,CREAM)
			var sx: float = x-signi(z)*4.9
			block(sx,1,z,0.09,2,0.09,STEEL)
			block(sx,1.85,z,0.77,0.77,0.09,RED)
			block(sx,1.85,z,0.56,0.12,0.12,CREAM)
		for side in [-1,1]:
			for i in 15:
				paving(x+side*6,-7+i,1.62,0.43,0.059,CREAM)

func _lamp(x: float,z: float) -> void:
	block(x,2.2,z,0.13,4.4,0.13,STEEL)
	block(x,0.38,z,0.34,0.76,0.34,INK)
	block(x,4.38,z,0.28,0.22,1.38,STEEL)
	block(x,4.25,z-0.45,0.29,0.13,0.55,Color(1,0.87,0.46,0.25))
	lamps.append(Vector3(x,4.0,z-0.45))

func _pole(x: float,z: float,wire: bool) -> void:
	block(x,3.1,z,0.24,6.2,0.24,WOOD)
	block(x,5.8,z,0.18,0.18,1.65,WOOD)
	if wire:
		for off in [-0.68,0.68]:
			for j in 4:
				var a := Vector3(x+j*6,5.97-sin(j*PI/4)*0.6,z+off)
				var b := Vector3(x+j*6+6,5.97-sin((j+1)*PI/4)*0.6,z+off)
				batch(x,z).beam(a,b,0.055,INK)

func _shops() -> void:
	for i in STORES.size():
		var cx := [-120,-80,-31,-16,0,16,31,80,120,-100,0,100][i] as int
		var s := -1 if i < 9 else 1
		var width := 14.7 if i in [2,3,5,6] else (16.0 if i == 4 else 25.0)
		var paint: Color = [RED,AQUA,Color("b45281"),Color("416792"),RED,Color("735590"),AQUA,Color("407da0"),RED,AQUA,Color("345794"),RED][i]
		_store(cx,s*33,width,STORES[i],paint)
		if i in [0,11]:
			for off in [-5,5]:
				block(cx+off,0.9,20*s,1,1.8,1,RED)
				block(cx+off,1.27,20*s,1.04,0.56,1.04,CREAM)
				solid(cx+off,20*s,1,1)
			block(cx,3.8,20*s,13,0.42,5,RED)
	for cx in [-100,0,100]:
		for s in [-1,1]:
			paving(cx,26*s,83,29,0.021,LOT)
			for k in 21:
				var x: int = cx-40+k*4
				paving(x,20*s,0.11,5.8,0.032,CREAM)
				if k%5 >= 3 or (cx == 0 and x in [-16,-12,-8,-4,0]) or (s == 1 and x < 76 and x > 55):
					continue
				if (cx == -100 and s == -1 and absf(x+120)<11) or (cx == 100 and s == 1 and absf(x-100)<11):
					continue
				_park(x+2,s*20,0 if s == -1 else PI)
			for x in [cx-42,cx+42]:
				vegetation.plant("flame",Vector2(x,s*31))
				for j in 6:
					vegetation.plant("bush",Vector2(x,s*(14+j*2)))
			for x in [cx-29,cx+7,cx+31]:
				block(x,0.44,s*11,0.28,0.88,0.28,RED)
				block(x,0.59,s*11,0.55,0.18,0.17,RED)
			for x in [cx-34,cx+26]:
				block(x,0.77,s*41,2.1,1.5,1.38,AQUA)
				block(x,1.58,s*41,2.24,0.15,1.5,INK)
	# Planted parking islands and raised café terraces leave gaps for cars to turn.
	for center in [-100,0,100]:
		for s in [-1,1]:
			for offset in [-28,12,32]:
				var x: float = center+offset+2
				if (s == -1 and center == -100) or (s == 1 and center == 100):
					continue
				paving(x,20*s,3.34,5.9,0.035,LAWN)
				for k in 3:
					vegetation.plant("bush",Vector2(x,(18.5+k*1.55)*s),0.76)
			for off in [-23,5,26]:
				var bx: float = center+off
				var bz: float = s*25.05
				block(bx,0.59,bz,2.7,0.15,0.72,WOOD)
				for leg in [-1,1]:
					block(bx+leg,0.32,bz,0.17,0.64,0.58,STEEL)
				block(bx,1.03,bz+s*0.36,2.7,0.55,0.12,WOOD)
				block(bx,1.04,bz+s*0.36,2.72,0.08,0.14,Color("c18557"))
				block(bx-2,0.52,bz,0.61,1.02,0.64,AQUA)
				block(bx-2,1.09,bz,0.68,0.16,0.7,STEEL)
	parking.append({"kind":"pickup","p":Vector2(-3,-19),"angle":0.0,"tint":2})
	parking.append({"kind":"supercar","p":Vector2(121,-24),"angle":PI/2,"tint":0})
	parking.append({"kind":"seaplane","p":PLANE,"angle":0.0,"tint":0})

func _park(x: float,z: float,angle: float) -> void:
	var options := ["compact","solace","offroad","kite","pickup","taxi","suv","altair","vela","ion","tow","regent","pulse","talon","summit","cascade","mistral","strata","bayline","lilac","orbit","coral","dune","sierra","arrow"]
	parking.append({"kind":options[rng.randi()%options.size()],"p":Vector2(x,z),"angle":angle,"tint":rng.randi()%8})

func _store(x: float,z: float,w: float,title: String,paint: Color) -> void:
	var s := -signf(z)
	var key := posmod(hash(Vector2i(x,z)),999983)
	var style := key%4
	var height := 5.8 if title in ["BANK","POLICE"] else 4.11+style*0.24
	var wash := Facade.wash(CREAM.lerp(paint,0.18+(key%11)*0.029),key)
	block(x,height/2,z,w,height,11,wash)
	solid(x,z,w,11)
	block(x,height,z,w+0.35,0.35,11.3,paint)
	block(x,height+0.21,z,w-0.62,0.13,10.54,wash.darkened(0.26))
	if style==1:
		batch(x,z).box(Vector3(x,height+1.22,z),Vector3(w-0.5,2.11,10.47),paint,Basis.IDENTITY,Vector2(0.91,0.075))
	elif style==2:
		for offset in [-0.29,0,0.29]:
			block(x+offset*w,height+0.39,z-1,w*0.222,0.29,4.34,STEEL)
			block(x+offset*w,height+0.55,z-1,w*0.20,0.06,3.98,Color("6eb4c8"))
	else:
		for i in 1+(key/17)%3:
			var at := x+(1 if style else -1)*(w*0.27-i*1.68)
			block(at,height+0.57,z,1.31,0.63,1.6,STEEL)
			block(at,height+0.94,z,1.02,0.12,1.3,LOT)
	for side in [-1,1]:
		block(x+side*w/2,1.7,z,0.13,1.7,6,Color("33627a"))
		block(x+side*w/4,1.56,z+5.53*s,w*0.38,1.93,0.17,Color("24506e"))
		block(x+side*w/4,2.32,z+5.63*s,w*0.38,0.12,0.09,Color("8cd6d5"))
		for j in 4:
			block(x+side*(1.35+j*(w*0.105)),1.6,z+5.63*s,0.13,2.1,0.1,CREAM)
	block(x,1.29,z+5.56*s,1.85,2.55,0.18,STEEL)
	block(x,1.55,z+5.7*s,1.53,1.64,0.14,AQUA)
	block(x,0.19,z+5.9*s,w,0.3,0.88,CREAM)
	if style==0:
		for i in int(w): block(x-w/2+i+0.5,2.85,z+6*s,1,0.28,1.73,paint if i%2 else CREAM)
	elif style==1:
		for side in [-1,1]: block(x+side*w*0.25,2.85,z+6*s,w*0.41,0.29,1.47,paint)
	else:
		var span := w*0.96 if style==2 else 5.31
		block(x,2.96,z+6.13*s,span,0.36,2.18,paint)
		block(x,2.87,z+7.23*s,span,0.14,0.089,CREAM)
	# Key Lento storefronts have different window displays after dark.
	for side: int in [-1,1]:
		var display := x+w*0.26*side
		var row := z+5.78*s
		match (key/23+side+2)%4:
			0:
				block(display,1.53,row,2.02,1.28,0.08,STEEL)
				for i in 3: block(display,1.22+i*0.31,row+0.052*s,1.61-0.25*i,0.085,0.05,Color(paint.lightened(0.38),0.15))
			1:
				block(display,0.71,row,3.54,0.49,0.5,WOOD)
				for j in 5:
					block(display-1.4+j*0.7,1.08,row,0.73,0.35,0.59,LAWN.darkened(j%2*0.19))
					block(display-1.4+j*0.7,1.32,row,0.19,0.17,0.14,RED if j%2 else YELLOW)
			2:
				for i in 4:
					block(display-1.24+0.82*i,1.5,row,0.68,1.15+0.26*(i%2),0.16,Color("49a5bd") if i%2 else LOT)
	var sign_z := z+5.45*s
	_sign(x,height+0.85,sign_z,title,paint)
	for side in [-1,1]:
		var tx: float = x+side*(w*0.5-0.45)
		block(tx,2.16,sign_z+0.22*s,0.16,3.61,0.15,Color(0.31,1,0.94,0.25))
	for i in int(w/2):
		block(x-w/2+1+i*2,height+0.34,z+5.22*s,1.45,0.12,0.24,Color(1,0.45,0.33,0.12))
	lamps.append(Vector3(x,3.7,z+7.5*s))

func _sign(x: float,y: float,z: float,title: String,c: Color) -> void:
	sign_specs.append({"center":Vector3(x,y,z), "title":title, "paint":c})

func refresh_signs() -> void:
	for node: MeshInstance3D in sign_meshes.values():
		node.queue_free()
		remove_child(node)
	sign_meshes.clear()
	var sign_batches := {}
	for spec in sign_specs:
		var center: Vector3 = spec.center
		var key := Vector2i(floori(center.x/36), floori(center.z/36))
		if not sign_batches.has(key):
			sign_batches[key] = Geometry.new()
		var geometry: Geometry = sign_batches[key]
		var title := Language.get_text(spec.title)
		var width := title.length()*1.14+0.6
		geometry.box(center,Vector3(width+0.25,2.24,0.35),INK)
		geometry.box(center,Vector3(width,2.04,0.4),spec.paint)
		for i in title.length():
			for x in 5:
				var bits := FontBits.display_column(title[i],x)
				for y in 10:
					if bits & (1<<y):
						var offset := Vector3((i*6+x-title.length()*3+1)*0.19,(5-y)*0.19,0.226)
						geometry.box(center+offset,Vector3(0.193,0.193,0.05),Color(1,0.88,0.57,0.32))
	for key in sign_batches:
		var node := MeshInstance3D.new()
		node.mesh = sign_batches[key].build(sign_material)
		add_child(node)
		sign_meshes[key] = node

func _homes() -> void:
	for center in [-100,0,100]:
		for s in [-1,1]:
			for j in 5:
				var x: int = center-34+j*17
				var z := 78*int(s)
				var trailer: bool = center == -100 and s == 1
				if (center == 0 and s == -1 and j == 2) or (trailer and j == 2):
					paving(x,80*s,12,26,0.025,LOT)
					continue
				var key := posmod(hash(Vector2i(x,z)),999983)
				var style := (key/31+j)%5
				var w := 6.0 if trailer else 9.25+style*0.29
				var door := (-1.08+0.53*style) if not trailer else 0.0
				var wall: Color = [Color("f6b380"),Color("81c3bd"),CREAM,Color("d78883"),Color("97c8d4")][(j+absi(center/100))%5]
				var roof: Color = [AQUA,Color("ae5d47"),STEEL][j%3]
				wall = Facade.wash(wall,key)
				roof = Facade.wash(roof,key/11)
				block(x,1.54,z,w,3.04,9,wall)
				solid(x,z,w,9)
				for h in 4:
					block(x,0.56+h*0.58,z,w+0.06,0.046,9.06,wall.darkened(0.18))
				if trailer:
					block(x,3.12,z,w+0.37,0.24,9.44,CREAM)
					block(x,3.47,z+2,1.8,0.43,1.5,LOT)
				else:
					var height := 1.53+0.16*style
					var taper := Vector2(0.84,0.06) if style%2 else Vector2(0.08,0.76)
					if style==4: taper = Vector2(0.51,0.43)
					block(x,3.09,z,w+1,0.17,9.98,CREAM)
					batch(x,z).box(Vector3(x,3.07+height/2,z),Vector3(w+0.95,height,9.98),roof,Basis.IDENTITY,taper)
					if style!=3:
						var chimney := x+2.46*(1 if style%2 else -1)
						block(chimney,4.22,z+1,0.84,2.24,0.89,WOOD)
						block(chimney,5.35,z+1,1.02,0.22,1.06,CREAM)
					var porch := 3.16+0.6*style
					block(x+door,2.75,z-5.2*s,porch,0.23,1.78,roof)
					for side in [-1,1]: block(x+door+side*(porch/2-0.19),1.37,z-5.87*s,0.13,2.7,0.13,CREAM)
					paving(x+door,70*s,1.39,6.64,0.029,CREAM)
				for side in [-1,1]:
					block(x+side*w/2,1.76,z,0.15,1.35,3,STEEL)
					block(x+side*w*0.29,1.76,z-4.53*s,1.57,1.33,0.14,STEEL)
					block(x+side*w*0.29,1.76,z-4.63*s,0.1,1.33,0.11,CREAM)
					block(x+side*w*0.29,1.73,z-4.65*s,1.6,0.08,0.09,CREAM)
					if (key+side)%3==0:
						for edge in [-1,1]:
							block(x+side*w*0.29+edge*0.93,1.76,z-4.62*s,0.26,1.51,0.13,roof)
				block(x+door,1.2,z-4.52*s,1.35,2.4,0.16,WOOD)
				block(x+door,1.81,z-4.64*s,0.92,0.64,0.12,Color("ffe2aa48") if j%2 else STEEL)
				block(x+door+0.49,1.1,z-4.68*s,0.12,0.12,0.15,YELLOW)
				if style%2:
					for k in 4: block(x-w/2-0.11,0.38+k*0.32,z-s*1.8,0.24,0.24,1.4,roof if k%2 else CREAM)
				else:
					block(x-2.25,2.04,z+4.77*s,1.27,0.74,0.56,LOT)
					for k in 4: block(x-2.25,1.82+k*0.13,z+5.08*s,1.15,0.05,0.08,STEEL)
				block(x+door,0.19,z-5*s,3.3,0.36,1.08,CREAM)
				block(x-5,0.63,s*68,0.15,1.24,0.15,WOOD)
				block(x-5,1.24,s*68,0.49,0.39,0.56,RED)
				paving(x+4.5,70*s,3.86,6.7,0.028,LOT)
				if j%2 == 0:
					_park(x+4.5,s*70,0 if s==-1 else PI)
				for k in 14:
					block(x-7+k,0.63,z+6*s,0.94,1.26,0.1,WOOD)
				vegetation.plant(["banyan","jacaranda","citrus","flame"][j%4],Vector2(x-6.65,z-8.6*s),0.79)
				if style%2: vegetation.plant("palm",Vector2(x+6.52,z+8.6*s),0.87)
				for k in 4:
					vegetation.plant("bush",Vector2(x-5+k,z-5.8*s),rng.randf_range(0.7,1.2))
			for k in 12:
				var p := Vector2(center-40+k*7,48*s)
				vegetation.plant("leaf" if k%3 else "palm",p,rng.randf_range(0.8,1.23))
				for j in 6:
					vegetation.plant("grass",p+Vector2(rng.randf_range(-4,4),rng.randf_range(-3,4)))

func _shore() -> void:
	for x in range(-144,145,36):
		block(x,-0.07,-109,4,0.23,34,WOOD)
		for j in range(94,126,2):
			paving(x,-j,3.95,0.11,0.051,Color("764a45"))
		for j in [96,106,116,125]:
			_lamp(x-1.75,-j)
			block(x+1.8,0.35,-j,0.36,1.5,0.36,WOOD)
		for s in [-1,1]:
			if x == 0 and s == 1:
				continue
			var bx: float = x+5.5*s
			batch(x,-118).box(Vector3(bx,0.24,-118),Vector3(1.85,1.08,5.76),CREAM,Basis.IDENTITY,Vector2(1.5,1.2))
			block(bx,0.86,-118,2.5,0.2,6.6,AQUA if x%2 else RED)
			block(bx,1.39,-118,2,1,2.46,STEEL)
			block(bx,1.95,-118,2.32,0.22,2.84,CREAM)
		vegetation.plant("coconut",Vector2(x+4,-98))
	for x in range(-150,151,10):
		var z := south(x)-11.0
		if absf(absf(x)-BEACH.x) < 12 or absf(x) < 10 or absf(x)>106 or x in [-60,-30,30,70]:
			continue
		if x%40 == 0:
			for side in [-1,1]:
				block(x+side*3,1.3,z,0.14,2.6,0.14,STEEL)
			for j in 4:
				block(x,1.57+0.3*j,z,6,0.05,0.05,CREAM)
			for j in 16:
				block(x-3+0.4*j,2,z,0.04,0.92,0.04,CREAM)
		else:
			vegetation.plant("umbrella",Vector2(x,z))
			for j in 6:
				paving(x+1,z+j*0.38,1.36,0.38,0.027,AQUA if j%2 else CREAM)
			block(x-1.34,0.31,z,0.84,0.56,0.6,RED)
			block(x-1.34,0.62,z,0.89,0.11,0.64,CREAM)
		var tree_z := z-6.0
		if x>=60 and x<=152 and absf(tree_z-89)<3.0: tree_z = 92.5
		vegetation.plant("palm",Vector2(x-2,tree_z))

func _north_bridge() -> void:
	# A small rest stop between spans, with the same shore in physics and the map.
	var sand := batch(50,-153)
	for dx in range(-22,22):
		var h := maxf(0.05,north_radius(dx))
		var k := maxf(0.05,north_radius(dx+1))
		var x := 50+dx
		sand.face(Vector3(x,0,-153+h),Vector3(x+1,0,-153+k),Vector3(x+1,0,-153-k),Vector3(x,0,-153-h),SAND)
	block(50,-0.16,-102,12,0.32,84,CREAM)
	paving(50,-108.5,10,97,0.044,ROAD)
	for i in 16:
		paving(50,-64-i*6,0.14,3,0.058,YELLOW)
	for side in [-1,1]:
		var x: float = 50+side*5.6
		block(x,0.44,-124,0.22,0.16,39,CREAM)
		for i in 9:
			block(x,0.23,-106-i*4.5,0.29,0.6,0.29,STEEL)
		for z in [-107,-124,-141]:
			_lamp(x,z)
		paving(50+side*4.78,-108,0.13,86,0.055,CREAM)
		var bay: float = 50+side*8
		paving(bay,-151,6.04,10.5,0.028,ROAD)
		for row in [-155,-151,-147]:
			paving(bay,row,5.1,0.12,0.05,CREAM)
		block(bay+2.84*side,0.115,-151,0.28,0.23,10.5,CREAM)
		for offset: Vector2 in [Vector2(14,4),Vector2(17,-2),Vector2(11,-7)]:
			vegetation.plant("palm",Vector2(50,-153)+offset*side)
		for i in 5:
			vegetation.plant("bush",Vector2(50+side*(14+sin(i*1.3)),-158+i*2.1))
		block(x,3.75,-109,0.3,7.5,0.3,AQUA)
	_sign(50,7,-109,"NORTH BRIDGE",Color("177575"))

func _local_detail(mat: Material) -> void:
	var furniture := Geometry.new()
	furniture.box(Vector3(0,0.45,0),Vector3(0.83,0.14,0.85),WOOD)
	for s in [-1,1]:
		furniture.box(Vector3(s*0.33,0.21,0),Vector3(0.09,0.48,0.72),STEEL)
		furniture.box(Vector3(0,0.53,s*0.23),Vector3(0.85,0.024,0.06),YELLOW)
	var bench := furniture.build(mat)
	for district in [-100,0,100]:
		var points: Array[Vector2] = []
		for i in 5:
			var x: float = district-31+15*i
			var z := south(x)-14.0
			# Keep the public footpath clear around the delivery pads.
			if absf(x) < 8 or absf(absf(x)-92) < 9:
				continue
			for j in 3:
				points.append(Vector2(x+j*0.88,z))
			for j in 7:
				vegetation.plant("grass",Vector2(x+rng.randf_range(-3,3),z-5+rng.randf_range(-2,0)))
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = bench
		multi.instance_count = points.size()
		for i in points.size():
			multi.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(points[i].x,0.04,points[i].y)))
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multi
		add_child(instance)
		for i in 10:
			var x: float = district-39+i*8.3
			for sign_z in [-1,1]:
				paving(x,9.5*sign_z,0.07,2.2,0.037,Color("baac95"))
			for k in 5:
				var z := rng.randf_range(83,89)
				paving(x+rng.randf_range(-3,3),z,0.38,0.16,0.019,Color("a3bd60"))
	# Small trailer stoops, surf racks and cafe tiles.
	for x in [-134,-117,-83,-66]:
		block(x,2.71,72.44,4.4,0.14,2.34,AQUA)
		for side in [-1,1]:
			block(x+side*2,1.34,71.4,0.11,2.68,0.11,CREAM)
			vegetation.plant("bush",Vector2(x+side*2.5,71))
		for i in 4:
			block(x-1.5+i,2.79,72.44,0.23,0.04,2.36,CREAM)
	for x in [-112,-68,29,112]:
		for j in 3:
			var col: Color = [RED,CREAM,AQUA][j]
			batch(x,91).box(Vector3(x+j*0.6,1.16,91),Vector3(0.53,2.32,0.18),col,Basis(Vector3.RIGHT,-0.22),Vector2(0.5,0.85))
		block(x+0.6,0.82,91.24,2.2,0.18,0.17,WOOD)
	for i in 20:
		for j in 3:
			paving(-7.6+i*0.8,-25.2+j*0.8,0.79,0.79,0.043,CREAM if (i+j)%2 else Color("db7d68"))

func _regional_signs() -> void:
	for row in [
		[544,8,-51,"CENTRAL BANK",STEEL],[608,8,-52,"SKY LOUNGE",AQUA],
		[480,6,-52,"CLUB",Color("af3b7d")],[736,7,79,"MEGA MALL",RED],
		[382,8.2,90,"STADIUM",AQUA],[525,6,23,"METRO CUSTOMS",STEEL],
		[416,5,24,"TAXI DEPOT",AQUA],[-631,4,58,"AIRBOAT DOCK",STEEL],
		[135,12,-643,"AIRPORT",AQUA],[465,8,-1088,"PRISON",STEEL],
		[-576,4,-186,"DIRT STRIP",RED],[-63,5,-490,"DEPOT",STEEL]]:
		_sign(row[0],row[1],row[2],row[3],row[4])

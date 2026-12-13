extends RefCounted
const Terrain := preload("res://world/terrain.gd")
const STUCCO := [Color("f69483"),Color("6bc9bd"),Color("ecbd72"),Color("faf1db"),Color("98a5d5")]
const TILE := [Color("b85840"),Color("3d797a"),Color("486682")]
const DECK := Color("b29070")
const NIGHT := Color(1,0.84,0.46,0.62)
var bays := {}
var landings := []
var buildings := 0

func layout(r: RefCounted) -> void:
	var serial := 0
	for name: String in Terrain.towns:
		var c: Vector2 = Terrain.towns[name]
		var id := Terrain.zone(c)
		bays[name] = []
		# A market square and a perimeter bus route. Exposed corners sit on pilings.
		for x in [-40,-17,17,40]:
			for z in [-40,-17,17,40]:
				serial += 1
				var p := c+Vector2(x,z)
				if Terrain.road_distance(p)<14.99 or not Terrain.dry(p): continue
				if bays[name].size()<2 and (abs(z)==17 or abs(x)==17):
					_parking(r,p,name,serial)
					continue
				if serial%7==0 or bays[name].is_empty() and abs(x)==40 and z==-40:
					_beacon(r,p,serial,id)
				else:
					_house(r,p,id,serial)
	# Public launch ramps are placed alongside open spans, outside traffic lanes.
	for path: PackedVector2Array in Terrain.routes:
		var last := Vector2.INF
		for i in range(8,path.size()-10,5):
			var p := path[i]
			if p.distance_squared_to(last)<180000 or Terrain.dry(p) or not Terrain.dry(path[i-8]): continue
			var u := Terrain._edge(path,i)
			var berth := p+u*11
			if not _clear_water(berth) or not _clear_water(berth+u*16): continue
			var d := u.orthogonal()
			var angle := atan2(d.x,d.y)
			var pier := p+u*7.1
			var basis := Basis(Vector3.UP,angle)
			var y := Terrain.deck(p)
			r.box(pier,0.01+y,3.8,0.17,11,DECK,basis)
			for plank in 16:
				r.box(pier+d*(plank*0.69-5.14),y+0.102,3.8,0.017,0.054,Color("7f5849"),basis)
			var pole := pier+u*1.6
			r.box(pole,y+1.93,0.17,3.96,0.17,r.GLASS)
			r.box(pole,y+4.02,0.61,0.28,0.61,NIGHT)
			r.lamps.append(Vector3(pole.x,y+3.9,pole.y))
			for sign_x: float in [-4.8,4.8]:
				var post := pier+u*1.6+d*sign_x
				r.box(post,0.5+y*0.5,0.28,2+y,0.28,r.GLASS)
				r.box(post,1.56+y,0.42,0.34,0.42,r.LIT)
			landings.append([berth,angle])
			last = p

func _clear_water(p: Vector2) -> bool:
	if Terrain.road_distance(p)<9: return false
	for i in 8:
		if Terrain.dry(p+Vector2.from_angle(i*PI/4)*3.5): return false
	return true

func _parking(r: RefCounted,p: Vector2,name: String,i: int) -> void:
	r.box(p,0.022,17,0.04,18,Color("a29c99"))
	for x in [-6,-2,2,6]:
		r.box(p+Vector2(x,-3),0.05,0.14,0.01,7,r.LEMON)
	r.box(p+Vector2(0,-6),0.13,12,0.15,0.26,r.CONCRETE)
	for x in [-7,7]: r.box(p+Vector2(x,0),1.9,0.24,3.8,0.24,r.GLASS)
	r.box(p+Vector2(0,-3),3.9,15.4,0.36,6.6,STUCCO[i%5])
	r.box(p,3.83,15,0.19,0.8,r.LIT)
	bays[name].append(p+Vector2(0,-2))

func _house(r: RefCounted,p: Vector2,id: int,i: int) -> void:
	buildings += 1
	var paint: Color = STUCCO[i%5]
	var roof: Color = TILE[i%3]
	var floors := (3+i%6) if id==1 else (1+i%2)
	if id==4: paint = Color("a76447")
	var h := floors*3.1
	r.box(p,0.034,18,0.07,17,DECK if id==2 else r.CONCRETE)
	r.wall(p,13.5,h,10,paint)
	for level in floors:
		var y := level*3.1+1.54
		for x in [-4,0,4]:
			r.box(p+Vector2(x,0),y,2.4,1.7,10.08,r.GLASS)
			r.box(p+Vector2(x,0),y-0.18,2.28,0.11,10.16,NIGHT)
		r.box(p,y,13.6,1.54,6,r.GLASS)
		for z in [-2,0,2]:
			r.box(p+Vector2(0,z),y,13.72,1.66,0.23,paint)
		if id==1:
			r.box(p+Vector2(0,5.45),y-1.21,13.7,0.27,1.2,r.CONCRETE)
			r.box(p+Vector2(0,6),y-0.52,13.7,0.18,0.13,r.TEAL)
	r.box(p+Vector2(0,5.24),1.3,1.72,2.61,0.45,roof)
	r.box(p+Vector2(0,5.65),2.71,6,0.23,2.1,roof)
	if id==1:
		r.box(p,h+0.4,14,0.82,11,r.CONCRETE)
		r.box(p,h+0.8,14.3,0.15,11.3,r.LIT)
		r.box(p,h+1.5,6,1.45,4,roof)
	else:
		r.box(p,h+1.1,15.2,2.3,12.4,roof,Basis.IDENTITY,Vector2(0.76,0.08))
		r.box(p+Vector2(4,-2),h+1.78,1.1,1.67,1,paint)
		for x in [-6,6]: r.box(p+Vector2(x,6.8),0.55,3,1.1,1.9,Color("4b834d"))
	for x in [-9,9]:
		var tree := p+Vector2(x,-6)
		if Terrain.road_distance(tree)<7 or not Terrain.dry(tree): continue
		var key: Vector2i = r.cell(tree)
		if not r.trees.has(key): r.trees[key] = []
		r.trees[key].append([tree,1.13,Terrain.tree_kind(id,i)])

func _beacon(r: RefCounted,p: Vector2,i: int,id: int) -> void:
	r.box(p,0.024,17,0.04,17,Color("e4c590"))
	r.obstacles.append(Rect2(p-Vector2.ONE*3,Vector2.ONE*6))
	var color: Color = Color("ec5241") if id==5 else TILE[i%3]
	for k in 6:
		var w := 6.0-0.57*k
		for j in 3:
			r.box(p,k*2+1,w,2,w*0.62,color if k%2 else r.CONCRETE,Basis(Vector3.UP,PI*j/3),Vector2(0.91,0.91))
	r.box(p,12.14,5,0.34,5,r.GLASS)
	r.box(p,13.25,2.8,1.9,2.8,r.LIT)
	r.box(p,14.84,4.5,1.4,4.5,color,Basis.IDENTITY,Vector2(0.17,0.17))
	r.lamps.append(Vector3(p.x,13.5,p.y))

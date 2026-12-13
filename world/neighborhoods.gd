extends RefCounted
# Compact, deterministic parcels. Only active cells generate the detailed models.
const Terrain := preload("res://world/terrain.gd")
const Streets := preload("res://world/streets.gd")
const Geometry := preload("res://art/geometry.gd")
const Facade := preload("res://world/frontage.gd")
var parcels := {}
var parking := {}
var clearances := {}
var walls := {}
var lighting: Array[Vector3] = []
var plan: Streets
var count := 0
var roadside := 0

func _key(p: Vector2) -> Vector2i:
	return Vector2i((p/128).floor())

func _reserve(rect: Rect2) -> void:
	var low := Vector2i(((rect.position-Vector2.ONE*14)/32).floor())
	var high := Vector2i(((rect.end+Vector2.ONE*14)/32).floor())
	for x in range(low.x,high.x+1):
		for y in range(low.y,high.y+1):
			var k := Vector2i(x,y)
			if not clearances.has(k): clearances[k] = []
			clearances[k].append(rect)

func occupied(p: Vector2,margin: float) -> bool:
	var key := Vector2i((p/32).floor())
	if clearances.has(key):
		for rect: Rect2 in clearances[key]:
			if rect.grow(margin).has_point(p): return true
	return false

func _protect(p: Vector2,r: float) -> void:
	_reserve(Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2))

func layout(r: RefCounted) -> void:
	plan = r.streets
	for rect: Rect2 in r.obstacles: _reserve(rect)
	for bays: Array in r.villages.bays.values():
		for p: Vector2 in bays: _protect(p,10)
	for p: Vector2 in r.RAIL: _protect(p,5)
	_protect(Vector2(382,66),29)
	_protect(Vector2(736,77),19)
	for x in [-218,-163,-116,-32,94,140,212,290]:
		for z in [-603,-567,-477,-430]:
			_protect(Vector2(x+8,z),12)
	for pair: Array in r.grammar.landmarks.values(): _protect(Vector2(pair[0],pair[1]),4)
	var vehicles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/vehicles.json"))
	for spec: Dictionary in vehicles.values():
		if spec.has("spawn"): _protect(Vector2(spec.spawn[0],spec.spawn[1]),3)
	var missions: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign.json"))
	for mission: Dictionary in missions:
		for step: Array in mission.steps: _protect(Vector2(step[1],step[2]),4)
	var encounters: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/encounters.json"))
	for step: Array in encounters: _protect(Vector2(step[1],step[2]),3)
	# The same setbacks apply on both sides of the gridded streets and market ring.
	var serial := 0
	for bucket: Array in plan.sections.values():
		for row: Array in bucket:
			if row[4] not in ["city","market","trail"] or row[5]%5!=2 or row[7]: continue
			var p: Vector2 = row[0]
			var axis: Vector2 = row[1]
			for side: float in [-1,1]:
				serial += 1
				_lot(p,axis.orthogonal()*side,row[2],serial,false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 74
	for path: PackedVector2Array in Terrain.routes:
		var distance := 0.0
		for i in range(1,path.size()-1):
			distance += path[i-1].distance_to(path[i])
			if distance<20.0: continue
			distance = 0
			var p := path[i]
			if not Terrain.dry(p) or plan.on_grid(p,2) or Terrain.deck(p)>0.02: continue
			var local := not Terrain.town(p,320).is_empty()
			var activity := 0.95 if local else clampf(0.50+Terrain.noise.get_noise_2dv(p*0.45)*0.68,0.22,0.83)
			for side: float in [-1,1]:
				if rng.randf()>activity: continue
				_lot(p,Terrain._edge(path,i)*side,6.4,rng.randi_range(0,60000),true)

func _lot(p: Vector2,out: Vector2,half: float,serial: int,highway: bool) -> void:
	var c := p+out*(half+13)
	var biome := Terrain.zone(c)
	if biome==0 or occupied(c,9.1) or plan.on_grid(c,10) or Terrain.road_distance(c)<14.95: return
	# Check both the rear corners and the whole forecourt. The same transform
	# drives the foundation, parking bay, wall collision and visibility queries.
	var front := -out
	var along := front.orthogonal()
	for dx: float in [-8,0,8]:
		for dz: float in [-5.4,4.4,10.1]:
			var at := c+along*dx+front*dz
			if occupied(at,0.9) or plan.on_grid(at,1.1) or Terrain.road_distance(at)<7.7: return
			var h := Terrain.sample(at)
			if h< -0.012 or h>0.085: return
	var angle := atan2(front.x,front.y)
	var frame := Transform2D(along,front,c)
	var kind := "home"
	match biome:
		1: kind = ["hotel","shop","home","shop"][serial%4]
		2: kind = "shop" if serial%5==0 else "stilt"
		3: kind = "garage" if serial%3 else "shop"
		4: kind = "shop" if serial%4==0 else "lodge"
		5: kind = ["shop","home","home","hotel","home"][serial%5]
	var shop := kind in ["garage","shop","hotel"]
	var k := _key(c)
	if not parcels.has(k): parcels[k] = []
	parcels[k].append([frame,kind,serial,biome,highway])
	var local := Rect2(-6,-4.5,12,9) if shop else Rect2(-6,-4.5,9.5,9)
	var bounds := frame*local
	walls[bounds] = [frame.affine_inverse(),local]
	_reserve(frame*Rect2(-8.45,-5.1,16.9,15.4))
	if highway:
		roadside+=1
		if shop or serial%2: lighting.append(Vector3(c.x+front.x*9,4.25,c.y+front.y*9))
	if shop:
		var bulb := c+front*5.7
		lighting.append(Vector3(bulb.x,3.5,bulb.y))
	if serial%4!=0:
		var bay: Vector2 = frame*(Vector2(3.9,7.7) if shop else Vector2(5.75,3.4))
		var cell := _key(bay)
		if not parking.has(cell): parking[cell] = []
		parking[cell].append([bay,angle,serial,biome,frame*Vector2(-4.25,11.6)])
	count+=1

func bake(key: Vector2i,g: Geometry,poses: Array) -> void:
	for parcel: Array in parcels.get(key,[]):
		Facade.new().bake(g,poses,parcel)

extends RefCounted
# Compact, deterministic parcels. Only active cells generate the detailed models.
const Terrain := preload("res://world/terrain.gd")
const Streets := preload("res://world/streets.gd")
const Geometry := preload("res://art/geometry.gd")
const Facade := preload("res://world/frontage.gd")
var parcels := {}
var parking := {}
var signs := {}
var clearances := {}
var walls := {}
var roofs := {}
var drives := {}

func _roof(bounds: Rect2) -> void:
	var low := Vector2i((bounds.grow(8).position/32).floor())
	var high := Vector2i((bounds.grow(8).end/32).floor())
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			var cell := Vector2i(x,z)
			if not roofs.has(cell): roofs[cell] = []
			roofs[cell].append(bounds)

# Index the full driveway up to the pavement across cell boundaries.
# Reject both the visible tree and its collider before a cell is baked.
func driveway_clear(p: Vector2) -> bool:
	for row: Array in drives.get(Vector2i((p/32).floor()),[]):
		if row[1].has_point(row[0]*p): return false
	return true

func canopy_clear(p: Vector2,margin: float) -> bool:
	if not driveway_clear(p): return false
	for rect: Rect2 in roofs.get(Vector2i((p/32).floor()),[]):
		var at := p
		var wall := rect
		if walls.has(rect):
			at = walls[rect][0]*p
			wall = walls[rect][1]
		if at.distance_to(at.clamp(wall.position,wall.end))<margin: return false
	return true


var lighting: Array[Vector3] = []
var entry_colors := {}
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
	for rect: Rect2 in r.obstacles:
		_reserve(rect)
		if minf(rect.size.x,rect.size.y)>=3.0: _roof(rect)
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
	_gateways()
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
			var activity := 0.95 if local else clampf(0.71+Terrain.noise.get_noise_2dv(p*0.45)*0.56,0.38,0.94)
			for side: float in [-1,1]:
				if rng.randf()>activity: continue
				_lot(p,Terrain._edge(path,i)*side,6.4,rng.randi_range(0,60000),true)

# Place a two-sided nameboard on clear land just before each market ring.
func _gateways() -> void:
	for name: String in Terrain.towns:
		var center: Vector2 = Terrain.towns[name]
		var done := false
		for path: PackedVector2Array in Terrain.routes:
			for i in range(1,path.size()-2,2):
				var radial := path[i].distance_to(center)
				if radial<87 or radial>116: continue
				var u := Terrain._edge(path,i)
				var front := u if u.x+u.y>0 else -u
				var p := path[i]-front*10.2
				if occupied(p,7) or plan.on_grid(p,7) or Terrain.road_distance(p)<9.8: continue
				var a := p-front.orthogonal()*6
				var b := p+front.orthogonal()*6
				if not Terrain.dry(p) or not Terrain.dry(a) or not Terrain.dry(b): continue
				if Terrain.road_distance(a)<8 or Terrain.road_distance(b)<8: continue
				var key := _key(p)
				if not signs.has(key): signs[key] = []
				signs[key].append([Transform2D(front.orthogonal(),front,p),name])
				_protect(p,5.8)
				lighting.append(Vector3(p.x,4.1,p.y))
				done = true
				break
			if done: break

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
		3: kind = ["garage","shop","hotel","shop","garage"][posmod(hash(Vector2i(c.round())),5)]
		4: kind = "shop" if serial%4==0 else "lodge"
		5: kind = ["shop","home","home","hotel","home"][serial%5]
	var shop := kind in ["garage","shop","hotel"]
	var k := _key(c)
	if not parcels.has(k): parcels[k] = []
	parcels[k].append([frame,kind,serial,biome,highway])
	var local := Rect2(-6,-4.5,12,9) if shop else Rect2(-6,-4.5,9.5,9)
	var bounds := frame*local
	walls[bounds] = [frame.affine_inverse(),local]
	_roof(bounds)
	_reserve(frame*Rect2(-8.45,-5.1,16.9,15.4))
	if highway:
		roadside+=1
		if shop or serial%2:
			var lamp := frame*Vector2(-6.92,11.8)
			lighting.append(Vector3(lamp.x,4.25,lamp.y))
	var address := Facade.address(c)
	if shop or address%3==0:
		var variant := Facade.facade_style(address,serial)
		var bulb := frame*Vector2(Facade.entry_x(kind,address,variant),5.47)
		var point := Vector3(bulb.x,2.38 if shop else 2.7,bulb.y)
		lighting.append(point)
		entry_colors[point] = Facade.entry_light(kind,address,variant)
	if serial%4!=0:
		var bay: Vector2 = frame*(Vector2(3.9,7.7) if shop else Vector2(5.75,3.4))
		var cell := _key(bay)
		if not parking.has(cell): parking[cell] = []
		parking[cell].append([bay,angle,serial,biome,frame*Vector2(-4.25,11.6)])
		var drive := Rect2(1.84,4.57,4.12,6.9) if shop else Rect2(3.69,0.14,4.12,11.33)
		var area: Rect2 = frame*drive
		var low := Vector2i((area.position/32).floor())
		var high := Vector2i((area.end/32).floor())
		var row := [frame.affine_inverse(),drive]
		for x in range(low.x,high.x+1):
			for z in range(low.y,high.y+1):
				var slot := Vector2i(x,z)
				if not drives.has(slot): drives[slot] = []
				drives[slot].append(row)
	count+=1

func bake(key: Vector2i,g: Geometry,poses: Array) -> void:
	for signboard: Array in signs.get(key,[]):
		Facade.new().gateway(g,poses,signboard[0],signboard[1])
	for parcel: Array in parcels.get(key,[]):
		Facade.new().bake(g,poses,parcel)

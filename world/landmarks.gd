extends RefCounted

# Surveyed empty plots, outside junctions, scripted bays and carriageways.
# Buildings face the local access road. Heights are measured from the paving.
const LOTS := [
	["low-poly-hospital",252,-594,180],["red-brick-school",252,-466,180],
	["town-police-station",-32,-294,0],["fire-training-tower",-164,-294,0],
	["Hangar1",328,-594,180],["flat_square_brick",486,-42,0],
	["modern-grey-townhome",486,-90,180],["suburban-family-house",486,38,180],
	["modern-flat-roof-villa",486,86,0],["ranch-bungalow",614,86,0],
	["stilt-beach-house",742,-90,180],["cozy-starter-house",742,-42,0],
	["low-poly-taxi-stand",622,-42,0],["town-atm-booth",638,-70,180],
	["ev-charging-station",658,38,180]
]
var game: Node
# Source-space collision sections depend only on the immutable mesh.
# Share their value arrays between sessions, never the active physics bodies.
static var _slices := {}
var boxes := {}
var footprints := []
var placed := {}
var fragile: Array[Dictionary] = []
var clatter := -1.0

func strike(g: Node,car: Node,before: Vector2) -> void:
	if car.velocity.length_squared()<16 or car.pos.distance_squared_to(g.pos)>2600 or car.position.y>1.5: return
	var tip: Vector2 = car.forward()*car.half_axis*signf(car.velocity.dot(car.forward()))
	var nose: Vector2 = car.pos+tip
	for i in range(fragile.size()-1,-1,-1):
		var prop := fragile[i]
		if prop.center.distance_squared_to(nose)>36: continue
		for wall: Rect2 in prop.walls:
			var p := Geometry2D.get_closest_point_to_segment(wall.get_center(),before+tip,nose)
			if p.distance_squared_to(p.clamp(wall.position,wall.end))>car.radius*car.radius: continue
			var node: MeshInstance3D = prop.node
			for part: Rect2 in prop.walls: g.island.remove_wall(part)
			prop.body.collision_layer = 0
			prop.body.collision_mask = 0
			node.hide()
			fragile.remove_at(i)
			var v := Vector3(car.velocity.x*0.33,3.3,car.velocity.y*0.33)
			var chunk: Node3D = g.effects.particle(node.mesh,node.position+Vector3.UP*0.22,v,2.2,true,Vector3.ONE)
			chunk.rotation = node.rotation
			for j in 3:
				g.effects.particle(g.effects.cube(Color("daa373") if j==0 else Color("7c8494")),node.position+Vector3.UP*0.62,v+Vector3(j-1,1,j-2)*2.1,1.65,true,Vector3(0.19,0.09,0.24))
			if g.clock>clatter and car.pos.distance_squared_to(g.pos)<375:
				g.audio.play("scrape",-14,1.09)
				g.audio.road.event("car_crash",-26,1.45)
				clatter = g.clock+0.25
			car.velocity *= 0.94
			break

func build(owner: Node) -> void:
	game = owner
	for lot: Array in LOTS:
		var node := place(lot[0],lot[1],lot[2],lot[3],"section")
		var size := node.mesh.get_aabb().size
		var side := -1 if lot[3]==0 else 1
		game.island.lamps.append(node.position+Vector3(0,3.25,side*(size.z*0.5+0.6)))
	# Off-street aprons keep the authored street graph and centre lines intact.
	for row: Array in [[1,252,-451],[2,-32,-308],[3,328,-583],[4,-164,-304]]:
		place("road_%d_straight_no_sides"%row[0],row[1],row[2],0,"ground")
		for side in [-1,1]:
			place("road_side_full",row[1]+side*7.5,row[2],0 if side==1 else 180,"ground")
	for x in [-1,1]:
		for n in 3:
			place("white_picket_fence_closed_left",486+x*(2.9+n*2.35),44.8)
			place("wooden_fence_closed",614+x*(4.0+n*2.2),77.2)
			place("plaster_wall",486+x*(2.1+n*2),79.5)
		place("Brick_Inset_Window" if x<0 else "Brick_Inset",486+x*2,-33.6)
		place("Brick_Column_RedBricks",486+x*4,-33.6)
	# Key Lento, behind the storefronts and on the outside of the walk lanes.
	for side in [-1,1]:
		place("traffic_light",252+side*7,-449,90*side,"section")
		place("busstop",side*84,side*12.6,0 if side>0 else 180,"section")
		place("trash_can",side*81.3,side*12.6)
		for x in [-86,16,91]:
			place("dumpster_diagonal_closed",x,40.4*side,90*side)
			place("trashbag_1",x+1.8,40.3*side)
			place("metaltrashcan_beaten",x-2,40.45*side)
		for x in [-80,0,120]:
			place("duct",x,39*side,0,"trim",2.62)
			place("vent_cover",x,39.54*side,90,"trim",2.63)
			for y in 3: place("pipe",x+1,38.7*side,0,"trim",0.03+y)
	# Dispatch bays, a school forecourt and the ambulance entrance.
	place("school-bike-shed",241,-455,180,"section")
	place("town-bus-stop",263,-451,180,"section")
	place("hospital-signage-set",245,-578,180,"section")
	place("rescue-equipment-set",-171,-300,0,"section")
	place("fire-safety-props",-159,-299)
	place("police-roadblock-set",-45,-308,0,"section")
	place("trash_can",265,-454)
	for j in 8:
		place("white_picket_fence_closed_left",234,-458+j*2.37,90)
		place("wooden_fence_closed",270,-457+j*2.19,90)
	for p in [[486,-90],[486,38],[486,86],[742,-42],[742,-90],[614,86]]:
		place("metaltrashcan_beaten",p[0]+7.82,p[1]+6.25)
		place("trashbag_1",p[0]+7.8,p[1]+5.48)
	for x in [-31,-16,16,31]:
		place("vent_cover",x,38.57*-1,90,"trim",3.21)
		for y in 4: place("pipe",x-3,-38.71,0,"trim",y+0.06)
		place("metaltrashcan_beaten",x-4.3,-40.7)
		place("trashbag_1",x-4.9,-40.1)
	for x in [-82,-62,62,82]:
		place("wooden_fence_closed",x,-46)
	for s in [-1,1]:
		place("busstop_clean_bench",s*28,12.6*s,0 if s>0 else 180,"section")
		place("busstop_clean_bench_round_roof",s*104,68.1*s,0 if s>0 else 180,"section")
	if game.fleet.catalog.available("Beach_Umbrella_Open_Pink"): beach()
	game = null

func beach() -> void:
	for x in [-62,-31,33,67]:
		var z: float = game.Island.south(x)-9.5
		place("Beach_Umbrella_Open_Pink" if x<0 else "Beach_Umbrella_Open_Teal",x,z,0,"section")
		place("Sun_Lounger_Pink",x-1.2,z+0.35,180)
		place("Coolbox_Beach_Teal",x+0.9,z+0.2)
		place("Cafe_Table_Teal",x+2.15,z-0.7)
		for i in range(-1,2): place("Boardwalk_Plank_4m_Cream",x+4*i,z-4,0,"ground")
		place("Bollard_Rope_Teal",x-4,z-5.65)
		place("Streetlamp_ArtDeco_NightOn",x+5,z-5.6)
		game.island.lamps.append(Vector3(x+5,3.2,z-5.6))
		if x>0:
			place("Shopfront_ArtDeco_4m_NightOn",x,z-6.8,180,"section")
			place("Hotel_Balcony_4m_Cream",x,z-6.8,180,"trim",4.68)
			place("Neon_Hotel_Sign_NightOn",x+2.16,z-6.4,180,"trim",4.1)
			place("Corner_ArtDeco_4m_Teal",x-4.2,z-7.9,180,"section")
			place("Vending_Machine_80s_NightOn",x+2.9,z-5.4)

func place(id: String,x: float,z: float,yaw := 0,mode := "box",y := 0.038) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = game.fleet.catalog.landmark(id)
	node.rotation.y = deg_to_rad(yaw)
	node.name = id
	var size := node.mesh.get_aabb().size
	node.position = Vector3(x,0.052-size.y if mode=="ground" else y,z)
	var cell: Vector2i = game.regions.cell(Vector2(x,z))
	var groups: Dictionary = game.stream.key_groups
	if not groups.has(cell):
		groups[cell] = Node3D.new()
		game.island.add_child(groups[cell])
	groups[cell].add_child(node)
	placed[id] = int(placed.get(id,0))+1
	var bounds := node.transform*node.mesh.get_aabb()
	footprints.append(Rect2(bounds.position.x,bounds.position.z,bounds.size.x,bounds.size.z))
	if mode in ["ground","trim"]: return node
	if not boxes.has(id):
		if mode=="section":
			if not _slices.has(id): _slices[id] = sections(node.mesh)
			boxes[id] = _slices[id]
		else:
			boxes[id] = [node.mesh.get_aabb()]
	var body := StaticBody3D.new()
	node.add_child(body)
	var walls: Array[Rect2] = []
	for box: AABB in boxes[id]:
		var shape := CollisionShape3D.new()
		var hull := BoxShape3D.new()
		hull.size = box.size
		shape.shape = hull
		shape.position = box.get_center()
		body.add_child(shape)
		# Mirror the same geometry into the game's swept collision grid.
		var wall := node.transform*box
		var rect := Rect2(wall.position.x,wall.position.z,wall.size.x,wall.size.z)
		walls.append(rect)
		game.island.add_wall(rect)
	if id.begins_with("white_picket") or id.begins_with("wooden_fence") or id.begins_with("Beach_Umbrella") or id.begins_with("Coolbox") or id in ["metaltrashcan_beaten","trashbag_1","trash_can","police-roadblock-set"]:
		fragile.append({"node":node,"body":body,"walls":walls,"center":Vector2(x,z)})
	return node

# Scan a horizontal section of the triangles. Roof overhangs, open bus shelters,
# stilt foundations and police forecourts must not become solid bounding boxes.
func sections(mesh: Mesh) -> Array:
	var cells := {}
	var size := mesh.get_aabb().size
	var step := 0.22 if size.x>5 else 0.1
	var faces := mesh.get_faces()
	for i in range(0,faces.size(),3):
		for height: float in [0.66,1.42]:
			var hits := PackedVector2Array()
			for j in 3:
				var a := faces[i+j]
				var b := faces[i+(j+1)%3]
				if (a.y>height)==(b.y>height): continue
				var pt := a.lerp(b,(height-a.y)/(b.y-a.y))
				hits.append(Vector2(pt.x,pt.z))
			if hits.size()!=2: continue
			var n := maxi(1,ceili(hits[0].distance_to(hits[1])/step*1.6))
			for s in n+1:
				var key := Vector2i((hits[0].lerp(hits[1],float(s)/n)/step).floor())
				cells[key] = true
	var result := []
	for p: Vector2i in cells.keys():
		if not cells.has(p): continue
		var lo := p
		var hi := p
		var axis := Vector2i.RIGHT if cells.has(p+Vector2i.RIGHT) or cells.has(p-Vector2i.RIGHT) else Vector2i.DOWN
		while cells.has(lo-axis): lo -= axis
		while cells.has(hi+axis): hi += axis
		var k := lo
		while k!=hi+axis:
			cells.erase(k)
			k += axis
		result.append(AABB(Vector3(lo.x*step,0,lo.y*step),Vector3((1+hi.x-lo.x)*step,minf(2.2,size.y),(1+hi.y-lo.y)*step)))
	return result

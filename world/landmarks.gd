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
var boxes := {}
var footprints := []
var placed := {}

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
		for x in [-50,50]:
			place("traffic_light",x+side*8.5,side*11,90*side,"section")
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
			place("Vending_Machine_80s_NightOn",x+2.9,z-5.4)

func place(id: String,x: float,z: float,yaw := 0,mode := "box",y := 0.038) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = game.fleet.catalog.model(id)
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
		boxes[id] = sections(node.mesh) if mode=="section" else [node.mesh.get_aabb()]
	var body := StaticBody3D.new()
	node.add_child(body)
	for box: AABB in boxes[id]:
		var shape := CollisionShape3D.new()
		var hull := BoxShape3D.new()
		hull.size = box.size
		shape.shape = hull
		shape.position = box.get_center()
		body.add_child(shape)
		# Mirror the same geometry into the game's swept collision grid.
		var wall := node.transform*box
		game.island.add_wall(Rect2(wall.position.x,wall.position.z,wall.size.x,wall.size.z))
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

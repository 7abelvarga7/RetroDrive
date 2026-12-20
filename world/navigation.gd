extends RefCounted
const Terrain := preload("res://world/terrain.gd")
# All sessions use the same static Terrain network. Search is synchronous
# on the game thread. No per-trip or per-save information is kept here.
static var _network: AStar2D
var graph: AStar2D
var ids := {}

func _init() -> void:
	if _network:
		graph = _network
		return
	graph = AStar2D.new()
	# Keep road junctions exactly, decimate the splines between them.
	for path: PackedVector2Array in Terrain.routes:
		var last := -1
		for i in path.size():
			var p := path[i]
			if i%4 and p!=p.round() and i!=path.size()-1: continue
			last = _node(p,last)
	for row in [
		[[-818,0],[-704,0],[-576,0],[-448,0],[-150,0],[-50,0],[50,0],[150,0],[448,0],[576,0],[704,0],[820,0]],
		[[50,-1344],[50,-1228],[50,-1100],[50,-972],[50,-706],[50,-640],[50,-512],[50,-384],[50,-330],[50,-60],[50,0],[50,60]],
		[[-247,-1100],[-156,-1100],[-78,-1100],[50,-1100],[178,-1100],[454,-1100],[528,-1100]],
		[[-270,-512],[-78,-512],[50,-512],[178,-512],[358,-512]],
		[[-704,-213],[-704,-128],[-704,0],[-704,128],[-712,128]],
		[[704,0],[704,128],[704,213]]
	]:
		var last := -1
		for pair: Array in row:
			var pt := Vector2(pair[0],pair[1])
			last = _span(last,pt)
	for center: Vector2 in [Vector2(576,0),Vector2(-576,0),Vector2(50,-512),Vector2(50,-1100)]:
		_grid(center,[-128,0,128],[-128,0,128])
	_grid(Vector2.ZERO,[-150,-50,50,150],[-60,0,60])
	for path: PackedVector2Array in Terrain.frontier.roads:
		var previous := -1
		for i in path.size():
			if i%4==0 or path[i]==path[i].round() or i==path.size()-1: previous = _node(path[i],previous)
	for p: Vector2 in Terrain.towns.values():
		_grid(p,[-55,0,55],[-55,0,55])
	_network = graph
	ids.clear()

func _node(p: Vector2,previous: int) -> int:
	var slot := Vector2i(p.round())
	if not ids.has(slot):
		var next := ids.size()
		ids[slot] = next
		graph.add_point(next,p)
	var index: int = ids[slot]
	if previous>=0 and previous!=index and not graph.are_points_connected(previous,index):
		graph.connect_points(previous,index)
	return index

func _span(last: int,p: Vector2) -> int:
	if last>=0:
		var a := graph.get_point_position(last)
		var count := ceili(a.distance_to(p)/12)
		for k in range(1,count):
			last = _node(a.lerp(p,float(k)/count),last)
	return _node(p,last)

func _grid(c: Vector2,xs: Array,ys: Array) -> void:
	for y in ys:
		var last := -1
		for x in xs: last = _span(last,c+Vector2(x,y))
	for x in xs:
		var last := -1
		for y in ys: last = _span(last,c+Vector2(x,y))

func route(from: Vector2,to: Vector2) -> PackedVector2Array:
	var a := graph.get_closest_point(from)
	var b := graph.get_closest_point(to)
	if a<0 or b<0 or graph.get_point_position(a).distance_to(from)>450 or graph.get_point_position(b).distance_to(to)>450:
		return PackedVector2Array()
	return graph.get_point_path(a,b)

func nearest(p: Vector2) -> Vector2:
	return graph.get_point_position(graph.get_closest_point(p))

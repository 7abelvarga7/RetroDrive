extends RefCounted
# Project onto the local portion of the route. An overpass or nearby loop
# must not skip the player forward to a different part of the trip.
var path := PackedVector2Array()
var lengths := PackedFloat64Array()
var bends := PackedInt32Array()
var angles := PackedFloat32Array()
var cursor := 0
var remaining := 0.0
var next := -1
var turn := 0.0
var metres := INF
var closest := Vector2.ZERO
var gap := INF
var progress := 0.0
var origin := Vector2.INF

func reset(points: PackedVector2Array) -> void:
	path = points
	cursor = 0
	progress = 0
	gap = INF
	origin = Vector2.INF
	next = -1
	turn = 0
	remaining = 0
	metres = INF
	lengths.resize(path.size())
	bends.clear()
	angles.clear()
	if path.size()<2: return
	lengths[0] = 0
	for i in range(1,path.size()):
		lengths[i] = lengths[i-1]+path[i-1].distance_to(path[i])
	remaining = lengths[-1]
	# Measure the tangent on either side of a junction. Merge samples from
	# one rounded corner so the instruction doesn't repeat on its exit.
	for i in range(1,path.size()-1):
		var a := i-1
		var b := i+1
		while a>0 and lengths[i]-lengths[a]<12: a -= 1
		while b<path.size()-1 and lengths[b]-lengths[i]<12: b += 1
		if minf(lengths[i]-lengths[a],lengths[b]-lengths[i])<5: continue
		var angle := (path[i]-path[a]).angle_to(path[b]-path[i])
		if absf(angle)<0.58: continue
		if not bends.is_empty() and lengths[i]-lengths[bends[-1]]<19 and signf(angles[-1])==signf(angle):
			if absf(angle)>absf(angles[-1]):
				bends[-1] = i
				angles[-1] = angle
			continue
		bends.append(i)
		angles.append(angle)

func locate(here: Vector2) -> void:
	if path.size()<2 or here==origin: return
	origin = here
	var best := INF
	var at := cursor
	for i in range(maxi(0,cursor-3),mini(cursor+10,path.size()-1)):
		var p := Geometry2D.get_closest_point_to_segment(here,path[i],path[i+1])
		var distance := p.distance_squared_to(here)
		if distance>=best: continue
		best = distance
		closest = p
		at = i
	cursor = at
	gap = sqrt(best)
	progress = lengths[at]+closest.distance_to(path[at])
	remaining = maxf(0,lengths[-1]-progress)+gap
	var j := bends.bsearch(cursor+1)
	while j<bends.size() and lengths[bends[j]]-progress<1.6: j += 1
	next = bends[j] if j<bends.size() else -1
	turn = angles[j] if next>=0 else 0.0
	metres = lengths[next]-progress+gap if next>=0 else remaining

func wrong_way(velocity: Vector2) -> bool:
	if path.size()<2 or velocity.length_squared()<25 or remaining<14: return false
	var tangent := path[cursor].direction_to(path[cursor+1])
	return tangent.dot(velocity.normalized())< -0.62

func distance(m: float) -> String:
	return "%.1f KM"%(m/1000) if m>=1000 else "%d M"%roundi(m)

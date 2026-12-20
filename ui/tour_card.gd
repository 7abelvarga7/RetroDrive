extends RefCounted
# Project the actual launch layout once per selection. No scene, graphics
# resources, input or profile state are attached to this miniature.
const Tour := preload("res://arcade/tour.gd")
const Match := preload("res://arcade/round.gd")
const Rush := preload("res://arcade/rush.gd")
const INK := Color("101127")
const LIGHT := Color("fff4df")
const SKY := Color("61d5ff")
const ROSE := Color("ff6098")
const MINT := Color("58f8d7")
const ORIGIN := Vector2(411,174)
var path := PackedVector2Array()
var spots := PackedVector2Array()
var colors := PackedColorArray()
var info := PackedStringArray()
var arena := false
var duel := false

func _spot(pos: Vector2,color: Color) -> void:
	spots.append(pos)
	colors.append(color)

func _pitch(v: Vector3,r: Match) -> Vector2:
	return ORIGIN+Vector2(-v.z/r.depth*77,v.x/r.width*30)

func _init(bit: int,id: int,chart: Tour.Route,hu: int) -> void:
	var gates := " KAPU" if hu else " GATES"
	var laps := " KÖR" if hu else " LAPS"
	var jet := bit<Tour.GP or bit==Tour.FINAL
	var run: Rush
	var field: Match
	if jet:
		var tour := Tour.new()
		tour.page = mini(2,id/Tour.PER_PAGE)
		tour.index = id
		tour.route = chart if chart else Tour.road(id)
		field = Match.new(Match.LAB,1,0,0,true)
		run = Rush.new(field,tour)
	arena = chart==null
	if arena:
		if jet:
			info = [str(run.sectors)+gates,"1000 PONT" if hu else "1000 PTS","TURBÓ" if hu else "FREE BOOST"]
			for i in run.sectors:
				_spot(_pitch(run.nodes[i],field),SKY if run.types[i]==Rush.SKY else ROSE)
			return
		var mode: int = Tour.MATCHES[bit-Tour.AIR]
		field = Match.new(mode,1,0)
		duel = mode==Match.DUEL
		if duel:
			info = ["1 VS 1","3 GÓL" if hu else "3 GOALS","150 S"]
			for v in field.pads: _spot(_pitch(v,field),Color("ae8b68"))
		elif mode==Match.SMASH:
			info = ["18 CÉL" if hu else "18 TARGETS","85 S","NEHÉZ" if hu else "HEAVY BALL"]
			for v in field.marks: _spot(_pitch(v,field),ROSE)
		else:
			info = ["2"+laps,"20"+gates,"1 VS 1"]
			for v in field.marks:
				path.append(_pitch(v,field))
				_spot(path[-1],SKY if v.y>5 else MINT)
			path.append(path[0])
		return
	var count: int = Tour.LAPS[id] if jet else 1
	var bounds := chart.bounds
	var scale := minf(176/maxf(1,bounds.size.x),57/maxf(1,bounds.size.y))
	for j in 241:
		path.append((chart.at(chart.total*j/240.0)-bounds.get_center())*scale+ORIGIN)
	info = [str(roundi(chart.total*count))+" M",str(count)+(" LAP" if count==1 and not hu else laps)]
	if jet:
		info.append(str(run.count)+gates)
		for i in run.sectors:
			var kind := run.types[i]
			_spot(path[roundi((i+1)*240.0/run.sectors)],SKY if kind==Rush.SKY else (ROSE if kind==Rush.STRIKE else MINT))
	else:
		info.append("TOP 3")
		for i in 3: _spot(path[i*80],LIGHT)

func draw(h: Control,accent: Color,elapsed: float) -> void:
	# Banded contour grid and a raised ribbon, at native pixel resolution.
	for j in 15:
		var col := Color("161730").lerp(accent,0.17*(1.0-j/15.0))
		h.draw_rect(Rect2(310,137+j*5,198,5),col)
	for x in range(321,509,18):
		h.draw_rect(Rect2(x,137,1,75),Color("5555835c"))
	for y in range(147,210,14):
		h.draw_rect(Rect2(310,y,198,1),Color("5555835c"))
	h.draw_rect(Rect2(508,137,99,75),INK)
	for i in info.size():
		h.font.text(h,Vector2(558,150+i*21),info[i],LIGHT if i==0 else accent,1,true)
	if arena:
		h.draw_rect(Rect2(334,144,154,60),accent,false,2)
		if duel:
			h.draw_line(Vector2(411,144),Vector2(411,204),accent,1)
			h.draw_arc(ORIGIN,15,0,TAU,32,accent,1)
			for i in 2: h.draw_rect(Rect2(330+154*i,163,8,22),[MINT,ROSE][i])
			h.draw_circle(ORIGIN+Vector2(sin(elapsed*2)*37,cos(elapsed*3)*12),4,LIGHT)
	if path.size():
		h.draw_polyline(path,INK,7)
		h.draw_polyline(path,accent,3)
	for i in spots.size():
		var p := spots[i].round()
		if not duel: h.draw_circle(p,3.8,INK)
		h.draw_circle(p,1.3 if duel else 2.45,colors[i])
	if path.size():
		var at := fmod(elapsed*0.16,1.0)*(path.size()-1)
		var a := floori(at)
		var car := path[a].lerp(path[a+1],at-a).round()
		h.draw_rect(Rect2(car-Vector2(3,3),Vector2(7,7)),INK)
		h.draw_rect(Rect2(car-Vector2(2,2),Vector2(5,5)),LIGHT)

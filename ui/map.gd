extends Control
const Terrain := preload("res://world/terrain.gd")
const Island := preload("res://world/island.gd")
const INK := Color("221d35")
const GOLD := Color("ffc654")
var clip := Control.new()
var terrain: ImageTexture
var chart: ImageTexture
var game: Node
var large := false
var atlas := false
var zoom := 1.0
var pan := Vector2.ZERO
var route_start := Vector2.INF
var route_end := Vector2.INF
var directions := PackedVector2Array()
var route_length := 0.0
var direct := false
var stops := {}
const WORLD_CENTER := Vector2(276,153)
const SCALE := 0.048
const CENTER := Vector2(276,168)

func setup(parent: Node) -> void:
	game = parent
	stops = Terrain.towns.duplicate()
	stops.merge(game.traffic.Junctions.STOPS)
	stops["KEY LENTO"] = Vector2(-103,74)
	clip.clip_contents = true
	clip.mouse_filter = MOUSE_FILTER_IGNORE
	game.hud.add_child(clip)
	clip.add_child(self)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = MOUSE_FILTER_IGNORE
	var img := Image.create(552,306,false,Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	var region_chart: Image = Terrain.chart.duplicate()
	for rect: Rect2 in game.island.solids:
		if Rect2(-272,-165,544,300).has_point(rect.get_center()): continue
		var start := Vector2i(((rect.position+Terrain.HALF)/Terrain.STEP).round())
		var span := Vector2i((rect.size/Terrain.STEP).round()).max(Vector2i.ONE)
		region_chart.fill_rect(Rect2i(start,span),Color("be7862"))
	chart = ImageTexture.create_from_image(region_chart)
	for x in range(-204,204):
		var z := roundi(Island.coast(x))
		var height := z+roundi(Island.south(x))
		img.fill_rect(Rect2i(x+276,168-z,1,height),Color("eac483"))
		img.fill_rect(Rect2i(x+276,186-z,1,maxi(1,height-36)),Color("789c59"))
	for side in [-1,1]:
		for x in range(-23,23):
			var h := roundi(Island.cay(side*250+x))
			img.fill_rect(Rect2i(276+side*250+x,168-h,1,h*2),Color("eac483"))
	for x in range(-144,145,36):
		img.fill_rect(Rect2i(x+274,42,4,35),Color("a77458"))
	for z in [-60,60]:
		img.fill_rect(Rect2i(122,164+z,308,9),Color("655d6f"))
	for x in Island.CROSS:
		img.fill_rect(Rect2i(272+x,108,9,120),Color("655d6f"))
	img.fill_rect(Rect2i(15,160,522,16),Color("524957"))
	img.fill_rect(Rect2i(15,168,522,1),Color("f7cb64"))
	for dx in range(-21,22):
		var radius := roundi(Island.north_radius(dx))
		img.fill_rect(Rect2i(326+dx,15-radius,1,radius*2),Color("eac483"))
	img.fill_rect(Rect2i(321,0,10,108),Color("655d6f"))
	img.fill_rect(Rect2i(315,12,22,10),Color("655d6f"))
	for rect: Rect2 in game.island.solids:
		if not Rect2(-272,-165,544,300).has_point(rect.get_center()): continue
		img.fill_rect(Rect2i(Vector2i(rect.position+CENTER),Vector2i(rect.size)),Color("c37566"))
	terrain = ImageTexture.create_from_image(img)
	resize_map(false)

func resize_map(big: bool) -> void:
	large = big
	pan = Vector2.ZERO
	zoom = 1
	atlas = big
	size = Vector2(552,306) if big else Vector2(82,82)
	clip.size = size
	clip.position = Vector2(44,27) if big else Vector2(11,267)
	queue_redraw()

func bearing() -> float:
	return game.view.yaw if game.view.active else PI/4

func local(p: Vector2) -> Vector2:
	if large and atlas: return WORLD_CENTER+(p-pan)*SCALE*zoom
	return CENTER+p if large else (size/2+(p-game.pos).rotated(bearing())*0.85).round()

func navigate(cursor: Vector2,button: int) -> void:
	if not Rect2(Vector2.ZERO,size).has_point(cursor): return
	var p := (cursor-WORLD_CENTER)/(SCALE*zoom)+pan if atlas else cursor-CENTER
	if button==MOUSE_BUTTON_LEFT:
		game.life.gps = p.clamp(-Terrain.LIMIT,Terrain.LIMIT)
		var snap := 6.0
		for name: String in stops:
			if game.traffic.Junctions.STOPS.has(name):
				if atlas and zoom<10: continue
			elif not atlas: continue
			var gap := local(stops[name]).distance_to(cursor)
			if gap<snap:
				snap = gap
				game.life.gps = stops[name]
	elif button==MOUSE_BUTTON_RIGHT: game.life.gps = Vector2.INF
	elif atlas and button in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		zoom = clampf(zoom*(1.5 if button==MOUSE_BUTTON_WHEEL_UP else 1.0/1.5),1,32)
		pan = p-(cursor-WORLD_CENTER)/(SCALE*zoom) if zoom>1 else Vector2.ZERO
	queue_redraw()

func can_travel() -> bool:
	if game.riding or game.life.inside!="" or game.stream.aboard or game.sandbox.prison or game.wanted.stars>0 or game.layers.roof.is_finite() or game.motor_pool.air_time>0: return false
	if game.story and game.story.beat not in [game.story.Beat.LEDGER,game.story.Beat.FREE]: return false
	return game.campaign.side<0 and not game.campaign.active

func ride_bus() -> void:
	var name: Variant = stops.find_key(game.life.gps)
	if name==null or (not atlas and not game.traffic.Junctions.STOPS.has(name)): return
	if not can_travel(): return
	var p: Vector2 = stops[name]
	if name!="KEY LENTO" and not game.traffic.Junctions.STOPS.has(name):
		p = game.stream.regions.villages.bays[name][0]+Vector2(0,3)
	game.pos = p
	game.life.gps = Vector2.INF
	game.sandbox.swim = false
	game.stream.focus(p,true)
	game.stream.update(game,0)
	game.focus = game.ground(p)
	game.follow(0)
	game.missions.notify(game,name)
	resize_map(false)

func scroll_map(delta: Vector2) -> void:
	if atlas and zoom>1:
		pan = (pan-delta/(SCALE*zoom)).clamp(-Terrain.LIMIT,Terrain.LIMIT)
		queue_redraw()

func _land_link(a: Vector2,b: Vector2) -> bool:
	var n := maxi(1,ceili(a.distance_to(b)/4.0))
	for i in range(0,n+1):
		if not Island.land(a.lerp(b,float(i)/n)): return false
	return true

func gps_distance() -> float:
	var here: Vector2 = game.pos
	var dest: Vector2 = game.life.gps
	var free: bool = game.riding!=null and (game.riding.flying or game.riding.category=="boat")
	if route_end!=dest or here.distance_to(route_start)>9 or free!=direct:
		route_end = dest
		route_start = here
		direct = free
		directions.clear()
		if free or (here.distance_to(dest)<25 and _land_link(here,dest)):
			directions.append(here)
			directions.append(dest)
		else:
			directions = game.stream.regions.navigator.route(here,dest)
			if not directions.is_empty():
				if _land_link(here,directions[0]): directions.insert(0,here)
				if _land_link(directions[-1],dest): directions.append(dest)
		route_length = 0
		for i in range(1,directions.size()):
			route_length += directions[i].distance_to(directions[i-1])
	if directions.size()<2: return here.distance_to(dest)
	if directions[0]==route_start:
		return route_length-directions[0].distance_to(directions[1])+here.distance_to(directions[1])
	return route_length

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("307c89"))
	if not large:
		draw_set_transform(size/2,bearing(),Vector2.ONE*0.85)
	if not large or atlas:
		if atlas: draw_set_transform(WORLD_CENTER-pan*SCALE*zoom,0,Vector2.ONE*SCALE*zoom)
		else: draw_set_transform(size/2-game.pos.rotated(bearing())*0.85,bearing(),Vector2.ONE*0.85)
		draw_texture_rect(chart,Rect2(-Terrain.HALF-Vector2(2,2),Terrain.HALF*2),false)
		for road: Rect2 in game.regions.streets.roads:
			if atlas or road.grow(74).has_point(game.pos): draw_rect(road,Color("5b5266"))
		for bridge: Rect2 in game.regions.BRIDGES: draw_rect(bridge,Color("696275"))
		draw_rect(Rect2(448,-1106,160,12),Color("65586a"))
		draw_texture(terrain,-CENTER)
	else:
		draw_texture(terrain,Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)
	if large and (not atlas or zoom>=10):
		for loop in [1,3]:
			var line := PackedVector2Array()
			for stop: Vector2 in game.traffic.routes[loop]: line.append(local(stop))
			line.append(line[0])
			draw_polyline(line,Color("ec9871"),1.0)
		for stop: Vector2 in game.traffic.Junctions.STOPS.values():
			draw_circle(local(stop),3,INK)
			draw_circle(local(stop),2,GOLD)
		for bus: Node in game.cars:
			if bus.pilot=="line": draw_rect(Rect2(local(bus.pos)-Vector2(3,2),Vector2(6,4)),Color.WHITE)
	if game.story and (not atlas or zoom>4): story_markers(game.story)
	elif large and game.riding and game.riding.kind=="submarine":
		salvage_markers()
	for unit: Dictionary in game.wanted.units:
		draw_rect(Rect2(local(unit.pos)-Vector2(2,2),Vector2(4,4)),Color("f64757"))
	if large and game.life.filter!=2 and (not atlas or zoom>=3):
		for name: String in game.life.VENUES:
			var pt := local(game.life.VENUES[name])
			draw_circle(pt,2,Color("60f2d6"))
			if game.life.filter==1:
				game.hud.font.text(self,pt-Vector2(0,9),name,Color.WHITE,1,true,true)
	if not large or zoom>2:
		for row: Array in game.stream.regions.villages.landings:
			var at := local(row[0])
			if Rect2(Vector2.ZERO,size).has_point(at):
				draw_circle(at,3,INK)
				draw_rect(Rect2(at-Vector2(1,1),Vector2(3,3)),Color("76e2ff"))
	if game.life.gps.is_finite():
		var dest := local(game.life.gps)
		var here := local(game.pos)
		gps_distance()
		var line := PackedVector2Array()
		for i in directions.size():
			var point := directions[i]
			if i==0 and point==route_start: point = game.pos
			var screen := local(point)
			if line.is_empty() or line[-1]!=screen: line.append(screen)
			if not large and point.distance_to(game.pos)>100: break
		if not large: dest = here+(dest-here).limit_length(34)
		if line.size()>=2:
			draw_polyline(line,INK,4)
			draw_polyline(line,Color("7bfbe1"),2)
		draw_circle(dest,4,Color("7bfbe1"))
	var goal: Vector2 = game.goal()
	if goal.is_finite():
		var pt := local(goal)
		if not large:
			var d := pt-size/2
			pt = size/2+d/maxf(1,maxf(absf(d.x),absf(d.y))/34.0)
		draw_circle(pt,5,INK)
		draw_circle(pt,3,GOLD)
	var player := local(game.pos)
	var dir: Vector2 = game.riding.forward() if game.riding else game.facing
	if game.stream.aboard: dir = Vector2.from_angle(PI/2-game.stream.rail.rotation.y)
	if not large:
		dir = dir.rotated(bearing())
	draw_circle(player,5,INK)
	draw_colored_polygon(PackedVector2Array([player+dir*6,player-dir*3+dir.orthogonal()*3,player-dir*3-dir.orthogonal()*3]),Color.WHITE)
	draw_rect(Rect2(Vector2.ZERO,size),INK,false,4)
	draw_rect(Rect2(Vector2.ONE*2,size-Vector2.ONE*4),Color("ffecc5"),false,2)
	if large and atlas:
		var labels: Array[Rect2] = []
		for row: Dictionary in game.regions.districts:
			var offset: Vector2 = [Vector2(0,10),Vector2(35,-14),Vector2(-32,-14),Vector2(-10,-14),Vector2(0,-14)][game.regions.districts.find(row)] if zoom<3 else Vector2(0,-14)
			_label(row.name,local(row.center)+offset,Color.WHITE,labels)
		if zoom>2: _label("PRISON",local(game.regions.PRISON.get_center()),Color.WHITE,labels)
		for name: String in Terrain.towns:
			var point := local(Terrain.towns[name])
			if not Rect2(Vector2.ZERO,size).has_point(point): continue
			draw_circle(point,2,INK)
			draw_circle(point,1,GOLD)
			if game.life.filter!=2: _label(name,point-Vector2(0,11),Color("ffe7b8"),labels)
		var meters := 1000 if zoom<2 else (500 if zoom<5 else (100 if zoom<14 else 50))
		var bar := Vector2(meters*SCALE*zoom,0)
		draw_line(Vector2(10,296),Vector2(10,296)+bar,Color.WHITE,2)
		game.hud.font.text(self,Vector2(10,285),str(meters)+" M",Color.WHITE,1,false,true)
	elif large:
		game.hud.font.text(self,Vector2(12,12),game.Language.get_text("NORTH  /  KEY LENTO"),Color.WHITE,1,false,true)
		for landmark in [["DOT'S",Vector2(0,-34)],["LOW TIDE",Vector2(-100,33)],["HQ",Vector2(0,33)],["TRAILERS",Vector2(-100,80)],["MARINA",Vector2(0,-102)],["N BRIDGE",Vector2(50,-151)]]:
			game.hud.font.text(self,local(landmark[1]),landmark[0],Color.WHITE,1,true,true)
	if large:
		var stop: Variant = stops.find_key(game.life.gps)
		if stop!=null:
			draw_rect(Rect2(111,281,336,18),INK)
			game.hud.font.text(self,Vector2(279,286),str(stop)+"   /   "+game.Language.get_text(("UP  BUS" if game.pad.active else "F  BUS ON FOOT") if can_travel() else ("EXIT VEHICLE FOR BUS" if game.riding else "BUS UNAVAILABLE")),GOLD,1,true)
	if large and game.pad.active:
		var aim: Vector2 = game.pad.cursor.round()
		for arm: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			draw_line(aim+arm*2,aim+arm*8,INK,3)
			draw_line(aim+arm*2,aim+arm*7,Color.WHITE,1)

func _label(text: String,at: Vector2,tint: Color,labels: Array[Rect2]) -> void:
	var width := text.length()*6+6
	for offset in [0,15,-14,28,-28]:
		var pos := at+Vector2(0,offset)
		var rect := Rect2(pos-Vector2(width*0.5,1),Vector2(width,12))
		if not Rect2(Vector2(3,3),size-Vector2(6,6)).encloses(rect): continue
		var clear := true
		for occupied in labels:
			if occupied.intersects(rect):
				clear = false
				break
		if not clear: continue
		labels.append(rect)
		game.hud.font.text(self,pos.round(),text,tint,1,true,true)
		return

func salvage_markers() -> void:
	for i in game.motor_pool.WRECKS.size():
		if not (game.motor_pool.treasure & (1<<i)):
			game.hud.font.text(self,local(game.motor_pool.WRECKS[i]),"$",GOLD,1,true,true)

func story_markers(story: RefCounted) -> void:
	var turquoise := Color("51ffdb")
	for garage: Vector2 in game.motor_pool.SHOPS:
		game.hud.font.text(self,local(garage),"G",turquoise,1,true,true)
	if game.riding and game.riding.kind=="submarine":
		salvage_markers()
	if story.garage_open or story.beat in [story.Beat.IMPOUND,story.Beat.DEACON]:
		for zone: Rect2 in story.Props.ALLEYS:
			var axis := Vector2.RIGHT if zone.size.x > zone.size.y else Vector2.DOWN
			var d := axis*zone.size*0.47
			draw_dashed_line(local(zone.get_center()-d),local(zone.get_center()+d),turquoise,2,4)
	if story.garage_open:
		var at := local(story.Props.GARAGE)
		draw_circle(at,6,INK)
		game.hud.font.text(self,at-Vector2(0,3),"M",turquoise,1,true)
	if story.beat == story.Beat.FLIGHT:
		for i in 3:
			if story.props.pads[i].visible:
				game.hud.font.text(self,local(story.Props.DROPS[i])-Vector2(0,4),"X",Color("ff6877"),1,true,true)
		for boat in story.props.boats:
			draw_circle(local(Vector2(boat.position.x,boat.position.z)),2,Color("fb4a6f"))
	for gate in story.props.gates:
		if gate.visible:
			draw_rect(Rect2(local(Vector2(gate.position.x,gate.position.z))-Vector2(3,1),Vector2(6,3)),Color("ec5254"))
	if story.roadblock:
		draw_circle(local(story.roadblock.pos),4,Color("fc294c"))

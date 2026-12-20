extends Control
const Terrain := preload("res://world/terrain.gd")
const Island := preload("res://world/island.gd")
const INK := Color("221d35")
const GOLD := Color("ffc654")
# Reuse only the immutable survey between scene reloads. Map transforms,
# stop selection, routes and the player's guidance stay local to each HUD.
static var survey := {}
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
var guidance := preload("res://world/guidance.gd").new()
var searches := 0
var direct := false
var stops := {}
const WORLD_CENTER := Vector2(276,153)
const SCALE := 0.0147
const Course := preload("res://racing/courses.gd")
var exterior: ImageTexture
var road_lines: Array[PackedVector2Array] = []
var road_bounds: Array[Rect2] = []
var road_overview: Array[PackedVector2Array] = []
var town_roads := 0
var racing_lines: Array[PackedVector2Array] = []
const CENTER := Vector2(276,168)

func setup(parent: Node) -> void:
	game = parent
	stops = Terrain.towns.duplicate()
	stops.merge(game.traffic.Junctions.STOPS)
	stops.merge(Terrain.frontier.stations)
	stops["KEY LENTO"] = Vector2(-103,74)
	clip.clip_contents = true
	clip.mouse_filter = MOUSE_FILTER_IGNORE
	game.hud.add_child(clip)
	clip.add_child(self)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_IGNORE
	if survey.is_empty():
		_bake_survey()
		survey = {"exterior":exterior,"terrain":terrain,"chart":chart,"roads":road_lines,"bounds":road_bounds,
			"overview":road_overview,"town":town_roads,"circuits":racing_lines}
	else:
		exterior = survey.exterior
		terrain = survey.terrain
		chart = survey.chart
		road_lines = survey.roads
		road_bounds = survey.bounds
		road_overview = survey.overview
		town_roads = survey.town
		racing_lines = survey.circuits
	resize_map(false)

func _bake_survey() -> void:
	exterior = _texture(Terrain.frontier.atlas.duplicate())
	for path in Terrain.routes: _index_road(path,5)
	town_roads = road_lines.size()
	for path in Terrain.frontier.roads: _index_road(path,3)
	for i in Terrain.Heartland.HUB.size():
		var route := Course.new()
		route.practice(i)
		var line := PackedVector2Array()
		for k in range(0,route.points.size(),3): line.append(Terrain.Heartland.gate(i)+route.points[k])
		line.append(line[0])
		racing_lines.append(line)
	var img := Image.create(552,306,false,Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	var region_chart: Image = Terrain.chart.duplicate()
	for rect: Rect2 in game.island.solids:
		if Rect2(-272,-165,544,300).has_point(rect.get_center()): continue
		var start := Vector2i(((rect.position+Terrain.HALF)/Terrain.STEP).round())
		var span := Vector2i((rect.size/Terrain.STEP).round()).max(Vector2i.ONE)
		region_chart.fill_rect(Rect2i(start,span),Color("be7862"))
	chart = _texture(region_chart)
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
	terrain = _texture(img)

func _texture(image: Image) -> ImageTexture:
	if image.get_format()==Image.FORMAT_RGBA8: image.fix_alpha_edges()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

# The old chart stamped a square every four metres. Retain the survey points
# at street scale and cache a lighter, continuous line for the regional view.
func _index_road(path: PackedVector2Array,stride: int) -> void:
	var overview := PackedVector2Array()
	for i in range(0,path.size(),stride):
		overview.append(path[i])
	if overview[-1]!=path[-1]: overview.append(path[-1])
	road_overview.append(overview)
	var chunk := 48 if stride==5 else 24
	for i in range(0,path.size()-1,chunk):
		var line := path.slice(i,mini(path.size(),i+chunk+1))
		var box := Rect2(line[0],Vector2.ZERO)
		for p in line: box = box.expand(p)
		road_lines.append(line)
		road_bounds.append(box.grow(11.0))

# Draw actual roof footprints on the local chart. Only visit the blocks
# intersecting the current view, even on the 25 km regional map.
func _frontages(area: Rect2) -> void:
	var start := Vector2i((area.position/128).floor())
	var end := Vector2i((area.end/128).floor())
	for x in range(start.x,end.x+1):
		for y in range(start.y,end.y+1):
			for home: Array in Terrain.frontier.plots.get(Vector2i(x,y),[]):
				var center: Vector2 = home[0]
				if not area.has_point(center): continue
				var axis: Vector2 = home[1]
				var front := -axis.orthogonal()
				var flank := axis*7
				var wall := front*5.7
				if home[4]!=0:
					var access: Vector2 = center+axis*home[4]
					draw_line(access,access+front*15,Color("d4c2a3"),3.7)
				draw_colored_polygon(PackedVector2Array([center-flank-wall,center+flank-wall,center+flank+wall,center-flank+wall]),Color("b77766"))
				draw_line(center-flank-wall,center+flank-wall,Color("905855"),1.2)

func _highways(ratio: float) -> void:
	if atlas and zoom<6:
		for casing in [true,false]:
			var tone := Color("514e63") if casing else Color("f5e1b4")
			var width := (1.72 if casing else 0.79)/ratio
			for road in road_overview: draw_polyline(road,tone,width)
		return
	var visible_area := Rect2(pan-size/(ratio*2),size/ratio) if atlas else Rect2(game.pos-Vector2(70,70),Vector2(140,140))
	if ratio>=0.28: _frontages(visible_area.grow(14))
	var nearby := PackedInt32Array()
	for i in road_lines.size():
		if road_bounds[i].intersects(visible_area): nearby.append(i)
	for casing in [true,false]:
		var color := Color("514c61") if casing else Color("fae3b2")
		for i in nearby:
			var width := 12.8 if i<town_roads else 14.42
			if casing: width += 2.4
			draw_polyline(road_lines[i],color,maxf(width,(2.3 if casing else 1.05)/ratio),true)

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
	return CENTER+p if large else size/2+(p-game.pos).rotated(bearing())*0.85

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
		zoom = clampf(zoom*(1.5 if button==MOUSE_BUTTON_WHEEL_UP else 1.0/1.5),1,96)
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
	if Terrain.frontier.stations.has(name):
		p += Vector2(-3.3,14.4)
	elif name!="KEY LENTO" and not game.traffic.Junctions.STOPS.has(name):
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
	if not dest.is_finite(): return 0
	var changed := route_end!=dest or free!=direct
	if free and not changed and route_start==here: return here.distance_to(dest)
	if not changed and directions.size()>=2: guidance.locate(here)
	var moved := here.distance_to(route_start)
	var off_route := (guidance.gap>11 and moved>9) if directions.size()>=2 else moved>18
	if changed or off_route or free:
		route_end = dest
		route_start = here
		direct = free
		directions = PackedVector2Array()
		if free or (here.distance_to(dest)<25 and _land_link(here,dest)):
			directions.append(here)
			directions.append(dest)
		else:
			searches += 1
			directions = game.stream.regions.navigator.route(here,dest)
			if not directions.is_empty():
				if here.distance_squared_to(directions[0])>0.01 and _land_link(here,directions[0]): directions.insert(0,here)
				if directions[-1].distance_squared_to(dest)>0.01 and _land_link(directions[-1],dest): directions.append(dest)
		guidance.reset(directions)
		guidance.locate(here)
	if directions.size()<2: return here.distance_to(dest)
	return guidance.remaining+directions[-1].distance_to(dest)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("307c89"))
	if not large or atlas:
		if atlas: draw_set_transform(WORLD_CENTER-pan*SCALE*zoom,0,Vector2.ONE*SCALE*zoom)
		else: draw_set_transform(size/2-game.pos.rotated(bearing())*0.85,bearing(),Vector2.ONE*0.85)
		draw_texture_rect(exterior,Rect2(-Terrain.Heartland.HALF,Terrain.Heartland.HALF*2),false)
		draw_texture_rect(chart,Rect2(-Terrain.HALF-Vector2(2,2),Terrain.HALF*2),false)
		var ratio := SCALE*zoom if atlas else 0.85
		_highways(ratio)
		for i in racing_lines.size():
			if atlas or game.stream.venue_id==i:
				draw_polyline(racing_lines[i],Color("474363"),maxf(15,1.12/ratio))
				draw_polyline(racing_lines[i],Color("ff7095"),maxf(3.2,0.53/ratio))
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
	if game.hot.target.is_finite() and (atlas or not large):
		var marker := local(game.hot.target)
		if not large: marker = marker.clamp(Vector2(4,4),size-Vector2(4,4))
		draw_circle(marker,4,INK)
		draw_circle(marker,2,Color("64ffe3"))
	if game.life.gps.is_finite():
		var dest := local(game.life.gps)
		var here := local(game.pos)
		gps_distance()
		var line := PackedVector2Array()
		if directions.size()>=2:
			if directions[0]==route_start or guidance.cursor>0 or guidance.gap<2.0: line.append(here)
			if guidance.gap>1.5: line.append(local(guidance.closest))
		for i in range(guidance.cursor+1,directions.size()):
			var point := directions[i]
			var screen := local(point)
			if line.is_empty() or line[-1]!=screen: line.append(screen)
			if not large and point.distance_to(game.pos)>100: break
		if not large: dest = here+(dest-here).limit_length(34)
		if line.size()>=2:
			draw_polyline(line,INK,4,true)
			draw_polyline(line,Color("7bfbe1"),2,true)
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
		var labels: Array[Rect2] = [Rect2(player-Vector2(7,7),Vector2(14,14)),Rect2(5,280,54,23)]
		if game.home.tracking(game) or game.arcade.tour.pinned(game) or stops.find_key(game.life.gps)!=null:
			labels.append(Rect2(110,280,338,20))
		for hub: Vector2 in Terrain.Heartland.HUB:
			labels.append(Rect2(local(hub)-Vector2(5,5),Vector2(11,11)))
		for i in Terrain.Heartland.HUB.size():
			var pin := local(Terrain.Heartland.HUB[i])
			if not Rect2(Vector2.ZERO,size).has_point(pin): continue
			draw_rect(Rect2(pin-Vector2(4,4),Vector2(9,9)),INK)
			for offset in [Vector2(-3,-3),Vector2(0,0)]: draw_rect(Rect2(pin+offset,Vector2(3,3)),Color("ff8ea6"))
			_label(Course.NAMES[i],pin-Vector2(0,13),Color("ffb9c9"),labels)
		for row: Dictionary in game.regions.districts:
			var offset: Vector2 = [Vector2(0,10),Vector2(35,-14),Vector2(-32,-14),Vector2(-10,-14),Vector2(0,-14)][game.regions.districts.find(row)] if zoom<3 else Vector2(0,-14)
			_label(row.name,local(row.center)+offset,Color.WHITE,labels)
		if zoom>2: _label("PRISON",local(game.regions.PRISON.get_center()),Color.WHITE,labels)
		for name: String in Terrain.towns:
			var point := local(Terrain.towns[name])
			if not Rect2(Vector2.ZERO,size).has_point(point): continue
			draw_circle(point,2,INK)
			draw_circle(point,1,GOLD)
			if game.life.filter!=2 and zoom>2: _label(name,point-Vector2(0,11),Color("ffe7b8"),labels)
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
		if game.home.tracking(game):
			draw_rect(Rect2(111,281,336,18),INK)
			game.hud.font.text(self,Vector2(279,286),game.home.pin_title(),GOLD,1,true)
		elif game.arcade.tour.pinned(game):
			draw_rect(Rect2(111,281,336,18),INK)
			var event: String = game.arcade.tour.TITLES[game.arcade.tour.index]
			game.hud.font.text(self,Vector2(279,286),"JET RALLY   /   "+event,GOLD,1,true)
		elif stop!=null:
			draw_rect(Rect2(111,281,336,18),INK)
			game.hud.font.text(self,Vector2(279,286),str(stop)+"   /   "+game.Language.get_text(("UP  BUS" if game.pad.active else "F  BUS ON FOOT") if can_travel() else ("EXIT VEHICLE FOR BUS" if game.riding else "BUS UNAVAILABLE")),GOLD,1,true)
	if large and game.pad.active:
		var aim: Vector2 = game.pad.cursor.round()
		for arm: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			draw_line(aim+arm*2,aim+arm*8,INK,3)
			draw_line(aim+arm*2,aim+arm*7,Color.WHITE,1)

func _label(text: String,at: Vector2,tint: Color,labels: Array[Rect2]) -> void:
	var width := text.length()*6+6
	for offset in [0,16,-14,28,-28,40,-40]:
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
		draw_rect(Rect2(rect.position.round()-Vector2(0,1),rect.size),Color("201c369c"))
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

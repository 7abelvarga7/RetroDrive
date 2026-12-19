extends RefCounted
# Live timing on the permanent, streamed practice courses. The line and
# checkpoints belong to the same route as the mesh and the island minimap.
const Tour := preload("res://arcade/tour.gd")
const Board := preload("res://racing/board.gd")
const SECTORS := 8
var park := -1
var driver := -1
var car_id := 0
var active := false
var previous := Vector2.INF
var progress := 0.0
var elapsed := 0.0
var gates := 0
var best := 0.0
var splits := PackedFloat32Array()
var reference := PackedFloat32Array()
var delta := INF
var message := ""
var left := 0.0
var target := Vector2.INF

func clear() -> void:
	active = false
	park = -1
	previous = Vector2.INF
	target = Vector2.INF
	message = ""
	left = 0

func _key() -> String:
	return "driver_"+str(driver)+"_park_"+str(park)

func _load(g: Node) -> void:
	var cfg: ConfigFile = g.race.config
	var row: Variant = cfg.get_value("practice",_key(),PackedFloat32Array())
	reference.clear()
	best = 0
	if not row is PackedFloat32Array or row.size()!=SECTORS: return
	var last := 0.0
	for n: float in row:
		if not is_finite(n) or n<=last: return
		last = n
	reference = row.duplicate()
	best = last

func tick(g: Node,dt: float) -> void:
	var at: int = g.stream.venue_id
	var arena: Node3D = g.island.motorpark
	if at<0 or not arena or not g.riding or g.riding.flying or g.riding.category=="boat" or g.stream.aboard:
		if park>=0: clear()
		if arena and arena.marker: arena.marker.hide()
		return
	if park!=at or driver!=g.arcade.tour.slot or g.riding.get_instance_id()!=car_id:
		clear()
		g.arcade.tour.sync_driver(g)
		park = at
		driver = g.arcade.tour.slot
		car_id = g.riding.get_instance_id()
		_load(g)
	var origin := Tour.Land.gate(at)
	var route: Tour.Route = arena.route
	step(g,route,g.pos-origin,dt)
	var station := (gates+1)*route.total/SECTORS if active and gates<SECTORS-1 else 0.0
	var point := route.at(station)
	target = origin+point
	if arena.marker:
		arena.marker.visible = active or g.pos.distance_to(target)<90
		arena.marker.position = Vector3(point.x,0,point.y)
		arena.marker.rotation.y = -route.dir(station).angle()

func step(g: Node,route: Tour.Route,p: Vector2,dt: float) -> void:
	left = maxf(0,left-dt)
	var old := previous
	previous = p
	var moved := p.distance_to(old)
	if not old.is_finite() or moved>maxf(4.0,dt*105):
		active = false
		return
	if not active:
		if p.length_squared()>110: return
		var forward := route.dir(0)
		var d := p.dot(forward)
		if d<0 or old.dot(forward)>=0 or absf(p.dot(route.side(0)))>route.width: return
		_begin(d,dt*d/maxf(0.001,(p-old).dot(forward)))
		g.audio.play("ui",-17)
		return
	var s := route.project(p,progress)
	if s< -6 or p.distance_to(route.at(s))>route.width+1 or absf(s-progress)>moved*2.5+0.3:
		active = false
		message = Board.words("OFF COURSE   /   CROSS START TO RESET","PÁLYÁN KÍVÜL   /   MENJ A RAJTHOZ")
		left = 3.0
		return
	elapsed += dt
	var line := (gates+1)*route.total/SECTORS
	if s>=line:
		var carry := dt*(s-line)/maxf(0.0001,s-progress)
		var split := elapsed-carry
		splits.append(split)
		if reference.size()==SECTORS: delta = split-reference[gates]
		gates += 1
		g.audio.play("ui",-18 if gates==SECTORS else -24)
		if gates==SECTORS:
			message = Board.words("LAP","KÖR")+"   "+Board.clock(split)
			if not best or split<best:
				best = split
				reference = splits.duplicate()
				g.race.config.set_value("practice",_key(),reference.duplicate())
				g.race._persist(g)
				message = Board.words("NEW BEST","ÚJ REKORD")+"   "+Board.clock(split)
			left = 4.0
			_begin(s-line,carry)
			return
	progress = s

func _begin(s: float,time: float) -> void:
	active = true
	progress = s
	elapsed = time
	gates = 0
	delta = INF
	splits.clear()

func draw(h: Control) -> void:
	if park<0 or not target.is_finite(): return
	var text := message
	var ink := Color("ffbf58")
	if left<=0:
		if active:
			ink = Color("6cf4db")
			text = Board.words("HOT LAP","GYORSKÖR")+"   %d/%d   "%[gates+1,SECTORS]+Board.clock(elapsed)
			if is_finite(delta):
				text += "   %+.2f"%delta
				if delta>0: ink = Color("ff85ac")
			elif best: text += "   PB "+Board.clock(best)
		elif h.game.pos.distance_to(target)<72:
			text = Board.words("CROSS THE LINE FOR A TIMED LAP","HAJTS ÁT A RAJTON A MÉRT KÖRHÖZ")
			if best: text += "   PB "+Board.clock(best)
		else: return
	h.panel(Rect2(10,206,12+6*text.length(),16),h.INK)
	h.font.text(h,Vector2(16,211),text,ink)

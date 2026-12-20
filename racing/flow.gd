extends RefCounted
# Optional skills at the eight sectors of each streamed course.
# Local coordinates keep ball sweeps stable 10 km away from town.
const Kit := preload("res://arcade/workshop.gd")
const Orb := Kit.Orb
const Tour := preload("res://arcade/tour.gd")
const Laps := preload("res://racing/road_laps.gd")
enum {LINE,AIR,SHOT,SLIDE}
const TINT := [Kit.MINT,Kit.BLUE,Kit.ROSE,Kit.GOLD]
const LABEL := [["THREAD","KAPU"],["JUMP","UGRÁS"],["SHOOT","LÖVÉS"],["SLIDE","CSÚSZÁS"]]
const PATTERNS := ["20130120","13021230","32102310","20113210","12230130",
	"31021320","21301230","13212310","10322130","23012130"]
var park := -1
var sector := -1
var kind := LINE
var stage: Node3D
var hoop: MeshInstance3D
var ball_view: MeshInstance3D
var guide := preload("res://arcade/shot_guide.gd").new()
var ball: Orb
var selected := Orb.PULSE
var origin := Vector2.ZERO
var goal := Vector3.ZERO
var normal := Vector3.ZERO
var feed := Vector3.ZERO
var line := 0.0
var hit := false
var points := 0
var chain := 0
var best := 0
var banner := ""
var age := 0.0
var driver := -1
var drift_age := 0.0

func clear() -> void:
	if is_instance_valid(stage):
		stage.hide()
		for item: MeshInstance3D in [hoop,ball_view]:
			var held: Mesh = item.mesh
			if held: item.mesh = null
		stage.queue_free()
	stage = null
	hoop = null
	ball_view = null
	ball = null
	guide.path.clear()
	age = 0
	sector = -1
	park = -1
	chain = 0
	points = 0
	drift_age = 0

func _key() -> String:
	return "p%d-site%d"%[driver,park]

func _build(g: Node,lap: Laps) -> void:
	park = lap.park
	driver = lap.driver
	origin = Tour.Land.gate(park)
	best = g.race.storage.number(g.race.config,"flow",_key(),0,0,100000)
	stage = Node3D.new()
	g.island.motorpark.add_child(stage)
	hoop = MeshInstance3D.new()
	ball_view = MeshInstance3D.new()
	stage.add_child(hoop)
	stage.add_child(ball_view)

func _place(g: Node,route: Tour.Route,idx: int) -> void:
	sector = idx
	kind = int(PATTERNS[park][sector])
	line = route.total*(idx+1)/Laps.SECTORS
	var dir := route.dir(line)
	normal = Vector3(dir.x,0,dir.y)
	var lane := 0.0
	if kind==LINE and idx!=7: lane = 2.6 if (idx+park)%2 else -2.6
	var p := route.at(line)+route.side(line)*lane
	goal = Vector3(p.x,[1.55,4.35,4.05,1.9][kind],p.y)
	var color: Color = TINT[kind]
	var shape := Kit.Geo.new()
	var radius: float = [2.95,2.35,4.25,4.0][kind]
	Kit.ring(shape,goal,normal.cross(Vector3.UP),Vector3.UP,radius,0.22,Kit.lit(color),40)
	Kit.ring(shape,goal,normal.cross(Vector3.UP),Vector3.UP,radius+0.38,0.095,Kit.lit(Kit.ICE),40,true)
	for j in 4:
		var s := line-8-j*4
		var point := route.at(s)
		var heading := route.dir(s)
		var f := Vector3(heading.x,0,heading.y)
		var top := Vector3(point.x,0.148,point.y)+f*1.35
		for side in [-1,1]:
			shape.beam(top,top-f*1.8+Vector3.UP.cross(f)*side*1.65,0.15,Kit.lit(color))
	hoop.mesh = shape.build(g.street_material)
	hoop.show()
	hit = false
	ball = null
	ball_view.hide()
	if kind==SHOT:
		var spot := route.at(line-10)
		feed = Vector3(spot.x,0,spot.y)
		serve(g)

func serve(g: Node) -> void:
	if not is_instance_valid(stage) or kind!=SHOT or hit: return
	ball = Orb.new(selected,feed)
	ball_view.mesh = Kit.ball(g.street_material,ball.kind)
	ball_view.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*ball.radius),ball.p)
	ball_view.show()
	guide.path.clear()

func _score(g: Node,c: Orb.Car) -> void:
	if hit: return
	hit = true
	chain += 1
	var add: int = [100,220,350,180][kind]*mini(4,chain)
	points += add
	c.fuel = minf(100,c.fuel+16+chain*3)
	age = 1.65
	banner = "+%d    X%d"%[add,mini(4,chain)]
	g.audio.play("ring",-14,1.0+chain*0.06)
	hoop.hide()
	ball_view.hide()
	ball = null

func shot(g: Node,c: Orb.Car,dt: float,base: Vector2) -> void:
	if not ball or not is_instance_valid(stage): return
	var shift := Vector3(base.x-origin.x,0,base.y-origin.y)
	c.p += shift
	c.prev += shift
	ball.step(dt,750,750,52,c)
	c.p -= shift
	c.prev -= shift
	var d := normal.dot(ball.prev-goal)
	var e := normal.dot(ball.p-goal)
	if ball.last==0 and d<0 and e>=0 and ball.prev.lerp(ball.p,-d/(e-d)).distance_to(goal)<4.25:
		_score(g,c)
		return
	if ball.p.distance_to(feed)>43 or (ball.last==0 and ball.v.length()<0.6): ball.reset(feed)
	ball_view.transform = Transform3D(ball.frame.scaled(Vector3.ONE*ball.radius),ball.p)

func tick(g: Node,c: Orb.Car,dt: float) -> void:
	var lap: Laps = g.hot
	age = maxf(0,age-dt)
	if not lap.active or (park>=0 and (park!=lap.park or driver!=lap.driver or not is_instance_valid(stage))):
		if park>=0: clear()
		return
	if not stage: _build(g,lap)
	if g.island.motorpark.marker: g.island.motorpark.marker.hide()
	var at: Vector2 = g.pos-origin
	var now := Vector3(at.x,c.p.y,at.y)
	if c.sliding and absf(c.v.dot(c.frame.x))>2: drift_age = 0.32
	else: drift_age = maxf(0,drift_age-dt)
	var route: Tour.Route = g.island.motorpark.route
	if sector>=0 and not hit:
		var d := absf((now-goal).dot(normal))
		var across := absf((now-goal).dot(normal.cross(Vector3.UP)))
		if d<1.6 and (absf(lap.progress-line)<4 or (sector==7 and lap.gates==0)) and normal.dot(c.v)>0:
			if kind==AIR and not c.grounded and now.y>1.92 and now.distance_to(goal)<2.7: _score(g,c)
			elif kind==SLIDE and drift_age>0 and across<4.2 and c.grounded: _score(g,c)
			elif kind==LINE and across<3.0 and now.y<4: _score(g,c)
	if sector!=lap.gates:
		if not hit: chain = 0
		if sector==7 and lap.gates==0:
			var award := points>best
			if award:
				best = points
				g.race.config.set_value("flow",_key(),best)
				g.race._persist(g)
			banner = ("PB   " if award else "")+str(points)+" PTS"
			age = 3.0
			points = 0
			chain = 0
		_place(g,route,lap.gates)

func draw(h: Control,hu: int) -> void:
	if sector<0: return
	if ball and is_instance_valid(stage): guide.draw(h,h.game.camera,stage.global_position)
	var msg := banner if age>0 else str(LABEL[kind][hu])+"  %d M"%maxi(0,roundi(line-h.game.hot.progress))
	if hit and age<=0: msg = "OK"
	h.panel(Rect2(10,33,210,19),h.INK)
	h.font.text(h,Vector2(17,39),msg,TINT[kind])
	h.font.text(h,Vector2(137,39),"%05d PTS"%points,h.CREAM)

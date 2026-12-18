extends RefCounted
const Route := preload("res://racing/courses.gd")
const Car := preload("res://simulation/car.gd")
const Book := Route.Book
const DT := 1.0/60
const Impact := preload("res://racing/contact_fx.gd")

func at_venue(t: SceneTree,r: RefCounted) -> void:
	var road: Route = r.route
	var data := road.conditions
	var valid := true
	var wide := false
	var marks := false
	var windy := false
	for i in road.points.size():
		var cut := data.apron[i]
		var patch := data.patches[i]
		if cut.distance_to(data.apron[i-1])>road.step*0.201: valid = false
		if cut.length()>1: wide = true
		if patch.z>0.5: marks = true
		if data.wind[i].length()>1: windy = true
		if road.tunnels[i] and (cut.length()>0.01 or data.wind[i].length()>0.01 or patch.z>0.01): valid = false
		if absf(patch.x)+patch.y>road.width-1.6: valid = false
	t.check(valid and wide and marks and windy,"sheltered bores and continuous runoff "+str(road.index))
	t.check(not data.CREST.has(road.index) or data.jumps.size()>0,"landing zones "+str(road.index))
	t.check(r.feedback and r.feedback.starts.size()>=3,"movable kerb markers "+str(road.index))

func _place(c: Car,r: Route,s: float,x: float,speed: float) -> void:
	var f := r.dir(s)
	c.pos = r.at(s)+r.side(s)*x
	c.heading = atan2(f.x,f.y)
	c.velocity = f*speed
	c.lock_angle = 0
	c.steering_input = 0
	c.slide_weight = 0
	c.circuit = true
	c.pilot = "player"
	c.dynamics = Car.Dynamics.new()
	c.dynamics.setup(c,r)
	c.dynamics.seat(c,s,x,0)

func verify(t: SceneTree,g: Node) -> void:
	var c := Car.new()
	c.setup(g.fleet,"formula",Vector2.ZERO,PI/2,1)
	var road := Route.new()
	road.venue(20)
	_place(c,road,0,0,45)
	var other := Car.new()
	other.heading = PI/2
	other.pos = Vector2(16,0)
	var field: Array[Dictionary] = [{"car":other,"speed":45.0,"s":16.0,"finish":0.0}]
	for frame in 50: c.dynamics.wake(c,field,0,DT)
	var tow := c.dynamics.draft
	c.drive(DT,0,0,false)
	var drafting := c.velocity.x
	_place(c,road,0,0,45)
	other.pos = Vector2(16,5.1)
	for frame in 50: c.dynamics.wake(c,field,0,DT)
	c.drive(DT,0,0,false)
	t.check(tow>0.73 and c.dynamics.draft==0 and drafting>c.velocity.x,"slipstream requires alignment")
	other.free()
	_place(c,road,0,0,45)
	c.dynamics.wind = Vector2(0,11)
	c.drive(DT,0,0,false)
	t.check(c.velocity.y>0.001,"lateral gust")
	# Take a stationary rear-drive car out of deep gravel, under its own power.
	var escape := road.conditions.apron.find(Vector2(6,0))
	if escape<0: escape = road.conditions.apron.find(Vector2(0,6))
	t.check(escape>=0,"Sapphire escape area")
	var side := -1 if road.conditions.apron[escape].x>0 else 1
	var x := side*(road.width+3)
	var s := road.step*escape
	_place(c,road,s,x,0)
	t.check(c.dynamics.off_track>0.99 and c.dynamics.clearance(c,s,x,road.side(s))>absf(x),"runoff is drivable before rail")
	for frame in 105:
		c.drive(DT,1,0,false)
		c.tick(DT)
		s = road.project(c.pos,s)
		c.dynamics.seat(c,s,road.side(s).dot(c.pos-road.at(s)),DT)
	t.check(c.velocity.length()>1.1,"can launch out of loose gravel")
	road.venue(27)
	# Isolate one side of the front axle in standing water.
	road.surfaces.fill(Book.WET)
	road.conditions.patches.fill(Vector3(c.dynamics.half_track,0.64,1))
	_place(c,road,0,0,10)
	var crawl := c.dynamics.traction.x
	_place(c,road,0,0,47)
	t.check(c.dynamics.traction.x<crawl*0.65 and is_equal_approx(c.dynamics.traction.y,crawl),"speed and wheel dependent water grip")
	c.drive(DT,-1,0,false)
	t.check(absf(c.dynamics.yaw_rate)>0.001,"uneven braking yaws the chassis")
	var sound := preload("res://art/road_noise.gd").new()
	t.root.add_child(sound)
	sound.update(c,0.1)
	sound.silence()
	t.check(sound.voices.size()==3 and not sound.voices[0].playing,"bounded surface mix and mute")
	sound.free()
	var effects := Impact.new()
	t.root.add_child(effects)
	effects.build(road,g.street_material)
	effects._spray(c)
	effects._fall(DT)
	t.check(effects.live>0 and effects.live<=effects.CAP,"spray follows rear tyres")
	var cone := effects.starts[0]
	s = effects.stations[0]
	_place(c,road,s,road.side(s).dot(Vector2(cone.x,cone.z)-road.at(s)),19)
	t.check(effects._hit(c,s),"strike roadside cone")
	for i in 130: effects._tumble(DT)
	t.check(not effects.struck.is_empty() and effects.struck[0].is_empty(),"cone settles")
	effects.clear()
	t.check(effects.live==0 and effects.struck.is_empty(),"clean retry")
	effects.free()
	c.mesh = null
	c.free()
	_jump(t,g)

func _jump(t: SceneTree,g: Node) -> void:
	var road := Route.new()
	road.venue(26)
	var c := Car.new()
	c.setup(g.fleet,"buggy",Vector2.ZERO,PI/2,1)
	var start := road.conditions.jumps[0]*road.step-32
	var durations := PackedFloat32Array()
	for speed: float in [9,40]:
		_place(c,road,start,0,speed)
		var flight := 0.0
		var peak := 0.0
		var valid := true
		# Paired rollers include a second crest 42 m after the first.
		for i in ceili(152.0/speed/DT):
			var s := start+speed*i*DT
			c.velocity = road.dir(s)*speed
			c.dynamics.seat(c,s,0,DT)
			flight = maxf(flight,c.dynamics.airborne)
			peak = maxf(peak,c.dynamics.landing)
			if not c.dynamics.suspension.is_finite() or c.dynamics.ride<road.road(s,0)-0.25: valid = false
		t.check(valid and c.dynamics.contact and (speed<15 or peak>0.5),"crest compression and landing "+str(speed))
		durations.append(flight)
	print("Twin Caldera crest flight, 9 and 40 m/s ",durations)
	t.check(durations[0]<0.04 and durations[1]>0.11,"speed governs launch")
	c.mesh = null
	c.free()

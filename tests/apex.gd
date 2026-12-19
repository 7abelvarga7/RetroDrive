extends RefCounted
const Match := preload("res://arcade/round.gd")
const School := Match.School
const Ghost := preload("res://racing/ghost.gd")
const Guidance := preload("res://world/guidance.gd")

func verify(t: SceneTree,g: Node) -> void:
	_navigation(t,g)
	_opponent(t)
	await _school(t,g)
	await _solo(t,g)

func _navigation(t: SceneTree,g: Node) -> void:
	var nav := Guidance.new()
	nav.reset(PackedVector2Array([Vector2.ZERO,Vector2(0,-55),Vector2(48,-55),Vector2(48,-112)]))
	nav.locate(Vector2(0,-35))
	t.check(nav.next==1 and nav.turn>0 and nav.metres==20 and nav.remaining==125,"right turn distance")
	t.check(nav.wrong_way(Vector2(0,12)) and not nav.wrong_way(Vector2(0,0.5)),"wrong way ignores creeping")
	nav.locate(Vector2(10,-55))
	t.check(nav.next==2 and nav.turn<0 and nav.metres==38,"left turn after junction")
	nav.locate(Vector2(48,-110))
	t.check(nav.next==-1 and nav.remaining==2,"navigation arrival")
	var map: Control = g.hud.map
	var old: Vector2 = g.pos
	var dest: Vector2 = g.life.gps
	g.pos = Vector2(50,-512)
	g.life.gps = g.Terrain.towns["SALT CREEK"]
	var before: float = map.gps_distance()
	var count: int = map.searches
	var way: PackedVector2Array = map.directions
	for i in range(1,mini(20,way.size())):
		g.pos = way[i]
		map.gps_distance()
	t.check(before-map.gps_distance()>20 and count==map.searches,"follow cached route without a new graph search")
	g.pos = Vector2(-704,128)
	map.gps_distance()
	t.check(map.searches==count+1,"reroute after diversion")
	g.pos = old
	g.life.gps = dest

func _opponent(t: SceneTree) -> void:
	for level in [9,13,16,18,20]:
		var solo := Match.new(Match.DUEL,level,0)
		for j in 120*45:
			solo.step()
			if solo.against>0: break
		t.check(solo.against>0,"unopposed goal at level "+str(level))
	var r := Match.new(Match.DUEL,25,0)
	var b := r.ball()
	b.reset(Vector3(r.width-12,9,0),Vector3(26,3,-12))
	var prediction := r.pilot.intercept(b,0.8,r.width,r.depth)
	t.check(is_equal_approx(b.p.x,r.width-12) and b.v.x==26,"prediction does not alter match")
	for i in 96: b.step(Match.STEP,r.width,r.depth,r.roof)
	t.check(b.p.distance_to(prediction)<1 and b.v.x<0,"rival anticipates rebound")
	r.bot.spawn(Vector3(0,0,15-r.depth),PI)
	b.reset(Vector3(0,5,23-r.depth),Vector3(0,2,-23))
	r.pilot.duel(r.bot,b,Match.STEP,0,r.width,r.depth)
	t.check(r.bot.buffer>0,"keeper reads incoming lob")

# Execute the actual simulation without moving any actors or granting points.
func _solve(r: Match) -> void:
	var c := r.player
	var id := r.school.id
	while r.countdown>0: r.step()
	for i in 1800:
		c.gas = 1
		c.boost = id!=School.SLALOM
		if id==School.AIR:
			if i in [51,84]: c.jump_tap()
			c.jump = i>=51 and i!=83
		if id==School.SLALOM:
			var v := r.target()-c.p
			var angle := c.face().signed_angle_to(v.slide(Vector3.UP),Vector3.UP)
			c.gas = clampf((14-c.v.length())*0.4,-1,1)
			c.stick.x = clampf(-angle*3.1,-1,1)
			c.slide = r.score==1 and r.school.drift<0.17
		r.step()
		if r.finished: return

func _school(t: SceneTree,g: Node) -> void:
	var a: RefCounted = g.arcade
	g.Language.selected = 0
	t.key(KEY_F10)
	var old: int = a.choice
	t.tap(JOY_BUTTON_LEFT_STICK)
	t.check(a.lesson==1 and a.pad_hints,"controller school tab")
	for id in range(1,School.TITLE.size()):
		if id>1: t.key(KEY_DOWN)
		g.Language.selected = id%2
		await t.render(School.TITLE[id][id%2])
		t.key(KEY_ENTER)
		t.check(not a.pad_hints and a.run.school.id==id,"keyboard start drill")
		g._physics_process(1.0/60)
		await t.render(School.TIP[id][id%2])
		t.key(KEY_BACKSPACE)
		t.check(a.run.school.id==id and a.run.time==0,"drill retry")
		t.key(KEY_F6)
		t.check(not a.training.recording,"tape commands isolated")
		for body in 3:
			var r := Match.new(0,1,body,0,true)
			r.school = School.new(id,r)
			_solve(r)
			t.check(r.won and r.medal>0 and r.time<School.LIMIT[id],"drive school %d car %d"%[id,body])
		_solve(a.run)
		a.tick(g,1.0/60)
		t.check(a.state==a.RESULT and a.best>0 and a.badge>0,"school result saved")
		var best: int = a.best
		a._record(g,best+100,1)
		t.check(a.best==best,"slower drill cannot replace best")
		a.tick(g,0.88)
		await t.render(School.TITLE[id][id%2])
		t.key(KEY_ESCAPE)
		var idle := Match.new(0,1,0,0,true)
		idle.school = School.new(id,idle)
		for j in 2000:
			idle.step()
			if idle.finished: break
		t.check(idle.finished and not idle.won,"no idle drill medals")
	t.key(KEY_ESCAPE)
	t.check(a.lesson==0 and a.choice==old and a.state==a.HUB,"return to previous event")
	t.key(KEY_ESCAPE)
	g.Language.selected = 0

func _solo(t: SceneTree,g: Node) -> void:
	var r: RefCounted = g.race
	r.open(g)
	r.amount = 0
	r.laps = 1
	await t.render("GRAND PRIX")
	t.key(KEY_G)
	t.check(not r.ghost.enabled,"toggle ghost")
	t.tap(JOY_BUTTON_RIGHT_SHOULDER)
	t.check(r.ghost.enabled,"toggle ghost by controller")
	r.start(g)
	var ghost: Ghost = r.ghost
	t.check(g.cars.size()==1 and ghost.shadow!=null and ghost.shadow.get_child_count()==0,"no active ghost collision")
	g._connection_changed(6,false)
	t.check(r.state==r.PAUSE and r.paused_at==r.GRID,"disconnect pauses grid")
	t.key(KEY_ENTER)
	r.state = r.RUN
	var row: Dictionary = r.racers[0]
	var car: Node = row.car
	var start: Vector2 = car.pos
	car.velocity = car.forward()*19.0
	t.check(r.route.corners.size()>3 and r.route.next_bend(-4).x>0,"precomputed race corners")
	for j in 380:
		car.pos += car.forward()*0.55
		r.tracks.track(car,0.025,true)
	t.check(r.tracks.multimesh.visible_instance_count==r.tracks.CAP,"bounded tyre tracks")
	r.tracks.track(null,6.1,false)
	t.check(not r.tracks.visible,"old marks retire")
	car.pos = start
	g.view._select(g,1)
	car.brakes = true
	g.weather.lamps(g,0)
	var bulbs: int = g.weather.used
	g.view._select(g,3)
	g.weather.lamps(g,0)
	t.check(bulbs==0 and g.weather.used>0,"visible brake lights in chase only")
	g.audio.update_vehicle(g,0.5,1.0)
	t.check(g.audio.road.gear>1,"race engine uses gearing")
	car.drive(0.05,0.2,0,false)
	t.check(car.velocity.length()>19 and not car.brakes,"light throttle at speed")
	car.velocity = car.forward()*0.03
	car.drive(0.05,-1,0,false)
	t.check(car.velocity.is_zero_approx(),"stop before reversing")
	car.drive(0.05,-1,0,false)
	t.check(car.velocity.dot(car.forward())<0,"hold to reverse")
	# Sample a complete lap, including the grid offset, and persist the trace
	# to an isolated test path. Never write the user's actual records.
	var total: float = r.route.total
	for i in range(1,601):
		var before: float = row.s
		r.timer = i*0.1
		row.s = lerpf(-4,total,i/600.0)
		r._pose(row)
		ghost.tick(r,before,0.1)
	ghost.finish(r,true)
	t.check(ghost.sector==3 and ghost.fresh and ghost.best==60,"three splits and a saved solo finish")
	var path := "user://test-apex-%d.dat"%OS.get_process_id()
	t.check(ghost.save_run(path),"write best")
	var read := Ghost.new()
	read.key = ghost.key
	t.check(read.load_run(path,total) and read.reference==ghost.reference,"load best")
	read.key += "-other"
	t.check(not read.load_run(path,total),"build separation")
	var bad := FileAccess.open(path,FileAccess.WRITE)
	bad.store_32(Ghost.FORMAT)
	bad.store_32(4294967295)
	bad.store_64(0)
	bad.close()
	t.check(not read.load_run(path,total),"bad ghost rejected")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	r._grid(g)
	r.state = r.RUN
	r.timer = 2
	ghost.tick(r,row.s,0.1)
	t.check(ghost.visible and ghost.shadow.visible and ghost.delta>1.99,"replayed opponent and positive gap")
	await t.render("GHOST  +2.00 S")
	ghost._play(2.2,total*0.2,car)
	t.check(ghost.delta<0,"leading gap")
	r.recover()
	ghost.finish(r,true)
	t.check(not ghost.valid and ghost.best==60,"recover cannot overwrite clean best")
	r.leave(g)
	t.key(KEY_ESCAPE)
	t.check(not r.active and not is_instance_valid(ghost.shadow),"clean ghost teardown")

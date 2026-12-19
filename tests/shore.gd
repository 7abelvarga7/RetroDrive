extends RefCounted
const Car := preload("res://arcade/chassis.gd")
const Shore := Car.Shore
const Catalog := Shore.Catalog
const Art := preload("res://arcade/shore_art.gd")
const DT := Car.Profile.STEP

func check_fleet(t: SceneTree,g: Node) -> void:
	var cfg := ConfigFile.new()
	var garage: RefCounted = g.arcade.garage
	var seen := {}
	for i in Catalog.CARS.size():
		garage.select(cfg,i)
		var build: Shore = garage.live
		var m := Art.model(g.fleet,g.fleet.material,build,Color.WHITE)
		var bounds := m.get_aabb()
		t.check(m.get_surface_count()==1 and m.has_meta("axles"),"batched wheel geometry "+str(i))
		var hull: Vector3 = Car.HALF[Catalog.hull(i)]
		t.check(absf(bounds.position.y)<0.12 and bounds.size.z<2*hull.z+0.55 and bounds.size.x<2*hull.x+0.42,"grounded model %d %s"%[i,bounds])
		seen[build.spec[0]] = true
		var c := Car.new(Catalog.hull(i))
		c.install(build.values)
		c.spawn(Vector3.ZERO)
		c.gas = 1.0
		for j in 100: c.step(DT,50,100,30)
		t.check(c.p.is_finite() and c.v.z< -8 and c.grounded,"usable gearing "+str(i))
	t.check(seen.size()==30,"unique shore ids")
	var fingerprints := {}
	for i in Catalog.RIDERS.size():
		var values := Shore.INITIAL.duplicate()
		values[0] = 9
		values[Shore.PET] = i
		var m := Art.model(g.fleet,g.fleet.material,Shore.new(values),Color.WHITE)
		fingerprints[hash(m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])] = true
	t.check(fingerprints.size()==12,"twelve distinct rider silhouettes")
	cfg.set_value("shore","current",9)
	cfg.set_value("shore","cat_kart",[9,999])
	garage.load_from(cfg)
	t.check(garage.model==9 and Shore.valid(garage.live.values),"reject incomplete setup")
	garage.load_from(g.arcade.config,true)

func _physics(t: SceneTree) -> void:
	var c := Car.new(1)
	c.install(Shore.INITIAL)
	c.spawn(Vector3.ZERO)
	c.stick.x = 0.5
	c.gas = 1
	for i in 45: c.step(DT,60,90,30)
	t.check(c.steer>0.33 and c.steer<0.44 and c.face().x>0,"centre precision")
	c.slide = true
	for i in 9: c.step(DT,60,90,30)
	t.check(c.drift>0.45 and c.drift<0.65,"progressive handbrake")
	c.slide = false
	c.spawn(Vector3.ZERO)
	c.boost = true
	for i in 60: c.step(DT,60,90,30)
	t.check(c.v.length()>32 and absf(c.fuel-83.5)<0.01,"boost force and drain")
	c.boost = false
	c.stick = Vector2.ZERO
	c.gas = 0
	c.jump_tap()
	c.jump = true
	c.step(DT,60,90,30)
	t.check(c.v.y>6 and c.hold>0,"first jump and hold")
	c.jump = false
	for i in 20: c.step(DT,60,90,30)
	c.jump_tap()
	c.step(DT,60,90,30)
	t.check(c.dodge==0 and c.v.y>6,"second lift")
	for i in 300:
		if c.v.y<=0 and c.p.y<=c.half.y+0.36: break
		c.step(DT,60,90,30)
	c.jump_tap()
	for i in 13: c.step(DT,60,90,30)
	t.check(not c.grounded and c.v.y>4 and c.dodge>0,"buffer tap before landing")
	c.spawn(Vector3.ZERO)
	c.grounded = false
	c.grace = 0.06
	c.dodge = 1.0
	c.jump_tap()
	c.step(DT,60,90,30)
	t.check(c.v.y>6 and c.dodge>0,"coyote does not spend second jump")
	c.stick = Vector2.RIGHT
	c.slide = true
	for i in 10: c.step(DT,60,90,30)
	t.check(c.spin.z>0.4 and absf(c.spin.y)<0.01,"air roll replaces yaw")
	c.spawn(Vector3.ZERO)
	c.stick = Vector2.ZERO
	c.slide = false
	c.gas = -1
	for i in 45: c.step(DT,60,90,30)
	t.check(c.v.z>4,"brake and reverse")
	var sound: Node = t.g.audio
	c.v = c.face()*23
	c.boost = true
	c.boosting = true
	sound.arena_motor(c,0.2)
	t.check(sound.arena_gear>0 and sound.boost_mix==1,"continuous booster and engine layers")
	sound.motor(false,0)
	t.check(sound.arena_gear==0 and sound.boost_mix==0,"silence on exit")

func garage_ui(t: SceneTree,g: Node) -> void:
	var a: RefCounted = g.arcade
	check_fleet(t,g)
	_physics(t)
	t.tap(JOY_BUTTON_RIGHT_STICK)
	t.check(a.state==a.GARAGE and a.garage.view.own_world_3d,"R3 garage")
	await t.render("SHORE DRIVE")
	for i in 8: t.tap(JOY_BUTTON_RIGHT_SHOULDER)
	t.check(a.garage.model==8 and a.body==0,"Volt Cat selected")
	g.Language.selected = 1
	t.tap(JOY_BUTTON_DPAD_DOWN)
	t.tap(JOY_BUTTON_DPAD_RIGHT)
	t.check(a.garage.live.values[Shore.DRIVE]==1,"opt in to Shore tuning")
	for i in 5: t.tap(JOY_BUTTON_DPAD_DOWN)
	t.tap(JOY_BUTTON_DPAD_RIGHT)
	t.check(a.garage.live.values[Shore.PET]==1,"rider edit")
	await t.render("BUNDA")
	t.tap(JOY_BUTTON_DPAD_DOWN)
	t.tap(JOY_BUTTON_DPAD_DOWN)
	var original: String = a._key()
	t.tap(JOY_BUTTON_DPAD_RIGHT)
	t.check(original!=a._key(),"power changes leaderboard")
	t.tap(JOY_BUTTON_RIGHT_SHOULDER)
	t.tap(JOY_BUTTON_LEFT_SHOULDER)
	t.check(a.garage.live.values[Shore.POWER]==1 and a.garage.live.values[Shore.PET]==1,"per-car memory")
	for i in 8: t.tap(JOY_BUTTON_LEFT_SHOULDER)
	t.tap(JOY_BUTTON_B)
	g.Language.selected = 0
	t.check(a.state==a.HUB and not a.garage.view and a.garage.model==0,"dispose preview")

func roads(t: SceneTree,g: Node) -> void:
	var a: RefCounted = g.arcade
	var race: RefCounted = g.race
	t.key(KEY_F6)
	race.selection = 1
	race.model = 0
	t.key(KEY_LEFT)
	t.check(race.shore_selected(),"shared Grand Prix slot")
	var previous: int = race.shore_build.values[0]
	t.key(KEY_F8)
	t.key(KEY_E)
	t.key(KEY_ENTER)
	t.check(race.state==race.HUB and not a.active and race.shore_build.values[0]==(previous+1)%30,"race workshop return")
	race.start(g)
	t.check(g.riding.shore_setup==race.shore_build and g.riding.mesh.has_meta("axles"),"race equipment")
	race.leave(g)
	t.key(KEY_ESCAPE)
	t.key(KEY_F10)
	t.key(KEY_F8)
	t.key(KEY_DOWN)
	t.key(KEY_DOWN)
	t.key(KEY_RIGHT)
	t.check(a.garage.live.values[Shore.CAMERA]==1,"choose Shore chase for road test")
	t.key(KEY_F4)
	t.check(not a.active and g.riding and g.riding.shore_setup!=null,"Mode 2 test drive")
	if not g.riding: return
	var ride: Node = g.riding
	g.view._select(g,2)
	ride.velocity = ride.forward()*40
	for i in 60: g.view.follow(g,1.0/60)
	t.check(g.camera.transform.is_finite() and g.camera.fov>70,"speed framing on street")
	ride.velocity = Vector2.ZERO
	g.leave()
	g._board(ride)
	t.check(g.riding==ride and ride.shore_setup!=null,"loan survives dismount and re-entry")
	g.leave()

func playground(t: SceneTree,g: Node) -> void:
	var a: RefCounted = g.arcade
	t.tap(JOY_BUTTON_LEFT_STICK)
	var course: RefCounted = a.run.park
	t.check(course!=null and not a.run.ball().live,"open driving park")
	if not course: return
	var c: RefCounted = a.run.player
	g._physics_process(DT)
	await t.render("SHORE RUN")
	t.check(not course.started and course.ticks==0,"timer waits at grid")
	c.v = Vector3.FORWARD*19
	c.p = course.moving[0].home+Vector3(0,0.6,c.half.z+0.12)
	g._physics_process(DT)
	t.check(course.moving[0].velocity.length()>2,"knock over cone")
	t.tap(JOY_BUTTON_DPAD_LEFT)
	g._physics_process(DT)
	t.check(course.editing and course.points.is_empty(),"enter drive editor")
	t.tap(JOY_BUTTON_DPAD_UP)
	g._physics_process(DT)
	t.check(course.points.is_empty(),"reject spawn gate")
	for i in 4:
		c.p = Vector3(0,c.half.y,18-12*i)
		t.tap(JOY_BUTTON_DPAD_UP)
		g._physics_process(DT)
	t.tap(JOY_BUTTON_DPAD_RIGHT)
	g._physics_process(DT)
	t.check(course.points.size()==3,"place and undo")
	t.tap(JOY_BUTTON_DPAD_LEFT)
	g._physics_process(DT)
	t.check(course.custom and not course.editing and course.index==0,"custom start")
	t.axis(JOY_AXIS_TRIGGER_RIGHT,1)
	for i in 500:
		g._physics_process(DT)
		if course.finished: break
	t.axis(JOY_AXIS_TRIGGER_RIGHT,0)
	t.check(course.finished and course.improved and course.best>0 and course.index==3,"drive all gates on throttle")
	var best: int = course.best
	t.key(KEY_F1)
	t.key(KEY_F1)
	g._physics_process(DT)
	t.check(a.run.park.custom and a.run.park.best==best,"saved course and record")
	t.key(KEY_F1)
	t.check(not a.run.park and a.run.ball().live,"back to ball play")

extends "res://tests/rush.gd"
const Store := preload("res://simulation/driver_store.gd")

func backup() -> void:
	var path := "user://test-tour-"+str(OS.get_process_id())+".cfg"
	var store := Store.new()
	var cfg := ConfigFile.new()
	check(store.read(path,cfg),"first launch")
	for gen in 3:
		cfg.set_value("driver_2","tour",gen)
		check(store.write(path,cfg),"atomic update")
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.close()
	store = Store.new()
	check(store.read(path,cfg) and store.restored and cfg.get_value("driver_2","tour")==1,"recover prior tour")
	check(store.write(path,cfg),"write after recovery")
	for ext in ["",".bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(path+ext))

func finish_grid() -> void:
	var r := g.race
	r.state = r.RUN
	r.timer = 33.0
	for row in r.racers:
		row.s = r.route.total-[0.40,0.18,7.0,12.0,19.0,29.0][row.id]
		row.speed = 16.0
		row.lane = 2 if row.id%2 else -2
		r._pose(row)
		row.car.sync()
	r.tick(g,0.04)
	check(r.state==r.FINISH and r.standings()[1].id==0,"podium")
	check(g.arcade.tour.has(g.home.stage),"grid stamp")

func practice() -> void:
	for id in 10:
		var course := Tour.Route.new()
		course.practice(id)
		var hp := g.hot
		hp.clear()
		hp.park = id
		hp.driver = 2
		hp._load(g)
		hp.step(g,course,course.at(1),0.03)
		hp.step(g,course,course.at(-1),0.03)
		check(not hp.active,"backward line invalid")
		hp.step(g,course,course.at(1),0.03)
		check(hp.active,"forward crossing")
		hp.step(g,course,course.at(128),0.03)
		check(not hp.active,"reject teleport")
		hp.step(g,course,course.at(-0.15),0.03)
		for frame in ceili(course.total)+2:
			hp.step(g,course,course.at(0.85+frame),0.03)
		check(hp.active and hp.best>0 and absf(hp.best-course.total*0.03)<0.001,"lap clock "+str(id))
		hp._load(g)
		check(hp.reference.size()==8 and hp.best>0,"saved sector times")
		hp.driver = 1
		hp._load(g)
		check(hp.best==0,"separate practice records")
	g.hot.clear()

func verify() -> void:
	backup()
	g = preload("res://main.tscn").instantiate()
	g.testing = true
	g.family = true
	root.add_child(g)
	g.set_physics_process(false)
	g.hud.font = font
	g.Language.selected = 0
	var a := g.arcade
	var r := g.race
	var h := g.home
	practice()
	var old := g.pos
	key(KEY_F12)
	await render("LEONIDA")
	check(h.active and not g.scene.visible and not h.book and h.preview.view!=null,"boot hub")
	check(h.preview.view.get_parent()==g.hud,"single showroom composite")
	tap(JOY_BUTTON_A)
	await render("COAST KICK")
	check(h.preview.view==null,"no hidden showroom in event book")
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(h.selection==8,"jump district")
	tap(JOY_BUTTON_X)
	check(a.state==a.GARAGE and not h.active,"tour garage")
	check(a.garage.view.get_parent()==g.hud,"single garage composite")
	key(KEY_E)
	var model := a.garage.model
	key(KEY_ESCAPE)
	check(h.active and h.book and h.preview.model==model and h.selection==8,"keep builds")
	r.config.set_value("driver_1","driver","ACE")
	tap(JOY_BUTTON_BACK)
	check(r.state==r.PROFILE,"select profile")
	tap(JOY_BUTTON_A)
	check(h.active and a.tour.slot==1 and h.selection==0,"named driver")
	key(KEY_F8)
	key(KEY_E)
	key(KEY_ESCAPE)
	check(h.preview.model!=model,"driver garage")
	key(KEY_RIGHT)
	check(h.pace==4,"tour pace")
	key(KEY_LEFT)
	for i in Tour.ORDER.size():
		h._select(i)
		await render(h._name(Tour.ORDER[i]))
		check(h.card!=null and h.card.info.size()==3 and not h.card.spots.is_empty(),"event card "+str(i))
		if h.chart: check(h.chart.total>0 and h.card.path.size()==241,"charted route "+str(i))
		if Tour.ORDER[i]<Tour.GP or Tour.ORDER[i]==Tour.FINAL:
			check(h.card.spots.size()==Tour.SECTORS[h._site(Tour.ORDER[i])],"linked gate count "+str(i))
		for p in h.card.spots:
			check(Rect2(313,138,193,73).has_point(p),"card marker inside bounds "+str(i))
	h._select(Tour.FINAL)
	key(KEY_ENTER)
	check(h.active and not a.active,"locked finale")
	h._select(2)
	key(KEY_M)
	check(not h.active and g.life.gps==Tour.destination(1),"GPS")
	check(h.tracking(g) and not a.tour.pinned(g),"street race pin is independent of Jet Rally")
	g.hud.map.resize_map(true)
	await render("WORLD TOUR   /   LENTO LIGHTS")
	g.hud.map.resize_map(false)
	g.pos = g.life.gps
	g.life.gps = Vector2.INF
	check(h.at_pin(g),"arrival keeps the event available")
	tap(JOY_BUTTON_START)
	tap(JOY_BUTTON_RIGHT_STICK)
	check(h.active and h.book and h.selection==2,"return to pinned event")
	g.pos = old
	var before: Variant = r.config.get_value("streets","0",[])
	for id in [21,22,23,15,16,17]:
		h._select(Tour.ORDER.find(id))
		key(KEY_ENTER)
		check(r.state==r.GRID and r.route.total>0 and r.shore_selected() and r.level==74 and r.laps==1,"tour grid "+str(id))
		check(r.route.city>=0 if id>=21 else r.route.competition,"track type")
		finish_grid()
		if id==21:
			tap(JOY_BUTTON_Y)
			check(a.state==a.PLAY and h.stage==2,"race to rocket transition")
			key(KEY_ESCAPE)
			key(KEY_BACKSPACE)
		else: key(KEY_ESCAPE)
		check(h.active and h.book and g.pos==old and not r.site and not a.arena,"restore after race")
	check(r.config.get_value("streets","0",[])==before,"street editor unchanged")
	check(not r.config.has_section_key("driver_1","skill300"),"manual skill preserved")
	for id in [18,19,20]:
		h._select(Tour.ORDER.find(id))
		key(KEY_ENTER)
		check(a.state==a.PLAY and a.run.mode==Tour.MATCHES[id-18] and a.level==9,"arena "+str(id))
		a.run.won = true
		a.run.finished = true
		a.tick(g,0.016)
		check(a.state==a.RESULT and a.tour.has(id),"arena stamp")
		key(KEY_ESCAPE)
		check(h.book and h.active,"return to tour")
	for id in range(Tour.JETS): a.tour.stamp(g,id)
	check(a.tour.total()==24 and a.tour.unlocked(),"all regional stamps")
	tap(JOY_BUTTON_Y)
	check(h.stage==Tour.FINAL and a.tour.index==Tour.JETS,"launch crown")
	drive(a.run)
	a.tick(g,0.016)
	check(a.tour.has(Tour.FINAL),"final seal")
	await render("CHAMPION")
	a.result_time = 1.0
	key(KEY_N)
	check(h.active and a.tour.total()==25 and h.selection==24,"campaign complete")
	await render("CHAMPION")
	key(KEY_F2)
	key(KEY_UP)
	key(KEY_ENTER)
	check(h.active and a.tour.slot==0 and a.tour.total()==0 and h.preview.model==model,"switch to guest")
	key(KEY_ESCAPE)
	check(h.preview.view!=null,"showroom restored on return to HQ")
	for mode in [h.SETTINGS,h.GRID,h.ARENA,h.RALLY]:
		h.item = mode
		key(KEY_ENTER)
		check(not h.active,"module")
		key(KEY_ESCAPE)
		if a.active: key(KEY_ESCAPE)
		check(h.active,"return to HQ "+str(mode))
	h.item = h.EXIT
	key(KEY_ENTER)
	key(KEY_ESCAPE)
	check(h.active and not h.confirm,"cancel exit")
	key(KEY_ESCAPE)
	check(not h.active and g.scene.visible and g.pos==old and not a.active and not r.active,"back to street")
	g.tour_drive.travel(g,0)
	var parked := g.pos
	key(KEY_F12)
	h._select(2)
	key(KEY_M)
	check(g.tour_drive.stop==2 and g.pos==parked and h.tracking(g),"GPS retargets the active tour car without teleporting")
	key(KEY_F5)
	key(KEY_ENTER)
	check(h.stage==21 and r.state==r.GRID,"shared gate starts pinned street race")
	key(KEY_ESCAPE)
	check(font.overflow.is_empty(),"text overflow "+str(font.overflow).left(200))
	g.free()
	print("World Tour: ",checks," checks, ",failed," failed")
	quit(1 if failed else 0)

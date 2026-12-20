extends "res://tests/arcade.gd"
const Tour := preload("res://arcade/tour.gd")
const Rush := preload("res://arcade/rush.gd")

# Steering, throttle and boost only. No overrides to pose or checkpoint state.
func drive(r: Match) -> void:
	var q: Rush = r.rush
	var c := r.player
	for tick in 32000:
		var d := q.at(q.progress+9+c.v.length()*0.22)-c.p
		if r.ball().live and q.orb_s-q.progress<19 and q.orb_s>q.progress+3: d = r.ball().p-c.p
		var turn := c.face().signed_angle_to(d.slide(Vector3.UP),Vector3.UP)
		c.stick.x = clampf(-turn*2.7,-1,1) if c.grounded else 0.0
		c.gas = 1.0
		c.boost = c.grounded and absf(turn)<0.15 and q.facing(q.progress+22).dot(c.face())>0.89
		r.step()
		if r.finished: break
	check(r.finished and r.won and r.score==q.count,"complete "+Tour.TITLES[q.id]+" gate "+str(r.score))
	check(q.shots>0 and r.touches>=q.shots,"no unearned shots "+str(q.id))
	check(r.splits.size()==q.count and r.record>0,"record and splits")
	check(c.p.is_finite() and c.frame.is_finite() and r.ball().p.is_finite(),"finite car and ball")
	print(Tour.TITLES[q.id]," gates ",r.score," shots ",q.shots," crowns ",q.crowns," seconds ",snappedf(r.time,0.01))

func park(r: Match) -> void:
	var q: Rush = r.rush
	var b := r.ball()
	check(r.countdown==0 and b.live and r.player.fuel==100,"free play kickoff")
	for i in 2:
		var idx := -1
		for j in q.sectors:
			if q.types[j]==q.STRIKE and q.park_locks[j]<=0:
				idx = j
				break
		var p := q.rings[idx]
		var normal := p.slide(Vector3.UP).normalized()
		b.reset(p-normal*0.15,normal*30)
		r.step()
		check(q.park_locks[idx]>0,"goal cooldown")
		check(r.score==i+1,"single award for crossing")
	g.arcade.tick(g,1.0/60)
	check(q.ready and q.points>=1000 and not r.finished,"park chain pays without ending play")
	check(g.arcade.tour.has(q.id),"park stamp")
	var old_kind := b.kind
	tap(JOY_BUTTON_DPAD_LEFT)
	g.arcade.tick(g,1.0/60)
	check(r.ball().kind!=old_kind,"change active ball")
	tap(JOY_BUTTON_DPAD_RIGHT)
	g.arcade.tick(g,1.0/60)
	check(r.ball().v.y>10,"lob")

func energy() -> void:
	var book := Tour.new()
	book.select(0)
	var r := Match.new(0,10,0,0,true)
	var q := Rush.new(r,book)
	r.rush = q
	var c := r.player
	c.fuel = 30
	q.ghost_s = 8
	r.bot.p = q.at(8)
	c.v = q.facing(0)*18
	q._recharge(r)
	check(c.fuel>30 and q.drafting,"draft bonus")
	q.ghost_s = 40
	c.steer = 0.6
	c.sliding = true
	c.v += c.frame.x*6
	var fuel := c.fuel
	q._recharge(r)
	check(not q.drafting and q.carving and c.fuel>fuel,"drift bonus")
	c.v = Vector3.ZERO
	q._recharge(r)
	check(not q.carving,"stationary slide awards nothing")
	c.p = q.target(r)
	q.chain = 2
	q._cross(r)
	check(q.flow>2 and q.disruption>0,"three gate charge and rival slowdown")
	book.select(1)
	r = Match.new(0,10,0,0,true)
	q = Rush.new(r,book)
	r.rush = q
	r.countdown = 0
	q.progress = q.spacing-0.1
	r.player.spawn(q.at(q.progress),q.yaw(q.progress))
	for i in 240: r.step()
	check(r.score==0 and q.progress<q.orb_s,"no skipping a shot and automatic recovery")
	var slower := q.remaining
	book.pace = 7
	q = Rush.new(Match.new(0,10,0,0,true),book)
	check(q.remaining<slower,"shorter clock on Apex")

func verify() -> void:
	energy()
	g = preload("res://main.tscn").instantiate()
	g.testing = true
	g.family = true
	root.add_child(g)
	g.set_physics_process(false)
	g.hud.font = font
	g.Language.selected = 0
	var a := g.arcade
	var old := g.pos
	var saved := g.race.config
	saved.set_value("driver_2","driver","TOUR PILOT")
	saved.set_value("grid","active",2)
	key(KEY_F1)
	check(a.rush_menu and a.tour.slot==2,"F1 opens Jet Rally with Grand Prix profile")
	await render("JET RALLY")
	key(KEY_F8)
	check(a.state==a.GARAGE,"garage available")
	key(KEY_ESCAPE)
	key(KEY_F3)
	check(a.state==a.SETUP,"settings available")
	key(KEY_ESCAPE)
	key(KEY_PAGEUP)
	check(a.tour.page==2,"wrap to final region")
	key(KEY_PAGEDOWN)
	tap(JOY_BUTTON_DPAD_RIGHT)
	check(a.tour.pace==4,"controller pace")
	tap(JOY_BUTTON_DPAD_LEFT)
	a.tour.select(0)
	for id in 15:
		g.Language.selected = id%2
		a.preview()
		check(a.tour.index==id and a.tour.route.total>700,"actual course for "+str(id))
		await render("JET RALLY")
		tap(JOY_BUTTON_A)
		var r := a.run
		check(a.state==a.PLAY and r.rush.id==id,"start via pad")
		a.tick(g,1.0/60)
		await render("JET RALLY   /   "+Tour.TITLES[id])
		check(r.rush.scene.hoops.size()==r.rush.sectors,"gate meshes")
		if r.rush.park:
			park(r)
			tap(JOY_BUTTON_START)
			await render("JET RALLY   /   "+Tour.TITLES[id])
			tap(JOY_BUTTON_B)
			check(a.state==a.HUB and a.best>=1000,"save park high score")
			tap(JOY_BUTTON_DPAD_DOWN)
		else:
			if id==0:
				for i in 158: a.tick(g,1.0/60)
				axis(JOY_AXIS_TRIGGER_RIGHT,1.0)
				button(JOY_BUTTON_B)
				for i in 30: a.tick(g,1.0/60)
				check(r.player.boosting and r.rush.progress>1,"controller driving")
				button(JOY_BUTTON_B,false)
				axis(JOY_AXIS_TRIGGER_RIGHT,0)
				tap(JOY_BUTTON_A)
				a.tick(g,1.0/60)
				check(not r.player.grounded,"jump")
				tap(JOY_BUTTON_START)
				var stamp := r.time
				a.tick(g,0.05)
				check(a.state==a.PAUSED and stamp==r.time,"race paused")
				tap(JOY_BUTTON_X)
				r = a.run
			drive(r)
			a.tick(g,1.0/60)
			await render("JET RALLY   /   "+Tour.TITLES[id])
			check(a.state==a.RESULT and a.best>0 and a.tour.has(id),"record and passport saved")
			a.tick(g,0.5)
			tap(JOY_BUTTON_Y)
			check(a.state==a.HUB,"next round")
	check(a.tour.stars(0)==5 and a.tour.stars(1)==5 and a.tour.stars(2)==5,"regional stamps")
	for i in 3:
		a.tour.select(i*5)
		key(KEY_F9)
		check(a.choice==Tour.MATCHES[i] and not a.rush_menu,"arena link")
		a.start(g)
		a.run._finish(true)
		a.tick(g,1.0/60)
		key(KEY_ESCAPE)
		tap(JOY_BUTTON_BACK)
		check(a.rush_menu and a.tour.stars(i)==6,"arena win stamp")
	a.tour.select(0)
	key(KEY_E)
	var model := a.garage.model
	key(KEY_F6)
	check(g.race.active and not a.active and g.race.shore_selected() and g.race.shore_build.values[0]==model,"carry body to GP")
	key(KEY_F1)
	check(a.rush_menu and not g.race.active,"GP return")
	check(a.garage.model==model,"return to jet garage model")
	tap(JOY_BUTTON_START)
	check(not a.active and g.life.gps==Tour.destination(0) and g.pos==old,"GPS pin and world restoration")
	check(a.tour.pinned(g),"GPS tracks selected event")
	tap(JOY_BUTTON_START)
	tap(JOY_BUTTON_LEFT_STICK)
	check(a.rush_menu and a.tour.index==0,"pause and L3 return to pinned tour")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	g.settings.active = false
	saved.set_value("grid","active",0)
	key(KEY_F1)
	check(a.tour.stamps==0 and a.best==0,"profile isolation")
	a.tour.select(1)
	a.start(g)
	a.run.countdown = 0
	a.run.rush.remaining = 0.001
	a.tick(g,1.0/60)
	check(a.state==a.RESULT and not a.run.won and not a.tour.has(1),"timeout gives no stamp")
	a.leave(g)
	check(font.overflow.is_empty(),"HUD overflow "+str(font.overflow).left(200))
	g.free()
	print("Jet Rally: %d checks, %d failed"%[checks,failed])
	quit(1 if failed else 0)

extends RefCounted
const Story := preload("res://orbit/serial.gd")
const Session := preload("res://orbit/adventure.gd")

func verify(t: SceneTree,g: Node) -> void:
	var a: Session = g.orbit
	var original: Vector2 = g.pos
	var lang: int = g.Language.selected
	var old_view: int = g.view.mode
	g.settings.active = true
	t.tap(JOY_BUTTON_RIGHT_STICK)
	t.check(a.state==a.HOME and a.cast.size()==6 and not g.scene.visible,"Orbit launch via pause")
	if not a.active: return
	await t.render("LEONIDA   /   ORBIT")
	for i in 6:
		t.tap(JOY_BUTTON_LEFT_SHOULDER)
		a.tick(g,0.1)
		t.check(a.pilot.who==(i+1)%6 and is_instance_valid(a.pilot.jaw) and a.pilot.rig.skeleton!=null,"animated pilot "+str(i))
	t.tap(JOY_BUTTON_X)
	t.check(a.state==a.BUILD,"shipyard shortcut")
	for i in 9:
		t.tap(JOY_BUTTON_DPAD_RIGHT)
		t.check(a.parts.items[i]==1,"install "+a.Parts.SLOTS[i])
		t.tap(JOY_BUTTON_DPAD_DOWN)
	a.tick(g,0.7)
	await t.render(Story.t("SHIPYARD","HAJÓGYÁR"))
	t.check(a.ship.top_speed==35 and a.parts.reach()==18,"parts feed flight and magnet")
	a.profile = "user://orbit-regression.tmp"
	a.save()
	var probe := Session.new()
	probe.profile = a.profile
	probe._read()
	t.check(probe.parts.items==a.parts.items,"ship persists independently")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(a.profile))
	a.profile = ""
	t.tap(JOY_BUTTON_A)
	t.check(a.state==a.CHART,"chart from garage")
	t.tap(JOY_BUTTON_DPAD_RIGHT)
	t.check(a.episode==5,"chart columns")
	t.tap(JOY_BUTTON_DPAD_LEFT)
	var locations := {}
	for id in 10:
		g.Language.selected = id%2
		await t.render(Story.title(id))
		t.key(KEY_ENTER)
		a.tick(g,0.05)
		t.check(a.state==a.BRIEF and a.page==0 and a.episode==id,"manual start "+str(id))
		await t.render(a.Family.NAMES[a.speaker()])
		t.key(KEY_ENTER)
		t.key(KEY_ENTER)
		t.check(a.state==a.FLY and a.ship.jets.size()==2,"built ship ready")
		if id==0:
			t.key(KEY_ESCAPE)
			await t.render("ORBIT")
			t.key(KEY_ENTER)
			await t.render(Story.t("FLY THROUGH THE BIG PORTAL","REPÜLJ ÁT A NAGY KAPUN"))
			a.ship.position = Vector3(27,31,-12)
			a.ship.heading = 1.77
			t.tap(JOY_BUTTON_Y)
			t.check(a.flight.assist,"course hold from controller")
		a.held[KEY_W] = true
		a.held[KEY_F] = true
		for j in 470:
			a.tick(g,0.05)
			if a.state!=a.FLY: break
		t.check(a.state==a.LAND,"warp to "+Story.PLANETS[id])
		if not a.world: break
		t.check(a.world.chunks.size()==9,"prime landing area")
		for j in 66: a.tick(g,0.04)
		t.check(a.state==a.FIELD and a.world.chunks.size()==49,"incremental terrain "+str(id))
		locations[a.world.height(Vector2(-400,700))] = true
		await t.render(Story.job(id))
		if id==0:
			t.tap(JOY_BUTTON_Y)
			for k in 3:
				t.check(a.mount==k,"local vehicle "+str(k))
				t.tap(JOY_BUTTON_RIGHT_SHOULDER)
			t.tap(JOY_BUTTON_Y)
			t.tap(JOY_BUTTON_A)
			a.tick(g,0.03)
			t.check(a.altitude>0 and not a.ride,"on foot jump")
			a.world.update(Vector2(1111,1000),a.time,true)
			t.check(a.world.chunks.size()==9,"recycle distant tiles")
			a.world.update(a.p,a.time,true)
		if id==3:
			a.mission.timer = 0.01
			a.tick(g,0.1)
			t.check(a.state==a.FAIL,"timed route expires")
			t.key(KEY_ENTER)
			for j in 52: a.tick(g,0.04)
			t.check(a.state==a.FIELD and a.mount==0,"retry local leg")
		_solve(a,g)
		t.check(a.state==a.END and a.page==3,"complete "+str(id)+" stage "+str(a.state))
		if a.state!=a.END: break
		t.key(KEY_ENTER)
		await t.render(Story.t("DELIVERED","KÉZBESÍTVE"))
		if id==9: t.key(KEY_RIGHT)
		t.key(KEY_ENTER)
		t.check(a.state==a.HOME,"return to yard")
		if id<9: t.key(KEY_M)
	t.key(KEY_M)
	t.key(KEY_F)
	t.check(a.state==a.FIELD and a.survey and a.survey.flying,"free flight from chart")
	await t.render(a.Story.PLANETS[a.episode]+"   /   "+a.Story.t("SURVEY","FELDERÍTÉS")+"   0 / 3")
	t.key(KEY_E)
	t.check(a.survey.flying,"high altitude dismount prevented")
	a.held[KEY_CTRL] = true
	for j in 122: a.tick(g,0.02)
	a.held.clear()
	t.key(KEY_E)
	t.check(not a.survey.flying and a.pilot.visible,"land ship")
	t.key(KEY_TAB)
	a.tick(g,0.03)
	t.check(a.mount==0,"drive in survey")
	t.key(KEY_E)
	t.check(a.survey.flying and a.mount==-1,"remote pickup")
	for b in a.survey.beacons:
		a.p = Vector2(b.position.x,b.position.z)
		a.survey.height = 9
		a.ship.position = a.world.at(a.p,9)
		a.tick(g,0.05)
		t.key(KEY_F)
	t.check(a.survey.found==3 and a.stamps!=0,"three unique specimens")
	t.key(KEY_ESCAPE)
	t.key(KEY_F)
	t.check(a.mask==1023 and a.ending==1 and locations.size()==10,"ten biomes, choice and campaign log")
	t.key(KEY_F1)
	g.Language.selected = lang
	t.check(g.pos==original and not a.active and g.scene.visible and g.camera.current and g.settings.active and g.view.mode==old_view,"return to paused city")
	g.settings.active = false
	t.key(KEY_F1)
	t.key(KEY_TAB)
	t.check(not a.active and g.player.has_meta("tourist"),"pilot visits city in Mode 2")
	g.People.pose(g.player,g.pos,Vector2.DOWN,2,g.clock+0.1)
	g.view._show_actor(g,false)
	t.check(not g.player.get_meta("tourist").visible,"street first person hides guest")
	t.key(KEY_F1)
	t.key(KEY_TAB)
	t.check(not g.player.has_meta("tourist"),"original actor restored")
	g.pos = g.coast.SITE
	g.coast.update(g)
	t.check(g.coast.nearby and g.coast.mail.size()==4,"west beach event")
	g.pos = original
	g.coast.update(g)
	await t.process_frame

# Place the tester on the route and drive the same timers, interactions, shield
# and objective checks used by the game. Never award progress directly.
func _solve(a: Session,g: Node) -> void:
	var m := a.mission
	for j in 1100:
		if a.state!=a.FIELD: return
		match m.id:
			1:
				# Walk the calf all the way without moving it directly.
				var path := a.p.direction_to(m.at[m.count])
				a.yaw = Vector2.UP.angle_to(path)
				if a.p.distance_to(m.at[m.count])>2.1: a.held[KEY_W] = true
				else: a.held.erase(KEY_W)
			3,4,5:
				# Use the actual throttle and left/right steering through
				# every gate. Stop at heaters until the soup is hot.
				var target := m.at[m.count]
				var turn := a.face.angle_to(a.p.direction_to(target))
				a.held.clear()
				if absf(turn)>0.047: a.held[KEY_D if turn>0 else KEY_A] = true
				if m.id!=5 or a.p.distance_to(target)>maxf(2.0,a.speed.length_squared()/104.0): a.held[KEY_W] = true
			2:
				if m.waiting<=0 and m.pulse_delay<=0:
					a.p = m.at[m.TUNE[m.count]]
					a.key(g,KEY_F)
			7,9:
				a.p = m.at[0]+Vector2(1,2)
				a.held[KEY_F] = true
			_:
				a.p = m.at[m.count]
				if m.id in [6,8]: a.held[KEY_F] = true
		a.tick(g,0.05)

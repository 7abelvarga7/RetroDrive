extends RefCounted
const Game := preload("res://main.gd")
const Route := preload("res://racing/courses.gd")
const Scene := preload("res://main.tscn")

# Rally release laps in metres, before adding the latest course sectors.
const PRIOR := [2941,3244,3663,4126,3237,4149,3984,3847,4009,4949,4914,4884,3501,5338,4027,4810,3497,4028,4323,7149]

func verify(t: SceneTree,full_laps := false) -> void:
	var g: Game = Scene.instantiate()
	g.testing = true
	g.family = true
	t.root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/tyres.gd").new().verify(t,g)
	var conditions := preload("res://tests/conditions.gd").new()
	conditions.verify(t,g)
	var r := g.race
	t.check(not g.story and not g.progress.enabled and g.nearest()!=null,"independent family launch with parked vehicle")
	preload("res://tests/nova.gd").new().verify(t,g)
	g.hurt(99)
	g.hit_pedestrian()
	for key in [KEY_P,KEY_I,KEY_G,KEY_TAB,KEY_R]: t.press(g,key)
	t.check(g.health==100 and g.wanted.stars==0 and not (g.life.phone or g.sandbox.menu or g.combat.wheel or g.motor_pool.shop),"family restrictions")
	t.pad_axis(g,JOY_AXIS_TRIGGER_RIGHT,1.0)
	t.tap(g,JOY_BUTTON_Y)
	t.check(g.riding!=null and g.riding.protected_ride,"controller boards family starter")
	var original := g.riding
	if not original:
		g.free()
		return
	g.testing = false
	g._input(InputEventMouseMotion.new())
	for i in 45: g._physics_process(1.0/60)
	t.check(g.pad.active and original.velocity.length()>2.0,"held accelerator resumes after entry despite pointer drift")
	original.damage(500)
	t.check(original.health==100,"family car protected")
	t.pad_axis(g,JOY_AXIS_TRIGGER_RIGHT,0.0)
	t.pad_button(g,JOY_BUTTON_RIGHT_SHOULDER,true)
	t.check(g._motion(true).y< -0.99,"digital fallback pedal")
	t.pad_button(g,JOY_BUTTON_RIGHT_SHOULDER,false)
	g.testing = true
	var position := g.pos
	var time := g.daylight.seconds
	var fleet := g.cars.size()
	t.tap(g,JOY_BUTTON_START)
	t.tap(g,JOY_BUTTON_X)
	t.check(r.state==r.HUB and not g.settings.active,"controller starts race session")
	# Check all 300 notches and both end stops using the actual menu path.
	r.selection = 3
	t.check(r.level==99,"default to club")
	for j in 102: t.tap(g,JOY_BUTTON_DPAD_LEFT)
	t.check(r.level==0,"difficulty stops at 1")
	var last := 0.0
	for k in 300:
		r.pilot.plan(r.route,r.level)
		var peak := 0.0
		for speed in r.pilot.pace: peak = maxf(peak,speed)
		t.check(r.level==k and r.Board.skill_at(22+k)==k and peak>last and not r.Board.skill_name(k).is_empty(),"distinct selectable pace "+str(k+1))
		last = peak
		t.tap(g,JOY_BUTTON_DPAD_RIGHT)
	t.check(r.level==299 and r.Board.skill_at(640)==299,"difficulty stops at 300")
	for j in 100: t.press(g,KEY_LEFT)
	r.pilot.plan(r.route,r.level)
	var old_build: Dictionary = r.pilot.build.duplicate()
	var base: PackedFloat32Array = r.pilot.pace.duplicate()
	t.check(r.level==199 and old_build.engine==2.34 and old_build.grip==1.90 and old_build.brakes==1.84 and old_build.gears==1.65,"unchanged level 200 competition build")
	r.pilot.plan(r.route,200)
	t.check(r.pilot.pace[0]>base[0] and r.pilot.build.engine>old_build.engine,"first extended level above previous cap")
	r.pilot.plan(r.route,199)
	t.check(base==r.pilot.pace and old_build==r.pilot.build and r.pilot.speed_scale==1.0,"return from extended plan without carrying tuning")
	for j in 100: t.press(g,KEY_LEFT)
	t.check(r.level==99 and r.Board.skill_name(r.level)!="","keyboard returns to club")
	r.selection = 0
	t.press(g,KEY_PAGEUP)
	t.check(r.choice==20 and r.route.index==20 and r.GARAGE[r.model]=="formula","jump to Sapphire GP")
	t.tap(g,JOY_BUTTON_LEFT_SHOULDER)
	t.check(r.choice==0 and r.route.index==0 and r.GARAGE[r.model]=="rally","wrap event pages with LB")
	var baseline_tag := r._record_key()
	t.tap(g,JOY_BUTTON_X)
	t.check(g.atelier.active and g.atelier.kind=="rally","tune selected grid car")
	t.tap(g,JOY_BUTTON_DPAD_RIGHT)
	t.tap(g,JOY_BUTTON_B)
	t.check(not g.atelier.active and r._record_key()==baseline_tag,"discard changes")
	t.press(g,KEY_F8)
	for i in g.atelier.DEFAULT.size():
		t.press(g,KEY_RIGHT)
		t.press(g,KEY_DOWN)
	t.press(g,KEY_ENTER)
	t.check(not g.atelier.active and r._record_key()!=baseline_tag,"per-build trial records")
	r.amount = 5
	r.laps = 1
	r.selection = 6
	var layouts := {}
	var distances := 0.0
	for i in Route.NAMES.size():
		r.choice = i
		r.model = r.GARAGE.find(Route.Book.GRID[i])
		r._preview()
		var layout := r.route
		layouts[hash(layout.points)] = true
		distances += layout.total
		if i<PRIOR.size():
			t.check(layout.total>PRIOR[i]*1.86,"expanded legacy course "+str(i))
		else:
			t.check(layout.total>8800,"long tour event "+str(i))
		if i==24:
			var warning := layout.next_surface(layout.total*0.135)
			var repeat := layout.next_surface(layout.total*1.135)
			t.check(warning.x>43 and warning.x<48 and warning.y==Route.Book.MUD and warning.is_equal_approx(repeat),"upcoming mud warning on consecutive laps")
		if i==26: t.check(layout.surfaces.has(Route.Book.ROCK),"basalt section")
		t.check(layout.total>2800 and layout.at(0).distance_to(layout.at(layout.total))<0.01 and layout.dir(0).dot(Vector2.RIGHT)>0.99,"closed grid "+str(i))
		var continuity := true
		for j in layout.points.size():
			var s := j*layout.step
			if absf(layout.project(layout.at(s+1.1),s)-(s+1.1))>0.02: continuity = false
		t.check(continuity,"track seam and projection "+str(i))
		if i<Route.LINES.size():
			var practice := Route.new()
			practice.practice(i)
			t.check(layout.total>2.3*practice.total,"extended competition lap "+str(i))
		var healthy := true
		for k in layout.points.size():
			var j := (k+1)%layout.points.size()
			if absf(layout.levels[k]-layout.levels[j])>layout.step*0.23 or absf(layout.banks[k])>0.32: healthy = false
		t.check(healthy and layout.climb>0 and layout.low<=0 and layout.high>0,"bounded height and bank "+str(i))
		t.tap(g,JOY_BUTTON_A)
		conditions.at_venue(t,r)
		t.check(layout.districts.starts.size()>=8,"scenery sectors "+str(i))
		t.check((i in Route.Book.OFF_ROAD)==(layout.conditions.ramps.size()>=5),"ten jump courses "+str(i))
		t.check(r.racers.size()==6 and r.site.lots.size()>250 and r.site.lamps.size()>0,"venue built "+str(i))
		t.check(g.riding.dynamics and g.riding.dynamics.road==layout,"race owns current tyre model "+str(i))
		if Route.Book.TUNNELS.has(i):
			t.check(r.site.roofs.get_child_count()>0 and not r.site.roofs.visible,"cutaway roof "+str(i))
		if Route.Book.GRID[i]=="formula":
			t.check(r.racers.all(func(row: Dictionary) -> bool: return row.car.dynamics.formula),"single-seater field")
		if not i:
			t.check(g.riding.tune.engine>1 and g.riding.tune.gears>1 and is_instance_valid(g.riding.trim) and g.riding.finish>=128,"race build and paint persist")
		t.check(r.config.get_value("grid","skill300")==r.level+1,"selected race skill stored")
		var start := g.riding.pos
		r.tick(g,0.5)
		t.check(start==g.riding.pos and r.timer==0,"grid held")
		if i==0:
			t.tap(g,JOY_BUTTON_LEFT_STICK)
			t.check(g.view.active,"race cockpit")
			for j in 3: t.tap(g,JOY_BUTTON_LEFT_STICK)
			t.tap(g,JOY_BUTTON_START)
			r.tick(g,2)
			t.check(r.state==r.PAUSE and r.countdown==2.5,"pause freezes grid")
			t.tap(g,JOY_BUTTON_A)
		for j in 6: r.tick(g,0.5)
		t.check(r.state==r.RUN,"countdown completes")
		var times: Array[float] = []
		for difficulty in [0,99,199,299]:
			r.level = difficulty
			r._grid(g)
			r.state = r.RUN
			var checkpoint := layout.total if full_laps else 120.0
			for j in ceili(20+checkpoint/1.35):
				for row in r.racers:
					if row.id and row.finish<=0:
						r._rival(row,0.15)
						if row.s>=checkpoint: row.finish = (j+1)*0.15
				if r.racers[1].finish>0 and (not full_laps or r.racers.slice(1).all(func(row: Dictionary) -> bool: return row.finish>0)): break
			if full_laps: t.check(r.racers.slice(1).all(func(row: Dictionary) -> bool: return row.finish>0),"all five finish %d at tier %d"%[i,difficulty+1])
			times.append(r.racers[1].finish)
		t.check(times[3]>0 and times[3]<times[2] and times[2]<times[1] and times[1]<times[0],"faster rivals at higher skill "+str(i))
		r.racers[0].s = layout.total-0.2
		g.riding.pos = layout.at(layout.total-0.2)
		g.riding.velocity = Vector2.RIGHT*12
		r.tick(g,0.04)
		t.check(r.state==r.FINISH and r.record>0,"timed finish")
		if i==0: _finish_checks(t,g)
		t.tap(g,JOY_BUTTON_B)
		t.check(g.pos==position and g.cars.size()==fleet and g.riding==original and g.daylight.seconds==time and original.visible,"world restored")
	g.atelier.config.clear()
	t.check(layouts.size()==30,"unique circuit layouts")
	print("Grand Prix: 30 venues, ",roundi(distances)," metres, 300 difficulty settings")
	t.check(not Route.valid(0,PackedInt32Array([0,5,4,0])),"reject diagonal and repeated pins")
	for city in 3:
		r.town = city
		r.selection = 5
		t.tap(g,JOY_BUTTON_A)
		for key in [JOY_BUTTON_A,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_A,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_A,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_A,JOY_BUTTON_Y]:
			t.tap(g,key)
		t.check(r.state==r.HUB and r.route.city==city and r.route.total>280,"city editor saves closed route "+str(city))
		r._preview()
		t.tap(g,JOY_BUTTON_A)
		t.check(r.state==r.GRID and g.island.visible and g.stream.visible,"street race uses real map")
		if city==0:
			r.state = r.RUN
			var player := r.racers[0]
			player.s = r.route.total-0.1
			for rival in r.racers:
				if not rival.id: continue
				rival.s = -0.1 if rival.id<=2 else 100.0
				rival.lane = -1.4 if rival.id%2 else 1.4
				r._pose(rival)
			r.recover()
			t.check(player.s<r.route.total-7 and player.lane==0,"recovery drops behind a blocked pair across laps")
			r.racers[2].finish = 1.0
			player.s = r.route.total-0.1
			r.recover()
			t.check(player.s==r.route.total-0.1 and player.lane>0.8 and player.lane<r.route.width-1,"recovery passes a lapped rival in the free lane")
			player.speed = 16.0
			r._pose(player)
			r.tick(g,0.04)
			t.check(r.state==r.FINISH and not r.personal_best and r.record==0,"recovered run finishes without replacing clean records")
			r._grid(g)
		t.tap(g,JOY_BUTTON_START)
		t.tap(g,JOY_BUTTON_X)
	preload("res://tests/circuit_builder.gd").new().verify(t,g)
	preload("res://tests/league.gd").new().verify(t,g)
	t.tap(g,JOY_BUTTON_B)
	t.check(not r.active and g.riding==original,"return to family play")
	g.leave()
	g.view.toggle(g)
	g.follow(0)
	var grove := g.island.vegetation.grove
	t.check(grove.batches.size()>2,"nearby perspective trees use volume meshes")
	g.view.toggle(g)
	for node in grove.batches.values(): t.check(not node.visible,"no duplicate canopies after toggle")
	var rig := preload("res://art/civilian.gd").new()
	g.scene.add_child(rig)
	rig.configure(g.fleet.catalog,2,"street")
	for i in 2800:
		rig.animate(Vector2.DOWN,0,i/60.0,"sit")
		rig.drive_pose(Vector3(0.18,0.73,0.38),false)
	var stable := true
	for i in rig.skeleton.get_bone_count():
		var pose := rig.skeleton.get_bone_global_pose(i)
		if not pose.is_finite() or pose.origin.length()>2.5 or pose.basis.x.length()>1.3: stable = false
	t.check(stable,"long drive keeps passenger mesh bounded")
	var sub := g.spawn("submarine",Vector2(7,165),PI/2)
	g._board(sub)
	g.motor_pool.depth = 4
	g.motor_pool.diving = true
	g.leave()
	t.check(g.sandbox.swim and g.player.position.y< -0.6 and g.motor_pool.depth==0.0,"submarine exit immediately returns to surface swim")
	g.view.toggle(g)
	g.follow(0)
	t.check(g.camera.position.y>g.Terrain.SEA,"swimming camera above water")
	g.view.toggle(g)
	g.missions.message = ""
	g.sandbox.swim = false
	var outer := Game.Terrain.frontier
	var length := 0
	for plots in outer.plots.values(): length += plots.size()
	t.check(length>3500 and outer.km>=175 and outer.HALF.x*outer.HALF.y>=Game.Terrain.HALF.x*Game.Terrain.HALF.y*10,"outer highway network and tenfold chart")
	for i in 10:
		var marker: Vector2 = outer.HUB[i]
		var nav := g.stream.regions.navigator.route(Game.Island.START,marker)
		t.check(not nav.is_empty() and nav[-1].distance_to(marker)<1,"road to "+Route.NAMES[i])
	for i in [3,0]:
		g.hud.map.resize_map(true)
		g.life.gps = outer.HUB[i]
		g.hud.map.ride_bus()
		t.check(g.stream.venue_id==i and g.nearest()!=null and g.island.motorpark,"arrival and loaner "+str(i))
		var ok := true
		for p in outer.roads[-10+i]:
			if g.island.resolve(p,1.15,Vector2.INF)!=p: ok = false
		t.check(ok,"pit lane entrance "+str(i))
	for tunnel: Vector2 in outer.TUNNELS:
		t.check(g.island.resolve(tunnel,1.1,Vector2.INF)==tunnel and g.island.resolve(tunnel+Vector2(0,7.3),1.1,tunnel)!=tunnel+Vector2(0,7.3),"clear tunnel and solid walls")
	print("Highlands: ",length," homes, ",roundi(outer.km)," km, 10 network destinations")
	g.free()

func _finish_checks(t: SceneTree,g: Game) -> void:
	var r := g.race
	t.check(g.view.mode==2 and g.camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"finish camera")
	t.tap(g,JOY_BUTTON_A)
	t.check(r.state==r.FINISH and r.ceremony.elapsed>=r.ceremony.DURATION,"skip shot to standings")
	t.tap(g,JOY_BUTTON_A)
	t.check(r.state==r.GRID and g.view.mode==0,"retry restores overhead camera")
	t.tap(g,JOY_BUTTON_LEFT_STICK)
	r.state = r.RUN
	r.timer = 33.0
	for row in r.racers:
		row.s = r.route.total-[0.40,0.18,7.0,12.0,19.0,29.0][row.id]
		row.speed = 16.0
		row.lane = 2 if row.id%2 else -2
		r._pose(row)
		row.car.sync()
	r.tick(g,0.04)
	var results := r.standings()
	t.check(results[0].id==1 and results[1].id==0 and results[0].finish<results[1].finish,"same-frame crossing ordered by split time")
	t.check(r.ceremony.place(2)==r.Board.words("2ND","2. HELY"),"runner-up placement")
	var time := r.timer
	var start := g.camera.position
	for j in 290:
		r.tick(g,1.0/60)
		if j==46: t.check(g.camera.position.distance_to(start)>1.0 and g.camera.position.is_finite(),"moving finish lens")
	t.check(r.timer==time and r.standings()[-1].finish>time,"remaining field finishes on separate clock")
	t.check(r.standings()[0].id==1 and r.standings()[1].id==0,"finished positions remain locked")
	t.tap(g,JOY_BUTTON_A)
	t.check(r.state==r.GRID and g.view.mode==1 and g.view.cabin.visible,"retry restores cockpit")
	for j in 3: t.tap(g,JOY_BUTTON_LEFT_STICK)
	r.state = r.RUN
	r.racers[0].s = r.route.total-0.2
	r.racers[0].speed = 16.0
	r.racers[0].lane = 0.0
	r._pose(r.racers[0])
	r.tick(g,0.04)
	t.check(r.state==r.FINISH and r.standings()[0].id==0,"winner celebration")

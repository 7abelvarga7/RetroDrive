extends RefCounted
const Game := preload("res://main.gd")
const Route := preload("res://racing/courses.gd")
const Scene := preload("res://main.tscn")

func verify(t: SceneTree) -> void:
	var g: Game = Scene.instantiate()
	g.testing = true
	g.family = true
	t.root.add_child(g)
	g.set_physics_process(false)
	var r := g.race
	t.check(not g.story and not g.progress.enabled and g.nearest()!=null,"independent family launch with parked vehicle")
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
	r.amount = 5
	r.laps = 1
	r.selection = 6
	var layouts := {}
	var distances := 0.0
	for i in 10:
		r.choice = i
		r._preview()
		var layout := r.route
		layouts[hash(layout.points)] = true
		distances += layout.total
		t.check(layout.total>850 and layout.at(0).distance_to(layout.at(layout.total))<0.01 and layout.dir(0).dot(Vector2.RIGHT)>0.99,"closed grid "+str(i))
		var continuity := true
		for j in layout.points.size():
			var s := j*layout.step
			if absf(layout.project(layout.at(s+1.1),s)-(s+1.1))>0.02: continuity = false
		t.check(continuity,"track seam and projection "+str(i))
		t.tap(g,JOY_BUTTON_A)
		t.check(r.racers.size()==6 and r.site.lots.size()>250 and r.site.lamps.size()>0,"venue built "+str(i))
		var start := g.riding.pos
		r.tick(g,0.5)
		t.check(start==g.riding.pos and r.timer==0,"grid held")
		if i==0:
			t.tap(g,JOY_BUTTON_LEFT_STICK)
			t.check(g.view.active,"race cockpit")
			t.tap(g,JOY_BUTTON_LEFT_STICK)
			t.tap(g,JOY_BUTTON_START)
			r.tick(g,2)
			t.check(r.state==r.PAUSE and r.countdown==2.5,"pause freezes grid")
			t.tap(g,JOY_BUTTON_A)
		for j in 6: r.tick(g,0.5)
		t.check(r.state==r.RUN,"countdown completes")
		var times: Array[float] = []
		for difficulty in 3:
			r.level = difficulty
			r._grid(g)
			r.state = r.RUN
			for j in 1300:
				for row in r.racers:
					if row.id and row.finish<=0:
						r._rival(row,0.15)
						if row.s>=layout.total: row.finish = (j+1)*0.15
				if r.racers[1].finish>0: break
			times.append(r.racers[1].finish)
		t.check(times[2]>0 and times[2]<times[1] and times[1]<times[0],"faster rivals at higher skill "+str(i))
		r.racers[0].s = layout.total-0.2
		g.riding.pos = layout.at(layout.total-0.2)
		g.riding.velocity = Vector2.RIGHT*12
		r.tick(g,0.04)
		t.check(r.state==r.FINISH and r.record>0,"timed finish")
		t.tap(g,JOY_BUTTON_B)
		t.check(g.pos==position and g.cars.size()==fleet and g.riding==original and g.daylight.seconds==time and original.visible,"world restored")
	t.check(layouts.size()==10,"unique circuit layouts")
	print("Grand Prix: 10 venues, ",roundi(distances)," metres, three pace levels")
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
		t.tap(g,JOY_BUTTON_START)
		t.tap(g,JOY_BUTTON_X)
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
	g.free()

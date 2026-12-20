extends "res://tests/headquarters.gd"

func shots() -> void:
	var guide := preload("res://arcade/shot_guide.gd").new()
	var speeds := PackedFloat32Array()
	var step := Car.Profile.STEP
	for kind in 5:
		var b := Orb.new(kind,Vector3.ZERO)
		var c := Car.new()
		c.spawn(Vector3(0,0,14))
		c.v = Vector3.FORWARD*35
		c.gas = 1
		guide.project(c,b,80,96,42,c.p)
		check(guide.contact_tick>0 and not guide.path.is_empty(),"preview "+Orb.NAMES[kind])
		check(b.last<0 and b.v.is_zero_approx() and c.p.z==14 and c.v.z== -35,"guide leaves match untouched")
		for i in guide.TICKS:
			c.step(step,80,96,42)
			b.step(step,80,96,42,c)
			if b.last==0:
				check(guide.contact_tick==i+1 and guide.strike.distance_to(b.v)<0.001,"preview matches hit")
				break
		check(b.last==0 and b.v.z<0 and absf(b.v.x)<0.001,"centred hit")
		for v in speeds: check(absf(v-b.v.z)>0.1,"unique shot speed")
		speeds.append(b.v.z)
		print(Orb.NAMES[kind]," strike ",b.v," spin ",b.spin)
		var duel := Match.new(Match.DUEL,9,0,kind)
		check(duel.ball().kind==kind and duel.ball().goals,"choose in duel")
		check(Match.new(Match.RELAY,9,0,kind).ball().kind==Orb.CORE,"fixed challenge")
	var pulse := Orb.new(0,Vector3(0,12,0))
	pulse.v = Vector3(12,-10,0)
	pulse.reflect(Vector3.UP,0)
	check(absf(pulse.v.y-6)<0.001 and pulse.v.x<12 and pulse.spin.z<0,"pulse bounce and grip")
	pulse.reset(Vector3(0,pulse.radius,0))
	for i in 240: pulse.step(step,80,96,42)
	check(pulse.v.length()<0.001 and absf(pulse.p.y-pulse.radius)<0.0001 and pulse.exhausted==0,"no resting chatter")
	pulse.reset(Vector3(0,20,0),Vector3.RIGHT*23)
	for i in 120: pulse.step(step,80,96,42)
	check(absf(pulse.v.x-23*exp(-0.03056))<0.002 and absf(pulse.v.y+13.44)<0.04,"drag and gravity")
	var left := Vector3.ZERO
	for side in [-1,1]:
		var c := Car.new()
		c.spawn(Vector3(0,0,12))
		c.v = Vector3.FORWARD*32
		pulse.reset(Vector3(side*1.35,0,0))
		guide.project(c,pulse,80,96,42,c.p)
		check(guide.contact_tick>0 and guide.strike.x*side>0,"corner aims toward contact")
		if side<0: left = guide.strike
		else: check(guide.strike.distance_to(Vector3(-left.x,left.y,left.z))<0.001,"mirror accuracy")
		pulse.p.x = side*6.0
		guide.project(c,pulse,80,96,42,c.p)
		check(guide.path.is_empty(),"no false hit for miss")

# Replay two Windows layouts where the axis normally assigned to looking
# left/right reports a trigger instead. Exercise real menu and input routing.
func pedal_setup() -> void:
	var layout := g.pad.layout
	var previous := layout.path
	layout.path = "user://test-pedals-%d.cfg"%Time.get_ticks_usec()
	var controls := preload("res://simulation/afterburn/controls.gd").new()
	key(KEY_F12)
	if g.home.book: key(KEY_ESCAPE)
	for split in [true,false]:
		var rest := -1.0 if split else 0.0
		var center := 0.5 if split else 0.0
		if split: key(KEY_F7)
		else: tap(JOY_BUTTON_RIGHT_SHOULDER)
		check(g.home.active and layout.configuring(),"LT setup opens from HQ")
		if not layout.configuring(): break
		axis(JOY_AXIS_RIGHT_X,rest)
		axis(JOY_AXIS_TRIGGER_LEFT,center)
		tap(JOY_BUTTON_A)
		axis(JOY_AXIS_RIGHT_X,1)
		axis(JOY_AXIS_RIGHT_X,rest)
		if split:
			axis(JOY_AXIS_TRIGGER_RIGHT,1)
			axis(JOY_AXIS_TRIGGER_RIGHT,0)
		else:
			axis(JOY_AXIS_RIGHT_X,-1)
			axis(JOY_AXIS_RIGHT_X,0)
		axis(JOY_AXIS_RIGHT_Y,1)
		axis(JOY_AXIS_RIGHT_Y,0)
		axis(JOY_AXIS_TRIGGER_LEFT,1)
		axis(JOY_AXIS_TRIGGER_LEFT,center)
		check(not layout.configuring() and not layout.failed and g.home.active,"saved pedals without launching a menu item")
		g._connection_changed(6,false)
		axis(JOY_AXIS_RIGHT_X,1)
		axis(JOY_AXIS_TRIGGER_LEFT,center)
		check(g.pad.movement(true).y>0.99 and g.pad.stick(true).is_zero_approx(),"LT on look axis survives reconnect")
		for shore in [false,true]:
			var frame := controls.consume(0,g.pad.axes,shore,true)
			check(frame.gas< -0.99 and frame.look.is_zero_approx(),"brake without camera input in both handling modes")
		axis(JOY_AXIS_RIGHT_Y,1)
		check(g.pad.stick(true).x>0.99 and g.pad.trigger(false)>0.99,"look independently with LT held")
		axis(JOY_AXIS_RIGHT_Y,0)
		axis(JOY_AXIS_RIGHT_X,rest)
		check(g.pad.movement(true).is_zero_approx() and g.pad.stick(true).is_zero_approx(),"resting pedal cannot pan the camera")
		if split: axis(JOY_AXIS_TRIGGER_RIGHT,1)
		else: axis(JOY_AXIS_RIGHT_X,-1)
		check(g.pad.movement(true).y< -0.99 and g.pad.stick(true).is_zero_approx(),"RT independent of look after remapping")
		if split: axis(JOY_AXIS_TRIGGER_RIGHT,0)
		else: axis(JOY_AXIS_RIGHT_X,0)
		layout.restore_default()
		g.pad.reset(g)
	key(KEY_ESCAPE)
	key(KEY_F2)
	key(KEY_F4)
	check(layout.configuring() and g.settings.active,"street shortcut for pedals")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(not g.settings.active and not layout.configuring(),"cancel pedal setup safely")
	layout.path = previous
	g.pad.reset(g)

func verify() -> void:
	shots()
	g = preload("res://main.tscn").instantiate()
	g.testing = true
	g.family = true
	root.add_child(g)
	g.set_physics_process(false)
	g.hud.font = font
	g.Language.selected = 0
	var a := g.arcade
	var d := g.tour_drive
	var h := g.home
	pedal_setup()
	var road_car := g.nearest()
	tap(JOY_BUTTON_Y)
	check(g.riding==road_car and g.pad.layout.preset=="NOVA LITE / XINPUT","Nova default Y")
	var mirror := InputEventJoypadButton.new()
	mirror.device = 7
	mirror.button_index = JOY_BUTTON_Y
	mirror.pressed = true
	g._input(mirror)
	mirror.pressed = false
	g._input(mirror)
	check(g.pad.device==6 and g.riding==road_car,"duplicate pad stays in car")
	axis(JOY_AXIS_TRIGGER_RIGHT,0.82)
	g.pad.quarantine()
	axis(JOY_AXIS_LEFT_X,0.17)
	axis(JOY_AXIS_RIGHT_X,0.18)
	for i in 12: g.pad.tick(g,1.0/60)
	check(g.pad.movement(true).y< -0.75 and g.pad.movement(true).x>0,"held pedal and fine steering")
	axis(JOY_AXIS_TRIGGER_LEFT,1)
	check(g.pad.movement(true).y==1 and g.pad.stick(true).is_zero_approx(),"LT cannot orbit")
	var inputs := preload("res://simulation/afterburn/controls.gd").new()
	inputs.clear(g.pad.axes)
	check(inputs.consume(0,g.pad.axes).gas== -1,"held LT after resume")
	axis(JOY_AXIS_TRIGGER_LEFT,0)
	check(inputs.consume(1,g.pad.axes).gas>0.75,"RT without resqueeze")
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	axis(JOY_AXIS_LEFT_X,0)
	axis(JOY_AXIS_RIGHT_X,0)
	tap(JOY_BUTTON_Y)
	check(not g.riding,"Nova exit")
	a.open(g)
	a.choice = Match.DUEL
	var base_key := a._key()
	var level := a.level
	for i in 5:
		tap(JOY_BUTTON_START)
		check(a.state==a.HUB and a.kind==(i+1)%5 and a.level==level,"controller ball menu")
		check((a._key()==base_key)==(i==4),"separate records")
	key(KEY_T)
	a.leave(g)
	a.open(g)
	check(a.kind==Orb.FOAM,"persist ball")
	a.leave(g)
	key(KEY_F12)
	tap(JOY_BUTTON_LEFT_STICK)
	check(d.ready(g) and g.stream.venue_id==0 and g.riding.shore_setup and g.view.mode==2,"drive from HQ")
	if not d.ready(g):
		quit(1)
		return
	axis(JOY_AXIS_TRIGGER_RIGHT,1)
	g._connection_changed(7,false)
	check(d.ready(g),"secondary pad disconnect leaves driving active")
	g._connection_changed(6,false)
	var parked := g.pos
	for i in 12: g._physics_process(1.0/60)
	check(g.settings.active and g.pos==parked and not g.pad.active,"primary pad disconnect pauses Tour Drive")
	g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(g.settings.active,"focus loss cannot unpause a disconnected driver")
	key(KEY_ESCAPE)
	check(d.ready(g),"resume from input loss")
	var before := g.pos
	axis(JOY_AXIS_TRIGGER_RIGHT,1)
	button(JOY_BUTTON_B)
	for i in 78: g._physics_process(1.0/60)
	check(d.rocket.v.length()>30 and d.rocket.fuel<75 and g.pos.distance_to(before)>21,"boost through line")
	check(g.hot.active and d.flow.sector==0,"live flow")
	check(d.flow.ball and d.flow.ball.kind==Orb.FOAM,"saved ball on the road")
	tap(JOY_BUTTON_DPAD_LEFT)
	check(d.flow.ball.kind==Orb.CORE and d.stop==0,"fresh road serve")
	key(KEY_T)
	key(KEY_T)
	key(KEY_T)
	check(d.flow.ball.kind==Orb.PULSE,"cycle back to pulse")
	button(JOY_BUTTON_B,false)
	button(JOY_BUTTON_A)
	for i in 12: g._physics_process(1.0/60)
	check(g.riding.altitude>1 and not d.rocket.grounded,"street jump")
	button(JOY_BUTTON_A,false)
	axis(JOY_AXIS_LEFT_X,1)
	tap(JOY_BUTTON_A)
	g._physics_process(1.0/60)
	check(d.rocket.flip>0 and d.rocket.v.z>1,"street right dodge")
	axis(JOY_AXIS_LEFT_X,0)
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	for i in 180: g._physics_process(1.0/60)
	check(d.rocket.grounded and g.riding.altitude<0.1,"land on road")
	tap(JOY_BUTTON_DPAD_DOWN)
	check(d.near(g),"back to line")
	tap(JOY_BUTTON_DPAD_UP)
	check(a.active and h.stage==0 and a.run.rush!=null,"launch from world")
	key(KEY_ESCAPE)
	key(KEY_BACKSPACE)
	check(d.ready(g) and d.near(g) and not h.active,"back to street")
	key(KEY_F8)
	check(a.state==a.GARAGE,"same garage")
	key(KEY_E)
	key(KEY_ESCAPE)
	check(d.ready(g) and d.car.shore_setup.values[0]==1,"new vehicle")
	for i in 24:
		d.travel(g,i)
		check(d.ready(g) and d.near(g) and h.selection==i,"tour location "+str(i))
		g._physics_process(1.0/60)
		check(g.camera.transform.is_finite() and is_finite(d.car.position.y),"valid car and camera")
		if g.stream.venue_id>=0:
			for j in 8:
				g.hot.active = true
				g.hot.gates = j
				d.flow.tick(g,d.rocket,0.016)
				check(d.flow.hoop.visible and d.flow.goal.is_finite(),"gate mesh")
				if d.flow.kind==d.flow.SHOT:
					var b := d.flow.ball
					b.p = d.flow.goal-d.flow.normal*0.1
					b.v = d.flow.normal*35
					b.last = 0
					d.flow.shot(g,d.rocket,1.0/120,d.car.pos)
					check(d.flow.hit and d.flow.points>0,"swept goal")
		await process_frame
	d.travel(g,2)
	key(KEY_ENTER)
	check(g.race.site!=null and h.stage==21,"city race")
	finish_grid()
	tap(JOY_BUTTON_Y)
	check(d.ready(g) and d.stop==3 and d.near(g),"result drives to next location")
	tap(JOY_BUTTON_Y)
	check(not g.riding,"driver exit")
	g.free()
	print("Drive: ",checks," checks, ",failed," failed")
	quit(1 if failed>0 else 0)

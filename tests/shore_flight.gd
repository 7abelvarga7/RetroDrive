extends RefCounted
const Match := preload("res://arcade/round.gd")
const Controls := preload("res://simulation/afterburn/controls.gd")
const Rig := preload("res://simulation/afterburn/camera.gd")
const Car := Match.Car
const DT := Car.Profile.STEP

func run(t: SceneTree) -> void:
	_inputs(t)
	_camera(t)
	_landings(t)
	_recovery(t)

func _inputs(t: SceneTree) -> void:
	var pad := Controls.new()
	var axes := {JOY_AXIS_LEFT_X:0.575,JOY_AXIS_LEFT_Y:-1.0,JOY_AXIS_TRIGGER_RIGHT:0.525,
		JOY_AXIS_TRIGGER_LEFT:0.05,JOY_AXIS_RIGHT_X:0.8,JOY_AXIS_RIGHT_Y:-0.9}
	var c := Car.new(1)
	c.install(Car.Shore.INITIAL)
	c.spawn(Vector3.ZERO)
	var data := pad.consume(0,axes,true,true)
	pad.apply(c,data,true)
	t.check(c.stick.is_equal_approx(Vector2(0.5,-1)) and is_equal_approx(c.gas,0.5),"independent steer, pitch and pedals")
	t.check(data.look==Vector2(0.8,-0.9),"uncropped right stick")
	axes[JOY_AXIS_LEFT_X] = 0.15
	t.check(pad.consume(1,axes,true,true).raw.x==0,"pitch does not introduce stick drift")
	pad.enqueue(pad.key_action(KEY_UP),true,2,{},KEY_UP)
	pad.enqueue(pad.key_action(KEY_LEFT),true,2,{},KEY_LEFT)
	pad.enqueue(pad.key_action(KEY_A),true,2,{},KEY_A)
	pad.enqueue(pad.key_action(KEY_A),false,2,{},KEY_A)
	data = pad.consume(2,{},true,true)
	t.check(data.raw==Vector2.LEFT and data.gas==1,"arrow pedals independent of pitch, overlapping steering keys")
	pad.clear()
	pad.enqueue(Controls.JUMP,true,3,{},-1)
	pad.enqueue(Controls.JUMP,true,3,{},KEY_SPACE)
	pad.enqueue(Controls.JUMP,false,3,{},KEY_SPACE)
	pad.apply(c,pad.consume(3,{},true,true),true)
	t.check(c.jump,"keyboard release keeps pad hold")
	c.step(DT,50,100,30)
	pad.apply(c,pad.consume(4,{JOY_AXIS_TRIGGER_RIGHT:1.0},true,true),true)
	for i in 12: c.step(DT,50,100,30)
	t.check(c.v.z==0 and c.v.y>6.2,"air throttle alone adds no thrust")
	pad.clear()
	var cfg := ConfigFile.new()
	var old := Controls.PAD.duplicate()
	old[Controls.REAR] = JOY_BUTTON_RIGHT_STICK
	old[Controls.CAR_RESET] = JOY_BUTTON_DPAD_UP
	old[Controls.BALL_RESET] = JOY_BUTTON_DPAD_DOWN
	var keys := Controls.KEYS.duplicate()
	keys[Controls.REAR] = KEY_C
	cfg.set_value("precision","version",2)
	cfg.set_value("precision","keys",keys)
	cfg.set_value("precision","pad",old)
	pad.load_prefs(cfg)
	t.check(pad.keys[Controls.REAR]==KEY_V and pad.key_action(KEY_C)==Controls.RIGHT_ROLL,"legacy keyboard migration")
	t.check(pad.pad[Controls.CAR_RESET]==JOY_BUTTON_RIGHT_STICK and pad.pad[Controls.REAR]==JOY_BUTTON_DPAD_DOWN,"legacy controller migration")
	pad.bind(Controls.REAR,JOY_BUTTON_A,true)
	pad.bind(Controls.REAR,KEY_C,false)
	pad.save(cfg)
	var reloaded := Controls.new()
	reloaded.load_prefs(cfg)
	t.check(pad.keys==reloaded.keys and pad.pad==reloaded.pad,"custom mappings survive reload")

func _camera(t: SceneTree) -> void:
	var cam := Camera3D.new()
	t.root.add_child(cam)
	var c := Car.new(1)
	var rig := Rig.new()
	rig.options = Controls.new().options
	var dt := 1.0/60
	for model in [3,8,9]:
		var data := Car.Shore.INITIAL.duplicate()
		data[0] = model
		c.install(data)
		c.spawn(Vector3.ZERO)
		var pose := Transform3D(c.frame,c.p)
		var focus := c.p+Vector3.UP*(1.02 if model==9 else 0.9)
		var distance := 7.5 if model==3 else (5.7 if model==8 else 6.5)
		var height := 3.6 if model==3 else (2.55 if model==8 else 2.95)
		rig.rear = false
		rig.update(cam,c,pose,Vector3.ZERO,false,Vector2.ZERO,0,true,0)
		t.check(cam.position.distance_to(focus+Vector3(0,height,distance))<0.0001,"chase offset "+str(model))
		t.check((-cam.basis.z).dot(cam.position.direction_to(focus+2*Vector3.FORWARD))>0.99999,"look ahead")
		c.v = Vector3.FORWARD*25
		c.boosting = true
		rig.update(cam,c,pose,Vector3.ZERO,false,Vector2(1,-1),dt,false,0)
		var pace := 0.5*(1-exp(-4*dt))
		var vfov := 65+(8*pace+4)*(1-exp(-5*dt))
		var actual := rad_to_deg(2*atan(tan(deg_to_rad(cam.fov)*0.5)*9/16))
		t.check(absf(actual-vfov)<0.0001 and absf(rig.pace-pace)<0.00001,"speed and boost lens")
		t.check(absf(rig.yaw-2.5*dt*(1-exp(-7*dt)))<0.00001 and absf(rig.orbit.y-1.8*dt)<0.00001,"orbit enters yaw damper")
		pose.basis = Basis(Vector3.RIGHT,PI)
		rig.rear = true
		for i in 90: rig.update(cam,c,pose,Vector3.ZERO,false,Vector2.ZERO,dt,false,0)
		t.check(rig.heading==Vector3.FORWARD and absf(absf(rig.yaw)-PI)<0.001,"rear hold through inversion without accumulating orbit")
		c.boosting = false
		c.v = Vector3.ZERO
		rig.rear = false
		rig.update(cam,c,Transform3D.IDENTITY,Vector3.ZERO,false,Vector2.ZERO,0,true,0)
		t.check(rig.pace==0 and rig.reverse_mix==0 and rig.yaw==0,"reset clears rear view, yaw and speed")
	cam.free()

func _landings(t: SceneTree) -> void:
	for body in 3:
		for shore in [false,true]:
			var c := Car.new(body)
			if shore: c.install(Car.Shore.INITIAL)
			for angle in [0.30,-0.6,0.65,1.3,2.1,PI]:
				c.spawn(Vector3.ZERO)
				c.grounded = false
				c.grace = 0
				c.frame = Basis(Vector3.RIGHT,angle)
				c.p.y = 5
				for i in 360: c.step(DT,50,100,30)
				t.check(c.grounded and c.wheels.mask==15 and absf(c.p.y-c.half.y)<0.001,"bumper landing %d %s %.2f"%[body,shore,angle])
				c.gas = 1
				for i in 30: c.step(DT,50,100,30)
				t.check(c.v.dot(c.face())>2,"drive away after recovery")
				c.gas = 0
			c.spawn(Vector3.ZERO)
			c.p = Vector3(50-c.half.y,17,0)
			c.frame = Basis(Vector3.BACK,PI/2)*Basis(Vector3.UP,PI/2)
			c.slide = true
			for i in 240: c.step(DT,50,100,30)
			t.check(c.p.y<12,"slow car releases vertical wall even under braking")
		var r := Match.new(Match.BANK,10,body)
		r.countdown = 0
		r.player.install(Car.Shore.INITIAL)
		r.player.p = r.bumpers[0]+Vector3.UP*11
		r.player.grounded = false
		for i in 530: r.step()
		t.check(r.player.grounded and r.player.p.y<1,"roll off centre of rounded post")

func _recovery(t: SceneTree) -> void:
	for id in range(1,10):
		var r := Match.new(id,15,1)
		r.player.install(Car.Shore.INITIAL)
		r.countdown = 0
		r.player.launch(4)
		r.player.p.y = 12
		var clock := r.time
		r.recover()
		t.check(r.assisted and r.time>=clock and r.score==0 and r.player.grounded and r.player.p.y<1,"recover without scoring %d"%id)
	var duel := Match.new(Match.DUEL,1,1)
	duel.countdown = 0
	duel.delay = 1
	duel.player.p.y = 10
	duel.player.launch(0)
	for i in 60: duel.step()
	t.check(duel.player.p.y<9 and duel.time==0 and duel.delay>0,"keep falling through goal banner")

extends RefCounted
# Test input through the real session. Car.new() by itself bypasses the
# saved loadout, action mapping, tick clock, camera and the garage.
const Match := preload("res://arcade/round.gd")
const Garage := preload("res://arcade/garage.gd")
const Car := Match.Car
const Orb := Match.Orb
const Shore := Car.Shore
const S := Car.Profile.S
const DT := Car.Profile.STEP

func verify(t: SceneTree,g: Node) -> void:
	_migration(t)
	_dynamics(t)
	_field(t)
	_rebounds(t)
	var a: RefCounted = g.arcade
	var cfg: String = a.config.encode_to_text()
	t.tap(JOY_BUTTON_A)
	var r: Match = a.run
	var c := r.player
	var cam: Camera3D = a.arena.cam
	var rig: RefCounted = a.arena.rig
	t.check(a.state==a.PLAY and r.full_pitch and c.body==0 and not c.shore and not a.lock,"normal Hangar launch uses Manta Precision")
	t.check(c.setup.values[Shore.CAMERA]==0 and absf(cam.fov-110)<0.001,"Precision camera at rest")
	t.button(JOY_BUTTON_A)
	var peak := 0.0
	for i in 130:
		g._physics_process(1.0/60)
		peak = maxf(peak,(c.p.y-c.half.y)/S)
		if c.grounded: break
	t.button(JOY_BUTTON_A,false)
	t.check(absf(peak-2.25)<0.02 and absf(r.time-1.715)<0.02,"controller launch height and airtime through menu")
	var rise_time := r.time
	t.axis(JOY_AXIS_TRIGGER_RIGHT,1)
	t.axis(JOY_AXIS_RIGHT_X,0.18)
	var incidental := InputEventMouseMotion.new()
	incidental.relative = Vector2(220,0)
	g._input(incidental)
	for i in 60: g._physics_process(1.0/60)
	t.check(absf(c.v.length()/S-10.01)<0.025 and absf(r.time-rise_time-1)<0.00001,"120 physics ticks per second of RT")
	t.check(rig.orbit.is_zero_approx() and absf(cam.position.x-c.p.x)<0.001 and absf(rig.yaw)<0.001,"right stick drift and mouse motion do not steer camera")
	t.check(a.arena.runner.position.distance_to(c.p-c.frame.y*c.half.y)<0.001,"current tick drawn without input lag")
	print("Afterburn menu: held %.3f m / %.3f s, one second RT %.3f m/s, residual orbit %.3f deg"%[peak,rise_time,c.v.length()/S,rad_to_deg(rig.orbit.x)])
	t.axis(JOY_AXIS_TRIGGER_RIGHT,0)
	t.axis(JOY_AXIS_RIGHT_X,1)
	for i in 32: g._physics_process(1.0/60)
	t.check(rig.orbit.x>2 and rig.orbit.x<PI,"bounded right stick swivel")
	t.axis(JOY_AXIS_RIGHT_X,0)
	for i in 15: g._physics_process(1.0/60)
	t.check(rig.orbit.is_zero_approx() and absf(cam.position.x-c.p.x)<0.001,"camera recentres within 250 ms")
	c.spawn(r.start)
	c.launch(0)
	c.p.y = 14
	for i in 30: g._physics_process(1.0/60)
	t.check(absf(c.v.y/S+3.25)<0.001,"scaled gravity after half a second")
	t.axis(JOY_AXIS_LEFT_Y,-1)
	t.tap(JOY_BUTTON_A)
	g._physics_process(1.0/60)
	t.axis(JOY_AXIS_LEFT_Y,0)
	var max_yaw := 0.0
	for i in 43:
		g._physics_process(1.0/60)
		max_yaw = maxf(max_yaw,absf(rig.yaw))
	t.check(max_yaw<0.001 and absf(cam.position.x-c.p.x)<0.001,"no sideways swivel over a front flip")
	c.spawn(r.start)
	r.ball().reset(c.p+Vector3(26,3,-14))
	t.tap(JOY_BUTTON_Y)
	for i in 34: g._physics_process(1.0/60)
	t.check(a.lock and absf(rig.yaw)>0.8 and (-cam.basis.z).dot(cam.position.direction_to(r.ball().p))>0.99,"intentional ball tracking")
	var before: float = rig.yaw
	for i in 20:
		r.ball().reset(c.p+Vector3(0.1 if i%2 else -0.1,14,0))
		g._physics_process(1.0/60)
	t.check(absf(rig.yaw-before)<0.01 and cam.transform.is_finite(),"overhead crossovers ignore tiny changes of bearing")
	t.tap(JOY_BUTTON_Y)
	for i in 42: g._physics_process(1.0/60)
	t.check(not a.lock and absf(rig.yaw)<0.001,"return to car camera")
	a.close_round(g)
	a.config.clear()
	if not cfg.is_empty(): a.config.parse(cfg)
	a.garage.load_from(a.config,true)
	a.preview()

func _migration(t: SceneTree) -> void:
	var cfg := ConfigFile.new()
	var old := Shore.INITIAL.duplicate()
	old[Shore.COLOR] = 4
	var id: String = Shore.Catalog.CARS[3][0]
	cfg.set_value("shore","current",3)
	cfg.set_value("shore",id,old)
	var garage := Garage.new()
	garage.load_from(cfg,true)
	t.check(garage.model==0 and garage.live.values[Shore.DRIVE]==0,"legacy street setup cannot select the arena handling")
	garage.select(cfg,3)
	t.check(garage.live.values.slice(1,4)==[0,0,4],"retain paint without inheriting road gravity or camera")
	garage.store_setup(cfg)
	garage.load_from(cfg)
	t.check(garage.live.values==old,"street equipment survives arena settings")
	garage.load_from(cfg,true)
	t.check(garage.model==3 and garage.live.values[Shore.CAMERA]==0,"independent saved arena car")

func _field(t: SceneTree) -> void:
	var r := Match.new(Match.DUEL,25,0)
	t.check(r.pads.size()==34 and r.player.fuel==33 and r.bot.fuel==33,"equal kickoff boost")
	r.player.spawn(r.pads[6])
	r.player.fuel = 4
	r._power(r.player)
	t.check(r.player.fuel==16 and r.recharge[6]==4,"small cell recharge")
	r.player.spawn(r.pads[0])
	r.player.fuel = 4
	r._power(r.player)
	t.check(r.player.fuel==100 and r.recharge[0]==10,"large cell recharge")
	t.check(absf(2*r.width/S-81.92)<0.01 and absf(2*r.depth/S-102.4)<0.01 and absf(r.roof/S-20.48)<0.01,"pitch scale and flight clearance")
	var b := r.ball()
	b.v = Vector3(8,-10,0)
	b.reflect(Vector3.UP,0)
	t.check(absf(b.v.y-6)<0.0001 and absf(b.v.x-5.72)<0.001 and b.spin.z<0,"rebound restitution and spin")
	b.v = Vector3(7,-10,0)
	b.spin = Vector3(0,0,-7/b.radius)
	b.reflect(Vector3.UP,0)
	t.check(absf(b.v.x-7)<0.0001,"rolling contact retains tangent speed")
	b.v = Vector3(90,-70,0)
	b.reflect(Vector3.UP,0)
	t.check(absf(b.spin.length()-6)<0.001,"Pulse spin limit")

func _dynamics(t: SceneTree) -> void:
	var c := Car.new()
	c.spawn(Vector3.ZERO)
	c.boost = true
	for i in 13:
		c.step(DT,180,180,80)
		c.boost = false
		t.check(c.boosting==(i<12),"minimum boost pulse tick "+str(i))
	t.check(absf(c.fuel-96.67)<0.01,"minimum boost cost")
	for speed: float in [0.0,23.0]:
		c.spawn(Vector3.ZERO)
		c.gas = 1
		c.stick = Vector2.RIGHT
		c.v = c.face()*speed*S
		for i in 960: c.step(DT,180,180,80)
		t.check(absf(c.v.dot(c.face())/S-12.34)<0.03,"sustained steering speed from "+str(speed))
	c.spawn(Vector3.ZERO)
	c.frame = Basis(Vector3.RIGHT,0.79)
	c.p.y = 11
	c.launch(0)
	c.stick = Vector2.ZERO
	c.gas = 0
	c.jump_tap(Vector2.UP)
	c.step(DT,180,180,80)
	t.check(absf(c.v.z/S+5.0)<0.001 and absf(c.v.y+Car.GRAVITY*DT)<0.001,"nose-up forward dodge stays horizontal")
	for i in 17: c.step(DT,180,180,80)
	var falling := c.v.y
	c.step(DT,180,180,80)
	t.check(absf(c.v.y-(falling*0.65-Car.GRAVITY*DT))<0.001,"dodge damping after 150 ms")

func _rebounds(t: SceneTree) -> void:
	var guide := preload("res://arcade/shot_guide.gd").new()
	for kind in Orb.NAMES.size():
		var b := Orb.new(kind,Vector3.ZERO)
		b.reset(Vector3(0,b.radius+0.0007,96-b.radius),Vector3.FORWARD*29)
		b.step(DT,80,96,42)
		t.check(b.exhausted==0 and b.p.z<b.prev.z-0.2,"release from floor and wall "+Orb.NAMES[kind])
		b.reset(Vector3(0,0,-91))
		var c := Car.new()
		c.spawn(Vector3(0,0,-86))
		c.gas = 1
		c.boost = true
		guide.project(c,b,80,96,42,c.p)
		t.check(guide.contact_tick>0 and guide.path.size()==10,"preview from rest "+Orb.NAMES[kind])
		if guide.path.size()!=10: continue
		for i in guide.contact_tick:
			c.step(DT,80,96,42)
			b.step(DT,80,96,42,c)
		t.check(b.last==0 and b.v.distance_to(guide.strike)<0.001,"launch prediction "+Orb.NAMES[kind])
		# Let the ball travel freely after the first strike.
		var stride := clampi(roundi(1.45/(b.v.length()*DT)),3,10)
		for j in 11*stride: b.step(DT,80,96,42)
		t.check(b.v.z>0 and b.p.distance_to(guide.path[-1])<0.001,"predicted rebound "+Orb.NAMES[kind])

extends SceneTree
# Standalone because the original 45-second story suite has a tight CI budget.
const Game := preload("res://main.gd")
const Match := preload("res://arcade/round.gd")
const Car := Match.Car
const Orb := Match.Orb
var checks := 0
var failed := 0
var g: Game

class Probe:
	extends "res://ui/type.gd"
	var messages: Array[String] = []
	var overflow: Array[String] = []
	func text(n: CanvasItem,p: Vector2,msg: String,c := CREAM,k := 1,center := false,shadow := false) -> void:
		messages.append(msg)
		var x := p.x-(3*k*msg.length() if center else 0)
		if x<0 or x+msg.length()*6*k>642 or p.y<-2 or p.y+7*k>362: overflow.append(msg)
		super.text(n,p,msg,c,k,center,shadow)

var font := Probe.new()

func check(ok: bool,reason: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(reason)

func _initialize() -> void:
	verify.call_deferred()

func key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	g._input(e)

func button(id: JoyButton,down := true) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 6
	e.button_index = id
	e.pressed = down
	g._input(e)

func tap(id: JoyButton) -> void:
	button(id)
	button(id,false)

func axis(id: JoyAxis,value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 6
	e.axis = id
	e.axis_value = value
	g._input(e)

func render(title: String) -> void:
	font.messages.clear()
	g.hud.queue_redraw()
	await process_frame
	await process_frame
	check(font.messages.has(title),"missing HUD text "+title+" in "+str(font.messages).left(160))

func chassis() -> void:
	var c := Car.new()
	c.spawn(Vector3.ZERO)
	c.gas = 1
	for i in 240: c.step(Match.STEP,50,100,35)
	check(c.v.z<-25 and c.grounded and c.travel>30,"traction and wheel travel")
	c.boost = true
	for i in 120: c.step(Match.STEP,50,120,35)
	check(c.v.z<-42 and c.fuel<70,"boost speed and drain")
	c.spawn(Vector3.ZERO)
	c.boost = false
	c.gas = 0
	c.jump = true
	c.jump_tap()
	for i in 25: c.step(Match.STEP,50,100,35)
	check(c.p.y>2 and c.v.y>8 and c.dodge>0,"variable jump")
	c.jump_tap()
	c.step(Match.STEP,50,100,35)
	check(c.v.y>14 and c.dodge==0,"neutral double jump")
	c.jump_tap()
	c.step(Match.STEP,50,100,35)
	check(not c.pressed,"triple jump blocked")
	c.spawn(Vector3.ZERO)
	c.jump_tap()
	c.stick = Vector2.ZERO
	for i in 17: c.step(Match.STEP,40,55,31)
	c.stick = Vector2(1,-1).normalized()
	c.jump_tap()
	c.step(Match.STEP,40,55,31)
	check(c.flip>0 and c.v.z<-6 and c.v.x>6,"diagonal flip")
	c.stick = Vector2.ZERO
	for i in 200: c.step(Match.STEP,40,55,31)
	check(c.grounded and c.frame.y.y>0.95 and c.flip<=0,"clean landing")
	c.spawn(Vector3(29,0,0),-PI/2)
	c.v = Vector3.RIGHT*27
	c.gas = 1
	for i in 76: c.step(Match.STEP,40,55,31)
	check(c.grounded and c.p.y>6 and c.frame.y.x < -0.99,"continuous wall ride")
	c.jump_tap()
	c.step(Match.STEP,40,55,31)
	check(not c.grounded and c.v.x< -6,"wall launch")
	c.spawn(Vector3.ZERO)
	c.jump_tap()
	c.stick = Vector2.DOWN
	c.roll = 1
	for i in 36: c.step(Match.STEP,40,55,31)
	check(c.frame.x.y< -0.25 and c.face().y>0.35,"air roll and pitch")
	var b := Orb.new(0,Vector3(0,1.92,-2.62))
	c.spawn(Vector3.ZERO)
	c.v = Vector3.FORWARD*23
	check(b.touch(c,0)>10 and b.v.y>0 and b.v.z<0,"nose hit adds loft")
	c.p = Vector3(0,6,0)
	c.v = Vector3.DOWN*6
	c.grounded = false
	c.air = 0.9
	c.dodge = 0
	b.reset(Vector3(0,3.8,0))
	b.touch(c,0)
	check(c.dodge>1 and c.reset_touch,"clean four-wheel touch earns flip reset")
	var speeds := {}
	for i in 5:
		b = Orb.new(i,Vector3(0,0,0))
		b.v = Vector3.DOWN*10
		b.step(Match.STEP,38,53,31)
		speeds[snappedf(b.v.y,0.01)] = true
	check(speeds.size()==5,"five rebound profiles")

func simulations() -> void:
	var previous := INF
	for level in range(1,26):
		var race := Match.new(Match.SPRINT,level,0)
		for j in 120*75:
			race.step()
			if race.finished: break
		check(race.finished and race.against==20,"opponent completes race "+str(level))
		check(race.time<previous and race.score==0,"progressive pace and no idle gate credit "+str(level))
		previous = race.time
		if level in [1,7,13,19,25]: print("Circuit AI ",level," in ",snappedf(race.time,0.01))
	var match1 := Match.new(Match.DUEL,25,0)
	for i in 120*75:
		match1.step()
		if match1.finished: break
	check(match1.against==3 and match1.score==0,"expert can score unassisted")
	var defense := Match.new(Match.SAVE,13,0)
	for i in 120*70:
		defense.step()
		if defense.finished: break
	check(defense.finished and not defense.won and defense.attempt==10,"keeper misses count")
	var r := Match.new(Match.DUEL,12,0)
	r.countdown = 0
	r.time = 150
	r.step()
	check(r.sudden and not r.finished,"tie enters overtime")
	r.ball().reset(Vector3(0,3,-r.depth),Vector3.FORWARD*12)
	r.step()
	check(not r.won,"partial crossing does not score")
	r.ball().reset(Vector3(0,3,-r.depth-r.ball().radius+0.03),Vector3.FORWARD*12)
	r.step()
	check(r.won,"overtime ends at next point")
	var practice := Match.new(0,1,0,0,true)
	practice.player.spawn(practice.pads[0])
	practice.player.fuel = 1
	practice.step()
	check(practice.recharge[0]>4 and practice.player.fuel>=54,"pad pickup")
	practice.player.spawn(practice.springs[0])
	practice.step()
	check(practice.player.v.y>16,"spring launch")
	var pinball := Match.new(Match.BANK,10,0)
	pinball.countdown = 0
	pinball.ball().reset(pinball.bumpers[0]+Vector3(0,1.8,3.8),Vector3.FORWARD*19)
	pinball.step()
	check(pinball.ball().v.z>19,"charged bumper rebound")
	var timed := Match.new(Match.RELAY,10,0)
	timed.countdown = 0
	timed.recover()
	check(timed.time==2 and timed.score==0,"recovery penalty")
	timed.time = 110
	timed.step()
	check(timed.finished and not timed.won,"time limit")
	var hoop := Match.new(Match.DUNK,10,0)
	hoop.countdown = 0
	hoop.ball().reset(hoop.springs[0])
	for j in 265: hoop.step()
	check(hoop.score==1,"launch pad can set up a basket")

func complete(r: Match) -> void:
	for j in 26:
		if r.finished: break
		r.countdown = 0
		r.delay = 0
		match r.mode:
			Match.DUEL:
				r.reset_serve()
				r.ball().reset(Vector3(0,3,-r.depth-r.ball().radius+0.03),Vector3.FORWARD*12)
			Match.SAVE:
				r.ball().last = 0
				r.ball().v.z = -15
			Match.RELAY: r.ball().reset(r.marks[r.score])
			Match.DUNK: r.ball().reset(Match.HOOP+Vector3.UP*0.02,Vector3.DOWN*8)
			Match.SPRINT,Match.FLIGHT: r.player.p = r.gate(r.score)
			Match.POOL: r.ball().reset(r.marks[r.selected])
			Match.SMASH,Match.BANK:
				var p := r.marks[r.cleared.find(0)]
				r.ball().reset(p,Vector3.FORWARD*19)
		r.step()
	check(r.finished and r.won and r.medal>0,"objective "+str(r.mode))

func wheels() -> void:
	var num := 0
	for kind: String in g.fleet.registry:
		if g.fleet.registry[kind].type in ["boat","plane","heli"]: continue
		var m := g.fleet.model(kind,0)
		if not m.has_meta("axles"):
			check(false,kind+" missing axles")
			continue
		var arr := m.surface_get_arrays(0)
		var front := false
		var rear := false
		for hub: Vector2 in arr[Mesh.ARRAY_TEX_UV2]:
			if hub.y>0:
				if hub.x>0: front = true
				else: rear = true
		check(front and rear,kind+" front and rear")
		num += 1
	print(num," wheel rigs")
	var test := Game.Car.new()
	test.setup(g.fleet,"talon",Vector2(70,-7),0,1)
	test.circuit = true
	test.drive(0.1,1,0.53,false)
	test.pos.y += 0.58
	test.sync()
	var state: Vector2 = test.wheel_paint.get_shader_parameter("travel_steer")
	check(state.x>0 and state.y>0,"per-car wheel travel and steering")
	test.pos.y -= 0.58
	test.sync()
	check(test.travel<0.01,"reverse unwinds")
	test.mesh = null
	test.free()

func camera_checks() -> void:
	var a := g.arcade
	var r := a.run
	var cam := a.arena.cam
	var c := r.player
	var stock := c.setup
	c.setup = Car.Shore.new()
	var start := c.p
	for p in [start,Vector3(0,8,2),Vector3(r.width-c.half.y,14,0),Vector3(0,r.roof-c.half.y,1),Vector3(0,6,r.depth-1)]:
		c.p = p
		c.frame = Basis.IDENTITY
		if p.y>25: c.frame = Basis(Vector3.FORWARD,PI)
		elif p.x>20: c.frame = Basis(Vector3.BACK,PI/2)
		elif p.y==8: c.frame = Basis(Vector3.RIGHT,PI/2)
		c.snap_pose()
		r.ball().reset(c.p+Vector3.UP*5)
		for j in 35:
			a.arena.rig.rear = j<9
			a.arena.update_scene(1.0/60,j<18,Vector2.ZERO,0)
		var clip := Car.Surface.sample(cam.position,r.width,r.roof)
		check(clip.w>=0.43 and absf(cam.position.z)<r.depth and cam.transform.is_finite(),"lens stays inside arena")
		check(not cam.is_position_behind(c.p),"car stays in front of lens")
	check(cam.keep_aspect==Camera3D.KEEP_WIDTH and cam.fov>90 and cam.fov<110,"Shore camera FOV")
	c.setup = null
	a.arena.snap = true
	a.arena.update_scene(1.0/60,false,Vector2.ZERO,0)
	c.setup = stock
	check(cam.keep_aspect==Camera3D.KEEP_WIDTH and absf(cam.fov-110)<0.01,"horizontal camera FOV")
	check(r.world.count>0,"camera casts against dedicated physics space")
	r.reset_serve()
	a.arena.snap = true

func busy_run() -> void:
	var a := g.arcade
	var timing := PackedInt32Array()
	var physics := 0
	var visual := 0
	var casts := 0
	axis(JOY_AXIS_TRIGGER_RIGHT,1)
	button(JOY_BUTTON_B)
	for frame in 900:
		axis(JOY_AXIS_LEFT_X,sin(frame*0.025)*0.77)
		if frame%124==0: tap(JOY_BUTTON_A)
		var stamp := Time.get_ticks_usec()
		g._physics_process(1.0/60)
		timing.append(Time.get_ticks_usec()-stamp)
		physics += a.training.solver_us
		visual += a.training.render_us
		casts += a.run.world.elapsed
	button(JOY_BUTTON_B,false)
	axis(JOY_AXIS_LEFT_X,0)
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	timing.sort()
	print("Headless duel 900 frames CPU us p50/p95/p99 %d/%d/%d mean solver/presentation/queries %d/%d/%d"%[timing[450],timing[855],timing[891],physics/900,visual/900,casts/900])
	check(a.training.dropped==0 and a.run.ball().exhausted==0,"busy simulation budgets")
	key(KEY_ESCAPE)
	key(KEY_R)

func verify() -> void:
	preload("res://tests/shore_flight.gd").new().run(self)
	preload("res://tests/afterburn_precision.gd").new().run(check)
	chassis()
	simulations()
	g = preload("res://main.tscn").instantiate()
	g.testing = true
	g.family = true
	root.add_child(g)
	g.set_physics_process(false)
	g.hud.font = font
	g.Language.selected = 0
	wheels()
	var old := g.pos
	var a := g.arcade
	tap(JOY_BUTTON_START)
	tap(JOY_BUTTON_BACK)
	check(a.active and a.menu() and not g.settings.active,"pause shortcut")
	await render("AFTERBURN")
	preload("res://tests/arena_response.gd").new().verify(self,g)
	await preload("res://tests/shore.gd").new().garage_ui(self,g)
	tap(JOY_BUTTON_X)
	await render("PIT SETUP")
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	tap(JOY_BUTTON_A)
	tap(JOY_BUTTON_X)
	check(a.controls.pad[0]==JOY_BUTTON_X and not a.controls.waiting,"capture pad binding")
	tap(JOY_BUTTON_A)
	tap(JOY_BUTTON_A)
	g.Language.selected = 1
	await render("BEÁLLÍTÁSOK")
	g.Language.selected = 0
	tap(JOY_BUTTON_B)
	tap(JOY_BUTTON_A)
	var c := a.run.player
	check(a.arena.cam.current and not g.scene.visible and a.view.find_world_3d()!=g.pixels.find_world_3d(),"isolated scene")
	axis(JOY_AXIS_TRIGGER_RIGHT,1)
	button(JOY_BUTTON_B)
	for i in 24: g._physics_process(1.0/60)
	check(c.boosting and c.v.z<-10 and c.travel>0,"pad throttle and boost")
	button(JOY_BUTTON_B,false)
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	button(JOY_BUTTON_A)
	for i in 9: g._physics_process(1.0/60)
	button(JOY_BUTTON_A,false)
	axis(JOY_AXIS_LEFT_Y,-1)
	tap(JOY_BUTTON_A)
	g._physics_process(1.0/60)
	check(c.flip>0,"A forward dodge")
	axis(JOY_AXIS_LEFT_Y,0)
	check(not a.lock,"Hangar starts with chase view")
	button(JOY_BUTTON_DPAD_DOWN)
	g._physics_process(Match.STEP)
	check(a.arena.rig.rear and a.arena.rig.reverse_mix>0,"D-pad down rear view")
	button(JOY_BUTTON_DPAD_DOWN,false)
	g._physics_process(Match.STEP)
	check(not a.arena.rig.rear and a.arena.rig.reverse_mix==0,"rear view release")
	tap(JOY_BUTTON_Y)
	g._physics_process(Match.STEP)
	check(a.lock,"Y ball camera")
	tap(JOY_BUTTON_Y)
	g._physics_process(Match.STEP)
	check(not a.lock,"Y camera")
	tap(JOY_BUTTON_DPAD_LEFT)
	tap(JOY_BUTTON_DPAD_RIGHT)
	g._physics_process(Match.STEP)
	check(a.run.ball().kind==1 and a.run.ball().v.y>5,"free play serves")
	tap(JOY_BUTTON_START)
	var clock := a.run.time
	g._physics_process(1.0/60)
	check(a.run.time==clock and a.state==a.PAUSED,"pause freezes flight")
	await render("THE HANGAR")
	tap(JOY_BUTTON_X)
	check(a.state==a.PLAY and a.run.time==0,"fast restart")
	key(KEY_F6)
	axis(JOY_AXIS_TRIGGER_RIGHT,1)
	for i in 128:
		if i==36: button(JOY_BUTTON_A)
		if i==46: button(JOY_BUTTON_A,false)
		if i==53: tap(JOY_BUTTON_Y)
		g._physics_process(1.0/60)
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	key(KEY_F6)
	check(a.training.samples.size()==256,"record practice ticks")
	await render("F6 REC   F7 PLAY   F8 STEP")
	# Read back the serialized tape in an isolated file, including the recorded controls.
	a.training.path = "user://test-afterburn-%d.dat"%OS.get_process_id()
	a.training.save(false)
	a.training.samples.clear()
	check(a.training.load_tape(false),"serialized practice tape")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(a.training.path))
	key(KEY_F7)
	for i in 64: g._physics_process(1.0/30)
	check(a.state==a.PAUSED and a.training.cursor==256 and a.training.error<0.0001 and a.training.mismatch==0,"60 to 30 FPS playback")
	key(KEY_F8)
	g._physics_process(1.0/60)
	check(a.tick_index==257 and a.state==a.PAUSED,"advance one tick")
	key(KEY_ESCAPE)
	g._physics_process(0.204)
	check(a.training.dropped==12 and a.accumulator<Match.STEP and a.accumulator>0,"bounded catch-up with remainder")
	key(KEY_F5)
	tap(JOY_BUTTON_RIGHT_STICK)
	tap(JOY_BUTTON_DPAD_UP)
	g._physics_process(Match.STEP)
	check(a.run.player.v.is_zero_approx() and a.run.ball().v.is_zero_approx(),"car and ball reset")
	camera_checks()
	g._connection_changed(6,false)
	check(a.state==a.PAUSED and a.controls.held==0,"disconnect clears actions")
	tap(JOY_BUTTON_A)
	tap(JOY_BUTTON_START)
	tap(JOY_BUTTON_B)
	tap(JOY_BUTTON_B)
	check(not a.active and g.scene.visible and g.camera.current and g.pos==old and g.view.factor==1,"controller return")
	check(g.settings.active,"pause restored")
	g.settings.active = false
	g.view._select(g,2)
	key(KEY_F10)
	for id in 10:
		if id: key(KEY_DOWN)
		key(KEY_E)
		key(KEY_RIGHT)
		g.Language.selected = id%2
		await render(Match.TITLES[id])
		key(KEY_ENTER)
		check(a.state==a.PLAY and a.choice==id,"start "+str(id))
		check(not a.lock,"car camera start "+str(id))
		g._physics_process(1.0/60)
		await render("TURBÓ" if id%2 else "BOOST")
		if id==Match.LAB:
			await preload("res://tests/shore.gd").new().playground(self,g)
			key(KEY_ESCAPE)
			key(KEY_BACKSPACE)
			continue
		if id==Match.DUEL: busy_run()
		complete(a.run)
		g._physics_process(1.0/60)
		check(a.state==a.RESULT and a.best>0,"result and record "+str(id))
		for i in 49: a.tick(g,1.0/60)
		await render(Match.TITLES[id])
		key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(not a.active and g.view.mode==2 and g.scene.visible and g.camera.current and g.pos==old,"return to chase")
	await preload("res://tests/apex.gd").new().verify(self,g)
	preload("res://tests/shore.gd").new().roads(self,g)
	check(font.overflow.is_empty(),"HUD overflow "+str(font.overflow).left(300))
	# Closing the window during a run must also dispose the separate venue.
	a.open(g)
	a.start(g)
	g.free()
	print("Afterburn ",checks," checks, ",failed," failures")
	quit(1 if failed else 0)

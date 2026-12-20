extends RefCounted
const Game := preload("res://main.gd")
const DT := 1.0/60

# Exercise remapping through the actual input path, including trigger
# release, a saved profile, and a different physical button for Y.
func verify(t: SceneTree,g: Game) -> void:
	var profile := g.pad.layout
	var previous := profile.path
	profile.path = "user://test-pad-%d.cfg"%Time.get_ticks_usec()
	var original_pos := g.pos
	var car := g.nearest()
	t.check(g.objective()=="MODE 2","Mode 2 name")
	t.pad_button(g,JOY_BUTTON_START,true)
	t.pad_button(g,JOY_BUTTON_START,true)
	t.check(g.settings.active,"one pause per physical press despite duplicate events")
	t.pad_button(g,JOY_BUTTON_START,false)
	t.tap(g,JOY_BUTTON_RIGHT_SHOULDER)
	t.check(g.settings.active and profile.configuring(),"controller setup shortcut")
	t.tap(g,JOY_BUTTON_START)
	t.check(g.settings.active and not profile.configuring(),"cancel setup without changing controls")
	t.pad_axis(g,JOY_AXIS_RIGHT_X,-1.0)
	t.pad_axis(g,JOY_AXIS_TRIGGER_LEFT,0.5)
	t.press(g,KEY_F2)
	for id in [JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_A,JOY_BUTTON_B]:
		t.tap(g,id)
	for row in [[JOY_AXIS_RIGHT_X,1.0,-1.0],[JOY_AXIS_TRIGGER_RIGHT,1.0,0.0],[JOY_AXIS_RIGHT_Y,1.0,0.0],
			[JOY_AXIS_TRIGGER_LEFT,0.0,0.5],[JOY_AXIS_LEFT_X,1.0,0.0],[JOY_AXIS_LEFT_Y,1.0,0.0]]:
		t.pad_axis(g,row[0],row[1])
		t.pad_axis(g,row[0],row[2])
	t.check(profile.step==10 and not profile.failed and FileAccess.file_exists(profile.path),"learn alternate axes")
	t.tap(g,JOY_BUTTON_A)
	t.tap(g,JOY_BUTTON_B)
	g._connection_changed(6,false)
	profile.bindings = {}
	t.tap(g,JOY_BUTTON_X)
	t.check(g.riding==car and profile.bindings.size()==10,"physical Y enters with reloaded bindings")
	t.tap(g,JOY_BUTTON_LEFT_STICK)
	var start_yaw := g.view.yaw
	t.pad_axis(g,JOY_AXIS_RIGHT_X,1)
	t.pad_axis(g,JOY_AXIS_TRIGGER_RIGHT,1)
	t.check(g.pad.movement(true).y>0.99 and g.pad.stick(true).is_zero_approx(),"LT wins without any camera input")
	car.velocity = car.forward()*2.2
	for i in 32:
		car.drive(DT,-g.pad.movement(true).y,0,false)
		g.view.look(g,DT)
		g.follow(DT)
	t.check(car.velocity.dot(car.forward())<0 and is_equal_approx(g.view.yaw,start_yaw),"physical LT brakes through zero into reverse")
	g.view.relative_yaw = 2.85
	g.view.pitch = -0.5
	car.velocity = -car.forward()*12
	for i in 180: g.view.look(g,DT)
	t.check(is_equal_approx(g.view.relative_yaw,2.85) and is_equal_approx(g.view.pitch,-0.5),"reversing keeps the selected camera angle")
	car.velocity = car.forward()*12
	for i in 180: g.view.look(g,DT)
	t.check(absf(g.view.relative_yaw)<0.01,"forward travel still recentres")
	car.velocity = Vector2.ZERO
	t.pad_axis(g,JOY_AXIS_RIGHT_X,-1)
	t.check(g.pad.movement(true).y< -0.99,"independent accelerator")
	t.pad_axis(g,JOY_AXIS_TRIGGER_RIGHT,0)
	t.pad_axis(g,JOY_AXIS_LEFT_X,0.07)
	t.pad_axis(g,JOY_AXIS_LEFT_Y,0.95)
	t.check(g.pad.movement(true).is_zero_approx(),"no steering drift or unwanted reverse on vertical stick travel")
	t.pad_axis(g,JOY_AXIS_LEFT_Y,0)
	t.pad_axis(g,JOY_AXIS_LEFT_X,0)
	t.pad_axis(g,JOY_AXIS_TRIGGER_RIGHT,0.75)
	t.pad_axis(g,JOY_AXIS_RIGHT_Y,0.9)
	g.pad.quarantine()
	g.pad.quarantine()
	t.pad_axis(g,JOY_AXIS_RIGHT_Y,0.12)
	t.pad_axis(g,JOY_AXIS_RIGHT_Y,0.8)
	for i in 12: g.pad.tick(g,DT)
	t.check(g.pad.trigger(true)>0.7 and g.pad.stick(true).x>0.6,"held RT and recentered camera survive two menu transitions")
	t.pad_axis(g,JOY_AXIS_TRIGGER_RIGHT,0)
	t.pad_axis(g,JOY_AXIS_RIGHT_Y,1)
	t.pad_axis(g,JOY_AXIS_TRIGGER_LEFT,0)
	for i in 64:
		g.view.look(g,DT)
		g.follow(DT)
	t.check(g.view.forward().dot(car.forward())< -0.7 and g.view.pitch< -0.5 and g.pad.movement(true).is_zero_approx(),"turn beyond shoulder via physical RS without moving")
	t.pad_axis(g,JOY_AXIS_RIGHT_Y,0)
	t.pad_axis(g,JOY_AXIS_TRIGGER_LEFT,0.5)
	for mode in [2,3]:
		t.tap(g,JOY_BUTTON_LEFT_STICK)
		t.pad_axis(g,JOY_AXIS_RIGHT_Y,-1)
		for i in 22:
			g.view.look(g,DT)
			g.follow(DT)
		t.check(g.view.mode==mode and g.view.relative_yaw>0.85 and g.pad.movement(true).is_zero_approx(),"chase orbit %d"%mode)
		t.pad_axis(g,JOY_AXIS_RIGHT_Y,0)
	t.tap(g,JOY_BUTTON_LEFT_STICK)
	car.velocity = Vector2.ZERO
	t.tap(g,JOY_BUTTON_X)
	t.check(not g.riding and g.nearest()==car,"physical Y exits after remapping")
	t.tap(g,JOY_BUTTON_X)
	t.check(g.riding==car,"repeat vehicle entry")
	if g.riding: g.leave()
	profile.restore_default()
	DirAccess.remove_absolute(profile.path)
	profile.path = previous
	g._connection_changed(6,false)
	g.pos = original_pos
	car.pilot = "traffic"
	car.velocity = Vector2.RIGHT*4
	t.check(g.nearest()!=car,"moving traffic does not take priority")
	car.velocity = Vector2.ZERO
	var walkers := g.traffic.walkers.size()
	t.tap(g,JOY_BUTTON_Y)
	t.check(g.riding==car and g.traffic.walkers.size()==walkers and not g.wanted.stars,"stationary traffic transfers peacefully")
	if g.riding: g.leave()
	g.pos = original_pos
	g.focus = g.ground(g.pos)
	g.follow(0)
	g.pad.reset(g)

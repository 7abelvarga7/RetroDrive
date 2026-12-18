extends RefCounted
const Route := preload("res://racing/courses.gd")
const D := Route.Design
const Car := preload("res://simulation/car.gd")

func verify(t: SceneTree,g: Node) -> void:
	var r: RefCounted = g.race
	var design := D.new()
	var shapes := {}
	for i in D.THEMES.size():
		design.preset(i)
		var fresh := D.new()
		t.check(fresh.unpack(design.pack()) and fresh.pack()==design.pack(),"template round trip "+str(i))
		var frame := fresh.grid_frame()
		var valid := true
		for point in fresh.plan():
			var cell := frame*point
			if cell.x< -0.01 or cell.x>19.01 or cell.y< -0.01 or cell.y>11.01: valid = false
		t.check(valid,"editor map is inverse of generated grid")
		var course := Route.new()
		course.construct(fresh)
		var stable := true
		for j in course.points.size():
			if absf(course.levels[j]-course.levels[j-1])>course.step*0.221: stable = false
		shapes[hash(course.points)] = true
		t.check(stable and course.total>2000 and course.dir(0).x>0.999 and course.districts.starts.size()>=8,"driveable template "+str(i))
		t.check(course.conditions.ramps.is_empty()!=fresh.ramps,"template ramp selection "+str(i))
	t.check(shapes.size()==D.THEMES.size(),"distinct templates")
	t.check(not design.unpack(PackedInt32Array([1,0,0,1,1,0,0,165,5,160])),"crossing rejected")
	t.check(not design.unpack(PackedInt32Array([1,84,0,1,1,0,0,5,165,160])),"invalid biome rejected")
	r.choice = 0
	r.selection = 0
	r._preview()
	t.tap(g,JOY_BUTTON_Y)
	t.check(r.state==r.BUILD and r.builder.slot==0,"open builder from hub")
	t.tap(g,JOY_BUTTON_DPAD_RIGHT)
	t.check(r.builder.design.theme==1 and r.builder.design.ramps,"load Baja layout")
	r.builder._preview()
	t.check(r.builder.markers.size()>0 and r.builder.line[0]==r.builder.line[-1],"preview closes with ramp pins")
	t.tap(g,JOY_BUTTON_LEFT_SHOULDER)
	var original: PackedInt32Array = r.builder.design.pins.duplicate()
	t.tap(g,JOY_BUTTON_A)
	t.tap(g,JOY_BUTTON_DPAD_DOWN)
	t.tap(g,JOY_BUTTON_A)
	t.check(r.builder.design.pins!=original,"move a pin")
	t.tap(g,JOY_BUTTON_X)
	t.check(r.builder.design.pins==original,"undo a move")
	t.tap(g,JOY_BUTTON_Y)
	t.check(r.state==r.HUB and r.route.custom and r.route.competition and r.route.index==21 and r.selection==7,"save selects circuit and garage")
	var record_key: String = r._record_key()
	var encoded: String = r.config.encode_to_text()
	r.config.clear()
	t.check(r.config.parse(encoded)==OK,"load serialized settings")
	r._preview()
	t.check(r.route.custom and r._record_key()==record_key,"restored layout retains trial key")
	t.tap(g,JOY_BUTTON_A)
	t.check(g.atelier.active and g.atelier.kind=="offroad","open recommended car")
	t.tap(g,JOY_BUTTON_Y)
	t.check(g.atelier.draft[0]>0 and g.atelier.draft[5]<0,"rough road preset")
	g.atelier.selection = 8
	t.tap(g,JOY_BUTTON_DPAD_RIGHT)
	t.tap(g,JOY_BUTTON_A)
	t.check(not g.atelier.active and r._record_key()!=record_key,"mechanical change separates times")
	r.selection = 6
	r.amount = 2
	t.tap(g,JOY_BUTTON_A)
	t.check(r.state==r.GRID and r.racers.size()==3 and r.site.lots.size()>250,"custom scenery and rivals")
	t.check(g.riding.tune.get("wing")==1 and g.riding.trim!=null and g.riding.dynamics.aero>0.00038,"rendered wing produces downforce")
	r.state = r.RUN
	for i in 90: r.tick(g,1.0/60)
	t.check(r.racers[1].speed>1,"custom grid launch")
	r.leave(g)
	t.press(g,KEY_F7)
	r.builder.selection = 5
	t.press(g,KEY_RIGHT)
	t.press(g,KEY_SPACE)
	t.check(r.state==r.BUILD and r.builder.warning,"overwrite needs second save")
	t.press(g,KEY_ESCAPE)
	r._preview()
	t.check(not r.design.reversed,"cancel keeps prior version")
	t.press(g,KEY_F7)
	r.builder.selection = 8
	t.press(g,KEY_ENTER)
	t.check(r.builder.design.pins.is_empty(),"clear draft")
	for cell: int in [0,5,165,160]:
		r.builder.cursor = cell
		t.press(g,KEY_ENTER)
	t.press(g,KEY_SPACE)
	t.press(g,KEY_SPACE)
	t.check(r.state==r.HUB and r.route.custom and r.route.total<5000,"new layout from blank canvas")
	r.selection = 0
	t.press(g,KEY_RIGHT)
	t.check(r.choice==0,"skip empty save slots")
	t.press(g,KEY_LEFT)
	t.check(r.choice==r.user_start and r.route.custom,"return to custom circuit")
	g.atelier.config.clear()
	r.config.erase_section("builder")
	r.choice = 0
	r.model = 0
	r._preview()

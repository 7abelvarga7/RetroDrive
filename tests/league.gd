extends RefCounted

func verify(t: SceneTree,g: Node) -> void:
	var r: RefCounted = g.race
	var l: RefCounted = r.league
	var old: String = r.config.encode_to_text()
	var slot: int = r.choice
	var legacy := ConfigFile.new()
	r.config = legacy
	legacy.set_value("grid","skill",25)
	l.signin(r,0)
	t.check(r.level==199,"legacy 25 keeps its old pace")
	for choice in [1,100,199,200]:
		legacy.set_value("grid","skill200",choice)
		l.signin(r,0)
		t.check(r.level==choice-1,"retain saved casual level "+str(choice))
	l.put("skill300",267)
	l.signin(r,0)
	t.check(r.level==266,"new setting supersedes old selection")
	var ordered := true
	for i in 300:
		ordered = ordered and l.level_for(roundi(l.rating_for(i)))==i
	t.check(ordered and l.level_for(2000)==199 and l.level_for(3000)==299,"ranked scale extends without moving the old cap")
	l.put("rating",2600)
	t.check(l.skill(0)==259 and l.progress(2600)<1,"champion can progress beyond level 200")
	l.put("rating",3000)
	l.put("form0",150)
	t.check(l.skill(0)==299 and l.progress(3000)==1,"ranked caps at 300")
	r.config = ConfigFile.new()
	r.config.parse(old)
	l.open(g,r)
	r.choice = 0
	r._preview()
	r.selection = 3
	t.press(g,KEY_END)
	t.check(r.level==299,"shortcut to impossible")
	t.tap(g,JOY_BUTTON_LEFT_SHOULDER)
	t.check(r.level==291,"skip eight steps on controller")
	t.press(g,KEY_E)
	t.check(r.level==299,"skip eight steps on keyboard")
	r.amount = 0
	r.laps = 1
	r.start(g)
	r.leave(g)
	var guest: String = r._record_key()
	t.tap(g,JOY_BUTTON_RIGHT_STICK)
	t.check(r.state==r.PROFILE and not l.ranked,"ranked guest opens driver screen")
	t.tap(g,JOY_BUTTON_A)
	t.tap(g,JOY_BUTTON_A)
	t.tap(g,JOY_BUTTON_DPAD_RIGHT)
	t.tap(g,JOY_BUTTON_A)
	t.tap(g,JOY_BUTTON_Y)
	t.check(l.active==1 and l.driver(1)=="AB" and r.state==r.HUB,"gamepad creates local profile")
	t.check(l.ranked and r.amount==5 and r.level==100,"competitive matchmaking")
	t.check(not l.create(4,"Ab") and not l.create(4,"  ") and not l.create(10,"NO"),"reject duplicate and invalid names")
	var before: int = r.level
	t.press(g,KEY_LEFT)
	t.press(g,KEY_END)
	t.check(r.level==before,"ranked level locked")
	r.selection = 2
	t.press(g,KEY_LEFT)
	t.check(r.amount==5,"ranked field locked")
	r.selection = 6
	r.laps = 1
	t.tap(g,JOY_BUTTON_A)
	t.check(not l.pending,"no penalty on grid")
	for lap in 6:
		r.countdown = 0.001
		r.tick(g,0.02)
		t.check(l.pending and r.state==r.RUN,"start rated race")
		r.timer = 180.0
		var previous: int = l.points()
		var car: Dictionary = r.racers[0]
		car.s = r.route.total-0.1
		car.speed = 25.0
		car.lane = 0.0
		r._pose(car)
		if lap==5:
			for i in range(1,6): r.racers[i].finish = 145.0+i
		r.tick(g,0.02)
		t.check(r.state==r.FINISH and not l.pending and l.number("races")==lap+1,"score once on finish")
		t.check(l.points()>previous if lap<5 else l.points()<previous,"rating direction")
		if lap<5:
			var start: int = r.level
			t.tap(g,JOY_BUTTON_A)
			t.tap(g,JOY_BUTTON_A)
			t.check(r.state==r.GRID and r.level>start,"rated retry adjusts difficulty")
	t.check(l.number("wins")==5 and l.number("streak")==0 and l.results(1).size()==6,"profile stats")
	t.check(l.skill(0)>l.skill(10) and l.skill(10)==l.skill(11),"discipline form")
	t.tap(g,JOY_BUTTON_B)
	var old_rating: int = l.points()
	r.start(g)
	r.countdown = 0.001
	r.tick(g,0.02)
	t.tap(g,JOY_BUTTON_START)
	t.tap(g,JOY_BUTTON_X)
	t.check(l.points()==old_rating-50 and l.number("dnf")==1,"ranked quit once")
	t.press(g,KEY_F3)
	t.check(not l.ranked and r.amount==3 and r.level==99 and r._record_key()!=guest,"restore casual and individual record")
	var rank: int = l.points()
	r.start(g)
	r.countdown = 0.001
	r.tick(g,0.02)
	r.leave(g)
	t.check(l.points()==rank and not l.pending,"casual never changes points")
	t.press(g,KEY_F2)
	t.press(g,KEY_DOWN)
	t.press(g,KEY_ENTER)
	for ch in "ZOE":
		var e := InputEventKey.new()
		e.pressed = true
		e.unicode = ch.unicode_at(0)
		e.keycode = e.unicode as Key
		g._input(e)
	t.press(g,KEY_ENTER)
	t.check(l.active==2 and l.driver(2)=="ZOE" and l.points()==1000 and not l.number("races"),"second independent driver")
	t.press(g,KEY_F3)
	l.green(g,r)
	var text: String = r.config.encode_to_text()
	r.config.clear()
	t.check(r.config.parse(text)==OK,"load local profiles")
	l.open(g,r)
	l.open(g,r)
	t.check(l.active==2 and l.points()==950 and l.number("dnf")==1,"abandoned session counts only once")
	t.check(l.points(1)==rank,"first driver preserved")
	l.signin(r,0)
	t.check(r.level==299 and not r.amount and r._record_key()==guest,"guest choice restored")
	r.config.clear()
	r.config.parse(old)
	l.open(g,r)
	r.choice = slot
	r._preview()
	r.selection = 0
	var config_before: String = r.config.encode_to_text()
	var mode: int = g.view.mode
	t.press(g,KEY_F7)
	var b: RefCounted = r.builder
	b._preview()
	t.check(b.atlas.road and b.atlas.image!=null and b.atlas.profile.size()==225,"map and elevation strip")
	var from: int = b.design.pins[0]
	var to: int = from+1
	t.check(b.atlas.names.size()>=2,"district names on terrain")
	b.atlas.drag(b.design,0,b.design.pins[1])
	t.check(b.atlas.issue==3 and b.atlas.sketch.is_empty(),"preview flags duplicate before dropping")
	b.atlas.drag(b.design,0,to)
	t.check(not b.atlas.issue and b.atlas.sketch.size()>100 and b.design.pins[0]==from,"preview curves before committing a move")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	b.pointer(g,r,mouse,b.atlas.pin(from))
	mouse.pressed = false
	b.pointer(g,r,mouse,b.atlas.pin(to))
	t.check(b.design.pins[0]==to,"drag to move")
	t.press(g,KEY_BACKSPACE)
	t.check(b.design.pins[0]==from,"map undo")
	b.cursor = from
	t.press(g,KEY_ENTER)
	b.cursor = b.design.pins[1]
	t.press(g,KEY_ENTER)
	t.check(b.problem==3 and b.grabbed==0,"reject duplicate")
	t.press(g,KEY_ESCAPE)
	t.check(not b.problem and b.grabbed==-1,"cancel invalid drag restores map")
	t.press(g,KEY_C)
	t.check(b.design.pins[0]==to,"map redo")
	t.tap(g,JOY_BUTTON_X)
	t.tap(g,JOY_BUTTON_BACK)
	t.check(b.design.pins[0]==to,"gamepad redo")
	t.press(g,KEY_BACKSPACE)
	t.tap(g,JOY_BUTTON_RIGHT_STICK)
	t.check(b.atlas.zoom>1.0 and b.atlas.cell(b.atlas.pin(from)).distance_to(b.D.cell(from))<0.01,"zoom inverse")
	t.tap(g,JOY_BUTTON_LEFT_STICK)
	t.check(r.state==r.RUN and r.route==b.road and r.racers.size()==1,"drive current draft")
	for i in 10: r.tick(g,1.0/60)
	t.tap(g,JOY_BUTTON_B)
	t.check(r.state==r.BUILD and r.site==null and g.view.mode==mode and r.config.encode_to_text()==config_before,"draft return keeps settings and records")
	t.press(g,KEY_ESCAPE)
	t.press(g,KEY_ESCAPE)
	t.check(r.state==r.HUB,"resume chooser")

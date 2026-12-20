extends RefCounted
const School := preload("res://arcade/school.gd")
const Tour := preload("res://arcade/tour.gd")
const Rush := preload("res://arcade/rush.gd")
var tour := Tour.new()
var rush_menu := false
var lesson := 0
var pad_hints := false
const Match := preload("res://arcade/round.gd")
const Stadium := preload("res://arcade/stadium.gd")
const Board := preload("res://arcade/board.gd")
const FILE := "user://afterburn.cfg"
enum {OFF,HUB,PLAY,PAUSED,RESULT,SETUP,GARAGE}
const Shore := preload("res://simulation/afterburn/shore.gd")
var garage := preload("res://arcade/garage.gd").new()
var tape_session := false
const Controls := preload("res://simulation/afterburn/controls.gd")
var controls := Controls.new()
var training := preload("res://simulation/afterburn/training.gd").new()
var tick_index := 0
var debug := false
var view: SubViewport
var previous_filter: CanvasItem.TextureFilter
var was_paused := false
var was_muted := false
var mouse_captured := false
var was_map := false
var step_once := false
var look := Vector2.ZERO
var vibration_device := -1
var playback_controls := Controls.new()
var state := OFF
var active: bool:
	get: return state!=OFF
var board := Board.new()
var config := ConfigFile.new()
var choice := 0
var body := 0
var level := 10
var kind := 0
var clock := 0.0
var accumulator := 0.0
var result_time := 0.0
var arena: Stadium
var run: Match
var lock := true
var storage := preload("res://simulation/driver_store.gd").new()
var save_error := false
var boost_on := false
var skid := 0.0
var audio: Node
var best := 0
var badge := 0
var best_splits := PackedFloat32Array()

func menu() -> bool:
	return state in [HUB,PAUSED,RESULT,SETUP,GARAGE]

func _mouse(capture: bool) -> void:
	if DisplayServer.get_name()=="headless" or capture==mouse_captured: return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
	mouse_captured = capture

func preferences(g: Node,in_arena := false) -> void:
	if not g.testing and not storage.loaded: save_error = not storage.read(FILE,config)
	garage.slot = tour.slot
	kind = storage.number(config,"ball",str(tour.slot),0,0,Match.Orb.NAMES.size()-1)
	controls.load_prefs(config)
	garage.load_from(config,in_arena)

func road_garage(g: Node) -> void:
	open(g,true)
	if g.race.active and g.race.shore_selected() and g.race.shore_build:
		garage.live = Shore.new(g.race.shore_build.values.duplicate())
		garage.rows()
	garage.road_menu = true
	state = GARAGE
	garage.open(g)

func open(g: Node,road := false) -> void:
	if active: return
	rush_menu = false
	if not road: tour.sync_driver(g)
	lesson = 0
	pad_hints = g.pad.active
	was_paused = g.settings.active
	was_map = g.hud.map.large
	g.settings.active = false
	g.hud.map.resize_map(false)
	g.combat.wheel = false
	g._cancel_entry()
	g.view.release()
	audio = g.audio
	was_muted = audio.radio.stream_paused
	audio.radio.stream_paused = true
	audio.motor(false,0)
	preferences(g,not road)
	level = storage.number(config,"setup","skill",level,1,25)
	body = Shore.Catalog.hull(garage.model)
	choice = storage.number(config,"setup","event",choice,0,9)
	state = HUB
	preview()

func jet(g: Node,site := -1) -> void:
	if not active: open(g)
	if state!=HUB: return
	lesson = 0
	rush_menu = true
	tour.enter(g,config,site)
	body = Shore.Catalog.hull(garage.model)
	preview()

func _tour_key(g: Node,k: Key) -> void:
	match k:
		KEY_ESCAPE,KEY_BACKSPACE,KEY_F1,KEY_F10:
			tour.store(config)
			_save(g)
			rush_menu = false
		KEY_UP,KEY_W: tour.select(tour.index-1)
		KEY_DOWN,KEY_S: tour.select(tour.index+1)
		KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D:
			if Tour.RULE[tour.index]!=Tour.PARK:
				tour.pace = clampi(tour.pace+(-1 if k in [KEY_A,KEY_LEFT] else 1),1,7)
		KEY_PAGEUP,KEY_PAGEDOWN:
			tour.select(tour.index+(-5 if k==KEY_PAGEUP else 5))
		KEY_M:
			tour.store(config)
			_save(g)
			g.home.detach()
			g.home.pinned = -1
			tour.pin = tour.index
			g.life.gps = Tour.destination(tour.index)
			was_paused = false
			was_map = false
			leave(g)
		KEY_F6:
			# Take the active build to the regional grid without overwriting
			# the player's saved street preset or their ranked lineup.
			var build: Shore = garage.live
			tour.store(config)
			_save(g)
			leave(g)
			g.race.open(g)
			g.race.choice = Tour.CLUB[tour.page]
			g.race.model = g.race.GARAGE.size()
			g.race.shore_build = build
			g.race.amount = maxi(1,g.race.amount)
			g.race._preview()
		KEY_F9:
			tour.store(config)
			_save(g)
			rush_menu = false
			choice = Tour.MATCHES[tour.page]
		_: _hub_key(g,k)

func choose_ball(g: Node,which: int) -> void:
	kind = posmod(which,Match.Orb.NAMES.size())
	config.set_value("ball",str(tour.slot),kind)
	_save(g)
	if active: preview()

func _key() -> String:
	if rush_menu: return tour.key()+"-"+str(garage.model)+garage.live.key_suffix()
	var prefix := "p%d-"%tour.slot if tour.slot else ""
	if lesson: return prefix+"school-v4-%d-%d"%[lesson,body]
	if choice in [Match.LAB,Match.DUEL] and kind!=0: prefix += "b%d-"%kind
	return prefix+"v4-%d-%d-%d"%[choice,body,level if choice in [Match.DUEL,Match.SPRINT,Match.SAVE] else 0]+garage.live.key_suffix()

func preview() -> void:
	best = storage.number(config,"best",_key(),0,0,2147483647)
	var data: Variant = config.get_value("splits",_key(),PackedFloat32Array())
	best_splits = data if data is PackedFloat32Array else PackedFloat32Array()
	badge = storage.number(config,"medal",_key(),0,0,3)

func _save(g: Node) -> void:
	if not g.testing: save_error = not storage.write(FILE,config)

func _record(g: Node,value: int,medal: int) -> void:
	var high: bool = run.rush.park if run.rush else (not lesson and choice in [Match.LAB,Match.SAVE])
	if tape_session or training.playing or value==0 or (best>0 and (value<=best if high else value>=best)): return
	run.fresh = true
	best = value
	badge = medal
	config.set_value("best",_key(),best)
	config.set_value("medal",_key(),medal)
	if not run.splits.is_empty(): config.set_value("splits",_key(),run.splits)
	_save(g)

func _feedback(sound: String,volume: float,pitch: float,at: Vector3,tint: Color) -> void:
	audio.play(sound,volume,pitch)
	if tint.a>0: arena.flash(at)
	if sound in ["impact","hydraulic"]:
		arena.rig.shake = 0.045
		if vibration_device>=0 and controls.options.vibrate and state==PLAY:
			Input.start_joy_vibration(vibration_device,0.18,0.26,0.06)

func start(g: Node,tape := false,course := false) -> void:
	if not lesson: body = Shore.Catalog.hull(garage.model)
	if choice not in range(10) or body not in range(3) or kind not in range(5): return
	var next := Match.new(Match.LAB if lesson or rush_menu else choice,level,training.header.body if tape else body,training.header.ball if tape else (0 if lesson else kind),lesson!=0 or course or rush_menu)
	if tape:
		if training.header.has("shore"): next.player.install(training.header.shore)
	elif not lesson: next.player.install(garage.live.values)
	if rush_menu:
		if g.home.stage<0: tour.store(config)
		next.rush = Rush.new(next,tour)
	if lesson: next.school = School.new(lesson,next)
	if not next.player.p.is_finite() or (next.bot and not next.bot.p.is_finite()): return
	for b in next.balls:
		if not b.p.is_finite(): return
	if arena: close_round(g)
	tape_session = tape
	preview()
	if g.home.stage<0:
		config.set_value("setup","skill",level)
		config.set_value("setup","event",choice)
	garage.store_setup(config)
	_save(g)
	run = next
	g.scene.hide()
	previous_filter = g.texture_filter
	g.view._resolution(g,true)
	g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arena = Stadium.new()
	view = SubViewport.new()
	view.own_world_3d = true
	view.size = g.pixels.size
	view.msaa_3d = g.pixels.msaa_3d
	g.add_child(view)
	view.canvas_transform = g.pixels.canvas_transform
	view.add_child(arena)
	g.hud.reparent(view,false)
	arena.setup(g,run)
	run.feedback.connect(_feedback)
	accumulator = 0
	result_time = 0
	# Car view until the player explicitly requests tracking.
	lock = false
	if lesson: lock = run.ball().live
	state = PLAY
	_mouse(not g.testing)
	boost_on = false
	tick_index = 0
	look = Vector2.ZERO
	step_once = false
	training.dropped = 0
	training.status = ""
	training.frames.clear()
	controls.clear(g.pad.axes)
	arena.update_scene(0,lock,Vector2.ZERO,0)
	audio.play("ring",-17,0.87)

func close_round(g: Node) -> void:
	if not arena: return
	_mouse(false)
	if training.recording: training.save(g.testing)
	if run.rush:
		if run.rush.park: _record(g,run.rush.points,0)
	elif run.mode==Match.LAB and not run.school and not run.park: _record(g,run.best_chain,0)
	training.playing = false
	controls.clear(g.pad.axes)
	g.hud.reparent(g.pixels,false)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	audio.motor(false,0)
	g.scene.show()
	g.camera.current = true
	arena.dispose()
	arena = null
	g.remove_child(view)
	view.queue_free()
	view = null
	run = null
	state = HUB
	preview()
	g.view._resolution(g,g.view.active)
	g.texture_filter = previous_filter

func leave(g: Node) -> void:
	garage.close()
	close_round(g)
	if garage.stadium: garage.load_from(config)
	state = OFF
	audio.radio.stream_paused = was_muted
	g.settings.active = was_paused
	if was_map: g.hud.map.resize_map(true)
	g.pad.quarantine()
	g.guard_street_input()
	g.view.sync_mouse(g)
	audio = null
	g.pad.block_rt = g.pad.trigger(true)>0

func pause_game() -> void:
	if state!=PLAY: return
	controls.clear()
	accumulator = 0
	step_once = false
	state = PAUSED
	_mouse(false)
	audio.motor(false,0)


func button(g: Node,id: int,down := true) -> void:
	if down and id==JOY_BUTTON_Y and g.home.stage>=0 and state in [PAUSED,RESULT]:
		g.home.advance(g)
		return
	if down: pad_hints = true
	if controls.waiting:
		if down and id==JOY_BUTTON_START: controls.waiting = false
		elif down: controls.bind(controls.row-Controls.PREFS.size(),id,true)
		return
	if state==PLAY:
		if down and id==JOY_BUTTON_START: pause_game()
		elif down and id==JOY_BUTTON_BACK: key(g,KEY_BACKSPACE)
		elif down and id==JOY_BUTTON_LEFT_STICK and not controls.pad.has(id): key(g,KEY_F1)
		else: controls.enqueue(controls.pad.find(id),down,tick_index,g.pad.axes,-1)
		return
	if not down: return
	if state==HUB:
		if id==JOY_BUTTON_BACK:
			key(g,KEY_F1)
			return
		if not rush_menu and not lesson and choice in [Match.LAB,Match.DUEL] and id==JOY_BUTTON_START:
			key(g,KEY_T)
			return
		if rush_menu and id==JOY_BUTTON_START:
			key(g,KEY_M)
			return
		if rush_menu and id in [JOY_BUTTON_Y,JOY_BUTTON_LEFT_STICK]:
			key(g,KEY_F6 if id==JOY_BUTTON_Y else KEY_F9)
			return
	if state==RESULT and rush_menu and id==JOY_BUTTON_Y:
		key(g,KEY_N)
		return
	if g.pad.ARROWS.has(id): key(g,g.pad.ARROWS[id])
	elif state in [HUB,SETUP,GARAGE]:
		match id:
			JOY_BUTTON_A: key(g,KEY_ENTER)
			JOY_BUTTON_B,JOY_BUTTON_START: key(g,KEY_ESCAPE)
			JOY_BUTTON_LEFT_STICK: key(g,KEY_F9)
			JOY_BUTTON_RIGHT_STICK: key(g,KEY_F8)
			JOY_BUTTON_X: key(g,KEY_R if state==GARAGE else KEY_F3)
			JOY_BUTTON_Y: key(g,KEY_F4 if state==GARAGE else KEY_F2)
			JOY_BUTTON_LEFT_SHOULDER: key(g,KEY_Q)
			JOY_BUTTON_RIGHT_SHOULDER: key(g,KEY_E)
	else:
		match id:
			JOY_BUTTON_A,JOY_BUTTON_START: key(g,KEY_ENTER)
			JOY_BUTTON_B: key(g,KEY_BACKSPACE)
			JOY_BUTTON_X: key(g,KEY_R)

func input(g: Node,event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		if controls.waiting:
			if event.pressed:
				if event.keycode==KEY_ESCAPE: controls.waiting = false
				else: controls.bind(controls.row-Controls.PREFS.size(),event.physical_keycode if event.physical_keycode else event.keycode,false)
			return
		var code: int = event.physical_keycode if event.physical_keycode else event.keycode
		var action := controls.key_action(code)
		if action<0: action = controls.key_action(event.keycode)
		if state==PLAY and action>=0:
			controls.enqueue(action,event.pressed,tick_index,g.pad.axes,code)
		elif event.pressed: key(g,event.keycode)
	elif event is InputEventMouseMotion and state==PLAY and event.button_mask&MOUSE_BUTTON_MASK_MIDDLE:
		# Cursor warps on capture and incidental mouse input must not orbit.
		controls.orbit = (controls.orbit+event.relative*0.004).limit_length(1)
		controls.mouse_time = 0.12
	elif event is InputEventMouseButton:
		if state==PLAY and event.button_index==MOUSE_BUTTON_MIDDLE and not event.pressed:
			controls.mouse_time = 0
			controls.orbit = Vector2.ZERO
		elif state==GARAGE and event.pressed:
			garage.mouse(g,g.pixels.get_mouse_position()/g.view.factor,event.button_index)
		elif state==HUB and event.pressed:
			var p: Vector2 = g.pixels.get_mouse_position()/g.view.factor
			if event.button_index==MOUSE_BUTTON_WHEEL_UP: key(g,KEY_UP)
			if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: key(g,KEY_DOWN)
			if event.button_index==MOUSE_BUTTON_LEFT:
				if rush_menu:
					board.jet.click(self,g,p)
					return
				if p.y<60 and p.x>=210 and p.x<358 and not lesson: key(g,KEY_F1)
				elif p.y<60 and p.x>=510 and not lesson: key(g,KEY_F8)
				elif p.y<60 and p.x>=368: key(g,KEY_F9)
				elif lesson and p.x<252 and p.y>=62 and p.y<312:
					lesson = 1+int((p.y-62)/50)
					preview()
				elif p.x<252 and p.y>=62 and p.y<312:
					choice = int((p.y-62)/25)
					preview()
				elif not lesson and p.y>=218 and p.y<244 and p.x>464: key(g,KEY_T)
				elif p.y>=315: key(g,KEY_F3)
				elif p.y>=294: key(g,KEY_ENTER)
				elif p.y>=166 and p.y<190: key(g,KEY_LEFT if p.x<434 else KEY_RIGHT)
				elif p.y>=190 and p.y<=222: key(g,KEY_Q if p.x<434 else KEY_E)
		elif state==PLAY and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			controls.enqueue(Controls.JUMP if event.button_index==MOUSE_BUTTON_RIGHT else Controls.BOOST,event.pressed,tick_index,g.pad.axes,-2)

func _settings(g: Node,k: Key) -> void:
	var n := Controls.PREFS.size()
	var count := n+controls.keys.size()
	var row := controls.row
	match k:
		KEY_ESCAPE,KEY_BACKSPACE,KEY_F3:
			controls.save(config)
			_save(g)
			state = HUB
		KEY_UP: controls.row = posmod(row-1,count)
		KEY_DOWN: controls.row = (row+1)%count
		KEY_Q,KEY_E: controls.row = 0 if row>=n else n
		KEY_F2: g.pad.layout.start()
		KEY_LEFT,KEY_RIGHT,KEY_ENTER:
			if row>=n:
				controls.waiting = k==KEY_ENTER
				return
			var name: String = Controls.PREFS.keys()[row]
			var spec: Array = Controls.PREFS[name]
			var value: float = controls.options[name]
			var shift := -1 if k==KEY_LEFT else 1
			if spec[2]==1 and spec[1]==0: value = 1-value
			else: value = clampf(snappedf(value+shift*float(spec[3]),spec[3]),spec[1],spec[2])
			controls.options[name] = value

func key(g: Node,k: Key) -> void:
	match state:
		GARAGE: garage.key(g,k)
		SETUP: _settings(g,k)
		HUB:
			if rush_menu: _tour_key(g,k)
			elif not lesson and k==KEY_F1: jet(g)
			elif k==KEY_F9 or (lesson and k in [KEY_ESCAPE,KEY_BACKSPACE]):
				lesson = 0 if lesson else 1
				if not lesson: body = Shore.Catalog.hull(garage.model)
			elif lesson and k in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
				lesson = 1+posmod(lesson-1+(-1 if k in [KEY_UP,KEY_W] else 1),School.TITLE.size()-1)
			elif lesson and k in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:
				body = posmod(body+(-1 if k in [KEY_LEFT,KEY_A] else 1),3)
			else:
				_hub_key(g,k)
			if state!=HUB: return
			preview()
			audio.play("ui",-21)
		PLAY:
			if rush_menu and k in [KEY_F1,KEY_F6,KEY_F7]: return
			match k:
				KEY_ESCAPE,KEY_P: pause_game()
				KEY_F5: debug = not debug
				KEY_BACKSPACE:
					if run.park: run.park.reset(self)
					elif rush_menu or lesson or choice==Match.LAB: start(g)
				KEY_F1:
					if lesson or choice!=Match.LAB or tape_session or training.recording: return
					if run.park: start(g)
					else:
						_record(g,run.best_chain,0)
						start(g,false,true)
						run.park = preload("res://arcade/playground.gd").new()
						run.park.setup(self)
				KEY_F6:
					if lesson or choice!=Match.LAB or run.park: return
					if training.recording: training.save(g.testing)
					else:
						start(g)
						training.begin(run,controls.options)
					debug = true
				KEY_F7:
					if lesson or choice!=Match.LAB or run.park or training.recording: return
					debug = true
					if not training.load_tape(g.testing): return
					start(g,true)
					var prefs := ConfigFile.new()
					for name: String in training.header.options: prefs.set_value("precision",name,training.header.options[name])
					playback_controls.load_prefs(prefs)
					run.player.frame = training.header.start.basis
					run.player.p = training.header.start.origin
					run.player.snap_pose()
					run.ball().reset(training.header.serve)
					arena.rig.options = playback_controls.options
					arena.snap = true
					training.playing = true
					training.status = "PLAY"
		PAUSED:
			match k:
				KEY_ENTER,KEY_ESCAPE,KEY_P:
					controls.clear(g.pad.axes)
					state = PLAY
					_mouse(not g.testing)
				KEY_F5: debug = not debug
				KEY_F8: step_once = true; debug = true
				KEY_R:
					if run.park:
						run.park.reset(self)
						key(g,KEY_ENTER)
					else: start(g)
				KEY_BACKSPACE,KEY_F10: close_round(g)
		RESULT:
			if k in [KEY_ESCAPE,KEY_BACKSPACE]: close_round(g)
			elif g.home.stage<0 and rush_menu and k==KEY_N and result_time>0.42:
				close_round(g)
				tour.select(tour.index+1)
				preview()
			elif k in [KEY_ENTER,KEY_R] and result_time>0.42: start(g)

func _step(g: Node) -> void:
	var replaying := training.playing
	var chase: bool = run.player.setup!=null and run.player.setup.values[Shore.CAMERA]==1
	var data: Dictionary = training.samples[training.cursor].input if replaying else controls.consume(tick_index,g.pad.axes,run.player.shore!=null,chase)
	var action: int = data.pressed
	if action & (1<<Controls.CAM): lock = not lock
	arena.rig.rear = bool(data.held & (1<<Controls.REAR))
	look = data.look
	if run.rush: run.rush.actions(self,action)
	elif run.park:
		run.park.actions(self,action)
		if run.park.editing or run.park.finished: lock = false
	elif not lesson and action & (1<<Controls.CYCLE):
		if choice==Match.LAB and not tape_session:
			_record(g,run.best_chain,0)
		run.switch_ball()
		if choice==Match.LAB:
			run.best_chain = 0
			if not tape_session: choose_ball(g,run.ball().kind)
			arena.snap = true
	if lesson and action & (1<<Controls.CAR_RESET):
		start(g)
		return
	if not run.rush and not run.park and choice!=Match.LAB and action & (1<<Controls.CAR_RESET):
		if run.recovery<=0 and run.delay<=0 and run.countdown<=0:
			run.recover()
			arena.snap = true
	if not run.rush and not run.park and not lesson and choice==Match.LAB:
		if action & (1<<Controls.LOB):
			run.serve_lab()
			arena.snap = true
		if action & (1<<Controls.CAR_RESET):
			run.player.spawn(run.start)
			run.ball().contacts = 0
			run.chain = 0
			arena.snap = true
		if action & (1<<Controls.BALL_RESET):
			run.ball().reset(run.start+Vector3.FORWARD*12)
			run.chain = 0
			run.scored = false
			arena.snap = true
	var driver := playback_controls if replaying else controls
	driver.apply(run.player,data,run.countdown<0.11 and run.delay<=0)
	var was_waiting := run.delay>0
	run.step()
	if run.park:
		if run.park.tick(self) or (action & (1<<Controls.CYCLE) and run.park.custom): _save(g)
		if run.park.finished: lock = false
	if was_waiting and run.delay<=0: arena.snap = true
	if run.rush and run.rush.just_reset:
		arena.snap = true
		run.rush.just_reset = false
	if training.recording or replaying:
		training.sample(run,data,arena.cam,g.testing)
		if replaying and not training.playing:
			arena.rig.options = controls.options
			controls.clear(g.pad.axes)
			run.best_chain = 0
			run.chain = 0
			pause_game()
	tick_index += 1

func tick(g: Node,dt: float) -> void:
	clock += dt
	if state==GARAGE:
		garage.tick(g,dt)
		return
	if state in [HUB,SETUP] or (state==PAUSED and not step_once): return
	g.view._resolution(g,true)
	g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if view.size!=g.pixels.size:
		view.size = g.pixels.size
		view.canvas_transform = g.pixels.canvas_transform
	run.world.space = arena.get_world_3d().direct_space_state
	if state==RESULT:
		result_time += dt
		arena.update_scene(dt,false,Vector2.ZERO,minf(result_time,2.4))
		return
	vibration_device = g.pad.device
	var started := Time.get_ticks_usec()
	run.world.elapsed = 0
	if step_once: dt = Match.STEP
	accumulator += dt
	var available := floori((accumulator+0.0000001)/Match.STEP)
	if available>12:
		training.dropped += available-12
		accumulator -= (available-12)*Match.STEP
	for i in mini(12,available):
		accumulator = maxf(0,accumulator-Match.STEP)
		_step(g)
		if run.finished or state==PAUSED: break
	var rendered := Time.get_ticks_usec()
	training.solver_us = rendered-started
	# On the normal 60 Hz path both 120 Hz steps have finished. Rendering
	# the previous state here added a fixed tick of visible input lag.
	arena.alpha = 1.0 if state==PAUSED or run.finished or accumulator<0.000001 else clampf(accumulator/Match.STEP,0,1)
	arena.update_scene(minf(dt,0.1),lock,look,0)
	training.render_us = Time.get_ticks_usec()-rendered
	step_once = false
	var c := run.player
	if run.rush and run.rush.ready and not run.rush.stamp:
		run.rush.stamp = true
		tour.stamp(g,tour.index)
	if run.finished:
		state = RESULT
		_mouse(false)
		if run.won and not run.assisted:
			_record(g,run.record,run.medal)
			if run.rush: tour.stamp(g,Tour.FINAL if tour.index==Tour.JETS else tour.index)
			elif not lesson and Tour.MATCHES.has(choice): tour.stamp(g,Tour.AIR+Tour.MATCHES.find(choice))
		audio.motor(false,0)
		return
	if state==PAUSED: return
	audio.arena_motor(c,dt)
	if c.boosting and not boost_on: audio.play("spray",-17,1.56)
	boost_on = c.boosting
	skid -= dt
	if c.sliding and skid<=0:
		audio.play("skid",-19,1.13)
		skid = 0.27

func _hub_key(g: Node,k: Key) -> void:
	match k:
		KEY_ESCAPE,KEY_BACKSPACE,KEY_F10: leave(g); return
		KEY_F8:
			if not lesson:
				state = GARAGE
				garage.open(g)
		KEY_F3: state = SETUP; return
		KEY_F2: g.pad.layout.start(); return
		KEY_T:
			if not lesson and choice in [Match.LAB,Match.DUEL]: choose_ball(g,kind+1)
		KEY_ENTER,KEY_KP_ENTER: start(g); return
		KEY_UP,KEY_W: choice = posmod(choice-1,10)
		KEY_DOWN,KEY_S: choice = (choice+1)%10
		KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D:
			var direction := -1 if k in [KEY_LEFT,KEY_A] else 1
			if choice==Match.LAB: choose_ball(g,kind+direction)
			elif choice in [Match.DUEL,Match.SPRINT,Match.SAVE]: level = clampi(level+direction,1,25)
		KEY_Q,KEY_E:
			if lesson:
				body = posmod(body+(-1 if k==KEY_Q else 1),3)
			else:
				garage.select(config,posmod(garage.model+(-1 if k==KEY_Q else 1),Shore.Catalog.CARS.size()))
				garage.store_setup(config)
				body = Shore.Catalog.hull(garage.model)

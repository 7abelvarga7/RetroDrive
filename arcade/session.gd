extends RefCounted
const Match := preload("res://arcade/round.gd")
const Stadium := preload("res://arcade/stadium.gd")
const Board := preload("res://arcade/board.gd")
const FILE := "user://afterburn.cfg"
enum {OFF,HUB,PLAY,PAUSED,RESULT}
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
var save_error := false
var mouse_down := false
var boost_on := false
var skid := 0.0
var audio: Node
var best := 0
var badge := 0
var best_splits := PackedFloat32Array()

func menu() -> bool:
	return state in [HUB,PAUSED,RESULT]

func open(g: Node) -> void:
	g.settings.active = false
	g.hud.map.resize_map(false)
	g.combat.wheel = false
	g._cancel_entry()
	g.view.release()
	audio = g.audio
	audio.motor(false,0)
	if not g.testing and FileAccess.file_exists(FILE): config.load(FILE)
	level = clampi(int(config.get_value("setup","skill",level)),1,25)
	body = clampi(int(config.get_value("setup","body",body)),0,2)
	choice = clampi(int(config.get_value("setup","event",choice)),0,9)
	state = HUB
	preview()

func _key() -> String:
	return "%d-%d-%d"%[choice,body,level if choice in [Match.DUEL,Match.SPRINT,Match.SAVE] else 0]

func preview() -> void:
	best = maxi(0,int(config.get_value("best",_key(),0)))
	var data: Variant = config.get_value("splits",_key(),PackedFloat32Array())
	best_splits = data if data is PackedFloat32Array else PackedFloat32Array()
	badge = clampi(int(config.get_value("medal",_key(),0)),0,3)

func _save(g: Node) -> void:
	if not g.testing: save_error = config.save(FILE)!=OK

func _record(g: Node,value: int,medal: int) -> void:
	if value==0 or (best>0 and (value<=best if choice in [Match.LAB,Match.SAVE] else value>=best)): return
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

func start(g: Node) -> void:
	if arena: close_round(g)
	preview()
	config.set_value("setup","skill",level)
	config.set_value("setup","body",body)
	config.set_value("setup","event",choice)
	_save(g)
	run = Match.new(choice,level,body,kind)
	g.scene.hide()
	g.view._resolution(g,true)
	arena = Stadium.new()
	g.pixels.add_child(arena)
	arena.setup(g,run)
	run.feedback.connect(_feedback)
	accumulator = 0
	result_time = 0
	lock = choice in [Match.LAB,Match.DUEL,Match.SAVE,Match.DUNK,Match.BANK,Match.SMASH,Match.POOL]
	state = PLAY
	boost_on = false
	mouse_down = false
	arena.update_scene(0,lock,Vector2.ZERO,0)
	audio.play("ring",-17,0.87)

func close_round(g: Node) -> void:
	if not arena: return
	if run.mode==Match.LAB: _record(g,run.best_chain,0)
	audio.motor(false,0)
	g.scene.show()
	g.camera.current = true
	arena.dispose()
	arena = null
	run = null
	state = HUB
	preview()
	g.view._resolution(g,g.view.active)

func leave(g: Node) -> void:
	close_round(g)
	state = OFF
	g.view.sync_mouse(g)
	audio = null
	g.pad.block_rt = g.pad.trigger(true)>0

func pause_game() -> void:
	if state!=PLAY: return
	mouse_down = false
	state = PAUSED
	audio.motor(false,0)

func button(g: Node,id: int) -> void:
	if g.pad.ARROWS.has(id):
		if state==PLAY:
			if id==JOY_BUTTON_DPAD_UP: key(g,KEY_F)
			elif id==JOY_BUTTON_DPAD_LEFT: key(g,KEY_TAB)
		else: key(g,g.pad.ARROWS[id])
		return
	if state==HUB:
		match id:
			JOY_BUTTON_A: key(g,KEY_ENTER)
			JOY_BUTTON_B,JOY_BUTTON_START: key(g,KEY_ESCAPE)
			JOY_BUTTON_LEFT_SHOULDER: key(g,KEY_Q)
			JOY_BUTTON_RIGHT_SHOULDER: key(g,KEY_E)
	elif state==PLAY:
		match id:
			JOY_BUTTON_START: pause_game()
			JOY_BUTTON_A: key(g,KEY_J)
			JOY_BUTTON_Y: key(g,KEY_SPACE)
			JOY_BUTTON_BACK: key(g,KEY_R)
	else:
		match id:
			JOY_BUTTON_A,JOY_BUTTON_START: key(g,KEY_ENTER)
			JOY_BUTTON_B: key(g,KEY_BACKSPACE)
			JOY_BUTTON_X: key(g,KEY_R)

func input(g: Node,event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		key(g,event.keycode)
	elif event is InputEventMouseButton:
		if state==HUB and event.pressed:
			var p: Vector2 = g.pixels.get_mouse_position()/g.view.factor
			if event.button_index==MOUSE_BUTTON_WHEEL_UP: key(g,KEY_UP)
			if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: key(g,KEY_DOWN)
			if event.button_index==MOUSE_BUTTON_LEFT:
				if p.x<252 and p.y>=62 and p.y<312:
					choice = int((p.y-62)/25)
					preview()
				elif p.y>=294: key(g,KEY_ENTER)
				elif p.y>=166 and p.y<190: key(g,KEY_LEFT if p.x<434 else KEY_RIGHT)
				elif p.y>=190 and p.y<=222: key(g,KEY_Q if p.x<434 else KEY_E)
		elif state==PLAY:
			if event.button_index==MOUSE_BUTTON_RIGHT:
				mouse_down = event.pressed
				if mouse_down: key(g,KEY_J)

func key(g: Node,k: Key) -> void:
	match state:
		HUB:
			match k:
				KEY_ESCAPE,KEY_BACKSPACE,KEY_F10: leave(g); return
				KEY_ENTER,KEY_KP_ENTER: start(g); return
				KEY_UP,KEY_W: choice = posmod(choice-1,10)
				KEY_DOWN,KEY_S: choice = (choice+1)%10
				KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D:
					var direction := -1 if k in [KEY_LEFT,KEY_A] else 1
					if choice==Match.LAB: kind = posmod(kind+direction,5)
					elif choice in [Match.DUEL,Match.SPRINT,Match.SAVE]: level = clampi(level+direction,1,25)
				KEY_Q: body = posmod(body-1,3)
				KEY_E: body = (body+1)%3
			preview()
			audio.play("ui",-21)
		PLAY:
			match k:
				KEY_ESCAPE,KEY_P: pause_game()
				KEY_J:
					if run.countdown<0.11 and run.delay<=0: run.player.jump_tap()
				KEY_R:
					run.recover()
					arena.snap = true
				KEY_SPACE,KEY_C: lock = not lock
				KEY_F: run.serve_lab()
				KEY_TAB:
					run.switch_ball()
					if choice==Match.LAB: kind = run.ball().kind
		PAUSED:
			match k:
				KEY_ENTER,KEY_ESCAPE,KEY_P: state = PLAY
				KEY_R: start(g)
				KEY_BACKSPACE,KEY_F10: close_round(g)
		RESULT:
			if k in [KEY_ESCAPE,KEY_BACKSPACE]: close_round(g)
			elif k in [KEY_ENTER,KEY_R] and result_time>0.42: start(g)

func _controls(g: Node) -> void:
	var c := run.player
	var pad = g.pad
	c.stick = pad.stick() if pad.active else Vector2(g.axis(KEY_D,KEY_A),g.axis(KEY_S,KEY_W))
	c.gas = pad.trigger(true)-pad.trigger(false) if pad.active else -c.stick.y
	c.roll = float(pad.button(JOY_BUTTON_RIGHT_SHOULDER))-float(pad.button(JOY_BUTTON_LEFT_SHOULDER)) if pad.active else g.axis(KEY_E,KEY_Q)
	c.jump = pad.button(JOY_BUTTON_A) if pad.active else mouse_down or Input.is_key_pressed(KEY_J)
	c.boost = pad.button(JOY_BUTTON_B) if pad.active else Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_K)
	c.slide = pad.button(JOY_BUTTON_X) if pad.active else Input.is_key_pressed(KEY_SHIFT)

func tick(g: Node,dt: float) -> void:
	clock += dt
	if state in [HUB,PAUSED]: return
	g.view._resolution(g,true)
	if state==RESULT:
		result_time += dt
		arena.update_scene(dt,false,Vector2.ZERO,minf(result_time,2.4))
		return
	_controls(g)
	accumulator += minf(dt,0.1)
	while accumulator+0.0000001>=Match.STEP and not run.finished:
		run.step()
		accumulator -= Match.STEP
	var c := run.player
	var look: Vector2 = g.pad.stick(true) if g.pad.active else Vector2(g.axis(KEY_RIGHT,KEY_LEFT),g.axis(KEY_DOWN,KEY_UP))*0.52
	arena.update_scene(dt,lock,look,0)
	if run.finished:
		state = RESULT
		if run.won: _record(g,run.record,run.medal)
		audio.motor(false,0)
		return
	audio.motor(true,c.v.length()*0.58,"jet" if c.boosting else "motor")
	if c.boosting and not boost_on: audio.play("spray",-17,1.56)
	boost_on = c.boosting
	skid -= dt
	if c.sliding and skid<=0:
		audio.play("skid",-19,1.13)
		skid = 0.27

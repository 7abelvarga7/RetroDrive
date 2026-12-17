extends RefCounted
const Story := preload("res://orbit/serial.gd")
const Family := preload("res://orbit/family.gd")
const Yard := preload("res://orbit/yard.gd")
const Planet := preload("res://orbit/planet.gd")
const Flight := preload("res://orbit/flight.gd")
const Ship := Flight.Ship
const Parts := Ship.Parts
const Art := Ship.Art
const Props := Flight.Props
const Survey := preload("res://orbit/survey.gd")
const Encounter := preload("res://orbit/encounter.gd")
const SAVE := "user://leonida-orbit.cfg"
enum {OFF,HOME,BUILD,CHART,BRIEF,FLY,LAND,FIELD,END,FAIL,PAUSE,CHAT}
var state := OFF
var active: bool:
	get: return state!=OFF
var board := preload("res://orbit/board.gd").new()
var audio: Node
var bank: RefCounted
var paused_before := false
var map_before := false
var muted_before := false
var profile := ""
var stage: Node3D
var screen: ShaderMaterial
var cam: Camera3D
var env: Environment
var scene: Node3D
var yard: Yard
var world: Planet
var flight: Flight
var ship: Ship
var pilot: Family
var cast: Array[Family] = []
var survey: Survey
var stamps := 0
var mission: Encounter
var parts := Parts.new()
var slot := 0
var episode := 0
var chosen := 0
var page := 0
var friend := -1
var mask := 0
var ending := -1
var choice := 0
var chat := ""
var resume := OFF
var time := 0.0
var age := 0.0
var radio := 0.0
var altitude := 0.0
var lift := 0.0
var yaw := 0.0
var pitch := 0.24
var look_hold := 0.0
var face := Vector2.UP
var p := Vector2.ZERO
var speed := Vector2.ZERO
var mount := -1
var ride: Node3D
var guard := false
var field_shield: Node3D
var halo: MeshInstance3D
var hp := 100.0
var charge := 100.0
var depleted := false
var flash := 0.0
var held := {}
var pulse := false
var motion := Vector2.ZERO
var effects: Array[Dictionary] = []

func _read() -> void:
	var cfg := ConfigFile.new()
	if profile.is_empty() or cfg.load(profile)!=OK: return
	var saved: Variant = cfg.get_value("ship","parts",[])
	if saved is Array and saved.size()==parts.items.size():
		for i in saved.size():
			if saved[i] is int: parts.items[i] = clampi(saved[i],0,Parts.OPTIONS[i].size()-1)
	stamps = clampi(int(cfg.get_value("log","stamps",0)),0,(1<<30)-1)
	mask = clampi(int(cfg.get_value("log","cleared",0)),0,1023)
	chosen = clampi(int(cfg.get_value("log","pilot",0)),0,5)
	episode = clampi(int(cfg.get_value("log","episode",0)),0,9)
	ending = clampi(int(cfg.get_value("log","ending",-1)),-1,1)

func save() -> void:
	if profile.is_empty(): return
	var cfg := ConfigFile.new()
	cfg.set_value("ship","parts",parts.items)
	cfg.set_value("log","cleared",mask)
	cfg.set_value("log","stamps",stamps)
	cfg.set_value("log","pilot",chosen)
	cfg.set_value("log","episode",episode)
	cfg.set_value("log","ending",ending)
	if cfg.save(profile)!=OK: push_warning("Could not save Orbit profile")

func open(g: Node) -> void:
	if active: return
	audio = g.audio
	bank = g.fleet.catalog
	paused_before = g.settings.active
	map_before = g.hud.map.large
	g.hud.map.resize_map(false)
	g.settings.active = false
	g.combat.wheel = false
	g._cancel_entry()
	g.view.release()
	g.pad.quarantine()
	g.scene.hide()
	g.view._resolution(g,true)
	muted_before = audio.radio.stream_paused
	audio.radio.stream_paused = true
	audio.motor(false,0)
	profile = "" if g.testing else SAVE
	_read()
	stage = Node3D.new()
	g.pixels.add_child(stage)
	cam = Camera3D.new()
	cam.set_perspective(62,0.07,310)
	stage.add_child(cam)
	cam.current = true
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-54,-32,0)
	stage.add_child(sun)
	var quad := QuadMesh.new()
	quad.size = Vector2(2,2)
	screen = ShaderMaterial.new()
	screen.shader = g.ink.shader
	screen.render_priority = 100
	screen.set_shader_parameter("perspective",true)
	quad.material = screen
	var ink := Props.node(cam,quad,Vector3.FORWARD)
	ink.extra_cull_margin = 850
	_home()
	audio.play("ring",-17,1.12)

func close(g: Node) -> void:
	save()
	Planet.retire(stage)
	_clear()
	state = OFF
	stage = null
	cam = null
	bank = null
	held.clear()
	audio.motor(false,0)
	audio.radio.stream_paused = muted_before
	audio = null
	# On window close the viewport has already released its canvas.
	if not g.pixels.is_inside_tree(): return
	g.scene.show()
	g.camera.current = true
	g.view._resolution(g,g.view.active)
	g.settings.active = paused_before
	if map_before: g.hud.map.resize_map(true)
	g.pad.quarantine()
	g.guard_street_input()
	g.view.sync_mouse(g)

func _clear() -> void:
	scene = null
	yard = null
	world = null
	flight = null
	mission = null
	survey = null
	ship = null
	pilot = null
	ride = null
	halo = null
	field_shield = null
	cast.clear()
	effects.clear()

func _reset(mode: int,sky: Color) -> void:
	if scene: Planet.retire(scene)
	_clear()
	scene = Node3D.new()
	stage.add_child(scene)
	state = mode
	age = 0
	env.background_color = sky
	env.fog_enabled = false
	cam.set_perspective(62,0.07,810 if mode==FLY else 310)
	screen.set_shader_parameter("orbit_clip",Vector2(cam.near,cam.far))
	flash = 0
	radio = 0
	guard = false
	pulse = false
	altitude = 0
	lift = 0
	speed = Vector2.ZERO
	yaw = 0
	pitch = 0.24
	face = Vector2.UP
	mount = -1
	motion = Vector2.ZERO
	held.clear()

func _actor(parent: Node3D,id: int,at: Vector3) -> Family:
	var f := Family.new()
	parent.add_child(f)
	f.build(bank,id)
	f.position = at
	return f

func _craft(parent: Node3D,seated: bool) -> void:
	if ship: Planet.retire(ship)
	ship = Ship.new()
	ship.parts = parts
	parent.add_child(ship)
	ship.build()
	if seated:
		for i in 2:
			var crew := _actor(ship,chosen if i==0 else int(chosen==0),Vector3(i*1.03-0.515,0.39,0.14))
			crew.scale *= 0.67
			crew.rig.rotation.y = PI
			crew.pose(Vector2.UP,0,time,"sit")
			cast.append(crew)
	else:
		ship.position = Yard.BAY+Vector3.UP*1.65

func _home() -> void:
	_reset(HOME,Color("89cee8"))
	yard = Yard.new()
	scene.add_child(yard)
	yard.build()
	yard.opened = true
	yard.revealed = ending>=0
	yard.wrecked = ending==0
	_craft(yard,false)
	friend = -1
	for i in 6:
		var actor := _actor(yard,i,Vector3(5+i*1.64,0,6+sin(i*1.24)*0.63))
		cast.append(actor)
	pilot = cast[chosen]
	pilot.position = Vector3(9,0,11)
	if ending==1:
		for j in 9:
			Props.node(yard,Props.make(0),Vector3(14+j%3,0.6+(j/3)*1.14,3.8))
	_home_step(0,Vector2.ZERO,false)

func _tour(g: Node) -> void:
	# Session-only visitor in Mode 2. Keep the street actor and all of its
	# gameplay references intact across seats, cameras and city restarts.
	var player: Sprite3D = g.player
	var previous := -1
	if player.has_meta("tourist"):
		var guest: Family = player.get_meta("tourist")
		previous = guest.who
		player.remove_meta("tourist")
		Planet.retire(guest)
	if previous!=chosen:
		player.set_meta("tourist",_actor(player,chosen,Vector3.ZERO))
	g.view._show_actor(g,not g.view.active or g.view.mode!=1)
	_close_to_street(g)

func _close_to_street(g: Node) -> void:
	paused_before = false
	close(g)

func _switch() -> void:
	chosen = (chosen+1)%6
	var other := cast[chosen]
	var at := pilot.position
	pilot.position = other.position
	pilot = other
	pilot.position = at
	friend = -1
	audio.play("ui",-18,1.13)
	save()

func speaker() -> int:
	if state==CHAT: return friend
	return Story.LINES[episode][page][0]

func _talk(end: bool) -> void:
	_reset(END if end else BRIEF,Color("9ad4eb"))
	page = 3 if end else 0
	choice = maxi(0,ending)
	yard = Yard.new()
	scene.add_child(yard)
	yard.build()
	yard.opened = true
	for i in 6: cast.append(_actor(yard,i,Vector3(6,0,6)))
	_shot()

func _shot() -> void:
	var who := speaker()
	var next: int = Story.LINES[episode][page+1 if page in [0,3] else page-1][0]
	for f in cast:
		f.visible = f.who==who or f.who==next
		if not f.visible: continue
		var speaking := f.who==who
		f.position = Vector3(6.75 if speaking else 8.23,0,6 if speaking else 5.68)
		f.pose(Vector2(0.33 if speaking else -0.5,1),0,time,"talk" if speaking else "idle")
	var height: float = Family.SIZE[who]*1.46
	cam.fov = 46
	cam.position = Vector3(7.21+sin(age*0.56)*0.12,height+0.32,8.94)
	cam.look_at(Vector3(7.42,height-0.12,6))

func _launch() -> void:
	_reset(FLY,Color("171539"))
	flight = Flight.new()
	scene.add_child(flight)
	_craft(flight,true)
	flight.build(episode,ship)
	flight.tick(self,0,Vector2.ZERO,0,false,false,Vector2.ZERO)
	audio.play("hydraulic",-14,0.79)

func _arrive(explore := false) -> void:
	var rings := flight.salvaged if flight else 0
	_reset(LAND,Color(Planet.BIOMES[episode][0]))
	world = Planet.new()
	scene.add_child(world)
	world.configure(episode,91979+1109*episode)
	if not explore:
		mission = Encounter.new()
		mission.setup(world,world)
	p = Vector2.ZERO
	env.fog_enabled = true
	env.fog_light_color = world.sky
	env.fog_density = 0.008
	_craft(scene,explore)
	ship.position = world.at(Vector2(-6,6),46)
	pilot = _actor(scene,chosen,world.at(p))
	pilot.hide()
	field_shield = Ship.shield(scene,1.48,1.1)
	field_shield.hide()
	var marker := Art.new()
	Props.ring(marker,0.55,Props.MINT,Vector3.RIGHT,Vector3.BACK,0.047)
	halo = marker.make(scene)
	halo.hide()
	hp = 100+rings*6+(20 if chosen==4 else 0)
	charge = 100
	depleted = false
	if explore:
		state = FIELD
		survey = Survey.new()
		survey.setup(self)
	world.update(p,time,true)
	if survey: survey.tick(self,0,Vector2.ZERO,0,false,Vector2.ZERO)
	else: _landing()

func _landing() -> void:
	var k := minf(1,age/(2.75-parts.items[8]*1.12))
	ship.position = world.at(Vector2(-6,6),1.6+pow(1-k,2)*45)
	ship.rotation.y = PI*(1-smoothstep(0,1,k))
	var aim := ship.position.lerp(world.at(p,1.15),smoothstep(0.52,1,k))
	cam.position = aim+Vector3(11*(1-k),4.3+6*(1-k),10)
	cam.look_at(aim)
	if k<1: return
	state = FIELD
	age = 0
	pilot.show()
	halo.show()
	if episode in [3,4,5]: _ride([0,2,1][episode-3])
	audio.play("ring",-16,0.77)

func _ride(kind: int) -> void:
	if ride: Planet.retire(ride)
	mount = kind
	look_hold = 0
	if kind>=0: face = Vector2.UP.rotated(yaw)
	ride = Props.ride(scene,kind) if kind>=0 else null
	lift = 0
	altitude = 0
	if ride: ride.position = world.at(p,0.58)
	else: speed = speed.limit_length(6)
	audio.play("hydraulic",-18,1.3)

func pop(at: Vector3,tint: Color) -> void:
	var b := Art.new()
	for i in 12:
		var d := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12)+Vector3.UP*(0.5+0.32*sin(i*3))
		b.tube(d,d*1.22,0.067,tint,0.025,4)
	effects.append({"n":b.make(scene,at),"life":0.44,"burst":true})

func beam(start: Vector3,finish: Vector3,tint: Color) -> void:
	var b := Art.new()
	b.beam(Vector3.ZERO,finish-start,0.092,tint)
	effects.append({"n":b.make(scene,start),"life":0.16,"burst":false})
	audio.play("spray",-21,1.47)

func hit(amount: float) -> void:
	if flash>0: return
	hp -= amount
	flash = 0.47
	audio.play("impact",-14,0.8)

func _fx(dt: float) -> void:
	for i in range(effects.size()-1,-1,-1):
		var e: Dictionary = effects[i]
		e.life -= dt
		if e.life<=0:
			Planet.retire(e.n)
			effects.remove_at(i)
		elif e.burst:
			e.n.scale = Vector3.ONE*(0.41+(0.44-e.life)*6.0)
			e.n.rotation.y += dt*1.7

func _home_step(dt: float,move: Vector2,fast: bool) -> void:
	yard.tick(dt)
	var delta := move.rotated(yaw)*(9 if fast else 5)
	if delta.length_squared()>0.01: face = delta.normalized()
	for off in [Vector3(delta.x,0,0),Vector3(0,0,delta.y)]:
		var v: Vector3 = pilot.position+off*dt
		v.y = yard.floor_at(v)
		if yard.can_step(v): pilot.position = v
	pilot.pose(face,delta.length(),time)
	friend = -1
	var near := 2.64
	for f in cast:
		if f==pilot: continue
		var d := f.position.distance_to(pilot.position)
		if d<near:
			friend = f.who
			near = d
		var diff := pilot.position-f.position
		f.pose(Vector2(diff.x,diff.z) if d<5 else Vector2.DOWN,0,time,"wave" if fposmod(time+f.who*2.37,13)<1.9 else "idle")
	ship.position.y = 1.62+sin(time*2.1)*0.094
	_follow(pilot.position+Vector3.UP*1.25,5.1)

func _follow(aim: Vector3,distance: float) -> void:
	var boom := Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,-yaw)
	var goal := aim+boom*distance
	if yard:
		goal = yard.camera_limit(aim,goal)
		if goal.distance_to(aim)<0.88:
			pilot.visible = false
			goal = aim+boom*0.08
		else: pilot.visible = true
	else:
		for i in range(1,9):
			var q := aim.lerp(goal,i/8.0)
			var flat := Vector2(q.x,q.z)
			if q.y<world.height(flat)+0.55 or not flat.is_equal_approx(world.resolve(flat,0.22)):
				goal = aim.lerp(goal,maxf(0.1,(i-1)/8.0))
				break
	cam.position = goal
	cam.look_at(aim)

func _field_step(dt: float,move: Vector2,fast: bool,fire: bool) -> void:
	var axis := move.rotated(yaw)
	var rate := 9.0 if fast else 5.2
	if chosen==2: rate *= 1.17
	var accel := 38.0
	if ride:
		rate = [24.0,28.0,21.0][mount]*(1.46 if fast else 1.0)
		accel = 31 if mount==0 else 42
		if axis.length_squared()<0.01: accel = 52
	if ride:
		var forward_speed := speed.dot(face)
		var steer_rate := lerpf(2.42,1.34,minf(1,absf(forward_speed)/34))
		face = face.rotated(move.x*dt*steer_rate*(-1 if forward_speed< -0.75 else 1))
		forward_speed = move_toward(forward_speed,-move.y*rate,dt*accel)
		speed = face*forward_speed
		if look_hold<=0 and absf(forward_speed)>1:
			yaw = lerp_angle(yaw,Vector2.UP.angle_to(face),1-exp(-dt*5.25))
	else:
		speed = speed.move_toward(axis*rate,dt*accel)
		if speed.length_squared()>0.3: face = speed.normalized()
	p = world.resolve(p+speed*dt,1.08 if ride else 0.39)
	var pad := Vector2(ship.position.x,ship.position.z)
	if p.distance_to(pad)<3.7: p = pad+pad.direction_to(p)*3.7
	world.update(p,time)
	var base := 0.0
	if ride: base = [0.55,0.94,3.54][mount]
	if lift!=0 or altitude>base+0.12:
		lift -= dt*world.gravity*16.5
		altitude = maxf(base,altitude+lift*dt)
		if altitude<=base: lift = 0
	else: altitude = move_toward(altitude,base,dt*7)
	if mount>0: altitude = maxf(altitude,base+0.08*sin(time*4))
	var at := world.at(p,altitude)
	halo.position = world.at(p,0.11)
	halo.scale = Vector3.ONE*(1.9 if ride else 0.89)
	pilot.position = at
	if charge<=0: depleted = true
	if charge>=20: depleted = false
	guard = guard and not depleted
	var action := "cower" if guard else ""
	if flash>0.22: action = "hit"
	if ride:
		ride.position = at
		ride.rotation.y = atan2(face.x,face.y)
		ride.rotation.z = -move.x*0.16 if mount>0 else 0.0
		var slope := world.height(p+face)-world.height(p-face)
		ride.rotation.x = lerpf(ride.rotation.x,-clampf(atan(slope*0.5),-0.42,0.42),1-exp(-dt*12))
		if mount==0:
			for i in range(1,5): ride.get_child(i).rotate_x(speed.dot(face)*dt/0.43)
		pilot.position += Vector3.UP*0.21
		action = "sit"
	pilot.pose(face,speed.length(),time,action,0.0 if ride else altitude)
	if ride: pilot.rig.drive_pose(Vector3(0.26,0.83,0.52),mount!=0)
	if survey:
		_follow(at+Vector3.UP*1.32,8.35 if ride else 5.3)
		return
	charge = clampf(charge+dt*(-27+parts.items[6]*9 if guard else (23 if chosen==0 else 14)),0,100)
	field_shield.visible = guard
	field_shield.position = at
	field_shield.rotation.y = time
	if fire and episode in [6,8] and mission.pulse_delay<=0:
		pop(at+Vector3.UP,Props.MINT)
		if episode==6: mission.pulse_delay = 0.35
	mission.tick(self,dt,fire if episode!=2 else pulse)
	if chosen==5 and mission.pulse_delay>0 and episode in [7,9]:
		mission.pulse_delay = maxf(0,mission.pulse_delay-dt*0.31)
	cam.fov = lerpf(cam.fov,62+speed.length()*0.32,1-exp(-dt*4))
	_follow(at+Vector3.UP*1.32,8.35 if ride else 5.3)
	if mission.failed or hp<=0:
		state = FAIL
		audio.motor(false,0)
		audio.play("impact",-13,0.7)
	elif mission.finished:
		mask |= 1<<episode
		save()
		audio.play("jingle",-12)
		_talk(true)

func tick(g: Node,dt: float) -> void:
	if state in [PAUSE,FAIL]: return
	if audio:
		if state==FLY or (survey and survey.flying): audio.motor(true,ship.speed,"jet")
		elif state==LAND: audio.motor(true,12.0,"plane")
		elif state==FIELD and ride: audio.motor(true,speed.length(),"bike" if mount==0 else "jet")
		elif audio.engine.playing: audio.motor(false,0)
	time += dt
	age += dt
	radio = maxf(0,radio-dt)
	flash = maxf(0,flash-dt)
	_fx(dt)
	var pad: RefCounted = g.pad
	var move := Vector2(_axis(KEY_D,KEY_A),_axis(KEY_S,KEY_W))
	var pan := Vector2(_axis(KEY_RIGHT,KEY_LEFT),_axis(KEY_DOWN,KEY_UP))
	move = (move+pad.stick()).limit_length()
	pan += pad.stick(true)
	pan += motion*0.0024/maxf(dt,0.001)
	motion = Vector2.ZERO
	look_hold = 1.45 if pan.length_squared()>0.0025 else maxf(0,look_hold-dt)
	var fast: bool = held.has(KEY_SHIFT) or pad.button(JOY_BUTTON_B)
	var fire: bool = pulse or held.has(KEY_F) or pad.button(JOY_BUTTON_X)
	guard = held.has(KEY_CTRL) or pad.button(JOY_BUTTON_LEFT_SHOULDER)
	if state in [HOME,FIELD] and not (survey and survey.flying):
		yaw += pan.x*dt*2.45
		pitch = clampf(pitch+pan.y*dt*1.8,-0.52,1.19)
	if state==FLY or (state==FIELD and (ride or (survey and survey.flying))):
		var throttle: float = pad.trigger(false)-pad.trigger(true)
		if absf(throttle)>0.06: move.y = throttle
	if state==FIELD and survey:
		var climb := _axis(KEY_SPACE,KEY_CTRL)+float(pad.button(JOY_BUTTON_A))-float(pad.button(JOY_BUTTON_LEFT_SHOULDER))
		survey.tick(self,dt,move,clampf(climb,-1,1),fast,pan)
		if survey.flying:
			pulse = false
			return
	match state:
		HOME: _home_step(dt,move,fast)
		CHAT: cast[friend].pose(Vector2.DOWN,0,time,"talk")
		BUILD:
			yard.tick(dt)
			ship.rotation.y = age*0.55
			ship.position.y = 1.66+0.1*sin(age*2)
			cam.fov = 49
			cam.position = Vector3(19.2,3.7,6.7)
			cam.look_at(Vector3(14.24,2.1,-5))
		CHART:
			yard.tick(dt)
			ship.rotation.y = 0
		BRIEF,END: _shot()
		FLY:
			var vertical := _axis(KEY_E,KEY_Q)+float(pad.button(JOY_BUTTON_A))-float(pad.button(JOY_BUTTON_RIGHT_SHOULDER))
			flight.tick(self,dt,move,clampf(vertical,-1,1),fast,fire,pan)
			for actor in cast: actor.pose(Vector2.UP,0,time,"sit")
			if ship.hull<=0:
				audio.motor(false,0)
				state = FAIL
			elif flight.warp>=parts.transit_time(): _arrive()
		LAND:
			world.update(p,time)
			_landing()
		FIELD: _field_step(dt,move,fast,fire)
	pulse = false

func _axis(positive: Key,negative: Key) -> float:
	return float(held.has(positive))-float(held.has(negative))

func menu() -> bool:
	return state in [CHART,BUILD,BRIEF,END,FAIL,PAUSE,CHAT]

func pause_game() -> void:
	held.clear()
	pulse = false
	motion = Vector2.ZERO
	if state not in [HOME,FLY,LAND,FIELD]: return
	resume = state
	audio.motor(false,0)
	state = PAUSE

func input(g: Node,event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if not menu() and event.button_mask&MOUSE_BUTTON_MASK_RIGHT: motion += event.screen_relative
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		key(g,KEY_ENTER if menu() else KEY_F)
	elif event is InputEventKey and not event.echo:
		if event.pressed:
			if not menu(): held[event.keycode] = true
			key(g,event.keycode)
		else: held.erase(event.keycode)

func button(g: Node,id: int) -> void:
	var keys := {JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,
		JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_Y:KEY_E,JOY_BUTTON_X:KEY_F,JOY_BUTTON_RIGHT_SHOULDER:KEY_TAB}
	if state==HOME:
		keys[JOY_BUTTON_X] = KEY_B
		keys[JOY_BUTTON_Y] = KEY_M
		keys[JOY_BUTTON_LEFT_SHOULDER] = KEY_Q
	if state==FIELD: keys[JOY_BUTTON_A] = KEY_SPACE
	if state==FLY: keys[JOY_BUTTON_Y] = KEY_TAB
	if not menu() and id==JOY_BUTTON_B: return
	if keys.has(id): key(g,keys[id])

func _home_interact() -> void:
	var pos := pilot.position
	if friend>=0:
		state = CHAT
		chat = Story.CHAT[friend][Story.Lang.selected]
	elif pos.y< -5:
		pilot.position = Vector3(23,0,-10)
	elif pos.distance_to(Yard.LIFT)<3:
		yard.revealed = true
		pilot.position = Vector3(23,-12,-15)
	elif pos.distance_to(Yard.PLAZA)<6:
		yard.wrecked = not yard.wrecked
	elif pos.distance_to(Yard.DOOR)<4.5 or pos.distance_to(Yard.BAY)<6:
		state = BUILD
		age = 0
	else: state = CHART

func key(g: Node,k: Key) -> void:
	var accept := k in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE]
	var back := k==KEY_ESCAPE
	var dx := int(k in [KEY_RIGHT,KEY_D])-int(k in [KEY_LEFT,KEY_A])
	var dy := int(k in [KEY_DOWN,KEY_S])-int(k in [KEY_UP,KEY_W])
	if k==KEY_F1:
		close(g)
		return
	if menu() and (dx or dy or accept): audio.play("ui",-21)
	match state:
		HOME:
			if back: pause_game()
			elif k==KEY_Q: _switch()
			elif k==KEY_TAB and g.family: _tour(g)
			elif k==KEY_B:
				state = BUILD
				age = 0
			elif k==KEY_M: state = CHART
			elif accept: _home_interact()
		CHAT:
			if accept or back: state = HOME
		CHART:
			if back: state = HOME
			elif dx or dy: episode = posmod(episode+dy+dx*5,10)
			elif k==KEY_F: _arrive(true)
			elif accept:
				save()
				_talk(false)
		BUILD:
			if back or accept:
				ship.rotation.y = 0
				cam.fov = 62
				state = HOME if back else CHART
				_home_step(0,Vector2.ZERO,false)
				save()
			elif dy: slot = posmod(slot+dy,9)
			elif dx:
				parts.change(slot,dx)
				_craft(yard,false)
		BRIEF,END:
			if state==END and episode==9 and page==4 and (dx or dy): choice = 1-choice
			if back and state==BRIEF:
				_home()
				state = CHART
			elif accept:
				if page==0 or page==3:
					page += 1
					age = 0
					_shot()
				elif page==1: _launch()
				else:
					if episode==9: ending = choice
					for i in range(1,11):
						var index := (episode+i)%10
						if not mask&(1<<index):
							episode = index
							break
					save()
					_home()
		FLY,LAND,FIELD:
			if back: pause_game()
			elif state==FLY and k==KEY_TAB: flight.assist = not flight.assist
			elif survey and k==KEY_E: survey.toggle(self)
			elif survey and k==KEY_F: survey.scan(self)
			elif survey and survey.flying: return
			elif k==KEY_F: pulse = true
			elif state==FIELD:
				if k==KEY_E: _ride(-1 if ride else 0)
				elif k==KEY_TAB: _ride(-1 if survey and mount==2 else (mount+1)%3)
				elif k==KEY_SPACE and lift==0:
					lift = 8.6+(1.35 if chosen==1 else 0.0)
					audio.play("hydraulic",-20,1.64)
		PAUSE:
			if back or k==KEY_ENTER: state = resume
			elif k==KEY_E: close(g)
			elif k==KEY_F: _home()
			elif k==KEY_TAB and resume in [FIELD,FLY]:
				if world: _arrive(survey!=null)
				else: _launch()
		FAIL:
			if back: _home()
			elif accept:
				if world: _arrive()
				else: _launch()

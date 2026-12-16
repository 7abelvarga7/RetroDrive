extends RefCounted
const Route := preload("res://racing/courses.gd")
const Festival := preload("res://racing/festival.gd")
const Car := preload("res://simulation/car.gd")
const Board := preload("res://racing/board.gd")
const GARAGE := ["rally","supercar","muscle","talon","pickup","drift","coupe","hatchback"]
const DRIVERS := ["","LUNA","MATEO","SAMI","VERA","NOEL"]
const FILE := "user://grandprix.cfg"
enum {OFF,HUB,EDIT,GRID,RUN,PAUSE,FINISH}
var state := OFF
var active: bool:
	get: return state!=OFF
var board := Board.new()
var selection := 0
var choice := 0
var model := 0
var amount := 3
var level := 1
var laps := 2
var town := 0
var cursor := 0
var nodes := PackedInt32Array()
var config := ConfigFile.new()
var save_error := false
var route := Route.new()
var record := 0.0
var personal_best := false
var site: Festival
var saved := {}
var hidden: Array[Node3D] = []
var racers: Array[Dictionary] = []
var timer := 0.0
var countdown := 0.0
var last_lap := 0.0
var lap_start := 0.0
var laps_done := 0
var paused_at := GRID
var invalid := false

func menu() -> bool:
	return state in [HUB,EDIT,PAUSE,FINISH]

func open(g: Node) -> void:
	g.settings.active = false
	g.hud.map.resize_map(false)
	g.combat.wheel = false
	g._cancel_entry()
	g.audio.motor(false,0)
	if not g.testing and FileAccess.file_exists(FILE): config.load(FILE)
	state = HUB
	_preview()

func _record_key() -> String:
	var key := str(choice) if choice<10 else str(choice)+"-"+str(hash(nodes))
	return "%s-%d-%d"%[key,model,laps]

func _preview() -> void:
	invalid = false
	route = Route.new()
	if choice<10: route.venue(choice)
	else:
		town = choice-10
		var pins = config.get_value("streets",str(town),PackedInt32Array())
		nodes = pins if pins is PackedInt32Array else PackedInt32Array()
		if not route.streets(town,nodes): nodes.clear()
	var best = config.get_value("records",_record_key(),0.0)
	record = best if best is float and is_finite(best) and best>0 else 0.0

func _persist(g: Node) -> void:
	if not g.testing: save_error = config.save(FILE)!=OK

func _edit(g: Node,key: int) -> void:
	var n := Route.cols(town)
	invalid = false
	match key:
		KEY_ESCAPE:
			state = HUB
			_preview()
		KEY_LEFT,KEY_A: cursor = cursor/n*n+posmod(cursor%n-1,n)
		KEY_RIGHT,KEY_D: cursor = cursor/n*n+(cursor+1)%n
		KEY_UP,KEY_W: cursor = posmod(cursor-n,n*3)
		KEY_DOWN,KEY_S: cursor = (cursor+n)%(n*3)
		KEY_BACKSPACE,KEY_X:
			if nodes.size(): nodes.resize(nodes.size()-1)
		KEY_DELETE: nodes.clear()
		KEY_ENTER,KEY_SPACE,KEY_Y:
			if key==KEY_ENTER and (nodes.is_empty() or cursor!=nodes[0]):
				if not nodes.has(cursor) and (nodes.is_empty() or Route.adjacent(town,nodes[-1],cursor)):
					nodes.append(cursor)
				else: invalid = true
			elif Route.valid(town,nodes):
				config.set_value("streets",str(town),nodes.duplicate())
				_persist(g)
				state = HUB
				_preview()
				selection = 6
			else: invalid = true

func input(g: Node,event: InputEvent) -> void:
	if state==EDIT and event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			_edit(g,KEY_BACKSPACE)
		elif event.button_index==MOUSE_BUTTON_LEFT:
			for i in Route.cols(town)*3:
				if board.location(town,i).distance_to(g.pixels.get_mouse_position())<21:
					cursor = i
					_edit(g,KEY_ENTER)
					break
	if not event is InputEventKey or not event.pressed or event.echo: return
	var key: int = event.keycode
	if key==KEY_F4 and state in [GRID,RUN]:
		g.view.toggle(g)
		return
	if state==EDIT:
		_edit(g,key)
	elif state==HUB:
		if key in [KEY_ESCAPE,KEY_F6]:
			state = OFF
		elif key in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
			selection = posmod(selection+(-1 if key in [KEY_UP,KEY_W] else 1),7)
		elif key in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D,KEY_ENTER]:
			var by := -1 if key in [KEY_LEFT,KEY_A] else 1
			match selection:
				0: choice = posmod(choice+by,13)
				1: model = posmod(model+by,GARAGE.size())
				2: amount = posmod(amount+by,6)
				3: level = posmod(level+by,3)
				4: laps = 1+posmod(laps+by-1,5)
				5:
					if key!=KEY_ENTER: town = posmod(town+by,3)
					choice = 10+town
			_preview()
			if key==KEY_ENTER and (selection==5 or (selection==6 and route.total<=0)):
				state = EDIT
				cursor = nodes[-1] if nodes.size() else 0
			elif key==KEY_ENTER and selection==6: start(g)
	elif state in [GRID,RUN]:
		if key==KEY_ESCAPE:
			paused_at = state
			state = PAUSE
			g.audio.motor(false,0)
		if key in [KEY_R,KEY_Y] and state==RUN: recover()
	elif state==PAUSE and key in [KEY_ESCAPE,KEY_ENTER]: state = paused_at
	elif (state==PAUSE and key in [KEY_X,KEY_BACKSPACE]) or (state==FINISH and key==KEY_ESCAPE):
		leave(g)
	elif key in [KEY_R,KEY_Y] or (state==FINISH and key==KEY_ENTER): _grid(g)

func _lighting(g: Node,lights: Dictionary) -> void:
	g.daylight.lamp_grid = lights
	g.daylight.pool_cell = Vector2i.MAX
	g.daylight.refresh = 0.0
	for lamp in g.daylight.lamps:
		lamp.visible = false
		lamp.light_energy = 0.0
	for i in g.daylight.holders.size():
		g.daylight.holders[i] = null
		g.daylight.brightness[i] = 0
	var rate: float = g.daylight.rate
	g.daylight.rate = 0.0
	g.daylight.update(g,0.5)
	g.daylight.rate = rate
	g.weather.lamps(g,g.clock)
	g.street_material.set_shader_parameter("storm",g.weather.rain)
	g.street_material.set_shader_parameter("sunset",g.daylight.sunset)
	g.ink.set_shader_parameter("dive",g.motor_pool.depth/4)
	g.daylight.water.set_shader_parameter("depth_offset",g.motor_pool.depth*1.25)

func start(g: Node) -> void:
	if route.total<=0 or site: return
	saved = {"pos":g.pos,"riding":g.riding,"cars":g.cars,"aboard":g.stream.aboard,"focus":g.focus,
		"zoom":g.layers.zoom,"tall":g.layers.tall,"roof":g.layers.roof,"clock":g.clock,
		"hour":g.daylight.seconds,"rate":g.daylight.rate,"lights":g.daylight.lamp_grid,
		"rain":g.weather.rain,"flash":g.weather.flash,"radius":g.stream.radius,"facing":g.facing,
		"shake":g.shake,"air":g.motor_pool.air_time,"depth":g.motor_pool.depth}
	for child in g.scene.get_children():
		if not child is Node3D or not child.visible: continue
		if child in [g.camera,g.sun,g.view.cabin,g.daylight.beams,g.daylight.pools,g.weather.markers]: continue
		if route.city>=0 and child in [g.island,g.stream]: continue
		child.hide()
		hidden.append(child)
	if route.city>=0: g.stream.focus(route.CENTERS[route.city],true,2)
	g.stream.aboard = false
	g.motor_pool.air_time = 0
	g.motor_pool.depth = 0
	g.layers.roof = Vector2.INF
	g.layers.tall = false
	g.layers.zoom = 8.5
	g.layers.project(g)
	g.shake = 0
	g.daylight.seconds = Route.HOURS[choice] if choice<10 else 936
	g.daylight.rate = 0
	g.weather.rain = 0
	g.weather.flash = 0
	site = Festival.new()
	g.scene.add_child(site)
	site.build(g,route)
	var cars: Array[Car] = []
	g.cars = cars
	for i in amount+1:
		var car: Car = g.spawn(GARAGE[(model+i)%GARAGE.size()],route.at(0),0.0,i+1)
		car.circuit = true
		car.protected_ride = true
		car.pilot = "traffic" if i else "player"
		if not i: g.riding = car
		racers.append({"car":car,"id":i})
	_grid(g)
	_lighting(g,site.lamps if route.city<0 else saved.lights)

func _grid(g: Node) -> void:
	state = GRID
	countdown = 3.0
	timer = 0.0
	last_lap = 0.0
	lap_start = 0.0
	laps_done = 0
	personal_best = false
	for row in racers:
		var i: int = row.id
		row.s = -4.0-6.3*(i/2)
		row.lane = (1.0 if i%2 else -1.0)*(1.43 if route.city>=0 else 2.2)
		row.speed = 0.0
		row.finish = 0.0
		row.car.velocity = Vector2.ZERO
		_pose(row)
		row.car.sync()
	g.pos = g.riding.pos
	g.focus = g.riding.position
	g.follow(0)
	g.weather.lamps(g,g.clock)
	g.pad.block_rt = false

func leave(g: Node) -> void:
	if not site: return
	g.audio.motor(false,0)
	state = HUB
	for n in hidden:
		if is_instance_valid(n): n.show()
	hidden.clear()
	g.cars = saved.cars
	g.riding = saved.riding
	g.stream.aboard = saved.aboard
	g.pos = saved.pos
	g.facing = saved.facing
	g.shake = saved.shake
	g.motor_pool.depth = saved.depth
	g.motor_pool.air_time = saved.air
	g.layers.roof = saved.roof
	g.layers.zoom = saved.zoom
	g.layers.tall = saved.tall
	g.layers.project(g)
	g.focus = saved.focus
	g.clock = saved.clock
	g.weather.rain = saved.rain
	g.weather.flash = saved.flash
	g.daylight.seconds = saved.hour
	g.daylight.rate = saved.rate
	if route.city>=0: g.stream.focus(g.pos,true,saved.radius)
	g.follow(0)
	_lighting(g,saved.lights)
	saved.clear()
	for row in racers: _dispose(row.car)
	racers.clear()
	_dispose(site)
	site = null

func _dispose(root: Node3D) -> void:
	if DisplayServer.get_name()=="headless":
		var meshes := root.find_children("*","MeshInstance3D",true,false)
		if root is MeshInstance3D: meshes.append(root)
		for n in meshes:
			var hold: Mesh = n.mesh
			if hold: n.mesh = null
	root.free()

func _pose(row: Dictionary) -> void:
	var f := route.dir(row.s)
	row.car.pos = route.at(row.s)-f.orthogonal()*row.lane
	row.car.heading = atan2(f.x,f.y)
	row.car.velocity = f*row.speed

func recover() -> void:
	var player := racers[0]
	player.speed = 0
	player.lane = 0
	for rival in racers:
		if rival.id and absf(rival.s-player.s)<5: player.lane = 1.65 if rival.lane<0 else -1.65
	_pose(player)
	timer += 2.0

func gap(a: float,b: float) -> float:
	return wrapf(a-b,-route.total/2,route.total/2)

func _rival(row: Dictionary,dt: float) -> void:
	var s: float = row.s
	var corner := route.dir(s+4).angle_to(route.dir(s+15))
	var limit: float = float([17,24,32][level])*(1.015-row.id*0.022)
	var turn_limit := float([9,13,17][level])*(0.68 if route.city>=0 else 1.0)
	var goal := clampf(corner*2.7,-1,1)*(route.width-1.6)
	var speed := limit
	for look in [2,12,24,36]:
		var bend := absf(route.dir(s+look-5).angle_to(route.dir(s+look+6)))
		if bend>0.13: speed = minf(speed,sqrt(turn_limit*turn_limit+look*21))
	var lane: float = row.lane
	var next: float = s+row.speed*dt
	for other in racers:
		if other.id==row.id or other.finish>0: continue
		var ahead := gap(other.s,s)
		if absf(ahead)>16: continue
		var dx: float = other.lane-lane
		var steer := -1.0 if dx>0 or (dx==0 and row.id<other.id) else 1.0
		if absf(ahead)<6 and absf(dx)<2.65: goal = other.lane+steer*2.7
		elif ahead>0 and absf(dx)<2.3:
			goal = other.lane+(-signf(other.lane) if absf(other.lane)>0.1 else steer)*2.8
			if ahead<10: speed = minf(speed,other.speed+maxf(0,ahead-5))
		if ahead>=0 and absf(dx)<2.18: next = minf(next,maxf(s,s+ahead-5.0))
	row.lane = move_toward(lane,clampf(goal,1.3-route.width,route.width-1.3),dt*4.2)
	row.speed = move_toward(row.speed,speed,dt*(14 if speed<row.speed else 6.1+level*2.6))
	row.car.brakes = speed<row.speed
	row.s = next
	_pose(row)

func _drive(g: Node,dt: float,pad: Vector2) -> void:
	var player := racers[0]
	var car: Car = player.car
	car.drive(dt,-pad.y,pad.x,g.braking())
	car.tick(dt)
	var s := route.project(car.pos,player.s)
	var side := route.side(s)
	var lateral := side.dot(car.pos-route.at(s))
	var edge := route.width-1.1-absf(side.dot(car.forward()))*car.half_axis
	var lane := clampf(lateral,-edge,edge)
	if lane!=lateral:
		var impact := signf(lateral)*side.dot(car.velocity)
		if impact>4: g.audio.collision(impact)
		if impact>0: car.velocity = car.velocity.slide(side)*0.95
	for row in racers:
		if not row.id or row.finish>0: continue
		var ahead := gap(row.s,s)
		var delta: float = lane-row.lane
		if absf(ahead)>=4.75 or absf(delta)>2.1: continue
		if absf(delta)>1.55 and absf(row.lane+signf(delta)*2.11)<=edge:
			lane = row.lane+signf(delta)*2.11
		elif ahead<=0:
			# A reversing player cannot drive through the trailing car.
			s += 4.75+ahead
			if car.velocity.dot(route.dir(s))<0: car.velocity = Vector2.ZERO
		else:
			s -= 4.75-ahead
			car.velocity = car.velocity.limit_length(row.speed)
	player.lane = lane
	player.s = s
	player.speed = car.velocity.length()
	car.pos = route.at(s)+route.side(s)*lane

func standings() -> Array[Dictionary]:
	var order := racers.duplicate()
	order.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a.finish>0: return b.finish<=0 or a.finish<b.finish
		return b.finish<=0 and a.s>b.s)
	return order

func tick(g: Node,dt: float) -> void:
	if menu(): return
	g.clock += dt
	if g.view.active and g.view.focused: g.view.look(g,dt)
	var motion: Vector2 = g._motion(true)
	if state==GRID:
		var before := ceili(countdown)
		countdown -= dt
		if ceili(countdown)!=before: g.audio.play("ui",-14)
		if countdown<=0: state = RUN
	else:
		timer += dt
		_drive(g,dt,motion)
		for row in racers:
			if row.finish>0: continue
			if row.id: _rival(row,dt)
			if row.s>=route.total*laps:
				row.finish = timer
				if row.id: row.car.hide()
		if racers[0].s>=(laps_done+1)*route.total:
			last_lap = timer-lap_start
			lap_start = timer
			laps_done += 1
			g.audio.play("ring",-16)
		if racers[0].finish>0:
			state = FINISH
			g.audio.motor(false,0)
			personal_best = record==0 or timer<record
			if personal_best:
				record = timer
				config.set_value("records",_record_key(),timer)
				_persist(g)
	for row in racers: row.car.sync()
	g.pos = g.riding.pos
	g.daylight.update(g,dt)
	g.weather.lamps(g,g.clock)
	g.follow(dt)
	if state!=FINISH: g.audio.update_vehicle(g,dt,-motion.y)

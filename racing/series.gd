extends RefCounted
const Route := preload("res://racing/courses.gd")
const Festival := preload("res://racing/festival.gd")
const Car := preload("res://simulation/car.gd")
const Board := preload("res://racing/board.gd")
const GARAGE := ["rally","supercar","muscle","talon","pickup","drift","coupe","hatchback","offroad","buggy","formula"]
const DRIVERS := ["","LUNA","MATEO","SAMI","VERA","NOEL"]
const FILE := "user://grandprix.cfg"
enum {OFF,HUB,EDIT,GRID,RUN,PAUSE,FINISH,BUILD,PROFILE}
var league := preload("res://racing/league.gd").new()
var drivers := preload("res://racing/driver_menu.gd").new()
var draft_return := {}
var resets := 0
var hit_wall := false
var user_start := Route.NAMES.size()+Route.CITIES.size()
const MENU_ORDER := [9,10,0,1,7,2,3,4,5,8,6]
var builder := preload("res://racing/builder.gd").new()
var design := Route.Design.new()
var state := OFF
var active: bool:
	get: return state!=OFF
var board := Board.new()
var selection := 0
var choice := 0
var model := 0
var amount := 3
const Pilot := preload("res://racing/pilot.gd")
var level := Pilot.DEFAULT
var dragging_skill := false
var laps := 2
var town := 0
var cursor := 0
var nodes := PackedInt32Array()
var storage := preload("res://simulation/driver_store.gd").new()
var config := ConfigFile.new()
var save_error := false
var route := Route.new()
var record := 0.0
var personal_best := false
const Tread := preload("res://art/tread.gd")
var tracks: Tread
const ContactFX := preload("res://racing/contact_fx.gd")
var feedback: ContactFX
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
var atelier: RefCounted
var pilot := Pilot.new()
var ghost := preload("res://racing/ghost.gd").new()
var ceremony := preload("res://racing/finish.gd").new()

func menu() -> bool:
	return state in [HUB,EDIT,PAUSE,FINISH,BUILD,PROFILE]

func load_config(g: Node) -> void:
	if not g.testing and not storage.loaded: save_error = not storage.read(FILE,config)

func open(g: Node) -> void:
	g.settings.active = false
	g.hud.map.resize_map(false)
	g.combat.wheel = false
	g._cancel_entry()
	g.audio.motor(false,0)
	load_config(g)
	league.open(g,self)
	dragging_skill = false
	state = HUB
	if g.stream.venue_id>=0 and choice!=g.stream.venue_id:
		choice = g.stream.venue_id
		model = GARAGE.find(Route.Book.GRID[choice])
	shore_build = g.arcade.garage.live
	_preview()

var shore_build: RefCounted

func shore_selected() -> bool:
	return model==GARAGE.size()

func car_title() -> String:
	return shore_build.spec[1].to_upper() if shore_selected() else Board.Language.get_text(GARAGE[model])

func title() -> String:
	if choice>=user_start:
		return "%02d  "%(choice-user_start+1)+Route.Design.LABELS[design.theme][Board.Language.selected]
	return Route.NAMES[choice] if choice<Route.NAMES.size() else Route.CITIES[town]

func _mode(on: bool) -> void:
	if on and not league.active:
		drivers.show(self,true)
		return
	if on and choice>=Route.NAMES.size():
		choice = 0
		model = GARAGE.find(Route.Book.GRID[0])
		_preview()
	league.switch_mode(self,on)

func _builder() -> void:
	_mode(false)
	dragging_skill = false
	builder.open(config,choice-user_start)
	state = BUILD

func _garage(g: Node) -> void:
	dragging_skill = false
	if shore_selected(): g.arcade.road_garage(g)
	else: g.atelier.open(g)

func _cycle(by: int) -> void:
	if league.ranked:
		choice = posmod(choice+by,Route.NAMES.size())
		model = GARAGE.find(Route.Book.GRID[choice])
		return
	for i in user_start+Route.Design.SLOTS:
		choice = posmod(choice+by,user_start+Route.Design.SLOTS)
		if choice<user_start: break
		if design.unpack(config.get_value("builder",str(choice-user_start),PackedInt32Array())): break
	if choice<Route.NAMES.size(): model = GARAGE.find(Route.Book.GRID[choice])
	elif choice>=user_start: model = GARAGE.find(Route.Book.GRID[Route.Design.THEMES[design.theme]])

func _record_key() -> String:
	var version := "v6-" if choice in Route.RISE or choice in Route.Book.OFF_ROAD else "v5-"
	var key := version+str(choice)
	if choice>=user_start: key = "build1-"+str(hash(design.pack()))
	elif choice>=Route.NAMES.size(): key = str(10+choice-Route.NAMES.size())+"-"+str(hash(nodes))
	if league.active: key = "p%d-"%league.active+key
	if league.ranked: key = "rated-"+key
	if shore_selected():
		return "shore-%s-%d-%d%s"%[key,shore_build.values[0],laps,shore_build.key_suffix(false)]
	return "gp2-%s-%d-%d-%s"%[key,model,laps,atelier.tag(GARAGE[model]) if atelier else "0"]

func _preview() -> void:
	if league.ranked: level = league.skill(choice)
	invalid = false
	route = Route.new()
	if choice>=user_start:
		if design.unpack(config.get_value("builder",str(choice-user_start),PackedInt32Array())): route.construct(design)
		else:
			choice = 0
			route.venue(choice)
	elif choice<Route.NAMES.size(): route.venue(choice)
	else:
		town = choice-Route.NAMES.size()
		var pins = config.get_value("streets",str(town),PackedInt32Array())
		nodes = pins if pins is PackedInt32Array else PackedInt32Array()
		if not route.streets(town,nodes): nodes.clear()
	_best()

func _best() -> void:
	var best = config.get_value("records",_record_key(),0.0)
	record = best if best is float and is_finite(best) and best>0 else 0.0

func _persist(g: Node) -> void:
	if not g.testing: save_error = not storage.write(FILE,config)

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
	if state==PROFILE:
		drivers.input(g,self,event)
		return
	if state==BUILD:
		builder.input(g,self,event)
		return
	if state==HUB and (event is InputEventMouseButton or event is InputEventMouseMotion):
		var pointer: Vector2 = g.pixels.get_mouse_position()/g.view.factor
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			dragging_skill = event.pressed and not league.ranked and Board.SKILL_RECT.has_point(pointer)
			if event.pressed and not dragging_skill and Rect2(18,51,308,264).has_point(pointer):
				selection = MENU_ORDER[floori((pointer.y-51)/24)]
				var press := InputEventKey.new()
				press.keycode = KEY_ENTER if selection in [6,7,8,9,10] or (selection==5 and pointer.x<134) else (KEY_LEFT if pointer.x<204 else KEY_RIGHT)
				press.pressed = true
				input(g,press)
				return
		if dragging_skill:
			if event is InputEventMouseMotion and (event.button_mask&MOUSE_BUTTON_MASK_LEFT)==0:
				dragging_skill = false
				return
			selection = 3
			level = Board.skill_at(pointer.x)
		return
	if state==EDIT and event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			_edit(g,KEY_BACKSPACE)
		elif event.button_index==MOUSE_BUTTON_LEFT:
			for i in Route.cols(town)*3:
				if board.location(town,i).distance_to(g.pixels.get_mouse_position()/g.view.factor)<21:
					cursor = i
					_edit(g,KEY_ENTER)
					break
	if not event is InputEventKey or not event.pressed or event.echo: return
	var key: int = event.keycode
	if key==KEY_F4 and state in [GRID,RUN]:
		g.view.cycle(g)
		return
	if state==EDIT:
		_edit(g,key)
	elif state==HUB:
		if key==KEY_F1:
			state = OFF
			g.arcade.jet(g,choice)
			return
		if key in [KEY_ESCAPE,KEY_F6]:
			state = OFF
			g.pad.quarantine()
			g.guard_street_input()
			g.view.sync_mouse(g)
		elif key==KEY_F2:
			drivers.show(self)
		elif key==KEY_F3:
			_mode(not league.ranked)
		elif selection==3 and key in [KEY_Q,KEY_E,KEY_HOME,KEY_END]:
			if not league.ranked:
				var step := -Pilot.STEPS if key==KEY_Q else Pilot.STEPS
				level = clampi(level+step,0,Pilot.LEVELS-1)
				if key==KEY_HOME: level = 0
				if key==KEY_END: level = Pilot.LEVELS-1
		elif key in [KEY_F7,KEY_Y]:
			_builder()
		elif key in [KEY_PAGEUP,KEY_PAGEDOWN]:
			# The three ten-event pages share the same columns. From a
			# custom street slot return to the start or end of the tour.
			var jump := 10 if key==KEY_PAGEDOWN else -10
			if choice>=Route.NAMES.size(): choice = 0 if jump>0 else Route.NAMES.size()-1
			else: choice = posmod(choice+jump,Route.NAMES.size())
			selection = 0
			model = GARAGE.find(Route.Book.GRID[choice])
			_preview()
		elif key==KEY_G and amount==0:
			ghost.enabled = not ghost.enabled
			league.put("ghost",ghost.enabled)
			_persist(g)
		elif key in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
			selection = MENU_ORDER[posmod(MENU_ORDER.find(selection)+(-1 if key in [KEY_UP,KEY_W] else 1),MENU_ORDER.size())]
		elif key in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D,KEY_ENTER]:
			var by := -1 if key in [KEY_LEFT,KEY_A] else 1
			match selection:
				0: _cycle(by)
				9:
					drivers.show(self)
					return
				10:
					_mode(not league.ranked)
					return
				7:
					if key==KEY_ENTER: _garage(g)
					return
				8:
					if key==KEY_ENTER: _builder()
					return
				1: model = posmod(model+by,GARAGE.size()+1)
				2:
					if not league.ranked: amount = posmod(amount+by,6)
				3:
					if not league.ranked: level = clampi(level+by,0,Pilot.LEVELS-1)
					return
				4: laps = 1+posmod(laps+by-1,5)
				5:
					_mode(false)
					if key!=KEY_ENTER: town = posmod(town+by,3)
					choice = Route.NAMES.size()+town
			if selection in [0,5]: _preview()
			elif selection in [1,2,4]: _best()
			if key==KEY_ENTER and (selection==5 or (selection==6 and route.total<=0)):
				state = EDIT
				cursor = nodes[-1] if nodes.size() else 0
			elif key==KEY_ENTER and selection==6: start(g)
	elif not draft_return.is_empty() and key==KEY_ESCAPE:
		leave(g)
	elif state in [GRID,RUN]:
		if key==KEY_ESCAPE: pause(g)
		if key in [KEY_R,KEY_Y] and state==RUN: recover()
	elif state==PAUSE and key in [KEY_ESCAPE,KEY_ENTER]: state = paused_at
	elif (state==PAUSE and key in [KEY_X,KEY_BACKSPACE]) or (state==FINISH and key==KEY_ESCAPE):
		leave(g)
	elif state==FINISH and key==KEY_ENTER and ceremony.elapsed<ceremony.DURATION:
		ceremony.elapsed = ceremony.DURATION
	elif key in [KEY_R,KEY_Y] or (state==FINISH and key==KEY_ENTER): _grid(g)

func pause(g: Node) -> void:
	if state not in [RUN,GRID]: return
	paused_at = state
	state = PAUSE
	g.audio.motor(false,0)
	g.view.release()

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

# Draft runs use the normal renderer, handling and workshop. Never put
# their route, selection, time or ghost in the player's saved slots.
func test_draft(g: Node,track: Route,s: float) -> void:
	if site or state!=BUILD or not track or league.ranked: return
	draft_return = {"model":model,"amount":amount,"laps":laps,"route":route,"mode":g.view.mode}
	route = track
	model = GARAGE.find(Route.Book.GRID[track.index])
	amount = 0
	laps = 1
	start(g)
	var row := racers[0]
	row.s = s
	row.lane = 0.0
	_pose(row)
	row.car.sync()
	g.pos = row.car.pos
	g.focus = row.car.position
	state = RUN
	g.view._select(g,2)
	g.follow(0)

func start(g: Node) -> void:
	if route.total<=0 or site: return
	if not league.ranked and draft_return.is_empty() and g.home.stage<0:
		league.put("skill300",level+1)
		league.put("opponents",amount)
		_persist(g)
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
	g.daylight.seconds = Route.HOURS[route.index] if route.competition else 936
	g.daylight.rate = 0
	g.weather.rain = 0.76 if route.competition and route.surfaces[0]==Route.Book.WET else 0.0
	g.weather.flash = 0
	site = Festival.new()
	g.scene.add_child(site)
	site.build(g,route)
	if route.competition:
		feedback = ContactFX.new()
		site.add_child(feedback)
		feedback.build(route,g.street_material)
	g.view.sight_range(g)
	tracks = Tread.new()
	site.add_child(tracks)
	var cars: Array[Car] = []
	g.cars = cars
	for i in amount+1:
		var kind: String = GARAGE[model%GARAGE.size()]
		if i:
			if route.competition and Route.Book.GRID[route.index]=="formula": kind = "formula"
			elif route.index==17: kind = "muscle"
			elif route.index in Route.Book.OFF_ROAD: kind = Route.Book.DIRT_GRID[i%4]
			elif route.index in [27,29]: kind = Route.Book.GT_GRID[i%4]
			else: kind = GARAGE[(model+i)%8]
			# Put contenders in front even when the player chooses a slow
			# base model and upgrades it. Use single-seaters on slicks.
			if level>=140 and route.competition and route.index!=17:
				if route.index in Route.Book.OFF_ROAD:
					if i==1: kind = "rally"
				elif GARAGE[model%GARAGE.size()]=="formula": kind = "formula"
				elif Route.Book.GRID[route.index]!="formula" and i<=2:
					kind = "supercar" if i==1 else "talon"
		var car: Car = g.spawn(kind,route.at(0),0.0,i+1)
		car.circuit = true
		car.protected_ride = true
		car.pilot = "traffic" if i else "player"
		if not i:
			g.riding = car
			if shore_selected(): g.arcade.garage.equip(g,car,shore_build)
			else: g.atelier.equip(car)
		racers.append({"car":car,"id":i})
	if draft_return.is_empty(): ghost.prepare(self,g.testing)
	_grid(g)
	_lighting(g,site.lamps if route.city<0 else saved.lights)

func _settle(g: Node,retired: bool) -> void:
	if not league.pending: return
	league.finish(self,retired)
	league.warning = retired
	_persist(g)

func _grid(g: Node) -> void:
	_settle(g,true)
	if league.ranked: level = league.skill(choice)
	resets = 0
	hit_wall = false
	ceremony.reset(g)
	tracks.clear()
	if feedback: feedback.clear()
	state = GRID
	countdown = 3.0
	timer = 0.0
	last_lap = 0.0
	lap_start = 0.0
	laps_done = 0
	personal_best = false
	route.read_bends()
	pilot.plan(route,level,racers.size()>1 and racers[1].car.kind=="formula" and route.index not in Route.Book.OFF_ROAD)
	for row in racers:
		var i: int = row.id
		# Back of the grid: no AI file can be trapped behind a delayed launch.
		var slot := i-1 if i else racers.size()-1
		row.s = -4.0-7.2*(slot/2)
		row.lane = (1.0 if slot%2 else -1.0)*(1.43 if route.city>=0 else 2.2)
		row.speed = 0.0
		row.finish = 0.0
		row.age = 0.0
		row.roll = 0.0
		row.car.show()
		row.car.velocity = Vector2.ZERO
		row.car.lock_angle = 0
		row.car.steering_input = 0
		row.car.slide_weight = 0
		row.car.pitch = 0
		row.car.tilt = 0
		row.car.brakes = false
		row.car.travel = 0
		if i: pilot.start(row)
		if route.competition:
			row.car.dynamics = Car.Dynamics.new()
			row.car.dynamics.setup(row.car,route)
		_pose(row)
		row.car.sync()
	if draft_return.is_empty(): ghost.reset(self)
	else:
		ghost.valid = false
		ghost.visible = false
	g.pos = g.riding.pos
	g.focus = g.riding.position
	g.follow(0)
	g.weather.lamps(g,g.clock)
	g.pad.block_rt = false

func leave(g: Node) -> void:
	if not site: return
	_settle(g,true)
	if league.ranked: level = league.skill(choice)
	ceremony.reset(g)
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
	tracks = null
	feedback = null
	ghost.shadow = null
	ghost.paint = null
	_dispose(site)
	site = null
	if not draft_return.is_empty():
		amount = draft_return.amount
		laps = draft_return.laps
		route = draft_return.route
		model = draft_return.model
		state = BUILD
		g.view._select(g,draft_return.mode)
		draft_return.clear()
		g.follow(0)
	g.view.sight_range(g)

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
	if row.car.dynamics: row.car.dynamics.seat(row.car,row.s,row.lane,0)

# Search across the road before falling back behind a blocked pair. The
# unwrapped distance can differ by whole laps even for adjacent cars.
func _recover_pose(player: Dictionary) -> void:
	var car: Car = player.car
	var limit := route.width-maxf(1.1,car.radius+0.15)
	var steps := ceili(limit*2.0)
	var origin: float = player.s
	for back in racers.size():
		var s := origin-14.0*back
		var side := route.side(s)
		for index in 2*steps+1:
			var lane := minf(limit,ceili(index*0.5)*0.5)*(-1 if index%2 else 1)
			var clear := true
			for rival in racers:
				if not rival.id or rival.finish>0 or absf(gap(rival.s,s))>=7.0: continue
				var breadth := maxf(2.11,car.radius+0.04+Car.Dynamics.extent(rival.car,side))
				if absf(lane-rival.lane)<breadth+0.15:
					clear = false
					break
			if clear:
				player.s = s
				player.lane = lane
				return

func recover() -> void:
	resets += 1
	ghost.valid = false
	tracks.vehicle = 0
	var player := racers[0]
	player.speed = 0
	_recover_pose(player)
	player.car.steering_input = 0
	player.car.slide_weight = 0
	player.car.lock_angle = 0
	if route.competition:
		player.car.dynamics = Car.Dynamics.new()
		player.car.dynamics.setup(player.car,route)
	_pose(player)
	player.car.sync()
	timer += 2.0

func gap(a: float,b: float) -> float:
	return wrapf(a-b,-route.total/2,route.total/2)

func _rival(row: Dictionary,dt: float) -> void:
	var count := maxi(1,ceili(dt*20.0))
	for i in count: pilot.step(row,racers,dt/count)

func _drive(g: Node,dt: float,pad: Vector2) -> void:
	var count := maxi(1,ceili(dt*60.0)) if route.competition else 1
	for i in count: _integrate(g,dt/count,pad)

func _integrate(g: Node,dt: float,pad: Vector2) -> void:
	var player := racers[0]
	var car: Car = player.car
	if car.dynamics: car.dynamics.wake(car,racers,player.s,dt)
	car.drive(dt,-pad.y,pad.x,g.braking())
	car.tick(dt)
	var s := route.project(car.pos,player.s)
	var projected := s
	var side := route.side(s)
	var lateral := side.dot(car.pos-route.at(s))
	var edge := route.width-1.1-absf(side.dot(car.forward()))*car.half_axis
	if car.dynamics: edge = car.dynamics.clearance(car,s,lateral,side)
	var lane := clampf(lateral,-edge,edge)
	if lane!=lateral:
		var impact := signf(lateral)*side.dot(car.velocity)
		if car.dynamics: impact = car.dynamics.barrier(car,s,lateral,side)
		elif impact>0: car.velocity = car.velocity.slide(side)*0.95
		if impact>4:
			hit_wall = true
			g.audio.collision(impact)
	for row in racers:
		if not row.id or row.finish>0: continue
		var ahead := gap(row.s,s)
		var delta: float = lane-row.lane
		if absf(ahead)>7.0: continue
		var length := 4.75
		var breadth := 2.11
		if car.dynamics:
			length = Car.Dynamics.extent(car,side.orthogonal())+Car.Dynamics.extent(row.car,side.orthogonal())
			breadth = Car.Dynamics.extent(car,side)+Car.Dynamics.extent(row.car,side)
		if absf(ahead)>=length or absf(delta)>=breadth: continue
		if absf(delta)>breadth*0.73 and absf(row.lane+signf(delta)*breadth)<=edge:
			lane = row.lane+signf(delta)*breadth
			if car.dynamics and side.dot(car.velocity)*delta<0: car.velocity = car.velocity.slide(side)
		elif ahead<=0:
			# A reversing player cannot drive through the trailing car.
			s += length+ahead
			if car.velocity.dot(route.dir(s))<0: car.velocity = Vector2.ZERO
		else:
			s -= length-ahead
			car.velocity = car.velocity.limit_length(row.speed)
	player.lane = lane
	player.s = s
	player.speed = car.velocity.length()
	car.pos += side*(lane-lateral)+route.at(s)-route.at(projected)
	if car.dynamics: car.dynamics.seat(car,s,lane,dt)

func standings() -> Array[Dictionary]:
	var order := racers.duplicate()
	order.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a.finish>0: return b.finish<=0 or a.finish<b.finish
		return b.finish<=0 and a.s>b.s)
	return order

func tick(g: Node,dt: float) -> void:
	if state==FINISH:
		ceremony.tick(g,self,dt)
		return
	if menu(): return
	if site.roofs: site.roofs.visible = g.view.active
	g.clock += dt
	if g.view.active and g.view.focused: g.view.look(g,dt)
	var motion: Vector2 = g._motion(true)
	if state==GRID:
		var before := ceili(countdown)
		countdown -= dt
		if ceili(countdown)!=before: g.audio.play("ui",-14)
		if countdown<=0:
			state = RUN
			league.warning = false
			league.green(g,self)
	else:
		timer += dt
		var line := route.total*laps
		var before: float = racers[0].s
		var start_s := before
		_drive(g,dt,motion)
		if draft_return.is_empty():
			ceremony.stamp(g,racers[0],before,line,timer,dt)
			ghost.tick(self,before,dt)
		else:
			racers[0].s = fposmod(racers[0].s,route.total)
		for row in racers:
			if not row.id: continue
			if row.finish>0:
				ceremony.coast(self,row,dt,dt)
				continue
			before = row.s
			_rival(row,dt)
			ceremony.stamp(g,row,before,line,timer,dt)
		if racers[0].s>=(laps_done+1)*route.total:
			var player: Dictionary = racers[0]
			var finish_line := (laps_done+1)*route.total
			var weight := clampf((finish_line-start_s)/maxf(0.0001,player.s-start_s),0,1)
			var stamp := timer-dt*(1-weight)
			last_lap = stamp-lap_start
			lap_start = stamp
			laps_done += 1
			if not racers[0].finish: g.audio.play("ring",-16)
		if racers[0].finish>0:
			state = FINISH
			ceremony.begin(g,self)
			_settle(g,false)
			ghost.finish(self,g.testing)
			if amount>0 and draft_return.is_empty() and g.arcade.Tour.CLUB.has(choice) and standings().find(racers[0])<3:
				g.arcade.tour.sync_driver(g)
				g.arcade.tour.stamp(g,g.arcade.Tour.GP+g.arcade.Tour.CLUB.find(choice))
			if g.home.stage in [21,22,23] and route.city>=0 and standings().find(racers[0])<3:
				g.arcade.tour.stamp(g,g.home.stage)
			personal_best = resets==0 and (record==0 or timer<record)
			if personal_best:
				record = timer
				config.set_value("records",_record_key(),timer)
				_persist(g)
	for row in racers: row.car.sync()
	if route.competition:
		if state==RUN: feedback.tick(g,racers,dt)
		var d: Car.Dynamics = g.riding.dynamics
		var rain := 0.76 if d.surface==Route.Book.WET and not route.tunnels[route.station(d.progress)] else 0.0
		g.weather.rain = move_toward(g.weather.rain,rain,dt*0.75)
		g.street_material.set_shader_parameter("storm",g.weather.rain)
	tracks.track(g.riding,dt,g.braking(),g.weather.rain)
	g.pos = g.riding.pos
	g.daylight.update(g,dt)
	g.weather.lamps(g,g.clock)
	if state!=FINISH: g.follow(dt)
	if state!=FINISH: g.audio.update_vehicle(g,dt,-motion.y)

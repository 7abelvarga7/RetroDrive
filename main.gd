extends SubViewportContainer
const Terrain := preload("res://world/terrain.gd")
const Language := preload("res://ui/language.gd")
const Missions := preload("res://simulation/missions.gd")
const Story := preload("res://src/missions/weight_of_no_chains/arc.gd")
var missions: Missions = Story.new()
var story: Story:
	get: return missions as Story
const Combat := preload("res://simulation/combat.gd")
const Daylight := preload("res://world/daylight.gd")
const Wanted := preload("res://simulation/wanted.gd")
const Hud := preload("res://ui/hud.gd")
var combat := Combat.new()
var daylight := Daylight.new()
var wanted := Wanted.new()
var hud := Hud.new()
var testing := false
var street_keys := {}
var street_mouse := false
var family := false
const Drive := preload("res://racing/tour_drive.gd")
var tour_drive := Drive.new()
var hot := preload("res://racing/road_laps.gd").new()
var home := preload("res://ui/headquarters.gd").new()
var arcade := preload("res://arcade/session.gd").new()
var race := preload("res://racing/series.gd").new()
const PLAY_OPTIONS := "user://play.cfg"
var settings := preload("res://ui/pause.gd").new()
var health := 100
var outcome := ""
const Island := preload("res://world/island.gd")
const Traffic := preload("res://simulation/traffic.gd")
var island := Island.new()
var traffic := Traffic.new()
const Fleet := preload("res://art/fleet.gd")
const Car := preload("res://simulation/car.gd")
const People := preload("res://art/people.gd")
const Effects := preload("res://art/effects.gd")
const Sound := preload("res://art/sound.gd")
const PITCH := -35.26438968
const STEP := 1.0/15.0
@onready var pixels: SubViewport = $Pixels
var scene := Node3D.new()
var camera := Camera3D.new()
var atelier := preload("res://simulation/atelier.gd").new()
var view := preload("res://world/perspective.gd").new()
var sun := DirectionalLight3D.new()
var ink := ShaderMaterial.new()
var fleet := Fleet.new()
var people := People.new()
var effects := Effects.new()
var audio := Sound.new()
var cars: Array[Car] = []
var simulating: Array[Car] = []
var sweep_order: Array[Vector2] = []
var player: Sprite3D
var pos := Vector2.ZERO
var on_flyover := false
var facing := Vector2.DOWN
var riding: Car
# A tap on the last step to the door belongs to that car only.
var entry_target: Car
var entry_left := 0.0
const ENTRY_REACH := 2.9
const ENTRY_GRACE := 0.28
var clock := 0.0
var focus := Vector3.ZERO
var shake := 0.0
var pad := preload("res://simulation/gamepad.gd").new()
var knocked_down := 0.0
const regions := preload("res://world/regions.gd")
var layers := preload("res://world/layers.gd").new()
var stream := preload("res://world/stream.gd").new()
var sandbox := preload("res://simulation/sandbox.gd").new()
var motor_pool := preload("res://simulation/motor_pool.gd").new()
var weather := preload("res://world/weather.gd").new()
var progress := preload("res://simulation/progress.gd").new()
var life := preload("res://simulation/life.gd").new()
var campaign := preload("res://simulation/campaign.gd").new()
var street_material := ShaderMaterial.new()

func _ready() -> void:
	# A direct command-line run from source can precede the editor's first
	# asset scan. Exports already carry the compiled resources in the PCK.
	if OS.has_feature("editor") and not Engine.is_editor_hint() and not DirAccess.dir_exists_absolute("res://.godot/imported"):
		var root := ProjectSettings.globalize_path("res://")
		var status := OS.execute(OS.get_executable_path(),["--headless","--path",root,"--editor","--import"])
		if status!=0:
			push_error("Initial Leonida asset import failed (%d)"%status)
			get_tree().quit(1)
			return
		# This running process predates the new UID cache. Populate the
		# external material references before loading freshly imported scenes.
		for name in DirAccess.get_files_at("res://assets/models/textures"):
			if not name.ends_with(".import"): continue
			var path := "res://assets/models/textures/"+name
			var sidecar := ConfigFile.new()
			if sidecar.load(path)!=OK: continue
			var uid := ResourceUID.text_to_id(sidecar.get_value("remap","uid",""))
			if uid>=0 and not ResourceUID.has_id(uid):
				ResourceUID.add_id(uid,path.trim_suffix(".import"))
	Input.joy_connection_changed.connect(_connection_changed)
	Language.load_setting()
	if get_tree().current_scene==self and not testing:
		var options := ConfigFile.new()
		if options.load(PLAY_OPTIONS)==OK: family = options.get_value("play","family",false) == true
		if Drive.pending>=0:
			tour_drive.temporary = not family
			family = true
	get_window().title = "LEONIDA: THE WEIGHT OF NO CHAINS"
	Engine.max_fps = 60
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pixels.own_world_3d = true
	pixels.msaa_3d = Viewport.MSAA_4X
	pixels.add_child(scene)
	scene.add_child(effects)
	add_child(audio)
	_setup_camera()
	atelier.setup(self)
	arcade.preferences(self)
	race.atelier = atelier
	view.setup(self)
	people.catalog = fleet.catalog
	_build()
	daylight.setup(self)
	weather.setup(self)
	player = people.cast_member(0)
	scene.add_child(player)
	if family:
		missions = Missions.new()
		missions.stage = Missions.Stage.DONE
		pos = Vector2(87,-6)
		spawn("rally",Vector2(87,-3.3),PI/2,2)
	elif OS.get_cmdline_user_args().has("--classic"):
		missions = Missions.new()
	progress.prepare(self)
	if not family: missions.setup(self)
	motor_pool.setup(self)
	sandbox.setup(self)
	scene.add_child(layers)
	layers.setup(self)
	life.setup(self)
	campaign.setup(self)
	progress.setup(self)
	hud.setup(self)
	stream.focus(pos,true)
	People.pose(player,pos,facing,0,0)
	focus = ground(pos)
	follow(0)
	if not testing and get_tree().current_scene==self and not OS.get_cmdline_user_args().has("--classic"):
		if Drive.pending>=0:
			var id := Drive.pending
			Drive.pending = -1
			tour_drive.travel(self,id)
		elif Drive.resume_story: Drive.resume_story = false
		else: home.open(self)

func change_family() -> void:
	if testing or get_tree().current_scene!=self: return
	if progress.enabled and story and outcome.is_empty(): story.save()
	var options := ConfigFile.new()
	options.set_value("play","family",not family)
	if options.save(PLAY_OPTIONS)==OK:
		get_tree().reload_current_scene.call_deferred()

func _setup_camera() -> void:
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 360*STEP
	camera.near = 0.1
	camera.far = 180
	camera.rotation = Vector3(deg_to_rad(PITCH),PI/4,0)
	scene.add_child(camera)
	camera.current = true
	camera.set_cull_mask_value(18,false)
	sun.rotation_degrees = Vector3(-49,-9,0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 142
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 0.55
	scene.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("3ba9b0")
	camera.environment = env
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2,2)
	screen.position.z = -1
	screen.extra_cull_margin = 180
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ink.shader = preload("res://art/ink.gdshader")
	ink.render_priority = 100
	quad.material = ink
	screen.mesh = quad
	camera.add_child(screen)

func _build() -> void:
	scene.add_child(island)
	street_material.shader = fleet.material.shader
	island.vegetation.grove.host = island
	island.vegetation.grove.paint = street_material
	island.build(street_material,stream)
	scene.add_child(stream)
	stream.setup(self)
	for spot: Dictionary in island.parking:
		spawn(spot.kind,spot.p,spot.angle,spot.tint)
	traffic.populate(self)
	pos = Island.START

func hit_pedestrian() -> void:
	if family: return
	if story and story.peaceful: return
	sandbox.report(self,24)
	audio.play("impact")

func spawn(kind: String, at: Vector2, angle: float, tint := 0) -> Car:
	var car := Car.new()
	car.setup(fleet,kind,at,angle,tint)
	car.protected_ride = family
	car.fragment.connect(effects.fragment)
	car.puff.connect(effects.puff)
	car.burst.connect(explode)
	scene.add_child(car)
	cars.append(car)
	return car

func explode(source: Car) -> void:
	for car in cars:
		if car == source:
			continue
		var distance := source.position.distance_to(car.position)
		if distance < 9:
			car.damage((9.0-distance)*21)
	if source.pos.distance_to(pos) < 35:
		shake = 5
		audio.play("boom")
		for i in 20:
			var v := Vector3(randf_range(-6,6),randf_range(1,7),randf_range(-6,6))
			effects.particle(effects.cube([Color("ffc449"),Color("fc6132"),Color("52415b")][i%3]),source.position+Vector3.UP,v,0.8,false,Vector3.ONE*1.4)
	if riding == source:
		leave()
		hurt(100)
	elif source.pos.distance_to(pos)<6.0:
		hurt(35)

func path_length(a: Vector2,b: Vector2) -> float:
	var length := a.distance_to(b)
	var span := Rect2(a,b-a).abs().grow(0.001)
	# Segment samples are at most one spatial bucket apart. Island indexes
	# solids in each touched bucket plus its immediate neighbours.
	var candidates := {}
	var steps := maxi(1,ceili(length/16.0))
	for j in steps+1:
		var key := Vector2i((a.lerp(b,float(j)/steps)/16).floor())
		for box: Rect2 in island.cells.get(key,[]): candidates[box] = true
	for rect: Rect2 in candidates:
		if not rect.intersects(span):
			continue
		var source := a
		var target := b
		var bounds := rect
		if island.oriented.has(rect):
			var local: Array = island.oriented[rect]
			source = local[0]*a
			target = local[0]*b
			bounds = local[1]
		var start := bounds.position
		var finish := bounds.end
		var corners := [start,Vector2(finish.x,start.y),finish,Vector2(start.x,finish.y)]
		for edge in 4:
			var hit: Variant = Geometry2D.segment_intersects_segment(source,target,corners[edge],corners[(edge+1)%4])
			if hit != null:
				length = minf(length,source.distance_to(hit))
	return length

func clear_path(a: Vector2,b: Vector2) -> bool:
	return path_length(a,b)+0.01 >= a.distance_to(b)

func hurt(amount: int) -> void:
	if family: return
	if story and story.peaceful: return
	var used := mini(amount,sandbox.armor)
	sandbox.armor -= used
	health = maxi(0,health-amount+used)
	shake = 2.0
	if health == 0:
		end_run("WASTED")

func end_run(result: String) -> void:
	outcome = result
	audio.motor(false,0)
	ink.set_shader_parameter("monochrome",true)
	daylight.pools.hide()
	daylight.beams.hide()
	for cone in weather.cones: cone.hide()
	hud.queue_redraw()

func restart() -> void:
	_cancel_entry()
	if life.inside!="": life.exit_room(self)
	sandbox.prison = false
	sandbox.crouch = false
	motor_pool.air_time = 0
	motor_pool.canopy.hide()
	stream.aboard = false
	player.show()
	layers.roof = Vector2.INF
	if riding:
		leave()
	if outcome == "BOOKED" and wanted.stars >= 3:
		outcome = ""
		ink.set_shader_parameter("monochrome",false)
		campaign.restart_job(self)
		sandbox.incarcerate(self)
		return
	wanted.clear(self)
	outcome = ""
	knocked_down = 0.0
	health = 100
	ink.set_shader_parameter("monochrome",false)
	pos = Island.START
	missions.retry(self)
	campaign.restart_job(self)
	focus = ground(pos)

static func ground(at: Vector2) -> Vector3:
	return Vector3(at.x,Terrain.floor_level(at),at.y)

func follow(dt: float) -> void:
	if view.active:
		shake = move_toward(shake,0,15*dt)
		view.follow(self,dt)
		return
	var target := ground(pos)+Vector3.UP*(8.5 if stream.aboard else 0.0)
	if on_flyover and not riding: target.y = Terrain.flyover(pos)
	if layers.roof.is_finite(): target.y = regions.TERRACE
	if motor_pool.air_time>0: target.y = motor_pool.air_time*4
	if motor_pool.depth>0: target.y -= motor_pool.depth
	if riding:
		if riding.circuit: target.y = riding.position.y
		elif riding.upper_deck: target.y = Terrain.flyover(pos)
		target += Vector3(riding.velocity.x,0,riding.velocity.y)*0.32+Vector3.UP*riding.altitude*0.54
		if not riding.flying:
			var pan := pad.stick(true)
			target += (camera.basis.x*pan.x-camera.basis.y*pan.y)*(70.0/layers.zoom)
	focus = focus.lerp(target,1-exp(-dt*8))
	var basis := camera.transform.basis
	var local_focus := basis.inverse()*focus
	shake = move_toward(shake,0,15*dt)
	var step := 1.0/layers.zoom
	local_focus.x = roundf(local_focus.x/step+randf_range(-shake,shake))*step
	local_focus.y = roundf(local_focus.y/step+randf_range(-shake,shake))*step
	camera.position = basis*(local_focus+Vector3(0,0,340 if layers.tall else 88))

func goal() -> Vector2:
	if family: return Vector2.INF
	if sandbox.prison: return sandbox.EXIT if sandbox.release else sandbox.PANEL
	if life.inside!="": return life.ROOM+Vector2(0,-2)
	if campaign.active or campaign.side>=0: return campaign.point()
	return missions.waypoint()

func objective() -> String:
	if family: return "MODE 2"
	if sandbox.prison: return "WEST EXIT" if sandbox.release else "YARD PANEL"
	if life.inside!="": return life.inside
	if campaign.active or campaign.side>=0: return campaign.title()
	if campaign.available(self): return "P   CAMPAIGN   /   RESUME STORY"
	return missions.objective()

func _pause_for_input_loss() -> void:
	pad.layout.cancel()
	pad.reset(self)
	arcade.pause_game()
	race.pause(self)
	# Tour Drive and street laps run in the world, outside both event state machines.
	if not is_node_ready() or not riding or not outcome.is_empty(): return
	if home.active or race.active or arcade.active or atelier.active or motor_pool.shop: return
	if settings.active or settings.running or hud.map.large or life.phone or campaign.planning or sandbox.menu: return
	if not missions.message.is_empty() or (story and story.choosing): return
	guard_street_input()
	settings.selection = 0
	settings.handle(self,KEY_ESCAPE)
	view.release()

func _connection_changed(id: int,connected: bool) -> void:
	if not connected and pad.device==id: _pause_for_input_loss()

func _input(event: InputEvent) -> void:
	if settings.running: return
	if event is InputEventKey and not event.echo and tour_drive.key(self,event.keycode,event.pressed): return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		pad.handle(self,event)
		home.watch(self)
		return
	if not arcade.active and event is InputEventMouseMotion and view.free_look(self):
		if view.captured: view.motion += event.screen_relative
		return
	if pad.layout.configuring():
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_ESCAPE,KEY_F2]: pad.layout.cancel()
			elif event.keycode==KEY_F3: pad.layout.restore_default()
			elif event.keycode==KEY_F4: pad.layout.start_pedals()
			if not pad.layout.configuring(): pad.finish_setup()
		return
	if not home.active and event is InputEventKey and event.keycode==KEY_F2 and event.pressed and not event.echo and not race.active and not atelier.active and not arcade.active:
		if not settings.active and not (life.phone or campaign.planning or sandbox.menu or motor_pool.shop or outcome!=""): settings.handle(self,KEY_ESCAPE)
		if settings.active and settings.report.is_empty(): pad.layout.start()
		return
	if (event is InputEventKey or event is InputEventMouseButton) and event.pressed and not (event is InputEventKey and event.echo):
		if arcade.active: arcade.pad_hints = false
		elif pad.active: pad.reset(self)
	route_input(event)
	home.watch(self)

func route_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_F11:
		if event.pressed and not event.echo:
			var window := get_window()
			if window.mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN]:
				window.mode = Window.MODE_WINDOWED
			else:
				window.mode = Window.MODE_FULLSCREEN
		return
	if home.active:
		home.input(self,event)
		return
	if home.stage>=0 and (race.state==race.FINISH or arcade.state in [arcade.RESULT,arcade.PAUSED]) and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_N:
		home.advance(self)
		return
	if arcade.active:
		arcade.input(self,event)
		hud.queue_redraw()
		return
	if atelier.active:
		atelier.input(self,event)
		hud.queue_redraw()
		return
	if event is InputEventKey and event.keycode==KEY_F8 and event.pressed and not event.echo:
		if (race.state==race.HUB and race.shore_selected()) or (not race.active and riding and riding.shore_setup):
			arcade.road_garage(self)
		else: atelier.open(self)
		return
	if race.active:
		race.input(self,event)
		hud.queue_redraw()
		return
	if hud.map.large and event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		hud.map.scroll_map(event.relative)
		return
	if hud.map.large and not settings.active and event is InputEventMouseButton and event.pressed:
		hud.map.navigate(pixels.get_mouse_position()/view.factor-hud.map.clip.position,event.button_index)
		return
	if event is InputEventKey and not event.echo:
		if outcome != "":
			if event.pressed and event.keycode == KEY_ENTER:
				restart()
			return
		if life.phone:
			if event.pressed: audio.play("ui",-21)
			if event.pressed: life.phone_key(self,event.keycode)
			return
		if campaign.planning:
			if event.pressed: campaign.plan_key(self,event.keycode)
			return
		if sandbox.menu:
			if event.pressed: sandbox.menu_key(self,event.keycode)
			return
		if motor_pool.shop:
			if event.pressed: motor_pool.shop_key(self,event.keycode)
			return
		if event.keycode==KEY_F12 and event.pressed and settings.report.is_empty():
			home.open(self)
			return
		if event.keycode==KEY_F1 and event.pressed and settings.report.is_empty():
			arcade.jet(self)
			return
		if event.keycode==KEY_F10 and event.pressed and settings.report.is_empty():
			arcade.open(self)
			return
		if event.keycode==KEY_F6 and event.pressed:
			race.open(self)
			return
		if settings.active or event.keycode == KEY_ESCAPE:
			if event.pressed:
				settings.handle(self,event.keycode)
			return
		if missions.message != "":
			if event.pressed and event.keycode in [KEY_E,KEY_ENTER]:
				missions.advance(self)
			return
		if story and story.choosing:
			if event.pressed: story.choose(self,event.keycode)
			return
		if story and story.peaceful:
			return
		if event.keycode == KEY_F3 and event.pressed:
			hud.profiler = not hud.profiler
		if event.keycode == KEY_M and event.pressed and not combat.wheel:
			hud.map.resize_map(not hud.map.large)
			audio.motor(false,0)
		if hud.map.large:
			if event.pressed and event.keycode in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
				hud.map.scroll_map({KEY_UP:Vector2.DOWN,KEY_DOWN:Vector2.UP,KEY_LEFT:Vector2.RIGHT,KEY_RIGHT:Vector2.LEFT}[event.keycode]*56)
			if event.keycode==KEY_F and event.pressed: hud.map.ride_bus()
			if event.keycode == KEY_V and event.pressed: life.filter = (life.filter+1)%3
			if event.keycode == KEY_SPACE and event.pressed:
				hud.map.atlas = not hud.map.atlas
			return
		if event.keycode==KEY_F4 and event.pressed and not combat.wheel:
			view.cycle(self)
			return
		if family:
			if not event.pressed: return
			if event.keycode==KEY_J and riding: audio.road.honk(self)
			if event.keycode in [KEY_E,KEY_F]:
				if riding:
					if riding.altitude<0.5: leave()
				else: _request_entry()
			return
		if event.pressed and event.keycode==KEY_F5 and progress.enabled:
			missions.notify(self,"GAME SAVED")
			story.save()
			return
		if event.pressed and event.keycode==KEY_F9 and progress.enabled:
			if not progress.read(self).is_empty(): get_tree().reload_current_scene()
			else: missions.notify(self,"NO VALID SAVE")
			return
		if event.keycode == KEY_P and event.pressed and not combat.wheel and not sandbox.prison and life.inside=="":
			audio.motor(false,0)
			life.option = 0
			audio.play("phone",-13)
			life.phone = true
			return
		if event.keycode == KEY_R and event.pressed and not sandbox.prison:
			restart()
		if event.keycode == KEY_SPACE and event.pressed and not combat.wheel:
			missions.drop(self)
		if event.keycode == KEY_I and event.pressed and not combat.wheel:
			sandbox.menu = true
			audio.motor(false,0)
			return
		if event.keycode == KEY_Q and event.pressed and combat.wheel:
			life.tab = -1000
			combat.page = (combat.page+1)%3
			combat.slot = combat.page*9
		if event.keycode == KEY_TAB:
			if event.pressed:
				life.tab = Time.get_ticks_msec()
				life.prior = combat.slot
			elif combat.wheel and Time.get_ticks_msec()-life.tab<200 and life.prior==combat.slot:
				life.switch(self)
			combat.wheel = event.pressed
			hud.queue_redraw()
		if not event.pressed or combat.wheel:
			return
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			combat.page = 0
			combat.slot = event.keycode - KEY_1
		if life.inside!="":
			if event.keycode==KEY_F: life.counter(self)
			if event.keycode==KEY_E: life.exit_room(self)
			if event.keycode==KEY_V: life.register(self)
			return
		if event.keycode == KEY_H and not stream.aboard and not sandbox.prison:
			var door := life.entrance(self)
			if door!="": life.enter(self,door)
		if event.keycode == KEY_C and not riding and not stream.aboard and motor_pool.air_time<=0:
			sandbox.crouch = not sandbox.crouch
		if event.keycode == KEY_X and wanted.stars>=3: end_run("BOOKED")
		if event.keycode == KEY_B and sandbox.prison and missions.cash>=500:
			missions.cash -= 500
			sandbox.prison = false
			pos = Vector2(457,-1100)
		if stream.aboard:
			if event.keycode==KEY_E: stream.transit(self)
			return
		if event.keycode == KEY_J and riding: audio.road.honk(self)
		if event.keycode == KEY_G: motor_pool.open(self)
		if event.keycode == KEY_F:
			if riding: motor_pool.action(self)
			elif not sandbox.prison and motor_pool.air_time<=0: _request_entry()
		if event.keycode == KEY_E: interact()

# Use the same capsule as foot contact, including both ends of long vehicles.
# Between two parked cars, let the player turn to choose a nearby door.
func nearest(extra := 0.0) -> Car:
	if layers.roof.is_finite() or stream.aboard: return null
	var best := INF
	var found: Car
	for car in cars:
		var delta := car.pos-pos
		var reach := maxf(5.15,car.half_axis+maxf(3.85,car.radius+ENTRY_REACH))+extra
		if delta.length_squared()>reach*reach: continue
		if family and not car.pilot.is_empty():
			if car.pilot not in ["traffic","coast"] or car.velocity.length_squared()>1.0: continue
		if car==sandbox.chopper or not car.visible or car.wreck or car.altitude>=0.5 or car.health<=0: continue
		if car.upper_deck!=on_flyover and Terrain.flyover(car.pos)>1.4: continue
		if story and not story.can_board(car): continue
		if car==missions.van and missions.stage<=Missions.Stage.CHASE: continue
		var toward := delta
		var gap: float
		if car.flying or car.category=="boat":
			gap = maxf(0,delta.length()-1.3)
			if gap>=3.85+extra: continue
		else:
			var axis := car.forward()
			toward -= axis*clampf(delta.dot(axis),-car.half_axis,car.half_axis)
			gap = toward.length()-car.radius
			if gap>maxf(3.85-car.radius,ENTRY_REACH)+extra: continue
			if not car.upper_deck and gap>0.35 and not clear_path(pos,pos+toward.normalized()*gap): continue
		if story and story.beat==Story.Beat.PICKUP and car==story.pickup and delta.length_squared()<3.85*3.85:
			return car
		var alignment := facing.dot(toward.normalized())
		var score := gap-0.28*alignment
		if gap<=1.8 and alignment>=0.7 and not car.flying and car.category!="boat":
			score -= 1.0
		if score<best:
			best = score
			found = car
	return found

func _cancel_entry() -> void:
	entry_target = null
	entry_left = 0.0

func _request_entry() -> void:
	_cancel_entry()
	if knocked_down>ENTRY_GRACE: return
	var car := nearest()
	if car and knocked_down<=0:
		_board(car)
		return
	entry_target = car if car else nearest(1.0)
	if entry_target: entry_left = ENTRY_GRACE

func _finish_entry(dt: float) -> void:
	entry_left -= dt
	if entry_left<=0 or not is_instance_valid(entry_target) or riding or stream.aboard or sandbox.prison or motor_pool.air_time>0 or (story and story.peaceful):
		_cancel_entry()
	elif knocked_down<=0 and nearest()==entry_target:
		_board(entry_target)

func interact() -> void:
	_cancel_entry()
	if sandbox.prison:
		sandbox.prison_action(self)
		return
	if motor_pool.air_time>0: return
	if campaign.interact(self): return
	if layers.access(self) or stream.transit(self): return
	if knocked_down>0:
		if not riding and not missions.near(self): _request_entry()
		return
	if missions.interact(self): return
	if riding:
		if riding.flying and riding.altitude>=0.5:
			motor_pool.bail(self)
		elif riding.altitude < 0.5:
			leave()
		return
	_request_entry()

func _board(car: Car) -> void:
	if tour_drive.stop>=0 and car==tour_drive.car and not riding: tour_drive.rebuild(self)
	_cancel_entry()
	sandbox.crouch = false
	if pad.active and pad.trigger(true)>0: pad.block_rt = true
	riding = car
	if family:
		# Stationary traffic can be driven in Mode 2 with no ejection or chase.
		riding.bypass.clear()
		riding.passing_id = 0
		riding.dwell = 0.0
		riding.door_open = false
	elif riding.pilot in ["traffic","coast","line","response"]: traffic.eject(self,riding)
	stream.claim(riding)
	if not family:
		sandbox.lose_id(self)
		if riding.category=="exotic" and not sandbox.unlocked and sandbox.disguise!="VALET JACKET":
			wanted.report(23)
		elif riding.pilot != "":
			sandbox.report(self,17)
	sandbox.unlocked = false
	sandbox.swim = false
	riding.pilot = "player"
	atelier.equip(riding)
	player.visible = false
	pos = riding.pos
	if riding.flying or riding.category=="boat": audio.play("ring",-15)

# Use the same two-dimensional hull as pedestrian contact. A curbside exit
# must not push the player back inside the car, across a fence or onto a car
# in the adjoining lane. Keep the separate boat and aircraft landing rules.
func _foot_space(point: Vector2,upper: bool) -> bool:
	if upper:
		if absf(point.x-576)>4.92 or absf(point.y)>=88: return false
	elif island.resolve(point,0.34,Vector2.INF)!=point: return false
	return _car_clear(point,upper,cars)

func _car_clear(point: Vector2,upper: bool,nearby: Array[Car]) -> bool:
	for car in nearby:
		if not is_instance_valid(car): continue
		if not car.visible or car.altitude>1.5 or point.distance_squared_to(car.pos)>144: continue
		if car.upper_deck!=upper and Terrain.flyover(point)>1.5: continue
		var relative := point-car.pos
		var axis := car.forward()
		var gap := relative-axis*clampf(relative.dot(axis),-car.half_axis,car.half_axis)
		if gap.length_squared()<pow(car.radius+0.34,2): return false
	return true

func _car_exit(car: Car) -> Vector2:
	var axis := car.forward()
	var side := axis.orthogonal()
	for along: float in [0,-1,1]:
		for sign_x: float in [1,-1]:
			var edge := car.pos+axis*along*car.half_axis+side*sign_x*car.radius
			var point := edge+side*sign_x*0.65
			var step := edge+side*sign_x*0.28
			if not car.upper_deck and island.resolve(step,0.24,Vector2.INF)!=step: continue
			if _foot_space(point,car.upper_deck): return point
	for end: float in [-1,1]:
		var point := car.pos+axis*end*(car.half_axis+car.radius+0.59)
		if _foot_space(point,car.upper_deck): return point
	return Vector2.INF

func leave() -> void:
	if riding==tour_drive.car and tour_drive.stop>=0:
		tour_drive.release()
		hot.clear()
	var offset := riding.forward().orthogonal()*(riding.radius+0.65)
	var landing := riding.pos + offset
	if not Island.land(landing):
		landing = riding.pos - offset
	if not riding.flying and riding.category!="boat":
		var door := _car_exit(riding)
		if door.is_finite(): landing = door
	if riding.kind=="submarine":
		motor_pool.diving = false
		motor_pool.depth = 0.0
		daylight.water.set_shader_parameter("depth_offset",0.0)
		ink.set_shader_parameter("dive",0.0)
		layers.reef.hide()
		riding.sync()
	if riding.category=="boat":
		for radius in range(1,9):
			for j in 16:
				var point := riding.pos+Vector2.from_angle(j*PI/8)*radius
				if Island.land(point):
					landing = point
					break
			if Island.land(landing): break
	if riding.kind == "seaplane" and riding.pos.distance_to(Island.PIER) < 10:
		landing = Island.PIER
	pos = island.resolve(landing,0.32,riding.pos) if not riding.upper_deck and Island.land(landing) else landing
	sandbox.swim = not Island.land(pos)
	on_flyover = riding.upper_deck
	if on_flyover: pos.x = clampf(pos.x,571.08,580.92)
	riding.pilot = ""
	motor_pool.hitch = null
	motor_pool.cables.hide()
	weather.search.hide()
	riding = null
	player.visible = true
	People.pose(player,pos,facing,0,clock)
	if sandbox.swim: _float_pose()
	elif on_flyover: player.position.y += Terrain.flyover(pos)
	if not layers.tall:
		layers.zoom = 15.0
		layers.project(self)

func _float_pose() -> void:
	var ahead := Vector3(facing.x,0,facing.y).normalized()
	if ahead.is_zero_approx(): ahead = Vector3.FORWARD
	var tilt := Basis(Vector3.UP.cross(ahead),1.08)
	player.transform = Transform3D(tilt*player.basis,Vector3(pos.x,-0.79+0.038*sin(clock*4),pos.y)-ahead*0.88)

func axis(positive: Key, negative: Key) -> float:
	return float(pressed(positive))-float(pressed(negative))

func pressed(k: Key) -> bool:
	return not street_keys.has(k) and Input.is_key_pressed(k)

func guard_street_input() -> void:
	tour_drive.keys.clear()
	street_keys.clear()
	for k in [KEY_W,KEY_S,KEY_A,KEY_D,KEY_SPACE,KEY_SHIFT,KEY_CTRL,KEY_Q,KEY_E]:
		if Input.is_key_pressed(k): street_keys[k] = true
	street_mouse = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)

func _motion(driving: bool) -> Vector2:
	if testing: return Vector2.ZERO
	if pad.active: return pad.movement(driving)
	return Vector2(axis(KEY_D,KEY_A),axis(KEY_S,KEY_W))

func braking() -> bool:
	return pressed(KEY_SPACE) or pad.button(JOY_BUTTON_A)

func running() -> bool:
	return pressed(KEY_SHIFT) or pad.button(JOY_BUTTON_B) or (not riding and pad.button(JOY_BUTTON_A))

func _process(dt: float) -> void:
	if arcade.state==arcade.PLAY and arcade.debug: arcade.training.stats(dt)

func _physics_process(dt: float) -> void:
	if not street_keys.is_empty():
		for k in street_keys.keys():
			if not Input.is_key_pressed(k): street_keys.erase(k)
	if street_mouse:
		street_mouse = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if not settings.running: pad.tick(self,dt)
	if tour_drive.stop>=0 and not tour_drive.ready(self): tour_drive.keys.clear()
	home.watch(self)
	if home.active:
		home.tick(self,dt)
		hud.queue_redraw()
		return
	if arcade.active:
		arcade.tick(self,dt)
		hud.queue_redraw()
		return
	if view.requested or view.active: view.sync_mode(self)
	hud.queue_redraw()
	if atelier.active:
		atelier.tick(dt,pad.stick(true).x if pad.active else 0.0)
		return
	if race.active:
		race.tick(self,dt)
		return
	if motor_pool.shop and riding:
		motor_pool.preview(self,dt)
		return
	if life.phone or campaign.planning or sandbox.menu or settings.active or outcome != "" or missions.message != "" or hud.map.large or (story and story.choosing):
		_cancel_entry()
		return
	if combat.wheel:
		_cancel_entry()
		audio.motor(false,0)
		if Time.get_ticks_msec()-life.tab>=200: combat.select(pad.pointer(self))
		return
	clock += dt
	progress.update(self,dt)
	audio.tune(self)
	if view.active and view.focused: view.look(self,dt)
	if life.inside!="":
		_cancel_entry()
		var walk := view.walk(_motion(false))
		if walk!=Vector2.ZERO and (not view.active or view.mode>=2): facing = walk.normalized()
		pos = life.ROOM+(pos-life.ROOM+walk*dt*4).clamp(Vector2(-8,-1.65),Vector2(8,6))
		People.pose(player,pos,facing,walk.length()*4,clock)
		follow(dt)
		return
	if not family and (not story or not story.peaceful):
		life.update(self,dt)
		campaign.update(self,dt)
	if not family: missions.update(self,dt)
	if missions.message != "" or (story and story.choosing): return
	stream.update(self,dt)
	layers.update(self,dt)
	weather.update(self,dt)
	if not family:
		motor_pool.update(self,dt)
		sandbox.update(self,dt)
	knocked_down = maxf(0,knocked_down-dt)
	if entry_left>0: _finish_entry(dt)
	if not street_mouse and not family and knocked_down <= 0 and not stream.aboard:
		combat.update(self,dt)
	else:
		combat.aiming = false
	if not family: wanted.update(self,dt)
	if outcome != "":
		return
	var input := _motion(riding!=null)
	if riding:
		var skill := 3 if riding.flying else 0
		var bonus := float(life.heroes[life.current].skills[skill])*0.001
		if skill==0 and life.current==0: bonus += 0.05
		var lift := -pad.stick(true).y if pad.active else axis(KEY_SHIFT,KEY_CTRL)
		if tour_drive.driving(self): tour_drive.drive(self,dt)
		else: riding.drive(dt,-input.y,input.x,not riding.flying and braking(),lift,running(),bonus)
	elif not stream.aboard:
		var walk := view.walk(input)
		var speed := 6.6 if running() else 3.6
		if knocked_down > 0:
			walk = Vector2.ZERO
		if walk != Vector2.ZERO and not combat.aiming and (not view.active or view.mode>=2):
			facing = walk.normalized()
		speed *= 1+float(life.heroes[life.current].skills[2])*0.0015
		if sandbox.crouch: speed *= 0.52
		if sandbox.coffee>0: speed *= 1.34
		if layers.roof.is_finite():
			pos += walk*speed*dt
			var ledge := (pos-layers.roof).abs()
			if ledge.x>regions.LEDGE.x or ledge.y>regions.LEDGE.y:
				layers.roof = Vector2.INF
				motor_pool.air_time = 5.5
				motor_pool.canopy.show()
		else:
			var previous := pos
			sandbox.move(self,walk,speed,dt)
			if on_flyover and absf(previous.x-576)<5.65 and absf(pos.y)<88:
				pos.x = clampf(pos.x,571.08,580.92)
			var elevation := Terrain.flyover(pos)
			if elevation<=0: on_flyover = false
			elif elevation<0.53 and absf(walk.y)>0.3: on_flyover = true
			_on_foot_contacts()
		People.pose(player,pos,facing,walk.length()*speed,clock,combat.aiming,knocked_down>0,
			sandbox.crouch and not sandbox.swim and motor_pool.air_time<=0)
		if layers.roof.is_finite(): player.position.y = regions.TERRACE+0.04
		player.position.y += maxf(0,motor_pool.air_time*4)
		if sandbox.swim: _float_pose()
		elif on_flyover: player.position.y += Terrain.flyover(pos)
	traffic.update(self,dt)
	simulating.clear()
	for car in cars:
		if car.sleeping():
			continue
		simulating.append(car)
		var before := car.pos
		car.tick(dt)
		if story and car == riding:
			story.gate_contact(self,car,before)
		if car.category=="boat":
			if Island.land(car.pos) and not regions.underpass(car.pos):
				car.pos = before
				car.velocity *= -0.22
			car.pos = car.pos.clamp(-Terrain.LIMIT,Terrain.LIMIT)
		elif car.flying or (car.altitude>1.5 and car!=tour_drive.car):
			car.pos = car.pos.clamp(-Terrain.LIMIT,Terrain.LIMIT)
		elif car.pos != before and not (story and car == story.junk and story.beat == Story.Beat.DECOY):
			if not family: stream.landmarks.strike(self,car,before)
			var corrected := _resolve_chassis(car,before)
			if corrected!=car.pos:
				var n := car.pos.direction_to(corrected)
				var hit := -car.velocity.dot(n)
				car.pos = corrected
				if hit > 0:
					# Keep glancing scrapes, but arrest direct impacts instead
					# of steering a car around a narrow trunk under throttle.
					car.velocity = Vector2.ZERO if hit>=0.84*car.velocity.length() else car.velocity.slide(n)*0.78
				if not family and hit > 5 and car.cooldown <= 0 and not (story and story.peaceful):
					car.damage(hit*1.9)
					for i in 5:
						effects.particle(effects.cube(Color("ffc867") if i%2 else Color("87e0ff")),car.position+Vector3.UP,Vector3(randf_range(-4,4),4,randf_range(-4,4)),0.48,true,Vector3(0.12,0.1,0.28))
					car.cooldown = 0.45
					if car == riding:
						if car.category in ["bike","quad"] and hit>12:
							leave()
							knocked_down = 1.3
							hurt(18)
						if car.flying or car.category=="boat": audio.play("impact")
						else: audio.collision(hit)
						shake = 2.5
	_collisions()
	for car in simulating:
		car.sync()
		if car==riding and car.kind=="submarine": car.position.y -= motor_pool.depth
	if riding:
		pos = riding.pos
	hot.tick(self,dt)
	# Attach each cone to the current physics pose, including the collision response.
	people.drivers(self)
	daylight.update(self,dt)
	weather.lamps(self,clock)
	weather.tracks.track(riding,dt,braking(),weather.rain)
	if tour_drive.driving(self): tour_drive.present(self,dt)
	else: audio.update_vehicle(self,dt,-input.y)
	effects.update(dt)
	follow(dt)

func _on_foot_contacts() -> void:
	var level := Terrain.flyover(pos) if on_flyover else Terrain.floor_level(pos)
	for car in cars:
		var reach := car.half_axis+car.radius+0.35
		if pos.distance_squared_to(car.pos)>reach*reach or not car.visible or absf(car.position.y-level)>1.5:
			continue
		var direction := car.forward()
		var nearest_point := car.pos+direction*clampf((pos-car.pos).dot(direction),-car.half_axis,car.half_axis)
		var gap := pos-nearest_point
		if gap.length() >= car.radius+0.34:
			continue
		var normal := gap.normalized() if gap != Vector2.ZERO else direction.orthogonal()
		var impact := car.velocity.dot(normal)
		var extra := 0.0
		if not family and impact > 5.0 and knocked_down <= 0:
			knocked_down = 0.75
			extra = 1.3
			hurt(roundi(impact*1.5))
			audio.play("impact")
		var pushed := nearest_point+normal*(car.radius+0.34+extra)
		if on_flyover:
			pos = Vector2(clampf(pushed.x,571.08,580.92),pushed.y)
			if Terrain.flyover(pos)<=0: on_flyover = false
		else: pos = island.resolve(pushed,0.32,pos)

func _resolve_chassis(car: Car,previous: Vector2) -> Vector2:
	if car.upper_deck and car.altitude<0.3 and absf(car.pos.y)<88:
		var span := maxf(0.0,5.3-car.radius-absf(car.forward().x)*car.half_axis)
		return Vector2(clampf(car.pos.x,576-span,576+span),car.pos.y)
	var travel := car.pos-previous
	var steps := maxi(1,ceili(travel.length()/maxf(0.27,car.radius*0.78)))
	var f := car.forward()
	var nose := f*car.half_axis
	var long_body := car.half_axis>car.radius*1.8 and not car.flying
	# Sweep wall samples and the oriented tree contact together. At distant
	# coordinates a relative float comparison can miss centimetres of travel.
	for i in steps:
		var target := car.pos if i==steps-1 else previous+travel*(float(i+1)/steps)
		var result := island.resolve_walls(target,car.radius,previous)
		for end in (4 if long_body else 2):
			var offset := nose*(1.0 if end<2 else 0.5)
			if end%2: offset = -offset
			var point := result+offset
			var resolved := island.resolve_walls(point,car.radius,previous+offset)
			if point!=resolved: result += resolved-point
		result = island.vegetation.chassis(result,f,car.half_axis+car.radius,car.radius)
		if result!=target: return result
	return car.pos

func _collisions() -> void:
	# Sweep along the highway. Keep stable spawn order for gameplay and the scene tree.
	# Native Vector2 sorting avoids repeated script callbacks. The second
	# component is a deterministic tie breaker, including at road crossings.
	sweep_order.clear()
	for i in cars.size():
		var car := cars[i]
		if car.visible and car.altitude<=1.5:
			sweep_order.append(Vector2(car.pos.x-car.radius-car.half_axis,i))
	sweep_order.sort()
	for i in sweep_order.size():
		var a := cars[int(sweep_order[i].y)]
		var reach := a.radius+a.half_axis
		for j in range(i+1,sweep_order.size()):
			if sweep_order[j].x>a.pos.x+reach: break
			var b := cars[int(sweep_order[j].y)]
			if a.pilot.is_empty() and b.pilot.is_empty() and a.velocity==Vector2.ZERO and b.velocity==Vector2.ZERO: continue
			var range_limit := reach+b.radius+b.half_axis
			if a.pos.distance_squared_to(b.pos)>range_limit*range_limit: continue
			if absf(a.position.y-b.position.y)>2.3: continue
			# Continuous capsule spines close the gaps between discrete samples
			# at bus flanks and on diagonal approaches.
			var axis_a := a.forward()*a.half_axis
			var axis_b := b.forward()*b.half_axis
			var points := Geometry3D.get_closest_points_between_segments(
				Vector3(a.pos.x-axis_a.x,0,a.pos.y-axis_a.y),Vector3(a.pos.x+axis_a.x,0,a.pos.y+axis_a.y),
				Vector3(b.pos.x-axis_b.x,0,b.pos.y-axis_b.y),Vector3(b.pos.x+axis_b.x,0,b.pos.y+axis_b.y))
			var difference := points[0]-points[1]
			var overlap := a.radius+b.radius-difference.length()
			if overlap <= 0:
				continue
			var normal := Vector2(difference.x,difference.z).normalized()
			if difference.length_squared()<0.000001:
				normal = b.pos.direction_to(a.pos)
				if normal==Vector2.ZERO: normal = a.forward().orthogonal()
			var prior_a := a.pos
			var prior_b := b.pos
			a.pos += normal*overlap*0.51
			b.pos -= normal*overlap*0.51
			if not a.flying and a.category!="boat": a.pos = _resolve_chassis(a,prior_a)
			if not b.flying and b.category!="boat": b.pos = _resolve_chassis(b,prior_b)
			if a.pilot.is_empty():
				a.sync()
			if b.pilot.is_empty():
				b.sync()
			var impact := -(a.velocity-b.velocity).dot(normal)
			if impact > 0:
				a.velocity += normal*impact*0.68
				b.velocity -= normal*impact*0.68
			if family or (story and story.peaceful): continue
			if impact > 4 and a.cooldown <= 0 and b.cooldown <= 0:
				a.cooldown = 0.36
				b.cooldown = 0.36
				missions.impact(self,a,b,impact)
				for car: Car in [a,b]:
					if story and car == story.junk and story.beat == Story.Beat.DECOY:
						continue
					if car != missions.van or missions.stage > Missions.Stage.CHASE:
						car.damage(impact*1.8)
				if pos.distance_to(a.pos) < 26:
					shake = minf(impact*0.15,3)
					audio.collision(impact)


func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and pad:
		_pause_for_input_loss()
	if what==NOTIFICATION_WM_CLOSE_REQUEST and not arcade.active and not race.site and story and progress.enabled and outcome.is_empty():
		story.save()

func _exit_tree() -> void:
	view.release()
	if home.preview.view: home.preview.close()
	if arcade.garage.view: arcade.garage.close()
	if arcade.arena: arcade.arena.dispose()
	# Release instance references while the 4.3 dummy renderer still owns mesh storage.
	if DisplayServer.get_name()=="headless":
		for node: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
			var resource := node.mesh
			if resource: node.mesh = null

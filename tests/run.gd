extends SceneTree
const Game := preload("res://main.gd")
const Scene := preload("res://main.tscn")
var count := 0
var errors := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		push_error(label)
		errors += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	preload("res://tests/grandprix.gd").new().verify(self)
	var game: Game = Scene.instantiate()
	game.missions = Game.Missions.new()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/assets.gd").new().verify(game,check)
	preload("res://tests/city.gd").new().verify(game,check)
	preload("res://tests/streetlife.gd").new().verify(game,check)
	check(game.regions.grammar.landmarks.size()==20 and game.regions.grammar.rules.size()==5,"district blocks")
	check(game.regions.elevation(Vector2(576,0),true)==6 and game.regions.elevation(Vector2(576,0),false)==0,"two-level junction")
	for side in [-1,1]:
		var lane := Game.Traffic.rounded(game.regions.lane(1,side))
		var peak := 0.0
		var tunnel := false
		var clear := true
		for i in lane.size():
			var dir := lane[i-1].direction_to(lane[i])
			for j in range(0,ceili(lane[i-1].distance_to(lane[i])),2):
				var p := lane[i-1]+dir*j
				peak = maxf(peak,game.regions.elevation(p,absf(dir.y)>0.66))
				if absf(p.x-655)<2 and absf(p.y)<6: tunnel = true
				if game.island.resolve(p,1.2,Vector2.INF)!=p: clear = false
		check(clear,"clear lane "+str(side))
		check((peak==6 and not tunnel) if side==-1 else (peak==0 and tunnel),"stacked traffic splines")
	check(game.regions.districts.size()==5,"five regions")
	check_coast(game)
	check_streets(game)
	check_frontages(game)
	controller_checks(game)
	check_lanes(game)
	check(game.regions.cell(Vector2(-1,128)) == Vector2i(-1,1),"signed grid")
	for p in [Vector2(578,0),Vector2(-610,0),Vector2(50,-512),Vector2(50,-1100),Vector2(0,0)]:
		game.stream.focus(p,true)
		check(game.stream.active.size()<=9 and Game.Island.land(p),"bounded region window")
	check(game.stream.get_child_count()<=16,"cell node recycling")
	check(game.pixels.size == Vector2i(640,360),"native resolution")
	check(game.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and Engine.max_fps == 60,"nearest and cap")
	check(ProjectSettings.get_setting("display/window/size/mode")==Window.MODE_FULLSCREEN,"start fullscreen")
	check(root.content_scale_stretch==Window.CONTENT_SCALE_STRETCH_FRACTIONAL,"fit between integer multiples")
	check(root.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_IGNORE,"fill the entire client area")
	game.focus = Vector3(1.003,0,2.432)
	game.follow(0)
	var snapped := game.camera.transform.basis.inverse()*game.camera.position/Game.STEP
	check(absf(snapped.x-roundf(snapped.x)) < 0.001 and absf(snapped.y-roundf(snapped.y)) < 0.001,"pixel locked camera")
	var angles := {}
	for i in 16:
		var projected := Vector2.from_angle(i*PI/8)
		var dir := (projected/Vector2(1,0.57735)).rotated(-PI/4)
		game.People.pose(game.player,game.pos,dir,0,0,true)
		angles[game.player.frame] = true
	check(angles.size() == 16,"all aiming frames reachable")
	check(game.people.sheets.is_empty(),"3D actors do not allocate unused sprite sheets")
	for variant in 12:
		var sprite := game.people.spawn(variant)
		# Let Godot finish the Sprite3D's deferred mesh initialization.
		root.add_child(sprite)
		sprite.queue_free()
	check(game.people.sheets.size() == 12,"three body templates and four accessory sets")
	for sheet: ImageTexture in game.people.sheets.values():
		check(sheet.get_size() == Vector2(512,352),"sheet has all animations")
	check(game.camera.projection == Camera3D.PROJECTION_ORTHOGONAL,"orthographic")
	check(is_equal_approx(game.camera.rotation_degrees.y,45.0) and is_equal_approx(game.camera.rotation_degrees.x,Game.PITCH),"isometric yaw and pitch")
	check(ProjectSettings.get_setting("display/window/vsync/vsync_mode") == 1,"VSync")
	check(Game.Island.land(Vector2(50,-130)) and not Game.Island.land(Vector2(40,-130)),"north bridge footprint")
	game.settings.handle(game,KEY_ESCAPE)
	check(game.settings.active and game.settings.vsync == 0,"pause defaults")
	game.settings.handle(game,KEY_DOWN)
	for i in 3:
		game.settings.handle(game,KEY_RIGHT)
		check(game.settings.vsync == (i+1)%3,"VSync cycles")
	game.settings.selection = 3
	game.settings.handle(game,KEY_LEFT)
	var old_clock := game.daylight.seconds
	game.daylight.update(game,5)
	check(game.daylight.seconds == old_clock,"clock held")
	game.settings.handle(game,KEY_RIGHT)
	game.settings.handle(game,KEY_ESCAPE)
	check_language(game)
	var outfits := {}
	for i in 36:
		outfits[str(Game.People.palette(i))] = true
	check(outfits.size() == 36,"unique NPC palettes")
	for key: String in Game.Fleet.SPECS:
		check(game.fleet.model(key,3).get_surface_count() == 1,key)
	for id: String in Game.Fleet.registry:
		var spec: Dictionary = Game.Fleet.registry[id]
		if not spec.has("spawn"): continue
		var p := Vector2(spec.spawn[0],spec.spawn[1])
		var water: bool = spec.type=="boat"
		check((not Game.Island.land(p) or game.regions.channel(p)) if water else game.island.resolve(p,spec["size"][0]*0.5,Vector2.INF)==p,"clear spaces "+id)
	check(Game.Fleet.registry.size() >= 50,"fleet registry")
	var truck := game.spawn("tow",Vector2(810,435),0)
	var load_car := game.spawn("compact",Vector2(810,428),0)
	load_car.puncture()
	check(load_car.flat,"tire failure")
	check(game.motor_pool.hook(game,truck) and game.motor_pool.hitch==load_car,"tow attachment")
	game.motor_pool.hook(game,truck)
	var a := game.spawn("pickup",Vector2(500,500),0)
	var b := game.spawn("sedan",Vector2(503,500),0)
	var fragment_start := game.effects.live.size()
	a.damage(42)
	check(a.lost == 2 and game.effects.live.size() == fragment_start+2,"two real fragments")
	a.damage(90)
	check(a.lost == 4 and not a.wreck and a.fuse > 0,"delayed fire")
	for i in 125:
		a.tick(1.0/60)
	check(a.wreck and b.fuse > 0,"chain ignition")
	b.tick(2.1)
	check(b.wreck,"secondary explosion")
	var car := game.spawn("supercar",Vector2(600,600),0)
	car.pilot = "player"
	for i in 100:
		car.drive(1.0/60,1,0,false)
		car.tick(1.0/60)
	check(car.velocity.length() > 14 and car.pos.y > 610,"acceleration")
	car.drive(0.1,1,1,true)
	check(car.heading < 0 and car.velocity.x > car.forward().x*car.velocity.length(),"drift")
	check(game.island.parking.size() > 40,"populated lots")
	check(game.traffic.walkers.size() == 40,"sidewalk population")
	for node: Vector2 in game.traffic.sidewalks:
		for dst: Vector2 in game.traffic.sidewalks[node]:
			check(game.traffic.sidewalks[dst].has(node),"reciprocal crossing")
	for path: PackedVector2Array in game.traffic.routes:
		check(path.size() == 36,"four sampled corners")
		for i in path.size():
			check(Game.Island.land(path[i]),"route stays on island")
			var first := path[i-1].direction_to(path[i])
			var second := path[i].direction_to(path[(i+1)%path.size()])
			check(first.dot(second) > 0.9,"smooth intersection")
	var npc: Game.Car = game.cars[game.island.parking.size()]
	var start := npc.pos
	for i in 120:
		game._physics_process(1.0/60)
	check(start.distance_to(npc.pos)>4,"traffic actually moves")
	check(game.island.resolve(Vector2(0,-27.3),0.5,Vector2(0,-26)) != Vector2(0,-27.3),"walls resolve")
	check(game.wanted.stars == 0,"clean record")
	for i in 6:
		game.wanted.points = Game.Wanted.LEVELS[i]-1
		check(game.wanted.stars == i,"star boundary")
		game.wanted.report(1)
		check(game.wanted.stars == i+1,"star escalation")
	game.wanted.update(game,0.1)
	check(game.wanted.units[0].car.kind == "swat","high heat dispatch")
	game.wanted.quiet = 0
	game.wanted.update(game,0.5)
	check(game.wanted.stars == 6,"manhunt persists")
	game.wanted.clear(game)
	game.wanted.report(1)
	game.wanted.update(game,0.1)
	var cop: Dictionary = game.wanted.units[0]
	cop.pos = game.pos
	cop.out = true
	for i in 55:
		game.wanted.update(game,1.0/60)
	check(game.outcome == "BOOKED","arrest")
	game.restart()
	game.hurt(100)
	check(game.outcome == "WASTED" and game.ink.get_shader_parameter("monochrome"),"freeze and monochrome")
	game.restart()
	check(game.health == 100 and game.outcome == "" and game.wanted.stars == 0,"reset")
	for i in 9:
		game.combat.select(Vector2(320,180)+80*Vector2.from_angle(i*TAU/9-PI/2))
		check(game.combat.slot == i,"radial sector")
		game.combat.select(Game.Combat.sector_center(i))
		check(game.combat.slot == i,"wheel label selects its sector")
	game.combat.slot = 3
	game.combat.strike(game,Vector2.RIGHT)
	check(game.wanted.stars > 0,"noise response")
	check(not game.clear_path(Vector2(0,-19),Vector2(0,-42)),"buildings block sight")
	game.daylight.seconds = 899.5
	game.daylight.update(game,0.5)
	check(game.daylight.sunset > 0.8,"sunset")
	game.daylight.update(game,300)
	check(game.daylight.night > 0.98 and game.daylight.seconds == 0,"20 minute wraparound")
	check(game.daylight.lamps[0].visible and game.daylight.headlights[0].visible,"night lights")
	game.wanted.clear(game)
	var parked := game.nearest()
	check(parked == null,"avoid remote boarding")
	var pickup: Game.Car = game.cars[game.island.parking.size()-3]
	check(pickup.sleeping(),"parked idle skip")
	game.pos = pickup.pos + Vector2(0,1.9)
	game._on_foot_contacts()
	check(game.pos.distance_to(pickup.pos) > 2.5,"foot versus car footprint")
	var previous := pickup.pos
	pickup.pos = Vector2(-3,-25.25)
	pickup.heading = PI
	var resolved := game._resolve_chassis(pickup,Vector2(-3,-25))
	check(resolved.y > -25.25,"front bumper versus diner")
	pickup.pos = previous
	pickup.heading = 0
	game.pos = Game.Island.START
	missions(game)
	preload("res://tests/city.gd").new().impact(game,check)
	game.free()
	player_controls()
	perspective_controls()
	story_arc()
	sandbox_checks()
	print("Regional mission checks")
	regional_checks()
	print("Profile round trip")
	await save_checks()
	print("RetroDrive: %d checks, %d failed" % [count,errors])
	quit(1 if errors else 0)

func missions(game: Game) -> void:
	var m := game.missions
	check(m.cash == 500 and m.stage == Game.Missions.Stage.BRIAN,"initial status")
	game.interact()
	check(m.message != "" and m.speaker == "BRIAN","talk to Brian")
	var t := game.clock
	game._physics_process(1.0/60)
	check(game.clock == t,"dialogue pause")
	game.interact()
	game.interact()
	game.pos = Vector2(-3,-19)
	game.interact()
	check(game.riding != null and game.riding.kind == "pickup","enter pickup")
	game.pos = Game.Island.DALE-Vector2(4,0)
	game.riding.pos = game.pos
	game.interact()
	game.interact()
	game.interact()
	check(m.stage == Game.Missions.Stage.CHASE and m.van.pilot == "dale","Dale flees")
	var start := m.van.pos
	for i in 90:
		game._physics_process(1.0/60)
	check(m.van.pos.distance_to(start)>5,"van exits the lot")
	for i in 4:
		m.van.pos = Vector2(26,45)
		m.van.velocity = Vector2.ZERO
		m.van.heading = 0
		game.riding.pos = Vector2(26,40.25)
		game.riding.velocity = Vector2(0,7)
		game.riding.heading = 0
		game.clock += 1.0
		game.riding.cooldown = 0
		m.van.cooldown = 0
		game._collisions()
		check(m.rams == i+1,"real collision counts once")
	check(m.stage == Game.Missions.Stage.CARGO and m.cash == 1000,"rent collected")
	game.interact()
	game.interact()
	game.leave()
	game.pos = Game.Island.PARK
	game.interact()
	game.interact()
	game.interact()
	check(m.stage == Game.Missions.Stage.PIER and not m.cargo.visible,"collected cargo")
	game.pos = Game.Island.PIER
	check(Game.Island.land(game.pos),"boarding point on pier")
	game.interact()
	m.update(game,0.01)
	check(game.riding == m.plane and m.stage == Game.Missions.Stage.DROP,"seaplane boarding")
	for i in 160:
		m.plane.drive(1.0/60,1,0,false,1)
		m.plane.tick(1.0/60)
	check(m.plane.altitude > 8,"takeoff")
	m.drop(game)
	m.update(game,2)
	check(m.deliveries == 0,"miss is recoverable")
	m.plane.altitude = 6.0
	m.plane.velocity = Vector2(0,14)
	m.plane.pos = Game.Island.BEACH - m.plane.velocity
	check(m.landing(m.plane.pos,m.plane.velocity,6) == Game.Island.BEACH,"momentum prediction")
	for j in 2:
		m.drop(game)
		m.update(game,0.5)
		check(m.parcels[0].node.position.z == Game.Island.BEACH.y-7,"inherited velocity")
		m.update(game,0.6)
	check(m.stage == Game.Missions.Stage.DONE and m.cash == 2000,"two deliveries paid")

const Arc := Game.Story
const Props := Arc.Props
const Beat := Arc.Beat
const CHECKPOINT := "res://.godot/arc-test.json"

func fresh_game() -> Game:
	var world: Game = Scene.instantiate()
	world.story.save_path = CHECKPOINT
	root.add_child(world)
	world.set_physics_process(false)
	return world

func press(world: Game,key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	world._input(event)

func hold_forward(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_W
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func finish_lines(world: Game) -> void:
	for i in 12:
		if world.story.message.is_empty(): return
		press(world,KEY_ENTER)
	check(false,"stuck dialogue")

func perspective_controls() -> void:
	var g: Game = Scene.instantiate()
	g.story.save_path = ""
	root.add_child(g)
	g.set_physics_process(false)
	var dt := 1.0/60
	g.pos = Vector2(80,0)
	g.facing = Vector2.UP
	g._physics_process(dt)
	pad_button(g,JOY_BUTTON_LEFT_STICK,true)
	pad_button(g,JOY_BUTTON_LEFT_STICK,true)
	pad_button(g,JOY_BUTTON_LEFT_STICK,false)
	check(g.view.active and not g.sandbox.crouch and g.camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"L3 toggles exactly once")
	check(not g.People.rig_for(g.player).visible and g.camera.position.y>1.35,"first person eye above pavement without clipping head")
	var start := g.pos
	pad_axis(g,JOY_AXIS_RIGHT_X,1)
	for i in 21: g._physics_process(dt)
	pad_axis(g,JOY_AXIS_RIGHT_X,0)
	check(g.view.forward().x>0.72 and g.pos.is_equal_approx(start),"turn head without walking")
	check(g.view.forward().rotated(g.hud.map.bearing()).is_equal_approx(Vector2.UP),"first person minimap bearing")
	pad_axis(g,JOY_AXIS_LEFT_Y,-1)
	for i in 9: g._physics_process(dt)
	pad_axis(g,JOY_AXIS_LEFT_Y,0)
	check(start.direction_to(g.pos).dot(g.view.forward())>0.99,"walk relative to eye")
	tap(g,JOY_BUTTON_RIGHT_SHOULDER)
	for i in 8: g._physics_process(dt)
	check(g.sandbox.crouch and g.view.eye<1.34,"RB crouch lowers eye")
	tap(g,JOY_BUTTON_START)
	check(not g.view.free_look(g),"pause frees cursor")
	tap(g,JOY_BUTTON_B)
	var at := Vector2(87,-4)
	var van := g.spawn("van",at,PI/2)
	var mask := van.layers
	g.pos = at+Vector2(0,van.radius+0.75)
	tap(g,JOY_BUTTON_Y)
	g._physics_process(dt)
	check(g.riding==van and g.view.cabin.visible and not g.sandbox.crouch,"first person Y enters van")
	check(g.view.forward().dot(van.forward())>0.999 and van.visible and van.layers&g.camera.cull_mask==0,"view along chassis, gameplay car remains visible")
	pad_axis(g,JOY_AXIS_LEFT_X,0.85)
	g._physics_process(dt)
	pad_axis(g,JOY_AXIS_LEFT_X,0)
	check(g.view.cabin.steering>0 and is_instance_valid(g.view.cabin.shell.mesh),"steer in cockpit")
	check(g.pixels.size==Vector2i(1280,720),"high resolution cabin")
	tap(g,JOY_BUTTON_LEFT_STICK)
	var near := g.camera.position.distance_to(van.position)
	check(g.view.mode==2 and van.layers==mask and not g.view.cabin.visible,"close chase exterior")
	tap(g,JOY_BUTTON_LEFT_STICK)
	check(g.view.mode==3 and g.camera.position.distance_to(van.position)>=near,"wide chase exterior")
	tap(g,JOY_BUTTON_LEFT_STICK)
	check(g.camera.projection==Camera3D.PROJECTION_ORTHOGONAL and not g.view.cabin.visible and van.layers==mask and g.riding==van,"switch while driving restores body")
	press(g,KEY_F4)
	press(g,KEY_E)
	g._physics_process(dt)
	check(not g.riding and g.view.active and van.layers==mask and not g.view.mounted,"keyboard exit in first person")
	for kind in ["scooter","metro","seaplane","speedboat"]:
		var car := g.spawn(kind,at,0.0)
		g.story._seat(g,car)
		check(g.view.cabin.bars==(kind=="scooter") and g.view.cabin.visible and g.camera.position.is_finite(),"cab of "+kind)
		car.pilot = ""
		g.riding = null
	g.stream.aboard = true
	g.follow(dt)
	check(g.view.cabin.train and g.camera.position.y>9,"train forward view")
	g.stream.aboard = false
	g.player.show()
	g.life.enter(g,"SAFEHOUSE")
	g._physics_process(dt)
	check(g.life.enclosure.is_visible_in_tree() and g.view.forward().y< -0.99,"first person interior faces counter")
	g.life.exit_room(g)
	g._physics_process(dt)
	for i in 3: press(g,KEY_F4)
	check(not g.view.active and g.People.rig_for(g.player).visible and not g.life.enclosure.visible,"return to isometric on foot")
	check(is_equal_approx(g.camera.size,360/g.layers.zoom) and g.camera.far==180,"restore pixel projection")
	street_regressions(g)
	g.free()

func street_regressions(g: Game) -> void:
	var layout := g.regions.neighborhoods
	var skipped := 0
	var tested := 0
	for rows: Array in layout.parking.values():
		for row: Array in rows:
			var axis := Vector2(sin(row[1]),cos(row[1]))
			for d: float in [-2.6,0,2.6]:
				if layout.canopy_clear(row[0]+axis*d,0.1): skipped+=1
				tested+=1
	check(tested>=4200 and skipped==0,"tree exclusions at bumper, seat and trunk of each driveway")
	var signals := g.traffic.junctions
	signals.tick(2)
	var bus := g.spawn("metro",Vector2(-50,-6),PI/2)
	var half := bus.radius+bus.half_axis
	bus.pos.x -= 4.5+2.86+half
	bus.sync()
	var other := g.spawn("taxi",Vector2(-36,-6),PI/2)
	var cars: Array[Game.Car] = [bus,other]
	g.traffic.index_cars(cars)
	check(signals.cap(bus,9.0,g.traffic)<0.01,"bus waits on green for tail clearance")
	other.pos.y = -2
	g.traffic.index_cars(cars)
	check(signals.cap(bus,9.0,g.traffic)==9.0,"adjacent queue does not block an open lane")
	other.heading = 0
	other.pos = Vector2(-50,-6)
	g.traffic.index_cars(cars)
	check(signals.cap(bus,9.0,g.traffic)<0.01,"wait for cross traffic on green")
	bus.pos.x+=0.015
	signals.tick(10.1)
	check(signals.cap(bus,9.0,g.traffic)==0,"amber cannot release a stationary queue a centimetre past the stop mark")
	signals.tick(2)
	var turner := g.spawn("taxi",Vector2(-40.35,2),-PI/2)
	turner.path = g.traffic.routes[0]
	turner.cursor = 27
	other.pos = Vector2(-50,-2)
	other.heading = PI/2
	other.sync()
	cars = [turner,other]
	g.traffic.index_cars(cars)
	check(signals.cap(turner,10.0,g.traffic)<0.6,"a stopped car on the rounded turn blocks entry")
	other.pos = Vector2(-30,-7)
	other.sync()
	g.traffic.index_cars(cars)
	check(signals.cap(turner,10.0,g.traffic)==10,"the turn opens as the obstruction clears")
	bus.pos.x+=4.0
	check(signals.cap(bus,9.0,g.traffic)==9.0,"never stop a committed bus at a line behind it")
	g.pos = Vector2(1,-6)
	var lights := g.daylight
	lights.seconds = 0
	lights.rate = 0
	lights.refresh = 0
	lights.update(g,1.0)
	var batch := lights.pools.multimesh
	check(lights.pools.visible and batch.visible_instance_count>lights.lamps.size(),"night pools independent of dynamic light slots")
	var first := batch.get_instance_transform(0)
	g.pos.x += 24
	lights.update(g,0.4)
	check(first==batch.get_instance_transform(0),"moving past another lamp keeps pool fixed")
	g.story._seat(g,bus)
	for i in 20:
		lights.align_headlights(g,1.0/60)
	check(lights.holders[0]==bus and lights.brightness[0]==1 and lights.headlights[0].light_energy>0,"player retains full headlight pair")
	check(lights.beams.multimesh.visible_instance_count>0,"steady bumper light independent of long throw")
	lights.seconds = 570
	lights.update(g,1.0)
	check(not lights.pools.visible and not lights.beams.visible and not lights.headlights[0].visible,"no daytime lamp residue")

func player_controls() -> void:
	var g: Game = Scene.instantiate()
	g.story.save_path = ""
	root.add_child(g)
	g.set_physics_process(false)
	var dt := 1.0/60
	# Exercise the same input, physics and animation sequence used in play.
	for hero in 2:
		g.pos = Vector2(80,0)
		if hero==0: press(g,KEY_C)
		else: tap(g,JOY_BUTTON_RIGHT_SHOULDER)
		pad_axis(g,JOY_AXIS_LEFT_X,0.85)
		for i in 25: g._physics_process(dt)
		var rig := g.People.rig_for(g.player)
		check(g.sandbox.crouch and rig.playing=="walk","moving in stealth "+rig.body_name)
		pad_axis(g,JOY_AXIS_LEFT_X,0)
		for low in [true,false]:
			for i in 25: g._physics_process(dt)
			var sk := rig.skeleton
			var head := sk.get_bone_global_pose(sk.find_bone("Head")).origin.y
			check(rig.playing=="idle" and (head>1.08 and head<1.31 if low else head>1.34),"natural stopped pose "+rig.body_name)
			for side in ["Left","Right"]:
				var palm := sk.get_bone_global_pose(sk.find_bone(side+"Hand")).origin.y
				var foot := sk.get_bone_global_pose(sk.find_bone(side+"Foot")).origin.y
				check(palm<head-0.3 and absf(foot-0.08)<0.05,"hands down and feet planted "+side+rig.body_name)
			if low: tap(g,JOY_BUTTON_RIGHT_SHOULDER)
		if hero==0: g.life.switch(g)
	var at := Vector2(87,-4)
	var van := g.spawn("van",at,PI/2)
	var nose := van.half_axis+van.radius
	g.pos = at+Vector2(nose+1.9,0)
	press(g,KEY_C)
	press(g,KEY_E)
	check(g.riding==van and not g.sandbox.crouch,"E at front bumper, clears crouch")
	if g.riding: tap(g,JOY_BUTTON_Y)
	g.pos = at-Vector2(nose+1.9,0)
	tap(g,JOY_BUTTON_Y)
	check(g.riding==van,"Y at rear bumper")
	if g.riding: press(g,KEY_E)
	g.pos = at+Vector2(0,van.radius+1.5)
	var fence := Rect2(at+Vector2(-1,van.radius+0.6),Vector2(2,0.2))
	g.island.add_wall(fence)
	press(g,KEY_E)
	check(not g.riding and not g.entry_target,"no entry through fence")
	g.island.remove_wall(fence)
	var other := g.spawn("taxi",g.pos+Vector2(0,2.5),PI/2)
	g.facing = Vector2.UP
	check(g.nearest()==van,"look toward van between cars")
	g.facing = Vector2.DOWN
	check(g.nearest()==other,"look toward taxi between cars")
	other.pos = g.pos+Vector2(0,other.radius+0.42)
	g.facing = Vector2.UP
	check(g.nearest()==van,"choose the door ahead with another car immediately behind")
	other.hide()
	g.pos = at+Vector2(0,van.radius+g.ENTRY_REACH+0.3)
	press(g,KEY_E)
	check(not g.riding and g.entry_target==van,"early tap latches only approaching vehicle")
	for i in 20: g._physics_process(dt)
	check(not g.riding and not g.entry_target,"entry window expires")
	tap(g,JOY_BUTTON_Y)
	pad_axis(g,JOY_AXIS_LEFT_X,0.72)
	pad_axis(g,JOY_AXIS_LEFT_Y,-0.72)
	for i in 16: g._physics_process(dt)
	check(g.riding==van and not g.entry_target,"single Y tap while walking to door")
	if g.riding: g.leave()
	van.pos = g.story.Props.BOOTH
	g.pos = van.pos+Vector2(0,-1.5)
	press(g,KEY_E)
	check(g.riding==van and g.story.beat==Beat.LEDGER,"board at marker that requires a vehicle")
	if g.riding: g.leave()
	van.pos = g.regions.RAIL[0]
	van.pilot = "traffic"
	g.pos = van.pos+Vector2(0,1.8)
	var count_before := g.traffic.walkers.size()
	pad_axis(g,JOY_AXIS_TRIGGER_RIGHT,0.8)
	tap(g,JOY_BUTTON_X)
	check(g.pad.trigger(true)==0,"no held trigger on direct entry")
	check(g.riding==van and van.pilot=="player" and not g.stream.aboard and g.traffic.walkers.size()==count_before+1,"X takes occupied vehicle at a station")
	if g.riding: g.leave()
	g.pos = van.pos+Vector2(0,1.8)
	press(g,KEY_F)
	check(g.riding==van and not g.stream.aboard,"F takes parked vehicle at a station")
	if g.riding: g.leave()
	van.wreck = true
	press(g,KEY_F)
	check(g.riding!=van,"wreck cannot be boarded")
	g.free()

func story_arc() -> void:
	if FileAccess.file_exists(CHECKPOINT):
		DirAccess.remove_absolute(CHECKPOINT)
	var world := fresh_game()
	var arc := world.story
	check(world.pos == Arc.START and world.nearest() == arc.pickup,"start by yellow pickup")
	check(not world.traffic.allow_diner_stops and arc.props.gates.size()==4,"tolls closed")
	press(world,KEY_E)
	check(world.riding == arc.pickup,"first entry")
	var prior_pos := world.pos
	var prior_beat := arc.beat
	world.testing = true
	press(world,KEY_F6)
	world.race.selection = 6
	press(world,KEY_ENTER)
	world._physics_process(0.1)
	press(world,KEY_ESCAPE)
	press(world,KEY_BACKSPACE)
	press(world,KEY_ESCAPE)
	world.testing = false
	check(not world.race.active and world.pos==prior_pos and world.riding==arc.pickup and arc.beat==prior_beat,"race quit preserves story seat and checkpoint")
	world.pos = Props.BOOTH
	arc.pickup.pos = world.pos
	press(world,KEY_E)
	check(arc.beat == Beat.FOLLOW and arc.message != "","ledger briefing")
	finish_lines(world)
	var initial := arc.van.pos
	for i in 100:
		world._physics_process(1.0/60)
	check(arc.van.pos.distance_to(initial)>6,"Dale departs")
	world.pos = Vector2(3,-99)
	arc.pickup.pos = world.pos
	var longest_step := 0.0
	for i in 1800:
		var previous := arc.van.pos
		world._physics_process(1.0/60)
		longest_step = maxf(longest_step,previous.distance_to(arc.van.pos))
		if arc.beat == Beat.LEDGER_CHOICE: break
	check(longest_step < 1.0,"Dale drives the route without recovery")
	check(arc.beat == Beat.LEDGER_CHOICE,"harbor rendezvous")
	finish_lines(world)
	press(world,KEY_2)
	check(arc.beat == Beat.DECOY and not arc.garage_open,"garage waits for the splash")
	world.free()
	world = fresh_game()
	arc = world.story
	check(arc.beat == Beat.DECOY and arc.ledger=="fudge","1A restored from disk")
	press(world,KEY_E)
	arc.pickup.pos = Vector2(0,-115.55)
	arc.pickup.velocity = Vector2.UP*11
	for i in 65:
		world._physics_process(1.0/60)
	check(arc.beat == Beat.IMPOUND and arc.garage_open and arc.cash == 500,"pier shove without payment")
	finish_lines(world)
	if world.riding: world.leave()
	world.wanted.raise_stars(2)
	world.pos = Vector2(-50,46)
	world.wanted.update(world,0.1)
	check(world.wanted.lost_lock and world.wanted.units.is_empty(),"police lose alley lock")
	world.pos = Vector2(-50,0)
	world.wanted.update(world,0.1)
	check(not world.wanted.lost_lock and world.wanted.units.size()==1,"patrol reacquires on road")
	world.wanted.clear(world)
	world.pos = Props.DINER
	arc.last_pos = world.pos
	arc.update(world,3.1)
	check(world.wanted.stars == 1 and arc.warned,"loitering")
	world.wanted.clear(world)
	arc.pickup.pos = Vector2(-84,-6)
	arc._seat(world,arc.pickup)
	arc.pickup.velocity = Vector2.RIGHT*12
	arc.update(world,0.05)
	check(arc.roadblock != null and arc.roadblock.pos.x == -50,"roadblock predicts the next junction")
	world.pos = Vector2(-50,46)
	arc.update(world,0.05)
	check(arc.roadblock == null,"block loses alley lock")
	world.leave()
	world.pos = Props.SENSOR + Vector2(0,-6)
	press(world,KEY_TAB)
	world.combat.select(Vector2(320,180)+Vector2.from_angle(8*TAU/9-PI/2)*84)
	press_release(world,KEY_TAB)
	check(world.combat.slot == Game.Combat.BAGEL,"bagel wheel sector")
	world.combat.strike(world,Vector2.DOWN)
	check(arc.disabled and not arc.alarm and world.wanted.stars == 0,"nonlethal sensor override")
	world.pos = Props.KEY
	press(world,KEY_E)
	check(arc.beat == Beat.DEACON,"impound key")
	finish_lines(world)
	world.pos = Props.BARGE
	press(world,KEY_E)
	finish_lines(world)
	check(arc.beat == Beat.FLIGHT and world.daylight.sunset > 0.8,"sunset conversation")
	world.pos = Game.Island.PIER
	press(world,KEY_E)
	check(world.riding == arc.plane,"board at pier")
	for index in [0,0,2,1]:
		arc.plane.altitude = 6
		arc.plane.velocity = Vector2(0,14)
		arc.plane.pos = Props.DROPS[index]-arc.plane.velocity
		press(world,KEY_SPACE)
		arc.update(world,0.5)
		check(is_equal_approx(arc.parcels[0].node.position.z,Props.DROPS[index].y-7.0),"crate momentum")
		if index==1:
			press(world,KEY_SPACE)
			world.leave()
		arc.update(world,0.55)
		if index==0: check(arc.supplied == 1,"unique pad credit")
	check(arc.beat == Beat.HAULER and arc.supplied==7,"three deliveries")
	finish_lines(world)
	arc.update(world,0.6)
	check(arc.parcels.is_empty() and arc.beat == Beat.HAULER,"late crate lands after exit without extra credit")
	world.pos = Arc.HAUL + Vector2(0,-2)
	press(world,KEY_E)
	arc.update(world,0.1)
	check(world.riding == arc.hauler and world.wanted.stars >= 4,"truck triggers SWAT")
	for i in 4:
		var dir := Vector2.DOWN if i<2 else Vector2.RIGHT
		arc.hauler.heading = 0 if i<2 else PI/2
		arc.hauler.pos = Props.GATES[i]-dir*3
		arc.hauler.velocity = dir*4
		arc.gate_contact(world,arc.hauler,arc.hauler.pos-dir*0.1)
		check(arc.props.gates[i].visible,"low-speed contact keeps barrier")
		arc.hauler.velocity = dir*15
		arc.gate_contact(world,arc.hauler,arc.hauler.pos-dir*0.1)
		check(not arc.props.gates[i].visible,"high-speed breach")
		check(world.traffic.allow_diner_stops == (i==3),"only final breach frees lanes")
	check(world.traffic.dining.size()==2,"drivers leave the loop")
	finish_lines(world)
	world.leave()
	world.pos = Arc.GRID + Vector2(0,-2)
	check(world.nearest()==arc.pickup,"night grid pickup takes priority over public transit")
	press(world,KEY_E)
	arc.update(world,0.1)
	finish_lines(world)
	check(arc.beat == Beat.RACE and world.daylight.night>0.9,"night race")
	for i in 1800:
		arc.pickup.pos = arc.vic.pos - arc.vic.forward()*9
		world.pos = arc.pickup.pos
		world._physics_process(1.0/60)
		if arc.beat != Beat.RACE: break
	check(arc.beat == Beat.RECKONING and arc.vic.fuse>0 and arc.vic.lost == 4,"expired toll crash")
	world.pos = Props.BRIDGE+Vector2(0,6)
	press(world,KEY_E)
	finish_lines(world)
	check(arc.choosing,"final choice available")
	press(world,KEY_B)
	world.free()
	world = fresh_game()
	arc = world.story
	check(arc.ending == "anchor" and arc.beat == Beat.HANDOFF,"1D anchor restored")
	press(world,KEY_E)
	finish_lines(world)
	world.pos = Props.BARREL
	press(world,KEY_E)
	check(world.pos == Props.BARREL and arc.props.fire.visible,"watch the ledger burn before driving")
	finish_lines(world)
	check(arc.peaceful and world.riding == arc.pickup and arc.pickup.tint == 10,"patched door and quiet coast")
	hold_forward(true)
	for i in 600:
		world._physics_process(1.0/60)
		if arc.beat != Beat.DAWN: break
	hold_forward(false)
	check(arc.hud_opacity == 0 and arc.beat == Beat.RECEIPT,"distance driven fades HUD")
	press(world,KEY_M)
	check(not world.hud.map.large,"receipt cannot pause behind an invisible map")
	for i in 420:
		world._physics_process(1.0/60)
		if arc.beat == Beat.CHANGE: break
	for diner: Game.Car in world.traffic.dining:
		check(diner.pilot.is_empty() and diner.pos.distance_to(diner.path[-1])<1.0,"AI arrives at the diner")
	check(arc.beat == Beat.CHANGE and arc.props.counter.visible,"exact change tableau")
	finish_lines(world)
	world.free()
	world = fresh_game()
	arc = world.story
	check(arc.beat==Beat.FREE and world.traffic.allow_diner_stops,"permanent island unlock")
	check(is_equal_approx(arc.cash,498.94),"exact change paid once and saved")
	world.restart()
	check(arc.van.get_child_count()==1 and is_equal_approx(arc.cash,498.94),"retries neither stack paint nor charge twice")
	arc.beat = Beat.FINAL_CHOICE
	press(world,KEY_A)
	finish_lines(world)
	press(world,KEY_E)
	world.free()
	world = fresh_game()
	arc = world.story
	check(arc.ending=="crown" and arc.cash==9999999 and world.traffic.fearful,"crown and mood persist")
	arc.beat = Beat.LEDGER_CHOICE
	arc.cash = 500
	press(world,KEY_1)
	arc.van.damage(125)
	arc.van.tick(2.1)
	arc.update(world,0.1)
	check(arc.cash == 900 and world.wanted.stars==2 and arc.beat==Beat.IMPOUND,"smash pays 400 and adds two stars")
	finish_lines(world)
	world.wanted.clear(world)
	arc.disabled = false
	world.pos = Props.SENSOR+Vector2.UP*4
	press(world,KEY_4)
	arc.update(world,0.1)
	check(arc.alarm and world.wanted.stars == 5,"impound alarm")
	world.free()
	DirAccess.remove_absolute(CHECKPOINT)

func press_release(world: Game,key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = false
	world._input(event)

func check_language(game: Game) -> void:
	var language := Game.Language
	var original_path: String = language.settings_path
	var original_selection: int = language.selected
	language.settings_path = "res://.godot/language-test.cfg"
	language.selected = 0
	game.settings.selection = 5
	var signs_before: Array = game.island.sign_meshes.values()
	var cruiser := game.spawn("cruiser",Vector2(500,500),0)
	var english_mesh := cruiser.mesh
	game.settings.handle(game,KEY_RIGHT)
	check(language.get_text("LANGUAGE") == "NYELV","pause switches to Hungarian")
	check(cruiser.mesh != english_mesh and game.island.sign_meshes.values() != signs_before,"world lettering refreshes")
	check(language.get_text(game.missions.objective()).contains("HÁTRALÉK"),"legacy objective translated")
	var story: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://src/missions/weight_of_no_chains/story.json"))
	for section: Array in story.values():
		for line: Array in section:
			check(language.get_text(line[1]) != line[1],"story dialogue translated")
	var bits := preload("res://art/letters.gd")
	for accent: String in bits.ACCENTED:
		var pixels := 0
		for x in 5:
			pixels |= bits.display_column(accent,x) & 7
		check(pixels != 0,"pixel accent "+accent)
	language.selected = 0
	language.load_setting()
	check(language.selected == 1,"Hungarian preference survives reload")
	game.settings.handle(game,KEY_LEFT)
	check(language.get_text("LANGUAGE") == "LANGUAGE" and cruiser.mesh == english_mesh,"switch back to English")
	game.cars.erase(cruiser)
	cruiser.free()
	DirAccess.remove_absolute(language.settings_path)
	language.settings_path = original_path
	language.selected = original_selection
	game.island.refresh_signs()

func sandbox_checks() -> void:
	var game := fresh_game()
	for key: String in game.audio.LENGTH.keys()+game.audio.MOTORS.keys():
		check(game.audio.synth(key).data.size()>500,"PCM "+key)
	for id in [1,2,3]:
		var track := game.audio.program(id)
		check(track.loop_end==track.data.size() and track.loop_end>64000,"radio "+str(id))
	var sim := game.sandbox
	check(Game.Combat.catalog.size()>=18 and sim.gear.size()>=10,"catalogs")
	game.pos = Vector2(0,140)
	var boat := game.spawn("speedboat",game.pos,PI)
	game.interact()
	check(game.riding==boat,"board from water")
	game.interact()
	check(sim.swim and game.pos.y>130,"exit to water")
	game.pos = Vector2(0,112.1)
	sim.move(game,Vector2.UP,3,0.2)
	check(not sim.swim,"swim ashore")
	var sub: Game.Car
	for craft: Game.Car in game.cars:
		if craft.kind=="submarine": sub = craft
	game.pos = sub.pos+Vector2(-1,0)
	sim.move(game,Vector2.RIGHT,3,0.1)
	check(sim.swim,"swim to mini-sub")
	press(game,KEY_E)
	check(game.riding==sub,"board mini-sub from water")
	press(game,KEY_F)
	game.motor_pool.update(game,1.5)
	game.layers.update(game,0.1)
	check(game.motor_pool.depth==4 and game.layers.reef.visible,"submerged reef")
	var money := game.missions.cash
	game.pos = game.motor_pool.WRECKS[0]
	game.motor_pool.update(game,0.01)
	game.motor_pool.update(game,0.01)
	check(game.missions.cash==money+650,"one salvage claim")
	press(game,KEY_F)
	game.motor_pool.update(game,1.5)
	check(game.motor_pool.depth==0,"submarine surfaces")
	game.leave()
	var npc := game.traffic.walkers[0]
	game.pos = npc.pos
	sim.report(game,10)
	check(sim.call_time>0 and game.wanted.stars==0,"pending call")
	sim.lose_id(game)
	check(sim.call_time==0,"witness lost")
	game.story._seat(game,game.story.pickup)
	game.riding.velocity = game.riding.forward()*13
	game.wanted.raise_stars(3)
	sim.police(game,0.1)
	check(sim.spike.visible,"spike strips")
	game.riding.position = sim.spike.position
	sim.police(game,0.1)
	check(game.riding.flat,"strip contact")
	game.end_run("BOOKED")
	game.restart()
	check(sim.prison and game.pos==sim.YARD,"prison transfer")
	game.pos = sim.PANEL
	game.interact()
	game.pos = sim.EXIT
	game.interact()
	check(not sim.prison and game.wanted.stars==2,"breakout")
	game.free()

func regional_checks() -> void:
	var g := fresh_game()
	var c := g.campaign
	c.start(g)
	check(not c.active,"Act 1 before expansion")
	for venue: String in g.life.VENUES:
		var entrance: Vector2 = g.life.VENUES[venue]
		check(Game.Island.land(entrance) and g.island.resolve(entrance,0.32,Vector2.INF).distance_to(entrance)<2.8,"entry "+venue)
	var start := g.pos
	press(g,KEY_TAB)
	press_release(g,KEY_TAB)
	check(g.life.current==1 and g.pos!=start,"Tab switches to Mari")
	g.life.train(4,5)
	press(g,KEY_TAB)
	press_release(g,KEY_TAB)
	check(g.life.current==0 and g.pos==start and g.life.heroes[1].skills[4]==5,"return to Jason")
	g.story.beat = Beat.FREE
	g.pos = g.life.VENUES.SAFEHOUSE
	press(g,KEY_H)
	g.pos = g.life.ROOM
	press(g,KEY_F)
	check(g.life.owned.has("SAFEHOUSE"),"safehouse deed")
	press(g,KEY_E)
	press(g,KEY_P)
	g.life.app = 1
	press(g,KEY_ENTER)
	var map := g.hud.map
	map.navigate(map.WORLD_CENTER+Vector2(10,0),MOUSE_BUTTON_WHEEL_UP)
	map.navigate(map.WORLD_CENTER+Vector2(10,0),MOUSE_BUTTON_LEFT)
	check(is_equal_approx(g.life.gps.x,10.0/map.SCALE),"atlas pointer inverse")
	press(g,KEY_M)
	check(c.chapters.size()>=10 and c.encounters.size()>=15,"regional routes")
	check(c.payout(10000,0)==8000 and c.payout(10000,1)==6500,"crew percentages")
	c.start(g)
	print("Checking campaign paths")
	for chapter: Dictionary in c.chapters:
		finish_lines(g)
		check(Game.Language.Hungarian.TEXT.has(chapter.line),"translated "+chapter.title)
		for row: Array in chapter.steps:
			var p := Vector2(row[1],row[2])
			check(Game.Language.Hungarian.TEXT.has(c.hint()),"translated objective "+row[0])
			check(c.point()==p,"target "+row[0])
			g.pos = p
			var kind: String = row[3]
			if kind=="roof": g.layers.roof = p
			if kind=="stealth" or kind=="vault": g.sandbox.crouch = true
			if kind=="boat": check(g.regions.channel(p),"channel "+row[0])
			elif kind not in ["roof","air"]:
				check(Game.Island.land(p) and g.island.resolve(p,0.32,Vector2.INF).distance_to(p)<3,"reachable "+row[0])
			if kind in ["road","boat","air","plane","escape","fast","jump"] or (kind in ["prep","vault"] and not c.quiet):
				var vehicle: String = {"boat":"airboat","plane":"prop","air":"prop","prep":"armored","vault":"armored"}.get(kind,"pickup")
				var car := g.spawn(vehicle,p,0)
				car.velocity = Vector2(16,0)
				if kind in ["air","jump"]: car.altitude = 5
				g.story._seat(g,car)
			check(c.interact(g),"stage "+kind)
			if kind=="board":
				check(c.planning,"board opened")
				if chapter.heist==2:
					press(g,KEY_LEFT)
					press(g,KEY_DOWN)
				press(g,KEY_ENTER)
			if g.riding: g.leave()
			g.layers.roof = Vector2.INF
	check(not c.active and c.index==12,"regional finale")
	test_highways(g)
	print("Checking contracts")
	for i in c.encounters.size():
		c.contract(g,i)
		check(c.side==i and c.point().is_finite(),"contract "+str(i))
		if c.encounters[i].size()>4:
			var model := "jet" if c.encounters[i][3]=="air" else "pickup"
			var car := g.spawn(model,c.point(),0)
			g.story._seat(g,car)
			if car.flying: car.altitude = 7
			var before := g.missions.cash
			for p: Vector2 in c.route.duplicate():
				if not car.flying: check(Game.Island.land(p),"race checkpoint")
				g.pos = p
				car.pos = p
				c.update(g,0.05)
			check(c.side<0 and g.missions.cash==before+1800,"coastal race payout")
			car.altitude = 0
			g.leave()
		c.stop_side(g)
	g.free()

func save_checks() -> void:
	var path := "res://.godot/roundtrip.json"
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	var g := fresh_game()
	g.progress.path = path
	g.progress.enabled = true
	g.progress.setup(g)
	g.story.beat = Beat.FREE
	g.story.ending = "anchor"
	g.story.ledger = "fudge"
	g.story.cash = 54321.75
	g.life.switch(g)
	g.life.heroes[0].hair = 2
	g.life.heroes[1].skills[4] = 33.25
	g.life.owned.CLUB = true
	g.life.discovered = [0,1,2,3]
	g.life.post("NIGHT SHIFT")
	g.life.gps = Game.Terrain.towns["SKYLINE"]
	g.life.station = 2
	g.campaign.index = 3
	g.campaign.step = 2
	g.campaign.active = true
	g.campaign.quiet = true
	g.campaign.crew = 1
	g.campaign.gear = true
	g.sandbox.disguise = "VALET JACKET"
	g.sandbox.inventory.MEDKIT = 1
	var car := g.spawn("lowrider",Vector2(502,0),0.5,3)
	car.mods.TURBO = true
	car.trunk.COFFEE = 2
	g.story._seat(g,car)
	print("Writing extended profile")
	g.story.save()
	check(FileAccess.file_exists(path),"atomic save")
	g.free()
	var restored: Game = Scene.instantiate()
	restored.progress.path = path
	root.add_child(restored)
	restored.set_physics_process(false)
	check(restored.story.beat==Beat.FREE and restored.story.ending=="anchor" and restored.story.ledger=="fudge","arc persistence")
	check(restored.story.cash==54321.75 and restored.life.owned.has("CLUB"),"ownership")
	check(restored.life.gps==Game.Terrain.towns["SKYLINE"],"restore town waypoint")
	check(restored.life.feed[0]=="NIGHT SHIFT" and restored.life.station==2 and restored.life.discovered.size()==4,"phone")
	check(restored.life.current==1 and restored.life.heroes[0].hair==2 and restored.life.heroes[1].skills[4]==33.25,"both heroes")
	check(restored.campaign.active and restored.campaign.step==2 and restored.campaign.index==3 and restored.campaign.gear and restored.campaign.quiet and restored.campaign.crew==1,"heist state")
	check(restored.riding!=null and restored.riding.mods.has("TURBO") and restored.riding.trunk.COFFEE==2 and restored.motor_pool.garage.size()==1,"garage load")
	check(restored.sandbox.inventory.MEDKIT==1 and restored.sandbox.disguise=="VALET JACKET","inventory load")
	print("Simulating loaded session")
	restored._physics_process(1.0/60)
	restored.story.save()
	check(not restored.progress.read(restored).is_empty(),"save after resume")
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	check(restored.progress.read(restored).is_empty(),"reject invalid saves")
	# A load in the game always crosses the end of a frame. Exercise deferred
	# sprite updates and the regional traffic lifecycle before closing the scene.
	await process_frame
	await process_frame
	print("Unloading the regional session")
	restored.stream.focus(Vector2.ZERO,true)
	check(restored.stream.active.size()<=9,"unload after resume")
	restored.pos = Game.Island.START
	restored.stream.update(restored,0.01)
	check(restored.stream.visitors.is_empty() and restored.stream.pedestrians.is_empty(),"release regional actors")
	await process_frame
	print("Detaching restored scene")
	root.remove_child(restored)
	print("Releasing loaded session")
	restored.free()
	DirAccess.remove_absolute(path)

func check_coast(g: Game) -> void:
	const t := Game.Terrain
	var length := 0.0
	var sea := 0.0
	var raised := false
	for path: PackedVector2Array in t.routes:
		var connected := true
		var paved := true
		for i in range(1,path.size()):
			var d := path[i-1].distance_to(path[i])
			length += d
			if not t.dry(path[i]):
				sea += d
				if t.floor_level(path[i])>3.2 and g.regions.underpass(path[i]): raised = true
			if not Game.Island.land(path[i]): connected = false
			if i%5==0:
				for sign_x: float in [-5.8,5.8]:
					var at: Vector2 = path[i]+t._edge(path,i)*sign_x
					if t.height(at)>0.06: paved = false
		check(connected and paved,"continuous drivable route "+str(path[0]))
	check(raised,"water continues beneath elevated causeways")
	check(length>42000 and sea>3500,"coastal network and causeways")
	for center: Vector2 in t.towns.values():
		check(t.dry(center) and t.road_distance(center)<0.1,"town access "+str(center))
	for x in range(-1140,-325,16):
		for side: float in [-1,1]:
			var p := Vector2(x,side*t.river(side*x))
			check(not t.dry(p) and g.regions.underpass(p),"open river "+str(p))
	for p: Vector2 in g.motor_pool.WRECKS:
		check(not Game.Island.land(p),"salvage below water "+str(p))
	var summit := Vector2(248,-1944)
	check(t.height(summit)>40 and not t.dry(Vector2(-50,-1680)),"mountain and inland lake")
	var car := g.spawn("pickup",summit,0)
	car.sync()
	check(is_equal_approx(car.position.y,0.08+t.height(summit)),"vehicle follows the slope")
	g.cars.erase(car)
	car.mesh = null
	car.queue_free()
	var left := Game.Island.Geometry.new()
	var right := Game.Island.Geometry.new()
	t.bake(Vector2i(1,-16),left,[])
	t.bake(Vector2i(2,-16),right,[])
	var joined := left.points.size()>=1089 and right.points.size()>=1089
	if joined:
		for i in 33:
			if left.points[i*33+32]!=right.points[i*33]: joined = false
	check(joined,"ridge cell seam")
	print("Archipelago ",t.towns.size()," towns, ",roundi(length)," m of roads, ",roundi(sea)," m over water")

func test_highways(g: Game) -> void:
	var v := g.stream.regions.villages
	var map := g.hud.map
	var stop := g.story.START
	g.pos = stop
	g.wanted.clear(g)
	g.story.beat = g.story.Beat.FREE
	g.campaign.active = false
	check(v.buildings>=100 and v.landings.size()>=12,"settlements and boat access")
	var sample := {}
	var vans := 0
	var total := 0
	for path: PackedVector2Array in Game.Terrain.routes:
		for i in range(22,path.size()-22,5):
			for sign_x in [-1,1]:
				var model := g.stream.coastal_model(path[i],sign_x)
				sample[model] = true
				total+=1
				if model in ["ambulance","van"]: vans+=1
	check(sample.size()==g.stream.PUBLIC_CARS.size() and vans*12<total,"coastal model variety and rare vans")
	for name: String in Game.Terrain.towns:
		var center: Vector2 = Game.Terrain.towns[name]
		var trip := g.stream.regions.navigator.route(stop,center)
		check(trip.size()>8 and trip[-1].distance_to(center)<1.1,"GPS from trailers to "+name)
		check(not v.bays[name].is_empty(),"pick up a ride at "+name)
		for parked: Vector2 in v.bays[name]:
			check(g.island.resolve(parked,1.15,Vector2.INF)==parked,"parking in "+name)
	map.resize_map(true)
	g.pos = Vector2(50,-512)
	g.life.gps = Game.Terrain.towns["SALT CREEK"]
	check(map.gps_distance()>g.pos.distance_to(g.life.gps)+50 and map.directions.size()>90,"routed GPS to Salt Creek")
	g.life.gps = Vector2(4000,2900)
	map.gps_distance()
	check(map.directions.is_empty(),"land navigation never draws a fallback line across open water")
	g.pos = stop
	g.life.gps = Game.Terrain.towns["SUNSET KEY"]
	g.wanted.raise_stars(2)
	map.ride_bus()
	check(g.pos==stop and map.large,"no bus during pursuit")
	g.wanted.clear(g)
	map.ride_bus()
	check(not map.large and g.stream.town_name=="SUNSET KEY" and g.nearest()!=null,"bus to Sunset Key")
	g.interact()
	check(g.riding!=null,"board market vehicle")
	if g.riding: g.leave()
	map.resize_map(true)
	g.life.gps = stop
	map.ride_bus()
	check(not map.large and g.pos==stop,"bus to trailers")
	for dock: Dictionary in Game.Terrain.docks:
		check(Game.Island.land(dock.pier) and Game.Terrain.floor_level(dock.pier)>0,"walkable pier")
	g.pos = Game.Terrain.docks[0].pier
	g.stream.update(g,1)
	check(g.stream.moored!=null and g.nearest()==g.stream.moored,"coastal launch")
	var berth := g.stream.moored
	g.interact()
	g.pos = stop
	g.stream.update(g,1)
	check(g.riding==berth and g.cars.has(berth),"claimed craft survives cell change")
	g.leave()
	g.pos = stop
	g.stream.update(g,1)
	print("Market buildings ",v.buildings,", boat launches ",v.landings.size())

func check_streets(game: Game) -> void:
	const t := Game.Terrain
	var plan := game.regions.streets
	var clear := true
	for p: Vector3 in plan.lamps:
		var at := Vector2(p.x,p.z)
		if t.road_distance(at)<7.2 or plan.on_grid(at,-0.6): clear = false
	check(clear,"streetlights stay outside crossing lanes")
	check(plan.on_grid(Vector2(50,-716)) and plan.on_grid(Vector2(50,-808)),"runway shoulder and causeway included in road mask")
	check(not plan.on_grid(Vector2(-832,70)),"no phantom bridge at the Glades boundary")
	var separate := false
	var peak := 0.0
	for path: PackedVector2Array in t.routes:
		for i in range(4,path.size(),11):
			var p := path[i]
			if t.road_distance(p,t.routes.find(path),i)>10: separate = true
			for side: float in [-1,1]:
				var v := t._edge(path,i)*side
				for d in range(12,65,8):
					var at := p+v*d
					peak = maxf(peak,absf(t.height(at)-t.height(at+v*4)))
	check(separate,"junction test excludes the current stretch")
	check(peak<6.0,"no abrupt walls beside the causeways")
	for p: Vector2 in [Vector2(50,-512),Vector2(44,-1425),Vector2(-597,-1494),Vector2(870,-2567),Vector2(1884,0)]:
		game.stream.focus(p,true)
		var count := 0
		var bad := 0
		for node: Node3D in game.stream.active.values():
			for slot in range(1,node.get_child_count()):
				var mm: MultiMesh = node.get_child(slot).multimesh
				if mm==null: continue
				for i in mm.instance_count:
					var pose := mm.get_instance_transform(i)
					var foot := pose.origin-pose.basis.y*0.5
					var at := Vector2(foot.x,foot.z)
					if plan.on_grid(at,1.3) or t.road_distance(at)<7.7: bad+=1
					count+=1
		check(count>100 and bad==0,"regional planting and lane clearance "+str(p))
	game.stream.focus(game.pos,true)

func check_frontages(game: Game) -> void:
	var layout := game.regions.neighborhoods
	var count := [0,0,0,0,0,0]
	var parking := 0
	var safe := true
	var collision := true
	for list: Array in layout.parcels.values():
		for row: Array in list:
			var frame: Transform2D = row[0]
			count[row[3]]+=1
			for dx: float in [-6,6]:
				for dz: float in [-4.5,4.5]:
					var at := frame*Vector2(dx,dz)
					if not Game.Terrain.dry(at) or layout.plan.on_grid(at,1) or Game.Terrain.road_distance(at)<7.4: safe = false
			if game.island.resolve(frame.origin,0.35,Vector2.INF)!=Vector2.INF: collision = false
			if row[4] and game.path_length(frame*Vector2(0,8),frame.origin)>3.51: collision = false
	for list: Array in layout.parking.values():
		for row: Array in list:
			parking+=1
			var dir := Vector2(sin(row[1]),cos(row[1]))
			for dist: float in [-1.43,0,1.43]:
				var p: Vector2 = row[0]+dir*dist
				if game.island.resolve(p,0.95,Vector2.INF)!=p: safe = false
	for id in range(1,6): check(count[id]>125,"district frontage density "+str(id))
	check(layout.count>1600 and layout.roadside>900 and parking>1000,"inhabited route coverage")
	check(safe and collision,"parcel corners, parked vehicles and rotated collision")
	var start := game.pos
	game.pos = Vector2(50,-512)
	game.stream.focus(game.pos,true)
	game.stream._frontages(game)
	var vehicles := game.stream.parked.size()
	var walkers := game.stream.neighbours.size()
	check(vehicles>0 and vehicles<=12 and walkers>0 and walkers<=8,"local car and pedestrian budgets")
	game.stream._frontages(game)
	check(vehicles==game.stream.parked.size() and walkers==game.stream.neighbours.size(),"no duplicate bay occupants")
	var bay: Vector2 = game.stream.parked.keys()[0]
	var taken: Game.Car = game.stream.parked[bay]
	game.stream.claim(taken)
	taken.pos += Vector2(20,0)
	game.stream._frontages(game)
	check(not game.stream.parked.has(bay) and game.stream.vacant_until.has(bay),"claimed parking slot stays vacant")
	game.stream.parking_time += 181
	game.stream._frontages(game)
	check(not game.stream.parked.has(bay) and game.stream.vacant_until.has(bay),"no respawn under observation")
	game.stream._release(game,taken)
	game.pos = start
	game.stream.focus(start,true)
	game.stream._frontages(game)
	check(game.stream.parked.is_empty() and game.stream.neighbours.is_empty(),"release regional parking and sidewalk patrols")
	print("New parcels ",count," including ",layout.roadside," highway sites and ",parking," bays")

func check_lanes(game: Game) -> void:
	const t := Game.Terrain
	var blocked := 0
	var samples := 0
	for path: PackedVector2Array in t.routes:
		for i in range(1,path.size()-1):
			var normal := t._edge(path,i)
			for dx: float in [-4,-2,0,2,4]:
				var p := path[i]+normal*dx
				samples+=1
				if game.island.resolve(p,1.25,Vector2.INF)!=p: blocked+=1
	check(blocked==0 and samples>60000,"both coastal lanes and centre lines clear of structures")
	for road: Rect2 in game.regions.streets.roads:
		var tng := Vector2.DOWN if road.size.y>road.size.x else Vector2.RIGHT
		var length := road.size.dot(tng)
		for dist in range(0,int(length),2):
			for dx: float in [-3.1,0,3.1]:
				var p := road.get_center()+tng*(dist-length*0.5)+tng.orthogonal()*dx
				samples+=1
				if game.island.resolve(p,1.16,Vector2.INF)!=p: blocked+=1
	check(blocked==0,"local streets and prison approach clear of structures")
	print("Lane samples ",samples," blocked ",blocked)
	var layout := game.regions.neighborhoods
	var clear := true
	var signs := 0
	for group: Array in layout.signs.values(): signs+=group.size()
	check(signs==t.towns.size(),"all towns have nameboards")
	for bounds: Rect2 in layout.walls:
		var center := bounds.get_center()
		var at := game.island.safe_return(center,2.7)
		if at==center or game.island.resolve(at,2.7,Vector2.INF)!=at: clear = false
	check(clear,"pre-expansion vehicles can resume outside new buildings")
	check(game.island.safe_return(Vector2(50,-512),0.35)==Vector2(50,-512),"retain unobstructed save position")
	check(not game.stream._walk_clear(game,Vector2(42,-1425),Vector2(52,-1425)),"avoid the Ridgeview through lane")

func pad_button(g: Game,button: JoyButton,down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 6
	e.button_index = button
	e.pressed = down
	g._input(e)

func tap(g: Game,button: JoyButton) -> void:
	pad_button(g,button,true)
	pad_button(g,button,false)

func pad_axis(g: Game,axis: JoyAxis,value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 6
	e.axis = axis
	e.axis_value = value
	g._input(e)

func controller_checks(g: Game) -> void:
	pad_axis(g,JOY_AXIS_LEFT_X,0.12)
	check(not g.pad.active and g.pad.stick()==Vector2.ZERO,"drift cannot steal keyboard focus")
	pad_axis(g,JOY_AXIS_LEFT_X,0.61)
	check(g.pad.active and absf(g._motion(false).x-0.52)<0.01,"analog walk speed")
	pad_axis(g,JOY_AXIS_LEFT_X,0)
	tap(g,JOY_BUTTON_START)
	check(g.settings.active,"controller pause")
	tap(g,JOY_BUTTON_DPAD_DOWN)
	check(g.settings.selection==1,"controller settings navigation")
	tap(g,JOY_BUTTON_B)
	g.settings.selection = 0
	tap(g,JOY_BUTTON_BACK)
	pad_axis(g,JOY_AXIS_LEFT_Y,-0.96)
	g.pad.tick(g,0.15)
	tap(g,JOY_BUTTON_A)
	tap(g,JOY_BUTTON_RIGHT_SHOULDER)
	check(g.hud.map.large and g.life.gps.is_finite() and g.hud.map.zoom>1 and g.pad.cursor.y<150,"controller map pointer and zoom")
	tap(g,JOY_BUTTON_X)
	tap(g,JOY_BUTTON_B)
	pad_axis(g,JOY_AXIS_LEFT_Y,0)
	check(not g.life.gps.is_finite() and not g.hud.map.large,"controller clear GPS and close")
	tap(g,JOY_BUTTON_DPAD_UP)
	check(g.life.phone,"controller phone")
	tap(g,JOY_BUTTON_B)
	tap(g,JOY_BUTTON_DPAD_DOWN)
	check(g.sandbox.menu,"controller gear")
	tap(g,JOY_BUTTON_B)
	pad_button(g,JOY_BUTTON_LEFT_SHOULDER,true)
	tap(g,JOY_BUTTON_RIGHT_SHOULDER)
	pad_axis(g,JOY_AXIS_RIGHT_X,0.9)
	g.combat.select(g.pad.pointer(g))
	check(g.combat.wheel and g.combat.slot==11,"controller radial selection")
	g._connection_changed(6,false)
	check(not g.pad.active and not g.combat.wheel,"disconnect releases wheel")
	g.combat.slot = 0
	g.combat.page = 0
	var start := g.pos
	var car := g.spawn("altair",Vector2(87,0),PI/2)
	g.pos = car.pos
	tap(g,JOY_BUTTON_Y)
	pad_axis(g,JOY_AXIS_TRIGGER_RIGHT,0.8)
	check(g.riding==car and g._motion(true).y< -0.7,"enter and drive by trigger")
	pad_button(g,JOY_BUTTON_A,true)
	check(g.braking(),"controller handbrake")
	pad_button(g,JOY_BUTTON_A,false)
	tap(g,JOY_BUTTON_Y)
	check(g.riding==null and g.pad.trigger(true)==0,"no throttle leakage on exit")
	pad_axis(g,JOY_AXIS_TRIGGER_RIGHT,0)
	pad_axis(g,JOY_AXIS_TRIGGER_LEFT,1)
	check(g._motion(true).y==1,"analog reverse")
	g._connection_changed(6,false)
	g.pos = start
	# A real trunk near the marina must catch a full chassis in one long step.
	var tree := Vector2(4,-98)
	check(g.island.vegetation.resolve(tree,0.32,tree-Vector2.RIGHT)!=tree,"solid palm root")
	car.pos = tree+Vector2(5,0)
	var corrected := g._resolve_chassis(car,tree-Vector2(6,0))
	check(corrected.x<tree.x-2 and corrected.x>tree.x-4,"high-speed tree impact")
	car.pos = tree-Vector2(6,0)
	car.velocity = Vector2(31,0)
	car.sync()
	g.pos = car.pos
	g.interact()
	pad_axis(g,JOY_AXIS_TRIGGER_RIGHT,1)
	for step in 48: g._physics_process(1.0/60.0)
	check(g.riding==car and car.pos.x<tree.x-2 and car.velocity.length()<0.1,"full throttle cannot drive through the palm")
	var stopped := car.pos
	pad_axis(g,JOY_AXIS_TRIGGER_RIGHT,0)
	pad_axis(g,JOY_AXIS_TRIGGER_LEFT,1)
	for step in 24: g._physics_process(1.0/60.0)
	check(car.pos.x<stopped.x-0.2,"reverse away from a solid trunk")
	car.pos = tree+Vector2(-6,car.radius*0.74)
	car.velocity = Vector2.RIGHT*25
	car.sync()
	pad_axis(g,JOY_AXIS_TRIGGER_LEFT,0)
	pad_axis(g,JOY_AXIS_TRIGGER_RIGHT,1)
	for step in 64: g._physics_process(1.0/60.0)
	check(car.pos.x<tree.x-2 and absf(car.pos.y-tree.y-car.radius*0.74)<0.06 and car.velocity.length()<0.1,"off-centre impact cannot steer itself around a trunk")
	g._connection_changed(6,false)
	if g.riding: g.leave()
	g.pos = start
	g.cars.erase(car)
	car.mesh = null
	car.free()
	var previous := g.regions.track(0)
	var continuous := true
	for i in range(1,4801):
		var pose := g.regions.track(i*g.regions.LAP/4800.0)
		if absf(pose.x.angle_to(previous.x))>0.012 or absf(pose.origin.distance_to(previous.origin)-g.regions.LAP/4800)>0.001:
			continuous = false
		previous = pose
	check(continuous,"monorail constant arc length and continuous tangent through all turns")
	for id: String in g.Fleet.Modern.SHAPE:
		var mesh := g.fleet.model(id,2)
		check(mesh.get_surface_count()==1 and mesh.surface_get_array_len(0)>1000 and mesh.get_aabb().size.z>3.7,"contoured body "+id)
		for piece in 4:
			check(g.fleet.model(id,2,0,piece).get_surface_count()==1,"detachable panel "+id+str(piece))

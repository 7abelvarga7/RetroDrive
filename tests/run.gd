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
	var game: Game = Scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	check(game.pixels.size == Vector2i(640,360),"native resolution")
	check(game.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and Engine.max_fps == 60,"nearest and cap")
	check(ProjectSettings.get_setting("display/window/stretch/scale_mode") == "integer","integer scaling")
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
	check(game.people.sheets.size() == 12,"three body templates and four accessory sets")
	for sheet: ImageTexture in game.people.sheets.values():
		check(sheet.get_size() == Vector2(512,352),"sheet has all animations")
	check(game.camera.projection == Camera3D.PROJECTION_ORTHOGONAL,"orthographic")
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
	var outfits := {}
	for i in 36:
		outfits[str(Game.People.palette(i))] = true
	check(outfits.size() == 36,"unique NPC palettes")
	for key: String in Game.Fleet.SPECS:
		check(game.fleet.model(key,3).get_surface_count() == 1,key)
	var a := game.spawn("pickup",Vector2(500,500),0)
	var b := game.spawn("sedan",Vector2(503,500),0)
	a.damage(42)
	check(a.lost == 2 and game.effects.live.size() == 2,"two real fragments")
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
	for i in 8:
		game.combat.select(Vector2(320,180)+80*Vector2.from_angle(i*PI/4-PI/2))
		check(game.combat.slot == i,"radial sector")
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
	game.free()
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

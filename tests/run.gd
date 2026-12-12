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
	check(game.camera.projection == Camera3D.PROJECTION_ORTHOGONAL,"orthographic")
	check(ProjectSettings.get_setting("display/window/vsync/vsync_mode") == 1,"VSync")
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
	game.free()
	print("RetroDrive: %d checks, %d failed" % [count,errors])
	quit(1 if errors else 0)

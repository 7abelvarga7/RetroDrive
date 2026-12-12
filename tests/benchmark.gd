extends SceneTree
const Game := preload("res://main.gd")
const Scene := preload("res://main.tscn")

func _initialize() -> void:
	measure.call_deferred()

func measure() -> void:
	var started := Time.get_ticks_usec()
	var game: Game = Scene.instantiate()
	game.story.save_path = ""
	root.add_child(game)
	game.story._spawn_at(game,Game.Island.START)
	game.set_physics_process(false)
	print("Startup ms ", (Time.get_ticks_usec()-started)/1000.0, " cars ",game.cars.size()," actors ",game.traffic.walkers.size())
	for scene in ["day","night","pursuit"]:
		if scene == "night":
			game.daylight.seconds = 1120
		if scene == "pursuit":
			game.wanted.report(240)
		var times := PackedInt64Array()
		for i in 660:
			game.health = 100
			var t := Time.get_ticks_usec()
			game._physics_process(1.0/60)
			if i >= 60:
				times.append(Time.get_ticks_usec()-t)
			if i%60 == 59:
				await process_frame
		times.sort()
		print(scene," CPU simulation us p50=",times[300]," p95=",times[570]," p99=",times[594]," active units=",game.wanted.units.size())
	game.free()
	quit()

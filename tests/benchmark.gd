extends SceneTree
const Stress := preload("res://tests/stress.gd")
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
	for scene: String in Stress.VIEWS:
		Stress.stage(game,scene)
		var times := PackedInt64Array()
		for i in 660:
			game.health = 100
			if game.riding: game.riding.health = 100
			var t := Time.get_ticks_usec()
			game._physics_process(1.0/60)
			if i >= 60:
				times.append(Time.get_ticks_usec()-t)
			if i%60 == 59:
				await process_frame
		times.sort()
		print(scene," CPU simulation us p50=",times[300]," p95=",times[570]," p99=",times[594]," active units=",game.wanted.units.size())
	print("Peak engine allocations bytes ",OS.get_static_memory_peak_usage())
	game.free()
	quit()

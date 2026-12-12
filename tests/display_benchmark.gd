extends SceneTree
const Stress := preload("res://tests/stress.gd")
# A fixed-duration real-display pass. Report frame intervals, never infer FPS from headless work.
const Game := preload("res://main.gd")
const Scene := preload("res://main.tscn")

func _initialize() -> void:
	measure.call_deferred()

func measure() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("A real display is required. For simulation timings run tests/benchmark.gd.")
		quit(2)
		return
	root.mode = Window.MODE_FULLSCREEN
	var game: Game = Scene.instantiate()
	game.story.save_path = ""
	root.add_child(game)
	game.story._spawn_at(game,Game.Island.START)
	game.hud.profiler = true
	var report := await Stress.measure(game)
	var result := JSON.stringify(report,"  ")
	print(result)
	DirAccess.make_dir_recursive_absolute("res://.godot")
	var file := FileAccess.open("res://.godot/display-benchmark.json",FileAccess.WRITE)
	if file:
		file.store_string(result)
		file.close()
	game.free()
	quit()

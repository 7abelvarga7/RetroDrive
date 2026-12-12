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
	for i in 90:
		await RenderingServer.frame_post_draw
	var report := {"device":RenderingServer.get_video_adapter_name(),"screen":str(DisplayServer.window_get_size()),
		"resolution":str(game.pixels.size),"vsync":DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_ENABLED,
		"cap":Engine.max_fps,"scenes":{}}
	for scene: String in Stress.VIEWS:
		Stress.stage(game,scene)
		var frames := PackedFloat64Array()
		var peak := 0
		var late := 0
		var begin := Time.get_ticks_usec()
		var previous := begin
		while previous-begin < 15000000:
			game.health = 100
			if game.riding: game.riding.health = 100
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			var ms := (now-previous)/1000.0
			frames.append(ms)
			if ms > 20:
				late += 1
			peak = maxi(peak,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			previous = now
		frames.sort()
		var n := frames.size()
		report.scenes[scene] = {"fps":snappedf(n*1000000.0/(previous-begin),0.01),
			"p95_ms":frames[int(0.95*n)],"p99_ms":frames[int(0.99*n)],"frames_over_20_ms":late,"peak_draw_calls":peak}
	report.engine_peak_bytes = OS.get_static_memory_peak_usage()
	var result := JSON.stringify(report,"  ")
	print(result)
	DirAccess.make_dir_recursive_absolute("res://.godot")
	var file := FileAccess.open("res://.godot/display-benchmark.json",FileAccess.WRITE)
	if file:
		file.store_string(result)
		file.close()
	game.free()
	quit()

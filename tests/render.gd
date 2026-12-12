extends SceneTree
# Run on a real display. Captures stay in ignored, repository-local storage.
const Game := preload("res://main.gd")
const Scene := preload("res://main.tscn")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("This check needs a graphics driver. Use tests/run.gd for headless tests.")
		quit(2)
		return
	var game: Game = Scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	print("Graphics adapter ",RenderingServer.get_video_adapter_name()," / ",ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	for view in ["diner","dialogue","wheel","map","sunset","marina","night","park","highway"]:
		game.missions.message = ""
		game.combat.wheel = false
		game.hud.map.resize_map(false)
		match view:
			"dialogue": game.interact()
			"wheel": game.combat.wheel = true
			"map": game.hud.map.resize_map(true)
			"sunset":
				game.pos = Game.Island.BEACH
				game.daylight.seconds = 885
			"marina":
				game.pos = Game.Island.PIER
				game.daylight.seconds = 1140
			"park":
				game.pos = Game.Island.PARK
				game.daylight.seconds = 505
				game.hud.profiler = false
			"highway":
				game.pos = Vector2(46,-3)
			"night":
				game.pos = Game.Island.START
				game.hud.profiler = true
		game.People.pose(game.player,game.pos,game.facing,0,0)
		game.daylight.update(game,0.45)
		game.focus = game.ground(game.pos)
		game.follow(0)
		game.hud.queue_redraw()
		for i in 5:
			await RenderingServer.frame_post_draw
		var img := game.pixels.get_texture().get_image()
		if img == null or img.get_size() != Vector2i(640,360):
			failed = true
			break
		var colors := {}
		for x in range(80,560,4):
			for y in range(60,310,4):
				colors[img.get_pixel(x,y).to_rgba32()] = true
		if colors.size() < 10:
			push_error("Missing scene "+view)
			failed = true
		print(view," palette=",colors.size()," calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		DirAccess.make_dir_recursive_absolute("res://.godot/captures")
		img.save_png("res://.godot/captures/"+view+".png")
	game.free()
	quit(1 if failed else 0)

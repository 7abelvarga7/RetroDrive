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
	game.missions = Game.Missions.new()
	root.add_child(game)
	game.set_physics_process(false)
	print("Graphics adapter ",RenderingServer.get_video_adapter_name()," / ",ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	for view in ["diner","dialogue","wheel","map","sunset","marina","night","park","highway","approach","pursuit","freeze"]:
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
			"approach":
				var plane := game.missions.plane
				game.pos = Game.Island.BEACH-Vector2(0,15)
				plane.pos = game.pos
				plane.altitude = 6
				plane.velocity = Vector2(0,15)
				plane.sync()
				game.riding = plane
				game.player.visible = false
				game.missions.stage = Game.Missions.Stage.DROP
			"pursuit":
				game.riding = null
				game.player.visible = true
				game.missions.stage = Game.Missions.Stage.DONE
				game.pos = Vector2(6,0)
				game.wanted.report(255)
				for i in 6:
					game.wanted.update(game,1.0)
					var car: Game.Car = game.wanted.units[-1].car
					car.pos = Vector2(i*6-9,4 if i%2 else -4)
					car.heading = PI/2 if i%2 else -PI/2
					car.sync()
					game.wanted.units[-1].pos = car.pos
			"freeze":
				game.end_run("WASTED")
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
		if view == "freeze":
			for x in range(90,550,6):
				var sample := img.get_pixel(x,120)
				if absf(sample.r-sample.b)>0.01:
					push_error("Freeze frame must be monochrome")
					failed = true
					break
		if colors.size() < 10:
			push_error("Missing scene "+view)
			failed = true
		print(view," palette=",colors.size()," calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		DirAccess.make_dir_recursive_absolute("res://.godot/captures")
		img.save_png("res://.godot/captures/"+view+".png")
	game.free()
	quit(1 if failed else 0)

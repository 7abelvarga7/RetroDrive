extends SceneTree
const Stress := preload("res://tests/stress.gd")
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
	await check_window_fill(game)
	print("Graphics adapter ",RenderingServer.get_video_adapter_name()," / ",ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	for view in ["diner","dialogue","wheel","map","sunset","marina","night","park","highway","approach","pursuit","freeze"]:
		game.missions.message = ""
		game.combat.wheel = false
		game.hud.map.resize_map(false)
		match view:
			"dialogue": game.interact()
			"wheel":
				game.combat.wheel = true
				game.combat.select(Game.Combat.sector_center(Game.Combat.BAGEL))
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
		await capture(game,view)
	game.free()
	await story_views()
	await regional_views()
	await first_person_views()
	await grand_prix_views()
	await create_timer(0.4).timeout
	quit(1 if failed else 0)

# Only render the synthetic guest used by this test. Keep small previews in
# the log so we can inspect framing even on runners without artifact storage.
func tour_views(g: Game) -> void:
	var home := g.home
	home.open(g)
	await capture(g,"tour_hub")
	# The inner viewport alone cannot detect an extra window-sized preview.
	var window := root.get_texture().get_image()
	var hud := g.pixels.get_texture().get_image()
	var mismatched := 0
	for x in range(90,240,2):
		for y in range(152,294,2):
			var pixel := Vector2i((x+0.5)*window.get_width()/640.0,(y+0.5)*window.get_height()/360.0)
			var source := Vector2i((x+0.5)*hud.get_width()/640.0,(y+0.5)*hud.get_height()/360.0)
			var diff := window.get_pixelv(pixel)-hud.get_pixelv(source)
			if absf(diff.r)+absf(diff.g)+absf(diff.b)>0.21: mismatched += 1
	print("Tour window mismatch ",mismatched)
	if mismatched>100 or home.preview.view.get_parent()==g:
		push_error("A viewport is covering the tour menu")
		failed = true
	home.key(g,KEY_ENTER)
	await capture(g,"tour_book")
	home._select(4)
	await capture(g,"tour_park")
	home._select(13)
	await capture(g,"tour_glass")
	home._select(0)
	home.key(g,KEY_ENTER)
	g.arcade.tick(g,1.0/60)
	await capture(g,"tour_start")
	g.arcade.key(g,KEY_ESCAPE)
	g.arcade.key(g,KEY_BACKSPACE)
	home.watch(g)
	home._select(2)
	home.key(g,KEY_ENTER)
	await capture(g,"tour_streets")
	g.race.leave(g)
	home.watch(g)
	home._select(24)
	await capture(g,"tour_final")
	home.key(g,KEY_ESCAPE)
	home.key(g,KEY_ESCAPE)
	if home.active or not g.scene.visible or g.race.active or g.arcade.active:
		push_error("Unable to resume free drive after tour")
		failed = true

func grand_prix_views() -> void:
	var g: Game = Scene.instantiate()
	g.testing = true
	g.family = true
	root.add_child(g)
	g.set_physics_process(false)
	await capture(g,"family_free_drive")
	await tour_views(g)
	var r := g.race
	r.open(g)
	await capture(g,"grand_prix")
	r.drivers.show(r)
	r.league.naming = true
	r.league.name_edit = "ÁRON"
	await capture(g,"driver_name")
	r.drivers._choose(g,r)
	r._mode(true)
	await capture(g,"ranked_setup")
	r._builder()
	r.builder.key(g,r,KEY_RIGHT)
	r.builder.key(g,r,KEY_TAB)
	await capture(g,"circuit_builder")
	r.builder.key(g,r,KEY_SPACE)
	await capture(g,"saved_custom_setup")
	r.choice = 0
	r.model = 0
	r._preview()
	g.atelier.open(g)
	g.atelier.draft = PackedInt32Array([3,5,4,0,2,2,8,3,2,1,6])
	g.atelier._refresh(g)
	await capture(g,"race_tuning")
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	g.route_input(cancel)
	r.amount = 5
	r.start(g)
	r.tick(g,0.1)
	await capture(g,"race_grid")
	g.view.toggle(g)
	await capture(g,"race_cockpit")
	g.view.cycle(g)
	await capture(g,"chase_close")
	g.view.cycle(g)
	await capture(g,"chase_far")
	g.view.toggle(g)
	r.leave(g)
	r.amount = 0
	r.start(g)
	r.state = r.RUN
	var row: Dictionary = r.racers[0]
	row.s += 6.6
	r._pose(row)
	r.ghost._sample(1,row.s,row.car)
	r.ghost.reference = r.ghost.attempt
	r.ghost._index()
	r._grid(g)
	r.state = r.RUN
	r.timer = 0.90
	row.speed = 18
	for j in range(7):
		row.s = -10.6+1.1*j
		r._pose(row)
		r.tracks.track(row.car,0.055,true)
	row.car.sync()
	r.ghost.tick(r,-4,0.016)
	await capture(g,"race_ghost")
	r.leave(g)
	r.choice = 15
	r.model = r.GARAGE.find("rally")
	r._preview()
	r.start(g)
	g.view._select(g,2)
	row = r.racers[0]
	row.s = r.route.total*0.301
	r._pose(row)
	row.car.sync()
	r.tick(g,0.016)
	await capture(g,"summit_tunnel")
	r.leave(g)
	for id in [24,25,26,27]:
		r.choice = id
		r.model = r.GARAGE.find(r.Route.Book.GRID[id])
		r._preview()
		r.start(g)
		g.view._select(g,2 if id in [25,26] else 0)
		row = r.racers[0]
		row.s = r.route.total*(0.175 if id==24 else 0.06)
		if id==26:
			row.s = r.route.conditions.jumps[0]*r.route.step-32
			row.speed = 26
		if id==27:
			# Put the right wheels in a visible pool at speed.
			g.view._select(g,2)
			for k in r.route.points.size():
				var zone: Vector3 = r.route.conditions.patches[k]
				if zone.z>0.98:
					row.s = k*r.route.step
					row.lane = zone.x-0.8
					row.speed = 35
					break
		r._pose(row)
		row.car.sync()
		r.state = r.RUN
		r.timer = 5
		r.tick(g,0.016)
		await capture(g,{24:"blackwater",25:"skyline_formula",26:"caldera_ramp",27:"breakwater_spray"}[id])
		if id!=27: r.leave(g)
	g.view._select(g,0)
	r.leave(g)
	r.amount = 5
	r.choice = r.Route.NAMES.size()
	r._preview()
	r.state = r.EDIT
	r.nodes = PackedInt32Array([0,1,5,4])
	await capture(g,"race_editor")
	r._edit(g,KEY_Y)
	await capture(g,"street_setup")
	r.start(g)
	await capture(g,"race_street")
	r.leave(g)
	r.input(g,cancel)
	g.pos = Game.Terrain.Heartland.HUB[5]
	g.stream.focus(g.pos,true)
	g.stream.update(g,0.0)
	g.focus = g.ground(g.pos)
	await capture(g,"mountain_paddock")
	g.pos = Game.Terrain.Heartland.TUNNELS[2]
	g.facing = Vector2.RIGHT
	g.People.pose(g.player,g.pos,g.facing,0,0)
	g.view.toggle(g)
	await capture(g,"pass_tunnel")
	g.arcade.open(g)
	await capture(g,"afterburn_menu")
	g.arcade.key(g,KEY_F8)
	await capture(g,"shore_garage")
	for i in 9: g.arcade.key(g,KEY_E)
	await capture(g,"shore_kart")
	g.arcade.key(g,KEY_ENTER)
	for index in [0,4,7]:
		g.arcade.choice = index
		g.arcade.start(g)
		g.arcade.run.countdown = 0
		g.arcade.run.player.v = Vector3.FORWARD*12
		g.arcade.tick(g,1.0/60)
		await capture(g,"afterburn_%d"%index)
		if index==0:
			g.arcade.key(g,KEY_F1)
			g.arcade.tick(g,1.0/60)
			await capture(g,"shore_run")
		g.arcade.close_round(g)
	g.arcade.key(g,KEY_F9)
	await capture(g,"school")
	g.arcade.lesson = 5
	g.arcade.start(g)
	g.arcade.tick(g,1.0/60)
	await capture(g,"drift_gates")
	g.arcade.leave(g)
	g.free()

func first_person_views() -> void:
	var g: Game = Scene.instantiate()
	g.story.save_path = ""
	g.testing = true
	root.add_child(g)
	g.set_physics_process(false)
	g.pos = Vector2(-22,9.3)
	g.facing = Vector2.RIGHT
	g.People.pose(g.player,g.pos,g.facing,0,0)
	g.view.toggle(g)
	await capture(g,"first_promenade")
	g.daylight.seconds = 1150
	g.weather.rain = 1
	g.weather.mode = 2
	g.weather.update(g,0.01)
	for kind in ["solace","scooter","metro"]:
		var car := g.spawn(kind,Vector2(-30,2.1),-PI/2)
		g.story._seat(g,car)
		g.weather.lamps(g,0.1)
		await capture(g,"first_"+kind)
		g.leave()
		car.hide()
	g.daylight.seconds = 520
	g.weather.rain = 0
	g.weather.mode = 1
	g.weather.update(g,0.01)
	g.stream.aboard = true
	g.pos = Vector2(g.stream.rail.position.x,g.stream.rail.position.z)
	await capture(g,"first_train")
	g.stream.aboard = false
	g.life.enter(g,"SAFEHOUSE")
	g.People.pose(g.player,g.pos,g.facing,0,0)
	await capture(g,"first_room")
	g.view.toggle(g)
	await capture(g,"room_return")
	g.free()

func capture(game: Game,view: String) -> void:
	if not game.arcade.active and not game.race.site: game.stream.focus(game.pos,true,2 if game.layers.tall else 1)
	game.daylight.update(game,0.45)
	game.focus = game.riding.position if game.race.site else game.ground(game.pos)
	if game.layers.roof.is_finite(): game.focus.y = game.regions.TERRACE
	if game.motor_pool.depth>0: game.focus.y = -game.motor_pool.depth
	if not game.arcade.active: game.follow(0)
	game.hud.queue_redraw()
	for i in 5:
		await RenderingServer.frame_post_draw
	var source := game.arcade.view if game.arcade.view else game.pixels
	var img := source.get_texture().get_image()
	if img == null or img.get_size() != game.pixels.size:
		failed = true
		return
	if game.view.active or game.arcade.view: img.resize(640,360,Image.INTERPOLATE_BILINEAR)
	var colors := {}
	for x in range(80,560,4):
		for y in range(60,310,4):
			colors[img.get_pixel(x,y).to_rgba32()] = true
	if view == "wheel":
		var point := Vector2i(Game.Combat.sector_center(Game.Combat.BAGEL))+Vector2i(0,7)
		if img.get_pixelv(point).to_html(false) != game.hud.GOLD.to_html(false):
			push_error("Missing selected bagel tile")
			failed = true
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
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	if draws >= 500 or draws < 1:
		push_error("Unexpected draw count in "+view)
		failed = true
	print(view," palette=",colors.size()," calls=",draws)
	DirAccess.make_dir_recursive_absolute("res://.godot/captures")
	img.save_png("res://.godot/captures/"+view+".png")
	if view.begins_with("tour_") and OS.get_environment("GITHUB_ACTIONS")=="true":
		var data := Marshalls.raw_to_base64(img.save_jpg_to_buffer(0.82))
		for pos in range(0,data.length(),3000):
			print("frame-",view.trim_prefix("tour_")," ",data.substr(pos,3000))
	if view in ["park","highway","modern","classics","rail_turn","vice_canopy","SOUTH_LIGHT","north_key","runway_end"]:
		await temporal(game,view)

func temporal(game: Game,view: String) -> void:
	# Track world pixels, not screen pixels. Freeze simulation and hide HUD.
	game.hud.hide()
	var initial := game.camera.position
	var reference: Image
	var peak := 0.0
	for offset: int in [0,1,3,7,0]:
		game.camera.position = initial+game.camera.basis.x*(float(offset)/game.layers.zoom)
		for j in 2: await RenderingServer.frame_post_draw
		var frame := game.pixels.get_texture().get_image()
		if reference==null:
			reference = frame
			continue
		var changes := 0
		for y in range(24,336,2):
			for x in range(32,608,2):
				var diff := reference.get_pixel(x,y)-frame.get_pixel(x-offset,y)
				if maxf(absf(diff.r),maxf(absf(diff.g),absf(diff.b)))>0.09: changes+=1
		peak = maxf(peak,changes/44928.0)
		if offset==0 and changes>0:
			failed = true
			push_error("stationary pixels changed "+view)
	print("temporal ",view," peak=",peak)
	if peak>0.01:
		failed = true
		push_error("motion shimmer "+view)
	game.hud.show()

func _center_frame(game: Game) -> PackedByteArray:
	for i in 3: await RenderingServer.frame_post_draw
	return game.pixels.get_texture().get_image().get_region(Rect2i(201,100,238,160)).get_data()

func occlusion(game: Game) -> void:
	# Record positive controls first. A missing player or missing car must not pass.
	game.hud.hide()
	var car := game.spawn("ion",game.pos-Vector2(1.7,-1.7),PI*0.5,3)
	var player_shadow := game.player.cast_shadow
	car.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.player.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body_shadows := {}
	for part: MeshInstance3D in game.player.find_children("*","MeshInstance3D",true,false):
		body_shadows[part] = part.cast_shadow
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.People.pose(game.player,game.pos+Vector2(1.7,-1.7),Vector2.DOWN,0,0)
	var wall := MeshInstance3D.new()
	var panel := BoxMesh.new()
	panel.size = Vector3(16,12,0.6)
	wall.mesh = panel
	wall.material_override = game.street_material
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.scene.add_child(wall)
	wall.transform = Transform3D(game.camera.basis,game.ground(game.pos)+game.camera.basis.z*8)
	var regional := MultiMeshInstance3D.new()
	regional.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.scene.add_child(regional)
	var test_cell := Vector2i(9000,9000)
	for cover: String in ["open","wall","banyan","regional"]:
		var covered := cover!="open"
		if cover=="banyan":
			# Put a dense part of the actual crown in front of both actors.
			wall.material_override = null
			wall.mesh = game.island.vegetation.mesh_for("banyan")
			wall.position -= game.camera.basis.y*7.5
			wall.scale = Vector3.ONE*60
		if cover=="regional":
			regional.multimesh = game.island.vegetation.region_batch(test_cell,{"banyan":[wall.transform]})
		wall.visible = covered and cover!="regional"
		car.hide()
		game.player.hide()
		var background := await _center_frame(game)
		for actor: Node3D in [game.player,car]:
			actor.show()
			var result := await _center_frame(game)
			if (background==result)!=covered:
				push_error("Unexpected visibility for "+actor.name+" cover="+cover)
				failed = true
			actor.hide()
	game.player.cast_shadow = player_shadow
	for part: MeshInstance3D in body_shadows: part.cast_shadow = body_shadows[part]
	game.player.show()
	game.hud.show()
	game.cars.erase(car)
	car.free()
	wall.free()
	regional.free()
	game.island.vegetation.unregister(test_cell)
	print("Occlusion compared player and car against open, wall, banyan and streamed atlas backgrounds")

func story_views() -> void:
	var game: Game = Scene.instantiate()
	var arc := game.story
	arc.save_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	for low in [true,false]:
		game.sandbox.crouch = low
		for i in 20:
			game.clock += 1.0/60
			game.People.pose(game.player,game.pos,Vector2.ONE.normalized(),0,game.clock,false,false,low)
		await capture(game,"player_crouch" if low else "player_stand")
	for view in ["trailers","pause","booth","ledger","impound","alley","airlift","barricade","race","choice","crown","dawn","receipt","change","magyar_pause","magyar_dialogue"]:
		arc.message = ""
		game.settings.active = false
		match view:
			"pause": game.settings.active = true
			"booth":
				game.pos = arc.Props.BOOTH
				arc._talk(game,"ledger")
			"ledger":
				arc.beat = arc.Beat.LEDGER_CHOICE
				arc.retry(game)
			"impound":
				arc.ledger = "fudge"
				arc.beat = arc.Beat.IMPOUND
				game.pos = arc.Props.SENSOR - Vector2(0,4)
				arc._refresh(game)
			"alley":
				game.pos = arc.Props.GARAGE
				game.wanted.raise_stars(2)
				game.wanted.update(game,0.2)
				game.clock = 9.5
			"airlift":
				game.wanted.clear(game)
				arc.beat = arc.Beat.FLIGHT
				arc.retry(game)
				arc.plane.pos = arc.Props.DROPS[0]-Vector2(0,13)
				arc.plane.altitude = 6
				arc.plane.velocity = Vector2(0,13)
				arc.plane.sync()
				arc._seat(game,arc.plane)
			"barricade":
				game.leave()
				game.pos = arc.Props.GATES[0]-Vector2(0,6)
				arc.beat = arc.Beat.SMASH_GATES
				arc._refresh(game)
			"race":
				arc.broken = 15
				arc.beat = arc.Beat.PICKUP
				arc.retry(game)
				arc._seat(game,arc.pickup)
				arc.update(game,0.01)
			"choice":
				game.leave()
				arc.beat = arc.Beat.FINAL_CHOICE
				arc.retry(game)
			"crown": arc.choose(game,KEY_A)
			"dawn":
				arc.cash = 500
				arc.beat = arc.Beat.DAWN
				arc.ending = "anchor"
				arc.retry(game)
			"receipt":
				arc.beat = arc.Beat.RECEIPT
				arc.progress = 3
			"magyar_pause":
				var language := Game.Language
				language.selected = 1
				game.island.refresh_signs()
				game.settings.active = true
				game.settings.selection = 5
			"magyar_dialogue":
				game.pos = arc.Props.BOOTH
				arc._talk(game,"ledger")
			"change":
				arc.beat = arc.Beat.CHANGE
				arc._stinger(game)
		game.People.pose(game.player,game.pos,game.facing,0,0)
		await capture(game,view)
	game.free()

func passing_view(game: Game) -> void:
	var previous := game.daylight.seconds
	var driver := game.spawn("taxi",Vector2(-12,-2),PI/2,0)
	var van := game.spawn("van",Vector2(4,-2),PI/2,1)
	var vehicles: Array[Game.Car] = [driver,van]
	driver.pilot = "traffic"
	driver.path = PackedVector2Array([Vector2(40,-2),Vector2(70,-2)])
	game.player.hide()
	game.hud.hide()
	game.daylight.seconds = 1120
	game.daylight.update(game,0)
	for i in 320:
		game.traffic.steer(driver,1.0/60,vehicles,10.0,false,[],game.island)
		driver.tick(1.0/60)
		driver.sync()
		if i not in [130,315]: continue
		game.pos = (driver.pos+van.pos)*0.5
		game.weather.lamps(game,0.15)
		await capture(game,"signal_out" if i==130 else "signal_return")
		var side := game.weather.indicator(driver)
		if side!=(1.0 if i==130 else -1.0):
			push_error("Indicator does not match the lane change")
			failed = true
		for rear in [false,true]:
			var lens := game.fleet.lens(driver.kind,rear)
			lens.x *= side
			var found := false
			for index in game.weather.used:
				var marker := game.weather.leds.get_instance_transform(index)
				var color := game.weather.leds.get_instance_color(index)
				if marker.origin.distance_to(driver.transform*lens)<0.035 and color.r>0.9 and color.g>0.5 and color.b<0.35: found = true
			if not found:
				push_error("Turn signal missing from lens")
				failed = true
	for actor in vehicles:
		game.cars.erase(actor)
		actor.free()
	game.daylight.seconds = previous
	game.player.show()
	game.hud.show()
	game.weather.lamps(game,game.clock)

func regional_views() -> void:
	var game: Game = Scene.instantiate()
	game.story.save_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	for view: String in Stress.VIEWS:
		Stress.stage(game,view)
		await capture(game,view)
	game.leave()
	game.wanted.clear(game)
	var streets := {"coastal_bridge":Vector2(-218,0),"runway_end":Vector2(-238,-706),"port_street":Vector2(178,-546),
		"north_key":Vector2(50,-153),"rail_turn":Vector2(706,16),"vice_canopy":Vector2(610,-50),"SOUTH_LIGHT":Game.Terrain.towns["SOUTH LIGHT"],"port_arrival":Vector2(50,-384),"freight":Vector2(50,-512),
		"ridge_town":Vector2(44,-1425),"skyline_pass":Vector2(-597,-1494),
		"coast_east":Game.Terrain.routes[0][160],"dolphin_bay":Vector2(3234,-172),
		"ramp_night":game.stream.regions.villages.landings[0][0],"airport":Vector2(50,-706),
		"freight_aisle":Vector2(102,-585),"west_bay":Vector2(-704,-127)}
	for view: String in streets:
		game.pos = streets[view]
		game.sandbox.swim = not Game.Island.land(game.pos)
		var rain := view in ["port_arrival","ramp_night"]
		game.daylight.seconds = 1140 if rain else 650
		game.weather.mode = 2 if rain else 0
		game.weather.rain = 1 if rain else 0
		game.weather.update(game,0.1)
		game.stream.focus(game.pos,true)
		game.stream.update(game,0.6)
		if view=="rail_turn":
			game.stream.rail_progress = game.regions.station_distance(1)
			game.stream.update(game,0)
		game.camera.size = 36
		game.layers.zoom = 10
		game.People.pose(game.player,game.pos,Vector2.DOWN,2,1)
		await capture(game,view)
	game.pos = Vector2(50,-512)
	game.life.gps = Game.Terrain.towns["SALT CREEK"]
	game.hud.map.resize_map(true)
	await capture(game,"salt_creek_gps")
	game.life.gps = Vector2.INF
	game.hud.map.resize_map(false)
	game.pos = Vector2(95,-706)
	game.stream.focus(game.pos,true)
	game.player.hide()
	game.hud.hide()
	game.camera.size = 18
	game.layers.zoom = 20
	var sample := 0
	var display := []
	for id in ["pickup","van","supercar","ambulance","limo","taxi","cruiser","suv","rally","muscle","roadster","convertible"]:
		var spot := game.pos+Vector2((sample%4-1.5)*6.4,(sample/4-1)*6.8).rotated(-PI/4)
		display.append(game.spawn(id,spot,PI if sample%2 else 0,sample%8))
		sample+=1
	await capture(game,"classics")
	for car in display:
		game.cars.erase(car)
		car.free()
	sample = 0
	for id: String in Game.Fleet.Modern.SHAPE:
		var spot := game.pos+Vector2((sample%4-1.5)*6.4,(sample/4-1)*6.8).rotated(-PI/4)
		game.spawn(id,spot,PI if sample%2 else 0,sample%8)
		sample+=1
	await capture(game,"modern")
	await occlusion(game)
	await passing_view(game)
	game.camera.size = 36
	game.layers.zoom = 10
	game.pos = Vector2(-72,151)
	game.People.pose(game.player,game.pos,Vector2.DOWN,2,1)
	game.player.position.y -= 0.96
	game.sandbox.swim = true
	await capture(game,"swimming")
	var sub := game.spawn("submarine",game.pos,0)
	game.story._seat(game,sub)
	game.motor_pool.action(game)
	game.motor_pool.update(game,1.5)
	game.layers.update(game,0.1)
	sub.position.y -= game.motor_pool.depth
	await capture(game,"diving")
	game.leave()
	game.motor_pool.update(game,1.5)
	game.layers.update(game,0.1)
	game.life.phone = true
	game.life.app = 4
	await capture(game,"contracts")
	game.life.phone = false
	game.hud.map.resize_map(true)
	game.hud.map.atlas = true
	game.life.gps = Vector2(544,-50)
	await capture(game,"atlas")
	game.hud.map.resize_map(false)
	game.life.switch(game)
	game.life.enter(game,"SAFEHOUSE")
	await capture(game,"interior")
	game.campaign.index = 3
	game.campaign.planning = true
	await capture(game,"planning")
	game.campaign.planning = false
	game.life.exit_room(game)
	game.pos = Vector2(608,-50)
	game.layers.access(game)
	game.layers.update(game,0.1)
	game.People.pose(game.player,game.pos,Vector2.DOWN,0,0)
	game.player.position.y = game.regions.TERRACE+0.04
	await capture(game,"rooftop")
	game.layers.roof = Vector2.INF
	game.daylight.seconds = 550
	game.weather.mode = 1
	for name: String in ["SUNSET KEY","SILVER PASS","DOLPHIN BAY","highland","boat_launch"]:
		game.pos = Game.Terrain.towns.get(name,Vector2(248,-1944))
		if name=="boat_launch": game.pos = game.stream.regions.villages.landings[0][0]
		game.layers.update(game,0.1)
		game.stream.update(game,0.6)
		game.People.pose(game.player,game.pos,Vector2.DOWN,0,0)
		await capture(game,name.replace(" ","_"))
	var before := game.pos
	game.settings.active = true
	await game.settings.benchmark(game,120000)
	if game.settings.report.scenes.size()!=4 or game.pos!=before:
		push_error("Benchmark changed the live session")
		failed = true
	await capture(game,"profile")
	print("Peak engine allocations bytes ",OS.get_static_memory_peak_usage())
	game.free()

func check_window_fill(game: Game) -> void:
	var toggle := InputEventKey.new()
	toggle.keycode = KEY_F11
	toggle.pressed = true
	game.settings.active = true
	game._input(toggle)
	await process_frame
	var probe := ColorRect.new()
	probe.size = Vector2(game.pixels.size)
	probe.color = Color.MAGENTA
	game.pixels.add_child(probe)
	for dimensions in [Vector2i(1918,998),Vector2i(1366,768),Vector2i(1920,1080)]:
		root.size = dimensions
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		print("Window ",root.size," rendered ",image.get_size())
		if image.get_size()!=root.size:
			push_error("Presentation buffer has the wrong size")
			failed = true
		for x in [0,image.get_width()-1]:
			for y in [0,image.get_height()-1]:
				if image.get_pixel(x,y).to_html(false)!="ff00ff":
					push_error("Window has unused borders")
					failed = true
	probe.free()
	game._input(toggle)
	game.settings.active = false
	await process_frame
	if root.mode!=Window.MODE_FULLSCREEN:
		push_error("F11 failed in pause menu")
		failed = true

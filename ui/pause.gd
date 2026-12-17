extends RefCounted
const Language := preload("res://ui/language.gd")
const MODES := [DisplayServer.VSYNC_ENABLED,DisplayServer.VSYNC_ADAPTIVE,DisplayServer.VSYNC_DISABLED]
const MODE_NAMES := ["ON","ADAPTIVE","OFF"]
const RATES := [0,1,5,20,60]
const TIMES := [310,550,880,1110]
const LIGHTING := ["DAWN","DAY","SUNSET","NIGHT"]
var active := false
var running := false
var report := {}
const Stress := preload("res://tests/stress.gd")
var selection := 0
var vsync := 0
var time_slot := 1
var rate := 1

func handle(game: Node, key: Key) -> void:
	if not report.is_empty():
		if key in [KEY_ESCAPE,KEY_ENTER]: report = {}
		return
	if active and key==KEY_F7 and DisplayServer.get_name()!="headless":
		benchmark(game)
		return
	if key == KEY_ESCAPE:
		active = not active
		game.combat.wheel = false
		game.hud.map.resize_map(false)
		game.audio.motor(false,0)
	elif key in [KEY_UP,KEY_DOWN,KEY_W,KEY_S]:
		selection = posmod(selection+(1 if key in [KEY_DOWN,KEY_S] else -1),10)
	elif key in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D,KEY_ENTER]:
		var step := -1 if key in [KEY_LEFT,KEY_A] else 1
		match selection:
			0: active = false
			1:
				vsync = posmod(vsync+step,MODES.size())
				if DisplayServer.get_name() != "headless":
					DisplayServer.window_set_vsync_mode(MODES[vsync])
			2:
				time_slot = posmod(time_slot+step,TIMES.size())
				game.daylight.seconds = TIMES[time_slot]
				game.daylight.refresh = 0
				game.daylight.update(game,0)
			3:
				rate = posmod(rate+step,RATES.size())
				game.daylight.rate = RATES[rate]
			4: game.hud.profiler = not game.hud.profiler
			5:
				Language.cycle(step)
				game.island.refresh_signs()
				for car in game.cars:
					if car.kind in ["cruiser", "swat"]:
						car.mesh = game.fleet.model(car.kind, car.tint, car.lost)
			6: game.weather.mode = posmod(game.weather.mode+step,3)
			7:
				if key==KEY_ENTER: game.race.open(game)
			8:
				if key==KEY_ENTER: game.change_family()
			9:
				if key==KEY_ENTER: game.arcade.open(game)
	game.hud.queue_redraw()

func draw(hud: Control) -> void:
	if hud.game.pad.layout.configuring():
		hud.game.pad.layout.draw(hud)
		return
	if not report.is_empty():
		hud.panel(Rect2(40,66,560,228),hud.INK)
		hud.font.text(hud,Vector2(62,84),str(report.device).left(80),hud.GOLD)
		hud.font.text(hud,Vector2(62,105),"VSYNC  "+Language.get_text("ON" if report.vsync else "OFF"),hud.CREAM)
		hud.font.text(hud,Vector2(62,131),"VIEW                  FPS     P95 MS      P99 MS    DRAWS    >20 MS",hud.GOLD)
		var y := 154
		for view: String in report.scenes:
			var row: Dictionary = report.scenes[view]
			var line := "%-18s %6.2f   %8.2f    %8.2f   %6d    %6d"%[view,row.fps,row.p95_ms,row.p99_ms,row.peak_draw_calls,row.frames_over_20_ms]
			hud.font.text(hud,Vector2(62,y),line,hud.CREAM)
			y += 22
		hud.font.text(hud,Vector2(62,261),"ESC   /   LEONIDA",hud.GOLD)
		return
	hud.draw_rect(Rect2(0,0,640,360),Color("17152db5"))
	hud.panel(Rect2(175,31,290,276),Color("22203d"))
	hud.draw_rect(Rect2(175,31,290,4),Color("55dcc3"))
	hud.font.text(hud,Vector2(194,49),"LEONIDA",hud.CREAM,2)
	hud.font.text(hud,Vector2(349,52),"L3  CAMERA" if hud.game.pad.active else "F4  CAMERA",hud.GOLD)
	hud.font.text(hud,Vector2(192,74),"X   GRAND PRIX" if hud.game.pad.active else "F6   GRAND PRIX",hud.GOLD)
	hud.font.text(hud,Vector2(320,340),"PSX CHARACTER CREATOR FREE BY HEYHEYTHERE  /  CC BY 4.0",hud.CREAM,1,true)
	if hud.game.atelier.accepts(hud.game.riding):
		hud.font.text(hud,Vector2(350,74),"LB  TUNING" if hud.game.pad.active else "F8  TUNING",hud.GOLD)
	var names := ["RESUME","VSYNC","LIGHT PREVIEW","DAY CYCLE","PROFILER","LANGUAGE","WEATHER","GRAND PRIX","MODE 2","AFTERBURN"]
	var values := ["",MODE_NAMES[vsync],LIGHTING[time_slot],"HELD" if rate==0 else "%dX"%RATES[rate],"ON" if hud.profiler else "OFF",Language.NAMES[Language.selected],["AUTO","CLEAR","STORM"][hud.game.weather.mode],"A" if hud.game.pad.active else "ENTER",("ON" if hud.game.family else "OFF")+(" / A" if hud.game.pad.active else " / ENTER"),"VIEW" if hud.game.pad.active else "F10"]
	for i in names.size():
		var y := 95+19*i
		var tint: Color = hud.CREAM
		if selection == i:
			hud.draw_rect(Rect2(187,y-6,266,18),Color("58dfbf"))
			tint = hud.INK
		hud.font.text(hud,Vector2(195,y),names[i],tint)
		if i > 0:
			hud.font.text(hud,Vector2(395,y),"< %s >"%Language.get_text(values[i]),tint,1,true)
	hud.font.text(hud,Vector2(320,305),("R3" if hud.game.pad.active else "F1")+"   LEONIDA ORBIT   /   RICK + MORTY",Color("72f7ed"),1,true,true)
	hud.font.text(hud,Vector2(320,321),"RB  CONTROLLER SETUP     Y  PERFORMANCE TEST" if hud.game.pad.active else "F2  CONTROLLER SETUP     F7  PERFORMANCE TEST",hud.CREAM,1,true,true)
	hud.font.text(hud,Vector2(320,289),"DPAD  ADJUST    B  RESUME" if hud.game.pad.active else "ARROWS  ADJUST     ESC  RESUME",hud.GOLD,1,true)

# Keep the live game paused. The disposable scene has no profile writer.
func benchmark(g: Node,duration_usec := 15000000) -> void:
	running = true
	var sample: Node = load("res://main.tscn").instantiate()
	sample.story.save_path = ""
	sample.testing = true
	g.pixels.render_target_update_mode = SubViewport.UPDATE_DISABLED
	g.hide()
	g.get_tree().root.add_child(sample)
	sample.set_process_input(false)
	sample.hud.profiler = true
	report = await Stress.measure(sample,duration_usec)
	sample.free()
	g.pixels.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	g.show()
	running = false
	if duration_usec<1000000: return
	var file := FileAccess.open("user://display-benchmark.json",FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(report,"  "))
		file.close()
	g.hud.queue_redraw()

extends RefCounted
const Language := preload("res://ui/language.gd")
const MODES := [DisplayServer.VSYNC_ENABLED,DisplayServer.VSYNC_ADAPTIVE,DisplayServer.VSYNC_DISABLED]
const MODE_NAMES := ["ON","ADAPTIVE","OFF"]
const RATES := [0,1,5,20,60]
const TIMES := [310,550,880,1110]
const LIGHTING := ["DAWN","DAY","SUNSET","NIGHT"]
var active := false
var selection := 0
var vsync := 0
var time_slot := 1
var rate := 1

func handle(game: Node, key: Key) -> void:
	if key == KEY_ESCAPE:
		active = not active
		game.combat.wheel = false
		game.hud.map.resize_map(false)
		game.audio.motor(false,0)
	elif key in [KEY_UP,KEY_DOWN,KEY_W,KEY_S]:
		selection = posmod(selection+(1 if key in [KEY_DOWN,KEY_S] else -1),7)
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
	game.hud.queue_redraw()

func draw(hud: Control) -> void:
	hud.draw_rect(Rect2(0,0,640,360),Color("17152db5"))
	hud.panel(Rect2(175,56,290,246),Color("22203d"))
	hud.draw_rect(Rect2(175,56,290,4),Color("55dcc3"))
	hud.font.text(hud,Vector2(194,77),"KEY LENTO",hud.CREAM,2)
	hud.font.text(hud,Vector2(192,103),"PAUSE  /  GRAPHICS + DEBUG",hud.GOLD)
	var names := ["RESUME","VSYNC","LIGHT PREVIEW","DAY CYCLE","PROFILER","LANGUAGE","WEATHER"]
	var values := ["",MODE_NAMES[vsync],LIGHTING[time_slot],"HELD" if rate==0 else "%dX"%RATES[rate],"ON" if hud.profiler else "OFF",Language.NAMES[Language.selected],["AUTO","CLEAR","STORM"][hud.game.weather.mode]]
	for i in names.size():
		var y := 123+22*i
		var tint: Color = hud.CREAM
		if selection == i:
			hud.draw_rect(Rect2(187,y-7,266,21),Color("58dfbf"))
			tint = hud.INK
		hud.font.text(hud,Vector2(195,y),names[i],tint)
		if i > 0:
			hud.font.text(hud,Vector2(395,y),"< %s >"%Language.get_text(values[i]),tint,1,true)
	hud.font.text(hud,Vector2(320,282),"ARROWS  ADJUST     ESC  RESUME",hud.GOLD,1,true)

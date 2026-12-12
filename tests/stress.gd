extends RefCounted
const VIEWS := {"key_storm":Vector2(1,-16),"vice_crossing":Vector2(575,0),
	"vice_rail":Vector2(585,16),"glades_storm":Vector2(-632,82)}

static func stage(g: Node,scenario: String) -> void:
	if g.riding: g.leave()
	g.wanted.clear(g)
	g.story.beat = g.story.Beat.FREE
	g.story.message = ""
	g.story._refresh(g)
	g.pos = VIEWS[scenario]
	g.daylight.seconds = 1120
	g.daylight.rate = 0
	g.daylight.refresh = 0
	g.weather.mode = 2
	g.weather.rain = 1
	g.clock = 8.2
	g.stream.focus(g.pos,true)
	g.stream.rail_progress = 138
	g.stream.update(g,0)
	g.layers.update(g,0)
	var craft: Node = g.spawn("speedboat" if scenario=="glades_storm" else "cruiser",g.pos,0)
	g.story._seat(g,craft)
	g.wanted.raise_stars(5)
	g.wanted.update(g,0.1)
	g.sandbox.police(g,0.1)
	g.weather.update(g,0.1)
	g.daylight.update(g,0.1)
	g.focus = g.ground(g.pos)
	g.follow(0)
	g.hud.profiler = true

static func measure(game: Node,duration_usec := 15000000) -> Dictionary:
	for i in (90 if duration_usec>=1000000 else 1):
		await RenderingServer.frame_post_draw
	var report := {"device":RenderingServer.get_video_adapter_name(),"screen":str(DisplayServer.window_get_size()),
		"resolution":str(game.pixels.size),"vsync":DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_ENABLED,
		"cap":Engine.max_fps,"scenes":{}}
	for scene: String in VIEWS:
		stage(game,scene)
		for i in (30 if duration_usec>=1000000 else 1):
			await RenderingServer.frame_post_draw
		var frames := PackedFloat64Array()
		var peak := 0
		var late := 0
		var begin := Time.get_ticks_usec()
		var previous := begin
		while previous-begin < duration_usec:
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
	return report

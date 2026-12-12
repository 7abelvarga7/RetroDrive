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

extends RefCounted
# Speed at the rev limiter in each gear, as a fraction of top speed.
# Lower gears multiply torque. The launch clutch holds the engine above idle.
const ROAD := [0.304,0.445,0.592,0.736,0.877,1.0]
const SEQUENTIAL := [0.26,0.37,0.48,0.59,0.70,0.81,0.91,1.0]
const RALLY := [0.276,0.395,0.526,0.67,0.833,1.0]
const TRUCK := [0.26,0.425,0.605,0.804,1.0]
var ratios := ROAD
var gear := 1
var shift := 0.0
var duration := 0.135
var top := 0.0
var limit := 0.0
var reserve := 24.0
var engine_brake := 0.0
var rpm := 0.0
var sequential := false

func setup(kind: String,speed: float) -> void:
	top = speed
	match kind:
		"formula":
			ratios = SEQUENTIAL
			sequential = true
			duration = 0.054
			reserve = 36.0
		"rally","buggy":
			ratios = RALLY
			duration = 0.096
			reserve = 22.0
		"offroad","pickup":
			ratios = TRUCK
			duration = 0.185
			reserve = 20.0
		"supercar","talon":
			duration = 0.086
			reserve = 28.0
	limit = ratios[0]*top

func select(speed: float) -> int:
	var n := gear
	while n<ratios.size() and speed>top*ratios[n-1]*0.969: n += 1
	while n>1 and speed<top*ratios[n-2]*0.835: n -= 1
	return n

# Signed drive request before grip limits. Preserve a little drive during
# shift handover. Never hunt around an upshift threshold or shift in flight.
func update(dt: float,v: float,pedal: float,grounded: bool,spin: float) -> float:
	var speed := absf(v)
	shift = maxf(0,shift-dt)
	var reverse := v< -0.02 or (speed<=0.02 and pedal<0)
	if grounded:
		var target := select(v)
		if reverse or speed<1:
			gear = 1
			shift = 0
		elif shift<=0 and gear!=target:
			shift = duration
			gear = target
	limit = minf(13,top*0.34) if reverse else top*ratios[gear-1]
	var coupled := clampf((speed+spin)/limit,0,1.04)
	var engagement := 1.0-0.58*sin(PI*shift/duration)
	var throttle := absf(pedal) if v*pedal>=0 else 0.0
	var crank := maxf(coupled,0.38*throttle) if grounded else throttle
	rpm = lerpf(rpm,crank,1-exp(-dt*(19 if grounded else 6)))
	engine_brake = (0.25+1.24*coupled*coupled)*engagement
	var torque := 1.0-(0.96 if sequential else 0.66)*pow(maxf(coupled,0.38)-0.68,2)
	var ratio := 0.54 if reverse else minf(1.14,reserve/limit)
	return pedal*torque*ratio*engagement*(1-smoothstep(0.976,1.013,speed/limit))

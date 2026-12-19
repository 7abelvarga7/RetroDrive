extends RefCounted
# Per-distance braking curves, shared by the entrants for a given skill.
const Route := preload("res://racing/courses.gd")
const Car := preload("res://simulation/car.gd")
var pace := PackedFloat32Array()
var apex := PackedFloat32Array()
var route: Route
const STEPS := 8
const ORIGINAL := 25*STEPS
const EXTRA := 100
const LEVELS := ORIGINAL+EXTRA
const EXTRA_STEPS := 10
var speed_scale := 1.0
const DEFAULT := 99
var level := DEFAULT
var lane_rate := 0.0
var wheel_rate := 0.0
var build := {}

# Interpolate physical targets across the entire ladder. The last quarter
# is built for modified cars. Tune and limits are fixed before the start.
# No teleporting, position bonuses or dependence on the player's speed.
func _curve(rookie: float,novice: float,club: float,pro: float,elite: float) -> float:
	var values := [rookie,novice,club,pro,elite]
	var position := mini(level,ORIGINAL-1)*4.0/(ORIGINAL-1)
	var i := mini(floori(position),3)
	return lerpf(values[i],values[i+1],position-i)

func plan(layout: Route,skill: int,open_wheel := false) -> void:
	route = layout
	level = clampi(skill,0,LEVELS-1)
	var count := layout.points.size()
	pace.resize(count)
	apex.resize(count)
	var park := layout.city<0
	var span := 5.2 if park else 3.3
	var lateral := _curve(4.0,13.2,23.5,32.5,51.0)
	var top := _curve(10.0,27,43,61,83) if park else _curve(8.5,21,33,40,58)
	var brake := _curve(4.7,10.1,14,17,24)
	var turn_rate := _curve(0.84,1.28,1.54,1.72,1.96) if park else _curve(0.66,1.05,1.27,1.43,1.73)
	lane_rate = _curve(2.55,3.55,4.6,5.2,6.6)
	wheel_rate = _curve(2.5,3.8,4.95,6.1,7.8)
	build = {"engine":_curve(0.32,0.68,0.94,1.29,2.1),"grip":_curve(0.79,0.94,1.08,1.26,1.74),
		"brakes":_curve(0.68,0.91,1.04,1.26,1.77),"gears":_curve(0.82,1,1.08,1.28,1.64)}
	var oval := layout.index==17
	var formula: bool = layout.competition and (Route.Book.GRID[layout.index]=="formula" or open_wheel)
	if layout.competition:
		var loose := layout.index in Route.Book.OFF_ROAD

		top = _curve(21,30,44,64,99)*(1.17 if formula or oval else 1.0)
		lateral = _curve(3.8,5.6,7.0,9.3,13.8 if loose else (14.2 if formula else 15.0))*(1.12 if formula else 1.0)
		brake = _curve(3.8,4.6,5.3,6.6,8.8 if loose else 10.1)*(1.29 if formula else 1.0)
		build = {"engine":_curve(0.52,0.68,0.98,1.34,3.0 if oval else 2.34),"grip":_curve(0.88,0.96,1.03,1.26,2.06 if oval else 1.90),
			"brakes":_curve(0.76,0.91,1.04,1.32,1.84),"gears":_curve(0.87,1,1.06,1.32,1.77 if oval else 1.65),
			"wing":_curve(0,0,0,1.0,3.0),"response":_curve(14,16,18,20,24)}
	for i in count:
		var s := layout.step*i
		var curve := layout.dir(s-span).angle_to(layout.dir(s+span))/(2*span)
		var k := maxf(absf(curve),0.001)
		# Respect both tyre load and steering lock on narrow street circuits.
		pace[i] = minf(top,minf(sqrt(lateral/k),turn_rate/k))
		if layout.competition:
			var available: float = lateral*Route.Book.MU[layout.surfaces[i]]-9.81*layout.banks[i]*signf(curve)
			# Reduce the lateral budget where the road falls away. The
			# single-seaters can sustain more speed on broad sweepers.
			var crest := maxf(0,(2*layout.levels[i]-layout.elevation(s-16)-layout.elevation(s+16))/256)
			var wing: float = 0.00176*Route.Book.MU[layout.surfaces[i]] if formula else (0.00037 if oval else 0.00029)
			# On exposed mountain circuits leave a safety margin for a
			# gust when the chassis unloads over a crest.
			if formula and (layout.high-layout.low>70 or layout.width<9):
				wing *= 0.55
				available *= 0.93
			# Extra margin through blind entries and the short barrier-lined
			# chicanes. Temperature-independent values also work in reverse.
			if not formula and layout.width<=8 and layout.index not in Route.Book.OFF_ROAD:
				available *= 0.90
			if formula and layout.high-layout.low>200: available *= 0.88
			if oval and k>0.002: available *= 0.86
			if formula and layout.high-layout.low>200: wing *= 0.83
			if formula and layout.index==10 and s<1150: available *= 0.90
			var effective := maxf(0.52*k,k+crest*0.79-wing)
			pace[i] = minf(top,sqrt(maxf(2,available)/effective))
			if crest>0.001: pace[i] = minf(pace[i],sqrt((8.15+1.0*smoothstep(150,199,level))/crest))
		apex[i] = clampf(curve*24,-1,1)*minf(layout.width*0.26,1.8)
		if layout.competition:
			var patch := layout.conditions.patches[i]
			# Bias the line away from one-sided deposits. The braking pass
			# below propagates the reduced speed into the approach.
			if patch.z>0 and absf(patch.x)<patch.y+2.6:
				var avoid := patch.z*(1-smoothstep(0.8,2.6,absf(patch.x)-patch.y))
				apex[i] -= signf(patch.x)*avoid*(0.62+mini(level,ORIGINAL-1)*0.0035)
				pace[i] *= 1.0-0.13*avoid
	for i in range(count*2-1,-1,-1):
		var next := pace[(i+1)%count]
		var j := i%count
		var decel := brake
		if layout.competition:
			decel = maxf(1.2,brake*Route.Book.MU[layout.surfaces[j]]+layout.grade(j*layout.step)*9.81)
			if formula and (layout.high-layout.low>70 or layout.width<9): decel *= 0.90
			if not formula and layout.width<=8: decel *= 0.89
			if oval: decel *= 0.89
			if formula and layout.high-layout.low>200: decel *= 0.89
		pace[j] = minf(pace[j],sqrt(next*next+2*decel*layout.step))

	speed_scale = 1.0
	if level>=ORIGINAL:
		_extend(formula,oval)

# Build on the exact level-200 braking plan. Increase power, grip and
# braking together so the extra straight-line pace survives the bends.
# Only the AI setup changes. Progress still comes from wheel contact.
func _extend(formula: bool,oval: bool) -> void:
	var fraction := (level+1-ORIGINAL)/float(EXTRA)
	var dirt := route.competition and route.index in Route.Book.OFF_ROAD
	var increase := 0.24
	if formula or oval: increase = 0.16
	elif dirt: increase = 0.21
	elif route.city>=0: increase = 0.18
	# Reserve more grip for changes of direction than for a straight.
	# Running the two at identical limits pushed the leader into the
	# runoff on the faster single-seater and banked circuits.
	var package := 1.0+fraction*increase
	var margin := 0.06 if formula or oval else (0.02 if dirt else 0.045)
	speed_scale = 1.0+fraction*(increase-margin)
	var force := package*package
	build.engine *= force*package
	build.gears *= package
	build.brakes *= force
	build.grip *= force
	lane_rate *= speed_scale
	wheel_rate *= speed_scale
	if route.competition:
		build.response *= speed_scale
		build.wing += fraction*(1.8 if formula else 3.2)
		build.damper = 1.0+fraction*0.13
		build.corner_stiffness = force
		build.steer = 1.0+fraction*0.12
		build.stability = fraction
	else:
		build.steer = speed_scale
	for i in pace.size():
		pace[i] *= speed_scale

func start(row: Dictionary) -> void:
	row.wheel = 0.0
	row.target = row.lane
	row.wait = 0.0
	row.pass_lane = 0.0
	row.stall = 0.0
	row.reverse = 0.0
	row.car.show()
	row.car.tune = build.duplicate()

func step(row: Dictionary,field: Array[Dictionary],dt: float) -> void:
	var car: Car = row.car
	var s: float = row.s
	var speed: float = row.speed
	var lane: float = row.lane
	var approach := speed/speed_scale
	var look := clampf(4.0+approach*0.31,4,19) if route.city<0 else clampf(2.6+approach*0.23,3.8,10)
	if car.dynamics:
		# At racing speed look through the bend. A 32 m ceiling led to
		# alternating full-lock corrections at the elevated top speeds.
		look = clampf(4.5+approach*0.48,5,54)
	var goal_index := posmod(roundi((s+look)/route.step),pace.size())
	var reaction := (0.32 if car.dynamics.formula else 0.21) if car.dynamics else 0.085
	if car.dynamics: reaction *= 1.0+0.65*(speed_scale-1.0)
	var limit := pace[posmod(roundi((s+approach*reaction)/route.step),pace.size())]
	var target: float = limit*(1.015-0.017*row.id)
	# In the first sector keep the second file staggered. A dive down
	# the outside on cold tyres costs both lanes their braking margin.
	if car.dynamics and level>145 and row.id>1:
		target *= 1.0-0.055*(1-smoothstep(80,480,s))
	var line: float = apex[goal_index]+(row.id-3)*0.16
	var margin := route.width-1.42
	# Keep a reserve at turn-in when racing side by side. Without this a
	# third car can force a pass target into the narrowing end of a trap.
	var corner := car.dynamics!=null and (pace[goal_index]<speed-0.8 or absf(apex[goal_index])>0.15 or speed>66)
	var pass_room := minf(3.55,margin*0.69) if corner else margin
	var room := 0.0
	var obstacle := INF
	var left := -margin
	var right := margin
	# Low-powered rookies have room for just one passing lane beside a stopped
	# vehicle. Merge before reaching its bumper, including on the last lap.
	var pinch := false
	var passing := 0.0
	if route.city>=0 and build.engine<0.92 and field[0].finish<=0 and field[0].speed<0.75:
		var ahead := wrapf(field[0].s-s,-route.total/2,route.total/2)
		if ahead>=-6 and ahead<54:
			pinch = true
			passing = -1.72 if field[0].lane>=0 else 1.72
	row.wait = maxf(row.wait-dt,0)
	# Commit to a side during a pass. Reserve lateral clearance alongside,
	# and lift off behind slower traffic until a passing gap opens up.
	for other in field:
		if other.id==row.id or other.finish>0: continue
		var ds := wrapf(other.s-s,-route.total/2,route.total/2)
		if ds< -7 or ds>48: continue
		# A stationary backmarker needs a wider berth well before the braking point.
		# Hold the chosen line even after the lateral gap opens.
		if other.speed<0.5 and speed>3 and -4<ds and ds<48 and row.wait<=1.14 and row.reverse<=0:
			row.pass_lane = clampf(other.lane+3.45*(-1.0 if other.lane>0 else 1.0),-margin,margin)
			row.wait = 1.05
		if ds>28: continue
		if pinch and other.id>0 and (ds>0 or (ds==0 and other.id<row.id)) and ds<12.5:
			target = minf(target,maxf(0.0,other.speed+(ds-7.5)*1.3))
		var dx: float = other.lane-lane
		var sign_x := signf(dx) if absf(dx)>0.05 else (1.0 if other.id>row.id else -1.0)
		if absf(ds)<6.7 and absf(dx)>1.25:
			if sign_x>0: right = minf(right,other.lane-2.62)
			else: left = maxf(left,other.lane+2.62)
		if ds<=0 or absf(dx)>2.57: continue
		if absf(dx)<2.13: obstacle = minf(ds,obstacle)
		var closing := maxf(0,speed-other.speed)
		if ds>12+closing*0.67: continue
		if row.wait<=0:
			var dest := -1.0 if other.lane>0 else 1.0
			if absf(dx)>0.75 and absf(other.lane-sign_x*3.1)<=margin: dest = -sign_x
			row.pass_lane = clampf(other.lane+dest*3.12,-pass_room,pass_room)
			row.wait = 1.14
		if absf(dx)<2.13: room = maxf(room,5.25+closing*0.41-ds)
		if ds<7.7+closing*0.44 and absf(dx)<2.13:
			target = minf(target,maxf(0,other.speed+(ds-5.8)*1.8))
	if row.wait>0: line = clampf(row.pass_lane,-pass_room,pass_room)
	if corner and (row.wait>0 or left> -margin or right<margin):
		target *= 0.87 if speed<54 else 0.96
	if car.dynamics and absf(lane)>margin*0.74:
		line = clampf(line,-margin*0.45,margin*0.45)
		target *= 1.0-0.26*smoothstep(margin*0.74,margin+1,absf(lane))
	if pinch: line = passing
	if left<=right: line = clampf(line,left,right)
	else: line = lane
	if car.dynamics and absf(line)>margin:
		line = clampf(line,-margin,margin)
		target = minf(target,speed*0.82)
	row.target = move_toward(row.target,line,dt*lane_rate)
	var aim: Vector2 = route.at(s+look)+route.side(s+look)*row.target
	var angle := car.forward().angle_to(car.pos.direction_to(aim))
	# Pursuit curvature = 2 sin(error) / lookahead, in radians per metre.
	var rack: float = 2.32*float(car.Fleet.registry[car.kind].steer)*(1.0-0.28*speed/(car.speed_limit*1.46*car.tune.gears))
	var steer := clampf(2.0*sin(angle)*maxf(approach,7.5)/(look*rack)+angle*0.31,-1,1)
	if car.dynamics:
		var turn := atan(2*sin(angle)*car.dynamics.wheelbase/maxf(car.pos.distance_to(aim),3))
		var slip := car.forward().angle_to(car.velocity) if speed>8 else 0.0
		# Countersteer when a passing manoeuvre unsettles the rear axle.
		steer = clampf(turn/car.dynamics.lock_limit(speed)+angle*0.18+slip*0.58,-1,1)
		if absf(slip)>0.21: target *= 0.77
		target *= 1.0-0.25*smoothstep(2.4,margin,absf(lane-row.target))
	if absf(angle)>1.35: steer = signf(angle)
	row.wheel = move_toward(row.wheel,steer,dt*wheel_rate)
	if absf(angle)>0.75: target = minf(target,11.0)
	var pedal := 1.0 if speed<target else (0.0 if speed<target+1.1 else -1.0)
	if car.dynamics:
		pedal = clampf((target-speed)*0.63+0.07,-1,1)
		# Do not saturate a driven axle mid-turn. Leave lateral reserve
		# when opening the throttle, particularly over the oval's banking.
		if pedal>0 and speed>40:
			pedal *= 1.0-0.66*smoothstep(0.06,0.19,absf(car.dynamics.yaw_rate))*smoothstep(0.25,0.78,car.dynamics.slip)
	if room>0.0 and speed>3.0: pedal = -1
	if speed<0.7 and target<0.7: pedal = 0
	# A stationary driver can block an entire file on the launch grid.
	# Back away for turning space, then take the unoccupied side at low speed.
	if row.stall>1.3 and row.reverse<=0:
		var trapped := car.dynamics!=null and absf(lane)>margin-1.6
		row.reverse = (1.8 if trapped else 1.06+maxf(0,0.70-build.engine)) if obstacle<9 or trapped else 0.0
		row.stall = 0.0
		row.pass_lane = margin*(-signf(lane) if absf(lane)>0.1 else 1.0)
		row.wait = 3.14
	if row.reverse>0:
		row.reverse = maxf(row.reverse-dt,0)
		row.wheel = clampf(-angle*0.52,-0.36,0.36)
		pedal = -1.0 if speed<4.2 else 0.0
	elif row.wait>1.15 and speed<6: pedal = 1.0
	if car.dynamics: car.dynamics.wake(car,field,s,dt)
	car.drive(dt,pedal,row.wheel,false)
	car.tick(dt)
	var progress := route.project(car.pos,s)
	var projected := progress
	var normal := route.side(progress)
	var lateral := normal.dot(car.pos-route.at(progress))
	var bound := route.width-1.05-absf(normal.dot(car.forward()))*car.half_axis
	if car.dynamics: bound = car.dynamics.clearance(car,progress,lateral,normal)
	var next := clampf(lateral,-bound,bound)
	if absf(lateral)>bound:
		if car.dynamics: car.dynamics.barrier(car,progress,lateral,normal)
		elif lateral*normal.dot(car.velocity)>0: car.velocity = car.velocity.slide(normal)*0.97
	# Resolve body contacts without advancing through another car.
	for other in field:
		if row.id==other.id or other.finish>0: continue
		var ds := wrapf(other.s-progress,-route.total/2,route.total/2)
		if absf(ds)>=7: continue
		var dx: float = next-other.lane
		var length := 4.85
		var breadth := 2.12
		if car.dynamics:
			var along := normal.orthogonal()
			length = Car.Dynamics.extent(car,along)+Car.Dynamics.extent(other.car,along)
			breadth = Car.Dynamics.extent(car,normal)+Car.Dynamics.extent(other.car,normal)
		if absf(ds)>=length or absf(dx)>=breadth: continue
		var edge: float = other.lane+signf(dx)*breadth
		if absf(dx)>breadth*0.51 and absf(edge)<=bound:
			next = edge
			if normal.dot(car.velocity)*dx<0: car.velocity = car.velocity.slide(normal)
		elif ds>=0:
			progress -= length-ds
			car.velocity = car.velocity.limit_length(other.speed)
		else: progress += length+ds
	# Apply only the actual contact correction. Reconstructing the pose on
	# a smoothed normal every tick can freeze a car at a sharp polyline joint.
	car.pos += normal*(next-lateral)+route.at(progress)-route.at(projected)
	row.lane = next
	row.s = progress
	if car.dynamics: car.dynamics.seat(car,progress,next,dt)
	row.speed = car.velocity.length()
	row.stall = row.stall+dt if progress-s<0.2*dt and row.reverse<=0 else 0.0

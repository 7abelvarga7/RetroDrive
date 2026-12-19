extends RefCounted
# Project a short, unassisted shot for the current inputs. The two preview
# bodies never share wheels, contact flags or physics queries with the match.
const Orb := preload("res://arcade/orb.gd")
const Car := Orb.Car
const DT := Car.Profile.STEP
const TICKS := 54
var probe := Car.new()
var sample := Orb.new(0,Vector3.ZERO)
var path := PackedVector3Array()
var strike := Vector3.ZERO
var contact_tick := -1

func _copy(c: Car,at: Vector3) -> void:
	if probe.body!=c.body: probe = Car.new(c.body)
	if probe.setup!=c.setup:
		if c.setup: probe.install(c.setup.values)
		else: probe = Car.new(c.body)
		probe.setup = c.setup
	probe.p = at
	probe.wheels.compression = c.wheels.compression
	probe.wheels.mask = c.wheels.mask
	probe.buffer = 0
	probe.frame = c.frame
	probe.v = c.v
	probe.spin = c.spin
	probe.grounded = c.grounded
	probe.gas = c.gas
	probe.stick = c.stick
	probe.steer_angle = c.steer_angle
	probe.rack = c.rack
	probe.slide = c.slide
	probe.drift = c.drift
	probe.roll = c.roll
	probe.slide_lock = c.slide_lock
	probe.boost = c.boost
	probe.boosting = c.boosting
	probe.boost_left = c.boost_left
	probe.fuel = c.fuel
	probe.air = c.air
	probe.detach = c.detach
	probe.flip = c.flip
	probe.axis = c.axis
	probe.dodge_ticks = c.dodge_ticks
	probe.jump = c.jump
	probe.hold_ticks = c.hold_ticks
	probe.hold = c.hold
	probe.kick = c.kick
	probe.upside = c.upside

func project(c: Car,b: Orb,width: float,depth: float,roof: float,at: Vector3) -> void:
	path.clear()
	contact_tick = -1
	if not b or not b.live or b.contacts & 1 or c.buffer>0: return
	var delta := b.p-at
	var closing := (c.v-b.v).dot(delta.normalized())
	if closing<0.7 or delta.length()>minf(24,5+closing*TICKS*DT): return
	_copy(c,at)
	if b.kind!=sample.kind: sample = Orb.new(b.kind,b.p)
	sample.reset(b.p,b.v)
	sample.spin = b.spin
	sample.goal_size = b.goal_size
	sample.goals = b.goals
	for i in TICKS:
		probe.step(DT,width,depth,roof)
		if b.world and not b.world.fixtures.is_empty() and b.world.near_fixture(sample.p): return
		sample.step(DT,width,depth,roof,probe)
		if sample.last!=0: continue
		contact_tick = i+1
		strike = sample.v
		if strike.length()<3: return
		var gap := clampf(1.45/strike.length(),0.022,0.083)
		for j in 10:
			var t := gap*(j+2)
			var pos: Vector3 = sample.p+strike*t*(1-0.01528*t)+Vector3.DOWN*0.5*Orb.GRAVITY[b.kind]*t*t
			if pos.y<b.radius-0.03 and strike.y>1: break
			pos.y = maxf(pos.y,b.radius)
			if absf(pos.z)>depth or Car.Surface.sample(pos,width,roof).w<b.radius-0.01: break
			path.append(pos)
		return

func draw(h: Control,cam: Camera3D,origin: Vector3) -> void:
	if path.is_empty(): return
	var scale: float = h.game.view.factor
	for j in path.size():
		var p := path[j]+origin
		if cam.is_position_behind(p): continue
		var point := cam.unproject_position(p)/scale
		if point.x<4 or point.x>636 or point.y<43 or point.y>316: continue
		var size := 1.8 if j==path.size()-1 else 1.15
		h.draw_circle(point,size+0.9,Color("14142bc9"))
		h.draw_circle(point,size,Color("ffcc60") if j==path.size()-1 else Color("75ffe6"))

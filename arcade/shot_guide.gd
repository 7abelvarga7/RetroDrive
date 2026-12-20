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
	strike = Vector3.ZERO
	if not b or not b.live or b.contacts & 1 or c.buffer>0: return
	var delta := b.p-at
	var closing := (c.v-b.v).dot(delta.normalized())
	# A stationary car can still reach a nearby ball under throttle.
	var powered := absf(c.gas)>0.01 or c.boost or c.boosting
	if closing<0.7 and not powered: return
	var reach := 5.0+closing*TICKS*DT+(5.6 if powered else 0.0)
	if delta.length()>minf(24,reach): return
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
		# Follow the live fixed-step path through rolling, spin and bank
		# rebounds. Stop where an unsimulated fixture could change it.
		var stride := clampi(roundi(1.45/(strike.length()*DT)),3,10)
		for j in range(1,11*stride+1):
			if b.world and b.world.near_fixture(sample.p): return
			sample.step(DT,width,depth,roof)
			if sample.goals and absf(sample.p.z)>=depth+sample.radius: return
			if j>=2*stride and j%stride==0: path.append(sample.p)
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

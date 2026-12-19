extends RefCounted
const Match := preload("res://arcade/round.gd")
const Controls := preload("res://simulation/afterburn/controls.gd")
const Car := Match.Car
const Orb := Match.Orb
const Profile := Car.Profile
const S := Profile.S
const DT := Profile.STEP
var verify: Callable
var observations := {}

func step(c: Car,n := 1) -> void:
	for i in n: c.step(DT,180,240,64)

func targets() -> void:
	var c := Car.new()
	c.spawn(Vector3.ZERO)
	c.gas = 1
	step(c,120)
	observations.speed_1s_mps = c.v.length()/S
	step(c,300)
	observations.cruise_mps = c.v.length()/S
	c.boost = true
	step(c,120)
	observations.boost_cap_mps = c.v.length()/S
	observations.tank_1s = c.fuel
	c.boost = false
	for brake in [true,false]:
		c.spawn(Vector3.ZERO)
		c.v = Vector3.FORWARD*S*14
		c.gas = -1 if brake else 0
		for i in 400:
			step(c)
			if c.v.is_zero_approx(): break
		verify.call(c.v.is_zero_approx(),"brake/coast must stop before reversing")
		observations["braking_from_14_m" if brake else "coast_from_14_m"] = -c.p.z/S
	# Maintain each entry speed so each measurement isolates the steering curve.
	for speed in [5,10,15]:
		c.spawn(Vector3.ZERO)
		c.gas = 1
		c.stick = Vector2.RIGHT
		var distance := 0.0
		var radians := 0.0
		while radians<TAU:
			c.v += c.face()*(speed*S-c.face().dot(c.v))
			var old := c.face()
			step(c)
			distance += c.prev.distance_to(c.p)
			radians += old.angle_to(c.face())
			if distance>160: break
		observations["radius_%d_m"%speed] = distance/(radians*S)
		verify.call(c.p.distance_to(Vector3.UP*c.half.y)<1.3,"circle closes")
	for held in [false,true]:
		c.spawn(Vector3.ZERO)
		c.gas = 0
		c.stick = Vector2.ZERO
		c.jump = held
		c.jump_tap()
		var peak := 0.0
		var ticks := 0
		for i in 300:
			step(c)
			ticks += 1
			peak = maxf(peak,c.p.y-c.half.y)
			if c.grounded: break
		observations["held_height_m" if held else "tap_height_m"] = peak/S
		observations["held_air_s" if held else "tap_air_s"] = ticks*DT
	observations.ball_radius_m = Orb.new(0,Vector3.ZERO).radius/S
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/afterburn_reference.json"))
	verify.call(fixture.profile==Profile.REV and fixture.expected.size()==observations.size(),"fixture revision")
	for k in fixture.expected:
		var expected: float = fixture.expected[k]
		var measured: float = observations[k]
		var err := absf(expected-measured)/expected
		print("%s target %.4f measured %.4f error %.2f%%"%[k,expected,measured,err*100])
		verify.call(err<=fixture.tolerance,k+" outside calibration tolerance")

func sequence(rate: int) -> Array:
	var input := Controls.new()
	var c := Car.new()
	c.spawn(Vector3.ZERO)
	for pair in [[1,Controls.FORWARD],[10,Controls.JUMP],[17,Controls.BOOST],[59,Controls.JUMP]]:
		input.enqueue(pair[1],true,pair[0],{})
		input.enqueue(pair[1],false,pair[0]+(5 if pair[1]==Controls.JUMP else 80),{})
	var result := []
	var n := 0
	for frame in rate:
		for j in int(120.0/rate):
			var data := input.consume(n,{})
			input.apply(c,data,true)
			step(c)
			result.append([data.held,data.pressed,c.p,c.v,c.frame,c.fuel])
			n += 1
	return result

func mechanics() -> void:
	var baseline := sequence(120)
	verify.call(sequence(30)==baseline and sequence(60)==baseline,"30/60/120 same timestamped replay")
	var input := Controls.new()
	var axes := {JOY_AXIS_LEFT_X:0.66}
	var c := Car.new()
	c.spawn(Vector3.ZERO)
	input.enqueue(Controls.JUMP,true,0,{})
	input.enqueue(Controls.JUMP,false,0,{})
	input.apply(c,input.consume(0,{}),true)
	step(c,10)
	verify.call(c.dodge>0 and not c.jump,"press and release survive same tick")
	input.enqueue(Controls.JUMP,true,10,axes)
	axes[JOY_AXIS_LEFT_X] = 1.0
	input.apply(c,input.consume(10,axes),true)
	step(c)
	verify.call(c.flip==0 and c.dodge==0 and c.stick.x>0.9,"dodge before sensitivity at press")
	input.clear(axes)
	verify.call(input.stick(axes)==Vector2.ZERO,"held stick suppressed")
	axes[JOY_AXIS_LEFT_X] = 0.0
	input.stick(axes)
	axes[JOY_AXIS_LEFT_X] = 0.535
	verify.call(absf(input.stick(axes).x-0.5)<0.0001,"single radial correction")
	input.bind(Controls.JUMP,KEY_SHIFT,false)
	input.bind(Controls.BOOST,JOY_BUTTON_A,true)
	input.options.steer = 1.85
	var cfg := ConfigFile.new()
	input.save(cfg)
	var loaded := Controls.new()
	loaded.load_prefs(cfg)
	verify.call(loaded.keys[Controls.BOOST]==KEY_SPACE and loaded.pad[Controls.JUMP]==JOY_BUTTON_B and loaded.options.steer==1.85,"binding swap and persistence")
	c = Car.new()
	c.spawn(Vector3.ZERO)
	c.jump = true
	c.jump_tap()
	step(c,24)
	verify.call(c.hold_ticks==0 and is_equal_approx(c.dodge,1.25),"hold 24 ticks")
	step(c,149)
	verify.call(c.dodge>0,"last tick of window")
	step(c)
	verify.call(c.dodge==0 and not c.grounded,"150 tick second charge")
	c.spawn(Vector3.ZERO)
	c.jump_tap()
	step(c,24)
	c.jump_tap(Vector2.DOWN)
	step(c,14)
	var speed := c.v.z
	c.stick = Vector2.UP
	step(c)
	verify.call(c.flip==0 and c.v.z>=speed-0.05,"half flip cancel preserves momentum")
	var climb := c.v.y
	c.stick = Vector2.ZERO
	step(c,12)
	verify.call(is_equal_approx(c.v.y,climb-Profile.G*DT*12),"cancelled flip returns to ballistic flight")
	c = Car.new()
	c.spawn(Vector3.ZERO)
	for pedal in [-1,1]:
		# A landing can leave a tiny opposite velocity after projection.
		c.gas = pedal
		c.v = c.face()*(-0.0000001*pedal)
		step(c)
		verify.call(c.v.dot(c.face())*pedal>0.1,"drive immediately from near rest")
	c.spawn(Vector3.ZERO)
	c.v = Vector3.FORWARD*12
	c.gas = 1
	step(c)
	var theta := c.wheels.angles.x
	verify.call(absf(theta-c.travel/c.wheels.radii.x)<0.001,"rolling distance")
	c.v = Vector3.BACK*12
	c.gas = -1
	step(c)
	verify.call(absf(angle_difference(0,c.wheels.angles.x))<0.0001,"reverse unwinds spin")
	c.gas = 1
	c.v = Vector3.FORWARD*20
	c.stick = Vector2.RIGHT
	c.slide = true
	step(c,29)
	var slip := absf(c.v.dot(c.frame.x))
	verify.call(slip>4 and c.wheels.lock.x!=c.wheels.lock.y and c.wheels.lock.z==0,"drift and independent front steering")
	c.stick = Vector2.ZERO
	c.slide = false
	step(c,60)
	verify.call(absf(c.v.dot(c.frame.x))<0.1 and c.drift==0,"drift recovery")
	c.spawn(Vector3.ZERO)
	c.frame = Basis(Vector3.FORWARD,PI)
	c.p.y = 64-c.half.y
	c.v = Vector3.FORWARD*5
	step(c,190)
	verify.call(not c.grounded and c.release_charge and c.dodge>0 and c.p.y<60,"ceiling release holds charge")
	var b := Orb.new(0,Vector3(0,5,0))
	b.v = Vector3.RIGHT*Profile.MAX_BALL
	for i in 400:
		b.step(DT,18,24,18)
		verify.call(Car.Surface.sample(b.p,18,18).w>b.radius-0.002,"ball stays inside bank")
	verify.call(b.exhausted==0,"bank collision budget")
	c.spawn(Vector3.ZERO)
	b.reset(Vector3(0,1.8,-3.6),Vector3.BACK*Profile.MAX_BALL)
	b.step(DT,38,53,31,c)
	verify.call(b.base_impulse>0 and b.correction>0 and b.v.z<0,"fast swept bumper")
	b.v = Vector3.BACK*5
	b.p = Vector3(0,1.8,-2.61)
	verify.call(b.touch(c,0)==0,"persistent touch has no new arcade impulse")

func underside_contacts() -> void:
	for body in 3:
		for shore in [false,true]:
			var c := Car.new(body)
			var build := Car.Shore.INITIAL.duplicate()
			build[Car.Shore.DRIVE] = int(shore)
			c.install(build)
			c.spawn(Vector3.ZERO)
			c.grounded = false
			c.air = 0.3
			c.frame = Basis(Vector3.FORWARD,PI)
			c.p.y = 10
			c.snap_pose()
			# The body travels sideways during a substep. Test the impact
			# pose halfway through, not the pose at the end of the tick.
			c.p.x += 0.36
			for i in 5:
				var b := Orb.new(i,Vector3.ZERO)
				var at := c.prev.lerp(c.p,0.5)+c.frame*(c.offset-Vector3.UP*(c.half.y+b.radius))
				for side in [0.0,0.6]:
					c.reset_touch = false
					c.dodge = 0
					b.reset(at+c.frame.x*side,Vector3.ZERO)
					b.touch(c,0,0.5)
					verify.call(c.reset_touch==(side==0) and (c.dodge>0)==c.reset_touch,"underside contact body %d shore %s ball %d offset %.1f"%[body,shore,i,side])

func run(check: Callable) -> void:
	verify = check
	targets()
	mechanics()
	underside_contacts()

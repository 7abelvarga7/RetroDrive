extends RefCounted
const Car := preload("res://simulation/car.gd")
const Route := preload("res://racing/courses.gd")
const Book := Route.Book
const DT := 1.0/60

# Uniform straight test rig. Vary only the specified quantity in each run.
func _rig(car: Car,track: Route,surface: int,slope := 0.0,bank := 0.0) -> void:
	track.surfaces.fill(surface)
	track.banks.fill(bank)
	for i in track.points.size():
		track.levels[i] = wrapf(i*track.step,-track.total/2,track.total/2)*slope
	car.dynamics = Car.Dynamics.new()
	car.dynamics.setup(car,track)
	car.heading = PI/2
	car.velocity = Vector2.RIGHT*(100.0/3.6)
	car.pos = Vector2.ZERO
	car.steering_input = 0
	car.slide_weight = 0
	car.lock_angle = 0
	car.dynamics.seat(car,0,0,0)

func _stop(c: Car,r: Route,surface: int,slope := 0.0) -> float:
	_rig(c,r,surface,slope)
	for j in 600:
		c.drive(DT,-1,0,false)
		c.tick(DT)
		c.dynamics.seat(c,c.pos.x,c.pos.y,DT)
		if c.velocity.length()<0.1: return c.pos.x
	return INF

func verify(t: SceneTree,g: Node) -> void:
	var road := Route.new()
	road.venue(3)
	var c := Car.new()
	c.setup(g.fleet,"rally",Vector2.ZERO,PI/2,1)
	c.pilot = "player"
	c.circuit = true
	var dry := _stop(c,road,Book.TARMAC)
	var wet := _stop(c,road,Book.WET)
	var snow := _stop(c,road,Book.SNOW)
	var up := _stop(c,road,Book.TARMAC,0.12)
	var down := _stop(c,road,Book.TARMAC,-0.12)
	print("100 km/h stop (m), rally dry/wet/snow, uphill/downhill ",Vector3(dry,wet,snow)," ",Vector2(up,down))
	t.check(24<dry and dry<45 and dry+3<wet and wet+5<snow and snow<95,"surface-specific stops")
	t.check(up<dry-1 and down>dry+1 and down<55,"grade changes braking distance")
	_rig(c,road,Book.TARMAC,0.12,-0.23)
	t.check(absf(tan(c.dynamics.pitch)+0.12)<0.002 and absf(tan(c.dynamics.roll)-0.23)<0.002,"wheel plane matches bank and climb")
	c.velocity = Vector2.ZERO
	for i in 120:
		c.drive(DT,0,0,true)
		c.tick(DT)
		c.dynamics.seat(c,c.pos.x,c.pos.y,DT)
	t.check(c.pos.length()<0.01,"park brake holds a slope")
	_rig(c,road,Book.TARMAC)
	c.drive(DT,-1,1,false)
	c.tick(DT)
	c.dynamics.seat(c,c.pos.x,c.pos.y,DT)
	c.drive(DT,-1,1,false)
	t.check(c.dynamics.locks.x>c.dynamics.locks.y and c.dynamics.locks.y>0,"inside front wheel has greater lock")
	t.check(c.dynamics.load.x+c.dynamics.load.y>0.52 and absf(c.dynamics.load.dot(Vector4.ONE)-1)<0.001,"braking transfers load forwards")
	_rig(c,road,Book.GRAVEL)
	var mu := c.dynamics.traction.x
	c.dynamics.seat(c,0,road.width-1.05,0)
	t.check(c.dynamics.traction.x<mu and c.dynamics.traction.y>c.dynamics.traction.x,"outside tyres lose grip on the shoulder")
	_rig(c,road,Book.TARMAC)
	c.dynamics.lift_rate = 3.2
	var air := 0
	for i in 120:
		c.dynamics.seat(c,0,0,DT)
		if not c.dynamics.contact: air += 1
	t.check(air>10 and air<54 and c.dynamics.contact and absf(c.dynamics.ride-0.035)<0.01,"suspension unloads and settles")
	_rig(c,road,Book.TARMAC)
	var width := Car.Dynamics.extent(c,Vector2.DOWN)
	c.heading = 0.0
	t.check(Car.Dynamics.extent(c,Vector2.DOWN)>width+0.9,"a sideways car needs bumper clearance")
	c.velocity = Vector2(18,9)
	c.dynamics.wall(c,Vector2.DOWN,9)
	t.check(c.velocity.y<0 and c.velocity.x>14 and c.velocity.x<18,"glancing wall blow preserves tangential motion")
	_gearbox(t)
	_surface_tests(t,c,road)
	var hold := c.mesh
	c.mesh = null
	c.free()

func _gearbox(t: SceneTree) -> void:
	for kind: String in ["formula","rally","talon","pickup"]:
		var box := preload("res://racing/transmission.gd").new()
		box.setup(kind,78)
		var count := 8 if kind=="formula" else (5 if kind=="pickup" else 6)
		var changes := 0
		var continuous := true
		var previous := 1
		for i in 960:
			var force := box.update(DT,78*i/960.0,1.0,true,0.0)
			if box.gear>previous: changes += 1
			if box.gear<previous or force<0 or force>1.15 or box.rpm>1.05: continuous = false
			previous = box.gear
		t.check(continuous and changes==count-1 and box.gear==count,"gear sequence "+kind)
		for j in 35: box.update(DT,10,0,false,0)
		t.check(box.gear==count,"no airborne downshift "+kind)
		for j in 30: box.update(DT,78*box.ratios[-2]*0.89,0,true,0)
		t.check(box.gear==count,"shift hysteresis "+kind)
		box.update(DT,0,-1,true,0)
		t.check(box.gear==1 and not box.shift,"reverse resets automatic "+kind)

func _surface_tests(t: SceneTree,c: Car,road: Route) -> void:
	var mud := _stop(c,road,Book.MUD)
	var rock := _stop(c,road,Book.ROCK)
	t.check(mud>rock+9 and mud<90,"mud and rock stop distances")
	_rig(c,road,Book.MUD)
	c.velocity = Vector2.ZERO
	for frame in 30:
		c.drive(DT,1,0,false)
		c.tick(DT)
		c.dynamics.seat(c,c.pos.x,c.pos.y,DT)
	t.check(c.dynamics.spin>0.5 and c.dynamics.wheel_speed.z>c.velocity.x,"visible wheelspin on mud")
	_rig(c,road,Book.TARMAC)
	c.dynamics.heights += Vector4(0.06,0,0,0.06)
	c.drive(DT,0,0,false)
	t.check(c.dynamics.load.x>c.dynamics.load.y and c.dynamics.load.w>c.dynamics.load.z and is_equal_approx(c.dynamics.load.dot(Vector4.ONE),1.0),"diagonal support on a rut")
	c.dynamics.contact = false
	var airborne := c.velocity.x
	c.drive(DT,-1,0,false)
	t.check(absf(c.velocity.x-(airborne-airborne*airborne*0.00136*DT))<0.0001,"only air resistance during a jump")
	var bends := PackedFloat32Array()
	for surface: int in [Book.TARMAC,Book.WET,Book.MUD]:
		_rig(c,road,surface)
		for frame in 42:
			c.drive(DT,0,0.91,false)
			c.tick(DT)
			c.dynamics.seat(c,c.pos.x,0,DT)
		bends.append(Vector2.RIGHT.angle_to(c.velocity))
	print("Rally corner deflection in radians, dry/wet/mud ",bends)
	t.check(bends[0]>bends[1] and bends[1]>bends[2] and bends[2]>0,"less lateral grip in rain and mud")

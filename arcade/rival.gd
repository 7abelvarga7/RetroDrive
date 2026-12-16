extends RefCounted
const Car := preload("res://arcade/chassis.gd")
const Orb := preload("res://arcade/orb.gd")
var skill := 0.5
var decision := 0.0
var aim := Vector3.ZERO
var pace := 0.0
var locked := 0.0
var reversing := 0.0
var stall := 0.0
var attack := false
var forecast := Orb.new(Orb.PULSE,Vector3.ZERO)

# Predict a rebound with the same spin, drag, corner and goal geometry as the
# match. The cheap decision clock caps this at ~23 predictions per second.
func intercept(b: Orb,horizon: float,width: float,depth: float) -> Vector3:
	forecast.reset(b.p,b.v)
	forecast.spin = b.spin
	forecast.goals = b.goals
	forecast.goal_size = b.goal_size
	var steps := clampi(ceili(horizon*30),1,36)
	for i in steps: forecast.step(horizon/steps,width,depth,31)
	return forecast.p

func drive(c: Car,dt: float) -> void:
	var direction := aim-c.p
	direction.y = 0
	var f := c.face()
	f.y = 0
	var angle := f.signed_angle_to(direction,Vector3.UP)
	locked -= dt
	reversing -= dt
	if c.v.length()<1.6 and direction.length()>3 and pace>1:
		stall += dt
		if stall>0.63:
			reversing = 0.61
			stall = 0
	else: stall = 0
	var speed := c.v.dot(f)
	var limit := minf(pace,lerpf(42,8,smoothstep(0.24,1.56,absf(angle))))
	c.stick = Vector2(clampf(-angle*1.72,-1,1),0)
	c.gas = clampf((limit-speed)*0.32,-1,1)
	c.slide = absf(angle)>1.24 and absf(speed)>8
	c.boost = skill>0.28 and absf(angle)<0.31 and speed<limit-2 and direction.length()>8
	if reversing>0:
		c.gas = -1
		c.boost = false
		c.stick.x *= -1
	if not c.grounded:
		c.stick.y = clampf(-c.face().y*2.7,-1,1)
		c.stick.x *= 0.42

func duel(c: Car,b: Orb,dt: float,t: float,width: float,depth: float) -> void:
	decision -= dt
	var dist := c.p.distance_to(b.p)
	if decision<=0:
		decision = lerpf(0.41,0.043,skill)
		var time := clampf(dist/(22+12*skill),0.03,1.16)
		var horizon := time*(0.2+0.69*skill)
		var predicted := b.p+b.v*horizon
		if skill>=0.5 and (absf(predicted.x)>width-6 or absf(predicted.z)>depth-6 or b.p.y>3 or b.v.y>4):
			predicted = intercept(b,horizon,width,depth)
		predicted.x = clampf(predicted.x,-width+4,width-4)
		predicted.z = clampf(predicted.z,-depth+2,depth-2)
		var line := Vector3(0,0,depth)-predicted
		line.y = 0
		line = line.normalized()
		var behind := (predicted-c.p).dot(line)
		var flank := Vector3.RIGHT*(1.0 if c.p.x>predicted.x else -1.0)
		# Approach on the attacking side or sweep the ball away from goal.
		attack = behind>0.22 or predicted.z < -depth+7
		if attack:
			var alignment := (predicted-c.p).slide(Vector3.UP).normalized().dot(line)
			var offset := lerpf(10,0,smoothstep(0.52,0.986,alignment))
			aim = predicted-line*minf(offset,dist*0.68)
			if dist<5.6 and alignment>0.67: aim = b.p+line*2.1
		else:
			aim = predicted-line*6.4+flank*(4 if absf(c.p.x-predicted.x)<4 else 0)
		if skill>0.38:
			# Cut back inside on threatening rebounds. When the rival is
			# goal-side, intercept on the ball's path and clear outwards.
			var defend := b.v.z< -7 and (b.p.z<5 or b.v.z< -22)
			if defend:
				var when := clampf((b.p.z+depth-6)/-b.v.z,0,3.8)
				var cross_x := b.p.x+b.v.x*when
				var wall := width-b.radius
				cross_x = wall-absf(fposmod(cross_x+wall,4*wall)-2*wall)
				if absf(cross_x)<20 or c.p.z>b.p.z:
					attack = true
					aim = Vector3(clampf(cross_x,-13,13),0,-depth+6)
					if c.p.z<b.p.z and dist<14:
						aim = b.p + b.v*minf(0.24,dist/maxf(12,b.v.length()+c.v.length()))
			elif not attack and behind<0:
				# Get clear of the ball's lane before driving back.
				aim = predicted-line*minf(13,5+dist*0.4)+flank*6
		if b.last<0 and b.p.z==0 and c.p.z<0 and skill>0.42:
			# Cut across the starting diagonal early to arrive nose-on.
			var lead := clampf((-c.p.z-9.0)*0.39,0,8.0)
			aim = b.p-Vector3.BACK*lead
		aim.x += sin(t*2.4)*3.9*(1-skill)
		aim.x = clampf(aim.x,-width+2,width-2)
		aim.z = clampf(aim.z,-depth+2,depth-2)
		pace = lerpf(9.0,45.0,skill)
		if not attack: pace *= 0.76
		if b.p.z>0 and dist<20:
			# Settle the approach instead of circling a slow ball near goal.
			var align := (b.p-c.p).slide(Vector3.UP).normalized().dot(line)
			var control := lerpf(8,24,smoothstep(0.33,0.96,align))
			pace = minf(pace,control+b.v.length()*0.43)
	drive(c,dt)
	var lined_up := c.face().dot(c.p.direction_to(b.p))>0.74
	# Meet an incoming lob before it crosses the goal line. Test relative
	# motion so the keeper holds its jump if the ball passes to one side.
	if skill>0.55 and c.grounded and b.v.z< -4 and c.p.z< -depth*0.42 and locked<=0 and b.p.y>2.7:
		var relative := (b.v-c.v).slide(Vector3.UP)
		var eta := -(b.p-c.p).dot(relative)/maxf(0.01,relative.length_squared())
		if eta>0.1 and eta<0.24+0.26*skill:
			var meet := b.p+relative*eta-c.p
			var height: float = b.p.y+b.v.y*eta-0.5*Orb.GRAVITY[b.kind]*eta*eta
			if meet.slide(Vector3.UP).length()<2.65 and height>2.7 and height<7.6:
				c.jump_tap()
				locked = 0.94
	if attack and c.face().z>0.15 and c.grounded and lined_up and skill>0.46 and dist<3.0+c.v.length()*(0.175+0.026*skill) and locked<=0 and b.p.y<6:
		c.jump_tap()
		locked = 1.3
	c.jump = b.p.y>3.6 or (c.air<0.042 and skill>0.38)
	if not c.grounded and c.air>0.10 and c.dodge>0 and dist<4.2 and lined_up:
		c.stick.y = -1
		c.jump_tap()

func circuit(c: Car,target: Vector3,next: Vector3,dt: float) -> void:
	var to := target-c.p
	var turn := to.normalized().dot(target.direction_to(next))
	var corner := lerpf(12.0,33.0,smoothstep(0.03,0.98,turn))
	aim = target
	pace = minf(9.5+15.9*skill,sqrt(corner*corner+maxf(to.length()-7,0)*63))
	drive(c,dt)
	if c.grounded and target.y>4.5 and to.length()<maxf(10,c.v.length()*0.79) and locked<=0:
		locked = 1.12
		c.jump_tap()
	c.jump = true

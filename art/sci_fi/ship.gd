extends Node3D
const Art = preload("res://art/sci_fi/ink_mesh.gd")
const Parts = preload("res://art/sci_fi/parts.gd")
var parts := Parts.new()
const AQUA := Color("62f3ff")
var jets: Array[Node3D] = []
var shell: MeshInstance3D
var speed := 0.0
var heading := 0.0
var tilt := 0.0
var energy := 100.0
var hull := 100.0
var guarded := false
var exhausted := false
var cooldown := 0.0
var hit_time := 0.0
var top_speed := 28.0
var turn_rate := 1.65

func build() -> void:
	var b := Art.new()
	var m := parts.items
	top_speed = parts.speed()
	turn_rate = parts.turn()
	var paint := Color(Parts.PAINT[m[4]])
	var accent := Color(Parts.PAINT[(m[4]+2)%4])
	if m[0]:
		b.tube(Vector3(0,2.36,0),Vector3(0,2.56,0),0.54,paint,0.38)
		b.tube(Vector3(0,2.5,0),Vector3(0,3.19,0),0.058,AQUA)
	for side: int in [-1,1]:
		var x := side*1.39
		if m[1]:
			b.tri(Vector3(x,0,-2),Vector3(side*4.2,0,1.78),Vector3(x,0,1.6),paint)
		b.box(Vector3(side*2.81,0.125,0.61),Vector3(0.34,0.07,1.06),accent,Basis(Vector3.UP,-side*0.28))
		b.tube(Vector3(x,-0.23,-0.7),Vector3(x,-0.23,-2.33),0.14,Color("394160"))
		if m[7]:
			b.tube(Vector3(x,-0.53,-0.77),Vector3(x,-0.53,-2.47),0.12,AQUA)
		if m[3]:
			for row in 3:
				b.tube(Vector3(side*1.91,0.07,-0.4+0.23*row),Vector3(side*1.91,0.07,-0.29+0.23*row),0.64,accent)
		if m[8]:
			b.tube(Vector3(x,0.13,1.22),Vector3(x,1.54,1.84),0.14,Color("ff4dab"),0.035)
	b.tube(Vector3(0,-0.45,0),Vector3(0,-0.93,0),0.45,AQUA,0.57+m[5]*0.3)
	if m[6]:
		b.tube(Vector3(0,0.24,0),Vector3(0,0.32,0),2.2,AQUA,-1,6)
	b.ball(Vector3.ZERO,Vector3(2.62,0.57,2.17),paint,32,12)
	b.tube(Vector3(0,-0.24,0),Vector3(0,0.12,0),2.26,Color("332e46"),2.47,32)
	b.tube(Vector3(0,0.11,0),Vector3(0,0.23,0),2.43,Color("ffdda1"),2.19,32)
	b.tube(Vector3(0,0.35,0),Vector3(0,0.54,0),1.76,Color("473856"),1.6,28)
	for i in 14:
		var a := TAU*i/14
		b.ball(Vector3(sin(a)*2.31,0,cos(a)*2.31),Vector3(0.13,0.115,0.13),AQUA)
	for s: int in [-1,1]:
		b.box(Vector3(s*2.39,0,0.5),Vector3(2.09,0.22,1.03),paint,Basis(Vector3.UP,-s*0.28))
		b.box(Vector3(s*3.26,0.18,0.76),Vector3(0.14,0.73,1.04),Color("ffd45d"),Basis(Vector3.FORWARD,s*0.46))
		var j := Art.new()
		if m[2]:
			j.tube(Vector3(0,0,0.91),Vector3(0,0,1.04),0.74,paint)
		j.tube(Vector3(0,0,-1.26),Vector3(0,0,1.15),0.52,Color("fcead4"),0.63,18)
		j.tube(Vector3(0,0,0.61),Vector3(0,0,1.34),0.66,Color("504362"),0.54,18)
		j.tube(Vector3(0,0,1.345),Vector3(0,0,1.45),0.47,AQUA,0.37,18)
		j.ball(Vector3(0,0,1.474),Vector3(0.25,0.25,0.08),Color.WHITE)
		jets.append(j.make(self,Vector3(s*1.91,0.07,0.52)))
	b.make(self)
	var dome := Art.new()
	dome.ball(Vector3(0,0.49,0),Vector3(1.76,1.96,1.73),Color.WHITE,32,18)
	Art.glass(dome.make(self),Color(0.34,0.93,1.0,0.19))
	var streak := Art.new()
	for i in 9:
		var a := i*0.102
		streak.tube(Vector3(-1.3*cos(a),0.49+1.43*sin(a),1.19),Vector3(-1.3*cos(a+0.102),0.49+1.43*sin(a+0.102),1.19),0.031,Color.WHITE)
	streak.make(self)
	shell = shield(self,4.25,1.0)
	shell.visible = false

static func shield(parent: Node3D, radius: float, height: float) -> MeshInstance3D:
	var hex := Art.new()
	for i in 6:
		var t := i*TAU/6
		var u := (i+1)*TAU/6
		var a := Vector3(radius*cos(t),height,radius*sin(t))
		var b := Vector3(radius*cos(u),height,radius*sin(u))
		var h := Vector3.UP*radius*0.45
		hex.tube(a-h,b-h,0.042,AQUA)
		hex.tube(a+h,b+h,0.042,AQUA)
		hex.tube(a-h,a+h,0.042,AQUA)
		for k in 6:
			var d := (b-a)*0.34
			var v := (a+b)*0.5
			var l := k*TAU/6
			var m := (k+1)*TAU/6
			hex.tube(v+d*cos(l)+h*sin(l)*0.8,v+d*cos(m)+h*sin(m)*0.8,0.025,AQUA, -1,5)
	return hex.make(parent)

func step(dt: float, throttle: float, steer: float, lift: float, boost: bool, guard: bool) -> Vector3:
	# Require enough charge for a useful burst before engaging again.
	if exhausted and energy>=24: exhausted = false
	if energy<=0: exhausted = true
	guarded = guard and not exhausted
	var fast := boost and not exhausted
	energy = clampf(energy+dt*((-25.0+parts.items[6]*10) if guarded else (-16.0 if fast else 13.0)),0,100)
	var desired := throttle*top_speed*(2.2 if fast else 1.0)
	speed = move_toward(speed,desired,dt*(36 if fast else 23))
	heading -= steer*dt*turn_rate
	tilt = lerpf(tilt, lift*0.31,1-exp(-6*dt))
	rotation = Vector3(tilt,heading,lerpf(rotation.z,-steer*0.39,1-exp(-6*dt)))
	for j in jets:
		j.rotation.x = tilt*1.7
	shell.visible = guarded
	cooldown = maxf(cooldown-dt,0)
	hit_time = maxf(hit_time-dt,0)
	return Vector3.FORWARD.rotated(Vector3.UP,heading)*speed+Vector3.UP*lift*16.0

func damage(amount: float) -> bool:
	if guarded or hit_time>0:
		return false
	hull = maxf(hull-amount,0.0)
	hit_time = 0.55
	return true

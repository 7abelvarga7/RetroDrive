extends RefCounted
const Art := preload("res://art/sci_fi/ink_mesh.gd")
const DARK := Color("242035")
const GOLD := Color("ffbf43",0.26)
const MINT := Color("56fdef",0.14)
const CORAL := Color("ff4964",0.17)
const PAPER := Color("fff4d8")

static func ring(b: Art,r: float,c: Color,axis := Vector3.RIGHT,up := Vector3.UP,w := 0.13) -> void:
	for i in 24:
		var a := i*TAU/24
		var d := a+TAU/24
		b.tube((axis*cos(a)+up*sin(a))*r,(axis*cos(d)+up*sin(d))*r,w,c,-1,5)

static func make(id: int,variant := 0) -> ArrayMesh:
	var a := Art.new()
	var color: Color = [MINT,GOLD,CORAL,Color("d393ff",0.21)][variant%4]
	match id:
		0: # Express letter
			a.box(Vector3.ZERO,Vector3(1.7,1.08,0.27),PAPER)
			for s: int in [-1,1]:
				for z in [-0.16,0.16]:
					a.beam(Vector3(0,-0.13,z),Vector3(s*0.81,0.49,z),0.099,CORAL)
		1: # Lantern calf
			a.ball(Vector3.ZERO,Vector3(1.14,0.95,1.33),Color("52dbba"))
			for s: int in [-1,1]:
				a.ball(Vector3(s*0.84,0.72,0.04),Vector3(0.52,0.34,0.66),GOLD)
				a.ball(Vector3(s*0.48,0.3,1.04),Vector3.ONE*0.29,PAPER)
				a.ball(Vector3(s*0.48,0.3,1.26),Vector3.ONE*0.116,DARK)
				a.ball(Vector3(s*0.47,-0.77,-0.13),Vector3(0.35,0.47,0.58),DARK)
			a.tube(Vector3.UP*0.78,Vector3.UP*1.41,0.08,DARK)
			a.ball(Vector3.UP*1.54,Vector3.ONE*0.33,MINT)
		2:
			a.tube(Vector3.DOWN,Vector3.UP*0.13,0.89,DARK,1.16)
			for i in variant+1: a.tube(Vector3.UP*(i*0.52),Vector3.UP*(0.39+i*0.52),0.87,color,0.55)
			a.ball(Vector3.UP*(1.0+variant*0.52),Vector3.ONE*0.59,color)
		3:
			for side in [-4,4]:
				a.box(Vector3(side,1.7,0),Vector3(0.31,6.8,0.31),color)
				for i in 4: a.box(Vector3(side,i,0),Vector3(0.34,0.4,0.34),DARK)
			a.box(Vector3(0,5.1,0),Vector3(8.42,0.3,0.35),color)
		4: ring(a,2.38,GOLD,Vector3.RIGHT,Vector3.UP,0.19)
		5:
			a.tube(Vector3.DOWN*1.6,Vector3.UP*0.7,0.68,DARK,0.47)
			for i in 4: a.tube(Vector3.UP*(0.24*i),Vector3.UP*(0.24*i+0.15),0.81,GOLD,0.9)
			a.ball(Vector3.UP*1.35,Vector3(0.81,1.25,0.81),CORAL)
		6:
			a.ball(Vector3.ZERO,Vector3(0.83,0.75,1.05),PAPER)
			a.ball(Vector3(0,0.66,0.59),Vector3.ONE*0.51,PAPER)
			for s in [-1,1]:
				a.ball(Vector3(s*0.24,0.78,0.96),Vector3.ONE*0.11,DARK)
				a.tube(Vector3(s*0.29,-0.5,0),Vector3(s*0.31,-1,0.14),0.097,GOLD)
				a.ball(Vector3(s*0.76,0,-0.17),Vector3(0.31,0.38,0.63),color)
			a.tube(Vector3(0,0.6,0.96),Vector3(0,0.54,1.58),0.22,GOLD,0.01)
			a.ball(Vector3(0,1.2,0.57),Vector3(0.18,0.25,0.32),CORAL)
		7,9:
			a.ball(Vector3.ZERO,Vector3(1.1,0.83,0.97),DARK)
			a.ball(Vector3(0,0,0.72),Vector3.ONE*0.56,CORAL)
			a.ball(Vector3(0,0,1.2),Vector3.ONE*0.17,PAPER)
			for s in [-1,1]:
				a.box(Vector3(s*1.13,0,0),Vector3(0.51,0.12,1.31),PAPER)
				a.tube(Vector3(s*1.34,-0.11,0),Vector3(s*1.34,0.18,0),0.41,CORAL)
			if id==9:
				ring(a,2.2,GOLD)
				for i in 8:
					var v := Vector3.RIGHT.rotated(Vector3.BACK,i*PI/4)
					a.tube(v*1.79,v*2.85,0.32,DARK,0.05)
		8:
			a.box(Vector3.ZERO,Vector3(2.6,1.64,1.21),DARK)
			a.box(Vector3(0,0,0.58),Vector3(2.18,1.04,0.19),MINT)
			a.beam(Vector3.UP*0.74,Vector3(0.61,2.31,0),0.11,PAPER)
			a.ball(Vector3(0.61,2.31,0),Vector3.ONE*0.23,CORAL)
		10: # street portal
			ring(a,2,MINT,Vector3.RIGHT,Vector3.UP,0.095)
			ring(a,1.71,GOLD,Vector3.RIGHT,Vector3.UP,0.052)
			for i in 7: a.ball(Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/7)*1.87,Vector3.ONE*0.13,PAPER)
	return a.mesh()

static func node(parent: Node,mesh: Mesh,p: Vector3) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = p
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n

static func ride(parent: Node,id: int) -> Node3D:
	var base := Node3D.new()
	parent.add_child(base)
	var a := Art.new()
	var hue: Color = [MINT,GOLD,CORAL][id]
	if id==0:
		a.box(Vector3(0,0.13,0),Vector3(1.48,0.35,2.61),DARK)
		a.box(Vector3(0,0.3,0),Vector3(1.34,0.21,2.36),hue)
	elif id==1:
		a.ball(Vector3(0,0.32,0.31),Vector3(0.46,0.39,1.69),hue)
		a.box(Vector3(0,0.54,0.91),Vector3(0.46,0.67,0.22),DARK)
	else:
		a.ball(Vector3.ZERO,Vector3(0.81,0.32,1.47),hue)
		a.box(Vector3.ZERO,Vector3(4.41,0.13,0.82),DARK)
	for side in [-1,1]:
		var arm := Vector3(side*0.61,0,0)
		a.tube(arm+Vector3.BACK*0.82,arm+Vector3.FORWARD*1.36,0.23,DARK,0.33)
		a.tube(arm+Vector3.FORWARD*1.36,arm+Vector3.FORWARD*1.51,0.23,MINT)
		a.ball(arm+Vector3.BACK*0.85,Vector3.ONE*0.15,PAPER)
	a.make(base)
	if id==0:
		for side in [-1,1]:
			for axle in [-1,1]:
				var w := Art.new()
				w.tube(Vector3.LEFT*0.18,Vector3.RIGHT*0.18,0.43,DARK)
				w.tube(Vector3.LEFT*0.19,Vector3.RIGHT*0.19,0.26,hue)
				w.box(Vector3.ZERO,Vector3(0.41,0.095,0.51),PAPER)
				w.make(base,Vector3(side*0.84,-0.08,axle*0.87))
	return base

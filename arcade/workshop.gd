extends RefCounted
const Geo := preload("res://art/geometry.gd")
const Modern := preload("res://art/modern.gd")
const Orb := preload("res://arcade/orb.gd")
const INK := Color("18182e")
const ICE := Color("fff3dc")
const GOLD := Color("ffbf43")
const MINT := Color("4ff8d8")
const ROSE := Color("ff507c")
const BLUE := Color("5fcfff")

static func lit(c: Color,glow := 0.72) -> Color:
	return Color(c,1-glow)

static func ring(g: Geo,p: Vector3,x: Vector3,y: Vector3,r: float,w: float,c: Color,n := 36,dash := false) -> void:
	for i in n:
		if dash and i%3==2: continue
		var a := i*TAU/n
		var b := (i+1)*TAU/n
		g.beam(p+(x*cos(a)+y*sin(a))*r,p+(x*cos(b)+y*sin(b))*r,w,c)

# Broad, cutaway electric hillclimber. Exposed wishbones, glass teardrop
# canopy, two swept side fins and a split light bar. All coordinates nose +Z.
static func manta(mat: Material,c: Color) -> ArrayMesh:
	var g := Geo.new()
	var glass := Color("143451")
	var stripe := lit(ICE,0.27)
	g.box(Vector3(0,0.28,0),Vector3(1.09,0.24,2.25),INK,Basis.IDENTITY,Vector2(1.14,1.04))
	g.box(Vector3(0,0.443,0.02),Vector3(1.25,0.29,1.99),c,Basis.IDENTITY,Vector2(0.82,0.81))
	g.box(Vector3(0,0.40,0.96),Vector3(1.35,0.195,0.51),c,Basis(Vector3.RIGHT,0.18),Vector2(0.85,0.94))
	g.box(Vector3(0,0.26,1.19),Vector3(1.45,0.069,0.13),INK)
	g.box(Vector3(0,0.66,-0.05),Vector3(0.98,0.43,1.23),glass,Basis(Vector3.RIGHT,0.105),Vector2(0.71,0.42))
	g.box(Vector3(0,0.886,-0.095),Vector3(0.67,0.05,0.46),c,Basis(Vector3.RIGHT,0.105))
	g.box(Vector3(0,0.56,-0.81),Vector3(0.82,0.17,0.57),INK)
	for i in 4:
		g.box(Vector3(0,0.65,-0.65-i*0.095),Vector3(0.65,0.038,0.034),Color("5d6381"))
	for side: int in [-1,1]:
		var x := side*0.71
		for axle: int in [-1,1]:
			var hub := Vector3(x,0.314,axle*0.815)
			g.beam(hub,Vector3(x*0.43,0.285,axle*0.47),0.079,INK)
			g.beam(hub,Vector3(x*0.47,0.56,axle*0.59),0.056,GOLD)
			Modern._wheel(g,hub,side,0.314,ICE)
			var start := g.points.size()
			for i in 10:
				var t := Basis(Vector3.RIGHT,TAU*i/10)
				g.box(hub+t.y*0.305,Vector3(0.296,0.022,0.094),Color("343049") if i else c,t)
			g.box(hub+Vector3.RIGHT*side*0.149,Vector3(0.025,0.113,0.093),GOLD)
			g.wheel(start,hub,0.314)
		g.beam(Vector3(x*0.6,0.54,0.56),Vector3(x*0.44,0.89,0.12),0.043,ICE)
		g.box(Vector3(x*0.8,0.49,-0.13),Vector3(0.34,0.24,1.03),c.darkened(0.17),Basis(Vector3.RIGHT,0.16))
		g.box(Vector3(x*0.95,0.68,-0.39),Vector3(0.083,0.54,0.55),c,Basis(Vector3.RIGHT,-0.55),Vector2(0.77,0.43))
		g.box(Vector3(x*0.95,0.894,-0.525),Vector3(0.086,0.048,0.283),stripe,Basis(Vector3.RIGHT,-0.55))
		g.box(Vector3(x*0.5,0.46,1.16),Vector3(0.51,0.053,0.092),lit(BLUE))
		g.box(Vector3(x*0.23,0.555,0.835),Vector3(0.066,0.032,0.545),stripe,Basis(Vector3.RIGHT,0.18))
		g.box(Vector3(x*0.62,0.439,-1.053),Vector3(0.38,0.32,0.372),INK,Basis.IDENTITY,Vector2(0.84,0.92))
		g.box(Vector3(x*0.62,0.43,-1.241),Vector3(0.245,0.12,0.033),lit(MINT))
		g.box(Vector3(x*0.62,0.582,-1.225),Vector3(0.381,0.044,0.05),lit(ROSE))
	return g.build(mat)

static func _point(a: int,b: int) -> Vector3:
	var t := a*TAU/24
	var h := b*PI/14-PI*0.5
	return Vector3(cos(t)*cos(h),sin(h),sin(t)*cos(h))

static func ball(mat: Material,kind: int) -> ArrayMesh:
	var g := Geo.new()
	var tint: Color = Orb.TINT[kind]
	for a in 24:
		for b in 14:
			var pane := tint.lightened(0.14 if (a/4+b/3)%2 else 0)
			match kind:
				Orb.PULSE:
					if b in [3,10] or a%6==0: pane = INK
					elif a%6==1 or b in [6,7]: pane = ICE
				Orb.FOAM:
					if (a/3+b/2)%2: pane = ICE
				Orb.CORE:
					if a%4==0 or b%4==1: pane = Color("393455")
					if b in [6,7]: pane = lit(tint.lightened(0.5))
				Orb.COMET:
					if (a+b)%6<2: pane = lit(GOLD)
				Orb.ORBIT:
					if b in [4,9] or (a+2*b)%12==0: pane = lit(ICE)
					elif b in [6,7]: pane = Color("4f5cbb")
			var u := _point(a,b)
			var v := _point(a,b+1)
			var w := _point(a+1,b+1)
			var x := _point(a+1,b)
			if b==13: g.face(u,v,x,u,pane)
			else: g.face(u,v,w,x,pane)
	return g.build(mat)

static func jets(mat: Material,tint: Color) -> ArrayMesh:
	var g := Geo.new()
	for side in [-1,1]:
		var p := Vector3(side*0.44,0,-0.92)
		var rot := Basis(Vector3.RIGHT,-PI/2)
		g.box(p,Vector3(0.32,1.82,0.22),lit(tint),rot,Vector2(0.12,0.07))
		g.box(p*Vector3(1,1,0.53),Vector3(0.35,1.01,0.18),lit(ICE),rot,Vector2(0.2,0.41))
	return g.build(mat)

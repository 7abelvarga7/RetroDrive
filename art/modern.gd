extends RefCounted
const Geometry := preload("res://art/geometry.gd")
const RUBBER := Color("191b2b")
const GLASS := Color("18324a")
const ALLOY := Color("cad8e0")
const LED := Color(0.83,0.98,1.0,0.32)
const STOP := Color(1,0.095,0.16,0.46)
# Rear glass, rear roof, front roof, windshield base, roof width and nose height.
# Longitudinal positions are fractions of overall length, positive toward the nose.
const SHAPE := {
	"solace":[-0.39,-0.21,0.076,0.29,0.67,0.81],
	"kite":[-0.435,-0.33,0.086,0.33,0.70,0.78],
	"altair":[-0.385,-0.147,0.018,0.246,0.61,0.68],
	"cascade":[-0.47,-0.36,0.07,0.271,0.74,0.84],
	"strata":[-0.46,-0.343,0.125,0.309,0.76,0.91],
	"vela":[-0.26,-0.16,0.012,0.208,0.66,0.74],
	"ion":[-0.422,-0.19,0.066,0.362,0.68,0.70],
	"summit":[-0.167,-0.125,0.142,0.29,0.77,0.93],
	"talon":[-0.34,-0.122,0.10,0.382,0.55,0.64],
	"mistral":[-0.44,-0.263,0.106,0.315,0.73,0.85],
	"regent":[-0.382,-0.252,0.085,0.264,0.72,0.87],
	"pulse":[-0.443,-0.312,0.037,0.275,0.68,0.76]
}

static func _wheel(g: Geometry,p: Vector3,s: float,r: float,metal: Color) -> void:
	var start := g.points.size()
	var outer := p+Vector3.RIGHT*0.14*s
	var inner := p-Vector3.RIGHT*0.14*s
	for i in 12:
		var a := Vector3(0,cos(i*TAU/12),sin(i*TAU/12)*s)*r
		var b := Vector3(0,cos((i+1)*TAU/12),sin((i+1)*TAU/12)*s)*r
		g.face(inner+a,inner+b,outer+b,outer+a,Color("3b3948") if i==0 else RUBBER)
		g.face(outer+a,outer+b,outer+b*0.66,outer+a*0.66,RUBBER)
		g.face(outer+a*0.66,outer+b*0.66,outer+b*0.34,outer+a*0.34,metal if i%3==0 else Color("616779"))
		g.face(outer,outer+a*0.34,outer+b*0.34,outer,GLASS)
		g.face(inner,inner+b,inner+a,inner,RUBBER)
	g.wheel(start,p,r)

static func build(g: Geometry,id: String,w: float,l: float,h: float,c: Color,lost: int,single: int,alloy := Color.TRANSPARENT) -> void:
	var profile: Array = SHAPE[id]
	var rear: float = profile[0]*l
	var back: float = profile[1]*l
	var front: float = profile[2]*l
	var windshield: float = profile[3]*l
	var roof: float = profile[4]*w*0.5
	var sport := id in ["talon","altair","vela"]
	var high := id in ["summit","strata","mistral"]
	var belt := h*(0.665 if sport else 0.606)
	var nose: float = profile[5]*belt
	var tire := 0.397 if high else (0.325 if sport else 0.348)
	var accent := c.lightened(0.18)
	var trim := RUBBER if high or sport else c.darkened(0.34)
	if single<0:
		var shell: Array = []
		for row in [[-0.5,0.78,0.91],[-0.46,0.92,0.99],[-0.31,1.0,1.03],[-0.16,0.95,1.0],
				[0.13,0.946,1.0],[0.308,0.996,0.976],[0.435,0.93,lerpf(0.95,profile[5],0.56)],[0.5,0.69 if sport else 0.79,profile[5]]]:
			var x: float = row[1]*w*0.5
			var z: float = row[0]*l
			var y: float = row[2]*belt
			var floor_y := 0.27 if high else 0.155
			shell.append(PackedVector3Array([
				Vector3(-x*0.84,floor_y,z),Vector3(x*0.84,floor_y,z),
				Vector3(x*0.965,floor_y+0.095,z),Vector3(x,y-0.124,z),Vector3(x*0.86,y-0.018,z),
				Vector3(x*0.63,y+0.021,z),Vector3(-x*0.63,y+0.021,z),Vector3(-x*0.86,y-0.018,z),
				Vector3(-x,y-0.124,z),Vector3(-x*0.965,floor_y+0.095,z)]))
		g.loft(shell,[RUBBER,trim,c,accent,c,c,c,accent,c,trim])
		if id!="vela":
			var canopy: Array = []
			for row in [[rear,0.07,w*0.39],[back,0.94,roof],[lerpf(back,front,0.55),1.0,roof*1.03],[front,0.94,roof],[windshield,0.045,w*0.393]]:
				var x: float = row[2]
				var z: float = row[0]
				var y: float = lerpf(belt,h,row[1])
				var sill := belt-0.072
				canopy.append(PackedVector3Array([Vector3(-0.428*w,sill,z),Vector3(0.428*w,sill,z),
					Vector3(x,y-0.066,z),Vector3(x*0.85,y,z),Vector3(-x*0.85,y,z),Vector3(-x,y-0.066,z)]))
			var paint := RUBBER if id in ["kite","ion","talon","mistral"] else c
			g.loft(canopy,[RUBBER,GLASS,paint,GLASS,paint,GLASS])
			var crown := (back+front)*0.5
			g.box(Vector3(0,h-0.032,crown),Vector3(roof*1.97,0.093,front-back),paint,Basis.IDENTITY,Vector2(0.90,0.91))
			if id in ["ion","regent","solace","mistral"]:
				g.box(Vector3(0,h+0.017,crown),Vector3(roof*1.54,0.026,(front-back)*0.69),Color("315470"))
		for side: float in [-1,1]:
			var x := side*w*0.5
			for axle: float in [-1,1]:
				_wheel(g,Vector3(x*0.94,tire,l*0.307*axle),side,tire,alloy if alloy.a>0 else (Color("f3ba5e") if id=="pulse" else ALLOY))
			g.box(Vector3(x*0.97,tire,0),Vector3(0.095,0.124,l*0.425),trim)
			g.box(Vector3(x*1.01,belt+0.05,windshield-0.21),Vector3(0.23,0.125,0.186),trim,Basis.IDENTITY,Vector2(0.77,0.75))
			g.beam(Vector3(x*0.81,belt,windshield),Vector3(side*roof,h-0.05,front),0.092,c)
			if id=="vela":
				g.box(Vector3(side*0.4,belt+0.15,-0.39),Vector3(0.51,0.36,0.31),Color("cd7941"),Basis(Vector3.RIGHT,-0.22),Vector2(0.78,0.84))
			else:
				g.beam(Vector3(x*0.82,belt,rear),Vector3(side*roof,h-0.057,back),0.126,c)
				if not sport:
					g.beam(Vector3(x*0.86,belt,-0.13),Vector3(side*roof,h-0.04,-0.21),0.11,RUBBER)
			if id in ["strata","cascade","mistral"]:
				g.box(Vector3(side*roof*0.86,h+0.052,(back+front)/2),Vector3(0.088,0.10,front-back),ALLOY)
			g.beam(Vector3(x*0.36,nose-0.097,l*0.505),Vector3(x*0.91,nose+0.04,l*0.441),0.116,LED)
			g.box(Vector3(x*0.56,belt*0.74,-l*0.502),Vector3(w*0.234,0.133,0.075),STOP)
			if id in ["pulse","talon"]:
				g.box(Vector3(x*0.63,belt+0.113,-l*0.44),Vector3(0.086,0.32,0.16),RUBBER)
			if id=="summit":
				g.box(Vector3(x*0.91,belt+0.042,-l*0.33),Vector3(0.105,0.18,l*0.28),c)
			if sport:
				# A swept side vent, rear diffuser tips and split front intakes.
				g.beam(Vector3(x*0.974,0.33,-l*0.076),Vector3(x,belt-0.14,-l*0.185),0.116,RUBBER)
				g.box(Vector3(x*0.56,0.244,-l*0.507),Vector3(0.195,0.10,0.142),ALLOY)
				g.box(Vector3(x*0.59,nose*0.58,l*0.495),Vector3(w*0.139,0.121,0.11),RUBBER)
			if high:
				g.box(Vector3(x*0.99,0.297,0),Vector3(0.15,0.075,l*0.42),ALLOY)
				g.box(Vector3(x*0.725,belt*0.61,-l*0.499),Vector3(0.11,0.291,0.09),STOP)
			if id in ["altair","regent","cascade","solace"]:
				g.beam(Vector3(x*0.84,belt,rear),Vector3(x*0.86,belt,windshield),0.039,ALLOY)
			if id=="pulse":
				g.box(Vector3(x,0.315,0),Vector3(0.08,0.07,l*0.39),Color("f3ba5e"))
		if id=="ion":
			g.box(Vector3(0,nose-0.086,l*0.508),Vector3(w*0.44,0.064,0.059),LED)
		elif high or id=="regent":
			g.box(Vector3(0,nose*0.68,l*0.503),Vector3(w*0.476,0.255,0.083),RUBBER)
			for bar in 5:
				g.box(Vector3(w*0.077*(bar-2),nose*0.68,l*0.504+0.05),Vector3(0.055,0.173,0.043),ALLOY)
		else:
			g.box(Vector3(0,nose*0.64,l*0.505),Vector3(w*0.39,0.136,0.077),RUBBER,Basis.IDENTITY,Vector2(0.81,1))
		if id in ["kite","mistral","strata","cascade"]:
			g.box(Vector3(0,h-0.042,back-0.081),Vector3(roof*2.01,0.095,0.264),trim)
			g.box(Vector3(0,h-0.074,back-0.214),Vector3(roof*0.86,0.061,0.04),STOP)
		g.box(Vector3(0,belt*0.48,-l*0.506),Vector3(0.47,0.149,0.066),ALLOY)
		g.box(Vector3(0,0.295,-l*0.498),Vector3(w*0.77,0.126,0.119),trim)
		if id in ["ion","regent","solace"]: g.box(Vector3(0,belt*0.74,-l*0.503),Vector3(w*0.34,0.076,0.081),STOP)
		if id in ["pulse","talon"]: g.box(Vector3(0,belt+0.264,-l*0.44),Vector3(w,0.094,0.257),RUBBER)
		if id=="summit": g.box(Vector3(0,belt+0.043,-l*0.33),Vector3(w*0.78,0.05,l*0.276),RUBBER)
		if id=="vela":
			g.box(Vector3(0,belt+0.014,-0.34),Vector3(1.41,0.073,1.33),RUBBER)
			g.box(Vector3(0,(h+belt)/2,windshield-0.34),Vector3(roof*2.12,0.078,Vector2(h-belt,0.68).length()),GLASS,Basis(Vector3.RIGHT,atan2(h-belt,0.68)))
		if id in ["talon","altair"]:
			for j in 4: g.box(Vector3(0,belt+0.067,-0.465*l+j*0.124),Vector3(w*0.55,0.048,0.076),RUBBER)
	# Maintain the same four detachable pieces as the classic fleet.
	for part in 4:
		if (single<0 and part<lost) or (single>=0 and single!=part): continue
		if part==0:
			g.box(Vector3(0,0.261,l*0.495),Vector3(w*0.83,0.104,0.18),trim)
		elif part==1:
			var run := l*0.477-windshield
			g.box(Vector3(0,(belt+nose)/2+0.059,windshield+run/2),Vector3(w*0.604,0.056,run),accent,Basis(Vector3.RIGHT,atan2(belt-nose,run)),Vector2(0.88,0.95))
		else:
			var sign_x := 1.0 if part==2 else -1.0
			var x := sign_x*w*0.477
			g.box(Vector3(x,belt*0.67,0.06),Vector3(0.056,belt*0.43,l*0.324),c,Basis.IDENTITY,Vector2(0.82,0.95))
			g.box(Vector3(x+sign_x*0.037,belt*0.81,-0.32),Vector3(0.056,0.06,0.234),ALLOY)

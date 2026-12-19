extends RefCounted
const Kit := preload("res://arcade/workshop.gd")
const Match := preload("res://arcade/round.gd")
const Geo := Kit.Geo
const SKY := ["87c4ef","f28094","87e9e9","5648ad","ff986b","26487c","afdedc","291d61","6261af","6895f9"]
const FIELD := ["374663","1b6469","367050","382954","533858","193b59","376476","272048","1c4c56","344781"]
const PAINT := ["59cfff","45e1cb","ffe078","fc72b8","ffb362","87e3ff","7efce9","ca8fff","62d9bc","d4edff"]
const INK := Kit.INK
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
var rand := RandomNumberGenerator.new()
var accent: Color
var base: Color

func make(r: Match,mat: Material,theme := -1) -> ArrayMesh:
	if theme<0: theme = r.mode
	rand.seed = 88421+theme
	var g := Geo.new()
	accent = Color(PAINT[theme])
	base = Color(FIELD[theme])
	var w := r.width
	var d := r.depth
	var c := Match.Car.CURVE
	var lane := w-c
	var step := 2*d/16.0
	for j in 16:
		var col := base if j%2==0 else base.lightened(0.038)
		g.box(Vector3(0,-0.41,(j+0.5)*step-d),Vector3(lane*2,0.82,step),col)
	for side: int in [-1,1]:
		var last := Vector3(side*lane,0,0)
		var paint := Kit.lit(accent)
		for j in range(1,21):
			var a := PI*0.5*j/20
			var pt := Vector3(side*(lane+c*sin(a)),c*(1-cos(a)),0)
			var col := paint if j in [2,17] else base.darkened(0.014*j)
			g.face(last-Z*d*side,last+Z*d*side,pt+Z*d*side,pt-Z*d*side,col)
			last = pt
		# Top bank repeats the physics radius. Open trusses keep the skyline
		# visible through the straight stretch of wall during a ceiling run.
		var top := Vector3(side*w,r.roof-c,0)
		for j in range(1,17):
			var angle := j*PI/32
			var edge := Vector3(side*(lane+c*cos(angle)),r.roof-c+c*sin(angle),0)
			g.face(top-Z*d*side,top+Z*d*side,edge+Z*d*side,edge-Z*d*side,paint if j in [2,15] else base.darkened(0.37))
			top = edge
		for j in 17:
			var z := j*step-d
			g.box(Vector3(side*w,r.roof*0.5,z),Vector3(0.08,r.roof-2*c,0.12),INK)
			g.box(Vector3(side*lane*0.5,r.roof+0.07,z),Vector3(lane,0.14,0.15),paint if j%4==0 else INK)
		# One-sided side panels allow the camera to follow a wall ride.
		for j in 16:
			var a := last+Z*(j*step-d)*side
			var b := a+Z*step*side
			g.face(a,b,b+UP*2.7,a+UP*2.7,INK.lightened(0.08) if j%2 else base)
			g.face(a+UP*2.7,b+UP*2.7,b+UP*2.9,a+UP*2.9,paint)
			for k in 3:
				var p := a+UP*0.63+Z*side*(step*0.5-1.6+k*1.3)-X*side*0.02
				g.face(p,p+Z*side*0.75,p+UP*1.4+Z*side*1.57,p+UP*1.4+Z*side*0.82,paint)
		for j in 22:
			var p := Vector3(side*(w+12),0,(j-10.5)*(2*d+11)/22)
			_scenery(g,p,side,j,theme)
		for j in 11:
			var p := Vector3((j-5)*(w+6)/5.5,0,side*(d+16))
			_scenery(g,p,side,j,theme,true)
		var tint := Kit.lit(Kit.MINT if side>0 else Kit.ROSE)
		if not r.rush and r.mode in [Match.DUEL,Match.SAVE,Match.LAB]:
			var end := Vector3(0,0,side*d)
			for s: int in [-1,1]:
				var post := end+X*s*r.goal_w
				g.beam(post,post+UP*r.goal_h,0.51,tint)
				g.beam(post,post+Z*side*4+UP*5,0.24,INK)
				g.beam(post+UP*r.goal_h,post+Z*side*4+UP*5,0.24,INK)
			g.box(end+UP*r.goal_h,Vector3(2*r.goal_w+0.6,0.52,0.55),tint)
			for i in 17:
				var p := end+X*(i-8)*r.goal_w/8.0
				g.beam(p+Z*side*4,p+UP*5+Z*side*4,0.049,Kit.ICE)
				g.beam(p+UP*5+Z*side*4,p+UP*r.goal_h,0.049,Kit.ICE)
			for i in 5: g.box(end+Z*side*4+UP*(i+0.5),Vector3(2*r.goal_w,0.044,0.044),Kit.ICE)
			g.box(end-Z*side*0.7,Vector3(2*r.goal_w,0.07,0.44),tint)
			for s: int in [-1,1]:
				g.box(end+X*s*(w+r.goal_w)*0.5,Vector3(w-r.goal_w,2.1,0.23),base.darkened(0.25))
				g.box(end+X*s*(w+r.goal_w)*0.5+UP*1.11,Vector3(w-r.goal_w,0.15,0.24),tint)
		else:
			var a := Vector3(-side*w,0,side*d)
			var b := Vector3(side*w,0,side*d)
			g.face(a,b,b+UP*3.4,a+UP*3.4,base.darkened(0.32))
			g.face(a+UP*3.4,b+UP*3.4,b+UP*3.64,a+UP*3.64,paint)
		for j in 9:
			g.box(Vector3(side*lane*0.95,0,(j-4)*d/4.7),Vector3(0.25,0.04,d/7),accent)
		g.box(Vector3(0,0.01,side*(d-2)),Vector3(2*lane,0.04,0.20),accent)
		# Hanging stadium trusses and floodlight banks.
		for j in [-1,0,1]:
			var p := Vector3((w+4)*side,0,j*(d-2))
			g.beam(p,p+UP*24,0.56,INK)
			g.box(p+UP*24,Vector3(0.9,3,9),INK)
			for k in 7:
				g.box(p+Vector3(-0.49*side,24,(k-3)*1.2),Vector3(0.12,2.07,0.90),Kit.lit(Kit.ICE))
	if r.mode==Match.LAB and not r.rush:
		# The Hangar's runway ticks are one reference metre apart.
		for j in range(-int(d/Match.Car.Profile.S)+2,int(d/Match.Car.Profile.S)-1):
			for side in [-1,1]:
				var p := Vector3(side*3.4,0.02,j*Match.Car.Profile.S)
				g.box(p,Vector3(1.05 if j%5==0 else 0.41,0.027,0.095),accent if j%5==0 else base.lightened(0.15))
		Kit.ring(g,r.start+UP*0.036,X,Z,1.88,0.10,Kit.lit(Kit.MINT),28,true)
		Kit.ring(g,(Vector3.ZERO if r.full_pitch else r.start-Z*12)+UP*0.036,X,Z,2.52,0.10,Kit.lit(Kit.GOLD),36,true)
	var line := base.lerp(Kit.ICE,0.52)
	Kit.ring(g,UP*0.022,X,Z,9,0.16,line,48)
	Kit.ring(g,UP*0.02,X,Z,8.35,0.12,accent,48,true)
	for side: int in [-1,1]:
		g.box(Vector3(side*(lane+9)*0.5,0,0),Vector3(lane-9,0.07,0.19),line)
	for i in r.pads.size():
		var big := r.full_pitch and i<6
		var radius := (2.66 if big else 1.38) if r.full_pitch else 1.64
		Kit.ring(g,r.pads[i]+UP*0.023,X,Z,radius,0.14,Kit.GOLD if big else INK,20)
	for point in r.springs:
		Kit.ring(g,point+UP*0.04,X,Z,3.98,0.17,Kit.lit(Kit.BLUE),30,true)
		for i in [-1,0,1]:
			for side: int in [-1,1]:
				var p := point+Vector3(0,0.04,i*1.45-0.64)
				g.beam(p,p+Vector3(side*1.8,0,1.08),0.23,Kit.lit(Kit.BLUE))
	for post in r.bumpers:
		for j in 16:
			var a := X.rotated(UP,j*TAU/16)*Match.BUMPER
			var b := X.rotated(UP,(j+1)*TAU/16)*Match.BUMPER
			g.face(post+a,post+b,post+b+UP*1.8,post+a+UP*1.8,INK if j%2 else base)
			g.face(post+a+UP*1.8,post+b+UP*1.8,post+b*0.71+UP*3.53,post+a*0.71+UP*3.53,Kit.ROSE)
			g.face(post+a*0.71+UP*3.53,post+b*0.71+UP*3.53,post+UP*4.25,post+UP*4.25,Kit.GOLD)
		Kit.ring(g,post+UP*1.77,X,Z,Match.BUMPER,0.26,Kit.lit(Kit.ICE),16)
		Kit.ring(g,post+UP*0.09,X,Z,Match.BUMPER+0.56,0.15,Kit.lit(Kit.ROSE),24,true)
	if r.mode==Match.SPRINT:
		var finish := r.marks.back() as Vector3
		for i in 16:
			for j in 3:
				g.box(Vector3(finish.x+i-7.5,0.043,finish.z+j-1),Vector3(1,0.04,1),INK if (i+j)%2 else Kit.ICE)
		for i in 96:
			var a := i*TAU/96
			var b := (i+1)*TAU/96
			for side in [0,1]:
				var vec := Vector3(15+24*side,0,30+29*side)
				g.beam(Vector3(cos(a),0,sin(a))*vec,Vector3(cos(b),0,sin(b))*vec,0.19,Kit.ICE if i%2 else Kit.ROSE)
	if r.mode==Match.FLIGHT:
		for point in r.marks:
			var spot := point.slide(UP)
			Kit.ring(g,spot+UP*0.06,X,Z,3.8,0.14,Kit.lit(Kit.BLUE),24,true)
			for k in range(1,int(point.y-5),2):
				g.box(spot+UP*k,Vector3(0.13,0.64,0.13),Kit.lit(Kit.BLUE))
	if r.mode==Match.DUNK:
		var p := Match.HOOP
		Kit.ring(g,p,X,Z,Match.RIM,0.52,Kit.lit(Kit.GOLD),42)
		Kit.ring(g,Vector3(p.x,0.04,p.z),X,Z,Match.RIM,0.16,Kit.ROSE,42,true)
		for i in 18:
			var radial := X.rotated(UP,TAU*i/18)
			g.beam(p+radial*Match.RIM,p+radial*4.8-UP*3,0.1,Kit.ICE)
		Kit.ring(g,p-UP*3,X,Z,4.8,0.11,Kit.ICE,18)
		g.box(Vector3(0,10,-d-0.2),Vector3(20,10,0.42),INK)
		g.box(Vector3(0,10,-d+0.05),Vector3(17,7,0.11),Color("935dc7"))
		g.beam(p-Z*Match.RIM,p-Z*(d+p.z),0.65,Kit.GOLD)
	if r.mode in [Match.SPRINT,Match.RELAY]:
		for i in r.marks.size():
			var a := r.gate(i-1) if i or r.mode==Match.SPRINT else r.start
			var b := r.marks[i]
			a.y = 0.02
			b.y = 0.02
			var dir := a.direction_to(b)
			for j in range(4,int(a.distance_to(b)),5):
				var p := a+dir*j
				for s in [-1,1]:
					g.beam(p,p-dir*1.35+dir.cross(UP)*s,0.1,line)
	return g.build(mat)

func _scenery(g: Geo,p: Vector3,side: int,j: int,id: int,end := false) -> void:
	var away := (Z if end else X)*side
	var along := X if end else Z
	var night := id in [3,5,7,8]
	var height := rand.randf_range(7,30)
	var shade := base.lerp(INK,rand.randf_range(0.35,0.74))
	var wall := p+away*9
	if id in [2,4,9]:
		g.box(wall-UP*2,Vector3(22,height*2,23),shade,Basis(UP,0.34*j),Vector2(0.11,0.14))
		g.box(wall+UP*height*0.65,Vector3(8,height*0.52,8),Kit.ICE if id==9 else accent.darkened(0.35),Basis(UP,0.34*j),Vector2(0.12,0.12))
	else:
		g.box(wall,Vector3(8,height*2,8),shade)
		g.box(wall+UP*height,Vector3(8.15,0.25,8.15),Kit.lit(accent))
		for k in range(5,int(height)-1,3):
			var strip := wall-away*4.05+UP*k
			g.beam(strip-along*2.9,strip+along*2.9,0.45,Kit.lit(Kit.GOLD if night and k%2 else accent,0.32))
	if id in [1,2,4]:
		var tip := p+UP*rand.randf_range(8,15)+along*1.8
		g.beam(p,tip,0.64,Color("683e47"))
		for i in 7:
			var dir := X.rotated(UP,TAU*i/7+j)
			var leaf := tip+dir*2.4+UP
			var color := Color("236353") if i%2 else Color("50ae77")
			g.beam(tip,leaf,0.66,color)
			g.beam(leaf,tip+dir*4.6-UP*1.7,0.54,color)
	elif id in [0,5,6]:
		var top := p+UP*(7+j%3*3)
		g.beam(p,top,0.8,shade)
		if j%3==0:
			g.beam(top,top+along*10,0.56,accent)
			g.beam(top+along*8,top+along*8-UP*4.5,0.17,INK)
			g.box(top+along*8-UP*4.5,Vector3(2.4,1.9,2.4),accent)
	elif id in [3,7,8] and j%4==0:
		Kit.ring(g,p+UP*12,along,UP,4.8,0.55,Kit.lit(Kit.ROSE if j%8 else accent),24)
		g.beam(p,p+UP*12,0.5,shade)
	# Terraced crowd blocks, with alternating colours and banner rails.
	for row in 3:
		var seat := p+away*row*1.45+UP*(2+row*1.3)
		g.beam(seat-along*3.5,seat+along*3.5,1.39,shade)
		for k in 6:
			var color := [Kit.ROSE,Kit.ICE,Kit.MINT,accent,Kit.GOLD][rand.randi_range(0,4)] as Color
			g.box(seat+along*(k-2.5)+UP*1.13,Vector3(0.61,rand.randf_range(0.9,1.45),0.56),color)

extends RefCounted
const Tour := preload("res://arcade/tour.gd")
const Grove := preload("res://art/grove.gd")
const Kit := preload("res://arcade/workshop.gd")
const Venue := preload("res://arcade/venue.gd")
const Geo := Kit.Geo
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const SKY := ["87c7e9","f39785","ffaf6a","7abafa","87e9e9","ef866a","94cfb0","9bb5ce","ff9d59","d58b7a","4c457b","28204d","75296f","fa707c","28204d","201442"]
const SPECIES := ["royal","palm","citrus","cypress","palm","yucca","banyan","pine","yucca","juniper","palm","royal","jacaranda","cypress","palm","royal"]
var hoops: Array[MeshInstance3D] = []
var beacon: MeshInstance3D
var pulse: MeshInstance3D
var rng := RandomNumberGenerator.new()

func build(stadium: Node3D,r: RefCounted,t: RefCounted) -> void:
	rng.seed = 4031+t.id
	stadium.cam.environment.background_color = Color(SKY[t.id])
	stadium.paint.set_shader_parameter("night",0.73 if t.group==2 else 0.19)
	stadium.cam.far = 580
	if t.park:
		stadium.piece(Venue.new().make(r,stadium.paint,[2,9,3][t.group]))
	else: _ribbon(stadium,t)
	for i in t.sectors:
		var g := Geo.new()
		var tone: Color = Kit.ROSE if t.types[i]==t.STRIKE else (Kit.BLUE if t.types[i]==t.SKY else Kit.MINT)
		var d: Vector3 = t.nodes[i].normalized() if t.park else t.facing((i+1)*t.spacing)
		var side := d.cross(UP)
		Kit.ring(g,Vector3.ZERO,side,UP,t.HOOP,0.28,Kit.lit(tone),40)
		Kit.ring(g,Vector3.ZERO,side,UP,t.HOOP+0.38,0.12,Kit.lit(Kit.ICE),30,true)
		var gate: MeshInstance3D = stadium.piece(g.build(stadium.paint))
		gate.position = t.rings[i]
		hoops.append(gate)
	var arrow := Geo.new()
	for s in [-1,1]:
		arrow.beam(X*s*1.35+UP*1.15,Vector3.ZERO,0.37,Kit.lit(Kit.GOLD))
	beacon = stadium.piece(arrow.build(stadium.paint))
	var tracer := Geo.new()
	Kit.ring(tracer,Vector3.ZERO,X,Z,2.7,0.19,Kit.lit(Kit.ROSE),36,true)
	pulse = stadium.piece(tracer.build(stadium.paint))

func present(stadium: Node3D,r: RefCounted,t: RefCounted) -> void:
	for i in hoops.size():
		if t.park: hoops[i].visible = t.park_locks[i]<=0
		else:
			var ahead := posmod(i-r.score,t.sectors)
			hoops[i].visible = ahead<mini(3,t.count-r.score) and (ahead!=0 or not t.hit)
	beacon.visible = not t.park and not r.finished
	var i: int = r.score%t.sectors
	beacon.position = t.rings[i]+UP*(5.6+0.45*sin(stadium.scene_time*4))
	beacon.rotation.y = t.yaw((i+1)*t.spacing)
	pulse.visible = r.ball().live
	pulse.position = r.ball().p.slide(UP)+UP*0.09
	pulse.rotation.y = -2.0*stadium.scene_time

func _ribbon(stadium: Node3D,t: RefCounted) -> void:
	var g := Geo.new()
	var id: int = t.id
	var site: int = Tour.SITES[id]
	var tint: Color = Tour.HUES[t.group]
	var dark := Color("262642") if t.group==2 else Color("414562")
	var sand := Color(Tour.Route.GROUND[site]) if site<10 else Color("637b71")
	if t.group==2: sand = sand.darkened(0.55)
	var poses: Array = []
	var bushes: Array = []
	var extra := "aspen" if id==7 else ("yucca" if id in [5,8] else ("flame" if id in [2,6,12] else "coconut"))
	_horizon(g,id,t.route.bounds.size.length()*0.5+50,tint,sand)
	g.box(UP*(-0.61),Vector3(1700,1.0,1700),sand)
	var steps := ceili(t.route.total/4.2)
	for i in steps:
		var s: float = t.route.total*i/steps
		var end: float = t.route.total*(i+1)/steps
		var a: Vector3 = t.at(s)
		var b: Vector3 = t.at(end)
		var x: Vector3 = t.facing(s).cross(UP)
		var y: Vector3 = t.facing(end).cross(UP)
		var w: float = t.TRACK
		g.face(a+x*w,b+y*w,b-y*w,a-x*w,dark)
		if i%2==0: g.beam(a+UP*0.024,b+UP*0.024,0.10,Kit.ICE.darkened(0.27))
		for sign_side: int in [-1,1]:
			var p := a+x*w*sign_side
			var q := b+y*w*sign_side
			var line := Kit.lit(tint if i%2 else Kit.ICE,0.44)
			# Stripes and chevrons warn of corners even in ball cam.
			var bend: float = t.facing(s).signed_angle_to(t.facing(s+12),UP)
			if absf(bend)>0.21 and signf(bend)==sign_side:
				line = Kit.lit(Kit.GOLD)
				if i%2==0:
					var v := p+x*sign_side*1.2+UP*2.35
					g.box(v,Vector3(0.35,2.4,2.9),Kit.INK,Basis(UP,t.yaw(s)))
					var tip := v-x*sign_side*0.25+a.direction_to(b)*0.66
					for j: int in [-1,1]:
						g.beam(tip,tip+a.direction_to(b)*(-1.3)+UP*j*0.74,0.28,line)
			g.beam(p+UP*0.45,q+UP*0.45,0.98,Kit.INK)
			g.beam(p+UP*0.98,q+UP*0.98,0.18,line)
			g.beam(p-x*sign_side*1.0,q-y*sign_side*1.0,0.32,line)
			if i%6==0:
				var lamp := p+x*sign_side*2
				g.beam(lamp,lamp+UP*6.8,0.17,Kit.INK)
				g.beam(lamp+UP*6.8,lamp+UP*6.8-x*sign_side*1.9,0.29,Kit.lit(Kit.ICE))
			if (i+sign_side)%4==0:
				var bush := p+x*sign_side*rng.randf_range(3.0,6.0)
				if _clear(t,bush,2):
					var size := rng.randf_range(2.4,8.0)
					bushes.append(Transform3D(Basis(UP,rng.randf()*TAU).scaled(Vector3.ONE*size),bush-UP*0.1))
			if i%3: continue
			var tree := p+x*sign_side*rng.randf_range(5.5,12.0)
			if _clear(t,tree,4):
				var scale := rng.randf_range(6.1,14.6)
				poses.append(Transform3D(Basis(UP,rng.randf()*TAU).scaled(Vector3.ONE*scale),tree-UP*0.1))
			if i%6: continue
			var prop := p+x*sign_side*rng.randf_range(19,41)
			if not _clear(t,prop,13): continue
			var basis := Basis(UP,t.yaw(s))
			_landmark(g,prop,basis,id,i/6,sign_side,tint,sand)
	var trees := Grove.place(SPECIES[id]+":"+str(id%3),stadium,stadium.paint)
	Grove.fill(trees,poses)
	Grove.fill(Grove.place(extra+":2",stadium,stadium.paint),bushes)
	for i in t.sectors:
		var s: float = t.spacing*(i+1)
		var d: Vector3 = t.facing(s)
		var side := d.cross(UP)
		var p: Vector3 = t.nodes[i]
		var is_ball: bool = t.types[i]==t.STRIKE
		var code: Color = Kit.ROSE if is_ball else (Kit.BLUE if t.types[i]==t.SKY else Kit.MINT)
		# Lead-in arrows begin before the ball or take-off pad. A pair of
		# tall pennants frames the gate while leaving the flight path clear.
		for j in 3:
			var u := s-(50 if is_ball else 31)+j*3.3
			var lead: Vector3 = t.at(u,0,0.06)
			var dir: Vector3 = t.facing(u)
			for k: int in [-1,1]: g.beam(lead,lead+dir.cross(UP)*1.75*k-dir,0.18,Kit.lit(code))
		if is_ball:
			var spot: Vector3 = t.at(s-minf(t.spacing*0.60,38),0,0.048)
			Kit.ring(g,spot,X,Z,3.8,0.15,Kit.lit(code),32,true)
		for k: int in [-1,1]:
			var foot := p+side*k*9.7
			g.beam(foot,foot+UP*12,0.48,Kit.INK)
			g.box(foot+UP*10+side*k*1.42,Vector3(2.65,4.0,0.42),Kit.lit(code),Basis(UP,t.yaw(s)))
			for row in 2:
				g.box(foot+UP*(8.4+row*0.58)+side*k*1.42,Vector3(2.68,0.22,0.5),Kit.INK,Basis(UP,t.yaw(s)))
			g.beam(foot+UP*1.4,foot+UP*5.7,0.51,Kit.lit(Kit.ROSE if t.types[i]==t.STRIKE else tint))
			g.beam(foot+UP*6,foot+UP*7-side*k,0.46,Kit.lit(Kit.ICE))
		if i==t.sectors-1:
			for j in 18:
				for row in 2:
					g.box(p+side*(j-8.5)+d*(row-0.5),Vector3(1,0.046,1),Kit.ICE if (row+j)%2 else Kit.INK,Basis(UP,t.yaw(s)))
		if t.types[i]==t.SKY:
			var spring: Vector3 = t.at(s-14,0,0.065)
			var forward: Vector3 = t.facing(s-14)
			Kit.ring(g,spring,X,Z,3.8,0.22,Kit.lit(Kit.BLUE),32,true)
			for k: int in [-1,1]:
				for j in 3:
					var v := spring+forward*(2-j*1.5)
					g.beam(v,v-forward+forward.cross(UP)*1.8*k,0.24,Kit.lit(Kit.BLUE))
	stadium.piece(g.build(stadium.paint))

func _clear(t: RefCounted,p: Vector3,r: float) -> bool:
	return t.route.clear_of_road(Vector2(p.x,p.z)+t.route.bounds.get_center(),r+t.TRACK-t.route.width)

func _landmark(g: Geo,p: Vector3,b: Basis,id: int,j: int,s: int,tint: Color,sand: Color) -> void:
	var h := rng.randf_range(8,26)
	var ink := Color("252a4c")
	if id in [5,7,8] and j%3:
		# Eroded red buttes, snow caps, or concentrator towers.
		var rock := sand.darkened(0.19)
		g.box(p,Vector3(20,h*2,17),rock,b,Vector2(0.41,0.58))
		var ledge := p+b.z*6-b.x*s*3
		g.box(ledge,Vector3(10,h,11),rock.lightened(0.12),b.rotated(UP,0.63),Vector2(0.52,0.77))
		g.box(p+UP*h,Vector3(9,2,10),Kit.ICE if id==7 else sand,b)
	elif id in [10,3] and j%3==0:
		for k: int in [-1,1]:
			var leg := p+b.z*k*5
			g.beam(leg,leg+UP*17,1.4,tint)
		g.box(p+UP*17,Vector3(2,2,23),ink,b)
		g.beam(p+UP*16+b.z*8,p+UP*9+b.z*8,0.2,Kit.ICE)
		g.box(p+UP*8+b.z*8,Vector3(5,2,3),tint,b)
	elif id==12 and j%4==0:
		g.beam(p,p+UP*16,1.4,ink)
		Kit.ring(g,p+UP*16,b.z,UP,11,0.62,Kit.lit(tint),40)
		for k in 10:
			var v := p+UP*16+(b.z*cos(k*TAU/10)+UP*sin(k*TAU/10))*11
			g.beam(p+UP*16,v,0.18,Kit.ICE)
			g.box(v,Vector3(2,1.6,2),Kit.lit(Kit.GOLD),b)
	else:
		var town := id in [1,6,11,13,10,15]
		h *= 1.65 if town else 0.38
		var wall := ink.lerp(sand.lightened(0.48),rng.randf_range(0.26,0.76))
		g.box(p,Vector3(12,h*2,16),wall,b)
		g.box(p+UP*h,Vector3(12.6,0.63,16.6),Kit.lit(tint),b)
		var door := p-b.x*6.08*s
		g.box(door+UP*1.4,Vector3(0.23,2.96,9),ink,b)
		g.box(door+UP*2.94,Vector3(2.1,0.38,10.2),tint,b)
		for k in 4:
			g.box(door-b.x*0.17*s+b.z*(2.1*k-3.15)+UP*1.6,Vector3(0.1,1.67,1.8),Kit.lit(Kit.ICE if (j+k)%3 else tint,0.38),b)
		for level in range(5,int(h),4):
			var window := p-b.x*6.03*s+UP*level
			for k in 4:
				var pane := window+b.z*(k*3.4-5.1)
				g.box(pane,Vector3(0.17,1.7,2.45),ink if (j+k+level)%4 else Kit.lit(Kit.GOLD,0.63),b)
		if town and j%2:
			g.box(p+UP*(h+1),Vector3(7,2.1,6),ink,b)
			g.beam(p+UP*h,p+UP*(h+5),0.23,Kit.ICE)
		if not town: g.box(p+UP*(h+1.5),Vector3(12,3,16),sand,b,Vector2(0.15,1))

func _horizon(g: Geo,id: int,distance: float,tint: Color,sand: Color) -> void:
	var alpine := id in [5,7,8]
	var city := id in [1,10,11,12,13,15]
	var shade := sand.lerp(Color(SKY[id]),0.45).darkened(0.21)
	for i in 48:
		var rot := Basis(UP,TAU*i/48)
		var pos := rot.z*(distance+24+11.0*(i%3))
		var h := 19+absf(sin(i*3.94+id))*43
		if alpine:
			var peak := pos-rot.x*6+UP*h*1.28
			g.box(pos,Vector3(81,h*2.7,76),shade,rot,Vector2(0.07,0.24))
			g.box(peak,Vector3(17,h*0.35,24),Kit.ICE if id==7 else tint.darkened(0.22),rot,Vector2(0.3,0.5))
		elif city or i%4==0:
			g.box(pos,Vector3(31,h*2,28),shade,rot)
			g.box(pos+UP*h,Vector3(32,1,29),Kit.lit(tint),rot)
		else:
			g.box(pos+UP*(h+25),Vector3(59,3.1,25),Color(SKY[id]).lightened(0.49),rot,Vector2(0.65,0.85))

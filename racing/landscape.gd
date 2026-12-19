extends RefCounted
# Build only the selected race. The road, guardrails, tunnels and cars all
# sample the same longitudinal stations, including the last-to-first join.
const Route := preload("res://racing/courses.gd")
const Book := Route.Book
const Geo := preload("res://art/geometry.gd")
const Letters := preload("res://art/letters.gd")
const Regions := preload("res://racing/regions.gd")
var details := preload("res://racing/landmarks.gd").new()
const Grove := preload("res://art/grove.gd")
const CELL := 12
const WHITE := Color("fff3db")
const STEEL := Color("343448")
const LIGHT := Color("fff4bd28")
const PLANTS := [
	["royal","coconut"],["citrus","cypress"],["yucca","juniper"],["leaf","aspen"],["cypress","jacaranda"],
	["pine","fir"],["flame","royal"],["banyan","palm"],["coconut","palm"],["juniper","yucca"],
	["aspen","cypress"],["yucca","juniper"],["fir","pine"],["yucca","palm"],["royal","jacaranda"],
	["pine","aspen"],["banyan","cypress"],["flame","leaf"],["juniper","yucca"],["aspen","fir"],
	["royal","cypress"],["yucca","juniper"],["pine","fir"],["jacaranda","royal"],["banyan","cypress"],
	["aspen","pine"],["juniper","yucca"],["coconut","leaf"],["fir","aspen"],["palm","citrus"]]
var course: Route
var site: Node
var mat: Material
var rng: RandomNumberGenerator
var ground: Color
var accent: Color
var geo := Geo.new()
var ceiling := Geo.new()
var origin: Vector2
var size: Vector2i
var terrain := PackedVector3Array()
var near := PackedFloat32Array()
var occupied := {}
var canopy := {}
var models := {}
var braking_boards := {}
var crests := {}
var silhouettes := {}

func _mesh(batch: Geo,parent: Node) -> void:
	if batch.points.is_empty(): return
	var piece := MeshInstance3D.new()
	piece.mesh = batch.build(mat)
	parent.add_child(piece)

func _noise() -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = 503+course.index+37*course.scenery_seed
	noise.frequency = 0.0075
	noise.fractal_octaves = 3
	return noise

func heightfield() -> void:
	# Propagate heights out from the nearest strip of track. A single shared
	# lattice spans the infield, valleys and horizon even around switchbacks.
	var area := course.bounds.grow(285)
	origin = area.position.floor()
	size = Vector2i((area.size/CELL).ceil())+Vector2i.ONE
	var count := size.x*size.y
	terrain.resize(count)
	near.resize(count)
	near.fill(INF)
	var height := PackedFloat32Array()
	height.resize(count)
	for j in range(0,course.points.size(),5):
		var p := course.points[j]-origin
		var grid := Vector2i((p/CELL).round())
		for z in range(grid.y-11,grid.y+12):
			var dy := z*CELL-p.y
			for x in range(grid.x-11,grid.x+12):
				var i := x+z*size.x
				var dx := x*CELL-p.x
				var dist := dx*dx+dy*dy
				if dist<near[i]:
					near[i] = dist
					height[i] = course.levels[j]
	var mountain := course.index in Book.MOUNTAIN or (course.custom and course.height_mode>=2)
	var ridge := 112.0 if mountain else (38.0 if course.index in [1,9,13,16] else 11.0)
	var noise := _noise()
	for z in size.y:
		for x in size.x:
			var i := x+size.x*z
			var p := origin+Vector2(x,z)*CELL
			var gap := sqrt(near[i])
			var ramp := smoothstep(course.width+14,128,gap)
			var y := lerpf(height[i],(course.low+course.high)*0.5,smoothstep(78,124,gap))
			var peak := noise.get_noise_2dv(p)
			var relief := (0.32+peak)*ridge*ramp
			var drop := 6.0 if course.index==17 else 3.5
			if gap<course.width+14: relief = 0
			terrain[i] = Vector3(p.x,y-drop+relief,p.y)

func _terrain() -> void:
	heightfield()
	var noise := _noise()
	var mountain := course.index in Book.MOUNTAIN or (course.custom and course.height_mode>=2)
	var rock := Color("857e88") if course.index in [5,12,15,19,22,25,28,29] else ground.darkened(0.23)
	# Chunk the mesh on the shared lattice so cockpit views can cull
	# whole hillsides without gaps or duplicated borders.
	const tile := 28
	for z0 in range(0,size.y-1,tile):
		for x0 in range(0,size.x-1,tile):
			for z in range(z0,mini(z0+tile,size.y-1)):
				for x in range(x0,mini(x0+tile,size.x-1)):
					var i := x+size.x*z
					var a := terrain[i]
					var b := terrain[i+size.x]
					var c := terrain[i+size.x+1]
					var d := terrain[i+1]
					var slope := maxf(absf(c.y-a.y),absf(b.y-d.y))
					var tint := noise.get_noise_2d(a.x*1.67,a.z*1.67)
					var color := ground.lerp(rock,smoothstep(4,17,slope)).darkened(rng.randf()*0.04+maxf(0,tint)*0.28)
					color = color.lightened(maxf(0,-tint)*0.21)
					if mountain and a.y>course.high+22: color = color.lerp(WHITE,0.65)
					geo.face(a,b,c,d,color)
			_mesh(geo,site)
			geo = Geo.new()

func _floor(p: Vector2) -> float:
	var grid := (p-origin)/CELL
	var k := floori(grid.x)+floori(grid.y)*size.x
	var uv := grid-grid.floor()
	var a := terrain[k].y
	var c := terrain[k+size.x+1].y
	if uv.y>uv.x: return a*(1-uv.y)+terrain[k+size.x].y*(uv.y-uv.x)+c*uv.x
	return a*(1-uv.x)+terrain[k+1].y*(uv.x-uv.y)+c*uv.y

func _reserve(p: Vector2,r: float) -> bool:
	var sample := Vector2i(((p-origin)/CELL).round())
	var i := sample.x+sample.y*size.x
	# Include the maximum cell-centre and 10 m sampling errors.
	if near[i]<pow(course.width+13+r+9.9,2): return false
	var cell := Vector2i((p/22).floor())
	for z in range(cell.y-1,cell.y+2):
		for x in range(cell.x-1,cell.x+2):
			for lot: Vector3 in occupied.get(Vector2i(x,z),[]):
				if p.distance_squared_to(Vector2(lot.x,lot.z))<pow(lot.y+r,2): return false
	var value := Vector3(p.x,r,p.y)
	if not occupied.has(cell): occupied[cell] = []
	occupied[cell].append(value)
	site.lots.append(value)
	return true

func _trees() -> void:
	for key: String in canopy:
		var node := MultiMeshInstance3D.new()
		node.multimesh = MultiMesh.new()
		node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		if not models.has(key): models[key] = Grove.model(key,mat)
		node.multimesh.mesh = models[key]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		site.add_child(node)
		Grove.fill(node,canopy[key])
	canopy.clear()

func _scenery(s: float,i: int) -> void:
	var p := course.at(s)
	var d := course.dir(s)
	var id := course.index
	var angle := d.angle()
	var regions := course.districts
	var dry := id in Book.DESERT
	site.geo = geo
	for side: int in [-1,1]:
		var n := course.side(s)*side
		var section := regions.section(fposmod(s+side*87,course.total))
		var zone := regions.regions[section]
		var close := zone in Regions.TOWN or zone in Regions.INDUSTRY
		var woods := zone in Regions.WOOD
		var cadence := 2 if close else (7 if woods else 4)
		var lot := p+n*rng.randf_range(42,59 if close else 72)
		if (i+int(side>0))%cadence==0 and zone!=31 and _reserve(lot,10.5):
			var foundation := _floor(lot)
			site.base_y = foundation
			# Retaining wall on the downhill side, with the slab resting
			# on the highest corner of the local terrain triangle.
			for dx: int in [-6,6]:
				for dy: int in [-4,4]:
					site.base_y = maxf(site.base_y,_floor(lot+d*dx+n*dy))
			site._block(lot,-5,14,10,10.3,ground.darkened(0.27),angle)
			var feature := zone
			if rng.randf()<0.44:
				feature = Regions.NEIGHBORS[zone][rng.randi()%3]
			# One skyline anchor per district. Fill surrounding lots with
			# supporting structures instead of cloning an entire fairground.
			if feature in [3,7,14,25,29]:
				var key := Vector2i(section,feature)
				if silhouettes.has(key): feature = Regions.NEIGHBORS[feature][rng.randi()%3]
				else: silhouettes[key] = true
			if feature<10:
				site.style = feature
				site._landmark(lot,angle)
			elif feature>=20 and feature<30 and (feature!=24 or i%3!=0):
				_feature(lot,d,n,feature)
			else:
				details.place(geo,site.xyz(lot,site.base_y),d,n,accent,rng)
				details.landmark(feature)
		var density := 8 if woods else (3 if close or zone in Regions.FIELD else 5)
		for j in density:
			var at := p+n*rng.randf_range(34,126 if woods else 99)+d*rng.randf_range(-10,10)
			if not _reserve(at,3.8): continue
			var point := Vector3(at.x,_floor(at)-0.25,at.y)
			if (dry and j%2==0) or (id in [5,12,15,22,25,28] and j==4):
				var size_m := rng.randf_range(1.7,5.6)
				geo.box(point,Vector3(size_m,1.35*size_m,size_m*1.1),ground.darkened(rng.randf_range(0.14,0.37)),Basis(Vector3.UP,s),Vector2(0.51,0.76))
				continue
			var species: String = PLANTS[id][j%2]
			if woods and not dry and zone!=31: species = "fir" if j%2 else "pine"
			elif zone in [1,12,16] and not dry: species = "citrus" if j%2 else "cypress"
			elif zone in [11,29,8] and not dry: species = "coconut" if j%2 else "royal"
			var kind := species+":"+str(i%2)
			if not canopy.has(kind): canopy[kind] = []
			var scale := rng.randf_range(4.5,16.0 if woods else 10.1) if not dry else rng.randf_range(2.4,6.1)
			canopy[kind].append(Transform3D(Basis(Vector3.UP,s+j).scaled(Vector3.ONE*scale),point))
	site.base_y = 0

func _section(i: int) -> PackedVector3Array:
	var j := i%course.points.size()
	var p := course.points[j]
	var right := course.side(j*course.step)
	var w := course.width
	var section := PackedVector3Array()
	section.resize(14)
	for k: int in [0,6]:
		var sign_id := -1 if k==0 else 1
		var n := right*sign_id
		var rail := w+course.conditions.apron[j][k/6]
		var distances := [1.73,w-1.6,w-0.88,rail,rail+0.38,w+12.0,w]
		for index in distances.size():
			var distance: float = distances[index]
			var q := p+n*distance
			var y := course.contact_y(j,0,distance*sign_id)
			if index==5: y = _floor(q)+0.05
			section[12+k/6 if index==6 else k+index] = Vector3(q.x,y,q.y)
	return section

# Deposits use the same station endpoints and widths as the tyre samples.
func _deposit(i: int,j: int,surface: int) -> void:
	var a := course.conditions.patches[i]
	var b := course.conditions.patches[j]
	if minf(a.y,b.y)<=0: return
	var shade := Color(Route.Conditions.TINT[surface])
	var v := PackedVector3Array()
	for k: int in [i,j]:
		var q := course.conditions.patches[k]
		var side := course.side(k*course.step)
		for edge: float in [-1,0.64,1]:
			var x := q.x+q.y*edge
			var p := course.points[k]+side*x
			v.append(Vector3(p.x,course.contact_y(k,0,x)+0.02,p.y))
	geo.face(v[0],v[1],v[4],v[3],shade)
	geo.face(v[1],v[2],v[5],v[4],shade.lightened(0.17 if surface in [Book.SNOW,Book.WET] else 0.06))

func _strip(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color,flip: bool) -> void:
	if flip: geo.face(b,a,d,c,col)
	else: geo.face(a,b,c,d,col)

func _ribbon(i: int,a: PackedVector3Array,b: PackedVector3Array) -> void:
	var surface := course.surfaces[i]
	var dirt := Book.loose(surface) or surface==Book.SNOW
	var color := Color(Book.ROAD[surface])
	var covered := course.tunnels[i]!=0
	if covered: color = color.darkened(0.24)
	elif surface==Book.WET: color.a = 0.9686
	geo.face(a[0],a[6],b[6],b[0],color)
	var next := (i+1)%course.points.size()
	if course.conditions.patches[i].y>0: _deposit(i,next,surface)
	for k: int in [0,6]:
		var flip := k==0
		var verge := ground.lerp(color,0.18)
		var kerb := color.darkened(0.15) if dirt else (accent if i%4<2 else WHITE)
		_strip(a[k],a[k+1],b[k+1],b[k],color,flip)
		_strip(a[k+1],a[k+2],b[k+2],b[k+1],kerb,flip)
		var edge := 12+k/6
		_strip(a[k+2],a[edge],b[edge],b[k+2],kerb.darkened(0.12),flip)
		if course.conditions.apron[i][k/6]>0 or course.conditions.apron[next][k/6]>0:
			var trap := Color(Book.ROAD[course.conditions.trap])
			if course.conditions.trap==Book.TARMAC: trap = trap.lightened(0.22)
			var stripe := trap.darkened(0.08 if i%5==1 else 0.025)
			_strip(a[edge],a[k+3],b[k+3],b[edge],stripe,flip)
		_strip(a[k+3],a[k+5],b[k+5],b[k+3],verge,flip)
		_strip(a[k+5],a[k+5]-Vector3.UP*5,b[k+5]-Vector3.UP*5,b[k+5],verge,flip)
		var u := a[k+3]
		var v := b[k+3]
		var up := Vector3.UP*(0.62 if dirt else 0.92)
		var rail := Color("956447") if dirt else (STEEL if i%10<7 else accent)
		if course.conditions.ramp_zone[i]:
			rail = Color("ffc443") if i%4<2 else STEEL
		_strip(u,u+up,v+up,v,rail,flip)
		_strip(u+up,a[k+4]+up,b[k+4]+up,v+up,WHITE if i%6<3 else accent,flip)
		if dirt:
			var stripe := color.darkened(0.09+0.025*sin(i*0.4))
			var band := Vector3.UP*0.012
			_strip(a[k]+band,a[k].lerp(a[k+1],0.19)+band,b[k].lerp(b[k+1],0.19)+band,b[k]+band,stripe,flip)
		elif i%7<3:
			var band := Vector3.UP*0.014
			_strip(a[k+1]+band,a[k+1].lerp(a[k],0.05)+band,b[k+1].lerp(b[k],0.05)+band,b[k+1]+band,WHITE,not flip)
		if covered: _bore(i,a[k+4],b[k+4],a[10-k],b[10-k],flip)
	if covered:
		ceiling.face(a[4]+Vector3.UP*10,b[4]+Vector3.UP*10,b[10]+Vector3.UP*10,a[10]+Vector3.UP*10,STEEL)
		ceiling.face(a[4]+Vector3.UP*11,a[10]+Vector3.UP*11,b[10]+Vector3.UP*11,b[4]+Vector3.UP*11,ground)

func _bore(i: int,u: Vector3,v: Vector3,opposite: Vector3,end: Vector3,flip: bool) -> void:
	var up := Vector3.UP
	var tint := Color("63657c") if i%6 else STEEL
	_strip(u,u+up*11,v+up*11,v,tint,flip)
	_strip(u+up*11,u-up*6,v-up*6,v,ground.darkened(0.21),flip)
	var a := u.lerp(opposite,0.14)+up*10
	var b := v.lerp(end,0.14)+up*10
	if flip: ceiling.face(a,u+up*6.2,v+up*6.2,b,tint)
	else: ceiling.face(u+up*6.2,a,b,v+up*6.2,tint)
	if i%4==0:
		var inset := u.direction_to(opposite)*0.12
		geo.beam(u+up*5+inset,v+up*5+inset,0.21,LIGHT)
	# Layer the stone above the cutaway roof, leaving the inside clear.
	if i%5==0:
		var centre := u.lerp(opposite,0.34)
		var height := 4.5+3*sin(i*0.09)+rng.randf_range(0.0,2.4)
		var axis := v-u
		var rock := Color("777888") if course.index in [5,12,15,19,22,25,28,29] else ground.darkened(0.32)
		var base := Vector3(centre.x,centre.y+10.53,centre.z)
		var span := course.width*1.72
		var rot := Basis(Vector3.UP,-Vector2(axis.x,axis.z).angle())
		ceiling.box(base+up*height*0.5,Vector3(12.6,height,span),rock,rot,Vector2(0.81,0.74))
		ceiling.box(base+up*height,Vector3(10.3,1.04,span*0.75),ground,rot,Vector2.ONE*0.78)
	if not course.tunnels[i-1] or not course.tunnels[(i+1)%course.points.size()]:
		var post := u if not course.tunnels[i-1] else v
		var across := opposite if not course.tunnels[i-1] else end
		geo.beam(post,post+up*11,0.96,STEEL)
		geo.beam(post+up*3,post+up*7,1.02,accent)
		ceiling.beam(post+up*10,post.lerp(across,0.5)+up*10,1.78,STEEL)

# Measure to turn-in, not the apex. No conflicting markers on short straights.
func _zones() -> void:
	var count := course.points.size()
	var straight := 0.0
	for peak in course.conditions.jumps: crests[peak-20] = true
	for i in range(-mini(count,100),count):
		var s := i*course.step
		var bend := course.dir(s-4).angle_to(course.dir(s+4))
		if absf(bend)<0.028:
			straight += course.step
			continue
		if i>=0:
			for distance: int in [50,100,150]:
				if straight<distance+17: break
				var station := posmod(i-roundi(distance/course.step),count)
				if course.tunnels[station] or minf(station,count-station)*course.step<52: continue
				braking_boards[station] = Vector2i(distance,-int(signf(bend)))
		straight = 0

func _board(i: int,info: Vector2i) -> void:
	var s := i*course.step
	var d := course.dir(s)
	var x := (course.rail(s,info.y)+1.62)*info.y
	var base := course.sample(s,x,0)
	var n := Vector3(-d.y,0,d.x)
	var up := Vector3.UP
	var front := Vector3(-d.x,0,-d.y)
	var sign_position := base+up*2.15
	geo.beam(base-up*2,sign_position,0.135,STEEL)
	geo.box(sign_position,Vector3(0.13,1.55,3.04),WHITE,Basis(up,-d.angle()))
	var number := str(info.x)
	for j in number.length():
		for col in 5:
			var bits := Letters.column(number[j],col)
			var start := -1
			for k in 8:
				if bits&(1<<k):
					if start<0: start = k
				elif start>=0:
					var offset := (j*6+col-number.length()*3+0.5)*0.15
					var foot := sign_position+front*0.085+n*offset+up*(3.5-k)*0.15
					var top := foot+up*(k-start)*0.15
					geo.face(foot,foot+n*0.15,top+n*0.15,top,STEEL)
					start = -1

# Alternating high-visibility socks read the exact wind at the mast.
# A low wind leaves the tail drooping and a strong crosswind extends it.
func _windsock(i: int) -> void:
	var breeze := course.conditions.wind[i]
	if breeze.length()<4.4: return
	var s := course.step*i
	var side := 1 if i%184 else -1
	var d := breeze.normalized()
	var mast := course.sample(s,(course.rail(s,side)+1.4)*side,-1.7)
	var tip := mast+Vector3.UP*7.6
	geo.beam(mast,tip,0.12,STEEL)
	var level := smoothstep(2,11,breeze.length())
	var axis := Vector3(d.x,-1.04+level*0.98,d.y).normalized()
	var seam := Vector3(d.y,0,-d.x)
	var rot := Basis(seam,axis.cross(seam),axis)
	for q in 6:
		var col := Color("fb673e") if q%2==0 else WHITE
		var size_m := 0.63-0.059*q
		geo.box(tip+axis*(q+0.5)*0.45,Vector3(size_m,size_m,0.46),col,rot)

func _rise_warning(i: int) -> void:
	var s := course.step*i
	var d := course.dir(s)
	var f := Vector3(d.x,0,d.y)
	var n := Vector3(-d.y,0,d.x)
	for side: int in [-1,1]:
		var base := course.sample(s,(course.rail(s,side)+1.23)*side,0)
		var centre := base+Vector3.UP*2.15
		geo.beam(base-Vector3.UP*1.55,centre,0.14,STEEL)
		geo.box(centre,Vector3(0.18,1.52,1.66),Color("ffb735"),Basis(Vector3.UP,-d.angle()))
		var peak := centre-f*0.12+Vector3.UP*0.31
		geo.beam(peak,peak-n*0.63-Vector3.UP*0.62,0.17,STEEL)
		geo.beam(peak,peak+n*0.63-Vector3.UP*0.62,0.17,STEEL)

func _furniture(i: int) -> void:
	var s := course.step*i
	var p := course.points[i]
	var d := course.dir(s)
	var angle := d.angle()
	var bend := course.dir(s-12).angle_to(course.dir(s+12))
	var covered := course.tunnels[i]!=0
	site.geo = geo
	for side: int in [-1,1]:
		var n := course.side(s)*side
		var w := course.rail(s,side)
		var point := p+n*(w+0.48)
		site.base_y = course.elevation(s,w*side)
		if i%24==(0 if side==1 else 12):
			var head := point-n*1.35
			if not covered:
				site._block(point,3.35,0.15,6.7,0.15,STEEL)
				geo.beam(site.xyz(point,site.base_y+6.6),site.xyz(head,site.base_y+6.6),0.17,STEEL)
			site._block(head,6.5,1.29,0.19,0.56,LIGHT,angle)
			var cell := Vector2i((head/float(preload("res://world/daylight.gd").LIGHT_CELL)).floor())
			if not site.lamps.has(cell): site.lamps[cell] = []
			site.lamps[cell].append(site.xyz(head,site.base_y+5.8))
		elif absf(bend)>0.21 and bend*side<0:
			site._block(point+n*0.52,1.67,0.13,1.52,1.77,STEEL,angle)
			var mid := Vector3(point.x,site.base_y+1.67,point.y)+Vector3(n.x,0,n.y)*0.52-Vector3(d.x,0,d.y)*0.14
			for y: float in [-0.5,0.5]:
				geo.beam(mid+Vector3(n.x*0.35,y,n.y*0.35),mid-Vector3(n.x,0,n.y)*0.35,0.19,LIGHT)
		elif not covered and i%20==4:
			site._block(point,1.85,0.09,3.7,0.09,STEEL)
			site._block(point+d*0.56,3.08,1.19,1.21,0.08,accent,angle)
			site._block(point+d*0.56,2.85,1.21,0.17,0.1,WHITE,angle)
		if covered: continue
		# Build the pit wall, grid paint, garage bays and staggered stands
		# on the level start straight. Retaining footings meet the embankment.
		var start := wrapf(s,-course.total/2,course.total/2)
		if absf(start)<46 and absf(angle)<0.02 and i%8==0:
			var pad := p+n*(w+5.5)
			site._block(pad,-3.93,13,8,7.4,STEEL,angle)
			if side==1: site._stand(pad,d,n)
			else:
				site._block(pad,2.25,12.9,4.5,7.3,WHITE,angle)
				site._block(pad,4.63,13.2,0.38,7.9,accent,angle)
				site._block(pad,3.4,13.01,1.18,7.45,site.GLASS,angle)
				for bay in 3:
					var centre := pad+d*(bay-1)*4.12-n*3.71
					site._block(centre,1.25,3.64,2.52,0.23,STEEL,angle)
					site._block(centre,2.54,3.74,0.23,0.25,accent,angle)
		elif absf(start)>72 and w<course.width+3 and not course.conditions.ramp_zone[i]:
			var zone := course.districts.at(s)
			var period := 3 if zone in Regions.WOOD or zone in Regions.CLIFF else 5
			# Offset the two verges. Long cuttings alternate with open views.
			var hash_id := i/4+side+zone
			if posmod(hash_id,period)==0 and rng.randf()<0.83:
				var q := p+n*(w+5.73)
				details.place(geo,site.xyz(q,site.base_y-0.64),d,n,accent,rng)
				details.verge(zone,course.index in Book.DESERT,hash_id)
			elif posmod(hash_id,7)==0:
				var q := p+n*(w+4.4)
				for j in 3:
					var pos := q+d*(j-1)*1.44+n*rng.randf()
					var col := ground.darkened(0.28) if course.index in Book.DESERT else Color("4a7547")
					site._block(pos,-1.6,1.92,rng.randf_range(3.1,5.3),2,col,angle+j,0.63)
	site.base_y = 0

func build(parent: Node,material: Material) -> void:
	site = parent
	course = site.route
	rng = site.rng
	mat = material
	ground = Color(Route.GROUND[course.index])
	accent = site.accent
	_terrain()
	site.geo = geo
	site._start()
	for row in 4:
		for side: int in [-1,1]:
			var p := Vector2(-4.0-7.2*row,side*2.2)
			site._block(p+Vector2(2.6,0),0.048,0.13,0.014,2.65,WHITE)
			for k: int in [-1,1]: site._block(p+Vector2(2.04,k*1.25),0.048,1.12,0.014,0.15,WHITE)
	_zones()
	var prev := _section(0)
	for i in course.points.size():
		var next := _section(i+1)
		_ribbon(i,prev,next)
		prev = next
		if braking_boards.has(i): _board(i,braking_boards[i])
		if course.conditions.ramps.has(i): _launch(i,course.conditions.ramps[i])
		if crests.has(i): _rise_warning(i)
		elif i%92==0 and not braking_boards.has(i): _windsock(i)
		if i%4==0: _furniture(i)
		if i%10==0: _scenery(i*course.step,i/10)
		if i%120==119 or i==course.points.size()-1:
			_mesh(geo,site)
			geo = Geo.new()
			_trees()
	_mesh(ceiling,site.roofs)
	site.geo = null

# Trackside silhouettes, batched into their road sector. n points away
# from the racing surface on either side. Stay inside the reserved lot.
func _feature(p: Vector2,d: Vector2,n: Vector2,zone: int) -> void:
	var a := d.angle()
	var glass: Color = site.GLASS
	var timber := Color("915e48")
	var ochre := Color("ed9942")
	var base := Vector3(p.x,site.base_y,p.y)
	var axis := Vector3(d.x,0,d.y)
	var out := Vector3(n.x,0,n.y)
	match zone:
		20: # Covered hospitality deck, cantilever sun shades.
			for i in 3:
				var y := 1.65+i*3.3
				site._block(p,y,11.4,3.3,6.8,WHITE,a)
				site._block(p-n*3.42,y+0.29,11.5,2.1,0.22,glass,a)
				site._block(p-n*0.9,y+1.6,12.4,0.26,9.3,accent,a)
				for k in 6:
					site._block(p+d*(k-2.5)*1.95-n*4.68,y,0.19,3.3,0.19,WHITE,a)
		21: # Desert pumpjack with walking beam and counterweight.
			for k: int in [-1,1]:
				for side: int in [-1,1]:
					geo.beam(base+axis*2*k+out*side*1.35,base+Vector3.UP*5.7+out*side,0.28,STEEL)
			var tip := base+axis*5.2+Vector3.UP*6.8
			var pivot := base-axis*4+Vector3.UP*5.2
			geo.beam(tip,pivot,0.57,ochre)
			geo.beam(tip-Vector3.UP*1.4,base+axis*5.2,0.12,STEEL)
			geo.beam(pivot,base-axis*3.6+Vector3.UP*1.8,0.36,STEEL)
			site._block(p+d*5.2,6.49,1.3,2.6,1.2,ochre,a,0.53)
			site._block(p-d*4,1.3,3.4,2.6,3,accent,a)
		22: # Mountain rescue post with striped snow poles.
			site._block(p,2,9,4,6,Color("c94246"),a)
			site._block(p,4.84,10.6,2.02,7.4,WHITE,a,0.32)
			site._block(p-n*3.06,2.2,0.57,2.1,0.2,WHITE,a)
			site._block(p-n*3.06,2.2,2.1,0.57,0.21,WHITE,a)
			for k: int in [-1,1]:
				site._block(p+d*3*k,2.24,2.4,1.51,6.15,glass,a)
				for stripe in 6:
					site._block(p+d*5.45*k-n*3.7,0.4+stripe*0.8,0.18,0.8,0.18,WHITE if stripe%2 else accent,a)
		23: # Neon theatre, tiered parapet and marquee.
			var floors := rng.randi_range(2,5)
			site._block(p,2*floors,11,4*floors,7.9,Color("654061"),a)
			for i in floors:
				site._block(p,2+i*4,11.1,2.1,8,glass,a)
				site._block(p,3.2+i*4,11.3,0.17,8.1,LIGHT,a)
			for k in 3: site._block(p-n*3,4*floors+k*0.72,10-k*2,0.8,2.3,accent,a)
			site._block(p-n*4.9,3.1,11,1.3,3.1,accent,a)
			site._block(p-n*4.9,3.1,11.13,0.67,3.18,LIGHT,a)
		24: # Stilt lodges and timber jetties.
			for k: int in [-1,1]:
				for j: int in [-1,1]:
					site._block(p+d*k*4+n*j*2.7,1.3,0.45,3,0.45,timber,a)
			site._block(p-n,2.8,10,0.37,8.8,timber,a)
			site._block(p,4.4,8.6,2.9,5.3,accent.lerp(timber,0.6),a)
			site._block(p,6.5,9.4,1.7,6.1,STEEL,a,0.5)
			site._block(p,4.64,8.65,0.92,5.4,glass,a)
			for k in 6:
				site._block(p-n*(4.1+k*0.46),2.45-k*0.44,2.3,0.4,0.49,timber,a)
		25: # High-altitude radar domes.
			site._block(p,3.75,7.1,7.5,7.1,STEEL,a,0.75)
			site._block(p,7.65,8.8,0.47,8.8,accent,a)
			for j in 4:
				var width := 7.6-j*1.32
				site._block(p,8.65+j*1.39,width,1.5,width,WHITE,a+j*0.15,1.0-1.11/width)
			site._block(p+d*4.1,10.65,0.14,6,0.14,STEEL)
			site._block(p+d*4.1,13.7,0.38,0.35,0.38,LIGHT)
		26: # Basalt needles with distinct bands of volcanic rock.
			for k in 4:
				var tip := rng.randf_range(4,17)
				var q := p+d*(k-1.5)*2.65+n*rng.randf_range(-2.2,2.2)
				site._block(q,tip/2,4.1,tip,4.5,Color("53404d"),a+k,0.62)
				site._block(q,tip+0.22,2.65,0.47,2.9,Color("c27653"),a+k)
				site._block(q,tip+1.1,2.68,1.4,2.9,Color("755468"),a+k,0.63)
		27: # Port gantry with a suspended container.
			for k: int in [-1,1]:
				site._block(p+d*5*k,6,0.9,12,4,ochre,a)
				geo.beam(base+axis*5*k-out*1.9,base+axis*5*k+out*1.9+Vector3.UP*11,0.42,STEEL)
			site._block(p,12,13,1.3,4.1,ochre,a)
			site._block(p+d*4,11,2,2,4.6,glass,a)
			for k: int in [-1,1]: site._block(p+d*2.9*k,9.3,0.13,4.2,0.13,STEEL)
			site._block(p,6.1,7.7,2.4,2.65,accent,a)
			for k in 9: site._block(p+d*(k-4)*0.82,6.1,0.13,2.35,2.74,accent.darkened(0.26),a)
		28: # Cordwood stacks and a timber lookout.
			for k: int in [-1,1]:
				for j: int in [-1,1]:
					var anchor := base+axis*2.4*k+out*2.4*j
					geo.beam(anchor,anchor+Vector3.UP*10,0.44,timber)
					geo.beam(anchor,anchor-axis*4.8*k+Vector3.UP*9,0.26,timber)
			site._block(p,10,6.7,0.52,6.7,timber,a)
			site._block(p,11.56,5.6,2.65,5.6,glass,a)
			site._block(p,13.52,6.8,1.65,6.8,accent,a,0.45)
			for j in 3:
				for k in 4-j:
					site._block(p-n*(3.25+j*0.4+k*0.87),0.42+j*0.81,10,0.79,0.79,timber.lightened(k*0.07),a)
		29: # Headland beacons on the marathon loop.
			var height := rng.randf_range(14,22)
			for k in 4:
				site._block(p,(k+0.5)*height/4,6.0-0.64*k,height/4,6.0-0.64*k,WHITE if k%2 else accent,a,0.89)
			site._block(p,height,6,0.45,6,STEEL,a)
			site._block(p,height+1.48,3.3,2.54,3.3,LIGHT,a)
			site._block(p,height+3.32,5,1.41,5,STEEL,a,0.31)

# Ramp gates have no overhead beam to clip airborne cars. Stepped chevrons
# are draped across the same samples used by the tyres, including crossfall.
func _launch(i: int,style: int) -> void:
	var color: Color = [Color("ffb735"),Color("4eeada"),Color("fb785c")][style]
	var s := course.step*i
	var axis := course.dir(s)
	for sign_id: int in [-1,1]:
		var base := course.sample(s,(course.rail(s,sign_id)+1.2)*sign_id,0)
		geo.beam(base-Vector3.UP*2,base+Vector3.UP*5.7,0.23,STEEL)
		for k in 5:
			geo.box(base+Vector3.UP*(1.68+k*0.88),Vector3(0.49,0.89,0.45),color if k%2==0 else WHITE,Basis(Vector3.UP,-axis.angle()))
		for mark in 3:
			var st := (i-6-mark*3)*course.step
			for j in 3:
				var points := PackedVector3Array()
				for corner: int in [0,1,3,2]:
					var part := (j+corner%2)/3.0
					var along := st-part*2.7+corner/2*0.84
					var x := sign_id*(1.8+part*(course.width-3.68))
					var q := course.sample(along,x,0)
					q.y = course.road(along,x)+0.041
					points.append(q)
				_strip(points[0],points[1],points[2],points[3],color,sign_id<0)

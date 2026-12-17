extends Node3D
# Each planet owns a height function, a road, a palette and five instanced
# families of scenery. Only the local tiles live in the scene tree.
const Art := preload("res://art/sci_fi/ink_mesh.gd")
const SPAN := 64
const GRID := 8
const RADIUS := 3
const LIMIT := 1600
# sky, lowland, ridge, flora, luminous trim, road, amplitude, relative gravity
const BIOMES := [
	["e69a9d","9c5439","f7b76c","a74349","ffd782","784044",24,1.0],
	["2d7286","267272","8feaaf","12505b","faff87","275057",16,0.65],
	["5651a4","494e7c","acd7fb","3eb9e1","b3ffff","243053",40,0.42],
	["e5a060","b59856","ede598","95544b","ff937b","57485b",18,1.22],
	["643979","652875","f089b4","ad3f94","74ffd2","2d214d",24,0.55],
	["7ab7c6","5278ad","fffaff","8d92dd","f8eeff","39577a",49,0.8],
	["a7d588","70ac55","dcda6b","335949","f4af4c","846483",16,1.03],
	["ce664a","623749","df6e42","443443","ffd057","392637",38,1.17],
	["406486","2d5663","5db4be","336885","ffbbcd","1e3348",26,0.62],
	["31204b","514376","ae73bc","7953a6","ffda65","30264a",34,0.72]]
var index := 0
var seed_value := 0
var sky: Color
var low: Color
var high: Color
var stem: Color
var neon: Color
var path: Color
var amplitude: float
var gravity: float
var chunks := {}
var pending: Array[Vector2i] = []
var centre := Vector2i(99999,99999)
var templates: Array[Mesh] = []
var keep_clear := PackedVector2Array()
var noise := FastNoiseLite.new()
var moon: MeshInstance3D
var settlement := preload("res://art/sci_fi/outpost.gd").new()
var motes: MultiMeshInstance3D
var built := 0

func configure(id: int,seed_id: int) -> void:
	index = id
	seed_value = seed_id
	var spec: Array = BIOMES[id]
	sky = Color(spec[0])
	low = Color(spec[1])
	high = Color(spec[2])
	stem = Color(spec[3])
	neon = Color(spec[4],0.13)
	path = Color(spec[5])
	amplitude = spec[6]
	gravity = spec[7]
	noise.seed = seed_id
	noise.frequency = 0.0085
	noise.fractal_octaves = 3
	for k in 5: templates.append(_sculpt(k))
	var globe := Art.new()
	globe.ball(Vector3.ZERO,Vector3.ONE*24,high.lightened(0.16),28,16)
	var rot := Basis(Vector3.FORWARD,0.22+id*0.12)
	for i in 3:
		for j in 48:
			var r := 34+i*3
			var start := Vector3.RIGHT.rotated(Vector3.UP,j*TAU/48)*r
			var end := Vector3.RIGHT.rotated(Vector3.UP,(j+1)*TAU/48)*r
			globe.beam(rot*start,rot*end,1.15,neon)
	moon = globe.make(self)
	var dust := Art.new()
	dust.ball(Vector3.ZERO,Vector3(0.049,0.054,0.05),neon,4,3)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_id
	var poses: Array[Transform3D] = []
	for i in 190:
		poses.append(Transform3D(Basis.IDENTITY,Vector3(rng.randf_range(-32,32),rng.randf_range(-5,17),rng.randf_range(-32,32))))
	motes = dust.scatter(self,poses)
	settlement.build(self)

func road(z: float) -> float:
	return sin(z*0.022+index)*18.0+sin(z*0.031)*7.0-sin(float(index))*18.0

func _height(x: float,z: float) -> float:
	var n := noise.get_noise_2d(x,z)
	var rise := sin(z*0.023+index)*3.1
	match index:
		0,7: n = lerpf(n,roundf(n*4)*0.25,0.64)
		2,5: n = 0.6-absf(n)*1.44
		1,8: n = maxf(-0.15,n)
		3,6: n = sin(x*0.039)*cos(z*0.031)*0.55+n*0.38
		_: n += sin(x*0.06+z*0.04)*0.12
	var rough := smoothstep(13,59,absf(x-road(z)))
	return rise+n*amplitude*rough

# Use exactly the diagonal rendered below, even at negative tile coordinates.
func height(p: Vector2) -> float:
	var base := (p/GRID).floor()*GRID
	var frac := (p-base)/GRID
	var u := _height(base.x,base.y)
	var v := _height(base.x+GRID,base.y+GRID)
	if frac.x>frac.y:
		return u*(1-frac.x)+v*frac.y+_height(base.x+GRID,base.y)*(frac.x-frac.y)
	return u*(1-frac.y)+v*frac.x+_height(base.x,base.y+GRID)*(frac.y-frac.x)

func at(p: Vector2,above := 0.0) -> Vector3:
	return Vector3(p.x,height(p)+above,p.y)

func update(p: Vector2,time: float,prime := false) -> void:
	var cell := Vector2i((p/SPAN).floor())
	if cell!=centre:
		centre = cell
		pending.clear()
		for key: Vector2i in chunks.keys():
			if maxi(absi(key.x-cell.x),absi(key.y-cell.y))>RADIUS:
				retire(chunks[key].node)
				chunks.erase(key)
		for ring in RADIUS+1:
			for x in range(-ring,ring+1):
				for z in range(-ring,ring+1):
					if maxi(absi(x),absi(z))!=ring: continue
					var k := cell+Vector2i(x,z)
					if not chunks.has(k): pending.append(k)
	for i in mini(9 if prime else 1,pending.size()): _tile(pending.pop_front())
	var eye := at(p)
	moon.position = eye+Vector3(65,46,-141)
	motes.position = eye+Vector3(sin(time)*2,1.1*sin(time*0.7),0)
	motes.rotation.y = time*0.018
	settlement.step(self,p,time)

static func retire(n: Node) -> void:
	n.hide()
	if DisplayServer.get_name()=="headless":
		if n is MeshInstance3D: n.mesh = null
		for item: MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
			var hold := item.mesh
			if hold: item.mesh = null
	n.queue_free()

func resolve(p: Vector2,radius: float) -> Vector2:
	var here := Vector2i((p/SPAN).floor())
	for x in range(here.x-1,here.x+2):
		for z in range(here.y-1,here.y+2):
			var key := Vector2i(x,z)
			if not chunks.has(key): continue
			for c: Vector3 in chunks[key].solids:
				var dv := p-Vector2(c.x,c.z)
				if dv.length_squared()<pow(radius+c.y,2):
					p += (dv.normalized() if dv.length_squared()>0.00001 else Vector2.RIGHT)*(radius+c.y-dv.length())
	return p.clamp(Vector2.ONE*-LIMIT,Vector2.ONE*LIMIT)

func _tile(key: Vector2i) -> void:
	var part := Node3D.new()
	add_child(part)
	var base := Vector2(key*SPAN)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x,key.y,seed_value))
	var mesh := Art.new()
	var pts := PackedVector3Array()
	var steps := SPAN/GRID
	for x in steps+1:
		for z in steps+1:
			var q := base+Vector2(x,z)*GRID
			pts.append(Vector3(q.x,_height(q.x,q.y),q.y))
	for x in steps:
		for z in steps:
			var j := x*(steps+1)+z
			var a := pts[j]
			var b := pts[j+1]
			var d := pts[j+steps+1]
			var c := pts[j+steps+2]
			var t := clampf(0.35+(a.y+c.y)/amplitude*0.5+rng.randf_range(-0.065,0.065),0.0,1.0)
			var col := low.lerp(high,t)
			mesh.tri(a,b,c,col)
			mesh.tri(c,d,a,col.lightened(0.016))
	# Smooth carriageway, embedded lights and repeating painted chevrons.
	for j in SPAN/4:
		var z := base.y+j*4
		var x := road(z)
		if x<base.x or x>=base.x+SPAN: continue
		var x2 := road(z+4)
		var a := at(Vector2(x,z),0.045)
		var b := at(Vector2(x2,z+4),0.045)
		for side: int in [-1,1]:
			var edge := Vector3.RIGHT*side*5.25
			mesh.beam(a+edge,b+edge,0.095,neon if j%3==0 else high)
			if j%8==0:
				mesh.tube(a+edge,a+edge+Vector3.UP*2.15,0.09,stem,0.052,5)
				mesh.ball(a+edge+Vector3.UP*2.15,Vector3.ONE*0.26,neon,5,3)
		var w := Vector3.RIGHT*5.25
		mesh.quad(a-w,b-w,b+w,a+w,path)
		if j%2==0: mesh.beam(a+Vector3.UP*0.055,a.lerp(b,0.62)+Vector3.UP*0.055,0.106,high)
	mesh.make(part)
	var solids := PackedVector3Array()
	# Seed lots from world coordinates so neighbouring tiles agree on
	# street frontage even where the winding lane crosses a tile border.
	for row in 4:
		var z := base.y+row*16+8
		for side: int in [-1,1]:
			var x := road(z)+side*19
			if x<base.x or x>=base.x+SPAN: continue
			var lot := Vector2(x,z)
			if posmod(int(z/8)+index+side*2,7)<2: continue
			if not _space(lot,solids,7.8): continue
			var block := MeshInstance3D.new()
			block.mesh = settlement.blocks[rng.randi_range(0,2)]
			block.position = at(lot,-0.36)
			block.rotation.y = -side*PI/2
			block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.add_child(block)
			solids.append(Vector3(x,3.8,z))
	for k in 5:
		var poses: Array[Transform3D] = []
		var big := k==0 or k==1
		for i in [3,9,13,16,24][k]:
			var p := base+Vector2(rng.randf(),rng.randf())*SPAN
			if absf(p.x-road(p.y))<(11 if big else 6): continue
			if big and not _space(p,solids,4.0 if k==0 else 1.2): continue
			var size := rng.randf_range(0.63,1.33)
			var scale3 := Vector3(size,size*rng.randf_range(0.81,1.41),size)
			var xf := Basis(Vector3.UP,rng.randf()*TAU).scaled(scale3)
			poses.append(Transform3D(xf,at(p,-0.36 if big else -0.07)))
			if big: solids.append(Vector3(p.x,(3.7 if k==0 else 0.86)*size,p.y))
		if poses.is_empty(): continue
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = templates[k]
		batch.instance_count = poses.size()
		for j in poses.size(): batch.set_instance_transform(j,poses[j])
		var group := MultiMeshInstance3D.new()
		group.multimesh = batch
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.add_child(group)
		if k>1: group.visibility_range_end = 96 if k==4 else 158
	chunks[key] = {"node":part,"solids":solids}
	built += 1

func _space(p: Vector2,solids: PackedVector3Array,r: float) -> bool:
	for hub in keep_clear:
		if hub.distance_squared_to(p)<121: return false
	for c in solids:
		if p.distance_squared_to(Vector2(c.x,c.z))<pow(c.y+r,2): return false
	return true

func _sculpt(k: int) -> Mesh:
	var a := Art.new()
	var up := Vector3.UP
	var tint := high.lerp(neon,0.35)
	if k==4:
		for j in 3:
			a.tube(Vector3.ZERO,Vector3(j*0.32-0.31,0.48+j*0.155,j*0.13),0.089,tint,0.01,3)
	elif k==3:
		a.ball(up*0.18,Vector3(0.57,0.41,0.63),low.lightened(0.16),5,3)
		a.ball(Vector3(0.47,0.14,0),Vector3(0.26,0.28,0.28),high,4,3)
	elif k==2:
		a.tube(Vector3.ZERO,up*1.1,0.12,stem,0.07,5)
		a.ball(up*1.13,Vector3(0.38,0.25,0.39),neon,6,3)
	elif k==1:
		a.tube(-up,up*5.8,0.65,stem,0.32,7)
		for j in 5:
			var d := Vector3.RIGHT.rotated(up,j*2.4)
			var p := up*(3.74+0.44*j)+d*1.51
			a.tube(up*(j*0.4+2.6),p,0.23,stem,0.096,5)
			if index in [0,2,5,7]: a.tube(p-d*0.45,p+up*2,0.57,high,0.01,5)
			else: a.ball(p,Vector3(1.42,0.74,1.46),tint if j%2 else high,6,4)
	else:
		match index:
			0: # A weathered mesa with a postal beacon.
				for i in 5: a.tube(up*(i*2-3),up*(i*2+0.5),4.3-i*0.29,high if i%2 else low,3.8,7)
				a.tube(up*8,up*14,0.16,stem)
				a.ball(up*14,Vector3.ONE*0.61,neon)
			1: # Bell-shaped lantern mushrooms.
				a.tube(-up*3,up*11,2.7,stem,1.1)
				a.ball(up*11,Vector3(6,2.45,6),high)
				for i in 10: a.ball(up*10+Vector3.RIGHT.rotated(up,i*0.628)*4.5,Vector3(0.33,1.26,0.33),neon,5,4)
			2,5: # Ice organ and mirrored needles.
				for j in 6:
					var v := Vector3.RIGHT.rotated(up,j)*2.1
					var tip := v*1.5+up*(6+absf(sin(j*2.4))*14)
					a.tube(v-up*4,tip,1.75,high if j%2 else stem,0.057,4+index)
					if index==2: a.tube(tip,tip+up,0.14,neon,0.02,4)
				if index==5: a.ball(up*9,Vector3(6,0.55,5),Color("e9faff"))
			3,9: # Clock stacks and a floating courthouse.
				for floor_id in (5 if index==3 else 8):
					var p := up*floor_id*3.1
					a.box(p,Vector3(6,6.1,6),stem)
					a.box(p+up*1.38,Vector3(7,0.22,7),high)
					for side in 4:
						var rot := Basis(up,side*PI/2)
						a.box(p+rot.z*3.03,Vector3(4.4,0.64,0.07),neon,rot)
				if index==3: a.tube(up*17,up*19,3.7,high,0.11,4)
				else: a.ball(up*30,Vector3.ONE*3.4,neon)
			4: # Suspended seed pods.
				a.tube(-up*4,up*9,2.73,stem,0.23)
				for j in 4: a.ball(up*(10+j*3)+Vector3.RIGHT.rotated(up,j)*2.2,Vector3(3.2,2.75,3.2),high if j%2 else neon)
			6: # Turbine orchards.
				a.tube(-up*4,up*11,2.0,stem,0.64)
				for j in 6: a.tube(up*10,up*10+Vector3.RIGHT.rotated(Vector3.BACK,j*PI/3)*6,0.34,high,0.95,5)
				a.ball(up*10,Vector3.ONE*1.65,neon)
			7: # Foundry vents.
				for j in 3:
					var p := Vector3.RIGHT.rotated(up,j*2.094)*2
					a.tube(p-up*4,p+up*(5+j*3),1.72,stem,1.24,8)
					a.tube(p+up*(4.7+j*3),p+up*(5.2+j*3),1.39,neon)
			8: # Coral arches.
				for side: int in [-1,1]:
					a.tube(Vector3(3*side,-4,0),Vector3(3*side,10,0),1.4,stem,0.95)
				a.tube(Vector3(-3,10,0),Vector3(3,10,0),1.25,high,1.25)
				for i in 5: a.tube(Vector3(i-2,10,0),Vector3((i-2)*1.6,13+i%2,0),0.43,neon,0.05)
	return a.mesh()

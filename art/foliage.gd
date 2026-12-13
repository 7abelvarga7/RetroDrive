extends RefCounted
const INK := Color("28223b")
var rng := RandomNumberGenerator.new()
var meshes := {}
var groups := {}
const HEIGHTS := {"reeds":1.85,"pine":7.4,"palm":6.6,"leaf":6.0,"flame":5.6,"bush":1.3,"grass":0.47,"umbrella":2.8}

func plant(kind: String, p: Vector2, size := 1.0) -> void:
	var cell := Vector2i((p/38).floor())
	if not groups.has(cell):
		groups[cell] = {}
	if not groups[cell].has(kind):
		groups[cell][kind] = []
	var scale_factor: float = HEIGHTS[kind]*size
	var basis := Basis.from_euler(Vector3(-deg_to_rad(35.264),PI/4,0)).scaled(Vector3.ONE*scale_factor)
	groups[cell][kind].append(Transform3D(basis,Vector3(p.x,0.06,p.y)+basis.y*0.5))

func mesh_for(kind: String) -> QuadMesh:
	if not meshes.has(kind):
		var quad := QuadMesh.new()
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://art/leaves.gdshader")
		mat.set_shader_parameter("foliage",ImageTexture.create_from_image(sprite(kind)))
		quad.material = mat
		meshes[kind] = quad
	return meshes[kind]

func bake(root: Node3D) -> void:
	for cell: Vector2i in groups:
		for kind: String in groups[cell]:
			var poses: Array = groups[cell][kind]
			register(Vector2i.MAX,kind,poses)
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = mesh_for(kind)
			multi.instance_count = poses.size()
			for i in poses.size():
				multi.set_instance_transform(i,poses[i])
			var instance := MultiMeshInstance3D.new()
			instance.multimesh = multi
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			root.add_child(instance)
	groups.clear()

func oval(img: Image, p: Vector2, rx: int, ry: int, col: Color) -> void:
	for y in range(-ry,ry+1):
		var extent := roundi(rx*sqrt(1.0-float(y*y)/float(ry*ry)))
		img.fill_rect(Rect2i(roundi(p.x)-extent,roundi(p.y)+y,extent*2+1,1),col)

func line(img: Image, a: Vector2, b: Vector2, r: int, color: Color) -> void:
	var steps := ceili(a.distance_to(b))
	for i in steps+1:
		oval(img,a.lerp(b,float(i)/maxi(1,steps)),r,r,color)

func sprite(kind: String) -> Image:
	var dim := 96 if kind in ["flame","leaf","palm","pine"] else (48 if kind == "umbrella" else 24)
	var im := Image.create(dim,dim,false,Image.FORMAT_RGBA8)
	rng.seed = 914
	var greens := [Color("21514d"),Color("367254"),Color("68a44e"),Color("a5c95e"),Color("d2df72")]
	if kind == "pine":
		# Layered boughs with dark undersides, sunlit needles and a bare lower trunk.
		im.fill_rect(Rect2i(45,57,6,39),Color("603b39"))
		im.fill_rect(Rect2i(46,58,2,38),Color("cb8754"))
		for layer in range(6,-1,-1):
			var width := 10+layer*3
			var top := 5+layer*8
			for x in range(-width,width+1):
				var y := top+roundi(17*absf(float(x)/width))+rng.randi_range(-2,1)
				im.fill_rect(Rect2i(48+x,y,1,rng.randi_range(6,10)),Color("143e45"))
				im.fill_rect(Rect2i(48+x,y,1,rng.randi_range(4,6)),Color("276355") if x<0 else Color("34805b"))
				if x%4 or layer<2:
					im.fill_rect(Rect2i(48+x,y,1,rng.randi_range(1,3)),Color("639f55") if x<0 else Color("a1c95b"))
	elif kind == "umbrella":
		line(im,Vector2(24,18),Vector2(24,47),1,Color("8a4b45"))
		for y in range(4,28):
			for x in range(2,46):
				var d := (Vector2(x,y)-Vector2(24,16))*Vector2(1,1.9)
				if d.length() < 22:
					im.set_pixel(x,y,Color("fff2cf") if posmod(floori(d.angle()*5/PI),2) else Color("ee4a48"))
	elif kind == "reeds":
		for i in 10:
			var a := Vector2(5+i*1.4,23)
			var b := Vector2(2+i*2,rng.randi_range(3,13))
			line(im,a,b,0,Color("9fba4c") if i%2 else Color("598749"))
			if i%3==1: line(im,b,b-Vector2(0,2),1,Color("af6d39"))
	elif kind == "grass":
		for i in 8:
			line(im,Vector2(12,23),Vector2(rng.randi_range(2,21),rng.randi_range(3,17)),1,greens[i%4])
	elif kind == "palm":
		for y in range(95,28,-1):
			var x := 47+roundi(8*sin((y-22)/23.0))
			im.fill_rect(Rect2i(x-3,y,7,1),Color("855044") if y%5 else Color("5c3a40"))
			im.fill_rect(Rect2i(x-2,y,2,1),Color("e4a267"))
		for i in 12:
			var a := i*TAU/12+0.21
			for j in 41:
				var f := j/40.0
				var p := Vector2(47+cos(a)*f*41,31+sin(a)*f*23+24*f*f-16*sin(f*PI))
				var r := 1+roundi(2.5*sin(f*PI))
				oval(im,p,r,r+1,greens[0 if i<6 else 1])
				if j%5 != 0:
					oval(im,p-Vector2(0,2),r,r,greens[2 if i < 6 else 3])
					im.fill_rect(Rect2i(Vector2i(p)-Vector2i(0,4),Vector2i(2,1)),greens[4])
	else:
		var bush := kind == "bush"
		if not bush:
			for i in 3:
				var a := Vector2(48,94 if i == 0 else 64)
				var b := Vector2([48,22,78][i],37)
				line(im,a,b,4,Color("633b38"))
				line(im,a-Vector2(1,0),b,2,Color("c98853"))
		var scale_factor := 0.22 if bush else 1.0
		for j in 44:
			var d := Vector2.from_angle(j*2.4)*sqrt(rng.randf())*30
			var center := Vector2(dim*0.5,16 if bush else 35)+d*Vector2(1,0.69)*scale_factor
			var r := roundi(rng.randf_range(9,15)*scale_factor)
			var tone := clampi(roundi(1.8-d.y/17+d.x/40),0,3)
			var col: Color = greens[tone]
			if kind == "flame" and j%4 != 0:
				col = [Color("9c3439"),Color("d44234"),Color("f45932"),Color("ff8a44")][tone]
			oval(im,center,r,r,col)
			for i in 14:
				var fleck := center+Vector2(rng.randf_range(-r,r),rng.randf_range(-r,0))
				im.fill_rect(Rect2i(Vector2i(fleck),Vector2i(2,1)),col.lightened(0.16) if i%2 else col.darkened(0.1))
	var copy := im.duplicate() as Image
	for x in dim:
		for y in dim:
			if copy.get_pixel(x,y).a > 0:
				continue
			for off: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var p := Vector2i(x,y)+off
				if Rect2i(0,0,dim,dim).has_point(p) and copy.get_pixelv(p).a > 0:
					im.set_pixel(x,y,INK)
					break
	return im

# Use the exact roots of the drawn billboards. The index is owned by the
# main thread and follows the lifetime of each streamed batch.
const TREES := ["palm","leaf","flame","pine"]
var trunks := {}
var leases := {}

func register(owner_key: Vector2i,kind: String,poses: Array) -> void:
	if kind not in TREES: return
	if not leases.has(owner_key): leases[owner_key] = []
	for pose: Transform3D in poses:
		var base := pose.origin-pose.basis.y*0.5
		var root := Vector2(base.x,base.z)
		var radius := clampf(pose.basis.y.length()*0.052,0.22,0.51)
		var lo := Vector2i(((root-Vector2.ONE*3)/12).floor())
		var hi := Vector2i(((root+Vector2.ONE*3)/12).floor())
		var trunk := Vector3(root.x,root.y,radius)
		for x in range(lo.x,hi.x+1):
			for y in range(lo.y,hi.y+1):
				var key := Vector2i(x,y)
				if not trunks.has(key): trunks[key] = []
				trunks[key].append(trunk)
				leases[owner_key].append([key,trunk])

func unregister(owner_key: Vector2i) -> void:
	for pair: Array in leases.get(owner_key,[]):
		var key: Vector2i = pair[0]
		trunks[key].erase(pair[1])
		if trunks[key].is_empty(): trunks.erase(key)
	leases.erase(owner_key)

func resolve(p: Vector2,radius: float,previous: Vector2) -> Vector2:
	var key := Vector2i((p/12).floor())
	if not trunks.has(key): return p
	for tree: Vector3 in trunks[key]:
		var at := Vector2(tree.x,tree.y)
		var distance := tree.z+radius
		if p.distance_squared_to(at)>=distance*distance: continue
		var normal := at.direction_to(p)
		if normal==Vector2.ZERO and previous.is_finite(): normal = at.direction_to(previous)
		if normal==Vector2.ZERO: normal = Vector2.RIGHT
		p = at+normal*(distance+0.001)
	return p

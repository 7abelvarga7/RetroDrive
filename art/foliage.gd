extends RefCounted
const INK := Color("28223b")
var rng := RandomNumberGenerator.new()
var meshes := {}
var groups := {}
static var HEIGHTS := {"cypress":9.2,"fir":10.8,"juniper":4.3,"aspen":8.8,"yucca":4.5,"royal":8.7,"coconut":6.2,"banyan":7.1,"jacaranda":5.5,"citrus":4.4,"hedge":1.26,"palmetto":1.08,"dune":0.53,"reeds":1.85,"pine":7.4,"palm":6.6,"leaf":6.0,"flame":5.6,"bush":1.3,"grass":0.47,"umbrella":2.8}

# Keep tree trunks vertical in depth. The original camera-facing quad tilted
# the crowns into the next roof. Compensate for the fixed camera's projection.
static func plant_basis(kind: String,height: float) -> Basis:
	if kind in TREES:
		return Basis(Vector3.UP,PI/4).scaled(Vector3(height,height*1.224745,height))
	return Basis.from_euler(Vector3(-deg_to_rad(35.264),PI/4,0)).scaled(Vector3.ONE*height)

static func setback(kind: String,height: float) -> float:
	return 0.57+height*(0.23 if kind=="pine" else 0.43)

func plant(kind: String, p: Vector2, size := 1.0) -> void:
	var cell := Vector2i((p/38).floor())
	if not groups.has(cell):
		groups[cell] = {}
	if not groups[cell].has(kind):
		groups[cell][kind] = []
	var scale_factor: float = HEIGHTS[kind]*size
	var basis := plant_basis(kind,scale_factor)
	groups[cell][kind].append(Transform3D(basis,Vector3(p.x,0.06,p.y)+basis.y*0.5))

func _foliage_texture(image: Image) -> ImageTexture:
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func mesh_for(kind: String) -> QuadMesh:
	if not meshes.has(kind):
		var quad := QuadMesh.new()
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://art/leaves.gdshader")
		mat.set_shader_parameter("woody",kind in TREES)
		mat.set_shader_parameter("foliage",_foliage_texture(sprite(kind)))
		quad.material = mat
		meshes[kind] = quad
	return meshes[kind]

# One cutout atlas per world, one draw per streamed cell. Exact integer
# enlargement preserves the 24, 48 and 96 pixel designs and their alpha masks.
const TILE := 96
const COLUMNS := 4
var atlas_mesh: QuadMesh
var tiles := {}

func _atlas() -> QuadMesh:
	if atlas_mesh: return atlas_mesh
	var rows := ceili(float(HEIGHTS.size())/COLUMNS)
	var image := Image.create(TILE*COLUMNS,TILE*rows,false,Image.FORMAT_RGBA8)
	for kind: String in HEIGHTS:
		var at := Vector2i(tiles.size()%COLUMNS,tiles.size()/COLUMNS)
		var stamp := sprite(kind)
		if stamp.get_width()!=TILE: stamp.resize(TILE,TILE,Image.INTERPOLATE_NEAREST)
		image.blit_rect(stamp,Rect2i(0,0,TILE,TILE),at*TILE)
		tiles[kind] = Color(float(at.x)/COLUMNS,float(at.y)/rows,1 if kind in TREES else 0,1)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/leaves.gdshader")
	mat.set_shader_parameter("foliage",_foliage_texture(image))
	mat.set_shader_parameter("tile_size",Vector2(1.0/COLUMNS,1.0/rows))
	atlas_mesh = QuadMesh.new()
	atlas_mesh.material = mat
	return atlas_mesh

func region_batch(key: Vector2i,plants: Dictionary) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = _atlas()
	var count := 0
	for poses: Array in plants.values(): count += poses.size()
	multi.instance_count = count
	var i := 0
	for kind: String in plants:
		register(key,kind,plants[kind])
		for pose: Transform3D in plants[kind]:
			multi.set_instance_transform(i,pose)
			multi.set_instance_custom_data(i,tiles[kind])
			i += 1
	return multi

func set_eye(enabled: bool,at: Vector3) -> void:
	grove.show_near(enabled,at)
	var eye := Vector3(at.x,1 if enabled else 0,at.z)
	if atlas_mesh: atlas_mesh.material.set_shader_parameter("eye",eye)
	for quad: QuadMesh in meshes.values(): quad.material.set_shader_parameter("eye",eye)

func set_wind(speed: float) -> void:
	if atlas_mesh: atlas_mesh.material.set_shader_parameter("wind",speed)
	for quad: QuadMesh in meshes.values(): quad.material.set_shader_parameter("wind",speed)

static func parking_clear(p: Vector2,bays: Array) -> bool:
	for bay: Dictionary in bays:
		var off: Vector2 = p-bay.p
		if off.length_squared()>64: continue
		var axis := Vector2(sin(bay.angle),cos(bay.angle))
		if absf(off.cross(axis))<2.06 and absf(off.dot(axis))<3.5: return false
	return true

func bake(root: Node3D) -> void:
	for cell: Vector2i in groups:
		for kind: String in groups[cell]:
			var poses: Array = groups[cell][kind]
			if kind in TREES:
				for i in range(poses.size()-1,-1,-1):
					var pose: Transform3D = poses[i]
					var foot := pose.origin-pose.basis.y*0.5
					var p := Vector2(foot.x,foot.z)
					if not parking_clear(p,root.parking):
						poses.remove_at(i)
						continue
					var margin := setback(kind,pose.basis.x.length())
					for wall: Rect2 in root.cells.get(Vector2i((p/16).floor()),[]):
						if minf(wall.size.x,wall.size.y)<3.0: continue
						if p.distance_to(p.clamp(wall.position,wall.end))<margin:
							poses.remove_at(i)
							break
			if poses.is_empty(): continue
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
		var extent := roundi(rx*sqrt(1.0-float(y*y)/maxf(1.0,ry*ry)))
		img.fill_rect(Rect2i(roundi(p.x)-extent,roundi(p.y)+y,extent*2+1,1),col)

func line(img: Image, a: Vector2, b: Vector2, r: int, color: Color) -> void:
	var steps := ceili(a.distance_to(b))
	for i in steps+1:
		oval(img,a.lerp(b,float(i)/maxi(1,steps)),r,r,color)

func sprite(kind: String) -> Image:
	var dim := 96 if kind in TREES else (48 if kind == "umbrella" else 24)
	var im := Image.create(dim,dim,false,Image.FORMAT_RGBA8)
	rng.seed = 914
	var greens := [Color("21514d"),Color("367254"),Color("68a44e"),Color("a5c95e"),Color("d2df72")]
	if kind=="yucca": fan(im,true)
	elif kind in ["aspen","juniper"]:
		canopy(im,"citrus" if kind=="aspen" else "banyan")
	elif kind in ["coconut","royal"]: fan(im,kind=="coconut")
	elif kind in ["banyan","jacaranda","citrus"]: canopy(im,kind)
	elif kind in ["hedge","palmetto","dune"]: understory(im,kind)
	elif kind in ["pine","fir","cypress"]:
		# Layered boughs with dark undersides, sunlit needles and a bare lower trunk.
		im.fill_rect(Rect2i(45,57,6,39),Color("603b39"))
		im.fill_rect(Rect2i(46,58,2,38),Color("cb8754"))
		for layer in range(6,-1,-1):
			var width := 9+layer if kind=="cypress" else 10+layer*3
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
const TREES := ["cypress","fir","juniper","aspen","yucca","palm","leaf","flame","pine","royal","coconut","banyan","jacaranda","citrus"]
# A trunk is indexed in every cell touched by this margin. Most passenger
# cars therefore need a single lookup, even if their nose crosses a seam.
const TRUNK_CELL := 12.0
const TRUNK_MARGIN := 3.0
const MAX_TRUNK := 0.51
var grove := preload("res://art/grove.gd").new()
var trunks := {}
var leases := {}

func register(owner_key: Vector2i,kind: String,poses: Array) -> void:
	if kind not in TREES: return
	grove.add(owner_key,kind,poses)
	if not leases.has(owner_key): leases[owner_key] = []
	for pose: Transform3D in poses:
		var base := pose.origin-pose.basis.y*0.5
		var root := Vector2(base.x,base.z)
		var radius := clampf(pose.basis.x.length()*0.052,0.22,MAX_TRUNK)
		var lo := Vector2i(((root-Vector2.ONE*TRUNK_MARGIN)/TRUNK_CELL).floor())
		var hi := Vector2i(((root+Vector2.ONE*TRUNK_MARGIN)/TRUNK_CELL).floor())
		var trunk := Vector3(root.x,root.y,radius)
		for x in range(lo.x,hi.x+1):
			for y in range(lo.y,hi.y+1):
				var key := Vector2i(x,y)
				if not trunks.has(key): trunks[key] = []
				trunks[key].append(trunk)
				leases[owner_key].append([key,trunk])

func unregister(owner_key: Vector2i) -> void:
	if grove.records.erase(owner_key): grove.dirty = true
	for pair: Array in leases.get(owner_key,[]):
		var key: Vector2i = pair[0]
		trunks[key].erase(pair[1])
		if trunks[key].is_empty(): trunks.erase(key)
	leases.erase(owner_key)

# A round nose turns a direct, off-centre hit into a sideways impulse.
# Test the full width of both bumpers and keep just the corners rounded.
func chassis(center: Vector2,axis: Vector2,length: float,width: float) -> Vector2:
	var side := axis.orthogonal()
	var extent := (axis.abs()*length+side.abs()*width-Vector2.ONE*(TRUNK_MARGIN-MAX_TRUNK)).max(Vector2.ZERO)
	var low := Vector2i(((center-extent)/TRUNK_CELL).floor())
	var high := Vector2i(((center+extent)/TRUNK_CELL).floor())
	var bevel := minf(0.078,width*0.12)
	var hull := Vector2(length-bevel,width-bevel)
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			var key := Vector2i(x,z)
			if not trunks.has(key): continue
			for tree: Vector3 in trunks[key]:
				var diff := center-Vector2(tree.x,tree.y)
				var local := Vector2(diff.dot(axis),diff.dot(side))
				var gap := local-local.clamp(-hull,hull)
				var radius := tree.z+bevel
				if gap.length_squared()>=radius*radius: continue
				if gap.is_zero_approx():
					# Deep overlap during a long step or rotation at a post.
					var depth := hull-local.abs()
					if depth.x<depth.y:
						gap = Vector2.RIGHT if local.x>=0 else Vector2.LEFT
						radius += depth.x
					else:
						gap = Vector2.DOWN if local.y>=0 else Vector2.UP
						radius += depth.y
				else:
					radius -= gap.length()
					gap = gap.normalized()
				center += (axis*gap.x+side*gap.y)*(radius+0.001)
	return center

func resolve(p: Vector2,radius: float,previous: Vector2) -> Vector2:
	var key := Vector2i((p/TRUNK_CELL).floor())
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

# Draw the species at native pixel scale, then reuse one cutout per species.
func fan(im: Image,coastal: bool) -> void:
	var crown := Vector2(59,28) if coastal else Vector2(48,24)
	var base := Vector2(48,95)
	for j in 27:
		var t := float(j)/26
		var p := base.lerp(crown,t)
		if coastal: p.x -= 10*sin(t*PI)
		oval(im,p,3 if j<9 else 2,2,Color("744039") if j%3 else Color("402939"))
		oval(im,p+Vector2(1,0),1,1,Color("e29857") if j%2 else Color("a76445"))
	var shades := [Color("153d47"),Color("206055"),Color("2e8261"),Color("73ac45"),Color("cadb57")]
	for j in 16:
		var a := j*2.4
		var side := cos(a)
		var radius := (42.0 if not coastal or side<0 else 32.0)*rng.randf_range(0.77,1.0)
		var drop := sin(a)*14+(30 if coastal else 20)
		var last := crown
		for i in 25:
			var f := i/24.0
			var p := crown+Vector2(f*radius*side,f*f*drop-18*sin(f*PI))
			var length := sin(f*PI)*rng.randf_range(4.0,9.5)
			var tip := p+Vector2(-side*length*0.48,length)
			line(im,p,tip,1,shades[0 if j<6 else 1])
			line(im,p,tip-Vector2(0,2),0,shades[2+j%2])
			line(im,last,p,0,shades[3+j%2])
			last = p
	for i in 4: oval(im,crown+Vector2(-4+i*2,4+i%2*3),1,2,Color("ad6835"))

func canopy(im: Image,kind: String) -> void:
	var flowers := kind=="jacaranda"
	var gold := kind=="citrus"
	var tones := [Color("183e49"),Color("29614d"),Color("488b47"),Color("89b34d"),Color("c6d75d")]
	if flowers: tones = [Color("42295b"),Color("803874"),Color("cc4983"),Color("fa7692"),Color("ffbd94")]
	for side in [-1,1]:
		for j in 3:
			var end := Vector2(48+side*(10+j*10),40+j*4)
			line(im,Vector2(48,81-j*5),end,2,Color("573443"))
			if kind=="banyan":
				line(im,end,end+Vector2(2,39-j*5),0,Color("6a4740"))
		line(im,Vector2(48+side*7,95),Vector2(48,78),1,Color("753e34"))
	line(im,Vector2(48,95),Vector2(47,36),4,Color("573342"))
	line(im,Vector2(50,94),Vector2(49,45),1,Color("b5704a"))
	for j in 55:
		var a := j*2.4
		var offset := Vector2(cos(a)*(24 if gold else 32),sin(a)*(23 if gold else 18))*sqrt(rng.randf())
		var p := Vector2(48,36)+offset
		var index := clampi(roundi(1.6-offset.y*0.075+offset.x*0.018),0,3)
		var width := rng.randi_range(8,13)
		oval(im,p+Vector2(0,3),width,10,tones[maxi(index-1,0)])
		oval(im,p,width,9,tones[index])
		for i in 8:
			oval(im,p+Vector2(rng.randf_range(-7,7),rng.randf_range(-8,1)),1,0,tones[index+1])
		if gold and j%2==0: oval(im,p+Vector2(2,4),1,1,Color("ffb538"))

func understory(im: Image,kind: String) -> void:
	if kind=="hedge":
		im.fill_rect(Rect2i(1,7,22,17),Color("235550"))
		for x in range(3,22,3):
			oval(im,Vector2(x,rng.randi_range(7,10)),3,5,Color("559543"))
			oval(im,Vector2(x,6),2,2,Color("a4cd58"))
	else:
		var sand := kind=="dune"
		for j in 15:
			var a := PI*(j+1)/16
			var length := rng.randf_range(0.52,1)
			var end := Vector2(12+cos(a)*11*length,22-sin(a)*(11 if sand else 20)*length)
			var mid := end.lerp(Vector2(12,23),0.48)
			line(im,Vector2(12,23),mid,1,Color("245953"))
			line(im,mid,end,0,Color("dbc26d") if sand else Color("78b350"))
			line(im,mid+Vector2.RIGHT,end,0,Color("d6da73") if j%2 else Color("529e6b"))
		if sand:
			for i in 5: oval(im,Vector2(i*4+3,21+i%2),1,1,Color("d9aa79"))

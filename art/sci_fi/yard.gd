extends Node3D
const Art = preload("res://art/sci_fi/ink_mesh.gd")
const CREAM := Color("fff0cc")
const WOOD := Color("955040")
const ROOF := Color("ad5242")
const BRICK := Color("ba4752")
const GLASS := Color("a2eefa")
const DARK := Color("393045")
const CYAN := Color("4eeafa")
const GRASS := Color("8ee05a")
const PEACH := Color("f9bba5")
const MINT := Color("a4e3be")
const GOLD := Color("ffd365")
const DOOR := Vector3(19,0,2)
const BAY := Vector3(18,0,-5)
const LIFT := Vector3(23,0,-12)
const TV := Vector3(-5,0,-6)
const PLAZA := Vector3(0,0,52)
const VAULT := Vector3(23,-12,-33)
var art := Art.new()
var solids: Array[AABB] = []
var ground_shade := Color("69b749")
var spots := {}
var gate: MeshInstance3D
var shelf: MeshInstance3D
var statue: MeshInstance3D
var screen: Label3D
var opened := false
var revealed := false
var wrecked := false

func solid(p: Vector3, size: Vector3, col: Color) -> void:
	art.box(p,size,col)
	solids.append(AABB(p-size/2,size))

func sign_text(p: Vector3, txt: String, px := 0.012, angle := 0.0) -> Label3D:
	if DisplayServer.get_name()=="headless": return null
	var signpost := Label3D.new()
	add_child(signpost)
	signpost.position = p
	signpost.rotation.y = angle
	signpost.text = txt
	signpost.font_size = 56
	signpost.pixel_size = px
	signpost.modulate = CREAM
	signpost.outline_modulate = DARK
	signpost.outline_size = 12
	return signpost

func roof(x: float,z: float,y: float,w: float,d: float,color: Color) -> void:
	var r := w*0.19
	for s: int in [-1,1]:
		var peak := Vector3(x,y+r,z)
		var slope := Basis(Vector3.BACK,-s*atan(0.38))
		var c := Vector3(x+s*w/4,y+r*0.5,z)
		art.box(c,Vector3(w*0.55,0.27,d+0.9),color,slope)
		for j in 7:
			var p := peak+Vector3(s*w*(j+0.4)/14,0.166-r*(j+0.4)/7,0)
			art.box(p,Vector3(0.048,0.032,d+0.76),WOOD,slope)
			for k in 3:
				art.box(p+Vector3(s*w/28,-r/14,sin(k*5+j)*d*0.41),Vector3(w/13,0.037,0.045),WOOD,slope)
		var front := z+s*d/2
		art.tri(Vector3(x-w/2,y,front),Vector3(x+w/2,y,front),Vector3(x,y+r,front),CREAM)

func window_at(p: Vector3, width := 3.0) -> void:
	art.box(p,Vector3(width+0.19,1.97,0.19),WOOD)
	art.box(p+Vector3.BACK*0.1,Vector3(width,1.76,0.1),GLASS)
	art.box(p+Vector3.BACK*0.19,Vector3(width,0.095,0.08),CREAM)
	art.box(p+Vector3.BACK*0.19,Vector3(0.09,1.8,0.08),CREAM)
	art.box(p+Vector3(-width*0.22,0.33,0.16),Vector3(0.12,0.83,0.04),Color.WHITE,Basis(Vector3.BACK,-0.54))

func table(p: Vector3, w: float, d: float, h: float, col: Color) -> void:
	solid(p+Vector3.UP*(h-0.08),Vector3(w,0.16,d),col)
	for x in [-1,1]:
		for z in [-1,1]:
			art.box(p+Vector3(x*(w/2-0.15),h/2,z*(d/2-0.15)),Vector3(0.14,h,0.14),WOOD)

func residence() -> void:
	solid(Vector3(-10,2,-7),Vector3(0.25,4,14),CREAM)
	solid(Vector3(10,4,-7),Vector3(0.25,8,14),PEACH)
	solid(Vector3(0,2,-14),Vector3(20,4,0.25),MINT)
	solid(Vector3(-4.5,2,0),Vector3(11,4,0.21),CREAM)
	solid(Vector3(7,2,0),Vector3(6,4,0.21),CREAM)
	solid(Vector3(2.5,3.63,0),Vector3(3,0.74,0.21),WOOD)
	for x in [0.95,4.05]:
		art.box(Vector3(x,1.64,0),Vector3(0.2,3.28,0.41),WOOD)
	solid(Vector3(-5.8,2,-7.5),Vector3(8.4,4,0.18),PEACH)
	roof(-5,-7,4,10.5,14,ROOF)
	roof(5,-7,8,10.5,14,ROOF)
	window_at(Vector3(-5,2,0.16),4.7)
	window_at(Vector3(7,2,0.16))
	window_at(Vector3(2.4,6,0.16))
	art.box(Vector3(0,0.015,-7),Vector3(20,0.04,14),Color("f6cd99"))
	for i in 25:
		art.box(Vector3(-9.6+0.8*i,0.04,-7),Vector3(0.022,0.016,14),Color("d19e77"))
	for i in 4:
		art.box(Vector3(-5,3.85,-1-i*3.66),Vector3(10,0.26,0.26),WOOD)
	# Lounge, television and dining room.
	art.box(Vector3(-5,0.065,-3.9),Vector3(6.55,0.03,4.1),GOLD)
	solid(Vector3(-5,0.5,-1.81),Vector3(4,0.89,1.33),MINT)
	solid(Vector3(-5,1,-1.19),Vector3(4,1.3,0.3),MINT)
	for i in 3:
		art.ball(Vector3(-6.28+i*1.28,0.91,-1.8),Vector3(0.7,0.22,0.62),Color("c6facc"))
	table(Vector3(-5,0,-4),2.9,1.1,0.61,WOOD)
	table(Vector3(-5,0,-6.89),4.6,0.9,0.8,WOOD)
	solid(Vector3(-5,1.94,-6.9),Vector3(3.85,2.24,0.42),DARK)
	art.box(Vector3(-5,1.94,-6.67),Vector3(3.49,1.89,0.07),Color("424683"))
	screen = sign_text(Vector3(-5,1.95,-6.6),"CHANNEL 81\nLOST PROPERTY",0.006)
	table(Vector3(-5,0,-10.61),4.32,2.3,1,GOLD)
	window_at(Vector3(-5,2.3,-13.81),4.32)
	for side in [-1,1]:
		for j in 3:
			var pos := Vector3(-5+side*(2.09+j*0.21),0,-13.47)
			art.tube(pos+Vector3.UP*0.71,pos+Vector3.UP*3.62,0.21,Color("ff9d86"),0.17)
		art.box(Vector3(-5+side*3.71,2.44,-13.74),Vector3(1.16,1.32,0.18),WOOD)
		art.box(Vector3(-5+side*3.71,2.44,-13.63),Vector3(0.97,1.15,0.067),CREAM)
		art.ball(Vector3(-5+side*3.71,2.44,-13.57),Vector3(0.34,0.37,0.06),GOLD)
	art.box(Vector3(-5.97,1.44,-10.64),Vector3(0.49,0.87,0.32),Color("ed6555"))
	art.ball(Vector3(-5.97,1.5,-10.46),Vector3(0.19,0.19,0.04),GOLD)
	art.box(Vector3(-4,1.02,-10.62),Vector3(0.72,0.025,0.45),CREAM)
	art.box(Vector3(-4,1.04,-10.62),Vector3(0.39,0.017,0.09),BRICK)
	for i in 3:
		for s in [-1,1]:
			var p := Vector3(-6.44+i*1.48,0,-10.61+s*1.72)
			table(p,0.85,0.82,0.57,Color("4e6883"))
			art.box(p+Vector3(0,0.96,s*0.35),Vector3(0.81,1.08,0.16),WOOD)
			art.tube(p+Vector3(0,1.01,-s*0.97),p+Vector3(0,1.06,-s*0.97),0.33,CREAM)
			var bowl := p+Vector3(0,1.06,-s*0.97)
			art.tube(bowl,bowl+Vector3.UP*0.18,0.14,GLASS if i%2 else CREAM,0.29)
			art.tube(bowl+Vector3.UP*0.181,bowl+Vector3.UP*0.201,0.257,Color("d7894a"))
			art.tube(bowl+Vector3.UP*0.21,bowl+Vector3(0.31,0.45,0),0.019,DARK)
	for i in 5:
		var x := 0.45+i*1.59
		solid(Vector3(x,0.61,-13.2),Vector3(1.57,1.22,1.45),Color("6fc2af"))
		art.box(Vector3(x,1.26,-13.18),Vector3(1.59,0.11,1.55),CREAM)
		art.box(Vector3(x,2.88,-13.48),Vector3(1.55,1.46,0.83),CREAM)
		art.box(Vector3(x,2.38,-13.02),Vector3(0.44,0.085,0.1),WOOD)
	for i in 4:
		var p := Vector3(2+i%2*0.66,1.32,-13.5+floori(i/2.0)*0.66)
		art.tube(p,p+Vector3.UP*0.04,0.25,DARK)
	solid(Vector3(8.6,1.48,-13),Vector3(1.9,2.96,1.6),GLASS)
	art.box(Vector3(8.13,1.76,-12.14),Vector3(0.13,0.76,0.16),DARK)
	# Stair opening, spare room and balcony.
	solid(Vector3(3.25,3.91,-5.6),Vector3(6.5,0.18,16.8),Color("efb987"))
	solid(Vector3(8.25,3.91,-11.5),Vector3(3.5,0.18,5),Color("efb987"))
	solid(Vector3(8.25,3.91,1.1),Vector3(3.5,0.18,3.4),Color("efb987"))
	solid(Vector3(0,6,-7),Vector3(0.2,4,14),PEACH)
	solid(Vector3(5,6,-14),Vector3(10,4,0.2),MINT)
	solid(Vector3(5.86,6,-5.7),Vector3(0.18,4,8),PEACH)
	solid(Vector3(2.16,6,0),Vector3(4.32,4,0.2),CREAM)
	solid(Vector3(8.72,6,0),Vector3(2.56,4,0.2),CREAM)
	for i in 20:
		art.box(Vector3(8,0.1+i*0.2,-1.2-i*0.4),Vector3(2.89,0.2,0.42),WOOD)
		art.box(Vector3(0.24+i*0.5,4.59,2.7),Vector3(0.09,1.17,0.09),WOOD)
	art.tube(Vector3(6.56,1,-1),Vector3(6.56,5,-9),0.084,WOOD)
	solid(Vector3(5,5.18,2.7),Vector3(10,0.14,0.15),WOOD)
	solid(Vector3(1.98,4.46,-5),Vector3(2.94,0.91,4.67),Color("b897ec"))
	art.ball(Vector3(1.98,5,-6.6),Vector3(1.18,0.22,0.69),CREAM)
	table(Vector3(2,4,-11.7),3,1.4,1,WOOD)
	spots["Wardrobe"] = Vector3(2,4,-11)
	sign_text(Vector3(2,5.6,-11.7),"SUMMER   /   GEAR",0.007)
	spots["TV"] = TV

func garage() -> void:
	for x in [12,26]:
		solid(Vector3(x,2.5,-6),Vector3(0.24,5,16),CREAM)
	solid(Vector3(19,2.5,-14),Vector3(14,5,0.22),MINT)
	for x in [14,24]:
		solid(Vector3(x,2.5,2),Vector3(4,5,0.23),CREAM)
		art.box(Vector3(x,0.56,2.12),Vector3(4,1.12,0.08),BRICK)
	roof(19,-6,5,14.5,16,ROOF)
	art.box(Vector3(19,0.012,-6),Vector3(14,0.04,16),Color("c6c6c9"))
	var door := Art.new()
	door.box(Vector3.ZERO,Vector3(6,4.96,0.25),Color("d99367"))
	for i in 6:
		door.box(Vector3(0,i*0.8-1.99,0.15),Vector3(5.94,0.064,0.06),WOOD)
	gate = door.make(self,DOOR+Vector3.UP*2.5)
	sign_text(Vector3(19,5.63,2.25),"KEEP OUT",0.016)
	spots["Garage"] = DOOR
	for i in 3:
		var p := Vector3(13.25+1.47*i,0,-12.84)
		table(p,1.45,1.68,1.16,WOOD)
		art.box(p+Vector3(0,1.87,0),Vector3(1.31,1.12,0.3),DARK)
		art.box(p+Vector3(0,1.87,0.18),Vector3(1.12,0.91,0.09),CYAN)
		for j in 5:
			art.box(p+Vector3(-0.14,1.58+j*0.13,0.24),Vector3(0.42+sin(j+i)*0.26,0.04,0.02),DARK)
	table(Vector3(13.24,0,-6.9),1.76,5.5,1.09,WOOD)
	for i in 7:
		var p := Vector3(13.35,1.13,-9+i*0.71)
		art.tube(p,p+Vector3.UP*0.57,0.27,CYAN if i%2==0 else GOLD,0.062)
		art.tube(p+Vector3.UP*0.57,p+Vector3.UP*0.8,0.064,GLASS)
	for i in 4:
		var p := Vector3(24.97,0,-8+i*1.25)
		art.tube(p,p+Vector3.UP*2.34,0.48,BRICK if i%2==0 else GOLD)
		art.tube(p+Vector3.UP*2.34,p+Vector3.UP*2.6,0.13,DARK)
	var rack := Art.new()
	rack.box(Vector3.ZERO,Vector3(4.45,3.68,0.36),WOOD)
	for i in 4:
		rack.box(Vector3(0,-1.6+0.91*i,0.24),Vector3(4.53,0.1,0.59),GOLD)
		for j in 7:
			var p := Vector3(-1.88+j*0.61,-1.53+i*0.91,0.34)
			rack.tube(p,p+Vector3.UP*0.54,0.063,DARK)
			rack.box(p+Vector3.UP*0.55,Vector3(0.37,0.17,0.13),CYAN if i+j==6 else CREAM)
	shelf = rack.make(self,Vector3(23,1.87,-13.23))
	spots["Shelf"] = LIFT
	spots["Shipyard"] = Vector3(18,0,-0.83)
	spots["Launch"] = Vector3(22.45,0,-3.4)
	spots["Tarp"] = Vector3(14,0,-2.6)
	for i in 4:
		art.tube(BAY+Vector3.UP*i*0.12,BAY+Vector3.UP*(i+1)*0.12,3.85-i*0.32,[DARK,CYAN,DARK,WOOD][i],-1,32)
	for p: Vector3 in [spots["Launch"],spots["Shipyard"]]:
		art.tube(p,p+Vector3.UP*1.23,0.28,DARK)
		art.box(p+Vector3.UP*1.32,Vector3(0.9,0.31,0.62),CYAN if p.x>21 else GOLD)
	sign_text(Vector3(18,1.93,-0.81),"SHIPYARD",0.007)
	sign_text(Vector3(22.45,1.94,-3.4),"LAUNCH",0.007)
	# Tunnel below the garage.
	art.box(Vector3(23,-12.2,-23),Vector3(11,0.4,28),DARK)
	for i in 8:
		for s in [-1,1]:
			art.box(Vector3(23+s*5,-9,-11-3.5*i),Vector3(0.45,6,3.51),Color("534278"))
			art.box(Vector3(23+s*4.71,-9,-11-3.5*i),Vector3(0.15,6,0.14),CYAN)
		art.box(Vector3(23,-6,-11-3.5*i),Vector3(10,0.2,3.51),DARK)
		art.box(Vector3(23,-6.13,-11-3.5*i),Vector3(10,0.12,0.1),CYAN)
	art.box(Vector3(23,-9,-36.9),Vector3(11,6,0.2),Color("543668"))
	art.tube(VAULT,VAULT+Vector3.UP*1.2,1.53,WOOD,1.16)
	art.tube(VAULT+Vector3.UP*1.43,VAULT+Vector3.UP*3,0.75,CYAN,0,6)
	spots["Vault"] = VAULT
	spots["Return lift"] = Vector3(23,-12,-11)
	sign_text(Vector3(23,-9,-12),"UP",0.012,PI)

func town() -> void:
	art.box(Vector3(0,-0.25,0),Vector3(430,0.48,430),GRASS)
	art.box(Vector3(0,0,25),Vector3(310,0.034,10),Color("646379"))
	art.box(Vector3(0,0,52),Vector3(67,0.064,43),Color("f4dab9"))
	art.box(Vector3(19,0,11),Vector3(8,0.035,18),CREAM)
	art.box(Vector3(2.5,0,10),Vector3(3,0.043,20),CREAM)
	for i in range(-60,60):
		art.box(Vector3(i*2.5,0.02,18.85),Vector3(2.47,0.08,2.25),Color("e2e0ed"))
		if i%2==0:
			art.box(Vector3(i*2.5,0.023,25),Vector3(2,0.02,0.14),GOLD)
	for i in 2:
		var drain := Vector3(-6+i*19,0.06,20.55)
		art.box(drain,Vector3(2.2,0.06,0.96),DARK)
		for j in 7:
			art.box(drain+Vector3(j*0.34-1.02,0.04,0),Vector3(0.06,0.09,0.96),Color("737181"))
		for s in [-1,1]:
			art.ball(drain+Vector3(0.34*s,0.09,0),Vector3(0.13,0.07,0.16),GOLD)
	spots["Drain"] = Vector3(13,0,20.5)
	art.tube(Vector3(14,0,8),Vector3(14,4,8),0.09,DARK)
	art.box(Vector3(14,4,8),Vector3(0.13,1.73,2.34),CREAM)
	for i in 12:
		var t := i*TAU/12
		var u := (i+1)*TAU/12
		var p := Vector3(14.63,3.63,8)
		art.tube(p+Vector3(cos(t),0,sin(t))*0.54,p+Vector3(cos(u),0,sin(u))*0.54,0.065,BRICK)
	var tree := Art.new()
	tree.tube(Vector3.ZERO,Vector3.UP*3.87,0.53,WOOD,0.29)
	for i in 5:
		tree.ball(Vector3(cos(1.6*i)*1.39,3.8+i*0.64,sin(1.6*i)*1.44),Vector3(2.55,2.7,2.63),Color(["43894f","469747","65b941","76ce48","9ae24e"][i]))
	tree.ball(Vector3(0.8,0.01,0.5),Vector3(3.2,0.028,2.8),Color("70c74c"))
	var places: Array[Transform3D] = []
	for i in 36:
		places.append(Transform3D(Basis.IDENTITY,Vector3(72*cos(i*TAU/36),0,32+63*sin(i*TAU/36))))
	for i in range(-4,5):
		if i==0: continue
		var x := 38.0*i+6
		solid(Vector3(x,2.5,-3),Vector3(18,5,14),[MINT,PEACH,CREAM][absi(i)%3])
		roof(x,-3,5,18.36,14,ROOF if i%2==0 else Color("53758a"))
		art.box(Vector3(x,1.61,4.15),Vector3(2.1,3.22,0.25),WOOD)
		for s in [-1,1]:
			window_at(Vector3(x+s*5.2,2.48,4.12))
			places.append(Transform3D(Basis.IDENTITY,Vector3(x+s*12,0,9)))
	for s in [-1,1]:
		for i in 28:
			art.box(Vector3(8+s*21,0.74,15-i),Vector3(0.17,1.45,0.81),CREAM)
		art.box(Vector3(8+s*21,0.9,1),Vector3(0.22,0.18,28),WOOD)
	tree.scatter(self,places)
	var tuft := Art.new()
	for i in 3:
		tuft.tri(Vector3(-0.1,0,0),Vector3(0.12,0,0),Vector3((i-1)*0.3,0.25+i*0.06,0.18),Color("479445"))
	places.clear()
	for i in 600:
		var x := sin(i*362.4)*95
		if absf(x-19)>4.2 and absf(x-2.5)>1.8:
			places.append(Transform3D(Basis.IDENTITY,Vector3(x,0,5+12*absf(cos(i*0.23)))))
	tuft.scatter(self,places)
	for i in 3:
		var p := Vector3(-22+i*22,0,75)
		solid(p+Vector3.UP*3.27,Vector3(18,6.54,12),[PEACH,CREAM,MINT][i])
		art.box(p+Vector3(0,6.55,0),Vector3(18.48,0.28,12.3),DARK)
		art.box(p+Vector3(0,2,-6.08),Vector3(14.8,3.87,0.21),GLASS)
		for j in 9:
			art.box(p+Vector3(-7.4+1.85*j,2,-6.23),Vector3(0.11,4,0.13),WOOD)
		sign_text(p+Vector3(0,5.32,-6.22),["PIE / CHART","MAYOR'S HALL","REC CENTER"][i],0.028,PI)
		for j in 14:
			art.box(p+Vector3(-7.15+j*1.1,4,-6.75),Vector3(1.1,0.22,1.83),CREAM if j%2==0 else BRICK)
	var bust := Art.new()
	bust.tube(Vector3.ZERO,Vector3.UP*1.44,2,DARK,1.61)
	bust.tube(Vector3.UP*1.44,Vector3.UP*4,1.46,GOLD,0.91)
	bust.ball(Vector3.UP*4.59,Vector3(1.04,1.4,1.13),GOLD)
	bust.tube(Vector3.UP*5.4,Vector3.UP*5.73,1.6,GOLD)
	statue = bust.make(self,PLAZA)
	spots["Reset"] = PLAZA+Vector3(3,0,0)
	# Badlands beyond the ring road.
	for i in 27:
		var p := Vector3(93+sin(i*2.1)*30,0,58+cos(i*3.7)*57)
		art.tube(p,p+Vector3.UP*(6+i%8),6,Color("ea9464"),3.5)
	art.box(Vector3(111,0,77),Vector3(104,0.043,102),Color("f8bd77"))

func build() -> void:
	residence()
	garage()
	town()
	art.make(self)
	art = null

func tick(dt: float) -> void:
	gate.position.y = move_toward(gate.position.y,7.7 if opened else 2.5,dt*6)
	gate.visible = gate.position.y<7.4
	shelf.position.x = move_toward(shelf.position.x,18.3 if revealed else 23.0,dt*4)
	statue.rotation.z = move_toward(statue.rotation.z,1.47 if wrecked else 0.0,dt*2.8)

func can_step(p: Vector3) -> bool:
	if p.y< -5:
		return p.x>18.6 and p.x<27.4 and p.z>-36 and p.z< -10
	if absf(p.x)>155 or absf(p.z)>135:
		return false
	if absf(p.z-2)<0.52 and absf(p.x-19)<3.4 and gate.position.y<4.7:
		return false
	if p.distance_to(BAY)<3.3:
		return false
	var body := AABB(p+Vector3(-0.29,0.12,-0.29),Vector3(0.58,1.89,0.58))
	for bounds in solids:
		if body.intersects(bounds):
			return false
	return true

func floor_at(p: Vector3) -> float:
	if p.y< -5: return -12
	if p.x>6.5 and p.x<9.7 and p.z<=-1 and p.z>=-9:
		return (-p.z-1)*0.5
	if p.y>3.6 and p.x>=0 and p.x<=10 and p.z>=-14 and p.z<=2.7:
		return 4
	return 0

func camera_limit(eye: Vector3, goal: Vector3) -> Vector3:
	var stop := goal
	# The lowest look pitch can put the boom underground even in an open yard.
	# Resolve the floor before the wall sweep so raising the boom cannot push it
	# back through a wall that was already tested.
	var ground := floor_at(Vector3(stop.x,eye.y,stop.z))
	stop.y = maxf(stop.y,ground+0.24)
	for bounds in solids:
		var hit: Variant = bounds.grow(0.1).intersects_segment(eye,stop)
		if hit!=null:
			stop = hit
	if is_instance_valid(gate) and gate.visible:
		var door_bounds := AABB(gate.position-Vector3(3.1,2.58,0.23),Vector3(6.2,5.16,0.46))
		var door: Variant = door_bounds.intersects_segment(eye,stop)
		if door!=null:
			stop = door
	if eye.y<0:
		stop = stop.clamp(Vector3(18.41,-11.9,-36.4),Vector3(27.59,-6.6,-10.2))
	return stop.move_toward(eye,0.16)

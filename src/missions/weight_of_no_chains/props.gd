extends Node3D
const Geometry := preload("res://art/geometry.gd")
const Island := preload("res://world/island.gd")
const STEEL := Color("282745")
const CORAL := Color("f45642")
const TEAL := Color("31c4b4")
const WHITE := Color("fff0c5")
const LIGHT := Color(0.28,1,0.89,0.09)
const BOOTH := Vector2(-100,24)
const GARAGE := Vector2(-75,43)
const KEY := Vector2(20,36)
const SENSOR := Vector2(20,28)
const BARGE := Vector2(-1,-112)
const BARREL := Vector2(68,96)
const BRIDGE := Vector2(50,-109)
const DINER := Vector2(0,-23)
const DROPS := [Vector2(-92,99),Vector2(0,99),Vector2(92,99)]
const GATES := [Vector2(-50,89),Vector2(50,89),Vector2(-29,0),Vector2(29,0)]
const ALLEYS := [Rect2(-142,42,182,10),Rect2(-115,66,30,25),Rect2(-145,91,287,13),Rect2(-86,12,9,40),Rect2(15,32,10,20)]
var gates: Array[MeshInstance3D] = []
var pads: Array[MeshInstance3D] = []
var boats: Array[MeshInstance3D] = []
var key: MeshInstance3D
var drone: MeshInstance3D
var monitor: MeshInstance3D
var eye: MeshInstance3D
var expired: MeshInstance3D
var counter: MeshInstance3D
var fire: MeshInstance3D
var mat: Material

func place(g: Geometry,p: Vector2,height := 0.0) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = g.build(mat)
	obj.position = Vector3(p.x,height,p.y)
	add_child(obj)
	return obj

func setup(material: Material) -> void:
	mat = material
	var m := Geometry.new()
	# Open-front booth with a bank of CRTs and scan lines.
	m.box(Vector3(0,0.56,0),Vector3(6,1.1,0.86),Island.WOOD)
	for x in [-2,0,2]:
		m.box(Vector3(x,1.82,0),Vector3(1.9,1.44,0.7),STEEL)
		m.box(Vector3(x,1.82,0.36),Vector3(1.5,1.16,0.05),TEAL)
		for j in 5:
			m.box(Vector3(x,1.37+j*0.21,0.41),Vector3(1.42,0.06,0.05),LIGHT)
		m.box(Vector3(x+0.38,1.8,0.46),Vector3(0.34,0.5,0.09),STEEL)
	for side in [-1,1]:
		m.box(Vector3(3*side,0.56,1.2),Vector3(0.64,1.1,2.3),CORAL)
	monitor = place(m,BOOTH+Vector2(0,-1.7))
	m = Geometry.new()
	m.box(Vector3(0,1.8,0),Vector3(9,3.6,5),TEAL)
	m.box(Vector3(0,1.5,2.52),Vector3(6,3,0.13),STEEL)
	for j in 3:
		m.box(Vector3(0,3.1+j*0.14,2.66),Vector3(7,0.08,0.18),LIGHT)
	m.box(Vector3(2,1.2,2.64),Vector3(1,1.6,0.14),CORAL)
	place(m,GARAGE-Vector2(0,4))
	m = Geometry.new()
	m.box(Vector3(0,0.43,0),Vector3(4.1,0.87,8),TEAL)
	m.box(Vector3(0,1.82,-0.8),Vector3(3.8,2.13,4.2),WHITE)
	m.box(Vector3(0,2,-0.8),Vector3(3.87,0.8,4.27),STEEL)
	m.box(Vector3(0,3,-0.8),Vector3(4.25,0.22,4.7),CORAL)
	for j in 5:
		m.box(Vector3(1.9,2.84,j-2.7),Vector3(0.32,0.29,0.33),LIGHT)
	place(m,Vector2(-4.32,-112))
	m = Geometry.new()
	m.box(Vector3(0,3,0),Vector3(1.35,0.56,0.68),STEEL)
	m.box(Vector3(0,2.7,0),Vector3(0.38,0.38,0.66),CORAL)
	for side in [-1,1]:
		m.box(Vector3(0.8*side,3.4,0),Vector3(1.05,0.09,0.27),WHITE)
	drone = place(m,Vector2(1.95,-122))
	m = Geometry.new()
	for x in [-4,4]:
		m.box(Vector3(x,1,0),Vector3(0.24,2,9),STEEL)
		for j in 9:
			m.box(Vector3(x,1,j-4),Vector3(0.33,2,0.1),WHITE)
	m.box(Vector3(0,0.44,0),Vector3(1.36,0.9,0.9),STEEL)
	place(m,KEY)
	m = Geometry.new()
	m.box(Vector3(0,1.51,0),Vector3(1.4,0.18,0.28),Color(1,0.71,0.08,0.1))
	m.box(Vector3(-0.58,1.51,0),Vector3(0.52,0.55,0.35),Island.YELLOW)
	key = place(m,KEY)
	m = Geometry.new()
	m.box(Vector3(0,0.58,0),Vector3(0.27,1.15,0.27),STEEL)
	m.box(Vector3(0,1.17,0),Vector3(1.55,0.92,0.86),WHITE)
	m.box(Vector3(0,1.16,0),Vector3(1.12,0.65,0.95),STEEL)
	m.box(Vector3(0,1.16,0),Vector3(0.53,0.45,1.04),Color(1,0.12,0.22,0.12))
	eye = place(m,SENSOR)
	m = Geometry.new()
	m.box(Vector3(0,0.64,0),Vector3(1.21,1.28,1.21),CORAL)
	for y in [0.22,1.15]:
		m.box(Vector3(0,y,0),Vector3(1.3,0.13,1.3),STEEL)
	place(m,BARREL)
	m = Geometry.new()
	m.box(Vector3(0,1.6,0),Vector3(1,1.4,1),Color(1,0.6,0.09,0.1),Basis.IDENTITY,Vector2(0.2,0.2))
	fire = place(m,BARREL)
	fire.visible = false
	for i in GATES.size():
		gates.append(barrier(GATES[i],i<2))
	expired = barrier(BRIDGE,true)
	for p: Vector2 in DROPS:
		m = Geometry.new()
		for angle in [0,PI/2]:
			m.box(Vector3(0,0.1,0),Vector3(1.55,0.12,11),Color(1,0.19,0.31,0.08),Basis(Vector3.UP,angle))
		pads.append(place(m,p))
	for side in [-1,1]:
		m = Geometry.new()
		m.box(Vector3(0,0.14,0),Vector3(2,0.8,5),STEEL,Basis.IDENTITY,Vector2(1.2,1.15))
		m.box(Vector3(0,0.9,0),Vector3(1.75,0.92,2.22),WHITE)
		m.box(Vector3(0,1.45,0),Vector3(1,0.23,0.5),Color(0.18,0.62,1,0.15))
		boats.append(place(m,Vector2(18*side,121)))
	_table()

func barrier(p: Vector2, across: bool) -> MeshInstance3D:
	var m := Geometry.new()
	m.box(Vector3(0,0.6,0),Vector3(8,1.18,0.91),Color("9a9291"),Basis.IDENTITY,Vector2(0.94,0.56))
	for i in 12:
		m.box(Vector3(-3.58+i*0.65,1.08,0),Vector3(0.65,0.45,0.88),CORAL if i%2 else WHITE)
	for side in [-1,1]:
		m.box(Vector3(side*3.7,1.46,0),Vector3(0.22,2.91,0.32),STEEL)
		m.box(Vector3(side*3.7,2.94,0),Vector3(0.43,0.34,0.48),Color(1,0.3,0.15,0.12))
	var obj := place(m,p)
	if not across:
		obj.rotation.y = PI/2
		obj.scale.x = 0.43
	return obj

func _table() -> void:
	var m := Geometry.new()
	m.box(Vector3(0,0.45,0),Vector3(4.8,0.93,1.6),Island.WOOD)
	m.box(Vector3(0,0.98,0),Vector3(1.95,0.06,1.18),WHITE)
	for j in 3:
		m.box(Vector3(0,1.03,0.3*j-0.4),Vector3(1.61,0.02,0.08),TEAL,Basis(Vector3.UP,0.27*j))
		m.box(Vector3(1.6,1.04+j*0.12,0),Vector3(0.73,0.1,0.73),Island.YELLOW)
	m.box(Vector3(2.15,1.01,0),Vector3(0.24,0.08,0.49),STEEL)
	for i in 4:
		m.box(Vector3(-1.8+i*0.21,1.03,0.35),Vector3(0.15,0.08,0.15),Island.YELLOW)
	counter = place(m,DINER)
	counter.visible = false

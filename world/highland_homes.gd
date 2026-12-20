extends RefCounted
const Geo := preload("res://art/geometry.gd")
const CREAM := Color("fbebc9")
const BLUE := Color("28526d")
const LIT := Color("ffd8898b")
const DARK := Color("343243")
const WOOD := Color("9c6042")
static var ROOFS := PackedColorArray([Color("389d9c"),Color("b64837"),Color("a05037"),Color("4c6066"),Color("c96751"),Color("4f655b"),Color("516589"),Color("a56d46"),Color("4dadae"),Color("a05f39")])
static var SIDING := PackedColorArray([Color("ffccc4"),Color("fff2c7"),Color("d0906d"),Color("e1cb9f"),Color("ffce99"),Color("9f6448"),Color("c3d6c3"),Color("bc8849"),Color("addbc8"),Color("e4ae7c")])
var g: Geo
var t: Transform3D

func box(x: float,y: float,z: float,w: float,h: float,d: float,c: Color,top := Vector2.ONE) -> void:
	g.box(t*Vector3(x,y,z),Vector3(w,h,d),c,t.basis,top)

func build(geo: Geo,row: Array,floor_y: float) -> void:
	var p: Vector2 = row[0]
	var d: Vector2 = row[1]
	var id: int = row[2]
	var seed_id: int = row[3]
	g = geo
	t = Transform3D(Basis(Vector3.UP,-d.angle()),Vector3(p.x,floor_y,p.y))
	var material: Color = SIDING[id].lerp(SIDING[seed_id%10],0.19+0.07*(seed_id%4))
	var roof: Color = ROOFS[id].lerp(ROOFS[(seed_id/11)%10],0.28)
	var timber := id in [5,7]
	var adobe := id in [2,9]
	var industrial := id in [3,6]
	var raised := id in [0,7,8]
	var floors := 1+int(seed_id%3==0)+int(id==0 and seed_id%2==0)
	var base := 1.18 if raised else 0.39
	var y := base+floors*3.13
	# Terraced foundations go down into the graded hillside.
	box(0,-2.62,0,14.2,5.31,11.4,Color("82726c"))
	if raised:
		for x in [-5.4,0,5.4]:
			for z in [-3.9,3.9]: box(x,0.61,z,0.42,1.22,0.42,WOOD)
	else: box(0,0.18,0,12.65,0.41,9.43,DARK)
	box(0,(base+y)*0.5,0,12,y-base,9,material)
	var door := float(seed_id%3-1)*3.76
	for i in floors:
		var h := base+3.13*i
		if timber:
			for j in 7: box(0,h+0.24+j*0.43,0,12.12,0.093,9.12,material.darkened(0.27))
		for x in [-3.76,0.0,3.76]:
			if i==0 and absf(door-x)<0.02:
				box(x,h+1.23,4.59,1.52,2.46,0.15,WOOD)
				box(x,h+1.79,4.7,1.19,0.88,0.12,BLUE)
				box(x+0.55,h+1.16,4.74,0.12,0.12,0.15,CREAM)
				continue
			box(x,h+1.61,0,2.37,1.66,9.18,CREAM)
			box(x,h+1.61,0,2.1,1.47,9.28,LIT if (seed_id+int(x)+i)%3==0 else BLUE)
			box(x,h+1.61,0,0.11,1.53,9.34,DARK)
			if seed_id%2: box(x,h+2.55,4.77,2.67,0.19,0.68,roof)
		for z in [-2.28,1.8]:
			box(0,h+1.61,z,12.18,1.38,1.72,BLUE)
			box(0,h+0.86,z,12.35,0.12,1.91,CREAM)
		if raised or i>0:
			box(0,h,5.12,12.84,0.21,1.75,CREAM)
			for x in [-5.8,-2.4,2.4,5.8]: box(x,h+1.48,5.7,0.16,3,0.16,WOOD)
			if i>0: box(0,h+1,5.78,12.27,0.10,0.14,roof)
	box(0,y,0.45,13.16,0.29,10.96,CREAM)
	if adobe:
		for side in [-1,1]:
			box(side*6.28,y+0.42,0.45,0.36,0.74,10.69,roof)
			box(0,y+0.42,0.45+5.17*side,12.43,0.74,0.36,roof)
		for j in 3: box(-4+j*4,y+0.35,-1,3.56,0.29,3.6,BLUE)
	elif industrial:
		for i in 3: box(i*4.3-4.3,y+0.83,0.3,4.31,1.55,10.36,roof,Vector2(0.28,0.94))
		box(-2,y+2,1,1.42,1.18,1.82,DARK)
		box(-2,y+2.66,1,1.52,0.18,1.92,CREAM)
	else:
		var pitch := (3.77 if timber else 1.96)+0.32*(seed_id%4)
		box(0,y+pitch*0.5,0.45,13.42,pitch,11.12,roof,Vector2(0.9,0.04) if seed_id%2 else Vector2(0.05,0.87))
		if timber:
			box(3.43,y+1.71,0,1.14,4.2,1.17,WOOD)
			box(3.43,y+3.92,0,1.34,0.25,1.38,CREAM)
	if not raised: box(door,base+2.71,5.1,3.27,0.26,1.67,roof)
	for i in range(5 if raised else 2):
		var h := base*(1.0-i/(5.0 if raised else 2.0))
		box(door,h/2,(6.14 if raised else 4.93)+i*0.34,2.53,h,0.43,WOOD if raised else CREAM)
	for side: int in [-1,1]:
		var x := side*5.52
		box(x,0.37,6.82,1.31,0.74,1.13,WOOD,Vector2(1.13,1.13))
		box(x,0.98,6.82,1.47,0.64,1.21,Color("53965a"),Vector2(0.63,0.61))
		for i in 3: box(x-0.42+i*0.42,1.31,6.82,0.26,0.23,0.24,Color("ffd05c") if side==1 else Color("ef7884"))
	if seed_id%4==0:
		box(-6.62,2.14,-3.15,0.96,0.84,1.34,CREAM)
		for i in 4: box(-7.12,1.91+i*0.15,-3.15,0.06,0.074,1,DARK)
	g = null

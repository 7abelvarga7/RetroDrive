extends RefCounted
# Bake the rider's local frames (head accessories inherit the head size)
# into the vehicle vertex palette. No per-part nodes or materials in play.
const Geo := preload("res://art/geometry.gd")
var geo: Geo

func build(g: Geo,id: String,paint: Color,trim: Color,pet: String,fur: Color) -> void:
	geo = g
	var board := id=="cat_board"
	var base := Transform3D(Basis(Vector3.UP,PI).scaled(Vector3(0.72,0.64,0.68)),Vector3(0,0.28,0))
	if board:
		geo.box(Vector3(0,0.29,0),Vector3(0.96,0.14,2.38),paint,Basis.IDENTITY,Vector2(1.05,0.93))
		geo.box(Vector3(0,0.37,0),Vector3(0.87,0.04,1.98),Color("2a253d"))
		for i: int in [-1,1]:
			geo.box(Vector3(0,0.393,i*0.84),Vector3(0.86,0.015,0.14),trim)
	else:
		geo.box(Vector3(0,0.29,0),Vector3(1.08,0.19,1.91),paint)
		geo.box(Vector3(0,0.50,-0.51),Vector3(0.64,0.43,0.13),Color("27223b"))
		geo.beam(Vector3(0,0.31,0.44),Vector3(0,0.69,0.24),0.067,trim)
		geo.box(Vector3(0,0.69,0.24),Vector3(0.43,0.064,0.09),Color("21203c"))
		if id=="cat_kart":
			geo.box(Vector3(0,0.45,0.74),Vector3(0.67,0.22,0.76),trim,Basis(Vector3.RIGHT,0.26),Vector2(0.65,0.75))
			for side: int in [-1,1]:
				geo.box(Vector3(side*0.62,0.42,0),Vector3(0.28,0.24,0.87),paint)
		else: _build_ride_body(base,id,paint,trim)
	var size := 0.53 if board else 0.55
	var rider := Transform3D(Basis(Vector3.UP,PI).scaled(Vector3.ONE*size),Vector3(0,0.38 if board else 0.23,0.02))
	if pet=="original_cat": _original_cat(rider,board,fur)
	else: _species(rider,board,pet,fur)

func _materials(color: Color) -> Dictionary:
	return {"fur":color,"light":color.lightened(0.3),"dark":color.darkened(0.3),
		"black":Color("24272c"),"white":Color("f4f0e6"),"pink":Color("ff92a7"),"orange":Color("f7a048")}

func _ride_box(parent: Transform3D,_part: String,at: Vector3,size: Vector3,paint: Color) -> void:
	geo.box(parent*at,size,paint,parent.basis)

func _box(parent: Transform3D,_part: String,at: Vector3,size: Vector3,m: Dictionary,role := "fur") -> Transform3D:
	geo.box(parent*at,size,m[role],parent.basis)
	return parent.translated_local(at).scaled_local(size)

func _wedge(parent: Transform3D,_part: String,at: Vector3,width: float,height: float,m: Dictionary,role := "fur") -> void:
	geo.box(parent*at,Vector3(width*1.65,height,width),m[role],parent.basis,Vector2(0.04,0.18))

func _round(parent: Transform3D,_part: String,at: Vector3,size: Vector3,m: Dictionary,role := "fur") -> Transform3D:
	var frame := parent.translated_local(at).scaled_local(size)
	var sections := []
	for i in 7:
		var theta := PI*(i/6.0-0.5)
		var ring := PackedVector3Array()
		for j in 10:
			var angle := TAU*j/10.0
			ring.append(frame*Vector3(cos(theta)*cos(angle),cos(theta)*sin(angle),sin(theta)))
		sections.append(ring)
	var colors := []
	colors.resize(10)
	colors.fill(m[role])
	geo.loft(sections,colors)
	return frame

func _tail(root: Transform3D, lift: float, z: float,
		m: Dictionary, kind: String) -> void:
	var pivot := root.translated_local(Vector3(0.30, lift + 0.70, z + 0.43))
	match kind:
		"none": pass
		"bushy":
			_box(pivot, "Tail", Vector3(0.10, 0.16, 0.36),
				Vector3(0.38, 0.35, 0.78), m)
			_wedge(pivot, "WhiteTailTip", Vector3(0.10, 0.16, 0.75),
				0.20, 0.33, m, "light")
		"striped":
			_box(pivot, "Tail", Vector3(0, 0.10, 0.36),
				Vector3(0.24, 0.24, 0.76), m)
			for i in range(3):
				_box(pivot, "TailRing%d" % i,
					Vector3(0, 0.10, 0.17 + float(i) * 0.22),
					Vector3(0.25, 0.25, 0.09), m, "black")
		"round":
			_box(pivot, "Tail", Vector3(0, 0.10, 0.17),
				Vector3(0.26, 0.26, 0.30), m, "light")
		"short":
			_box(pivot, "Tail", Vector3(0, 0.08, 0.17),
				Vector3(0.18, 0.20, 0.30), m)
		"flat":
			_box(pivot, "Tail", Vector3(0, 0.07, 0.19),
				Vector3(0.35, 0.10, 0.40), m, "light")
		_:
			_box(pivot, "Tail", Vector3(0, 0.11, 0.32),
				Vector3(0.17, 0.18, 0.64), m)

func _species(root: Transform3D, skateboard: bool, id: String,
		color: Color) -> void:
	var m := _materials(color)
	var lift := 0.22 if skateboard else 0.42
	var z := 0.17 if skateboard else 0.44
	var body_size := Vector3(0.68, 0.76, 0.80)
	var head_size := Vector3(0.76, 0.64, 0.68)
	var head_y := lift + 1.28
	var head_z := -0.28 if skateboard else 0.04
	match id:
		"dog": body_size = Vector3(0.72, 0.68, 0.94)
		"fox": body_size = Vector3(0.59, 0.68, 0.87)
		"rabbit":
			body_size = Vector3(0.56, 0.65, 0.69)
			head_size = Vector3(0.65, 0.60, 0.61)
		"raccoon": body_size = Vector3(0.73, 0.72, 0.89)
		"bear":
			body_size = Vector3(1.04, 0.91, 0.96)
			head_size = Vector3(0.94, 0.78, 0.83)
		"panda":
			body_size = Vector3(0.98, 0.90, 0.93)
			head_size = Vector3(0.90, 0.78, 0.79)
		"pig":
			body_size = Vector3(0.85, 0.79, 0.96)
			head_size = Vector3(0.84, 0.70, 0.79)
		"duck":
			body_size = Vector3(0.80, 0.68, 0.85)
			head_size = Vector3(0.65, 0.69, 0.65)
		"frog":
			body_size = Vector3(0.91, 0.55, 0.74)
			head_size = Vector3(1.05, 0.46, 0.79)
			head_y -= 0.18
		"capybara":
			body_size = Vector3(0.88, 0.64, 1.14)
			head_size = Vector3(0.80, 0.55, 0.99)
			head_y -= 0.16
			head_z -= 0.13
	_box(root, "CatBody", Vector3(0, lift + 0.70, z), body_size, m)
	if id not in ["frog", "capybara"]:
		_box(root, "Chest", Vector3(0, lift + 0.65, z - body_size.z * 0.52),
			Vector3(body_size.x * 0.57, 0.44, 0.055), m, "light")
	for side in [-1.0, 1.0]:
		var suffix := "Left" if side < 0.0 else "Right"
		var leg_role := "black" if id == "panda" else "fur"
		if skateboard:
			for rear in [false, true]:
				_box(root, ("LegRear" if rear else "LegFront") + suffix,
					Vector3(side * 0.24, 0.29, 0.57 if rear else -0.35),
					Vector3(0.20, 0.55, 0.22), m, leg_role)
		else:
			_box(root, "SteeringPaw" + suffix,
				Vector3(side * 0.24, 0.92, -0.26),
				Vector3(0.21, 0.20, 0.75), m, leg_role)
			_box(root, "HindPaw" + suffix,
				Vector3(side * 0.28, 0.43, 0.72),
				Vector3(0.23, 0.23, 0.35), m, leg_role)
	var head := _box(root, "CatHead", Vector3(0, head_y, head_z), head_size, m)
	for side in [-1.0, 1.0]:
		var suffix := "Left" if side < 0.0 else "Right"
		if id not in ["duck", "frog"]:
			_box(head, "Eye" + suffix, Vector3(side * 0.21, 0.06, -0.55),
				Vector3(0.12, 0.16, 0.06), m, "black")
		match id:
			"simple_cat":
				_wedge(head,"Ear",Vector3(side*0.33,0.70,0),0.31,0.72,m)
				_wedge(head,"Inner",Vector3(side*0.33,0.69,-0.10),0.17,0.40,m,"pink")
			"dog":
				_box(head, "DroopEar" + suffix,
					Vector3(side * 0.57, 0.12, 0),
					Vector3(0.28, 0.61, 0.28), m, "dark")
			"fox":
				_wedge(head, "PointEar" + suffix,
					Vector3(side * 0.35, 0.82, -0.09), 0.29, 1.12, m)
				_wedge(head, "EarInset" + suffix,
					Vector3(side * 0.35, 0.82, -0.19), 0.13, 0.64, m, "light")
			"rabbit":
				_wedge(head, "LongEar" + suffix,
					Vector3(side * 0.29, 1.13, -0.07), 0.20, 1.70, m)
				_wedge(head, "PinkEar" + suffix,
					Vector3(side * 0.29, 1.12, -0.18), 0.10, 1.19, m, "pink")
			"raccoon":
				_wedge(head, "MaskEar" + suffix,
					Vector3(side * 0.35, 0.58, -0.05), 0.23, 0.55, m, "dark")
				_box(head, "EyeMask" + suffix,
					Vector3(side * 0.22, 0.06, -0.53),
					Vector3(0.39, 0.30, 0.065), m, "black")
				_box(head, "MaskGlint" + suffix,
					Vector3(side * 0.22, 0.06, -0.60),
					Vector3(0.10, 0.10, 0.03), m, "white")
			"bear", "panda":
				_box(head, "SquareEar" + suffix,
					Vector3(side * 0.44, 0.49, -0.03),
					Vector3(0.30, 0.33, 0.23), m,
					"black" if id == "panda" else "dark")
				if id == "panda":
					_box(head, "PandaEyePatch" + suffix,
						Vector3(side * 0.22, 0.06, -0.54),
						Vector3(0.34, 0.36, 0.055), m, "black")
					_box(head, "PandaEye" + suffix,
						Vector3(side * 0.22, 0.06, -0.61),
						Vector3(0.08, 0.11, 0.03), m, "white")
			"pig":
				_wedge(head, "PigEar" + suffix,
					Vector3(side * 0.44, 0.47, -0.09), 0.29, 0.51, m)
			"capybara":
				_box(head, "TinyEar" + suffix,
					Vector3(side * 0.41, 0.39, 0.10),
					Vector3(0.20, 0.24, 0.22), m, "dark")
	match id:
		"simple_cat":
			_box(head,"Nose",Vector3(0,-0.13,-0.55),Vector3(0.13,0.10,0.09),m,"pink")
			_tail(root,lift,z,m,"straight")
		"dog":
			_box(head, "DogSnout", Vector3(0, -0.19, -0.71),
				Vector3(0.47, 0.30, 0.50), m, "light")
			_box(head, "DogNose", Vector3(0, -0.15, -0.98),
				Vector3(0.25, 0.14, 0.09), m, "black")
			_tail(root, lift, z, m, "straight")
		"fox":
			_wedge(head, "FoxMuzzle", Vector3(0, -0.24, -0.72),
				0.30, 0.44, m, "light")
			_box(head, "FoxNose", Vector3(0, -0.25, -0.85),
				Vector3(0.16, 0.10, 0.08), m, "black")
			_tail(root, lift, z, m, "bushy")
		"rabbit":
			_box(head, "RabbitNose", Vector3(0, -0.22, -0.58),
				Vector3(0.14, 0.13, 0.085), m, "pink")
			_box(head, "RabbitTeeth", Vector3(0, -0.34, -0.58),
				Vector3(0.23, 0.14, 0.075), m, "white")
			_tail(root, lift, z, m, "round")
		"raccoon":
			_box(head, "ShortMuzzle", Vector3(0, -0.21, -0.57),
				Vector3(0.31, 0.18, 0.19), m, "light")
			_tail(root, lift, z, m, "striped")
		"bear", "panda":
			_box(head, "BearMuzzle", Vector3(0, -0.22, -0.61),
				Vector3(0.40, 0.25, 0.28), m, "light")
			_box(head, "BearNose", Vector3(0, -0.16, -0.78),
				Vector3(0.19, 0.14, 0.075), m, "black")
			_tail(root, lift, z, m, "round")
		"pig":
			_box(head, "PigSnout", Vector3(0, -0.19, -0.72),
				Vector3(0.56, 0.35, 0.29), m, "pink")
			for side in [-1.0, 1.0]:
				_box(head, "Nostril" + ("Left" if side < 0.0 else "Right"),
					Vector3(side * 0.14, -0.19, -0.89),
					Vector3(0.09, 0.14, 0.03), m, "dark")
			_tail(root, lift, z, m, "short")
		"duck":
			_box(head, "DuckBill", Vector3(0, -0.20, -0.82),
				Vector3(0.61, 0.17, 0.57), m, "orange")
			for side in [-1.0, 1.0]:
				var name := "Left" if side < 0.0 else "Right"
				_box(head, "DuckEye" + name,
					Vector3(side * 0.23, 0.13, -0.55),
					Vector3(0.10, 0.13, 0.05), m, "black")
				_wedge(root, "Wing" + name,
					Vector3(side * 0.52, lift + 0.77, z),
					0.25, 0.61, m, "light")
			_tail(root, lift, z, m, "flat")
		"frog":
			for side in [-1.0, 1.0]:
				var name := "Left" if side < 0.0 else "Right"
				_box(head, "RaisedEye" + name,
					Vector3(side * 0.34, 0.55, -0.16),
					Vector3(0.28, 0.34, 0.28), m, "light")
				_box(head, "Pupil" + name,
					Vector3(side * 0.34, 0.55, -0.36),
					Vector3(0.11, 0.17, 0.05), m, "black")
			_box(head, "FrogMouth", Vector3(0, -0.25, -0.55),
				Vector3(0.80, 0.05, 0.07), m, "dark")
			_tail(root, lift, z, m, "none")
		"capybara":
			_box(head, "LongMuzzle", Vector3(0, -0.13, -0.80),
				Vector3(0.58, 0.37, 0.68), m)
			_box(head, "CapybaraNose", Vector3(0, -0.13, -1.16),
				Vector3(0.29, 0.13, 0.10), m, "dark")
			_tail(root, lift, z, m, "none")

func _original_cat(root: Transform3D, skateboard: bool,
		color: Color) -> void:
	# Earlier detailed sculpted low-poly design kept as a separate option.
	var m := _materials(color)
	var lift := 0.22 if skateboard else 0.42
	var z := 0.17 if skateboard else 0.44
	_round(root, "CatBody", Vector3(0, lift + 0.65, z),
		Vector3(0.43, 0.51, 0.61), m)
	_round(root, "Belly", Vector3(0, lift + 0.61, z - 0.29),
		Vector3(0.31, 0.40, 0.33), m, "light")
	_round(root, "BackMark", Vector3(0, lift + 0.96, z + 0.13),
		Vector3(0.31, 0.11, 0.32), m, "dark")
	for side in [-1.0, 1.0]:
		var suffix := "Left" if side < 0.0 else "Right"
		if skateboard:
			for rear in [false, true]:
				_round(root, ("RearPaw" if rear else "FrontPaw") + suffix,
					Vector3(side * 0.29, 0.25, 0.58 if rear else -0.34),
					Vector3(0.17, 0.24, 0.22), m)
		else:
			_box(root, "SteeringPaw" + suffix,
				Vector3(side * 0.23, 0.92, -0.26),
				Vector3(0.19, 0.20, 0.76), m)
			_round(root, "HindPaw" + suffix,
				Vector3(side * 0.30, 0.43, 0.71),
				Vector3(0.17, 0.15, 0.26), m)
	var head := _round(root, "CatHead",
		Vector3(0, lift + 1.23, -0.28 if skateboard else 0.0),
		Vector3(0.44, 0.40, 0.40), m)
	_round(head, "Chin", Vector3(0, -0.30, -0.35),
		Vector3(0.39, 0.23, 0.25), m, "light")
	for side in [-1.0, 1.0]:
		var suffix := "Left" if side < 0.0 else "Right"
		_wedge(head, "Ear" + suffix, Vector3(side * 0.61, 0.66, -0.05),
			0.28, 0.78, m)
		_wedge(head, "InnerEar" + suffix,
			Vector3(side * 0.61, 0.65, -0.20),
			0.12, 0.46, m, "pink")
		_round(head, "EyeWhite" + suffix,
			Vector3(side * 0.43, 0.08, -0.84),
			Vector3(0.16, 0.19, 0.09), m, "white")
		_round(head, "Iris" + suffix,
			Vector3(side * 0.43, 0.08, -0.99),
			Vector3(0.10, 0.14, 0.05), m, "dark")
		_round(head, "Glint" + suffix,
			Vector3(side * 0.40, 0.16, -1.06),
			Vector3(0.04, 0.05, 0.025), m, "white")
		_round(head, "Muzzle" + suffix,
			Vector3(side * 0.29, -0.36, -0.83),
			Vector3(0.22, 0.15, 0.19), m, "light")
		for i in range(2):
			_box(head, "Whisker%s%d" % [suffix, i],
				Vector3(side * 0.85, -0.31 + float(i) * 0.12, -0.85),
				Vector3(0.45, 0.016, 0.025), m, "light")
	_round(head, "Nose", Vector3(0, -0.25, -1.09),
		Vector3(0.10, 0.08, 0.065), m, "pink")
	var pivot := root.translated_local(Vector3(0.32, lift + 0.64, z + 0.42))
	for i in range(4):
		_round(pivot, "TailSegment%d" % i,
			Vector3(0.09 * float(i), 0.13 * float(i), 0.15 + float(i) * 0.20),
			Vector3(0.13, 0.15, 0.21), m, "dark" if i % 2 else "fur")

# New seated rides retain the tested kart wheelbase, steering position and
# collision envelope. Bodywork is visual only; all animals fit the same seat.
func _build_ride_body(root: Transform3D, id: String, paint: Color, trim: Color) -> void:
	var body := root
	var dark := Color("30383d")
	var metal := Color("a2aeb3")
	var red := Color("c8403e")
	_ride_box(body, "FrontCrossmember", Vector3(0, 0.04, -1.22), Vector3(1.30, 0.15, 0.17), dark)
	_ride_box(body, "RearCrossmember", Vector3(0, 0.04, 1.22), Vector3(1.30, 0.15, 0.17), dark)
	match id:
		"animal_formula":
			_ride_box(body, "TaperedNose", Vector3(0, 0.15, -0.91), Vector3(0.48, 0.24, 0.66), paint)
			_ride_box(body, "FrontWing", Vector3(0, 0.04, -1.27), Vector3(1.42, 0.08, 0.21), trim)
			_ride_box(body, "RearWing", Vector3(0, 0.50, 1.08), Vector3(1.30, 0.09, 0.26), trim)
			for side in [-1.0, 1.0]:
				_ride_box(body, "WingPost", Vector3(side * 0.42, 0.29, 1.08), Vector3(0.07, 0.39, 0.10), dark)
				_ride_box(body, "AeroPod", Vector3(side * 0.58, 0.13, 0.02), Vector3(0.27, 0.26, 1.00), paint)
		"animal_buggy":
			_ride_box(body, "ShortHood", Vector3(0, 0.17, -0.91), Vector3(0.81, 0.28, 0.55), paint)
			for side in [-1.0, 1.0]:
				_ride_box(body, "CagePost", Vector3(side * 0.64, 0.43, 0.87), Vector3(0.08, 0.82, 0.08), metal)
				_ride_box(body, "SideRail", Vector3(side * 0.66, 0.20, 0.02), Vector3(0.10, 0.10, 1.53), metal)
			_ride_box(body, "CageCrossbar", Vector3(0, 0.83, 0.87), Vector3(1.36, 0.08, 0.08), metal)
		"animal_roadster":
			_ride_box(body, "LongHood", Vector3(0, 0.22, -0.88), Vector3(1.10, 0.32, 0.72), paint)
			_ride_box(body, "RearDeck", Vector3(0, 0.18, 1.06), Vector3(1.16, 0.28, 0.36), paint)
			for side in [-1.0, 1.0]:
				_ride_box(body, "Door", Vector3(side * 0.58, 0.25, 0.21), Vector3(0.16, 0.39, 1.05), paint)
				_ride_box(body, "ChromeSill", Vector3(side * 0.67, 0.08, 0.21), Vector3(0.06, 0.06, 1.08), metal)
		"animal_pickup":
			_ride_box(body, "TruckHood", Vector3(0, 0.26, -0.90), Vector3(1.18, 0.40, 0.64), paint)
			_ride_box(body, "CargoBed", Vector3(0, 0.16, 1.02), Vector3(1.18, 0.13, 0.49), metal)
			_ride_box(body, "Tailgate", Vector3(0, 0.34, 1.25), Vector3(1.19, 0.30, 0.10), paint)
			for side in [-1.0, 1.0]:
				_ride_box(body, "BedWall", Vector3(side * 0.57, 0.34, 0.99), Vector3(0.13, 0.30, 0.53), paint)
		"animal_crawler":
			_ride_box(body, "TrailHood", Vector3(0, 0.27, -0.86), Vector3(0.90, 0.44, 0.72), paint)
			_ride_box(body, "Winch", Vector3(0, 0.19, -1.25), Vector3(0.44, 0.19, 0.16), metal)
			for side in [-1.0, 1.0]:
				_ride_box(body, "RockSlider", Vector3(side * 0.64, 0.08, 0.0), Vector3(0.14, 0.11, 1.55), dark)
				_ride_box(body, "Fender", Vector3(side * 0.59, 0.31, -0.86), Vector3(0.23, 0.12, 0.58), trim)
		"animal_bumper":
			_ride_box(body, "FrontShell", Vector3(0, 0.23, -0.89), Vector3(1.24, 0.36, 0.56), paint)
			_ride_box(body, "RearShell", Vector3(0, 0.20, 1.05), Vector3(1.24, 0.32, 0.38), paint)
			for side in [-1.0, 1.0]:
				_ride_box(body, "RubberSide", Vector3(side * 0.66, 0.10, 0), Vector3(0.15, 0.18, 2.35), dark)
			_ride_box(body, "AntennaBase", Vector3(0, 0.36, 1.03), Vector3(0.23, 0.15, 0.20), trim)
		"animal_hotrod":
			_ride_box(body, "NarrowHood", Vector3(0, 0.19, -0.91), Vector3(0.61, 0.30, 0.70), paint)
			_ride_box(body, "EngineBlock", Vector3(0, 0.42, -0.96), Vector3(0.44, 0.22, 0.39), metal)
			for side in [-1.0, 1.0]:
				_ride_box(body, "ExhaustBank", Vector3(side * 0.52, 0.18, -0.25), Vector3(0.12, 0.13, 0.83), metal)
				_ride_box(body, "RearHaunch", Vector3(side * 0.56, 0.28, 0.95), Vector3(0.22, 0.30, 0.51), paint)
		"animal_tractor":
			_ride_box(body, "EngineCover", Vector3(0, 0.30, -0.90), Vector3(0.65, 0.51, 0.67), paint)
			_ride_box(body, "Radiator", Vector3(0, 0.30, -1.25), Vector3(0.52, 0.37, 0.06), dark)
			_ride_box(body, "ExhaustStack", Vector3(0.26, 0.55, -0.93), Vector3(0.10, 0.36, 0.10), metal)
			for side in [-1.0, 1.0]:
				_ride_box(body, "RearMudguard", Vector3(side * 0.59, 0.35, 0.91), Vector3(0.28, 0.10, 0.56), trim)
		"animal_soapbox":
			_ride_box(body, "WoodNose", Vector3(0, 0.18, -0.91), Vector3(0.73, 0.28, 0.61), paint)
			for side in [-1.0, 1.0]:
				_ride_box(body, "WoodSide", Vector3(side * 0.57, 0.18, 0.05), Vector3(0.14, 0.30, 1.72), paint)
				_ride_box(body, "WoodBrace", Vector3(side * 0.65, 0.20, 0.35), Vector3(0.05, 0.29, 0.12), trim)
			_ride_box(body, "NumberPanel", Vector3(0, 0.34, -0.91), Vector3(0.31, 0.04, 0.29), trim)
		"animal_patrol":
			_ride_box(body, "PatrolHood", Vector3(0, 0.23, -0.88), Vector3(1.12, 0.37, 0.64), paint)
			for side in [-1.0, 1.0]:
				_ride_box(body, "PatrolPanel", Vector3(side * 0.59, 0.21, 0.15), Vector3(0.16, 0.31, 1.13), trim)
				_ride_box(body, "BeaconPost", Vector3(side * 0.57, 0.42, 0.90), Vector3(0.08, 0.72, 0.08), metal)
			_ride_box(body, "BeaconBar", Vector3(0, 0.78, 0.90), Vector3(1.22, 0.10, 0.14), dark)
			_ride_box(body, "BlueBeacon", Vector3(-0.38, 0.87, 0.90), Vector3(0.33, 0.10, 0.14), paint)
			_ride_box(body, "RedBeacon", Vector3(0.38, 0.87, 0.90), Vector3(0.33, 0.10, 0.14), red)
	# Dark housings sit behind the shared emissive lenses, avoiding overlapping lit surfaces.
	for side in [-1.0, 1.0]:
		_ride_box(body, "FrontLampHousing", Vector3(side * 0.52, 0.14, -1.28), Vector3(0.24, 0.13, 0.06), dark)
		_ride_box(body, "RearLampHousing", Vector3(side * 0.52, 0.14, 1.23), Vector3(0.24, 0.13, 0.06), dark)

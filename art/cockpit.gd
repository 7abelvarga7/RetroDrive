extends Node3D
# Local -Z is the windscreen. Keep the cabin independent of the view
# rotation so looking over a shoulder reveals the door, not a fixed overlay.
const Geo := preload("res://art/geometry.gd")
const INK := Color("18162d")
const SLATE := Color("37374e")
const STEEL := Color("858594")
const CYAN := Color(0.30,0.94,0.85,0.43)
const AMBER := Color(1.0,0.66,0.24,0.46)
const DIAL := Vector3(0,-0.25,-0.748)
var seat := Vector3.ZERO
var shell := MeshInstance3D.new()
var wheel := MeshInstance3D.new()
var needle := MeshInstance3D.new()
var bars := false
var train := false
var steering := 0.0

func _init() -> void:
	for part in [shell,wheel,needle]:
		add_child(part)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _exit_tree() -> void:
	if DisplayServer.get_name()=="headless":
		for part in [shell,wheel,needle]:
			var old: Mesh = part.mesh
			if old: part.mesh = null

func prepare(g: Node) -> void:
	var geo := Geo.new()
	var control := Geo.new()
	var car: Node = g.riding
	var mat: Material = g.fleet.material
	train = g.stream.aboard
	bars = not train and (car.category=="bike" or car.kind in ["jetski","atv"])
	var formula: bool = not train and car.kind=="formula"
	var air: bool = not train and car.flying
	var boat: bool = not train and car.category=="boat"
	var bus: bool = not train and car.kind in ["metro","bus"]
	var paint: Color = Color("2fa5a2") if train else g.fleet.paint(car.kind,car.tint)
	var width := 1.23
	var left := -1.23
	var right := 1.23
	steering = 0
	if not train:
		var spec: Array = g.Fleet.SPECS[car.kind]
		width = spec[0]*0.47
		var offset := 0.0 if bars or boat or air or formula else minf(0.4,width*0.4)
		var height := clampf(spec[2]*0.8,1.03,2.1)
		if formula: height = 0.92
		if bars: height = 1.35
		if boat: height = clampf(spec[2]*0.91,1.05,2.35)
		var along := 0.24 if air or boat else -0.10
		if bus: along = spec[1]*0.5-1.25
		seat = Vector3(offset,height,along)
		left = -width+offset
		right = width+offset
	var mid := (left+right)*0.5
	if formula:
		# Central open cockpit, mirrors, front uprights and an LED shift strip.
		geo.box(Vector3(0,-0.4,-0.62),Vector3(0.76,0.32,0.6),INK)
		geo.box(Vector3(0,-0.47,-1.47),Vector3(0.26,0.17,1.66),paint,Basis(Vector3.RIGHT,-0.14))
		for side: int in [-1,1]:
			geo.box(Vector3(side*0.389,-0.36,-0.23),Vector3(0.12,0.32,1.52),paint)
			geo.beam(Vector3(side*0.33,-0.28,-0.81),Vector3(side*0.63,-0.16,-0.92),0.035,INK)
			geo.box(Vector3(side*0.63,-0.115,-0.93),Vector3(0.22,0.11,0.089),paint)
			geo.box(Vector3(side*0.63,-0.115,-0.88),Vector3(0.198,0.085,0.018),SLATE)
			geo.beam(Vector3(side*0.16,-0.43,-1.29),Vector3(side*0.84,-0.55,-1.71),0.047,INK)
			for j in 12:
				var a := Vector2.from_angle(j*TAU/12)*0.324
				var b := Vector2.from_angle((j+1)*TAU/12)*0.324
				var p := Vector3(side*0.86,a.x-0.56,a.y-1.71)
				var q := Vector3(side*0.86,b.x-0.56,b.y-1.71)
				geo.box((p+q)*0.5,Vector3(0.28,0.051,p.distance_to(q)+0.01),INK,Basis(Vector3.RIGHT,j*TAU/12+PI/12))
		for j in 13:
			geo.box(Vector3((j-6)*0.022,-0.14,-0.79),Vector3(0.016,0.012,0.013),CYAN if j<9 else AMBER)
	elif not bars:
		var open: bool = boat or (not train and car.kind in ["roadster","sunliner","convertible","coral","vela","buggy"])
		geo.box(Vector3(mid,-0.54,-0.79),Vector3(width*2,0.49,0.51),SLATE)
		geo.box(Vector3(mid,-0.293,-0.84),Vector3(width*2,0.047,0.65),INK)
		geo.box(Vector3(mid,-0.333,-0.522),Vector3(width*2,0.019,0.021),paint)
		geo.box(Vector3(mid,-0.89,0),Vector3(width*2,0.13,3.6),INK)
		for x: float in [left,right]:
			geo.box(Vector3(x,-0.51,0),Vector3(0.08,0.61,2.23),INK)
			geo.box(Vector3(x,-0.20,0),Vector3(0.096,0.031,2.25),paint)
			if not open or not boat:
				geo.beam(Vector3(x,-0.27,-1.04),Vector3(x*0.91,0.35,-0.59),0.071,SLATE)
			if not open:
				geo.box(Vector3(x,0,0.53),Vector3(0.10,0.89,0.125),SLATE)
		if not open:
			geo.box(Vector3(mid,0.365,0.31),Vector3(width*2,0.07,1.87),INK)
			geo.box(Vector3(mid,0.316,-0.59),Vector3(width*2,0.035,0.09),SLATE)
		if train or bus:
			for j in 13:
				geo.box(Vector3(-0.45+j*0.075,-0.24,-0.95),Vector3(0.048,0.025,0.032),AMBER if j%4==0 else CYAN)
		else:
			var length := 1.56 if boat else minf(1.25,car.half_axis+car.radius-1.02)
			geo.box(Vector3(mid,-0.412,-1.03-length*0.5),Vector3(width*1.9,0.12,length),paint,Basis(Vector3.RIGHT,-0.12),Vector2(0.94,1))
			for side: float in [-1,1]:
				geo.box(Vector3(mid+side*width*0.7,-0.346,-1.03-length*0.5),Vector3(0.024,0.009,length),paint.lightened(0.3),Basis(Vector3.RIGHT,-0.12))
		for x: float in [-0.323,0.323]:
			geo.box(Vector3(x,-0.36,-0.506),Vector3(0.185,0.087,0.012),INK)
			for j in 4:
				geo.box(Vector3(x,-0.333-j*0.018,-0.496),Vector3(0.158,0.007,0.009),STEEL)
		for i in 6:
			geo.box(Vector3(0.23+i*0.036,-0.434,-0.51),Vector3(0.023,0.013,0.016),AMBER if i==0 else CYAN)
		if air:
			for x: float in [-0.28,0.28]:
				geo.box(Vector3(x,-0.235,-0.822),Vector3(0.18,0.155,0.051),INK)
				for i in 5:
					geo.box(Vector3(x,-0.20-i*0.02,-0.793),Vector3(0.096 if i==2 else 0.048,0.005,0.008),CYAN)
	# Inset speedometer with a live needle and a warm redline.
	geo.box(DIAL-Vector3(0,0,0.043),Vector3(0.39,0.196,0.077),INK,Basis.IDENTITY,Vector2(0.74,1))
	for j in 23:
		var angle := 2.24-j*4.48/22
		var rot := Basis(Vector3.BACK,angle)
		geo.box(DIAL+rot.y*0.078,Vector3(0.006,0.017 if j%2==0 else 0.009,0.006),AMBER if j>17 else CYAN,rot)
	var hand := Geo.new()
	hand.box(Vector3(0,0.032,0),Vector3(0.006,0.074,0.008),Color(1,0.23,0.16,0.34))
	hand.box(Vector3.ZERO,Vector3(0.021,0.021,0.011),STEEL)
	needle.position = DIAL+Vector3.BACK*0.012
	needle.mesh = hand.build(mat)
	wheel.visible = not train
	if bars:
		wheel.position = Vector3(0,-0.336,-0.64)
		control.box(Vector3(0,-0.122,0),Vector3(0.29,0.26,0.45),paint,Basis.IDENTITY,Vector2(0.68,0.7))
		for side: float in [-1,1]:
			control.beam(Vector3.ZERO,Vector3(side*0.32,0.083,0.061),0.03,STEEL)
			control.box(Vector3(side*0.37,0.083,0.061),Vector3(0.153,0.048,0.054),INK)
			control.box(Vector3(side*0.285,0.087,0.061),Vector3(0.035,0.063,0.066),paint)
	elif not train:
		wheel.position = Vector3(0,-0.343,-0.518)
		for j in 24:
			var a := Vector2.from_angle(j*TAU/24)*0.169
			var b := Vector2.from_angle((j+1)*TAU/24)*0.169
			control.beam(Vector3(a.x,a.y,0),Vector3(b.x,b.y,0),0.027,STEEL if j in [5,6] else INK)
		for angle: float in [0.0,PI,-PI/2]:
			control.beam(Vector3.ZERO,Vector3(cos(angle),sin(angle),0)*0.16,0.032,SLATE)
		control.box(Vector3.ZERO,Vector3(0.145,0.081,0.043),INK)
		control.box(Vector3(0,0,0.023),Vector3(0.055,0.013,0.005),paint)
	if not train: wheel.mesh = control.build(mat)
	shell.mesh = geo.build(mat)

func tick(g: Node,dt: float) -> void:
	var speed: float = g.stream.rail_speed if train else g.riding.velocity.length()
	var limit: float = 12.0 if train else g.riding.speed_limit
	if not train and g.riding.dynamics: limit = g.riding.dynamics.top
	needle.rotation.z = lerpf(2.24,-2.24,clampf(speed/limit,0,1))
	if train: return
	var demand: float = g.riding.steering_input if g.riding.dynamics else g._motion(true).x
	steering = lerpf(steering,demand,1.0-exp(-dt*12))
	wheel.rotation = Vector3(0,-steering*0.23,0) if bars else Vector3(-0.2,0,-steering*1.85)

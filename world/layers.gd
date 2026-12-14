extends Node3D
const Regions := preload("res://world/regions.gd")
const Geometry := preload("res://art/geometry.gd")
const ROOFS := Regions.ROOFS
var roof := Vector2.INF
var bridge := MeshInstance3D.new()
var proxies := {}
var props: Array[MeshInstance3D] = []
var sprays: Array[Dictionary] = []
var passing: Array[MeshInstance3D] = []
var reef := MeshInstance3D.new()
var lift := 0.0
var tall := false
var zoom := 15.0

func setup(g: Node) -> void:
	var geo := Geometry.new()
	geo.box(Vector3(10,0,0),Vector3(20,0.32,16),Regions.ROAD)
	for z in [-7.9,7.9]: geo.box(Vector3(10,0.55,z),Vector3(20,0.9,0.22),Regions.LEMON)
	bridge.mesh = geo.build(g.street_material)
	bridge.position = Vector3(278,0.25,0)
	add_child(bridge)
	for id in ["coastguard","speedboat","prop","jet"]:
		if id in ["speedboat","coastguard"]:
			var boat: Node = g.spawn(id,Vector2(-200 if id=="speedboat" else 200,143 if id=="speedboat" else 155),PI/2,2)
			boat.pilot = "ferry"
			continue
		var node := MeshInstance3D.new()
		node.mesh = g.fleet.model(id,2)
		passing.append(node)
		add_child(node)
	for key: Vector2i in g.stream.regions.shapes:
		geo = Geometry.new()
		for part: Array in g.stream.regions.shapes[key]:
			if part[1].y>5 or part[1].z>=100 or part[1].x>=100:
				geo.box(part[0],part[1],part[2].darkened(0.2))
				if part[1].y>12:
					geo.box(part[0]+Vector3.UP*part[1].y/2,Vector3(5,1,4),Regions.LIT)
		if geo.points.is_empty(): continue
		var node := MeshInstance3D.new()
		node.mesh = geo.build(g.street_material)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		node.hide()
		proxies[key] = node
	geo = Geometry.new()
	for p: Vector2 in g.motor_pool.WRECKS:
		for i in 70:
			var pos: Vector3 = g.ground(p+Vector2.from_angle(i*4.2)*(4+i%24))
			geo.box(pos,Vector3(0.9,0.9+i%4*0.37,1),[Regions.LIT,Regions.TEAL,Regions.VIOLET][i%3],Basis(Vector3.BACK,0.36),Vector2(0.28,0.4))
		var hull: Vector3 = g.ground(p+Vector2(5,-3))
		for i in 9:
			var w := 3.2-absf(i-4)*0.46
			geo.box(hull+Vector3(0,0.34,i-4),Vector3(w,0.8,0.94),Color("9a5b49"),Basis(Vector3.BACK,0.23),Vector2(1.28,1))
		geo.box(hull+Vector3(0,1.15,-2),Vector3(2,1.4,2),Color("37827a"))
		geo.beam(hull,hull+Vector3(2,4,1),0.14,Regions.CONCRETE)
	reef.position.y = -4.8
	reef.mesh = geo.build(g.street_material)
	add_child(reef)
	reef.hide()
	for i in 48:
		var p := Vector2(-140+12*(i%24),-8.9 if i<24 else 8.9)
		if i>=24:
			p.x += 630
			if Regions.streets.on_grid(p,0.5): continue
		var node := MeshInstance3D.new()
		geo = Geometry.new()
		var h: float = [1.0,4.3,1.3,1.1][i%4]
		geo.box(Vector3.UP*h/2,Vector3(0.18,h,0.18),Regions.GLASS)
		geo.box(Vector3.UP*h,Vector3(0.56,0.46,0.52),[Color("e44942"),Regions.LEMON,Regions.TEAL,Regions.GLASS][i%4])
		node.mesh = geo.build(g.street_material)
		node.position = g.ground(p)
		props.append(node)
		add_child(node)

func access(g: Node) -> bool:
	if g.riding: return false
	if roof.is_finite():
		g.pos = roof+Vector2(0,14)
		roof = Vector2.INF
		return true
	for p: Vector2 in ROOFS:
		if g.pos.distance_to(p+Vector2(0,14))<4:
			roof = p
			g.pos = p
			return true
	return false

func update(g: Node,dt: float) -> void:
	var t: float = g.clock
	var flying: bool = g.riding!=null and g.riding.flying and g.riding.altitude>9
	var was_tall := tall
	tall = flying or roof.is_finite()
	var speed: float = g.riding.velocity.length() if g.riding and not g.riding.flying else 0.0
	var desired := 10.0-0.95*smoothstep(10,32,speed)
	zoom = 2.0 if tall else (lerpf(clampf(zoom,9.05,10.0),desired,1-exp(-dt*3.5)) if g.riding else 15.0)
	project(g)
	if tall or was_tall:
		for key: Vector2i in proxies:
			proxies[key].visible = tall and not g.stream.active.has(key) and Vector2(key-g.stream.center).length()<4
	reef.visible = g.motor_pool.depth>1.4
	var near: bool = absf(g.pos.x-288)<16 and absf(g.pos.y)<10
	lift = move_toward(lift,1.12 if fmod(t,70)>56 and not near else 0.0,dt*0.74)
	bridge.rotation.z = lift
	for i in passing.size():
		var x := fmod(t*(7+i*5)+i*128,450)-225
		passing[i].position = Vector3(x,26,sin(t*0.13+i)*110)
		passing[i].rotation.y = PI/2
	if g.riding and g.riding.altitude<1 and g.riding.velocity.length()>6:
		for i in props.size():
			var node := props[i]
			if node.visible and node.position.distance_to(g.riding.position)<2.5:
				node.hide()
				g.audio.play("impact")
				g.effects.puff(node.position+Vector3.UP,Regions.LEMON,0.74)
				if i%4==0: g.audio.play("geyser",-11)
				if i%4==0: sprays.append({"p":node.position,"life":4.0})
	for i in range(sprays.size()-1,-1,-1):
		var spray := sprays[i]
		spray.life -= dt
		if fmod(spray.life,0.06)<dt:
			g.effects.particle(g.effects.cube(Color("86dfff")),spray.p,Vector3(randf_range(-1,1),10,randf_range(-1,1)),1.3,true,Vector3(0.18,0.62,0.18))
		if spray.life<=0: sprays.remove_at(i)

func project(g: Node) -> void:
	if g.view.active: return
	g.camera.size = 360/zoom
	g.camera.far = 720 if tall else 180
	g.ink.set_shader_parameter("range_z",g.camera.far-0.1)
	g.ink.set_shader_parameter("pixel_world",1.0/zoom)

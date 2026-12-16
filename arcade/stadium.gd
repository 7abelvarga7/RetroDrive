extends Node3D
const Match := preload("res://arcade/round.gd")
const Kit := preload("res://arcade/workshop.gd")
const Venue := preload("res://arcade/venue.gd")
const Geo := Kit.Geo
const Car := Match.Car
const Orb := Match.Orb
var cam := Camera3D.new()
var paint := ShaderMaterial.new()
var runner: MeshInstance3D
var opponent: MeshInstance3D
var orbs: Array[MeshInstance3D] = []
var spots: Array[MeshInstance3D] = []
var prediction: MeshInstance3D
var marks: Array[MeshInstance3D] = []
var pads: Array[MeshInstance3D] = []
var jets: Array[MeshInstance3D] = []
var shade: Array[MeshInstance3D] = []
var flashes: Array[MeshInstance3D] = []
var streaks: Array[MeshInstance3D] = []
var history: Array[PackedVector3Array] = []
var counter := 0
var scene_time := 0.0
var smooth_yaw := 0.0
var pan := Vector2.ZERO
var snap := true
var forward := Vector3.FORWARD
var tag: MeshInstance3D
var target: MeshInstance3D
var ball_mesh := {}
var match_data: Match
var focus := Vector3.ZERO

func piece(mesh: Mesh,parent: Node3D = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func setup(g: Node,r: Match) -> void:
	match_data = r
	paint.shader = preload("res://art/toon.gdshader")
	paint.set_shader_parameter("night",0.42)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(Venue.SKY[r.mode])
	cam.environment = env
	cam.set_perspective(68,0.08,128)
	add_child(cam)
	cam.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-56,24,0)
	light.light_energy = 1.13
	add_child(light)
	var quad := QuadMesh.new()
	quad.size = Vector2(2,2)
	var screen := ShaderMaterial.new()
	screen.shader = g.ink.shader
	screen.render_priority = 100
	screen.set_shader_parameter("perspective",true)
	screen.set_shader_parameter("haze",Vector3(0.65 if r.mode in [3,5,7,8] else 0.08,0.79 if r.mode in [1,4] else 0,0))
	quad.material = screen
	var ink := piece(quad,cam)
	ink.position.z = -1
	ink.extra_cull_margin = 200
	piece(Venue.new().make(r,paint))
	runner = _car(g,r.player,false)
	if r.bot: opponent = _car(g,r.bot,true)
	var geo := Geo.new()
	Kit.ring(geo,Vector3.ZERO,Vector3.RIGHT,Vector3.BACK,1,0.078,Kit.lit(Kit.ICE),24,true)
	var mesh := geo.build(paint)
	for b in r.balls:
		orbs.append(piece(_ball_mesh(b.kind)))
		spots.append(piece(mesh))
	geo = Geo.new()
	for i in 4:
		var rot := Basis(Vector3.UP,PI*0.5*i)
		geo.beam(rot.x*1.6,rot.x*2.35,0.12,Kit.lit(Kit.ICE))
		geo.beam(rot.x*1.6-rot.z*0.27,rot.x*1.6+rot.z*0.27,0.12,Kit.lit(Kit.ICE))
	prediction = piece(geo.build(paint))
	geo = Geo.new()
	Kit.ring(geo,Vector3.ZERO,Vector3.RIGHT,Vector3.BACK,1,0.13,Kit.lit(Kit.GOLD),24)
	geo.box(Vector3.ZERO,Vector3(0.92,0.62,0.92),Kit.lit(Kit.GOLD),Basis(Vector3.RIGHT,0.72))
	mesh = geo.build(paint)
	for p in r.pads:
		var pad := piece(mesh)
		pad.position = p+Vector3.UP*0.52
		pads.append(pad)
	for i in r.marks.size(): marks.append(_marker(r,i))
	geo = Geo.new()
	for s in [-1,1]:
		geo.beam(Vector3(s*0.79,0.8,0),Vector3.ZERO,0.25,Kit.lit(Kit.GOLD))
	tag = piece(geo.build(paint))
	geo = Geo.new()
	Kit.ring(geo,Vector3.ZERO,Vector3.RIGHT,Vector3.UP,1,0.055,Kit.lit(Kit.GOLD),36,true)
	target = piece(geo.build(paint))
	for i in 5:
		geo = Geo.new()
		for j in 17:
			var dir := Vector3(cos(j*2.39),0.38+0.27*(j%5),sin(j*2.39)).normalized()
			geo.beam(dir*0.72,dir*(0.84+0.072*(j%4)),0.036,Kit.lit([Kit.MINT,Kit.GOLD,Kit.ICE,Kit.ROSE][j%4]))
		var burst := piece(geo.build(paint))
		burst.hide()
		flashes.append(burst)
	# Keep short trails in world space so the wake describes a real turn.
	# Each trail reuses one mesh, bounded to eight links.
	for index in 2:
		var positions := PackedVector3Array()
		history.append(positions)
		geo = Geo.new()
		geo.box(Vector3.ZERO,Vector3.ONE,Kit.lit(Kit.MINT if index==0 else Kit.GOLD))
		mesh = geo.build(paint)
		for j in 8:
			var segment := piece(mesh)
			segment.hide()
			streaks.append(segment)

func _ball_mesh(index: int) -> Mesh:
	if not ball_mesh.has(index): ball_mesh[index] = Kit.ball(paint,index)
	return ball_mesh[index]

func _car(g: Node,c: Car,enemy: bool) -> MeshInstance3D:
	var tint := Kit.ROSE if enemy else Kit.MINT
	var body: ArrayMesh
	if c.body==0: body = Kit.manta(paint,tint)
	else: body = g.fleet.model(Car.NAMES[c.body].to_lower(),3)
	var node := piece(body)
	var rolling := paint.duplicate() as ShaderMaterial
	rolling.set_shader_parameter("rolling",true)
	node.material_override = rolling
	var jet := piece(Kit.jets(paint,tint),node)
	jet.position = Vector3(0,c.half.y,-c.half.z)
	if c.body==0: jet.position.y = 0.42
	jets.append(jet)
	var geo := Geo.new()
	geo.box(Vector3.ZERO,Vector3(1.86*c.half.x,0.018,1.81*c.half.z),Kit.INK)
	shade.append(piece(geo.build(paint)))
	return node

func _marker(r: Match,i: int) -> MeshInstance3D:
	var geo := Geo.new()
	var pos := r.marks[i]
	var tint := Kit.lit(Kit.MINT)
	var x := Vector3.RIGHT
	var z := Vector3.BACK
	match r.mode:
		Match.POOL,Match.RELAY:
			if r.mode==Match.POOL: tint = Kit.lit(Orb.TINT[r.balls[i].kind])
			for j in 3:
				Kit.ring(geo,Vector3.UP*0.048,x,z,(4.5 if r.mode==Match.POOL else 5.4)-0.58*j,0.175,tint,36,j>0)
		Match.BANK:
			geo.box(Vector3.ZERO,Vector3(12.1,8.1,0.22),Color("aa3a71"))
			for k in 3: Kit.ring(geo,z*0.18,x,Vector3.UP,3.43-k*1.3,0.38,Kit.lit(Kit.GOLD),24)
		Match.SMASH:
			geo.box(Vector3.ZERO,Vector3(3,3,3),Color("487fbb"),Basis.IDENTITY,Vector2(0.88,0.88))
			for j in [-1,1]:
				geo.box(Vector3.UP*j*1.37,Vector3(3.05,0.21,3.05),tint)
				geo.beam(Vector3(j*1.19,1.17,1.52),Vector3(-j*1.19,-1.17,1.52),0.15,Kit.ICE)
		_:
			if r.mode!=Match.LAB:
				var previous := r.start if i==0 else r.gate(i-1)
				x = (pos-previous).cross(Vector3.UP).normalized()
			if r.mode==Match.SPRINT:
				for s in [-1,1]:
					geo.beam(x*6.7*s-Vector3.UP*4.4,x*6.7*s+Vector3.UP*4.4,0.32,tint)
				geo.beam(-x*6.7+Vector3.UP*4.4,x*6.7+Vector3.UP*4.4,0.49,tint)
				if pos.y>4.5: geo.beam(-x*6.7-Vector3.UP*4.4,x*6.7-Vector3.UP*4.4,0.31,tint)
			else:
				Kit.ring(geo,Vector3.ZERO,x,Vector3.UP,5.4,0.31,tint)
				Kit.ring(geo,Vector3.ZERO,x,Vector3.UP,5.91,0.14,Kit.lit(Kit.ICE),48,true)
	var node := piece(geo.build(paint))
	node.position = pos
	return node

func flash(at: Vector3) -> void:
	var node := flashes[counter%flashes.size()]
	counter += 1
	node.position = at
	node.scale = Vector3.ONE*0.25
	node.rotation.y = float(counter)
	node.show()

func _streak(index: int,point: Vector3,on: bool) -> void:
	var samples := history[index]
	if snap or (not samples.is_empty() and samples[0].distance_to(point)>4.8):
		samples.clear()
	samples.insert(0,point)
	if samples.size()>9: samples.resize(9)
	history[index] = samples
	for j in 8:
		var node := streaks[index*8+j]
		node.visible = on and samples.size()>j+1
		if not node.visible: continue
		var d := samples[j]-samples[j+1]
		if d.length()<0.015:
			node.hide()
			continue
		var z := d.normalized()
		var x := z.cross(Vector3.UP if absf(z.y)<0.98 else Vector3.RIGHT).normalized()
		var w := (0.18 if index==0 else 0.32)*(1.0-j*0.115)
		node.transform = Transform3D(Basis(x*w,z.cross(x)*w,d),(samples[j]+samples[j+1])*0.5)

func _pose(node: MeshInstance3D,c: Car,i: int) -> void:
	node.transform = Transform3D(c.frame*Basis(Vector3.UP,PI),c.p-c.frame.y*c.half.y)
	node.material_override.set_shader_parameter("travel_steer",Vector2(c.travel,c.steer*0.49))
	var jet := jets[i]
	jet.visible = c.boosting or c.v.length()>46
	jet.scale.z = (1.42+0.2*sin(39*scene_time)) if c.boosting else 0.41
	shade[i].visible = absf(c.p.x)<match_data.width-Car.CURVE
	shade[i].position = Vector3(c.p.x,0.062,c.p.z)
	var along := c.face()
	shade[i].rotation.y = atan2(along.x,along.z)

func update_scene(dt: float,lock: bool,look: Vector2,celebrate: float) -> void:
	var r := match_data
	scene_time += dt
	_pose(runner,r.player,0)
	_streak(0,r.player.p-r.player.face()*r.player.half.z,r.player.v.length()>38 and not r.finished)
	if r.ball(): _streak(1,r.ball().p,r.ball().v.length()>23 and not r.finished)
	if r.bot: _pose(opponent,r.bot,1)
	for i in orbs.size():
		var b := r.balls[i]
		orbs[i].visible = b.live
		orbs[i].mesh = _ball_mesh(b.kind)
		orbs[i].transform = Transform3D(b.frame.scaled(Vector3.ONE*b.radius),b.p)
		spots[i].visible = b.live and absf(b.p.x)<r.width-Car.CURVE
		spots[i].position = Vector3(b.p.x,0.11,b.p.z)
		spots[i].scale = Vector3.ONE*b.radius
		spots[i].rotation.y = scene_time
	prediction.hide()
	if r.ball() and r.mode in [Match.LAB,Match.SAVE,Match.DUNK,Match.DUEL]:
		var orb := r.ball()
		var height := orb.p.y-orb.radius
		var gravity: float = Orb.GRAVITY[orb.kind]
		var t := (orb.v.y+sqrt(maxf(0,orb.v.y*orb.v.y+2*gravity*height)))/gravity
		var land := orb.p+orb.v*t*(1-0.022*t)
		# Suppress misleading hints if the path meets a bank or a wall.
		if t>0.22 and height>0.56 and absf(land.x)<r.width-7 and absf(land.z)<r.depth-3:
			prediction.position = Vector3(land.x,0.14,land.z)
			prediction.rotation.y = scene_time*0.65
			prediction.show()
	for i in marks.size():
		marks[i].visible = not r.cleared[i]
		if r.mode in [Match.SPRINT,Match.FLIGHT]:
			marks[i].visible = posmod(i-r.score,marks.size())<mini(4,Match.GOALS[r.mode]-r.score)
	for i in pads.size():
		pads[i].visible = r.recharge[i]<=0
		pads[i].rotation.y = scene_time*2.2+i
	for node in flashes:
		if node.visible:
			node.scale *= 1.0+dt*10.0
			if node.scale.x>4.55: node.hide()
	var point := r.target()
	var racing := r.mode in [Match.SPRINT,Match.FLIGHT]
	target.visible = racing or r.mode==Match.SAVE
	target.position = point
	target.scale = Vector3.ONE*(6.09 if racing else 2.45)
	tag.visible = r.mode!=Match.LAB
	tag.position = point+Vector3.UP*((7.25 if racing else 4.65)+0.43*sin(scene_time*4))
	_camera(r,dt,lock,look,celebrate)
	target.rotation = Vector3(cam.rotation.x,cam.rotation.y,scene_time)
	tag.rotation.y = cam.rotation.y

func _camera(r: Match,dt: float,lock: bool,look: Vector2,celebrate: float) -> void:
	var c := r.player
	var origin := c.p
	var follow := c.face()
	if not c.grounded and c.v.length()>2.9: follow = c.v.normalized()
	if c.flip>0: follow = forward
	var point := r.ball().p if r.ball() else r.target()
	var delta := point-origin
	var dist := delta.slide(Vector3.UP).length()
	if lock and dist>1.3: follow = delta.normalized()
	elif lock: follow = forward
	if follow.slide(Vector3.UP).length()>0.11: forward = follow.slide(Vector3.UP).normalized()
	var angle := atan2(-forward.x,-forward.z)
	if snap: smooth_yaw = angle
	smooth_yaw = lerp_angle(smooth_yaw,angle,1.0-exp(-dt*(9.6 if lock else 13.0)))
	pan = pan.lerp(look,1.0-exp(-dt*11))
	var yaw := smooth_yaw-pan.x*2.85
	var distance := 6.5 + 0.038*c.v.length() + 0.46*c.body
	if celebrate>0:
		yaw += 1.4*celebrate
		distance += 2
	var pitch := 0.26
	if lock:
		pitch = clampf(0.31-atan2(delta.y-0.8,dist+6.0)*0.89,-0.83,0.65)
	elif not c.grounded:
		pitch -= clampf(follow.y*0.49,-0.32,0.43)
	pitch = clampf(pitch+pan.y*0.80,-0.85,1.2)
	var dir := Vector3.FORWARD.rotated(Vector3.UP,yaw)
	# Clamp the boom, never the player. Keep the horizon level through rolls.
	var aim := origin+Vector3.UP*1.04
	var eye := aim-dir*distance*cos(pitch)+Vector3.UP*(distance*sin(pitch)+0.91)
	eye.y = clampf(eye.y,1.1,r.roof+2)
	eye.x = clampf(eye.x,-r.width-2.8,r.width+2.8)
	eye.z = clampf(eye.z,-r.depth+0.96,r.depth-0.96)
	if eye.distance_to(origin)<3.05:
		eye.y = maxf(eye.y,origin.y+3.45)
	var aim_height := 0.28
	if lock and delta.y>1.0: aim_height += minf(1.48,delta.y*0.22)
	var look_at_point := aim+dir*2.6+Vector3.UP*aim_height
	var blend := 1.0 if snap else 1.0-exp(-dt*21)
	cam.position = cam.position.lerp(eye,blend)
	focus = focus.lerp(look_at_point,blend)
	cam.look_at(focus)
	cam.fov = lerpf(cam.fov,65+clampf(c.v.length()/4.0,0,12),blend)
	snap = false

func dispose() -> void:
	if DisplayServer.get_name()=="headless":
		for n: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
			var hold := n.mesh
			if hold: n.mesh = null
	hide()
	queue_free()

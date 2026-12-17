extends Node3D
const Ship := preload("res://orbit/ship.gd")
const Art := Ship.Art
const Props := preload("res://orbit/props.gd")
const Planet := preload("res://orbit/planet.gd")
var ship: Ship
var target: Vector3
var portal: MeshInstance3D
var sentries: Array[MeshInstance3D] = []
var hazards: Array[MeshInstance3D] = []
var ribbons: Array[MeshInstance3D] = []
var age := 0.0
var warning := 0.0
var warp := 0.0
var salvaged := 0
var assist := false
var stream: MeshInstance3D
var look := Vector2.ZERO

func build(id: int,craft: Ship) -> void:
	ship = craft
	ship.position = Vector3.ZERO
	var spec: Array = Planet.BIOMES[id]
	target = Vector3(0,0,-255-12*id)
	portal = Props.node(self,Props.make(10),target)
	portal.scale = Vector3.ONE*6
	var sky := Art.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 19841+id
	for i in 740:
		var s := Vector3(rng.randf_range(-510,510),rng.randf_range(-320,320),rng.randf_range(-652,235))
		if s.length_squared()<8500: continue
		var hue := [Props.MINT,Props.PAPER,Props.GOLD][i%3] as Color
		sky.ball(s,Vector3.ONE*rng.randf_range(0.13,0.68),Color(hue,0.08),4,3)
	var centre := target+Vector3(98,35,-233)
	sky.ball(centre,Vector3.ONE*160,Color(spec[1]),42,24)
	var rot := Basis(Vector3.BACK,-0.41)
	for i in 13:
		var y := (i-6)*20.2
		var centre_band := centre+rot.y*y
		sky.tube(centre_band,centre_band+rot.y*7,sqrt(160*160-y*y)+2,Color(spec[2]).darkened(0.06*(i%4)),-1,50)
	for i in 3:
		for j in 64:
			var start := rot*Vector3.RIGHT.rotated(Vector3.UP,j*TAU/64)
			var end := rot*Vector3.RIGHT.rotated(Vector3.UP,(j+1)*TAU/64)
			sky.beam(centre+start*(207+i*13),centre+end*(207+i*13),4.6,Color(spec[4],0.25))
	sky.make(self)
	var tunnel := Art.new()
	for i in 106:
		var theta := TAU*i/106
		var point := Vector3.RIGHT.rotated(Vector3.BACK,theta)*rng.randf_range(7.7,17)
		point.z = rng.randf_range(-74,7)
		tunnel.beam(point,point+Vector3.BACK*rng.randf_range(3,14),0.076,Props.MINT if i%2 else Color(spec[4],0.07))
	stream = tunnel.make(self)
	stream.hide()
	var rock := Art.new()
	rock.ball(Vector3.ZERO,Vector3.ONE*3.1,Color(spec[3]).lightened(0.23),7,5)
	rock.ball(Vector3(-2,1.4,1),Vector3.ONE*1.52,Color(spec[2]),5,4)
	var stone := rock.mesh()
	for i in 54:
		var p := Vector3(rng.randf_range(17,117)*(-1 if i%2 else 1),rng.randf_range(-58,57),rng.randf_range(target.z,-8))
		var b := Props.node(self,stone,p)
		b.scale *= rng.randf_range(0.52,1.86)
		hazards.append(b)
	var drone := Props.make(7)
	for i in 3+id/3:
		sentries.append(Props.node(self,drone,Vector3(0,0,-68-i*46)))
	for i in 4:
		var gate := Props.node(self,Props.make(10),Vector3(7*sin(id+i*1.71),5*cos(i*2),target.z*(i+1)/5))
		gate.scale *= 2.4
		ribbons.append(gate)

func tick(a: RefCounted,dt: float,move: Vector2,lift: float,boost: bool,fire: bool,pan: Vector2) -> void:
	age += dt
	var cam: Camera3D = a.cam
	portal.rotation.z = age
	if warp>0:
		warp += dt
		var k := minf(1,warp/ship.parts.transit_time())
		ship.position = ship.position.lerp(target+Vector3.FORWARD*(k*k*136),minf(1,dt*4))
		ship.rotation.y = lerp_angle(ship.rotation.y,0,dt*6)
		ship.rotation.z = TAU*smoothstep(0.12,0.8,k)
		stream.visible = true
		stream.position = ship.position+Vector3.BACK*fposmod(warp*36,9.5)
		stream.rotation.z = warp*0.68
		stream.scale = Vector3.ONE*(1.0+1.6*pow(1.0-sin(k*PI),2))
		cam.fov = 69+34*sin(k*PI)
		cam.position = ship.position+Vector3(0,3.8,14+5*sin(k*PI))
		cam.look_at(ship.position)
		return
	# Course hold turns back toward a missed gate, including vertical
	# alignment. The pilot still handles energy, speed and the swarm.
	if absf(move.x)>0.26 or absf(lift)>0.2: assist = false
	if assist:
		var delta := target-ship.position
		var goal := atan2(-delta.x,-delta.z)
		var error := angle_difference(ship.heading,goal)
		move.x = clampf(-error*2.15,-1,1)
		lift = clampf(delta.y*0.21,-1,1)
		if absf(error)>0.58 or absf(delta.y)>delta.length()*0.43: move.y = 0
	ship.position += ship.step(dt,-move.y,move.x,lift,boost,a.guard)*dt
	ship.position = ship.position.clamp(Vector3(-135,-76,target.z-74),Vector3(135,76,80))
	if ship.position.distance_to(target)<13:
		warp = 0.01
		ship.shell.hide()
		a.audio.play("spray",-12,0.73)
		return
	# Optional energy slalom along the direct route. Missing it never locks out landing.
	for gate in ribbons:
		if gate.visible and gate.position.distance_to(ship.position)<5.4:
			gate.hide()
			salvaged += 1
			a.audio.play("ring",-14,1.41)
			ship.energy = minf(100,ship.energy+34)
			ship.hull = minf(100,ship.hull+12)
			a.pop(gate.position,Props.MINT)
	for b in hazards:
		b.rotation.x += dt*0.17
		if b.visible and b.position.distance_to(ship.position)<b.scale.x*3+1.5:
			b.hide()
			a.pop(b.position,Props.CORAL)
			if ship.damage(18): a.hit(0)
	warning = maxf(0,warning-dt)
	var nearest := 68.0
	var mark: MeshInstance3D
	for i in sentries.size():
		var s := sentries[i]
		if not s.visible: continue
		s.position.x = sin(age*1.35+i)*12
		s.position.y = cos(age+i)*6
		s.rotation.y = age*1.5
		var dist := s.position.distance_to(ship.position)
		if dist<nearest:
			nearest = dist
			mark = s
		var phase := fposmod(age+i*0.61,2.4)
		s.scale = Vector3.ONE*(1.9 if phase>1.7 else 1.3)
		if dist>43: continue
		if phase>1.7: warning = 0.18
		if phase<dt:
			a.beam(s.position,ship.position,Props.CORAL)
			if ship.damage(14): a.hit(0)
	if fire and mark and ship.cooldown<=0:
		mark.hide()
		a.beam(ship.position,mark.position,Props.MINT)
		a.pop(mark.position,Props.GOLD)
		ship.cooldown = 0.58 if ship.parts.items[7]==0 else 0.23
		ship.energy = minf(100,ship.energy+9)
	if pan.length()>0.05: look = (look+pan*dt*2).clamp(Vector2(-2.8,-0.63),Vector2(2.8,0.55))
	else: look = look.lerp(Vector2.ZERO,1-exp(-dt*3.7))
	var back := Vector3(0,4.2+ship.parts.items[0]*2+look.y*11,13.4).rotated(Vector3.UP,ship.heading-look.x)
	cam.fov = lerpf(cam.fov,69+minf(11,absf(ship.speed)*0.16),1-exp(-dt*4.4))
	cam.position = ship.position+back
	cam.look_at(ship.position+Vector3.UP*1.25-back*0.19)

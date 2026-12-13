extends RefCounted
var mode := 0
var rain := 0.0
var wind := Vector2.ZERO
var flash := 0.0
var beacon := OmniLight3D.new()
var search := SpotLight3D.new()
var spray := 0.0
var cones: Array[MeshInstance3D] = []

func setup(game: Node) -> void:
	game.scene.add_child(beacon)
	beacon.omni_range = 10
	game.scene.add_child(search)
	search.spot_range = 33
	search.spot_angle = 17
	search.light_energy = 6
	search.visible = false
	var shape := CylinderMesh.new()
	shape.top_radius = 0.06
	shape.bottom_radius = 2.6
	shape.height = 10
	shape.radial_segments = 10
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1,0.9,0.57,0.075)
	shape.material = mat
	for lamp: SpotLight3D in game.daylight.headlights:
		var beam := MeshInstance3D.new()
		beam.mesh = shape
		beam.position.z = -5
		beam.rotation.x = PI/2
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.add_child(beam)
		cones.append(beam)

func update(game: Node,dt: float) -> void:
	var t: float = game.clock
	var storm := mode == 2 or (mode == 0 and fmod(t,240)>172)
	rain = move_toward(rain,1.0 if storm else 0.0,dt*0.52)
	wind = Vector2(sin(t*1.6),cos(t*1.1))*rain
	flash = maxf(0,flash-dt*2)
	if rain>0.65 and fmod(t,9.7)<dt: flash = 1
	game.sun.light_energy *= 1-0.29*rain+flash*0.19
	var mat: ShaderMaterial = game.street_material
	mat.set_shader_parameter("storm",rain)
	mat.set_shader_parameter("sunset",game.daylight.sunset)
	mat.set_shader_parameter("clock",t)
	game.daylight.water.set_shader_parameter("storm",rain)
	game.daylight.water.set_shader_parameter("time_of_day",game.daylight.seconds+t*0.2)
	for quad: QuadMesh in game.island.vegetation.meshes.values():
		quad.material.set_shader_parameter("wind",wind.x)
	beacon.visible = false
	for car: Node in game.cars:
		if car.kind in ["cruiser","swat"] and car.pos.distance_squared_to(game.pos)<625 and not car.wreck:
			beacon.visible = true
			beacon.position = car.position+Vector3.UP*2.6
			beacon.light_energy = 4.0
			beacon.light_color = Color("ff1646").lerp(Color("416fff"),smoothstep(-0.65,0.65,sin(t*8)))
			break
	var car: Node = game.riding
	spray -= dt
	if car == null: return
	if car.altitude > 1.5:
		car.velocity += wind*dt*5
	elif rain > 0.4 and car.velocity.length()>12:
		car.velocity += car.forward().orthogonal()*sin(t*3)*dt*rain*4.0
	if spray>0 or car.velocity.length()<4 or car.altitude>0.45: return
	spray = 0.07
	var tail: Vector3 = car.position-game.ground(car.forward())*car.half_axis
	if not game.Island.land(car.pos):
		game.effects.puff(tail,Color("aeffff"),0.57)
	elif game.regions.district(car.pos)==2:
		game.effects.puff(tail,Color("8f6545"),0.42)
	elif game.braking():
		for side in [-1,1]:
			var mark: Node3D = game.effects.particle(game.effects.cube(Color("393042")),tail+car.transform.basis.x*side*0.73,Vector3.ZERO,2.3,false,Vector3(0.22,0.01,1.8))
			mark.position.y = game.ground(car.pos).y+0.14
			mark.rotation.y = car.heading

func draw(hud: Control,time: float) -> void:
	if rain < 0.05: return
	for i in int(116*rain):
		var start := Vector2(fposmod(i*197-time*95,640),fposmod(i*53+time*(175+i%5*35),360)).floor()
		hud.draw_line(start,start+Vector2(-2,5),Color(0.7,0.82,1,0.48))
	if flash>0: hud.draw_rect(Rect2(0,0,640,360),Color(0.95,0.96,1,flash*0.44))
